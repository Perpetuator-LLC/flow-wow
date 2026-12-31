-- Self-tests for finding a quest (Quests/QuestFind.lua) and Flow Quest Log's search box (Quests/QuestSearch.lua), 26.53.117.
-- Same harness as Modules/Tests.lua.
--
-- The case: 31 Dec 2026. "You're Hired!" asks for "Waylaid Crates delivered"; "way" in the game's quest log finds it.

local _, ns = ...

local with = ns.tests.With
local QF, QS = ns.questFind, ns.questSearch

-- A quest log and quest data of our own, in the place of the game's and Questie's.
local LOG = {
    { id = 101, title = "You're Hired!", header = "Stranglethorn Vale", objectives = { { text = "1/3 Waylaid Crates delivered" } } },
    { id = 102, title = "The Way to Auberdine", header = "Darkshore", objectives = { { text = "Speak with the harbourmaster" } } },
    { id = 103, title = "Raising Spirits", header = "Arathi Highlands", objectives = { { text = "Highland Raptor Eye: 4/10" } } },
}
local TOLD = {
    [101] = { "The merchants of the bay lose a crate on every road.\n\nBring three of them back and I will see that you are paid.", "Deliver crates to the trader.", { "Trader's Purse" } },
    [102] = { "Go.", "Find the ship.", {} },
    [103] = { "A long way from home, the spirits stir.", "Gather the eyes.", {} },
}
local DATA = {
    Quest = {
        [101] = { name = "You're Hired!", startedBy = { { 1 } }, finishedBy = { { 1 } }, zoneOrSort = 33 },
        [102] = { name = "The Way to Auberdine", zoneOrSort = 148 },
        [103] = { name = "Raising Spirits", objectives = { nil, nil, { { 11 } } }, zoneOrSort = 45 },
        [201] = { name = "Wayward Sons", startedBy = { { 2 } }, zoneOrSort = 45 },
        [202] = { name = "A Lost Purse", objectives = { { { 3 } } }, startedBy = { nil, nil, { 12 } }, zoneOrSort = 33 },
        [203] = { name = "Spices for the Cook", objectives = { nil, nil, { { 13 } } }, objectivesText = { "The cook wants spices from the caravan." }, zoneOrSort = 33 },
    },
    NPC = { [1] = { name = "Dockmaster Orrin", zoneID = 33 }, [2] = { name = "Old Bess", zoneID = 45 }, [3] = { name = "Waylaying Bandit", zoneID = 33 },
        [4] = { name = "Highland Fleshstalker", zoneID = 45 } },
    Item = { [11] = { name = "Raptor Eye", npcDrops = { 4 } }, [12] = { name = "Torn Purse" }, [13] = { name = "Caravan Spices" } },
    Object = {},
}
local ZONES = { [33] = "Stranglethorn Vale", [45] = "Arathi Highlands", [148] = "Darkshore" }

-- Runs fn with all of that, nothing read yet, and leaves the search as it was.
local function data(fn)
    local E, was = QF.env, {}
    local new = {
        log = function() return LOG end,
        told = function(id) local d = TOLD[id] return d[1], d[2], d[3] end,
        ids = function() return { 101, 102, 103, 201, 202, 203 } end,
        name = function(id) return DATA.Quest[id].name end,
        field = function(what, id, field) return DATA[what][id] and DATA[what][id][field] end,
        zone = function(area) return ZONES[area] end,
    }
    local kept = { mine = QF.mine, names = QF.names, reading = QF.reading, users = QF.users }
    for k, v in pairs(new) do was[k], E[k] = E[k], v end
    QF.mine, QF.names, QF.reading, QF.users = nil, nil, false, {}
    local ok, err
    with(QF, "later", function() end, function() with(QS, "later", function() end, function() ok, err = pcall(fn) end) end)
    QF.users = {}
    QF.Leave("test")
    for k in pairs(new) do E[k] = was[k] end
    QF.mine, QF.names, QF.reading, QF.users = kept.mine, kept.names, kept.reading, kept.users
    if not ok then error(err, 0) end
end
local function ids(hits)
    local out = {}
    for i, h in ipairs(hits or {}) do out[i] = h.id end
    return table.concat(out, " ")
end

ns:Register("test", "quest find: a name first, then an objective, then the rest, each says where", function(t)
    local rows = {
        QF.Entry(1, "Spirits", { { "zone", "Wayfarer Vale" }, { "text", "All the way there" } }),
        QF.Entry(2, "You're Hired!", { { "text", "on every road, the wayside is full" }, { "objective", "Waylaid Crates delivered" } }),
        QF.Entry(3, "A Long Way", {}),
        QF.Entry(4, "Wayward Sons", {}),
        QF.Entry(5, "Nothing", { { "item", "Rope" } }),
    }
    local hits = QF.Pick(rows, QF.Typed("Way"))
    t:eq(ids(hits), "4 3 2 1", "the name begins with it, has a word that does, an objective, a zone")
    t:eq(QF.Where(hits[1], "way"), nil, "found by its name: nothing to say")
    t:eq(QF.Where(hits[3], "way"), "objective: Waylaid Crates delivered", "its objective, not its text")
    t:eq(QF.Where(hits[4], "way"), "zone: Wayfarer Vale", "its zone")
    local two, more = QF.Pick(rows, "way", 2)
    t:ok(#two == 2 and more == 2, "two of them, two more")
    t:eq(ids((QF.Pick(rows, QF.Typed("youre hired")))), "2", "the apostrophe doesn't matter")
    t:eq(ids((QF.Pick(rows, QF.Typed("hired crates")))), "2", "words from its name and its objective")
    t:eq(ids((QF.Pick(rows, QF.Typed("crates waylaid")))), "2", "in another order")
    t:eq(ids((QF.Pick(rows, QF.Typed("hired rope")))), "", "both words must be there")
end)

ns:Register("test", "quest find: a text is cut to what's around the match, an objective loses its count", function(t)
    local text = "The merchants of the bay lose a crate on every road.\n\nBring three of them back and I will see that you are paid."
    local s = QF.Snippet(text, "bring three")
    t:ok(s:find("Bring three", 1, true) ~= nil and #s < 80, "around it: " .. s)
    t:ok(s:sub(1, 3) == "..." and s:sub(-3) == "...", "cut on both sides")
    t:eq(QF.Snippet("Short text", "text"), "Short text", "a short one whole")
    t:eq(QF.ObjectiveWords("1/3 Waylaid Crates delivered"), "Waylaid Crates delivered", "the count first")
    t:eq(QF.ObjectiveWords("Highland Raptor Eye: 4/10"), "Highland Raptor Eye", "the count last")
    t:eq(QF.Typed("w"), nil, "one letter is too short")
    t:eq(QF.Typed("  Way "), "way", "spaces around it don't count")
end)

ns:Register("test", "quest find: names are in first, then items, mobs, people and zones; all of it is forgotten after", function(t)
    data(function()
        local told = 0
        QF.Use("test", function() told = told + 1 end)
        local r = QF.Search("way")
        t:eq(ids(r.mine), "102 101 103", "yours at once: a name, an objective, a text")
        t:ok(r.wait and #r.others == 0, "the others are still being read")
        QF.Rush()
        t:ok(told > 0, "the window is told when more is in")
        r = QF.Search("way")
        t:eq(ids(r.others), "201 202", "then the others: a name, a mob")
        t:eq(QF.Where(r.others[2], r.typed), "mob or object: Waylaying Bandit", "the mob it's about")
        t:ok(not r.wait, "all read")
        t:eq(ids(QF.Search("orrin").mine), "101", "who gives it")
        t:eq(ids(QF.Search("fleshstalker").mine), "103", "who drops its item")
        t:eq(ids(QF.Search("trader's purse").mine), "101", "what it gives")
        t:eq(ids(QF.Search("torn purse").others), "202", "the item it starts from")
        t:eq(ids(QF.Search("stranglethorn").others), "202 203", "its zone")
        QF.mine = nil   -- (the log changed)
        t:eq(ids(QF.Search("orrin").mine), "101", "read again, the data's part is kept")
        QF.Leave("test")
        t:ok(QF.names == nil and QF.mine == nil, "nobody looks any more: gone")
    end)
end)

ns:Register("test", "plan find: a quest is found by its objective, and its row says so", function(t)
    local F, V, Q = ns.planFind, ns.planView, ns.quests
    data(function()
        with(Q, "InLog", function(_, id) return id == 101 or id == 102 or id == 103 end, function()
            local rows = F.Quests("way")
            t:ok(rows[2] and rows[2].id == 101 and rows[2].where == "objective: Waylaid Crates delivered", "You're Hired! by its objective")
            local line
            for _, l in ipairs(V.Found({ runs = {}, zones = {}, quests = rows, more = {} })) do if l.quest == 101 then line = l end end
            t:ok(line and line.text:find("Waylaid Crates delivered", 1, true) ~= nil, "said on its row")
            t:ok(line and table.concat(line.tip, " "):find("Found by its objective", 1, true) ~= nil, "and when you point at it")
        end)
    end)
end)

-- Flow Quest Log, opened on that log. fn(f)
local function window(t, fn)
    local QR, ZQ = ns.questReview, ns.zoneQuests
    if InCombatLockdown() then return end
    local rows = {}
    for i, q in ipairs(LOG) do
        rows[i] = { id = q.id, title = q.title, word = i == 3 and "drop" or "now", why = "a reason", level = 30, inLog = true, zone = 40 + i, zoneName = q.header,
            place = { key = "z:" .. (40 + i), name = q.header, zone = 40 + i, cont = 0 }, zones = { [40 + i] = { name = q.header } } }
    end
    ns.tests.QuestLogAside(function()
        data(function()
            with(QR, "Rows", function() return rows end, function() with(ns.questHere, "Now", function() return { key = 43, name = "Arathi Highlands" } end, function()
            with(ZQ, "Context", function() return {} end, function()
            with(ZQ, "Row", function(ent) return { id = ent.id, title = DATA.Quest[ent.id].name, word = "open", why = "you could take it", level = 30, zone = 43 } end, function()
                t:runs("ran", function() fn(QR:Show(), QR) end)
                QS.Clear(true)
            end) end) end) end)
        end)
        ns.menu:Close()
    end)(t)
end
local function listed(f)
    local out = {}
    for _, l in ipairs(f.lines) do out[#out + 1] = l.row and l.row.id or "-" end
    return table.concat(out, " ")
end

ns:Register("test", "click: Flow Quest Log's search sets every filter aside, and they're back when it's empty", function(t)
    window(t, function(f, QR)
        ns.questHere.SetHere(true)
        QR.PickFilter("log", "word", "drop")
        QR.Paint()
        local before = listed(f)
        t:ok(before:find("101", 1, true) == nil, "You're Hired! is filtered out")
        QS.Put("way"); QF.Rush(); QS.Rush()
        t:eq(listed(f), "102 101 103 - 201 202", "all that fit, yours first, then the others under a line")
        t:ok(not f.here:IsShown() and not f.drops:IsShown(), "the ticks are aside")
        t:ok(f.rows[2].text:GetText():find("objective: Waylaid Crates delivered", 1, true) ~= nil, "the row says where it matched")
        t:ok(f.sum:GetText():find("3 of your quests, 2 others", 1, true) ~= nil, "how many: " .. tostring(f.sum:GetText()))
        t:ok(QR.hereOn and not QR.AllOn(QR.filters.log.word), "nothing was written to the filters")
        QS.Put("")
        t:eq(listed(f), before, "the box empty: the same list as before")
        t:ok(f.here:IsShown() and f.drops:IsShown() and not f.filtered:IsShown(), "and the ticks")
    end)
end)

ns:Register("test", "click: Flow Quest Log's search, 'With my filters' keeps them on, and is off the next time", function(t)
    window(t, function(f, QR)
        QR.PickFilter("log", "word", "drop")
        QS.Put("way"); QF.Rush(); QS.Rush()
        t:ok(f.filtered:IsShown() and f.filtered.label:GetText():find("Could drop", 1, true) ~= nil, "the tick says which: " .. tostring(f.filtered.label:GetText()))
        f.filtered:GetScript("OnClick")(f.filtered)
        t:eq(listed(f), "103", "only what the filters let through")
        f.elsewhere:GetScript("OnClick")(f.elsewhere)
        t:ok(QS.text == "" and not QS.withFilters, "Clear the search: empty, and the tick is off again")
        QR.PickFilter("log", "word", "drop")   -- (unticked: no filter left)
        QS.Put("way")
        t:ok(not f.filtered:IsShown(), "with no filter set there's no tick")
        QR.HeaderClick("title")
        t:ok(not ns.menu.items or not (ns.menu.items[1] and ns.menu.items[1].text == "Sort by"), "its order is the best match: no sort menu")
        QS.Typed("w")
        t:eq(#f.lines > 0 and f.sum:GetText():find("\"", 1, true), nil, "one letter: the usual list")
    end)
end)

ns:Register("test", "click: Flow Quest Log closed or on another tab forgets the search; /flow findquest starts one", function(t)
    window(t, function(f, QR)
        QS.Put("way"); QF.Rush()
        f.tabs.log:GetScript("OnClick")(f.tabs.log)
        t:eq(QS.text, "", "a tab: its own list")
        ns.commands.findquest("raising")
        QF.Rush(); QS.Rush()
        t:eq(listed(f), "103", "from chat")
        t:eq(f.find:GetText(), "raising", "the words are in the box")
        f:Hide()
        t:ok(QS.text == "" and QF.names == nil, "closed: nothing is kept")
    end)
end)

ns:Register("test", "ui: Flow Quest Log's search box stands clear of the tabs and the Dungeons button", function(t)
    window(t, function(f, QR)
        t:ok(QS.BOX_X - 8 - 30 > 236, "after the tabs, with its word")
        t:ok(QS.BOX_X + QS.BOX_W + 8 <= QR.WIDTH - 100, "before Dungeons")
        t:ok(f.find ~= nil and f.dungeons:IsShown(), "both there")
    end)
end)
