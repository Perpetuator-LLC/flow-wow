-- Flow Banker's Deposit and Withdraw say what their buttons move, on one choice for both; your sell and keep choices are a
-- page of their own; a tooltip follows a click (26.53.76: Items/BankMoves.lua, ns.TipAgain).

local _, ns = ...
local with = ns.tests.With

local LINEN, WATER, SILK, PEARL = 2589, 159, 4306, 5498   -- (things the game always knows)
local NAMES = { [LINEN] = "Linen Cloth", [WATER] = "Refreshing Spring Water", [SILK] = "Silk Cloth", [PEARL] = "Small Lustrous Pearl" }
local function nameOf(id) return NAMES[id] end

local function standIn(stands, fn)
    local function go(i)
        if not stands[i] then return fn() end
        with(stands[i][1], stands[i][2], stands[i][3], function() go(i + 1) end)
    end
    go(1)
end
local function nothing() return {} end
-- A bank of ours: 40 linen Flow would sell, 5 water it keeps, a pearl for the auction house. Your own window, choices and
-- moves are put aside. bags: Flow's rows of what you carry. auction: is there an auction house near?
local function ourBank(bags, auction, fn)
    local B, D = ns.banker, ns.disposition
    local verdicts = {
        [LINEN] = { action = "sell", reason = "your First Aid is past it", item = { classID = 7, name = NAMES[LINEN] } },
        [WATER] = { action = "keep", reason = "you drink it", item = { classID = 0, name = NAMES[WATER] } },
        [PEARL] = { action = "ah", reason = "worth more at auction", item = { classID = 7, name = NAMES[PEARL] } },
    }
    local f0 = B.frame
    local shown, view, offset, all, order = f0 and f0:IsShown(), B.view, B.offset, B.allRules, B.order
    local ok, err
    standIn({ { ns.db, "bank", { items = { [LINEN] = 40, [WATER] = 5, [PEARL] = 1 }, seenAt = time() } }, { ns.db.banker, "rules", {} }, { B, "moved", {} },
              { D, "DecideId", function(_, id) return verdicts[id] end }, { D, "Inventory", function() return bags end },
              { B, "RouteFetch", function() return {}, {} end }, { B, "ProfFetch", nothing }, { B, "Needed", nothing },
              { ns.questBags, "NeededHere", function() return nil end }, { ns.questBags, "Waits", nothing },
              { B, "AuctionNearMe", function() return auction end }, { B, "AtBank", function() return true end },
              { B, "BankFree", function() return 10 end }, { ns.export, "BagsFree", function() return 10 end },
              { B, "PutSlots", function(list) local out = {} for i, r in ipairs(list or {}) do out[i] = { 0, i, r.id, r.count } end return out end },
              { B, "BankSlotsOut", function(rows) local out = {} for i, r in ipairs(rows or {}) do out[i] = { 5, i, r.id, r.count } end return out end },
            }, function() ok, err = pcall(fn, B) end)
    B.view, B.offset, B.allRules, B.order = view, offset, all, order
    B._TakeOutReset()   -- (worked out from ours: asked again when next wanted)
    GameTooltip:Hide()
    if B.frame then if shown then B:Fill() else B.frame:Hide() end end
    return ok, err
end
local function cellOf(B, id)
    for _, c in ipairs(B.frame.cells) do if c:IsShown() and c.id == id then return c end end
end
local function click(c, button) c:GetScript("OnMouseUp")(c, button or "LeftButton") end
local function tipText()
    local out = {}
    for i = 1, GameTooltip:NumLines() or 0 do
        local l = _G["GameTooltipTextLeft" .. i]
        out[#out + 1] = l and l:GetText() or ""
    end
    return table.concat(out, "\n")
end

-------------------------------------------------------------------------------
-- What the grids say
-------------------------------------------------------------------------------
ns:Register("test", "banker: Withdraw's grid is all of your bank, what comes out first, each saying where and why", function(t)
    local B = ns.banker
    local take = { { id = LINEN, name = "Linen Cloth", count = 40, action = "sell", reason = "your First Aid is past it" },
                   { id = SILK, name = "Silk Cloth", count = 26, take = 26, action = "prof", reason = "for your First Aid plan" } }
    local cells = B.OutCells({ [WATER] = 5, [LINEN] = 40, [SILK] = 60, [PEARL] = 1 }, take, { [PEARL] = "it's for the auction house, and none is near this bank" }, { [WATER] = "bank" }, nameOf)
    t:eq(#cells, 4, "everything in it, not only what moves")
    t:ok(cells[1].id == LINEN and cells[2].id == SILK and B.Green(cells[1]) and B.Green(cells[2]), "what comes out first, by name")
    t:ok(not B.Green(cells[3]) and not B.Green(cells[4]), "then what stays")
    t:eq(B.CellTip(cells[1])[1].text, "Comes out to your bags: to sell at a vendor.", "to sell")
    t:eq(B.CellTip(cells[1])[2].text, "Why: your First Aid is past it.", "and why")
    t:eq(B.CellTip(cells[2])[1].text, "Comes out to your bags: 26 of 60, for your First Aid plan.", "part of it: how many")
    local pearl, water = cells[4], cells[3]
    t:eq(pearl.id, PEARL, "(the pearl)")
    t:eq(B.CellTip(pearl)[1].text, "Stays in the bank: it's for the auction house, and none is near this bank.", "held back: shown, with the reason")
    t:eq(B.CellTip(water)[1].text, "Stays in the bank: your choice.", "your own choice says so")
    for _, c in ipairs(cells) do t:ok(#B.CellTip(c) <= 3, c.name .. ": three lines at most") end
    t:eq((B.StayWords({ action = "sell", item = { classID = 4 } })), "gear and quest items come out only when you say so", "gear waits for you")
    t:eq(select(2, B.StayWords({ action = "keep", reason = "for Cooking", item = { classID = 7 } })), "for Cooking", "what Flow keeps says for what")
    t:eq((B.StayWords(nil)), "nothing needs it now", "not loaded: no error")
end)

ns:Register("test", "banker: Deposit's grid is green for just what its button moves", function(t)
    local B = ns.banker
    local cells = B.AgreePut({ { id = 1, name = "Cloth", count = 20, bank = true, why = "kept for later" }, { id = 2, name = "Bread", count = 60, bank = false, why = "you carry it" },
                               { id = 3, name = "Axe", count = 1, bank = false, why = "you carry it" }, { id = 4, name = "Silk", count = 9, bank = true, why = "kept for later" } },
        { { id = 1, count = 20, reason = "x" }, { id = 2, count = 40, spare = true, reason = B.SPARE_WHY } })
    local by = {}
    for _, c in ipairs(cells) do by[c.id] = c end
    t:ok(by[2].bank and by[2].count == 40 and by[2].of == 60, "spare stacks go: green, with how many")
    t:ok(B.CellTip(by[2])[1].text:find("40 of 60", 1, true) ~= nil, "its tooltip too")
    t:ok(not by[4].bank and by[4].why:find("just took it out", 1, true) ~= nil, "what Flow just took out isn't put back, and says so")
    t:ok(by[1].bank and not by[1].of and not by[3].bank, "the others as they were")
    t:ok(cells[1].bank and cells[2].bank and not cells[3].bank, "what goes first")
end)

ns:Register("test", "banker: one choice for Deposit and Withdraw: what you carry comes out, and isn't put back", function(t)
    local B = ns.banker
    local keep = function() return { action = "keep", rule = "professionMaterial", reason = "for Cooking", item = { classID = 7, name = "Silk Cloth" } } end
    t:eq(#B.TakeOutRows({ [SILK] = 60 }, keep, {}), 0, "Flow keeps it there")
    local rows = B.TakeOutRows({ [SILK] = 60 }, keep, { [SILK] = "carry" })
    t:ok(#rows == 1 and rows[1].action == "carry" and rows[1].count == 60 and not rows[1].take, "you chose to carry it: all of it comes out")
    t:ok(B.UrgentOut(rows)[SILK] and B.TakeUrgent(rows), "and may take your last free slot, as what a step needs")
    t:eq(#B.Bought(rows), 0, "no reason to send you to a bank")
    t:ok(not B.Banks({ id = SILK, action = "keep", rule = "professionMaterial", kind = "Trade Goods" }, {}, { [SILK] = "carry" }), "Deposit leaves it with you")
    t:eq(#B.TakeOutRows({ [SILK] = 60 }, keep, { [SILK] = "bank" }), 0, "'bank it' keeps it there")
    local held = {}
    B.HeldBack({ { id = 1 }, { id = 2 } }, { { id = 2 } }, "why", held)
    t:ok(held[1] == "why" and held[2] == nil, "what's held back says why")
    local cells = B.RuleCells({ [SILK] = "carry", [WATER] = "bank" }, nameOf, "bank")
    for _, c in ipairs(cells) do t:eq(B.Green(c), c.id == SILK, c.name .. ": the overrides on Withdraw, by the same choices") end
end)

-------------------------------------------------------------------------------
-- What goes now
-------------------------------------------------------------------------------
ns:Register("test", "banker: a button says how many stacks go now, and grey, why not", function(t)
    local B = ns.banker
    local words, on = B.Button("take", { green = 4, n = 4 }, true)
    local tip
    t:ok(words == "Withdraw 4" and on, "Withdraw 4")
    words, on, tip = B.Button("put", { green = 6, n = 2 }, true)
    t:ok(words == "Deposit 2" and on and tip[2]:find("4 more when there's room", 1, true) ~= nil, "fewer fit: the number is what goes now: " .. tostring(tip[2]))
    words, on, tip = B.Button("take", { green = 0, n = 0 }, true)
    t:ok(words == "Withdraw" and not on and tip[2] == "Nothing to take out.", "nothing: off, and it says so")
    words, on, tip = B.Button("take", { green = 3, n = 0 }, true)
    t:ok(words == "Withdraw" and not on and tip[2]:find("No room in your bags", 1, true) ~= nil, "no room: off, and it says so")
    _, on, tip = B.Button("put", { green = 3, n = 0 }, true)
    t:ok(not on and tip[2]:find("Your bank is full", 1, true) ~= nil, "a full bank: the same")
    words, on = B.Button("put", { green = 3, n = 3 }, false)
    t:ok(words == "At a bank" and not on, "away from a bank: where it works")
    words, on = B.Button("all", { put = { green = 1, n = 1 }, take = { green = 0, n = 0 }, first = "put" }, true)
    t:ok(words == "Move all" and on, "Move all: one way is enough")
    t:ok(not select(2, B.Button("all", { put = { green = 0, n = 0 }, take = { green = 0, n = 0 } }, true)), "nothing either way: off")
    t:ok(select(2, B.Button("all", { put = { green = 2, n = 0 }, take = { green = 2, n = 0 }, first = "swap" }, true)), "both full: it swaps")
    t:eq(B.StartWith(0, 0, { green = 2, n = 0 }, { green = 2, n = 0 }), "swap", "both full, things both ways: a swap")
    t:eq(B.StartWith(0, 0, { green = 2, n = 1 }, { green = 2, n = 0 }), "put", "a stack in the bank has room for one: that first")
    t:eq(B.StartWith(4, 0, { green = 2, n = 0 }, { green = 2, n = 2 }), "take", "the bank full: take out first")
end)

ns:Register("test", "banker: what fits in the bank counts its free slots and the room on stacks already there", function(t)
    local B = ns.banker
    local room = B.StackRoom({ { LINEN, 15 }, false, { LINEN, 20 }, { WATER, 3 } }, function(id) return id == LINEN and 20 or nil end)
    t:ok(room[LINEN] == 5 and room[WATER] == nil, "5 more linen; a stack size not known: none")
    local slots = { { 0, 1, LINEN, 5 }, { 0, 2, LINEN, 20 }, { 0, 3, WATER, 5 } }
    t:eq(#B.FitIn(slots, 0, room), 1, "a full bank: only what tops up a stack")
    t:eq(#B.FitIn(slots, 1, room), 2, "one free slot: one more")
    t:eq(#B.FitIn(slots, nil, room), 3, "not known: all (the game refuses what doesn't fit)")
    t:eq(room[LINEN], 5, "the count of room is left as it was")
end)

ns:Register("test", "banker: the words above a grid say green goes and grey stays, in two lines", function(t)
    local B = ns.banker
    local note = B.GridNote("take", 6, 2, true, "just now", true)
    t:ok(note:find("Only the green ones come out: 6 stacks, room for 2 now", 1, true) ~= nil, note)
    t:ok(B.GridNote("put", 6, 6, true):find("Only the green ones go in: 6 stacks. Grey stays with you", 1, true) ~= nil, "all fit: no word of room")
    for _, way in ipairs({ "put", "take" }) do
        for _, n in ipairs({ 0, 26 }) do
            for _, at in ipairs({ true, false }) do
                local s = B.GridNote(way, n, 0, at, "25 min ago", true)
                t:ok(#s <= 125, string.format("%s, %d, %s: %d letters", way, n, tostring(at), #s))
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- Clicks
-------------------------------------------------------------------------------
ns:Register("test", "click: a thing on Withdraw switches with a click, and its tooltip, its place and the button follow", function(t)
    if InCombatLockdown() then return end
    local ok, err = ourBank({}, true, function(B)
        B:Show("out")
        local f = B.frame
        t:eq(f.go:GetText(), "Withdraw 2", "the linen and the pearl")
        local c = cellOf(B, WATER)
        t:ok(c and not B.Green(c.cell), "the water stays")
        if not c then return end
        with(c, "IsMouseOver", function() return true end, function()
            c:GetScript("OnEnter")(c)
            t:ok(tipText():find("Stays in the bank", 1, true) ~= nil, "its tooltip says so")
            click(c)
            t:eq(B.Rules()[WATER], "carry", "a click: it comes out")
            t:ok(c.id == WATER and B.Green(c.cell), "the same cell, green now")
            t:ok(tipText():find("Comes out to your bags: your choice", 1, true) ~= nil, "its tooltip says so at once: " .. tipText())
            t:eq(f.go:GetText(), "Withdraw 3", "and the button")
            click(c)
            t:ok(B.Rules()[WATER] == "bank" and not B.Green(c.cell), "a second click, on the same thing: it stays")
            click(c, "RightButton")
            t:eq(B.Rules()[WATER], nil, "a right-click: Flow's choice")
        end)
        t:ok(not B:CellClick(c, "LeftButton", false, true) and not B:CellClick(c, "LeftButton", true, false) and B.Rules()[WATER] == nil, "Shift and Alt change nothing here")
        t:eq(B.CellChart(c), WATER, "(Alt + click is its price chart)")
        local stayed = cellOf(B, LINEN)
        click(stayed)
        t:ok(B.Rules()[LINEN] == "bank" and f.go:GetText() == "Withdraw 1", "one Flow takes out: left in the bank")
    end)
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: Deposit's grid and button follow a click, tooltip too; the choice holds on Withdraw", function(t)
    if InCombatLockdown() then return end
    local bags = { { id = SILK, name = "Silk Cloth", action = "keep", rule = "professionMaterial", reason = "for First Aid", kind = "Trade Goods: Cloth", count = 20, stacks = 1, sell = 5, quality = 1 },
                   { id = WATER, name = NAMES[WATER], action = "keep", reason = "you drink it", kind = "Consumable", count = 5, stacks = 1, sell = 1, quality = 1 } }
    local ok, err = ourBank(bags, true, function(B)
        B:Show("put")
        t:eq(B.frame.go:GetText(), "Deposit 1", "the silk")
        local c = cellOf(B, WATER)
        if not c then t:ok(false, "the water is there") return end
        with(c, "IsMouseOver", function() return true end, function()
            c:GetScript("OnEnter")(c)
            click(c)
            t:ok(tipText():find("Goes to the bank: your choice", 1, true) ~= nil, "a click: its tooltip says so at once: " .. tipText())
            t:eq(B.frame.go:GetText(), "Deposit 2", "and the button")
        end)
        B:Show("out")
        t:ok(not B.Green(cellOf(B, WATER).cell) and cellOf(B, WATER).cell.mine == "bank", "on Withdraw it stays in, by the same choice")
        click(cellOf(B, WATER))
        B:Show("put")
        t:ok(not B.Green(cellOf(B, WATER).cell) and B.frame.go:GetText() == "Deposit 1", "taken out there: Deposit leaves it with you")
        local sold
        with(ns.disposition, "SetChoice", function(id, what) sold = id .. " " .. tostring(what) return true end, function()
            t:ok(B:CellClick({ cell = cellOf(B, WATER).cell, quiet = true }, "LeftButton", false, true), "Shift + click")
        end)
        t:eq(sold, WATER .. " sell", "still sells it")
    end)
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "banker: no auction house near: what's for it stays on Withdraw, grey, with the reason", function(t)
    if InCombatLockdown() then return end
    local ok, err = ourBank({}, false, function(B)
        B:Show("out")
        local c = cellOf(B, PEARL)
        t:ok(c and not B.Green(c.cell), "shown, grey")
        t:ok(c and B.CellTip(c.cell)[1].text:find("none is near this bank", 1, true) ~= nil, "and why")
        t:eq(B.frame.go:GetText(), "Withdraw 1", "the button counts the linen alone")
    end)
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: Summary's Deposit, Withdraw and Move all fit beside Swap bag, and each does its own", function(t)
    if InCombatLockdown() then return end
    local ok, err = ourBank({}, true, function(B)
        with(ns.bankBags, "Swaps", nothing, function()
            B:Show("sum")
            local f = B.frame
            t:ok(f.put:IsShown() and f.take:IsShown() and f.both:IsShown() and not f.go:IsShown(), "three buttons")
            t:ok(f.put:GetText() == "Deposit" and not f.put:IsEnabled(), "nothing to put away: off")
            f.put:GetScript("OnEnter")(f.put)
            t:ok(tipText():find("Nothing to put away", 1, true) ~= nil, "and pointing at it says why")
            t:ok(f.take:GetText() == "Withdraw 2" and f.take:IsEnabled() and f.both:IsEnabled(), "two stacks to take out")
            t:ok(10 + f.bag:GetWidth() + 4 + f.put:GetWidth() + 4 + f.take:GetWidth() + 4 + f.both:GetWidth() + 10 <= f:GetWidth() + 0.5, "with Swap bag they fit the window")
            local did = {}
            for key, name in pairs({ put = "Deposit", take = "Withdraw", both = "Both" }) do
                with(B, name, function() did[#did + 1] = name end, function() f[key]:GetScript("OnClick")(f[key]) end)
                t:eq(did[#did], name, key .. ": its click")
            end
            B:Show("out")
            t:ok(not f.put:IsShown() and not f.take:IsShown() and not f.both:IsShown() and not f.bag:IsShown(), "only on the Summary")
        end)
    end)
    t:ok(ok, "it runs: " .. tostring(err))
end)

-------------------------------------------------------------------------------
-- Your sell and keep choices
-------------------------------------------------------------------------------
ns:Register("test", "banker: your sell and keep choices are listed under a heading, then what Flow sells", function(t)
    local B = ns.banker
    local mine = B.ChoiceRows({ [1] = "sell", [2] = "keep", [3] = "destroy" }, { [4] = true }, function(id) return "Thing " .. id end)
    t:eq(#mine, 4, "to sell, to keep, marked to destroy, bought back")
    local bags = { { id = 1, name = "Thing 1", action = "sell", mine = true }, { id = 9, name = "Fang", count = 3, action = "sell", reason = "junk" }, { id = 2, name = "Thing 2", kept = true } }
    local lines, ids, rows = B.ChoiceLines(mine, bags)
    t:eq(#lines, 7, "two headings, four choices, one of Flow's: nothing twice")
    t:ok(lines[1]:find("What you chose to sell or keep", 1, true) ~= nil and ids[1] == nil, "the first heading says what they are")
    t:ok(lines[6]:find("What Flow sells", 1, true) ~= nil and ids[6] == nil and ids[7] == 9 and rows[7].id == 9, "then Flow's own")
    lines = B.ChoiceLines({}, {})
    t:ok(#lines == 2 and lines[1]:find("(nothing)", 1, true) ~= nil, "none: it says so")
end)

ns:Register("test", "click: on your choices a click keeps, Shift-click marks to destroy, and the tooltip is the line's under the mouse", function(t)
    if InCombatLockdown() then return end
    local bags = { { id = LINEN, name = "Linen Cloth", action = "sell", reason = "junk", count = 4, stacks = 1, sell = 5, quality = 1 },
                   { id = SILK, name = "Silk Cloth", action = "sell", reason = "junk", count = 2, stacks = 1, sell = 5, quality = 1 } }
    local ok, err = ourBank(bags, true, function(B)
        standIn({ { ns.db.sell, "mine", {} }, { ns.db.sell, "never", {} } }, function()
            B:ShowOverrides()
            local f = B.frame
            t:ok(not f.go:IsShown() and not f.all:IsShown() and not f.both:IsShown() and f.reset:IsShown(), "no Withdraw button there")
            local rb = f.rowButtons[3]   -- (the two headings, then the linen)
            t:eq(rb.id, LINEN, "the linen's line")
            with(rb, "IsMouseOver", function() return true end, function()
                rb:GetScript("OnEnter")(rb)
                t:ok(tipText():find("Flow sells it", 1, true) ~= nil, "Flow's choice")
                -- (Bags as Flow sees them after the click: kept.)
                bags[1].action, bags[1].rule = "keep", "yourChoice"
                rb:GetScript("OnClick")(rb, "LeftButton")
                t:eq(ns.disposition.Choice(LINEN), "keep", "a click: kept")
                t:eq(f.rowButtons[2].id, LINEN, "it moved up to your choices")
                t:ok(rb.id == nil, "and a heading stands there now")
                t:ok(not (GameTooltip:IsShown() and GameTooltip:GetOwner() == rb and tipText():find("Flow sells it", 1, true)), "no word of the line that's gone")
            end)
            local silk = f.rowButtons[4]
            t:eq(silk.id, SILK, "the silk's line")
            t:eq(B.NextSellChoice(nil, false, nil, nil, true), "destroy", "Shift-click marks it")
        end)
    end)
    if ns.disposition then ns.disposition:Invalidate() end
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: a thing Flow Seller would sell is kept with a click, and its row says so", function(t)
    if InCombatLockdown() then return end
    local V, D = ns.vendor, ns.disposition
    local f = V:Panel()
    local r = f.propRows[1]
    local link, keep, drawn = r.link, r.keep, 0
    local was = ns.db.sell.mine and ns.db.sell.mine[LINEN]
    r.link, r.keep = "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r", { id = LINEN, link = "Linen Cloth" }
    local ok, err = pcall(with, V, "Refresh", function() drawn = drawn + 1 end, function() with(ns, "Print", function() end, function()
        D.SetChoice(LINEN, nil)
        r:GetScript("OnEnter")(r)
        t:ok(tipText():find("Click: keep it", 1, true) ~= nil, "its tooltip says what a click does")
        GameTooltip:Hide()
        click(r, "RightButton")
        t:eq(D.Choice(LINEN), nil, "a right-click: nothing")
        click(r)
        t:ok(D.Choice(LINEN) == "keep" and drawn == 1, "a click: kept, and the list drawn again")
        t:ok(not V.Keep(nil, true), "nothing there: nothing")
    end) end)
    t:ok(ok, "it runs: " .. tostring(err))
    r.link, r.keep = link, keep
    D.SetChoice(LINEN, was)
    D:Invalidate()
end)

-------------------------------------------------------------------------------
-- A tooltip follows what's under the mouse
-------------------------------------------------------------------------------
local pair   -- (made once)
ns:Register("test", "tooltip: a list filled again writes the tooltip again, for the row under the mouse now", function(t)
    pair = pair or { CreateFrame("Button", nil, UIParent), CreateFrame("Button", nil, UIParent) }
    local a, b = pair[1], pair[2]
    local words, over = { [a] = "first", [b] = "second" }, a
    for i, f in ipairs(pair) do
        f:SetSize(10, 10)
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", i * 20, 0)
        f:Show()
        ns.TipOnHover(f, function() return { words[f] } end)
        f.IsMouseOver = function() return over == f end
    end
    GameTooltip:Hide()
    t:eq(ns.TipAgain(pair), nil, "no tooltip: nothing")
    a:GetScript("OnEnter")(a)
    words[a] = "changed"
    t:ok(ns.TipAgain(pair) == a and tipText() == "changed", "the same row, its new words: " .. tipText())
    over = b
    t:ok(ns.TipAgain({ a }, b) == b and tipText() == "second", "another row under the mouse now: that one's")
    over = nil
    a:GetScript("OnEnter")(a)
    a:Hide()
    if GameTooltip:IsShown() then t:eq(ns.TipAgain(pair), false, "its row is gone and none is there: no tooltip") end
    t:ok(not GameTooltip:IsShown(), "(gone)")
    b:GetScript("OnEnter")(b)
    t:eq(ns.TipAgain({ a }), nil, "somebody else's tooltip")
    t:ok(GameTooltip:IsShown() and tipText() == "second", "is left alone")
    GameTooltip:Hide()
    a:Hide(); b:Hide()
end)
