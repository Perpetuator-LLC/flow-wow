-- Remembers what your profession windows show: each recipe you know, its
-- colour (difficulty) at your skill then, and its reagents. The planner
-- prefers this over the guide data, because it's this client's real list.
--   ns.db.crafting[<profession>] = { rank, seenAt, reader, recipes = { [name] = {
--       item, diff = "optimal"|"medium"|"easy"|"trivial", reagents = { [itemID] = n },
--       partial = true when Flow doesn't know all its materials } } }
-- reader: which of the game's ways gave the list (R.READERS; nil: read before 0.35.922).

local _, ns = ...
local R = {}
ns.recipes = R

local DIFF = { [0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial" }
R.READERS = {
    classic = "the classic calls",
    modern = "the newer calls, one material at a time",
    schematic = "the newer calls, from the recipe's schematic",
    none = "the newer calls, which gave no materials",
}

local function itemId(link)
    return link and tonumber(link:match("item:(%d+)"))
end

-- (0.35.922) An empty list of materials is never "made from nothing": it's a read the game
-- didn't answer. On 2026-12-11 Blacksmithing and Mining, read on 7 Nov by a Flow that had no
-- other way to read them, had six recipes saved with no materials and nothing to say so.
-- So a recipe with none is marked partial, as one missing a material is.
function R.Settle(r)
    if type(r) ~= "table" then return r end
    if type(r.reagents) ~= "table" then r.reagents = {} end
    if next(r.reagents) == nil then r.partial = true end
    return r
end

-- Every saved recipe settled (what was saved before 0.35.922 too), and a list filed under
-- no name dropped (the classic call once said "" for the window: 14 Nov, First Aid's
-- recipes under ""). Returns how many recipes it marked.
function R.SettleAll(crafting)
    local marked = 0
    if type(crafting) ~= "table" then return marked end
    local blank = crafting[""]
    if type(blank) == "table" and type(blank.recipes) == "table" then crafting[""] = nil end
    for _, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then
            for _, r in pairs(d.recipes) do
                local was = type(r) == "table" and r.partial
                R.Settle(r)
                if type(r) == "table" and r.partial and not was then marked = marked + 1 end
            end
        end
    end
    return marked
end

-- A new read that couldn't give a recipe's materials keeps an earlier read that did
-- (the game hadn't loaded an item yet: the list comes back short, then whole later).
function R.Merge(old, new)
    for name, r in pairs(new or {}) do
        local o = type(old) == "table" and old[name]
        if type(r) == "table" and r.partial and type(o) == "table" and not o.partial
            and type(o.reagents) == "table" and next(o.reagents) then
            local copy = {}
            for id, n in pairs(o.reagents) do copy[id] = n end
            r.reagents, r.partial = copy, nil
        end
    end
    return new
end

-- The profession's name as the game gave it, or nil ("" and "UNKNOWN" are no answer).
local function profName(prof)
    if type(prof) ~= "string" or prof == "" or prof == "UNKNOWN" then return nil end
    return prof
end

-- Classic-style API (GetTradeSkillInfo and friends).
local function readClassic()
    if not (GetTradeSkillLine and GetNumTradeSkills and GetTradeSkillInfo) then return end
    local prof, rank = GetTradeSkillLine()
    prof = profName(prof)
    if not prof then return end
    local recipes = {}
    for i = 1, GetNumTradeSkills() do
        local name, kind = GetTradeSkillInfo(i)
        if name and kind and kind ~= "header" and kind ~= "subheader" then
            local r = { diff = kind, reagents = {} }
            r.item = GetTradeSkillItemLink and itemId(GetTradeSkillItemLink(i))
            for j = 1, (GetTradeSkillNumReagents and GetTradeSkillNumReagents(i) or 0) do
                local _, _, count = GetTradeSkillReagentInfo(i, j)
                local id = GetTradeSkillReagentItemLink and itemId(GetTradeSkillReagentItemLink(i, j))
                -- The game hadn't loaded that item yet: the list is incomplete,
                -- so Flow doesn't treat the recipe as makeable from the rest.
                if id and count then r.reagents[id] = count else r.partial = true end
            end
            recipes[name] = R.Settle(r)
        end
    end
    return prof, rank, recipes, "classic"
end

-- A recipe's materials from its schematic (newest API), into r.reagents.
-- Only the plain, required ones: optional extras aren't needed to make it.
local function schematicReagents(getSchematic, id, r)
    local ok, s = pcall(getSchematic, id, false)
    if not (ok and type(s) == "table") then r.partial = true return end
    local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
    for _, slot in ipairs(s.reagentSlotSchematics or {}) do
        if (slot.reagentType == nil or slot.reagentType == BASIC) and slot.required ~= false then
            local first = slot.reagents and slot.reagents[1]
            local rid, count = first and first.itemID, slot.quantityRequired
            if rid and count and count > 0 then r.reagents[rid] = count else r.partial = true end
        end
    end
end
R._schematicReagents = schematicReagents  -- (tests)

-- Newer API (C_TradeSkillUI), where the classic one is gone.
local function readModern()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then return end
    local prof, rank
    if T.GetTradeSkillLine then prof, rank = T.GetTradeSkillLine() end
    prof = profName(prof)
    if (not prof) and T.GetBaseProfessionInfo then
        local info = T.GetBaseProfessionInfo()
        prof, rank = profName(info and info.professionName), info and info.skillLevel
    end
    if not prof then return end
    local recipes, reader = {}, "none"
    for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
        local info = T.GetRecipeInfo(id)
        if info and info.learned then
            local r = { diff = info.difficulty or DIFF[info.relativeDifficulty], reagents = {} }
            if T.GetRecipeItemLink then r.item = itemId(T.GetRecipeItemLink(id)) end
            if T.GetRecipeNumReagents and T.GetRecipeReagentItemLink and T.GetRecipeReagentInfo then
                reader = "modern"
                for j = 1, T.GetRecipeNumReagents(id) or 0 do
                    local _, _, count = T.GetRecipeReagentInfo(id, j)
                    local rid = itemId(T.GetRecipeReagentItemLink(id, j))
                    if rid and count then r.reagents[rid] = count else r.partial = true end
                end
            elseif T.GetRecipeSchematic then
                -- This client has no per-reagent calls: without this, every
                -- recipe was saved with no materials at all.
                reader = "schematic"
                schematicReagents(T.GetRecipeSchematic, id, r)
            end
            -- (Neither: no materials read, and R.Settle says so.)
            recipes[info.name] = R.Settle(r)
        end
    end
    return prof, rank, recipes, reader
end

-- The profession whose window is open, by the name the readers above file
-- recipes under (nil: none, or the game doesn't say). For Reagents.lua.
function R.OpenName()
    if GetTradeSkillLine then
        local ok, prof = pcall(GetTradeSkillLine)
        if ok and type(prof) == "string" and prof ~= "" and prof ~= "UNKNOWN" then return prof end
    end
    local T = C_TradeSkillUI
    if T and T.GetTradeSkillLine then
        local ok, prof = pcall(T.GetTradeSkillLine)
        if ok and type(prof) == "string" and prof ~= "" and prof ~= "UNKNOWN" then return prof end
    end
    return nil
end

function R:Record()
    local ok, prof, rank, recipes, reader = pcall(readClassic)
    if not (ok and prof) then ok, prof, rank, recipes, reader = pcall(readModern) end
    if not (ok and prof and recipes and next(recipes)) then return end
    local old = ns.db.crafting[prof]
    R.Merge(type(old) == "table" and old.recipes, recipes)
    ns.db.crafting[prof] = { rank = rank, seenAt = time(), reader = reader, recipes = recipes }
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("profession window read") end
end

-- (0.35.922) The diagnostics' "recipes read": per profession, when and how its window was
-- read, and the recipes whose materials Flow doesn't know (left out of what's made from
-- materials until that window is opened again). crafting: ns.db.crafting unless given (tests).
function R.Lines(crafting, now)
    crafting = crafting or (ns.db and ns.db.crafting) or {}
    local profs = {}
    for prof, d in pairs(crafting) do
        if type(d) == "table" and type(d.recipes) == "table" then profs[#profs + 1] = prof end
    end
    table.sort(profs)
    local out = { string.format("Flow: recipes read from profession windows: %d profession%s", #profs, #profs == 1 and "" or "s") }
    for _, prof in ipairs(profs) do
        local d = crafting[prof]
        local n, unread = 0, {}
        for name, r in pairs(d.recipes) do
            n = n + 1
            if type(r) ~= "table" or r.partial or type(r.reagents) ~= "table" or next(r.reagents) == nil then unread[#unread + 1] = name end
        end
        table.sort(unread)
        local when = type(d.seenAt) == "number" and date and date("%Y-%m-%d %H:%M", d.seenAt) or "?"
        local days = type(d.seenAt) == "number" and now and math.floor((now - d.seenAt) / 86400) or nil
        local how = d.reader and (R.READERS[d.reader] or tostring(d.reader)) or "a Flow before 0.35.922"
        local line = string.format("  %s: skill %s, read %s%s by %s; %d recipe%s", tostring(prof), tostring(d.rank or "?"),
            when, days and string.format(" (%d d ago)", days) or "", how, n, n == 1 and "" or "s")
        if #unread > 0 then
            line = line .. string.format(", %d without all materials (open the window to read them again): %s", #unread, table.concat(unread, ", "))
        end
        out[#out + 1] = line
    end
    return out
end

-- What Flow knows of a profession's recipes (nil if you haven't opened it yet).
function R:Known(prof)
    local d = ns.db.crafting and ns.db.crafting[prof]
    return d and d.recipes, d and d.rank
end

ns:OnLoad(function(saved)
    saved.crafting = saved.crafting or {}
    R.SettleAll(saved.crafting)
end)
-- (Recipes adopted from the old shared data come at login.)
ns:On("PLAYER_LOGIN", function() if ns.db then R.SettleAll(ns.db.crafting) end end)
-- Your recipes are your character's. From the old shared data, a character
-- takes the professions it has (checked at login, when the game knows).
ns:PerCharacter("crafting", { later = true, adopt = function(old, _, current)
    local mine = ns.api.ProfessionSet()
    if next(mine) == nil then return false end   -- no professions seen yet: try next login
    current = current or {}
    for prof, rec in pairs(old) do
        if mine[prof] and current[prof] == nil then current[prof] = rec end
    end
    current.active = current.active or {}
    for prof, want in pairs(type(old.active) == "table" and old.active or {}) do
        if mine[prof] and current.active[prof] == nil then current.active[prof] = want end
    end
    current.drops = current.drops or old.drops   -- where items drop: anyone's
    return current
end })

for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE" }) do
    ns:On(ev, function() C_Timer.After(0.3, function() R:Record() end) end)
end

-- Learning a recipe at a trainer doesn't open the profession window, so the
-- record above wouldn't know until you next open it, and "Learn X" steps
-- stayed on the route. The game's chat line ("You have learned how to create
-- a new item: Heavy Linen Bandage.") and NEW_RECIPE_LEARNED tell us at once.
function R:MarkKnown(name)
    if not name then return false end
    local prof
    for p, g in ns:Each("profGuide") do
        for _, s in ipairs(g.steps or {}) do if s.recipe == name then prof = p end end
    end
    if not prof then
        for p, d in pairs(ns.db.crafting) do
            if type(d) == "table" and d.recipes and d.recipes[name] then prof = p end
        end
    end
    if not prof then return false end
    local d = ns.db.crafting[prof]
    if not d then
        d = { rank = nil, seenAt = time(), recipes = {} }
        ns.db.crafting[prof] = d
    end
    d.recipes = d.recipes or {}
    -- Known, materials not read yet (the window says them when it's opened).
    d.recipes[name] = d.recipes[name] or { reagents = {}, partial = true }
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a recipe noted") end
    return true
end

-- "You have learned how to create a new item: %s." -> a Lua pattern.
local function patternFrom(fmt)
    if type(fmt) ~= "string" then return nil end
    return "^" .. fmt:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
end
R._patternFrom = patternFrom  -- (tests)

-- The recipe a "You have learned..." line names, or nil. (In a fight in a group
-- the game hides system messages: a hidden one is a string you can't read, and
-- trying is an error, 0.35.243. Nothing learned from that one.)
function R.LearnedName(msg, formats)
    msg = ns.api.Safe(msg)
    if type(msg) ~= "string" then return nil end
    for _, fmt in ipairs(formats) do
        local p = patternFrom(fmt)
        local name = p and msg:match(p)
        if name then return (name:gsub("^|c%x+|H.-|h%[?(.-)%]?|h|r$", "%1")) end
    end
    return nil
end

ns:On("CHAT_MSG_SYSTEM", function(msg)
    local name = R.LearnedName(msg, { ERR_LEARN_RECIPE_S, ERR_LEARN_SPELL_S })
    if name then R:MarkKnown(name) end
end)

ns:On("NEW_RECIPE_LEARNED", function(recipeID)
    local name
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then
        local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        name = ok and info and info.name
    end
    if not name and GetSpellInfo then name = GetSpellInfo(recipeID) end
    R:MarkKnown(name)
end)
