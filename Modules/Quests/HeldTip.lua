-------------------------------------------------------------------------------
-- Flow - Quests/HeldTip.lua
-- A mob for a quest step Flow holds off your route says so in its tooltip (0.35.802).
--
-- "I'm passing by Stormheart, and it's got a diamond on his head, and it's not telling me to do that.
-- I'm level 32, and he's a 33 elite ... it should tell me something in the tooltip about how it's just
-- considered too high level ... Other elite quests at this level will not work very well but some will,
-- so we want to let the user know this might be too hard for your current level and we're not
-- recommending it yet."
--
-- The nameplate marks (QuestMarks.lua) show every mob your quests need, held or not; the route leaves
-- out the ones held for your level (Goals.lua: an elite, a quest too far above you, or another objective
-- of the same quest that is). Pointing at such a mob, its tooltip gets one line:
--     Flow isn't recommending this yet: level 33 elite, you're 32. Back on your route at level 36 or
--     in a group. Some are fine solo: your call.
-- The mob is matched by its NPC number (from its GUID) against the step's mobs, never by name alone.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local HT = {}
ns.heldTip = HT

-- Pure: the held steps (heldAt) among lists of steps whose mobs include npcId, the latest level first.
function HT.StepsFor(lists, npcId)
    local out = {}
    if type(npcId) ~= "number" then return out end
    for _, list in ipairs(lists or {}) do
        for _, g in ipairs(list) do
            if type(g) == "table" and g.heldAt and type(g.mobIds) == "table" then
                for _, id in ipairs(g.mobIds) do
                    if id == npcId then out[#out + 1] = g; break end
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.heldAt > b.heldAt end)
    return out
end

-- Pure: the step's highest mob level from its quest data (droppers), or nil.
local function dataLevel(g)
    local top
    for _, m in ipairs(g.droppers or {}) do
        if type(m.max) == "number" and m.max > (top or 0) then top = m.max end
    end
    return top
end

-- Pure: the tooltip's line for a held step. g: the step (heldAt, elite, hard, level, droppers,
-- heldWith); mobLevel: the mob's own level (nil or below 1 when the game won't say); myLevel: yours.
function HT.Line(g, mobLevel, myLevel)
    if type(g) ~= "table" or type(g.heldAt) ~= "number" then return nil end
    local lv = (type(mobLevel) == "number" and mobLevel > 0) and mobLevel or dataLevel(g)
    local you = type(myLevel) == "number" and string.format(", you're %d", myLevel) or ""
    local why
    if g.elite then
        why = (lv and string.format("level %d elite", lv) or "an elite") .. you
    elseif g.hard and type(g.level) == "number" then
        why = string.format("a level %d quest%s", g.level, you)
    elseif g.heldWith then
        why = string.format("its quest also needs %s, which is held", tostring(g.heldWith))
    end
    return string.format("Flow isn't recommending this yet%s. Back on your route at level %d or in a group. Some are fine solo: your call.",
        why and (": " .. why) or "", g.heldAt)
end

local function unitOf(tt)
    if not tt.GetUnit then return nil end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and A.Safe(unit) or nil
    return type(unit) == "string" and unit or nil
end
-- The line for a mob: npcId and its level; lists: the steps to look in (N.blockedGoals). -> line or nil
function HT.LineFor(lists, npcId, mobLevel, myLevel)
    local steps = HT.StepsFor(lists, npcId)
    return steps[1] and HT.Line(steps[1], mobLevel, myLevel) or nil
end
-- What the game says of the unit: { player, npcId, level, myLevel } (each nil when hidden). Tests stand in for it.
function HT.UnitInfo(unit)
    return {
        player = A.Safe(UnitIsPlayer(unit)),
        npcId = ns.dropTip and ns.dropTip.NpcId(A.Safe(UnitGUID(unit))) or nil,
        level = A.Safe(UnitLevel(unit)),
        myLevel = A.Safe(UnitLevel("player")),
    }
end
function HT.Add(tt)
    local N = ns.nav
    if not (N and N.blockedGoals and #N.blockedGoals > 0) then return false end
    local unit = unitOf(tt)
    if not unit then return false end
    local u = HT.UnitInfo(unit)
    if u.player or not u.npcId then return false end
    local line = HT.LineFor({ N.blockedGoals }, u.npcId, u.level, u.myLevel)
    if not line then return false end
    tt:AddLine(line, 1, 0.6, 0.2, true)
    tt:Show()
    return true
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
        if tt ~= GameTooltip then return end
        pcall(HT.Add, tt)
    end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(HT.Add, tt) end)
end
