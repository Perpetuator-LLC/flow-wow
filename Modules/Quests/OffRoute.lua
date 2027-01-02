-------------------------------------------------------------------------------
-- Flow - Quests/OffRoute.lua
-- The quest on your screen: is it one for your route, and if not, why (26.52.17; the judge: 26.53.69).
--
-- "I got up here and there's at least 5 quests that were never told to me to do ... let me know if you see
-- those and why it's not telling me to pick those up."
--
-- Nothing Flow kept could answer that: the log said "left to you (not on Flow's route)" for the quests
-- opened, with no reason, and nothing at all for the ones that weren't. Now:
--   * Each quest an NPC offers you that isn't a step is kept (per character, the last OR.KEEP): its number,
--     name, level, who offers it and where, and Flow's reason, one of OR.Reason's. In the diagnostics
--     ("--- offered, not a step"), with the quests of the quest data whose giver is near you now.
--   * The line over Flow's bar on the quest window says why and what changes it (AutoTurnIn.lua, AT.LeftLine). With the
--     bar off, one line in chat does: once a quest, and never for what you chose yourself (hidden, professions mode, a
--     custom route, a zone you said no to).
--
-- 26.53.69: "mainly I want to know why isn't it accepting this quest ... it doesn't show any reason ... I even did that
-- already once, left him and came back, and it still didn't accept it. But now the second time, it did." Flow took a quest
-- only once the route had it as a step, and the route hears of a quest a hand-in opens seconds later (all the quest data is
-- looked through, over frames, then the steps are gathered, then planned). Until then there was no step, and no reason
-- either. Now the quest is asked about by itself, at once (OR.Judge), by the rules the route makes its steps with: the
-- look's own (Q.PickUp), the pickups' (PickupRules' wants) and what the route leaves out. No reason against it: it's one of
-- the route's, whether the route knows yet or not. One the route has read and still doesn't have goes on the problems
-- list (OR.Gap): there the two disagree.
-------------------------------------------------------------------------------

local _, ns = ...
local OR = {}
ns.offRoute = OR

OR.KEEP = 40         -- quests kept
OR.NEAR = 200        -- yards: a giver this near you is beside you (the diagnostics)
OR.WAIT = 6          -- seconds the quest data may take to be read before it's judged
OR.POLL = 0.25

-------------------------------------------------------------------------------
-- Pure: why a quest isn't a step
-------------------------------------------------------------------------------
-- f = { step (it is one), here (an NPC has it on their window for you now), reading (the quest data isn't read yet), profs, custom, party,
--       mode (a route mode's own words, and modeCode: "low" when it's your Low-level quests tick), runOnly, hidden, key, held (words), lean (words: it waits, LeanLog.lua), repeatable, logFull, level, myLevel, above,
--       chosen (you picked it by name, or its quest line), class (your class's, for a spell),
--       fit (D.Fit's answer when a dungeon decides about its level), why (Q:WhyNot's code), whyText,
--       unpicked (D:Unpicked's answer: for a dungeon that isn't one of your runs), known (in the quest data), object (an object
--       starts it), giver (its place is known), run (a dungeon run it's part of), handOver, floor, chain (the next part of one you're
--       doing), lowOn, newOn, zoneOn, zone, zoneName, declined, cityQuest,
--       looked (its zone was looked through), after (the name of the lead-in it waits for, and afterWhy: LeadIns.lua),
--       doable (false: Questie says no), rule (why the pickups' own rules say no) }
-- -> nil (a step, or one that will be), or { code, words, how (what changes it), fix (what a click can change: OR.Fix),
--    quiet (your own choice, or said elsewhere), once (said once a session, not once a quest) }
OR.LOOKING = "Flow is still working out your route"
function OR.Reason(f)
    if f.step then return nil end
    local function r(code, words, how, more)
        local out = { code = code, words = words, how = how }
        for k, v in pairs(more or {}) do out[k] = v end
        return out
    end
    local yours = { quiet = true }
    local function tick(kind) return { kind = kind } end
    if f.profs then return r("professions", "professions mode is on, and quests wait", nil, yours) end
    if f.hidden then return r("hidden", "you skipped it", nil, { quiet = true, fix = f.key and { unhide = f.key } or nil }) end
    if f.forNow then return r("fornow", f.forNow, nil, yours) end   -- (ForNow.lua)
    -- (26.53.306: "a low-level quest" named no tick, and in Auto it said "nothing needs it", with the tick on too.)
    local function low() return r("low", ns.focusMode.LOW_OFF, "Flow Router, Route includes", { once = true, fix = tick("lowQuests") }) end
    if f.mode then   -- (26.52.51: Auto)
        if f.modeCode == "low" then return low() end
        return r("mode", tostring(f.mode), nil, yours)
    end
    if f.custom then return r("custom", "you're on a custom route", "clear it in the Flow Router", yours) end
    if f.runOnly then return r("runOnly", "your route is only your dungeon run", "Flow Router, Dungeons", yours) end
    if f.party then return r("party", "your party's route is only the quests you already have", nil, yours) end
    if f.held then return r("held", tostring(f.held)) end
    if f.repeatable then return r("repeatable", "a repeatable hand-in, which can use up what you carry", nil, yours) end
    if f.logFull then return r("full", "your quest log is full") end
    if f.reading then return r("looking", OR.LOOKING, nil, yours) end
    if f.unpicked or f.chosen or f.class then   -- (26.52.44: the dungeon isn't one of your runs: that's why, not its level; said below)
    elseif f.fit then   -- (26.52.43: a dungeon's quest goes by the dungeon's levels, not Quest levels)
        if not f.fit.ok then return r("dungeon", f.fit.why) end
    elseif type(f.level) == "number" and type(f.myLevel) == "number" and type(f.above) == "number" and f.level - f.myLevel > f.above then
        local over = f.level - f.myLevel
        return r("level", string.format("%d level%s above yours (Flow takes up to %d above)", over, over == 1 and "" or "s", f.above), "Flow menu, Quest levels")
    end
    -- (26.53.69: an NPC here offers one the quest data doesn't have: a step all the same, NewQuests.lua.)
    if not f.known and not f.here then
        return r("unknown", "Flow's quest data doesn't have it (a new WoW: Forever quest?)")
    end
    if f.why then return r("data:" .. tostring(f.why), "Flow's quest data says " .. tostring(f.whyText or f.why)) end
    if f.unpicked then
        if f.unpicked.reading then return r("looking", OR.LOOKING, nil, yours) end
        local high = f.fit and not f.fit.ok   -- (picking it wouldn't bring the quest yet)
        return r("unpicked", f.unpicked.words, not high and "Flow Router, Dungeons" or nil)
    end
    if f.object then return r("object", "it starts from an object, and Flow leaves those to you") end
    if not (f.giver or f.here) then return r("place", "Flow's quest data doesn't say where its giver stands") end
    local function yes() return f.lean and r("lean", f.lean, nil, { quiet = true }) or nil end   -- (LeanLog.lua: the quest window says it)
    -- (A step already, under another source's name: what an NPC here offers for it is taken.)
    if f.run and not f.here then return r("run", "it's part of your run of " .. tostring(f.run)) end
    if f.handOver and not f.here then return r("handover", "another quest of yours takes you to it", nil, yours) end
    if f.run or f.handOver or f.chosen then return yes() end
    -- (26.52.84: Warsong Gulch's and Arathi Basin's quests were offered at a Horde Warbringer and Flow had no reason.)
    if f.bgOff then
        return r("battleground", "it's a battleground's quest, and those are off your route", "Flow Router, Route includes, Battlegrounds", { once = true, fix = tick("battlegrounds") })
    end
    if f.newOn == false and not f.lowOn then return r("new", "New quests are off your route", "Flow Router, Route includes", { quiet = true, fix = tick("newQuests") }) end
    local isLow = type(f.level) == "number" and f.floor and f.level < f.floor and not f.chain
    if isLow and not f.lowOn then return low() end
    if f.newOn == false and not isLow then return r("new", "New quests are off your route", "Flow Router, Route includes", { quiet = true, fix = tick("newQuests") }) end
    local zone = tostring(f.zoneName or "its zone")
    if f.zoneOn == false then
        return r("zone", zone .. " isn't one of your zones", f.zoneName and ("/flow zones on " .. zone) or "Flow Router, Zones",
            { quiet = f.declined and true or nil, fix = f.zone and { zone = f.zone, name = zone } or nil })
    end
    if f.cityQuest then
        return r("city", "in a city Flow takes your class's quests, and those that lead into your zones", nil, { once = true })
    end
    if f.looked == false then return r("zoneNotLooked", "Flow hasn't looked through " .. zone .. "'s quests") end
    if f.after then return r("after", "it comes after " .. tostring(f.after) .. ", which you can do first" .. (f.afterWhy and (": " .. f.afterWhy) or "")) end
    if f.doable == false then return r("questie", "Questie says you can't take it yet") end
    if f.rule then return r("rule", tostring(f.rule)) end
    return yes()
end

-- Pure: a reason in words, with what changes it.
function OR.Words(reason)
    if type(reason) ~= "table" then return nil end
    if not reason.how then return reason.words end
    -- (Words that end in a bracket take it in there: never two brackets in a row.)
    if reason.words:sub(-1) == ")" then return reason.words:sub(1, -2) .. ": " .. reason.how .. ")" end
    return reason.words .. " (" .. reason.how .. ")"
end
-- Pure: what a click on the reason does, in words ("Click to ..."), or nil.
OR.KIND_FIX = { lowQuests = "to put low-level quests on your route", newQuests = "to put new quests on your route",
    battlegrounds = "to put battleground quests on your route" }
function OR.FixWords(fix)
    if type(fix) ~= "table" then return nil end
    if fix.zone then return "to make " .. tostring(fix.name or "it") .. " one of your zones" end
    if fix.unhide then return "to clear the skip" end
    return OR.KIND_FIX[fix.kind]
end
-- Does it, as its own tick or menu would.
function OR.Fix(fix)
    local N = ns.nav
    if type(fix) ~= "table" then return false end
    if fix.zone then N.SetZoneOn(fix.zone, true)
    elseif fix.unhide then N:Unhide(fix.unhide)
    elseif fix.kind then N:SetKind(fix.kind, true)
    else return false end
    return true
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

-- Is quest `id` the part of a class quest's chain that's next (Goals.lua addClassQuests)? kind: N.QuestKind's.
local function classStep(id, kind)
    if kind ~= "class" then return false end
    for _, e in ipairs(ns.quests:ClassQuestSteps()) do
        if e.state == "accept" and e.quest and e.quest.id == id then return true end
    end
    return false
end
-- Does a city's quest stay on the route (N.CityRiders)? You're in the city for its giver, so what rides along does.
-- -> yes, and is it only because you're there
local function cityKeeps(id, kind, zone)
    local N = ns.nav
    local sel = N.ZonesSel()
    local function kept(also)
        local pick = { key = "pickup:" .. id, questKind = kind, z = zone }
        local list = N.CityRiders({ pick, also }, N.IsCity, function(g) return g.z end,
            function(z) return not N.IsCity(z) and (sel == nil or sel[z] == true) end, N.CityQuestLeadsTo, N.ZoneNameOf)
        return list[1] == pick
    end
    if kept(nil) then return true, false end
    return kept({ key = "here", z = zone }), true
end
-- (What only says "you can't get it yet", refuted by an NPC who has it for you now.)
local function refuted(g) return g.blockedShort == "not offered" or g.blockedShort == ns.nav.NO_SPOT end

-- Is a quest offered to you over in a moment here (nothing to do, and back to who gives it), or done in the zone being finished?
function OR.Near(id, raw)
    if not raw then return false end
    local now = ns.finishZone.now
    local zones = now and ns.nav.CityQuestLeadsTo({ key = "pickup:" .. id })
    return type(zones) == "table" and zones[now.zone] == true or ns.leanLog.AtOnce(raw, ns.quests.FinisherOf(raw))
end

-- What OR.Reason asks, for quest id. offer: { level, title, rep } as the game gives them (nil: the quest data's), and
-- here: "npc" or "object", who has it on their window for you now (nil: nobody). fresh: judge it though it's a step.
function OR.Facts(id, offer)
    offer = offer or {}
    local N, Q, D, TS = ns.nav, ns.quests, ns.dungeons, ns.takeStep
    local key = "pickup:" .. id
    local level = ns.api.Safe(UnitLevel("player")) or 0
    local f = { key = key, myLevel = level, above = Q.Above(), floor = level - (N.LOW_QUEST_BELOW or 4), here = offer.here == "npc" }
    f.step = (TS.Find(N:Goals(), id) or TS.Find(N.alongGoals, id)) ~= nil
    if f.step and not offer.fresh then return f end
    f.step = false
    local src = Q:Source()
    -- (Questie is here and hasn't read its quests yet, after a load: nothing can be said of any.)
    f.reading = not src and QuestieLoader ~= nil
    local ok, q = pcall(function() return src and src.get(id) end)
    q = ok and type(q) == "table" and q or nil
    f.known = q ~= nil
    local raw = q and q.raw or nil
    f.level = tonumber(offer.level) or (q and tonumber(q.level)) or nil
    if not f.level then   -- (one the quest data doesn't have: as an NPC's list gave it, NewQuests.lua)
        local e = ns.db.facts and ns.db.facts.offers and ns.db.facts.offers[id]
        f.level = type(e) == "table" and tonumber(e.lv) or nil
    end
    if f.level and f.level <= 0 then f.level = nil end
    f.repeatable = offer.rep or (ns.repeatables and raw and ns.repeatables.Is(raw)) or false
    f.logFull = Q:FreeSlots() == 0
    if f.reading then return f end
    -- What you chose, and what the route is made of now.
    local planned = ns.flowPlan.Wants(id)
    f.profs = ns.profFocus.On() and not ns.profFocus.Teaches(id)
    if not planned then f.mode, f.modeCode = ns.routeMode.Ask("refuses", id) end
    local custom = ns.focus and ns.focus.Active and ns.focus.Active() or false
    local line = custom and ns.focus.Sets()[id] and true or false
    f.custom = custom and not line and not planned
    f.chosen = planned or line or ns.forNow.Due(id) or f.mode == nil and ns.autoDungeons.Takes(id)
    f.forNow = not (planned or line) and ns.forNow.WaitWords(id) or nil
    local skipped = TS.Find(N.hiddenGoals, id)
    if skipped then f.key = skipped.key end   -- (the step that takes it may be called after something else: that one is brought back)
    f.hidden = (skipped or (ns.db.nav.hidden and ns.db.nav.hidden[key])) and true or false
    f.run = D and D:Claims(id) and (D.Of(id) or "dungeon") or nil
    f.runOnly = D and D:RunOnly() and not f.run or false
    f.party = ns.partyHelp ~= nil and #ns.partyHelp:FilterGoals({ { key = key } }) == 0
    local held = TS.Find(N.blockedGoals, id)
    f.held = held and not held.leanHeld and not (f.here and refuted(held)) and (held.blockedBy or "it waits") or nil
    f.fit = D and D.Fit(id) or nil
    f.unpicked = D and ns.autoDungeons.Unpicked(id) or nil
    f.newOn, f.lowOn = N:Includes("newQuests") and true or false, N:Includes("lowQuests") and true or false
    -- The quest itself, by the rules its step would be made with.
    local kind = raw and N.QuestKind(raw) or ""
    local pos = N:PlayerPos()
    local mine = pos and N.ZoneOf(pos.map) or nil
    local zone = mine
    local judge = ns.leanLog.Judge()
    local continues = false
    if q then
        f.class = classStep(id, kind)
        f.giver = q.starter and q.starter.spawns and true or false
        f.object = (not q.starter and q.objectStarter or offer.here == "object") and not (ns.xpBonus and ns.xpBonus.Allows(id)) and true or false
        f.bgOff = not N:Includes("battlegrounds") and Q.GoalIsBattleground({ key = key }) or false
        f.handOver = Q.handOver and Q.handOver[id] and true or false
        if q.starter and q.starter.zoneId and ns.zoneQuests then zone = ns.zoneQuests.UiOf(q.starter.zoneId) or zone end
        local function nameOf(i) local r = Q:QuestieGet("GetQuest", i) return r and r.name end
        local why, arg = Q:WhyNot(raw or {}, 0, f.here, f.here)
        if why then f.why, f.whyText = why, Q.WhyText(why, arg, level, nameOf) end
        if f.here then f.refuted = not why and Q:WhyNot(raw or {}) or nil
        else
            local lead = ns.leadIns and ns.leadIns.Hold(id)   -- (the one answer about a lead-in: LeadIns.lua)
            if lead then f.after, f.afterWhy = lead.name, lead.words end
        end
        local what = Q.PickUp(q, not f.here and Q.scanZones or nil, level, src, f.here)
        if what == "zone" then f.looked = false elseif what ~= "take" then f.doable = false end
        local rules = Q.PickupRules()
        if rules then
            continues = rules.continues(q)
            f.chain = continues and true or false
            if rules.boonOf(q) and rules.within(q) then f.chosen = true end
            local asked = f.giver and q or setmetatable({ starter = { spawns = {} } }, { __index = q })   -- (you stand at the giver)
            local yes, no = rules.wants(asked)
            if not yes and not (f.class or f.run or f.handOver) then f.rule = no end
        end
    end
    f.lean = judge and judge(id, raw, function() return continues end) or held and held.leanHeld == "zone" and held.blockedBy or nil   -- (FinishZone.lua)
    -- (Where you stand counts for one offered to you there, wherever the quest data has its giver.)
    f.zoneOn = not zone or N.ZoneOn(zone)
    if f.here and not f.zoneOn and mine and mine ~= zone and N.ZoneOn(mine) then f.zoneOn, f.loose = true, true end
    -- (A zone you haven't ticked: still taken are your class's, and one that's over where you stand or done in the zone being
    -- finished. Its other follow-ups and new quests are left: taking them began a zone nobody had ticked.)
    if f.here and not f.zoneOn and (f.class or OR.Near(id, raw)) then f.zoneOn, f.loose = true, true end
    f.zone = zone
    f.zoneName = zone and N.ZoneNameOf(zone) or nil
    f.declined = zone and ns.zoneNotice and ns.zoneNotice.Declined(zone) or false
    if zone and N.IsCity(zone) then
        local keeps, only = cityKeeps(id, kind, zone)
        f.cityQuest, f.loose = not keeps, f.loose or only
    end
    return f
end
-- Why quest id isn't one for the route, or nil when it is; and the facts (nil: it couldn't be asked).
function OR.Why(id, offer)
    if type(id) ~= "number" or id <= 0 or not (ns.nav and ns.quests) then return nil end
    local ok, f = pcall(OR.Facts, id, offer)
    if not ok then
        ns:Log("quests", "off route: " .. tostring(f))
        if ns.problems then ns.problems.Note("route", "a quest offered", tostring(f)) end
        return nil
    end
    return OR.Reason(f), f
end

-- Is quest `id` one for the route, asked of it alone, now? -> true; false and the reason; nil when that can't be said yet
-- (the quest data is still being read). And the facts.
function OR.Judge(id, offer)
    local reason, f = OR.Why(id, offer)
    if not f then return nil end
    if not reason then return true, nil, f end
    if reason.code == "looking" then return nil, reason, f end
    return false, reason, f
end
-- A quest judged to be the route's, which the route has read and doesn't have: the two rules disagree. (Not when only
-- your standing here makes it one, or the quest data was wrong about it.)
function OR.Gap(id, title, f)
    local AT, N, Q = ns.autoTurnIn, ns.nav, ns.quests
    if not f or f.step or f.loose or f.refuted or f.run or f.handOver or not (f.known and f.giver and N.plan) or ns.Paused()
        or AT.RouteBehind(AT.changedAt, AT.RouteReadAt()) or Q:MissedScanning() or not Q:MissedRaw(id) then return false end
    ns:Log("quests", string.format("a quest for the route that it doesn't have: %s (%d)", tostring(title), id))
    if ns.problems then ns.problems.Note("route", "offers", "an NPC offered a quest of the route's that isn't a step (see \"auto accept\")") end
    return true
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
-- One look at what the NPC offers. npc: who; list: { { id, title, level, rep, here } };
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
                -- (The line over the bar on the quest window says it; in chat only without the bar.)
                if opened == o.id and not ns.acceptBar.On() then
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

-- A moment later (what Flow accepts is in your log by then); while the quest data is still being read, up to OR.WAIT seconds.
local turn = {}   -- (by event: a quest opened from a list doesn't stop the list being judged)
local function onOffer(event)
    local AT, NQ = ns.autoTurnIn, ns.newQuests
    if not (AT and NQ and ns.quests) then return end
    if not UnitExists("npc") or UnitIsPlayer("npc") then return end   -- (an item's quest, or another player's)
    local list = NQ.OnOffer(event)
    if #list == 0 then return end
    local name = ns.api.Safe(UnitName("npc"))
    name = type(name) == "string" and name or nil
    local opened, by = event == "QUEST_DETAIL" and list[1].id or nil, AT.OfferedBy()
    for _, o in ipairs(list) do o.here = by end
    turn[event] = (turn[event] or 0) + 1
    local mine, start = turn[event], GetTime()
    local function look()
        if mine ~= turn[event] then return end   -- (another came up: it's judged instead)
        local reading = not ns.quests:Source() and QuestieLoader ~= nil or ns.dungeons.Indexing()
        if reading and GetTime() - start < OR.WAIT then C_Timer.After(OR.POLL, look) return end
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
-- Your route's own quests to pick up, judged alone as one on your screen would be: the two must agree. The first OR.AGREE of
-- them (0.3 ms each). -> a line, and those that came out otherwise
OR.AGREE = 25
function OR.Agree()
    local n, good, bad = 0, 0, {}
    for _, g in ipairs(ns.nav:Goals() or {}) do
        local id = g.provider == "pickups" and not g.blockedBy and type(g.key) == "string" and tonumber(g.key:match("^pickup:(%d+)$")) or nil
        if id and n < OR.AGREE then
            n = n + 1
            local yes, reason = OR.Judge(id, { here = "npc", fresh = true })
            if yes then good = good + 1
            else bad[#bad + 1] = string.format("%d %s: [%s] %s", id, tostring(g.title), tostring(reason and reason.code), tostring(OR.Words(reason))) end
        end
    end
    return string.format("  steps of your route judged by themselves, as on an NPC's window: %d of %d are the route's", good, n), bad
end
function OR.Lines()
    local list = ns.db and ns.db.quests and ns.db.quests.offRoute or {}
    local out = { string.format("Flow: quests NPCs offered you that weren't steps: %d kept", #list) }
    local okA, line, bad = pcall(OR.Agree)
    out[#out + 1] = okA and line or ("  steps judged: " .. tostring(line))
    for _, l in ipairs(okA and bad or {}) do out[#out + 1] = "    " .. l end
    for i = #list, 1, -1 do out[#out + 1] = "  " .. OR.Line(list[i]) end
    local ok, beside = pcall(OR.Beside)
    out[#out + 1] = ok and string.format("  givers within %d yd of you now whose quest isn't a step: %d", OR.NEAR, #beside) or ("  givers near you: " .. tostring(beside))
    for _, e in ipairs(ok and beside or {}) do out[#out + 1] = "    " .. OR.Line(e) end
    return out
end
