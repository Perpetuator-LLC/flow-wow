-- Learns which items your professions use. Every time you open a profession
-- window, Flow reads its recipes and remembers each reagent:
--   db.reagents[itemID] = { [profession] = "first recipe that uses it" }
-- Used by the keep rules (Disposition.lua) so materials you'll craft with
-- aren't sold.

local _, ns = ...
local R = {}
ns.reagents = R

local function itemID(link) return link and tonumber(link:match("item:(%d+)")) end

-- Pure: one use into an item's record. A recipe belongs to one profession:
-- filing it under `profession` drops the same recipe from any other name
-- (0.35.475: "why is silk marked as cooking?" First Aid's recipes had been
-- filed under Cooking and under no name at all, so Silk Cloth read "for
-- Cooking: Heavy Silk Bandage").
function R.File(r, profession, recipe)
    r = r or {}
    if type(profession) ~= "string" or profession == "" then return r end
    if type(recipe) == "string" then
        for other, what in pairs(r) do
            if other ~= profession and what == recipe then r[other] = nil end
        end
    end
    if not r[profession] then r[profession] = recipe or true end
    return r
end
local function remember(profession, id, recipe)
    if not id or not profession or profession == "" then return end
    ns.db.reagents[id] = R.File(ns.db.reagents[id], profession, recipe)
end

-- Classic-style trade skill window.
local function scanClassic()
    if not (GetNumTradeSkills and GetTradeSkillLine) then return false end
    local profession = GetTradeSkillLine()
    if not profession or profession == "UNKNOWN" then return false end
    for i = 1, GetNumTradeSkills() do
        local name, kind = GetTradeSkillInfo(i)
        if kind ~= "header" and GetTradeSkillNumReagents then
            for j = 1, GetTradeSkillNumReagents(i) do
                remember(profession, itemID(GetTradeSkillReagentItemLink(i, j)), name)
            end
        end
    end
    return true
end

-- Modern trade skill UI.
local function scanModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeSchematic) then return false end
    -- (0.35.475: the name of the window that's open, asked the way the recipe
    -- reader asks (Recipes.lua R.OpenName), which has always filed recipes
    -- rightly. "The base profession" was the wrong question on this game: it
    -- answered Cooking, or nothing, with First Aid's window open.)
    local profession = ns.recipes and ns.recipes.OpenName and ns.recipes.OpenName() or nil
    if not profession then
        local line = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
        profession = line and line.professionName
    end
    if not profession or profession == "" then return false end
    for _, recipeID in ipairs(T.GetAllRecipeIDs() or {}) do
        local ok, s = pcall(T.GetRecipeSchematic, recipeID, false)
        if ok and s then
            for _, slot in ipairs(s.reagentSlotSchematics or {}) do
                for _, r in ipairs(slot.reagents or {}) do remember(profession, r.itemID, s.name) end
            end
        end
    end
    return true
end

local function scan()
    -- (0.35.924) Another player's window (a profession linked in chat) isn't what you craft
    -- with: its materials aren't yours to keep (Recipes.lua R.OpenIsMine; the recipe book has them).
    local okMine, mine = pcall(function() return ns.recipes and ns.recipes.OpenIsMine and ns.recipes.OpenIsMine() end)
    if okMine and mine == false then return end
    -- Each scanner checks for its own API; whichever this client has runs.
    pcall(scanModern)
    pcall(scanClassic)
    if ns.disposition then ns.disposition:Invalidate() end
end

-- Professions (by name) that use this item, from what Flow has learned.
function R:UsedBy(id)
    return id and ns.db.reagents[id]
end

ns:OnLoad(function(saved) saved.reagents = saved.reagents or {} end)
-- Reagents come from your recipes: per character, and from the old shared
-- data only for professions you have.
ns:PerCharacter("reagents", { later = true, adopt = function(old, _, current)
    local mine = ns.api.ProfessionSet()
    if next(mine) == nil then return false end
    current = current or {}
    for id, uses in pairs(old) do
        for prof, recipe in pairs(type(uses) == "table" and uses or {}) do
            if mine[prof] then
                current[id] = current[id] or {}
                if current[id][prof] == nil then current[id][prof] = recipe end
            end
        end
    end
    return current
end })

for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE" }) do
    ns:On(ev, function() C_Timer.After(0.3, scan) end)
end
