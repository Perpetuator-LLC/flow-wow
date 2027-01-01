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
    local saved = { ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch, ns.db.quests.handStory, HF.Later, HF.RouteSays, HF.had, HF.wasOpen }
    ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch, ns.db.quests.handStory, HF.wasOpen = {}, {}, {}, {}, {}
    w.later = {}
    HF.Later = function(_, f) w.later[#w.later + 1] = f end
    HF.RouteSays = function() return w.route or "a step" end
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
    ns.db.quests.calledUp, ns.db.quests.handTakes, HF.watch, ns.db.quests.handStory, HF.Later, HF.RouteSays, HF.had, HF.wasOpen = unpack(saved, 1, 8)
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

-- What a mob's nameplate and tooltip say of it. -> the sign's count and its step's key, the tooltip's first row
local function seenOn(w, mob, goals)
    local QM, N = ns.questMarks, ns.nav
    local raw = w.data.GetQuest[QID]
    local into = { items = {}, keys = {}, drops = {}, steps = {} }
    QM.AddNeeds(raw, ns.needsFirst.ToFind(raw, { { text = "Heart of Grokk: 0/1", finished = w.done or false } }, ns.handFirst.Get), into)
    local item = next(into.drops[mob:lower()] or {})
    local needs, list, blocks, info = QM.NeedsFrom, N.Goals, QM.TipBlocks, ns.api.ItemInfo
    ns.api.ItemInfo = function(id) local it = w.data.GetItem[id] return it and it.name end
    QM.NeedsFrom = function(n) return into.steps[n:lower()] end
    QM.TipBlocks = function() return {} end
    N.Goals = function() return goals or {} end
    local ok, rows = pcall(ns.dropTip.RowsFor, mob, nil, false)
    QM.NeedsFrom, N.Goals, QM.TipBlocks, ns.api.ItemInfo = needs, list, blocks, info
    if not ok then error(rows) end
    return item and into.items[item], item and into.keys[item], rows[1], #rows
end
ns:Register("test", "hand-in first: the mobs that have them say so, on the nameplate and in the tooltip", function(t)
    world(t, { held = { [FANG] = 7 }, words = TEN }, function(w)
        local sign, key, row = seenOn(w, "Marsh Ape")
        t:eq(sign, "7/10", "the sign's count, as an objective's")
        t:eq(key, QID .. ":" .. GET, "for the step that gets them")
        local LINE = "Flow: Ape Fang (Marsh Fever, 7/10): chance not known from it"
        t:eq(row, LINE, "the tooltip: what, for which quest, how many; with no step on the route")
        local _, goals = steps(w)
        local _, _, routed, n = seenOn(w, "Marsh Ape", goals)
        t:eq(routed, LINE, "with its step there: the same")
        t:eq(n, select(4, seenOn(w, "Marsh Ape")), "and not twice")
        t:eq((seenOn(w, "Grokk")), nil, "nothing of it on another mob")
        w.held[FANG] = 10
        sign, _, row = seenOn(w, "Marsh Ape")
        t:ok(sign == nil and row == nil, "enough: the sign and the line go")
        w.held[FANG] = 0
        ns.db.quests.calledUp[QID .. ":1"] = { at = time() }
        sign, _, row = seenOn(w, "Marsh Ape")
        t:ok(sign == nil and row == nil, "handed in, and the mob is up: none")
        ns.db.quests.calledUp[QID .. ":1"] = nil
        sign, _, row = seenOn(w, "Marsh Ape")
        t:ok(sign == "0/10" and row ~= nil, "it got away: both are back")
        w.held[FANG], w.bank[FANG] = 7, 3
        t:eq((seenOn(w, "Marsh Ape")), nil, "the rest lies in your bank: none to loot")
    end)
    -- Only about how many: it took one of them for enough, and the tooltip said nothing.
    world(t, { held = { [FANG] = 7 }, data = data(function(d) d.GetQuest[HAND].objectivesText = { "" } end) }, function(w)
        local was = ns.handFirst.Want
        ns.handFirst.Want = function(raw, id) local _, _, link = was(raw, id); return link and 10 or nil, false, link end
        local ok, err = pcall(function()
            local sign, _, row = seenOn(w, "Marsh Ape")
            t:eq(sign, "7/~10", "not sure: the sign says about")
            t:eq(row, "Flow: Ape Fang (Marsh Fever, 7 of about 10): chance not known from it", "and so does the tooltip")
        end)
        ns.handFirst.Want = was
        t:ok(ok, "it's written: " .. tostring(err))
    end)
    local have, need = ns.areas.Count({ text = "Get Ape Fang (7 of about 10)" })
    t:ok(have == 7 and need == 10, "a step that says about has a count")
    -- And any other thing a quest needs first: a key.
    world(t, { data = data(function(d) d.GetQuest[QID].childQuests, d.GetQuest[QID].requiredSourceItems = nil, { FANG } end) }, function(w)
        local sign, _, row = seenOn(w, "Marsh Ape")
        t:ok(sign == "0/1" and row ~= nil, "a quest that needs one first: the same sign and line")
        w.done = true
        t:eq((seenOn(w, "Marsh Ape")), nil, "with the quest's objectives done: none")
    end)
end)

-- "They used up all my gorilla fangs and then the quest reset." Someone else had hit the gorillas first.
ns:Register("test", "hand-in first: it holds through those that come before, and starts again at none when it failed", function(t)
    local HF, WAVE = ns.handFirst, SECOND
    world(t, { held = { [FANG] = 10 } }, function(w)
        local raw = w.data.GetQuest[QID]
        local links = HF.Links
        local list = HF.LinksOf(raw, { get = HF.Get, friendly = function() return true end,
            def = { hand = HAND, takes = { [FANG] = 10 }, waves = { mobs = { WAVE }, text = "Drokk comes first." } } })
        HF.Links = function(r) return r == raw and list or {} end
        local ok, err = pcall(function()
            local by = steps(w)
            t:eq(by[GIVE].text, "Doctor Umba: hand in 10 Ape Fang to call up Grokk", "a number seen in the game: no about")
            t:ok(says(by[GIVE], "This uses up all 10. Drokk comes first. Someone else near by after Grokk? Group up first."), "the warning")
            HF.HandedIn(HAND)
            w.held[FANG] = 0
            local s = ns.db.quests.calledUp[QID .. ":1"]
            s.at = time() - HF.UP_SECS + 20
            by = steps(w)
            t:ok(by[GIVE] == nil and by[GET] == nil and not waits(by["1"], GIVE), "minutes later, no Grokk yet: the kill holds")
            t:ok(says(by["1"], "stay there. Drokk comes first."), "and says what comes before")
            HF.SawId(HF.watch[WAVE][QID .. ":1"], WAVE, false)
            s.at = time() - HF.UP_SECS - 20
            by = steps(w)
            t:ok(by[GIVE] == nil and by[GET] == nil, "one that comes before is in sight: the wait starts anew")
            t:eq(ns.db.quests.handStory[#ns.db.quests.handStory].what, "Drokk in sight, before Grokk", "kept for the diagnostics")
            HF.SawId(HF.watch[WAVE][QID .. ":1"], WAVE, true)
            s.wave = time() - HF.UP_SECS - 1
            by = steps(w)
            t:eq(by[GET] and by[GET].text, "Marsh Fever: Get Ape Fang 0/10 from Marsh Ape", "no Grokk, no heart, no fangs: from the start")
            t:ok(waits(by[GIVE], GET) and waits(by["1"], GIVE), "in order again")
            t:eq((seenOn(w, "Marsh Ape")), "0/10", "and the sign is back")
            ns.db.quests.calledUp[QID .. ":1"] = nil
            by = steps(w)
            t:ok(by[GET] ~= nil and by[GET].text:find("0/10", 1, true) ~= nil and waits(by[GIVE], GET), "handed in before Flow knew of it: the same")
            HF.SawId(HF.watch[WAVE][QID .. ":1"], WAVE, false)
            t:eq(ns.db.quests.calledUp[QID .. ":1"], nil, "one of those in sight that you didn't call up: nothing to you")
        end)
        HF.Links = links
        t:ok(ok, "worked out: " .. tostring(err))
    end)
    local link = { takes = {} }
    t:eq(HF.Warning(link, {}, "Eliza"), "Someone else near by after Eliza? Group up first.", "one that takes nothing uses nothing up")
    local def = ns:Get("handFirst", 348)
    t:ok(def.takes[2799] == 10 and #def.waves.mobs == 2, "Mokk: 10 fangs, two kinds come before him")
end)

ns:Register("test", "hand-in first: what happened is kept, with what the route said", function(t)
    local HF = ns.handFirst
    world(t, { held = { [FANG] = 12 } }, function(w)
        local function settle(route) w.route = route; local l = w.later; w.later = {}; for _, f in ipairs(l) do f() end end
        local story = function(i) return (ns.db.quests.handStory[i] or {}) end
        steps(w)
        w.route = "the hand-in"
        HF.Opened(HAND, {})
        t:ok(tostring(story(1).what):find("lists nothing", 1, true) ~= nil, "a page that says nothing: noted")
        HF.Opened(HAND)
        HF.HandedIn(HAND)
        w.held[FANG] = 2
        settle("the kill")
        t:eq(story(2).what, "handed in at Doctor Umba", "the hand-in")
        t:eq(story(2).took, "10 Ape Fang gone", "what it took")
        t:ok(story(2).before == "the hand-in" and story(2).after == "the kill", "the route's first step before and after")
        t:eq((ns.db.quests.handTakes[HAND] or {})[FANG], 10, "and how many it takes is known from that")
        HF.LookDone()
        local link = HF.watch[BEAST][QID .. ":1"]
        HF.Saw(link, false)
        HF.Saw(link, false)
        HF.Saw(link, true)
        w.done = true
        HF.LookDone()
        HF.LookDone()
        local said = {}
        for i, e in ipairs(ns.db.quests.handStory) do said[i] = e.what end
        t:eq(table.concat(said, "; ", 3), "Doctor Umba takes 10 Ape Fang, by what the hand-in took; Grokk in sight, alive; Grokk is dead; the objective for Grokk is done",
            "seen, dead and done, once each")
        settle("the quest's hand-in")
        t:ok(table.concat(HF.Lines(), "|"):find("Grokk is dead | the kill > the quest's hand-in", 1, true) ~= nil, "in the diagnostics")
        for i = 1, HF.STORY + 5 do HF.Note("line " .. i) end
        t:eq(#ns.db.quests.handStory, HF.STORY, "no more than that many")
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
