-- Flight paths to learn as you pass.
--
-- tools\route-check.ps1 (0.35.198) on a level 13 druid's route: five flight
-- masters within 160 yards of a step, none of them learned, and no step for
-- any ("flight path not learned, 43 yd from a step on your route"). A flight
-- path costs nothing but the few steps to its master, and every later trip
-- through that town is shorter for it.
--
-- So the route gets "Learn the flight path: <name>" for each flight master
-- Flow can find on your continent whose path you don't have. They're
-- optional steps: the planner takes one only when it's close to the way
-- you're going anyway (its usual detour limit), never as a trip of its own.
-- A path counts as learned once you've opened that master's flight map (Flow
-- remembers who you talked to, per character), or when one of the flight
-- points you know lies where they stand.
--
-- Its own kind of step on the route ("Flight paths to learn"): untick it in
-- the Flow menu, Route includes.

local _, ns = ...
local FP = {}
ns.flightPaths = FP

FP.SAME = 250    -- yards: a flight point you know this close to a flight master is theirs
FP.MAX = 30      -- flight masters looked at (the nearest)
FP.KEEP = 5      -- seconds the list is kept (steps are collected often)

-- Pure: is this flight master's path one you have? talked: [name] = true for
-- the ones whose map you've opened; known: your flight points ({ cont, wx,
-- wy } each); fm: { name, cont, wx, wy }.
function FP.Level() return UnitLevel and tonumber(UnitLevel("player")) or 0 end
-- Pure: is this "no flight path here" note still holding the step back? rec:
-- { level = your level when they had none } (true: an older note, from before
-- Flow kept the level: it no longer holds, so they are asked once more).
function FP.Waits(rec, level)
    if not rec then return false end
    if type(rec) ~= "table" then return false end
    return (level or 0) <= (rec.level or 0)
end
function FP.Learned(fm, talked, known, same)
    if talked and talked[fm.name] then return true end
    -- ("Seikwa did not have a flight path for me, though you suggested
    -- learning it": you talked to them and no flight map came. Not again
    -- at this level: FP.Waits.)
    if ns.db and ns.db.flightNone and FP.Waits(ns.db.flightNone[fm.name], FP.Level()) then return true end
    same = same or FP.SAME
    for _, k in pairs(known or {}) do
        if k.cont == fm.cont and k.wx and fm.wx then
            local dx, dy = k.wx - fm.wx, k.wy - fm.wy
            if dx * dx + dy * dy <= same * same then return true end
        end
    end
    return false
end

-- Pure: the steps for a list of flight masters (S:All: { name, map, x, y,
-- cont, wx, wy }): one for each not learned, a name once.
-- here: where you are ({ map, cont, wx, wy }); a flight master on your map
-- within FP.HERE yards is a step in its own right, not only "when it's on
-- the way": "I'm in Orgrimmar and it isn't telling me to learn the flight
-- path while I'm here, and I think it should" (0.35.212; it stood 440 yd
-- off, past the 250 yd an optional step may add).
FP.HERE = 800
FP.URGENT = 300   -- (0.35.624) yards: a flight master you don't have this near is the next step
function FP.IsHere(fm, here, reach)
    if not (here and fm.map and fm.map == here.map and fm.cont == here.cont and fm.wx and here.wx) then return false end
    local dx, dy = fm.wx - here.wx, fm.wy - here.wy
    return dx * dx + dy * dy <= (reach or FP.HERE) ^ 2
end
-- (0.35.764) Only a flight master within FP.REACH yards of you: "I just landed in Booty Bay ... I
-- learned that, and then it's telling me now to go learn the flight path Bagruk. This thing is like way
-- up in Searing Gorge ... then it tells me to learn the flight path at Gorkas. That's way up in the
-- Hinterlands. That's what's on my shortest route right now." A path to learn is worth a few steps off
-- your way, never a trip across the continent; the ones further off come onto the route as you near them.
-- Pure: yards from you when it's past the reach, else nil (nil too when either place isn't known).
FP.REACH = 2000
function FP.TooFar(fm, here, reach)
    if not (here and here.wx and fm and fm.wx) then return nil end
    if fm.cont ~= here.cont then return 99999 end
    local d = math.sqrt((fm.wx - here.wx) ^ 2 + (fm.wy - here.wy) ^ 2)
    return d > (reach or FP.REACH) and math.floor(d + 0.5) or nil
end
-- stops: where you hand a quest in on this trip ({ cont, wx, wy }): a flight master within FP.HERE of one is learned in the same stop,
-- however far off it is now (26.53.154: "a quest that leads out of a zone").
function FP.AtStop(fm, stops)
    for _, s in ipairs(stops or {}) do
        if fm.wx and s.wx and s.cont == fm.cont and (fm.wx - s.wx) ^ 2 + (fm.wy - s.wy) ^ 2 <= FP.HERE ^ 2 then return true end
    end
    return false
end
function FP.Goals(list, talked, known, here, stops)
    local out, seen = {}, {}
    FP.tooFar = {}   -- ("Bagruk 5210 yd": the diagnostics' flight line)
    for _, fm in ipairs(list or {}) do
        if fm.name and not seen[fm.name] and not FP.Learned(fm, talked, known) then
            seen[fm.name] = true
            local stop = FP.AtStop(fm, stops)
            local far = not stop and FP.TooFar(fm, here)
            if far then FP.tooFar[#FP.tooFar + 1] = string.format("%s %d yd", fm.name, far) end
            local close = stop or not far and FP.IsHere(fm, here)
            if not far then
                out[#out + 1] = {
                    key = "flightpath:" .. fm.name, kind = "flight", optional = (not close) or nil, weight = close and 0.8 or 1,
                    urgentYards = FP.URGENT,   -- (0.35.624: within reach, it's your next step: "it's not suggesting I get the flight path first")
                    npcs = { fm.name }, points = { { map = fm.map, x = fm.x, y = fm.y } },
                    title = "Flight path", text = "Learn the flight path: " .. fm.name,
                    because = stop and not FP.IsHere(fm, here) and "You don't have this flight path yet, and you hand a quest in beside it."
                        or "You don't have this flight path yet, and it's near you.",
                    details = { "You don't have this flight path yet. Talk to " .. fm.name .. " once: it's free, and later trips through here are shorter for it.",
                                "Only on the route while it's close to the way you're going anyway." },
                }
            end
        end
    end
    return out
end

-- Pure: the list without the NPCs who carry you somewhere themselves (the
-- "ride" registry, Rides.lua: Silva Fil'naveth and Bunthen Plainswind fly
-- druids out of Moonglade). They have no flight path to learn: "I cannot
-- learn the Silva flight path; can you stop telling people to learn it?"
-- (0.35.218). The quest data flags them as flight masters all the same.
function FP.NotRides(list, isRide)
    local out = {}
    for _, fm in ipairs(list or {}) do
        if not (fm.name and isRide and isRide(fm.name)) then out[#out + 1] = fm end
    end
    return out
end

-- Where the finished quests on your route are handed in.
function FP.Stops()
    local out = {}
    for _, g in ipairs(ns.nav and ns.nav:Goals() or {}) do
        if g.finished and g.key:find(":done$") then for _, pt in ipairs(g.points or {}) do if pt.wx then out[#out + 1] = pt end end end
    end
    return out
end

local cache = { at = 0, goals = nil }
ns:Register("navGoal", "flightpath", {
    collect = function()
        local now = GetTime()
        if cache.goals and now - cache.at < FP.KEEP then return cache.goals end
        local S = ns.services
        if not (S and S.All) then return nil end
        local ok, list = pcall(S.All, S, "flight", FP.MAX)
        if not ok then return nil end
        -- (Without the druids' own flyers in Moonglade: FP.NotRides.)
        list = FP.NotRides(list, function(name) return ns:Get("ride", name) ~= nil end)
        cache.list = list   -- (FP.Lines)
        cache.at, cache.goals = now, FP.Goals(list, ns.db.flightTalked, ns.db.flights, ns.nav and ns.nav:PlayerPos() or nil, FP.Stops())
        return cache.goals
    end,
})

-- (0.35.807: under "Flight paths" with the flights on the route, FlightStep.lua.)
ns:Register("routeKind", "flightpaths", { order = 65, default = true, group = "flights",
    label = "Ones to learn (when you pass one)", short = "flight paths to learn",
    tip = "A step at a flight master whose path you don't have, when it's close to the way you're going anyway. Free, and it shortens every later trip.",
    match = function(g) return g.provider == "flightpath" end })

-- You opened a flight master's map: you have their path now.
ns:OnLoad(function(saved) saved.flightTalked = saved.flightTalked or {} end)
ns:PerCharacter("flightTalked")
function FP.Talked(name)
    if type(name) ~= "string" or name == "" then return false end
    ns.db.flightTalked[name] = true
    cache.goals = nil
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a flight master spoken to") end
    return true
end
ns:On("TAXIMAP_OPENED", function()
    local who = UnitName and (UnitName("npc") or UnitName("target"))
    who = ns.api.Safe(who)
    if who then FP.Talked(who) end
end)
-- You talked to someone Flow took for a flight master and no flight map
-- opened within a few seconds: they have no flight path for you yet. Their
-- step goes until you've gained a level, then it's offered again ("Seikwa
-- only becomes the flight master after some quests or events, so don't
-- remove her entirely": Flow can't see which quest opens her, so it asks
-- once per level; per character).
ns:OnLoad(function(saved)
    saved.flightNone = saved.flightNone or {}
    -- Notes from before 0.35.203 were for good: give them a level of 0, so
    -- they're asked about again.
    for name, rec in pairs(saved.flightNone) do
        if rec == true then saved.flightNone[name] = { level = 0 } end
    end
end)
ns:PerCharacter("flightNone")
FP.WAIT = 3
function FP.NoPath(name)
    if type(name) ~= "string" or name == "" or ns.db.flightTalked[name] then return false end
    ns.db.flightNone[name] = { level = FP.Level(), at = time() }
    cache.goals = nil
    ns:Print(name .. " has no flight path for you yet: Flow will try them again when you've gained a level.")
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a flight master spoken to") end
    return true
end
local function talkedTo()
    local who = ns.api.Safe(UnitName and UnitName("npc"))
    if not who or not cache.goals then return end
    local mine = false
    for _, g in ipairs(cache.goals) do if g.key == "flightpath:" .. who then mine = true end end
    if not mine then return end
    C_Timer.After(FP.WAIT, function()
        if not ns.db.flightTalked[who] then FP.NoPath(who) end
    end)
end
ns:On("GOSSIP_SHOW", talkedTo)
ns:On("MERCHANT_SHOW", talkedTo)
ns:On("QUEST_GREETING", talkedTo)

function FP._Forget() cache.goals = nil end   -- (tests)

-- (0.35.764) The diagnostics' line: the paths to learn on the route, those left out as too far, and
-- for each step what the planner's "by flight" cost makes of it from where you are (Nav.TravelYards),
-- so a far step that still came first can be read back.
function FP.Lines()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    local out = { string.format("Flow: flight paths to learn: %d on the route (within %d yd of you)", #(cache.goals or {}), FP.REACH) }
    for _, g in ipairs(cache.goals or {}) do
        local pt = g.points and g.points[1]
        local cont, wx, wy
        if pt and N and N.ToWorld then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
        local yd = (p and wx and cont == p.cont) and math.floor(math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2) + 0.5) or nil
        local air = (p and wx and N.TravelYards) and N.TravelYards(p, { cont = cont, wx = wx, wy = wy }) or nil
        out[#out + 1] = string.format("  %s: %s, %s%s", tostring(g.text), yd and (yd .. " yd") or "where unknown",
            g.optional and "only when on the way" or "a step of its own", air and string.format(", by flight %d yd", math.floor(air + 0.5)) or "")
    end
    if FP.tooFar and #FP.tooFar > 0 then out[#out + 1] = "  too far to be a step: " .. table.concat(FP.tooFar, ", ") end
    return out
end
