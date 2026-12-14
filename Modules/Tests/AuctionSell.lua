-- Self-tests for Flow Auctions' Sell page as items, its price reset, and the chart's dot strip
-- (0.35.1005 on). Same harness as Modules/Tests.lua.
--
-- "In Flow Auctions' Sell tab, when I hover over Kingsblood (I wish it showed as an item, with its icon), it
-- should highlight the item in my bag so I can find it, then alt-click it for the price chart and history."

local _, ns = ...

-- Stands in for one of Flow's own functions (never a game one) for the length of fn.
local function swap(tbl, key, value, fn)
    local was = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = was
    if not ok then error(err, 0) end
end

ns:Register("test", "auction sell: a row's name is in its quality's colour", function(t)
    local P = ns.posting
    local colors = { [2] = { hex = "|cff1eff00" }, [3] = { r = 0, g = 0.44, b = 0.87 } }
    t:eq(P.NameText({ name = "Pagan Mitts", quality = 2 }, colors), "|cff1eff00Pagan Mitts|r", "a green is green")
    t:eq(P.NameText({ name = "Blue Thing", quality = 3 }, colors), "|cff0070dd" .. "Blue Thing|r", "a colour with no hex is written from r, g, b")
    t:eq(P.NameText({ name = "Kingsblood" }, colors), "Kingsblood", "no quality: the plain name")
    t:ok(#P.HoverLines(0) == 2 and P.HoverLines(0)[1]:find("Open your bags") ~= nil, "bags shut: says to open them")
    t:ok(P.HoverLines(2)[1]:find("2 slots") ~= nil, "lit: says how many slots")
end)

ns:Register("test", "click: Flow Auctions' Sell row lights the item in your bags and its icon opens the price chart", function(t)
    if InCombatLockdown() then return end
    local H, P, B, PC = ns.auctionHub, ns.posting, ns.bagIcons, ns.priceChart
    local putBack = H.Keep and H.Keep() or function() end
    local okS = pcall(H.Show, H, "sell")
    local pf = P._Frame()
    t:ok(okS and pf ~= nil, "Flow Auctions opens on Sell")
    if not pf then putBack() return end
    local r = pf.rows[1]
    t:ok(r.icon ~= nil and r.icon.tex ~= nil, "each row has the item's icon")
    local keep = r.row
    r.row = { id = 3356, name = "Kingsblood", count = 5, have = 5, each = 200, quality = 1 }
    local lit, shown = {}, nil
    swap(B, "Highlight", function(id) lit[#lit + 1] = id or false; return id and 2 or 0 end, function()
        local okE, errE = pcall(r:GetScript("OnEnter"), r)
        t:ok(okE, "pointing at the row works" .. (okE and "" or (": " .. tostring(errE))))
        t:eq(lit[1], 3356, "pointing at the row lights Kingsblood in the bags")
        t:eq(r.flowLit, 2, "the row knows how many slots it lit")
        t:ok(GameTooltip:IsShown(), "the game's item tooltip shows")
        local okL = pcall(r:GetScript("OnLeave"), r)
        t:ok(okL and lit[2] == false, "leaving the row puts the bags back")
    end)
    swap(PC, "Show", function(_, id) shown = id; return true end, function()
        local okC, errC = pcall(r.icon:GetScript("OnClick"), r.icon, "LeftButton")
        t:ok(okC, "clicking the icon works" .. (okC and "" or (": " .. tostring(errC))))
        t:eq(shown, 3356, "clicking the icon opens Kingsblood's price chart")
    end)
    r.row = keep
    GameTooltip:Hide()
    putBack()
end)
