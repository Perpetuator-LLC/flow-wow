-------------------------------------------------------------------------------
-- Flow - Nav/BuyWhere.lua
-- A thing to buy is bought where your route goes, never the other way round (26.53.198).
--
-- In Gadgetzan, Artisan Cooking just learned, the next thing was "Buy 15 Tender Wolf Meat at the auction house": in Thunder Bluff,
-- while the route was to hand in there, take the hearthstone to Grom'gol and fly to Hammerfall. A buying step had every auctioneer
-- of the continent as its place, and the nearest one pulled you there.
--
-- What to buy, and whether a vendor or the auction house, is BuyWays.lua's. Where, for each step that buys for a profession, is here,
-- once the route's other steps are known (Nav.lua N:Collect, WH.Apply):
--   * the route as it was planned last, without what's bought and what waits for it, is followed to its end, over the sea too. The
--     house or vendor it passes is the step's place (ShopAhead.lua SA.Place): no more than SA.SECS out of the way, SA.MUST_SECS
--     for a profession professions mode raises;
--   * it passes none: the step waits, and so does what needs it. It says so, and where the nearest one is;
--   * nothing else is left to do, you put it first yourself, or you're on your way to it: a step like any other, as before.
-- With your professions beside the route (an arrow or pointer of their own), that pointer doesn't go there before the route does.
-- Everything that lists the step (Flow Router, the professions' tab, Flow Auctions) reads this same step.
-------------------------------------------------------------------------------

local _, ns = ...
local WH = {}
ns.buyWhere = WH

WH.LOOK = 30         -- steps of the route looked at
WH.TOWN = 300        -- yards: the auctioneers this near the chosen one are as good
WH.KEEP = 1000       -- yards another place must save before the place changes
WH.last = {}         -- { { key, text, how = "at" | "waits" | "free", at, place, yards } }: the last look, for the diagnostics
WH.where = {}        -- [key] = the place chosen last
ns:Register("testAside", "where things are bought", { of = function() return WH end, empty = { "last", "where" } })
local NONE = {}
local huge = math.huge

local function copy(g, changes)
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    for k, v in pairs(changes) do c[k] = v end
    return c
end
local function yards(a, b) return a.cont == b.cont and math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) or huge end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- The steps this is about: they buy for a profession. (Out of the mailbox isn't buying.)
function WH.Is(g)
    local f = type(g.buys) == "table" and g.buys
    return f and f.profs ~= nil and g.points ~= nil and not g.mailbox and not g.shop or false
end
-- Those, and all that waits for one of them. -> { [key] = the step, for what buys }, { [key] = true } for both
function WH.Taken(steps)
    local buys, all, any = {}, {}, false
    for _, g in ipairs(steps) do if WH.Is(g) then buys[g.key], all[g.key], any = g, true, true end end
    local changed = any
    while changed do
        changed = false
        for _, g in ipairs(steps) do
            if not all[g.key] then
                for _, d in ipairs(g.deps or NONE) do
                    if all[d] and not (g.softDeps and g.softDeps[d]) then all[g.key], changed = true, true break end
                end
            end
        end
    end
    return buys, all, any
end
-- Is there anything else to go and do? (Not what's only done in passing, nor the travel to something.)
function WH.Busy(steps, taken)
    for _, g in ipairs(steps) do
        if not taken[g.key] and not g.optional and not g.along and not g.anywhere and #(g.points or NONE) > 0 and not ns.errands.Travels(g) then return true end
    end
    return false
end
-- The route without them. plan: the one shown; on: { [key] = true } the steps there are now
function WH.Route(plan, taken, on, leads)
    local out = {}
    for _, e in ipairs(plan or NONE) do
        local g = e.goal
        if g and e.point and e.point.wx and #out < WH.LOOK and not taken[g.key] then
            local to = leads(g)
            if not (to and taken[to]) and (on[g.key] or ns.errands.Travels(g)) then
                -- (A crossing of the first part of the plan says where it lands on the step: Crossings.lua.)
                if g.toCont ~= nil and g.land and g.land.wx and not e.point.lands then e = { goal = g, point = copy(e.point, { lands = g.land }) } end
                out[#out + 1] = e
            end
        end
    end
    return out
end
-- Where the route passes one of `points`. o: { me, far(a, b), most = yards out of the way, was = the place until now }
-- -> its place in the route (#route + 1: after all of it), the spot, the yards; or nil
function WH.Find(route, points, o)
    local need = #route + 1
    local function place(list, most) return ns.shopAhead.Place(route, list, need, o.me, { far = o.far, most = most, keys = NONE }) end
    local at, pt, cost = place(points, o.most)
    if o.was then
        -- (The place stays until another is clearly nearer.)
        for _, p in ipairs(points) do
            if yards(p, o.was) <= 20 then
                local a, q, c = place({ p }, o.most * ns.shopAhead.STAY)
                if a and (not at or c <= cost + WH.KEEP) then return a, q, c end
                break
            end
        end
    end
    return at, pt, cost
end
-- The nearest of them to the route, and after which step
function WH.Nearest(route, points, me)
    local best, d
    for i = 0, #route do
        local a = i == 0 and me or route[i].point
        a = a.lands or a
        for _, p in ipairs(points) do
            local y = yards(a, p)
            if y < huge and (not d or y < d) then best, d = p, y end
        end
    end
    return best
end

-- Words.
local function shopName(g) return g.buys.from == "vendor" and "a vendor of it" or "an auction house" end
function WH.WaitWords(g, place)
    return string.format("it waits until your route passes %s%s", shopName(g), place and (" (the nearest to it is in " .. place .. ")") or "")
end
function WH.LaterWords(g, place, after)
    return string.format("%s%s, when your route is there%s", g.buys.from == "vendor" and "from a vendor" or "at the auction house", place and (" in " .. place) or "",
        after and (": after \"" .. after .. "\"") or "")
end
-- "at the auction house" -> "at the auction house in Undercity"
function WH.Named(text, place)
    if not (place and type(text) == "string") then return text end
    return (text:gsub("at the auction house", function() return "at the auction house in " .. place end, 1))
end

-- steps: those of the route, all holds and cuts behind them. o: { me, plan, far, most(g) -> yards, leads(goal) -> key, free(g) -> a step you put
--   first or are on your way to, houses() -> every auction house of your side (placed), points(g) -> a vendor's (placed), place(pt) -> its
--   zone's name, beside(g) -> its profession has a pointer of its own, was = WH.where }
-- -> the steps, those that wait (blockedBy), the look ({ ... } for WH.last), where = { [key] = pt }
function WH.Plan(steps, o)
    local buys, taken, any = WH.Taken(steps)
    if not any then return steps, {}, {}, {} end
    local on, look, where, swap, held = {}, {}, {}, {}, {}
    for _, g in ipairs(steps) do on[g.key] = true end
    local busy = WH.Busy(steps, taken)
    local route = busy and WH.Route(o.plan, taken, on, o.leads) or NONE
    local found = {}   -- (the auction house is the same for all that's bought there)
    for _, g in ipairs(steps) do
        if buys[g.key] then
            local row = { key = g.key, text = g.text, how = "free" }
            look[#look + 1] = row
            if busy and not o.free(g) then
                local ah = g.buys.from ~= "vendor"
                -- (The neutral house of the town you're in: BuyWays.lua chose it, and you're there.)
                local points = ah and not g.buys.neutral and o.houses() or o.points(g)
                local most = o.most(g)
                local id = ah and not g.buys.neutral and "ah" .. most or g.key
                local f = found[id]
                if not f then
                    f = {}
                    f.at, f.pt, f.cost = WH.Find(route, points, { me = o.me, far = o.far, most = most, was = o.was[g.key] })
                    if not f.at then f.near = WH.Nearest(route, points, o.me) end
                    found[id] = f
                end
                row.at, row.yards = f.at, f.cost
                local before = f.at and f.at > 1 and route[f.at - 1].goal
                local place = (f.pt or f.near) and o.place(f.pt or f.near) or nil
                row.place = place
                if f.at then where[g.key] = f.pt end
                if f.at and not (o.beside(g) and f.at > 1) then
                    row.how = "at"
                    local near = {}
                    for _, p in ipairs(points) do if yards(p, f.pt) <= WH.TOWN then near[#near + 1] = p end end
                    local c = copy(g, { points = near, whereWords = "Your route passes there" .. (before and (": after \"" .. tostring(before.text or before.title) .. "\".") or ".") })
                    c.optional = nil   -- (its way is weighed already)
                    if ah then
                        c.text = WH.Named(g.text, place)
                        local words = g.buys.words
                        c.buys = copy(g.buys, { words = words and function(...) return WH.Named(words(...), place) end or nil })
                    end
                    swap[g.key] = c
                else
                    row.how = "waits"
                    held[#held + 1] = copy(g, { waitsPlace = true,
                        blockedBy = f.at and WH.LaterWords(g, place, before and (before.text or before.title)) or WH.WaitWords(g, place),
                        blockedShort = f.at and place and ("in " .. place .. ", when you're there") or "waits for " .. shopName(g) .. " on the way" })
                    swap[g.key] = false
                end
            end
        end
    end
    local out = {}
    for _, g in ipairs(steps) do
        local s = swap[g.key]
        if s == nil then out[#out + 1] = g elseif s then out[#out + 1] = s end
    end
    return out, held, look, where
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function placed(points)
    local out = {}
    for _, p in ipairs(points or NONE) do
        if p.wx then out[#out + 1] = p
        else
            local cont, wx, wy = ns.nav:ToWorld(p.map, p.x, p.y)
            if wx then out[#out + 1] = { cont = cont, wx = wx, wy = wy, map = p.map, x = p.x, y = p.y, npc = p.npc } end
        end
    end
    return out
end

-- Every auction house of your side, on both continents.
function WH.Houses()
    local out = {}
    for _, p in ipairs(ns.craftPlan.HousePoints(true)) do if not ns.auction.NeutralSpot(p) then out[#out + 1] = p end end
    return placed(out)
end

-- Are you on your way to it: it leads the route (first), a flight or your hearthstone was used for it, or it led when you logged out
function WH.Going(g, first)
    local trip = ns.nav.trip
    return first == g.key or (trip ~= nil and trip.key == g.key) or ns.loginPromise.Pending({ [g.key] = g }) == g.key
end

-- N:Collect, the steps settled. beside(g): is it beside the route? blocked: where those that wait go. -> the steps
function WH.Settle(steps, blocked, beside)
    WH.last = {}
    local N, P, SA, BW, PF = ns.nav, ns.planner, ns.shopAhead, ns.buyWays, ns.profFocus
    local me = N:PlayerPos()
    if not (me and me.wx) or ns.Paused() then return steps end
    local any = false
    for _, g in ipairs(steps) do any = any or WH.Is(g) end
    if not any then return steps end
    local first = N.plan and N.plan[1] and N.plan[1].goal
    local going = first and (P.LeadsTo(first) or first.key)
    local speed, houses = N.TripSpeed(), nil
    local ready, held, look, where = WH.Plan(steps, { me = me, plan = N.plan, was = WH.where,
        leads = P.LeadsTo,
        -- (A long way is flown.)
        far = function(a, b) a = a.lands or a; return a.cont == b.cont and BW.Secs(yards(a, b), speed) * speed or huge end,
        most = function(g)
            for _, p in ipairs(g.buys.profs) do if PF.Picked(p) then return SA.MUST_SECS * speed end end
            return SA.SECS * speed
        end,
        free = function(g) return WH.Going(g, going) or ns.picks.Is(g.key) or ns.picks.At(g.key) ~= nil end,
        houses = function() houses = houses or WH.Houses() return houses end,
        points = function(g) return placed(g.points) end,
        place = function(pt) return ns.mapOverlay.ZoneName(pt) end,
        beside = beside })
    WH.last, WH.where = look, where
    if #held == 0 then return ready end
    local off = {}
    for _, g in ipairs(held) do off[g.key] = g; blocked[#blocked + 1] = g end
    local kept, waiting = N.HoldForDropped(ready, off)
    for _, g in ipairs(waiting) do blocked[#blocked + 1] = g end
    return kept
end
function WH.Apply(steps, blocked, beside)
    local n = #blocked
    local ok, out = ns.fallBack.Try("where to buy", WH.Settle, steps, blocked, beside)
    if ok and out then return out end
    for i = #blocked, n + 1, -1 do blocked[i] = nil end
    return steps
end

-- What a profession waits to buy, in words (the professions' tooltip, ProfTarget.lua), or nil.
function WH.Waiting()
    for _, g in ipairs(ns.nav.blockedGoals or NONE) do if g.waitsPlace then return string.format("%s: %s.", tostring(g.text), g.blockedBy) end end
    return nil
end

ns:Register("stepNote", "where to buy", { order = 11.5, lines = function(goal) return goal.whereWords and { goal.whereWords } or nil end })

-- The diagnostics (in "--- buy steps").
function WH.Lines()
    local out = { string.format("  where the route buys: %d step(s)", #WH.last) }
    for _, r in ipairs(WH.last) do
        out[#out + 1] = string.format("    %s: %s", tostring(r.text), r.how == "free" and "a step like any other (put first, on your way to it, or nothing else to do)"
            or r.how == "at" and string.format("in %s, place %d of the route, %.0f yd out of the way", tostring(r.place), r.at, r.yards)
            or string.format("waits; %s", r.at and string.format("in %s, place %d of the route", tostring(r.place), r.at) or "no place on the route, the nearest in " .. tostring(r.place)))
    end
    return out
end
