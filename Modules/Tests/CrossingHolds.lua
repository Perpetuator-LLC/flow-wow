-- Self-tests: what comes before a crossing to another continent and what after it, as the planner is told (Nav/Crossings.lua
-- C.Order; which is which: Nav/WholeWay.lua and its tests).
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
-- The crossing after these steps, and before those (what WW.Judge puts on it).
local function hold(keys, far)
    local h = { keys = keys, far = {}, farList = far or {}, over = {}, n = #(far or {}) }
    for _, k in ipairs(far or {}) do h.far[k] = true end
    return h
end
local function mulgore(waits)
    return {
        step("cross:0", -995, -3832, { toCont = 0, waits = waits or 31, hold = hold({ "pickup:96259", "pickup:96241", "96260:1", "96260:done" }), crossing = "ratchet-bootybay" }),
        step("fly:TB>Ratchet", BLUFF.wx, BLUFF.wy, { kind = "flight", before = "cross:0", flightFor = "cross:0" }),
        step("pickup:96259", -660, 424), step("pickup:96241", -581, 479),
        step("96260:1", -119, 406, { deps = { "pickup:96259", "pickup:96241" } }), step("96260:done", -553, 481, { deps = { "96260:1" } }),
    }
end
local function order(goals, me)
    local ok, plan = pcall(ns.planner.Plan, ns.planner, me or { cont = 1, wx = ME.wx, wy = ME.wy, map = 1 }, goals, { air = flights, areaFirst = false })
    local keys = {}
    for i, e in ipairs(ok and plan or {}) do keys[i] = e.goal.key end
    return keys, ok and "" or tostring(plan)
end
local function at(keys, key) for i, k in ipairs(keys) do if k == key then return i end end return nil end
local function never() return false end

ns:Register("test", "crossings: one comes after the steps of its leg, and the flight to it with it", function(t)
    local C = ns.crossings
    local goals = mulgore()
    local later, held = C.Order(goals, never)
    t:eq(later, nil, "none is put after it")
    t:ok(held and held["cross:0"] and held["fly:TB>Ratchet"], "the boat comes later, and so does the flight to it")
    local keys, err = order(goals)
    t:eq(#keys, 6, "all of it is planned " .. err)
    t:ok(at(keys, "cross:0") == 6 and at(keys, "fly:TB>Ratchet") == 5, "Mulgore, then the flight, then the boat: " .. table.concat(keys, " > "))
end)

ns:Register("test", "crossings: a step of a later leg comes after the crossing, and the steps are left as they were", function(t)
    local C = ns.crossings
    local goals = { step("cross:0", 0, 3000, { toCont = 0, waits = 40, hold = hold({ "9:1" }, { "1:1", "1:done" }) }), step("9:1", 0, -200), step("1:1", 0, -9000),
                    step("1:done", 0, -500, { deps = { "1:1" } }) }
    local me = { cont = 1, wx = 0, wy = 0, map = 1 }
    local own = goals[4].deps
    local later = C.Order(goals, never)
    t:ok(later and later["1:1"] and later["1:done"] and not later["9:1"], "both come after it")
    local keys, err = order(goals, me)
    t:eq(table.concat(keys, " > "), "9:1 > cross:0 > 1:1 > 1:done", "near, across, far " .. err)
    -- Your own pick of the far step: no order against it.
    local picked = C.Order(goals, never, "1:1")
    t:ok(not (picked and picked["1:1"]), "you picked the far step: the crossing doesn't go before it")
    -- The crossing picked, or set off for: nothing holds it. What waits for a step over there still comes after it.
    local _, held = C.Order(goals, function() return true end)
    t:ok(held == nil and goals[1].deps == nil and goals[4].deps == own, "picked, or under way: nothing holds it")
    goals[1].hold.over = { ["1:done"] = true }
    C.Order(goals, function() return true end)
    t:eq(table.concat(goals[4].deps, " "), "1:1 cross:0", "but a hand-in whose quest is done over there can't go before it")
    C.Order(goals, never)
    C.Undo(goals)
    t:ok(goals[1].deps == nil and goals[4].deps == own and #own == 1, "and the steps are as their source made them again")
end)

ns:Register("test", "crossings: a bank or a trainer on the way comes before it, one that isn't bends nothing", function(t)
    -- The case: 31 Dec, "Bank: put 9 stack(s) away" in Booty Bay, 50 yd off the way to the boat there, was off the route without a
    -- word. The way comes back later, so the planner had it after the boat, where it has no row.
    local C, WW = ns.crossings, ns.wholeWay
    local function goals()
        return { step("900001:1", 1000, 0), step("cross:0", 1000, 300, { toCont = 0, hold = hold({ "900001:1" }, { "900002:1" }) }),
            step("900002:1", 1060, 140), step("bank", 1050, 150, { optional = true }), step("trainerlist:x", 1000, 9000, { optional = true }) }
    end
    local me = { cont = 1, wx = 0, wy = 0, map = 1 }
    local list = goals()
    list[2].hold.passing = WW.Passing(list, { leg = { ["900001:1"] = 1, ["900002:1"] = 3 }, over = {}, contOf = function() end, me = me, board = list[2].points[1] })
    t:eq(table.concat(list[2].hold.passing, " "), "bank", "only what's near the way")
    C.Order(list, never)
    local okP, plan = pcall(ns.planner.Plan, ns.planner, me, list, { areaFirst = false })
    local keys = {}
    for i, e in ipairs(okP and plan or {}) do keys[i] = e.goal.key end
    t:eq(table.concat(keys, " > ", 1, 3), "900001:1 > bank > cross:0", "the quest, the bank, the boat " .. (okP and "" or tostring(plan)))
    t:ok((at(keys, "trainerlist:x") or 9) > 3, "the far trainer isn't before it")
    C.Undo(list)
    t:ok(list[2].deps == nil and list[2].softDeps == nil, "the crossing is as its source made it again")
    -- Set off for the boat, asked for it, or for the flight to it: nothing holds it up.
    C.Order(list, function() return true end)
    t:eq(list[2].deps, nil, "set off for: straight on")
    C.Order(list, never, "cross:0")
    t:eq(list[2].softDeps, nil, "asked first: the bank doesn't go before it")
    list[#list + 1] = step("fly:x", 10, 0, { before = "cross:0" })
    C.Order(list, never, "fly:x")
    t:eq(list[2].softDeps, nil, "nor between the flight and the boat")
    C.Undo(list)
    -- One that waits for something over there isn't done in passing here: the two would wait for each other.
    local o = { leg = { far = 2 }, over = {}, contOf = function(g) return g.key == "sea" and 0 or nil end, me = me }
    local some = { step("far", 0, 0), step("cross:0", 0, 0, { toCont = 0, optional = true }), step("craft", 0, 0, { optional = true, deps = { "fetch" } }),
        step("fetch", 0, 0, { optional = true, deps = { "far" } }), step("sea", 0, 0, { optional = true }), step("buy", 0, 0, { optional = true, deps = { "gone" } }),
        step("here", 0, 0, { optional = true, anywhere = true }), step("900003:bank", 0, 0, { optional = true, toHand = true }), step("vendor", 0, 0) }
    t:eq(table.concat(WW.Passing(some, o), " "), "buy", "only what can be done on this side")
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
    goals[1].details, goals[1].whenAt = { "x" }, 1
    local okA, first, by, _, held = pcall(C.ForPlan, goals, {}, "fly:TB>Ratchet", "arrived", true)
    t:ok(okA and first == nil and by == nil and held["fly:TB>Ratchet"], "the flight master in town no longer keeps the boat first " .. tostring(first))
    t:ok(goals[1].details[1]:find("It comes after 4 steps: pickup:96259, pickup:96241 and 2 more", 1, true) ~= nil, goals[1].details[1])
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
    t:eq(C.WhenWords("waits", { keys = { "b" }, farList = {} }, text), "It comes after 1 step: Kill Spinners. Its ^ in the Flow Router puts it first.", "one")
    t:eq(C.WhenWords("waits", { keys = { "a", "b" }, farList = {} }, text), "It comes after 2 steps: Muln: accept 2 quests and Kill Spinners. Its ^ in the Flow Router puts it first.", "two")
    t:eq(C.WhenWords("waits", { keys = {}, farList = {} }, text), "Nothing is left to do before it.", "none")
    t:eq(C.WhenWords("waits", { keys = {}, farList = { "c" }, why = "Arathi is the sooner done, and the route comes back for the rest" }, text),
        "Nothing is left to do before it. It comes before Yorn: turn in: Arathi is the sooner done, and the route comes back for the rest.", "one left for later")
end)

ns:Register("test", "crossings: one that many steps wait for keeps its place past the 30 nearest", function(t)
    local goals = { step("cross:0", 0, 20000, { toCont = 0, waits = 31, deps = {} }) }
    for i = 1, 45 do goals[#goals + 1] = step(i .. ":1", 0, i * 40); goals[1].deps[i] = i .. ":1" end
    local keys, err = order(goals, { cont = 1, wx = 0, wy = 0, map = 1 })
    t:eq(keys[#keys], "cross:0", "last, though some it waits for aren't in this plan " .. err)
end)
