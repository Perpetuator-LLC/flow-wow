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
    local saved = { choice = copy(pr.choice), gold = copy(pr.gold), keepFor = copy(pr.keepFor), later = pr.later, sellFrom = pr.sellFrom, mustBuy = copy(pr.mustBuy) }
    local crafting = ns.db.crafting
    local aim, active = crafting.aim, crafting.active
    pr.sellFrom, pr.mustBuy, crafting.aim, crafting.active = nil, nil, {}, {}
    local refresh, changed, sold = PC.Refresh, P.Changed, PC.sold
    PC.Refresh, P.Changed, PC.sold = function() end, function() end, {}
    local ok, err = pcall(fn)
    pr.choice, pr.gold, pr.keepFor, pr.later = saved.choice, saved.gold, saved.keepFor, saved.later
    pr.sellFrom, pr.mustBuy, crafting.aim, crafting.active = saved.sellFrom, saved.mustBuy, aim, active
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
    local yes, no = function() return true end, function() return false end
    t:eq(next(PC.Partners("Alchemy", "notnow", play, of, yes)), nil, "Alchemy not now: Herbalism keeps its steps (26.53.95)")
    t:eq(PC.Partners("Herbalism", "notnow", play, of, yes).Alchemy, "notnow", "Herbalism sells all: Alchemy not now")
    cur.Herbalism = "notnow"
    t:eq(PC.Partners("Alchemy", "fast", play, of, yes).Herbalism, "asgo", "Alchemy levelled: Herbalism gathers for it")
    t:eq(next(PC.Partners("Alchemy", "asgo", play, of, no)), nil, "herbs kept for an Alchemy you don't have: Herbalism's steps stay off")
end)

ns:Register("test", "profchoice: each choice's effect", function(t)
    local PC, P = ns.profChoice, ns.professions
    local coin = function(c) return c .. "c" end
    t:eq(PC.EffectText("Alchemy", "notnow", 38, 40000, coin),
        "Alchemy: not now: 38 materials will be sold, worth about 40000c. No steps for it until you choose another aim.", "the line says what's sold")
    t:eq(PC.GatherText("Herbalism", { "Alchemy" }), "Herbalism: herbs kept for Alchemy; the rest is sold.", "what's gathered, kept")
    t:eq(PC.GatherText("Mining", {}, true), "Mining: ore not kept: Flow Seller sells it or lists it. No steps for it.", "sold, and no steps")
    t:ok(PC.EffectText("Alchemy", "fast", 0, 0, coin):find("auction house", 1, true) ~= nil, "fast: bought at the auction house")
    t:ok(PC.EffectText("Alchemy", "asgo", 0, 0, coin):find("nothing is bought", 1, true) ~= nil, "as I go: nothing bought")
    local plan = { { name = "Herbalism" }, { name = "Alchemy" } }
    local active = PC.Active(plan, function(n) return n == "Alchemy" and "notnow" or "asgo" end)
    t:ok(#active == 1 and active[1].name == "Herbalism", "Not now: out of the plan the route uses")
    t:ok(ns.skillPlan.NeedWhy("Wool Cloth", 500, true, false):find(PC.BUY, 1, true) ~= nil,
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
        ns.db.prof.choice = { Alchemy = "asgo" }
        local level
        for _, it in ipairs(items) do
            if it.refresh then it.refresh(it) end
            if it.tick == "aim:notnow" then level = it end
            if it.tick == "aim:carry" then t:ok(it.checked and it.radio, "Use what I carry, the aim in use") end
        end
        t:ok(level and not level.checked and pcall(level.func), "choosing Not now")
        t:eq(PC.Of("Alchemy"), "notnow", "is saved")
        t:ok((f.status:GetText() or ""):find("Alchemy: not now", 1, true) ~= nil, "the line under says what it does")
        t:ok((b:GetText() or ""):find("Not now", 1, true) ~= nil, "its button says so")
        f:Hide()
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

-- "The bullets should be indented a little more so that the actual bullets are under aim ... they're actually children of aim."
ns:Register("test", "click: an aim's choices stand further in than the word Aim, the ticks level with it, and the menu is wide enough", function(t)
    local PC, M = ns.profChoice, ns.menu
    for _, prof in ipairs({ "Cooking", "Fishing" }) do
        local items, caption, aims, ticks = PC.MenuItems(prof), nil, 0, 0
        for _, it in ipairs(items) do
            if it.caption then caption = it
            elseif it.radio then aims = aims + 1; t:eq(M.Indent(it), M.Indent(caption) + M.INDENT, prof .. ", one step under Aim: " .. it.text)
            elseif it.tick then ticks = ticks + 1; t:eq(M.Indent(it), M.Indent(caption), prof .. ", level with Aim: " .. it.text) end
        end
        t:ok(caption and caption.text == PC.AIM and aims >= 3 and ticks >= 1, prof .. " has its aims and its ticks")
        t:runs("the menu opens", M.Open, M, items)
        local f, rows, drawn = _G.FlowMenu, M._Rows(), 0
        for i = 1, #items do
            local r = rows[i]
            if r and r.item and r.item.radio and r:IsShown() then
                drawn = drawn + 1
                t:ok(not (r.text.IsTruncated and r.text:IsTruncated()), "all its words: " .. tostring(r.item.text))
            end
        end
        t:ok(drawn == aims and f:GetWidth() <= M.MAX_W, "every one drawn")
        M:Close()
    end
end)
ns:Register("test", "click: in Flow's other menus too the choices under a caption stand further in than it", function(t)
    local M, N = ns.menu, ns.nav
    local function under(items, caption, n)
        local at
        for i, it in ipairs(items) do if it.caption and it.text == caption then at = i end end
        t:ok(at ~= nil, "there: " .. caption)
        for i = at and at + 1 or 1, at and at + n or 0 do
            t:ok(items[i].radio and M.Indent(items[i]) > M.Indent(items[at]), caption .. ": " .. tostring(items[i].text))
        end
    end
    ns.tests.With(N, "ProfShow", function() return "beside" end, function() under(N.ProfShowItems(), "The small profession arrow", 2) end)
    under(M:RouteItems(), "How far above you a quest may be", #ns.quests.ABOVE)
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
        ns.db.crafting.aim.Alchemy = "pace"
        t:eq(ns.skillPlan.Pace("Alchemy", 20), ns.api.ProfessionTarget(20), "bought for, to keep pace: your level's skill (26.53.98)")
        t:ok(type(ns.commands.profchoice) == "function", "/flow profchoice alchemy plan")
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

-- 26.53.95: the choice as ticks.
-- A made-up character: has = the professions, choice = { [prof] = mode } (else "notnow"), aim (saved), sold, must, mode.
local function who(has, choice, more)
    more = more or {}
    local mine = {}
    for _, p in ipairs(has) do mine[p] = true end
    return { has = function(p) return mine[p] == true end, of = function(p) return choice[p] or "notnow" end,
        sold = function(g, c) return more.sold == g .. ">" .. c end, must = function(p) return more.must == p end,
        aim = function(p) return ns.craftAim.Of(choice[p] or "notnow", more.aim, p) end, mode = function(p) return more.mode == p end,
        planned = more.unplanned and function(p) return more.unplanned ~= p end or nil }
end
-- Its rows in a line: "Carry | [ ] Buy ... | words", greyed ones in brackets; of the aims only the one in use, by its button's word.
local function rows(prof, q)
    local out = {}
    for _, r in ipairs(ns.profChoice.Ticks(prof, q)) do
        if r.aim then
            if r.on then out[#out + 1] = r.off and "(" .. ns.profChoice.WORD[r.aim] .. ")" or ns.profChoice.WORD[r.aim] end
        elseif not r.gone then
            local s = (r.on == nil and "" or r.on and "[x] " or "[ ] ") .. r.text
            out[#out + 1] = r.off and "(" .. s .. ")" or s
        end
    end
    return table.concat(out, " | ")
end
local BUY = ns.profChoice.BUY

ns:Register("test", "profchoice: a craft has its aim and a buying tick, which never contradict", function(t)
    local both = { "Alchemy", "Herbalism" }
    t:eq(rows("Alchemy", who(both, { Alchemy = "asgo" })), "Carry | ([ ] " .. BUY .. ")", "as I go: use what I carry, which buys nothing")
    t:eq(rows("Alchemy", who(both, { Alchemy = "asgo" }, { aim = "pace" })), "Pace | [ ] " .. BUY, "keep pace")
    t:eq(rows("Alchemy", who(both, { Alchemy = "fast" }, { aim = "pace" })), "Pace | [x] " .. BUY, "keep pace, bought for")
    t:eq(rows("Alchemy", who(both, { Alchemy = "asgo" }, { aim = "cap" })), "Cap | [ ] " .. BUY, "the cap, gathered for")
    t:eq(rows("Alchemy", who(both, { Alchemy = "fast" })), "Cap | [x] " .. BUY, "Level it fast")
    t:eq(rows("Alchemy", who(both, { Alchemy = "notnow" }, { aim = "cap" })), "Not now | ([ ] " .. BUY .. ")", "Not now: nothing to buy for")
    t:eq(rows("Cooking", who({ "Cooking" }, { Cooking = "asgo" }, { aim = "cap" })), "Cap | [ ] " .. BUY, "meat is looted: gathering is always a choice")
    local words = {}
    for i, r in ipairs(ns.profChoice.Ticks("Alchemy", who(both, { Alchemy = "asgo" }))) do if i < 5 then words[i] = r.text end end
    t:eq(table.concat(words, "|"), "Use what I carry|Keep pace with my level|Push to the cap|Not now: keep nothing for it", "in the goal box's own words")
    for _, p in ipairs({ "First Aid", "Tailoring", "Enchanting" }) do
        t:ok(ns.profChoice.Gathers(p, who({ p }, {})), p .. ": looted, or disenchanted")
    end
    -- Without its gathering profession. Nobody who had buying off has it on now, and everyone sees which it is.
    local alone = { "Alchemy" }
    local BEFORE = " | You don't gather herbs: to keep pace or reach the cap, they're bought."
    t:eq(rows("Alchemy", who(alone, { Alchemy = "asgo" })), "Carry" .. BEFORE, "as I go from before: nothing bought, and what the other aims would do")
    t:eq(rows("Alchemy", who(alone, { Alchemy = "notnow" })), "Not now" .. BEFORE, "not now: the line is read before the click")
    t:eq(rows("Alchemy", who(alone, { Alchemy = "asgo" }, { aim = "cap" })), "Cap | [ ] " .. BUY .. " | You don't gather herbs: without buying, only what you loot is used.",
        "the cap from before, not bought for: the tick as it was, with the line beside it")
    t:eq(rows("Alchemy", who(alone, { Alchemy = "fast" })), "Cap | [x] " .. BUY .. " | You don't gather herbs, so its materials are bought.", "fast from before")
    t:eq(rows("Alchemy", who(alone, { Alchemy = "fast" }, { must = "Alchemy" })), "Cap | You don't gather herbs, so its materials are bought.", "chosen here: no tick to have")
    t:eq(rows("Blacksmithing", who({ "Blacksmithing" }, {})), "Not now | You don't gather ore: to keep pace or reach the cap, they're bought.", "ore")
    -- Professions mode is raising it: only the buying is a choice.
    t:eq(rows("Alchemy", who(both, { Alchemy = "asgo" }, { mode = "Alchemy" })), "(Carry) | [ ] " .. BUY, "professions mode")
end)

-- What a choice and an aim did together before 26.53.98, and what they do now: nobody's route, buying or selling changes.
-- Alchemy 100 of 150, 125 right for your level. goal: the target, up to the cap; plan: what the shopping list is made for.
ns:Register("test", "profchoice: every old pair of a choice and an aim does what it did", function(t)
    local PC, SP, P = ns.profChoice, ns.skillPlan, ns.professions
    local with = ns.tests.With
    local OLD = {
        { "asgo", nil, "carry", goal = 125, plan = 125 }, { "asgo", "carry", "carry", goal = 125, plan = 125 },
        { "asgo", "pace", "pace", goal = 125, plan = 125 }, { "asgo", "cap", "cap", goal = 150, plan = 125 },
        -- "Level it fast" planned for 300 and bought for it, whatever the aim said.
        { "fast", nil, "cap", goal = 150, plan = 300, buys = true }, { "fast", "carry", "cap", goal = 150, plan = 300, buys = true },
        { "fast", "cap", "cap", goal = 150, plan = 300, buys = true },
        { "notnow", nil, "notnow", sold = true }, { "notnow", "pace", "notnow", sold = true }, { "notnow", "cap", "notnow", sold = true },
    }
    local ok, err
    with(ns.api, "Skill", function(p) if p == "Alchemy" then return 100, 150 end end, function() with(ns.api, "ProfessionTarget", function() return 125 end, function()
    with(ns.profFocus, "On", function() return false end, function() with(ns, "ProfessionPlan", function() return { { name = "Alchemy" } } end, function()
    with(ns.nav, "Includes", function() return true end, function() with(ns.quests, "LogEntries", function() return {} end, function()
        ok, err = keep(function()
            for _, o in ipairs(OLD) do
                local name = o[1] .. " + " .. tostring(o[2])
                ns.db.prof.choice, ns.db.crafting.aim, ns.db.crafting.active = { Alchemy = o[1] }, { Alchemy = o[2] }, {}
                PC.CarryAims(ns.db.prof.choice, ns.db.crafting.aim)   -- (once, at the first load of this version)
                local target = SP:Targets().Alchemy
                t:eq(ns.craftAim.Get("Alchemy"), o[3], name .. ": its aim now")
                t:eq(target and math.min(target.target, 150), o.goal, name .. ": what the route levels it to")
                if o.plan then t:eq(SP.Pace("Alchemy", 20), o.plan, name .. ": what's planned and bought for") end
                t:eq(PC.IsFast("Alchemy"), o.buys or false, name .. ": bought for or not")
                t:eq(P.ForGold("Alchemy"), o.sold or false, name .. ": its materials sold or not")
            end
            -- New: keep pace, and buy for it. Up to your level's skill, no further. (26.53.155: kept at that first load too.)
            ns.db.prof.choice, ns.db.crafting.aim, ns.db.crafting.active = { Alchemy = "fast" }, { Alchemy = "pace" }, {}
            PC.CarryAims(ns.db.prof.choice, ns.db.crafting.aim)
            t:eq(ns.craftAim.Get("Alchemy"), "pace", "an aim picked isn't turned into another")
            t:ok(SP:Targets().Alchemy.target == 125 and SP.Pace("Alchemy", 20) == 125 and PC.IsFast("Alchemy"), "keep pace and buy: to 125")
        end)
    end) end) end) end) end) end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "profchoice: /flow profchoice takes the aims, the buying, and its words of before", function(t)
    local function word(a, bought) local aim, buy = ns.profChoice.Word(a, bought); return tostring(aim) .. " " .. tostring(buy) end
    for a, want in pairs({ carry = "carry nil", pace = "pace nil", cap = "cap nil", zone = "water nil", water = "water nil", off = "notnow nil", notnow = "notnow nil", ["not now"] = "notnow nil",
        buy = "nil true", nobuy = "nil false", fast = "cap true", asgo = "nil false", level = "nil false", plan = "nil nil", [""] = "nil nil" }) do
        t:eq(word(" " .. a, false), want, "'" .. a .. "'")
    end
    t:eq(word("asgo", true), "carry false", "as I go, after fast: nothing bought, and no more pushing to the cap")
end)

ns:Register("test", "profchoice: a gathering profession has a tick for each craft that uses it, and no levelling choice", function(t)
    local PC = ns.profChoice
    local SOLD = " | " .. PC.SOLD
    local five = { "Herbalism", "Skinning", "First Aid", "Fishing", "Cooking" }
    local q = who(five, { Herbalism = "asgo", Skinning = "asgo", Fishing = "asgo", Cooking = "asgo", ["First Aid"] = "asgo" })
    t:eq(rows("Herbalism", q), "[ ] Keep herbs for Alchemy (for later)" .. SOLD, "a gatherer without the craft: sold until ticked")
    t:eq(rows("Skinning", q), "[ ] Keep leather for Leatherworking (for later)" .. SOLD, "leather; none of Alchemy's recipes takes it, so it isn't offered")
    t:eq(rows("Fishing", q), "Zone | [x] Keep fish for Cooking" .. SOLD, "fish, kept as before")
    q = who(five, { Alchemy = "asgo", Herbalism = "asgo" })
    t:eq(rows("Herbalism", q), "[x] Keep herbs for Alchemy (for later)" .. SOLD, "kept for later")
    -- One ore, two crafts.
    q = who({ "Mining", "Blacksmithing", "Engineering" }, { Mining = "asgo", Blacksmithing = "asgo", Engineering = "notnow" })
    t:eq(rows("Mining", q), "[x] Keep ore for Blacksmithing | [ ] Keep ore for Engineering" .. SOLD, "kept for one and not for the other")
    -- Not now from before: no steps, still. Its keep ticks follow what's really kept.
    t:eq(rows("Herbalism", who({ "Herbalism", "Alchemy" }, {})), "[ ] Keep herbs for Alchemy" .. SOLD .. " | " .. PC.NO_STEPS, "sell it all: nothing kept, and no steps")
    t:eq(rows("Herbalism", who({ "Herbalism", "Alchemy" }, { Alchemy = "asgo" })), "[x] Keep herbs for Alchemy" .. SOLD .. " | " .. PC.NO_STEPS, "Alchemy levelled all the same")
    -- A craft that lives on something else too is apart from it.
    t:eq(rows("Fishing", who(five, { Fishing = "asgo", Cooking = "asgo" }, { sold = "Fishing>Cooking" })), "Zone | [ ] Keep fish for Cooking" .. SOLD, "fish sold, Cooking goes on")
    t:eq(rows("Fishing", who(five, { Fishing = "asgo" })), "Zone | ([ ] Keep fish for Cooking)" .. SOLD, "Cooking not levelled: nothing to keep for")
    -- (26.53.172) Fishing's aim, beside the tick for its fish: neither moves the other.
    local kept = " | [x] Keep fish for Cooking" .. SOLD
    for aim, word in pairs({ water = "Zone", pace = "Pace", cap = "Cap", carry = "Zone" }) do
        t:eq(rows("Fishing", who(five, { Fishing = "asgo", Cooking = "asgo" }, { aim = aim })), word .. kept, "Fishing's aim: " .. aim)
    end
    t:eq(rows("Fishing", who(five, { Fishing = "notnow", Cooking = "asgo" }, { aim = "pace" })), "Not now" .. kept, "not now: the fish are kept for Cooking all the same")
    t:eq(rows("Fishing", who(five, { Fishing = "asgo", Cooking = "asgo" }, { aim = "pace", unplanned = "Fishing" })), "Pace" .. kept .. " | " .. PC.NO_STEPS,
        "not in your plan: its aim brings no steps, and that's said")
    t:eq(rows("Fishing", who(five, { Fishing = "asgo", Cooking = "asgo" }, { aim = "pace", mode = "Fishing" })), "(Pace)" .. kept, "professions mode is raising it: that goes by its own")
    local words = {}
    for _, r in ipairs(PC.Ticks("Fishing", q)) do if r.aim then words[#words + 1] = r.text end end
    t:eq(table.concat(words, "|"), "Enough for the zone I'm in|Keep pace with my level|Push to the cap|Not now: no steps for it", "its aims, in the crafts' words")
    for _, p in ipairs({ "Herbalism", "Mining", "Skinning" }) do t:ok(not ns.craftAim.Has(p), p .. " has none") end
    t:eq(rows("Skinning", who({ "Skinning", "Blacksmithing" }, { Skinning = "asgo", Blacksmithing = "asgo" })),
        "[ ] Keep leather for Leatherworking (for later) | [x] Keep leather for Blacksmithing" .. SOLD, "87 of Blacksmithing's recipes take leather")
    t:eq(PC.GatheredBy({ id = 1, classID = 7, subclassID = 6 }) .. PC.GatheredBy({ id = 2770, classID = 7, subclassID = 7 }) .. PC.GatheredBy({ id = 6358, classID = 7, subclassID = 8 }),
        "SkinningMiningFishing", "what brings what")
    t:eq(PC.GatheredBy({ id = 2672, classID = 7, subclassID = 8 }), nil, "meat comes from no gathering profession")
end)

ns:Register("test", "click: each profession tick saves what it says, and only that", function(t)
    local PC, PF = ns.profChoice, ns.profFocus
    local with = ns.tests.With
    local have = { Herbalism = true, Skinning = true, Fishing = true, Cooking = true }
    local function row(prof, id) for _, it in ipairs(PC.MenuItems(prof)) do if it.tick == id then return it end end end
    local ok, err
    with(ns.api, "Skill", function(p) if have[p] then return 100, 150 end end, function() with(PF, "On", function() return false end, function()
        with(ns, "ProfessionPlan", function() return {} end, function() ok, err = keep(function()
            local pr = ns.db.prof
            pr.gold, pr.keepFor, pr.later = nil, nil, nil
            pr.choice = { Herbalism = "asgo", Cooking = "asgo", Fishing = "asgo" }
            t:runs("keep herbs", row("Herbalism", "keep:Alchemy").func)
            t:ok(PC.Of("Alchemy") == "asgo" and pr.keepFor.Alchemy and PC.Of("Herbalism") == "asgo", "herbs kept for later")
            t:runs("and not", row("Herbalism", "keep:Alchemy").func)
            t:ok(PC.Of("Alchemy") == "notnow" and not pr.keepFor.Alchemy and PC.Of("Herbalism") == "asgo", "sold; Herbalism keeps its steps")
            -- Fish, apart from Cooking.
            local cod, meat = { id = 6289, classID = 7, subclassID = 8 }, { id = 2672, classID = 7, subclassID = 8 }
            t:eq(PC.SoldFrom("Cooking", cod), nil, "fish kept")
            t:runs("sell fish", row("Fishing", "keep:Cooking").func)
            t:ok(PC.SoldFrom("Cooking", cod) == "Fishing" and PC.SoldFrom("Cooking", meat) == nil and PC.Of("Cooking") == "asgo", "fish sold, meat kept, Cooking levelled")
            with(PF, "Picked", function(p) return p == "Cooking" end, function() t:eq(PC.SoldFrom("Cooking", cod), nil, "kept while professions mode raises Cooking") end)
            t:runs("keep fish", row("Fishing", "keep:Cooking").func)
            t:eq(pr.sellFrom, nil, "and back: nothing left behind")
            -- A craft with its gatherer: gathered for; buying is its own tick.
            have.Alchemy = true
            local CA = ns.craftAim
            t:runs("keep pace", row("Alchemy", "aim:pace").func)
            t:ok(PC.Of("Alchemy") == "asgo" and CA.Get("Alchemy") == "pace", "an aim never starts buying when you gather for it")
            t:runs("buy", row("Alchemy", "buy").func)
            t:ok(PC.Of("Alchemy") == "fast" and CA.Get("Alchemy") == "pace" and PC.Short("Alchemy") == "Pace, buy", "the tick does, for that aim")
            t:runs("the cap", row("Alchemy", "aim:cap").func)
            t:ok(PC.Of("Alchemy") == "fast" and CA.Get("Alchemy") == "cap", "to the cap: bought for still")
            t:runs("don't", row("Alchemy", "buy").func)
            t:ok(PC.Of("Alchemy") == "asgo" and CA.Get("Alchemy") == "cap", "unticked: the aim stays")
            t:runs("buy again", row("Alchemy", "buy").func)
            t:runs("carry", row("Alchemy", "aim:carry").func)
            t:ok(PC.Of("Alchemy") == "asgo" and CA.Get("Alchemy") == "carry" and row("Alchemy", "buy").disabled, "use what I carry: nothing bought, the tick greyed")
            -- Without it.
            have.Herbalism = nil
            t:eq(PC.Of("Alchemy"), "asgo", "Herbalism dropped: nothing bought by itself")
            t:runs("the same aim", row("Alchemy", "aim:carry").func)
            t:eq(PC.Of("Alchemy"), "asgo", "nor by a click on the aim it has")
            t:ok(row("Alchemy", "aim:cap").tip:find("You don't gather herbs, so its materials are bought", 1, true), "the other aims' tooltips say it")
            t:runs("the cap", row("Alchemy", "aim:cap").func)
            t:ok(PC.Of("Alchemy") == "fast" and row("Alchemy", "buy").gone and not row("Alchemy", "nogather").gone, "chosen with the line under it: bought")
            t:runs("pace", row("Alchemy", "aim:pace").func)
            t:ok(PC.Of("Alchemy") == "fast" and row("Alchemy", "buy").gone, "and still, for another aim")
            t:runs("not now", row("Alchemy", "aim:notnow").func)
            t:ok(PC.Of("Alchemy") == "notnow" and not pr.mustBuy.Alchemy, "Not now: nothing bought or kept")
            -- In professions mode the tick is the mode's.
            local buying
            with(PF, "Picked", function(p) return p == "Cooking" end, function() with(PF, "SetBuy", function(on) buying = on end, function()
                with(PF, "Choice", function() return "asgo" end, function() t:runs("the mode's", row("Cooking", "buy").func) end)
            end) end)
            t:ok(buying == true and PC.Of("Cooking") == "asgo", "professions mode buys; your own choice stays")
            -- The way back to its steps.
            pr.choice.Skinning = "notnow"
            local opened
            with(ns.professions, "Open", function() opened = true end, function() t:runs("no steps", row("Skinning", "nosteps").func) end)
            t:ok(opened, "\"No steps for it\" opens Flow Professions")
            -- Its button's words.
            pr.choice.Alchemy = "asgo"
            t:eq(PC.Short("Alchemy") .. "," .. PC.Short("Cooking") .. "," .. PC.Short("Fishing") .. "," .. PC.Short("Skinning"), "Pace,Carry,Zone,Sold", "on the buttons")
            -- One aim, wherever it's chosen: the goal box's menu, and back.
            local function box(text) for _, it in ipairs(CA.MenuItems("Cooking")) do if it.text == text then return it end end end
            t:runs("in the goal box", box("Push to the cap").func)
            t:ok(row("Cooking", "aim:cap").checked and PC.Short("Cooking") == "Cap", "chosen there, said here")
            t:runs("in the menu", row("Cooking", "aim:notnow").func)
            t:ok(PC.Of("Cooking") == "notnow" and not box("Push to the cap").checked and CA.State(CA.Get("Cooking")) == "Not now", "and the other way round")
            t:runs("in the goal box again", box("Keep pace with my level").func)
            t:ok(PC.Of("Cooking") == "asgo" and #CA.MenuItems("Cooking") == 4, "an aim there brings it back; its menu has its three")
        end) end)
    end) end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "profchoice: fish you sell isn't kept for Cooking, by the rule your bags go by", function(t)
    local PC, D = ns.profChoice, ns.disposition
    local with = ns.tests.With
    local rule = ns:Get("disposition", "professionMaterial")
    local ok, err = keep(function()
        ns.db.prof.choice = { Cooking = "asgo", Fishing = "asgo" }
        with(ns.api, "Skill", function(p) if p == "Cooking" or p == "Fishing" then return 1, 75 end end, function()
        with(ns.profFocus, "On", function() return false end, function()
        with(D, "GuideUses", function() return { { "Cooking", "Test dish" } } end, function() with(D, "OutgrownBy", function() return nil end, function()
            local function verdict(id) return rule.check({ id = id, classID = 7, subclassID = 8 }) end
            t:ok(verdict(6289) and verdict(6289).action == "keep", "a raw fish, kept for Cooking")
            PC.SetSoldFrom("Fishing", "Cooking", true)
            t:eq(verdict(6289), nil, "the tick off: not kept")
            t:ok(verdict(2672) and verdict(2672).action == "keep", "meat still is")
            PC.SetSoldFrom("Fishing", "Cooking", false)
            t:ok(verdict(6289) ~= nil, "on again: kept")
        end) end) end) end)
    end)
    t:ok(ok, "no errors" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: a gathering profession with no steps is unticked in Flow Professions, and ticking it brings them back", function(t)
    local P, PC = ns.professions, ns.profChoice
    if InCombatLockdown() then return end
    local ok, err = keep(function()
        ns.tests.With(ns, "ProfessionPlan", function() return { { name = "Herbalism" }, { name = "Mining" } } end, function()
            ns.db.prof.choice = { Herbalism = "notnow", Mining = "asgo" }
            P:Open()
            local by, f = {}, P._Frame()
            for _, c in ipairs(f.checks) do by[c.name] = c end
            t:ok(not by.Herbalism:GetChecked() and by.Mining:GetChecked(), "no steps: no tick, though it's in your plan")
            by.Herbalism:SetChecked(true)
            t:runs("ticked", by.Herbalism:GetScript("OnClick"), by.Herbalism)
            t:eq(PC.Of("Herbalism"), "asgo", "its steps are back")
            f:Hide()
        end)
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
