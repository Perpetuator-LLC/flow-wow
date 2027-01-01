-- Self-tests for 26.53.184: what carries you to where a flight begins is on the way to that flight (Nav/FlightStep.lua FS.Leg),
-- from the diagnostics of 1 Jan: a druid in Moonglade, "Fly from Thunder Bluff to Gadgetzan" first for a cook's quest in
-- Gadgetzan, and the druids' own flight to Thunder Bluff. Only Flow's own functions and values are stood in for.

local _, ns = ...
local with = ns.tests.With

local TB, GAD, ORG = "Thunder Bluff, Mulgore", "Gadgetzan, Tanaris", "Orgrimmar, Durotar"
local KEY, FOR = "fly:" .. TB .. ">" .. GAD, "train:Cooking"
local FLIGHTS = { [TB] = { cont = 1, wx = -1196, wy = 26 }, [GAD] = { cont = 1, wx = -7045, wy = -3779 }, [ORG] = { cont = 1, wx = 1676, wy = -4313 } }
local GLADE = { cont = 1, wx = 7990, wy = -2680, map = 1450 }
local BUNTHEN = { name = "Bunthen Plainswind", toName = "Thunder Bluff" }

ns:Register("test", "flight legs: to where the flight begins is on the way, anywhere else isn't", function(t)
    local FS = ns.flightStep
    local fly = { from = TB, to = GAD }
    t:eq(FS.Leg(fly, GAD), "there", "the flight itself")
    t:eq(FS.Leg(fly, nil), "there", "the game doesn't say where: as before")
    t:eq(FS.Leg(fly, "Thunder Bluff"), "start", "the druids' flight, or any other, to where it begins")
    t:eq(FS.Leg(fly, ORG), "elsewhere", "another place")
    t:eq(FS.Leg(fly, ORG, "Orgrimmar"), "start", "another place the arrow had you go by on the way to it")
    -- The game's names are in your language, a ride's are Flow's: the same place by where it is.
    local spots = { Donnerfels = FLIGHTS[TB], ["Thunder Bluff"] = { cont = 1, wx = -1190, wy = 60 }, Ratschet = { cont = 1, wx = -900, wy = -3770 }, Insel = { cont = 0, wx = -1196, wy = 26 } }
    local function where(name) return spots[name] end
    t:eq(FS.Leg({ from = "Donnerfels", to = "Gadgetzan" }, "Thunder Bluff", nil, where), "start", "by its place, whatever it's called")
    t:ok(not FS.SamePlace("Ratschet", "Thunder Bluff", where) and not FS.SamePlace("Insel", "Thunder Bluff", where), "far off, or over the sea: not")
    t:ok(not FS.SamePlace(nil, nil, where) and not FS.SamePlace("X", "Thunder Bluff", where), "not known: not")
    local cur = { forKey = FOR, from = TB, to = GAD, stepAt = 100 }
    local key, leg = FS.BegunFor(cur, 150, nil, "Thunder Bluff")
    t:ok(key == FOR and leg == "start", "carried there: its step is still the one it's for")
    key, leg = FS.BegunFor(cur, 150, nil, ORG)
    t:ok(key == nil and leg == "elsewhere", "elsewhere: not")
    cur.leg = true
    t:eq(FS.BegunFor(cur, 900, nil, GAD), FOR, "the real flight, after a long way there: for it")
    -- The guard (FS.Guard): who carries you to its flight master is the way to it.
    local step = { key = KEY, kind = "flight" }
    t:eq(FS.ArrowOff(step, KEY, "ride"), nil, "the arrow on who carries you there: no alarm")
    t:eq(FS.ArrowOff(step, KEY, "fly"), "another flight master", "on another flight's master: still one")
    t:eq(FS.ArrowOff(step, "other", "ride"), "another step", "and on another step")
end)

-- Moonglade as it was: the flight step first, the arrow on Bunthen. fn(w): w.take(to) takes a flight, w.step() gathers the
-- flight step, w.land(spot) stands you on the ground there.
local function inMoonglade(fn)
    local FS, N, T = ns.flightStep, ns.nav, ns.transit
    local w = { me = { cont = 1, wx = GLADE.wx, wy = GLADE.wy, map = GLADE.map }, log = {} }
    local target = { goal = { key = FOR, text = "Dirge Quikcleave: accept \"Clamlette Surprise\"" }, point = { cont = 1, wx = -7160, wy = -3830, map = 1446 } }
    local way = { kind = "fly", from = TB, to = GAD, sec = 400, walkSec = 1500, hops = { { kind = "fly", a = TB, b = GAD } } }
    local function put(list, i)
        local e = list[i]
        if not e then return fn(w) end
        with(e[1], e[2], e[3], function() put(list, i + 1) end)
    end
    function w.step() FS.last = FS.Step(w.me) return FS.last end
    function w.take(to, from)
        ns.going.stand = { flight = true, speed = 30 }
        N.taxiTrip = { from = from or BUNTHEN.name, to = to, start = GetTime(), begun = true }
        N.FlightBegun()
    end
    function w.land(spot)
        ns.going.stand = ns.going.STILL
        N.taxiTrip, N.ride = nil, nil
        w.me.wx, w.me.wy, w.me.map = spot.wx, spot.wy, nil
    end
    put({ { ns, "Log", function(_, _, s) w.log[#w.log + 1] = s end }, { ns.db, "flights", FLIGHTS }, { N, "Ticked", function() end },
        { N, "PlayerPos", function() return w.me end }, { N, "WalkEstimate", function() return 15000, nil, "the test" end }, { N, "TripSpeed", function() return 7 end },
        { N, "FlightSeconds", function() return 300 end }, { T, "Way", function() return way end }, { T, "WayOnFoot", function() return nil end },
        { N, "fly", nil }, { N, "flyFor", nil }, { N, "ride", BUNTHEN }, { N, "rideFor", FOR },
        { N, "plan", { { goal = { key = KEY, kind = "flight", before = FOR, flightFor = FOR }, point = FLIGHTS[TB] }, target } },
        { FS, "current", { forKey = FOR, from = TB, to = GAD, at = GetTime(), stepAt = GetTime(), sec = 400 } }, { FS, "last", nil }, { FS, "cand", nil },
        { ns.going, "stand", ns.going.STILL } }, 1)
end

ns:Register("test", "flight legs: the druids' flight to Thunder Bluff keeps the flight from there (1 Jan, 01:35)", function(t)
    local FS, N, TP = ns.flightStep, ns.nav, ns.travelPromise
    inMoonglade(function(w)
        t:eq((w.step() or {}).key, KEY, "in Moonglade: the flight step is made")
        w.take("Thunder Bluff")
        t:ok(N.trip and N.trip.key == FOR and N.trip.why == "ride", "off with Bunthen: the step it's for is held")
        t:eq(FS.First({ { key = FOR }, { key = KEY, flightFor = FOR } }, FOR, N.trip and N.trip.why), KEY, "and its flight still goes first")
        t:eq((w.step() or {}).key, KEY, "in the air the flight step is still made")
        t:ok(TP.went and TP.went.key == KEY, "and you've gone for it")
        t:ok(not table.concat(w.log, "\n"):find("isn't held first", 1, true), "nothing is let go")
        w.land(FLIGHTS[TB])
        local g = w.step()
        t:eq(g and g.key, KEY, "landed: there at once, with no wait to settle")
        t:eq(g and ns.transit.Text(g.fly, 0), "Talk to the flight master: fly to " .. GAD, "and the arrow there says what to do")
        t:eq(ns.nav.ArrowWay(g or {}, { kind = "fly", from = TB, to = GAD, point = FLIGHTS[TB] }, nil), nil, "the step itself is where it leads")
        w.take(GAD, TB)
        t:ok(N.trip and N.trip.key == FOR and N.trip.why == "flight", "the real flight taken: held as its flight")
        t:ok(w.step() == nil and TP.went == nil, "and the flight step is done")
    end)
end)

ns:Register("test", "flight legs: a flight somewhere else, or another choice on the way, still lets go", function(t)
    local FS, N = ns.flightStep, ns.nav
    inMoonglade(function(w)
        w.step(); N.ride = nil
        w.take(ORG, "Moonglade")
        t:ok(N.trip == nil and FS.current == nil and w.step() == nil, "to Orgrimmar: nothing held, no flight step")
        t:ok(table.concat(w.log, "\n"):find("you flew to Orgrimmar, Durotar, not Gadgetzan, Tanaris as the flight step had it", 1, true) ~= nil, "and the log says it")
    end)
    inMoonglade(function(w)
        w.step(); w.take("Thunder Bluff"); w.step(); w.land(FLIGHTS[TB]); w.step()
        w.take(ORG, TB)
        t:ok(N.trip == nil and ns.db.nav.trip == nil and w.step() == nil, "carried there, then elsewhere: the hold of the first leg goes too")
    end)
    inMoonglade(function(w)
        w.step(); w.take("Thunder Bluff")
        with(ns.loginPromise, "ChoiceKey", function() return "another" end, function() t:eq(w.step(), nil, "another pick in the air: the flight step goes") end)
    end)
    inMoonglade(function(w)
        w.step(); N.rideFor = "bank"
        w.take("Thunder Bluff")
        t:ok(N.trip and N.trip.key == "bank" and w.step() == nil, "on your way to another step there: that one is held, not the flight's")
    end)
end)

ns:Register("test", "flight legs: a reload in the air, and a ride or a first flight with no flight step yet", function(t)
    local FS, N, TP = ns.flightStep, ns.nav, ns.travelPromise
    inMoonglade(function(w)
        w.step(); w.take("Thunder Bluff")
        FS.current, TP.went = nil, nil   -- (only the trip and the hold are saved)
        t:eq((w.step() or {}).key, KEY, "reloaded in the air: the flight step is made from the trip")
        t:ok(TP.went and TP.went.key == KEY, "gone for, as before")
        w.land(FLIGHTS[TB])
        t:eq((w.step() or {}).key, KEY, "and there on landing")
    end)
    inMoonglade(function(w)
        FS.current = nil
        w.take("Thunder Bluff")
        t:ok(N.trip and N.trip.key == FOR and N.trip.why == "ride", "no flight step up yet: the step the arrow led to him for is held")
    end)
    inMoonglade(function(w)
        FS.current, N.ride = nil, nil
        N.fly, N.flyFor = { from = TB, to = GAD }, FOR
        w.take(TB, ORG)
        t:ok(N.trip and N.trip.key == FOR and N.trip.why == "ride", "a first flight to where the arrow's flight begins: held")
        N.trip = nil
        w.take(ORG, TB)
        t:eq(N.trip, nil, "a flight elsewhere: not")
    end)
end)
