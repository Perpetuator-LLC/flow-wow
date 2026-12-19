-- Self-tests: what to do with each profession, one choice (ProfChoice.lua, 0.35.1025).
local _, ns = ...

-- Saved choices are put back after each test; nothing is worked out again meanwhile.
local function keep(fn)
    local PC, P = ns.profChoice, ns.professions
    local pr = ns.db.prof
    local function copy(x)
        if type(x) ~= "table" then return x end
        local o = {}
        for k, v in pairs(x) do o[k] = v end
        return o
    end
    local saved = { choice = copy(pr.choice), gold = copy(pr.gold), keepFor = copy(pr.keepFor), later = pr.later }
    local refresh, changed, sold = PC.Refresh, P.Changed, PC.sold
    PC.Refresh, P.Changed, PC.sold = function() end, function() end, {}
    local ok, err = pcall(fn)
    pr.choice, pr.gold, pr.keepFor, pr.later = saved.choice, saved.gold, saved.keepFor, saved.later
    PC.Refresh, P.Changed, PC.sold = refresh, changed, sold
    return ok, err
end

ns:Register("test", "profchoice: the old ticks become one choice", function(t)
    local PC = ns.profChoice
    t:eq(PC.Migrate("Alchemy", { has = true, planned = false, gold = { Herbalism = true } }), "notnow",
        "Alchemy left out of the plan and Herbalism on sell all: Not now")
    t:eq(PC.Migrate("Alchemy", { has = true, planned = true, gold = { Herbalism = true } }), "asgo", "in your plan: As I go")
    t:eq(PC.Migrate("Alchemy", { has = true, planned = false, gold = {} }), "asgo", "had, nothing sold: As I go")
    t:eq(PC.Migrate("Alchemy", { has = false, planned = false, keepFor = true }), "asgo", "keep for, not learned: As I go")
    t:eq(PC.Migrate("Alchemy", { has = false, planned = false }), "notnow", "not learned, not planned, not kept for: Not now")
    t:eq(PC.Migrate("Herbalism", { gold = { Herbalism = true } }), "notnow", "sell all: Not now")
    t:eq(PC.Migrate("Herbalism", { gold = {} }), "asgo", "gathering, nothing sold: As I go")
    t:eq(PC.Migrate("Cooking", { has = true, planned = true }), "asgo", "a secondary profession: As I go")
    t:eq(#PC.Choices("Herbalism"), 2, "gathering can't be bought up: two choices")
    t:eq(#PC.Choices("Alchemy"), 3, "crafting: three")
end)

ns:Register("test", "profchoice: a choice moves its partner, so the two can't contradict", function(t)
    local PC = ns.profChoice
    local cur = { Herbalism = "asgo", Alchemy = "asgo", Mining = "asgo", Blacksmithing = "asgo", Engineering = "notnow" }
    local of = function(n) return cur[n] or "asgo" end
    local play = function(n) return n ~= "Engineering" end
    t:eq(PC.Partners("Alchemy", "notnow", play, of).Herbalism, "notnow", "Alchemy not now: Herbalism sells what it gathers")
    t:eq(PC.Partners("Herbalism", "notnow", play, of).Alchemy, "notnow", "Herbalism sells all: Alchemy not now")
    t:eq(PC.Partners("Blacksmithing", "notnow", function() return true end, of).Mining, "notnow",
        "Blacksmithing not now, Engineering not now: Mining sells")
    cur.Engineering = "asgo"
    t:eq(PC.Partners("Blacksmithing", "notnow", function() return true end, of).Mining, nil, "Engineering still wants the ore: Mining keeps it")
    cur.Herbalism = "notnow"
    t:eq(PC.Partners("Alchemy", "fast", play, of).Herbalism, "asgo", "Alchemy levelled: Herbalism keeps what it gathers")
end)

ns:Register("test", "profchoice: each choice's effect", function(t)
    local PC, P = ns.profChoice, ns.professions
    local coin = function(c) return c .. "c" end
    t:eq(PC.EffectText("Alchemy", "notnow", 38, 40000, coin),
        "Alchemy: not now: 38 materials will be sold, worth about 40000c. No steps for it until you choose again.", "the line says what's sold")
    t:ok(PC.EffectText("Alchemy", "fast", 0, 0, coin):find("auction house", 1, true) ~= nil, "fast: bought at the auction house")
    t:ok(PC.EffectText("Alchemy", "asgo", 0, 0, coin):find("nothing is bought", 1, true) ~= nil, "as I go: nothing bought")
    local plan = { { name = "Herbalism" }, { name = "Alchemy" } }
    local active = PC.Active(plan, function(n) return n == "Alchemy" and "notnow" or "asgo" end)
    t:ok(#active == 1 and active[1].name == "Herbalism", "Not now: out of the plan the route uses")
    t:ok(ns.skillPlan.NeedWhy("Wool Cloth", 500, true, false):find("Level it fast", 1, true) ~= nil,
        "as I go: no step to buy it, and the reason says how to have it bought")
    t:ok(ns.skillPlan.NeedWhy("Wool Cloth", nil, true, true):find("no price", 1, true) ~= nil, "no price: said so")
    local ok, err = keep(function()
        ns.db.prof.choice = { Alchemy = "notnow", Herbalism = "asgo" }
        t:ok(P.ForGold("Alchemy"), "Not now: its materials aren't kept (P.Keeps reads it)")
        t:ok(not P.Keeps(true, true, false, P.ForGold("Alchemy")), "even though you have it and planned it")
        t:ok(PC.Set("Alchemy", "fast"), "fast chosen")
        t:eq(PC.Of("Alchemy"), "fast", "saved at once")
        t:ok(not PC.Set("Herbalism", "fast"), "gathering can't be on fast")
        t:ok(PC.Set("Herbalism", "notnow") and PC.Of("Alchemy") == "notnow", "Herbalism sells all: Alchemy is Not now too")
        t:ok(ns.db.prof.gold and ns.db.prof.gold.Herbalism, "the old field follows")
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: Flow Professions' choice on a profession's row, and the route's menu", function(t)
    local P, PC = ns.professions, ns.profChoice
    if InCombatLockdown() then return end
    local ok, err = keep(function()
        P:Open()
        local f = P._Frame()
        t:ok(f and f.sells == nil and f.keeps == nil, "no sell all and keep for ticks")
        local b
        for _, x in ipairs(f.choices or {}) do if x.prof == "Alchemy" then b = x end end
        t:ok(b ~= nil and #f.choices == 12, "a choice beside every profession")
        if not b then return end
        local okC = pcall(b:GetScript("OnClick"), b, "LeftButton")
        t:ok(okC, "a click opens its menu")
        if ns.menu.Close then pcall(ns.menu.Close, ns.menu) end
        local items = PC.MenuItems("Alchemy", function(prof)
            P:FillChoices()
            f.status:SetText(PC.Effect(prof))
        end)
        t:eq(#items, 3, "three choices")
        local notnow
        for _, it in ipairs(items) do if it.text == PC.LABEL.notnow then notnow = it end end
        t:ok(notnow and pcall(notnow.func), "choosing Not now")
        t:eq(PC.Of("Alchemy"), "notnow", "is saved")
        t:ok((f.status:GetText() or ""):find("Alchemy: not now", 1, true) ~= nil, "the line under says what it does")
        t:ok((b:GetText() or ""):find("Not now", 1, true) ~= nil, "its button says so")
        local routeHas = false
        for _, it in ipairs(ns.nav.ProfMenuItems()) do
            if (it.text or ""):find("^What to do with ") then routeHas = true end
        end
        t:ok(routeHas or #PC.Names() == 0, "the route's profession menu has the same choice")
        f:Hide()
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "profchoice: Level it fast: the cheapest path, what to buy, the recipes, the total", function(t)
    local PC, CP = ns.profChoice, ns.craftPlan
    local coin = function(c) return c .. "c" end
    local p = { prof = "Alchemy", rank = 60, target = 110, stages = {
        { recipe = "Minor Healing Potion", from = 60, to = 80, crafts = 20, known = true,
          mats = { { id = 2447, need = 20, have = 5, short = 15 }, { id = 3371, need = 20, have = 20, short = 0 } } },
        { recipe = "Elixir of Wisdom", from = 80, to = 110, crafts = 30, known = false, recipeItem = 9000,
          mats = { { id = 785, need = 60, have = 0, short = 60 }, { id = 3371, need = 30, have = 0, short = 30 } } },
    } }
    local auction = { [2447] = 10, [785] = 20, [9000] = 500 }
    local vendor = { [3371] = 4, [9000] = 900 }
    local plan = PC.FastPlanOf(p, function(id) return auction[id] end, function(id) return vendor[id] end, nil,
        function(id) return "#" .. id end, coin)
    -- 15 x 10 + 500 (the recipe: the auction house beats the vendor) + 60 x 20 + 30 x 4 (vial: the vendor)
    t:eq(plan.total, 150 + 500 + 1200 + 120, "the total: materials at the cheaper place, and the recipe")
    t:eq(plan.buys, 3, "three things to buy (what you hold isn't bought)")
    t:eq(plan.lines[1], "Buy 15 #2447 at the auction house (150c)", "in order: buy for the first stage")
    t:eq(plan.lines[2], "Make 20 Minor Healing Potion (60 to 80)", "then make it")
    t:eq(plan.lines[3], "Learn Elixir of Wisdom at the auction house (500c)", "then learn the next recipe")
    t:ok(plan.lines[4]:find("30 #3371 from a vendor (120c)", 1, true) ~= nil, "a vendor's thing is bought from the vendor")
    local trained = PC.FastPlanOf(p, function(id) return auction[id] end, nil, function() return 300, "trainer" end, nil, coin)
    t:eq(trained.lines[3], "Learn Elixir of Wisdom from the trainer (300c)", "a trainer's recipe, at the trainer's price")
    local none = PC.FastPlanOf(p, function() return nil end, nil, nil, nil, coin)
    t:ok(none.unpriced == 3 and none.total == 0, "no price seen: counted, not guessed")
    t:ok(PC.FastLines(plan, coin)[1] == "Alchemy 60 to 110: about 1970c", "the head line")
    t:ok(PC.EffectText("Alchemy", "fast", 0, 0, coin, plan):find("about 1970c at the auction house to reach 110", 1, true) ~= nil,
        "the choice's line says the cost")
    -- The Crafting Plan's shopping: on Fast every stage is bought for, and the recipe item too.
    local rows = CP.Shopping({ p }, function(id) return auction[id] end, function() return true end)
    local ids = {}
    for _, r in ipairs(rows) do ids[r.id] = r.need end
    t:ok(ids[2447] == 15 and ids[785] == 60 and ids[9000] == 1, "fast: the whole path, and the recipe")
    rows = CP.Shopping({ p }, function(id) return auction[id] end)
    ids = {}
    for _, r in ipairs(rows) do ids[r.id] = r.need end
    t:ok(ids[2447] == 15 and ids[785] == nil, "as I go: only the next step you know")
    local _, total = CP.Budget(CP.Shopping({ p }, function(id) return auction[id] end, function() return true end), 2000, CP.FAST_SHARE)
    t:ok(total > 400, "fast: most of your gold may go on it (" .. tostring(total) .. ")")
    local ok, err = keep(function()
        ns.db.prof.choice = { Alchemy = "fast" }
        t:eq(ns.skillPlan.Pace("Alchemy", 20), ns.skillPlan.FAST_TARGET, "fast aims past your level's pace")
        t:ok(type(ns.commands.profchoice) == "function", "/flow profchoice alchemy plan")
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

-- 0.35.1029: "It says 'open your cooking window': shouldn't one of the Flow buttons show 'press here to open cooking'?"
ns:Register("test", "craft window: button 1's key opens the profession a step asks for, and lets go once it's open", function(t)
    local X = ns.actions
    local yes = function() return true end
    local step = { key = "readwindow:Cooking", opens = "Cooking", anywhere = true }
    local s = X.OpenWindowStep(step, false, false, yes)
    t:ok(s and s.type == "spell" and s.spell == "Cooking" and s.unit == "player", "the key is set to Cooking")
    t:eq(s and s.label, "Press to open Cooking", "and says so")
    t:eq(X.OpenWindowStep(step, false, true, yes), nil, "the window is open: the key goes back")
    t:eq(X.OpenWindowStep(step, false, false, function() return false end), nil, "a profession you don't have: nothing")
    t:eq(X.OpenWindowStep({ key = "88:1" }, true, false, yes), nil, "not a step that opens a window: nothing")
    t:eq(X.OpenWindowStep({ opens = "Mining", anywhere = true }, false, false, yes).spell, "Smelting", "Mining's window is Smelting")
    t:eq(X.OpenWindowStep({ opens = "Herbalism", anywhere = true }, false, false, yes), nil, "gathering: no window")
    -- The registered action reads the route's step.
    local def = ns:Get("action", "craft:window")
    t:ok(def and def.order < ns:Get("action", "craft:open").order, "before Open (the crafting step's own)")
    local winOpen = (TradeSkillFrame and TradeSkillFrame:IsShown()) or (ProfessionsFrame and ProfessionsFrame:IsShown())
    local got = def.get({ goal = step })
    if ns.api.SpellInfo("Cooking") and not winOpen then
        t:eq(got and got.spell, "Cooking", "out in the world: the key's step")
    else
        t:eq(got, nil, "(no Cooking, or a window open: none)")
    end
end)

-- 0.35.1040: the gold check, what Not now sells after a reload, the diagnostics' lines.
ns:Register("test", "profchoice: Fast says whether you can pay; Not now counts what it sells; the diagnostics list each choice", function(t)
    local PC = ns.profChoice
    local coin = function(c) return c .. "c" end
    t:eq(PC.GoldNote(500, 800, coin), "; you have 800c", "enough gold")
    t:eq(PC.GoldNote(500, 200, coin), "; you have 200c: 300c short, so each buy waits until you can pay it", "short: says by how much")
    t:eq(PC.GoldNote(500, nil, coin), "", "gold not known: nothing said")
    local plan = { prof = "Alchemy", rank = 60, target = 110, total = 500, buys = 2, lines = {} }
    t:eq(PC.FastLines(plan, coin, 200)[1], "Alchemy 60 to 110: about 500c; you have 200c: 300c short, so each buy waits until you can pay it",
        "the plan's head line has the gold check")
    t:ok(PC.EffectText("Alchemy", "fast", 0, 0, coin, plan, 800):find("on your route; you have 800c.", 1, true) ~= nil, "and the choice's line")
    local okS, n, worth = pcall(PC.SellCount, "Alchemy")
    t:ok(okS and type(n) == "number" and type(worth) == "number", "what Not now sells is counted now (" .. tostring(n) .. ")")
    local ok, err = pcall(function()
        local lines = PC.DiagLines()
        t:ok(#lines >= 1, "the diagnostics have a line")
        local any = false
        for _, l in ipairs(lines) do if l:find("(chosen)", 1, true) or l:find("from the old ticks", 1, true) or l:find("no professions", 1, true) then any = true end end
        t:ok(any, "each says whether you chose it or it was read from the old ticks")
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)
