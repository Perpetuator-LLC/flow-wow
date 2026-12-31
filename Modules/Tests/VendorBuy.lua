-- Self-tests for buying a number of something at a vendor (Items/VendorBuy.lua, 26.53.92). Same harness as Modules/Tests.lua.
--
-- "I needed to buy 32, and I go to type it in, and it just fails. And the problem is that I need to enter 20 and then 12."
--
-- Nothing is ever bought here: Flow's own buying function (W.Buy) and all it asks the game are stood in for.

local _, ns = ...

local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end

local SPICE, WATER = 2692, 159
local coin = function(c) return c .. "c" end
local function spice(more)
    local it = { id = SPICE, price = 10, stack = 1, available = -1 }
    for k, v in pairs(more or {}) do it[k] = v end
    return it
end
local function words(p) return ns.vendorBuy.Words(p, "Hot Spices", coin)[1] end
local function step(need, id, key)
    return { key = key or ("buy:" .. (id or SPICE)), kind = "merchant", text = string.format("Buy %d Hot Spices", need),
             buys = { item = id or SPICE, name = "Hot Spices", need = need, price = 10, from = "vendor" } }
end

-- The button stands in a window of its own that never shows, not in the vendor's.
local function host()
    local h = CreateFrame("Frame", nil, UIParent)
    h:SetSize(336, 444)
    h:SetPoint("CENTER")
    h:Hide()
    return h
end

-- A made-up vendor, and bags that hold what's bought when `v.arrive` is called.
-- v: { items, goals, count = { [id] = n }, money, free, room, closed }; v.bought: { "1x20", ... }; v.later: the timers.
local function atVendor(v, fn)
    local W, BS = ns.vendorBuy, ns.buySteps
    v.count, v.bought, v.later, v.said, v.clock = v.count or {}, {}, {}, {}, 100
    v.money, v.free = v.money or 100000, v.free or 10
    local coming
    function v.arrive(n)
        if not coming then return end
        local id = coming.id
        v.count[id] = (v.count[id] or 0) + (n or coming.n)
        v.money = v.money - (n or coming.n) * coming.each
        coming = nil
        W.Came()
    end
    function v.timers() local l = v.later; v.later = {}; for _, f in ipairs(l) do f() end end
    local f = v.frame
    swaps({
        { W, "Open", function() return not v.closed end }, { W, "Now", function() return v.clock end },
        { W, "Money", function() return v.money end }, { W, "Count", function(id) return v.count[id] or 0 end },
        { W, "Item", function(i) return v.items[i] end }, { W, "Total", function() return v.total or #v.items end },
        { W, "Max", function() return v.max or 20 end }, { W, "Goals", function() return v.goals or {} end },
        { W, "Have", function() return { money = v.money, free = v.free, room = v.room or 0, size = 20 } end },
        { W, "Buy", function(i, n)
            v.bought[#v.bought + 1] = i .. "x" .. n
            coming = { id = v.items[i].id, n = n, each = v.items[i].price / v.items[i].stack }
            if v.onBuy then v.onBuy() end
        end },
        { W, "Paint", function() if f then W.Draw(f) end end },
        { BS, "Gained", function(b) return b.came or 0 end }, { BS, "NameOf", function(id) return id == SPICE and "Hot Spices" or "Water" end },
        { ns.perf, "Later", function(_, fn2) v.later[#v.later + 1] = fn2 end },
        { ns, "Print", function(_, s) v.said[#v.said + 1] = s end },
        { ns.db, "vendorBuy", {} },
        { W, "run", nil }, { W, "picked", nil }, { W, "rest", nil }, { W, "bought", {} }, { W, "last", nil },
    }, function() fn(W) end)
end

ns:Register("test", "vendor buy: 32 of what stacks to 20 is bought as 20, then 12; bundles stay whole", function(t)
    local W = ns.vendorBuy
    local function lots(...) return table.concat(W.Lots(...), " ") end
    t:eq(lots(32, 20, 1), "20 12", "the reported number")
    t:eq(lots(20, 20, 1), "20", "one stack")
    t:eq(lots(45, 20, 1), "20 20 5", "three purchases")
    t:eq(lots(3, 1, 1), "1 1 1", "what doesn't stack: one at a time")
    t:eq(lots(0, 20, 1), "", "none")
    t:eq(lots(32, 20, 5), "20 15", "sold 5 at a time: 35, in whole bundles")
    t:eq(lots(10, 12, 5), "10", "a purchase of whole bundles only")
    t:eq(lots(400, 200, 200), "200 200", "arrows")
    t:eq(lots(5, 1, 5), "5", "a bundle bigger than the most a purchase takes: still a bundle")
    t:eq(W.LotWords({ 20, 12 }), "20, then 12", "in words")
    t:eq(W.LotWords({ 20, 20 }), "2 lots of 20", "the same twice")
    t:eq(W.LotWords({ 20, 20, 20, 12 }), "3 lots of 20, then 12", "many")
end)

ns:Register("test", "vendor buy: your money, your bags and the vendor's stock set the limit, and the button says so before the click", function(t)
    local W = ns.vendorBuy
    local rich = { money = 100000, free = 10, room = 0, size = 20 }
    local p = W.Plan(32, spice(), 20, rich)
    t:ok(p.n == 32 and p.cost == 320 and p.why == nil, "nothing in the way: all of it")
    t:eq(words(p), "Buy 32 Hot Spices: 320c", "its number and its price")
    t:eq(W.Words(p, "Hot Spices", coin)[2], "Buy 32: 320c", "shorter, where that doesn't fit: still both")
    p = W.Plan(32, spice(), 20, { money = 100000, free = 1, room = 0, size = 20 })
    t:eq(words(p), "Buy 20 of 32 Hot Spices (bags full): 200c", "one free slot")
    t:eq(W.Words(p, "Hot Spices", coin)[2], "Buy 20 of 32 (bags full): 200c", "and shorter")
    p = W.Plan(32, spice(), 20, { money = 100000, free = 1, room = 8, size = 20 })
    t:ok(p.n == 28 and #p.lots == 2, "a stack you've begun has room for 8 more")
    p = W.Plan(32, spice(), 20, { money = 100000, free = 0, room = 0, size = 20 })
    t:ok(p.n == 0 and words(p) == "Bags full: 32 Hot Spices", "no room: " .. words(p))
    p = W.Plan(32, spice(), 20, { money = 155, free = 10, room = 0, size = 20 })
    t:ok(p.n == 15 and p.cost == 150 and words(p) == "Buy 15 of 32 Hot Spices (all you can pay): 150c", "money for 15: " .. words(p))
    t:eq(words(W.Plan(32, spice(), 20, { money = 9, free = 10, size = 20 })), "Not enough money: 32 Hot Spices", "money for none")
    p = W.Plan(32, spice({ available = 3 }), 20, rich)
    t:ok(p.n == 3 and words(p) == "Buy 3 of 32 Hot Spices (all they have): 30c", "a small stock: " .. words(p))
    t:eq(words(W.Plan(32, spice({ available = 0 }), 20, rich)), "None left here: 32 Hot Spices", "sold out")
    -- Five at a time, 25c a bundle.
    p = W.Plan(32, spice({ stack = 5, price = 25 }), 20, rich)
    t:ok(p.want == 35 and p.n == 35 and p.cost == 175, "sold 5 at a time: 35, and the price of 35")
    p = W.Plan(32, spice({ stack = 5, price = 25 }), 20, { money = 60, free = 10, size = 20 })
    t:ok(p.n == 10 and p.cost == 50, "money for two bundles")
    p = W.Plan(4, spice({ price = 500000 }), 20, { money = 9000000, free = 10, size = 20 })
    t:ok(p.n == 0 and p.why == "dear", "what the game would ask about first isn't bought in one click")
    t:eq(W.Plan(32, spice(), 20, {}).n, 32, "nothing known of your bags and money: the game says no itself")
    t:eq(words(W.Plan(0, spice(), 20, rich)), "How many?", "an empty box")
end)

ns:Register("test", "vendor buy: plain money only: no tokens, nothing locked, free or dear", function(t)
    local W = ns.vendorBuy
    t:eq(W.Plain(spice()), true, "spices")
    t:eq(W.Plain(spice({ purchasable = true })), true, "you may buy it")
    t:eq(W.Plain(spice({ extended = true })), false, "tokens or other items too")
    t:eq(W.Plain(spice({ purchasable = false })), false, "not yours to buy")
    t:eq(W.Plain(spice({ price = 0 })), false, "no price")
    t:eq(W.Plain(spice({ price = W.HIGH })), false, "the game asks before this one")
    t:eq(W.Plain(nil), false, "nothing there")
end)

ns:Register("test", "vendor buy: what your route still wants, less what came into your bags since", function(t)
    local W, BS = ns.vendorBuy, ns.buySteps
    local ah = { key = "xpbonus:buy:4594", kind = "buy", text = "Buy 9 Rockscale Cod", buys = { item = 4594, name = "Rockscale Cod", need = 9, from = "ah" } }
    local spices = step(32)
    local w = W.Wants({ ah, spices, spices }, function() return 0 end)
    t:ok(#w == 1 and w[1].id == SPICE and w[1].need == 32, "the vendor's step once, not the auction house's")
    w = W.Wants({ spices }, function() return 20 end)
    t:eq(w[1] and w[1].need, 12, "20 bought by hand: 12 more")
    t:eq(#W.Wants({ spices }, function() return 32 end), 0, "all there: nothing")
    w = W.Wants({ step(5), step(3, SPICE, "xpbonus:buy:2692") }, function() return 0 end)
    t:eq(w[1] and w[1].need, 8, "two steps want it: both")
    t:eq(#BS.Merge({ ah, spices }), 1, "the auction list has its own, as before")
    t:eq(BS.Merge({ ah, spices })[1].id, 4594, "and only that")
    -- Counted from when the route took the step in.
    local have = 3
    swaps({ { ns.api, "Count", function() return have end }, { BS, "last", BS.last } }, function()
        local g = step(29)
        t:eq(BS.Gained(g.buys), 0, "a step not on the route yet: nothing to take off")
        BS.Apply({ g })
        have = 23
        t:eq(BS.Gained(g.buys), 20, "20 came since")
        BS.Apply({ g })
        t:eq(BS.Gained(g.buys), 20, "the same step planned again: still counted from the first time")
        have = 1
        t:eq(BS.Gained(g.buys), 0, "used some: never more than the step asked")
    end)
end)

ns:Register("test", "vendor buy: the item's tooltip says 20, then 12 only when one purchase isn't enough", function(t)
    local W = ns.vendorBuy
    t:eq(W.NeedLine(32, 20, 1, false), "Flow needs 32: buy 20, then 12", "no button: how to do it by hand")
    t:ok(W.NeedLine(32, 20, 1, true):find("button below", 1, true) ~= nil, "with the button: it does it")
    t:eq(W.NeedLine(20, 20, 1, true), nil, "one stack: no line (how many stack is under Ctrl)")
    local slot = { GetName = function() return "MerchantItem3ItemButton" end, GetID = function() return 1 end }
    atVendor({ items = { spice() }, goals = { step(32) } }, function()
        t:ok((W.TipFor(slot, SPICE) or ""):find("^Flow needs 32: buy 20, then 12") ~= nil, "on the vendor's item")
        t:eq(W.TipFor({ GetName = function() return "ContainerFrame1Item1" end }, SPICE), nil, "not on the ones in your bags")
        t:eq(W.TipFor(slot, WATER), nil, "nor on what the route doesn't want")
    end)
    atVendor({ items = { spice() }, goals = { step(32) }, closed = true }, function() t:eq(W.TipFor(slot, SPICE), nil, "no vendor: no line") end)
    -- Through the tooltip itself: one line of Flow's, kept without Ctrl.
    local rec = ns.itemTip.Recorder({ GetOwner = function() return slot end })
    atVendor({ items = { spice() }, goals = { step(32) } }, function()
        ns:Get("itemTipPart", "vendorBuy").write(rec, nil, SPICE)
        t:eq(#rec.lines, 1, "the part writes one line")
    end)
end)

ns:Register("test", "click: vendor buy: one click on \"Buy 32 Hot Spices\" buys 20, waits, then 12; a second click buys nothing", function(t)
    local W = ns.vendorBuy
    local f = W.Build(host())
    local v = { items = { spice({ id = WATER }), spice() }, goals = { step(32) }, frame = f }
    atVendor(v, function()
        W.Paint()
        t:ok(f:IsShown() and f.go:GetText():find("^Buy 32") ~= nil and f.go:IsEnabled(), "the button names the number: " .. tostring(f.go:GetText()))
        t:eq(f.box:IsShown(), false, "no box for a step's own number")
        t:eq(#v.bought, 0, "opening the vendor buys nothing")
        t:runs("the click", f.go:GetScript("OnClick"), f.go, "LeftButton")
        t:eq(table.concat(v.bought, " "), "2x20", "the first purchase only")
        t:ok(not f.go:IsEnabled() and f.go:GetText():find("^Buying") ~= nil, "it says it's buying")
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        W.Came()
        t:eq(#v.bought, 1, "a second click, and news of something else: nothing more until the 20 are in your bags")
        v.arrive()
        t:eq(table.concat(v.bought, " "), "2x20 2x12", "then the other 12")
        v.arrive()
        t:ok(W.run == nil and v.count[SPICE] == 32, "all 32 came, and it's over")
        t:eq(#v.said, 0, "the game says what you got: Flow adds nothing")
        t:ok(W.last:find("asked for 32", 1, true) ~= nil and W.last:find("came: 32", 1, true) ~= nil, "the diagnostics' line: " .. tostring(W.last))
        t:eq(f:IsShown(), false, "nothing left to offer")
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        v.timers()
        t:eq(#v.bought, 2, "and no timer buys either")
    end)
    f:Hide()
end)

ns:Register("test", "click: vendor buy: an error, no answer or a closed vendor stops it, and what came is counted", function(t)
    local W = ns.vendorBuy
    local f = W.Build(host())
    local function run(more, fn)
        local v = { items = { spice() }, goals = { step(32) }, frame = f }
        for k, x in pairs(more or {}) do v[k] = x end
        atVendor(v, function() W.Paint(); f.go:GetScript("OnClick")(f.go, "LeftButton"); fn(v) end)
    end
    run(nil, function(v)
        W.Stop("the game said \"Inventory is full.\"")
        v.arrive()
        t:ok(W.run == nil and #v.bought == 1, "an error during the first: the 20 on their way are counted, the 12 aren't bought")
        t:eq(v.said[1], "bought 20 of 32 Hot Spices, then stopped: the game said \"Inventory is full.\"", "and it says so")
    end)
    run(nil, function(v)
        W.Stop("the vendor closed")
        v.timers()
        t:ok(W.run == nil and #v.bought == 1 and v.said[1]:find("^bought 0 of 32") ~= nil, "closed with nothing come: " .. tostring(v.said[1]))
    end)
    run(nil, function(v)
        v.timers()
        t:ok(W.run == nil and v.said[1]:find("didn't answer", 1, true) ~= nil, "no answer: it stops waiting")
    end)
    run(nil, function(v)
        v.count[SPICE] = 20   -- (they came, and no event said so)
        v.timers()
        t:eq(table.concat(v.bought, " "), "1x20 1x12", "all there when it looks: it goes on")
    end)
    run(nil, function(v)
        v.items[1] = spice({ price = 99 })
        v.arrive()
        t:ok(W.run == nil and #v.bought == 1, "another price than the button said: no second purchase")
    end)
    run(nil, function(v)
        v.closed = true
        v.arrive()
        t:ok(W.run == nil and #v.bought == 1, "the vendor closed as the first came: no second")
    end)
    run({ onBuy = function() W.Blocked("Flow", "BuyMerchantItem()") end }, function(v)
        t:ok(W.run == nil and #v.bought == 1 and W.Refused(), "the game refuses Flow the purchase: stopped, and kept")
        W.Paint()
        t:eq(f:IsShown(), false, "no button any more")
    end)
    atVendor({ items = { spice() } }, function()
        W.Blocked("Questie", "BuyMerchantItem()"); W.Blocked("Flow", "CastSpellByName()")
        t:eq(W.Refused(), false, "another add-on's, or another action: not this")
    end)
    f:Hide()
end)

ns:Register("test", "click: vendor buy: never more than the button said", function(t)
    local W = ns.vendorBuy
    local f = W.Build(host())
    local v = { items = { spice() }, goals = { step(32) }, frame = f }
    atVendor(v, function()
        W.Paint()
        v.goals = { step(40) }
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        t:eq(#v.bought, 0, "the number changed under the mouse: nothing bought")
        t:ok(f.go:GetText():find("^Buy 40") ~= nil, "the button says the new one")
        v.items[1] = spice({ price = 11 })
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        t:eq(#v.bought, 0, "nor at another price")
        v.free = 1
        W.Paint()
        t:ok(f.go:GetText():find("20 of 40", 1, true) ~= nil and f.go:GetText():find("bags full", 1, true) ~= nil, "part of it: said before the click: " .. tostring(f.go:GetText()))
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        v.arrive()
        t:eq(table.concat(v.bought, " "), "1x20", "and only that part is bought")
        ns.db.vendorBuy.on = false
        W.Paint()
        t:eq(f:IsShown(), false, "the setting off: no button")
    end)
    f:Hide()
end)

ns:Register("test", "click: vendor buy: Shift-click an item, type 45, one click buys them", function(t)
    local W = ns.vendorBuy
    local f = W.Build(host())
    local v = { items = { spice(), spice({ id = WATER, price = 25, stack = 5 }), spice({ id = 5, extended = true }) }, goals = { step(32) }, frame = f }
    atVendor(v, function()
        W.Pick(3)
        t:eq(W.picked, nil, "what costs tokens gets no box")
        W.Pick(1)
        t:ok(f.box:IsShown() and f.box:GetText() == "32", "what the route wants starts at its number: " .. tostring(f.box:GetText()))
        W.Pick(2)
        t:eq(f.box:GetText(), "20", "anything else at one purchase")
        local typed = f.box:GetScript("OnTextChanged")
        f.box:SetText("45"); typed(f.box, true)
        t:ok(f.offer.id == WATER and f.offer.plan.n == 45 and f.offer.plan.cost == 225, "45, nine bundles of 5")
        f.box:SetText(""); typed(f.box, true)
        t:ok(not f.go:IsEnabled() and f.go:GetText() == "How many?", "empty: nothing to press")
        f.box:SetText("45"); typed(f.box, true)
        t:eq(#v.bought, 0, "typing buys nothing")
        t:runs("Enter", f.box:GetScript("OnEnterPressed"), f.box)
        t:eq(#v.bought, 0, "nor does Enter")
        f.go:GetScript("OnClick")(f.go, "LeftButton")
        v.arrive(); v.arrive(); v.arrive()
        t:eq(table.concat(v.bought, " "), "2x20 2x20 2x5", "the click does")
        t:ok(W.picked == nil and not f.box:IsShown() and f.offer.id == SPICE, "then the route's again")
        t:eq(f.go:IsEnabled(), false, "a quick second click isn't taken for the next thing's")
        v.clock = v.clock + W.REST
        W.Paint()
        t:eq(f.go:IsEnabled(), true, "a second later it is")
        W.Pick(2)
        t:runs("Escape", f.box:GetScript("OnEscapePressed"), f.box)
        t:ok(W.picked == nil and not f.box:IsShown(), "Escape puts the box away")
        ns.tests.AltClicks(t, "the vendor's Buy button", f.go, SPICE)
    end)
    f:Hide()
end)

ns:Register("test", "vendor buy: the game's own vendor functions are left as they are (taint)", function(t)
    for _, name in ipairs({ "BuyMerchantItem", "MerchantFrame", "StackSplitFrame", "GetMerchantItemMaxStack" }) do
        if _G[name] ~= nil and issecurevariable then t:eq((issecurevariable(name)), true, name .. " isn't Flow's") end
    end
    t:ok(type(ns.vendorBuy.Lines()[1]) == "string", "the diagnostics' line")
    t:runs("reading your money and bags", ns.vendorBuy.Have, SPICE)
end)
