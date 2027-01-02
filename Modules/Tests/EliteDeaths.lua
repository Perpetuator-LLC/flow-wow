-------------------------------------------------------------------------------
-- Self-tests for a step you died at to an elite (Modules/Nav/EliteDeaths.lua, 26.53.299). "It's not telling me to come finish
-- these ones up with the Boulderfist Shaman ... Why is it not having me finish everything in Arathi?"
-- Same harness as Modules/Tests.lua. The quests are made up: 900679 is Call to Arms, with the ogres' own levels.
-------------------------------------------------------------------------------

local _, ns = ...
local EA, ED, FM = ns.eliteAreas, ns.eliteDeaths, ns.focusMode
local with = ns.tests.With

local LORD, SHAMAN, KEEP = "900679:2", "900679:1", 1417
local function death(more)
    local d = { name = "Boulderfist Shaman", mob = 39, me = 43, at = time() - 600 }
    for k, v in pairs(more or {}) do d[k] = v end
    return d
end
local function step(key, mob, more)
    local g = { key = key, title = "Call to Arms", text = "Kill " .. mob, target = mob, level = 40, elite = true, details = { "one" },
        mobIds = { mob == "Boulderfist Lord" and 2571 or 2570 }, points = { { map = KEEP, cont = 0, wx = 0, wy = 0 } } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function both() return { step(LORD, "Boulderfist Lord"), step(SHAMAN, "Boulderfist Shaman") } end

-- A player of the test's own: o = { level, group, deaths, count, fight, dead, picked }. fn(said, run): run(list) is the route's pass.
local function player(o, fn)
    local said, N = {}, ns.nav
    with(ED, "Level", function() return o.level or 43 end, function() with(ED, "Dead", function() return o.dead or false end, function()
    with(ED, "Count", function() return o.count end, function() with(ED, "Fight", function() return o.fight end, function()
    with(EA, "InGroup", function() return o.group or false end, function() with(ns.quests, "HoldHard", function() return true end, function()
    with(EA, "Picked", function() return o.picked or {} end, function() with(EA, "judged", {}, function()
    with(EA, "facts", {}, function() with(EA, "waiting", {}, function() with(EA, "Start", function() end, function()
    with(N, "RequestCollect", function() end, function() with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = KEEP } end, function()
    with(N, "blockedGoals", {}, function() with(N, "allSteps", {}, function() with(N, "current", nil, function()
    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
        ns.db.nav.eliteDeaths = o.deaths or {}
        fn(said, function(list)
            for _, g in ipairs(list) do for _, pt in ipairs(g.points) do EA.facts[EA.SpotKey(pt)] = {} end end
            list = EA.Apply(list)
            N.blockedGoals, N.allSteps = {}, list
            for _, g in ipairs(list) do if g.blockedBy then table.insert(N.blockedGoals, g) end end
            return list
        end)
    end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end)
end
local function off(list) local n = 0 for _, g in ipairs(list) do if g.blockedBy then n = n + 1 end end return n end

ns:Register("test", "elite deaths: one death where you're high enough holds nothing, two in a sitting do", function(t)
    player({}, function(said, run)
        local deaths = ns.db.nav.eliteDeaths
        ED.Note(deaths, SHAMAN, death({ at = 1000 }))
        t:eq(off(run(both())), 0, "level 43 at mobs of 39, once: the quest stays")
        t:eq(#said, 0, "and there's nothing to say")
        ED.Note(deaths, SHAMAN, death({ at = 1000 + 3600 }))
        local list = run(both())
        t:eq(off(list), 2, "twice: the whole quest waits")
        t:eq(list[2].heldAt, 44, "until the next level"); t:eq(list[2].heldWhy, "died", "for that reason")
        t:ok(list[2].blockedBy:find("you died here twice to Boulderfist Shaman (39, elite)", 1, true), list[2].blockedBy)
        t:eq(list[1].heldTo, list[2].heldTo, "its other objective knows why too")
    end)
end)
ns:Register("test", "elite deaths: which deaths count together", function(t)
    local function n(first, second, key)
        local deaths = {}
        ED.Note(deaths, LORD, death(first))
        return ED.Note(deaths, key or LORD, death(second)).n
    end
    t:eq(n({ at = 0 }, { at = ED.SITTING }), 2, "the same step, the same level, one sitting")
    t:eq(n({ at = 0 }, { at = ED.SITTING + 1 }), 1, "another day")
    t:eq(n({ at = 0, me = 42 }, { at = 60 }), 1, "a level ago")
    local here = { at = 0, cont = 0, wx = 0, wy = 0 }
    t:eq(n(here, { at = 60, cont = 0, wx = ED.NEAR, wy = 0 }, SHAMAN), 2, "the quest's other objective, in the same place")
    t:eq(n(here, { at = 60, cont = 0, wx = ED.NEAR + 1, wy = 0 }, SHAMAN), 1, "or somewhere else")
    t:eq(n({ at = 0 }, { at = 60 }, "900680:1"), 1, "another quest")
end)
ns:Register("test", "elite deaths: where you're not high enough, one holds it", function(t)
    t:eq(ED.Needs({ mob = 39 }, 42), ED.TWICE, "three above them"); t:eq(ED.Needs({ mob = 39 }, 41), 1, "two above them")
    t:eq(ED.Needs({ mob = 39, top = 41 }, 43), 1, "a stronger one among them"); t:eq(ED.Needs({ name = "x" }, 60), 1, "a level the game doesn't say")
    t:eq(ED.Top(-1, { droppers = { { max = 39 } } }), nil, "a skull")
    t:eq(ED.Top(nil, { droppers = { { max = 38 }, { max = 39 } } }), 39, "the quest's own mobs, when the game hides it")
    t:eq(ED.Top(39, { amongElites = { top = 42 } }), 42, "and the place's")
    player({ level = 41, deaths = { [SHAMAN] = death({ me = 41 }) } }, function(said, run)
        t:eq(off(run(both())), 2, "level 41 at mobs of 39, once: it waits")
        t:eq(#said, 1, "and that's said")
    end)
end)
ns:Register("test", "elite deaths: one kept from before this rule is judged by it at the next /reload", function(t)
    player({ deaths = { [SHAMAN] = death() } }, function(_, run) t:eq(off(run(both())), 0, "Call to Arms is back") end)
    player({ level = 44, deaths = { [SHAMAN] = death({ n = 2 }) } }, function(_, run) t:eq(off(run(both())), 0, "a level later it's back, as ever") end)
end)
ns:Register("test", "elite deaths: back there and fighting, it's on your route again, and stays at that level", function(t)
    local o = { deaths = { [SHAMAN] = death({ n = 2, count = 5 }) }, count = 5 }
    player(o, function(said, run)
        t:eq(off(run(both())), 2, "it waits")
        t:ok(not ED.Watch(), "you're there, not fighting")
        o.fight = { npc = 999, name = "Arathi Hare" }
        t:ok(not ED.Watch(), "something else")
        o.fight = { npc = 2571, name = "Boulderfist Lord", elite = true }
        t:ok(ED.Watch(), "one of its mobs, the other objective's")
        t:eq(off(run(both())), 0, "the whole quest is back")
        t:ok(said[#said]:find("Call to Arms is on your route again", 1, true), tostring(said[#said]))
        ED.Note(ns.db.nav.eliteDeaths, LORD, death({ at = time() }))
        ED.Note(ns.db.nav.eliteDeaths, LORD, death({ at = time() }))
        t:eq(off(run(both())), 0, "two more deaths at this level don't take it off")
        o.level = 44
        ED.Note(ns.db.nav.eliteDeaths, LORD, death({ at = time(), me = 44 }))
        ED.Note(ns.db.nav.eliteDeaths, LORD, death({ at = time(), me = 44 }))
        t:eq(off(run(both())), 2, "a level later it's a new question")
    end)
end)
ns:Register("test", "elite deaths: what counts as being back at it", function(t)
    local g, d = step(SHAMAN, "Boulderfist Shaman"), death()
    t:ok(ED.Answers(g, d, { name = "Boulderfist Shaman" }, 50), "the one you died to, by name alone")
    t:ok(not ED.Answers(g, d, { npc = 2570 }, ED.NEAR + 1), "not from far off"); t:ok(not ED.Answers(g, d, { npc = 2570 }), "nor where Flow can't tell")
    t:ok(not ED.Answers(g, d, { npc = 1, name = "Other", elite = true }, 50), "another elite isn't its mob")
    t:ok(ED.Answers(g, d, { elite = true }, 50), "one the game doesn't name: an elite there")
    t:ok(ED.Answers(step("900681:1", "x", { mobIds = false }), d, { npc = 1, name = "Other", elite = true }, 50), "a step with no mob of its own")
    player({ deaths = { [SHAMAN] = death({ n = 2, at = time() - 2 }) }, fight = { npc = 2570 } }, function(_, run)
        run(both())
        t:ok(not ED.Watch(), "the fight you died in isn't going back")
    end)
end)
ns:Register("test", "elite deaths: the quest's count going up brings it back", function(t)
    local o = { deaths = { [SHAMAN] = death({ n = 2, count = 5 }) }, count = 5 }
    player(o, function(_, run)
        t:eq(off(run(both())), 2, "5 before, 5 now: it waits")
        o.count, o.group = 7, true
        t:eq(off(run(both())), 0, "in a group nothing waits")
        o.group = false
        t:eq(off(run(both())), 2, "and what the group did isn't your answer")
        o.count = 8
        t:eq(off(run(both())), 0, "one more by yourself is")
        t:ok(ns.db.nav.eliteDeaths[SHAMAN].kept, "for good at this level")
    end)
    o = { deaths = { [SHAMAN] = death({ n = 2, count = 5, at = time() - 3 }) }, count = 6 }
    player(o, function(_, run) t:eq(off(run(both())), 2, "the last kill of the fight you died in doesn't count") end)
end)
ns:Register("test", "elite deaths: a step of it you put first brings the quest back", function(t)
    player({ deaths = { [SHAMAN] = death({ n = 2 }) }, picked = { [LORD] = true } }, function(_, run)
        t:eq(off(run(both())), 0, "both objectives")
        t:ok(ns.db.nav.eliteDeaths[SHAMAN].kept, "and it stays when the pick is gone")
    end)
end)
ns:Register("test", "elite deaths: it's said once, with the click that takes it back", function(t)
    player({ deaths = { [SHAMAN] = death({ n = 2 }) } }, function(said, run)
        run(both()); run(both())
        t:eq(#said, 1, "one line for the quest, however often the route is made")
        t:ok(said[1]:find("Call to Arms waits until level 44: you died there twice to Boulderfist Shaman.", 1, true), said[1])
        local link = said[1]:match("|H(.-)|h")
        t:ok(said[1]:find("Flow Quest Log", 1, true), "and where it's listed")
        t:ok(not ED.Clicked("addon:Flow:fornow") and not ED.Clicked(nil), "another link isn't its own")
        t:ok(ED.Clicked(link), "the click"); t:eq(off(run(both())), 0, "it's back")
        t:ok(said[2]:find("on your route again", 1, true), tostring(said[2]))
        t:runs("a second click", ED.Clicked, link)
        ns.db.nav.eliteDeaths[SHAMAN] = death({ n = 2, told = true })
        run(both()); t:eq(#said, 3, "and not again after a /reload")
    end)
end)
ns:Register("test", "click: elite deaths: a held quest's menu has the click that keeps it, in a list and on its step", function(t)
    player({ deaths = { [SHAMAN] = death({ n = 2 }) } }, function(_, run)
        local list = run(both())
        local function row(items) for _, it in ipairs(items) do if it.keepStep then return it end end end
        t:ok(row(ns.stepMenu.Items(list[1], { blocked = true })), "its other objective")
        local it = row(ns.stepMenu.Items({ key = "900679:done", title = "Call to Arms" }, {}))
        t:ok(it and it.text == ED.KEEP, "the quest, where no step of it is known")
        t:ok(it and it.tip:find("you died here twice to Boulderfist Shaman", 1, true), it and it.tip)
        t:ok(not row(ns.stepMenu.Items({ key = "900680:1", title = "Another" }, {})), "not one that isn't held")
        if it then t:runs("the click", it.func) end
        t:eq(off(run(both())), 0, "it's back"); t:ok(not ED.MenuItem(SHAMAN), "and the entry is gone")
    end)
end)
ns:Register("test", "elite deaths: its reason is said where Flow lists what waits", function(t)
    player({ deaths = { [SHAMAN] = death({ n = 2 }) } }, function(_, run)
        local list = run(both())
        local long, short = ns.questReview.HeldWords({ heldAt = 44, heldWhy = "died", heldTo = list[2].heldTo })
        t:ok(long:find("you died here twice to Boulderfist Shaman", 1, true) and long:find("level 44", 1, true), long)
        t:eq(short, "you died here, until level 44", "in a few words")
        t:eq(ns.mapOverlay.FoldOf(list[2]), nil, "a line of its own in the Flow Router: there's something to do about it")
        t:eq(ns.mapOverlay.FoldOf(list[1]), "level", "its other objective folds with what waits")
        t:ok(tostring(ns.heldTip.Line(list[2], 39, 43)):find("you died here twice", 1, true), "and on the mob")
        t:ok(table.concat(ED.Lines(), " "):find("it waits", 1, true), "and in the diagnostics")
    end)
end)
ns:Register("test", "elite deaths: dying at a step is kept with the place and the count", function(t)
    local g = step(SHAMAN, "Boulderfist Shaman")
    player({ count = 5 }, function()
        with(ns.nav, "plan", { { goal = g } }, function() with(ns.inside, "stand", nil, function()
            t:eq(ED.Died({ name = "Boulderfist Shaman", level = 39, class = "elite" }, 43), SHAMAN, "its step")
            local d = ns.db.nav.eliteDeaths[SHAMAN]
            t:ok(d and d.n == 1 and d.count == 5 and d.top == 39 and d.wx == 0, "once, at 5, among 39s")
            t:eq(ED.Died({ name = "Boulderfist Ogre", level = 33, class = "normal" }, 43), nil, "no elite: nothing to keep")
        end) end)
    end)
end)
ns:Register("test", "elite deaths: a hold that takes the step you were at is a broken promise of its own kind", function(t)
    local RW = ns.routeWatch
    local noted, saved, now, trip0 = 0, ns.db.nav.promises, RW.promisesNow, RW.trip0
    local ok, err = pcall(function() with(ns.problems, "Note", function() noted = noted + 1 end, function()
        ns.db.nav.promises, RW.promisesNow = {}, {}
        local function taken(why, yards)
            RW.trip0 = { key = SHAMAN, yards = 10, t = 100 }
            return RW.CheckPromise({ key = SHAMAN, text = "Kill Boulderfist Shaman", yards = yards, held = { why = why, words = "the words" } },
                { key = "900643:1", text = "Kill Lieutenant Valorcall", yards = 266 }, { t = 110 })
        end
        local p = taken("died", 400)
        t:ok(p and p.theme == "held" and p.more:find("held: the words", 1, true), p and RW.PromiseLine(p) or "none")
        t:eq(noted, 0, "said in chat with the way back: no problem of Flow's")
        p = taken("elites", 20)
        t:ok(p and p.theme == "held" and noted == 1, "its elites, standing there: a problem")
        t:eq(taken("level", 500), nil, "one you weren't at and hadn't gone for: nothing")
    end) end)
    ns.db.nav.promises, RW.promisesNow, RW.trip0 = saved, now, trip0
    if not ok then error(err, 0) end
end)

-------------------------------------------------------------------------------
-- Auto, with quests of the zone held (FocusMode.lua)
-------------------------------------------------------------------------------
ns:Register("test", "auto: a quest that's only held isn't counted, its zone may go on, and that's said", function(t)
    FM._lead(function(s, said)
        player({ deaths = { [SHAMAN] = death({ n = 2 }) } }, function(_, run)
        with(ns.nav, "ZoneOf", function(map) return map end, function() with(ns.quests, "InLog", function() return true end, function()
        with(ns.nav, "ZoneNameOf", function() return "Arathi Highlands" end, function()
            local list = run(both())
            list[3] = step("900643:1", "Lieutenant Valorcall", { title = "Valorcall" })
            for _, g in ipairs(list) do FM.how[g.key] = "zone" end
            local function last(shown)
                FM.left, FM.ids, FM.counting = { [KEEP] = 2 }, { [KEEP] = { [900679] = true, [900643] = true } }, true
                FM.Held(shown, { list[1], list[2] })
            end
            last({ list[3] })
            t:eq(FM.left[KEEP], 1, "one of two is left to do")
            t:ok(FM.Title():find("1 quest at your level", 1, true), FM.Title())
            t:ok(not FM.counting, "and the count is settled")
            t:eq(FM.HeldWords(KEEP), "1 quest waits: too hard alone", "the other is said")
            last({})
            FM.ids[KEEP], FM.left[KEEP] = nil, 0
            t:ok(FM.Title():find("Arathi Highlands, 1 quest waits: too hard alone", 1, true), FM.Title())
            local line
            for _, it in ipairs(FM.MenuItems()) do if it.heldZone then line = it end end
            t:ok(line and line.text == "Arathi Highlands: 1 quest waits: too hard alone", "its menu has the line")
            t:ok(line and line.tip:find("Call to Arms (you died here twice to Boulderfist Shaman", 1, true), line and line.tip)
            s.stuck = { [KEEP] = { level = 43, done = true } }
            t:ok(FM.Reopen(KEEP) and not s.stuck[KEEP], "taken back: the zone isn't done after all")
            FM.Held({ list[1] }, { list[2] })
            t:eq(FM.HeldWords(KEEP), nil, "one with an objective on the route isn't held")
        end) end) end)
        end)
        t:eq(#said, 0, "nothing in chat for the count alone")
    end)
end)
