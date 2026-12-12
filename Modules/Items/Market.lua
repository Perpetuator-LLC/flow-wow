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
    for i = #ids, 1, -1 do AH.LookNow(ids[i]) end
    M.last = now
    if #ids > 0 then ns:Log("ah", string.format("looking again at %d item(s) you sell (to see what went)", #ids)) end
    return ids
end

local ticker
function M.Tick()
    local AH, B = ns.auction, ns.auctionBook
    if not AH then return end
    local now = time()
    if M.Due(now, M.last, B and B.playerAt, M.On(), AH.CanLook and AH.CanLook(), AH.Busy and AH.Busy()) then M.Round(now) end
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

-- Pure: one item in a line. mk: B.Market's entry (nil: none); st: PL.ItemStats; d: B.Demand(mk.d).
function M.Line(name, mk, d, st, now)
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
    return string.format("%s: %s", tostring(name), table.concat(parts, "; "))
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
        local name = (mk and mk.nm) or (st and st.name) or (ns.api.ItemInfo and ns.api.ItemInfo(id)) or ("item " .. id)
        rows[#rows + 1] = { rate = d and d.perHour or -1, line = M.Line(name, mk, d, st, now) }
    end
    table.sort(rows, function(a, b) return a.rate > b.rate end)
    local out = { string.format("Flow: the market at %s, %d item(s) (most gone an hour first; gone = bought or taken down)", key, #rows) }
    for i = 1, math.min(#rows, n or M.SHOW) do out[#out + 1] = "  " .. rows[i].line end
    if #rows == 0 then out[#out + 1] = "  nothing yet: it's kept from your next visits to the auction house" end
    return out
end
ns.commands.market = function(arg)
    for _, l in ipairs(M.Lines(tonumber(arg))) do print(l) end
end
