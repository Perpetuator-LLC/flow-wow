-- Auction house prices and a watch list.
--   * Open an auction house and Flow looks up the cheapest buyout (per item)
--     of what matters to you: things in your bags it says to sell there, and
--     your watch list, one search every moment or so. Anything you browse
--     yourself is recorded too.
--   * Prices are kept per realm and faction (the last few looks, with when),
--     shown on item tooltips ("Auction house: 1g 20s each, 3 h ago"), and
--     used by the Flow Seller to choose auction house or vendor.
--   * Watch list: /flow ah watch <item> [price in gold]. When you open an
--     auction house and it's listed at or under your price, Flow says so
--     (with a sound). /flow ah unwatch <item>, /flow ah (list), /flow ah scan.
-- Works with the classic auction house (QueryAuctionItems); on a client with
-- the newer one Flow says so once (logged for the diagnostics).

local _, ns = ...
local AH = {}
ns.auction = AH

local queue, pending = {}, nil
local open = false

-------------------------------------------------------------------------------
-- Where prices are kept (0.35.772)
--
-- "Reloading feels like it's taking a very long time ... Is there ways to just read what we need when we
-- need it?" Flow's saved data was 17.5 MB, 14.6 MB of it this price history, read and written at every
-- reload whether or not you went near an auction house. Each item's looks were also kept twice (`looks`,
-- from before 0.35.301, and `h`), and 3.3 MB sat under the realm's name from before the game started
-- giving Flow an empty one ("-Horde" since 19 November).
--
-- So now:
--   * the latest price and when, per item: in Flow's own saved data, two plain lists
--     (ns.db.ah.now[realm] = { p = { [id] = copper }, t = { [id] = time } }): bag icons, the Flow Seller,
--     keep or sell, the tooltip's price line. Small, always there.
--   * the history (h, f, how many were listed): in FlowPricesDB, the saved data of a second add-on,
--     FlowPrices (its own folder, "## LoadOnDemand: 1"). The game reads and writes it only in a session
--     where Flow loaded it: at the auction house, Flow Prices, Flow Trader, Flow Banker's prices, a
--     tooltip with Ctrl held. Never while you log out or reload.
--   * once, the first time: the history in FlowDB moves there (the old copies merged in, `looks` gone).
-- Without the FlowPrices add-on (not installed, or turned off) the history stays in FlowDB, as before.
-------------------------------------------------------------------------------
AH.HISTORY_ADDON = "FlowPrices"
-------------------------------------------------------------------------------
-- (0.35.919) Which auction house. The towns of the Steamwheedle Cartel (Booty Bay, Gadgetzan, Everlook)
-- have one house for both factions, with its own listings and prices. Flow kept prices by realm and
-- faction only, so three whole reads of a neutral house (29 Nov twice, 5 Dec: ~5,000 items against
-- ~7,100, only 6-7% of prices within 2% of the Horde reads either side) went into the Horde history:
-- Flow Prices drew a cheapest Medium Hide of 3.25s that our own market never had. Now a neutral house's
-- prices go under "<realm>-Neutral", while you stand at it; everything else stays your faction's.
-- It goes by the auctioneer's faction (the game's word), else by the zone (classic map IDs of
-- Stranglethorn Vale, Tanaris, Winterspring and anything inside them). Both are logged at each visit.
-------------------------------------------------------------------------------
AH.NEUTRAL_MAPS = { [1434] = true, [1446] = true, [1452] = true }
AH.house = nil   -- "Neutral" while a neutral house is open; nil: your faction's
AH.leftHouse = nil   -- (26.53.111) "Neutral" from a neutral house's close to the next opening (AH.AsRead); nil: your faction's
-- Pure: the house's name: your faction, or "Neutral". npcFaction: UnitFactionGroup("npc") (nil: not
-- said); maps: the map you stand on and its parents, innermost first; faction: yours. there (26.53.136): the auctioneer
-- can be asked, and isn't at a house known for yours: with no side of theirs it's a neutral one, wherever it stands.
function AH.HouseOf(npcFaction, maps, faction, there)
    if npcFaction ~= nil and npcFaction == faction then return faction end
    for _, m in ipairs(maps or {}) do
        if AH.NEUTRAL_MAPS[m] then return "Neutral" end
    end
    return there and "Neutral" or faction
end
-- Is a spot on the map ({ map }) in a town with a neutral house, or ({ map, x, y }) at a camp that has one (NeutralHouse.lua)?
function AH.NeutralSpot(p)
    if p == nil then return false end
    local told = ns.houseCheck.NeutralBy(p.npc)   -- (26.53.173: an auctioneer whose house was proved)
    if told ~= nil then return told end
    return (AH.NEUTRAL_MAPS[p.map] == true or AH.NEUTRAL_MAPS[ns.nav.ZoneOf(p.map) or 0] == true
        or ns.neutralHouse.Near(p, ns.neutralHouse.SPOT_YARDS))
end
-- (26.53.111) Are you in one of those towns? The item tooltip has the neutral house's price on a line of its own there. By the
-- town, not its zone: Grom'gol is in Booty Bay's zone, and the whole of Tanaris in Gadgetzan's. The middle of each town
-- on its zone's map; within AH.TOWN_YARDS of it you're there. Where the game doesn't say where you stand exactly, the zone
-- decides. Always while a neutral house is open.
AH.NEUTRAL_TOWNS = { [1434] = { 0.270, 0.755 }, [1446] = { 0.515, 0.285 }, [1452] = { 0.612, 0.385 } }
AH.TOWN_YARDS = 300
function AH.InNeutralTown(p)
    if AH.house then return true end
    p = p or ns.nav:PlayerPos()
    if ns.neutralHouse.Near(p, AH.TOWN_YARDS) then return true end
    if not AH.NeutralSpot(p) then return false end
    local map = AH.NEUTRAL_MAPS[p.map] and p.map or ns.nav.ZoneOf(p.map)
    local town = AH.NEUTRAL_TOWNS[map]
    if not town then return true end
    local cont, wx, wy = ns.nav:ToWorld(map, town[1], town[2])
    if not (wx and p.wx and cont == p.cont) then return true end
    return (wx - p.wx) ^ 2 + (wy - p.wy) ^ 2 <= AH.TOWN_YARDS ^ 2
end
-- The map you stand on and its parents, innermost first.
function AH.MapChain()
    local out = {}
    local CM = C_Map
    if not (CM and CM.GetBestMapForUnit) then return out end
    local ok, m = pcall(CM.GetBestMapForUnit, "player")
    m = ok and tonumber(m) or nil
    while m and #out < 8 do
        out[#out + 1] = m
        local okI, info = pcall(CM.GetMapInfo, m)
        m = okI and type(info) == "table" and tonumber(info.parentMapID) or nil
        if m == 0 then m = nil end
    end
    return out
end
-- The realm and faction prices are kept under ("-Horde" when the game names no realm); a neutral
-- house's while you stand at one ("-Neutral"). faction: your own, always.
local function realmKey()
    local r = GetRealmName and GetRealmName() or ""
    if r == "" and GetNormalizedRealmName then r = GetNormalizedRealmName() or "" end
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    return r .. "-" .. (AH.house or faction), faction, r .. "-" .. faction
end
AH.RealmKey = realmKey
-- The house open now, or the one you'd sell at: "Horde", "Alliance" or "Neutral".
function AH.House()
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    return AH.house or faction
end

-- (26.53.111) fn as if you stood at that house: "Neutral", or anything else for your own side's. Its prices, its fees and
-- where what fn keeps is filed. For what comes after the window closed, or is asked about the house you aren't at.
function AH.At(house, fn, ...)
    local was = AH.house
    AH.house = house == "Neutral" and "Neutral" or nil
    local ok, a, b, c = pcall(fn, ...)
    AH.house = was
    if not ok then error(a, 0) end
    return a, b, c
end
-- (26.53.111) fn at the house whose answers the game is giving: the one that's open, else the one you just left. A search's
-- answer or your own auctions' list that came as the window shut at Booty Bay was filed under your own side's house:
-- by then Flow was back at that one.
function AH.AsRead(fn, ...)
    if AH.IsOpen() or not AH.leftHouse then return fn(...) end
    return AH.At(AH.leftHouse, fn, ...)
end
ns:Register("testAside", "the auction house you left", { of = function() return AH end, none = { "leftHouse" } })
-- Pure: the house in a realm key ("Realm-Neutral" -> "Neutral").
function AH.HouseIn(key) return type(key) == "string" and key:match("%-([^%-]*)$") or nil end

-- The latest prices (always loaded).
local function latest()
    local key = realmKey()
    ns.db.ah.now = ns.db.ah.now or {}
    local l = ns.db.ah.now[key]
    if not l then l = { p = {}, t = {} }; ns.db.ah.now[key] = l end
    l.n = l.n or {}   -- (26.53.36: when a look last found nobody listing it: AH.NoneSeen)
    return l
end
local knownCount = {}   -- (26.53.111: by house, as `views` below: Flow may ask about one while you stand at the other)
local function noteLatest(id, price, at)
    local l = latest()
    if l.p[id] == nil then knownCount[realmKey()] = nil end
    l.p[id], l.t[id], l.n[id] = price, at, nil
end

-- Pure: a history of { at, price, ... } thinned to `max` points the way AH.AddPoint keeps it.
function AH.Trim(h, max)
    if type(h) ~= "table" then return h end
    max = max or AH.HIST_MAX
    if #h / 2 <= max then return h end
    local out = {}
    for i = 1, #h - 1, 2 do AH.AddPoint(out, h[i + 1], h[i], max, 0) end
    return out
end
-- Pure: two histories as one: every point by time (one visit's looks still one), thinned.
function AH.MergePoints(a, b, max)
    if type(a) ~= "table" or #a < 2 then return b and AH.Trim(b, max) or a end
    if type(b) ~= "table" or #b < 2 then return AH.Trim(a, max) end
    local pts = {}
    for _, h in ipairs({ a, b }) do
        for i = 1, #h - 1, 2 do if tonumber(h[i]) and tonumber(h[i + 1]) then pts[#pts + 1] = { h[i], h[i + 1] } end end
    end
    table.sort(pts, function(x, y) return x[1] < y[1] end)
    local out = {}
    for _, p in ipairs(pts) do AH.AddPoint(out, p[2], p[1], max) end
    return out
end
-- Pure: one item's entry kept in the history, from an old one: `looks` gone (its looks start `h` when
-- there's no `h` yet), the histories thinned to AH.HIST_MAX. -> the same table
function AH.Slim(e)
    if type(e) ~= "table" then return e end
    if not e.h and type(e.looks) == "table" then
        e.h = {}
        for i = #e.looks, 1, -1 do
            local l = e.looks[i]
            if type(l) == "table" and tonumber(l.at) and tonumber(l.price) then AH.AddPoint(e.h, l.price, l.at) end
        end
    end
    e.looks = nil
    if e.h then e.h = AH.Trim(e.h) end
    if e.f then e.f = AH.Trim(e.f) end
    return e
end
-- Pure: two entries for one item as one (the newer price stands; histories merged). -> the kept entry
function AH.MergeEntry(into, e)
    if type(e) ~= "table" then return into end
    AH.Slim(e)
    if type(into) ~= "table" then return e end
    AH.Slim(into)
    local newer = (tonumber(e.at) or 0) > (tonumber(into.at) or 0)
    into.h = AH.MergePoints(into.h, e.h)
    into.f = AH.MergePoints(into.f, e.f)
    if newer then into.price, into.at = e.price, e.at end
    if (tonumber(e.qtyAt) or 0) > (tonumber(into.qtyAt) or 0) then
        into.qty, into.auctions, into.qtyAt, into.qtyPrev, into.auctionsPrev, into.qtyPrevAt =
            e.qty, e.auctions, e.qtyAt, e.qtyPrev, e.auctionsPrev, e.qtyPrevAt
    end
    return into
end
-- Pure: every realm's prices folded into `dest` ({ [realm] = { [id] = entry } }): those of your faction
-- under `key` (the realm the game names now), others' as they were. from: the same shape; it's emptied.
-- -> how many items were moved
function AH.Fold(dest, from, key, faction)
    local n = 0
    for realm, items in pairs(from or {}) do
        if type(items) == "table" then
            local to = (realm:sub(-#faction - 1) == "-" .. faction) and key or realm
            dest[to] = dest[to] or {}
            local d = dest[to]
            for id, e in pairs(items) do d[id] = AH.MergeEntry(d[id], e); n = n + 1 end
        end
        from[realm] = nil
    end
    return n
end

-------------------------------------------------------------------------------
-- (0.35.930) The history saved packed. Opening the auction house took 190 ms in one frame (x8 on
-- 0.35.924): the game reading FlowPrices' 9.4 MB, about a million numbers, two lists of up to 64 an
-- item (`h`, `f`) for 7,700 items. Each list is now saved as one string ("at,price,at,price"), under
-- `hs` and `fs`: about 15,000 strings for the game to read instead. A list is unpacked when an item's
-- `h` or `f` is first asked for (a metatable on its entry, so every reader goes on reading e.h), and
-- what was unpacked or added is packed again as you log out or reload (AH.PackAll).
-------------------------------------------------------------------------------
-- Pure: a list of numbers as one string, and back.
function AH.Pack(h)
    if type(h) ~= "table" then return nil end
    return table.concat(h, ",")
end
function AH.Unpack(s)
    local t = {}
    if type(s) ~= "string" then return t end
    for n in s:gmatch("[^,]+") do
        local v = tonumber(n)
        if v then t[#t + 1] = v end
    end
    return t
end
local PACKED = { h = "hs", f = "fs" }
AH.SERIES = {
    __index = function(e, k)
        local key = PACKED[k]
        local s = key and rawget(e, key)
        if not s then return nil end
        local t = AH.Unpack(s)
        rawset(e, k, t)
        rawset(e, key, nil)
        return t
    end,
}
-- One entry as it's saved: its lists packed. -> the same table
function AH.PackEntry(e)
    if type(e) ~= "table" then return e end
    for k, key in pairs(PACKED) do
        local t = rawget(e, k)
        if type(t) == "table" then rawset(e, key, AH.Pack(t)); rawset(e, k, nil) end
    end
    if rawget(e, "hs") or rawget(e, "fs") then setmetatable(e, AH.SERIES) end
    return e
end
-- An entry read from the saved file: its packed lists unpack when asked for. -> the same table
function AH.Unpacked(e)
    if type(e) == "table" and (rawget(e, "hs") or rawget(e, "fs")) and getmetatable(e) == nil then setmetatable(e, AH.SERIES) end
    return e
end
-- Every entry of a store ({ [house] = { [id] = entry } }), one way or the other. -> how many entries
local function eachEntry(root, fn)
    local n = 0
    for _, items in pairs(root or {}) do
        if type(items) == "table" then
            for _, e in pairs(items) do
                if type(e) == "table" then fn(e); n = n + 1 end
            end
        end
    end
    return n
end
function AH.PackAll(root) return eachEntry(root, AH.PackEntry) end
function AH.UnpackedAll(root) return eachEntry(root, AH.Unpacked) end

-- The history, when it's loaded (nil: not this session).
AH.hist, AH.where = nil, nil
-- (0.35.919) The whole saved store ({ [house key] = items }), and which house's AH.hist is.
AH.root, AH.histKey = nil, nil
-- The latest prices of the house now (a neutral one has its own: ns.db.ah.now["<realm>-Neutral"]), from
-- its history, for whatever a session without the history missed.
-- (26.53.111) Once for each list: whatever is recorded later goes into both.
local caught = setmetatable({}, { __mode = "k" })
local function catchUp(items)
    if not items or caught[items] then return end
    caught[items] = true
    local l = latest()
    for id, e in pairs(items or {}) do
        if type(e) == "table" and e.price and (l.t[id] == nil or (tonumber(e.at) or 0) > l.t[id]) then l.p[id], l.t[id] = e.price, e.at end
    end
    knownCount[realmKey()] = nil
end
-- Loads the history (the FlowPrices add-on), once a session, never while you log out. -> the store, or nil
-- (0.35.919) Once loaded, the house you stand at picks which part of it: your faction's, or a neutral one's.
AH.HISTORY_ROW = "prices: the game reading the price history (once a session)"
AH.HISTORY_WHY = "one call into the game, which reads the FlowPrices add-on's saved file whole; only a smaller history makes it shorter"
function AH.LoadHistory(why)
    local key, faction, home = realmKey()
    if AH.hist and AH.histKey == key then return AH.hist end
    if AH.root then
        AH.root[key] = AH.root[key] or {}
        AH.hist, AH.histKey = AH.root[key], key
        catchUp(AH.hist)
        return AH.hist
    end
    if ns.loggingOut then return nil end
    local clock = debugprofilestop or function() return 0 end
    local t0 = clock()
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    local okL, loaded, reason = false, nil, nil
    -- (0.35.949) The game's own read of the file, on a row of its own: "event AUCTION_HOUSE_SHOW" was a hitch
    -- of 100 ms and more once a session, and its row couldn't say whether that was this one call into the
    -- game (which Flow can't spread over frames) or Flow's work on what came back (which it could).
    if load then
        if not AH.loadTimed then
            AH.loadTimed = (ns.perf and ns.perf.Wrap) and ns.perf.Wrap(AH.HISTORY_ROW, load) or load
            if ns.perf and ns.perf.Once then ns.perf.Once(AH.HISTORY_ROW, AH.HISTORY_WHY) end
        end
        okL, loaded, reason = pcall(AH.loadTimed, AH.HISTORY_ADDON)
    end
    local root
    if okL and loaded then
        FlowPricesDB = FlowPricesDB or {}
        FlowPricesDB.prices = FlowPricesDB.prices or {}
        root = FlowPricesDB.prices
        AH.where = "the FlowPrices add-on"
    else
        ns.db.ah.prices = ns.db.ah.prices or {}
        root = ns.db.ah.prices
        AH.where = "Flow's own saved data (the FlowPrices add-on " .. tostring(okL and (reason or "didn't load") or "couldn't be asked") .. ")"
    end
    -- (0.35.930) Packed lists unpack as they're asked for.
    AH.UnpackedAll(root)
    if root ~= ns.db.ah.prices then AH.UnpackedAll(ns.db.ah.prices) end
    -- What FlowDB still holds moves in (once), and older copies of your faction's join this realm's.
    -- (0.35.919: always into your faction's own, `home`, even when this load happens at a neutral house.)
    local moved = 0
    if root ~= ns.db.ah.prices and type(ns.db.ah.prices) == "table" then
        moved = AH.Fold(root, ns.db.ah.prices, home, faction)
        ns.db.ah.prices = nil
    end
    local others = {}
    for realm, items in pairs(root) do
        if realm ~= home and realm:sub(-#faction - 1) == "-" .. faction then others[realm] = items end
    end
    if next(others) then
        for realm in pairs(others) do root[realm] = nil end
        moved = moved + AH.Fold(root, others, home, faction)
    end
    root[key] = root[key] or {}
    AH.root, AH.hist, AH.histKey = root, root[key], key
    -- The latest prices from it (the first time, and whatever a session without them missed).
    catchUp(AH.hist)
    AH.loadMs = clock() - t0
    ns:Log("ah", string.format("price history loaded (%s) from %s in %.0f ms%s", tostring(why or "?"), AH.where, AH.loadMs,
        moved > 0 and string.format("; %d item(s) moved in", moved) or ""))
    return AH.hist
end
-- The history to read: loaded (asked for now, unless `noLoad`), else what's known without it: a view of
-- the latest prices ({ [id] = { price, at } }), one a house, kept for the session, never saved.
local views = {}
local function history(why, noLoad)
    local key = realmKey()
    if AH.hist and AH.histKey == key then return AH.hist end
    -- (0.35.919: loaded already, another house: picking its part costs nothing, so even with noLoad.)
    if not noLoad or AH.root then
        local ok, h = pcall(AH.LoadHistory, why)
        if ok and h then return h end
    end
    local view = views[key]
    if not view then
        view = {}
        local l = latest()
        for id, p in pairs(l.p) do view[id] = { price = p, at = l.t[id] } end
        views[key] = view
    end
    return view
end
-- Where prices are written: the history (loaded for it), and the latest list.
local function record(prices, id, unit, now)
    local e = AH.Record(prices, id, unit, now)
    noteLatest(id, e.price, e.at)
    local view = views[realmKey()]
    if view and prices ~= view then view[id] = { price = e.price, at = e.at } end
    return e
end

-- Copper -> "1.2g": Flow's short money text (Money.lua), the same everywhere.
function AH.Money(c)
    return ns.Money(math.floor(tonumber(c) or 0))
end

-- "1.5" or "1g50s" or "75s" -> copper (nil if it isn't a price).
function AH.ParseMoney(text)
    text = (text or ""):lower():gsub("%s", "")
    if text == "" then return nil end
    local n = tonumber(text)
    if n then return math.floor(n * 10000 + 0.5) end
    local total, any = 0, false
    for num, unit in text:gmatch("([%d%.]+)([gsc])") do
        any = true
        total = total + tonumber(num) * (unit == "g" and 10000 or unit == "s" and 100 or 1)
    end
    return any and math.floor(total + 0.5) or nil
end

-- The price history behind Flow Prices (PriceChart.lua, 0.35.301): one point
-- a visit to the auction house, oldest first, kept flat to stay small in the
-- saved file: { at, price, at, price, ... }.
AH.HIST_MAX = 32      -- points kept an item (0.35.772: 48 before; the older half is thinned, so it still reaches back)
AH.SAME_LOOK = 600    -- seconds: looks this close together are one visit (its cheapest counts)
-- Pure: adds a look to a history. Within one visit the cheapest price stands;
-- past `max` points every other one of the older half goes, so a long history
-- thins out at its far end instead of losing it.
function AH.AddPoint(h, price, at, max, same)
    local n = #h
    if n >= 2 and at >= h[n - 1] and at - h[n - 1] < (same or AH.SAME_LOOK) then
        h[n] = math.min(h[n], price)
        return h
    end
    h[n + 1], h[n + 2] = at, price
    local count = #h / 2
    if count > (max or AH.HIST_MAX) then
        local kept, half = {}, math.floor(count / 2)
        for i = 1, count do
            if i > half or i % 2 == 1 then
                kept[#kept + 1], kept[#kept + 2] = h[i * 2 - 1], h[i * 2]
            end
        end
        for i = #h, 1, -1 do h[i] = nil end
        for i, v in ipairs(kept) do h[i] = v end
    end
    return h
end

-- Remember a look: cheapest per-unit buyout now, into h (the history above). (0.35.772: the last few looks
-- aren't kept a second time, `looks`; an old entry's start the history, AH.Slim.)
function AH.Record(prices, id, unit, now)
    local e = prices[id] or {}
    prices[id] = e
    if e.looks or not e.h then AH.Slim(e); e.h = e.h or {} end
    AH.AddPoint(e.h, math.floor(unit), now)
    e.price, e.at = math.floor(unit), now
    return e
end

-- (0.35.1036) Every item's latest price on this realm: { [itemID] = copper } (read only: don't change it).
-- For "Get my XP bonuses" (Nav/XpBonuses.lua): which Well Fed food the auction house had.
function AH.LatestPrices() return latest().p end

function AH:Price(id)
    if not id then return nil end
    local l = latest()
    return l.p[id], l.t[id]
end

-- (26.53.5) The latest price at your own side's house or at the neutral ones, wherever you stand (AH:Price: the house you're at).
function AH:PriceAt(id, neutral)
    local _, _, own = realmKey()
    if neutral then own = own:gsub("%-[^%-]*$", "-Neutral") end
    local l = ns.db.ah.now and ns.db.ah.now[own]
    if not (id and l) then return nil end
    return l.p[id], l.t[id]
end

-- (26.53.111) One item's entry at your own side's house or the neutral ones, wherever you stand: from the history when it's
-- loaded (or `load`: ask for it now), else the latest price alone ({ price, at }).
function AH.EntryAt(id, neutral, load)
    if not id then return nil end
    if load and not AH.root then pcall(AH.LoadHistory, "an item's price history") end
    local _, _, key = realmKey()
    if neutral then key = key:gsub("%-[^%-]*$", "-Neutral") end
    local items = AH.root and AH.root[key]
    if items and items[id] then return items[id] end
    local p, at = AH:PriceAt(id, neutral)
    return p and { price = p, at = at } or nil
end

-- (0.35.667) Pure: notes how many were listed at a whole read, keeping the read before.
--   e: an item's entry; qty: how many in all; auctions: in how many listings; now: time()
function AH.NoteSupply(e, qty, auctions, now)
    if type(e) ~= "table" then return e end
    if e.qty then e.qtyPrev, e.auctionsPrev, e.qtyPrevAt = e.qty, e.auctions, e.qtyAt end
    e.qty, e.auctions, e.qtyAt = qty, auctions, now
    return e
end
-- Pure: "41 listed in 12 auctions at the last full read (35 the read before)", or nil.
function AH.SupplyLine(e, now, ago)
    if type(e) ~= "table" or not e.qty then return nil end
    ago = ago or AH.Ago
    local prev = e.qtyPrev and string.format("; %d at the read before%s", e.qtyPrev, e.qtyPrevAt and (" (" .. ago((now or 0) - e.qtyPrevAt) .. ")") or "") or ""
    return string.format("%d listed in %d auction%s, %s%s", e.qty, e.auctions or 0, (e.auctions or 0) == 1 and "" or "s",
        ago((now or 0) - (e.qtyAt or now or 0)), prev)
end

-- Every price Flow has for this realm and faction: { [itemID] = { price, at, h, f, ... } }. Loads the
-- history (0.35.772); noLoad: only what's loaded already, else the latest prices ({ price, at } each).
function AH:Prices(noLoad) return history("a list of prices", noLoad) end
-- The diagnostics' line (0.35.772): was the history loaded this session, from where, how long it took.
function AH.HistoryLine()
    local l = ns.db and ns.db.ah and ns.db.ah.now and ns.db.ah.now[realmKey()]
    local n = 0
    for _ in pairs(l and l.p or {}) do n = n + 1 end
    local old = 0
    for _, items in pairs(ns.db and ns.db.ah and ns.db.ah.prices or {}) do if type(items) == "table" then for _ in pairs(items) do old = old + 1 end end end
    return string.format("Flow: prices: the latest for %d item(s) in Flow's saved data; the history %s%s", n,
        AH.hist and string.format("loaded this session from %s in %.0f ms", tostring(AH.where), AH.loadMs or 0) or "not loaded this session (the auction house, Flow Prices, Flow Trader or Ctrl on a tooltip loads it)",
        old > 0 and string.format("; %d item(s) still in Flow's saved data, to move", old) or "")
end
-- One item's entry: the history's when it's loaded (or `load`), else { price, at } from the latest list.
function AH.Entry(id, load)
    if not id then return nil end
    if AH.hist or load then
        local h = history("an item's price history", not load)
        if h[id] then return h[id] end
    end
    local p, at = AH:Price(id)
    return p and { price = p, at = at } or nil
end

-- How many items Flow has a price for, on this realm and faction.
function AH:Known()
    local key = realmKey()
    if knownCount[key] then return knownCount[key] end
    local n = 0
    for _ in pairs(latest().p) do n = n + 1 end
    knownCount[key] = n
    return n
end

-------------------------------------------------------------------------------
-- Watch list
-------------------------------------------------------------------------------

local function itemId(text)
    local id = tonumber((text or ""):match("item:(%d+)")) or tonumber(text)
    if id then return id end
    local _, link = (ns.api.ItemInfo or GetItemInfo)(text or "")
    return link and tonumber(link:match("item:(%d+)"))
end

AH.ItemId = itemId

local function alertIfCheap(id, unit)
    local w = ns.db.ah.watch[id]
    if not (w and w.max and unit <= w.max) then return end
    local max = w.max
    local function say(name)
        ns:Print(string.format("|cff40ff40watch: %s is on the auction house for %s each|r (your price: %s)", name, AH.Money(unit), AH.Money(max)))
    end
    if ns.itemName.IsPlain(w.name) then ns.itemName.When(id, say) else say(w.name) end
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959)
end

-------------------------------------------------------------------------------
-- Reading the auction house (classic API)
-------------------------------------------------------------------------------

local function classic() return QueryAuctionItems and GetAuctionItemInfo and GetNumAuctionItems end

-- Every result on the page: cheapest per unit by item, recorded.
local function readPage()
    local best = {}
    for i = 1, (GetNumAuctionItems("list") or 0) do
        local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = GetAuctionItemInfo("list", i)
        if id and buyout and buyout > 0 and count and count > 0 then
            local unit = buyout / count
            if not best[id] or unit < best[id] then best[id] = unit end
        end
    end
    local prices, now = history("the auction house"), time()
    for id, unit in pairs(best) do
        record(prices, id, unit, now)
        alertIfCheap(id, unit)
    end
    -- New prices can change "auction it" vs "sell it" (Flow Seller, bag icons).
    if next(best) and ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    return best
end

local function step()
    if not open or #queue == 0 then pending = nil return end
    if CanSendAuctionQuery and not CanSendAuctionQuery() then C_Timer.After(0.5, step) return end
    pending = table.remove(queue, 1)
    local ok = pcall(QueryAuctionItems, pending.name, nil, nil, 0, false, nil, false, true)
    if not ok then pending = nil; C_Timer.After(1, step) end
end

-- What to look up: bag items Flow says to auction, and the watch list.
function AH:Wanted()
    local out, seen = {}, {}
    local D = ns.disposition
    if D and D.EachBagItem then
        D:EachBagItem(function(bag, slot, link)
            local ok, v = pcall(D.Decide, D, bag, slot, link)
            local id = tonumber(link:match("item:(%d+)"))
            if ok and v and (v.action == "ah" or v.ahCandidate) and id and not seen[id] then
                seen[id] = true
                out[#out + 1] = { id = id, name = link:match("%[(.-)%]") }
            end
        end, true)   -- (26.53.24: the profession pouch's too)
    end
    for id, w in pairs(ns.db.ah.watch) do
        if not seen[id] and w.name then seen[id] = true; out[#out + 1] = { id = id, name = w.name } end
    end
    return out
end

-------------------------------------------------------------------------------
-- The newer auction house (C_AuctionHouse), 0.35.202. WoW: Forever has only
-- this one, so Flow knew no prices at all. Two ways, both started when you
-- open the auction house:
--   * everything at once (ReplicateItems), where the client has it: about
--     once in 15 minutes (WholeList.lua);
--   * one search an item, for what's in your bags and on your watch list:
--     slow (the game throttles searches), but it always works.
-- Which calls this client has goes into the log the first time, so the
-- diagnostics say what worked.
-------------------------------------------------------------------------------
local CA = C_AuctionHouse
AH.STEP, AH.TIMEOUT = 0.3, 4
-- (26.51.41: STEP 0.7 -> 0.3 s. The visit of 20 Dec 22:09: 30 searches answered in 0.1-0.8 s with 0.0 s waited for the
-- game's search slot, and 26 s in all, nearly all of it this pause. AH.Ready still gates every search on the slot.)

-- Pure: the price of one, from a search result row (a commodity's
-- { unitPrice }, or an item's { buyoutAmount, quantity }); nil: no buyout.
-- (26.52.31) Under a copper each isn't a price (the game takes whole copper): nil, and the answer's line says what
-- the game sent (AH.RowWords). On 24 Dec a Craftsman's Writ's search answered "0c" where the whole list's cheapest was
-- 10c, a Shredder Operating Manual page 47c (4.25s) and a Skinning Knife 13c (1.99s): which of the row's numbers
-- made those isn't known yet.
function AH.UnitFrom(row)
    if type(row) ~= "table" then return nil end
    local unit
    if type(row.unitPrice) == "number" and row.unitPrice > 0 then unit = row.unitPrice
    else
        local buyout, n = row.buyoutAmount, row.quantity or 1
        if type(buyout) == "number" and buyout > 0 and type(n) == "number" and n > 0 then unit = buyout / n end
    end
    if unit and unit < 1 then return nil end
    return unit
end
-- Pure: what the game's answer row said, for the visit's line: "unit 10, buyout -, bid -, quantity 1".
function AH.RowWords(row)
    if type(row) ~= "table" then return "no row" end
    local function n(x) return type(x) == "number" and tostring(x) or "-" end
    return string.format("unit %s, buyout %s, bid %s, quantity %s", n(row.unitPrice), n(row.buyoutAmount), n(row.bidAmount), n(row.quantity))
end
-- Pure: the cheapest per item from a full list. rows: { { id, count, buyout } }.
function AH.Cheapest(rows, into)
    into = into or {}
    for _, r in ipairs(rows) do
        if r.id and (r.buyout or 0) > 0 and (r.count or 0) > 0 then
            local unit = r.buyout / r.count
            if not into[r.id] or unit < into[r.id] then into[r.id] = unit end
        end
    end
    return into
end
-- Which of the newer calls this client has, as text.
function AH.NewCalls()
    local out = {}
    for _, name in ipairs({ "SendSearchQuery", "MakeItemKey", "GetCommoditySearchResultInfo", "GetItemSearchResultInfo",
                            "GetNumItemSearchResults", "ReplicateItems", "GetNumReplicateItems", "GetReplicateItemInfo",
                            "IsThrottledMessageSystemReady", "SendBrowseQuery", "GetNumCommoditySearchResults", "HasFullCommoditySearchResults" }) do
        out[#out + 1] = name .. "=" .. ((CA and CA[name]) and "yes" or "no")
    end
    return table.concat(out, ", ")
end

-- (26.53.36) One price as it stood at `at`: never over one seen since (a list read on after you came back is older than
-- the searches in between). -> true when kept
local function keepOne(prices, id, unit, at)
    local seen = latest().t[id]
    if seen and seen > at then return false end
    record(prices, id, unit, at)
    alertIfCheap(id, unit)
    return true
end
local function keep(best, at)
    local prices, n = history("the auction house"), 0
    at = at or time()
    for id, unit in pairs(best) do
        keepOne(prices, id, unit, at)
        n = n + 1
    end
    if n > 0 and ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    return n
end
-- A whole read's prices (WholeList.lua), some a frame (breathe). -> how many items
-- Beside the price: a history of whole-house reads only (0.35.455, e.f): the cheapest of EVERY listing. The other
-- history (e.h) also takes a page of a search, where the cheapest on the page is whatever is there. Flow Trader's
-- "usual price" goes by this one. (0.35.667) And how many were listed, in how many auctions: "the Flow Prices chart
-- should list how many were last seen on the market".
function AH.KeepWhole(best, qty, auctions, at, breathe)
    local prices, n = history("the auction house"), 0
    for id, unit in pairs(best) do
        keepOne(prices, id, unit, at)
        local e = prices[id]
        if type(e) == "table" then
            e.f = e.f or {}
            AH.AddPoint(e.f, math.floor(unit), at)
            if qty and qty[id] then AH.NoteSupply(e, qty[id], auctions[id], at) end
        end
        n = n + 1
        if breathe then breathe() end
    end
    if n > 0 and ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    return n
end

-- (26.52.84) The same, some a frame. Walking away in the middle of a whole read kept its 6,370 prices in the frame
-- the window closed: 264 ms, a stop you can see. Nobody waits for them there, so they go in over the next frames, at
-- the time they were read. A reload or logout keeps what's left (AH.KeepRest).
-- (26.53.111) At a neutral house too, each share under the house it was read at: until then those were kept at once, for
-- after the close Flow was back at your own side's prices.
AH.KEEP_A_FRAME = 150
local owed   -- { house, prices, list = { id, unit, id, unit... }, i, now }
local keepShare
-- Up to n more. -> true when there are none left
function AH.KeepSome(n)
    if not owed then return true end
    return AH.At(owed.house, keepShare, n)
end
keepShare = function(n)
    local o = owed
    local last = math.min(#o.list, o.i + n * 2 - 1)
    for i = o.i, last, 2 do
        keepOne(o.prices, o.list[i], o.list[i + 1], o.now)
    end
    o.i = last + 1
    if o.i <= #o.list then return false end
    owed = nil
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    return true
end
function AH.KeepRest() if owed then AH.KeepSome(math.huge) end end
-- later: C_Timer.After (tests pass their own); at: when they were seen (nil: now)
function AH.KeepSoon(best, later, at)
    AH.KeepRest()   -- (a read before this one that isn't in yet)
    later = later or (C_Timer and C_Timer.After)
    if not later then return keep(best, at) end
    local list = {}
    for id, unit in pairs(best) do list[#list + 1] = id; list[#list + 1] = unit end
    if #list == 0 then return 0 end
    owed = { house = AH.house, prices = history("the auction house"), list = list, i = 1, now = at or time() }
    local mine = owed
    local function go()
        if owed ~= mine then return end
        local ok, done = pcall(AH.KeepSome, AH.KEEP_A_FRAME)
        if not ok then owed = nil return end
        if not done then later(0, go) end
    end
    later(0, go)
    return #list / 2
end

-- (tests) The latest prices of these items gone again: made-up ones.
function AH.ForgetForTest(best)
    local l = latest()
    local view = views[realmKey()]
    for id in pairs(best) do l.p[id], l.t[id], l.n[id] = nil, nil, nil; if view then view[id] = nil end end
    knownCount[realmKey()] = nil
end

-- Pure: a progress line for a long read, or nil: at most one every `every`
-- seconds, none for a short list or right at the end ("can it print
-- periodic progress reports? I don't want a lot of them", 0.35.213).
AH.SAY_EVERY, AH.SAY_FROM = 15, 20000
function AH.Progress(i, n, saidAt, now, every, from)
    if not (i and n) or n < (from or AH.SAY_FROM) or i >= n then return nil end
    if now - (saidAt or 0) < (every or AH.SAY_EVERY) then return nil end
    return string.format("auction house: read %d of %d listings (%d%%)...", i, n, math.floor(i / n * 100))
end
-------------------------------------------------------------------------------
-- (0.35.1053) This visit's own record: every search Flow sent, of what kind, and what came of it.
-- "As I got there ... it said that it scanned the whole auction house. Normally it would scan the things in
-- my bag first ... every time I click post, it says Flow's price for it is from 6 days ago. Looking it up
-- now." The visit wasn't in the saved data: the log keeps 400 lines and a reload's self-tests fill most of
-- them. So each visit keeps its own lines (ns.db.ah.visits, the last AH.VISITS visits), read by the
-- diagnostics' "auction visit" section; the lines worth seeing beside everything else go to the log too.
-------------------------------------------------------------------------------
AH.VISITS, AH.VISIT_LINES = 4, 300   -- (26.51.41: 2 -> 4: three visits in six minutes on 20 Dec pushed out the one that mattered)
AH.visit = nil
function AH.Note(line, quiet)
    if not quiet then ns:Log("ah", line) end
    local v = AH.visit
    if not v then return end
    v.lines[#v.lines + 1] = date("%H:%M:%S") .. " " .. tostring(line)
    if #v.lines > AH.VISIT_LINES then table.remove(v.lines, 1); v.cut = (v.cut or 0) + 1 end
end
-- (26.53.36) A line about the last visit, after its window closed.
function AH.NoteLast(line)
    if AH.visit then return AH.Note(line) end
    ns:Log("ah", line)
    local all = ns.db.ah.visits
    local v = all and all[#all]
    if v then v.lines[#v.lines + 1] = date("%H:%M:%S") .. " " .. tostring(line) end
end
-- (26.51.41) A line for the buy log too (BuyLog.lua): the scans' starts and ends, with their times.
function AH.Buy(kind, text, id)
    local BL = ns.buyLog
    if BL and BL.Add then pcall(BL.Add, kind, text, id) end
end
-- Pure: a look-up phase over its time limit (secs over limit). -> the problem's words, or nil
function AH.SlowWords(what, secs, limit)
    if not (secs and limit) or secs <= limit then return nil end
    return string.format("%s took over %d s", what, limit)
end
-- Your bags' look-ups are done (the queue ran dry): how long they took, a problem when too long.
function AH.ScanEnded(now)
    if not AH.scanFrom or AH.Quiet() then return nil end   -- (paused: they aren't done)
    local secs = now - AH.scanFrom
    AH.Buy("scan", string.format("your bags' look-ups done: %d item(s) in %.0f s", AH.scanItems or 0, secs))
    local BL = ns.buyLog
    local slow = BL and AH.SlowWords("your bags' look-ups", secs, BL.SLOW_SCAN)
    if slow and BL.Problem then BL.Problem("scan", slow) end
    AH.scanFrom = nil
    return secs
end
-- Counts of this visit's searches, said when it ends.
AH.stats = nil
local function count(k, n)
    if AH.stats then AH.stats[k] = (AH.stats[k] or 0) + (n or 1) end
end
-- A visit begins (the window opened at `at`): its own lines, the oldest visit's dropped.
function AH.StartVisit(at)
    ns.db.ah.visits = ns.db.ah.visits or {}
    local all = ns.db.ah.visits
    all[#all + 1] = { at = at, lines = {} }
    while #all > AH.VISITS do table.remove(all, 1) end
    AH.visit, AH.stats = all[#all], {}
    return AH.visit
end
-- Pure: the line that ends a visit. s: its counts; secs: how long it was open; left: searches still waiting.
function AH.VisitSum(s, secs, left)
    s = s or {}
    return string.format("closed after %d s: %d search(es) sent, %d answered, %d answered while asking for another, %d asked again, %d counted as nothing listed; waited %.1f s in all for the game's search slot%s",
        math.floor(secs or 0), s.sent or 0, s.answered or 0, s.other or 0, s.retried or 0, s.dropped or 0, s.waited or 0,
        (left or 0) > 0 and string.format("; %d never asked (left when it closed)", left) or "")
end
-- The visit ends (the window closed): its counts said.
function AH.EndVisit(now, left)
    local v = AH.visit
    if not v then return end
    AH.Note(AH.VisitSum(AH.stats, (now or time()) - (v.at or now or 0), left))
    v.closed = now
    AH.visit, AH.stats = nil, nil
end
-- The diagnostics' "auction visit" section: the last visits' lines.
function AH.VisitLines()
    local all = ns.db and ns.db.ah and ns.db.ah.visits or {}
    if #all == 0 then return { "Flow: auction visits: none kept yet (each visit to the auction house keeps its searches here, 0.35.1053)" } end
    local out = ns.wholeList.Lines()
    for i = #all, 1, -1 do
        local v = all[i]
        out[#out + 1] = string.format("Flow: auction visit %s%s: %d line(s)%s", date("%d %b %H:%M", v.at or 0),
            v.closed and string.format(" to %s", date("%H:%M", v.closed)) or " (still open, or the game closed first)",
            #(v.lines or {}), v.cut and string.format(", the first %d cut", v.cut) or "")
        for _, l in ipairs(v.lines or {}) do out[#out + 1] = "  " .. l end
    end
    return out
end

-------------------------------------------------------------------------------
-- One search an item.
-- (0.35.1053) One chain of searches, never two. The chain used to be started by whoever found it idle (the
-- scan, each Post click's look-up, the Market view's round), and "idle" was `one.id == nil`, which is also
-- true while the chain waits for the game's search slot (IsThrottledMessageSystemReady). So a Post click
-- during a wait started a second chain, and each chain cleared `one.id` every 0.3 s while it waited: the
-- search in flight was forgotten, its answer ignored ("not the item Flow asked for") and its time-out never
-- marked it, so the item left the queue unpriced and unlooked. Every Post click then said "looking it up
-- now" again. Now the chain has one state (nil: idle; "wait": waiting for the slot or its next step;
-- "asked": a search in flight), every step carries the chain's number (a later step replaces an older
-- one), and only an idle chain is started.
-------------------------------------------------------------------------------
local one = { id = nil, at = 0, key = nil, item = nil, state = nil, gen = 0, waitFrom = nil }
AH.RETRIES = 1          -- a search with no answer (or not sent) is asked once more before it counts as nothing listed
AH.SAY_WAIT = 2         -- seconds: a wait for the search slot this long is noted
AH.LONG_WAIT = 30       -- seconds: and said once while it still goes on
AH.FULL_AFTER = 1       -- seconds after the searches before the whole list's turn
local nextSearch
-- The chain's next step, `delay` seconds on; it replaces any step still waiting.
local function later(delay)
    one.gen = one.gen + 1
    local g = one.gen
    one.state = "wait"
    if C_Timer and C_Timer.After then C_Timer.After(delay or 0, function() nextSearch(g) end) end
end
-- Starts the chain if it isn't running. -> true when it started now
local function startChain()
    if one.state then return false end
    one.gen = one.gen + 1
    one.state = "wait"
    nextSearch(one.gen)
    return true
end
-- An item's words in the visit's lines: "Peacebloom [2447]".
local function label(item)
    if not item then return "?" end
    local name = item.name or (ns.api.ItemInfo and ns.api.ItemInfo(item.id)) or "item"
    return string.format("%s [%s]", tostring(name), tostring(item.id))
end
-- The game's parts of a search, as Flow's own functions (the self-tests stand in for these, never for the
-- game's). -> is the auction house open; may a search go now; send one (-> ok, the item key or the error)
function AH.IsOpen() return open end
function AH.Ready()
    if not (CA and CA.IsThrottledMessageSystemReady) then return true end
    local ok, ready = pcall(CA.IsThrottledMessageSystemReady)
    return not ok or ready ~= false
end
function AH.Send(id)
    if not (CA and CA.MakeItemKey and CA.SendSearchQuery) then return false, "no search calls" end
    local okK, key = pcall(CA.MakeItemKey, id)
    if not okK or not key then return false, "the game made no item key" end
    local ok, err = pcall(CA.SendSearchQuery, key, {}, false)
    if not ok then return false, err end
    return true, key
end
-- Prices kept from searches (the price history and the latest list), as a function of Flow's own.
function AH.Keep(best) return keep(best) end
-- (0.35.919) This visit's searches, { [itemID] = time answered }: Flow Auctions posts only from a price
-- read this visit (Posting.lua P.Fresh). On 5 Dec 7 Medium Hide went up at 3.93s from a read 19 hours
-- old; Flow's own search of it came back 18 seconds later with 4.88s as the cheapest.
AH.looked = {}
AH.FRESH = 900   -- seconds: a price younger than this is used as it is
-------------------------------------------------------------------------------
-- (26.53.36) What to look up when you open the auction house: each item by its own time. "Perhaps when we scan do we
-- capture the date/time for that item? if so, then the 15 minute timer could be on a per item basis instead of global
-- scan." One timer for all (nothing looked up again within 5 minutes of the last read) left what the read before
-- hadn't reached, and what you'd picked up since, without a price; and past it, everything was asked again. Now an item
-- is looked up when nobody has said its price here for AH.FRESH: not Flow's search, not the whole list, not a search of
-- yours. "Nobody lists it" is an answer too, and kept as one. A neutral house's times are its own (latest()).
-------------------------------------------------------------------------------
AH.NONE_KEPT = 86400   -- seconds a "nobody lists it" is kept
function AH.NoneSeen(id, at)
    local l = latest()
    l.n[id] = math.max(l.n[id] or 0, at or time())
end
-- When this house last said what an item costs, or that nobody lists it (nil: never).
function AH.SeenAt(id)
    local _, at = AH:Price(id)
    local none = latest().n[id]
    return at and none and math.max(at, none) or at or none
end
function AH.IsFresh(id, now)
    local at = AH.SeenAt(id)
    return at ~= nil and (now or time()) - at < AH.FRESH
end
-- The items of a list to look up now. all: every one (Read prices). -> the list, how many were left out
function AH.DueItems(list, now, all)
    if all then return list, 0 end
    local out = {}
    for _, item in ipairs(list) do
        if not AH.IsFresh(item.id, now) then out[#out + 1] = item end
    end
    return out, #list - #out
end
local function dropOldNone(now)
    local l = latest()
    for id, at in pairs(l.n) do if now - at > AH.NONE_KEPT or at > now then l.n[id] = nil end end
end
-- A search that brought nothing (no answer, or not sent): asked once more, then it counts as looked at with
-- nothing listed (0.35.919), so a Post isn't held for ever. A Post's look-up goes back to the front.
-- (26.51.41) What holds the searches back: a purchase under way (Trader.lua: a quote asked, a price to pay,
-- a listing found and waiting for your press). Another search then could lose the game's quote. Each hold
-- is a function(kind) -> true while it holds, and why, in words. (26.52.35) kind: who asked for the look-up that would
-- go next ("buy", "post", "sell"..., nil: the whole list, your own auctions): a purchase's own look-up goes past the
-- purchase's hold, and a post waiting for its answer holds everything (PostSent.lua PS.Hold).
AH.holds = {}
function AH.Held(kind)
    for _, fn in pairs(AH.holds) do
        local ok, on, why = pcall(fn, kind)
        if ok and on then return true, why end
    end
    return false
end
-- Pure (26.51.41): where a look-up goes in the queue. A purchase's ("buy") first of all; a Post's or the
-- Market view's after the purchases already waiting. (The Market view's round put its 15 look-ups in front
-- of a purchase's every 5 minutes.)
function AH.FrontAt(q, kind)
    if kind == "buy" then return 1 end
    local i = 1
    while q[i] and q[i].kind == "buy" do i = i + 1 end
    return i
end
-------------------------------------------------------------------------------
-- (26.52.9) A read of prices in two parts, for its bar and the Sell list. "I just went to the auction house in org
-- and I never see the scanning progress meter ... the progress bar should also have a colored portion that is the
-- items in my bag which are prioritized for sell, and then the rest of the progress bar is scanning the rest."
-- The visit of 23 Dec 22:26 (Orgrimmar) looked up 36 bag items in 30 s and asked for the whole list as the window
-- closed: the bar showed only while the whole list was read (0.35.663), so it never showed at all.
-- AH.scan: { at (GetTime), bagsN, bagsDone, restN, restDone, fresh (things you'd post whose price was known already),
-- full = "due" | "asked" | "reading" | "done" | "none" (26.53.36: it never came) | nil, starting = true until its list
-- is made }. Each item of the scan carries its part (item.seg: "bags", what you'd
-- post; "market", the rest of your bags and the watch list); the whole list, when due, is the market's end.
-------------------------------------------------------------------------------
AH.scan = nil
function AH.NewScan(fresh) return { at = GetTime(), bagsN = 0, bagsDone = 0, restN = 0, restDone = 0, fresh = fresh or 0 } end
-- Pure: has this read nothing left? s: AH.scan.
function AH.ScanDone(s)
    if type(s) ~= "table" or s.starting then return false end
    if (s.bagsDone or 0) < (s.bagsN or 0) or (s.restDone or 0) < (s.restN or 0) then return false end
    return s.full == nil or s.full == "done" or s.full == "none"
end
-- (Not while it's paused: Read prices takes it up again then.)
function AH.Scanning() return AH.scan ~= nil and not AH.paused and not AH.ScanDone(AH.scan) end
-- Pure: the moment the bags' part is over (it had items, all done, not said before). -> true once
function AH.BagsJustDone(s)
    if type(s) ~= "table" or s.bagsSaid or (s.bagsN or 0) == 0 then return false end
    return (s.bagsDone or 0) >= s.bagsN
end
-- An item's look is over (answered, or counted as nothing listed): its part moves on, and whoever follows the
-- reads (the "auctionRead" registry's `answer`: Flow Auctions' Sell list) hears of it. unit: its price (nil: none).
function AH.Told(item, unit)
    if type(item) ~= "table" then return end
    local s = AH.scan
    if s and item.seg and not item.segDone then
        item.segDone = true
        if item.seg == "bags" then s.bagsDone = (s.bagsDone or 0) + 1 else s.restDone = (s.restDone or 0) + 1 end
        if AH.BagsJustDone(s) then
            s.bagsSaid = true
            local secs = GetTime() - (s.at or GetTime())
            AH.Buy("scan", string.format("your bags' part done: %d thing(s) you'd post read in %.0f s; their post options are live (the market goes on: %d/%d)",
                s.bagsN, secs, s.restDone or 0, s.restN or 0))
            AH.Note(string.format("the bags' part done: %d you'd post, in %.0f s", s.bagsN, secs), true)
            for _, r in ns:Each("auctionRead") do
                if r.partDone then pcall(r.partDone, "bags") end
            end
        end
        -- The market's searches over (a bag item read there may now be worth posting); the whole list says its own end.
        if (s.restN or 0) > 0 and not s.restSaid and (s.restDone or 0) >= s.restN then
            s.restSaid = true
            for _, r in ns:Each("auctionRead") do
                if r.partDone then pcall(r.partDone, "market") end
            end
        end
    end
    for _, r in ns:Each("auctionRead") do
        if r.answer then pcall(r.answer, item.id, unit, item.kind) end
    end
end
-- The whole list's part of the read (WholeList.lua says it): AH.scan.full.
function AH.FullPart(state)
    if AH.scan and AH.scan.full then AH.scan.full = state end
end

-- Pure: the bar's parts. s: AH.scan; fullI, fullN: the whole list's reading. The whole list counts as
-- AH.FULL_UNITS look-ups (about as long as that many searches: ~30 s), so the bar moves at an even pace.
-- -> { bagsW = the bags' share of the bar, bags = how much of it is done, market = how much of the rest, all }
--    (nil: nothing to show)
AH.FULL_UNITS = 40
function AH.BarParts(s, fullI, fullN)
    if type(s) ~= "table" or s.starting then return nil end
    local bagsN, restN = s.bagsN or 0, s.restN or 0
    local fullU = s.full and AH.FULL_UNITS or 0
    local market = restN + fullU
    local total = bagsN + market
    if total <= 0 then return nil end
    local fullDone = 0
    if s.full == "done" or s.full == "none" then fullDone = fullU
    elseif s.full == "reading" and (fullN or 0) > 0 then fullDone = fullU * math.min(1, (fullI or 0) / fullN) end
    local bagsDone = math.min(bagsN, s.bagsDone or 0)
    local marketDone = math.min(restN, s.restDone or 0) + fullDone
    return {
        bagsW = bagsN / total,
        bags = bagsN > 0 and bagsDone / bagsN or 1,
        market = market > 0 and marketDone / market or 1,
        all = (bagsDone + marketDone) / total,
    }
end
-- Pure: the bar's words. "Reading prices. Your bags: 3/8, then the market: 0/28"; once the bags are read,
-- "Your bags: 8/8, ready to post. The market: 12/28, every auction 45%". nil: nothing to say.
-- paused (26.53.36): the same after "Paused.".
function AH.BarWords(s, fullI, fullN, paused)
    if type(s) ~= "table" then return nil end
    if s.starting then return paused and "Paused: nothing read yet." or "Flow is about to read prices: the things in your bags you'd post first." end
    if AH.ScanDone(s) then return nil end
    local bagsN, restN = s.bagsN or 0, s.restN or 0
    local market
    if restN > 0 then market = string.format("%d/%d", math.min(restN, s.restDone or 0), restN) end
    local all
    if s.full == "due" then all = "every auction after"
    elseif s.full == "asked" then all = "every auction: asked the game"
    elseif s.full == "none" then all = "every auction: not sent this time"
    elseif s.full == "reading" then all = string.format("every auction %d%%", (fullN or 0) > 0 and math.floor(100 * math.min(1, (fullI or 0) / fullN)) or 0) end
    local rest = (market and all) and (market .. ", " .. all) or market or all
    if bagsN > 0 and (s.bagsDone or 0) < bagsN then
        return string.format("%s Your bags: %d/%d%s", paused and "Paused." or "Reading prices.", s.bagsDone or 0, bagsN, rest and (", then the market: " .. rest) or "")
    end
    rest = rest or "done"
    local bags = bagsN > 0 and string.format("Your bags: %d/%d, ready to post.", bagsN, bagsN)
        or (s.fresh or 0) > 0 and "Your bags: ready to post." or "Nothing in your bags to post."
    return string.format("%s%s The market: %s", paused and "Paused. " or "", bags, rest)
end

-------------------------------------------------------------------------------
-- (26.53.36) Pause, go on, stop: the two buttons at the bar's right end. "There should be an X on the AH scanner
-- progress bar to cancel the current scan, it can prevent users from posting items and things, perhaps we add a pause
-- button that will just pause the scan".
--   AH.paused: nothing more is asked of the game and no listing is read until you go on; what was still to be looked up
--     waits in AH.parked. The bar stays. Leaving ends it: the next visit looks up what's due.
--   AH.cancelled: this visit's read is over; what was read is kept. Read prices starts it again.
-- Both hold back only Flow's own reading (AH.LookNow refuses it): what you press for (a post's price, a purchase) and
-- your own auctions' read go on.
-------------------------------------------------------------------------------
AH.paused, AH.cancelled, AH.parked = false, false, {}
function AH.Quiet() return AH.paused or AH.cancelled end
local function yours(item) return item.kind == "post" or item.kind == "buy" end
-- Takes the read's own look-ups out of the queue. -> them, in order
local function takeOut()
    local out = {}
    for i = #queue, 1, -1 do
        if not yours(queue[i]) then table.insert(out, 1, table.remove(queue, i)) end
    end
    return out
end
-- The Sell page says what its rows wait for.
local function repaint()
    pcall(AH.UpdateBar)
    local P = ns.posting
    if P and P.ReadChanged then pcall(P.ReadChanged) end
end
function AH.Pause()
    if not (AH.IsOpen() and AH.Scanning()) then return false end
    AH.paused, AH.pausedAt = true, GetTime()
    AH.parked = takeOut()
    AH.Note(string.format("paused by you: %d item(s) still to look up%s", #AH.parked, AH.scan.full and "; the whole list: " .. AH.scan.full or ""))
    repaint()
    return true
end
function AH.Resume()
    if not AH.paused then return false end
    AH.paused = false
    local s, parked = AH.scan, AH.parked
    -- (How long the read took is said without the pause.)
    local away = GetTime() - (AH.pausedAt or GetTime())
    if s and s.at then s.at = s.at + away end
    if AH.scanFrom then AH.scanFrom = AH.scanFrom + away end
    AH.parked = {}
    -- (Looked up meanwhile, by a post or by you: done.)
    for _, item in ipairs(parked) do
        if AH.looked[item.id] or (s and s.from and (AH.SeenAt(item.id) or 0) >= s.from) then AH.Told(item, (AH:Price(item.id)))
        elseif not AH.Pending(item.id) then queue[#queue + 1] = item end
    end
    if s and (s.full == "due" or s.full == "reading") then ns.wholeList.SetDue(true) end
    AH.Note(string.format("going on: %d item(s) to look up", #queue), true)
    AH.StartChain()
    repaint()
    return true
end
function AH.Cancel()
    if not (AH.IsOpen() and AH.scan) then return false end
    local s = AH.scan
    local left = #takeOut() + #AH.parked
    AH.paused, AH.cancelled, AH.parked = false, true, {}
    AH.scan, AH.scanFrom = nil, nil
    local words = string.format("the read stopped by you (X): your bags %d/%d, the rest %d/%d%s; %d never asked", s.bagsDone or 0, s.bagsN or 0,
        s.restDone or 0, s.restN or 0, s.full and ", the whole list: " .. s.full or "", left)
    AH.Note(words)
    AH.Buy("scan", words)
    ns.wholeList.SetDue(false)
    ns.wholeList.Stop("stopped by you")
    repaint()
    return true
end

local function retryOrDrop(item, why)
    -- (26.53.36) The read is paused: it waits with the rest. Stopped: left.
    if AH.Quiet() and not yours(item) then
        if AH.paused then table.insert(AH.parked, 1, item) end
        return
    end
    item.tries = (item.tries or 0) + 1
    if item.tries <= AH.RETRIES then
        if item.kind == "post" or item.kind == "buy" then table.insert(queue, AH.FrontAt(queue, item.kind), item) else queue[#queue + 1] = item end
        count("retried")
        AH.Note(string.format("%s: %s (%s), asked again", why, label(item), item.kind or "?"))
        return
    end
    AH.looked[item.id] = time()
    count("dropped")
    AH.Note(string.format("%s: %s (%s), asked %d times: counted as nothing listed", why, label(item), item.kind or "?", item.tries))
    AH.Told(item, nil)   -- (26.52.9: its look is over, with nothing listed: its row is live again)
end
local idle
nextSearch = function(g)
    if g ~= one.gen then return end   -- a later step took over
    one.id, one.item = nil, nil
    if not AH.IsOpen() then one.state = nil return end
    -- (26.51.41) A purchase under way: nothing else is asked of the game until it's done (its own look-up goes).
    local held, whyHeld = AH.Held(queue[1] and queue[1].kind)
    if held then
        if not one.saidHeld then one.saidHeld = true; AH.Note(string.format("held: %s; Flow's other look-ups wait for it", whyHeld or "a purchase is under way"), true) end
        later(0.5)
        return
    end
    one.saidHeld = nil
    -- (26.52.35) What waits for the searches asks the game too: it waits for the slot as they do. (Your own auctions'
    -- read, sent a second after a post, was one of the messages the game dropped on 24 Dec.)
    if #queue == 0 and #AH.idleJobs > 0 and not AH.Ready() then later(0.3) return end
    if #queue == 0 then
        one.state = nil
        if AH.searched and AH.searched > 0 then
            ns:Debug(string.format("auction house: looked up %d item(s) from your bags, %d with a price.", AH.searched, AH.priced or 0))
            AH.Note(string.format("searches: %d asked, %d priced", AH.searched, AH.priced or 0))
            AH.searched = nil
        end
        AH.ScanEnded(GetTime())
        idle()
        return
    end
    one.state = "wait"
    if not AH.Ready() then
        local t = GetTime()
        one.waitFrom = one.waitFrom or t
        if not one.saidLong and t - one.waitFrom >= AH.LONG_WAIT then
            one.saidLong = true
            AH.Note(string.format("throttled: the game has given no search slot for %d s (%d item(s) waiting)", AH.LONG_WAIT, #queue))
        end
        later(0.3)
        return
    end
    if one.waitFrom then
        local waited = GetTime() - one.waitFrom
        count("waited", waited)
        if waited >= AH.SAY_WAIT then AH.Note(string.format("throttled: waited %.1f s for the game's search slot", waited), true) end
        one.waitFrom, one.saidLong = nil, nil
    end
    local item = table.remove(queue, 1)
    local ok, key = AH.Send(item.id)
    if not ok then
        retryOrDrop(item, "not sent (" .. tostring(key) .. ")")
        later(AH.STEP)
        return
    end
    -- (A step made before this search can't touch it: the chain's number moves on with it.)
    one.gen = one.gen + 1
    one.id, one.at, one.key, one.item, one.state = item.id, GetTime(), key, item, "asked"
    if item.kind ~= "post" and item.kind ~= "market" and item.kind ~= "buy" then AH.searched = (AH.searched or 0) + 1 end
    count("sent")
    AH.Note(string.format("search sent: %s (%s)%s", label(item), item.kind or "?", #queue > 0 and string.format(", %d waiting", #queue) or ""), item.kind ~= "post" and item.kind ~= "buy")
    if item.kind == "buy" and ns.buyLog then
        ns.buyLog.Add("sent", string.format("%s: sent to the game, %.1f s after it was asked for%s", label(item), GetTime() - (item.askedAt or GetTime()),
            (item.tries or 0) > 0 and " (asked again)" or ""), item.id)
    end
    -- (No answer: asked once more, then on to the next: retryOrDrop.)
    local asked, gen = one.at, one.gen
    if C_Timer and C_Timer.After then
        C_Timer.After(AH.TIMEOUT, function()
            if one.gen ~= gen or one.id ~= item.id or one.at ~= asked then return end
            one.id, one.item = nil, nil
            retryOrDrop(item, string.format("no answer in %d s", AH.TIMEOUT))
            nextSearch(gen)
        end)
    end
end
-- A search's answer for item `id` (row: the game's first row; nil: nothing listed). Flow's own search in
-- flight, or one still waiting in the queue (its answer counts the same: the item's own listings); an
-- answer for anything else (a search of yours in the game's window) isn't Flow's. -> true when used
function AH.Answer(id, row, failed)
    if not id then return false end
    local item, inFlight = nil, one.id == id
    if inFlight then item = one.item
    else
        for i, q in ipairs(queue) do
            if q.id == id then item = table.remove(queue, i) break end
        end
        if not item then return false end
    end
    item = item or { id = id }
    local unit = AH.UnitFrom(row)
    if unit then
        AH.Keep({ [id] = unit })
        AH.priced = (AH.priced or 0) + 1
    else
        if row == nil and not failed then AH.NoneListed(id) end   -- (failed: the row could not be read, which says nothing)
        if not failed then AH.NoneSeen(id) end   -- (26.53.36: with no buyout to go by either: looked at, and not again for AH.FRESH)
    end
    AH.looked[id] = time()
    count(inFlight and "answered" or "other")
    local price = (unit and AH.Money(unit) or "nothing listed") .. " (" .. AH.RowWords(row) .. ")"
    if inFlight then
        AH.Note(string.format("answer: %s (%s) %s, %.1f s after asking", label(item), item.kind or "?", price, GetTime() - (one.at or GetTime())), item.kind ~= "post")
        one.id, one.item = nil, nil
        later(AH.STEP)
    else
        AH.Note(string.format("answer: %s (%s) %s, while asking for another: used for it", label(item), item.kind or "?", price))
    end
    AH.Told(item, unit)
    return true
end
-- (26.53.8) Answered, and nobody lists it: kept, so what was held for that look is decided (SellEvidence.lua).
function AH.NoneListed(id)
    local B = ns.auctionBook
    if B and B.NoneListed then B.NoneListed(id) end
    if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
end
-- (26.53.8) A search of your own in the game's window brings the item's price too, not only its book: at 10:20:05 on
-- 28 Dec the book of Silk Cloth said 1.96s, and Flow went on judging by the 1.97s of 20 seconds before. For
-- commodities only: an item's window lists one kind of it (its suffix), not the item. The game says the same answer
-- again and again: kept when it's another price, or a minute has gone by. -> true when kept
AH.YOURS_EVERY = 60
function AH.YourLook(id, row, now)
    local unit = id and AH.UnitFrom(row)
    if not unit then return false end
    now = now or time()
    local p, at = AH:Price(id)
    if p == math.floor(unit) and at and now - at < AH.YOURS_EVERY then return false end
    AH.Keep({ [id] = unit })
    return true
end
-- Is Flow looking this item up, or about to?
function AH.Pending(id)
    if not id then return false end
    if one.id == id then return true end
    for _, q in ipairs(queue) do if q.id == id then return true end end
    return false
end
-- When this visit's search of it answered (nil: not yet this visit).
function AH.LookedAt(id) return id and AH.looked[id] or nil end
-- Can this house be searched now?
function AH.CanLook() return AH.IsOpen() and CA ~= nil and CA.SendSearchQuery ~= nil and not classic() end
-- Look it up now, ahead of the rest. kind: who asked ("post": a Post click, the default; "market": the
-- Market view's round). -> true when a search is under way (or already queued).
-- (26.51.41) kind "buy": a purchase's look-up (Trader.lua), first in line, ahead of the scan of your bags
-- and even of one already queued for the same item further back.
-- (26.53.36) A Post's look-up moves one already queued to the front too: it waited behind the rest of the read. While the
-- read is paused or stopped, only yours are taken (kind "post" or "buy"), a paused one out of what waits.
function AH.LookNow(id, name, kind)
    if not (id and AH.CanLook()) then return false end
    kind = kind or "post"
    if one.id == id then return true end
    local mine = kind == "post" or kind == "buy"
    if AH.Quiet() and not mine then return false end
    for i, q in ipairs(queue) do
        if q.id == id then
            if mine and q.kind ~= kind and q.kind ~= "buy" then
                table.remove(queue, i)
                q.kind, q.askedAt = kind, GetTime()
                table.insert(queue, AH.FrontAt(queue, kind), q)
                AH.Note(string.format("look-up asked: %s (%s), moved to the front of %d", label(q), kind, #queue))
                startChain()
            end
            return true
        end
    end
    local at = AH.FrontAt(queue, kind)
    local item = { id = id, name = name, kind = kind, askedAt = GetTime() }
    for i, p in ipairs(AH.parked) do
        if p.id == id then item.seg = table.remove(AH.parked, i).seg break end   -- (its part of the read moves on with it)
    end
    table.insert(queue, at, item)
    if kind ~= "market" then AH.Note(string.format("look-up asked: %s (%s), %d of %d", label(item), kind, at, #queue)) end
    startChain()
    return true
end
-- (0.35.1053) What waits for the searches to end: your own auctions' read (OwnedAuctions.lua) asks for the
-- game's search slot too. Run now when the chain is idle. -> true when it ran now
AH.idleJobs = {}
function AH.WhenIdle(name, fn)
    if not (AH.IsOpen() and fn) then return false end
    if not one.state and #queue == 0 and not AH.Held() and AH.Ready() then pcall(fn) return true end
    for _, j in ipairs(AH.idleJobs) do if j.name == name then return false end end
    AH.idleJobs[#AH.idleJobs + 1] = { name = name, fn = fn }
    AH.Note(string.format("%s: after the searches (%d waiting)", tostring(name), #queue + (one.id and 1 or 0)), true)
    startChain()   -- (26.51.41: held by a purchase, the chain waits it out, then runs these)
    return false
end

-- (0.35.919) Pure: every row of a search's answer as { price, q, ours }, cheapest first. get(i) -> the
-- game's row (a commodity's { unitPrice, quantity, numOwnerItems } or an item's { buyoutAmount, quantity,
-- containsOwnerItem }); n: how many rows. Rows without a buyout are left out.
function AH.Rows(n, get)
    local out = {}
    for i = 1, math.min(tonumber(n) or 0, 2000) do
        local ok, row = pcall(get, i)
        local unit = ok and AH.UnitFrom(row) or nil
        local q = ok and type(row) == "table" and tonumber(row.quantity) or nil
        if unit and q and q > 0 then
            local ours = tonumber(row.numOwnerItems) or (row.containsOwnerItem == true and q) or 0
            out[#out + 1] = { price = math.floor(unit + 0.5), q = q, ours = math.min(q, ours) }
        end
    end
    table.sort(out, function(a, b) return a.price < b.price end)
    return out
end
-- Each search's whole answer to whoever follows reads (the "auctionRead" registry's `search`): the book of
-- that item now, at this house. Your own searches in the game's window count too.
local function tellSearch(id, rows, complete)
    if not (id and #rows > 0) then return end
    for _, r in ns:Each("auctionRead") do
        if r.search then pcall(r.search, id, rows, complete) end
    end
end
-- (26.53.111: both as at the house that gave the answer, AH.AsRead: one may come as the window shuts.)
local function commodityAnswer(itemID)
    if not (CA and CA.GetCommoditySearchResultInfo) then return end
    local id = itemID or one.id
    if id and CA.GetNumCommoditySearchResults then
        local okN, n = pcall(CA.GetNumCommoditySearchResults, id)
        local okC, all = pcall(CA.HasFullCommoditySearchResults or function() return nil end, id)
        tellSearch(id, AH.Rows(okN and n or 0, function(i) return CA.GetCommoditySearchResultInfo(id, i) end), okC and all or nil)
    end
    -- (Another item's answer (a search of your own in the game's window) isn't the one Flow asked for, unless that item
    -- waits in Flow's queue too: then it's its answer. 0.35.1053, AH.Answer.)
    if not id then return end
    local ok, row = pcall(CA.GetCommoditySearchResultInfo, id, 1)
    if not AH.Pending(id) then AH.YourLook(id, ok and row or nil) return end
    AH.Answer(id, ok and row or nil, not ok)
end
ns:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID) AH.AsRead(commodityAnswer, itemID) end)
local function itemAnswer(itemKey)
    if not (CA and CA.GetItemSearchResultInfo) then return end
    local key = itemKey or one.key
    local id = type(key) == "table" and tonumber(key.itemID) or one.id
    if key and id and CA.GetNumItemSearchResults then
        local okN, n = pcall(CA.GetNumItemSearchResults, key)
        local okC, all = pcall(CA.HasFullItemSearchResults or function() return nil end, key)
        tellSearch(id, AH.Rows(okN and n or 0, function(i) return CA.GetItemSearchResultInfo(key, i) end), okC and all or nil)
    end
    if not (id and AH.Pending(id)) then return end
    local ok, row = pcall(CA.GetItemSearchResultInfo, key, 1)
    AH.Answer(id, ok and row or nil, not ok)
end
ns:On("ITEM_SEARCH_RESULTS_UPDATED", function(itemKey) AH.AsRead(itemAnswer, itemKey) end)

-- Is Flow in the middle of reading prices (a search of its own would get
-- another search's answer)?
function AH.Busy() return ns.wholeList.Busy() or one.state ~= nil or #queue > 0 end

-- Everything in your bags that could be sold there (not soulbound, not
-- junk), and your watch list: what Flow asks the price of.
function AH:WantedAll()
    local out, seen = {}, {}
    local D = ns.disposition
    if D and D.EachBagItem then
        D:EachBagItem(function(bag, slot, link)
            local id = tonumber(link:match("item:(%d+)"))
            local okB, bound = pcall(D.IsBound, D, bag, slot)
            if id and not seen[id] and not (okB and bound) then
                seen[id] = true
                out[#out + 1] = { id = id, name = link:match("%[(.-)%]") }
            end
        end, true)
    end
    for id, w in pairs(ns.db.ah.watch) do
        if not seen[id] then seen[id] = true; out[#out + 1] = { id = id, name = w.name } end
    end
    return out
end

function AH.HasSearch() return CA ~= nil and CA.SendSearchQuery ~= nil and CA.MakeItemKey ~= nil end   -- (the self-tests stand in for it)
-- all (26.53.36): every item, however fresh its price (Read prices); else those due (AH.DueItems).
function AH:ScanNew(all)
    if not AH.HasSearch() then
        if not AH.saidNoApi then
            AH.saidNoApi = true
            ns:Print("Flow can't read this auction house (neither the classic calls nor the newer ones are here). Logged for the diagnostics.")
        end
        ns:Log("ah", "no usable auction calls: " .. AH.NewCalls())
        return
    end
    if not AH.loggedCalls then AH.loggedCalls = true; ns:Log("ah", "newer auction house: " .. AH.NewCalls()) end
    -- (0.35.1053) What you'd post first, then the rest of your bags and the watch list, and only then the whole
    -- list (askFull, from idle): "Normally it would scan the things in my bag first, so that way it knew what
    -- the most up-to-date prices were for those, since those are probably what I'm going to auction." The whole
    -- list was asked for first, beside the searches, and whatever it does to the game's search slot, the searches
    -- of what you post waited behind it. Anything queued already (a Post's look-up) stays first.
    local wanted, wouldPost = AH.PostFirst(AH:WantedAll(), AH.PostIds())
    local list, known = AH.DueItems(wanted, time(), all)
    local added, posting = 0, 0
    for _, item in ipairs(list) do if item.kind == "sell" then posting = posting + 1 end end
    -- (26.52.9) Each item's part of the read, for the bar: what you'd post ("bags"), then the rest ("market").
    local s = AH.NewScan(wouldPost - posting)
    s.from = time()
    for _, item in ipairs(list) do
        if not AH.Pending(item.id) then
            item.seg = item.kind == "sell" and "bags" or "market"
            if item.seg == "bags" then s.bagsN = s.bagsN + 1 else s.restN = s.restN + 1 end
            queue[#queue + 1] = item; added = added + 1
        end
    end
    AH.searched, AH.priced, AH.toLook = 0, 0, #queue
    local WL = ns.wholeList
    local due = WL.Wanted()
    WL.SetDue(due)
    s.full = due and "due" or nil
    AH.scan = s
    AH.CheckBarSoon()
    AH.Note(string.format("scan: %d item(s) to look up, the %d you'd post first (%d more seen in the last %d min); then %s", added, posting, known, AH.FRESH / 60,
        due and "the whole list" or string.format("no whole list (the last one read %s; Flow asks again in %d min)", ns.db.ah.lastFull and AH.Ago(time() - ns.db.ah.lastFull) or "never", WL.Minutes())))
    AH.scanFrom, AH.scanItems = GetTime(), added
    AH.Buy("scan", string.format("looking up %d item(s) from your bags first (%d you'd post)%s", added, posting, due and ", then the whole list" or ""))
    if #queue > 0 then
        ns:Debug(string.format("auction house: looking up prices for %d item(s) from your bags first (the %d you'd post before the rest)%s...", #queue, posting,
            due and "; every listing after that" or ""))
    end
    if AH.paused then AH.parked = takeOut() end   -- (paused in the second before it began)
    startChain()   -- (running already: it reaches these; nothing to look up: straight to the whole list)
end
-- Pure (0.35.1053): the items to look up, the ones you'd post first (in bag order), each with its kind:
-- "sell" (Flow would post it), "bag" (the rest of your bags) or "watch". list: { { id, name } } from
-- WantedAll; posting: { [id] = true }; watch: { [id] = ... } (nil: ns.db.ah.watch). -> the list, how many you'd post
function AH.PostFirst(list, posting, watch)
    watch = watch or (ns.db and ns.db.ah and ns.db.ah.watch) or {}
    local first, rest = {}, {}
    for _, item in ipairs(list or {}) do
        if posting and posting[item.id] then item.kind = "sell"; first[#first + 1] = item
        else item.kind = watch[item.id] and "watch" or "bag"; rest[#rest + 1] = item end
    end
    local n = #first
    for _, item in ipairs(rest) do first[#first + 1] = item end
    return first, n
end
-- The items in your bags Flow would post (its Flow Auctions list, else its verdicts). -> { [id] = true }
-- (26.52.9: and what's marked for the auction house with no price to ask yet: posting it waits for its read too.)
function AH.PostIds()
    local out = {}
    local P = ns.posting
    if P and P.Listed then
        local unpriced = {}
        local ok, rows = pcall(P.Listed, nil, unpriced)
        if ok and type(rows) == "table" then for _, r in ipairs(rows) do if r.id then out[r.id] = true end end end
        for _, u in ipairs(unpriced) do if u.id then out[u.id] = true end end
    end
    if next(out) then return out end
    for _, item in ipairs(AH:Wanted()) do
        if not (ns.db.ah.watch and ns.db.ah.watch[item.id]) then out[item.id] = true end
    end
    return out
end
-- The searches are done: what waited for them (your own auctions' read), then the whole list (WholeList.lua).
idle = function()
    local jobs = AH.idleJobs
    AH.idleJobs = {}
    for _, j in ipairs(jobs) do
        local ok, err = pcall(j.fn)
        AH.Note(string.format("%s: now%s", tostring(j.name), ok and "" or (" (failed: " .. tostring(err) .. ")")), true)
    end
    local WL = ns.wholeList
    if WL.Due() and not AH.Quiet() then WL.After(AH.FULL_AFTER, WL.TryStart) end
end
function AH.StartChain() return startChain() end
-- (0.35.1053) Everything about the searches put back: the window closed, or a self-test done with them.
function AH.Reset()
    one.gen = one.gen + 1
    if AH.scanFrom then AH.Buy("scan", string.format("your bags' look-ups left with %d of %d to go", #queue, AH.scanItems or 0)) end
    AH.scanFrom = nil
    one.id, one.item, one.key, one.state, one.waitFrom, one.saidLong = nil, nil, nil, nil, nil, nil
    wipe(queue); pending = nil
    AH.idleJobs = {}
    AH.paused, AH.cancelled, AH.parked = false, false, {}
    ns.wholeList.SetDue(false)
    if ns.postSent then ns.postSent.Unhold() end   -- (26.52.35: the hold your presses put on them)
end
-- For the self-tests: the chain's state ("wait", "asked" or nil), its number, and one of its steps run now
-- (g: the number that step was made with; nil: the chain's own, as its waiting step would).
function AH.ChainState() return one.state, one.gen, one.id end
function AH.StepNow(g) return nextSearch(g or one.gen) end

function AH:Scan(all)
    if not classic() then return AH:ScanNew(all) end
    queue = AH:Wanted()
    if #queue > 0 then
        ns:Debug(string.format("checking auction house prices for %d item(s)...", #queue))
        step()
    end
end

-- (0.35.919) Which house this is, said in the log each visit with what decided it.
function AH.NoteHouse()
    local faction = UnitFactionGroup and UnitFactionGroup("player") or "?"
    local okF, npc = pcall(UnitFactionGroup, "npc")
    local told = okF and ns.api.Safe(npc) or nil
    local there = okF and npc == nil and ns.api.Safe(UnitExists("npc")) == true   -- (hidden isn't "no side")
    npc = told
    local maps = AH.MapChain()
    local house = AH.HouseOf(npc, maps, faction, there and not ns.neutralHouse.Sided(maps, faction))
    -- (26.53.173: unless this auctioneer's was proved another; and it's looked at again as you post and as the list comes.)
    local id, name = ns.houseCheck.Who()
    house = ns.houseCheck.Opened(house, npc ~= nil and npc == faction, id, name, AH.openedAt)
    ns.neutralHouse.Note(house, npc, maps, faction, ns.nav:PlayerPos())
    local was = AH.house
    AH.house, AH.leftHouse = (house == "Neutral") and "Neutral" or nil, nil
    if was ~= AH.house and ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    AH.Note(string.format("auction house: %s (%s [%s]; the auctioneer's faction: %s; map %s)", house, tostring(name or "no name"), tostring(id or "?"), tostring(npc or "not said"), table.concat(maps, " < ")))
    return house
end
ns:On("AUCTION_HOUSE_SHOW", function() open = true; AH.Opened() end)
function AH.Later(secs, fn) if C_Timer and C_Timer.After then C_Timer.After(secs, fn) end end   -- (the self-tests stand in for it)
function AH.Opened()
    AH.openedAt = time()
    wipe(AH.looked)
    AH.StartVisit(AH.openedAt)
    pcall(AH.NoteHouse)
    pcall(AH.LoadHistory, "the auction house")   -- (0.35.772: the history, for this session)
    dropOldNone(AH.openedAt)
    -- (26.52.9) The bar from the first moment: the read itself starts a second on, as before.
    AH.scan = AH.AnyDue() and { starting = true, at = GetTime() } or nil
    if AH.scan then pcall(AH.UpdateBar) end
    AH.Later(1, function()
        if not AH.IsOpen() then return end
        -- (26.53.36: what you'd post, worked out some rows a frame first: AH.PostIds takes that list.)
        local P = ns.posting
        P.Spread(function(list, skipped, unpriced)
            if AH.IsOpen() then P.With(list, skipped, unpriced, AH.Begin) end
        end)
    end)
end
-- Is there anything to read at this visit?
function AH.AnyDue(now)
    if classic() then return true end
    return #AH.DueItems(AH:WantedAll(), now or time()) > 0 or ns.wholeList.Wanted(now)
end
-- The visit's read, a second after the window opened.
function AH.Begin()
    if AH.cancelled or not AH.AnyDue() then
        -- (Nothing to wait for: your own auctions' read and anything else waiting go now.)
        if not AH.cancelled then AH.NothingDue() end
        AH.scan = nil
        startChain()
        return
    end
    local ok, err = pcall(AH.Scan, AH)
    if not ok then AH.Note("the read failed to start: " .. tostring(err)) end
    if not ok or (AH.scan and AH.scan.starting) then AH.scan, AH.paused = nil, false end   -- (a house Flow can't read: no bar)
end
-- (26.53.36) Every price is a few minutes old at most: one line, and no bar.
function AH.NothingDue()
    ns:Print(string.format("prices are up to date: all you carry was looked up here in the last %d min.", AH.FRESH / 60))
    AH.Note(string.format("no scan: everything was seen in the last %d min; the whole list again in %d min", AH.FRESH / 60, ns.wholeList.Minutes()))
end
-- (26.52.9) Read prices now (the Read prices button, /flow ah scan): all of them; a paused read goes on.
-- -> true, or false and why
function AH.ScanNow()
    if not AH.IsOpen() then return false, "open an auction house first" end
    if AH.paused then return AH.Resume() end
    if AH.Scanning() then return false, "Flow is reading prices already: see the bar" end
    AH.cancelled = false
    AH.Buy("scan", "read now: you asked")
    local ok, err = pcall(AH.Scan, AH, true)
    if not ok then return false, tostring(err) end
    return true
end
-- (0.35.930) As you log out or reload, the history loaded this session is packed again (AH.PackAll).
ns:On("PLAYER_LOGOUT", function()
    pcall(ns.wholeList.Saving)
    pcall(AH.KeepRest)
    if AH.root then pcall(AH.PackAll, AH.root) end
end)
ns:On("AUCTION_HOUSE_CLOSED", function() open = false; AH.Left() end)
function AH.Left()
    -- (0.35.653) Walked away in the middle of reading every listing: what was read is kept, and its place (WholeList.lua).
    pcall(ns.wholeList.Closed)
    AH.scan = nil
    local left = #queue + #AH.parked
    local okR, err = pcall(AH.Reset)   -- (26.53.111: whatever goes wrong in it, the house is put back; said after)
    pcall(AH.EndVisit, time(), left)
    -- (0.35.921) Away from a neutral house: your own faction's prices again. (26.53.111: what the game still says of the one
    -- you left is filed there, AH.AsRead.)
    AH.leftHouse = AH.house
    if AH.house then
        AH.house = nil
        if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    end
    pcall(ns.houseCheck.Left)
    if not okR then error(err, 0) end
end
ns:On("AUCTION_ITEM_LIST_UPDATE", function()
    if not open or not classic() then return end
    pcall(readPage)   -- your own browsing counts too
    if pending then
        pending = nil
        C_Timer.After(0.3, step)
    end
end)

-------------------------------------------------------------------------------
-- Tooltips
-------------------------------------------------------------------------------

-- Pure: "12 min ago", "3 h ago", "2 days ago".
function AH.Ago(seconds)
    local ago = math.max(0, seconds or 0)
    return ago < 3600 and string.format("%d min ago", math.floor(ago / 60))
        or ago < 86400 and string.format("%d h ago", math.floor(ago / 3600))
        or (math.floor(ago / 86400) == 1 and "1 day ago")   -- (0.35.645: not "1 days ago")
        or string.format("%d days ago", math.floor(ago / 86400))
end
-- (0.35.647) Pure: the "Auction Price" line, worded and shown as the game's own "Sell Price" above it
-- so the two compare at a glance: what the stack under the mouse fetches, in coins; then, in brackets,
-- each one's price and (with more than this stack in your bags) what all in your bags fetch, and your
-- bank's while it's open. "Instead of like 4.95 silver ... the actual sell price where it has the silver
-- and the copper and the gold icons ... in the parentheses ... how much each ... total value in bags".
--   price: copper each; stack: how many under the mouse (nil: not a bag slot); bags, bank: how many you
--   have; atBank: the bank is open; icons(copper) -> coins text
-- (0.35.652: "Auction:" (the word price dropped, "a little clearer"); the stack and each one's price; what
-- all you have fetches is under Ctrl, AH.AllLine: "I don't think we should show the total number unless
-- control is being held".)
AH.COIN_SIZE = 14
-- Money on a tooltip: the game's coins, everywhere beside the price above (26.53.24: "where it says to buy from a vendor,
-- it would be nice if that used the actual coin symbols like we do for auction").
function AH.Icons(copper) return ns.MoneyIcons(copper, AH.COIN_SIZE) end
-- (26.53.111) With the house it's the price at: "We want to keep it simple and just really short, but we want it to be clear
-- what it is." house: "Horde", "Alliance" or "Neutral".
function AH.PriceLine(price, stack, icons, house)
    if not price then return nil end
    stack = math.max(1, tonumber(stack) or 1)
    return (house and ("Auction (" .. house .. "): ") or "Auction: ") .. icons(price * stack) .. (stack > 1 and (" (" .. icons(price) .. " each)") or "")
end
-- (0.35.652) Pure: the Ctrl line: all you have, in your bags and your bank, and together. nil: only what
-- you're pointing at.
function AH.AllLine(price, stack, bags, bank, icons, house)
    if not price then return nil end
    stack, bags, bank = math.max(1, tonumber(stack) or 1), tonumber(bags) or 0, tonumber(bank) or 0
    if bags + bank <= stack then return nil end
    local parts = {}
    if bags > 0 then parts[#parts + 1] = string.format("%d in your bags %s", bags, icons(price * bags)) end
    if bank > 0 then parts[#parts + 1] = string.format("%d in your bank %s", bank, icons(price * bank)) end
    if bags > 0 and bank > 0 then parts[#parts + 1] = string.format("%d in all %s", bags + bank, icons(price * (bags + bank))) end
    return "  All you have" .. (house and (" (" .. house .. ")") or "") .. ": " .. table.concat(parts, "; ")
end
-- (0.35.598) Pure: the auction house lines of an item's tooltip: the price now, then, while you hold Ctrl, the range and
-- averages of every look Flow has had, how it moved, what a vendor pays against it, and how to see the chart.
-- (26.53.111) Of both houses, each line saying which it's about. A price line each, your own side's first (it alone shows
-- without Ctrl, and the neutral one's beside it in a town that has one); when each was seen; the rest of what Flow knows
-- for your own side's, and for the neutral one in its town or when that's the only price there is.
--   houses: { { house, price, at, points (its looks, oldest first), entry } }, your own side's first
--   o: { now = time(), town (in a neutral town), full (Ctrl), stack, bags, bank, vendor (copper a vendor pays), coin(copper) -> text,
--        stats(points), avgLine(points, now, coin), change(x) (PriceChart.lua's), chart (Alt + click opens it here: PC.WorksOn) }
-- -> the lines, how many of them stand on top
function AH.TipLines(houses, o)
    local out, main = {}, houses and houses[1]
    if not main then return out, 0 end
    local coin, now = o.coin, o.now or 0
    for i, h in ipairs(houses) do out[i] = AH.PriceLine(h.price, o.stack, coin, h.house) end
    local all = AH.AllLine(main.price, o.stack, o.bags, o.bank, coin, main.house)
    if all then out[#out + 1] = all end
    for _, h in ipairs(houses) do
        local function add(text) out[#out + 1] = "  " .. h.house .. ": " .. text end
        add("seen " .. AH.Ago(now - (h.at or now)))
        if h == main or o.town then
            local s = h.points and #h.points > 1 and o.stats and o.stats(h.points) or nil
            if s then
                add(string.format("%d looks, lowest %s, highest %s, average %s%s", s.looks, coin(s.low), coin(s.high),
                    coin(math.floor(s.avg + 0.5)), s.change and o.change and (", " .. o.change(s.change) .. " since the first") or ""))
                local avg = o.avgLine and o.avgLine(h.points, now, coin)
                if avg then add((avg:gsub("^Average:", "average"))) end
            end
            -- (0.35.667) How many were listed at the last whole read.
            local sup = AH.SupplyLine(h.entry, now)
            if sup then add(sup) end
        end
    end
    local vendor = o.vendor
    if vendor and vendor > 0 then
        local times = main.price / vendor
        out[#out + 1] = string.format("  A vendor pays %s%s", coin(vendor),
            times >= 1.5 and string.format(" (the %s auction house %.0fx that)", main.house, times)
                or times < 1 and (": more than the " .. main.house .. " auction house") or "")
    end
    if o.chart then out[#out + 1] = "  Alt + click it for its price chart (Flow Prices)" end
    return out, (o.town or o.full) and #houses or main.house ~= "Neutral" and 1 or 0
end
-- Both houses' prices of an item, your own side's first; a house with none isn't there. load: ask for the history now.
function AH.TipHouses(id, load)
    local out, PC = {}, ns.priceChart
    for _, neutral in ipairs({ false, true }) do
        local price, at = AH:PriceAt(id, neutral)
        if price then
            local e = AH.EntryAt(id, neutral, load)
            out[#out + 1] = { house = neutral and "Neutral" or ns.houseFees.Own(), price = price, at = at, entry = e,
                points = PC and PC.Points and PC.Points(e) or nil }
        end
    end
    return out
end
local function addLines(tt, id)
    -- (0.35.772) The history only when it's loaded, or with Ctrl held (out of a fight): a tooltip never loads it otherwise.
    local houses = AH.TipHouses(id, ns.hands.Ctrl() and not (InCombatLockdown and InCombatLockdown()))
    if #houses == 0 then return end
    local PC = ns.priceChart
    local vendor
    if ns.api and ns.api.ItemInfo then
        local ok, name, _, _, _, _, _, _, _, _, _, sell = pcall(ns.api.ItemInfo, id)
        if ok and name then vendor = tonumber(sell) end
    end
    -- (0.35.645) The stack under the mouse (a bag slot), all you carry, and your bank's while it's open.
    local stack
    local real = tt.flowReal or tt
    local okO, owner = pcall(function() return real.GetOwner and real:GetOwner() end)
    if okO and owner and owner.GetBagID and owner.GetID and C_Container and C_Container.GetContainerItemInfo then
        local okI, info = pcall(function() return C_Container.GetContainerItemInfo(owner:GetBagID(), owner:GetID()) end)
        if okI and type(info) == "table" and info.itemID == id then stack = info.stackCount end
    end
    local bags, bank = 0, 0
    if ns.haveCount and ns.haveCount.Counts then
        local okC, b1, b2 = pcall(ns.haveCount.Counts, id)
        if okC then bags, bank = b1 or 0, b2 or 0 end
    end
    -- (0.35.652: coins the size of the game's own Sell Price line's, about.)
    local icons = AH.Icons
    local okC, chart = pcall(function() return PC and PC.WorksOn(owner, id) end)
    local lines, top = AH.TipLines(houses, { now = time(), town = AH.InNeutralTown(), full = tt.flowFull, stack = stack, bags = bags, bank = bank,
        vendor = vendor, coin = icons, stats = PC and PC.Stats, avgLine = PC and PC.AvgLine, change = PC and PC.ChangeText, chart = okC and okO and chart })
    for i, l in ipairs(lines) do
        if i <= #houses then tt:AddLine(l, 1, 1, 1) else tt:AddLine(l, 0.75, 0.7, 0.55) end   -- (0.35.647: white, as the game's Sell Price)
    end
    tt.flowTop = top   -- (ItemTip.lua: so many of its lines stand on top)
    -- (0.35.666) Your own trades of it, under Ctrl (Ledger.lua L.ItemStats): bought, sold, posted, cost.
    local L = ns.ledger
    local name = ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id)
    if L and L.ItemStats and name then
        local okS, st = pcall(L.ItemStats, ns.db.ledger and ns.db.ledger.entries, name)
        for _, l in ipairs(okS and L.StatsLines(st, icons) or {}) do tt:AddLine("  " .. l, 0.6, 0.85, 1) end
    end
end
-- (0.35.598) A part of Flow's item tooltip (ItemTip.lua), not a hook of its own.
-- (0.35.647: its first line on top, right under the game's Sell Price, before Flow's rule: "now they're really
-- close and we can compare them, like sell price versus auction price". 26.53.111: both houses' where both show, tt.flowTop.)
ns:Register("itemTipPart", "auction", { order = 50, top = true, write = function(tt, _, id) if id then addLines(tt, id) end end })

-------------------------------------------------------------------------------

ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    saved.ah.watch = saved.ah.watch or {}
    saved.ah.lastScan = nil   -- (one timer for all, until 26.53.36)
end)
-- (0.35.772) The history still in FlowDB (from before, or a session without the FlowPrices add-on) moves
-- into it once, a few seconds after login and out of a fight: that session reads and writes it all once,
-- the reloads after it don't. Until then the latest prices come from it too.
ns:On("PLAYER_LOGIN", function()
    local old = ns.db.ah.prices
    if not (type(old) == "table" and next(old)) then return end
    -- (Right away, the latest prices from it, so bag icons and the Flow Seller have them meanwhile.)
    local here = old[realmKey()]
    if type(here) == "table" then
        local l = latest()
        for id, e in pairs(here) do
            if type(e) == "table" and e.price and l.p[id] == nil then l.p[id], l.t[id] = e.price, e.at end
        end
        knownCount[realmKey()] = nil
    end
    local function go()
        if InCombatLockdown and InCombatLockdown() then C_Timer.After(5, go) return end
        local ok, h = pcall(AH.LoadHistory, "moving the price history out of Flow's saved data")
        if ok and h and ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate("prices") end
    end
    ns.startUp.Queue("the price history moved", "advice", go, 6, { calm = true })
end)

ns.commands.ah = function(arg)
    arg = arg or ""
    local cmd, rest = arg:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "watch" then
        -- "<item> [price]": the price is the last word when it reads as money.
        local item, money = rest:match("^(.-)%s+(%S+)$")
        local max = AH.ParseMoney(money)
        if not max then item = rest end
        local id = itemId(item)
        if not id then ns:Print("couldn't find that item: shift-click it into the chat line, or use its name once you've seen it") return end
        local name = (ns.api.ItemInfo or GetItemInfo)(id) or item
        ns.db.ah.watch[id] = { name = name, max = max }
        ns:Print(string.format("watching %s%s", name, max and (" at or under " .. AH.Money(max)) or ""))
    elseif cmd == "unwatch" then
        local id = itemId(rest)
        if id and ns.db.ah.watch[id] then ns.db.ah.watch[id] = nil; ns:Print("stopped watching it") else ns:Print("not on your watch list") end
    elseif cmd == "scan" then
        local ok, why = AH.ScanNow()
        ns:Print(ok and "reading prices now: your bags first (the bar shows how far)" or why)
    else
        ns:Print("auction house watch list:")
        local any = false
        for id, w in pairs(ns.db.ah.watch) do
            any = true
            local price = AH:Price(id)
            print(string.format("  %s%s  last seen: %s", w.name or id, w.max and (" (under " .. AH.Money(w.max) .. ")") or "",
                price and AH.Money(price) or "not yet"))
        end
        if not any then print("  (empty)") end
        print("  /flow ah watch <item> [gold] | unwatch <item> | scan")
    end
end

-------------------------------------------------------------------------------
-- (0.35.653) How far Flow's reading is, on a bar above the auction house. "When I get to an AH it is
-- not clear a scan has started ... make it clear it is safe to walk away whenever, we can resume scan
-- later or work with partial data, but if they care they should wait until done."
-------------------------------------------------------------------------------
-- (0.35.663) It showed only the whole house's reading ("after it's done scanning ... that progress bar should
-- probably go away"). (26.52.9) Now it shows the whole read from the moment the window opens, in two parts in their
-- own colours: what in your bags you'd post (read first; once it's full, Flow Auctions' Post buttons are all live)
-- and the market (the rest of your bags, the watch list, then every auction when that's due). Words: AH.BarWords;
-- parts: AH.BarParts. It goes once all is read, as before ("can we make it fade away").
-- (26.52.23) It no longer says it is safe to walk away, as the player asked; it still is: what's read is kept.
-- Pure (0.35.658): the bar's width and lines. It starts AH.BAR_LEFT in from the window's left (past
-- the portrait) and stays within AH.BAR_SHARE of the window's width (the Flow Auctions tab is at the
-- right end); words wider than that wrap. hostW, textW: pixels; share: of the window's width (nil: AH.BAR_SHARE).
-- (26.53.36) btnW: what its buttons take of the right end (nil: none), never under the words; as many lines as the words
-- need in what's left.
-- -> width, lines
AH.BAR_LEFT, AH.BAR_SHARE, AH.BAR_MIN = 80, 0.62, 200
AH.BAR_BTN, AH.BAR_BTNS = 16, 44   -- a button's size; what the two take
function AH.BarPlace(hostW, textW, share, btnW)
    local room = math.max(AH.BAR_MIN, (hostW or 0) * (share or AH.BAR_SHARE))
    local want = (textW or 0) + 24 + (btnW or 0)
    if want <= room then return math.max(AH.BAR_MIN, want), 1 end
    -- (A tenth more: words don't break where a line ends.)
    return room, math.max(2, math.ceil((textW or 0) * 1.1 / (room - 24 - (btnW or 0))))
end
local bar, doneAt
-- (0.35.666) In Flow's own style ("make it match our style with the yellow on the left"): the title bar's
-- dark bar and orange accent down the left edge (ns.theme), the reading's share filling behind the words.
-- (26.52.9) The bags' part in green, the market's in the orange; a thin line where the one ends.
AH.BAR_FADE = 1.5   -- seconds to fade out once the whole house is read ("can we make it fade away")
AH.BAR_BAGS = { 0.30, 0.85, 0.45 }   -- the bags' part (what you'd post)
local function makeBar()
    local f = CreateFrame("Frame", "FlowAuctionReadBar", UIParent)
    f:SetSize(520, 22)
    f:SetFrameStrata("HIGH")
    local T = ns.theme or {}
    local b = T.BAR or { 0.11, 0.09, 0.06, 0.92 }
    local o = T.arrow or { 0.9, 0.62, 0 }
    local g = AH.BAR_BAGS
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); f.bg:SetColorTexture(b[1], b[2], b[3], b[4])
    -- The bags' part: its whole span faintly, what's read of it brighter.
    f.bagsSpan = f:CreateTexture(nil, "BORDER"); f.bagsSpan:SetPoint("TOPLEFT", 4, 0); f.bagsSpan:SetPoint("BOTTOMLEFT", 4, 0)
    f.bagsSpan:SetColorTexture(g[1], g[2], g[3], 0.10)
    f.bags = f:CreateTexture(nil, "ARTWORK"); f.bags:SetPoint("TOPLEFT", 4, 0); f.bags:SetPoint("BOTTOMLEFT", 4, 0)
    f.bags:SetColorTexture(g[1], g[2], g[3], 0.40)
    f.fill = f:CreateTexture(nil, "ARTWORK")
    f.fill:SetColorTexture(o[1], o[2], o[3], 0.30)
    f.edge = f:CreateTexture(nil, "OVERLAY"); f.edge:SetWidth(1)
    f.edge:SetColorTexture(1, 1, 1, 0.45)
    f.accent = f:CreateTexture(nil, "OVERLAY"); f.accent:SetPoint("TOPLEFT"); f.accent:SetPoint("BOTTOMLEFT"); f.accent:SetWidth(4)
    f.accent:SetColorTexture(o[1], o[2], o[3], 1)
    -- (26.53.36) Pause (go on, while it's paused) and X at its right end.
    local function button(x, click, tip)
        local btn = CreateFrame("Button", nil, f)
        btn:SetSize(AH.BAR_BTN, AH.BAR_BTN)
        btn:SetPoint("RIGHT", x, 0)
        btn.glow = btn:CreateTexture(nil, "HIGHLIGHT"); btn.glow:SetAllPoints(); btn.glow:SetColorTexture(1, 1, 1, 0.18)
        btn:SetScript("OnClick", click)
        ns.TipOnHover(btn, tip)
        return btn
    end
    f.stop = button(-4, function() AH.Cancel() end, { "Stop reading prices for this visit" })
    f.stop.icon = f.stop:CreateTexture(nil, "ARTWORK"); f.stop.icon:SetAllPoints()
    f.stop.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    f.pause = button(-24, function(self)
        if AH.paused then AH.Resume() else AH.Pause() end
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end   -- (its tip says the other now)
    end, function() return { AH.paused and "Go on reading prices" or "Pause reading prices" } end)
    f.pause.bars = {}
    for i = 1, 2 do
        local t = f.pause:CreateTexture(nil, "ARTWORK"); t:SetSize(3, 10); t:SetPoint("CENTER", i == 1 and -3 or 3, 0)
        t:SetColorTexture(1, 0.82, 0, 1)
        f.pause.bars[i] = t
    end
    f.pause.go = f.pause:CreateTexture(nil, "ARTWORK"); f.pause.go:SetPoint("CENTER"); f.pause.go:SetSize(22, 22)
    f.pause.go:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.text:SetPoint("LEFT", 10, 0)
    f.text:SetJustifyH("CENTER"); f.text:SetWordWrap(true)
    f:Hide()
    return f
end
-- Pure: the bar's alpha `since` seconds after the reading finished (1 until AH.BAR_SHOW_DONE, then fading).
AH.BAR_SHOW_DONE = 3
function AH.BarAlpha(since)
    since = tonumber(since) or 0
    if since <= AH.BAR_SHOW_DONE then return 1 end
    return math.max(0, 1 - (since - AH.BAR_SHOW_DONE) / AH.BAR_FADE)
end
-- Where the bar goes: over Flow Auctions while it's open (its whole width), else over the game's auction window
-- (past its portrait). -> the frame, its left inset, its share of the width; nil: neither is on screen
function AH.BarHost()
    local H = ns.auctionHub
    local hub = H and H._Frame and H._Frame()
    if hub and hub:IsShown() then return hub, 0, 1 end
    local game = _G.AuctionHouseFrame
    if game and game:IsShown() then return game, AH.BAR_LEFT, AH.BAR_SHARE end
    return nil
end
-- Lays the two parts out on a bar `w` wide. parts: AH.BarParts's.
local function paint(w, parts)
    local inner = math.max(1, w - 4)
    local bagsW = inner * (parts and parts.bagsW or 0)
    local function width(tex, px)
        if px >= 1 then tex:SetWidth(px); tex:Show() else tex:Hide() end
    end
    width(bar.bagsSpan, bagsW)
    width(bar.bags, bagsW * (parts and parts.bags or 0))
    bar.fill:ClearAllPoints()
    bar.fill:SetPoint("TOPLEFT", 4 + bagsW, 0); bar.fill:SetPoint("BOTTOMLEFT", 4 + bagsW, 0)
    width(bar.fill, (inner - bagsW) * (parts and parts.market or 0))
    bar.edge:ClearAllPoints()
    bar.edge:SetPoint("TOPLEFT", 4 + bagsW, 0); bar.edge:SetPoint("BOTTOMLEFT", 4 + bagsW, 0)
    bar.edge:SetShown(bagsW >= 1 and bagsW < inner - 1)
end
function AH.UpdateBar()
    local host, left, share = AH.BarHost()
    local s = AH.scan
    if AH.paused and AH.ScanDone(s) then AH.paused = false end   -- (what was left came in meanwhile)
    local i, n = ns.wholeList.Progress()
    local text = AH.BarWords(s, i, n, AH.paused)
    if not (AH.IsOpen() and host) then if bar then bar:Hide() end return end
    bar = bar or makeBar()
    if not text then
        if bar:IsShown() and not doneAt then doneAt = GetTime() end
        local a = doneAt and AH.BarAlpha(GetTime() - doneAt) or 0
        if a > 0 and s then
            bar.text:SetText(s.full == "none" and "The game didn't send every auction. The rest is read." or "Flow has read every price it set out to.")
            bar.pause:Hide(); bar.stop:Hide()
            paint(bar:GetWidth(), { bagsW = (AH.BarParts(s, i, n) or {}).bagsW or 0, bags = 1, market = 1 })
            bar:SetAlpha(a)
            return
        end
        bar:Hide()
        bar:SetAlpha(1)
        return
    end
    doneAt = nil
    bar:SetAlpha(1)
    bar.text:SetText(text)
    -- (0.35.658) "The loading bar overlaps stuff": centred over the window, its words ran wider than
    -- the bar, over the game's portrait on the left and the Flow Auctions tab on the right. Now it
    -- starts past the portrait, is as wide as its words, and wraps into two lines rather than reach
    -- the tab (AH.BarPlace). (26.52.9: over Flow Auctions, as wide as it.)
    local okW, hostW = pcall(host.GetWidth, host)
    local okT, textW = pcall(bar.text.GetUnboundedStringWidth or bar.text.GetStringWidth, bar.text)   -- (unwrapped)
    local w, lines = AH.BarPlace(okW and hostW or 0, okT and textW or 0, share, AH.BAR_BTNS)
    if share == 1 and okW and hostW then w = math.max(w, hostW) end
    bar:SetSize(w, 10 + 12 * lines)
    bar.text:SetWidth(w - 14 - AH.BAR_BTNS)   -- (10 in from the left; its buttons from there on)
    bar.pause:Show(); bar.stop:Show()
    for _, t in ipairs(bar.pause.bars) do t:SetShown(not AH.paused) end
    bar.pause.go:SetShown(AH.paused)
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", host, "TOPLEFT", left, 4)
    paint(w, AH.BarParts(s, i, n))
    bar:Show()
end
function AH._Bar() return bar end   -- (tests)
-- (26.52.9) Is the bar on screen? (the problem check below, and the self-tests)
function AH.BarShown()
    if not (bar and bar:IsShown()) then return false end
    local okA, a = pcall(bar.GetAlpha, bar)
    local okT, top = pcall(bar.GetTop, bar)
    return (okA and (a or 0) > 0) and (okT and top ~= nil) or false
end
-- (26.52.9) A read that started without its bar on screen is a problem (kind "auction"): the player at the 23 Dec
-- visit saw none. Checked AH.BAR_CHECK seconds after the read starts, while it still runs.
AH.BAR_CHECK = 2
-- Pure: the problem's words, or nil. scanning: a read is under way; shown: the bar is on screen; hostShown: a
-- window it goes on is open (none: nothing to put it on, not a fault of the bar's).
function AH.BarMissing(scanning, shown, hostShown)
    if scanning and hostShown and not shown then return "a price read started, but its bar wasn't on screen" end
    return nil
end
function AH.CheckBarSoon()
    if not (C_Timer and C_Timer.After) then return end
    ns.perf.Later(AH.BAR_CHECK, function()
        if not open then return end
        pcall(AH.UpdateBar)
        local words = AH.BarMissing(AH.Scanning(), AH.BarShown(), AH.BarHost() ~= nil)
        if words then
            AH.Buy("scan", "problem: " .. words)
            local BL = ns.buyLog
            if BL and BL.Problem then BL.Problem("scan bar", words) end
        end
    end)
end
do
    local d = CreateFrame("Frame")
    ns.perf.SetOnUpdate(d, function()
        if open or (bar and bar:IsShown()) then
            if open then pcall(ns.wholeList.Tick) end
            pcall(AH.UpdateBar)
            local P = ns.posting   -- (26.52.9: Flow Auctions' Read prices button follows the read)
            if P and P.PaintRead then pcall(P.PaintRead) end
            if P and P.AgeCheck then pcall(P.AgeCheck) end   -- (26.53.36: a price shown as ready goes stale in front of you)
        end
    end, 0.25)
end
