-------------------------------------------------------------------------------
-- Flow - Quests/EscortParty.lua
-- An escort starts and the whole group has it (26.53.35).
--
-- "One of the guys got all the way there and then he just didn't accept the quest. And so we need that to happen right
-- away." When someone accepts a quest that starts at once, the game asks the others in the party: "<name> has started
-- <quest>. Join?" Miss that and the run is done without the quest.
--
-- Asked: the answer is yes, at once and always (EP.Decide): in a fight, on a visit you do by hand, with Ctrl down. Until
-- 26.53.35 Flow first asked the game whether the name in the question is in your group. On Forever a character has a first
-- and a last name, which the game gives apart (UnitName) or together, so the name in the question may not be one that
-- check knows, and a no there left the question standing without a word. The game asks nobody outside the party, so a name
-- that can't be matched is no reason to say nothing. Two things still stop it: accepting your party's quests is off, and
-- a full quest log. There the question is left standing, a line says why, and Flow says yes the moment a slot is free.
-- Each question is kept with what Flow did and whether the quest came ("shared quests" in the diagnostics).
--
-- You start it: a few seconds later one line in chat, to you only, names who in the group isn't on it, where the game
-- tells add-ons (EP.OnQuest). Before that, the line over the quest window (StartsNow.lua) says what's known to keep someone
-- out: too far away, too low a level, or, from another Flow player's quest list, the quest before it not handed in.
-- What isn't known isn't said. Nothing is ever written to the party.
-------------------------------------------------------------------------------

local _, ns = ...
local EP = {}
ns.escortParty = EP

EP.CAME_WAIT = 4     -- seconds until the quest you said yes to must be in your log
EP.STAND = 90        -- seconds a question stands (SN.JOIN_WAIT's)
EP.COUNT_WAIT = 6    -- seconds after you started one until who isn't on it is said: they have the question to answer first
EP.asks = {}         -- { at, clock, title, id, who, how, hand, fight, did, came, why }: the last questions, for the diagnostics
EP.starts = {}       -- the last quests you started, the same
EP.KEEP = 10
EP.waiting = nil     -- the question left standing because your log is full

local function keep(list, r) list[#list + 1] = r; while #list > EP.KEEP do table.remove(list, 1) end end
local function safe(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return ns.api.Safe(v) end
end

-------------------------------------------------------------------------------
-- Names
-------------------------------------------------------------------------------
-- "First", "First Last", "First-Last-Normal-US": the parts, lower case.
local function parts(name)
    local out = {}
    for p in (type(name) == "string" and name:lower() or ""):gmatch("[^%s%-]+") do out[#out + 1] = p end
    return out
end
-- Pure: is `name` a member's? first, second: the two the game gives (a last name, elsewhere a realm; either may be nil).
-- -> "whole" (both parts), "first" (one of them has only a first name), nil
function EP.Same(name, first, second)
    local n, m = parts(name), parts(first)
    for _, p in ipairs(parts(second)) do m[#m + 1] = p end
    if not n[1] or n[1] ~= m[1] then return nil end
    if n[2] and m[2] then return n[2] == m[2] and "whole" or nil end
    return "first"
end
-- Your party (in a raid too: the game asks only your own group), the ones online.
function EP.Units()
    local out = {}
    for i = 1, 4 do
        local u = "party" .. i
        if UnitExists(u) then out[#out + 1] = u end
    end
    return out
end
function EP.NamesOf(unit)
    local ok, a, b = pcall(UnitName, unit)
    if not ok then return nil end
    return ns.api.Safe(a), ns.api.Safe(b)
end
-- The member a name means: unit, "whole" | "first"; or nil. members (tests): { { unit, first, second } }
function EP.UnitOf(name, members)
    if not members then
        members = {}
        local raid = IsInRaid and IsInRaid()
        for i = 1, raid and 40 or 4 do
            local u = (raid and "raid" or "party") .. i
            if UnitExists(u) then members[#members + 1] = { u, EP.NamesOf(u) } end
        end
    end
    local unit, n = nil, 0
    for _, m in ipairs(members) do
        local how = EP.Same(name, m[2], m[3])
        if how == "whole" then return m[1], how end
        if how then unit, n = m[1], n + 1 end
    end
    if n == 1 then return unit, "first" end   -- (two with one first name: which can't be told)
end

-------------------------------------------------------------------------------
-- "Join?"
-------------------------------------------------------------------------------
-- Pure: what to do. o: { api (this client can say yes), shared (accepting your party's quests is on), grouped, full }
-- -> "join" | "full" | "left", why
function EP.Decide(o)
    if not o.shared then return "left", "accepting your party's quests is off" end
    if not o.api then return "left", "this client can't answer it for you" end
    if not o.grouped then return "left", "you're in no group" end
    if o.full then return "full", "your quest log is full" end
    return "join"
end
-- Is your log full? The game's own count has the last word: a quest counted twice would leave the question standing.
function EP.Full()
    local free, max = ns.quests:FreeSlots()
    if free > 0 then return false end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        local ok, _, n = pcall(C_QuestLog.GetNumQuestLogEntries)
        n = ok and ns.api.Safe(n) or nil
        if type(n) == "number" and type(max) == "number" and n < max then return false end
    end
    return true
end
function EP.Yes() ConfirmAcceptQuest() end
local function hidePopup()
    if StaticPopup_Hide then pcall(StaticPopup_Hide, "QUEST_ACCEPT") end
end
local function said(r) return type(r.title) == "string" and r.title or "a quest that has started" end

local function join(r)
    r.did, r.saidAt = "said yes", GetTime()
    EP.Yes()
    hidePopup()
    C_Timer.After(0, hidePopup)   -- (the game's own window may come up after this)
    C_Timer.After(EP.CAME_WAIT, function() EP.Check(r) end)
end
-- A question came. -> what Flow did
function EP.Asked(name, title, id)
    local _, how = EP.UnitOf(name)
    local r = { at = GetTime(), clock = date("%H:%M:%S"), title = title, id = id,
                how = how and (how == "whole" and "a member's name" or "a member's first name") or (name and "a name Flow can't match to a member" or "no name given"),
                hand = ns.visit.Key() ~= nil or ns.visit.ByHand() ~= nil, fight = InCombatLockdown() and true or false }
    keep(EP.asks, r)
    local what, why = EP.Decide({ api = ConfirmAcceptQuest ~= nil, shared = ns.questShare.Enabled(), grouped = ns.party:InGroup() or IsInGroup and IsInGroup() or false, full = EP.Full() })
    r.why = why
    EP.waiting = nil
    if what == "join" then
        join(r)
        ns:Log("share", "\"Join?\" for " .. said(r) .. ": yes")
    elseif what == "full" then
        r.did, EP.waiting = "waits for a free slot", r
        ns:Print("Your quest log is full, so you can't join " .. said(r) .. ". Drop a quest and Flow joins it for you.")
    else
        r.did = "left to you"
        ns:Log("share", "\"Join?\" for " .. said(r) .. ": left to you (" .. why .. ")")
        if ns.questShare.Enabled() then ns:Print("Press Yes to join " .. said(r) .. ": " .. why .. ".") end
    end
    return what
end
-- Your log changed: a slot free for the question that's standing?
function EP.Room(now)
    local r = EP.waiting
    if not r then return end
    if (now or GetTime()) - r.at > EP.STAND then EP.waiting = nil return end
    if EP.Full() then return end
    EP.waiting = nil
    join(r)
    r.did, r.why = "said yes once a slot was free", nil
end
-- Pure: is the quest that came the one of question r?
function EP.IsIt(r, id, title)
    if r.id and id then return r.id == id end
    return r.title ~= nil and r.title == title
end
-- A quest came into your log. -> true when it's one you were asked to join (so you didn't start it)
function EP.Came(id, title, now)
    now = now or GetTime()
    local asked = false
    for _, r in ipairs(EP.asks) do   -- (every one it answers: the game may ask twice)
        if now - r.at <= EP.STAND and EP.IsIt(r, id, title) then
            r.came, asked = r.came or now - r.at, true
            if EP.waiting == r then EP.waiting = nil end
        end
    end
    return asked
end
-- A while after a yes: did the quest come? If not, one line says so, with the game's own reason when it gave one.
function EP.Check(r)
    if r.came then return end
    if r.id and ns.quests.IsOnQuest(r.id) then r.came = GetTime() - r.at return end
    r.missed = true
    ns:Print("Flow said yes to " .. said(r) .. ", but the quest didn't come" .. (r.game and (": " .. r.game) or ".") .. " Ask whoever started it to share it with you.")
end
-- The game's red line after a yes: kept when it's one of its quest refusals.
local refusals
function EP.GameSaid(msg, now)
    msg, now = ns.api.Safe(msg), now or GetTime()
    if type(msg) ~= "string" then return end
    local r = EP.asks[#EP.asks]
    if not (r and r.saidAt and not r.came and not r.game and now - r.saidAt <= EP.CAME_WAIT) then return end
    if not refusals then
        refusals = {}
        for k, v in pairs(_G) do if type(k) == "string" and k:find("^ERR_QUEST_") and type(v) == "string" then refusals[v] = true end end
    end
    if refusals[msg] then r.game = msg end
end

-------------------------------------------------------------------------------
-- You start one: who isn't on it
-------------------------------------------------------------------------------
-- Is a unit on a quest, by the game? true, false, or nil (it can't be asked, or it hides it). The two ways of asking differ
-- by client, so the answer is believed only from a way that knows you're on it yourself.
function EP.Ways()
    local C = C_QuestLog or {}
    return {
        { "C_QuestLog.IsUnitOnQuest", C.IsUnitOnQuest and function(u, id) return safe(C.IsUnitOnQuest, u, id) end },
        { "IsUnitOnQuestByQuestID", IsUnitOnQuestByQuestID and function(u, id) return safe(IsUnitOnQuestByQuestID, id, u) end },
    }
end
local function yes(v) return v == true or v == 1 end
-- -> the way that works for this quest, its name
function EP.Way(id, ways)
    for _, w in ipairs(ways or EP.Ways()) do
        if w[2] and yes(w[2]("player", id)) then return w[2], w[1] end
    end
end
-- A Flow player's quest list, for a member's two names: { [quest] = ... } or nil (none, or two that could be theirs).
function EP.ListOf(first, second, all)
    local list, n = nil, 0
    for name, prog in pairs(all or (ns.partyHelp and ns.partyHelp.All()) or {}) do
        local how = EP.Same(name, first, second)
        if how == "whole" then return prog end
        if how then list, n = prog, n + 1 end
    end
    if n == 1 then return list end
end
-- Pure: who isn't on it. members: { { name, online, on (true/false/nil by the game), has (their Flow list has it) } }
-- -> names, how many couldn't be told
function EP.NotOn(members)
    local out, unknown = {}, 0
    for _, m in ipairs(members) do
        if m.online ~= false and not m.has then
            if m.on == nil then unknown = unknown + 1
            elseif not yes(m.on) then out[#out + 1] = m.name end
        end
    end
    return out, unknown
end
-- Pure: the line, or nil.
function EP.NotOnWords(title, names)
    if #names == 0 then return nil end
    return string.format("%s has started. Not on it: %s.", tostring(title or "The quest"), table.concat(names, ", "))
end
function EP.Count(id, title)
    local way, by = EP.Way(id)
    local list = {}
    for _, u in ipairs(EP.Units()) do
        local prog = EP.ListOf(EP.NamesOf(u))
        local on
        if way then on = yes(way(u, id)) end
        list[#list + 1] = { name = EP.NamesOf(u) or "someone", online = safe(UnitIsConnected, u) ~= false, on = on, has = prog ~= nil and prog[id] ~= nil }
    end
    local names, unknown = EP.NotOn(list)
    keep(EP.starts, { clock = date("%H:%M:%S"), id = id, title = title, by = by, n = #list, missing = #names, unknown = unknown })
    local words = EP.NotOnWords(title, names)
    if words then ns:Print(words) end
    return words
end
-- You took a quest. title, kind: what it's called, whether it starts at once (StartsNow.lua).
function EP.Started(id, title, kind)
    if not kind or not ns.party:InGroup() or ns.visit.With("player") or ns.autoTurnIn.byParty[id] then return false end   -- (one shared with you: you didn't start it)
    C_Timer.After(EP.COUNT_WAIT, function() if ns.quests.IsOnQuest(id) then EP.Count(id, title) end end)
    return true
end

-------------------------------------------------------------------------------
-- Before it starts: who can't be asked or can't take it, as far as Flow knows
-------------------------------------------------------------------------------
-- The one quest that must come first, where there's no other way to it: its number, or nil. (Several that would each do:
-- which one a member did can't be told.)
function EP.Before(raw)
    if type(raw) ~= "table" then return {} end
    local group, single = raw.preQuestGroup, raw.preQuestSingle
    if type(group) == "table" and #group > 0 then return group end
    if type(single) == "table" and #single == 1 then return single end
    return {}
end
-- Pure: members: { { name, visible (false: too far), level, list (a Flow player's quests) } }; raw: the quest data's; nameOf(id)
-- -> the words, or nil
function EP.HoldWords(members, raw, nameOf)
    local far, low, order, lacks = {}, {}, {}, {}
    local need = type(raw) == "table" and tonumber(raw.requiredLevel) or 0
    for _, m in ipairs(members) do
        if m.visible == false then far[#far + 1] = m.name end
        if type(m.level) == "number" and m.level > 0 and need > m.level then low[#low + 1] = m.name end
        for _, pre in ipairs(m.list and EP.Before(raw) or {}) do
            if m.list[pre] then
                if not lacks[pre] then lacks[pre] = {}; order[#order + 1] = pre end
                table.insert(lacks[pre], m.name)
            end
        end
    end
    local out = {}
    if #far > 0 then out[#out + 1] = "Too far away to join: " .. table.concat(far, ", ") .. "." end
    for _, pre in ipairs(order) do out[#out + 1] = string.format("Still has %s to hand in: %s.", tostring(nameOf(pre) or "the quest before it"), table.concat(lacks[pre], ", ")) end
    if #low > 0 then out[#out + 1] = string.format("Below level %d: %s.", need, table.concat(low, ", ")) end
    return #out > 0 and table.concat(out, " ") or nil
end
function EP.HoldLine(id)
    local list = {}
    for _, u in ipairs(EP.Units()) do
        if safe(UnitIsConnected, u) ~= false then
            local seen
            if UnitIsVisible then seen = safe(UnitIsVisible, u) end
            list[#list + 1] = { name = EP.NamesOf(u) or "someone", visible = seen, level = safe(UnitLevel, u), list = EP.ListOf(EP.NamesOf(u)) }
        end
    end
    if #list == 0 then return nil end
    return EP.HoldWords(list, id and ns.quests:QuestieGet("GetQuest", id) or nil, function(q)
        local raw = ns.quests:QuestieGet("GetQuest", q)
        return raw and raw.name
    end)
end

-------------------------------------------------------------------------------
-- For the diagnostics ("shared quests")
-------------------------------------------------------------------------------
function EP.Lines()
    local out, ways = {}, {}
    for _, w in ipairs(EP.Ways()) do if w[2] then ways[#ways + 1] = w[1] end end
    out[1] = "a party member's \"Join?\": answered yes at once, whatever else you're doing; who is on a quest can be asked by "
        .. (#ways > 0 and table.concat(ways, ", ") or "nothing on this client")
    if #EP.asks == 0 then out[#out + 1] = "  no \"Join?\" this session" end
    for _, r in ipairs(EP.asks) do
        out[#out + 1] = string.format("  %s Join? %s [%s], %s%s%s: %s%s, %s", r.clock, tostring(r.title or "name hidden"), tostring(r.id or "no number"), r.how,
            r.hand and ", by hand" or "", r.fight and ", in a fight" or "", tostring(r.did), r.why and (" (" .. r.why .. ")") or "",
            r.came and string.format("the quest came after %.1f s", r.came) or (r.missed and "the quest didn't come" .. (r.game and (": " .. r.game) or "") or "the quest hasn't come"))
    end
    for _, r in ipairs(EP.starts) do
        out[#out + 1] = string.format("  %s you started %s [%d]: %d with you, %d not on it, %d can't be told (asked by %s)", r.clock, tostring(r.title), r.id, r.n, r.missing, r.unknown,
            r.by or "nothing that knows you're on it")
    end
    return out
end

ns:On("QUEST_ACCEPT_CONFIRM", function(name, title, id)
    id = ns.api.Safe(id)
    EP.Asked(ns.api.Safe(name), ns.api.Safe(title), type(id) == "number" and id > 0 and id or nil)
end)
ns:On("QUEST_LOG_UPDATE", function() if EP.waiting then EP.Room() end end)
ns:On("QUEST_REMOVED", function() if EP.waiting then C_Timer.After(0.3, function() EP.Room() end) end end)
ns:On("UI_ERROR_MESSAGE", function(a, b) EP.GameSaid(b or a) end)
ns:On("QUEST_ACCEPTED", function(a, b)
    local id = tonumber(b) or tonumber(a)   -- (questLogIndex, questID) on older clients, (questID) on newer
    if not id or not (#EP.asks > 0 or ns.party:InGroup()) then return end
    local raw = ns.quests:QuestieGet("GetQuest", id)
    local title = C_QuestLog and safe(C_QuestLog.GetTitleForQuestID, id) or (raw and raw.name)
    if EP.Came(id, title) then return end
    EP.Started(id, title, ns.startsNow.Kind(id, title))
end)

ns:Register("testAside", "escort in a party", { of = function() return EP end, none = { "waiting" }, empty = { "asks", "starts" } })
