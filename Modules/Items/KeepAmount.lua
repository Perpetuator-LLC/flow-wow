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
K.LATER_TO = 75
function K.GuideNeed(itemId, rank, guide, faction, upTo)
    local need, found = 0, false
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
                need = need + math.max(0, top - math.max(rank or 0, u[1] or 0)) * q
            end
        end
    end
    if not found then return nil end
    return math.ceil(need * K.MARGIN)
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
function K.Need(itemId, rank, unsure, guide, recipes, isMaterial, odd, faction, upTo, more)
    local onGuide = {}
    for _, step in ipairs((guide and guide.steps) or {}) do
        if step.recipe then onGuide[step.recipe] = true end
    end
    local g = K.GuideNeed(itemId, rank, guide, faction, upTo)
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
