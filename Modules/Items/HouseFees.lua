-------------------------------------------------------------------------------
-- Flow - Items/HouseFees.lua
-- What each auction house keeps: its cut, and the deposit for a length (26.53.73).
--
-- "As I went to post it, I couldn't tell how much gold I was going to use in fees for each thing." On 29 Dec 2026 26
-- things went up at the neutral house in Booty Bay. Flow reckoned with one cut and one deposit for every house: a fifth of
-- a vendor's price. The game's quotes there were 3 times the vendor's price for 24 hours and once it for 8; at the Horde's
-- own house 60% and 20%. The five sale letters from there show a cut of 15%, the Horde's 5%. And what was learned at one
-- house was used at the other: Flow Trader took the deposit from the last 20 posts, whichever house they went to.
--
-- So this is the one place that answers for a house. It reads the ledger (each post and letter has its house since
-- 26.53.73), the newest HF.LOOK of each kind; until there are any, the figures above (HF.GUESS).
--   HF.Cut(house)               the share of a sale it keeps
--   HF.Quote(house, dur)        the deposit the game quotes, as a share of a vendor's price
--   HF.Paid(house, com)         what your purse really lost, as a share of that quote (PostSent.lua measures it)
--   HF.Back(house, com)         what a sale's letter brings back, as a share of that quote
--   HF.Dep(house, dur, com)     so: what a post costs that doesn't sell, as a share of a vendor's price
--   HF.Sunk(house, dur, com)    and what it costs even when it sells
--   HF.Cost(post)               what the deposit of one post really cost, copper
-- house: "Neutral", or your side's name (nil: the house you're at, else your side's). dur: 1, 2, 3 (Posting.lua P.HOURS).
-- com: a commodity (things that stack), or a single item. The two are apart because their letters differ: at the neutral
-- house a bag's whole deposit came back with its sale, but four stacks of leather and herbs brought back a fifth of the
-- quote. (31 Dec 2026, seven posts measured: a fifth is also all that leaves your purse for them, so the quote is wrong for
-- what stacks and the rest was never taken. HF.GUESS has it since 26.53.173.)
-------------------------------------------------------------------------------
local _, ns = ...
local HF = {}
ns.houseFees = HF

HF.LOOK = 20     -- how many of each kind it goes by, the newest
HF.SURE = 2      -- so many measurements before a paid or returned share counts
HF.LEAST = 20    -- copper: a smaller deposit says nothing, the game rounds it
HF.GUESS = {
    -- (2 hours isn't read yet at either: by the hour, like the two that are.)
    own = { cut = 0.05, quote = { 0.05, 0.20, 0.60 }, paid = { com = 1, item = 1 }, back = { com = 1, item = 1 } },
    Neutral = { cut = 0.15, quote = { 0.25, 1.00, 3.00 }, paid = { com = 0.2, item = 1 }, back = { com = 0.2, item = 1 } },
}

function HF.Own() return UnitFactionGroup and UnitFactionGroup("player") or "?" end
function HF.House() local AH = ns.auction return AH and AH.House and AH.House() or HF.Own() end
function HF.AtNeutral() return ns.auction ~= nil and ns.auction.house == "Neutral" end
-- Which of the two it is. (An entry from before houses were kept is your own side's: HF.TagOld names the others.)
local function side(house) return house == "Neutral" and "Neutral" or "own" end
HF.Side = side
local function kind(com) return com and "com" or "item" end

-------------------------------------------------------------------------------
-- Pure: what the ledger says
-------------------------------------------------------------------------------
local function median(list)
    table.sort(list)
    return list[math.floor((#list + 1) / 2)]
end
-- entries: the ledger's. -> { own, Neutral = { cut, quote = { [dur] }, paid = { com, item }, back = { com, item }, n = {
-- cut, quote = { [dur] }, paid, back } } }: nil where it says nothing (enough)
function HF.Learn(entries)
    local got = {}
    for _, s in ipairs({ "own", "Neutral" }) do
        got[s] = { cut = {}, quote = { {}, {}, {} }, paid = { com = {}, item = {} }, back = { com = {}, item = {} } }
    end
    local function add(list, v) if #list < HF.LOOK then list[#list + 1] = v end end
    for i = #(entries or {}), 1, -1 do
        local e = entries[i]
        if type(e) == "table" then
            local g = got[side(e.house)]
            if e.kind == "sale" then
                local bid, cut = tonumber(e.bid), tonumber(e.cut)
                if bid and bid > 0 and cut and cut >= 0 then add(g.cut, cut / bid) end
                local quoted, back = tonumber(e.quoted), tonumber(e.back)
                if quoted and quoted >= HF.LEAST and back then add(g.back[kind(e.com)], math.max(0, math.min(1, back / quoted))) end
            elseif e.kind == "post" and e.src ~= "game" then   -- (a post of the game's own window has no quote, only Flow's guess at one)
                local d, v, q = tonumber(e.deposit), tonumber(e.vendor), math.max(1, tonumber(e.qty) or 1)
                if d and v and v * q >= HF.LEAST and g.quote[e.dur or 0] then add(g.quote[e.dur], d / (v * q)) end
                local paid = tonumber(e.paid)
                if d and d >= HF.LEAST and paid then add(g.paid[kind(e.com)], math.min(1, paid / d)) end
            end
        end
    end
    local out = {}
    for s, g in pairs(got) do
        local o = { quote = {}, paid = {}, back = {}, n = { cut = #g.cut, quote = {}, paid = {}, back = {} } }
        if #g.cut > 0 then o.cut = math.max(0, math.min(0.5, median(g.cut))) end
        for d = 1, 3 do
            o.n.quote[d] = #g.quote[d]
            if #g.quote[d] > 0 then o.quote[d] = median(g.quote[d]) end
        end
        for _, what in ipairs({ "paid", "back" }) do
            for k, list in pairs(g[what]) do
                o.n[what][k] = #list
                if #list >= HF.SURE then o[what][k] = median(list) end
            end
        end
        out[s] = o
    end
    return out
end
-- Which house a sale letter is from, by the cut it shows: the nearer of the two. nil: too small a sale to tell.
function HF.HouseOfCut(bid, cut, own)
    bid, cut = tonumber(bid), tonumber(cut)
    if not (bid and bid > 0 and cut) then return nil end
    local a, b = math.abs(cut - bid * HF.GUESS.own.cut), math.abs(cut - bid * HF.GUESS.Neutral.cut)
    if math.abs(a - b) < 1.5 then return nil end
    return a < b and own or "Neutral"
end

-------------------------------------------------------------------------------
-- The answers
-------------------------------------------------------------------------------
local at, model
function HF.Dirty() at = nil end
function HF.Model()
    local entries = ns.db and ns.db.ledger and ns.db.ledger.entries
    local n = type(entries) == "table" and #entries or 0
    local sig = tostring(entries) .. ":" .. n .. ":" .. tostring(n > 0 and entries[n])
    if at ~= sig then at, model = sig, HF.Learn(entries) end
    return model
end
local function of(house) house = side(house or HF.House()) return HF.Model()[house], HF.GUESS[house] end
function HF.Cut(house) local m, g = of(house) return m.cut or g.cut end
function HF.Quote(house, dur) local m, g = of(house) return m.quote[dur or 2] or g.quote[dur or 2] end
-- (Their second answer: measured, not taken for granted.)
function HF.Paid(house, com) local m, g = of(house) local k = kind(com) return m.paid[k] or g.paid[k], m.paid[k] ~= nil end
function HF.Back(house, com) local m, g = of(house) local k = kind(com) return m.back[k] or g.back[k], m.back[k] ~= nil end
function HF.Dep(house, dur, com) return HF.Quote(house, dur) * (HF.Paid(house, com)) end
function HF.Sunk(house, dur, com) return HF.Quote(house, dur) * math.max(0, (HF.Paid(house, com)) - (HF.Back(house, com))) end

-- (26.53.178) What one post's deposit really cost, copper: what left your purse where that was measured, else the house's usual
-- share of what the game quoted. The quote itself was taken: 26 posts at Booty Bay from before your purse was read counted five
-- times what they cost, so what came back "had eaten the gain", and what sold "lost" 3.36g that was never paid.
-- p: the post log's record (dep) or the ledger's entry (deposit). -> copper or nil, was it measured?
function HF.Cost(p)
    local paid, quoted = tonumber(p.paid), tonumber(p.dep) or tonumber(p.deposit)
    if paid then return paid, true end
    if not quoted then return nil, false end
    return quoted * (HF.Paid(p.house or HF.Own(), p.com or (tonumber(p.qty) or 1) > 1 or HF.Commodity(p.id))), false
end

-- Is it a commodity? The game says so at an auction house (HF.Saw, from a post); else what stacks is one.
HF.kinds, HF.stacks = {}, {}
function HF.Saw(id, com) if id then HF.kinds[id] = com and true or false end end
function HF.Commodity(id)
    if not id then return false end
    if HF.kinds[id] ~= nil then return HF.kinds[id] end
    if HF.stacks[id] == nil then
        local ok, name, _, _, _, _, _, _, stack = pcall(ns.api.ItemInfo, id)
        if not (ok and name) then return false end   -- (not loaded yet: asked again)
        HF.stacks[id] = (tonumber(stack) or 1) > 1
    end
    return HF.stacks[id]
end

-- fn as if you stood at no auction house: your own side's prices and fees (AH:Price, AH.House, this file).
function HF.Home(fn, ...) return ns.auction.At(nil, fn, ...) end

-------------------------------------------------------------------------------
-- What was kept before each house had its own
-------------------------------------------------------------------------------
-- Pure: the ledger's entries named by house: a post by the post log's record of it (same item and moment), a sale by the
-- cut its letter shows, with what came back of the deposit of the post it sold (same house, name and price).
-- -> how many were a neutral house's
local function soldPost(posts, e)
    local each = e.bid / math.max(1, e.qty or 1)
    for i = #(posts or {}), 1, -1 do
        local p = posts[i]
        if p.name == e.name and p.dep and (p.sold or 0) > 0 and side(p.house) == side(e.house) and math.abs((p.each or 0) - each) <= 1 then return p end
    end
end
function HF.TagOld(entries, posts, own)
    local byKey, n = {}, 0
    for _, p in ipairs(posts or {}) do if p.id and p.t then byKey[p.id .. ":" .. p.t] = p end end
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and not e.house then
            if e.kind == "post" then
                local p = e.id and e.t and byKey[e.id .. ":" .. e.t]
                if p then e.house, e.dur = p.house, e.dur or p.dur end
            elseif e.kind == "sale" then
                e.house = HF.HouseOfCut(e.bid, e.cut, own)
                local p = e.house and e.money and soldPost(posts, e)
                if p then
                    e.back, e.quoted, e.com = math.max(0, e.money - e.bid + e.cut), math.floor(p.dep * (e.qty or 1) / math.max(1, p.qty or 1) + 0.5), (p.qty or 1) > 1 or HF.Commodity(p.id) or nil
                    if e.quoted - e.back > ns.postLog.ROUNDS then e.kept = e.quoted - e.back end
                end
            end
            if e.house == "Neutral" then n = n + 1 end
        end
    end
    return n
end
-- Pure: an item's record (Posting.lua P.Note's) is one house's. recs: your own side's, neutral: the neutral house's, both {
-- [itemID] = record }; posts: the post log's. Where the last post in it went to the neutral house, that part moves, and your
-- own side's has its own last post back. vendorOf(p) -> copper; cut: your own house's. -> how many were moved
function HF.PartRecords(recs, neutral, posts, vendorOf, cut)
    local last, n = {}, 0
    for _, p in ipairs(posts or {}) do
        if p.id then
            local l = last[p.id] or { Neutral = 0, own = 0 }
            last[p.id] = l
            local s = side(p.house)
            l[s] = l[s] + 1
            l["last" .. s] = p
        end
    end
    for id, l in pairs(last) do
        local rec, p, mine = recs[id], l.lastNeutral, l.lastown
        if rec and p and rec.postedAt == p.t and not neutral[id] then
            neutral[id] = { name = rec.name, posted = l.Neutral, lastDeposit = rec.lastDeposit, lastGain = rec.lastGain, postedAt = rec.postedAt }
            rec.posted = math.max(0, (rec.posted or 0) - l.Neutral)
            rec.postedAt, rec.lastDeposit, rec.lastGain = mine and mine.t or nil, mine and mine.dep or nil, nil
            local v = mine and mine.each and vendorOf(mine)
            if v then rec.lastGain = ns.posting.Gain(mine.each, v, mine.qty, cut) end
            n = n + 1
        end
    end
    return n
end
-- Once a character.
function HF.TagOnce()
    local log = ns.db.postLog
    if not (log and log.list) or log.houses then return end
    log.houses = 1
    local n = HF.TagOld(ns.db.ledger and ns.db.ledger.entries, log.list, HF.Own())
    HF.Dirty()
    local P, L = ns.posting, ns.ledger
    local moved = HF.PartRecords(P.Records(HF.Own()), P.Records("Neutral"), log.list, function(p) return L.VendorOf(p.name) end, HF.Cut(HF.Own()))
    if n + moved > 0 then ns:Log("ah", string.format("fees by house: %d post(s) and sale(s) were a neutral house's; %d item record(s) parted (26.53.73)", n, moved)) end
end
-- Pure but for the share (26.53.178): the letters put in the ledger while an unmeasured post counted at the quote. What the neutral
-- house kept of a sale's deposit (kept) and what a return lost (deposit), for things that stack. A thing's letters from after its
-- first measured post there are right already. -> how many were put right
function HF.MendCosts(entries, posts)
    local first, n, share = {}, 0, (HF.Paid("Neutral", true))
    for _, p in ipairs(posts or {}) do
        if p.name and p.paid and side(p.house) == "Neutral" then first[p.name] = math.min(first[p.name] or math.huge, p.t or 0) end
    end
    for _, e in ipairs(entries or {}) do
        if type(e) == "table" and e.com and side(e.house) == "Neutral" and (e.t or 0) < (first[e.name] or math.huge) then
            if e.kind == "sale" and e.kept and e.quoted then
                local kept = e.quoted * share - (e.back or 0)
                e.kept, n = kept > ns.postLog.ROUNDS and math.floor(kept + 0.5) or nil, n + 1
            elseif (e.kind == "expired" or e.kind == "cancelled") and e.deposit then
                e.deposit, n = math.floor(e.deposit * share + 0.5), n + 1
            end
        end
    end
    return n
end
-- Once a character. (A new one is marked too: its letters are right from the start.)
function HF.MendOnce()
    ns.db.postLog = ns.db.postLog or {}
    local log = ns.db.postLog
    if log.costs then return end
    log.costs = 1
    local n = HF.MendCosts(ns.db.ledger and ns.db.ledger.entries, log.list)
    HF.Dirty()
    if n > 0 then ns:Log("ah", string.format("fees by house: %d letter(s) from the neutral house put right: a fifth of the quoted deposit was paid (26.53.178)", n)) end
end
ns:On("PLAYER_LOGIN", function() pcall(HF.TagOnce) pcall(HF.MendOnce) end)

-- (The words for all this are made in HouseWords.lua. The old line kept when you were last at a neutral house:)
ns:OnLoad(function(saved) if saved.ah then saved.ah.neutralAt = nil end end)

-------------------------------------------------------------------------------
-- /flow posts and the diagnostics
-------------------------------------------------------------------------------
function HF.Lines()
    local out = { "Flow: what each auction house keeps (in brackets: how many of your posts and letters say so, 0: a first guess)" }
    local function pct(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end
    for _, h in ipairs({ HF.Own(), "Neutral" }) do
        local n = (of(h)).n
        out[#out + 1] = string.format("  %s: cut %s (%d); deposit quoted, of a vendor's price: 2 h %s (%d), 8 h %s (%d), 24 h %s (%d)", h, pct(HF.Cut(h)), n.cut,
            pct(HF.Quote(h, 1)), n.quote[1], pct(HF.Quote(h, 2)), n.quote[2], pct(HF.Quote(h, 3)), n.quote[3])
        for _, k in ipairs({ { true, "com", "things that stack" }, { false, "item", "single items" } }) do
            out[#out + 1] = string.format("    %s: your purse lost %s of the quote (%d measured); a sale brought back %s of it (%d letters)", k[3],
                pct((HF.Paid(h, k[1]))), n.paid[k[2]], pct((HF.Back(h, k[1]))), n.back[k[2]])
        end
    end
    return out
end
ns:Register("testAside", "house fees", { of = function() return HF end, empty = { "kinds", "stacks" } })
