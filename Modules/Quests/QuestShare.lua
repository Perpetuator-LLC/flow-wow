-- Quest sharing in a party, using what Flow players tell each other about
-- their quest logs (Nav/PartyHelp.lua):
--   * A quest you pick up is shared with the party when someone with Flow
--     doesn't have it yet (or someone without Flow could use it).
--   * When a Flow player joins, or their quest list comes in, the quests
--     you have and they don't are shared one at a time, a few seconds apart.
--   * Quests a party member shares with you are accepted for you when they
--     fit you (0.35.950, QS.Fit below; everything, with "Accept everything my
--     party shares"), unless your quest log is full. An escort they start is
--     joined at once ("Join?", EscortParty.lua).
--     A shared one that would start an escort or a fight waits for you (StartsNow.lua).
-- The game decides who can take a quest ("not eligible", "already has it");
-- each quest is offered to each person once per group. Out of combat only.
-- On by default; the box in /flow settings, or /flow questshare on|off (it was
-- /flow share until 0.35.534 made that the "share what Flow learns" answer, 0.35.542).

local _, ns = ...
local QS = {}
ns.questShare = QS

local GAP = 4          -- seconds between two shares (each one is a popup for them)
local queue, queued = {}, {}
local offered = {}     -- [name] = { [questId] = true }: shared with them already

function QS.Enabled() return ns.db.quests.share ~= false end

-------------------------------------------------------------------------------
-- Who has what
-------------------------------------------------------------------------------

-- Flow players in your group and their quests: { [name] = { [id] = true } }.
local function known()
    local out = {}
    for name, prog in pairs(ns.partyHelp and ns.partyHelp.All() or {}) do
        out[name] = {}
        for id in pairs(prog) do out[name][id] = true end
    end
    return out
end

local function groupSize()
    if GetNumGroupMembers then return GetNumGroupMembers() or 0 end
    if GetNumPartyMembers then return (GetNumPartyMembers() or 0) + 1 end
    return 0
end

-- Should quest `id` be shared? Yes if a Flow player lacks it (and hasn't
-- been offered it), or, for a quest you just picked up, if someone in the
-- group isn't using Flow (they might want it too).
--   members: { [name] = { [id] = true } }, others: group members without Flow
--   canTake(name, id): false when they can't take it yet (level too low)
function QS.ShouldShare(id, members, others, offeredTo, justAccepted, canTake)
    for name, quests in pairs(members) do
        if not quests[id] and not (offeredTo[name] and offeredTo[name][id])
            and (not canTake or canTake(name, id)) then
            return true
        end
    end
    return justAccepted and others > 0 or false
end

-- Too low a level for it (Questie's required level vs theirs): don't offer.
function QS.CanTake(name, id)
    local level = UnitLevel and UnitLevel(name)
    local q = ns.quests:QuestieGet("GetQuest", id)
    local need = q and q.requiredLevel
    return not (need and level and level > 0 and need > level)
end

local function pushable(id)
    if C_QuestLog and C_QuestLog.IsPushableQuest then
        local ok, yes = pcall(C_QuestLog.IsPushableQuest, id)
        if ok then return yes == true end
    end
    return true   -- (older clients: the game says if it can't be shared)
end

-------------------------------------------------------------------------------
-- Sharing (one at a time)
-------------------------------------------------------------------------------

-- Share one quest from your log with the party, then put the quest log's
-- selection back where it was.
local function push(id)
    if C_QuestLog and C_QuestLog.SetSelectedQuest and QuestLogPushQuest then
        local prev = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
        C_QuestLog.SetSelectedQuest(id)
        QuestLogPushQuest()
        if prev and prev ~= id then C_QuestLog.SetSelectedQuest(prev) end
        return true
    elseif GetQuestLogIndexByID and SelectQuestLogEntry and QuestLogPushQuest then
        local index = GetQuestLogIndexByID(id)
        if not index or index == 0 then return false end
        local prev = GetQuestLogSelection and GetQuestLogSelection()
        SelectQuestLogEntry(index)
        QuestLogPushQuest()
        if prev and prev > 0 then SelectQuestLogEntry(prev) end
        return true
    end
    return false
end

local running = false
local function step()
    if #queue == 0 then running = false return end
    if InCombatLockdown() then C_Timer.After(2, step) return end
    local id = table.remove(queue, 1)
    local fresh = queued[id]   -- true: you just picked it up
    queued[id] = nil
    if QS.Enabled() and ns.party:InGroup() and ns.quests:InLog(id) and pushable(id) then
        local members = known()
        if QS.ShouldShare(id, members, math.max(0, groupSize() - 1 - QS.Count(members)), offered, fresh, QS.CanTake) then
            if push(id) then
                for name, quests in pairs(members) do
                    if not quests[id] then offered[name] = offered[name] or {}; offered[name][id] = true end
                end
                ns:Log("share", "shared quest " .. id .. " with the party")
            end
        end
    end
    C_Timer.After(GAP, step)
end

function QS.Count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end

-- fresh: a quest you just picked up (also offered to group members without Flow).
function QS.Queue(id, fresh)
    if not id then return end
    if queued[id] ~= nil then queued[id] = queued[id] or fresh and true or false return end
    queued[id] = fresh and true or false
    queue[#queue + 1] = id
    if not running then running = true; C_Timer.After(1, step) end
end

-- Your quests that the Flow players in the group don't have (and weren't
-- offered): queued to share. Called when their quest lists arrive.
function QS:ShareMissing()
    if not (QS.Enabled() and ns.party:InGroup()) then return end
    local members = known()
    for id in pairs(ns.quests:LogIds()) do
        if QS.ShouldShare(id, members, 0, offered, false, QS.CanTake) and pushable(id) then QS.Queue(id, false) end
    end
end

-- A quest you just picked up: share it (after a moment, so a quest someone
-- shared with you isn't shared straight back: their list says they have it).
ns:On("QUEST_ACCEPTED", function(a, b)
    if not (QS.Enabled() and ns.party and ns.party:InGroup()) then return end
    local id = tonumber(b) or tonumber(a)   -- (questLogIndex, questID) on older clients, (questID) on newer
    if id then C_Timer.After(3, function() QS.Queue(id, true) end) end
end)

-------------------------------------------------------------------------------
-- Accepting what your party shares
--
-- (0.35.950) Chosen, not everything. "I'm getting lots of quests and lots of zones, and it's just
-- getting very messy." The quest journal of 12 Dec showed why: in 21 minutes in a dungeon group Flow
-- took 13 quests "by Flow (a party member's)", levels 32 to 42, in five zones; one was a rival of a
-- quest already in the log and one was 8 levels above the player. Another Flow player's whole log had
-- been shared, quest by quest (QS:ShareMissing above), and every one was accepted.
--
-- Now a shared quest is taken when it fits you (QS.Fit): it's a pickup on your route; or Flow's quest
-- data has it, its level is yours (no more than QS.ABOVE above, QS.BELOW below), your log isn't nearly
-- full (LeanLog.lua), and it's a dungeon's quest or is done in a zone you've picked or the one
-- you're in. Anything else stays on its window for you to accept or decline, and one line in chat
-- says which were left and why. A rival of a quest you're on is never taken. "Accept everything my
-- party shares" (In a group, off) is the old behaviour. Without quest data nothing is known of a
-- quest, and it's taken as before.
-------------------------------------------------------------------------------
QS.ABOVE = 3     -- a shared quest this many levels above you is still taken (4 above: Flow Quest Log's "could drop")
QS.BELOW = 5     -- and this many below (Dungeons.lua's floor: further down isn't worth the slot)
-- (And a log that's nearly full keeps its free slots for your route's own quests: LeanLog.lua's number, LL.Nearly.)

function QS.AllOn() return ns.db.quests.shareAll == true end

-- Pure: does a shared quest fit you? o: { onRoute (a pickup step of your route), known (the quest data
-- has it), battleground, bgOn (battlegrounds are on your route), level, myLevel, free (log slots), max (its size),
-- dungeon (its name), zone (where it's done, nil: not known), zoneName, zoneOn (a zone you picked),
-- here (the zone you're in), fit (D.Fit's answer when a dungeon decides about its level: 26.52.43) } -> fits, why
function QS.Fit(o)
    o = o or {}
    if o.onRoute then return true, "a pickup on your route" end
    if o.known == false then return false, "Flow's quest data doesn't have it, so Flow couldn't lead you through it" end
    if o.battleground and not o.bgOn then return false, "a battleground's quest, and battlegrounds are off your route" end
    local d = (type(o.level) == "number" and type(o.myLevel) == "number") and (o.level - o.myLevel) or nil
    if o.fit and not o.fit.ok then return false, o.fit.why end
    if d and d > QS.ABOVE and not o.fit then return false, string.format("a level %d quest, and you're %d", o.level, o.myLevel) end
    if d and d < -QS.BELOW then return false, string.format("a level %d quest, well below you (%d)", o.level, o.myLevel) end
    if ns.leanLog.Nearly(o.free, o.max) then
        return false, string.format("only %d quest log slot(s) free: kept for your route's own quests", o.free)
    end
    if o.dungeon then return true, "for " .. tostring(o.dungeon) end
    if o.zone == nil then return false, "Flow can't tell where it's done" end
    if o.here then return true, "it's done where you are" end
    local name = tostring(o.zoneName or "a zone")
    if o.zoneOn then return true, "it's done in " .. name .. ", one of your zones" end
    return false, "it's done in " .. name .. ", which isn't one of your zones"
end

-- The facts for QS.Fit, from the quest data and your route; nil when nothing can be known (no quest
-- data, no quest number): then the quest is taken as before.
function QS.Facts(id)
    local Q, N = ns.quests, ns.nav
    local src = Q and Q.Source and Q:Source()
    if not (src and src.get and type(id) == "number" and id > 0) then return nil end
    local ok, q = pcall(src.get, id)
    q = ok and type(q) == "table" and q or nil
    local AT = ns.autoTurnIn
    local free, max = ns.leanLog.Slots()
    local o = { known = q ~= nil, myLevel = UnitLevel("player"), free = free, max = max,
                onRoute = AT and AT.PickupOnRoute and AT.PickupOnRoute(N and N.plan, id) or false }
    if not q then return o end
    local level = tonumber(q.level)
    o.level = level and level > 0 and level or nil
    o.dungeon = ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(id) or nil
    o.fit = ns.dungeons and ns.dungeons.Fit and ns.dungeons.Fit(id) or nil
    o.battleground = Q.IsBattleground and Q.IsBattleground(Q.QuestieGet and Q:QuestieGet("GetQuest", id) or nil, nil) or false
    o.bgOn = N and N.Includes and N:Includes("battlegrounds") or false
    local ZQ = ns.zoneQuests
    if ZQ and ZQ.Places and ZQ.UiOf then
        local okP, p = pcall(ZQ.Places, q)
        local area = okP and type(p) == "table" and (p.work or (p.start and p.start.area) or p.filed) or nil
        local zone = area and ZQ.UiOf(area) or nil
        o.zone, o.zoneName = zone, zone and ZQ.NameOf(zone) or nil
        o.zoneOn = zone ~= nil and N ~= nil and N.ZoneOn ~= nil and N.ZoneOn(zone) or false
        local pos = N and N.PlayerPos and N:PlayerPos()
        o.here = zone ~= nil and pos ~= nil and N.ZoneOf ~= nil and N.ZoneOf(pos.map) == zone or false
    end
    return o
end

local function fromParty(unit)
    return UnitExists(unit) and UnitIsPlayer(unit)
        and ((UnitInParty and UnitInParty(unit)) or (UnitInRaid and UnitInRaid(unit)))
end

-- (0.35.826) The same decision as every other offer (AutoTurnIn.lua, AT.Decide): so Ctrl or Shift held
-- leaves a shared quest to you too, as it does an NPC's. (Its window is a visit of its own: Visit.lua, 26.53.35. An NPC's
-- visit you do by hand has no say in it, nor it in theirs.) (0.35.950) pick: { all (Accept everything my
-- party shares), fit, why (QS.Fit's), rival (Rivals.lua's words), starts (StartsNow.lua's words) }; nil: taken as before.
--   -> take, verdict, why
function QS.TakeShared(enabled, party, held, free, pick)
    local AT = ns.autoTurnIn
    if not AT then return enabled and party and not held and (free == nil or free > 0) or false end
    pick = pick or {}
    local verdict, why = AT.Decide({ fromPlayer = true, party = party, shared = enabled, held = held, free = free,
                                     sharedAll = pick.all, fit = pick.fit, fitWhy = pick.why, rival = pick.rival, starts = pick.starts })
    return verdict == "accept", verdict, why
end

-- What was decided for each shared quest this session, for the diagnostics.
QS.seen = {}
function QS.Note(id, title, who, verdict, why)
    local s = QS.seen
    s[#s + 1] = { at = time(), id = id, title = title, who = who, verdict = verdict, why = why }
    if #s > 40 then table.remove(s, 1) end
end
function QS.Lines()
    local out = { string.format("shared quests: sharing %s; accept everything my party shares: %s; otherwise taken when it fits (level %d below to %d above yours, more than %d log slots free, a dungeon's or in your zones)",
        QS.Enabled() and "on" or "off", QS.AllOn() and "on" or "off", QS.BELOW, QS.ABOVE, (ns.leanLog.Numbers(select(2, ns.leanLog.Slots())))) }
    if #QS.seen == 0 then out[#out + 1] = "  none shared with you this session" end
    for _, e in ipairs(QS.seen) do
        out[#out + 1] = string.format("  %s %s [%s] from %s: %s (%s)", date("%H:%M:%S", e.at), tostring(e.title), tostring(e.id),
            tostring(e.who), tostring(e.verdict), tostring(e.why))
    end
    for _, l in ipairs(ns.escortParty.Lines()) do out[#out + 1] = l end
    return out
end

-- The quests left to you, said once: in one line, after the sharing has gone quiet (a whole log
-- shared is a quest every few seconds).
QS.LEFT_WAIT = 6
QS.left = {}
-- Pure: the line. list: { { title, why } }
function QS.LeftText(list)
    local parts = {}
    for i = 1, math.min(4, #list) do parts[#parts + 1] = string.format("%s (%s)", tostring(list[i].title), tostring(list[i].why)) end
    local more = #list - #parts
    return string.format("Flow left %d quest%s your party shared for you to decide: %s%s. Want one? Have it shared again and click Accept. \"Accept everything my party shares\" takes them all: right-click Flow Quest Log's title bar.",
        #list, #list == 1 and "" or "s", table.concat(parts, "; "), more > 0 and string.format(" and %d more", more) or "")
end
local leftTick = 0
function QS.Left(title, why)
    QS.left[#QS.left + 1] = { title = title, why = why }
    leftTick = leftTick + 1
    local mine = leftTick
    C_Timer.After(QS.LEFT_WAIT, function()
        if mine ~= leftTick or #QS.left == 0 then return end
        ns:Print(QS.LeftText(QS.left))
        QS.left = {}
    end)
end

ns:On("QUEST_DETAIL", function()
    if not fromParty("npc") then return end
    local AT = ns.autoTurnIn
    local held = AT and AT.Paused and AT.Paused() or false
    local title = GetTitleText and GetTitleText()
    local id = GetQuestID and GetQuestID()
    local who = ns.api.Safe(UnitName("npc"))
    local pick = { all = QS.AllOn() }
    if not pick.all then
        local okF, facts = pcall(QS.Facts, id)
        if okF and facts then pick.fit, pick.why = QS.Fit(facts) end
    end
    if type(id) == "number" and ns.rivals and ns.rivals.OfferWords then
        local okR, words = pcall(ns.rivals.OfferWords, id, title)
        pick.rival = okR and words or nil
    end
    -- (26.53.31) One that starts an escort or a fight at once waits for you, as an NPC's does: whether a shared one starts when
    -- it's accepted isn't known, and pressing Accept costs less than a group that wasn't ready.
    local kind, by = ns.startsNow.Now(id, title, GetObjectiveText and ns.api.Safe(GetObjectiveText()) or nil)
    pick.starts = kind and ns.startsNow.Why(kind, by) or nil
    local free = ns.quests.FreeSlots and ns.quests:FreeSlots()
    local take, verdict, why = QS.TakeShared(QS.Enabled(), true, held, free, pick)
    if held then   -- (yours by hand: the escort's line still shows, and what Flow would have done is noted)
        if kind then ns.startsNow.Page(id, title, kind) end
        if QS.TakeShared(QS.Enabled(), true, false, free, pick) then ns.visit.Left("accept " .. tostring(title)) end
    end
    QS.Note(id, title, who, verdict, why)
    if not take then
        -- Left on its window: yours to accept or decline. (Sharing off, Ctrl held, a full log: no line.)
        if verdict == "leave" or verdict == "rival" then
            ns:Log("share", "left a shared quest from " .. tostring(who) .. " to you: " .. tostring(title) .. " (" .. tostring(why) .. ")")
            QS.Left(title, why)
        elseif verdict == "hold" then
            ns:Log("share", "a shared quest from " .. tostring(who) .. " is yours to accept: " .. tostring(title) .. " (" .. tostring(why) .. ")")
            ns.startsNow.Hold(id, title, kind)
        end
        return
    end
    if AT and AT.byParty and id then AT.byParty[id] = true end   -- (0.35.828: the journal says who took it)
    ns:Log("share", "accepted a shared quest from " .. tostring(who) .. ": " .. tostring(title) .. " (" .. tostring(pick.why or why) .. ")")
    AcceptQuest()
end)

-- ("<name> has started ... Join?": EscortParty.lua.)

-------------------------------------------------------------------------------

-- A new group: forget who was offered what.
ns:On("GROUP_ROSTER_UPDATE", function()
    if ns.party and not ns.party:InGroup() then wipe(offered); wipe(queue); wipe(queued) end
end)

ns.commands.questshare = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then ns.db.quests.share = (arg == "on") end
    if arg == "all" or arg == "fit" then ns.db.quests.shareAll = (arg == "all") end
    ns:Print("quest sharing in a party (share yours, accept theirs): " .. (QS.Enabled() and "on" or "off")
        .. "; accepting " .. (QS.AllOn() and "everything shared" or "only what fits you")
        .. "  (/flow questshare on|off|all|fit)")
    if arg == "" then for _, l in ipairs(QS.Lines()) do print(l) end end
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "group", topic = "party", label = "Share quests with your party",
        note = "(share yours, accept theirs; /flow questshare)",
        tip = "In a group: a quest you pick up is shared when a party member doesn't have it, and Flow players get your quests they're missing, one every few seconds. Quests your party shares with you are accepted when they fit you (your level, your zones or a dungeon, room in your log; \"Accept everything my party shares\" takes them all). Each quest is offered to each person once.",
        get = QS.Enabled, set = function(on) ns.db.quests.share = on and true or false end }
    ns.settings:AddCheck{ group = "group", topic = "party", label = "Accept everything my party shares",
        note = "(off: only the quests that fit you)",
        tip = "Off: a quest your party shares is accepted when it's on your route, or it's about your level (up to 3 above, 5 below), your quest log keeps more than 10 slots free, "
            .. "and it's a dungeon's quest or is done in a zone you've picked or the one you're in. Any other stays on its window for you to accept or decline, and a line in chat says why. "
            .. "On: every quest your party shares is accepted while your log has room, as before 0.35.950. A quest that undoes one you're on is never taken. Not checked in game yet.",
        synonyms = { "shared quest", "share", "party quest", "quest log full", "auto accept" },
        get = function() return QS.AllOn() end,
        set = function(on) ns.db.quests.shareAll = on and true or false end }
end
