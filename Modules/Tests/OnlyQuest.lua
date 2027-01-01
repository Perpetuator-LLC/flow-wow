-- Self-tests for "Only this quest" (Nav/OnlyQuest.lua) and the game's own Focus (Nav/GameFocus.lua), 26.53.125.
-- Same harness as Modules/Tests.lua.
--
-- The case: 31 Dec 2026. "You're Hired!" was set as the custom route from Flow Quest Line with Ctrl, and "my plan of things
-- to do looks almost identical": the quests after it were on it, and the usual route showed whenever none could be done.

local _, ns = ...

local with = ns.tests.With
local OQ, GF = ns.onlyQuest, ns.gameFocus

-- Four quests of our own: 90500 comes before 90501, 90502 follows it, 90777 is another.
local QUESTS = {
    [90500] = { id = 90500, name = "A Word First", raw = { nextQuestInChain = 90501 }, level = 30 },
    [90501] = { id = 90501, name = "Crates for the Bay", raw = { preQuestSingle = { 90500 }, nextQuestInChain = 90502 }, level = 30, starter = { name = "Dockmaster Orrin" } },
    [90502] = { id = 90502, name = "Special Goods", raw = { preQuestSingle = { 90501 } }, level = 31 },
    [90777] = { id = 90777, name = "Elsewhere", raw = {}, level = 30 },
}
local function at(x) return { { map = 1, x = 0.5, y = 0.5, cont = 990, wx = x, wy = 0 } } end
local function steps()
    return {
        { key = "90777:1", text = "Kill wolves", points = at(10), provider = "quests" },
        { key = "90501:1", text = "Deliver crates 0/3", points = at(20), deps = { "90500:done", "zz:rope" }, provider = "quests" },
        { key = "90501:done", text = "Turn in: Crates for the Bay", points = at(20), deps = { "90501:1" }, provider = "quests" },
        { key = "90500:done", text = "Turn in: A Word First", points = at(30), provider = "quests" },
        { key = "90502:1", text = "Carry goods", points = at(40), provider = "quests" },
        { key = "zz:rope", text = "Buy rope", points = at(50), routeKind = "town" },
        { key = "zz:repair", text = "Repair", points = at(60), routeKind = "town" },
        { key = "cross:there", text = "Zeppelin", points = at(70), forQuests = { [90501] = true } },
        { key = "cross:other", text = "Boat", points = at(80), forQuests = { [90777] = true } },
    }
end
local function keysOf(list)
    local out = {}
    for i, g in ipairs(list) do out[i] = g.key end
    table.sort(out)
    return table.concat(out, " ")
end

-- Runs fn(st) with those quests, the route's work left out. st: { inLog, done (sets), said = { lines }, later = { fns },
-- way (the waypoint) }
local function world(t, fn)
    local N, Q = ns.nav, ns.quests
    local st = { inLog = { [90501] = true, [90500] = true }, done = {}, said = {}, later = {} }
    local none = function() end
    local swaps = {
        { Q, "Source", function() return { get = function(id) return QUESTS[id] end } end },
        { Q, "LogIds", function() return st.inLog end },
        { Q, "IsCompleted", function(_, id) return st.done[id] == true end },
        { Q, "ZonesPicked", none }, { Q, "MarkDirty", none },
        { Q, "ChainNow", function() return "unknown" end },
        { N, "RequestCollect", none }, { N, "ByHand", none }, { N, "Goals", function() return st.steps or {} end },
        { ns.startUp, "Need", none },
        { ns.perf, "Later", function(_, f) st.later[#st.later + 1] = f end },
        { ns.waypoint, "Get", function() return st.way end },
        { ns.waypoint, "Set", function(_, map, x, y, note) st.way = { map = map, x = x, y = y, note = note } end },
        { ns.waypoint, "Clear", function() st.way = nil end },
        { ns.party, "Following", function() return st.party == true end },
        { ns.party, "SetFollowing", function(_, on) st.party = on end },
        { ns, "Print", function(_, line) st.said[#st.said + 1] = tostring(line) end },
    }
    local kept = { gen = OQ.gen, plan = N.plan, blocked = N.blockedGoals, all = N.allSteps, loaded = N.loadedAt, hidden = N.hiddenGoals, along = N.alongGoals }
    N.plan, N.blockedGoals, N.allSteps, N.loadedAt = nil, {}, {}, -1000
    OQ.testing = true
    local function go(i)
        local s = swaps[i]
        if s then with(s[1], s[2], s[3], function() go(i + 1) end) else t:runs("ran", fn, st) end
    end
    go(1)
    ns.db.nav.only, OQ.testing = nil, nil
    OQ.gen = OQ.gen + 1   -- (nothing read of these quests is used again)
    N.plan, N.blockedGoals, N.allSteps, N.loadedAt = kept.plan, kept.blocked, kept.all, kept.loaded
    N.hiddenGoals, N.alongGoals = kept.hidden, kept.along
    ns.menu:Close()
end
local function runLater(st) local l = st.later st.later = {} for _, f in ipairs(l) do f() end end

ns:Register("test", "only this quest: it, what comes before it and what those wait for; not what follows, no errands", function(t)
    world(t, function()
        OQ.Start(90501)
        t:eq(keysOf(OQ.Filter(steps())), "90500:done 90501:1 90501:done cross:there zz:rope", "its steps, the quest before, the rope it waits for, its zeppelin")
        t:eq(select(2, ns.routeMode.On()), "only", "it leads")
        t:ok(ns.flowPlan.Wants(90500) and ns.flowPlan.Wants(90501) and not ns.flowPlan.Wants(90777), "its quests are wanted by name")
        local keys = ns.nav.PickedIn(steps()) or {}
        t:ok(keys["90501:1"] and keys["zz:rope"] and not keys["90777:1"], "they count as your pick: no zone or tick takes them off")
        t:ok(ns.eliteAreas.Picked(steps())["90501:1"], "nor elites round them")
        t:eq(ns.focus.StateText(), "Custom route: only Crates for the Bay", "named by the quest itself, not by the end of its line")
    end)
end)

ns:Register("test", "only this quest: one held for its level is on the route, one held for another reason still waits", function(t)
    local hard = { key = "a", heldAt = 38, blockedBy = "level 36 quest: back on the route at level 38", details = { "Held off the route until level 38.", "Drops here" } }
    local g = OQ.Released(hard)
    t:ok(g.blockedBy == nil and g.heldAt == nil and g.details[1] == OQ.HARD and g.details[2] == "Drops here" and #g.details == 2, "yours to choose, and it says so")
    t:ok(hard.blockedBy ~= nil, "the route's own step is as it was")
    local dark = { key = "b", blockedBy = "Flow doesn't know where" }
    t:ok(OQ.Released(dark) == dark, "no place: still held")
end)

ns:Register("test", "only this quest: your custom route, your picks, a skip and the waypoint are back after it", function(t)
    world(t, function(st)
        local nav, F = ns.db.nav, ns.focus
        nav.focus = { { quest = 90777, title = "Elsewhere" } }
        nav.sorter = "custom"
        ns.picks.Set({ { key = "zz:repair", title = "Repair" } })
        nav.hidden = { ["90501:1"] = true, ["zz:repair"] = true }
        st.way = { map = 1, x = 0.2, y = 0.3, note = "there" }
        t:eq(F.State(), "lines", "a custom route")
        OQ.Start(90501)
        t:ok(F.State() == "lines" and #F.Lines() == 1 and F.Lines()[1].quest == 90501 and not ns.picks.Any(), "your custom route is that quest, and nothing is put first")
        t:ok(OQ.State().lines[1].quest == 90777 and OQ.State().sorter == "custom", "the one you had waits whole")
        t:ok(nav.hidden["90501:1"] == nil and nav.hidden["zz:repair"], "the skipped step of this quest is on again, no other")
        t:eq(st.way, nil, "the arrow goes to the quest, not to the waypoint")
        OQ.Start(90777)
        t:ok(OQ.Is(90777) and not OQ.Is(90501), "from one straight to another")
        t:ok(OQ.State().lines[1].quest == 90777, "what waits is still what was there before the first")
        t:ok(F.Clear() ~= false, "x back")
        t:ok(not OQ.On() and F.State() == "lines" and nav.focus[1].quest == 90777, "the custom route leads again")
        t:eq(ns.picks.List()[1] and ns.picks.List()[1].key, "zz:repair", "what was put first")
        t:ok(nav.hidden["90501:1"] == true, "the skip")
        t:ok(st.way and st.way.x == 0.2 and st.way.note == "there", "the waypoint")
        t:eq(st.said[#st.said], OQ.ENDS.back, "and it says so")
    end)
end)

ns:Register("test", "only this quest: handed in or dropped it ends by itself, never on one look or right after a load", function(t)
    local s = {}
    t:eq(OQ.Over(s, false, false, true, 2), nil, "still to pick up: no end")
    t:ok(OQ.Over(s, true, false, true, 2) == nil and s.had, "in your log")
    t:eq(OQ.Over(s, false, false, false, 2), nil, "right after a load the log may not be in")
    t:eq(OQ.Over(s, false, false, true, 2), nil, "gone at one look: looked at again")
    t:eq(OQ.Over(s, false, false, true, 2), "dropped", "gone at two")
    t:eq((OQ.Over({ had = true, miss = 1 }, false, true, true, 2)), "done", "handed in")
    t:eq((OQ.Over({ had = true, miss = 1, turned = true }, false, false, true, 2)), "done", "one you can do again counts as done too")
    world(t, function(st)
        OQ.Start(90501)
        OQ.Filter(steps())
        st.inLog, st.done, st.later = {}, { [90500] = true, [90501] = true }, {}
        OQ.Filter(steps()); OQ.Filter(steps())
        runLater(st)
        t:ok(not OQ.On(), "over")
        t:ok(table.concat(st.said, "\n"):find("Crates for the Bay is done. Your usual route is back.", 1, true) ~= nil, "said once")
    end)
end)

ns:Register("test", "only this quest: it says at once where to go first, or what it waits for", function(t)
    t:eq(OQ.Line({ title = "A", what = "Kill wolves", way = "About 20 yd from you" }), "Custom route: only A. First: Kill wolves. About 20 yd from you.", "where to go")
    t:eq(OQ.Line({ title = "A", what = "x", waits = "Needs 40, you have 9." }), "Custom route: only A. It can't go on right now. Needs 40, you have 9.", "what it waits for")
    local function alone(id) return { quest = id, alone = true } end
    world(t, function(st)
        st.steps = steps()
        local f = OQ.First(alone(90501))
        t:ok(f.id == 90500 and f.what == "Turn in: A Word First", "the quest before it: " .. tostring(f.what))
        st.done[90500] = true; st.inLog[90500] = nil
        OQ.gen = OQ.gen + 1
        st.steps = { { key = "90501:1", text = "Deliver crates 0/3", blockedBy = "you have 9 of 40 cloth", points = {} } }
        f = OQ.First(alone(90501))
        t:ok(f.waits and f.waits:find("Needs 40 cloth, you have 9", 1, true) ~= nil, "held: why")
        st.inLog = {}
        OQ.gen = OQ.gen + 1
        st.steps = {}
        f = OQ.First(alone(90501))
        t:eq(f.what, "pick up Crates for the Bay from Dockmaster Orrin", "not in your log: who gives it")
    end)
end)

-- "If the user already has a custom route, then add to my custom route makes sense. We don't want to clear it."
ns:Register("test", "only this quest: another added joins it, both are the route, and x back still gives your own back", function(t)
    world(t, function()
        local F, N = ns.focus, ns.nav
        ns.picks.Set({ { key = "zz:repair", title = "Repair" } })
        OQ.Start(90501)
        N.CustomAdd(false, function() return F.AddQuest(90777, "Elsewhere") end, "Elsewhere")
        t:ok(OQ.On() and #F.Lines() == 2 and not OQ.Is(90501), "both of them")
        t:eq(F.StateText(), "Custom route: only Crates for the Bay + Elsewhere", "the bar names both")
        local keys = keysOf(OQ.Filter(steps()))
        t:ok(keys:find("90501:1", 1, true) and keys:find("90777:1", 1, true) and keys:find("cross:other", 1, true) and not keys:find("90502", 1, true), "the steps of both: " .. keys)
        t:ok(ns.flowPlan.Wants(90777) and ns.flowPlan.Wants(90500), "both are wanted by name")
        N:Select("zz:rope")
        t:ok(OQ.On() and F.Lines()[3] and F.Lines()[3].key == "zz:rope" and ns.picks.Is("zz:rope"), "a step picked joins them, and goes first")
        F.RemoveFrom("zz:rope")
        F.RemoveFrom("90777:1")
        t:ok(OQ.Is(90501), "one taken off: only the other")
        OQ.Stop("back")
        t:ok(F.State() == "first" and ns.picks.Is("zz:repair") and #F.Lines() == 0, "back: what you had put first, and no line left over: " .. tostring(F.State()) .. " " .. #F.Lines() .. " " .. tostring(ns.picks.Any()))
    end)
end)

ns:Register("test", "only this quest: of two the one that's done leaves and is named, and the last one's end brings your route back", function(t)
    world(t, function(st)
        local F = ns.focus
        st.inLog[90777] = true
        OQ.Start(90501)
        F.AddQuest(90777, "Elsewhere")
        OQ.Filter(steps())
        st.inLog[90501], st.inLog[90500], st.done[90501], st.done[90500] = nil, nil, true, true
        OQ.Filter(steps()); OQ.Filter(steps())
        t:ok(OQ.Is(90777) and table.concat(st.said, "\n"):find("Custom route: Crates for the Bay is done.", 1, true) ~= nil, "the other goes on")
        st.inLog[90777], st.done[90777], st.later = nil, true, {}
        OQ.Filter(steps()); OQ.Filter(steps())
        runLater(st)
        t:ok(not OQ.On() and F.State() == nil and st.said[#st.said]:find("Elsewhere is done. Your usual route is back.", 1, true) ~= nil, "and over with the last: " .. tostring(OQ.On()) .. tostring(F.State()) .. tostring(st.said[#st.said]))
    end)
end)

-- "I don't think we need only this quest [besides Ctrl + Set as my custom route] ... those can be combined into one."
ns:Register("test", "only this quest: Ctrl on anything that adds is the same, and the custom route you had is back after it", function(t)
    world(t, function(st)
        local nav, F, N = ns.db.nav, ns.focus, ns.nav
        nav.focus, nav.sorter = { { quest = 90777, title = "Elsewhere" } }, "custom"
        st.steps = steps()
        N.CustomAdd(true, N.StepAdder(st.steps[2]), "Ctrl + the ^")
        t:ok(OQ.Is(90501) and F.Lines()[1].alone, "a quest's step: only its quest, not what follows")
        t:eq(#st.said, 1, "said once")
        t:ok(st.said[1]:find("^Custom route: only Crates for the Bay%.") ~= nil and st.said[1]:find("x back", 1, true) ~= nil, st.said[1])
        N.CustomAdd(true, N.StepAdder(st.steps[7]), "Ctrl + the ^")
        t:ok(OQ.IsStep("zz:repair") and #F.Lines() == 1, "a repair: only go there")
        t:eq(keysOf(OQ.Filter(steps())), "zz:repair", "and that's all of the route")
        N.CustomAdd(true, function() return F.AddLine("90501:1", "x") end, "its line")
        t:ok(OQ.On() and not OQ.Is(90501) and keysOf(OQ.Filter(steps())):find("90502:1", 1, true) ~= nil, "its quest line: what follows too")
        t:eq(OQ.Only(function() return nil end), nil, "nothing put on it")
        t:ok(OQ.On() and F.Lines()[1].quest == 90501, "then all is as it was")
        OQ.Stop("back")
        t:ok(nav.focus[1].quest == 90777 and #nav.focus == 1 and F.State() == "lines", "the earlier custom route is back")
    end)
end)

ns:Register("test", "only this quest: the order says Custom route, in its orange, and one bar leads", function(t)
    world(t, function()
        local RM = ns.routeMode
        local base = ns.xpValue:Base()
        OQ.Start(90501)
        t:eq(ns.xpValue:Mode(), "custom", "the ticked order")
        t:ok(RM.Lead() == nil and RM.Said() == nil, "no second answer to what leads")
        ns.theme:UpdateRoute()
        t:eq(ns.theme.route.hex, ns.theme:ModeColor("custom").hex, "the route's colour is the custom route's")
        t:ok(ns.routeTracker.Leading() == ns.theme:ModeText("custom", "Custom route: only Crates for the Bay"), "the Flow Tracker's title too")
        t:ok(ns.nav.OrderWords() == "your custom route", "and every sentence that names the order")
        ns.xpValue:SetMode(base)
        t:ok(not OQ.On() and ns.xpValue:Mode() == base, "choosing Shortest ends it")
    end)
end)

ns:Register("test", "only this quest: one saved by an older version goes on, and the custom route it left alone comes back", function(t)
    local nav = { only = { id = 90501, title = "Crates for the Bay", had = true, at = 5, pick = { first = "a" } }, focus = { { quest = 90777 } }, sorter = "custom" }
    OQ.Carry(nav)
    t:ok(nav.focus[1].quest == 90501 and nav.focus[1].alone and nav.focus[1].had and #nav.focus == 1, "it's your custom route now")
    t:ok(nav.only.lines[1].quest == 90777 and nav.only.sorter == "custom" and nav.only.id == nil and nav.only.pick, "what was waits")
    OQ.Carry(nav)
    t:ok(nav.focus[1].quest == 90501 and nav.only.lines[1].quest == 90777, "carried once")
    nav = { only = { id = 90501, title = "Crates for the Bay" }, sorter = "distance" }
    OQ.Carry(nav)
    t:ok(nav.sorter == "custom" and nav.only.sorter == "distance" and #nav.only.lines == 0, "from Shortest: that's what comes back")
    nav = { only = true }
    OQ.Carry(nav)
    t:eq(nav.only, nil, "one that can't be read: none")
    world(t, function()
        ns.db.nav.only = { id = 90501, title = "Crates for the Bay", at = 5 }
        OQ.Carry(ns.db.nav)
        OQ.gen = OQ.gen + 1
        t:ok(OQ.Is(90501) and keysOf(OQ.Filter(steps())):find("90501:1", 1, true) ~= nil, "and it leads")
        OQ.Stop("back")
        t:eq(ns.focus.State(), nil, "and ends")
    end)
end)

ns:Register("test", "only this quest: Auto takes over and nothing of it is left; the party's route waits and is back", function(t)
    world(t, function(st)
        st.party = true
        OQ.Start(90501)
        t:eq(st.party, false, "your own route, not the party's")
        OQ.Stop("back")
        t:eq(st.party, true, "the party's again")
        st.party = nil
        OQ.Start(90501)
        t:ok(ns.routeMode.On() and ns.routeMode.On().custom, "a custom route is asked what it lets through")
        OQ.Stop("other")
        t:ok(not OQ.On() and ns.focus.State() == nil and st.said[#st.said] ~= OQ.ENDS.back, "another whole route: not a word, no line left")
    end)
end)

ns:Register("test", "only this quest: professions mode waits for it and goes on after", function(t)
    local PF = ns.profFocus
    world(t, function()
        local s = PF.State()
        local was, testing = s.on, PF.testing
        s.on, PF.testing = true, true
        local before = PF.On()
        OQ.Start(90501)
        local during = PF.On()
        OQ.Stop("back")
        local after = PF.On()
        s.on, PF.testing = was, testing
        t:ok(before and not during and after, "on, waiting, on")
    end)
end)

local realGoals = ns.nav.Goals
ns:Register("test", "only this quest: through the whole gathering: no zone, skip or tick takes its steps, nothing else gets on", function(t)
    local N = ns.nav
    world(t, function()
        OQ.Start(90501)
        with(N, "ZonesSel", function() return { [1] = false } end, function()
        with(N, "Includes", function() return false end, function()
            N:Collect(steps())
        end) end)
        local on = {}
        for _, g in ipairs(realGoals(N) or {}) do on[g.key] = true end
        for _, g in ipairs(N.blockedGoals or {}) do on[g.key] = "held: " .. tostring(g.blockedBy) end
        t:eq(on["90500:done"], true, "the quest before it")
        t:eq(on["90501:1"], true, "its objective")
        t:ok(on["90501:done"] ~= nil, "its hand-in")
        t:ok(not on["90777:1"] and not on["zz:repair"] and not on["90502:1"], "no other quest, no errand")
        -- None of it can be done: one step, and none of the others that could be.
        local list = steps()
        for i = #list, 1, -1 do if list[i].key:find("^90500") or list[i].key == "zz:rope" or list[i].key == "cross:there" then table.remove(list, i) end end
        for _, g in ipairs(list) do if g.key:find("^90501") then g.blockedBy = "you have 9 of 40 cloth" end end
        with(N, "Includes", function() return true end, function() N:Collect(list) end)
        local now = realGoals(N) or {}
        t:ok(#now == 1 and now[1].key == OQ.WAIT and now[1].text:find("Needs 40 cloth", 1, true) ~= nil, "stuck: only the step that says why, of " .. #now)
    end)
    N.RequestCollect("test done")
end)

-- The case: "You're Hired!" waited for cloth, and the usual route stood there without a word.
local CLOTH = "you have 9 of 40 Mageweave Cloth (or one of: 10 Liferoot): gather them, or buy them at the auction house"
local function stuckSteps()
    return {
        { key = "90501:1", text = "Deliver crates 1/3", deps = { "crate:fill:7" }, points = {}, blockedBy = "first: Fill the crate" },
        { key = "90501:done", text = "Turn in: Crates for the Bay", deps = { "90501:1" }, points = {}, blockedBy = "first: Deliver crates" },
        { key = "crate:fill:7", text = "Fill the crate", deps = { "crate:mats:7" }, blockedBy = "first: Get 40 Mageweave Cloth" },
        { key = "crate:mats:7", text = "Get 40 Mageweave Cloth for the crate", blockedBy = CLOTH, details = { "For it." } },
    }
end
ns:Register("test", "only this quest: stuck, the words are what it waits for at the bottom of it, and what to do", function(t)
    local g, how = OQ.Stuck({ 90500, 90501 }, stuckSteps(), {}, {})
    t:ok(g and g.key == "crate:mats:7" and how == "held", "the cloth, not the step that waits for it: " .. tostring(g and g.key))
    local words, where = OQ.WaitWords(g, how)
    t:eq(words, "Needs 40 Mageweave Cloth, you have 9: gather them, or buy them at the auction house", "in plain words")
    t:eq(where, "auction", "and the auction house has it")
    t:eq((OQ.WaitWords({ text = "x", blockedBy = "you have 0 of 40 Mageweave Cloth to spare, 25 more are for First Aid: gather them" }, "held")),
        "Needs 40 Mageweave Cloth, you have 0 to spare: gather them, or buy them at the auction house", "what your crafting plan counts on isn't yours to give")
    t:eq((OQ.WaitWords({ text = "Kill the chief", blockedBy = "Flow doesn't know where." }, "held")), "Waits: Kill the chief: Flow doesn't know where", "any other reason as it is")
    local held = stuckSteps()
    held[4].blockedBy = nil
    table.remove(held, 4)
    g, how = OQ.Stuck({ 90501 }, held, { { key = "crate:mats:7", text = "Buy cloth" } }, {})
    t:ok(how == "skipped" and OQ.WaitWords(g, how):find("You skipped the step: Buy cloth", 1, true) ~= nil, "one you skipped")
    g, how = OQ.Stuck({ 90501 }, {}, {}, { { key = "rare:x", text = "Pages: 15 to get", parts = { { key = "90501:2" } } } })
    t:ok(how == "along" and g.key == "rare:x", "one that comes in passing")
    t:eq(OQ.Stuck({ 90501 }, { { key = "90777:1" } }, {}, {}), nil, "never another quest's")
    local a = { key = "90501:1", deps = { "b" } }
    t:ok(OQ.Stuck({ 90501 }, { a, { key = "b", deps = { "90501:1" } } }, {}, {}) ~= nil, "two that wait for each other end")
end)

ns:Register("test", "only this quest: stuck, one step stays on top and says why; the usual route comes back only at your press", function(t)
    local N = ns.nav
    world(t, function(st)
        st.done[90500] = true; st.inLog[90500] = nil
        local again = 0
        OQ.Start(90501, nil, function(a) if a then again = again + 1 end end)
        local me = { cont = 990, wx = 0, wy = 0, map = 1, x = 0.5, y = 0.5 }
        local swaps = function(fn)
            with(N, "PlayerPos", function() return me end, function() with(N, "ToWorld", function(_, _, x, y) return 990, x * 100, y * 100 end, function()
            with(ns.services, "NearestWay", function() return { name = "Auctioneer Test", map = 1, x = 0.7, y = 0.2 } end, function()
                N.hiddenGoals, N.alongGoals = {}, {}
                fn()
            end) end) end)
        end
        swaps(function()
            st.said, st.later = {}, {}
            local shown = ns.routeMode.Ask("last", {}, stuckSteps())
            local g = shown[1]
            t:ok(#shown == 1 and g.key == OQ.WAIT and g.text:find("^Needs 40 Mageweave Cloth, you have 9") ~= nil, "on top: " .. tostring(g and g.text))
            t:ok(g.points[1] and g.points[1].x == 0.7 and not g.anywhere, "at the nearest auctioneer")
            t:ok(table.concat(g.details, "\n"):find("Your usual route waits", 1, true) ~= nil, "it says how to get the usual route back")
            t:ok(#st.said == 1 and st.said[1]:find("Needs 40 Mageweave Cloth", 1, true) ~= nil, "said at once in chat")
            runLater(st)
            t:eq(again, 1, "and in the window it was clicked in")
            t:ok(OQ.Said(90501):find("Needs 40 Mageweave Cloth, you have 9", 1, true) ~= nil, "which says the same words")
            ns.routeMode.Ask("last", {}, stuckSteps())
            t:eq(#st.said, 1, "said once, not at every look")
            t:ok(ns.routeMode.Ask("why", g) ~= nil and OQ.On(), "it's still your whole route")
            local doable = { key = "90501:1", text = "Deliver crates 1/3" }
            shown = ns.routeMode.Ask("last", { doable }, {})
            t:ok(#shown == 1 and shown[1] == doable and st.said[2]:find("can go on now", 1, true) ~= nil, "the cloth is there: its own step again")
            -- What you put first yourself isn't one of its steps.
            with(ns.picks, "Keys", function() return { ["zz:repair"] = 1 } end, function()
                shown = ns.routeMode.Ask("last", { { key = "zz:repair" } }, stuckSteps())
                t:ok(#shown == 2 and shown[1].key == OQ.WAIT, "a repair you put first doesn't hide it")
            end)
            -- Nothing known of it at all.
            shown = ns.routeMode.Ask("last", {}, {})
            t:eq(#shown, 0, "right after the click it's still being looked for")
            OQ.State().at = time() - 60
            shown = ns.routeMode.Ask("last", {}, {})
            t:ok(#shown == 1 and shown[1].anywhere and shown[1].text:find("your quest log says", 1, true) ~= nil, "later it says Flow doesn't know: " .. tostring(shown[1] and shown[1].text))
        end)
    end)
end)

local function find(items, words)
    for _, it in ipairs(items) do if it.text == words then return it end end
end
ns:Register("test", "click: Only this quest from a step's menu, Flow Quest Line, Flow Planner and the game's quest window", function(t)
    world(t, function(st)
        st.steps = steps()
        local it = find(ns.stepMenu.Items(st.steps[2]), OQ.WORDS)
        t:ok(it ~= nil and find(ns.stepMenu.Items(st.steps[7]), OQ.WORDS) == nil, "a quest's step has it, a repair hasn't")
        t:runs("the menu's click", it.func)
        t:ok(OQ.Is(90501), "it's on")
        it = find(ns.stepMenu.Items(st.steps[2]), OQ.BACK)
        t:ok(it ~= nil, "the same entry leads back")
        t:runs("back", it.func)
        t:ok(not OQ.On(), "and it's off")
        -- Flow Quest Line.
        local QL = ns.questLine
        local was = QL._Frame() and QL._Frame():IsShown() and QL._Frame().view.quest
        with(QL, "ChainOf", function() return { 90500, 90501, 90502 }, 2 end, function()
            local f = QL:Show(90501)
            t:eq(f.only:GetText(), OQ.WORDS, "its button")
            t:runs("the button", function() f.only:GetScript("OnClick")(f.only, "LeftButton") end)
            t:ok(OQ.Is(90501) and f.only:GetText() == OQ.BACK, "on, and it leads back now")
            t:ok(f.more:GetText():find("Custom route: only", 1, true) ~= nil, "the window says where to go first")
            f.only:GetScript("OnClick")(f.only, "LeftButton")
            t:ok(not OQ.On() and not f.more:GetText():find("Custom route: only", 1, true), "back")
            -- A part of it, right-clicked: the menu of any quest.
            local opened
            with(ns.menu, "Open", function(_, items) opened = items end, function() QL.RowMenu({ id = 90500, n = 1, name = "A Word First", state = "log" }, f.rows[1]) end)
            t:ok(opened and opened[3].text == OQ.WORDS and opened[4].customAdd, "a part has the menu of any quest")
        end)
        if was then QL:Show(was) else QL:Hide() end
        -- Flow Planner's found quests.
        local V, line = ns.planView, nil
        local found = { runs = {}, zones = {}, more = {}, quests = { { id = 90501, name = "Crates for the Bay", words = "in your log" } } }
        for _, l in ipairs(V.Found(found)) do if l.only == 90501 then line = l end end
        t:ok(line ~= nil and line.link and line.text:find(OQ.WORDS, 1, true) ~= nil, "a line of its own under the quest")
        with(V, "Paint", function() end, function() t:runs("Flow Planner's click", line.set) end)
        t:ok(OQ.Is(90501), "on")
        for i = 1, V.ONLY_MOST do found.quests[i + 1] = { id = 90777, name = "Elsewhere", words = "" } end
        line = nil
        for _, l in ipairs(V.Found(found)) do line = line or l.only end
        t:eq(line, nil, "with many found, no line each")
        OQ.Stop("back")
        -- The tab on the game's quest text.
        local def = ns:Get("gameButton", "onlyquest")
        -- (26.53.143: by the tab's own click when it's there: the map window has been opened this session.)
        local b = ns.gameButtons._Buttons().onlyquest
        local press = b and function() b:GetScript("OnClick")(b, "LeftButton") end or def.click
        with(ns.mapOpen, "TextShown", function() return 90501 end, function()
            t:runs("the tab's click", press)
            t:ok(OQ.Is(90501) and def.isOpen(), "on, and lit")
            t:runs("again", press)
            t:ok(not OQ.On(), "off")
        end)
        with(ns.mapOpen, "TextShown", function() return nil end, function()
            t:runs("with no quest's text open", press)
            t:ok(not OQ.On() and not def.isOpen() and def.needsWindow, "nothing to do, and nothing done")
        end)
    end)
end)

ns:Register("test", "click: a right click on a Flow Quest Log row has Only this quest, and the panel says where to go", function(t)
    world(t, function()
        local QR, said = ns.questReview, nil
        local row = { id = 90501, title = "Crates for the Bay", inLog = true, word = "now", why = "beside you", level = 30 }
        with(QR, "ShowDetails", function(lines) said = type(lines) == "table" and table.concat(lines, "\n") or lines end, function()
            local items = QR.RowItems(row)
            t:ok(items[1].title and items[2].text == "Open it" and items[3].text == OQ.WORDS and items[4].text == "Do this first", "open it, only this, do it first")
            t:ok(find(items, "Do its quest line first") and find(items, ns.stepMenu.MAP) and find(items, "Its quest line (Flow Quest Line)") and find(items, "Drop it..."), "its line, the map, Flow Quest Line, Drop")
            t:ok(not find(items, ns.nav.QUEST_LINK), "no entry to open the window it's in")
            row.inLog = false
            t:ok(not find(QR.RowItems(row), "Drop it..."), "nothing to drop when it isn't in your log")
            t:runs("the click", items[3].func)
            t:ok(OQ.Is(90501) and said and said:find("Custom route: only Crates for the Bay", 1, true) ~= nil, "on, and said in the window: " .. tostring(said))
            OQ.Stop("back")
            t:runs("Do this first", items[4].func)
            t:ok(ns.picks.List()[1] and ns.picks.List()[1].quest == 90501 and ns.picks.List()[1].alone, "the quest goes first, without what follows")
            t:eq(keysOf({ { key = tostring(#ns.focus.IdsOf(ns.picks.List()[1])) } }), "2", "it and the one before")
        end)
        if not InCombatLockdown() then
            local f = QR._Frame() or QR:Show()
            local shown, opened = f:IsShown(), nil
            local b = f.rows[1]
            local was, group = b.row, b.group
            b.row, b.group = row, nil
            with(QR, "RowMenu", function(r) opened = r end, function() b:GetScript("OnClick")(b, "RightButton") end)
            t:eq(opened, row, "the right button opens it")
            b.row, b.group = was, group
            if not shown then f:Hide() end
        end
    end)
end)

ns:Register("test", "the game's Focus: your own press on a quest's menu, never the game's doing or Flow's pin", function(t)
    local menu = { id = 90501, at = 100 }
    t:ok(GF.Judge(menu, 90501, nil, 103, nil), "its menu, then it's followed: you pressed Focus")
    t:ok(not GF.Judge(nil, 90501, nil, 103, nil), "no menu: a quest taken, a login, a click on the map")
    t:ok(not GF.Judge(menu, 90777, nil, 103, nil), "another quest than the menu's")
    t:ok(not GF.Judge(menu, nil, 90501, 103, nil), "none followed: Flow's pin took over, or you stopped")
    t:ok(not GF.Judge(menu, 90501, 90501, 103, nil), "it was followed already")
    t:ok(not GF.Judge(menu, 90501, nil, 100 + GF.SECS + 1, nil), "long after the menu")
    t:ok(not GF.Judge(menu, 90501, nil, 103, 102.8), "a quest changed in that moment")
    t:eq(GF.QuestOf({ questID = 5 }, { questID = 6 }), 5, "what the game hands the menu first")
    t:eq(GF.QuestOf(nil, { questID = 6 }), 6, "else its button's")
    t:eq(GF.QuestOf("x", {}), nil, "neither")
    world(t, function()
        local made
        local root = { CreateDivider = function() end, CreateButton = function(_, text, fn) made = { text = text, fn = fn } end }
        local seen, none = GF.seen, GF.noQuest
        GF.seen = {}
        GF.Opened("zz", { questID = 90501 }, root)
        t:ok(made and made.text == "Flow: " .. OQ.WORDS, "Flow's own entry is in the menu too")
        t:ok(not GF.Changed(nil, GetTime()) and not OQ.On(), "nothing is followed: nothing changes")
        t:ok(GF.Changed(90501, GetTime()) and OQ.Is(90501), "Focus: only this quest")
        t:ok(not GF.Changed(90777, GetTime()) and OQ.Is(90501), "the game moves to another by itself: the route stays")
        t:runs("the entry", made.fn)
        t:ok(not OQ.On(), "the entry leads back")
        GF.seen, GF.noQuest = seen, none
    end)
end)

ns:Register("test", "click: the bar of Only this quest brings your route back with one press, its right button has more", function(t)
    world(t, function()
        if not _G.FlowTracker then return end
        OQ.Start(90501)
        ns.focus.UpdateBar(); ns.routeMode.UpdateBar()
        local bar, mode = ns.focus.bar, ns.routeMode.bar   -- (26.53.214: a custom route, so its bar, and not a mode's beside it)
        t:ok(bar and bar:IsShown() and (bar.text:GetText() or ""):find("Custom route: only Crates for the Bay", 1, true) ~= nil, "the bar says which quest")
        t:ok(not (mode and mode:IsShown()), "one bar says it")
        t:ok(bar.x:GetText():find(ns.focus.BACK, 1, true) ~= nil, "and how to end it")
        local opened
        with(ns.menu, "Open", function(_, items) opened = items end, function() bar:GetScript("OnClick")(bar, "RightButton") end)
        t:ok(opened and OQ.On() and find(opened, OQ.BACK) ~= nil, "the right button: a menu")
        bar:GetScript("OnClick")(bar, "LeftButton")
        t:ok(not OQ.On(), "one press: back")
    end)
    ns.focus.UpdateBar(); ns.routeMode.UpdateBar()
end)
