-- Self-tests for Flow Planner's list of your route (Nav/PlanList.lua, 26.53.121). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local PL, V, FP, N = ns.planList, ns.planView, ns.flowPlan, ns.nav

-- A made-up route: two places here, one of them twice, a boat, and a place beyond it. (The maps' numbers are nobody's.)
local NAMES = { [990001] = "Testing Fields", [990002] = "Test Hills", [990003] = "Far Test" }
local function step(key, map, o)
    local g = { key = key, text = key, points = {} }
    for k, v in pairs(o or {}) do g[k] = v end
    return { goal = g, point = map and { map = map, cont = map == 990003 and 0 or 1, wx = map - 990000, wy = 0 } or nil, leg = 10, cum = 10 }
end
local function route()
    return {
        step("900001:done", 990001), step("pickup:900002", 990001), step("900003:1", 990001),
        step("900004:1", 990002), step("900004:done", 990002), step("repair", nil),
        step("pickup:900005", 990001),
        step("cross:test", 990001, { toCont = 0, text = "Boat to Far Test", deps = { "900004:1" } }),
        step("900002:1", 990003, { deps = { "cross:test" } }), step("dungeon:t", 990003, { title = "Test Keep", deps = { "pickup:900005" } }),
    }
end
local function placeOf(s)
    if s.goal.key == "dungeon:t" then return "dungeon:t", "Test Keep" end
    local m = s.point and s.point.map
    if m then return "z:" .. m, NAMES[m] end
end
local function names(stops)
    local out = {}
    for i, s in ipairs(stops) do out[i] = s.name end
    return table.concat(out, " > ")
end
PL._case = { route = route, placeOf = placeOf, step = step }

ns:Register("test", "plan list: the route's own steps in its own order, gathered by place, none left out", function(t)
    local r = route()
    local stops, n = PL.Stops(r, placeOf)
    t:eq(names(stops), "Testing Fields > Test Hills > Testing Fields > Boat to Far Test > Far Test > Test Keep", "the stops")
    t:eq(n, 5, "the boat is a way, not a stop")
    local i = 0
    for _, s in ipairs(stops) do for _, e in ipairs(s.steps) do i = i + 1; t:ok(e == r[i], "step " .. i .. " where the route has it") end end
    t:eq(i, #r, "all of them")
    t:ok(stops[1].key ~= stops[3].key and stops[3].place == stops[1].place, "a place that comes twice is two stops")
    t:eq(#stops[2].steps, 3, "a step with no place goes with the stop it's done at")
    t:eq(#(PL.Stops({}, placeOf)), 0, "no route")
    t:eq(#(PL.Stops(nil, placeOf)), 0, "none planned yet")
end)

ns:Register("test", "plan list: what there is to do at a stop, and why it comes there", function(t)
    local stops = PL.Stops(route(), placeOf)
    t:eq(PL.Words(stops[1]), "1 hand-in, 1 quest to do, 1 to pick up", "each kind counted")
    t:eq(PL.Words(stops[2]), "1 quest to do, repair", "a quest done and handed in at one place is one, an errand in its own words")
    t:eq(PL.Words(stops[4]), "", "a way has nothing to do")
    local o = { picked = function() return false end, sea = function() return "Far Land" end }
    t:eq(PL.Why(stops, 2, o), "Before you leave for Far Land.", "the boat waits for it")
    t:eq(PL.Why(stops, 3, o), "Needed first for: dungeon:t.", "the dungeon needs it")
    t:eq(PL.Why(stops, 4, o), "The way to Far Test.", "a way says where to")
    t:eq(PL.Why(stops, 6, o), "Next on the way.", "nothing special")
    t:eq(PL.Why(stops, 6, { picked = function(k) return k == "dungeon:t" end }), "You put it first.", "one you clicked")
    t:eq(PL.Why(stops, 6, { picked = function() return "own" end }), "In your own order.", "one of an order you made")
    local zones = { ["z:990001"] = true, ["z:990002"] = false, ["z:990003"] = false }
    local two = PL.Stops({ step("a", 990001), step("b", 990002) }, placeOf)
    t:eq(PL.Why(two, 1, { zoneOn = function(p) return zones[p] end }), "One of your zones: those go first.", "your zones first")
    t:eq(PL.Why(two, 2, { zoneOn = function(p) return zones[p] end }), "After your own zones.", "then the others")
    t:eq(PL.Why(two, 2, { secs = { ["z:990002"] = 250 } }), "Next on the way.  About 4 min to get there.", "and the way")
end)

ns:Register("test", "plan list: the quests you've started, by zone, with what's too hard for now", function(t)
    local function at(zone, more) local p = { key = "z:" .. zone, zone = zone, cont = 1 } for k, v in pairs(more or {}) do p[k] = v end return p end
    local by, n, zones, hard = PL.Started({
        { title = "A", place = at(990001) }, { title = "B", place = at(990001), tough = true }, { title = "C", place = at(990001), complete = true, tough = true },
        { title = "D", place = { key = "d:X", zone = "d:X", dungeon = true, entrance = 990002 } }, { title = "E", place = { key = "?", unknown = true } } })
    t:ok(n == 5 and zones == 2 and hard == 1, "five in two zones, one too hard")
    local z = by[990001]
    t:ok(z.n == 3 and z.hand == 1 and z.hard == 1, "a finished one is a hand-in, never too hard")
    t:eq(by[990002].n, 1, "a dungeon's counts where its entrance is")
    t:eq(PL.StartedWords(n, zones, hard), "5 quests started, in 2 zones, 1 too hard for now.", "in a line")
    t:eq(PL.StartedWords(1, 1, 0), "1 quest started, in 1 zone.", "one")
    t:eq(PL.StartedWords(0, 0, 0), nil, "none")
end)

ns:Register("test", "plan list: a stop says which zone is being finished first, and what comes after it", function(t)
    local zones = { ["z:990001"] = true, ["z:990002"] = true }
    local stops = PL.Stops({ step("a", 990002), step("b", 990001), step("c", 990002), step("d", 990003) }, placeOf)
    local o = { zoneOn = function(p) return zones[p] end, finish = { place = "z:990001", name = "Test Hills", words = "Being finished first: 7 quests to go." } }
    t:eq(PL.Why(stops, 1, o), "First on the way.", "one on the way there")
    t:eq(PL.Why(stops, 2, o), "Being finished first: 7 quests to go.", "that zone")
    t:eq(PL.Why(stops, 3, o), "After Test Hills, which is finished first.", "your next one")
    t:eq(PL.Why(stops, 4, o), "Next on the way.", "a place no zone rule is about, as a city")
    t:eq(ns.finishZone.Go({ n = 7, hard = 2, new = 3 }), "7 quests to go, 2 too hard for now", "the Flow Router's own words")
end)

ns:Register("test", "plan list: whose order it is: yours, a custom route, a mode, a party's", function(t)
    t:eq(PL.Order({ order = "shortest path" }), "shortest path", "Flow's")
    t:eq(PL.Order({ order = "shortest path", state = "first", led = true }), "your own order, then shortest path", "changed by you")
    t:eq(PL.Order({ order = "shortest path", state = "first" }), "shortest path", "only added to, or something taken off: the order is the same")
    t:eq(PL.Order({ order = "x", state = "lines", custom = "Custom route: only A" }), "Custom route: only A", "a custom route")
    t:ok(PL.Order({ order = "x", state = "lines", idle = true, custom = "c" }):find("while your custom route waits", 1, true) ~= nil, "one that waits")
    t:eq(PL.Order({ order = "x", mode = "Auto: Test Hills" }), "Auto: Test Hills", "Auto")
    t:eq(PL.Order({ order = "x", mode = "Professions mode: Cooking", state = "first", led = true }), "your own order, then Professions mode: Cooking", "professions mode, changed by you")
    t:eq(PL.Order({ order = "x", party = true, state = "first" }), "your party's shared route", "a shared route")
    t:ok(type(PL.OrderWords()) == "string", "and now")
end)

ns:Register("test", "plan list: the way in all is said only when every leg is known", function(t)
    local spots = { { key = "a", spot = { x = 70 } }, { key = "a", spot = { x = 140 } }, { key = "b", spot = { x = 700 } } }
    local function cost(a, b) return math.abs(a.x - b.x) end
    local all, by = PL.Way({ x = 0 }, spots, cost, 7)
    t:near(all, 100, 1e-6, "seconds past all of them")
    t:ok(by and by.a == 10 and by.b == 80, "to each stop, to its first step")
    t:eq(PL.Way({ x = 0 }, spots, function(a, b) if b.x < 700 then return cost(a, b) end end, 7), nil, "a leg nobody knows")
    t:eq(PL.Way({ x = 0 }, { { key = "a", spot = false } }, cost, 7), nil, "a step with no place")
end)

ns:Register("test", "plan list: what isn't on the route is listed with why: skipped, waiting, later, to drop", function(t)
    local stops, n = PL.Stops(route(), placeOf)
    local why = {}
    for i in ipairs(stops) do why[i] = PL.Why(stops, i, {}) end
    local rest = PL.Rest({ { id = 1, title = "On it", word = "now", onRoute = true }, { id = 2, title = "Later", word = "later", why = "in Kalimdor", level = 40 },
        { id = 3, title = "Old", word = "drop", why = "far under you" }, { id = 4, title = "A run", word = "run", why = "for a run" } })
    t:eq(#rest, 3, "a quest on the route isn't there too")
    local r = { stops = stops, n = n, why = why, secs = 1500, rest = rest, skipped = { { goal = { key = "s", text = "Skipped one" }, back = "back at level 9" } },
        waits = { { key = "w", text = "Waiting one", blockedBy = "Needs level 50" } } }
    local function lines(openKind)
        local out = {}
        for _, l in ipairs(PL.Lines(r, { open = { [stops[2].key] = true }, openKind = openKind, text = function(s) return s.goal.text end })) do out[#out + 1] = l end
        return out
    end
    local function has(list, words) for _, l in ipairs(list) do if tostring(l.text or l.say or l.why):find(words, 1, true) then return l end end end
    local folded = lines({})
    local shown = 0
    for _, l in ipairs(folded) do if l.step then shown = shown + 1 end end
    t:eq(shown, 3, "an opened stop's steps, no others")
    t:ok(folded[1].first and has(folded, "now") == folded[1], "the one you're on is marked")
    t:ok(has(folded, "About 25 min of travel in all.") ~= nil, "the way in all")
    t:ok(has(folded, "Skipped steps: 1") and has(folded, "Steps that wait: 1") and has(folded, "Quests for later: 2") and has(folded, "Quests you could drop: 1"), "a line each")
    t:eq(has(folded, "Needs level 50"), nil, "folded")
    local open = lines({ skipped = true, waits = true, later = true, drop = true })
    t:ok(has(open, "back at level 9") and has(open, "Needs level 50") and has(open, "in Kalimdor") and has(open, "far under you"), "each says why")
    t:ok(has(PL.Lines({ stops = {}, n = 0, why = {}, none = "Nothing" }, { open = {}, openKind = {} }), "Nothing") ~= nil, "an empty route says so")
end)

-- The window, if it's open, without what you've typed in its search box. (What was typed stays out, as when it's closed.)
function PL._fresh() if V.typed then V.ClearFind() end end
-- fn() with the made-up route as yours, and the window on it; nothing of what it last worked out from your log, no changes to undo.
function PL._with(steps, fn)
    local db, open, kinds, L, R = ns.db.plan, V.open, V.openKind, V.offset.left, V.offset.right
    PL._fresh()
    ns.db.plan = {}
    V.open, V.openKind, V.offset.left, V.offset.right = {}, {}, 0, 0
    local ok, err = pcall(with, N, "plan", steps, function()
        with(PL, "Look", function() end, function() with(PL, "PlaceOf", placeOf, function() with(PL, "extra", {}, function()
        with(ns.planMoves, "done", {}, function() with(ns.planMoves, "ahead", nil, function()
        with(FP, "Dungeons", function() return {} end, function() with(FP, "Zones", function() return {} end, fn) end)
        end) end) end) end) end)
    end)
    ns.db.plan, V.open, V.openKind, V.offset.left, V.offset.right = db, open, kinds, L, R
    if not ok then error(err, 0) end
end

ns:Register("test", "click: Flow Planner opens on the route you have, and opening and closing it changes nothing", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local asked = 0
    local ok, err = pcall(PL._with, route(), function()
        with(N, "RequestCollect", function() asked = asked + 1 end, function() with(N, "Ticked", function() asked = asked + 1 end, function() with(N, "ByHand", function() asked = asked + 1 end, function()
        with(N, "hiddenGoals", { { key = "900009:1", text = "Skipped one" } }, function()
            local picks = ns.picks.Choice()
            local f = V.Show()
            t:ok(f.rightTitle:GetText():find("5 stops, 10 steps", 1, true) ~= nil, "the whole route: " .. tostring(f.rightTitle:GetText()))
            local function row(has) return FP._rowWith("right", has) end
            local function click(b, button) local okC, e = pcall(b:GetScript("OnClick"), b, button or "LeftButton"); t:ok(okC, "a click answers: " .. tostring(e)); pcall(b:GetScript("OnEnter"), b) end
            local top = row(function(l) return l.first end)
            t:ok(top and top.line.stop.steps[1].goal.key == "900001:done", "the first is the arrow's step")
            click(top)
            local s = row(function(l) return l.step ~= nil end)
            t:ok(s ~= nil, "a stop opens to its steps")
            local menu
            if s then with(ns.menu, "Open", function(_, items) menu = items end, function() click(s, "RightButton") end) end
            t:ok(menu and #menu > 2, "a step has its usual menu")
            click(top)
            t:eq(row(function(l) return l.step ~= nil end), nil, "and folds")
            V.offset.right = 99
            V.Paint()
            t:ok(row(function(l) return l.kind == "skipped" end) ~= nil, "the skipped steps have a line")
            V.Look4New()
            f.close:GetScript("OnClick")(f.close)
            t:eq(asked, 0, "no gathering, no new plan")
            t:eq(ns.picks.Choice(), picks, "nothing put first")
        end) end) end) end)
    end)
    t:ok(ok, "the window works" .. (ok and "" or (": " .. tostring(err))))
    if shown then V.Show() end
end)

ns:Register("test", "click: Flow Planner: Bring back takes the skip off a step", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local back
    local ok, err = pcall(PL._with, route(), function()
        with(N, "hiddenGoals", { { key = "900009:1", text = "Skipped one" } }, function() with(N, "Unhide", function(_, key) back = key end, function()
            local f = V.Show()
            V.openKind.skipped = true
            V.offset.right = 99
            V.Paint()
            local b = FP._rowWith("right", function(l) return l.skipped ~= nil end)
            t:ok(b and b.back:IsShown(), "its button is there")
            if b then b.back:GetScript("OnClick")(b.back) end
            f:Hide()
        end) end)
    end)
    t:ok(ok, tostring(err))
    t:eq(back, "900009:1", "that step")
    if shown then V.Show() end
end)

ns:Register("test", "plan list: drawn again only when the route is another one, and nothing in a dungeon", function(t)
    local shown = V._Frame() and V._Frame():IsShown()
    local drawn, looked = 0, 0
    local ok, err = pcall(PL._with, route(), function()
        local f = V.Show()
        with(V, "Paint", function() drawn = drawn + 1 end, function() with(PL, "Look", function() looked = looked + 1 end, function()
            V.Look4New(); V.Look4New(); V.Look4New()
            t:ok(drawn == 1 and looked == 1, "the same route is drawn once")
            table.remove(N.plan, 1)
            V.Look4New(); V.Look4New()
            t:ok(drawn == 2 and looked == 2, "another one again")
            table.remove(N.plan, 1)
            with(ns.inside, "stand", { kind = "party" }, function() V.Look4New() end)
            t:ok(drawn == 2 and looked == 2, "not in a dungeon")
        end) end)
        f:Hide()
    end)
    t:ok(ok, tostring(err))
    if shown then V.Show() end
end)
