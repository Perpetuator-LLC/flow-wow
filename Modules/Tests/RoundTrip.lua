-- Self-tests for a step across the sea worth going there and back for (Modules/Nav/RoundTrip.lua, 26.53.9).
-- A druid of 40 in the Undercity, 20 spells to train, the verdict "trip, 1 min out of your way" (Teleport: Moonglade
-- there, the hearthstone back), and a route that began with the zeppelin to Grom'gol. Places and ways are made up.

local _, ns = ...
local with = ns.tests.With
local RT, TT = ns.roundTrip, ns.trainTrip

local UC = { cont = 0, wx = 1633, wy = 239, map = 1458, x = 0.66, y = 0.38 }
local INN = { cont = 0, wx = 1633, wy = 224, map = 1458, x = 0.67, y = 0.38 }
local GLADE = { cont = 1, wx = 7990, wy = -2680, map = 1450, x = 0.5, y = 0.5 }
local TRAINER = { cont = 1, wx = 7869, wy = -2594, map = 1450, x = 0.525, y = 0.405 }
local HEARTH = { kind = "hearth", name = "Undercity", land = INN }
local GLADECAST = { kind = "spell", spell = "Teleport: Moonglade", name = "Teleport: Moonglade", land = GLADE }

local function step(key, cont, wx, wy, more)
    local g = { key = key, text = key, weight = 1, points = { { cont = cont, wx = wx, wy = wy, map = cont == 0 and 1434 or 1413, x = 0.5, y = 0.5 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function train(more)
    local g = { key = "train:class", text = "Train 20 spell(s) at your class trainer", weight = 0.5, milestone = true, provider = "errands", points = { TRAINER },
        roundTrip = { by = "Teleport: Moonglade", backBy = "hearth", sec = 60, what = "to train", name = "Loganaar", place = "Moonglade", sig = "Claw,Wrath", count = 2 } }
    for k, v in pairs(more or {}) do g.roundTrip[k] = v end
    return g
end
-- The route of that morning: the bank, Stranglethorn a zeppelin away, and the crossing to Kalimdor that waits for them.
local function route(t)
    return { step("bank", 0, 1602, 240), step("629:done", 0, -12348, 162), step("194:1", 0, -11778, 447), t or train(), step("1373:done", 1, -1000, 3000),
        step("cross:1", 0, UC.wx, UC.wy, { provider = "crossing", toCont = 1, cast = { kind = "spell", spell = "Teleport: Moonglade" }, waits = 17,
            hold = { keys = { "bank", "629:done", "194:1" }, farList = {} } }) }
end
local function keys(list)
    local out = {}
    for i, s in ipairs(list or {}) do out[i] = (s.goal or s).key end
    return table.concat(out, " > ")
end
local function find(list, key) for _, g in ipairs(list) do if g.key == key then return g end end end

-- Stands in for the game: where you are, your casts, the ways. fn(at): at.me moves you, at.hearth: the stone ready.
local function world(fn)
    local N, C, H = ns.nav, ns.crossings, ns.hearth
    local at = { me = UC, hearth = 0, casts = { GLADECAST, HEARTH }, asked = 0 }
    local stand = {
        { N, "PlayerPos", function() return at.me end },
        { N, "Includes", function(_, k) return at.untick ~= k end },
        { N, "RequestCollect", function() at.asked = at.asked + 1 end },
        { C, "On", function() return true end },
        { C, "List", function() return at.rides or {} end },
        { C, "OnwardFn", function() return nil end },
        { C, "offNow", {} },
        { C, "Casts", function(me)
            local out = {}
            for _, c in ipairs(at.casts) do if c.land.cont ~= me.cont and (c ~= HEARTH or at.hearth <= 60) then out[#out + 1] = c end end
            return out
        end },
        { H, "CooldownLeft", function() return at.hearth end },
        { H, "BindPoint", function() return INN, "Undercity" end },
        { ns.picks, "Is", function(k) return at.pick == k end },
        { RT, "inTest", true }, { RT, "on", nil }, { RT, "rows", nil }, { RT, "why", nil },
        { ns.db.nav, "roundTrip", nil }, { ns.db.nav, "roundDone", nil }, { ns.db.nav, "hidden", {} },
    }
    local function nest(i)
        local s = stand[i]
        if not s then return fn(at) end
        with(s[1], s[2], s[3], function() nest(i + 1) end)
    end
    nest(1)
end
local function first(goals, f, by, o)
    o = o or {}
    o.me = o.me or ns.nav:PlayerPos()
    return RT.First(goals, f, by, o)
end

ns:Register("test", "round trip: 20 spells in the Undercity: the teleport, the trainer, the hearthstone, then the steps here", function(t)
    world(function()
        local goals = RT.Join(route())
        local go = find(goals, RT.GO)
        t:ok(go ~= nil, "the trip is on the route: " .. tostring(RT.why))
        if not go then return end
        t:eq(go.text, "Cast Teleport: Moonglade (to train, and back)", "said as a trip there and back")
        t:ok(go.cast.spell == "Teleport: Moonglade" and go.points[1].lands.wx == INN.wx, "a cast where you stand, and it leaves you at your inn")
        t:eq(goals[6].hold.keys[4], RT.GO, "the move to Kalimdor waits for it, not the other way round")
        local f, by = first(goals)
        t:ok(f == RT.GO and by == RT.BY, "it goes first")
        ns.crossings.Order(goals, function() return false end, f)
        local plan = ns.planner:Plan(UC, goals, { first = f, areaFirst = false })
        RT.Rows(plan)
        local order = keys(plan)
        t:ok(order:find("^tour:go > train:class > tour:back > ") ~= nil and order:find("cross:1$") ~= nil, "the whole of it: " .. order)
        t:ok(not order:find("1373", 1, true), "no step of Kalimdor's comes along")
        t:eq(plan[3].goal.text, "Hearthstone to Undercity (back to your steps)", "the way home in words")
        t:near(plan[4].leg, ns.api.Dist(INN.wx, INN.wy, plan[4].point.wx, plan[4].point.wy), 1, "the next is planned from the inn")
        with(ns.nav, "Goals", function() return goals end, function() t:eq((RT.CastOf(RT.GO) or {}).spell, "Teleport: Moonglade", "the cast it stands for") end)
        t:ok(RT.Owns("train:class") and RT.Rec().led == true, "it leads, and nothing counts it as waiting over there")
        with(ns.nav, "plan", plan, function()
            local line, on = RT.Line("train:class")
            t:ok(on and line:find("^step 1 of %d+: Cast Teleport") ~= nil, "the diagnostics say where it is: " .. line)
        end)
    end)
end)

ns:Register("test", "round trip: over there only the trainer, what's beside it and the way home, until you're back", function(t)
    world(function(at)
        RT.Rows(ns.planner:Plan(UC, RT.Join(route()), { first = RT.GO, areaFirst = false }))
        at.me = GLADE
        local function there(trained)
            local out = { step("1373:done", 1, -1000, 3000, { finished = true }), step("6126:1", 1, 7900, -2600), step("pickup:9", 1, 7880, -2600),
                step("9:1", 1, 7880, -2600, { deps = { "pickup:9" } }), step("cross:0", 1, GLADE.wx, GLADE.wy, { toCont = 0 }), step("629:done", 0, -12348, 162) }
            if not trained then out[#out + 1] = train() end
            return out
        end
        t:ok(RT.Held("train:class") and RT.Held("train:class").name == "Loganaar", "you're on it: it stays that trainer")
        with(TT, "Trainers", function() return { { name = "Turak", points = { INN } }, { name = "Loganaar", points = { TRAINER } } } end, function()
        with(TT, "Now", function() return { state = "pass", allowed = 0 } end, function()
            local s = TT.Step()
            t:ok(s.trip and #s.names == 1 and s.names[1] == "Loganaar" and s.points[1] == TRAINER, "the step too, though the weighing from over there says no trip")
        end) end)
        local list = RT.Cut(there())
        t:eq(keys(list), "pickup:9 > train:class > tour:back", "a quest to accept beside the trainer comes along, a kill doesn't")
        t:eq(first(list, "pickup:9", "arrived"), "train:class", "the trainer first")
        t:eq((first(list, "x", "you picked it")), "x", "your own pick stays yours")
        local plan = ns.planner:Plan(GLADE, list, { first = "train:class", areaFirst = false })
        t:eq(keys(plan), "train:class > pickup:9 > tour:back", "home last")
        -- A reload, or a look at the verdict from over there, changes nothing: it's saved, not worked out again.
        RT.on = nil
        list = RT.Cut({ find(there(), "cross:0") })
        t:eq(keys(list), "tour:back", "trained: the way home, not the crossing that waits for Kalimdor")
        t:eq((first(list)), "tour:back", "and it goes first")
        t:eq(find(list, "tour:back").cast.kind, "hearth", "your hearthstone")
        -- The stone ready soon is waited for; long from ready, with no ship either, the trip lets you go.
        at.hearth = 300
        list = RT.Cut(there(true))
        t:ok(find(list, "tour:back").details[2]:find("about 5 min", 1, true) ~= nil, "ready in 5 min: it says so")
        at.hearth = 0
        RT.Cut(there(true))
        at.me = UC
        t:eq(RT.Now(), nil, "home: it's over")
        t:ok(ns.db.nav.roundTrip == nil and ns.db.nav.roundDone.key == "train:class", "and noted as made")
        -- What you left untrained isn't a reason to go straight back; a new spell is.
        t:ok(not find(RT.Join(route()), RT.GO) and RT.why:find("just made this trip", 1, true) ~= nil, "not again for the same: " .. tostring(RT.why))
        t:ok(find(RT.Join(route(train({ count = 5 }))), RT.GO) ~= nil, "money for more of them: again")
        t:ok(find(RT.Join(route(train({ sig = "Claw,Rake,Wrath" }))), RT.GO) ~= nil, "a new spell: again")
    end)
end)

ns:Register("test", "round trip: picking a step over there, or hiding the way home, ends it", function(t)
    local function out(at)
        at.me, at.pick = UC, nil
        ns.db.nav.roundDone = nil
        RT.Join(route())
        at.me = GLADE
        return { step("1373:done", 1, -1000, 3000), train() }
    end
    world(function(at)
        local list = out(at)
        t:eq(#RT.Cut(list), 2, "the trainer and the way home")
        at.pick = "1373:done"
        t:ok(#RT.Cut(list) == 2 and RT.Rec() == nil and not find(RT.Cut(list), RT.BACK), "you picked one there: all of them are back")
        list = out(at)
        ns.db.nav.hidden[RT.BACK] = true
        t:ok(RT.Cut(list) == list and RT.Rec() == nil and ns.db.nav.hidden[RT.BACK] == nil, "the way home hidden: you stay")
        list = out(at)
        at.hearth, at.casts = 3000, { GLADECAST }
        t:ok(RT.Cut(list) == list and RT.Rec() == nil, "no way home known: nothing is set aside")
    end)
end)

ns:Register("test", "round trip: it doesn't break a promise: after the step you're on your way to", function(t)
    world(function()
        local goals = RT.Join(route())
        local go = find(goals, RT.GO)
        local spot = { cont = 0, wx = -12348, wy = 162, map = 1434, x = 0.3, y = 0.3 }
        local f = first(goals, nil, nil, { lead = "629:done", going = true, at = function() return spot end })
        t:ok(f == nil and go.deps[1] == "629:done" and go.points[1].wx == spot.wx, "on your way: that first, the cast from there")
        t:eq(first(goals, nil, nil, { lead = "629:done", going = false }), RT.GO, "not set off yet: the trip")
        t:ok(go.deps == nil and go.points[1].wx == UC.wx, "from where you stand")
        f = first(goals, "bank", "urgent")
        t:ok(f == "bank" and go.deps[1] == "bank", "an urgent step first, then the trip")
        t:eq(first(goals, "train:class", "you picked it"), RT.GO, "the training put first: its trip is")
        t:eq(ns.routeSettle.Costly({ key = RT.GO }), "a crossing", "leading, it isn't given up for a few yards")
        t:ok(ns.nav.NeverWaits(RT.GO), "and it doesn't wait for your zones")
        t:ok(ns.crossings.CanLead(find(goals, "train:class")), "its ^ leads to the trip")
    end)
end)

ns:Register("test", "round trip: set off or not, over a reload too", function(t)
    local rec = { home = 0, to = 1, till = 100, cast = true }
    t:eq(RT.Phase(rec, 0, 50), "go", "not left")
    t:eq(RT.Phase(rec, 1, 50), "out", "across by its cast")
    t:eq(RT.Phase(rec, 1, 200), "over", "across long after: for something else")
    t:eq(RT.Phase({ home = 0, to = 1, till = 100 }, 1, 50), "over", "the zeppelin while another step led: not for the trip")
    t:eq(RT.Phase({ home = 0, to = 1, till = 100, led = true }, 1, 50), "out", "the zeppelin while it led")
    rec.out = 40
    t:eq(RT.Phase(rec, 1, 90), "out", "still there")
    t:eq(RT.Phase(rec, 1, 101), "over", "too long: you stayed")
    t:eq(RT.Phase(rec, 0, 500), "home", "back")
    t:ok(RT.Phase(rec, nil, 50) == nil and RT.Phase(nil, 0, 50) == nil, "a loading screen; no trip")
    local nav = { outAt = 1000, roundTrip = { till = 1500 } }
    with(ns.loginPromise, "login", nil, function() ns.loginPromise.Load(nav, 9000) end)
    t:eq(nav.roundTrip.till, 9500, "the time logged out doesn't count")
end)

ns:Register("test", "round trip: any class, any way: a mage home by the stone and back by the portal spell, a zeppelin", function(t)
    local org = { cont = 1, wx = 1600, wy = -4400, map = 1454, x = 0.5, y = 0.5 }
    world(function(at)
        local ORG = { kind = "spell", spell = "Teleport: Orgrimmar", name = "Teleport: Orgrimmar", land = org }
        -- In Kalimdor, the trainer at the inn in the Undercity.
        at.me, at.casts = org, { ORG, HEARTH }
        local g = train({ by = "hearth", backBy = "Teleport: Orgrimmar", name = "Mage" })
        g.points = { INN }
        local goals = RT.Join({ step("1:done", 1, 1500, -4300), g })
        t:eq(find(goals, RT.GO).text, "Hearthstone to Undercity (to train, and back)", "the stone there")
        t:eq(RT.rows[2].goal.text, "Cast Teleport: Orgrimmar (back to your steps)", "the spell back")
        -- No cast either way: the zeppelin, both ways.
        ns.db.nav.roundTrip = nil
        local cr = ns:Get("crossing", "org-uc")
        at.me, at.casts = UC, {}
        at.rides = { { key = "org-uc", cr = cr, a = { cont = 1, wx = 1300, wy = -4600, map = 1411 }, b = { cont = 0, wx = 2060, wy = 240, map = 1420 } } }
        g = train()
        g.roundTrip.by, g.roundTrip.backBy = nil, nil
        g.points = { org }
        goals = RT.Join({ step("1:done", 0, 1500, 200), g })
        local go = find(goals, RT.GO)
        t:ok(go and go.text == "Zeppelin to Orgrimmar (to train, and back)" and go.points[1].wx == 2060 and not go.cast, "at the tower: " .. tostring(go and go.text or RT.why))
        t:ok(RT.rows[2].goal.text:find("^Zeppelin to Undercity") ~= nil and RT.rows[2].point.wx == 1300, "and its tower over there back")
    end)
end)

ns:Register("test", "round trip: none when it isn't worth one or the crossing goes there anyway, and why is said", function(t)
    world(function(at)
        local g = train()
        g.roundTrip = nil
        local goals = route(g)
        t:ok(#RT.Join(goals) == 6 and RT.on == nil and RT.why == nil and RT.Rec() == nil, "not worth a trip: nothing changes")
        local function why(set, change)
            for k, v in pairs(set or {}) do at[k] = v end
            local list = route()
            if change then change(list) end
            t:ok(not find(RT.Join(list), RT.GO), "no trip")
            for k in pairs(set or {}) do at[k] = nil end
            return tostring(RT.why)
        end
        t:ok(why(nil, function(l) l[6].hold.keys = {} end):find("nothing is left", 1, true) ~= nil, "nothing here to come back for: " .. tostring(RT.why))
        t:ok(why({ pick = "cross:1" }):find("moving to that continent", 1, true) ~= nil, "the crossing picked: " .. tostring(RT.why))
        t:ok(why({ untick = "crossings" }):find("unticked", 1, true) ~= nil, "crossings off: " .. tostring(RT.why))
        ns.db.nav.hidden[RT.GO] = true
        t:ok(why():find("you hid it", 1, true) ~= nil, "hidden: " .. tostring(RT.why))
        ns.db.nav.hidden[RT.GO] = nil
        with(ns.nav, "plan", {}, function()
            local line, on = RT.Line("train:class")
            t:ok(on == false and line == "NOT on the route: " .. RT.why, "the diagnostics say so: " .. line)
        end)
    end)
end)

ns:Register("test", "class training: a spell you've never had is new, not \"not used\"", function(t)
    t:eq(TT.UseWords(nil, false), "new: you've never had it", "Dire Bear Form")
    t:eq(TT.UseWords(nil, true), "not used", "a rank of one you have")
    t:eq(TT.UseWords("keys", false), "keys", "one your rotation presses")
    local items = { { text = "Train Innervate", name = "Innervate" }, { text = "Train Hibernate", name = "Hibernate" } }
    local row = TT.Row(items, function() return nil end, nil, tostring, nil, function(n) return n == "Hibernate" end)
    t:ok(row.sub[1].short == "Hibernate" and row.sub[2].short == "Innervate: new", "in Flow Improvements too: " .. row.sub[2].short)
    t:eq(TT.Where({ state = "trip", place = "Moonglade", r = { sec = 60, by = "Teleport: Moonglade", backBy = "hearth" } }),
        ": Moonglade and back in about 1 min (Teleport: Moonglade there, your hearthstone back)", "a cast away isn't \"on your way\"")
end)
