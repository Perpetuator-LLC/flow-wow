-------------------------------------------------------------------------------
-- Flow's trade ledger: did buying to resell make money? (0.35.506)
--
-- "Are you recording the mail from the auction house and tracking if we are
-- actually making money with your suggestions? Recent AH buy + arbitrage
-- seemed to lose money, can you check? Perhaps not all sold yet?"
--
-- Until now, no: Flow Trader printed what it bought and kept nothing, and a
-- sale was only counted (Posting.lua), without its money. So it couldn't be
-- checked. From here on Flow keeps, for this character:
--   * every purchase made through Flow Trader (item, how many, what it cost);
--   * every auction house letter in your mailbox that carries an invoice,
--     read when the mailbox is open (only read, never taken): a sale (what
--     it paid you after the house's cut) and a purchase you won.
-- /flow trades (also in the diagnostics) sets them against each other, item
-- by item: bought, sold so far, still unsold, and the money so far. Only what
-- was bought through Flow Trader counts as "bought"; a sale counts against
-- it up to that many (the rest is what you gathered yourself).
--
-- A letter is told from one seen at the last look by what's in it, so two
-- letters alike in every way (same item, buyer and price) that arrive and
-- are emptied between two looks can be missed.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = {}
ns.ledger = L

L.MAX = 500   -- entries kept

ns:OnLoad(function(saved)
    saved.ledger = saved.ledger or {}
end)
ns:PerCharacter("ledger")
local function store()
    ns.db.ledger = ns.db.ledger or {}
    local s = ns.db.ledger
    s.entries = s.entries or {}
    s.inbox = s.inbox or {}
    return s
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- How many a letter's subject says: "Auction successful: Linen Cloth (20)" -> 20; none: 1.
function L.SubjectCount(subject)
    local n = type(subject) == "string" and subject:match("%((%d+)%)%s*$")
    return tonumber(n) or 1
end

-- What a letter is, as one string (to tell it from the ones seen before).
function L.Key(kind, item, player, bid, deposit, cut, subject)
    return table.concat({ tostring(kind), tostring(item), tostring(player), tostring(bid), tostring(deposit), tostring(cut), tostring(subject) }, "|")
end

-- The letters that are new: { [key] = how many more than at the last look }.
function L.NewOnes(now, last)
    local out = {}
    for key, n in pairs(now or {}) do
        local more = n - ((last or {})[key] or 0)
        if more > 0 then out[key] = more end
    end
    return out
end

-- Item by item, in time order: what was bought through Flow Trader, and what
-- of it has sold. entries: { { t, kind = "buy" | "sale", name, qty, money } }
-- (money: copper, a purchase negative).
--   -> rows = { { name, bought, spent, sold, earned, left, net } } (the worst first), totals
function L.Summary(entries)
    local list = {}
    for i, e in ipairs(entries or {}) do list[i] = e end
    table.sort(list, function(a, b) return (a.t or 0) < (b.t or 0) end)
    local by, rows = {}, {}
    for _, e in ipairs(list) do
        local name = e.name
        if name and e.kind == "buy" then
            local r = by[name]
            if not r then
                r = { name = name, bought = 0, spent = 0, sold = 0, earned = 0, stock = 0 }
                by[name] = r
                rows[#rows + 1] = r
            end
            local q = e.qty or 1
            r.bought, r.stock, r.spent = r.bought + q, r.stock + q, r.spent - (e.money or 0)
        elseif name and e.kind == "sale" and by[name] then
            local r, q = by[name], math.max(e.qty or 1, 1)
            local take = math.min(q, r.stock)
            if take > 0 then
                r.sold, r.stock = r.sold + take, r.stock - take
                r.earned = r.earned + (e.money or 0) * take / q
            end
        end
    end
    local tot = { bought = 0, spent = 0, sold = 0, earned = 0, left = 0, net = 0 }
    for _, r in ipairs(rows) do
        r.left, r.net = r.stock, r.earned - r.spent
        tot.bought, tot.spent, tot.sold = tot.bought + r.bought, tot.spent + r.spent, tot.sold + r.sold
        tot.earned, tot.left, tot.net = tot.earned + r.earned, tot.left + r.left, tot.net + r.net
    end
    table.sort(rows, function(a, b) return a.net < b.net end)
    return rows, tot
end

-- The summary in words. coin(copper) -> text.
function L.Text(rows, tot, coin, nSales, nBuys)
    coin = coin or tostring
    local out = {}
    if #rows == 0 then
        out[#out + 1] = string.format("Flow's trade ledger: nothing bought through Flow Trader is on record yet (kept since 0.35.506). Auction sales read from your mail: %d.", nSales or 0)
        return out
    end
    out[#out + 1] = string.format("Flow's trade ledger: %d purchase(s) through Flow Trader, %d sale(s) read from your mail.", nBuys or 0, nSales or 0)
    out[#out + 1] = string.format("  so far: spent %s, earned %s from what sold, %s%s; %d of %d still unsold",
        coin(tot.spent), coin(tot.earned), tot.net >= 0 and "ahead " or "behind ", coin(math.abs(tot.net)), tot.left, tot.bought)
    for _, r in ipairs(rows) do
        out[#out + 1] = string.format("  %s: bought %d for %s, sold %d for %s, %d left: %s%s%s", tostring(r.name), r.bought, coin(r.spent), r.sold, coin(r.earned), r.left,
            r.net >= 0 and "ahead " or "behind ", coin(math.abs(r.net)), r.left > 0 and " so far" or "")
    end
    out[#out + 1] = "  (a sale counts only up to what Flow Trader bought of that item; what's unsold is counted as worth nothing yet)"
    return out
end

-------------------------------------------------------------------------------
-- Keeping
-------------------------------------------------------------------------------
function L.Add(e)
    if not (type(e) == "table" and e.kind and e.name) then return false end
    local s = store()
    e.t = e.t or (time and time()) or 0
    table.insert(s.entries, e)
    while #s.entries > L.MAX do table.remove(s.entries, 1) end
    return true
end

-- Flow Trader bought something.
function L.Bought(id, name, qty, cost)
    if not (name and tonumber(cost)) then return false end
    ns:Log("trader", string.format("ledger: bought %d x %s for %s", tonumber(qty) or 1, tostring(name), ns.Money and ns.Money(cost) or tostring(cost)))
    return L.Add({ kind = "buy", id = id, name = name, qty = tonumber(qty) or 1, money = -cost, src = "trader" })
end

-- Reads the auction house's letters in your open mailbox. -> how many were new
function L.ScanInbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo and GetInboxInvoiceInfo) then L.noMail = true return 0 end
    local okN, n = pcall(GetInboxNumItems)
    n = okN and tonumber(n) or 0
    local counts, info = {}, {}
    for i = 1, n do
        local okI, kind, item, player, bid, _, deposit, cut = pcall(GetInboxInvoiceInfo, i)
        if okI and (kind == "seller" or kind == "buyer") and type(item) == "string" then
            local okH, _, _, _, subject, money = pcall(GetInboxHeaderInfo, i)
            subject = okH and subject or nil
            bid, deposit, cut = tonumber(A.Safe(bid)) or 0, tonumber(A.Safe(deposit)) or 0, tonumber(A.Safe(cut)) or 0
            local key = L.Key(kind, item, player, bid, deposit, cut, subject)
            counts[key] = (counts[key] or 0) + 1
            info[key] = { kind = kind, name = item, qty = L.SubjectCount(subject), bid = bid, deposit = deposit, cut = cut,
                          money = okH and tonumber(A.Safe(money)) or nil }
        end
    end
    local s = store()
    local new = 0
    for key, more in pairs(L.NewOnes(counts, s.inbox)) do
        local m = info[key]
        for _ = 1, more do
            if m.kind == "seller" then
                -- (What the letter pays: the price and your deposit back, less the house's cut.)
                local paid = (m.money and m.money > 0) and m.money or (m.bid + m.deposit - m.cut)
                L.Add({ kind = "sale", name = m.name, qty = m.qty, money = paid, bid = m.bid, cut = m.cut, src = "mail" })
            else
                L.Add({ kind = "won", name = m.name, qty = m.qty, money = -m.bid, src = "mail" })
            end
            new = new + 1
        end
    end
    s.inbox = counts
    L.scans = (L.scans or 0) + 1
    if new > 0 then ns:Log("trader", string.format("ledger: %d new auction letter(s) read from your mail", new)) end
    return new
end
ns:On("MAIL_INBOX_UPDATE", function() pcall(L.ScanInbox) end)
ns:On("MAIL_SHOW", function() pcall(L.ScanInbox) end)

function L.Lines()
    local s = store()
    local nSales, nBuys, nWon = 0, 0, 0
    for _, e in ipairs(s.entries) do
        if e.kind == "sale" then nSales = nSales + 1 elseif e.kind == "buy" then nBuys = nBuys + 1 elseif e.kind == "won" then nWon = nWon + 1 end
    end
    local rows, tot = L.Summary(s.entries)
    local out = L.Text(rows, tot, ns.Money, nSales, nBuys)
    out[#out + 1] = string.format("  on record: %d entr%s; purchases won per your mail: %d; mailbox read %d time(s) this session%s",
        #s.entries, #s.entries == 1 and "y" or "ies", nWon, L.scans or 0, L.noMail and "; this game doesn't hand out the letters' invoices" or "")
    out[#out + 1] = "  Open your mailbox so Flow reads the auction house's letters. /flow trades forget starts again."
    return out
end

ns.commands.trades = function(arg)
    arg = (arg or ""):lower():match("^%s*(.-)%s*$")
    if arg == "forget" then
        ns.db.ledger = {}
        ns:Print("the trade ledger is empty again.")
        return
    end
    for i, l in ipairs(L.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "trades", { order = 61, title = "Trade ledger", lines = {
    "/flow trades - what Flow Trader bought and what of it has sold (sales are read from your mailbox when it's open): spent, earned, still unsold, item by item.",
    "/flow trades forget starts the record again.",
} })
