-------------------------------------------------------------------------------
-- Flow - Quests/EscortFoes.lua
-- An escort waits until you're strong enough for what attacks it (0.35.869).
--
-- A level 33 druid in Desolace: "Flow told me to accept Bodyguard for Hire
-- (level 35). We got about a football field down the road, and a bunch of
-- level 37s and 40s spawned and smashed me. We're going to have to be a higher
-- level before we do that."
--
-- An escort can't be paused: once it walks, its ambushes come in packs, often
-- above the quest's own level, and you can't pull them one at a time. So:
--   * an escort is planned only from its own level (no "Quest levels" slack
--     above you: EF.Need), solo; in a group it's yours to judge;
--   * while an escort is in your log and you fight, the levels of the enemies
--     fighting you are kept for that quest (ns.db.facts.escortFoes, account-
--     wide, shared with /flow places share as A lines), and the escort then
--     waits until you're within EF.MARGIN levels of the strongest;
--   * the held step says which: its level, or what attacked it last time.
-- Nothing here names a quest or a creature: it reads the quest log, the
-- nameplates in the fight and the quest data's level.
-------------------------------------------------------------------------------

local _, ns = ...
local EF = {}
ns.escortFoes = EF

EF.MARGIN = 2        -- an escort waits until the strongest attacker seen is at most this many levels above you
EF.SKULL = 10        -- a "??" enemy (level -1) counts as this many levels above you

-- Pure: the level an escort is planned from. questLevel: the quest's; foe: { hi, name } or nil.
function EF.Need(questLevel, foe)
    local need = tonumber(questLevel) or 0
    local hi = type(foe) == "table" and tonumber(foe.hi) or nil
    if hi and hi - EF.MARGIN > need then need = hi - EF.MARGIN end
    return need
end

-- Pure: why an escort waits, or nil when it doesn't. level: yours; grouped: in a party.
-- -> text, the level it comes back at
function EF.Held(questLevel, foe, level, grouped)
    if grouped then return nil end
    local need = EF.Need(questLevel, foe)
    if not level or level >= need then return nil end
    local hi = type(foe) == "table" and tonumber(foe.hi) or nil
    if hi and hi - EF.MARGIN >= (tonumber(questLevel) or 0) then
        return string.format("escort: it was attacked by level %d%s when it was tried: back on the route at level %d (or in a group)",
            hi, type(foe.name) == "string" and foe.name ~= "" and (" (" .. foe.name .. ")") or "", need), need
    end
    return string.format("level %d escort: it can't be paused once it walks, and its ambushes come in packs: back on the route at level %d (or in a group)",
        tonumber(questLevel) or 0, need), need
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
-- Changes `g` in place; questLevel: the quest's level. -> true when held.
function EF.Hold(g, quest, questLevel)
    if type(g) ~= "table" or g.blockedBy then return false end
    local level = UnitLevel and ns.api.Safe(UnitLevel("player")) or nil
    local grouped = IsInGroup and IsInGroup() or false
    local text, need = EF.Held(questLevel, EF.Of(quest), level, grouped)
    if not text then return false end
    g.blockedBy, g.blockedShort, g.heldAt = text, "at level " .. need, need
    return true
end

-------------------------------------------------------------------------------
-- Learning from the fight
-------------------------------------------------------------------------------

EF.fighting = nil   -- quest ids of the escorts in your log during this fight (set as it starts)

-- The escorts in your log, still to do: { quest id, ... }.
function EF.ActiveEscorts()
    local out = {}
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives) then return out end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            local objs = {}
            for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                objs[#objs + 1] = { text = o.text, finished = o.finished }
            end
            if ns.quests.IsEscort and ns.quests.IsEscort(objs) then out[#out + 1] = info.questID end
        end
    end
    return out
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
                out[#out + 1] = string.format("  escort %s: attacked by up to level %s%s (%s): planned from level %d", tostring(quest), tostring(e.hi),
                    e.name and (" " .. e.name) or "", label, EF.Need(nil, e))
            end
        end
    end
    add(ns.db.facts and ns.db.facts.escortFoes, "yours")
    add(ns.facts and ns.facts.Shared and ns.facts.Shared().escortFoes, "came with Flow")
    return out
end
