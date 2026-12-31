-- Self-tests for the arrow's panel inside a dungeon and "What's next?" (26.53.33: Nav/InsideView.lua, Nav/WaysOut.lua).
--
-- "After I finish a dungeon, I need to know if I should hearth, because then I don't need to run out." Where you are is said
-- with ns.inside.stand; only Flow's own functions are stood in for, never a game one.

local _, ns = ...

local DUNGEON = { kind = "party", name = "A Test's Dungeon", difficulty = 1, id = 999911 }

-- tbl[name] = value for each { tbl, name, value } while fn runs.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
local function names(ways)
    local out = {}
    for i, w in ipairs(ways) do out[i] = w.name or w.kind end
    return table.concat(out, ", ")
end

ns:Register("test", "ways out: the soonest first and marked, a cooldown counted, the stone always there", function(t)
    local WA = ns.waysOut
    local out = WA.Order({
        { kind = "run", sec = 900 },
        { kind = "hearth", name = "Inn", home = true, sec = 300 },
        { kind = "spell", name = "Teleport: Moonglade", sec = 700 },
    }, true)
    t:eq(names(out), "Inn, Teleport: Moonglade, run", "by the time to your next step")
    t:ok(out[1].best and not out[2].best and not out[3].best, "one is marked")
    -- 40 minutes of cooldown: the wait is in its time, so running out is quicker, and it's still told.
    out = WA.Order({ { kind = "run", sec = 900 }, { kind = "hearth", name = "Inn", home = true, sec = 2700, wait = 2400 } }, true)
    t:eq(names(out), "run, Inn", "a stone that isn't ready comes after")
    t:ok(out[1].best, "and running out is the quickest")
    -- Two ways home: the one that's there sooner.
    out = WA.Order({ { kind = "hearth", name = "stone", home = true, sec = 2700, wait = 2400 },
        { kind = "recall", name = "recall", home = true, sec = 300, wait = 0 }, { kind = "run", sec = 400 } }, true)
    t:eq(names(out), "recall, run", "Astral Recall is ready and the stone isn't: one line for the inn")
    -- As quick as each other: the one that costs you least.
    out = WA.Order({ { kind = "hearth", name = "Inn", home = true, sec = 300 }, { kind = "run", sec = 300 } }, true)
    t:eq(names(out), "run, Inn", "the same time: keep the cooldown")
end)

ns:Register("test", "ways out: a way that leads nowhere useful is left out, unless a quest can be handed in there", function(t)
    local WA = ns.waysOut
    local function ways(hands) return { { kind = "run", sec = 300 }, { kind = "spell", name = "far", sec = 1200, hands = hands },
        { kind = "portal", name = "unknown", hands = {} }, { kind = "hearth", name = "Inn", home = true, sec = 1500 } } end
    t:eq(names(WA.Order(ways({}), true)), "run, Inn", "much slower, or no way on: gone; the stone stays, it's what you're asking about")
    t:eq(names(WA.Order(ways({ "A quest" }), true)), "run, far, Inn", "a hand-in there may decide it for you")
    -- No step outside: only what can still be useful, and nothing is called the quickest.
    local out = WA.Order(ways({ "A quest" }), false)
    t:eq(#out, 3, "running out, the spell with the hand-in, the stone")
    for _, w in ipairs(out) do t:ok(not w.best, tostring(w.name or w.kind) .. " isn't the quickest to nothing") end
    -- Never a wall of portals.
    out = WA.Order({ { kind = "run", sec = 3000 }, { kind = "portal", name = "a", sec = 100 }, { kind = "portal", name = "b", sec = 200 },
        { kind = "portal", name = "c", sec = 300 } }, true)
    t:eq(names(out), "a, b, run", "two portals at most")
end)

ns:Register("test", "ways out: portals by the mage's level and your side, not where your own spell goes", function(t)
    local WA = ns.waysOut
    local all = ns.travelSpells.All()
    t:eq(#WA.Portals({}, "Horde", all), 0, "no mage: none")
    t:eq(#WA.Portals({ 39 }, "Horde", all), 0, "a mage too low for one")
    t:eq(names(WA.Portals({ 40 }, "Horde", all)), "Portal: Orgrimmar, Portal: Undercity", "from 40")
    t:eq(names(WA.Portals({ 20, 52 }, "Horde", all)), "Portal: Orgrimmar, Portal: Thunder Bluff, Portal: Undercity", "from 50, the highest mage counts")
    t:eq(names(WA.Portals({ 60 }, "Alliance", all)), "Portal: Darnassus, Portal: Ironforge, Portal: Stormwind", "the Alliance's")
    t:eq(names(WA.Portals({ 60 }, "Horde", all, { [1454] = true })), "Portal: Thunder Bluff, Portal: Undercity", "your own teleport goes to Orgrimmar")
end)

ns:Register("test", "ways out: finished quests close to where a way lands, the nearest first", function(t)
    local function at(x) return { cont = 1, wx = x, wy = 0 } end
    local hands = { { key = "1:done", title = "Far", points = { at(5000) } }, { key = "2:done", title = "Second", points = { at(400), at(9000) } },
        { key = "3:done", title = "First", points = { at(50) } }, { key = "4:done", title = "Over there", points = { { cont = 0, wx = 0, wy = 0 } } },
        { key = "5:done", title = "Your step", points = { at(10) } }, { key = "6:done", title = "Behind a wall", points = { at(300) } } }
    local function cost(a, b) return b.wx == 300 and 3000 or math.abs(a.wx - b.wx) end
    t:eq(table.concat(ns.waysOut.Near(at(0), hands, cost, 1000, "5:done"), ", "), "First, Second",
        "by the way there; not another continent's, nor the step you're going to anyway")
    t:eq(ns.waysOut.Names({ "A", "B", "C", "D", "E" }), "A, B, C and 2 more", "at most a few are named")
end)

ns:Register("test", "ways out: which step the ways are weighed by", function(t)
    local WA = ns.waysOut
    local here, spot, over = { cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 900, wy = 0 }, { cont = 0, wx = 5, wy = 5 }
    local quest = { key = "7:1", text = "Loot things", points = { over } }
    local function find(key) return key == "7:1" and quest or nil end
    local step, aim = WA.Aim({ goal = { key = "a", text = "Go there" }, point = spot }, {}, find)
    t:ok(aim == spot and step.text == "Go there" and step.over == nil, "your next step's own place")
    step, aim = WA.Aim({ goal = { key = "c", text = "Bandage", anywhere = true }, point = here },
        { { goal = { key = "c", anywhere = true }, point = here }, { goal = { key = "a", text = "Go there" }, point = spot } }, find)
    t:ok(aim == spot and step.text == "Bandage" and step.over == "Go there", "a step you do where you stand: the one after it, both named")
    step, aim = WA.Aim({ goal = { key = "cross:0", text = "Hearthstone to Undercity", toCont = 0, whyFor = "7:1", cast = {} }, point = here }, {}, find)
    t:ok(aim == over and step.over == "Loot things", "a crossing: the step it's for, over there")
    step, aim = WA.Aim({ goal = { key = "cross:0", text = "Cast it", toCont = 0, cast = {} }, point = here }, {}, find)
    t:ok(step.text == "Cast it" and aim == nil, "a cast whose step isn't known: named, not weighed")
    t:eq(WA.Aim(nil, {}, find), nil, "no step at all")
end)

ns:Register("test", "ways out: the words: the run inside isn't counted, when the stone is ready, a door Flow doesn't know", function(t)
    local WA = ns.waysOut
    local function clock(s) return "at" .. s end
    local rows, head = WA.Rows({ step = { text = "Turn in: A quest" }, ways = {
        { kind = "hearth", name = "Camp Taurajo", sec = 420, best = true, on = "fly to Camp Mojache", hands = { "One", "Two" } },
        { kind = "run", sec = 3900 }, { kind = "portal", city = "Orgrimmar", sec = 4000 } } }, 100, clock)
    t:ok(head:find("Turn in: A quest", 1, true), "your next step first")
    t:ok(rows[1].text:find("Quickest", 1, true) and rows[1].text:find("Hearthstone to Camp Taurajo, about 7 min", 1, true), "in words, not only colour: " .. rows[1].text)
    t:ok(rows[1].sub:find("then fly to Camp Mojache", 1, true) and rows[1].sub:find("hand in there: One, Two", 1, true), rows[1].sub)
    t:ok(rows[2].text:find("Run out, about 1 h 5 min", 1, true) and rows[2].sub:find("the run inside not counted", 1, true), "said plainly")
    t:ok(rows[3].text:find("Ask the mage", 1, true), "something to ask for")
    rows = WA.Rows({ step = { text = "x" }, ways = { { kind = "hearth", name = "Inn", sec = 900, wait = 600, readyAt = 700 } } }, 100, clock)
    t:ok(rows[1].sub:find("ready at at700, the wait counted", 1, true), rows[1].sub)
    rows = WA.Rows({ step = { text = "x" }, ways = { { kind = "hearth", name = "Inn", readyAt = 700, sec = 900 } } }, 800, clock)
    t:ok(rows[1].sub:find("ready now", 1, true), "its time has come since")
    rows, head = WA.Rows({ step = { text = "x" }, noDoor = true, from = "Camp Taurajo", ways = { { kind = "hearth", name = "Inn", why = "Flow doesn't know where that inn is" } } }, 1, clock)
    t:ok(head:find("doesn't know where this dungeon's door is", 1, true) and head:find("planned from Camp Taurajo", 1, true), head)
    t:ok(rows[1].sub:find("doesn't know where that inn is", 1, true), "a way that can't be weighed says why")
    rows, head = WA.Rows({ ways = {} }, 1, clock)
    t:ok(#rows == 0 and head:find("No step of yours", 1, true), "nothing outside: said")
end)

-- A small world: your step 700 yards from the door, your inn beside it, 7 yards a second.
local function world(fn)
    local WA, N, C, HW = ns.waysOut, ns.nav, ns.crossings, ns.hearthWhere
    local step = { key = "81:1", text = "The step outside", points = {} }
    local door = { map = 1, x = 0.1, y = 0.1, cont = 1, wx = 0, wy = 0 }
    local spot = { cont = 1, wx = 700, wy = 0, map = 1 }
    local ready = { key = "82:done", title = "A hand-in", text = "Turn in: A hand-in", points = { { cont = 1, wx = 690, wy = 0 } } }
    local function yards(a, b) return math.abs(a.wx - b.wx) end
    swaps({ { N, "TripSpeed", function() return 7 end }, { C, "OnwardFn", function() return function(a, b) return { yards = yards(a, b), how = "foot" } end end },
        { C, "List", function() return {} end }, { HW, "CostFn", function() return yards end }, { HW, "Ready", function(g) return g == ready end },
        { WA, "Homes", function() return { { kind = "hearth", name = "The Inn", wait = 0, land = { cont = 1, wx = 693, wy = 0 } } } end },
        { WA, "Casts", function() return { { kind = "portal", name = "Portal: Far", city = "Far", wait = 0, land = { cont = 1, wx = 90000, wy = 0 } } } end },
        { N, "Goals", function() return { step, ready } end }, { N, "blockedGoals", {} }, { N, "allSteps", {} } }, function()
        fn(door, { goal = step, point = spot })
    end)
end

ns:Register("test", "ways out: worked out from the door, the hearthstone, and a portal that leads away", function(t)
    world(function(door, choice)
        local ans = ns.waysOut.Look(door, choice, {}, function() end)
        t:eq(#ans.ways, 2, "the portal is far worse than running out: not offered")
        t:eq(ans.ways[1].kind, "hearth", "the inn is next to it")
        t:near(ans.ways[1].sec, 21, 0.01, "10 s of cast, 10 of loading, a second's walk")
        t:near(ans.ways[2].sec, 100, 0.01, "700 yards from the door")
        t:eq(ans.ways[1].hands[1], "A hand-in", "and a quest to hand in there")
        t:eq(#ans.ways[2].hands, 1, "it's near the door as well")
        ans = ns.waysOut.Look(nil, choice, {}, function() end)
        t:ok(ans.noDoor and #ans.ways == 1 and ans.ways[1].kind == "hearth", "no door: only what can be judged")
    end)
end)

ns:Register("test", "inside view: what's worked out as if you stood at the door is put back, an error too", function(t)
    local N, I = ns.nav, ns.inside
    I.stand = DUNGEON
    local at = { map = 7, x = 0.5, y = 0.5, cont = 1, wx = 10, wy = 20 }
    local p, inside = N.AsIfAt(at, function() return N:PlayerPos(), (I.Where()) end)
    t:ok(p.wx == 10 and p.map == 7 and p ~= at, "you stand there, for that call")
    t:eq(inside, false, "in the open world")
    t:ok(I.stand == DUNGEON and N.standAt == nil, "and are back where you were")
    local ok, err = pcall(N.AsIfAt, at, function() error("a test's own", 0) end)
    t:ok(not ok and err == "a test's own", "an error comes through")
    t:ok(I.stand == DUNGEON and N.standAt == nil, "and puts you back too")
end)

ns:Register("test", "inside view: the panel's words, when it stands, and out of Flow Look's way", function(t)
    local IV = ns.insideView
    local two = { { title = "Tubers", text = "3/6 Blueleaf Tuber" }, { title = "Lore", text = "pick up a book (0/1)", where = "On a table" } }
    local l = IV.Text({ place = "The Library", known = true, beaten = 1, all = 3, last = "Loksey", done = 2, quests = 4, left = two, boss = "Doan" })
    t:eq(l[2], "Bosses: 1 of 3 beaten, last Loksey", "what's done comes first")
    t:eq(l[3], "Your quests here: 2 of 4 done", "your quests")
    t:ok(l[4]:find("Still yours (2):", 1, true) and l[4]:find("3/6 Blueleaf Tuber", 1, true), "what's still yours, how many before the name")
    t:eq(l[5], "Next boss: Doan", "and who is next")
    t:ok(not IV.Text({ place = "x", known = true, beaten = 0, all = 0, done = 0, quests = 1, left = { two[1] } })[4]:find("(", 1, true), "one thing isn't counted")
    l = IV.Text({ place = "x", known = true, beaten = 4, all = 4, last = "y", done = 3, quests = 3, left = {} })
    t:ok(l[2]:find("ff66ff66All 4 bosses beaten", 1, true) and l[3]:find("ff66ff66Your quests here are all done", 1, true) and #l == 3, "all done, clearly")
    l = IV.Text({ place = "x", known = true, beaten = 2, all = 0, last = "y", done = 0, quests = 0, left = {} })
    t:ok(l[2] == "Bosses: 2 beaten, last y" and l[3]:find("No quest of yours", 1, true), "a dungeon Flow has no list of")
    t:ok(IV.Text({ place = "x" })[2]:find("in a moment", 1, true) and IV.Text({ place = "x", fight = true })[2]:find("after this fight", 1, true), "nothing known yet: when it will be")
    local tip = table.concat(IV.Tip({ left = two }), "\n")
    t:ok(tip:find("pick up a book (0/1). On a table", 1, true) and tip:find("Tubers:", 1, true), "its tooltip has all of them, and where")
    local f = IV.Facts("D", { wing = "W", beaten = 1, all = 2, last = "a", ahead = { { name = "b" } }, left = { two[1] }, mine = {
        { complete = true, objectives = {} }, { objectives = { { text = "3/6" } } }, { failed = true, objectives = {} }, { objectives = { { text = "1/2", elsewhere = "the Armory" } } } } })
    t:ok(f.done == 1 and f.quests == 2 and f.boss == "b" and f.place == "D, W", "a failed quest, or one whose rest is in another wing, isn't one to do here")
    t:ok(IV.Wanted(true, nil, nil, true, nil), "in a dungeon")
    t:ok(not IV.Wanted(false, nil, nil, true, nil), "not outside")
    t:ok(not IV.Wanted(true, false, nil, true, nil), "not with the arrow hidden")
    t:ok(not IV.Wanted(true, nil, false, true, nil), "nor with its own tick off")
    t:eq(IV.Aside("TOP", 500, 900, 135, { l = 480, r = 520, b = 780, t = 820 }), -124, "hangs from under the button")
    t:eq(IV.Aside("BOTTOM", 500, 100, 135, { l = 480, r = 520, b = 180, t = 220 }), 124, "stands on top of it")
    t:eq(IV.Aside("TOP", 500, 900, 135, { l = 800, r = 840, b = 780, t = 820 }), 0, "beside it: stays")
    t:eq(IV.Aside("TOP", 500, 900, 135, nil), 0, "none there")
    local log = { { id = 1, objectives = { { finished = false, text = "a 1/9" } } } }
    local sig = IV.Sig(log)
    log[1].objectives[1].text = "a 2/9"
    t:eq(IV.Sig(log), sig, "a kill more changes nothing")
    log[1].objectives[1].finished = true
    t:ok(IV.Sig(log) ~= sig, "a line finished does")
end)

-- The panel in a made-up dungeon with two things left; the question's work stood in for. fn(calls)
local function inside(fn)
    local IV, DL, N, D = ns.insideView, ns.dungeonLeft, ns.nav, ns.dungeons
    local visit = { name = DUNGEON.name, key = nil, start = time() }
    local calls = { gathered = 0, planned = 0, looked = 0, log = { { id = 9, objectives = {} } } }
    local at = { map = 7, x = 0.5, y = 0.5, cont = 1, wx = 0, wy = 0 }
    local ok, err
    -- (What the dungeon's last moment had worked out.)
    local function facts(name)
        if name ~= DUNGEON.name then return nil end
        return { name = name, visit = visit, log = calls.log, mine = { { objectives = { { text = "Thing: 1/2" } } } }, left = { { title = "A", text = "1/2 Thing" }, { title = "B", text = "0/1 Other" } },
            ahead = { { name = "The Last" } }, all = 3, beaten = 2, last = "The Second" }
    end
    swaps({ { DL, "cur", visit }, { ns.dungeonMoments, "Facts", facts },
        { D, "Indexing", function() return false end }, { ns, "InFight", function() return calls.fight == true end },
        { DL, "Ghost", function() return false end },   -- (26.53.43: reloaded as a ghost, you're "in there" until you're back in your body)
        { IV, "Spot", function() return at, true end }, { N, "litePending", nil }, { ns.reveal, "Shown", function() return true end }, { N, "intro", nil },
        { ns.db.nav, "enabled", true }, { ns.db.nav, "insidePanel", nil }, { ns.quests, "LogEntries", function() return calls.log end },
        { N, "Gatherer", function() local n = 0 return function() n = n + 1; calls.at = N.standAt; return n == 3, {} end end },
        { N, "Collect", function() calls.gathered = calls.gathered + 1 end },
        { N, "_gatherFrom", function(_, _, out) for i, g in ipairs(calls.cross and calls.cross[calls.gathered] or {}) do out[i] = g end end },
        { ns, "Print", function() calls.said = (calls.said or 0) + 1 end },
        { N, "NextFrom", function(p) calls.planned = calls.planned + 1; calls.from = p; return { goal = { key = "k", text = "The step outside" }, point = at }, {} end },
        { ns.waysOut, "Look", function() calls.looked = calls.looked + 1
            return { step = { key = "k", text = "The step outside" }, ways = { { kind = "run", sec = 600, best = true, hands = {} } } } end } }, function()
        ns.inside.stand = DUNGEON
        ok, err = pcall(fn, calls, IV)
    end)
    ns.inside.stand = ns.inside.OUTSIDE
    IV.ans, IV.job, IV.asked = nil, nil, nil
    IV.Refresh()
    if not ok then error(err, 0) end
end
local function finish(IV) for _ = 1, 20 do if not IV.job then return true end IV._Tick() end return false end

ns:Register("test", "click: What's next? in the arrow's panel answers once, and the answer stays", function(t)
    if not ns.nav.arrowFrame then t:ok(true, "(no arrow)") return end
    inside(function(calls, IV)
        t:ok(IV.Refresh(), "the panel stands")
        local f = IV._Frame()
        t:eq(f:IsShown() and f.lines[2]:GetText(), "Bosses: 2 of 3 beaten, last The Second", "what's done first")
        t:ok(f.lines[4]:GetText():find("Still yours (2):", 1, true) and f.lines[5]:GetText() == "Next boss: The Last", "what's still yours, who's next")
        local tall = f:GetHeight()
        t:eq(calls.gathered, 0, "nothing is worked out until you ask")
        t:runs("the click", f.ask:GetScript("OnClick"), f.ask)
        t:ok(IV.job ~= nil and f.box.head:GetText():find("Working it out", 1, true), "it says it's working")
        t:runs("another click meanwhile", f.ask:GetScript("OnClick"), f.ask)
        t:ok(finish(IV), "it ends")
        t:ok(calls.gathered == 1 and calls.planned == 1 and calls.looked == 1, "worked out once, by the route's own planner")
        t:ok(calls.at ~= nil and calls.from == calls.at and ns.nav.standAt == nil, "from the door, and you're back inside")
        t:eq(ns.nav.litePending, true, "the route is still gathered when you're out")
        t:ok(f.box:IsShown() and f.box.head:GetText():find("The step outside", 1, true), "your next step")
        t:ok(f.box.rows[1].text:GetText():find("Run out, about 10 min", 1, true), "and the way")
        t:runs("a click on the way", f.box.rows[1]:GetScript("OnClick"), f.box.rows[1])
        t:eq(calls.said, 1, "says where it is, and casts nothing")
        IV.Refresh(); IV._Tick()
        t:eq(calls.looked, 1, "looking again works nothing out")
        t:ok(not f.box.foot:IsShown(), "nothing done since")
        calls.log = { { id = 9, complete = true, objectives = {} } }
        IV.Refresh()
        t:ok(f.box.foot:IsShown() and f.box.foot:GetText():find("Worked out at", 1, true), "a quest finished since: it says when it was")
        t:eq(calls.looked, 1, "and still isn't worked out again")
        t:runs("Put away", f.away:GetScript("OnClick"), f.away)
        t:ok(IV.ans == nil and not f.box:IsShown() and f:IsShown(), "the answer goes, the panel stays")
        swaps({ { ns.dungeonMoments, "Facts", function() return nil end } }, function() IV.Refresh() end)
        t:ok(f.lines[2]:GetText():find("in a moment", 1, true), "less to say: when it will be")
        t:eq(f.lines[5]:GetText() or "", "", "and an empty last line")   -- (the game answers nil for a text set to "")
        t:near(f:GetHeight(), tall, 0.5, "and the same size")
        t:near(tall, IV.Rest(), 0.5, "the lines and nothing under them")
        t:eq(f.head.text:GetText(), f.lines[1]:GetText(), "the title bar carries the dungeon's name")
        IV.Ask("panel"); finish(IV)
        ns.inside.stand = ns.inside.OUTSIDE
        IV.Refresh()
        t:ok(IV.ans == nil and not f:IsShown(), "out: the arrow has the place back, the answer is gone")
    end)
end)

-- "This panel lies over the red text": measured on 30 Dec, in the screen's units from its top: Flow Top Bar's strips end at 32.8,
-- the red text's band starts at 118.9.
ns:Register("test", "inside view: it ends above the game's red messages where the arrow stands above them", function(t)
    local IV = ns.insideView
    local rest = IV.Rest()
    t:ok(rest <= 118.9 - 32.8, "it fits between the bar and the red text (" .. rest .. ")")
    local function up(o)
        local w = { top = 60.6, arrow = 104.6, tall = rest, l = 900, r = 1200, red = 118.9, redL = 811, redR = 1323, bar = 32.8 }
        for k, v in pairs(o) do w[k] = v end
        return IV.Above(w)
    end
    t:near(60.6 - up({}) + rest, 118.9, 0.01, "at the player's place: just above it")
    t:eq(up({ top = 36 }), 0, "high enough already: stays")
    t:near(up({ tall = 100 }), 60.6 - 32.8, 0.01, "too tall for the room (a big arrow): right under the bar, never over it")
    t:eq(up({ top = 90, arrow = 134 }), 0, "an arrow you keep on the red text or below it: stays with it")
    t:eq(up({ l = 100, r = 400 }), 0, "beside it: stays")
    t:eq(up({ red = false }), 0, "the game doesn't say where it is: stays")
    t:near(60.6 - up({ redL = false }) + rest, 118.9, 0.01, "its sides not said: taken as in the way")
end)

ns:Register("test", "click: a drag of the arrow's panel moves the arrow's place by the drag, not by what it stands aside for", function(t)
    local arrow = ns.nav.arrowFrame
    if not arrow or InCombatLockdown() then t:ok(true, "(no arrow, or a fight)") return end
    local nav = ns.db.nav
    local point, size = nav.point, nav.pointSize
    local a, rel, r, x, y = arrow:GetPoint()
    local function middle() local _, cy = arrow:GetCenter() return cy end
    local ok, err = pcall(inside, function(_, IV)
        local aside = 0
        swaps({ { IV, "Above", function() return aside end }, { IV, "Aside", function() return 0 end } }, function()
            arrow:ClearAllPoints()
            arrow:SetPoint("CENTER", UIParent, "TOP", 0, -200)
            local f = IV._Frame() or (IV.Refresh() and IV._Frame())
            local function drop(top)   -- (as a drag leaves it: held by the screen, not by the arrow)
                f:ClearAllPoints()
                f:SetPoint("TOP", UIParent, "BOTTOM", 0, top)
                IV.Moved()
            end
            aside = 30
            IV.Refresh()
            local was, top = middle(), f:GetTop()
            IV.Moved()
            t:near(middle(), was, 0.1, "let go without a drag: nothing moves")
            drop(top)
            t:near(middle(), was, 0.1, "a drag of nothing: the arrow's place is where it was")
            t:near(f:GetTop(), top, 0.1, "and the panel too")
            drop(top - 10)
            t:near(middle(), was - 10, 0.1, "10 down: 10 down")
            aside = 0
            local put = f:GetTop() - 5
            drop(put)
            t:near(f:GetTop(), put, 0.1, "dropped where nothing is in its way: it stays where you put it")
        end)
    end)
    arrow:ClearAllPoints()
    if a then arrow:SetPoint(a, rel, r, x, y) end
    nav.point, nav.pointSize = point, size
    ns.screenChange.AfterDrag(arrow)
    ns.insideView.Refresh()
    if not ok then error(err, 0) end
end)

ns:Register("test", "inside view: a fight holds the question, a failure says so, leaving drops it", function(t)
    if not ns.nav.arrowFrame then t:ok(true, "(no arrow)") return end
    inside(function(calls, IV)
        calls.fight = true
        t:ok(IV.Ask("panel"), "asked in a fight")
        IV._Tick()
        t:ok(IV.job.wait == "fight" and calls.gathered == 0, "it waits")
        t:ok(IV._Frame().box.head:GetText():find("After this fight", 1, true), "and says so")
        calls.fight = false
        IV._Tick()
        t:eq(IV.job.wait, nil, "over: it goes on")
        calls.fight = true
        IV._Tick()
        t:eq(IV.job.wait, "fight", "another one midway holds the next piece")
        calls.fight = false
        t:ok(finish(IV) and IV.ans ~= nil, "and it ends")
        IV.Ask("panel")
        ns.inside.stand = ns.inside.OUTSIDE
        ns.dungeonLeft.cur = nil
        IV.Refresh()
        t:eq(IV.job, nil, "you left while it worked: dropped")
    end)
    inside(function(_, IV)
        local noted = 0
        swaps({ { ns.waysOut, "Look", function() error("a test's own", 0) end }, { ns.problems, "Note", function() noted = noted + 1 end } }, function()
            IV.Ask("panel"); finish(IV)
        end)
        t:ok(IV.failed and noted == 1 and IV._Frame().box.head:GetText():find("couldn't work it out", 1, true), "said, and on the problems list")
        t:ok(ns.nav.standAt == nil and ns.inside.stand == DUNGEON, "and you're where you were")
    end)
end)

ns:Register("test", "inside view: the way over the sea is made from the steps gathered now, not those of before", function(t)
    if not ns.nav.arrowFrame then t:ok(true, "(no arrow)") return end
    inside(function(calls, IV)
        local boat = { key = "cross:0", provider = "crossing", text = "Boat to Booty Bay" }
        t:ok(IV.SameCrossings({ { key = "1:1", provider = "questie" } }, {}), "none, and none now")
        t:ok(not IV.SameCrossings({}, { boat }), "one that wasn't there")
        t:ok(not IV.SameCrossings({ boat }, {}), "one with nothing over there any more")
        calls.cross = { { boat }, { boat } }   -- (a reload in here: the first gathering has none)
        IV.Ask("panel"); finish(IV)
        t:eq(calls.gathered, 2, "gathered once more, and never again after that")
        t:eq(calls.planned, 1, "planned once, with both in")
    end)
end)

ns:Register("test", "inside view: what you asked for isn't counted as work that should have waited", function(t)
    local IP = ns.insidePause
    if not ns.nav.arrowFrame then t:ok(true, "(no arrow)") return end
    inside(function(_, IV)
        local asked
        swaps({ { IP, "Asked", function(was) asked = was end } }, function() IV.Ask("panel"); finish(IV) end)
        t:ok(type(asked) == "table", "told, with the rows as they were before the click")
    end)
end)

ns:Register("test", "click: What's next? in Flow Dungeon Reminder answers there", function(t)
    if not ns.nav.arrowFrame then t:ok(true, "(no arrow)") return end
    local DN, DL = ns.dungeonNotice, ns.dungeonLeft
    local up = DN.Up()
    inside(function(calls, IV)
        local left = { { quest = 1, title = "A quest", text = "0/1 thing" } }
        swaps({ { DL, "LeftIn", function() return left end }, { DL, "Refresh", function() DN.Show("A Test's Dungeon", left, { name = DUNGEON.name }) end } }, function()
            DL.Refresh()
            local f = DN._Frame()
            t:ok(f.next:IsShown() and not f.box:IsShown(), "the button, and no answer yet")
            t:runs("the click", f.next:GetScript("OnClick"), f.next)
            t:ok(finish(IV), "it ends")
            t:eq(calls.looked, 1, "worked out once")
            t:ok(f.box:IsShown() and f.box.head:GetText():find("The step outside", 1, true), "read where you asked")
            t:ok(not IV._Frame().box:IsShown(), "and not twice")
            ns.inside.stand = ns.inside.OUTSIDE
            DL.cur.out = time()
            IV.Refresh(); DL.Refresh()
            t:ok(not f.next:IsShown() and not f.box:IsShown(), "out: the arrow says it")
        end)
        DN.Hide()
    end)
    if up then DL.Refresh() end
end)
