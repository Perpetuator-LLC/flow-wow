-------------------------------------------------------------------------------
-- Flow - Crafting/BetterRecipe.lua
-- Materials wait for the recipe that levels you, when only that recipe is missing (26.53.10).
--
-- "I almost want to keep the silk for that [Heavy Silk Bandage], because that's what we'll use to level it all up,
-- right?" The route said "Make 8 Silk Bandage (First Aid 202 to about 203)": a green recipe, a stack of silk for about
-- one point, with Heavy Silk Bandage's manual still to buy. And "we're just not cooking. Like, what's going on there?"
-- with 67 raptor eggs, meat and fish in the bank, all for recipes the player hasn't got, and nothing said so.
-- Now, for every crafting profession with a levelling guide:
--   * a recipe that's green for you (about one point in five) isn't a step, nor advice, while the guide has a better
--     one you haven't learned that takes the same material and that you can learn within your training;
--   * the material's reason names that recipe, why you can't make it yet and who sells it, or that Flow doesn't know;
--   * Flow Professions lists what you hold for recipes you haven't got.
-- How much is kept is KeepAmount's as before: what the guide takes.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local BR = {}
ns.betterRecipe = BR

BR.WEAK = 0.2   -- HeldMats' H.CHANCE of a green recipe: about one point in five

-- Pure: the guide's recipe you haven't got that takes this material: the first one you could learn.
--   steps: the guide's; id: the material; rank, cap: your skill and what your training goes up to (nil: not known);
--   known: { [recipe] = ... } your recipes; side: "Horde" / "Alliance"
function BR.Step(steps, id, rank, cap, known, side)
    local best
    for _, s in ipairs(steps or {}) do
        if s.recipe and s.mats and s.mats[id] and not (known and known[s.recipe])
            and not (s.faction and side and s.faction ~= side)
            and rank < (s.green or 0) and not (cap and cap > 0 and (s.learn or 0) > cap)
            and (not best or (s.learn or 0) < (best.learn or 0)) then
            best = s
        end
    end
    return best
end
-- Pure: the better recipe a craft's materials should wait for, or nil: only for a craft that barely gives skill, and
-- never for what a vendor sells (a spice is no reason to wait).
--   reagents: { [id] = n }; chance: a point a craft; sold(id) -> a vendor sells it
function BR.WaitsFor(reagents, chance, steps, rank, cap, known, side, sold)
    if (chance or 0) > BR.WEAK + 1e-9 then return nil end
    local ids = {}
    for id in pairs(reagents or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        if not (sold and sold(id)) then
            local s = BR.Step(steps, id, rank, cap, known, side)
            if s then return s, id end
        end
    end
    return nil
end
-- Pure: why you can't make it yet, in words.
--   o: { prof, rank, item (the recipe's name; nil: a trainer teaches it), bags, bank (you own it), where ("sold by ...") }
function BR.Words(s, o)
    local later = (s.learn or 0) > (o.rank or 0) and string.format("%s %d", o.prof, s.learn) or nil
    if o.bags or o.bank then
        return "its recipe is in your " .. (o.bags and "bags" or "bank") .. (later and (": learn it at " .. later) or ": learn it")
    end
    if s.quest then return "you haven't got its recipe, a quest's reward" .. (later and ("; for " .. later) or "") end
    if not s.recipeItem then return "not learned yet; a trainer teaches it" .. (later and (" at " .. later) or "") end
    return string.format("you haven't got %s; %s%s", o.item or "a vendor's", o.where or "Flow doesn't know who sells it",
        later and (", for " .. later) or "")
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function side() return UnitFactionGroup and UnitFactionGroup("player") or nil end
-- (A profession that levels by gathering has no better recipe to wait for.)
local function guideOf(prof)
    local g = prof and ns:Get("profGuide", prof)
    return g and g.kind == "craft" and g.steps or nil
end
-- What BR's pure parts need: steps, your skill, cap and recipes. nil: not a profession Flow can say this of.
local function facts(prof)
    local steps = guideOf(prof)
    if not steps then return nil end
    local rank, cap, unsure = A.Skill(prof)
    local known = ns.recipes and ns.recipes:Known(prof)
    if type(rank) ~= "number" or unsure or type(known) ~= "table" then return nil end
    return steps, rank, cap, known
end
local function sold(id)
    local s = ns:Get("itemSource", id)
    return (s and s.vendor) and true or false
end
function BR.WordsFor(prof, s, rank)
    local SP = ns.skillPlan
    local r = s.recipeItem
    return BR.Words(s, { prof = prof, rank = rank, item = r and SP.ItemName(r) or nil,
        bags = r and (A.Count(r) or 0) > 0 or nil, bank = r and (SP.BankCount(r) or 0) > 0 or nil,
        where = r and not s.quest and ns.sellers.Where(r) or nil })
end
-- The recipe a material of yours waits for in a profession, and why you can't make it. nil: none, or a recipe you know
-- still makes good points of it (then that's what it's for).
function BR.For(prof, id)
    local steps, rank, cap, known = facts(prof)
    if not steps then return nil end
    local s = BR.Step(steps, id, rank, cap, known, side())
    if not s then return nil end
    local CHANCE = ns.heldMats.CHANCE
    for _, r in pairs(known) do
        if type(r) == "table" and type(r.reagents) == "table" and r.reagents[id] and (CHANCE[r.diff] or 0) > BR.WEAK then return nil end
    end
    return s.recipe, BR.WordsFor(prof, s, rank), s
end
-- For the lists of what you can make now: skip(name, recipe) -> true for one whose materials wait.
function BR.Skipper(prof)
    local steps, rank, cap, known = facts(prof)
    if not steps then return nil end
    local CHANCE, mine = ns.heldMats.CHANCE, side()
    local now = {}   -- (the guide's own recipe for your skill is how you get to the better one)
    for _, s in ipairs(ns.skillPlan._onPath(steps, rank)) do now[s.recipe] = true end
    return function(name, r)
        return not now[name] and BR.WaitsFor(r.reagents, CHANCE[r.diff], steps, rank, cap, known, mine, sold) ~= nil
    end
end
-- The same for the skill plan, which has them at hand.
function BR.Waits(r, chance, steps, rank, cap, known)
    return BR.WaitsFor(r.reagents, chance, steps, rank, cap, known, side(), sold)
end

-- Pure: "You hold 27 Raptor Egg for Curiously Tasty Omelet: you haven't got its recipe: ...". rows: { { n, name, recipe, why } }
function BR.HeldText(rows)
    local parts = {}
    for _, r in ipairs(rows or {}) do parts[#parts + 1] = string.format("You hold %d %s for %s: %s.", r.n, r.name, r.recipe, r.why) end
    return #parts > 0 and table.concat(parts, " ") or nil
end
-- What you hold (bags and bank) for recipes of a profession you haven't got: Flow Professions says it.
function BR.HeldFor(prof)
    local steps = guideOf(prof)
    local SP = ns.skillPlan
    local rows, seen = {}, {}
    for _, s in ipairs(steps or {}) do
        for id in pairs(s.mats or {}) do
            if not seen[id] and not sold(id) then
                seen[id] = true
                local n = (A.Count(id) or 0) + (SP.BankCount(id) or 0)
                if n > 0 then
                    local recipe, why = BR.For(prof, id)
                    if recipe then rows[#rows + 1] = { n = n, id = id, name = SP.ItemName(id), recipe = recipe, why = why } end
                end
            end
        end
    end
    table.sort(rows, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
    return rows
end
-- Pure: one line for all of them. list: { { prof, n (kinds) } }
function BR.Summary(list)
    local parts = {}
    for _, p in ipairs(list or {}) do parts[#parts + 1] = string.format("%s (%d)", p.prof, p.n) end
    return #parts > 0 and "You hold materials for recipes you haven't got: " .. table.concat(parts, ", ")
        .. ". Point at its button for which, and who sells them." or nil
end
function BR.SummaryNow()
    local PC, list = ns.profChoice, {}
    for _, p in ipairs(A.Professions() or {}) do
        local rows = PC.Of(p.name) ~= PC.NOTNOW and BR.HeldFor(p.name) or {}
        if #rows > 0 then list[#list + 1] = { prof = p.name, n = #rows } end
    end
    return BR.Summary(list)
end
