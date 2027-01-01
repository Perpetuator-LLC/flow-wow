-- Self-tests for a dungeon you picked that's far below you (26.53.9): City of Dalaran, 28-35, at level 40. "It says that I
-- have one quest to get ... I hold control ... it works for a minute ... but it doesn't change my route."
-- Its last quest opens after one in your log, and the level cut left it out: the run was "all done", and a custom route of
-- it was over at once. Also why a custom route waits, a quest clicked in Flow Dungeon Map, and how far below you a dungeon is.
-- Same harness as Modules/Tests.lua. They stand in for Flow's own functions only, and put back the saved choices they change.

local _, ns = ...
local with = ns.tests.With

local TOP = -16544
local LEAD, LAST = 987692434, 987696984   -- (Blood in the Streets, Heart of Disruption)
local HERE = { { map = 1, cont = 1, wx = 0, wy = 0 } }

local function withAll(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    return with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
-- The run as Flow cuts it at 40. lead: { inLog, handIn } of the quest before its last one, or "done": every quest done.
local function dalaran(lead)
    local function e(id, lv, state, info) return { id = id, name = "Q" .. id, level = lv, dungeon = TOP, dungeonName = "City of Dalaran", state = state, info = info } end
    local list = { e(-1, 30, "done"), e(-2, 32, "done") }
    list[3] = lead == "done" and e(LAST, 33, "done")
        or e(LAST, 33, "unlock", { { id = LEAD, name = "Blood in the Streets", level = 33, inLog = lead.inLog, handIn = lead.handIn } })
    list[3].name = "Heart of Disruption"
    local runs, finished = ns.dungeons.CutRuns(list, 40, 35)
    local r = runs[1] or finished[1]
    r.entrance, r.where, r.lo, r.hi = HERE[1], "Alterac Mountains", 28, 35
    return r, runs, finished
end

ns:Register("test", "dungeons: a low dungeon's quest counts, and every place says the same number", function(t)
    local D, DW = ns.dungeons, ns.dungeonWindow
    local r, runs, finished = dalaran({ inLog = true })
    t:ok(#runs == 1 and #finished == 0 and r.count == 1 and r.done == 2, "one quest left of three, not finished")
    t:eq(r.grey, 1, "it's far below you")
    t:eq(D.Fresh(r), 0, "so Flow doesn't suggest the dungeon by itself")
    t:ok(#r.waits == 1 and #r.opens == 0 and #r.leadIns == 0, "it opens after a quest you're on")
    local c, whole = D.Counts(r), DW.WholeCounts(r.list, {}, 40)
    t:ok(c.done == whole.done and c.missing == whole.get and c.total == whole.forYou, "Flow Dungeon Map and the run count alike")
    t:eq(D.CountText(r), "2 of 3", "the Dungeons menu")
    t:ok(D.HaveLine(r):find("You have 0 of 1: 1 still to pick up before you go in (1 other quest comes first).", 1, true) ~= nil, "/flow dungeons: " .. D.HaveLine(r))
    t:eq(DW.RunText({ r }), "This run: 1 to pick up (1 other quest comes first)", "the line over its quests")
    local lines = D.QuestLines(r, function(id) return { name = id == LAST and "Heart of Disruption" or "?" } end)
    t:ok(lines[1] and lines[1]:find("Then pick up: Heart of Disruption", 1, true) == 1, "and it's named: " .. tostring(lines[1]))
    t:ok(D.WorkInside(r, function() return false end), "there's a reason to go in")
    local ready = dalaran({ inLog = true, handIn = true })
    t:ok(#ready.opens == 1 and #ready.waits == 0, "the quest before it finished: it opens at the hand-in, not counted twice")
    -- A later part isn't on this trip, but it's a quest for you: counted in both.
    local list = { { id = 1, state = "ready", level = 30, name = "A", dungeon = TOP, dungeonName = "X" }, { id = 2, state = "nextrun", level = 31, name = "B", dungeon = TOP, dungeonName = "X" } }
    local later = D.CutRuns(list, 32, 27)[1]
    t:ok(D.Counts(later).total == 2 and D.Counts(later).later == 1 and DW.WholeCounts(list, {}, 32).forYou == 2, "one for later is in the total")
end)

-- fn(run, F): its custom route alone, through the dungeon's own step source and the custom route's cut.
local SAVED = { "focus", "focusLog", "sorter", "dungeonRun", "dungeonOnly", "dungeonGo", "dungeonIn", "dungeonLong", "baseSorter", "selectedKey" }
local function scene(t, run, fn)
    local D, F, N = ns.dungeons, ns.focus, ns.nav
    if InCombatLockdown() then return end
    local nav, was = ns.db.nav, {}
    for _, k in ipairs(SAVED) do was[k] = nav[k] end
    local f = { idle = F.idle, stuck = F.stuck, idleWhy = F.idleWhy, gave = F.gave, empty = F.empty }
    local PK, sel, dirty, plan = ns.picks, N.selection, D.dirty, N.planDirty
    local before, back = PK.before, N.keepBack
    nav.focus, nav.focusLog, nav.sorter, nav.dungeonRun, nav.dungeonOnly, nav.dungeonGo, nav.dungeonIn, nav.dungeonLong = {}, {}, "custom", {}, nil, nil, {}, {}
    nav.baseSorter, nav.selectedKey = "distance", nil
    F.idle, F.stuck, F.idleWhy, F.gave, N.selection = nil, nil, nil, {}, nil
    local said, logged = {}, {}
    local ok, err = pcall(withAll, {
        { D, "Run", function(_, key) return key == run.key and run or nil end }, { D, "RunRec", function() return nav.dungeonRun end },
        { ns.quests, "Source", function() return { get = function() return nil end } end }, { ns.quests, "IsCompleted", function() return true end },
        { ns.quests, "LogIds", function() return { [LEAD] = true } end },
        { D, "SeaPicks", function() return {}, {} end }, { ns.questHeld, "Finished", function() return {}, {} end },
        { ns.routeMode, "On", function() return nil end }, { ns.routeMode, "Ask", function() end },
        { N, "PlayerPos", function() return nil end }, { N, "Collect", function() end }, { N, "RequestCollect", function() end },
        { ns, "Print", function(_, m) said[#said + 1] = tostring(m) end }, { ns, "Log", function(_, _, m) logged[#logged + 1] = tostring(m) end },
    }, function() fn(said, logged) end)
    for _, k in ipairs(SAVED) do nav[k] = was[k] end
    F.idle, F.stuck, F.idleWhy, F.gave, F.empty = f.idle, f.stuck, f.idleWhy, f.gave, f.empty
    N.selection, D.dirty, N.planDirty, PK.before, N.keepBack = sel, dirty, plan, before, back
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    t:ok(ok, "no error: " .. tostring(err))
end
-- What the custom route keeps of these steps and the dungeon's own: { [key] = goal }
local function cut(t, more)
    local list = {}
    for _, g in ipairs(more or {}) do list[#list + 1] = g end
    for _, g in ipairs(ns:Get("navGoal", "dungeon").collect() or {}) do g.provider = "dungeon"; list[#list + 1] = g end
    local ok, out = pcall(ns.focus.Filter, list)
    t:ok(ok, "the route is cut: " .. (ok and "" or tostring(out)))
    local by = {}
    for _, g in ipairs(ok and out or {}) do by[g.key] = g end
    return by
end
local OTHER = { key = "987654394:1", routeKind = "quests", points = HERE, text = "another quest" }
local function joined(list) return table.concat(list, "\n") end

ns:Register("test", "click: Ctrl + a low dungeon's custom route button gives just that dungeon", function(t)
    local D, F, N = ns.dungeons, ns.focus, ns.nav
    local run = dalaran({ inLog = true })
    scene(t, run, function(_, logged)
        ns.db.nav.focus = { { key = "test:old", title = "An old line" } }
        with(N, "CtrlHeld", function() return true end, function() t:runs("the Ctrl+click", D.CustomItem(run).func) end)
        t:ok(#ns.db.nav.focus == 1 and F.OnlyDungeon(run.key) and D:IsPrepared(run.key), "cleared first, and it's the dungeon alone")
        local by = cut(t, { { key = LEAD .. ":1", routeKind = "quests", points = HERE, text = "Blood in the Streets" },
            { key = LEAD .. ":done", routeKind = "quests", points = HERE, text = "Turn in: Blood in the Streets" }, OTHER })
        local door = by["dungeon:" .. run.key]
        t:ok(by[LEAD .. ":1"] and by[LEAD .. ":done"], "the quest that opens its last one, and its hand-in")
        t:ok(door ~= nil and not by[OTHER.key], "its entrance, and no other quest")
        t:ok(door and door.deps and door.deps[1] == LEAD .. ":done" and door.softDeps[LEAD .. ":done"], "the entrance after that hand-in")
        t:ok(door and joined(door.details):find("it opens Heart of Disruption", 1, true) ~= nil, "and its card says why")
        t:ok(not F.idle and #ns.db.nav.focus == 1, "in force, and still there")
        t:ok(joined(logged):find("City of Dalaran: 3 steps: ", 1, true) ~= nil, "the log says what it gave: " .. joined(logged))
        local n = #logged
        cut(t, { { key = LEAD .. ":1", points = HERE, text = "x" }, { key = LEAD .. ":done", points = HERE, text = "y" }, OTHER })
        t:eq(#logged, n, "once, not at every look")
    end)
end)

ns:Register("test", "click: a dungeon with nothing left, set as your custom route: its entrance", function(t)
    local D, N = ns.dungeons, ns.nav
    local run = dalaran("done")
    scene(t, run, function(said)
        t:ok(D.NothingLeft(run), "(all its quests are done)")
        with(N, "CtrlHeld", function() return true end, function() t:runs("the Ctrl+click", D.CustomItem(run).func) end)
        t:ok(joined(said):find("your quests there are all done; the route takes you to its entrance", 1, true) ~= nil, "said: " .. joined(said))
        local by = cut(t, { OTHER })
        t:ok(by["dungeon:" .. run.key] and not by[OTHER.key], "the route is its entrance")
        t:ok(#ns.db.nav.focus == 1 and ns.db.nav.sorter == "custom", "and your custom route stays")
        t:ok(by["dungeon:" .. run.key] and joined(by["dungeon:" .. run.key].details):find("all done", 1, true) ~= nil, "its card says so")
        -- A quest for you there again: the usual rule.
        run.count, run.ready = 1, { LAST }
        cut(t, { OTHER })
        t:ok(not D.GoingIn(run.key), "a quest for you there again: no longer for its entrance alone")
        run.count, run.ready = 0, {}
        -- Its last quest handed in while it's on your route: done, not a step.
        t:eq(#(ns:Get("navGoal", "dungeon").collect() or {}), 0, "done while on your route: no step any more")
        t:ok(not ns.focus.EmptyRunStays(ns.db.nav.focus[1], 0, D), "and it leaves your custom route, as before")
    end)
end)

ns:Register("test", "custom route: when it waits, the reason is said where you look", function(t)
    local D, F = ns.dungeons, ns.focus
    t:eq(F.DungeonNone("X", { run = false }), "Flow hasn't worked out X's quests yet", "not worked out yet")
    t:eq(F.DungeonNone("X", { run = true, ticked = false }), "X isn't ticked under Dungeons any more", "unticked")
    t:eq(F.DungeonNone("X", { run = true, ticked = true, inside = true }), "you're in a dungeon now", "inside")
    t:eq(F.DungeonNone("X", { run = true, ticked = true, been = true }), "you've just been in X", "just came out")
    t:eq(F.DungeonNone("X", { run = true, ticked = true }), "Flow doesn't know where X's entrance is", "no entrance known")
    t:eq(F.IdleWhy({}, nil, nil, nil, "you're in a dungeon now"), "you're in a dungeon now", "no step at all: that")
    t:eq(F.IdleWhy({ { text = "Enter X", points = HERE } }, nil, nil, function() return "It's in Dustwallow" end), "Enter X: It's in Dustwallow", "across the sea")
    -- The crossing to a dungeon over the sea belongs to it.
    local door = { key = "dungeon:x", provider = "dungeon", points = HERE }
    local add = F.CrossingsFor({ door }, { door, { key = "cross:0", toCont = 0 }, { key = "cross:9", toCont = 9 } }, function() return 0 end)
    t:ok(#add == 1 and add[1].key == "cross:0", "the zeppelin to it is one of its steps")
    t:eq(#F.CrossingsFor({ door }, { door, { key = "cross:0", toCont = 0 } }, function() return nil end), 0, "none on your own continent")
    -- One that gives nothing: said with the reason, on the bar and in the windows; the log too.
    local run = dalaran({ inLog = true })
    run.entrance = nil
    scene(t, run, function(_, logged)
        ns.db.nav.focus, ns.db.nav.dungeonRun = { { dungeon = run.key, title = run.name } }, D.WithRun(nil, run.key, run.dungeon, run.name)
        cut(t, { OTHER })
        t:ok(F.idle, "nothing in it can be done: it waits")
        local said = F.WaitText() or ""
        t:ok(said:find("Your custom route waits: Flow doesn't know where City of Dalaran's entrance is", 1, true) ~= nil, "why: " .. said)
        t:eq(F.WaitText(run.key), F.WaitText(), "for this dungeon too")
        t:eq(F.WaitText("another"), nil, "not for another")
        t:ok(joined(logged):find("City of Dalaran: no step: Flow doesn't know where", 1, true) ~= nil, "and in the log: " .. joined(logged))
    end)
end)

ns:Register("test", "dungeons: a dungeon's row says how far from your level it is, and when nothing's left", function(t)
    local DW, TIERS = ns.dungeonWindow, ns.questLevels.TIERS
    t:eq(DW.LevelWords({ lo = 28, hi = 35 }, 40), "|cff" .. TIERS.green.hex .. "5 levels below you|r", "City of Dalaran at 40, in the game's colour")
    t:eq(DW.LevelWords({ lo = 44, hi = 50 }, 40), "|cff" .. TIERS.orange.hex .. "4 levels above you|r", "above")
    t:eq(DW.LevelWords({ lo = 15, hi = 20 }, 40), "|cff" .. TIERS.grey.hex .. "20 levels below you|r", "far below")
    t:eq(DW.LevelWords({ lo = 36, hi = 44 }, 40), nil, "your level is in it: nothing")
    t:eq(DW.LevelWords({ lo = 30, hi = 38 }, 40), nil, "within 2: nothing")
    t:eq(DW.LevelWords({ minQ = 20, maxQ = 25 }, 40), "|cff" .. TIERS.grey.hex .. "15 levels below you|r", "by its quests when its own levels aren't known")
    t:eq(DW.LevelWords({}, 40), nil, "levels not known: nothing")
    local done, later, left = { forYou = 3, done = 3, log = 0, get = 0 }, { forYou = 3, done = 2, log = 0, get = 0 }, { forYou = 3, done = 2, log = 0, get = 1 }
    t:eq((DW.FitLine("W", true, done)), "W \194\183 nothing left to do", "yours, all done")
    t:eq((DW.FitLine("W", true, later)), "W \194\183 nothing to do there now", "yours, the rest for later")
    t:eq((DW.FitLine("W", true, left)), "W", "yours with something left")
    t:eq(select(2, DW.FitLine("W", true, later)), "W \194\183 later", "shorter, where it doesn't fit")
    t:eq((DW.FitLine("W", false, done)), "W", "not yours: only the levels")
    t:eq((DW.FitLine(nil, true, done)), "nothing left to do", "at your level, all done")
    t:eq(DW.FitLine(nil, false, done), nil, "nothing to say: no third line")
    -- The longest words fit the column.
    local f = ns.dungeonMap._Frame()
    local fs = (f or UIParent):CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetText((select(2, DW.FitLine(DW.LevelWords({ lo = 1, hi = 5 }, 60), true, done)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))   -- (a colour takes no room)
    local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
    t:ok(w <= DW.LEFT_W - 8, "the longest words fit the row: " .. math.floor(w) .. " of " .. (DW.LEFT_W - 8))
    fs:SetText("")
end)

ns:Register("test", "click: Flow Quest Line says what a part asks, what to do now and the way, with a waypoint", function(t)
    if InCombatLockdown() then return end
    local QL, D, W = ns.questLine, ns.dungeons, ns.whyHere
    -- What to do now, by itself.
    local rows = { { n = 1, id = LEAD, name = "Blood in the Streets", state = "on" }, { n = 2, id = LAST, name = "Heart of Disruption", state = "todo", giver = "A Mage", zone = "Silverpine Forest" } }
    t:eq(QL.NowOf(rows, 2), LEAD, "the part before it isn't done: that first")
    t:eq(QL.NowOf(rows, 1), LEAD, "one in your log: itself")
    t:eq(QL.NowOf(rows, 2, 77), 77, "a quest beside the line that comes first")
    t:eq(QL.NowOf({ { id = 1, state = "done" } }, 1), nil, "done: nothing")
    t:eq(QL.PartLines(rows[2], "Bring the heart.", nil)[2], "From A Mage, Silverpine Forest.", "who gives it")
    t:ok(QL.NowLine({ name = "X", state = "todo", giver = "A Mage", way = "About 5 yd from you" }):find("pick up X from A Mage.\nAbout 5 yd", 1, true) ~= nil, "in words, with the way")
    -- The window, opened on a dungeon's quest as Flow Dungeon Map does.
    local f0 = QL._Frame()
    local was = f0 and f0:IsShown() and f0.view and f0.view.from
    local step = { key = LEAD .. ":1", text = "Blood in the Streets: kill 8", points = { { map = 1, x = 0.4, y = 0.6 } } }
    local set
    withAll({
        { QL, "ChainOf", function(id) return { LEAD, LAST }, id == LEAD and 1 or 2 end }, { QL, "Rows", function() return rows end },
        { W, "StepOf", function(id) return id == LEAD and step or nil end }, { W, "For", function() return nil end },
        { D, "QuestText", function(id) return id == LEAD and "Kill 8 of them." or nil end }, { ns.nav, "Spot", function(_, g) return g.points[1] end },
        { ns.dungeonQuests, "Parts", function() return {}, nil, nil end }, { ns.waypoint, "Set", function(_, m, x, y, note) set = { m, x, y, note } end },
    }, function()
        local row = { id = LAST, name = "Heart of Disruption", kind = "chain", first = LEAD, details = { "To pick up, after other quests", "It opens after another quest:" } }
        local kept = ns.dungeonPoint.kept
        ns.dungeonPoint.kept = nil
        t:ok(ns.dungeonWindow.QuestClick(row), "a quest clicked in Flow Dungeon Map opens it")
        local f = QL._Frame()
        t:ok(f and f:IsShown() and f.view.at == 2, "on that quest")
        local text = f.more:GetText() or ""
        t:ok(text:find("It opens after another quest", 1, true) and text:find("Blood in the Streets: kill 8", 1, true), "its details, and what to do now: " .. text)
        t:runs("the waypoint button", f.go:GetScript("OnClick"), f.go)
        t:ok(set and set[1] == 1 and set[2] == 0.4 and set[4] == step.text, "your waypoint is on it")
        t:runs("pointing at it", f.go:GetScript("OnEnter"), f.go)
        GameTooltip:Hide()
        t:runs("a part clicked", f.rows[1]:GetScript("OnClick"), f.rows[1], "LeftButton")
        t:ok(f.view.at == 1 and (f.more:GetText() or ""):find("Kill 8 of them.", 1, true), "that part's own details")
        t:ok(ns.dungeonWindow.QuestClick(row) == false and not f:IsShown(), "the same quest again: closed")
        -- One that isn't for you: why, and nothing to do now.
        ns.dungeonWindow.QuestClick({ id = LAST, name = "X", kind = "cant", details = { "You can't take it: for another class." } })
        t:ok((f.more:GetText() or ""):find("Now:", 1, true) == nil and not f.go:IsEnabled(), "not for you: why, and no waypoint")
        QL:Hide()
        ns.dungeonPoint.kept = kept
    end)
    if was then QL:Show(was) end
end)
