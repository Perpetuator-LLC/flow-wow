-- Self-tests for Flow Auctions' Market view (0.35.940). Same harness as Modules/Tests.lua.
--
-- "go ahead with the Market tab": one row an item from what Flow has gathered at the auction house
-- (Market.lua M.Row / M.Sort / M.Cells / M.Tip, FarmLog.lua F.BestOf), as a fourth view of Flow Auctions.

local _, ns = ...

local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end

ns:Register("test", "auction market: a row an item, the most gold an hour first, every number explained", function(t)
    local M, F = ns.market, ns.farmLog
    -- 400c each, a 5% cut, a vendor pays 80c; 20 gone an hour between looks minutes apart.
    local hide = M.Row{ id = 1, name = "Medium Hide", have = 14, price = 400, deep = true, vendor = 80, cut = 0.05,
        mk = { sm = 3, s5 = 5, st = 0 }, d = { perHour = 9, hours = 30, n = 12, short = 20, shortHours = 2 },
        st = { posts = 4, old = 2, in24 = 1, heard = { 1.5 }, cut = { 10, 40, 90 }, front = 3 },
        farm = { gold = 11000, zone = "Thousand Needles", n = 34, secs = 7200 } }
    t:near(hide.net, 380, 0.01, "the price after the cut")
    t:near(hide.over, 300, 0.01, "what that is over a vendor")
    t:eq(hide.rate, 20, "the rate is the one between looks minutes apart when there is one")
    t:near(hide.gold, 7600, 0.01, "gold an hour: what goes an hour at the price after the cut")
    t:eq(hide.cutMin, 40, "the median minutes until a post at the front was undercut")
    -- Only looks hours apart: the rate over all of them. No price: no gold an hour.
    local cloth = M.Row{ id = 2, name = "Wool Cloth", have = 0, price = 100, vendor = 150, d = { perHour = 5, hours = 10, n = 3 } }
    t:eq(cloth.rate, 5, "with no looks minutes apart, the rate over all looks")
    t:ok(cloth.over < 0, "an item a vendor pays more for is under a vendor")
    local unknown = M.Row{ id = 3, name = "Aaa", have = 5, price = 1000 }
    local unpriced = M.Row{ id = 4, name = "Zzz", have = 2 }
    t:ok(unknown.gold == nil and unpriced.net == nil, "no rate or no price: no gold an hour")
    local rows = M.Sort({ unpriced, cloth, unknown, hide })
    t:eq(rows[1].id, 1, "the most gold an hour is first")
    t:eq(rows[2].id, 2, "then the next with a rate")
    t:eq(rows[3].id, 3, "then, with no rate, what you hold is worth")
    t:eq(rows[4].id, 4, "and what has no price last")
    -- The cells.
    local c = M.Cells(hide, "[Medium Hide]", coin)
    t:eq(c.item, "[Medium Hide]", "the item's link")
    t:eq(c.have, "14", "how many you hold")
    t:eq(c.price, "400c", "the price")
    t:ok(c.over:find("+300c", 1, true) ~= nil, "over a vendor, with its sign: " .. c.over)
    t:eq(c.gone, "20", "how many go an hour")
    t:eq(c.gold, "7600c", "the gold an hour")
    t:eq(c.farm, "11000c", "what an hour of farming it brought (where: its tooltip)")
    local c2 = M.Cells(unpriced, nil, coin)
    t:ok(c2.price:find("no price", 1, true) ~= nil and c2.over == "" and c2.gold == "" and c2.gone == "" and c2.farm == "", "an item with nothing known has empty cells, no error")
    local wide = 0
    for _, col in ipairs(M.COLS) do
        wide = wide + col[3]
        t:ok(type(col[4]) == "string" and not col[2]:find("/", 1, true), "a plain heading with a line of its own: " .. col[2])
    end
    t:ok(#M.COLS <= 7 and wide <= ns.auctionHub.WIDTH - 20, "seven columns at most, inside the page: " .. wide)
    t:ok(M.Cells(cloth, nil, coin).over:find("-55c", 1, true) ~= nil, "under a vendor shows the loss")
    for _, col in ipairs(M.COLS) do t:ok(type(c[col[1]]) == "string" and type(c2[col[1]]) == "string", "a cell for the column " .. col[2]) end
    -- The tooltip says where each number comes from.
    local tip = table.concat(M.Tip(hide, 100, coin), "\n")
    t:ok(tip:find("You have 14", 1, true) ~= nil, "the tooltip: what you hold")
    t:ok(tip:find("380c after the house's 5% cut", 1, true) ~= nil, "the price after the cut: " .. tip)
    t:ok(tip:find("A vendor pays 80c: +300c", 1, true) ~= nil, "against a vendor")
    t:ok(tip:find("about 20.0 an hour, between looks minutes apart", 1, true) ~= nil, "which looks the rate is from")
    t:ok(tip:find("7600c an hour", 1, true) ~= nil and tip:find("shared by everyone who sells it", 1, true) ~= nil, "the gold an hour is the whole market's, said so")
    t:ok(tip:find("3 sellers at the cheapest", 1, true) ~= nil and tip:find("undercut median 40 min", 1, true) ~= nil, "the sellers and our posts")
    t:ok(tip:find("you're usually undercut in 40 min", 1, true) ~= nil, "how soon we're undercut, in plain words")
    t:ok(tip:find("34 looted in 2.0 h in Thousand Needles", 1, true) ~= nil, "the farming behind the rate")
    local tip2 = table.concat(M.Tip(unpriced, 100, coin), "\n")
    t:ok(tip2:find("no price", 1, true) ~= nil and tip2:find("not known yet", 1, true) ~= nil, "nothing known is said plainly")
    t:ok(table.concat(M.Tip(cloth, 100, coin), "\n"):find("some were taken down, not bought", 1, true) ~= nil, "a rate from looks hours apart says what it mixes in")
    -- Scrolling stays inside the list.
    t:eq(M.Offset(0, 3, 30, 12), 3, "a scroll moves down")
    t:eq(M.Offset(17, 3, 30, 12), 18, "never past the last page")
    t:eq(M.Offset(2, -3, 30, 12), 0, "never above the first row")
    t:eq(M.Offset(5, 0, 4, 12), 0, "a list shorter than the page starts at its first row")
    -- An item's best zone, from the farming log's rows.
    local best = F.BestOf({
        { zone = "A", secs = 3600, items = { { id = 1, n = 10, v = 1000 }, { id = 2, n = 1, v = 50 } } },
        { zone = "B", secs = 1800, items = { { id = 1, n = 9, v = 900 } } },
        { zone = "C", secs = F.MIN_RATE - 1, items = { { id = 1, n = 99, v = 99999 } } },
    })
    t:ok(best[1] and best[1].zone == "B", "the zone where an hour brought most of it")
    t:near(best[1] and best[1].gold or 0, 1800, 0.01, "as gold an hour of that zone")
    t:eq(best[2] and best[2].zone, "A", "each item by itself")
end)

ns:Register("test", "click: Flow Auctions' Market view lists the market, scrolls, and a Shift-click links the item", function(t)
    if InCombatLockdown() then return end
    local H, M = ns.auctionHub, ns.market
    local putBack = H.Keep()
    local gather, rows0, offset0, insert = M.Gather, M.rows, M.offset, H.InsertLink
    local made = {}
    for i = 1, M.ROWS + 5 do
        made[i] = M.Row{ id = 900000 + i, name = "Test Item " .. i, have = i, price = 1000 * (40 - i), vendor = 10, d = { perHour = 2, hours = 4, n = 2 } }
    end
    M.Gather = function() return M.Sort({ unpack(made) }) end
    local linked
    H.InsertLink = function(l) linked = l return true end
    local ok, err = pcall(function()
        H:Show("sum")
        local hf = H._Frame()
        local tb = hf.tabs.market
        t:ok(tb and tb:IsShown() and (tb.text:GetText() == "Market"), "Flow Auctions has a Market word after Buy")
        t:eq(select(2, tb:GetPoint(1)), hf.tabs.buy, "right after Buy")
        tb:GetScript("OnClick")(tb)
        local mf = M._Frame()
        t:ok(H.view == "market" and mf and mf:IsShown(), "a click on it shows the Market page")
        if not mf then return end
        t:ok(mf:GetParent() == hf and not ns.windows.known[mf], "the page is part of Flow Auctions, not a window of its own")
        t:ok(hf:GetHeight() >= H.BAR_H + mf:GetHeight() - 1, "the window holds the bar and the page")
        local pf, tf = ns.posting._Frame(), ns.trader._Frame()
        t:ok(not (pf and pf:IsShown()) and not (tf and tf:IsShown()), "the Sell and Buy pages are put away")
        t:ok(hf.postBar:IsShown() and hf.buyBar:IsShown(), "Post next and Buy next stay on the bar")
        t:ok(hf.postBar:GetLeft() == nil or tb:GetRight() == nil or tb:GetRight() <= hf.postBar:GetLeft() + 1, "the Market word isn't under Post next")
        for _, col in ipairs(M.COLS) do t:eq(mf.header.cells[col[1]]:GetText(), col[2], "the column " .. col[2]) end
        for _, col in ipairs(M.COLS) do
            local over = mf.header.over[col[1]]
            local okH, errH = pcall(function() over:GetScript("OnEnter")(over); over:GetScript("OnLeave")(over) end)
            t:ok(okH, "pointing at the heading " .. col[2] .. (okH and "" or (": " .. tostring(errH))))
            local side = mf.rows[1].cells[col[1]]:GetJustifyH()
            t:ok(side == nil or side == (col[1] == "item" and "LEFT" or "RIGHT"), "the figures stand under one another: " .. tostring(side))
        end
        t:ok(mf.rows[1]:IsShown() and mf.rows[M.ROWS]:IsShown(), "a page of rows")
        t:eq(mf.rows[1].row and mf.rows[1].row.id, 900001, "the most gold an hour first")
        t:ok((mf.rows[1].cells.price:GetText() or "") ~= "", "the price is written")
        t:ok((mf.foot:GetText() or ""):find("1 to " .. M.ROWS .. " of " .. #made, 1, true) ~= nil, "the foot says how many more: " .. tostring(mf.foot:GetText()))
        -- The wheel, the way the game calls it.
        mf:GetScript("OnMouseWheel")(mf, -1)
        t:eq(mf.rows[1].row and mf.rows[1].row.id, 900004, "the wheel scrolls three rows")
        mf:GetScript("OnMouseWheel")(mf, -1); mf:GetScript("OnMouseWheel")(mf, -1)
        t:eq(mf.rows[M.ROWS].row and mf.rows[M.ROWS].row.id, 900000 + #made, "and stops at the last row")
        mf:GetScript("OnMouseWheel")(mf, 1); mf:GetScript("OnMouseWheel")(mf, 1); mf:GetScript("OnMouseWheel")(mf, 1)
        t:eq(mf.rows[1].row and mf.rows[1].row.id, 900001, "and back to the top")
        -- A row: pointing at it and clicking it raise no error; Shift-click asks for its link.
        local r = mf.rows[1]
        local okE, errE = pcall(function() r:GetScript("OnEnter")(r); r:GetScript("OnLeave")(r) end)
        t:ok(okE, "pointing at a row shows its tooltip" .. (okE and "" or (": " .. tostring(errE))))
        local okC, errC = pcall(function() r:GetScript("OnClick")(r) end)
        t:ok(okC, "a click on a row does nothing wrong" .. (okC and "" or (": " .. tostring(errC))))
        t:eq(M.RowClick(r.row, false, false), nil, "a plain click links nothing")
        local T = ns.trader
        local link0 = T.LinkOf
        T.LinkOf = function(id) return "[link " .. id .. "]" end
        local did = M.RowClick(r.row, true, false)
        T.LinkOf = link0
        t:ok(did == "link" and linked == "[link 900001]", "Shift-click puts the item's link in the chat line")
        -- Another view puts it away.
        hf.tabs.sell:GetScript("OnClick")(hf.tabs.sell)
        t:ok(not mf:IsShown(), "Sell puts the Market page away")
        H:Hide()
        H:Show("market")
        t:ok(mf:IsShown(), "it opens on Market when asked")
        H:Hide()
        t:ok(not mf:IsShown(), "and closes with the window")
    end)
    M.Gather, M.rows, M.offset, H.InsertLink = gather, rows0, offset0, insert
    putBack()
    t:ok(ok, "the Market view works" .. (ok and "" or (": " .. tostring(err))))
    -- The real list, whatever is saved: gathered and written without an error.
    local okG, real = pcall(M.Gather)
    t:ok(okG and type(real) == "table", "the rows are gathered from what's saved" .. (okG and "" or (": " .. tostring(real))))
    local okL, lines = pcall(M.TableLines, 5)
    t:ok(okL and type(lines) == "table" and (lines[1] or ""):find("Market view", 1, true) ~= nil, "and written for the diagnostics" .. (okL and "" or (": " .. tostring(lines))))
end)
