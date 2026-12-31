-- Self-tests for 26.52.13: a finished quest is always handed in (Quests/HandIns.lua), and what Flow Improvements,
-- Flow Quest Log's Tidy up view and the crossing's step say of it. Same harness as Modules/Tests.lua; everything
-- here is passed in, and what a test touches is put back.
--
-- The case: a level 36 druid on Kalimdor. "Tidy your quest log: 5 finished quest(s) your route doesn't show, 4 you
-- could drop." The five are handed in on the Eastern Kingdoms and waited for the zeppelin; the four were others.

local _, ns = ...

local function keysOf(list)
    local out = {}
    for _, g in ipairs(list or {}) do out[g.key] = true end
    return out
end

ns:Register("test", "hand-ins: no cut of the route takes a finished quest's hand-in", function(t)
    local N, P, H = ns.nav, ns.planner, ns.handIns
    if not H then t:ok(false, "HandIns.lua is loaded") return end
    local done = { key = "987654301:done", provider = "questie", finished = true, level = 22, share = 0.5, levelsAbove = -14, z = 2, title = "An Old Quest" }
    local todo = { key = "987654302:done", provider = "questie", level = 22, z = 2, title = "Not Finished" }
    -- The zones you haven't picked.
    local _, kept, left = N.ZoneFilter({ done, todo }, { [2] = true }, function(g) return g.z end, tostring)
    t:ok(#kept == 1 and kept[1] == done and left == 1, "a zone you haven't picked: the finished one stays, the other is left out")
    -- Little XP.
    t:ok(N.StepAtLevel(done), "14 levels under you: still worth handing in before you leave the zone")
    t:ok(not N.StepAtLevel({ key = "987654302:1", share = 0.5 }), "an objective as grey isn't what holds you there")
    -- The Battlegrounds tick, off from the start.
    local bg = { key = "987654303:done", provider = "questie", blockedShort = "from battlegrounds" }
    t:eq(N.KindOf(bg, 36), "battlegrounds", "a battleground quest's step goes by the Battlegrounds tick")
    bg.finished = true
    t:eq(N.KindOf(bg, 36), "quests", "finished, its hand-in goes by Current quests, like any other")
    t:eq(#N.FilterKinds({ bg }, function(k) return k ~= "battlegrounds" end, 36), 1, "so it stays with Battlegrounds off")
    -- A step before it that is off the route: a flight only orders a hand-in.
    local flown = { key = "987654304:done", finished = true, deps = { "fly:A>B" } }
    local wait = { key = "987654305:done", deps = { "fly:A>B" } }
    local fly = { key = "fly:A>B", blockedBy = "needs 5s", text = "Fly from A to B" }
    t:ok(keysOf(N.HoldTurnIns({ flown, wait }, { fly }))["987654304:done"], "a flight you can't pay: the finished one stays")
    local on, held = N.HoldForDropped({ flown, wait }, { [fly.key] = fly })
    t:ok(#on == 1 and on[1] == flown and #held == 1, "a flight off the route: the same, and the other waits")
    t:eq(#N.HoldForHidden({ flown }, { fly }), 1, "a flight you skipped: the same")
    -- The planner's cut: 40 steps nearer than an old quest's hand-in.
    local me = { cont = 1, wx = 0, wy = 0, map = 1 }
    local goals = {}
    for i = 1, 40 do goals[i] = { key = "pickup:" .. (987654400 + i), points = { { cont = 1, wx = i * 10, wy = 0, map = 1 } } } end
    local far = { key = "987654306:done", weight = 1.6, points = { { cont = 1, wx = 9000, wy = 0, map = 1 } } }
    goals[#goals + 1] = far
    t:ok(not P._cut(me, goals)[far.key], "too far for the 30 nearest, an unfinished one is left for later")
    far.finished = true
    local cut, ok = P._cut(me, goals)
    t:ok(ok and cut[far.key], "finished, it makes the plan however far, however little XP")
    local n = 0
    for _ in pairs(cut) do n = n + 1 end
    t:eq(n, 31, "beside the 30 nearest, not in place of one")
end)

ns:Register("test", "hand-ins: a rival or an event that's over never makes a finished quest one to drop", function(t)
    local QR, RV, EV = ns.questReview, ns.rivals, ns.events
    local function v(extra)
        local i = { myLevel = 36, myCont = 1, logFull = true, complete = true }
        for k, x in pairs(extra) do i[k] = x end
        return QR.Verdict(i)
    end
    for name, i in pairs({
        ["low level"] = { level = 5 }, ["high level"] = { level = 45 }, ["held"] = { level = 40, heldAt = 43, heldWhy = "elite" },
        ["the last of a chain"] = { level = 20, chainN = 3, chainAt = 3 }, ["a chain step"] = { level = 20, chainAfter = true },
        ["an old dungeon's"] = { level = 20, dungeon = "Shadowfang Keep" }, ["a battleground's"] = { level = 20, battleground = true, bgOff = true },
        ["an event's"] = { eventOver = "Winter Veil" }, ["no longer offered"] = { gone = "2026-12-01" },
        ["a rival"] = { rival = { status = "lost", rival = { title = "Another" }, why = "x" } } }) do
        t:ok(v(i) ~= "drop", name .. ", finished: not one to drop")
        i.complete, i.parked = false, true
        t:ok(v(i) ~= "drop", name .. ", its things in your bank: not one to drop")
    end
    local _, why = v({ eventOver = "Winter Veil" })
    t:ok(why:find("Winter Veil is over", 1, true) ~= nil, "an event's says why it waits: " .. why)
    local g = { { key = "1:done", finished = true } }
    EV.Hold(g, 1, "Winter Veil")
    t:ok(g[1].blockedBy:find("Keep it", 1, true) ~= nil and not g[1].blockedBy:find("drop", 1, true), "and its step says to keep it: " .. g[1].blockedBy)
    local both = RV.Judge({ { id = 1, title = "A", inLog = true, complete = true }, { id = 2, title = "B", inLog = true, complete = true },
        { id = 3, title = "C", inLog = true } }, function() return "people" end)
    for id = 1, 2 do
        t:ok(both[id] == nil or both[id].status == "keep", "rivals, both finished: neither is one to drop")
    end
    t:eq(both[3] and both[3].status, "lost", "the unfinished one is")
    -- Nothing to do but bring it to someone: a hand-in too, whatever its XP.
    t:ok(v({ complete = false, deliver = true, level = 10 }) ~= "drop", "a delivery 26 levels under you: not one to drop")
end)

ns:Register("test", "hand-ins: one behind a crossing says so, and only one with no way onto the route is counted as lost", function(t)
    local H = ns.handIns
    local where, zep = "the Eastern Kingdoms", "Zeppelin to Undercity (29 steps wait in the Eastern Kingdoms)"
    local function s(i) i.read = true return H.Stand(i) end
    t:eq(s({ onRoute = true }), "route", "on your route")
    local state, why, over = s({ routed = true, away = where, crossing = zep })
    t:eq(state, "wait", "across the sea, the zeppelin on your route: it waits")
    t:ok(over == "Zeppelin to Undercity" and why:find(over, 1, true) ~= nil, "and names the crossing: " .. tostring(why))
    t:eq(s({ routed = true }), "wait", "here, not on the plan yet: it comes")
    state, why = s({ routed = true, away = where, crossingsOff = true })
    t:ok(state == "none" and why:find("unticked", 1, true) ~= nil, "crossings unticked: no way, and why: " .. tostring(why))
    t:eq(s({ routed = true, away = where, crossingHidden = true }), "you", "a crossing you skipped: your choice")
    state, why = s({ off = { stage = "held", goal = { blockedBy = "Flow doesn't know where it's handed in." } } })
    t:ok(state == "none" and why == "Flow doesn't know where it's handed in", "held: its own reason: " .. tostring(why))
    for _, stage in ipairs({ "kinds", "run", "custom", "party", "hidden" }) do t:eq(s({ off = { stage = stage } }), "you", stage .. ": your choice") end
    t:eq(H.Stand({}), "wait", "nothing gathered yet: nothing said")
    t:eq(s({}), "none", "no step at all: said")
    -- The cuts are watched.
    local a, b, c = { key = "1:done", finished = true }, { key = "2:done", finished = true }, { key = "3:1" }
    t:eq(H.Watch({ c }), nil, "no finished quest: nothing to watch")
    local w = H.Watch({ a, b, c })
    H.Left(w, "kinds", { a, b })
    H.Left(w, "hidden", { a })
    H.Left(w, "zones", {})
    t:ok(w.off["2:done"].stage == "hidden" and w.off["1:done"].stage == "zones" and w.off["3:1"] == nil, "each says which cut took it")
    t:eq(table.concat(H.Mistakes(w.off), ","), "1:done", "one no choice of yours took is a mistake, for the problems list")
    -- The crossing's step names them.
    local lines = H.CrossingLines({ { key = "1:done", finished = true, title = "Source of Power" }, { key = "4:1", text = "Kill things" },
        { key = "2:done", finished = true, title = "The Grave Knight" } }, where)
    t:eq(lines[1], "2 finished quests to hand in there: Source of Power, The Grave Knight", "the crossing's step names them first")
    t:ok(lines[2]:find("3 steps of yours are in the Eastern Kingdoms", 1, true) ~= nil and lines[3] == "- Kill things" and #lines == 3, "then the rest")
    lines = H.CrossingLines({ { key = "4:1", text = "Kill things" } }, where)
    t:ok(#lines == 2 and lines[1]:find("^1 step of yours is in") ~= nil, "none finished: as before: " .. lines[1])
    t:eq(H.Names({ "a", "b", "c" }, 2), "a, b and 1 more", "a long list is cut")
end)

-- The quests of the player's snapshot, 23 December 2026.
local function snapshot(free)
    local rows = {}
    local function add(id, title, level, extra)
        local r = { id = id, title = title, level = level, word = "later", placed = true }
        for k, x in pairs(extra) do r[k] = x end
        rows[#rows + 1] = r
    end
    for i, title in ipairs({ "... and that note you found", "Source of Power", "The Grave Knight", "Chief Engineer Scooty", "The Rumormonger" }) do
        add(i, title, 30 + i, { complete = true, stand = "wait", standWhy = "waits for your crossing (Zeppelin to Undercity)", over = "Zeppelin to Undercity" })
    end
    add(6, "Test of Lore", 30, { complete = true, onRoute = true, word = "now", stand = "route" })
    local QR = ns.questReview
    local function verdict(id, title, i)
        i.myLevel, i.myCont, i.logFull = 36, 1, QR.LogFull(free, 40)
        local word, why, _, short = QR.Verdict(i)
        add(id, title, i.level, { word = word, why = why, short = short })
    end
    verdict(7, "Light's Justice", { level = 22, dungeon = "Ruins of Lordaeron" })
    verdict(8, "The Book of Ur", { level = 26, dungeon = "Shadowfang Keep" })
    verdict(9, "Encrusted Tail Fins", { level = 35, heldAt = 40, heldWhy = "elite", giver = "Wizzle Brassbolts", giverZone = "Thousand Needles" })
    verdict(10, "The Corrupter", { level = 40, heldAt = 43, heldWhy = "elite", giver = "Takata Steelblade", giverZone = "Desolace" })
    return ns.tidy.Build(rows, {}, { free = free, max = 40 })
end

ns:Register("test", "tidy: finished quests behind a crossing are named there, and the unfinished to drop are a line of their own", function(t)
    local T = ns.tidy
    -- 14 slots free.
    local b = snapshot(14)
    t:eq(#b.handin, 6, "six to hand in")
    t:eq(#b.drop, 2, "two runs far under you to drop; the elites you grow into aren't, with room in your quest log")
    t:eq(#T.Advice(b), 0, "nothing needs you: Flow Improvements is quiet")
    local text = table.concat(T.TextLines(b), "\n")
    t:ok(text:find("Zeppelin to Undercity: 5 finished quests to hand in there: ... and that note you found, Source of Power", 1, true) ~= nil, "the list names the five:\n" .. text)
    t:ok(T.WindowWords(b):find("6 finished to hand in (5 after Zeppelin to Undercity), 2 unfinished you could drop", 1, true) ~= nil, "so does the window: " .. T.WindowWords(b))
    -- 3 slots free.
    b = snapshot(3)
    for _, e in ipairs(b.drop) do t:ok(not e.row.complete, tostring(e.title) .. " is unfinished") end
    local adv = T.Advice(b)
    t:eq(#adv, 1, "nearly full: one line")
    local s = adv[1] and adv[1].text or ""
    t:ok(s:find("4 unfinished quests you could drop: Light's Justice (14 levels under you), The Book of Ur (10 levels under you), Encrusted Tail Fins (elite, until level 40), The Corrupter (elite, until level 43).", 1, true) ~= nil,
        "each with its real reason: " .. s)
    t:ok(not s:find(" finished quest", 1, true), "and not a word of finished ones")
    for _, e in ipairs(b.drop) do
        if e.title == "The Corrupter" then
            t:ok(e.text:find("elite, too hard to solo until level 43", 1, true) ~= nil and e.text:find("Takata Steelblade, Desolace", 1, true) ~= nil, "in full: " .. e.text)
        end
    end
    local stop, LogFull = ns.leanLog.STOP, ns.questReview.LogFull
    t:ok(not LogFull(nil) and LogFull(stop, 40) and not LogFull(stop + 1, 40), "nearly full: the slots new quests stop at, or fewer")
    -- One with no way onto the route.
    b.handin = { { title = "Rig Wars", stand = "none", standWhy = "Flow doesn't know where it's handed in" }, { title = "Hidden", stand = "you" }, { title = "Sea", stand = "wait" } }
    b.drop = {}
    adv = T.Advice(b)
    t:ok(#adv == 1 and adv[1].text == "1 finished quest with no way onto your route: Rig Wars (Flow doesn't know where it's handed in).", "said with the reason, that one alone: " .. tostring(adv[1] and adv[1].text))
end)

ns:Register("test", "click: Flow Improvements' quest log lines open Flow Quest Log on the list", ns.tests.QuestLogAside(function(t)
    local QR, T = ns.questReview, ns.tidy
    if InCombatLockdown() then return end
    local b = snapshot(3)
    b.handin[1].stand = "none"
    local adv = T.Advice(b)
    t:eq(#adv, 2, "a line for the finished one, a line for those to drop")
    ns.tests.With(QR, "Rows", function() return { { id = 987001, title = "A Test Quest", word = "drop", inLog = true } } end, function()
        for _, a in ipairs(adv) do
            if QR._Frame() then QR._Frame():Hide() end
            t:runs(a.what .. ": its click", a.onClick)
            t:ok(QR._Frame() and QR._Frame():IsShown(), a.what .. ": opens Flow Quest Log")
            if a.what == "tidydrop" then   -- (26.52.91)
                t:ok(QR.dropOn and QR.only == nil, "on the ones to drop: its Worth dropping tick")
            else
                t:ok(type(QR.only) == "table" and tostring(QR.onlyWords):find("^Tidy up: ") ~= nil, "on the quests to tidy: " .. tostring(QR.onlyWords))
            end
        end
    end)
    if QR._Frame() then QR._Frame():Hide() end
    -- Your own quests: every finished one says where it stands, and none is one to drop.
    local okR, rows = pcall(QR.Rows)
    t:ok(okR, "your own quest log is read" .. (okR and "" or (": " .. tostring(rows))))
    for _, r in ipairs(okR and rows or {}) do
        if r.complete or r.parked then
            t:ok(r.word ~= "drop" and r.stand ~= nil, tostring(r.title) .. ": " .. tostring(r.stand) .. ", " .. tostring(r.why))
        end
    end
end))
