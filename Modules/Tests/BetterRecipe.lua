-- Materials that wait for a better recipe (Crafting/BetterRecipe.lua) and who sells one (Crafting/Sellers.lua), 26.53.10.
local _, ns = ...

local STEPS = {
    { recipe = "Silk Bandage", learn = 150, yellow = 150, green = 180, grey = 210, mats = { [4306] = 1 } },
    { recipe = "Heavy Silk Bandage", learn = 180, yellow = 180, green = 210, grey = 240, mats = { [4306] = 2 }, recipeItem = 16112 },
    { recipe = "Roast Raptor", learn = 175, yellow = 215, green = 235, grey = 255, mats = { [12184] = 1, [2692] = 1 }, recipeItem = 12228 },
}

ns:Register("test", "crafting: a green recipe doesn't use up what a better one only wants learning for (26.53.10)", function(t)
    local BR = ns.betterRecipe
    local known = { ["Silk Bandage"] = { diff = "easy" } }
    local function sold(id) return id == 2692 end
    local s, id = BR.WaitsFor({ [4306] = 1 }, 0.2, STEPS, 202, 225, known, "Horde", sold)
    t:ok(s and s.recipe == "Heavy Silk Bandage" and id == 4306, "8 Silk Bandage for a point: the silk waits for Heavy Silk Bandage")
    t:eq(BR.WaitsFor({ [4306] = 1 }, 0.6, STEPS, 202, 225, known, "Horde", sold), nil, "a yellow recipe is worth making")
    t:eq(BR.WaitsFor({ [4306] = 1 }, 0.2, STEPS, 211, 225, known, "Horde", sold), nil, "the better one is green too by then: no better")
    t:eq(BR.WaitsFor({ [4306] = 1 }, 0.2, STEPS, 202, 225, { ["Heavy Silk Bandage"] = {} }, "Horde", sold), nil, "you know it: nothing to wait for")
    t:eq((BR.WaitsFor({ [12184] = 1, [2678] = 1 }, 0.2, STEPS, 140, 225, {}, "Horde", sold) or {}).recipe, "Roast Raptor", "raptor meat at 140 waits for Roast Raptor at 175")
    t:eq(BR.WaitsFor({ [12184] = 1 }, 0.2, STEPS, 140, 150, {}, "Horde", sold), nil, "past your training: not waited for")
    t:eq(BR.WaitsFor({ [2692] = 1 }, 0.2, STEPS, 140, 225, {}, "Horde", sold), nil, "a vendor's spice is no reason to wait")
    -- The lists of what you can make now go by it.
    local recipes = { ["Silk Bandage"] = { diff = "easy", reagents = { [4306] = 1 } }, ["Other"] = { diff = "easy", reagents = { [1] = 1 } } }
    local function bags() return 40 end
    local rows = ns.skillPlan.MakeNowSkillUps(recipes, bags, function(name) return name == "Silk Bandage" end)
    t:ok(#rows == 1 and rows[1].recipe == "Other", "one that waits isn't offered")
    t:eq(#ns.skillPlan.MakeNowSkillUps(recipes, bags), 2, "without that question: both, as before")
end)

ns:Register("test", "crafting: a kept material says which recipe is missing and who sells it (26.53.10)", function(t)
    local BR = ns.betterRecipe
    t:eq(BR.Words(STEPS[2], { prof = "First Aid", rank = 202, item = "Manual: Heavy Silk Bandage", where = "sold by Someone in Somewhere" }),
        "you haven't got Manual: Heavy Silk Bandage; sold by Someone in Somewhere", "who sells it")
    t:eq(BR.Words(STEPS[3], { prof = "Cooking", rank = 140, item = "Recipe: Roast Raptor" }),
        "you haven't got Recipe: Roast Raptor; Flow doesn't know who sells it, for Cooking 175", "not known, and it says so")
    t:eq(BR.Words(STEPS[3], { prof = "Cooking", rank = 140, bank = true }), "its recipe is in your bank: learn it at Cooking 175", "one you own")
    t:eq(BR.Words(STEPS[1], { prof = "First Aid", rank = 140 }), "not learned yet; a trainer teaches it at First Aid 150", "a trainer's")
    t:eq(BR.HeldText({ { n = 27, name = "Raptor Egg", recipe = "Curiously Tasty Omelet", why = "you haven't got its recipe" } }),
        "You hold 27 Raptor Egg for Curiously Tasty Omelet: you haven't got its recipe.", "Flow Professions' line")
    t:eq(BR.HeldText({}), nil, "nothing held: no line")
    t:eq(BR.Summary({}), nil, "and none on opening")
    t:ok(BR.Summary({ { prof = "Cooking", n = 3 } }):find("Cooking (3)", 1, true), "how many kinds, by profession")
    t:runs("your own", BR.SummaryNow)
    for _, p in ipairs(ns.api.Professions() or {}) do t:runs(p.name, BR.HeldFor, p.name) end
end)

ns:Register("test", "crafting: who sells a recipe is learned at the vendor's window, and shared (26.53.10)", function(t)
    local SL, F = ns.sellers, ns.facts
    t:eq(SL.Worth(9, nil), true, "a recipe")
    t:eq(SL.Worth(7, { vendor = true }), true, "a spice a guide buys")
    t:eq(SL.Worth(4, { drops = {} }), false, "gear isn't kept")
    local sells = {}
    local who = { name = "Test Vendor", map = 1, x = 0.5, y = 0.25, price = 2200, f = "H" }
    t:eq(SL.Note(sells, 16112, 999, who), true, "learned")
    t:eq(SL.Note(sells, 16112, 999, who), false, "once")
    t:eq(SL.Note(sells, 16112, 998, { name = "No Place" }), false, "without a place there's nothing to send you to")
    local function friendly(f, side) return f:find(side == "Horde" and "H" or "A", 1, true) ~= nil end
    t:eq(#SL.Of({ sells }, 16112, "Horde", friendly), 1, "your side's")
    t:eq(#SL.Of({ sells }, 16112, "Alliance", friendly), 0, "not the other's")
    SL.Note(sells, 16112, 999, { name = "Test Vendor", map = 1, x = 0.5, y = 0.25, price = 2200, f = "A" })
    t:eq(sells[16112][999].f, "AH", "both bought there: both sides'")
    t:eq(#SL.Of({ sells, { [16112] = { [999] = who } } }, 16112, "Horde", friendly), 1, "one vendor in two lists is one")
    local lines = F.ShareLines({ sells = sells }, {})
    t:ok(#lines == 1 and lines[1] == "V|16112|999|1|0.5000|0.2500|2200|AH|Test Vendor", "the shared line: " .. tostring(lines[1]))
    t:eq(#F.ShareLines({ sells = { [1] = { [2] = { name = "a|b", map = 1, x = 0, y = 0 } } } }, {}), 0, "a name that isn't clean isn't shared")
    local shared = {}
    SL.SharedInto(shared, { sells = sells })
    t:eq(shared.sells[16112][999].name, "Test Vendor", "and read back from what came with Flow")
    t:eq(SL.Text({ { name = "A", zone = "Z" }, { name = "B" }, { name = "C" } }), "sold by A in Z and 2 more", "the words")
    t:eq(SL.Text({}), nil, "nobody: no words")
    -- A vendor learned makes the buying step real.
    local kept = ns.db.facts.sells
    ns.db.facts.sells = { [999999] = { [999] = { name = "Test Vendor", map = 1, x = 0.5, y = 0.25 } } }
    local ok, _, _, names, all = pcall(ns.skillPlan.VendorPoints, 999999)
    ns.db.facts.sells = kept
    t:ok(ok and #names == 1 and names[1] == "Test Vendor" and #all == 1, "the step has its place and its name")
end)
