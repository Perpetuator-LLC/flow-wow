-- Self-tests for the ^ in the Flow Router and what you put first (26.52.101, Nav.lua N:PutFirst / N.CustomAdd,
-- Nav/Picks.lua). Same harness as Modules/Tests.lua (ns:Register("test", ...)); everything they touch is put back.
--
-- "I clicked the up arrow next to it, and it moved it up to the top of the queue, but it did not switch me to the
-- custom route. And it should, right? ... The up chevron was going to just move that item to the top and keep the
-- list of everything else there." Stood in for by steps on a line: you at 0, Natakas at 100, another at 300,
-- Gizelton at 600.

local _, ns = ...

local with = ns.tests.With
local function goal(key, x, text) return { key = key, text = text or key, points = { { cont = 0, wx = x, wy = 0 } } } end

-- Runs fn with the route's choices as given (order, custom route lines), Ctrl held or not (Flow's own
-- N.CtrlHeld, never the game's; held: a table to change it, or a boolean), no chat (what's said is in `said`)
-- and no gathering; then puts every choice back as it was.
local said
local function choices(order, lines, held, fn)
    local N, F, PK, RW, RS, B = ns.nav, ns.focus, ns.picks, ns.routeWatch, ns.routeSettle, ns.beside
    local nav = ns.db.nav
    local was = { sel = N.selection, key = nav.selectedKey, sorter = nav.sorter, base = nav.baseSorter, focus = nav.focus,
                  log = nav.focusLog, dirty = N.planDirty, idle = F.idle, stuck = F.stuck, empty = F.empty, before = PK.before, back = N.keepBack,
                  trip = N.trip, navTrip = nav.trip, held = RW.held, heldText = RW.heldText, arrived = nav.arrivedHold, sinceKey = RW.sinceKey,
                  since = RW.since, forced = RW.forced, pending = RS.pending, frozen = RS.frozen, owed = B.owed, goals = N._Goals() }
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = nil, nil, order, order ~= "custom" and order or "distance", lines or {}
    PK.before, N.keepBack, N.trip, nav.trip, RS.pending, RS.frozen, B.owed = nil, nil, nil, nil, nil, nil, nil
    said = {}
    local ok, err = pcall(with, N, "CtrlHeld", function() if type(held) == "table" then return held.ctrl == true end return held == true end, function()
        with(N, "RequestCollect", function() end, function()
        with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
        with(ns, "Log", function() end, function() ns.tests.Only(fn) end) end) end) end)
    N._Goals(was.goals)
    N.selection, nav.selectedKey, nav.sorter, nav.baseSorter, nav.focus = was.sel, was.key, was.sorter, was.base, was.focus
    nav.focusLog, N.planDirty, F.idle, F.stuck, F.empty = was.log, was.dirty, was.idle, was.stuck, was.empty
    PK.before, N.keepBack, N.trip, nav.trip = was.before, was.back, was.trip, was.navTrip
    RW.held, RW.heldText, nav.arrivedHold, RW.sinceKey, RW.since, RW.forced = was.held, was.heldText, was.arrived, was.sinceKey, was.since, was.forced
    RS.pending, RS.frozen, B.owed = was.pending, was.frozen, was.owed
    pcall(F.UpdateBar)
    if ns.theme and ns.theme.UpdateRoute then pcall(ns.theme.UpdateRoute, ns.theme) end
    if not ok then error(err, 0) end
end

-- The route as N:Options and the planner make it from these steps, you at 0: "a b c".
local ME = { cont = 0, wx = 0, wy = 0 }
local function route(keepKey)
    local N, P, RW = ns.nav, ns.planner, ns.routeWatch
    local out = {}
    with(N, "PlayerPos", function() return ME end, function()
    with(N, "AreaSplit", function() end, function()
    with(RW, "Arrived", function(present) return RW.held and present[RW.held] and RW.held or nil end, function()
    with(RW, "Settled", function() end, function()
    with(ns.loginPromise, "Pending", function() end, function()
        local o = N:Options()
        o.areaFirst = false
        if keepKey and not o.first then o.keep = keepKey end
        for i, e in ipairs(P:Plan(ME, N:Goals(), o) or {}) do out[i] = e.goal.key:gsub("^test:up%-", "") end
    end) end) end) end) end)
    return table.concat(out, " ")
end
local NATAKAS, OTHER, GIZELTON = goal("test:up-a", 100, "Natakas Longhorn"), goal("test:up-c", 300, "Another"), goal("test:up-b", 600, "Cork Gizelton")
local function three() return { NATAKAS, OTHER, GIZELTON } end
ns.picks._case = { choices = choices, route = route, goal = goal, me = ME }   -- (PlanMoves.lua's tests)

-- A click on a Router row's ^ as the game makes it (the row stood in for by the test's step).
local function clickUp(t, g)
    local M = ns.mapOverlay
    if not (M._ListRows and M._ListRows()) and M._updateList then pcall(M._updateList) end
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if not (row and row.go and row.go:GetScript("OnClick")) then
        -- (No Router to click: the same call it makes.)
        ns.nav:PutFirst(g.key, ns.nav.CtrlHeld(), g.text)
        return true
    end
    local keep = { row.key, row.goal, row.go.active }
    row.key, row.goal, row.go.active = g.key, g, false
    local ok, err = pcall(row.go:GetScript("OnClick"), row.go)
    row.key, row.goal, row.go.active = keep[1], keep[2], keep[3]
    if M.Preview then pcall(M.Preview, M, nil) end
    t:ok(ok, "the click runs" .. (ok and "" or (": " .. tostring(err))))
    return ok
end

ns:Register("test", "up arrow: a click puts the step first, everything else stays, and the route says Custom route", function(t)
    local N, F, X = ns.nav, ns.focus, ns.xpValue
    for _, order in ipairs({ "distance" }) do
        choices(order, nil, false, function()
            N._Goals(three())
            t:eq(F.State(), nil, order .. ": exactly what the order gives")
            local usual = route()
            t:eq(usual, "a c b", "the usual route")
            clickUp(t, GIZELTON)
            t:eq(F.State(), "first", "changed by you, the rest is there")
            t:eq(X:Mode(), "custom", "the route calls itself a Custom route")
            t:ok(X:IsCustom() and not F.Active(), "but not one of picked lines: kinds, zones and errands as ever")
            t:eq(ns.theme.route.hex, ns.theme:ModeColor("custom").hex, "in its colour")
            t:eq(X:Base(), order, "the rest is planned by " .. order)
            t:eq(#ns.db.nav.focus, 0, "no lines")
            t:eq(route(), "b c a", "Gizelton, then the rest planned from where he is")
            t:eq(N.HeldWhy("test:up-b"), "you picked it", "held as your pick, never a broken promise")
            t:eq(F.StateText(), "Custom route: Cork Gizelton first, then the rest", "the bar's words")
            t:ok(said[1] and said[1]:find("Cork Gizelton first", 1, true) ~= nil, "and the chat's: " .. tostring(said[1]))
        end)
    end
end)

ns:Register("test", "up arrow: one after another: the last clicked first, the earlier ones next, in order", function(t)
    local N, F, PK = ns.nav, ns.focus, ns.picks
    choices("distance", nil, false, function()
        local d = goal("test:up-d", 50, "D")
        N._Goals({ NATAKAS, OTHER, GIZELTON, d })
        clickUp(t, OTHER); clickUp(t, NATAKAS); clickUp(t, GIZELTON)
        t:eq(route(), "b a c d", "three clicks: the last first, then the one before, then the first; then the rest")
        t:eq(F.StateText(), "Custom route: Cork Gizelton, then Natakas Longhorn, then Another, then the rest", "and the bar says so")
        clickUp(t, OTHER)
        t:eq(route(), "c b a d", "one of them clicked again: to the top, once")
        t:eq(#PK.List(), 3, "still three")
        local off = N.CustomStepItem(GIZELTON)
        t:eq(off.text, F.OFF, "its menu takes it off")
        t:runs("its click", off.func)
        t:eq(route(), "c a d b", "the others keep their order, and it's planned with the rest")
        t:eq(F.State(), "first", "still changed by you")
        -- Kept over a reload.
        local kept = PK.Load({ picks = PK.Read(PK.List()), selectedKey = ns.db.nav.selectedKey })
        t:ok(kept and kept.first == "test:up-c" and #kept.queue == 2 and kept.queue[2].title == "Natakas Longhorn", "a reload keeps them all")
        kept = PK.Load({ selectedKey = "test:up-c" })
        t:ok(kept and kept.first == "test:up-c" and #kept.queue == 1, "a save from before: its one step")
        t:eq(PK.Load({}), nil, "none: none")
    end)
end)

ns:Register("test", "up arrow: done, by the radio or by the bar: the same route as if never changed", function(t)
    local N, F, X, PK, RW, RS = ns.nav, ns.focus, ns.xpValue, ns.picks, ns.routeWatch, ns.routeSettle
    local function mess()   -- (what heading for it leaves behind)
        RW.held, RW.heldText, RW.sinceKey, RW.since = "test:up-b", "Cork Gizelton", "test:up-b", time()
        RS.pending, RS.frozen = { key = "test:up-b" }, { key = "test:up-b" }
        N.trip = { key = "test:up-b", till = time() + 600 }
    end
    local function clean(how, order)
        t:eq(F.State(), nil, how .. ": not changed any more")
        t:eq(X:Mode(), order, how .. ": it says " .. order)
        t:ok(N.selection == nil and ns.db.nav.selectedKey == nil and not PK.Any(), how .. ": no pick left")
        t:ok(RW.held == nil and RW.sinceKey == nil and RS.pending == nil and RS.frozen == nil and N.trip == nil, how .. ": nothing holds the first step")
        t:eq(route(N.keepBack and N.keepBack.key), "a c b", how .. ": the route as it was")
    end
    choices("distance", nil, false, function()
        N._Goals(three())
        with(N, "Collect", function() end, function()
            clickUp(t, GIZELTON); mess()
            X:SetMode("distance")
            clean("the Shortest radio", "distance")
            clickUp(t, GIZELTON); mess()
            X:SetMode("distance")
            clean("the Shortest radio", "distance")
            X:SetMode("distance")
            clickUp(t, OTHER); clickUp(t, GIZELTON); mess()
            F.ClearClick()
            clean("the bar", "distance")
        end)
        -- Done: gone from the steps, two gatherings running, and not in the first seconds after a load.
        clickUp(t, GIZELTON)
        N._Goals({ NATAKAS, OTHER })
        said = {}
        with(PK, "There", function(e) return e.key == "test:up-b" and "gone" or "on" end, function()
            with(N, "loadedAt", GetTime() - 5, function() PK.Look(); PK.Look() end)
            t:ok(PK.Any() and #said == 0, "not in the first 20 s after a load (quest data may not be in)")
            with(N, "loadedAt", GetTime() - 60, function()
                PK.Look()
                t:ok(PK.Any(), "missing once: it may only be flickering")
                PK.Look()
                t:ok(not PK.Any() and F.State() == nil and X:Mode() == "distance", "missing twice: done, and it's Shortest again")
                PK.Look()
            end)
        end)
        t:ok(#said == 1 and said[1] == "Back to Shortest.", "said once: " .. table.concat(said, " | "))
        t:eq(route(), "a c", "the usual route")
        -- Two, one done: the other leads, and nothing is said.
        N._Goals(three())
        clickUp(t, OTHER); clickUp(t, GIZELTON)
        said = {}
        with(PK, "There", function(e) return e.key == "test:up-b" and "gone" or "on" end, function()
            with(N, "loadedAt", GetTime() - 60, function() PK.Look(); PK.Look() end)
        end)
        t:ok(#said == 0 and N.selection and N.selection.first == "test:up-c" and F.State() == "first", "one of two done: the other leads, still a Custom route")
    end)
end)

ns:Register("test", "up arrow: a step across the sea: its crossing leads, then the step, then your order again", function(t)
    local N, PK, F, C = ns.nav, ns.picks, ns.focus, ns.crossings
    local cross = { key = "cross:up", text = "Hearthstone to Undercity", toCont = 0, provider = "crossing", points = { { cont = 1, wx = 0, wy = 0 } } }
    local function keys() local out = {} for i, e in ipairs(PK.List()) do out[i] = e.key end return table.concat(out, " ") end
    choices("distance", nil, false, function()
        with(N, "loadedAt", GetTime() - 60, function() with(N, "allSteps", {}, function() with(N, "blockedGoals", {}, function()
            with(N, "PlayerPos", function() return { cont = 1, wx = 0, wy = 0 } end, function() with(C, "last", { cross }, function()
                N._Goals({ cross, NATAKAS, OTHER, GIZELTON })
                clickUp(t, GIZELTON)
                t:eq(keys(), "cross:up test:up-b", "the crossing on top, the step after it")
                PK.Look(); PK.Look()
                t:eq(keys(), "cross:up test:up-b", "both stay while you're on your way")
            end) end)
            -- Landed: the crossing is gone from the steps.
            with(N, "PlayerPos", function() return ME end, function() with(C, "last", {}, function()
                N._Goals(three())
                PK.Look(); PK.Look()
                t:ok(keys() == "test:up-b" and N.selection.first == "test:up-b" and F.State() == "first", "over there: the step you clicked leads: " .. keys())
                t:eq(route(), "b c a", "and the rest after it")
                said = {}
                N._Goals({ NATAKAS, OTHER })
                PK.Look(); PK.Look()
                t:ok(not PK.Any() and F.State() == nil and said[1] == "Back to Shortest.", "done: your order again, said: " .. tostring(said[1]))
            end) end)
        end) end) end)
    end)
end)

ns:Register("test", "up arrow: the step that led before is kept as if you'd never clicked", function(t)
    local N, PK = ns.nav, ns.picks
    choices("distance", nil, false, function()
        N._Goals(three())
        with(N, "plan", { { goal = OTHER } }, function() clickUp(t, GIZELTON) end)
        with(N, "plan", { { goal = GIZELTON } }, function() clickUp(t, NATAKAS) end)
        PK.Undo("test")
        t:eq(N.keepBack and N.keepBack.key, "test:up-c", "the step before the first click, not one you clicked")
        N.keepBack = nil
        with(N, "plan", { { goal = OTHER } }, function() clickUp(t, GIZELTON) end)
        PK.before.at = time() - PK.BACK_SECS - 5
        PK.Undo("test")
        t:ok(N.keepBack ~= nil and N.keepBack.key == nil, "long ago: nothing is kept, the order starts afresh")
    end)
end)

ns:Register("test", "up arrow: Ctrl+click makes a custom route of only that step", function(t)
    local N, F = ns.nav, ns.focus
    for _, order in ipairs({ "distance", "custom" }) do
        choices(order, order == "custom" and { { key = "test:up-a", title = "Natakas" } } or nil, true, function()
            N._Goals(three())
            clickUp(t, GIZELTON)
            t:eq(ns.db.nav.sorter, "custom", order .. ", Ctrl+click: a Custom route")
            t:ok(F.State() == "lines" and F.LineKeys()["test:up-b"] == true and #ns.db.nav.focus == 1, "whose one line is the step")
            t:eq(F.StateText(), "Custom route: only Cork Gizelton", "the bar's words")
        end)
    end
    -- After a plain click: that one goes too.
    local held = { ctrl = false }
    choices("distance", nil, held, function()
        N._Goals(three())
        clickUp(t, NATAKAS)
        held.ctrl = true
        clickUp(t, GIZELTON)
        t:ok(F.State() == "lines" and F.LineKeys()["test:up-b"] and #ns.picks.List() == 0, "what you had put first waits with the rest")
        F.ClearClick()
        t:ok(F.State() == "first" and ns.picks.Has({ key = "test:up-a" }) == 1, "and goes first again after x back")
    end)
end)

ns:Register("test", "up arrow: on a custom route of picked lines a click adds the step and puts it first", function(t)
    local N, F = ns.nav, ns.focus
    choices("custom", { { key = "test:up-a", title = "Natakas" } }, false, function()
        N._Goals(three())
        t:eq(F.State(), "lines", "a custom route of one step")
        clickUp(t, GIZELTON)
        t:eq(F.State(), "lines", "still of picked lines")
        t:ok(#ns.db.nav.focus == 2 and F.LineKeys()["test:up-b"] and F.LineKeys()["test:up-a"], "the step joined them")
        t:eq(N.selection and N.selection.first, "test:up-b", "and it's first")
        -- Gathering: the custom route's steps, with the step put first.
        local out = F.WithPick({ NATAKAS }, three(), N.selection.first)
        t:ok(#out == 2 and out[2] == GIZELTON, "the step put first is on the custom route's steps")
        t:eq(#F.WithPick({ NATAKAS }, three(), "test:up-a"), 1, "one there already: not twice")
        t:eq(#F.WithPick({ NATAKAS }, { NATAKAS, OTHER }, "test:gone"), 1, "one that's gone: nothing")
        t:eq(#F.WithPick({ NATAKAS }, { NATAKAS, OTHER }, nil), 1, "no pick: the custom route's steps alone")
    end)
end)

ns:Register("test", "up arrow: a line that's one step leaves once it was there and is gone", function(t)
    local N, F = ns.nav, ns.focus
    choices("custom", { { key = "test:up-a", title = "Natakas" }, { key = "test:up-z", title = "Never seen" } }, false, function()
        with(N, "loadedAt", GetTime() - 60, function()
            F.Filter(three(), true)
            F.Filter({ OTHER }, true)
            t:eq(#ns.db.nav.focus, 2, "missing once: it stays")
            F.Filter({ OTHER }, true)
            t:ok(#ns.db.nav.focus == 1 and ns.db.nav.focus[1].key == "test:up-z", "missing twice: done; one that was never there waits, as before")
        end)
    end)
end)

ns:Register("test", "up arrow: what you put first stays on the route whatever is unticked or cut", function(t)
    local PK = ns.picks
    choices("distance", nil, false, function()
        ns.nav._Goals(three())
        clickUp(t, GIZELTON)
        local keys = PK.Keys(three())
        t:eq(keys and keys["test:up-b"], 1, "its key, among the steps gathered")
        local out = PK.Keep({ NATAKAS }, three(), keys)
        t:ok(#out == 2 and out[2] == GIZELTON, "cut by a zone or a kind: back on, and only it")
        t:eq(#PK.Keep({ NATAKAS, GIZELTON }, three(), keys), 2, "there already: not twice")
        t:eq(#PK.Keep({ NATAKAS }, three(), nil), 1, "nothing put first: the cut stands")
        t:ok(ns.nav.PickedKeep()(GIZELTON) and not ns.nav.PickedKeep()(OTHER), "and it stays on the main route when profession steps don't")
    end)
end)

ns:Register("test", "up arrow: a quest line or a dungeon run put first leads as one, and one that waits lets the next lead", function(t)
    local PK, P, F = ns.picks, ns.planner, ns.focus
    local a, b, c = goal("987654401:1", 500), goal("987654401:2", 400), goal("test:up-c", 100)
    local list = { { quest = 987654401, title = "A line" }, { key = "test:gone" }, { key = "test:up-c" } }
    local o
    with(F, "IdsOf", function(e) return e.quest and { e.quest } or nil end, function()
        o = PK.Order(list, function(e) return PK.StepsOf(e, { a, b, c }) end)
    end)
    t:ok(o and o.first == nil and o.n == 2, "the line leads, by whichever of its steps is best; the missing one doesn't count")
    t:ok(o.keys["987654401:1"] == 1 and o.keys["987654401:2"] == 1 and o.keys["test:up-c"] == 2, "then the next")
    local plan = P:Plan(ME, { a, b, c, goal("test:up-x", 10) }, { areaFirst = false, tour = o.keys, lead = o.keys, picks = o.keys })
    local keys = {}
    for i, e in ipairs(plan or {}) do keys[i] = e.goal.key end
    t:eq(table.concat(keys, " "), "987654401:2 987654401:1 test:up-c test:up-x", "the line's steps, the next one, then the rest")
    t:eq(PK.Order(list, function() return {} end), nil, "none here: your usual order meanwhile")
    -- A hand-in put first brings its objectives with it.
    local turnin = goal("987654402:done", 600)
    turnin.deps = { "987654402:1" }
    plan = P:Plan(ME, { goal("987654402:1", 800), turnin, c }, { areaFirst = false, first = "987654402:done", by = "you picked it", picks = { ["987654402:done"] = 1 } })
    keys = {}
    for i, e in ipairs(plan or {}) do keys[i] = e.goal.key end
    t:eq(table.concat(keys, " "), "987654402:1 987654402:done test:up-c", "a hand-in put first: its objective, it, then the rest")
end)

ns:Register("test", "up arrow: its tooltip and its picture follow Ctrl; a pick isn't a broken promise", function(t)
    local M, N, RW, P = ns.mapOverlay, ns.nav, ns.routeWatch, ns.planner
    local held = { ctrl = false }
    choices("distance", nil, held, function()
        t:eq(N.OrderWords(), "your route (Shortest)", "the route in words: Shortest")
        local lines = M.UpTipLines(N.OrderWords(), false, false)
        t:eq(lines[1], "Do this first", "Ctrl up: the words of every such entry")
        t:ok(lines[2]:find("Click: it goes to the top", 1, true) and lines[2]:find("back on your route (Shortest)", 1, true), "a click: " .. lines[2])
        t:eq(lines[3], N.CTRL_ONLY, "and what Ctrl makes of it")
        t:eq(M.UpTipLines("x", true)[1], "Only this quest", "Ctrl held")
        t:eq(M.UpTipLines("x", true, nil, nil, "step")[1], "Only go here", "a step that isn't a quest's")
        t:eq(M.UpTipLines("x", false, true)[2], N.CLICK_JOINS, "on a custom route of picked lines: it joins them")
        local go = M.MakeHandle(UIParent, 16)
        go:SetPoint("CENTER", UIParent, "CENTER", 0, -3000)   -- (off the screen)
        local tips = 0
        go.UpTip = function() tips = tips + 1 end
        go:Paint(true)
        t:ok(not go.under:IsShown(), "pointed at: a ^")
        M.hotUp = go
        held.ctrl = true
        M.PaintUp()
        t:ok(go.under:IsShown(), "Ctrl down: a line under it")
        go:Paint(false)
        t:ok(not go.under:IsShown(), "not while the mouse is elsewhere")
        held.ctrl = false
        M.PaintUp()
        t:ok(not go.under:IsShown(), "Ctrl up: the ^ again")
        M.hotUp = nil
        t:ok(pcall(M.PaintUp), "and nothing when no ^ is pointed at")
        go:Hide()
    end)
    -- The tooltip as the mouse makes it.
    local rows = M._ListRows and M._ListRows()
    local row = rows and rows[2]
    if row and row.go and row.go:GetScript("OnEnter") then
        local keep = { row.key, row.goal, row.go.active }
        row.key, row.goal, row.go.active = "test:up-b", GIZELTON, false
        local ok = pcall(row.go:GetScript("OnEnter"), row.go)
        local text = {}
        for i = 1, GameTooltip:NumLines() do
            local fs = _G["GameTooltipTextLeft" .. i]
            text[#text + 1] = fs and fs:GetText() or ""
        end
        pcall(row.go:GetScript("OnLeave"), row.go)
        row.key, row.goal, row.go.active = keep[1], keep[2], keep[3]
        if M.Preview then pcall(M.Preview, M, nil) end
        if ns.hoverList and ns.hoverList.Flush then pcall(ns.hoverList.Flush) end
        local all = table.concat(text, " | ")
        t:ok(ok and all:find(N.CTRL_ONLY, 1, true) ~= nil and all:find(N.CustomAddLabel(false, "step"), 1, true) ~= nil, "the ^'s tooltip: " .. all)
    end
    -- RouteWatch: the first step turning to the step you put first is your pick, kept.
    local saved = { ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy }
    local ok, err = pcall(function()
        ns.db.nav.promises, RW.promisesNow, P.steady, P.keepWhy = {}, {}, nil, nil
        with(ns.problems, "Note", function() end, function()
        with(ns, "Log", function() end, function()
            local old = { key = "test:up-a", text = "Natakas Longhorn", yards = 100, onRoute = true, newToOld = 500 }
            local new = { key = "test:up-b", text = "Cork Gizelton", yards = 600 }
            RW.trip0 = { key = "test:up-a", yards = 900, t = 100 }
            t:eq(RW.CheckPromise(old, new, { t = 200, why = "you picked it" }), nil, "800 yd toward Natakas, then your ^ on Gizelton: no broken promise")
            RW.trip0 = { key = "test:up-a", yards = 900, t = 100 }
            t:ok(RW.CheckPromise(old, new, { t = 200 }) ~= nil, "the same change without your pick would be one")
        end) end)
    end)
    ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy = saved[1], saved[2], saved[3], saved[4], saved[5]
    if not ok then error(err, 0) end
    local LP = ns.loginPromise
    t:eq(LP.ChoiceWords({ order = "distance", custom = "" }, { order = "custom", custom = "", pick = "a" }), "you picked a step to go first", "over a logout: your pick, not another order")
    t:ok(LP.ChoiceKey({ order = "custom", custom = "", pick = "a" }) ~= LP.ChoiceKey({ order = "custom", custom = "", pick = "b>a" }), "a second one is a new choice")
end)
