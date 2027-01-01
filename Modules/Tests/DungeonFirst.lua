-- Self-tests for a dungeon run's quests before its entrance (Nav/DungeonFirst.lua, Nav/RouteReady.lua, 26.53.236): through every cut of
-- the route, right after a login, and the words and numbers that go with it. Made-up quests and people; Flow's own functions stood in for.

local _, ns = ...
local with = ns.tests.With

local function withAll(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    return with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local function joined(list) return table.concat(list, "\n") end

-- Three to fetch in a town (the third from a board Flow has no spot for), one on its way to you, and the dungeon.
local RIG, RING, POSTER, LEAD = 900101, 900102, 900103, 900104
local NOGG, CITY, CAVE = 990001, 1637, 721
local QUESTS = {
    [RIG] = { Id = RIG, name = "Rig Test", level = 35, Starts = { NPC = { NOGG } } },
    [RING] = { Id = RING, name = "Ring Test", level = 34, Starts = { NPC = { NOGG } } },
    [POSTER] = { Id = POSTER, name = "Poster Test", level = 34, Starts = { GameObject = { 990002 } } },
}
local function at(x) return { map = 1, x = 0.5, y = 0.5, cont = 0, wx = x, wy = 0 } end
local function questie(_, what, id)
    if what == "GetQuest" then return QUESTS[id] end
    if what == "GetNPC" then return id == NOGG and { name = "Nogg", spawns = { [CITY] = { { 76, 25 } } } } or nil end
    if what == "GetObject" then return id == 990002 and { name = "Poster", spawns = { [CITY] = { { 50, 50 } } } } or nil end
end
local function newRun(pickups, o)
    local r = ns.dungeons.NewRun("flowtest", "Test Cave")
    r.pickups, r.count, r.entrance, r.quests = pickups, #pickups, at(900), pickups
    for k, v in pairs(o or {}) do r[k] = v end
    return r
end
-- fn(run, steps): the run on your route; steps() is what its own source of steps gives now, with two quests of the zone you're in.
-- have: { [id] = true } in your log; cant: { [id] = true } not offered.
local function scene(run, fn, have, cant)
    local D, N, Q = ns.dungeons, ns.nav, ns.quests
    have, cant = have or {}, cant or {}
    withAll({
        { D, "Run", function(_, key) return key == run.key and run or nil end }, { D, "RunRec", function() return { key = run.key, name = run.name } end },
        { D, "SeaPicks", function() return {}, {} end }, { D, "RunOnly", function() return false end }, { D, "FilterInside", function(_, l) return l end },
        { Q, "QuestieGet", questie }, { Q, "InLog", function(_, id) return have[id] == true end }, { Q, "IsCompleted", function() return false end },
        { Q, "WhyNot", function(_, q) if cant[q.Id] then return "high", 50 end end }, { Q, "ZoneName", function() return "Orgrimmar" end },
        { Q, "SpreadPoints", function() return { at(300) } end }, { Q, "ComingAgain", function() end },
        { ns.questHeld, "Finished", function() return {}, {} end }, { ns.leanLog, "RunWaits", function() return nil end },
        { ns.leanLog, "Hold", function(l) return l, {} end }, { ns.finishZone, "Hold", function(l) return l, {} end },
        { N, "PlayerPos", function() return at(0) end }, { N, "RequestCollect", function() end }, { ns.perf, "Later", function() end },
        { ns.startUp, "Queue", function() end }, { ns.db.nav, "hidden", {} }, { ns.db.nav, "dungeonIn", nil }, { ns.db.nav, "dungeonGo", nil }, { N, "stepsWere", nil }, { N, "profsWere", nil },
    }, function()
        fn(run, function()
            local list = {}
            for _, g in ipairs(ns:Get("navGoal", "dungeon").collect() or {}) do g.provider = "dungeon"; list[#list + 1] = g end
            list[#list + 1] = { key = "900150:1", text = "Loot Bark", points = { at(10) }, provider = "quests", level = 40 }
            list[#list + 1] = { key = "900151:1", text = "Loot Fur", points = { at(20) }, provider = "quests", level = 40 }
            return list
        end)
    end)
end
local real = { Goals = ns.nav.Goals }
-- The route of these steps, as it's cut: { [key] = its place, or why it's held }, how many are on it, and the first key as planned.
local function route(list)
    local N = ns.nav
    N:Collect(list)
    local on, goals = {}, real.Goals(N) or {}
    for i, g in ipairs(goals) do on[g.key] = i end
    for _, g in ipairs(N.blockedGoals or {}) do on[g.key] = on[g.key] or ("held: " .. tostring(g.blockedBy)) end
    local plan = #goals > 0 and N.PlanWith(at(0), goals, {}) or {}
    return on, #goals, plan[1] and plan[1].goal.key, plan
end
local DOOR = "dungeon:flowtest:"
local function place(plan, key) for i, s in ipairs(plan or {}) do if s.goal.key == key then return i end end end

ns:Register("test", "dungeon first: no tick takes a run's quest and leaves its entrance", function(t)
    local N = ns.nav
    scene(newRun({ RIG, RING }), function(_, steps)
        for _, case in ipairs({ { "every kind ticked", true }, { "none ticked (1 January: \"Enter Gnomeregan\" was all that was left)", false } }) do
            with(N, "Includes", function() return case[2] end, function()
                local on, _, first, plan = route(steps())
                t:eq(type(on["pickup:" .. RIG]), "number", case[1] .. ": its first quest is on the route")
                t:eq(type(on["pickup:" .. RING]), "number", case[1] .. ": and its second")
                t:ok(on[DOOR] == nil or first ~= DOOR, case[1] .. ": the entrance doesn't lead: " .. tostring(first))
                local door = place(plan, DOOR)
                t:ok(door and door > place(plan, "pickup:" .. RIG) and door > place(plan, "pickup:" .. RING), case[1] .. ": it comes after both")
            end)
        end
    end)
end)

ns:Register("test", "dungeon first: whatever cuts the route, a mode, a zone or the order, the entrance stays behind its quests", function(t)
    local N, RM = ns.nav, ns.routeMode
    local function onlyDoor(list)
        local out = {}
        for _, g in ipairs(list) do if g.key == DOOR then out[#out + 1] = g end end
        return out
    end
    local function check(name)
        return function(_, steps)
            local on, _, first = route(steps())
            t:ok(first ~= DOOR, name .. ": the entrance doesn't lead")
            t:ok(type(on["pickup:" .. RIG]) == "number" or type(on[DOOR]) ~= "number", name .. ": nor is it there without its quest: " .. tostring(on[DOOR]))
        end
    end
    with(N, "Includes", function() return true end, function()
        scene(newRun({ RIG }), function(run, steps)
            with(RM, "On", function() return { key = "flowtest" } end, function()
            with(RM, "Ask", function(what, list) if what == "filter" then return onlyDoor(list) elseif what == "runs" then return { key = run.key } end end, function()
                check("a mode that keeps only the entrance")(run, steps)
            end) end)
            with(N, "ZonesSel", function() return {} end, function() check("no zone of yours ticked")(run, steps) end)
            with(ns.xpValue, "Apply", function(_, list) return onlyDoor(list) end, function() check("the order keeps only the entrance")(run, steps) end)
            with(ns.roundTrip, "Cut", onlyDoor, function()
                check("a trip that cuts its quest")(run, steps)
                local on = route(steps())
                t:ok(tostring(on[DOOR]):find("first: Rig Test", 1, true) ~= nil, "and it says what it waits for: " .. tostring(on[DOOR]))
            end)
            local list = steps()
            local kept = ns.dungeonFirst.Bring(ns.focusMode.Filter(list) or {}, list)
            local door, rig = false, false
            for _, g in ipairs(kept) do door, rig = door or g.key == DOOR, rig or g.key == "pickup:" .. RIG end
            t:ok(rig or not door, "Auto's own cut")
        end)
    end)
end)

-- The main rule (26.53.240): whatever takes a run's quests off the route, its entrance isn't left there without them.
local function eachFilter(t, from, to)
    local N, RM, FM = ns.nav, ns.routeMode, ns.focusMode
    local function noPickup(list)
        local out = {}
        for _, g in ipairs(list) do if not tostring(g.key):find("^pickup:") then out[#out + 1] = g end end
        return out
    end
    local function none(list) return {}, list end
    local cuts = {
        { "every kind unticked", { { N, "Includes", function() return false end } } },
        { "no zone ticked", { { N, "ZonesSel", function() return {} end } } },
        { "zones finished first, none ticked", { { N, "ZonesSel", function() return {} end }, { N, "ZonesFirstOn", function() return true end } } },
        { "Auto's dropping of what waits (it kept an entrance whose quest it had cut)", { { RM, "On", function() return { key = "flowtest" } end },
            { RM, "Ask", function(what, list) if what == "filter" then return FM.DropWaiting(noPickup(list), list) end end } } },
        { "a custom route without the quest", { { ns.focus, "Filter", noPickup } } },
        { "only the dungeon run", { { ns.dungeons, "FilterOnly", function(_, list) return noPickup(list) end } } },
        { "a party member's quests", { { ns.partyHelp, "FilterGoals", function(_, list) return noPickup(list) end } } },
        { "a full quest log", { { ns.logRoom, "Gather", function(list) return noPickup(list), {} end } } },
        { "a lean quest log", { { ns.leanLog, "Hold", function(list) return noPickup(list), {} end } } },
        { "the zone first", { { ns.finishZone, "Hold", function(list) return noPickup(list), {} end } } },
        { "a city's quests by kind", { { N, "CityRiders", function(list) return noPickup(list), {} end } } },
        { "the order", { { ns.xpValue, "Apply", function(_, list) return noPickup(list) end } } },
        { "a trip there and back", { { ns.roundTrip, "Cut", noPickup } } },
    }
    scene(newRun({ RIG, RING }), function(_, steps)
        for i = from, math.min(to, #cuts) do
            local c = cuts[i]
            local set = c[2]
            if c[1] ~= "every kind unticked" then set[#set + 1] = { N, "Includes", function() return true end } end
            withAll(set, function()
                local on, _, first = route(steps())
                local both = type(on["pickup:" .. RIG]) == "number" and type(on["pickup:" .. RING]) == "number"
                t:ok(first ~= DOOR, c[1] .. ": the entrance doesn't lead")
                t:ok(both or type(on[DOOR]) ~= "number", c[1] .. ": it's there with both quests or not at all: " .. tostring(on[DOOR]))
            end)
        end
        if to < #cuts then return end
        local all = { { N, "Includes", function() return false end }, { N, "ZonesSel", function() return {} end }, { ns.partyHelp, "FilterGoals", none } }
        withAll(all, function() t:ok(type(route(steps())[DOOR]) ~= "number", "all cut: no entrance either") end)
        -- Its own tick taken off: the run goes whole.
        withAll({ { ns.dungeons, "RunRec", function() return {} end }, { N, "Includes", function() return true end } }, function()
            local on = route(steps())
            t:ok(on[DOOR] == nil and on["pickup:" .. RIG] == nil and type(on["900150:1"]) == "number", "the run unticked: neither, and the rest stays")
        end)
    end)
end
ns:Register("test", "dungeon first: no filter leaves the entrance without its quests: kinds, zones and modes", function(t) eachFilter(t, 1, 5) end)
ns:Register("test", "dungeon first: no filter leaves the entrance without its quests: a party's, a full log and the zone first", function(t) eachFilter(t, 6, 10) end)
ns:Register("test", "dungeon first: no filter leaves the entrance without its quests: the order, a trip, and all at once", function(t) eachFilter(t, 11, 99) end)

ns:Register("test", "dungeon first: one you skipped or can't have isn't waited for, and the entrance says so", function(t)
    local N = ns.nav
    local function door(steps) for _, g in ipairs(steps()) do if g.key == DOOR then return g end end end
    scene(newRun({ RIG, RING }), function(_, steps)
        local g = door(steps)
        t:eq(#(g and g.deps or {}), 2, "it waits for both")
        t:ok(joined(g.details):find("Before you go: Rig Test (Nogg, Orgrimmar); Ring Test (Nogg, Orgrimmar).", 1, true) ~= nil, "named, with where: " .. joined(g.details))
        ns.db.nav.hidden["pickup:" .. RIG] = true
        g = door(steps)
        t:ok(#g.deps == 1 and g.deps[1] == "pickup:" .. RING, "one skipped: only the other")
        t:ok(joined(g.details):find("Left out: Rig Test (you skipped it).", 1, true) ~= nil, "and it says so")
        with(N, "Includes", function() return true end, function()
            local on = route(steps())
            t:ok(type(on[DOOR]) == "number", "the skipped one doesn't hold it: " .. tostring(on[DOOR]))
        end)
        ns.db.nav.hidden["pickup:" .. RIG] = nil
    end)
    scene(newRun({ RIG, POSTER }), function(_, steps)
        local g = door(steps)
        t:eq(g and g.deps, nil, "nothing it can send you to: it's free")
        t:ok(joined(g.details):find("Not to be had now: Rig Test (from level 50", 1, true) ~= nil, "why not, in words: " .. joined(g.details))
        t:ok(joined(g.details):find("No spot known for who gives: Poster Test (Poster, Orgrimmar).", 1, true) ~= nil, "and the one without a spot")
    end, nil, { [RIG] = true })
    -- A longer lead-in, its first part in your log: the entrance comes after it, though its next part can't be had yet.
    local long = newRun({}, { count = 1, unlocks = { { id = RING, name = "Ring Test", steps = { { id = LEAD, inLog = true }, { id = RIG } } } }, leadIns = { { id = RIG } } })
    scene(long, function(_, steps)
        local g = door(steps)
        t:ok(g and g.deps and g.deps[1] == LEAD .. ":done" and g.softDeps[LEAD .. ":done"], "after the hand-in that opens the next part")
    end, { [LEAD] = true }, { [RIG] = true })
end)

ns:Register("test", "dungeon first: a source of steps that fails holds the entrance, three times at most", function(t)
    local N, RR, DF = ns.nav, ns.routeReady, ns.dungeonFirst
    with(N, "Includes", function() return true end, function()
        scene(newRun({}, { inside = { RIG }, count = 1 }), function(_, steps)
            local on = route(steps())
            t:eq(type(on[DOOR]), "number", "all there: on the route")
            N.AddFound("flowtest", false, "a made-up error", {})
            t:eq(RR.Failed(), "flowtest", "the failure is known")
            for i = 1, DF.TRIES do
                on = route(steps())
                t:ok(type(on[DOOR]) == "string" and type(on["900150:1"]) == "number", "look " .. i .. ": it waits, the rest of the route doesn't")
            end
            on = route(steps())
            t:eq(type(on[DOOR]), "number", "then it goes on")
            local said = false
            for _, g in ipairs(real.Goals(N)) do if g.key == DOOR then said = joined(g.details):find(DF.MISSING, 1, true) ~= nil end end
            t:ok(said, "and says that a quest may be missing")
            N.AddFound("flowtest", true, {}, {})
            t:eq(RR.Failed(), nil, "it answers again")
            on = route(steps())
            t:ok(type(on[DOOR]) == "number" and DF.tries == nil, "and it's as before")
        end)
    end)
end)

ns:Register("test", "dungeon first: another step that takes its quest stands for it, and is waited for", function(t)
    local door = { key = DOOR, deps = { "pickup:" .. RIG, "x" } }
    local out = ns.takeStep.Once({ { key = "pickup:" .. RIG }, { key = "recipequest:1", takesQuest = RIG }, door })
    t:ok(#out == 2 and door.deps[1] == "recipequest:1" and door.deps[2] == "x", "the entrance waits for the step that's left")
end)

ns:Register("test", "dungeon first: no plan, and the nearest step isn't one that waits for another", function(t)
    local N = ns.nav
    local door, rig = { key = DOOR, deps = { "pickup:1", "gone" } }, { key = "pickup:1" }
    local rows = N.Ready({ { goal = door }, { goal = rig } }, { door, rig })
    t:ok(#rows == 1 and rows[1].goal == rig, "the quest, though the entrance is nearer")
    t:eq(#N.Ready({ { goal = door } }, { door }), 1, "what it waited for is done: the entrance")
    t:eq(#N.Ready({ { goal = door } }, { door, rig }), 1, "nothing but waiting steps: still a way to go")
end)

ns:Register("test", "dungeon first: an entrance that led with quests still to get is noted as a problem", function(t)
    local DF, got = ns.dungeonFirst, {}
    scene(newRun({ RIG }), function(run)
        with(ns.problems, "Note", function(kind, where, text) got[#got + 1] = kind .. " " .. where .. " " .. text end, function()
            t:ok(DF.Led({ key = DOOR, provider = "dungeon", text = "Enter Test Cave" }), "seen")
            t:ok(got[1] and got[1]:find("Enter Test Cave led the route with quests still to get: Rig Test", 1, true) ~= nil, tostring(got[1]))
            t:ok(not DF.Led({ key = "900150:1", provider = "quests" }), "another step: nothing")
            run.pickups = {}
            t:ok(not DF.Led({ key = DOOR, provider = "dungeon" }) and #got == 1, "nothing to get: nothing")
        end)
    end)
end)

-- A load of its own: `since` seconds after it. set: what's been read by then; total: what the game says is in the log (none: as many as Flow has).
local function load(since, set, fn)
    local RR, Q, D, N = ns.routeReady, ns.quests, ns.dungeons, ns.nav
    withAll({
        { RR, "world", GetTime() - since }, { RR, "readAt", nil }, { RR, "over", nil }, { RR, "missing", nil }, { RR, "sawLog", nil },
        { RR, "runsOver", nil }, { RR, "toldRuns", nil }, { RR, "notes", {} }, { RR, "answers", {} },
        { RR, "Total", function()
            local n = 0
            for _ in pairs(set.log or {}) do n = n + 1 end
            return set.total or n
        end },
        { Q, "Source", function() return set.data and {} or nil end }, { ns.firstWay, "QuestieInstalled", function() return true end },
        { Q, "LogIds", function() return set.log or {} end }, { Q, "CompletedIds", function() return set.done or {} end },
        { D, "PreparedKeys", function() return set.runs or {} end }, { D, "RunsFrom", function() return set.from end }, { D, "dirty", D.dirty },
        { N, "gatherBegan", nil }, { N, "pickupsFrom", math.huge }, { N, "RequestCollect", function() set.asked = (set.asked or 0) + 1 end },
    }, function() fn(RR) end)
end

ns:Register("test", "route ready: what's still to be read after a login", function(t)
    local M = ns.routeReady.Missing
    local function miss(o)
        local s = { since = 1, data = true, total = 12, held = 12, sawLog = true, done = true, level = 40 }
        for k, v in pairs(o) do if v == "none" then s[k] = nil else s[k] = v end end
        return M(s)
    end
    t:eq(miss({}), nil, "all of it is in")
    t:eq(miss({ data = false }), "quests", "the quest data")
    t:eq(miss({ held = 5 }), "log", "12 quests in your log, and Flow has 5")
    t:eq(miss({ total = 0, held = 0, sawLog = false }), "log", "none yet, and the game hasn't told of your log")
    t:eq(miss({ total = 0, held = 0 }), nil, "it has, and it's empty")
    t:eq(miss({ done = false }), "done", "no quest done at level 40")
    t:eq(miss({ done = false, level = 3 }), nil, "at level 3 that may be so")
    t:eq(miss({ since = 11, held = 5, done = false }), nil, "never longer than that")
    t:eq(miss({ total = "none", held = 3 }), nil, "a game that doesn't count them")
end)

ns:Register("test", "route ready: no route from half the steps, and a run's steps only once its quests are worked out", function(t)
    local set = { runs = { "flowtest:" } }
    load(2, set, function(RR)
        t:eq(RR.Half(), "quests", "the quest data is late")
        set.data = true
        t:eq(RR.Half(), "log", "your log is late")
        t:ok(not RR.RunsRead(), "the run has no step yet")
        t:eq(RR.EmptyText(), RR.GETTING, "the tracker says it's getting the route ready, not that there's nothing")
        t:ok(RR.TooEarly() and ns.nav.GatherNow() == "later", "nothing is gathered from half of it")
        RR.sawLog, set.log, set.done, set.total = true, { [900150] = true }, { [900151] = true }, 20
        t:eq(RR.Half(), "log", "the game says 20 quests, and Flow has one: late still")
        set.total = nil
        t:eq(RR.Half(), "steps", "read: the steps gathered before that don't count")
        t:ok(set.asked == 1 and ns.dungeons.dirty == true, "so they're gathered, and the runs worked out, again")
        set.from = GetTime() - 60
        t:ok(not RR.RunsRead(), "worked out before it was all in: not yet")
        t:ok(not RR.TooEarly(), "but now they can be")
        set.from = GetTime() + 1
        ns.nav.gatherBegan = GetTime() + 1
        t:eq(RR.Half(), nil, "gathered since: a route")
        t:ok(RR.RunsRead(), "and the run is ready")
        set.data, set.from = nil, nil
        t:ok(RR.Half() == nil and RR.RunsRead(), "over for this load")
    end)
    load(11, { runs = { "flowtest:" } }, function(RR)
        t:ok(not RR.TooEarly(), "gathered all the same after " .. RR.MOST .. " seconds")
        t:eq(RR.Half(), nil, "after " .. RR.MOST .. " seconds a route is made of what there is")
        t:ok(not RR.RunsRead(), "but never the run's entrance")
    end)
    with(ns.routeReady, "RunsRead", function() return false end, function()
        scene(newRun({ RIG }), function(_, steps)
            for _, g in ipairs(steps()) do t:ok(g.provider ~= "dungeon", "not read: " .. g.key) end
        end)
    end)
    t:ok(ns.routeReady.Half() == nil and ns.routeReady.RunsRead(), "no load: nothing waits")
end)

ns:Register("test", "route ready: the step you were on at logout is a run's: the arrow waits for the run", function(t)
    local W = ns.firstWay
    t:eq(W.Why({ since = 12, gathered = 8, owed = true, run = true }), "run", "its quests aren't worked out yet")
    t:eq(W.Why({ since = W.RUN + 1, gathered = 8, owed = true, run = true }), nil, "not for ever")
    t:eq(W.Why({ since = 12, gathered = 8, owed = true }), nil, "another step: as before")
    t:eq(W.Why({ since = 2, starting = "log" }), "log", "what isn't read is said")
    for _, key in pairs({ "log", "done", "steps", "run" }) do t:ok(type(W.WORDS[key]) == "string", key .. ": in words") end
    for key, pending in pairs({ [DOOR] = true, ["pickup:900101"] = true, ["900150:1"] = false }) do
        with(ns.loginPromise, "login", { rec = { key = key } }, function()
        with(ns.routeReady, "RunsRead", function() return false end, function() t:eq(W.OwedRun(), pending, key) end) end)
    end
end)

ns:Register("test", "route ready: the first 30 seconds are on record", function(t)
    load(3, { runs = { "flowtest:" }, data = true }, function(RR)
        RR.Look()
        RR.Answer("questie", true, { {}, {} })
        RR.NoteFirst({ key = DOOR, text = "Enter Test Cave" }, 1)
        local text = joined(RR.Lines())
        t:ok(text:find("questie: 2 steps", 1, true) ~= nil, "each source's answer")
        t:ok(text:find("FIRST STEP: Enter Test Cave (of 1), without your quest log, not your dungeon run's quests yet", 1, true) ~= nil, "what led, and what was read by then: " .. text)
    end)
    load(40, { data = true }, function(RR)
        RR.NoteFirst({ key = "x", text = "Later" }, 1)
        t:ok(not joined(RR.Lines()):find("Later", 1, true), "later ones are under route changes")
    end)
end)

ns:Register("test", "dungeon counts: where a quest's giver is, a person or a thing", function(t)
    local At = ns.dungeonFirst.GiverAt
    local areas = { [CAVE] = true }
    local inside, out = { key = "object1", spawns = { [CAVE] = { { 1, 1 } } } }, { key = "npc2", spawns = { [CITY] = { { 1, 1 } } } }
    t:eq(At({ inside }, areas), "in", "a machine in the dungeon")
    t:eq(At({ out }, areas), "out", "someone in a town")
    t:eq(At({ inside, out }, areas), "out", "one of each: you can take it outside")
    t:eq(At({ { key = "npc3" } }, areas), "nowhere", "a name without a spot")
    t:eq(At({ { key = "npc3" } }, areas, function(k) return k == "npc3" end), "in", "who takes the dungeon's other quests stands in it")
    t:eq(At({ { key = "npc3", zoneID = CAVE } }, areas), "in", "only its zone known")
    t:eq(At({}, areas), nil, "nobody")
end)

ns:Register("test", "dungeon counts: one quest under three numbers counts once; parts of a chain don't", function(t)
    local T = ns.dungeonFirst.Twins
    local data = { [1] = { exclusiveTo = { 2, 3 } }, [2] = { exclusiveTo = { 1, 3 } }, [3] = { exclusiveTo = { 1, 2 } }, [4] = {}, [5] = { preQuestSingle = { 4 } }, [6] = {}, [7] = {} }
    local function e(id, name, state) return { id = id, name = name, state = state or "pickup" } end
    local function ids(list) local out = {} for i, x in ipairs(list) do out[i] = x.id end return table.concat(out, " ") end
    local function twins(list, can) return T(list, function(id) return data[id] end, function() return "npc1" end, function(id) return not can or can == id end) end
    local kept, groups = twins({ e(1, "Machine"), e(2, "Machine"), e(4, "Path"), e(3, "Machine"), e(5, "Path") })
    t:eq(ids(kept), "1 4 5", "the three are one, both parts of the chain stay")
    t:ok(#groups == 1 and groups[1].told and #groups[1].ids == 3, "and the quest data says so")
    t:eq(ids((twins({ e(1, "Machine"), e(2, "Machine", "ready") }))), "2", "the one you're on")
    t:eq(ids((twins({ e(1, "Machine", "notforyou"), e(2, "Machine") }))), "2", "the one for you")
    t:eq(ids((twins({ e(1, "Machine"), e(2, "Machine"), e(3, "Machine") }, 2))), "2", "the one you can take now")
    local _, loose = twins({ e(6, "Alike"), e(7, "Alike") })
    t:ok(#loose == 1 and not loose[1].told, "not said by the quest data: judged by title and giver")
    t:eq(ids((T({ e(6, "Alike"), e(7, "Alike") }, function(id) return data[id] end, function() return nil end, function() end))), "6 7", "no giver known: no guess")
    with(ns.dungeons, "twins", { flowtest = loose }, function()
        t:ok(joined(ns.dungeonFirst.Lines()):find("judged by its title and who gives it", 1, true) ~= nil, "and the diagnostics say that")
    end)
end)

ns:Register("test", "dungeon counts: a giver nobody knows is a line of its own, and every place says the same numbers", function(t)
    local D, DW = ns.dungeons, ns.dungeonWindow
    local ctx = { done = {}, log = {}, level = 43, eligible = function() return true end, get = function() end, unknown = function(q) return q.Id == 2 end }
    t:eq(D.State({ Id = 2, level = 30 }, ctx), "unknown", "nobody gives it, as far as Flow knows")
    t:eq(D.State({ Id = 1, level = 30 }, ctx), "pickup", "someone does")
    local function e(id, state) return { id = id, name = "Q" .. id, level = 30, dungeon = "flowtest", dungeonName = "Test Cave", state = state } end
    local run = D.CutRuns({ e(1, "pickup"), e(2, "unknown"), e(3, "inside"), e(4, "done"), e(5, "ready") }, 43, 38)[1]
    local c, whole = D.Counts(run), DW.WholeCounts(run.list, {}, 43)
    t:ok(c.missing == 1 and c.unknown == 1 and c.inside == 1 and c.total == 5, "one to fetch, one nobody knows")
    t:ok(whole.forYou == c.total and whole.get == c.missing + c.inside and whole.unknown == 1 and whole.done == c.done, "Flow Dungeon Map's numbers are the run's")
    local text = joined(D.CountLines(run, { info = function() return { name = "The Mad King" } end }))
    t:ok(text:find("- 1 more: Flow doesn't know who gives it (The Mad King)", 1, true) ~= nil, text)
    t:ok(text:find("You're missing 1 quest (to pick up outside)", 1, true) ~= nil, "and not in those to pick up outside")
    t:ok(D.HaveLine(run):find("1 more: Flow doesn't know who gives it", 1, true) ~= nil, "/flow dungeons: " .. D.HaveLine(run))
    t:ok(DW.RunText({ run }):find("1 to pick up, 1 starts inside, 1 with a giver Flow doesn't know", 1, true) ~= nil, DW.RunText({ run }))
    t:ok(D.WorkInside({ unknown = { 2 } }, function() end), "it may be in there: still a reason to go")
end)

ns:Register("test", "click: a dungeon's row in the menu names what to fetch, all of it while Ctrl is held", function(t)
    local D, Menu = ns.dungeons, ns.menu
    scene(newRun({ RIG, RING, POSTER }), function(run)
        QUESTS[LEAD] = { Id = LEAD, name = "Lead Test", level = 34, Starts = { NPC = { NOGG } } }
        run.leadIns = { { id = LEAD } }
        local row = D._runRow(run)
        t:ok(joined(row.tipLines):find("- Before you go: Rig Test (Nogg, Orgrimmar); Ring Test (Nogg, Orgrimmar); and 1 more (Ctrl: all)", 1, true) ~= nil, joined(row.tipLines))
        local host, said = CreateFrame("Frame", nil, UIParent), nil
        with(ns, "TipLines", function(_, lines) said = joined(lines) end, function()
            t:runs("the row's tooltip", Menu.ShowTip, host, row)
            t:ok(said and not said:find("Lead Test", 1, true), "short")
            with(ns.hands, "stand", { ctrl = true }, function() t:runs("and with Ctrl held", Menu.ShowTip, host, row) end)
            t:ok(said and said:find("Lead Test (Nogg, Orgrimmar)", 1, true) ~= nil, "all of them: " .. tostring(said))
        end)
        host:Hide()
        QUESTS[LEAD] = nil
    end)
end)
