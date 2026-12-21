-- Self-tests for where a quest giver gives their quest, and what a giver's empty greeting means
-- (0.35.867: WhoGives.lua, QuestData.lua Q:WhyNot, Facts.lua givers). Same harness as Modules/Tests.lua;
-- what they stand in for is Flow's own (the map's arithmetic is passed in), and every saved table they
-- touch is put back.
--
-- "I found Cork Gizelton and he doesn't offer Bodyguard for Hire. Flow says maybe someone else is on the
-- quest, but the quest simply isn't there. Is there a prerequisite Flow doesn't know?" There wasn't: the
-- quest data asks nothing (level 30, any race, no quest before it). He was out on the caravan road, where
-- 0.35.860 had put the step; he gives it where his path starts.

local _, ns = ...

-- A flat test map: 1000 yd a side.
local function toWorld(_, x, y) return 1, x * 1000, y * 1000 end
local START = { map = 1, x = 0.665, y = 0.375 }
local ROAD = { map = 1, x = 0.41, y = 0.79 }
-- (26.51.7) The line of a step's card that has these words (the ends of the path may come first: GiverEnds.lua).
local function any(details, words)
    for _, d in ipairs(details or {}) do if type(d) == "string" and d:find(words, 1, true) then return d end end
    return nil
end

-- Saved tables these tests write, put back after.
local function keep(fn)
    local q, f = ns.db.quests, ns.db.facts
    local was = { talk = q.giverTalk, seen = q.giverSeen, no = q.notOffered, givers = f.givers }
    q.giverTalk, q.giverSeen, q.notOffered, f.givers = {}, {}, {}, {}
    local WG = ns.whoGives
    local watch, interest, offerAt = WG.watch, WG.interest, WG.offerAt
    WG.watch, WG.interest, WG.offerAt = {}, {}, {}
    local GE = ns.giverEnds   -- (26.51.7: the ends of the path a step is told about)
    local groups, shown, last = GE.groups, GE.shown, GE.last
    GE.groups, GE.shown, GE.last = {}, {}, {}
    local WL = ns.walkerLog   -- (26.51.26: what a step's giver was seen doing, for the diagnostics)
    local wlLast = WL.last
    WL.last = {}
    local ok, err = pcall(fn)
    q.giverTalk, q.giverSeen, q.notOffered, f.givers = was.talk, was.seen, was.no, was.givers
    WG.watch, WG.interest, WG.offerAt = watch, interest, offerAt
    GE.groups, GE.shown, GE.last = groups, shown, last
    WL.last = wlLast
    if not ok then error(err, 0) end
end

ns:Register("test", "quests: a quest with an unmet pre-quest gets no Accept step, the quest before it does", function(t)
    local Q = ns.quests
    local BEFORE, AFTER = 987654830, 987654831   -- never done by anyone
    local before = { id = BEFORE, name = "Test Before", requiredLevel = 1 }
    local single = { id = AFTER, name = "Test After", requiredLevel = 1, preQuestSingle = { BEFORE } }
    local group = { id = AFTER, name = "Test After", requiredLevel = 1, preQuestGroup = { BEFORE } }
    local code, arg = Q:WhyNot(single)
    t:ok(code == "needs" and arg == BEFORE, "one of these first, none done: not takeable (" .. tostring(code) .. ")")
    t:ok(not Q:Available(single), "so no Accept step for it")
    code, arg = Q:WhyNot(group)
    t:ok(code == "needs" and arg == BEFORE, "all of these first: not takeable")
    t:eq(Q:WhyNot(before), nil, "the quest before it is takeable: it's the step")
    local quests = { [BEFORE] = { id = BEFORE, raw = before }, [AFTER] = { id = AFTER, raw = single } }
    local step, which = Q.ChainStep(AFTER, function(id) return quests[id] end, function() return false end, function() return false end)
    t:ok(step == "accept" and which and which.id == BEFORE, "walking back from it, the step to take is the quest before it")
    t:eq(Q.WhyText("needs", BEFORE, 33, function(id) return quests[id] and quests[id].raw.name end), "after Test Before",
        "the reason names that quest")
end)

ns:Register("test", "quests: another race's or faction's quest gets no step, and says so", function(t)
    local Q = ns.quests
    local _, _, race = UnitRace("player")
    if not race then t:ok(true, "no race known on this client: nothing to check") return end
    local others = 0
    for r = 1, 11 do if r ~= race then others = others + 2 ^ (r - 1) end end
    local q = { id = 987654832, requiredLevel = 1, requiredRaces = others }
    t:eq(Q:WhyNot(q), "race", "for every race but yours: not takeable")
    t:ok(not Q:Available(q), "so no Accept step")
    t:eq(Q.WhyText("race"), "for another race or faction", "the reason in words")
    t:eq(Q:WhyNot({ id = 987654833, requiredLevel = 1, requiredRaces = 2 ^ (race - 1) }), nil, "your own race's: takeable")
    t:eq(Q.WhyText("eligible", "needs reputation with Ratchet"), "needs reputation with Ratchet", "a missing reputation is named")
end)

ns:Register("test", "givers: a giver who walks a path and had nothing out on it has the step where their path starts", function(t)
    keep(function()
        local WG = ns.whoGives
        local talk = { name = "Cork Tester", w = "GOSSIP_SHOW", n = 0, t = 5000, map = ROAD.map, x = ROAD.x, y = ROAD.y }
        local kind, spots, away = WG.OfferPlace({ START }, {}, {}, talk, toWorld)
        t:ok(kind == "start" and spots[1] == START, "nothing on offer out on the road: where the path starts (" .. tostring(kind) .. ")")
        t:near(away or 0, 487, 2, "and how far out the talk was, in yards")
        local there = { w = "GOSSIP_SHOW", n = 0, t = 5000, map = 1, x = 0.666, y = 0.376 }
        t:eq((WG.OfferPlace({ START }, {}, {}, there, toWorld)), nil, "nothing on offer right where they start: not this (the reason is elsewhere)")
        local offered = { w = "GOSSIP_SHOW", n = 1, t = 5000, map = ROAD.map, x = ROAD.x, y = ROAD.y }
        t:eq((WG.OfferPlace({ START }, {}, {}, offered, toWorld)), nil, "a talk with quests on offer: along the path, as before")
        local hand = { w = "QUEST_COMPLETE", n = 0, t = 5000, map = ROAD.map, x = ROAD.x, y = ROAD.y }
        t:eq((WG.OfferPlace({ START }, {}, {}, hand, toWorld)), nil, "a hand-in window says nothing about what's on offer")
        kind, spots = WG.OfferPlace({ START }, { { map = 1, x = 0.5, y = 0.5 } }, {}, talk, toWorld)
        t:ok(kind == "seen" and spots[1].x == 0.5, "seen offering it somewhere: there, before anything else")
        kind, _, away = WG.OfferPlace({ START }, {}, { ROAD }, nil, toWorld)
        t:ok(kind == "start" and away == nil, "a shared fact (nothing on offer on the road): where the path starts too")
        t:eq((WG.OfferPlace({ START }, {}, { START }, nil, toWorld)), nil, "a fact of nothing on offer at the start: not this")
        -- On the step.
        local q = { id = 987654834, raw = { triggerEnd = { "Escort the Test Caravan past the village" } },
            starter = { id = 987654835, name = "Cork Tester", spawns = { [405] = { { 66.5, 37.5 } } },
                waypoints = { [405] = { { { 66.5, 37.5 }, { 50, 60 }, { 41, 79 } } } } } }
        local function points(tables)
            if #tables == 1 then return { START } end
            return { START, { map = 1, x = 0.5, y = 0.6 }, ROAD }
        end
        -- (26.51.7) The path on its own, as map spots, gives the ends of the path (GiverEnds.lua): its far
        -- point is where the talk was. (points above gives it as the start alone, for the steps below.)
        local function withPath(tables)
            if #tables == 1 and tables[1] ~= q.starter.spawns then return { START, { map = 1, x = 0.5, y = 0.6 }, ROAD } end
            return points(tables)
        end
        local g = { key = "pickup:987654834", title = "Test Bodyguard", text = "Accept: Test Bodyguard (escort)", details = { "Level 35 quest." } }
        WG.Decorate(g, q, withPath, nil, talk, 5060, { toWorld = toWorld, own = {}, shared = {} })
        t:ok(#g.points == 1 and g.points[1] == START, "the step is where the path starts, not along it")
        t:ok(not g.patrol and not g.area, "not an area along the road")
        t:eq(g.offerAt, "start", "marked so (diagnostics)")
        t:eq(g.text, "Accept: Test Bodyguard (escort, at the north end of their path)", "its words say so, and which end (26.51.7)")
        local why = any(g.details, "out on their path 487 yd from where it starts")
        t:ok(why and why:find("Cork Tester walks a road; the quest data starts them here (66.5, 37.5). Wait for them here", 1, true),
            "its card says why: " .. tostring(why))
        t:ok(not any(g.details, "reset") and not any(g.details, "disappear"), "and claims no despawn or reset nobody saw (26.51.26)")
        t:ok(g.details[1]:find('"Test Bodyguard" is offered only at the north end of their path (66.5, 37.5)', 1, true) ~= nil,
            "and first, that the talk was at the other end (26.51.7): " .. tostring(g.details[1]))
        t:eq(g.escortQuest, 987654834, "the escort is marked for the planner")
        t:ok(not any(g.details, "another player"), "and doesn't guess someone else is on it")
        -- Seen offering it (your fact or a shared one): there.
        local own = { [987654834] = { n = 987654835, yes = { { map = 1, x = 0.6, y = 0.4 } }, no = {} } }
        local s = { key = "pickup:987654834", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = {} }
        WG.Decorate(s, q, points, nil, talk, 5060, { toWorld = toWorld, own = own, shared = {} })
        t:ok(#s.points == 1 and s.points[1].x == 0.6 and s.offerAt == "seen", "where they were seen to offer it")
        t:ok(any(s.details, "Cork Tester walks a road; wait where they offered it before (60.0, 40.0).") ~= nil, "and says so, with the spot (26.51.26)")
        -- (0.35.868) Nothing known yet: an escort's giver still has it where the path starts ("the caravan walked
        -- to 45.4, 75.3, disappeared and reappeared, and then had the quest"), with where they were last seen.
        local p = { key = "pickup:987654834", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = {} }
        WG.Decorate(p, q, points, { sub = "Kolkar Village", t = 5000 }, nil, 5060, { toWorld = toWorld, own = {}, shared = {} })
        t:ok(p.offerAt == "start" and not p.patrol and #p.points == 1 and p.points[1] == START, "nothing known yet: where the escort's path starts")
        t:ok(p.details[1]:find("Wait for them here: Flow notes when they come by, which way they're heading, and where they offer it", 1, true) ~= nil,
            "its card says to wait there, and no reset (26.51.26): " .. tostring(p.details[1]))
        t:ok(p.details[2]:find("Last seen near Kolkar Village, 60 s ago", 1, true) ~= nil, "and where they were last seen: " .. tostring(p.details[2]))
        t:ok((WG.OfferPlace({ START }, {}, {}, nil, toWorld, true)) == "start", "an escort: where the path starts, nothing else known")
        -- A giver who wanders and isn't an escort's: along the path while nothing is known, the start after an empty talk out on it.
        local wq = { id = 987654839, raw = {}, starter = q.starter }
        local w = { key = "pickup:987654839", title = "Wander", text = "Accept: Wander", details = {} }
        WG.Decorate(w, wq, points, nil, nil, 5060, { toWorld = toWorld, own = {}, shared = {} })
        t:ok(w.patrol and #w.points == 3 and w.text:find("walks a path", 1, true), "a wanderer, nothing known: along the path")
        local w2 = { key = "pickup:987654839", title = "Wander", text = "Accept: Wander", details = {} }
        WG.Decorate(w2, wq, points, nil, talk, 5060, { toWorld = toWorld, own = {}, shared = {} })
        t:ok(w2.offerAt == "start" and any(w2.details, "They give it where their path starts (66.5, 37.5)") ~= nil,
            "a wanderer with nothing out on the path: where it starts: " .. tostring(w2.details[1]))
        -- Nothing on the road before (a fact), and nothing right at the start since: the talk line says that.
        local again = { name = "Cork Tester", w = "GOSSIP_SHOW", n = 0, t = 5000, map = 1, x = 0.666, y = 0.376 }
        local r = { key = "pickup:987654834", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = {} }
        WG.Decorate(r, q, points, nil, again, 5060, { toWorld = toWorld, own = { [987654834] = { n = 1, yes = {}, no = { ROAD } } }, shared = {} })
        t:ok(r.offerAt == "start" and any(r.details, "The game didn't say why") ~= nil,
            "at the start with nothing too: the step stays there and says the game didn't say why: " .. tostring(r.details[1]))
    end)
end)

ns:Register("test", "givers: the held text names the reason; another player's escort only with evidence", function(t)
    keep(function()
        local WG, Q = ns.whoGives, ns.quests
        local talk = { name = "Tester", w = "GOSSIP_SHOW", n = 0, t = 5000, map = ROAD.map, x = ROAD.x, y = ROAD.y }
        local plain = WG.TalkLine("Tester", talk, 5060)
        t:ok(plain:find("The game didn't say why", 1, true) and not plain:find("another player", 1, true),
            "nothing known: says the game didn't say, no guess: " .. plain)
        local why = WG.TalkLine("Tester", talk, 5060, { why = "for another race or faction" })
        t:ok(why:find("no quests on offer: for another race or faction.", 1, true) ~= nil, "a requirement you lack is named: " .. why)
        local busy = WG.TalkLine("Tester", talk, 5060, { busy = true })
        t:ok(busy:find("another player's escort", 1, true) ~= nil, "with evidence: says it")
        -- The evidence: an escort's giver who stands in one place, found away from it.
        t:ok(WG.Busy(true, false, ROAD, { START }, toWorld), "an escort's giver, no path, away from their spot: evidence")
        t:ok(not WG.Busy(true, true, ROAD, { START }, toWorld), "a giver who walks a path is away by nature: none")
        t:ok(not WG.Busy(true, false, { map = 1, x = 0.666, y = 0.376 }, { START }, toWorld), "right at their spot: none")
        t:ok(not WG.Busy(false, false, ROAD, { START }, toWorld), "not an escort: none")
        t:ok(not WG.Busy(true, false, ROAD, {}, toWorld), "no spot known: none")
        -- On the step: an escort's giver who stands still.
        local q = { id = 987654836, raw = { triggerEnd = { "Escort Tester out of the cave" } },
            starter = { id = 987654837, name = "Tester", spawns = { [405] = { { 66.5, 37.5 } } } } }
        local function points() return { START } end
        local g = { key = "pickup:987654836", title = "Out", text = "Accept: Out (escort)", details = {} }
        WG.Decorate(g, q, points, nil, talk, 5060, { toWorld = toWorld })
        t:ok(g.details[1]:find("another player's escort", 1, true) ~= nil, "talked to away from their spot: may be out on another escort")
        local at = { name = "Tester", w = "GOSSIP_SHOW", n = 0, t = 5000, map = 1, x = 0.666, y = 0.376 }
        local h = { key = "pickup:987654836", title = "Out", text = "Accept: Out (escort)", details = {} }
        WG.Decorate(h, q, points, nil, at, 5060, { toWorld = toWorld, why = "after Test Before" })
        t:ok(h.details[1]:find("after Test Before", 1, true) and not h.details[1]:find("another player", 1, true),
            "at their spot with nothing: the missing quest is named, no guess")
        -- The held step (a list without it).
        local e = { firstAt = 100000, npc = "Tester", escort = true }
        local text = WG.NotOfferedText("Tester", e, Q.NotOfferedUntil(e))
        t:ok(text:find("the game didn't say why", 1, true) and text:find("Flow looks again after", 1, true)
            and not text:find("another player", 1, true), "held, nothing known: " .. text)
        t:ok(WG.NotOfferedText("Tester", e, nil, "for another class"):find(": for another class", 1, true) ~= nil, "held, a requirement named")
        e.busy = true
        t:ok(WG.NotOfferedText("Tester", e, nil):find("another player's escort", 1, true) ~= nil, "held, with evidence: says it")
        Q.NoteOffer(987654838, false, 100000, { npc = "Tester", escort = true, busy = true })
        t:ok(ns.db.quests.notOffered[987654838].busy, "the evidence is kept with the record")
        Q.NoteOffer(987654838, false, 100700, { npc = "Tester", escort = true })
        t:ok(not ns.db.quests.notOffered[987654838].busy, "and goes when the next visit shows none")
    end)
end)

ns:Register("test", "givers: where a walking giver offered a quest, or had none, is kept as a fact and shared", function(t)
    keep(function()
        local WG, F = ns.whoGives, ns.facts
        local Q1 = 987654840
        local walker = { name = "Walker", questStarts = { Q1 }, waypoints = { [405] = { { { 10, 10 }, { 20, 20 } } } } }
        local yes = function() return true, "Walk Test" end
        t:eq(WG.NoteOffers(987654841, walker, "GOSSIP_SHOW", nil, nil, ROAD, yes), 1, "a greeting with no quests: nothing here")
        t:eq(#ns.db.facts.givers[Q1].no, 1, "kept where it was")
        t:eq(WG.NoteOffers(987654841, walker, "GOSSIP_SHOW", nil, nil, ROAD, yes), 0, "the same spot again: once")
        t:eq(WG.NoteOffers(987654841, walker, "QUEST_GREETING", { ["Walk Test"] = true }, nil, START, yes), 1, "offered by title: kept")
        t:eq(ns.db.facts.givers[Q1].yes[1].x, START.x, "where it was offered")
        t:eq(WG.NoteOffers(987654841, walker, "QUEST_DETAIL", nil, 1, { map = 1, x = 0.3, y = 0.3 }, yes), 0,
            "a quest window for another quest says nothing about this one")
        t:eq(WG.NoteOffers(987654841, walker, "GOSSIP_SHOW", nil, nil, { map = 1, x = 0.2, y = 0.2 }, function() return false end), 0,
            "a quest they shouldn't offer you (done, in your log, a requirement): nothing kept")
        t:eq(WG.NoteOffers(987654842, { name = "Stander", questStarts = { 987654843 } }, "GOSSIP_SHOW", nil, nil, ROAD, yes), 0,
            "a giver who stands in one place: nothing kept (the not-offered check covers them)")
        -- Shared: one line each, and back from a shared list.
        local lines = F.ShareLines({ givers = ns.db.facts.givers })
        local has = {}
        for _, l in ipairs(lines) do has[l] = true end
        t:ok(has["G|987654840|987654841|0|1|0.4100|0.7900"] and has["G|987654840|987654841|1|1|0.6650|0.3750"], "shared as G lines")
        local into = F.SharedGivers({}, { givers = { [Q1] = { n = 987654841, yes = { { 1443, 0.66, 0.37 } }, no = { { 1443, 0.41, 0.79 } } } } })
        t:ok(into.givers[Q1].yes[1].map == 1443 and into.givers[Q1].no[1].y == 0.79, "a shared list read back")
        local y, n = WG.OfferSpots(Q1, ns.db.facts.givers, into.givers)
        t:ok(#y == 2 and #n == 2, "yours and the shared ones together (" .. #y .. ", " .. #n .. ")")
        -- The talk keeps where you stood and the greeting's words.
        WG.NoteTalk(987654841, "Walker", "GOSSIP_SHOW", nil, 5000, ROAD, "We're on the move!\nCatch us at the camp.")
        local talk = WG.Talk(987654841)
        t:ok(talk and talk.map == 1 and talk.x == ROAD.x and talk.say == "We're on the move! Catch us at the camp.", "where and what they said")
        t:ok(pcall(ns.escorts.Lines), "the diagnostics' escorts and givers section builds")
    end)
end)

-- (0.35.870) "Flow's telling me to go talk to the same guy": a caravan's two givers walk one path; at one end
-- Rigger Gizelton gave the level 38 Gizelton Caravan where Cork Gizelton's Bodyguard for Hire was expected.
ns:Register("test", "givers: others who walk the same path are named on the step, and a wrong quest is called out", function(t)
    local WG, AT = ns.whoGives, ns.autoTurnIn
    local road = { [405] = { { { 66.5, 37.5 }, { 60, 45 }, { 45.4, 75.3 } } } }
    local other = { [406] = { { { 10, 10 }, { 12, 12 } } } }
    t:ok(WG.PathKey(road) ~= nil and WG.PathKey(road) == WG.PathKey({ [405] = { { { 66.5, 37.5 }, { 60, 45 }, { 45.4, 75.3 } } } }),
        "the same path, the same key")
    t:ok(WG.PathKey(road) ~= WG.PathKey(other) and WG.PathKey(nil) == nil, "another path, another key; none without one")
    local cork = { id = 987654860, name = "Cork Tester", spawns = { [405] = { { 66.5, 37.5 } } }, waypoints = road }
    local rigger = { id = 987654861, name = "Rigger Tester", spawns = { [405] = { { 45.4, 75.3 } } }, waypoints = road }
    local loner = { id = 987654862, name = "Loner", spawns = { [406] = { { 10, 10 } } }, waypoints = other }
    local list = {
        { id = 987654870, name = "Test Bodyguard", level = 35, starter = cork },
        { id = 987654871, name = "Test Caravan", level = 38, starter = rigger },
        { id = 987654872, name = "Elsewhere", level = 30, starter = loner },
    }
    local by = WG.Companions(list)
    local startOf = function(sp) local c = sp[405] and sp[405][1] return c and { map = 1, x = c[1] / 100, y = c[2] / 100 } or nil end
    local line = WG.CompanionLine(cork, 987654870, by, startOf)
    t:ok(line and line:find("Rigger Tester gives Test Caravan (level 38) where their path starts (45.4, 75.3)", 1, true)
        and line:find("This quest is Cork Tester's", 1, true), "the other giver and their quest named: " .. tostring(line))
    t:ok(not (line or ""):find("Elsewhere", 1, true), "a giver on another path isn't")
    t:eq(WG.CompanionLine(loner, 987654872, by, startOf), nil, "walking alone: no line")
    -- On the step itself.
    local g = { key = "pickup:987654870", title = "Test Bodyguard", text = "Accept: Test Bodyguard", details = {} }
    local q = { id = 987654870, raw = { triggerEnd = { "Escort the Test Caravan past the village", {} } }, starter = cork }
    local points = function(tables)
        local out = {}
        for _, tb in ipairs(tables) do for _, cs in pairs(tb) do for _, c in ipairs(cs) do
            if type(c[1]) == "number" then out[#out + 1] = { map = 1, x = c[1] / 100, y = c[2] / 100 }
            else for _, cc in ipairs(c) do out[#out + 1] = { map = 1, x = cc[1] / 100, y = cc[2] / 100 } end end
        end end end
        return out
    end
    local okD = pcall(WG.Decorate, g, q, points, nil, nil, 5000, { toWorld = function(_, x, y) return 1, x * 1000, y * 1000 end,
        own = {}, shared = {}, companions = by })
    local found
    for _, d in ipairs(g.details) do if d:find("Rigger Tester gives Test Caravan", 1, true) then found = true end end
    t:ok(okD and found, "the step's card names them")
    -- The quest window.
    local plan = { { goal = { key = "pickup:987654870", text = 'Cork Tester: accept "Test Bodyguard"' } } }
    local words = AT.WrongWords("Test Caravan", 987654871, "a level 38 quest, 5 above your level 33", plan)
    t:eq(words, "Test Caravan isn't on Flow's route: a level 38 quest, 5 above your level 33. Flow's step is Cork Tester: accept \"Test Bodyguard\".",
        "the quest window's warning names Flow's step")
    t:eq(AT.WrongWords("Test Caravan", 987654871, nil, plan), nil, "no reason known: nothing said")
    t:ok(not AT.WrongWords("Test Bodyguard", 987654870, "x", plan):find("Flow's step", 1, true), "the step's own quest isn't named against itself")
end)

-- (0.35.872) "Have them go to the spawn point and just say wait until they spawn, or go do another quest."
ns:Register("test", "givers: waiting where their path starts, then on to other steps, back when seen", function(t)
    local WG = ns.whoGives
    local toWorld = function(_, x, y) return 1, x * 1000, y * 1000 end
    local START = { map = 1, x = 0.665, y = 0.375 }
    local HERE = { map = 1, x = 0.665, y = 0.380 }   -- 5 yd off
    local FAR = { map = 1, x = 0.41, y = 0.79 }
    local function step() return { key = "pickup:987654890", offerAt = "start", points = { START }, details = {} } end
    local store, arrive = {}, {}
    local function check(pos, now, seen, talk)
        return WG.AwayCheck(step(), 987654890, 987654891, "Cork Tester", pos, now, seen, talk, store, arrive, toWorld)
    end
    t:eq(check(FAR, 1000), nil, "far off: nothing")
    local kind, text = check(HERE, 1000)
    t:ok(kind == "waiting" and text:find("Waiting for Cork Tester here", 1, true) and text:find("brings this back in 10 minutes", 1, true),
        "there: wait, and says until when: " .. tostring(text))
    kind = check(HERE, 1000 + WG.WAIT_SECS - 1)
    t:eq(kind, "waiting", "still within the wait")
    kind, text = check(HERE, 1000 + WG.WAIT_SECS)
    t:ok(kind == "held" and text:find("wasn't where their path starts", 1, true) and store[987654890] and store[987654890].npc == 987654891,
        "not seen by then: held, the route goes on: " .. tostring(text))
    t:eq((check(FAR, 1300)), "held", "still held while you're away")
    t:eq(check(FAR, 1300, { t = 1250 }), nil, "seen since: back on the route")
    t:eq(store[987654890], nil, "and the record is gone")
    -- Held, then the time runs out.
    store[987654890] = { t = 2000, npc = 987654891 }
    t:eq((check(FAR, 2000 + WG.AWAY_SECS)), nil, "after WG.AWAY_SECS: back by itself")
    -- Seen while you wait: no hold.
    store, arrive = {}, {}
    check(HERE, 3000)
    t:eq(check(HERE, 3000 + WG.WAIT_SECS, { t = 3010 }), nil, "they came while you waited: not held")
    -- Only a step at the start of a path.
    local other = { key = "pickup:1", points = { START }, details = {} }
    t:eq(WG.AwayCheck(other, 1, 2, "X", HERE, 5000, nil, nil, {}, {}, toWorld), nil, "a step that isn't at a path's start: nothing")
end)

-- (0.35.873) "Walk the user along the path, because there is a possibility that they'll find them on the path."
ns:Register("test", "givers: the arrow leads along a walking giver's path toward where it starts, when it's on the way", function(t)
    local WG = ns.whoGives
    -- A straight road north: y from 0 to 1000 in 50 yd steps; the giver starts at its north end (y = 1000).
    local road = {}
    for k = 0, 20 do road[#road + 1] = { cont = 1, wx = 0, wy = k * 50 } end
    local start = { cont = 1, wx = 0, wy = 1000 }
    local pt, how = WG.LeadPoint({ cont = 1, wx = 10, wy = 100 }, road, start)
    t:ok(pt and how == "along" and pt.wy > 100 and pt.wy <= 200, "on the road: a point ahead along it, toward the start")
    pt, how = WG.LeadPoint({ cont = 1, wx = 150, wy = 300 }, road, start)
    t:ok(pt and how == "join" and pt.wy == 300, "beside the road, near enough: join it first")
    t:eq(WG.LeadPoint({ cont = 1, wx = 900, wy = 100 }, road, start), nil, "the road isn't on the way: straight to the start")
    t:eq(WG.LeadPoint({ cont = 1, wx = 0, wy = 950 }, road, start), nil, "at the start already: straight there")
    t:eq(WG.LeadPoint({ cont = 2, wx = 0, wy = 100 }, road, start), nil, "another continent: nothing")
    -- Walking the other way along the path's order (the start is its first point).
    local back = {}
    for k = #road, 1, -1 do back[#back + 1] = road[k] end
    pt = WG.LeadPoint({ cont = 1, wx = 0, wy = 100 }, back, start)
    t:ok(pt and pt.wy > 100, "the path's order either way: still toward the start")
    -- On a step: its words, and an escort's note.
    local g = { giver = "Cork Tester", escortQuest = 1, leadPath = { { map = 1, x = 0, y = 0 }, { map = 1, x = 0, y = 0.5 }, { map = 1, x = 0, y = 1 } } }
    local lead, words = WG.LeadFor(g, { cont = 1, wx = 0, wy = 20 }, start, function(_, x, y) return 1, x * 1000, y * 1000 end)
    t:ok(lead and words:find("Along their path toward where it starts: you may meet Cork Tester on it", 1, true)
        and words:find("Out on the road they may have nothing on offer", 1, true) and not words:find("back at the start", 1, true),
        "its words, no unseen claim (26.51.26): " .. tostring(words))
    t:eq(WG.LeadFor({ giver = "X" }, { cont = 1, wx = 0, wy = 0 }, start), nil, "a step with no path: nothing")
end)
