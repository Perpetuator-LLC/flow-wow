-------------------------------------------------------------------------------
-- Flow - Quests/GiverEnds.lua
-- The ends of a walking giver's path: which end each quest is offered at,
-- where the group was seen, and when it comes round again (26.51.7).
--
-- A level 35 druid in Desolace found the caravan sitting at the south end of
-- its road, by the goblin vendor: "Flow just keeps pointing me to the
-- beginning of the escort, not down here at the bottom of the trail where
-- they're sitting. Last time they disappeared at the end and came back
-- offering a different quest. Just make sure Flow's directing me to the right
-- spawn location: if I need to run up there, it'd be great to know that now."
--
-- Flow's step was right (Bodyguard for Hire, where Cork's path starts: the
-- north end), but nothing on it said so where the player stood, and nothing
-- said the other end gives another quest. A group that walks back and forth
-- has one giver at each end (the quest data puts each giver's spawn there),
-- and each quest is offered only at its own end. So, for any giver who walks
-- a path, from the quest data and what the game showed:
--   * the path's ends: every giver's start on that path (WG.Companions), or
--     the start and the path's farthest point for a giver who walks alone;
--     each end named by its side ("the north end"), from the map;
--   * a step at its giver's end says which end, and when the group was seen
--     somewhere it isn't offered (a sighting or a talk: at the other end, or
--     out on the road), says so plainly and names what the other end offers;
--   * every sighting and talk at an end is a visit (account facts, walkers):
--     two visits at one end make a lap, one at each end half of one; once a
--     lap is known the step says when they're next at its end. A despawn and
--     respawn shows as a new GUID for the same NPC: kept as "reset" there.
--     The lap times are shared (W lines, share-facts.ps1); the clock times
--     aren't (they're this realm's);
--   * two escorts on one path, one at each end, both on your route: each step
--     says to take them in one trip; one past your usual quest levels comes
--     onto the route with the other (GE.CycleMates).
-- Nothing here names a quest, an NPC or a zone: it reads the quest data and
-- what the game showed.
-------------------------------------------------------------------------------

local _, ns = ...
local GE = {}
ns.giverEnds = GE

GE.END_YARDS = 150      -- at least this near an end is "at that end"
GE.END_SHARE = 0.25     -- or within this share of the distance between the ends (a stop isn't right on the spawn)
GE.VISIT_GAP = 900      -- seconds: sightings at one end closer than this are one visit
GE.MIN_LAP, GE.MAX_LAP = 1200, 4 * 3600     -- a lap (one end back to it) is believed between these
GE.MIN_HALF, GE.MAX_HALF = 600, 2 * 3600    -- one end to the other
GE.HERE_SECS = 900      -- a sighting this recent says where the group is now
GE.STALE = 6 * 3600     -- visits older than this predict nothing
GE.GRACE = 300          -- an arrival this far past still counts as "about now"
GE.CYCLE_ABOVE = 1      -- levels past your usual limit for an escort walked with one on your route

GE.groups = {}          -- npc id -> { gid, ends } (the last gather)
GE.shown = {}           -- group id -> where the last gather thought the group was ("road", an end's key, "none")
GE.last = {}            -- quest id -> what the last gather said (diagnostics)

local function clock(t) return date and date("%H:%M", t) or tostring(t) end
local function toWorldDefault(map, x, y)
    if ns.nav and ns.nav.ToWorld then return ns.nav:ToWorld(map, x, y) end
    return nil
end
local function yards(a, b, toWorld)
    if ns.whoGives and ns.whoGives.Yards then return ns.whoGives.Yards(a, b, toWorld or toWorldDefault) end
    return nil
end

-------------------------------------------------------------------------------
-- The ends
-------------------------------------------------------------------------------

-- Pure: "north", "south", "east" or "west": the side `a` is on, seen from `b` (map spots { map, x, y }, 0-1).
-- Measured in yards when the map says how big it is (a map is seldom square), else in map units.
function GE.Side(a, b, toWorld)
    if not (type(a) == "table" and type(b) == "table" and a.map and a.map == b.map and a.x and b.x) then return nil end
    local dx = yards(a, { map = a.map, x = b.x, y = a.y }, toWorld)
    local dy = yards(a, { map = a.map, x = a.x, y = b.y }, toWorld)
    if not (dx and dy) then dx, dy = math.abs(a.x - b.x), math.abs(a.y - b.y) end
    if dx < 1e-6 and dy < 1e-6 then return nil end
    if dy >= dx then return a.y < b.y and "north" or "south" end
    return a.x > b.x and "east" or "west"
end

-- Pure: a key for an end's spot, the same each gather (spawns don't move).
function GE.Key(spot)
    return string.format("%s:%d:%d", tostring(spot.map), math.floor(spot.x * 1000 + 0.5), math.floor(spot.y * 1000 + 0.5))
end

-- Pure: the ends of giver `st`'s path.
--   group: WG.Companions' entry for the path ({ [npc] = { name, spawns, quests } }), or nil;
--   startOf(spawns) -> map spot; pathSpots: the path as map spots (for the far end of one who walks alone).
-- -> { { key, spot, side, givers = { { npc, name, quests = { { id, name, level } } } } }, ... }, radius (yards), mine (index)
function GE.Ends(st, quest, title, group, startOf, pathSpots, toWorld)
    if type(st) ~= "table" or not startOf then return nil end
    local ends = {}
    local function add(spot, npc, name, quests)
        if type(spot) ~= "table" or not (spot.map and spot.x and spot.y) then return nil end
        for i, e in ipairs(ends) do
            local d = yards(spot, e.spot, toWorld)
            if (d and d <= GE.END_YARDS) or (not d and e.spot.map == spot.map and math.abs(e.spot.x - spot.x) < 0.02 and math.abs(e.spot.y - spot.y) < 0.02) then
                if npc then e.givers[#e.givers + 1] = { npc = npc, name = name, quests = quests or {} } end
                return i
            end
        end
        ends[#ends + 1] = { spot = spot, key = GE.Key(spot), givers = npc and { { npc = npc, name = name, quests = quests or {} } } or {} }
        return #ends
    end
    local own = type(group) == "table" and group[st.id] or nil
    local mine = add(st.spawns and startOf(st.spawns) or nil, st.id, st.name,
        own and own.quests or { { id = quest, name = title } })
    if not mine then return nil end
    local ids = {}
    for id in pairs(type(group) == "table" and group or {}) do if id ~= st.id then ids[#ids + 1] = id end end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local who = group[id]
        add(who.spawns and startOf(who.spawns) or nil, id, who.name, who.quests)
    end
    -- Walking alone (or every giver at one end): the path's farthest point is the other end.
    if #ends == 1 and type(pathSpots) == "table" then
        local far, fd
        for _, p in ipairs(pathSpots) do
            local d = yards(p, ends[1].spot, toWorld)
            if d and (not fd or d > fd) then far, fd = p, d end
        end
        if far and fd > GE.END_YARDS * 2 then add(far) end
    end
    -- Each end's side, seen from the end farthest from it; the radius from the nearest two.
    local near
    for i, e in ipairs(ends) do
        local far, fd
        for j, o in ipairs(ends) do
            if i ~= j then
                local d = yards(e.spot, o.spot, toWorld)
                if d and (not fd or d > fd) then far, fd = o, d end
                if d and (not near or d < near) then near = d end
            end
        end
        e.side = far and GE.Side(e.spot, far.spot, toWorld) or nil
    end
    local radius = math.max(GE.END_YARDS, near and near * GE.END_SHARE or 0)
    return ends, radius, mine
end

-- Pure: which end a spot is at (its index), or nil (out on the road between them).
function GE.Where(spot, ends, radius, toWorld)
    local best, bd
    for i, e in ipairs(type(ends) == "table" and ends or {}) do
        local d = yards(spot, e.spot, toWorld)
        if d and d <= (radius or GE.END_YARDS) and (not bd or d < bd) then best, bd = i, d end
    end
    return best
end

-- Pure: an end in words: "the north end of their path (Kormek's Hut, 66.5, 37.5)".
function GE.EndWords(e, sub)
    if type(e) ~= "table" then return "the other end of their path" end
    local name = (type(sub) == "string" and sub ~= "") and (sub .. ", ") or ""
    return string.format("the %s of their path (%s%.1f, %.1f)", e.side and (e.side .. " end") or "other end", name, e.spot.x * 100, e.spot.y * 100)
end

local function names(givers, sep)
    local n = {}
    for _, g in ipairs(givers or {}) do if g.name then n[#n + 1] = g.name end end
    return table.concat(n, sep or " and ")
end

-- Pure: what the others at end `e` offer, but quest `quest`: 'Rigger Gizelton offers "Gizelton Caravan"', or nil.
function GE.Offers(e, quest)
    local parts = {}
    for _, g in ipairs(type(e) == "table" and e.givers or {}) do
        local qs = {}
        for _, q in ipairs(g.quests or {}) do
            if q.id ~= quest and q.name then qs[#qs + 1] = '"' .. q.name .. '"' end
        end
        if #qs > 0 then parts[#parts + 1] = string.format("%s offers %s", g.name or "another", table.concat(qs, " and ")) end
    end
    return #parts > 0 and table.concat(parts, "; ") or nil
end

-- Pure: the step's line when the group was seen where this quest isn't offered, or nil.
--   ends, mine: GE.Ends; at: the end they were seen at (an index) or nil (out on the road); seenT: when;
--   here: you're at the end they were seen at now; subs: { [end key] = subzone name } (learned from visits).
-- "Bodyguard for Hire is offered at the north end of their path (66.5, 37.5), by Cork Gizelton: the arrow points
--  there. Here at the south end (seen 16:36), Rigger Gizelton offers "Gizelton Caravan"."
function GE.WrongEndLine(title, ends, mine, at, seenT, here, subs)
    local m = type(ends) == "table" and ends[mine] or nil
    if not m or at == mine then return nil end
    subs = subs or {}
    local first = string.format('"%s" is offered only at %s, by %s: the arrow points there.', title or "This quest",
        GE.EndWords(m, subs[m.key]), names(m.givers) ~= "" and names(m.givers) or "its giver")
    if not at then
        return first .. string.format(" You saw them out on their path at %s, between the ends: they don't offer it on the way.", clock(seenT))
    end
    local o = ends[at]
    local lead = string.format(" %s the %s (seen %s)", here and "Here at" or "At", o.side and (o.side .. " end") or "other end", clock(seenT))
    local offers = GE.Offers(o, nil)
    if offers then return first .. lead .. ", " .. offers .. "." end
    return first .. lead .. ", they don't offer it."
end

-------------------------------------------------------------------------------
-- Visits, laps and resets (account facts: ns.db.facts.walkers)
-------------------------------------------------------------------------------

-- Pure enough: a sighting (or talk) of `npc` of group `gid` at end `endKey` (nil: out on the road), at `now`.
--   store: ns.db.facts.walkers ({ [gid] = { period, half, ends = { [key] = { at, last, prev, reset, offered, sub,
--   side, map, x, y } }, guids = { [npc] = guid }, road } }); e: the end ({ spot, side }) or nil; guid: the unit's GUID
--   (a new one for the same NPC means they despawned and came back); offered: quests were on offer.
-- -> the group's record, and "reset" when a reset was seen.
function GE.NoteVisit(store, gid, endKey, e, sub, npc, guid, now, offered)
    if type(store) ~= "table" or not gid or not now then return nil end
    local r = store[gid] or {}
    store[gid] = r
    r.ends, r.guids = r.ends or {}, r.guids or {}
    local reset
    if npc and type(guid) == "string" and guid ~= "" then
        local was = r.guids[npc]
        if was and was ~= guid then reset = "reset" end
        r.guids[npc] = guid
    end
    if not endKey then r.road = now return r, reset end
    local v = r.ends[endKey] or {}
    r.ends[endKey] = v
    if v.last and now - v.last <= GE.VISIT_GAP and now >= v.last then
        v.last = now
    else
        if v.at then
            local lap = now - v.at
            -- (26.51.26) The quickest seen: a longer gap may hold laps nobody saw (17:12 and 20:45 at one end made "a lap of
            -- 213 min" of an evening the player was elsewhere; the caravan came back by in 14).
            if lap >= GE.MIN_LAP and lap <= GE.MAX_LAP and (not r.period or lap < r.period) then r.period = lap end
        end
        local other
        for k, o in pairs(r.ends) do
            if k ~= endKey and type(o) == "table" and o.at and o.at < now and (not other or o.at > other) then other = o.at end
        end
        if other then
            local half = now - other
            if half >= GE.MIN_HALF and half <= GE.MAX_HALF then r.half = half end
        end
        v.prev, v.at, v.last = v.at, now, now
    end
    if type(sub) == "string" and sub ~= "" then v.sub = sub end
    if type(e) == "table" and e.spot then v.side, v.map, v.x, v.y = e.side, e.spot.map, e.spot.x, e.spot.y end
    if reset then v.reset = now end
    if offered then v.offered = now end
    return r, reset
end

-- Pure: seconds until the group is next at end `endKey` (0: about now), or nil when Flow hasn't seen enough.
--   rec: your record (GE.NoteVisit's); shared: { period, half } that came with Flow, or nil.
function GE.Next(rec, shared, endKey, now)
    if type(rec) ~= "table" or not now then return nil end
    shared = type(shared) == "table" and shared or {}
    local lap = rec.period or (rec.half and rec.half * 2) or shared.period or (shared.half and shared.half * 2)
    local half = rec.half or shared.half or (lap and lap / 2)
    local v = rec.ends and rec.ends[endKey]
    if type(v) == "table" and v.last and now - v.last <= GE.VISIT_GAP and now >= v.last then return 0 end
    local base
    if type(v) == "table" and v.at then base = v.at end
    -- Seen at another end since: half a lap after that.
    local other
    for k, o in pairs(rec.ends or {}) do
        if k ~= endKey and type(o) == "table" and o.at and (not other or o.at > other) then other = o.at end
    end
    if other and half and (not base or other > base) then base = other + half end
    if not base or now - base > GE.STALE then return nil end
    if base >= now - GE.GRACE then return math.max(0, base - now) end
    if not lap then return nil end
    local n = base
    while n < now - GE.GRACE do n = n + lap end
    return math.max(0, n - now)
end

-- Pure: the step's line about when they're next at its end, or nil.
function GE.NextLine(side, secs, lap, half)
    if not secs then return nil end
    local how = lap and string.format("they come round about every %d min, from what Flow has seen", math.floor(lap / 60 + 0.5))
        or half and string.format("the walk from one end to the other took about %d min, from what Flow has seen", math.floor(half / 60 + 0.5))
        or "from what Flow has seen"
    local where = side and ("the " .. side .. " end") or "its end"
    if secs <= 120 then return string.format("They should be at %s about now (%s).", where, how) end
    return string.format("Next at %s in about %d min (%s).", where, math.floor(secs / 60 + 0.5), how)
end

-------------------------------------------------------------------------------
-- On the step
-------------------------------------------------------------------------------

-- The latest sighting or talk of anyone in the group: { map, x, y, t, npc } or nil.
local function latest(givers, seenOf, talkOf)
    local best
    for _, g in ipairs(givers) do
        for _, rec in ipairs({ seenOf and seenOf(g.npc) or false, talkOf and talkOf(g.npc) or false }) do
            if type(rec) == "table" and rec.t and rec.map and (not best or rec.t > best.t) then
                best = { map = rec.map, x = rec.x, y = rec.y, t = rec.t, npc = g.npc }
            end
        end
    end
    return best
end

-- A walking giver's pickup step told which end it's at, where the group was seen and when it's next there
-- (changes `g` in place; WG.Decorate calls it for a step at its giver's end).
--   q: the quest source's entry; points(spawnTables) -> map spots; path: WG.PathSpawns(waypoints);
--   opts: { companions, toWorld, here (your spot), now, seenOf(npc), talkOf(npc), store, shared (tests) }.
-- -> the end's side ("north") or nil
function GE.Decorate(g, q, points, path, opts)
    local st = type(q) == "table" and q.starter or nil
    if type(g) ~= "table" or type(st) ~= "table" or not st.id then return nil end
    opts = opts or {}
    local WG = ns.whoGives
    local toWorld = opts.toWorld
    local key = WG and WG.PathKey(st.waypoints)
    local group = key and type(opts.companions) == "table" and opts.companions[key] or nil
    local startOf = points and function(sp) local p = points({ sp }) return p and p[1] or nil end or nil
    local pathSpots
    local okP, sp = pcall(function() return points and path and points({ path }) or nil end)
    if okP then pathSpots = sp end
    local ends, radius, mine = GE.Ends(st, q.id, g.title, group, startOf, pathSpots, toWorld)
    if not ends or #ends < 2 then return nil end
    -- A step seen to be offered somewhere: the end nearest that spot.
    if g.offerAt == "seen" and type(g.points) == "table" and g.points[1] then mine = GE.Where(g.points[1], ends, radius, toWorld) end
    if not mine then return nil end
    -- The group is known by its lowest NPC id; everyone in it is watched (a sighting of any of them says where it is).
    local gid = st.id
    for _, e in ipairs(ends) do for _, gv in ipairs(e.givers) do if gv.npc < gid then gid = gv.npc end end end
    for _, e in ipairs(ends) do for _, gv in ipairs(e.givers) do
        if WG then WG.watch[gv.npc] = WG.watch[gv.npc] or gv.name or true end
        GE.groups[gv.npc] = { gid = gid, ends = ends, radius = radius }
    end end
    local m = ends[mine]
    g.walkGroup, g.walkEnd, g.walkSide = gid, m.key, m.side
    local now = opts.now or time()
    local store = opts.store or (ns.db and ns.db.facts and ns.db.facts.walkers) or {}
    local rec = store[gid]
    local subs = {}
    for k, v in pairs(type(rec) == "table" and rec.ends or {}) do if type(v) == "table" and v.sub then subs[k] = v.sub end end
    g.details = g.details or {}
    local lines = {}
    -- Where the group was seen last.
    local everyone = {}
    for _, e in ipairs(ends) do for _, gv in ipairs(e.givers) do everyone[#everyone + 1] = gv end end
    local seen = latest(everyone, opts.seenOf or WG.Seen, opts.talkOf or WG.Talk)
    local shownAs = "none"
    if seen and now - seen.t <= GE.HERE_SECS then
        local at = GE.Where(seen, ends, radius, toWorld)
        shownAs = at and ends[at].key or "road"
        if at ~= mine then
            local here = at and type(opts.here) == "table" and GE.Where(opts.here, ends, radius, toWorld) == at
            lines[#lines + 1] = GE.WrongEndLine(g.title, ends, mine, at, seen.t, here, subs)
            GE.last[q.id] = string.format("at the %s end; the group seen %s at %s", tostring(m.side),
                at and ("at the " .. tostring(ends[at].side) .. " end") or "out on the road", clock(seen.t))
        else
            lines[#lines + 1] = string.format("They're at %s: seen there at %s.", GE.EndWords(m, subs[m.key]), clock(seen.t))
            GE.last[q.id] = string.format("at the %s end; the group seen there at %s", tostring(m.side), clock(seen.t))
        end
    else
        GE.last[q.id] = string.format("at the %s end; the group not seen lately", tostring(m.side))
    end
    GE.shown[gid] = shownAs
    -- When they're next there.
    local shared = opts.shared or (ns.facts and ns.facts.Shared and ns.facts.Shared().walkers or {})[gid]
    local secs = GE.Next(rec, shared, m.key, now)
    local lap = type(rec) == "table" and rec.period or (type(shared) == "table" and shared.period) or nil
    local half = type(rec) == "table" and rec.half or (type(shared) == "table" and shared.half) or nil
    -- (26.51.26) Not when Flow has seen them come back by itself (WalkerLog.lua says that, from what was seen).
    local nl = not opts.quietNext and secs and secs > 0 and GE.NextLine(m.side, secs, lap, half) or nil
    if nl then lines[#lines + 1] = nl end
    for i = #lines, 1, -1 do table.insert(g.details, 1, lines[i]) end
    return m.side
end

-------------------------------------------------------------------------------
-- Seen in the game
-------------------------------------------------------------------------------

-- A sighting (pointed at, targeted, a nameplate) or talk with `npc`, you at `pos` (they're within reach).
-- Kept as a visit when they're of a group whose ends are known; a change of where the group is gathers again.
function GE.Sighted(npc, pos, sub, guid, now, offered)
    local grp = npc and GE.groups[npc]
    if not (grp and type(pos) == "table" and pos.map and ns.db and ns.db.facts) then return end
    ns.db.facts.walkers = ns.db.facts.walkers or {}
    local at = GE.Where(pos, grp.ends, grp.radius)
    local e = at and grp.ends[at] or nil
    local _, reset = GE.NoteVisit(ns.db.facts.walkers, grp.gid, e and e.key or nil, e, sub, npc, guid, now, offered)
    if reset and ns.Log then
        ns:Log("facts", string.format("npc %s came back (a new spawn) at %s", tostring(npc), e and ("the " .. tostring(e.side) .. " end") or "the road"))
    end
    local where = e and e.key or "road"
    if GE.shown[grp.gid] ~= where then
        GE.shown[grp.gid] = where
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a walking giver's group seen") end
    end
end

-------------------------------------------------------------------------------
-- Two escorts on one path
-------------------------------------------------------------------------------

-- Pure: the quests one level past your usual limit (GE.CYCLE_ABOVE) that come onto the route because an escort
-- on your route walks the same path from another giver: you go with the group anyway.
--   list: the quest source's list; wanted(q) -> on the route as it is; ceiling: the usual limit;
--   isEscort(raw) -> an escort. -> { [quest id] = the other quest's name }
function GE.CycleMates(list, wanted, ceiling, isEscort)
    local WG = ns.whoGives
    local byKey = {}
    for _, q in ipairs(list or {}) do
        local st = type(q) == "table" and q.starter or nil
        if st and st.id and wanted(q) and isEscort(q.raw) then
            local key = WG.PathKey(st.waypoints)
            if key then
                byKey[key] = byKey[key] or {}
                byKey[key][st.id] = q.name or true
            end
        end
    end
    local out = {}
    if not next(byKey) then return out end
    for _, q in ipairs(list or {}) do
        local st = type(q) == "table" and q.starter or nil
        local lv = type(q) == "table" and q.level or 0
        if st and st.id and st.spawns and lv > ceiling and lv <= ceiling + GE.CYCLE_ABOVE and not wanted(q) and isEscort(q.raw) then
            local mates = byKey[WG.PathKey(st.waypoints) or ""]
            for npc, name in pairs(mates or {}) do
                if npc ~= st.id then out[q.id] = type(name) == "string" and name or "the other escort" end
            end
        end
    end
    return out
end

-- Pure: the line on such a quest's step.
function GE.MateLine(level, ceiling, other)
    return string.format('Level %d, one past the quests Flow usually gives you (up to %d): on your route because it walks the same road as "%s", '
        .. "so you're there anyway. It's a harder escort: take it with the other, in one trip.", level or 0, ceiling or 0, other or "?")
end

-- The steps of escorts on one path, one at each end, all on your route: each says to take them in one trip
-- (changes the goals in place). -> how many steps were told
function GE.OneTrip(goals)
    local by = {}
    for _, g in ipairs(type(goals) == "table" and goals or {}) do
        if type(g) == "table" and g.walkGroup and g.walkEnd and g.escortQuest and not g.blockedBy then
            by[g.walkGroup] = by[g.walkGroup] or {}
            table.insert(by[g.walkGroup], g)
        end
    end
    local told = 0
    for _, list in pairs(by) do
        local ends = {}
        for _, g in ipairs(list) do ends[g.walkEnd] = true end
        local n = 0
        for _ in pairs(ends) do n = n + 1 end
        if n >= 2 then
            local parts = {}
            for _, g in ipairs(list) do
                parts[#parts + 1] = string.format('"%s" (%s, %s)', g.title or "?", g.giver or "?", g.walkSide and ("the " .. g.walkSide .. " end") or "its end")
            end
            local line = "Both on your route, one at each end of their path: " .. table.concat(parts, " and ")
                .. ". Take one, go with them to the other end, and take the other there for the way back: both in one trip."
            for _, g in ipairs(list) do
                g.details = g.details or {}
                table.insert(g.details, math.min(2, #g.details + 1), line)
                g.oneTrip = true
                told = told + 1
            end
        end
    end
    return told
end

-------------------------------------------------------------------------------
-- Shared and in the diagnostics
-------------------------------------------------------------------------------

-- Pure: "W|npcID|lap|half" lines (seconds; 0 when not known), one a group with something known.
-- (26.51.26) "W|npcID|lap|half|back|way" when Flow saw them come back by the other way (back, seconds) or the way they
-- were heading when they offered their quest (north, south, east, west): WalkerLog.lua. The four-field line otherwise.
local WAYS = { north = true, south = true, east = true, west = true }
function GE.ShareLines(walkers)
    local lines = {}
    for gid, r in pairs(type(walkers) == "table" and walkers or {}) do
        local back = type(r) == "table" and tonumber(r.back) or nil
        local way = type(r) == "table" and WAYS[r.way] and r.way or nil
        if type(gid) == "number" and type(r) == "table" and (tonumber(r.period) or tonumber(r.half) or back or way) then
            local l = string.format("W|%d|%d|%d", gid, math.floor(tonumber(r.period) or 0), math.floor(tonumber(r.half) or 0))
            if back or way then l = l .. string.format("|%d|%s", math.floor(back or 0), way or "") end
            lines[#lines + 1] = l
        end
    end
    table.sort(lines)
    return lines
end

-- Pure: one shared list's laps into `into.walkers` ({ [gid] = { period, half } }; data.walkers the same, 0 = not known).
function GE.SharedInto(into, data)
    into.walkers = into.walkers or {}
    for gid, r in pairs(type(data) == "table" and type(data.walkers) == "table" and data.walkers or {}) do
        if type(gid) == "number" and type(r) == "table" then
            local p, h, b = tonumber(r.period), tonumber(r.half), tonumber(r.back)
            into.walkers[gid] = { period = p and p > 0 and p or nil, half = h and h > 0 and h or nil, back = b and b > 0 and b or nil,
                way = WAYS[r.way] and r.way or nil }
        end
    end
    return into
end

function GE.Lines()
    local out = {}
    for gid, r in pairs(ns.db and ns.db.facts and ns.db.facts.walkers or {}) do
        if type(r) == "table" then
            local ends = {}
            for _, v in pairs(r.ends or {}) do
                if type(v) == "table" then
                    ends[#ends + 1] = string.format("%s end (%s%.1f, %.1f): arrived %s%s, last seen %s%s%s", tostring(v.side or "?"),
                        v.sub and (v.sub .. ", ") or "", (v.x or 0) * 100, (v.y or 0) * 100, v.at and clock(v.at) or "?",
                        v.prev and (" (before: " .. clock(v.prev) .. ")") or "", v.last and clock(v.last) or "?",
                        v.reset and (", came back (a new spawn) " .. clock(v.reset)) or "", v.offered and (", quests on offer " .. clock(v.offered)) or "")
                end
            end
            out[#out + 1] = string.format("  walking group of npc %s: %s; lap %s, one end to the other %s%s", tostring(gid),
                #ends > 0 and table.concat(ends, "; ") or "no end seen", r.period and (math.floor(r.period / 60 + 0.5) .. " min") or "not known",
                r.half and (math.floor(r.half / 60 + 0.5) .. " min") or "not known", r.road and ("; out on the road " .. clock(r.road)) or "")
        end
    end
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared().walkers or {}
    for gid, r in pairs(sh) do
        out[#out + 1] = string.format("  walking group of npc %s (came with Flow): lap %s, one end to the other %s", tostring(gid),
            r.period and (math.floor(r.period / 60 + 0.5) .. " min") or "not known", r.half and (math.floor(r.half / 60 + 0.5) .. " min") or "not known")
    end
    for quest, s in pairs(GE.last) do out[#out + 1] = string.format("  quest %s's end: %s", tostring(quest), s) end
    for gid, w in pairs(GE.shown) do out[#out + 1] = string.format("  group of npc %s now: %s", tostring(gid), tostring(w)) end
    if #out == 0 then out[1] = "  walking groups' ends: nothing seen yet" end
    return out
end

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.walkers = saved.facts.walkers or {}
end)
