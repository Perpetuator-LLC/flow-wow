-------------------------------------------------------------------------------
-- Flow - Items/Experiments.lua
-- Auction house experiments: a hypothesis, the things you try it with, and
-- what came of each post (0.35.532).
--
-- "Can we try this just to collect data, just to start learning? Look at it
-- like it's a game and an experiment, and here's an hypothesis, and let's try
-- it. And then let's keep trying things based off of what we're seeing."
--
-- An experiment has a name, a hypothesis in your words, and its items, each
-- "test" or "control". From then on:
--   * every post of one of its items is kept with the experiment: the ones
--     Flow Auctions makes and the ones made in the game's own window (Flow
--     follows the game's posting calls after they've run; it changes nothing);
--   * each post is an "anchor" (at three times the item's cheapest post in
--     the experiment, or more) or an "offer" (the rest);
--   * what came of it: a sale letter at that post's price is its sale, at the
--     time the game said "A buyer has been found" (else when the letter was
--     read); a returned auction ("expired", "cancelled") goes against the
--     oldest post of that item still up;
--   * the results, item by item: posted, sold, back unsold, still up, hours to
--     sell, what the sales brought after the house's cut, and the deposits.
-- And "watch" (any item, and every item of an experiment): at each whole read
-- of the auction house Flow keeps its listings by price (how many, how many
-- auctions, how many sellers: a count, never a name), so the results can say
-- what went between two reads: "2 gone at 50s between 10:12 and 10:40".
--   /flow exp                       the experiments and their results
--   /flow exp start <name> | <hypothesis>
--   /flow exp add <name> test|control <item> [at <price>]   (shift-click the item, or its name)
--   /flow exp price <name> <price> <item>   (0.35.725: the plan's price: Post next lists it at that)
--   /flow exp watch <item>   /flow exp unwatch <item>
--   /flow exp end <name>     /flow exp forget <name>
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local X = {}
ns.experiments = X

X.ANCHOR_X = 3        -- a post at this many times the item's cheapest post, or more, is an anchor
X.KEEP_POSTS, X.KEEP_NOTES, X.KEEP_READS = 400, 400, 60
X.MATCH = 2           -- copper: a sale letter's price and a post's may differ this much (rounding)

ns:OnLoad(function(saved)
    saved.exps = saved.exps or {}
end)
ns:PerCharacter("exps")   -- one character's auctions
local function store()
    ns.db.exps = ns.db.exps or {}
    local s = ns.db.exps
    s.list, s.posts, s.notes, s.watch = s.list or {}, s.posts or {}, s.notes or {}, s.watch or {}
    return s
end
local function capped(list, max)
    while #list > max do table.remove(list, 1) end
end
local function money(c) return (ns.auction and ns.auction.Money or ns.Money)(c) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the experiment an item is in (active ones only): name, its role.
function X.ExpOf(list, itemName)
    for name, e in pairs(list or {}) do
        if not e.ended and e.items and e.items[itemName] then return name, e.items[itemName].role end
    end
    return nil
end

-- (0.35.725) "I sold a couple things without doing our plan. So maybe when the plan is started, disable the
-- auto sell on those items ... so it knows not to delete it because it's now part of a line we're working."
-- An item in an experiment that's running is held: never sold to a vendor, destroyed, or posted by Flow at
-- its own price. With a planned price (/flow exp add ... at 49.99s, or /flow exp price) Post next lists it
-- at exactly that; without one Flow leaves the posting to you.
-- Pure: an item's hold. list: the experiments; id, name: the item's. -> { exp, role, price } or nil
function X.HeldIn(list, id, name)
    for expName, e in pairs(list or {}) do
        if not e.ended then
            for itemName, it in pairs(e.items or {}) do
                if (id and it.id == id) or (name and itemName == name) then
                    return { exp = expName, role = it.role, price = tonumber(it.price) }
                end
            end
        end
    end
    return nil
end
function X.Held(id, name) return X.HeldIn(store().list, id, name) end
-- Pure: an "<item> at <price>" tail split off. parse(text) -> copper or nil. -> item, price (nil: none)
function X.SplitPrice(text, parse)
    local item, p = tostring(text or ""):match("^(.-)%s+at%s+(%S+)%s*$")
    local price = p and parse and parse(p) or nil
    if item and price then return item, price end
    return text, nil
end
-- The bags' answer for an experiment's item, ahead of every other rule but your own choice.
ns:Register("disposition", "experiment", { order = 0.55, check = function(i)
    local h = X.Held(i.id, i.name)
    if not h then return nil end
    if h.price then
        return { action = "ah", reason = string.format("experiment %s (%s): Post next lists it at %s, the plan's price", h.exp, h.role or "test", money(h.price)) }
    end
    return { action = "keep", reason = string.format("experiment %s (%s): Flow won't sell or post it; post it yourself, or give it a price: /flow exp price %s <price> <item>",
        h.exp, h.role or "test", h.exp) }
end })

-- Pure: anchors and offers. posts: one item's posts -> each post gets .kind.
function X.Classify(posts)
    local min
    for _, p in ipairs(posts or {}) do
        if (p.each or 0) > 0 and (not min or p.each < min) then min = p.each end
    end
    for _, p in ipairs(posts or {}) do
        p.kind = (min and p.each >= min * X.ANCHOR_X and p.each > min) and "anchor" or "offer"
    end
    return posts
end

-- Pure: what came of each post of one item.
--   posts: oldest first ({ t, qty, each }); sales: the ledger's sale letters of it
--   ({ t, qty, bid, cut }); soldAt: the times the game said one sold (oldest
--   first); backs: the returned auctions ({ t, qty, kind })
--   -> the posts, each with .outcome ("sold" | "back" | nil: still up), .soldAt, .paid
function X.Outcomes(posts, sales, soldAt, backs)
    local used = {}
    for _, s in ipairs(sales or {}) do
        local q = math.max(1, s.qty or 1)
        local each = (s.bid or 0) / q
        local best
        for _, p in ipairs(posts) do
            if not p.outcome and (p.t or 0) <= (s.t or 0) and math.abs((p.each or 0) - each) <= X.MATCH then best = p break end
        end
        if best then
            best.outcome, best.paid = "sold", (s.bid or 0) - (s.cut or 0)
            -- (When it sold: the game's "a buyer has been found" after the post, else the letter.)
            local at
            for i, t in ipairs(soldAt or {}) do
                if not used[i] and t >= (best.t or 0) and t <= (s.t or math.huge) then at = t; used[i] = true break end
            end
            best.soldAt, best.exactly = at or s.t, at ~= nil
        end
    end
    for _, b in ipairs(backs or {}) do
        for _, p in ipairs(posts) do
            if not p.outcome and (p.t or 0) <= (b.t or 0) then p.outcome = "back" break end
        end
    end
    return posts
end

-- Pure: the middle of a list of numbers (nil: none).
function X.Median(list)
    if not list or #list == 0 then return nil end
    local s = {}
    for i, v in ipairs(list) do s[i] = v end
    table.sort(s)
    local m = math.floor((#s + 1) / 2)
    return (#s % 2 == 1) and s[m] or (s[m] + s[m + 1]) / 2
end

-- Pure: one item's tally by kind. -> { anchor = { posted, sold, back, up, hours = median, paid }, offer = {...} }
function X.Tally(posts)
    local out = {}
    for _, kind in ipairs({ "anchor", "offer" }) do out[kind] = { posted = 0, sold = 0, back = 0, up = 0, paid = 0, hours = nil } end
    local hours = { anchor = {}, offer = {} }
    for _, p in ipairs(posts or {}) do
        local k = out[p.kind or "offer"]
        k.posted = k.posted + 1
        if p.outcome == "sold" then
            k.sold, k.paid = k.sold + 1, k.paid + (p.paid or 0)
            if p.soldAt and p.t then table.insert(hours[p.kind or "offer"], (p.soldAt - p.t) / 3600) end
        elseif p.outcome == "back" then k.back = k.back + 1
        else k.up = k.up + 1 end
    end
    for kind, k in pairs(out) do k.hours = X.Median(hours[kind]) end
    return out
end

-- Pure: a whole read's listings of one item, by price: { [price] = { q, n, sellers } }.
--   listings: { { count, buyout, owner } }
function X.Levels(listings)
    local levels, owners = {}, {}
    for _, l in ipairs(listings or {}) do
        if (l.count or 0) > 0 and (l.buyout or 0) > 0 then
            local price = math.floor(l.buyout / l.count + 0.5)
            local lv = levels[price] or { q = 0, n = 0, sellers = 0 }
            levels[price] = lv
            lv.q, lv.n = lv.q + l.count, lv.n + 1
            owners[price] = owners[price] or {}
            local who = l.owner or ("?" .. lv.n)
            if not owners[price][who] then owners[price][who] = true; lv.sellers = lv.sellers + 1 end
        end
    end
    return levels
end

-- Pure: what went between two reads: { { price, gone, was, from, to } }, cheapest first.
function X.Gone(a, b)
    local out = {}
    if not (a and b) then return out end
    for price, lv in pairs(a.levels or {}) do
        local now = (b.levels or {})[price]
        local left = now and now.q or 0
        if left < lv.q then out[#out + 1] = { price = price, gone = lv.q - left, was = lv.q, from = a.t, to = b.t } end
    end
    table.sort(out, function(x, y) return x.price < y.price end)
    return out
end

-------------------------------------------------------------------------------
-- Following the game
-------------------------------------------------------------------------------

-- A post, wherever it was made: kept with its experiment (if any), and in the
-- ledger when it wasn't Flow Auctions' (that one keeps itself, with its deposit).
-- (26.52.35) Told once the auction house has taken it. sent: PostSent.lua PS.Count's (src, by, aid, t).
function X.NotePost(id, name, qty, each, sent)
    if not (name and tonumber(each)) then return end
    local s = store()
    local exp, role = X.ExpOf(s.list, name)
    if exp then
        s.posts[#s.posts + 1] = { t = time(), id = id, name = name, qty = tonumber(qty) or 1, each = tonumber(each), exp = exp, role = role }
        capped(s.posts, X.KEEP_POSTS)
        ns:Log("ah", string.format("experiment %s: posted %d x %s at %s (%s)", exp, tonumber(qty) or 1, name, money(each), tostring(role)))
    end
    local L = ns.ledger
    if not (sent and sent.src == "flow") and L and L.Posted then
        local okV, vendor = pcall(L.VendorOf, name)
        vendor = okV and vendor or nil
        -- (26.53.73: that house's deposit for that length: the game's window doesn't say what it took.)
        local rate = sent and sent.dur and ns.houseFees.Quote(sent.house, sent.dur) or L.DepositRate and L.DepositRate() or 0.2
        pcall(L.Posted, id, name, qty, each, vendor and math.floor(rate * vendor * (tonumber(qty) or 1) + 0.5) or nil, vendor, "game", sent)
    end
end

local function itemOf(loc)
    local CI = C_Item
    if not (CI and CI.GetItemID and loc) then return nil, nil end
    local okI, id = pcall(CI.GetItemID, loc)
    id = okI and tonumber(id) or nil
    local name = id and A.ItemInfo and A.ItemInfo(id) or nil
    if not name and CI.GetItemName then
        local okN, n = pcall(CI.GetItemName, loc)
        name = okN and n or nil
    end
    return id, name
end
-- (26.52.35) A post made in the game's own window: sent, and counted once the auction house has taken it, as Flow's own
-- are (PostSent.lua). Its second step, after the game's "are you sure", is a call of its own with the same values.
function X.GamePost(loc, qty, each, commodity, confirm, dur)
    if ns.posting and ns.posting.posting then return nil end   -- (Flow's own: Posting.lua P.Send)
    local PS = ns.postSent
    local id, name = itemOf(loc)
    return PS and PS.FromGame(id, name, qty, each, commodity, confirm, tonumber(dur)) or nil
end
-- (After the game's own call has run: hooksecurefunc. Nothing of the game's is changed.)
local CA = C_AuctionHouse
if CA and hooksecurefunc then
    for name, confirm in pairs({ PostItem = false, ConfirmPostItem = true }) do
        if CA[name] then
            pcall(hooksecurefunc, CA, name, function(loc, dur, qty, _, buyout) pcall(X.GamePost, loc, qty, buyout, false, confirm, dur) end)
        end
    end
    for name, confirm in pairs({ PostCommodity = false, ConfirmPostCommodity = true }) do
        if CA[name] then
            pcall(hooksecurefunc, CA, name, function(loc, dur, qty, unit) pcall(X.GamePost, loc, qty, unit, true, confirm, dur) end)
        end
    end
end

-- "A buyer has been found for your auction of X" / "... has expired": when.
ns:On("CHAT_MSG_SYSTEM", function(msg)
    local P = ns.posting
    msg = A.Safe(msg)
    if not (P and P.Parse) then return end
    local what, name = P.Parse(msg, _G.ERR_AUCTION_SOLD_S, _G.ERR_AUCTION_EXPIRED_S)
    if not what then return end
    local s = store()
    if not X.ExpOf(s.list, name) then return end
    s.notes[#s.notes + 1] = { t = time(), name = name, what = what }
    capped(s.notes, X.KEEP_NOTES)
end)

-- Watching listings: at each whole read, the watched items' levels.
-- (The set of watched item numbers is made once a read: a read goes through
-- tens of thousands of listings, too many to look each one's name up.)
local reading, watchSet = {}, {}
-- Pure: the item numbers to watch: the watched ones, and every active experiment's.
function X.WatchSet(s)
    local out = {}
    for id in pairs(s.watch or {}) do out[id] = true end
    for _, e in pairs(s.list or {}) do
        if not e.ended then
            for _, info in pairs(e.items or {}) do if info.id then out[info.id] = true end end
        end
    end
    return out
end
ns:Register("auctionRead", "experiments", {
    start = function() wipe(reading); watchSet = X.WatchSet(store()) end,
    listing = function(id, count, buyout, owner)
        if not watchSet[id] then return end
        reading[id] = reading[id] or {}
        local list = reading[id]
        list[#list + 1] = { count = count, buyout = buyout, owner = A.Safe(owner) }
    end,
    done = function(at)
        local s = store()
        for id, list in pairs(reading) do
            local w = s.watch[id] or { name = A.ItemInfo and A.ItemInfo(id) or ns.itemName.Say(id), reads = {} }
            s.watch[id] = w
            w.reads[#w.reads + 1] = { t = at, levels = X.Levels(list) }
            capped(w.reads, X.KEEP_READS)
        end
        -- (A watched item with no listing at all this read: that too is news.)
        for id, w in pairs(s.watch) do
            if not reading[id] then
                w.reads[#w.reads + 1] = { t = at, levels = {} }
                capped(w.reads, X.KEEP_READS)
            end
        end
        wipe(reading)
    end,
})

-------------------------------------------------------------------------------
-- Results
-------------------------------------------------------------------------------

-- One experiment's results, item by item: { { name, role, tally, posts } }.
function X.Results(name)
    local s = store()
    local e = s.list[name]
    if not e then return {} end
    local ledger = ns.db.ledger and ns.db.ledger.entries or {}
    local out = {}
    for item, info in pairs(e.items or {}) do
        local posts, sales, soldAt, backs = {}, {}, {}, {}
        for _, p in ipairs(s.posts) do
            if p.exp == name and p.name == item then
                posts[#posts + 1] = { t = p.t, qty = p.qty, each = p.each }
            end
        end
        local since = e.started or 0
        for _, l in ipairs(ledger) do
            if l.name == item and (l.t or 0) >= since then
                if l.kind == "sale" then sales[#sales + 1] = l
                elseif l.kind == "expired" or l.kind == "cancelled" then backs[#backs + 1] = l end
            end
        end
        for _, n in ipairs(s.notes) do
            if n.name == item and n.what == "sold" and n.t >= since then soldAt[#soldAt + 1] = n.t end
        end
        X.Classify(posts)
        X.Outcomes(posts, sales, soldAt, backs)
        out[#out + 1] = { name = item, role = info.role, tally = X.Tally(posts), posts = posts }
    end
    table.sort(out, function(a, b)
        if a.role ~= b.role then return a.role == "test" end
        return a.name < b.name
    end)
    return out
end

-- Pure: one item's line. r: X.Results' row; coin(copper) -> text
function X.ItemLine(r, coin)
    coin = coin or money
    local function part(kind, k)
        if k.posted == 0 then return nil end
        return string.format("%s %d posted, %d sold%s, %d back, %d up%s", kind == "anchor" and "anchors" or "offers", k.posted, k.sold,
            k.hours and string.format(" (in %.1f h)", k.hours) or "", k.back, k.up, k.paid > 0 and (", brought " .. coin(k.paid)) or "")
    end
    local parts = {}
    for _, kind in ipairs({ "anchor", "offer" }) do
        local p = part(kind, r.tally[kind])
        if p then parts[#parts + 1] = p end
    end
    return string.format("  %s (%s): %s", r.name, r.role, #parts > 0 and table.concat(parts, "; ") or "nothing posted yet")
end

function X.WatchLines(id, w, coin)
    coin = coin or money
    local out = {}
    local reads = w.reads or {}
    local last = reads[#reads]
    if last then
        local prices = {}
        for price, lv in pairs(last.levels or {}) do prices[#prices + 1] = { price = price, lv = lv } end
        table.sort(prices, function(a, b) return a.price < b.price end)
        local shown = {}
        for i, p in ipairs(prices) do
            if i > 5 then break end
            shown[#shown + 1] = string.format("%d at %s (%d seller%s)", p.lv.q, coin(p.price), p.lv.sellers, p.lv.sellers == 1 and "" or "s")
        end
        out[#out + 1] = string.format("  watching %s [%d]: %d read(s); at the last (%s): %s", tostring(ns.itemName.Late(w.name, id)), id, #reads,
            date("%d %b %H:%M", last.t), #shown > 0 and table.concat(shown, ", ") or "none listed")
    end
    for i = math.max(2, #reads - 5), #reads do
        for _, g in ipairs(X.Gone(reads[i - 1], reads[i])) do
            out[#out + 1] = string.format("    %d of %d gone at %s between %s and %s", g.gone, g.was, coin(g.price), date("%d %b %H:%M", g.from), date("%H:%M", g.to))
        end
    end
    return out
end

function X.Lines()
    local s = store()
    local out = { "Flow auction experiments (/flow exp start <name> | <hypothesis>):" }
    local names = {}
    for name in pairs(s.list) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local e = s.list[name]
        out[#out + 1] = string.format("%s%s, since %s%s: %s", name, e.ended and " (ended)" or "", date("%d %b %H:%M", e.started or 0),
            e.ended and (" to " .. date("%d %b", e.ended)) or "", tostring(e.hypothesis or "no hypothesis written"))
        local rows = X.Results(name)
        if #rows == 0 then out[#out + 1] = "  no items yet: /flow exp add " .. name .. " test/control <item>" end
        for _, r in ipairs(rows) do out[#out + 1] = X.ItemLine(r) end
    end
    if #names == 0 then out[#out + 1] = "  none yet" end
    for id, w in pairs(s.watch) do
        for _, l in ipairs(X.WatchLines(id, w)) do out[#out + 1] = l end
    end
    out[#out + 1] = "  /flow exp add <name> test/control <item>   /flow exp watch|unwatch <item>   /flow exp end|forget <name>"
    return out
end

-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- What an open vendor sells, as experiment candidates (0.35.535). "See if you
-- can find some experiments we can run, some vendor items I can go buy."
-------------------------------------------------------------------------------
X.CHEAP = 100         -- copper: a candidate costs at most this here, each
X.WALL_X = 20         -- the auction house's cheapest at this many times its cost: a wall
X.NEAR_X = 3          -- at this many times its cost or less: a real market, sold near cost
-- Pure: what an item's auction reads say about it, against its vendor cost.
--   cost: copper each here; reads: { n (reads it was seen at), last (cheapest at the
--   last), high } -> "empty" | "wall" | "market" | "between", and the times over cost
function X.Verdict(cost, reads)
    if not reads or (reads.n or 0) == 0 then return "empty", nil end
    local times = (cost and cost > 0) and (reads.last or 0) / cost or nil
    if not times then return "between", nil end
    if times >= X.WALL_X then return "wall", times end
    if times <= X.NEAR_X then return "market", times end
    return "between", times
end
-- Pure: the candidates, best first: cheap here, and an empty market or a wall.
--   items: { { id, name, cost, stack, sell } }; readsOf(id) -> reads (X.Verdict's)
function X.Candidates(items, readsOf)
    local out = {}
    for _, it in ipairs(items or {}) do
        if (it.cost or 0) > 0 and it.cost <= X.CHEAP then
            local verdict, times = X.Verdict(it.cost, readsOf(it.id))
            if verdict == "empty" or verdict == "wall" then
                out[#out + 1] = { id = it.id, name = it.name, cost = it.cost, stack = it.stack, sell = it.sell, verdict = verdict, times = times,
                                  reads = readsOf(it.id) }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.verdict ~= b.verdict then return a.verdict == "wall" end   -- a wall to sit under first: it's proven bait
        if (a.times or 0) ~= (b.times or 0) then return (a.times or 0) > (b.times or 0) end
        return a.cost < b.cost
    end)
    return out
end
-- The auction reads of an item, from Flow's price store (whole-house reads).
local function readsOf(id)
    local AH = ns.auction
    local prices = AH and AH.Prices and AH:Prices() or {}
    local e = prices[id]
    local h = e and (e.f or e.h)
    if type(h) ~= "table" or #h < 2 then return { n = 0 } end
    local hi = 0
    for i = 2, #h, 2 do hi = math.max(hi, h[i] or 0) end
    return { n = math.floor(#h / 2), last = h[#h], high = hi }
end
function X.VendorLines()
    local A = ns.api
    local n = A.MerchantCount and A.MerchantCount() or 0
    if n == 0 then return { "Open a vendor first, then /flow exp vendor: what it sells, as experiment candidates." } end
    local items = {}
    for i = 1, n do
        local it = A.MerchantItem(i)
        if it then
            local name, _, _, _, _, _, _, _, _, _, sell = A.ItemInfo(it.id)
            items[#items + 1] = { id = it.id, name = name or ns.itemName.Say(it.id), cost = it.price / math.max(1, it.stack or 1), stack = it.stack, sell = sell }
        end
    end
    local cands = X.Candidates(items, readsOf)
    local out = { string.format("This vendor sells %d thing(s); %d at %s or less each with an empty market or a wall:", #items, #cands, money(X.CHEAP)) }
    for i, c in ipairs(cands) do
        if i > 12 then break end
        out[#out + 1] = string.format("  %s [%d]: %s here%s; %s", c.name, c.id, money(math.floor(c.cost + 0.5)), (c.stack or 1) > 1 and (" (in " .. c.stack .. "s)") or "",
            c.verdict == "wall" and string.format("held at %s on the auction house (%d times its cost; %d read(s), highest %s)", money(c.reads.last), math.floor(c.times + 0.5), c.reads.n, money(c.reads.high))
                or "nobody lists it at the auction house: an empty market to set")
    end
    if #cands == 0 then out[#out + 1] = "  none: everything here is either dear, or sold near its cost on the auction house." end
    out[#out + 1] = "  To try one: /flow exp start <name> | <hypothesis>, then /flow exp add <name> test <item>."
    return out
end

local function itemArg(text)
    local AH = ns.auction
    local id = AH and AH.ItemId and AH.ItemId(text or "")
    local name = id and A.ItemInfo and A.ItemInfo(id) or nil
    if not name and text and not text:find("|H") and text ~= "" then name = text end
    return id, name
end

-- Commands, kept pure enough to test: -> the line to say.
function X.Command(arg)
    local s = store()
    arg = arg or ""
    local cmd, rest = arg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "start" then
        local name, hyp = rest:match("^([^|]-)%s*|%s*(.+)$")
        name = (name or rest):match("^%s*(.-)%s*$")
        if name == "" then return "/flow exp start <name> | <hypothesis>" end
        s.list[name] = s.list[name] or { started = time(), hypothesis = hyp, items = {} }
        if hyp then s.list[name].hypothesis = hyp end
        s.list[name].ended = nil
        return string.format("experiment %s started%s. Add its items: /flow exp add %s test/control <item>", name, hyp and (": " .. hyp) or "", name)
    elseif cmd == "add" then
        local name, role, item = rest:match("^(%S+)%s+(%a+)%s+(.+)$")
        role = role and role:lower()
        if not (name and s.list[name] and (role == "test" or role == "control")) then return "/flow exp add <name> test/control <item> [at <price>] (start the experiment first)" end
        local price
        item, price = X.SplitPrice(item, ns.posting and ns.posting.ParseMoney)
        local id, itemName = itemArg(item)
        if not itemName then return "Flow doesn't know that item: shift-click it into the line, or type its name once you've seen it." end
        s.list[name].items[itemName] = { role = role, id = id, price = price }
        if id then s.watch[id] = s.watch[id] or { name = itemName, reads = {} } end
        return string.format("%s is a %s item of %s: its posts are kept with it, and its listings watched at each read. %s", itemName, role, name,
            price and string.format("Held for the plan: Post next lists it at %s, and nothing sells it to a vendor.", money(price))
                or "Held for the plan: Flow won't sell or post it (give it a price with /flow exp price, or post it yourself).")
    elseif cmd == "price" then
        -- /flow exp price <name> <price> <item>: the plan's price for an item already in it.
        local name, p, item = rest:match("^(%S+)%s+(%S+)%s+(.+)$")
        local price = p and ns.posting and ns.posting.ParseMoney and ns.posting.ParseMoney(p)
        if not (name and s.list[name] and price) then return "/flow exp price <name> <price> <item>, e.g. /flow exp price leatherball 49.99s (shift-click the item)" end
        local id, itemName = itemArg(item)
        local it = itemName and s.list[name].items[itemName]
        if not it then return string.format("that item isn't in %s: add it first (/flow exp add %s test <item> at <price>)", name, name) end
        it.price, it.id = price, it.id or id
        return string.format("%s in %s: Post next lists it at %s.", itemName, name, money(price))
    elseif cmd == "watch" or cmd == "unwatch" then
        local id, itemName = itemArg(rest)
        if not id then return "Flow doesn't know that item: shift-click it into the line." end
        if cmd == "watch" then
            s.watch[id] = s.watch[id] or { name = itemName or ns.itemName.Say(id), reads = {} }
            return "watching " .. ns.itemName.Late(itemName, id) .. "'s listings at each read of the auction house."
        end
        s.watch[id] = nil
        return "not watching " .. ns.itemName.Late(itemName, id) .. " any more."
    elseif cmd == "vendor" then
        return table.concat(X.VendorLines(), "\n")
    elseif cmd == "end" or cmd == "forget" then
        if not s.list[rest] then return "no experiment called " .. rest end
        if cmd == "end" then s.list[rest].ended = time() return "experiment " .. rest .. " ended: its results stay." end
        s.list[rest] = nil
        return "experiment " .. rest .. " forgotten."
    end
    return nil
end
ns.commands.exp = function(arg)
    -- (0.35.725) What's held changes with an add, a price or an end: the bags decide again.
    if ns.disposition and ns.disposition.Invalidate then pcall(ns.disposition.Invalidate, ns.disposition) end
    if (arg or ""):lower():match("^%s*vendor") then
        for i, l in ipairs(X.VendorLines()) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    local said = X.Command(arg)
    if said then ns:Print(said) return end
    for i, l in ipairs(X.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "exp", { order = 61.5, title = "Auction experiments", lines = {
    "/flow exp start <name> | <hypothesis> - an experiment; /flow exp add <name> test/control <item> [at <price>] its items.",
    "An experiment's items are held for the plan: never sold to a vendor or destroyed. With a price (at 49.99s, or /flow exp price <name> <price> <item>) Post next lists them at exactly that; without one, you post them.",
    "Every post of its items is kept (Flow Auctions' and the game's own window), as an anchor (3 times the cheapest post or more) or an offer, with what came of it: sold (and in how many hours), back unsold, still up.",
    "/flow exp watch <item> keeps an item's listings at each read: how many at each price, from how many sellers, and what went between reads. /flow exp lists it all (also in the diagnostics).",
    "/flow exp vendor (a vendor open): what it sells for a silver or less where the auction house is empty or held far above its cost: experiment candidates.",
} })
