-- Self-tests for Focus (Nav/FocusPick.lua, Nav/FocusMode.lua, 26.52.85). Same harness as Modules/Tests.lua.

local _, ns = ...

local with = ns.tests.With
local FK, FM, RM = ns.focusPick, ns.focusMode, ns.routeMode

local function zone(name, o)
    local z = { zone = name, name = name, cont = 0, take = 8, takeXP = 20000, after = 10, afterXP = 20000, log = 0, logXP = 0, hand = 0, handXP = 0,
        need = 0, quests = 18, yards = 5000 }
    for k, v in pairs(o or {}) do z[k] = v end
    return z
end
local function names(list) local out = {} for i, z in ipairs(list) do out[i] = z.name end return table.concat(out, " ") end

ns:Register("test", "focus: the zone worth the most XP a minute is picked, the way there included", function(t)
    local o = { full = 2500 }
    t:eq(names((FK.Pick({ zone("Far", { yards = 20000 }), zone("Near") }, o))), "Near", "the nearer of two alike")
    t:eq(names((FK.Pick({ zone("Far", { yards = 9000, takeXP = 60000 }), zone("Near") }, o))), "Far", "worth the walk")
    t:eq(names((FK.Pick({ zone("Sea", { yards = false, takeXP = 40000 }), zone("Near") }, o))), "Near", "no way known")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { need = 3 }) }, o))), "B", "quests something needs count")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { hand = 4, handXP = 12000 }) }, o))), "B", "and hand-ins")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { elites = 9 }) }, o))), "A", "group quests less")
end)

ns:Register("test", "focus: two zones only when the first has little; skipped, empty and pinned ones", function(t)
    local small = zone("Small", { take = 3, takeXP = 30000, after = 3 })
    t:eq(names((FK.Pick({ small, zone("B") }, { full = 2500 }))), "B", "a small one isn't first while one has enough to do now, however well it pays")
    local mid = zone("Mid", { take = 5, takeXP = 30000 })
    t:eq(names((FK.Pick({ mid, zone("B"), zone("Sea", { cont = 1, takeXP = 24000 }) }, { full = 2500 }))), "Mid B", "the next on the same continent beside it")
    t:eq(names((FK.Pick({ zone("A"), zone("B") }, { full = 2500 }))), "A", "one is enough")
    t:eq(names((FK.Pick({ zone("A"), zone("B") }, { full = 2500, skip = { A = "A" } }))), "B", "not that one")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { yards = 30000 }) }, { full = 2500, picks = { B = "B" } }))), "B", "the one you ticked")
    local none = zone("None", { take = 0, after = 9, hand = 3, handXP = 99999 })
    t:eq(names((FK.Pick({ none, zone("B") }, { full = 2500 }))), "B", "nothing to do there now")
    t:eq(#FK.Pick({ none }, { full = 2500 }), 0, "none at all")
    t:eq(names((FK.Pick({ zone("Two", { take = 2, after = 0 }) }, { full = 2500 }))), "Two", "a small one when there's nothing better")
    local z = FK.Pick({ zone("A") }, { full = 2500 })[1]
    t:ok(FK.Why(z):find("8 quests at your level now", 1, true), FK.Why(z))
    t:ok(FK.Line(z):find("XP a minute", 1, true), FK.Line(z))
end)

ns:Register("test", "focus: which quests are on the route, and why the others aren't", function(t)
    local c = { zones = { arathi = true }, area = "hills" }
    local function j(o)
        local s = { level = 36, mine = 37, zone = "badlands", cont = 0, myCont = 0 }
        for k, v in pairs(o) do s[k] = v end
        local how, why = FK.Judge(s, c)
        return how or ("not: " .. tostring(why))
    end
    t:eq(j({ zone = "arathi" }), "zone", "in its zone")
    t:eq(j({ zone = "hills" }), "area", "where you are")
    t:eq(j({}), "not: zone", "elsewhere")
    t:eq(j({ zone = "arathi", level = 27 }), "not: low", "far below you")
    t:eq(j({ level = 27, purpose = { code = "run" } }), "need", "needed for a run, wherever it is")
    t:eq(j({ level = 27, purpose = { code = "xp" } }), "not: low", "for a later quest: not from another zone")
    t:eq(j({ zone = "arathi", level = 27, purpose = { code = "xp" } }), "need", "but in its zone")
    t:eq(j({ zone = "arathi", unpicked = true }), "not: run", "a dungeon you haven't ticked")
    t:eq(j({ finished = true, level = 10 }), "way", "finished: when you pass, at any level")
    t:eq(j({ finished = true, zone = "arathi", level = 10 }), "zone", "finished, in its zone")
    t:eq(j({ finished = true, cont = 1 }), "not: sea", "finished, across the sea")
    t:eq(j({ finished = true, cont = 1, purpose = { code = "class", ahead = 2 } }), "need", "finished, and your class quest comes after it: a trip of its own")
    t:eq(j({ finished = true, purpose = { code = "run", ahead = 0 } }), "way", "a run's own quest, done")
    t:eq(j({ finished = true, purpose = { code = "run", ahead = 1 } }), "need", "one a run's quest waits for")
    t:eq(j({ pickup = true, zone = "hills" }), "not: zone", "a new quest only in its zones")
    t:eq(j({ pickup = true, zone = "arathi" }), "zone", "a new one there")
    t:eq(j({ pickup = true, zone = "arathi", level = 32 }), "not: low", "the route's own limit for new ones")
    t:eq(j({ zone = "arathi", level = 32 }), "zone", "in your log it still pays in full")
    t:eq(j({ battleground = true }), "other", "a battleground's tick decides")
end)

local function step(key, map, o)
    local g = { key = key, points = { { map = map, x = 0.5, y = 0.5 } } }
    for k, v in pairs(o or {}) do g[k] = v end
    return g
end
local function same(map) return map end
local function near(g) return g.near == true end

ns:Register("test", "focus: while there's something to do in the area, everything elsewhere waits, a crossing too", function(t)
    local goals = { step("1:1", "hills"), step("2:1", "arathi"), step("vendor:x", "arathi"), step("cross:1", "hills", { toCont = 1 }),
        step("train:class", "city", { milestone = true }), step("3:1", "arathi", { near = true }), step("bank:x", "hills") }
    local here, away, n = FK.Split(goals, "hills", same, ns.focus.QuestOf, near)
    t:eq(n, 1, "one quest holds")
    t:ok(here and here["1:1"] and not here["bank:x"], "the quest, not the bank")
    t:ok(away["2:1"] and away["vendor:x"] and away["cross:1"], "all of these wait")
    t:ok(not (away["train:class"] or away["3:1"] or away["bank:x"]), "what your level opened, what's beside you and what's here don't")
    t:eq(FK.Split({ step("1:1", "hills", { optional = true }), step("2:1", "arathi") }, "hills", same, ns.focus.QuestOf, near), nil, "an optional one doesn't hold")
    t:eq(FK.Split({ step("1:1", "hills", { deps = { "2:1" } }), step("2:1", "arathi") }, "hills", same, ns.focus.QuestOf, near), nil, "nor one that waits for a step elsewhere")
    t:eq(FK.Split(goals, nil, same, ns.focus.QuestOf, near), nil, "nowhere known")
end)

ns:Register("test", "focus: the area changes only when you've really left it", function(t)
    local o = { settle = 30, out = 300 }
    local st = FK.Area(nil, "hills", nil, 0, o)
    t:eq(st.zone, "hills", "where you start")
    st = FK.Area(st, "arathi", nil, 10, o)
    t:eq(st.zone, "hills", "a corner cut")
    st = FK.Area(st, "hills", nil, 20, o)
    st = FK.Area(st, "arathi", nil, 30, o)
    t:eq(FK.Area(st, "arathi", nil, 50, o).zone, "hills", "20 s there")
    t:eq(FK.Area(st, "arathi", nil, 60, o).zone, "arathi", "30 s there")
    t:eq(FK.Area(st, "arathi", "hills", 60, o).zone, "hills", "the next step is still in the old one")
    t:eq(FK.Area(st, "arathi", "hills", 331, o).zone, "arathi", "five minutes: you mean it")
    t:eq(FK.Area(st, "arathi", "badlands", 200, o).zone, "hills", "passing through on the way to another: it doesn't hold you")
    t:eq(FK.Area(st, "arathi", "arathi", 60, o).zone, "arathi", "where your next step is")
    t:eq(FK.Area(st, nil, nil, 500, o).zone, "hills", "flying: nothing changes")
end)

ns:Register("test", "focus: a zone is done after a few looks with nothing left, never at once", function(t)
    local o = { looks = 3, secs = 10, stuck = 60 }
    local v, st = FK.Done(2, 0, nil, 0, 1, o)
    t:eq(v, nil, "something left"); t:eq(st, nil, "nothing to remember")
    v, st = FK.Done(0, 0, nil, 0, 1, o)
    t:eq(v, nil, "just now")
    t:eq((FK.Done(0, 0, st, 60, 2, o)), nil, "one look")
    t:eq((FK.Done(0, 0, st, 12, 4, o)), "done", "three looks")
    t:eq((FK.Done(0, 2, st, 12, 4, o)), nil, "quests to take there still")
    t:eq((FK.Done(0, 2, st, 70, 9, o)), "stuck", "but no step for them")
end)

ns:Register("test", "focus: hand-ins close together are one stop, and errands that need each other go together", function(t)
    local a, b, c = { key = "1:done", detour = 1000, at = 0 }, { key = "2:done", detour = 1000, at = 100 }, { key = "3:done", detour = 1000, at = 5000 }
    FM.Join({ b, c, a }, function(x, y) return math.abs(x.at - y.at) < 300 end)
    t:eq(b.helps, "1:done", "the second goes with the first")
    t:eq(a.detour, 2000, "worth both")
    t:eq(c.helps, nil, "the far one stands alone")
    local buy, craft, sell, other = { key = "buy" }, { key = "craft", deps = { "buy" } }, { key = "hand", deps = { "craft" } }, { key = "repair" }
    FM.Bind({ buy, craft, sell, other })
    t:eq(buy.helps, "hand", "the shopping is there for the hand-in")
    t:eq(craft.helps, "hand", "and the crafting")
    t:eq(sell.helps, nil, "the last one is weighed")
    t:eq(other.helps, nil, "one on its own")
    t:ok(FM.IsErrand({ key = "vendor:x" }), "a vendor is an errand")
    t:ok(not FM.IsErrand({ key = "bags", urgentYards = 500 }), "full bags aren't")
    t:ok(not FM.IsErrand({ key = "train:class", milestone = true }), "nor what your level opened")
    t:ok(not FM.IsErrand({ key = "cross:1", toCont = 1 }), "nor a crossing")
end)

-- fn(state, said, nav) with a Focus of the test's own that may lead, and made-up choices of yours. Nothing is gathered
-- or printed; everything is put back, also after an error.
local KEPT = { "zonesOn", "dungeonRun", "selectedKey", "sorter", "baseSorter", "focus", "zonesFirst", "hidden" }
local MODS = { "all", "how", "aside", "left", "kept", "of", "gen", "area", "split", "none", "wants", "choosing", "nothing", "noData", "ranked", "lookedAt", "loadedAt", "lookedLevel", "waits", "batch", "ranOut", "asked", "full" }
local function lead(fn)
    local N, nav = ns.nav, ns.db.nav
    local was, mods, said = {}, {}, {}
    local db, plan, prof, pick = ns.db.focusMode, ns.db.plan, ns.db.prof and ns.db.prof.focus, N.selection
    for _, k in ipairs(KEPT) do was[k] = nav[k] end
    for _, k in ipairs(MODS) do mods[k] = FM[k] end
    ns.db.focusMode = { on = true, n = 1, zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 9 } } }
    ns.db.plan = {}
    if ns.db.prof then ns.db.prof.focus = nil end
    nav.zonesOn, nav.sorter, nav.baseSorter, nav.focus, nav.selectedKey, nav.zonesFirst, nav.hidden = { [1413] = true }, "distance", "distance", {}, nil, false, {}
    N.selection, FM.testing, FM.noData, FM.wants, FM.choosing, FM.all = nil, true, nil, nil, nil, nil
    FM.how, FM.aside, FM.left, FM.waits, FM.area, FM.split, FM.none, FM.batch, FM.ranOut, FM.ranked = {}, {}, {}, {}, nil, nil, {}, nil, nil, nil
    local ok, err = pcall(function()
        with(N, "RequestCollect", function() end, function()
        with(ns.quests, "ZonesPicked", function() end, function()
        with(FM, "Choose", function(why, left) said.choose = { why, left } end, function()
        with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
            FM.Changed("a test")
            fn(ns.db.focusMode, said, nav)
        end) end) end) end)
    end)
    for _, k in ipairs(KEPT) do nav[k] = was[k] end
    for _, k in ipairs(MODS) do FM[k] = mods[k] end
    ns.db.focusMode, ns.db.plan, N.selection, FM.testing = db, plan, pick, nil
    if ns.db.prof then ns.db.prof.focus = prof end
    with(N, "RequestCollect", function() end, function() with(ns.quests, "ZonesPicked", function() end, function() FM.Changed("a test's end") end) end)
    ns.nav.RequestCollect("a test's end")
    if not ok then error(err, 0) end
end

ns:Register("test", "focus: its zones stand in for yours, and yours are never written", function(t)
    lead(function(s, _, nav)
        t:eq(select(2, RM.On()), "focus", "it leads")
        t:ok(ns.nav.ZonesSel()[1417] and not ns.nav.ZonesSel()[1413], "its zone counts")
        t:eq(nav.zonesOn[1413], true, "yours is as it was")
        t:eq(nav.zonesOn[1417], nil, "and nothing added")
        t:eq(ns.nav.ZonesFirstOn(), true, "its zones first")
        t:eq(ns.nav.ZonesFirstSet(), false, "your own setting isn't touched")
        t:eq(ns.focus.KindsOn(), false, "your usual ticks count")
        s.on = nil
        t:eq(RM.On(), nil, "off")
        t:ok(ns.nav.ZonesSel()[1413], "yours again")
        t:eq(ns.nav.ZonesFirstOn(), false, "yours again")
    end)
    if not ns.db.focusMode.on then t:eq(FM.On(), false, "off unless you tick it") end
end)

ns:Register("test", "focus: skip, one zone ticked, and turning it off", function(t)
    lead(function(s, said, nav)
        FM.Skip(1417)
        t:eq(s.skip[1417], "Arathi Highlands", "not again")
        t:ok(said.choose and said.choose[2] == 1417, "the next is looked for")
        FM.SetPick(1417, true, "Arathi Highlands")
        t:eq(s.skip[1417], nil, "ticked by hand: no longer skipped")
        s.stuck = { [1417] = { level = FM.Level() }, [1434] = { level = FM.Level() - 1 } }
        t:eq(FM.Skips()[1417], "stuck", "nothing could be done there: not again at this level")
        t:eq(FM.Skips()[1434], nil, "a level later it may")
        FM.Leave(1417, "Arathi Highlands is done for now", "done")
        t:eq(s.pin, nil, "the tick ends with the zone")
        local n = s.n
        FM.Stop()
        t:eq(FM.On(), false, "off")
        t:ok(s.n > n, "a choice of yours")
        t:eq(nav.zonesOn[1413], true, "your zones")
    end)
end)

ns:Register("test", "focus: the last you asked for leads: your custom route, professions mode, another mode", function(t)
    lead(function(s, said, nav)
        nav.focus, nav.sorter = { { quest = 77, title = "Your own line" } }, "custom"
        t:eq(FM.On(), true, "a custom route from before waits")
        -- (26.52.101) A step put first by a click goes first in Focus, which goes on; it says the order was changed by you.
        ns.nav.CustomAdd(false, function() return ns.nav:Select("11:1") end)
        t:ok(FM.On() and #nav.focus == 1 and ns.nav.selection.first == "11:1", "a step added with a click: first, and Focus goes on")
        t:ok(ns.focus.State() == "first" and ns.focus.StateText():find("then " .. FM.NAME, 1, true) ~= nil, "the bar: " .. ns.focus.StateText())
        ns.focus.ClearClick()
        t:ok(FM.On() and ns.focus.State() == nil and #nav.focus == 1, "undone: Focus goes on, your own custom route waits")
        for i = #said, 1, -1 do said[i] = nil end
        FM.CustomAdded()
        t:eq(FM.On(), false, "added to since: it leads")
        t:ok(tostring(FM.Waits()):find("custom route", 1, true), tostring(FM.Waits()))
        t:eq(#said, 1, "said once")
        FM.CustomAdded()
        t:eq(#said, 1, "and not again")
        FM.Start()
        t:eq(FM.On(), true, "ticked again: Focus leads")
        FM.CustomAdded()
        nav.focus = {}
        t:eq(FM.On(), true, "the custom route is done: Focus goes on")
        t:eq(#nav.focus, 0, "nothing written there")
        s.custom = nil
        with(ns.profFocus, "On", function() return true end, function()
            t:eq(FM.On(), false, "professions mode leads")
            t:ok(tostring(FM.Waits()):find("professions mode", 1, true), tostring(FM.Waits()))
        end)
        with(RM, "On", function() return { word = "another mode" }, "other" end, function()
            t:ok(tostring(FM.Waits()):find("waits for", 1, true), tostring(FM.Waits()))
        end)
        FM.noData = true
        t:eq(FM.On(), false, "no quest data: your own route")
        t:ok(tostring(FM.Waits()):find("Questie", 1, true), tostring(FM.Waits()))
    end)
end)

ns:Register("test", "focus: the cut keeps what's worth doing, sources' steps aren't changed, and the rest says why", function(t)
    lead(function()
        local N, D = ns.nav, ns.dungeons
        local function at(key, map, o)
            local g = step(key, map, o)
            g.points[1].cont, g.points[1].wx, g.points[1].wy = g.cont or 0, 0, 0
            g.provider = g.provider or "questie"
            return g
        end
        local list = { at("10:1", 1417, { level = 36 }), at("10:done", 1417, { level = 36 }), at("11:1", 1418, { level = 36 }), at("11:done", 1418, { level = 36 }),
            at("12:1", 1417, { level = 22 }), at("13:1", 1418, { level = 22 }), at("14:done", 1418, { level = 30, finished = true }),
            at("pickup:15", 1417, { level = 36 }), at("pickup:16", 1418, { level = 36 }), at("vendor:x", 1418, { provider = "errands" }),
            at("cross:1", 1417, { toCont = 1, provider = "crossings" }), at("17:1", 1418, { level = 36 }), at("17:done", 1418, { level = 36, deps = { "17:1" } }) }
        local kept
        N.selection = { first = "17:done" }
        with(ns.questPurpose, "For", function(id) return id == 13 and { code = "run", what = "Razorfen Downs", ahead = 0 } or nil end, function()
        with(D, "Unpicked", function() return nil end, function()
        with(ns.quests, "GoalIsBattleground", function() return false end, function()
        with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = 1417 } end, function()
        with(N, "AwayCont", function(g) return g.points[1].cont ~= 0 and g.points[1].cont or nil end, function()
        with(N, "ZoneOf", function(map) return map end, function()
        with(FM, "Level", function() return 37 end, function()
            kept = FM.Filter(list)
        end) end) end) end) end) end) end)
        local on = {}
        for _, g in ipairs(kept) do on[g.key] = g end
        t:ok(on["17:1"] and on["17:done"] and not on["17:done"].optional, "a parked quest's step you picked brings what comes before it")
        t:ok(on["10:1"] and on["10:done"], "a quest of its zone, and its hand-in")
        t:ok(not on["11:1"] and not on["11:done"], "one elsewhere, and its hand-in, wait")
        t:ok(not on["12:1"], "a low one nothing needs")
        t:ok(on["13:1"], "a low one a run needs")
        t:ok(on["14:done"] and on["14:done"].optional, "a finished one elsewhere: when you pass")
        t:ok(on["pickup:15"] and not on["pickup:16"], "new quests only in its zone")
        t:ok(on["vendor:x"] and on["vendor:x"].optional, "an errand: when you pass")
        t:ok(not on["cross:1"], "no crossing with nothing kept over there")
        for _, g in ipairs(list) do t:eq(g.optional, nil, g.key .. ": the source's own step is as it was") end
        t:eq(FM.left[1417], 2, "two quests left in the zone")
        t:ok(tostring(FM.Parked(11)):find("^parked: "), tostring(FM.Parked(11)))
        local why, drop = FM.Parked(12)
        t:ok(drop and why:find("nothing needs it", 1, true), tostring(why))
        t:ok(tostring(FM.Parked(14)):find("when your way goes past it", 1, true), tostring(FM.Parked(14)))
        t:eq(FM.Parked(10), nil, "one on the route has nothing to say")
        t:ok(FM.Title():find("Arathi Highlands, 2 quests at your level", 1, true), FM.Title())
    end)
end)

ns:Register("test", "focus: a hand-in whose item is in the bank keeps its bank step, wherever that bank is", function(t)
    lead(function()
        local N, kept = ns.nav, nil
        local function at(key, map, o)
            local g = step(key, map, o)
            g.points[1].cont, g.points[1].wx, g.points[1].wy, g.provider = 0, 0, 0, "questie"
            return g
        end
        local list = { at("10:bank", 1458, { level = 36, toHand = true }), at("10:done", 1417, { level = 36, deps = { "10:bank" } }),
            at("11:bank", 1458, { level = 36, toHand = true }), at("11:done", 1418, { level = 36, deps = { "11:bank" } }),
            at("12:bank", 1458, { level = 36, toHand = true }), at("12:1", 1418, { level = 36 }), at("12:done", 1418, { level = 36, deps = { "12:1", "12:bank" } }) }
        with(ns.questPurpose, "For", function() return nil end, function()
        with(ns.dungeons, "Unpicked", function() return nil end, function()
        with(ns.quests, "GoalIsBattleground", function() return false end, function()
        with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = 1417 } end, function()
        with(N, "AwayCont", function() return nil end, function()
        with(N, "ZoneOf", function(map) return map end, function()
        with(FM, "Level", function() return 37 end, function() kept = FM.Filter(list) end) end) end) end) end) end) end)
        local on = {}
        for _, g in ipairs(kept) do on[g.key] = g end
        t:ok(on["10:bank"] and on["10:done"], "handed in where Focus works: both, though the bank is in another zone")
        t:ok(on["11:bank"] and on["11:done"] and on["11:done"].optional, "all that's left is in the bank: as a finished one elsewhere, when you pass")
        t:ok(not (on["12:bank"] or on["12:1"] or on["12:done"]), "one with work left elsewhere: none of it")
        t:eq(FM.left[1458], nil, "a bank step is nothing left to do in the bank's zone")
    end)
end)

ns:Register("test", "focus: Flow Quest Log: parked with its reason, safe to drop, a finished one never", function(t)
    local QR = ns.questReview
    local word, why = QR.Verdict({ level = 36, myLevel = 37, modeWhy = "parked: Focus is on Arathi Highlands" })
    t:eq(word, "later", "parked"); t:eq(why, "parked: Focus is on Arathi Highlands", "why")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, chainAfter = true, modeWhy = "nothing needs it", modeDrop = true })), "drop", "safe to drop")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, complete = true, modeWhy = "handed in", modeDrop = true })), "later", "finished: never")
    t:eq((QR.Verdict({ level = 40, myLevel = 37, heldAt = 39, heldWhy = "level", modeWhy = "parked" })), "later", "held for its level")
    t:ok(select(2, QR.Verdict({ level = 40, myLevel = 37, heldAt = 39, heldWhy = "level", modeWhy = "parked" })):find("39", 1, true), "and that's what it says")
end)

ns:Register("test", "click: focus: the Flow menu's row turns it on and off, and the Router's line opens its menu", function(t)
    lead(function(s)
        local row = FM.Rows()[1]
        t:eq(row.checked, true, "ticked")
        t:ok(#row.tipLines >= 3, "says what it does")
        t:ok(pcall(row.func), "a click")
        t:eq(s.on, nil, "off")
        t:ok(pcall(FM.Rows()[1].func), "a click")
        t:eq(s.on, true, "on again")
        s.zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 9 } }
        FM.Changed("a test")
        local opened
        with(ns.menu, "Open", function(_, items) opened = items end, function()
            local cover = RM.Cover(UIParent, UIParent)
            t:ok(pcall(cover:GetScript("OnClick"), cover), "a click on the line")
            cover:Hide()
        end)
        t:ok(opened and #opened >= 4, "its menu")
        for _, it in ipairs(opened or {}) do
            if it.text and it.text:find("^Not Arathi") then t:ok(pcall(it.func), "not this zone") end
        end
        t:ok(s.skip and s.skip[1417], "skipped")
        t:ok(#FM.Tip() >= 3, "a tooltip")
    end)
end)

ns:Register("test", "focus: the row stands first under Order in the Flow menu, and the diagnostics never error", function(t)
    local first, order
    for _, it in ipairs(ns.menu:RouteItemsRaw()) do
        if order and not first then first = it end
        if it.title and it.text == "Order" then order = true end
    end
    t:ok(first and first.focusMode, "at the top of Order")
    local ok, lines = pcall(FM.Lines)
    t:ok(ok and type(lines) == "table" and #lines >= 1, tostring(lines))
    lead(function() local ok2, l = pcall(FM.Lines); t:ok(ok2 and #l > 2, tostring(l)) end)
end)

-------------------------------------------------------------------------------
-- Several zones of yours, one at a time (26.53.216)
-------------------------------------------------------------------------------
ns:Register("test", "focus: your zones in order: where you are, the one being worked, then the lowest level, the most quests on a tie", function(t)
    local list = { zone("Tanaris", { level = 44, take = 9 }), zone("Badlands", { level = 42, take = 8 }), zone("Vale", { level = 41, take = 4, log = 8 }),
        zone("Arathi", { level = 41, take = 3, log = 1 }), zone("Empty", { take = 0 }), zone("HandIn", { take = 0, hand = 2 }) }
    t:eq(names(FK.Order(list, {})), "Vale Arathi Badlands Tanaris HandIn Empty", "the lowest first, the biggest of two alike; nothing for you: last")
    t:eq(names(FK.Order(list, { here = "Tanaris" })), "Tanaris Vale Arathi Badlands HandIn Empty", "the one you're in")
    t:eq(names(FK.Order(list, { here = "Arathi", work = "Badlands" })), "Arathi Badlands Vale Tanaris HandIn Empty", "then the one being worked: finished before the next")
    t:eq(names(FK.Order(list, { here = "Empty", work = "Empty" })), "Vale Arathi Badlands Tanaris HandIn Empty", "not one with nothing to do")
    t:eq(list[1].name, "Tanaris", "the list it was given is as it was")
    local picks = { Badlands = 1, Tanaris = 1, Empty = 1 }
    t:eq(names((FK.Pick(list, { full = 2500, picks = picks }))), "Badlands", "only yours, one at a time")
    t:eq(names((FK.Pick(list, { full = 2500, picks = { Arathi = 1, Tanaris = 1 } }))), "Arathi Tanaris", "a second only beside one with little, and one of yours")
    t:eq(names((FK.Pick(list, { full = 2500, picks = { Arathi = 1 } }))), "Arathi", "never one you didn't tick")
end)

ns:Register("test", "focus: Flow sends you out of the zone you're in only for a clear gain", function(t)
    -- (The player's numbers of 1 January: 585 XP a minute here, 684 twelve minutes away.)
    local function arathi(o) local z = zone("Arathi", { take = 3, takeXP = 10000, log = 1, logXP = 2300, after = 11, afterXP = 28000, hand = 2, handXP = 6300, yards = 0, quests = 10 })
        for k, v in pairs(o or {}) do z[k] = v end return z end
    local marsh = zone("Marsh", { cont = 1, take = 8, takeXP = 32000, after = 8, afterXP = 23000, yards = 5000 })
    t:eq(names((FK.Pick({ marsh, arathi() }, { full = 2500 }))), "Marsh", "from somewhere else: the better one")
    t:eq(names((FK.Pick({ marsh, arathi() }, { full = 2500, here = "Arathi" }))), "Arathi", "you're there, and what opens after its quests counts")
    t:eq(names((FK.Pick({ zone("Marsh", { cont = 1, takeXP = 90000 }), arathi() }, { full = 2500, here = "Arathi" }))), "Marsh", "a clear gain")
    t:eq(names((FK.Pick({ marsh, arathi({ take = 1, log = 0, after = 1, hand = 0 }) }, { full = 2500, here = "Arathi" }))), "Marsh", "hardly anything left here")
    t:eq(names((FK.Pick({ marsh, arathi({ take = 0, log = 0 }) }, { full = 2500, here = "Arathi" }))), "Marsh", "nothing to do here now")
    t:eq(names((FK.Pick({ marsh, arathi() }, { full = 2500, here = "Arathi", skip = { Arathi = "Arathi" } }))), "Marsh", "one you said no to")
end)

local ARATHI, VALE, BADLANDS = 1417, 1434, 1418
-- Nothing on the screen and nowhere in the world: where you are is said. fn()
local function at(here, fn) with(FM, "Here", function() return here end, function() with(ns.menu, "IsUp", function() return false end, fn) end) end

ns:Register("test", "focus: your ticks add and remove one zone each, your own zones aren't touched, and the route moves once", function(t)
    lead(function(s, said, nav) at(ARATHI, function()
        local N = ns.nav
        t:ok(next(FM.Picks()) == nil and not N.ZoneTicked(ARATHI), "Flow picks: nothing is ticked, the zone it's on neither")
        local n = s.n
        N.SetZoneOn(VALE, true)
        N.SetZoneOn(BADLANDS, true)
        t:ok(N.ZoneTicked(VALE) and N.ZoneTicked(BADLANDS), "two ticked: the second leaves the first")
        t:ok(s.n > n, "a choice of yours")
        t:ok(nav.zonesOn[1413] and not nav.zonesOn[VALE], "the zones you ticked before are as they were")
        t:eq(FM.Names(), "Arathi Highlands", "nothing moves while you tick")
        local now = FM.batch.at
        t:ok(FM.Settle(now + 0.5) and not said.choose, "just now: it waits")
        with(ns.menu, "IsUp", function() return true end, function() t:ok(FM.Settle(now + 60) and not said.choose, "and while the menu is open") end)
        t:ok(FM.Settle(now + 60) and said.choose, "then it chooses, once")
        said.choose = nil
        s.zones = { { zone = VALE, name = "Stranglethorn Vale", why = "made up", now = 9 } }
        FM.Changed("a test")
        t:eq(FM.Settle(now + 60), false, "and is done with it")
        N.SetZoneOn(BADLANDS, false)
        t:ok(N.ZoneTicked(VALE) and not N.ZoneTicked(BADLANDS), "unticked: only that one")
        FM.batch = nil
        N.SetZoneOn(BADLANDS, true); N.SetZoneOn(BADLANDS, false)
        t:eq(FM.Settle(now + 60), false, "on and off again: nothing to choose")
        t:eq(said.choose, nil, "nothing")
        FM.LetFlow()
        t:ok(next(FM.Picks()) == nil and s.pin == nil, "Flow picks again")
        t:eq(FM.Settle(now + 60), false, "and finishes the zone it's on first")
        FM.batch = nil
        N.SetZoneOn(VALE, true); FM.batch = nil
        N.SetZoneOn(VALE, false)
        t:ok(FM.Settle(now + 60) and said.choose, "the zone it's on unticked by you: another")
        -- A save of before, and a /reload right after a tick.
        said.choose, s.pin = nil, BADLANDS
        t:ok(FM.Picks()[BADLANDS] and next(FM.Picks(), BADLANDS) == nil, "one zone's number is a list of one")
        t:ok(FM.Settle(now + 60) and said.choose, "the zone it's on isn't one of yours: it chooses")
    end) end)
end)

ns:Register("test", "focus: choosing among your zones: the same one stays without a word, a new one is said with why", function(t)
    lead(function(s, said) at(BADLANDS, function()
        local function list() return { zone("Arathi Highlands", { zone = ARATHI, level = 41 }), zone("Stranglethorn Vale", { zone = VALE, level = 40 }), zone("Badlands", { zone = BADLANDS, take = 0 }) } end
        s.pin = { [ARATHI] = "Arathi Highlands", [VALE] = "Stranglethorn Vale", [990009] = "Far Above You" }
        FM.Take(list(), 2500, "your zones")
        t:eq(FM.Names(), "Arathi Highlands", "the one it was on goes on, though another is lower")
        t:eq(#said, 0, "nothing to say")
        s.zones = {}
        FM.Take(list(), 2500, "your zones")
        t:eq(FM.Names(), "Stranglethorn Vale", "the lowest when none was being worked")
        t:ok(#said == 1 and said[1]:find("Stranglethorn Vale", 1, true), "said once: " .. tostring(said[1]))
        t:ok(FM.Title():find("then 2 more zones", 1, true), FM.Title())
        t:ok(s.pin[990009], "one with nothing at your level doesn't stop it, and leaves by its own rule")
    end) end)
end)

ns:Register("test", "focus: a zone with nothing left for you unticks itself, and comes back into the offer", function(t)
    lead(function(s, said) at(ARATHI, function()
        local W = ns.whereNext
        with(W, "byUi", { [BADLANDS] = { take = 3, name = "Badlands" } }, function() with(FM, "TakesNew", function() return true end, function()
            s.pin = { [ARATHI] = "Arathi Highlands", [VALE] = "Stranglethorn Vale", [BADLANDS] = "Badlands", [1446] = "Tanaris" }
            FM.left, FM.waits = { [ARATHI] = 2 }, { [VALE] = 4 }
            local left = {}
            for _, z in ipairs(FM.Watched()) do left[z.name] = z.left end
            t:eq(left["Arathi Highlands"], 2, "the one being worked: its steps")
            t:eq(left["Stranglethorn Vale"], 1, "quests of yours wait there: it stays ticked")
            t:eq(left["Badlands"], 1, "quests to take there: it stays ticked")
            t:eq(left["Tanaris"], 0, "nothing there for you")
            s.stuck = { [1446] = { level = FM.Level(), done = true } }
            FM.Leave(1446, "Tanaris is done for now", "a zone done")
            t:ok(not s.pin[1446] and s.pin[VALE] and s.pin[BADLANDS], "ticked no longer, the others are")
            t:ok(#said == 1 and said[1]:find("Tanaris is done for now", 1, true), "one line: " .. tostring(said[1]))
            t:ok(not said.choose and FM.Names() == "Arathi Highlands", "and the route stays where it is")
            t:ok(FM.DoneZones()[1446], "its row says done for now")
            W.byUi[1446] = { take = 1, name = "Tanaris" }
            t:ok(not FM.DoneZones()[1446], "until something opens there")
            FM.Leave(ARATHI, "Arathi Highlands is done for now", "a zone done")
            t:ok(said.choose and said.choose[2] == ARATHI and not FM.ranOut, "the one being worked: on to the next of yours")
            s.pin = { [ARATHI] = "Arathi Highlands" }
            FM.Leave(ARATHI, "Arathi Highlands is done for now", "a zone done")
            t:ok(s.pin == nil and FM.ranOut, "the last of them")
            FM.Take({ zone("Badlands", { zone = BADLANDS }) }, 2500, "Arathi Highlands is done for now", ARATHI)
            t:ok(said[#said]:find("so Flow picks: Badlands", 1, true), "Flow picks again, and says so: " .. tostring(said[#said]))
        end) end)
    end) end)
end)

ns:Register("test", "click: focus: the Zones menu says who picks, ticks your zones, marks the one of now, and has one row in place of Select all and none", function(t)
    lead(function(s, _, nav) at(ARATHI, function()
        local N, W = ns.nav, ns.whereNext
        local where = { [ARATHI] = { name = "Arathi Highlands", quests = 5, take = 4, xp = 9000, min = 36, max = 40, class = 0, kinds = {} }, [VALE] = { name = "Stranglethorn Vale", quests = 9, take = 8, xp = 30000, min = 38, max = 43, class = 0, kinds = {} } }
        with(W, "ByZone", function() return where end, function() with(W, "byUi", where, function() with(W, "EveryByZone", function() return {} end, function()
        with(N, "zoneSummary", {}, function() with(ns.zoneRewards, "Look", function() return false end, function() with(N, "PlayerPos", function() return nil end, function()
            local function menu()
                local m = { rows = {} }
                for _, it in ipairs(N.ZoneMenuItems()) do
                    if it.whoPicks then m.top = it elseif it.letFlow then m.free = it elseif it.untick then m.untick = it
                    elseif it.zoneRow then m.rows[#m.rows + 1] = it; m[it.text:match("Arathi") or it.text:match("Strangle") or "?"] = it
                    elseif it.text and it.text:find("^Select") then m.select = (m.select or 0) + 1 end
                end
                return m
            end
            local m = menu()
            t:eq(m.top and m.top.text, "Flow is picking: Arathi Highlands now", "the top line")
            t:ok(m.free and m.free.checked and not m.select and not m.untick, "one row for Flow's own choice, lit; no Select all or none")
            t:eq(ns.menu.SectionState(N.ZoneMenuItems()), "Flow picks", "the folded row says it too")
            t:ok(m.rows[1] == m.Arathi and m.Arathi.text:find(N.NOW_SIGN, 1, true) == 1 and not m.Arathi.checked, "the zone of now: first, with its own sign, not a tick")
            t:ok(m.Arathi.text:find("4 to pick up", 1, true), "its count stays: " .. m.Arathi.text)
            t:ok(table.concat(m.Arathi.tipLines, "\n"):find("on this zone now", 1, true), "and its tooltip says it")
            t:runs("a click on a zone", m.Strangle.func)
            m.Strangle.refresh(m.Strangle); m.top.refresh(m.top); m.free.refresh(m.free)
            t:ok(m.Strangle.checked and not m.free.checked, "ticked, and Flow's choice isn't lit")
            t:ok(m.top.text:find("^Flow works in your zone: it starts"), "the top line: " .. m.top.text)
            t:runs("a click on another", m.Arathi.func)
            m.Arathi.refresh(m.Arathi); m.Strangle.refresh(m.Strangle); m.top.refresh(m.top)
            t:ok(m.Arathi.checked and m.Strangle.checked, "both ticked")
            t:eq(m.top.text, "Flow works through your 2 zones: Arathi Highlands now", "the top line")
            t:runs("a second click", m.Strangle.func)
            t:ok(s.pin[ARATHI] and not s.pin[VALE], "only that one is unticked")
            t:runs("Let Flow pick the zone", m.free.func)
            m.free.refresh(m.free)
            t:ok(s.pin == nil and m.free.checked, "none ticked, and lit again")
            t:ok(nav.zonesOn[1413] and not nav.zonesOn[VALE] and not nav.zonesOn[ARATHI], "the zones you ticked before: as they were")
            -- Focus's own menu has the same list.
            for _, it in ipairs(FM.ZoneItems()) do if it.zoneRow and it.text:find("Strangle") then t:runs("a click there", it.func) end end
            t:ok(N.ZoneTicked(VALE) and menu().Strangle.checked, "ticked there, and seen in the Zones menu")
            ns.commands.zones("none")
            t:eq(s.pin, nil, "/flow zones none: Flow picks")
            -- Off: as it always was.
            s.on = nil
            local pick = N.zonePick
            m = menu()
            t:ok(not m.top and not m.free and m.select == 2, "off: Select all and Select no zones, no line on top")
            t:ok(pcall(m.Strangle.func) and nav.zonesOn[VALE] and nav.zonesOn[1413], "and a click ticks a zone of your own")
            N.zonePick = pick
        end) end) end) end) end) end)
    end) end)
end)

ns:Register("test", "focus: the cut counts the quests that wait for their zone's turn", function(t)
    lead(function(s)
        local N, D = ns.nav, ns.dungeons
        local function one(key, map, o)
            local g = step(key, map, o)
            g.points[1].cont, g.provider = 0, "questie"
            return g
        end
        s.pin = { [ARATHI] = "Arathi Highlands", [BADLANDS] = "Badlands" }
        with(ns.questPurpose, "For", function() return nil end, function() with(D, "Unpicked", function(_, id) return id == 24 or nil end, function()
        with(ns.quests, "GoalIsBattleground", function() return false end, function() with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = ARATHI } end, function()
        with(N, "AwayCont", function() return nil end, function() with(N, "ZoneOf", function(map) return map end, function() with(FM, "Level", function() return 37 end, function()
            FM.Filter({ one("20:1", ARATHI, { level = 36 }), one("21:1", BADLANDS, { level = 36 }), one("21:2", BADLANDS, { level = 36 }), one("22:done", BADLANDS, { level = 20, finished = true }),
                one("23:1", BADLANDS, { level = 20 }), one("24:1", BADLANDS, { level = 36 }), one("25:1", BADLANDS, { level = 36, blockedBy = "needs a key" }) })
        end) end) end) end) end) end) end)
        t:eq(FM.waits[BADLANDS], 2, "one at your level, one to hand in; not one far below you, a dungeon's or one that's held")
        t:ok(tostring(FM.Parked(21)):find("comes after Arathi Highlands", 1, true), tostring(FM.Parked(21)))
    end)
end)
