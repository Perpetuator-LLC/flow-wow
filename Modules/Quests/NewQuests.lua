-------------------------------------------------------------------------------
-- Flow - Quests/NewQuests.lua
-- Quests NPCs offer that Flow's quest data doesn't know (0.35.793).
--
-- WoW: Forever adds quests of its own (its holiday ones, "Arugal's Folly"),
-- and the quest data Flow reads doesn't have them: they were never steps, and
-- nothing said when they went away again. Each time an NPC shows you their
-- quests, Flow keeps every one the data doesn't know: its number, title and
-- level, and the NPC and where they stand (game facts, kept for the account in
-- ns.db.facts.offers and shared with /flow places share like the rest).
--   * Not taken and not done: a step to pick it up (with "New quests" on in
--     the route menu, at a level worth it, like any other).
--   * Its NPC shows their quests again without it, though you haven't taken
--     or done it: it's gone (an event that's over, most likely). It stops
--     being a step, and if one of your characters has it, Flow Quest Log says
--     it could be dropped. Seen on offer again: back.
-------------------------------------------------------------------------------

local _, ns = ...
local NQ = {}
ns.newQuests = NQ

NQ.MAX = 400          -- quests kept (the oldest seen go first)
NQ.QUIET = 5          -- seconds after you accept or hand in: the list is changing

local function store()
    ns.db.facts = ns.db.facts or {}
    ns.db.facts.offers = ns.db.facts.offers or {}
    return ns.db.facts.offers
end
local function today() return date("%Y-%m-%d") end
-- Which of them this character was offered, and which an NPC didn't offer it
-- (another class's, race's or level's): only a quest it was offered before
-- can go "gone" from what it sees.
local function me()
    ns.db.newQuestsMe = ns.db.newQuestsMe or {}
    local m = ns.db.newQuestsMe
    m.seen, m.notMine = m.seen or {}, m.notMine or {}
    return m
end
ns:OnLoad(function(saved) saved.newQuestsMe = saved.newQuestsMe or {} end)
ns:PerCharacter("newQuestsMe")

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

NQ.GONE_GAP = 60      -- seconds between seeing it on offer and seeing it gone (not the same visit)

-- Pure: note quests on offer at one NPC. list: { { id, title, level, rep } },
-- npc: { id, name, map, x, y }; known(id): does the data have it; taken(id):
-- in your log or done; shared: the ones that came with Flow; mine: this
-- character's { seen, notMine } (nil: every quest counts as seen). Returns
-- how many are new, and marks gone the NPC's others that aren't on offer now
-- (and aren't yours). One this character was never offered isn't gone, just
-- not its (a shared one, or another character's class quest).
function NQ.Note(offers, list, npc, day, now, known, taken, full, shared, mine)
    local new, on = 0, {}
    for _, q in ipairs(list or {}) do
        if type(q.id) == "number" and q.id > 0 then
            on[q.id] = true
            if not known(q.id) then
                local e = offers[q.id]
                if not e then
                    e = { first = day }
                    offers[q.id] = e
                    new = new + 1
                end
                e.t, e.lv, e.rep = q.title or e.t, q.level or e.lv, q.rep or nil
                e.n, e.npc = npc.id or e.n, npc.name or e.npc
                if npc.map then e.m, e.x, e.y = npc.map, npc.x, npc.y end
                e.last, e.lastAt, e.gone = day, now, nil
                if mine then mine.seen[q.id], mine.notMine[q.id] = true, nil end
            end
        end
    end
    -- (Only from a full list of the NPC's: a quest window opened straight
    -- away shows one quest, not all they have.)
    local gone = 0
    if full and npc.id then
        for id, e in pairs(offers) do
            if e.n == npc.id and not on[id] and not e.gone and not taken(id) and now - (e.lastAt or 0) >= NQ.GONE_GAP then
                if mine and not mine.seen[id] then mine.notMine[id] = true
                else
                    e.gone = day
                    gone = gone + 1
                end
            end
        end
        for id, s in pairs(shared or {}) do
            if type(s) == "table" and s.n == npc.id and not offers[id] and not on[id] and not taken(id) then
                if mine then mine.notMine[id] = true
                else
                    offers[id] = { t = s.t, lv = s.lv, n = s.n, npc = s.npc, m = s.m, x = s.x, y = s.y, gone = day }
                    gone = gone + 1
                end
            end
        end
    end
    return new, gone
end

-- Pure: keep at most `max`, dropping the ones seen longest ago.
function NQ.Trim(offers, max)
    local ids = {}
    for id in pairs(offers) do ids[#ids + 1] = id end
    if #ids <= max then return 0 end
    table.sort(ids, function(a, b) return tostring(offers[a].last or "") < tostring(offers[b].last or "") end)
    for k = 1, #ids - max do offers[ids[k]] = nil end
    return #ids - max
end

-- Pure: the steps to pick them up. opts: { taken(id), due(id) -> whatever its level (ForNow.lua), floor, ceiling, shared, notMine }
function NQ.Steps(offers, opts)
    local out = {}
    local function add(id, e, shared)
        if type(e) ~= "table" or e.gone or e.rep or opts.taken(id) or (opts.notMine and opts.notMine[id]) then return end
        if not (e.m and e.x and e.y) then return end
        local lv = tonumber(e.lv)
        if not (opts.due and opts.due(id)) and lv and lv > 0 and (lv < (opts.floor or -math.huge) or lv > (opts.ceiling or math.huge)) then return end
        out[#out + 1] = {
            key = "pickup:" .. id, weight = 0.9, level = lv, kind = "accept", newQuest = true,
            npcs = e.npc and { e.npc } or nil,
            points = { { map = e.m, x = e.x, y = e.y } }, title = e.t,
            text = "Accept: " .. tostring(e.t or ("quest " .. id)),
            details = { string.format("%s offers it%s.", e.npc or "An NPC", lv and lv > 0 and (" (level " .. lv .. ")") or ""),
                shared and "A WoW: Forever quest Flow's quest data doesn't have: another Flow player saw it offered here."
                    or "A WoW: Forever quest Flow's quest data doesn't have: Flow saw it offered here." },
        }
    end
    local mine = {}
    for id, e in pairs(offers or {}) do mine[id] = true; add(id, e, false) end
    for id, e in pairs(opts.shared or {}) do if not mine[id] then add(id, e, true) end end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-------------------------------------------------------------------------------
-- At an NPC
-------------------------------------------------------------------------------
local lastChange = 0
ns:On("QUEST_ACCEPTED", function() lastChange = GetTime() end)
ns:On("QUEST_TURNED_IN", function() lastChange = GetTime() end)

local function known(id)
    local Q = ns.quests
    if not (Q and Q.QuestieGet) then return false end
    local ok, q = pcall(Q.QuestieGet, Q, "GetQuest", id)
    return ok and q ~= nil
end
local function taken(id)
    local Q = ns.quests
    return (Q and Q.InLog and Q:InLog(id)) or (Q and Q.IsCompleted and Q:IsCompleted(id)) or false
end
NQ._known, NQ._taken = known, taken   -- (tests)

-- What the NPC has on offer now: a list, and whether it's all of theirs.
function NQ.OnOffer(event)
    local list = {}
    if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetAvailableQuests then
        for _, info in ipairs(C_GossipInfo.GetAvailableQuests() or {}) do
            list[#list + 1] = { id = info.questID, title = info.title, level = info.questLevel,
                rep = (info.repeatable or (info.frequency and info.frequency > 0)) and true or nil }
        end
        return list, true
    elseif event == "QUEST_DETAIL" and GetQuestID then
        local id = GetQuestID()
        if id and id ~= 0 then list[1] = { id = id, title = GetTitleText and GetTitleText() or nil } end
        return list, false
    end
    return list, false
end

local function look(event)
    local guid = ns.api.Safe(UnitGUID("npc"))
    if type(guid) ~= "string" or not guid:match("^Creature") then return end
    local npcId = tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)"))
    if not npcId then return end
    local list, full = NQ.OnOffer(event)
    if #list == 0 and not full then return end
    local here = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    local npc = { id = npcId, name = ns.api.Safe(UnitName("npc")), map = here and here.map, x = here and here.x, y = here and here.y }
    if type(npc.name) ~= "string" then npc.name = nil end
    local quiet = GetTime() - lastChange < NQ.QUIET
    local new, gone = NQ.Note(store(), list, npc, today(), time(), known, taken, full and not quiet, NQ.Shared(), me())
    NQ.Trim(store(), NQ.MAX)
    if new > 0 then ns:Log("quests", string.format("%s offers %d quest(s) Flow's quest data doesn't have: kept", tostring(npc.name), new)) end
    if gone > 0 then ns:Log("quests", string.format("%s no longer offers %d quest(s) Flow saw there before", tostring(npc.name), gone)) end
    if (new > 0 or gone > 0) and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("an NPC's own quests") end
end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_DETAIL" }) do
    ns:On(ev, function() ns.perf.Later(0.3, function() pcall(look, ev) end) end)
end

-- Has a quest Flow saw offered gone from its NPC? -> the day it went, or nil.
function NQ.Gone(id)
    local e = ns.db and ns.db.facts and ns.db.facts.offers and ns.db.facts.offers[id]
    return type(e) == "table" and e.gone or nil
end

-- What's kept of one: who offered it and where, by this player's look or another's; or nil.
function NQ.Offer(id)
    local e = store()[id] or NQ.Shared()[id]
    return type(e) == "table" and not e.gone and e or nil
end
-- The ones other Flow players saw (Learned\Facts.lua).
function NQ.Shared()
    local F = ns.facts
    return F and F.Shared and F.Shared().offers or {}
end

ns:Register("navGoal", "newQuests", {
    collect = function()
        local N = ns.nav
        if not (N and N.Includes and (N:Includes("newQuests") or N:Includes("lowQuests"))) then return nil end
        local level = UnitLevel("player")
        local floor = N:Includes("lowQuests") and -math.huge or level - (N.LOW_QUEST_BELOW or 4)
        local ceiling = level + ns.quests.HardAbove() - 1
        return NQ.Steps(store(), { taken = function(id) return taken(id) or ns.forNow.Waiting(id) ~= nil end, due = ns.forNow.Due, floor = floor, ceiling = ceiling, shared = NQ.Shared(), notMine = me().notMine })
    end,
})

function NQ.Lines()
    local out, n, gone = {}, 0, 0
    local ids = {}
    for id, e in pairs(store()) do n = n + 1; if e.gone then gone = gone + 1 end; ids[#ids + 1] = id end
    table.sort(ids)
    out[1] = string.format("Quests NPCs offer that the quest data doesn't have: %d (%d gone from their NPC); %d came with Flow",
        n, gone, (function() local k = 0; for _ in pairs(NQ.Shared()) do k = k + 1 end; return k end)())
    for k = 1, math.min(#ids, 30) do
        local id, e = ids[k], store()[ids[k]]
        out[#out + 1] = string.format("  %d %s (level %s) from %s, map %s, seen %s..%s%s", id, tostring(e.t), tostring(e.lv),
            tostring(e.npc), tostring(e.m), tostring(e.first), tostring(e.last), e.gone and (", gone " .. e.gone) or "")
    end
    return out
end
