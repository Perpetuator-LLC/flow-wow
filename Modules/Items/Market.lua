-------------------------------------------------------------------------------
-- How each item's market moves: what sells here, who sells it, how soon we're undercut (0.35.923).
--
-- "What other information can we start to gather or discern so that we can really put together a
-- holistic picture of the opportunities in front of us to make some gold on the auction house?" The
-- book (AuctionBook.lua) says how the listings stand; nothing said how fast they go. The game shows
-- listings, never purchases, so Flow compares each look at an item with the one before at the same house
-- (B.Observe): the units gone from each price were bought or taken down. Looks hours apart mix both; looks
-- minutes apart are nearly all purchases (a seller who takes his down mostly lists again at once). So
-- while you stand at the auction house, Flow looks up what you sell again every M.EVERY seconds: what's
-- in your bags with a price there, and what you have up for sale (the post log), at most M.MAX items, and
-- never while you're searching yourself in the game's window.
-- It also keeps, per item: how many sellers sit at the cheapest price at each whole read (a count; their
-- names are never kept), and for each post that went up at the front, how many minutes until someone
-- listed under it (PostLog.lua PL.SeenIn).
-- `/flow market` and the diagnostics' "market" show it, item by item.
-------------------------------------------------------------------------------
local _, ns = ...
local M = {}
ns.market = M

M.EVERY = 300   -- seconds between looks at what you sell
M.MAX = 15      -- items a round
M.QUIET = 60    -- seconds after a search of your own in the game's window before Flow looks again
M.TICK = 30
M.SHOW = 25

function M.On() return not (ns.db and ns.db.ah and ns.db.ah.relookOff) end
function M.SetOn(on)
    ns.db.ah = ns.db.ah or {}
    ns.db.ah.relookOff = (not on) or nil
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "auctions", label = "Look up what you sell again every 5 minutes at the auction house",
        tip = "While the auction house is open, Flow looks up the items in your bags and the ones you have up for sale again "
            .. "every 5 minutes (not while you're searching yourself). What went between two looks is what sells: /flow market.",
        get = M.On, set = M.SetOn }
end

-- Pure: which items to look at again. openIds: items you have up for sale (first); held: { { id } } in
-- your bags; priced(id): does the house list it. -> { id... }, at most max.
function M.Pick(openIds, held, priced, max)
    local out, seen = {}, {}
    local function add(id)
        if id and not seen[id] and #out < (max or M.MAX) then seen[id] = true; out[#out + 1] = id end
    end
    for _, id in ipairs(openIds or {}) do add(id) end
    for _, it in ipairs(held or {}) do if priced(it.id) then add(it.id) end end
    return out
end

-- Pure: is a round due? -> true or nil and why not
function M.Due(now, last, playerAt, on, canLook, busy)
    if not on then return nil, "off" end
    if not canLook then return nil, "can't search here" end
    if busy then return nil, "searching" end
    if now - (last or now) < M.EVERY then return nil, "not yet" end
    if now - (playerAt or 0) < M.QUIET then return nil, "you're searching" end
    return true
end

-- Items you have up for sale at this house (the post log), newest first.
local function openIds(now)
    local out, seen = {}, {}
    local list = ns.db and ns.db.postLog and ns.db.postLog.list or {}
    local AH = ns.auction
    local house = AH and AH.House and AH.House() or nil
    for i = #list, 1, -1 do
        local p = list[i]
        if now - (p.t or 0) > 48 * 3600 then break end
        if p.id and not p.out and p.house == house and not seen[p.id] then seen[p.id] = true; out[#out + 1] = p.id end
    end
    return out
end

function M.Round(now)
    local AH = ns.auction
    now = now or time()
    local held = {}
    if AH.WantedAll then
        local ok, list = pcall(AH.WantedAll, AH)
        held = ok and list or {}
    end
    local ids = M.Pick(openIds(now), held, function(id) return AH:Price(id) ~= nil end, M.MAX)
    -- (LookNow puts each at the front: backwards, so the first asked is looked at first.)
    for i = #ids, 1, -1 do AH.LookNow(ids[i], nil, "market") end
    M.last = now
    if #ids > 0 then ns:Log("ah", string.format("looking again at %d item(s) you sell (to see what went)", #ids)) end
    return ids
end

local ticker
function M.Tick()
    local AH, B = ns.auction, ns.auctionBook
    if not AH then return end
    local now = time()
    if M.Due(now, M.last, B and B.playerAt, M.On(), AH.CanLook and AH.CanLook(), AH.Busy and (AH.Busy() or AH.Quiet())) then M.Round(now) end
    if M.frame and M.frame:IsShown() then pcall(M.Fill) end   -- (0.35.940: the Market view follows the looks)
end
ns:On("AUCTION_HOUSE_SHOW", function()
    -- (Opening it looks everything up already: the first round is EVERY seconds later.)
    M.last = time()
    if ticker then ticker:Cancel() end
    if ns.perf and C_Timer then ticker = ns.perf.NewTicker(M.TICK, M.Tick) end
end)
ns:On("AUCTION_HOUSE_CLOSED", function()
    if ticker then ticker:Cancel(); ticker = nil end
end)

-------------------------------------------------------------------------------
-- Showing it
-------------------------------------------------------------------------------
local function median(list) return #list > 0 and list[math.floor((#list + 1) / 2)] or nil end

-- Pure: what's known of one item, a clause each. mk: B.Market's entry (nil: none); st: PL.ItemStats;
-- d: B.Demand(mk.d).
function M.Parts(mk, d, st, now)
    local parts = {}
    if d then
        parts[#parts + 1] = string.format("%.1f gone an hour (over %.1f h of looks, %d)%s", d.perHour, d.hours, d.n,
            d.short and string.format(", %.1f an hour between looks minutes apart (%.1f h)", d.short, d.shortHours) or "")
    else
        parts[#parts + 1] = "no two looks to compare yet"
    end
    if mk and mk.sm then
        parts[#parts + 1] = string.format("%d seller%s at the cheapest, %d within 5%% (%s)", mk.sm, mk.sm == 1 and "" or "s", mk.s5 or 0,
            ns.auction and ns.auction.Ago and ns.auction.Ago(now - (mk.st or now)) or "")
    end
    if st and st.posts > 0 then
        local h, c = median(st.heard), median(st.cut)
        parts[#parts + 1] = string.format("our posts %d: %s%s%s", st.posts,
            st.old > 0 and string.format("%d of %d a day old sold within 24 h", st.in24, st.old) or "none a day old yet",
            h and string.format(", first sale median %.1f h", h) or "",
            st.front > 0 and (c and string.format(", undercut median %d min (%d of %d at the front)", math.floor(c), #st.cut, st.front)
                or string.format(", none of %d at the front undercut yet", st.front)) or "")
    end
    return parts
end
-- Pure: one item in a line.
function M.Line(name, mk, d, st, now)
    return string.format("%s: %s", tostring(name), table.concat(M.Parts(mk, d, st, now), "; "))
end

function M.Lines(n, now)
    now = now or time()
    local B, PL, AH = ns.auctionBook, ns.postLog, ns.auction
    local key = AH and AH.RealmKey and AH.RealmKey() or "?"
    local m = B and B.Market(key) or {}
    local ids, seen = {}, {}
    for id in pairs(m) do seen[id] = true; ids[#ids + 1] = id end
    if PL and PL.RecentIds then
        for id in pairs(PL.RecentIds(now - 30 * 86400)) do if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    end
    local rows = {}
    for _, id in ipairs(ids) do
        local mk = m[id]
        local d = mk and B.Demand(mk.d) or nil
        local st = PL and PL.Stats and PL.Stats(id, now, now - 30 * 86400) or nil
        local name = (mk and mk.nm) or (st and st.name) or (ns.api.ItemInfo and ns.api.ItemInfo(id)) or ns.itemName.Diag(id)
        rows[#rows + 1] = { rate = d and d.perHour or -1, line = M.Line(name, mk, d, st, now) }
    end
    table.sort(rows, function(a, b) return a.rate > b.rate end)
    local out = { string.format("Flow: the market at %s, %d item(s) (most gone an hour first; gone = bought or taken down)", key, #rows) }
    for i = 1, math.min(#rows, n or M.SHOW) do out[#out + 1] = "  " .. rows[i].line end
    if #rows == 0 then out[#out + 1] = "  nothing yet: it's kept from your next visits to the auction house" end
    -- (0.35.940) Flow Auctions' Market view, as it would list them.
    if M.TableLines then
        local okT, tl = pcall(M.TableLines, 10, now)
        for _, l in ipairs(okT and tl or { "  the Market view's rows failed: " .. tostring(tl) }) do out[#out + 1] = l end
    end
    return out
end
ns.commands.market = function(arg)
    for _, l in ipairs(M.Lines(tonumber(arg))) do print(l) end
end

-------------------------------------------------------------------------------
-- Flow Auctions' Market view (0.35.940): one row an item, the whole picture.
--
-- "go ahead with the Market tab". What Flow has gathered since 0.35.921 (the book at each look, what
-- went between two looks, the sellers at the cheapest, each post and what became of it, what an hour of
-- farming brought) was in four chat lists. Here it's one table: what you hold, the price to count on,
-- what that is over a vendor, how many go an hour, the gold buyers pay an hour for it, the sellers you
-- share that with, and what an hour of farming it brought you. Sorted by the gold an hour: that is the
-- most the item can earn here, whoever sells it. It lists and explains; it posts and buys nothing.
-- (26.53.16) Over the table: what makes you the most gold an hour, in three short lists (GoldHour.lua).
-------------------------------------------------------------------------------
M.ROWS = 12
M.FARM_DAYS = 7
-- (26.53.73) "When I look at market, it's a little hard for me to read that." The headings say what the figure is, each with a
-- line of its own when you point at it, the figures stand right under one another, and the sellers and how soon you're
-- undercut are in the row's tooltip: most rows had nothing there.
-- { key, heading, width, what it is }
M.COLS = {
    { "item", "Item", 224, "What sells here, the most gold an hour first." },
    { "have", "You have", 58, "How many you hold, in your bags and your bank." },
    { "price", "Price each", 74, "What one goes for here, as Flow last saw it, before the cut." },
    { "over", "More than a vendor", 118, "What one leaves you after the cut, less what a vendor pays. Red: the vendor pays more." },
    { "gone", "Sell an hour", 76, "How many buyers take an hour, going by what was gone between two looks." },
    { "gold", "Gold an hour", 80, "What buyers pay for it an hour, after the cut: the most it can earn, shared by all who sell it." },
    { "farm", "Farming an hour", 94, "What an hour of farming it brought you in the last 7 days, at today's price." },
}

-- Pure: one row. i: { id, name, have, price (each, at the house), deep (the price is the book's, not the
-- cheapest), vendor (each), cut (the house's share), mk, d, st, farm = { gold, zone, n, secs } }
function M.Row(i)
    local r = { id = i.id, name = i.name, have = i.have or 0, price = i.price, deep = i.deep, vendor = i.vendor, cut = i.cut or 0.05,
        mk = i.mk, d = i.d, st = i.st, farm = i.farm }
    if i.price then
        r.net = i.price * (1 - r.cut)
        r.over = r.net - (i.vendor or 0)
    end
    -- (Looks minutes apart are nearly all purchases; hours apart mix in what was taken down.)
    r.rate = i.d and (i.d.short or i.d.perHour) or nil
    r.gold = (r.rate and r.net) and r.rate * r.net or nil
    r.cutMin = i.st and median(i.st.cut) or nil
    return r
end
-- Pure: the most gold an hour first; then what you hold is worth; then by name.
function M.Sort(rows)
    table.sort(rows, function(a, b)
        local ga, gb = a.gold or -1, b.gold or -1
        if ga ~= gb then return ga > gb end
        local ha, hb = (a.net or 0) * a.have, (b.net or 0) * b.have
        if ha ~= hb then return ha > hb end
        return tostring(a.name) < tostring(b.name)
    end)
    return rows
end
-- Pure: a row's words, a column each. label: the item's link or name; coin: copper -> words.
function M.Cells(r, label, coin)
    coin = coin or ns.Money
    -- (What isn't known is left empty: the row's tooltip says what's missing.)
    local c = { item = tostring(label or r.name), have = r.have > 0 and tostring(r.have) or "", price = r.price and coin(r.price) or "|cff808080no price|r" }
    if not r.over then c.over = ""
    elseif r.over >= 0 then c.over = "|cff66ff66+" .. coin(r.over) .. "|r"
    else c.over = "|cffff7070" .. coin(r.over) .. "|r" end
    c.gone = r.rate and string.format(r.rate >= 10 and "%.0f" or "%.1f", r.rate) or ""
    c.gold = r.gold and coin(r.gold) or ""
    c.farm = r.farm and coin(r.farm.gold) or ""
    return c
end
-- Pure: a row's tooltip, every number in a sentence.
function M.Tip(r, now, coin)
    coin = coin or ns.Money
    local out = {}
    if r.have > 0 then out[#out + 1] = string.format("You have %d (bags and bank).", r.have) end
    if r.price then
        out[#out + 1] = string.format("Price: %s each (%s), %s after the house's %d%% cut. %s",
            coin(r.price), r.deep and "a quarter of the units listed cost this or less at Flow's last look" or "the cheapest at Flow's last look",
            coin(r.net), math.floor(r.cut * 100 + 0.5),
            (r.vendor and r.vendor > 0) and string.format("A vendor pays %s: %s%s each at the auction house.", coin(r.vendor), r.over >= 0 and "+" or "", coin(r.over))
                or "A vendor doesn't buy it.")
    else
        out[#out + 1] = "Flow has seen no price for it at this auction house."
    end
    if r.rate then
        out[#out + 1] = string.format("Gone: about %.1f an hour, %s. Gone means bought or taken down.", r.rate,
            r.d.short and string.format("between looks minutes apart (%.1f h of them; %.1f an hour over all %.1f h)", r.d.shortHours, r.d.perHour, r.d.hours)
                or string.format("over %.1f h of looks, none minutes apart yet, so some were taken down, not bought", r.d.hours))
        if r.gold then
            out[#out + 1] = string.format("Gold an hour: at that rate buyers pay about %s an hour for it here. That's the most it can earn, shared by everyone who sells it.", coin(r.gold))
        end
    else
        out[#out + 1] = "Gone: not known yet. Flow needs two looks at it at this auction house; it looks again every 5 minutes at what you sell while you stand here."
    end
    if r.cutMin then out[#out + 1] = string.format("At the front, you're usually undercut in %d min.", math.floor(r.cutMin)) end
    local parts = M.Parts(r.mk, r.d, r.st, now)
    for i = 2, #parts do out[#out + 1] = parts[i]:sub(1, 1):upper() .. parts[i]:sub(2) .. "." end
    if r.farm then
        out[#out + 1] = string.format("Farming: %d looted in %.1f h in %s over the last %d days, about %s an hour at today's price.",
            r.farm.n, r.farm.secs / 3600, tostring(r.farm.zone), M.FARM_DAYS, coin(r.farm.gold))
    end
    return out
end

-- Every item there's something to say about: seen twice at this house, posted in the last 30 days, or
-- farmed in the last week with a price here.
function M.Gather(now)
    now = now or time()
    local B, PL, AH, F, P, HC, A = ns.auctionBook, ns.postLog, ns.auction, ns.farmLog, ns.posting, ns.haveCount, ns.api
    local m = B and B.Market() or {}
    local farm = (F and F.Best) and F.Best(M.FARM_DAYS) or {}
    local ids = {}
    for id in pairs(m) do ids[id] = true end
    if PL and PL.RecentIds then for id in pairs(PL.RecentIds(now - 30 * 86400)) do ids[id] = true end end
    for id in pairs(farm) do if AH and AH:Price(id) then ids[id] = true end end
    local cut = P and P.Cut and P.Cut() or 0.05
    local rows = {}
    for id in pairs(ids) do
        local mk = m[id]
        local st = PL and PL.Stats and PL.Stats(id, now, now - 30 * 86400) or nil
        local e = AH and AH.Entry and AH.Entry(id) or nil
        local book = e and e.b and e.b[#e.b] or nil
        local name, vendor
        if A.ItemInfo then
            local ok, n, _, _, _, _, _, _, _, _, _, sell = pcall(A.ItemInfo, id)
            if ok then name, vendor = n, tonumber(sell) end
        end
        local have = 0
        if HC and HC.Counts then
            local ok, bags, bank = pcall(HC.Counts, id)
            if ok then have = (bags or 0) + (bank or 0) end
        end
        rows[#rows + 1] = M.Row{ id = id, name = (mk and mk.nm) or (st and st.name) or name or ns.itemName.Say(id), have = have,
            price = (book and book.p25) or (e and e.price) or nil, deep = (book and book.p25) and true or false,
            vendor = vendor, cut = cut, mk = mk, d = mk and B.Demand(mk.d) or nil, st = st, farm = farm[id] }
    end
    return M.Sort(rows)
end

-- The diagnostics: the view's first rows, as it lists them.
function M.TableLines(n, now)
    local rows, heads = M.Gather(now), {}
    for _, col in ipairs(M.COLS) do heads[#heads + 1] = col[2]:lower() end
    local out = { string.format("  Flow Auctions' Market view: %d row(s) (%s)", #rows, table.concat(heads, " | ")) }
    for i = 1, math.min(#rows, n or 10) do
        local c = M.Cells(rows[i], rows[i].name)
        local cells = {}
        for _, col in ipairs(M.COLS) do cells[#cells + 1] = (c[col[1]]:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        out[#out + 1] = "    " .. table.concat(cells, " | ")
    end
    return out
end

local function link(id)
    local T = ns.trader
    return T and T.LinkOf and T.LinkOf(id) or nil
end

-- The page, made inside Flow Auctions' window (AuctionHub.lua): no title bar, strata or place of its own.
local function build(parent)
    local f = CreateFrame("Frame", "FlowMarket", parent)
    f:SetSize(ns.auctionHub.WIDTH, 62 + M.ROWS * 20 + 24)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f:EnableMouse(true)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -6); f.note:SetPoint("TOPRIGHT", -10, -6)
    f.note:SetJustifyH("LEFT")
    f.note:SetHeight(26)
    local function cells(owner, font)
        local out, x = {}, 0
        for _, c in ipairs(M.COLS) do
            local fs = owner:CreateFontString(nil, "OVERLAY", font)
            fs:SetPoint("LEFT", x, 0)
            fs:SetWidth(c[3] - 4)
            fs:SetJustifyH(c[1] == "item" and "LEFT" or "RIGHT"); fs:SetWordWrap(false)
            out[c[1]] = fs
            x = x + c[3]
        end
        return out
    end
    f.header = CreateFrame("Frame", nil, f)
    f.header:SetPoint("TOPLEFT", 10, -38); f.header:SetPoint("TOPRIGHT", -10, -38)
    f.header:SetHeight(16)
    f.header.cells = cells(f.header, "GameFontNormalSmall")
    f.header.over = {}
    for _, c in ipairs(M.COLS) do
        local fs = f.header.cells[c[1]]
        fs:SetText(c[2])
        local over = CreateFrame("Frame", nil, f.header)
        over:SetAllPoints(fs)
        over:EnableMouse(true)
        ns.TipOnHover(over, { c[2], c[4] })
        f.header.over[c[1]] = over
    end
    f.rows = {}
    for i = 1, M.ROWS do
        local r = CreateFrame("Button", nil, f)
        r:SetPoint("TOPLEFT", 10, -56 - (i - 1) * 20); r:SetPoint("TOPRIGHT", -10, -56 - (i - 1) * 20)
        r:SetHeight(20)
        r.cells = cells(r, "GameFontHighlightSmall")
        r:SetScript("OnEnter", function(self)
            local row = self.row
            if not row then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            local l = link(row.id)
            if not (l and pcall(GameTooltip.SetHyperlink, GameTooltip, l)) then GameTooltip:AddLine(tostring(row.name), 1, 1, 1) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Flow Auctions: the market", 1, 0.82, 0)
            for _, line in ipairs(M.Tip(row, time())) do GameTooltip:AddLine(line, 0.85, 0.85, 0.85, true) end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        -- (Shift or Ctrl + click: the item's link into your chat line, as anywhere in the game.)
        r:SetScript("OnClick", function(self) M.RowClick(self.row, ns.hands.Shift(), ns.hands.Ctrl()) end)
        ns.priceChart.AltClick(r, function(self) return self.row and self.row.id end)   -- (26.52.68)
        r:Hide()
        f.rows[i] = r
    end
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.foot:SetPoint("BOTTOMLEFT", 10, 8); f.foot:SetPoint("BOTTOMRIGHT", -10, 8)
    f.foot:SetJustifyH("LEFT")
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) M.Scroll(-delta * 3) end)
    f:Hide()
    return f
end

-- A click on a row. -> "link" when its link went into the chat line
function M.RowClick(row, shift, ctrl)
    local H = ns.auctionHub
    if not (row and H and (shift or ctrl)) then return nil end
    local l = link(row.id)
    return (l and H.InsertLink(l)) and "link" or nil
end
-- Pure: the first row shown after moving by `by`. n: rows in all.
function M.Offset(offset, by, n, shown)
    return math.max(0, math.min((offset or 0) + by, math.max(0, n - shown)))
end

-- kept: draw the rows gathered last (a scroll), don't gather again.
function M.Fill(kept)
    local f = M.frame
    if not f then return end
    local now = time()
    if not (kept == true and M.rows) then
        M.rows = M.Gather(now)
    end
    local rows = M.rows
    M.offset = M.Offset(M.offset, 0, #rows, M.ROWS)
    local known = 0
    for _, r in ipairs(rows) do if r.rate then known = known + 1 end end
    f.note:SetText(#rows == 0 and "Nothing yet. Flow fills this in as you visit the auction house: what you sell, what goes between two looks, who else sells it."
        or string.format("%d thing%s sold here, the most gold an hour first. Flow knows how fast %d of them sell so far. Point at a heading for what it means, at a row for the rest.", #rows, #rows == 1 and "" or "s", known))
    for i = 1, M.ROWS do
        local r, row = f.rows[i], rows[M.offset + i]
        r.row = row
        if row then
            local c = M.Cells(row, link(row.id) or row.name)
            for _, col in ipairs(M.COLS) do r.cells[col[1]]:SetText(c[col[1]]) end
            r:Show()
        else
            r:Hide()
        end
    end
    f.foot:SetText(#rows > M.ROWS and string.format("%d to %d of %d: scroll for the rest.", M.offset + 1, math.min(#rows, M.offset + M.ROWS), #rows) or "")
end
function M.Scroll(by)
    M.offset = M.Offset(M.offset, by, #(M.rows or {}), M.ROWS)
    M.Fill(true)
end

function M.Page(parent)
    if not M.frame and parent then M.frame = build(parent) end
    return M.frame
end
function M._Frame() return M.frame end
ns:Register("nameDraw", "market", function() if M.frame and M.frame:IsVisible() then M.Fill() end end)
