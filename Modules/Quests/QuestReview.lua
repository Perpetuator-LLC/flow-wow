-------------------------------------------------------------------------------
-- Flow - Quests/QuestReview.lua
-- Flow Quest Log: every quest in your log, and what to do with it (0.35.790).
--
-- "That analysis you did of the quests and stuff, is there a way for us to get
-- that to be part of Flow so it's doing that in game?" The question at Tarren
-- Mill was "which of these do I really need to do here, and which can I drop
-- before I leave the Eastern Kingdoms?" Flow knows what it took to answer:
-- each quest's steps (on the route, held, hidden), why a step is held and
-- until what level, the continent its steps are on, its chain, and whether
-- it's a dungeon's or a battleground's. So each quest gets one word:
--   Do now    a step of it is on your route
--   Later     held until a level or a group, on another continent, or just not
--             on the route now (outside your zones); the reason says which
--   Run       a dungeon's or a battleground's: it waits for that run
--   Could drop  it stands on its own (no quest follows it in its chain) and is
--             held for your level, or 4+ levels above you: nothing on your
--             route needs it, and its giver can give it again
-- A finished quest is never one to drop: it only wants handing in (HandIns.lua says where it stands). And one
-- that's only too hard for now is one to drop only while your quest log is nearly full (LeanLog.lua's number, 26.52.13).
--
-- The window: one row per quest, its word, its badge (D or 2/10, QuestLine.lua),
-- its level, where it is and the reason. Click a row: Flow Quest Line. The
-- Drop button on a "could drop" row asks first, then abandons it. Nothing is
-- ever dropped by itself. It opens from its button on the game's quest log,
-- or /flow questlog.
--
-- (0.35.806) A Zone column, a header over each column that filters it, and a
-- second tab, Zones (ZoneQuests.lua): every quest in a zone, and why each is
-- or isn't on your route. "Am I done here?"
--
-- (26.52.37) Your quests stand under headings, by where each one's next step is (QuestGroups.lua).
--
-- (26.52.91) It opens on the zone you're in: two ticks at the top, This zone and Worth dropping (QuestHere.lua).
--
-- Leaving a continent (a zeppelin, a boat, the hearthstone): when you come out
-- on another continent, Flow says which quests you left behind could be dropped,
-- and the line opens Flow Quest Log on them. Setting: Quests, "Say which quests
-- you could drop when you change continent".
-------------------------------------------------------------------------------

local _, ns = ...
local QR = {}
ns.questReview = QR

QR.HIGH = 4          -- levels above you that make a quest on its own one to drop
QR.OLD = 5           -- (0.35.950) a dungeon's quest more than this many levels under you: could drop (Dungeons.lua's floor)
QR.GREY = 10         -- (0.35.950) any quest on its own this many under you and off your route: could drop (QuestLevels.lua's grey)

QR.ROWS = 16
QR.ROW_H = 18
QR.WORDS = { now = "Do now", later = "Later", run = "Run", drop = "Could drop" }
QR.COLORS = { now = "ff66dd66", later = "ffcccccc", run = "ffffd200", drop = "ffff8040" }
QR.ORDER = { hand = 0, now = 1, drop = 2, later = 3, run = 4 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function contName(c)
    local D = ns.dungeons
    return (D and D.CONTINENTS and D.CONTINENTS[c]) or ("continent " .. tostring(c))
end

-- (0.35.811) Pure: what a quest is part of, and whether anything you're doing needs it, for the reason a quest
-- could be dropped. "Encrusted Tail Fins: is it part of anything you care about?" i: QR.Verdict's, with
-- chainN, chainAt, lineFirst (the quest line's first quest), chainAfter, zoneName (where its steps are),
-- sameZone (how many of your other quests have a step on your route there).
function QR.PartOf(i)
    if (i.chainN or 1) > 1 then
        return string.format("Part %d of %d of a quest line%s.", i.chainAt or 0, i.chainN,
            i.lineFirst and (" that begins with " .. tostring(i.lineFirst)) or "")
    end
    return "A quest on its own: no quest line."
end
function QR.Matters(i)
    local s = i.chainAfter and "A quest of its line comes after it" or "Nothing you're doing needs it: no quest comes after it"
    if i.zoneName then
        if (i.sameZone or 0) > 0 then
            s = s .. string.format(", but %d of your other quests on your route are in %s: it's on the way.", i.sameZone, i.zoneName)
        else
            s = s .. string.format(", and none of your other quests on your route are in %s.", i.zoneName)
        end
    else
        s = s .. "."
    end
    return s
end

-- (26.52.13) Pure: is your quest log nearly full? free: its free slots (nil: not known, so no); max: its size. (The number
-- is the one new quests stop at, LeanLog.lua: it was 5 of 40, and the log filled up before anything was suggested.)
function QR.LogFull(free, max) return ns.leanLog.Nearly(free, max) end
-- (26.52.13) Pure: why a quest above you waits, said as it is: "elite, too hard to solo until level 43 (or in a
-- group)", and in a few words ("elite, until level 43"). "on its own, level 40 (you're 36): you can take it
-- again" was no reason to drop The Corrupter. i.heldWhy: "elite" | "level" (Goals.lua) | "elites" (Nav/EliteAreas.lua) | "died" (i.heldTo: to what).
function QR.HeldWords(i)
    if i.heldAt then
        if i.heldWhy == "elite" then
            return string.format("elite, too hard to solo until level %d (or in a group)", i.heldAt), string.format("elite, until level %d", i.heldAt)
        end
        if i.heldWhy == "elites" then   -- (26.52.127: EliteAreas.lua)
            return string.format("among elites, hard alone until level %d (or in a group)", i.heldAt), string.format("among elites, until level %d", i.heldAt)
        end
        if i.heldWhy == "died" then   -- (26.53.299: EliteDeaths.lua)
            return string.format("%s: it waits until level %d (or a group); right-click it to keep it", i.heldTo or "you died here", i.heldAt), string.format("you died here, until level %d", i.heldAt)
        end
        return string.format("%stoo hard until level %d (or in a group)", i.level and string.format("level %d, ", i.level) or "", i.heldAt),
            string.format("too hard until level %d", i.heldAt)
    end
    local above = (i.level or 0) - (i.myLevel or 0)
    return string.format("level %s, %d levels above you", tostring(i.level or "?"), above), string.format("%d levels above you", above)
end
-- (26.52.13) Pure: a finished quest's word and reason. It's never one to drop, whatever else is true of it.
--   i.stand, i.standWhy: where its hand-in is (HandIns.lua H.Stand)
function QR.FinishedVerdict(i)
    -- (0.35.813) parked: what it asks for waits in your bank for the hand-in across the sea (Flow
    -- Banker): the game calls it unfinished, but it's ready to hand in, and the reason says where it is.
    -- (26.52.122) i.had: the same for a thing in the bank for any reason, or in your mail (QuestHeld.lua).
    local banked = (i.had and " (its item is " .. ns.questHeld.WORDS[i.had] .. ")") or (i.parked and " (its item is in your bank)") or ""
    if i.standWhy and i.standWhy:find("^its items? .- in your bank") and not (i.onRoute or i.eventOver or i.modeWhy or i.aside) then banked = "" end   -- (said there)
    if i.onRoute then return "now", "ready to hand in: on your route" .. banked .. QR.ToWords(i) end
    if i.eventOver then
        return "later", "finished, but " .. tostring(i.eventOver) .. " is over: who takes it in is gone until it's on again" .. banked .. QR.ToWords(i)
    end
    local away = i.cont ~= nil and i.myCont ~= nil and i.cont ~= i.myCont
    local why = (away and ("ready to hand in, in " .. contName(i.cont)) or "ready to hand in") .. banked .. QR.ToWords(i)
    if i.modeWhy then return "later", why .. "; " .. i.modeWhy end   -- (26.52.85: what Auto does with it)
    -- (0.35.950) A custom route in force sets every other step aside (Focus.lua).
    if i.aside then return "later", why .. "; " .. (ns.focus.AsideBy(i.aside)) .. " leaves it out" end
    return "later", why .. (i.standWhy and ("; " .. i.standWhy) or "")
end

-- Pure: one quest's word and reason (and, for one to drop, a few words more: QR.PartOf, QR.Matters; and the
-- reason in the fewest words, for a list of names). i = {
--   onRoute, complete, dungeon (its name), battleground, heldAt (level), heldWhy, held (a reason),
--   level, myLevel, chainAfter (a quest follows it), cont, myCont, giver, giverZone, parked,
--   deliver (nothing to do but bring it to someone), logFull (QR.LogFull),
--   purpose (what it's needed for, Purpose.lua: then it's never one to drop for its level),
--   nextRun (the dungeon run that's next, when it needs it, LeanLog.lua: never one to drop while it can be done),
--   modeWhy, modeDrop (why a route mode such as Auto leaves it off your route, and whether nothing needs it),
--   took (the mode took it, far below you as it is, by your Low-level quests tick: its level is no reason to drop it) }
function QR.Verdict(i)
    local word, why, more, short = QR.VerdictOf(i)
    if word == "drop" and i.nextRun and not i.eventOver and not i.gone and type(i.rival) ~= "table" then
        return "run", "for " .. tostring(i.nextRun) .. ", the dungeon run that's next"
    end
    return word, why, more, short
end
function QR.VerdictOf(i)
    if type(i) ~= "table" then return "later", "Flow knows nothing of it" end
    -- (0.35.950) A finished quest is one to hand in, a dungeon's too ("Run" hid Chief Engineer Scooty's and
    -- Elder Knowledge's hand-ins); (26.52.13) and before every reason to drop one: a rival, an event that's over.
    if i.complete or i.parked or i.had then return QR.FinishedVerdict(i) end
    -- (0.35.793) Its event is over (Events.lua), or (a quest the data doesn't know) its giver
    -- stopped offering it (NewQuests.lua): its people are gone, so it can't be finished.
    if i.eventOver then return "drop", tostring(i.eventOver) .. " is over: its people are gone", QR.PartOf(i), tostring(i.eventOver) .. " is over" end
    -- (0.35.844) A rival quest (Rivals.lua): the other side is finished, or it's the side Flow plans.
    local RV = ns.rivals
    if type(i.rival) == "table" and RV and i.rival.status ~= "keep" then
        return "drop", RV.Words(i.rival, i.title, "log"), QR.PartOf(i), "rivals with " .. tostring(i.rival.rival and i.rival.rival.title or "another quest")
    end
    if type(i.rival) == "table" and RV and i.rival.status == "keep" then
        local copy = {}
        for k, v in pairs(i) do copy[k] = v end
        copy.rival = nil
        local word, why, more, short = QR.Verdict(copy)
        return word, tostring(why) .. "; " .. RV.Words(i.rival, i.title, "log"), more, short
    end
    if i.gone then return "drop", "its giver doesn't offer it any more (an event that's over?)", QR.PartOf(i), "not offered any more" end
    -- (0.35.950) A run you won't make isn't worth its slot: a dungeon's quest more than QR.OLD levels under
    -- you, a battleground's while battlegrounds are off your route (i.bgOff).
    -- (26.52.13: never for its XP when all it asks is to bring something to someone: that's a hand-in.)
    local below = (i.level and i.myLevel) and (i.myLevel - i.level) or 0
    if i.dungeon then
        if below > QR.OLD and not i.deliver and not i.purpose then
            return "drop", string.format("for %s, level %d: %d levels under you, next to no XP for the run", tostring(i.dungeon), i.level, below), QR.PartOf(i),
                string.format("%d levels under you", below)
        end
        return "run", (i.modeWhy and "parked, " or "") .. "inside " .. tostring(i.dungeon) .. ": for a dungeon run"
    end
    if i.battleground then
        if i.bgOff then
            return "drop", "a battleground's quest, and battlegrounds are off your route (Flow menu, Route)", QR.PartOf(i), "for a battleground"
        end
        return "run", "a battleground's quest"
    end
    if i.onRoute then return "now", "on your route" .. (i.purpose and (": " .. i.purpose) or "") end
    if i.rare then return "now", i.rare .. (i.purpose and ("; " .. i.purpose) or "") end   -- (26.53.5)
    local away = i.cont ~= nil and i.myCont ~= nil and i.cont ~= i.myCont
    -- (0.35.950) A custom route in force sets every other step aside (Focus.lua): that's why it isn't on
    -- your route, not your zones. "Your route is one step" with 29 quests in the log read as nothing to do.
    local by, back
    if i.aside then by, back = ns.focus.AsideBy(i.aside) end
    -- (0.35.950) Far under you, on its own and not on your route: next to no XP now (QuestLevels.lua's grey).
    if not i.chainAfter and below >= QR.GREY and not i.deliver and not i.purpose and not i.took then
        return "drop", string.format("on its own, level %d: %d levels under you, next to no XP", i.level, below), QR.PartOf(i) .. " " .. QR.Matters(i),
            string.format("%d levels under you", below)
    end
    if i.modeDrop and not i.deliver then return "drop", tostring(i.modeWhy), QR.PartOf(i), string.format("%d levels under you", below) end   -- (26.52.85)
    -- (26.52.13) Too hard for now: you'll grow into it, so it's one to drop only while your quest log is nearly
    -- full, and the reason says what makes it too hard.
    local high = i.level and i.myLevel and (i.level - i.myLevel) >= QR.HIGH
    if i.logFull and not i.chainAfter and not i.deliver and (i.heldAt or high) then
        local from = i.giver and (" from " .. i.giver .. (i.giverZone and (", " .. i.giverZone) or "")) or ""
        local real, short = QR.HeldWords(i)
        return "drop", string.format("%s, and your quest log is nearly full: you can take it again%s", real, from),
            QR.PartOf(i) .. " " .. QR.Matters(i), short
    end
    if i.heldAt then return "later", (QR.HeldWords(i)) end
    if i.modeWhy then return "later", tostring(i.modeWhy) end
    if i.purpose then return "later", (away and ("in " .. contName(i.cont) .. ": ") or "") .. i.purpose .. (i.held and ("; " .. tostring(i.held)) or "") end
    if away then return "later", "in " .. contName(i.cont) end
    if i.held then return "later", tostring(i.held) end
    if by then return "later", "set aside by " .. by .. ": " .. back .. " and it's back" end
    if i.steps == 0 then return "later", "Flow can't place it: your quest log says how" end
    if high then return "later", (QR.HeldWords(i)) end
    return "later", "not on your route now (outside your zones?)"
end
-- (0.35.950) Pure: who a finished quest is handed in to, and where: " (to Melisara, Hillsbrad Foothills)", or "".
function QR.ToWords(i)
    if not ((i.complete or i.parked or i.had) and type(i.handTo) == "string") then return "" end
    return " (to " .. i.handTo .. (i.handZone and (", " .. tostring(i.handZone)) or "") .. ")"
end

-- Pure: rows sorted: Hand in, Do now, Could drop, Later, Run; then by level.
function QR.Sort(rows)
    table.sort(rows, function(a, b)
        local oa, ob = QR.ORDER[ns.questGroups.KindOf(a)], QR.ORDER[ns.questGroups.KindOf(b)]
        if oa ~= ob then return oa < ob end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return tostring(a.title) < tostring(b.title)
    end)
    return rows
end

-- Pure: the quests to name when you change continent: those left on `left` that could be dropped.
function QR.LeftBehind(rows, left)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.word == "drop" and r.cont == left then out[#out + 1] = r end
    end
    return out
end

-- Pure: has your continent changed? -> the one you left, or nil.
function QR.Crossed(was, now)
    if was == nil or now == nil or was == now then return nil end
    return was
end

-------------------------------------------------------------------------------
-- What Flow knows of each quest in your log
-------------------------------------------------------------------------------
local function questOf(key)
    if type(key) ~= "string" then return nil end
    return tonumber(key:match("^pickup:(%d+)$") or key:match("^(%d+):"))
end
local function contOf(g)
    local N = ns.nav
    local pt = g and g.points and g.points[1]
    if not (N and pt and pt.map and pt.x) then return nil end
    if pt.cont then return pt.cont end
    local ok, cont = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont or nil
end

-- The facts about each quest in your log: { [id] = info } (see QR.Verdict).
-- rest (26.53.66): called between two quests, for a caller that works a few ms a frame (nil: in one go).
function QR.Facts(rest)
    rest = rest or function() end
    local N, Q = ns.nav, ns.quests
    local log = Q and Q.LogEntries and Q.LogEntries() or {}
    local facts = {}
    local pos = N and N.PlayerPos and N:PlayerPos()
    local myLevel = UnitLevel("player")
    local src = Q and Q.Source and Q:Source()
    local srcOf = {}   -- (the quest data's entry for each: ZQ.Places)
    local logFull = QR.LogFull(ns.leanLog.Slots())
    local nextRun = ns.leanLog.Next()
    for _, q in ipairs(log) do
        local raw = src and src.get and select(2, pcall(src.get, q.id)) or nil
        if type(raw) ~= "table" then raw = nil end
        srcOf[q.id] = raw
        local giverZone = raw and raw.starter and raw.starter.zoneId and Q.ZoneName and Q:ZoneName(raw.starter.zoneId) or nil
        facts[q.id] = { id = q.id, title = q.title, complete = q.complete and true or false,
            deliver = (type(q.objectives) == "table" and #q.objectives == 0) or nil, logFull = logFull,   -- (26.52.13)
            level = raw and raw.level, myLevel = myLevel, myCont = pos and pos.cont,
            giver = raw and raw.starter and raw.starter.name, giverZone = giverZone,
            dungeon = ns.dungeons and ns.dungeons.Of and ns.dungeons.Of(q.id) or nil,
            eventOver = ns.events and ns.events.Over and ns.events.Over(q.id, raw and raw.raw) or nil,
            gone = ns.newQuests and ns.newQuests.Gone and ns.newQuests.Gone(q.id) or nil,
            zoneId = raw and raw.zoneId, header = q.header, stepList = {}, had = (select(2, ns.questHeld.Of(q))) }
        rest()
    end
    -- (0.35.844) Rival quests: which side Flow plans, and the one to drop (Rivals.lua).
    if ns.rivals and ns.rivals.Now then
        local okR, now = pcall(ns.rivals.Now, log)
        if okR and now then
            for id, v in pairs(now.verdicts) do if facts[id] then facts[id].rival = v end end
        end
    end
    local planned, planAt = {}, {}
    for i, s in ipairs(N and N.plan or {}) do planned[s.goal.key] = true; planAt[s.goal.key] = { at = i, point = s.point } end
    local bgOff = not (N and N.Includes and N:Includes("battlegrounds"))
    for _, f in pairs(facts) do
        f.steps = 0
        local okB, bg = pcall(function() return Q.IsBattleground and Q.IsBattleground(Q:QuestieGet("GetQuest", f.id), nil) end)
        if okB and bg then f.battleground = true end
        f.bgOff = bgOff
    end
    local seen = {}
    local function look(list, isBlocked, aside)
        for _, g in ipairs(list or {}) do
            local f = not seen[g.key] and facts[questOf(g.key) or g.learnsFor or -1] or nil   -- (learnsFor: LearnQuest.lua)
            if f then
                seen[g.key] = true
                f.steps = f.steps + 1
                if aside then f.aside = f.aside or aside end
                if type(g.key) == "string" and g.key:find(":done$") then
                    local who, pt1 = g.npcs and g.npcs[1], g.points and g.points[1]
                    if type(who) == "string" then f.handTo = f.handTo or who end
                    if pt1 and pt1.map and not f.handMap then
                        f.handMap = pt1.map
                        f.handZone = ns.questBags and ns.questBags.MapName and ns.questBags.MapName(pt1.map) or nil
                    end
                end
                if g.points and g.points[1] and g.points[1].map then f.placed = true end
                if planned[g.key] then f.onRoute = true end
                if g.parkedFor then f.parked = true end   -- (0.35.813: its hand-in's things are parked in your bank)
                -- (26.52.37) Each step's place (on your route: the spot it goes to), for the next one (GR.Steps, below).
                local plan = planAt[g.key]
                local pt = plan and plan.point or (g.points and g.points[1])
                f.stepList[#f.stepList + 1] = { map = pt and pt.map, cont = contOf({ points = { pt } }),
                    at = plan and plan.at, blocked = (isBlocked or g.blockedBy) and true or nil,
                    hand = (g.finished or tostring(g.key):find(":done$")) and true or nil }
                if isBlocked or (aside and g.blockedBy) then
                    if g.heldAt and (not f.heldAt or g.heldAt > f.heldAt) then f.heldAt, f.heldWhy, f.heldTo = g.heldAt, g.heldWhy, g.heldTo end
                    f.held = f.held or (N.ShortBlocked and N.ShortBlocked(g, 60)) or g.blockedShort
                end
                if ns.quests.GoalIsBattleground and ns.quests.GoalIsBattleground(g) then f.battleground = true end
            end
        end
    end
    if N then
        look(N:Goals(), false)
        look(N.blockedGoals, true)
        -- (26.53.5) Its things drop rarely from everything around: got on the way, in one step with others (RareDrops.lua).
        for _, g in ipairs(N.alongGoals or {}) do
            if g.rare then
                look(g.parts, false)
                for _, p in ipairs(g.parts) do
                    local f = facts[questOf(p.key) or -1]
                    if f then f.rare = string.format("on the way: %s", g.text) end
                end
            end
        end
        look(N.hiddenGoals, false)
        -- (0.35.950) And the steps a custom route in force sets aside (Focus.lua, F.SetAside): each quest
        -- still says where it stands and who takes it.
        local F = ns.focus
        if F and F.SetAside then
            local okA, all, words = pcall(F.SetAside)
            if okA and all then look(all, false, words or "yours") end
        end
        -- (26.52.13) And the finished quests' hand-ins a cut took off the route (HandIns.lua).
        local off = {}
        for _, e in pairs(ns.handIns and ns.handIns.off or {}) do off[#off + 1] = e.goal end
        look(off, false)
    end
    rest()
    -- (26.52.37) Where each quest goes on: its next step's map and continent, else those of any step it has. (An
    -- unfinished quest's hand-in is listed first, and was taken for the place it's done.)
    local GR = ns.questGroups
    for _, f in pairs(facts) do
        if f.onRoute then f.aside = nil end
        local all = f.stepList
        f.stepList = GR.Steps(all, f.complete or f.parked or f.had)
        local first = f.stepList[1]
        if first then f.stepMap, f.cont, f.at = first.map, first.cont, first.at end
        f.tough = f.heldAt ~= nil and first ~= nil and first.blocked or nil   -- (nothing of it can be done yet, and it's for its level or elites)
        for _, s in ipairs(all) do
            f.anyMap = f.anyMap or s.map
            if f.cont == nil then f.cont = s.cont end
        end
    end
    -- (26.52.13) Where each finished quest's hand-in stands: on the route, waiting for a crossing, or why not.
    -- (26.53.142: one whose things are in your bank or mail too. Encrusted Tail Fins waited, and its row didn't say what for.)
    for id, f in pairs(facts) do
        if (f.complete or f.parked or f.had) and ns.handIns then
            local okS, state, standWhy, over = pcall(ns.handIns.Now, id, planned, f.cont, f.myCont, f.had or f.parked and "bank" or nil)
            if okS then f.stand, f.standWhy, f.over = state, standWhy, over end
            rest()
        end
    end
    -- (26.52.85) What it's needed for, and why a route mode leaves it off your route.
    for id, f in pairs(facts) do
        f.purpose = not f.complete and ns.questPurpose.Say(id, tonumber(f.level)) or nil
        f.nextRun = nextRun and ns.leanLog.ForNext(id) and nextRun.name or nil
        f.modeWhy, f.modeDrop = ns.routeMode.Ask("parked", id)
        f.took = ns.routeMode.Ask("took", id) or nil
        rest()
    end
    -- Its chain: does a quest follow it? How far along its quest line are you?
    local QL = ns.questLine
    for id, f in pairs(facts) do
        if QL and QL.ChainOf then
            local ok, ids, at = pcall(QL.ChainOf, id)
            if ok and ids then
                f.chainAfter = at < #ids; f.chainN, f.chainAt = #ids, at
                f.line = QR.LineState(ids, at, QR.IsDone, QR.InLog)
                if #ids > 1 then f.lineFirst = QR.QuestName(ids[1]) end
            end
        end
        rest()
    end
    -- (0.35.811) Where each quest is (QR.ZoneOf), and how many of your other quests have a step on your route there.
    local ZQ = ns.zoneQuests
    local function zoneOfMap(map) return N and N.ZoneOf and N.ZoneOf(map) or nil end
    local function areaName(area) return Q and Q.ZoneName and Q:ZoneName(area) or nil end
    local lookups = GR.Lookups(pos)
    for id, f in pairs(facts) do
        local q = srcOf[id]
        if q and ZQ and ZQ.Places then
            local okP, p = pcall(ZQ.Places, q)
            if okP and p then f.places, f.workArea, f.startArea = p, p.work, p.start and p.start.area end
        end
        local okZ, zone, name, by = pcall(QR.ZoneOf, f, ZQ and ZQ.UiOf or function() return nil end, zoneOfMap,
            ZQ and ZQ.NameOf or tostring, areaName)
        if okZ then f.zone, f.zoneName, f.zoneBy = zone, name, by end
        -- (26.52.37) Where it's done next (QuestGroups.lua): its heading, and the Zone column when that's known.
        local okG, place = pcall(GR.Place, f, f.stepList[1], lookups)
        f.place = okG and place or { key = "?", unknown = true }
        if not f.place.unknown then f.zone, f.zoneName = f.place.zone, f.place.name end
        local okO, others = pcall(GR.Others, f.stepList, f.place, lookups)
        f.others = okO and others or nil
        -- (26.52.91) Every zone it's in; one with no place known: where it was taken, as the Zone column says.
        local okS, zones = pcall(GR.Zones, f.stepList, f.place, lookups)
        f.zones = okS and zones or {}
        if f.place.unknown then f.zones[f.zone or "?"] = f.zones[f.zone or "?"] or { name = f.zoneName } end
        f.stepMap = f.stepMap or f.anyMap   -- (its Map link)
        rest()
    end
    for _, f in pairs(facts) do
        local n = 0
        for _, o in pairs(facts) do
            if o ~= f and o.onRoute and o.zone ~= nil and o.zone == f.zone then n = n + 1 end
        end
        f.sameZone = n
    end
    return facts
end

-- Done before / in your log now (QR.LineState's lookups).
function QR.IsDone(id) return ns.quests and ns.quests.IsCompleted and ns.quests:IsCompleted(id) or false end
function QR.InLog(id) return ns.quests and ns.quests.InLog and ns.quests:InLog(id) or false end
function QR.QuestName(id)
    local raw = id and ns.quests and ns.quests.QuestieGet and ns.quests:QuestieGet("GetQuest", id)
    return raw and raw.name or nil
end

-- (0.35.811) Pure: how far along a quest line you are, and where this quest stands in it. "Mark how far
-- along a line it is (done / on / next)." ids: the line in order; at: this quest's place.
--   -> { n, at, done (how many), on (the part in your log), next (the first part neither done nor in your
--        log), state: "done" | "on" | "next" | "later" (a part after the next one) }, or nil (no line)
function QR.LineState(ids, at, isDone, inLog)
    local n = #(ids or {})
    if n < 2 then return nil end
    local done, on, nextAt = 0, nil, nil
    for k, id in ipairs(ids) do
        if isDone(id) then done = done + 1
        elseif inLog(id) then on = on or k
        elseif not nextAt then nextAt = k end
    end
    local id = ids[at]
    local state = (id and isDone(id) and "done") or (id and inLog(id) and "on") or (at == nextAt and "next") or "later"
    return { n = n, at = at, done = done, on = on, next = nextAt, state = state }
end
-- Pure: the quest line in a sentence.
function QR.LineText(ls, first)
    if not ls then return nil end
    local parts = { string.format("Quest line of %d%s: %d done", ls.n, first and (", beginning with " .. tostring(first)) or "", ls.done) }
    if ls.on then parts[#parts + 1] = string.format("you're on part %d", ls.on) end
    if ls.next then parts[#parts + 1] = string.format("part %d is next", ls.next) end
    local this = ({ done = "done", on = "the one you're on", next = "the next one", later = "a later one" })[ls.state] or ls.state
    return table.concat(parts, ", ") .. string.format(". This is part %d: %s.", ls.at, this)
end
QR.LINE_COLORS = { done = "ff777777", on = "ff66dd66", next = "ffffffff", later = "ff999999" }

-- (0.35.806; 0.35.811: where you'd go for it first) Pure: the zone column's key and words for a quest: the
-- dungeon it's for; else where its steps on your route are; else where its objectives are, where you take it
-- (its giver, or where the item that starts it drops), and only then the zone the quest data files it under.
-- ("Hypercapacitor Gizmo shows under Thousand Needles": the filing alone isn't where you'd go.)
--   f: { dungeon, stepMap, workArea, startArea, zoneId }; uiOf(area) -> zone; zoneOfMap(map) -> zone;
--   nameOf(zone); areaName(area) -> the quest data zone's name (one with no zone map: a city's sub-zone, say)
--   -> its key, its name, and what told it: "dungeon", "step", "work", "start" (where it's taken) or "filed"
function QR.ZoneOf(f, uiOf, zoneOfMap, nameOf, areaName)
    if f.dungeon then return "d:" .. tostring(f.dungeon), tostring(f.dungeon), "dungeon" end
    local zone, by = f.stepMap and zoneOfMap(f.stepMap), "step"
    if not zone then zone, by = f.workArea and uiOf(f.workArea), "work" end
    if not zone then zone, by = f.startArea and uiOf(f.startArea), "start" end
    if not zone then zone, by = f.zoneId and uiOf(f.zoneId), "filed" end
    if zone then return zone, nameOf(zone), by end
    if f.zoneId then return "a:" .. tostring(f.zoneId), areaName(f.zoneId), "filed" end
    return nil, nil
end

-- One row per quest: { id, title, word, why, more, level, cont, badge, line, zone, ... }, sorted.
function QR.Rows(rest)
    local rows = {}
    for _, f in pairs(QR.Facts(rest)) do
        if rest then rest() end
        local word, why, more, short = QR.Verdict(f)
        local badge = f.dungeon and "D" or ((f.chainN or 1) > 1 and string.format("%d/%d", f.chainAt, f.chainN)) or nil
        rows[#rows + 1] = { id = f.id, title = f.title, word = word, why = why, more = more, level = f.level, cont = f.cont,
            badge = badge, line = f.line, lineFirst = f.lineFirst, complete = f.complete, inLog = true,
            zone = f.zone, zoneName = f.zoneName, places = f.places, map = f.stepMap,
            place = f.place, at = f.at, others = f.others, zones = f.zones, zoneBy = f.zoneBy, header = f.header, eventOver = f.eventOver,   -- (26.52.37)
            -- (0.35.950: for the tidy list, Tidy.lua)
            parked = f.parked, had = f.had, placed = f.placed, steps = f.steps, dungeon = f.dungeon, battleground = f.battleground,
            deliver = f.deliver, tough = f.tough, aside = f.aside, handTo = f.handTo, handZone = f.handZone, onRoute = f.onRoute, myCont = f.myCont,
            purpose = f.purpose, modeWhy = f.modeWhy, short = short, stand = f.stand, standWhy = f.standWhy, over = f.over,   -- (26.52.13)
            heldAt = f.heldAt, heldWhy = f.heldWhy, heldTo = f.heldTo, nextRun = f.nextRun, gone = f.gone }   -- (ForNow.lua)
    end
    return QR.Sort(rows)
end

-------------------------------------------------------------------------------
-- Dropping a quest (only when you press Drop, and say yes)
-------------------------------------------------------------------------------
-- (Stands in the tests for the game's calls, so a test never abandons anything.)
function QR.GameAbandon(id)
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
        C_QuestLog.SetSelectedQuest(id)
        C_QuestLog.SetAbandonQuest()
        C_QuestLog.AbandonQuest()
        return true
    end
    local idx = C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id)
    if idx and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
        SelectQuestLogEntry(idx); SetAbandonQuest(); AbandonQuest()
        return true
    end
    return false
end
-- quiet: whoever asks says it, for several at once (ForNow.lua)
function QR.Abandon(id, title, quiet)   -- (26.51.47: in a fight too; the game lets a quest be dropped then)
    local ok, done = pcall(QR.GameAbandon, id)
    if ok and done then
        if not quiet then ns:Print("Dropped " .. tostring(title or id) .. ".") end
        ns:Log("quests", "quest log review: dropped " .. tostring(title) .. " [" .. tostring(id) .. "]")
        return true
    end
    ns:Print("Flow couldn't drop " .. tostring(title or id) .. ": drop it from the quest log.")
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "quests", "drop", "abandoning a quest failed") end
    return false
end
-- The question first (Flow's own menu: never the game's popup list, which add-on code taints).
function QR.DropItems(row)
    return {
        { title = true, text = "Drop " .. tostring(row.title) .. "?" },
        { text = "|cff999999" .. tostring(row.why) .. "|r", disabled = true },
        { text = "|cff999999" .. tostring(row.more or "") .. "|r", disabled = true, more = true },
        { text = "Yes, drop it", func = function() if QR.Abandon(row.id, row.title) then C_Timer.After(0.5, function() pcall(QR.Refresh) end) end end },
        { text = "No, keep it", func = function() end },
    }
end
function QR.AskDrop(row)
    if not row then return end
    ns.menu:Open(QR.DropItems(row))
end

-------------------------------------------------------------------------------
-- Flow Quest Log (the window)
--
-- (0.35.806) Two views, a tab each: Your quests (the quests in your log, as
-- before) and Zones (every quest Flow knows of in the zones picked, and why
-- each is or isn't on your route: ZoneQuests.lua). A header over each column:
-- click one to show only some of its values (the Quest header sorts).
-- (0.35.811) Every header's menu works one way: "Show all" starts ticked;
-- ticking a value shows only it (Show all unticks itself); each further tick
-- adds to it; Show all ticked again shows everything, and unticked again shows
-- only what's ticked. The Zone header has "This zone" over it, the tick at the
-- window's top (QuestHere.lua); in Zones its Show all is your questing zones. What you point at is said in the panel at the
-- window's foot, not a tooltip (a tooltip grew over the world map).
-- (26.52.37) Your quests are grouped by where you do them next, under headings that fold (QuestGroups.lua).
-- The Quest header's other sorts give the flat list.
-------------------------------------------------------------------------------
local frame
QR.offset = 0
QR.only = nil   -- { [questID] = true }: just these (the quests left on a continent), or nil for all
QR.WAIT_TIP = "The quests in your log that can wait: too high, for a group, or for a dungeon or zone you haven't ticked. Pick which to drop; Flow puts each back on your route when it's time."
QR.DUNGEONS_TIP = "Flow Dungeon Map: the dungeon you're in, else the next one on your route, with its quests. Every other dungeon is at its left."
QR.view = "log"                          -- "log": Your quests; "zones": Zones
QR.filters = { log = {}, zones = {} }    -- [view][column] = { all = bool, set = { [value] = true } }; nil: show all
QR.zoneState = nil                       -- the zones picked in the Zones view, the same way; nil: all of yours. (Neither counts while QR.hereOn)
QR.DEFAULT_SORT = { log = "place", zones = "what" }   -- (by zone: QuestGroups.lua)
QR.sortBy = { log = "place", zones = "what" }          -- (the log's is kept for this character: questReview.sort)
QR.onlyFolds = nil   -- (26.52.37) what's folded while only some quests are shown (GR.Folds)
QR.WIDTH = 750      -- (26.52.26: 30 more, for the Text link on each row)
QR.DETAILS_H = 160   -- (0.35.950: a line more, what you hold of the quest; 26.52.37: and its other zones; 26.53.140: its steps)
QR.onlyWords = nil   -- (0.35.950) the summary line while QR.only is set by another view (Tidy.lua); nil: the quests left behind
QR.COLS = { "word", "log", "title", "zone", "badge", "level" }
QR.HEADS = { word = "What", log = "Log", title = "Quest", zone = "Zone", badge = "Line", level = "Lv" }
QR.HEAD_TIPS = {
    word = "What to do with each quest. Click: show only some.",
    log = "In log: a quest you have now. Ready: one to hand in. Click: show only some.",
    title = "Click: by zone, in the order your route goes, or by what to do, level, name or zone.",
    zone = "Where a quest's next step is, or the dungeon it's for. \"from\": only where it was taken is known. \"maybe\": only what the quest data says. Click: show only some zones.",
    badge = "D: a dungeon's quest. 2/10: its place in its quest line: green, the part you're on; white, the next part; grey, done or a later part. Click: show only some.",
    level = "The quest's level. Click: only those below, at or above yours.",
}
QR.BANDS = { below = "Below your level", at = "Your level (2 either side)", above = "Above your level", none = "No level" }
QR.BAND_ORDER = { "below", "at", "above", "none" }
QR.LINES = { on = "The part you're on", next = "The next part of a quest line", later = "A later part", done = "A part you've done",
    alone = "On its own", dungeon = "A dungeon's" }
QR.LINE_ORDER = { "on", "next", "later", "done", "alone", "dungeon" }
QR.LOGS = { ready = "Ready to hand in", log = "In your log, not finished", other = "Not in your log" }
QR.LOG_ORDER = { "ready", "log", "other" }
QR.SORTS = { { "place", "By zone (headings)", "log" }, { "route", "The order your route goes", "log" }, { "what", "What to do" }, { "level", "Level" }, { "name", "Name" }, { "zone", "Zone" } }
QR.MAP_LINK = "Map"
QR.LINK = { 0.35, 0.7, 1 }   -- a link's colour (Map, Text)
QR.ZONE_W = 124

-- Pure: a word's text and colour, either view's.
function QR.WordText(w)
    local ZQ = ns.zoneQuests
    return QR.WORDS[w] or ns.questGroups.WORDS[w] or (ZQ and ZQ.WORDS[w]) or tostring(w)
end
function QR.WordColor(w, view)
    local ZQ = ns.zoneQuests
    return (view == "log" and ns.questGroups.COLORS[w]) or QR.COLORS[w] or (ZQ and ZQ.COLORS[w]) or "ffffffff"
end
-- Pure: a row's word in a view. In Your quests a finished quest is one to hand in ("Hand in"), as the headings and the
-- line at the top count it; the Zones view has its own words.
function QR.What(row, view)
    if view == "log" then return ns.questGroups.KindOf(row) end
    return row.word
end
local function whatWords(row, view)
    if row.light then return "" end   -- (the search's: still being worked out)
    local w = QR.What(row, view)
    return "|c" .. QR.WordColor(w, view) .. QR.WordText(w) .. "|r"
end
-- Pure: a level next to yours: below, at (2 either side), above, or none.
function QR.Band(level, my)
    if not (level and my) then return "none" end
    if level < my - 2 then return "below" end
    if level > my + 2 then return "above" end
    return "at"
end
-- Pure: a row's value in a column, for its filter.
function QR.ValueOf(row, col, my, view)
    if col == "word" then return QR.What(row, view) end
    if col == "zone" then return row.zone or "?" end
    if col == "badge" then return row.badge == "D" and "dungeon" or (row.line and row.line.state) or (row.badge and "later") or "alone" end
    if col == "level" then return QR.Band(row.level, my) end
    if col == "log" then return row.complete and "ready" or (row.inLog and "log" or "other") end
end
-- Pure: the Log column's words for a row.
function QR.LogMark(row)
    if row.complete then return "|cffffd200Ready|r" end
    if row.inLog then return "|cff66dd66In log|r" end
    return ""
end

-------------------------------------------------------------------------------
-- Filters: one pattern for every header (0.35.811)
-------------------------------------------------------------------------------
-- Pure: a filter's state after ticking a value: Show all on -> only that value; otherwise it's ticked or
-- unticked, and nothing ticked is Show all again. st: { all, set } or nil (Show all).
function QR.PickValue(st, v)
    st = st or { all = true, set = {} }
    if st.all then
        st.all, st.set = false, { [v] = true }
    else
        if st.set[v] then st.set[v] = nil else st.set[v] = true end
        if not next(st.set) then st.all = true end
    end
    return st
end
-- Pure: ticking Show all: on -> everything (the ticks are kept for later); off -> only what's ticked (with
-- nothing ticked, it stays on: there'd be nothing to show).
function QR.PickAll(st)
    st = st or { all = true, set = {} }
    if st.all then
        if next(st.set) then st.all = false end
    else
        st.all = true
    end
    return st
end
-- Pure: is Show all on? Is a value's tick on (Show all on: none are)?
function QR.AllOn(st) return st == nil or st.all == true end
function QR.Ticked(st, v) return st ~= nil and not st.all and st.set[v] == true end

-- Is a value shown? Show all: all (in Zones, What's Show all leaves out the quests that will never be yours).
function QR.IsShown(view, col, v)
    local st = QR.filters[view] and QR.filters[view][col]
    if not QR.AllOn(st) then return st.set[v] == true end
    if view == "zones" and col == "word" then return not ns.zoneQuests.HIDDEN[v] end
    return true
end
function QR.Filtered(view, col)
    if view == "zones" and col == "zone" then return not QR.AllOn(QR.zoneState) end
    return not QR.AllOn(QR.filters[view][col])
end
-- Does a row pass every column's filter? (The Zone header's goes with the ticks: QH.Keep. In Zones it picks the zones.)
-- as: the view whose words the row has, when that's another (the search lists both kinds: QuestSearch.lua).
function QR.Passes(row, view, my, as)
    for _, col in ipairs(QR.COLS) do
        if col ~= "title" and col ~= "zone" and not QR.IsShown(view, col, QR.ValueOf(row, col, my, as or view)) then
            return false
        end
    end
    return true
end
-- The values a column offers: { value, text, n }, from every row (not only those shown). A quest is counted in every
-- zone it's in (26.52.91).
function QR.Values(rows, col, my)
    local n, names = {}, {}
    for _, r in ipairs(rows or {}) do
        if col == "zone" then
            for v, z in pairs(ns.questHere.ZonesOf(r)) do n[v], names[v] = (n[v] or 0) + 1, names[v] or z.name end
        else
            local v = QR.ValueOf(r, col, my, QR.view)
            if v ~= nil then n[v] = (n[v] or 0) + 1 end
        end
    end
    local order
    if col == "word" then order = (QR.view == "zones" and ns.zoneQuests.ORDER) or ns.questGroups.KINDS
    elseif col == "level" then order = QR.BAND_ORDER
    elseif col == "badge" then order = QR.LINE_ORDER
    elseif col == "log" then order = QR.LOG_ORDER end
    local out = {}
    local function add(v)
        local text = (col == "word" and QR.WordText(v)) or (col == "level" and QR.BANDS[v]) or (col == "badge" and QR.LINES[v])
            or (col == "log" and QR.LOGS[v]) or names[v] or tostring(v)
        out[#out + 1] = { value = v, text = text, n = n[v] or 0 }
    end
    if order then
        for _, v in ipairs(order) do if n[v] then add(v) end end
    else
        for v in pairs(n) do add(v) end
        table.sort(out, function(a, b) return tostring(a.text) < tostring(b.text) end)
    end
    return out
end
-- (26.52.91) A zone picked, or Show all: "This zone" is off. A pick under What: "Worth dropping" is.
local function picked(view, col)
    QR.offset = 0
    ns.questSearch.FilterPicked()
    if col == "zone" then ns.questHere.Picked() end
    if col == "word" and QR.dropOn then
        ns.questHere.EndDrop(view)
        pcall(QR.Refresh)
    end
end
function QR.PickFilter(view, col, v)
    QR.filters[view][col] = QR.PickValue(QR.filters[view][col], v)
    picked(view, col)
end
function QR.PickFilterAll(view, col)
    if not (col == "zone" and QR.hereOn) then QR.filters[view][col] = QR.PickAll(QR.filters[view][col]) end   -- (from This zone: all)
    picked(view, col)
end

-- The Zones view's zones: the one you're in, those picked, or all of yours (QuestHere.lua).
function QR.ZonesNow() return (ns.questHere.Zones()) end
function QR.PickZone(zone)
    QR.zoneState = QR.PickValue(QR.zoneState, zone)
    picked("zones", "zone")
    pcall(QR.Refresh)
end
function QR.PickZoneAll()
    if not QR.hereOn then QR.zoneState = QR.PickAll(QR.zoneState) end
    picked("zones", "zone")
    pcall(QR.Refresh)
end
function QR.PickHere() ns.questHere.SetHere(not QR.hereOn) end
-- The headers' own row for the tick at the top.
local function hereItem()
    local here = ns.questHere.Now()
    return { text = "This zone" .. (here and (" (" .. here.name .. ")") or ""), stay = true, here = true, checked = QR.hereOn,
        tip = "The tick at the top: the zone you're in, wherever you go. Tick a zone below to look at it instead.",
        func = QR.PickHere,
        refresh = function(it) it.checked = QR.hereOn end }
end
-- Pure: the same zones?
function QR.SameZones(a, b)
    for z in pairs(a or {}) do if not (b and b[z]) then return false end end
    for z in pairs(b or {}) do if not (a and a[z]) then return false end end
    return true
end
local function byName(set)
    local ZQ, out = ns.zoneQuests, {}
    for z in pairs(set or {}) do out[#out + 1] = z end
    table.sort(out, function(a, b) return tostring(ZQ.NameOf(a)) < tostring(ZQ.NameOf(b)) end)
    return out
end

-- The Zone header's menu in Zones: this zone, all your questing zones (its Show all), each of them and those ticked,
-- then every zone with quests, by continent (each continent a row that opens beside the menu).
function QR.ZoneItems()
    local ZQ, N = ns.zoneQuests, ns.nav
    local here = ZQ.Here()
    local mine = N and N.SelectedZones and N.SelectedZones() or {}
    local items = { { title = true, text = "Zones to look at",
        tipLines = { "Zones to look at", "Every quest Flow knows of in the zones you tick: in your log, to pick up, done, and why the others aren't on your route." } } }
    items[#items + 1] = hereItem()
    local function all() return not QR.hereOn and QR.AllOn(QR.zoneState) end
    items[#items + 1] = { text = "All your questing zones", stay = true, all = true, checked = all(),
        tip = "Every quest of your questing zones and the one you're in. The same as unticking This zone at the top.",
        func = QR.PickZoneAll,
        refresh = function(it) it.checked = all() end }
    local seen = {}
    local function entry(list, zone)
        if not zone or seen[zone] then return end
        seen[zone] = true
        local note = (zone == here and " (you're here)") or ""
        if mine[zone] then note = note .. " (one of your zones)" end
        list[#list + 1] = { text = ZQ.NameOf(zone) .. note, stay = true, checked = QR.Ticked(QR.zoneState, zone), zone = zone,
            tip = "Ticked: its quests are listed." .. (mine[zone] and "" or " Not one of your questing zones: Flow plans none of its quests (/flow zones)."),
            func = function() QR.PickZone(zone) end,
            refresh = function(it) it.checked = QR.Ticked(QR.zoneState, zone) end }
    end
    entry(items, here)
    for _, z in ipairs(byName(QR.zoneState and QR.zoneState.set)) do entry(items, z) end
    for _, z in ipairs(byName(mine)) do entry(items, z) end
    if not ZQ.index then
        items[#items + 1] = { text = "|cff888888Looking through the quest data: open this again in a moment|r", disabled = true }
        ZQ.BuildIndex()
        return items
    end
    local p = N and N.PlayerPos and N:PlayerPos()
    local myCont = p and p.cont
    local conts, order = {}, {}
    for _, zone in ipairs(ZQ.Zones()) do
        if not seen[zone] then
            local c = ZQ.ContOf(zone)
            local key = c == nil and "?" or c
            if not conts[key] then conts[key] = {}; order[#order + 1] = key end
            entry(conts[key], zone)
        end
    end
    local W = ns.whereNext
    table.sort(order, function(a, b)
        if (a == myCont) ~= (b == myCont) then return a == myCont end
        return tostring(a) < tostring(b)
    end)
    for _, key in ipairs(order) do
        items[#items + 1] = { title = true, text = (W and W.CONTINENTS and W.CONTINENTS[key]) or "Elsewhere" }
        for _, e in ipairs(conts[key]) do items[#items + 1] = e end
    end
    return items
end

-- How a view is sorted, from wherever it's chosen: the Quest header, or the tick "By zone" (QuestHere.lua).
function QR.SetSort(view, key)
    QR.sortBy[view] = key
    if view == "log" then ns.db.questReview.sort = key end
    QR.offset = 0
    QR.Paint()
end
-- The Quest header's menu: how the rows are sorted.
function QR.SortItems()
    local view = QR.view
    local items = { { title = true, text = "Sort by" } }
    for _, s in ipairs(QR.SORTS) do
        local key = s[1]
        if not s[3] or s[3] == view then   -- (s[3]: that view's only)
            items[#items + 1] = { text = s[2], radio = true, stay = true, checked = QR.sortBy[view] == key, sort = key,
                func = function() QR.SetSort(view, key) end,
                refresh = function(it) it.checked = QR.sortBy[view] == key end }
        end
    end
    return items
end
-- Pure: rows sorted by a key ("what" keeps the order they came in).
function QR.SortRows(rows, by)
    if by == "what" or not by then return rows end
    local out = {}
    for i, r in ipairs(rows) do out[i] = r end
    if by == "route" then table.sort(out, ns.questGroups.RouteBefore) return out end
    table.sort(out, function(a, b)
        local x, y
        if by == "level" then x, y = a.level or 0, b.level or 0
        elseif by == "zone" then x, y = tostring(a.zoneName or "~"), tostring(b.zoneName or "~")
        else x, y = tostring(a.title), tostring(b.title) end
        if x ~= y then return x < y end
        return tostring(a.title) < tostring(b.title)
    end)
    return out
end

-- A header's menu: Show all, then a tick for each value.
function QR.HeaderItems(col)
    if col == "title" then return QR.SortItems() end
    if QR.view == "zones" and col == "zone" then return QR.ZoneItems() end
    local view = QR.view
    local values = QR.Values(frame and frame.list or {}, col, UnitLevel("player"))
    local items = { { title = true, text = QR.HEADS[col], tipLines = { QR.HEADS[col], QR.HEAD_TIPS[col] } } }
    if col == "zone" then items[#items + 1] = hereItem() end
    local function all() return QR.AllOn(QR.filters[view][col]) and not (col == "zone" and QR.hereOn) end
    items[#items + 1] = { text = (view == "zones" and col == "word") and "Show all (but those never yours)" or "Show all",
        stay = true, all = true, checked = all(),
        func = function() QR.PickFilterAll(view, col); QR.Paint() end,
        refresh = function(it) it.checked = all() end }
    for _, e in ipairs(values) do
        local v = e.value
        items[#items + 1] = { text = string.format("%s (%d)", e.text, e.n), stay = true, checked = QR.Ticked(QR.filters[view][col], v), value = v,
            func = function() QR.PickFilter(view, col, v); QR.Paint() end,
            refresh = function(it) it.checked = QR.Ticked(QR.filters[view][col], v) end }
    end
    if #values == 0 then items[#items + 1] = { text = "|cff888888No quests to filter yet|r", disabled = true } end
    return items
end
function QR.HeaderClick(col)
    if col == "title" and ns.questSearch.On() then return end   -- (a search's order: best match first)
    ns.menu:Open(QR.HeaderItems(col))
end

-------------------------------------------------------------------------------
-- The details panel at the window's foot (what you point at)
-------------------------------------------------------------------------------
local function areaZone(area)
    local ZQ = ns.zoneQuests
    local z = area and ZQ.UiOf(area)
    if z then return ZQ.NameOf(z) end
    return area and ns.quests.ZoneName and ns.quests:ZoneName(area) or nil
end
-- (0.35.811) Pure but for the zone names: where a quest is taken and done, in words. p: ZQ.Places'.
--   carry(itemId) -> do you have one?
function QR.PlaceText(p, carry)
    if type(p) ~= "table" then return nil end
    local parts = {}
    local st = p.start
    local startZone = st and areaZone(st.area)
    if st and st.kind == "npc" then
        parts[#parts + 1] = string.format("Taken from %s%s.", tostring(st.name or "its giver"), startZone and (" in " .. startZone) or "")
    elseif st and st.kind == "object" then
        parts[#parts + 1] = string.format("Started at %s%s.", tostring(st.name or "an object"), startZone and (" in " .. startZone) or "")
    elseif st and st.kind == "item" then
        local has = carry and st.itemId and carry(st.itemId)
        parts[#parts + 1] = string.format("Started from an item%s: %s%s.", has and " you carry" or "", tostring(st.itemName or "an item"),
            (not has and st.dropName) and string.format(" (it drops from %s%s)", st.dropName, startZone and (" in " .. startZone) or "") or "")
    end
    local work = areaZone(p.work)
    if work then parts[#parts + 1] = "Its objectives are in " .. work .. "." end
    local filed = areaZone(p.filed)
    if filed and filed ~= work and filed ~= startZone then parts[#parts + 1] = "The quest data files it under " .. filed .. "." end
    return #parts > 0 and table.concat(parts, " ") or nil
end
-- The panel's lines for a row.
function QR.DetailLines(r)
    local lines = {}
    lines[1] = "|cffffffff" .. tostring(r.title) .. "|r" .. (r.level and string.format("  |cff999999level %d%s|r", r.level,
        (r.minLevel and r.minLevel > 0 and not r.inLog) and string.format(", from level %d", r.minLevel) or "") or "")
        .. (r.inLog and "  " .. QR.LogMark(r) or "")
    lines[2] = whatWords(r, ns.questSearch.As(r) or QR.view) .. ": " .. tostring(r.why)
        .. (r.long and (" |cffbbbbbb" .. r.long .. "|r") or "") .. (r.more and (" |cffbbbbbb" .. r.more .. "|r") or "")
    local only = ns.onlyQuest.Said(r.id)   -- (26.53.125: it's your whole route: where to go first, or what it waits for)
    if only then lines[2] = ns.theme:ModeText("custom", only) end
    local function carry(id) return (tonumber(ns.api and ns.api.Count and ns.api.Count(id) or 0) or 0) > 0 end
    local okP, place = pcall(QR.PlaceText, r.places, carry)
    local where = okP and place or (r.zoneName and ("In " .. tostring(r.zoneName) .. ".")) or nil
    local about = ns.questGroups.RowWords(r)   -- (26.52.37: its other zones, and a place that isn't known)
    if about then where = about .. (okP and place and (" " .. place) or "") end
    local line = r.badge == "D" and "A dungeon's quest." or (r.line and QR.LineText(r.line, r.lineFirst)) or "On its own: no quest line."
    -- (26.53.140) Its steps with their places, start to hand-in (QuestTip.lua), where one sentence named two zones.
    local steps = ns.questTip.Lines(r.id, { max = 3, hint = false })
    if #steps > 0 then where = about end
    lines[3] = "|cff999999" .. (where and (where .. " ") or "") .. line .. "|r"
    for _, l in ipairs(steps) do lines[#lines + 1] = l end
    -- (26.53.38) What it has you do first, as its step says it: "Use Fresh Carcass at the Flame of Uzel, then kill Frostmaw."
    local okH, how = pcall(ns.howTo.Say, r.id)
    if okH and how then lines[#lines + 1] = "|cffffffff" .. how .. "|r" end
    -- (0.35.950) What you hold of it, bags and bank, and what dropping it frees (Tidy.lua).
    local okT, held = pcall(function() return ns.tidy and ns.tidy.RowLine and ns.tidy.RowLine(r) end)
    if okT and held then lines[#lines + 1] = "|cffd0c080" .. held .. "|r" end
    lines[#lines + 1] = "|cff777777Click: its steps, its quest line and its text.  Right-click: only this quest, and more." .. (r.map and "  Map: open the map on its zone; with the map open, pointing at a quest marks its places." or "") .. "|r"
    return lines
end
function QR.ShowDetails(lines)
    if not (frame and frame.details) then return end
    QR.saidOnly = nil
    frame.details:SetText(type(lines) == "table" and table.concat(lines, "\n") or tostring(lines or ""))
end
QR.DETAILS_HINT = "|cff888888Point at a quest: the whole reason shows here, and with the world map open its places are marked on the map.|r"

-------------------------------------------------------------------------------
-- Show on map (0.35.811): a link that opens the world map on a zone. Flow never runs the map itself: the
-- game's own button opens it (MapOpen.lua), and with the map open the map's own bar turns it to the zone.
-------------------------------------------------------------------------------
local function mapLink(parent, label)
    local b = CreateFrame("Button", nil, parent)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT")
    b.text:SetText(label)
    b.text:SetTextColor(QR.LINK[1], QR.LINK[2], QR.LINK[3])
    b:SetSize(math.max(20, b.text:GetStringWidth() + 2), 14)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        QR.ShowDetails(self.map and ("Opens the world map on " .. tostring(ns.zoneQuests.NameOf(self.map)) .. ". With the map open, pointing at a quest marks its places on it.") or "")
        if self.map and ns.mapOpen and ns.mapOpen.Arm then
            pcall(ns.mapOpen.Arm, self, "map", nil, function() QR.AfterMap(self) end, nil, self.map)
        end
    end)
    b:SetScript("OnLeave", function(self) self.text:SetTextColor(QR.LINK[1], QR.LINK[2], QR.LINK[3]) end)
    b:SetScript("OnClick", function(self) QR.MapClick(self) end)
    return b
end
-- The link's own click (the game's button didn't take it: in a fight, or the map shows that zone already).
function QR.MapClick(link)
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then
        ns:Print("press M: Flow marks the quest's places on your map.")
    end
    QR.AfterMap(link)
end
function QR.AfterMap(link)
    local row = link and link:GetParent() and link:GetParent().row
    if row and ns.questPlaces then C_Timer.After(0.2, function() pcall(ns.questPlaces.Show, row.id) end) end
end

-- (26.53.125) A row's right-click menu: that of any quest (StepMenu.lua). "I can't like right click on it and say take me there."
function QR.RowItems(row)
    local OQ = ns.onlyQuest
    local items = ns.stepMenu.ForQuest(row.id, { title = tostring(row.title), inList = true, open = function() QR.RowClick(row) end,
        after = function(again)
            -- (Again, a moment later: only while the panel still says it.)
            if again and QR.saidOnly ~= row.id then return end
            QR.ShowDetails(QR.DetailLines(row))
            QR.saidOnly = OQ.Is(row.id) and row.id or nil
        end })
    local bank = row.had and ns.bankFetch.MenuItem(row.id)   -- (26.53.137: its bank step, when you skipped that)
    if bank then table.insert(items, 2, bank) end
    items[#items + 1] = { text = "Its quest line (Flow Quest Line)", func = function() ns.questLine:Show(row.id) end }
    if row.away then   -- (dropped for now: ForNow.lua)
        items = { items[1], { text = "|cff999999" .. tostring(row.why) .. "|r", disabled = true },
            { text = "Take it again now", tip = "On your route again, whatever it waits for.", func = function() ns.forNow.BringBack(row.id); QR.Refresh() end },
            { text = "Forget it", tip = "Flow no longer remembers that you dropped it: it's a quest like any other.", func = function() ns.forNow.Forget(row.id); QR.Refresh() end } }
    end
    if row.inLog and ns.forNow.May(row.id) then
        items[#items + 1] = { text = "Drop it for now...", opens = true, tip = "Flow puts it back on your route when it's time.", func = function() ns.forNowWindow.Show(row.id) end }
    end
    if row.inLog then items[#items + 1] = { text = "Drop it...", opens = true, tip = "Asks first.", func = function() QR.AskDrop(row) end } end
    return items
end
function QR.RowMenu(row) if row then ns.menu:Open(QR.RowItems(row)) end end

local function rowEnter(self)
    local r, g = self.row, self.group
    if g then QR.ShowDetails(ns.questGroups.DetailLines(g, ns.questGroups.Folded(g, ns.questGroups.Folds()))) return end
    if not r then return end
    QR.ShowDetails(QR.DetailLines(r))
    if ns.questPlaces and WorldMapFrame and WorldMapFrame:IsShown() then pcall(ns.questPlaces.Show, r.id) end
    -- (26.53.256) And its step on your route, as the Flow Router's row shows it; gone when the mouse leaves.
    QR.hover:Enter(self)
    if ns.mapOverlay.QuestSteps(r.id)[1] then QR.lit = true; ns.mapOverlay.PointAtQuest(r.id) else QR.OffMap() end
end
function QR.OffMap() if QR.lit then QR.lit = nil; ns.mapOverlay.HoverClear() end end
QR.hover = ns.hoverList.New("Flow Quest Log", function() QR.OffMap() end)

-- A row clicked: Flow Quest Line on its quest. (QuestText.lua: with this window open, the quest beside the list instead.)
function QR.RowClick(row)
    if row and ns.questLine then ns.questLine:Show(row.id) end
end

-- The columns of a row (or of the header row), from the right: drop, map, text, level, line, zone; then what,
-- log, and the quest.
local function columns(b, make)
    b.word = make("word", 72, "LEFT", b, "LEFT", 2)
    b.logCol = make("log", 40, "LEFT", b.word, "RIGHT", 2)
    b.dropCol = make("drop", 44, "RIGHT", b, "RIGHT", 0)
    b.mapCol = make("map", 26, "RIGHT", b.dropCol, "LEFT", -4)
    b.textCol = make("read", 26, "RIGHT", b.mapCol, "LEFT", -4)   -- (26.52.26: the quest's text, QuestText.lua)
    b.lv = make("level", 22, "RIGHT", b.textCol, "LEFT", -4)
    b.badge = make("badge", 36, "RIGHT", b.lv, "LEFT", -4)
    b.zone = make("zone", QR.ZONE_W, "RIGHT", b.badge, "LEFT", -6)
    b.text = make("title", nil, "LEFT", b.logCol, "RIGHT", 4)
    b.text:SetPoint("RIGHT", b.zone, "LEFT", -6, 0)
end
-- (26.52.45) A tree while the quests are grouped: a quest's row, and the headers over it, start in from its heading's
-- words. The headings name the zones, so the Zone column is gone from the rows and its header stands over the
-- headings, at the left. The columns on the right stay where they are. The flat list: as columns() has it.
-- b: a row, or the headers' own (head = true).
function QR.Lay(b, tree, head)
    if b.tree == tree then return end
    b.tree = tree
    local x = tree and ns.questGroups.ROW_X or 2
    b.word:ClearAllPoints()
    b.word:SetPoint("LEFT", b, "LEFT", x, 0)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b.logCol, "RIGHT", 4, 0)
    b.text:SetPoint("RIGHT", tree and b.badge or b.zone, "LEFT", -6, 0)
    if head then
        b.zone:ClearAllPoints()
        if tree then b.zone:SetPoint("LEFT", b, "LEFT", 2, 0) else b.zone:SetPoint("RIGHT", b.badge, "LEFT", -6, 0) end
        b.zone:SetWidth(tree and x - 4 or QR.ZONE_W)
    end
end

local function paintTab(t, on)
    local bar, o = ns.theme.BAR, ns.theme.arrow
    if on then t.bg:SetColorTexture(o[1] * 0.45, o[2] * 0.45, o[3] * 0.45, 0.95)
    else t.bg:SetColorTexture(bar[1], bar[2], bar[3], bar[4]) end
    t.text:SetTextColor(on and 1 or 0.75, on and 0.82 or 0.75, on and 0 or 0.75)
end

local VIEWS = {
    { "log", "Your quests", "The quests in your log, and what to do with each." },
    { "zones", "Zones", "Every quest Flow knows of in a zone (the one you're in; untick This zone for all your questing zones, or pick some in the Zone header): "
        .. "in your log, to pick up, done, and why each of the others isn't on your route. Am I done here?" },
}
QR.ZONE_LINES = 3
local TOP_ROWS = 132   -- where the rows start (26.52.91: 24 more, for the ticks)

local function build()
    local f = CreateFrame("Frame", "FlowQuestLog", UIParent)
    f:SetSize(QR.WIDTH, TOP_ROWS + QR.ROWS * QR.ROW_H + QR.DETAILS_H + 40)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Quest Log", "Interface\\Icons\\INV_Misc_Note_01")
    f:EnableMouse(true)
    local p = ns.db.questReview.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.questReview end, "point"), true)
    tinsert(UISpecialFrames, "FlowQuestLog")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f:HookScript("OnHide", function()
        QR.OffMap()
        if ns.questPlaces then pcall(ns.questPlaces.Clear) end
    end)
    -- The two views, a tab each.
    f.tabs = {}
    for i, e in ipairs(VIEWS) do
        local t = CreateFrame("Button", nil, f)
        t:SetSize(110, 20)
        t:SetPoint("TOPLEFT", 10 + (i - 1) * 116, -30)
        t.bg = t:CreateTexture(nil, "BACKGROUND"); t.bg:SetAllPoints()
        t.hl = t:CreateTexture(nil, "HIGHLIGHT"); t.hl:SetAllPoints(); t.hl:SetColorTexture(1, 1, 1, 0.1)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetPoint("CENTER"); t.text:SetText(e[2])
        t.view, t.label, t.tip = e[1], e[2], e[3]
        t:SetScript("OnClick", function(self) QR.SetView(self.view) end)
        t:SetScript("OnEnter", function(self) QR.ShowDetails({ "|cffffffff" .. self.label .. "|r", self.tip }) end)
        f.tabs[e[1]] = t
    end
    -- (26.52.81) "Above the flow quest log, if we had the flow dungeon quests or flow dungeon map": one click there from here.
    f.dungeons = ns.theme.PanelButton(f, "Dungeons", 90, 20)
    f.dungeons:SetPoint("TOPRIGHT", -10, -30)
    f.dungeons:SetScript("OnClick", function() ns.dungeonMap:Open(nil, "quests") end)
    f.dungeons:HookScript("OnEnter", function() QR.ShowDetails({ "|cffffffffDungeons|r", QR.DUNGEONS_TIP }) end)
    -- The ticks (QuestHere.lua), and under the top lines what's elsewhere. The search box (QuestSearch.lua).
    ns.questHere.Build(f)
    ns.questSearch.Build(f)
    -- The top lines: Your quests' counts, or a line a zone with its Show on map link.
    f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", 10, -80); f.sum:SetPoint("TOPRIGHT", -10, -80)
    f.sum:SetHeight(30)
    f.sum:SetJustifyH("LEFT"); f.sum:SetJustifyV("TOP")
    f.zoneLines = {}
    for i = 1, QR.ZONE_LINES do
        local z = CreateFrame("Frame", nil, f)
        z:SetHeight(11)
        z:SetPoint("TOPLEFT", 10, -78 - (i - 1) * 11); z:SetPoint("TOPRIGHT", -10, -78 - (i - 1) * 11)
        z.map = mapLink(z, "Show on map")
        z.map:SetPoint("RIGHT", 0, 0)
        z.text = z:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        z.text:SetPoint("LEFT"); z.text:SetPoint("RIGHT", z.map, "LEFT", -8, 0)
        z.text:SetJustifyH("LEFT"); z.text:SetWordWrap(false)
        z:Hide()
        f.zoneLines[i] = z
    end
    -- The headers: click one to show only some of its values.
    local hr = CreateFrame("Frame", nil, f)
    hr:SetHeight(QR.ROW_H)
    hr:SetPoint("TOPLEFT", 8, -112); hr:SetPoint("TOPRIGHT", -8, -112)
    hr.bg = hr:CreateTexture(nil, "BACKGROUND"); hr.bg:SetAllPoints(); hr.bg:SetColorTexture(1, 1, 1, 0.06)
    f.heads = {}
    columns(hr, function(col, w, point, rel, relPoint, x)
        if col == "drop" or col == "map" or col == "read" then
            local s = CreateFrame("Frame", nil, hr)
            s:SetSize(w, QR.ROW_H - 2); s:SetPoint(point, rel, relPoint, x, 0)
            return s
        end
        local h = CreateFrame("Button", nil, hr)
        h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        h:SetHeight(QR.ROW_H - 2)
        if w then h:SetWidth(w) end
        h:SetPoint(point, rel, relPoint, x, 0)
        h.col = col
        h.hl = h:CreateTexture(nil, "HIGHLIGHT"); h.hl:SetAllPoints(); h.hl:SetColorTexture(1, 1, 1, 0.1)
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.text:SetAllPoints()
        h.text:SetJustifyH((col == "level" or col == "badge") and "RIGHT" or "LEFT")
        h.text:SetText(QR.HEADS[col])
        h:SetScript("OnClick", function(self) QR.HeaderClick(self.col) end)
        h:SetScript("OnEnter", function(self)
            local tip = QR.HEAD_TIPS[self.col]
            if QR.view == "zones" and self.col == "zone" then tip = "Click: the zones to look at (the zone you're in, all your questing zones, or those you tick)." end
            local find = ns.questSearch.On()
            if find and self.col == "title" then tip = "Best match first: names, then objectives, then the rest. Empty the box to sort them again."
            elseif not find and ns.questGroups.On() and self.col == "zone" then tip = "The headings: where each quest's next step is, or the dungeon it's for. Click: show only some zones." end
            QR.ShowDetails({ "|cffffffff" .. QR.HEADS[self.col] .. "|r", tip .. (QR.Filtered(QR.view, self.col) and "  |cffff8040Showing only some now.|r" or "") })
        end)
        f.heads[col] = h
        return h
    end)
    f.headRow = hr
    f.rows = {}
    for i = 1, QR.ROWS do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(QR.ROW_H - 1)
        b:SetPoint("TOPLEFT", 8, -TOP_ROWS - (i - 1) * QR.ROW_H)
        b:SetPoint("TOPRIGHT", -8, -TOP_ROWS - (i - 1) * QR.ROW_H)
        ns.hoverList.Cover(b, QR.ROW_H, QR.ROW_H - 1)   -- (no gap between rows to point at: HoverList.lua)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.14)   -- (26.53.152: plain to see over the lighter band)
        -- A quest in your log has a faint green ground in Zones: which ones am I on?
        b.mine = b:CreateTexture(nil, "BACKGROUND"); b.mine:SetAllPoints(); b.mine:SetColorTexture(0.3, 0.8, 0.3, 0.1); b.mine:Hide()
        columns(b, function(col, w, point, rel, relPoint, x)
            if col == "drop" then
                local d = CreateFrame("Button", nil, b, "UIPanelButtonTemplate")
                d:SetSize(w, QR.ROW_H - 2)
                d:SetPoint(point, rel, relPoint, x, 0)
                d:SetText("Drop")
                d:SetScript("OnClick", function(self) QR.AskDrop(self:GetParent().row) end)
                b.drop = d
                return d
            end
            if col == "map" then
                local m = mapLink(b, QR.MAP_LINK)
                m:SetPoint(point, rel, relPoint, x, 0)
                m:SetWidth(w)   -- (the header's width, not its word's: the columns before it stand under their headers)
                b.mapLink = m
                return m
            end
            if col == "read" then
                local l = QR.TextLink(b)
                l:SetPoint(point, rel, relPoint, x, 0)
                l:SetWidth(w)
                b.textLink = l
                return l
            end
            local font = (col == "word" or col == "badge") and "GameFontNormalSmall" or (col == "title" and "GameFontHighlightSmall") or "GameFontDisableSmall"
            local s = b:CreateFontString(nil, "OVERLAY", font)
            if w then s:SetWidth(w) end
            s:SetPoint(point, rel, relPoint, x, 0)
            s:SetJustifyH((col == "level" or col == "badge") and "RIGHT" or "LEFT")
            s:SetWordWrap(false)
            return s
        end)
        ns.questGroups.MakeHead(b)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            if self.group then ns.questGroups.Click(self.group)
            elseif button == "RightButton" then QR.RowMenu(self.row)
            else QR.RowClick(self.row) end
        end)
        b:SetScript("OnEnter", rowEnter)
        b:SetScript("OnLeave", function(self) QR.hover:Leave(self) end)
        b:Hide()
        f.rows[i] = b
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) QR.offset = (QR.offset or 0) - (delta or 0); QR.Paint() end)
    -- The details panel: what you point at, docked here (a tooltip grew over the world map).
    local d = CreateFrame("Frame", nil, f)
    d:SetPoint("TOPLEFT", 8, -TOP_ROWS - QR.ROWS * QR.ROW_H - 4)
    d:SetPoint("TOPRIGHT", -8, -TOP_ROWS - QR.ROWS * QR.ROW_H - 4)
    d:SetHeight(QR.DETAILS_H)
    d.bg = d:CreateTexture(nil, "BACKGROUND"); d.bg:SetAllPoints(); d.bg:SetColorTexture(1, 1, 1, 0.05)
    f.details = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.details:SetPoint("TOPLEFT", 6, -5); f.details:SetPoint("BOTTOMRIGHT", -6, 5)
    f.details:SetJustifyH("LEFT"); f.details:SetJustifyV("TOP")
    f.details:SetText(QR.DETAILS_HINT)
    f.detailPanel = d
    f.all = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.all:SetSize(140, 22)
    f.all:SetText("Show every quest")
    f.all:SetScript("OnClick", function() QR.only, QR.onlyWords = nil, nil; QR.Refresh() end)
    -- (26.52.49) Flow Planner: your route as a few stops, to change as you like (PlanView.lua).
    f.plan = ns.theme.PanelButton(f, "Flow Planner", 100, 22)
    f.plan:SetPoint("BOTTOMLEFT", 10, 10)
    -- Drop for now: what can wait (ForNowWindow.lua).
    f.wait = ns.theme.PanelButton(f, "Drop for now", 130, 22)
    f.wait:SetPoint("LEFT", f.plan, "RIGHT", 6, 0)
    f.wait:SetScript("OnClick", function() ns.forNowWindow.Show() end)
    f.wait:SetScript("OnEnter", function() QR.ShowDetails({ "|cffffffffDrop for now|r", QR.WAIT_TIP }) end)
    f.wait:SetScript("OnLeave", function() QR.ShowDetails(QR.DETAILS_HINT) end)
    f.all:SetPoint("LEFT", f.wait, "RIGHT", 6, 0)
    f.plan:SetScript("OnClick", function() ns.planView.Show() end)
    f.plan:SetScript("OnEnter", function() QR.ShowDetails({ "|cffffffffFlow Planner|r", ns.planView.TIP }) end)
    f.plan:SetScript("OnLeave", function() QR.ShowDetails(QR.DETAILS_HINT) end)
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:SetPoint("BOTTOMRIGHT", -12, 16)
    f:Hide()
    return f
end

-- The Zones view's top lines: a line a zone ("Thousand Needles: 3 left for you, ..."), at most three, each
-- with its Show on map link. -> { { zone, text } }, or a single line of words (nothing to list yet).
function QR.ZoneLines(shown)
    local ZQ, N = ns.zoneQuests, ns.nav
    local zones = byName(QR.ZonesNow())
    if #zones == 0 then return "Flow can't tell which zone you're in, and you have no questing zones: pick one in the Zone header." end
    if ZQ.noData then return "Flow reads each zone's quests from Questie's quest data: with Questie on, this view fills in." end
    local r = ZQ.result
    if not (r and QR.SameZones(r.zones, QR.ZonesNow())) then
        local names = {}
        for _, z in ipairs(zones) do names[#names + 1] = ZQ.NameOf(z) end
        return "Looking through the quests in " .. table.concat(names, ", ") .. "..."
    end
    local lines = {}
    for i, z in ipairs(zones) do
        local text = ZQ.Summary(ZQ.NameOf(z), r.counts[z], not (N and N.ZoneOn) or N.ZoneOn(z))
        if i == QR.ZONE_LINES and #zones > QR.ZONE_LINES then
            text = text .. string.format(" And %d more zones.", #zones - QR.ZONE_LINES)
        end
        lines[#lines + 1] = { zone = z, text = text }
        if i == QR.ZONE_LINES then break end
    end
    if frame and frame.list and #(shown or {}) < #frame.list and #lines < QR.ZONE_LINES then
        lines[#lines + 1] = { text = string.format("|cff888888Showing %d of %d (the headers choose).|r", #shown, #frame.list) }
    end
    return lines
end
-- (The words of the Zones view's top lines, for the tests and the log.)
function QR.ZonesSummary(shown)
    local lines = QR.ZoneLines(shown)
    if type(lines) == "string" then return lines end
    local out = {}
    for _, l in ipairs(lines) do out[#out + 1] = l.text end
    return table.concat(out, "\n")
end

function QR.Paint()
    local f = frame
    if not f then return end
    local view, my = QR.view, UnitLevel("player")
    -- (26.52.91) Your own quests: those the ticks and the Zone header leave (QuestHere.lua). Then the other headers.
    local QH, rows, here = ns.questHere, {}, nil
    local kept, split = f.list or {}, {}
    -- (26.53.117) Something in the search box: its own list, with every filter set aside, or over them (QuestSearch.lua).
    local QS = ns.questSearch
    local find = QS.On()
    local bare = find and not QS.withFilters
    if find then kept = {}
    elseif view == "log" or QR.dropOn then
        here = QH.Now()
        local picks = QR.filters.log.zone
        if view == "zones" then picks = QR.zoneState end
        kept, split = QH.Keep(kept, { only = QR.only, drop = QR.dropOn, hereOn = QR.hereOn, here = here, picks = picks })
    end
    for _, r in ipairs(kept) do if QR.Passes(r, view, my) then rows[#rows + 1] = r end end
    -- (26.52.37) f.shown: the quests, in the order they're listed (a folded heading's too); f.lines: what's on the
    -- list, headings and quests ({ group } | { row }).
    local GR = ns.questGroups
    local lines, groups
    if find then
        lines, rows = QS.List(f, view, my)
    elseif view == "log" then
        lines, rows, groups = GR.Arrange(rows)
    else
        rows, lines = QR.SortRows(rows, QR.sortBy[view]), {}
        for i, r in ipairs(rows) do lines[i] = { row = r } end
    end
    f.shown, f.lines, f.groups = rows, lines, groups
    for v, t in pairs(f.tabs) do paintTab(t, v == view and not find) end
    for col, h in pairs(f.heads) do
        local on = not bare and (QR.Filtered(view, col) or (col == "title" and not find and QR.sortBy[view] ~= QR.DEFAULT_SORT[view]))
        h.text:SetText((on and "|cffff8040" or "") .. QR.HEADS[col] .. (on and "|r" or ""))
    end
    for _, z in ipairs(f.zoneLines) do z:Hide() end
    QH.Paint(f, split, #rows)
    local searching = QS.PaintTop(f, view)   -- (its words, when there's something in the box)
    if searching then
        f.sum:SetText(searching)
    elseif QR.dropOn then
        f.sum:SetText(QH.DropLine(f.dropN or 0, #(f.list or {})))
    elseif view == "zones" then
        local tops = QR.ZoneLines(rows)
        if type(tops) == "string" then
            f.sum:SetText(tops)
        else
            f.sum:SetText("")
            for i, l in ipairs(tops) do
                local z = f.zoneLines[i]
                if z then
                    z.text:SetText(l.text)
                    z.map.map = l.zone
                    z.map:SetShown(l.zone ~= nil)
                    z:Show()
                end
            end
        end
    else
        f.sum:SetText(QR.only and (QR.onlyWords or string.format("The quests you left behind that could be dropped: %d.", #rows))
            or GR.TotalWords(f.list or {}))   -- (26.52.45: in the headings' own words and counts)
    end
    f.all:SetShown(view == "log" and QR.only ~= nil and not find)
    f.plan:SetShown(view == "log")
    local wait = f.waitN or 0
    f.wait:SetShown(view == "log" and wait > 0)
    f.wait:SetText(string.format("Drop for now (%d)", wait))
    QR.offset = math.max(0, math.min(QR.offset or 0, #lines - QR.ROWS))
    f.more:SetText(#lines > QR.ROWS and string.format("%s%d-%d of %d: scroll for more", groups and #groups > 0 and "Lines " or "", QR.offset + 1,
        math.min(#lines, QR.offset + QR.ROWS), #lines) or "")
    local tree = groups ~= nil and GR.On()
    GR.PaintBrackets(f, tree and GR.Brackets(lines, QR.offset, QR.ROWS) or {})
    QR.Lay(f.headRow, tree, true)
    for i = 1, QR.ROWS do
        local b, line = f.rows[i], lines[i + QR.offset]
        local r = line and line.row
        b.row = r
        QR.Lay(b, tree)
        GR.PaintHead(b, line)
        b.inset = (tree and r) and GR.ROW_X - 2 or 0   -- (where its light starts: the tree shows through it)
        b.hl:SetPoint("TOPLEFT", b.inset, 0)
        for _, part in ipairs({ b.word, b.logCol, b.text, b.zone, b.badge, b.lv, b.textLink }) do part:SetShown(r ~= nil) end
        if line and line.group then
            b.mapLink.map = nil
            b.mapLink:Hide(); b.drop:Hide(); b.mine:Hide()
            b:Show()
        elseif r then
            b.word:SetText(whatWords(r, QS.As(r) or view))
            b.logCol:SetText(QR.LogMark(r))
            local reason, also = tree and GR.Reason(r) or tostring(r.why), split.n and QH.HereWords(r, here.key) or (find and r.found)
            if also then reason = also .. (reason ~= "" and ("; " .. reason) or "") end   -- (its next step is elsewhere)
            b.text:SetText(tostring(r.title) .. "  |cff888888" .. reason .. "|r")
            b.zone:SetText(GR.ZoneWords(r))
            b.zone:SetShown(not tree)
            local lc = r.line and QR.LINE_COLORS[r.line.state]
            b.badge:SetText(r.badge and (lc and ("|c" .. lc .. r.badge .. "|r") or r.badge) or "")
            b.lv:SetText(r.level and tostring(r.level) or "")
            b.mine:SetShown((view == "zones" or find) and r.inLog == true)
            b.mapLink.map = (type(r.map) == "number") and r.map or nil
            b.mapLink:SetShown(b.mapLink.map ~= nil)
            b.drop:SetShown(r.word == "drop" and (r.inLog or view == "log") and true or false)
            b:Show()
        else
            b:Hide()
        end
    end
end
function QR.Refresh()
    if not (frame and frame:IsShown()) then return end
    local ok, mine = pcall(QR.Rows)
    if not ok then ns:Log("quests", "quest log review failed: " .. tostring(mine)); mine = {} end
    frame.dropN = ns.questHere.Drops(mine)   -- (the tick's count, in either view)
    frame.mine = mine
    frame.waitN = ns.forNow.Fresh(mine)
    ns.questSearch.Stale()
    if QR.dropOn and frame.dropN == 0 then ns.questHere.EndDrop() end   -- (the last one dropped: as it was)
    if ns.questSearch.On() then ns.questSearch.Again() return end   -- (its box emptied, this runs again)
    if QR.view == "zones" and not QR.dropOn then
        local ZQ = ns.zoneQuests
        local zones = QR.ZonesNow()
        local r = ZQ.result
        -- The last rows stay on screen while the new ones are worked out (no blank flash).
        frame.list = (r and QR.SameZones(r.zones, zones)) and r.rows or {}
        QR.Paint()
        if next(zones) then
            ZQ.Start(zones, function()
                if not (frame:IsShown() and QR.view == "zones" and not QR.dropOn and ZQ.result) then return end
                -- (The first look through the quest data can say this zone has none: then it's your zones, sorted next.)
                if not QR.SameZones(ZQ.result.zones, QR.ZonesNow()) then return QR.Refresh() end
                frame.list = ZQ.result.rows
                QR.Paint()
            end)
        end
        return
    end
    frame.list = mine
    QR.Paint()
end
-- The quests it would drop, as the list last read them, that you still have (Flow Top Bar's tooltip). Nothing is worked out for
-- it: nil when the window hasn't been open since the reload. -> { title, ... }
function QR.WouldDrop()
    if not (frame and frame.mine) then return nil end
    local out = {}
    for _, r in ipairs(frame.mine) do if r.word == "drop" and QR.InLog(r.id) then out[#out + 1] = tostring(r.title) end end
    return out
end
function QR.SetView(view)
    QR.view = (view == "zones") and "zones" or "log"
    QR.offset = 0
    ns.questHere.Viewed(QR.view)
    ns.questSearch.Clear(true)   -- (a tab is a list of its own)
    if QR.view == "zones" then QR.only = nil end
    pcall(QR.Refresh)
end
-- (26.52.91) The Zones view opens with This zone ticked; Your quests without (26.53.150: the zone stands first there as it is);
-- on certain quests, with it off and no header over them: they're always there.
-- only: { [questID] = true } to show just those; words: the summary line over them (nil: "the quests you left behind").
function QR:Show(only, view, words)
    frame = frame or build()
    ns.questSearch.Clear(true)
    ns.questHere.Opened(only)
    QR.only, QR.offset, QR.onlyFolds = only, 0, nil
    QR.onlyWords = only and words or nil
    QR.view = (view == "zones") and "zones" or "log"
    if only == nil then ns.questHere.Viewed(QR.view) end
    frame:Show()
    QR.Refresh()
    if only and QR.view == "log" then
        local n = 0
        for _, r in ipairs(frame.list or {}) do if only[r.id] then n = n + 1 end end
        if #frame.shown < n then
            QR.filters.log = {}
            QR.Paint()
        end
    end
    return frame
end
function QR:Toggle()
    if frame and frame:IsShown() then frame:Hide() else QR:Show() end
end
function QR._Frame() return frame end   -- (tests)

ns:On("QUEST_REMOVED", function() ns.perf.Later(0.3, function() pcall(QR.Refresh) end) end)
ns:On("QUEST_ACCEPTED", function() ns.perf.Later(0.3, function() pcall(QR.Refresh) end) end)

-------------------------------------------------------------------------------
-- Changing continent: the quests left behind you could drop
-------------------------------------------------------------------------------
function QR.SayOn() return not (ns.db and ns.db.questReview and ns.db.questReview.sayLeft == false) end
QR.lastCont = nil
function QR.CheckCrossed()
    local N = ns.nav
    local pos = N and N.PlayerPos and N:PlayerPos()
    local now = pos and pos.cont
    if now == nil then return nil end
    local left = QR.Crossed(QR.lastCont, now)
    QR.lastCont = now
    if not (left and QR.SayOn()) or InCombatLockdown() then return nil end
    local ok, rows = pcall(QR.Rows)
    local behind = QR.LeftBehind(ok and rows or {}, left)
    if #behind == 0 then return nil end
    local names, only = {}, {}
    for i, r in ipairs(behind) do
        only[r.id] = true
        if i <= 4 then names[#names + 1] = tostring(r.title) end
    end
    ns:Print(string.format("you left %s. %d quest%s there you could drop: %s%s. /flow questlog left shows them, with a Drop button.",
        contName(left), #behind, #behind == 1 and "" or "s", table.concat(names, ", "), #behind > 4 and ", ..." or ""))
    QR.leftOnly = only
    return behind
end

ns:OnLoad(function(saved)
    saved.questReview = saved.questReview or {}
    local sort = saved.questReview.sort
    QR.sortBy.log = sort ~= "focus" and sort or QR.DEFAULT_SORT.log   -- ("focus": 26.53.150's, now part of them all)
end)
ns:PerCharacter("questReview.sort")
ns:Register("testAside", "quest log's sort", { of = function() return ns.db and ns.db.questReview end, keep = { "sort" } })
ns:On("PLAYER_LOGIN", function()
    ns.perf.After(5, function()
        local N = ns.nav
        local pos = N and N.PlayerPos and N:PlayerPos()
        QR.lastCont = pos and pos.cont   -- (where you logged in: no "you left" for that)
        ns.perf.Every(5, "another continent? (every 5 s)", QR.CheckCrossed, { outside = true })
    end)
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Say which quests you could drop when you change continent",
        tip = "When you come out on another continent (a zeppelin, a boat, the hearthstone), a line in chat names the quests you left behind "
            .. "that stand on their own and are above your level. /flow questlog left shows them with a Drop button. Nothing is dropped by itself.",
        get = QR.SayOn,
        set = function(on) ns.db.questReview.sayLeft = on and true or false end }
end

ns:Register("gameButton", "questlog", {
    order = 40,
    -- (0.35.794) On the map window itself, not its quest list: "The Flow Quest Log tab that was on top of
    -- the map is now missing." It stood on the quest list (QuestMapFrame), which is closed whenever the Flow
    -- Router sits beside the map, so the tab went with it. QuestLogFrame: a client with a quest log of its own.
    frames = { "WorldMapFrame", "QuestLogFrame" },
    label = "Flow Quest Log",
    -- (0.35.811) At the window's right end with its icon, as every other Flow tab (Flow Banker's on the bank): "it sits a
    -- bit left of where the other Flow tabs sit, and it has no icon." (It stood 160 to the left: no reason left for it.)
    icon = "Interface\\Icons\\INV_Misc_Note_01",
    -- (0.35.806) "It's still behind the map ... It needs to be just on the front": the map's own pieces cover
    -- anything in its strata, so this tab stands one strata above it (only Flow's tab: the map is untouched).
    above = true,
    tip = "Every quest in your log with what to do with it: do now, later, for a run, or could drop (it stands on its own and is above your level). Its Zones tab: every quest in a zone, and why each is or isn't on your route.",
    isOpen = function() return frame ~= nil and frame:IsShown() end,
    click = function() QR:Toggle() end,
})

ns.commands = ns.commands or {}
ns.commands.questlog = function(arg)
    arg = (arg or ""):lower()
    if arg == "left" then QR:Show(QR.leftOnly or {}) return end
    if arg == "zones" or arg == "zone" then QR:Show(nil, "zones") return end
    QR:Toggle()
end
ns:Register("help", "questlog", { order = 9, title = "Flow Quest Log", lines = {
    "/flow questlog - every quest in your log: do now, later, for a run, or could drop (the Flow Quest Log tab on the game's quest log too)",
    "It opens on what you're working on: the zone being finished, what's ready to hand in, and the rest folded under Later. Click a heading to open or fold it",
    "By zone at the top: your quests under their continents and zones; untick it for one list in the order your route goes. The Quest header has other orders",
    "This zone at the top shows only the zone you're in; Worth dropping, only the ones Flow would drop",
    "Type in its box to find a quest by anything in it: name, objective, item, person, zone. /flow findquest <words> does it from chat",
    "/flow questlog left - the quests you left on the last continent that you could drop",
    "On a quest's row there: Text reads the whole quest beside the list, and follows the row you click; Map opens the map on its zone",
    "/flow questlog zones - every quest in the zone you're in (or the zones you pick): am I done here? Each with why it is or isn't on your route",
} })

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "questlog", { label = "Quest Log", title = "Flow Quest Log", order = 35,
    tip = "Flow Quest Log: your quests by zone, what each still needs, its whole text, and which to drop.",
    open = function() QR:Toggle() end })
