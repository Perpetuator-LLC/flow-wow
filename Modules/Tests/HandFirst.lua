-- Self-tests for a quest's mob that only comes once you've handed something in (26.53.166, Modules/Quests/HandFirst.lua).
-- The quests are made up, in the shape Questie gives.
--
-- "It just says kill Mokk the Savage, but it's not reading ahead where I need to bring the witch doctor the gorilla fangs."

local _, ns = ...

local QID, HAND = 987655001, 987655002
local GIVER, DOCTOR, BEAST, APE, SECOND, HEART, FANG, ALTAR = 987655010, 987655011, 987655012, 987655013, 987655014, 987655015, 987655016, 987655017
local ZONE = 987
local none = function() return nil end

local function data(more)
    local d = {
        GetQuest = {
            [QID] = { Id = QID, name = "Marsh Fever", level = 30, childQuests = { HAND }, Starts = { NPC = { GIVER } }, Finisher = { NPC = { GIVER } },
                ObjectiveData = { { Type = "item", Id = HEART } } },
            [HAND] = { Id = HAND, name = "Marsh Fever", level = 30, parentQuest = QID, IsRepeatable = true, Starts = { NPC = { DOCTOR } }, Finisher = { NPC = { DOCTOR } },
                ObjectiveData = { { Type = "item", Id = FANG } } },
        },
        GetNPC = {
            [GIVER] = { name = "Old Marn", spawns = { [ZONE] = { { 10, 10 } } } },
            [DOCTOR] = { name = "Doctor Umba", friendlyToFaction = "AH", spawns = { [ZONE] = { { 35.3, 60.4 } } } },
            [BEAST] = { name = "Grokk", minLevel = 30, maxLevel = 30, rank = 0, spawns = { [ZONE] = { { 35.05, 60.9 } } } },
            [SECOND] = { name = "Drokk", minLevel = 30, maxLevel = 30, rank = 0, spawns = { [ZONE] = { { 35.1, 60.8 } } } },
            [APE] = { name = "Marsh Ape", minLevel = 29, maxLevel = 30, rank = 0, spawns = { [ZONE] = { { 50, 50 }, { 52, 51 } } } },
        },
        GetObject = { [ALTAR] = { name = "Old Altar", spawns = { [ZONE] = { { 35.3, 60.4 } } } } },
        GetItem = {
            [HEART] = { name = "Heart of Grokk", npcDrops = { BEAST } },
            [FANG] = { name = "Ape Fang", npcDrops = { APE } },
        },
    }
    if more then more(d) end
    return d
end

-- The world as the steps ask for it. w: { held = { [item] = n }, bank = { [item] = n }, log = { [quest] = true }, done (the objective),
-- words = the game's objectives for the hand-in, now }
local function world(t, w, fn)
    local HF, Q, N, A, H, QH, SP, DI = ns.handFirst, ns.quests, ns.nav, ns.api, ns.howTo, ns.questHeld, ns.skillPlan, ns.disposition
    local was = { HF.Get, HF.Objectives, Q.InLog, Q.LogIds, Q.UiMapForArea, N.ToWorld, N.PlayerPos, N.GotIt, A.Count, H.OnKeyring, H.UseText, QH.InMail, QH.InBank,
        SP.BankCount, ns.writs.Objectives, HF.Wait, ns.questMarks.Again, DI.Invalidate, ns.needsFirst.live, ns.needsFirst.after, ns.needsFirst.had, Q.QuestieGet }
    local saved = { ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch }
    ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch = {}, {}, {}
    w.held, w.bank, w.log = w.held or {}, w.bank or {}, w.log or { [QID] = true }
    w.data = w.data or data()
    HF.Get = function(kind, id) return w.data[kind] and w.data[kind][id] end
    Q.QuestieGet = function(_, kind, id) return HF.Get(kind, id) end
    HF.Objectives = function() return w.objectives or { { text = "Heart of Grokk: 0/1", finished = w.done or false } } end
    Q.InLog = function(_, id) return w.log[id] == true end
    Q.LogIds = function() return w.log end
    Q.UiMapForArea = function(_, area) return area == ZONE and ZONE or nil end
    N.ToWorld = function(_, map, x, y) return map, x * 4000, y * 4000 end
    N.PlayerPos = none
    N.GotIt = function(why) w.asked = why end
    A.Count = function(id) return w.held[id] or 0 end
    H.OnKeyring = function() return false end
    H.UseText = none
    QH.InMail = function() return 0 end
    QH.InBank = function(id) return w.bank[id] or 0 end
    SP.BankCount = function(id) return w.bank[id] or 0 end
    ns.writs.Objectives = function() return w.words or {} end
    HF.Wait = function() end
    ns.questMarks.Again = function() end
    DI.Invalidate = function() end
    ns.needsFirst.live, ns.needsFirst.after, ns.needsFirst.had = {}, {}, {}
    t:runs("the steps", fn, w)
    HF.Get, HF.Objectives, Q.InLog, Q.LogIds, Q.UiMapForArea, N.ToWorld, N.PlayerPos, N.GotIt, A.Count, H.OnKeyring, H.UseText, QH.InMail, QH.InBank,
        SP.BankCount, ns.writs.Objectives, HF.Wait, ns.questMarks.Again, DI.Invalidate, ns.needsFirst.live, ns.needsFirst.after, ns.needsFirst.had, Q.QuestieGet = unpack(was, 1, 22)
    ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch = unpack(saved, 1, 3)
end
local function steps(w, level, grouped)
    local goals, by, bad = {}, {}, {}
    local db = {}
    for kind, list in pairs(w.data) do db[kind] = function(id) return list[id] end end
    local objectives = w.objectives or { { text = "Heart of Grokk: 0/1", have = 0, need = 1, finished = w.done or false } }
    ns.quests.QuestGoals(db, { id = QID, title = "Marsh Fever", complete = false, objectives = objectives }, goals,
        { level = level or 40, grouped = grouped ~= false, waypoint = none, unplaced = bad })
    for _, g in ipairs(goals) do by[g.key:match(":(.*)$")] = g end
    for _, u in ipairs(bad) do if u.why:find("couldn't be read", 1, true) then error(u.why) end end
    return by, goals
end
local function waits(g, key)
    for _, k in ipairs(g and g.deps or {}) do if k == QID .. ":" .. key then return true end end
    return false
end
local function says(g, words)
    for _, l in ipairs(g and g.details or {}) do if l:find(words, 1, true) then return true end end
    return false
end
local GET, GIVE = "item:" .. FANG, "hand:" .. HAND
local TEN = { { text = "0/10 Ape Fang", type = "item", numRequired = 10 } }
local function links(d, o)
    local opts = { get = function(kind, id) return d[kind][id] end, friendly = function(npc) return npc.friendlyToFaction ~= "A" end }
    for k, v in pairs(o or {}) do opts[k] = v end
    return ns.handFirst.LinksOf(d.GetQuest[QID], opts)
end

ns:Register("test", "hand-in first: which hand-in calls up which mob, and which doesn't", function(t)
    local l = links(data())
    t:eq(#l, 1, "a repeatable of the quest, its giver beside the mob's only spot")
    t:eq(l[1] and l[1].calls, "Grokk", "the mob")
    t:eq(l[1] and l[1].who.name, "Doctor Umba", "who calls it up")
    t:eq(l[1] and l[1].takes[1], FANG, "what they take")
    local function no(what, change) t:eq(#links(data(change)), 0, what) end
    no("the mob stands in two places", function(d) d.GetNPC[BEAST].spawns[ZONE][2] = { 70, 70 } end)
    no("the giver is somewhere else", function(d) d.GetNPC[DOCTOR].spawns = { [ZONE] = { { 40, 60.4 } } } end)
    no("not repeatable: a quest to pick up", function(d) d.GetQuest[HAND].IsRepeatable = false end)
    no("not filed under this quest", function(d) d.GetQuest[QID].childQuests = nil end)
    no("the giver is the other side's", function(d) d.GetNPC[DOCTOR].friendlyToFaction = "A" end)
    no("others drop it too", function(d) d.GetItem[HEART].npcDrops = { BEAST, APE } end)
    no("the hand-in gives the thing itself", function(d) d.GetItem[HEART].questRewards = { HAND } end)
    no("the mob is in a dungeon, with no spot", function(d) d.GetNPC[BEAST].spawns = { [ZONE] = { { -1, -1 } } }; d.GetNPC[DOCTOR].spawns = { [ZONE] = { { -1, -1 } } } end)
    l = links(data(function(d)
        d.GetQuest[QID].ObjectiveData = { { Type = "monster", Id = BEAST } }
        d.GetQuest[HAND].Starts, d.GetQuest[HAND].ObjectiveData = { GameObject = { ALTAR } }, {}
    end))
    t:ok(l[1] and l[1].who.thing and #l[1].takes == 0, "a mob to kill, called up at a thing that takes nothing")
    l = links(data(function(d) d.GetNPC[BEAST].spawns = nil end), { def = { hand = HAND, calls = "Grokk", mob = BEAST, objective = 1, note = "Last of three." } })
    t:eq(l[1] and l[1].note, "Last of three.", "one the data can't tell, registered")
end)

ns:Register("test", "hand-in first: get the things, hand them in, then the kill", function(t)
    world(t, { held = { [FANG] = 7 }, words = TEN }, function(w)
        local by = steps(w)
        t:eq(by[GET] and by[GET].text, "Marsh Fever: Get Ape Fang 7/10 from Marsh Ape", "the missing ones, with your count")
        t:eq(by[GIVE] and by[GIVE].text, "Doctor Umba: hand in 10 Ape Fang to call up Grokk", "then whoever calls it up")
        t:eq(by[GIVE] and by[GIVE].npcs[1], "Doctor Umba", "the arrow's person")
        t:ok(waits(by[GIVE], GET), "the hand-in waits for the fangs")
        t:ok(waits(by["1"], GIVE), "the kill waits for the hand-in")
        t:ok(not waits(by["1"], GET), "and only for that")
        t:eq(by["1"].after, "it's called up", "said on its row")
        t:ok(says(by["1"], "First: Doctor Umba: hand in 10 Ape Fang"), "and why, in its tooltip")
        t:ok(says(by[GET], "For this: Doctor Umba"), "the fangs' step says what they're for")
        t:ok(says(by[GIVE], "You carry 7 of 10 Ape Fang"), "the hand-in's says how many you have")
        t:ok(says(by[GIVE], "Flow never does"), "and that you click it")
        -- (Held off the route: what waits for it goes too, with the reason.)
        by[GET].blockedBy = "a test"
        local _, held = ns.nav.HoldForDropped({ by["1"] }, { [by[GIVE].key] = by[GIVE], [by["1"].key] = by["1"] })
        t:ok(held[1] and held[1].blockedBy:find("first: Doctor Umba", 1, true) ~= nil, "off the route: the reason is shown")
        w.held[FANG] = 10
        by = steps(w)
        t:eq(by[GET], nil, "ten of them: none to get")
        t:ok(by[GIVE] ~= nil and #by[GIVE].deps == 0, "hand them in now")
    end)
end)

ns:Register("test", "hand-in first: called up, the kill is free; gone again, it starts over", function(t)
    local HF, NF = ns.handFirst, ns.needsFirst
    world(t, { held = { [FANG] = 10 }, words = TEN }, function(w)
        local by = steps(w)
        local give, kill = by[GIVE].key, by["1"].key
        HF.HandedIn(HAND)
        t:ok(w.asked ~= nil, "the steps are gathered at once")
        w.held[FANG] = 0
        by = steps(w)
        t:eq(by[GIVE], nil, "handed in: that step is gone")
        t:eq(by[GET], nil, "and no fangs to get")
        t:ok(by["1"] and not waits(by["1"], GIVE) and by["1"].after == nil, "the kill waits for nothing")
        t:eq(NF.after[give], kill, "where you were held, the hold goes on to the kill")
        local s = ns.db.quests.calledUp[QID .. ":1"]
        s.at = time() - HF.UP_SECS - 1
        by = steps(w)
        t:ok(by[GIVE] ~= nil and by[GET] ~= nil, "not seen for a while: from the start")
        -- It's there already: you see it.
        w.asked = nil
        local link = HF.watch[BEAST] and HF.watch[BEAST][QID .. ":1"]
        t:ok(link ~= nil, "it's looked for")
        HF.Saw(link, true)
        t:ok(steps(w)[GIVE] ~= nil, "lying dead before you called it up: nothing to you")
        HF.Saw(link, false)
        t:ok(w.asked ~= nil, "in sight alive: gathered at once")
        t:eq(steps(w)[GIVE], nil, "and the kill isn't held back")
        HF.Saw(link, true)
        t:eq(steps(w)[GIVE], nil, "just dead: time to loot")
        ns.db.quests.calledUp[QID .. ":1"].dead = time() - HF.LOOT_SECS - 1
        t:ok(steps(w)[GIVE] ~= nil, "dead and not yours: from the start")
        ns.db.quests.calledUp[QID .. ":1"] = nil
        w.done = true
        HF.HandedIn(HAND)
        t:eq(ns.db.quests.calledUp[QID .. ":1"], nil, "with the objective done, a hand-in calls up nothing")
    end)
end)

ns:Register("test", "hand-in first: how many, by its page, the game, the words; else not said", function(t)
    local HF = ns.handFirst
    world(t, { held = { [FANG] = 3 } }, function(w)
        local by = steps(w)
        t:eq(by[GIVE] and by[GIVE].text, "Doctor Umba: hand in Ape Fang to call up Grokk", "nobody has said: no number")
        t:ok(says(by[GIVE], "isn't sure how many"), "and it says so")
        t:eq(by[GET], nil, "with some of them: to whoever takes them, whose page says it")
        t:ok(HF.Learn(HAND, { { id = FANG, name = "Ape Fang", n = 5 } }), "the page is open")
        t:ok(not HF.Learn(HAND, { { id = FANG, name = "Ape Fang", n = 5 } }), "the same again: nothing new")
        by = steps(w)
        t:eq(by[GIVE].text, "Doctor Umba: hand in 5 Ape Fang to call up Grokk", "its number from then on")
        t:eq(by[GET] and by[GET].text, "Marsh Fever: Get Ape Fang 3/5 from Marsh Ape", "and two to get")
    end)
    local about = { child = HAND, takes = { FANG }, words = "", about = { [FANG] = 10 } }
    world(t, {}, function(w)
        local n, sure = HF.Number(about, FANG)
        t:ok(n == 10 and sure == false, "a registered number: only about")
        about.words = "bring me 6 ape fangs."
        n, sure = HF.Number(about, FANG)
        t:ok(n == 6 and sure, "the quest's words go before it")
        w.words = TEN
        t:eq((HF.Number(about, FANG)), 10, "and the game's before those")
    end)
    t:eq(ns.needsFirst.GetText({ name = "Ape Fang", from = {}, have = 7, want = 10, about = true }), "Get Ape Fang (7 of about 10)", "and so on the step that gets them")
    t:eq(HF.Things({ { name = "Ape Fang", want = 10, sure = false }, { name = "Wine", want = 5, sure = true } }), "about 10 Ape Fang and 5 Wine", "said as about")
end)

ns:Register("test", "hand-in first: a sign and your count on the mobs that have them", function(t)
    world(t, { held = { [FANG] = 7 }, words = TEN }, function(w)
        local raw = w.data.GetQuest[QID]
        local e = ns.handFirst.ToFind(raw)[1]
        t:ok(e and e.short and e.have == 7 and e.want == 10, "7 of 10")
        t:eq(e and e.from[1], "Marsh Ape", "on whoever drops them")
        w.held[FANG] = 10
        e = ns.handFirst.ToFind(raw)[1]
        t:ok(e and not e.short and #e.from == 0, "all of them: no sign")
        ns.db.quests.calledUp[QID .. ":1"] = { at = time() }
        t:eq(#ns.handFirst.ToFind(raw), 0, "called up: none")
    end)
end)

ns:Register("test", "hand-in first: your bags keep them for the quest while it's open", function(t)
    local Q, L = ns.quests, ns.leftovers
    world(t, { held = { [FANG] = 7 }, words = TEN }, function(w)
        local raw = w.data.GetQuest[QID]
        t:ok(L.AddQuest({}, raw)[FANG] == true, "for a quest in your log, no leftover")
        t:eq(ns.quests.SourceItems(raw)[1], FANG, "needed first")
        t:eq(ns.needsFirst.WantOf(raw, "Ape Fang", FANG), 10, "as many as the hand-in takes")
        ns.db.quests.calledUp[QID .. ":1"] = { at = time() }
        t:eq(#Q.SourceItems(raw), 0, "called up: none to get")
        t:ok(L.AddQuest({}, raw)[FANG] == true, "and still kept, should it get away")
        w.done = true
        t:eq(L.AddQuest({}, raw)[FANG], nil, "the objective done: left over again")
    end)
end)

ns:Register("test", "hand-in first: out of the bank, held with the kill, and no second step for it", function(t)
    local HF = ns.handFirst
    world(t, { held = { [FANG] = 7 }, bank = { [FANG] = 20 }, words = TEN }, function(w)
        local by = steps(w)
        t:eq(by.bank and by.bank.fetch[FANG], 3, "the three missing are in the bank")
        t:eq(by[GET], nil, "so none to loot")
        t:ok(waits(by[GIVE], "bank"), "the hand-in waits for the bank")
        t:ok(not waits(by["1"], "bank"), "the kill for the hand-in")
        w.bank[FANG] = 1
        by = steps(w)
        t:ok(by.bank ~= nil and by[GET] ~= nil, "one there: that one, and the rest looted")
        local groups = HF.Others({ { who = "Doctor Umba", quests = { { id = HAND }, { id = 987655099 } } }, { who = "Another", quests = { { id = HAND } } } })
        t:ok(#groups == 1 and #groups[1].quests == 1, "its hand-in isn't offered a second time as a repeatable")
    end)
    world(t, { held = { [FANG] = 10 }, words = TEN, data = data(function(d) d.GetNPC[BEAST].rank = 1 end) }, function(w)
        local by = steps(w, 20, false)
        t:ok(by["1"] and by["1"].heldAt ~= nil, "the mob is too hard for now")
        t:ok(by[GIVE] and by[GIVE].blockedBy ~= nil, "so it isn't called up either")
    end)
    world(t, { data = data(function(d) d.GetItem[FANG].npcDrops = nil end) }, function(w)
        t:ok(tostring(steps(w)[GIVE].blockedBy):find("you need Ape Fang first", 1, true) ~= nil, "nobody knows where they're found: it says what's missing")
        w.held[FANG] = 1
        t:eq(steps(w)[GIVE].blockedBy, nil, "with one in your bags: go and see how many")
    end)
    world(t, { log = { [QID] = true, [HAND] = true }, words = TEN }, function(w)
        local by = steps(w)
        t:eq(by[GIVE], nil, "taken already: its own steps stand")
        local after = false
        for _, k in ipairs(by["1"].deps or {}) do after = after or k == HAND .. ":done" end
        t:ok(after, "and the kill comes after them")
    end)
end)

ns:Register("test", "hand-in first: one hand-in for two mobs is one step", function(t)
    local w = { held = { [FANG] = 10 }, words = TEN,
        objectives = { { text = "Grokk slain: 0/1", have = 0, need = 1, finished = false }, { text = "Drokk slain: 0/1", have = 0, need = 1, finished = false } },
        data = data(function(d) d.GetQuest[QID].ObjectiveData = { { Type = "monster", Id = BEAST }, { Type = "monster", Id = SECOND } } end) }
    world(t, w, function()
        local by, goals = steps(w)
        local n = 0
        for _, g in ipairs(goals) do if g.key == QID .. ":" .. GIVE then n = n + 1 end end
        t:eq(n, 1, "one step")
        t:eq(by[GIVE].text, "Doctor Umba: hand in 10 Ape Fang to call up Grokk and Drokk", "both named")
        t:ok(waits(by["1"], GIVE) and waits(by["2"], GIVE), "both wait for it")
    end)
end)

ns:Register("test", "hand-in first: never skipped as not offered", function(t)
    local HF = ns.handFirst
    world(t, {}, function(w)
        t:ok(HF.Uses(HAND), "your quest needs it")
        local Q, offered = ns.quests, {}
        t:ok((Q.OfferedNow("QUEST_PROGRESS", true, HAND) or {})[HAND], "its own page is open: it's on offer")
        t:eq((Q.OfferedNow("QUEST_PROGRESS", true, QID) or {})[QID], nil, "one in your log: nothing new")
        t:ok(Q.HandInsOffered(offered, { { questID = HAND }, { questID = QID } }), "a list of hand-ins")
        t:ok(offered[HAND] and not offered[QID], "the one that isn't in your log is on offer")
        t:ok(not Q.HandInsOffered({}, {}), "no list: nothing to conclude")
        w.done = true
        t:ok(not HF.Uses(HAND), "not any more")
    end)
end)
