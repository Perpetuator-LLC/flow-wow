-- Self-tests for an objective whose creature isn't there to be killed (26.53.20, QG.Deed in Modules/Quests/QuestGivers.lua).
-- "Listen to Thrall" was a step to kill an elite, held back until a level or a group. The quest data is stood in for.

local _, ns = ...
local with = ns.tests.With
local ID, WHO, ENDER = 987654518, 987654101, 987654102
local TALK, WAIT, INTERACT, SLAY = 5, 3, 17, 1

-- This client's own words for a kill ("slain" on an English one).
local function slain(count) return string.format("Test Elder %s: %s", ns.questGivers.SlainWord(QUEST_MONSTERS_KILLED), count) end
-- A quest about one creature, with hard and elite quests held and the usual level limit, whatever you've set. o: { icon, rank, said, level, words (nil: not said), need, have, who, name }
local function step(o)
    local od = { Type = "monster", Id = WHO, Icon = o.icon }
    local db = {
        GetQuest = function() return { name = "Test Tale", level = o.level or 60, Description = { o.said or "" }, ObjectiveData = { od }, Finisher = { NPC = { ENDER } } } end,
        GetNPC = function(id)
            if id == WHO then return { name = o.name or "Test Elder", npcFlags = 3, friendlyToFaction = "AH", minLevel = 62, maxLevel = 62, rank = o.rank or 0, spawns = { [215] = { { 40, 50 }, { 45, 55 } } } } end
            if id == ENDER then return { name = "Test Ender", spawns = { [215] = { { 46, 62 } } } } end
        end,
        GetItem = function() end,
    }
    local goals, by = {}, {}
    with(ns.quests, "UiMapForArea", function() return 1412 end, function()
        with(ns.quests, "HoldHard", function() return true end, function()
            with(ns.quests, "Above", function() return 2 end, function()
                ns.quests.QuestGoals(db, { id = ID, title = "Test Tale", complete = false, objectives = { { text = o.words, type = "monster", finished = false, have = o.have, need = o.need } } },
                    goals, { level = 30, grouped = false, waypoint = function() end, who = o.who })
            end)
        end)
    end)
    for _, g in ipairs(goals) do by[g.key] = g end
    return by[ID .. ":1"], by[ID .. ":done"], db
end
local function says(g, what) return table.concat(g and g.details or {}, "\n"):find(what, 1, true) ~= nil end

ns:Register("test", "talk steps: someone to speak to isn't a mob to kill, nor an elite to wait for", function(t)
    local g, done = step({ icon = TALK, rank = 3, words = "Hear the tale" })
    t:eq(g and g.kind, "talk", "a step to talk")
    if not g then return end
    t:ok(g.blockedBy == nil and g.elite == nil and g.hard == nil and g.heldAt == nil, "a boss of level 62 at level 30: nothing to wait for (" .. tostring(g.blockedBy) .. ")")
    t:ok(not g.text:find("Elite", 1, true), "no [Elite] in its words: " .. g.text)
    t:ok(g.mobIds == nil and #g.droppers == 0 and g.area == nil, "no mobs and no area to search")
    t:eq(g.npcs and g.npcs[1], "Test Elder", "the arrow finds them by name")
    t:ok(says(g, "Talk to Test Elder."), "its words don't say who, so the step does")
    t:eq(done and done.deps[1], g.key, "the hand-in after it")
    t:eq(ns.nav:StopKind(g), "talk", "its icon and word")
    local spec = ns.lookEye.Spec(g, {})
    t:ok(spec and spec.friendly and spec.names[1] == "Test Elder", "Flow Look: a person, nothing cast at them")
    t:ok(not says((step({ icon = TALK, words = "Speak with Test Elder" })), "Talk to Test Elder."), "not said twice")
end)

ns:Register("test", "talk steps: several to speak to keep their area, and a friend's says who does the talking", function(t)
    local g = step({ icon = TALK, words = "Miners recruited: 1/5", have = 1, need = 5 })
    t:ok(g and g.kind == "talk" and g.area == true and g.left == 4, "five to find: an area, four to go")
    g = step({ icon = TALK, words = "Miners recruited: 1/5" })
    t:ok(g and g.area == true, "the count read from its words too")
    g = step({ icon = TALK, who = "Bob" })
    t:ok(g and g.text:find("Speak with Test Elder", 1, true) and says(g, "Bob's quest: they have to do the talking."), "a friend's, whose words Flow doesn't have: " .. tostring(g and g.text))
end)

ns:Register("test", "talk steps: a real kill stays one, whatever the data calls the mob", function(t)
    local g = step({ rank = 1, words = slain("0/1") })
    t:ok(g and g.kind == "kill" and g.elite and g.blockedBy ~= nil and g.area == true, "friendly in the data, no mark: a kill, held as an elite's is")
    t:eq(#(g and g.mobIds or {}), 1, "with its mob")
    t:eq((step({ icon = INTERACT, words = slain("0/8") }) or {}).kind, "kill", "marked wrong, but the log says slain")
    t:eq((step({ icon = INTERACT, said = "Slay 8 Test Elders." }) or {}).kind, "kill", "or the quest does")
end)

ns:Register("test", "talk steps: healed, tamed or waited for: something to do, not a fight", function(t)
    local g = step({ icon = INTERACT, rank = 1, level = 30, words = "Heal Test Elder" })
    t:ok(g and g.kind == "use" and not g.elite and g.blockedBy == nil and #(g.mobIds or {}) == 1, "healed: no elite to wait for, its creature kept")
    g = step({ icon = WAIT, rank = 1, level = 30, words = "Wait for the weapon" })
    t:ok(g and g.kind == "use" and not g.elite and g.mobIds == nil, "waited for: no mob")
    local _, _, db = step({ icon = TALK })
    local quest = db.GetQuest()
    local L, open = ns.look, { { text = "Test Elder", numFulfilled = 0, numRequired = 1, finished = false } }
    t:eq(L.SelectedSpec(ID, quest, open, db), nil, "Flow Look doesn't take them for the mob of a quest you picked")
    quest.ObjectiveData[1].Icon = SLAY
    t:ok(L.SelectedSpec(ID, quest, open, db) ~= nil, "one to kill, it does")
end)

ns:Register("test", "talk steps: how Flow tells a talk from a kill", function(t)
    local QG = ns.questGivers
    local names = { "Riaani Nightwind" }
    local function deed(icon, words, said, slain) return QG.Deed({ Icon = icon }, words, said, names, slain) end
    t:eq(deed(TALK), "talk", "the data's mark, with no words at all")
    t:eq(deed(TALK, "Riaani Nightwind slain: 0/1"), "talk", "which goes before the words")
    t:eq(deed(WAIT, nil, { "Speak with Riaani", "Nightwind and listen." }), "talk", "another mark: the quest's text, over a line break")
    t:eq(deed(nil, "Listen to what Riaani Nightwind has to say"), "talk", "no mark: the log's words")
    t:eq(deed(nil, nil, "Kill Ulag, then speak with Dillinger."), "kill", "someone else to speak to")
    t:eq(deed(nil, nil, "Speak with Ann to learn how to kill Riaani Nightwind."), "kill", "nor the mob you ask Ann about")
    t:eq(deed(nil, nil, "Speak with Ann. Riaani Nightwind must die."), "kill", "nor one of the next sentence")
    t:eq(deed(INTERACT, "Riaani Nightwind getötet: 0/1", nil, QG.SlainWord("%s getötet: %d/%d")), "kill", "another language's word for slain")
    t:eq(QG.SlainWord("%1$s slain: %2$d/%3$d"), "slain", "read from the game's line")
    t:eq(QG.SlainWord(nil), "slain", "and without one")
end)
