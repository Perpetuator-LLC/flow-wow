-------------------------------------------------------------------------------
-- Flow - Nav/DungeonNow.lua (26.52.73)
-- Which dungeon is it about now? One answer for Flow Dungeon Map, Flow Dungeon Quests, the Flow Tracker's
-- map button and the Flow Dungeon Map key, opened without a dungeon named.
--
-- "When I click on flow dungeon map, it's empty and just shows like wetlands. I don't know why." Four wings of
-- Scarlet Monastery came next on the route; the map opened on Excavation Site: Wetlands, a run still ticked with
-- every quest in it done, because it was first in the saved set (sorted by a number). Flow Dungeon Quests had a
-- rule of its own (the run prepared last). Now, in this order (N.Order):
--   the dungeon you're in;
--   the run whose entrance comes first on your route, else the first with any step on it;
--   another run you ticked with quests left for you, then one you ticked that has none for you;
--   a run you've finished only when there's nothing else.
--
-- And the dungeons to pick from (N.Groups): yours first, then those near your level, then the rest A to Z, and
-- apart the names Questie carries that this game says nothing about (Black Temple, Firelands).
-------------------------------------------------------------------------------

local _, ns = ...
local N = {}
ns.dungeonNow = N

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- The ticked runs, best first. runs: { { key, dungeon, name, finished, empty } } (D:Run's), in their saved order;
-- plan: the route's steps in order ({ goal } each); topOf(goal) -> the dungeon a step is for.
function N.Order(runs, plan, topOf)
    local door, step = {}, {}
    for i, s in ipairs(plan or {}) do
        local g = s.goal
        local key = type(g) == "table" and type(g.key) == "string" and g.key:match("^dungeon:(.+)$")
        if key and not door[key] then door[key] = i end
        local top = topOf and g and topOf(g)
        if top ~= nil and not step[top] then step[top] = i end
    end
    local rank, out = {}, {}
    for i, run in ipairs(runs or {}) do
        local r
        if run.finished then r = 5e6
        elseif door[tostring(run.key)] then r = door[tostring(run.key)] * 1000
        elseif run.empty then r = 4e6
        elseif step[run.dungeon] then r = 2e6 + step[run.dungeon] * 1000
        else r = 3e6 end
        out[i], rank[run] = run, r + i
    end
    table.sort(out, function(a, b) return rank[a] < rank[b] end)
    return out
end

-- The dungeons to pick from, in groups. list: { { name, quests, lo, hi, known } } (N.List); o: { level, inside (its
-- name), route = { names, first on your route first }, log = { [name] = quests of it in your log }, near(lo, hi) -> bool }
-- -> { yours, near, rest, other }, each { { name, lo, hi, why } }
function N.Groups(list, o)
    local g = { yours = {}, near = {}, rest = {}, other = {} }
    local at, by = {}, {}
    for _, e in ipairs(list or {}) do by[e.name] = e end
    local function mine(name, why)
        if not name or at[name] then return end
        at[name] = true
        local e = by[name] or {}
        g.yours[#g.yours + 1] = { name = name, lo = e.lo, hi = e.hi, why = why }
    end
    mine(o.inside, "you're in it")
    for _, name in ipairs(o.route or {}) do mine(name, "on your route") end
    local logged = {}
    for name in pairs(o.log or {}) do logged[#logged + 1] = name end
    table.sort(logged, function(a, b)
        if o.log[a] ~= o.log[b] then return o.log[a] > o.log[b] end
        return a < b
    end)
    for _, name in ipairs(logged) do mine(name, o.log[name] .. (o.log[name] == 1 and " quest" or " quests") .. " in your log") end
    for _, e in ipairs(list or {}) do
        if not at[e.name] then
            local t = not e.known and g.other or (o.near(e.lo, e.hi) and g.near or g.rest)
            t[#t + 1] = { name = e.name, lo = e.lo, hi = e.hi }
        end
    end
    local function byName(a, b) return a.name < b.name end
    table.sort(g.rest, byName); table.sort(g.other, byName)
    table.sort(g.near, function(a, b)
        if a.lo ~= b.lo then return (a.lo or 99) < (b.lo or 99) end
        return a.name < b.name
    end)
    return g
end

-- Does this game have the dungeon, as far as Flow can tell? Its group finder lists levels for it, Questie has quests
-- or boss levels there, or you've been inside. (Nothing of the kind for the dungeons of later expansions.)
function N.Known(e, been) return (e.quests or 0) > 0 or e.lo ~= nil or been == true end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
-- The ticked runs (D:Run tables), best first.
function N.Runs()
    local D = ns.dungeons
    local ok, out = pcall(function()
        local runs = {}
        for _, key in ipairs(D:PreparedKeys()) do
            local run = D:Run(key)
            if run and run.name then runs[#runs + 1] = run end
        end
        return N.Order(runs, ns.nav and ns.nav.plan, D.TopOfGoal)
    end)
    if not ok then ns:Log("dungeon", "which dungeon now: " .. tostring(out)) return {} end
    return out
end
-- The dungeon now: its key in Flow's dungeon list, and the run (nil when it's the one you're in). nil: none.
function N.Key()
    local D = ns.dungeons
    local ok, here = pcall(D.Current)
    if ok and here then return here end
    local run = N.Runs()[1]
    if run then return run.dungeon, run end
    return nil
end

-- Every dungeon to pick from: Questie's, and any you've been inside.
function N.List()
    local out, seen = {}, {}
    local been = ns.db.dungeonMaps or {}
    local ok, all = pcall(function() return ns.dungeons:Every() end)
    for _, e in ipairs(ok and all or {}) do
        seen[e.name] = true
        e.known = N.Known(e, been[e.name] ~= nil)
        out[#out + 1] = e
    end
    for name in pairs(been) do
        if type(name) == "string" and not seen[name] then out[#out + 1] = { name = name, quests = 0, known = true } end
    end
    return out
end
function N.GroupsNow()
    local D, level = ns.dungeons, UnitLevel("player")
    local inside = ns.dungeonMap.Inside()
    local route, log, list, nameOf = {}, {}, N.List(), {}
    for _, e in ipairs(list) do if e.key ~= nil then nameOf[e.key] = e.name end end
    -- (A run is a wing: the dungeon it's in is what the list has, once.)
    for _, run in ipairs(N.Runs()) do route[#route + 1] = nameOf[run.dungeon] or run.name end
    for _, q in ipairs(ns.quests and ns.quests.LogEntries and ns.quests.LogEntries() or {}) do
        local name = D.Of(q.id)
        if name then log[name] = (log[name] or 0) + 1 end
    end
    return N.Groups(list, { level = level, inside = inside, route = route, log = log,
        near = function(lo, hi) return lo ~= nil and D.Band(lo, hi, level) == "now" end })
end
