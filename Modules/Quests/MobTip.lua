-------------------------------------------------------------------------------
-- Flow - Quests/MobTip.lua
-- Holding Ctrl over a mob: what skinning it gives you, and what its kind has dropped for you.
--
-- "It would also be nice if some of the control tooltip information showed like skinning levels, like when
-- will you get a level from skinning this mob, and then maybe also ... drop rates of different items for
-- each of these mobs, but only when control's pressed type of thing."
--
--     Skinning: needs 185, you have 201: probably a point nearly every time (orange); less often from about 210, none from about 285
--     Dropped for you (87 looted): Raptor Flesh 22% (you need it), Wool Cloth 41%, grey junk 60%
--     Skinned by you (23): Heavy Leather 87%, Heavy Hide 9%
--
-- The words are SkinLog.lua's and DropLog.lua's, from your own skinning and looting. Nothing is asked and
-- nothing shows while Ctrl is up (a "ctrl" part of UnitTip.lua). No lines for players, pets, critters or
-- anyone friendly. A quest's items keep the quest data's chance (DropTip.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local MT = {}
ns.mobTip = MT

-- What the game says of a unit, each nil when it's hidden: { name, npcId, level, myLevel, kind, dead, guid,
-- player, owned (a pet or summoned by a player), friend }. Tests give their own.
function MT.Read(unit)
    local guid = A.Safe(UnitGUID(unit))
    return {
        unit = unit, guid = guid, name = A.Safe(UnitName(unit)), npcId = ns.dropTip.NpcId(guid),
        level = A.Safe(UnitLevel(unit)), myLevel = A.Safe(UnitLevel("player")),
        kind = A.Safe(UnitCreatureType and UnitCreatureType(unit)), dead = A.Safe(UnitIsDead(unit)) and true or false,
        player = A.Safe(UnitIsPlayer(unit)) and true or false,
        owned = UnitPlayerControlled and A.Safe(UnitPlayerControlled(unit)) and true or false,
        friend = UnitIsFriend and A.Safe(UnitIsFriend("player", unit)) and true or false,
    }
end
-- Pure: is it a mob to say this of? (npcId comes from its GUID: a player or a pet has none.)
function MT.Wanted(u)
    return u ~= nil and type(u.name) == "string" and u.npcId ~= nil and not (u.player or u.owned or u.friend) and u.kind ~= "Critter"
end

-- Pure: what your route has you collect. goals: its steps. -> { [itemID or lower name] = true }
function MT.Collecting(goals)
    local out = {}
    for _, g in ipairs(goals or {}) do
        if type(g.item) == "number" then out[g.item] = true end
        if type(g.loot) == "string" then out[g.loot:lower()] = true end
    end
    return out
end

-- Pure: the lines, { { text, r, g, b } }. u: MT.Read's; o: entry (DropLog.lua), skill(prof) -> rank, max, unsure, bonus;
-- recs (SkinLog.lua's store); prof, red, can: the corpse's own word; name, value, wanted: DL.TipLines'.
function MT.Lines(u, o)
    local S, DL, out = ns.skinLog, ns.dropLog, {}
    if not MT.Wanted(u) then return out end
    local prof, sure = o.prof, true
    if not prof then prof, sure = S.CanBe(o.entry, u.kind) end
    local rank, max, unsure, bonus
    if prof then rank, max, unsure, bonus = o.skill(prof) end
    if rank then
        local text, band = S.Line({ prof = prof, sure = sure, level = u.level, myLevel = u.myLevel, rank = rank, max = max, unsure = unsure,
            bonus = bonus, rec = o.recs and o.recs[prof], red = o.red, can = o.can })
        local c = S.COLOR[band or ""] or { 0.75, 0.75, 0.75 }
        out[#out + 1] = { text, c[1], c[2], c[3] }
    end
    for _, l in ipairs(DL.TipLines(o.entry, o)) do out[#out + 1] = { l, 0.75, 0.75, 0.75 } end
    return out
end

function MT.Add(tt, unit)
    local u = MT.Read(unit)
    if not MT.Wanted(u) then return false end
    local S, N, F = ns.skinLog, ns.nav, ns.farmLog
    -- (A corpse: the game's own line on it is read first, and kept.)
    local prof, band
    if u.dead then
        local ok, p, b = pcall(S.ReadCorpse, S.Corpse(u.guid, { unit }))
        if ok then prof, band = p, b end
    end
    local collecting
    local lines = MT.Lines(u, {
        entry = ns.db.dropLog and ns.db.dropLog[u.name], recs = ns.db.skins, skill = S.Skill,
        prof = prof, red = prof ~= nil and band == "red", can = prof ~= nil and band ~= "red",
        name = function(id) return (A.ItemInfo(id)) end,
        value = F and F.Value or nil,
        wanted = function(id, name)
            if not collecting then
                collecting = MT.Collecting(N and N.Goals and N:Goals())
                for k in pairs(MT.Collecting(N and ns.rareDrops.With(nil, N.alongGoals))) do collecting[k] = true end
            end
            return collecting[id] or collecting[name:lower()] or false
        end,
    })
    for _, l in ipairs(lines) do tt:AddLine(l[1], l[2], l[3], l[4], true) end
    return #lines > 0
end
ns:Register("unitTipPart", "mob", { order = 70, ctrl = true, write = function(tt, unit) return MT.Add(tt, unit) end })
