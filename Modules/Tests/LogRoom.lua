-- Self-tests: your quest log's room along the route (Nav/LogRoom.lua): hand-ins that make some come first when it's
-- needed, and no accept while the log is full. Same harness as Modules/Tests.lua (ns:Register("test", ...)).
-- The state of the report: 40 of 40 at Grom'gol, a quest to accept there, six to hand in at a camp 750 yards on.
local _, ns = ...

local with = ns.tests.With

local ME = { cont = 0, wx = 0, wy = 0, map = 1434 }
local function goal(key, x, y, more)
    local g = { key = key, text = key, title = key, weight = 1, points = { { cont = 0, wx = x, wy = y or 0, map = 1434 } } }
    if key:find(":done$") then g.weight = 0.8; g.finished = true end
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local BASE = 987656000
local function q(n) return BASE + n end
local function pick(n, x, y, more) return goal("pickup:" .. q(n), x, y, more) end
local function done(n, x, y, more) return goal(q(n) .. ":done", x, y, more) end
local function work(n, x, y, more) return goal(q(n) .. ":1", x, y, more) end
local function short(key) return (key:gsub("9876560?0?", "")) end
local function keys(list)
    local out = {}
    for i, e in ipairs(list or {}) do out[i] = short((e.goal or e).key) end
    return table.concat(out, " ")
end
-- The camp: five finished quests, and one handed in there once two of them are.
local function camp(x, y)
    return done(21, x, y), done(22, x, y + 10), done(23, x + 10, y), done(24, x + 10, y + 10), done(25, x, y + 20),
        done(26, x, y + 5, { finished = false, deps = { q(21) .. ":done", q(22) .. ":done" } })
end
local function none() return false end
local function fit(goals, free, more)
    local o = { free = free, max = 40, me = ME, tier = function(g) return g.tier or 4 end, opens = none }
    for k, v in pairs(more or {}) do o[k] = v end
    return ns.logRoom.Fit(goals, o)
end
local function room(have, more)
    local o = { have = have, max = 40, short = true, own = false, opens = none }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
end
local function plan(goals, have, opts, more)
    local o = { areaFirst = false, room = room(have, more) }
    for k, v in pairs(opts or {}) do o[k] = v end
    local p = ns.planner:Plan(ME, goals, o)
    return p, ns.planner.room
end
local function neverFull(t, p, have, max, msg)
    local list = {}
    for i, e in ipairs(p) do list[i] = e.goal end
    t:eq(ns.logRoom.Count(list, have, max).over, nil, msg)
end

ns:Register("test", "log room: the quests in your log are counted along the route", function(t)
    local LR = ns.logRoom
    local c = LR.Count({ pick(1, 0), work(1, 0), done(2, 0), pick(3, 0), goal("train:class", 0) }, 38, 40)
    t:eq(table.concat(c.at, ","), "39,39,38,39,39", "one more at an accept, one fewer at a hand-in, nothing else counts")
    t:ok(c.most == 39 and c.last == 39 and c.over == nil, "the most there are, and how many at the end")
    c = LR.Count({ pick(1, 0), pick(2, 0), done(3, 0), pick(4, 0) }, 39, 40)
    t:eq(c.over, 2, "the second accept has no slot")
    c = LR.Count({ done(3, 0), pick(4, 0) }, 40, 40, function(id) return id == q(3) end)
    t:ok(c.over == 2 and c.at[1] == 40, "a hand-in whose next part is taken there frees none")
    c = LR.Count({ done(3, 0, 0, { helping = "Someone" }) }, 40, 40)
    t:eq(c.last, 40, "a party member's hand-in isn't yours")
    t:ok(LR.Spare(40) == 2 and LR.Spare(20) == 1 and LR.Spare(nil) == 2, "two of 40 are spare, one of 20")
end)

ns:Register("test", "log room: with a full log an accept waits for a hand-in, or says it can't be taken", function(t)
    local LR = ns.logRoom
    local a = pick(1, 5, 0, { tier = 3 })
    local kept, held = fit({ a, camp(750, 0) }, 0)
    t:ok(#held == 0 and #kept == 7, "the hand-ins make room: it stays on the route")
    t:eq(#(a.roomAfter or {}), 6, "after all six at that camp, not only the first")
    LR.Undo()
    t:ok(a.deps == nil and a.roomAfter == nil, "and the step is as it was for the next gathering")
    a = pick(1, 5, 0, { tier = 1 })
    kept, held = fit({ a, work(2, 50) }, 0)
    t:ok(#held == 1 and held[1].blockedBy == LR.FULL and held[1].leanHeld == "full" and keys(kept) == short(q(2) .. ":1"), "nothing to hand in: it waits, your own pick too, and says why")
    -- Only unfinished quests: once one is finished on the way, it can be handed in.
    a = pick(1, 5, 0, { tier = 2 })
    kept = fit({ a, work(2, 50), done(2, 60, 0, { finished = false, deps = { q(2) .. ":1" } }) }, 0)
    t:eq(table.concat(a.roomAfter or {}, ","), q(2) .. ":done", "after a quest that's finished on the way")
    t:eq(#kept, 3, "all three are on the route")
    -- A step put after the accept only because both are in one place isn't held up by it, and can make its room.
    a = pick(1, 5, 0, { tier = 3 })
    local w = work(2, 50, 0, { deps = { a.key }, softDeps = { [a.key] = true } })
    fit({ a, w, done(2, 60, 0, { finished = false, deps = { w.key } }) }, 0)
    t:ok(#w.deps == 0 and a.roomAfter and a.roomAfter[1] == q(2) .. ":done", "they don't wait for each other")
    LR.Undo()
    t:eq(w.deps[1], a.key, "with room its order is back")
    -- A chain's hand-in frees nothing; one that waits for your zones is no way to make room here.
    a = pick(1, 5, 0, { tier = 3 })
    kept, held = fit({ a, done(2, 60) }, 0, { opens = function() return true end })
    t:ok(#held == 1 and #kept == 1, "a hand-in whose next part comes at once makes no room")
    a = pick(1, 5, 0, { tier = 3 })
    kept, held = fit({ a, done(2, 60) }, 0, { away = { [q(2) .. ":done"] = true } })
    t:ok(#held == 1 and #kept == 1, "nor one that comes after your zones")
    LR.Undo()
end)

ns:Register("test", "log room: the last slots go to what's worth most, and no more is taken than fits", function(t)
    local LR = ns.logRoom
    local share = LR.Share({ { key = "far", tier = 4, yards = 900 }, { key = "near", tier = 4, yards = 10 }, { key = "run", tier = 3, yards = 900 },
        { key = "chain", tier = 2, yards = 900 }, { key = "mine", tier = 1, yards = 900 } }, 4, 2, 0)
    t:ok(share.mine == 0 and share.chain == 0 and share.run == 0, "your pick, a chain's next part and the next dungeon's quest first")
    t:ok(share.near == false and share.far == false, "the others leave two slots for what a hand-in opens")
    share = LR.Share({ { key = "far", tier = 4, yards = 900 }, { key = "near", tier = 4, yards = 10 } }, 3, 2, 1)
    t:ok(share.near == 0 and share.far == 1, "the one nearest to the steps you have, the next after a hand-in")
    -- 36 of 40 at a hub with five quests and one hand-in: every way through keeps to the log's size.
    local list = { done(9, 20) }
    for i = 1, 5 do list[#list + 1] = pick(i, i * 5, 0, { tier = 2 }) end
    local kept, held = fit(list, 4)
    t:eq(#held, 0, "four slots and a hand-in: all five")
    local p = plan(kept, 36)
    t:eq(#p, 6, "all on the plan")
    neverFull(t, p, 36, 40, "never more than 40")
    list = {}
    for i = 1, 5 do list[i] = pick(i, i * 5, 0, { tier = 4 }) end
    kept, held = fit(list, 4)
    t:ok(#kept == 2 and #held == 3 and held[1].blockedBy == LR.LAST_SLOTS, "ordinary ones, nothing to hand in: two, and two slots left")
    kept, held = fit({ pick(1, 5), pick(2, 10) }, 30)
    t:ok(#kept == 2 and #held == 0 and kept[1].roomAfter == nil, "with room nothing changes")
    -- A log of 20.
    list = {}
    for i = 1, 4 do list[i] = pick(i, i * 5, 0, { tier = 4 }) end
    kept, held = fit(list, 3, { max = 20 })
    t:ok(#kept == 2 and #held == 2, "a log of 20 keeps one slot")
    LR.Undo()
end)

-- 40 of 40: a quest to accept beside you, one to do and hand in near, others about, and the camp.
local function full()
    return (fit({ pick(1, 5, 0, { tier = 3 }), work(2, -50, 0), done(2, -60, 0, { finished = false, deps = { q(2) .. ":1" } }), work(3, -120, 40), camp(750, 0) }, 0))
end
ns:Register("test", "log room: 40 of 40, and the camp with six hand-ins comes first, and stays first on the way", function(t)
    local LR, goals = ns.logRoom, full
    local p, info = plan(goals(), 40)
    t:ok(p[1].goal.finished == true, "a hand-in is first: " .. keys(p))
    local at = {}
    for i, e in ipairs(p) do at[e.goal.key] = i end
    local last = 0
    for i = 21, 26 do last = math.max(last, at[q(i) .. ":done"] or 99) end
    t:eq(last, 6, "all six there in one visit")
    t:ok((at["pickup:" .. q(1)] or 0) > 6, "the accept comes after them")
    neverFull(t, p, 40, 40, "no accept with a full log")
    t:ok(info.moved[1] and info.moved[1].n == 6 and info.moved[1].sooner > 0, "six slots, freed sooner")
    -- Planned again as you walk: the same, by itself or by this rule.
    LR.After(info, p)
    t:eq(LR.First(), 6, "six hand-ins lead")
    local first = p[1].goal.key
    local keepMe = ME
    for i = 1, 2 do
        ME = { cont = 0, wx = i * 300, wy = 0, map = 1434 }
        p, info = plan(goals(), 40, { keep = first }, { on = LR.on and LR.on.set })
        LR.After(info, p)
        t:eq(p[1].goal.key, first, "and stay first on the way there")
    end
    ME = keepMe
    LR.Undo()
end)
ns:Register("test", "log room: with a full log no rule that holds a step first holds an accept: a hand-in goes first", function(t)
    local LR, goals = ns.logRoom, full
    local p = plan(goals(), 40, { first = "pickup:" .. q(1), by = "arrived" })
    t:ok(p[1].goal.finished == true, "arrived at the accept: a hand-in first")
    p = plan(goals(), 40, { first = "pickup:" .. q(1), by = "you picked it", picks = { ["pickup:" .. q(1)] = 1 } })
    t:ok(p[1].goal.finished == true and p[7].goal.key == "pickup:" .. q(1), "your own pick: the camp, then your pick")
    LR.Undo()
end)

ns:Register("test", "log room: a hand-in on the way or across the world stays where it is", function(t)
    -- On the way anyway.
    local p, info = plan({ work(1, 100), work(2, 200), done(3, 400) }, 34)
    t:ok(keys(p) == "1:1 2:1 3:done" and #info.moved == 0, "one hand-in after two steps on the way to it: " .. keys(p))
    -- Far off: new quests simply wait.
    p, info = plan({ work(1, 100), work(2, 200), done(3, -9000), done(4, -9000) }, 40)
    t:ok(keys(p):find("^1:1 2:1") ~= nil and #info.moved == 0, "two hand-ins 9000 yards off are no reason to go there")
end)
ns:Register("test", "log room: with room nothing moves, and what you chose or set out for stays first", function(t)
    local p, info
    local function first(list, have, opts, more) return short(plan(list, have, opts, more)[1].goal.key) end
    -- With room in the log nothing moves.
    p, info = plan({ work(1, -100), work(2, -200), camp(600, 0) }, 20, nil, { short = false })
    t:ok(p[1].goal.key == q(1) .. ":1" and #info.moved == 0, "20 of 40: the order is the planner's")
    t:eq(first({ work(1, -100), work(2, -200), camp(600, 0) }, 38), "21:done", "38 of 40: the camp first")
    -- What you chose, or are on your way to, is first all the same.
    t:eq(first({ work(1, -100), work(2, -200), camp(600, 0) }, 38, { first = q(1) .. ":1", by = "you picked it" }), "1:1", "your own pick")
    t:eq(first({ work(1, -100), work(2, -200), camp(600, 0) }, 38, nil, { own = true }), "1:1", "your custom route")
    local going = { going = function() return true end }
    t:eq(first({ work(1, -100), work(2, -200), camp(600, 0) }, 38, { keep = q(1) .. ":1", beside = going }), "1:1", "a step you're on your way to")
    t:eq(first({ work(1, -100), work(2, -200), camp(600, 0) }, 38, { keep = q(1) .. ":1", beside = { going = none } }), "21:done", "one you haven't set out for gives way")
    -- At one place: hand in, then accept.
    p = plan({ pick(1, 10), done(2, 60) }, 35)
    t:eq(keys(p), "2:done pickup:1", "at one place the hand-in comes before the accept")
    -- An accept another rule let through with a full log isn't on the plan.
    p, info = plan({ pick(1, 10), work(2, 60) }, 40)
    t:ok(keys(p) == "2:1" and info.dropped[1] == "pickup:" .. q(1), "never an accept without a slot")
    t:eq(ns.whyOff.Words(p.left["pickup:" .. q(1)]), ns.logRoom.FULL, "and why it's off is said")
end)

ns:Register("test", "log room: said on the hand-in's card, in the Flow Router's line, at the quest giver and in the diagnostics", function(t)
    local LR, LL, AT = ns.logRoom, ns.leanLog, ns.autoTurnIn
    local a = pick(1, 5, 0, { tier = 1, title = "The Quest" })
    local list = fit({ a, camp(750, 0) }, 0)
    local p, info = plan(list, 40)
    with(ns.nav, "Goals", function() return list end, function() with(ns.nav, "plan", p, function() with(ns.nav, "blockedGoals", {}, function()
        LL.stand = { 0, 40 }
        LR.After(info, p)
        local hand = p[1].goal
        if not LR.on then LR.on = { set = { [hand.key] = 1 }, n = 6 } end   -- (first by itself: as if it had been moved)
        t:eq(LR.Notes(hand)[1], LR.RoomLine(LR.on.n, 40, 40), "the hand-in's card")
        t:eq(LR.RoomLine(6, 40, 40), "Makes room: 6 quests to hand in, your quest log is 40 of 40.", "in these words")
        t:eq(LR.RoomLine(1, 40, 40, "The Quest"), "Makes room for The Quest: 1 quest to hand in, your quest log is 40 of 40.", "for your own pick, by name")
        with(ns.picks, "At", function(key) return key == a.key and 1 or nil end, function()
            t:ok(LR.Notes(hand)[1]:find("^Makes room for The Quest: ") ~= nil, "a pick's hand-ins say what they're for")
        end)
        t:ok(LR.Notes(a)[1]:find("^After a hand%-in") ~= nil, "the accept says it comes after")
        t:eq(LL.RouterLine(#p), LL.Line(40, 40, #p, LR.on.n), "the Flow Router's line")
        t:eq(LL.Line(36, 40, 10, 6), "36 of 40 quests: handing in 6 first to make room", "in these words")
        t:eq(LR.Waits(ns.takeStep.Of(a)), LR.LAST_SLOTS, "at the quest giver it's left to you")
        t:eq(LR.Waits(nil), nil, "a quest with no number isn't looked for")
        local lines = table.concat(LR.Lines(), "\n")
        t:ok(lines:find("40 of 40 now", 1, true) ~= nil and lines:find("after a hand-in: " .. a.key, 1, true) ~= nil, "the diagnostics")
    end) end) end)
    local v, why = AT.Decide({ free = 3, route = true, onRoute = true, room = LR.LAST_SLOTS })
    t:ok(v == "lean" and why == LR.LAST_SLOTS, "a step of the route that waits for a hand-in isn't accepted before it")
    t:eq((AT.Decide({ free = 3, route = true, onRoute = true })), "accept", "with a slot it is")
    LR.Undo()
end)
