-- Self-tests for what Flow learns of a quest giver who walks a road (26.51.26: Quests/WalkerLog.lua). Same harness
-- as Modules/Tests.lua; the contacts and the map's arithmetic are passed in, and every table they touch is their own
-- or put back. Nothing stands in for a game function.
--
-- "I was waiting at the same spawn point ... they just came running through ... They did not respawn at the start
-- point. They were going the other way, and then they just came back by, going the opposite way ... And when he's
-- going the other way, then I could accept the quest." The evening below is that one, as the diagnostics had it.

local _, ns = ...

-- A flat test map: 3000 yd a side (a zone's size).
local function toWorld(_, x, y) return 1, x * 3000, y * 3000 end
local CORK, RIGGER, QUEST = 987656001, 987656002, 987656011
local T0 = 1766260000                    -- the caravan passes the spawn heading west
local SPOT = { map = 1, x = 0.666, y = 0.374 }

-- The contacts of that evening, into a log of the test's own.
local function evening()
    local WL = ns.walkerLog
    local store = {}
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "seen", map = 1, x = 0.665, y = 0.375, mv = true }, T0)
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "talk", map = 1, x = 0.604, y = 0.382, n = 0 }, T0 + 122)       -- nothing on offer
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "seen", map = 1, x = 0.666, y = 0.374, mv = true }, T0 + 852)   -- back by
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "accept", map = 1, x = 0.666, y = 0.374, q = QUEST }, T0 + 860)
    WL.Add(store, CORK, RIGGER, "Rigger Tester", { k = "seen", map = 1, x = 0.680, y = 0.456, mv = true }, T0 + 1022)
    return store
end

local function clock(t) return date("%H:%M", t) end
local function has(lines, words)
    for _, l in ipairs(lines or {}) do if type(l) == "string" and l:find(words, 1, true) then return l end end
    return nil
end
local function claims(lines)
    for _, l in ipairs(lines or {}) do
        local low = type(l) == "string" and l:lower() or ""
        if low:find("reset", 1, true) or low:find("disappear", 1, true) or low:find("respawn", 1, true) or low:find("despawn", 1, true) then return l end
    end
    return nil
end

ns:Register("test", "walker log: a contact followed is one with two spots; heading from them or from the next contact", function(t)
    local WL = ns.walkerLog
    local store = {}
    WL.Add(store, 5, 5, "Walker", { k = "seen", map = 1, x = 0.50, y = 0.50, mv = false }, 100)
    WL.Add(store, 5, 5, "Walker", { k = "seen", map = 1, x = 0.50, y = 0.52, mv = true }, 110)
    local e = store[5].e
    t:eq(#e, 1, "seen again 10 s later: the same contact")
    t:ok(e[1].x2 == 0.5 and e[1].y2 == 0.52 and e[1].t2 == 110, "its last spot and time kept")
    t:eq(e[1].mv, true, "moving once the game said so")
    t:eq(WL.Way(e, 1, toWorld), "south", "its own two spots (60 yd apart): heading south")
    WL.Add(store, 5, 5, "Walker", { k = "talk", map = 1, x = 0.50, y = 0.52, n = 0 }, 115)
    t:eq(#e, 2, "a talk is a contact of its own")
    WL.Add(store, 5, 5, "Walker", { k = "seen", map = 1, x = 0.40, y = 0.52 }, 600)
    t:eq(#e, 3, "seen long after: a new contact")
    t:eq(WL.Way(e, 3, toWorld), nil, "8 minutes after the one before: too long to say which way")
    for i = 1, WL.KEEP + 5 do WL.Add(store, 5, 5, "Walker", { k = "talk", map = 1, x = 0.5, y = 0.5, n = 0 }, 1000 + i) end
    t:eq(#store[5].e, WL.KEEP, "at most " .. WL.KEEP .. " contacts kept a group")
    t:eq(WL.GroupOf(store, 5, nil), 5, "a group already keeping them")
    t:eq(WL.GroupOf(store, 6, { [6] = { gid = 2 } }), 2, "a walking group's lowest NPC id first")
    t:eq(WL.GroupOf({}, 7, nil), 7, "else the NPC itself")
end)

ns:Register("test", "walker log: the caravan's evening: offer spot, 14 min back the other way, offered heading south only", function(t)
    local WL = ns.walkerLog
    local store = evening()
    local list = store[CORK].e
    t:eq(#list, 5, "five contacts, the caravan's two people in one group")
    t:eq(WL.Way(list, 1, toWorld), "west", "passing the spot heading west (the talk 183 yd west, 2 min later)")
    t:eq(WL.Way(list, 2, toWorld), "west", "the empty talk: heading west")
    t:eq(WL.Way(list, 4, toWorld), "south", "the quest taken, and seen heading south 3 min later")
    local spot, n, last = WL.OfferSpot(list, nil, QUEST, CORK)
    t:ok(spot and spot.x == 0.666 and spot.y == 0.374, "the offer spot: where it was taken (66.6, 37.4)")
    t:ok(n == 1 and last == T0 + 860, "seen offered once, and when")
    local passes = WL.Passes(list, spot, toWorld, QUEST, CORK)
    t:eq(#passes, 2, "two passes by the spot (the talk 183 yd off isn't one)")
    t:ok(passes[1].way == "west" and passes[2].way == "south" and passes[2].offered and not passes[1].offered, "west with nothing, south with the quest")
    local tm = WL.Times(passes)
    t:ok(tm.back and tm.back.secs == 852 and tm.back.n == 1, "back the other way 852 s later, seen once")
    t:ok(tm.lap == nil and tm.again == nil, "no lap seen")
    local one = WL.OneWay(list, QUEST, CORK, toWorld)
    t:ok(one and one.way == "south" and one.noWay == "west" and one.noT == T0 + 122, "offered heading south; heading west, nothing")
    -- The quickest of several, never a longer gap that may hold passes nobody saw.
    t:eq(WL.Times({ { t = 0, way = "west" }, { t = 4000, way = "south" }, { t = 4900, way = "west" } }).back.secs, 900, "the quickest gap")
    t:eq(WL.Times({ { t = 0, way = "west" }, { t = 20000, way = "south" } }).back, nil, "over four hours apart: nothing")
    t:eq(WL.Times({ { t = 0 }, { t = 1000 } }).again.secs, 1000, "ways not known: 'came by again'")
    t:eq(WL.Times({ { t = 0, way = "west" }, { t = 3600, way = "west" } }).lap.secs, 3600, "the same way again: round")
end)

ns:Register("test", "walker log: the step says what's known, plainly; little known; nothing claimed unseen", function(t)
    local WL = ns.walkerLog
    local store = evening()
    local k = WL.Learn(store[CORK], QUEST, CORK, nil, toWorld)
    local lines = WL.Say("Cork Tester", k, T0 + 1100)
    t:eq(lines[1], string.format("Cork Tester offers it at 66.6, 37.4, heading south: seen once, last at %s.", clock(T0 + 860)), "where, which way, how often")
    t:eq(lines[2], string.format("Heading west they had nothing on offer (%s): wait for them to come back heading south.", clock(T0 + 122)),
        "the other way had nothing")
    t:eq(lines[3], string.format("Last seen passing near 68.0, 45.6 at %s heading south; they came back the other way 14 min later last time.",
        clock(T0 + 1022)), "last seen, and the time back")
    t:eq(claims(lines), nil, "no despawn, reset or respawn")
    -- An hour later they pass the spot heading west again: when to look for them.
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "seen", map = 1, x = 0.665, y = 0.375, mv = true }, T0 + 4000)
    WL.Add(store, CORK, CORK, "Cork Tester", { k = "seen", map = 1, x = 0.620, y = 0.380, mv = true }, T0 + 4100)
    k = WL.Learn(store[CORK], QUEST, CORK, nil, toWorld)
    lines = WL.Say("Cork Tester", k, T0 + 4200)
    t:eq(lines[3], string.format("Last seen passing there at %s heading west; they came back the other way 14 min later (the quickest of 2 times seen): "
        .. "look for them about %s.", clock(T0 + 4100), clock(T0 + 4852)), "heading away: when they came back last time, as a time")
    -- Little known: a spot where it was offered before (yours from another day, or another player's), nothing seen.
    local little = WL.Say("Cork Tester", WL.Learn(nil, QUEST, CORK, { SPOT }, toWorld), T0)
    t:eq(#little, 1, "one line")
    t:eq(little[1], "Cork Tester walks a road; wait where they offered it before (66.6, 37.4).", "wait where they offered it before")
    t:eq(#WL.Say("Cork Tester", WL.Learn(nil, QUEST, CORK, {}, toWorld), T0), 0, "nothing known: nothing said")
    local sharedBack = WL.Say("Cork Tester", WL.Learn(nil, QUEST, CORK, { SPOT }, toWorld), T0, { back = 852, way = "south" })
    t:ok(has(sharedBack, "wait where they offered it before (66.6, 37.4), heading south.") and has(sharedBack, "Another Flow player saw them come back the other way 14 min later."),
        "another player's time and way, said as theirs: " .. tostring(sharedBack[2]))
    -- Kept for sharing: the time back (the quickest) and the way.
    local facts = {}
    WL.Remember(facts, CORK, WL.Learn(evening()[CORK], QUEST, CORK, nil, toWorld))
    t:ok(facts[CORK] and facts[CORK].back == 852 and facts[CORK].way == "south", "the time back and the way kept as facts")
    WL.Remember(facts, CORK, { back = { secs = 2000, n = 1 } })
    t:eq(facts[CORK].back, 852, "a longer time back doesn't replace a quicker one")
end)

ns:Register("test", "walker log: a walking giver's pickup step carries what was seen, and claims no reset", function(t)
    local WG, WL, GE = ns.whoGives, ns.walkerLog, ns.giverEnds
    local saved = { WG.watch, WG.interest, WG.offerAt, GE.groups, GE.shown, GE.last, WL.last }
    WG.watch, WG.interest, WG.offerAt, GE.groups, GE.shown, GE.last, WL.last = {}, {}, {}, {}, {}, {}, {}
    local ok, err = pcall(function()
        local road = { [405] = { { { 66.5, 37.5 }, { 55, 55 }, { 45.4, 75.3 } } } }
        local q = { id = QUEST, raw = { triggerEnd = { "Escort the Test Caravan past the village" } },
            starter = { id = CORK, name = "Cork Tester", spawns = { [405] = { { 66.5, 37.5 } } }, waypoints = road } }
        local function points(tables)
            local out = {}
            for _, tb in ipairs(tables) do for _, cs in pairs(tb) do for _, c in ipairs(cs) do
                if type(c[1]) == "number" then out[#out + 1] = { map = 1, x = c[1] / 100, y = c[2] / 100 }
                else for _, cc in ipairs(c) do out[#out + 1] = { map = 1, x = cc[1] / 100, y = cc[2] / 100 } end end
            end end end
            return out
        end
        local own = { [QUEST] = { n = CORK, yes = { SPOT }, no = {} } }
        local g = { key = "pickup:" .. QUEST, title = "Test Bodyguard", text = "Accept: Test Bodyguard (escort)", details = { "Level 35 quest." } }
        WG.Decorate(g, q, points, nil, nil, T0 + 1100, { toWorld = toWorld, own = own, shared = {}, walkLog = evening(), walkFacts = {},
            walkers = {}, sharedWalk = {}, seenOf = function() return nil end, talkOf = function() return nil end })
        t:eq(g.offerAt, "seen", "where they offer it")
        t:ok(has(g.details, "Cork Tester offers it at 66.6, 37.4, heading south: seen once") ~= nil, "what was seen, on its card")
        t:ok(has(g.details, "they came back the other way 14 min later last time") ~= nil, "and the time back")
        t:eq(claims(g.details), nil, "no despawn, reset or respawn on the card")
        t:eq(has(g.details, "Next at"), nil, "no guess from the ends once the time back was seen")
        -- Nothing seen yet, an escort's giver: where the quest data starts them, and no reset.
        local p = { key = "pickup:" .. QUEST, title = "Test Bodyguard", text = "Accept: Test Bodyguard (escort)", details = {} }
        WG.Decorate(p, q, points, nil, nil, T0, { toWorld = toWorld, own = {}, shared = {}, walkLog = {}, walkFacts = {},
            walkers = {}, sharedWalk = {}, seenOf = function() return nil end, talkOf = function() return nil end })
        t:eq(p.offerAt, "start", "nothing known: where their path starts")
        t:eq(claims(p.details), nil, "no despawn, reset or respawn: " .. tostring(claims(p.details)))
        t:ok(has(p.details, "Flow notes when they come by, which way they're heading, and where they offer it") ~= nil, "and that Flow is watching")
    end)
    WG.watch, WG.interest, WG.offerAt, GE.groups, GE.shown, GE.last, WL.last = saved[1], saved[2], saved[3], saved[4], saved[5], saved[6], saved[7]
    if not ok then error(err, 0) end
end)

ns:Register("test", "walker log: a failed escort says why, what attacked it, and where it's offered again", function(t)
    local WL = ns.walkerLog
    local foe = { hi = 36, name = "Magram Tester" }
    local unseen = WL.FailWhy(nil, foe)
    t:ok(unseen:find("Flow didn't see it fail", 1, true) and unseen:find("It was attacked by up to level 36 Magram Tester.", 1, true),
        "not seen failing: says so, and what attacked it: " .. unseen)
    local T = T0 + 1300
    t:ok(WL.FailWhy({ t = T, died = { name = "Cork Tester", t = T - 30, ours = true } }):find("Cork Tester died (" .. clock(T - 30) .. ")", 1, true),
        "one of them died")
    t:ok(WL.FailWhy({ t = T, died = { name = "Kodo Tester", t = T - 30 } }):find("Kodo Tester died (" .. clock(T - 30) .. ") nearby", 1, true),
        "another friendly NPC died nearby")
    t:ok(WL.FailWhy({ t = T, ran = 900, timed = 900 }):find("its time ran out (15 min allowed)", 1, true), "its time ran out")
    t:eq(WL.FailWhy({ t = T, ran = 300, timed = 900 }):find("time ran out", 1, true), nil, "time left: not that")
    t:ok(WL.FailWhy({ t = T, dead = T - 10 }):find("you had died", 1, true), "you died")
    t:ok(WL.FailWhy({ t = T, insight = false }):find("none of them was in sight", 1, true), "none of them in sight")
    t:ok(WL.FailWhy({ t = T, insight = true }):find("the game didn't say why", 1, true), "nothing that tells: says so")
    -- The death named: one of the group's people before another NPC, and only near the failure.
    local deaths = { { t = T - 50, npc = 1, name = "Kodo Tester" }, { t = T - 60, npc = CORK, name = "Cork Tester" }, { t = T - 999, npc = RIGGER, name = "Old" } }
    local d = WL.DeathFor(deaths, { [CORK] = true, [RIGGER] = true }, T)
    t:ok(d and d.name == "Cork Tester" and d.ours, "one of theirs first")
    t:eq(WL.DeathFor({ deaths[3] }, { [RIGGER] = true }, T), nil, "a death long before: not why")
    -- On the failed step: why after the game's word, where it's offered again last, the arrow there.
    local g = { details = ns.quests.FailedLines("Test Bodyguard", "Cork Tester"), points = { { map = 1, x = 0.665, y = 0.375 } } }
    local wlLast = WL.last   -- (the step's learning is kept for the diagnostics: put back)
    WL.last = {}
    local okD, errD = pcall(WL.DecorateFailed, g, QUEST, CORK, "Cork Tester", true, { fails = { [QUEST] = { t = T, insight = false } }, foe = foe,
        store = evening(), own = {}, sharedSpots = {}, now = T, facts = {}, toWorld = toWorld, groups = {} })
    WL.last = wlLast
    t:ok(okD, "decorated: " .. tostring(errD))
    t:ok(g.details[3] and g.details[3]:find("Why it failed (" .. clock(T) .. "): none of them was in sight", 1, true)
        and g.details[3]:find("Magram Tester", 1, true), "why, third: " .. tostring(g.details[3]))
    t:eq(g.details[#g.details], "Cork Tester offers it again at 66.6, 37.4 when they next come by heading south (they came back the other way 14 min later last time).",
        "where and when it's offered again")
    t:ok(g.points[1].x == 0.666 and g.points[1].y == 0.374, "the step at the offer spot")
    local plain = { details = { "a" } }
    WL.DecorateFailed(plain, QUEST, CORK, "Cork Tester", false, { fails = {}, foe = false, store = {}, own = {}, sharedSpots = {}, facts = {}, groups = {} })
    t:eq(#plain.details, 1, "a failed quest that isn't an escort and wasn't watched: nothing added")
end)

ns:Register("test", "walker log: the time back and the way are shared (W lines); a lap is the quickest seen", function(t)
    local GE, S = ns.giverEnds, ns.share
    local lines = GE.ShareLines({ [11] = { period = 4560, half = 2280, back = 852, way = "south" }, [12] = { back = 600 }, [13] = { period = 60 } })
    t:eq(lines[1], "W|11|4560|2280|852|south", "lap, half, time back and way")
    t:eq(lines[2], "W|12|0|0|600|", "a time back alone")
    t:eq(lines[3], "W|13|60|0", "the four-field line when neither is known")
    local into = GE.SharedInto({}, { walkers = { [11] = { period = 0, half = 0, back = 852, way = "south" }, [12] = { back = 0, way = "up" } } })
    t:ok(into.walkers[11].back == 852 and into.walkers[11].way == "south", "read back in")
    t:ok(into.walkers[12].back == nil and into.walkers[12].way == nil, "0 and a word that isn't a way: not known")
    if S and S.FactRecords then
        local recs = S.FactRecords({ "W|11|4560|2280|852|south", "W|13|60|0" })
        t:ok(recs[1] and recs[1]:find("back=852", 1, true) and recs[1]:find("way=south", 1, true), "the shared record carries both: " .. tostring(recs[1]))
        t:ok(recs[2] and recs[2]:find("lap=60", 1, true) and not recs[2]:find("back=", 1, true), "the old line still reads")
    end
    -- GiverEnds keeps the quickest lap, not the latest: a long gap may hold laps nobody saw.
    local store, n = {}, "1:665:375"
    GE.NoteVisit(store, 7, n, nil, nil, 1, nil, 1000)
    GE.NoteVisit(store, 7, n, nil, nil, 1, nil, 1000 + 12780)
    t:eq(store[7].period, 12780, "one lap seen: 213 min")
    GE.NoteVisit(store, 7, n, nil, nil, 1, nil, 1000 + 12780 + 4560)
    t:eq(store[7].period, 4560, "a quicker one replaces it")
    GE.NoteVisit(store, 7, n, nil, nil, 1, nil, 1000 + 12780 + 4560 + 6000)
    t:eq(store[7].period, 4560, "a longer one doesn't")
end)

-- 26.51.36: the walking-giver files share their small helpers (time of day, NPC id from a GUID, the quest a
-- QUEST_ACCEPTED is about) instead of each keeping a copy.
ns:Register("test", "walker log: the shared small helpers answer as each file's own did", function(t)
    local WG, H = ns.whoGives, ns.hearth
    t:eq(WG.Clock(0) == date("%H:%M", 0), true, "a time of day")
    t:eq(WG.NpcIdOfGuid("Creature-0-4372-1-1-11625-0000ABCDEF"), 11625, "a creature's id")
    t:eq(WG.NpcIdOfGuid("Vehicle-0-4372-1-1-3439-0000ABCDEF"), 3439, "a vehicle's id (an escort's cart)")
    t:eq(WG.NpcIdOfGuid("Player-4372-0ABC"), nil, "a player: none")
    t:eq(WG.NpcIdOfGuid(nil), nil, "nil")
    t:eq(H.AcceptedId(3, 4567), 4567, "the quest number given second")
    t:eq(H.AcceptedId(4567), 4567, "a number over 100 alone is the quest")
    t:eq(H.AcceptedId(nil, nil), nil, "nothing given")
    t:eq(H.AcceptedId("x"), nil, "not a number")
end)
