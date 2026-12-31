-- Self-tests for what fills a quest's crate when your crafting plan counts on it too, and for asking for the cheapest one
-- (26.53.122, Items/CrateShare.lua). Everything stood in for is Flow's own.
--
-- The save of 31 December: 25 Mageweave Cloth (18 in the bags, 7 in the bank), all of it for First Aid's 25 bandages, and
-- "Get 40 Mageweave Cloth for Waylaid Crate: Expert Textiles - you have 25 of 40".

local _, ns = ...

local with = ns.tests.With

local TEXTILES, EARTHLY, SEALED = 987654941, 987654942, 987654943
local MAGE, HEAVY, LIFE = 987654951, 987654952, 987654953
local PRICE = { ["Mageweave Cloth"] = 444, ["Heavy Leather"] = 900, Liferoot = 112 }

-- Both empty crates with the save's prices, weighed as Flow does with one more wanted.
local function weighed(want)
    local CV = ns.crateValue
    local list = { { id = TEXTILES, name = "Waylaid Crate: Expert Textiles", kind = "fill", count = 1, family = "Waylaid Crate", sale = 940,
            bundles = { { n = 40, name = "Mageweave Cloth" }, { n = 20, name = "Heavy Leather" } } },
        { id = EARTHLY, name = "Waylaid Crate: Earthly Expert Herbs", kind = "fill", count = 1, family = "Waylaid Crate", sale = 4240,
            bundles = { { n = 10, name = "Fadeleaf" }, { n = 20, name = "Liferoot" } } } }
    for _, e in ipairs(list) do e.fill = CV.FillCost(e.bundles, function(name) return PRICE[name] end) end
    local plan = CV.Plan(list, { need = { ["waylaid crate"] = { n = want, title = "You're Hired!" } }, want = 0 })
    for _, e in ipairs(list) do e.value = plan[e.id] end
    return list
end
local function stock(bags, bank)
    return function(name)
        local id = name == "Mageweave Cloth" and MAGE or name == "Heavy Leather" and HEAVY or name == "Liferoot" and LIFE or nil
        return bags[name] or 0, bank and bank[name] or 0, id
    end
end
local function firstAid(id) if id == MAGE then return 25, "First Aid" end return 0, nil end
local function objective(left)
    return { key = "100361:1", title = "You're Hired!", text = "You're Hired!: 1 -> 3 Waylaid Crates delivered", left = left, npcs = { "Dokimi" }, details = {} }
end
local function byKey(list)
    local out = {}
    for _, g in ipairs(list) do out[g.key] = g end
    return out
end

ns:Register("test", "crate share: what the crafting plan counts on isn't free for a crate, and the step says so", function(t)
    local CS, SH = ns.crateSteps, ns.crateShare
    local list = weighed(2)
    local function plan(bags, bank)
        local p
        with(CS, "Stock", stock(bags, bank), function()
        with(SH, "Held", firstAid, function() p = CS.Plan(objective(1), { list[1] }, 0, SH.Stock) end) end)
        return byKey(p.steps)
    end
    -- The save: all 25 are First Aid's.
    local s = plan({ ["Mageweave Cloth"] = 18 }, { ["Mageweave Cloth"] = 7 })
    local mats = s["crate:mats:" .. TEXTILES]
    t:ok(mats and mats.blockedBy:find("you have 0 of 40 Mageweave Cloth to spare, 25 more are for First Aid", 1, true) ~= nil, "none to spare, and what they're for: " .. tostring(mats and mats.blockedBy))
    t:ok(mats and mats.blockedBy:sub(-#CS.GET) == CS.GET, "still in the words route-check sorts as expected")
    t:eq(mats and mats.keeps and mats.keeps.count, 65, "kept for both: the crate's 40 and the plan's 25")
    t:ok(s["crate:bank:" .. TEXTILES] == nil, "none taken out of the bank for it")
    -- 40 in the bags would have filled it with the plan's cloth.
    s = plan({ ["Mageweave Cloth"] = 40 })
    t:ok(s["crate:mats:" .. TEXTILES] and s["crate:mats:" .. TEXTILES].blockedBy:find("15 of 40", 1, true) ~= nil, "40 in the bags: 15 free")
    s = plan({ ["Mageweave Cloth"] = 65 })
    t:ok(s["crate:fill:" .. TEXTILES] and not s["crate:mats:" .. TEXTILES], "65: enough for both, fill it")
    s = plan({ ["Mageweave Cloth"] = 25, ["Heavy Leather"] = 20 })
    t:eq(s["crate:fill:" .. TEXTILES] and s["crate:fill:" .. TEXTILES].text, "Fill Waylaid Crate: Expert Textiles: 20 Heavy Leather", "the leather nobody wants goes first")
    t:ok(not s["crate:mats:" .. TEXTILES], "and there's nothing to get")
end)

ns:Register("test", "crate share: the Flow key leaves the plan's materials alone", function(t)
    local CR, CS, SH = ns.crates, ns.crateSteps, ns.crateShare
    local function pick(n)
        local e = weighed(2)[1]
        with(CS, "Stock", stock({ ["Mageweave Cloth"] = n }), function() with(SH, "Held", firstAid, function() CR.PickFor(e) end) end)
        return e.pick, e.forQuest
    end
    t:eq(pick(40), nil, "40 with 25 for First Aid: not filled")
    local p, quest = pick(65)
    t:ok(p and p.name == "Mageweave Cloth" and quest == true, "65: filled, for the quest")
end)

ns:Register("test", "crate share: how many are held back, and by what", function(t)
    local SH = ns.crateShare
    local n, what = SH.Sum({ { prof = "First Aid", n = 25 } }, { n = 16, why = "bought for your crafting plan (First Aid)" })
    t:ok(n == 25 and what == "First Aid", "bought for the plan: part of its 25, not on top")
    n, what = SH.Sum({ { prof = "First Aid", n = 25 }, { prof = "Tailoring", n = 10 } })
    t:ok(n == 35 and what == "First Aid and Tailoring", "two crafts: both counted, both named")
    n, what = SH.Sum({}, { n = 20, why = "for a quest" })
    t:ok(n == 20 and what == "another step of your route", "what another step had you buy")
    n, what = SH.Sum({}, nil)
    t:ok(n == 0 and what == nil, "nothing else wants it: all free")
    local fb, fk = SH.Free(18, 7, 25)
    t:ok(fb == 0 and fk == 0, "25 held back of 18 and 7: none")
    fb, fk = SH.Free(18, 30, 25)
    t:ok(fb == 18 and fk == 5, "held in the bank first")
    t:eq(SH.Words(26, 25, "First Aid"), "1 more is for First Aid", "one")
    local kept = SH.Kept({ { key = "craftbuy:1", keeps = { id = MAGE, count = 16, reason = "x" } }, { key = "crate:fill:1", crate = 1, keeps = { id = MAGE, count = 40 } } })
    t:eq(kept[MAGE] and kept[MAGE].n, 16, "a crate's own keep isn't held back from it")
    -- The live count: First Aid's own plan, but not when the player wants nothing of it now.
    local aim, plan = "cap", { [MAGE] = 25 }
    with(ns.planKeeps, "Plan", function(prof) return prof == "First Aid" and plan or {} end, function()
    with(ns.professions, "ForGold", function() return false end, function()
    with(ns.craftAim, "Get", function() return aim end, function()
    with(SH, "steps", {}, function()
        n, what = SH.Held(MAGE)
        t:ok(n == 25 and what == "First Aid", "the plan's 25: " .. tostring(n))
        aim = ns.craftAim.NOT.key
        t:eq((SH.Held(MAGE)), 0, "\"Not now\": all of it is free")
    end) end) end) end)
end)

ns:Register("test", "crate share: one sealed, two to deliver: only the cheapest empty crate is asked for", function(t)
    local CS, CR, FC, SH = ns.crateSteps, ns.crates, ns.filledCrates, ns.crateShare
    local saved = { ns.db.crates, ns.db.crateValue, CR.wanted, CS.last, CS.watch, CS.toConfirm, CS.stamp, SH.steps }
    local function pass(sealed)
        ns.db.crates, ns.db.crateValue, CS.toConfirm = { handIn = {}, families = {} }, { need = {} }, nil
        local list = { objective(2), { key = "100361:done", title = "You're Hired!", text = "Dokimi: turn in", deps = { "100361:1" } } }
        with(CR, "Cached", function() return weighed(2 - sealed) end, function()
        with(CS, "Stock", stock({ ["Mageweave Cloth"] = 18 }, { ["Mageweave Cloth"] = 7 }), function()
        with(SH, "Held", firstAid, function()
        with(FC, "Wants", function() return {} end, function()
        with(FC, "InBags", function()
            return sealed > 0 and { { id = SEALED, name = "Sealed Expert Crate", count = sealed, counted = true, how = "looks", why = "" } } or {}
        end, function() CS.Apply(list) end) end) end) end) end)
        return byKey(list), #list
    end
    local one, two, n2
    local ok, err = pcall(function() one = pass(1); two, n2 = pass(2) end)
    ns.db.crates, ns.db.crateValue, CR.wanted, CS.last, CS.watch, CS.toConfirm, CS.stamp, SH.steps = unpack(saved, 1, 8)
    t:ok(ok, tostring(err))
    if not ok then return end
    -- 20 Liferoot at 1.12s and 42s given up is less than 40 Mageweave Cloth at 4.44s and 9s given up.
    t:ok(one["crate:fill:" .. EARTHLY] and one["crate:mats:" .. EARTHLY], "one sealed: the herbs are asked for")
    t:eq(one["crate:mats:" .. EARTHLY] and one["crate:mats:" .. EARTHLY].text, "Get 20 Liferoot for Waylaid Crate: Earthly Expert Herbs", "with the material that has a price, not the first of the list")
    t:ok(not one["crate:fill:" .. TEXTILES] and not one["crate:mats:" .. TEXTILES], "and nothing for the other")
    t:eq(#one["100361:1"].deps, 1, "the delivery waits for that one")
    t:eq(n2, 2, "two sealed: no step to get, buy or fill anything")
    local kept = ns.nav.HoldForDropped({ two["100361:1"], two["100361:done"] }, two)
    t:eq(#kept, 2, "and the delivery and the turn-in are on the route")
end)

ns:Register("test", "crate share: a material the game hasn't loaded is found by Flow's own list", function(t)
    t:eq(ns.crateShare.IdOf("Liferoot"), 3357, "Liferoot, so its price counts")
    t:eq(ns.crateShare.IdOf("No Such Herb"), nil, "an unknown name: nothing")
end)
