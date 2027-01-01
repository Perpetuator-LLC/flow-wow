-------------------------------------------------------------------------------
-- Flow - Nav/RouteSettle.lua
-- The route shows a step only once it has settled on it, and keeps a costly one (0.35.852).
--
-- "Flow told me to go to the flight master and fly to Thunder Bluff. I went, clicked the flight
-- master, nearly took the flight, and right then it sent me to Sceptre of Light nearby. Had I flown,
-- it would have told me to fly back. I'd rather not be shown what to do until we know we've settled."
-- (Desolace, level 32 to 33.)
--
-- What let it happen: once the flight step went first, the step it was for (the Thunder Bluff turn-in)
-- was read again from whatever the planner put second, and nothing kept that second place: the
-- 15% / 200 yd rule (P.KeepFirst), the minute's settling and "arrived" all guard the first step only,
-- which was the flight. "Finish this zone first" and "this hub's quests before you leave" put any
-- step of the zone you stand in ahead of Thunder Bluff, so a quest near the flight master took the
-- flight's place, and the flight step left the route. Nor was it a broken promise: the flight step was
-- gone from the route, so RouteWatch never counted it.
--
-- Now, for every kind of travel step (a flight, a zeppelin or boat) and any costly first step:
--   * A travel step keeps the step it's for: that step comes straight after it (Planner.lua OPT.after),
--     and the flight step's target is the step it was made for while it leads the route (FS.Target).
--   * Replacing a costly first step (a flight, a crossing, your hearthstone, a dungeon, a long walk out
--     of the zone) must save much more: RS.COSTLY_FRAC and RS.COSTLY_YARDS, not 15% and 200 yd.
--   * Frozen: while the flight map is open, you're talking to the step's NPC, or you stand at a travel
--     step's flight master or tower, the step stays first. Only your own pick changes it. (26.52.66: and, while
--     you only stand there, a finished quest to hand in beside it: Beside.lua. Talking, or the map open: nothing.)
--   * Settling: a new first step the planner prefers is shown only once it has won RS.CONFIRM_PLANS
--     plans in a row, or kept winning RS.CONFIRM_SECS: a step that wins once and loses again never shows.
--   * Also here: a step near you that a travel step put off is named on the travel step's card ("Also
--     here: Sceptre of Light, 120 yd"), instead of switching.
--   * A travel step that lost its step while you'd walked to it is a broken promise (theme "travel").
-------------------------------------------------------------------------------

local _, ns = ...
local RS = {}
ns.routeSettle = RS

RS.CONFIRM_PLANS = 3   -- a new first step shows once it has won this many plans in a row...
RS.CONFIRM_SECS = 20   -- ...or kept winning (two plans at least) this long
RS.PLAN_GAP = 1        -- seconds: plans closer than this (a burst of changes) count as one
RS.FREEZE_YARDS = 40   -- this near a travel step's flight master or tower, it's frozen
RS.AT_IT = "you're at it"   -- (why it's frozen, when that's only where you stand: Beside.lua lets finished hand-ins there go first)
RS.LONG_WALK = 1500    -- yards: a first step this far off, in another zone, is a long walk out of the zone
RS.ALSO_YARDS = 600    -- a step this near you, put off by a travel step, is named on its card

local dist = ns.api.Dist


-- Pure: what makes a first step costly to start, or nil. goal: the step; yards: you to it; travel:
-- { fly = the arrow leads to a flight master for it, jump = "hearth" | ... the arrow's cast for it };
-- otherZone: its spot is in another zone than yours.
function RS.Costly(goal, yards, travel, otherZone)
    if type(goal) ~= "table" then return nil end
    local key = tostring(goal.key or "")
    if goal.kind == "flight" or key:find("^fly:") then return "a flight" end
    if key:find("^ride:") or key:find("^cross:") or key:find("^tour:") or goal.crossing then return "a crossing" end
    travel = travel or {}
    if travel.jump == "hearth" then return "your hearthstone" end
    if travel.fly then return "a flight" end
    if travel.jump then return "a cast" end
    if goal.dungeonStep then return "a dungeon" end
    if otherZone and type(yards) == "number" and yards >= RS.LONG_WALK then return "a long walk out of the zone" end
    return nil
end

-- From Nav.lua choose(): what makes the plan's first step costly now. e: the plan's first entry
-- ({ goal, point }); p: you.
function RS.CostlyNow(e, p)
    local N = ns.nav
    if not (type(e) == "table" and e.goal and N) then return nil end
    local key = e.goal.key
    local pt = e.point
    local yards, otherZone
    if type(p) == "table" and type(pt) == "table" and p.wx and pt.wx and p.cont == pt.cont then
        yards = dist(p.wx, p.wy, pt.wx, pt.wy)
        if N.ZoneOf and pt.map and p.map then otherZone = N.ZoneOf(pt.map) ~= N.ZoneOf(p.map) end
    end
    local travel = { fly = (N.fly and N.flyFor == key) or nil, jump = (N.jump and N.jumpFor == key) and N.jump.kind or nil }
    return RS.Costly(e.goal, yards, travel, otherZone)
end

-- (0.35.853) Pure: may a travel step for `key` go up now? cand: { key, since, v } (the candidate so far);
-- v: the plan's number (N.planVersion); pending: RS.pending. Ready once `key` has led the route for
-- RS.TRAVEL_SETTLE seconds, a later plan still has it, and no other step is waiting to settle in its place.
RS.TRAVEL_SETTLE = 8
function RS.TravelReady(cand, key, now, v, pending)
    if not key then return false, nil end
    if not (type(cand) == "table" and cand.key == key) then return false, { key = key, since = now or 0, v = v or 0 } end
    local ready = (now or 0) - (cand.since or 0) >= RS.TRAVEL_SETTLE and (v or 0) > (cand.v or 0)
        and not (type(pending) == "table" and pending.key ~= key)
    return ready, cand
end

-- Pure: settling. pending: { key, since, plans, at } (nil: none); key: the step the planner would put
-- first instead of the one shown (nil: none this plan). -> allowed (show it now), pending (to keep).
function RS.Confirm(pending, key, now, plans, secs)
    if not key then return false, nil end
    now = now or 0
    if not (type(pending) == "table" and pending.key == key) then
        pending = { key = key, since = now, plans = 1, at = now }
    elseif now - (pending.at or 0) >= RS.PLAN_GAP then
        pending.plans, pending.at = pending.plans + 1, now
    end
    local ok = pending.plans >= (plans or RS.CONFIRM_PLANS)
        or (pending.plans >= 2 and now - (pending.since or now) >= (secs or RS.CONFIRM_SECS))
    if ok then return true, nil end
    return false, pending
end
-- The route's own plan asks this (Nav.lua choose(), as OPT.challenger in Planner.lua): may `key` take
-- over the first step now? nil: no challenger this plan (the one shown won), so the count starts again.
RS.pending = nil
function RS.Challenger(key, now)
    local ok, pending = RS.Confirm(RS.pending, key, now or (GetTime and GetTime()) or 0)
    if key and not ok and not (RS.pending and RS.pending.key == key) then
        ns:Log("nav", string.format("settling: %s would go first; shown once it wins %d plans or %d s", tostring(key), RS.CONFIRM_PLANS, RS.CONFIRM_SECS))
    elseif key and ok then
        ns:Log("nav", string.format("settling: %s settled, it goes first", tostring(key)))
    end
    RS.pending = pending
    return ok, pending and pending.plans or nil
end

-------------------------------------------------------------------------------
-- Frozen: the last moment before you commit
-------------------------------------------------------------------------------
RS.ui = RS.ui or { taxi = false, talking = nil }
local function npcName()
    if not UnitName then return nil end
    local ok, name = pcall(UnitName, "npc")
    if not ok then return nil end
    name = ns.api.Safe(name)
    return type(name) == "string" and name or nil
end
ns:On("TAXIMAP_OPENED", function() RS.ui.taxi = true; RS.ui.talking = npcName() or RS.ui.talking end)
ns:On("TAXIMAP_CLOSED", function() RS.ui.taxi = false end)
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW" }) do
    ns:On(ev, function() RS.ui.talking = npcName() end)
end
for _, ev in ipairs({ "GOSSIP_CLOSED", "QUEST_FINISHED", "MERCHANT_CLOSED" }) do
    ns:On(ev, function() if not RS.ui.taxi then RS.ui.talking = nil end end)
end

-- (26.53.157) A step you do where you stand isn't one to stand at (RouteWatch.lua RW.InPlace), but while you're casting it, it stays.
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit == "player" then RS.ui.casting = ns.api.SpellInfo and ns.api.SpellInfo(ns.api.Safe(spellID) or 0) or nil end
end)
ns:On("UNIT_SPELLCAST_STOP", function(unit) if unit == "player" then RS.ui.casting = nil end end)
-- Pure: is this spell what the step is done with?
function RS.CastsIt(goal, spell)
    if not spell then return false end
    local c = goal.cast
    if type(c) == "table" then return spell == (c.kind == "hearth" and "Hearthstone" or c.spell) end
    return goal.recipe == spell
end

-- Pure: why the step first now can't change, or nil. goal, point: the step and its spot; p: you
-- ({ cont, wx, wy }); ui: { taxi, talking, casting }.
function RS.Frozen(goal, point, p, ui)
    if type(goal) ~= "table" then return nil end
    ui = ui or {}
    if RS.CastsIt(goal, ui.casting) then return "you're casting it" end
    local travel = (ns.planner and ns.planner.LeadsTo(goal) ~= nil) or goal.kind == "flight"
    if travel and ui.taxi and (goal.kind == "flight" or tostring(goal.key or ""):find("^fly:")) then return "the flight map is open" end
    if ui.talking then
        for _, n in ipairs(goal.npcs or {}) do
            if n == ui.talking then return "you're talking to " .. tostring(n) end
        end
    end
    if travel and not ns.routeWatch.InPlace(goal) and type(p) == "table" and type(point) == "table" and p.wx and point.wx and p.cont == point.cont
        and dist(p.wx, p.wy, point.wx, point.wy) <= RS.FREEZE_YARDS then
        return RS.AT_IT
    end
    return nil
end
-- From N:Options: the step first now, if it's frozen. present: the route's keys; p: you.
function RS.FrozenKey(present, p)
    local N = ns.nav
    local c = N and N.current
    if not (c and c.goal and c.goal.key and present and present[c.goal.key]) then RS.frozen = nil return nil end
    local why = RS.Frozen(c.goal, c.point, p, RS.ui)
    if why ~= (RS.frozen and RS.frozen.why) then
        if why then ns:Log("nav", string.format("frozen: %s stays first (%s)", tostring(c.goal.text or c.goal.key), why)) end
    end
    RS.frozen = why and { key = c.goal.key, why = why } or nil
    return why and c.goal.key or nil
end

-- Pure: the card's line for a step near you that a travel step put off. also: { text, yards }.
function RS.AlsoWords(also)
    if type(also) ~= "table" or not also.text then return nil end
    return string.format("Also here: %s, %d yd from you. The route keeps your trip; pick it in the Flow Router to do it first.",
        tostring(also.text), math.floor((also.yards or 0) + 0.5))
end

-- The diagnostics' lines (Diag.lua, "--- route settling").
function RS.Lines()
    local out = { string.format("Flow: route settling: a new first step shows after %d plans or %d s; a costly one (a flight, a crossing, "
        .. "your hearthstone, a dungeon, a long walk out of the zone) is replaced only to save %d%% and %d yd", RS.CONFIRM_PLANS, RS.CONFIRM_SECS,
        math.floor((ns.planner and ns.planner.COSTLY_FRAC or 0) * 100 + 0.5), ns.planner and ns.planner.COSTLY_YARDS or 0) }
    local pd = RS.pending
    out[#out + 1] = pd and string.format("  waiting to settle: %s (won %d plan(s))", tostring(pd.key), pd.plans or 0) or "  waiting to settle: nothing"
    out[#out + 1] = "  frozen: " .. (RS.frozen and (tostring(RS.frozen.key) .. " (" .. tostring(RS.frozen.why) .. ")") or "no")
    out[#out + 1] = string.format("  the flight map open: %s; talking to: %s", tostring(RS.ui.taxi), tostring(RS.ui.talking or "nobody"))
    local th = ns.planner and ns.planner.travelHold
    if th then
        out[#out + 1] = string.format("  travel step %s keeps %s next: %s%s", tostring(th.key), tostring(th.forKey),
            th.released and ("let go, " .. tostring(th.freeText) .. " saves enough") or "kept",
            th.also and ("; also here: " .. tostring(th.also.text)) or "")
    end
    if ns.beside then
        out[#out + 1] = ns.beside.Line()   -- (26.52.17)
        if ns.spread then for _, l in ipairs(ns.spread.Lines()) do out[#out + 1] = l end end   -- (26.52.95)
        for _, line in ipairs(ns.beside.CampLines(ns.beside.camp)) do out[#out + 1] = "  camp: " .. line end   -- (26.52.66)
    end
    return out
end
