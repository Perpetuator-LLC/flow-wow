-------------------------------------------------------------------------------
-- Flow - Nav/AreaColors.lua
-- Which colour a step's area has, on the minimap, the world map, by its number
-- in the Flow Tracker and the Flow Router, and beside its name when you point at
-- it (AreaTip.lua). The one place that says so.
--
-- "I get a whole bunch of these ... I don't know which bubble, which area is for
-- which part of the quest." Every area had the route's colour, so two of them
-- shown at once looked like one.
--
--   * the step the arrow leads to (and the rest of its row) has the route's
--     colour, as the arrow and the route's line;
--   * every other step with an area has one of the palette's area colours
--     (Theme.lua, `areas`), less those too like the route's colour or the blue
--     an area turns when you're in it;
--   * steps near each other never share one while there are enough, and a step
--     keeps its colour while the route changes round it;
--   * a step without an area has none (its number stays grey).
-------------------------------------------------------------------------------

local _, ns = ...
local AC = {}
ns.areaColors = AC

AC.APART = 0.2   -- colours nearer than this are too alike (0: the same, 1: black and white)
AC.NEAR = 600     -- yards: steps this near each other get different colours

-- Pure: how different two colours look, 0 to 1 (red counts more among reds, blue among blues).
function AC.Distance(a, b)
    local r = (a[1] + b[1]) / 2
    local dr, dg, db = a[1] - b[1], a[2] - b[2], a[3] - b[3]
    return math.sqrt((2 + r) * dr * dr + 4 * dg * dg + (3 - r) * db * db) / 3
end

-- Pure: the palette's colours that can't be taken for one of `taken`. -> list (the whole palette if none would be left)
function AC.Usable(palette, taken, apart)
    local out = {}
    for _, c in ipairs(palette or {}) do
        local ok = true
        for _, t in ipairs(taken or {}) do
            if AC.Distance(c, t) < (apart or AC.APART) then ok = false break end
        end
        if ok then out[#out + 1] = c end
    end
    return #out > 0 and out or palette or {}
end

-- Pure: a colour number (1 to n) for each step.
--   steps: { { key, row (steps on one row share a colour), cont, wx, wy } } in the route's order
--   had: { [key] = the number it had }
-- A step keeps its own unless a nearer-in-the-route neighbour has it; else the first none of its
-- neighbours has, one nobody has before one somebody has.
function AC.Assign(steps, n, had, near)
    local out, byRow, uses = {}, {}, {}
    if (n or 0) < 1 then return out end
    local r2 = (near or AC.NEAR) ^ 2
    for i, s in ipairs(steps or {}) do
        local slot = s.row and byRow[s.row]
        if not slot then
            local taken = {}
            for j = 1, i - 1 do
                local o = steps[j]
                if o.cont == s.cont and o.wx and s.wx and (o.wx - s.wx) ^ 2 + (o.wy - s.wy) ^ 2 <= r2 then
                    taken[out[o.key] or 0] = (taken[out[o.key] or 0] or 0) + 1
                end
            end
            local own = had and had[s.key]
            if own and own <= n and not taken[own] then slot = own
            else
                local best
                for k = 1, n do
                    local cost = (taken[k] or 0) * 1000 + (uses[k] or 0)
                    if not best or cost < best then best, slot = cost, k end
                end
            end
            if s.row then byRow[s.row] = slot end
        end
        if not out[s.key] then uses[slot] = (uses[slot] or 0) + 1 end
        out[s.key] = slot
    end
    return out
end

-------------------------------------------------------------------------------
-- The route's
-------------------------------------------------------------------------------

local had = {}      -- [step key] = the number it had last
local now = {}      -- what the colours below were worked out for
local colors = {}   -- [step key] = colour
AC.last = colors

local function lead(goal, point)
    local pt = point
    if not (pt and pt.wx) then pt = goal.points and goal.points[1] end
    return pt
end

local function work(N, T)
    local plan = N.plan or {}
    local AR = ns.areas
    local fold = AR and AR.FoldOf and AR.FoldOf(plan) or nil
    local steps, seen = {}, {}
    colors = {}
    AC.last = colors
    local function add(goal, point, row)
        if not (goal and goal.key and goal.area) or seen[goal.key] then return end
        seen[goal.key] = true
        local pt = lead(goal, point)
        steps[#steps + 1] = { key = goal.key, row = row, cont = pt and pt.cont, wx = pt and pt.wx, wy = pt and pt.wy }
    end
    for i, s in ipairs(plan) do
        local row = fold and fold.rowOf[i] or i
        if row == 1 and not s.along then
            if s.goal and s.goal.key and s.goal.area then seen[s.goal.key] = true; colors[s.goal.key] = T.route end
        else add(s.goal, s.point, row) end
    end
    for _, g in ipairs(N.alongGoals or {}) do add(g) end
    for _, g in ipairs(N.blockedGoals or {}) do add(g) end
    local usable = AC.Usable(T.areas, { T.route, T.arrowHere })
    local slots = AC.Assign(steps, #usable, had)
    for key, slot in pairs(slots) do had[key] = slot end
    for key, slot in pairs(slots) do colors[key] = usable[slot] end
end

-- A step's area colour ({ r, g, b, hex }), or nil when it has no area.
function AC.Of(goal)
    local N, T = ns.nav, ns.theme
    if not (goal and goal.area and N and T) then return nil end
    local cur = N.current
    if cur and cur.goal and (cur.goal == goal or cur.goal.key == goal.key) then return T.route end
    if now.plan ~= N.plan or now.along ~= N.alongGoals or now.blocked ~= N.blockedGoals or now.route ~= T.route.hex or now.areas ~= T.areas
        or now.n ~= #(N.plan or {}) then
        now.plan, now.along, now.blocked, now.route, now.areas, now.n = N.plan, N.alongGoals, N.blockedGoals, T.route.hex, T.areas, #(N.plan or {})
        work(N, T)
    end
    -- (One that isn't on the route, a herb or your professions' place: the professions' violet.)
    return colors[goal.key] or T.profPointer or T.route
end

-- Its hex, for text; nil when it has no area.
function AC.Hex(goal)
    local c = AC.Of(goal)
    return c and c.hex or nil
end
