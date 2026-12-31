-------------------------------------------------------------------------------
-- Flow - Items/PriceLearn.lua
-- Prices Flow learns from your own sales (26.52.69).
--
-- "I want to maximize our profits ... if something's working and we're doing great, then we keep doing more of it.
-- And if it stops working, then we pivot ... We're not doing just one rule here." Until now Flow asked 1% under the
-- cheapest listing, always. Now each item in Flow Auctions is asked at the price that has earned you most:
--
--   * STEPS. A price is read by where it stands in the item's listings, not in copper (a market moves; "just under
--     the cheapest quarter" doesn't): LN.STEPS, from 1% under the cheapest to well over the middle one.
--   * EVIDENCE. Every post Flow keeps with its book (PostLog.lua: Flow's, yours, a ladder's rung) and what came of
--     it. A sale at a step also speaks for every step under it, one back unsold for every step over it (buyers take
--     the cheapest first), so a few posts say much. A post counts half after LN.HALF days: old results fade.
--     An item with few posts of its own leans on the others of its kind of market (many listed, or few), and those
--     on LN.PRIOR, a first guess.
--   * WHAT A STEP IS WORTH. Its price after the house's cut, times how often it sells; what comes back has lost its
--     deposit and is worth LN.KEEP of that again (it goes up next visit), or a vendor's price if that's more.
--     Money, not speed: waiting costs only that.
--   * CARE. A chance few posts stand behind is read a little lower when the bulk of a stack goes by it (LN.CARE), and
--     a step nothing is known about gets no bulk at all. LN.RUN times back unsold running: the bulk leaves that step
--     at once, however well it sold before, until a try there sells.
--   * TRIES. When the next dearer step could still turn out better (few or old posts there), a small part of the
--     stack goes up at it after the rest. It sold: that step gains, and the climb goes on; it came back: it loses.
--     One post says as much as a hundred units would, so learning costs a handful. A step that kept failing is
--     tried again every LN.RETRY days all the same: else Flow would never notice that buyers are back.
--
--   * HOW LONG. 24 hours where the dearer deposit is worth the time it buys, else 8 (LN.Length), unless you picked one.
--
-- Your own price, a running ladder and an experiment's price still win, and nothing goes under a vendor's.
-- /flow pricing: what it has learned, and what it would ask for each thing in your bags. In the diagnostics too.
-- Off: Flow Settings, Auctions and Prices, "Learn what to ask from your own sales" (then 1% under, as before).
-------------------------------------------------------------------------------
local _, ns = ...
local LN = {}
ns.priceLearn = LN

LN.STEPS = {
    { key = "under", text = "just under the cheapest" },
    { key = "tenth", text = "past the cheapest tenth" },
    { key = "quarter", text = "past the cheapest quarter" },
    { key = "half", text = "just under the middle price" },
    { key = "over", text = "a quarter over the middle price" },
    { key = "far", text = "well over the middle price" },
}
LN.OVER, LN.FAR = 1.25, 1.6
-- The first guess: how often a post sells at each step, before any post of yours says otherwise.
LN.PRIOR = { 0.90, 0.75, 0.60, 0.40, 0.20, 0.10 }
LN.PRIOR_N, LN.POOL_N = 3, 2     -- how many posts the first guess, and the other items, count for
LN.HALF = 5 * 86400              -- a post counts half after this long
LN.KEEP = 0.90                   -- what comes back unsold is worth this much of the same again
LN.CARE = 0.5                    -- how much lower a little-known chance is read for the main price (in deviations)
LN.TRY_MORE = 1.03               -- a try is at least this much dearer
LN.RETRY = 3 * 86400             -- nothing dearer tried for this long: the next step gets a try whatever its odds
LN.RUN = 4                       -- back unsold this many times running at a step: not there now
LN.KNOWN = 0.5                   -- results behind a step before the bulk goes there
LN.DEEP = 200                    -- units listed from which it's a market with many sellers
LN.TRY_SHARE, LN.TRY_MAX, LN.TRY_FROM = 0.2, 20, 3   -- a try: this share of a stack, at most, from this many

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- The price of each step in a book (mn, p10, p25, p50), dearer or level going up. -> { p1 .. p6 } or nil
function LN.Prices(b)
    local mn = b and tonumber(b.mn)
    if not (mn and mn > 0) then return nil end
    local p10, p25 = tonumber(b.p10) or mn, tonumber(b.p25) or tonumber(b.p10) or mn
    local p50 = tonumber(b.p50) or p25
    local out = { mn - math.max(1, mn * 0.01), p10 - 1, p25 - 1, p50 - 1, p50 * LN.OVER, p50 * LN.FAR }
    for i, p in ipairs(out) do
        p = math.max(1, math.floor(p))
        out[i] = i > 1 and math.max(p, out[i - 1]) or p
    end
    return out
end
-- The step a price stands at in a book: the dearest it reaches. -> 1 .. 6, or nil with no book
function LN.StepOf(each, b)
    local ps = LN.Prices(b)
    if not (ps and tonumber(each)) then return nil end
    local at = 1
    for i = 2, #ps do if ps[i] > ps[1] and each >= ps[i] then at = i end end
    return at
end
function LN.Kind(b) return (tonumber(b and b.u) or 0) >= LN.DEEP and "many" or "few" end

-- What became of a post: the share of it that sold (0 .. 1), or nil while that isn't known (or you took it down).
function LN.Result(p)
    local sold, back, qty = p.sold or 0, p.back or 0, math.max(1, p.qty or 1)
    if p.out and p.out ~= "unknown" then   -- (LettersBack.lua: closed, and nobody can say how)
        if p.backKind == "cancelled" and back > 0 then return nil end
        return sold / math.max(1, sold + back)
    end
    if sold > 0 then return math.min(1, sold / qty) end
    if p.soldSeen or p.heard then return 1 end
    return nil
end

-- The evidence in a list of posts: { items = { [id] = { s, f, n } }, kinds = { many, few } }, s and f by step (as
-- posted, faded with age), n how many results. Posts of one item at one step within the hour are one result: twenty
-- rungs of a fish in a minute aren't twenty markets.
function LN.Evidence(list, now)
    local ev, groups, order = { items = {}, kinds = {} }, {}, {}
    for _, p in ipairs(list or {}) do
        local r = p.id and p.t and p.bk and LN.Result(p)
        local step = r and LN.StepOf(p.each, p.bk)
        if step then
            local k = p.id .. ":" .. step .. ":" .. math.floor(p.t / 3600)
            local g = groups[k]
            if not g then
                g = { id = p.id, step = step, t = p.t, kind = LN.Kind(p.bk), r = 0, n = 0, hi = 0, lo = 0 }
                groups[k] = g
                order[#order + 1] = g
            end
            g.r, g.n = g.r + r, g.n + 1
            g.hi, g.lo = math.max(g.hi, r), math.max(g.lo, 1 - r)
        end
    end
    -- (hi, lo: of several at one step, the best and the worst. Light Leather at 38c sold and at 40c to 47c came back, all
    -- one step: that step sold a fifth of the time, and every cheaper one has a whole sale to its name.)
    local function add(into, key, g, w)
        local step, r, t = g.step, g.r / g.n, g.t
        local e = into[key]
        if not e then e = { s = {}, f = {}, hi = {}, lo = {}, n = 0, at = {}, run = {} }; into[key] = e end
        e.at[step] = math.max(e.at[step] or 0, t)
        -- (Results come oldest first: a sale ends the run at its step and every one under it.)
        if g.hi >= 0.5 then for i = 1, step do e.run[i] = 0 end else e.run[step] = (e.run[step] or 0) + 1 end
        e.s[step] = (e.s[step] or 0) + r * w
        e.f[step] = (e.f[step] or 0) + (1 - r) * w
        e.hi[step] = (e.hi[step] or 0) + g.hi * w
        e.lo[step] = (e.lo[step] or 0) + g.lo * w
        e.n = e.n + 1
    end
    table.sort(order, function(a, b) if a.t ~= b.t then return a.t < b.t end return a.step < b.step end)
    for _, g in ipairs(order) do
        local w = 0.5 ^ (math.max(0, (now or g.t) - g.t) / LN.HALF)
        add(ev.items, g.id, g, w)
        add(ev.kinds, g.kind, g, w)
    end
    return ev
end
-- One record's say about a step: sold there or dearer, back unsold there or cheaper. -> sold, unsold
local function say(e, step)
    local s, f = 0, 0
    if e then
        s, f = e.s[step] or 0, e.f[step] or 0
        for i = step + 1, #LN.STEPS do s = s + (e.hi[i] or 0) end
        for i = 1, step - 1 do f = f + (e.lo[i] or 0) end
    end
    return s, f
end
-- How often a post of `id` sells at each step (kind: LN.Kind). -> { chance ... }, { its own results behind it ... },
-- { all the results behind it, others of its kind for LN.POOL_MOST at most ... }
LN.POOL_MOST = 6
function LN.Chances(ev, id, kind)
    local chance, seen, known = {}, {}, {}
    for i = 1, #LN.STEPS do
        local s, f = say(ev and ev.kinds[kind], i)
        known[i] = math.min(LN.POOL_MOST, s + f)
        local base = (s + LN.PRIOR_N * LN.PRIOR[i]) / (s + f + LN.PRIOR_N)
        s, f = say(ev and ev.items[id], i)
        chance[i] = (s + LN.POOL_N * base) / (s + f + LN.POOL_N)
        seen[i], known[i] = s + f, known[i] + s + f
    end
    return chance, seen, known
end
-- What asking `net` (after the cut) is worth each when it sells `chance` of the time. What comes back has lost `dep`
-- and goes up again, or to a vendor when that's more.
function LN.Worth(net, chance, dep, vendor)
    local v = (chance * net - (1 - chance) * dep) / (1 - LN.KEEP * (1 - chance))
    if LN.KEEP * v >= vendor then return v end
    return chance * net + (1 - chance) * (vendor - dep)
end
-- The plan for an item: the step to ask at, and one worth a try. o: { book, cut, dep (copper each), vendor, now, sunk (copper each the
-- house keeps of it though it sells: 26.53.73) }.
-- -> { step, price, chance, worth, prices, chances, seen, tryStep, tryPrice } or nil with no book
function LN.Plan(ev, id, o)
    local prices = LN.Prices(o.book)
    if not prices then return nil end
    local keep, dep, vendor, sunk = 1 - (o.cut or 0.05), o.dep or 0, o.vendor or 0, o.sunk or 0
    local chances, seen, known = LN.Chances(ev, id, LN.Kind(o.book))
    local function off(c, n) return math.sqrt(c * (1 - c) / (n + 1)) end
    local plan = { prices = prices, chances = chances, seen = seen, worths = {} }
    local own = ev and ev.items[id]
    local run, at = own and own.run or {}, own and own.at or {}
    for i, p in ipairs(prices) do
        -- (Two steps at one price are one: the first, which sells as often or more.)
        if i == 1 or p > prices[i - 1] then
            local w = LN.Worth(p * keep - sunk, chances[i] - LN.CARE * off(chances[i], known[i]), dep, vendor)
            plan.worths[i] = w
            local open = i == 1 or (known[i] >= LN.KNOWN and (run[i] or 0) < LN.RUN)
            if not plan.worth or (open and w > plan.worth) then plan.step, plan.price, plan.chance, plan.worth = i, p, chances[i], w end
        end
    end
    -- The next dearer step that could still be better, as far as its few results can say; or, with nothing dearer
    -- tried lately, simply the next.
    local last = 0
    for i = plan.step + 1, #prices do last = math.max(last, at[i] or 0) end
    local due = o.now ~= nil and o.now - last >= LN.RETRY
    for i = plan.step + 1, #prices do
        if plan.worths[i] and prices[i] >= plan.price * LN.TRY_MORE and prices[i] >= plan.price + 1 then
            local c = math.min(1, chances[i] + off(chances[i], seen[i]))
            if due or ((run[i] or 0) < LN.RUN and LN.Worth(prices[i] * keep - sunk, c, dep, vendor) > plan.worth) then
                plan.tryStep, plan.tryPrice = i, prices[i]
                break
            end
        end
    end
    return plan
end
-- (26.52.71) How long to list for: 2 (8 h) or 3 (24 h, three times the deposit), whichever leaves more at this price.
-- The time to 24 h is three times 8's, but the quiet hours too: it's taken for two goes at a buyer, not three.
LN.LONG_GOES, LN.LONG_DEP = 2, 3
-- (26.53.73) net: before what the house keeps of the deposit though it sells (sunk, nil: none), which grows with the length too.
function LN.Length(net, chance, dep, vendor, sunk)
    sunk = sunk or 0
    local short = LN.Worth(net - sunk, chance, dep, vendor)
    local long = LN.Worth(net - sunk * LN.LONG_DEP, 1 - (1 - chance) ^ LN.LONG_GOES, dep * LN.LONG_DEP, vendor)
    return long > short and 3 or 2
end
-- Which of the two goes up now, and how many. have: in your bags; o: { most (posted at once), mainQty (units of it
-- posted at the main price this visit, nil: none), tried (a try went up this visit), lastSold (its last result was a
-- sale) }. -> "main" | "try", count
function LN.Turn(plan, have, o)
    have = math.max(1, have or 1)
    local most = math.min(have, o.most or have)
    if not plan.tryStep or o.tried then return "main", most end
    if o.mainQty then
        return "try", math.min(have, LN.TRY_MAX, math.max(1, math.floor(o.mainQty * LN.TRY_SHARE / (1 - LN.TRY_SHARE) + 0.5)))
    end
    if have < LN.TRY_FROM then
        -- (Too few to split: a try only after one of it sold.)
        if o.lastSold then return "try", most end
        return "main", most
    end
    local hold = math.min(LN.TRY_MAX, math.max(1, math.floor(have * LN.TRY_SHARE)))
    return "main", math.min(most, have - hold)
end
local function outOfTen(c) return string.format("about %d in 10", math.max(0, math.min(10, math.floor(c * 10 + 0.5)))) end
-- The plan in words, for the row's tooltip. coin(copper) -> text
function LN.Why(ask, coin)
    if not ask then return nil end
    local pl = ask.plan
    local first = pl.prices[1]
    if ask.turn == "try" then
        return string.format("A try at %s, %s, to learn if buyers pay it. %s sold there so far; Flow's usual price for it now is %s.", coin(ask.each),
            LN.STEPS[pl.tryStep].text, outOfTen(pl.chances[pl.tryStep]):gsub("^a", "A"), coin(pl.price))
    end
    local out = string.format("%s is %s: %s sell there, going by your posts.", coin(ask.each), LN.STEPS[pl.step].text, outOfTen(pl.chance))
    if pl.step > 1 then out = out .. string.format(" Over time that earns more than %s (%s).", coin(first), outOfTen(pl.chances[1])) end
    if pl.tryStep then out = out .. string.format(" A few go up at %s next, to learn.", coin(pl.tryPrice)) end
    return out
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    if saved.ah.learn == nil then saved.ah.learn = true end
end)
function LN.On() return ns.db and ns.db.ah and ns.db.ah.learn ~= false or false end
local function posts() return ns.db and ns.db.postLog and ns.db.postLog.list or {} end

-- The evidence, worked out again when a post or a result came in (LN.Dirty), and every few minutes (it fades).
LN.FRESH = 300
function LN.Dirty() LN.cache = nil end
function LN.Now()
    local now = time()
    local c = LN.cache
    if not (c and c.list == posts() and c.n == #c.list and now - c.at < LN.FRESH) then
        c = { at = now, list = posts(), n = #posts() }
        c.ev = LN.Evidence(c.list, now)
        LN.cache = c
    end
    return c.ev
end
-- Pure: this visit's posts of an item by Flow's plan, and how its last known result went. since: when the visit began.
-- -> { mainQty, tried, lastSold, dep (its last deposit, each) }
-- (26.53.73) house: the one you're at: a deposit paid at the other says nothing of this one's.
function LN.Visit(list, id, since, house)
    local HF = ns.houseFees
    local o = {}
    for i = #list, 1, -1 do
        local p = list[i]
        if p.id == id then
            if (p.t or 0) >= since then
                if p.plan == "try" then o.tried = true elseif p.plan == "main" then o.mainQty = (o.mainQty or 0) + (p.qty or 1) end
            end
            -- (Its deposit for the middle length: a long one's is LN.LONG_DEP times that.)
            if not o.dep and p.dep and p.dur ~= 1 and HF.Side(p.house) == HF.Side(house) then o.dep = (p.paid or p.dep) / math.max(1, p.qty or 1) / (p.dur == 3 and LN.LONG_DEP or 1) end
            if o.lastSold == nil then
                local r = LN.Result(p)
                if r then o.lastSold = r >= 0.5 end
            end
        end
    end
    return o
end
-- What Flow asks for an item now. o: { have, most (count) -> how many at once at that price, vendor, cut, pricedAt, dep, sunk
-- (copper each for 8 hours: the house's own, when no post of it there says), long(price) -> does it pay with the 24 hours' deposit? }.
-- -> { each, count, turn, plan, why } or nil (off, or no book as new as its price)
function LN.Ask(id, o)
    if not (LN.On() and id) then return nil end
    local B, AH = ns.auctionBook, ns.auction
    local ok, bk = pcall(function() return B and B.ForPost and B.ForPost(id, nil) end)
    if not (ok and bk and bk.s) then return nil end
    local now = time()
    if o.pricedAt and now - (bk.age or 0) < o.pricedAt - 900 then return nil end
    local v = LN.Visit(posts(), id, AH and AH.openedAt or now - 1800, ns.houseFees.House())
    local dep = v.dep or o.dep or (o.vendor or 0) * 0.2
    local plan = LN.Plan(LN.Now(), id, { book = bk.s, cut = o.cut, vendor = o.vendor, dep = dep, sunk = o.sunk, now = now })
    if not plan then return nil end
    v.most = o.most and o.most(plan.price) or nil
    local turn, count = LN.Turn(plan, o.have, v)
    local ask = { turn = turn, count = count, plan = plan, each = turn == "try" and plan.tryPrice or plan.price }
    ask.dur = LN.Length(ask.each * (1 - (o.cut or 0.05)), plan.chances[turn == "try" and plan.tryStep or plan.step], dep, o.vendor or 0, o.sunk)
    -- (26.53.73: the 24 hours only where the price pays with their deposit, by the rule every post goes by.)
    if ask.dur == 3 and o.long and not o.long(ask.each) then ask.dur = 2 end
    ask.why = LN.Why(ask, ns.Money)
    return ask
end
ns:Register("ledgerEntry", "priceLearn", { add = function() LN.Dirty() end })

-- What it has learned, and what it would ask for what's in your bags.
function LN.Lines()
    local out, coin = {}, ns.Money
    local ev = LN.Now()
    out[1] = string.format("Flow: prices learned from your posts: %s; a post counts half after %d days", LN.On() and "on" or "off (Flow asks 1% under the cheapest)", LN.HALF / 86400)
    for _, kind in ipairs({ "many", "few" }) do
        local e = ev.kinds[kind]
        local chance, seen = LN.Chances({ kinds = {}, items = { [0] = e } , }, 0, kind)
        local parts = {}
        for i, st in ipairs(LN.STEPS) do parts[i] = string.format("%s %d%% (%.1f)", st.key, math.floor(chance[i] * 100 + 0.5), seen[i]) end
        out[#out + 1] = string.format("  %s listed, %d result(s), how often each step sells (results behind it, faded): %s",
            kind == "many" and (LN.DEEP .. " or more") or ("under " .. LN.DEEP), e and e.n or 0, table.concat(parts, ", "))
    end
    local P = ns.posting
    local ok, rows = pcall(function() return P and P.List and P.List() or {} end)
    for _, row in ipairs(ok and rows or {}) do
        local a = row.learn
        if a then
            local parts = {}
            for i, p in ipairs(a.plan.prices) do
                if a.plan.worths[i] then parts[#parts + 1] = string.format("%s%s %d%% worth %s", i == a.plan.step and "*" or (i == a.plan.tryStep and "?" or ""), coin(p),
                    math.floor(a.plan.chances[i] * 100 + 0.5), coin(math.max(0, math.floor(a.plan.worths[i])))) end
            end
            out[#out + 1] = string.format("  %s x%d: %s %d at %s (%s)", tostring(row.name), row.have or 1, a.turn == "try" and "tries" or "asks", row.count, coin(row.each), table.concat(parts, ", "))
        end
    end
    return out
end
ns.commands.pricing = function() for _, l in ipairs(LN.Lines()) do print(l) end end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "auctions", label = "Learn what to ask from your own sales",
        tip = "Flow Auctions asks the price that has earned you most, going by what sold and what came back, and puts a few of a stack up a little dearer to find out if buyers pay it. Off: always just under the cheapest. Your own price always wins.",
        get = function() return LN.On() end,
        set = function(v) ns.db.ah.learn = v and true or false; LN.Dirty(); if ns.posting and ns.posting.Fill then ns.posting:Fill() end end }
end
