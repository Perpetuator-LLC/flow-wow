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
local FIRST = { "Open it", "Only go here", "Do this first", ns.stepMenu.MAP, ns.stepMenu.POINT, "Skip this step" }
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
        local _, focus = find(items, "Focus on Herbalism")
        local _, keep = find(items, "Keep herbs for Alchemy")
        local how, at = find(items, ns.nav.PROF_HOW)
        t:ok(focus and keep and at and focus > #FIRST and keep > focus and at > keep, "then focusing on Herbalism, its ticks, and how steps show last")
        t:ok(how and how.title, "that folds")
        local shown = ns.menu.Fold(items)
        local last = shown[#shown]
        t:ok(last.section and last.text == ns.nav.PROF_HOW, "one entry at the end: " .. table.concat(texts(shown), " | "))
        with(ns.nav, "ProfShow", function() return "minimap" end, function()
            for _, it in ipairs(last.sub) do if it.refresh then it.refresh(it) end end
            t:eq(ns.menu.SectionState(last.sub), "on the minimap only", "it names the way in use")
        end)
        local n = 0
        for _, it in ipairs(items) do if it.text == "Focus on Herbalism" then n = n + 1 end end
        t:eq(n, 1, "Herbalism is said once")
        t:ok(find(items, "On the minimap only") ~= nil, "how profession steps show is in it")
    end)
    for key, prof in pairs({ ["train:First Aid"] = "First Aid", ["skill:Fishing"] = "Fishing", ["craft:Cooking:Roast"] = "Cooking",
        ["learn:Tailoring:Bolt"] = "Tailoring", ["gather:Mining:5"] = "Mining" }) do
        t:eq(SM.ProfOf({ key = key }), prof, key .. " is " .. prof .. "'s")
    end
    t:eq(SM.ProfOf({ key = "train:class" }), nil, "a class trainer's is no profession's")
    t:eq(SM.ProfOf({ key = "629:done" }), nil, "nor a quest's")
    local quest = { key = "987654348:done", text = "x" }
    t:eq(#SM.AddProf(SM.Items(quest), quest), #SM.Items(quest), "a quest's step gets nothing of it")
end)

ns:Register("test", "step menu: Ctrl changes the custom route's words, on every kind of step", function(t)
    local N = ns.nav
    for _, g in ipairs({ HERB, TRAIN, { key = "987654348:done", text = "Turn in" } }) do
        local it
        for _, x in ipairs(ns.stepMenu.Items(g)) do if x.customAdd then it = it or x end end
        with(N, "CtrlHeld", function() return false end, function() it.refresh(it) end)
        local plain = it.text
        with(N, "CtrlHeld", function() return true end, function() it.refresh(it) end)
        t:ok(plain == "Do this first" and it.text == ((g == HERB or g == TRAIN) and "Only go here" or "Only this quest"), g.key .. ": " .. plain .. " / " .. it.text)
    end
end)

-- "If I say only this quest, it should toggle to custom route ... if you don't have any custom route, then that menu option should
-- say do this first ... If the user already has a custom route, then add to my custom route."
local QUEST = { key = "987654349:1", text = "Kill wolves", title = "Wolves at the Door", points = { { map = 1, x = 0.3, y = 0.3, cont = 0, wx = 3, wy = 3 } } }
-- Runs fn(held) with that quest in your log, part of a quest line, and no route but the test's own.
local function questWorld(fn)
    local N, F, held = ns.nav, ns.focus, { ctrl = false }
    with(ns.hands, "stand", held, function() with(N, "RequestCollect", function() end, function() with(ns, "Print", function() end, function()
    with(ns.quests, "InLog", function(_, id) return id == 987654349 end, function() with(F, "HasLine", function() return true end, function()
    with(ns.crossings, "CanLead", function() return false end, function() with(ns.db.nav, "sorter", "distance", function() with(ns.db.nav, "baseSorter", "distance", function()
        ns.tests.Only(function() fn(held) end)
    end) end) end) end) end) end) end) end)
end
local function lines(items)   -- (as far as what's the same everywhere)
    local out = {}
    for i, it in ipairs(items) do if i > 1 and i < 10 then out[#out + 1] = it.text end end
    return table.concat(out, " | ")
end
ns:Register("test", "step menu: a quest's entries and their order, with no custom route, with one, and with Ctrl", function(t)
    local SM, N, F, M = ns.stepMenu, ns.nav, ns.focus, ns.menu
    questWorld(function(held)
        local rest = " | " .. SM.MAP .. " | " .. N.QUEST_LINK .. " | " .. SM.POINT .. " | Skip this step"
        local items = SM.Items(QUEST)
        t:eq(lines(items):sub(1, 90 + #rest):match("^(.-Skip this step)"), "Open it | Only this quest | Do this first | Do its quest line first" .. rest, "no custom route")
        held.ctrl = true
        for _, it in ipairs(items) do if it.refresh then it.refresh(it, true) end end
        t:eq(lines(items):match("^(.-Skip this step)"), N.QUEST_GAME .. " | Only this quest | Only this quest | Only its quest line" .. rest, "Ctrl held")
        held.ctrl = false
        F.AddKey("test:sm-a", "A")
        t:eq(lines(SM.Items(QUEST)):match("^(.-Skip this step)"), "Open it | Only this quest | Add to my custom route | Add its quest line to my custom route" .. rest, "one on")
        F.AddQuest(987654349, "Wolves at the Door")
        t:eq(lines(SM.Items(QUEST)):match("^(.-Skip this step)"), "Open it | Only this quest | " .. F.OFF .. " | Add its quest line to my custom route" .. rest, "it's on it already")
        -- One that isn't in your log: nothing for WoW's own log to open.
        local other = { key = "pickup:987654350", text = "Pick up", title = "Another" }
        local open = SM.Items(other)[2]
        t:ok(open.text == "Open it" and not open.refresh and not open.arm, "not in your log: Open it, with Ctrl too")
        t:ok(not M.HasCtrlWords or M.HasCtrlWords(SM.Items(QUEST)), "an open menu with it is drawn again as Ctrl goes")
    end)
end)

ns:Register("test", "click: each entry of a quest's menu does what it says, with Ctrl and without", function(t)
    local SM, N, F, OQ = ns.stepMenu, ns.nav, ns.focus, ns.onlyQuest
    questWorld(function(held)
        local did
        local function press(words, ctrl)
            held.ctrl = ctrl == true
            local it
            for _, x in ipairs(SM.Items(QUEST, { owner = UIParent })) do
                if x.refresh then x.refresh(x) end
                if x.text == words then it = it or x end
            end
            t:ok(it ~= nil, "there: " .. words)
            if it then t:runs(words, it.func) end
            held.ctrl = false
        end
        with(N, "OpenStop", function(_, g) did = g end, function() press("Open it") end)
        t:eq(did, QUEST, "Open it: the step")
        with(N, "QuestInGame", function(g) did = g end, function() press(N.QUEST_GAME, true) end)
        t:ok(type(did) == "table" and F.QuestOf(did.key) == 987654349, "with Ctrl: that quest in WoW's own log")
        press("Only this quest")
        t:ok(OQ.Is(987654349) and F.State() == "lines", "a custom route of only it")
        press(OQ.BACK)
        t:ok(not OQ.On() and F.State() == nil, "and back")
        press("Do this first")
        t:ok(F.State() == "first" and ns.picks.At(QUEST.key) == 1 and #F.Lines() == 0, "at the top, the rest after it")
        press("Only its quest line", true)
        t:ok(OQ.On() and not OQ.Is(987654349) and F.Lines()[1].quest == 987654349, "Ctrl on its quest line: only that")
        F.ClearClick()
        t:ok(F.State() == "first" and ns.picks.At(QUEST.key) == 1, "x back: what was first is first")
        press(F.OFF)
        t:eq(F.State(), nil, "off it again")
        press("Do its quest line first")
        t:ok(F.State() == "first" and #F.Lines() == 0, "its quest line at the top")
        ns.picks.Undo("test")
        F.AddKey("test:sm-a", "A")
        press("Add to my custom route")
        t:ok(#F.Lines() == 2 and F.Lines()[2].quest == 987654349 and F.Lines()[2].alone, "joins the one that's on: the quest, not its line")
        press("Add its quest line to my custom route")
        t:ok(#F.Lines() == 2 and not F.Lines()[2].alone, "its line takes it up")
        with(ns.mapOverlay, "PointHere", function(g) did = g end, function() press(SM.POINT) end)
        t:eq(did, QUEST, "the arrow")
        with(ns.questReview, "Select", function(id) did = id end, function() press(N.QUEST_LINK) end)
        t:eq(did, 987654349, "Flow Quest Log, on it")
        with(ns.mapOverlay, "Focus", function(_, key) did = key end, function() press(SM.MAP) end)
        t:eq(did, QUEST.key, "the map")
    end)
end)

-- Flow never opens the game's windows itself (that would taint them): the game's own button takes the click, laid over the row.
ns:Register("test", "step menu: Open in WoW's quest log and Show on the map go through the game's own button", function(t)
    local SM, O = ns.stepMenu, ns.mapOpen
    questWorld(function(held)
        local got = {}
        local row = CreateFrame("Button", nil, UIParent)
        with(O, "Arm", function(r, what, _, _, id, map) got = { r, what, id, map } return true end, function()
            local items = SM.Items(QUEST)
            local open, map = items[2], nil
            for _, it in ipairs(items) do if it.text == SM.MAP then map = it end end
            t:ok(not open.arm(row) and got[1] == nil, "without Ctrl it's Flow's own: nothing over it")
            held.ctrl = true
            t:ok(open.arm(row) and got[1] == row and got[2] == "log" and got[3] == 987654349, "with Ctrl: the quest log, on that quest")
            held.ctrl = false
            t:ok(map.arm(row) and got[2] == "map", "the map")
        end)
        row:Hide()
    end)
end)

ns:Register("test", "step menu: a herb that isn't a step has only the arrow to point there", function(t)
    local set
    local items = ns.stepMenu.Prof({ goal = ns.markTip.NodeGoal(SPOT), point = { map = 1, x = 0.3, y = 0.6 } })
    t:ok(items[1].title and items[1].text:find("Liferoot", 1, true), "its name: " .. tostring(items[1].text))
    t:eq(items[2].text, ns.stepMenu.POINT, "the arrow can be pointed there")
    t:ok(not find(items, "Open it") and not find(items, "Skip this step") and not find(items, "my custom route"), "nothing to open, skip or put on a route")
    with(ns.waypoint, "Set", function(_, map, x, y, note) set = { map, x, y, note } end, function() t:runs("the click", items[2].func) end)
    t:ok(set and set[1] == 1 and set[2] == 0.3 and set[3] == 0.6, "the waypoint is at the herb")
    t:ok(find(items, "Keep herbs for Alchemy") ~= nil, "and Herbalism's ticks")
end)

ns:Register("test", "step menu: your other professions are one entry, each with Focus and its ticks, step or no step", function(t)
    local SM, N = ns.stepMenu, ns.nav
    local five = { { name = "Herbalism" }, { name = "Skinning" }, { name = "First Aid" }, { name = "Fishing" }, { name = "Cooking" } }
    with(N, "Goals", function() return {} end, function() with(ns.api, "Professions", function() return five end, function()
        local shown = ns.menu.Fold(SM.Prof({ prof = "Fishing" }))
        t:eq(shown[1].text .. "," .. shown[2].text .. "," .. shown[3].text, "Fishing,Focus on Fishing," .. ns.profChoice.AIM,
            "Fishing's tab, with no step: focusing on it first, then its aim")
        local others
        for _, s in ipairs(shown) do if s.section and s.text == SM.OTHERS then others = s end end
        t:ok(others ~= nil, "one entry for the others")
        local names = {}
        for _, it in ipairs(others and others.sub or {}) do
            if it.caption and it.text ~= ns.profChoice.AIM then names[#names + 1] = it.text; t:ok(not it.text:find("What to do", 1, true), "only its name") end
        end
        t:eq(table.concat(names, ","), "Herbalism,Skinning,First Aid,Cooking", "the ones you have, not Alchemy or Leatherworking")
        for _, name in ipairs(names) do t:ok(find(others.sub, "Focus on " .. name) ~= nil, "Focus on " .. name) end
        local aims = 0
        for _, it in ipairs(others and others.sub or {}) do
            t:ok(not tostring(it.text):find("as I go", 1, true) and not tostring(it.text):find("Don't level", 1, true), "none of the words of before")
            if it.text == ns.profChoice.AIM then aims = aims + 1 end
        end
        t:eq(aims, 2, "an aim for each craft, none for what you gather")
        t:eq(ns.menu.SectionState(others and others.sub or {}), nil, "and no \"3 of 9\" beside it")
        t:eq(N.ProfMenuItems()[3].text, SM.MINE, "with none clicked: My professions")
    end) end)
end)

-- (26.53.183) A line between two professions, and nowhere else.
ns:Register("test", "click: the menu of your professions has a line between one and the next, none at its ends", function(t)
    local SM, M, PC = ns.stepMenu, ns.menu, ns.profChoice
    local have
    local function names(list) local out = {}; for i, n in ipairs(list) do out[i] = { name = n } end return out end
    -- The captions and lines of a list, in order: "Skinning - Cooking".
    local function shape(items)
        local out = {}
        for _, it in ipairs(items) do
            if it.rule then out[#out + 1] = "-" elseif it.caption and it.text ~= PC.AIM then out[#out + 1] = it.text end
        end
        return table.concat(out, " ")
    end
    with(ns.nav, "Goals", function() return {} end, function() with(ns.api, "Professions", function() return have end, function()
        have = names({ "Skinning", "First Aid", "Fishing", "Cooking" })
        local items = PC.RouteMenuItems()
        t:eq(shape(items), "Skinning - First Aid - Fishing - Cooking", "between them")
        t:ok(items[1].caption and not items[#items].rule, "none above the first, none after the last")
        for i, it in ipairs(items) do if it.rule then t:ok(items[i + 1].caption, "right above the next one's name") end end
        t:eq(shape(PC.RouteMenuItems("Skinning")), "First Aid - Fishing - Cooking", "the first left out")
        t:eq(shape(PC.RouteMenuItems("Cooking")), "Skinning - First Aid - Fishing", "the last left out")
        have = names({ "Fishing", "Cooking" })
        t:eq(shape(PC.RouteMenuItems("Cooking")), "Fishing", "one left: no line")
        have = {}
        t:eq(#PC.RouteMenuItems(), 0, "none: nothing")
        -- As it opens: the pop-out of the step's menu, its lines drawn thin and its height theirs too.
        have = names({ "Skinning", "First Aid", "Fishing", "Cooking" })
        t:runs("the menu opens", M.Open, M, SM.Prof())
        local rows, flyRows = M._Rows()
        local entry
        for _, r in ipairs(rows) do if r:IsShown() and r.item and r.item.section and r.item.text == SM.MINE then entry = r end end
        t:ok(entry ~= nil, "with My professions in it")
        if entry then
            t:runs("and it pops out", entry:GetScript("OnEnter"), entry)
            local lines = 0
            for _, r in ipairs(flyRows) do
                if r:IsShown() and r.item and r.item.rule then
                    lines = lines + 1
                    t:ok(r.line:IsShown() and not r.text:IsShown() and not r.mark:IsShown(), "a line, no words, no tick")
                    t:near(r:GetHeight(), 7, 0.1, "and thin")
                    t:runs("a click on it does nothing", r:GetScript("OnClick"), r, "LeftButton")
                end
            end
            local f = flyRows[1]:GetParent()
            t:ok(lines == 3 or (f.most or 1) > 1, "its three lines: " .. lines)
            t:ok(f:GetHeight() <= M.Room() + 1, "no taller than the screen has room for")
        end
        M:Close()
    end) end)
end)

ns:Register("test", "click: the small arrow's rows are there only while it's the way in use, and come as you choose it", function(t)
    local N, M = ns.nav, ns.menu
    local way = "minimap"
    with(N, "ProfShow", function() return way end, function() with(N, "SetProfShow", function(_, mode) way = mode end, function()
        local items = N.ProfShowItems()
        local function there(text) return find(M.Here(items), text) ~= nil end
        t:ok(there("On the route") and not there("Docked") and not there("The name") and not there("small profession arrow"), "on the minimap only: nothing of the small arrow")
        local function choose(text)
            t:runs(text, find(items, text).func)
            for _, it in ipairs(items) do if it.refresh then it.refresh(it) end end
        end
        choose("A small arrow of their own")
        t:ok(there("Docked: beside") and there("The name above it") and there("Show its step's name"), "chosen: they're there")
        choose("A faint needle")
        t:ok(not there("Docked: beside") and there("Show its step's name"), "the needle has only its name")
        choose("On the route")
        t:ok(M.Here(items)[#M.Here(items)].text:find("^Off") ~= nil, "and away again")
        local plain = { { text = "a" }, { text = "b" } }
        t:ok(M.Here(plain) == plain, "a menu with nothing hidden is drawn as it is")
    end) end)
end)

ns:Register("test", "click: under On your way a left click opens the menu with your custom route first, and no Open it", function(t)
    local N, M, SM = ns.nav, ns.mapOverlay, ns.stepMenu
    near(function()
        local items = opened(function() M.ProfLineClick(UIParent, "LeftButton") end)
        t:eq(items and items[1].text, HERB.text, "the professions' line: its step's menu")
        t:ok(items and items[2].text == "Only go here" and items[3].text == "Do this first" and items[3].customAdd, "only this, and do it first")
        t:ok(items and not find(items, "Open it") and find(items, "Skip this step") and find(items, "Focus on Herbalism"), "the rest of it, without Open it")
        t:ok(M.ProfLineWords({ kind = "step" }):find("only this, do it first", 1, true), "its tooltip says so")
    end)
    local held
    with(N, "profChoice", nil, function() with(M, "HoldProf", function() held = true end, function() M.ProfLineClick(UIParent, "LeftButton") end) end)
    t:ok(held, "no step: the nearest herb stays on the map, as before")
    local line = { text = "Its quest line" }
    with(ns.focus, "AddLineItem", function() return line end, function()
        for _, left in ipairs({ true, false }) do
            local items = SM.Items(HERB, { left = left })
            local _, at = find(items, "Its quest line")
            t:ok(at and items[at - 1].customAdd, "its quest line is right under the step's own entry")
        end
    end)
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
        t:eq(it.text, "Focus on Herbalism", "offered")
        t:ok(not it.disabled and not it.checked, "Herbalism is known: it can")
        with(PF, "Start", function(names) started = names end, function() t:runs("the click", it.func) end)
        t:ok(started and #started == 1 and started[1] == "Herbalism", "professions mode with Herbalism alone")
        with(PF, "Only", function(p) return p == "Herbalism" end, function()
            with(PF, "Stop", function() stopped = true end, function()
                it = PF.OnlyItem("Herbalism")
                t:ok(it.text == "Focus on Herbalism" and it.checked, "ticked while it's on")
                t:runs("the click", it.func)
            end)
        end)
        t:ok(stopped, "and stops it")
        it = PF.OnlyItem("Alchemy")
        t:ok(it.disabled and it.tip:find("haven't learned Alchemy", 1, true), "one you don't have says why: " .. tostring(it.tip))
        t:ok(not PF.OnlyItem("Fishing").disabled, "Fishing anyone can learn")
    end)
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
