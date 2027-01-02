-------------------------------------------------------------------------------
-- Flow - Nav/FocusPick.lua
-- Auto's arithmetic (26.52.85): which zone is worth doing next, and which steps belong on the route. All pure: tables
-- in, tables out; FocusMode.lua reads the game and calls it. docs/proposals/AUTO-MODE.md says how it all fits.
--
-- A zone is worth its XP a minute, the way there included:
--   XP       the quests to take there now, those in your log that are done there, half of what opens after another quest,
--            the finished ones to hand in there, and FK.NEED quests' worth for each quest there that something needs
--   minutes  the way there (Flow's own travel costs), FK.QUEST_MIN a quest, FK.HAND_MIN a hand-in
-- Givers close together, mobs close together and quests for a group count as they do for "suggested" (WhereNext.lua).
-- It's asked only when there's no zone, when one is done, or when you say so: a better one never moves you.
-- Which comes first of the zones you ticked yourself is FK.Order, and where you stand comes first in both (26.53.216).
-------------------------------------------------------------------------------

local _, ns = ...
local FK = {}
ns.focusPick = FK

FK.RUN = 420         -- yards a minute, on foot
FK.QUEST_MIN = 6     -- minutes a quest takes, the way from one to the next included
FK.HAND_MIN = 1      -- and a hand-in once you're there
FK.AFTER = 0.5       -- a quest that waits for another counts as this much of one
FK.NEED = 2          -- a quest something needs (your class, a run you ticked...) is worth this many
FK.LEAST = 5         -- quests a zone needs that you can do now, while there's one with as many (as many as W.SUGGEST_MIN)
FK.FEW = 6           -- a zone with fewer than this to do now gets a second one beside it
FK.GAIN = 1.5        -- another zone must be worth this many times the one you're in before Flow sends you there
FK.NO_WAY = 60000    -- yards a zone no way is known to counts as (PlanStops.lua's PS.NO_WAY)

-------------------------------------------------------------------------------
-- Which zone
-------------------------------------------------------------------------------
-- Pure: a zone's worth. z = { take, takeXP, after, afterXP, log, logXP, hand, handXP, need, places, biggest, quests,
--   spacing, elites, yards (the way there; nil: none known) }; full: what a quest at your level pays
-- -> XP a minute, and { xp, minutes, travel, now (quests to do now) }
function FK.Weigh(z, full)
    local W = ns.whereNext
    local now = (z.take or 0) + (z.log or 0)
    local n = z.quests or 0
    local work = (z.takeXP or 0) + (z.logXP or 0) + FK.AFTER * (z.afterXP or 0)
    if n > 0 and (z.biggest or 0) / n >= 0.5 then work = work * 1.2 end
    if z.spacing and z.spacing <= W.CLOSE_YD then work = work * 1.1 end
    if n > 0 and (z.elites or 0) / n >= 0.3 then work = work * 0.8 end
    local xp = work + (z.handXP or 0) + FK.NEED * (z.need or 0) * (full or 0)
    local travel = (z.yards or FK.NO_WAY) / FK.RUN
    local minutes = travel + FK.QUEST_MIN * (now + FK.AFTER * (z.after or 0)) + FK.HAND_MIN * (z.hand or 0)
    return xp / math.max(1, minutes), { xp = xp, minutes = minutes, travel = travel, now = now }
end

-- Pure: may a zone be picked at all? skip: { [zone] = why } (you said no, or nothing could be done there); later: what
-- waits for another quest and the hand-ins count too
function FK.Can(z, least, skip, later)
    if skip and skip[z.zone] then return false end
    local now = (z.take or 0) + (z.log or 0)
    return now > 0 and now + (later and (z.after or 0) + (z.hand or 0) or 0) >= least
end
-- The bars a first zone must pass, the next one only when no zone passes: enough to do now; enough with what opens
-- later; anything. (By XP a minute alone a zone with 2 quests to do won over one with 10 that each paid a little less,
-- and its later quests were only a promise: a focus that's over in ten minutes is another trip.)
FK.BARS = { { least = FK.LEAST }, { least = FK.LEAST, later = true }, { least = 1 } }

-- Pure: is there anything in a zone for you now: a quest to take or do, or one to hand in?
function FK.Pays(z) return (z.take or 0) + (z.log or 0) + (z.hand or 0) > 0 end
-- Pure: the zones you ticked, in the order Flow takes you through them (26.53.216: "it just starts at the lowest levels, whatever the
-- biggest group of the lowest level quests are, and takes me through them all").
--   1. the one you're in;  2. the one being worked: it's finished before the next;
--   3. the lowest level (z.level: the middle of its quests you can do now), the most quests to do now when two are level.
-- One with nothing for you now comes after all of those. o = { here = zone, work = zone }; either may be nil
function FK.Order(list, o)
    local out = {}
    for i, z in ipairs(list or {}) do out[i] = z end
    local function rank(z)
        if not FK.Pays(z) then return 4 end
        return z.zone == o.here and 1 or z.zone == o.work and 2 or 3
    end
    local function now(z) return (z.take or 0) + (z.log or 0) end
    table.sort(out, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        local la, lb = a.level or math.huge, b.level or math.huge
        if la ~= lb then return la < lb end
        if now(a) ~= now(b) then return now(a) > now(b) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- Pure: does Flow keep you in the zone you're in rather than send you to `best`? While it has something to do now and a fair
-- amount with what opens after it, only a clear gain is worth the trip. (Arathi Highlands at 585 XP a minute, 4 quests now and
-- 11 after them, lost to Dustwallow Marsh at 684, twelve minutes away.)
function FK.Stays(here, best, skip)
    return here ~= nil and best ~= nil and FK.Can(here, 1, skip) and FK.Can(here, FK.LEAST, skip, true) and best.rate < here.rate * FK.GAIN
end

-- Pure: the zones in order, the best first (z.rate and z.of set on each), and the ones to work: one, or two when the
-- first has little to do and the second is on the same continent.
-- o = { full, skip, here = the zone you're in, picks = { [zone] = any } yours (nil: Flow picks), work = the one being worked }
-- -> { zone picked first, second or nil }, ranked
function FK.Pick(list, o)
    local ranked = {}
    for _, z in ipairs(list or {}) do
        z.rate, z.of = FK.Weigh(z, o.full)
        ranked[#ranked + 1] = z
    end
    table.sort(ranked, function(a, b)
        if a.rate ~= b.rate then return a.rate > b.rate end
        return tostring(a.name) < tostring(b.name)
    end)
    local out, from, skip = {}, ranked, o.skip
    if o.picks then   -- (yours: only those, in their own order)
        from, skip = {}, nil
        for _, z in ipairs(ranked) do if o.picks[z.zone] then from[#from + 1] = z end end
        from = FK.Order(from, o)
        out[1] = from[1]
    end
    for _, bar in ipairs(FK.BARS) do
        for _, z in ipairs(from) do if not out[1] and FK.Can(z, bar.least, skip, bar.later) then out[1] = z end end
    end
    if not o.picks then
        for _, z in ipairs(ranked) do if z.zone == o.here and FK.Stays(z, out[1], skip) then out[1] = z break end end
    end
    if out[1] and out[1].of.now < FK.FEW then
        for _, z in ipairs(from) do
            if not out[2] and z ~= out[1] and z.cont ~= nil and z.cont == out[1].cont and FK.Can(z, FK.LEAST, skip, true) then out[2] = z end
        end
    end
    return out, ranked
end

-- Pure: why a zone was picked, for its line and tooltip: "14 quests at your level, about 31k XP, 6 minutes away".
function FK.Why(z)
    local W, of, parts = ns.whereNext, z.of or {}, {}
    parts[1] = string.format("%d quest%s at your level now", of.now or 0, of.now == 1 and "" or "s")
    if (z.after or 0) > 0 then parts[#parts + 1] = z.after .. " more after them" end
    if (z.hand or 0) > 0 then parts[#parts + 1] = z.hand .. " to hand in" end
    if (z.need or 0) > 0 then parts[#parts + 1] = z.need .. " you need for something" end
    parts[#parts + 1] = "about " .. W.Short(of.xp or 0) .. " XP"
    if z.yards then parts[#parts + 1] = (of.travel or 0) < 1 and "you're there" or string.format("about %d min away", math.floor(of.travel + 0.5)) end
    return table.concat(parts, ", ")
end
-- Pure: its numbers, for the diagnostics.
function FK.Line(z)
    local of = z.of or {}
    return string.format("%s: %d XP a minute = %s XP / %d min (%s min of it the way there); now %d to take (%s XP) + %d in your log (%s XP), %d after others (%s XP), %d to hand in (%s XP), %d needed%s%s%s",
        tostring(z.name), math.floor((z.rate or 0) + 0.5), ns.whereNext.Short(of.xp or 0), math.floor((of.minutes or 0) + 0.5),
        z.yards and tostring(math.floor((of.travel or 0) + 0.5)) or "no way known, counted as " .. math.floor((of.travel or 0) + 0.5),
        z.take or 0, ns.whereNext.Short(z.takeXP or 0), z.log or 0, ns.whereNext.Short(z.logXP or 0), z.after or 0, ns.whereNext.Short(z.afterXP or 0),
        z.hand or 0, ns.whereNext.Short(z.handXP or 0), z.need or 0,
        (z.quests or 0) > 0 and (z.biggest or 0) / z.quests >= 0.5 and "; givers together" or "",
        z.spacing and z.spacing <= ns.whereNext.CLOSE_YD and "; mobs together" or "",
        (z.quests or 0) > 0 and (z.elites or 0) / z.quests >= 0.3 and "; many elites" or "")
end

-- Pure: is a zone done? left: steps there you can do now; take: quests to take there now; state: { at, gen } since when
-- nothing is left (nil: something was); now, gen: the clock and how often the route was gathered.
-- -> "done", "stuck" (quests to take, but no step for them), or nil; and the state to keep
function FK.Done(left, take, state, now, gen, o)
    if left > 0 then return nil, nil end
    state = state or { at = now, gen = gen }
    local secs, looks = now - state.at, gen - state.gen
    if take == 0 and looks >= o.looks and secs >= o.secs then return "done", state end
    if looks >= o.looks and secs >= o.stuck then return "stuck", state end
    return nil, state
end

-------------------------------------------------------------------------------
-- Which steps
-------------------------------------------------------------------------------
-- Pure: does a quest pay less than its full XP for being far below you? The limits are the route's own: a quest to pick
-- up more than LOW_QUEST_BELOW under you (Nav.lua), one in your log from where its XP goes down (XpValue.lua X.Share).
function FK.Low(level, mine, pickup)
    if not (level and mine) or level <= 0 then return false end
    if pickup then return level < mine - ns.nav.LOW_QUEST_BELOW end
    return ns.xpValue.Share(level, mine) < 1
end

-- Pure: is a quest's step on the route? s = { pickup, finished, level, mine (your level), zone (where the step is), city,
--   cont, myCont, purpose (Purpose.lua's answer), unpicked (a dungeon you haven't ticked), battleground }
-- c = { zones = { [zone] = true } (being worked), area (the zone you're finishing), low (your Low-level quests tick: one far below you
--   is a quest like any other in those two, and nowhere else) }
-- -> "zone" | "area" | "need" | "city" | "way" (only when it's on the way) | "other", or nil and why not:
--    "run", "low", "sea", "zone", "come"
-- (26.53.314) s.come: for the dungeon Auto has in mind (AutoDungeons.lua): "own", one of its quests: taken where you are or in a city
-- here ("come"), and done with the run; "before": one that opens one of those: a quest like any other, and in the zone worked or the
-- area it counts though it's far below you. s.takes: there's room for one more. Never worth a trip: a weaker reason than the others.
function FK.Judge(s, c)
    if s.battleground then return "other" end   -- (its own tick decides)
    local here = s.zone ~= nil and (c.zones[s.zone] and "zone" or (s.zone == c.area and "area")) or nil
    if s.finished then
        if here then return here end
        -- (One that gets you on with something needed is worth the trip: the next part comes only once it's handed in. A run's
        -- own quest, done, isn't: the run is behind you.)
        local p = s.purpose
        if p and p.code ~= "xp" and not (p.code == "run" and p.ahead == 0) then return "need" end
        if s.cont ~= nil and s.myCont ~= nil and s.cont ~= s.myCont then return nil, "sea" end
        return "way"
    end
    if s.come == "own" then
        local sea = s.cont ~= nil and s.myCont ~= nil and s.cont ~= s.myCont
        if s.pickup and s.takes and (here or s.city and not sea) then return "come" end
        return nil, "come"
    end
    if s.unpicked then return nil, "run" end
    if s.purpose and s.purpose.code ~= "xp" then return "need" end
    if FK.Low(s.level, s.mine, s.pickup) then
        if s.purpose and here then return "need" end
        if s.come and here and (s.takes or not s.pickup) then return "come" end
        if not (c.low and (here == "zone" or here and not s.pickup)) then return nil, "low" end
    end
    if s.pickup then
        if s.city then return "city" end   -- (which of a city's quests ride along: Nav.lua N.CityRiders)
        if here == "zone" then return "zone" end
        return nil, "zone"
    end
    if here then return here end
    return nil, "zone"
end

-- Pure: the one rule about leaving. While there's a quest step you can do in the area you're in, every step elsewhere
-- waits, whatever else holds or weighs. What may break it: FK.BREAKS. (Full bags, broken gear and the like are put first
-- by N:Options before this is asked, and so is a step you picked.)
--   goals: the route's steps; zone: the area; zoneOf(map); questOf(key); near(goal) -> is it right beside you
-- -> { [key] = true } what holds you, { [key] = true } what waits, how many quests hold; nil: nothing holds you here
FK.BREAKS = { "you picked it", "full bags or broken gear", "something your level opens (your trainer, a mount)" }
function FK.Split(goals, zone, zoneOf, questOf, near)
    if zone == nil then return nil end
    local here, away, byKey, quests, n = {}, {}, {}, {}, 0
    for _, g in ipairs(goals or {}) do
        byKey[g.key] = g
        local inside, placed = false, false
        for _, pt in ipairs(g.points or {}) do
            placed = true
            if pt.map and zoneOf(pt.map) == zone then inside = true end
        end
        if inside and questOf(g.key) and not g.optional then here[g.key] = true
        elseif g.toCont ~= nil then away[g.key] = true   -- (a crossing leaves the area wherever it's boarded)
        elseif placed and not (inside or g.milestone or g.anywhere or near(g)) then away[g.key] = true end
    end
    -- (A step here that waits for one elsewhere can't hold you.)
    local changed = true
    while changed do
        changed = false
        for key in pairs(here) do
            for _, dep in ipairs(byKey[key].deps or {}) do
                if away[dep] then here[key] = nil; away[key] = true; changed = true break end
            end
        end
    end
    for key in pairs(here) do
        local id = questOf(key)
        if not quests[id] then quests[id] = true; n = n + 1 end
    end
    if n == 0 then return nil end
    return here, away, n
end

-- Pure: the area you're in. It's the zone you're in, but walking through one on the way to a step doesn't change it (a zone
-- you only pass would hold you there: a broken promise): it does after `settle` seconds in a zone your next step is in, or
-- `out` seconds while that step is anywhere else.
--   st = { zone, next, since } (nil at first), now; zone: where you are (nil: not known, or flying); lead: the zone of
--   the route's next step -> the state to keep
-- (26.53.291) o.carried: you brought yourself here, and not for the route (Carried.lua: your own hearthstone, a portal, a flight of your
-- choice). That's no walking through: it's the area at once, unless the next step is in a third zone.
function FK.Area(st, zone, lead, now, o)
    if not st or st.zone == nil then return { zone = zone } end
    if zone == nil or zone == st.zone then return { zone = st.zone } end
    if o.carried and (lead == nil or lead == zone or lead == st.zone) then return { zone = zone } end
    local since = st.next == zone and st.since or now
    if now - since >= ((lead == nil or lead == zone) and o.settle or o.out) then return { zone = zone } end
    return { zone = st.zone, next = zone, since = since }
end
