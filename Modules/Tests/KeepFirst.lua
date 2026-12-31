-- Self-tests for 26.53.97: once the keep-first rule has answered, no later part of the plan puts another step first
-- unweighed (Nav/Planner.lua), every change of first step says what the rule answered (RouteWatch.lua), and a flight out
-- and straight back is no way (Transit.lua).

local _, ns = ...
local with = ns.tests.With

local ME = { cont = 0, wx = 0, wy = 0 }
local function goal(key, x, y, more)
    local g = { key = key, text = key, points = { { cont = 0, wx = x, wy = y or 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function keys(plan)
    local out = {}
    for i, e in ipairs(plan or {}) do out[i] = e.goal.key end
    return table.concat(out, ",")
end
-- What the planner keeps between plans, put back after.
local SAID = { "steady", "travelHold", "keepWhy", "led", "firstRefused", "firstAt", "beside", "room" }
local function quietly(fn)
    local P, was = ns.planner, {}
    for _, k in ipairs(SAID) do was[k] = P[k] end
    local ok, err = pcall(fn)
    for _, k in ipairs(SAID) do P[k] = was[k] end
    if not ok then error(err, 0) end
end
local function plan(goals, opts)
    if opts.areaFirst == nil then opts.areaFirst = true end
    local got = keys(ns.planner:Plan(ME, goals, opts))
    return got, ns.planner.KeepWords(opts.keep or opts.keepElse, ns.planner.keepWhy, ns.planner.steady, ns.planner.led)
end
-- 30 Dec, 23:15: Nezzliok 584 yards off, a quest to pick up that has just come within the area's 600, the rest far away.
local function camp(more) return { goal("nezzliok", 584, 0, more), goal("pickup:193", 0, 599), goal("far", -12000, 600) } end

ns:Register("test", "keep first: with \"finish this area first\" on, a quest to pick up coming near doesn't take the place of the step you're walking to (30 Dec, 23:15)", function(t)
    quietly(function()
        t:eq(plan(camp(), { areaFirst = false }), "nezzliok,pickup:193,far", "the shortest trip begins with Nezzliok")
        t:eq(plan(camp(), {}), "pickup:193,nezzliok,far", "nothing led before: the area's quest first, what the setting is for")
        local got, said = plan(camp(), { keep = "nezzliok" })
        t:eq(got, "nezzliok,pickup:193,far", "he led: he stays first")
        t:eq(ns.planner.led, nil, "no later part of the plan put another first")
        t:eq(ns.planner.firstAt, nil, "a kept step isn't recorded as one asked for")
        t:ok(said:find("first by itself", 1, true) ~= nil, "and what the rule answered is there: " .. said)
    end)
end)

ns:Register("test", "keep first: a new first step the rule let through isn't replaced by the area's either", function(t)
    quietly(function()
        local got, said = plan(camp(), { keep = "far" })
        t:eq(got:match("^[^,]+"), "nezzliok", "the far step is clearly beaten by Nezzliok: he leads, not the area's quest (" .. got .. ")")
        t:ok(said:find("nezzliok", 1, true) ~= nil, "in words: " .. said)
        -- A flight let go because another order is clearly quicker: the same.
        local tb = goal("tb", -12000, 600)
        local fly = goal("fly:A>B", 0, 650, { kind = "flight", flightFor = "tb", before = "tb" })
        local goals = { goal("nezzliok", 584, 0), goal("pickup:193", 0, 599), tb, fly }
        ns.nav.ApplyBefore(goals)
        got = plan(goals, { first = "fly:A>B", release = true })
        t:ok(ns.planner.travelHold and ns.planner.travelHold.released, "the flight is let go")
        t:eq(got:match("^[^,]+"), "nezzliok", "and the step that won leads (" .. got .. ")")
        t:eq(ns.planner.led, nil, "no later part of the plan changed it")
    end)
end)

ns:Register("test", "keep first: a step asked first that can't go first leaves the one you're walking to weighed as ever", function(t)
    quietly(function()
        -- "a" is asked for and isn't among the steps that can be planned.
        local function goals() return { goal("behind", -100), goal("ahead", 120) } end
        t:eq(plan(goals(), { areaFirst = false, keep = "ahead" }):match("^[^,]+"), "ahead", "nothing asked: the step ahead is kept")
        local got, said = plan(goals(), { areaFirst = false, first = "a", keepElse = "ahead" })
        t:ok(ns.planner.firstRefused and ns.planner.firstRefused.key == "a", "the one asked for can't go first")
        t:eq(got:match("^[^,]+"), "ahead", "the step ahead is kept all the same (" .. got .. ")")
        t:ok(not said:find("not asked", 1, true), "the rule was asked: " .. said)
        got, said = plan({ goal("behind", -100), goal("ahead", 120) }, { areaFirst = false, first = "behind", keepElse = "ahead" })
        t:eq(got, "behind,ahead", "one that can go first does")
        t:ok(said:find("asked first (behind)", 1, true) ~= nil, "and the record says so: " .. said)
    end)
end)

ns:Register("test", "keep first: with no plan for a moment, the step that led last is the one to keep", function(t)
    local N = ns.nav
    t:eq(N.StepToKeep({ { goal = { key = "a" } } }, { key = "b" }), "a", "the plan's first step")
    t:eq(N.StepToKeep(nil, { key = "b" }), "b", "no plan: the last one that led")
    t:eq(N.StepToKeep({}, { key = "b" }), "b", "an empty one: the same")
    t:eq(N.StepToKeep(nil, nil), nil, "nothing led yet")
    -- What the route's plan is asked for: "keep", or "keepElse" when another goes first.
    local first, asked
    with(ns, "partyHelp", nil, function() with(ns.loginPromise, "KeepNow", function() return nil end, function()
    with(ns.beside, "KeepKey", function(k) return k end, function() with(N, "Options", function() return { first = first } end, function()
    with(N, "PlanWith", function(_, _, opts) asked = opts end, function()
        for _, f in ipairs({ false, "other" }) do
            first = f or nil
            with(N, "keepBack", { key = "led" }, function() N.PlanRoute(ME) end)
            t:eq(f and asked.keepElse or asked.keep, "led", f and "another asked first: kept if that one can't go" or "nothing asked: the step to keep")
        end
        t:eq(asked.keep, nil, "never both")
    end) end) end) end) end)
end)

ns:Register("test", "keep first: an optional step isn't dropped while you walk to it, and is when you don't", function(t)
    quietly(function()
        local function goals() return { goal("extra", 0, 900, { optional = true }), goal("far", 5000) } end
        local going = true
        local opts = function() return { areaFirst = false, keep = "extra", keepCostly = "a test", beside = { going = function(k) return going and k == "extra" end } } end
        t:eq(plan(goals(), opts()), "extra,far", "on your way to it: it stays")
        going = false
        local got, said = plan(goals(), opts())
        t:eq(got, "far", "not on your way: it costs too much and leaves the route")
        t:eq(ns.planner.led and ns.planner.led.by, "drop", "and which part of the plan did it is kept")
        t:ok(said:find(ns.planner.PASSES.drop, 1, true) ~= nil, "in words: " .. said)
    end)
end)

ns:Register("test", "keep first: every change of first step says what the rule answered, and a later part of the plan is a theme of its own", function(t)
    local P, RW = ns.planner, ns.routeWatch
    for _, code in ipairs({ "first", "weighed", "asked", "gone", "cut", "after", "waits", "along", "unfit" }) do
        local said = P.KeepWords("a", { key = "a", code = code }, nil, nil)
        t:ok(type(said) == "string" and #said > 5, code .. ": " .. tostring(said))
    end
    t:ok(P.KeepWords("a", nil):find("not asked", 1, true) ~= nil, "no step to keep: said too")
    t:ok(P.KeepWords("a", { key = "b", code = "first" }):find("not asked", 1, true) ~= nil, "another step's answer isn't this one's")
    for by, words in pairs(P.PASSES) do
        t:ok(P.KeepWords("a", { key = "a", code = "first" }, nil, { by = by, from = "a", to = "b" }):find(words, 1, true) ~= nil, "a later part: " .. by)
    end
    t:eq(RW.Theme({ newKey = "pickup:193", newText = "Panther Mastery", led = "room" }), "pass", "the theme")
    t:ok(RW.THEMES.pass ~= nil, "it has its words")
    t:ok(RW.Theme({ newKey = "pickup:193", newText = "Panther Mastery" }) ~= "pass", "not without one")
    local line = RW.MoreLine({ kept = "it was first by itself, nothing to weigh" })
    t:ok(line and line:find("keep-first rule: it was first by itself", 1, true) ~= nil, "on the change's second line: " .. tostring(line))
end)

ns:Register("test", "travel: a flight from a place back to itself is no way at all (Grom'gol to Grom'gol)", function(t)
    local T = ns.transit
    t:eq(T.Twice({ { a = "you", b = "G" }, { a = "G", b = "B" }, { a = "B", b = "G" } }), "G", "out and back: Grom'gol twice")
    t:eq(T.Twice({ { a = "you", b = "G" }, { a = "G", b = "B" }, { a = "B", b = "step" } }), nil, "there and on: nowhere twice")
    -- The same flight master nearest to you and to the step; Booty Bay a flight away, and a long walk back from it.
    local function ways()
        return {
            { a = T.YOU, b = "Grom'gol", kind = "walk", sec = 60 }, { a = "Grom'gol", b = T.STEP, kind = "walk", sec = 70 },
            { a = T.YOU, b = "Booty Bay", kind = "walk", sec = 500 }, { a = "Booty Bay", b = T.STEP, kind = "walk", sec = 274 },
            { a = "Grom'gol", b = "Booty Bay", kind = "fly", sec = 100 }, { a = "Booty Bay", b = "Grom'gol", kind = "fly", sec = 97 },
        }
    end
    local total, path = T.ShortestNotOnFoot(ways())
    t:eq(total, 434, "the quickest that really goes somewhere: fly to Booty Bay and walk")
    t:ok(path and #path == 3 and path[2].b == "Booty Bay" and path[3].kind == "walk", "its three parts")
    t:eq(T.ShortestNotOnFoot(ways(), 300), nil, "the walk is quicker than even the way back to where you began: none")
    local two = {}
    for i, w in ipairs(ways()) do if i ~= 4 and i ~= 3 then two[#two + 1] = w end end
    t:eq(T.ShortestNotOnFoot(two), nil, "only out and back: no way")
end)
