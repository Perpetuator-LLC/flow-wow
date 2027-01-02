-------------------------------------------------------------------------------
-- Flow - Items/VendorBuy.lua
-- (26.53.92) A number of something from a vendor in one click, also more than one stack.
--
-- "I went to buy hot spices. I needed to buy 32, and I go to type it in, and it just fails. And the problem is
-- that I need to enter 20 and then 12."
--
-- The game's own box (Shift-click) takes one stack a purchase at most, and doesn't say so. With a vendor open
-- who sells what a step on your route wants, one button stands in the vendor's window, under the items:
--   Buy 32 Hot Spices: 3s 20c
-- and buys 20, then 12. Shift-click an item, as for the game's box, and the same place has a box for any number.
--
-- (26.53.305) "It'd be nice if when I hovered, it tells me all the things it's going to buy. It shows the total amount, but it's
-- not showing me what I'm going to get." Two things: between the page buttons it said "Buy 1: 1.2g" without the item, and its
-- tooltip came up where the game shows its own (far from the vendor's window on a big screen), while the vendor's items have
-- theirs beside them. Now the button keeps the item's name (W.Words, W.Fit), and pointing at it opens the item's own tooltip
-- beside it, with what this click buys, what it's for, and what the next clicks would buy (W.TipLines).
--
-- What it keeps to:
--   * a purchase only ever comes from your click on a button that names the thing and the price (its tooltip, and the button
--     where there's room, the number), and the click buys exactly that: what it would buy is worked out again at the click, and if it changed the button says
--     the new number instead of buying;
--   * plain money only. Nothing that costs tokens or other items, nothing the game asks "are you sure" about;
--   * your money, the room in your bags, what the vendor has left, and things sold several at a time;
--   * one purchase at a time, the next only once the last is in your bags. The first error, a vendor that
--     closes or no answer stops it, and what's counted is what came.
-- The game's own window and its box are only read (a hook after its own work): nothing of them is changed.
-- If this client ever refuses Flow the purchase, the button is gone for good on that version of the game.
-------------------------------------------------------------------------------

local ADDON, ns = ...
local A = ns.api
local W = {}
ns.vendorBuy = W

W.HIGH = 1500000   -- copper (150 gold): from here the game asks before it buys (its MERCHANT_HIGH_PRICE_COST)
W.WAIT = 4         -- seconds for a purchase to arrive
W.LATE = 0.6       -- seconds what was already bought may still take to arrive after an error, or as the vendor closes
W.REST = 1         -- seconds after a click's purchases before the next click counts
W.SETTLE = 10      -- seconds before the same item is offered for a step again: the route counts it first
W.WIDE, W.NARROW, W.TALL = 300, 186, 20   -- the button's place; narrow: between the vendor's page buttons
W.BOX = 40
W.ICON = 16         -- the item's picture, left of the button, where there's room
W.SMALL = 0.85      -- words drawn this much smaller still count as fitting (TextFit.lua's smallest step draws them)
W.ROWS = 4          -- what the next clicks buy: lines without Ctrl
W.SOLD_OUT, W.FULL, W.POOR = "stock", "bags", "money"

ns:OnLoad(function(db) db.vendorBuy = db.vendorBuy or {} end)
function W.On() return not (ns.db and ns.db.vendorBuy and ns.db.vendorBuy.on == false) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a number as purchases. max: the most one purchase takes; bundle: how many are sold at a time. -> { 20, 12 }
function W.Lots(n, max, bundle)
    bundle = math.max(1, bundle or 1)
    local per = math.max(1, math.floor((max or 1) / bundle)) * bundle
    local out = {}
    local left = math.ceil((n or 0) / bundle) * bundle
    while left > 0 do
        out[#out + 1] = math.min(per, left)
        left = left - per
    end
    return out
end
-- Pure: purchases in words: "20, then 12", "3 lots of 20, then 12".
function W.LotWords(lots)
    local n, first, last = #lots, lots[1], lots[#lots]
    if n == 0 then return "nothing" end
    if n == 1 then return tostring(first) end
    if n == 2 and first ~= last then return string.format("%d, then %d", first, last) end
    if first == last then return string.format("%d lots of %d", n, first) end
    return string.format("%d lots of %d, then %d", n - 1, first, last)
end

-- Pure: may Flow buy this at all? it: ns.api.MerchantItem's.
function W.Plain(it)
    return it ~= nil and not it.extended and it.purchasable ~= false and (it.price or 0) > 0 and it.price < W.HIGH
end

-- Pure: what a number comes to. it: { price (a bundle's), stack (the bundle), available }; max: the most a purchase takes;
-- have: { money, free (slots), room (in stacks you've begun), size (its stack in your bags) }, each nil when not known.
-- -> { want (n in whole bundles), n (what can be bought), cost, why (what stops the rest), lots }
function W.Plan(n, it, max, have)
    local bundle = math.max(1, it.stack or 1)
    local want = math.ceil(math.max(0, n or 0) / bundle) * bundle
    local p = { want = want, n = want }
    local function most(m, why)
        m = math.max(0, math.floor(m / bundle) * bundle)
        if m < p.n then p.n, p.why = m, why end
    end
    local left = it.available
    -- (Whether the game counts what's left in things or in bundles isn't known: never less than one bundle.)
    if left and left >= 0 then most(left > 0 and math.max(left, bundle) or 0, W.SOLD_OUT) end
    if have.free then most(have.free * (have.size or max or 1) + (have.room or 0), W.FULL) end
    if have.money then most(math.floor(have.money / it.price) * bundle, W.POOR) end
    p.cost = math.floor(p.n / bundle * it.price + 0.5)
    -- (The game asks before a dear purchase: Flow doesn't make one in its place.)
    if p.cost >= W.HIGH then p.n, p.cost, p.why = 0, 0, "dear" end
    p.lots = W.Lots(p.n, max, bundle)
    return p
end

W.PART = { stock = "all they have", bags = "bags full", money = "all you can pay" }
W.NONE = { stock = "None left here", bags = "Bags full", money = "Not enough money", dear = "Too dear for one click" }
-- Pure: the button's words, the longest first; then what's left to cut: the name, between head and tail (W.Fit). alone: what
-- to say when there's no room for a name. The price is in all of them, and so is what's in the way when nothing can be bought.
-- coin(copper) -> text; short: the same for the shorter ones (nil: coin)
function W.Words(p, name, coin, short)
    if p.want <= 0 then return { "How many?" } end
    if p.n <= 0 then
        local why = W.NONE[p.why] or "Can't buy it"
        return { string.format("%s: %d %s", why, p.want, name), why .. ": " .. name, head = why .. ": ", tail = "", alone = why }
    end
    local price, brief = coin(p.cost), (short or coin)(p.cost)
    if p.n >= p.want then
        local out = { string.format("Buy %d %s: %s", p.n, name, price), head = "", tail = " " .. brief }
        if p.n > 1 then out[2] = string.format("%d %s %s", p.n, name, brief) end
        out[#out + 1] = name .. " " .. brief
        return out
    end
    local head = string.format("%d of %d ", p.n, p.want)
    return { string.format("Buy %s%s (%s): %s", head, name, W.PART[p.why] or "not all", price), head .. name .. " " .. brief, head = head, tail = " " .. brief }
end
-- Pure: the words that fit. texts: W.Words'; room: the width for them; wide(text) -> its width (nil: not known, taken to fit).
-- -> the text, "whole", "small" (whole, in smaller letters) or "cut" (the name's end is "...")
function W.Fit(texts, name, room, wide)
    for _, s in ipairs(texts) do
        local w = wide(s)
        if not w or w <= room then return s, "whole" end
    end
    local last = texts[#texts]
    if not texts.head or wide(last) * W.SMALL <= room then return last, "small" end
    local letters = {}
    for c in name:gmatch("[\1-\127\194-\244][\128-\191]*") do letters[#letters + 1] = c end
    local function cut(n) return texts.head .. table.concat(letters, "", 1, n):gsub("%s+$", "") .. "..." .. texts.tail end
    local low, high = 0, #letters - 1   -- (low fits, as far as is known)
    while low < high do
        local mid = math.ceil((low + high) / 2)
        if wide(cut(mid)) <= room then low = mid else high = mid - 1 end
    end
    if low < 3 and texts.alone then return texts.alone, "cut" end
    return cut(math.max(low, 1)), "cut"
end

-- Pure: what the clicks after this one would buy, with what this one leaves of your money and bags. o: an offer with its
-- list (all your route's, in order). -> { { name, plan } }: what can be bought first
function W.Then(o)
    local money, free = o.have.money, o.have.free
    local function take(x, p)
        money = money and money - p.cost
        if free then free = math.max(0, free - math.ceil(math.max(0, p.n - (x.have.room or 0)) / (x.have.size or x.max or 1))) end
    end
    take(o, o.plan)
    local can, cant = {}, {}
    for _, x in ipairs(o.list or {}) do
        if x ~= o then
            local p = W.Plan(x.need, x.it, x.max, { money = money, free = free, room = x.have.room, size = x.have.size })
            if p.n > 0 then take(x, p) end
            local to = p.n > 0 and can or cant
            to[#to + 1] = { name = x.name, plan = p }
        end
    end
    for _, r in ipairs(cant) do can[#can + 1] = r end
    return can
end
-- Pure: this click in words, what's in the way first. own: the item's own tooltip is above, with its name.
function W.ClickLine(o, coin, own)
    local p = o.plan
    local what = own and "" or " " .. o.name
    if p.want <= 0 then return "Type how many" .. (own and "" or " " .. o.name) .. " in the box." end
    if p.n <= 0 then
        local all = coin(math.floor(p.want / math.max(1, o.it.stack or 1) * o.it.price + 0.5))
        local tail = p.why == W.POOR and string.format(": %d%s cost%s %s%s", p.want, what, p.want == 1 and "s" or "", all, o.have.money and ", you have " .. coin(o.have.money) or "")
            or p.why == W.SOLD_OUT and (own and "" or ":" .. what) or p.why == W.FULL and string.format(": no room for %d%s", p.want, what)
            or string.format(": %d%s, %s", p.want, what, all)
        return (W.NONE[p.why] or "Can't buy it") .. tail .. "."
    end
    if p.n < p.want then
        local why = W.PART[p.why] or "not all"
        return string.format("%s: this click buys %d of %d%s for %s.", why:sub(1, 1):upper() .. why:sub(2), p.n, p.want, what, coin(p.cost))
    end
    return string.format("This click buys %d%s for %s.", p.n, what, coin(p.cost))
end
-- Pure: the button's tooltip, its first line gold. o: what's offered (W.Look); own: the item's own tooltip is above.
-- -> lines, and those for Ctrl
function W.TipLines(o, coin, own)
    local p = o.plan
    local out, more = { W.ClickLine(o, coin, own) }, {}
    if #p.lots > 1 then
        out[#out + 1] = string.format("In %d purchases: %s.", #p.lots, W.LotWords(p.lots))
        more[#more + 1] = string.format("The game sells %d at most in one purchase. Flow makes the next when the last is in your bags.", p.lots[1])
    end
    if (o.it.stack or 1) > 1 then
        out[#out + 1] = string.format("Sold %d at a time%s.", o.it.stack, p.want > (o.need or p.want) and string.format(", so %d for the %d you need", p.want, o.need) or "")
    end
    local w = o.wanted
    if w then
        out[#out + 1] = #w.fors > 0 and "For " .. table.concat(w.fors, " and ") .. "." or w.whys[1] or "For your route."
        for _, s in ipairs(w.whys) do if s ~= out[#out] then more[#more + 1] = s end end
    end
    -- (One click buys one thing: the others are named with the click they'd take.)
    local rows, sum, buys = {}, p.cost, p.n > 0 and 1 or 0
    for i, r in ipairs(W.Then(o)) do
        local q = r.plan
        if q.n > 0 then
            sum, buys = sum + q.cost, buys + 1
            rows[i] = string.format("Then %s %s, %s%s%s.", q.n < q.want and q.n .. " of " .. q.want or q.n, r.name, coin(q.cost),
                q.n < q.want and " (" .. (W.PART[q.why] or "not all") .. ")" or "", i == 1 and ", with the next click" or "")
        else
            rows[i] = string.format("Can't buy %d %s: %s.", q.want, r.name, q.why == W.POOR and "not enough money" .. (p.n > 0 and " left" or "") or (W.NONE[q.why] or "can't buy it"):lower())
        end
    end
    local short, left = ns.tipRows.Cut(rows, W.ROWS)
    for _, s in ipairs(short) do out[#out + 1] = s end
    if buys > 1 then out[#out + 1] = string.format("In all: %s.", coin(sum)) end
    if left > 0 then for i = #short, #rows do more[#more + 1] = rows[i] end end
    return out, more
end
-- Pure: the line on the item at the vendor, when Flow wants more than a purchase takes. button: Flow's button is there for it.
function W.NeedLine(need, max, bundle, button)
    local lots = W.Lots(need, max, bundle)
    if #lots < 2 then return nil end
    return string.format("Flow needs %d: buy %s%s", need, W.LotWords(lots), button and ". The button below does it in one click" or "")
end

-- Pure: what steps want a thing for. steps: BS.Merge's. -> { fors = { "your Cooking" }, whys = { a sentence each } }
function W.For(steps)
    local out, seen = { fors = {}, whys = {} }, {}
    local function add(list, s)
        if type(s) == "string" and s ~= "" and not seen[s] then seen[s] = true; list[#list + 1] = s end
    end
    for _, s in ipairs(steps) do
        local g, profs = s.g, s.f.profs or {}
        for _, prof in ipairs(profs) do add(out.fors, "your " .. prof) end
        if #profs == 0 then add(out.fors, g.title) end
        add(out.whys, type(g.because) == "table" and g.because.words or g.because)
    end
    return out
end
-- Pure: what the route's steps still want from vendors. goals: steps; gained(f) -> how many came into your bags since the
-- step was made (f: its goal.buys). -> { { id, name, need, wanted = W.For's } }, in the steps' order
function W.Wants(goals, gained)
    local out = {}
    for _, it in ipairs(ns.buySteps.Merge(goals, nil, "vendor")) do
        local came = 0
        for _, s in ipairs(it.steps) do came = math.max(came, gained(s.f) or 0) end
        local need = it.need - came
        if need > 0 then out[#out + 1] = { id = it.id, name = it.name, need = need, wanted = W.For(it.steps) } end
    end
    return out
end

-- Pure: the one to offer: the first that can be bought, else the first. offers: in order.
function W.First(offers)
    for _, o in ipairs(offers) do if o.plan.n > 0 then return o end end
    return offers[1]
end

-- Pure: how a click ended, in words for the chat (nil: all of it came, the game has said so) and for the diagnostics.
function W.EndWords(r)
    local short = r.why and string.format("bought %d of %d %s, then stopped: %s", r.got, r.n, r.name, r.why) or nil
    return short, string.format("asked for %d %s (%s) for %dc; came: %d; %s", r.n, r.name, W.LotWords(r.lots), r.cost, r.got, r.why and ("stopped: " .. r.why) or "all of it")
end

-------------------------------------------------------------------------------
-- From the game (each its own function: the self-tests stand in for these)
-------------------------------------------------------------------------------
function W.Now() return GetTime() end
function W.Money() return A.Safe(GetMoney and GetMoney()) end
function W.Count(id) return A.Count(id) end
function W.Item(i) return A.MerchantItem(i) end
function W.Total() return A.MerchantCount() end
function W.Max(i)
    local ok, n = pcall(function() return GetMerchantItemMaxStack and GetMerchantItemMaxStack(i) end)
    return ok and tonumber(n) or 1
end
-- The one line that spends your money. Only W.Next calls it, for a click.
function W.Buy(i, n) BuyMerchantItem(i, n) end
-- The vendor's own list is what's showing (not the buyback tab).
function W.Open()
    local f = MerchantFrame
    return f ~= nil and f:IsShown() and (f.selectedTab or 1) == 1
end
-- Your money and the room in your bags for an item. Bags that take only some things aren't counted.
function W.Have(id)
    local size
    if A.ItemInfo then
        local ok, _, _, _, _, _, _, _, stack = pcall(A.ItemInfo, id)
        size = ok and tonumber(stack) or nil
    end
    local room, C = 0, C_Container
    if size and size > 1 and C and C.GetContainerItemInfo and W.Count(id) > 0 then
        for bag = 0, (NUM_BAG_SLOTS or 4) do
            for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
                local info = C.GetContainerItemInfo(bag, slot)
                if info and info.itemID == id then room = room + math.max(0, size - (info.stackCount or size)) end
            end
        end
    end
    return { money = W.Money(), free = ns.lootRoom and ns.lootRoom.Free(true) or nil, room = room, size = size }
end
function W.Coin(c) return ns.MoneyIcons(c, 11) end
function W.Icon(id) return A.ItemIcon and A.ItemIcon(id) or nil end
-- How wide a text would be on button b, at full size (nil: the game doesn't say).
function W.Wide(b, text)
    b:SetText(text)
    local fs = b:GetFontString()
    return fs and fs.GetUnboundedStringWidth and A.Safe(fs:GetUnboundedStringWidth()) or nil
end
local function build()
    local ok, v, b = pcall(function() return GetBuildInfo() end)
    return ok and (tostring(v) .. "." .. tostring(b)) or "?"
end
-- Has this version of the game refused Flow a purchase?
function W.Refused() return ns.db.vendorBuy ~= nil and ns.db.vendorBuy.refused ~= nil and ns.db.vendorBuy.refused == build() end

-- The steps that want something from a vendor: the route's, and those held only for money (some of it can be paid).
function W.Goals()
    local out = {}
    for _, g in ipairs(ns.buySteps.Goals()) do out[#out + 1] = g end
    for _, g in ipairs(ns.nav and ns.nav.blockedGoals or {}) do if g.unpayable then out[#out + 1] = g end end
    return out
end

-------------------------------------------------------------------------------
-- What's offered
-------------------------------------------------------------------------------
W.bought = {}   -- [item ID] = when a click last bought it

-- One offer: n of the vendor's item i. wanted: what for (W.For's; nil: your own number).
-- -> { index, id, name, need, it, max, have, plan, wanted }, or nil when Flow can't buy it
function W.Offer(i, n, name, wanted)
    local it = W.Item(i)
    if not W.Plain(it) then return nil end
    local max, have = W.Max(i), W.Have(it.id)
    return { index = i, id = it.id, name = name or ns.buySteps.NameOf(it.id), need = n, it = it, max = max, have = have, wanted = wanted,
             plan = W.Plan(n, it, max, have) }
end
-- What your route wants that this vendor sells: offers, in the route's order.
function W.ForRoute()
    local wants = W.Wants(W.Goals(), ns.buySteps.Gained)
    if #wants == 0 then return {} end
    local at, out = {}, {}
    for i = 1, W.Total() do
        local it = W.Item(i)
        if it and not at[it.id] and W.Plain(it) then at[it.id] = i end
    end
    for _, w in ipairs(wants) do
        local was = W.bought[w.id]
        if at[w.id] and not (was and W.Now() - was < W.SETTLE) then out[#out + 1] = W.Offer(at[w.id], w.need, w.name, w.wanted) end
    end
    return out
end
-- What the button is for now: the item you Shift-clicked, else your route's (list: all it wants here).
function W.Look()
    if not (W.On() and W.Open()) or W.Refused() then return nil end
    local k = W.picked
    if k then
        local it = W.Item(k.index)
        if it and it.id == k.id then return W.Offer(k.index, k.n, k.name) end
        W.picked = nil   -- (another page of the vendor's list, or it's sold out)
    end
    local list = W.ForRoute()
    local o = W.First(list)
    if o then o.list = list end
    return o
end

-------------------------------------------------------------------------------
-- Buying
-------------------------------------------------------------------------------
-- W.run: the click being carried out: { index, id, name, price, n, cost, lots, i, before, got }

-- It's over. why: what stopped it (nil: all of it came).
function W.Done(why)
    local r = W.run
    if not r then return end
    W.run, W.picked = nil, nil
    r.why = why
    W.rest, W.bought[r.id] = W.Now() + W.REST, W.Now()
    local say, log = W.EndWords(r)
    W.last = log
    ns:Log("vendor", log)
    if say then ns:Print(say) end
    W.Paint()
    ns.perf.Later(W.REST, W.Paint)
    ns.perf.Later(W.SETTLE + 0.5, W.Paint)
end

-- The next purchase of the click.
function W.Next()
    local r = W.run
    if not r or r.before then return end
    local lot = r.lots[r.i]
    if not lot then return W.Done() end
    if not W.Open() then return W.Done("the vendor closed") end
    local it = W.Item(r.index)
    if not (W.Plain(it) and it.id == r.id and it.price == r.price) then return W.Done("the vendor's list changed") end
    local money = W.Money()
    if money and money < lot / math.max(1, it.stack or 1) * it.price then return W.Done("not enough money") end
    r.before = W.Count(r.id)
    local i = r.i
    local ok, err = pcall(W.Buy, r.index, lot)
    if not ok then return W.Done(tostring(err)) end
    -- (A refusal, or an error the game says at once, has ended it already.)
    if W.run == r and r.i == i then ns.perf.Later(W.WAIT, function() if W.run == r and r.i == i then W.Came("the game didn't answer") end end) end
end
-- Something says stop (why). What's on its way is still counted: it ends a moment later.
function W.Stop(why)
    local r = W.run
    if not r then return end
    if not r.before then return W.Done(why) end
    r.err = r.err or why
    local i = r.i
    ns.perf.Later(W.LATE, function() if W.run == r and r.i == i then W.Came(r.err) end end)
end
-- Did the purchase arrive? stop: end here whatever came (why).
function W.Came(stop)
    local r = W.run
    if not (r and r.before) then return end
    local lot = r.lots[r.i]
    local n = math.max(0, W.Count(r.id) - r.before)
    if n < lot and not stop then return end
    r.got, r.before = r.got + n, nil
    if n > lot then return W.Done("more came than was asked for") end
    if n < lot then return W.Done(stop) end
    r.i = r.i + 1
    -- (The last one is in your bags: an error that came with it stops nothing.)
    if r.lots[r.i] and r.err then return W.Done(r.err) end
    W.Paint()
    W.Next()
end

-- Your click. shown: the offer the button named. -> did it buy?
function W.Click(shown)
    if W.run or not shown or W.Now() < (W.rest or 0) then return false end
    local o = W.Look()
    -- Not what the button said any more: say the new number, buy nothing.
    if not (o and o.id == shown.id and o.index == shown.index and o.plan.n == shown.plan.n and o.plan.cost == shown.plan.cost and o.plan.n > 0) then
        W.Paint()
        return false
    end
    W.run = { index = o.index, id = o.id, name = o.name, price = o.it.price, n = o.plan.n, cost = o.plan.cost, lots = o.plan.lots, i = 1, got = 0 }
    W.Next()
    W.Paint()
    return true
end

-- You Shift-clicked an item: a box for any number of it.
function W.Pick(i)
    if W.run or not (W.On() and W.Open()) or W.Refused() then return end
    local it = W.Item(i)
    if not W.Plain(it) then return end
    local n
    for _, w in ipairs(W.Wants(W.Goals(), ns.buySteps.Gained)) do if w.id == it.id then n = w.need end end
    W.picked = { index = i, id = it.id, name = ns.buySteps.NameOf(it.id), n = n or W.Max(i) }
    W.Paint()
end

-------------------------------------------------------------------------------
-- The button
-------------------------------------------------------------------------------
-- Made once, in the vendor's window (parent: another one, for the tests).
function W.Build(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 1) + 10)
    f:SetSize(W.WIDE, W.TALL)
    f:SetPoint("BOTTOM", parent, "BOTTOM", -1, 100)   -- (between the last items and the page buttons' words)
    f.box = ns.ui.TextBox(f, { width = W.BOX, numeric = true, max = 4, justify = "RIGHT",
        tip = { "How many?", "Any number: Flow buys it a stack at a time." },
        onChange = function(_, text, user)
            if user and W.picked then W.picked.n = tonumber(text) or 0; W.Paint() end
        end,
        -- Not the house rule: Enter stays in the box. The game's own Shift-click box is open too and takes the keyboard as
        -- soon as this one lets go, so a second Enter would buy what it says there.
        onEnter = function(box) box:HighlightText() end,
        -- Not the house rule either: Escape puts the box away, as it does the game's.
        onEscape = function(box) box:ClearFocus(); W.picked = nil; W.Paint() end })
    f.box:SetPoint("LEFT", 6, 0)
    f.go = ns.theme.PanelButton(f, "", W.WIDE, W.TALL)
    f.go:SetPoint("RIGHT")
    if f.go.SetMotionScriptsWhileDisabled then f.go:SetMotionScriptsWhileDisabled(true) end
    f.go:SetScript("OnClick", function() W.Click(f.offer) end)
    ns.priceChart.AltClick(f.go, function() return f.offer and f.offer.id end)
    f.go.flowTipBeside = true   -- (as the vendor's own items have theirs: ns.Tip)
    f.go.flowVendorBuy = f
    f.go:SetScript("OnEnter", W.Over)
    f.go:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.icon = f.go:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(W.ICON, W.ICON)
    f.icon:SetPoint("RIGHT", f.go, "LEFT", -3, 0)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f:Hide()
    return f
end

-------------------------------------------------------------------------------
-- Pointing at it
-------------------------------------------------------------------------------
-- Flow's lines, into tt. full: with those for Ctrl. -> how many without them
function W.WriteTip(tt, f, own, full)
    local r, o = W.run, f.offer
    local lines, more
    if r then lines, more = { string.format("Buying%s: %d of %d are in your bags.", own and "" or " " .. r.name, r.got, r.n) }, {}
    else lines, more = W.TipLines(o, W.Coin, own) end
    if own then tt:AddLine(ns.itemTip.RULE) end
    for i, s in ipairs(lines) do tt:AddLine(s, 1, i == 1 and 0.82 or 1, i == 1 and 0 or 1, true) end
    if full then for _, s in ipairs(more) do tt:AddLine(s, 0.8, 0.8, 0.8, true) end end
    return #lines + (own and 1 or 0)
end
-- The mouse over the button. Flow's lines go in as a part of the item's tooltip (below), so they're there again when the game
-- fills it a second time: an item it hadn't loaded, Ctrl. Where no part is asked (the item isn't known yet), they go in here.
function W.Over(b)
    local f = b.flowVendorBuy
    if not f.offer then return end
    ns.Tip(b, "ANCHOR_RIGHT")
    W.wrote = nil
    local own = ns.buttonTip.Own(GameTooltip, { item = f.offer.id })
    if not W.wrote then W.WriteTip(GameTooltip, f, own, ns.hands.Ctrl()) end
    GameTooltip:Show()
    local x, y = A.Safe(GameTooltip:GetLeft()), A.Safe(GameTooltip:GetTop())
    W.tip = string.format("%s, %s, %s lines, %s%s", f.offer.name, own and "the item's own and Flow's" or "Flow's lines only", tostring(A.Safe(GameTooltip:NumLines())),
        GameTooltip:IsShown() and "shown" or "NOT shown", x and y and string.format(" at %.0f, %.0f (the button's right edge %.0f)", x, y, A.Safe(b:GetRight()) or 0) or "")
end

-- Puts the words on the button, and the item's picture beside it where that costs none of them. room: the width for both.
-- Worked out again only when something of it changed.
local function say(f, texts, name, icon, room)
    local key = table.concat(texts, "\n") .. "\n" .. room .. tostring(icon)
    if f.said == key then return end
    local function fit(w) return W.Fit(texts, name, w - 12, function(s) return W.Wide(f.go, s) end) end
    local width, text, how = room, fit(room)
    if icon then
        local small = room - W.ICON - 3
        if how == "whole" and fit(small) == text then width = small else icon = nil end
    end
    f.icon:SetTexture(icon)
    f.icon:SetShown(icon ~= nil)
    f.go:SetHitRectInsets(icon and -W.ICON - 3 or 0, 0, 0, 0)   -- (the picture is part of the button)
    f.go:SetWidth(width)
    f.go:SetText(text)
    f.said, f.how = key, how
end
local function away(f)
    f.offer = nil
    f:Hide()
    ns.TipAgain(f.go)   -- (its tooltip goes with it)
end
-- Draws the button for what there is now, in f (nil: the vendor window's own).
function W.Draw(f)
    local r = W.run
    local o = not r and W.Look() or nil
    if not (r or o) then return away(f) end
    local picked = not r and W.picked ~= nil
    local wide = W.Total() > (MERCHANT_ITEMS_PER_PAGE or 10) and W.NARROW or W.WIDE
    f:SetWidth(wide)
    f.box:SetShown(picked)
    if picked and not f.box:HasFocus() then ns.ui.Put(f.box, W.picked.n) end
    f.offer = o or f.offer
    local texts, name
    if r then
        local of = string.format(": %d of %d", r.got, r.n)
        texts, name = { "Buying " .. r.name .. of, r.name .. of, head = "", tail = of }, r.name
    else
        texts, name = W.Words(o.plan, o.name, W.Coin, ns.Money), o.name
    end
    say(f, texts, name, W.Icon(r and r.id or o.id), picked and wide - W.BOX - 12 or wide)
    f.go:SetEnabled(not r and o.plan.n > 0 and W.Now() >= (W.rest or 0))
    f:Show()
    ns.TipAgain(f.go)
end
local frame
function W.Paint()
    if not W.Open() then
        W.picked = nil
        if frame then away(frame) end
        return
    end
    if not frame then
        if not (W.run or W.Look()) then return end   -- (nothing to offer: nothing made)
        frame = W.Build(MerchantFrame)
    end
    W.Draw(frame)
end
function W.PaintSoon() ns.perf.Soon("vendor: what your route buys", W.Paint) end

-------------------------------------------------------------------------------
-- The item's tooltip, at the vendor
-------------------------------------------------------------------------------
-- (Its stack size stays under Ctrl, ItemSource.lua: this line is only there when one purchase isn't enough.)
function W.TipFor(owner, id)
    if not (id and W.On() and W.Open()) then return nil end
    local name = owner and owner.GetName and owner:GetName()
    if not (type(name) == "string" and name:find("^MerchantItem%d+ItemButton$")) then return nil end
    local was = W.bought[id]
    if W.run or (was and W.Now() - was < W.SETTLE) then return nil end
    for _, w in ipairs(W.Wants(W.Goals(), ns.buySteps.Gained)) do
        if w.id == id then
            local i = owner:GetID()
            local it = W.Item(i)
            if not (it and it.id == id) then return nil end
            local o = frame and frame:IsShown() and frame.offer
            return W.NeedLine(w.need, W.Max(i), it.stack, o and o.id == id and o.plan.n >= o.plan.want)
        end
    end
    return nil
end
-- Under Flow's button: what the click buys, right under the item's own lines.
ns:Register("itemTipPart", "vendorButton", { order = 12, top = true, write = function(tt, _, id)
    local owner = tt:GetOwner()
    local f = type(owner) == "table" and owner.flowVendorBuy
    if not (f and f.offer and f.offer.id == id) then return end
    tt.flowTop = W.WriteTip(tt, f, true, true)
    W.wrote = true
end })
ns:Register("itemTipPart", "vendorBuy", { order = 12, write = function(tt, _, id)
    local line = W.TipFor(tt:GetOwner(), id)
    if line then tt:AddLine(line, 1, 0.82, 0, true) end
end })

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local hooked = false
ns:On("MERCHANT_SHOW", function()
    W.picked = nil
    if not hooked then
        hooked = true
        -- After the game's own work, and only read: a page or a tab turned, a Shift-click that opens its box.
        if type(MerchantFrame_Update) == "function" then hooksecurefunc("MerchantFrame_Update", W.PaintSoon) end
        if type(MerchantItemButton_BuyMultipleStacks) == "function" then
            hooksecurefunc("MerchantItemButton_BuyMultipleStacks", function(b)
                local i = b and b.GetID and b:GetID()
                if i then W.Pick(i) end
            end)
        end
    end
    W.PaintSoon()
end)
for _, ev in ipairs({ "MERCHANT_UPDATE", "BAG_UPDATE_DELAYED", "PLAYER_MONEY" }) do
    ns:On(ev, function()
        if W.run and ev ~= "PLAYER_MONEY" then W.Came() end
        if frame or W.Open() then W.PaintSoon() end
    end)
end
ns:On("MERCHANT_CLOSED", function()
    W.Stop("the vendor closed")
    W.picked = nil
    if frame then away(frame) end
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    if not W.run then return end
    msg = A.Safe(msg)
    W.Stop(type(msg) == "string" and msg ~= "" and ("the game said \"" .. msg .. "\"") or "the game said no")
end)
-- The game refused Flow the purchase itself: no button any more on this version of the game.
function W.Blocked(addon, func)
    if addon ~= ADDON or not tostring(func):find("BuyMerchantItem", 1, true) then return end
    ns.db.vendorBuy.refused = build()
    if W.run then W.Done("the game doesn't let Flow buy here. Its own Shift-click box takes one stack at a time") end
    W.Paint()
end
ns:On("ADDON_ACTION_BLOCKED", W.Blocked)
ns:On("ADDON_ACTION_FORBIDDEN", W.Blocked)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Buy what your route needs from a vendor in one click",
        tip = "At a vendor who sells what a step wants, a button in the vendor's window buys the number you still need, also when it's more than a stack. "
            .. "Shift-click an item there for any other number.",
        synonyms = { "vendor", "merchant", "buy", "stack", "number" },
        get = W.On, set = function(on) ns.db.vendorBuy.on = on and true or false; W.Paint() end }
end

-- The diagnostics ("--- vendor buying"): one line.
function W.Lines()
    return { string.format("  %s; last click: %s", not W.On() and "off" or W.Refused() and "the game refused Flow a purchase: no button on this version"
        or "on", W.last or "none this session"),
        "  the button pointed at, last: " .. (W.tip or "not this session") }
end
