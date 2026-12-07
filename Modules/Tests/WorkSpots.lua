-- Self-tests for where an objective is done when it's counted somewhere else (0.35.830).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); nothing saved is touched.
--
-- "Kodo Roundup, Kodos tamed 0/5: Flow shows a small purple area around Smeed Scrabblescrew. There
-- are no kodos there. It'd be nice if it showed me where the actual Kodos were." The quest data
-- files it as a kill-credit objective: counted for one creature, done (with the Kodo Kombobulator)
-- to the Aged, Dying and Ancient Kodos it lists. Flow had no place for that kind, so the step went
-- to the quest's other spot, "Lure the Kodos to Smeed", at the camp.

local _, ns = ...

-- Made-up numbers in the shape of the quest data's Kodo Roundup (Desolace is area 405).
local QID, SMEED, AGED, DYING, ANCIENT, TOOL = 987654401, 987654402, 987654403, 987654404, 987654405, 987654406
local CAMP = { 60.58, 62 }

-- The quest data, its kodos placed or not (spawnsKnown), and the counting spot it marks.
local function kodoDb(spawnsKnown)
    local function kodo(name, spots) return { name = name, minLevel = 30, maxLevel = 34, spawns = spawnsKnown and { [405] = spots } or nil } end
    local npcs = {
        [SMEED] = { name = "Smeed Scrabblescrew", spawns = { [405] = { CAMP } } },
        [AGED] = kodo("Aged Kodo", { { 50, 58 }, { 51, 60 } }),
        [DYING] = kodo("Dying Kodo", { { 49, 61 } }),
        [ANCIENT] = kodo("Ancient Kodo", { { 52, 57 } }),
    }
    return {
        GetQuest = function(id)
            if id ~= QID then return nil end
            return { name = "Kodo Roundup", level = 34, sourceItemId = TOOL,
                Starts = { NPC = { SMEED } }, Finisher = { NPC = { SMEED } },
                ObjectiveData = { { Type = "killcredit", IdList = { AGED, DYING, ANCIENT }, RootId = AGED } },
                SpecialObjectives = { [1] = { Description = "Lure the Kodos to Smeed Scrabblescrew.",
                    spawnList = { { Name = "Lure the Kodos to Smeed Scrabblescrew.", Spawns = { [405] = { CAMP } } } } } } }
        end,
        GetNPC = function(id) return npcs[id] end,
        GetItem = function(id) if id == TOOL then return { name = "Kodo Kombobulator" } end end,
    }
end

local function kodoQuest()
    return { id = QID, title = "Kodo Roundup", complete = false,
        objectives = { { text = "Kodos tamed: 0/5", have = 0, need = 5, finished = false } } }
end

local function byKey(goals)
    local out = {}
    for _, g in ipairs(goals) do out[g.key] = g end
    return out
end

local none = function() return nil end

ns:Register("test", "work spots: the creatures an objective is done to", function(t)
    local Q = ns.quests
    t:eq(table.concat(Q.ActedOn({ Type = "killcredit", IdList = { 3, 4, 3 }, RootId = 9 }), ","), "3,4", "a kill-credit objective: the creatures it lists, each once")
    t:eq(table.concat(Q.ActedOn({ Type = "killcredit", IdList = {}, RootId = 9 }), ","), "9", "none listed: the one it's counted for")
    t:eq(table.concat(Q.ActedOn({ Type = "monster", Id = 7 }), ","), "7", "a kill objective: its creature")
    t:eq(#Q.ActedOn({ Type = "event", Coordinates = {} }), 0, "an event: no creature")
    t:eq(#Q.ActedOn(nil), 0, "nothing: none")
    t:eq(Q.OrList({ "Aged Kodo", "Dying Kodo", "Ancient Kodo", "Aged Kodo" }), "Aged Kodo, Dying Kodo or Ancient Kodo", "A, B or C")
    t:eq(Q.OrList({ "Wolf" }), "Wolf", "one name")
    t:eq(Q.ToolOf({ sourceItemId = 13892 }), 13892, "the thing the quest gives you")
    t:eq(Q.ToolOf({ sourceItemId = 0, requiredSourceItems = { 5 } }), 5, "else the thing it needs you to bring")
    t:eq(Q.ToolOf({}), nil, "else none")
    t:ok(Q.WorkLine("Kodo Kombobulator", "Aged Kodo"):find("Use the Kodo Kombobulator on Aged Kodo", 1, true) ~= nil, "the tooltip says what to use on whom")
end)

ns:Register("test", "work spots: a counted-at-the-giver objective is a step where its creatures are", function(t)
    local goals = {}
    ns.quests.QuestGoals(kodoDb(true), kodoQuest(), goals, { level = 34, grouped = false, waypoint = none })
    local by = byKey(goals)
    local g = by[QID .. ":1"]
    t:ok(by[QID .. ":wp"] == nil, "not the spot where it's counted (the camp)")
    if not (g and #g.points > 0) then
        t:ok(g ~= nil or ns.quests:UiMapForArea(405) == nil, "(no map for Desolace here: not placed)")
        return
    end
    local atCamp = false
    for _, p in ipairs(g.points) do
        if math.abs(p.x - CAMP[1] / 100) < 0.01 and math.abs(p.y - CAMP[2] / 100) < 0.01 then atCamp = true end
    end
    t:ok(not atCamp, "none of its spots is the camp")
    t:ok(#g.points >= 3, "spots at the kodos: " .. #g.points)
    t:ok(g.area == true, "an area to work in")
    t:eq(g.npcs and table.concat(g.npcs, ","), "Aged Kodo,Dying Kodo,Ancient Kodo", "the arrow looks for each kodo")
    t:eq(g.kind, "use", "used on them (the Kombobulator), not killed")
    t:eq(g.mobIds and #g.mobIds, 3, "their NPC numbers")
    t:ok(g.text:find("Kodos tamed", 1, true) ~= nil, "the objective's own words: " .. tostring(g.text))
    local said = false
    for _, l in ipairs(g.details or {}) do
        if l:find("Use the Kodo Kombobulator on Aged Kodo, Dying Kodo or Ancient Kodo", 1, true) then said = true end
    end
    t:ok(said, "the tooltip says what to use on whom")
    local turn = by[QID .. ":done"]
    t:ok(turn and turn.deps[1] == QID .. ":1", "the hand-in at Smeed waits for it")
end)

ns:Register("test", "work spots: with its creatures nowhere known, the counting spot as before", function(t)
    local goals = {}
    ns.quests.QuestGoals(kodoDb(false), kodoQuest(), goals, { level = 34, grouped = false, waypoint = none })
    local by = byKey(goals)
    t:ok(by[QID .. ":1"] == nil, "no step at kodos nobody placed")
    local g = by[QID .. ":wp"]
    t:ok(g ~= nil, "a step for it all the same")
    if g and #g.points > 0 then
        t:near(g.points[1].x, CAMP[1] / 100, 0.01, "at the spot the quest data marks (the camp)")
        t:near(g.points[1].y, CAMP[2] / 100, 0.01, "at the spot the quest data marks (the camp): y")
    end
end)

ns:Register("test", "work spots: a plain kill objective is unchanged", function(t)
    local db = {
        GetQuest = function(id)
            if id == QID then return { name = "Wolves", level = 5, ObjectiveData = { { Type = "monster", Id = AGED } }, Finisher = { NPC = { SMEED } } } end
        end,
        GetNPC = function(id)
            if id == AGED then return { name = "Wolf", minLevel = 4, maxLevel = 5, spawns = { [405] = { { 40, 50 } } } } end
            if id == SMEED then return { name = "Farmer", spawns = { [405] = { { 42, 60 } } } } end
        end,
    }
    local goals = {}
    ns.quests.QuestGoals(db, { id = QID, title = "Wolves", complete = false, objectives = { { text = "Wolf slain: 3/10", have = 3, need = 10, finished = false } } },
        goals, { level = 5, grouped = false, waypoint = none })
    local g = byKey(goals)[QID .. ":1"]
    if not (g and #g.points > 0) then
        t:ok(g ~= nil or ns.quests:UiMapForArea(405) == nil, "(no map for Desolace here: not placed)")
        return
    end
    t:eq(g.kind, "kill", "a kill step")
    t:eq(g.npcs and table.concat(g.npcs, ","), "Wolf", "at the wolf")
    t:near(g.points[1].x, 0.40, 0.001, "where the wolf is")
    for _, l in ipairs(g.details or {}) do
        t:ok(not l:find("not where it's counted", 1, true), "no counted-elsewhere line: " .. l)
    end
end)

-- The zones a quest leads to (breadcrumbs, Nav.lua) count a kill-credit objective's creatures.
ns:Register("test", "work spots: a kill-credit objective's creatures count for the zones a quest leads to", function(t)
    -- (Only the objective: no giver or other spot in the quest, so the zone comes from the kodos alone.)
    local db = kodoDb(true)
    local quest = { ObjectiveData = { { Type = "killcredit", IdList = { AGED }, RootId = AGED } } }
    local zones = ns.nav.QuestLeadsTo(quest, function(kind, id) return db[kind] and db[kind](id) end,
        function(area) return area == 405 and "Desolace" or nil end)
    t:ok(zones.Desolace == true, "Desolace, where the kodos are")
end)
