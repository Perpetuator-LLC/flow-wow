-- Self-tests for Auto (called Focus until 26.53.228; Nav/FocusPick.lua, Nav/FocusMode.lua, 26.52.85). Same harness as Modules/Tests.lua.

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

ns:Register("test", "auto: the zone worth the most XP a minute is picked, the way there included", function(t)
    local o = { full = 2500 }
    t:eq(names((FK.Pick({ zone("Far", { yards = 20000 }), zone("Near") }, o))), "Near", "the nearer of two alike")
    t:eq(names((FK.Pick({ zone("Far", { yards = 9000, takeXP = 60000 }), zone("Near") }, o))), "Far", "worth the walk")
    t:eq(names((FK.Pick({ zone("Sea", { yards = false, takeXP = 40000 }), zone("Near") }, o))), "Near", "no way known")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { need = 3 }) }, o))), "B", "quests something needs count")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { hand = 4, handXP = 12000 }) }, o))), "B", "and hand-ins")
    t:eq(names((FK.Pick({ zone("A"), zone("B", { elites = 9 }) }, o))), "A", "group quests less")
end)

ns:Register("test", "auto: two zones only when the first has little; skipped, empty and pinned ones", function(t)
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

ns:Register("test", "auto: which quests are on the route, and why the others aren't", function(t)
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
    -- (26.53.306) With Low-level quests ticked.
    c.low = true
    t:eq(j({ pickup = true, zone = "arathi", level = 27 }), "zone", "ticked: a low one to take in its zone")
    t:eq(j({ zone = "arathi", level = 27 }), "zone", "one in your log there")
    t:eq(j({ zone = "hills", level = 27 }), "area", "and where you are")
    t:eq(j({ pickup = true, zone = "hills", level = 27 }), "not: low", "a new one only in its zones, as any")
    t:eq(j({ level = 27 }) .. j({ pickup = true, level = 27 }), "not: lownot: low", "none elsewhere")
    t:eq(j({ pickup = true, zone = "arathi", level = 27, unpicked = true }), "not: run", "nor for a dungeon you haven't ticked")
end)

local function step(key, map, o)
    local g = { key = key, points = { { map = map, x = 0.5, y = 0.5 } } }
    for k, v in pairs(o or {}) do g[k] = v end
    return g
end
local function same(map) return map end
local function near(g) return g.near == true end

ns:Register("test", "auto: while there's something to do in the area, everything elsewhere waits, a crossing too", function(t)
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

ns:Register("test", "auto: the area changes only when you've really left it", function(t)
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
    o.carried = true
    t:eq(FK.Area(st, "arathi", nil, 31, o).zone, "arathi", "you brought yourself here: at once, with nothing that leads elsewhere")
    t:eq(FK.Area(st, "arathi", "hills", 31, o).zone, "arathi", "or only back to where you left")
    t:eq(FK.Area(st, "arathi", "badlands", 31, o).zone, "hills", "on to a third zone: a stop on the way")
end)

ns:Register("test", "auto: a zone is done after a few looks with nothing left, never at once", function(t)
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

ns:Register("test", "auto: hand-ins close together are one stop, and errands that need each other go together", function(t)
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

-- fn(state, said, nav) with an Auto of the test's own that may lead, and made-up choices of yours. Nothing is gathered
-- or printed; everything is put back, also after an error.
local KEPT = { "zonesOn", "dungeonRun", "selectedKey", "sorter", "baseSorter", "focus", "zonesFirst", "hidden", "kinds" }
local MODS = { "all", "how", "aside", "left", "kept", "of", "gen", "area", "split", "none", "wants", "choosing", "weighed", "looking", "nothing", "noData", "ranked", "lookedAt", "loadedAt", "lookedLevel", "waits", "batch", "ranOut", "asked", "full", "held", "ids", "lowIds", "counting", "asking" }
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
    nav.kinds = {}   -- (your own ticks, but Low-level quests off: a test about it ticks it)
    for k, v in pairs(was.kinds or {}) do nav.kinds[k] = v end
    nav.kinds.lowQuests = false
    N.selection, FM.testing, FM.noData, FM.wants, FM.choosing, FM.all = nil, true, nil, nil, nil, nil
    FM.weighed, FM.looking = nil, nil
    FM.held, FM.ids, FM.lowIds, FM.counting, FM.asking = {}, {}, {}, nil, nil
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
FM._lead = lead   -- (OrderMark.lua's tests)

ns:Register("test", "auto: its zones stand in for yours, and yours are never written", function(t)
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

ns:Register("test", "auto: skip, one zone ticked, and turning it off", function(t)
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

ns:Register("test", "auto: the last you asked for leads: your custom route, professions mode, another mode", function(t)
    lead(function(s, said, nav)
        nav.focus, nav.sorter = { { quest = 77, title = "Your own line" } }, "custom"
        t:eq(FM.On(), true, "a custom route from before waits")
        -- (26.52.101) A step put first by a click goes first in Auto, which goes on; it says the order was changed by you.
        ns.nav.CustomAdd(false, function() return ns.nav:Select("11:1") end)
        t:ok(FM.On() and #nav.focus == 1 and ns.nav.selection.first == "11:1", "a step added with a click: first, and Auto goes on")
        t:ok(ns.focus.State() == "first" and ns.focus.StateText():find("then " .. FM.NAME, 1, true) ~= nil, "the bar: " .. ns.focus.StateText())
        ns.focus.ClearClick()
        t:ok(FM.On() and ns.focus.State() == nil and #nav.focus == 1, "undone: Auto goes on, your own custom route waits")
        for i = #said, 1, -1 do said[i] = nil end
        FM.CustomAdded()
        t:eq(FM.On(), false, "added to since: it leads")
        t:ok(tostring(FM.Waits()):find("custom route", 1, true), tostring(FM.Waits()))
        t:eq(#said, 1, "said once")
        FM.CustomAdded()
        t:eq(#said, 1, "and not again")
        FM.Start()
        t:eq(FM.On(), true, "ticked again: Auto leads")
        FM.CustomAdded()
        nav.focus = {}
        t:eq(FM.On(), true, "the custom route is done: Auto goes on")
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

ns:Register("test", "auto: the cut keeps what's worth doing, sources' steps aren't changed, and the rest says why", function(t)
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

-- The cut of a made-up route at level 37, Auto on 1417. o: { ["key"] = { zone, level, more } } as a list. -> { [key] = step }
local function cut(rows)
    local N, list, kept = ns.nav, {}, nil
    for i, r in ipairs(rows) do
        local g = step(r[1], r[2], { level = r[3], provider = "questie" })
        g.points[1].cont, g.points[1].wx, g.points[1].wy = 0, 0, 0
        for k, v in pairs(r[4] or {}) do g[k] = v end
        list[i] = g
    end
    with(ns.questPurpose, "For", function() return nil end, function()
    with(ns.dungeons, "Unpicked", function() return nil end, function()
    with(ns.quests, "GoalIsBattleground", function() return false end, function()
    with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = 1417 } end, function()
    with(N, "AwayCont", function() return nil end, function()
    with(N, "ZoneOf", function(map) return map end, function()
    with(FM, "Level", function() return 37 end, function() kept = FM.Filter(list) end) end) end) end) end) end) end)
    local on = {}
    for _, g in ipairs(kept) do on[g.key] = g end
    return on
end
local LOW = { { "pickup:900012", 1417, 22 }, { "900013:1", 1417, 22 }, { "900013:done", 1418, 22 }, { "pickup:900014", 1418, 22 }, { "900015:1", 1418, 22 },
    { "900016:done", 1418, 22, { finished = true } }, { "900017:1", 1417, 36 } }

ns:Register("test", "auto: Low-level quests ticked: done in the zone being worked, never a trip for one, and not one to drop", function(t)
    lead(function(s, _, nav)
        local on = cut(LOW)
        t:ok(not on["pickup:900012"] and not on["900013:1"], "off: skipped, as ever")
        t:eq(FM.left[1417], 1, "and not counted")
        nav.kinds.lowQuests = true
        on = cut(LOW)
        t:ok(on["pickup:900012"] and not on["pickup:900012"].optional, "on: one to take in the zone is a step like any other")
        t:ok(on["900013:1"] and on["900013:done"], "one in your log there too, and its hand-in")
        t:ok(not on["pickup:900014"] and not on["900015:1"], "none in another zone")
        t:ok(on["900016:done"] and on["900016:done"].optional, "a delivery elsewhere: when your way goes past it")
        t:eq(FM.left[1417], 3, "the zone isn't done before they are")
        t:ok(FM.Title():find("Arathi Highlands, 1 quest at your level and 2 low-level ones", 1, true), FM.Title())
        with(FM, "Level", function() return 37 end, function()
            local why, drop = FM.Parked(900015)
            t:ok(drop and why:find("nothing needs it", 1, true), "one from elsewhere stays safe to drop: " .. tostring(why))
            s.low = { [900015] = true }
            why, drop = FM.Parked(900015)
            t:ok(not drop and why:find("^parked: low%-level") ~= nil, "one the tick made it take isn't: " .. tostring(why))
            nav.kinds.lowQuests = false
            t:ok(select(2, FM.Parked(900015)), "until you untick it")
        end)
        -- One that waits for room in your log holds nothing up.
        FM.Held({}, { { key = "pickup:900012", leanHeld = "log", blockedBy = "waits" } })
        t:eq(FM.left[1417], 2, "held for a nearly full log: not counted")
    end)
end)

ns:Register("test", "auto: a low-level quest you take is remembered while the tick is on, and forgotten when it leaves your log", function(t)
    lead(function(s, _, nav)
        local level = 22
        with(ns.quests, "Source", function() return { get = function(id) return { id = id, level = level } end } end, function()
        with(ns.questPurpose, "For", function() return nil end, function()
        with(FM, "Level", function() return 37 end, function()
            FM.Taken(900012)
            t:eq(s.low, nil, "the tick off: nothing")
            nav.kinds.lowQuests = true
            FM.Taken(900012)
            t:ok(FM.Took(900012), "taken with it on")
            level = 36
            FM.Taken(900013)
            t:ok(not FM.Took(900013), "one at your level needs no remembering")
            FM.Gone(900012)
            t:ok(not FM.Took(900012), "gone from your log")
        end) end) end)
    end)
end)

ns:Register("test", "auto: a low-level quest offered to you: taken with the tick on; off, it says so and a click ticks it", function(t)
    lead(function(_, _, nav)
        local OR, q = ns.offRoute, { id = 900012, level = 22, zoneId = 8, starter = { zoneId = 7 } }
        local run
        local function asked()
            local words, code = FM.Refuses(900012)
            local r = words and OR.Reason({ mode = words, modeCode = code }) or nil
            return r, code
        end
        with(ns.quests, "Source", function() return { get = function() return q end } end, function()
        with(ns.questPurpose, "For", function() return nil end, function()
        with(ns.dungeons, "Unpicked", function() return run end, function()
        with(ns.zoneQuests, "UiOf", function(area) return area == 7 and 1417 or 1418 end, function()
        with(ns.nav, "ZoneOf", function(map) return map end, function()
        with(FM, "Level", function() return 37 end, function()
            local r, code = asked()
            t:eq(code, "low", "off: the tick is why")
            t:eq(r.words, "it's low-level for you, and Low-level quests is off", "in words")
            t:ok(r.fix and r.fix.kind == "lowQuests" and r.how and not r.quiet and r.once, "with what changes it, said once")
            t:eq(ns.autoTurnIn.LeftWords({ kind = "list", list = { { title = "A Delivery", words = r.words, fix = r.fix } } }),
                "A Delivery is left to you: it's low-level for you, and Low-level quests is off. Click to put low-level quests on your route.", "the line at the quest giver")
            run = { words = "for a dungeon" }
            t:eq((asked()), nil, "a dungeon you haven't ticked: that's said instead (OffRoute.lua)")
            run = nil
            nav.kinds.lowQuests = true
            t:eq((asked()), nil, "on: one for the route, by where it's given, though it's filed under where it goes")
            q.starter.zoneId = 8
            r, code = asked()
            t:ok(code == nil and r.code == "mode" and r.words:find("takes new quests only in", 1, true), "given in another zone: " .. r.words)
            nav.kinds.lowQuests = false
            t:eq((asked()).code, "mode", "and with the tick off that's the reason too: a tick wouldn't change it")
        end) end) end) end) end) end)
    end)
end)

ns:Register("test", "auto: with your quest log nearly full the low-level ones wait first, and only they", function(t)
    lead(function(_, _, nav)
        local LL, LR = ns.leanLog, ns.logRoom
        local raws = { [900012] = { level = 22, ObjectiveData = { {} } }, [900018] = { level = 36, ObjectiveData = { {} } } }
        nav.kinds.lowQuests = true
        with(ns.questPurpose, "For", function() return nil end, function()
        with(ns.quests, "QuestieGet", function(_, _, id) return raws[id] end, function()
        with(ns.quests, "PickupRules", function() return { continues = function() return false end } end, function()
        with(LL, "Next", function() return nil end, function()
        with(LL, "Others", function() return nil end, function()
        with(LL, "ForNext", function() return false end, function()
        with(LL, "stand", { 20, 40 }, function()
        with(FM, "Level", function() return 37 end, function()
            t:eq(LL.Judge(), nil, "room: nothing waits")
            LL.stand = { 8, 40 }
            local judge = LL.Judge()
            t:eq(judge and judge(900012, raws[900012]), LL.LOW_WORDS, "nearly full: the low one waits")
            t:eq(judge and judge(900018, raws[900018]), nil, "one at your level is Auto's to choose, as before")
            local tier = LR.Tiers()
            t:ok(tier({ key = "pickup:900012" }, 900012) == 5 and tier({ key = "pickup:900018" }, 900018) == 4, "and it comes last for the slots there are")
            LL.page = { title = "A Delivery", words = LL.LOW_WORDS }
            t:eq(LL.PageLine(), "Your quest log is nearly full (32 of 40): Flow leaves low-level quests to you until there's room.", "the quest window")
            nav.kinds.lowQuests = false
            t:eq(judge and judge(900012, raws[900012]), nil, "the tick off: nothing of this")
        end) end) end) end) end) end) end) end)
        local share = LR.Share({ { key = "low", tier = 5, yards = 0 }, { key = "other", tier = 4, yards = 900 } }, 3, 2, 0)
        t:ok(share.other == 0 and share.low == false, "one slot: not for the low one, however near")
    end)
end)

ns:Register("test", "auto: the ticks of the route say what they do in Auto", function(t)
    local N = ns.nav
    local low = ns:Get("routeKind", "lowQuests")
    with(FM, "On", function() return true end, function()
        t:ok(N.KindTip(low) == low.autoTip and low.autoTip:find("no trip to another zone", 1, true) ~= nil, "Low-level quests")
        for _, k in ipairs(N.Kinds()) do t:ok(type(N.KindTip(k.def)) == "string", k.key .. " has a tip") end
        local tip
        for _, it in ipairs(ns.menu.KindItems()) do if it.kind == "lowQuests" then tip = it.ctrlTip and it.ctrlTip(true) or { it.tip } end end
        t:eq(tip and tip[#tip], low.autoTip, "in the menu")
    end)
    with(FM, "On", function() return false end, function() t:eq(N.KindTip(low), low.tip, "without Auto: as ever") end)
end)

ns:Register("test", "auto: a hand-in whose item is in the bank keeps its bank step, wherever that bank is", function(t)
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
        t:ok(on["10:bank"] and on["10:done"], "handed in where Auto works: both, though the bank is in another zone")
        t:ok(on["11:bank"] and on["11:done"] and on["11:done"].optional, "all that's left is in the bank: as a finished one elsewhere, when you pass")
        t:ok(not (on["12:bank"] or on["12:1"] or on["12:done"]), "one with work left elsewhere: none of it")
        t:eq(FM.left[1458], nil, "a bank step is nothing left to do in the bank's zone")
    end)
end)

ns:Register("test", "auto: Flow Quest Log: parked with its reason, safe to drop, a finished one never", function(t)
    local QR = ns.questReview
    local word, why = QR.Verdict({ level = 36, myLevel = 37, modeWhy = "parked: Auto is on Arathi Highlands" })
    t:eq(word, "later", "parked"); t:eq(why, "parked: Auto is on Arathi Highlands", "why")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, chainAfter = true, modeWhy = "nothing needs it", modeDrop = true })), "drop", "safe to drop")
    t:eq((QR.Verdict({ level = 20, myLevel = 37 })), "drop", "far below you, on its own")
    t:eq((QR.Verdict({ level = 20, myLevel = 37, took = true, modeWhy = "parked: low-level" })), "later", "not when your Low-level quests tick made Flow take it")
    t:eq((QR.Verdict({ level = 27, myLevel = 37, complete = true, modeWhy = "handed in", modeDrop = true })), "later", "finished: never")
    t:eq((QR.Verdict({ level = 40, myLevel = 37, heldAt = 39, heldWhy = "level", modeWhy = "parked" })), "later", "held for its level")
    t:ok(select(2, QR.Verdict({ level = 40, myLevel = 37, heldAt = 39, heldWhy = "level", modeWhy = "parked" })):find("39", 1, true), "and that's what it says")
end)

-- As the menu draws its rows again after a click: each brought up to date, then those that show. -> text by kind
local function drawn(items)
    for _, it in ipairs(items) do if it.refresh then it.refresh(it) end end
    local m = { rows = {}, n = 0, seen = {} }
    for _, it in ipairs(ns.menu.Here(items)) do
        m.n = m.n + 1
        if it.autoRow then m.auto = it elseif it.whoPicks then m.line = it elseif it.autoTick then m.tick = it elseif it.autoOff then m.off = it elseif it.untick then m.untick = it
        elseif it.zoneRow then m.rows[#m.rows + 1] = it; m[it.text:match("Arathi") or it.text:match("Strangle") or "?"] = it
        elseif it.text and it.text:find("^Select") then m.select = (m.select or 0) + 1
        elseif it.text and it.text:find("^Quest in") then m.here = it end
        if it.text then m.twice = m.twice or (m.seen[it.text] and it.text); m.seen[it.text] = true end
    end
    return m
end
local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:Register("test", "click: auto: one of the three orders in the Flow menu, and the Router's line opens its menu", function(t)
    lead(function(s, said, nav)
        local function rows()
            local out, lit = {}, {}
            for _, it in ipairs(ns.menu.OrderItems()) do
                local key = it.focusMode and "auto" or it.plan and "custom" or it.radio and not it.minor and plain(it.text) == "Shortest path" and "distance"
                if key then out[key] = it; if it.checked then lit[#lit + 1] = key end end
            end
            return out, table.concat(lit, " ")
        end
        local o, lit = rows()
        t:ok(lit == "auto" and RM.Order() == "auto" and ns.xpValue:Mode() == "auto", "Auto alone is lit: " .. lit)
        t:eq(plain(o.auto.text), "Auto", "by its name")
        t:ok(o.auto.text:find(ns.theme:ModeColor("auto").hex, 1, true), "in its colour")
        t:eq(ns.theme.route.hex, ns.theme:ModeColor("auto").hex, "the route's colour too")
        t:ok(RM.LeadText(RM.Lead()):find(ns.theme:ModeColor("auto").hex, 1, true), "and where its name stands")
        t:eq((ns.xpValue:Objective()), ns.nav:Includes("lowQuests") and "distance" or "auto", "quests are weighed by XP and level")
        t:ok(#o.auto.tipLines >= 2 and o.auto.tipLines[2] == FM.TIP, "says what it does")
        t:runs("a click on the one that's lit", o.auto.func)
        t:ok(s.on == true and #said == 0, "changes nothing")
        t:runs("a click on Shortest path", o.distance.func)
        t:eq(s.on, nil, "Auto is off")
        t:eq(said[#said], "Auto is off, and your own zones are back. Your route goes by Shortest now.", "said in one line")
        t:eq(#said, 1, "once")
        o, lit = rows()
        t:ok(lit == "distance" and nav.sorter == "distance" and ns.nav.ZonesSel()[1413], "Shortest alone is lit, your zones count")
        t:eq(ns.theme.route.hex, ns.theme:ModeColor("distance").hex, "blue")
        -- Just ticked, its zone not chosen yet: lit at once, and another order ends it then too.
        t:runs("a click on Auto", o.auto.func)
        o, lit = rows()
        t:ok(s.on and not FM.On() and lit == "auto", "lit while it still chooses its zone: " .. lit)
        t:ok(nav.sorter == "distance" and nav.baseSorter == "distance", "your own order is never written over")
        said[1], said[2], said[3] = nil, nil, nil
        t:runs("Shortest path", o.distance.func)
        t:ok(s.on == nil and #said == 1, "off again: " .. tostring(said[1]))
        -- With a custom route of yours waiting behind it.
        nav.sorter, nav.focus = "custom", { { key = "test:step", title = "A test" } }
        o, lit = rows()
        t:eq(lit, "custom", "a custom route: lit alone")
        o.auto.func()
        s.zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 9 } }
        FM.Changed("a test")
        o, lit = rows()
        t:ok(lit == "auto" and not o.custom.disabled, "Auto leads, and the custom route waits: it can be chosen")
        t:eq(plain(o.custom.text), "Edit custom route", "by the words it always has")
        local opened = 0
        with(ns.planView, "Show", function() opened = opened + 1 end, function() o.custom.func() end)
        t:ok(opened == 1 and s.on and RM.Order() == "auto", "a click opens Flow Planner, and changes nothing")
        t:ok(ns.planView.Waits(), "where \"Use my custom route\" stands")
        RM.Choose("custom")
        t:ok(s.on == nil and ns.xpValue:Mode() == "custom" and #nav.focus == 1, "chosen: it leads")
        nav.sorter, nav.focus = "distance", {}
        RM.Choose("auto")
        s.zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 9 } }
        FM.Changed("a test")
        RM.Choose("custom"); RM.Choose("nonsense")
        t:ok(s.on and FM.On(), "no custom route to go to, or no such order: Auto goes on")
        opened = nil
        with(ns.menu, "Open", function(_, items) opened = items end, function()
            local cover = RM.Cover(UIParent, UIParent)
            t:ok(pcall(cover:GetScript("OnClick"), cover), "a click on the line")
            cover:Hide()
        end)
        t:ok(opened and #opened >= 4, "its menu")
        for _, it in ipairs(opened or {}) do
            if it.skipZone == 1417 then t:runs("skip this zone", it.func) end
        end
        t:ok(s.skip and s.skip[1417], "skipped")
        t:ok(#FM.Tip() >= 3, "a tooltip")
    end)
end)

ns:Register("test", "click: auto: the Flow Router's three buttons: one lit, and each goes to its order", function(t)
    local f = _G.FlowMapRoute
    if not (f and f.sorts) then t:ok(true, "(Flow Router not built yet)") return end
    local by = {}
    for _, b in ipairs(f.sorts) do by[b.mode] = b end
    lead(function(s) with(ns.mapOverlay, "Redraw", function() end, function()
        t:runs("a click on Shortest", by.distance:GetScript("OnClick"), by.distance)
        t:ok(s.on == nil and ns.xpValue:Mode() == "distance", "Auto is off")
        t:runs("a click on Auto", by.auto:GetScript("OnClick"), by.auto)
        t:ok(s.on == true and RM.Order() == "auto", "and on")
        t:runs("its tooltip", by.auto:GetScript("OnEnter"), by.auto)
        GameTooltip:Hide()
    end) end)
    t:ok(by.auto:GetRight() == nil or by.auto:GetRight() + by.auto.label:GetStringWidth() <= by.distance:GetLeft() + 2, "Auto's word ends before the next button")
    t:ok(by.distance:GetRight() == nil or by.distance:GetRight() + by.distance.label:GetStringWidth() <= by.custom:GetLeft() + 2, "and Shortest's")
end)

ns:Register("test", "auto: who had Most XP has Shortest, hears it once, and never finds Auto on (26.53.228)", function(t)
    local X = ns.xpValue
    local saved = { nav = { sorter = "xp", baseSorter = "xp", only = { sorter = "xp", lines = {} } } }
    t:ok(X.Carry(saved), "changed")
    t:ok(saved.nav.sorter == "distance" and saved.nav.baseSorter == "distance" and saved.nav.only.sorter == "distance", "Shortest, and behind Only this quest too")
    t:ok(saved.nav.mostXpGone and saved.focusMode == nil, "to be said; nothing ticked")
    t:eq(X.Carry(saved), false, "once")
    saved = { nav = { sorter = "custom", baseSorter = "xp" } }
    X.Carry(saved)
    t:ok(saved.nav.sorter == "custom" and saved.nav.baseSorter == "distance", "a custom route stays, with Shortest after it")
    saved = { nav = { sorter = "distance" } }
    t:ok(not X.Carry(saved) and not saved.nav.mostXpGone, "who had Shortest hears nothing")
    lead(function(s, said, nav)
        with(nav, "mostXpGone", true, function()
            t:ok(not X.SayGone() and #said == 0 and nav.mostXpGone, "a character with Auto on: nothing changed, nothing said")
            s.on = nil
            t:ok(X.SayGone() and #said == 1 and said[1]:find("/flow auto on", 1, true), "one without: said, with the way to Auto")
            t:ok(not X.SayGone() and #said == 1, "once")
            t:eq(s.on, nil, "and Auto isn't turned on")
        end)
        said[1] = nil
        ns.commands.nav("xp")
        t:ok(#said == 1 and said[1] == X.GONE and s.on == nil and nav.sorter == "distance", "/flow nav xp says it, and changes nothing")
    end)
end)

ns:Register("test", "auto: /flow auto and its older name do the same", function(t)
    t:eq(ns.commands.auto, ns.commands.focusmode, "one command")
    lead(function(s)
        ns.commands.auto("off")
        t:eq(s.on, nil, "off")
        ns.commands.auto("on")
        t:eq(s.on, true, "on")
        ns.commands.focusmode("off")
        t:eq(s.on, nil, "off by the older name")
        ns.commands.nav("sort auto")
        t:ok(s.on and ns.db.nav.sorter == "distance", "/flow nav sort auto: on")
    end)
end)

ns:Register("test", "fall back: auto: an error in it gives your own route and zones back", function(t)
    local FB = ns.fallBack
    lead(function(s, said, nav)
        local def = ns:Get("routeMode", "focus")
        local steps, told = { { key = "1:1" } }, nil
        with(FB, "say", function(w) told = w end, function() with(FM, "Filter", function() error("broken on purpose") end, function()
            FB.OnPurpose(function()
                t:eq(def.filter(steps), steps, "the cut breaks once: every step stays")
                t:ok(FM.On() and not told, "and Auto goes on")
            end)
        end) end)
        with(FB, "say", function(w) told = w end, function() FB.OnPurpose(FB.Fail, "auto", "broken on purpose") end)
        t:ok(not FM.On() and RM.On() == nil, "too often: it doesn't lead")
        t:ok(ns.nav.ZonesSel()[1413] and ns.nav.ZoneTicked(1413) and not ns.nav.ZonesSel()[1417], "your zones count, and are the ones ticked")
        t:eq(ns.xpValue:Mode(), "distance", "your order")
        t:ok(tostring(told):find("your own route and zones are back", 1, true), "said: " .. tostring(told))
        t:ok(s.on == true and tostring(FM.Waits()):find("until a /reload", 1, true), "still ticked: a /reload tries again")
        t:ok(nav.zonesOn[1413] and not nav.zonesOn[1417], "nothing of yours was written")
        FM.Toggle()
        t:eq(s.on, nil, "and it can be turned off")
    end)
end)

ns:Register("test", "auto: the row stands first under Order in the Flow menu, and the diagnostics never error", function(t)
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
-- Who picks the zones: Auto, or only the ones you tick: one tick at the top (26.53.310)
-------------------------------------------------------------------------------
local NAMES = { [1417] = "Arathi Highlands", [1434] = "Stranglethorn Vale", [1418] = "Badlands" }
-- fn(items, state, said, nav, menu): the Zones menu of an Auto that's on Arathi, two zones in the list. menu.up: is it open?
local function zonesMenu(fn)
    lead(function(s, said, nav)
        local N, W, menu = ns.nav, ns.whereNext, { up = true }
        local function row(name) return { name = name, quests = 5, take = 4, xp = 9000, min = 36, max = 40, class = 0, kinds = {} } end
        local where = { [1417] = row(NAMES[1417]), [1434] = row(NAMES[1434]) }
        with(W, "ByZone", function() return where end, function() with(W, "byUi", where, function() with(W, "EveryByZone", function() return {} end, function()
        with(N, "zoneSummary", {}, function() with(ns.zoneRewards, "Look", function() return false end, function() with(N, "PlayerPos", function() return nil end, function()
        with(FM, "Here", function() return 1417 end, function() with(ns.menu, "IsUp", function() return menu.up end, function()
        with(N, "ZoneNameOf", function(z) return NAMES[z] or tostring(z) end, function()
            fn(N.ZoneMenuItems(), s, said, nav, menu)
        end) end) end) end) end) end) end) end) end)
    end)
end
-- Who the tick at the top says it is: "auto", "mine"; "" when it isn't there.
local function who(m) return m.tick and (m.tick.checked and "auto" or "mine") or "" end

ns:Register("test", "click: auto: Let Auto manage zones: a click on a dimmed zone takes it off, and your ticks are there again each time", function(t)
    zonesMenu(function(items, s, _, nav)
        local m = drawn(items)
        t:eq(who(m), "auto", "none ticked: Auto manages them")
        t:ok(ns.menu.Here(items)[1] == m.tick and ns.menu.Here(items)[2] == m.Arathi, "one row at the top, then the zones")
        t:ok(#m.tick.tipLines >= 4 and m.tick.tipLines[4]:find("Turn Auto off", 1, true), "its tip says where Auto itself is turned off")
        m.Strangle.func()
        m = drawn(items)
        t:ok(who(m) == "mine" and m.Strangle.checked and not m.Strangle.dim, "a click on a dimmed zone: yours, that one ticked")
        m.tick.func()
        m = drawn(items)
        t:ok(who(m) == "auto" and not m.Strangle.checked and m.Strangle.dim and s.pin == nil, "ticked again: none of yours shows")
        t:ok(m.Arathi.tip:find("Stranglethorn Vale as before", 1, true), "a zone's tip names what comes with it: " .. tostring(m.Arathi.tip))
        t:ok(s.on and s.kept and s.kept[1434], "Auto is on, and your tick is kept")
        m.tick.func()
        m = drawn(items)
        t:ok(who(m) == "mine" and m.Strangle.checked and not m.Arathi.checked and s.kept == nil, "yours again: the same tick")
        -- A dimmed zone clicked with ticks kept: those and this one. One of those: it's ticked, not taken off.
        m.tick.func()
        drawn(items).Arathi.func()
        t:ok(s.pin[1434] and s.pin[1417], "the kept one and the one clicked")
        m.tick.func()
        drawn(items).Arathi.func()
        t:ok(s.pin[1434] and s.pin[1417], "clicked while it's among the kept: ticked")
        -- Kept, and skipped or done since: not ticked again.
        m.tick.func()
        s.skip = { [1434] = "Stranglethorn Vale" }
        m.tick.func()
        t:ok(s.pin and s.pin[1417] and not s.pin[1434], "one you said no to since stays away")
        t:ok(nav.zonesOn[1413] and next(nav.zonesOn, 1413) == nil, "your zones without Auto are as they were")
        FM.Stop()
        m = drawn(items)
        t:ok(who(m) == "" and m.select == 2 and not m.Strangle.dim and not m.Arathi.dim, "Auto off: the menu as it was")
        FM.Start()
        t:ok(who(drawn(items)) == "auto" and s.kept == nil, "on again: Auto manages them")
    end)
end)

ns:Register("test", "click: auto: Let Auto manage zones taken off with none ticked: it asks for one, the route goes on, and a closed menu ticks it again", function(t)
    zonesMenu(function(items, s, said, _, menu)
        local m = drawn(items)
        m.tick.func()
        m = drawn(items)
        t:eq(who(m), "mine", "taken off, with nothing ticked")
        t:eq(plain(m.line and m.line.text), "Tick a zone (Arathi Highlands goes on until you do)", "it says what to do")
        t:ok(not m.Strangle.dim and not m.Strangle.checked, "the zones are to be ticked")
        t:ok(FM.Names() == "Arathi Highlands" and ns.nav.ZonesSel()[1417] and FM.On(), "the route is as it was")
        m.Strangle.func()
        m = drawn(items)
        t:ok(m.Strangle.checked and not plain(m.line and m.line.text or ""):find("Tick a zone", 1, true), "one ticked: no longer asked")
        m.Strangle.func()
        m = drawn(items)
        t:ok(who(m) == "mine" and plain(m.line.text):find("^Tick a zone"), "your last one unticked in the menu: asked again, so you can tick another")
        menu.up = false
        t:eq(FM.Mine(), true, "closed just now: a click a moment later still counts")
        FM.asking = GetTime() - FM.PICK_SECS - 1
        t:eq(who(drawn(items)), "auto", "closed with none ticked: ticked again")
        t:ok(not said.choose, "nothing was chosen anew for it")
        -- The same from chat: no menu that waits for a tick.
        ns.commands.zones("on strangle")
        t:ok(s.pin and s.pin[1434] and said[#said]:find("^Only the zones you tick: "), "/flow zones on: " .. tostring(said[#said]))
        ns.commands.zones("off strangle")
        t:ok(not FM.Mine() and said[#said]:find("^Auto manages zones: "), "/flow zones off, the last one: " .. tostring(said[#said]))
        ns.commands.zones("on strangle"); ns.commands.zones("none")
        t:ok(not FM.Mine() and s.kept and s.kept[1434], "/flow zones none: Auto manages them, and the tick is kept")
        local lines = table.concat(ns.nav.ZoneLines(), "\n")
        t:ok(lines:find("^Auto manages zones: ") and not lines:find("[x] Str", 1, true), "/flow zones: " .. lines:sub(1, 90))
    end)
end)

ns:Register("test", "auto: who picks: a zone that runs out or is skipped, the zone you're in only, and ticks saved before", function(t)
    zonesMenu(function(items, s, said)
        s.pin = { [1417] = NAMES[1417], [1434] = NAMES[1434] }
        t:eq(who(drawn(items)), "mine", "ticks there from before this version: yours")
        FM.Leave(1434, "Stranglethorn Vale is done for now", "a zone done")
        t:eq(who(drawn(items)), "mine", "one done: the other is still yours")
        FM.Leave(1417, "Arathi Highlands is done for now", "a zone done")
        t:ok(who(drawn(items)) == "auto" and said.choose, "the last one: Auto manages them again")
        s.pin = 1434
        t:eq(who(drawn(items)), "mine", "one zone's number, from long ago: yours")
        s.pin = nil
        t:eq(who(drawn(items)), "auto", "none saved: Auto's")
        s.pin = { [1417] = NAMES[1417] }
        FM.Skip(1417)
        t:eq(who(drawn(items)), "auto", "your only zone skipped: Auto picks another")
        s.pin, s.skip, s.kept = nil, nil, { [1434] = NAMES[1434] }
        ns.routeMode.AskZoned("setZones", { [1417] = true })
        t:ok(who(drawn(items)) == "mine" and s.pin[1417] and not s.pin[1434] and s.kept == nil, "Current zone only: that one and no other")
    end)
end)

ns:Register("test", "click: auto: Every zone, by continent is dimmed too while Auto manages zones, and its click is the same", function(t)
    zonesMenu(function(items, s)
        local N, list = ns.nav, {}
        local rows = { { zone = 1417, name = NAMES[1417], quests = 3, cont = 0 }, { zone = 1418, name = NAMES[1418], quests = 1, cont = 0 } }
        for _, it in ipairs(N.EveryZoneItems(rows, 0, N.ZoneTicked, nil)) do if it.every then list[it.every] = it end end
        t:ok(list[1418] and list[1418].dim and not list[1418].checked and not list[1417].dim, "dimmed, but for the one it's on")
        t:ok(list[1418].tip:find("1 quest you haven't done. Auto manages zones now. Click: ", 1, true), list[1418].tip)
        list[1418].func()
        list[1418].refresh(list[1418])
        t:ok(list[1418].checked and not list[1418].dim and s.pin[1418] and who(drawn(items)) == "mine", "a click: yours, with it ticked")
    end)
end)

ns:Register("test", "auto: Flow Planner says who picks the zones, and its Undo gives Auto its zones back", function(t)
    zonesMenu(function(items, s, _, _, menu)
        local FP, back = ns.flowPlan, nil
        menu.up = false
        s.kept = { [1418] = NAMES[1418] }
        with(ns.planMoves, "Note", function(_, fn) back = fn end, function() FP.SetZone(1434, true, NAMES[1434]) end)
        t:ok(s.pin and s.pin[1434] and s.pin[1418], "ticked there: with the kept one")
        t:eq(ns.routeMode.AskZoned("flowPicks"), false, "yours")
        back()
        t:ok(who(drawn(items)) == "auto" and s.kept and s.kept[1418] and not s.kept[1434], "undone: Auto manages them, and what was kept is")
        local head
        for _, l in ipairs(ns.planView.Wishes({ kinds = {}, quests = {}, dungeons = {}, zoneHead = "Zones: Auto manages them", zoneTip = FM.ZoneTip,
            zones = { { zone = 1434, name = NAMES[1434], words = "4", names = "x" } } })) do
            if l.head and l.head:find("^Zones") then head = l.head end
            if l.zone then t:ok(l.tip[3]:find("^Auto manages zones now"), "a zone's tip: " .. l.tip[3]) end
        end
        t:eq(head, "Zones: Auto manages them", "over its zones")
    end)
end)

ns:Register("test", "menu: a list Auto can manage: one tick, its rows dimmed but the one it's on; any list's", function(t)
    local M, leads, on = ns.menu, true, true
    local part = { what = "test lists", shows = function() return leads end, on = function() return on end, set = function(v) on = v end,
        now = function(id) return id == 2 end, tip = function() return { "a tip" } end }
    local it = M.AutoTick(part)
    t:ok(plain(it.text) == "Let Auto manage test lists" and it.checked and it.stay and not it.gone and it.tipLines[1] == "a tip", "ticked, and the menu stays at a click")
    t:ok(M.AutoDim(part, 1) == true and M.AutoDim(part, 2) == nil, "dimmed, but for the one it's on")
    t:runs("a click", it.func)
    it.refresh(it)
    t:ok(on == false and not it.checked and M.AutoDim(part, 1) == nil, "off: nothing dimmed")
    it.func()
    t:eq(on, true, "and on again")
    leads = false
    it.refresh(it)
    t:ok(it.gone and M.AutoDim(part, 1) == nil, "Auto doesn't lead: not there, nothing dimmed")
end)

ns:Register("test", "menu: a dimmed row is grey all through, and takes a click", function(t)
    local clicked
    local items = { { text = "|cffffd200Zone|r - |cffffd100suggested|r", dim = true, stay = true, func = function() clicked = true end } }
    if ns.menu:Open(items) == false then return end   -- (menus don't open in a fight, if they chose that)
    local words
    for _, r in ipairs(ns.menu._Rows and ns.menu._Rows() or {}) do if r.item == items[1] then words = r.text:GetText() end end
    ns.menu.Click(items[1])
    ns.menu:Close()
    if words then t:eq(words, "|cff777777Zone - suggested|r", "one grey") end
    t:ok(clicked, "a click runs")
end)

-------------------------------------------------------------------------------
-- Several zones of yours, one at a time (26.53.216)
-------------------------------------------------------------------------------
ns:Register("test", "auto: your zones in order: where you are, the one being worked, then the lowest level, the most quests on a tie", function(t)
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

ns:Register("test", "auto: Flow sends you out of the zone you're in only for a clear gain", function(t)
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

ns:Register("test", "auto: your ticks add and remove one zone each, your own zones aren't touched, and the route moves once", function(t)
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

ns:Register("test", "auto: choosing among your zones: the same one stays without a word, a new one is said with why", function(t)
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

ns:Register("test", "auto: a zone with nothing left for you unticks itself, and comes back into the offer", function(t)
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

ns:Register("test", "click: auto: the Zones menu: its tick on top takes every tick away and gives yours back; zones ticked in it limit it", function(t)
    lead(function(s, _, nav) at(ARATHI, function()
        local N, W = ns.nav, ns.whereNext
        local where = { [ARATHI] = { name = "Arathi Highlands", quests = 5, take = 4, xp = 9000, min = 36, max = 40, class = 0, kinds = {} }, [VALE] = { name = "Stranglethorn Vale", quests = 9, take = 8, xp = 30000, min = 38, max = 43, class = 0, kinds = {} } }
        with(W, "ByZone", function() return where end, function() with(W, "byUi", where, function() with(W, "EveryByZone", function() return {} end, function()
        with(N, "zoneSummary", {}, function() with(ns.zoneRewards, "Look", function() return false end, function() with(N, "PlayerPos", function() return nil end, function()
            -- Off, with a zone of your own ticked.
            s.on, s.zones, nav.zonesOn = nil, {}, { [VALE] = true }
            local items = N.ZoneMenuItems()
            local m = drawn(items)
            t:ok(items[1] == m.auto and plain(m.auto.text) == "Auto: Flow plans your route" and not m.auto.checked, "Auto's switch is the first row")
            t:ok(m.auto.text:find(ns.theme:ModeColor("auto").hex, 1, true), "in its colour")
            t:ok(not m.line and not m.tick and not m.off and m.select == 2, "off: nothing more about Auto; Select all and Select no zones")
            t:ok(m.Strangle.checked and not m.Arathi.checked and not m.Strangle.dim and not m.Arathi.dim, "your own tick, nothing dimmed")
            t:ok(m.auto.tipLines[2] == FM.VS and FM.VS:find("Shortest goes by distance", 1, true), "its tip says how it differs from Shortest")
            t:eq(ns.menu.SectionState(items), "1 of 2", "the folded row counts them")
            -- On: in the same open menu.
            t:runs("a click on it", m.auto.func)
            m = drawn(items)
            t:ok(s.on and not FM.On() and m.tick and m.tick.checked and not m.auto, "on at once: one row at the top, the tick for the zones")
            t:eq(plain(m.tick.text), "Let Auto manage zones", "its words")
            t:ok(ns.menu.Here(items)[1] == m.tick and m.off and plain(m.off.text) == "Turn Auto off", "the way out of Auto is a row of its own")
            t:ok(not m.Strangle.checked and not m.Arathi.checked, "no zone shows a tick, before it has chosen one too")
            t:eq(plain(m.line and m.line.text), "Choosing one...", "the line under them")
            s.zones = { { zone = ARATHI, name = "Arathi Highlands", why = "made up", now = 9 } }
            FM.Changed("a test")
            m = drawn(items)
            t:ok(m.line == nil and FM.PickLine() == "Auto manages zones: Arathi Highlands now", "chosen: its own row says it, so no line; the chat's words: " .. FM.PickLine())
            t:ok(not m.select and not m.untick and not m.here, "nothing about your own ticks")
            t:ok(m.Strangle.dim and not m.Arathi.dim, "the zones are dimmed, not the one it's on")
            t:ok(m.Strangle.tip:find("^Auto manages zones now%. Click: only the zones you tick, with this one ticked%.$"), "what a click does: " .. tostring(m.Strangle.tip))
            t:eq(ns.menu.SectionState(items), "Auto", "the folded row says it too")
            t:ok(m.Arathi.text:find(N.NOW_SIGN, 1, true) == 1 and not m.Arathi.checked, "the zone of now has its sign, not a tick")
            t:ok(m.Arathi.text:find("4 to pick up", 1, true), "its count stays: " .. m.Arathi.text)
            t:ok(table.concat(m.Arathi.tipLines, "\n"):find("on this zone now", 1, true), "and its tooltip says it")
            t:eq(m.twice, nil, "no two rows say the same")
            t:eq(drawn(N.ZoneMenuItems()).rows[1].text, m.Arathi.text, "opened afresh: that zone first")
            -- A zone clicked limits it.
            t:runs("a click on a zone", m.Strangle.func)
            m = drawn(items)
            t:ok(m.Strangle.checked and s.on and FM.On() and m.off and not m.auto, "ticked, and Auto stays on")
            t:eq(ns.menu.SectionState(items), "1 of 2", "the folded row counts yours")
            t:ok(not m.tick.checked and not m.Strangle.dim and not m.Arathi.dim, "the top tick is off, and no zone is dimmed")
            t:ok(plain(m.line.text):find("^It starts "), "the line: " .. m.line.text)
            t:runs("a click on another", m.Arathi.func)
            m = drawn(items)
            t:ok(m.Arathi.checked and m.Strangle.checked, "both ticked")
            t:ok(m.line == nil and FM.PickLine() == "Only the zones you tick: Arathi Highlands now", "nothing more to say: " .. FM.PickLine())
            t:eq(m.twice, nil, "no two rows say the same")
            t:runs("a second click", m.Strangle.func)
            t:ok(s.pin[ARATHI] and not s.pin[VALE], "only that one is unticked")
            t:runs("the top tick again", m.tick.func)
            m = drawn(items)
            t:ok(s.pin == nil and m.tick.checked and s.on and not m.Arathi.checked and m.Strangle.dim, "none ticked, Auto goes on")
            t:ok(nav.zonesOn[VALE] and next(nav.zonesOn, VALE) == nil, "the zones you ticked before: as they were")
            -- Its own menu has the same list.
            for _, it in ipairs(FM.ZoneItems()) do if it.zoneRow and it.text:find("Strangle") then t:runs("a click there", it.func) end end
            t:ok(N.ZoneTicked(VALE) and drawn(items).Strangle.checked, "ticked there, and seen in the Zones menu")
            ns.commands.zones("none")
            t:eq(s.pin, nil, "/flow zones none: Auto manages them")
            -- Something else leads: unticked, with what it waits for; a click makes it lead again.
            s.custom, nav.sorter, nav.focus = true, "custom", { { key = "test:step", title = "A test" } }
            m = drawn(items)
            t:ok(m.auto and not m.auto.checked and not m.tick and m.line.text:find("waits for your custom route", 1, true) and m.Strangle.checked, "your custom route leads: your own ticks, and the line says what Auto waits for")
            m.auto.func()
            t:ok(drawn(items).tick.checked and FM.On(), "a click: Auto leads again")
            nav.sorter, nav.focus = "distance", {}
            -- Off: your own ticks exactly as they were.
            t:runs("Turn Auto off", drawn(items).off.func)
            m = drawn(items)
            t:ok(s.on == nil and m.auto and not m.auto.checked and not m.tick and not m.off and not m.line and m.select == 2, "off again")
            t:ok(m.Strangle.checked and not m.Arathi.checked and next(nav.zonesOn, VALE) == nil, "your own tick is back")
            t:ok(not m.Arathi.text:find(N.NOW_SIGN, 1, true), "no zone of now")
            local pick = N.zonePick
            t:ok(pcall(m.Arathi.func) and nav.zonesOn[ARATHI] and nav.zonesOn[VALE], "and a click ticks a zone of your own")
            N.zonePick = pick
        end) end) end) end) end) end)
    end) end)
end)

ns:Register("test", "auto: the cut counts the quests that wait for their zone's turn", function(t)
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
