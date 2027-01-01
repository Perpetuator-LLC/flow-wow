-------------------------------------------------------------------------------
-- Flow - Crafting/FishPlan.lua (26.53.96)
-- Where to fish: the best water to level in, the best one for the catch, and whether a lure is worth it.
--
-- "I'd like to just be like, go focus on fishing. Where should I go? Where am I going to get the most loot? Where are the
-- best places for me to go to level? And on my way, have me stop and get a bubble or whatever ... And only if I am missing
-- things. I don't know that there's much value in having a higher fishing level unless it gets you beyond where you miss."
--
-- It was the nearest water your skill can fish, and a Shiny Bauble whenever you carried no lure. At 130 that's Stranglethorn,
-- where by the first game's rule 5 of 100 stay on the hook.
--
--   what gets away   FC.Rate's count for the zone at about your skill, with 20 fish on the hook; until then the first game's rule
--                    (FP.Share), and it's said that it's a rule
--   to level         the soonest there and back in points: the trip, and the casts your points take (FP.LevelSecs)
--   the catch        what an hour with the trip in it brings: by what you've fished there yourself, else by the first game's
--                    records of what bites (MapZoneFish.lua) at today's prices, and it's said that it's a guess
--   a lure           only when it saves more time than its seller costs, and FP.SAVE_SECS at least; what you carry, the food
--                    too, is in the sum first
--   the cap          the next tier's training goes first when it's nearer than the water
-- NOT SEEN YET: whether the water itself matters for the points (nothing found says so for this client), and whether a bonus
-- counts here (FK.Counts).
--
-- Cost: the trips and prices are worked out a zone a turn (ns.perf.Spread), when you change zone or after FP.KEEP seconds;
-- the choice is a small sum over those, when your skill, your bags or your pick changes. Nothing in a fight or a dungeon.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FP = {}
ns.fishPlan = FP

FP.KEEP = 300              -- seconds the trips are kept
FP.LOOK = 5                -- ... and a look at whether anything changed
FP.SWITCH = 0.7            -- the water you're heading for is kept until another takes less than this share of its time
FP.FULL = 0.97             -- this share landed: nothing worth a lure gets away
FP.CAST = 22               -- seconds a cast, until yours are timed (seen in the Undercity, 30 Dec 2026: 19 catches in 7 minutes)
FP.EASY, FP.EASY_PER, FP.PER = 75, 1, 2.7   -- catches a point up to 75, and above it (seen at 124 to 130), until yours are counted
FP.SAVE_SECS, FP.SAVE_SHARE = 120, 0.10     -- a lure has to save this much time, and this share of it
FP.LURES = 6               -- of them at most in one go: an hour's
FP.GUESS = 1.15            -- a place not fished before counts as this much further
FP.DANGER = 0.1            -- each level a zone's lowest is above yours makes it this much worse
FP.TOO_HIGH = 10           -- ... and this many rule it out, unless you've fished there
FP.HOUR = 3600
FP.PASSING = 0.5           -- on your way: the zone you're in will do when this share is landed there
FP.OWN = 20                -- things you fished somewhere before they say what it's worth

-- Home zones and cities: whose guards are after you there.
FP.SIDE = {
    [1426] = "Alliance", [1429] = "Alliance", [1436] = "Alliance", [1432] = "Alliance", [1453] = "Alliance", [1455] = "Alliance",
    [1438] = "Alliance", [1439] = "Alliance", [1457] = "Alliance",
    [1420] = "Horde", [1421] = "Horde", [1458] = "Horde", [1411] = "Horde", [1412] = "Horde", [1413] = "Horde", [1454] = "Horde",
    [1456] = "Horde",
}

-------------------------------------------------------------------------------
-- Pure: what gets away
-------------------------------------------------------------------------------
-- The first game's rule: 5 of 100 land at the least a zone asks, one more a point, all of them from `clean` on. Below what it
-- asks nothing does. -> 0 to 1
function FP.Share(skill, need, clean)
    if skill < need then return 0 end
    return math.max(0.05, math.min(1, 1 - (clean - skill) / 100))
end
-- The same at a place, by what was counted there when there's enough: p.seen = { share, n, away, at = the skill it was at }.
function FP.Landed(p, skill)
    local rule = FP.Share(skill, p.need, p.clean)
    if not p.seen or rule == 0 then return rule end
    return math.max(0.05, math.min(1, p.seen.share + rule - FP.Share(math.max(p.need, p.seen.at), p.need, p.clean)))
end

-------------------------------------------------------------------------------
-- Pure: how long, how many
-------------------------------------------------------------------------------
-- Fishing for so many fish, or for so long. o: { cast (seconds a cast), rate(bonus) -> share landed, timed = { { amount, secs } }
-- (food and lures, all put on at the start), fish or secs } -> seconds, fish; nil: it can't be done.
function FP.Run(o)
    local t, fish = 0, 0
    while true do
        local bonus, ends = 0, nil
        for _, b in ipairs(o.timed or {}) do
            if b.secs > t then bonus, ends = bonus + b.amount, math.min(ends or b.secs, b.secs) end
        end
        local each = o.rate(bonus) / o.cast
        if each <= 0 then
            if o.fish then return nil end
            return t, fish
        end
        local left = o.fish and (o.fish - fish) / each or o.secs - t
        if not ends or left <= ends - t then return t + left, fish + left * each end
        fish, t = fish + (ends - t) * each, ends
    end
end
-- The boosts that go on together: the biggest food and the biggest lure of what's on you and in your bags, each for as long as
-- you have of it. on: FK.On(); bag: FK.Bag(); own: your skill -> timed, bonus from gear (it lasts)
function FP.Boosts(on, bag, own)
    local gear, food, lure = math.max(0, on.bonus - on.read), nil, nil   -- (what the game counts and Flow can't name: as if it lasts)
    for _, p in ipairs(on.parts) do
        if p.kind == "gear" then gear = gear + p.amount
        elseif p.left then
            local b = { amount = p.amount, secs = p.left, name = p.name }
            if p.kind == "lure" then lure = b else food = b end
        end
    end
    for _, b in ipairs(bag or {}) do
        if (b.need or 1) <= own then
            local mine = b.kind == "lure" and lure or b.kind ~= "lure" and food or nil
            if not mine or b.amount >= mine.amount then
                local x = { amount = b.amount, secs = b.mins * 60 * (b.n or 1), name = b.name, id = b.id, lure = b.kind == "lure" }
                if b.kind == "lure" then lure = x else food = x end
            end
        end
    end
    local timed = {}
    if food then timed[#timed + 1] = food end
    if lure then lure.lure = true; timed[#timed + 1] = lure end
    return timed, gear
end

-- c: { own, points (to gain), per (catches a point), cast, timed, gear }
-- Seconds at a place's water for those points, by your skill half way there.
function FP.LevelSecs(p, c, timed)
    local at = c.own + (c.gear or 0) + math.floor(c.points / 2)
    if FP.Landed(p, c.own + (c.gear or 0) + FP.Most(timed or c.timed)) <= 0 then return nil end
    return (FP.Run({ cast = c.cast, timed = timed or c.timed, fish = c.points * c.per,
        rate = function(bonus) return FP.Landed(p, at + bonus) end }))
end
function FP.Most(timed)
    local n = 0
    for _, b in ipairs(timed or {}) do n = n + b.amount end
    return n
end
-- What the trip counts for: a place nobody has fished, and a zone above your level, count for more. level nil: not known
function FP.TripSecs(p, level)
    local above = level and p.min and math.max(0, p.min - level) or 0
    if above > FP.TOO_HIGH and not p.learned then return nil end
    return p.sec * (p.learned and 1 or FP.GUESS), 1 + above * FP.DANGER
end
-- Copper the next hour brings with the trip there in it; nil: it can't be fished, or nothing is known of its fish.
function FP.Earns(p, c)
    if not p.value then return nil end
    local trip, worse = FP.TripSecs(p, c.level)
    if not trip or trip >= FP.HOUR then return nil end
    local own = c.own + (c.gear or 0)
    if FP.Landed(p, own + FP.Most(c.timed)) <= 0 then return nil end
    local _, fish = FP.Run({ cast = c.cast, timed = c.timed, secs = FP.HOUR - trip, rate = function(bonus) return FP.Landed(p, own + bonus) end })
    return fish * p.value / worse, fish * p.value / (FP.HOUR - trip) * FP.HOUR
end

-- The order of the places. places: { { zone, sec, need, clean, min, learned, seen, value, after = seconds on to the next tier's
-- trainer, when you'll have to } }; held: the zone you're heading for
-- -> level = { { p, secs (at the water), total } } best first, catch = { { p, an hour (trip in it), at the water } } best first
function FP.Rank(places, c, held)
    local level, catch = {}, {}
    for _, p in ipairs(places) do
        local trip, worse = FP.TripSecs(p, c.level)
        local secs = trip and c.points > 0 and FP.LevelSecs(p, c)
        if secs then level[#level + 1] = { p = p, secs = secs, total = (trip + secs + (p.after or 0)) * worse } end
        local hour, there = FP.Earns(p, c)
        if hour and hour > 0 then catch[#catch + 1] = { p = p, hour = hour, there = there } end
    end
    local function by(key, up)
        return function(a, b)
            if a[key] ~= b[key] then return (a[key] < b[key]) == up end
            return a.p.zone < b.p.zone
        end
    end
    table.sort(level, by("total", true))
    table.sort(catch, by("hour", false))
    for i, e in ipairs(level) do
        if i > 1 and e.p.zone == held and level[1].total >= e.total * FP.SWITCH then
            table.insert(level, 1, table.remove(level, i))
            break
        end
    end
    return level, catch
end

-- Is a lure worth buying for this water? sold: FK.Sold's ({ amount, mins, need, d, price }); speed: yards a second
-- -> { b = the lure, n = how many, saves = seconds } or nil
function FP.Lure(p, c, sold, speed)
    local before = c.points > 0 and FP.LevelSecs(p, c)
    if not before then return nil end
    local best
    for _, b in ipairs(sold or {}) do
        if (b.need or 1) <= c.own then
            for n = 1, FP.LURES do
                local timed = { { amount = b.amount, secs = n * b.mins * 60 } }
                local worse = false
                for _, x in ipairs(c.timed or {}) do
                    if not x.lure then timed[#timed + 1] = x elseif x.amount >= b.amount then worse = true end
                end
                local secs = not worse and FP.LevelSecs(p, c, timed)
                local saves = secs and before - secs - (b.away or (b.d or 0) / speed) or 0
                if saves >= FP.SAVE_SECS and saves >= before * FP.SAVE_SHARE and (not best or saves > best.saves + FP.SAVE_SECS / 2) then
                    best = { b = b, n = n, saves = saves }
                end
            end
        end
    end
    return best
end

-- The next tier. o: { ready (skill and level are there), pay (you can), sec (to its trainer or book, nil: no place known),
-- placeSec (to the water) } -> "first": train before you go to the water; "then": after; nil: nothing to say yet
function FP.Train(o)
    if not o.ready then return nil end
    if o.pay and o.sec and o.sec <= math.max(o.placeSec or 0, 300) then return "first" end
    return "then"
end

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------
function FP.Mins(secs)
    local m = math.max(1, math.floor(secs / 60 + 0.5))
    if m < 90 then return m .. " min" end
    return string.format("%.1f hours", m / 60)
end
function FP.Away(p) return p.here and "where you are" or FP.Mins(p.sec) .. " away" end
-- What gets away there, and whose word that is.
function FP.MissWords(p, skill)
    local s = p.seen
    if s then
        if s.away == 0 then return string.format("none of %d fish got away there", s.n) end
        return string.format("%d of %d fish got away there", s.away, s.n)
    end
    local away = math.floor((1 - FP.Landed(p, skill)) * 100 + 0.5)
    if away <= 0 then return "nothing should get away" end
    return string.format("about %d of 100 should get away", away)
end
local function cap(s) return s:sub(1, 1):upper() .. s:sub(2) end
function FP.LevelWords(e, c)
    return string.format("%s; %d point%s in about %s of fishing.", cap(FP.MissWords(e.p, c.own + (c.gear or 0))), c.points, c.points == 1 and "" or "s", FP.Mins(e.secs))
end
function FP.CatchWords(e)
    if e.p.valued == "own" then
        return string.format("About %s an hour, by the %d things you've fished there%s.", ns.Money(e.there), e.p.valuedBy, e.p.lucky and ", the lucky ones not counted" or "")
    end
    return string.format("Perhaps %s an hour: a guess, from the first game's records of what bites there.", ns.Money(e.there))
end
function FP.TrainWords(tr)
    if not tr then return nil end
    if tr.when == "first" then
        return string.format("Before you go: %s%s%s. Your skill stops at %d without it.", tr.text, tr.cost and " (" .. ns.Money(tr.cost) .. ")" or "",
            tr.sec >= 30 and ", " .. FP.Mins(tr.sec) .. " away" or "", tr.cap)
    elseif tr.when == "then" then
        return string.format("Your skill stops at %d. Then: %s%s.", tr.cap, tr.text, tr.cost and " (" .. ns.Money(tr.cost) .. ")" or "")
    elseif tr.skill then
        return string.format("From %d you can learn %s Fishing%s: your skill stops at %d without it.", tr.skill, tr.name, tr.level and " (at level " .. tr.level .. ")" or "", tr.cap)
    end
end
function FP.LureWords(l)
    return string.format("%d %s (+%d for %d min each)%s: about %s sooner%s.", l.n, l.b.name, l.b.amount, math.floor(l.b.mins + 0.5),
        l.b.price and ", " .. ns.Money(l.b.price * l.n) or "", FP.Mins(l.saves), l.counts and "" or ", if a bonus counts here as in the first game")
end

-------------------------------------------------------------------------------
-- From the game: the places
-------------------------------------------------------------------------------
local function name(zone) return ns.mapZoneLevels.ZONES[zone][1] end
-- One place a zone on your continent: where you've caught something nearest you, else where a fishing trainer stands, else its
-- middle.
function FP.Places(me)
    local N, ZL = ns.nav, ns.mapZoneLevels
    local side = UnitFactionGroup and A.Safe(UnitFactionGroup("player"))
    local here, near = N.ZoneOf(me.map), {}
    for _, e in ipairs(ns.fishSpots.Known(me)) do   -- (nearest first)
        local had = e.zone and near[e.zone]
        if e.zone and (not had or e.learned and not had.learned) then near[e.zone] = e end
    end
    local out = {}
    for zone, z in pairs(ZL.ZONES) do
        if z[4] and (not FP.SIDE[zone] or not side or FP.SIDE[zone] == side or zone == here) then
            local e, pt, yd = near[zone], nil, nil
            local mine = zone == here and not (e and e.learned)
            if mine then pt, yd = me, 0
            elseif e then pt, yd = e.pt, e.yd
            else
                local cont, wx, wy = N:ToWorld(zone, 0.5, 0.5)
                if wx and cont == me.cont then
                    pt, yd = { map = zone, x = 0.5, y = 0.5, cont = cont, wx = wx, wy = wy }, math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
                end
            end
            if pt then
                out[#out + 1] = { zone = zone, name = z[1], need = z[4], clean = ZL.CleanOf(z), min = z[2], pt = pt, yd = yd, anywhere = mine or nil,
                    learned = mine or e and e.learned or false, known = e ~= nil and not mine, here = zone == here }
            end
        end
    end
    table.sort(out, function(a, b) return a.yd < b.yd end)
    return out
end

-- Pure: what a thing you fished there is worth, over all of them: { { n, v = copper each } }. One that came once or twice
-- and is worth more than a quarter of it all was luck, and isn't counted (two 17 Pound Catfish were half of one evening).
-- -> copper each, how many things, lucky (true: some were left out)
function FP.Average(list)
    local n, sum, lucky, out = 0, 0, 0, false
    for _, e in ipairs(list) do n, sum = n + e.n, sum + e.n * e.v end
    for _, e in ipairs(list) do
        if e.n < ns.farmLog.OFTEN and e.n * e.v > sum / 4 then lucky, out = lucky + e.n * e.v, true end
    end
    return n > 0 and (sum - lucky) / n or nil, n, out
end
-- Copper a thing fished there brings. -> value, "own" or "guess", from how many, lucky; nil: no price for most of it.
function FP.Value(zone, mine, breathe)
    local value = ns.farmLog.Value
    local own = mine[name(zone)] or mine[ns.nav.ZoneNameOf(zone) or ""]
    local list = {}
    for id, c in pairs(own or {}) do
        local v = value(id)
        if v then list[#list + 1] = { n = c, v = v } end
        breathe()
    end
    local each, many, lucky = FP.Average(list)
    if many >= FP.OWN then return each, "own", many, lucky end
    local n, sum = 0, 0
    local f, all = ns.mapZoneLevels.FISH[zone], 0
    for i = 2, f and #f or 0 do
        local v = value(f[i][1])
        all = all + f[i][2]
        if v then n, sum = n + f[i][2], sum + v * f[i][2] end
        breathe()
    end
    if n == 0 or n < all / 2 then return nil end
    return sum / 100, "guess", f[1]   -- (of 100 catches: what isn't on the list counts as nothing)
end
-- What its fish are good for: your Cooking, a quest. -> words or nil
function FP.Uses(zone, mine)
    local ids, have = {}, mine[name(zone)] or mine[ns.nav.ZoneNameOf(zone) or ""]
    for id in pairs(have or {}) do ids[#ids + 1] = id end
    for i = 2, #(ns.mapZoneLevels.FISH[zone] or {}) do
        local id = ns.mapZoneLevels.FISH[zone][i][1]
        if not (have and have[id]) then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local cooks, quests, had = {}, {}, {}
    local asked = ns.quests:QuestItems() or {}
    for _, id in ipairs(ids) do
        local r = ns.heldMats.Live()[id]
        for recipe in pairs(A.Skill("Cooking") and r and r.Cooking or {}) do
            if not had[recipe] then had[recipe] = true; cooks[#cooks + 1] = recipe end
        end
        local q = asked[id]
        if q and not q.refused and q.quest and not had[q.quest] then had[q.quest] = true; quests[#quests + 1] = q.quest end
    end
    table.sort(cooks); table.sort(quests)
    local out = {}
    if #quests > 0 then out[#out + 1] = "Wanted for " .. table.concat(quests, ", ", 1, math.min(3, #quests)) .. "." end
    if #cooks > 0 then out[#out + 1] = "Cooks into " .. table.concat(cooks, ", ", 1, math.min(3, #cooks)) .. (#cooks > 3 and " and more." or ".") end
    return #out > 0 and table.concat(out, " ") or nil
end

-------------------------------------------------------------------------------
-- From the game: the answer
-------------------------------------------------------------------------------
local places, placesFor, job             -- each zone's trip and price, and for which zone you were in
local placesAt = 0
local answer, answerFor, lookedAt = nil, nil, -100
local heading                            -- the zone the last answer sent you to

function FP.Forget()
    answer, answerFor, lookedAt, places, heading = nil, nil, -100, nil, nil
    if job then job.Stop(); job = nil end
end
-- A new spot: worked out again, and what was said holds until then.
function FP.Stale() placesAt, lookedAt = -FP.KEEP, -100 end
local function picked() local p = ns.db.prof.fishPlace; return p and p.zone or nil end
FP.Picked = picked
-- A click on a place: go there; again: Flow's own choice.
function FP.Pick(zone)
    ns.db.prof.fishPlace = zone and picked() ~= zone and { zone = zone } or nil
    answer, answerFor, lookedAt, heading = nil, nil, -100, nil
    ns.zoneGather.Forget()
    ns.nav.RequestCollect("another place to fish")
end
-- Fishing isn't in focus any more.
function FP.Stop() ns.db.prof.fishPlace = nil end

-- The trips as they are, over some frames; meanwhile in a straight line.
local function refresh(me, zone)
    local speed = ns.nav.TripSpeed()
    local fresh = FP.Places(me)
    for _, p in ipairs(fresh) do p.sec = p.yd / speed end
    if not places then places = fresh end
    placesAt, placesFor = GetTime(), zone
    if job then job.Stop() end
    local mine
    job = ns.perf.Spread("where to fish", function(breathe)
        mine = ns.farmLog.Fished()
        for _, p in ipairs(fresh) do
            breathe()
            if p.yd > 0 and ns.transit then
                local ok, trip = pcall(ns.transit.Now, me, p.pt, p.yd, speed)
                if ok and trip and trip.sec and trip.sec < p.sec then p.sec = trip.sec end
            end
            p.value, p.valued, p.valuedBy, p.lucky = FP.Value(p.zone, mine, breathe)
        end
    end, function(ok, err)
        job = nil
        if not ok then ns:Log("prof", "where to fish: " .. tostring(err)) return end
        fresh.whole, fresh.mine = true, mine
        places = fresh
        local was = answer and answer.zone
        local whole = answer and answer.whole
        answer, answerFor, lookedAt = nil, nil, -100
        local now = FP.Now()
        ns.zoneGather.Forget()
        if now and (now.zone ~= was or not whole) then ns.nav.RequestCollect("where to fish") end
    end, ns.perf.OutOfFights(2))
end

-- Your training, as the errands have it: { when, text, cost, cap, sec, key, pt } or { skill, name, level, cap }; nil: nothing to come
local function training(own, max, me, speed)
    local level = A.Safe(UnitLevel("player")) or 0
    local goal, tier = ns.skillPlan.TierGoal("Fishing", level)
    if not tier then return nil end
    if not goal then return not tier.ready and { skill = tier.skill, name = tier.name, level = level < tier.level and tier.level or nil, cap = max } or nil end
    local d, at
    for _, p in ipairs(goal.points or {}) do
        local cont, wx, wy = p.cont, p.wx, p.wy
        if not wx then cont, wx, wy = ns.nav:ToWorld(p.map, p.x, p.y) end
        if wx and cont == me.cont then
            local yd = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
            if not d or yd < d then d, at = yd, { wx = wx, wy = wy } end
        end
    end
    return { text = goal.text, cost = goal.cost, cap = max, key = goal.key, sec = d and d / speed or nil, pt = at, left = max - own, ready = true,
             pay = not goal.cost or not GetMoney or (A.Safe(GetMoney()) or 0) >= goal.cost }
end
-- On from a place to that training, when your cap comes soon and you didn't train on the way. -> seconds
local function after(p, train, speed)
    if not (train and train.ready and train.pt and train.pay) or train.left > 25 then return 0 end
    if FP.Train({ ready = true, pay = true, sec = train.sec, placeSec = p.sec }) == "first" then return 0 end
    return math.sqrt((p.pt.wx - train.pt.wx) ^ 2 + (p.pt.wy - train.pt.wy) ^ 2) / speed
end

local function signature(own, max, zone)
    local ids = {}
    for _, b in ipairs(ns.fishSkill.Bag()) do ids[#ids + 1] = b.id end
    return string.format("%s|%s|%s|%s|%s|%s", own, max, tostring(zone), ns.fishSkill.On().bonus, table.concat(ids, ","), tostring(picked()))
end

-- What you go by there: your skill, the points to gain, how long a cast takes.
function FP.Context(own, max, train)
    local FC, FK = ns.fishCasts, ns.fishSkill
    local rows = FC.Rows()
    local per, from = FC.PerPoint(rows, own)
    local cast = FC.CastSecs(rows)
    local left = math.max(0, max - own)
    local c = { own = own, max = max, level = A.Safe(UnitLevel("player")), per = per or (own < FP.EASY and FP.EASY_PER or FP.PER), perFrom = per and from or nil,
        cast = cast or FP.CAST, counts = FK.Seen(), points = left == 0 and train and train.ready and 25 or left, timed = {}, gear = 0 }
    if c.counts ~= false then c.timed, c.gear = FP.Boosts(FK.On(), FK.Bag(), own) end
    return c
end

-- The answer: { zone (where to go), why = "pick", "level" or "catch", lead (its place), level, catch (FP.Rank's lists), lure, train, c }
-- or nil: your skill or place isn't known, or no water here is for you.
function FP.Now(own, max)
    if not own then
        local rank, top, unsure = A.Skill("Fishing")
        if not rank or unsure then return nil end
        own, max = rank, top
    end
    if not max or max == 0 then max = 300 end
    if ns.inside.Where() or answer and (ns.InFight() or GetTime() - lookedAt < FP.LOOK and answer.c.own == own) then return answer end
    local N, FC, FK = ns.nav, ns.fishCasts, ns.fishSkill
    local me = N:PlayerPos()
    if not (me and me.wx and me.cont) then return answer end
    local zone = N.ZoneOf(me.map)
    if not places or placesFor ~= zone or GetTime() - placesAt > FP.KEEP then
        refresh(me, zone)
    end
    lookedAt = GetTime()
    local sig = signature(own, max, zone) .. tostring(places.whole)
    if answer and answerFor == sig then return answer end
    local speed = N.TripSpeed()
    local train = training(own, max, me, speed)
    local c = FP.Context(own, max, train)
    for _, p in ipairs(places) do
        p.after = after(p, train, speed)
        local share, n, away = FC.Rate(FC.Rows(), p.zone, own + c.gear)
        p.seen = share and { share = share, n = n, away = away, at = own + c.gear } or nil
    end
    local level, catch = FP.Rank(places, c, heading)
    local pick, lead, why = picked(), nil, nil
    for _, list in ipairs({ level, catch }) do
        for _, e in ipairs(list) do if e.p.zone == pick then lead, why = e.p, "pick" end end
    end
    if not lead and level[1] then lead, why = level[1].p, "level" end
    if not lead and catch[1] then lead, why = catch[1].p, "catch" end
    local out = { zone = lead and lead.zone, lead = lead, why = why, level = level, catch = catch, c = c, train = train, whole = places.whole, mine = places.mine }
    if train and train.ready then train.when = FP.Train({ ready = true, pay = train.pay, sec = train.sec, placeSec = lead and lead.sec }) end
    -- A lure only where fish get away. (Its sellers: near you, or in the zone you're going to.)
    if lead and c.counts ~= false and places.whole and FP.Landed(lead, own + c.gear) < FP.FULL then
        local sold = {}
        for _, b in ipairs(FK.Sold(me, zone)) do sold[#sold + 1] = b end
        for _, b in ipairs(lead.zone ~= zone and FK.Sold(me, lead.zone) or {}) do
            sold[#sold + 1] = setmetatable({ away = b.d > FK.NEAR and 60 or nil }, { __index = b })   -- (beside the water: a minute)
        end
        out.lure = FP.Lure(lead, c, sold, speed)
        if out.lure then out.lure.counts = c.counts end
    end
    if places.whole then heading = out.zone end
    answer, answerFor = out, sig
    return out
end

-- Does a lure catch anything more where you are? nil: Flow doesn't know this water.
function FP.LureHelps()
    local FK, FC = ns.fishSkill, ns.fishCasts
    local k = FK.Here()
    if not k then return nil end
    if k.counts == false then return false end
    local z = ns.mapZoneLevels.ZONES[k.zone]
    local skill = k.own + k.bonus
    local share, n, away = FC.Rate(FC.Rows(), k.zone, skill)
    return FP.Landed({ need = k.need, clean = ns.mapZoneLevels.CleanOf(z), seen = share and { share = share, n = n, away = away, at = skill } }, skill) < FP.FULL
end

-------------------------------------------------------------------------------
-- What's shown
-------------------------------------------------------------------------------
-- The two or three places: { { what = "level", "catch" or "also", p, words, e } }; the one that's both comes once.
function FP.Rows(a)
    local out = {}
    local l, k = a.level[1], a.catch[1]
    if l then out[1] = { what = "level", p = l.p, words = FP.LevelWords(l, a.c), e = l } end
    if k then
        if l and k.p.zone == l.p.zone then out[1].also = FP.CatchWords(k)
        else out[#out + 1] = { what = "catch", p = k.p, words = FP.CatchWords(k) .. " " .. cap(FP.MissWords(k.p, a.c.own + a.c.gear)) .. ".", e = k } end
    end
    local second = a.level[2]
    if second and k and second.p.zone == k.p.zone then second = a.level[3] end
    if second then out[#out + 1] = { what = "also", p = second.p, words = FP.LevelWords(second, a.c), e = second } end
    if a.why == "pick" then
        local there = false
        for _, r in ipairs(out) do there = there or r.p.zone == a.zone end
        if not there then out[#out + 1] = { what = "pick", p = a.lead, words = cap(FP.MissWords(a.lead, a.c.own + a.c.gear)) .. "." } end
    end
    return out
end
FP.HEAD = { level = "Best to level", catch = "Best catch", also = "Also to level", pick = "Your pick" }
-- The place's own line: is it known?
function FP.SpotWords(p)
    if p.anywhere then return "Any water in this zone does. Flow keeps the place once you've caught something." end
    if p.learned then return "You've caught fish there before." end
    if p.known then return "A guess: a fishing trainer stands there, mostly by the water." end
    return "Flow knows no spot there yet: the arrow leads to the middle of the zone. Any water you pass does."
end
-- p: the place the step is for (nil: the best one, a.lead)
function FP.Details(a, p)
    p = p or a.lead
    local out = {}
    for _, r in ipairs(FP.Rows(a)) do
        out[#out + 1] = string.format("%s: %s, %s. %s", FP.HEAD[r.what], r.p.name, FP.Away(r.p), r.words)
        if r.also then out[#out + 1] = "Best catch there too: " .. r.also:sub(1, 1):lower() .. r.also:sub(2) end
    end
    local train = FP.TrainWords(a.train)
    if train then out[#out + 1] = train end
    if a.lure then out[#out + 1] = FP.LureWords(a.lure) end
    if not a.lure and #a.c.timed > 0 and FP.Landed(a.lead, a.c.own + a.c.gear) < FP.FULL then
        local names = {}
        for i, b in ipairs(a.c.timed) do names[i] = string.format("%s (+%d)", b.name, b.amount) end
        out[#out + 1] = "Use what you have: " .. table.concat(names, ", ") .. ". Fewer get away."
    end
    local uses = a.mine and FP.Uses(p.zone, a.mine)
    if uses then out[#out + 1] = uses end
    out[#out + 1] = FP.SpotWords(p)
    if not p.seen then out[#out + 1] = "What gets away is the first game's rule until you've had 20 fish on the hook there." end
    return out
end
-- (26.53.172) A step for its aim alone ("Keep pace with my level"), not one you're on a trip for: the zone you're in, when its
-- water suits you. That's on your way, in no order with your quests. -> its place, or nil: none here (the best one, then)
function FP.Passing(a)
    for _, e in ipairs(a.level) do
        if e.p.here then return FP.Landed(e.p, a.c.own + a.c.gear) >= FP.PASSING and e.p or nil end
    end
end
-- Where the Fishing step goes: what "profSpots" asks for. optional: for its aim alone. Then it asks for no lure (one is worth
-- its price on a trip, not for a cast in passing) and waits for no training.
-- to (26.53.209): the zone to fish first for the water where you quest (FishZone.lua), whichever is best by now; no way there from here:
-- no points, and no step.
function FP.Spots(own, max, optional, to)
    local a = FP.Now(own, max)
    if not a then return nil end
    if to then return FP.SpotsIn(a, to) end
    if not a.lead then
        return { points = {}, details = {}, blockedBy = "Flow knows no water on this continent your skill can fish" }
    end
    local here = optional and FP.Passing(a) or nil
    local p = here or a.lead
    local lure = not optional and a.lure or nil
    return { points = { p.anywhere and ns.nav:PlayerPos() or p.pt }, anywhere = p.anywhere, zone = p.zone,
             where = ((p.known and not p.anywhere) and "" or "any water in ") .. p.name, details = FP.Details(a, p), passing = here and true or nil,
             buy = lure and lure.b, buyN = lure and lure.n, lure = lure, train = not optional and a.train and a.train.when == "first" and a.train.key or nil }
end
function FP.SpotsIn(a, to)
    local e
    for _, x in ipairs(a.level) do if x.p.zone == to then e = x end end
    if not e then return nil end
    local p, c = e.p, a.c
    local passing = p.here and not ns.fishZone.Led() and FP.Landed(p, c.own + c.gear) >= FP.PASSING or nil
    local details = { string.format("%s, %s. %s.", p.name, FP.Away(p), cap(FP.MissWords(p, c.own + c.gear))), FP.SpotWords(p) }
    return { points = { p.anywhere and ns.nav:PlayerPos() or p.pt }, anywhere = p.anywhere, zone = p.zone,
             where = ((p.known and not p.anywhere) and "" or "any water in ") .. p.name, details = details, passing = passing }
end
-- One line for the step's tooltip. zone: where the step goes (another place than the best one: nothing to say of it)
function FP.Line(zone)
    local a = FP.Now()
    if not (a and a.lead) or zone and zone ~= a.zone then return nil end
    for _, r in ipairs(FP.Rows(a)) do
        if r.p.zone == a.zone then return string.format("%s: %s", FP.HEAD[a.why == "pick" and "pick" or r.what], r.words) end
    end
end

function FP.Lines()
    if not answer then return { "  where to fish: not worked out (Fishing isn't on your route)" } end
    local a, c = answer, answer.c
    local out = { string.format("  where to fish, at %d of %d: %s (%s); %.1f catches a point (%s), %.0f s a cast; trips %s%s", c.own, c.max, a.lead and a.lead.name or "nowhere", tostring(a.why),
        c.per, c.perFrom and "seen, of " .. c.perFrom or "not seen yet", c.cast, a.whole and "worked out" or "in a straight line", a.lure and "; " .. FP.LureWords(a.lure) or "") }
    for i = 1, math.min(5, #a.level) do
        local e = a.level[i]
        out[#out + 1] = string.format("    to level: %s, %d s away, %d s there, lands %d of 100 (%s)", e.p.name, e.p.sec, e.secs, FP.Landed(e.p, c.own + c.gear) * 100 + 0.5, e.p.seen and "counted" or "the rule")
    end
    for i = 1, math.min(5, #a.catch) do
        local e = a.catch[i]
        out[#out + 1] = string.format("    the catch: %s, %d s away, %s an hour there (%s of %s)", e.p.name, e.p.sec, ns.Money(e.there), e.p.valued, tostring(e.p.valuedBy))
    end
    local train = FP.TrainWords(a.train)
    if train then out[#out + 1] = "    " .. train end
    return out
end
