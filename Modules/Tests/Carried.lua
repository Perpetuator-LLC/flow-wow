-- Self-tests for where you brought yourself (Nav/Carried.lua, 26.53.291): your own hearthstone makes the zone it lands in the one you're in.

local _, ns = ...
local with = ns.tests.With

ns:Register("test", "carried: nobody walks that far in that time", function(t)
    local CA = ns.carried
    local a = { cont = 0, wx = 0, wy = 0 }
    local function b(x, cont) return { cont = cont or 0, wx = x, wy = 0 } end
    t:ok(CA.Jumped(a, b(6000), 10), "6000 yards in ten seconds")
    t:ok(CA.Jumped(a, b(100, 1), 10), "another continent")
    t:ok(not CA.Jumped(a, b(300), 2), "a blink, a fall, a charge")
    t:ok(not CA.Jumped(a, b(6000), 400), "on a mount, not looked at for a while")
    t:ok(CA.Jumped(a, b(6000), 400, true), "in the air all that while")
    t:ok(not CA.Jumped(nil, b(6000), 10), "not known where you were")
    t:ok(CA.Asked({ at = 100 }, nil, false, 90) and CA.Asked(nil, { boardedAt = 5 }, false, 90) and CA.Asked(nil, nil, true, 90), "a trip of the route's: its flight, its ship, there and back")
    t:ok(not CA.Asked({ at = 80 }, { key = "x" }, false, 90), "a trip from before isn't this one")
end)

ns:Register("test", "carried: the zone you brought yourself to is the one you're in, and one the route took you to isn't", function(t)
    local CA, N = ns.carried, ns.nav
    local A, B = 990151, 990152
    local me
    local function look(x, map) me = { cont = 0, wx = x, wy = 0, map = map }; CA.Look() end
    with(N, "PlayerPos", function() return me end, function() with(N, "ZoneOf", function(map) return map end, function() with(N, "ZoneNameOf", function(z) return "Zone " .. z end, function()
        with(ns.roundTrip, "Rec", function() return nil end, function() with(ns.dungeonLeft, "Ghost", function() return false end, function()
            look(0, A); look(50, A)
            t:ok(not CA.Here(A), "walking about")
            look(9000, B)
            t:ok(CA.Here(B) and not CA.Here(A), "your hearthstone, by your own choice")
            look(9100, B)
            t:ok(CA.Here(B), "and it stays so while you're there")
            look(9200, A)
            look(9100, B)
            t:ok(not CA.Here(B), "walked out of it and back: a zone like any other")
            N.trip = { key = "x", at = time() }
            look(0, A)
            t:ok(not CA.Here(A), "a trip the route asked for")
            N.trip = nil
            with(ns.going, "stand", { flight = true, speed = 30 }, function() look(4000, B) end)
            look(5000, B)
            t:ok(CA.Here(B), "a flight of your own choice, once you land")
            with(ns.dungeonLeft, "Ghost", function() return true end, function() look(5000, B) end)
            look(0, A)
            t:ok(not CA.Here(A), "a ghost is taken to the graveyard: nobody's choice")
        end) end)
    end) end) end)
end)
