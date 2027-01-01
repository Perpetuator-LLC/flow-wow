-------------------------------------------------------------------------------
-- Flow - Items/NeutralHouse.lua
-- Whose auction house is this? A neutral one outside the goblin towns (26.53.136).
--
-- On 31 Dec 2026 the manual bought for 48.9s in Thunder Bluff stood at 1.95g in Flow's Horde prices. In between, the
-- auctioneer at the camp by the Crossroads had been open: its whole list, 43,185 listings (Thunder Bluff had 300,081 twenty
-- minutes before), was kept as the Horde's own. The game says the side of every auctioneer of your own ("Horde", 23 visits
-- out of 23, in three cities) and nothing for a neutral one; Flow then went by the zone, and knew only the three goblin towns.
--
-- Now an auctioneer who is there and has no side of theirs is a neutral one, wherever they stand, and the place is
-- remembered (ns.db.ah.camps), so that the route, the tooltip and the prices know it from afar. A house whose auctioneer
-- once said your side is never taken for one: should the game be late with its answer, it's still yours.
--
-- And once, the prices read at the camp by then are put where they belong (NH.PutRight): the Horde's go back to the look
-- before, out of the price history, and the camp's go to the neutral house's.
-------------------------------------------------------------------------------

local _, ns = ...
local NH = {}
ns.neutralHouse = NH

NH.CAMPS = { { map = 1413, x = 0.4992, y = 0.2946 } }   -- the camp by the Crossroads
NH.SPOT_YARDS = 100    -- an auctioneer this near a camp's is that one (they take turns with a banker there)
NH.VISIT = 300         -- seconds after a window opened that a price read belongs to it: nobody gets to their own house sooner

ns:OnLoad(function(saved)
    saved.ah = saved.ah or {}
    saved.ah.camps = saved.ah.camps or {}      -- { { map, x, y } }: neutral houses seen outside the goblin towns
    saved.ah.sided = saved.ah.sided or {}      -- { ["Horde:1456"] = true }: maps where an auctioneer said that side
end)

-- Is a spot ({ map, x, y }, or with wx, wy) within `yards` of a camp's auctioneer?
function NH.Near(p, yards)
    if not (p and p.map and (p.wx or p.x)) then return false end
    local N = ns.nav
    for _, list in ipairs({ NH.CAMPS, ns.db.ah.camps or {} }) do
        for _, c in ipairs(list) do
            if p.map == c.map or N.ZoneOf(p.map) == c.map then
                local cont, wx, wy = N:ToWorld(c.map, c.x, c.y)
                local pc, px, py = p.cont, p.wx, p.wy
                if not px then pc, px, py = N:ToWorld(p.map, p.x, p.y) end
                if wx and px and cont == pc and (wx - px) ^ 2 + (wy - py) ^ 2 <= yards ^ 2 then return true end
            end
        end
    end
    return false
end

-- Has an auctioneer on one of these maps said they're of your side?
function NH.Sided(maps, faction)
    for _, m in ipairs(maps or {}) do if (ns.db.ah.sided or {})[faction .. ":" .. m] then return true end end
    return false
end
-- What a visit told: said: the auctioneer's side as the game gave it; house: what it came to; me: where you stand.
function NH.Note(house, said, maps, faction, me)
    if said == faction and maps[1] then ns.db.ah.sided[faction .. ":" .. maps[1]] = true end
    if house == "Neutral" and me and me.x and not ns.auction.NeutralSpot(me) then
        table.insert(ns.db.ah.camps, { map = me.map, x = me.x, y = me.y })
    end
end

-------------------------------------------------------------------------------
-- The prices read there before Flow knew
-------------------------------------------------------------------------------
-- Pure: a list of { at, value, at, value, ... } in two: what stays, and what hit(at) takes out.
function NH.Split(h, hit)
    local stay, go = {}, {}
    for i = 1, #(h or {}) - 1, 2 do
        local to = hit(h[i]) and go or stay
        to[#to + 1], to[#to + 2] = h[i], h[i + 1]
    end
    return stay, go
end
-- Pure: takes what hit(at) says out of an item's entry (Auction.lua: price, at, h, f, qty ...). -> the entry (nil: nothing
-- left of it), what was taken out as an entry of its own (nil: nothing)
function NH.TakeOut(e, hit)
    local out
    for _, k in ipairs({ "h", "f" }) do
        local stay, go = NH.Split(e[k], hit)
        if #go > 0 then out = out or {}; out[k] = go; e[k] = stay end
    end
    if e.at and hit(e.at) then
        out = out or {}
        out.price, out.at = e.price, e.at
        local h = e.h or {}
        e.at, e.price = h[#h - 1], h[#h]
    end
    if e.qtyAt and hit(e.qtyAt) then
        out = out or {}
        out.qty, out.auctions, out.qtyAt = e.qty, e.auctions, e.qtyAt
        e.qty, e.auctions, e.qtyAt = e.qtyPrev, e.auctionsPrev, e.qtyPrevAt
    end
    if e.qtyPrevAt and hit(e.qtyPrevAt) or e.qtyPrevAt and e.qtyPrevAt == e.qtyAt then e.qtyPrev, e.auctionsPrev, e.qtyPrevAt = nil, nil, nil end
    if e.qtyAt and hit(e.qtyAt) then e.qty, e.auctions, e.qtyAt = nil, nil, nil end
    return e.price and e or nil, out
end
-- Pure: was a price read at one of these openings? times: when a window opened there.
function NH.During(times, secs)
    return function(at)
        for _, t in ipairs(times) do if at >= t - 2 and at <= t + secs then return true end end
        return false
    end
end

-- own, there: { list = { p, t, n } (the latest prices), hist = { [id] = entry } } of the two houses; breathe: between items.
-- -> how many items' prices were moved
function NH.Move(own, there, hit, breathe)
    local AH, ids, n = ns.auction, {}, 0
    for id, at in pairs(own.list.t) do if hit(at) then ids[#ids + 1] = id end end
    for _, id in ipairs(ids) do
        breathe()
        -- (Looked at again: a price may have come in while this was going on.)
        local price, at = own.list.p[id], own.list.t[id]
        local e = own.hist[id]
        local out
        if e then
            e, out = NH.TakeOut(e, hit)
            own.hist[id] = e
            if out then there.hist[id] = AH.MergeEntry(there.hist[id], out) end
        end
        if at and hit(at) then
            own.list.p[id], own.list.t[id] = e and e.price, e and e.at
            if not there.list.t[id] or there.list.t[id] < at then there.list.p[id], there.list.t[id] = price, at end
            n = n + 1
        end
    end
    for id, at in pairs(own.list.n or {}) do if type(at) == "number" and hit(at) then own.list.n[id] = nil end end
    return n
end

-- (26.53.173: HouseCheck.lua's too.) The prices hit(at) says, from one house's to another's, some a frame. from, to: realm keys.
-- done(how many were moved; nil: the history can't be had now)
function NH.Shift(from, to, hit, job, done)
    local AH = ns.auction
    ns.perf.Spread(job, function(breathe)
        AH.At(nil, AH.LoadHistory, job)
        local root, now = AH.root, ns.db.ah.now
        if not (root and now) then return nil end
        local function part(key)
            root[key] = root[key] or {}
            now[key] = now[key] or { p = {}, t = {}, n = {} }
            return { list = now[key], hist = root[key] }
        end
        return NH.Move(part(from), part(to), hit, breathe)
    end, function(ok, n)
        n = ok and n or nil
        if n then ns.disposition:Invalidate("prices") end
        done(n)
    end)
end

-- Once, after a login: the camp's visits are known from what opened there (ServiceSwap.lua).
function NH.Times()
    local out = {}
    for _, c in ipairs(NH.CAMPS) do
        for _, e in ipairs(ns.serviceSwap.LogNear(ns.db.serviceLog, c.map, c.x, c.y)) do
            if e.s == "auction" and e.t then out[#out + 1] = e.t end
        end
    end
    return out
end
function NH.PutRight()
    local AH = ns.auction
    local _, _, home = AH.RealmKey()
    ns.db.ah.campRight = ns.db.ah.campRight or {}
    if ns.db.ah.campRight[home] then return end
    local times, now = NH.Times(), ns.db.ah.now or {}
    local list, any = now[home], false
    local hit = NH.During(times, NH.VISIT)
    if #times > 0 and list then for _, at in pairs(list.t) do if hit(at) then any = true break end end end
    if not any then ns.db.ah.campRight[home] = true return end
    if AH.IsOpen() then return end   -- (next time: not while prices are coming in)
    NH.Shift(home, (home:gsub("%-[^%-]*$", "-Neutral")), hit, "the camp's prices put right", function(n)
        if not n then return end
        ns.db.ah.campRight[home] = true
        ns:Log("ah", string.format("%d price(s) read at the neutral house by the Crossroads were kept as your own side's: moved", n))
    end)
end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then ns.startUp.Queue("the camp's prices put right", "rest", NH.PutRight, 40) end
end)
