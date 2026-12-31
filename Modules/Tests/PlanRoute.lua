-- Self-tests for the route following Flow Plan (Nav/PlanRoute.lua, RouteMode.lua, 26.52.51). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local FP, PR, RM, V = ns.flowPlan, ns.planRoute, ns.routeMode, ns.planView
local case = FP._case

local DUN = { [1159] = "sm", [1049] = "sm", [1048] = "sm", [2842] = "gno", [2841] = "gno" }
local KEPT = { "zonesOn", "dungeonRun", "dungeonOnly", "selectedKey", "sorter", "baseSorter", "focus", "dungeonIn" }
local theirPlan = case.kept   -- the player's case, worked out once

-- fn(state, said, nav) with a plan of the test's own that may run, and made-up zones, runs, picks and a custom route of
-- yours. Nothing is gathered or printed; everything is put back, also after an error.
local function follow(fn)
    local N, nav = ns.nav, ns.db.nav
    local was, pick, db, result, mods, said = {}, N.selection, ns.db.plan, FP.result, {}, {}
    for _, k in ipairs(KEPT) do was[k] = nav[k] end
    for _, k in ipairs({ "all", "mine", "gen", "took", "sig", "none", "pickZone", "waitGen", "loadedAt" }) do mods[k] = PR[k] end
    ns.db.plan = { want = { clean = true, new = "plan", zones = {}, quests = {},
        runs = { ["sm:Library"] = { dungeon = "sm", name = "Scarlet Monastery Library" }, ["gno:"] = { dungeon = "gno", name = "Gnomeregan" } } } }
    nav.zonesOn, nav.dungeonRun, nav.dungeonOnly = { [1413] = true }, { key = "own:", dungeon = "own", name = "Your own run" }, nil
    nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = "77:1", "custom", "distance", { { quest = 77, title = "Your own line" } }
    N.selection, PR.testing, PR.all, PR.mine, PR.took, PR.sig = { first = "77:1" }, true, nil, nil, nil, nil
    FP.result, FP.failed = theirPlan(), nil
    PR.Touch()
    local ok, err = pcall(function()
        with(N, "RequestCollect", function() end, function()
        with(ns.quests, "ZonesPicked", function() end, function()
        with(FP, "Soon", function() end, function()
        with(FP, "Start", function() end, function()
        with(FP, "DungeonOf", function(id) return DUN[id] end, function()
        with(PR, "Inside", function() return false end, function()   -- (wherever you really are)
        with(PR, "OnTaxi", function() return false end, function()
        with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() fn(ns.db.plan, said, nav) end)
        end) end) end) end) end) end) end)
    end)
    for _, k in ipairs(KEPT) do nav[k] = was[k] end
    N.selection, ns.db.plan, FP.result, FP.ticked, PR.testing = pick, db, result, nil, nil
    for _, k in ipairs({ "all", "mine", "gen", "took", "sig", "none", "pickZone", "waitGen", "loadedAt" }) do PR[k] = mods[k] end
    PR.Touch()
    ns.theme:UpdateRoute()
    if ns.dungeons then ns.dungeons.dirty = true end
    pcall(RM.Update)
    if not ok then error(err, 0) end
end
local function step(key, map, o)
    local g = { key = key, points = map and { { map = map, x = 0.5, y = 0.5 } } or nil }
    for k, v in pairs(o or {}) do g[k] = v end
    return g
end
local function keys(list)
    local out = {}
    for i, g in ipairs(list) do out[i] = g.key end
    return table.concat(out, " ")
end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

ns:Register("test", "plan route: with no plan nothing else decides the route: your zones, runs and custom route", function(t)
    follow(function(st, _, nav)
        t:ok(RM.On() == nil and RM.Ask("title") == nil and RM.Said() == nil, "nothing is on")
        t:ok(ns.nav.ZonesSel() == nav.zonesOn and ns.dungeons.RunRec() == nav.dungeonRun, "your own zones and runs are the ones asked for")
        t:ok(ns.focus.Active() and ns.xpValue:Mode() == "custom" and PR.MenuItems() == nil, "your custom route is in force")
        t:ok(not st.on, "looking at a plan doesn't start it")
    end)
end)

ns:Register("test", "plan route: started, its zones and runs count; stopped, yours are back as they were", function(t)
    follow(function(st, said, nav)
        local zones, run, focus = nav.zonesOn, nav.dungeonRun, nav.focus
        t:ok(PR.Start() and RM.On() ~= nil, "it starts")
        t:eq(PR.Title(), string.format("Stop 1 of %d: Mulgore", #theirPlan().stops), "it says which stop you're on")
        t:ok(said[1]:find("Mulgore", 1, true) and said[2]:find("back when the plan ends", 1, true), "and what happens to yours")
        t:ok(ns.nav.ZoneOn(1412) and ns.nav.ZoneOn(1434) and not ns.nav.ZoneOn(1413), "the plan's zones are the picked ones, yours aren't")
        t:ok(ns.dungeons:IsPrepared("gno:") and ns.dungeons:IsPrepared("sm:Library") and not ns.dungeons:IsPrepared("own:"), "and its runs")
        t:ok(not ns.focus.Active() and ns.focus.KindsOn() and ns.xpValue:Mode() == "distance", "your custom route waits; the errands go by its ticks")
        t:ok(ns.nav.selection == nil, "its first step isn't this route's")
        t:ok(nav.zonesOn == zones and count(zones) == 1 and nav.dungeonRun == run and run.key == "own:" and nav.focus == focus and #focus == 1 and nav.sorter == "custom",
            "nothing of yours was written")
        PR.Stop()
        t:ok(RM.On() == nil and ns.nav.ZoneOn(1413) and not ns.nav.ZoneOn(1434) and ns.dungeons:IsPrepared("own:"), "stopped: your zones and runs")
        t:ok(ns.focus.Active() and nav.selectedKey == "77:1" and ns.nav.selection.first == "77:1", "your custom route, its first step first")
        t:ok(count(st.want.runs) == 2 and st.cur == nil and st.stops == nil, "the ticks are kept, the rest is gone")
    end)
end)

ns:Register("test", "plan route: it survives a reload: the same stop, and yours still waiting", function(t)
    follow(function(st, _, nav)
        PR.Start()
        PR.Next("skip")
        local title = PR.Title()
        -- (What the game writes and reads back: tables, no functions, nothing shared.)
        local function copy(v, depth)
            t:ok(depth < 12 and type(v) ~= "function" and type(v) ~= "userdata", "it can be saved")
            if type(v) ~= "table" then return v end
            local out = {}
            for k, x in pairs(v) do out[k] = copy(x, depth + 1) end
            return out
        end
        ns.db.plan = copy(st, 0)
        PR.all, PR.mine, PR.took, PR.sig, PR.none, FP.result, PR.loadedAt = nil, nil, nil, nil, nil, nil, GetTime()
        PR.Touch()
        t:ok(RM.On() ~= nil and PR.Title() == title, "on the same stop: " .. PR.Title())
        t:ok(ns.nav.ZoneOn(1434) and ns.dungeons:IsPrepared("gno:"), "with its zones and runs")
        local cur = ns.db.plan.cur
        PR.mine = {}
        for _ = 1, 5 do PR.gen = PR.gen + 1; PR.Tick() end
        t:ok(ns.db.plan.cur == cur, "nothing is called done in the first seconds")
        PR.Stop()
        t:ok(nav.selectedKey == "77:1" and ns.nav.ZoneOn(1413), "and yours are back after it")
    end)
end)

ns:Register("test", "plan route: the route is the stop you're on: its steps, the errands, the way there and your pick", function(t)
    follow(function(st)
        PR.Start()
        PR.Next("skip")   -- (the Undercity)
        t:eq(st.cur.name, "Undercity", "the second stop")
        local list = { step("1159:done", 1458, { finished = true }), step("5763:done", 1434, { finished = true }), step("96259:1", 1412),
            step("pickup:900", 1458), step("repair:1", 1458), step("cross:0", nil, { toCont = 0 }), step("cross:1", nil, { toCont = 1 }),
            step("dungeon:sm:Library", 1420), step("1164:1", 1417) }
        with(ns.nav, "ZoneOf", function(map) return map end, function()
        with(ns.nav, "PlayerPos", function() return { cont = 1, wx = 0, wy = 0, map = 1412 } end, function()
        with(ns.nav, "GoalZone", function(g) return g.points and g.points[1].map end, function()
            t:eq(keys(PR.Filter(list)), "1159:done repair:1 cross:0", "its hand-in, an errand, and the crossing to it")
            t:ok(PR.all == list and ns.focus.SetAside() == list, "what's left out is known, for Flow Quest Log")
            local who, how = ns.focus.AsideBy(select(2, ns.focus.SetAside()))
            t:ok(who == "your plan" and how:find("pause", 1, true), "which says by whom, and what brings it back")
            st.want.new = "any"
            PR.Touch()
            t:ok(keys(PR.Filter(list)):find("pickup:900", 1, true) ~= nil, "anything on the way: its quests to pick up too")
            ns.nav.selection = { first = "5763:done" }
            t:ok(keys(PR.Filter(list)):find("5763:done", 1, true) ~= nil, "a step you picked elsewhere is on it")
            t:ok(ns.nav.ZoneOn(1434), "and its zone counts")
            PR.Next("skip")   -- (the Monastery)
            ns.nav.selection = nil
            t:eq(keys(PR.Filter(list)), "repair:1 cross:0 dungeon:sm:Library", "at a run's stop: its entrance")
        end) end) end)
    end)
end)

ns:Register("test", "plan route: a hand-in of work at a later stop isn't on the route before that work is done", function(t)
    local work, hand, run, after = step("1:1", 1417), step("1:done", 1458, { deps = { "1:1" } }), step("dungeon:sm:", 1420, { deps = { "pickup:2" } }), step("x:1", 1458, { deps = { "1:done" } })
    local ready, take = step("3:done", 1458, { finished = true, deps = { "3:1" } }), step("pickup:2", 1412)
    local all = { work, hand, run, after, ready, take }
    t:eq(keys(PR.DropWaiting({ hand, run, after, ready }, all)), "dungeon:sm: 3:done", "it and what waits for it wait; a run's entrance and a finished quest don't")
    t:eq(keys(PR.DropWaiting({ work, hand, after }, all)), "1:1 1:done x:1", "with its work at this stop it's there")
    t:eq(keys(PR.DropWaiting({ hand }, all, "1:done")), "1:done", "and when you picked it yourself")
end)

ns:Register("test", "plan route: a stop's long name is short under the arrow", function(t)
    t:eq(PR.Short("Alterac Mountains, Hillsbrad Foothills and Arathi Highlands"), "Alterac Mountains + 2 more", "three zones")
    t:eq(PR.Short("Hillsbrad Foothills and Arathi Highlands"), "Hillsbrad Foothills + 1 more", "two long ones")
    t:eq(PR.Short("Undercity"), "Undercity", "one as it is")
end)

ns:Register("test", "plan route: a stop ends when its quests say so, never at one empty look", function(t)
    t:ok(PR.Settled("hand", { inLog = false }) and not PR.Settled("hand", { inLog = true }), "a hand-in: when the quest has left the log")
    t:ok(PR.Settled("do", { inLog = true, ready = true, there = true }) and not PR.Settled("do", { inLog = true, there = true }), "work: when it's finished")
    t:ok(PR.Settled("do", { inLog = false, there = true }), "or the quest was dropped")
    t:ok(PR.Settled("take", { completed = true }) and not PR.Settled("take", {}), "a quest to take: taken")
    t:ok(not PR.Settled("look", {}) and PR.Settled("look", { been = true }), "a zone to quest in: not before you've been there")
    t:ok(PR.RunOver(true, true, false, 0) and PR.RunOver(false, false, true, 0) and not PR.RunOver(true, true, true, 1) and not PR.RunOver(true, false, false, 0),
        "a run: in and out again, or its quests done; never with one left")
    t:eq(PR.Verdict(60, 2, true, false), nil, "two looks aren't enough")
    t:eq(PR.Verdict(5, 5, true, false), nil, "nor five seconds")
    t:eq(PR.Verdict(12, 3, true, false), "done", "three looks and ten seconds: done")
    t:eq(PR.Verdict(12, 3, false, false), nil, "quests left that can't be done: longer")
    t:eq(PR.Verdict(50, 9, false, false), "stuck", "then on, saying so")
    t:eq(PR.Verdict(500, 99, false, true), nil, "a run with quests left waits for you")
end)

ns:Register("test", "plan route: a stop done, one skipped, one that can't be done, and the end", function(t)
    follow(function(st, said)
        PR.Start()
        PR.loadedAt = GetTime() - 1000
        local total = PR.Total()
        with(ns.quests, "InLog", function() return false end, function()
            with(ns.nav, "PlayerPos", function() return { cont = 1, wx = 0, wy = 0, map = 1412 } end, function()
            with(ns.nav, "Goals", function() return {} end, function()
                PR.mine = {}
                PR.Tick()
                t:eq(st.cur.name, "Mulgore", "one empty look: still there")
                PR.gen, PR.none.at = PR.gen + 5, PR.none.at - 60
                PR.Tick()
                t:eq(st.cur.name, "Undercity", "its quests handed in: on to the next")
            end) end)
        end)
        t:ok(PR.Total() == total and PR.At() == 2 and st.out == nil, "counted, and nothing of it left over")
        with(ns.quests, "InLog", function() return true end, function() PR.Next("skip") end)
        t:ok(st.out[1159] == "skipped" and st.done[2].how == "skip", "skipped: its hand-ins are under Later")
        FP.BringBack(1159)
        t:eq(st.out[1159], nil, "put back")
        with(ns.quests, "InLog", function() return true end, function() PR.Next("stuck") end)
        t:ok(st.ran.sm == true and said[#said - 1]:find("Nothing more can be done", 1, true), "one that can't be done says so")
        for _ = 1, 30 do if not st.wait then PR.Next("done") end end
        t:ok(st.wait and RM.On() and PR.Title():find("next", 1, true), "after the last it looks once more")
        PR.gen = PR.gen + 1
        PR.Took({ stops = {}, by = {} })
        t:ok(not st.on and st.finished.n == total and said[#said]:find("Your plan is done", 1, true), "then it's done")
        t:ok(ns.nav.ZoneOn(1413) and ns.nav.selection.first == "77:1", "and yours are back")
    end)
end)

ns:Register("test", "plan route: on a flight or in a dungeon no stop is judged", function(t)
    follow(function(st)
        PR.Start()
        PR.loadedAt = GetTime() - 1000
        local function look(where)
            PR.mine, PR.none = {}, nil
            if where then with(PR, where, function() return true end, PR.Tick) else PR.Tick() end
            return PR.none ~= nil
        end
        with(ns.nav, "PlayerPos", function() return { cont = 1, wx = 0, wy = 0, map = 1412 } end, function()
        with(ns.nav, "Goals", function() return {} end, function()
            t:ok(not look("OnTaxi"), "not on a flight")
            t:ok(not look("Inside"), "nor in a dungeon")
            t:ok(look(nil), "on the ground it is")
        end) end)
        t:eq(st.cur.name, "Mulgore", "and one look doesn't move you on")
    end)
end)

ns:Register("test", "plan route: worked out again, the stop you're on stays; a dropped quest leaves it", function(t)
    follow(function(st)
        PR.Start()
        PR.Next("done")
        local l = case.theirs()
        for i = #l.rows, 1, -1 do if l.rows[i].id == 1159 then table.remove(l.rows, i) end end
        for i = #l.goals, 1, -1 do if l.goals[i].key == "1159:done" then table.remove(l.goals, i) end end
        local w = case.wants(); w.runs[2].opens = nil
        local o = FP.Fixed()
        t:ok(o.first and o.first["z:1458"], "it holds on to the stop you're on")
        local at = st.cur.at
        PR.Took(case.plan(l, w, nil, o))
        t:ok(st.cur.name == "Undercity" and st.cur.at == at, "still the Undercity")
        t:ok(not st.cur.quests[1159] and st.cur.quests[96988], "without the quest you dropped")
        t:eq(#st.done, 1, "the one behind you stays behind")
        PR.Took(case.plan(l, { zones = { ["z:1417"] = true }, level = 36, runs = {} }), true)
        t:eq(st.cur.name, "Arathi Highlands", "unticked: on to what you did tick")
    end)
end)

ns:Register("test", "plan route: a run behind you isn't planned twice; its finished quests are still handed in", function(t)
    local l, w = case.theirs(), case.wants()
    w.clean = false
    FP.LeaveOut(w.runs, {}, { ran = { gno = true } })
    local p = case.plan(l, w)
    t:ok(case.at(p, "Gnomeregan") == nil and case.at(p, "Scarlet Monastery") ~= nil, "only the other run: " .. case.names(p))
    local _, stv = case.at(p, "Stranglethorn")
    t:ok(stv ~= nil and #stv.jobs == 1, "its finished quest is handed in")
    for _, e in ipairs(p.rest) do if e.id == 2841 then t:ok(e.why:find("behind you", 1, true), "one left undone says so: " .. e.why) end end
    local looks = { { zone = 1417 }, { zone = 1434 } }
    FP.LeaveOut({}, looks, { looked = { ["1417"] = true } })
    t:ok(#looks == 1 and looks[1].zone == 1434, "nor a zone you went on from")
end)

ns:Register("test", "plan route: back to a stop just left when it has something new, not for a hand-in planned there later", function(t)
    local prev, cur = { has = { a = true } }, { has = { b = true } }
    local later = { has = { a = true }, jobs = { { key = "1:done", quest = 1, place = "a", loose = true, needs = { ["1:1"] = true } } } }
    cur.jobs = {}
    t:eq(PR.More({ cur, later }, prev, cur), nil, "a hand-in for work still to do elsewhere: no")
    later.jobs[2] = { key = "2:1", quest = 2, place = "a", needs = {} }
    local more = PR.More({ cur, later }, prev, cur)
    t:ok(more and #more.jobs == 1 and more.jobs[1].quest == 2, "a new quest there: that one alone")
end)

ns:Register("test", "plan route: a zone or run you tick by hand is ticked in both; many at once only in yours", function(t)
    follow(function(st, said, nav)
        PR.Start()
        with(ns.zoneNotice, "Check", function() end, function()
            ns.nav.SetZoneOn(1417, true)
            t:ok(nav.zonesOn[1417] and st.want.zones[1417] and ns.nav.ZoneOn(1417), "a zone: yours and the plan's")
            ns.nav.SetZoneOn(1417, false)
            t:ok(not nav.zonesOn[1417] and not st.want.zones[1417], "and off again")
            with(ns.nav, "Collect", function() end, function()
                ns.dungeons:Unprepare("gno:")
                t:ok(st.want.runs["gno:"] == nil and nav.dungeonRun.key == "own:" and not ns.dungeons:IsPrepared("gno:"), "a run off: the plan's, and your own stays")
                ns.dungeons:Cancel()
            end)
            t:ok(nav.dungeonRun.key == nil and count(st.want.runs) == 1 and said[#said]:find("Your own dungeon runs", 1, true), "all runs cleared: yours alone, and it says so")
            with(ns.nav, "ZonesOnFor", function() return { [1413] = true, [1412] = true } end, function() ns.nav.SelectZones("all") end)
            t:ok(nav.zonesOn[1412] and count(st.want.zones) == 0 and said[#said]:find("Your own zones", 1, true), "many zones: yours alone, and it says so")
        end)
    end)
end)

ns:Register("test", "plan route: a step you pick, or add with a click, goes first in the plan; your custom route waits", function(t)
    follow(function(st, said, nav)
        PR.Start()
        ns.nav:Select("96259:1")
        t:ok(ns.nav.selection.first == "96259:1" and #nav.focus == 1, "picked: first, not a line of your custom route")
        ns.nav:Select(nil)
        t:ok(ns.nav.selection == nil and #nav.focus == 1 and nav.sorter == "custom", "cleared: your custom route isn't")
        PR.all = { step("5763:done", 1434, { text = "Turn in a quest" }) }
        ns.nav.CustomAdd(false, function() ns.nav:Select("5763:done") end)
        t:ok(#nav.focus == 1 and ns.nav.selection and ns.nav.selection.first == "5763:done", "added with a click: first in the plan, " .. #nav.focus .. " line")
        t:eq(ns.focus.State(), "first", "and the route says you changed it")
        t:ok(ns.focus.StateText():find("first, then your plan", 1, true) ~= nil, "the bar: " .. ns.focus.StateText())
        t:ok(st.on and not ns.nav.addingCustom and not ns.nav.addFirst, "the plan goes on")
        ns.focus.ClearClick()
        t:ok(ns.focus.State() == nil and st.on and #nav.focus == 1 and nav.sorter == "custom", "the bar's x: only that undone; your custom route still waits")
        ns.nav.CustomAdd(false, function() ns.nav:Select("5763:done") end)
        ns.xpValue:SetMode("xp")
        t:ok(ns.focus.State() == nil and #nav.focus == 1 and nav.sorter == "custom" and nav.baseSorter == "xp", "the Most XP radio: undone too, and the plan goes by that order")
    end)
end)

ns:Register("test", "plan route: paused, professions mode and what you changed yourself", function(t)
    follow(function(st)
        local before = ns.loginPromise.Choice()
        PR.Start()
        local on = ns.loginPromise.Choice()
        t:ok(ns.loginPromise.ChoiceWords(before, on):find("your plan", 1, true), "starting it is your choice, no broken promise")
        PR.Pause()
        t:ok(RM.On() == nil and ns.nav.ZoneOn(1413) and ns.nav.selection.first == "77:1", "paused: your own route")
        local _, words, waiting = RM.Said()
        t:ok(waiting and words:find("Mulgore", 1, true), "the bar says where it waits")
        t:ok(#PR.MenuItems() == 3, "and the menu offers to go on")
        PR.GoOn()
        t:ok(RM.On() ~= nil and st.cur.name == "Mulgore" and ns.nav.selection == nil, "going on: the same stop")
        with(ns.profFocus, "On", function() return true end, function()
            t:ok(RM.On() == nil and select(2, RM.Said()):find("professions mode", 1, true), "professions mode goes in front, and the bar says so")
        end)
        t:ok(ns.loginPromise.ChoiceKey(ns.loginPromise.Choice()) ~= ns.loginPromise.ChoiceKey(on), "each is a change of yours")
        t:ok(PR.On() and st.on, "and it's on again after")
    end)
end)

ns:Register("test", "plan route: a quest given here that the plan leaves out says why", function(t)
    follow(function(st)
        PR.Start()
        local r = RM.Ask("refuses", 5)
        t:ok(r:find("no new quests", 1, true), "only for this plan: " .. r)
        st.want.new = "any"
        t:ok(RM.Ask("refuses", 5):find("the stop you're on", 1, true), "anything on the way, at the stop you're on")
    end)
end)

ns:Register("test", "click: plan route: the bar's menu, Start, Done, Skip, Pause and Stop", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    follow(function(st)
        with(FP, "Dungeons", function() return {} end, function() with(FP, "Zones", function() return {} end, function()
            local f = V.Show()
            V.asPlan = true   -- (the stops of the ticks, not the route: PlanList.lua)
            V.Paint()
            local function click(b, what)
                local ok, err = pcall(b:GetScript("OnClick"), b, "LeftButton")
                t:ok(ok, what .. (ok and " answers" or (": " .. tostring(err))))
            end
            local function row(has) return FP._rowWith("right", has) end
            t:ok(f.start:GetText() == "Start this plan" and not f.stop:IsShown(), "not started: one button")
            click(f.start, "Start")
            t:ok(st.on and f.start:GetText() == "Pause" and f.stop:IsShown(), "started: Pause and Stop")
            t:ok(f.rightTitle:GetText():find("Stop 1 of", 1, true) ~= nil, "the window says which stop")
            local b = row(function(l) return l.cur end)
            t:ok(b and b.mark:IsShown() and b.skip:IsShown(), "the stop you're on has Done and Skip")
            t:ok(row(function(l) return l.i == 2 end).mark:IsShown() == false, "the others Skip alone")
            if RM.bar then
                local items
                with(ns.menu, "Open", function(_, list) items = list end, function() click(RM.bar, "The bar") end)
                t:ok(items and items[1].title and #items == 6, "the bar opens skip, done, pause, stop and the window")
                for _, it in ipairs(items or {}) do t:ok(it.title or type(it.func) == "function", tostring(it.text) .. " does something") end
            end
            t:ok(#PR.Tip() >= 4 and type(RM.Ask("empty")) == "string", "its tooltip and the empty route have words")
            click(b.mark, "Done")
            t:ok(#st.done == 1 and st.cur.name == "Undercity", "Done goes on")
            V.Paint()
            t:ok(row(function(l) return l.past end) ~= nil, "the one behind you is listed")
            click(f.start, "Pause")
            t:ok(st.paused and f.start:GetText() == "Go on", "paused")
            click(f.start, "Go on")
            t:ok(not st.paused, "going on")
            click(f.stop, "Stop")
            t:ok(not st.on and f.start:GetText() == "Start this plan", "stopped")
            b = row(function(l) return l.i == 2 end)
            with(ns.quests, "InLog", function() return true end, function() click(b.skip, "Skip, before it's started") end)
            t:ok(st.out and next(st.out) ~= nil, "a stop you don't want is left out")
            f:Hide()
        end) end)
        st.out = nil
        ns.commands.plan("start")
        t:ok(st.on, "/flow plan start")
        ns.commands.plan("skip"); ns.commands.plan("done")
        t:eq(#st.done, 2, "/flow plan skip and done")
        ns.commands.plan("pause")
        t:ok(st.paused, "/flow plan pause")
        ns.commands.plan("go")
        t:ok(not st.paused, "/flow plan go")
        ns.commands.plan("stop")
        t:ok(not st.on, "/flow plan stop")
    end)
    if shown then V.Show() end
end)

ns:Register("test", "plan route: a mode that fails gives you your own answers, and is logged once", function(t)
    follow(function(st, _, nav)
        PR.Start()
        with(RM.On(), "zones", function() error("a test's error") end, function()
            t:ok(ns.nav.ZonesSel() == nav.zonesOn, "your zones")
        end)
        t:ok(st.on, "and the plan goes on")
    end)
end)
