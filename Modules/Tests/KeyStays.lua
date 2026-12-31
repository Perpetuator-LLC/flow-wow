-- Self-tests for 26.53.100: button 1 stays while there's something to fight (KeyStays.lua), the auto-attack badge on and off,
-- the swing line only in reach (Reach.lua, SwingEdge.lua), the mark of a fight, and a buff that's due on the calm beat
-- (BuffButton.lua BB.Holds). Same harness as Modules/Tests.lua; anything they touch is put back.
--   "I clicked the auto attack to turn it off and it just disappeared"
--   "a line that goes from left to right ... I'm not really sure exactly what it's supposed to be showing"
--   "the combat icon in the top left ... needs to be made bigger so I can see it"

local _, ns = ...
local with = ns.tests.With

-- The game stood in for, by Flow's own functions. o: { step, enemy, swinging, form, bare, opener, start, lock, away }
local function stand(o, fn)
    local E, A, C = ns.rotation, ns.api, ns.cast
    local list = {
        { E, "Evaluate", function() return o.step end },
        { E, "Knows", function(_, s) return s == "Attack" end },
        { ns.fightOrder, "Enemy", function() return o.enemy == true end },
        { ns.fightOrder, "KeyStep", function() return nil end },
        { ns.buttonPins, "KeyStep", function() return nil end },
        { ns.buffButton, "RestKey", function() return nil end },
        { ns.buffCycle, "BackOn1", function() return nil end },
        { ns.actions, "Current", function() return nil end },
        { ns.buttonPreview, "TargetStep", function() return o.opener and { spell = o.opener } or nil end },
        { ns.formsNoList, "Now", function() return o.form, o.bare or false end },
        { A, "Swinging", function() return o.swinging == true end },
        { C, "HasStartAttack", function() return o.start ~= false end },
        { E, "lastCtx", { hostile = o.enemy == true } },
        { E, "shown", E.shown }, { E, "stays", E.stays }, { E, "keyFrom", E.keyFrom }, { E, "flowPick", E.flowPick },
    }
    local function go(i)
        if not list[i] then return fn() end
        with(list[i][1], list[i][2], list[i][3], function() go(i + 1) end)
    end
    go(1)
end

ns:Register("test", "button 1 stays: with an enemy targeted, auto attack on or a fight, and shows what a press does", function(t)
    local KS = ns.keyStays
    t:ok(KS.Wanted({ enemy = true }) and KS.Wanted({ swinging = true }) and KS.Wanted({ fight = true }), "any of the three keeps it")
    t:ok(not KS.Wanted({}), "nothing to fight: it goes, as before")
    t:ok(not KS.Wanted({ enemy = true, fight = true, away = true }), "dead or on a flight: nothing to press")
    local s, set = KS.Of({ opener = "Wrath", start = true, attack = "Attack" })
    t:ok(s.spell == "Wrath" and set == true, "the pull's spell, and the key is set to it")
    s, set = KS.Of({ bare = "Travel Form", formIcon = 7, start = true, attack = "Attack" })
    t:ok(s.spell == nil and s.icon == 7 and set == false and s.kind == "held", "a form that keeps the key empty: its picture, grey, no spell the key wouldn't cast")
    t:eq(s.label, "Leave Travel Form to cast", "with the reason")
    s, set = KS.Of({ bare = "Aquatic Form", opener = "Moonfire" })
    t:ok(s.spell == "Moonfire" and set, "a form that casts it: the spell")
    s, set = KS.Of({ start = true, attack = "Attack" })
    t:ok(s.spell == "Attack" and set, "no spell yet: Start Attack, which only turns it on")
    s, set = KS.Of({ start = false, attack = "Attack" })
    t:ok(s.spell == nil and not set, "a game without Start Attack: never the Attack that would stop you")
    s, set = KS.Of({ fight = true, bare = "Travel Form", opener = "Wrath" })
    t:ok(s.spell == nil and s.label == "Leave Travel Form to cast" and not set, "a fight in that form: the key can't change")
    s = KS.Of({ fight = true, startKey = true, attack = "Attack", bare = "Travel Form" })
    t:ok(s.spell == "Attack" and s.kind == "held", "a fight with Start Attack on the key: that")
    s = KS.Of({ fight = true, opener = "Wrath" })
    t:eq(s.label, "No spell on your key", "a fight with an empty key: it says so")
end)

ns:Register("test", "button 1 stays: in every form of every class with an enemy targeted, whatever auto attack does", function(t)
    local E, C = ns.rotation, ns.cast
    local icon = E.icon
    if InCombatLockdown() or not icon or not ns.db.rotation.enabled or (ns.reveal and not ns.reveal:Shown("icon")) then return end
    local locked = ns.db.rotation.locked
    ns.db.rotation.locked = true
    local forms = { false }
    for _, def in ns:Each("rotation") do
        for f in pairs(type(def.formCasts) == "table" and def.formCasts or {}) do forms[#forms + 1] = f end
        local ok, keys = pcall(function() return def.formKeys and def.formKeys(E) end)
        for f in pairs(ok and type(keys) == "table" and keys or {}) do if f ~= "none" and f ~= "stealth" then forms[#forms + 1] = f end end
    end
    t:ok(#forms > 1, "some forms to look at")
    local ok, err = pcall(with, ns.buttonPreview, "active", false, function()
        -- (Each form's answer; drawn for none and for one that keeps the key empty: a look costs a millisecond or two.)
        for _, form in ipairs(forms) do
            for _, on in ipairs({ true, false }) do
                stand({ enemy = true, swinging = on, form = form or nil, bare = form and true }, function()
                    local s, set = ns.keyStays.Now(nil, false)
                    t:ok(s ~= nil and (set == true) == (form == false) and (s.spell == nil) == (form ~= false), (form or "no form") .. ": something to show, and a spell only where the key casts it")
                end)
            end
        end
        for _, form in ipairs({ false, "Travel Form" }) do
            local name = form or "no form"
            for _, on in ipairs({ true, false }) do
                stand({ enemy = true, swinging = on, form = form or nil, bare = form and true }, function()
                    E._Tick()
                    t:ok(icon:IsShown() and C.WantsUp(), name .. ": it's up, and the button under it, auto attack " .. (on and "on" or "off"))
                    t:eq(icon.swingState, on and "on" or "off", name .. ": the badge beside it")
                    if form then t:ok(E.shown == nil and E.stays ~= nil and E.iconShows == nil, name .. ": the key casts nothing, and no spell is shown") end
                end)
            end
        end
        stand({ enemy = true, swinging = true, opener = "Wrath" }, function()
            E._Tick()
            t:ok(E.shown and E.shown.spell == "Wrath" and E.stays == nil and E.iconShows == "Wrath", "nothing suggested: the opener, on the icon and on the key")
        end)
        stand({ swinging = true, form = "Travel Form", bare = true }, function()
            E._Tick()
            t:ok(icon:IsShown(), "auto attack still on with nobody targeted: up")
        end)
        stand({}, function()
            E._Tick()
            t:ok(not icon:IsShown() and not C.WantsUp(), "nothing to fight: gone, as ever")
        end)
        stand({ enemy = true, step = { spell = "Moonfire", kind = "damage" } }, function()
            E._Tick()
            t:ok(E.shown.spell == "Moonfire" and E.stays == nil, "something suggested: that, untouched")
        end)
    end)
    ns.db.rotation.locked = locked
    E.Poke()
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: the auto-attack badge, on, off and on again", function(t)
    local E, C, S = ns.rotation, ns.cast, ns.clickSlots
    local on = ns.SwingWords(true, true, true)
    t:eq(on[1], "On. Click to stop.", "its tooltip, on")
    t:ok(on[2]:find("next swing", 1, true) ~= nil, "and what the thin line is")
    t:eq(ns.SwingWords(false, true, false)[1], "Off. Click to start.", "off")
    t:eq(ns.SwingWords(false, true, false)[2], nil, "the line switched off: not a word of it")
    t:eq(ns.SwingWords(true, false, false)[1], "On.", "clicks switched off: none promised")
    t:ok(S.ClickWords({ set = "action:12", clicks = "AnyDown" }, true, false):find("swinging true -> false", 1, true) ~= nil, "the log tells before from after")
    local icon = E.icon
    if InCombatLockdown() or not icon or not ns.db.rotation.enabled or (ns.reveal and not ns.reveal:Shown("icon")) then return end
    pcall(S.Sync, false)
    local w = S.swing
    -- (The click's own scripts; the click itself would start a fight.)
    local swinging = true
    local function look() E._Tick(); return icon:IsShown() and C.WantsUp() and icon.swingState or "gone" end
    local o = { enemy = true, form = "Travel Form", bare = true }
    local clicks = S.swingClicks
    S.swingClicks = 99   -- (nothing in the log)
    stand(o, function()
        with(ns.api, "Swinging", function() return swinging end, function()
            t:eq(look(), "on", "on: lit")
            for i, state in ipairs({ "off", "on", "off" }) do
                if w then w:GetScript("PreClick")(w, "LeftButton", true) end
                local before = swinging
                swinging = not swinging
                if w then
                    w:GetScript("PostClick")(w, "LeftButton", true)
                    t:eq(w.before, before, "click " .. i .. ": what it was is read before the click works")
                end
                t:eq(look(), state, "click " .. i .. ": the badge is " .. state .. ", and still there to click")
            end
        end)
    end)
    S.swingClicks = clicks
    -- The key: Start Attack is offered again after each stop, also after the two presses that start it.
    local engage = E._engage
    local was = { engage.unit, engage.presses, engage.gaveUp }
    stand({ enemy = true }, function()
        with(E, "Stealthed", function() return false end, function() with(E, "AutoAttackOn", function() return true end, function()
            local ctx = { hostile = true }
            with(ns.api, "Swinging", function() return swinging end, function()
                swinging = false
                engage.presses, engage.gaveUp = E.ENGAGE_TRIES, true
                swinging = true
                t:eq(E:EngageStep(ctx), nil, "on: nothing to start")
                swinging = false
                t:ok(engage.presses == 0 and engage.gaveUp == false, "and the tries begin anew")
            end)
        end) end)
    end)
    engage.unit, engage.presses, engage.gaveUp = was[1], was[2], was[3]
    E.Poke()
end)

ns:Register("test", "swing line: only in a fight and in reach, counted from when you came into it", function(t)
    local SW, R = ns.swingEdge, ns.reach
    local function can(o)
        local s = { swinging = true, fight = true, enemy = true, reach = true }
        for k, v in pairs(o) do s[k] = v end
        return SW.Can(s)
    end
    t:ok(can({}), "a fight, in reach: it can swing")
    t:ok(not can({ reach = false }), "out of reach: no line")
    t:ok(SW.Can({ swinging = true, fight = true, enemy = true }), "the game won't say: the line, as before")
    t:ok(not can({ fight = false }) and not can({ enemy = false }) and not can({ swinging = false }), "no fight, no enemy, auto attack off: no line")
    SW.last, SW.near, SW.from = nil, false, "counted"
    local far, near = { swinging = true, fight = true, enemy = true, reach = false }, { swinging = true, fight = true, enemy = true, reach = true }
    t:eq(SW.Look(far, 100, 2), nil, "running up: nothing")
    t:eq(SW.Look(near, 103, 2), 0, "in reach: it starts there, not at the click")
    t:near(SW.Look(near, 104, 2), 0.5, 0.001, "half way a second later")
    t:eq(SW.Look(far, 105.5, 2), nil, "a step out: gone")
    t:near(SW.Look(near, 106, 2), 0.5, 0.001, "back before the next was due: it goes on where it was")
    SW.Look(far, 106.5, 2)
    t:eq(SW.Look(near, 111, 2), 0, "back after it was due: that swing lands now")
    -- Reach, from the game's word on spells.
    local spells = R.Spells({ Attack = true, Claw = true, Wrath = true, Growl = true }, function(s) return s ~= "Growl", s == "Wrath" and 30 or 5 end)
    t:eq(table.concat(spells, ","), "Attack,Claw", "Attack, then what hurts at a weapon's reach")
    local function reach(a, c, close) return (R.Of(spells, function(s) if s == "Attack" then return a end return c end, close)) end
    t:eq(reach(true), true, "yes")
    t:eq(reach(nil, false), false, "Attack says nothing, Claw says no")
    t:eq(reach(false, true), true, "one yes is enough")
    t:eq(reach(true, true, false), false, "further than ten yards: no")
    t:eq(reach(nil, nil, true), nil, "nobody says: not known")
    -- The cast line can't be taken for it: the other edge, another colour, thicker.
    if InCombatLockdown() then return end
    local face = CreateFrame("Frame", nil, UIParent)
    face:SetSize(30, 30)
    local swing, cast = SW.LineFor(face), ns.castEdge.BarFor(face)
    t:ok(tostring(swing:GetPoint(1)):find("^TOP") ~= nil and tostring(cast:GetPoint(1)):find("^BOTTOM") ~= nil, "swings along the top, casts along the bottom")
    SW._lines[face], ns.castEdge._bars[face] = nil, nil
    face:Hide()
end)

ns:Register("test", "target button: the mark of a fight is big, over the corner, and off the words round it", function(t)
    local icon = ns.rotation.icon
    t:ok(ns.FIGHT_MARK >= 24 and ns.FIGHT_MARK <= 26, "24 to 26, where it was 16")
    local half, size = ns.FIGHT_MARK / 2, 52
    for _, side in ipairs({ "left", "right" }) do
        local x, y = ns.FightMarkPlace(side)
        t:ok(x - half < 0 and y + half > 0 and x + half > 0 and y - half < 0, side .. ": it lies over the corner")
        -- The countdown: 18 high in the middle of the icon.
        t:ok(y - half > -(size / 2 - 9), side .. ": above the countdown")
        -- Beside the icon: the small icons' names end 13 to its left, the held modifier's word 6 (C.LayoutLabels).
        t:ok(x - half >= (side == "left" and -11 or -6), side .. ": off the words beside it")
        local _, _, up = ns.NamePlace(true, side, true)
        t:ok(up >= y + half, side .. ", docked: the spell's name stands above it")
        local _, _, idle = ns.NamePlace(true, side, false)
        t:eq(idle, 2, side .. ", docked, no fight: the name where it was")
    end
    if not icon then return end
    t:near(icon.combat:GetWidth(), ns.FIGHT_MARK, 0.5, "drawn that big")
    t:ok(icon.combat:GetFrameLevel() > icon.timerLayer:GetFrameLevel(), "above the rest of the icon")
    t:eq(icon.combat:GetParent(), icon, "a part of the icon, so it grows with it")
end)

ns:Register("test", "buffs on a key: one that's due stays due from beat to beat, so its button stays up", function(t)
    local BB, CA, W = ns.buffButton, ns.calm, ns.buffWatch
    -- Everything looks once a second on one beat; a button that looks before the new reading has the last one.
    local late = 0
    for beat = 1, 60 do
        local read, look = beat + (beat % 4) * 0.004, beat + CA.STILL + (beat % 3) * 0.007
        if not BB.Holds(read, look) then late = late + 1 end
    end
    t:eq(late, 0, "a minute of beats, each frame a little off: never gone")
    t:ok(BB.Holds(10, 10 + 2 * CA.STILL), "a look that waited its turn for a beat: still there")
    t:ok(not BB.Holds(10, 10 + 3 * CA.STILL), "nobody works it out any more: gone")
    -- A buff due on any press of buttons 2 to 4 brings the button up; the watch agrees.
    local X = ns.extraButtons
    for i = 1, 5 do t:ok(X.Due({ [i] = { spell = "Mark", kind = "buff", keepUp = true } }, false, false), "due on press " .. i .. ": the button is up") end
    local key = { b = 4, slot = "key", up = false }
    local ride = "you're on the move in Travel Form: it waits until you stand still a moment"
    t:eq(W.KeyWhy({ press = key, held = ride, ready = true }), ride, "on the move: it says that, not that the button is gone")
    t:ok(not W.IsMissed({ kind = "own", why = ride, held = ride }, true), "and it doesn't count as missed")
    t:ok(W.KeyWhy({ press = key, ready = true }):find("isn't on screen", 1, true) ~= nil, "due and the button hidden: said, so it's seen")
end)
