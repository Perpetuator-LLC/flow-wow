-------------------------------------------------------------------------------
-- Flow - Quests/OffRoute.lua
-- Quests offered beside you that aren't steps: which, and why (26.52.17).
--
-- "I got up here and there's at least 5 quests that were never told to me to do ... let me know if you see
-- those and why it's not telling me to pick those up."
--
-- Nothing Flow kept could answer that: the log said "left to you (not on Flow's route)" for the quests
-- opened, with no reason, and nothing at all for the ones that weren't. Now:
--   * Each quest an NPC offers you that isn't a step is kept (per character, the last OR.KEEP): its number,
--     name, level, who offers it and where, and Flow's reason, one of OR.Reason's. In the diagnostics
--     ("--- offered, not a step"), with the quests of the quest data whose giver is near you now.
--   * When you open one, one line says why and what changes it: once a quest, and never for what you chose
--     yourself (hidden, professions mode, a custom route, a zone you said no to).
--   * A quest Flow has no reason for goes on the problems list: that one should have been a step.
-------------------------------------------------------------------------------

local _, ns = ...
local OR = {}
ns.offRoute = OR

OR.KEEP = 40         -- quests kept
OR.NEAR = 200        -- yards: a giver this near you is beside you (the diagnostics)
OR.WAIT = 6          -- seconds the route may take to catch up before it's judged
OR.POLL = 0.25

-------------------------------------------------------------------------------
-- Pure: why a quest isn't a step
-------------------------------------------------------------------------------
-- f = { step (it is one), profs, custom, hidden, held (words), lean (words: it waits, LeanLog.lua), repeatable, logFull, level, myLevel, above,
--       fit (D.Fit's answer when a dungeon decides about its level), why (Q:WhyNot's code), whyText,
--       unpicked (D:Unpicked's answer: for a dungeon that isn't one of your runs), known (in the quest data), giver (its place is known), run (a dungeon run it's part of), handOver, floor, lowOn, newOn, zoneOn, zoneName, declined, cityQuest,
--       scanning, looked (its zone was looked through), after (the name of the lead-in it waits for, and afterWhy: LeadIns.lua), missed (Flow has it
--       among the quests to pick up), doable (false: Questie says no) }
-- -> nil (a step), or { code, words, how (what changes it), quiet (your own choice, or said elsewhere),
--    once (said once a session, not once a quest) }
function OR.Reason(f)
    if f.step then return nil end
    local function r(code, words, how, more)
        local out = { code = code, words = words, how = how }
        for k, v in pairs(more or {}) do out[k] = v end
        return out
    end
    local yours = { quiet = true }
    if f.profs then return r("professions", "professions mode is on: quests wait", nil, yours) end
    if f.hidden then return r("hidden", "you took it off the route", nil, yours) end
    if f.mode then return r("mode", tostring(f.mode), nil, yours) end   -- (26.52.51: Flow Plan)
    if f.custom then return r("custom", "you're on a custom route", nil, yours) end
    if f.held then return r("held", tostring(f.held)) end
    if f.lean then return r("lean", f.lean, nil, { quiet = true }) end   -- (LeanLog.lua: the quest window says it)
    if f.repeatable then return r("repeatable", "a repeatable hand-in: those are yours to take", nil, yours) end
    if f.logFull then return r("full", "your quest log is full") end
    if f.unpicked then   -- (26.52.44: the dungeon isn't one of your runs: that's why, not its level; said below)
    elseif f.fit then   -- (26.52.43: a dungeon's quest goes by the dungeon's levels, not Quest levels)
        if not f.fit.ok then return r("dungeon", f.fit.why) end
    elseif type(f.level) == "number" and type(f.myLevel) == "number" and type(f.above) == "number" and f.level - f.myLevel > f.above then
        return r("level", string.format("it's %d above your level, and Flow takes up to %d", f.level - f.myLevel, f.above), "Flow menu, Quest levels")
    end
    if not f.known then
        return r("unknown", "Flow's quest data doesn't have it (a new WoW: Forever quest?)")
    end
    -- (It's offered, yet the quest data says you can't take it: the data is wrong, or it isn't this one.)
    if f.why then return r("data:" .. tostring(f.why), "Flow's quest data says " .. tostring(f.whyText or f.why)) end
    if f.unpicked then
        if f.unpicked.reading then return r("looking", "Flow is still looking through the quest data", nil, yours) end
        local high = f.fit and not f.fit.ok   -- (picking it wouldn't bring the quest yet)
        return r("unpicked", f.unpicked.words, not high and "Flow Router, Dungeons" or nil)
    end
    if not f.giver then return r("place", "Flow's quest data doesn't say where its giver stands") end
    if f.run then return r("run", "it's part of your run of " .. tostring(f.run)) end
    if f.handOver then return r("handover", "another quest of yours takes you to it", nil, yours) end
    -- (26.52.84: Warsong Gulch's and Arathi Basin's quests were offered at a Horde Warbringer and Flow had no reason.)
    if f.bgOff then
        return r("battleground", "it's a battleground's quest, and those are off your route", "Flow Router, Route includes, Battlegrounds", { once = true })
    end
    if f.newOn == false and not f.lowOn then return r("new", "New quests is off", nil, yours) end
    if type(f.level) == "number" and f.floor and f.level < f.floor and not f.lowOn then
        return r("low", "it's a low-level quest for you", "Flow Router, Route includes, Low-level quests", { once = true })
    end
    if f.newOn == false and type(f.level) == "number" and f.floor and f.level >= f.floor then
        return r("new", "New quests is off", nil, yours)
    end
    local zone = tostring(f.zoneName or "its zone")
    if f.zoneOn == false then
        return r("zone", zone .. " isn't one of your zones", f.zoneName and ("/flow zones on " .. zone) or "Flow Router, Zones", { quiet = f.declined and true or nil })
    end
    if f.cityQuest then
        return r("city", "in a city Flow brings in your class's quests, and those that lead into your zones", nil, { once = true })
    end
    if f.scanning then return r("looking", "Flow is still looking through the quest data", nil, yours) end
    if f.looked == false then return r("zoneNotLooked", "Flow hasn't looked through " .. zone .. "'s quests") end
    if f.after then return r("after", "it comes after " .. tostring(f.after) .. ", which you can do first" .. (f.afterWhy and (": " .. f.afterWhy) or "")) end
    if f.doable == false then return r("questie", "Questie says you can't take it yet") end
    return r("cause", "Flow can't say why", nil, { quiet = true, bug = true })
end

-- Pure: a reason in words, with what changes it.
function OR.Words(reason)
    if type(reason) ~= "table" then return nil end
    return reason.words .. (reason.how and (" (" .. reason.how .. ")") or "")
end

-- Pure: the line to say when you open a quest, or nil. said: { [id] = true, [code] = true } already said;
-- plan: the route (its first step is named when the quest is too high and Flow's step is another).
function OR.Say(id, title, level, reason, said, plan)
    if type(reason) ~= "table" or reason.quiet or not title then return nil end
    if said and (said[id] or (reason.once and said[reason.code])) then return nil end
    local AT = ns.autoTurnIn
    local name = tostring(title) .. (type(level) == "number" and level > 0 and string.format(" (level %d)", level) or "")
    return AT and AT.WrongWords(name, id, OR.Words(reason), (reason.code == "level" or reason.code == "dungeon") and plan or nil) or nil
end

-- Pure: keeps one offer, newest last. list: the saved list; e: { id, t, lv, npc, zone, map, x, y, code, words, at }.
function OR.Keep(list, e, max)
    for i = #list, 1, -1 do
        if list[i].id == e.id then e.n = (list[i].n or 1) + 1; table.remove(list, i) end
    end
    list[#list + 1] = e
    while #list > (max or OR.KEEP) do table.remove(list, 1) end
    return list
end

function OR.Line(e)
    return string.format("%s %s (level %s) from %s%s: [%s] %s%s%s", tostring(e.id), tostring(e.t), tostring(e.lv or "?"), tostring(e.npc or "?"),
        e.x and string.format(" at %s %.1f, %.1f", tostring(e.zone or e.map), e.x * 100, e.y * 100) or "", tostring(e.code), tostring(e.words),
        (e.n or 1) > 1 and string.format(", seen %d times", e.n) or "", e.at and date and (", " .. date("%m-%d %H:%M", e.at)) or "")
end

-------------------------------------------------------------------------------
-- The game's facts
-------------------------------------------------------------------------------
local function hasKey(list, key)
    for _, g in ipairs(list or {}) do if g.key == key then return g end end
    return nil
end

-- What OR.Reason asks, for quest id. offer: { level, title, rep } as the game gives them (nil: the quest data's).
function OR.Facts(id, offer)
    offer = offer or {}
    local N, Q = ns.nav, ns.quests
    local key = "pickup:" .. id
    local level = ns.api.Safe(UnitLevel("player")) or 0
    local f = { myLevel = level, above = Q.Above(), floor = level - (N.LOW_QUEST_BELOW or 4) }
    f.step = (hasKey(N:Goals(), key) or hasKey(N.alongGoals, key)) and true or false
    if f.step then return f end
    f.fit = ns.dungeons and ns.dungeons.Fit and ns.dungeons.Fit(id) or nil
    f.unpicked = ns.dungeons and ns.dungeons.Unpicked and ns.dungeons:Unpicked(id) or nil
    f.profs = ns.profFocus and ns.profFocus.On() or false
    f.custom = ns.focus and ns.focus.Active and ns.focus.Active() or false
    f.mode = ns.routeMode.Ask("refuses", id)
    f.hidden = (hasKey(N.hiddenGoals, key) or (ns.db.nav.hidden and ns.db.nav.hidden[key])) and true or false
    local held = hasKey(N.blockedGoals, key)
    f.held = held and not held.leanHeld and (held.blockedBy or "it waits") or nil
    f.lean = held and held.leanHeld and held.blockedBy or nil
    f.logFull = Q:FreeSlots() == 0
    f.newOn, f.lowOn = N:Includes("newQuests") and true or false, N:Includes("lowQuests") and true or false
    f.scanning = Q:MissedScanning()
    local src = Q:Source()
    local ok, q = pcall(function() return src and src.get(id) end)
    q = ok and type(q) == "table" and q or nil
    f.known = q ~= nil
    f.level = tonumber(offer.level) or (q and tonumber(q.level)) or nil
    f.repeatable = offer.rep or (ns.repeatables and q and ns.repeatables.Is(q.raw)) or false
    local here = N:PlayerPos()
    local zone = here and N.ZoneOf(here.map)
    if q then
        local okW, why, arg = pcall(Q.WhyNot, Q, q.raw or {})
        if okW and why then
            f.why = why
            f.whyText = Q.WhyText(why, arg, level, function(i) local raw = Q:QuestieGet("GetQuest", i) return raw and raw.name end)
        end
        f.giver = q.starter and q.starter.spawns and true or false
        f.bgOff = not N:Includes("battlegrounds") and Q.GoalIsBattleground({ key = "pickup:" .. id }) or false
        if q.starter and q.starter.zoneId and ns.zoneQuests then zone = ns.zoneQuests.UiOf(q.starter.zoneId) or zone end
        f.run = ns.dungeons and ns.dungeons:Claims(id) and (ns.dungeons.Of(id) or "dungeon") or nil
        f.handOver = Q.handOver and Q.handOver[id] and true or false
        if Q.scanZones then f.looked = Q.InPickupZone(q, Q.scanZones) end
        local lead = ns.leadIns and ns.leadIns.Hold(id)   -- (the one answer about a lead-in: LeadIns.lua)
        if lead then f.after, f.afterWhy = lead.name, lead.words end
        if src.doable then
            local okD, doable = pcall(src.doable, id, q.raw)
            if okD then f.doable = doable end
        end
    end
    f.zoneOn = not zone or N.ZoneOn(zone)
    f.zoneName = zone and N.ZoneNameOf(zone) or nil
    f.declined = zone and ns.zoneNotice and ns.zoneNotice.Declined(zone) or false
    f.cityQuest = zone and N.IsCity(zone) or false
    return f
end
-- Why quest id isn't a step now, or nil when it is (or can't be told).
function OR.Why(id, offer)
    if type(id) ~= "number" or id <= 0 or not (ns.nav and ns.quests) then return nil end
    local ok, f = pcall(OR.Facts, id, offer)
    if not ok then ns:Log("quests", "off route: " .. tostring(f)) return nil end
    return OR.Reason(f), f
end

-------------------------------------------------------------------------------
-- At an NPC
-------------------------------------------------------------------------------
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.offRoute = saved.quests.offRoute or {}
    saved.quests.offRouteSaid = saved.quests.offRouteSaid or {}
end)
ns:PerCharacter("quests.offRoute")
ns:PerCharacter("quests.offRouteSaid")

local saidNow = {}   -- reasons said once a session
-- One look at what the NPC offers, once the route has caught up. npc: who; list: { { id, title, level, rep } };
-- opened: the quest whose page is up (nil: a list).
function OR.Look(list, npc, opened)
    local N = ns.nav
    local here = N and N.PlayerPos and N:PlayerPos()
    for _, o in ipairs(list or {}) do
        if type(o.id) == "number" and not ns.quests:InLog(o.id) and not ns.quests:IsCompleted(o.id) then
            local reason, f = OR.Why(o.id, o)
            if reason then
                local level = f and f.level or o.level
                OR.Keep(ns.db.quests.offRoute, { id = o.id, t = o.title, lv = level, npc = npc, at = time(), code = reason.code, words = OR.Words(reason),
                    zone = here and N.ZoneNameOf(N.ZoneOf(here.map)) or nil, map = here and here.map, x = here and here.x, y = here and here.y })
                ns:Log("quests", string.format("offered, not a step: %s (%d): %s", tostring(o.title), o.id, OR.Words(reason)))
                if reason.bug and ns.problems then
                    ns.problems.Note("route", "offers", "an NPC offered a quest that isn't a step, and Flow has no reason for it (see \"offered, not a step\")")
                end
                if opened == o.id then
                    local said = setmetatable({}, { __index = function(_, k) return ns.db.quests.offRouteSaid[k] or saidNow[k] end })
                    local line = OR.Say(o.id, o.title, level, reason, said, N and N.plan)
                    if line then
                        ns.db.quests.offRouteSaid[o.id] = true
                        if reason.once then saidNow[reason.code] = true end
                        ns:Print(line)
                    end
                end
            end
        end
    end
end

-- The route reads the game a moment after a quest changes hands, and the quests to pick up are looked
-- through over some frames: an offer is judged when both have caught up, or after OR.WAIT seconds.
local turn = {}   -- (by event: a quest opened from a list doesn't stop the list being judged)
local function onOffer(event)
    local AT, NQ = ns.autoTurnIn, ns.newQuests
    if not (AT and NQ and ns.quests) then return end
    if not UnitExists("npc") or UnitIsPlayer("npc") then return end   -- (an item's quest, or another player's)
    local list = NQ.OnOffer(event)
    if #list == 0 then return end
    local name = ns.api.Safe(UnitName("npc"))
    name = type(name) == "string" and name or nil
    local opened = event == "QUEST_DETAIL" and list[1].id or nil
    turn[event] = (turn[event] or 0) + 1
    local mine, start = turn[event], GetTime()
    local function look()
        if mine ~= turn[event] then return end   -- (another came up: it's judged instead)
        local behind = AT.RouteBehind(AT.changedAt, AT.RouteReadAt()) or ns.quests:MissedScanning()
        if behind and GetTime() - start < OR.WAIT then C_Timer.After(OR.POLL, look) return end
        -- (Closed or accepted meanwhile: kept all the same, nothing said.)
        pcall(OR.Look, list, name, opened and AT.StillUp("detail", opened) and opened or nil)
    end
    C_Timer.After(OR.POLL, look)
end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_DETAIL" }) do ns:On(ev, function() onOffer(ev) end) end

-- The quests to pick up whose giver is beside you now and that aren't steps: { offer entries }.
function OR.Beside()
    local N, Q = ns.nav, ns.quests
    local p = N and N.PlayerPos and N:PlayerPos()
    local out = {}
    if not (p and p.wx and Q and Q.SpawnPoints) then return out end
    for _, q in ipairs(Q:Missed() or {}) do
        local near
        for _, pt in ipairs(q.starter and q.starter.spawns and Q.SpawnPoints(q.starter.spawns) or {}) do
            local cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y)
            if wx and cont == p.cont and ns.api.Dist(p.wx, p.wy, wx, wy) <= OR.NEAR then near = pt break end
        end
        local reason = near and OR.Why(q.id)
        if reason then
            out[#out + 1] = { id = q.id, t = q.name, lv = q.level, npc = q.starter.name, map = near.map, x = near.x, y = near.y,
                zone = N.ZoneNameOf(N.ZoneOf(near.map)), code = reason.code, words = OR.Words(reason) }
        end
    end
    return out
end

-- The diagnostics' lines (Diag.lua, "--- offered, not a step").
function OR.Lines()
    local list = ns.db and ns.db.quests and ns.db.quests.offRoute or {}
    local out = { string.format("Flow: quests NPCs offered you that weren't steps: %d kept", #list) }
    for i = #list, 1, -1 do out[#out + 1] = "  " .. OR.Line(list[i]) end
    local ok, beside = pcall(OR.Beside)
    out[#out + 1] = ok and string.format("  givers within %d yd of you now whose quest isn't a step: %d", OR.NEAR, #beside) or ("  givers near you: " .. tostring(beside))
    for _, e in ipairs(ok and beside or {}) do out[#out + 1] = "    " .. OR.Line(e) end
    return out
end
