-------------------------------------------------------------------------------
-- Flow - Quests/DropTip.lua
-- A mob's tooltip says what it drops for your quests, and how often (0.35.754).
--
-- "I'm also doing the Hardened Shells. And I've killed quite a few of these turtles, and it's still 0 of
-- 9. So if I hold Ctrl while hovering over one of them and targeting them, I'd expect it to show me the
-- drop rate based off a level and mob name."
--
-- Pointing at a mob that drops an item a quest in your log still needs, its tooltip gets a line:
--     Flow: Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it
-- (the quest data's chance for this very mob). Holding Ctrl (Flow's key for more) adds what your own
-- looting has shown ("Your looting: 5 of them, none dropped it yet") and which other mobs drop the
-- item. Pressing or letting go of Ctrl over it redraws it.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local DT = {}
ns.dropTip = DT

DT.OTHERS = 4   -- other droppers named under Ctrl

-- Pure: the mob's number from its GUID ("Creature-0-4372-1-30-4143-0000123456" -> 4143), or nil.
function DT.NpcId(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end
-- Pure: the steps this mob drops something for. goals: the route's goals (Goals.lua: item, npcs = names,
-- text, title); name: the mob's. -> { goal }
function DT.StepsFor(goals, name)
    local out = {}
    if type(name) ~= "string" then return out end
    for _, g in ipairs(goals or {}) do
        if g.item and type(g.npcs) == "table" then
            for _, n in ipairs(g.npcs) do
                if n == name then out[#out + 1] = g; break end
            end
        end
    end
    return out
end
-- Pure: a chance in words ("18%", "2.5%", "not known").
function DT.Pct(rate)
    if type(rate) ~= "number" then return "chance not known" end
    return rate >= 10 and string.format("%d%%", math.floor(rate + 0.5)) or string.format("%.1f%%", rate)
end
-- Pure: a step's words without its quest's name in front ("Hardened Shells: 0 -> 9 Hardened Tortoise Shell" -> "0 -> 9").
function DT.Progress(g)
    local text = tostring(g.text or "")
    return text:match("(%d+ %-> %d+)") or text:match("(%d+/%d+)")
end
-- Pure: the rows. steps: DT.StepsFor's; rateOf(itemId, npcId); npcId: this mob's; full: Ctrl held;
-- tally(itemId, droppers) -> { looted, got } or nil (your looting); nameOf(itemId).
function DT.Rows(steps, rateOf, npcId, full, tally, nameOf)
    local rows = {}
    for _, g in ipairs(steps or {}) do
        local item = (nameOf and nameOf(g.item)) or g.target or ("item " .. tostring(g.item))
        local prog = DT.Progress(g)
        rows[#rows + 1] = string.format("Flow: %s (%s%s): %s from it", tostring(item), tostring(g.title or "your quest"),
            prog and (", " .. prog) or "", DT.Pct(npcId and rateOf(g.item, npcId) or nil))
        if full then
            local t = tally and tally(g.item, g.npcs)
            if t then
                rows[#rows + 1] = t.got > 0 and string.format("  Your looting: %d of %d dropped it (about 1 in %d)", t.got, t.looted, math.max(1, math.floor(t.looted / t.got + 0.5)))
                    or string.format("  Your looting: %d of them, none dropped it yet", t.looted)
            end
            -- The other mobs that drop it.
            local others = {}
            for _, n in ipairs(g.npcs or {}) do others[#others + 1] = n end
            if #others > 1 then
                rows[#rows + 1] = "  Also from: " .. table.concat(others, ", ", 1, math.min(#others, DT.OTHERS)) .. (#others > DT.OTHERS and string.format(" and %d more", #others - DT.OTHERS) or "")
            end
        end
    end
    if #rows > 0 and not full then rows[#rows + 1] = "Hold Ctrl for details" end
    return rows
end

local function questieDB()
    local Q = ns.quests
    local f = Q and Q.QuestieDB
    if type(f) == "function" then local ok, db = pcall(f); return ok and db or nil end
    return f
end
local function rateOf(itemId, npcId) return ns.quests and ns.quests.DropRate and ns.quests.DropRate(questieDB(), itemId, npcId) or nil end
local function tally(itemId, droppers)
    local DL = ns.dropLog
    return DL and DL.Tally and ns.db and ns.db.dropLog and DL.Tally(ns.db.dropLog, itemId, droppers) or nil
end
local function nameOf(id) return A.ItemInfo and (A.ItemInfo(id)) or nil end

local function unitOf(tt)
    if not tt.GetUnit then return nil end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and A.Safe(unit) or nil
    return type(unit) == "string" and unit or nil
end
function DT.Add(tt)
    local unit = unitOf(tt)
    if not unit or A.Safe(UnitIsPlayer(unit)) then return false end
    local name = A.Safe(UnitName(unit))
    local npcId = DT.NpcId(A.Safe(UnitGUID(unit)))
    local goals = ns.nav and ns.nav.Goals and ns.nav:Goals() or {}
    local steps = DT.StepsFor(goals, name)
    if #steps == 0 then return false end
    for i, r in ipairs(DT.Rows(steps, rateOf, npcId, IsControlKeyDown and IsControlKeyDown() or false, tally, nameOf)) do
        if i == 1 or r:find("^Flow:") then tt:AddLine(r, 1, 0.82, 0.25) else tt:AddLine(r, 0.75, 0.75, 0.75) end
    end
    tt:Show()
    return true
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt)
        if tt ~= GameTooltip then return end
        pcall(DT.Add, tt)
    end)
elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(DT.Add, tt) end)
end
-- Ctrl pressed or let go over a mob: its tooltip again, with or without the details.
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key ~= "LCTRL" and key ~= "RCTRL" then return end
    if not (GameTooltip and GameTooltip:IsShown() and unitOf(GameTooltip)) then return end
    if GameTooltip.RefreshData then pcall(GameTooltip.RefreshData, GameTooltip) end
end)
