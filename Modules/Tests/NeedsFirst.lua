-- Self-tests for what a quest needs first (26.53.56, Modules/Quests/NeedsFirst.lua). The quests are made up, in the shape
-- Questie gives, with the row Questie itself fills in for a needed item once it has drawn the quest.
--
-- "I got Cozzle's key and it keeps telling me to go back to Cozzle, it should take me to the footlocker."

local _, ns = ...

local QID, GIVER, MOB, SELLER, BOX, PILE, KEY, PAPERS, SOIL = 987654801, 987654802, 987654803, 987654804, 987654805, 987654806, 987654807, 987654808, 987654809
local ZONE = 988
local none = function() return nil end

local NPCS = {
    [GIVER] = { name = "Old Marn", spawns = { [ZONE] = { { 10, 10 } } } },
    [MOB] = { name = "Overseer Brill", minLevel = 30, maxLevel = 30, rank = 0, spawns = { [ZONE] = { { 40, 40 } } } },
    [SELLER] = { name = "Tilda Moss", friendlyToFaction = "AH", spawns = { [ZONE] = { { 20, 20 } } } },
}
local OBJECTS = { [BOX] = { name = "Brill's Strongbox", spawns = { [ZONE] = { { 42, 41 } } } }, [PILE] = { name = "Dirt Pile", spawns = { [ZONE] = { { 60, 60 } } } } }

-- o: { need = item, from = "mob" | "pile" | "seller", papers = the objective's record, special, more = the quest's fields }
local function db(o)
    o = o or {}
    local need, from = o.need or KEY, o.from or "mob"
    local names = { [KEY] = "Brill's Key", [SOIL] = "Grey Soil" }
    local items = {
        [need] = { name = names[need], npcDrops = from == "mob" and { MOB } or nil, objectDrops = from == "pile" and { PILE } or nil,
            vendors = from == "seller" and { SELLER } or nil },
        [PAPERS] = o.papers or { name = "Valve Papers", objectDrops = { BOX } },
    }
    -- (Questie's own row: the item, and everyone who has it.)
    local who = from == "mob" and { MOB, NPCS[MOB] } or from == "pile" and { PILE, OBJECTS[PILE] } or { SELLER, NPCS[SELLER] }
    local special = { [need] = { Type = "item", Id = need, isSpecial = true, Description = names[need],
        spawnList = { [who[1]] = { Id = who[1], Name = who[2].name, Spawns = who[2].spawns } } } }
    for i, s in ipairs(o.special or {}) do special[i] = s end
    local quest = { name = "Valves for Marn", level = 30, Finisher = { NPC = { GIVER } }, Starts = { NPC = { GIVER } },
        ObjectiveData = { { Type = "item", Id = PAPERS } }, SpecialObjectives = special, requiredSourceItems = { need },
        Description = { "Bring the Valve Papers to Old Marn." } }
    for k, v in pairs(o.more or {}) do quest[k] = v end
    return { GetQuest = function(id) return id == QID and quest or nil end, GetNPC = function(id) return NPCS[id] end,
        GetObject = function(id) return OBJECTS[id] end, GetItem = function(id) return items[id] end }
end

-- What the steps ask of Flow, answered here. held: { [item] = how many in your bags }, and .keyring, .bank, .mail = an item
local function world(t, held, fn)
    local Q, N, H, A, QH, NF = ns.quests, ns.nav, ns.howTo, ns.api, ns.questHeld, ns.needsFirst
    local was = { Q.UiMapForArea, N.ToWorld, N.PlayerPos, H.OnKeyring, H.UseText, A.Count, N.GotIt, ns.db.quests.howDid, H.ItemSpell, QH.InMail, ns.db.bank, N.Goals }
    local stand = { goals = {} }
    Q.UiMapForArea = function(_, area) return area == ZONE and ZONE or nil end
    N.ToWorld = function(_, map, x, y) return map, x * 4000, y * 4000 end
    N.PlayerPos = none
    H.OnKeyring = function(id) return held.keyring == id end
    H.UseText = none
    A.Count = function(id) return held[id] or 0 end
    N.GotIt = function(why) stand.asked = why end
    H.ItemSpell = function(id) return id == KEY and 4321 or nil end
    QH.InMail = function(id) return held.mail == id and 1 or 0 end
    ns.db.bank = { items = held.bank and { [held.bank] = 1 } or {} }
    N.Goals = function() return stand.goals end
    ns.db.quests.howDid = {}
    NF.live, NF.after, NF.had, NF.opened = {}, {}, {}, nil
    t:runs("the steps", fn, stand)
    Q.UiMapForArea, N.ToWorld, N.PlayerPos, H.OnKeyring, H.UseText, A.Count, N.GotIt, ns.db.quests.howDid, H.ItemSpell, QH.InMail, ns.db.bank, N.Goals = unpack(was, 1, 12)
end
local function steps(data, objectives)
    local goals, by, bad = {}, {}, {}
    ns.quests.QuestGoals(data, { id = QID, title = "Valves for Marn", complete = false,
        objectives = objectives or { { text = "Valve Papers: 0/1", have = 0, need = 1, finished = false } } },
        goals, { level = 40, grouped = true, waypoint = none, unplaced = bad })
    for _, g in ipairs(goals) do by[g.key:match(":(.*)$")] = g end
    for _, u in ipairs(bad) do if u.why:find("couldn't be read", 1, true) then error(u.why) end end
    if not by["1"] then error("no step for the objective: " .. (bad[1] and bad[1].why or "no reason given")) end
    return by, goals
end
local function says(g, words)
    for _, l in ipairs(g and g.details or {}) do if l:find(words, 1, true) then return true end end
    return false
end
local function waits(g, key)
    for _, k in ipairs(g.deps or {}) do if k == QID .. ":" .. key then return true end end
    return false
end
local GET = "item:" .. KEY

ns:Register("test", "needs first: the key, then what it opens, and never back for a key you have", function(t)
    local held = {}
    world(t, held, function()
        local data = db()
        local by = steps(data)
        t:eq(by[GET] and by[GET].text, "Get Brill's Key from Overseer Brill, then open Brill's Strongbox", "without it: whose it is, and what for")
        t:near(by[GET].points[1].x, 0.40, 1e-6, "the arrow: Overseer Brill")
        t:ok(waits(by["1"], GET), "the papers come after")
        t:near(by["1"].points[1].x, 0.42, 1e-6, "and stand at the strongbox")
        for _, at in ipairs({ "bags", "keyring" }) do
            held[KEY], held.keyring = at == "bags" and 1 or nil, at == "keyring" and KEY or nil
            by = steps(data)
            t:eq(by[GET], nil, at .. ": nothing to get")
            t:eq(by["1"].text, "Loot Valve Papers from Brill's Strongbox (you have the key)", at .. ": what to do now")
            t:near(by["1"].points[1].x, 0.42, 1e-6, at .. ": the arrow, the strongbox")
            t:eq(#by["1"].points, 1, at .. ": and nowhere else")
            t:ok(not waits(by["1"], GET), at .. ": it waits for nothing")
            t:ok(says(by["1"], "You have Brill's Key"), at .. ": said in the tooltip")
        end
        held.keyring = nil
        t:ok(steps(data)[GET] ~= nil, "deleted: to get again")
    end)
end)

ns:Register("test", "needs first: who has the item is no instruction, no mark on them and no eye", function(t)
    local QG, H = ns.questGivers, ns.howTo
    local use = { Type = "object", Id = PILE, Icon = 4, RealObjectiveIndex = 0, Description = "Use it at the Dirt Pile.",
        spawnList = { [PILE] = { Id = PILE, Name = "Dirt Pile", Spawns = OBJECTS[PILE].spawns } } }
    local quest = db({ special = { use } }).GetQuest(QID)
    t:eq(#H.Read(quest), 1, "one instruction")
    t:eq(H.Read(quest)[1].desc, use.Description, "the data's own")
    t:eq(#QG.Entries(quest), 1, "one mark")
    t:eq(#ns.quests.ExtraSpawns(quest), 1, "one set of places")
    t:eq(next(ns.quests.Marked(nil)), nil, "no quest: nothing")
    t:eq(next(ns.quests.Marked({ SpecialObjectives = { [KEY] = { Type = "item", Id = KEY } } })), KEY, "an item it doesn't need first stays")
    world(t, { [KEY] = 1 }, function()
        local spec = ns.lookEye.Spec(steps(db())["1"], { need = 1 })
        t:ok(not spec or table.concat(spec.names, ","):find("Brill", 1, true) == nil or spec.names[1] == "Brill's Strongbox", "with the key no eye looks for him")
    end)
end)

ns:Register("test", "needs first: in the bank or the mail, that's said", function(t)
    world(t, { bank = KEY }, function()
        local by = steps(db())
        t:eq(by[GET], nil, "in the bank: not to get again")
        t:ok(by.bank ~= nil and by.bank.text:find("take 1 Brill's Key out of your bank", 1, true) ~= nil, "but to take out")
        t:ok(waits(by["1"], "bank"), "before the papers")
        t:ok(says(by["1"], "You have Brill's Key, but it's in your bank: take it out first."), "said on their step")
    end)
    world(t, { mail = KEY }, function()
        local by = steps(db())
        t:eq(by[GET].text, "Valves for Marn: take Brill's Key out of your mail", "in the mail")
        t:eq(#by[GET].points, 0, "no arrow to the mob")
        t:eq(by[GET].blockedShort, "in your mail", "the reason on the row")
        t:ok(waits(by["1"], GET), "the papers wait for it")
    end)
end)

ns:Register("test", "needs first: how many, by the quest's own words", function(t)
    local NF = ns.needsFirst
    for _, c in ipairs({
        { "Collect 5 Grey Soils and mix them.", 5, "a number" }, { "Take two grey soil samples.", 2, "a word" },
        { "Bring the Grey Soil. You need 3 Grey Soil.", 3, "said later" }, { "Bring Grey Soil by level 30.", 1, "none said" },
        { "In 1998 Grey Soil was dear.", 1, "not a count" }, { nil, 1, "no words" },
    }) do t:eq(NF.Want(c[1], "Grey Soil"), c[2], c[3]) end
    local held = { [SOIL] = 1 }
    local data = db({ need = SOIL, from = "pile", papers = { name = "Clay Pot" }, more = { Description = { "Mix 3 Grey Soil into a Clay Pot." } } })
    local pot = { { text = "Clay Pot: 0/1", have = 0, need = 1, finished = false } }
    world(t, held, function()
        local by = steps(data, pot)
        t:eq(by["item:" .. SOIL].text, "Valves for Marn: Get Grey Soil 1/3 from Dirt Pile", "one of three: more to get")
        held[SOIL] = 3
        by = steps(data, pot)
        t:eq(by["item:" .. SOIL], nil, "all three")
        t:eq(#by["1"].points, 0, "the pot has no place, and you aren't sent back to the dirt")
        t:eq(by["1"].blockedShort, "you have what it needs", "the row says why")
        data.GetItem(PAPERS).itemDrops = { KEY }
        data.GetItem(PAPERS).name = "Clay Pot"
        held[KEY] = 1
        local open = steps(data, pot)["1"]
        t:eq(open.blockedShort, "in your bags", "in a thing you carry: open it")
        t:ok(open.useItem == PAPERS or open.useItem == KEY, "it says which thing in your bags: " .. tostring(open.useItem))
        t:eq(open.inBags, true, "done in your bags, though it has no place on the map")
    end)
end)

ns:Register("test", "needs first: used up into what it's for isn't lost", function(t)
    local NF, H = ns.needsFirst, ns.howTo
    local held = { [KEY] = 1 }
    world(t, held, function(stand)
        local data = db()
        steps(data)
        t:eq(NF.Look(), nil, "nothing changed")
        t:eq(stand.asked, nil, "nothing gathered")
        held[KEY] = 0
        t:ok(NF.Look() ~= nil and stand.asked ~= nil, "gone: the steps are gathered at once")
        t:ok(steps(data)[GET] ~= nil, "deleted: to get again")
        held[KEY] = 1
        steps(data)
        NF.OnCast((next(H.OPENING)))
        held[KEY] = 0
        NF.Look()
        t:eq(steps(data)[GET], nil, "gone as you opened something: used up on it")
        ns.db.quests.howDid[QID]["used" .. KEY] = time() - NF.USED_SECS - 1
        t:ok(steps(data)[GET] ~= nil, "five minutes on and still not done: another")
        NF.OnCast(4321)
        t:eq(steps(data)[GET], nil, "its own spell used it up")
        t:ok(steps(data, { { text = "Valve Papers: 0/3", have = 0, need = 3, finished = false } })[GET] ~= nil, "three to do with it: another")
    end)
end)

ns:Register("test", "needs first: the moment you get it, and the hold at the mob goes on to what it opens", function(t)
    local NF, RW, N = ns.needsFirst, ns.routeWatch, ns.nav
    local held = {}
    world(t, held, function(stand)
        steps(db())
        held[KEY] = 1
        NF.Look()
        t:ok(tostring(stand.asked):find("Brill's Key", 1, true) ~= nil, "looted: gathered at once")
        local key, obj = QID .. ":" .. GET, QID .. ":1"
        local _, goals = steps(db())
        local present = {}
        for _, g in ipairs(goals) do
            present[g.key] = true
            for _, pt in ipairs(g.points or {}) do pt.cont, pt.wx, pt.wy = ZONE, pt.x * 4000, pt.y * 4000 end
        end
        stand.goals = goals
        local you = { cont = ZONE, wx = 1600, wy = 1600 }
        local nxt = NF.After(key, present, you)
        t:eq(nxt and nxt.key, obj, "the papers are next")
        t:near(nxt and nxt.wx or 0, 1680, 0.5, "at the strongbox")
        local was = { N.current, RW.held, RW.heldText, ns.db.nav.arrivedHold }
        N.current = { goal = { key = key, text = "Get it" }, point = { cont = ZONE, wx = 1600, wy = 1600 } }
        RW.held, RW.heldText, ns.db.nav.arrivedHold = key, "Get it", nil
        local first = RW.Arrived(present, you)
        local on = RW.held
        N.current, RW.held, RW.heldText, ns.db.nav.arrivedHold = unpack(was, 1, 4)
        t:eq(first, obj, "so they go first, whatever else is near")
        t:eq(on, obj, "and are what's held")
        held[KEY] = 0
        t:eq(NF.After(key, present, you), nil, "without the key: no")
    end)
end)

ns:Register("test", "needs first: an instruction that gets the item, by the data's numbers", function(t)
    local H = ns.howTo
    local function part(desc) return { desc = desc, names = { "Overseer Brill" }, ids = { MOB } } end
    local data = db()
    local quest = data.GetQuest(QID)
    t:eq(H.Gets(part("Search Overseer Brill for Brill's Key."), quest, data.GetItem and function(_, id) return data.GetItem(id) end), KEY, "done at who has it, whatever the word")
    local function get(_, id) return data.GetItem(id) end
    t:eq(H.Gets(part("Obtain Brill's Key."), quest, get), KEY, "by the word")
    t:eq(H.Gets(part("Use Brill's Key on Overseer Brill."), quest, get), nil, "used on him: gets you nothing")
    t:eq(H.Gets(part("Defeat Overseer Brill."), quest, get), nil, "it doesn't name the item")
    local list = { [1] = { Type = "monster", Id = MOB, Icon = 4, RealObjectiveIndex = 0, Description = "Search Overseer Brill for Brill's Key",
        spawnList = { [MOB] = { Id = MOB, Name = "Overseer Brill", Spawns = NPCS[MOB].spawns } } } }
    world(t, {}, function()
        local by = steps(db({ special = list }))
        t:eq(by[GET] and by[GET].text, "Search Overseer Brill for Brill's Key", "without it: the data's words, on the step that gets it")
    end)
    world(t, { [KEY] = 1 }, function()
        local g = steps(db({ special = list }))["1"]
        t:near(g.points[1].x, 0.42, 1e-6, "with it: the strongbox")
        t:ok(g.how and g.how.done, "that part is done")
    end)
end)

ns:Register("test", "needs first: sold or handed over by someone, and which key opens what", function(t)
    local NF = ns.needsFirst
    world(t, {}, function()
        local g = steps(db({ from = "seller" }))[GET]
        t:eq(g.text, "Get Brill's Key from Tilda Moss, then open Brill's Strongbox", "at who has it")
        t:near(g.points[1].x, 0.20, 1e-6, "the arrow: her")
    end)
    local iron, gold = { id = 1, name = "Iron Key" }, { id = 2, name = "Marlow's Key" }
    t:eq(NF.KeyTo("Old Chest", { iron }, 1), iron, "one key, one thing")
    t:eq(NF.KeyTo("Old Chest", { iron }, 2), nil, "one key, two things: can't tell")
    t:eq(NF.KeyTo("Marlow's Chest", { iron, gold }, 2), gold, "by its name")
    t:eq(NF.KeyTo("Old Chest", { iron, gold }, 1), nil, "two keys, neither named")
    t:ok(NF.IsKey("Cell Key") and not NF.IsKey("Turkey Leg") and not NF.IsKey("Keystone"), "a key by its name")
    t:eq(NF.LootText("Valves", "the Box", "Iron Key", false, 1, 3), "Loot Valves 1/3 from the Box (you have Iron Key)", "several keys: which")
    t:eq(NF.LootText(string.rep("Valve ", 12), string.rep("Box ", 9), "Iron Key", true), nil, "too long for a row")
end)
