-- How much of a material your professions need (0.35.457).
--
-- "Why is it keeping Medium Leather for me? The Light Leather says we need to
-- keep it for a Skinning chair? ... How much do we need to keep to level our
-- professions up? Once we do that, let's clean up and get rid of things and
-- keep it clean."
--
-- Flow kept every one of a material a profession of yours could use: 356
-- Light Leather "for Skinning: Camp Chair", a recipe that takes 3. Now a
-- material has an amount where Flow can work one out, and what's over it goes
-- the way of any material you don't use (the auction house):
--   * a levelling guide's steps: the skill points still ahead of you on each
--     step that takes it, times what a craft takes, and a quarter more
--     (K.MARGIN: a yellow recipe doesn't give a point every time);
--   * a recipe you know that gives no skill any more (grey) and makes
--     something that isn't itself a material: one craft's worth;
--   * Skinning and Herbalism (K.ODD): they level by gathering, and what their
--     windows list are extras (a Camp Chair, an Incense Candle): one craft's
--     worth of a recipe you know, a stack for one you don't.
-- Where Flow can't tell (kept by kind of material only, a recipe that still
-- gives skill and isn't on the guide, a recipe that makes another material
-- such as a bar, a skill the game isn't reporting) there is no amount, and
-- all of it is kept, as before.
--
-- (26.53.103) One count for the seller and the skill plan. "Keep with what Flow is trying to do, which is
-- trying to use it for my professions." The plan wanted 32 Silk Cloth for 16 Heavy Silk Bandages (a yellow
-- recipe gives a point six times in ten); the seller kept 23 (nine points, a quarter over) and sold the rest.
-- Now both count crafts by the same chances (K.Crafts, SP.Chance), the seller never keeps less than the plan's
-- own sum (Crafting/PlanKeeps.lua), and a material is kept past its stretch of the guide while what comes next
-- isn't at hand (K.Onward), two stacks at most.

local _, ns = ...
local K = {}
ns.keepAmount = K

K.MARGIN = 1.25      -- on a guide's count: yellow recipes miss
K.ODD = { Skinning = true, Herbalism = true }
K.ODD_KEEP = 20      -- for an extra you haven't learned (its amount isn't known): a stack

-- Pure: what a guide's steps still take of an item from `rank` on.
-- nil: no step takes it.
--   faction: yours ("Horde" | "Alliance"); a step for the other side takes none
-- (0.35.654) upTo: no further than this skill (a profession you keep materials for but haven't learned:
-- K.LATER_TO). "I have 98 of the [Mageroyal], 127 Peacebloom ... and I have no clue if I'm actually going
-- to need those amounts": its whole levelling guide was kept, 1 to 300, a quarter over.
--   chance (26.53.103): (step, skill) -> how often a craft gives a point there (SP.Chance); nil: the points and
--   a quarter over (K.MARGIN), as for a step the guide has no path for
K.LATER_TO = 75
function K.GuideNeed(itemId, rank, guide, faction, upTo, chance)
    local need, exact, found = 0, 0, false
    for _, step in ipairs((guide and guide.steps) or {}) do
        local q = step.mats and step.mats[itemId]
        if q and step.faction and faction and step.faction ~= faction then
            found = true   -- (the guide knows it, for the other side: none needed)
        elseif q then
            found = true
            local ranges = step.use
            if type(ranges) ~= "table" then
                ranges = { { step.learn or 0, step.green or step.grey or 0 } }
            elseif type(ranges[1]) ~= "table" then
                ranges = { ranges }
            end
            for _, u in ipairs(ranges) do
                local top = u[2] or 0
                if upTo then top = math.min(top, upTo) end
                local from = math.max(rank or 0, u[1] or 0)
                if chance and step.use then exact = exact + K.Crafts(step, from, top, chance) * q
                else need = need + math.max(0, top - from) * q end
            end
        end
    end
    if not found then return nil end
    return math.ceil(need * K.MARGIN) + exact
end

-- Pure: how many crafts of a guide's step take you from one skill to another, counted as the skill plan does.
-- (Where it gives nothing the plan makes something else: a point counts as one craft.)
function K.Crafts(step, from, to, chance)
    local n, r = 0, from
    while r < to and n < 2000 do
        local c = chance(step, r) or 0
        n = n + 1
        r = r + (c > 0 and c or 1)
    end
    return n
end

-- Pure: a guide's step's stretches of skill (nil: it has no path of its own), and where the last one ends.
local function stretches(step)
    local use = step and step.use
    return use and (type(use[1]) == "table" and use or { use }) or nil
end
function K.EndOf(step)
    local to
    for _, u in ipairs(stretches(step) or {}) do to = math.max(to or 0, u[2] or 0) end
    return to
end
function K.OnPath(step, rank)
    for _, u in ipairs(stretches(step) or {}) do
        if rank >= (u[1] or 0) and rank < (u[2] or 0) then return true end
    end
    return false
end

-- Pure: how many more of a material to keep for after its last stretch of the guide, while you hold too little of
-- what comes next: that recipe still gives a point now and then, and a vendor's few silver don't.
--   o: { chance (as K.GuideNeed), top (as far as you can climb now), side, most (the limit), have(id) -> bags and
--        bank, sold(id) -> a vendor sells it, known = { [recipe] } or nil (never read) }
-- -> how many, the item that's short (nil: none), the recipe
K.ONWARD_STACKS = 2
function K.Onward(itemId, rank, guide, o)
    if o.sold(itemId) then return 0 end
    local steps = guide and guide.steps or {}
    local function mine(s) return not (s.faction and o.side and s.faction ~= o.side) end
    local last, stop
    for _, s in ipairs(steps) do
        local e = s.mats and s.mats[itemId] and mine(s) and K.EndOf(s)
        if e and (not stop or e > stop) then last, stop = s, e end
    end
    if not last or stop >= o.top then return 0 end
    if rank >= stop and o.known and not o.known[last.recipe] then return 0 end   -- (past it, and never learned)
    local left = {}
    local function has(id)
        if left[id] == nil then left[id] = o.have(id) or 0 end
        return left[id]
    end
    -- The points what comes next can't give from what you hold ...
    local q, from, short = last.mats[itemId], math.max(rank, stop), nil
    local r, open, guard = from, 0, 0
    while r < o.top - 1e-6 and guard < 2000 do
        guard = guard + 1
        local use, gives = nil, 0
        for _, s in ipairs(steps) do
            if s.mats and mine(s) and K.OnPath(s, r) then
                local ok = true
                for id, need in pairs(s.mats) do
                    if not o.sold(id) and has(id) < need then
                        ok = false
                        if not short or id < short then short = id end
                    end
                end
                local c = ok and o.chance(s, r) or 0
                if c > gives then use, gives = s, c end
            end
        end
        if use then
            for id, need in pairs(use.mats) do if not o.sold(id) then left[id] = has(id) - need end end
            r = r + gives
        else
            open, r = open + 1, r + 1
        end
    end
    -- ... made with this one, while it still gives some.
    local n, to = 0, from + open
    r = from
    while r < to and (n + 1) * q <= o.most do
        local c = o.chance(last, r) or 0
        if c <= 0 then break end
        n = n + 1
        r = r + c
    end
    if n == 0 then return 0 end
    return n * q, short, last.recipe
end

-- Pure: how many of a guide's recipe the skill plan makes from what you hold while the guide is elsewhere
-- (HeldMats.lua H.HeldFirst): what its colour has left in it. A green one past its stretch only as far as its
-- material is kept (onward: how many of it, K.Onward; q: how many a craft takes).
function K.OffPath(step, rank, diff, q, onward)
    if K.OnPath(step, rank) then return 0 end
    local n = K.CRAFTS_LEFT[diff or ""] or 0
    local stop = K.EndOf(step)
    if diff == "easy" and stop and rank >= stop then return math.min(n, math.floor((onward or 0) / q)) end
    return n
end

-- Pure: what the recipes you know (off the guide) take of it.
--   recipes: { [name] = { diff, item, reagents = { [itemID] = n }, partial } }
--   onGuide: { [recipe name] = true }; isMaterial(itemID) -> it's used in other recipes
-- -> amount (nil: can't tell), and whether any recipe takes it
-- (0.35.656) A recipe that still gives skill was "can't tell", and so all of it was kept: 127 Peacebloom
-- and 98 Mageroyal "for Cooking: Peace Tea / Royal Tea". Now it's the crafts its colour still has in it,
-- roughly (K.CRAFTS_LEFT: an orange recipe has the most points left before it goes grey). The window
-- says the colour, not where grey starts, so this is an estimate (the third answer says it was one).
K.CRAFTS_LEFT = { optimal = 20, medium = 15, easy = 8 }
function K.RecipeNeed(itemId, recipes, onGuide, isMaterial, odd)
    local need, used, guessed = 0, false, false
    for name, r in pairs(recipes or {}) do
        local q = type(r) == "table" and type(r.reagents) == "table" and r.reagents[itemId] or nil
        if q and not (onGuide and onGuide[name]) then
            used = true
            local crafts = 1
            if not odd then
                -- It makes a material (a bar: what that's for decides), or Flow didn't read all of it: can't tell.
                if r.partial or not r.item or (isMaterial and isMaterial(r.item)) then return nil, true end
                if r.diff ~= "trivial" then crafts, guessed = K.CRAFTS_LEFT[r.diff] or K.CRAFTS_LEFT.medium, true end
            end
            need = need + q * crafts
        end
    end
    return need, used, guessed
end

-- Pure: how many of an item one profession needs. nil: can't tell (keep all).
--   rank, unsure: your skill (unsure: the game isn't reporting it)
--   odd: the profession levels by gathering (K.ODD)
--   more (0.35.952, HeldMats.lua): how many are kept for recipes you haven't learned yet (nil: nobody
--   judged them). With one, a material only such recipes take has that amount instead of "all".
--   counted (26.53.103, PlanKeeps.lua PK.Of): { chance, plan = what the skill plan's crafts take, beside = for the
--   guide's recipes off its path or after it }
function K.Need(itemId, rank, unsure, guide, recipes, isMaterial, odd, faction, upTo, more, counted)
    local onGuide = {}
    for _, step in ipairs((guide and guide.steps) or {}) do
        if step.recipe then onGuide[step.recipe] = true end
    end
    local g = K.GuideNeed(itemId, rank, guide, faction, upTo, counted and counted.chance)
    if g and counted then g = math.max(g, counted.plan or 0) + (counted.beside or 0) end
    local r, used = K.RecipeNeed(itemId, recipes, onGuide, isMaterial, odd)
    if odd then
        return (g or 0) + (used and r or K.ODD_KEEP)
    end
    if g == nil and not used then return more end   -- (nil: kept by kind of material only)
    if g ~= nil and unsure then return nil end
    if used and r == nil then return nil end
    return (g or 0) + (r or 0) + (more or 0)
end

-- Pure: is this a use by the profession it's filed under? Flow's reagent list
-- (Reagents.lua) has filed recipes under the wrong profession (a bandage under
-- Cooking, some under no name at all): "Linen Cloth: for Cooking: Heavy Linen
-- Bandage".
--   recorded: { [profession] = its recipes as read from its window }
--   guideOf(recipe) -> the profession whose levelling guide has that recipe
--   (0.35.475): Heavy Silk Bandage is First Aid's, whatever a record says,
--   also before you've learned it.
function K.RealUse(prof, recipe, itemId, recorded, guideOf)
    if type(prof) ~= "string" or prof == "" then return false end
    if type(recipe) ~= "string" then return true end
    local owner = guideOf and guideOf(recipe) or nil
    if owner then return owner == prof end
    local mine = recorded and recorded[prof]
    if type(mine) == "table" and mine[recipe] then return true end
    for other, recipes in pairs(recorded or {}) do
        local r = other ~= prof and type(recipes) == "table" and recipes[recipe] or nil
        if type(r) == "table" and type(r.reagents) == "table" and r.reagents[itemId] then return false end
    end
    return true
end

-- Pure: of the kept amount, how many stay in your bags (the bank holds the rest).
function K.KeptInBags(keep, bank) return math.max(0, (keep or 0) - (bank or 0)) end
-- Pure: how many in your bank are over the amount.
function K.BankOver(keep, bank) return math.max(0, (bank or 0) - (keep or 0)) end

-- Pure: which of an item's bag slots are over the amount. counts: each slot's
-- count, in bag order; keep: how many stay in your bags. Whole slots only: the
-- slot that crosses the amount stays. -> { [index] = true }
-- (26.51.44) And how many of each slot are spare, the slot that crosses the amount too: -> { [index] = n }.
-- "All 8 Bloodbelly Fish are kept where the quest needs 2": the 8 were one stack, so no whole slot was over.
function K.SpareInSlots(counts, keep)
    local out, kept = {}, 0
    keep = keep or 0
    for i, c in ipairs(counts or {}) do
        c = c or 1
        local stays = math.max(0, math.min(c, keep - kept))
        kept = kept + stays
        if c - stays > 0 then out[i] = c - stays end
    end
    return out
end
function K.SurplusSlots(counts, keep)
    local out, kept = {}, 0
    for i, c in ipairs(counts or {}) do
        if kept >= (keep or 0) then out[i] = true else kept = kept + (c or 1) end
    end
    return out
end

-- Pure: the bank slots to take out. slots: { { bag, slot, itemID, count } };
-- want: { [itemID] = true (all of it) | how many }. Whole slots, never more
-- than the number asked for.
-- And, second (0.35.473), what whole slots couldn't give: part of a stack.
-- "It shows that I have 4 items ... that will come out of the bank ... and
-- when I click to move items, nothing happens." Each of the four was one stack
-- a little bigger than what was to come out (11 Briarthorn, 10 to take): no
-- whole slot fitted, so nothing moved. Now the rest is split off a stack:
--   splits = { { bag, slot, itemID, n } }: take n from that slot
function K.TakeSlots(slots, want)
    local out, taken, used = {}, {}, {}
    for i, s in ipairs(slots or {}) do
        local w = want and want[s[3]]
        if w == true then
            out[#out + 1] = s
            used[i] = true
        elseif type(w) == "number" then
            local c = s[4] or 1
            if (taken[s[3]] or 0) + c <= w then
                taken[s[3]] = (taken[s[3]] or 0) + c
                out[#out + 1] = s
                used[i] = true
            end
        end
    end
    local splits, split = {}, {}
    for i, s in ipairs(slots or {}) do
        local w = want and want[s[3]]
        if type(w) == "number" and not used[i] and not split[s[3]] then
            local rest = w - (taken[s[3]] or 0)
            if rest > 0 and (s[4] or 1) > rest then
                splits[#splits + 1] = { s[1], s[2], s[3], rest }
                split[s[3]] = true
            end
        end
    end
    return out, splits
end

-------------------------------------------------------------------------------
-- Flow Improvements: what you can craft for skill now, with what you've saved
-------------------------------------------------------------------------------
-- "It is telling me that I need to get my crafting up ... you hit this
-- benchmark, you have these items, so now we can go do cooking from level X to
-- level Y because you now have these items from these things that you've been
-- saving. And then we clear what's in the bank."
-- Pure: the line. top: SP.MakeNowSkillUps' first row ({ recipe, count,
-- points }); rank: your skill (nil: not known); bank: some of it is in your bank.
function K.CraftNowText(prof, rank, top, bank)
    local points = math.floor((top.points or 0) + 1e-9)
    local to = rank and rank > 0 and string.format(" (%d to about %d)", rank, rank + points) or ""
    return string.format("%s: you have the materials for about %d point(s) now%s: make %d x %s%s. What's left after that, Flow sells.",
        prof, points, to, top.count or 0, tostring(top.recipe), bank and ", some of it from your bank" or "")
end
K.CRAFT_MIN = 3   -- points, at least, for the line to show

ns:Register("advisor", "craftNow", {
    check = function()
        local out = {}
        local SP, A = ns.skillPlan, ns.api
        if not (SP and SP.MakeNowSkillUps and ns.recipes and A and A.Professions) then return out end
        for _, p in ipairs(A.Professions() or {}) do
            local known = ns.recipes:Known(p.name)
            if known then
                local list = SP.MakeNowSkillUps(known, function(id) return (A.Count(id) or 0) + (SP.BankCount(id) or 0) end,
                    ns.betterRecipe.Skipper(p.name))
                if not p.unsure then list = ns.craftCap.ForSkill(list, p.rank, p.max) end   -- (26.53.185: none past your training cap)
                local top = list[1]
                if top and (top.points or 0) >= K.CRAFT_MIN then
                    local bank = false
                    for id, q in pairs(top.reagents or {}) do
                        if (A.Count(id) or 0) < q * top.count then bank = true end
                    end
                    out[#out + 1] = { importance = 40, improves = { "Professions" }, goalKey = "skill:" .. p.name,
                                      text = K.CraftNowText(p.name, (not p.unsure) and p.rank or nil, top, bank) }
                end
            end
        end
        return out
    end,
})
