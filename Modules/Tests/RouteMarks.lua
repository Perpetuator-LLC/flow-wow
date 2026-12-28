-- Self-tests: Flow's (o) over nameplates is always the route's own names (Nav/RouteMarks.lua, QuestMarks.lua).

local _, ns = ...
local with = ns.tests.With

local function stop(key, npcs, x) return { goal = { key = key, npcs = npcs }, point = { cont = 1, wx = x or 0, wy = 0 } } end
local AXE, HUNTER, DOCTOR = "Witherbark Axe Thrower", "Witherbark Headhunter", "Witherbark Witch Doctor"

-- fn with a route of these steps; the real marks come back with the arrow's next update.
local function route(fn)
    local N, QM = ns.nav, ns.questMarks
    local kept = {}
    for k, v in pairs(QM._stepDone) do kept[k] = v end
    wipe(QM._stepDone)   -- (your own quest log may have these very objectives done)
    with(ns.areas, "FoldOf", nil, function() with(N, "plan", nil, function()
        local ok, err = pcall(fn, function(plan)
            N.plan = plan
            return ns.routeMarks.Check(plan and plan[1] and { goal = plan[1].goal } or nil)
        end)
        QM.SetRouteTarget(nil)
        wipe(QM._stepDone)
        for k, v in pairs(kept) do QM._stepDone[k] = v end
        if not ok then error(err, 0) end
    end) end)
end

ns:Register("test", "route marks: a step done as another comes on takes its mob's (o) with it", function(t)
    local QM = ns.questMarks
    route(function(set)
        local first = stop("677:2", { HUNTER })
        t:ok(set({ first, stop("677:1", { AXE }, 20) }), "the route set")
        t:eq(QM.RouteRank(AXE), "here", "the Axe Throwers, beside the first step: marked")
        -- The report: the same first step, the same number of steps, another beside it.
        t:ok(set({ first, stop("677:3", { DOCTOR }, 20) }), "another plan with as many steps")
        t:eq(QM.RouteRank(AXE), nil, "the finished ones: no (o)")
        t:eq(QM.RouteRank(DOCTOR), "here", "the new ones: marked")
        local sets = QM.routeSets
        t:ok(not set({ first, stop("677:3", { DOCTOR }, 20) }), "the same names planned again")
        t:eq(QM.routeSets, sets, "nothing drawn again")
        set(nil)
        t:eq(QM.RouteRank(HUNTER), nil, "no route: none")
        -- Names someone else set are put right.
        local plan = { first }
        set(plan)
        QM.SetRouteTarget({ "Somebody Else" })
        t:ok(set(plan), "seen, though the plan is the same")
        t:eq(QM.RouteRank("Somebody Else"), nil, "and the route's own are back")
        ns.routeMarks.Clear()
        t:eq(QM.RouteRank(HUNTER), nil, "the arrow off: none")
    end)
end)

ns:Register("test", "route marks: a mob two steps want keeps its (o) until both are done", function(t)
    local QM = ns.questMarks
    route(function(set)
        local plan = { stop("677:1", { AXE }), stop("900:2", { AXE }, 900), stop("677:done", { "Zengu" }, 900) }
        set(plan)
        t:eq(#(select(1, ns.routeMarks.Names({ plan = plan, choice = { goal = plan[1].goal }, here = function(i) return i == 1 end }))[AXE:lower()].keys), 2, "kept with both steps")
        t:ok(QM.Needed({ "677:1", "900:2" }, {}), "both to do")
        t:ok(QM.Needed({ "677:1", "900:2" }, { ["677:1"] = true }), "one done: still wanted")
        t:ok(not QM.Needed({ "677:1", "900:2" }, { ["677:1"] = true, ["900:2"] = true }), "both done: not")
        t:ok(QM.Needed({ "677:done" }, { ["677:1"] = true }), "a hand-in: not an objective, wanted")
        t:ok(QM.Needed({ "help:677:1" }, { ["677:1"] = true }), "a party member's own count: still wanted")
        t:ok(QM.Needed(nil, {}), "steps not known: as before")
        -- The words of the diagnostics.
        QM._stepDone["677:1"] = true
        local text = table.concat(QM.RouteLines(), "\n")
        t:ok(text:find("677:1 (done), 900:2", 1, true) ~= nil, "which steps, and which are done: " .. text)
        t:ok(not text:find("all done", 1, true), "still wanted")
        QM._stepDone["900:2"] = true
        text = table.concat(QM.RouteLines(), "\n")
        t:ok(text:find("all done", 1, true) ~= nil, "both done: said")
        t:ok(QM.NoDotWhy("current", true, true):find("done", 1, true) ~= nil, "and at the nameplate")
        t:ok(QM.StepDone("677:1") and not QM.StepDone("677:3") and not QM.StepDone(nil), "one step's own")
    end)
end)

ns:Register("test", "route marks: a step far down the route still counts for its mob", function(t)
    local plan = { stop("1:1", { AXE }) }
    for i = 2, 8 do plan[i] = stop(i .. ":done", { "Person " .. i }, i * 1000) end
    plan[9] = stop("9:1", { AXE, HUNTER }, 9000)
    local names = ns.routeMarks.Names({ plan = plan, choice = { goal = plan[1].goal }, here = function(i) return i == 1 end })
    t:eq(table.concat(names[AXE:lower()].keys, ","), "1:1,9:1", "the ninth step wants it too")
    t:eq(names[HUNTER:lower()], nil, "its other mob isn't marked yet")
    t:ok(names["person 6"] ~= nil and names["person 7"] == nil, "the next five steps' people")
end)
