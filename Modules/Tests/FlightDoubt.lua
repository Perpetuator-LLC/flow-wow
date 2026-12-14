-- (0.35.958) Flight connections: how each was read and flown, and the ones not trusted for a chain
-- (Nav/FlightNet.lua FN.PathOf's third answer, FN.Learn's record, FN.Doubt, FN.FlownVerdict,
-- FN.NoteFlown, FN.Path's skip, FN.SeenLines).
local _, ns = ...

local K, U, H, T = "Kargath, Badlands", "Undercity, Tirisfal", "Hammerfall, Arathi", "Tarren Mill, Hillsbrad"

ns:Register("test", "flight map: a route whose starts and ends don't join up is kept, and said", function(t)
    local FN = ns.flightNet
    t:ok(FN and FN.PathOf and FN.Doubt, "FlightNet.lua has FN.PathOf and FN.Doubt")
    if not (FN and FN.PathOf and FN.Doubt) then return end
    local names = { [1] = K, [2] = U, [3] = H, [4] = T }
    local function game(hops) return function(hop, start) local h = hops[hop]; return h and h[start and 1 or 2] end end
    local path, _, check = FN.PathOf(names, K, U, 2, game({ { 1, 3 }, { 3, 2 } }))
    t:eq(path and #path, 3, "two hops that join up: the route")
    t:eq(check, "same", "and they're said to join up")
    path, _, check = FN.PathOf(names, K, U, 1, game({ { 3, 2 } }))
    t:eq(path and #path, 2, "one hop ending where asked: still kept as the game said it")
    t:eq(check, "differs", "but it started somewhere else than here: said")
    path, _, check = FN.PathOf(names, K, U, 2, game({ { 1, 3 }, { 4, 2 } }))
    t:eq(check, "differs", "a second hop that starts where the first didn't end: said")
    t:ok(path ~= nil, "kept all the same")
    local _, _, one = FN.PathOf(names, K, U, 1, function(_, start) if not start then return 2 end end)
    t:eq(one, "one", "a client that gives only the ends: neither")
end)

ns:Register("test", "flight map: each connection keeps how it was read, and a flight of it against a straight one", function(t)
    local FN = ns.flightNet
    if not (FN and FN.Learn and FN.NoteFlown) then t:ok(false, "FlightNet.lua has FN.Learn and FN.NoteFlown") return end
    local hops, routes, seen = {}, {}, {}
    FN.Learn(hops, routes, K, { [U] = { K, U }, [T] = { K, H, T } }, seen, { at = 100, check = { [U] = "differs", [T] = "same" } })
    local ku, kh = seen[FN.HopKey(U, K)], seen[FN.HopKey(K, H)]
    t:eq(FN.HopKey(U, K), FN.HopKey(K, U), "a connection has one name whichever way it's flown")
    t:eq(ku and ku.check, "differs", "the direct one's reading kept")
    t:eq(ku and ku.by, K, "with the flight map it was read at")
    t:eq(kh and kh.check, "same", "a hop of a longer route takes its route's reading")
    t:eq(FN.Doubt(ku), "differs", "starts and ends that didn't join up: unconfirmed")
    t:eq(FN.Doubt(kh), nil, "one that joined up: trusted")
    t:eq(FN.Doubt(nil), nil, "one saved before there was a record: trusted as before")
    -- Flown in about a straight flight's time: confirmed. Far longer: unconfirmed, whatever the reading said.
    t:eq(FN.FlownVerdict(430, 360), "fits", "a fifth longer than straight: flights wind")
    t:eq(FN.FlownVerdict(700, 360), "long", "nearly twice as long: not one hop")
    t:eq(FN.FlownVerdict(50, 20), "fits", "a short hop's seconds of take-off don't count against it")
    t:eq(FN.NoteFlown(seen, hops, K, T, 400, 300), nil, "a flight that isn't one connection isn't weighed")
    t:eq(FN.NoteFlown(seen, hops, K, U, 370, 360), "fits", "flown as a straight flight")
    t:eq(FN.Doubt(seen[FN.HopKey(K, U)]), nil, "then it's trusted")
    t:eq(FN.NoteFlown(seen, hops, U, K, 800, 360), "long", "flown far longer")
    t:eq(FN.Doubt(seen[FN.HopKey(K, U)]), "long", "then it isn't")
    FN.Learn(hops, routes, K, { [U] = { K, U } }, seen, { at = 200, check = { [U] = "same" } })
    t:eq(FN.Doubt(seen[FN.HopKey(K, U)]), "long", "a later reading doesn't forget what the flight took")
    t:eq(seen[FN.HopKey(K, U)].at, 200, "and is the one dated")
end)

ns:Register("test", "flight map: a chain doesn't go over an unconfirmed connection, a route the map showed still counts", function(t)
    local FN = ns.flightNet
    if not (FN and FN.Path and FN.Shown) then t:ok(false, "FlightNet.lua has FN.Path and FN.Shown") return end
    local where = { [K] = { cont = 0, wx = 0, wy = 0 }, [U] = { cont = 0, wx = 8000, wy = 0 }, [H] = { cont = 0, wx = 5000, wy = 1000 }, [T] = { cont = 0, wx = 9000, wy = 500 } }
    local function pos(name) return where[name] end
    local hops = { [K] = { [U] = true }, [U] = { [K] = true, [T] = true }, [T] = { [U] = true } }
    local seen = { [FN.HopKey(K, U)] = { check = "differs", by = K } }
    local function skip(a, b) return FN.Doubt(seen[FN.HopKey(a, b)]) ~= nil end
    t:ok(FN.Path(K, T, nil, hops, pos) ~= nil, "without the rule: Kargath to Tarren Mill over Undercity")
    t:eq(FN.Path(K, T, nil, hops, pos, skip), nil, "with it: no chain over the unconfirmed hop")
    local o = { routes = {}, hops = hops, pos = pos, read = {}, knownN = 4, skip = skip, flown = function() return false end, near = function() return false end }
    local can, why = FN.Shown(K, T, o)
    t:eq(can, false, "so no flight is planned there")
    t:eq(why, "unseen", "for the reason that nothing has shown it")
    o.routes = { [K] = { [U] = { K, U } } }
    can, why = FN.Shown(K, U, o)
    t:eq(can, true, "the route its own flight map showed still counts: the flight exists, with whatever stops")
    t:eq(why, "route", "as a route")
    hops[K][H], hops[H] = true, { [K] = true, [T] = true }
    hops[T][H] = true
    local path = FN.Path(K, T, nil, hops, pos, skip)
    t:eq(path and table.concat(path, ">"), K .. ">" .. H .. ">" .. T, "and another way round is still found")
end)

ns:Register("test", "flight map: the diagnostics say how fresh each reading is and which connections aren't trusted", function(t)
    local FN = ns.flightNet
    if not (FN and FN.SeenLines) then t:ok(false, "FlightNet.lua has FN.SeenLines") return end
    local hops = { [K] = { [U] = true, [H] = true }, [U] = { [K] = true }, [H] = { [K] = true, [T] = true }, [T] = { [H] = true } }
    local seen = { [FN.HopKey(K, U)] = { check = "differs", by = K, at = 1 }, [FN.HopKey(K, H)] = { check = "same", by = K, at = 1, secs = 250, guess = 200 } }
    local read = { [K] = { at = 5, known = 4, routes = 3, bad = 0, differ = 1 }, [U] = { at = 6, known = 3, routes = 2, bad = 0 } }
    local lines = FN.SeenLines({ H, K, U }, read, hops, seen, 4, function(at) return "day " .. at end)
    local all = table.concat(lines, "\n")
    t:eq(#lines, 3, "three lines: the readings, the connections, the flights")
    t:ok(all:find("2 of 3", 1, true) ~= nil, "how many of your flight maps have a record")
    t:ok(all:find("Kargath day 5", 1, true) ~= nil, "each with when it was read")
    t:ok(all:find("1 didn't join up", 1, true) ~= nil, "and what was odd about it")
    t:ok(all:find("too old or not whole to say no", 1, true) ~= nil, "one from before a flight path was learned can't say no")
    t:ok(all:find("connections: 3", 1, true) ~= nil, "every connection counted once")
    t:ok(all:find("no record of the reading for 1", 1, true) ~= nil, "the ones saved before the record")
    t:ok(all:find("Kargath - Undercity (the game's two answers", 1, true) ~= nil, "the unconfirmed one named, with why")
    t:ok(all:find("Hammerfall - Kargath 1.25 (250 s / 200 s)", 1, true) ~= nil, "a flown one with its time against a straight flight")
end)
