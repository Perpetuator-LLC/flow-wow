-- (0.35.960) Someone who carries you is a way of the travel graph, so the arrow's "Quicker: ..." line can
-- offer "cast, ride, then fly" (Nav/Transit.lua T.CarryWays, T.Carries, T.Say, T.Hint; Nav/Rides.lua R.Mine).
local _, ns = ...

local TB, ORG = "Thunder Bluff, Mulgore", "Orgrimmar, Durotar"
local function world()
    local places = {
        { name = TB, cont = 1, wx = 12100, wy = 0 },
        { name = ORG, cont = 1, wx = 19900, wy = 0 },
        { name = "@spell:Teleport: Moonglade", cont = 1, wx = 5000, wy = 30000, landing = true },
    }
    local jumps = { { to = "@spell:Teleport: Moonglade", sec = 20, kind = "cast", name = "Teleport: Moonglade", from = "any" } }
    local rides = { { name = "Bunthen Plainswind", say = "the druids' flight to Thunder Bluff", toName = "Thunder Bluff",
        npc = { cont = 1, wx = 5100, wy = 30000 }, land = { cont = 1, wx = 12000, wy = 0 } } }
    local function flightSec(a, b) if (a == TB and b == ORG) or (a == ORG and b == TB) then return 200 end end
    return places, jumps, rides, flightSec
end

ns:Register("test", "travel: someone who carries you is a way, priced as the route prices a ride", function(t)
    local T, R = ns.transit, ns.rides
    t:ok(T and T.CarryWays and R and R.Mine, "Transit.lua has T.CarryWays, Rides.lua has R.Mine")
    if not (T and T.CarryWays) then return end
    local _, _, rides = world()
    local places, ways = T.CarryWays(rides, 7, 40, 4.5)
    t:eq(#places, 2, "two places: where they stand, where you land")
    t:eq(#ways, 1, "one way, and only that way round")
    t:ok(places[1] and places[1].dock and places[2] and places[2].dock, "both walked to and from, as a zeppelin's towers")
    local w = ways[1] or {}
    t:eq(w.kind, "carry", "a kind of its own")
    t:eq(w.a, places[1] and places[1].name, "from where they stand")
    t:eq(w.b, places[2] and places[2].name, "to where you land")
    local yards = math.sqrt(6900 ^ 2 + 30000 ^ 2)
    t:near(w.sec or 0, (40 + yards / 4.5) / 7, 0.01, "the talk, and the flight at four and a half times a run")
    if R and R.Cost then t:near((w.sec or 0) * 7, R.Cost(0, yards, 0, 4.5, 40), 0.01, "the same as Rides.lua's own price for it") end
    rides[1].land.cont = 0
    local none, noWays = T.CarryWays(rides, 7)
    t:eq(#none + #noWays, 0, "landing on another continent: not a way here")
    t:eq(#(T.CarryWays(nil, 7)), 0, "no rides: none")
end)

ns:Register("test", "travel: the quicker way can be cast, ride, then fly", function(t)
    local T = ns.transit
    if not (T and T.CarryWays and T.Plan and T.Say) then t:ok(false, "Transit.lua has T.CarryWays, T.Plan, T.Say") return end
    local places, jumps, rides, flightSec = world()
    local p, pt = { cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 20000, wy = 0 }
    -- Without the ride: the walk to Thunder Bluff's flight master and the flight, the best there was.
    local before = T.Plan(p, pt, places, 7, flightSec, nil, nil, T.JumpWays(places, jumps))
    t:eq(before and before.kind, "fly", "a ride not counted: walk to the flight master")
    -- With it.
    local stands, carries = T.CarryWays(rides, 7, 40, 4.5)
    for _, s in ipairs(stands) do places[#places + 1] = s end
    local extra = T.JumpWays(places, jumps)
    for _, c in ipairs(carries) do extra[#extra + 1] = c end
    local way = T.Plan(p, pt, places, 7, flightSec, nil, nil, extra)
    t:ok(way ~= nil, "a way is found")
    if not way then return end
    local kinds = {}
    for _, w in ipairs(way.hops) do if w.kind ~= "walk" then kinds[#kinds + 1] = w.kind end end
    t:eq(table.concat(kinds, ","), "cast,carry,fly", "cast, the ride, then the flight")
    t:eq(way.kind, "cast", "it starts with the cast: the arrow's line says it, the arrow stays on the step")
    t:ok(way.sec < (before and before.sec or 0), "and it's quicker than the flight alone")
    t:eq(T.Say(way), "cast Teleport: Moonglade, then talk to Bunthen Plainswind (the druids' flight to Thunder Bluff), then fly from " .. TB .. " to " .. ORG,
        "in words, each part in order")
    t:eq(way.from, TB, "the flight in it is named from")
    t:eq(way.to, ORG, "and to")
    -- Standing by the one who carries you: the way starts with them, and the card doesn't speak of a cast.
    local near = T.Plan({ cont = 1, wx = 5150, wy = 30000 }, pt, places, 7, flightSec, nil, nil, extra)
    t:eq(near and near.kind, "carry", "beside them: the ride first")
    local hint = near and T.Hint(near, function(s) return math.floor(s) .. " s" end) or ""
    t:ok(hint:find("talk to Bunthen Plainswind", 1, true) ~= nil, "the card names who to talk to")
    t:ok(hint:find("never casts", 1, true) == nil, "and says nothing of casting")
    -- A step next door: the walk.
    t:eq(T.Plan(p, { cont = 1, wx = 300, wy = 0 }, places, 7, flightSec, nil, nil, extra), nil, "a step close by: just walk")
end)

ns:Register("test", "travel: the rides that are yours come with their spots, and a failure there costs the arrow nothing", function(t)
    local T, R = ns.transit, ns.rides
    if not (T and T.Carries and R and R.Mine) then t:ok(false, "T.Carries and R.Mine") return end
    local ok, mine = pcall(R.Mine)
    t:ok(ok and type(mine) == "table", "R.Mine answers for you now")
    for _, r in ipairs(ok and mine or {}) do
        t:ok(r.name and r.npc and r.npc.wx and r.land and r.land.wx, "each with where they stand and where you land")
    end
    local ok2, places, ways = pcall(T.Carries, 7)
    t:ok(ok2 and type(places) == "table" and type(ways) == "table", "T.Carries answers")
    t:eq(#(places or {}), 2 * #(ways or {}), "two places a way")
end)
