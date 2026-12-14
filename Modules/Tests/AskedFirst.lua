-- Self-tests for 0.35.954 (the diagnostics of 13 Dec 2026, 12:27 on 0.35.951, a new character in a party):
--   * "the route was asked to start with one step (arrived) and started with another" x125: the check's
--     fault. The plan shown was the party's shared route; the planner had put the asked step first.
--   * the arrow's way still flipped at a trail's end and at a way in: both went by ARRIVED yards exactly.
-- Same harness as Modules/Tests.lua; nothing saved is touched.

local _, ns = ...

ns:Register("test", "route: the planner is blamed for an asked-for first step only when it didn't put it first (0.35.954)", function(t)
    local RW, N = ns.routeWatch, ns.nav
    t:ok(RW.PlannerIgnored, "the rule is there")
    if not RW.PlannerIgnored then return end
    t:eq(RW.PlannerIgnored(1, false), false, "it was step 1 of the planner's plan: the planner did as asked")
    t:eq(RW.PlannerIgnored(3, false), true, "step 3: ignored")
    t:eq(RW.PlannerIgnored(false, false), true, "not on the plan at all: ignored")
    t:eq(RW.PlannerIgnored(nil, false), true, "not known where it went: still said (as before)")
    t:eq(RW.PlannerIgnored(3, true), false, "your party's shared route: the planner wasn't asked")
    t:eq(RW.PlannerIgnored(nil, true), false, "whatever is known")
    -- What was asked first is forgotten when asked to (the shared route does).
    local forced = RW.forced
    RW.Forced("some:step", "arrived")
    t:ok(RW.forced and RW.forced.key == "some:step", "asked first: kept")
    RW.Forced(nil)
    t:eq(RW.forced, nil, "a shared plan: nothing is asked of it")
    RW.forced = forced
    t:ok(N.planShared == nil or type(N.planShared) == "boolean", "Nav says whether the plan shown is the party's")
end)

ns:Register("test", "arrow: at a way in and at a trail's end the arrow has some give (0.35.954)", function(t)
    local N = ns.nav
    t:ok(N.PastEntrance and N.ENTRANCE_OUT, "the rule is there")
    if not N.PastEntrance then return end
    t:eq(N.PastEntrance(false, 30, 12, 60), false, "30 yd from the way in: lead to it")
    t:eq(N.PastEntrance(false, 11, 12, 60), true, "at it: straight on to the step")
    t:eq(N.PastEntrance(true, 13, 12, 60), true, "a step back: still straight on (it swapped here)")
    t:eq(N.PastEntrance(true, 59, 12, 60), true, "well inside: straight on")
    t:eq(N.PastEntrance(true, 61, 12, 60), false, "away from it again: the way in once more")
    t:ok(N.ENTRANCE_OUT >= 40, "the give is wide enough for a doorway and a room: " .. tostring(N.ENTRANCE_OUT))
    t:eq(N.PastEntrance(false, 5), true, "(with Flow's own numbers too)")
end)
