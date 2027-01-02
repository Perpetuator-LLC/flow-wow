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
        -- (Six to a letter, a coin as two: the same words fit at every screen and in every font.)
        { W, "Wide", function(_, s) return #(s:gsub("|T.-|t", "mm")) * 6 end }, { W, "Icon", function() return "Interface\\Icons\\INV_Misc_Food_15" end },
        { W, "Paint", function() if f then W.Draw(f) end end },
        { BS, "Gained", function(b) return b.came or 0 end }, { BS, "NameOf", function(id) return id == SPICE and "Hot Spices" or "Water" end },
        { ns.perf, "Later", function(_, fn2) v.later[#v.later + 1] = fn2 end },
        { ns, "Print", function(_, s) v.said[#v.said + 1] = s end },
        { ns.db, "vendorBuy", {} },
        { W, "run", nil }, { W, "picked", nil }, { W, "rest", nil }, { W, "bought", {} }, { W, "last", nil }, { W, "tip", nil },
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
    t:eq(W.Words(p, "Hot Spices", coin)[2], "32 Hot Spices 320c", "shorter, where that doesn't fit: still both")
    p = W.Plan(32, spice(), 20, { money = 100000, free = 1, room = 0, size = 20 })
    t:eq(words(p), "Buy 20 of 32 Hot Spices (bags full): 200c", "one free slot")
    t:eq(W.Words(p, "Hot Spices", coin)[2], "20 of 32 Hot Spices 200c", "and shorter")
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

local RECIPE = 18046
local TENDER = "Recipe: Tender Wolf Steak"
local function recipeStep() return { key = "buy:18046", kind = "merchant", text = "Buy " .. TENDER .. " from a vendor in Tanaris (1.2g)", because = "You're taking Cooking to its cap.",
    buys = { item = RECIPE, name = TENDER, need = 1, price = 12000, from = "vendor", profs = { "Cooking" } } } end
local function waterStep(n) return { key = "buy:159", kind = "merchant", text = "Buy water", title = "Water Pouch Bounty",
    buys = { item = WATER, name = "Spring Water", need = n, from = "vendor" } } end
local function steak(more) return spice({ id = RECIPE, price = 12000, available = more or -1 }) end
local function tip(o, own) local a, b = ns.vendorBuy.TipLines(o, coin, own) return table.concat(a, " | "), table.concat(b, " | ") end

ns:Register("test", "vendor buy: its tooltip says what this click buys, what for, and what the next clicks would", function(t)
    atVendor({ items = { steak() }, goals = { recipeStep() } }, function(W)
        local said, ctrl = tip(W.Look(), true)
        t:eq(said, "This click buys 1 for 12000c. | For your Cooking.", "one thing, under the item's own tooltip")
        t:eq(ctrl, "You're taking Cooking to its cap.", "why: with Ctrl")
        t:ok(tip(W.Look()):find("^This click buys 1 " .. TENDER .. " for 12000c%.") ~= nil, "no tooltip of its own yet: it names the thing")
    end)
    local three = { steak(), spice(), spice({ id = WATER, price = 25, stack = 5 }) }
    atVendor({ items = three, goals = { recipeStep(), step(2), waterStep(12) } }, function(W)
        t:eq((tip(W.Look(), true)), "This click buys 1 for 12000c. | For your Cooking. | Then 2 Hot Spices, 20c, with the next click. | Then 15 Spring Water, 75c. | In all: 12095c.",
            "three things: each with its number and price, which click, and the total")
    end)
    atVendor({ items = three, goals = { recipeStep(), step(3), waterStep(5) }, money = 12020 }, function(W)
        t:eq((tip(W.Look(), true)), "This click buys 1 for 12000c. | For your Cooking. | Then 2 of 3 Hot Spices, 20c (all you can pay), with the next click. | "
            .. "Can't buy 5 Spring Water: not enough money left. | In all: 12020c.", "with what this click leaves of your money")
    end)
    atVendor({ items = { spice() }, goals = { step(32) } }, function(W)
        local said, ctrl = tip(W.Look(), true)
        t:eq(said, "This click buys 32 for 320c. | In 2 purchases: 20, then 12. | For your route.", "more than a stack")
        t:ok(ctrl:find("20 at most", 1, true) ~= nil, "and why in two: with Ctrl")
    end)
    local many = {}
    for i = 1, 8 do many[i] = { id = i, name = "Thing " .. i, need = 1 } end
    atVendor({ items = { spice() } }, function(W)
        for _, x in ipairs(many) do x.it, x.max, x.have = spice({ id = x.id }), 20, { money = 1000, free = 9, size = 20 }; x.plan = W.Plan(1, x.it, 20, x.have) end
        many[1].list = many
        local said, ctrl = tip(many[1], true)
        t:ok(said:find("Thing 4", 1, true) ~= nil and not said:find("Thing 5", 1, true) and said:find("and 4 more | In all: 80c.", 1, true) ~= nil, "eight things: a few of them: " .. said)
        t:ok(ctrl:find("Thing 5", 1, true) ~= nil and ctrl:find("Thing 8", 1, true) ~= nil, "the rest with Ctrl")
    end)
end)

ns:Register("test", "vendor buy: its tooltip says first what's in the way", function(t)
    local function first(v, own) local s atVendor(v, function(W) s = tip(W.Look(), own) end) return s:match("^[^|]*[^| ]") end
    local goals = { recipeStep() }
    t:eq(first({ items = { steak() }, goals = goals, money = 900 }, true), "Not enough money: 1 costs 12000c, you have 900c.", "too little money")
    t:eq(first({ items = { steak() }, goals = goals, money = 900 }), "Not enough money: 1 " .. TENDER .. " costs 12000c, you have 900c.", "and its name when nothing else says it")
    t:eq(first({ items = { steak() }, goals = goals, free = 0 }, true), "Bags full: no room for 1.", "no room")
    t:eq(first({ items = { spice({ available = 0 }) }, goals = { step(3) } }, true), "None left here.", "sold out")
    t:eq(first({ items = { spice() }, goals = { step(32) }, money = 155 }, true), "All you can pay: this click buys 15 of 32 for 150c.", "money for a part")
    atVendor({ items = { steak(0), spice() }, goals = { recipeStep(), step(2) } }, function(W)
        t:eq((tip(W.Look(), true)), "This click buys 2 for 20c. | For your route. | Can't buy 1 " .. TENDER .. ": none left here.", "the first is sold out: the click is for the second, and it says so")
    end)
end)

ns:Register("test", "vendor buy: short of room, the button keeps the item's name before the number, and always the price", function(t)
    local W = ns.vendorBuy
    local rich = { money = 1000000, free = 10, room = 0, size = 20 }
    local wide = function(s) return #s * 6 end
    local function fit(n, name, it, have, room)
        local s, how = W.Fit(W.Words(W.Plan(n, it, 20, have), name, coin), name, room, wide)
        return s .. " / " .. how
    end
    t:eq(fit(1, TENDER, steak(), rich, 288), "Buy 1 " .. TENDER .. ": 12000c / whole", "room for all of it")
    t:eq(fit(1, TENDER, steak(), rich, 200), TENDER .. " 12000c / whole", "less: its name and its price")
    t:eq(fit(1, TENDER, steak(), rich, 170), TENDER .. " 12000c / small", "a little too long: in smaller letters")
    t:eq(fit(1, TENDER, steak(), rich, 130), "Recipe: Ten... 12000c / cut", "too long: the name is cut, never the price")
    t:eq(fit(32, "Hot Spices", spice(), rich, 120), "32 Hot Spices 320c / whole", "a number that fits stays")
    t:eq(fit(32, "Hot Spices", spice(), rich, 95), "Hot Spices 320c / whole", "else the name goes before it")
    t:eq(fit(32, "Hot Spices", spice(), { money = 155, free = 10, size = 20 }, 140), "15 of 32 Hot Spices 150c / small", "a part of it: always how many")
    t:eq(fit(1, TENDER, steak(), { money = 9 }, 160), "Not enough money: Recip... / cut", "what's in the way is never cut")
    t:eq(fit(1, TENDER, steak(), { money = 9 }, 110), "Not enough money / cut", "and stands alone when no name fits")
    t:eq(fit(1, "\195\156\195\156\195\156\195\156\195\156\195\156\195\156\195\156", spice(), rich, 66), "\195\156\195\156... 10c / cut", "never half a letter")
    t:eq((W.Fit({ "a", "b" }, "x", 10, function() return nil end)), "a", "a width the game doesn't say: the whole")
end)

ns:Register("test", "click: vendor buy: pointing at the button shows the item and Flow's lines beside it; narrow or wide", function(t)
    local f = ns.vendorBuy.Build(host())
    local v = { items = { steak(), spice(), spice({ id = WATER }) }, goals = { recipeStep(), step(2), waterStep(4) }, frame = f }
    local function lines()
        local out = {}
        for i = 1, GameTooltip:NumLines() or 0 do
            local fs = _G["GameTooltipTextLeft" .. i]
            out[i] = fs and ns.api.Safe(fs:GetText()) or ""
        end
        return table.concat(out, "\n")
    end
    atVendor(v, function(W)
        local asked, anchor
        swaps({ { ns.buttonTip, "Own", function(tt, s) asked = s.item; tt:AddLine("its own"); return true end }, { W, "Coin", coin },
                { ns, "TipOwn", function(tt) anchor = tt.GetOwner and tt:GetOwner() end }, { ns, "TipsAtGameSpot", function() return true end } }, function()
            local side
            ns.Tip(f.go, "ANCHOR_RIGHT", { SetOwner = function(_, _, a) side = a end })
            t:ok(side == "ANCHOR_RIGHT" or side == "ANCHOR_LEFT", "beside the button, as the vendor's items have theirs, also with tooltips where the game shows them: " .. tostring(side))
            v.total = 14
            W.Paint()
            t:near(f:GetWidth(), W.NARROW, 0.5, "a vendor with pages: between the page buttons")
            t:eq(f.go:GetText(), TENDER .. " 1.2g", "the name and the price")
            t:ok(not f.icon:IsShown(), "its picture goes when the name needs the room")
            t:runs("the mouse over it", f.go:GetScript("OnEnter"), f.go)
            t:ok(asked == RECIPE and anchor == f.go, "the item's own tooltip, on the button")
            local said = lines()
            for _, s in ipairs({ "its own", "This click buys 1 for 12000c.", "Then 2 Hot Spices, 20c, with the next click.", "Then 4 Spring Water, 40c.", "In all: 12060c." }) do
                t:ok(said:find(s, 1, true) ~= nil, "it says: " .. s .. " in " .. said)
            end
            t:ok(W.Lines()[2]:find(TENDER, 1, true) ~= nil, "the diagnostics say it came up: " .. W.Lines()[2])
            -- The game fills an item's tooltip again by itself (Ctrl, an item just loaded): Flow's lines are a part of it.
            local rec = ns.itemTip.Recorder({ GetOwner = function() return f.go end })
            ns:Get("itemTipPart", "vendorButton").write(rec, nil, RECIPE)
            t:ok(#rec.lines == rec.flowTop + 1 and rec.lines[2].text == "This click buys 1 for 12000c.", "the same lines there, the last for Ctrl")
            rec = ns.itemTip.Recorder({ GetOwner = function() return f.go end })
            ns:Get("itemTipPart", "vendorButton").write(rec, nil, SPICE)
            t:eq(#rec.lines, 0, "not on another item's")
            v.total = 3
            W.Paint()
            t:ok(math.abs(f:GetWidth() - W.WIDE) < 0.5 and f.go:GetText():find("^Buy 1 " .. TENDER) ~= nil and f.icon:IsShown(), "no pages: all of it, with its picture: " .. tostring(f.go:GetText()))
            t:near(f.go:GetWidth(), W.WIDE - W.ICON - 3, 0.5, "the picture beside the words")
            f.go:GetScript("OnClick")(f.go, "LeftButton")
            t:eq(table.concat(v.bought, " "), "1x1", "the click buys the first only")
            f.go:GetScript("OnEnter")(f.go)
            t:ok(lines():find("Buying: 0 of 1 are in your bags.", 1, true) ~= nil, "while it buys it says how far: " .. lines())
            v.arrive()
            t:ok(f.offer.id == SPICE and #v.bought == 1, "then the next is offered, not bought")
            t:runs("the mouse leaves", f.go:GetScript("OnLeave"), f.go)
            t:eq(GameTooltip:IsShown(), false, "and the tooltip goes")
        end)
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
