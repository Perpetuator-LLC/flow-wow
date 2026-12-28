-- Can you attack the mobs a quest sends you to? (26.52.41)
--
-- Stone Tokens sends the Horde after Dalaran Shield Guards, whom the quest data calls friendly to both factions
-- ("AH"). Are they? The same data says otherwise one field further: each NPC's faction template, and a table of which
-- players a template is an enemy of. The Dalaran's (76) is an enemy of the Horde, and other Horde quests ask for its
-- mobs by name. So the "friendly" mark alone isn't believed: MS.Judge reads the template first, and the game's own
-- answer (UnitCanAttack, as you see one) before either. Where nothing tells, the step says Flow isn't sure, and the
-- first look at such a mob settles it.

local _, ns = ...
local MS = {}
ns.mobSides = MS

MS.watch = {}   -- { [npcId] = "unsure" | "check" }: mobs whose answer Flow wants from the game ("check": a "friendly" one it takes for a foe)

local function saved()
    ns.db.quests = ns.db.quests or {}
    ns.db.quests.sides = ns.db.quests.sides or {}
    return ns.db.quests.sides
end
local function mySide() return ns.api.Safe(UnitFactionGroup and UnitFactionGroup("player")) end

-- Pure. flag: who the data calls it friendly to ("A", "H", "AH", nil); enemyOf: its template's enemies among players
-- (1 every player, 2 the Alliance, 4 the Horde, added up; nil: not known); side: yours; seen: the game's answer
-- (true: you can attack it, false: you can't, nil: never seen). -> "fight", "no" or "unsure"
function MS.Judge(flag, enemyOf, side, seen)
    if seen == true then return "fight" elseif seen == false then return "no" end
    if type(enemyOf) == "number" then
        local mine = side == "Horde" and 4 or 2
        if enemyOf % 2 == 1 or math.floor(enemyOf / mine) % 2 == 1 then return "fight" end
    end
    if type(flag) ~= "string" or flag == "" or not side then return "fight" end
    return flag:find(side == "Horde" and "H" or "A", 1, true) and "unsure" or "fight"
end

-- The template table of the quest data (Questie's QuestieDB.factionTemplate), or nil.
local function enemyOf(npc)
    local ok, db = pcall(function() return QuestieLoader and QuestieLoader:ImportModule("QuestieDB") end)
    local t = ok and type(db) == "table" and db.factionTemplate
    return type(t) == "table" and npc.factionID and t[npc.factionID] or nil
end
MS.EnemyOf = enemyOf
-- An NPC: "fight", "no", "unsure", or nil when the data doesn't have it; and its faction template's number.
function MS.Of(id)
    local npc = ns.quests:QuestieGet("GetNPC", id)
    if type(npc) ~= "table" then return nil end
    local side = mySide()
    local e = side and (saved()[side] or {})[id]
    return MS.Judge(npc.friendlyToFaction, enemyOf(npc), side, e and e.attack), npc.factionID, npc
end

-- Pure: the line for a step whose mobs are these ({ { id, name } }), or nil. sideOf(id): MS.Of's word. One you can
-- fight is enough for the step.
function MS.LineFor(mobs, sideOf)
    local unsure, no = {}, {}
    for _, m in ipairs(mobs or {}) do
        local s = sideOf(m.id)
        if s == "unsure" then unsure[#unsure + 1] = m.name elseif s == "no" then no[#no + 1] = m.name else return nil end
    end
    if #unsure > 0 then
        return string.format("Flow isn't sure you can attack %s: the quest data calls them friendly to your side. Point at one, and Flow keeps the game's answer.", tostring(unsure[1]))
    elseif #no > 0 then
        return string.format("The game says you can't attack %s. Read the quest's text for another way.", tostring(no[1]))
    end
    return nil
end
-- The line for a step, and its mobs watched for (Goals.lua).
function MS.StepLine(mobs)
    for _, m in ipairs(mobs or {}) do
        if m.id and not MS.watch[m.id] then
            local side, _, npc = MS.Of(m.id)
            local flag = npc and npc.friendlyToFaction
            local e = (saved()[mySide() or ""] or {})[m.id]
            if not e and (side == "unsure" or (side == "fight" and MS.Judge(flag, nil, mySide()) == "unsure")) then
                MS.watch[m.id] = side == "unsure" and "unsure" or "check"
            end
        end
    end
    return MS.LineFor(mobs, function(id) return (MS.Of(id)) end)
end

-- A mob in view: the game's answer for one that's watched.
function MS.See(unit)
    if not next(MS.watch) then return end
    local WG = ns.whoGives
    local id = WG and WG.NpcIdOf and WG.NpcIdOf(unit)
    local why = id and MS.watch[id]
    if not why then return end
    local attack = ns.api.Safe(UnitCanAttack and UnitCanAttack("player", unit))
    if attack == nil then return end
    MS.Keep(id, attack == true, ns.api.Safe(UnitReaction and UnitReaction(unit, "player")), ns.api.Safe(UnitName(unit)), mySide(), why)
end
-- Kept for your side; a step that said "not sure" is told again.
function MS.Keep(id, attack, reaction, name, side, why)
    if not side then return end
    local all = saved()
    all[side] = all[side] or {}
    all[side][id] = { attack = attack, reaction = reaction, name = name, at = time() }
    MS.watch[id] = nil
    ns:Log("quests", string.format("%s (%d): the game says you %s attack it (reaction %s)", tostring(name), id, attack and "can" or "can't", tostring(reaction)))
    if (why == "unsure" or not attack) and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("whether a quest's mob can be attacked") end
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(MS.See, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(MS.See, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(MS.See, unit) end)

-- The diagnostics' "quest mobs' sides".
function MS.Lines()
    local out = { "quest mobs the data calls friendly to your side (Flow goes by their faction template, then by the game once you see one):" }
    local ids = {}
    for id in pairs(MS.watch) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local side, template, npc = MS.Of(id)
        out[#out + 1] = string.format("  %s (%d): template %s, an enemy of %s: %s; not seen by the game yet", tostring(npc and npc.name), id,
            tostring(template), tostring(npc and enemyOf(npc)), side == "fight" and "Flow takes it for one to fight" or "not sure")
    end
    for side, list in pairs(saved()) do
        for id, e in pairs(list) do
            out[#out + 1] = string.format("  %s (%d), as %s: the game says you %s attack it, reaction %s, %s", tostring(e.name), id, side,
                e.attack and "can" or "can't", tostring(e.reaction), date and date("%d %b %H:%M", e.at) or "?")
        end
    end
    if #out == 1 then out[2] = "  none" end
    return out
end
