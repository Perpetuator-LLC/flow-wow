-- Self-tests for the dungeon Auto picks, its quests and its question (Nav/AutoDungeons.lua, 26.53.314). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local AD, FK, FM, RM = ns.autoDungeons, ns.focusPick, ns.focusMode, ns.routeMode

-- A made-up run at level 44's reach. o: fields laid over it; n: how many quests it has for you.
local function run(name, top, lo, n, ratio, o)
    local r = ns.dungeons.NewRun(top, name)
    r.lo, r.hi, r.count, r.worth, r.quests = lo, lo + 8, n, { ratio = ratio, minutes = 80 }, {}
    for i = 1, n do r.pickups[i], r.quests[i] = top * 100 + i, top * 100 + i end
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end
local CRYPT, KEEP, MINE, HIGH = 990011, 990012, 990013, 990014
local function q(top, i) return top * 100 + i end
local function wipeAll(list) for i = #list, 1, -1 do list[i] = nil end end

ns:Register("test", "auto dungeons: the one in mind: worth going first, kept until done, refused or outgrown, else one you grow into", function(t)
    local crypt, keep, mine, high = run("Crypt", CRYPT, 42, 6, 1.5), run("Keep", KEEP, 44, 9, 1.3), run("Mine", MINE, 40, 4, 1.0), run("High", HIGH, 48, 5, 2)
    local function pick(runs, ahead, o)
        o = o or {}
        o.level = o.level or 44
        local r, how = AD.Pick(runs, ahead, o)
        return (r and r.name or "none") .. " " .. tostring(how)
    end
    t:eq(pick({ keep, crypt, mine }, { high }), "Crypt worth", "the one worth the most")
    t:eq(pick({ crypt, keep }, {}, { keep = keep.key }), "Keep worth", "the one in mind stays while it's worth going")
    t:eq(pick({ crypt, mine }, {}, { keep = mine.key }), "Crypt worth", "one not worth it, with nothing taken for it, makes way")
    t:eq(pick({ crypt, mine }, {}, { keep = mine.key, took = 2 }), "Mine best", "with quests of it in your log it stays")
    t:eq(pick({ crypt, mine }, {}, { keep = mine.key, took = 2, no = { [MINE] = { level = 46 } } }), "Crypt worth", "refused: another")
    t:eq(pick({ crypt }, {}, { no = { [CRYPT] = { level = 46 } } }), "none nil", "refused, and no other")
    t:eq(pick({ crypt }, {}, { level = 46, no = { [CRYPT] = { level = 46 } } }), "Crypt worth", "two levels later it may")
    t:eq(pick({ crypt }, {}, { level = 56, keep = crypt.key, took = 3 }), "none nil", "outgrown, whatever you have of it")
    t:eq(pick({ mine }, { high }), "Mine best", "none worth it yet: the best at your level")
    t:eq(pick({ run("Few", 990015, 42, 2, 3) }, { high, run("Higher", 990016, 47, 3, 1) }), "Higher ahead", "too few quests at your level: the next you grow into, the lowest first")
    t:eq(pick({ crypt }, { high }, { keep = high.key, took = 1 }), "High ahead", "one you grow into, with a quest of it taken, stays")
    t:eq(pick({ crypt }, { high }, { keep = high.key }), "Crypt worth", "with none it makes way")
    t:eq(pick({ run("Raid", 1977, 42, 9, 3) }, {}), "none nil", "never a raid")
    t:eq(pick({ run("Low", 990017, 42, 6, 2, { grey = 6 }) }, {}), "none nil", "nor one whose quests are all far below you")
end)

ns:Register("test", "auto dungeons: its quests are taken where you are, and never worth a trip", function(t)
    local c = { zones = { tanaris = true }, area = "ungoro" }
    local function j(o)
        local s = { pickup = true, level = 44, mine = 44, zone = "hinterlands", cont = 0, myCont = 0, come = "own", takes = true }
        for k, v in pairs(o) do if v == "no" then s[k] = nil else s[k] = v end end
        local how, why = FK.Judge(s, c)
        return how or ("not: " .. tostring(why))
    end
    t:eq(j({ zone = "tanaris" }), "come", "its giver in the zone being worked")
    t:eq(j({ zone = "ungoro" }), "come", "where you're finishing up")
    t:eq(j({}), "not: come", "anywhere else")
    t:eq(j({ zone = "city", city = true }), "come", "in a city (only while you're there: N.CityRiders)")
    t:eq(j({ zone = "city", city = true, cont = 1 }), "not: come", "not across the sea")
    t:eq(j({ zone = "tanaris", takes = "no" }), "not: come", "no room for one more")
    t:eq(j({ zone = "tanaris", pickup = false }), "not: come", "in your log: done with the run")
    t:eq(j({ zone = "tanaris", level = 20 }), "come", "the dungeon's levels decide, not its own")
    t:eq(j({ come = "before", zone = "tanaris" }), "zone", "one that opens another: a quest like any")
    t:eq(j({ come = "before", zone = "tanaris", level = 30 }), "come", "far below you too")
    t:eq(j({ come = "before", zone = "tanaris", level = 30, pickup = false, takes = "no" }), "come", "and once it's in your log")
    t:eq(j({ come = "before", level = 30 }), "not: low", "not elsewhere")
    t:eq(j({ come = "before" }), "not: zone", "nor one at your level")
    t:eq(j({ come = "no", unpicked = true, zone = "tanaris" }), "not: run", "another dungeon's: as before")
end)

-- fn(s, d, w): Auto leads in a made-up zone, at level 44, with two dungeons worth it, one not, and one above you.
--   s, d: its state and the dungeons' part of it; w = { runs, ahead, log = { [quest] = true }, level, group, fight, full, said, tick() }
local function lead(fn)
    FM._lead(function(s, said, nav)
        local D, N = ns.dungeons, ns.nav
        local w = { said = said, nav = nav, log = {}, level = 44, gen = 0 }
        w.runs = { run("Test Crypt", CRYPT, 42, 6, 1.5), run("Test Keep", KEEP, 44, 9, 1.3), run("Test Mine", MINE, 40, 4, 1.0) }
        w.ahead = { run("Test High", HIGH, 48, 5, 2, { ahead = true }) }
        nav.dungeonRun = {}
        nav.kinds.newQuests = true
        s.dungeons = {}
        AD.seen, AD.holds, AD.outAt, AD.on = nil, nil, nil, {}
        function w.tick() w.gen = w.gen + 1; D.gen = w.gen; AD.Tick(); AD.Paint(w.fight or false) end
        local stubs = {
            { D, "gen", 0 }, { D, "dirty", false }, { D, "ahead", w.ahead }, { D, "finished", {} }, { D, "empty", {} }, { D, "lowFinished", {} }, { D, "lowEmpty", {} },
            { D, "Available", function() return true end }, { D, "Runs", function() return w.runs end }, { D, "LowRuns", function() return {} end },
            { D, "Ahead", function() return w.ahead end }, { D, "Indexing", function() return false end }, { D, "TwinsOf", function() return {} end },
            { D, "RunsFrom", function() return GetTime() end }, { D, "Unpicked", function(_, id) return not w.mine and { name = "X", words = "it's for X [" .. id .. "]" } or nil end },
            { D, "TicksChanged", function() end }, { N, "Ticked", function() w.ticked = (w.ticked or 0) + 1 end },
            { ns.quests, "InLog", function(_, id) return w.log[id] == true end }, { ns.leanLog, "Look", function() return w.full == true end },
            { ns.party, "InGroup", function() return w.group == true end }, { FM, "Level", function() return w.level end },
            { ns.dungeonLeft, "WasIn", function() return true end }, { ns.dungeonLeft, "Ghost", function() return w.ghost == true end },
            { ns.questHeld, "Finished", function() return w.done or {} end },
        }
        local function go(i)
            local st = stubs[i]
            if st then with(st[1], st[2], st[3], function() go(i + 1) end) return end
            fn(s, s.dungeons, w)
        end
        local ok, err = pcall(go, 1)
        AD.seen, AD.holds, AD.outAt, AD.on = nil, nil, nil, {}
        if AD.bar then AD.bar:Hide(); AD.bar.run = nil end
        ns.dungeons.KeyAgain()
        if not ok then error(err, 0) end
    end)
end

ns:Register("test", "auto dungeons: with no run ticked Flow picks, with one of yours you do, and what you said stays", function(t)
    lead(function(s, d, w)
        t:ok(AD.On(), "no run ticked: Flow's")
        t:eq(#ns.dungeons:PreparedKeys(), 0, "none on the route")
        w.nav.dungeonRun = { key = CRYPT .. ":", dungeon = CRYPT, name = "Test Crypt" }
        t:ok(not AD.On() and ns.dungeons:IsPrepared(CRYPT .. ":"), "one you ticked before: yours, and it counts as it did")
        t:eq(AD.Role(q(CRYPT, 1)), nil, "nothing is taken for one in mind")
        d.manage = true
        t:ok(AD.On() and not ns.dungeons:IsPrepared(CRYPT .. ":"), "Flow's, said by you: your tick waits")
        t:eq(w.nav.dungeonRun.key, CRYPT .. ":", "as it is")
        s.on = nil
        t:ok(ns.dungeons:IsPrepared(CRYPT .. ":"), "Auto off: it counts again")
        t:eq(RM.Ask("runs"), nil, "and nothing of Auto's")
        w.tick()
        t:ok(d.mind == nil and not AD.Asking() and ns.dungeons:KeyRun().name == "Test Crypt", "nothing in mind, no question, the key as ever")
    end)
end)

ns:Register("test", "auto dungeons: up to five of its quests, those that open another first, and none with your log nearly full", function(t)
    lead(function(_, d, w)
        local crypt = w.runs[1]
        crypt.leadIns = { { id = 99009999 } }
        w.tick()
        t:eq(d.mind.name, "Test Crypt", "in mind")
        t:eq(d.mind.ids[q(CRYPT, 1)] .. " " .. d.mind.ids[99009999], "own before", "its own, and the one that opens another")
        t:ok(AD.Takes(q(CRYPT, 1)) and not AD.Takes(q(KEEP, 1)), "its quests, not another dungeon's")
        t:eq(AD.Unpicked(q(CRYPT, 1)), nil, "not one for a dungeon nobody picked")
        t:ok(AD.Unpicked(q(KEEP, 1)).words:find("for X", 1, true), "another's is, as before")
        for i = 1, 4 do w.log[q(CRYPT, i)] = true end
        t:eq(AD.Count() .. " " .. AD.Room(), "4 1", "four in your log: one more")
        local list, how, aside = {}, {}, {}
        for _, id in ipairs({ q(CRYPT, 5), q(CRYPT, 6), 99009999 }) do
            list[#list + 1] = { key = "pickup:" .. id, text = "Accept: " .. id }
            how["pickup:" .. id] = "come"
        end
        AD.Cut(list, how, aside)
        t:ok(how["pickup:99009999"] == "come" and not how[list[1].key] and not how[list[2].key], "the one that opens another comes first")
        t:eq(list[3].text, "Accept: 99009999 (for Test Crypt)", "it says what it's for")
        t:eq(aside[q(CRYPT, 5)].why, "come", "why the others wait")
        w.log[q(CRYPT, 5)] = true
        t:ok(not AD.Takes(q(CRYPT, 6)) and AD.Unpicked(q(CRYPT, 6)).words:find("for Test Crypt, and Auto has 5 quests for it already", 1, true), "five: no more, and why: " .. AD.Unpicked(q(CRYPT, 6)).words)
        t:eq(AD.Unpicked(q(CRYPT, 1)), nil, "one in your log isn't one to drop for now")
        w.log = {}
        w.full = true
        t:ok(AD.Room() == 0 and AD.NotNow(q(CRYPT, 1)):find("nearly full", 1, true), "a log nearly full comes first")
        w.full = nil
        w.nav.kinds.newQuests = false
        t:ok(not AD.Takes(q(CRYPT, 1)), "with New quests off none is taken")
    end)
end)

ns:Register("test", "auto dungeons: on the route: one near, not one far, and a city's only while you're there", function(t)
    lead(function(_, d, w)
        w.tick()
        local N = ns.nav
        local function pick(i, map) return { key = "pickup:" .. q(CRYPT, i), text = "Accept: " .. i, level = 44, provider = "pickups", points = { { map = map, x = 0.5, y = 0.5 } } } end
        local near, far = pick(1, 1417), pick(2, 1434)
        with(N, "ZoneOf", function(map) return map end, function()
            local kept = FM.Filter({ near, far })
            t:eq(#kept, 1, "one of the two")
            t:ok(kept[1].key == near.key and kept[1].text == "Accept: 1 (for Test Crypt)", "the near one, with what it's for: " .. tostring(kept[1].text))
            t:ok(FM.Keeps(near) and not FM.Keeps(far), "no cut by zone takes it off")
            t:ok(FM.Why(near):find("It's for Test Crypt", 1, true), FM.Why(near))
            t:ok(FM.Parked(q(CRYPT, 2)):find("for Test Crypt", 1, true), FM.Parked(q(CRYPT, 2)))
        end)
        local city = { key = "pickup:1", provider = "pickups", questKind = "plain", comeFor = "Test Crypt", text = "Accept: x", z = 1 }
        local function riders(list) return #(N.CityRiders(list, function(z) return z == 1 end, function(g) return g.z end)) end
        t:eq(riders({ city }), 0, "a city: no trip for it")
        t:eq(riders({ city, { key = "vendor:x", z = 1 } }), 2, "you go there anyway: it rides along")
        city.comeHere = true
        t:eq(riders({ city }), 1, "you're there")
        t:eq(d.mind.worth, true, "worth going")
    end)
end)

ns:Register("test", "click: auto dungeons: it asks under the Flow Tracker, and Take me there puts the run first on the route", function(t)
    lead(function(s, d, w)
        if not _G.FlowTracker then return end
        w.fight = true
        w.tick()
        t:ok(not (AD.bar and AD.bar:IsShown()), "never in a fight")
        w.fight, w.group = nil, true
        w.tick()
        t:ok(not (AD.bar and AD.bar:IsShown()), "nor in a group that's on something else")
        w.group = nil
        with(ns.inside, "stand", { kind = "party", name = "Elsewhere", difficulty = 1, id = 1 }, function() t:eq(AD.ToAsk(), nil, "nor in an instance") end)
        w.tick()
        local bar = AD.bar
        t:ok(bar and bar:IsShown(), "it asks")
        t:eq(bar.text:GetText(), "Test Crypt is worth doing now: 6 quests, about 1.5 times your questing XP.", "in words")
        t:eq(#w.said, 0, "nothing in chat")
        with(AD, "Asking", function() return true end, function()
            ns.dungeons.KeyAgain()
            t:eq(ns.dungeons.KeyStatus(), nil, "the dungeon key stays away meanwhile")
        end)
        w.fight = true
        w.tick()
        t:ok(bar:IsShown(), "one that's up stays when a fight starts")
        w.fight = nil
        t:runs("its tooltip", bar:GetScript("OnEnter"), bar)
        t:runs("and away", bar:GetScript("OnLeave"), bar)
        t:runs("Take me there", bar.yes:GetScript("OnClick"), bar.yes)
        t:ok(d.run and d.run.name == "Test Crypt" and d.run.back == "Arathi Highlands", "a yes, and the zone it goes back to")
        t:ok(ns.dungeons:IsPrepared(CRYPT .. ":") and w.nav.dungeonRun.key == CRYPT .. ":", "on the route, as by a click")
        t:ok(AD.On() and d.manage == true, "Flow goes on picking")
        t:ok(not bar:IsShown(), "the question is gone")
        t:eq(ns.dungeons:KeyRun().name, "Test Crypt", "the key shows it")
        t:eq(AD.Role(q(CRYPT, 1)), nil, "its quests are the run's now")
        t:ok(s.n > 1, "a choice of yours")
    end)
end)

ns:Register("test", "click: auto dungeons: Not now holds two levels, asks about no other till the next, and a right-click takes it back", function(t)
    lead(function(_, d, w)
        if not _G.FlowTracker then return end
        w.tick()
        t:runs("Not now", AD.bar.no:GetScript("OnClick"), AD.bar.no)
        t:ok(d.no[CRYPT].level == 46 and not AD.bar:IsShown() and not d.run, "until level 46")
        t:eq(d.mind.name, "Test Keep", "another is in mind")
        w.tick()
        t:ok(not AD.bar:IsShown(), "and not asked about at this level")
        t:ok(AD.NoTip(w.runs[1])[2]:find("level 46", 1, true), "its tip says until when")
        w.level = 45
        w.tick()
        t:ok(AD.bar:IsShown() and AD.bar.run.name == "Test Keep", "a level later: the other")
        t:ok(AD.Undo(CRYPT) and d.no[CRYPT] == nil and d.quiet == nil, "taken back")
        d.no = { [CRYPT] = { level = 46, name = "Test Crypt" }, [KEEP] = { level = 47, name = "Test Keep" } }
        d.n = d.n + 1
        w.level = 46
        w.tick()
        t:ok(d.mind.name == "Test Crypt" and not d.no[CRYPT] and d.no[KEEP], "two levels later it's asked about again")
        t:ok(AD.bar:IsShown() and AD.bar.run.name == "Test Crypt", "and it asks")
    end)
end)

ns:Register("test", "auto dungeons: a yes holds: every step of the run first, what opens and reaches it too, then everything else", function(t)
    local function step(key, o)
        local g = { key = key, points = { { map = 1, cont = 1 } } }
        for k, v in pairs(o or {}) do g[k] = v end
        return g
    end
    local goals = { step("dungeon:x:"), step("pickup:5", { deps = { "4:done" } }), step("4:done"), step("9:1"), step("vendor:a"), step("7:done", { optional = true }),
        step("fly:1", { before = "pickup:5" }), step("train:class", { milestone = true }), step("8:1", { near = true }), step("cross:0", { toCont = 0 }) }
    local function near(g) return g.near == true end
    local function away(g) return g.cont end
    local here, rest, n = AD.Split(goals, "x:", { [5] = true }, ns.focus.QuestOf, near, away)
    t:eq(n, 4, "the entrance, its quest, what opens it, and the flight there")
    t:ok(here["dungeon:x:"] and here["pickup:5"] and here["4:done"] and here["fly:1"], "those")
    t:ok(rest["9:1"] and rest["vendor:a"] and rest["cross:0"], "all else waits, a crossing too")
    t:ok(not (rest["7:done"] or rest["train:class"] or rest["8:1"]), "not what's on the way, what your level opened or what's beside you")
    for _, g in ipairs(goals) do g.cont = not g.toCont and g.key ~= "9:1" and 0 or nil end
    here = AD.Split(goals, "x:", { [5] = true }, ns.focus.QuestOf, near, away)
    t:ok(here["cross:0"] and not here["9:1"], "all of it across the sea: the crossing is its first step")
    t:eq(AD.Split({ step("9:1") }, "x:", {}, ns.focus.QuestOf, near, away), nil, "nothing of it: it holds nothing")
end)

ns:Register("test", "auto dungeons: on the way the zone waits as it is, and after the run Auto goes back to it", function(t)
    lead(function(s, d, w)
        w.tick()
        ns.dungeons:SetRunMode(w.runs[1], "with")
        t:ok(AD.Going(), "the key's click is a yes too")
        local goals = { { key = "dungeon:" .. CRYPT .. ":", points = { { map = 1, cont = 0 } } }, { key = "9:1", points = { { map = 1, cont = 0 } } } }
        local area = FM.Area(goals, { cont = 0, wx = 0, wy = 0 }, 50)
        t:ok(area.here[goals[1].key] and area.away[goals[2].key] and area.words == "after Test Crypt", "the run first")
        t:ok(FM.Stays(goals[1]) and not FM.Stays(goals[2]), "a crossing leaves none of it behind")
        t:eq(FM.Title(), "Auto: Test Crypt first, then Arathi Highlands", "under the Flow Tracker")
        t:eq(FM.Short(), "Auto: Test Crypt first", "and the arrow")
        w.tick()
        t:ok(AD.Going(), "not in yet: it goes on")
        w.nav.dungeonIn = { key = CRYPT, t = time() + 5, left = time() + 90 }
        w.runs[1].ready = { q(CRYPT, 1) }
        w.ghost = true
        w.tick()
        t:ok(AD.Going(), "a ghost outside isn't back")
        w.ghost = nil
        w.tick()
        t:ok(AD.Going(), "something left to do in there")
        w.done = { [q(CRYPT, 1)] = true }
        wipeAll(w.said)
        w.tick()
        t:ok(d.run == nil and #ns.dungeons:PreparedKeys() == 0 and w.nav.dungeonRun.key == nil, "over: off the route")
        t:eq(w.said[1], "Auto: Test Crypt is done. Back to Arathi Highlands.", "said once")
        t:eq(s.zones[1].zone, 1417, "its zone as it was")
        t:eq(FM.Short(), "Auto: Arathi Highlands", "and it leads there")
        w.nav.dungeonIn = {}
    end)
end)

ns:Register("test", "auto dungeons: when a run is over", function(t)
    local r = run("Test Crypt", CRYPT, 42, 6, 1.5)
    t:eq(AD.IsOver(nil, {}), nil, "not read yet")
    t:eq(AD.IsOver(r, { now = 100, alone = true }), nil, "not been in")
    t:eq(AD.IsOver(r, { now = 100, out = 50 }), "done", "been in, nothing left")
    t:eq(AD.IsOver(r, { now = 100, out = 50, left = true, alone = true }), nil, "a quest left, just out")
    t:eq(AD.IsOver(r, { now = 1000, out = 50, left = true }), nil, "still in a group")
    t:eq(AD.IsOver(r, { now = 1000, out = 50, left = true, alone = true }), "left", "alone for ten minutes: over")
    r.low = true
    t:eq(AD.IsOver(r, { now = 1000 }), "outgrown", "below you before you went")
    r.low, r.count = nil, 0
    t:eq(AD.IsOver(r, { now = 1000 }), "done", "its quests done some other way")
end)

-- The rows of the Dungeons menu as they're drawn: by the dungeon's key, and by choice.
local function drawn(items)
    local by = {}
    for _, it in ipairs(items) do if it.refresh then it.refresh(it) end end
    for _, it in ipairs(ns.menu.Here(items)) do
        if it.run then by[it.run] = it elseif it.autoTick then by.tick = it
        elseif it.keep or it.clear then by[it.keep and "keep" or "clear"] = it end
    end
    return by
end

ns:Register("test", "click: auto dungeons: the menu's rows are dimmed but for the one in mind, and a click on one makes the choice yours", function(t)
    lead(function(s, d, w)
        w.tick()
        local items = ns.dungeons:MenuItems()
        local by = drawn(items)
        t:ok(by.tick.checked and ns.menu.Here(items)[3] == by.tick and by.tick.text:find("manage dungeons", 1, true), "Let Auto manage dungeons, the first row")
        t:ok(by.tick.tipLines[5]:find("In mind now, Test Crypt", 1, true), by.tick.tipLines[5])
        t:ok(by[KEEP .. ":"].dim and not by[KEEP .. ":"].checked and not by[CRYPT .. ":"].dim, "dimmed, but for the one in mind")
        t:ok(by[CRYPT .. ":"].text:find("in mind", 1, true), by[CRYPT .. ":"].text)
        t:ok(not by.keep and not by.clear, "nothing about your own ticks")
        t:eq(ns.menu.SectionState(items), "Auto", "folded it says Auto")
        t:ok(table.concat(by[KEEP .. ":"].tipLines, "\n"):find("Click: only the dungeons you tick, with this one ticked", 1, true), "its tip says what a click does")
        by[KEEP .. ":"].func()
        by = drawn(items)
        t:ok(not by.tick.checked and d.manage == false, "a click: your choice")
        t:ok(by[KEEP .. ":"].checked and not by[KEEP .. ":"].dim and not by[CRYPT .. ":"].dim, "with that one on the route")
        t:ok(ns.dungeons:IsPrepared(KEEP .. ":") and FM.On() and s.on, "and Auto stays on")
        t:ok(by.keep and by.clear and by[KEEP .. ":"].opens, "the rows are as without it")
        by.tick.func()
        by = drawn(items)
        t:ok(by.tick.checked and by[KEEP .. ":"].dim and not ns.dungeons:IsPrepared(KEEP .. ":") and w.nav.dungeonRun.key == KEEP .. ":", "ticked again: your tick is kept")
        by.tick.func()
        t:ok(ns.dungeons:IsPrepared(KEEP .. ":"), "and back again with yours")
        s.on = nil
        by = drawn(items)
        t:ok(not by.tick and by[KEEP .. ":"].checked and not by[CRYPT .. ":"].dim, "Auto off: the menu as it always was")
    end)
end)

ns:Register("test", "click: auto dungeons: a refused one says until when on its row, and one you grow into has a row too", function(t)
    lead(function(_, d, w)
        w.tick()
        AD.Refuse(w.runs[1])
        local row = drawn(ns.dungeons:MenuItems())[CRYPT .. ":"]
        t:ok(row.dim and row.text:find("not now, until level 46", 1, true), row.text)
        t:ok(table.concat(row.tipLines, "\n"):find("Right-click: take that back", 1, true), "its tip says how to undo it")
        ns.menu.RightClick(row)
        t:ok(d.no[CRYPT] == nil and d.mind.key == CRYPT .. ":" and not drawn({ row })[CRYPT .. ":"].text:find("not now", 1, true), "a right-click takes it back")
        w.runs = {}
        w.tick()
        t:ok(d.mind.name == "Test High" and d.mind.ahead, "nothing at your level: one above you")
        t:eq(AD.ToAsk(), nil, "never asked about")
        t:ok(AD.Takes(q(HIGH, 1)), "but its quests are taken")
        w.runs = { run("Test Few", MINE, 40, 1, 1.0) }
        local by = drawn(ns.dungeons:MenuItems())
        t:ok(by[HIGH .. ":"] and by[HIGH .. ":"].text:find("in mind", 1, true), "it has a row in the menu")
        by[MINE .. ":"].tick()
        t:ok(ns.dungeons:IsPrepared(MINE .. ":") and not AD.On(), "a click on a dimmed box is the same as on its row")
    end)
end)

ns:Register("test", "click: auto dungeons: Skip in Auto's menu, its tick taken off, and every run cleared all end a yes", function(t)
    lead(function(_, d, w)
        w.tick()
        AD.Yes(w.runs[1])
        local skip, line
        for _, it in ipairs(FM.MenuItems()) do if it.skipRun then skip = it end if it.dungeonLine then line = it.text end end
        t:eq(line, "Now: Test Crypt first: you said yes", "its menu says so")
        t:eq(skip and skip.text, "Skip Test Crypt", "with a way out")
        skip.func()
        t:ok(not AD.Going() and d.no[CRYPT].level == 46 and w.nav.dungeonRun.key == nil and AD.On(), "skipped: a Not now, and Flow goes on picking")
        AD.Undo(CRYPT)
        w.tick()
        AD.Yes(w.runs[1])
        ns.dungeons:SetRunMode(w.runs[1], "off")
        t:ok(not AD.Going() and d.no[CRYPT] and d.manage == true, "its tick taken off: the same")
        AD.Undo(CRYPT)
        w.tick()
        AD.Yes(w.runs[1])
        ns.dungeons:Cancel()
        t:ok(not AD.Going() and #ns.dungeons:PreparedKeys() == 0, "and with all of them cleared")
    end)
end)

ns:Register("test", "auto dungeons: the key and the minimap's button are about the same run, and say why when there's none", function(t)
    lead(function(_, d, w)
        w.tick()
        t:ok(ns.dungeons:KeyRun() == w.runs[1] and ns.dungeonTip.State().run == w.runs[1], "the one in mind")
        AD.Refuse(w.runs[1])
        t:eq(ns.dungeons:KeyRun().name, "Test Keep", "refused: the next in mind, never the one you said no to")
        AD.Refuse(w.runs[2])
        t:eq(ns.dungeons:KeyRun(), nil, "one that isn't worth going to isn't shown")
        local why = table.concat(ns.dungeonTip.State().why, "\n")
        t:ok(why:find("Test Mine in mind", 1, true) and why:find("You said \"Not now\" to Test Crypt: until level 46", 1, true), why)
        d.manage = false
        t:eq(ns.dungeons:KeyRun(), ns.dungeons:Best(), "your choice: as it always was")
    end)
end)

ns:Register("test", "auto dungeons: the diagnostics say which, why, what it took for it and when it asked", function(t)
    lead(function(_, d, w)
        w.tick()
        d.took, w.log[q(CRYPT, 1)] = { [q(CRYPT, 1)] = true }, true
        d.asked = { key = CRYPT .. ":", name = "Test Crypt", at = time(), level = 44 }
        AD.Refuse(w.runs[3])
        local all = table.concat(FM.Lines(), "\n")
        for _, words in ipairs({ "dungeons: Auto manages dungeons", "Test Crypt [" .. CRYPT .. ":], 6 quests, about 1.5x your questing XP, worth going now", "1 in your log, room for 4 more",
            "asked last", "not now: Test Mine, until level 46", "no question before level 45", "dungeon in mind: Test Crypt" }) do
            t:ok(all:find(words, 1, true), "says: " .. words)
        end
    end)
end)
