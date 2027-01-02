-- Self-tests for which dungeon Flow's dungeon windows open on, the dungeons to pick from (Nav/DungeonNow.lua), the
-- Dungeons section's order and a menu taller than the screen (Menu.lua), 26.52.73. Same harness as Modules/Tests.lua;
-- anything they touch is put back. They stand in for Flow's own functions only.

local _, ns = ...

local with = ns.tests.With

-- The player's own ticked runs that day: Excavation Site: Wetlands (all done) first in the saved set, by its number.
local function runs()
    return {
        { key = "16732:", dungeon = 16732, name = "Excavation Site: Wetlands", finished = true },
        { key = "16544:", dungeon = 16544, name = "City of Dalaran" },
        { key = "717:", dungeon = 717, name = "The Stockade", empty = true },
        { key = "796:Armory", dungeon = 796, name = "Scarlet Monastery Armory" },
        { key = "796:Graveyard", dungeon = 796, name = "Scarlet Monastery Graveyard" },
    }
end
local function route(...)
    local out = {}
    for i, key in ipairs({ ... }) do out[i] = { goal = { key = key } } end
    return out
end
local function names(list)
    local out = {}
    for i, r in ipairs(list) do out[i] = r.name end
    return table.concat(out, "; ")
end

ns:Register("test", "dungeon now: the one you're in, the first on your route, one with quests left, a finished one last", function(t)
    local N, D, DM = ns.dungeonNow, ns.dungeons, ns.dungeonMap
    local topOf = function(g) return D.TopOfGoal(g, function(id) return id == 14 and 16544 or nil end) end
    -- As it was: the saved order alone gives the finished one.
    t:eq(DM.Pick(nil, nil, { runs()[1].name, runs()[4].name }), "Excavation Site: Wetlands", "the saved order alone opened the finished dungeon")
    local order = N.Order(runs(), route("npc:1", "dungeon:796:Graveyard", "dungeon:796:Armory", "14:1"), topOf)
    t:eq(names(order), "Scarlet Monastery Graveyard; Scarlet Monastery Armory; City of Dalaran; The Stockade; Excavation Site: Wetlands",
        "by your route, then quests left, then none for you, then finished")
    t:eq(#order, 5, "none is lost")
    order = N.Order(runs(), {}, topOf)
    t:eq(order[1].name, "City of Dalaran", "nothing of them on the route: the first with quests left")
    t:eq(order[5].name, "Excavation Site: Wetlands", "the finished one last")
    t:eq(names(N.Order({ runs()[1] }, {}, topOf)), "Excavation Site: Wetlands", "the finished one when it's all there is")
    order = N.Order(runs(), route("dungeon:717:"), topOf)
    t:eq(order[1].name, "The Stockade", "one with no quests for you that you're on your way to comes first")
    t:eq(#N.Order(nil, nil, nil), 0, "none ticked: none")

    -- The same answer in the game, for both windows.
    local byKey = {}
    for _, r in ipairs(runs()) do byKey[r.key] = r end
    with(D, "PreparedKeys", function() return { "16732:", "16544:", "717:", "796:Armory", "796:Graveyard" } end, function()
    with(D, "Run", function(_, key) return byKey[key] end, function()
    with(D, "Current", function() return nil end, function()
    with(ns.nav, "plan", route("dungeon:796:Graveyard", "dungeon:796:Armory"), function()
        t:eq(DM.RunNames()[1], "Scarlet Monastery Graveyard", "Flow Dungeon Map's")
        t:eq((N.Key()), 796, "Flow Dungeon Quests'")
        with(D, "Current", function() return 721 end, function()
            t:eq((N.Key()), 721, "the dungeon you're in goes before them")
        end)
    end) end) end) end)
end)

ns:Register("test", "click: Flow Dungeon Quests, Flow Dungeon Map and its key open on the same dungeon", function(t)
    local N, D, DM, DW, DF = ns.dungeonNow, ns.dungeons, ns.dungeonMap, ns.dungeonWindow, ns.dungeonFocus
    local graveyard = { key = "796:Graveyard", dungeon = 796, name = "Scarlet Monastery Graveyard", list = {} }
    local fm, fq = DM._Frame(), DW._Frame()
    local mapWas, questsWas, picked, asked = fm and fm:IsShown(), fq and fq:IsShown(), DW.selected, DF.asked
    if fm then fm:Hide() end
    if fq then fq:Hide() end
    local ok, err = pcall(function()
        with(N, "Runs", function() return { graveyard } end, function()
        with(DM, "Inside", function() return nil end, function()
        with(D, "Current", function() return nil end, function()
        with(ns.dungeonWings, "Split", function(name)
            if name == graveyard.name then return "Scarlet Monastery", 796, "Graveyard" end
            if name == "Scarlet Monastery" or name == "Gnomeregan" then return name, name == "Gnomeregan" and 721 or 796 end
        end, function()
            DM:Show()
            local f = DM._Frame()
            t:ok(f.dungeon == "Scarlet Monastery" and f.wing == "Graveyard", "the map, on that wing")
            f:Hide()
            DF.Toggle()
            t:ok(f.dungeon == "Scarlet Monastery" and f.wing == "Graveyard", "its key and the Flow Tracker's button")
            f:Hide()
            DW.selected = 721
            with(D, "Available", function() return true end, function()
            with(D, "Catalog", function() return { { key = 721, name = "Gnomeregan" }, { key = 796, name = "Scarlet Monastery" } } end, function()
            with(D, "QuestList", function(_, key) return { dungeon = key, name = "x", list = {}, runKeys = {} } end, function()
                DW:Show()
                t:eq(DW.selected, 796, "the quests, though another was looked at before")
                DW:Show("gnomer")
                t:eq(DW.selected, 721, "one asked for by name")
                t:eq(f.dungeon, "Gnomeregan", "and the picture with it")
            end) end) end)
        end) end) end) end)
    end)
    DW.selected, DF.asked = picked, asked
    if DM._Frame() and not mapWas then DM._Frame():Hide() end
    if DW._Frame() and not questsWas then DW._Frame():Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "dungeon now: a dungeon with no picture shows its quests, not an empty window", function(t)
    local DM = ns.dungeonMap
    local rows = { { name = "Dig In", level = 28, kind = "done" }, { name = "Dig Out", level = 30, kind = "get" } }
    local text = DM.InsteadText("Excavation Site: Wetlands", rows, function(kind) return "<" .. kind .. ">" end)
    t:ok(text:find("Excavation Site: Wetlands", 1, true) and text:find("The game has no picture of this dungeon", 1, true), "its name, and that there's no picture")
    local known = { levels = "26-33", where = "Wetlands, west of Menethil Harbor", bosses = { "Test Digger", "Test Foreman" } }
    local more = DM.InsteadText("Excavation Site: Wetlands", rows, function() return "" end, known)
    t:ok(more:find("Level: 26-33", 1, true) and more:find("Entrance: Wetlands", 1, true) and more:find("Bosses: Test Digger, Test Foreman", 1, true),
        "with its levels, entrance and bosses: " .. more)
    t:ok(not text:find("Bosses:", 1, true) and not text:find("What Flow knows", 1, true), "what isn't known isn't there")
    t:ok(text:find("1 done, 1 to get", 1, true) and text:find("<get>Dig Out", 1, true), "its quests: " .. text)
    t:ok(DM.InsteadText("X", nil):find("aren't known yet", 1, true), "not read yet: said")
    t:ok(DM.InsteadText("X", {}):find("No quests known", 1, true), "none: said")
    local many = {}
    for i = 1, 30 do many[i] = { name = "Q" .. i, level = 20, kind = "get" } end
    t:ok(DM.InsteadText("X", many):find("and 14 more", 1, true), "a long list ends with how many more")

    -- The window itself, with the one walked square it had there.
    local f0 = DM._Frame()
    local was, name = f0 and f0:IsShown(), "Flow Test Site"
    local ok, err = pcall(function()
        with(DM, "Trails", function() return { [name] = { n = 1, n0 = 0, n1 = 0, w0 = 0, w1 = 0, cells = { ["0:0"] = true }, tries = 7027, said = 1 } } end, function()
        with(DM, "QuestsHere", function() return rows end, function()
            DM:ShowMap(name, nil)
            local f = DM._Frame()
            t:ok((f.instead:GetText() or ""):find("Dig Out", 1, true), "one square walked: its quests stand there")
            t:ok((f.note:GetText() or ""):find("no picture of this dungeon", 1, true), "and the line over it says why")
            t:eq(f.walk, nil, "the one square isn't drawn as a picture")
        end) end)
    end)
    local f = DM._Frame()
    if f and not was then f:Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)

ns:Register("test", "dungeon now: the dungeons to pick from, yours first, then near your level, the rest A to Z", function(t)
    local N, DM = ns.dungeonNow, ns.dungeonMap
    local list = {
        { name = "Black Temple", quests = 0 }, { name = "Zul'Farrak", quests = 12, lo = 44, hi = 54 }, { name = "Blackrock Depths", quests = 40, lo = 52, hi = 60 },
        { name = "Uldaman", quests = 20, lo = 41, hi = 51 }, { name = "Razorfen Downs", quests = 10, lo = 37, hi = 46 }, { name = "Gnomeregan", quests = 9, lo = 29, hi = 38 },
        { name = "Scarlet Monastery", quests = 10, lo = 30, hi = 46 }, { name = "The Drowned City", quests = 8, lo = 35, hi = 42 },
    }
    for _, e in ipairs(list) do e.known = N.Known(e, false) end
    t:eq(list[1].known, false, "no levels, no quests, never been in: this game says nothing about it")
    t:eq(N.Known({ quests = 0 }, true), true, "one you've been inside is known")
    local g = N.Groups(list, { inside = "Gnomeregan", route = { "Scarlet Monastery", "Scarlet Monastery" }, log = { ["Uldaman"] = 1, ["Scarlet Monastery"] = 3 },
        near = function(lo, hi) return ns.dungeons.Band(lo, hi, 37) == "now" end })
    t:eq(names(g.yours), "Gnomeregan; Scarlet Monastery; Uldaman", "the one you're in, on your route, in your quest log")
    t:eq(g.yours[3].why, "1 quest in your log", "and why each is there")
    t:eq(names(g.near), "The Drowned City; Razorfen Downs", "near your level, the lowest first")
    t:eq(names(g.rest), "Blackrock Depths; Zul'Farrak", "the rest A to Z")
    t:eq(names(g.other), "Black Temple", "the names this game doesn't list, apart")
    -- As a menu: the short part open, the long lists folded.
    local M = ns.menu
    local shown = M.Fold(DM.PickItems(g, "Uldaman", function() end))
    local sections, rows = {}, 0
    for _, it in ipairs(shown) do
        if it.section then sections[#sections + 1] = it.text elseif it.dungeon then rows = rows + 1 end
    end
    t:eq(rows, 5, "yours and those near your level are rows at once")
    t:eq(table.concat(sections, "; "), "All the others, A to Z; Names this game doesn't list", "the rest pops out")
    t:ok(pcall(N.GroupsNow), "the game's own list builds")
end)

ns:Register("test", "click: the Dungeons section starts with the two windows and the dungeon key's tick, then a rule", function(t)
    local D = ns.dungeons
    local run = { key = "test:now", name = "Test Halls", list = {}, empty = true, leadIns = {}, quests = {} }
    local windows = {}
    with(D, "Available", function() return true end, function()
    with(D, "Runs", function() return { } end, function()
    with(D, "empty", { run }, function()
    with(D, "PreparedKeys", function() return {} end, function()
        local items = ns.menu.Here(D:MenuItems())   -- (Auto's tick is over them only while it leads)
        t:ok(items[2].title and items[3].map and items[4].dungeonWindow and items[5].text == D.KEY_TEXT, "Flow Dungeon Map, Flow Dungeon Quests, the dungeon key's tick")
        t:ok(items[6].rule and not items[6].sep, "then a line that doesn't end the section")
        t:eq(items[7].run, run.key, "then the dungeons")
        with(ns.dungeonMap, "Show", function() windows[#windows + 1] = "map" end, function() pcall(items[3].func) end)
        with(ns.dungeonWindow, "Show", function() windows[#windows + 1] = "quests" end, function() pcall(items[4].func) end)
        t:eq(table.concat(windows, " "), "map quests", "and each opens")
        local section
        for _, it in ipairs(ns.menu.Fold(items)) do if it.section and it.text == "Dungeons" then section = it end end
        t:ok(section == nil or #section.sub >= 5, "all in the one section")
    end) end) end) end)
end)

-------------------------------------------------------------------------------
-- A menu taller than the screen
-------------------------------------------------------------------------------
ns:Register("test", "menu: a list too long for the screen: which rows show", function(t)
    local M = ns.menu
    local h = {}
    for i = 1, 10 do h[i] = 18 end
    local first, last, most = M.View(h, 180, 1)
    t:ok(first == 1 and last == 10 and most == 1, "everything fits: all of it, nothing to scroll")
    local room = 18 * 4 + 2 * M.MORE_H
    first, last, most = M.View(h, room, 1)
    t:ok(first == 1 and last == 4 and most == 7, "four fit: the first four, and it goes on to the seventh")
    first, last = M.View(h, room, 99)
    t:ok(first == 7 and last == 10, "never past the end")
    first, last = M.View(h, room, -3)
    t:ok(first == 1 and last == 4, "nor before the start")
    h[9] = 7   -- (a rule)
    first, last = M.View(h, room, 7)
    t:ok(first == 7 and last == 10, "rows of other heights are counted as they are")
    t:eq(M.ViewFor(h, room, 1, 6), 3, "on to a row that's further down")
    t:eq(M.ViewFor(h, room, 5, 2), 2, "or back up to one")
    t:eq((M.View({ 500 }, 100, 1)), 1, "one row taller than the room is still shown")
end)

ns:Register("test", "click: a menu and a pop-out taller than the screen fit it and scroll with the wheel", function(t)
    local M = ns.menu
    M:Close()
    local hit
    local items = { { title = true, text = "Long menu" } }
    for i = 1, 60 do items[#items + 1] = { text = "Row " .. i, func = function() hit = i end } end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { title = true, text = "Long section" }
    for i = 1, 60 do items[#items + 1] = { text = "Sub " .. i, stay = true, func = function() hit = 100 + i end } end
    local function shownIn(list)
        local n, a, b = 0, nil, nil
        for _, r in ipairs(list) do if r:IsShown() then n = n + 1; a = a or r; b = r end end
        return n, a, b
    end
    local ok, err = pcall(function()
        with(M, "Room", function() return 300 end, function()
        with(M, "HiddenWindowItems", function() return {} end, function()
            t:ok(M:Open(items), "it opens")
            local f, fly = _G.FlowMenu, _G.FlowMenuSection
            local rows, flyRows = M._Rows()
            -- (The game rounds a size: 300 reads back as 300.00003.)
            t:ok(f:GetHeight() <= 300.5, "no taller than there's room for: " .. tostring(f:GetHeight()))
            local n, a = shownIn(rows)
            t:ok(n > 5 and n < 20 and a.item.text == "Long menu", "the first rows show (" .. n .. ")")
            t:ok(f.moreDown:IsShown() and (f.moreDown.text:GetText() or ""):find("more", 1, true), "and that there's more: " .. tostring(f.moreDown.text:GetText()))
            local wheel = f:GetScript("OnMouseWheel")
            wheel(f, -1)
            _, a = shownIn(rows)
            t:eq(a.item.text, "Row 3", "the wheel moves it on")
            t:ok((f.moreUp.text:GetText() or ""):find("3 more", 1, true), "with more above now")
            pcall(a:GetScript("OnClick"), a, "LeftButton")
            t:eq(hit, 3, "a row scrolled to is the one clicked")
            -- To the end: the folded section's row, and its pop-out scrolls too.
            M:Open(items)
            for _ = 1, 60 do wheel(f, -1) end
            local _, _, last = shownIn(rows)
            t:ok(last.item.section and last.item.text == "Long section", "the last row is reached")
            local at = f.at
            wheel(f, -1)
            t:eq(f.at, at, "and it stops there")
            pcall(last:GetScript("OnEnter"), last)
            t:ok(fly:IsShown() and fly:GetHeight() <= 300.5, "the pop-out fits the screen")
            fly:GetScript("OnMouseWheel")(fly, -1)
            local _, sub = shownIn(flyRows)
            t:eq(sub.item.text, "Sub 4", "and scrolls")
            pcall(sub:GetScript("OnClick"), sub, "LeftButton")
            _, sub = shownIn(flyRows)
            t:ok(hit == 104 and sub.item.text == "Sub 4", "a tick set in it leaves it where it was")
            pcall(last:GetScript("OnEnter"), last)
            _, sub = shownIn(flyRows)
            t:eq(sub.item.text, "Sub 4", "back over its row: still there")
            fly.moreDown:GetScript("OnClick")(fly.moreDown)
            t:ok(fly.at > 10, "a click on the strip goes a page on")
            -- Opened on a section that's out of sight (going back a level): it's brought into view.
            M:Open(items, { section = "Long section", flyRow = 7 })
            t:ok(fly:IsShown() and last:IsShown() and fly.at == 7, "back to a section far down: in view, where you'd scrolled to")
            -- A short one again: everything, no strips.
            M:Open({ { title = true, text = "Short" }, { text = "One" } })
            n = shownIn(rows)
            t:ok(n == 2 and not f.moreDown:IsShown() and not f.moreUp:IsShown(), "a short menu is as it was")
        end) end)
    end)
    M:Close()
    t:ok(ok, "no error: " .. tostring(err))
end)
