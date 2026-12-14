-------------------------------------------------------------------------------
-- Flow - Nav/AloftPlan.lua (0.35.1016)
-- On a flight, the route is planned once from where you'll land, and held.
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
-- A flight whose landing Flow doesn't know keeps the plan from before you took
-- off, and the Flow Tracker says "On a flight: route held until you land".
--
-- Zeppelins and boats aren't covered: the game says nothing of your being aboard
-- one (no UnitOnTaxi), you walk on deck, so Flow can't tell a crossing from a
-- walk by the dock until you arrive.
-------------------------------------------------------------------------------
local _, ns = ...
local AP = {}
ns.aloftPlan = AP

AP.state = nil   -- { trip = the N.taxiTrip planned for, planned = true once planned, to, held }

-- Pure: the spot a flight lands at, or nil. trip: N.taxiTrip; flights: ns.db.flights (name -> { cont, wx, wy, map, x, y }).
function AP.Landing(trip, flights)
    if type(trip) ~= "table" or not trip.to or type(flights) ~= "table" then return nil end
    local n = flights[trip.to]
    if type(n) ~= "table" or not (n.cont and n.wx and n.wy) then return nil end
    return { cont = n.cont, wx = n.wx, wy = n.wy, map = n.map, x = n.x, y = n.y, landing = trip.to }
end

-- Pure: what the planner does now. onTaxi: in the air; trip: N.taxiTrip; flights; state: AP.state;
-- hasPlan: a plan is there already. Returns mode, spot, state:
--   nil: on the ground, plan as always (and the state is dropped);
--   "landing": plan once now, from spot (the landing);
--   "hold": don't plan (planned already for this flight, or the landing isn't known and a plan is there);
--   "here": the landing isn't known and there's no plan at all: plan once from where you are.
function AP.Mode(onTaxi, trip, flights, state, hasPlan)
    if not onTaxi or type(trip) ~= "table" then return nil, nil, nil end
    if not (state and state.trip == trip) then state = { trip = trip } end
    if state.planned then return "hold", nil, state end
    local spot = AP.Landing(trip, flights)
    state.planned, state.to = true, spot and trip.to or nil
    if spot then return "landing", spot, state end
    state.held = true
    if hasPlan then return "hold", nil, state end
    return "here", nil, state
end

-- Called by Nav's choose before it would plan. p: where you are. Returns the spot to plan from
-- (nil: don't plan now), and whether it's a flight's (its records aren't yours on the ground).
function AP.Before(p, hasPlan, onTaxi)   -- (onTaxi: tests pass it; nil: the game says)
    local N = ns.nav
    if onTaxi == nil then onTaxi = UnitOnTaxi and ns.rotation and ns.rotation.Yes(UnitOnTaxi("player"), false) or false end
    local mode, spot, state = AP.Mode(onTaxi, N and N.taxiTrip, ns.db and ns.db.flights, AP.state, hasPlan)
    local was = AP.state
    AP.state = state
    if was and not state and N then
        -- On the ground again: one plan from where you stand.
        N.planDirty = true
        ns:Log("nav", "flight over: the route is planned again from where you landed")
    end
    if mode == nil then return p, false end
    if mode == "hold" then return nil, true end
    if mode == "landing" then
        ns:Log("nav", string.format("on a flight to %s: the route is planned once from there and held until you land", tostring(state.to)))
        return spot, true
    end
    ns:Log("nav", "on a flight Flow can't tell the landing of: the route is held as it was until you land")
    return p, true
end

-- The Flow Tracker's words while the route is a flight's, or nil.
function AP.Heading()
    local s = AP.state
    if not s then return nil end
    if s.to then return "After you land at " .. s.to end
    return "On a flight: route held until you land"
end

-- What the diagnostics say of it.
function AP.Lines()
    local s = AP.state
    if not s then return { "Flow: on a flight: no (the route plans from where you are)" } end
    return { "Flow: on a flight: " .. (AP.Heading() or "?") .. (s.to and " (planned once from the landing, held)" or "") }
end
