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
    t:eq(names((FK.Pick({ zone("A"), zone("B", { yards = 30000 }) }, { full = 2500, pin = "B" }))), "B", "pinned")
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
    local here, away, n = FK.Split(goals, "hills", same, ns.planStops.QuestOf, near)
    t:eq(n, 1, "one quest holds")
    t:ok(here and here["1:1"] and not here["bank:x"], "the quest, not the bank")
    t:ok(away["2:1"] and away["vendor:x"] and away["cross:1"], "all of these wait")
    t:ok(not (away["train:class"] or away["3:1"] or away["bank:x"]), "what your level opened, what's beside you and what's here don't")
    t:eq(FK.Split({ step("1:1", "hills", { optional = true }), step("2:1", "arathi") }, "hills", same, ns.planStops.QuestOf, near), nil, "an optional one doesn't hold")
    t:eq(FK.Split({ step("1:1", "hills", { deps = { "2:1" } }), step("2:1", "arathi") }, "hills", same, ns.planStops.QuestOf, near), nil, "nor one that waits for a step elsewhere")
    t:eq(FK.Split(goals, nil, same, ns.planStops.QuestOf, near), nil, "nowhere known")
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
local MODS = { "all", "how", "aside", "left", "kept", "of", "gen", "area", "split", "none", "wants", "choosing", "nothing", "noData", "ranked", "lookedAt", "loadedAt", "lookedLevel" }
local function lead(fn)
    local N, nav = ns.nav, ns.db.nav
    local was, mods, said = {}, {}, {}
    local db, plan, prof, pick = ns.db.focusMode, ns.db.plan, ns.db.prof and ns.db.prof.focus, N.selection
    for _, k in ipairs(KEPT) do was[k] = nav[k] end
    for _, k in ipairs(MODS) do mods[k] = FM[k] end
    ns.db.focusMode = { on = true, n = 1, zones = { { zone = 1417, name = "Arathi Highlands", why = "made up", now = 9 } } }
    ns.db.plan = { want = { clean = true, new = "plan", zones = {}, quests = {}, runs = {} } }
    if ns.db.prof then ns.db.prof.focus = nil end
    nav.zonesOn, nav.sorter, nav.baseSorter, nav.focus, nav.selectedKey, nav.zonesFirst, nav.hidden = { [1413] = true }, "distance", "distance", {}, nil, false, {}
    N.selection, FM.testing, FM.noData, FM.wants, FM.choosing, FM.all = nil, true, nil, nil, nil, nil
    FM.how, FM.aside, FM.left, FM.area, FM.split, FM.none = {}, {}, {}, nil, nil, {}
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

ns:Register("test", "focus: skip, pin and turning it off", function(t)
    lead(function(s, said, nav)
        FM.Skip(1417)
        t:eq(s.skip[1417], "Arathi Highlands", "not again")
        t:ok(said.choose and said.choose[2] == 1417, "the next is looked for")
        FM.Pin(1434, "Stranglethorn Vale")
        t:eq(FM.Names(), "Stranglethorn Vale", "the one you said")
        t:eq(s.pin, 1434, "until it's done")
        FM.Pin(1417, "Arathi Highlands")
        t:eq(s.skip[1417], nil, "picked by hand: no longer skipped")
        s.stuck = { [1417] = { level = FM.Level() }, [1434] = { level = FM.Level() - 1 } }
        t:eq(FM.Skips()[1417], "stuck", "nothing could be done there: not again at this level")
        t:eq(FM.Skips()[1434], nil, "a level later it may")
        FM.Leave(1417, "Arathi Highlands is done for now", "done")
        t:eq(s.pin, nil, "the pin ends with the zone")
        local n = s.n
        FM.Stop()
        t:eq(FM.On(), false, "off")
        t:ok(s.n > n, "a choice of yours")
        t:eq(nav.zonesOn[1413], true, "your zones")
    end)
end)

ns:Register("test", "focus: the last you asked for leads: your custom route, professions mode, Flow Plan", function(t)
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
        with(ns:Get("routeMode", "plan"), "on", function() return true end, function()
            t:eq(select(2, RM.On()), "plan", "Flow Plan leads")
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
