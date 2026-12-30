-- Where to fish: the nearest water your skill can fish (26.52.3).
--
-- "I went to fish and can't do it in the area I'm in" and "go get my fishing up right now, where is the
-- closest to get my next level". Flow knew one fishing spot in the whole game (Elwynn's lake). Where the
-- water is comes from:
--   learned   where you stood each time you caught something, kept for every character on the account;
--   a guess   where fishing trainers stand (ns.places): mostly by water, and said to be a guess;
--   the zone  no spot known: a zone whose water you can fish, by name.
-- (26.53.61) A bonus on you counts (what will have run out on the way there doesn't), and when something you carry, or can
-- buy near you, makes the water here fishable, the step stands here and says what to put on (FishSkill.lua). `rank` is
-- your own skill throughout.
-- What skill a zone's water asks for is the world map's zone card's (MapZoneLevels.lua, ZL.ZONES[zone][4]).
-- The level of the zone doesn't rule a spot out: the step says "(High Level Area)" (ProfFocus.lua).
--
-- Registered as the "profSpots" source for Fishing: SkillPlan.lua asks it where the Fishing step goes.
--   ns:Register("profSpots", profession, fn(rank) -> { points, where, details, anywhere, blockedBy } or nil)

local _, ns = ...
local FS = {}
ns.fishSpots = FS

FS.NEAR = 40          -- yards: a catch this close to a spot kept is the same spot
FS.MAX = 400          -- spots kept (the oldest go)
FS.GUESS = 1.15       -- a guessed spot counts as this much further than one you've fished
FS.EDGE, FS.EDGE_COST = 25, 1.2   -- water that asks for nearly all your skill: a little further, too
FS.SWITCH = 0.7       -- the spot you're heading for is kept until another takes less than this share of its time
FS.ANY_WATER = 240    -- seconds: with no spot known in this zone, further than this and any water here is better
FS.LOOK = 3           -- how many of the nearest have their trip worked out (flights, your hearthstone)
FS.KEEP = 15          -- seconds an answer is kept

ns:OnLoad(function(saved) saved.fishSpots = saved.fishSpots or {} end)
local function db() return ns.db and ns.db.fishSpots or {} end

-- Pure: the skill a zone's water asks for; nil: no water there, or a zone Flow doesn't know.
function FS.Need(zone, zones)
    local z = zone and zones[zone]
    return z and z[4] or nil
end

-- Pure: what going to a spot costs. e: { need, sec, learned, have = your skill there with a bonus (nil: your own) }
function FS.Cost(e, rank)
    rank = e.have or rank
    local c = e.sec
    if not e.learned then c = c * FS.GUESS end
    if e.need and rank < e.need + FS.EDGE and e.need > 1 then c = c * FS.EDGE_COST end
    return c
end
-- Pure: can your skill fish it? (A learned spot in a zone Flow doesn't know: you did fish there.)
function FS.Can(e, rank)
    rank = e.have or rank
    if e.need then return rank >= e.need end
    return e.learned == true
end
-- Pure: the spot to go to. list: { { key, need, sec, learned } }; current: the key of the one you were sent to.
function FS.Choose(list, rank, current)
    local best, cost, held, heldCost
    for _, e in ipairs(list) do
        if FS.Can(e, rank) then
            local c = FS.Cost(e, rank)
            if not cost or c < cost then best, cost = e, c end
            if e.key == current then held, heldCost = e, c end
        end
    end
    if held and cost >= heldCost * FS.SWITCH then return held end
    return best
end

-- Keep where you're standing as a fishing spot. -> true when it's new.
function FS.Note(p)
    if not (ns.db and p and p.map and p.wx) then return false end
    local list = db()
    local GS = ns.gatherSpots
    if GS.Known(list, p.cont, p.wx, p.wy, FS.NEAR, function(s) return ns.nav:ToWorld(s.map, s.x, s.y) end) then return false end
    list[#list + 1] = { map = p.map, x = math.floor(p.x * 10000 + 0.5) / 10000, y = math.floor(p.y * 10000 + 0.5) / 10000 }
    while #list > FS.MAX do table.remove(list, 1) end
    FS.Forget()
    return true
end
ns:On("LOOT_OPENED", function()
    if not IsFishingLoot then return end
    local ok, fishing = pcall(IsFishingLoot)
    if not (ok and ns.api.Safe(fishing) == true) then return end
    local okP, p = pcall(ns.nav.PlayerPos, ns.nav)
    if okP and p and FS.Note(p) then
        ns:Log("gather", string.format("learned a fishing spot at %.1f, %.1f (map %d)", p.x * 100, p.y * 100, p.map))
    end
end)

-- Every spot Flow knows on your continent, nearest first in a straight line.
local function known(me)
    local N, zones, out = ns.nav, ns.mapZoneLevels.ZONES, {}
    local function add(s, learned)
        local cont, wx, wy = N:ToWorld(s.map, s.x, s.y)
        if not wx or cont ~= me.cont then return end
        local zone = N.ZoneOf(s.map)
        local yd = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
        out[#out + 1] = { key = string.format("%d:%.3f:%.3f", s.map, s.x, s.y), learned = learned, zone = zone, need = FS.Need(zone, zones),
            yd = yd, pt = { map = s.map, x = s.x, y = s.y, cont = cont, wx = wx, wy = wy } }
    end
    for _, s in ipairs(db()) do add(s, true) end
    for _, name in ipairs(ns.places:TrainersFor("Fishing")) do
        for _, s in ipairs(ns.places:Points(name)) do add(s, false) end
    end
    table.sort(out, function(a, b) return a.yd < b.yd end)
    return out
end

-- With no spot to name: the zone nearest you (by its middle) whose water you can fish.
local function nearestZone(rank, me)
    local N, best, zone = ns.nav, nil, nil
    for id, z in pairs(ns.mapZoneLevels.ZONES) do
        if z[4] and rank >= z[4] and z[2] then   -- (not a city)
            local cont, wx, wy = N:ToWorld(id, 0.5, 0.5)
            if wx and cont == me.cont then
                local d = (wx - me.wx) ^ 2 + (wy - me.wy) ^ 2
                if not best or d < best then best, zone = d, id end
            end
        end
    end
    return zone
end

local answer, answerAt, answerFor, heading
function FS.Forget() answer = nil end

local function zoneName(zone)
    local z = zone and ns.mapZoneLevels.ZONES[zone]
    return z and z[1] or (ns.nav.ZoneNameOf and zone and ns.nav.ZoneNameOf(zone)) or "this zone"
end

local function find(rank)
    local N = ns.nav
    local me = N:PlayerPos()
    if not (me and me.wx) then return nil end
    local zones = ns.mapZoneLevels.ZONES
    local here = N.ZoneOf(me.map)
    local hereNeed = FS.Need(here, zones)
    -- Your own skill isn't enough here: is it with what's on you, or what you could put on? Then it's here and nowhere else.
    local FK = ns.fishSkill
    local k = hereNeed and FK.Here(rank, here) or nil
    local way = k and k.way and k.way.use and k.way or nil
    local canHere = hereNeed ~= nil and (k == nil and rank >= hereNeed or k ~= nil and (k.way == nil or way ~= nil))
    local stay = canHere and rank < hereNeed
    local speed = N.TripSpeed()
    local list, looked, spotHere = known(me), 0, false
    for _, e in ipairs(list) do
        e.sec = e.yd / speed
        if e.zone == here then e.have = canHere and math.max(rank, hereNeed or 0) or nil
        elseif stay then e.have, e.need = -1, e.need or 1   -- (not another zone's)
        else e.have = FK.Water(rank, e.sec) end
        if FS.Can(e, rank) then
            if e.zone == here then spotHere = true end
            if looked < FS.LOOK and ns.transit then
                looked = looked + 1
                local ok, trip = pcall(ns.transit.Now, me, e.pt, e.yd, speed)
                if ok and trip and trip.sec and trip.sec < e.sec then e.sec = trip.sec end
            end
        end
    end
    local details = {}
    if hereNeed and not canHere then
        details[1] = string.format("The water in %s asks for Fishing %d; yours is %d.", zoneName(here), hereNeed, rank)
    elseif way then
        details[1] = string.format("The water here asks for Fishing %d; yours is %d. %s.", hereNeed, rank + k.bonus, FK.Words(way))
        details[2] = FK.Lines(k)[1][1]
    elseif stay then
        details[1] = string.format("The water here asks for Fishing %d: yours is %d, and %d with what's on you now.", hereNeed, rank, rank + k.bonus)
    end
    local buy = way and way.buy and way.use[#way.use] or nil
    local e = FS.Choose(list, rank, heading)
    if canHere and not spotHere and (stay or not e or e.sec > FS.ANY_WATER) then
        heading = nil
        details[#details + 1] = (stay and "Flow" or "Your skill can fish here, but Flow") .. " doesn't know a spot in this zone yet. Catch something once and it remembers the place."
        return { points = { me }, anywhere = true, where = "any water in " .. zoneName(here), details = details, buy = buy }
    end
    if e then
        heading = e.key
        details[#details + 1] = e.learned and "You've caught fish there before."
            or "A guess: a fishing trainer stands there, and they're mostly by the water. Catch something and Flow remembers the place."
        if canHere and e.zone ~= here then details[#details + 1] = "Any water where you are now does too." end
        return { points = { e.pt }, where = zoneName(e.zone), details = details, buy = buy }
    end
    heading = nil
    local zone = nearestZone(rank, me)
    if zone then
        local cont, wx, wy = N:ToWorld(zone, 0.5, 0.5)
        details[#details + 1] = "Flow doesn't know a spot there yet: the arrow leads to the middle of the zone. Fish at any water you pass."
        return { points = { { map = zone, x = 0.5, y = 0.5, cont = cont, wx = wx, wy = wy } }, where = "any water in " .. zoneName(zone), details = details }
    end
    return { points = {}, details = details, blockedBy = "Flow knows no water on this continent your skill can fish" }
end

function FS.Spots(rank)
    local now = GetTime()
    local sig = rank .. "|" .. ns.fishSkill.Sig(ns.fishSkill.Here(rank))   -- (a food eaten, a lure bought: another answer)
    if answer and answerFor == sig and now - answerAt < FS.KEEP then return answer end
    answer, answerAt, answerFor = find(rank), now, sig
    return answer
end
ns:Register("profSpots", "Fishing", function(rank) return FS.Spots(rank) end)

-- For the diagnostics.
function FS.Lines()
    local out = { string.format("fishing spots learned from your catches: %d%s", #db(), IsFishingLoot and "" or " (this game has no IsFishingLoot: none can be learned)") }
    if answer then out[2] = string.format("  the last answer, at Fishing %s: %s%s", tostring(answerFor), tostring(answer.where or answer.blockedBy), heading and (" (" .. heading .. ")") or "") end
    for _, l in ipairs(ns.fishSkill.Diag()) do out[#out + 1] = l end
    return out
end
