-- A collect step names who to kill (0.35.984).
--
-- "It says elite Test of Strength 0/1 Fragments of Rok'Alim ... I don't have these fragments
-- of Rok'Alim, so I don't know what to do with that part either." The step read the quest log's
-- own words, the thing to bring and nothing of where it comes from, though Flow knew it drops
-- from one elite, Rok'Alim the Pounder, seen at two places. Now a collect step whose item drops
-- from mobs starts with them, the person first as in 0.35.944:
--   "Kill Rok'Alim the Pounder (elite) for Fragments of Rok'Alim 0/1"
-- With several mobs, the two to kill first (26.53.63: the quickest for you, KillFirst.lua); a single named mob (elite, rare, boss)
-- seen at a few places says it's at one of them. The quest log's words stay in the tooltip.

local _, ns = ...
local Q = ns.quests
if not Q then return end

Q.ROAM_MAX = 12   -- a named mob seen at more places than this is a kind of mob, not one that moves between spots

-- Pure: the word for a mob's rank in Questie's data (0 normal, 1 elite, 2 rare elite, 3 boss, 4 rare).
function Q.RankWord(rank)
    rank = tonumber(rank) or 0
    if rank == 1 then return "elite" elseif rank == 2 then return "rare elite"
    elseif rank == 3 then return "boss" elseif rank == 4 then return "rare" end
    return nil
end

-- Pure: how many places a mob is seen at. spawns: Questie's { [zone] = { { x, y }, ... } }.
function Q.SpawnCount(spawns)
    local n = 0
    for _, list in pairs(type(spawns) == "table" and spawns or {}) do
        if type(list) == "table" then n = n + #list end
    end
    return n
end

-- Pure: a single named mob moving between a few spots: how many (nil: not one).
--   mobs: { { name, rank, spots, rate } }
function Q.Roams(mobs)
    if type(mobs) ~= "table" or #mobs ~= 1 then return nil end
    local m = mobs[1]
    local n = tonumber(m.spots) or 0
    if Q.RankWord(m.rank) and n >= 2 and n <= Q.ROAM_MAX then return n end
    return nil
end

-- Pure: the mobs with a name, the likeliest to drop it first (an unknown chance last, then the
-- data's own order). Shared by the step's words and the item tooltip's list (ItemSource.lua, 0.35.997).
function Q.ByRate(mobs)
    local list = {}
    for i, m in ipairs(type(mobs) == "table" and mobs or {}) do if m.name then list[#list + 1] = { m = m, i = i } end end
    table.sort(list, function(a, b)
        local ra, rb = tonumber(a.m.rate) or -1, tonumber(b.m.rate) or -1
        if ra ~= rb then return ra > rb end
        return a.i < b.i
    end)
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = e.m end
    return out
end

-- The mobs that drop an item, read from QuestieDB: { { id, name, rank, rate, min, max, spots } }, in the
-- data's order (Q.ByRate sorts them). npcIds: the item's npcDrops. The tooltip's reader (0.35.997), with the
-- same rate (Q.DropRate), rank and spots a collect step reads.
function Q.DroppersOf(itemId, npcIds)
    local db = Q.QuestieDB and Q.QuestieDB()
    local out = {}
    for _, npcId in ipairs(type(npcIds) == "table" and npcIds or {}) do
        local okN, npc = pcall(Q.QuestieGet, Q, "GetNPC", npcId)
        if okN and type(npc) == "table" and npc.name then
            out[#out + 1] = { id = npcId, name = npc.name, rank = npc.rank, min = npc.minLevel, max = npc.maxLevel,
                rate = Q.DropRate and Q.DropRate(db, itemId, npcId) or nil, spots = Q.SpawnCount(npc.spawns) }
        end
    end
    return out
end

-- Pure: the step's words for a collect objective whose item drops from mobs, or nil (no mob
-- to name: the quest's own words stay).
--   what: the item; have, need: its count (nil: not known); mobs: { { name, rank, spots, rate } };
--   order: the same, who to kill first at the front (KillFirst.lua; nil: the likeliest)
function Q.DropperText(what, have, need, mobs, order)
    if not what or type(mobs) ~= "table" or #mobs == 0 then return nil end
    local list = {}
    for _, m in ipairs(order or Q.ByRate(mobs)) do list[#list + 1] = { m = m } end
    if #list == 0 then return nil end
    local function named(m)
        local w = Q.RankWord(m.rank)
        return w and string.format("%s (%s)", m.name, w) or m.name
    end
    local who
    if #list == 1 then who = named(list[1].m)
    elseif #list == 2 then who = named(list[1].m) .. " or " .. named(list[2].m)
    else who = named(list[1].m) .. ", " .. named(list[2].m) .. " or others" end
    local count = need and string.format(" %d/%d", tonumber(have) or 0, need) or ""
    return string.format("Kill %s for %s%s", who, what, count)
end

-- Pure: the tooltip line for a named mob moving between spots, or nil.
function Q.RoamLine(name, n)
    if not (name and n) then return nil end
    return string.format("%s is at one of %d places it's seen: if it isn't at one, the arrow takes you to the next.", name, n)
end
