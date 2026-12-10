-------------------------------------------------------------------------------
-- Flow - Quests/WhoGives.lua
-- Who gives a quest, and who takes it back, said on the step (0.35.860).
--
-- A level 33 druid in Desolace: "It sent me to accept Bodyguard for Hire. Out
-- on the road there's a waypoint and a dot, but the step only says 'Accept:
-- Bodyguard for Hire'. It doesn't say who to talk to or where they are.
-- Questie's line points at the Gizelton Caravan, level 38: was that who I was
-- chasing? I found Rexxar and the caravan; neither offered me a quest." And
-- earlier, "Turn in: Sceptre of Light" looked like being sent back to where the
-- sceptre was found: it's handed in to someone else, somewhere else.
--
-- So, for every step of every quest, whatever made it:
--   * an Accept step names who gives it ("Accept: X from Cork Gizelton"), and a
--     hand-in names who takes it ("Turn in: X to Azore Aldamort"): the NPC, or
--     the object's name for an object (WG.Name, on each step as it's gathered);
--   * a giver the quest data says walks a path (its waypoints) is a step along
--     that path, drawn on the map as an area, and its step says so: "walks a
--     path", with where you last saw them (pointed at or targeted) and when,
--     or "it moves; look along the road" (WG.MovesLine);
--   * every talk with a giver of a quest on your route is kept: which window the
--     game showed (a gossip, a quest list, a quest) and how many quests were on
--     offer (WG.NoteTalk, from QuestData.lua's check). A giver who showed no
--     quests at all says so on the step ("showed no quests at 18:25: they may be
--     walking another player's escort"), and a quest the giver's list didn't
--     have is held with the reason in Flow Router, not dropped without a word
--     (WG.NotOfferedText).
-- Nothing here names a quest, an NPC or a zone: it reads the quest data and
-- what the game showed.
-------------------------------------------------------------------------------

local _, ns = ...
local WG = {}
ns.whoGives = WG

WG.SEEN_KEEP = 3600   -- seconds: a sighting older than this isn't "last seen"
WG.TALK_KEEP = 1800   -- seconds: a talk older than this says nothing now
WG.MAX_KEPT = 40      -- NPCs whose talks / sightings are kept
WG.watch = {}         -- npc id -> name: givers of quests on your route who walk a path (sightings kept)
WG.interest = {}      -- quest id -> true: escorts and moving givers seen by the last gather (diagnostics)

-------------------------------------------------------------------------------
-- Names on the steps
-------------------------------------------------------------------------------

-- Pure: the step's words with who gives or takes it, after the quest's name
-- and before its tags ("Accept: X from Y (escort)"). Unchanged when they're
-- named already or nobody is known.
function WG.Named(text, title, word, who)
    if type(text) ~= "string" or type(who) ~= "string" or who == "" then return text end
    -- (0.35.863) Named already only when the words "from <who>" / "to <who>" are there: a giver whose
    -- name is anywhere else in the text ("A" in "Accept", a giver named in the quest's title) was taken
    -- for named, and the step said nobody.
    local phrase = " " .. word .. " " .. who
    if text:find(phrase, 1, true) then return text end
    if type(title) == "string" and title ~= "" then
        local _, e = text:find(title, 1, true)
        if e then return text:sub(1, e) .. phrase .. text:sub(e + 1) end
    end
    return text .. phrase
end

-- Pure: who a step's quest is taken from or handed to: the goal's own giver,
-- else its one NPC / object.
function WG.Who(g)
    if type(g) ~= "table" then return nil end
    if type(g.giver) == "string" and g.giver ~= "" then return g.giver end
    if type(g.npcs) == "table" and #g.npcs == 1 and type(g.npcs[1]) == "string" then return g.npcs[1] end
    return nil
end

-- An Accept step names its giver; a hand-in names who takes it. Changes the
-- goal in place (once: named steps are left as they are).
function WG.Name(g)
    if type(g) ~= "table" or type(g.text) ~= "string" or type(g.key) ~= "string" then return g end
    local word
    if g.key:find("^pickup:") then word = "from"
    elseif g.key:find(":done$") then word = "to" end
    if not word then return g end
    g.text = WG.Named(g.text, g.title, word, WG.Who(g))
    return g
end

-------------------------------------------------------------------------------
-- Givers who walk a path
-------------------------------------------------------------------------------

-- Pure: the quest data's waypoints of an NPC ({ [zone] = { path, ... }, each
-- path { {x, y}, ... }; a zone with one flat path too) as a spawn table
-- ({ [zone] = { {x, y}, ... } }) and how many points. nil when there's no path
-- (one point isn't a path).
function WG.PathSpawns(waypoints)
    if type(waypoints) ~= "table" then return nil, 0 end
    local out, n = {}, 0
    for zone, paths in pairs(waypoints) do
        if type(paths) == "table" then
            local list = {}
            local function add(c)
                if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 and c[2] >= 0 then
                    list[#list + 1] = c
                    n = n + 1
                end
            end
            for _, path in ipairs(paths) do
                if type(path) == "table" and type(path[1]) == "number" then add(path)   -- a flat path
                elseif type(path) == "table" then for _, c in ipairs(path) do add(c) end end
            end
            if #list > 0 then out[zone] = list end
        end
    end
    if n < 2 then return nil, n end
    return out, n
end

-- Pure: "4 min", "40 s", "2 h".
function WG.Ago(secs)
    secs = math.max(0, math.floor(secs or 0))
    if secs < 90 then return secs .. " s" end
    if secs < 5400 then return math.floor(secs / 60 + 0.5) .. " min" end
    return math.floor(secs / 3600 + 0.5) .. " h"
end

-- Pure: the step's line about a giver who walks a path.
--   seen: { sub, x, y, t } (x, y 0-1 on the map) or nil; now: time()
function WG.MovesLine(who, seen, now)
    who = who or "The giver"
    if type(seen) == "table" and seen.t and now - seen.t <= WG.SEEN_KEEP then
        local where = (type(seen.sub) == "string" and seen.sub ~= "") and seen.sub
            or string.format("%.0f, %.0f", (seen.x or 0) * 100, (seen.y or 0) * 100)
        return string.format("%s walks a path: last seen near %s, %s ago. It moves; look along the road (the map shows its path).",
            who, where, WG.Ago(now - seen.t))
    end
    return string.format("%s walks a path: it moves; look along the road (the map shows its path).", who)
end

-- Pure: one more tag in a step's words: "X (escort)" -> "X (escort, walks a path)".
function WG.Tag(text, tag)
    if type(text) ~= "string" then return text end
    if text:find("%)$") then return text:sub(1, -2) .. ", " .. tag .. ")" end
    return text .. " (" .. tag .. ")"
end

-- A pickup step told who gives it and how (changes `g` in place):
--   * g.giver, so its words name them (WG.Name);
--   * an escort, or a quest you travel with someone on: g.escortQuest (Escorts.lua);
--   * a giver who walks a path: the step is along the path too (its spots, an
--     area on the map), "walks a path" in its words and where you last saw them;
--   * the last talk with them, when it showed no quests.
-- q: the quest source's entry ({ id, starter = { id, name, spawns, waypoints }, raw });
-- points(spawnTables) -> map points; seen, talk: the records, or nil; now: time().
function WG.Decorate(g, q, points, seen, talk, now)
    local st = type(q) == "table" and q.starter or nil
    if type(g) ~= "table" or type(st) ~= "table" then return g end
    g.giver = st.name
    local escort = ns.quests.IsEscortQuest and ns.quests.IsEscortQuest(q.raw)
    if escort then g.escortQuest = q.id end
    local path = WG.PathSpawns(st.waypoints)
    if path then
        g.patrol, g.area = true, true
        local pts = points and points({ st.spawns, path }) or nil
        if pts and #pts > 0 then g.points = pts end
        g.text = WG.Tag(g.text, "walks a path")
        g.details = g.details or {}
        table.insert(g.details, 1, WG.MovesLine(st.name, seen, now))
        if st.id then WG.watch[st.id] = st.name or true end
    end
    local said = WG.TalkLine(st.name, talk, now, escort)
    if said then
        g.details = g.details or {}
        table.insert(g.details, 1, said)
    end
    if escort or path then WG.interest[q.id] = true end
    return g
end

-- The NPC ID in a unit's GUID ("Creature-0-...-11625-..."), or nil.
local function npcIdOf(unit)
    local guid = UnitGUID and ns.api.Safe(UnitGUID(unit))
    return type(guid) == "string" and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end
WG.NpcIdOf = npcIdOf

-- Keeps at most WG.MAX_KEPT entries (the oldest go).
local function trim(list)
    local n, oldest, oldKey = 0, nil, nil
    for k, e in pairs(list) do
        n = n + 1
        if type(e) ~= "table" or not oldest or (e.t or 0) < oldest then oldest, oldKey = type(e) == "table" and e.t or 0, k end
    end
    if n > WG.MAX_KEPT and oldKey then list[oldKey] = nil end
end

-- Pure enough: a sighting of NPC `id` with you at `pos` ({ map, x, y }), in `sub`.
function WG.NoteSeen(id, pos, sub, now)
    if not (id and type(pos) == "table" and ns.db and ns.db.quests) then return end
    ns.db.quests.giverSeen = ns.db.quests.giverSeen or {}
    ns.db.quests.giverSeen[id] = { map = pos.map, x = pos.x, y = pos.y, sub = sub, t = now }
    trim(ns.db.quests.giverSeen)
end
function WG.Seen(id) return id and ns.db and ns.db.quests and ns.db.quests.giverSeen and ns.db.quests.giverSeen[id] or nil end

-- Pointed at or targeted: a giver Flow watches is where you are.
local function sighting(unit)
    local id = npcIdOf(unit)
    if not (id and WG.watch[id]) then return end
    local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if pos then WG.NoteSeen(id, pos, GetSubZoneText and GetSubZoneText() or nil, time()) end
end
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(sighting, "mouseover") end)
ns:On("PLAYER_TARGET_CHANGED", function() pcall(sighting, "target") end)

-------------------------------------------------------------------------------
-- Talks with givers
-------------------------------------------------------------------------------

WG.WINDOW = { GOSSIP_SHOW = "a gossip window", QUEST_GREETING = "a quest list", QUEST_DETAIL = "a quest",
    QUEST_PROGRESS = "a hand-in", QUEST_COMPLETE = "a hand-in" }

-- A talk with quest giver `id`: which window the game showed and the quests on
-- offer (`offered` from Q.OfferedNow: { [id or title] = true }, or nil when none
-- of their quests were on screen).
function WG.NoteTalk(id, name, event, offered, now)
    if not (id and ns.db and ns.db.quests) then return end
    local ids, n = {}, 0
    for k in pairs(type(offered) == "table" and offered or {}) do
        if type(k) == "number" then ids[#ids + 1] = k; n = n + 1 end
    end
    if n == 0 then for k in pairs(type(offered) == "table" and offered or {}) do if type(k) == "string" then n = n + 1 end end end
    ns.db.quests.giverTalk = ns.db.quests.giverTalk or {}
    ns.db.quests.giverTalk[id] = { name = name, w = event, n = n, ids = ids, t = now }
    trim(ns.db.quests.giverTalk)
end
function WG.Talk(id) return id and ns.db and ns.db.quests and ns.db.quests.giverTalk and ns.db.quests.giverTalk[id] or nil end

local function clock(t) return date and date("%H:%M", t) or tostring(t) end

-- Pure: what the last talk with a pickup's giver says now, or nil. A talk that
-- showed no quests at all: they had nothing for you then (an escort's giver
-- out walking another player, most often).
function WG.TalkLine(who, talk, now, escort)
    if type(talk) ~= "table" or not talk.t or now - talk.t > WG.TALK_KEEP then return nil end
    if (talk.n or 0) > 0 then return nil end
    local line = string.format("When you talked to %s at %s, the game showed %s with no quests on offer", who or "the giver",
        clock(talk.t), WG.WINDOW[talk.w] or "a window")
    if escort then return line .. ": they may be walking another player's escort. Wait by them, or come back in a few minutes." end
    return line .. "."
end

-- Pure: why a quest its giver didn't offer is held. e: the not-offered record
-- ({ firstAt, hiddenAt, npc, escort }); back: when Flow looks again.
function WG.NotOfferedText(who, e, back, escort)
    who = (type(e) == "table" and e.npc) or who or "its giver"
    local at = type(e) == "table" and (e.hiddenAt or e.firstAt) or nil
    local line = string.format("Not offered when you talked to %s%s", who, at and (" at " .. clock(at)) or "")
    if escort then line = line .. ": they may be walking another player's escort" end
    return line .. (back and (". Flow looks again after " .. clock(back) .. ".") or ".")
end

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
end)
ns:PerCharacter("quests.giverTalk")
ns:PerCharacter("quests.giverSeen")

-- (Every step gets its giver named as it's gathered: Nav.lua's gatherFrom.)
ns.quests.NameGiver = WG.Name
