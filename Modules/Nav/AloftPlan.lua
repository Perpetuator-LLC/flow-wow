-------------------------------------------------------------------------------
-- Flow - Nav/AloftPlan.lua (0.35.1016; zeppelins, boats and a guessed landing: 0.35.1033)
-- On a flight, a zeppelin or a boat, the route is planned once from where
-- you'll arrive, and held.
--
-- "My Flow route seems to update while I'm flying. I want it to understand it
-- should not keep updating the route as I fly, but jump to where I will be, do
-- the routing from there, and hold until I get there."
--
-- Before: the planner ran every 8 s on a flight (you move 30+ yards a second),
-- each time from the spot in the air you were over: the cut to the nearest steps,
-- "this zone first" and the yards all changed under you, and the Flow Tracker's
-- order with them (13 Dec: four plans from Crossroads to Thunder Bluff, 22:13 to
-- 22:14, 15 visits each, the steps behind the first one moving).
--
-- Now, when a flight begins and Flow knows where it lands (the flight map's
-- choice, or the ride you took), the route is planned once from that flight
-- master's spot, and not again until you land. The plan's records (the first
-- step's change, broken promises) are from the landing too, never from the air.
-- The Flow Tracker says "After you land at Thunder Bluff". On landing (or on the
-- ground again by any means) it plans once more from where you stand, the step
-- the flight was for kept first as before (N.Commit, FlightStep.lua).
-- A flight whose landing the game didn't say (a /reload in the air before 0.35.1016's
-- trip was saved, a ride Flow doesn't know) takes the flight the arrow led you to
-- as its guess ("Flow's guess"); with none, the plan from before you took off is
-- held ("On a flight: route held until you land").
--
-- Zeppelins and boats (0.35.1033): the game has no "aboard" (no UnitOnTaxi); you
-- stand on deck. What tells it: you are carried (your spot moves while you aren't
-- moving yourself, AP.Carried) near a crossing's boarding place Flow knows
-- (Crossings.lua C.List), for AP.LEFT_SECS in a row, AP.LEFT_YARDS on and away from
-- that place: it has really left (AP.RunStep, 26.52.41; one such second was enough, and a jump off a ledge
-- by Ratchet's dock was one). Then the route is planned once from the other end and
-- held until you stand still at it (or it's been AP.RIDE_MAX). Whether the game
-- reports "not moving" while a ship carries you on Forever isn't known yet: the
-- diagnostics' "on a flight" section counts the carried seconds and where, so the
-- next snapshot after a crossing says.
-------------------------------------------------------------------------------
local _, ns = ...
local AP = {}
ns.aloftPlan = AP

AP.state = nil   -- { trip = what's planned for, planned = true once planned, to, held, guess, kind }
AP.aboard = nil  -- { key, to = name, spot = { cont, wx, wy, map }, at = GetTime(), still = seconds standing still }
AP.carry = { n = 0, near = 0, last = nil }   -- carried seconds this session, of them by a crossing; the last one's words

AP.CARRY_MIN, AP.CARRY_MAX = 3, 80   -- yards a second you're carried at (slower: drift; faster: a teleport)
AP.BOARD_NEAR = 500                  -- yards from a crossing's boarding place that count as aboard it once carried
AP.LEFT_SECS, AP.LEFT_YARDS = 5, 60  -- carried this long and this far, away from the boarding place: it has left
AP.GAP = 3                           -- seconds between two looks: longer (a loading screen, a freeze) tells nothing
AP.CHOSEN_WAIT = 30                  -- seconds after you choose a flight that what carries you is the flight, not a boat
AP.runs = {}                         -- the last times you were carried, for the diagnostics (AP.KEEP_RUNS)
AP.KEEP_RUNS = 8
AP.ARRIVED = 300                     -- yards from where it lands: standing still here, you've arrived
AP.STILL_ARRIVED, AP.STILL_OFF = 5, 30   -- seconds still at the landing (arrived), or anywhere else (got off)
AP.RIDE_MAX = 900                    -- seconds a crossing may take

local dist = ns.api.Dist

-- Pure: the spot a trip arrives at, or nil. trip: N.taxiTrip or a crossing's AP.aboard (with its own spot);
-- flights: ns.db.flights (name -> { cont, wx, wy, map, x, y }); guess: a flight master's name to use when
-- the trip doesn't say where (the arrow's flight). -> spot, guessed
function AP.Landing(trip, flights, guess)
    if type(trip) ~= "table" then return nil end
    if type(trip.spot) == "table" and trip.spot.wx then return trip.spot, false end
    if type(flights) ~= "table" then return nil end
    local name, guessed = trip.to, false
    if not name and guess then name, guessed = guess, true end
    local n = name and flights[name]
    if type(n) ~= "table" or not (n.cont and n.wx and n.wy) then return nil end
    return { cont = n.cont, wx = n.wx, wy = n.wy, map = n.map, x = n.x, y = n.y, landing = name }, guessed
end

-- Pure: what the planner does now. onTaxi: carried (a flight, or aboard a crossing); trip: what carries you;
-- flights; state: AP.state; hasPlan: a plan is there already; guess: see AP.Landing. Returns mode, spot, state:
--   nil: on the ground, plan as always (and the state is dropped);
--   "landing": plan once now, from spot (where it arrives);
--   "hold": don't plan (planned already for this trip, or the landing isn't known and a plan is there);
--   "here": the landing isn't known and there's no plan at all: plan once from where you are.
function AP.Mode(onTaxi, trip, flights, state, hasPlan, guess)
    if not onTaxi or type(trip) ~= "table" then return nil, nil, nil end
    if not (state and state.trip == trip) then state = { trip = trip, kind = trip.spot and "crossing" or "flight" } end
    if state.planned then return "hold", nil, state end
    local spot, guessed = AP.Landing(trip, flights, guess)
    state.planned = true
    state.to = spot and (spot.landing or trip.to) or nil
    state.guess = guessed or nil
    if spot then return "landing", spot, state end
    state.held = true
    if hasPlan then return "hold", nil, state end
    return "here", nil, state
end

-- Pure: are you carried? a, b: your spots a second or so apart ({ cont, wx, wy }); dt: seconds between;
-- moving: you move yourself (IsPlayerMoving); falling: in the air (IsFalling).
function AP.Carried(a, b, dt, moving, falling)
    if moving or falling or not (a and b and a.wx and b.wx and a.cont == b.cont) or not dt or dt <= 0 or dt > AP.GAP then return false end
    local speed = dist(a.wx, a.wy, b.wx, b.wy) / dt
    return speed >= AP.CARRY_MIN and speed <= AP.CARRY_MAX
end

-- Pure (26.52.42): what says it isn't a boat or zeppelin that carries you, or nil. onTaxi: the game says you're on a
-- flight; trip: N.taxiTrip; control: you have control of yourself (a flight takes it, a boat doesn't).
-- The game can say "on a flight" late: at Ratchet, whose flight master stands by the dock, the first seconds of the
-- flight to Thunder Bluff were taken for the boat to Booty Bay. The flight you chose is known from the click.
function AP.NotAboard(onTaxi, trip, now, control)
    if onTaxi then return "flight" end
    if type(trip) == "table" and type(trip.start) == "number" and now >= trip.start and now - trip.start < AP.CHOSEN_WAIT then return "chosen" end
    if control == false then return "control" end
    return nil
end

-- Pure: the crossing whose boarding place you're by, and where it lands. list: C.List(); p: you.
-- -> { key, to = name, spot } or nil
function AP.BoardOf(list, p, near)
    if not (p and p.wx) then return nil end
    local best, bestD
    for _, e in ipairs(list or {}) do
        for _, side in ipairs({ "a", "b" }) do
            local s, o = e[side], e[side == "a" and "b" or "a"]
            if s and o and s.cont == p.cont and s.wx then
                local d = dist(p.wx, p.wy, s.wx, s.wy)
                if d <= (near or AP.BOARD_NEAR) and (not bestD or d < bestD) then
                    local def = e.cr and e.cr[side == "a" and "b" or "a"] or {}
                    best, bestD = { key = e.key, to = def.name or e.key, spot = { cont = o.cont, wx = o.wx, wy = o.wy, map = o.map, landing = def.name },
                                    board = { cont = s.cont, wx = s.wx, wy = s.wy } }, d
                end
            end
        end
    end
    return best
end

-- Pure (26.52.41): a second of being carried, added to the run of them (nil: the first). a, b: your spots before and
-- after; dt: seconds between; by: AP.BoardOf(a) for a run's first second. -> the run
function AP.RunStep(run, a, b, dt, by, now)
    run = run or { at = now, from = a, by = by, secs = 0, yards = 0, top = 0 }
    local yd = dist(a.wx, a.wy, b.wx, b.wy)
    run.secs, run.yards, run.top = run.secs + dt, run.yards + yd, math.max(run.top, yd / dt)
    run.on = dist(run.from.wx, run.from.wy, b.wx, b.wy)
    local s = run.by and run.by.board
    run.away = s and dist(b.wx, b.wy, s.wx, s.wy) - dist(run.from.wx, run.from.wy, s.wx, s.wy) or 0
    return run
end
-- Pure: has the crossing left with you on it?
function AP.HasLeft(run)
    return run ~= nil and run.by ~= nil and run.secs >= AP.LEFT_SECS and run.on >= AP.LEFT_YARDS and run.away >= AP.LEFT_YARDS / 2
end
-- Pure: a run in words: what tells a boat from a false guess.
function AP.RunText(run)
    return string.format("carried %d s, %d yd (fastest %.0f yd/s), %s%s", math.floor(run.secs + 0.5), math.floor(run.yards + 0.5), run.top,
        run.by and string.format("by the %s boarding place, %d yd further from it", run.by.key, math.floor(run.away + 0.5)) or "by no crossing",
        run.left and ": it had left" or run.by and ": not taken for the crossing" or "")
end

-- Pure: is a crossing over? ab: AP.aboard; p: you; now: GetTime(). -> "arrived", "off", "long" or nil.
function AP.CrossingOver(ab, p, now)
    if type(ab) ~= "table" then return nil end
    if now - (ab.at or now) > AP.RIDE_MAX then return "long" end
    local s = ab.spot
    local atLand = p and p.wx and s and s.cont == p.cont and dist(p.wx, p.wy, s.wx, s.wy) <= AP.ARRIVED
    if atLand and (ab.still or 0) >= AP.STILL_ARRIVED then return "arrived" end
    if (ab.still or 0) >= AP.STILL_OFF then return "off" end
    return nil
end

-- Once a second: carried by a crossing?
local lastP, lastAt, run
local wasMoving, wasFalling = false, false
local function runOver()
    if not run then return end
    run.when = date and date("%H:%M:%S") or "?"
    table.insert(AP.runs, 1, run)
    AP.runs[AP.KEEP_RUNS + 1] = nil
    ns:Log("nav", AP.RunText(run))
    run = nil
end
function AP.Tick()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    local now = GetTime()
    if not (p and p.wx) then return end
    local onTaxi = UnitOnTaxi and ns.rotation and ns.rotation.Yes(UnitOnTaxi("player"), false)
    local moving = IsPlayerMoving and ns.rotation and ns.rotation.Yes(IsPlayerMoving(), false)
    local falling = IsFalling and ns.rotation and ns.rotation.Yes(IsFalling(), false)
    -- (26.52.41) Nor were you moving or falling as the second began: running up and stopping, or landing from a
    -- jump, moved you that second too.
    local before, dt = lastP, lastAt and now - lastAt
    local control = HasFullControl == nil or not ns.rotation or ns.rotation.Yes(HasFullControl(), true)
    local other = AP.NotAboard(onTaxi, N.taxiTrip, now, control)
    if onTaxi and N.taxiTrip and N.taxiTrip.start and not N.taxiTrip.partial and N.taxiTrip ~= AP.lateOf then
        AP.lateOf = N.taxiTrip   -- (once a flight, for the log: how late the game says so)
        ns:Log("nav", string.format("the game says you're on a flight %.0f s after it was chosen", now - N.taxiTrip.start))
    end
    if AP.aboard and (other == "flight" or other == "chosen") then
        ns:Log("nav", string.format("crossing to %s: no, you're on a flight", tostring(AP.aboard.to)))
        AP.aboard = nil
    end
    local carried = not other and AP.Carried(before, p, dt, moving or wasMoving, falling or wasFalling)
    wasMoving, wasFalling = moving, falling
    lastP, lastAt = { cont = p.cont, wx = p.wx, wy = p.wy }, now
    local C = ns.crossings
    local by
    if carried then
        if not run then by = C and C.List and AP.BoardOf(C.List(), before) or nil else by = run.by end
        run = AP.RunStep(run, before, p, dt, by, now)
        if AP.HasLeft(run) then run.left = true end
    else
        runOver()
    end
    if carried then
        AP.carry.n = AP.carry.n + 1
        if by then AP.carry.near = AP.carry.near + 1 end
        AP.carry.last = string.format("%s, %s", date and date("%H:%M:%S") or "?", by and ("by the " .. by.key .. " boarding place") or "by no crossing")
    end
    local ab = AP.aboard
    if ab then
        ab.still = carried and 0 or (ab.still or 0) + 1
        local over = AP.CrossingOver(ab, p, now)
        if over then
            AP.aboard = nil
            ns:Log("nav", string.format("crossing to %s: %s", tostring(ab.to),
                over == "arrived" and "arrived" or over == "off" and "you got off (or it stopped) elsewhere" or "longer than a crossing takes"))
        end
    elseif by and run and run.left then
        AP.aboard = { key = by.key, to = by.to, spot = by.spot, at = now, still = 0 }
        ns:Log("nav", string.format("aboard the %s crossing (%s): the route is planned from %s", by.key, AP.RunText(run), tostring(by.to)))
    end
end

-- Called by Nav's choose before it would plan. p: where you are. Returns the spot to plan from
-- (nil: don't plan now), and whether it's a trip's (its records aren't yours on the ground).
-- onTaxi: tests pass it (nil: the game says); aboard: tests pass it (nil: AP.aboard).
function AP.Before(p, hasPlan, onTaxi, aboard)
    local N = ns.nav
    if onTaxi == nil then onTaxi = UnitOnTaxi and ns.rotation and ns.rotation.Yes(UnitOnTaxi("player"), false) or false end
    if aboard == nil then aboard = AP.aboard end
    local trip, carried = N and N.taxiTrip, onTaxi
    if not onTaxi and aboard then trip, carried = aboard, true end
    local guess = N and N.fly and N.fly.to or nil
    local mode, spot, state = AP.Mode(carried, trip, ns.db and ns.db.flights, AP.state, hasPlan, guess)
    local was = AP.state
    AP.state = state
    if was and not state and N then
        -- On the ground again: one plan from where you stand.
        N.planDirty = true
        ns:Log("nav", string.format("%s over: the route is planned again from where you are", was.kind == "crossing" and "crossing" or "flight"))
    end
    if mode == nil then return p, false end
    if mode == "hold" then return nil, true end
    if mode == "landing" then
        ns:Log("nav", string.format("on a %s to %s%s: the route is planned once from there and held until you arrive",
            state.kind == "crossing" and "crossing" or "flight", tostring(state.to), state.guess and " (Flow's guess: the flight the arrow led you to)" or ""))
        return spot, true
    end
    ns:Log("nav", "on a flight Flow can't tell the landing of: the route is held as it was until you land")
    return p, true
end

-- The Flow Tracker's words while the route is a trip's, or nil.
function AP.Heading()
    local s = AP.state
    if not s then return nil end
    if s.to then
        if s.kind == "crossing" then return "After you arrive at " .. s.to end
        return "After you land at " .. s.to .. (s.guess and " (Flow's guess)" or "")
    end
    return "On a flight: route held until you land"
end

-- What the diagnostics say of it.
function AP.Lines()
    local s = AP.state
    local out = { s and ("Flow: on a flight or crossing: " .. (AP.Heading() or "?") .. (s.to and " (planned once from there, held)" or ""))
        or "Flow: on a flight or crossing: no (the route plans from where you are)" }
    -- (0.35.1033) Does the game say you're standing still while a ship carries you? Carried seconds tell.
    out[#out + 1] = string.format("  carried while not moving yourself this session: %d s, %d of them by a crossing's boarding place (aboard it); last: %s%s",
        AP.carry.n, AP.carry.near, AP.carry.last or "never",
        AP.aboard and string.format("; aboard now: %s to %s", tostring(AP.aboard.key), tostring(AP.aboard.to)) or "")
    out[#out + 1] = "  (0 after a zeppelin or boat ride: the game says you move while carried, and crossings plan from where you are)"
    for _, r in ipairs(AP.runs) do out[#out + 1] = "  " .. tostring(r.when) .. "  " .. AP.RunText(r) end
    return out
end

ns:OnLoad(function()
    if ns.perf and ns.perf.Every then ns.perf.Every(1, "aloft: aboard a crossing (1/s)", AP.Tick, { outside = true }) end
end)
