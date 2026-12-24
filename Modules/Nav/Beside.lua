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
-- (26.52.19) All of it holds over a reload: the step first at logout is only the one to keep, so steps beside you go
-- before it, and a trip you were on (or one put off for a step on its way) is saved with it (LoginPromise.lua).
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
    return goal.kind == "flight" or goal.crossing ~= nil or key:find("^fly:") ~= nil or key:find("^ride:") ~= nil or key:find("^cross:") ~= nil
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

-- Pure: the order with the steps beside you before the first far one, and what was done; or the same order
-- and nil. order: visits ({ key, goal }).
--   o.yards(s)     you to its nearest spot, as the planner prices the way; o.straight(s): in a straight line
--   o.cost(list)   the walk from you through a list of visits, in yards, unweighted
--   o.leads(goal)  the step a travel step leads to (P.LeadsTo)
--   o.going(key, yards)  is that trip under way?
--   o.hold         the plan's first step stays first, whatever it is
--   o.tour, o.here, o.away  the planner's sets; o.active: { [key] = true } moved in the last plan
function B.Order(order, o)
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

-- Pure: one line of what was done, for the log and the diagnostics.
function B.Words(info)
    if type(info) ~= "table" then return nil end
    local n = #(info.texts or NONE)
    return string.format("%s%s before %s: %s (%d yd less walking than coming back)", tostring(n > 0 and info.texts[1] or "?"),
        n > 1 and string.format(" and %d more", n - 1) or "", tostring(info.text or info.key),
        info.going and "on your way there" or "beside you", math.floor((info.saves or 0) + 0.5))
end

-------------------------------------------------------------------------------
-- The route's own plan (Nav.lua): what it asks, and what's kept after it
-------------------------------------------------------------------------------
-- First steps nothing goes before: N:Options' words for why a step is first.
B.HOLDS = { ["you picked it"] = true, frozen = true, urgent = true, arrived = true }

-- (26.52.19) A trip known to be under way though its start isn't measured any more: you were on it when you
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
    local owed = B.owed and B.owed.key
    return { hold = B.HOLDS[by or ""] or false, active = B.active and B.active.set or nil,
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
    if notYet(present, now, owed.key) then return key, nil end
    if not (present and present[owed.key]) or (now or time()) - (owed.at or 0) > B.OWED_SECS then B.owed = nil return key, nil end
    for k in pairs(owed.set) do if present[k] then return key, nil end end
    return owed.key, "a trip under way"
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
        if info.going then
            local owed = B.owed and B.owed.key == info.key and B.owed or { key = info.key, set = {} }
            for k in pairs(info.set) do owed.set[k] = true end
            owed.at = now or time()
            B.owed = owed
        end
    elseif B.owed and firstKey and not B.owed.set[firstKey] and not notYet(present, now, B.owed.key) then
        -- The trip leads again (still under way), or something else was put first by its own rule.
        if firstKey == B.owed.key then B.under = { key = firstKey } end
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
    return { key = owed.key, set = set }
end
-- At load. rec: the logout's record (LoginPromise.lua: key, leads, going, owed); time away doesn't count.
function B.Load(rec, now)
    rec = type(rec) == "table" and rec or NONE
    B.loadedAt, B.active = now, nil
    B.under = rec.going and rec.key and { key = rec.key, leads = rec.leads } or nil
    local owed = rec.owed
    B.owed = type(owed) == "table" and owed.key and type(owed.set) == "table" and { key = owed.key, set = owed.set, at = now } or nil
end
ns:OnLoad(function(saved) B.Load(type(saved.nav) == "table" and saved.nav.atLogout or nil, time()) end)

-- The diagnostics' line (RouteSettle.lua, "--- route settling").
function B.Line()
    local s = "  beside you first: " .. (B.active and B.Words(B.active) or "nothing")
    if B.owed then s = s .. "; owed its place after: " .. tostring(B.owed.key) end
    if B.under then s = s .. "; under way: " .. tostring(B.under.key) end
    return s
end
