-------------------------------------------------------------------------------
-- Flow - Quests/QuestGivers.lua
-- The people a quest sends you round to, each as a step (0.35.389).
--
-- "There's a bunch of little sub-quests when I'm doing Traditions of the
-- Bluff: a bundle of herbs from Nida, cedar twigs from Nada, sinew thread
-- from Mahu, flint and tinder from Nal. It would have been really nice if
-- those were all objectives instead of just 'go to this area' ... figure out
-- an algorithm to do it in a general way."
--
-- What the quest data has for such a quest: no place for the objective
-- itself ("Incense created"), a list of things it needs first (its source
-- items) that nothing drops, and, apart from the objectives, several spots
-- marked for the quest as a whole, each a person with a name. Flow used to
-- fold those spots into one step that pointed at the nearest. Now:
--   1. each marked person is a step of its own, at that person;
--   2. a person is matched with the thing they hand over where the data
--      allows: their mark's own words name the item, or the quest's text
--      says "<item> from <their name>". Then the step reads "Get Bundle of
--      Herbs from Nida" and is done once you carry it;
--   3. a person no item can be matched to is "Talk to <name>", done once
--      you've talked to them (the game says who you're talking to);
--   4. the objective itself comes after them.
-- It applies to any quest with two or more marked people and an objective
-- the data can't place. /flow questdata <number> shows what the data has.
--
-- (0.35.835) Only people. "Steps 1 to 10 are all Gelkis Alliance: Slay Magram
-- centaur": the quest data marks Gelkis Alliance's one objective (a reputation)
-- with the eleven kinds of Magram centaur that count, and this file made each
-- kind a "talk to them" step. The quest data says what each mark is for (its
-- icon: slay, loot, object, talk...): only a talk mark is a person to see. The
-- creatures and things of one mark are one objective, so one step: the step at
-- its spots (Goals.lua) lists them, and they get Flow's skull (QuestMarks.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local QG = {}
ns.questGivers = QG

-- Pure: the people marked for a quest as a whole: { { id, name, spawns, desc } },
-- in a steady order. quest: as the quest data gives it.
function QG.Entries(quest)
    local out = {}
    local special = type(quest) == "table" and quest.SpecialObjectives or nil
    for _, so in pairs(type(special) == "table" and special or {}) do
        for id, entry in pairs(type(so) == "table" and type(so.spawnList) == "table" and so.spawnList or {}) do
            if type(entry) == "table" and type(entry.Spawns) == "table" and next(entry.Spawns) then
                -- (0.35.835: what the mark is for, the creature or thing it names, and its objective.)
                out[#out + 1] = { id = entry.Id or id, name = entry.Name, spawns = entry.Spawns, desc = so.Description or so.Text,
                    icon = tonumber(so.Icon), kind = so.Type, ref = so.Type and tonumber(entry.Id) or nil,
                    index = tonumber(so.RealObjectiveIndex) }
            end
        end
    end
    table.sort(out, function(a, b) return tostring(a.name or a.id) < tostring(b.name or b.id) end)
    return out
end

-- Pure: the quest's own words, as one lower-case string.
function QG.Text(quest)
    local parts = {}
    for _, field in ipairs({ "objectivesText", "Description" }) do
        local v = type(quest) == "table" and quest[field] or nil
        if type(v) == "string" then parts[#parts + 1] = v
        elseif type(v) == "table" then
            for _, line in ipairs(v) do if type(line) == "string" then parts[#parts + 1] = line end end
        end
    end
    return table.concat(parts, " "):lower()
end

-- Pure: the needed item this person hands over, or nil.
--   items: { { id, name } }; text: QG.Text(quest)
function QG.ItemOf(entry, items, text)
    local desc = type(entry.desc) == "string" and entry.desc:lower() or nil
    local first = type(entry.name) == "string" and entry.name:lower():match("^(%S+)") or nil
    for _, it in ipairs(items or {}) do
        local name = type(it.name) == "string" and it.name:lower() or nil
        if name then
            if desc and desc:find(name, 1, true) then return it end
            if text and first and text:find(name .. " from " .. first, 1, true) then return it end
        end
    end
    return nil
end

-- (0.35.835) The quest data's icons for its marks (Questie.ICON_TYPE_*).
QG.ICON = { slay = 1, loot = 2, event = 3, object = 4, talk = 5, interact = 17, chest = 23 }

-- Pure (0.35.835): is this mark a person to go and see, rather than a creature to kill or a
-- thing to use? The quest data's icon says so: talk is a person; slay, loot, object... are not.
-- With no icon: a person when they hand over something the quest needs, or the creature's data
-- says it's friendly to a side; a creature it calls hostile is not. Spots the data marks without
-- a creature or thing behind them stay as they were (a person or place to go to).
--   item: QG.ItemOf's answer for it; friendly: true / false / nil (not known)
function QG.IsPerson(entry, item, friendly)
    if type(entry) ~= "table" then return false end
    if not entry.ref or (entry.kind ~= "monster" and entry.kind ~= "object") then return true end
    if entry.icon == QG.ICON.talk then return true end
    if entry.icon then return false end
    if item then return true end
    if entry.kind == "object" then return false end
    return friendly ~= false
end

-- Pure (0.35.835): the marks that aren't people, one group a mark of the quest data: each group is
-- one objective done on any of its creatures or things (Gelkis Alliance: eleven kinds of Magram
-- centaur). -> { { desc, icon, kind, index, entries = { entry, ... } } }, in the entries' order.
--   person(entry) -> QG.IsPerson's answer
function QG.Groups(entries, person)
    local out, byKey = {}, {}
    for _, e in ipairs(entries or {}) do
        if not person(e) then
            local key = tostring(e.desc) .. "|" .. tostring(e.icon) .. "|" .. tostring(e.index)
            local g = byKey[key]
            if not g then
                g = { desc = e.desc, icon = e.icon, kind = e.kind, index = e.index, entries = {} }
                byKey[key] = g
                out[#out + 1] = g
            end
            g.entries[#g.entries + 1] = e
        end
    end
    return out
end

-- Pure (0.35.835): the route's kind of step for a group: kill, collect or use.
function QG.GroupKind(group)
    local icon = group and group.icon
    if icon == QG.ICON.slay or (not icon and group and group.kind == "monster") then return "kill" end
    if icon == QG.ICON.loot or icon == QG.ICON.chest then return "collect" end
    return "use"
end

-- (26.53.20) What you do to an objective's creature. The quest data files everyone an objective is about as a creature,
-- whether you kill it, speak to it or heal it, so "Listen to Thrall" was a mob to kill, an elite at that, and waited for
-- a level or a group. The mark the data gives the objective tells them apart; that a creature is friendly doesn't
-- (half the mobs of the other side are filed so).
local SPEAK = { "speak with ", "speak to ", "talk to ", "talk with ", "listen to " }
local SLAY = { "kill ", "slay ", "defeat ", "hunt down and destroy " }
QG.VERB_GAP = 30   -- letters between the verb and the name: "Listen to what <name>", "Kill 6 <one> and 6 <other>"
-- Pure: do these words say to do one of `verbs` to one of `names`? "Speak with Ann to learn how to kill Bob" says it of Ann.
local function says(words, verbs, names)
    if type(words) == "table" then words = table.concat(words, " ") end
    if type(words) ~= "string" then return false end
    local l = words:lower():gsub("%s+", " ")
    for _, verb in ipairs(verbs) do
        local from = 1
        while true do
            local _, e = l:find(verb, from, true)
            if not e then break end
            for _, name in ipairs(names or {}) do
                local a = l:find(name:lower(), e + 1, true)
                if a and a - e - 1 <= QG.VERB_GAP and not (" " .. l:sub(e + 1, a - 1)):find("[%.;!%?]") and not (" " .. l:sub(e + 1, a - 1)):find(" to ", 1, true) then return true end
            end
            from = e + 1
        end
    end
    return false
end
-- Pure: the word a client ends a kill's count with ("slain"), from its own line for one ("%s slain: %d/%d").
function QG.SlainWord(line)
    local w = tostring(line or ""):gsub("%%%d*%$?[sd]", " "):gsub("[%d%p%s]+", " "):gsub("^ ", ""):gsub(" $", ""):lower()
    return w ~= "" and w or "slain"
end
-- Pure: "kill", "talk" or "use" (healed, tamed, looked at, waited for).
--   od: the quest data's objective ({ Icon, ... }); words: the quest log's words for it (nil: not in your log);
--   said: the quest's own text; names: its creatures; slain: the client's word for a kill (QG.SlainWord)
function QG.Deed(od, words, said, names, slain)
    local icon = type(od) == "table" and tonumber(od.Icon) or 0
    if icon == QG.ICON.talk or says(words, SPEAK, names) then return "talk" end
    if type(words) == "string" and words:lower():find(slain or "slain", 1, true) then return "kill" end
    if says(said, SPEAK, names) then return "talk" end
    if icon == 0 or icon == QG.ICON.slay or says(said, SLAY, names) then return "kill" end   -- (some kills are marked "interact")
    return "use"
end
-- The same for an objective as the quest data has it, with this client's word. quest: the data's; names: its creatures'
function QG.DeedOf(od, words, quest, names)
    return QG.Deed(od, words, type(quest) == "table" and quest.Description or nil, names, QG.SlainWord(QUEST_MONSTERS_KILLED))
end

-- Pure: the steps still to do: { { entry, item, text, why } }.
--   carried(id) -> you have that item; talked(name) -> you've talked to them
--   person(entry, item) -> a person to see (0.35.835; nil: everyone marked is, as before)
function QG.Steps(entries, items, text, carried, talked, person)
    local out = {}
    if person then
        local people = {}
        for _, e in ipairs(entries or {}) do
            if person(e, QG.ItemOf(e, items, text)) then people[#people + 1] = e end
        end
        entries = people
    end
    if #(entries or {}) < 2 then return out end      -- (one spot: the single step there already says it)
    for _, e in ipairs(entries) do
        local item = QG.ItemOf(e, items, text)
        local who = tostring(e.name or "them")
        if item then
            if not carried(item.id) then
                out[#out + 1] = { entry = e, item = item, text = string.format("Get %s from %s", tostring(item.name), who),
                    why = string.format("%s hands over %s, which this quest needs: talk to them. Done once it's in your bags.", who, tostring(item.name)) }
            end
        elseif not (e.name and talked(e.name)) then
            out[#out + 1] = { entry = e, text = (type(e.desc) == "string" and e.desc ~= "" and e.desc) or ("Talk to " .. who),
                why = string.format("The quest data marks %s for this quest: talk to them. Done once you have.", who) }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
QG.names = {}   -- [npc name] = { [quest] = true }: who Flow is waiting for you to talk to

local function talkedTo(questID, name)
    local t = ns.db and ns.db.quests and ns.db.quests.giverTalked
    return t ~= nil and t[questID] ~= nil and t[questID][name] == true
end

-- (0.35.835) Is the creature friendly to a side, by the quest data? true / false / nil (not known).
--   get(kind, id) -> the quest data's record (nil: ns.quests:QuestieGet)
function QG.Friendly(entry, get)
    if not (entry and entry.ref and entry.kind == "monster") then return nil end
    local Q = ns.quests
    local npc
    if get then npc = get("GetNPC", entry.ref) else npc = Q.QuestieGet and Q:QuestieGet("GetNPC", entry.ref) end
    if type(npc) ~= "table" then return nil end
    local f = npc.friendlyToFaction
    return type(f) == "string" and f ~= ""
end

-- The things a quest needs first, with their names: { { id, name } }.
function QG.ItemsFor(quest)
    local Q = ns.quests
    local db = Q.QuestieDB and Q.QuestieDB()
    local items = {}
    for _, id in ipairs(Q.SourceItems and Q.SourceItems(quest) or {}) do
        local it = db and Q.QuestieGet and Q:QuestieGet("GetItem", id)
        items[#items + 1] = { id = id, name = it and it.name }
    end
    return items
end

-- (0.35.835) The groups of creatures and things a quest's marks name (QG.Groups), for Goals.lua
-- and the quest marks. get(kind, id): the quest data (nil: ns.quests:QuestieGet).
function QG.GroupsFor(quest, get)
    local entries = QG.Entries(quest)
    if #entries == 0 then return {} end
    local items = QG.ItemsFor(quest)
    local text = QG.Text(quest)
    return QG.Groups(entries, function(e) return QG.IsPerson(e, QG.ItemOf(e, items, text), QG.Friendly(e, get)) end)
end

-- The steps for a quest in your log (Goals.lua asks as it builds the route).
function QG.StepsFor(quest, questID, get)
    local entries = QG.Entries(quest)
    if #entries < 2 then return {} end
    local items = QG.ItemsFor(quest)
    for _, e in ipairs(entries) do
        if e.name then
            QG.names[e.name] = QG.names[e.name] or {}
            QG.names[e.name][questID] = true
        end
    end
    return QG.Steps(entries, items, QG.Text(quest),
        function(id) return (ns.api.Count and ns.api.Count(id) or 0) > 0 end,
        function(name) return talkedTo(questID, name) end,
        function(e, item) return QG.IsPerson(e, item, QG.Friendly(e, get)) end)
end

-- You're talking to someone: if a quest was waiting on that, it's noted.
function QG.Talked(name)
    local quests = name and QG.names[name]
    if not (quests and ns.db and ns.db.quests) then return false end
    ns.db.quests.giverTalked = ns.db.quests.giverTalked or {}
    local new = false
    for questID in pairs(quests) do
        local t = ns.db.quests.giverTalked[questID] or {}
        ns.db.quests.giverTalked[questID] = t
        if not t[name] then t[name] = true; new = true end
    end
    if new and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("talked to " .. tostring(name)) end
    return new
end
local function onTalk()
    local name = UnitName and UnitName("npc")
    name = ns.api.Safe(name)
    if type(name) == "string" then pcall(QG.Talked, name) end
end
for _, event in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW" }) do
    ns:On(event, onTalk)
end
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.giverTalked = saved.quests.giverTalked or {}
end)
ns:PerCharacter("quests.giverTalked")
