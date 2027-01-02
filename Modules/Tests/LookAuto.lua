-------------------------------------------------------------------------------
-- Flow - Tests/LookAuto.lua
-- Flow Look's Auto (26.53.304): a step's mobs come and go with it, what's yours stays, an eye turned off stays off, and the macro
-- is only asked for when something changed; a fight, a dungeon, a /reload, switching it on and off in each place.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local function nop() end
-- (Made-up quests nobody has: 900101 and up.)
local function kill(n, name, more)
    return { key = (900100 + n) .. ":1", kind = "kill", text = "Kill " .. name, droppers = { { id = 900100 + n, name = name, rank = 0, spots = 40 }, more } }
end
local function giver(n, name) return { key = "pickup:" .. (900100 + n), npcs = { name }, text = "Accept from " .. name } end

-- Flow Look with these saved settings on a made-up route, nothing of the game touched. w: { here = the steps the tracker shows
-- where you are (the first one leads), done = { [quest] = true }, applied = how often the macro was asked for, said = chat lines }
local function look(d, here, fn)
    local L, E, N = ns.look, ns.lookEye, ns.nav
    d.names = d.names or {}
    d.eyedSince, d.key = true, d.key or "F12"
    local w = { here = here, done = {}, applied = 0, said = 0, plan = {}, at = { cont = 1, wx = 0, wy = 0 } }
    function w.Show(list)   -- (the route made anew)
        w.here, N.plan = list, {}
        for i, g in ipairs(list) do N.plan[i] = { goal = g } end
    end
    withAll({ { ns.db, "look", d }, { L, "SafeApply", function() w.applied = w.applied + 1 end }, { L, "Rescan", nop }, { L, "RefillNames", nop },
        { L, "Host", nop }, { L, "WorldButton", nop }, { L, "StepNow", nop }, { L, "KeyNow", function(x) return L.KeyShown(x or d, nil) end },
        { E, "All", function() return E.AreaSpecs(w.here) end }, { E, "events", {} }, { E, "goneAt", {} }, { E, "saidKey", false }, { E, "near", false },
        { E, "autoRun", { loaded = -100 } }, { E, "offGone", {} },
        { E, "game", { inLog = function() return true end, completed = function() return false end, has = function() return false end,
            finished = function(q) return w.done[q] == true end, onRoute = function() return true end } },
        { N, "plan", {} }, { N, "Goals", function() return w.here end }, { N, "Busy", function() return false end }, { N, "PlayerPos", function() return w.at end },
        { ns.routeTracker, "AreaNow", function() return w.here end }, { ns.routeTracker, "Refresh", nop }, { ns.infoBar, "Tick", nop },
        { ns, "Print", function() w.said = w.said + 1 end } }, function()
        w.Show(here)
        fn(d, w)
    end)
end
local function names() return ns.lookEye.Join((ns.look.Names())) end
-- A few seconds of Auto's tick from t0, as the game's clock would do it. -> what the last said
local function run(t0, secs, fight)
    local did
    for s = 0, secs do did = ns.lookEye.AutoTick(t0 + s, fight or false) end
    return did
end

ns:Register("test", "look auto: a step's mobs come and go with it, and what you set stays, first", function(t)
    local E, L = ns.lookEye, ns.look
    local panther, raptor, scout = kill(1, "Panther"), kill(2, "Raptor"), kill(3, "Scout")
    look({ names = { "Bob" } }, { panther }, function(d, w)
        t:eq(E.AutoTick(10, false), nil, "off as it comes: nothing")
        E.SetAuto(true)
        t:eq(names(), "Bob, Panther", "on: your step's mob beside your own name, at once")
        t:eq(w.said, 0, "nothing in chat")
        local was = w.applied
        t:eq(run(20, 30), "same", "nothing changed")
        t:eq(w.applied, was, "so the macro isn't asked for, in half a minute")
        w.Show({ panther, raptor })
        t:eq(E.AutoTick(60, false), "settling", "a step comes up: a moment for the others")
        t:eq(run(61, 3), "same", "then it's in")
        t:eq(names(), "Bob, Panther, Raptor", "added")
        t:eq(w.applied, was + 1, "with one change of the macro")
        w.Show({ raptor, panther })
        t:eq(run(70, 5), "same", "the same two in another order")
        t:eq(w.applied, was + 1, "no change for it")
        w.Show({ scout })
        run(80, 5)
        t:eq(names(), "Bob, Scout", "those off the list are gone, the new one is in")
        t:ok(d.track.own.names[1] == "Bob" and #E.Autos(d) == 1 and #(d.eyed or {}) == 0, "Auto's are never kept as yours")
        -- Done: out at once, not put back while the route still has it.
        w.done[900103] = true
        E.Check(E.game, 90, true)
        t:eq(names(), "Bob", "its step done: gone")
        t:eq(run(90, 15), "same", "and the route, still made with it, doesn't bring it back")
        t:eq(names(), "Bob", "only yours")
        -- An eye you click beside them is yours too: it stays when Auto's go.
        w.Show({ panther })
        w.done = {}
        run(110, 5)
        E.Click({ E.For(raptor) })
        t:eq(names(), "Bob, Raptor, Panther", "an eye you clicked comes before Auto's")
        w.Show({ scout })
        run(120, 5)
        t:eq(names(), "Bob, Raptor, Scout", "and stays when the steps change")
        E.SetAuto(false)
        t:eq(names(), "Bob, Raptor", "off: what Auto added is gone, nothing else")
        t:ok(L.Match("Bobcat", (L.Names()), select(2, L.Names())) == "Bob", "a part of a name you typed is still one")
        t:eq(run(130, 5), nil, "and nothing more comes")
    end)
end)

ns:Register("test", "look auto: steps that shuffle are set once, and never put off for long", function(t)
    local E = ns.lookEye
    local a, b, c = kill(1, "A"), kill(2, "B"), kill(3, "C")
    look({ auto = true }, { a }, function(_, w)
        run(10, 3)
        t:eq(names(), "A", "set")
        local was = w.applied
        for s = 20, 27 do w.Show(s % 2 == 0 and { a, b } or { a, c }); E.AutoTick(s, false) end
        t:eq(w.applied, was, "another list each second: it waits")
        w.Show({ a, b })
        E.AutoTick(28, false)
        t:eq(w.applied, was + 1, "eight seconds are the longest")
        t:eq(names(), "A, B", "as they are then")
        w.Show({ a, c }); E.AutoTick(40, false)
        w.Show({ a, b }); E.AutoTick(41, false)
        t:eq(run(42, 10), "same", "gone to and fro again: nothing to do")
        t:eq(w.applied, was + 1, "and nothing done")
    end)
    -- Walking along the edge of a step's place doesn't put it in and out.
    local RT, N = ns.routeTracker, ns.nav
    local plan = { { goal = a }, { goal = b }, { goal = c } }
    withAll({ { RT, "Here", function() return false end }, { ns.onYourWay, "List", function() return {} end }, { RT, "RowIndexes", function() return { 1, 2, 3 } end },
        { N, "PlayerPos", nop }, { ns.areas, "FoldOf", nop }, { N, "IsHere", function(_, i, _, yards) return i == 1 or (yards or N.HERE_YARDS) > 170 end } }, function()
        t:eq(#RT.AreaNow(plan), 1, "170 yards off: not here")
        t:eq(#RT.AreaNow(plan, { [b.key] = true }), 2, "the one it has already stays till 200")
    end)
end)

ns:Register("test", "click: look auto: an eye you turn off stays off until its step is done", function(t)
    local E, L = ns.lookEye, ns.look
    local panther, raptor = kill(1, "Panther"), kill(2, "Raptor")
    -- (The same mob for another step, with one more.)
    local both = kill(3, "Panther", { id = 900150, name = "Tiger", rank = 0, spots = 40 })
    look({ auto = true, names = { "Bob" } }, { panther, raptor }, function(d, w)
        run(10, 3)
        local p, r = { E.For(panther) }, { E.For(raptor) }
        t:eq(E.State(p, d.names, select(2, L.Names()), false, E.Track()), "auto", "its eye is lit by Auto")
        t:eq(E.Click(p), "stop", "a click: off")
        t:eq(names(), "Bob, Raptor", "out at once, the others stay")
        t:eq(run(20, 30), "same", "half a minute on")
        t:eq(names(), "Bob, Raptor", "still off")
        w.Show({ panther, raptor, both })
        run(60, 5)
        t:eq(names(), "Bob, Raptor, Tiger", "nor back by another step for the same mob")
        t:ok(E.Tip(p) and table.concat(E.Tip(p), "\n"):find("you turned it off", 1, true), "its tooltip says so")
        t:eq(E.Click(p), "add", "a click: on again")
        t:ok(d.autoOff[panther.key] == nil and #E.Split(d.track.list) == 0, "Auto's again, not one of yours")
        t:ok(E.IsOn(p[1]) and E.IsOn(E.For(both)), "both their eyes are lit")
        -- Done: nothing to leave alone any more.
        E.Click(r)
        t:ok(d.autoOff[raptor.key] ~= nil, "off")
        t:eq(E.OffWeed(E.game, 80, true), 0, "its step is still to do")
        w.done[900102] = true
        t:eq(E.OffWeed(E.game, 81, false), 0, "the quest log not read yet: left alone")
        t:eq(E.OffWeed(E.game, 82, true), 1, "done: forgotten")
        t:eq(next(d.autoOff), nil, "nothing off")
        -- One you typed for the same mob goes with its eye: off is off.
        d.track, d.names = nil, { "Panther" }
        run(100, 3)
        E.Click(p)
        t:ok(not E.IsOn(p[1]) and L.Match("Panther", (L.Names()), true) == nil, "a name of yours for it: out too: " .. names())
        t:ok(type(d.history) == "table" and #d.history > 0, "Up in the window's box still has it")
        -- One that isn't here: an eye of yours.
        local far = { E.For(kill(7, "Ogre")) }
        t:eq(E.Click(far), "add", "an eye further off")
        t:ok(E.State(far, d.names, true, false, E.Track()) == "eye", "on, and yours")
        t:eq(E.Click(far), "stop", "off again")
        t:ok(not E.IsOn(far[1]), "gone")
    end)
end)

ns:Register("test", "click: look auto: Ctrl for only one, and one click brings Auto back", function(t)
    local E = ns.lookEye
    local panther, raptor = kill(1, "Panther"), kill(2, "Raptor")
    look({ auto = true, names = { "Bob" } }, { panther, raptor }, function(d)
        run(10, 3)
        t:eq(E.Click({ E.For(raptor) }, true), "only", "Ctrl + click")
        t:eq(names(), "Raptor", "only that one")
        t:ok(not E.AutoOn(), "so Auto is off")
        t:eq(run(20, 5), nil, "and doesn't add to it")
        E.ToggleAuto()
        t:eq(names(), "Bob, Panther, Raptor", "on again: as it was, yours too")
        t:eq(#E.Split(d.track.list), 0, "and that one is Auto's again")
        -- One that Auto wouldn't have stays an eye of yours.
        E.Click({ E.For(kill(7, "Ogre")) }, true)
        E.ToggleAuto()
        t:eq(names(), "Bob, Ogre, Panther, Raptor", "one further off: yours")
    end)
end)

ns:Register("test", "look auto: in a fight it waits for its end; in a dungeon Auto's are out and nothing is asked", function(t)
    local E, RT = ns.lookEye, ns.routeTracker
    local a, b = kill(1, "A"), kill(2, "B")
    look({ auto = true, names = { "Bob" } }, { a }, function(d, w)
        run(10, 3)
        local was = w.applied
        w.Show({ a, b })
        t:eq(run(20, 20, true), "fight", "a fight")
        t:ok(names() == "Bob, A" and w.applied == was, "a mob that comes up in it waits")
        t:eq(E.AutoTick(41, false), "set", "its end: at once")
        t:eq(names(), "Bob, A, B", "in")
        t:eq(w.applied, was + 1, "one change of the macro")
        -- On a flight, or while the route is being made: later.
        w.Show({ b })
        with(ns.going, "stand", { flight = true, speed = 30 }, function() t:eq(run(50, 5), "wait", "on a flight") end)
        with(ns.nav, "Busy", function() return true end, function() t:eq(run(60, 5), "wait", "the route being made") end)
        t:eq(names(), "Bob, A, B", "as it was")
        run(70, 5)
        t:eq(names(), "Bob, B", "then")
        was = w.applied
        local asked = 0
        with(ns.inside, "stand", { kind = "party", id = 48 }, function()
            with(RT, "AreaNow", function() asked = asked + 1; return w.here end, function()
                t:eq(run(80, 60), "inside", "in a dungeon")
                t:eq(names(), "Bob", "only yours")
                t:eq(w.applied, was + 1, "one change, as you go in")
                t:eq(asked, 0, "and the route is never asked in there")
                -- An eye in there still works.
                t:eq(E.Click({ E.For(a) }), "add", "an eye clicked in there")
                t:eq(names(), "Bob, A", "on, yours")
                E.Click({ E.For(a) })
                t:eq(names(), "Bob", "and off")
            end)
        end)
        d.autoOff = nil
        run(150, 5)
        t:eq(names(), "Bob, B", "outside: back")
    end)
end)

ns:Register("test", "look auto: after a /reload it's as it was, and nothing is written for it", function(t)
    local E = ns.lookEye
    local a, b, c = kill(1, "A"), kill(2, "B"), kill(3, "C")
    local function copy(x) if type(x) ~= "table" then return x end local o = {} for k, v in pairs(x) do o[k] = copy(v) end return o end
    local saved
    look({ auto = true, names = { "Bob" } }, { a, b, c }, function(d)
        run(10, 3)
        E.Click({ E.For(b) })
        saved = copy(d)
    end)
    look(saved, { a, b, c }, function(d, w)
        E.autoRun = {}
        t:eq(names(), "Bob, A, C", "the names are there")
        w.Show({})
        with(ns.nav, "Goals", function() return {} end, function()
            t:eq(run(0, 8), "wait", "the route isn't made yet")
            t:eq(names(), "Bob, A, C", "nothing goes for that")
        end)
        w.Show({ a, b, c })
        t:eq(run(9, 20), "same", "made: the same steps")
        t:eq(w.applied, 0, "so the macro isn't asked for")
        t:ok(d.autoOff[b.key] ~= nil and d.names[1] == "Bob", "the one turned off is still off, yours still yours")
        w.Show({ c })
        run(40, 5)
        t:eq(names(), "Bob, C", "and it goes on")
    end)
end)

ns:Register("test", "look auto: which steps, whose people, the sound and the order in the macro", function(t)
    local E, L = ns.lookEye, ns.look
    local function spec(key, who, o) local s = { key = key, step = { what = "objective" }, names = who } for k, v in pairs(o or {}) do s[k] = v end return s end
    local function said(list) local out = {} for i, e in ipairs(list) do out[i] = E.Join(e.names) end return table.concat(out, " | ") end
    local function never() return false end
    local lead = spec("pickup:1", { "Marez" }, { friendly = true })
    local area = { spec("1:1", { "Panther" }, { common = true }), spec("2:1", { "Raptor", "Tiger" }), spec("3:1", { "Scout" }) }
    t:eq(said(E.AutoPlan(lead, area, { mine = {}, over = never })), "Marez | Panther | Raptor, Tiger | Scout", "whoever your next step sends you to, and the mobs here")
    t:eq(said(E.AutoPlan(area[3], area, { mine = { ["1:1"] = true }, off = { x = { names = { "tiger" } } }, over = never })), "Scout | Raptor",
        "the first step's first, once; not an eye of yours again, nor a mob you turned off")
    t:eq(said(E.AutoPlan(nil, area, { mine = {}, over = function() return true end })), "", "none that's over")
    t:eq(E.AutoSig({ area[2], area[1] }), E.AutoSig({ area[1], spec("2:1", { "Tiger", "Raptor" }) }), "another order is no change")
    t:eq(E.AutoDiff({ area[1] }, { area[3] }), "added Scout (3:1); gone Panther (1:1)", "a change in words")
    -- The sound: as by an eye, and none for someone to talk to.
    local track = { list = E.AutoPlan(lead, area, { mine = {}, over = never }) }
    t:ok(E.Quiet(track, "Panther") and not E.Quiet(track, "Scout") and E.Quiet(track, "Marez"), "a common one and a person without, a named one with")
    -- The order: typed, your eyes', then Auto's: in sight, the first step's, by distance.
    local entries = {}
    for i, n in ipairs({ "Near", "Lead", "Far", "Eye", "Bob", "Seen" }) do entries[i] = { name = n, whole = true } end
    local mine = { near = "auto", lead = "auto", far = "auto", seen = "auto", eye = true }
    local out = E.Order(entries, { near = 20, lead = 900, far = 600, eye = 800, seen = 700 }, mine, nil, nil, { seen = true }, { lead = true })
    for i, e in ipairs(out) do out[i] = e.name end
    t:eq(table.concat(out, " "), "Bob Eye Seen Lead Near Far", "yours first")
    local _, yours = E.YardsOf({ { key = "a", names = { "X" }, auto = true }, { key = "b", names = { "X", "Y" } }, { key = "c", names = { "Y" }, auto = true } }, {}, nil)
    t:ok(yours.x == true and yours.y == true, "one that's Auto's and yours is yours")
    -- The quest you selected yourself, when no step here has a mob; the key in a dungeon isn't taken by Auto's.
    local ogre = kill(7, "Ogre")
    look({ auto = true }, { giver(1, "Marez") }, function(d, w)
        w.here[2] = ogre
        E.game.inLog = function(q) return q ~= 900101 end   -- (not taken yet)
        withAll({ { ns.routeTracker, "AreaNow", function() return {} end }, { L, "StepNow", function() return { name = "Ogre", quest = 900107, objective = 1, picked = true } end } }, function()
            run(10, 3)
            t:eq(names(), "Marez, Ogre", "your next step's person, and the selected quest's mob")
        end)
        t:ok(E.IsFriend("Marez") and E.IsMob("Ogre"), "one to talk to, one to kill: nothing is cast on the first")
        t:eq(#E.NotAuto(d.names), 0, "none of them set by you")
        d.track.keepOwn, d.track.own = true, { names = { "Ogre" } }
        t:eq(E.Join(E.NotAuto(d.names)), "Ogre", "unless you typed it too")
    end)
end)

ns:Register("test", "click: look auto: the title bar's eye, the menu's tick, the window's and the page's are one switch", function(t)
    local E, L, RT = ns.lookEye, ns.look, ns.routeTracker
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(200, 20)
    local b = RT.MakeButton(host, 16)
    local def
    for _, c in ipairs(ns.settings.extraChecks) do if c.label == E.AUTO_LABEL then def = c end end
    t:ok(def ~= nil and def.group == "route" and ns.settings.PlaceOf(def, "subject") == "combat", "a tick in Flow Settings")
    t:eq(ns.settings.Home({ label = E.AUTO_LABEL }), "look", "it lives on Flow Look")
    look({ names = { "Bob" } }, { kill(1, "Panther") }, function(d, w)
        local function tip() local x = b.def.tip(); return table.concat(x, "\n") end
        t:ok(not E.LayoutAll(b, false) and not b:IsShown(), "a dungeon's own button is there: none")
        t:ok(E.LayoutAll(b, true) and b:IsShown() and not b.lit, "an eye, shut: Auto is off")
        t:ok(tip():find("Off. Click: on", 1, true), "its tooltip")
        local click = b:GetScript("OnClick")
        t:runs("clicked", click, b, "LeftButton")
        E.LayoutAll(b, true)
        t:ok(b.lit and d.auto == true and def.get() == true, "open: on")
        t:eq(names(), "Bob, Panther", "and it looks for your step's")
        t:ok(tip():find("Now: Panther.", 1, true) and tip():find("Yours, first: Bob.", 1, true), "who: " .. tip())
        -- Flow Look's menu, and Flow Top Bar's.
        local function row(list, text) for _, it in ipairs(list) do if it.text == text then return it end end end
        local it = row(L.MenuItems(d), E.AUTO_WORDS)
        t:ok(it and it.checked == true and it.same == E.AUTO_LABEL, "the menu shows it ticked")
        t:runs("clicked there", it and it.func)
        t:ok(not d.auto and names() == "Bob", "off: only yours")
        it = row(ns.infoBar.ItemRows("look"), E.AUTO_WORDS)
        t:ok(it and it.checked == false, "Flow Top Bar's menu too")
        t:runs("clicked there", it and it.func)
        t:ok(d.auto == true, "on")
        def.set(false)
        t:ok(not d.auto and not def.get(), "the page's tick")
        t:eq(w.said, 0, "nothing in chat from any of it")
        local menus = 0
        with(L, "Menu", function() menus = menus + 1 end, function() click(b, "RightButton") end)
        t:eq(menus, 1, "a right click: Flow Look's menu")
        d.noEyes = true
        t:ok(not E.LayoutAll(b, true) and not b:IsShown(), "the eyes switched off: this one too")
    end)
    host:Hide()
end)

ns:Register("test", "click: look auto: the list says who set each, and takes one out", function(t)
    local E, L = ns.lookEye, ns.look
    local panther, raptor = kill(1, "Panther"), kill(2, "Raptor")
    look({ auto = true, names = { "Bob", "Ann" } }, { panther }, function(d)
        run(10, 3)
        E.Click({ E.For(raptor) })
        local function list() local out = {} for _, it in ipairs(E.ListRows(d)) do out[#out + 1] = it.text end return table.concat(out, " | ") end
        local function click(text) for _, it in ipairs(L.MenuItems(d)) do if it.text == text then t:runs(text, it.func) return end end t:ok(false, "no row " .. text .. ": " .. list()) end
        t:eq(list(), "What it looks for | Bob (yours) | Ann (yours) | Raptor (yours) | Panther (Auto)", "yours, an eye of yours, Auto's")
        click("Panther (Auto)")
        t:eq(list(), "What it looks for | Bob (yours) | Ann (yours) | Raptor (yours) | Panther (off)", "Auto's taken out: its eye is off")
        t:ok(not E.IsOn(E.For(panther)) and d.autoOff[panther.key] ~= nil, "the same as a click on it")
        click("Panther (off)")
        click("Bob (yours)")
        click("Raptor (yours)")
        t:eq(names(), "Ann, Panther", "back on, and yours taken out")
    end)
    look({ names = { "Bob" } }, {}, function(d)
        t:eq(#E.ListRows(d), 2, "Auto off: a list all the same")
        E.TakeOut("Bob")
        t:ok(#d.names == 0 and #E.ListRows(d) == 0, "the last one out: no list")
    end)
end)

ns:Register("test", "click: look auto: the window has only yours in its box, and saving it makes none of Auto's yours", function(t)
    local E, L = ns.lookEye, ns.look
    look({ auto = true, names = { "Bob" } }, { kill(1, "Panther") }, function(d)
        run(10, 3)
        with(L, "EnsureMacro", nop, function()
            local f = L.OpenAsk()
            local ok, err = pcall(function()
                t:eq(f.box:GetText(), "Bob", "its box: yours")
                t:ok(f.auto:GetChecked() and not f.exact:GetChecked(), "Auto is ticked, Exact is as you had it")
                t:ok(f.mobNote:GetText():find("In the macro: Bob. Auto: Panther", 1, true), "under it, who set which: " .. tostring(f.mobNote:GetText()))
                L.SaveForm(f)
                t:ok(names() == "Bob, Panther" and #E.Autos(d) == 1, "saved as it was: nothing changed")
                f.box:SetText("Bob, Ann")
                L.SaveForm(f)
                t:eq(names(), "Bob, Ann, Panther", "one more of yours, Auto's stays beside them")
                t:eq(E.Join(d.track.own.names), "Bob, Ann", "and isn't yours")
                t:ok(not E.Join(d.history or {}):find("Panther", 1, true), "nor one you looked for before")
                f.box:SetText("")
                L.SaveForm(f)
                t:eq(names(), "Panther", "yours taken out: Auto's goes on")
                f.auto:GetScript("OnClick")(f.auto)
                t:ok(not d.auto and names() == "" and not f.auto:GetChecked(), "its tick: off")
            end)
            f:Hide()
            t:ok(ok, tostring(err))
        end)
        -- What you're typing isn't taken from you when a step changes.
        local box = { text = "", IsShown = function() return true end }
        local g = { was = { "Bob" }, box = box, exact = { SetChecked = function() box.ticked = true end } }
        d.names, d.track = { "Bob" }, nil
        with(ns.ui, "Put", function(_, text) box.text = text end, function()
            t:ok(not L.FillNames(g, d, true) and not box.ticked, "yours are the same: the box is left alone")
            d.names = { "Bob", "Ann" }
            t:ok(L.FillNames(g, d, true) and box.text == "Bob, Ann", "yours changed: shown")
        end)
    end)
end)

ns:Register("test", "look auto: /flow look goes on beside it, stop ends it, and the old tick for your step's mob is Auto now", function(t)
    local E, L = ns.lookEye, ns.look
    look({ auto = true, names = { "Bob" } }, { kill(1, "Panther") }, function(d)
        run(10, 3)
        ns.commands.look("Ann")
        run(20, 1)
        t:eq(names(), "Ann, Panther", "another name: yours, and Auto's comes back beside it")
        ns.commands.look("stop")
        t:ok(not d.auto and names() == "Ann", "stop: Auto is off, your own name is left: " .. names())
        ns.commands.look("stop")
        t:eq(names(), "", "again: nothing")
    end)
    local d = { step = true }
    L.StepToAuto(d)
    t:ok(d.auto == true and d.step == nil, "ticked in an older version: on")
    L.StepToAuto(d)
    d = {}
    L.StepToAuto(d)
    t:eq(d.auto, nil, "not ticked: off")
    -- A button with the job "Flow Look's key" still has the mob your step names, unless you turned it off.
    withAll({ { L, "Host", function() return 4 end }, { L, "StepNow", function() return { name = "Hogger", quest = 900109, objective = 1 } end }, { ns.db, "look", { names = {} } } }, function()
        t:eq(names(), "Hogger", "the button's job")
        ns.db.look.autoOff = { ["900109:1"] = { key = "900109:1", names = { "Hogger" } } }
        t:eq(names(), "", "off by hand: off")
    end)
    -- The whole names: a step's are, a part you typed isn't.
    local w = { names = { "Bob", "Panther" }, track = { list = { { key = "1:1", names = { "Panther" }, auto = true } }, keepOwn = true, own = { names = { "Bob" } } } }
    local exact = E.Whole(w)
    t:ok(L.Match("Bobcat", w.names, exact) == "Bob" and L.Match("Panther", w.names, exact) == "Panther" and not L.Match("Panther Cub", w.names, exact), "a Panther Cub isn't the Panther")
    local entries = L.MacroEntries(w.names, exact, false, {})
    t:ok(not entries[1].whole and entries[2].whole, "nor in the macro")
end)

ns:Register("test", "look auto: the diagnostics say whose each is, what changed and what you turned off", function(t)
    local E = ns.lookEye
    local a, b = kill(1, "Panther"), kill(2, "Raptor")
    look({ auto = true, names = { "Bob" } }, { a, b }, function()
        run(10, 3)
        E.Click({ E.For(b) })
        local s = table.concat(E.Lines(), "\n")
        t:ok(s:find("Auto: on", 1, true) and s:find("Auto's: Panther for [" .. a.key .. "]", 1, true), "on, and its names with their step: " .. s)
        t:ok(s:find("your own names: Bob", 1, true) ~= nil, "yours")
        t:ok(s:find("turned off by hand, until the step is done: Raptor (" .. b.key .. ")", 1, true) ~= nil, "off by hand")
        t:ok(s:find("Auto: added Panther", 1, true) and s:find("off by hand: Raptor", 1, true), "the last changes")
    end)
    local off = table.concat(E.AutoTip({ on = true, names = {}, yours = {}, off = { "Raptor" } }), "\n")
    t:ok(off:find("Now: nobody", 1, true) and off:find("Off until their step is done: Raptor", 1, true) and off:find("set one", 1, true), "the eye's tooltip: " .. off)
    t:ok(table.concat(E.AutoTip({ on = true, inside = true, names = {}, yours = {}, off = {} }), "\n"):find("In here it adds none", 1, true) ~= nil, "in a dungeon")
end)
