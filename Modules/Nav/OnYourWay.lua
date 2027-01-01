-- "On your way": what you do while you go to the steps, in the Flow Tracker and at the top of the Flow Router (26.53.37).
--
-- "You've got this nice feature where it shows me what I'm doing, like my focused item, and then the things to do on the
-- way. And then it's also telling me my professions to do ... maybe a different section where we put both of these ...
-- it's like on your way. And it's not a specifically targeted item, but it's just kind of like do while you're doing the
-- other ones ... That way I can hover over them and see like, oh, I see a big group over here. Let me swing by there."
--
-- One source for both windows, so they list the same things in the same words:
--   OW.List      the steps done in passing: the route's spread-out ones (Spread.lua, s.along) and the things nearly
--                everything here drops (RareDrops.lua's groups). The arrow leads to none of them. Where they stand in the
--                plan isn't changed: this is only where they're listed.
--   OW.Groups    what's on your way and has no place in the plan: those groups, and a step done in passing (goal.inPassing:
--                fishing where you are, for its aim: FishPlan.lua, FP.Passing).
--   OW.Row       one's words. The heading says it's on the way, so the row doesn't.
--   OW.Thickest  where most of its mobs stand, in words (its tooltip, everywhere: a stepNote).
--   OW.StopFor   what the world map shows for a step that isn't in the route's order: its spots, and one to begin with.
--   OW.Kinds     what to look for here for your gathering professions, by name (the Flow Tracker's line; the Flow Router
--                has a tab for each profession: ProfDrawer.lua).

local _, ns = ...
local OW = {}
ns.onYourWay = OW
local NONE = {}

OW.TITLE = "On your way"
OW.FEW = 3            -- steps listed before "and N more on the way" (the Flow Tracker's RT.WAYS)
OW.HEAD_H = 14        -- the heading's height in the Flow Tracker (the Flow Router's is a bar you click: M.WAY_HEAD)
OW.NAMES = 5          -- kinds of herb, ore and hide the Flow Tracker's line names
OW.ZONE_EVERY = 30    -- seconds the zone's kinds are kept (they change with the zone and your skill, not as you walk)
OW.SPOTS = 80         -- spots a group of rare things puts on the map (each has its dot: MobSpots.lua, PIN_MAX)

-------------------------------------------------------------------------------
-- The steps
-------------------------------------------------------------------------------
-- Is it on your way where you are now: in your zone, or near you over its border? One in a zone the route comes to later
-- isn't yet: in both windows it stands among that zone's steps until you're there. (Tigers in Stranglethorn Vale, seen
-- from Alterac.)
local inZone = setmetatable({}, { __mode = "k" })   -- [step] = { zone, has it a place there? }
function OW.Here(goal)
    local N = ns.nav
    local p = N:PlayerPos()
    if not (p and p.map and goal.points and goal.points[1]) then return true end
    local zone = N.ZoneOf(p.map) or p.map
    local e = inZone[goal]
    if not e or e.zone ~= zone then
        e = { zone = zone, has = false }
        for _, pt in ipairs(goal.points) do
            if pt.map == nil or pt.map == zone or N.ZoneOf(pt.map) == zone then e.has = true break end
        end
        inZone[goal] = e
    end
    return e.has or ns.spread.Around(goal.points, p) ~= nil
end
-- Is this plan entry listed under the heading? (A plan's first step is where the arrow leads, whatever kind it is.)
function OW.Is(s, i) return (s.along and i > 1 and OW.Here(s.goal)) and true or false end
-- { { i = its place in the plan (nil: it has none), goal, stop } }: the plan's own first, in its order, then the groups.
function OW.List(plan, groups)
    local out = {}
    for i, s in ipairs(plan or {}) do if OW.Is(s, i) then out[#out + 1] = { i = i, goal = s.goal, stop = s } end end
    for _, g in ipairs(groups or {}) do out[#out + 1] = { goal = g } end
    return out
end
-- Pure: which of them a list shows. n: how many; open: "more" was clicked; most: rows there are for them, that row counted
-- -> how many are shown, the row under them ("more", "fewer" or nil)
function OW.Cut(n, open, most)
    if n <= math.min(OW.FEW, most) then return n, nil end
    if open and n <= most - 1 then return n, "fewer" end
    if open then return math.max(0, most - 1), "fewer" end
    return math.max(0, math.min(OW.FEW, most - 1)), "more"
end

-- (26.53.172) A step done in passing: on your way while anything that isn't optional is left; then, or once you put it first
-- yourself, a step like any other. chosen(key): you did (nil: asked of your picks)
function OW.Settle(steps, chosen)
    local busy = false
    for _, g in ipairs(steps) do busy = busy or not (g.along or g.optional) end
    chosen = chosen or function(key) return ns.picks.Is(key) or ns.picks.At(key) ~= nil end
    for _, g in ipairs(steps) do if g.inPassing then g.along = busy and not chosen(g.key) or nil end end
end
function OW.Groups()
    local out = ns.rareDrops.OnWay(true)
    for _, g in ipairs(ns.nav.alongGoals or NONE) do if g.inPassing then out[#out + 1] = g end end
    return out
end
function OW.Row(goal) return ns.nav:FormatStop(0, goal, nil, nil, true) end
-- The same without colours or pictures, for a tooltip's list.
function OW.Plain(goal)
    if goal.rare then return (ns.rareDrops.What(goal)) end
    if goal.inPassing then return goal.text end
    return (ns.spread.What(goal))
end
-- The row that opens the rest, or closes them again: words, tooltip lines. goals: those it stands for.
function OW.MoreWords(goals, open, all)
    local n = #goals
    if open then
        local tip = { "Fewer on the way", "Click: only the first few are listed again." }
        for _, g in ipairs(goals) do tip[#tip + 1] = "- " .. OW.Plain(g) end   -- (no room for these even so)
        return "fewer on the way", tip
    end
    local tip = { string.format("%d more to do on the way", n) }
    for _, g in ipairs(goals) do tip[#tip + 1] = "- " .. OW.Plain(g) end
    tip[#tip + 1] = "Click: list them."
    return string.format("%s%d%s on the way", all and "" or "and ", n, all and "" or " more"), tip
end

-------------------------------------------------------------------------------
-- Where its mobs are
-------------------------------------------------------------------------------
local gathered = {}   -- [group's key .. zone] = { n (places of its steps), points, goal, placed }
-- The step with its places. A group of rare things (RareDrops.lua) has none of its own: those of the steps in it, in the
-- zone of this map, thinned out (nearly everything drops them). -> the step, or one that reads like it with points and area
function OW.Placed(goal, map)
    if goal.inPassing and goal.anywhere then return setmetatable({ points = {} }, { __index = goal }) end   -- (any water here: no place to show)
    if not goal.parts or (goal.points and goal.points[1]) then return goal end
    local N = ns.nav
    local zone = map and N.ZoneOf(map) or nil
    local n = 0
    for _, p in ipairs(goal.parts) do n = n + #(p.points or {}) end
    local key = goal.key .. "|" .. tostring(zone)
    local e = gathered[key]
    if not (e and e.n == n) then
        local all = {}
        for _, p in ipairs(goal.parts) do
            for _, pt in ipairs(p.points or {}) do
                if zone == nil or pt.map == zone or N.ZoneOf(pt.map) == zone then all[#all + 1] = pt end
            end
        end
        e = { n = n, points = (ns.areaShapes.Thin(all, OW.SPOTS)) }
        gathered[key] = e
    end
    if e.goal ~= goal then   -- (the route was gathered again: the same places, its words as they are now)
        e.goal, e.placed = goal, setmetatable({ points = e.points, area = true }, { __index = goal })
    end
    return e.placed
end
-- What the world map shows for a step that isn't in the route's order (one held back, a group): a plan entry of its own,
-- or nil when none of its places is on that map. onMap(pt): is it?
function OW.StopFor(goal, map, onMap)
    local g = OW.Placed(goal, map)
    local p = ns.nav:PlayerPos()
    local first, best, bestD
    for _, pt in ipairs(g.points or {}) do
        if onMap(pt) then
            first = first or pt
            if g ~= goal then break end   -- (a group: the fullest ground first, SH.Thin's order)
            if p and pt.wx and pt.cont == p.cont then
                local d = (pt.wx - p.wx) ^ 2 + (pt.wy - p.wy) ^ 2
                if not bestD or d < bestD then best, bestD = pt, d end
            end
        end
    end
    first = best or first
    return first and { goal = g, point = first } or nil
end

-- Pure: the group most of its spots are in; of two as big, the nearer. patches: AreaShapes.lua's
-- -> the patch, are you in it, yards to its middle
function OW.Thick(patches, wx, wy)
    local best, bestD
    for _, q in ipairs(patches or {}) do
        local d = math.sqrt((q.x - wx) ^ 2 + (q.y - wy) ^ 2)
        if not best or q.n > best.n or (q.n == best.n and d < bestD) then best, bestD = q, d end
    end
    if not best then return nil end
    return best, ns.areaShapes.Inside(best.edge, wx, wy), bestD
end
-- Pure: its words. n: spots in it; total: spots in all; groups: how many there are; way: "northwest"; counted: n is mobs' places
function OW.ThickWords(n, total, groups, here, yards, way, counted)
    local where = here and "right here, around you" or string.format("about %d yd%s", math.max(10, math.floor(yards / 10 + 0.5) * 10), way and (" " .. way .. " of you") or " from you")
    if groups == 1 then
        return counted and total > 1 and string.format("All %d of its places are together, %s.", total, where) or string.format("Where they are: %s.", where)
    end
    return string.format("The biggest group: %s%s.", where, counted and string.format(", %d of the %d places they stand", n, total) or "")
end
function OW.Thickest(goal, p)
    if not (p and p.wx) then return nil end
    local g = OW.Placed(goal, p.map)
    local patches = ns.areaShapes.Patches(g, p.cont)
    local q, here, d = OW.Thick(patches, p.wx, p.wy)
    if not q then return nil end
    local total = 0
    for _, o in ipairs(patches) do total = total + o.n end
    local east, south = ns.nav:Offset(p, q.x, q.y)
    return OW.ThickWords(q.n, total, #patches, here, d, ns.dungeons.Compass(east, south), g == goal)
end
ns:Register("stepNote", "thickest", { order = 8, lines = function(goal)
    if not (goal.rare and goal.along) and not ns.spread.IsAlong(goal.key) then return nil end
    local s = OW.Thickest(goal, ns.nav:PlayerPos())
    return s and { s } or nil
end })

-------------------------------------------------------------------------------
-- Your professions here
-------------------------------------------------------------------------------
-- Pure: what to look for, in the order to say it: what's near you first, then the rest of the zone; in each what you need
-- or what raises your skill first; the zone's by turns, so each of your professions gets named.
--   counts: Nearby.lua's ({ name, prof, n, skillUp }); zone: { { name, prof, up } }, the best of each profession first;
--   need: { [name] = true }
-- -> { { name, prof, n (spots near you, or nil), up, need } }
function OW.Kinds(counts, zone, need)
    local near, wanted, rest, seen = {}, {}, {}, {}
    need = need or {}
    for _, e in ipairs(counts or {}) do
        seen[e.name] = true
        near[#near + 1] = { name = e.name, prof = e.prof, n = e.n, up = e.skillUp or nil, need = need[e.name], at = #near }
    end
    table.sort(near, function(a, b)
        local wa, wb = (a.need or a.up) and true or false, (b.need or b.up) and true or false
        if wa ~= wb then return wa end
        return a.at < b.at
    end)
    local turn = {}
    for _, k in ipairs(zone or {}) do
        if not seen[k.name] then
            seen[k.name] = true
            local list = (k.up or need[k.name]) and wanted or rest
            local id = (list == wanted and "w" or "r") .. k.prof
            turn[id] = (turn[id] or 0) + 1
            list[#list + 1] = { name = k.name, prof = k.prof, up = k.up or nil, need = need[k.name], turn = turn[id], at = #list }
        end
    end
    local function byTurn(a, b) if a.turn ~= b.turn then return a.turn < b.turn end return a.at < b.at end
    table.sort(wanted, byTurn); table.sort(rest, byTurn)
    for _, list in ipairs({ wanted, rest }) do for _, k in ipairs(list) do near[#near + 1] = k end end
    return near
end
-- Pure: the line: "[herb] Goldthorn x3 +skill, Fadeleaf, [ore] Iron Deposit". A picture where the profession changes.
-- drop: a quest something near you drops the start of ({ item, mob }), first; max: names at most. nil: nothing.
function OW.KindLine(kinds, drop, max)
    local parts, icon = {}, nil
    if drop then parts[1] = ns.nearby.DropWords(drop) end
    for i, k in ipairs(kinds or {}) do
        if i > (max or OW.NAMES) then break end
        local pic = k.prof ~= icon and string.format("|T%s:12:12|t ", OW.Icon(k.prof)) or ""
        icon = k.prof
        parts[#parts + 1] = pic .. k.name .. (k.n and string.format(" x%d", k.n) or "") .. (k.n and k.up and " |cff40ff40+skill|r" or "")
    end
    return #parts > 0 and table.concat(parts, ", ") or nil
end
function OW.Icon(prof) return ns.nearby.ICON[prof] or ns.disposition and ns.disposition.PROF_ICON[prof] or "" end

-- What this zone has for your gathering professions (ZoneGather.lua), without what isn't something to look out for: the
-- beasts not tried yet, and fish.
local zone = { at = -100 }
function OW.ZoneKinds()
    local NB = ns.nearby
    local p = NB.Enabled() and NB.ProfsOn() and ns.nav:PlayerPos() or nil
    if not p then return NONE end
    local now = GetTime()
    if zone.list and zone.map == p.map and now - zone.at < OW.ZONE_EVERY then return zone.list, zone.need end
    local out = {}
    for _, m in ipairs(ns.zoneGather.Now()) do
        if m.prof ~= "Fishing" then
            for _, k in ipairs(m.kinds) do
                if not k.apart then out[#out + 1] = { name = k.id or k.name, prof = m.prof, up = k.up == true } end
            end
        end
    end
    -- What your route has you get (a quest's herbs, a recipe's ore): the kinds it comes from.
    local need, wants = {}, {}
    for _, r in ipairs((ns.trader.Needs())) do if r.id then wants[r.id] = true end end
    if next(wants) then
        for name, id in pairs(ns.nearby.Items(function(id) return ns.api.ItemInfo and (ns.api.ItemInfo(id)) or nil end)) do
            if wants[id] then need[name] = true end
        end
    end
    zone.at, zone.map, zone.list, zone.need = now, p.map, out, need
    return out, need
end
function OW.ForgetZone() zone.at = -100 end
ns:On("SKILL_LINES_CHANGED", function() OW.ForgetZone() end)

-- The professions' line now. -> words (nil: none), the kinds, Nearby.lua's counts, a quest's drop near you
local prof = {}   -- (put together again only when what it's made of is: the Flow Tracker asks every time it's drawn)
function OW.Prof()
    local _, counts, drop = ns.nearby.Now()
    local ok, list, need = pcall(OW.ZoneKinds)
    if not ok then
        ns.problems.Note("data", "what this zone has for your professions", tostring(list))
        list, need, zone.at, zone.map, zone.list = {}, {}, GetTime(), nil, nil
    end
    if not prof.kinds or prof.counts ~= counts or prof.list ~= list or prof.drop ~= drop then
        prof.counts, prof.list, prof.drop, prof.kinds = counts, list, drop, OW.Kinds(counts, list, need)
        prof.line = OW.KindLine(prof.kinds, drop)
    end
    return prof.line, prof.kinds, counts, drop
end
