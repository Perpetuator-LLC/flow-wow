-------------------------------------------------------------------------------
-- Flow - Quests/QuestIcons.lua
-- The repeatable quest's own mark, wherever Flow shows a quest's (0.35.722).
--
-- "I'd like for us to start showing the repeatable quest symbol ... a blue circle with arrows ... if
-- there's a proper one, just use the proper one ... in the Flow Router ... the Flow Tracker ... and on
-- the icons in my inventory: some of those quest items are regular quest items, and so we show the quest
-- mark. If it's repeatable, then we should show it blue. And if it's in both ... show both the yellow and
-- the blue. So the user knows they have a real quest with it, keep it. Then when that's done, okay, now
-- it's only used for repeatable."
--
-- The game's own picture where this client has it (QI.REPEAT_ATLASES, tried in order: the recurring
-- quest's blue mark with its circling arrows), else the yellow quest mark tinted blue. /flow questicons
-- (and the diagnostics) say which. Used by the Flow Router and Flow Tracker rows (Nav.lua N:FormatStop)
-- and the bag marks (Disposition.lua, Leftovers.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local QI = {}
ns.questIcons = QI

QI.QUEST = "Interface\\GossipFrame\\AvailableQuestIcon"   -- the yellow mark (D.ICON_QUEST)
QI.REPEAT_ATLASES = { "quest-recurring-available", "quest-recurring-turnin", "QuestRepeatableTurnin", "QuestDaily" }
QI.BLUE = { 0.35, 0.65, 1.00 }

-- Pure: the first atlas the game knows. has(name) -> true when it does.
function QI.PickAtlas(names, has)
    for _, n in ipairs(names or {}) do
        if has(n) then return n end
    end
    return nil
end
local picked
-- The repeatable mark: { atlas = name } (the game's own) or { file, color } (the quest mark, tinted).
function QI.Repeat()
    if picked then return picked end
    local atlas = QI.PickAtlas(QI.REPEAT_ATLASES, function(n)
        if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
        local ok, info = pcall(C_Texture.GetAtlasInfo, n)
        return ok and info ~= nil
    end)
    picked = atlas and { atlas = atlas } or { file = QI.QUEST, color = QI.BLUE }
    return picked
end

-- Pure: the mark inside a line of text. mark: QI.Repeat()'s; size: pixels.
function QI.InlineOf(mark, size)
    size = size or 13
    if mark and mark.atlas then return string.format("|A:%s:%d:%d|a", mark.atlas, size, size) end
    local c = (mark and mark.color) or QI.BLUE
    return string.format("|T%s:%d:%d:0:0:16:16:0:16:0:16:%d:%d:%d|t", (mark and mark.file) or QI.QUEST, size, size,
        math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end
function QI.Inline(size) return QI.InlineOf(QI.Repeat(), size) end

-- Is this quest repeatable (and not a daily)? From the quest data, kept.
local repeatOf = {}
function QI.QuestRepeats(questId)
    questId = tonumber(questId)
    if not questId then return false end
    if repeatOf[questId] ~= nil then return repeatOf[questId] end
    local Q, R = ns.quests, ns.repeatables
    local raw = Q and Q.QuestieGet and Q:QuestieGet("GetQuest", questId)
    local yes = (raw and R and R.Is and R.Is(raw)) and true or false
    if raw then repeatOf[questId] = yes end   -- (not kept while the quest data isn't in yet)
    return yes
end

-- Pure-ish: is a step about a repeatable quest? Its own flag (Repeatables.lua's one step), a "repeat:"
-- key, or the quest it belongs to. repeats(questId) -> true/false (QI.QuestRepeats unless given).
function QI.StepRepeats(goal, repeats)
    if type(goal) ~= "table" then return false end
    if goal.repeatable == true then return true end
    local key = type(goal.key) == "string" and goal.key or ""
    if key:find("^repeat:") then return true end
    local q = tonumber(key:match("^(%d+):")) or tonumber(key:match("^pickup:(%d+)$"))
    return q ~= nil and (repeats or QI.QuestRepeats)(q) == true
end

-- Does a repeatable hand-in take this item? (Repeatables.lua R.ForItem, through the quests the data ties
-- the item to.) Kept a little: the bag marks ask for every slot.
local itemRepeat = {}
function QI.ItemRepeats(id, price)
    if not id then return false end
    local now = GetTime and GetTime() or 0
    local kept = itemRepeat[id]
    if kept and now - kept.at < 30 then return kept.yes end
    local L, R = ns.leftovers, ns.repeatables
    local yes = false
    if L and L.Related and R and R.ForItem then
        local okR, related = pcall(L.Related, id)
        if okR and type(related) == "table" and #related > 0 then
            local okU, use = pcall(R.ForItem, id, related, price)
            yes = (okU and use) and true or false
        end
    end
    itemRepeat[id] = { at = now, yes = yes }
    return yes
end

-- Pure: a bag item's quest marks. regular: a quest you have (or one coming) uses it; repeat: a repeatable
-- hand-in takes it. -> list of marks for the bag ({ } when neither)
function QI.BagMarks(regular, repeatUse, repeatMark)
    local out = {}
    if regular then out[#out + 1] = QI.QUEST end
    if repeatUse then out[#out + 1] = repeatMark or QI.Repeat() end
    return out
end

function QI.Lines()
    local m = QI.Repeat()
    return { "Flow: the repeatable quest mark: " .. (m.atlas and ("the game's own (" .. m.atlas .. ")")
        or "this client has none of the game's: the quest mark, tinted blue") }
end
ns.commands.questicons = function() for i, l in ipairs(QI.Lines()) do if i == 1 then ns:Print(l) else print(l) end end end
