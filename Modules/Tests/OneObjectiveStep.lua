-- Self-tests for "one quest objective is one step" (0.35.835).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); nothing saved is touched.
--
-- "Steps 1 to 10 are all Gelkis Alliance: Slay Magram centaur... There's tons of them. We should just
-- show you one objective, an area. You come in, kill them, all of them are marked above their heads."
-- Gelkis Alliance's one objective is a reputation ("Neutral / Friendly Gelkis Clan Centaur"); the quest
-- data marks it with the eleven kinds of Magram centaur that count (one mark, icon "slay"), and
-- QuestGivers.lua (0.35.389) made each kind a "talk to them" step, plus one more for the objective.

local _, ns = ...

-- Made-up numbers in the shape of the quest data's Gelkis Alliance (Desolace is area 405).
local QID, UTHEK = 987654501, 987654502
local KINDS = { { 987654510, "Magram Scout", 31, 32 }, { 987654511, "Magram Outrunner", 32, 33 },
    { 987654512, "Magram Wrangler", 33, 34 }, { 987654513, "Magram Windchaser", 33, 34 },
    { 987654514, "Magram Stormer", 34, 35 }, { 987654515, "Magram Marauder", 35, 36 },
    { 987654516, "Magram Mauler", 36, 37 }, { 987654517, "Khan Jehn", 38, 38 } }

local function gelkisDb(icon)
    local npcs = { [UTHEK] = { name = "Uthek the Wise", friendlyToFaction = "AH", spawns = { [405] = { { 36, 79 } } } } }
    local spawnList = {}
    for i, k in ipairs(KINDS) do
        local spots = { { 70 + i * 0.5, 70 + i * 0.5 }, { 72 + i * 0.5, 73 } }
        npcs[k[1]] = { name = k[2], minLevel = k[3], maxLevel = k[4], spawns = { [405] = spots } }
        spawnList[k[1]] = { Id = k[1], Name = k[2], Spawns = { [405] = spots } }
    end
    return {
        GetQuest = function(id)
            if id ~= QID then return nil end
            return { name = "Gelkis Alliance", level = 33, Finisher = { NPC = { UTHEK } },
                objectivesText = { "Gain a Friendly reputation with the Gelkis, then speak with Uthek the Wise." },
                ObjectiveData = { { Type = "reputation", Id = 92 } },
                SpecialObjectives = { [1] = { Type = "monster", Id = KINDS[1][1], Icon = icon, RealObjectiveIndex = 0,
                    Description = "Slay Magram centaur to increase your reputation with the Gelkis Clan", spawnList = spawnList } } }
        end,
        GetNPC = function(id) return npcs[id] end,
        GetItem = function() return nil end,
    }
end

local function gelkisQuest()
    return { id = QID, title = "Gelkis Alliance", complete = false,
        objectives = { { text = "Neutral / Friendly Gelkis Clan Centaur", finished = false } } }
end

local function stepsOf(goals)
    local out, mine = {}, QID .. ":"
    for _, g in ipairs(goals) do
        if type(g.key) == "string" and g.key:sub(1, #mine) == mine and not g.key:find(":done$") then out[#out + 1] = g end
    end
    return out
end

local none = function() return nil end

ns:Register("test", "one objective one step: a reputation done on many kinds of creature is one step, no talk line", function(t)
    local db = gelkisDb(ns.questGivers.ICON.slay)
    local goals = {}
    ns.quests.QuestGoals(db, gelkisQuest(), goals, { level = 33, grouped = false, waypoint = none })
    local steps = stepsOf(goals)
    t:eq(#steps, 1, "one step for the objective, not one a kind (was 9)")
    local g = steps[1]
    if not g then return end
    t:eq(g.key, QID .. ":wp", "the objective's own step")
    for _, l in ipairs(g.details or {}) do
        t:ok(not l:find("talk to them", 1, true), "no \"talk to them\" line: " .. l)
    end
    t:ok(g.text:find("Slay Magram centaur", 1, true) ~= nil, "it says what to do: " .. tostring(g.text))
    t:eq(g.kind, "kill", "a kill step")
    t:eq(g.npcs and #g.npcs, #KINDS, "every kind that counts, for the arrow and the marks")
    t:eq(g.mobIds and #g.mobIds, #KINDS, "their NPC numbers")
    t:ok(g.area == true, "an area to work in")
    if ns.quests:UiMapForArea(405) then
        t:ok(#g.points >= #KINDS, "at the spots of every kind: " .. #g.points)
    end
    local turn
    for _, x in ipairs(goals) do if x.key == QID .. ":done" then turn = x end end
    local deps = turn and table.concat(turn.deps, ",") or ""
    t:ok(not deps:find(":giver:", 1, true), "the hand-in waits for no per-kind step: " .. deps)
    t:ok(deps:find(QID .. ":wp", 1, true) ~= nil, "it waits for the objective's step")
end)

ns:Register("test", "one objective one step: the tooltip lists the kinds, the rest with Ctrl", function(t)
    local db = gelkisDb(ns.questGivers.ICON.slay)
    local goals = {}
    ns.quests.QuestGoals(db, gelkisQuest(), goals, { level = 33, grouped = false, waypoint = none })
    local g = stepsOf(goals)[1]
    if not g then t:ok(false, "no step"); return end
    local d = table.concat(g.details or {}, "\n")
    t:ok(d:find("Any of these count", 1, true) ~= nil, "a heading for the kinds")
    t:ok(d:find("- Magram Scout (31-32)", 1, true) ~= nil, "each kind with its levels, lowest first")
    t:ok(d:find("- and 2 more", 1, true) ~= nil, "the first six, then how many more")
    t:ok(not d:find("Khan Jehn", 1, true), "the highest-level kind waits for Ctrl")
    local more = table.concat(g.moreMobs or {}, "\n")
    t:ok(more:find("- Khan Jehn (38)", 1, true) ~= nil, "Ctrl shows the rest: " .. more)
    t:eq(g.moreMobs and #g.moreMobs, 2, "the two past the first six")
    t:eq(ns.quests.CrowdMore({ mobs = { { name = "A" } } }), nil, "all fit: nothing more for Ctrl")
end)

ns:Register("test", "one objective one step: a talk mark's people are still each a step", function(t)
    local QG = ns.questGivers
    local function e(id, name, icon, kind) return { id = id, ref = id, name = name, kind = kind or "monster", icon = icon, desc = "x" } end
    t:eq(QG.IsPerson(e(1, "Nida", QG.ICON.talk)), true, "a talk mark: a person")
    t:eq(QG.IsPerson(e(1, "Magram Scout", QG.ICON.slay)), false, "a slay mark: a creature")
    t:eq(QG.IsPerson(e(1, "Crate", QG.ICON.object, "object")), false, "an object mark: a thing")
    t:eq(QG.IsPerson(e(1, "Nal", nil), nil, true), true, "no icon, friendly: a person")
    t:eq(QG.IsPerson(e(1, "Magram Scout", nil), nil, false), false, "no icon, hostile: a creature")
    t:eq(QG.IsPerson(e(1, "Nal", nil), nil, nil), true, "no icon, not known: a person, as before")
    t:eq(QG.IsPerson(e(1, "Mahu", nil), { id = 3 }, false), true, "no icon, hands over a needed thing: a person")
    t:eq(QG.IsPerson({ id = 1, name = "Lure the Kodos", desc = "Lure the Kodos" }), true, "a spot with no creature behind it: as before")
    -- Four elders on a talk mark, and a slay mark's two kinds: four people steps, one group.
    local entries = { e(1, "Nida", QG.ICON.talk), e(2, "Nata", QG.ICON.talk), e(3, "Mahu", QG.ICON.talk), e(4, "Nal", QG.ICON.talk),
        e(5, "Wolf", QG.ICON.slay), e(6, "Big Wolf", QG.ICON.slay) }
    local person = function(x, item) return QG.IsPerson(x, item, nil) end
    local steps = QG.Steps(entries, {}, "", function() return false end, function() return false end, person)
    t:eq(#steps, 4, "the four people are steps, not the wolves")
    local groups = QG.Groups(entries, function(x) return person(x) end)
    t:eq(#groups, 1, "the wolves are one group")
    t:eq(groups[1] and #groups[1].entries, 2, "both kinds in it")
    t:eq(QG.GroupKind(groups[1]), "kill", "to kill")
    t:eq(QG.GroupKind({ icon = QG.ICON.loot }), "collect", "a loot mark: to collect")
    t:eq(QG.GroupKind({ icon = QG.ICON.object, kind = "object" }), "use", "an object mark: to use")
    t:eq(#QG.Steps({ e(5, "Wolf", QG.ICON.slay), e(6, "Big Wolf", QG.ICON.slay) }, {}, "", function() return false end, function() return false end, person), 0,
        "only creatures marked: no people steps")
end)

ns:Register("test", "one objective one step: the marked creatures get a skull while the objective is open", function(t)
    local QG, QM = ns.questGivers, ns.questMarks
    local groups = { { icon = QG.ICON.slay, index = 0, entries = { { name = "Magram Scout" }, { name = "Magram Mauler" }, { name = "Magram Scout" } } },
        { icon = QG.ICON.object, kind = "object", index = 0, entries = { { name = "Supply Crate" } } } }
    local open = function() return true end
    t:eq(table.concat(QM.MarkedKills(groups, open, {}), ","), "magram scout,magram mauler", "each kind once, lower case; not the crate")
    t:eq(#QM.MarkedKills(groups, function() return false end, {}), 0, "the objective done: no skulls")
    t:eq(table.concat(QM.MarkedKills(groups, open, { ["magram scout"] = { "3/10" } }), ","), "magram mauler", "a creature already counted keeps its own mark")
end)

ns:Register("test", "one objective one step: the route and Flow Tracker count one step for the quest", function(t)
    local db = gelkisDb(ns.questGivers.ICON.slay)
    local goals = {}
    ns.quests.QuestGoals(db, gelkisQuest(), goals, { level = 33, grouped = false, waypoint = none })
    local n = 0
    for _, g in ipairs(goals) do if type(g.key) == "string" and g.key:find("^" .. QID .. ":") then n = n + 1 end end
    t:eq(n, 2, "the objective and the hand-in (was 11 kinds + 1 + the hand-in in the report)")
    -- And with no icon in the data: the creatures' own data says they're hostile, so the same.
    local plain = gelkisDb(nil)
    local goals2 = {}
    ns.quests.QuestGoals(plain, gelkisQuest(), goals2, { level = 33, grouped = false, waypoint = none })
    t:eq(#stepsOf(goals2), 1, "no icon, hostile creatures: still one step")
end)

ns:Register("test", "one objective one step: kills and drops from several mobs stay one step each", function(t)
    local A, B, C, ITEM, GIVER = 987654520, 987654521, 987654522, 987654523, 987654524
    local npcs = {
        [A] = { name = "Gnoll", minLevel = 10, maxLevel = 11, spawns = { [405] = { { 40, 40 } } } },
        [B] = { name = "Gnoll Brute", minLevel = 11, maxLevel = 12, spawns = { [405] = { { 45, 45 } } } },
        [C] = { name = "Gnoll Mystic", minLevel = 12, maxLevel = 13, spawns = { [405] = { { 60, 60 } } } },
        [GIVER] = { name = "Farmer", spawns = { [405] = { { 30, 30 } } } },
    }
    local db = {
        GetQuest = function(id)
            if id ~= QID then return nil end
            return { name = "Gnoll Trouble", level = 12, Finisher = { NPC = { GIVER } },
                ObjectiveData = { { Type = "monster", Id = A }, { Type = "item", Id = ITEM } } }
        end,
        GetNPC = function(id) return npcs[id] end,
        GetItem = function(id) if id == ITEM then return { name = "Gnoll Paw", npcDrops = { A, B, C } } end end,
    }
    local goals = {}
    ns.quests.QuestGoals(db, { id = QID, title = "Gnoll Trouble", complete = false, objectives = {
        { text = "Gnoll slain: 0/10", have = 0, need = 10, finished = false },
        { text = "Gnoll Paw: 0/8", have = 0, need = 8, finished = false } } }, goals, { level = 12, grouped = false, waypoint = none })
    if not ns.quests:UiMapForArea(405) then t:ok(true, "(no map for Desolace here: not placed)"); return end
    local steps = stepsOf(goals)
    t:eq(#steps, 2, "two objectives, two steps")
    local paw
    for _, g in ipairs(steps) do if g.key == QID .. ":2" then paw = g end end
    t:eq(paw and paw.npcs and #paw.npcs, 3, "the paw's step lists the three gnolls that drop it")
    t:eq(paw and #paw.points, 3, "at all their spots")
end)
