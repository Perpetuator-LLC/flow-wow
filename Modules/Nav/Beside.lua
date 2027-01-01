-------------------------------------------------------------------------------
-- Flow - Nav/Beside.lua
-- Steps beside you come before a long way off, when leaving them means coming back (26.52.17).
--
-- "There appears to be a whole bunch of new quests in this camp ... I got up here and there's at least
-- 5 quests that were never told to me to do."
--
-- Three of them were on the route, after a hand-in over 2,000 yd away: that one had become first a moment
-- before they came in, and a step just made first, or costly to start, is kept unless another order saves
-- 40% and 1,000 yd of the whole trip. The rules that keep a first step weigh one whole order against
-- another; none asked the plain question: what does it cost to come back here?
--
-- The rule: when the first far step of the plan is B.FAR yards off or more, the steps within B.NEAR yards of
-- you that the plan has after it are done first, if the whole walk is B.SAVE yards shorter that way. It
-- measures walking only (no XP, no weights), so a step the plan passes again anyway stays where it is.
--
-- The route keeps its promises (RouteWatch.lua). A trip is under way once you're B.WENT yards nearer the far
-- step (or heading there B.WENT_SECS), or you spent your hearthstone or a flight on it: then only a step that
-- adds B.DETOUR yards at most goes before it, never one behind you, and the trip is first again after it
-- (B.owed). A travel step under way (a flight, a zeppelin) is left alone. So is a first step you picked, one
-- you've arrived at, one that's urgent, and one that's frozen.
--
-- (26.52.20) All of it holds over a reload: the step first at logout is only the one to keep, so steps beside you go
-- before it, and a trip you were on (or one put off for a step on its way) is saved with it (LoginPromise.lua).
--
-- (26.52.66) And the camp you LEAVE FROM (B.Camp). "It's telling me to fly from Tarren Mill to Hammerfall, but I have
-- quests to turn in here ... I just don't know why it thinks the optimal path is to have me fly away with all these
-- quests to turn in here and just not turn them in while I'm here." The rule above looks around you, and the camp was
-- 900 yd off when the order was made; in the camp the flight was "arrived" and then "frozen", and nothing went before it.
-- Now, wherever the plan begins a long way (B.FAR), it looks at the place the way leaves from: a flight step's or a
-- zeppelin's spot, else the flight master or tower the way goes through, else where you stand. A finished quest's
-- hand-in within a short walk of it (B.CAMP) goes before the trip, if leaving it means coming back (B.BACK) and stopping
-- there adds B.STOP at most; so does the merchant while your bags are nearly full, whether or not one comes later; and,
-- for a trip not begun, a quest to pick up or an errand the plan has there anyway.
--   * A trip under way lets the hand-ins and the merchant in too, and so does a travel step you've only arrived at or
--     stand beside: that's the place you leave from, not the thing you came for. Never your own pick, an urgent step,
--     an open flight map or the step's NPC you're talking to.
--   * The trip is owed its place straight after them (B.owed), and its flight step stays on the route (B.TripFor).
--
-- (26.53.42) Training is the camp's business too, all over the town you're in (TrainStop.lua TS.Same: a walled city, or
-- the houses around you), and whether or not the plan comes back: "we should definitely do [it] before we head out of
-- Undercity". You aren't turned round for it once you're walking out of the town: then only when it's on the way.
-------------------------------------------------------------------------------

local _, ns = ...
local B = {}
ns.beside = B

B.NEAR = 200        -- yards: a step this near is beside you
B.STAY = 300        -- yards: ...and stays so until it's further than this
B.FAR = 800         -- yards: a first step this far off is a long way
B.SAVE = 200        -- yards the whole walk must be shorter by
B.STAY_SAVE = 100   -- ...once the steps are already first (so they don't come and go as you walk)
B.WENT = 100        -- yards nearer the far step: you're on your way
B.WENT_SECS = 90    -- or heading there this long,
B.WENT_SOME = 50    -- and more than this much nearer
B.DETOUR = 100      -- yards a step may add to a trip under way
B.MOST = 8          -- visits moved at most
B.VISITS = 600      -- yards: the further groups of a step whose nearest group is beside you
B.OWED_SECS = 900   -- a trip put off for a step on the way is owed its place this long
B.CAMP = 300        -- yards: a step this near the place you leave from is in its camp
B.CAMP_STAY = 400   -- ...and stays so, once it goes before the trip
B.STOP = 600        -- yards stopping there may add to the trip: there and back, a short walk
B.STOP_STAY = 800
B.TRAIN_STOP = 800  -- the same for training in the town you're in: from one end of a city to the other
B.BACK = 100        -- yards coming back for it must cost; less, and the plan passes it again anyway
B.BACK_STAY = 50
B.LEAVES = 2        -- long ways looked at: the one you set out on, and the next
B.LOOK = 700        -- yards: a hand-in this near the place, but not in reach, is told in the diagnostics

local dist = ns.api.Dist
local NONE = {}

-- Pure: are you on your way to `key`? trip: RW.trip0 ({ key, yards, t }: where the trip began); yards: you to
-- it now; now: time().
function B.Going(trip, key, yards, now)
    if not (type(trip) == "table" and key and trip.key == key and trip.yards and yards) then return false end
    local went = trip.yards - yards
    return went >= B.WENT or ((now or 0) - (trip.t or now or 0) >= B.WENT_SECS and went > B.WENT_SOME)
end

local function isTravel(goal, leads)
    if leads and leads(goal) then return true end
    local key = tostring(goal.key or "")
    return goal.kind == "flight" or goal.crossing ~= nil or key:find("^fly:") ~= nil or key:find("^ride:") ~= nil or key:find("^cross:") ~= nil or key:find("^tour:") ~= nil
end

-- Pure: leaves out the visits (cand: { [key] = true }) that wait for a step that's neither before place k
-- of the order nor among them.
local function readyOnly(order, k, cand)
    local later, changed = {}, true
    for i = k, #order do later[order[i].key] = true end
    while changed do
        changed = false
        for i = k, #order do
            local s = order[i]
            if cand[s.key] then
                for _, dep in ipairs(s.goal.deps or NONE) do
                    if later[dep] and not cand[dep] then cand[s.key], changed = nil, true break end
                end
            end
        end
    end
end

local function join(a, b, c)
    local out = {}
    for _, list in ipairs({ a, b or NONE, c or NONE }) do
        for _, s in ipairs(list) do out[#out + 1] = s end
    end
    return out
end

-- Pure: the order with the steps beside you before the first far one (B.FAR), and what was done; or the same order
-- and nil. order: visits ({ key, goal }).
--   o.yards(s)     you to its nearest spot, as the planner prices the way; o.straight(s): in a straight line
--   o.cost(list)   the walk from you through a list of visits, in yards, unweighted
--   o.leads(goal)  the step a travel step leads to (P.LeadsTo)
--   o.going(key, yards)  is that trip under way?
--   o.hold         the plan's first step stays first, whatever it is
--   o.tour, o.here, o.away  the planner's sets; o.active: { [key] = true } moved in the last plan
function B.Around(order, o)
    local tour, active = o.tour or NONE, o.active or NONE
    -- The first far step. (One neither near nor far before it: this isn't a trip leaving from here.)
    local k, last
    for i, s in ipairs(order) do
        local travel = isTravel(s.goal, o.leads)
        local target = s
        if travel then
            local to, nxt = o.leads and o.leads(s.goal), order[i + 1]
            target = to and nxt and nxt.key == to and nxt or nil
        end
        if not target or o.straight(target) >= B.FAR then
            k, last = i, (target and target ~= s) and i + 1 or i
            break
        end
        if travel or o.yards(s) > B.STAY then return order, nil end
    end
    if not k or last >= #order or (o.hold and k == 1) then return order, nil end
    local far = order[k]
    local going = o.going and o.going(far.key, o.straight(far)) or false
    if going and isTravel(far.goal, o.leads) then return order, nil end

    local hereLeft = false
    for i = k, #order do if o.here and o.here[order[i].key] then hereLeft = true end end
    local cand, out = {}, { [far.key] = true, [order[last].key] = true }
    for i = last + 1, #order do
        local s = order[i]
        local limit = (s.visit or 1) > 1 and B.VISITS or active[s.key] and B.STAY or B.NEAR
        local near = o.yards(s) <= limit or (tour[s.key] and not going)
        -- (A step that follows you is no step to come back for; one that waits for your zones still waits.)
        if not near or s.goal.anywhere or isTravel(s.goal, o.leads)
            or (o.away and o.away[s.key] and hereLeft and not tour[s.key]) then out[s.key] = true end
        cand[s.key] = true
    end
    for key in pairs(out) do cand[key] = nil end
    readyOnly(order, k, cand)

    -- The nearest B.MOST of them.
    local list = {}
    for i = last + 1, #order do if cand[order[i].key] then list[#list + 1] = order[i] end end
    if #list == 0 then return order, nil end
    if #list > B.MOST then
        local by = {}
        for i, s in ipairs(list) do by[i] = { s = s, i = i, d = o.yards(s) } end
        table.sort(by, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.i < b.i end)
        for i = B.MOST + 1, #by do cand[by[i].s.key] = nil end
        readyOnly(order, k, cand)
    end

    local head, block = {}, {}
    for i = 1, k - 1 do head[i] = order[i] end
    for i = k, last do block[#block + 1] = order[i] end
    -- From where the steps before it leave you: this hub's pickups and hand-ins, then nearest to nearest.
    local function sorted()
        local left, group, done = {}, {}, {}
        for i = last + 1, #order do if cand[order[i].key] then left[#left + 1] = order[i] end end
        while #left > 0 do
            local waiting = {}
            for _, s in ipairs(left) do waiting[s.key] = true end
            local best, bestAt, bestTour
            for i, s in ipairs(left) do
                local ready = true
                for _, dep in ipairs(s.goal.deps or NONE) do if waiting[dep] and dep ~= s.key then ready = false end end
                if ready then
                    done[#done + 1] = s
                    local c, isTour = o.cost(join(head, done)), tour[s.key] and true or false
                    done[#done] = nil
                    if not best or (isTour and not bestTour) or (isTour == bestTour and c < best) then best, bestAt, bestTour = c, i, isTour end
                end
            end
            local s = table.remove(left, bestAt or 1)
            group[#group + 1], done[#done + 1] = s, s
        end
        return group
    end
    -- A trip under way: only what lies on the way, one by one and all together.
    if going then
        local alone = o.cost(join(head, block))
        local extra = {}
        for key in pairs(cand) do
            local mine = {}
            for i = last + 1, #order do if order[i].key == key then mine[#mine + 1] = order[i] end end
            extra[key] = o.cost(join(head, mine, block)) - alone
        end
        for key, more in pairs(extra) do if more > B.DETOUR then cand[key] = nil end end
        readyOnly(order, k, cand)
        while next(cand) and o.cost(join(head, sorted(), block)) - alone > B.DETOUR do
            local worst
            for key in pairs(cand) do
                if not worst or extra[key] > extra[worst] or (extra[key] == extra[worst] and key > worst) then worst = key end
            end
            cand[worst] = nil
            readyOnly(order, k, cand)
        end
    end
    local group = sorted()
    if #group == 0 then return order, nil end

    local rest = {}
    for i = last + 1, #order do if not cand[order[i].key] then rest[#rest + 1] = order[i] end end
    local new = join(join(head, group), block, rest)
    local saves = o.cost(order) - o.cost(new)
    local need = B.SAVE
    for key in pairs(cand) do if active[key] then need = B.STAY_SAVE end end
    if saves < need then return order, nil end
    local info = { key = far.key, text = far.goal.text or far.key, leads = o.leads and o.leads(far.goal) or nil, going = going and true or false,
                   saves = saves, first = new[1].key, set = {}, texts = {}, at = k }
    for _, s in ipairs(group) do
        if not info.set[s.key] then info.set[s.key] = true; info.texts[#info.texts + 1] = s.goal.text or s.key end
    end
    return new, info
end

-------------------------------------------------------------------------------
-- (26.52.66) The camp you leave from
-------------------------------------------------------------------------------
-- Pure: what a step is to a camp you're about to leave: "handin" (finished, nothing left but to hand it in), "bags" (it
-- empties them, and they're nearly full), "train" (at a trainer, and you can now), "errand" (a quest to pick up,
-- something at a mailbox), or nil.
function B.CampKind(goal)
    if goal.anywhere then return nil end
    if goal.finished then return "handin" end
    if goal.emptiesBags then return "bags" end
    if goal.trains then return "train" end
    local key = tostring(goal.key or "")
    if key:find("^pickup:") or goal.mailbox then return "errand" end
    return nil
end

-- Pure: yards in a straight line from a place to a step's nearest spot, or nil.
local function straightTo(from, s)
    local best
    for _, pt in ipairs(s.points or s.goal.points or NONE) do
        if pt.wx and (pt.cont == from.cont or not (pt.cont and from.cont)) then
            local d = dist(from.wx, from.wy, pt.wx, pt.wy)
            if not best or d < best then best = d end
        end
    end
    return best
end

-- One long way: order[k] is where it begins (a travel step, or the far step itself), order[last] the step it leads to;
-- from: where the step before leaves you. -> the new order or nil, info, and what was looked at (the diagnostics)
local function campAt(order, k, last, from, place, o)
    local far, active = order[k], o.active or NONE
    local travel, first = isTravel(far.goal, o.leads), k == 1
    local going = first and o.going and o.going(far.key, o.straight(far)) or false
    local soft = first and o.held ~= nil and travel   -- (arrived at the flight master, or standing by them)
    local rec = { key = far.key, text = far.goal.text or far.key, at = k, going = going and true or false, steps = {},
                  place = place and (place.title or place.name) or nil, yards = place and dist(from.wx, from.wy, place.wx, place.wy) or 0 }
    local held = first and o.hold and not soft
    local cand, kinds, away, about = {}, {}, {}, {}
    local hereLeft = false
    if o.away and o.here then for i = k, #order do if o.here[order[i].key] then hereLeft = true end end end
    for i = last + 1, #order do
        local s = order[i]
        local kind = (s.visit or 1) == 1 and B.CampKind(s.goal) or nil
        if kind == "errand" and (going or soft or (hereLeft and o.away[s.key] and not (o.tour and o.tour[s.key]))) then kind = nil end
        -- (Training: in the town the way leaves from. Beside its flight master will do while the trip isn't begun.)
        local town = kind == "train" and o.town ~= nil and o.town(from, (o.leg(from, s)))
        if kind == "train" and (going or soft) and not town then kind = nil end
        if kind and not kinds[s.key] then
            local there = place and straightTo(place, s)
            local mine = straightTo(from, s)
            local near = town or there and there <= (active[s.key] and B.CAMP_STAY or B.CAMP)
            if not near and mine and mine <= (active[s.key] and B.STAY or B.NEAR) then
                local _, walk = o.leg(from, s)   -- (as the plan prices the way: not up a cliff)
                near = walk <= (active[s.key] and B.STAY or B.NEAR)
            end
            local d = math.min(there or math.huge, mine or math.huge)
            if near or (kind == "handin" and d <= B.LOOK) then
                kinds[s.key], away[s.key] = kind, d
                local e = { key = s.key, text = s.goal.text or s.key, yards = d, why = "too far from it" }
                rec.steps[#rec.steps + 1], about[s.key] = e, e
                if held then e.why = "the trip stays first: " .. tostring(o.by or "held") elseif near then cand[s.key] = true end
            end
        end
    end
    local function drop(key, why) if cand[key] then cand[key] = nil; about[key].why = why end end
    local function ready()
        readyOnly(order, k, cand)
        for key, e in pairs(about) do if e.why == "too far from it" and kinds[key] and e.near and not cand[key] then e.why = "waits for another step" end end
    end
    for key in pairs(cand) do about[key].near = true end
    ready()
    if not next(cand) then return nil, nil, rec end
    -- The nearest B.MOST of them.
    local function farthest()
        local worst
        for key in pairs(cand) do
            if not worst or away[key] > away[worst] or (away[key] == away[worst] and key > worst) then worst = key end
        end
        return worst
    end
    local n = 0
    for _ in pairs(cand) do n = n + 1 end
    while n > B.MOST do drop(farthest(), "enough others there"); n = n - 1 end
    ready()

    local function split(set)
        local taken, rest = {}, {}
        for i, s in ipairs(order) do
            if i > last and set[s.key] then taken[#taken + 1] = s else rest[#rest + 1] = s end
        end
        return taken, rest
    end
    -- What coming back for them costs. (The merchant asks only for a short stop: full bags lose loot all the way.)
    local base, stay = o.cost(order), false
    for key in pairs(cand) do if active[key] then stay = true end end
    local owedBack = {}
    for key in pairs(cand) do if kinds[key] ~= "bags" and kinds[key] ~= "train" then owedBack[key] = true end end
    if next(owedBack) then
        local _, rest = split(owedBack)
        rec.back = base - o.cost(rest)
        if rec.back < (stay and B.BACK_STAY or B.BACK) then
            for key in pairs(owedBack) do drop(key, "the plan passes it again anyway") end
            ready()
        end
    end
    -- The order with these steps before the way there. -> it, the steps in their order, the rest as it was
    local function with(set)
        local taken, rest = split(set)
        -- From where the way there leaves you, nearest to nearest, each after what it waits for.
        local group, at = {}, from
        while #taken > 0 do
            local waiting, best, bestD = {}, 1, nil
            for _, s in ipairs(taken) do waiting[s.key] = true end
            for i, s in ipairs(taken) do
                local free = true
                for _, dep in ipairs(s.goal.deps or NONE) do if waiting[dep] and dep ~= s.key then free = false end end
                if free then
                    local _, d = o.leg(at, s)
                    if not bestD or d < bestD then best, bestD = i, d end
                end
            end
            local s = table.remove(taken, best)
            at = o.leg(at, s)
            group[#group + 1] = s
        end
        local new = {}
        for i = 1, k - 1 do new[i] = rest[i] end
        for _, s in ipairs(group) do new[#new + 1] = s end
        for i = k, #rest do new[#new + 1] = rest[i] end
        return new, group, rest
    end
    -- (Walking out of the town already: training only when it's as good as on the way.)
    if (going or soft) and o.leaving and o.leaving((o.leg(o.me, far))) then
        for key in pairs(cand) do
            if kinds[key] == "train" then
                local new, _, rest = with({ [key] = true })
                if o.cost(new) - o.cost(rest) > B.DETOUR then drop(key, "you're on your way out of here") end
            end
        end
        ready()
    end
    -- What stopping costs, with fewer and fewer of them until it's a short walk.
    while next(cand) do
        local new, group, rest = with(cand)
        local cost, most = o.cost(new), stay and B.STOP_STAY or B.STOP
        for key in pairs(cand) do if kinds[key] == "train" then most = math.max(most, B.TRAIN_STOP) end end
        rec.stop = cost - o.cost(rest)
        if rec.stop <= most then
            local info = { key = far.key, text = rec.text, leads = o.leads and o.leads(far.goal) or nil, going = rec.going, camp = true, place = not travel and rec.place or nil,
                           saves = base - cost, back = rec.back, stop = rec.stop, first = new[1].key, set = {}, texts = {}, at = k }
            for _, s in ipairs(group) do
                info.set[s.key] = true
                info.texts[#info.texts + 1] = s.goal.text or s.key
                about[s.key].why = "first"
            end
            return new, info, rec
        end
        drop(farthest(), "stopping there is too long a walk")
        ready()
    end
    return nil, nil, rec
end

-- Pure: the order with the steps of the camp you leave from before the long way out of it; or the same order and nil.
-- o as for B.Order, and:
--   o.me                 you; o.leg(from, s) -> a step's nearest spot from there, and how far (the plan's own answer)
--   o.leave(from, pt, d) the flight master or tower the way from there to pt goes through ({ cont, wx, wy, name }), or nil
--   o.held               the first step is held only because you're at its flight master or tower: why
-- -> order, info (as B.Order's; camp = true), the ways looked at ({ { key, text, place, yards, steps, back, stop } })
function B.Camp(order, o)
    local looked = {}
    if not (o.leg and o.me and o.me.wx) then return order, nil, looked end
    local from, i = o.me, 1
    while i <= #order and #looked < B.LEAVES do
        local s = order[i]
        local pt, d = o.leg(from, s)
        if not (pt and pt.wx) then break end
        local start, travel = from.lands or from, isTravel(s.goal, o.leads)
        local last, place = i, nil
        if travel then
            place = { cont = pt.cont, wx = pt.wx, wy = pt.wy, title = "its own spot" }
            local to = o.leads and o.leads(s.goal)
            if to and order[i + 1] and order[i + 1].key == to then last = i + 1 end
        end
        if last < #order and (travel or dist(start.wx, start.wy, pt.wx, pt.wy) >= B.FAR) then
            if not travel and o.leave then place = o.leave(from, pt, d) end
            local new, info, rec = campAt(order, i, last, start, place, o)
            looked[#looked + 1] = rec
            if new then return new, info, looked end
        end
        from = pt
        if last > i then from = o.leg(from, order[last]) or from end
        i = last + 1
    end
    return order, nil, looked
end

-- Pure: both rules, what's beside you first (B.Around), then the camp you leave from. -> order, info, the ways looked at
function B.Order(order, o)
    local new, info = B.Around(order, o)
    local out, camp, looked = B.Camp(new, o)
    if not camp then return new, info, looked end
    if not info then return out, camp, looked end
    if camp.key == info.key then   -- (both before the same trip: one record of it)
        for _, text in ipairs(info.texts) do table.insert(camp.texts, text) end
        for key in pairs(info.set) do camp.set[key] = true end
        camp.at, camp.saves = info.at, camp.saves + info.saves
        return out, camp, looked
    end
    return out, info, looked
end

-- Pure: one line of what was done, for the log and the diagnostics.
function B.Words(info)
    if type(info) ~= "table" then return nil end
    local n = #(info.texts or NONE)
    if info.camp then
        return string.format("%s%s before %s: where you leave from%s (%d yd to stop there%s)", tostring(n > 0 and info.texts[1] or "?"),
            n > 1 and string.format(" and %d more", n - 1) or "", tostring(info.text or info.key), info.place and (", " .. tostring(info.place)) or "",
            math.floor((info.stop or 0) + 0.5), info.back and string.format(", %d to come back", math.floor(info.back + 0.5)) or "")
    end
    return string.format("%s%s before %s: %s (%d yd less walking than coming back)", tostring(n > 0 and info.texts[1] or "?"),
        n > 1 and string.format(" and %d more", n - 1) or "", tostring(info.text or info.key),
        info.going and "on your way there" or "beside you", math.floor((info.saves or 0) + 0.5))
end

-------------------------------------------------------------------------------
-- The route's own plan (Nav.lua): what it asks, and what's kept after it
-------------------------------------------------------------------------------
-- First steps nothing goes before: N:Options' words for why a step is first.
B.HOLDS = { ["you picked it"] = true, frozen = true, urgent = true, arrived = true, started = true }

-- (26.52.20) A trip known to be under way though its start isn't measured any more: you were on it when you
-- reloaded, or it leads again after a step on its way. RW.trip0 begins afresh at both, and half way there would look
-- like not having left. B.under: { key, leads (the step a flight leads to), near = { [key] = the nearest you've
-- been since } }. Walk B.WENT yards away from it again and it isn't under way: a camp you went to is beside you.
function B.Under(u, key, yards)
    if not (type(u) == "table" and key and (key == u.key or key == u.leads)) then return false end
    if not yards then return true end
    u.near = u.near or {}
    u.near[key] = math.min(u.near[key] or yards, yards)
    return yards < u.near[key] + B.WENT
end
-- Just loaded, and a step isn't on the route yet: the game hands over its quests a few at a time, so the first
-- plans say nothing about the trip. present: the route's keys (nil: not known, taken as there).
B.FRESH = 90   -- seconds (as LP.WAIT)
local function notYet(present, now, key, leads)
    local since = B.loadedAt and (now or time()) - B.loadedAt
    return since ~= nil and since >= 0 and since <= B.FRESH and present ~= nil and not present[key] and not (leads and present[leads])
end

-- From N:Options, for OPT.beside in Planner.lua. by: why the plan's first step is asked first (before a
-- flight step took its place); spent: the step your hearthstone or a flight was used for, or nil.
function B.Opts(by, spent)
    local owed = B.owed and B.owed.going ~= false and B.owed.key
    -- (26.52.66) Held only because you're within reach of it, or stand at it: a travel step's own spot is where you
    -- leave from, so the camp's finished hand-ins still go before it (B.Camp).
    local RS = ns.routeSettle
    local held = (by == "arrived" and "arrived") or (by == "frozen" and RS and RS.frozen and RS.frozen.why == RS.AT_IT and RS.AT_IT) or nil
    local TS, N = ns.trainStop, ns.nav
    return { hold = B.HOLDS[by or ""] or false, held = held, by = by,
        town = TS.Same, leaving = function(to) return TS.Leaving(TS.town, N:PlayerPos(), to) end,   -- (26.53.42)
        active = B.active and B.active.set or B.owed and B.owed.set or nil,
        going = function(key, yards)
            return key ~= nil and (key == spent or key == owed or B.Under(B.under, key, yards))
                or B.Going(ns.routeWatch and ns.routeWatch.trip0, key, yards, time())
        end }
end

-- The step to keep first: `key`, or the trip put off for steps on its way, once they're done. present: the
-- route's keys. -> key, and why it's costly to replace (nil: as any other)
function B.KeepKey(key, present, now)
    local owed = B.owed
    if not owed then return key, nil end
    if notYet(present, now, owed.key, owed.leads) then return key, nil end
    -- (26.52.66: its flight step came or went meanwhile: the step it leads to is the trip.)
    local trip = present and (present[owed.key] and owed.key or owed.leads and present[owed.leads] and owed.leads) or nil
    if not trip or (now or time()) - (owed.at or 0) > B.OWED_SECS then B.owed = nil return key, nil end
    for k in pairs(owed.set) do if present[k] then return key, nil end end
    return trip, owed.going ~= false and "a trip under way" or nil
end

-- (26.52.66) The step the trip is for while the steps that go before it lead the route, for its flight step
-- (FlightStep.lua FS.Target); nil: `first` isn't one of them.
function B.TripFor(first)
    local owed = B.owed
    if not (owed and first and owed.set[first]) then return nil end
    return owed.leads or owed.key
end

-- After each plan of the route's own: what goes first now, and what's owed. info: P.beside; result: the plan;
-- present: the route's keys.
function B.After(info, result, now, present)
    local firstKey = type(result) == "table" and result[1] and result[1].goal and result[1].goal.key or nil
    if info then
        local was = B.active
        if not (was and was.key == info.key and was.first == info.first and #was.texts == #info.texts) then
            ns:Log("nav", "beside: " .. tostring(B.Words(info)))
        end
        -- (26.52.66: a camp's steps too, begun or not: the trip was first and is the promised next one. Not when the
        -- camp is that of a later way: nothing was first that isn't now.)
        if info.going or (info.camp and info.set[firstKey]) then
            local was2 = B.owed
            local same = was2 and (was2.key == info.key or was2.leads == info.key or was2.key == info.leads)
            local owed = same and was2 or { set = {}, going = false }
            owed.key, owed.leads, owed.text, owed.camp = info.key, info.leads, info.text, info.camp
            owed.going = owed.going ~= false or info.going
            for k in pairs(info.set) do owed.set[k] = true end
            owed.at = now or time()
            B.owed = owed
        end
    elseif B.owed and firstKey and not B.owed.set[firstKey] and not notYet(present, now, B.owed.key, B.owed.leads) then
        -- The trip leads again (still under way), or something else was put first by its own rule.
        if firstKey == B.owed.key and B.owed.going ~= false then B.under = { key = firstKey, leads = B.owed.leads } end
        B.owed = nil
    end
    -- (A trip under way, until another step leads.)
    local u = B.under
    if u and firstKey and firstKey ~= u.key and firstKey ~= u.leads and not (info and (info.key == u.key or info.key == u.leads))
        and not (B.owed and B.owed.key == u.key) and not notYet(present, now, u.key, u.leads) then
        B.under = nil
    end
    B.active = info
end

-- At logout: is the trip to the first step under way? (Kept with the step, LoginPromise.lua.)
function B.GoingNow(key)
    local N, RW = ns.nav, ns.routeWatch
    local s, p = N and N.plan and N.plan[1], N and N.PlayerPos and N:PlayerPos()
    if not (key and s and s.goal and s.goal.key == key and s.point and p and p.wx and s.point.wx and s.point.cont == p.cont) then return false end
    local yards = dist(p.wx, p.wy, s.point.wx, s.point.wy)
    return (B.owed and B.owed.key == key) or B.Under(B.under, key, yards) or B.Going(RW and RW.trip0, key, yards, time())
end
-- At logout: the trip put off for steps on its way, to be owed its place after the load too.
function B.OwedNow(now)
    local owed = B.owed
    if not owed or (now or time()) - (owed.at or 0) > B.OWED_SECS then return nil end
    local set = {}
    for k in pairs(owed.set) do set[k] = true end
    return { key = owed.key, set = set, leads = owed.leads, going = owed.going ~= false }
end
-- At load. rec: the logout's record (LoginPromise.lua: key, leads, going, owed); time away doesn't count.
function B.Load(rec, now)
    rec = type(rec) == "table" and rec or NONE
    B.loadedAt, B.active = now, nil
    B.under = rec.going and rec.key and { key = rec.key, leads = rec.leads } or nil
    local owed = rec.owed
    B.owed = type(owed) == "table" and owed.key and type(owed.set) == "table" and { key = owed.key, set = owed.set, leads = owed.leads, going = owed.going ~= false, at = now } or nil
end
ns:OnLoad(function(saved) B.Load(type(saved.nav) == "table" and saved.nav.atLogout or nil, time()) end)

-- (26.52.66) Pure: the long ways the last plan looked at, in words: the place each leaves from, the finished hand-ins and
-- other quick steps there, and why each does or doesn't go first. -> { lines }
function B.CampLines(looked)
    local out = {}
    for _, r in ipairs(looked or NONE) do
        local parts = {}
        for i, e in ipairs(r.steps) do
            if i > B.MOST then parts[#parts + 1] = string.format("and %d more", #r.steps - B.MOST) break end
            parts[#parts + 1] = string.format("%s, %d yd: %s", tostring(e.text), math.floor(e.yards + 0.5), tostring(e.why))
        end
        out[#out + 1] = string.format("leaving for %s%s from %s: %s%s", tostring(r.text), r.at > 1 and string.format(" (step %d)", r.at) or "",
            r.place and string.format("%s, %d yd from %s", tostring(r.place), math.floor(r.yards + 0.5), r.at > 1 and "the step before" or "you")
                or r.at > 1 and "the step before" or "where you stand",
            #parts > 0 and table.concat(parts, "; ") or "nothing to hand in or learn there",
            (r.back or r.stop) and string.format(" [%s%s%s]", r.back and string.format("%d yd to come back", math.floor(r.back + 0.5)) or "",
                r.back and r.stop and ", " or "", r.stop and string.format("%d to stop there", math.floor(r.stop + 0.5)) or "") or "")
    end
    return out
end
-- After each plan: the ways looked at, in the log when what's said of the steps there changed (not as the yards do).
local campSaid
function B.NoteCamp(looked)
    local sig, any = {}, false
    for _, r in ipairs(looked or NONE) do
        for _, e in ipairs(r.steps) do any = true; sig[#sig + 1] = tostring(r.key) .. ">" .. e.key .. "=" .. e.why end
    end
    table.sort(sig)
    sig = table.concat(sig, "|")
    if sig == campSaid then return false end
    campSaid = sig
    if any then for _, line in ipairs(B.CampLines(looked)) do ns:Log("nav", "camp: " .. line) end end
    return any
end

-- (26.52.66) Pure: the card's line of a step that goes before a trip. key: the step; info: B.active; owed: B.owed
function B.CardLine(key, info, owed)
    for _, x in ipairs({ info or NONE, owed or NONE }) do
        if x.set and x.set[key] and x.text then
            return string.format("Before \"%s\": %s, and leaving it means coming back.", tostring(x.text), x.camp and "it's where you leave from" or x.going and "it's on your way" or "it's beside you")
        end
    end
    return nil
end
ns:Register("stepNote", "beside", { order = 6, lines = function(goal)
    local line = B.CardLine(goal.key, B.active, B.owed)
    return line and { line } or nil
end })

-- The diagnostics' line (RouteSettle.lua, "--- route settling").
function B.Line()
    local s = "  beside you first: " .. (B.active and B.Words(B.active) or "nothing")
    if B.owed then s = s .. "; owed its place after: " .. tostring(B.owed.key) end
    if B.under then s = s .. "; under way: " .. tostring(B.under.key) end
    return s
end
