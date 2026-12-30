-- Self-tests for 0.35.935: Flow's buttons and the cooldowns row go away when they have nothing to say,
-- and say how long is left when they do. Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- anything they touch is put back.
--   "The cooldown thing never goes away"              -> a cast's mark never outlives its cooldown (CD.ProbeAlive)
--   "Button 2 and button 4 seem to never disappear"   -> "always shows its key" off unless ticked; a spell you
--                                                        gave a press never keeps a button up (X.DueWhy)
--   "it doesn't show the cooldown timer"              -> the time left on buttons 3 and 4 and their small icons
--   "if I hover over a cooldown there's no tooltip"   -> CD.Tip, hover only

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "cooldowns: a face goes when its spell is ready (a cast's mark never outlives the cooldown)", function(t)
    local CD = ns.cooldowns
    -- Out of a fight Flow reads the time: the mark is only kept for the moment a fight might begin in.
    t:ok(CD.ProbeAlive({ at = 100, base = 300 }, 100.2, false), "just cast, out of a fight: kept a moment (a fight may begin)")
    t:ok(not CD.ProbeAlive({ at = 100, base = 300 }, 102, false), "out of a fight, later: dropped; the read says whether it's cooling")
    t:ok(not CD.ProbeAlive({ at = 100, base = 300 }, 500, false), "long after, out of a fight: never (it stood here for 15 minutes)")
    -- In a fight the game hides the time: the mark lasts as long as the spell's own cooldown, no longer.
    t:ok(CD.ProbeAlive({ at = 100, base = 300 }, 350, true), "in a fight, still cooling: the game's sweep is tried")
    t:ok(not CD.ProbeAlive({ at = 100, base = 300 }, 401, true), "in a fight, past its cooldown: gone")
    t:ok(CD.ProbeAlive({ at = 100 }, 400, true) and not CD.ProbeAlive({ at = 100 }, 100 + CD.PROBE_KEEP + 1, true), "its cooldown unknown: the old limit")
    t:ok(not CD.ProbeAlive(nil, 1, true) and not CD.ProbeAlive(12, 13, true), "no mark, or one from before 0.35.935 (a number): none")
    -- What stood, for the diagnostics.
    local hist, up = {}, {}
    CD.Note(hist, up, { Tranquility = { how = "readable", left = 300 } }, 1000, "17:00:00")
    t:eq(#hist, 0, "a face up: nothing to say yet")
    CD.Note(hist, up, { Tranquility = { how = "readable", left = 290 } }, 1010, "17:00:10")
    CD.Note(hist, up, {}, 1301, "17:05:01")
    t:ok(#hist == 1 and hist[1]:find("Tranquility stood 301 s", 1, true) ~= nil and not hist[1]:find("LONGER", 1, true), "gone on time: " .. tostring(hist[1]))
    CD.Note(hist, up, { Dash = { how = "duration" } }, 2000, "")
    CD.Note(hist, up, {}, 2900, "")
    t:ok(hist[2]:find("time not read", 1, true) ~= nil, "one the game drew: said so")
    CD.Note(hist, up, { Bash = { how = "readable", left = 60 } }, 3000, "")
    CD.Note(hist, up, {}, 3900, "")
    t:ok(hist[3]:find("LONGER THAN ITS COOLDOWN", 1, true) ~= nil, "one that outstays its cooldown is marked")
    local lines = table.concat(CD.Lines(), "\n")
    t:ok(lines:find("casts marked for a fight", 1, true) ~= nil and lines:find("stood lately", 1, true) ~= nil, "the diagnostics say what's marked and what stood")
end)

ns:Register("test", "hover: a face of Flow Cooldowns shows the spell's tooltip and the time left, and lets left-clicks through", function(t)
    local CD = ns.cooldowns
    t:eq(CD.Words(260), "4 min 20 s", "minutes and seconds")
    t:eq(CD.Words(120), "2 min", "whole minutes")
    t:eq(CD.Words(45), "45 s", "seconds")
    t:eq(CD.Words(3.24), "3.2 s", "the last ones to a tenth")
    t:eq(CD.TipLine("timer", 260), "Ready in 4 min 20 s.", "a countdown Flow read")
    t:ok(CD.TipLine("timer", nil):find("game hides the time", 1, true) ~= nil, "a hidden time (a fight): says whose number it is")
    t:ok(CD.TipLine("on"):find("On you now", 1, true) ~= nil, "an effect on you")
    local faces = CD._Faces and CD._Faces() or {}
    local face = faces[#faces]
    t:ok(face ~= nil, "the faces are built")
    if not face then return end
    t:ok(face:IsMouseEnabled() or (face.IsMouseMotionEnabled and face:IsMouseMotionEnabled()), "a face hears the mouse")
    if face.ShouldButtonPassThrough and not InCombatLockdown() then   -- (26.52.75: the right button is its menu's)
        t:ok(face:ShouldButtonPassThrough("LeftButton"), "and lets a left-click through to the world")
        t:ok(not face:ShouldButtonPassThrough("RightButton"), "and keeps a right-click, for its options")
    end
    -- Point at one, the way the mouse would.
    local enter, leave = face:GetScript("OnEnter"), face:GetScript("OnLeave")
    t:ok(type(enter) == "function" and type(leave) == "function", "it has the hover scripts")
    if not (enter and leave) then return end
    local saved = { spell = face.spell, kind = face.kind, hover = CD.hover, tip = CD.lastTip }
    local name
    for spell in pairs(ns.api.KnownSpells and ns.api.KnownSpells() or {}) do name = name or spell end
    face.spell, face.kind = name or "A Spell Flow Doesn't Know", "timer"
    CD.lastTip = nil
    local ok, err = pcall(enter, face)
    t:ok(ok, "pointing at it works: " .. tostring(err))
    t:ok(CD.lastTip ~= nil and CD.lastTip.spell == face.spell, "the tooltip is that spell's")
    t:ok(CD.lastTip ~= nil and type(CD.lastTip.line) == "string" and CD.lastTip.line ~= "", "with a line about the time left: " .. tostring(CD.lastTip and CD.lastTip.line))
    t:ok(CD.hover == face, "it's kept up to date while the mouse is there")
    local okL = pcall(leave, face)
    t:ok(okL and CD.hover == nil, "moving off lets it go")
    face.spell, face.kind, CD.hover, CD.lastTip = saved.spell, saved.kind, saved.hover, saved.tip
    GameTooltip:Hide()
end)

ns:Register("test", "buttons: one with nothing to offer goes away (button 2's key, a spell you gave a press)", function(t)
    local BB, X, BP, P = ns.buffButton, ns.extraButtons, ns.buttonPlan, ns.buttonPins
    -- Button 2: "always shows its key" only when ticked.
    t:ok(not BB.FillKeyOf(nil), "never set: off (it stood, dim, all session)")
    t:ok(BB.FillKeyOf(true) and not BB.FillKeyOf(false), "ticked: on; unticked before 0.35.935: still off")
    t:eq(BB.IdleWhat({ fill = false, heal = { spell = "Wrath" } }), "hide", "nothing due, not ticked: it goes away")
    t:eq(BB.IdleWhat({ fill = false, heal = { spell = "Wrath" }, hostile = true }), "heal", "an enemy targeted: its key's spell, ready")
    t:eq(BB.IdleWhat({ fill = true, heal = { spell = "Wrath" } }), "heal", "ticked: it stays, as before")
    -- Buttons 3 and 4: a spell or item you gave a press is a press to have, not a thing to do.
    local pinItem = P.StepFor({ item = "item:929" }, nil, {})
    local pinSpell = P.StepFor({ spell = "Barkskin" }, nil, {})
    t:ok(pinItem.pinned and pinSpell.pinned, "a press you gave a spell or an item is marked as yours")
    t:ok(not X.Due({ { spell = "Remove Curse", kind = "dispel" }, nil, pinSpell, pinItem }, false, false), "a button holding only those: nothing due, it goes away")
    t:eq(X.DueWhy({ { spell = "Remove Curse", kind = "dispel" }, nil, pinSpell, pinItem }, false, false), nil, "and no reason is given")
    local cand = { step = { spell = "Mark of the Wild", kind = "buff" } }
    t:ok(X.Due({ P.StepFor({ spell = "Mark of the Wild" }, cand, {}) }, false, false), "a spell you gave a press that is also due (a buff that's off): still shows")
    -- The reason names the press.
    local why = X.DueWhy({ { spell = "Remove Curse", kind = "dispel" }, nil, nil, nil, { spell = "Mark of the Wild", kind = "buff" } }, false, false)
    t:ok(why ~= nil and why:find("Mark of the Wild on Ctrl + Shift", 1, true) ~= nil, "which press keeps it up: " .. tostring(why))
    t:ok(X.DueWhy({ { spell = "Wrath", kind = "damage" } }, true, false):find("enemy", 1, true) ~= nil, "an enemy targeted: said")
    t:ok(X.DueWhy({ { spell = "Abolish Poison", kind = "dispel", onYou = true } }, false, false):find("its key", 1, true) ~= nil, "a cure for what's on you, on its key")
    t:eq(BP.DueWords({ key = { spell = "Wrath" }, more = { spell = "Mark of the Wild" } }, { ["spell:Mark of the Wild"] = true }),
        "Mark of the Wild (Ctrl + Shift)", "button 2's reason names the press too")
    t:eq(BP.DueWords({ key = { spell = "Wrath" } }, {}), "", "nothing due: no words")
    -- Why each is up, kept for the diagnostics.
    local was = X.up[99]
    X.up[99] = nil
    t:ok(X.NoteUp(99, true, "Thorns on Shift is due (buff)", 10, "17:00:00"), "a change is noted")
    t:ok(not X.NoteUp(99, true, "Thorns on Shift is due (buff)", 11, "17:00:01"), "the same again isn't")
    t:ok(X.NoteUp(99, false, nil, 20, "17:00:10"), "hidden: noted")
    t:ok(X.up[99].why == "nothing due" and X.up[99].since == 20 and #X.up[99].log == 2, "with why and since when")
    for i = 1, 20 do X.NoteUp(99, i % 2 == 0, "x" .. i, 30 + i, "") end
    t:ok(#X.up[99].log <= X.UP_KEEP, "only the last few changes are kept")
    X.up[99] = was
    local lines = X.UpLines()
    -- (0.35.956: anywhere in it: since 0.35.948 the lines about going quiet follow the "unlocked" one.)
    t:ok(type(lines) == "table" and lines[1]:find("Flow buttons up", 1, true) ~= nil and table.concat(lines, "\n"):find("unlocked", 1, true) ~= nil, "the diagnostics' section is written")
end)

ns:Register("test", "buttons 3 and 4: the time left on the button and on each small icon, for any spell or item", function(t)
    local X = ns.extraButtons
    -- A stand-in button (Flow's own drawing; nothing of the game's touched).
    local text, swept
    local fake = { sweep = { SetCooldown = function() swept = "cleared" end }, timer = { SetText = function(_, s) text = s end } }
    local now = GetTime()
    with(ns, "SetCooldownFrame", function(_, s) swept = s.spell or s.item; return "readable", now - 10, 300 end, function()
        X.PaintHeld(fake, nil, { spell = "Tranquility" })
        t:ok(swept == "Tranquility" and text == "5m", "a spell on cooldown: the sweep and the time left (" .. tostring(text) .. ")")
        X.PaintHeld(fake, nil, { item = "item:929" })
        t:ok(swept == "item:929" and text == "5m", "an item (a potion) the same")
    end)
    with(ns, "SetCooldownFrame", function() return "duration", 0, 0 end, function()
        X.PaintHeld(fake, nil, { spell = "Tranquility" })
        t:eq(text, "", "in a fight the game counts on the sweep itself: no second number")
    end)
    with(ns, "SetCooldownFrame", function() return "none", 0, 0 end, function()
        X.PaintHeld(fake, nil, { spell = "Wrath" })
        t:eq(text, "", "ready: nothing written")
    end)
    X.PaintHeld(fake, nil, nil)
    t:ok(swept == "cleared" and text == "", "nothing on the button: sweep and number cleared")
    -- The small icons: each press that shows a spell gets its status painted.
    local painted = {}
    local function press(shown) return { cd = {}, tex = {}, timer = {}, IsShown = function() return shown end } end
    local deck = { presses = { press(true), press(true), press(false), press(true) },
        flowSteps = { { spell = "Remove Curse" }, nil, { spell = "Abolish Poison" }, { spell = "Tranquility" }, { item = "item:929" } } }
    with(ns, "PaintStatus", function(_, _, s) painted[#painted + 1] = s.spell or s.item end, function()
        t:eq(X.PaintPresses(deck, now), 2, "the shown presses with a spell or an item")
    end)
    t:eq(table.concat(painted, ","), "Abolish Poison,item:929", "Ctrl's and Ctrl + Shift's (Shift is empty, Alt's icon is hidden)")
    -- The real buttons have the parts.
    for b, btn in pairs(X._Buttons() or {}) do
        t:ok(btn.timer ~= nil and btn.sweep ~= nil, "button " .. b .. " has its time left over its sweep")
        for i, p in ipairs(btn.presses or {}) do
            t:ok(p.cd ~= nil and p.timer ~= nil, "button " .. b .. "'s small icon " .. i .. " has a sweep and a time left")
        end
    end
end)

ns:Register("test", "buttons 3 and 4: one with nothing due stays away when your buttons are set up again (26.53.49)", function(t)
    local X, PV = ns.extraButtons, ns.buttonPreview
    t:ok(not X.ShownAfter(false, true, false, false), "hidden before: still hidden, no flash")
    t:ok(X.ShownAfter(true, false, false, false), "up before: still up")
    t:ok(not X.ShownAfter(nil, false, false, false), "taken off and put back: as last decided")
    t:ok(X.ShownAfter(nil, nil, false, false), "a new one, never looked at: it shows")
    t:ok(X.ShownAfter(false, false, true, false) and X.ShownAfter(false, false, false, true), "unlocked to move, or edit mode: all of them")
    if InCombatLockdown() then return end
    -- The real ones, hidden, set up again as at a loading screen, then as edit mode does; then as they were.
    local was, count = {}, ns.buttons.Count()
    for b, btn in pairs(X._Buttons()) do if b <= count then was[b] = btn:IsShown(); btn:Hide() end end
    if not next(was) then return end
    with(ns.db.rotation, "locked", true, function()
        with(PV, "active", false, function() X.Refresh() end)
        for b in pairs(was) do t:ok(not X._Buttons()[b]:IsShown(), "button " .. b .. " hidden: set up again, it stays hidden") end
        with(PV, "active", true, function() X.Refresh() end)
        for b, is in pairs(was) do
            t:ok(X._Buttons()[b]:IsShown(), "button " .. b .. " in edit mode: it comes up")
            X._Buttons()[b]:SetShown(is)
        end
    end)
end)
