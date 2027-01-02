-- Self-tests for 26.53.315's meal (Modules/Rotation/Meal.lua): food gives way to the drink the moment you eat, and then
-- to nothing of either. Same harness as Modules/Tests.lua; anything they touch is put back.
--   "if I start to eat, like right now, it's having to eat a toasty omelet, and it keeps showing it. And it should switch
--   to probably my moonberry juice so that I could drink and eat."

local _, ns = ...
local with = ns.tests.With
local M = ns.meal

-- The game's list of buffs, made up: names, or false for one it hides; refused: it gives none.
local function auras(names, refused, fn)
    with(ns.api, "AuraAt", function(_, i)
        if refused then return "refused" end
        local n = names[i]
        if n == nil then return "over" end
        return "on", n or nil, 0
    end, fn)
end

ns:Register("test", "meal: which spells and buffs are eating and drinking", function(t)
    local function kind(name, kinds) local f, d = M.KindOf(name, kinds); return (f and "f" or "") .. (d and "d" or "") end
    for name, want in pairs({ Food = "f", ["Nutritious Food"] = "f", Drink = "d", ["Food & Drink"] = "fd", Refreshment = "fd",
                              ["Well Fed"] = "", ["Mark of the Wild"] = "", ["Food Poisoning"] = "" }) do
        t:eq(kind(name), want, name)
    end
    t:eq(kind(nil), "", "no name")
    t:eq(kind("Essen", { Essen = "food", Trinken = "drink" }), "f", "another language: by what your food casts")
    t:eq(kind("Trinken", { Essen = "food", Trinken = "drink" }), "d", "and your drink")
end)

ns:Register("test", "meal: with a list the game shows, one it hides and none at all", function(t)
    local now = 1000
    local function say(list, used, at) local f, d = M.Of(list, used, at or now); return (f and "f" or "") .. (d and "d" or "") end
    local shown, hidden = { shown = true }, {}
    t:eq(say(shown, {}), "", "nothing")
    t:eq(say({ shown = true, food = true }, {}), "f", "the list says so")
    t:eq(say(shown, { food = now - 1 }), "f", "just pressed: the list may not have it yet")
    t:eq(say(shown, { food = now - 5 }), "", "five seconds on and not on a list that shows all: it was stopped")
    t:eq(say(hidden, { food = now - 5 }), "f", "a hidden list: what you used counts")
    t:eq(say(hidden, { food = now - 5, drink = now - 1 }), "fd", "and the drink with it")
    t:eq(say(hidden, { food = now - M.LAST - 1 }), "", "not longer than a meal takes")
    t:eq(say({ shown = true, both = true }, {}), "fd", "one buff for both, nothing seen: both")
    t:eq(say({ shown = true, both = true }, { food = now - 9 }), "f", "one buff for both, and you ate")
    M.stand = nil
    for _, c in ipairs({ { { "Mark of the Wild", "Food" }, false, "f" }, { { "Nutritious Food", "Drink" }, false, "fd" }, { { false, "Drink" }, false, "d" }, { {}, true, "" } }) do
        auras(c[1], c[2], function() t:eq(M.Sig(), c[3], "read: " .. tostring(c[1][1]) .. ", " .. tostring(c[1][2]) .. (c[2] and ", refused" or "")) end)
    end
    M.used = { food = GetTime() - 5 }
    auras({ false }, false, function() t:eq(M.Sig(), "f", "a list with a hidden name is no list: by what you used") end)
    M.Stop()
    auras({}, true, function() t:eq(M.Sig(), "", "you got up: over") end)
end)

ns:Register("test", "meal: a drink is worth it unless you've no mana or it's known to be full", function(t)
    t:ok(M.Worth(3000, nil, "DRUID"), "mana hidden")
    t:ok(M.Worth(nil, nil, "MAGE"), "even the most of it hidden")
    t:ok(M.Worth(3000, 0.6, "DRUID"), "60%")
    t:ok(not M.Worth(3000, 1, "DRUID"), "full")
    t:ok(not M.Worth(0, nil, "WARRIOR"), "no mana at all")
    t:ok(not M.Worth(nil, nil, "ROGUE"), "a rogue, all of it hidden")
    M.used = { drink = GetTime() - 5 }
    t:ok(not M.WorthNow(), "one drink a sitting")
end)

-- What the engine offers out of a fight, hurt or not, with a bandage, food, a drink, a heal and a buff food in the bags.
local function offers(meal, hurt, o)
    o = o or {}
    local E, BI, r = ns.rotation, ns.buffItems, ns.db.rotation
    local rec, item
    local ctx = { inCombat = false, hostile = o.hostile or false, maxHp = 0, hpPct = 0 }
    local sets = {
        { M, "stand", meal }, { M, "WorthNow", function() return not o.full end },
        { E, "Dead", function() return false end }, { E, "HealthFine", function() return false end },
        { E, "HealDecision", function() end }, { E, "LowHealthHeal", function() end },
        { E, "EarlyHeal", function() return { spell = "Test Heal", kind = "heal", label = "Heal" } end },
        { E, "CannibalizeStep", function() return o.corpse and { label = "Corpse" } or nil end }, { E, "hurt", hurt },
        { E, "ManaLowNow", function() return o.low or false end },
        { BI, "BandageStep", function() return { label = "Bandage", item = "item:1" } end },
        { BI, "FoodStep", function() return { label = "Food", item = "item:2", food = true } end },
        { BI, "DrinkStep", function() return { label = "Drink", item = "item:3", drink = true } end },
        { BI, "DrinkItem", function() return "Water" end }, { BI, "BestBandage", function() end }, { BI, "Moving", function() return false end },
        { ns.hideToEat, "Before", function(s) return s end },
        { r, "recoverOrder", "bandage,food,heal" }, { r, "recoverSmart", nil }, { r, "recoverDrink", nil }, { r, "recoverFood", nil },
        { r, "recoverBandage", nil }, { r, "recoverHeal", nil },
    }
    local function run(i)
        local s = sets[i]
        if s then return with(s[1], s[2], s[3], function() run(i + 1) end) end
        rec = ns.buffButton.MineRecover(E, ctx, { heals = {} })
        item = BI.ItemStep({}, true)
    end
    run(1)
    return rec and rec.label or "nothing", item, rec
end

ns:Register("test", "meal: eating: the drink and nothing else; drinking: the food and nothing else; both: nothing", function(t)
    local HIGH = ns.rotation.HURT.outBig
    t:eq((offers({}, 0)), "nothing", "not hurt, mana not low: nothing")
    t:eq((offers({}, HIGH)), "Bandage", "hurt: your order")
    for _, hurt in ipairs({ 0, HIGH }) do
        local name = hurt == 0 and "unhurt" or "hurt"
        local what, item, step = offers({ food = true }, hurt)
        t:eq(what, "Drink", name .. ", eating: the drink")
        t:ok(step and step.withMeal, name .. ": at once, not two seconds after the press")
        t:eq(item, nil, name .. ", eating: no second omelet, no elixir")
        t:eq((offers({ food = true }, hurt, { hostile = true })), "Drink", name .. ", eating, an enemy targeted: you sit there already")
        t:eq((offers({ food = true }, hurt, { full = true })), "nothing", name .. ", eating, no mana to fill: nothing")
        t:eq((offers({ food = true, drink = true }, hurt, { low = true, corpse = true })), "nothing", name .. ", eating and drinking: nothing")
    end
    t:eq((offers({ drink = true }, HIGH, { corpse = true })), "Food", "hurt, drinking: the food, and no bandage, heal or corpse")
    t:eq((offers({ drink = true }, 0)), "nothing", "unhurt, drinking: nothing")
end)

ns:Register("test", "meal: the buff food goes while you eat and may come while you drink; an elixir waits for both", function(t)
    local BI = ns.buffItems
    local fish = { id = 2, sub = 5, name = "Fish", spell = "Food", gain = 1, rank = 1 }
    local elixir = { id = 4, sub = 2, name = "Elixir", spell = "Test Might", minutes = 30 }
    local function item(meal, have)
        local s
        with(M, "stand", meal, function() with(BI, "Agreed", function() return have end, function() with(BI, "Moving", function() return false end, function()
            with(BI, "Suggest", function(items) return items[1], "a test" end, function() s = BI.ItemStep({}, true) end)
        end) end) end)
        return s and s.item or "nothing"
    end
    t:eq(item({}, { fish, elixir }), "item:2", "before: the fish")
    t:eq(item({ food = true }, { fish, elixir }), "nothing", "eating: neither")
    t:eq(item({ drink = true }, { elixir, fish }), "item:2", "drinking: the fish, not the elixir")
    t:eq(item({ drink = true }, { elixir }), "nothing", "drinking, only an elixir: nothing")
end)

ns:Register("test", "meal: the drink stands on the key right after the press that ate the food", function(t)
    local BP = ns.buttonPlan
    local function key(withMeal)
        local c = { step = { item = "item:3", kind = "heal", withMeal = withMeal }, kind = "rest", score = 88, due = true, from = "rest", now = true }
        local plan = BP.Allocate({ c }, { { b = 4, kinds = { rest = true }, hold = true } }, {}, {}, false)
        return plan[4].key and plan[4].key.item or "nothing"
    end
    t:eq(key(nil), "nothing", "you just pressed that button: what's used up waits")
    t:eq(key(true), "item:3", "not the drink that goes with what you eat")
end)

ns:Register("test", "meal: what you used is noted, with the diagnostics' words", function(t)
    local used, log = {}, {}
    t:ok(not M.Note(used, log, "Mark of the Wild", nil, 10, "10:00:00"), "another spell: no")
    t:ok(M.Note(used, log, "Food", nil, 10, "10:00:00") and used.food == 10 and not used.drink, "food")
    t:ok(M.Note(used, log, "Trinken", { Trinken = "drink" }, 12, "10:00:02") and used.drink == 12, "a drink, by your bags")
    for i = 1, 9 do M.Note(used, log, "Food", nil, 20 + i, "") end
    t:eq(#log, M.KEEP, "a few kept")
    M.log = { { at = "10:00:00", name = "Food", kind = "food", t = GetTime() - 2 } }
    M.stand = nil
    auras({ "Food" }, false, function() M.Now() end)
    t:ok(table.concat(M.Lines(), "\n"):find("the game's list says Food", 1, true) ~= nil, "whether the game's list had it")
end)
