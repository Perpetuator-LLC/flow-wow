-- What the skill plan counts on is kept (Crafting/PlanKeeps.lua, Items/KeepAmount.lua), 26.53.103.
local _, ns = ...
local function with(...) return ns.tests.With(...) end

local SILK, MAGEWEAVE, WOOL = 4306, 4338, 2592
local function none() return false end
-- A made-up character: skill and cap in every craft, what it holds, the recipes it knows.
local function as(rank, cap, held, known, fn, only)
    with(ns.api, "Skill", function(p) if not only or p == only then return rank, cap, false end end, function()
        with(ns.recipes, "Known", function() return known, nil end, function()
            with(ns.heldMats, "_held", function(id) return held[id] or 0 end, fn)
        end)
    end)
end

ns:Register("test", "keep amount: silk for Heavy Silk Bandage is kept as the plan counts it, and some to go on with (26.53.103)", function(t)
    local K, PK = ns.keepAmount, ns.planKeeps
    local guide = ns:Get("profGuide", "First Aid")
    local function need(id, rank)
        return K.Need(id, rank, false, guide, {}, none, false, "Horde", nil, nil, PK.Of("First Aid", id))
    end
    with(ns.craftAim, "Get", function() return "carry" end, function()
        as(201, 225, { [SILK] = 31, [MAGEWEAVE] = 9 }, { ["Silk Bandage"] = { diff = "easy", reagents = { [SILK] = 1 } } }, function()
            t:eq(PK.Plan("First Aid")[SILK], 32, "the plan: 16 Heavy Silk Bandages, 32 cloth")
            local p = PK.Of("First Aid", SILK)
            t:eq(p.beside, 40, "and two stacks to go on with: 9 Mageweave Cloth don't reach 225")
            t:ok(p.why and p.why:find("40 more while you have only 9 ", 1, true), "it says why: " .. tostring(p.why))
            t:eq(need(SILK, 201), 72, "72 in all, where it was 23")
        end)
        as(201, 225, { [MAGEWEAVE] = 60 }, {}, function() t:eq(need(SILK, 201), 32, "with the mageweave at hand: the plan's 32") end)
        as(212, 225, { [MAGEWEAVE] = 60 }, { ["Heavy Silk Bandage"] = { diff = "easy", reagents = { [SILK] = 2 } } }, function()
            t:eq(need(SILK, 212), 0, "past it, mageweave at hand: none, as before")
            t:eq(PK.Most("First Aid", "Heavy Silk Bandage", { diff = "easy", reagents = { [SILK] = 2 } }, 212), 0, "and the plan makes none")
        end)
        as(212, 225, {}, { ["Heavy Silk Bandage"] = { diff = "easy", reagents = { [SILK] = 2 } } }, function()
            t:eq(need(SILK, 212), 40, "past it, no mageweave: two stacks")
            t:eq(PK.Most("First Aid", "Heavy Silk Bandage", { diff = "easy", reagents = { [SILK] = 2 } }, 212), 8, "and the plan makes some")
        end)
        as(212, 225, {}, {}, function() t:eq(need(SILK, 212), 0, "a recipe never learned, and past it: none") end)
        as(210, 210, {}, { ["Heavy Silk Bandage"] = {} }, function() t:eq(need(SILK, 210), 0, "at your training cap: nothing to go on to") end)
    end)
    with(ns.craftAim, "Get", function() return "pace" end, function()
        with(ns.skillPlan, "Pace", function() return 205 end, function()
            as(201, 225, {}, {}, function() t:eq(need(SILK, 201), 32, "Keep pace, and your level asks for 205: nothing past the guide's stretch") end)
        end)
    end)
    -- What comes next covers most of the way: only the points it doesn't reach, made while this one is still yellow.
    guide = ns:Get("profGuide", "Cooking")
    with(ns.craftAim, "Get", function() return "carry" end, function()
        as(144, 225, { [12184] = 45 }, {}, function() t:eq(PK.Of("Cooking", 3685).beside, 12, "Raptor Egg: 45 Raptor Flesh leave 7 points of 225 open") end)
        as(144, 225, { [12184] = 57 }, {}, function() t:eq(PK.Of("Cooking", 3685).beside, 0, "57 reach it: none") end)
    end)
    -- A step with two stretches: both count, and it ends where the last does.
    local two = { use = { { 10, 20 }, { 40, 50 } } }
    t:ok(K.EndOf(two) == 50 and K.OnPath(two, 45) and not K.OnPath(two, 30), "two stretches")
    t:eq(ns.disposition.StepPast(two, 45), false, "not behind you before the last one ends")
    t:eq(K.OffPath(two, 30, "medium", 1, 0), K.CRAFTS_LEFT.medium, "between them and still yellow: the plan makes it from what you hold")
end)

-- One a craft: every material the plan takes on its way up is kept, at least as many.
local function agrees(t, prof, g)
    local K, PK, SP = ns.keepAmount, ns.planKeeps, ns.skillPlan
    local mine = UnitFactionGroup("player")
    local n = 0
    with(ns.craftAim, "Get", function() return "carry" end, function()
        for _, at in ipairs({ { 60, 150 }, { 144, 225 }, { 230, 300 } }) do
            as(at[1], at[2], {}, {}, function()
                local crafts, order = SP._simulate(prof, g.steps, at[1], at[2], {})
                local want = {}
                for _, s in ipairs(order) do
                    for id, q in pairs(s.mats or {}) do want[id] = (want[id] or 0) + math.ceil(crafts[s]) * q end
                end
                for id, w in pairs(want) do
                    n = n + 1
                    local kept = K.Need(id, at[1], false, g, {}, none, false, mine, nil, nil, PK.Of(prof, id))
                    if kept < w then t:ok(false, string.format("%s %d, item %d: %d kept, the plan takes %d", prof, at[1], id, kept, w)) end
                end
            end)
        end
    end)
    t:ok(n >= 3, n .. " materials looked at")
end
for prof, g in ns:Each("profGuide") do
    if g.kind == "craft" then
        ns:Register("test", "keep amount: " .. prof .. ": nothing the skill plan counts on is over (26.53.103)", function(t) agrees(t, prof, g) end)
    end
end

ns:Register("test", "keep amount: the bag's own verdict says the plan's number (26.53.103)", function(t)
    local rule = ns:Get("disposition", "professionMaterial")
    local first = ns.reagents
    with(ns.craftAim, "Get", function() return "carry" end, function() with(ns, "reagents", nil, function()
        with(ns.professions, "Keeps", function(has) return has end, function() with(ns.professions, "ForGold", none, function()
            as(201, 225, { [SILK] = 31, [MAGEWEAVE] = 9 }, {}, function()
                local v = rule.check({ id = SILK, classID = 7, subclassID = 5 })
                t:ok(v and v.action == "keep" and v.keepCount == 72, "72 kept: " .. tostring(v and v.keepCount))
                t:ok(v and v.reason:find("Heavy Silk Bandage", 1, true) and v.reason:find("40 more while", 1, true), "for what, and why so many: " .. tostring(v and v.reason))
            end, "First Aid")
            as(80, 150, { [WOOL] = 200 }, { ["Heavy Linen Bandage"] = { diff = "easy", reagents = { [2589] = 2 } } }, function()
                t:eq(rule.check({ id = 2589, classID = 7, subclassID = 5 }), nil, "Linen Cloth with the wool at hand: past it")
            end, "First Aid")
            as(80, 150, {}, { ["Heavy Linen Bandage"] = { diff = "easy", reagents = { [2589] = 2 } } }, function()
                local v = rule.check({ id = 2589, classID = 7, subclassID = 5 })
                t:ok(v and v.keepCount == 40, "and with none: two stacks, " .. tostring(v and v.keepCount))
            end, "First Aid")
        end) end)
    end) end)
    t:ok(ns.reagents == first, "put back")
end)
