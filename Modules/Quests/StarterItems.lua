-------------------------------------------------------------------------------
-- Flow - Quests/StarterItems.lua
-- An item that starts a quest is offered only while its quest can be taken (0.35.863).
--
-- "A Shipping Label showed on the Flow buttons, to click and accept its quest.
-- I clicked it and accepted the quest, but the item keeps showing." The label
-- (Desolace, a Waylaid Crate's) starts its quest and is also what that quest
-- asks you to carry, so it stays in your bags, and Crates.lua kept offering
-- "Read the Shipping Label" for as long as it was there.
--
-- So, for every item Flow's key or buttons offer (Actions.lua X:Current asks
-- SI.Gone): an item that starts a quest stops being offered as soon as that
-- quest is in your log or done. Which quest an item starts comes from:
--   * the game, for the bag slot it's in (C_Container.GetContainerItemQuestInfo:
--     its quest, and whether that quest is in your log already);
--   * what Flow learned when you read one (QUEST_DETAIL names the item that
--     opened it; the quest then on offer is the one it starts), kept for every
--     character: ns.db.quests.itemStarts;
--   * the quest data (Questie's item startQuest), when it's installed.
-- A step that uses the item for a quest of your log (quest:item) says so
-- (step.questUse) and is left alone. Nothing here names an item or a quest.
-------------------------------------------------------------------------------

local _, ns = ...
local SI = {}
ns.starterItems = SI

local Safe = function(x) return ns.api and ns.api.Safe and ns.api.Safe(x) or x end

-- Pure: is the quest an item starts already taken (in your log) or done?
--   quests: the quest IDs it starts (any source); active: the game said its quest is in your log;
--   inLog(id), done(id): your quest log and the quests you've done.
-- -> true, the quest (nil when only the game's flag said) / false
function SI.Taken(quests, active, inLog, done)
    if active == true then return true, nil end
    for _, q in ipairs(quests or {}) do
        if type(q) == "number" and q > 0 and ((inLog and inLog(q)) or (done and done(q))) then return true, q end
    end
    return false
end

-- Pure: the item's number from a step's item ("item:280180", 280180).
function SI.IdOf(item)
    if type(item) == "number" then return item end
    if type(item) == "string" then return tonumber(item:match("^item:(%d+)") or item:match("^(%d+)$")) end
    return nil
end

-- Pure: the game's answer for a bag slot, from either shape (a table on newer clients, three values on
-- older): -> questID or nil, isActive.
function SI.SlotInfo(a, b, c)
    if type(a) == "table" then return Safe(a.questID or a.questId), Safe(a.isActive) == true end
    return Safe(b), Safe(c) == true
end

-------------------------------------------------------------------------------
-- What the game, Flow and the quest data say
-------------------------------------------------------------------------------

local function learned()
    local q = ns.db and ns.db.quests
    return q and q.itemStarts or nil
end

-- The quests an item starts and whether the game says its quest is in your log: from your bags (the
-- first slot holding it), what Flow learned, and the quest data.
function SI.QuestsOf(id)
    local out, seen, active = {}, {}, false
    local function add(q)
        q = tonumber(q)
        if q and q > 0 and not seen[q] then seen[q] = true; out[#out + 1] = q end
    end
    local C = C_Container
    if C and C.GetContainerItemQuestInfo and C.GetContainerNumSlots and C.GetContainerItemID then
        for bag = 0, 4 do
            for slot = 1, (C.GetContainerNumSlots(bag) or 0) do
                if C.GetContainerItemID(bag, slot) == id then
                    local ok, a, b, c = pcall(C.GetContainerItemQuestInfo, bag, slot)
                    if ok then
                        local q, isActive = SI.SlotInfo(a, b, c)
                        add(q)
                        active = active or isActive
                    end
                    break
                end
            end
            if #out > 0 or active then break end
        end
    end
    local l = learned()
    if l then add(l[id]) end
    local Q = ns.quests
    if Q and Q.QuestieGet then
        local ok, item = pcall(Q.QuestieGet, Q, "GetItem", id)
        if ok and type(item) == "table" then add(item.startQuest) end
    end
    -- Nobody said which: an item that begins a quest ("This Item Begins a Quest") that a quest in your log
    -- asks you to carry was read already, its quest is that one (the label is its own quest's hand-in).
    if #out == 0 and not active and SI.BeginsQuest(id) then add(SI.AskedInLog(id)) end
    return out, active
end

-- Does the item's tooltip say it begins a quest?
local BEGINS = ITEM_STARTS_QUEST or "This Item Begins a Quest"
function SI.BeginsQuest(id)
    local G = ns.gear
    local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines("item:" .. id) end)
    for _, l in ipairs(ok and type(lines) == "table" and lines or {}) do
        local text = type(l) == "table" and (l.left or l.text) or l
        if type(text) == "string" and text:find(BEGINS, 1, true) then return true end
    end
    return false
end

-- Pure: the quest whose objectives name the item. name: the item's name; objectives: { [quest] = { texts } }.
-- -> the quest (the lowest number when more than one), or nil.
function SI.AskedBy(name, objectives)
    if type(name) ~= "string" or name == "" then return nil end
    local best
    for q, texts in pairs(objectives or {}) do
        for _, t in ipairs(texts) do
            if type(t) == "string" and t:find(name, 1, true) and (not best or q < best) then best = q end
        end
    end
    return best
end

-- The quest in your log that asks for this item (by its objectives' words), or nil.
function SI.AskedInLog(id)
    local Q, A = ns.quests, ns.api
    local name = A and A.ItemInfo and Safe(A.ItemInfo(id))
    if type(name) ~= "string" or not (Q and Q.LogIds and C_QuestLog and C_QuestLog.GetQuestObjectives) then return nil end
    local objectives = {}
    for q in pairs(Q:LogIds() or {}) do
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, q)
        local texts = {}
        for _, o in ipairs(ok and type(objs) == "table" and objs or {}) do
            local text = Safe(o.text)
            if type(text) == "string" then texts[#texts + 1] = text end
        end
        objectives[q] = texts
    end
    return SI.AskedBy(name, objectives)
end

-- Answers kept until your bags or quests change (the Flow key asks several times a second).
local memo = {}
local function dirty() wipe(memo) end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED", "QUEST_LOG_UPDATE" }) do
    ns:On(ev, dirty)
end
SI._dirty = dirty   -- (tests)

-- Is this item one that starts a quest you've taken or done? Then it isn't offered.
-- -> true, the quest / false
function SI.Gone(item)
    local id = SI.IdOf(item)
    if not id then return false end
    local m = memo[id]
    if m == nil then
        local Q = ns.quests
        local quests, active = SI.QuestsOf(id)
        local taken, q = SI.Taken(quests, active,
            function(x) return Q and Q.InLog and Q:InLog(x) end,
            function(x) return Q and Q.IsCompleted and Q:IsCompleted(x) end)
        m = { taken = taken, quest = q }
        memo[id] = m
    end
    return m.taken, m.quest
end

-- Pure-ish: a step the Flow key would offer, kept? step: { item, questUse }. A step that uses the item
-- for a quest in your log is kept; one whose item starts a quest you've taken isn't.
function SI.Offer(step)
    if type(step) ~= "table" or not step.item or step.questUse then return true end
    return not SI.Gone(step.item)
end

-------------------------------------------------------------------------------
-- Learning: you read an item, the game shows the quest it starts
-------------------------------------------------------------------------------

-- Pure: keep one item -> quest. list: ns.db.quests.itemStarts. -> true when it's new.
function SI.Learn(list, item, quest)
    item, quest = tonumber(item), tonumber(quest)
    if not (list and item and item > 0 and quest and quest > 0) or list[item] == quest then return false end
    list[item] = quest
    return true
end

ns:On("QUEST_DETAIL", function(item)
    item = tonumber(Safe(item))
    if not (item and item > 0 and GetQuestID) then return end
    local quest = Safe(GetQuestID())
    local l = learned()
    if l and SI.Learn(l, item, quest) then
        ns:Log("quests", string.format("item %d starts quest %s (learned as you read it)", item, tostring(quest)))
        dirty()
    end
end)

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.itemStarts = saved.quests.itemStarts or {}   -- item -> quest it starts (a game fact: every character)
end)

-- For the diagnostics (Crates.lua's lines, /flow action): one item's answer in words.
function SI.Words(item)
    local id = SI.IdOf(item)
    if not id then return "" end
    local quests, active = SI.QuestsOf(id)
    local taken, q = SI.Gone(id)
    if #quests == 0 and not active then return "starts no quest Flow knows of" end
    return string.format("starts quest %s%s", #quests > 0 and table.concat(quests, ", ") or "?",
        taken and string.format(" (taken%s: not offered)", q and "" or ", the game says") or " (not taken yet)")
end
