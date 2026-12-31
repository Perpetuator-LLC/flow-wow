-- What you sell by hand leaves no choice and says so; a choice that lasts says so too, with Undo; how each was made is in
-- the diagnostics (26.53.106: Items/SellChoice.lua).

local _, ns = ...
local with = ns.tests.With

local SILK, WATER = 4306, 159   -- (things the game always knows)
local function link(id, name) return "|cffffffff|Hitem:" .. id .. "::::|h[" .. name .. "]|h|r" end
local function standIn(stands, fn)
    local function go(i)
        if not stands[i] then return fn() end
        with(stands[i][1], stands[i][2], stands[i][3], function() go(i + 1) end)
    end
    go(1)
end
-- At a vendor with no choices made: fn(said) with what's said in chat. open: Flow Seller is there to say it in.
local function visit(open, fn, verdict)
    local V, D, SC, said = ns.vendor, ns.disposition, ns.sellChoice, {}
    with(ns.salesLog, "Tab", function() return {} end, ns.salesLog.Look)   -- (an empty buyback tab, nothing sold yet)
    standIn({ { SC, "lines", {} }, { SC, "hand", {} }, { SC, "offer", {} }, { SC, "flow", {} }, { SC, "said", {} }, { ns.db.sell, "how", {} }, { ns.db.sell, "mine", {} }, { ns.db.sell, "never", {} }, { ns.db, "sales", {} }, { V, "Says", function() return open end },
              { V, "Refresh", function() end }, { ns, "Print", function(_, words) said[#said + 1] = words end },
              { D, "DecideId", function(_, id)
                  return D.Choice(id) == "sell" and { action = "sell" } or verdict or { action = "keep", reason = "for First Aid: Heavy Silk Bandage" }
              end } }, function() fn(said) end)
    D:Invalidate()
end
-- What the buyback tab has: { { id, name, n } }. Read as after a sale by hand.
local function tab(rows)
    local out = {}
    for i, r in ipairs(rows) do out[i] = { link = link(r[1], r[2]), id = r[1], n = r[3], price = 10 } end
    with(ns.salesLog, "Tab", function() return out end, ns.salesLog.Look)
end
local function tipText()
    local out = {}
    for i = 1, GameTooltip:NumLines() or 0 do
        local l = _G["GameTooltipTextLeft" .. i]
        out[#out + 1] = l and l:GetText() or ""
    end
    return table.concat(out, "\n")
end

ns:Register("test", "sell choice: the words for what you sold by hand", function(t)
    local W = ns.sellChoice.SoldWords
    t:eq(W("Silk Cloth", { 20, 20, 20, 20 }), "You sold 4 x 20 Silk Cloth. Just this once.", "stacks alike")
    t:eq(W("Silk Cloth", { 20, 11 }), "You sold 31 Silk Cloth in 2 stacks. Just this once.", "and not")
    t:eq(W("Silk Cloth", { 8 }), "You sold 8 Silk Cloth. Just this once.", "one stack")
    t:eq(W("Heavy Cloak", { 1 }), "You sold Heavy Cloak. Just this once.", "one thing")
    t:eq(W("Heavy Cloak", { 1, 1 }), "You sold 2 Heavy Cloak. Just this once.", "two of them")
end)

ns:Register("test", "sell choice: a sale by hand leaves no choice, and one line however many stacks", function(t)
    local SC, D = ns.sellChoice, ns.disposition
    visit(true, function(said)
        tab({ { SILK, "Silk Cloth", 20 } })
        tab({ { SILK, "Silk Cloth", 20 }, { SILK, "Silk Cloth", 20 }, { SILK, "Silk Cloth", 20 }, { SILK, "Silk Cloth", 20 } })
        t:ok(D.Choice(SILK) == nil and next(ns.db.sell.never) == nil and next(ns.db.sell.how) == nil, "no choice, no rule")
        t:ok(#SC.Now() == 1 and #said == 0, "one line in Flow Seller, nothing in chat")
        local words, button = SC.Words(SC.lines[1])
        t:ok(words == "You sold 4 x 20 Silk Cloth. Just this once." and button == "Always sell it", words .. " / " .. button)
        t:ok(SC.Tip(SC.lines[1])[3]:find("Heavy Silk Bandage", 1, true) ~= nil, "pointing at it says what Flow keeps it for")
        tab({})
    end)
end)

ns:Register("test", "sell choice: nothing is said of what Flow would sell anyway, nor of grey things", function(t)
    local SC = ns.sellChoice
    visit(true, function()
        tab({ { SILK, "Silk Cloth", 20 } })
        t:eq(#SC.Now(), 0, "Flow would sell it: no line")
        tab({})
    end, { action = "sell" })
    visit(true, function()
        with(ns.api, "ItemInfo", function(id) return "Rag", link(id, "Rag"), 0 end, function() tab({ { WATER, "Rag", 1 } }) end)
        t:eq(#SC.Now(), 0, "grey: no line")
        tab({})
        -- 28 over what's kept, on Flow Seller's own list; Flow sold 8 of them.
        SC.Offered({ { id = SILK, count = 20 }, { id = SILK, count = 8 } })
        SC.Offered({ { id = SILK, count = 8 } })
        SC.FlowSold(SILK, 8)
        t:eq(SC.Sold(SILK, 20, link(SILK, "Silk Cloth")), nil, "the 20 that were over: no line")
        t:ok(SC.Sold(SILK, 1, link(SILK, "Silk Cloth")) ~= nil, "one more is one Flow keeps")
    end)
end)

ns:Register("test", "sell choice: with Flow Seller folded it's one line in chat a visit", function(t)
    visit(false, function(said)
        tab({ { SILK, "Silk Cloth", 20 } })
        tab({ { SILK, "Silk Cloth", 20 }, { SILK, "Silk Cloth", 20 } })
        t:ok(#said == 1 and said[1] == "You sold 20 Silk Cloth. Just this once.", tostring(#said) .. ": " .. tostring(said[1]))
        ns.vendor.BoughtBack(WATER, link(WATER, "Refreshing Spring Water"))
        t:ok(#said == 2 and said[2]:find("From now on Flow never sells Refreshing Spring Water. To undo it: Seller overrides", 1, true) ~= nil, tostring(said[2]))
        tab({})
    end)
end)

ns:Register("test", "click: \"Always sell it\" in Flow Seller makes the choice, and Undo takes it back", function(t)
    if InCombatLockdown() then return end
    local V, D = ns.vendor, ns.disposition
    local f = V:Panel()
    local ok, err = pcall(visit, true, function()
        local function draw() return V.DrawLines(f, -100) end
        t:eq(draw(), -100, "no line: no room taken")
        tab({ { SILK, "Silk Cloth", 20 }, { SILK, "Silk Cloth", 20 } })
        t:ok(draw() < -120, "a line under what was sold")
        local r = f.sayRows[1]
        t:ok(r:IsShown() and not f.sayRows[2]:IsShown(), "one")
        t:eq(r.text:GetText(), "You sold 2 x 20 Silk Cloth. Just this once.", "its words")
        r.btn:GetScript("OnEnter")(r.btn)
        t:ok(tipText():find("Always sell it", 1, true) ~= nil or not r.btn:IsVisible(), "its button says what it does")
        GameTooltip:Hide()
        r.btn:GetScript("OnClick")(r.btn)
        draw()
        t:eq(D.Choice(SILK), "sell", "a click: always sold")
        t:ok(r.text:GetText() == "From now on Flow always sells Silk Cloth." and r.btn:GetText() == "Undo", "and the same line says it: " .. tostring(r.text:GetText()))
        r.btn:GetScript("OnClick")(r.btn)
        draw()
        t:eq(D.Choice(SILK), nil, "Undo: no choice")
        t:eq(r.text:GetText(), "You sold 2 x 20 Silk Cloth. Just this once.", "and the sale's line again")
        tab({})
    end)
    for _, r in ipairs(f.sayRows) do r.line = nil; r:Hide() end
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "click: a thing kept with a click, and one bought back, each say so with Undo", function(t)
    if InCombatLockdown() then return end
    local V, D, SC = ns.vendor, ns.disposition, ns.sellChoice
    visit(true, function(said)
        V.Keep({ id = SILK, link = link(SILK, "Silk Cloth") })
        t:eq((SC.Words(SC.Now()[1])), "From now on Flow always keeps Silk Cloth.", "kept")
        t:ok(SC.Click(SC.lines[1]) and D.Choice(SILK) == nil and #SC.Now() == 0, "Undo: no choice, and the line goes")
        -- Bought back what you chose to sell: that's over, or the next vendor gets it again.
        D.SetChoice(SILK, "sell")
        t:ok(V.BoughtBack(SILK, link(SILK, "Silk Cloth")), "bought back")
        t:ok(D.Choice(SILK) == nil and ns.db.sell.never[SILK] == true, "never sold again")
        t:eq((SC.Words(SC.Now()[1])), "From now on Flow never sells Silk Cloth.", "and it says so")
        t:ok(V.BoughtBack(SILK) and #SC.Now() == 1, "a second time: the same")
        SC.Put(SC.Sold(SILK, 20, link(SILK, "Silk Cloth")))
        t:eq((SC.Words(SC.Now()[1])), "You sold 20 Silk Cloth. Just this once.", "sold by hand all the same: it says that")
        t:ok(V.BoughtBack(SILK) and #SC.Now() == 0, "and back once more: nothing was sold")
        D.SetNever(SILK, false); D.SetChoice(SILK, "sell"); V.BoughtBack(SILK, link(SILK, "Silk Cloth"))
        t:ok(SC.Click(SC.lines[1]) and D.Choice(SILK) == "sell" and ns.db.sell.never[SILK] == nil, "Undo: as before it")
        -- Changed in Seller overrides meanwhile: the line has nothing to undo any more.
        V.Keep({ id = SILK, link = link(SILK, "Silk Cloth") })
        D.SetChoice(SILK, nil)
        t:eq(#SC.Now(), 0, "the choice is gone, and so is its line")
        t:eq(#said, 0, "nothing in chat: Flow Seller says it")
    end)
end)

ns:Register("test", "click: Shift-click in Flow Banker says the choice over the grid, with Undo beside it", function(t)
    if InCombatLockdown() then return end
    local B, D, SC = ns.banker, ns.disposition, ns.sellChoice
    local f0 = B.frame
    local shown, view, offset, all, order, was = f0 and f0:IsShown(), B.view, B.offset, B.allRules, B.order, B.said
    local ok, err = pcall(visit, false, function(said)
        with(B, "FillGrid", function() return "3 of 8 go to the bank." end, function()
            B:Show("put")
            local f = B.frame
            t:ok(not f.undo:IsShown() and f.note:GetText() == "3 of 8 go to the bank.", "no choice made: the grid's own words")
            local c = { cell = { id = SILK, name = "Silk Cloth", sell = 5, quality = 1 } }
            t:ok(B:CellClick(c, "LeftButton", false, true), "Shift-click")
            t:ok(D.Choice(SILK) == "sell" and f.note:GetText() == "From now on Flow always sells Silk Cloth.", tostring(f.note:GetText()))
            t:ok(f.undo:IsShown() and #said == 0, "with Undo, and nothing in chat")
            f.undo:GetScript("OnClick")(f.undo)
            t:ok(D.Choice(SILK) == nil and not f.undo:IsShown() and f.note:GetText() == "3 of 8 go to the bank.", "Undo: as before")
            B:CellClick(c, "LeftButton", false, true)
            B:Show("put")
            t:ok(not f.undo:IsShown() and D.Choice(SILK) == "sell", "opened again: the words are gone, the choice stands")
            t:eq(ns.db.sell.how[SILK].by, "Shift-click in Flow Banker", "and how it was made is kept")
            t:eq(#SC.lines, 0, "none of it in Flow Seller")
        end)
    end)
    B.view, B.offset, B.allRules, B.order, B.said = view, offset, all, order, was
    B._TakeOutReset()
    if B.frame then if shown then B:Fill() else B.frame:Hide() end end
    t:ok(ok, "it runs: " .. tostring(err))
end)

ns:Register("test", "sell choice: the diagnostics say how each choice was made, and what was taken back", function(t)
    local D, SC = ns.disposition, ns.sellChoice
    visit(true, function()
        ns.db.sell.mine[WATER] = "keep"   -- (one from before Flow noted how)
        D.SetChoice(SILK, "keep", "a click in Flow Seller")
        D.SetChoice(SILK, "sell", "Shift-click in Flow Banker")
        local all = table.concat(SC.Lines(), "\n")
        t:ok(all:find("choices about selling: 2", 1, true) ~= nil, "both counted")
        t:ok(all:find("%[4306%]: always sell; .-, by Shift%-click in Flow Banker, it was: always keep") ~= nil, "how, and what it was: " .. all)
        t:ok(all:find("%[159%]: always keep; made before") ~= nil, "an old one says it isn't known")
        t:eq(D.ResetChoices("Reset all in Seller overrides"), 2, "all dropped")
        all = table.concat(SC.Lines(), "\n")
        t:ok(all:find("choices about selling: 0", 1, true) ~= nil and all:find("was always sell; dropped .-, by Reset all") ~= nil, "still told: " .. all)
        for i = 1, SC.GONE + 5 do D.SetNever(990000 + i, true, "x"); D.SetNever(990000 + i, false, "x") end
        local n = 0
        for _ in pairs(ns.db.sell.how) do n = n + 1 end
        t:eq(n, SC.GONE, "not for good")
    end)
end)
