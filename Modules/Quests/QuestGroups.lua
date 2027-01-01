-------------------------------------------------------------------------------
-- Flow - Quests/QuestGroups.lua
-- Flow Quest Log's Your quests, grouped by where you do each one next (26.52.37).
--
-- "So spread out": 28 quests read by the game's own headings. Those mostly say where a quest was taken, and all
-- six under Thousand Needles had their next step in the Eastern Kingdoms. So the rows stand under where each
-- quest's next step is: the continent, then the zone (or the dungeon, with where its entrance is). A finished
-- quest stands where it's handed in, a dungeon's too. One Flow can't place stands under "Place not known", and
-- its row says that the zone named there is only where it was taken.
--
-- The continent you're on comes first and the zone you're in first in it; then in the order your route goes to
-- them; then by how much there is to do. In a zone: to hand in, Do now, Later, Run, Could drop.
--
-- A click on a heading folds it, kept for this character. A look at particular quests (Tidy up, those left on a
-- continent, a rival's) starts with everything open and leaves what you folded alone. The Quest header's other
-- sorts give the flat list.
--
-- (26.53.150) What you're working on stands first, and the rest under Later, folded.
-- (26.53.152) "By zone" at the window's top is this grouping on or off, for this character. Off: one plain list in the order your
-- route goes (GR.Flat). The tick and the Quest header's sorts are one choice (QR.SetSort), so they never disagree. "Each of the rows
-- has a different coloring, dark light ... but it's the zone. And on the left some kind of bracket that showed that this is all under
-- continent A": GR.Bands and GR.Brackets, worked out over the whole list, so scrolling changes neither.
--
-- Deciding is apart from drawing: GR.Steps, GR.Place, GR.Build and GR.Lines take values and give an answer.
-- QuestReview.lua (QR.Facts, QR.Paint) asks them.
-------------------------------------------------------------------------------

local _, ns = ...
local QR = ns.questReview
local GR = {}
ns.questGroups = GR

GR.ORDER = { hand = 1, now = 2, later = 3, run = 4, drop = 5, away = 6 }
GR.KINDS = { "hand", "now", "later", "run", "drop" }
GR.WORDS = { hand = "Hand in", away = "Dropped" }   -- (the other kinds' words on a row: QR.WORDS)
GR.SAY = { hand = "to hand in", now = "to do now", later = "later", run = "for a run", drop = "could drop" }
GR.COLORS = { hand = "ffffd200", now = "ff66dd66", later = "ffaaaaaa", run = "ffaaaaaa", drop = "ffff8040", away = "ff999999" }
GR.UNKNOWN = "Place not known"
GR.ELSEWHERE = "Elsewhere"
GR.INDENT = 14
GR.PM = 12           -- the + or - before a heading's words
GR.ROW_X = 2 + GR.INDENT + GR.PM + 4 + GR.INDENT   -- a quest's row starts in from its zone's words (QR.Lay)
GR.NAMED = 10        -- quests a heading's details name; the rest counted
GR.FAR = 100000      -- no place on your route: after every one that has

-------------------------------------------------------------------------------
-- Pure parts: where a quest is done next
-------------------------------------------------------------------------------

-- Pure: a quest's steps, the next one first. steps: { { map, cont, at (its number on your route), blocked, hand
-- (it's the hand-in) } } in the order Flow has them; finished: only the hand-in is left.
-- On your route: in its order. Else those you could do now, then the held ones, then those with no place, and the
-- hand-in of an unfinished quest last of all (Flow lists it first, long before you can do it).
function GR.Steps(steps, finished)
    local out, rank = {}, {}
    for i, s in ipairs(steps or {}) do
        if s.hand or not finished then
            out[#out + 1] = s
            rank[s] = s.at or (GR.FAR + (s.blocked and 2000 or 0) + (s.map and 0 or 4000) + ((s.hand and not finished) and 8000 or 0) + i)
        end
    end
    table.sort(out, function(a, b) return rank[a] < rank[b] end)
    return out
end

-- Pure: where a quest is done next. f: { dungeon, complete, parked, deliver, workArea }; nxt: GR.Steps' first.
-- o: { zoneOfMap(map), uiOf(area), nameOf(zone), contOf(zone), entrance(dungeon) -> { name (its zone), zone, cont } }
-- -> { key, name, zone, cont, dungeon (true), where (the entrance's zone), entrance (its map) } or { key = "?", unknown = true }
function GR.Place(f, nxt, o)
    local finished = f.complete or f.parked or f.had
    local map = nxt and nxt.map or nil
    -- (A finished dungeon quest with no place for its hand-in: it's handed in inside, as Goals.lua says.)
    if f.dungeon and not (finished and map) then
        local e = o.entrance(f.dungeon) or {}
        return { key = "d:" .. f.dungeon, name = f.dungeon, zone = "d:" .. f.dungeon, dungeon = true, where = e.name, entrance = e.zone, cont = e.cont }
    end
    -- An unfinished quest whose work Flow can't place: where it's handed in isn't where you go next.
    if map and nxt.hand and not (finished or f.deliver or nxt.at) then map = nil end
    local zone = map and o.zoneOfMap(map) or nil
    local cont = zone and nxt.cont or nil
    if not zone and f.workArea and not finished then zone = o.uiOf(f.workArea) end
    if not zone then return { key = "?", unknown = true } end
    if cont == nil then cont = o.contOf(zone) end
    return { key = "z:" .. tostring(zone), name = o.nameOf(zone), zone = zone, cont = cont }
end

-- Pure: the names of the other places a quest's steps are, each once, in order. steps: GR.Steps'.
function GR.Others(steps, place, o)
    local out, seen = {}, { [place.zone or "?"] = true }
    for _, s in ipairs(steps or {}) do
        local zone = s.map and o.zoneOfMap(s.map) or nil
        if zone and not seen[zone] then
            seen[zone] = true
            out[#out + 1] = o.nameOf(zone)
        end
    end
    return out
end

-- (26.52.91) Pure: every zone a quest is in, for the Zone header and "This zone" (QuestHere.lua): where its steps are,
-- the hand-in too, and for a dungeon's quest the dungeon and the zone of its entrance.
-- -> { [zone] = { name, hand (nothing but its hand-in is there), entrance (its dungeon's is there) } }
function GR.Zones(steps, place, o)
    local out = {}
    for _, s in ipairs(steps or {}) do
        local zone = s.map and o.zoneOfMap(s.map) or nil
        if zone then
            out[zone] = out[zone] or { name = o.nameOf(zone), hand = true }
            if not s.hand then out[zone].hand = nil end
        end
    end
    if place and not place.unknown then
        out[place.zone] = out[place.zone] or { name = place.name }
        if place.entrance then
            out[place.entrance] = out[place.entrance] or { name = place.where }
            out[place.entrance].entrance = true
        end
    end
    return out
end

-- Pure: a list in words: "A", "A and B", "A, B and C".
function GR.List(names)
    local n = #names
    if n < 2 then return names[1] or "" end
    return table.concat(names, ", ", 1, n - 1) .. " and " .. names[n]
end
-- Pure: what a row's details add about where it is, or nil.
function GR.RowWords(r)
    local parts, p = {}, r.place
    if p and p.unknown then parts[1] = "Flow doesn't know where its next step is." end
    if r.others and #r.others > 0 then
        parts[#parts + 1] = p and p.name and string.format("Next in %s, then %s.", p.name, GR.List(r.others))
            or string.format("It also has steps in %s.", GR.List(r.others))
    end
    -- Where it was taken, when the quest data doesn't say: the game's own heading is the best there is.
    if r.header and not (r.places and r.places.start and r.places.start.area) then
        parts[#parts + 1] = "Your quest log has it under " .. tostring(r.header) .. "."
    end
    return #parts > 0 and table.concat(parts, " ") or nil
end
local function without(s, start)   -- s without that start
    return s:sub(1, #start) == start and s:sub(#start + 1) or s
end
-- Pure: a row's reason in the tree: what its word and its headings don't say already. (The whole one is in the details.)
function GR.Reason(r)
    local p, parts = r.place or {}, {}
    if p.unknown and r.zoneName then
        parts[1] = (r.zoneBy == "start" and "taken in " or "maybe in ") .. r.zoneName   -- (no Zone column to say it)
    end
    if GR.KindOf(r) == "hand" then
        if r.handTo then parts[#parts + 1] = "to " .. r.handTo end
        local said = r.standWhy and r.standWhy:find("^its items? .- in your bank") and not (r.onRoute or r.eventOver or r.modeWhy or r.aside)   -- (BankFetch.lua BF.WaitWords)
        if (r.had or r.parked) and not said then parts[#parts + 1] = "its item is " .. ns.questHeld.WORDS[r.had or "bank"] end
        if r.onRoute then parts[#parts + 1] = "on your route"
        elseif r.eventOver then parts[#parts + 1] = tostring(r.eventOver) .. " is over: who takes it in is gone until it's on again"
        elseif r.modeWhy then parts[#parts + 1] = r.modeWhy   -- (26.52.85: Focus)
        elseif r.aside then parts[#parts + 1] = ns.focus.AsideBy(r.aside) .. " leaves it out"
        elseif r.standWhy then parts[#parts + 1] = (r.standWhy:gsub("^it's in [^,]+, and ", "")) end
        return #parts > 0 and table.concat(parts, "; ") or "ready to hand in"
    end
    local why = tostring(r.why or "")
    if p.dungeon and p.name then
        why = without(why, "inside " .. p.name .. ": ")
        why = without(why, "for " .. p.name .. ", ")
    end
    local D = ns.dungeons
    local cont = p.cont ~= nil and D and D.CONTINENTS and D.CONTINENTS[p.cont]
    if cont and why == "in " .. cont then why = "" end
    if why ~= "" then parts[#parts + 1] = why end
    return table.concat(parts, "; ")
end
-- Pure: the Zone column's words. A zone that is only where it was taken, or only the quest data's filing, says so.
function GR.ZoneWords(r)
    if not r.zoneName then return "" end
    if r.place and r.place.unknown then return (r.zoneBy == "start" and "from " or "maybe ") .. r.zoneName end
    return r.zoneName
end

-------------------------------------------------------------------------------
-- Pure parts: the headings
-------------------------------------------------------------------------------

-- Pure: which of GR.KINDS a row is. A finished quest is one to hand in, whatever its word.
function GR.KindOf(r)
    if r.away then return "away" end   -- (dropped for now: ForNow.lua)
    if r.complete or r.parked or r.had then return "hand" end
    return GR.ORDER[r.word] and r.word or "later"
end

local function newGroup(key, name)
    return { key = key, name = name, n = 0, count = {}, at = GR.FAR, rows = {} }
end
local function count(g, r)
    local kind = GR.KindOf(r)
    g.n = g.n + 1
    g.count[kind] = (g.count[kind] or 0) + 1
    if r.at and r.at < g.at then g.at = r.at end
end
local function groupBefore(a, b)
    if a.last ~= b.last then return (a.last or 0) < (b.last or 0) end
    if a.first ~= b.first then return a.first == true end
    if a.here ~= b.here then return a.here == true end
    if a.at ~= b.at then return a.at < b.at end
    local x, y = (a.count.hand or 0) + (a.count.now or 0), (b.count.hand or 0) + (b.count.now or 0)
    if x ~= y then return x > y end
    if a.n ~= b.n then return a.n > b.n end
    return tostring(a.name) < tostring(b.name)
end
local function rowBefore(a, b)
    local x, y = GR.ORDER[GR.KindOf(a)], GR.ORDER[GR.KindOf(b)]
    if x ~= y then return x < y end
    x, y = a.at or GR.FAR, b.at or GR.FAR
    if x ~= y then return x < y end
    x, y = a.level or 0, b.level or 0
    if x ~= y then return x < y end
    if tostring(a.title) ~= tostring(b.title) then return tostring(a.title) < tostring(b.title) end
    return (a.id or 0) < (b.id or 0)
end

-- Pure: the rows under their headings. rows: { place (GR.Place's), at (its next step's number on your route), word,
-- complete, parked, level, title }; here: { cont, zone (the key of the zone or dungeon you're in) }; names: { [cont] = name };
-- first: the key of the zone being finished, which stands first of all (nil: none).
-- -> { continent }: { key, name, n, count = { [kind] = n }, here, zones = { zone } } (the rows are in its zones), and
-- last the quests with no known place: { key = "?", unknown, rows }, which has no zones
function GR.Build(rows, here, names, first)
    here, names = here or {}, names or {}
    local zones, order, lost = {}, {}, nil
    for _, r in ipairs(rows or {}) do
        local p = r.place
        if not p or p.unknown then
            lost = lost or newGroup("?", GR.UNKNOWN)
            count(lost, r)
            lost.rows[#lost.rows + 1] = r
        else
            local z = zones[p.key]
            if not z then
                z = newGroup(p.key, p.name)
                z.dungeon, z.where, z.here = p.dungeon, p.where, p.key == here.zone
                z.first = first ~= nil and p.key == first or nil
                z.finishing = z.first
                zones[p.key] = z
                order[#order + 1] = z
            end
            if z.cont == nil and names[p.cont or "?"] then z.cont = p.cont end
            count(z, r)
            z.rows[#z.rows + 1] = r
        end
    end
    local out, conts, mine = {}, {}, here.cont
    for _, z in ipairs(order) do
        if z.here and not names[mine or "?"] then mine = z.cont end   -- (inside a dungeon: its entrance's continent)
    end
    for _, z in ipairs(order) do
        local key = z.cont == nil and "else" or z.cont
        local c = conts[key]
        if not c then
            c = newGroup("c:" .. tostring(key), names[key] or GR.ELSEWHERE)
            c.zones, c.here, c.last = {}, z.cont ~= nil and z.cont == mine, z.cont == nil and 1 or 0
            conts[key] = c
            out[#out + 1] = c
        end
        c.zones[#c.zones + 1] = z
        c.first = c.first or z.first
        table.sort(z.rows, rowBefore)
        for _, r in ipairs(z.rows) do count(c, r) end
    end
    for _, c in ipairs(out) do table.sort(c.zones, groupBefore) end
    if lost then
        lost.unknown, lost.here, lost.last = true, false, 2
        table.sort(lost.rows, rowBefore)
        out[#out + 1] = lost
    end
    table.sort(out, groupBefore)
    return out
end

-- (26.53.150) What you're working on, and the rest out of the way: "I go into my quest log, I have over 10 of these zones that I
-- can expand. And it's just too much. I want a clean quest log." Later (what can't be done now, or comes after this zone) and
-- Dropped for now (ForNow.lua) stand last, folded, by zone (GR.Tree) or not (GR.Flat).
GR.LATER, GR.AWAY = "g:later", "g:away"
-- Pure: is it one you're working on? To hand in, to do now, or to do in the zone the list is about. key: that zone's group key
function GR.Working(r, key)
    local kind = GR.KindOf(r)
    return kind == "hand" or kind == "now" or (kind == "later" and not r.heldAt and key ~= nil and r.place ~= nil and r.place.key == key)
end
-- The two headings at the end, when they hold anything. later: the group; away: the dropped quests' rows, in their own order
local function lastOnes(out, later, away)
    later.focus, later.shut, later.last = "later", true, 3
    if later.n > 0 then out[#out + 1] = later end
    local g = newGroup(GR.AWAY, "Dropped for now")
    g.focus, g.shut, g.last = "away", true, 4
    for _, r in ipairs(away or {}) do
        count(g, r)
        g.rows[#g.rows + 1] = r
    end
    if g.n > 0 then out[#out + 1] = g end
    return out
end
-- Pure: by zone: what you're working on under its continents and zones (GR.Build; the zone being finished first), then Later with
-- its own zones, then Dropped for now. rows, names: as GR.Build's; o: GR.Main's { key, finishing }, and away = { rows }
function GR.Tree(rows, here, names, o)
    local work, rest = {}, {}
    for _, r in ipairs(rows or {}) do
        local to = GR.Working(r, o.key) and work or rest
        to[#to + 1] = r
    end
    local out, later = GR.Build(work, here, names, o.finishing and o.key or nil), newGroup(GR.LATER, "Later")
    later.zones = {}
    for _, c in ipairs(GR.Build(rest, here, names)) do
        for _, z in ipairs(c.zones or { c }) do
            z.key = "l:" .. z.key   -- (folded apart from the same zone's heading above)
            later.zones[#later.zones + 1] = z
        end
    end
    for _, r in ipairs(rest) do count(later, r) end
    return lastOnes(out, later, o.away)
end
-- Pure: one plain list: rows already in order; what you're working on without a heading, then Later and Dropped for now.
-- -> the rows without a heading, and the groups after them
function GR.Flat(rows, o)
    local work, later = {}, newGroup(GR.LATER, "Later")
    for _, r in ipairs(rows or {}) do
        if GR.Working(r, o.key) then work[#work + 1] = r
        else
            count(later, r)
            later.rows[#later.rows + 1] = r
        end
    end
    return work, lastOnes({}, later, o.away)
end
-- Pure: the order your route goes to them, a hand-in where it falls; then those not on it, as in a zone. (QR.SortRows, "route")
function GR.RouteBefore(a, b)
    local x, y = a.at or GR.FAR, b.at or GR.FAR
    if x ~= y then return x < y end
    return rowBefore(a, b)
end

-- Pure: is a heading folded? One that starts folded (shut) is opened by a click, and that's what's kept.
function GR.Folded(g, folds)
    if g.shut then return not folds["+" .. g.key] end
    return folds[g.key] == true
end
function GR.SetFolded(g, folds, on)
    if g.shut then folds["+" .. g.key] = not on or nil else folds[g.key] = on or nil end
end

-- Pure: what's listed, top to bottom: { { group, depth } | { row } }, leaving out what's folded ({ [key] = true });
-- and every row in that order, the folded ones too.
function GR.Lines(groups, folded)
    folded = folded or {}
    local lines, rows = {}, {}
    local function add(g, depth, open)
        if open then lines[#lines + 1] = { group = g, depth = depth } end
        open = open and not GR.Folded(g, folded)
        for _, z in ipairs(g.zones or {}) do add(z, depth + 1, open) end
        for _, r in ipairs(g.rows) do
            rows[#rows + 1] = r
            if open then lines[#lines + 1] = { row = r } end
        end
    end
    for _, g in ipairs(groups or {}) do add(g, 1, true) end
    return lines, rows
end

-- Pure: each line's shade, line.band = 1 or 2 (nil: none). tree: by zone, where a zone's heading and its quests are one block and the
-- next zone is the other shade, folded or not; a continent's heading has none. Else row by row, from the first again after a heading.
function GR.Bands(lines, tree)
    local band
    for _, l in ipairs(lines) do
        if l.group and (l.group.zones or not tree) then
            l.band = nil
            if not tree then band = nil end
        else
            if l.group or not tree then band = band == 1 and 2 or 1 end
            l.band = band
        end
    end
    return lines
end

-- Pure: the brackets to draw at the left of the rows on screen: one a continent, from its heading to its last line.
-- lines: GR.Lines'; offset: lines above the window; n: rows in it
-- -> { { from, to (rows on screen), top, bottom (its end is on screen: a foot there) } }; none with one continent only
function GR.Brackets(lines, offset, n)
    local all, open = {}, nil
    for i, l in ipairs(lines) do
        if l.group and l.depth == 1 then
            open = l.group.zones and not l.group.focus and { first = i, last = i } or nil
            all[#all + 1] = open
        elseif open then open.last = i end
    end
    local out = {}
    if #all < 2 then return out end
    for _, c in ipairs(all) do
        local from, to = c.first - offset, c.last - offset
        -- (Folded, it's its heading alone: nothing to hold together.)
        if c.last > c.first and to >= 1 and from <= n then
            out[#out + 1] = { from = math.max(1, from), to = math.min(n, to), top = from >= 1, bottom = to <= n }
        end
    end
    return out
end

-- Pure: the keys of the headings a quest stands under, outermost first. nil: it isn't there.
function GR.PathTo(groups, id)
    for _, g in ipairs(groups or {}) do
        for _, r in ipairs(g.rows) do if r.id == id then return { g.key } end end
        for _, z in ipairs(g.zones or {}) do
            for _, r in ipairs(z.rows) do if r.id == id then return { g.key, z.key } end end
        end
    end
    return nil
end

-- Pure: what a heading's quests are, coloured: "2 to hand in, 1 later"; "all later" when they're all one kind, and
-- only "later" for a single one.
function GR.CountWords(g)
    local parts = {}
    for _, kind in ipairs(GR.KINDS) do
        local n = g.count[kind]
        if n then
            local s = (n < g.n and (n .. " ")) or (n > 1 and "all ") or ""
            parts[#parts + 1] = "|c" .. GR.COLORS[kind] .. s .. GR.SAY[kind] .. "|r"
        end
    end
    return table.concat(parts, ", ")
end
-- Pure: the line over the list: "35 quests: 12 to hand in, 1 to do now, 9 later." rows: every quest in your log.
function GR.TotalWords(rows)
    local g = newGroup("all")
    for _, r in ipairs(rows) do count(g, r) end
    return string.format("%d quest%s%s.", g.n, g.n == 1 and "" or "s", g.n > 0 and (": " .. GR.CountWords(g)) or "")
end
-- Pure: a heading: "Undercity: 3 (2 to hand in, 1 later)", then what else to know of the place.
function GR.Title(g)
    if g.focus then return string.format("%s: %d", tostring(g.name), g.n) end
    local s = string.format("%s: %d (%s)", tostring(g.name), g.n, GR.CountWords(g))
    local more = {}
    if g.dungeon then more[1] = g.where and ("dungeon, entrance in " .. g.where) or "dungeon" end
    if g.finishing then more[#more + 1] = "being finished" end
    if g.here then more[#more + 1] = "you're here" end
    return s .. (#more > 0 and ("  |cff999999" .. table.concat(more, "; ") .. "|r") or "")
end
GR.FOCUS_SAY = {
    later = "What can't be done now, or comes after this zone: each says why. Drop for now, at the bottom, clears out those that can wait.",
    away = "Not in your log any more. Flow puts each back on your route when it's time. Right-click one: take it again now, or forget it.",
}
-- Pure: a heading's lines in the details panel.
function GR.DetailLines(g, folded)
    if g.say then return { g.say, g.tip } end   -- (a line of the search's: QuestSearch.lua)
    local titles, lines = {}, { GR.Title(g) }
    if GR.FOCUS_SAY[g.focus or "?"] then
        lines[2] = GR.FOCUS_SAY[g.focus]
    elseif g.unknown then
        lines[2] = "Flow doesn't know where these are done next. Each says where it was taken, or where the quest data files it (maybe), when that's known."
    elseif g.zones then
        lines[2] = "The quests whose next step is on this continent. A finished one counts where it's handed in."
    elseif g.dungeon then
        lines[2] = "The quests for this dungeon." .. (g.where and (" Its entrance is in " .. g.where .. ".") or "")
    else
        lines[2] = "The quests whose next step is here. A finished one counts where it's handed in."
    end
    for _, r in ipairs(g.rows) do titles[#titles + 1] = r.title end
    if #titles > 0 then lines[3] = "|cffbbbbbb" .. ns.handIns.Names(titles, GR.NAMED) .. "|r" end
    lines[#lines + 1] = "|cff777777Click: " .. (folded and "show its quests." or "fold it. Flow remembers what you fold.") .. "|r"
    return lines
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- GR.Place's lookups. pos: where you are (the nearest of a dungeon's entrances is the one named).
function GR.Lookups(pos)
    local N, ZQ, D = ns.nav, ns.zoneQuests, ns.dungeons
    local o = { uiOf = ZQ.UiOf, nameOf = ZQ.NameOf, contOf = ZQ.ContOf }
    function o.zoneOfMap(map) return N and N.ZoneOf and N.ZoneOf(map) or nil end
    function o.entrance(name)
        local _, key = D.AreasOf(name)
        local e = key and D:EntranceFor(key, pos)
        if not e then return nil end
        local zone = o.zoneOfMap(e.map)
        return { name = zone and ZQ.NameOf(zone) or nil, zone = zone, cont = (N:ToWorld(e.map, e.x, e.y)) }
    end
    return o
end

-- Where you are: { cont, zone (a group's key) }.
function GR.Here()
    local N, DM = ns.nav, ns.dungeonMap
    local pos = N and N.PlayerPos and N:PlayerPos()
    local inside = DM and DM.Inside and DM.Inside() or nil
    local zone = ns.zoneQuests.Here()
    return { cont = pos and pos.cont, zone = (inside and ("d:" .. inside)) or (zone and ("z:" .. tostring(zone))) or nil }
end

-- What's folded: yours, kept for this character; or, while only some quests are shown, this look's own.
function GR.Folds()
    if QR.only then
        QR.onlyFolds = QR.onlyFolds or {}
        return QR.onlyFolds
    end
    local db = ns.db.questReview
    db.folded = db.folded or {}
    return db.folded
end

-- Is Your quests grouped now (not one of the flat sorts)?
function GR.On() return QR.view == "log" and GR.ByZone() end
-- The tick "By zone".
function GR.ByZone() return QR.sortBy.log == "place" end
-- The zone the list is about: the one being finished, else where you are. -> { key, finishing }
function GR.Main()
    local FZ, here = ns.finishZone, GR.Here()
    local now = FZ.On() and FZ.now or nil
    if now then return { key = "z:" .. tostring(now.zone), finishing = true } end
    return { key = here.zone }
end

-- Looking for something, by a tick or a header: every quest that fits is listed where it stands, with no Later.
function GR.Narrow()
    if QR.only ~= nil or QR.hereOn or QR.dropOn then return true end
    for _, st in pairs(QR.filters.log) do if not QR.AllOn(st) then return true end end
    return false
end
-- The rows that pass the filters, arranged: by zone, or as the Quest header sorts them. -> lines, rows in that order, groups
function GR.Arrange(rows)
    local D, tree, narrow = ns.dungeons, GR.ByZone(), GR.Narrow()
    local groups, lines, all
    local o = GR.Main()
    if not narrow then o.away = ns.forNow.Rows() end
    if tree then
        local names = D and D.CONTINENTS
        groups = narrow and GR.Build(rows, GR.Here(), names, o.finishing and o.key or nil) or GR.Tree(rows, GR.Here(), names, o)
        lines, all = GR.Lines(groups, GR.Folds())
    else
        local work = QR.SortRows(rows, QR.sortBy.log)
        groups = {}
        if not narrow then work, groups = GR.Flat(work, o) end
        local under, more = GR.Lines(groups, GR.Folds())
        lines, all = {}, {}
        for i, r in ipairs(work) do lines[i], all[i] = { row = r }, r end
        for _, l in ipairs(under) do lines[#lines + 1] = l end
        for _, r in ipairs(more) do all[#all + 1] = r end
    end
    GR.Bands(lines, tree)
    local mine = {}   -- (the ones in your log)
    for _, r in ipairs(all) do if not r.away then mine[#mine + 1] = r end end
    return lines, mine, groups
end

-- A heading clicked: folded or opened.
function GR.Click(g)
    if g.say then return end
    local folds = GR.Folds()
    GR.SetFolded(g, folds, not GR.Folded(g, folds))
    QR.Paint()
    QR.ShowDetails(GR.DetailLines(g, GR.Folded(g, folds)))
end

-- Opens the headings a quest stands under. -> was one folded?
function GR.Reveal(groups, id)
    local folds, opened = GR.Folds(), false
    local path = {}
    for _, key in ipairs(GR.PathTo(groups, id) or {}) do path[key] = true end
    local function look(list)
        for _, g in ipairs(list or {}) do
            if path[g.key] and GR.Folded(g, folds) then GR.SetFolded(g, folds, false); opened = true end
            look(g.zones)
        end
    end
    look(groups)
    return opened
end

-------------------------------------------------------------------------------
-- A heading, drawn on one of the list's rows
-------------------------------------------------------------------------------
function GR.MakeHead(b)
    -- (Its zone's shade, under everything else. A pixel lower than the row, to the next one: a block has no lines through it.)
    b.band = b:CreateTexture(nil, "BACKGROUND", nil, -2)
    b.band:SetPoint("TOPLEFT"); b.band:SetPoint("BOTTOMRIGHT", 0, -1)
    b.headBg = b:CreateTexture(nil, "BACKGROUND"); b.headBg:SetAllPoints()
    b.pm = b:CreateTexture(nil, "ARTWORK"); b.pm:SetSize(GR.PM, GR.PM)
    b.headText = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.headText:SetPoint("LEFT", b.pm, "RIGHT", 4, 0); b.headText:SetPoint("RIGHT", -4, 0)
    b.headText:SetJustifyH("LEFT"); b.headText:SetWordWrap(false)
end
-- line: GR.Lines' entry, or nil (a quest's row, or none).
function GR.PaintHead(b, line)
    local g = line and line.group or nil
    local shade = line and line.band and ns.theme.BANDS[line.band]
    b.band:SetShown(shade ~= nil)
    if shade then b.band:SetColorTexture(shade[1], shade[2], shade[3], shade[4]) end
    b.group = g
    b.headBg:SetShown(g ~= nil and (line.depth == 1 or line.band == nil)); b.pm:SetShown(g ~= nil); b.headText:SetShown(g ~= nil)
    if not g then return end
    local bar = ns.theme.BAR
    b.headBg:SetColorTexture(bar[1], bar[2], bar[3], line.depth == 1 and bar[4] or bar[4] * 0.5)
    b.pm:ClearAllPoints()
    b.pm:SetPoint("LEFT", 2 + (line.depth - 1) * GR.INDENT, 0)
    b.pm:SetShown(not g.say)
    if g.say then
        b.headText:SetFontObject(GameFontNormalSmall)
        b.headText:SetText(g.say)
        return
    end
    ns.ui.FoldSign(b.pm, GR.Folded(g, GR.Folds()))
    b.headText:SetFontObject(line.depth == 1 and GameFontNormal or GameFontNormalSmall)
    b.headText:SetText(GR.Title(g))
end

-- The brackets, in the margin left of the rows, a line with a foot at each end that's on screen. f: the window; list: GR.Brackets'
GR.BRACKET_X, GR.FOOT, GR.THIN = -5, 4, 1
function GR.PaintBrackets(f, list)
    f.brackets = f.brackets or {}
    for i = 1, math.max(#list, #f.brackets) do
        local b, c = f.brackets[i], list[i]
        if not b then
            b = {}
            for _, part in ipairs({ "line", "top", "bottom" }) do b[part] = f:CreateTexture(nil, "ARTWORK") end
            f.brackets[i] = b
        end
        local half = math.floor(QR.ROW_H / 2)
        b.line:SetShown(c ~= nil)
        b.top:SetShown(c ~= nil and c.top)
        b.bottom:SetShown(c ~= nil and c.bottom)
        if c then
            local first, last, k = f.rows[c.from], f.rows[c.to], ns.theme.BRACKET
            for _, part in pairs(b) do part:SetColorTexture(k[1], k[2], k[3], k[4]) end
            b.line:ClearAllPoints()
            b.line:SetWidth(GR.THIN)
            b.line:SetPoint("TOPLEFT", first, "TOPLEFT", GR.BRACKET_X, c.top and -half or 0)
            b.line:SetPoint("BOTTOMLEFT", last, "BOTTOMLEFT", GR.BRACKET_X, c.bottom and half or -1)
            b.top:ClearAllPoints(); b.top:SetSize(GR.FOOT, GR.THIN); b.top:SetPoint("TOPLEFT", b.line, "TOPLEFT")
            b.bottom:ClearAllPoints(); b.bottom:SetSize(GR.FOOT, GR.THIN); b.bottom:SetPoint("BOTTOMLEFT", b.line, "BOTTOMLEFT")
        end
    end
end

ns:PerCharacter("questReview.folded")   -- { [a heading's key] = true, ["+" .. one that starts folded] = true: opened }
