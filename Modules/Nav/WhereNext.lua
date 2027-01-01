-- Where next: the zones worth questing in at your level.
--
-- "I'm getting to level 20 and I can go to a lot of different areas, and I
-- don't know which is best for questing, for my XP, for my professions, for
-- my class quests. Can we give the user some information to help them know
-- where to go next?" (0.35.298)
--
-- The quest data is asked one plain question: of every quest you haven't
-- done and aren't on, that's for your race and class and around your level,
-- how many are in each zone, and what are they worth? A few hundred quests a
-- frame, once per level. For each zone:
--   * how many quests you could pick up, their levels, and about how much XP
--     they'd give you at your level (the same estimate the route uses; a
--     quest far below you counts for less);
--   * how many of them are class quests;
--   * for a gathering profession you have: what you can pick there that still
--     raises your skill, or the skill its nodes ask for when they're beyond you;
--   * whether it's on the continent you're on.
-- And since 0.35.316, how the zone levels ("some areas have mobs closer
-- together and quests more in a condensed fashion so that they can level
-- faster"):
--   * where its quest givers stand: in how many places (givers within
--     W.HUB_YD of each other are one place), and how many at the biggest;
--   * how far apart the mobs its quests send you to stand (the middle of
--     each mob's distance to its nearest twin, in yards);
--   * the levels of those mobs, and how many quests need an elite.
-- And since 26.53.197 what its quests give you to wear (ZoneRewards.lua, z.ups).
-- The Flow Router's Zones list (Nav.lua, N.ZoneMenuItems) shows all of it on
-- each zone's row and tooltip, and marks a few "suggested". Flow never picks:
-- you tick the zones you want ("I don't really want [Flow] intelligently
-- picking what zone was next ... show the user what the options were and
-- what was suggested ... and then let them pick", 0.35.316).
-- (26.52.85: that holds unless you tick Focus, FocusMode.lua, which picks one from these numbers and says why.)
--
-- What it doesn't know: terrain, travel time there, or how crowded it is.

local _, ns = ...
local W = {}
ns.whereNext = W

W.BELOW, W.ABOVE = 4, 3      -- quest levels this far under and over yours count
W.SHOW = 8                   -- zones listed by /flow where
W.KEEP = 14                  -- zones looked at closely (gathering, the Zones list)
W.HUB_YD = 150               -- quest givers this close are one place
W.SAMPLE = 24                -- a mob's spawns looked at, at most
W.SUGGEST = 3                -- zones marked "suggested"
W.SUGGEST_MIN = 5            -- quests a zone needs to be suggested
W.NEAR = 0.9                 -- a zone worth this share of another's is as good: the one with more upgrades goes first
W.zones, W.scanning, W.forLevel = {}, false, nil
W.byUi = {}                  -- { [zone map] = tally }: the same, by the map the route uses

-- Pure: does a quest of this level count for a player of that level?
--   minLevel: the level it can be picked up at (nil: any)
function W.InWindow(questLevel, minLevel, myLevel)
    if not (questLevel and myLevel) or questLevel <= 0 then return false end
    if questLevel < myLevel - W.BELOW or questLevel > myLevel + W.ABOVE then return false end
    return (minLevel or 0) <= myLevel + 1
end

-- Pure: adds one quest to its zone's tally. zones: { [zoneId] = tally }.
--   xp: what the quest is worth to you now.
function W.Add(zones, zoneId, quest, xp)
    local z = zones[zoneId]
    if not z then
        z = { zone = zoneId, quests = 0, xp = 0, class = 0, elites = 0, givers = {}, spacings = {} }
        zones[zoneId] = z
    end
    z.quests = z.quests + 1
    z.xp = z.xp + (xp or 0)
    if quest.classOnly then z.class = z.class + 1 end
    local lv = quest.level
    z.min = math.min(z.min or lv, lv)
    z.max = math.max(z.max or lv, lv)
    return z
end

-- What you can take now (26.52.41). "Desolace: 16 to pick up" and "Thousand Needles: 7 to pick up", with not one of
-- them on the route: the count went by level and race alone. Of the 16, eight waited for an earlier part, three were
-- above the player's limit, two were escorts they had hidden, one was the other side of a quest of theirs, one only led
-- to a quest they'd done, and one is found, not given. Now each is asked why it can't be taken (Q:WhyNot, as Flow
-- Quest Log's Zones view does), again after every quest you take, hand in or drop, a few a frame.
-- Pure: one quest's kind. q: { id, raw, level, giver }; o = { taken(id), whyNot(raw) -> code, ceiling (the highest quest
-- level you take), unpicked(id) (optional: it's for a dungeon that isn't one of your runs: D:Unpicked), fits(id) (optional: a dungeon's answer about its quest's level, D.Fits: true, false or nil), hidden(id), rival(id), leadIn(id) (optional: the lead-in it waits for: LeadIns.lua) }
-- -> "take", "dungeon" (for a dungeon you haven't picked: 26.52.44), "after" (another quest or something else first), "level", "hidden", "found" (no one gives it), "not" (not
--    for you), nil (in your log, or done)
W.NEVER = { outgrown = true, gone = true, race = true, class = true, crumb = true, exclusive = true, offered = true }
function W.Kind(q, o)
    if o.taken(q.id) then return nil end
    local code = o.whyNot(q.raw)
    if code and W.NEVER[code] then return "not" end
    if o.hidden(q.id) then return "hidden" end
    if o.rival(q.id) then return "not" end
    if o.unpicked and o.unpicked(q.id) then return "dungeon" end
    if code == "high" then return "level" elseif code then return "after" end
    local fits = o.fits and o.fits(q.id)
    if fits == nil then fits = (q.level or 0) <= o.ceiling end
    if not fits then return "level" end
    if o.leadIn and o.leadIn(q.id) then return "after" end
    return q.giver and "take" or "found"
end
-- Pure: a zone's tally from its quests' kinds. list: { { level, xp, class, kind } } -> what to put on the tally
function W.Count(list)
    local c = { take = 0, later = 0, quests = 0, xp = 0, class = 0, kinds = {} }
    for _, q in ipairs(list or {}) do
        local k = q.kind
        if k then
            c.kinds[k] = (c.kinds[k] or 0) + 1
            if k == "take" or k == "after" or k == "level" then
                if k == "take" then c.take = c.take + 1 else c.later = c.later + 1 end
                c.quests, c.xp, c.class = c.quests + 1, c.xp + (q.xp or 0), c.class + (q.class and 1 or 0)
                c.min, c.max = math.min(c.min or q.level, q.level), math.max(c.max or q.level, q.level)
            end
        end
    end
    return c
end
-- Pure: how many quests of a zone you can take now (until they've been asked: all at your level). z: its tally or nil
function W.Take(z) return z and (z.take or z.quests) or 0 end
-- Pure: why the others aren't counted, in words, or nil.
function W.OtherWords(kinds)
    local parts = {}
    local function say(k, one, many) local n = kinds and kinds[k] or 0 if n > 0 then parts[#parts + 1] = n .. " " .. (n == 1 and one or many) end end
    say("hidden", "you skipped", "you skipped")
    say("not", "not for you (it leads to a quest you've done, or its other side is yours)", "not for you (they lead to a quest you've done, or their other side is yours)")
    say("dungeon", "for a dungeon that isn't one of your runs", "for dungeons that aren't one of your runs")
    say("found", "you find, not take from someone", "you find, not take from someone")
    return #parts > 0 and ("Not counted: " .. table.concat(parts, ", ")) or nil
end

-- Pure: the tallies as a list, the most XP first; at least `least` quests.
function W.Rank(zones, least)
    local out = {}
    for _, z in pairs(zones or {}) do
        if z.quests >= (least or 1) then out[#out + 1] = z end
    end
    table.sort(out, function(a, b)
        if a.xp ~= b.xp then return a.xp > b.xp end
        return a.zone < b.zone
    end)
    return out
end

-- Pure: thousands as "24k", small numbers as they are.
function W.Short(n)
    n = math.floor((n or 0) + 0.5)
    if n >= 10000 then return string.format("%dk", math.floor(n / 1000 + 0.5)) end
    if n >= 1000 then return string.format("%.1fk", n / 1000) end
    return tostring(n)
end

-- Pure: a zone's line.
--   z: its tally, with name, away (another continent) and gather (words about a profession, or nil)
function W.Line(z)
    local levels = z.min == z.max and string.format("level %d", z.min) or string.format("levels %d-%d", z.min, z.max)
    local parts = { string.format("%s: %d quest%s, %s, about %s XP", tostring(z.name), z.quests, z.quests == 1 and "" or "s", levels, W.Short(z.xp)) }
    if z.take then parts[#parts + 1] = string.format("%d to take now", z.take) end
    if z.class > 0 then parts[#parts + 1] = string.format("%d for your class", z.class) end
    if z.gather then parts[#parts + 1] = z.gather end
    if z.away then parts[#parts + 1] = "on another continent" end
    return table.concat(parts, "; ")
end

-- Pure: the words about a gathering profession in a zone.
--   picks: names you can gather there that still raise your skill; need:
--   { name, skill } the easiest node there beyond you (or nil); rank: yours.
function W.GatherText(prof, picks, need, rank)
    if picks and #picks > 0 then
        return prof .. ": " .. table.concat(picks, ", ", 1, math.min(3, #picks))
    end
    if need then return string.format("%s there needs %d (you have %d)", prof, need.skill, rank or 0) end
    return nil
end

-------------------------------------------------------------------------------
-- How a zone levels: its quest givers' places, how far apart its mobs stand.
-------------------------------------------------------------------------------

-- Pure: points ({ x, y } in yards) in places: points within `yd` of one in
-- a place are in it too. -> how many places, and how many at the biggest.
function W.Hubs(points, yd)
    yd = yd or W.HUB_YD
    local n = #(points or {})
    if n == 0 then return 0, 0 end
    local place, places, sizes = {}, 0, {}
    for i = 1, n do
        if not place[i] then
            places = places + 1
            place[i] = places
            local queue, size = { i }, 1
            local qi = 1
            while queue[qi] do
                local a = points[queue[qi]]
                for j = 1, n do
                    if not place[j] then
                        local b = points[j]
                        if (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2 <= yd * yd then
                            place[j] = places
                            queue[#queue + 1] = j
                            size = size + 1
                        end
                    end
                end
                qi = qi + 1
            end
            sizes[places] = size
        end
    end
    local biggest = 0
    for _, s in ipairs(sizes) do if s > biggest then biggest = s end end
    return places, biggest
end

-- Pure: how far apart a mob's spawns stand: the middle of each one's
-- distance to its nearest other (yards). nil with fewer than two.
function W.Spacing(points)
    local n = #(points or {})
    if n < 2 then return nil end
    local near = {}
    for i = 1, n do
        local a, best = points[i], nil
        for j = 1, n do
            if i ~= j then
                local b = points[j]
                local d = (a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2
                if not best or d < best then best = d end
            end
        end
        near[#near + 1] = math.sqrt(best)
    end
    table.sort(near)
    return near[math.floor((#near + 1) / 2)]
end

-- Pure: the middle of a list of numbers (nil when empty).
function W.Middle(list)
    if not list or #list == 0 then return nil end
    local c = {}
    for i, v in ipairs(list) do c[i] = v end
    table.sort(c)
    return c[math.floor((#c + 1) / 2)]
end

-- Pure: words for how far apart the mobs stand.
W.CLOSE_YD, W.FAR_YD = 45, 110
function W.SpacingWords(yd)
    if not yd then return nil end
    local how = (yd <= W.CLOSE_YD and "close together") or (yd >= W.FAR_YD and "spread out") or "a fair walk apart"
    return string.format("about %d yd apart (%s)", math.floor(yd + 0.5), how)
end

-- Pure: which zones to mark "suggested", and why. list: tallies (with
-- quests, xp, places, biggest, spacing, elites, class, away); max: how many.
-- The most XP for your level, worth more when the quests sit together and
-- the mobs stand close, less when many need a group; never across the sea
-- while there's a zone on your continent. Sets z.suggested, z.why.
-- (26.53.197) z.upgrades (how many its quests give; nil until every zone's are known, ZoneRewards.lua) decides between two
-- that are about as good, never against one clearly worth more; the reason says which zone it was put before.
function W.Suggest(list, max)
    local scored = {}
    for _, z in ipairs(list or {}) do
        z.suggested, z.why = nil, nil
        if (z.quests or 0) >= W.SUGGEST_MIN and W.Take(z) > 0 then   -- (26.52.41: one with something to start on)
            local s = z.xp or 0
            local tight = z.biggest and z.quests > 0 and z.biggest / z.quests >= 0.5
            local close = z.spacing and z.spacing <= W.CLOSE_YD
            local group = (z.elites or 0) > 0 and z.elites / z.quests >= 0.3
            if tight then s = s * 1.2 end
            if close then s = s * 1.1 end
            if group then s = s * 0.8 end
            if z.away then s = s * 0.5 end
            scored[#scored + 1] = { z = z, s = s, tight = tight, close = close }
        end
    end
    table.sort(scored, function(a, b)
        if a.s ~= b.s then return a.s > b.s end
        return tostring(a.z.name) < tostring(b.z.name)
    end)
    for i = 2, #scored do
        local e, at = scored[i], i
        while at > 1 and e.s >= scored[at - 1].s * W.NEAR and (e.z.upgrades or 0) > (scored[at - 1].z.upgrades or math.huge) do
            scored[at] = scored[at - 1]
            at = at - 1
            e.before = e.before or {}
            table.insert(e.before, 1, tostring(scored[at].z.name))
        end
        scored[at] = e
    end
    for i = 1, math.min(max or W.SUGGEST, #scored) do
        local e = scored[i]
        local why = { string.format("about %s XP for your level", W.Short(e.z.xp)) }
        if e.tight then why[#why + 1] = "most quests in one place" end
        if e.close then why[#why + 1] = "mobs close together" end
        if (e.z.class or 0) > 0 then why[#why + 1] = "quests for your class" end
        if e.before then
            why[#why + 1] = string.format("more upgrades than %s, about as good otherwise", ns.quests.AndList(e.before))
        end
        e.z.suggested, e.z.why = true, table.concat(why, ", ")
    end
    return scored
end

-- Pure: a zone's lines for the Zones list's tooltip. sorted: how many there are is said already (ZonesLeft.lua); more: Ctrl is held.
function W.TipLines(z, sorted, more)
    local out = {}
    if not z then return out end
    local levels = z.min == z.max and string.format("level %d", z.min) or string.format("levels %d-%d", z.min, z.max)
    if sorted then   -- (only what the zone is like, below)
    elseif not z.take then
        out[#out + 1] = string.format("To pick up: %d quest%s, %s, about %s XP", z.quests, z.quests == 1 and "" or "s", levels, W.Short(z.xp))
    else
        out[#out + 1] = z.take > 0 and string.format("To pick up now: %d quest%s", z.take, z.take == 1 and "" or "s") or "Nothing to pick up now"
        local k, later = z.kinds or {}, {}
        if (k.after or 0) > 0 then later[#later + 1] = string.format("%d after another quest or something else you need first", k.after) end
        if (k.level or 0) > 0 then later[#later + 1] = string.format("%d from a higher level", k.level) end
        if #later > 0 then out[#out + 1] = "Later: " .. table.concat(later, ", ") end
        local other = W.OtherWords(k)
        if other then out[#out + 1] = other end
        if z.quests > 0 then out[#out + 1] = string.format("In all: %s, about %s XP", levels, W.Short(z.xp)) end
    end
    if (z.places or 0) > 0 then
        out[#out + 1] = z.places == 1 and "Quest givers: all in one place"
            or string.format("Quest givers: in %d places, %d at the biggest", z.places, z.biggest or 0)
    end
    local sp = W.SpacingWords(z.spacing)
    if sp then out[#out + 1] = "Their mobs: " .. sp end
    if z.mobMin then
        out[#out + 1] = "Mob levels: " .. (z.mobMin == z.mobMax and tostring(z.mobMin) or (z.mobMin .. "-" .. (z.mobMax or z.mobMin)))
    end
    if (z.elites or 0) > 0 then
        out[#out + 1] = string.format("Elite: %d quest%s (bring a group)", z.elites, z.elites == 1 and "" or "s")
    end
    if (z.class or 0) > 0 then out[#out + 1] = string.format("For your class: %d quest%s", z.class, z.class == 1 and "" or "s") end
    if z.gather then out[#out + 1] = z.gather end
    if z.away then out[#out + 1] = "On another continent" end
    for _, l in ipairs(ns.zoneRewards.TipLines(z.ups, more)) do out[#out + 1] = l end
    return out
end

-------------------------------------------------------------------------------
-- The scan.
-------------------------------------------------------------------------------

-- (26.53.68) rest: P.Spread's breathe, called between two pieces when this is worked out over frames (nil: all of it now).
-- What may rest inside is tried by P.Try: Lua can't stop inside a pcall.
local function try(rest, fn, ...) return (rest and ns.perf.Try or pcall)(fn, ...) end
-- Pure: the kinds that grow somewhere, with those you gathered there yourself. nodes: { { name, skill } } from the quest
-- data; defs: { [name] = { prof, skill } } (gatherNode); seen(name) -> did you gather one there?
function W.WithYours(prof, nodes, defs, seen)
    local out, had = {}, {}
    for i, n in ipairs(nodes or {}) do out[i] = n; had[n.name] = true end
    for name, d in pairs(defs) do
        if d.prof == prof and not had[name] and seen(name) then out[#out + 1] = { name = name, skill = d.skill or 1 } end
    end
    table.sort(out, function(a, b) if a.skill ~= b.skill then return a.skill < b.skill end return a.name < b.name end)
    return out
end
-- Pure: nothing known to grow there isn't "nothing grows there" (Riverglades, Forever's own: the quest data has no herb in it).
function W.UnknownText(prof) return string.format("%s: what's there isn't known yet", prof) end
local function gatherFor(zoneId, rest)
    local SP, Q = ns.skillPlan, ns.quests
    if not (SP and SP.NodesHere and Q and Q.UiMapForArea) then return nil end
    local map = Q:UiMapForArea(zoneId)
    if not map then return nil end
    local N, GS, unknown = ns.nav, ns.gatherSpots, nil
    local zone = N.ZoneOf(map) or map
    local function yours(name)
        for _, s in ipairs(GS.Of(name)) do if s.map == map or N.ZoneOf(s.map) == zone then return true end end
        return false
    end
    for _, prof in ipairs({ "Herbalism", "Mining" }) do
        local rank = ns.api.Skill and ns.api.Skill(prof)
        if rank then
            local ok, nodes = try(rest, SP.NodesHere, prof, map, rest)
            if ok and nodes then
                local defs = {}
                for name, d in ns:Each("gatherNode") do defs[name] = d end
                nodes = W.WithYours(prof, nodes, defs, yours)
                if #nodes == 0 and not N.IsCity(zone) then unknown = unknown or W.UnknownText(prof) end
            end
            if ok and nodes and #nodes > 0 then
                local text = W.GatherText(prof, SP.PickNames(nodes, rank, ns.nearby and ns.nearby.SkillUp), SP.ZoneNeed(rank, nodes), rank)
                if text then return text end
            end
        end
    end
    return unknown
end
W._gatherFor = gatherFor   -- (tests)

-- Yards across and down a zone's map (nil when the game can't say).
local sizes = {}
local function yardsOf(areaId)
    if sizes[areaId] ~= nil then return sizes[areaId] or nil end
    local Q = ns.quests
    local map = Q and Q.UiMapForArea and Q:UiMapForArea(areaId)
    local found = false
    if map and C_Map and C_Map.GetMapWorldSize then
        local ok, w, h = pcall(C_Map.GetMapWorldSize, map)
        if ok and w and h and w > 0 and h > 0 then found = { w, h } end
    end
    sizes[areaId] = found
    return found or nil
end

-- Spots ({ x, y } in yards) from a spawn list of the zone (percent).
local function spots(list, yd, max)
    local out = {}
    for _, c in ipairs(list or {}) do
        if #out >= (max or W.SAMPLE) then break end
        if type(c) == "table" and c[1] and c[1] >= 0 then out[#out + 1] = { c[1] / 100 * yd[1], c[2] / 100 * yd[2] } end
    end
    return out
end

-- A quest's giver and mobs, added to its zone's tally.
local function looksAt(z, q)
    local Q = ns.quests
    local yd = yardsOf(q.zoneId)
    local st = q.starter
    if yd and st and st.spawns and st.spawns[q.zoneId] then
        local g = spots(st.spawns[q.zoneId], yd, 1)[1]
        if g then z.givers[#z.givers + 1] = g end
    end
    local raw, elite = q.raw or {}, false
    for _, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or {}) do
        local npcs = {}
        if od.Type == "monster" or od.Type == "killcredit" then npcs = Q.ActedOn(od)   -- (0.35.830)
        elseif od.Type == "item" then
            local item = Q:QuestieGet("GetItem", od.Id)
            for i, id in ipairs(item and item.npcDrops or {}) do
                if i > 3 then break end
                npcs[#npcs + 1] = id
            end
        end
        for _, id in ipairs(npcs) do
            local npc = Q:QuestieGet("GetNPC", id)
            if npc then
                if (tonumber(npc.rank) or 0) >= 1 then elite = true end
                local lo, hi = tonumber(npc.minLevel), tonumber(npc.maxLevel)
                if lo and lo > 0 then z.mobMin = math.min(z.mobMin or lo, lo) end
                if hi and hi > 0 then z.mobMax = math.max(z.mobMax or hi, hi) end
                local here = yd and npc.spawns and npc.spawns[q.zoneId]
                if here then
                    local d = W.Spacing(spots(here, yd))
                    if d then z.spacings[#z.spacings + 1] = d end
                end
            end
        end
    end
    if elite then z.elites = z.elites + 1 end
end

local function finish(zones, rest)
    local Q, N = ns.quests, ns.nav
    local list = W.Rank(zones, 2)
    for i = #list, W.KEEP + 1, -1 do list[i] = nil end
    local me = N and N:PlayerPos()
    local byUi = {}
    for _, z in ipairs(list) do
        z.name = Q:ZoneName(z.zone)
        local map = Q.UiMapForArea and Q:UiMapForArea(z.zone)
        if map and me and N.ToWorld then
            local cont = N:ToWorld(map, 0.5, 0.5)
            z.away = cont ~= nil and me.cont ~= nil and cont ~= me.cont or nil
        end
        z.places, z.biggest = W.Hubs(z.givers)
        z.spacing = W.Middle(z.spacings)
        if rest then rest() end
        local ok, text = try(rest, gatherFor, z.zone, rest)
        z.gather = ok and text or nil
        local ui = map and N and N.ZoneOf and N.ZoneOf(map) or map
        if ui and (not byUi[ui] or byUi[ui].xp < z.xp) then
            z.ui = ui
            byUi[ui] = z
        end
        if rest then rest() end
    end
    W.Suggest(list)
    W.zones, W.byUi, W.ofLevel = list, byUi, byUi
    W.stale, W.said = true, nil
end
W._finish = finish   -- (tests)

-- (26.52.41) What each zone's quests are to you now: a few ms a frame, out of a fight, all put on the tallies at the end.
W.SCAN_PERF, W.COUNT_PERF = "where next: looking through the quests", "where next: what's there for you now"
W.OLD = 120          -- seconds before it's asked again by itself (a quest hidden or unhidden)
W.stale, W.recounting, W.countedAt = false, false, 0
-- What Flow knows of a quest now (W.Kind's o).
function W.AskNow()
    local Q, RV = ns.quests, ns.rivals
    local okR, rivals = pcall(function() return RV and RV.Now() end)
    local hidden = ns.db.nav.hidden or {}
    return {
        ceiling = (UnitLevel("player") or 0) + Q.HardAbove() - 1,
        fits = ns.dungeons and ns.dungeons.Fits,
        unpicked = ns.dungeons and function(id) return ns.dungeons:Unpicked(id) ~= nil end,
        taken = function(id) return Q:InLog(id) or Q:IsCompleted(id) end,
        whyNot = function(raw) return (Q:WhyNot(raw)) end,
        hidden = function(id) return (hidden["pickup:" .. id] or ns.forNow.Waiting(id)) and true or false end,
        rival = function(id)
            local ok, words = pcall(function() return okR and rivals and RV.OfferWords(id, nil, rivals) end)
            return ok and words and true or false
        end,
        leadIn = function(id) return ns.leadIns and ns.leadIns.Hold(id) or nil end,
    }
end
function W.Recount()
    if W.recounting or not W.stale then return end
    W.recounting, W.stale = true, false
    local list, kinds, ups = W.zones, {}, nil
    ns.perf.Spread(W.COUNT_PERF, function(breathe)
        local o = W.AskNow()
        for _, z in ipairs(list) do
            for _, q in ipairs(z.list or {}) do
                kinds[q] = W.Kind(q, o) or false
                breathe()
                if W.zones ~= list then return end
            end
        end
        -- (26.53.197) What they give, from what's kept: the game isn't asked for anything here.
        -- (An error there leaves the zones as they are without it.)
        local okU, got = ns.perf.Try(ns.zoneRewards.Fill, list, function(q) return kinds[q] or nil end, breathe)
        if okU then ups = got else ns.problems.Caught(got) end
    end, function(ok, err)
        if W.zones ~= list then W.recounting = false W.stale = true return end   -- (another level's zones came)
        W.recounting, W.countedAt = false, GetTime()
        if ns.zonesLeft then ns.zonesLeft.Recount() end   -- (26.52.81: and what is left in the zones you ticked)
        if not ok then ns:Log("route", "zones: " .. tostring(err)) return end
        for _, z in ipairs(list) do
            for _, q in ipairs(z.list or {}) do q.kind = kinds[q] or nil end
            for k, v in pairs(W.Count(z.list)) do z[k] = v end
        end
        ns.zoneRewards.Put(list, ups or {})
        W.Suggest(list)
        -- (A zone with nothing now or later isn't one with quests for you: the list says what's left at any level.)
        local by = {}
        for ui, z in pairs(W.ofLevel or {}) do if z.quests > 0 then by[ui] = z end end
        W.byUi = by
        if not W.said then
            W.said = true
            local names = {}
            for _, z in ipairs(list) do if z.suggested then names[#names + 1] = tostring(z.name) end end
            ns:Log("route", string.format("zones for level %s: %d with quests; suggested %s", tostring(W.forLevel), #list,
                #names > 0 and table.concat(names, ", ") or "none"))
        end
    end, ns.perf.OutOfFights(2))
end
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do ns:On(ev, function() W.stale = true end) end

-------------------------------------------------------------------------------
-- Every zone (0.35.523). "I don't see a clear way to switch what we're viewing
-- as far as zones go. I don't know if we should have continents in there ...
-- I'm not heading into [Desolace], and I figure I should be able to select
-- that. It's a little higher for me, but I am planning to go there." The
-- Zones list only had zones with quests within a few levels of you (W.BELOW,
-- W.ABOVE), so a zone you were heading for next couldn't be picked. The same
-- look through the quest data now also counts every zone with quests you
-- haven't done, at any level, by continent.
-------------------------------------------------------------------------------
W.every = {}          -- { { zone (the route's map), name, min, max, quests, ids, cont, contName } }
W.EVERY_MIN = 3       -- quests a zone needs to be listed (one odd quest isn't a questing zone)
W.CONTINENTS = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }

-- Pure: is a quest's level one to count at all?
function W.Counts(level) return type(level) == "number" and level > 0 end

-- Pure: the zones of every continent, for the list. rows: { zone, name,
-- min, cont, contName }; myCont: yours (it comes first).
-- -> { { cont, name, zones = { rows, by lowest level } } }
function W.ByContinent(rows, myCont)
    local by, out = {}, {}
    for _, r in ipairs(rows or {}) do
        local key = r.cont == nil and "?" or r.cont
        local c = by[key]
        if not c then
            c = { cont = r.cont, name = r.contName or W.CONTINENTS[r.cont] or "Elsewhere", zones = {} }
            by[key] = c
            out[#out + 1] = c
        end
        c.zones[#c.zones + 1] = r
    end
    for _, c in ipairs(out) do
        table.sort(c.zones, function(a, b)
            if (a.min or 0) ~= (b.min or 0) then return (a.min or 0) < (b.min or 0) end
            return tostring(a.name) < tostring(b.name)
        end)
    end
    table.sort(out, function(a, b)
        local ma, mb = a.cont ~= nil and a.cont == myCont, b.cont ~= nil and b.cont == myCont
        if ma ~= mb then return ma end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- The continent a map is on: its number (N:ToWorld's) and the game's name.
local function continentOf(map)
    local N = ns.nav
    local cont = map and N and N.ToWorld and N:ToWorld(map, 0.5, 0.5) or nil
    local name
    if map and C_Map and C_Map.GetMapInfo then
        local m, guard = map, 0
        while m and guard < 8 do
            local ok, info = pcall(C_Map.GetMapInfo, m)
            if not (ok and type(info) == "table") then break end
            if info.mapType == 2 then name = info.name break end   -- (Enum.UIMapType.Continent)
            m, guard = info.parentMapID, guard + 1
        end
    end
    return cont, name
end

-- (26.52.81) A quest far above its zone (a cloth donation at 60 in Mulgore) is only filed there: not counted. And each
-- zone keeps its quests' numbers, for ZonesLeft.lua. tallies: { [zoneId] = { zone, ids, levels } }.
function W.FinishEvery(tallies, rest)
    local Q, N = ns.quests, ns.nav
    local ZL, mine = ns.mapZoneLevels, UnitLevel("player")
    local byUi = {}
    for _, z in pairs(tallies or {}) do
        if rest then rest() end
        local map = Q.UiMapForArea and Q:UiMapForArea(z.zone)
        local ui = map and N and N.ZoneOf and N.ZoneOf(map) or map
        if ui then
            local r = byUi[ui]
            if not r then
                local cont, contName = continentOf(map)
                r = { zone = ui, name = (N.ZoneNameOf and N.ZoneNameOf(ui)) or Q:ZoneName(z.zone), quests = 0, cont = cont, contName = contName }
                byUi[ui] = r
            end
            local _, top = nil, nil
            if ZL and ZL.Levels then _, top = ZL.Levels(ui) end
            r.ids = r.ids or {}
            for i, id in ipairs(z.ids) do
                r.ids[#r.ids + 1] = id
                local lv = z.levels[i]
                if not ns.zonesLeft.Filed(lv, top, mine) then
                    r.quests = r.quests + 1
                    r.min, r.max = math.min(r.min or lv, lv), math.max(r.max or lv, lv)
                end
            end
        end
    end
    local list = {}
    for _, r in pairs(byUi) do if r.quests >= W.EVERY_MIN then list[#list + 1] = r end end
    W.every, W.everyByUi = list, byUi
end
-- { [zone] = row } for every zone (starts a look when it's for another level).
function W.EveryByZone()
    if W.forLevel ~= UnitLevel("player") then pcall(W.Scan) end
    return W.everyByUi or {}
end

-- Looks through every quest for your level, a few ms a frame. (26.53.68: with what's made of them, the zones' names, places and
-- herbs, which came whole in the last frame: 87 ms on 29 Dec.) looking: you have a list open that waits for it: more of a frame.
local scanJob
function W.Scan(force, looking)
    local level = UnitLevel("player")
    if W.scanning and looking and scanJob then scanJob.ms, scanJob.hand = ns.planJob.HAND_MS, true end
    if W.scanning or (not force and W.forLevel == level) then return end
    local Q, X = ns.quests, ns.xpValue
    local src = Q and Q.Source and Q:Source()
    if not (src and src.allIds and src.get) then return end
    local ok, ids = pcall(src.allIds)
    if not ok or type(ids) ~= "table" then return end
    W.scanning = true
    local log = Q:LogIds() or {}
    local zones, every = {}, {}
    -- (26.52.43) A dungeon's quest counts when the dungeon fits you, however far above you the quest is (D.Fits).
    local D = ns.dungeons
    local function counts(id, q)
        if W.InWindow(q.level, q.minLevel, level) then return true end
        return (q.level or 0) > level + W.ABOVE and (q.minLevel or 0) <= level and D and D.Fits and D.Fits(id) == true or false
    end
    local function look(breathe)
        for _, id in ipairs(ids) do
            local okQ, q = pcall(src.get, id)
            if okQ and q and q.zoneId and counts(id, q) and not log[id]
                and not Q:IsCompleted(id) and (Q.ForMe == nil or Q.ForMe(q.raw)) and Q:Offered(id, q.raw) then
                local xp = X and X.Worth and X.Worth(id, q.level, level) or 0
                local raw = q.raw or {}
                local mine = type(raw.requiredClasses) == "number" and raw.requiredClasses ~= 0
                local z = W.Add(zones, q.zoneId, { level = q.level, classOnly = mine }, xp)
                z.list = z.list or {}
                z.list[#z.list + 1] = { id = id, name = q.name, raw = raw, level = q.level, xp = xp, class = mine,
                                        giver = ((q.starter and q.starter.spawns) or q.dropItem) and true or false }
                pcall(looksAt, z, q)
            end
            -- (0.35.523) Every zone, whatever its levels: the Zones list's "Every zone, by continent".
            if okQ and q and q.zoneId and W.Counts(q.level) and not log[id] and not Q:IsCompleted(id)
                and (Q.ForMe == nil or Q.ForMe(q.raw)) then
                local e = every[q.zoneId]
                if not e then e = { zone = q.zoneId, ids = {}, levels = {} }; every[q.zoneId] = e end
                e.ids[#e.ids + 1], e.levels[#e.levels + 1] = id, q.level
            end
            breathe()
        end
        local fine = ns.perf.Try(finish, zones, breathe)
        ns.perf.Try(W.FinishEvery, every, breathe)
        return fine
    end
    local function begin()
        if D and D.Indexing and D.Indexing() then ns.perf.Later(1, begin) return end   -- (which quests are a dungeon's isn't known yet)
        scanJob = ns.perf.Spread(W.SCAN_PERF, look, function(ok, fine)
            W.scanning, W.forLevel, scanJob = false, level, nil
            if not ok then ns:Log("route", "zones, looking through the quests: " .. tostring(fine)) end
            if ok and fine then W.Recount() end
        end)
        if looking then scanJob.ms, scanJob.hand = ns.planJob.HAND_MS, true end
    end
    ns.perf.Later(0, begin)
end

-- The zones with quests for your level, by the zone map the route uses
-- ({ [zone] = tally }); starts a look when it's for another level.
function W.ByZone()
    if W.forLevel ~= UnitLevel("player") then pcall(W.Scan) end
    if (#W.zones > 0 or next(W.everyByUi or {})) and not W.scanning then
        -- (26.52.44: or when you pick a dungeon or take one off: its quests count then, or don't.)
        local runs = ns.dungeons and table.concat(ns.dungeons:PreparedKeys(), "|") or ""
        if GetTime() - W.countedAt > W.OLD or runs ~= W.runsWere then W.stale, W.runsWere = true, runs end
        W.Recount()
    end
    if not W.scanning and not W.recounting and ns.zonesLeft and not ns.zonesLeft.running and ns.zonesLeft.Missing() then ns.zonesLeft.Recount() end
    return W.byUi or {}
end

function W.Lines()
    if W.forLevel ~= UnitLevel("player") then
        pcall(W.Scan)
        if #W.zones == 0 then return { "where next: looking through the quest data; ask again in a moment" } end
    end
    if #W.zones == 0 then return { "where next: the quest data has no zone with quests for your level that you haven't done" } end
    local out = { string.format("where next (quests you haven't done, around level %d; most XP first):", UnitLevel("player")) }
    for i, z in ipairs(W.zones) do
        if i > W.SHOW then break end
        out[#out + 1] = "  " .. W.Line(z) .. (z.suggested and (" - suggested: " .. z.why) or "")
        local sp = W.SpacingWords(z.spacing)
        if (z.places or 0) > 0 or sp then
            out[#out + 1] = string.format("      quest givers in %d place(s)%s%s", z.places or 0,
                sp and ("; mobs " .. sp) or "", (z.elites or 0) > 0 and string.format("; %d elite", z.elites) or "")
        end
        local ups, unread = ns.zoneRewards.Line(z.ups), ns.zoneRewards.UnreadWords(z.ups)
        if ups or unread then out[#out + 1] = "      " .. (ups or "") .. ((ups and unread) and "; " or "") .. (unread or "") end
        -- (26.52.41) What's to be had now by name, and why the others aren't.
        if z.kinds then
            local now = {}
            for _, q in ipairs(z.list or {}) do if q.kind == "take" and #now < 6 then now[#now + 1] = tostring(q.name) end end
            out[#out + 1] = string.format("      now: %s; after another quest %d, a higher level %d, skipped %d, not for you %d, found %d",
                #now > 0 and table.concat(now, ", ") or "none", z.kinds.after or 0, z.kinds.level or 0, z.kinds.hidden or 0, z.kinds["not"] or 0, z.kinds.found or 0)
        end
    end
    out[#out + 1] = "  Pick the zones you want in the Flow Router (Route, Zones). Not judged: terrain or the trip there."
    return out
end
ns.commands.where = function()
    pcall(ns.zoneRewards.Look)
    for i, l in ipairs(W.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-- The top few as lines to read (the Zones list itself shows every zone with
-- its details since 0.35.316; kept for anything that wants the short form).
function W.MenuItems(max)
    local items = {}
    if #W.zones == 0 then pcall(W.Scan) return items end
    items[1] = { text = "|cffffd100Where next (most XP first):|r", disabled = true }
    for i, z in ipairs(W.zones) do
        if i > (max or 5) then break end
        items[#items + 1] = { text = "|cffbbbbbb" .. W.Line(z) .. "|r", disabled = true }
    end
    return items
end

ns:On("PLAYER_ENTERING_WORLD", function() ns.startUp.Queue("where next", "advice", function() pcall(W.Scan) end, 20, { after = "route" }) end)
ns:On("PLAYER_LEVEL_UP", function() if C_Timer then ns.perf.Later(10, function() pcall(W.Scan, true) end) end end)
