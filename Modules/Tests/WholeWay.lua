-- Self-tests: the whole way in order, zone by zone, over the sea and back (Nav/WholeWay.lua). Zones, steps and places are made
-- up (the shape of them from a save of 31 December: a log of started quests in eleven zones on both continents).
local _, ns = ...

local WW = ns.wholeWay
local with = ns.tests.With
local dist = ns.api.Dist
local A, B, C1, D, E, F = 990101, 990102, 990103, 990104, 990105, 990106
local HERE, OVER = 987701, 987702   -- two continents
local function step(key, zone, cont, wx, wy, more)
    local g = { key = key, text = key, weight = 1, provider = "questie", points = { { map = zone, cont = cont, wx = wx, wy = wy } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function zoneOf(g) return g.points[1].map end
local function away(me) return function(g) local c = g.points[1].cont; return c ~= me.cont and c or nil end end
local ME = { cont = HERE, wx = 0, wy = 0, map = A }
local function legsOf(...) local out = {} for i, l in ipairs({ ... }) do out[i] = { cont = l[1], zones = l[2] } end return out end
local function assign(goals, legs, o)
    local base = { me = ME, contOf = away(ME), zoneOf = zoneOf, stays = function() return false end }
    for k, v in pairs(o or {}) do base[k] = v end
    return WW.Assign(goals, legs, base)
end
local function keys(rows) local out = {} for i, r in ipairs(rows) do out[i] = (r.goal or r).key end return table.concat(out, " ") end

ns:Register("test", "whole way: the zone done soonest next, on either continent, and the order is kept", function(t)
    local x = { [A] = 0, [B] = 1000, [C1] = 4000, [D] = 9000, [E] = 9500 }
    local there = { [A] = HERE, [B] = HERE, [C1] = OVER, [D] = HERE, [E] = OVER }
    local n = { [A] = 2, [B] = 7, [C1] = 1, [D] = 1, [E] = 1 }
    local asked = 0
    local function near(from, z) return math.abs((from and x[from] or 0) - x[z]) end
    local function arrange(was, o)
        local base = { head = A, cont = HERE, near = near, cost = function(a, b) asked = asked + 1 return near(a, b) end, work = function(z) return n[z] end }
        for k, v in pairs(o or {}) do base[k] = v end
        if o and o.none then base.head = nil end
        local list, anew = WW.Arrange(there, was, base)
        return table.concat(list, " "), anew, list
    end
    local function s(...) return table.concat({ ... }, " ") end
    local got, anew, list = arrange(nil)
    t:eq(got, s(A, C1, D, E, B), "the ones with one quest, over the sea and back, before the seven nearby")
    t:ok(anew and asked <= 4 * WW.PRICED, "made anew, few ways priced: " .. asked)
    -- It stays while you go, whatever would be chosen now.
    n[B] = 1
    got, anew = arrange(list)
    t:eq(got, s(A, C1, D, E, B), "the order is kept")
    t:eq(anew, false, "not made again")
    there[D] = nil
    t:eq(arrange(list), s(A, C1, E, B), "a zone that's done drops out, the rest stay")
    there[F], x[F], n[F] = HERE, 500, 3
    t:eq(arrange(list), s(A, F, C1, E, B), "a new one goes where it adds the least way, never before the one being finished")
    t:eq(arrange(list, { head = B }), s(B, A, F, C1, E), "another zone being finished: made anew from there")
    -- The setting off: no zone is being finished. Over the sea by a way of your own, this side comes first again.
    there = { [A] = HERE, [C1] = OVER }
    local before = { A, C1 }
    t:eq(arrange(before, { none = true, cont = OVER }), s(A, C1), "the same side as before: kept")
    local o = { cont = OVER, moved = true, near = function(from, z) return from == nil and z == A and 9999 or 0 end }
    o.cost, o.work = o.near, function() return 1 end
    t:eq(table.concat((WW.Arrange(there, before, o)), " "), s(C1, A), "crossed by yourself: what's here now first")
end)

ns:Register("test", "whole way: a leg for each stay on a continent", function(t)
    local there = { [A] = HERE, [B] = OVER, [C1] = OVER, [D] = HERE }
    local legs = WW.Legs({ A, B, C1, D }, there, HERE)
    t:eq(#legs, 3, "here, over, back")
    t:ok(legs[1].cont == HERE and legs[2].zones[2] == C1 and legs[3].zones[1] == D, "with their zones")
    legs = WW.Legs({ B, A }, there, HERE)
    t:ok(legs[1].cont == HERE and #legs[1].zones == 0 and legs[2].zones[1] == B, "the next zone is over the sea: nothing but the crossing first")
    legs = WW.Legs({ B, A }, there, HERE, A)
    t:ok(legs[1].zones[1] == A and #legs == 2, "the setting off: the zone you stand in all the same")
end)

ns:Register("test", "whole way: no step holds a crossing for being on this side", function(t)
    local goals = {
        step("900001:1", A, HERE, 300, 0), step("900002:done", B, OVER, 0, 0, { finished = true }),
        step("900003:1", D, HERE, 9000, 0), step("900004:done", F, HERE, 600, 500, { finished = true }), step("900005:done", F, HERE, 300, 3000, { finished = true }),
        step("pickup:900006", F, HERE, 340, 40), step("pickup:900007", F, HERE, 800, 800), step("vendor", F, HERE, 500, 400, { provider = "errands" }),
        step("cross:1", A, HERE, 0, 900, { toCont = OVER }), step("train:x", F, HERE, 0, 0, { anywhere = true }),
    }
    local leg = assign(goals, legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }))
    t:eq(leg["900001:1"], 1, "the zone being finished")
    t:eq(leg["900002:done"], 2, "over the sea")
    t:eq(leg["900003:1"], 3, "a zone here whose turn comes later: after the crossing, in the next stay")
    t:eq(leg["900004:done"], 1, "a finished quest beside the way goes now")
    t:eq(leg["900005:done"], 3, "one that isn't comes later, the way comes back here")
    t:eq(leg["pickup:900006"], 1, "a new one beside you now")
    t:eq(leg["pickup:900007"], 3, "but no new quest is worth a detour first")
    t:eq(leg.vendor, 3, "an errand off the way: later too")
    t:ok(leg["cross:1"] == nil and leg["train:x"] == nil, "not the crossing itself, nor what follows you")
    -- The way doesn't come back here: then later is the whole way back.
    leg = assign({ goals[1], goals[2], goals[8], step("900008:1", F, HERE, 1700, 0) }, legsOf({ HERE, { A } }, { OVER, { B } }))
    t:ok(leg.vendor == 1 and leg["900008:1"] == 1, "nothing to come back for: what's fairly near goes first")
    -- On this side last time: it stays until it costs half as much again.
    local far = step("900009:done", F, HERE, 300, 1000, { finished = true })
    t:eq(assign({ goals[1], far }, legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }))["900009:done"], 3, "2,000 yd of detour: later")
    t:eq(assign({ goals[1], far }, legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }), { was = { ["900009:done"] = true } })["900009:done"], 1, "already on this side: it stays")
    t:eq(assign({ goals[1], goals[3] }, legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }), { stays = function(g) return g.key == "900003:1" end })["900003:1"], 1,
        "one you're on your way to stays")
end)

ns:Register("test", "whole way: a quest that leads out of a zone doesn't keep it open", function(t)
    -- Handed in in A, but done in D first; an errand it needs (its things in a bank) is done for it; one that waits for a step over there.
    local goals = {
        step("900011:1", D, HERE, 9000, 0), step("900011:done", A, HERE, 100, 0, { deps = { "900011:1" } }),
        step("bank:x", F, HERE, 2500, 2500, { provider = "errands" }), step("900012:done", A, HERE, 200, 0, { deps = { "bank:x" } }),
        step("900013:1", B, OVER, 0, 0), step("900013:done", A, HERE, 300, 0, { deps = { "900013:1" } }), step("900014:1", A, HERE, 50, 0),
    }
    local leg, rank, over, least = assign(goals, legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }))
    t:eq(leg["900011:done"], 3, "the hand-in waits for its own zone's turn, not the zone for it")
    t:ok(rank["900011:done"] == nil and least["900011:done"] == rank["900011:1"], "and comes where it's least way after that")
    t:eq(leg["bank:x"], 1, "an errand is done for the step that needs it")
    t:eq(leg["900013:done"], 3, "after the crossing back, when its quest is done over there")
    t:ok(over["900013:done"] and not over["900012:done"], "said so, for the planner")
    t:eq(leg["900014:1"], 1, "what can be done stays")
end)

ns:Register("test", "whole way: your own order goes over the sea and back as you set it", function(t)
    local goals = { step("900021:1", A, HERE, 100, 0), step("900022:1", B, OVER, 0, 0), step("900023:1", A, HERE, 200, 0) }
    local leg = assign(goals, legsOf({ HERE, { A } }, { OVER, { B } }), { order = { ["900022:1"] = 1, ["900023:1"] = 2 } })
    t:eq(leg["900022:1"], 2, "the first over the sea")
    t:eq(leg["900023:1"], 3, "the second after it, though it's right here")
    t:eq(leg["900021:1"], 1, "the rest as ever")
end)

ns:Register("test", "whole way: the steps after a crossing, zone by zone, each crossing a row", function(t)
    local function s(g, rank, least, own) return { goal = g, rank = rank, least = least, own = own } end
    local p, q = step("900031:1", B, OVER, 100, 0), step("900032:1", C1, OVER, 50, 0)
    local done = step("900031:done", B, OVER, 0, 0, { deps = { "900031:1" } })
    local late = step("900033:done", B, OVER, 20, 0, { deps = { "900032:1" } })
    local rows = WW.Walk({ s(q, 2), s(done, 1), s(p, 1), s(late, nil, 2) }, { cont = OVER, wx = 0, wy = 0 })
    t:eq(keys(rows), "900031:1 900031:done 900032:1 900033:done", "its objective first, then the next zone, and the hand-in that waits for it after that")
    t:eq(keys(WW.Walk({ s(p, 1), s(q, 2, nil, 1) }, { cont = OVER, wx = 0, wy = 0 })), "900032:1 900031:1", "your own order before the zones'")
    local a, b = step("900034:1", B, OVER, 0, 0, { deps = { "900035:1" } }), step("900035:1", B, OVER, 9, 0, { deps = { "900034:1" } })
    t:eq(#WW.Walk({ s(a, 1), s(b, 1) }, { cont = OVER, wx = 0, wy = 0 }), 2, "two that wait for each other are both there")
    -- Over the sea and back: one more crossing, from where the last step leaves you.
    local cr = { how = "zeppelin", a = { name = "West", map = A, x = 0.5, y = 0.5 }, b = { name = "East", map = B, x = 0.5, y = 0.5 } }
    local list = { { key = "x", cr = cr, a = { cont = HERE, wx = 0, wy = 0 }, b = { cont = OVER, wx = 500, wy = 0 } } }
    local back = step("900036:1", D, HERE, 100, 0)
    local legs = { { cont = OVER, steps = { s(p, 1) }, to = "Bee" }, { cont = HERE, steps = { s(back, 3) }, to = "Dee" }, { cont = HERE + 9, steps = { s(step("900037:1", F, HERE + 9, 0, 0), 4) } } }
    local out, lost = WW.Tail(legs, { cont = OVER, wx = 500, wy = 0 }, function(from, aim) return WW.Over(from, aim, list, {}) end)
    t:eq(#out, 3, "two steps and a crossing")
    local x = out[2].goal
    t:ok(x.whole and x.toCont == HERE and x.key:find("^cross:") ~= nil and x.key ~= "cross:" .. HERE, "the crossing back, with a key of its own")
    t:eq(x.text, "Zeppelin to West, for Dee", "its words")
    t:eq(out[2].leg, 400, "walked to from the last step")
    t:eq(lost[1], "900037:1", "no way known to the third: said so")
    local aims = {}
    WW.Tail({ { cont = HERE, steps = { s(back, 5), s(step("900038:1", F, HERE, 900, 0), 4) } } }, { cont = OVER, wx = 0, wy = 0 }, function(_, aim) aims[1] = aim.wx end)
    t:eq(aims[1], 900, "over by the way that lands best for the first zone there, whichever step was gathered first")
    local way, yd = WW.Over({ cont = OVER, wx = 0, wy = 0 }, { cont = HERE, wx = 0, wy = 0 }, list, { { spell = "Teleport", land = { cont = HERE, wx = 0, wy = 0 } } })
    t:ok(way.spell == "Teleport" and yd == ns.crossings.CAST_YARDS, "a travel spell, when it's shorter")
end)

-- A made route: the planner's part, then the legs after it.
local function route(fn)
    local goals = { step("900041:1", A, HERE, 100, 0), step("cross:over", A, HERE, 0, 0, { toCont = OVER, land = { cont = OVER, wx = 0, wy = 0 } }),
        step("900042:1", B, OVER, 300, 0), step("900043:1", D, HERE, 7000, 0) }
    local x = goals[2]
    local was = WW.way
    WW.way = { x = x, land = x.land, legs = legsOf({ HERE, { A } }, { OVER, { B } }, { HERE, { D } }), leg = { ["900041:1"] = 1, ["900042:1"] = 2, ["900043:1"] = 3 },
        rank = { ["900042:1"] = 2, ["900043:1"] = 3 }, least = {}, over = {} }
    local function row(g, cum) return { goal = g, point = g.points[1], leg = 100, cum = cum } end
    local cr = { how = "boat", a = { name = "West", map = A, x = 0.5, y = 0.5 }, b = { name = "East", map = B, x = 0.5, y = 0.5 } }
    local ok, err = pcall(with, ns.crossings, "List", function() return { { key = "x", cr = cr, a = { cont = HERE, wx = 0, wy = 0 }, b = { cont = OVER, wx = 0, wy = 0 } } } end, function()
        with(ns.crossings, "Spells", function() return {} end, function() fn(goals, row) end)
    end)
    WW.way = was
    if not ok then error(err, 0) end
end

ns:Register("test", "whole way: the route shows all of it, in order, and keeps the planner's part apart", function(t)
    route(function(goals, row)
        -- (The planner had put the far step here after the crossing: it goes in its leg.)
        local plan = { row(goals[1], 100), row(goals[2], 200), row(goals[4], 7300), left = { ["900042:1"] = { code = "sea" } } }
        WW.Rows(plan, goals)
        t:eq(#plan, 5, "every step, and a crossing back: " .. keys(plan))
        t:ok(plan[3].goal.key == "900042:1" and plan[4].goal.whole and plan[5].goal.key == "900043:1", "over, back, and the last zone")
        t:eq(plan.tailAt, 3, "where the planner's part ends")
        t:eq(WW.HeadYards(plan), 200, "how long that is")
        t:ok(plan[5].cum > plan[3].cum and plan[3].cum == 500, "the yards run on")
        t:eq(next(plan.left), nil, "nothing is left off for being over the sea")
        WW.Rows(plan, goals)
        t:eq(#plan, 5, "made again for the same steps: the same")
        table.remove(goals, 3)
        WW.Rows(plan, goals)
        t:ok(#plan == 4 and not keys(plan):find("900042:1", 1, true), "a step that's done goes, the rest stays")
        -- (26.53.162) One the planner had behind the crossing that belongs to no leg has no row, and says so.
        local bank = step("bank", A, HERE, 50, 0, { optional = true })
        goals[#goals + 1] = bank
        plan = { row(goals[1], 100), row(goals[2], 200), row(bank, 300) }
        WW.Rows(plan, goals)
        t:ok(not keys(plan):find("bank", 1, true) and plan.left and plan.left.bank and plan.left.bank.code == "over" and plan.left.bank.key == goals[2].key,
            "a step behind the crossing with no row says what it comes after")
        WW.Rows(plan, goals)
        t:eq(plan.left.bank and plan.left.bank.code, "over", "and still when the steps are gathered again")
        for _, g in ipairs(goals) do t:ok(keys(plan):find(g.key, 1, true) ~= nil or plan.left[g.key] ~= nil, g.key .. " is on the route, or says why not") end
        WW.way = nil
        WW.Rows(plan, goals)
        t:eq(#plan, 2, "no crossing any more: the planner's part alone")
        t:eq(WW.HeadYards({ { cum = 5 }, { cum = 9 } }), 9, "a route with no crossing: all of it")
    end)
end)

ns:Register("test", "whole way: a quest's things come out of a bank on the side that needs them", function(t)
    local function at(cont, wx) return { cont = cont, wx = wx, wy = 0, map = B } end
    local here = { key = "900061:1", points = { at(HERE, 100) } }
    local cross = { key = "cross:1", provider = "crossing", toCont = OVER, points = { at(HERE, 200) } }
    local first, place = { key = "900062:item:1", points = { at(OVER, 3000) } }, { key = "900062:1", deps = { "900062:item:1", "900062:bank" }, points = { at(OVER, 3050) } }
    -- (It waits for the things found there too, which don't matter to a bank: the step was put after them, a second trip.)
    local bank = { key = "900062:bank", toHand = true, deps = { "900062:item:1" }, points = { at(HERE, 120), at(OVER, 500) } }
    local unasked = { key = "900063:bank", toHand = true, points = { at(HERE, 120), at(OVER, 500) } }
    local function row(g, leg, cum, tail) return { goal = g, point = g.points[1], leg = leg, cum = cum, tail = tail } end
    local function plan() return { row(here, 100, 100), row(cross, 100, 200), row(first, 3000, 3200, true), row(place, 50, 3250, true), tailAt = 3, left = { ["900062:bank"] = { code = "bank" } } } end
    local goals = { here, cross, first, place, bank, unasked }
    with(ns.bankFetch, "last", {}, function()
        local p = plan()
        WW.Fetch(p, goals, at(HERE, 0), at(OVER, 0))
        t:eq(keys(p), "900061:1 cross:1 900062:bank 900062:item:1 900062:1", "the bank where you land, before the way out")
        t:ok(p[3].point.cont == OVER and p[3].leg == 500 and p[4].leg == 2500 and p[5].cum == 3250, "no way further for it")
        t:eq(next(p.left), nil, "and it's on the route")
        bank.points = { at(HERE, 120) }
        p = plan()
        WW.Fetch(p, goals, at(HERE, 0), at(OVER, 0))
        t:ok(#p == 4 and p.left["900062:bank"] ~= nil, "no bank known over there: it stays off, with its reason")
        t:eq(WW.Assign({ here, bank }, { { cont = HERE, zones = {} } }, { me = at(HERE, 0), contOf = function() end, zoneOf = function() end,
            stays = function() return false end })["900062:bank"], nil, "no crossing waits for a bank step")
    end)
end)

ns:Register("test", "whole way: the planner does this zone, then the next, and what you put first before both", function(t)
    local P = ns.planner
    local goals = { step("900051:1", A, HERE, 4000, 0), step("900052:1", B, HERE, 1000, 0), step("900053:1", C1, HERE, 2000, 0), step("vendor", F, HERE, 100, 0, { provider = "errands" }) }
    local ranks = { ["900051:1"] = 1, ["900053:1"] = 2, ["900052:1"] = 3 }
    local function plan(o)
        local base = { areaFirst = false, groups = false, air = false }
        for k, v in pairs(o) do base[k] = v end
        return keys(P:Plan({ cont = HERE, wx = 0, wy = 0, map = F }, goals, base))
    end
    t:eq(plan({}), "vendor 900052:1 900053:1 900051:1", "by the way alone: the nearest first")
    t:eq(plan({ ranks = ranks }), "vendor 900051:1 900053:1 900052:1", "zone by zone")
    t:eq(plan({ ranks = ranks, first = "900052:1" }):match("^%S+"), "900052:1", "your own pick goes first all the same")
end)

ns:Register("test", "whole way: a place a crossing was learned at has to be that place", function(t)
    local C = ns.crossings
    local dock = { cont = HERE, wx = 0, wy = 0 }
    t:ok(C.Believed({ cont = HERE, wx = 200, wy = 0 }, dock) ~= nil, "a correction near it counts")
    t:eq(C.Believed({ cont = HERE, wx = 9000, wy = 0 }, dock), nil, "one a continent's length off doesn't")
    t:eq(C.Believed({ cont = OVER, wx = 0, wy = 0 }, dock), nil, "nor one on another continent")
    t:eq(C.Believed(nil, dock), nil, "none learned: none")
end)

ns:Register("test", "whole way: a step in another zone says when it comes and what goes with it", function(t)
    t:eq(WW.Why({ to = "Arathi", from = "Needles", done = true, more = 2 }), "It's handed in in Arathi: after the rest of Needles, one trip with 2 others there.", "a hand-in")
    t:eq(WW.Why({ to = "Arathi", from = "Needles", more = 0 }), "It's in Arathi: after the rest of Needles.", "an objective, alone")
    t:eq(WW.Why({ to = "Needles", from = "Needles", more = 1 }), nil, "in the zone itself: nothing")
    local FP = ns.flightPaths
    local master = { name = "Flow Test Rider", map = D, x = 0.5, y = 0.5, cont = HERE, wx = 9000, wy = 0 }
    local me = { cont = HERE, wx = 0, wy = 0, map = B }
    t:eq(#FP.Goals({ master }, {}, {}, me), 0, "a flight master far off: not on the route")
    local g = FP.Goals({ master }, {}, {}, me, { { cont = HERE, wx = 9100, wy = 0 } })[1]
    t:ok(g and not g.optional and g.because:find("hand a quest in beside it", 1, true), "beside where you hand a quest in: part of that stop")
    t:near(dist(0, 0, 3, 4), 5, 0.001, "yards")
end)
