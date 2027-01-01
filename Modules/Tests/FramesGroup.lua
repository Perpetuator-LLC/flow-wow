-- Self-tests for the party's and the raid's part of Flow Unit Frames (Modules/Frames/: Acts, Signs, Sample, Raid).
-- Same harness as Modules/Tests.lua. No secure frame is made or changed: the game's group header (RF.NewHeader) and its aura container
-- (AR.NewBox) are stood in for by plain frames.

local _, ns = ...
local with = ns.tests.With
local C, AR, AC, GS, RF, SM, UF, S = ns.frameChoices, ns.auraArea, ns.frameActs, ns.groupSigns, ns.raidFrames, ns.frameSample, ns.unitFrames, ns.plateSlim

local function knows(...) local has = {}; for _, s in ipairs({ ... }) do has[s] = true end; return function(s) return has[s] == true end end

ns:Register("test", "frames: the buffs you give are your class's own list, by the spells you know", function(t)
    local druid = AC.Of("DRUID").groupBuffs
    local spots = AC.Spots(druid, knows("Mark of the Wild"))
    t:ok(#spots == 1 and spots[1].names["Mark of the Wild"] and spots[1].names["Gift of the Wild"], "a druid with Mark: one to look for, and Gift counts as it")
    t:eq(#AC.Spots(druid, knows("Mark of the Wild", "Thorns")), 2, "and Thorns")
    spots = AC.Spots(AC.Of("PALADIN").groupBuffs, knows("Blessing of Might", "Blessing of Wisdom"))
    t:ok(#spots == 1 and spots[1].spell == "Blessing of Might" and spots[1].names["Greater Blessing of Kings"], "a paladin: one for all blessings, whoever's")
    t:ok(AC.For(spots[1], { kind = "melee" }) and AC.For(spots[1], { kind = "caster" }) and not AC.For(AC.Spots(AC.Of("MAGE").groupBuffs, knows("Arcane Intellect"))[1], { class = "WARRIOR" }),
        "a warrior is never missing Arcane Intellect")
    t:eq(#AC.Spots(AC.Of("ROGUE").groupBuffs, knows("Mark of the Wild")), 0, "a class with none: none")
    for _, class in ipairs({ "DRUID", "PALADIN", "PRIEST", "MAGE" }) do
        for _, rule in ipairs(AC.Of(class).groupBuffs) do
            for _, name in ipairs(rule.aura or { rule.spell }) do t:ok(AC.IDS[name] and #AC.IDS[name] > 0, class .. ": the ranks of " .. name .. " are known by number") end
        end
    end
    for _, class in ipairs({ "DRUID", "PALADIN", "PRIEST", "MAGE", "SHAMAN" }) do
        local _, n = AC.Kinds(AC.Of(class).dispels, function() return true end)
        t:ok(n > 0, class .. " takes something off")
    end
end)

ns:Register("test", "frames: a buff is known by its numbers, and one Flow didn't have is learned", function(t)
    local function info(id) return id == 1126 and "Mark of the Wild" or id == 5232 and "Something else" or nil end
    local ids = AC.IdsOf({ ["Mark of the Wild"] = true }, info)
    t:ok(ids[1126] and not ids[5232] and ids[6756], "one that's another spell here is left out, one the game doesn't name stays")
    local screen = ns.db.screen or {}
    ns.db.screen = screen
    local was = screen.buffNumbers
    screen.buffNumbers = nil
    local ok, err = pcall(function()
        t:ok(not AC.Learn("Thorns", 467) and screen.buffNumbers == nil, "known already: nothing saved")
        t:ok(AC.Learn("Thorns", 900467) and not AC.Learn("Thorns", 900467) and not AC.Learn("Thorns", nil), "a new one, once")
        t:ok(AC.IdsOf({ Thorns = true }, info, AC.Learned())[900467], "and it counts from then on")
    end)
    screen.buffNumbers = was
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: missing is only said when it's known; too far is a question mark, dead and offline nothing", function(t)
    local function f(more) local out = { there = true, friend = true, seen = true }; for k, v in pairs(more or {}) do out[k] = v end return out end
    t:eq(GS.Say(f(), true, false, true, nil), "missing", "the game covers it when it's there: the red sign lies under")
    t:eq(GS.Say(f(), true, false, false, nil), "unknown", "nobody covers it and the game doesn't say: a question mark, never missing")
    t:eq(GS.Say(f(), true, false, false, false), "missing", "the game says no: missing")
    t:eq(GS.Say(f(), true, false, false, true), "there", "the game says yes: there")
    t:eq(GS.Say(f(), true, false, true, true), nil, "and where its own icon shows it, nothing under that")
    t:eq(GS.Say(f({ seen = false }), true, false, true, nil), "unknown", "too far for the game to tell")
    t:ok(GS.Say(f({ dead = true }), true, false, true) == nil and GS.Say(f({ offline = true }), true, false, true) == nil, "dead, offline: nothing")
    t:ok(GS.Say(f(), false, false, true) == nil and GS.Say(f(), true, true, true) == nil, "not one for them, or they have a stronger one: nothing")
    t:ok(GS.Say(f({ friend = false }), true, false, true) == nil and GS.Say({ there = false }, true, false, true) == nil, "an enemy, nobody: nothing")
end)

-- An area of buffs on a plain frame, with everything of the game's stood in for. told: what the game's container was told.
local function area(unit, fn)
    local told, was, can = {}, AR.stats, GS.can
    AR.stats, GS.can = { made = 0, refused = 0 }, nil
    local f = CreateFrame("Frame", nil, UIParent)
    f.unit = unit
    local spots = AC.Spots(AC.Of("DRUID").groupBuffs, knows("Mark of the Wild", "Thorns"))
    for _, s in ipairs(spots) do s.ids = { [1126] = true } end
    local facts = { there = true, friend = true, dead = false, offline = false, seen = true }
    local has = {}
    local box = setmetatable({ SetFrameLevel = function() end }, { __index = function(_, method) return function(_, ...) told[method] = { ... }; told[#told + 1] = method end end })
    local ok, err = pcall(with, AC, "Gives", function() return spots end, function()
        with(AC, "Person", function() return { unit = unit, kind = "melee", class = "ROGUE" } end, function()
            with(GS, "Facts", function(_, out) for k, v in pairs(facts) do out[k] = v end return out end, function()
                with(ns.rotation, "AuraOn", function(_, names) return has[names.Thorns and 2 or 1], 0, nil end, function()
                    with(GS, "fight", false, function()
                        fn(f, told, facts, has, box)
                    end)
                end)
            end)
        end)
    end)
    AR.stats, GS.can = was, can
    f:Hide()
    if not ok then error(err, 0) end
end
local WATCH = { buffs = "on", buffSize = 12, buffWhich = "watch", buffCount = 8 }
ns:Register("test", "frames: the buffs you give: a sign for each, the game's own icon over it", function(t)
    area("party1", function(f, told, facts, _, box)
        with(AR, "NewBox", function() return box end, function()
            local a = AR.New(f, false)
            AR.Dress(a, WATCH, 90, 32, 0, 0)
            t:ok(told.AddAuraSlot and told.AddAuraSlot[1] == "buff2" and told.AddAuraSlot[3].candidateFilters.includeSpellIDs[1126], "a place for each, by number")
            t:eq(told.SetUnit[1], "party1", "on that person")
            AR.Update(a, true)
            t:ok(a.signs[1].look == "missing" and a.signs[2].look == "missing" and a.signs[1]:IsShown(), "the red signs lie under")
            facts.seen = false
            AR.Update(a, true)
            t:ok(a.signs[1].look == "unknown" and a.signs[1].ask:IsShown(), "too far: a question mark")
            facts.dead = true
            AR.Update(a, true)
            t:ok(not a.signs[1]:IsShown() and not a.signs[2]:IsShown(), "dead: nothing")
            f.unit = "raid7"
            AR.Whose(a)
            t:eq(told.SetUnit[1], "raid7", "somebody else: the game looks there")
            AR.Dress(a, { buffs = "on", buffSize = 12, buffWhich = "all", buffCount = 8 }, 90, 32, 0, 0)
            t:ok(a.spots == nil and told.SetAuraSlotEnabled[2] == false and told.AddAuraGroup, "every buff instead: the places are closed")
            t:eq(AR.stats.refused, 0, "nothing refused. " .. tostring(AR.stats.why))
        end)
    end)
end)
ns:Register("test", "frames: where the game covers no sign, a fight makes it a question mark", function(t)
    area("party1", function(f, _, _, has)
        with(AR, "NewBox", function() error("not here") end, function()
            local a = AR.New(f, false)
            AR.Dress(a, WATCH, 90, 32, 0, 0)
            t:ok(a.slots == nil and GS.can == false, "no container")
            with(ns.inside, "stand", nil, function()
                has[1], has[2] = true, false
                AR.Update(a, true)
                if InCombatLockdown() then return end
                t:ok(a.signs[1].look == "there" and a.signs[2].look == "missing", "out of a fight the game says")
                GS.fight = true
                AR.Update(a, true)
                t:ok(a.signs[1].look == "unknown" and a.signs[2].look == "unknown", "in one it doesn't: never missing")
            end)
        end)
    end)
end)

ns:Register("test", "frames: where a raid's groups stand", function(t)
    local P = RF.Plan(90, 32, 0, 0, 0, 0, false)
    t:ok(P.point == "TOP" and P.y == -3 and P.gx == 96 and P.gy == 0, "under one another, the groups side by side")
    local w, h = RF.Size(P, 90, 32, 2)
    t:ok(w == 186 and h == 172, "two groups of five")
    P = RF.Plan(90, 32, 0, 24, 0, 0, true)
    t:ok(P.point == "LEFT" and P.x == 27 and P.gy == -38, "in rows, with room for what stands beside each")
    w, h = RF.Size(P, 90, 32, 2)
    t:ok(w == 5 * 90 + 4 * 27 and h == 70, "two rows")
    local one = AR.Plan({ where = "on", size = 22, count = 1, harm = true }, 90, 32)
    t:ok(one.point == "RIGHT" and one.rel == "RIGHT" and one.x < 0 and one.flow == "TOPRIGHT" and one.deep == 0, "a debuff on the frame: at its right end")
    one = AR.Plan({ where = "on", size = 12, count = 2 }, 90, 32)
    t:ok(one.point == "BOTTOMLEFT" and one.right and not one.down, "a buff on it: at its lower left")
    local l, r, top, b = AR.Room({ { on = true, plan = AR.Plan({ where = "right", size = 16, count = 2 }, 90, 32) }, { on = true, plan = one }, { on = false } })
    t:ok(l == 0 and top == 0 and b == 0 and r >= 16, "only what hangs out of a frame needs room")
end)

ns:Register("test", "frames: the game's group header gets its five buttons ahead, and Flow hears who each has", function(t)
    local groups, buttons = RF.groups, RF.buttons
    RF.groups, RF.buttons = {}, {}
    local made, took = {}, {}
    local function header()
        local g = CreateFrame("Frame", nil, UIParent)
        local at = {}
        g:Hide()
        g.SetAttribute = function(_, k, v)
            at[k] = v
            if k == "startingIndex" then made.start = made.start or v end
        end
        g.GetAttribute = function(_, k)
            local n = tonumber(k:match("^child(%d)$"))
            if n and not at[k] then at[k] = CreateFrame("Button", nil, g) end
            return at[k]
        end
        return g
    end
    local ok, err = pcall(with, RF, "NewHeader", header, function()
        with(UF, "Take", function(f, unit) took[#took + 1] = { f, unit } end, function()
            RF.Make(1)
            t:ok(#RF.buttons == 5 and made.start == -4 and RF.groups[1]:GetAttribute("unitsPerColumn") == 5, "five of them, asked of it before there's anybody, and never a sixth")
            local f = RF.buttons[1]
            t:ok(f.kind == "raid" and f.unit == false and f.grouped and f.draw and #f.areas == 2, "dressed as a raid's, nobody's yet")
            took = {}
            RF.Given(f, "unit", "raid3")
            RF.Given(f, "other", "raid4")
            RF.Given(f, "unit", nil)
            t:ok(#took == 2 and took[1][2] == "raid3" and took[2][2] == false, "somebody, then nobody; nothing else is heard")
        end)
    end)
    for _, f in ipairs(RF.buttons) do S.all[f.draw] = nil; f:Hide() end
    for _, g in ipairs(RF.groups) do g:Hide() end
    RF.groups, RF.buttons = groups, buttons
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: a raid's frames are made a group a turn, and one the game refuses ends it", function(t)
    if InCombatLockdown() then return end
    local groups, buttons, failed = RF.groups, RF.buttons, RF.failed
    RF.groups, RF.buttons, RF.failed = {}, {}, nil
    local later, applied, broke, made = 0, 0, 0, {}
    local ok, err = pcall(with, RF, "InRaid", function() return true end, function()
        with(UF, "Enabled", function() return true end, function()
            with(UF, "Shows", function() return true end, function()
                with(UF, "Apply", function() applied = applied + 1 end, function()
                    with(RF, "Later", function() later = later + 1 end, function()
                        with(RF, "Make", function(i) made[#made + 1] = i; RF.groups[i] = {} end, function()
                            RF.Build()
                            t:ok(#made == 1 and later == 1 and applied == 0, "one, and the next asked for")
                            for _ = 2, 12 do RF.Build() end
                            t:ok(#made == 8 and made[8] == 8 and applied == 1 and later == 7, "eight, then they're shown, and no more")
                        end)
                        RF.groups, later, applied = {}, 0, 0
                        with(RF, "Make", function() error("no") end, function()
                            with(ns.frameBack, "Broke", function() broke = broke + 1 end, function() RF.Build(); RF.Build() end)
                            t:ok(RF.failed and later == 0 and applied == 0 and broke == 1, "refused: no more tries, and the game's are back")
                        end)
                    end)
                end)
            end)
        end)
    end)
    RF.groups, RF.buttons, RF.failed = groups, buttons, failed
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: a raid's kind, its first choices, its events and the game's own frame for it", function(t)
    t:ok(C.KindOf("raid17") == "raid" and C.KindOf("party2") == "party" and C.KindOf("raid") == "raid", "raid17 is one of the raid's")
    t:ok(C.Get("raid", "buffWhich") == "watch" and C.Get("raid", "debuffWhich") == "remove" and C.Get("party", "buffWhich") == "watch", "at first only what you can act on")
    t:ok(not C.Behind("raid", C.Field("buffWhich")) and C.Behind("player", C.Field("buffWhich")), "which buffs: in sight for a group, under More for you")
    t:ok(C.Used("raid", C.Field("groups")) and not C.Used("party", C.Field("groups")) and not C.Used("raid", C.Field("buffCount")), "groups are a raid's; no limit on the buffs you give")
    local found
    for _, e in ipairs(UF.EventsFor("raid17", false, false, false, true)) do
        t:eq(e[2], "raid17", e[1] .. ": only its own")
        found = found or e[1] == UF.RANGE_EVENT
    end
    t:ok(found, "and whether it's in reach is told, not looked for")
    local go = UF.StockPlan({ raid = true })
    t:ok(#go == 1 and go[1] == "CompactRaidFrameContainer", "the game's raid frames go only for Flow's")
end)

ns:Register("test", "click: the raid's page: a few of it side by side, its groups and its buffs", function(t)
    local PG, X = ns.framePage, ns.plateThreat.sample
    local was, tab, picked = X.Shown(), X.tab, PG.picked
    local ok, err = pcall(with, UF, "Apply", function() end, function()
        with(AC, "Gives", function() return { { spell = "Thorns", names = { Thorns = true }, rules = {}, ids = {} } } end, function()
            PG.Open("raid")
            local s = PG.page.samples
            t:ok(s.raid and s.raid:IsShown() and s.raid2 and s.raid2:IsShown(), "more than one")
            t:ok(s.raid.areas[2].signs[1].look == "there" and s.raid2.areas[2].signs[1].look == "missing", "one has your buff, one misses it")
            local function click(key, v)
                local pool = PG.page.radios
                for i = 1, pool.n do
                    if pool[i].def.key == key and pool[i].option[1] == v then t:runs(key, pool[i]:GetScript("OnClick"), pool[i]) return end
                end
                t:ok(false, "not there: " .. key)
            end
            click("groups", "down")
            t:eq(C.Get("raid", "groups"), "down", "in rows")
            click("buffWhich", "all")
            t:ok(s.raid.areas[2].spots == nil and s.raid.areas[2].icons[1]:IsShown(), "every buff")
            with(AC, "Gives", function() return {} end, function()
                click("buffWhich", "watch")
                t:ok(PG.Note() ~= PG.NOTE and not s.raid.areas[2].on, "none to give: said")
            end)
        end)
    end)
    PG.picked = picked
    X.Show(false)
    X.tab = tab
    if was then X.Show(true, tab) end
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: made-up people for every kind", function(t)
    for _, k in ipairs(C.KINDS) do
        for i = 1, SM.Many(k.key) do
            local row = SM.Row(k.key, i)
            t:ok(row.name and row.hp[2] > 0 and row.mp[2] > 0, k.key .. " " .. i)
        end
    end
end)

ns:Register("test", "frames: copied from another: what both have a choice for, nothing else", function(t)
    C.Set("target", "width", 150)
    C.Set("target", "debuffs", "left")
    C.Set("party", "range", false)
    t:ok(C.Copy("target", "party"), "done")
    t:ok(C.Get("party", "width") == 150 and C.Get("party", "debuffs") == "left" and C.Get("party", "buffWhich") == "all" and C.Get("party", "picture") == "still", "as your target's")
    t:ok(C.Get("party", "range") == false, "what your target has no choice for stays")
    t:ok(C.Get("target", "width") == 150 and C.Get("player", "width") == C.FIRST.player.width, "nobody else's changed")
    C.Copy("raid", "target")
    t:ok(C.Get("target", "level") == false and ns.db.screen.unitFrameLook.target.groups == nil, "groups are a raid's only")
    t:ok(not C.Copy("party", "party") and not C.Copy("party", "nobody") and not C.Copy("nobody", "party"), "itself, or one there isn't: nothing")
    C.Reset("party")
    t:ok(C.Copy("party", "partypet") and C.Copy("partypet", "party") and ns.db.screen.unitFrameLook.party == nil, "back to its first choices: nothing saved")
end)

ns:Register("test", "frames: bosses and your party's pets: their units, events and places", function(t)
    t:ok(C.KindOf("boss5") == "boss" and C.KindOf("partypet4") == "partypet" and C.KindOf("pet") == "pet", "which is which")
    t:ok(UF.ShowsIn(nil, "boss1") and not UF.ShowsIn(nil, "partypet1"), "bosses at first, the pets only when ticked")
    local told = {}
    for _, e in ipairs(UF.EventsFor("partypet3", false)) do told[e[1]] = e[2] end
    t:ok(told.UNIT_PET == "party3" and told.UNIT_HEALTH == "partypet3", "another pet: told by whose it is")
    for _, e in ipairs(UF.EventsFor("pet", false)) do told[e[1]] = e[2] end
    t:eq(told.UNIT_PET, "player", "yours too")
    t:ok(C.Spec("boss").cast == true and C.Spec("partypet").cast == false, "a boss's casts")
    local go = UF.StockPlan({ boss = true, partypet = true })
    t:ok(#go == 1 and go[1] == "BossTargetFrameContainer", "the game's boss frames go for Flow's")
    t:ok(UF.OFGROUP.party and UF.OFGROUP.partypet and not UF.OFGROUP.pet, "who makes room for a raid's frames")
end)

ns:Register("test", "frames: without its level a frame has more room for the name, and keeps an elite's sign", function(t)
    local h = SM.New(UIParent, "boss", 2)
    local ok, err = pcall(function()
        SM.Put(h, 1, true)
        local room = h.draw.name:GetWidth()
        t:ok(h.draw.square.text == "42" and h.draw.square.has.sign, "level and dragon")
        C.Set("boss", "level", false)
        SM.Put(h, 1, true)
        t:ok(h.draw.square.text == "" and h.draw.square.has.sign and h.draw.name:GetWidth() > room, "no level, the dragon still, a longer name")
    end)
    SM.Drop(h)
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: Copy from, on the unit frames' page", function(t)
    local PG, X = ns.framePage, ns.plateThreat.sample
    local was, tab, picked = X.Shown(), X.tab, PG.picked
    local ok, err = pcall(with, UF, "Apply", function() end, function()
        PG.Open("focus")
        C.Set("target", "width", 240)
        local rows
        with(ns.menu, "Open", function(_, list) rows = list end, function() t:runs("Copy from", PG.page.copy:GetScript("OnClick"), PG.page.copy) end)
        t:eq(rows and #rows, #C.KINDS, "a title, and every frame but this one")
        for _, r in ipairs(rows or {}) do if r.from == "target" then t:runs("as your target", r.func) end end
        t:eq(C.Get("focus", "width"), 240, "as wide as your target's")
        t:near(PG.page.samples.focus:GetWidth(), 240, 0.01, "and the sample shows it")
        PG.Pick("boss")
        t:ok(PG.page.samples.boss:IsShown() and PG.page.samples.boss2:IsShown(), "a few bosses")
        PG.Pick("all")
        t:ok(not PG.page.copy:IsShown(), "nothing to copy for all")
    end)
    PG.picked = picked
    X.Show(false)
    X.tab = tab
    if was then X.Show(true, tab) end
    if not ok then error(err, 0) end
end)

ns:Register("test", "frames: a frame is made the first time it's shown, and one that can't be made only once", function(t)
    local b = C.Kind("partypet")
    t:ok(b.off and #b.units == 4, "off at first, so never made for most")
    for _, unit in ipairs(UF.UNITS) do
        if C.Kind(C.KindOf(unit)).off and not UF.Shows(unit) and not (UF.Enabled() and UF.Built()) then
            t:eq(_G["FlowUnitFrame_" .. unit], nil, unit .. ": not made while nobody asked for it")
        end
    end
end)
