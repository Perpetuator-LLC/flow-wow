-- Self-tests for what a step has you buy (Nav/BuySteps.lua, 26.52.30): every step that sends you to the auction
-- house is on Flow Auctions' list, a vendor's never is, and what you've bought already counts on the route too.
-- Same harness as Modules/Tests.lua.
--
-- "flow is telling me to go buy 9 things, I get to the AH in TB and Flow Auctions has no clue what to buy, these
-- things are supposed to be in sync."
--
-- Counts, mailboxes and steps are passed in; the click test stands in for Flow's own functions, never the game's.

local _, ns = ...

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

local COD = 4594
local EFFECT = { pct = 5, secs = 900, on = "kills" }
local PLACE = { { map = 1456, x = 0.4, y = 0.5 } }
-- The reported step, made by its own maker: "Buy 9 Rockscale Cod (Well Fed: ...)", 12c each.
local function codStep(kind)
    local g = ns.xpBonus.BuyGoal({ kind = kind or "buy", buy = { id = COD, name = "Rockscale Cod", price = 12, from = "ah" }, count = 9, cost = kind ~= "mail" and 108 or nil, have = 1 },
        EFFECT, PLACE, nil)
    g.provider = "xpbonus"
    return g
end
-- What you hold that a step's own count doesn't know of. held: { [id] = { bags, bank, mail, coming } }
local function extra(held)
    return function(id, _, quest)
        local p = held[id] or {}
        return (p.mail or 0) + (p.coming or 0) + (quest and p.bank or 0), p
    end
end

ns:Register("test", "buy steps: \"Buy 9 Rockscale Cod\" for Well Fed food is on Flow Auctions' list; the same from a vendor isn't", function(t)
    local T, XB, BS = ns.trader, ns.xpBonus, ns.buySteps
    local g = codStep()
    t:eq(g.key, "xpbonus:buy:4594", "the reported step")
    t:eq(g.kind, "merchant", "its kind stays as it was (the map's icon, the planner)")
    local rows = T.RouteNeeds({ g }, extra({}))
    t:ok(#rows == 1 and rows[1].id == COD and rows[1].qty == 9 and rows[1].name == "Rockscale Cod" and rows[1].kind == "route", "one row: 9 Rockscale Cod")
    t:eq(rows[1] and rows[1].cost, 108, "what they should cost")
    t:eq(rows[1] and rows[1].limit, 12 * T.ROUTE_OVER, "the same price limit as every route purchase")
    t:eq(rows[1] and rows[1].max, 9, "and never more than 9")
    t:eq(#BS.Missing({ g }, rows, {}), 0, "nothing missing from the list")
    local v = XB.BuyGoal({ kind = "buy", buy = { id = COD, name = "Rockscale Cod", price = 12, from = "vendor" }, count = 9, cost = 108, have = 1 }, EFFECT, PLACE, { "A Baker" })
    t:eq(#T.RouteNeeds({ v }, extra({})), 0, "a vendor sells it: not on the auction list, though its kind is \"buy\"")
    t:ok(not BS.LooksBought(v) and #BS.Missing({ v }, {}, {}) == 0, "and that's no mistake to report")
end)

ns:Register("test", "buy steps: what's in your mail counts on the route too: the rest, then the mailbox, then nothing", function(t)
    local T, BS, BN = ns.trader, ns.buySteps, ns.boons
    local function boxes() return PLACE end
    local g = codStep()
    local swap, n = BS.Plan({ g }, extra({}), nil, boxes)
    t:ok(n == 0 and next(swap) == nil, "nothing bought: the step as it is")
    swap = BS.Plan({ g }, extra({ [COD] = { mail = 4 } }), nil, boxes)
    t:ok(swap[1] and swap[1].text:find("^Buy 5 Rockscale Cod") ~= nil and swap[1].cost == 60, "4 in the mail: buy 5 more: " .. tostring(swap[1] and swap[1].text))
    t:ok(g.text:find("^Buy 9 ") ~= nil and g.cost == 108, "the maker's own step isn't changed")
    t:eq(T.RouteNeeds({ swap[1] or g }, extra({ [COD] = { mail = 4 } }))[1].qty, 5, "and Flow Auctions' row says 5 as well")
    -- All nine bought: on their way, or in the mailbox.
    for where, held in pairs({ ["on their way"] = { coming = 9 }, ["in the mailbox"] = { mail = 9 } }) do
        swap = BS.Plan({ g }, extra({ [COD] = held }), nil, boxes)
        local m = swap[1]
        t:ok(m and m.mailbox and m.key == g.key and m.text == "Take 9 Rockscale Cod out of your mailbox", where .. ": the step is the mailbox's, by the same key: " .. tostring(m and m.text))
        t:ok(m and m.cost == nil and m.detour == g.detour and m.optional == g.optional and #m.points == 1, where .. ": it costs nothing and weighs the same")
        local rows, met = T.RouteNeeds({ m or g }, extra({ [COD] = held }))
        t:ok(#rows == 0 and met[1] and met[1].id == COD, where .. ": its row is gone, its need met")
        t:eq(#BS.Missing({ m or g }, rows, met), 0, where .. ": met isn't missing")
        t:ok(m and BS.NoteLines(m)[1]:find("mailbox", 1, true) ~= nil, where .. ": pointing at it says the mailbox")
    end
    swap = BS.Plan({ g }, extra({ [COD] = { mail = 9 } }), nil, function() return {} end)
    t:ok(swap[1] and swap[1].blockedBy ~= nil, "no mailbox known: it waits, and says why")
    t:eq(next((BS.Plan({ g }, extra({ [COD] = { mail = 9 } }), { [g.key] = true }, boxes))), nil, "a step you hid is left alone")
    t:ok(BS.NoteLines(g)[1]:find("Buy for my route", 1, true) ~= nil, "pointing at the buy step says Flow Auctions buys it")

    -- The food's own choice.
    local cod, whisker = { id = COD, name = "Rockscale Cod", price = 12, from = "ah" }, { id = 4593, name = "Bristle Whisker Catfish", price = 10, from = "ah" }
    local function choose(c) c.level, c.max = 23, 60 return BN.FoodChoice(c) end
    local c = choose({ foods = { { id = 1, n = 1 } }, buys = { cod }, mail = { { id = COD, name = "Rockscale Cod", n = 9 } } })
    t:ok(c.kind == "mail" and c.buy.id == COD and c.count == 9, "nine in the mail: enough, once you empty the mailbox")
    local mg = codStep("mail")
    t:ok(BS.Plan({ mg }, extra({ [COD] = { mail = 9 } }), nil, boxes)[1].mailbox, "and its step is the mailbox's")
    t:eq(choose({ foods = { { id = COD, n = 10 } }, buys = { cod } }).kind, "have", "taken out: no step at all")
    c = choose({ foods = { { id = 1, n = 1 } }, buys = { cod, whisker } })
    t:eq(c.buy.id, 4593, "nothing picked before: the cheapest")
    c = choose({ foods = { { id = 1, n = 1 } }, buys = { cod, whisker }, hold = COD })
    t:eq(c.buy.id, COD, "sent for the cod: a couple of copper less doesn't change the dish")
    c = choose({ buys = { cod, { id = 4593, name = "Cheap", price = 2, from = "ah" } }, hold = COD })
    t:eq(c.buy.id, 4593, "much cheaper: it does")
    c = choose({ buys = { cod, { id = 4593, name = "Cheap", price = 2, from = "ah" } }, hold = COD, atHouse = true })
    t:eq(c.buy.id, COD, "but not while you stand at the auction house")
end)

ns:Register("test", "buy steps: one item for two steps is one row with the right total, what you hold counted once", function(t)
    local T, BS, CP, SP = ns.trader, ns.buySteps, ns.craftPlan, ns.skillPlan
    local function coin(c) return c .. "c" end
    local quest = { key = "qbuy:7:1", provider = "questbuy", kind = "buy", item = COD, qty = 3, questLeft = 3, cost = 36, title = "A Quest", text = "Buy 3 Rockscale Cod" }
    local rows = T.RouteNeeds({ codStep(), quest }, extra({}))
    t:ok(#rows == 1 and rows[1].qty == 12 and rows[1].cost == 144, "9 for food and 3 for a quest: buy 12")
    -- One in your bags: each step took it off its own need, and it can only be used once.
    t:eq(T.RouteNeeds({ codStep(), quest }, extra({ [COD] = { bags = 1 } }))[1].qty, 13, "one in your bags, taken off by both: 13")
    t:eq(T.RouteNeeds({ codStep(), quest }, extra({ [COD] = { coming = 4 } }))[1].qty, 8, "four on their way: 8 more")
    local swap = BS.Plan({ codStep(), quest }, extra({ [COD] = { coming = 10 } }), nil, function() return PLACE end)
    t:ok(swap[1] and swap[1].mailbox and swap[2] and swap[2].text:find("^Buy 2 ") ~= nil, "ten on their way: the first step's are all there, the second buys 2: " .. tostring(swap[2] and swap[2].text))
    -- The skill plan and the crafting plan count the same shortfall.
    local craft = CP.BuyGoals({ { id = 2592, need = 8, price = 100, cost = 800, profs = { "First Aid" } } }, PLACE, function() return "Wool Cloth" end, coin)[1]
    local plan = { key = "need:2592", kind = "buy", text = "Buy 6 Wool Cloth", buys = SP.AuctionBuys(2592, "Wool Cloth", 6, 100, coin) }
    rows = T.RouteNeeds({ craft, plan }, extra({}))
    t:ok(#rows == 1 and rows[1].qty == 8, "the two crafting plans short of the same cloth: 8, not 14")
    t:eq(craft.text, "Buy 8 Wool Cloth at the auction house (about 800c)", "the crafting plan's step reads as before")
    t:ok(CP.BagsMoved({ { item = 1, bagsAt = 0 } }, function() return 5 end) and not CP.BagsMoved({ { item = 1, bagsAt = 5 } }, function() return 5 end),
        "its kept steps are made again once your bags change")
    t:eq(T.NeedWords({ { qty = 9, name = "A" }, { qty = 1, name = "B" }, { qty = 2, name = "C" } }, 2), "9 A, 1 B and 1 more", "the list in words")
    t:ok(T.OpenFilter("vendor", 2) == "all" and T.OpenFilter("vendor", 0) == "vendor" and T.OpenFilter("route", 1) == "route", "a filter that would hide them is taken off as the auction house opens")
end)

ns:Register("test", "buy steps: a quest's bought material sends you to the mailbox", function(t)
    local BS = ns.buySteps
    local quests = { { id = 6128, title = "Gathering the Cure", level = 10, objectives = { { i = 1, itemId = 2449, name = "Earthroot", left = 5 }, { i = 2, itemId = 765, name = "Silverleaf", left = 0 } } } }
    local g = BS.QuestMail(quests, function() return 7 end, PLACE)
    t:ok(#g == 1 and g[1].text == "Take 5 Earthroot out of your mailbox: Gathering the Cure", "five of the seven in the mail: " .. tostring(g[1] and g[1].text))
    t:ok(g[1] and g[1].mailbox and g[1].optional and g[1].detour == BS.QUEST_DETOUR, "only when a mailbox is near enough")
    t:eq(#BS.QuestMail(quests, function() return 0 end, PLACE), 0, "none in the mail: no step")
    local T = ns:Get("trackFor", "mailbox")
    t:ok(T.match(g[1]) and T.match({ key = "xpbonus:buy:1", mailbox = true }), "the minimap shows mailboxes for it")
    local A = ns:Get("trackFor", "auctioneer")
    t:ok(A.match(codStep()) and not A.match({ key = "xpbonus:buy:1", mailbox = true }), "and auctioneers for a step that buys there")
end)

ns:Register("test", "buy steps: letters emptied just before the mailbox closes are known by your bags", function(t)
    local BL = ns.buyLog
    t:eq(BL.TookOf(1, 10, 9), 9, "nine more in your bags: the nine came out")
    t:eq(BL.TookOf(1, 1, 9), 0, "no more in your bags: still in the mailbox")
    t:eq(BL.TookOf(0, 20, 9), 9, "never more than were in it")
    t:ok(BL.Arrived({ n = 9, box = 0, bags = 1 }, 0, 10), "bought nine, all in your bags: arrived")
    t:ok(BL.Arrived({ n = 9, box = 0, bags = 1 }, 5, 5), "some in the box, some in your bags: arrived")
    t:ok(not BL.Arrived({ n = 9, box = 0, bags = 1 }, 0, 1), "neither: on their way")
end)

-- Every maker, as it stands for you now: a new one that buys something without saying so fails here.
ns:Register("test", "buy steps: every step Flow makes that buys something says what, how many and where", function(t)
    local BS, SP = ns.buySteps, ns.skillPlan
    local list = {}
    for key, provider in ns:Each("navGoal") do ns.nav._gatherFrom(key, provider, list) end
    for _, prof in ipairs({ "Mining", "Fishing", "Blacksmithing" }) do
        for _, make in ipairs({ "ToolGoal", "LureGoal" }) do
            local ok, g = pcall(SP[make], SP, prof)
            if ok and type(g) == "table" then g.provider = "skillplan"; list[#list + 1] = g end
        end
    end
    list[#list + 1] = codStep()
    for _, g in ipairs(ns.questBuy.Steps({ { id = 7, title = "A Quest", objectives = { { i = 1, itemId = COD, name = "Rockscale Cod", left = 4 } } } },
        function() return 12 end, PLACE, function(n, name) return "Buy " .. n .. " " .. name end, tostring)) do list[#list + 1] = g end
    local buys, ah = 0, {}
    for _, g in ipairs(list) do
        t:ok(not BS.LooksBought(g), "says what it buys: " .. tostring(g.provider) .. " " .. tostring(g.key) .. " \"" .. tostring(g.text) .. "\"")
        local f = BS.FieldOf(g)
        if f then
            buys = buys + 1
            t:ok((f.from == "ah" or f.from == "vendor") and (tonumber(f.need) or 0) > 0 and type(f.name) == "string", tostring(g.key) .. ": where, how many, its name")
            if f.from == "ah" then ah[#ah + 1] = g; t:ok(type(f.words) == "function", tostring(g.key) .. ": its words for fewer") end
        end
    end
    t:ok(buys >= 2, "the makers were looked at")
    local ok, rows, met = pcall(ns.trader.RouteNeeds, ah, ns.trader.ExtraOf)
    t:ok(ok and #BS.Missing(ah, rows, met) == 0, "each of the auction house's has a row, or you hold enough")
    -- And what the check looks for.
    t:ok(BS.LooksBought({ key = "new:1", kind = "buy" }) and BS.LooksBought({ key = "new:2", kind = "merchant", text = "Buy 3 Things" }), "a maker that forgot is caught")
    t:ok(not BS.LooksBought({ key = "862:1", kind = "collect", text = "Buy a drink for the captain" }), "a quest's own objective isn't")
    t:eq(#BS.Missing({ codStep() }, {}, {}), 1, "a step with no row is named when the auction house opens")
    local okL, lines = pcall(BS.Lines)
    t:ok(okL and #lines >= 3, "its diagnostics lines are made: " .. tostring(okL and #lines or lines))
end)

-- (26.52.36) With anything to buy for the route, the page's own words failed (T.FilterRows' second answer was taken for
-- how many to name), so it stopped drawing: the click test below was the first to say so.
ns:Register("test", "buy steps: the Buy page draws with something to buy for the route, and names it", function(t)
    local H, T = ns.auctionHub, ns.trader
    local row = T.RouteNeeds({ codStep() }, extra({}))[1]
    local deal = { kind = "vendor", id = 7001, name = "A test's deal", qty = 1, count = 1, cost = 10, limit = 20, gain = 10 }
    local words = T.NeedWords((T.FilterRows({ row, deal }, "route")))
    t:eq(words, "9 Rockscale Cod", "pure: the route's rows alone, in words")
    if InCombatLockdown() or T.IsOpen() then return end
    local putBack = H.Keep()
    local job = T.job
    T.job = nil
    swaps({
        { ns.buySteps, "Goals", function() return { codStep() } end },
        { T, "ExtraOf", function(id) return extra({})(id) end },
        { T, "Rows", function() return { row } end },
        { T, "Filter", function() return "all" end },
    }, function()
        local okS, errS = pcall(H.Show, H, "buy")
        t:ok(okS, "the Buy view opens: " .. tostring(errS))
        local f = T.frame
        t:ok(f ~= nil, "its page is there")
        if not f then return end
        local ok, err = pcall(T.Fill, T)
        t:ok(ok, "it draws: " .. tostring(err))
        t:ok(tostring(f.note:GetText()):find("buy 9 Rockscale Cod here", 1, true) ~= nil, "its line names it: " .. tostring(f.note:GetText()))
        t:ok(f.rows[1]:IsShown() and f.rows[1].deal == row, "and its row is on the page")
    end)
    T.job = job
    putBack()
end)

ns:Register("test", "click: buy steps: at the auction house, Buy for my route names the 9 Rockscale Cod and buys no more", function(t)
    local H, T, P = ns.auctionHub, ns.trader, ns.posting
    if InCombatLockdown() or T.IsOpen() then return end   -- (at an auction house a press would really buy)
    local putBack = H.Keep()
    local job = T.job
    T.job = nil
    local held, searched, quotes = {}, {}, {}
    swaps({
        { ns.buySteps, "Goals", function() return { codStep() } end },
        { T, "ExtraOf", function(id) return extra(held)(id) end },
        { T, "IsOpen", function() return true end },
        { T, "Has", function() return { search = true, commodity = true, item = true } end },
        { T, "SlotReady", function() return true end },
        { T, "Search", function(id) searched[#searched + 1] = id return true, "first in line" end },
        { T, "Quote", function(id, qty) quotes[#quotes + 1] = { id, qty } return true end },
        { T, "CancelQuote", function() end },
        { P, "AtHouse", function() return true end },
    }, function()
        local okS = pcall(H.Show, H, "sum")
        local f = H._Frame()
        t:ok(okS and f and f.next:IsShown(), "the Summary shows its Buy for my route")
        if not f then return end
        pcall(H.PaintButtons)
        local words = tostring(f.next:GetText())
        t:ok(f.next:IsEnabled() and words:find("^Buy 9 ") ~= nil, "it can be pressed and says how many: " .. words)
        t:ok(tostring(f.lines[3]:GetText()):find("9 Rockscale Cod", 1, true) ~= nil, "the Summary names it: " .. tostring(f.lines[3]:GetText()))
        local okC, err = pcall(f.next:GetScript("OnClick"), f.next)
        t:ok(okC, "a press runs: " .. tostring(err))
        t:eq(searched[1], COD, "and looks the cod up (searched: " .. table.concat(searched, ", ") .. "; it says: " .. tostring(f.status:GetText()) .. ")")
        t:eq(T.job and T.job.max, 9, "for nine at most")
        local okR, errR = pcall(T._Results, { { unit = 1, qty = 40 } }, true)
        t:ok(okR, "the answer is read: " .. tostring(errR))
        okC, err = pcall(f.next:GetScript("OnClick"), f.next)
        t:ok(okC, "the next press runs: " .. tostring(err))
        t:ok(quotes[1] and quotes[1][1] == COD and quotes[1][2] == 9, "the next press asks the price of nine; paying is another press")
        -- Bought: the row goes at once.
        T.job, held[COD] = nil, { coming = 9 }
        pcall(H.PaintButtons)
        t:ok(tostring(f.next:GetText()):find("(none)", 1, true) ~= nil and not f.next:IsEnabled(), "nine on their way: nothing left to buy: " .. tostring(f.next:GetText()))
    end)
    T.job = job
    putBack()
end)
