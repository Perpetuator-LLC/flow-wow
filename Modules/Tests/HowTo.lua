-- Self-tests for "what has to be done first" on a quest's step (26.53.38, Modules/Quests/HowTo.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). The quests are made up, in the shape Questie gives.
--
-- "I don't know where to get it ... I don't see where to get it." A step said "Kill <the mob>" for a mob that comes
-- only when an item is used at a thing, 20 yards from where the data has him.

local _, ns = ...

local QID, GIVER, YETI, WOLF, CAIRN, BAIT, HIDE = 987653701, 987653702, 987653703, 987653704, 987653705, 987653706, 987653707
local ZONE = 987
local none = function() return nil end

-- special: { { desc, icon, index, kind, { { id, name, { spots } } } } }; more: fields of the quest
local function db(special, more)
    local npcs = {
        [GIVER] = { name = "Old Marn", spawns = { [ZONE] = { { 10, 10 } } } },
        [YETI] = { name = "Icebeard", minLevel = 30, maxLevel = 30, rank = 0, spawns = { [ZONE] = { { 50, 50 } } } },
        [WOLF] = { name = "Grey Prowler", minLevel = 28, maxLevel = 29, rank = 0, spawns = { [ZONE] = { { 70, 70 }, { 72, 71 }, { 74, 73 }, { 76, 74 } } } },
    }
    local items = { [BAIT] = { name = "Frozen Haunch", npcDrops = { WOLF } }, [HIDE] = { name = "Icebeard's Hide", npcDrops = { YETI } } }
    local so = {}
    for i, s in ipairs(special or {}) do
        local list = {}
        for _, e in ipairs(s[5]) do list[e[1]] = { Id = e[1], Name = e[2], Spawns = { [ZONE] = e[3] } } end
        so[i] = { Description = s[1], Icon = s[2], RealObjectiveIndex = s[3], Type = s[4], spawnList = list }
    end
    local quest = { name = "The Icebeard", level = 30, Finisher = { NPC = { GIVER } }, Starts = { NPC = { GIVER } },
        ObjectiveData = { { Type = "item", Id = HIDE } }, SpecialObjectives = so, requiredSourceItems = { BAIT } }
    for k, v in pairs(more or {}) do quest[k] = v end
    return { GetQuest = function(id) return id == QID and quest or nil end, GetNPC = function(id) return npcs[id] end,
        GetItem = function(id) return items[id] end }
end
local AT_CAIRN = { { CAIRN, "Hollow Cairn", { { 50, 50.5 } } } }
local USE = { "Use a Frozen Haunch at the Hollow Cairn.", 4, 0, "object", AT_CAIRN }

-- What the steps ask of Flow, answered here: the zone's map, yards, what you carry. Put back after, whatever happens.
local function world(t, held, fn)
    local Q, N, H, A = ns.quests, ns.nav, ns.howTo, ns.api
    local was = { Q.UiMapForArea, N.ToWorld, N.PlayerPos, H.WhereIs, H.UseText, A.Count, N.RequestCollect, ns.db.quests.howDid, H.live, H.ItemSpell }
    local stand = {}
    Q.UiMapForArea = function(_, area) return area == ZONE and ZONE or nil end
    N.ToWorld = function(_, map, x, y) return map, x * 4000, y * 4000 end
    N.PlayerPos = none
    H.WhereIs = function(id) return held[id] end
    H.UseText = function(id) return stand.use and stand.use[id] or nil end
    A.Count = function(id) return held[id] == "bags" and 1 or 0 end
    N.RequestCollect = function(why) stand.asked = why end
    H.ItemSpell = function(id) return id == BAIT and 4321 or nil end
    ns.db.quests.howDid, H.live = {}, {}
    t:runs("the steps", fn, stand)
    Q.UiMapForArea, N.ToWorld, N.PlayerPos, H.WhereIs, H.UseText, A.Count, N.RequestCollect, ns.db.quests.howDid, H.live, H.ItemSpell = unpack(was, 1, 10)
end
local function steps(data, objectives)
    local goals, by, bad = {}, {}, {}
    ns.quests.QuestGoals(data, { id = QID, title = "The Icebeard", complete = false,
        objectives = objectives or { { text = "Icebeard's Hide: 0/1", have = 0, need = 1, finished = false } } },
        goals, { level = 40, grouped = true, waypoint = none, unplaced = bad })
    for _, g in ipairs(goals) do by[g.key:match(":(.*)$")] = g end
    for _, u in ipairs(bad) do if u.why:find("couldn't be read", 1, true) then error(u.why) end end
    for i = 1, #(objectives or { 1 }) do   -- (say why, rather than fail on a nil)
        if not by[tostring(i)] then error("no step for objective " .. i .. ": " .. (bad[1] and bad[1].why or "no reason given")) end
    end
    return by
end
local function says(g, words)
    for _, l in ipairs(g and g.details or {}) do if l:find(words, 1, true) then return true end end
    return false
end

ns:Register("test", "how to: the step says what to do first, and the arrow goes there, then to the mob", function(t)
    local H = ns.howTo
    world(t, { [BAIT] = "bags" }, function(stand)
        local data = db({ USE })
        local g = steps(data)["1"]
        t:eq(g.text, "Use Frozen Haunch at the Hollow Cairn, then kill Icebeard", "what to do, short")
        t:near(g.points[1].y, 0.505, 1e-6, "the arrow: the cairn")
        t:ok(says(g, "Icebeard isn't standing there: it comes when you do this."), "and that he isn't there yet")
        t:ok(says(g, "You have Frozen Haunch."), "you have what it needs")
        t:eq(g.kind, "collect", "still a mob's step: targeting him is a fight, not a use of the item")
        t:eq(H.Say(QID), "Use Frozen Haunch at the Hollow Cairn, then kill Icebeard. You have Frozen Haunch.", "Flow Quest Log's line")
        t:eq(H.Told(g.how), "Use Frozen Haunch at the Hollow Cairn [to do, the mob comes] needs Frozen Haunch: bags", "the export's")
        t:eq(H.ThingLines("Hollow Cairn")[1], "For The Icebeard: use Frozen Haunch here", "the cairn's own tooltip")
        t:eq(#H.ThingLines("Mailbox"), 0, "nothing on another thing")
        H.OnCast(99, function() return true end)
        t:eq(stand.asked, nil, "another spell of yours: nothing done")
        H.OnCast(4321, none)
        t:ok(stand.asked ~= nil, "the item used: the steps are gathered again")
        g = steps(data)["1"]
        t:eq(g.text, "Kill Icebeard for Icebeard's Hide 0/1", "then the mob")
        t:near(g.points[1].y, 0.5, 1e-6, "and the arrow to him")
        t:ok(says(g, "Done: Use Frozen Haunch at the Hollow Cairn."), "what you did is in the tooltip")
        t:eq(#H.ThingLines("Hollow Cairn"), 0, "and no longer on the cairn")
        ns.db.quests.howDid[QID][1] = time() - H.COMES_SECS - 1
        t:ok(steps(data)["1"].text:find("^Use Frozen Haunch") ~= nil, "not killed in five minutes: do it again")
        H.OnSeen("Icebeard")
        t:ok(steps(data)["1"].text:find("^Kill Icebeard") ~= nil, "he's there: kill him, whoever brought him")
        H.Forget(QID)
        t:eq(ns.db.quests.howDid[QID], nil, "the quest gone from your log: forgotten")
    end)
end)

ns:Register("test", "how to: what it needs, and where that is", function(t)
    local H = ns.howTo
    t:eq(H.NeedLine("Frozen Haunch", "keyring"), "You have Frozen Haunch, on your keyring.", "keyring")
    t:eq(H.NeedLine("Frozen Haunch", "mail"), "You have Frozen Haunch, but it's in your mail: take it out first.", "mail")
    t:ok(H.NeedLine("Frozen Haunch", nil, nil, true):find("the quest gives you", 1, true) ~= nil, "the quest's own")
    world(t, {}, function()
        local by = steps(db({ USE }))
        t:ok(says(by["1"], "You need Frozen Haunch first: from Grey Prowler."), "missing: who has it")
        local get = by["item:" .. BAIT]
        t:ok(get ~= nil, "its own step")
        t:eq(get and get.whyFor, QID .. ":1", "which says what it's for")
        t:eq(H.ThingLines("Hollow Cairn")[1], "For The Icebeard: use Frozen Haunch here (you don't have it yet)", "said on the cairn")
    end)
    world(t, { [BAIT] = "bank" }, function()
        t:ok(says(steps(db({ USE }))["1"], "You have Frozen Haunch, but it's in your bank: take it out first."), "in the bank")
        t:eq(H.ThingLines("Hollow Cairn")[1], "For The Icebeard: use Frozen Haunch here (it's in your bank)", "said on the cairn")
    end)
end)

ns:Register("test", "how to: the data's sentence as a row's words", function(t)
    local H = ns.howTo
    local tools = { { id = 1, name = "Tin Whistle" } }
    local function lead(desc, icon, kind, names, spots) return (H.Lead({ desc = desc, icon = icon, kind = kind, names = names, spots = spots or 1 }, tools, function(n) return n == "Ann Reed" end)) end
    for _, c in ipairs({
        { "Use a Tin Whistle at the Old Gate.", 4, "object", { "Old Gate" }, "Use Tin Whistle at the Old Gate", "the dot and the article go" },
        { "Step 2: open the crate!", 4, "object", { "Damp Crate" }, "Open the crate", "a numbered one; its thing is named already" },
        { "Use it", 4, "object", { "Rusted Lever" }, "Use the Rusted Lever", "it: what" },
        { "Throw the Tin Whistle into it", 4, "monster", { "Bog Beast" }, "Throw the Tin Whistle into the Bog Beast", "into what", 40 },
        { "Get dizzy and cure it", 17, "monster", { "Bog Beast" }, "Get dizzy and cure it", "an it of the sentence's own stays" },
        { "Place the meat", 4, "object", { "Flat Slab" }, "Place the meat at the Flat Slab", "where" },
        { "Use the Tin Whistle", 17, "monster", { "Bog Beast" }, "Use the Tin Whistle on the Bog Beast", "on whom", 40 },
        { "Open the box", 4, "object", { "Marn's Stash" }, "Open the box (Marn's Stash)", "a thing by another name" },
        { "Ask for a ride", 5, "monster", { "Ann Reed" }, "Talk to Ann Reed: ask for a ride", "whom to talk to" },
        { "Summon the beast", 3, "object", { "Beast Circle Spell Focus (DND)" }, "Summon the beast", "no name a player never sees" },
    }) do
        local names = {}
        for _, n in ipairs(c[4]) do names[#names + 1] = H.Name(n) end
        t:eq(lead(c[1], c[2], c[3], names, c[7]), c[5], c[6])
    end
    t:eq(lead("Glowmoss", 4, "object", { "Glowmoss Patch" }), nil, "one word: nothing to do")
    t:eq(lead("Use it when she tells you to", 4, "object", { "Altar", "Fire" }), nil, "it, of two things: not said")
    t:eq(lead(string.rep("Hold them off a little longer ", 4), 4, "object", { "Altar" }), nil, "too long for a row")
    t:eq(H.Row({ "Open the cage" }, 0, 1, { mobs = { "Bog Beast" }, fight = true, have = 1, need = 3, item = "Bog Tooth" }),
        "Open the cage, then kill Bog Beast for Bog Tooth 1 -> 3", "several to get: the count")
    t:eq(H.Row({ "Open the portal" }, 0, 1, { mobs = {}, words = "Portals closed: 1/3" }), "Open the portal (Portals closed: 1 -> 3)", "no kill: the quest log's words")
    t:eq(H.Row({ "Use the Tin Whistle on the Bog Beast's corpse" }, 0, 1, { mobs = { "Bog Beast" }, fight = true }),
        "Kill Bog Beast, then use the Tin Whistle on the Bog Beast's corpse", "a corpse: the kill first")
    t:ok(#H.Row({ string.rep("a", 60), string.rep("b", 60) }, 0, 2, { mobs = {} }) <= H.ROW_MAX, "too much for a row: the first of two")
end)

ns:Register("test", "how to: a long text, only a name, or whoever takes the quest is a line in the tooltip", function(t)
    world(t, { [BAIT] = "bags" }, function()
        local long = "Hold the hill until the horn has sounded twice and the last of the raiders is down, and then search the cairn."
        local g = steps(db({ { long, 4, 0, "object", AT_CAIRN } }))["1"]
        t:eq(g.text, "Kill Icebeard for Icebeard's Hide 0/1", "too long for a row: the step's own words")
        t:ok(says(g, "How: Hold the hill until the horn"), "all of it in the tooltip")
        t:near(g.points[1].y, 0.505, 1e-6, "and the arrow where it's done")
        g = steps(db({ { "Cairn", 4, 0, "object", AT_CAIRN } }))["1"]
        t:ok(says(g, "Marked for it: Hollow Cairn."), "a name: said as one")
        t:near(g.points[1].y, 0.5, 1e-6, "and nothing to go and do")
        g = steps(db({ { "Lead him to Old Marn", 3, 0, "object", AT_CAIRN } }))["1"]
        t:near(g.points[1].y, 0.5, 1e-6, "ends with who takes the quest: not a place to go first")
        t:ok(says(g, "How: Lead him to Old Marn."), "but said")
        g = steps(db({}))["1"]
        t:eq(g.text, "Kill Icebeard for Icebeard's Hide 0/1", "no instruction: as before")
        t:eq(g.how, nil, "and nothing noted")
    end)
end)

ns:Register("test", "how to: one for an objective, one for the whole quest, several in a row", function(t)
    world(t, { [BAIT] = "bags" }, function()
        local two = { ObjectiveData = { { Type = "monster", Id = WOLF }, { Type = "item", Id = HIDE } } }
        local log = { { text = "Grey Prowler slain: 0/5", have = 0, need = 5, finished = false }, { text = "Icebeard's Hide: 0/1", have = 0, need = 1, finished = false } }
        local by = steps(db({ { USE[1], 4, 2, "object", AT_CAIRN } }, two), log)
        t:ok(by["1"].how == nil and by["2"].how ~= nil, "the second objective's: only there")
        by = steps(db({ USE }, two), log)
        t:ok(by["1"].how ~= nil and by["2"].how ~= nil, "the quest's: on each")
        t:ok(by["1"].text:find("0 -> 5", 1, true) ~= nil, "with its count: " .. by["1"].text)
        ns.howTo.OnCast(4321, none)
        by = steps(db({ USE }, two), log)
        t:ok(by["1"].how.done == false and by["2"].how.done == true, "five to do: again for each; one: done")
        ns.howTo.Forget(QID)
        by = steps(db({ { "Clear the snow", 4, 0, "object", { { CAIRN + 9, "Snow Heap", { { 40, 40 } } } } }, USE }))
        t:near(by["1"].points[1].x, 0.4, 1e-6, "two things to do: the first one's place")
        t:ok(says(by["1"], "2. Use Frozen Haunch at the Hollow Cairn") and says(by["1"], "3. Kill Icebeard"), "all of them in the tooltip")
        ns.howTo.OnCast(4321, none)
        by = steps(db({ { "Clear the snow", 4, 0, "object", { { CAIRN + 9, "Snow Heap", { { 40, 40 } } } } }, USE }))
        t:ok(by["1"].how.done, "the later one done: so was the first")
    end)
end)

ns:Register("test", "how to: without the data's words, the item's own; and mobs that are simply out there", function(t)
    local H = ns.howTo
    t:eq(H.FromUse("Place upon the Hollow Cairn.", "Frozen Haunch"), "Place Frozen Haunch upon the Hollow Cairn", "its use, with its name")
    t:eq(H.FromUse("Restores 200 health over 10 sec.", "Frozen Haunch"), nil, "not something to do at a place")
    world(t, { [BAIT] = "bags" }, function(stand)
        stand.use = { [BAIT] = "Place upon the Hollow Cairn." }
        local g = steps(db({}))["1"]
        t:eq(g.text, "Place Frozen Haunch upon the Hollow Cairn, then kill Icebeard", "the step")
        t:eq(H.ThingLines("Hollow Cairn")[1], "For The Icebeard: place Frozen Haunch upon the Hollow Cairn", "and the thing it names")
        stand.use = { [BAIT] = "Restores 200 health over 10 sec." }
        g = steps(db({}))["1"]
        t:ok(g.text:find("^Kill Icebeard") ~= nil and says(g, "Frozen Haunch: Restores 200 health"), "else only a line")
    end)
    local p = { desc = "Shake the tree", icon = 4, names = { "Tree" } }
    t:eq(H.Comes(p, p.desc, { { name = "Bog Beast", spots = 12 } }, {}, 10), nil, "seen at a dozen places: nothing is said of it")
    t:eq(H.Comes(p, p.desc, { { name = "Bog Beast", spots = 1 } }, {}, 400), nil, "one place, far from here: nor then")
    t:eq(H.Comes(p, p.desc, { { name = "Bog Beast", spots = 0 } }, {}, nil), "comes", "no place at all: it comes")
    t:eq(H.Comes({ desc = "Open the cage", icon = 4, names = { "Cage" } }, "Open the cage", { { name = "Bog Beast", spots = 1 } }, {}, 3), "behind", "in a cage: it is there")
end)

ns:Register("test", "how to: where a quest's item is used its button doesn't go quiet, and the row isn't folded away", function(t)
    local X, BS = ns.extraButtons, ns.buttonsStay
    local use = { type = "item", item = "item:" .. BAIT, kind = "action", label = "Use Frozen Haunch", here = true }
    local why, ids = X.DueWhy({ use }, false, false)
    t:ok(why ~= nil and ids == nil, "at the place: up, with nothing that goes quiet")
    t:ok(not BS.QuietStep({ since = 0, seen = {} }, ids, BS.QUIET_AFTER * 5, false, nil), "however long you read the quest there")
    use.here = nil
    why, ids = X.DueWhy({ use }, false, false)
    t:ok(why ~= nil and ids ~= nil and #ids == 1, "elsewhere: as any other thing that's due")
    local A, QI, def = ns.api, ns.questItems, ns:Get("action", "quest:item")
    local count, itemFor = A.Count, QI.ItemFor
    A.Count, QI.ItemFor = function() return 1 end, function() return BAIT end
    local g = { key = QID .. ":1", kind = "collect", how = { done = false } }
    local ok, s = pcall(def.get, { goal = g, at = true })
    g.how.done = true
    local ok2, after = pcall(def.get, { goal = g, at = true })
    A.Count, QI.ItemFor = count, itemFor
    t:ok(ok and ok2, "the action answers")
    if ok and s then t:ok(s.here == true, "still to do here: marked") end
    if ok2 and after then t:eq(after.here, nil, "done, the mob is next: not") end
    local fold = { kind = "collect", areaGroup = "a", title = "x", text = "y", points = { {}, {} } }
    t:ok(ns.areas.Foldable(fold), "a step to kill in an area can share a row")
    fold.how = { done = false }
    t:ok(not ns.areas.Foldable(fold), "not while something is done first at one place")
end)
