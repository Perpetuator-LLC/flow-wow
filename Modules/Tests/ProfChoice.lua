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
