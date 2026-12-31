-- Self-tests: what a crossing to another continent waits for (Nav/Crossings.lua C.Holds, 26.52.39).
local _, ns = ...

local dist = ns.api.Dist
local function step(key, wx, wy, more)
    local g = { key = key, text = key, weight = 1, points = { { cont = 1, wx = wx, wy = wy } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
-- The player's morning in Thunder Bluff (24 Dec 2026): the flight master there and at Ratchet, the boat, and
-- four Mulgore steps 670 yd away, 27 levels or so under the ones across the sea.
local BLUFF, RATCHET = { wx = -1196, wy = 26 }, { wx = -898, wy = -3769 }
local ME = { cont = 1, wx = -1234, wy = 74 }
local function flights(a, b)
    local d = dist(a.wx, a.wy, b.wx, b.wy)
    for _, w in ipairs({ { BLUFF, RATCHET }, { RATCHET, BLUFF } }) do
        d = math.min(d, dist(a.wx, a.wy, w[1].wx, w[1].wy) + 1200 + dist(w[2].wx, w[2].wy, b.wx, b.wy))
    end
    return d
end
local function mulgore(waits)
    return {
        step("cross:0", -995, -3832, { toCont = 0, weight = ns.crossings.WEIGHT, waits = waits or 31, crossing = "ratchet-bootybay" }),
        step("fly:TB>Ratchet", BLUFF.wx, BLUFF.wy, { kind = "flight", before = "cross:0", flightFor = "cross:0" }),
        step("pickup:96259", -660, 424), step("pickup:96241", -581, 479),
        step("96260:1", -119, 406, { deps = { "pickup:96259", "pickup:96241" } }), step("96260:done", -553, 481, { deps = { "96260:1" } }),
    }
end
local function opts(o)
    local out = { me = ME, awayOf = function() return nil end, picked = function() return false end, way = flights, inn = { cont = 1, wx = -5400, wy = -2400 } }
    for k, v in pairs(o or {}) do out[k] = v end
    return out
end
local function order(goals, me)
    local ok, plan = pcall(ns.planner.Plan, ns.planner, me or { cont = 1, wx = ME.wx, wy = ME.wy, map = 1 }, goals, { air = flights, areaFirst = false })
    local keys = {}
    for i, e in ipairs(ok and plan or {}) do keys[i] = e.goal.key end
    return keys, ok and "" or tostring(plan)
end
local function at(keys, key) for i, k in ipairs(keys) do if k == key then return i end end return nil end
local function never() return false end

ns:Register("test", "crossings: in Thunder Bluff with the hearthstone ready, Mulgore's steps come before the boat", function(t)
    local C = ns.crossings
    -- (What it did: the weight alone puts the boat first, the flight to it being right here.)
    local before = order({ mulgore()[1], unpack(mulgore(), 3) })
    t:eq(before[1], "cross:0", "by weight alone the boat goes first (the fault this rule is for)")
    local goals = mulgore()
    goals[1].hold = C.Holds(goals[1], goals, opts())
    t:eq(#goals[1].hold.keys, 4, "all four steps hold it, the kill whose pickups are near included")
    local later, held = C.Order(goals, never)
    t:eq(later, nil, "none is put after it")
    t:ok(held and held["cross:0"] and held["fly:TB>Ratchet"], "the boat waits, and the flight to it")
    local keys, err = order(goals)
    t:eq(#keys, 6, "all of it is planned " .. err)
    t:ok(at(keys, "cross:0") == 6 and at(keys, "fly:TB>Ratchet") == 5, "Mulgore, then the flight, then the boat: " .. table.concat(keys, " > "))
end)

ns:Register("test", "crossings: a step in a picked zone holds one however far and low it is; elsewhere it's what coming back costs", function(t)
    local C = ns.crossings
    -- Three steps wait over there; one here is 4,000 yd the other way.
    local function pair(more)
        return { step("cross:0", 0, 3000, { toCont = 0, waits = 3 }), step("1:done", 0, -4000, more) }
    end
    local line = function(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end
    local o = { me = { cont = 1, wx = 0, wy = 0 }, way = line, inn = { cont = 1, wx = 0, wy = -3500 } }
    local goals = pair({ level = 5 })
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 1, "few wait over there: it's done first")
    goals[1].waitsPicked = true
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 0, "the crossing leads to a zone you picked, and this step isn't in one: after it")
    o.picked = function() return true end
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 1, "the step is in a picked zone too: it holds")
    goals[1].waitsPicked, goals[1].waits = nil, 40
    local h = C.Holds(goals[1], goals, opts(o))
    t:ok(#h.keys == 0 and h.farList[1] == "1:done", "one far step doesn't hold forty")
    o.inn = { cont = 1, wx = 0, wy = 20000 }
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 1, "but when coming back costs more than going now, it does")
    o.inn = nil
    goals[2] = step("1:done", 0, -1500)
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 1, "no hearthstone back: the ride back counts, so 1,500 yd is done first")
    -- By the tower with the way back ready (0.35.372), outside your picked zones.
    o.inn, o.picked = { cont = 1, wx = 0, wy = -3500 }, function() return false end
    goals = pair()
    goals[1].points[1].wy = 300
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 0, "beside the tower, the hearthstone set by the far step: the crossing first")
    goals[2] = step("1:done", 0, -600)
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 1, "a step near you is still done first")
    goals[2].anywhere = true
    t:eq(#C.Holds(goals[1], goals, opts(o)).keys, 0, "one that follows you holds nothing")
end)

ns:Register("test", "crossings: one place isn't split in two: a far step beside one that's done first is done with it", function(t)
    local C = ns.crossings
    local line = function(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end
    -- Many wait over there. One step a place away holds (coming back costs more than going now); two beside it lie a little further.
    local me = { cont = 1, wx = 0, wy = 0 }
    local function hold(more, inn)
        local goals = { step("cross:0", 0, 3000, { toCont = 0, waits = 60 }), step("1:done", 0, -1600), step("pickup:2", 0, -2300), step("pickup:3", 0, -3100) }
        for _, g in ipairs(more or {}) do goals[#goals + 1] = g end
        return C.Holds(goals[1], goals, opts({ me = me, way = line, inn = inn or { cont = 1, wx = 0, wy = -2400 } }))
    end
    local inn = { cont = 1, wx = 0, wy = -5000 }
    local h = hold(nil, inn)
    t:ok(h.far["1:done"] == nil and h.far["pickup:2"] == nil and h.far["pickup:3"] == nil, "all three go before the crossing: " .. table.concat(h.farList, ", "))
    t:eq(h.n, 0, "none is counted as let go")
    h = hold({ step("4:done", 0, -9000), step("4:1", 200, -9000) }, inn)
    t:ok(h.far["4:done"] and h.far["4:1"] and h.n == 2, "two far ones with none of them done first come after it, both")
    h = hold({ step("5:done", 6000, -1600) }, inn)
    t:ok(h.far["5:done"] and h.n == 1, "nor does one as far in another direction")
end)

ns:Register("test", "crossings: a step let go comes after the crossing, with what waits for it", function(t)
    local C = ns.crossings
    local goals = { step("cross:0", 0, 3000, { toCont = 0, waits = 40, weight = C.WEIGHT }), step("9:1", 0, -200), step("1:1", 0, -9000),
                    step("1:done", 0, -500, { deps = { "1:1" } }) }
    local line = function(a, b) return dist(a.wx, a.wy, b.wx, b.wy) end
    local me = { cont = 1, wx = 0, wy = 0, map = 1 }
    goals[1].hold = C.Holds(goals[1], goals, opts({ me = me, way = line, inn = { cont = 1, wx = 0, wy = -8000 } }))
    local h = goals[1].hold
    t:ok(#h.keys == 1 and h.keys[1] == "9:1", "the near step holds it")
    t:ok(h.far["1:1"] and h.far["1:done"] and h.n == 1, "the far one is let go, and its hand-in with it")
    local own = goals[4].deps
    local later = C.Order(goals, never)
    t:ok(later and later["1:1"] and later["1:done"] and not later["9:1"], "both come after it")
    local keys, err = order(goals, me)
    t:eq(table.concat(keys, " > "), "9:1 > cross:0 > 1:1 > 1:done", "near, across, far " .. err)
    -- Your own pick of the far step: no order against it.
    t:eq((C.Order(goals, never, "1:1")), nil, "you picked the far step: the crossing doesn't go before it")
    -- The crossing picked, or set off for: nothing holds it.
    local _, held = C.Order(goals, function() return true end)
    t:ok(held == nil and goals[1].deps == nil, "picked, or under way: nothing holds it")
    C.Order(goals, never)
    C.Undo(goals)
    t:ok(goals[1].deps == nil and goals[4].deps == own and #own == 1, "and the steps are as their source made them again")
end)

ns:Register("test", "crossings: set off for one, it stays; waiting, neither it nor its flight is put first", function(t)
    local C = ns.crossings
    local goals = mulgore()
    t:ok(C.SetOff("cross:0", goals, "cross:0", "you picked it"), "picked")
    t:ok(C.SetOff("cross:0", goals, "cross:0", "flight"), "a flight was taken for it")
    t:ok(not C.SetOff("cross:0", goals, "cross:0", "settling"), "only just first: not set off")
    t:ok(C.SetOff("cross:0", goals, "fly:TB>Ratchet", "frozen"), "the flight map is open for it")
    t:ok(not C.SetOff("cross:0", goals, "fly:TB>Ratchet", "arrived", "fly:TB>Ratchet", false), "in town with its flight master: not set off")
    t:ok(C.SetOff("cross:0", goals, "fly:TB>Ratchet", "arrived", "fly:TB>Ratchet", true), "walked to the flight master for it: set off")
    t:ok(C.SetOff("cross:0", goals, nil, nil, "cross:0", true) and not C.SetOff("cross:0", goals, nil, nil, "cross:0", false), "under way to the dock, or not yet")
    t:ok(not C.SetOff("cross:0", goals, nil, nil, "pickup:96259", true), "under way to another step: no")
    -- The whole of what N:Options asks.
    local N = ns.nav
    local plan, off = N.plan, C.offNow
    N.plan = nil
    goals[1].hold = C.Holds(goals[1], goals, opts())
    goals[1].details, goals[1].whenAt = { "x" }, 1
    local okA, first, by, _, held = pcall(C.ForPlan, goals, {}, "fly:TB>Ratchet", "arrived", true)
    t:ok(okA and first == nil and by == nil and held["fly:TB>Ratchet"], "the flight master in town no longer keeps the boat first " .. tostring(first))
    t:ok(goals[1].details[1]:find("It waits for 4 steps here first: pickup:96259, pickup:96241 and 2 more", 1, true) ~= nil, goals[1].details[1])
    local okB, f2 = pcall(C.ForPlan, goals, {}, "cross:0", "flight", true)
    t:ok(okB and f2 == "cross:0" and goals[1].deps == nil and goals[1].details[1]:find("set off", 1, true) ~= nil, "flown for it: first, and nothing holds it")
    local okC, _, _, _, h3 = pcall(C.ForPlan, goals, { noHold = true }, nil, nil, false)
    t:ok(okC and h3 == nil, "a preview keeps what the route decided")
    local okD, _, _, _, h4 = pcall(C.ForPlan, goals, {}, nil, nil, true)
    t:ok(okD and h4 ~= nil, "and it waits again once it isn't")
    C.Undo(goals)
    N.plan, C.offNow = plan, off
end)

ns:Register("test", "crossings: the card says what it waits for, or why it's first", function(t)
    local C = ns.crossings
    local function text(k) return ({ a = "Muln: accept 2 quests", b = "Kill Spinners", c = "Yorn: turn in" })[k] end
    t:eq(C.WhenWords("picked"), "You picked it: it's your next step.", "picked")
    t:eq(C.WhenWords("waits", { keys = { "b" }, farList = {} }, text), "It waits for 1 step here first: Kill Spinners. Its ^ in the Flow Router puts it first.", "one")
    t:eq(C.WhenWords("waits", { keys = { "a", "b" }, farList = {} }, text), "It waits for 2 steps here first: Muln: accept 2 quests and Kill Spinners. Its ^ in the Flow Router puts it first.", "two")
    t:eq(C.WhenWords("waits", { keys = {}, farList = {} }, text), "Nothing is left to do here first.", "none")
    t:eq(C.WhenWords("waits", { keys = {}, farList = { "c" } }, text, 31, "the Eastern Kingdoms"),
        "Nothing near you is left to do first. It comes before Yorn: turn in: going there first is further than coming back for it, and 31 steps wait in the Eastern Kingdoms.", "a far one")
end)

ns:Register("test", "crossings: one that many steps wait for keeps its place past the 30 nearest", function(t)
    local goals = { step("cross:0", 0, 20000, { toCont = 0, waits = 31, weight = ns.crossings.WEIGHT, deps = {} }) }
    for i = 1, 45 do goals[#goals + 1] = step(i .. ":1", 0, i * 40); goals[1].deps[i] = i .. ":1" end
    local keys, err = order(goals, { cont = 1, wx = 0, wy = 0, map = 1 })
    t:eq(keys[#keys], "cross:0", "last, though some it waits for aren't in this plan " .. err)
end)
