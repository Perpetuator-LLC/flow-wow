-- Self-tests for the Flow Router's menu saying what it does (26.52.81): rows with a box and a menu (Menu.lua Menu.Tick), the
-- Dungeons section's ticks, "On the map" (Nav/OnTheMap.lua), what's left in the zones you ticked (Nav/ZonesLeft.lua),
-- and the Flow Dungeon Map tab on the world map (Nav/GroupFinderTab.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

local function menuShown() return _G.FlowMenu and _G.FlowMenu:IsShown() end
local function closeMenu() if ns.menu then ns.menu:Close() end end

-- "it's not intuitive because it looks like it's just going to do a checkbox": the box is one, the name opens the menu.
ns:Register("test", "click: a menu row with a box: the box ticks and the menu stays, the name opens its menu, Ctrl + click ticks", function(t)
    local M = ns.menu
    if InCombatLockdown() then return end
    closeMenu()
    local on, opened = false, 0
    local it = { text = "Test Halls", checked = false, opens = true, tick = function() on = not on end,
        refresh = function(r) r.checked = on end, func = function() opened = opened + 1 end }
    local plain = { text = "A plain tick", checked = true, stay = true, func = function() end }
    t:ok(M.HasBox(it) and not M.HasBox(plain), "only a row with a tick of its own has a box")
    t:ok(not M.HasBox({ text = "x", disabled = true, tick = it.tick }), "not a greyed one")
    t:eq(M.Mark(it), "", "no tick sign beside the box")
    t:eq(M.Mark(plain), M.TICK, "a plain tick keeps its sign")
    with(ns.nav, "CtrlHeld", function() return false end, function()
        M:Open({ it, plain })
        local f = _G.FlowMenu
        local row, other
        for _, c in ipairs({ f:GetChildren() }) do
            if c.item == it then row = c elseif c.item == plain then other = c end
        end
        t:ok(row ~= nil and row.box ~= nil, "the row is drawn with a box")
        if not (row and row.box) then closeMenu() return end
        t:ok(row.box:IsShown() and not row.box:GetChecked(), "drawn empty while it's off")
        t:ok(row.arrow:IsShown(), "and its arrow says it opens something")
        t:ok(not (other and other.box and other.box:IsShown()), "a plain row has none")
        t:ok(pcall(row.box:GetScript("OnClick"), row.box, "LeftButton"), "a click on the box runs")
        t:ok(on and opened == 0, "it ticks, and opens nothing")
        t:ok(menuShown(), "the menu stays open")
        t:ok(row.box:GetChecked() and true or false, "and the box shows it")
        t:ok(pcall(row.box:GetScript("OnClick"), row.box, "LeftButton") and not on, "again: off")
        with(ns.nav, "CtrlHeld", function() return true end, function() M.Click(it) end)
        t:ok(on and opened == 0 and menuShown(), "Ctrl + click on the name: the box, and the menu stays")
        M.Click(it)
        t:ok(opened == 1 and on, "a click on the name: its own menu, the tick as it was")
        t:ok(not menuShown(), "which takes this one's place")
    end)
    closeMenu()
end)

ns:Register("test", "click: a dungeon's row has a box that takes it off your route, a finished one too", function(t)
    local D, M = ns.dungeons, ns.menu
    local run = D.NewRun(-931, "Test Halls")
    run.lo, run.hi, run.list, run.ready = 33, 35, {}, {}
    local ticked, asked = { [run.key] = true }, {}
    with(D, "IsPrepared", function(_, key) return ticked[key] == true end, function()
    with(D, "SetRunMode", function(_, r, mode) asked[#asked + 1] = r.key .. " " .. mode; ticked[r.key] = mode ~= "off" or nil end, function()
        local row = D._runRow(run)
        t:ok(M.HasBox(row) and row.opens and type(row.func) == "function", "a box, and a menu")
        t:ok(row.checked == true, "ticked")
        t:ok(M.Tick(row), "its box runs")
        row.refresh(row)
        t:ok(row.checked == false and asked[1] == run.key .. " off", "off your route")
        M.Tick(row); row.refresh(row)
        t:ok(row.checked == true and asked[2] == run.key .. " with", "and back on, with your other steps")
    end) end)
    local words = D.StaleText({ name = "Shadowfang Keep" })
    t:ok(words:find("ticked", 1, true) and not D.StaleText({ name = "Shadowfang Keep" }, true):find("ticked", 1, true), "a finished run's words follow its box")
end)

-- "I just want to turn off the ones that I have the quest on": the ticked runs with one of your quests, and those without.
ns:Register("test", "click: 'Only those I have quests for' unticks the dungeons with none in your log", function(t)
    local D = ns.dungeons
    local runs = { a = { key = "a", name = "Alpha", ready = { {} } }, b = { key = "b", name = "Beta", ready = {} }, c = { key = "c", name = "Gamma" } }
    local keys = { "a", "b", "c", "gone" }
    local keep, drop = D.ByLog(keys, function(k) return runs[k] end)
    t:eq(D.Names(keep), "Alpha", "one with a quest in the log")
    t:eq(D.Names(drop), "Beta, Gamma", "those without; one that can't be read is left alone")
    local off, more = {}, {}
    with(D, "PreparedKeys", function() return keys end, function()
    with(D, "Run", function(_, k) return runs[k] end, function()
    with(D, "SetRunMode", function(_, r, mode, m) off[#off + 1] = r.key .. " " .. mode; more[#more + 1] = m and 1 or 0 end, function()
        local it = D:KeepItem()
        t:ok(it.text == D.KEEP_TEXT and it.stay and not it.disabled, "its row, the menu stays")
        local tip = table.concat(it.tipLines, "\n")
        t:ok(tip:find("Unticks: Beta, Gamma", 1, true) and tip:find("Stays: Alpha", 1, true), "it names what goes and what stays")
        t:ok(pcall(it.func), "a click runs")
        t:eq(table.concat(off, ","), "b off,c off", "only those without a quest")
        t:eq(table.concat(more, ","), "1,0", "the route is gathered once, at the end")
        keys = { "a" }
        it.refresh(it)
        t:ok(it.disabled, "nothing to untick: greyed")
        t:eq(D:ClearItem().text:sub(1, 21), "Clear the dungeon run", "one ticked")
        keys = { "a", "b" }
        t:eq(D:ClearItem().text, "Clear all 2 dungeon runs", "two")
        keys = {}
        local clear = D:ClearItem()
        t:ok(clear.disabled and clear.text == "Clear the dungeon runs", "none: greyed, still there, and not the words of the steps' own Clear all")
    end) end) end)
end)

-- "What do you show in a continent view? What do you show in a zone view?"
ns:Register("test", "click: 'On the map' has how many zones zoomed out and how many steps zoomed in, and marks the open map's", function(t)
    local OM, MO, N = ns.onMap, ns.mapOverlay, ns.nav
    local text, now = OM.Heading("out", "out", true)
    t:ok(text == OM.OUT and now, "a continent's map open: the first heading is marked")
    t:ok(not select(2, OM.Heading("in", "out", true)), "and not the second")
    t:ok(select(2, OM.Heading("in", "in", true)) and not select(2, OM.Heading("out", "in", true)), "a zone's map: the second")
    t:ok(not select(2, OM.Heading("in", nil, true)) and not select(2, OM.Heading("out", nil, true)), "the map closed: neither")
    text, now = OM.Heading("out", "out", false)
    t:ok(text == OM.SAME and not now and select(2, OM.Heading("in", "out", false)), "no marks when zoomed out: the steps' choice is the one there too")
    with(OM, "ViewNow", function() return "in" end, function()
    with(MO, "OverviewOn", function() return true end, function()
        local heads, zones, steps, under = {}, {}, {}, nil
        for _, it in ipairs(OM.Items()) do
            if it.mapView then under = it.mapView; heads[under] = it end
            if it.zonesShown then t:eq(under, "out", "zones under zoomed out"); zones[it.zonesShown] = it end
            if it.stepsShown then t:eq(under, "in", "steps under zoomed in"); steps[it.stepsShown] = it end
        end
        t:ok(heads.out and heads["in"], "two headings")
        t:ok(heads["in"].text:find(OM.NOW, 1, true) and not heads.out.text:find(OM.NOW, 1, true), "the open map's says so")
        for key, it in pairs(zones) do t:ok(#it.tipLines == 3 and it.stay, "zones, " .. tostring(key) .. ": says what is drawn") end
        for key, it in pairs(steps) do t:ok(#it.tipLines == 3 and it.stay, "steps, " .. tostring(key) .. ": says what is drawn") end
        local steps0, area0, zones0 = ns.db.nav.stopsShown, ns.db.nav.stopsArea, ns.db.nav.zonesShown
        t:ok(steps[5] and pcall(steps[5].func), "a click on 5 steps")
        steps[5].refresh(steps[5]); steps[3].refresh(steps[3])
        t:ok(N:StopsShown() == 5 and steps[5].checked and not steps[3].checked, "five, and its mark moves")
        t:ok(zones[3] and pcall(zones[3].func), "a click on 3 zones")
        zones[3].refresh(zones[3])
        t:ok(MO.ZonesShown() == 3 and zones[3].checked and N:StopsShown() == 5, "three zones; the steps' choice is its own")
        ns.db.nav.stopsShown, ns.db.nav.stopsArea, ns.db.nav.zonesShown = steps0, area0, zones0
        if ns.routeTracker then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
    end) end)
    -- The Zones section is only about which zones to quest in.
    for _, it in ipairs(N.ZoneMenuItems()) do t:ok(it.zonesShown == nil, "no map choice among the zones") end
end)

-------------------------------------------------------------------------------
-- What's left in a zone.
-------------------------------------------------------------------------------

-- What Flow knows, for a level 38: nothing taken, hidden or ticked; `more` changes one thing.
local function known(more)
    local no = function() return false end
    local o = { level = 38, floor = 33, ceiling = 40, taken = no, done = no, inLog = no, hidden = no, rival = no, why = function() end, opener = function() end }
    for k, v in pairs(more or {}) do o[k] = v end
    return o
end

ns:Register("test", "zones left: each quest is what it is to you, and those never yours aren't counted", function(t)
    local L = ns.zonesLeft
    local function kind(q, more, top) q.id = q.id or 1; q.giver = q.giver ~= false; return L.Kind(q, top or 10, known(more)) end
    t:eq(kind({ level = 38 }, nil, 45), "take", "at your level")
    t:eq(kind({ level = 12 }), "low", "far below you")
    t:eq(kind({ level = 40 }, { why = function(_, slack) if slack < 40 then return "high" end end }, 45), "high", "above you: it comes")
    local k, why = kind({ level = 60 })
    t:ok(k == "never" and why == "filed", "a level 60 cloth donation in a level 1-10 zone is only filed there")
    k, why = kind({ level = 12, giver = false })
    t:ok(k == "never" and why == "nogiver", "no one gives it")
    t:eq(kind({ level = 38, giver = false, item = true }, nil, 45), "found", "something you find starts it")
    k, why = kind({ level = 12, raw = { parentQuest = 7 } }, { done = function(id) return id == 7 end })
    t:ok(k == "never" and why == "parent", "a part of a quest you've done")
    t:eq(kind({ level = 12, raw = { parentQuest = 7 } }, { inLog = function(id) return id == 7 end }), nil, "a part of one you're on: said by that one")
    for _, code in ipairs({ "race", "class", "gone", "offered" }) do
        k, why = kind({ level = 12 }, { why = function() return code end })
        t:ok(k == "never" and why == code and L.WHY[code], "never yours: " .. code)
    end
    k = kind({ level = 40 }, { why = function(_, slack) if slack == 0 then return "high" end return "class" end }, 45)
    t:eq(k, "never", "above you, and another class's: never")
    k, why = kind({ level = 6 }, { why = function() return "eligible", "needs Alchemy 1" end })
    t:ok(k == "need" and why == "needs Alchemy 1", "a profession you haven't")
    local first = { id = 2, name = "The Hunt" }
    k, why = kind({ level = 30 }, { why = function() return "needs", 2 end, opener = function() return first end }, 30)
    t:ok(k == "after" and why == first, "waits for another, which is named")
    k = kind({ level = 30 }, { why = function() return "needs", 2 end, opener = function() return { name = "X", never = "race" } end }, 30)
    t:eq(k, "never", "waits for one you can never do")
    t:eq(kind({ level = 38 }, { unpicked = function() return true end }, 45), "dungeon", "for a dungeon you haven't ticked")
    t:eq(kind({ level = 38 }, { hidden = function() return true end }, 45), "hidden", "you skipped it")
end)

ns:Register("test", "zones left: the row's words, its tooltip and the diagnostics' split", function(t)
    local L = ns.zonesLeft
    local function sum(list) return L.Sum(list, 33) end
    local function q(kind, level, arg, xp) return { id = 1, name = "Q" .. level, level = level, kind = kind, arg = arg, xp = xp or 100 } end
    t:eq(L.Words(sum({ q("low", 12), q("low", 24), q("never", 60, "filed") })), "done: 2 left, all far below you", "nothing to go back for")
    t:eq(L.Words(sum({ q("low", 12) })), "done: 1 left, far below you", "one")
    t:eq(L.Words(sum({ q("never", 60, "filed") })), "done: nothing left for you here", "only junk")
    t:eq(L.Words(sum({ q("high", 41), q("high", 42), q("high", 43) })), "done for now: 3 above your level", "above you")
    local hunt = { name = "The Hunt", level = 34, zone = "Ashenvale" }
    local s = sum({ q("after", 35, hunt, 3000), q("after", 35, hunt, 3000), q("after", 36, { name = "Other", inLog = true }, 3000), q("high", 41), q("need", 6, "needs Alchemy 1"), q("never", 60, "filed") })
    t:eq(L.Words(s), "done for now: 3 wait for another quest, 1 above your level", "both")
    t:ok(L.Words(sum({ q("after", 24, hunt), q("low", 12) })):find("^done: 1 waits for another quest, far below you") ~= nil, "waiting, but far below: done")
    local tip = table.concat(L.TipLines(s, 3500), "\n")
    t:ok(tip:find("2 after \"The Hunt\" (Ashenvale, level 34)", 1, true), "which quest opens them, and where: " .. tip)
    t:ok(tip:find("1 after \"Other\" (in your log)", 1, true), "or that it's in your log")
    t:ok(tip:find("worth doing", 1, true), "and whether the XP is worth it")
    t:ok(tip:find("Not counted: 1 you lack something for (needs Alchemy 1)", 1, true), "what isn't counted")
    t:eq(L.Worth(500, 3500), "little XP", "far less than at your level")
    local split = L.SplitText(s)
    t:ok(split:find("^4 left of 6 not done") and split:find("not for you 1: 1 for a much higher level", 1, true), "the split: " .. split)
    -- In the row.
    local N = ns.nav
    local c = { zone = 1, name = "Mulgore", on = true, done = true, level = 38, range = { 1, 10 }, left = sum({ q("low", 12) }) }
    local text = N.ZoneChoiceText(c)
    t:ok(text:find("done: 1 left, far below you", 1, true) and not text:find("at your level now", 1, true), "the row: " .. text)
    t:ok(pcall(N.ZoneChoiceTip, c), "its tooltip builds")
end)

-- "Should I just be turning these off when they say none at your level now?"
ns:Register("test", "click: one row unticks the zones with nothing for you now, and only those", function(t)
    local N = ns.nav
    local work = { [901] = { zone = 901, name = "Mulgore", done = true }, [902] = { zone = 902, name = "Desolace" }, [903] = { zone = 903, name = "Ashenvale", done = true },
        [904] = { zone = 904, name = "Elsewhere", done = true } }
    local spent = N.SpentZones({ [901] = true, [902] = true, [903] = true }, work)
    t:ok(#spent == 2 and spent[1].name == "Ashenvale" and spent[2].name == "Mulgore", "the ticked ones that are done, by name; not one you haven't ticked")
    local text, tip = N.UntickWords(spent, true)
    t:eq(text, "Untick the 2 zones with nothing for you now", "its words")
    t:eq(tip[2], "Ashenvale, Mulgore.", "it names them")
    t:ok(tip[3]:find("Nothing is lost", 1, true) and tip[3]:find("stay on your route", 1, true), "and says nothing is lost")
    t:ok(select(2, N.UntickWords(spent, false))[3]:find("finished ones are still handed in", 1, true), "true to the other setting too")
    t:eq((N.UntickWords({ spent[1] }, true)), "Untick the 1 zone with nothing for you now", "one")
    -- The click, on ticks of the test's own (no route mode, and nothing asked of the route).
    with(ns.routeMode, "On", function() return nil end, function()
    with(ns.routeMode, "Ask", function() return nil end, function()
    with(N, "RequestCollect", function() end, function()
    with(N, "zoneWork", work, function()
    with(ns.db.nav, "zonesOn", { [901] = true, [902] = true, [903] = true }, function()
        local it = N.UntickItem()
        t:ok(it and it.stay and it.untick, "the row is there")
        t:ok(it and pcall(it.func), "a click runs")
        local on = ns.db.nav.zonesOn
        t:ok(on[902] and not on[901] and not on[903], "only the zone with something for you stays ticked")
        if it then it.refresh(it) end
        t:ok(it and it.disabled, "then it's greyed")
        t:eq(N.UntickItem(), nil, "and gone the next time")
    end) end) end) end) end)
end)

-- "I really wish we had just a button to open up the dungeon map ... it's just one click."
ns:Register("test", "click: the Flow Dungeon Map tab on the world map opens it, and closes it on a second click", function(t)
    local DM = ns.dungeonMap
    local def = ns:Get("gameButton", "dungeonsmap")
    t:ok(def ~= nil, "a tab of its own")
    if not def then return end
    local quests = ns:Get("gameButton", "questlog")
    t:eq(def.frames[1], quests.frames[1], "on the map window, as Flow Quest Log's")
    t:ok(def.beside == "questlog" and def.above, "beside that one")
    t:eq(def.label, "Flow Dungeon Map", "named as the window")
    local shown, opened = false, 0
    local fake = { IsShown = function() return shown end, Hide = function() shown = false end }
    with(DM, "_Frame", function() return fake end, function()
    with(DM, "Open", function() opened = opened + 1; shown = true end, function()
        t:ok(pcall(def.click) and opened == 1 and def.isOpen(), "a click opens it")
        t:ok(pcall(def.click) and opened == 1 and not def.isOpen(), "another closes it")
        -- Flow Quest Log's own button.
        if not InCombatLockdown() then
            local QR = ns.questReview
            local was = QR._Frame() and QR._Frame():IsShown()
            if not was then pcall(QR.Show, QR) end
            local f = QR._Frame()
            t:ok(f and f.dungeons ~= nil, "Flow Quest Log has a Dungeons button")
            if f and f.dungeons then
                t:ok(pcall(f.dungeons:GetScript("OnClick"), f.dungeons) and opened == 2, "which opens it too")
            end
            if f and not was then f:Hide() end
        end
    end) end)
end)
