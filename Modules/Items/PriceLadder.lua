-------------------------------------------------------------------------------
-- Flow - Items/PriceLadder.lua
-- Flow Price Ladder: one item posted in stacks at stepped prices, to learn what it sells at (0.35.1027).
--
-- "I have hundreds of Peacebloom and hundreds of Mageroyal. What if we did a stack of 20 at different price
-- intervals so we could learn? I don't want to edit the price 8 times ... Can the experiments have some kind of
-- stepping concept built in?" The first experiment Flow runs itself (docs/TRADING.md, "What a real pricing
-- experiment would need").
--   * Flow Auctions' Sell row, "Ladder": N stacks of S from low to high (LD.Defaults: S the usual stack, 20 at
--     most; N from how many you hold, 8 at most; from 90% to 160% of the cheapest Flow saw). Editable.
--   * The row then posts the next rung each time you press its Post button: one post a click (the game takes a
--     post only from a click, a hardware event; whether Forever takes more than one a click isn't tested).
--     (26.52.35) A rung is done once the auction house has taken it (PostSent.lua): one that didn't go up stays the
--     next. And a ladder has as many rungs as your stacks make (LD.Plan), its prices spread evenly over those.
--   * Each rung is matched to what the ledger hears (Ledger.lua, the "ledgerEntry" registry): a post at its
--     price posts it, a sale letter at its price (within 1c) sells it, an expired or cancelled letter brings back
--     the oldest rung still out. So posts made in the game's own window at a rung's price count too.
--   * Once every rung is settled, the highest that sold is what Flow learned: an auction can only sell before it
--     expires, so it sold "within" the auction's hours whatever the letter's time. That price becomes the item's
--     suggestion in Flow Auctions (LD.LearnedPrice), "Learned: sells at up to 1.6s within 12 h (8 rungs, 13 Dec)".
--   * Sale times are the mailbox's (when the letter was read), not the sale's: the game's "A buyer has been
--     found" line has never been heard on this client (docs/TRADING.md). The hours shown say so.
--   /flow ladder               the ladders and what came of each rung
-------------------------------------------------------------------------------
local _, ns = ...
local LD = {}
ns.priceLadder = LD

LD.LOW, LD.HIGH = 0.9, 1.6   -- the rungs run from these shares of the cheapest seen
LD.MAX_RUNGS, LD.MAX_STACK = 8, 20
LD.MATCH = 1                 -- copper: a letter's price and a rung's may differ this much

ns:OnLoad(function(saved) saved.ladders = saved.ladders or {} end)
ns:PerCharacter("ladders")
local function store()
    ns.db.ladders = ns.db.ladders or {}
    return ns.db.ladders
end
LD._store = store

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- The rung prices: n of them, from seen x lo to seen x hi, each in copper, rising, none the same.
function LD.Rungs(seen, n, lo, hi)
    seen, n = tonumber(seen), math.floor(tonumber(n) or 0)
    if not seen or seen <= 0 or n < 1 then return {} end
    lo, hi = lo or LD.LOW, hi or LD.HIGH
    if hi < lo then lo, hi = hi, lo end
    local out, last = {}, 0
    for k = 1, n do
        local share = n == 1 and lo or (lo + (hi - lo) * (k - 1) / (n - 1))
        local p = math.max(1, math.floor(seen * share + 0.5))
        if p <= last then p = last + 1 end
        out[#out + 1] = p
        last = p
    end
    return out
end
-- The ladder Flow offers: { n, size, lo, hi } from how many you hold and the item's stack.
function LD.Defaults(have, maxStack)
    have = math.max(0, math.floor(tonumber(have) or 0))
    local size = math.max(1, math.min(LD.MAX_STACK, tonumber(maxStack) or LD.MAX_STACK, have > 0 and have or 1))
    local n = math.max(1, math.min(LD.MAX_RUNGS, math.floor(have / size)))
    return { n = n, size = size, lo = LD.LOW, hi = LD.HIGH }
end
-- (26.52.35) What n stacks of size come to with `have` in your bags: the last one may be short, and there are no more
-- stacks than your things make. -> { n, used, left, last (how many in the last stack) }
function LD.Plan(have, n, size)
    have, n, size = math.max(0, math.floor(tonumber(have) or 0)), math.max(1, math.floor(n or 1)), math.max(1, math.floor(size or 1))
    n = math.max(1, math.min(n, math.ceil(have / size)))
    local used = math.min(have, n * size)
    return { n = n, used = used, left = have - used, last = used - (n - 1) * size }
end
-- In words: "Uses all 4.", "Leaves 2 in your bags."; wanted, size: the stacks and count asked for.
function LD.PlanWords(p, wanted, size)
    local out = {}
    if wanted > p.n then out[1] = string.format("You hold enough for %d stack%s, not %d.", p.n, p.n == 1 and "" or "s", wanted) end
    if p.last < size then out[#out + 1] = string.format("The last stack is %d.", p.last) end
    out[#out + 1] = p.left > 0 and string.format("Leaves %d in your bags.", p.left) or string.format("Uses all %d.", p.used)
    return table.concat(out, " ")
end
-- A new ladder. -> { name, at, size, hours, rungs = { { p } } }
function LD.Make(name, seen, opts, now, hours)
    local rungs = {}
    for _, p in ipairs(LD.Rungs(seen, opts.n, opts.lo, opts.hi)) do rungs[#rungs + 1] = { p = p } end
    return { name = name, at = now, seen = seen, size = opts.size, hours = hours, rungs = rungs }
end
-- The next rung to post (nil: all posted).
function LD.Next(l)
    for i, r in ipairs(l and l.rungs or {}) do if not r.t then return r, i end end
    return nil
end
-- (26.52.35) After a rung went up: "Rung 2 of 4 up. Next: 1.12s each.", at the end "4 of 4 up.", and when your bags ran
-- out first "3 of 4 up: none left in your bags." i: the rung; left: how many you still carry (nil: unknown).
function LD.UpWords(l, i, left, coin)
    if not l then return nil end
    coin = coin or ns.Money
    local up, n = 0, #l.rungs
    for _, r in ipairs(l.rungs) do if r.t then up = up + 1 end end
    local r = LD.Next(l)
    if not r then return string.format("%d of %d up.", up, n) end
    if left and left <= 0 then return string.format("%d of %d up: none left in your bags.", up, n) end
    return string.format("Rung %d of %d up. Next: %s each.", i or up, n, coin(r.p))
end
-- A ledger entry onto a ladder. -> the rung it touched, or nil
function LD.Apply(l, e)
    if not (l and e) then return nil end
    if e.kind == "post" then
        -- (26.52.35: at the rung's very price: within 1c, a post of yours at 94c passed for the 93c rung.)
        local r = LD.Next(l)
        if r and tonumber(e.each) == r.p then
            r.t, r.q, r.by, r.aid = e.t, tonumber(e.qty) or 1, e.by, e.aid
            return r
        end
    elseif e.kind == "sale" and e.name == l.name then
        local q = math.max(1, tonumber(e.qty) or 1)
        local unit = (tonumber(e.bid) or 0) / q
        for _, r in ipairs(l.rungs) do
            if r.t and not r.out and math.abs(unit - r.p) <= LD.MATCH then
                r.sold, r.soldT, r.out = (r.sold or 0) + q, e.t, "sold"
                return r
            end
        end
    elseif (e.kind == "expired" or e.kind == "cancelled") and e.name == l.name then
        for _, r in ipairs(l.rungs) do
            if r.t and not r.out then r.out, r.backT = e.kind, e.t return r end
        end
    end
    return nil
end
-- Settled: every rung posted and back, one way or the other.
function LD.Settled(l)
    if not (l and #l.rungs > 0) then return false end
    for _, r in ipairs(l.rungs) do if not (r.out or r.soldSeen) then return false end end   -- (0.35.1038: or seen sold on the house)
    return true
end
-- What it learned: the highest rung that sold (nil: nothing yet, or nothing sold). -> price, sold rungs
function LD.Learned(l)
    if not LD.Settled(l) then return nil end
    local best, n = nil, 0
    for _, r in ipairs(l.rungs) do
        if r.out == "sold" or r.soldSeen then n = n + 1; if not best or r.p > best then best = r.p end end
    end
    return best, n
end
-- "Learned: sells at up to 1.6s within 12 h (8 rungs, 13 Dec)"; nothing sold: says that.
function LD.LearnedText(l, coin)
    coin = coin or ns.Money
    if not LD.Settled(l) then return nil end
    local p = LD.Learned(l)
    local when = date("%d %b", l.at or 0)
    if not p then
        return string.format("Learned: none sold from %s to %s within %d h (%d rungs, %s)", coin(l.rungs[1].p), coin(l.rungs[#l.rungs].p),
            l.hours or 24, #l.rungs, when)
    end
    return string.format("Learned: sells at up to %s within %d h (%d rungs, %s)", coin(p), l.hours or 24, #l.rungs, when)
end
-- One rung in words: "3: 20 at 1.12s, sold (letter 5.2 h after posting)".
function LD.RungLine(i, r, size, coin)
    coin = coin or ns.Money
    local state
    if not r.t then state = "not posted yet"
    elseif r.out == "sold" then state = string.format("sold (letter read %.1f h after posting)", ((r.soldT or r.t) - r.t) / 3600)
    elseif r.out then state = r.out == "cancelled" and "cancelled" or "back unsold"
    else state = "up" end
    local OWm = ns.ownedAuctions   -- (0.35.1038) the house's own list: a sale time to within two reads
    local seenW = OWm and OWm.Words(r)
    if seenW then state = state .. "; " .. seenW end
    return string.format("%d: %d at %s, %s", i, r.q or size or 1, coin(r.p), state)
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
function LD.Get(id) return id and store()[id] or nil end
-- The rung Flow Auctions posts next for an item (nil: no ladder running). -> rung, index, ladder
function LD.NextRung(id)
    local l = LD.Get(id)
    if not l then return nil end
    local r, i = LD.Next(l)
    return r, i, l
end
-- The price Flow learned for an item (nil: none).
function LD.LearnedPrice(id)
    local p = LD.Learned(LD.Get(id))
    return p
end
function LD.Start(id, name, seen, opts)
    if not (id and seen and opts) then return nil end
    -- (26.52.35) No more rungs than what you hold makes, so the prices run evenly from the low one to the high one.
    if opts.have then opts = { n = LD.Plan(opts.have, opts.n, opts.size).n, size = opts.size, lo = opts.lo, hi = opts.hi } end
    local P = ns.posting
    local hours = ({ 12, 24, 48 })[P and P.Duration and P.Duration() or 2] or 24
    local l = LD.Make(name, seen, opts, time(), hours)
    if #l.rungs == 0 then return nil end
    store()[id] = l
    ns:Log("ah", string.format("ladder %s: %d rungs of %d, %s to %s", tostring(name), #l.rungs, opts.size, tostring(l.rungs[1].p), tostring(l.rungs[#l.rungs].p)))
    return l
end
function LD.Stop(id) if id then store()[id] = nil end end

ns:Register("ledgerEntry", "priceLadder", {
    add = function(e)
        for id, l in pairs(store()) do
            local r = (e.kind ~= "post" or e.id == id) and LD.Apply(l, e)
            if r then
                -- (26.52.35) A rung counts only once the auction house has taken it: one with nothing to show for it
                -- is a mistake of Flow's.
                if e.kind == "post" and not e.by and ns.buyLog and ns.buyLog.Problem then
                    ns.buyLog.Problem("ladder", "a rung counted as posted with no answer from the auction house")
                end
                if ns.posting and ns.posting.Fill then pcall(ns.posting.Fill, ns.posting) end
                return
            end
        end
    end,
})

function LD.Lines()
    local out = {}
    for id, l in pairs(store()) do
        out[#out + 1] = string.format("%s [%d], started %s from the cheapest %s, %d h auctions: %s", tostring(l.name), id, date("%d %b %H:%M", l.at or 0),
            ns.Money(l.seen or 0), l.hours or 24, LD.LearnedText(l) or "still running")
        for i, r in ipairs(l.rungs) do out[#out + 1] = "    " .. LD.RungLine(i, r, l.size) end
    end
    if #out == 0 then out[1] = "  no ladder yet (Flow Auctions, Sell: a row's Ladder button)" end
    return out
end
ns.commands.ladder = function() for _, l in ipairs(LD.Lines()) do print(l) end end

-------------------------------------------------------------------------------
-- Flow Price Ladder: the little window a row's Ladder button opens.
-------------------------------------------------------------------------------
local frame
local function build()
    local f = CreateFrame("Frame", "FlowPriceLadder", UIParent)
    f:SetSize(300, 260)
    f:SetPoint("CENTER", 0, 60)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Price Ladder", "Interface\\Icons\\INV_Misc_Coin_03")
    f:EnableMouse(true)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close
    f.boxes = {}
    local labels = {
        { "n", "Stacks", "How many stacks to post, 20 at most: one for each price." },
        { "size", "Each", "How many in each stack." },
        { "lo", "From %", "The first stack's price, as a share of the cheapest Flow saw." },
        { "hi", "To %", "The last stack's price, as a share of the cheapest Flow saw. The others go up in even steps." },
    }
    for k, d in ipairs(labels) do
        local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("TOPLEFT", 12 + (k - 1) * 70, -34)
        t:SetText(d[2])
        -- (26.52.32) Flow's own box (UI/TextBox.lua): Tab goes through the four ("this should be part of our standards").
        local b = ns.ui.TextBox(f, { width = 48, height = 18, numeric = true, tip = d[3], onChange = function() LD.Preview() end })
        b:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 4, -2)
        f.boxes[d[1]] = b
    end
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", 12, -78); f.text:SetPoint("TOPRIGHT", -12, -78)
    f.text:SetJustifyH("LEFT"); f.text:SetJustifyV("TOP")
    f.start = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.start:SetSize(110, 22); f.start:SetPoint("BOTTOMLEFT", 10, 10)
    f.start:SetText("Start ladder")
    f.start:SetScript("OnClick", function() LD.StartFromWindow() end)
    f.stop = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.stop:SetSize(110, 22); f.stop:SetPoint("BOTTOMRIGHT", -10, 10)
    f.stop:SetText("Stop ladder")
    f.stop:SetScript("OnClick", function() LD.Stop(f.row and f.row.id); f:Hide(); if ns.posting then pcall(ns.posting.Fill, ns.posting) end end)
    f:Hide()
    return f
end
-- Pure: the window's choices from its boxes' text (empty: Flow's).
function LD.FromBoxes(texts, defaults)
    local o = {}
    for k, v in pairs(defaults) do o[k] = v end
    local n, size, lo, hi = tonumber(texts.n), tonumber(texts.size), tonumber(texts.lo), tonumber(texts.hi)
    if n and n >= 1 then o.n = math.min(20, math.floor(n)) end
    if size and size >= 1 then o.size = math.floor(size) end
    if lo and lo > 0 then o.lo = lo / 100 end
    if hi and hi > 0 then o.hi = hi / 100 end
    return o
end
local function choices()
    local f = frame
    local t = {}
    for k, b in pairs(f.boxes) do t[k] = b:GetText() end
    return LD.FromBoxes(t, f.defaults)
end
function LD.Preview()
    local f = frame
    if not (f and f.row) then return end
    local o = choices()
    local lines = { string.format("%s: you hold %d. Cheapest Flow saw: %s.", tostring(f.row.name), f.row.have or 0, ns.Money(f.row.seen or 0)) }
    local plan = LD.Plan(f.row.have, o.n, o.size)
    local ps = LD.Rungs(f.row.seen, plan.n, o.lo, o.hi)
    local parts = {}
    for i, p in ipairs(ps) do parts[#parts + 1] = string.format("%d at %s", i == plan.n and plan.last or o.size, ns.Money(p)) .. (i % 3 == 0 and "\n" or "") end
    lines[#lines + 1] = table.concat(parts, ",  ")
    lines[#lines + 1] = "|cffffd100" .. LD.PlanWords(plan, o.n, o.size) .. "|r"
    lines[#lines + 1] = "|cff999999Then each press of the row's Post button posts the next rung (one post a click: the game's rule).|r"
    f.text:SetText(table.concat(lines, "\n"))
end
function LD.StartFromWindow()
    local f = frame
    if not (f and f.row) then return nil end
    local o = choices()
    o.have = f.row.have
    local l = LD.Start(f.row.id, f.row.name, f.row.seen, o)
    f:Hide()
    if ns.posting then pcall(ns.posting.Fill, ns.posting) end
    return l
end
-- Opens it for a Sell row. row: Posting.lua's P.List row (id, name, have, seen).
function LD.Open(row)
    if not (row and row.id and row.seen) then
        ns:Print("Flow Price Ladder needs a price Flow has seen for it: open the auction house and let Flow read it.")
        return false
    end
    frame = frame or build()
    frame.row = row
    local get = ns.api and ns.api.ItemInfo
    local okI, _, _, _, _, _, _, _, _, maxStack = pcall(function() return get and get(row.id) end)
    frame.defaults = LD.Defaults(row.have, okI and tonumber(maxStack) or nil)
    for k, b in pairs(frame.boxes) do
        local v = frame.defaults[k]
        ns.ui.Put(b, (k == "lo" or k == "hi") and math.floor(v * 100 + 0.5) or v)
    end
    frame.stop:SetEnabled(LD.Get(row.id) ~= nil)
    frame:Show()
    LD.Preview()
    return true
end
function LD._Frame() return frame end
