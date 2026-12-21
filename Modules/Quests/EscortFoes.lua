-------------------------------------------------------------------------------
-- Flow - Quests/EscortFoes.lua
-- An escort waits until you're strong enough for what attacks it (0.35.869).
--
-- A level 33 druid in Desolace: "When I accepted that, we got about a football
-- field down the road, and a bunch of level 37s and 40s spawned and smashed me."
-- (The quest taken was the level 38 Gizelton Caravan, from the caravan's other
-- giver: the diagnostics' "took" line. 0.35.869 also planned every escort from
-- its own level with no Quest levels allowance; 0.35.870 took that out, since the
-- death was on a quest already above the limit, and the player wants the level 35
-- one at 33: the Quest levels setting decides, as for any quest.)
--
-- An escort can't be paused: once it walks, its ambushes come in packs, often
-- above the quest's own level, and you can't pull them one at a time. So:
--   * while an escort is in your log and you fight, the levels of the enemies
--     fighting you are kept for that quest (ns.db.facts.escortFoes, account-
--     wide, shared with /flow places share as A lines), and the escort then
--     waits until you're within EF.MARGIN levels of the strongest;
--   * solo only; in a group it's yours to judge. The held step names the attacker.
-- Nothing here names a quest or a creature: it reads the quest log, the
-- nameplates in the fight and the quest data's level.
-------------------------------------------------------------------------------

local _, ns = ...
local EF = {}
ns.escortFoes = EF

EF.MARGIN = 2        -- an escort waits until the strongest attacker seen is at most this many levels above you
EF.SKULL = 10        -- a "??" enemy (level -1) counts as this many levels above you

-- Pure: the level an escort waits for, or nil (nothing known: the Quest levels setting decides, as for
-- any quest). foe: { hi, name } or nil.
function EF.Need(foe)
    local hi = type(foe) == "table" and tonumber(foe.hi) or nil
    return hi and hi - EF.MARGIN or nil
end

-- Pure: why an escort waits, or nil when it doesn't. level: yours; grouped: in a party.
-- -> text, the level it comes back at
function EF.Held(foe, level, grouped)
    if grouped then return nil end
    local need = EF.Need(foe)
    if not (need and level) or level >= need then return nil end
    return string.format("escort: it was attacked by level %d%s when it was tried, and it can't be paused once it walks: back on the route at level %d (or in a group)",
        foe.hi, type(foe.name) == "string" and foe.name ~= "" and (" (" .. foe.name .. ")") or "", need), need
end

-- Pure enough: an enemy of level `lv` fought you on escort `quest`; the strongest is kept.
-- store: ns.db.facts.escortFoes ({ [quest] = { hi, name } }). -> true when it's the new strongest.
function EF.Note(store, quest, lv, name, yours)
    if type(store) ~= "table" or type(quest) ~= "number" then return false end
    lv = tonumber(lv)
    if not lv then return false end
    if lv < 0 then lv = (tonumber(yours) or 0) + EF.SKULL end
    local e = store[quest]
    if e and (e.hi or 0) >= lv then return false end
    store[quest] = { hi = lv, name = type(name) == "string" and name:sub(1, 64) or nil }
    return true
end

-- What's known for an escort: yours, else what came with Flow (Facts.lua F.Shared().escortFoes).
function EF.Of(quest, own, shared)
    own = own or (ns.db and ns.db.facts and ns.db.facts.escortFoes) or {}
    shared = shared or (ns.facts and ns.facts.Shared and ns.facts.Shared().escortFoes) or {}
    local a, b = own[quest], shared[quest]
    if a and b then return (a.hi or 0) >= (b.hi or 0) and a or b end
    return a or b
end

-- An escort's pickup held while you're below it (once taken, it's yours: its steps are never held mid-walk).
-- Changes `g` in place. -> true when held.
function EF.Hold(g, quest)
    if type(g) ~= "table" or g.blockedBy then return false end
    local level = UnitLevel and ns.api.Safe(UnitLevel("player")) or nil
    local grouped = IsInGroup and IsInGroup() or false
    local text, need = EF.Held(EF.Of(quest), level, grouped)
    if not text then return false end
    g.blockedBy, g.blockedShort, g.heldAt = text, "at level " .. need, need
    return true
end

-------------------------------------------------------------------------------
-- Learning from the fight
-------------------------------------------------------------------------------

EF.fighting = nil   -- quest ids of the escorts in your log during this fight (set as it starts)

-- The escorts in your log, still to do: { quest id, ... }.
-- (26.51.46) Pure: the escorts still to do in a quest log (ns.quests.LogEntries' shape), by either rule Flow has:
-- the quest data's event words (Q.IsEscortQuest, which knows "caravan", as the walker log's watched runs go by) or
-- an objective's first word (ns.quests.IsEscort: escort, protect, accompany). This used the second alone, so a
-- caravan's attackers were never kept. rawOf(id) -> the quest data's record (nil: not known).
function EF.EscortsIn(log, rawOf)
    local out, Q = {}, ns.quests
    for _, q in ipairs(type(log) == "table" and log or {}) do
        if type(q) == "table" and q.id and q.id > 0 and not q.complete and not q.failed then
            local raw = rawOf and rawOf(q.id) or nil
            if (raw and Q.IsEscortQuest and Q.IsEscortQuest(raw)) or (Q.IsEscort and Q.IsEscort(q.objectives)) then
                out[#out + 1] = q.id
            end
        end
    end
    return out
end
-- The escorts in your log, still to do: { quest id, ... }. (26.51.46: read with the shared quest-log reader,
-- ns.quests.LogEntries, which also knows the older quest-log calls; this asked only C_QuestLog.)
function EF.ActiveEscorts()
    local Q = ns.quests
    if not (Q and Q.LogEntries) then return {} end
    local ok, log = pcall(Q.LogEntries)
    if not ok then return {} end
    return EF.EscortsIn(log, function(id) return Q.QuestieGet and Q:QuestieGet("GetQuest", id) or nil end)
end

-- An enemy unit in the fight: kept for every escort in your log when it's fighting you.
local function noteUnit(unit)
    if not (EF.fighting and #EF.fighting > 0 and unit and UnitExists(unit)) then return end
    if not UnitCanAttack("player", unit) or not ns.api.Safe(UnitAffectingCombat(unit)) then return end
    local lv = ns.api.Safe(UnitLevel(unit))
    if type(lv) ~= "number" then return end
    local name = ns.api.Safe(UnitName(unit))
    local mine = ns.api.Safe(UnitLevel("player"))
    ns.db.facts.escortFoes = ns.db.facts.escortFoes or {}
    for _, quest in ipairs(EF.fighting) do
        if EF.Note(ns.db.facts.escortFoes, quest, lv, type(name) == "string" and name or nil, mine) then
            ns:Log("facts", string.format("escort %d: attacked by level %s %s", quest, tostring(lv), tostring(name)))
            if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("an escort's attackers") end
        end
    end
end
EF._NoteUnit = noteUnit   -- (tests: with no escort in the fight it does nothing)

ns:On("PLAYER_REGEN_DISABLED", function()
    local ok, list = pcall(EF.ActiveEscorts)
    EF.fighting = ok and list or nil
    if not (EF.fighting and #EF.fighting > 0 and C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
        pcall(noteUnit, plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit))
    end
end)
ns:On("PLAYER_REGEN_ENABLED", function() EF.fighting = nil end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) if EF.fighting then pcall(noteUnit, unit) end end)
ns:On("PLAYER_TARGET_CHANGED", function() if EF.fighting then pcall(noteUnit, "target") end end)

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.escortFoes = saved.facts.escortFoes or {}
end)

-- Diagnostics: what's known for each escort.
function EF.Lines()
    local out = {}
    local function add(src, label)
        for quest, e in pairs(src or {}) do
            if type(e) == "table" then
                out[#out + 1] = string.format("  escort %s: attacked by up to level %s%s (%s): waits for level %s", tostring(quest), tostring(e.hi),
                    e.name and (" " .. e.name) or "", label, tostring(EF.Need(e)))
            end
        end
    end
    add(ns.db.facts and ns.db.facts.escortFoes, "yours")
    add(ns.facts and ns.facts.Shared and ns.facts.Shared().escortFoes, "came with Flow")
    return out
end
