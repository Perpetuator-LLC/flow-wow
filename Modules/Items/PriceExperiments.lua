-------------------------------------------------------------------------------
-- Flow - Items/PriceExperiments.lua
-- Flow Price Experiments (0.35.1011): a developer's view of how Flow prices and what it learns.
--
-- "I'm not convinced you're really doing these pricing experiments: can I have a window that shows the
-- pricing experiments and the data we're collecting? It doesn't need to be exposed to players: behind a
-- developer setting." Shown only in developer mode (ns.Dev, Core.lua; Flow Settings, More; /flow dev on).
--
-- What it says, read from the code and the saved data, not from hopes:
--   * the answer first: Flow learns prices by itself since 26.52.69 (PriceLearn.lua), by where they stand in the
--     listings; your own price or an experiment's planned price wins. Before, the only rule that
--     moves a price by itself (P.Raise: more after a sale within minutes of posting) waits for the game's
--     "A buyer has been found" line; how often that was heard is counted here;
--   * the experiments you started (/flow exp, Experiments.lua) with each item's posts and what came of them;
--   * each thing Flow would post now: the price it asks, where that came from (Flow's, yours, an
--     experiment's), the cheapest seen and how old, the last read's book (10/25/50% prices, how many listed)
--     and how your own posts of it went;
--   * the latest posts (PostLog.lua): the book beside each, what became of it.
--   /flow priceexp     opens it (developer mode only)
-------------------------------------------------------------------------------
local _, ns = ...
local PX = {}
ns.priceExperiments = PX

PX.W, PX.H = 640, 480
PX.POSTS = 15

local money = ns.Money

-- Pure: the answer to "are experiments running?". s: { exps, active, expPosts, posts, heard, raised }
function PX.Answer(s)
    s = s or {}
    local out = { "|cffffd100Are pricing experiments running?|r" }
    if (s.exps or 0) == 0 then
        out[#out + 1] = "No. None has been started (/flow exp start <name> | <hypothesis>)."
    else
        out[#out + 1] = string.format("Only the ones you start: %d experiment(s), %d still on, %d post(s) kept with them.",
            s.exps, s.active or 0, s.expPosts or 0)
    end
    out[#out + 1] = "Besides those, Flow learns by itself (26.52.69, /flow pricing): each row asks the price that has earned you most, by what"
        .. " sold and what came back, and a few of a stack go up a step dearer to find out. Your own price (typed in the row), an experiment's"
        .. " and a Flow Price Ladder's rung still win. With learning off, or no fresh look at the item's listings: 1% under the cheapest."
    out[#out + 1] = string.format("The one rule that moves a price by itself, asking more after a sale within minutes of posting, waits for"
        .. " the game's \"A buyer has been found\" line: heard %d time(s) in %d post(s) kept; %d item(s) raised.",
        s.heard or 0, s.posts or 0, s.raised or 0)
    if (s.posts or 0) > 0 and (s.heard or 0) == 0 then
        out[#out + 1] = "|cffff9933Never heard: on this client the sale notice doesn't reach Flow as a chat line, so that rule has never fired"
            .. " and every outcome comes from the mailbox's letters (their time is when the mailbox was read). Since 0.35.1011 the"
            .. " auction house's own notices are logged too ([ah] notice) to find where it comes.|r"
    end
    return out
end

-- Pure: where a row's price came from. row: Posting.lua P.List's row.
function PX.Source(row)
    if not row then return "?" end
    if row.held then return "an experiment's planned price" end
    if row.rung then return string.format("a ladder's rung %d of %d", row.rungI or 0, row.rungN or 0) end
    if row.yours then return "your price (typed in the row; kept until you reset it)" end
    if row.resale then return "not under what you paid (bought to resell)" end
    return "Flow's"
end

-- Pure: one item's lines. row: P.List's row; book: the last read's summary (AuctionBook: p10, p25, p50, u, mn, t);
-- st: PostLog's PL.ItemStats; now: time(); coin.
function PX.ItemLines(row, book, st, now, coin)
    coin = coin or money
    local out = {}
    out[#out + 1] = string.format("|cffffffff%s|r x%d: asks %s each, %s.", tostring(row.name), row.count or 1, coin(row.each or 0), PX.Source(row))
    local parts = {}
    if row.flowEach and row.flowEach ~= row.each then parts[#parts + 1] = "Flow's own price " .. coin(row.flowEach) end
    if row.seen then
        parts[#parts + 1] = string.format("cheapest seen %s%s", coin(row.seen),
            row.seenAt and string.format(" (%s ago)", ns.auction and ns.auction.Ago and ns.auction.Ago(now - row.seenAt) or "?") or "")
    else
        parts[#parts + 1] = "no price seen"
    end
    if (row.raise or 0) > 0 then parts[#parts + 1] = string.format("raised %d%%", math.floor(row.raise * 100 + 0.5)) end
    out[#out + 1] = "    " .. table.concat(parts, "; ")
    if book and (book.u or 0) > 0 then
        local under = row.each and book.mn and row.each < book.mn
        out[#out + 1] = string.format("    last read%s: cheapest %s, 10%% %s, 25%% %s, median %s, %d listed%s", book.t and (" " .. date("%d %b %H:%M", book.t)) or "",
            coin(book.mn or 0), coin(book.p10 or 0), coin(book.p25 or 0), coin(book.p50 or 0), book.u,
            under and string.format(" |cffff9933(this price is %d%% under the cheapest)|r", math.floor((1 - row.each / book.mn) * 100 + 0.5)) or "")
    end
    if st and (st.posts or 0) > 0 then
        local med = #st.heard > 0 and st.heard[math.floor((#st.heard + 1) / 2)] or nil
        out[#out + 1] = string.format("    your posts in 30 days: %d; a day old: %d, of those a buyer within 24 h: %d%s%s", st.posts, st.old, st.in24,
            med and string.format("; first buyer median %.1f h", med) or "",
            #st.cut > 0 and string.format("; undercut median %d min", math.floor(st.cut[math.floor((#st.cut + 1) / 2)])) or "")
    end
    return out
end

-- Everything, read now. -> lines
function PX.Lines()
    local out = {}
    local X, P, PL, AH = ns.experiments, ns.posting, ns.postLog, ns.auction
    local now = time()
    -- The counts behind the answer.
    local s = { exps = 0, active = 0, expPosts = 0, posts = 0, heard = 0, raised = 0 }
    local es = ns.db and ns.db.exps
    if es and es.list then
        for _, e in pairs(es.list) do s.exps = s.exps + 1; if not e.ended then s.active = s.active + 1 end end
        s.expPosts = #(es.posts or {})
    end
    local list = ns.db and ns.db.postLog and ns.db.postLog.list or {}
    s.posts = #list
    for _, p in ipairs(list) do if p.heard then s.heard = s.heard + 1 end end
    for _, rec in pairs(ns.db and ns.db.ah and ns.db.ah.posts or {}) do if (rec.fast or 0) > 0 then s.raised = s.raised + 1 end end
    for _, l in ipairs(PX.Answer(s)) do out[#out + 1] = l end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100The experiments you started|r (/flow exp)"
    local okX, xl = pcall(function() return X and X.Lines and X.Lines() end)
    for i, l in ipairs(okX and xl or {}) do if i > 1 then out[#out + 1] = l end end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100What Flow would post now, and the data behind each price|r"
    local okP, rows = pcall(function() return P and P.List and P.List() or {} end)
    rows = okP and rows or {}
    if #rows == 0 then out[#out + 1] = "  nothing in your bags for the auction house" end
    for _, row in ipairs(rows) do
        local book
        local okB, e = pcall(function() return AH and AH.Entry and AH.Entry(row.id) end)
        if okB and type(e) == "table" and type(e.b) == "table" then book = e.b[#e.b] end
        local okS, st = pcall(function() return PL and PL.Stats and PL.Stats(row.id, now, now - 30 * 86400) end)
        for _, l in ipairs(PX.ItemLines(row, book, okS and st or nil, now, money)) do out[#out + 1] = "  " .. l end
    end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100What Flow has learned to ask|r (/flow pricing)"
    local okN, nl = pcall(function() return ns.priceLearn and ns.priceLearn.Lines() end)
    for _, l in ipairs(okN and nl or {}) do out[#out + 1] = l end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100Your auctions, as the house lists them|r (read at each visit: up, or sold and waiting for the mail)"
    local okO, ol = pcall(function() return ns.ownedAuctions and ns.ownedAuctions.Lines() end)
    for _, l in ipairs(okO and ol or {}) do out[#out + 1] = l end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100Flow Price Ladders|r (/flow ladder): each rung and what came of it"
    local okD, dl = pcall(function() return ns.priceLadder and ns.priceLadder.Lines() end)
    for _, l in ipairs(okD and dl or {}) do out[#out + 1] = l end
    out[#out + 1] = " "
    out[#out + 1] = "|cffffd100The latest posts|r (/flow posts)"
    local okL, pl = pcall(function() return PL and PL.Lines and PL.Lines(PX.POSTS) end)
    for _, l in ipairs(okL and pl or {}) do out[#out + 1] = l end
    return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame
local function build()
    local f = CreateFrame("Frame", "FlowPriceExperiments", UIParent)
    f:SetSize(PX.W, PX.H)
    f:SetPoint("CENTER")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Price Experiments", "Interface\\Icons\\INV_Misc_Coin_02")
    f:EnableMouse(true)
    ns:MakeMovable(f, {}, true)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close
    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 10, -32)
    f.scroll:SetPoint("BOTTOMRIGHT", -30, 10)
    f.body = CreateFrame("Frame", nil, f.scroll)
    f.body:SetSize(PX.W - 44, 10)
    f.scroll:SetScrollChild(f.body)
    f.text = f.body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT")
    f.text:SetWidth(PX.W - 44)
    f.text:SetJustifyH("LEFT"); f.text:SetJustifyV("TOP")
    tinsert(UISpecialFrames, "FlowPriceExperiments")
    f:Hide()
    return f
end

function PX:Fill()
    if not frame then return end
    local ok, lines = pcall(PX.Lines)
    frame.text:SetText(ok and table.concat(lines, "\n") or ("|cffff7070Couldn't read it: " .. tostring(lines) .. "|r"))
    frame.body:SetHeight(math.max(10, frame.text:GetStringHeight() + 10))
end
-- Opens it (developer mode only). -> shown
function PX:Open()
    if not ns.Dev() then
        ns:Print("Flow Price Experiments is a developer's view: /flow dev on (or five taps on the button at the bottom of Flow Settings) shows it.")
        return false
    end
    frame = frame or build()
    frame:Show()
    PX:Fill()
    return true
end
function PX._Frame() return frame end

ns.commands.priceexp = function()
    if frame and frame:IsShown() then frame:Hide() return end
    PX:Open()
end
