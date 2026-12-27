-- Self-tests for the camp you leave from: its finished hand-ins go before the trip (Modules/Nav/Beside.lua B.Camp, 26.52.66).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case (27 Dec): "it's telling me to fly from Tarren Mill to Hammerfall, but I have quests to turn in here". On a line:
-- the camp and its flight master at 900, four finished quests' givers beside them, the kill the flight is for at 5000 (with
-- a flight master), and the city where the trip ends at -3000 (with another, and a merchant). You start at 0.

local _, ns = ...

local CAMP, FAR, CITY = 900, 5000, -3000
local function goal(key, x, more, y)
    local g = { key = key, text = key, points = { { cont = 0, wx = x, wy = y or 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function hand(key, x, y) return goal(key, x, { finished = true, weight = 0.8, kind = "turnin" }, y) end
local function keys(plan)
    local out = {}
    for i, e in ipairs(plan or {}) do out[i] = e.goal.key end
    return table.concat(out, ",")
end
local function at(x, y) return { cont = 0, wx = x, wy = y or 0 } end

-- The flights between the three, in yards you'd run in that time. -> OPT.air's answer
local PLACES = { { name = "Camp", cont = 0, wx = CAMP, wy = 0 }, { name = "Faraway", cont = 0, wx = FAR, wy = 0 }, { name = "City", cont = 0, wx = CITY, wy = 0 } }
local RIDE = { ["Camp>Faraway"] = 1000, ["Camp>City"] = 900, ["Faraway>City"] = 1700 }
local function air(a, b)
    local dist = ns.api.Dist
    local best, from, to
    for _, x in ipairs(PLACES) do
        for _, y in ipairs(PLACES) do
            local ride = RIDE[x.name .. ">" .. y.name] or RIDE[y.name .. ">" .. x.name]
            if ride then
                local d = dist(a.wx, a.wy, x.wx, x.wy) + ride + dist(y.wx, y.wy, b.wx, b.wy)
                if not best or d < best then best, from, to = d, x, y end
            end
        end
    end
    return best, from.name, to.name, from
end
-- What the planner and the rule keep between plans, put back after.
local function quietly(fn)
    local P, B, RS = ns.planner, ns.beside, ns.routeSettle
    local steady, hold, beside, active, owed, under, loaded, camp, frozen = P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt, B.camp, RS.frozen
    B.active, B.owed, B.under, B.loadedAt, RS.frozen = nil, nil, nil, nil, nil
    local ok, err = pcall(ns.tests.With, ns, "Log", function() end, fn)
    P.steady, P.travelHold, P.beside, B.active, B.owed, B.under, B.loadedAt, B.camp, RS.frozen = steady, hold, beside, active, owed, under, loaded, camp, frozen
    if not ok then error(err, 0) end
end
local function plan(me, goals, by, first, more)
    local opts = { areaFirst = false, first = first, air = air, beside = by ~= false and ns.beside.Opts(by, nil) or nil }
    for k, v in pairs(more or {}) do opts[k] = v end
    return ns.planner:Plan(me, goals, opts)
end
local function trip()
    return { goal("kill", FAR + 60), hand("handA", CAMP + 60), hand("handB", CAMP + 60, 5), hand("handC", CAMP, 70), hand("handD", CAMP - 60),
             goal("city", CITY + 40) }
end
-- The same with the flight up as a step.
local function flying()
    local list = trip()
    list[1].deps = { "fly" }
    local fly = goal("fly", CAMP, { kind = "flight", before = "kill", flightFor = "kill", npcs = { "The flight master" } })
    fly.points[1].lands, fly.points[1].flown = at(FAR), 1000
    list[#list + 1] = fly
    return list
end
local function campFirst(got, last) return got:find("^hand%u,hand%u,hand%u,hand%u," .. last) ~= nil end

ns:Register("test", "leave camp: the hand-ins beside the flight master go before the trip, from the first order on", function(t)
    local B, NF = ns.beside, ns.nearFirst
    quietly(function()
        for _, near in ipairs({ true, false }) do
            ns.tests.With(NF, "Applies", function() return near end, function()
                local how = near and " (near first on)" or " (near first off)"
                t:eq(keys(plan(at(0), trip(), false, "kill")):sub(1, 5), "kill,", "without the rule: the trip as it only just became first" .. how)
                local got = keys(plan(at(0), trip(), "settling", "kill"))
                t:ok(campFirst(got, "kill,city$"), "900 yd before the camp: its four hand-ins, then the trip" .. how .. ": " .. got)
            end)
        end
        local info = ns.planner.beside
        t:ok(info and info.camp and info.key == "kill" and info.place == "Camp" and info.set.handA and info.set.handD, "the record: where you leave from, and what goes first")
        t:ok((B.Words(info) or ""):find("and 3 more before kill: where you leave from, Camp", 1, true) ~= nil, "in words: " .. tostring(B.Words(info)))
        t:ok((B.CampLines(B.camp)[1] or ""):find("leaving for kill from Camp, 900 yd from you: .*hand%u, %d+ yd: first") ~= nil, "the diagnostics: " .. tostring(B.CampLines(B.camp)[1]))
        -- An unfinished quest's step, or a hand-in a long way from the flight master: not for this.
        local got = keys(plan(at(0), { goal("kill", FAR), goal("kill2", CAMP + 60), goal("city", CITY) }, "settling", "kill"))
        t:eq(got:sub(1, 5), "kill,", "a kill beside the flight master isn't a quick errand: " .. got)
        got = keys(plan(at(0), { goal("kill", FAR), hand("handA", CAMP, 650), goal("city", CITY) }, "settling", "kill"))
        t:eq(got:sub(1, 5), "kill,", "650 yd from the flight master is no short walk: " .. got)
        t:ok((B.CampLines(B.camp)[1] or ""):find("too far from it", 1, true) ~= nil, "and the diagnostics say so")
        -- A quest to pick up there that the plan has for later.
        got = keys(plan(at(0), { goal("kill", FAR), goal("pickup:1", CAMP + 60), goal("city", CITY) }, "settling", "kill"))
        t:ok(got:find("^pickup:1,kill,") ~= nil, "a quest it means to pick up there: as you leave, not on a way back: " .. got)
    end)
end)

ns:Register("test", "leave camp: standing in the camp, the flight you've arrived at waits for the hand-ins", function(t)
    local B, RS = ns.beside, ns.routeSettle
    quietly(function()
        t:eq(keys(plan(at(CAMP, 200), flying(), false, "fly")):sub(1, 4), "fly,", "without the rule: the flight, with four quests to hand in around you")
        local got = keys(plan(at(CAMP, 200), flying(), "arrived", "fly"))
        t:ok(campFirst(got, "fly,kill,city$"), "arrived: the hand-ins, the flight and what it's for: " .. got)
        RS.frozen = { key = "fly", why = RS.AT_IT }
        got = keys(plan(at(CAMP, 5), flying(), "frozen", "fly"))
        t:ok(campFirst(got, "fly,kill"), "standing by the flight master: the same: " .. got)
        -- Under way to it: the same; a quest to pick up there isn't let in then.
        B.under = { key = "fly" }
        local goals = flying()
        goals[#goals + 1] = goal("pickup:1", CAMP + 30)
        got = keys(plan(at(CAMP, 200), goals, "flight step", "fly"))
        t:ok(campFirst(got, "fly,kill"), "a trip under way: the hand-ins only: " .. got)
        t:ok(ns.planner.beside and ns.planner.beside.going, "and it's still under way")
        B.under = nil
        -- What stays first.
        RS.frozen = { key = "fly", why = "the flight map is open" }
        t:eq(keys(plan(at(CAMP, 5), flying(), "frozen", "fly")):sub(1, 4), "fly,", "the flight map open: nothing changes")
        t:ok((B.CampLines(B.camp)[1] or ""):find("the trip stays first: frozen", 1, true) ~= nil, "and the diagnostics say why")
        RS.frozen = { key = "fly", why = "you're talking to The flight master" }
        t:eq(keys(plan(at(CAMP, 5), flying(), "frozen", "fly")):sub(1, 4), "fly,", "talking to them: nothing changes")
        RS.frozen = nil
        for _, by in ipairs({ "you picked it", "urgent" }) do
            t:eq(keys(plan(at(CAMP, 5), flying(), by, "fly")):sub(1, 4), "fly,", by .. ": it stays first")
        end
    end)
end)

ns:Register("test", "leave camp: a trip on foot, a step you pass again, and one far behind", function(t)
    local B = ns.beside
    quietly(function()
        local function foot(goals, by) return keys(plan(at(0), goals, by, "far", { air = false })) end
        B.under = { key = "far" }
        t:eq(foot({ goal("far", 2000), hand("hand", -120) }, "settling"), "hand,far", "on your way on foot, the camp still around you: hand it in")
        t:eq(foot({ goal("far", 2000), hand("hand", -400) }, "settling"), "far,hand", "400 yd behind you: not turned round")
        t:eq(foot({ goal("far", 2000), goal("step", -120) }, "settling"), "far,step", "a step that isn't a finished quest: not turned round either")
        t:eq(foot({ goal("far", 2000), hand("hand", -120) }, "arrived"), "far,hand", "arrived at the step itself: it stays first")
        t:eq(foot({ goal("far", 2000), hand("hand", 60), goal("back", -900) }, "settling"), "far,hand,back", "the plan passes it again: left where it is")
        t:ok((B.CampLines(B.camp)[1] or ""):find("passes it again", 1, true) ~= nil, "and the diagnostics say so")
        -- What it waits for comes first, or it waits too.
        local later = hand("hand", 60)
        later.deps = { "far" }
        t:eq(foot({ goal("far", 2000), later }, "settling"), "far,hand", "it waits for the far step: after it")
        -- A second long way: the camp the plan leaves after its first step.
        B.under = nil
        -- (The second is outside your zones, so the order had put it after them.)
        local function second(by)
            return keys(plan(at(CAMP + 700), { hand("handA", CAMP), goal("kill", FAR), hand("handB", CAMP - 40) }, by, "handA",
                { here = { handA = true, kill = true }, away = { handB = true } }))
        end
        t:eq(second(false), "handA,kill,handB", "without the rule: back to the camp for the second one")
        t:eq(second("settling"), "handA,handB,kill", "both hand-ins of the camp before the flight out of it")
    end)
end)

ns:Register("test", "leave camp: nearly full bags are sold where you leave from", function(t)
    quietly(function()
        local function sells(bags, y)
            local m = goal("merchant", CITY + 60, { emptiesBags = bags, weight = 0.8 })
            table.insert(m.points, at(CAMP - 30, y or 40))
            return keys(plan(at(0), { goal("kill", FAR), goal("city", CITY + 40), m }, "settling", "kill"))
        end
        t:eq(sells(true), "merchant,kill,city", "a merchant in the camp: there, not at the trip's end")
        t:eq(sells(nil), "kill,city,merchant", "room in your bags: where the plan had it")
        t:eq(sells(true, 500), "kill,city,merchant", "no merchant in the camp: where the plan had it")
    end)
end)

ns:Register("test", "leave camp: the flight is the promised next step, and first again after the hand-ins", function(t)
    local B, RW, FS, P = ns.beside, ns.routeWatch, ns.flightStep, ns.planner
    quietly(function()
        -- Walk to each and hand it in, planning again every 40 yards: the camp's steps lead until they're done, the first
        -- of them never changes while you walk to it, and the flight follows them all.
        local goals, me, first, flips = flying(), at(CAMP, 200), nil, 0
        local by, order = "arrived", {}
        for _ = 1, 40 do
            local present = {}
            for _, g in ipairs(goals) do present[g.key] = true end
            local prev = B.KeepKey(first or "fly", present, 1000)
            local ask = by and (first or "fly") or FS.First(goals, nil, nil, prev)
            local got = plan(me, goals, by or "flight step", ask)
            B.After(P.beside, got, 1000, present)
            local key = got[1].goal.key
            if first and present[first] and key ~= first then flips = flips + 1 end
            if not first then t:ok(RW.PutOff(P.beside, "fly", key) and RW.PutOff(P.beside, "kill", key), "put off, not a broken promise: " .. key) end
            if key == "fly" then first = key break end
            t:eq((FS.Target(got) or { goal = {} }).goal.key, "kill", "the flight step stays on the route: it's for the kill")
            first, by = key, "arrived"
            local pt = got[1].point
            local d = ns.api.Dist(me.wx, me.wy, pt.wx, pt.wy)
            if d <= 40 then
                me = at(pt.wx, pt.wy)
                for i, g in ipairs(goals) do if g.key == key then table.remove(goals, i) break end end
                order[#order + 1], by = key, nil
            else
                me = at(me.wx + (pt.wx - me.wx) * 40 / d, me.wy + (pt.wy - me.wy) * 40 / d)
            end
        end
        t:eq(#order, 4, "all four handed in")
        t:eq(first, "fly", "then the flight is first again")
        t:eq(flips, 0, "and nothing changed on the way")
        t:eq(B.owed, nil, "nothing owed any more")
        -- Its flight step went meanwhile: the step it was for is owed the place. Not begun, it's kept as any other step.
        B.owed = { key = "fly", leads = "kill", going = false, set = { handA = true }, at = 1000 }
        local key, costly = B.KeepKey("other", { kill = true, other = true }, 1010)
        t:ok(key == "kill" and costly == nil, "the kill, by the usual margin")
        t:ok(not B.Opts(nil, nil).going("fly", 900), "put off before you set out: not under way")
        t:eq(B.TripFor("other"), nil, "another step leads: the trip has no say in its flight")
        local kept = B.OwedNow(1010)
        t:ok(kept and kept.leads == "kill" and kept.going == false, "a logout keeps all of it")
    end)
    t:eq(B.CardLine("handA", { set = { handA = true }, text = "Fly from A to B", camp = true }),
        "Before \"Fly from A to B\": it's where you leave from, and leaving it means coming back.", "the step's card says why")
    t:eq(B.CardLine("other", { set = { handA = true }, text = "x" }, nil), nil, "only on those steps")
end)

ns:Register("test", "leave camp: the walk to a flight master goes by the pass, as the walk to the camp does", function(t)
    local T, G, N = ns.transit, ns.gates, ns.nav
    local with = ns.tests.With
    local function none() return {}, {} end
    -- You're on map 1, the camp on map 2, and the walk between them is 1,500 yd by the pass where the straight line is 800.
    local me, far = { cont = 0, wx = 0, wy = 0, map = 1 }, { cont = 0, wx = 9000, wy = 0, map = 3 }
    local masters = { { name = "test:Camp", cont = 0, wx = 800, wy = 0 }, { name = "test:Faraway", cont = 0, wx = 9000, wy = 0 } }
    local yards, place
    with(T, "Masters", function() return { unpack(masters) } end, function() with(T, "Spells", none, function() with(T, "Shuttles", none, function()
        with(N, "FlightSeconds", function() return 100 end, function() with(N, "TravelSpeed", function() return 10 end, function()
            with(G, "MapOf", function(s) return s.wx > 5000 and 3 or 2 end, function()
                with(G, "PlanWalk", function() return function(a, b) return (a.map == 1 or b.map == 1) and 1500 or nil end end, function()
                    local _
                    yards, _, _, place = T.PlanCost()(me, far)
                end)
            end)
        end) end)
    end) end) end)
    t:near(yards, 2500, 1, "1,500 yd by the pass and the flight, not 800 and the flight")
    t:eq(place and place.name, "test:Camp", "and it says where you leave from")
end)
