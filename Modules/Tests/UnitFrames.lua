-- Self-tests for Flow Unit Frames (Modules/UnitFrames.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). The pure parts are tested with values
-- passed in, and the tick and /flow frames with UF.Apply stood in for (Flow's own function), so no test
-- makes or touches a frame: the frames themselves are secure buttons, made out of combat.
-- Saved settings they change are put back.

local _, ns = ...

local with = ns.tests.With

local KEYS = { "unitFrames", "unitFrameHideGame", "unitFrameText", "unitFrameScale", "unitFramePlaces", "unitFrameShow",
    "unitFrameLocked", "unitFrameTold", "unitFrameLook" }
local function withScreen(fn)
    local had = ns.db.screen
    ns.db.screen = had or {}
    local screen = ns.db.screen
    local saved = {}
    for _, k in ipairs(KEYS) do saved[k] = screen[k] end
    -- (26.53.224: none of yours in it. With kinds of your own switched on, "nothing left saved" could never be true.)
    for _, k in ipairs(KEYS) do screen[k] = nil end
    ns.frameChoices.Forget()
    local ok, err = pcall(fn, screen)
    for _, k in ipairs(KEYS) do screen[k] = saved[k] end
    ns.db.screen = had
    ns.frameChoices.Forget()
    if not ok then error(err, 0) end
end
-- fn(screen, applied) with UF.Apply and Flow's chat line stood in for: applied() is how often Apply was asked.
local function quietly(fn)
    local UF = ns.unitFrames
    local n = 0
    withScreen(function(screen)
        with(UF, "Apply", function() n = n + 1 end, function()
            with(ns, "Print", function() end, function()
                fn(screen, function() return n end)
            end)
        end)
    end)
end

ns:Register("test", "unitframes: what stands at the end of the name's line", function(t)
    local UF, S = ns.unitFrames, ns.plateSlim
    for _, d in ipairs({ { "full", "full", "ends" }, { "total", "health", "health" }, { "amount", "amount", "amount" }, { "percent", "percent", "percent" }, { "pair", "both", "apart" },
        { "onlytotal", "health", "health" }, { "totalpercent", "full", "ends" }, { "none", "", "" } }) do
        t:ok(UF.Says(d[1]) == d[2] and UF.Says(d[1], nil, true) == d[3], d[1] .. ": what you ticked, in a tall one with the percent at the other end of its bar")
    end
    t:ok(UF.Tall(1.3) and UF.Tall(UF.TALL) and (not UF.Tall(1) or S.Size().words or S.Size().solo), "tall from there on")
    t:ok(UF.ScaleFor(nil, 1, "target") == 1 and UF.ScaleFor({ scale = 0.9 }, 1, "target") == 0.9, "each as large as the rest; what you chose stays")
    t:eq(UF.Says("none", "Dead"), "health", "a state is said all the same")
    t:eq(UF.Says("full", "Dead", true), "health", "in a tall one too")
    t:eq(UF.StateText(false, false, true), "Offline", "offline first")
    t:eq(UF.StateText(true, true, false), "Ghost", "then a ghost")
    t:eq(UF.StateText(true, false, false), "Dead", "then dead")
    t:eq(UF.StateText(false, false, false), nil, "alive: nothing")
end)

ns:Register("test", "unitframes: colours by class, by reaction, by power", function(t)
    local UF = ns.unitFrames
    local r, g, b = UF.ReactionColor(1)
    t:ok(r > g and r > b, "hostile is red")
    r, g, b = UF.ReactionColor(4)
    t:ok(r > 0.8 and g > 0.7 and b < 0.5, "neutral is yellow")
    r, g, b = UF.ReactionColor(6)
    t:ok(g > r and g > b, "friendly is green")
    r, g, b = UF.ReactionColor(nil)
    t:ok(r == g and g == b, "a reaction the game hides: grey")
    r, g, b = UF.NameColor(false, "PALADIN", 6)
    local fr, fg, fb = UF.ReactionColor(6)
    t:ok(r == fr and g == fg and b == fb, "not a player: by reaction, whatever the class")
    r, g, b = UF.NameColor(true, nil, 6)
    t:ok(r == fr and g == fg and b == fb, "a player whose class the game hides: by reaction")
    if RAID_CLASS_COLORS and RAID_CLASS_COLORS.PALADIN then
        r, g, b = UF.NameColor(true, "PALADIN", 1)
        local c = RAID_CLASS_COLORS.PALADIN
        t:ok(r == c.r and g == c.g and b == c.b, "a player: the class's colour")
    end
    r, g, b = UF.PowerColor(0)
    t:ok(b > r and b > g, "mana is blue")
    r, g, b = UF.PowerColor(1)
    t:ok(r > g and r > b, "rage is red")
    r, g, b = UF.PowerColor(99)
    t:ok(r and g and b, "a power it doesn't know still has a colour")
    r, g, b = UF.PowerColor(nil)
    t:ok(r and g and b, "a power the game hides still has a colour")
    local mr, _, mb = ns.auraArea.Color("Magic")
    t:ok(mb > mr, "magic is blue")
    local dr, dg = ns.auraArea.Color(nil)
    t:ok(dr > dg, "a debuff with no kind: red")
end)

ns:Register("test", "unitframes: which auras are drawn, and where each frame stands", function(t)
    local UF = ns.unitFrames
    local list = {
        { icon = 1, mine = false }, { icon = 2, mine = true }, { icon = nil, mine = true },
        { icon = 4, mine = false }, { icon = 5, mine = true },
    }
    local picked = ns.auraArea.Pick(list, 3)
    t:eq(#picked, 3, "at most the room there is")
    t:eq(picked[1].icon .. "," .. picked[2].icon .. "," .. picked[3].icon, "2,5,1", "yours first, then the game's order; none without an icon")
    t:eq(#ns.auraArea.Pick(nil, 3), 0, "no list: none")
    t:eq(#ns.auraArea.Pick({}, 3), 0, "an empty list: none")
    local p = UF.Place("player", nil)
    t:eq(p[1], "CENTER", "a frame with nothing saved: its first place")
    t:eq(p[3], UF.DEFAULTS.player[2], "its first x")
    p = UF.Place("player", { point = { "TOPLEFT", "TOPLEFT", 10, -20 }, scale = 1.2 })
    t:eq(p[1] .. p[2] .. p[3] .. p[4], "TOPLEFTTOPLEFT10-20", "what the handle saved")
    p = UF.Place("player", { "TOPLEFT", "TOPLEFT", 10, -20 })
    t:eq(p[1] .. p[2] .. p[3] .. p[4], "TOPLEFTTOPLEFT10-20", "what was saved the first way")
    p = UF.Place("player", { point = { "TOPLEFT", "TOPLEFT", "x", -20 } })
    t:eq(p[1], "CENTER", "a saved place that is damaged: the first place")
    p = UF.Place("player", { scale = 1.5 })
    t:eq(p[1], "CENTER", "only a size saved: the first place")
    t:eq(UF.Place("nobody", nil), nil, "a unit it has no frame for: no place")
    t:eq(UF.ScaleFor(nil, 1.5), 1.5, "no size of its own: the one for all")
    t:eq(UF.ScaleFor({ scale = 0.8 }, 1.5), 0.8, "its own size (the wheel) comes first")
    t:eq(UF.ScaleFor({ scale = 9 }, 1), 2, "kept in range")
    t:eq(UF.ScaleFor({ scale = "x" }, 1), 1, "a damaged size: the one for all")
    for _, unit in ipairs(UF.UNITS) do
        t:ok(UF.SHAPE[ns.frameChoices.KindOf(unit)] ~= nil, unit .. ": has a shape")
        t:ok(UF.Place(unit, nil) ~= nil, unit .. ": has a first place")
        t:ok(UF.LABELS[unit] ~= nil, unit .. ": has a name for its handle")
    end
end)

ns:Register("test", "unitframes: each frame listens for its own unit only", function(t)
    local UF = ns.unitFrames
    local function has(list, ev, unit, part)
        for _, e in ipairs(list) do
            if e[1] == ev and e[2] == unit and e[3] == part then return true end
        end
        return false
    end
    local player = UF.EventsFor("player", false)
    t:ok(has(player, "UNIT_HEALTH", "player", "health"), "health: the health part")
    t:ok(has(player, "UNIT_POWER_UPDATE", "player", "power"), "power: the power part")
    t:ok(not has(player, "UNIT_AURA", "player", "auras"), "no aura rows: no aura event")
    t:ok(has(UF.EventsFor("target", true), "UNIT_AURA", "target", "auras"), "aura rows: the aura event")
    t:ok(has(UF.EventsFor("pet", false), "UNIT_PET", "player", "all"), "the pet: all of it when you get another")
    local tot = UF.EventsFor("targettarget", false)
    t:ok(has(UF.EventsFor("target", true, true), "UNIT_SPELLCAST_START", "target", "cast") and has(UF.EventsFor("target", true, true, true), "UNIT_PORTRAIT_UPDATE", "target", "picture"), "your target: its casts and its picture")
    t:ok(has(player, "UNIT_LEVEL", "player", "who") and not has(player, "UNIT_SPELLCAST_START", "player", "cast"), "a level: the square; no casts unless asked")
    t:eq(#tot, 1, "the target's target: one event")
    t:ok(has(tot, "UNIT_TARGET", "target", "all"), "when your target picks another")
    for _, unit in ipairs(UF.UNITS) do
        for _, e in ipairs(UF.EventsFor(unit, true)) do
            t:ok(e[1] ~= "UNIT_POWER_FREQUENT", unit .. ": not the event that comes many times a second")
        end
    end
end)

ns:Register("test", "unitframes: off until switched on; the settings read back", function(t)
    local UF = ns.unitFrames
    withScreen(function(screen)
        screen.unitFrames = nil
        t:ok(not UF.Enabled(), "off until switched on")
        screen.unitFrames = true
        t:ok(UF.Enabled(), "on when switched on")
        screen.unitFrameHideGame = nil   -- (0.35.993: on at first)
        t:ok(UF.StockHidden(), "the game's own frames go at first, while Flow's are on")
        screen.unitFrameHideGame = false
        t:ok(not UF.StockHidden(), "unticked: left alone")
        screen.unitFrameHideGame = true
        t:ok(UF.StockHidden(), "hidden when asked")
        screen.unitFrameText = nil
        t:eq(UF.TextMode(), "full", "text: all of it by default")
        screen.unitFrameText = "current"
        t:eq(UF.TextMode(), "amount", "text: a word of before 26.53.223")
        screen.unitFrameText = "percent"
        t:eq(UF.TextMode(), "percent", "text: what was chosen")
        screen.unitFrameText = "nonsense"
        t:eq(UF.TextMode(), "full", "text: a mode it doesn't know is all of it")
        screen.unitFrameScale = 5
        t:eq(UF.Scale(), 2, "the scale is kept in range")
        screen.unitFrameScale = nil
        t:eq(UF.Scale(), 1, "the scale is 1 unless chosen")
    end)
end)

ns:Register("test", "click: the Flow Unit Frames ticks switch them, and say they aren't checked in game", function(t)
    local UF = ns.unitFrames
    local main, game
    for _, d in ipairs(ns.settings.extraChecks or {}) do
        if d.label == "Flow Unit Frames" then main = d end
        if d.label == UF.HIDE_LABEL then game = d end
    end
    t:ok(main ~= nil, "the tick is in Flow Settings")
    t:ok(game ~= nil, "and the one for the game's own frames")
    if not (main and game) then return end
    for _, d in ipairs({ main, game }) do
        t:eq(d.group, "screen", d.label .. ": under On your screen")
        t:eq(d.topic, "general.windows", d.label .. ": by subject, with the windows")
        t:ok(tostring(d.note):find("not checked in game yet", 1, true) ~= nil, d.label .. ": says it isn't checked in game")
        t:eq(d.frame, nil, d.label .. ": Flow Edit Mode doesn't switch it on")
    end
    quietly(function(screen, applied)
        screen.unitFrames, screen.unitFrameHideGame = nil, nil
        t:ok(main.get() == false, "off at first")
        t:ok(game.get() == true, "the game's frames hidden at first (0.35.993)")
        local ok = pcall(main.set, true)
        t:ok(ok, "ticking it raises no error")
        t:ok(main.get() == true and screen.unitFrames == true, "ticked: on")
        t:eq(applied(), 1, "and the frames follow")
        ok = pcall(main.set, false)
        t:ok(ok and main.get() == false and screen.unitFrames == false, "unticked: off")
        ok = pcall(game.set, true)
        t:ok(ok and game.get() == true and UF.StockHidden(), "the second tick: the game's frames hidden")
        ok = pcall(game.set, false)
        t:ok(ok and not UF.StockHidden(), "unticked: left alone again")
        t:eq(applied(), 4, "each click is followed")
    end)
end)

ns:Register("test", "click: /flow frames switches, sizes and resets Flow Unit Frames", function(t)
    local UF = ns.unitFrames
    t:ok(type(ns.commands.frames) == "function", "/flow frames is there")
    quietly(function(screen, applied)
        screen.unitFrames, screen.unitFrameHideGame, screen.unitFramePlaces = nil, nil, nil
        t:ok(pcall(ns.commands.frames, "on"), "on: no error")
        t:ok(UF.Enabled(), "on")
        t:ok(pcall(ns.commands.frames, "off"), "off: no error")
        t:ok(not UF.Enabled(), "off")
        t:ok(pcall(ns.commands.frames, "game hide"), "game hide: no error")
        t:ok(UF.StockHidden(), "game hide: the game's frames are hidden (while Flow's are on)")
        ns.commands.frames("game show")
        t:ok(not UF.StockHidden(), "game show: they stay")
        ns.commands.frames("text percent")
        t:eq(UF.TextMode(), "percent", "text percent")
        ns.commands.frames("text nonsense")
        t:eq(UF.TextMode(), "percent", "a text mode it doesn't know changes nothing")
        local own = { scale = 0.6, point = { "CENTER", "CENTER", 1, 2 } }
        screen.unitFramePlaces = { player = own }
        ns.commands.frames("scale 1.5")
        t:eq(UF.Scale(), 1.5, "scale 1.5")
        t:eq(UF.ScaleFor(screen.unitFramePlaces.player, UF.Scale()), 1.5, "one size for all: a frame's own is let go")
        t:near(own.point[3] * 1.5, 1 * 0.6, 0.001, "its place on the screen stays (26.53.227: said in units of its new size)")
        ns.commands.frames("reset")
        t:eq(screen.unitFramePlaces, nil, "reset: every place forgotten")
        local before = applied()
        local P, back = ns.editPanes, ns.tests.HudWas()
        P.Close()
        t:ok(pcall(ns.commands.frames, "") and P.Shown("unitframes"), "no word: the window with the samples")
        t:ok(pcall(ns.commands.frames, "config") and not P.Shown(), "config: the same window, away again")
        back()
        -- (0.35.1004 gave it "lock" and "unlock" again: a word it never had stands in.)
        t:ok(pcall(ns.commands.frames, "wobble"), "a word it doesn't have: no error")
        t:eq(applied(), before, "and nothing changes: only the help line")
        t:ok(UF.HELP:find("Edit Mode", 1, true) ~= nil, "the help says how to move them")
    end)
end)

-- 0.35.993: "I turned them on and hit Edit Mode and couldn't edit them (then I think I could)": every frame
-- stands (its unit there or not) in the buttons' edit mode and in Flow Edit Mode, and its handle is up in both.
ns:Register("test", "unitframes: every frame stands to be moved in either edit mode, from the first moment", function(t)
    local UF = ns.unitFrames
    t:ok(UF.Standing(true, false), "Edit buttons: they stand")
    t:ok(UF.Standing(false, true), "Flow Edit Mode: they stand too")
    t:ok(not UF.Standing(false, false), "neither: the game shows each with its unit")
    local E = ns.editMode
    if not E then return end
    local was = E.active
    E.active = true
    local ok, standing = pcall(UF.EditingNow)
    local okK, key = pcall(ns.MoveKeyFor, { edit = true, editAlso = function() return E.active == true end })
    E.active = was
    t:ok(ok and standing == true, "Flow Edit Mode open: the unit frames read it at once")
    t:ok(okK and key == true, "and a unit frame's handle is wanted in it (editAlso)")
    t:ok(ns.MoveKeyFor({ edit = true, editAlso = function() return false end }) == ns.ButtonsEditing(), "otherwise a handle follows Edit buttons as before")
end)

-- 0.35.993 taint: hiding the game's own frames never assigns the game's globals and never hides them (alpha and
-- mouse only, out of a fight, through UF.Apply). Only Flow's own function is stood in for.
ns:Register("test", "taint: hiding the game's player and target frames leaves the game's globals secure", function(t)
    local UF = ns.unitFrames
    for _, name in ipairs({ "PlayerFrame", "TargetFrame" }) do
        local secure = issecurevariable(name)
        t:ok(secure ~= false, name .. " is still the game's own (issecurevariable)")
    end
    t:ok(issecurevariable("RegisterUnitWatch") ~= false, "the game's unit watch function untouched")
    t:ok(type(UF.StockChanged()) == "table", "Flow keeps its own list of what it changed")
    local src = UF.STOCK
    t:ok(#src >= 2 and src[1] == "PlayerFrame" and src[2] == "TargetFrame", "the player and target frames are the ones it hides")
    -- (26.52.19) Keeping them away hooks their SetAlpha: hooksecurefunc leaves it the game's.
    for _, name in ipairs(src) do
        if type(_G[name]) == "table" then
            t:ok(issecurevariable(_G[name], "SetAlpha") ~= false, name .. ".SetAlpha is still the game's own")
        end
    end
end)

-------------------------------------------------------------------------------
-- 26.52.19: "When I show the unit frames for flow, it doesn't seem to hide the wow unit frames." Which go, and
-- that they stay away (Modules/Fade.lua), on stand-in frames of the test's own.
-------------------------------------------------------------------------------
-- A frame that is a plain table: what Fade.lua asks of one, and nothing of the game's.
local function fake(parent, o)
    o = o or {}
    local f = { alpha = o.alpha or 1, click = o.click ~= false, motion = o.motion ~= false, ignore = o.ignore or false, kids = {}, parent = parent }
    function f:GetAlpha() return self.alpha end
    function f:SetAlpha(a) self.alpha = a end
    function f:GetEffectiveAlpha() return self.alpha * ((self.parent and not self.ignore) and self.parent:GetEffectiveAlpha() or 1) end
    function f:IsVisible() return not self.hidden end
    function f:IsMouseClickEnabled() return self.click end
    function f:IsMouseMotionEnabled() return self.motion end
    function f:IsMouseEnabled() return self.click or self.motion end
    function f:EnableMouse(on) self.click, self.motion = on, on end
    function f:SetMouseClickEnabled(on) self.click = on end
    function f:SetMouseMotionEnabled(on) self.motion = on end
    function f:IsIgnoringParentAlpha() return self.ignore end
    function f:SetIgnoreParentAlpha(on) self.ignore = on end
    function f:GetChildren() return unpack(self.kids) end
    function f:GetParent() return self.parent end
    if parent then parent.kids[#parent.kids + 1] = f end
    return f
end
-- A keeper over such frames. -> keeper, world (world.inFight, world.notes, world.frames)
local function keeper(frames)
    local w = { inFight = false, notes = {}, frames = frames }
    w.get = function(name) return w.frames[name] end
    w.fight = function() return w.inFight end
    w.hook = function(f, fn)
        local before = f.SetAlpha
        f.SetAlpha = function(self, a) before(self, a); fn(self, a) end
    end
    w.note = function(name, why) w.notes[#w.notes + 1] = name .. ": " .. why end
    return ns.fade.New(w), w
end
local function has(list, name) for _, n in ipairs(list) do if n == name then return true end end return false end

ns:Register("test", "unitframes: the game's frame goes only where Flow's own stands; what Flow has none of stays", function(t)
    local UF = ns.unitFrames
    local all = {}
    for _, k in ipairs(ns.frameChoices.KINDS) do all[k.key] = true end
    local go, stay = UF.StockPlan(all)
    for _, name in ipairs({ "PlayerFrame", "TargetFrame", "TargetFrameToT", "PetFrame", "PartyFrame", "CompactPartyFrame" }) do
        t:ok(has(go, name) and not has(stay, name), "all of Flow's up: " .. name .. " goes")
    end
    for _, name in ipairs({ "ComboFrame", "TotemFrame", "AlternatePowerBar", "PetFrameHappiness" }) do
        t:ok(has(stay, name) and not has(go, name), name .. " stays: Flow has none")
    end
    for kind in pairs(all) do
        local some = {}
        for k in pairs(all) do some[k] = k ~= kind end
        go, stay = UF.StockPlan(some)
        for _, name in ipairs(UF.STOCK_OF[kind]) do
            t:ok(not has(go, name) and has(stay, name), "Flow's " .. kind .. " off: " .. name .. " stays")
        end
        t:eq(#go + #UF.STOCK_OF[kind], #UF.STOCK, kind .. " off: every other one still goes")
    end
    go = UF.StockPlan({})
    t:eq(#go, 0, "none of Flow's up: none goes")
end)

ns:Register("test", "fade: a frame the game shows again is put away again, in a fight too, and comes back as it was", function(t)
    local player = fake(nil, { alpha = 0.8 })
    local K, w = keeper({ PlayerFrame = player })
    t:ok(K.Set("unit", { "PlayerFrame", "NotHere" }, true), "asked out of a fight: done at once (a name the client lacks is skipped)")
    t:eq(player.alpha, 0, "out of sight")
    t:ok(not player.click and not player.motion, "and not clickable")
    player:SetAlpha(1)
    t:eq(player.alpha, 0, "the game shows it again: away in the same moment")
    w.inFight = true
    player:SetAlpha(0.6)
    t:eq(player.alpha, 0, "in a fight too")
    player.alpha = 0.6   -- (not through SetAlpha: an animation)
    K.Look()
    t:eq(player.alpha, 0, "and by the next look when no call said so")
    w.inFight = false
    player:EnableMouse(true)
    for _ = 1, ns.fade.DEEP do K.Look() end
    t:ok(not player.click, "clickable again by the game: off again within a few looks")
    t:ok(K.Say("PlayerFrame"):find("put back by the game 3 time", 1, true) ~= nil, "the diagnostics count it: " .. K.Say("PlayerFrame"))
    t:eq(#w.notes, 0, "never long in sight: no problem")
    w.inFight = true
    t:ok(not K.Set("unit", { "PlayerFrame" }, false), "no longer asked, in a fight: it waits")
    t:eq(player.alpha, 0, "still away")
    w.inFight = false
    K.Look()
    t:eq(player.alpha, 0.6, "after it: back, at the alpha the game last gave it")
    t:ok(player.click and player.motion, "and clickable")
    player:SetAlpha(1)
    t:eq(player.alpha, 1, "from then on it is the game's")
    t:ok(not K.Busy() and #K.Changed() == 0, "nothing of it is left to look at")
end)

ns:Register("test", "fade: asked in a fight it follows after it; a frame the game makes later goes too", function(t)
    local party = fake()
    local K, w = keeper({ PartyFrame = party })
    w.inFight = true
    t:ok(not K.Set("unit", { "PartyFrame", "CompactPartyFrame" }, true), "in a fight: not yet")
    t:ok(party.alpha == 1 and party.click, "nothing touched")
    w.inFight = false
    K.Apply(true)
    t:eq(party.alpha, 0, "after it: away")
    local raid = fake()
    w.frames.CompactPartyFrame = raid
    K.Look()
    t:ok(raid.alpha == 0 and not raid.click, "made since: away by the next look")
end)

ns:Register("test", "fade: a frame's parts go with it, those Flow has nothing for stay", function(t)
    local target = fake()
    local buff = fake(target, { click = false })
    local loose = fake(target, { ignore = true, click = false, motion = false })
    local tot, combo = fake(target), fake(target, { click = false, motion = false })
    local K = keeper({ TargetFrame = target, TargetFrameToT = tot, ComboFrame = combo })
    K.Set("unit", { "TargetFrame", "TargetFrameToT" }, true, { deep = true, keep = { "ComboFrame" } })
    t:ok(not buff.motion, "a buff on it takes no hovering")
    t:eq(loose:GetEffectiveAlpha(), 0, "a part that didn't follow its frame's alpha does")
    t:ok(tot:GetEffectiveAlpha() == 0 and not tot.click, "the target's target: away")
    t:eq(combo:GetEffectiveAlpha(), 1, "the combo points: still there")
    -- A buff that comes later.
    local late = fake(target)
    for _ = 1, ns.fade.DEEP do K.Look() end
    t:ok(not late.click, "a part made since: not clickable either")
    -- Flow's target's target off: the game's stands, though it sits in the target's frame.
    K.Set("unit", { "TargetFrame" }, true, { deep = true, keep = { "TargetFrameToT", "ComboFrame" } })
    t:ok(tot:GetEffectiveAlpha() == 1 and tot.click, "Flow's off: the game's own is back, and clickable")
    t:eq(target.alpha, 0, "the target's own frame still away")
    K.Set("unit", {}, false)
    t:ok(target.alpha == 1 and target.click, "all off: the target's frame is back")
    t:ok(buff.motion and not buff.click, "its buff takes hovering again, and no clicks, as before")
    t:ok(loose.ignore and not combo.ignore and not tot.ignore, "each part follows its frame, or not, as it did")
end)

-- (26.53.259) Every part of every one of them was gone through at once, 1,700 frames: as a fight began and ended, each five seconds, and each time the unit
-- frames asked for what was so already.
ns:Register("test", "fade: the parts of the frames it hides are looked through some at a time, a fight's start takes what there's time for, and the same asked again costs nothing (26.53.259)", function(t)
    local names, frames, parts, looked = {}, {}, {}, 0
    for i = 1, 9 do
        local n = "Frame" .. i
        local f = fake()
        names[i], frames[n], parts[i] = n, f, fake(f)
        local kids = f.GetChildren
        function f:GetChildren() looked = looked + 1; return kids(self) end
    end
    local K, w = keeper(frames)
    K.Set("unit", names, true, { deep = true })
    t:eq(looked, 9, "asked: all of them")
    looked = 0
    K.Set("unit", { unpack(names) }, true, { deep = true })
    t:eq(looked, 0, "the same asked again: nothing to do")
    for i = 1, 9 do parts[i].click = true end
    local most = 0
    for _ = 1, ns.fade.DEEP do looked = 0; K.Look(); most = math.max(most, looked) end
    t:ok(most <= 3, "at most a few at each look: " .. most)
    local on = 0
    for i = 1, 9 do if parts[i].click then on = on + 1 end end
    t:eq(on, 0, "and after a round every one's")
    -- A fight's start: each takes a millisecond by this clock. One came up since.
    local clock = 0
    w.ms = function() clock = clock + 1; return clock end
    frames.Frame8.hidden = true
    for _ = 1, ns.fade.DEEP do K.Look() end
    frames.Frame8.hidden = nil
    for i = 1, 9 do parts[i].click = true end
    looked = 0
    K.Apply("fight")
    t:ok(looked >= 1 and looked <= ns.fade.FIGHT_MS, "while there's time: " .. looked)
    t:ok(not parts[8].click, "the one that came up since is the first")
    frames.Frame10 = fake()
    local new = fake(frames.Frame10)
    names[10] = "Frame10"
    w.ms = function() clock = clock + 100; return clock end
    w.inFight = true
    K.Set("unit", names, true, { deep = true })
    w.inFight = false
    K.Apply("fight")
    t:ok(frames.Frame10.alpha == 0 and not new.click, "one asked for in the fight goes with its parts at the end of it, time or not")
end)

ns:Register("test", "fade: a frame that keeps showing is a problem once, and a refused call is counted", function(t)
    local f = fake()
    function f:SetAlpha() error("refused") end
    local K, w = keeper({ PlayerFrame = f })
    local ok = pcall(K.Set, "unit", { "PlayerFrame" }, true)
    t:ok(ok, "a call the game refuses raises no error")
    for _ = 1, ns.fade.SHOWS - 1 do K.Look() end
    t:eq(#w.notes, 0, "not at once")
    for _ = 1, 10 do K.Look() end
    t:eq(#w.notes, 1, "in sight for a few looks: on the problems list, once")
    t:ok(w.notes[1] and w.notes[1]:find("PlayerFrame: SetAlpha was refused", 1, true) ~= nil, "with why: " .. tostring(w.notes[1]))
    t:ok(K.Say("PlayerFrame"):find("SetAlpha failed", 1, true) ~= nil, "and the diagnostics say which call: " .. K.Say("PlayerFrame"))
    t:eq(K.Say("Nobody"), "Nobody: not on this client", "one the client lacks says so")
end)

-- 26.53.177: what stands in for one of the game's frames breaks, and the game's comes back, in a fight too.
ns:Register("test", "fade: given back in a fight: in sight at once and left so, its clicks when the fight is over", function(t)
    local you, target = fake(nil, { alpha = 0.8, click = true, motion = true }), fake(nil, { click = true, motion = true })
    local pet, loose = fake(you, { click = true }), fake(you, { ignore = true })
    local K, w = keeper({ PlayerFrame = you, TargetFrame = target, PetFrame = pet })
    K.Set("unit", { "PlayerFrame", "TargetFrame", "PetFrame" }, true, { deep = true })
    t:ok(you.alpha == 0 and pet.alpha == 0 and target.alpha == 0 and not loose.ignore, "all away")
    w.inFight = true
    for _, f in ipairs({ you, target, pet }) do
        for _, m in ipairs({ "EnableMouse", "SetMouseClickEnabled", "SetMouseMotionEnabled" }) do
            local real = f[m]
            f[m] = function(...) if w.inFight then error("blocked in a fight") end return real(...) end
        end
    end
    K.Give("unit", { "PlayerFrame" })
    t:eq(you.alpha, 0.8, "yours is in sight, as it was")
    t:ok(loose.ignore, "its loose part with it")
    t:ok(target.alpha == 0 and pet.alpha == 0, "the others stay away")
    t:ok(not you.click, "its clicks can't come yet")
    for _ = 1, 10 do K.Look() end
    you:SetAlpha(1)
    t:eq(you.alpha, 1, "nobody puts it away again, and the game may change it")
    t:eq(#w.notes, 0, "which is no problem")
    t:ok(K.Say("PlayerFrame"):find("given back", 1, true) ~= nil and not K.Say("PlayerFrame"):find("failed", 1, true), K.Say("PlayerFrame"))
    w.inFight = false
    K.Apply(true)
    t:ok(you.click and you.motion and you.alpha == 1, "over: clicks too")
    t:ok(target.alpha == 0 and not target.click, "the other is still away")
    K.Set("unit", { "PlayerFrame", "TargetFrame" }, true, { deep = true })
    t:ok(you.alpha == 0 and not you.click, "asked away again: away")
end)

ns:Register("test", "fade: a part given back in a fight is in sight though the frame it sits in stays away", function(t)
    local you = fake(nil, { click = true })
    local pet = fake(you, { click = true })
    local K, w = keeper({ PlayerFrame = you, PetFrame = pet })
    K.Set("unit", { "PlayerFrame", "PetFrame" }, true, { deep = true })
    w.inFight = true
    K.Give("unit", { "PetFrame" })
    t:ok(pet.alpha == 1 and pet.ignore and you.alpha == 0, "your pet's shows, yours doesn't")
    w.inFight = false
    K.Apply(true)
    t:ok(pet.alpha == 1 and pet.ignore and pet.click and not you.click, "after it as well, with its clicks")
    K.Set("unit", {}, false)
    t:ok(you.alpha == 1 and you.click and not pet.ignore, "all back: as they were")
    t:runs("one nobody had asked for", K.Give, "nobody", { "PlayerFrame" })
end)

ns:Register("test", "fade: asked away again in the same fight, it goes when the fight is over", function(t)
    local you = fake(nil, { click = true })
    local K, w = keeper({ PlayerFrame = you })
    K.Set("unit", { "PlayerFrame" }, true)
    w.inFight = true
    K.Give("unit", { "PlayerFrame" })
    K.Set("unit", { "PlayerFrame" }, true)
    t:eq(you.alpha, 1, "still in sight")
    w.inFight = false
    K.Apply(true)
    t:ok(you.alpha == 0 and not you.click, "over: away")
end)

ns:Register("test", "fade: one frame that can't be put back, or is gone, keeps none of the others", function(t)
    local a, b, c = fake(nil, { click = true }), fake(nil, { click = true }), fake(nil, { click = true })
    local K, w = keeper({ A = a, B = b, C = c })
    local slips = 0
    w.slip = function() slips = slips + 1 end
    K.Set("unit", { "A", "B", "C" }, true)
    -- B errors at every call and isn't there by name any more; a look at the help tips errors too.
    for k in pairs(b) do if type(b[k]) == "function" then b[k] = function() error("gone") end end end
    setmetatable(b, { __index = function() error("gone") end })
    w.frames.B = nil
    w.held = function() error("no tips") end
    t:runs("all asked back", K.Set, "unit", {}, false)
    t:ok(a.alpha == 1 and a.click and c.alpha == 1 and c.click, "the other two are back whole")
    t:ok(slips > 0 or K.Say("B") ~= nil, "and it's told")
    t:eq(#K.Changed(), 0, "none is left behind")
end)

-- 26.52.24: the seven bag buttons on Flow Problems at every load.
ns:Register("test", "fade: a frame with a SetAlpha of its own fades whole, and comes back as it was", function(t)
    -- As the game's item buttons: SetAlpha on the button dims its picture, the widget's own is under it.
    local b, picture = fake(nil, { alpha = 0.9 }), { alpha = 1 }
    local widget = {}
    for _, m in ipairs({ "SetAlpha", "GetAlpha" }) do widget[m] = b[m]; b[m] = nil end
    setmetatable(b, { __index = widget })
    function b:SetAlpha(a) picture.alpha = a end
    local K, w = keeper({ CharacterBag0Slot = b })
    K.Set("bags", { "CharacterBag0Slot" }, true)
    t:eq(b:GetAlpha(), 0, "the button itself is out of sight, not only its picture")
    t:eq(picture.alpha, 1, "its picture's own alpha is left alone")
    for _ = 1, 10 do K.Look() end
    b:SetAlpha(0.5)
    t:eq(b:GetAlpha(), 0, "the game dims its picture: the button stays away")
    t:eq(#w.notes, 0, "no problem")
    local said = K.Say("CharacterBag0Slot")
    t:ok(said:find("put back by the game 0 time", 1, true) ~= nil and said:find("a SetAlpha of its own", 1, true) ~= nil, "nothing put it back: " .. said)
    K.Set("bags", {}, false)
    t:eq(b:GetAlpha(), 0.9, "back at its own alpha")
    t:eq(picture.alpha, 0.5, "and its picture at what the game gave it")
end)

ns:Register("test", "fade: only a frame that is drawn is a problem", function(t)
    local bar = fake()
    local inside, out = fake(bar), fake()
    for _, f in ipairs({ inside, out }) do function f:SetAlpha() end end   -- (neither follows SetAlpha)
    local K, w = keeper({ Bar = bar, Inside = inside, Out = out })
    K.Set("bags", { "Bar", "Inside", "Out" }, true)
    for _ = 1, 10 do K.Look() end
    t:eq(inside:GetAlpha(), 1, "the one inside still says 1")
    t:eq(inside:GetEffectiveAlpha(), 0, "and is drawn at 0: the bar it sits in is away")
    t:eq(#w.notes, 1, "one problem")
    t:ok((w.notes[1] or ""):find("Out: its alpha doesn't follow SetAlpha", 1, true) ~= nil, "the one that really shows, with why: " .. tostring(w.notes[1]))
    t:ok(K.Say("Inside"):find("alpha 1.00 (drawn at 0.00)", 1, true) ~= nil, "the diagnostics tell own and drawn apart: " .. K.Say("Inside"))
    -- The bar comes back for good (nothing Flow does holds it): now both are in sight.
    function bar:SetAlpha() end
    bar.alpha = 1
    for _ = 1, ns.fade.SHOWS + 1 do K.Look() end
    t:eq(#w.notes, 3, "the bar in sight again: it and the one inside are problems too")
    -- Not up: not seen, whatever its alpha.
    local hidden = fake()
    function hidden:SetAlpha() end
    function hidden:IsVisible() return false end
    local K2, w2 = keeper({ Hidden = hidden })
    K2.Set("bags", { "Hidden" }, true)
    for _ = 1, 10 do K2.Look() end
    t:eq(#w2.notes, 0, "one that isn't up is no problem")
end)

ns:Register("test", "fade: the diagnostics say what put a frame back", function(t)
    local F = ns.fade
    local bs = string.char(92)
    t:eq(F.Caller("[Interface/AddOns/Flow/Modules/Fade.lua]:9: in function <x>\n[C]: in function 'SetAlpha'\n[Interface/AddOns/Blizzard_X/Y.lua]:12: in function <y>"),
        "Blizzard_X/Y.lua:12", "the first file that isn't the fade's")
    t:eq(F.Caller("Interface" .. bs .. "AddOns" .. bs .. "Blizzard_X" .. bs .. "Y.lua:7: in main chunk"), "Blizzard_X/Y.lua:7", "the other way a stack is written")
    t:eq(F.Caller("[C]: ?"), nil, "nothing to tell")
    t:eq(F.Caller(nil), nil, "no stack")
    local f = fake()
    local K, w = keeper({ Bar = f })
    w.who = function() return "Blizzard_X/Y.lua:12" end
    K.Set("bags", { "Bar" }, true)
    f:SetAlpha(1)
    t:ok(K.Say("Bar"):find("last by a SetAlpha call from Blizzard_X/Y.lua:12", 1, true) ~= nil, "a call: from where. " .. K.Say("Bar"))
    f.alpha = 1
    K.Look()
    t:ok(K.Say("Bar"):find("last with no SetAlpha call seen", 1, true) ~= nil, "none: that is said. " .. K.Say("Bar"))
end)

ns:Register("test", "click: Flow Unit Frames say once where WoW's own went; the hide tick is on their page, under All", function(t)
    local UF = ns.unitFrames
    t:eq(UF.OnWords(false, false, true), nil, "said before, no fight: nothing")
    t:eq(UF.OnWords(true, false, false), nil, "WoW's own aren't hidden: nothing to say")
    local words = UF.OnWords(true, false, true)
    t:ok(words and words:find("hidden", 1, true) and words:find(UF.HIDE_LABEL, 1, true), "the first time: hidden, and the tick that brings them back")
    t:ok((UF.OnWords(false, true, true) or ""):find("when it's over", 1, true), "in a fight: it follows after it")
    local said = {}
    quietly(function(screen, applied)
        with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
            with(UF, "Testing", function() return false end, function()
                screen.unitFrames, screen.unitFrameHideGame, screen.unitFrameTold = nil, nil, nil
                UF.SayOn(false)
                UF.SayOn(false)
                t:eq(#said, 1, "turned on twice: said once")
                t:ok(screen.unitFrameTold == true, "and remembered")
            end)
        end)
        local PG, d = ns.framePage, nil
        local picked = PG.picked
        PG.picked = PG.ALL
        for _, r in ipairs(PG.Rows()) do for _, x in ipairs(r.ticks or {}) do if x.key == "hide" and x.of == "units" then d = x end end end
        PG.picked = picked
        t:ok(d and d.get() == true, "the page has the tick, on at first")
        if d then
            local before = applied()
            d.set(false)
            t:ok(screen.unitFrameHideGame == false and not UF.StockHidden() and applied() == before + 1, "off: WoW's own stay, and the frames follow")
            d.set(true)
            t:ok(UF.StockHidden(), "on again: hidden")
        end
    end)
    local okL, lines = pcall(UF.Lines)
    t:ok(okL and type(lines) == "table" and #lines >= 2, "the diagnostics' lines build: " .. tostring(okL and #lines or lines))
end)

-- 0.35.994: "The click casting tooltips that show up are really nice, and I don't see them on the Flow unit frames."
-- The same card (Modules/ClickHint.lua) comes up over Flow Unit Frames: the mouse over one reads as its unit.
ns:Register("test", "click: the click-casting card comes up over Flow Unit Frames, as over the game's", function(t)
    local CH = ns.clickHint
    for _, unit in ipairs({ "player", "target", "party1" }) do
        t:eq(CH.UnitOf("FlowUnitFrame_" .. unit, unit), unit, "Flow Unit Frames' " .. unit .. ": the card")
        t:eq(CH.UnitOf(unit == "player" and "PlayerFrame" or "TargetFrame", unit), unit, "the game's: still the card")
    end
    t:eq(CH.UnitOf("FlowButton4", "player"), nil, "Flow's buttons: still no card")
    -- What the card says over one: the same rows, from the same code (a binding stood in for, passed as values).
    local okR, rows = pcall(CH.Rows, { { button = "BUTTON1", modifiers = 1, type = 1, actionID = 774 } }, { SHIFT = true },
        function() return { SHIFT = true } end, function() return "Rejuvenation" end, function() return 136081 end, function() return nil end)
    t:ok(okR and type(rows) == "table" and rows[1] ~= nil and rows[1].text == "Rejuvenation", "the card says what the click casts")
    local okP = pcall(CH.Paint, okR and rows or nil)
    pcall(CH.Paint, nil)
    t:ok(okP, "and painted without an error")
end)

-- 26.51.22: "The tooltip that shows for the click casting shows left, right, and then middle ... The middle
-- should be in between the left and right mouse buttons." The buttons as they sit on the mouse, one order
-- for the card and /flow clicks; a button past 5 is kept, after the others.
ns:Register("test", "clicks: the card and /flow clicks list the buttons as they sit on the mouse (middle between left and right)", function(t)
    local CH, CC = ns.clickHint, ns.clickCheck
    local function spell(button, id) return { button = button, modifiers = 1, type = 1, actionID = id } end
    local names = { [1] = "Left", [2] = "Right", [3] = "Middle", [4] = "Four", [6] = "Six" }
    local binds = { spell("BUTTON2", 2), spell("BUTTON6", 6), spell("BUTTON4", 4), spell("BUTTON3", 3), spell("BUTTON1", 1) }
    local ok, rows = pcall(CH.Rows, binds, { SHIFT = true }, function() return { SHIFT = true } end,
        function(id) return names[id] end, function() return nil end, function() return nil end)
    t:ok(ok and type(rows) == "table", "the rows build: " .. tostring(rows))
    local got = {}
    for i, r in ipairs(ok and rows or {}) do got[i] = r.button .. "=" .. r.text end
    t:eq(table.concat(got, " "), "LMB=Left MMB=Middle RMB=Right MB4=Four MB6=Six", "left, middle, right, 4, then 6 (kept)")
    -- The game's own spelling sorts the same.
    local okG, rowsG = pcall(CH.Rows, { spell("RightButton", 2), spell("MiddleButton", 3), spell("LeftButton", 1) }, { SHIFT = true },
        function() return { SHIFT = true } end, function(id) return names[id] end, function() return nil end, function() return nil end)
    t:ok(okG and rowsG[1] and rowsG[1].button == "LMB" and rowsG[2].button == "MMB" and rowsG[3].button == "RMB", "LeftButton, MiddleButton, RightButton: same order")
    t:eq(table.concat(CC.SortButtons({ "BUTTON5", "BUTTON10", "BUTTON2", "BUTTON6", "BUTTON3", "BUTTON1", "BUTTON4" }), " "),
        "BUTTON1 BUTTON3 BUTTON2 BUTTON4 BUTTON5 BUTTON6 BUTTON10", "the shared order: higher buttons by number, 10 after 6")
    t:eq(table.concat(CH.ORDER, " "), "BUTTON1 BUTTON3 BUTTON2 BUTTON4 BUTTON5", "the card's own list agrees")
    -- /flow clicks: the plain clicks first, then each set of keys, the buttons in the same order within each.
    local report = CC.Report({ spell("BUTTON2", 2), { type = 3, actionID = 2, button = "BUTTON2", modifiers = 0 }, spell("BUTTON6", 6),
            spell("BUTTON3", 3), { type = 3, actionID = 1, button = "BUTTON1", modifiers = 0 }, spell("BUTTON1", 1) },
        function(id) return names[id] end, function(m) return m == 0 and "" or "Shift + " end)
    t:eq(report[1], "Left button: Target", "plain left first")
    t:eq(report[2], "Right button: Open menu", "then plain right")
    t:eq(report[3], "Shift + Left button: casts Left", "Shift: left")
    t:eq(report[4], "Shift + Middle button: casts Middle", "then middle")
    t:eq(report[5], "Shift + Right button: casts Right", "then right")
    t:eq(report[6], "Shift + Mouse button 6: casts Six", "then button 6, named")
end)

ns:Register("test", "unitframes: which frames stand, numbers or percent, size, lock", function(t)
    local UF = ns.unitFrames
    t:ok(UF.ShowsIn(nil, "party2") and UF.ShowsIn({}, "target") and not UF.ShowsIn(nil, "focustarget") and UF.ShowsIn({ focustarget = true }, "focustarget"), "nothing saved: every frame stands but the focus's target")
    t:ok(not UF.ShowsIn({ party = false }, "party3") and UF.ShowsIn({ party = false }, "player"), "the party off: every party frame, no other")
    t:eq(ns.frameChoices.KindOf("party4"), "party", "party4 is the party")
    t:eq(ns.frameChoices.KindOf("targettarget"), "targettarget", "the others are their own kind")
    t:near(UF.Stepped({ scale = 1 }, 1, 0.1), 1.1, 0.01, "bigger by a tenth")
    t:near(UF.Stepped(nil, 1.2, -0.1), 1.1, 0.01, "from the size for all when it has none of its own")
    t:ok(UF.Stepped({ scale = 0.5 }, 1, -0.5) >= 0.5, "never below the smallest")
    for _, p in ipairs(UF.PER_CHAR) do
        local found = false
        for path in ns:Each("charData") do if path == p then found = true end end
        t:ok(found, p .. " is kept per character")
    end
end)

ns:Register("test", "click: a unit frame's own menu is short: show it, its size, its first place, and the way to its choices (26.53.205)", function(t)
    local UF = ns.unitFrames
    quietly(function(screen, applied)
        local ok, rows = pcall(UF.MenuRows, "party2")
        t:ok(ok and type(rows) == "table" and #rows == 7 and rows[1].text == "Party 2", "seven rows, and whose it is at the top")
        rows = ok and rows or {}
        local function row(kind, key, val)
            for _, r in ipairs(rows) do if r.kind == kind and (not key or r[key] == val) then return r end end
        end
        local party = row("show", "unitKind", "party")
        t:ok(party and party.checked, "Your party: ticked at first")
        local before = applied()
        t:ok(party and pcall(party.func), "clicking it is no error")
        t:ok(screen.unitFrameShow and screen.unitFrameShow.party == false and not UF.Shows("party1"), "the party frames are off")
        t:ok(applied() > before, "and the frames follow")
        t:ok(party and pcall(party.func) and UF.Shows("party1") and screen.unitFrameShow == nil, "on again, nothing left saved")

        local size = row("size")
        t:eq(size and size.says(), "100%", "one row for its size")
        t:ok(size and pcall(size.step, 1), "+ is no error")
        local own = screen.unitFramePlaces and screen.unitFramePlaces.party2
        t:ok(own and own.scale and own.scale > UF.Scale() and size.says() == "110%", "this frame alone is bigger")
        t:ok(pcall(size.step, -1) and pcall(size.step, -1) and size.says() == "90%", "- twice: smaller")
        local same = row("samesize")
        t:ok(same and same.text == "Back to 100%" and pcall(same.func) and size.says() == "100%", "the size of the others again")
        t:runs("the menu opens", UF.OpenMenu, "party2")
        local b = ns.menu._StepsOf(3)
        t:ok(b and b.less:IsShown() and b.more:IsShown() and b.says:GetText() == "100%", "its row: -, the percent, +")
        if b then
            t:runs("a click on +", b.more:GetScript("OnClick"), b.more)
            t:ok(b.says:GetText() == "110%" and ns.menu.IsUp(), "one step, said at once, and the menu stays")
            t:runs("a click on -", b.less:GetScript("OnClick"), b.less)
        end
        ns.menu:Close()
        local place = { "CENTER", "CENTER", 1, 2 }
        screen.unitFramePlaces = { player = { point = place }, party2 = { point = place, scale = 1.2 } }
        local home = row("home")
        t:ok(home and pcall(home.func) and screen.unitFramePlaces.party2.point == nil and screen.unitFramePlaces.party2.scale == 1.2 and screen.unitFramePlaces.player.point == place,
            "its first place: this one's only, its size stays")
        local asked
        with(ns.framePage, "Open", function(kind) asked = kind end, function()
            local all = row("samples")
            t:ok(all and pcall(all.func) and asked == "party", "every choice: the page, at the party's")
            t:ok(pcall(ns.commands.frames, "menu target") and asked == "target", "/flow frames menu target: the page, at your target's")
        end)
    end)
end)

ns:Register("test", "click: /flow frames lock, unlock, show and hide a kind; the lock tick", function(t)
    local UF = ns.unitFrames
    quietly(function(screen)
        t:ok(pcall(ns.commands.frames, "lock") and UF.Locked(), "/flow frames lock")
        t:ok(pcall(ns.commands.frames, "unlock") and not UF.Locked(), "/flow frames unlock")
        t:ok(pcall(ns.commands.frames, "hide pet") and not UF.Shows("pet"), "/flow frames hide pet")
        t:ok(pcall(ns.commands.frames, "show pet") and UF.Shows("pet"), "/flow frames show pet")
        t:ok(screen.unitFrameShow == nil or next(screen.unitFrameShow) == nil, "nothing left off")
        local def
        for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == UF.LOCK_LABEL then def = d end end
        t:ok(def ~= nil and def.group == "screen", "Lock Flow Unit Frames is under On your screen")
        if def then
            t:ok(pcall(def.set, true) and def.get() and screen.unitFrameLocked == true, "ticked: locked")
            t:ok(pcall(def.set, false) and not def.get(), "unticked")
        end
    end)
end)

-------------------------------------------------------------------------------
-- 26.53.148: drawn by the nameplates' own code, in one window with them
-------------------------------------------------------------------------------
-- fn(db) with the sizes and looks as they come, put back after.
local function plain(fn)
    local S, was, threat = ns.plateSlim, ns.db.plateOwn, ns.db.plateThreat.off
    ns.db.plateOwn, ns.db.plateThreat.off = { on = false, words = "above" }, nil
    local ok, err = pcall(withScreen, function(screen) fn(ns.db.plateOwn, screen) end)
    ns.db.plateOwn, ns.db.plateThreat.off = was, threat
    S.Again()
    if not ok then error(err, 0) end
end

ns:Register("test", "unitframes: the slim look is a nameplate's drawing, with a line for power and the level (26.53.148)", function(t)
    local UF, S = ns.unitFrames, ns.plateSlim
    plain(function(_, screen)
        screen.unitFrameText = nil
        ns.frameChoices.Set("player", "look", "slim")
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetPoint("CENTER")
        local p = UF.Draw(f, "player")
        t:ok(S.all[p] and p.power and not p.bar, "drawn by the nameplates' code; power in the threat's place")
        local L = p.lay
        t:near(L.side, L.above + L.health + L.gap + L.threat + L.edge, 0.01, "as tall as its lines, with no room for combo points")
        local w, h = UF.Extent(p)
        t:ok(w > p.wide * p:GetScale() and math.abs(h - L.side * p:GetScale()) < 0.01, "its button has room for all of it")
        S.Name(p, "Somebody")
        UF.Numbers(p, nil, 1249, 2010)
        t:ok(p.nums.health:GetText() == "1.24K (62%)" and p.nums.health:IsShown(), "health as on a nameplate")
        UF.Numbers(p, nil, 0, 2010, "Dead")
        t:eq(p.nums.health:GetText(), "Dead", "dead says so")
        UF.Numbers(p, nil, 1249, 2010)
        t:eq(p.nums.health:GetText(), "1.24K (62%)", "and the number again")
        screen.unitFrameText = "current"
        S.PlaceWords(p)
        UF.Numbers(p, nil, 1249, 2010)
        t:eq(p.nums.health:GetText(), "1.24K", "what's left only")
        screen.unitFrameText = "none"
        S.PlaceWords(p); UF.Numbers(p, nil, 1249, 2010)
        t:ok(not p.nums.health:IsShown() and not p.nums.percent:IsShown(), "none: none")
        UF.Numbers(p, nil, 0, 2010, "Ghost")
        t:ok(p.nums.health:IsShown() and p.nums.health:GetText() == "Ghost", "a ghost says so all the same")
        UF.Numbers(p, nil, 1249, 2010)
        local now = GetTime() * 1000
        S.Cast(p, { name = "Healing Wave", start = now, finish = now + 2000, locked = false })
        t:ok(p.spell:GetText() == "Healing Wave" and p.spell:IsShown() and p.cast:IsShown() and p.right:IsShown() and p.nums.health:IsShown() == (p.what ~= ""), "a cast takes the name's place")
        S.CastOver(p)
        t:ok(p.name:GetText() == "Somebody" and p.name:IsShown() and not p.spell:IsShown(), "and gives it back")
        screen.unitFrameText = nil
        local slim = p.lay.side * p:GetScale()
        UF.Dress(p, "player", 1.4)
        UF.Numbers(p, nil, 1249, 2010)
        t:ok(p.words and p.nums.health:GetText() == "1.24K/2.01K" and p.nums.percent:GetText() == "62%" and p.nums.percent:IsShown(), "made taller: both numbers, in its bar")
        t:ok(p.lay.side * p:GetScale() > slim, "and higher by itself")
        UF.Dress(p, "player", 1)
        t:ok(p.words == (S.Size().words or false), "smaller again: over the bars again")
        S.all[p] = nil
        f:Hide()
    end)
end)

-- (26.53.275) The game refuses to be asked for the nameplate of somebody's target: that error gave the focus' target's frame back to the game.
ns:Register("test", "unitframes: nobody's target is asked for a nameplate, and its raid mark costs no error (26.53.275)", function(t)
    local UF, O, Q = ns.unitFrames, ns.plateOwn, ns.plateSquare
    local HID, asked, refused = { "a hidden value" }, {}, Q.refused
    Q.refused = nil
    local function plateFor(unit)
        if unit:find(".target$") then error("Target-of-target unit tokens are not allowed for this call.") end
        asked[#asked + 1] = unit
        return nil
    end
    ns.tests.With(O, "MarkOf", function() return HID end, function() ns.tests.With(O, "PlateFor", plateFor, function()
        ns.tests.With(Q, "Hidden", function(v) return rawequal(v, HID) end, function()
            for _, unit in ipairs(UF.UNITS) do t:runs(unit, UF.Mark, unit) end
            for _, unit in ipairs({ "targettarget", "focustarget", "party1target", "raid12target", "mouseovertarget", "nameplate3target" }) do t:eq(O.PlateOf(unit), nil, unit) end
        end)
    end) end)
    Q.refused = refused
    local all = " " .. table.concat(asked, " ") .. " "
    t:ok(all:find(" target ", 1, true) and all:find(" focus ", 1, true) and all:find(" party1 ", 1, true) and all:find(" boss1 ", 1, true), "everybody else still is")
end)

ns:Register("test", "unitframes: a raid mark the game hides is drawn only where its nameplate shows one (26.53.148)", function(t)
    local UF, O, Q = ns.unitFrames, ns.plateOwn, ns.plateSquare
    local HID = { "a hidden value" }
    local mark, shown, refused = HID, true, Q.refused
    Q.refused = nil
    local plate = { UnitFrame = { RaidTargetFrame = { IsShown = function() return shown end } } }
    local was = { O.MarkOf, O.PlateOf, Q.Hidden }
    O.MarkOf, O.PlateOf, Q.Hidden = function() return mark end, function() return plate end, function(v) return rawequal(v, HID) end
    local ok, err = pcall(function()
        t:ok(rawequal(UF.Mark("target"), HID), "hidden, and its nameplate shows one: handed on")
        shown = false
        t:eq(UF.Mark("target"), nil, "its nameplate shows none: none")
        plate = nil
        t:eq(UF.Mark("target"), nil, "no nameplate to tell by: none")
        mark = 4
        t:eq(UF.Mark("target"), 4, "one that can be read needs none")
        mark = 0
        t:eq(UF.Mark("target"), nil, "0 is none")
    end)
    O.MarkOf, O.PlateOf, Q.Hidden = was[1], was[2], was[3]
    Q.refused = refused
    if not ok then error(err, 0) end
end)

