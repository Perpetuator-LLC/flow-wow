-------------------------------------------------------------------------------
-- Flow - Nav/Errands.lua
-- An errand never goes in front of what you came for (26.53.194).
--
-- "Flow's bank step asked me to put those very items in the bank, right beside the quest giver." They had flown across the world
-- to a cook; on landing "Bank: put 6 stacks away" came first, 41 yards before him, with 18 bag slots free. And in the town they had
-- left, the same errand had taken the lead from the flight after they had stood at the flight master for three minutes.
--
-- An errand (goal.errand: putting things in the bank) helps nothing the route is doing. So the route is planned without it, and
-- it's put in where it costs little (goal.detour, as any optional step) and disturbs nothing (ER.Place):
--   * in a town you're about to leave: last there, before the flight, the ship or the long walk. Shop, bank, fly.
--   * never before a step in the town you're in now: you came for that one.
--   * never before a flight or a ship you were already sent to without it: then the next town will do.
-- With your bags full (goal.pressing) it may go first: you can't loot. One you picked, or a step waits for, is a step like any other.
-------------------------------------------------------------------------------

local _, ns = ...
local ER = {}
ns.errands = ER
local P = ns.planner

ER.TOWN = 400    -- yards: a next step this near is in the same town
ER.LOOK = 15     -- places in the route looked at
ER.TRY = 8       -- of them weighed exactly
local NONE = {}
local min, max, huge = math.min, math.max, math.huge

ER.last = {}     -- [errand's key] = { at, before = the step after it, cost }: where the last plan put it
ns:Register("testAside", "errands", { of = function() return ER end, empty = { "last" } })

local function from(pt) return pt.lands or pt end
local function yards(a, b) return a.cont == b.cont and math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) or huge end

-- Pure: a step that takes you out of a town by something else than your feet.
function ER.Travels(goal)
    local key = tostring(goal.key)
    return goal.toCont ~= nil or key:find("^fly:") ~= nil or key:find("^ride:") ~= nil or key:find("^cross:") ~= nil or key:find("^hearth") ~= nil
end

-- Pure: where it goes. plan: { { goal, point } } without it; me: where you stand; o = { far(a, b) -> yards, most = yards it may add,
-- led = the step first until now, before = the step it stood before in the last plan, first = a step asked to go first, picks,
-- pressing } -> the place in the plan it goes before (#plan + 1: last), the spot, the yards; or nil
function ER.Place(plan, goal, me, o)
    local low = 1
    for i, e in ipairs(plan) do if o.picks and o.picks[e.goal.key] then low = i + 1 end end
    local one = plan[1]
    if one and low == 1 and not o.pressing and o.before ~= one.goal.key then
        local travels = ER.Travels(one.goal)
        if travels and o.led == one.goal.key or not travels and (yards(me, one.point) <= ER.TOWN or o.first == one.goal.key) then low = 2 end
    end
    local list = {}
    for at = low, min(#plan + 1, ER.LOOK) do
        local a, e = from(at > 1 and plan[at - 1].point or me), plan[at]
        local flies = e ~= nil and ER.Travels(e.goal)
        -- (Just landed there: what you came for first.)
        local landed = at > 1 and e ~= nil and not flies and not o.pressing and ER.Travels(plan[at - 1].goal)
        for _, pt in ipairs(goal.points or NONE) do
            local near = yards(a, pt) <= ER.TOWN
            -- (Leaving: what comes next isn't in this town.)
            local leaves = e ~= nil and near and (flies or yards(a, e.point) > ER.TOWN)
            local comes = e ~= nil and not flies and not o.pressing and yards(pt, e.point) <= ER.TOWN and (landed or not near)
            if pt.wx and pt.cont == a.cont and (not e or e.point.cont == pt.cont) and not comes then
                local guess = yards(a, pt) + (e and max(0, yards(pt, e.point) - yards(a, e.point)) or 0)
                if guess <= o.most * 2 then list[#list + 1] = { at = at, pt = pt, a = a, b = e and e.point, leaves = leaves, guess = guess } end
            end
        end
    end
    table.sort(list, function(x, y)
        if x.leaves ~= y.leaves then return x.leaves end
        if x.guess ~= y.guess then return x.guess < y.guess end
        return x.at < y.at
    end)
    local won
    for i = 1, min(#list, ER.TRY) do
        local c = list[i]
        c.cost = c.b and max(0, o.far(c.a, c.pt) + o.far(c.pt, c.b) - o.far(c.a, c.b)) or o.far(c.a, c.pt)
        if c.cost <= o.most and (not won or c.leaves and not won.leaves or c.leaves == won.leaves
            and (c.leaves and (c.at < won.at or c.at == won.at and c.cost < won.cost) or not c.leaves and c.cost < won.cost)) then won = c end
    end
    if not won then return nil end
    return won.at, won.pt, won.cost
end

-- The errands the plan is made without. -> { goal }, the rest
function ER.Take(goals, opts)
    local mine, rest, waited
    for i, g in ipairs(goals) do
        local out = g.errand and not g.serves and not g.helps
            and not (opts and (opts.first == g.key or opts.picks and opts.picks[g.key] or opts.tour and opts.tour[g.key]))
        if out and not waited then
            waited = {}
            for _, o in ipairs(goals) do for _, d in ipairs(o.deps or NONE) do waited[d] = true end end
        end
        out = out and not waited[g.key]
        if out and not mine then
            mine, rest = {}, {}
            for k = 1, i - 1 do rest[k] = goals[k] end
        end
        if out then mine[#mine + 1] = g elseif mine then rest[#rest + 1] = g end
    end
    if not mine or #rest == 0 then return nil, goals end
    return mine, rest
end

local plan = P.Plan
function P.Plan(self, me, goals, opts)
    local mine, rest
    if me and me.wx and goals then mine, rest = ER.Take(goals, opts) end
    if not mine then
        if opts and opts.main then ER.last = {} end
        return plan(self, me, goals, opts)
    end
    local o = {}
    for k, v in pairs(opts or NONE) do o[k] = v end
    for _, g in ipairs(mine) do
        -- (The step it came before keeps its place.)
        if o.keep == g.key then o.keep, o.keepCostly = ER.last[g.key] and ER.last[g.key].before or nil, nil end
        if o.keepElse == g.key then o.keepElse = nil end
    end
    local out = plan(self, me, rest, o)   -- (no pcall round it: PlanJob.lua)
    if not out or #out == 0 then return plan(self, me, goals, opts) end
    local last = {}
    for _, g in ipairs(mine) do
        local had = ER.last[g.key]
        local base = P.DetourOf(g)
        local most = o.kept and P.OptionalLimit(base, o.kept[g.key] == true) or base
        local ok, at, pt, cost = ns.fallBack.Try("errands", ER.Place, out, g, me, { far = function(a, b) return P._Far(a, b, o) end, most = most, led = opts and opts.keep,
            before = had and had.at == 1 and had.before or nil, first = o.first, picks = o.picks, pressing = g.pressing })
        if ok and at then
            last[g.key] = { at = at, before = out[at] and out[at].goal.key or nil, cost = cost }
            ns.bankFetch.Put(out, at, g, pt, me)
            if out.optionalKept then out.optionalKept[g.key] = true end
        elseif out.left then out.left[g.key] = { code = "detour", yards = most } end
        if o.due then P.Rest(o) end
    end
    if opts and opts.main then ER.last = last end
    return out
end

-- Is this step an errand the plan put first? It was put where it costs next to nothing, before a town is left: no promise is broken.
function ER.OnTheWay(key) return ER.last[key] ~= nil and ER.last[key].at == 1 end
