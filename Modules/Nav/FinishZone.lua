-------------------------------------------------------------------------------
-- Flow - Nav/FinishZone.lua
-- "Finish the selected zones first": one zone at a time, and what you started before anything new.
--
-- "I have all of these unfinished quests spread all over and I'd like to clean them up ... the whole point of the
-- checkbox that we added to select to finish an area should have been cleaning these up before we left."
-- Nine zones ticked, 27 quests in the log, seven of them to do in Stranglethorn Vale where the hearthstone was set. The
-- setting made one heap of the ticked zones, new quests and started ones alike, so what lay nearest came first: five quests
-- to pick up in Desolace, a zone without one of theirs, and one in Ashenvale. And the way over the sea waited for all of
-- those (Crossings.lua: any step in a picked zone holds it), so the log grew from 27 to 35 on the way to finishing nothing.
--
-- With the setting on, and nothing else choosing the route (FZ.On):
--
--   1. One zone is being finished (FZ.Choose): the one you're in while a quest of yours can be done there, else the one with
--      the most of them, less one for every FZ.QUEST_YARDS of way. It stays that one until nothing is left to do now. What's
--      too hard, or waits for a level, a group, a dungeon or a step elsewhere, doesn't keep it open (FZ.Tally). After the
--      zones you ticked come the others where a quest of yours can be done, the same way.
--   2. Started before new (FZ.HoldNew): a quest to pick up in a zone where nothing of yours is under way waits, held with
--      its reason like LeanLog.lua's. Not one that a quest in your log, your class or your next dungeon needs, one you put
--      first, or one from a giver right here that's done in the zone being finished or beside you.
--   3. Its steps come first (FZ.Split, for the planner's here and away). A finished quest that costs FZ.HAND_IN yards more on
--      the way, or a started one that costs FZ.ON_WAY, isn't passed by.
--   4. Before a crossing (FZ.CrossAsk, asked by C.Holds): what's left of the zone being finished, and every quest you started
--      on this side that costs no more than coming back for it (half as much again when it's finished). New ones never hold it.
--
-- The costs are the planner's own (C.OnwardFn: on foot, by your flights, by a ride). A step you're on your way to stays
-- (FZ.Under), and so does everything you picked yourself.
-------------------------------------------------------------------------------

local _, ns = ...
local FZ = {}
ns.finishZone = FZ

FZ.QUEST_YARDS = 1500   -- yards of way that weigh as much as one quest more to do there (about 3 and a half minutes on foot)
FZ.HAND_IN = 1500       -- yards out of your way a finished quest is handed in on the way for
FZ.ON_WAY = 600         -- and a started one done for (a minute and a half on foot)
FZ.STAYS = 1.5          -- once on the way, it stays that until it costs this many times as much
FZ.DONE_WORTH = 1.5     -- before a crossing: a finished quest is worth this many times the way of a started one
FZ.SETTLE = 60          -- seconds in another of your zones before it's the one being finished
FZ.BESIDE = 150         -- yards: a giver this near is right here (Nav.lua's BRIEF)
FZ.PRICE = 12           -- steps whose way is priced for one plan
FZ.RIDE = 1700          -- yards one zeppelin or boat is worth (half of C.RIDE_BACK)

local dist = ns.api.Dist
local floor, min = math.floor, math.min
local NONE = {}

-- quest steps by key: "123:1", "123:done" -> 123; "pickup:123" -> 123, true
local function questOf(key)
    if type(key) ~= "string" then return nil end
    local id = key:match("^(%d+):")
    if id then return tonumber(id), false end
    id = key:match("^pickup:(%d+)$")
    if id then return tonumber(id), true end
    return nil
end
FZ.QuestOf = questOf
local function isQuest(key) return type(key) == "string" and (questOf(key) ~= nil or key:find("^help:") ~= nil) end

-------------------------------------------------------------------------------
-- Pure: which zone a step is in, and what can be done where
-------------------------------------------------------------------------------
-- Pure: a step's zone: `now` or `here` when it has a place there, else its first place's.
function FZ.ZoneOf(g, zoneOf, now, here)
    local first, inHere
    for _, pt in ipairs(g.points or NONE) do
        local z = pt.map and zoneOf(pt.map) or nil
        if z then
            if z == now then return z end
            if z == here then inHere = true end
            first = first or z
        end
    end
    return inHere and here or first
end

-- Pure: what's to do now in each zone.
--   list: the steps that may be on the route; known: { [key] = step } every one Flow has, held and skipped ones too;
--   held: the held ones; o: { zoneOf(map), now = the zone being finished, here = the one you're in, cont = your continent,
--   crosses = { [cont] = true } continents a crossing on the route goes to, level = yours, skip = { [quest] = true } }
-- -> { [zone] = { zone, n = quests of yours to do now, ids, finished, hard = too hard for now, new = to pick up there now,
--      spots } }
function FZ.Tally(list, known, held, o)
    local X = ns.xpValue
    local on, zones, ready, out = {}, {}, {}, {}
    for _, g in ipairs(list) do on[g.key] = g end
    local function zone(g)
        local z = zones[g]
        if z == nil then z = FZ.ZoneOf(g, o.zoneOf, o.now, o.here) or false; zones[g] = z end
        return z
    end
    local function row(z)
        local r = out[z]
        if not r then r = { zone = z, n = 0, ids = {}, finished = 0, hard = 0, hardIds = {}, new = 0, spots = {} }; out[z] = r end
        return r
    end
    -- Can it be done now, in its own zone? What it waits for has to be on the route, and there too.
    local function can(g)
        local r = ready[g]
        if r ~= nil then return r end
        ready[g] = true   -- (two that wait for each other)
        r = true
        for _, key in ipairs(not g.finished and g.deps or NONE) do
            if not (g.softDeps and g.softDeps[key]) then
                local d = on[key]
                if d and not d.before and not d.toHand then   -- (its things wait in a bank on the way: BankFetch.lua)
                    if isQuest(key) and zone(d) ~= zone(g) or not can(d) then r = false break end
                elseif not d and known and known[key] then r = false break end
            end
        end
        ready[g] = r
        return r
    end
    local function reach(g)
        for _, pt in ipairs(g.points or NONE) do
            if pt.cont == nil or o.cont == nil or pt.cont == o.cont or (o.crosses and o.crosses[pt.cont]) then return pt end
        end
        return nil
    end
    for _, g in ipairs(list) do
        local id, new = questOf(g.key)
        local z = id and ns.nav.ZONE_PROVIDERS[g.provider or ""] and not g.blockedBy and zone(g) or nil
        local pt = z and reach(g)
        if pt and not g.optional and not g.toHand and not (o.skip and o.skip[id]) then
            if can(g) then
                local r = row(z)
                if not new then
                    if not r.ids[id] then r.ids[id] = true; r.n = r.n + 1; if g.finished then r.finished = r.finished + 1 end end
                    r.spots[#r.spots + 1] = pt
                elseif ns.nav.StepAtLevel(g) and not (o.level and tonumber(g.level) and X.Share(tonumber(g.level), o.level) < 1) then
                    r.new = r.new + 1
                end
            end
        end
    end
    for _, g in ipairs(held or NONE) do
        local id, new = questOf(g.key)
        if id and not new and (g.heldWhy or g.heldAt) then
            local z = zone(g)
            if z then row(z).hardIds[id] = true end
        end
    end
    for _, r in pairs(out) do
        for id in pairs(r.hardIds) do if not r.ids[id] then r.hard = r.hard + 1 end end
    end
    return out
end

-- Pure: how much a zone is worth going to: its quests, less the way.
function FZ.Score(n, yards) return n - (yards or 0) / FZ.QUEST_YARDS end

-- Pure: the zone to finish. tally: FZ.Tally's; o: { ticked(zone) -> bool, other(zone) -> bool: one you didn't tick that may
--   come after those, saved = the one until now, here = the one you're in, settled = you've been in it a while and aren't on your way out, errand = you're away on an errand of the route's,
--   heading = the zone of the step you're on your way to, cost(row) -> yards of way (asked only when it matters) }
-- -> zone, why: "here" | "kept" | "heading" | "most" (nil: none has a quest of yours to do now); then the scores asked for
function FZ.Choose(tally, o)
    local function mine(z) local r = z and tally[z]; return r and r.n > 0 and o.ticked(z) and r or nil end
    local saved, here = mine(o.saved), mine(o.here)
    if here and here ~= saved and o.settled and not o.errand then return o.here, "here" end
    if saved then return o.saved, "kept" end
    -- (Its last quest of yours is done, and there are new ones for you where you stand: they're this zone's too.)
    local r = o.saved and tally[o.saved]
    if r and r.new > 0 and o.ticked(o.saved) and (o.here == o.saved or o.errand) then return o.saved, "kept" end
    if here then return o.here, "here" end
    if mine(o.heading) then return o.heading, "heading" end
    local best = FZ.Ranked(tally, o)[1]
    if best then return best.zone, "most", best end
    if not o.other then return nil end
    -- (Nothing of yours is left in the ticked ones: a ticked one you're in still has its new quests, then come the others.)
    r = o.here and tally[o.here]
    if r and r.new > 0 and o.ticked(o.here) then return o.here, "new" end
    return FZ.Choose(tally, { ticked = o.other, saved = o.saved, here = o.here, settled = o.settled, errand = o.errand, heading = o.heading, cost = o.cost })
end
-- Pure: the ticked zones with quests of yours to do now, the best first: { { zone, n, yards, score } }. but: one left out
function FZ.Ranked(tally, o, but)
    local out = {}
    for z, r in pairs(tally) do
        if r.n > 0 and z ~= but and o.ticked(z) then
            local yards = o.cost and o.cost(r) or 0
            out[#out + 1] = { zone = z, n = r.n, yards = yards, score = FZ.Score(r.n, yards) }
        end
    end
    table.sort(out, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.zone < b.zone end)
    return out
end

-------------------------------------------------------------------------------
-- Pure: started before new
-------------------------------------------------------------------------------
FZ.RULES = {
    zone = "it's in the zone being finished",
    busy = "a quest of yours is under way in its zone",
    need = "a quest in your log needs it",
    class = "your class",
    run = "your next dungeon",
    pick = "you chose it",
    going = "you're on your way to it",
    beside = "its giver is right here, and so is where it's done",
    back = "you dropped it for now, and it's done in the zone being finished",
}
-- Pure: which quests to pick up wait. list: the route's steps; o: { zone = the one being finished, zoneOf(step), busy(zone) ->
--   bool, may(step, quest) -> a rule of FZ.RULES that lets it on, or nil }
-- -> the steps that stay, those that wait, { { key, zone } }, { { key, rule } } let on by an exception
function FZ.HoldNew(list, o)
    -- What a quest in the log waits for, and what that waits for.
    local byKey, need = {}, {}
    for _, g in ipairs(list) do byKey[g.key] = g end
    local function needs(g)
        for _, key in ipairs(g.deps or NONE) do
            local d = byKey[key]
            if d and not need[key] and not (g.softDeps and g.softDeps[key]) then need[key] = true; needs(d) end
        end
    end
    for _, g in ipairs(list) do
        local id, new = questOf(g.key)
        if id and not new then needs(g) end
    end
    local kept, held, note, let = {}, {}, {}, {}
    for _, g in ipairs(list) do
        local id, new = questOf(g.key)
        local z = new and o.zoneOf(g) or nil
        local rule
        if not z then rule = "none"
        elseif z == o.zone then rule = "zone"
        elseif o.busy(z) then rule = "busy"
        else rule = need[g.key] and "need" or o.may and o.may(g, id) or nil end
        if rule then
            kept[#kept + 1] = g
            if new and rule ~= "none" and rule ~= "zone" and rule ~= "busy" then let[#let + 1] = { key = g.key, rule = rule } end
        else
            held[#held + 1] = g
            note[#note + 1] = { key = g.key, zone = z }
        end
    end
    return kept, held, note, let
end

-------------------------------------------------------------------------------
-- Pure: what comes first on this side of the sea (the planner's here and away)
-------------------------------------------------------------------------------
-- Pure. list: the route's steps; o: { zone = the one being finished, here = the zone you're in, me, zoneOf(map), ticked(zone),
--   way(a, b) -> yards, stays(key) -> bool: you're on your way to it, never(key) -> bool: it never waits (N.NeverWaits),
--   was = { [key] = true } on the way in the last plan }
-- -> here, away (nil, nil: nothing holds you, or nothing has to wait), { [key] = yards } the ones on the way
function FZ.Split(list, o)
    local here, away, along, ask, goal = {}, {}, {}, {}, nil
    local me = o.me
    for _, g in ipairs(list) do
        local quest = isQuest(g.key)
        local _, new = questOf(g.key)
        local inZone, inHere, inPicked, at, d = false, false, false, nil, nil
        for _, pt in ipairs(g.points or NONE) do
            local thisSide = not (me and me.cont ~= nil and pt.cont ~= nil and pt.cont ~= me.cont)
            local z = pt.map and o.zoneOf(pt.map)
            if z then
                if z == o.zone and thisSide then inZone = true end
                if z == o.here then inHere = true end
                if o.ticked(z) then inPicked = true end
            end
            if me and me.wx and pt.wx and thisSide then
                local yd = dist(me.wx, me.wy, pt.wx, pt.wy)
                if not d or yd < d then at, d = pt, yd end
            end
        end
        if inZone and quest then
            if new and ns.nav.StepAtLevel(g) or not new and not g.optional then
                here[g.key] = true
                if at and (not goal or d < goal.d) then goal = { at = at, d = d } end
            end
        elseif not inZone and g.points and #g.points > 0 then
            local free = d and d < FZ.BESIDE or g.milestone or g.provider == "dungeon" or o.never(g.key) or o.stays(g.key)
                or inHere and not new or not quest and inPicked
            if not free then
                away[g.key] = true
                if quest and not new and at and not g.optional then ask[#ask + 1] = { g = g, at = at, d = d } end
            end
        end
    end
    -- What lies on the way to the zone, or beside it, isn't passed by.
    if goal and o.way and #ask > 0 then
        for _, a in ipairs(ask) do a.more = a.d + dist(a.at.wx, a.at.wy, goal.at.wx, goal.at.wy) - goal.d end
        table.sort(ask, function(a, b) if a.more ~= b.more then return a.more < b.more end return a.g.key < b.g.key end)
        local straight
        for i = 1, min(#ask, FZ.PRICE) do
            local a = ask[i]
            straight = straight or o.way(me, goal.at)
            local more = o.way(me, a.at) + o.way(a.at, goal.at) - straight
            local most = (a.g.finished and FZ.HAND_IN or FZ.ON_WAY) * (o.was and o.was[a.g.key] and FZ.STAYS or 1)
            if more <= most then away[a.g.key] = nil; along[a.g.key] = more end
        end
    end
    -- (What waits for a step that waits, waits too.)
    local changed = true
    while changed do
        changed = false
        for _, g in ipairs(list) do
            if not away[g.key] and (here[g.key] or along[g.key]) then
                for _, key in ipairs(g.deps or NONE) do
                    if away[key] and not (g.softDeps and g.softDeps[key]) then
                        here[g.key], along[g.key] = nil, nil
                        away[g.key] = true
                        changed = true
                        break
                    end
                end
            end
        end
    end
    if not (next(here) and next(away)) then return nil, nil, along end
    return here, away, along
end

-------------------------------------------------------------------------------
-- Pure: what a crossing waits for
-------------------------------------------------------------------------------
-- Pure. For C.Holds' `ask`: does this step of yours hold the crossing? cross: its step; goals: the route's; o: { zone = the one
--   being finished, over = it's on the side the crossing goes to, me, inn, way(a, b), zoneOf(step), awayOf(step), stays(key),
--   yours(zone) -> one of your zones with quests of yours to do }
-- -> fn(step, spot, yards) -> true (it waits for it), false (it comes after), nil (Crossings.lua's own rule says)
function FZ.CrossAsk(cross, goals, o)
    local C = ns.crossings
    local quests, worth, need = {}, {}, {}
    for _, g in ipairs(goals) do
        local id, new = questOf(g.key)
        if id and not new then
            for _, key in ipairs(g.deps or NONE) do if not (g.softDeps and g.softDeps[key]) then need[key] = id end end
            if o.awayOf(g) == nil and not g.blockedBy and not g.optional then
                quests[id] = quests[id] or {}
                table.insert(quests[id], g)
            end
        end
    end
    local function near(from, g)
        local at, d
        for _, pt in ipairs(g.points or NONE) do
            if pt.wx and pt.cont == o.me.cont then
                local yd = dist(from.wx, from.wy, pt.wx, pt.wy)
                if not d or yd < d then at, d = pt, yd end
            end
        end
        return at, d
    end
    -- The way through what's left of the quest here, against coming back for it.
    local function quest(id)
        if worth[id] ~= nil then return worth[id] end
        local left, from, yards, first, finished = {}, o.me, 0, nil, false
        for _, g in ipairs(quests[id] or NONE) do left[#left + 1] = g; finished = finished or g.finished end
        while #left > 0 do
            local pick, at, best
            for i, g in ipairs(left) do
                local pt, d = near(from, g)
                if g.key:find(":done$") and #left > 1 then d = (d or 0) + 1e7 end   -- (handed in last)
                if not pick or (d or 1e9) < best then pick, at, best = i, pt, d or 1e9 end
            end
            table.remove(left, pick)
            if at then
                yards = yards + o.way(from, at)
                first, from = first or at, at
            end
        end
        local ok = false
        if first then
            local board = not cross.cast and cross.points and cross.points[1] or nil
            if board then yards = yards + o.way(from, board) - o.way(o.me, board) end
            ok = yards <= C.BackYards(cross, board, o.inn, first, o.way) * (finished and FZ.DONE_WORTH or 1)
        end
        worth[id] = ok
        return ok
    end
    return function(g, _, d)
        local id, new = questOf(g.key)
        if not id then
            if type(g.key) == "string" and g.key:find("^repeat:") then return false end
            return nil
        end
        if g.provider == "dungeon" or g.classQuest then return nil end
        if o.stays(g.key) then return true end
        local z = o.zoneOf(g)
        if z == o.zone or not o.over and z and o.yours(z) then return true end   -- (nothing calls you away from your next zone here)
        if new and not need[g.key] then return false end
        if not o.over then return nil end
        return d <= C.HOLD_NEAR or quest(new and need[g.key] or id)
    end
end

-------------------------------------------------------------------------------
-- What's kept: this character's
-------------------------------------------------------------------------------
-- nav.finishing = { zone, why, at, errand = you left it on an errand, keep = { [step's key] = true } you were on your way to }
ns:PerCharacter("nav.finishing")
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.finishing = saved.nav.finishing or {}
end)
local function store()
    local n = ns.db.nav
    n.finishing = n.finishing or {}
    return n.finishing
end

FZ.now = nil       -- { zone, name, why, n, hard, new, next = a zone's name, held, let, tally, ... } of the last gathering
FZ.along = nil     -- { [key] = yards } the ones on the way, in the route's last plan
FZ.gone = nil      -- { [quest] = true } counted, but the route left all its steps out (what it's set to go for)
FZ.stay = nil      -- { zone, at = GetTime() } since when you've been where you are
FZ.stood = nil     -- the zone you last stood in
FZ.sure = nil      -- steps have been gathered since the login: the crossings are known

-- What chooses the route in place of this, in words; nil: nothing. (A custom route that only waits leads nothing.)
function FZ.Own()
    local mode = ns.routeMode.On()
    if mode then return tostring(mode.word) end
    if ns.profFocus.On() then return "professions mode" end
    if ns.focus.Active() and not ns.focus.idle then return "your custom route" end
    if ns.party:Following() or (ns.partyHelp and ns.partyHelp:Joined()) then return "the party's route" end
    if ns.dungeons:RunOnly() then return "your dungeon run" end
    if (ns.inside.Where()) then return "a dungeon" end
    return nil
end
function FZ.On() return ns.nav.ZonesFirstSet() and FZ.Own() == nil end

-- The steps you're on your way to: the one a flight, your hearthstone or a crossing was used for, and the first one once
-- you're really going (Beside.lua). They stay, whatever zone is being finished. -> { [key] = true }, the first one's step
local function under()
    local N, set, s = ns.nav, {}, store()
    local keep = s.keep or NONE
    local function add(key) if type(key) == "string" then set[key] = true end end
    add(type(N.trip) == "table" and N.trip.key)
    local ride, held = ns.crossings.ride, ns.db.nav.arrivedHold
    add(type(ride) == "table" and ride.forStep)
    add(type(held) == "table" and held.key)
    local first = N.plan and N.plan[1] and N.plan[1].goal
    if first then
        local going = ns.beside.GoingNow(first.key)
        local mine
        for _, key in ipairs({ first.key, first.before or false, first.flightFor or false, first.forStep or false }) do
            if key and (going or keep[key]) then
                add(key)
                if isQuest(key) then mine = mine or {}; mine[key] = true end
            end
        end
        s.keep = mine
        if not going then first = nil end
    else
        -- (Before the first plan: what you were on your way to when you logged out.)
        local L = ns.loginPromise.login
        for _, key in ipairs(L and L.rec and { L.rec.key or false, L.rec.leads or false } or NONE) do if key and keep[key] then add(key) end end
    end
    return set, first
end
FZ.Under = under

-- Is this step an errand: no quest and no crossing, or one the route goes for and comes home from (RoundTrip.lua)?
function FZ.IsErrand(goal)
    if not goal or type(goal.key) ~= "string" then return false end
    if ns.roundTrip.Owns(goal.key) then return true end
    return not isQuest(goal.key) and not goal.key:find("^cross:")
end
-- Where you stand, every few seconds (Leaving.lua): since when you've been in this zone, and whether you left the one being
-- finished on an errand of the route's. Then it stays that one, whatever the zone the errand is in holds.
function FZ.Look(zone, aloft, now)
    local s = store()
    if zone and not aloft then
        if zone == s.zone then s.errand = nil
        elseif FZ.stood == s.zone and s.zone then
            local next = ns.flightStep.Target(ns.nav.plan)
            s.errand = FZ.IsErrand(next and next.goal) or nil
        end
        FZ.stood = zone
    end
    if aloft or not zone then FZ.stay = nil return end
    if not FZ.stay or FZ.stay.zone ~= zone then FZ.stay = { zone = zone, at = now } end
    -- (You've stayed: the route is asked again, once, whether this is the zone to finish now.)
    local r = FZ.now and zone ~= s.zone and not FZ.stay.asked and FZ.Settled(zone, now) and FZ.now.tally[zone]
    if r and r.n > 0 then
        FZ.stay.asked = true
        ns.nav.RequestCollect("you've stayed in another of your zones")
    end
end
function FZ.Settled(zone, now) return FZ.stay ~= nil and FZ.stay.zone == zone and now - FZ.stay.at >= FZ.SETTLE end

local function wayFn(me)
    local on = ns.crossings.OnwardFn()
    return function(a, b)
        local ok, w = pcall(on, a, b)
        return ok and type(w) == "table" and tonumber(w.yards) or dist(a.wx, a.wy, b.wx, b.wy)
    end, me
end
-- The way from `from` to the nearest of a zone's steps: on this side, or over the crossing that's on the route.
local function costFn(from, list)
    local way
    local over = {}
    for _, g in ipairs(list) do if g.toCont ~= nil and g.land then over[g.toCont] = g end end
    return function(row)
        way = way or wayFn(from)
        local start, base, best, at = from, 0, nil, nil
        local pt1 = row.spots[1]
        local x = pt1 and from.cont ~= pt1.cont and over[pt1.cont]
        if x then
            local board = x.points and x.points[1]
            start, base = x.land, x.cast and ns.crossings.CAST_YARDS or FZ.RIDE + (board and board.wx and way(from, board) or 0)
        end
        for _, pt in ipairs(row.spots) do
            if pt.wx and pt.cont == start.cont then
                local d = dist(start.wx, start.wy, pt.wx, pt.wy)
                if not best or d < best then best, at = d, pt end
            end
        end
        if not at then return ns.crossings.RIDE_BACK end   -- (another sea away)
        return base + way(start, at)
    end
end

-- From N:Collect, once your zones have had their say: which zone is being finished, and which new quests wait for it.
-- shown: the route's steps so far; known: every one; blocked: the held ones; picked: what you put first.
-- -> the steps that stay, those that wait
function FZ.Hold(shown, known, blocked, picked)
    local N = ns.nav
    FZ.now = nil
    if not FZ.On() then FZ.along = nil return shown, {} end
    local me = N:PlayerPos()
    if not me then return shown, {} end
    local s, sel = store(), N.SelectedZones()
    local zoneOf, here = N.ZoneOf, N.ZoneOf(me.map)
    -- (The crossings are worked out from the last gathering's steps, so the first one after a login has none yet: then any
    -- continent may be reached. The zone being finished over the sea was given up for one on this side at every login.)
    local crosses = {}
    if not FZ.sure and ns.crossings.On() then setmetatable(crosses, { __index = function() return true end }) end
    FZ.sure = #shown > 0 or FZ.sure
    for _, g in ipairs(shown) do if g.toCont ~= nil then crosses[g.toCont] = true end end
    local function ticked(z) return sel[z] == true and not N.IsCity(z) end
    local function other(z) return not sel[z] and not N.IsCity(z) end
    local tally = FZ.Tally(shown, known, blocked, { zoneOf = zoneOf, now = s.zone, here = here, cont = me.cont, crosses = crosses,
        level = UnitLevel("player"), skip = FZ.gone })
    local set, going = under()
    local heading = going and FZ.ZoneOf(going, zoneOf, s.zone, here) or nil
    local cost = costFn(me, shown)
    local zone, why, best = FZ.Choose(tally, { ticked = ticked, other = other, saved = s.zone, here = here, heading = heading, errand = s.errand,
        settled = FZ.Settled(here, GetTime()) and not (heading and heading ~= here), cost = cost })
    if not zone then return shown, {} end
    if zone ~= s.zone then
        ns:Log("route", string.format("finishing %s (%s)", tostring(N.ZoneNameOf(zone)), FZ.WHY[why]))
        s.zone, s.why, s.at, s.errand = zone, why, time(), nil
    end
    local row = tally[zone]
    local leads, near = N.CityQuestLeadsTo, ns.overlap
    local function may(g, id)
        if picked and picked[g.key] or ns.picks.At(g.key) or ns.flowPlan.Wants(id) then return "pick" end
        if set[g.key] then return "going" end
        if g.classQuest or g.questKind == "class" or N.QuestKind(ns.quests:QuestieGet("GetQuest", id)) == "class" then return "class" end
        if ns.quests.handOver and ns.quests.handOver[id] then return "need" end
        if g.provider == "dungeon" or ns.leanLog.ForNext(id) then return "run" end
        if ns.forNow.For(g, zone) then return "back" end
        local giver = near.Least(g.points or NONE, { me })
        if giver and giver <= FZ.BESIDE then
            local zones = leads(g)
            if type(zones) == "table" and zones[zone] then return "beside" end
            local raw = ns.quests:QuestieGet("GetQuest", id)
            if raw and ns.leanLog.AtOnce(raw, ns.quests.FinisherOf(raw)) then return "beside" end
        end
        return nil
    end
    local kept, held, note, let = FZ.HoldNew(shown, { zone = zone, may = may,
        zoneOf = function(g) return FZ.ZoneOf(g, zoneOf, zone, here) end,
        busy = function(z) return tally[z] ~= nil and tally[z].n > 0 end })
    local name = N.ZoneNameOf(zone)
    for _, g in ipairs(held) do
        g.blockedBy, g.leanHeld = ns.leanLog.RunWords(name), "zone"
        g.blockedShort = g.blockedBy
    end
    -- What comes after it: the next of your zones, else one you haven't ticked with quests of yours.
    local from = row.spots[1] and { cont = row.spots[1].cont, wx = row.spots[1].wx, wy = row.spots[1].wy, map = row.spots[1].map } or me
    local after = costFn(from.wx and from or me, shown)
    local ranked = FZ.Ranked(tally, { ticked = ticked, cost = after }, zone)
    local others = FZ.Ranked(tally, { ticked = other, cost = after }, zone)
    local nxt = ranked[1] or others[1]
    FZ.now = { zone = zone, name = name, why = s.why or why, n = row.n, finished = row.finished, hard = row.hard, new = row.new, best = best,
        next = nxt and N.ZoneNameOf(nxt.zone) or nil, ranked = ranked, others = others, tally = tally, held = note, let = let, here = here }
    return kept, held
end
FZ.WHY = { here = "you're in it, and quests of yours can be done there", kept = "it was being finished already", heading = "you're on your way there",
    most = "the most quests of yours to do now, less the way there", new = "you're in it: nothing of yours is left in your zones, and it has new quests for you" }

-- From N:Collect's end: a quest none of whose steps the route kept (what your route is set to go for leaves it out) doesn't
-- keep a zone open the next time.
function FZ.After(goals)
    local now = FZ.now
    if not (now or FZ.gone) then return end
    local on = {}
    for _, g in ipairs(goals) do local id = questOf(g.key); if id then on[id] = true end end
    local gone = {}
    for id in pairs(FZ.gone or NONE) do if not on[id] then gone[id] = true end end
    for _, r in pairs(now and now.tally or NONE) do for id in pairs(r.ids) do if not on[id] then gone[id] = true end end end
    FZ.gone = next(gone) and gone or nil
end

-- From C.Judge: what the zone being finished says of each step a crossing may wait for (nil: it has no say).
function FZ.Ask(cross, goals, o)
    local now, N = FZ.now, ns.nav
    if not now then return nil end
    local set, sel = under(), N.SelectedZones()
    local at, own = now.tally[now.zone].spots[1], sel[now.zone] == true
    return FZ.CrossAsk(cross, goals, { zone = now.zone, over = at ~= nil and at.cont == cross.toCont,
        yours = function(z) return (sel[z] == true or not own) and now.tally[z] ~= nil and now.tally[z].n > 0 end, me = o.me, inn = o.inn, way = o.way, awayOf = o.awayOf,
        stays = function(key) return set[key] == true end,
        zoneOf = function(g) return FZ.ZoneOf(g, N.ZoneOf, now.zone, now.here) end })
end

-- Why a step comes after the crossing, for its card.
function FZ.WhyFar()
    return FZ.now and ("what you started comes before new quests, and " .. FZ.now.name .. " is being finished first") or nil
end

-- From N:Options: what holds you and what waits, in place of all your zones alike. nil: no zone is being finished.
-- main: the route's own plan. -> { here, away, words, note }
function FZ.Area(goals, me, here, main)
    local now, N = FZ.now, ns.nav
    if not (now and FZ.On()) then return nil end
    local sel, set = N.SelectedZones(), under()
    local h, a, along = FZ.Split(goals, { zone = now.zone, here = here, me = me, zoneOf = N.ZoneOf, way = me and me.wx and wayFn(me) or nil,
        was = FZ.along, never = N.NeverWaits,
        ticked = function(z) return sel[z] == true end, stays = function(key) return set[key] == true end })
    if main then FZ.along = along end
    return { here = h, away = a, words = "after " .. now.name, note = FZ.Note(now), always = true }
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------
local function count(n, one, many) return string.format("%d %s", n, n == 1 and one or many) end
-- Pure: "7 quests to go, 2 too hard for now" (Flow Plan says it too).
function FZ.Go(now)
    return (now.n > 0 and count(now.n, "quest", "quests") .. " to go" or count(now.new, "new quest", "new quests") .. " left")
        .. (now.hard > 0 and (", " .. now.hard .. " too hard for now") or "")
end
-- Pure: "Finishing Stranglethorn Vale: 7 quests to go, 2 too hard for now, then Arathi Highlands"
function FZ.Note(now)
    return "Finishing " .. now.name .. ": " .. FZ.Go(now) .. (now.next and (", then " .. now.next) or "")
end
-- One zone's line for its tooltip in the Zones list, or nil.
function FZ.TipLine(zone)
    local now = FZ.now
    local r = now and FZ.On() and now.tally[zone]
    if not r then return nil end
    if zone == now.zone then return "|cffffd100Being finished now" .. (r.n > 0 and (": " .. count(r.n, "quest", "quests") .. " of yours to go") or "") .. "|r" end
    if r.n == 0 then return nil end
    return string.format("%s of yours to do here, after %s", count(r.n, "quest", "quests"), now.name)
end
-- Quests of yours to do now in a zone (Leaving.lua). -> how many, the zone's name; nil: the setting's off, or none
function FZ.Left(zone)
    local now = FZ.now
    local r = now and FZ.On() and zone and now.tally[zone]
    if not (r and r.n > 0) then return nil end
    if zone ~= now.zone and not ns.nav.SelectedZones()[zone] then return nil end
    return r.n, ns.nav.ZoneNameOf(zone)
end
-- For the diagnostics ("--- zones").
FZ.SHOWN = 12
function FZ.Lines()
    local N = ns.nav
    if not N.ZonesFirstSet() then return {} end
    local own = FZ.Own()
    if own then return { "  finishing: not now, " .. own .. " decides" } end
    local now, s = FZ.now, store()
    if not now then return { "  finishing: no quest of yours can be done now: new ones are on the route" } end
    local out = { string.format("  finishing %s since %s: %s%s", now.name, s.at and date("%d %b %H:%M", s.at) or "?", FZ.WHY[now.why] or tostring(now.why),
        s.errand and "; you're away on an errand, and it's back there after" or "") }
    local ids = {}
    for id in pairs(now.tally[now.zone].ids) do ids[#ids + 1] = id end
    table.sort(ids)
    out[#out + 1] = string.format("    open: %d of yours (%d finished) [%s], %d new; too hard for now: %d", now.n, now.finished, table.concat(ids, ", "), now.new, now.hard)
    local after = {}
    for i, r in ipairs(now.ranked) do if i <= FZ.SHOWN then after[#after + 1] = string.format("%s %d (%d yd, %.1f)", tostring(N.ZoneNameOf(r.zone)), r.n, floor(r.yards), r.score) end end
    for i, r in ipairs(now.others) do if i <= FZ.SHOWN then after[#after + 1] = string.format("%s %d (not picked)", tostring(N.ZoneNameOf(r.zone)), r.n) end end
    out[#out + 1] = "    after it: " .. (#after > 0 and table.concat(after, "; ") or "nothing of yours")
    local by, names = {}, {}
    for _, h in ipairs(now.held) do
        if not by[h.zone] then by[h.zone] = {}; names[#names + 1] = h.zone end
        table.insert(by[h.zone], (h.key:gsub("^pickup:", "")))
    end
    table.sort(names)
    for i, z in ipairs(names) do
        local more = #by[z] - FZ.SHOWN
        names[i] = string.format("%s: %s%s", tostring(N.ZoneNameOf(z)), table.concat(by[z], ", ", 1, min(#by[z], FZ.SHOWN)), more > 0 and string.format(" and %d more", more) or "")
    end
    out[#out + 1] = string.format("    new quests held (nothing of yours is under way in their zone): %d%s", #now.held, #names > 0 and "; " .. table.concat(names, "; ") or "")
    for i, l in ipairs(now.let) do if i <= FZ.SHOWN then out[#out + 1] = string.format("    let on: %s: %s", l.key, FZ.RULES[l.rule] or l.rule) end end
    local along = {}
    for key, yd in pairs(FZ.along or NONE) do along[#along + 1] = string.format("%s (%d yd more)", key, floor(yd)) end
    table.sort(along)
    if #along > 0 then out[#out + 1] = "    on the way: " .. table.concat(along, ", ") end
    return out
end

ns:Register("testAside", "finish zone", { of = function() return FZ end, none = { "now", "along", "gone", "stay", "stood", "sure" } })
-- (A self-test starts with the setting as it comes: off.)
ns:Register("testAside", "finish zone saved", { of = function() return ns.db and ns.db.nav end, none = { "zonesFirst" }, empty = { "finishing" } })
