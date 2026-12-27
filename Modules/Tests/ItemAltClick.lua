-- Self-tests for Alt + click on an item in Flow's own windows: its price chart (PriceChart.lua PC.AltClick,
-- 26.52.68). Same harness as Modules/Tests.lua.
--
-- "I alt-click on the things from like the flow auctions sell tab ... and it doesn't work. Now I can go find
-- it in my bags and then alt-click it, and that works. It's just annoying."

local _, ns = ...

-- Stands in for one of Flow's own functions (never a game one) for the length of fn.
local function swap(tbl, key, value, fn)
    local was = rawget(tbl, key)
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = was
    if not ok then error(err, 0) end
end

-- Clicks a region the way the game does, with the keys passed in, and checks what opened.
--   id: the item it shows; own() -> how often its own click ran so far (nil: not asked);
--   opens: its own click opens the chart too
function ns.tests.AltClicks(t, what, region, id, own, opens)
    local PC = ns.priceChart
    if not region then t:ok(false, what .. ": no such row") return end
    local script = region:GetObjectType() == "Button" and "OnClick" or "OnMouseUp"
    local held, on, shown = {}, true, {}
    local function click(button)
        shown = {}
        local before = own and own() or 0
        local ok, err = pcall(region:GetScript(script), region, button or "LeftButton")
        if not ok then t:ok(false, what .. ": the click failed: " .. tostring(err)) end
        return shown[1], (own and own() or 0) - before
    end
    swap(PC, "Show", function(_, item) shown[#shown + 1] = item; return true end, function()
        swap(PC, "ClickOn", function() return on end, function()
            swap(PC, "Held", function() return held.alt or false, held.ctrl or false, held.shift or false end, function()
                held = { alt = true }
                local item, ran = click()
                t:eq(item, id, what .. ": Alt + click opens its price chart")
                t:eq(#shown, 1, what .. ": once")
                t:eq(ran, 0, what .. ": and does nothing else")
                t:ok(PC.WorksOn(region, id), what .. ": its tooltip may say so")
                for _, keys in ipairs({ {}, { shift = true }, { ctrl = true }, { alt = true, shift = true } }) do
                    held = keys
                    item, ran = click()
                    local name = (keys.alt and "Alt + " or "") .. (keys.shift and "Shift + click" or keys.ctrl and "Ctrl + click" or "a plain click")
                    if not opens then t:eq(item, nil, what .. ": " .. name .. " opens no chart") end
                    if own then t:eq(ran, 1, what .. ": " .. name .. " does what it did") end
                end
                held, on = { alt = true }, false
                item, ran = click()
                if not opens then t:eq(item, nil, what .. ": turned off, Alt + click opens nothing") end
                if own then t:eq(ran, 1, what .. ": turned off, it's a click like any other") end
                t:ok(not PC.WorksOn(region, id), what .. ": turned off, its tooltip doesn't promise it")
            end)
        end)
    end)
end

ns:Register("test", "price chart: which click opens it, and which tooltips say so", function(t)
    local PC = ns.priceChart
    t:eq(PC.ItemId(2447), 2447, "a number is its own item")
    t:eq(PC.ItemId("|cffffffff|Hitem:2447::::|h[Peacebloom]|h|r"), 2447, "a link's item")
    t:eq(PC.ItemId(nil), nil, "nothing: none")
    t:eq(PC.IsChartClick(2447, true, false, false, true), 2447, "Alt alone, on an item by its number")
    t:eq(PC.IsChartClick(2447, true, false, true, true), nil, "with Shift too: not ours")
    swap(PC, "ClickOn", function() return true end, function()
        local lit = { flowChartItem = function() return 2447 end, IsEnabled = function() return true end }
        t:ok(PC.WorksOn(lit, 2447), "a row of Flow's")
        t:ok(not PC.WorksOn(lit, 5), "showing another item: no")
        t:eq(PC.ClickHint(lit), PC.HINT_CLICK, "a tooltip of Flow's own words says it")
        t:ok(not PC.WorksOn({ flowChartItem = function() return 2447 end, IsEnabled = function() return false end }, 2447), "a greyed button takes no click")
        t:ok(PC.WorksOn({ GetBagID = function() return 0 end }, 2447), "a bag slot")
        t:ok(PC.WorksOn({ GetParent = function() return { flowChartHook = true } end }, 2447), "a cell in the auction house's own list")
        t:ok(not PC.WorksOn({}, 2447), "an action button, or anything else: not promised")
        t:ok(not PC.WorksOn(nil, 2447), "no owner: no")
    end)
    -- The keys are read as the game has them: none held while a self-test runs, or each a plain yes or no.
    local a, c, s = PC.Held()
    t:ok(type(a) == "boolean" and type(c) == "boolean" and type(s) == "boolean", "Alt, Ctrl, Shift")
end)

ns:Register("test", "click: Alt + click in Flow Auctions opens the item's price chart and never posts or buys", function(t)
    if InCombatLockdown() then return end
    local H, P, T, M = ns.auctionHub, ns.posting, ns.trader, ns.market
    local putBack = H.Keep()
    local ran = 0
    local function count() ran = ran + 1 end
    local function own() return ran end
    local ok, err = pcall(function()
        H:Show("sell"); H:Show("buy"); H:Show("market")
        local r = P._Frame().rows[1]
        local keep = r.row
        r.row = { id = 3356, name = "Kingsblood", count = 5, have = 5, each = 200, quality = 1 }
        swap(P, "PostRow", count, function() swap(P, "ResetRow", count, function() swap(P, "LadderClick", count, function() swap(P, "IconClick", count, function()
            -- (The Post buttons are grey away from an auction house: only a live one's tooltip promises the click.)
            local was = { r.one:IsEnabled(), r.post:IsEnabled() }
            r.one:SetEnabled(true); r.post:SetEnabled(true)
            ns.tests.AltClicks(t, "a Sell row", r, 3356)
            ns.tests.AltClicks(t, "its icon", r.icon, 3356, own)
            ns.tests.AltClicks(t, "Post 1", r.one, 3356, own)
            ns.tests.AltClicks(t, "Post N", r.post, 3356, own)
            ns.tests.AltClicks(t, "its reset button", r.reset, 3356, own)
            ns.tests.AltClicks(t, "Ladder", r.ladder, 3356, own)
            r.one:SetEnabled(was[1] and true or false); r.post:SetEnabled(was[2] and true or false)
        end) end) end) end)
        r.row = keep
        local b = T._Frame().rows[1]
        keep = b.deal
        b.deal = { id = 2447, name = "Peacebloom", kind = "vendor" }
        swap(T, "Click", count, function()
            local was = b.btn:IsEnabled()
            b.btn:SetEnabled(true)
            ns.tests.AltClicks(t, "a Buy row's item", b.hit, 2447)
            ns.tests.AltClicks(t, "its Buy button", b.btn, 2447, own)
            b.btn:SetEnabled(was and true or false)
        end)
        b.deal = keep
        local m = M._Frame().rows[1]
        keep = m.row
        m.row = { id = 765, name = "Silverleaf" }
        swap(M, "RowClick", count, function() ns.tests.AltClicks(t, "a Market row", m, 765, own) end)
        m.row = keep
        -- The bar's own buttons name an item too.
        swap(H, "NextRow", function() return { id = 4234, name = "Heavy Leather" } end, function()
            swap(H, "Click", count, function()
                for name, btn in pairs({ ["Post next"] = H._Frame().postBar, ["Buy next"] = H._Frame().buyBar, ["Buy for my route"] = H._Frame().next }) do
                    local was = btn:IsEnabled()
                    btn:SetEnabled(true)
                    ns.tests.AltClicks(t, name, btn, 4234, own)
                    btn:SetEnabled(was and true or false)
                end
            end)
        end)
    end)
    putBack()
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: Alt + click in Flow Seller opens the item's price chart and never sells or buys back", function(t)
    local V = ns.vendor
    if InCombatLockdown() or not (V and V.Panel) then return end
    local f = V:Panel()
    local ran = 0
    for name, r in pairs({ ["to sell"] = f.propRows[1], ["sold"] = f.soldRows[1] }) do
        local link, act = r.link, r.act
        r.link, r.act = "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r", function() ran = ran + 1 end
        ns.tests.AltClicks(t, "a row " .. name, r, 2589)
        ns.tests.AltClicks(t, "the button of a row " .. name, r.btn, 2589, function() return ran end)
        r.link, r.act = link, act
    end
end)

ns:Register("test", "click: Alt + click in Flow Banker opens the item's price chart; a cell where it means \"sell it again\" keeps that", function(t)
    if InCombatLockdown() then return end
    local B = ns.banker
    local f0 = B.frame
    local shown, view, offset = f0 and f0:IsShown(), B.view, B.offset
    local ran = 0
    local function count() ran = ran + 1; return true end
    local function own() return ran end
    local ok, err = pcall(function()
        B:Show("bank")
        local rb, c = B.frame.rowButtons[1], B.frame.cells[1]
        local id, cid, cell = rb.id, c.id, c.cell
        rb.id = 2447
        swap(B, "RowClick", count, function() ns.tests.AltClicks(t, "a line", rb, 2447, own) end)
        rb.id = id
        swap(B, "CellClick", count, function()
            c.id, c.cell = 2447, nil
            ns.tests.AltClicks(t, "a bank slot", c, 2447, own)
            c.cell = { id = 2447, rule = "consumablePurpose" }
            ns.tests.AltClicks(t, "a thing to put away", c, 2447, own)
            c.cell = { id = 2447, rule = "neverSell" }
            local PC, opened = ns.priceChart, nil
            swap(PC, "Held", function() return true, false, false end, function()
                swap(PC, "Show", function(_, item) opened = item end, function()
                    local before = ran
                    c:GetScript("OnMouseUp")(c, "LeftButton")
                    t:ok(opened == nil and ran == before + 1, "you bought it back: Alt-click lets Flow sell it again, as its tooltip says")
                end)
            end)
            t:ok(not PC.WorksOn(c, 2447), "and no tooltip promises the chart there")
        end)
        c.id, c.cell = cid, cell
        -- Find's lines know their items.
        local filter = B.filter
        swap(B, "Find", function() return { { id = 2447, name = "Peacebloom", bags = 1, bank = 0 } }, true end, function()
            B.filter = "peace"
            local _, lines = B.ViewLines("find")
            t:ok(#lines == 1 and B.lineIds and B.lineIds[1] == 2447, "a line of Find opens its item's chart")
        end)
        B.filter = filter
    end)
    if view then B.view, B.offset = view, offset; pcall(B.Fill, B) end
    if not shown and B.frame then B.frame:Hide() end
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: Alt + click on what a craft makes or needs, or on an item Flow Improvements names, opens its price chart", function(t)
    if InCombatLockdown() then return end
    local ran = 0
    local function count() ran = ran + 1; return true end
    local function own() return ran end
    -- The list under the profession window.
    local H = ns.craftHint
    H.Panel()
    local up = H._UpRow(1)
    local u = up.u
    up.u = { recipe = "Heavy Leather Ball", link = "|cffffffff|Hitem:18662::::|h[Heavy Leather Ball]|h|r" }
    swap(H, "Select", count, function() ns.tests.AltClicks(t, "an upgrade's line", up, 18662, own) end)
    up.u = u
    -- Flow Batch: what the recipe makes.
    local BT = ns.craftBatch
    t:eq(BT.Rows({ Ball = { item = 18662, reagents = { [1] = 1 } } }, function() return 2 end)[1].item, 18662, "a recipe's row knows what it makes")
    BT.Frame()
    local r = BT._Row(1)
    local row = r.row
    r.row = { recipe = "Heavy Leather Ball", item = 18662, count = 1 }
    ns.tests.AltClicks(t, "a Flow Batch row", r, 18662)
    r.row = row
    -- Flow Crafting Plan's shopping list.
    local CP = ns.craftPlan
    local lines, ids = CP.ShopLines({ { id = 2447, need = 3, profs = { "Alchemy" }, why = "no price seen" } }, nil, tostring)
    t:ok(#lines == 2 and ids[1] == nil and ids[2] == 2447, "a line of the shopping list knows its item, the heading none")
    local was = CP._Frame() and CP._Frame():IsShown()
    CP:Show()
    local hit = CP._Frame().hits[1]
    local id = hit.id
    hit.id = 2447
    ns.tests.AltClicks(t, "a shopping list line", hit, 2447, nil, true)
    hit.id = id
    if not was then CP._Frame():Hide() end
    -- Flow Improvements.
    local A = ns.advisor
    local item = { kind = "item", item = { text = "Wear |cff1eff00|Hitem:4234::::|h[Heavy Leather]|h|r" } }
    t:eq(ns.priceChart.ItemId(A.RowItem(item)), 4234, "the item a line names")
    t:eq(A.RowItem({ kind = "item", item = { text = "Train Wrath" } }), nil, "a line with no item: none")
    t:eq(A.RowItem({ kind = "header" }), nil, "a heading: none")
end)
