-------------------------------------------------------------------------------
-- Flow - Quests/StartsNow.lua
-- Quests that start something the moment you accept them wait for you (26.53.31).
--
-- In a group in Razorfen Downs: "as soon as I click on him, it accepts the request and starts it, and it doesn't mean
-- that the whole team is ready." Belnistrasz gives Scourge of the Downs, an ordinary quest, and then Extinguishing the
-- Idol: accept that one and he walks to the idol and begins his ritual, with the quilboar coming at him in waves.
--
-- So Flow never accepts such a quest by itself, whichever tick is on, wherever you are, in a group or alone: its page
-- stays open, a line over Flow's bar on the quest window says why, and Accept is yours to press. SN.Of (pure) is the
-- one answer, asked by every path that accepts (AutoTurnIn.lua AT.Facts, QuestShare.lua). What it goes by:
--   * the words of the quest (its event objective, its objectives, what the page says): "Escort ...", "Protect ...",
--     "Defend ...", "Help Volcor escape ...", "Go with Ogron ...";
--   * the game's flag for a quest the whole party is asked to join. That one alone isn't enough: about a hundred quests
--     carry it where someone only tells a story, or you clean a well. It counts with an objective that begins with a
--     fight or a rescue ("Defeat Dashel Stonefist", "Save patients"), or with the next;
--   * the quests Questie never accepts by itself either, read from Questie as the game runs (never copied here). That
--     list has other quests too (a choice of profession, a membership card), so it needs the same company;
--   * what Flow has seen: the game's "<name> has started ... Join?" (ns.db.facts.startsNow, quest numbers only, shared).
-- A quest none of these tells is accepted as before.
--
-- Accepting for a party member who started one ("Join?") stays as it was (QuestShare.lua): missing it is missing the quest.
-------------------------------------------------------------------------------

local _, ns = ...
local SN = {}
ns.startsNow = SN

SN.GAP = 1.5         -- seconds without a quest window that end a visit to an NPC
SN.SAY_AGAIN = 600   -- seconds before the same quest is said in chat again
SN.JOIN_WAIT = 90    -- seconds a "Join?" may stand before the quest it brings is no longer taken for it

function SN.On() return ns.db.quests.waitEscort ~= false end

-------------------------------------------------------------------------------
-- Pure: does a quest start at once?
-------------------------------------------------------------------------------
-- A text's sentences, lower case, each from its first word.
local function sentences(text)
    local out = {}
    for s in (type(text) == "string" and text:lower() or ""):gmatch("[^%.!%?\n|]+") do
        s = s:gsub("^[^%a]+", ""):gsub("^then%s+", ""):gsub("^and%s+", "")
        if s ~= "" then out[#out + 1] = s end
    end
    return out
end
local function firstWord(s) return s:match("^(%a+)") end

-- "Help Volcor escape the cave", "Take Shay ... to safety": someone you see through it.
local HELPERS = { help = true, assist = true, lead = true, take = true, keep = true, bring = true, show = true, follow = true,
                  get = true, save = true, rescue = true }
local THROUGH = { "%f[%a]escape", "%f[%a]safely%f[%A]", "%f[%a]to safety", "%f[%a]survive", "%f[%a]break out",
                  "%f[%a]while he%f[%A]", "%f[%a]while she%f[%A]", "%f[%a]while they%f[%A]" }
local function isEscort(s)
    -- (As something you do, not someone: "Speak with the escort" isn't one.)
    local at = s:find("%f[%a]escort%f[%A]") or s:find("%f[%a]escorting%f[%A]") or s:find("%f[%a]escorted%f[%A]")
    if at then
        local before = s:sub(1, at - 1):match("(%a+)%s+$")
        if not (before == "the" or before == "an" or before == "your" or before == "his" or before == "her" or before == "their") then return true end
    end
    local first = firstWord(s)
    if first == "accompany" or s:find("^go with%s") then return true end
    if first == "keep" and s:find("%f[%a]safe%f[%A]") then return true end
    if HELPERS[first] then
        for _, p in ipairs(THROUGH) do if s:find(p) then return true end end
    end
    return false
end
-- What a text says starts: "escort" (you go along with someone), "event" (you guard someone or something), or nil.
function SN.Words(text)
    local event
    for _, s in ipairs(sentences(text)) do
        if isEscort(s) then return "escort" end
        local first = firstWord(s)
        if first == "protect" or first == "defend" then event = "event" end
    end
    return event
end
-- Does a text begin with a fight or a rescue? Only with another sign beside it: "Defeat ..." is most often a walk away.
local FIGHT = { defeat = true, beat = true, subdue = true, save = true, help = true, assist = true, keep = true,
                protect = true, defend = true, remain = true, survive = true }
function SN.BeginsWithFight(text)
    local s = sentences(text)[1]
    return s ~= nil and FIGHT[firstWord(s) or ""] == true
end

-- Pure: the quest data's flags. -> known (the data has any), party (all of the party is asked to join: value 2)
function SN.Flags(flags)
    flags = tonumber(flags) or 0
    return flags > 0, math.floor(flags / 2) % 2 == 1
end

-- The texts of a quest: the data's event objective and objectives, and what's on its page.
function SN.Texts(raw, page)
    local out = {}
    local function add(v)
        if type(v) == "string" and v ~= "" then out[#out + 1] = v
        elseif type(v) == "table" then for _, line in ipairs(v) do if type(line) == "string" and line ~= "" then out[#out + 1] = line end end end
    end
    if type(raw) == "table" then
        add(type(raw.triggerEnd) == "table" and raw.triggerEnd[1] or nil)
        add(raw.objectivesText)
        add(raw.Description)
    end
    add(page)
    return out
end

-- Pure: f = { raw (the quest data's record), title, page (the objectives on its page), never (Questie leaves it to you),
-- learned (a "Join?" was seen for it), english (false: the words can't be read) }
--   -> "escort" | "event" | nil, by: "words" | "flag" | "questie" | "learned" | "title"
function SN.Of(f)
    local Q = ns.quests
    local texts = SN.Texts(f.raw, f.page)
    local kind
    for _, text in ipairs(texts) do
        kind = SN.Words(text) or kind
        if kind == "escort" then return kind, "words" end
    end
    if not kind and Q.IsEscortQuest(f.raw) then kind = "event" end   -- (its event objective: a caravan)
    if kind then return kind, "words" end
    local known, party = SN.Flags(type(f.raw) == "table" and f.raw.questFlags or nil)
    if f.learned and not party then return "event", "learned" end
    if party and (f.never or f.english == false) then return "event", "flag" end
    -- (A quest the data's flags say nobody is asked to join isn't one because Questie leaves it alone: a membership card.)
    if party or (f.never and not known) then
        local by = party and "flag" or "questie"
        if #texts == 0 then return "event", by end
        for _, text in ipairs(texts) do if SN.BeginsWithFight(text) then return "event", by end end
    end
    if #texts == 0 then
        kind = SN.Words(f.title)
        if kind then return kind, "title" end
    end
    return nil
end

SN.BY = { words = "by the quest's words", flag = "the game asks the whole party to join it", questie = "Questie leaves it to you as well",
          learned = "the game asked a party to join it before", title = "by its name: nothing else is known of it" }
-- Pure: why it's held, for the log and the diagnostics.
function SN.Why(kind, by)
    return (kind == "escort" and "it starts an escort at once" or "it starts something at once") .. ": " .. (SN.BY[by] or tostring(by))
end
-- Pure: the line over Flow's bar on the quest window.
function SN.Line(kind, grouped)
    return (kind == "escort" and "This starts an escort" or "This starts a fight or an event at once")
        .. ": Flow leaves it to you. Accept it when " .. (grouped and "everyone's" or "you're") .. " ready."
end

-------------------------------------------------------------------------------
-- The same, from the game
-------------------------------------------------------------------------------
-- The quests Questie never accepts by itself: { [quest] = true } (nil: no Questie, or another shape).
function SN.QuestieLeaves()
    if not (QuestieLoader and QuestieLoader.ImportModule) then return nil end
    local ok, list = pcall(function() return QuestieLoader:ImportModule("AutoQuesting").private.disallowedQuests.accept end)
    return ok and type(list) == "table" and list or nil
end
-- Seen by you, or by a player who shared.
function SN.Learned(id)
    local own = ns.db.facts and ns.db.facts.startsNow
    return id ~= nil and ((own and own[id]) or ns.facts.Shared().startsNow[id]) and true or false
end
-- id, title: what the window gives (either may be nil); page: the objectives on the quest's page.
-- -> kind, by, or nil: it doesn't start at once, or the setting is off.
function SN.Now(id, title, page)
    if not SN.On() then return nil end
    id = type(id) == "number" and id > 0 and id or nil
    local raw, leaves = id and ns.quests:QuestieGet("GetQuest", id) or nil, SN.QuestieLeaves()
    local ok, kind, by = pcall(SN.Of, { raw = raw, title = title, page = page, never = id and leaves and leaves[id] == true or false,
        learned = SN.Learned(id), english = (GetLocale and GetLocale() or "enUS"):sub(1, 2) == "en" })
    if not ok then ns:Log("quests", "starts at once: " .. tostring(kind)) return nil end
    return kind, by
end

-------------------------------------------------------------------------------
-- The page that's held, and the visit to its NPC
-------------------------------------------------------------------------------
SN.page = nil    -- { id, title, kind }: the quest held on the page that's up
SN.visit = nil   -- { npc, shown = { [id or title] = true }, said, closedAt }
SN.said = {}     -- [id or title] = GetTime() of its line in chat

local function barNow() if ns.acceptBar then pcall(ns.acceptBar.Refresh) end end

-- A quest window came up at `npc` (AT.Saw). A window straight after another closed (Decline brings the NPC's list
-- back) is the same visit, so what was shown in it isn't opened again.
function SN.Window(npc, now)
    now = now or GetTime()
    local v = SN.visit
    if not v or v.npc ~= npc or (v.closedAt and now - v.closedAt > SN.GAP) then
        SN.visit = { npc = npc, shown = {} }
    else
        v.closedAt = nil
    end
    if SN.page then SN.page = nil; barNow() end
end
-- gone: the page itself closed (a list closes as the quest's page opens: its line stays).
function SN.Closed(gone, now)
    if SN.visit then SN.visit.closedAt = now or GetTime() end
    if gone and SN.page then SN.page = nil; barNow() end
end
function SN.WasShown(id, title)
    local s = SN.visit and SN.visit.shown
    return s ~= nil and ((id ~= nil and s[id]) or (title ~= nil and s[title])) and true or false
end
function SN.MarkShown(id, title)
    SN.visit = SN.visit or { shown = {} }
    if id ~= nil then SN.visit.shown[id] = true end
    if title ~= nil then SN.visit.shown[title] = true end
end

-- A quest's page is left to you: the line over the bar, and one line in chat a visit (not again for the same quest
-- within SN.SAY_AGAIN).
function SN.Hold(id, title, kind, now)
    now = now or GetTime()
    SN.MarkShown(id, title)
    SN.page = { id = id, title = title, kind = kind }
    barNow()
    local key = id or title or "?"
    if SN.visit.said or (SN.said[key] and now - SN.said[key] < SN.SAY_AGAIN) then return end
    SN.visit.said, SN.said[key] = true, now
    ns:Print(tostring(title or "This quest") .. ": " .. SN.PageLine())
end
-- The line for the page that's up, or nil.
function SN.PageLine()
    return SN.page and SN.Line(SN.page.kind, ns.party and ns.party:InGroup() or false) or nil
end

-------------------------------------------------------------------------------
-- Learning: "<name> has started <quest>. Join?"
-------------------------------------------------------------------------------
-- The question gives the quest's name only. When you join, the game's next word is the quest's number: with the same name,
-- that's the one. No match, nothing is learned.
SN.asked = nil   -- { title, at }
function SN.Asked(title, now)
    SN.asked = type(title) == "string" and title ~= "" and { title = title, at = now or GetTime() } or nil
end
-- Pure: does quest `title`, taken at `now`, answer the question?
function SN.Answers(asked, title, now)
    return type(asked) == "table" and type(title) == "string" and asked.title == title and now - asked.at <= SN.JOIN_WAIT
end
-- A quest was taken. raw: the quest data's record: one whose flag says the same already isn't kept.
function SN.Took(id, title, raw, store, now)
    if type(id) ~= "number" or not SN.Answers(SN.asked, title, now or GetTime()) then return false end
    SN.asked = nil
    if store[id] or select(2, SN.Flags(raw and raw.questFlags)) then return false end
    store[id] = true
    ns:Log("facts", string.format("%s (%d) starts at once: the game asked the party to join it", title, id))
    return true
end
ns:On("QUEST_ACCEPT_CONFIRM", function(_, title) SN.Asked(ns.api.Safe(title)) end)
ns:On("QUEST_ACCEPTED", function(a, b)
    if not SN.asked then return end
    local id = tonumber(b) or tonumber(a)   -- (questLogIndex, questID) on older clients, (questID) on newer
    if not id then return end
    local raw = ns.quests:QuestieGet("GetQuest", id)
    local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and ns.api.Safe(C_QuestLog.GetTitleForQuestID(id)) or (raw and raw.name)
    SN.Took(id, title, raw, ns.db.facts.startsNow)
end)

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.facts = saved.facts or {}
    saved.facts.startsNow = saved.facts.startsNow or {}
end)

ns:Register("testAside", "starts at once", { of = function() return SN end, none = { "page", "visit", "asked" }, empty = { "said" } })

ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Wait for me before starting an escort",
    note = "(and a fight or a ritual you must defend)",
    tip = "Some quests start the moment they're accepted: someone sets off, a ritual begins, enemies come. Flow leaves such a quest's page open for you to press Accept when you, or your group, are ready, "
        .. "whichever quests it accepts for you otherwise. The NPC's other quests are accepted and handed in first. When someone in your group starts one, Flow still joins it for you. Off: accepted like any other quest.",
    synonyms = { "escort", "auto accept", "ready", "protect", "defend", "event" },
    get = function() return SN.On() end,
    set = function(on) ns.db.quests.waitEscort = on and true or false end }
