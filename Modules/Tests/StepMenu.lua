-- Self-tests: a step's right-click menu, the same wherever it shows, and a profession's choices in it
-- (Modules/Nav/StepMenu.lua, 26.53.42). Same harness as Modules/Tests.lua; anything they touch is put back.

local _, ns = ...
local with = ns.tests.With

local HERB = { key = "skill:Herbalism:190", provider = "skillplan", routeKind = "professions", text = "Pick Liferoot: Herbalism 190 -> 225",
    points = { { map = 1, x = 0.2, y = 0.2, cont = 0, wx = 1, wy = 1 } } }
local TRAIN = { key = "train:Herbalism", provider = "skillplan", routeKind = "training", text = "Train Artisan Herbalism (Someone)",
    points = { { map = 1, x = 0.4, y = 0.4, cont = 0, wx = 2, wy = 2 } } }
local SPOT = { name = "Liferoot", prof = "Herbalism", skill = 150, cont = 0, wx = 5, wy = 5, map = 1 }

local function texts(items)
    local out = {}
    for i, it in ipairs(items) do out[i] = it.text or it.rule and "-" or it.sep and "=" or "?" end
    return out
end
local function find(items, text)
    for i, it in ipairs(items) do if it.text and it.text:find(text, 1, true) then return it, i end end
end
-- What a click opened: the items the menu was given.
local function opened(fn)
    local got
    with(ns.menu, "Open", function(_, items) got = items end, fn)
    return got
end
local function near(fn)   -- (what the professions' line shows: this step)
    local N = ns.nav
    with(N, "profChoice", { goal = HERB, point = HERB.points[1], d = 40 }, function()
        with(N, "profPlan", { { goal = HERB, point = HERB.points[1] } }, fn)
    end)
end
local FIRST = { "Open it", ns.stepMenu.POINT, "custom route", "Later: hide for 30", "Later: hide for 2 levels", "Hide this step" }
local function stepFirst(t, items, words, where)
    t:ok(items and items[1].title and items[1].text == words, where .. ": the step's name on top: " .. tostring(items and items[1] and items[1].text))
    for i, text in ipairs(FIRST) do
        local it = items and items[i + 1]
        t:ok(it and it.text and it.text:lower():find(text:lower(), 1, true), where .. ": entry " .. i .. " is \"" .. text .. "\": " .. tostring(it and it.text))
    end
end
local function click(t, frame, button, where)
    local fn = frame and frame:GetScript("OnClick")
    t:ok(fn ~= nil, where .. ": takes clicks")
    if fn then t:runs(where .. ": the click runs", fn, frame, button) end
end

ns:Register("test", "step menu: a profession's step has its own entries first, then that profession, then one entry for the rest", function(t)
    local SM = ns.stepMenu
    with(ns.nav, "Goals", function() return {} end, function()
        local items = SM.Prof({ goal = HERB })
        stepFirst(t, items, HERB.text, "a herb step")
        local _, what = find(items, "What to do with Herbalism")
        local _, only = find(items, "Do only Herbalism for now")
        local others, at = find(items, SM.OTHERS)
        t:ok(what and only and at and what > #FIRST and only > what and at > only, "then Herbalism's choices, doing only it, and the rest last")
        t:ok(others and others.title, "the rest folds")
        local shown = ns.menu.Fold(items)
        t:ok(shown[#shown].section and shown[#shown].text == SM.OTHERS, "one entry at the end: " .. table.concat(texts(shown), " | "))
        local n = 0
        for _, it in ipairs(items) do if it.text == "What to do with Herbalism" then n = n + 1 end end
        t:eq(n, 1, "Herbalism is said once")
        t:ok(find(items, "On the minimap only") ~= nil, "how profession steps show is in it")
    end)
    for key, prof in pairs({ ["train:First Aid"] = "First Aid", ["skill:Fishing"] = "Fishing", ["craft:Cooking:Roast"] = "Cooking",
        ["learn:Tailoring:Bolt"] = "Tailoring", ["gather:Mining:5"] = "Mining" }) do
        t:eq(SM.ProfOf({ key = key }), prof, key .. " is " .. prof .. "'s")
    end
    t:eq(SM.ProfOf({ key = "train:class" }), nil, "a class trainer's is no profession's")
    t:eq(SM.ProfOf({ key = "629:done" }), nil, "nor a quest's")
    t:eq(#SM.AddProf(SM.Items({ key = "629:done", text = "x" }), { key = "629:done", text = "x" }), #FIRST + 1, "a quest's step gets nothing of it")
end)

ns:Register("test", "step menu: Ctrl changes the custom route's words, on every kind of step", function(t)
    local N = ns.nav
    for _, g in ipairs({ HERB, TRAIN, { key = "629:done", text = "Turn in" } }) do
        local it = ns.stepMenu.Items(g)[4]
        with(N, "CtrlHeld", function() return false end, function() it.refresh(it) end)
        local plain = it.text
        with(N, "CtrlHeld", function() return true end, function() it.refresh(it) end)
        t:ok(plain:find("^Add to my custom route") and it.text:find("^Set as my custom route"), g.key .. ": " .. plain .. " / " .. it.text)
    end
end)

ns:Register("test", "step menu: a herb that isn't a step has only the arrow to point there", function(t)
    local set
    local items = ns.stepMenu.Prof({ goal = ns.markTip.NodeGoal(SPOT), point = { map = 1, x = 0.3, y = 0.6 } })
    t:ok(items[1].title and items[1].text:find("Liferoot", 1, true), "its name: " .. tostring(items[1].text))
    t:eq(items[2].text, ns.stepMenu.POINT, "the arrow can be pointed there")
    t:ok(not find(items, "Open it") and not find(items, "Hide this step") and not find(items, "my custom route"), "nothing to open, hide or put on a route")
    with(ns.waypoint, "Set", function(_, map, x, y, note) set = { map, x, y, note } end, function() t:runs("the click", items[2].func) end)
    t:ok(set and set[1] == 1 and set[2] == 0.3 and set[3] == 0.6, "the waypoint is at the herb")
    t:ok(find(items, "What to do with Herbalism") ~= nil, "and Herbalism's choices")
end)

ns:Register("test", "step menu: from any of a profession's steps the arrow can be sent to its trainer", function(t)
    local N, PL = ns.nav, nil
    with(N, "Goals", function() return { TRAIN } end, function()
        local it = find(ns.stepMenu.Prof({ goal = HERB }), "Point the arrow at the trainer")
        t:ok(it ~= nil and it.tip == TRAIN.text, "on the herb's menu")
        with(ns.mapOverlay, "PointHere", function(g) PL = g end, function() if it then t:runs("the click", it.func) end end)
        t:eq(PL, TRAIN, "it goes to the training step")
        t:ok(not find(ns.stepMenu.Prof({ goal = TRAIN }), "Point the arrow at the trainer"), "not on the training step itself: that's \"Point the arrow here\"")
        t:ok(not find(ns.stepMenu.Prof({ prof = "Mining" }), "Point the arrow at the trainer"), "nor for another profession")
    end)
end)

ns:Register("test", "click: a right-click on a profession's tab, drawer line, line, arrow and mark opens that step's menu", function(t)
    local N, PD, M = ns.nav, ns.profDrawer, ns.mapOverlay
    near(function()
        local items = opened(function() PD.ClickTab({ key = "Herbalism" }, "RightButton") end)
        stepFirst(t, items, HERB.text, "the tab")
        items = opened(function() PD.ClickKind({ step = { goal = TRAIN } }, "RightButton") end)
        stepFirst(t, items, TRAIN.text, "the drawer's step")
        items = opened(function() M.ProfLineClick(UIParent, "RightButton") end)
        stepFirst(t, items, HERB.text, "the professions' line")
        local open
        with(N, "OpenStop", function(_, g) open = g end, function() M.ProfLineClick(UIParent, "LeftButton") end)
        t:eq(open, HERB, "a click on it opens the step")
        items = opened(function() M.NodeClick({ key = "nearby:Liferoot", text = "Pick Liferoot", nearby = SPOT }, "RightButton", SPOT) end)
        t:eq(items and items[2] and items[2].text, ns.stepMenu.POINT, "a herb's mark on the map: the arrow can go there")
        local f = N.arrowFrame
        if f and f.prof and f.prof.drag then
            items = opened(function() click(t, f.prof.drag, "RightButton", "the small arrow") end)
            stepFirst(t, items, HERB.text, "the small arrow")
            items = opened(function() click(t, f.prof.hit, "RightButton", "the needle's words") end)
            stepFirst(t, items, HERB.text, "the needle's words")
        end
        if Minimap then
            local pin = ns.minimapPin._MakePin()
            pin.goal, pin.spot = HERB, HERB.points[1]
            items = opened(function() click(t, pin, "RightButton", "the minimap's mark") end)
            stepFirst(t, items, HERB.text, "the minimap's mark")
            pin.goal = { key = "user:wp", text = "Your waypoint" }
            t:eq(opened(function() click(t, pin, "RightButton", "your waypoint") end), nil, "your waypoint there isn't a step: no menu")
            pin:Hide()
        end
    end)
end)

ns:Register("test", "click: doing only one profession for now, and stopping it", function(t)
    local PF = ns.profFocus
    with(ns.api, "Skill", function(p) if p == "Herbalism" then return 210, 225 end end, function()
        local started, stopped
        local it = PF.OnlyItem("Herbalism")
        t:eq(it.text, "Do only Herbalism for now", "offered")
        t:ok(not it.disabled, "Herbalism is known: it can")
        with(PF, "Start", function(names) started = names end, function() t:runs("the click", it.func) end)
        t:ok(started and #started == 1 and started[1] == "Herbalism", "professions mode with Herbalism alone")
        with(PF, "Only", function(p) return p == "Herbalism" end, function()
            with(PF, "Stop", function() stopped = true end, function()
                it = PF.OnlyItem("Herbalism")
                t:eq(it.text, "Stop doing only Herbalism", "while it's on it reads as stopping")
                t:runs("the click", it.func)
            end)
        end)
        t:ok(stopped, "and stops it")
        it = PF.OnlyItem("Alchemy")
        t:ok(it.disabled and it.tip:find("haven't learned Alchemy", 1, true), "one you don't have says why: " .. tostring(it.tip))
        t:ok(not PF.OnlyItem("Fishing").disabled, "Fishing anyone can learn")
    end)
end)

ns:Register("test", "profchoice: a gathering profession's choices are in its own words", function(t)
    local PC = ns.profChoice
    for _, prof in ipairs({ "Herbalism", "Mining", "Skinning", "Fishing" }) do
        local items = PC.MenuItems(prof)
        t:eq(#items, 2, prof .. ": two")
        t:eq(items[1].text, "Level it as I go", prof .. ": level it")
        t:eq(items[2].text, "Don't level it: sell what I gather", prof .. ": or sell what you gather")
        t:ok(items[2].tip == PC.GATHER_TIP.notnow, prof .. ": with its own tip")
    end
    local craft = PC.MenuItems("Alchemy")
    t:eq(craft[3].text, "Not now: sell its materials", "a craft keeps its words")
    t:eq(PC.Short("Alchemy", "notnow"), "Not now", "on its button too")
    for _, it in ipairs(PC.RouteMenuItems("Herbalism")) do t:ok(it.text ~= "What to do with Herbalism", "the one the menu is about isn't said again") end
end)

ns:Register("test", "training: the diagnostics say which rule put each profession step where it is", function(t)
    local N, was = ns.nav, ns.nav.profGoals
    local goals = N._Goals()
    N._Goals({ TRAIN, { key = "629:done", provider = "questie", routeKind = "quests", text = "Turn in" } })
    N.profGoals = { HERB }
    local ok, err = pcall(with, N, "ProfPointerOn", function() return true end, function()
        local all = table.concat(N.ProfPlaceLines(), "\n")
        t:ok(all:find("[train:Herbalism]: on the route: training, by the Trainers tick", 1, true), "training: " .. all)
        t:ok(all:find("[skill:Herbalism:190]: beside the route: gathering, making and buying", 1, true), "the herb")
        t:ok(not all:find("629", 1, true), "quests aren't in it")
        t:eq(#N.ProfPlaceLines("beside"), 1, "\"off the route\" has the one beside it")
        t:ok(table.concat(ns.whyOff.Lines(), "\n"):find("[skill:Herbalism:190]: beside the route", 1, true), "there too")
        t:ok(ns.whyOff.Words({ code = "detour", yards = 600 }, { passing = true }):find("next town", 1, true), "a trainer far off: what it waits for")
    end)
    N._Goals(goals); N.profGoals = was
    if not ok then error(err, 0) end
end)
