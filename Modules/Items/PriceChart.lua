-- Flow Prices: an item's auction price over time, as a chart.
--
-- "Can I have a way to click on an item and see its price over history like
-- commodities or stocks in a chart, time vs price and properly time scaled
-- for each scan?" (0.35.301)
--
-- Every time Flow reads the auction house it notes the cheapest buyout (each)
-- of what it saw (Auction.lua keeps up to AH.HIST_MAX points an item, one a
-- visit; the oldest are thinned, not dropped). This window draws them:
--   * across: time, to scale. Two scans an hour apart sit close together, a
--     week without a scan is a long flat stretch, so the slope is honest.
--   * up: the price each, with a little room above and below.
--   * a dot per scan: point at it for the price and when (0.35.1007: in the strip under the chart).
--   * above: the price now, the lowest, highest and average Flow has seen,
--     and how it moved from the first look to the last.
-- Open it with Alt + click on an item (bags, a chat link, the auction house, Flow's own lists),
-- a click on a line of Flow Banker's "Auction prices", or /flow price <item>.
-- It shows what Flow saw on this realm and faction, nothing else: an item
-- nobody listed while you were there has no point for that visit.

local _, ns = ...
local PC = {}
ns.priceChart = PC

PC.W, PC.H = 460, 392            -- the window (0.35.530: taller, for the averages and the marks' key; 0.35.666: your trades under it;
                                 -- 0.35.667: a line for how many were listed; 0.35.669: wider and taller, for the fees)
PC.PLOT = { left = 62, right = 14, top = 118, bottom = 124 }   -- (0.35.1007: 20 more for the strip under the times)
PC.MINE_H = 72                   -- (0.35.666) the "your trades" lines under the times (0.35.669: four of them)
PC.PAD = 0.12                    -- room above the highest and under the lowest, as a share of the spread
PC.TICKS = 4                     -- time labels under the chart

-- Pure: an item's points, oldest first. e: its entry in the price store
-- ({ h = { at, price, at, price, ... } }, or the older { looks = { { price, at } } }, newest first).
function PC.Points(e)
    local out = {}
    if type(e) ~= "table" then return out end
    if type(e.h) == "table" and #e.h >= 2 then
        for i = 1, #e.h - 1, 2 do
            if tonumber(e.h[i]) and tonumber(e.h[i + 1]) then out[#out + 1] = { at = e.h[i], price = e.h[i + 1] } end
        end
    elseif type(e.looks) == "table" then
        for i = #e.looks, 1, -1 do
            local l = e.looks[i]
            if type(l) == "table" and tonumber(l.at) and tonumber(l.price) then out[#out + 1] = { at = l.at, price = l.price } end
        end
    elseif tonumber(e.price) and tonumber(e.at) then
        out[1] = { at = e.at, price = e.price }
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- Pure: first and last time, lowest and highest price. nil for no points.
function PC.Range(points)
    if not points or #points == 0 then return nil end
    local t0, t1, lo, hi = points[1].at, points[1].at, points[1].price, points[1].price
    for _, p in ipairs(points) do
        t0, t1 = math.min(t0, p.at), math.max(t1, p.at)
        lo, hi = math.min(lo, p.price), math.max(hi, p.price)
    end
    return t0, t1, lo, hi
end

-- Pure: the price at the bottom and at the top of the chart: the spread with
-- room around it (a flat price gets a tenth of itself each way), never under 0.
function PC.Axis(lo, hi, pad)
    local room = hi > lo and (hi - lo) * (pad or PC.PAD) or math.max(1, hi * 0.1)
    return math.max(0, lo - room), hi + room
end

-- Pure: where each point goes in a plot of w by h (x from the left, y from
-- the bottom). Time is to scale; one point alone sits in the middle.
function PC.Place(points, w, h, pad)
    local out = {}
    local t0, t1, lo, hi = PC.Range(points)
    if not t0 then return out end
    local bottom, top = PC.Axis(lo, hi, pad)
    for i, p in ipairs(points) do
        local x = (t1 > t0) and (p.at - t0) / (t1 - t0) * w or w / 2
        local y = (top > bottom) and (p.price - bottom) / (top - bottom) * h or h / 2
        out[i] = { x = x, y = y, at = p.at, price = p.price }
    end
    return out
end

-- Pure: your own trades of an item, as marks on its chart (0.35.530: "It
-- would be nice if we showed on the chart when we bought it, so we can just
-- see the price that we bought it at and then where it's currently at too,
-- like when we sell it"). From the trade ledger (Ledger.lua): what Flow
-- Trader bought (by item number), what Flow Auctions posted, what sold (the
-- sale letters name the item). -> { { at, price (each), kind = "buy" | "post" | "sale", qty } }, oldest first
function PC.Marks(entries, id, name)
    local out = {}
    for _, e in ipairs(entries or {}) do
        local mine = (e.id ~= nil and e.id == id) or (name ~= nil and e.name == name)
        local q = math.max(1, tonumber(e.qty) or 1)
        local at = tonumber(e.t)
        if mine and at then
            if e.kind == "buy" and tonumber(e.money) then
                out[#out + 1] = { at = at, price = -e.money / q, kind = "buy", qty = q }
            elseif e.kind == "post" and tonumber(e.each) then
                out[#out + 1] = { at = at, price = e.each, kind = "post", qty = q }
            elseif e.kind == "sale" and tonumber(e.bid) then
                out[#out + 1] = { at = at, price = e.bid / q, kind = "sale", qty = q }
            end
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end
PC.MARK_COLOR = { buy = { 0.25, 1, 0.25 }, post = { 0.7, 0.7, 0.7 }, sale = { 0.4, 0.8, 1 } }
PC.ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- (0.35.666) a round mark
PC.MARK_LEVEL = 10                                               -- your marks: this far over the plot (the price dots: PC.DOT_LEVEL)
PC.DOT_LEVEL = 2
PC.MARK_WORD = { buy = "You bought", post = "You posted", sale = "Sold" }

-- Pure: the average over the looks of the last `days`, and how many (nil: none).
function PC.AvgSince(points, now, days)
    local sum, n = 0, 0
    for _, p in ipairs(points or {}) do
        if p.at >= (now or 0) - days * 86400 then sum, n = sum + p.price, n + 1 end
    end
    if n == 0 then return nil, 0 end
    return sum / n, n
end
-- Pure: "Last 7 days 12s (4 looks), 30 days 15s (9 looks)."
function PC.AvgLine(points, now, coin)
    coin = coin or tostring
    local a7, n7 = PC.AvgSince(points, now, 7)
    local a30, n30 = PC.AvgSince(points, now, 30)
    local parts = {}
    if a7 then parts[#parts + 1] = string.format("last 7 days %s (%d look%s)", coin(math.floor(a7 + 0.5)), n7, n7 == 1 and "" or "s") end
    if a30 then parts[#parts + 1] = string.format("30 days %s (%d)", coin(math.floor(a30 + 0.5)), n30) end
    if #parts == 0 then return nil end
    return "Average: " .. table.concat(parts, ", ") .. "."
end

-- Pure: now, lowest, highest, average, and the change from the first to the
-- last look as a share (0.25 = up a quarter; nil with one look).
function PC.Stats(points)
    if not points or #points == 0 then return nil end
    local _, _, lo, hi = PC.Range(points)
    local sum = 0
    for _, p in ipairs(points) do sum = sum + p.price end
    local first, last = points[1].price, points[#points].price
    return { now = last, low = lo, high = hi, avg = sum / #points, looks = #points,
             change = (#points > 1 and first > 0) and (last - first) / first or nil }
end

-- Pure: "up 25%", "down 8%", "unchanged".
function PC.ChangeText(change)
    if not change then return nil end
    local pct = math.floor(math.abs(change) * 100 + 0.5)
    if pct == 0 then return "unchanged" end
    return string.format("%s %d%%", change > 0 and "up" or "down", pct)
end

-- Pure: how long a stretch is, in words.
function PC.Span(seconds)
    seconds = math.max(0, seconds or 0)
    if seconds < 3600 then return string.format("%d min", math.floor(seconds / 60)) end
    if seconds < 2 * 86400 then return string.format("%d h", math.floor(seconds / 3600)) end
    return string.format("%d days", math.floor(seconds / 86400))
end

-- Pure: the times to label under the chart: `n` of them, evenly spread from
-- the first look to the last, each with where it sits (0..1). One look: one label.
function PC.Ticks(t0, t1, n)
    if not t0 then return {} end
    if t1 <= t0 then return { { at = t0, share = 0.5 } } end
    local out = {}
    for i = 0, n - 1 do
        local share = i / (n - 1)
        out[#out + 1] = { at = t0 + (t1 - t0) * share, share = share }
    end
    return out
end

-- A time as the label under the chart: the hour when the whole chart is
-- within two days, the day otherwise.
function PC.Stamp(at, span)
    if (span or 0) < 2 * 86400 then return date("%d %b %H:%M", at) end
    return date("%d %b", at)
end

local money = ns.Money
local function nameOf(id)
    local name = (ns.api and ns.api.ItemInfo or GetItemInfo)(id)
    return name or ("item " .. tostring(id))
end


-- (0.35.1007) Pure: the strip under the chart for what you point at, one line. "The dots with prices are
-- very valuable, but the tooltip is in the top left corner and the chart is in the centre, hard to
-- correlate: when I hover a dot, show its details in a strip under the chart."
-- what: { at, price } (a look: the cheapest listed then) or { mark = { kind, at, price, qty } };
-- post: the post's record (PostLog.lua) for a "you posted" mark; now: time(); coin: copper -> text.
PC.HINT = "|cff888888Point at a dot or a mark: what it was shows here.|r"
function PC.DotText(what, post, now, coin)
    coin = coin or tostring
    if not what then return PC.HINT end
    local m = what.mark
    local at = m and m.at or what.at
    local when = string.format("%s (%s ago)", date("%d %b %Y, %H:%M", at or 0), PC.Span((now or 0) - (at or 0)))
    if not m then
        return string.format("|cffffd100%s each|r  %s: the cheapest anyone listed it at, in Flow's look at the auction house (not a sale).",
            coin(math.floor((what.price or 0) + 0.5)), when)
    end
    local price = coin(math.floor((m.price or 0) + 0.5))
    if m.kind == "post" then
        local by = post and post.src and (post.src == "flow" and "by Flow Auctions" or "in the game's window") or nil
        local hrs = post and post.hrs and (post.hrs .. " h") or nil
        local head = string.format("|cffb3b3b3You posted %d at %s each|r  %s%s", m.qty or 1, price, when,
            (by or hrs) and (" (" .. table.concat({ by, hrs }, ", ") .. ")") or "")
        local PLg = ns.postLog
        local fate = PLg and PLg.Outcome and PLg.Outcome(post) or nil
        return head .. ": " .. ((fate and fate ~= "") and fate or "what became of it isn't known (no post record)")
    elseif m.kind == "sale" then
        return string.format("|cff66ccffSold %d at %s each|r  %s (when the letter was read, after the house's cut)", m.qty or 1, price, when)
    end
    return string.format("|cff40ff40%s %d at %s each|r  %s", PC.MARK_WORD[m.kind] or tostring(m.kind), m.qty or 1, price, when)
end
-- Puts what you point at in the strip (nil: the hint again).
function PC.Point(f, what)
    if not (f and f.strip) then return end
    local post
    if what and what.mark and what.mark.kind == "post" then
        local PLg = ns.postLog
        local ok, p = pcall(function() return PLg and PLg.Near and PLg.Near(PC.item, what.mark.at) end)
        post = ok and p or nil
    end
    f.strip:SetText(PC.DotText(what, post, time(), money))
end
-- The words above the chart. -> title line, stats line (or a line saying why there's no chart).
function PC.Words(id, points, now)
    local s = PC.Stats(points)
    if not s then
        return nameOf(id), "No auction price yet. Flow notes one each time you open the auction house and this item is listed."
    end
    local t0, t1 = PC.Range(points)
    local head = string.format("%s: |cffffd100%s|r each, %s ago", nameOf(id), money(s.now), PC.Span((now or time()) - t1))
    if s.looks == 1 then
        return head, "One look so far. The chart grows a point each time Flow reads the auction house."
    end
    local change = PC.ChangeText(s.change)
    local avg = PC.AvgLine(points, now or time(), money)
    return head, string.format("Low %s, high %s, average %s. %d looks over %s%s.%s", money(s.low), money(s.high), money(s.avg),
        s.looks, PC.Span(t1 - t0), change and (": " .. change) or "", avg and ("\n" .. avg) or "")
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function cfg()
    ns.db.ah = ns.db.ah or {}
    return ns.db.ah
end

local function build()
    local f = CreateFrame("Frame", "FlowPrices", UIParent)
    f:SetSize(PC.W, PC.H)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Prices", "Interface\\Icons\\INV_Misc_Coin_01")
    f:EnableMouse(true)
    local p = cfg().chartPoint
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(cfg, "chartPoint"), true)
    tinsert(UISpecialFrames, "FlowPrices")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.close = close
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOPLEFT", 10, -32); f.title:SetPoint("TOPRIGHT", -10, -32)
    f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
    f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.stats:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4); f.stats:SetPoint("TOPRIGHT", f.title, "BOTTOMRIGHT", 0, -4)
    f.stats:SetJustifyH("LEFT"); f.stats:SetTextColor(0.75, 0.75, 0.75)
    -- The plot: where the lines and dots live.
    local P = PC.PLOT
    f.plot = CreateFrame("Frame", nil, f)
    f.plot:SetPoint("TOPLEFT", P.left, -P.top)
    f.plot:SetPoint("BOTTOMRIGHT", -P.right, P.bottom)
    f.plot.bg = f.plot:CreateTexture(nil, "BACKGROUND")
    f.plot.bg:SetAllPoints()
    f.plot.bg:SetColorTexture(0, 0, 0, 0.35)
    f.lines, f.dots, f.grid, f.priceLabels, f.timeLabels = {}, {}, {}, {}, {}
    -- (0.35.666) "Maybe we have a section at the bottom that's like custom to me and what I've done in my
    -- trading ... cost basis and profit": your trades of the item (Ledger.lua L.ItemStats).
    f.mine = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.mine:SetPoint("BOTTOMLEFT", 10, 8); f.mine:SetPoint("BOTTOMRIGHT", -10, 8)
    f.mine:SetHeight(PC.MINE_H - 8)
    f.mine:SetJustifyH("LEFT"); f.mine:SetJustifyV("BOTTOM")
    f.mine:SetTextColor(0.6, 0.85, 1)
    -- (0.35.1007) The strip: what the dot or mark you point at was, right under the chart's times.
    f.strip = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.strip:SetPoint("TOPLEFT", f.plot, "BOTTOMLEFT", -PC.PLOT.left + 10, -22)
    f.strip:SetPoint("TOPRIGHT", f.plot, "BOTTOMRIGHT", PC.PLOT.right - 10, -22)
    f.strip:SetHeight(28)
    f.strip:SetJustifyH("LEFT"); f.strip:SetJustifyV("TOP")
    f.strip:SetText(PC.HINT)
    return f
end

local function line(f, i)
    local l = f.lines[i]
    if not l then
        l = f.plot:CreateLine(nil, "ARTWORK")
        l:SetThickness(2)
        f.lines[i] = l
    end
    return l
end
local function dot(f, i)
    local d = f.dots[i]
    if not d then
        d = CreateFrame("Frame", nil, f.plot)
        d:SetSize(9, 9)
        d:SetFrameLevel(f.plot:GetFrameLevel() + PC.DOT_LEVEL)   -- (under your marks)
        d.tex = d:CreateTexture(nil, "OVERLAY")
        d.tex:SetPoint("CENTER"); d.tex:SetSize(5, 5)
        d:EnableMouse(true)
        -- (0.35.1007) What it was goes in the strip right under the chart, not a tooltip far away.
        d:SetScript("OnEnter", function(self)
            if not self.at then return end
            self.tex:SetSize(8, 8)
            PC.Point(f, { at = self.at, price = self.price })
        end)
        d:SetScript("OnLeave", function(self) self.tex:SetSize(5, 5); PC.Point(f, nil) end)
        f.dots[i] = d
    end
    return d
end
PC._Dot = dot   -- (tests)
local function label(list, f, i)
    local t = list[i]
    if not t then
        t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetTextColor(0.6, 0.6, 0.6)
        list[i] = t
    end
    return t
end

-- Draws item `id` (or what it showed last).
function PC:Fill()
    local f = PC.frame
    if not f then return end
    local id = PC.item
    local AH = ns.auction
    local e
    if AH and AH.Prices and id then
        local ok, prices = pcall(AH.Prices, AH)
        e = ok and type(prices) == "table" and prices[id] or nil
    end
    local points = PC.Points(e)
    local title, stats = PC.Words(id, points, time())
    -- (0.35.667) How many were listed at the last whole read.
    local okSup, sup = pcall(function() return AH and AH.SupplyLine and AH.SupplyLine(e, time()) end)
    if okSup and sup then stats = stats .. "\nListed: " .. sup end
    -- (0.35.530) Your own buys, posts and sales of it, on the same axes.
    local ledger = ns.db and ns.db.ledger
    local okM, marks = pcall(PC.Marks, ledger and ledger.entries, id, nameOf(id))
    marks = okM and marks or {}
    if #marks > 0 then
        stats = stats .. "\n|cff40ff40o|r you bought   |cffb3b3b3o|r you posted   |cff66ccffo|r sold   (point at a mark)"
    end
    f.title:SetText(title)
    if f.strip then f.strip:SetText(PC.HINT) end
    f.stats:SetText(stats)
    local L = ns.ledger
    local okS, st = pcall(function() return L and L.ItemStats and L.ItemStats(ledger and ledger.entries, nameOf(id)) end)
    local mine = okS and L and L.StatsLines(st, money) or {}
    f.mine:SetText(#mine > 0 and table.concat(mine, "\n") or "|cff888888You haven't traded this one yet.|r")
    local w, h = f.plot:GetWidth(), f.plot:GetHeight()
    if not w or w <= 0 then w, h = PC.W - PC.PLOT.left - PC.PLOT.right, PC.H - PC.PLOT.top - PC.PLOT.bottom end
    local all = {}
    for _, p in ipairs(points) do all[#all + 1] = p end
    for _, m in ipairs(marks) do all[#all + 1] = m end
    local placedAll = PC.Place(all, w, h)
    local placed = {}
    for i = 1, #points do placed[i] = placedAll[i] end
    f.marks = f.marks or {}
    for i = 1, math.max(#f.marks, #marks) do
        local m, pm = marks[i], placedAll[#points + i]
        local d = f.marks[i]
        if m and pm then
            if not d then
                -- (0.35.666) Above the price dots, as round marks with a dark edge: "the nice circle, you bought,
                -- you posted, and sold ... just don't show up. I think they're just on the wrong Z index ... there's
                -- like a square overlapping it." They were squares, under the price dots made after them.
                d = CreateFrame("Frame", nil, f.plot)
                d:SetSize(13, 13)
                d:SetFrameLevel(f.plot:GetFrameLevel() + PC.MARK_LEVEL)
                d.edge = d:CreateTexture(nil, "OVERLAY", nil, 1)
                d.edge:SetPoint("CENTER"); d.edge:SetSize(11, 11)
                d.edge:SetTexture(PC.ROUND); d.edge:SetVertexColor(0, 0, 0, 0.9)
                d.tex = d:CreateTexture(nil, "OVERLAY", nil, 2)
                d.tex:SetPoint("CENTER"); d.tex:SetSize(8, 8)
                d.tex:SetTexture(PC.ROUND)
                d:EnableMouse(true)
                d:SetScript("OnEnter", function(self)
                    if self.mark then PC.Point(f, { mark = self.mark }) end
                end)
                d:SetScript("OnLeave", function() PC.Point(f, nil) end)
                f.marks[i] = d
            end
            local col = PC.MARK_COLOR[m.kind] or { 1, 1, 1 }
            d.tex:SetVertexColor(col[1], col[2], col[3], 1)
            d:ClearAllPoints()
            d:SetPoint("CENTER", f.plot, "BOTTOMLEFT", pm.x, pm.y)
            d.mark = m
            d:Show()
        elseif d then
            d:Hide()
        end
    end
    local c = ns.theme.arrow or { 1, 0.6, 0.1 }
    for i = 1, math.max(#f.lines, #placed - 1) do
        local a, b = placed[i], placed[i + 1]
        if a and b then
            local l = line(f, i)
            l:SetColorTexture(c[1], c[2], c[3], 0.95)
            l:SetStartPoint("BOTTOMLEFT", f.plot, a.x, a.y)
            l:SetEndPoint("BOTTOMLEFT", f.plot, b.x, b.y)
            l:Show()
        elseif f.lines[i] then
            f.lines[i]:Hide()
        end
    end
    for i = 1, math.max(#f.dots, #placed) do
        local p = placed[i]
        if p then
            local d = dot(f, i)
            d:ClearAllPoints()
            d:SetPoint("CENTER", f.plot, "BOTTOMLEFT", p.x, p.y)
            d.tex:SetColorTexture(1, 0.9, 0.5, 1)
            d.at, d.price = p.at, p.price
            d:Show()
        elseif f.dots[i] then
            f.dots[i]:Hide()
        end
    end
    -- Price lines across (bottom, middle, top of the axis) with their prices,
    -- and the times underneath.
    local t0, t1, lo, hi = PC.Range(all)   -- (with your marks: the axes they're drawn on)
    local bottom, top = 0, 0
    if t0 then bottom, top = PC.Axis(lo, hi) end
    for i = 1, 3 do
        local share = (i - 1) / 2
        local g = f.grid[i]
        if not g then
            g = f.plot:CreateTexture(nil, "BORDER")
            g:SetColorTexture(1, 1, 1, 0.08)
            g:SetHeight(1)
            f.grid[i] = g
        end
        g:ClearAllPoints()
        g:SetPoint("BOTTOMLEFT", f.plot, "BOTTOMLEFT", 0, h * share)
        g:SetPoint("BOTTOMRIGHT", f.plot, "BOTTOMRIGHT", 0, h * share)
        g:SetShown(t0 ~= nil)
        local t = label(f.priceLabels, f, i)
        t:ClearAllPoints()
        t:SetPoint("RIGHT", f.plot, "BOTTOMLEFT", -5, h * share)
        t:SetText(t0 and money(math.floor(bottom + (top - bottom) * share + 0.5)) or "")
    end
    local ticks = PC.Ticks(t0, t1, PC.TICKS)
    for i = 1, math.max(#f.timeLabels, #ticks) do
        local tk = ticks[i]
        local t = (tk or f.timeLabels[i]) and label(f.timeLabels, f, i)
        if t then
            t:ClearAllPoints()
            if tk then
                local anchor = tk.share <= 0 and "TOPLEFT" or (tk.share >= 1 and "TOPRIGHT" or "TOP")
                t:SetPoint(anchor, f.plot, "BOTTOMLEFT", w * tk.share, -5)
                t:SetText(PC.Stamp(tk.at, t1 - t0))
            else
                t:SetText("")
            end
        end
    end
end

function PC:Show(id)
    if not id then return false end
    PC.item = id
    PC.frame = PC.frame or build()
    PC.frame:Show()
    PC:Fill()
    return true
end
function PC._Frame() return PC.frame end

-- Alt + click on an item opens its chart (bags, chat links, the auction
-- house: whatever hands the game a modified click on an item).
function PC.ClickOn() return cfg().chartClick ~= false end
-- Pure: an item's number, from its number or its link (nil: not an item).
function PC.ItemId(item)
    if type(item) == "number" then return item end
    return type(item) == "string" and tonumber(item:match("item:(%d+)")) or nil
end
-- Pure: is this the click that opens the chart? Alt alone, on an item (its link or number).
function PC.IsChartClick(item, alt, ctrl, shift, on)
    if not on or not alt or ctrl or shift then return nil end
    return PC.ItemId(item)
end
-- The keys held at a click: Alt, Ctrl, Shift. (Of Flow's own, so a self-test can say what's held.)
function PC.Held()
    return IsAltKeyDown() and true or false, IsControlKeyDown() and true or false, IsShiftKeyDown() and true or false
end

-- Alt + click on an item in Flow's own windows (26.52.68). "I'd love to be able to alt-click on them and
-- open up the price history for that item, and it doesn't work. Now I can go find it in my bags and then
-- alt-click it." One rule for every list that shows an item (docs/UI.md):
--   ns.priceChart.AltClick(region, itemOf)   itemOf(region) -> the item's number or link now, or nil
-- region: a row or a button of Flow's, never a secure one. Call it after its own click is set: with Alt
-- alone held the chart opens INSTEAD of what a click does there, so it can't also post, buy or sell. Any
-- other click, a region that shows no item now, or the setting off: its own click, as before.
function PC.AltClick(region, itemOf)
    region.flowChartItem = itemOf
    local script = region:GetObjectType() == "Button" and "OnClick" or "OnMouseUp"
    local own = region:GetScript(script)
    region:SetScript(script, function(self, button, ...)
        if button == nil or button == "LeftButton" then
            local alt, ctrl, shift = PC.Held()
            local id = alt and PC.IsChartClick(itemOf(self), alt, ctrl, shift, PC.ClickOn())
            if id then PC:Show(id) return end
        end
        if own then return own(self, button, ...) end
    end)
    return region
end
-- Does Alt + click open the chart on what a tooltip belongs to? A region of Flow's given PC.AltClick (and not
-- greyed: a greyed button takes no clicks), a bag slot, or a row of the auction house's own lists. Anywhere
-- else (an action button, one of Flow's secure ones) the tooltip doesn't promise it.
function PC.WorksOn(owner, id)
    if not (PC.ClickOn() and type(owner) == "table") then return false end
    if owner.flowChartItem then
        if owner.IsEnabled and not owner:IsEnabled() then return false end
        local mine = PC.ItemId(owner.flowChartItem(owner))
        return mine ~= nil and (id == nil or mine == id)
    end
    if owner.GetBagID and owner:GetBagID() ~= nil then return true end
    local at = owner
    for _ = 1, 4 do
        if type(at) ~= "table" then return false end
        if at.flowChartHook then return true end
        at = at.GetParent and at:GetParent() or nil
    end
    return false
end
-- The words for a tooltip that isn't the item's own (that one says it under Ctrl: Auction.lua). nil: not there.
PC.HINT_CLICK = "Alt + click: its price chart (Flow Prices)."
function PC.ClickHint(owner) return PC.WorksOn(owner) and PC.HINT_CLICK or nil end
if hooksecurefunc and type(HandleModifiedItemClick) == "function" then
    hooksecurefunc("HandleModifiedItemClick", function(link)
        local ok, id = pcall(PC.IsChartClick, link, IsAltKeyDown(), IsControlKeyDown(), IsShiftKeyDown(), PC.ClickOn())
        if ok and id then pcall(PC.Show, PC, id) end
    end)
end

-------------------------------------------------------------------------------
-- Alt + click in the auction house's own lists (0.35.530). "When I'm under
-- the auctions tab ... when I alt click on these things, they do not show the
-- chart. I have to shift click the item into my chat and then alt click it."
-- Those lists' rows don't hand the game a modified item click, so Flow hooks
-- each row as the list draws it (after the game's own click: nothing of the
-- game's is changed) and reads the item from what the row shows.
-------------------------------------------------------------------------------
PC.AH_LISTS = { "AuctionsFrame.AllAuctionsList", "AuctionsFrame.BidsList", "AuctionsFrame.ItemList", "AuctionsFrame.CommoditiesList",
                "BrowseResultsFrame.ItemList", "ItemBuyFrame.ItemList", "CommoditiesBuyFrame.ItemList" }
PC.ahHooked, PC.ahLists = 0, {}
-- Pure: an item number from what an auction list row holds (its data).
function PC.RowItem(data)
    if type(data) ~= "table" then return nil end
    local link = data.itemLink or (data.info and data.info.itemLink)
    if type(link) == "string" then
        local id = tonumber(link:match("item:(%d+)"))
        if id then return id end
    end
    local key = data.itemKey or (data.info and data.info.itemKey)
    return type(key) == "table" and tonumber(key.itemID) or nil
end
local function rowClicked(row)
    if not (PC.ClickOn() and IsAltKeyDown() and not IsControlKeyDown() and not IsShiftKeyDown()) then return end
    local data = row.rowData or row.elementData or (row.GetElementData and select(2, pcall(row.GetElementData, row)))
    local id = PC.RowItem(data)
    if id then pcall(PC.Show, PC, id) end
end
local function hookRow(row)
    if not row or row.flowChartHook or not row.HookScript then return end
    row.flowChartHook = true
    PC.ahHooked = PC.ahHooked + 1
    pcall(row.HookScript, row, "OnMouseUp", rowClicked)
end
function PC.HookAuctionLists()
    local ah = _G.AuctionHouseFrame
    if not ah then return 0 end
    local n = 0
    for _, path in ipairs(PC.AH_LISTS) do
        local list = ah
        for part in path:gmatch("[^%.]+") do list = type(list) == "table" and list[part] or nil end
        local box = type(list) == "table" and list.ScrollBox or nil
        if box and not box.flowChartHooked and ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
            local ok = pcall(ScrollUtil.AddInitializedFrameCallback, box, function(_, frame) hookRow(frame) end, PC, true)
            if ok then
                box.flowChartHooked = true
                PC.ahLists[#PC.ahLists + 1] = path
                n = n + 1
            end
        end
    end
    if n > 0 then ns:Log("ah", "Alt + click opens Flow Prices from the auction house's lists: " .. table.concat(PC.ahLists, ", ")) end
    return n
end
ns:On("AUCTION_HOUSE_SHOW", function() C_Timer.After(0.5, function() pcall(PC.HookAuctionLists) end) end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "auctions",
        label = "Alt + click an item: its auction price chart",
        note = "(Flow Prices)",
        tip = "Alt + click on an item in your bags, in chat, at the auction house or in one of Flow's own lists opens Flow Prices: the cheapest buyout Flow saw "
            .. "at each visit to the auction house, drawn over time. Also a click on a line of Flow Banker's Auction prices, and /flow price <item>.",
        get = function() return PC.ClickOn() end,
        set = function(on) cfg().chartClick = on and true or false end,
    })
end

ns.commands.price = function(arg)
    local AH = ns.auction
    local id = AH and AH.ItemId and AH.ItemId(arg or "")
    if not id then
        ns:Print("/flow price <item>: shift-click the item into the chat line, or type its name once you've seen it. Or Alt + click an item.")
        return
    end
    PC:Show(id)
end

ns:Register("help", "prices", { order = 57.5, title = "Flow Prices", lines = {
    "An item's auction price over time, as a chart: the cheapest buyout (each) Flow saw at each visit to the auction house.",
    "Open it: Alt + click an item (bags, chat, auction house, Flow's own lists), click a line in Flow Banker's Auction prices, or /flow price <item>.",
    "Time runs to scale: scans close together sit close together. Point at a dot or a mark: what it was shows in the strip under the chart.",
    "It only knows what Flow saw on this realm and faction while you had the auction house open.",
} })
