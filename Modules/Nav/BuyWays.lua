-------------------------------------------------------------------------------
-- Flow - Nav/BuyWays.lua
-- A vendor or the auction house: what it costs in all, the way included (26.53.129).
--
-- "Flow is suggesting that I buy the Mageweave bandage. Manual? ... I guess it's only 48 silver. It seems like, isn't that
-- something I can buy at a vendor? or no? can we go get the heavy silk bandage?"
--
-- Standing in Thunder Bluff, beside its auction house, Flow had a trip to Dustwallow Marsh for a manual that is 22s there
-- and 24s here, and the other manual twice: at that vendor and at the auction house. Prices alone were compared, and each
-- of the two plans (SkillPlan.lua, CraftPlan.lua) made its own step.
--
-- Now a step for a profession says whose it is (goal.buys.profs), and before each plan (BuySteps.lua BS.Apply):
--   * all the steps for one thing are one step;
--   * its two ways are weighed: the price, and the way there and back from where you are or from a step you go to anyway,
--     at what your time brings you (BW.PerHour). Things from one vendor share one trip, and so do those at the auction
--     house. A trip of its own must also save BW.SHARE of the price;
--   * an auction price far over the vendor's (BW.MOST) is never paid; where no price is known here, it's the vendor;
--   * the auction house only for a profession that may buy there ("Buy what's missing", ProfChoice.lua), at your own side's
--     prices, or the neutral house's while you're in its town;
--   * what's in your mail is yours already: the step takes it out, or buys only the rest;
--   * a vendor with a few of it only may be sold out: that trip counts twice;
--   * the way chosen stays until the other is clearly better (BW.KEEP), so it doesn't change as you walk;
--   * of two recipes bought in one place, the one you can learn first comes first.
-- The step says where and about how much, and its tooltip the other way. Flow Auctions' list is made from the same steps.
-------------------------------------------------------------------------------

local _, ns = ...
local BW = {}
ns.buyWays = BW

BW.FLIGHT_FIRST = 120   -- a long way is flown: seconds to the flight master and from the other one ...
BW.FLIGHT_YARDS = 30    -- ... and yards a second between them
BW.SEA = 900            -- seconds one way to another continent
BW.OWN_TRIP = 60        -- seconds there and back before it's a trip of its own
BW.SHARE = 0.10         -- what a trip of its own must save, of the price
BW.MOST, BW.MOST_BY = 1.5, 2000   -- an auction price this many times the vendor's, and this many copper over it, is never paid
BW.KEEP = 0.15          -- the other way must be this much cheaper in all to change
BW.PER_LEVEL = 250      -- copper an hour a level, until Flow has seen what your time brings (1g at level 40)
BW.RATE_SECS = 3600     -- seconds out in the world this week before that is known
BW.TOGETHER = 150       -- yards: two vendors this near are one trip

-------------------------------------------------------------------------------
-- The choice (pure)
-------------------------------------------------------------------------------

-- Seconds for `yd` yards at `speed` yards a second, flown when that's quicker. A rough guess on purpose: it's asked for
-- every thing before every plan, and a minute more or less changes nothing.
function BW.Secs(yd, speed)
    return math.min(yd / math.max(speed or 7, 1), BW.FLIGHT_FIRST + yd / BW.FLIGHT_YARDS)
end
-- What a trip counts as, in copper. secs: there and back; worth: the price of what it's for; perHour: what an hour brings.
function BW.Fare(secs, worth, perHour)
    local cost = secs / 3600 * perHour
    if secs > BW.OWN_TRIP then return math.max(cost, worth * BW.SHARE) end
    return cost
end
-- Is this auction price never to be paid, with a vendor selling it?
function BW.TooDear(vendorEach, ahEach, need)
    return ahEach > vendorEach * BW.MOST and (ahEach - vendorEach) * (need or 1) >= BW.MOST_BY
end

-- things: { { id, need, vendor = { each (nil: not known), trip (which trip: a name), limited } or nil, ah = { each } or nil,
--   was = "vendor" / "ah" / nil: the way chosen last } }
-- o: { perHour, trips = { [name] = seconds there and back }, ahSecs }
-- -> { [id] = "vendor" / "ah" }, what it comes to in all (copper), { [id] = "dear" / "only" / "near" / "trip" / "price" }: why
function BW.Choose(things, o)
    local can, why = {}, {}
    for _, x in ipairs(things) do
        local v, a = x.vendor, x.ah
        if v and a and v.each and BW.TooDear(v.each, a.each, x.need) then a, why[x.id] = nil, "dear" end
        if v and not a or a and not v then why[x.id] = why[x.id] or "only" end
        can[x.id] = { vendor = v and (v.each or a and a.each or 0) * x.need, ah = a and a.each * x.need }
    end
    local function total(way)
        local sum, trips, atHouse, any = 0, {}, 0, false
        for _, x in ipairs(things) do
            local w = way[x.id]
            local cost = w and can[x.id][w]
            if w and not cost then return nil end
            if w == "ah" then atHouse, any = atHouse + cost, true
            elseif w then
                local t = trips[x.vendor.trip] or { worth = 0 }
                trips[x.vendor.trip] = t
                t.worth, t.limited = t.worth + cost, t.limited or x.vendor.limited
            end
            sum = sum + (cost or 0)
        end
        for name, t in pairs(trips) do sum = sum + BW.Fare((o.trips[name] or 0) * (t.limited and 2 or 1), t.worth, o.perHour) end
        return any and sum + BW.Fare(o.ahSecs or 0, atHouse, o.perHour) or sum
    end
    -- By trip: each vendor's visited, for what is cheaper there, or not at all.
    local groups, names = {}, {}
    for _, x in ipairs(things) do
        if x.vendor then
            local g = groups[x.vendor.trip]
            if not g then g = {}; groups[x.vendor.trip] = g; names[#names + 1] = x.vendor.trip end
            g[#g + 1] = x
        end
    end
    local function plan(open)
        local way = {}
        for _, x in ipairs(things) do if not x.vendor then way[x.id] = "ah" end end
        for _, name in ipairs(names) do
            local visit, stay, worth, limited = 0, 0, 0, false
            for _, x in ipairs(groups[name]) do
                local c = can[x.id]
                if c.ah and open then
                    way[x.id] = c.vendor <= c.ah and "vendor" or "ah"
                    visit, stay = visit + math.min(c.vendor, c.ah), stay and stay + c.ah
                else way[x.id] = "vendor"; visit, stay = visit + c.vendor, nil end
                if way[x.id] == "vendor" then worth, limited = worth + c.vendor, limited or x.vendor.limited end
            end
            visit = visit + (worth > 0 and BW.Fare((o.trips[name] or 0) * (limited and 2 or 1), worth, o.perHour) or 0)
            if stay and stay < visit then for _, x in ipairs(groups[name]) do way[x.id] = "ah" end end
        end
        return way
    end
    local best, cost
    for _, open in ipairs({ true, false }) do
        local way = plan(open)
        local c = total(way)
        if c and (not cost or c < cost) then best, cost = way, c end
    end
    -- What was chosen before stays, unless this is clearly better.
    local kept, changed = {}, false
    for _, x in ipairs(things) do
        kept[x.id] = x.was and can[x.id][x.was] and x.was or best[x.id]
        changed = changed or kept[x.id] ~= best[x.id]
    end
    if changed then
        local c = total(kept)
        if c and c <= cost * (1 + BW.KEEP) then best, cost = kept, c end
    end
    for _, x in ipairs(things) do
        local c, w = can[x.id], best[x.id]
        if not why[x.id] then
            if c[w] <= c[w == "ah" and "vendor" or "ah"] then why[x.id] = "price"
            else why[x.id] = (w == "ah" and (o.ahSecs or 0) or o.trips[x.vendor.trip] or 0) <= BW.OWN_TRIP and "near" or "trip" end
        end
    end
    return best, cost, why
end

-------------------------------------------------------------------------------
-- The words (pure)
-------------------------------------------------------------------------------

-- "24s", not "23.9s": a price that may have changed by the time you're there.
function BW.About(copper, money)
    if copper >= 1000 and copper < 10000 then copper = math.floor(copper / 100 + 0.5) * 100 end
    return money(copper)
end
local function thing(n, name) return n == 1 and tostring(name) or string.format("%d %s", n, tostring(name)) end
function BW.HouseWords(n, name, cost, money)
    return string.format("Buy %s at the auction house (about %s)", thing(n, name), BW.About(cost, money))
end
-- place: its zone (nil: not known); sure: the price was read in a vendor's own window
function BW.VendorWords(n, name, cost, place, sure, money)
    return string.format("Buy %s from a vendor%s%s", thing(n, name), place and (" in " .. place) or "",
        cost and string.format(" (%s%s)", sure and "" or "about ", sure and money(cost) or BW.About(cost, money)) or "")
end
-- The other way, in a line. e: { way, why, vendor = { each, place, sure, limited }, ah = { each } }; n: how many the step buys
function BW.Other(e, n, money)
    if e.way == "ah" and e.vendor then
        local v = e.vendor
        local why = e.why == "price" and "" or ": not worth the way there"
        return string.format("A vendor%s has %s%s%s%s.", v.place and (" in " .. v.place) or "", n == 1 and "it" or "them",
            v.each and string.format(" for %s%s", v.sure and "" or "about ", v.sure and money(v.each * n) or BW.About(v.each * n, money)) or "",
            v.limited and " (may be sold out)" or "", why)
    elseif e.way == "vendor" and e.vendor and e.ah then
        return string.format("The auction house had %s for about %s%s.%s", n == 1 and "it" or "them", BW.About(e.ah.each * n, money),
            e.why == "dear" and ": far too much" or e.why ~= "price" and ": not worth the way there" or "",
            e.vendor and e.vendor.limited and " The vendor may be sold out." or "")
    end
end
-- What was weighed, for the diagnostics and Ctrl.
function BW.Weighed(e, money)
    local function way(w, secs) return string.format("%s, %.0f min there and back", w.each and money(w.each * e.need) or "price not known", secs / 60) end
    return string.format("vendor %s; auction house %s", e.vendor and way(e.vendor, e.vendor.secs or 0) .. (e.vendor.limited and ", few of it" or "") or "none known",
        e.ah and way(e.ah, e.ah.secs or 0) or e.noHouse or "no price")
end

-------------------------------------------------------------------------------
-- The steps (pure but for what `ask` tells)
-------------------------------------------------------------------------------
local function copy(g, changes, without)
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    for _, k in ipairs(without or {}) do c[k] = nil end
    for k, v in pairs(changes) do c[k] = v end
    return c
end
local function add(list, more)
    local out = {}
    for _, x in ipairs(list or {}) do out[#out + 1] = x end
    out[#out + 1] = more
    return out
end

-- The steps for a profession that buy one thing, together: { { id, steps = { g }, need, profs, learn } }, in the list's
-- order. hidden: { [key] = true }: a thing with a step you skipped is left alone, and so is one that waits for something.
function BW.Things(list, hidden)
    local by, out = {}, {}
    for _, g in ipairs(list) do
        local f = type(g.buys) == "table" and g.buys
        if f and f.profs and f.item and (f.need or 0) > 0 and not g.mailbox then
            local e = by[f.item]
            if not e then e = { id = f.item, steps = {}, need = 0, profs = {}, name = f.name }; by[f.item] = e; out[#out + 1] = e end
            e.steps[#e.steps + 1] = g
            e.need, e.learn = math.max(e.need, f.need), e.learn or f.learn
            if f.from == "vendor" then e.atVendor = math.max(e.atVendor or 0, f.need) end   -- (spices only for what you can make now)
            for _, p in ipairs(f.profs) do e.profs[#e.profs + 1] = p end
            if hidden and hidden[g.key] or g.blockedBy and not (f.from == "vendor" and #(g.points or {}) == 0) then e.leave = true end
        end
    end
    for i = #out, 1, -1 do if out[i].leave then table.remove(out, i) end end
    return out
end

-- The list with each thing's steps as one, at the way that's cheapest in all. Changes list; what the makers made stays as
-- it was. ask: { mail(e) -> how many are in your mailbox or on their way, hidden, picked = { [key] = any }, was = { [id] = way }, perHour, money,
--   vendor(e) -> { each, sure, limited, place, points, npcs, trip } or nil, trips = { [name] = secs } (filled by then),
--   houses = { { points, secs, price(e) -> copper each or nil } }: the auction houses you could use (none: {}) }
-- -> { things: way, why, vendor, ah, step }
function BW.Plan(list, ask)
    local things = BW.Things(list, ask.hidden)
    local buying = {}
    for _, e in ipairs(things) do
        e.mail = ask.mail and ask.mail(e) or 0
        e.all, e.need = e.need, e.need - e.mail
        if e.need > 0 then e.vendor, e.was = ask.vendor(e), ask.was and ask.was[e.id]; buying[#buying + 1] = e end
    end
    -- Everything at one house: the one with a price for the most, then the one that comes to least.
    local best
    for _, h in ipairs(#ask.houses > 0 and ask.houses or { { points = {}, secs = 0, price = function() end } }) do
        local weigh, each, left = {}, {}, 0
        for _, e in ipairs(buying) do
            each[e.id] = h.price(e)
            e.ah = each[e.id] and { each = each[e.id], secs = h.secs } or nil
            if e.vendor or e.ah then weigh[#weigh + 1] = e else left = left + 1 end
        end
        local way, cost, why = BW.Choose(weigh, { perHour = ask.perHour, trips = ask.trips, ahSecs = h.secs })
        if not best or left < best.left or left == best.left and cost < best.cost then
            best = { way = way, cost = cost, why = why, each = each, left = left, house = h }
        end
    end
    local swap, gone = {}, {}
    for _, e in ipairs(things) do
        e.way, e.why = best.way[e.id], best.why[e.id]
        local fromMail = e.mail > 0 and (e.need <= 0 or e.way == "vendor" and (e.atVendor or e.need) <= e.mail)
        if fromMail then e.way, e.why = "mail", "yours already" end
        if e.vendor then e.vendor.secs = ask.trips[e.vendor.trip] end
        e.ah = best.each[e.id] and { each = best.each[e.id], secs = best.house.secs } or nil
        -- The one that stays: what you put first, else the first made (the skill plan's: the craft waits for its key).
        local g = e.steps[1]
        for _, s in ipairs(e.steps) do if ask.picked and ask.picked[s.key] then g = s break end end
        local n, keeps, optional = e.way == "vendor" and e.atVendor and e.atVendor - e.mail or e.need, g.keeps, true
        for _, s in ipairs(e.steps) do
            keeps, optional = keeps or s.keeps, optional and s.optional
            if s ~= g then gone[s.key] = g.key; swap[s] = false end
        end
        local new
        if fromMail then
            -- As a step at the auction house: BuySteps.lua makes the one at a mailbox of it, and Flow Auctions says you have it.
            local all = e.need > 0 and e.atVendor or e.all
            new = copy(g, { kind = "buy", buys = { item = e.id, name = e.name, need = all, from = "ah", bank = "counted", same = "craft",
                profs = e.profs, learn = e.learn } }, { "npcs", "blockedBy", "cost" })
        elseif e.way == "ah" then   -- (always made anew: at that house's auctioneers and its price)
            local cost = math.ceil(e.ah.each * n)
            local function words(k, c) return BW.HouseWords(k, e.name, c or 0, ask.money) end
            new = copy(g, { kind = "buy", points = best.house.points, cost = cost, text = words(n, cost),
                buys = { item = e.id, name = e.name, need = e.all, price = e.ah.each, from = "ah", bank = "counted", same = "craft", words = words,
                         neutral = best.house.neutral, profs = e.profs, learn = e.learn } }, { "npcs", "blockedBy" })
        elseif e.way == "vendor" and (e.ah or #e.steps > 1 or g.buys.from ~= "vendor") then
            local v = e.vendor
            local cost = v.each and math.ceil(v.each * n) or nil
            new = copy(g, { kind = "merchant", points = v.points, npcs = v.npcs, cost = cost, text = BW.VendorWords(n, e.name, cost, v.place, v.sure, ask.money),
                buys = { item = e.id, name = e.name, need = n, price = v.each, from = "vendor", profs = e.profs, learn = e.learn } }, { "blockedBy", "cost" })
        end
        if new then
            new.keeps, new.optional = keeps, optional
            new.otherWay = BW.Other(e, n, ask.money)
            new.weighed = new.otherWay and ("What it costs in all: " .. BW.Weighed(e, ask.money) .. ".") or nil
            swap[g] = new
        end
        e.step = new or g
    end
    -- Recipes bought in one place: the one you can learn first comes first.
    local rec = {}
    for _, e in ipairs(things) do if e.learn and e.way then rec[#rec + 1] = e end end
    table.sort(rec, function(a, b) if a.learn ~= b.learn then return a.learn < b.learn end return a.id < b.id end)
    for i, e in ipairs(rec) do
        for k = i - 1, 1, -1 do
            local b = rec[k]
            if b.profs[1] == e.profs[1] and b.learn < e.learn and b.way == e.way and (e.way ~= "vendor" or b.vendor.trip == e.vendor.trip) then
                local g = e.step
                local new = copy(g, { deps = add(g.deps, b.step.key) })
                local from = g
                for old, now in pairs(swap) do if now == g then from = old end end
                swap[from], e.step = new, new
                break
            end
        end
    end
    for i = #list, 1, -1 do
        local s = swap[list[i]]
        if s == false then table.remove(list, i) elseif s then list[i] = s end
    end
    -- What waited for a step that's gone waits for the one in its place.
    if next(gone) then
        for i, g in ipairs(list) do
            local deps
            for k, d in ipairs(g.deps or {}) do
                if gone[d] then deps = deps or { unpack(g.deps) }; deps[k] = gone[d] end
            end
            if deps then list[i] = copy(g, { deps = deps }) end
        end
    end
    return things
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
ns:OnLoad(function(saved) saved.buyWays = saved.buyWays or {} end)
ns:PerCharacter("buyWays")   -- { perHour }: what an hour out in the world brings this character

BW.was = {}     -- [itemID] = the way chosen last
BW.last = {}    -- the last plan's things, for the diagnostics
BW.steps = {}   -- [key] = the step as it was put on the route
ns:Register("testAside", "vendor or auction house", { of = function() return BW end, empty = { "was", "last", "steps" } })

-- Pure: copper an hour over the zones you were in (FarmLog.lua F.Week's rows), luck left out; nil: too little time.
function BW.RateOf(rows, luck)
    local total, secs = 0, 0
    for _, r in ipairs(rows or {}) do
        if r.secs > 0 then total, secs = total + luck(r.items, r.total, r.secs), secs + r.secs end
    end
    return secs >= BW.RATE_SECS and total > 0 and total / secs * 3600 or nil
end
function BW.PerHour()
    return ns.db.buyWays and ns.db.buyWays.perHour or BW.PER_LEVEL * (ns.api.Safe(UnitLevel("player")) or 1)
end
-- Once a session, a little a frame: pricing a week's loot takes milliseconds.
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if not (isLogin or isReload) then return end
    ns.startUp.Queue("what your time brings", "rest", function()
        local F = ns.farmLog
        ns.perf.Spread("what your time brings", function(breathe) return BW.RateOf(F.Week(nil, breathe), F.Luck) end,
            function(ok, rate) if ok and rate then ns.db.buyWays.perHour = math.floor(rate) end end)
    end, 30)
end)

local function world(pt)
    if pt.wx then return pt end
    local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
    return wx and { cont = cont, wx = wx, wy = wy, map = pt.map } or nil
end
-- Pure: the nearest of `points` ({ cont, wx, wy }, false for one with no place) to any of `bases`, and the seconds there
-- and back. -> which, seconds; nil: none has a place. No base (you're in a dungeon): the first, and a long way.
function BW.Detour(points, bases, speed)
    local best, secs
    for i, p in ipairs(points) do
        for _, b in ipairs(p and bases or {}) do
            local s = 2 * (p.cont == b.cont and BW.Secs(math.sqrt((p.wx - b.wx) ^ 2 + (p.wy - b.wy) ^ 2), speed) or BW.SEA)
            if not secs or s < secs then best, secs = i, s end
        end
    end
    if not best then
        for i, p in ipairs(points) do if p then return i, 2 * BW.SEA end end
    end
    return best, secs
end

-- What a thing costs at the auction house, for the plans: your own side's price wherever you stand (AH:Price is the one of
-- the house that's open), or the neutral house's while you're in its town, when that's less. -> fn(id) -> copper or nil
function BW.Prices()
    local AH = ns.auction
    local town = AH.InNeutralTown()
    return function(id)
        local own, there = AH:PriceAt(id), town and AH:PriceAt(id, true) or nil
        return own and there and math.min(own, there) or own or there
    end
end

-- What BW.Plan asks, from the game. ids: { [key] = true }: the steps being weighed (they don't make their own trip shorter).
function BW.Ask(ids)
    local N, SP, AH, PC = ns.nav, ns.skillPlan, ns.auction, ns.profChoice
    local me = N:PlayerPos()
    local bases, speed = {}, N.TripSpeed()
    if me and me.wx then bases[1] = me end
    for _, s in ipairs(N.plan or {}) do
        if s.goal and not ids[s.goal.key] and s.point and s.point.wx then bases[#bases + 1] = s.point end
    end
    local money = AH.Money or ns.Money
    local ask = { trips = {}, perHour = BW.PerHour(), money = money, was = BW.was, hidden = ns.db.nav and ns.db.nav.hidden }
    local function placed(points)
        local out = {}
        for i, p in ipairs(points) do out[i] = world(p) or false end
        return out
    end
    -- The auction houses: your own side's, and the neutral one while you're in its town.
    local spots = { own = {}, neutral = {} }
    for _, p in ipairs(ns.craftPlan.HousePoints()) do local l = AH.NeutralSpot(p) and spots.neutral or spots.own; l[#l + 1] = p end
    ask.houses = {}
    for _, name in ipairs({ "own", "neutral" }) do
        local _, secs = BW.Detour(placed(spots[name]), bases, speed)
        if secs and (name == "own" or me and me.wx and AH.InNeutralTown(me)) then
            ask.houses[#ask.houses + 1] = { points = spots[name], secs = secs, neutral = name == "neutral" or nil, price = function(e)
                if e.profs and not PC.AnyFast(e.profs) then e.noHouse = "buying there is off for it" return nil end   -- (none: a quest's, ShopAhead.lua)
                local each = AH:PriceAt(e.id, name == "neutral")
                return type(each) == "number" and each > 0 and each or nil
            end }
        end
    end
    function ask.mail(e) return ns.buyLog.MailCount(e.id, e.name) + ns.buyLog.Coming(e.id) end
    local trips = {}
    function ask.vendor(e)
        local src = ns:Get("itemSource", e.id)
        local points, npcs
        for _, g in ipairs(e.steps) do if g.buys.from == "vendor" then points, npcs = g.points, g.npcs end end
        if not points then
            local known = ns.sellers.Known(e.id)
            if not (type(src) == "table" and src.vendor or #known > 0) then return nil end
            local here, _, names, everywhere = SP.VendorPoints(e.id)
            points, npcs = SP.PickPoints(here, everywhere), names
        end
        local where = placed(points or {})
        local i, away = BW.Detour(where, bases, speed)
        if not i then return nil end
        local at, trip = where[i], nil
        for _, t in ipairs(trips) do
            if t.cont == at.cont and (t.wx - at.wx) ^ 2 + (t.wy - at.wy) ^ 2 <= BW.TOGETHER ^ 2 then trip = t break end
        end
        if not trip then trip = { cont = at.cont, wx = at.wx, wy = at.wy, name = #trips + 1 }; trips[#trips + 1] = trip end
        ask.trips[trip.name] = math.min(ask.trips[trip.name] or away, away)
        local seen = ns.db.prices and ns.db.prices[e.id]
        return { each = SP.Price(e.id), sure = seen ~= nil, limited = type(src) == "table" and src.limited or nil, points = points, npcs = npcs,
                 place = ns.mapOverlay.ZoneName(points[i]), trip = trip.name }
    end
    return ask
end

-- Before each plan (BuySteps.lua BS.Apply), before what's in your mail comes off.
function BW.Apply(list)
    BW.last, BW.steps = {}, {}
    local ids = {}
    for _, e in ipairs(BW.Things(list)) do for _, g in ipairs(e.steps) do ids[g.key] = true end end
    if next(ids) == nil then return end
    local ask = BW.Ask(ids)
    ask.picked = ns.picks.Keys(list)
    BW.last = BW.Plan(list, ask)
    local was = {}
    for _, e in ipairs(BW.last) do was[e.id] = e.way; BW.steps[e.step.key] = e.step end
    BW.was = was
end
-- A step as its maker makes it, as it stood on the route last: where you buy it decides what lies on the same trip.
function BW.AsPlanned(g) return g and BW.steps[g.key] or g end

ns:Register("stepNote", "otherWay", { order = 11, rank = 45,
    now = function(goal) return goal.otherWay end,
    lines = function(goal) return goal.otherWay and { goal.otherWay, goal.weighed } or nil end })

-- The diagnostics (in "--- buy steps").
function BW.Lines()
    local money = ns.auction and ns.auction.Money or ns.Money
    local out = { string.format("  vendor or auction house: an hour counts as %s (%s)", money(BW.PerHour()),
        ns.db.buyWays and ns.db.buyWays.perHour and "what your zones brought this week, luck left out" or "by your level: not seen yet") }
    for _, e in ipairs(BW.last) do
        local what = e.way == "mail" and "in your mail" or string.format("%s -> %s (%s)", BW.Weighed(e, money), tostring(e.way or "neither"), tostring(e.why or "as it was"))
        out[#out + 1] = string.format("    %d %s: %s", e.all, ns.itemName.Diag(e.id), what)
    end
    return out
end
