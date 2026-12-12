-- Where to learn a recipe you don't know yet (ported from Z-Flow's ProfRecipes).
--
-- Flow's crafting plan says "Learn first: 5 x Copper Bar (from skill 1)" and
-- stops there. A profession trainer's window already lists what it teaches,
-- what each lesson costs and whether it is yours to learn now. This keeps
-- that list the first time you open the trainer, and the plan then says
-- where the recipe comes from:
--   "Learn first: 5 x Copper Bar (from skill 1): Brock Stoneknuckle teaches it, 10c"
--
-- Only what this client showed is kept. No recipe or trainer table is shipped
-- and nothing is guessed: no trainer seen, no hint.
--   ns.db.recipeSources[<profession>] = { npc, rows = { { name, skill, cost, state } } }
--   state: "available" (learn it now), "unavailable" (not yet), "known"
--
-- Recipes in your bags or bank, tier books and the route to the trainer are
-- already the skill plan's (SkillPlan.lua); this only adds the trainer line.
-- Written from the API's documented shapes and not run in the game: the
-- trainer's skill-line and skill-requirement reads are guarded, and a read
-- that fails keeps nothing.

local _, ns = ...
local RS = {}
ns.recipeSources = RS

-- (0.35.898, review of pull request 59) Per character: a lesson's state ("known", "learn it now")
-- is this character's, so another character's list would say the wrong thing.
ns:OnLoad(function(saved) saved.recipeSources = saved.recipeSources or {} end)
ns:PerCharacter("recipeSources")

local STATE = { available = "available", unavailable = "unavailable", used = "known" }

local function whole(n)
    return type(n) == "number" and n >= 0 and n < 1e9 and n % 1 == 0
end

-- Pure: a trainer's services as lists per profession.
--   services: { { name, category, profession, skill, cost } }
-- -> { [profession] = { rows = { { name, skill, cost, state } } } }
-- Headers and anything with no name or no known profession are left out.
function RS.Lists(services)
    local out = {}
    for _, s in ipairs(type(services) == "table" and services or {}) do
        local state = type(s) == "table" and STATE[s.category]
        if state and type(s.name) == "string" and s.name ~= ""
            and type(s.profession) == "string" and s.profession ~= "" then
            local l = out[s.profession]
            if not l then l = { rows = {} }; out[s.profession] = l end
            l.rows[#l.rows + 1] = {
                name = s.name, state = state,
                skill = whole(s.skill) and s.skill or nil,
                cost = whole(s.cost) and s.cost or nil,
            }
        end
    end
    return out
end

-- Pure: what the saved lists say about one recipe.
--   lists: ns.db.recipeSources; money(copper) -> text (optional)
-- -> a short phrase ("Brock teaches it, 10c; your Mining must be 50"), or nil
-- when the recipe is already yours or no trainer seen teaches it.
function RS.Hint(prof, recipe, lists, money)
    local l = type(lists) == "table" and lists[prof]
    if type(l) ~= "table" or type(l.rows) ~= "table" or type(recipe) ~= "string" then return nil end
    local best
    for _, r in ipairs(l.rows) do
        if type(r) == "table" and r.name == recipe then
            if r.state == "known" then return nil end
            if not best or (best.state ~= "available" and r.state == "available") then best = r end
        end
    end
    if not best then return nil end
    local who = type(l.npc) == "string" and l.npc ~= "" and l.npc or ("your " .. prof .. " trainer")
    local text = who .. " teaches it"
    if best.cost and best.cost > 0 and money then text = text .. ", " .. tostring(money(best.cost)) end
    if best.state == "unavailable" and best.skill and best.skill > 0 then
        text = text .. string.format("; your %s must be %d", prof, best.skill)
    end
    return text
end

-- What the plan calls: the hint from what this character has seen.
function RS.LearnHint(prof, recipe)
    local lists = ns.db and ns.db.recipeSources
    if not lists then return nil end
    return RS.Hint(prof, recipe, lists, ns.Money)
end

-- Keep what an open profession trainer teaches. Replaces that profession's
-- saved list: the trainer's own window is the latest word.
local function record()
    if not (GetNumTrainerServices and GetTrainerServiceInfo and IsTradeskillTrainer and IsTradeskillTrainer()) then return end
    local services = {}
    for i = 1, GetNumTrainerServices() do
        local name, a, b = GetTrainerServiceInfo(i)
        -- Classic returns (name, rank text, category); Forever (name, category, icon).
        local category = STATE[a] and a or b
        if name and STATE[category] then
            local okL, line = pcall(function() return GetTrainerServiceSkillLine and GetTrainerServiceSkillLine(i) end)
            local okS, skill = pcall(function() return GetTrainerServiceSkillReq and GetTrainerServiceSkillReq(i) end)
            local okC, cost = pcall(function() return GetTrainerServiceCost and GetTrainerServiceCost(i) end)
            services[#services + 1] = { name = name, category = category,
                profession = okL and line or nil, skill = okS and skill or nil, cost = okC and cost or nil }
        end
    end
    local lists = RS.Lists(services)
    if next(lists) == nil then return end
    local npc = ns.api and ns.api.Safe and ns.api.Safe(UnitName("npc")) or nil
    ns.db.recipeSources = ns.db.recipeSources or {}
    for prof, l in pairs(lists) do
        ns.db.recipeSources[prof] = { npc = type(npc) == "string" and npc or nil, rows = l.rows }
    end
end

ns:On("TRAINER_SHOW", function()
    C_Timer.After(0.3, function() pcall(record) end)
end)
ns:On("TRAINER_UPDATE", function() pcall(record) end)
