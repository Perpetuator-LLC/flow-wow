-------------------------------------------------------------------------------
-- Flow - Items/MobDrops.lua
-- Mobs by what their drops sell for (26.53.53).
--
-- The list of what makes the most gold an hour (GoldHour.lua) ranked zones you farmed, beasts you skinned, herbs and ore.
-- So it never named rock elementals, whose Elemental Earth was listed at 1.17g on 28 Dec: 998 up, 277 gone in 5.4 hours.
-- Two parts:
--   * a mob you've looted enough of is counted there like a skinned beast (G.Mob): its corpses over your own kill times;
--   * what you haven't tried is here: things Flow has followed at the auction house that sell, dear enough to beat what you
--     make now, and the mobs that drop them. Which mobs is read from Questie's data while you play, never copied.
-- How often they drop it is NOT said until your own corpses say it: "chance not known: try 50 kills", what one is worth,
-- and what a kill would bring if one in ten had it, as an example. Never a gold an hour, and never above what's measured.
-- (The quest data has a chance for some. It only sorts out the mobs that hardly ever drop the thing, by the rule the
-- nameplate's "!" has: DropChance.lua. The number isn't shown, kept or counted with.)
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local MD = {}
ns.mobDrops = MD

MD.TRY = 50          -- corpses to loot before your own count is a chance
MD.AN_HOUR = 60      -- kills an hour an example goes by
MD.ONE_IN = 10       -- and how many kills for one
MD.WORTH = 0.5       -- at that, it must bring this share of what your best makes now to be worth a try
MD.LEAST = 100       -- and one of it at least this much (copper), when nothing's measured yet
MD.ITEMS = 12        -- things looked up in Questie's data, the dearest first
MD.KINDS = 80        -- more kinds of mob than this: a world drop, not looked at further
MD.A_STEP = 8        -- mobs read a step
MD.ABOVE = 2         -- levels a mob may be above you
MD.PLACES = 3        -- fewer places than this in a zone is no farm
MD.CAMP = 0.06       -- places this near each other (a share of the map) are one camp

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- What's worth looking up. ids: { id }; o: value(id), rate(id) -> gone an hour (nil: not followed), is(id) -> F.Is;
-- best: the gold an hour your best measured farm makes, or nil. -> { { id, each, rate } } the dearest first, MD.ITEMS at most
function MD.Items(ids, o, best)
    local out, bring = {}, MD.AN_HOUR / MD.ONE_IN
    local least = math.max(MD.LEAST, (best or 0) * MD.WORTH / bring)
    for _, id in ipairs(ids) do
        local rate = o.rate(id)
        -- (Leather, herbs and ore have lists of their own; gear and cloth come from everything.)
        if rate and rate >= bring and o.is(id) == "thing" then
            local each = o.value(id)
            if each and each >= least then out[#out + 1] = { id = id, each = each, rate = rate } end
        end
    end
    table.sort(out, function(a, b) if a.each ~= b.each then return a.each > b.each end return a.id < b.id end)
    for i = #out, MD.ITEMS + 1, -1 do out[i] = nil end
    return out
end

-- A mob you can farm alone at your level: not elite, rare or a boss, no friend of yours. npc: Questie's; friend: on your side.
function MD.Fits(npc, my, friend)
    if type(npc) ~= "table" or type(npc.name) ~= "string" or friend then return false end
    if (tonumber(npc.rank) or 0) ~= 0 then return false end
    local top = tonumber(npc.maxLevel) or tonumber(npc.minLevel)
    return top ~= nil and type(my) == "number" and top <= my + MD.ABOVE
end

-- Its places outdoors. mapOf(area) -> the zone's map or nil. -> { [map] = { { x, y } } } (0 to 1)
function MD.Spots(npc, mapOf)
    local out = {}
    for area, list in pairs(type(npc.spawns) == "table" and npc.spawns or {}) do
        local map = mapOf(area)
        for _, c in ipairs(map and list or {}) do
            if c[1] and c[1] >= 0 then   -- (-1: inside a dungeon)
                out[map] = out[map] or {}
                table.insert(out[map], { c[1] / 100, c[2] / 100 })
            end
        end
    end
    return out
end

-- One thing's mobs, by zone: the zone with most places. mobs: { { name, lo, hi, spots = MD.Spots' } }
-- -> { map, places, mobs = { most places first } } or nil
function MD.Zone(mobs)
    local by, best = {}, nil
    for _, m in ipairs(mobs) do
        for map, list in pairs(m.spots) do
            local z = by[map] or { map = map, places = 0, mobs = {} }
            by[map], z.places = z, z.places + #list
            z.mobs[#z.mobs + 1] = m
        end
    end
    for _, z in pairs(by) do
        if z.places >= MD.PLACES and (not best or z.places > best.places or (z.places == best.places and z.map < best.map)) then best = z end
    end
    if best then
        table.sort(best.mobs, function(a, b)
            local na, nb = #a.spots[best.map], #b.spots[best.map]
            if na ~= nb then return na > nb end
            return a.name < b.name
        end)
    end
    return best
end

-- The corpses of these you looted alone, and how many had it. log: ns.db.dropLog; mobs: { { name } }. -> looted, got
function MD.Count(log, mobs, id)
    local looted, got, seen = 0, 0, {}
    for _, m in ipairs(mobs or {}) do
        local e = not seen[m.name] and log and log[m.name]
        seen[m.name] = true
        if e then looted, got = looted + (e.a or 0), got + (e.l and e.l[id] or 0) end
    end
    return looted, got
end
-- Which place to go to. list: { { x, y } }; me: { x, y } on the same map (the nearest), or nil (the one with most others
-- round it). -> x, y or nil
function MD.Camp(list, me)
    local best, score
    for _, p in ipairs(list or {}) do
        local s = 0
        if me then s = -((p[1] - me.x) ^ 2 + (p[2] - me.y) ^ 2)
        else
            for _, q in ipairs(list) do
                if (p[1] - q[1]) ^ 2 + (p[2] - q[2]) ^ 2 <= MD.CAMP ^ 2 then s = s + 1 end
            end
        end
        if not best or s > score then best, score = p, s end
    end
    if best then return best[1], best[2] end
end

-------------------------------------------------------------------------------
-- Pure: words. r: { id, each, rate, place, places, mobs, looted, got }; name(id) -> text; coin
-------------------------------------------------------------------------------
function MD.Names(mobs)
    local n = #mobs
    if n <= 2 then return mobs[1].name .. (mobs[2] and (" or " .. mobs[2].name) or "") end
    return string.format("%s, %s or %d more kinds", mobs[1].name, mobs[2].name, n - 2)
end
function MD.Chance(r)
    if r.looted == 0 then return string.format("chance not known: try %d kills", MD.TRY) end
    return string.format("chance not known: %d of %d looted had it, go on to %d", r.got, r.looted, MD.TRY)
end
function MD.Cells(r, coin, name)
    return string.format("%s%s", MD.Names(r.mobs), r.place and (", " .. r.place) or ""),
        string.format("%s, %s each; %s", tostring(name(r.id)), coin(r.each), MD.Chance(r))
end
function MD.Tip(r, coin, name)
    local out = {}
    out[1] = string.format("They can drop %s: %s each after the cut, and about %.0f go an hour at your auction house.", tostring(name(r.id)), coin(r.each), r.rate)
    if r.looted == 0 then
        out[2] = string.format("How often isn't known, so there's no gold an hour to say. Loot %d of them alone and Flow has counted it.", MD.TRY)
    else
        out[2] = string.format("You've looted %d of them alone and %s had it. That's too few to go by: at %d it's a count.", r.looted, r.got == 0 and "none" or tostring(r.got), MD.TRY)
    end
    out[3] = string.format("Only an example: if one in %d had it, a kill would bring %s of it.", MD.ONE_IN, coin(r.each / MD.ONE_IN))
    local list = {}
    for i = 1, math.min(5, #r.mobs) do
        local m = r.mobs[i]
        list[i] = string.format("%s (%s)", m.name, m.lo and m.hi and (m.lo == m.hi and tostring(m.hi) or m.lo .. "-" .. m.hi) or "?")
    end
    out[4] = string.format("%s%s%s.", table.concat(list, ", "), #r.mobs > 5 and string.format(" and %d more kinds", #r.mobs - 5) or "",
        r.place and string.format(": %d places in %s", r.places, r.place) or "")
    out[5] = "Which mobs drop it is Questie's word."
    return out
end

-------------------------------------------------------------------------------
-- Reading Questie, a thing or a mob at a time; each once a session
-------------------------------------------------------------------------------
local mobs = {}      -- [npc number] = { name, lo, hi, rank, side, spots } or false
local byName = {}    -- [name] = its spots
local drops = {}     -- [itemID] = { npc numbers } or false
local function mapOf(area) return ns.quests:UiMapForArea(area) end
local function mobOf(id)
    if mobs[id] == nil then
        local npc = ns.quests:QuestieGet("GetNPC", id)
        mobs[id] = false
        if type(npc) == "table" and type(npc.name) == "string" then
            mobs[id] = { name = npc.name, minLevel = npc.minLevel, maxLevel = npc.maxLevel, lo = tonumber(npc.minLevel), hi = tonumber(npc.maxLevel),
                rank = npc.rank, side = npc.friendlyToFaction, spots = MD.Spots(npc, mapOf) }
            byName[npc.name] = byName[npc.name] or mobs[id].spots
        end
    end
    return mobs[id]
end
local function droppers(item)
    if drops[item] == nil then
        local rec = ns.quests:QuestieGet("GetItem", item)
        drops[item] = type(rec) == "table" and type(rec.npcDrops) == "table" and rec.npcDrops or false
    end
    return drops[item]
end
local function friend(m)
    return type(m.side) == "string" and m.side ~= "" and ns.places.FriendlyTo(m.side, UnitFactionGroup and UnitFactionGroup("player"))
end

-- One thing's row, once its mobs are read. it: MD.Items' row; ids: npc numbers; my: your level; rate(npc) -> percent or nil.
-- -> the row; nil, why
function MD.Row(it, ids, my, rate)
    local DC, kinds, zones, n = ns.dropChance, {}, {}, 0
    for _, id in ipairs(ids) do
        local m = mobOf(id)
        if m then
            n = n + 1
            for map in pairs(m.spots) do zones[map] = true end
            if MD.Fits(m, my, friend(m)) then kinds[#kinds + 1] = { m = m, rate = rate(id) } end
        end
    end
    local nz = 0
    for _ in pairs(zones) do nz = nz + 1 end
    local fit = {}
    for _, k in ipairs(kinds) do
        if DC.Judge({ rate = k.rate, kinds = n, zones = nz }) then fit[#fit + 1] = k.m end
    end
    if #fit == 0 then return nil, #kinds == 0 and "no mob you can farm alone" or "hardly ever, from too many kinds of mob" end
    local z = MD.Zone(fit)
    if not z then return nil, "no zone with enough of them" end
    local looted, got = MD.Count(ns.db.dropLog, z.mobs, it.id)
    if looted >= MD.TRY then return nil, string.format("counted: %d of %d looted had it", got, looted) end
    return { id = it.id, each = it.each, rate = it.rate, map = z.map, places = z.places, mobs = z.mobs, looted = looted, got = got }
end

-- Its part of G.Job (GoldHour.lua): steps added to `job`, each a few lookups. mapName(map) -> text.
-- d.drops: the rows, the dearest first; d.left: { { id, why } } what was looked up and left out (the diagnostics).
function MD.Add(job, rate, mapName)
    local d, F = job.d, ns.farmLog
    local B = ns.auctionBook
    local ids = {}
    for id in pairs(B and B.Market and B.Market() or {}) do ids[#ids + 1] = id end
    local best, sure = ns.goldHour.Best(d)
    best = sure or best
    local items = MD.Items(ids, { value = F.Value, rate = rate, is = F.ItemIs }, best and best.row.perHour)
    d.looked = #items
    if not (ns.quests.QuestieDB and ns.quests.QuestieDB()) then return end
    local my, Q = A.Safe(UnitLevel("player")), ns.quests
    -- (A step runs with job.at past it already, so what it adds there comes next.)
    local function left(it, why) d.left[#d.left + 1] = { id = it.id, why = why } end
    local function judge(it, ids2)
        local db = Q.QuestieDB()
        local row, why = MD.Row(it, ids2, my, function(npc) return Q.DropRate and Q.DropRate(db, it.id, npc) or nil end)
        if not row then return left(it, why) end
        row.place = mapName(row.map)
        d.drops[#d.drops + 1] = row
    end
    for i, it in ipairs(items) do
        table.insert(job.steps, job.at + i - 1, function()
            local ids2 = droppers(it.id) or {}
            if #ids2 == 0 then return left(it, "no mob in the quest data") end
            if #ids2 > MD.KINDS then return left(it, string.format("hardly ever, from %d kinds of mob", #ids2)) end
            local at = job.at
            for from = 1, #ids2, MD.A_STEP do
                table.insert(job.steps, at, function() for n = from, math.min(#ids2, from + MD.A_STEP - 1) do mobOf(ids2[n]) end end)
                at = at + 1
            end
            table.insert(job.steps, at, function() judge(it, ids2) end)
        end)
    end
end

-- Where a mob lives most: its map, how many places, the places ({ { x, y } }), or nil. A beast you've skinned, one read
-- for a drop, else Questie's by name (its search runs in the background once: nil until then).
-- Asks for the places of these all at once, where only a search by name can tell (one pass over the quest data for all).
function MD.Ask(names)
    local list = {}
    for _, name in ipairs(names) do if byName[name] == nil and not ns.zoneGather.HomeOf(name) then list[#list + 1] = name end end
    if #list > 0 then ns.quests:NPCsByName(list, ns.goldPlan.IsOpen, ns.goldPlan.Repaint) end
end
function MD.Home(name)
    local map, n, list = ns.zoneGather.HomeOf(name)
    if map then return map, n, list end
    local spots = byName[name]
    if spots == nil then
        local all = ns.quests:NPCsByName({ name }, ns.goldPlan.IsOpen, ns.goldPlan.Repaint)
        if all == nil then return nil end
        spots = all[name] and MD.Spots(all[name], mapOf) or {}
        byName[name] = spots
    end
    for m, l in pairs(spots) do if not map or #l > n or (#l == n and m < map) then map, n, list = m, #l, l end end
    return map, n, list
end
-- The arrow to a mob's place: your waypoint, as every "point the arrow here". map (nil: where it lives most); list. -> did it
function MD.GoTo(name, map, list)
    if not list then
        local m, _, l = MD.Home(name)
        map, list = m, l
    end
    local p = map and ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos() or nil
    local x, y = MD.Camp(list, p and p.map == map and p.x and p or nil)
    if not x then
        ns:Print(string.format("Flow doesn't know where %s is yet.", name))
        return false
    end
    ns.waypoint:Set(map, x, y, name)
    return true
end
