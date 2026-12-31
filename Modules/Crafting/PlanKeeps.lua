-------------------------------------------------------------------------------
-- Flow - Crafting/PlanKeeps.lua
-- What the skill plan counts on is kept: one count for the plan, the seller, the bank and Flow Auctions (26.53.103).
--
-- "Keep with what Flow is trying to do, which is trying to use it for my professions." The crafting plan said "16 x
-- Heavy Silk Bandage: 32 Silk Cloth (have 31)", and Flow Seller sold 19 of the player's: "more than your professions
-- need (23 kept)". Each had a sum of its own. Now the seller's amount (KeepAmount.lua K.Need) is never under
--   * what the plan's own walk up the guide takes, to your training cap (PK.Plan: the plan's simulate);
--   * what it makes from what you hold off that path (PK.Most, asked by the plan too);
--   * and a little more of a material after its stretch, while you hold too little of the next one (K.Onward): cloth
--     sold for a vendor's price is a point you can't make later.
-- The aim for the craft (CraftAim.lua) says how far that last one looks: "Keep pace" to your level's skill, the others
-- to your training cap. "Not now" keeps nothing, as before (Disposition.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local PK = {}
ns.planKeeps = PK

local function sold(id)
    local s = ns:Get("itemSource", id)
    return (s and s.vendor) and true or false
end
local function side() return UnitFactionGroup and UnitFactionGroup("player") or nil end

-- A craft's guide, your skill and cap, and your recipes; nil where there's no counting (no guide, a skill the game
-- doesn't report, a profession you haven't got: KeepAmount.lua has its own answer for those).
local function facts(prof)
    local g = prof and ns:Get("profGuide", prof)
    if not (g and g.kind == "craft" and g.steps) then return nil end
    local rank, cap, unsure = ns.api.Skill(prof)
    if type(rank) ~= "number" or unsure then return nil end
    local known, seen = ns.recipes:Known(prof)
    return g, rank, (type(cap) == "number" and cap > 0) and cap or 300, known, seen
end
local function chanceOf(prof) return function(step, r) return ns.skillPlan.Chance(prof, step, r) end end

-- What the plan's crafts take from here to your training cap: { [itemID] = n }. Worked out once for a skill.
-- (With empty bags: what you hold only settles which of two equal recipes it takes, and the guide's count has both.)
local walked = {}
function PK.Plan(prof)
    local g, rank, cap, _, seen = facts(prof)
    if not g then return {} end
    local key = rank .. ":" .. cap .. ":" .. tostring(seen)
    local w = walked[prof]
    if w and w.key == key and w.steps == g.steps then return w.mats end
    local mats = {}
    local crafts, order = ns.skillPlan._simulate(prof, g.steps, rank, cap, {})
    for _, s in ipairs(order) do
        for id, q in pairs(s.mats or {}) do mats[id] = (mats[id] or 0) + math.ceil(crafts[s]) * q end
    end
    walked[prof] = { key = key, steps = g.steps, mats = mats }
    return mats
end

-- How far a craft's aim looks past a material's own stretch.
function PK.Top(prof, cap)
    if ns.craftAim.Get(prof) ~= "pace" then return cap end
    return math.min(cap, ns.skillPlan.Pace(prof, ns.api.Safe(UnitLevel("player")) or 1))
end
local function onward(prof, id, g, rank, cap, known)
    local stack = ns.api.ItemInfo and tonumber((select(8, ns.api.ItemInfo(id)))) or 20
    return ns.keepAmount.Onward(id, rank, g, { chance = chanceOf(prof), top = PK.Top(prof, cap), side = side(), known = known,
        most = math.min(20, stack) * ns.keepAmount.ONWARD_STACKS, have = ns.heldMats._held, sold = sold })
end

-- How many of a recipe you know the plan makes from what you hold, off the guide's path.
function PK.Most(prof, name, r, rank)
    local g, _, cap, known = facts(prof)
    local step
    for _, s in ipairs(g and g.steps or {}) do if s.recipe == name then step = s end end
    if not step then return ns.keepAmount.CRAFTS_LEFT[r.diff or ""] or 0 end
    local most
    for id, q in pairs(r.reagents or {}) do
        if not sold(id) then
            local n = ns.keepAmount.OffPath(step, rank, r.diff, q, (onward(prof, id, g, rank, cap, known)))
            most = most and math.min(most, n) or n
        end
    end
    return most or 0
end

-- Pure: the words for the part kept past a material's stretch. n: how many; have: what you hold of the next one.
function PK.Words(n, have, nextName)
    return string.format("%d more while you have only %d %s for what comes after", n, have, nextName)
end

-- What the plan counts on of one material, for one profession; nil: no counting there.
-- -> { chance, plan (the plan's own sum), beside (for recipes off the path, or past the stretch), recipe, why }
function PK.Of(prof, id)
    local g, rank, cap, known = facts(prof)
    if not g then return nil end
    local uses
    for _, s in ipairs(g.steps) do if s.mats and s.mats[id] then uses = true break end end
    if not uses then return nil end
    local more, short, recipe = onward(prof, id, g, rank, cap, known)
    local out = { chance = chanceOf(prof), plan = PK.Plan(prof)[id] or 0, beside = more, recipe = recipe }
    local off = 0
    for _, s in ipairs(g.steps) do
        local r = known and known[s.recipe]
        local q = type(r) == "table" and type(r.reagents) == "table" and r.reagents[id]
        if q and not (s.faction and side() and s.faction ~= side()) then
            local n = ns.keepAmount.OffPath(s, rank, r.diff, q, more) * q
            if n > off then out.recipe = out.recipe or s.recipe end
            off = off + n
        end
    end
    if off > more then out.beside = off
    elseif more > 0 and short then out.why = PK.Words(more, ns.heldMats._held(short), ns.skillPlan.ItemName(short)) end
    return out
end
