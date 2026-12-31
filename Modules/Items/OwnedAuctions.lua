-------------------------------------------------------------------------------
-- Flow - Items/OwnedAuctions.lua
-- Your own auctions, read from the auction house (0.35.1038).
--
-- Step 2 of "What a real pricing experiment would need" (docs/TRADING.md): see our own listings. The game's
-- "A buyer has been found" line has never reached Flow on this client, and its letters' time is when the
-- mailbox was read, so whether a post was still up, and when it sold, wasn't known ("I posted 5 Kingsblood
-- and they never sold": Flow's data couldn't say). The auction house lists your own auctions, each with its
-- item, how many, the price and whether it has sold (a sold one stays on the list until its gold is in the
-- mail). So at each visit, and after each post, Flow asks for that list and keeps:
--   * on each post (PostLog.lua) and each ladder rung (PriceLadder.lua): `upAt` (the last read that still had
--     it up) and `soldSeen` (the first read that had it sold): a sale time to within two reads, not the
--     mailbox's;
--   * the list itself, per character, for Flow Price Experiments and the diagnostics' log.
-- Which calls the Forever client has, and what each entry holds (is the price each or the whole auction?),
-- isn't known yet: every read logs "[ah] owned: ..." with the first entry's fields as the game gave them, and
-- an entry's price is matched both ways.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local OW = {}
ns.ownedAuctions = OW

OW.MATCH = 1        -- copper: a post's price and an auction's may differ this much
OW.LOGGED = 0       -- reads logged with their first entry this session (OW.LOG_MAX at most)
OW.LOG_MAX = 3

ns:OnLoad(function(saved) saved.owned = saved.owned or {} end)
ns:PerCharacter("owned")
-- A line for the log and this visit's own record (Auction.lua AH.Note, 0.35.1053).
local function note(line)
    local AH = ns.auction
    if AH and AH.Note then return AH.Note(line) end
    ns:Log("ah", line)
end
local function store()
    ns.db.owned = ns.db.owned or {}
    return ns.db.owned
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- One entry as the game gave it -> { id, q, price, status ("up" | "sold"), left (seconds), aid (its number) } or nil.
-- info: OwnedAuctionInfo (itemKey.itemID or itemLink, quantity, buyoutAmount, bidAmount, status, timeLeftSeconds).
function OW.Read(info)
    if type(info) ~= "table" then return nil end
    local id = type(info.itemKey) == "table" and tonumber(info.itemKey.itemID) or nil
    if not id and type(info.itemLink) == "string" then id = tonumber(info.itemLink:match("item:(%d+)")) end
    if not id then return nil end
    local sold = info.status == 1 or info.status == "sold" or (Enum and Enum.AuctionStatus and info.status == Enum.AuctionStatus.Sold)
    return { id = id, q = math.max(1, tonumber(info.quantity) or 1), price = tonumber(info.buyoutAmount) or tonumber(info.bidAmount),
             status = sold and "sold" or "up", left = tonumber(info.timeLeftSeconds), aid = tonumber(info.auctionID) }
end
-- Does an entry stand for a post at `each` of `qty`? Its price may be each or the whole auction's.
function OW.Matches(e, id, each, qty)
    if not (e and e.id == id and e.price and each) then return false end
    if math.abs(e.price - each) <= OW.MATCH then return true end
    return math.abs(e.price - each * (qty or e.q or 1)) <= OW.MATCH * (qty or 1)
end
-- Marks one record (a post or a rung: { t, each or p, qty or q }) from one read, by itself. -> "sold" | "up" | nil
-- (A whole read goes through OW.MarkAll, where each auction stands for one post.)
function OW.Mark(rec, id, list, now)
    if not (rec and rec.t and now and now >= rec.t) then return nil end
    local each, qty = rec.each or rec.p, rec.qty or rec.q
    local up
    for _, e in ipairs(list or {}) do
        if OW.Matches(e, id, each, qty) then
            if e.status == "sold" then
                rec.soldSeen = rec.soldSeen or now
                return "sold"
            end
            up = true
        end
    end
    if up then rec.upAt = now return "up" end
    return nil
end
-- (26.52.35) Pure: which auction of the list is which post, each auction one post's only. One auction used to mark
-- every post at its price within 1c: a rung at 93c that never went up read "still up" from an earlier 94c one, and two
-- ladders' rungs at 1.31s shared one. posts: { { rec, id, each, qty, t, aid, sold (already seen sold) } }.
--   First by the auction's own number (AUCTION_HOUSE_AUCTION_CREATED's, kept with each post since 26.52.35), then the
--   very price and count, then a part of a stack, then a price within 1c. A sold one is the oldest post's that fits;
--   one still up the newest's. An auction of more than the post had is never its.
-- -> { [rec] = "sold" | "up" }
local function priceGap(e, each)
    if not (e.price and each) then return nil end
    if e.price == each or e.price == each * e.q then return 0 end
    if math.abs(e.price - each) <= OW.MATCH or math.abs(e.price - each * e.q) <= OW.MATCH * e.q then return 1 end
    return nil
end
function OW.Assign(posts, list, now)
    local out, left, taken = {}, {}, {}
    for _, p in ipairs(posts) do left[p] = p.qty or 1 end
    local function fits(p, e, way)
        if p.id ~= e.id or (p.t or 0) > now or e.q > left[p] then return false end
        if way.aid then return p.aid ~= nil and p.aid == e.aid end
        local part = e.q < (p.qty or 1)
        if part ~= way.part or priceGap(e, p.each) ~= way.gap then return false end
        if part then return true end
        -- (A whole stack with another number is another auction; one seen sold isn't up again.)
        return not (p.aid and e.aid and p.aid ~= e.aid) and not (p.sold and e.status ~= "sold")
    end
    local function better(p, best, sold)
        if not best then return true end
        if sold and (p.sold and true or false) ~= (best.sold and true or false) then return p.sold and true or false end
        if sold then return (p.t or 0) < (best.t or 0) end
        return (p.t or 0) > (best.t or 0)
    end
    for _, way in ipairs({ { aid = true }, { gap = 0, part = false }, { gap = 0, part = true }, { gap = 1, part = false }, { gap = 1, part = true } }) do
        for _, status in ipairs({ "sold", "up" }) do
            for i, e in ipairs(list or {}) do
                if not taken[i] and e.status == status then
                    local best
                    for _, p in ipairs(posts) do
                        if fits(p, e, way) and better(p, best, status == "sold") then best = p end
                    end
                    if best then
                        taken[i] = true
                        left[best] = left[best] - e.q
                        if out[best.rec] ~= "sold" then out[best.rec] = status end
                    end
                end
            end
        end
    end
    return out
end
-- Marks every open post and rung from one read. posts: the post log's list; ladders: { [id] = ladder }. A rung is one
-- of the posts (same item, moment and price) and takes its mark; one with no post in the log stands for itself.
-- -> how many were marked
OW.CLOSED = 7200   -- seconds: a post whose letter was read this lately may still have its auction on the list
-- (26.53.73) house: whose list it is (nil: your own side's): only posts at that one. The neutral house and yours each list
-- their own, and the same thing at the same price can be up at both.
function OW.MarkAll(posts, ladders, list, now, house)
    local HF = ns.houseFees
    local all, byKey, marked = {}, {}, 0
    for _, p in ipairs(posts or {}) do
        if p.id and p.t and HF.Side(p.house) == HF.Side(house) and (not p.out or ((p.out == "sold" or p.out == "part") and now - (p.outT or 0) <= OW.CLOSED)) then
            all[#all + 1] = { rec = p, id = p.id, each = p.each, qty = p.qty, t = p.t, aid = p.aid, sold = p.soldSeen or p.out == "sold" }
        end
        if p.id and p.t and p.each then byKey[p.id .. ":" .. p.t .. ":" .. p.each] = p end
    end
    local twins = {}
    for id, l in pairs(ladders or {}) do
        for _, r in ipairs(l.rungs or {}) do
            if r.t and not r.out then
                local k = id .. ":" .. r.t .. ":"
                local p = byKey[k .. r.p] or byKey[k .. (r.p + OW.MATCH)] or byKey[k .. (r.p - OW.MATCH)]   -- (within 1c: before 26.52.35)
                if p then twins[r] = p
                else all[#all + 1] = { rec = r, id = id, each = r.p, qty = r.q or l.size or 1, t = r.t, aid = r.aid, sold = r.soldSeen } end
            end
        end
    end
    local got = OW.Assign(all, list, now)
    local function mark(rec, state)
        if not state then return end
        if state == "sold" then rec.soldSeen = rec.soldSeen or now else rec.upAt = now end
        marked = marked + 1
        if ns.priceLearn then ns.priceLearn.Dirty() end   -- (26.52.69: what a post brought, for PriceLearn.lua)
    end
    for _, a in ipairs(all) do if not a.rec.out then mark(a.rec, got[a.rec]) end end
    for r, p in pairs(twins) do mark(r, got[p]) end
    return marked
end
-- (26.52.69) Pure: how long an auction really has: the time left of one still up plus the time since its post, by its
-- number, kept with the post (p.life, seconds). What the game's "24 h" comes to on Forever isn't known (PostLog.lua).
-- lives: { [1, 2 or 3: which length] = seconds }, filled too (nil: not wanted). -> how many were read
function OW.Lives(posts, list, now, lives)
    local byAid, n = {}, 0
    for _, e in ipairs(list or {}) do if e.aid and e.status == "up" and e.left then byAid[e.aid] = e.left end end
    for _, p in ipairs(posts or {}) do
        if p.aid and byAid[p.aid] and not p.life then             p.life = byAid[p.aid] + now - (p.t or now)
            n = n + 1
            if lives and p.dur then lives[p.dur] = p.life end
        end
    end
    return n
end
-------------------------------------------------------------------------------
-- The house you're not at (26.53.73)
-------------------------------------------------------------------------------
-- "I posted a bunch of things on the Booty Bay auction house, and I didn't realize how different it is and that I can't see it or
-- access it on the auction house when I get to Thunderbluff." Each house lists its own auctions only, and Flow kept just the
-- last list read. Now each has its own (s.houses), and one with posts since (or never read) is made of the post log.
-- Pure: your auctions at a house from the post log: what no letter has settled. mailAt: when you last opened a mailbox (what
-- ended well before that has had its letter read, whatever became of it). -> entries as OW.Read's, with each (one's price)
function OW.FromPosts(posts, house, now, mailAt)
    local HF, out = ns.houseFees, {}
    for _, p in ipairs(posts or {}) do
        local n = (p.qty or 1) - (p.sold or 0) - (p.back or 0)
        if p.id and p.t and p.each and not p.out and n > 0 and HF.Side(p.house) == HF.Side(house) then
            local ends = p.t + (p.life or (p.hrs or 24) * 3600)
            if not (mailAt and mailAt > ends + 3600) then
                out[#out + 1] = { id = p.id, q = n, price = p.soldSeen and p.each * n or p.each, each = p.each, status = p.soldSeen and "sold" or "up", left = ends - now, aid = p.aid }
            end
        end
    end
    return out
end
-- Your auctions at each house: { { house, at, list, cut, place } }, your own side's first.
function OW.Houses(now)
    local s, HF, out = store(), ns.houseFees, {}
    local log = ns.db.postLog and ns.db.postLog.list
    local mail = ns.db.ledger and ns.db.ledger.mailbox
    for _, house in ipairs({ HF.Own(), "Neutral" }) do
        local side = HF.Side(house)
        local kept = s.houses and s.houses[side] or (side == "own" and s.at and { at = s.at, list = s.list }) or nil
        local last = 0
        for _, p in ipairs(log or {}) do if HF.Side(p.house) == side then last = math.max(last, p.t or 0) end end
        local h = { house = house, cut = HF.Cut(house), place = kept and kept.place or nil }
        if kept and kept.at >= last then h.at, h.list = kept.at, kept.list
        else h.at, h.list = now, OW.FromPosts(log, house, now, mail and mail.at) end
        out[#out + 1] = h
    end
    return out
end
-- Pure: one house's in a line, or nil with nothing up. h: OW.Houses'; up, sold: GP.Auctions'; ends: when the last of them does.
function OW.HouseText(h, up, sold, ends, coin)
    if up.n + up.ended + sold.n == 0 then return nil end
    local neutral, parts = h.house == "Neutral", {}
    if up.n > 0 then parts[1] = string.format("%d up, %s if all sell%s", up.n, coin(math.floor(up.total + 0.5)), ends and ", the last ends about " .. ends or "") end
    if sold.n > 0 then parts[#parts + 1] = string.format("%d sold", sold.n) end
    if up.ended > 0 then parts[#parts + 1] = string.format("%d ended", up.ended) end
    return string.format("|cffc69bff%s%s:|r %s. A house of its own, not listed here; its gold and what comes back reach any mailbox.",
        neutral and "At the neutral house" or "At your own side's house", h.place and h.place ~= "" and " (" .. h.place .. ")" or "", table.concat(parts, ", "))
end
-- The house you're not at (away from both: the neutral one), as a line for the Summary, or nil.
function OW.OtherLine(now, coin)
    now = now or time()
    local want = ns.houseFees.AtNeutral() and "own" or "Neutral"
    for _, h in ipairs(OW.Houses(now)) do
        if ns.houseFees.Side(h.house) == want then
            local mail = ns.db.ledger and ns.db.ledger.mailbox
            local up, sold = ns.goldPlan.Auctions(h.list, h.at, ns.db.postLog and ns.db.postLog.list, now, h.cut, mail and mail.at)
            local ends = 0
            for _, e in ipairs(h.list or {}) do if e.status == "up" and e.left then ends = math.max(ends, h.at + e.left) end end
            return OW.HouseText(h, up, sold, ends > now and date(ends - now > 86400 and "%a %H:%M" or "%H:%M", ends) or nil, coin or ns.Money)
        end
    end
end
-- Pure: "seen sold on the house 3.2 h after posting" / "still up 9.0 h after posting".
function OW.Words(rec)
    if not (rec and rec.t) then return nil end
    if rec.soldSeen then
        return string.format("seen sold on the house %.1f h after posting%s", (rec.soldSeen - rec.t) / 3600,
            rec.upAt and string.format(" (still up %.1f h after)", (rec.upAt - rec.t) / 3600) or "")
    end
    if rec.upAt then return string.format("still up %.1f h after posting", (rec.upAt - rec.t) / 3600) end
    return nil
end
-- Pure: counts for a line. -> up, sold (auctions)
function OW.Counts(list)
    local up, sold = 0, 0
    for _, e in ipairs(list or {}) do if e.status == "sold" then sold = sold + 1 else up = up + 1 end end
    return up, sold
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
local CA = C_AuctionHouse
function OW.CanRead() return CA ~= nil and CA.GetNumOwnedAuctions ~= nil and CA.GetOwnedAuctionInfo ~= nil end
local function fields(info)
    local parts = {}
    for k, v in pairs(type(info) == "table" and info or {}) do
        if type(v) ~= "table" then parts[#parts + 1] = k .. "=" .. tostring(A.Safe(v)) end
    end
    table.sort(parts)
    return table.concat(parts, " ")
end
-- "Booty Bay", the part of the zone you stand in, or nil.
function OW.Place()
    local ok, name = pcall(function() return A.Safe(GetSubZoneText()) end)
    return ok and type(name) == "string" and name ~= "" and name or nil
end
-- Reads the list the game holds now and marks the posts and rungs. -> entries read
function OW.ReadNow()
    if not OW.CanRead() then return 0 end
    local okN, n = pcall(CA.GetNumOwnedAuctions)
    n = okN and tonumber(n) or 0
    local list, first = {}, nil
    for i = 1, n do
        local ok, info = pcall(CA.GetOwnedAuctionInfo, i)
        if ok and info then
            first = first or info
            local e = OW.Read(info)
            if e then list[#list + 1] = e end
        end
    end
    local now = time()
    local s = store()
    s.at, s.list = now, list
    -- (26.53.73: and by house, with where it stands.)
    local house = ns.houseFees.House()
    s.houses = s.houses or {}
    s.houses[ns.houseFees.Side(house)] = { at = now, list = list, place = OW.Place() }
    if ns.db.ah then ns.db.ah.lives = ns.db.ah.lives or {} end
    OW.Lives(ns.db.postLog and ns.db.postLog.list, list, now, ns.db.ah and ns.db.ah.lives)
    local marked = OW.MarkAll(ns.db.postLog and ns.db.postLog.list, ns.db.ladders, list, now, house)
    local up, sold = OW.Counts(list)
    local line = string.format("owned: %d auction(s) read (%d up, %d sold), %d post(s) or rung(s) marked", n, up, sold, marked)
    if first and OW.LOGGED < OW.LOG_MAX then
        OW.LOGGED = OW.LOGGED + 1
        line = line .. "; the first as the game gave it: " .. fields(first)
    end
    note(line)
    return #list
end
-- Asks the game for the list (it answers with OWNED_AUCTIONS_UPDATED).
function OW.Ask()
    if not (CA and CA.QueryOwnedAuctions) then
        if not OW.toldNoQuery then OW.toldNoQuery = true; note("owned: this client has no QueryOwnedAuctions; reading what it holds") end
        return OW.ReadNow()
    end
    local ok, err = pcall(CA.QueryOwnedAuctions, {})
    note(ok and "owned: asked the game for your own auctions" or ("owned: the query failed: " .. tostring(err)))
    return ok
end
-- (0.35.1053) Asked once the searches of what you post are done (Auction.lua AH.WhenIdle): it asks for the
-- game's search slot too, and a Post's look-up must not wait behind it ("every time I click post, it says
-- Flow's price for it is from 6 days ago. Looking it up now").
function OW.AskWhenFree()
    local AH = ns.auction
    if AH and AH.WhenIdle then return AH.WhenIdle("your own auctions' read", OW.Ask) end
    return OW.Ask()
end
ns:On("AUCTION_HOUSE_SHOW", function() if C_Timer then C_Timer.After(3, OW.AskWhenFree) end end)
ns:On("AUCTION_HOUSE_AUCTION_CREATED", function() if C_Timer then C_Timer.After(1, OW.AskWhenFree) end end)
-- (26.53.111: as at the house that answers, AH.AsRead: a list that came as the window shut at a neutral house was kept as your own side's.)
ns:On("OWNED_AUCTIONS_UPDATED", function() pcall(ns.auction.AsRead, OW.ReadNow) end)

-- Lines for Flow Price Experiments.
function OW.Lines()
    local s = store()
    local okO, other = pcall(OW.OtherLine)
    if not s.at then return { "  not read yet (it's read at each visit to the auction house)" } end
    local up, sold = OW.Counts(s.list)
    local out = { string.format("  read %s: %d up, %d sold waiting for the mail", date("%d %b %H:%M", s.at), up, sold) }
    for i, e in ipairs(s.list or {}) do
        if i > 15 then break end
        local name = (A.ItemInfo and A.ItemInfo(e.id)) or ns.itemName.Diag(e.id)
        out[#out + 1] = string.format("    %s x%d at %s, %s%s", tostring(name), e.q, ns.Money(e.price or 0), e.status,
            e.left and e.status == "up" and string.format(", %.1f h left", e.left / 3600) or "")
    end
    if other then out[#out + 1] = "  " .. (okO and "" or "the other house failed: ") .. tostring(other) end
    return out
end
