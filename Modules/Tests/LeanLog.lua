-- Self-tests: a lean quest log (Quests/LeanLog.lua): finish what you have before taking more, one dungeon at a time.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). A test starts with room in the log and no run that's
-- next (the testAsides "lean log" and "lean log saved"), so what these change is put back after them.
local _, ns = ...

local with = ns.tests.With

-- Several of Flow's own functions stood in for: { { table, "name", value }, ... }
local function standIns(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() standIns(list, fn, i + 1) end)
end

local NEW, NEXTPART, CLASS, BRIEF, OWN, WAITING, LEAD = 987655001, 987655002, 987655003, 987655004, 987655005, 987655006, 987655007
local RAW = {
    [NEW] = { Starts = { NPC = { 1 } }, Finisher = { NPC = { 2 } }, ObjectiveData = { {} } },
    [NEXTPART] = { Starts = { NPC = { 1 } }, Finisher = { NPC = { 2 } }, ObjectiveData = { {} } },
    [CLASS] = { requiredClasses = 1024, Starts = { NPC = { 1 } }, Finisher = { NPC = { 2 } }, ObjectiveData = { {} } },
    [BRIEF] = { Starts = { NPC = { 1 } }, Finisher = { NPC = { 1 } } },
}
-- Two runs: "a" nearly ready, "b" just begun. quests: which are whose.
local function run(key, name, done, on, total, quests, leads)
    return { key = key, name = name, dungeon = key:match("^[^:]*"), lo = 1, hi = 60, quests = quests, pickups = quests, leadIns = leads or {}, breadcrumbs = {},
             c = { done = done, on = on, total = total, later = 0, missing = 1, inside = 0, before = 0 } }
end
-- o: { free, max, own (a custom route is on), runs (list), here (dungeon you're in), group (its name), custom (the run key on that
-- route), first (the run key you put first) }
local function stand(o, fn)
    local LL, D = ns.leanLog, ns.dungeons
    local runs, keys = {}, {}
    for _, r in ipairs(o.runs or {}) do runs[r.key] = r; keys[#keys + 1] = r.key end
    LL.stand, LL.seen, ns.db.quests.lean = { o.free or 30, o.max or 40 }, nil, {}
    standIns({
        { ns.quests, "QuestieGet", function(_, what, id) return what == "GetQuest" and RAW[id] or nil end },
        { ns.quests, "FinisherOf", function(raw) return raw and raw.Finisher or {} end },
        { ns.quests, "handOver", {} },
        { ns.quests, "PickupRules", function() return { continues = function(q) return q.id == NEXTPART end } end },
        { ns.flowPlan, "Wants", function() return false end },
        { ns.routeMode, "On", function() return nil end },
        { ns.routeMode, "Ask", function() return nil end },
        { ns.profFocus, "On", function() return false end },
        { ns.focus, "Active", function() return o.own == true end },
        { ns.focus, "HasDungeon", function(key) return key == o.custom end },
        { ns.picks, "Has", function(e) return e.dungeon ~= nil and e.dungeon == o.first and 1 or nil end },
        { ns.party, "Following", function() return false end },
        { LL, "GroupFor", function() return o.group end },
        { D, "Runs", function() return {} end },
        { D, "PreparedKeys", function() return keys end },
        { D, "Run", function(_, key) return runs[key] end },
        { D, "Counts", function(r) return r.c end },
        { D, "WorkInside", function(r) return r.c.done < r.c.total end },
        { D, "GoingIn", function() return false end },
        { D, "Current", function() return o.here end },
        { D, "RunOnly", function() return false end },
        { D, "PickedOf", function() return false end },
    }, function() fn(LL, runs) end)
end
local function look(LL) LL.seen = nil return LL.Next() end   -- (a second later)
local function goal(id, more)
    local g = { key = "pickup:" .. id, title = "Quest " .. id, text = "Accept: Quest " .. id, points = {} }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function keysOf(list)
    local out = {}
    for _, g in ipairs(list) do out[g.key] = true end
    return out
end

ns:Register("test", "lean log: new quests stop at ten free slots and come back at thirteen, and a smaller log has its share", function(t)
    local LL = ns.leanLog
    local stop, start = LL.Numbers(40)
    t:ok(stop == 10 and start == 13, "a log of 40: 10 and 13")
    stop, start = LL.Numbers(20)
    t:ok(stop == 5 and start == 7, "a log of 20: 5 and 7, not " .. tostring(stop) .. " and " .. tostring(start))
    local on, said = false, {}
    for _, free in ipairs({ 14, 11, 10, 11, 12, 10, 12, 13, 12, 11, 10 }) do on = LL.Turn(on, free, 40); said[#said + 1] = on and "x" or "-" end
    t:eq(table.concat(said), "--xxxxx---x", "one quest more or less doesn't turn it")
    t:eq(LL.Turn(true, nil, 40), true, "the log not known: as it was")
    t:ok(LL.Turn(false, 5, 20) and not LL.Turn(false, 6, 20) and LL.Turn(true, 6, 20) and not LL.Turn(true, 7, 20), "the same in a log of 20")
    stand({ free = 4 }, function()
        t:ok(LL.Holds(), "4 free: it holds")
        LL.stand = { 40, 40 }
        t:ok(LL.Look(), "a log that isn't read yet, just after a login, doesn't end it")
        LL.stand = { 13, 40 }
        t:ok(not LL.Holds(), "13 free: it's over")
    end)
end)

ns:Register("test", "lean log: a new quest waits, and what goes on with what you have doesn't", function(t)
    stand({ free = 4 }, function(LL)
        local judge = LL.Judge()
        t:eq(judge(NEW, RAW[NEW]), "waits: your quest log is nearly full", "a new quest waits, with why")
        t:eq(judge(NEXTPART, RAW[NEXTPART]), nil, "the next part of a chain you're doing doesn't")
        t:eq(judge(CLASS, RAW[CLASS]), nil, "nor a class quest")
        t:eq(judge(BRIEF, RAW[BRIEF]), nil, "nor one handed in to who gives it, with nothing to do")
        with(ns.flowPlan, "Wants", function(id) return id == NEW end, function() t:eq(judge(NEW, RAW[NEW]), nil, "nor one you added to your plan") end)
        with(ns.picks, "At", function(key) return key == "pickup:" .. NEW and 1 or nil end, function() t:eq(judge(NEW, RAW[NEW]), nil, "nor one you put first") end)
        with(ns.quests, "handOver", { [NEW] = true }, function() t:eq(judge(NEW, RAW[NEW]), nil, "nor one a quest in your log can't be finished without") end)
        local quest = { key = "1:done", points = {} }
        local kept, held = LL.Hold({ quest, goal(NEW), goal(CLASS, { classQuest = "Bear Form" }), goal(NEXTPART) }, nil)
        t:ok(#held == 1 and held[1].leanHeld == "log" and held[1].blockedBy == LL.LOG_WORDS, "of four steps the new quest is held")
        t:ok(#kept == 3 and kept[1] == quest, "hand-ins and the rest stay")
        t:eq(#select(2, LL.Hold({ goal(NEW) }, { ["pickup:" .. NEW] = true })), 0, "one you put first by name isn't held")
        LL.stand = { 20, 40 }
        t:eq(#select(2, LL.Hold({ goal(NEW), goal(NEXTPART) }, nil)), 0, "room again: all back by themselves")
    end)
    stand({ free = 4, own = true }, function(LL)
        t:eq(LL.Judge(), nil, "your custom route chooses its own quests")
        t:eq(LL.RouterLine(3), nil, "and the Flow Router doesn't say otherwise")
    end)
end)

ns:Register("test", "lean log: a quest you're already walking to stays when the rule starts", function(t)
    stand({ free = 11 }, function(LL)
        with(ns.nav, "plan", { { goal = { key = "fly:x", before = "pickup:" .. NEW } } }, function()
            t:ok(not LL.Holds(), "11 free: nothing waits")
            LL.stand = { 10, 40 }
            t:ok(LL.Holds(), "10 free: new quests wait")
            t:eq(LL.Judge()(NEW, RAW[NEW]), nil, "the one the flight is for doesn't")
        end)
        with(ns.nav, "plan", { { goal = { key = "1:done" } } }, function()
            t:eq(LL.Judge()(NEW, RAW[NEW]), nil, "nor later, whatever is first by then")
            LL.stand = { 13, 40 }; LL.Look()
            LL.stand = { 10, 40 }
            t:ok(LL.Judge()(NEW, RAW[NEW]) ~= nil, "after there was room it's a quest like any other")
        end)
    end)
    -- Before the first plan of a login: the step that was first when you logged out.
    stand({ free = 4 }, function(LL)
        with(ns.nav, "plan", nil, function()
            with(ns.loginPromise, "login", { rec = { key = "pickup:" .. NEW } }, function()
                t:eq(LL.Judge()(NEW, RAW[NEW]), nil, "the first step at logout is kept too")
            end)
        end)
    end)
end)

ns:Register("test", "lean log: the dungeon run nearest to ready is next, and stays next until it's done", function(t)
    local a, b = run("a:", "Alpha", 2, 1, 4, { OWN }, { { id = LEAD } }), run("b:", "Beta", 0, 1, 10, { WAITING })
    stand({ free = 30, runs = { b, a } }, function(LL, runs)
        t:eq(look(LL).name, "Alpha", "three of its four held or done")
        t:eq(LL.RunWaits("b:"), "Alpha", "the other waits for it")
        t:eq(LL.RunWaits("a:"), nil, "it doesn't wait itself")
        local judge = LL.Judge()
        t:eq(judge(WAITING, nil), "waits: Alpha first", "a quest of the waiting run, with room in the log")
        t:ok(judge(OWN, nil) == nil and judge(LEAD, nil) == nil and judge(NEW, RAW[NEW]) == nil, "not the next run's own, nor what opens them, nor any other")
        b.c.on = 9
        t:eq(look(LL).name, "Alpha", "the other gets nearer: still the same")
        a.c.done = 4
        t:eq(look(LL).name, "Beta", "it's done: the other is next")
        t:eq(LL.Judge(), nil, "and with one run left nothing waits")
        runs["b:"].c.done = 10
        t:eq(look(LL), nil, "all done: none")
    end)
    stand({ free = 4, runs = { a, b } }, function(LL)
        a.c.done, b.c.done, b.c.on = 2, 0, 1
        look(LL)
        local judge = LL.Judge()
        t:ok(judge(OWN, nil) == nil and judge(LEAD, nil) == nil, "a nearly full log: the next run's quests are still fetched")
        t:ok(judge(NEW, RAW[NEW]) ~= nil and judge(WAITING, nil) ~= nil, "nothing else is")
    end)
    -- The order: share, then level, then the way there, then the name.
    local B = ns.leanLog.Before
    t:ok(B({ share = 0.5, off = 9 }, { share = 0.4, off = 0 }), "the readier one")
    t:ok(B({ share = 0.4, off = 0, yards = 900 }, { share = 0.4, off = 2, yards = 1 }), "as ready: the one at your level")
    t:ok(B({ share = 0.4, off = 0, yards = 5 }, { share = 0.4, off = 0 }), "at your level both: the nearer, overseas last")
    t:eq(ns.leanLog.Share({ done = 0, on = 2, total = 15, later = 5 }), 0.2, "quests for a later level don't count against it")
end)

ns:Register("test", "lean log: the run you choose is next at once: your custom route, going in, a group for it", function(t)
    local function three() return { run("a:", "Alpha", 3, 0, 4, { OWN }), run("b:", "Beta Keep", 0, 1, 10, { WAITING }), run("c:", "Gamma", 0, 0, 5, {}) } end
    for how, o in pairs({ ["putting it first"] = { first = "b:" }, ["going in"] = { here = "b" }, ["a group for it"] = { group = "The Beta Keep" } }) do
        o.runs = three()
        stand(o, function(LL)
            t:eq(look(LL).key, "b:", "chosen by " .. how)
            t:ok(LL.RunWaits("a:") == "Beta Keep" and LL.RunWaits("c:") == "Beta Keep", "the others wait for it")
        end)
    end
    stand({ runs = three() }, function(LL)

        with(ns.focus, "HasDungeon", function(key) return key == "c:" end, function()
            t:eq(look(LL).key, "a:", "a line of a custom route that isn't on chooses nothing")
            with(ns.focus, "Active", function() return true end, function()
                t:eq(look(LL).key, "c:", "one that's on does")
                t:eq(LL.RunWaits("a:"), nil, "and on it no other run is said to wait: it has its own quests")
            end)
        end)
        t:eq(look(LL).key, "c:", "back to your usual order it stays next")
    end)
    local N, norm = ns.leanLog.NamedRun, ns.dungeonLevels.Norm
    local wings = { { key = "s:G", name = "Monastery: Graveyard", top = "Scarlet Monastery", wing = "Graveyard" }, { key = "s:L", name = "Monastery: Library", top = "Scarlet Monastery", wing = "Library" } }
    t:eq(N("Scarlet Monastery - Library", wings, norm), "s:L", "a wing by the group finder's name")
    t:eq(N("Deadmines", wings, norm), nil, "a dungeon that isn't one of yours")
end)

ns:Register("test", "lean log: Flow leaves a waiting quest to you, and the quest window says why", function(t)
    local AT, LL = ns.autoTurnIn, ns.leanLog
    local verdict, why = AT.Decide({ all = true, lean = LL.LOG_WORDS })
    t:ok(verdict == "lean" and why == LL.LOG_WORDS, "with Accept everything ticked too: " .. tostring(verdict))
    t:eq(AT.Decide({ all = true, lean = LL.LOG_WORDS, fromItem = true }), "accept", "one an item starts is as before")
    t:eq((AT.Decide({ route = true, onRoute = true, lean = LL.LOG_WORDS })), "accept", "one still on your route is taken")
    stand({ free = 4 }, function()
        with(ns.nav, "blockedGoals", { goal(WAITING, { leanHeld = "run", blockedBy = "waits: Alpha first" }) }, function()
            t:eq(LL.Offer(WAITING, nil, false), "waits: Alpha first", "a step that waits")
            t:eq(LL.Offer(nil, "Quest " .. WAITING, false), "waits: Alpha first", "by its title, where the NPC's list gives no number")
            t:eq(LL.Offer(NEW, nil, false), nil, "one that's no step at all: the old reasons")
            t:eq(LL.Offer(NEW, nil, true), LL.LOG_WORDS, "and with everything accepted, any new one")
        end)
        with(ns.acceptBar, "Refresh", function() end, function()
            LL.Page("Quest 1", LL.LOG_WORDS)
            t:eq(LL.PageLine(), "Your quest log is nearly full (36 of 40): Flow leaves new quests to you until there's room.", "the log's line")
            LL.Page("Quest 1", LL.RunWords("Alpha"))
            t:eq(LL.PageLine(), "Quest 1 waits: Alpha first. Flow leaves it to you: accept it if you want it now.", "a run's line")
        end)
    end)
end)

ns:Register("test", "lean log: said where you look: Flow Router, Flow Quest Log, off the route, the dungeons", function(t)
    local a, b = run("a:", "Alpha", 3, 0, 4, { OWN }), run("b:", "Beta", 0, 1, 10, { WAITING })
    stand({ free = 4, runs = { a, b } }, function(LL)
        look(LL)
        t:eq(LL.RouterLine(5), "Finishing what you have first: 36 of 40 quests", "one line over the route")
        t:ok(LL.RouterLine(0):find("None can be done now", 1, true) ~= nil, "nothing on the route: what to do about it")
        t:eq(LL.After("b:"), "after Alpha", "a waiting run")
        t:eq(LL.After("a:"), nil, "the next one")
        t:ok(LL.RunTip("b:"):find("Alpha first", 1, true) ~= nil and LL.RunTip("a:"):find("It's next", 1, true) ~= nil, "their tooltips")
        local DW, M = ns.dungeonWindow, ns.mapOverlay
        t:ok(DW.AfterText({ b }) == "after Alpha" and DW.AfterText({ a, b }) == nil, "Flow Dungeon Map's row: only when every wing of yours waits")
        t:eq((DW.FitLine(nil, true, nil, "after Alpha")), "after Alpha", "as its third line")
        local list = M.FoldBlocked({ goal(NEW, { leanHeld = "log", blockedBy = LL.LOG_WORDS }), goal(WAITING, { leanHeld = "run", blockedBy = "waits: Alpha first" }) }, {})
        t:ok(#list == 1 and list[1].fold == "lean", "the held ones are one line in the Flow Router")
        local rows = M._ListRows and M._ListRows()
        local row = rows and rows[1]
        if row and row:GetScript("OnClick") then
            local was, keep = M.openFolds.lean, { row.fold, row.foldSteps }
            row.fold, row.foldSteps = "lean", list[1].steps
            local drawn = 0
            with(M, "_updateList", function() drawn = drawn + 1 end, function() t:runs("click: the line opens", row:GetScript("OnClick"), row, "LeftButton") end)
            t:ok(M.openFolds.lean == (not was or nil) and drawn == 1, "click: it lists them, or folds them away, and the list is drawn again")
            M.openFolds.lean, row.fold, row.foldSteps = was, keep[1], keep[2]
        end
        t:ok(M.FoldWords("lean", list[1].steps, false):find("2 new quests for later", 1, true) ~= nil, "that counts them")
        local word, why = ns.zoneQuests.Word({ lean = "waits: Alpha first", dungeon = "Beta" })
        t:ok(word == "held" and why == "waits: Alpha first", "Flow Quest Log's Zones tab: " .. tostring(why))
        local r = ns.offRoute.Reason({ lean = LL.LOG_WORDS, known = true, giver = true })
        t:ok(r and r.words == LL.LOG_WORDS, "off the route: " .. tostring(r and r.words))
        t:ok(table.concat(LL.Lines(), "\n"):find("dungeon run that's next: Alpha", 1, true) ~= nil, "the diagnostics")
    end)
end)

ns:Register("test", "lean log: what to drop: battleground quests with battlegrounds off, never one the next run needs", function(t)
    local QR = ns.questReview
    local bg = { battleground = true, level = 39, myLevel = 40, bgOff = true }
    t:eq((QR.Verdict(bg)), "drop", "battlegrounds off your route")
    bg.bgOff = false
    t:ok(QR.Verdict(bg) ~= "drop", "on it: kept")
    local far = { level = 20, myLevel = 40, dungeon = "Alpha" }
    t:eq((QR.Verdict(far)), "drop", "a dungeon's quest far below you")
    far.nextRun = "Alpha"
    local word, why = QR.Verdict(far)
    t:ok(word == "run" and why:find("Alpha", 1, true) ~= nil, "but not while that dungeon is next: " .. tostring(why))
    t:ok(QR.Verdict({ level = 20, myLevel = 40, dungeon = "Alpha", complete = true }) ~= "drop", "nor a finished one")
end)

ns:Register("test", "lean log: the route's gather takes waiting quests off, last of what's held, and nothing travels for them", function(t)
    local N = ns.nav
    stand({ free = 4 }, function(LL)
        local pt = { { map = 1, x = 0.5, y = 0.5, cont = 0, wx = 1, wy = 1 } }
        local new = goal(NEW, { provider = "pickups", points = pt, lean = { LL.LOG_WORDS, "log" }, weight = 0.9, kind = "accept" })
        local chain = goal(NEXTPART, { provider = "pickups", points = pt, lean = false, weight = 0.9, kind = "accept" })
        with(ns.nav, "Includes", function() return true end, function()
            with(ns.nav, "ZoneOn", function() return true end, function() N:Collect({ new, chain }) end)
        end)
        local on, off = keysOf(N:Goals()), keysOf(N.blockedGoals or {})
        t:ok(on[chain.key] and not on[new.key], "the chain's next part is on the route, the new quest isn't")
        t:ok(off[new.key] and new.leanHeld == "log", "it's listed as waiting")
        for _, s in ipairs(ns.hearthWhere and ns.hearthWhere.Steps and ns.hearthWhere.Steps() or {}) do t:ok(s.key ~= new.key, "where your hearthstone is best doesn't count it") end
    end)
end)
