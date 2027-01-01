-- Self-tests for Flow Quest Log's headings (Quests/QuestGroups.lua, 26.52.37). Same harness as Modules/Tests.lua.
--
-- The case: 24 Dec 2026, level 36, 28 quests. The game's own headings say where a quest was taken; the six under
-- Thousand Needles were all done next in the Eastern Kingdoms.

local _, ns = ...

local with = ns.tests.With

-- Zones by map number, and the quest data's areas.
local ZONES = { [1441] = { "Thousand Needles", 1 }, [1443] = { "Desolace", 1 }, [1458] = { "Undercity", 0 },
    [1434] = { "Stranglethorn Vale", 0 }, [1418] = { "Badlands", 0 }, [1420] = { "Tirisfal Glades", 0 } }
local AREAS = { [400] = 1441, [33] = 1434 }
local LOOK = {
    zoneOfMap = function(map) return ZONES[map] and map or nil end,
    uiOf = function(area) return AREAS[area] end,
    nameOf = function(zone) return ZONES[zone] and ZONES[zone][1] or "?" end,
    contOf = function(zone) return ZONES[zone] and ZONES[zone][2] end,
    entrance = function(name) return name == "Scarlet Monastery" and { name = "Tirisfal Glades", cont = 0 } or nil end,
}
local NAMES = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }

-- A quest's row, placed as QR.Facts does it. steps: { { map, at, blocked, hand } }.
local function quest(id, title, word, steps, extra)
    local GR = ns.questGroups
    local r = { id = id, title = title, word = word, why = "a reason", level = 30 + id % 10, inLog = true }
    for k, v in pairs(extra or {}) do r[k] = v end
    local all = GR.Steps(steps, r.complete or r.parked)
    r.place = GR.Place(r, all[1], LOOK)
    r.others = GR.Others(all, r.place, LOOK)
    r.at = all[1] and all[1].at
    r.zone, r.zoneName = r.place.zone or r.zone, r.place.name or r.zoneName
    return r
end
-- The player's log, cut down.
local function log()
    return {
        quest(1, "Test of Lore", "later", { { map = 1458, hand = true } }, { complete = true, dungeon = "Scarlet Monastery" }),
        quest(2, "Hemet Nesingway", "later", { { map = 1434, hand = true } }, { complete = true }),
        quest(3, "Goblin Sponsorship", "later", { { map = 1434 } }),
        quest(4, "Martek the Exiled", "later", { { map = 1418, hand = true } }, { complete = true }),
        quest(5, "Encrusted Tail Fins", "drop", { { map = 1434, blocked = true } }),
        quest(6, "Into The Scarlet Monastery", "run", {}, { dungeon = "Scarlet Monastery" }),
        quest(7, "The Corrupter", "later", { { map = 1443, blocked = true } }),
        quest(8, "Ghost-o-plasm Round Up", "now", { { map = 1443, at = 3 } }),
        quest(9, "The Swarm Grows", "now", { { map = 1441, at = 5 } }),
        quest(10, "Dirt-stained Map", "later", {}, { zoneName = "Thousand Needles", zoneBy = "start" }),
    }
end
local function names(list)
    local out = {}
    for i, g in ipairs(list or {}) do out[i] = g.name end
    return table.concat(out, ", ")
end
local function titles(rows)
    local out = {}
    for i, r in ipairs(rows or {}) do out[i] = r.title end
    return table.concat(out, ", ")
end
local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
-- What's on the list, one word a line: a heading's name in brackets, or a quest's title.
local function listed(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = l.group and ("[" .. l.group.name .. "]") or l.row.title end
    return table.concat(out, ", ")
end

ns:Register("test", "quest groups: a quest stands where its next step is, not where it was taken", function(t)
    local GR = ns.questGroups
    local function place(f, steps) return GR.Place(f, GR.Steps(steps, f.complete or f.parked)[1], LOOK) end
    local p = place({}, { { map = 1434 } })
    t:ok(p.key == "z:1434" and p.name == "Stranglethorn Vale" and p.cont == 0, "one step: its zone and continent")
    -- Several zones: the first your route goes to; else one you can do now before one that's held.
    local steps = { { map = 1458, hand = true }, { map = 1441, blocked = true }, { map = 1434 }, { map = 1418 } }
    t:eq(place({}, steps).name, "Stranglethorn Vale", "off your route: the first you could do, not the hand-in or the held one")
    t:eq(GR.List(GR.Others(GR.Steps(steps), { zone = 1434 }, LOOK)), "Badlands, Thousand Needles and Undercity", "the others after it, the hand-in last")
    steps[4].at, steps[2].at = 2, 7
    t:eq(place({}, steps).name, "Badlands", "on your route: the one your route goes to first")
    -- Finished: where it's handed in, a dungeon's too.
    p = place({ complete = true, dungeon = "Scarlet Monastery" }, { { map = 1441 }, { map = 1458, hand = true } })
    t:ok(p.name == "Undercity" and not p.dungeon, "a finished dungeon quest: where it's handed in")
    p = place({ parked = true, workArea = 400 }, { { map = 1441 }, { map = 1458, hand = true } })
    t:eq(p.name, "Undercity", "its item waits in your bank for the hand-in: the hand-in")
    p = place({ complete = true, dungeon = "Scarlet Monastery" }, { { hand = true } })
    t:eq(p.name, "Scarlet Monastery", "handed in inside: the dungeon")
    -- A dungeon's: the dungeon, with its entrance.
    p = place({ dungeon = "Scarlet Monastery" }, { { map = 1441 } })
    t:ok(p.key == "d:Scarlet Monastery" and p.dungeon and p.where == "Tirisfal Glades" and p.cont == 0, "a dungeon's quest: the dungeon, where its entrance is")
    p = place({ dungeon = "Somewhere Deep" }, {})
    t:ok(p.dungeon and p.cont == nil and p.where == nil, "an entrance Flow doesn't know: the dungeon, no guess")
    -- Not known.
    t:ok(place({ startArea = 400, zoneId = 400 }, {}).unknown, "only where it was taken is known: not known")
    t:ok(place({}, { { map = 1458, hand = true }, {} }).unknown, "work Flow can't place: not where it's handed in")
    t:eq(place({ workArea = 33 }, { { map = 1458, hand = true }, {} }).name, "Stranglethorn Vale", "but the quest data's place for the work is")
    t:ok(place({ complete = true, workArea = 33 }, {}).unknown, "finished, its hand-in not known: not where the work was")
    t:eq(place({ deliver = true }, { { map = 1458, hand = true } }).name, "Undercity", "nothing to do but bring it: where it goes")
    -- The Zone column and the details say so.
    t:eq(GR.ZoneWords({ zoneName = "Thousand Needles", zoneBy = "start", place = { unknown = true } }), "from Thousand Needles", "only where it was taken: from")
    t:eq(GR.ZoneWords({ zoneName = "Thousand Needles", zoneBy = "filed", place = { unknown = true } }), "maybe Thousand Needles", "only the filing: maybe")
    t:eq(GR.ZoneWords({ zoneName = "Undercity", place = { name = "Undercity" } }), "Undercity", "known: just the zone")
    t:eq(GR.ZoneWords({ zoneName = "Undercity" }), "Undercity", "a row of the Zones view: as before")
    t:eq(GR.ZoneWords({}), "", "none")
    t:eq(GR.RowWords({ place = { name = "Badlands" }, others = { "Undercity" }, places = { start = { area = 1 } } }), "Next in Badlands, then Undercity.", "its other zones")
    t:eq(GR.RowWords({ place = { name = "Badlands" }, others = {}, header = "Thousand Needles", places = {} }), "Your quest log has it under Thousand Needles.",
        "no giver known: the game's own heading")
    t:eq(GR.RowWords({ place = { name = "Badlands" } }), nil, "nothing more to say: nothing")
    local _, _, by = ns.questReview.ZoneOf({ startArea = 400 }, LOOK.uiOf, LOOK.zoneOfMap, LOOK.nameOf, tostring)
    t:eq(by, "start", "the Zone column knows it's only where the quest was taken")
end)

ns:Register("test", "quest groups: continents and zones in order, with their counts", function(t)
    local GR = ns.questGroups
    local groups = GR.Build(log(), { cont = 1, zone = "z:1441" }, NAMES)
    t:eq(names(groups), "Kalimdor, Eastern Kingdoms, Place not known", "the continent you're on first, the unknown last")
    t:eq(names(groups[1].zones), "Thousand Needles, Desolace", "the zone you're in first, though your route goes to Desolace before")
    t:eq(names(groups[2].zones), "Stranglethorn Vale, Badlands, Undercity, Scarlet Monastery",
        "nothing of it on your route: by how much there is to do, then how many, then by name")
    t:eq(plain(GR.Title(groups[2])), "Eastern Kingdoms: 6 (3 to hand in, 1 later, 1 for a run, 1 could drop)", "a continent's count")
    t:eq(plain(GR.Title(groups[1].zones[1])), "Thousand Needles: 1 (to do now)  you're here", "a zone's, and that you're there")
    t:eq(plain(GR.Title(groups[2].zones[4])), "Scarlet Monastery: 1 (for a run)  dungeon, entrance in Tirisfal Glades", "a dungeon's, with its entrance")
    t:eq(plain(GR.CountWords({ n = 3, count = { hand = 3 } })), "all to hand in", "all one kind")
    t:eq(plain(GR.CountWords({ n = 3, count = { hand = 1, later = 2 } })), "1 to hand in, 2 later", "3, 2 later")
    t:eq(titles(groups[2].zones[1].rows), "Hemet Nesingway, Goblin Sponsorship, Encrusted Tail Fins", "in a zone: to hand in, later, could drop")
    t:ok(groups[3].unknown and titles(groups[3].rows) == "Dirt-stained Map", "the one with no place is there")
    -- Elsewhere: your route's order.
    groups = GR.Build(log(), { cont = 0 }, NAMES)
    t:eq(names(groups), "Eastern Kingdoms, Kalimdor, Place not known", "on the other continent: that one first")
    t:eq(names(groups[2].zones), "Desolace, Thousand Needles", "and zones in the order your route goes")
    -- In a zone: do now by the route, hand-ins before.
    local rows = { quest(1, "Drop", "drop", { { map = 1441 } }), quest(2, "Run", "run", { { map = 1441 } }), quest(3, "Later", "later", { { map = 1441 } }),
        quest(4, "Second", "now", { { map = 1441, at = 4 } }), quest(5, "First", "now", { { map = 1441, at = 2 } }),
        quest(6, "Finished", "later", { { map = 1441, hand = true } }, { complete = true }) }
    t:eq(titles(GR.Build(rows, {}, NAMES)[1].zones[1].rows), "Finished, First, Second, Later, Run, Drop", "to hand in, do now, later, run, could drop")
    -- Inside a dungeon: it first, and its continent. A place on no known continent: Elsewhere.
    groups = GR.Build(log(), { cont = 189, zone = "d:Scarlet Monastery" }, NAMES)
    t:ok(groups[1].name == "Eastern Kingdoms" and groups[1].zones[1].name == "Scarlet Monastery", "inside a dungeon: that dungeon first")
    rows = log()
    rows[#rows + 1] = quest(11, "Deep", "run", {}, { dungeon = "Somewhere Deep" })
    t:eq(names(GR.Build(rows, { cont = 1 }, NAMES)), "Kalimdor, Eastern Kingdoms, Elsewhere, Place not known", "a dungeon whose entrance isn't known: Elsewhere")
    t:eq(#GR.Build({}, {}, NAMES), 0, "no quests: no headings")
    -- A heading's details, and each quest once.
    local d = table.concat(GR.DetailLines(groups[1].zones[1], false), "\n")
    t:ok(d:find("Its entrance is in Tirisfal Glades", 1, true) and d:find("Into The Scarlet Monastery", 1, true) and d:find("fold it", 1, true), "a heading's details: " .. d)
    local _, all = GR.Lines(GR.Build(log(), {}, NAMES), {})
    local seen, twice = {}, 0
    for _, r in ipairs(all) do twice = twice + (seen[r.id] and 1 or 0); seen[r.id] = true end
    t:ok(#all == 10 and twice == 0, "every quest is there, once")
end)

ns:Register("test", "quest groups: folded headings keep their count and hide their quests; a quest asked for is found", function(t)
    local GR = ns.questGroups
    local groups = GR.Build(log(), { cont = 1, zone = "z:1441" }, NAMES)
    local lines, all = GR.Lines(groups, { ["c:0"] = true, ["z:1443"] = true })
    t:eq(listed(lines), "[Kalimdor], [Thousand Needles], The Swarm Grows, [Desolace], [Eastern Kingdoms], [Place not known], Dirt-stained Map", "folded: the headings alone")
    t:eq(#all, 10, "the folded ones still count")
    lines = GR.Lines(groups, { ["z:1434"] = true })
    t:ok(listed(lines):find("[Stranglethorn Vale], [Badlands], Martek the Exiled", 1, true) ~= nil, "one zone folded, the rest open: " .. listed(lines))
    lines = GR.Lines(groups, {})
    t:eq(#lines, 10 + 9, "nothing folded: ten quests, three headings and six zones")
    t:eq(table.concat(GR.PathTo(groups, 3), " "), "c:0 z:1434", "what a quest stands under")
    t:eq(table.concat(GR.PathTo(groups, 10), " "), "?", "one with no place")
    t:eq(GR.PathTo(groups, 999), nil, "one that isn't there")
end)

ns:Register("test", "quest groups: a row's word and count agree with its heading, and its reason doesn't repeat it (26.52.45)", function(t)
    local QR, GR = ns.questReview, ns.questGroups
    -- The line over the list, the headings and the rows' own words count the same.
    local rows = log()
    t:eq(plain(GR.TotalWords(rows)), "10 quests: 3 to hand in, 2 to do now, 3 later, 1 for a run, 1 could drop.", "the line over the list")
    local sum, byWord = {}, {}
    for _, g in ipairs(GR.Build(rows, { cont = 1 }, NAMES)) do for k, n in pairs(g.count) do sum[k] = (sum[k] or 0) + n end end
    for _, r in ipairs(rows) do local w = QR.What(r, "log"); byWord[w] = (byWord[w] or 0) + 1 end
    for _, k in ipairs(GR.KINDS) do t:eq(sum[k], byWord[k], "the headings and the rows: " .. GR.SAY[k]) end
    t:eq(GR.TotalWords({}), "0 quests.", "none")
    t:eq(QR.WordText(QR.What(rows[2], "log")), "Hand in", "a finished quest: Hand in")
    t:eq(QR.What(rows[2], "zones"), "later", "the Zones view keeps its own word")
    t:eq(QR.ValueOf(rows[2], "word", 36, "log"), "hand", "the What header picks by the word you see")
    t:eq(titles(QR.Sort({ rows[3], rows[8], rows[2] })), "Hemet Nesingway, Ghost-o-plasm Round Up, Goblin Sponsorship", "sorted by what to do: hand in first")
    -- The reasons.
    local stv, sm = { name = "Stranglethorn Vale", cont = 0 }, { name = "Scarlet Monastery", dungeon = true, cont = 0 }
    t:eq(GR.Reason({ complete = true, place = stv, handTo = "Hemet Nesingway", standWhy = "waits for your crossing (Zeppelin to Undercity)",
        why = "ready to hand in, in Eastern Kingdoms (to Hemet Nesingway, Stranglethorn Vale); waits for your crossing (Zeppelin to Undercity)" }),
        "to Hemet Nesingway; waits for your crossing (Zeppelin to Undercity)", "finished: who to, and what it waits for")
    t:eq(GR.Reason({ complete = true, place = stv, standWhy = "it's in the Eastern Kingdoms, and Flow knows no way over from here" }), "Flow knows no way over from here", "not the continent again")
    t:eq(GR.Reason({ complete = true, onRoute = true, place = stv, handTo = "Baron" }), "to Baron; on your route", "on your route")
    t:eq(GR.Reason({ parked = true, place = stv }), "its item is in your bank", "its item waits in your bank")
    t:eq(GR.Reason({ complete = true, place = stv }), "ready to hand in", "nothing else known")
    t:eq(GR.Reason({ place = stv, why = "in Eastern Kingdoms" }), "", "only the continent: nothing to add")
    t:eq(GR.Reason({ place = stv, why = "needs Deadly Blunderbuss" }), "needs Deadly Blunderbuss", "any other reason: as it is")
    t:eq(GR.Reason({ place = sm, why = "inside Scarlet Monastery: for a dungeon run" }), "for a dungeon run", "a dungeon's name isn't said again")
    t:eq(GR.Reason({ place = sm, why = "for Scarlet Monastery, level 22: 13 levels under you" }), "level 22: 13 levels under you", "nor here")
    t:eq(GR.Reason({ place = { unknown = true }, zoneName = "Thousand Needles", zoneBy = "start", why = "x" }), "taken in Thousand Needles; x", "no place: only where it was taken")
    t:eq(GR.Reason({ place = { unknown = true }, zoneName = "Desolace", zoneBy = "filed", why = "x" }), "maybe in Desolace; x", "or only the quest data's zone")
end)

-- Runs fn with Flow Quest Log grouped, on rows of our own, your folds and what was open put back after.
local function window(t, rows, fn)
    local QR, GR = ns.questReview, ns.questGroups
    local db = ns.db.questReview
    ns.tests.QuestLogAside(function()
        QR.filters, QR.sortBy = { log = {}, zones = {} }, { log = "place", zones = "what" }
        local ok, err
        with(db, "folded", db.folded, function() with(QR, "Rows", function() return rows end, function()
            with(GR, "Here", function() return { cont = 1, zone = "z:1441" } end, function() with(GR, "Main", function() return { key = "z:1441" } end, function()
                db.folded = nil
                ok, err = pcall(function() fn(QR:Show()) end)
            end) end)
        end) end)
        t:ok(ok, "ran: " .. tostring(err or ""))
        if ns.questLine then ns.questLine:Hide() end
    end)(t)
end
local function head(f, name) for _, b in ipairs(f.rows) do if b:IsShown() and b.group and b.group.name == name then return b end end end
local function rowOf(f, id) for _, b in ipairs(f.rows) do if b:IsShown() and b.row and b.row.id == id then return b end end end

ns:Register("test", "click: Flow Quest Log's headings fold and open, the rows under them work, and a filter hides an empty one", function(t)
    local QR = ns.questReview
    if InCombatLockdown() then return end
    window(t, log(), function(f)
        local kal = head(f, "Kalimdor")
        t:ok(kal and f.rows[1] == kal, "your continent's heading is the first line")
        t:ok(kal.headText:IsShown() and plain(kal.headText:GetText()):find("^Kalimdor: 2 %(") ~= nil, "with its count: " .. tostring(kal.headText:GetText()))
        for _, part in ipairs({ "word", "logCol", "text", "zone", "badge", "lv", "textLink", "mapLink", "drop" }) do
            t:ok(not kal[part]:IsShown(), "a heading has no " .. part)
        end
        local one = f.rows[3]
        t:ok(one.row and one.row.id == 9 and one.text:IsShown() and one.textLink:IsShown() and not one.headText:IsShown(), "the first quest under your zone, a row as before")
        kal:GetScript("OnEnter")(kal)
        t:ok((f.details:GetText() or ""):find("next step is on this continent", 1, true) ~= nil, "pointing at a heading says what it counts")
        -- Fold a zone, then its continent, and open them again.
        local before = #f.lines
        head(f, "Desolace"):GetScript("OnClick")(head(f, "Desolace"))
        t:ok(#f.lines == before - 1 and not rowOf(f, 8), "Desolace clicked: its quest is away")
        t:ok(ns.db.questReview.folded["z:1443"], "and kept so")
        t:eq(#f.shown, 10, "they still count")
        t:ok((f.details:GetText() or ""):find("show its quests", 1, true) ~= nil, "the details say a click opens it")
        kal:GetScript("OnClick")(kal)
        t:ok(not head(f, "Desolace") and head(f, "Eastern Kingdoms") == f.rows[2], "Kalimdor clicked: its zones are away too")
        kal:GetScript("OnClick")(kal)
        t:ok(head(f, "Desolace") and not rowOf(f, 8), "opened: Desolace is still folded")
        head(f, "Desolace"):GetScript("OnClick")(head(f, "Desolace"))
        t:ok(rowOf(f, 8) and #f.lines == before and next(ns.db.questReview.folded) == nil, "opened too: as it was")
        -- A row's click and its Drop.
        local asked, line
        with(QR, "ShowText", function(id) line = id end, function() with(ns.questLine, "Show", function() end, function() one:GetScript("OnClick")(one) end) end)
        t:eq(line, 9, "a quest under a heading: that quest beside the list")
        t:ok(not rowOf(f, 5) and head(f, "Later"), "what can't be done now is under Later, folded")
        t:runs("Later clicked", head(f, "Later"):GetScript("OnClick"), head(f, "Later"))
        QR.offset = 8
        QR.Paint()
        local drop = rowOf(f, 5)
        t:ok(drop and drop.drop:IsShown(), "one you could drop has its Drop button")
        if drop then with(QR, "AskDrop", function(r) asked = r.id end, function() drop.drop:GetScript("OnClick")(drop.drop) end) end
        t:eq(asked, 5, "and it asks about that quest")
        -- The wheel goes by lines, headings included.
        QR.offset = 0
        f:GetScript("OnMouseWheel")(f, -1)
        t:ok(f.rows[1].group and f.rows[1].group.name == "Thousand Needles", "one notch down: the next line on top")
        QR.offset = 1000
        QR.Paint()
        t:eq(QR.offset, math.max(0, #f.lines - QR.ROWS), "no further than the last line")
        -- A filter.
        QR.PickFilter("log", "word", "now")
        QR.Paint()
        t:eq(listed(f.lines), "[Kalimdor], [Thousand Needles], The Swarm Grows, [Desolace], Ghost-o-plasm Round Up", "only Do now: no heading without a quest")
        t:eq(head(f, "Desolace").group.n, 1, "and the count is of those shown")
    end)
end)

ns:Register("test", "click: Flow Quest Log's quests stand in from their headings, the columns line up, and the flat list is as it was (26.52.45)", function(t)
    local QR = ns.questReview
    if InCombatLockdown() then return end
    local rows = log()
    rows[8].title, rows[8].why, rows[8].badge = ("A Very Long Quest Name "):rep(6), ("a very long reason "):rep(12), "12/14"
    window(t, rows, function(f)
        local function near(a, b, msg) t:near(a or -1, b or -2, 0.6, msg) end
        local function columns(what)
            local first
            for _, b in ipairs(f.rows) do
                if b:IsShown() and b.row then
                    first = first or b
                    near(b.word:GetLeft(), first.word:GetLeft(), what .. ": What lines up: " .. b.row.title)
                    near(b.lv:GetRight(), first.lv:GetRight(), what .. ": Lv lines up")
                    t:ok(b.logCol:GetLeft() >= b.word:GetRight() and b.text:GetLeft() >= b.logCol:GetRight(), what .. ": one after the other")
                end
            end
            for col, part in pairs({ word = "word", log = "logCol", title = "text", badge = "badge", level = "lv" }) do
                near(f.heads[col]:GetLeft(), first[part]:GetLeft(), what .. ": the " .. QR.HEADS[col] .. " header is over its column")
            end
            return first
        end
        local cont, zone = head(f, "Kalimdor"), head(f, "Desolace")
        local one = columns("tree")
        t:ok(zone.pm:GetLeft() > cont.pm:GetLeft(), "a zone stands in from its continent")
        t:ok(one.word:GetLeft() > zone.headText:GetLeft(), "and its quests in from the zone's words")
        -- (b.text's own edges: a long one is cut there.)
        local long = rowOf(f, 8)
        t:ok(long.text:GetRight() <= long.badge:GetLeft() and long.text:GetNumPoints() == 2, "a long name and reason end before Line")
        t:ok(not long.zone:IsShown(), "no Zone column: the headings say it")
        local z = f.heads.zone
        t:ok(z:IsShown() and z:GetRight() <= f.heads.word:GetLeft(), "its header stands over the headings, clear of What")
        t:ok(z.text:GetStringWidth() <= z:GetWidth(), "and its word fits")
        t:ok(plain(f.sum:GetText()):find("^10 quests: 3 to hand in, 2 to do now") ~= nil, "the line over the list: " .. tostring(f.sum:GetText()))
        local wide = long.text:GetWidth()
        -- The flat list: as it always was.
        QR.sortBy.log = "level"
        QR.Paint()
        one = columns("flat")
        near(one.word:GetLeft(), one:GetLeft() + 2, "flat: from the left edge")
        t:ok(one.zone:IsShown() and one.text:GetRight() <= one.zone:GetLeft(), "with its Zone column")
        near(z:GetLeft(), one.zone:GetLeft(), "and the Zone header over it")
        t:ok(one.text:GetWidth() < wide, "the tree has more room for the words")
        QR.PickFilter("log", "word", "hand")
        QR.Paint()
        t:eq(#f.shown, 3, "What, only Hand in: the three finished")
        QR.sortBy.log = "place"
        QR.Paint()
        t:ok(rowOf(f, 2).word:GetText():find("Hand in", 1, true) ~= nil, "and the tree again, with that word")
    end)
end)

ns:Register("test", "click: the Quest header goes from headings to a flat list and back", function(t)
    local QR = ns.questReview
    if InCombatLockdown() then return end
    window(t, log(), function(f)
        f.heads.title:GetScript("OnClick")(f.heads.title)
        local by = {}
        for _, it in ipairs(ns.menu.items or {}) do if it.sort then by[it.sort] = it end end
        t:ok(by.place and by.place.checked and by.route and by.level and not by.level.checked, "grouped is the one ticked")
        if not (by.place and by.level and ns.menu.Click) then return end
        ns.menu.Click(by.level)
        t:eq(listed(f.lines), "Test of Lore, Hemet Nesingway, Martek the Exiled, Ghost-o-plasm Round Up, The Swarm Grows, [Later]", "by level: the flat list, and Later")
        t:ok(not f.byZone:GetChecked(), "and By zone at the top is off")
        t:ok((f.heads.title.text:GetText() or ""):find("|c", 1, true) ~= nil, "the Quest header is marked")
        ns.menu.Click(by.place)
        t:ok(f.rows[1].group and #f.lines == 13 and f.byZone:GetChecked(), "grouped again, and the tick is on")
        t:ok((f.heads.title.text:GetText() or ""):find("|c", 1, true) == nil, "as it usually is: no mark")
        ns.menu:Close()
        QR.view = "zones"
        for _, it in ipairs(QR.SortItems()) do t:ok(it.sort ~= "place", "the Zones view has no such sort") end
        QR.view = "log"
    end)
end)

-- What's on the list as GR.Bands has it: each line's shade, 0 for none.
local function shades(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = l.band or 0 end
    return table.concat(out)
end
local function spans(list)
    local out = {}
    for i, b in ipairs(list) do out[i] = (b.top and "[" or "") .. b.from .. "-" .. b.to .. (b.bottom and "]" or "") end
    return table.concat(out, " ")
end

ns:Register("test", "quest groups: By zone has what you're working on first, then Later with its zones; the zone being finished leads (26.53.152)", function(t)
    local GR = ns.questGroups
    local away = { { id = 900107, title = "Gone", away = true, why = "back at level 46" } }
    local groups = GR.Tree(log(), { cont = 1, zone = "z:1441" }, NAMES, { key = "z:1434", finishing = true, away = away })
    t:eq(listed(GR.Lines(groups, {})), "[Eastern Kingdoms], [Stranglethorn Vale], Hemet Nesingway, Goblin Sponsorship, [Badlands], Martek the Exiled, [Undercity], Test of Lore, "
        .. "[Kalimdor], [Thousand Needles], The Swarm Grows, [Desolace], Ghost-o-plasm Round Up, [Later], [Dropped for now]", "the zone being finished leads, though you're elsewhere")
    t:ok(plain(GR.Title(groups[1].zones[1])):find("being finished", 1, true) ~= nil, "and says so")
    t:eq(GR.Title(groups[3]), "Later: 4", "Later says how many, and no more")
    t:eq(names(groups[3].zones), "Desolace, Scarlet Monastery, Stranglethorn Vale, Place not known", "its zones, by the same rules")
    local folds = {}
    GR.SetFolded(groups[3], folds, false)
    t:eq(#GR.Lines(groups, folds), 15 + 4 + 4, "opened: four zones and four quests more")
    folds["z:1434"] = true
    t:ok(listed(GR.Lines(groups, folds)):find("Encrusted Tail Fins", 1, true) ~= nil, "a zone folded above isn't folded in Later")
    t:eq(table.concat(GR.PathTo(groups, 5), " "), "g:later l:z:1434", "what a quest there stands under")
end)

ns:Register("test", "quest groups: the plain list goes as your route does, hand-ins where they fall (26.53.152)", function(t)
    local QR, GR = ns.questReview, ns.questGroups
    local rows = log()
    rows[2].at, rows[1].at = 4, 9   -- (Hemet's hand-in between the two to do, the other after them)
    local work, groups = GR.Flat(QR.SortRows(rows, "route"), { key = "z:1441" })
    t:eq(titles(work), "Ghost-o-plasm Round Up, Hemet Nesingway, The Swarm Grows, Test of Lore, Martek the Exiled", "3, 4, 5, 9, then the one not on your route")
    t:ok(#groups == 1 and groups[1].key == GR.LATER and groups[1].n == 5 and not groups[1].zones, "and Later, a plain list too")
    t:eq(#GR.Flat({}, {}), 0, "no quests")
end)

ns:Register("test", "quest groups: each zone's block has one shade and the next the other, folded or not (26.53.152)", function(t)
    local GR = ns.questGroups
    local groups = GR.Tree(log(), { cont = 1, zone = "z:1441" }, NAMES, { key = "z:1441" })
    local function by(folds) return shades(GR.Bands((GR.Lines(groups, folds)), true)) end
    t:eq(by({}), "0112201122110", "two zones in Kalimdor, three in the Eastern Kingdoms; no shade on a continent or on Later")
    t:eq(by({ ["z:1443"] = true }), "011201122110", "Desolace folded: its heading keeps its shade, and so do all after it")
    t:eq(by({ ["c:1"] = true }), "001122110", "Kalimdor folded: the next zone begins again")
    t:eq(by({ ["+g:later"] = true }), "0112201122110" .. "221112211", "Later opened: its zones go on")
    t:eq(shades(GR.Bands({ { row = {} }, { row = {} }, { row = {} }, { group = {}, depth = 1 }, { row = {} } }, false)), "12101", "the plain list: row by row, from the first after a heading")
end)

ns:Register("test", "quest groups: where each continent's bracket begins and ends, scrolled too (26.53.152)", function(t)
    local GR = ns.questGroups
    local groups = GR.Tree(log(), { cont = 1, zone = "z:1441" }, NAMES, { key = "z:1441" })
    local function at(offset, n, folds) return spans(GR.Brackets(GR.Lines(groups, folds or {}), offset, n)) end
    t:eq(at(0, 16), "[1-5] [6-12]", "both whole: a foot at each end, and none for Later")
    t:eq(at(0, 8), "[1-5] [6-8", "the second goes on below the window")
    t:eq(at(2, 8), "1-3] [4-8", "scrolled: the first comes in from the top, without a foot")
    t:eq(at(5, 8), "[1-7]", "its last row gone: only the second")
    t:eq(at(7, 3), "1-3", "in the middle of one: no foot at all")
    t:eq(at(0, 16, { ["z:1434"] = true }), "[1-5] [6-11]", "a zone folded: a line shorter")
    t:eq(at(0, 16, { ["c:1"] = true }), "[2-8]", "a continent folded: nothing under it to hold together")
    t:eq(at(0, 16, { ["+g:later"] = true }), "[1-5] [6-12]", "Later's zones are in none")
    t:eq(spans(GR.Brackets(GR.Lines(GR.Build({ log()[8], log()[9] }, {}, NAMES), {}), 0, 16)), "", "one continent: none")
end)

ns:Register("test", "click: By zone turns the headings off and on, is kept, and goes with the Quest header (26.53.152)", function(t)
    local QR, GR = ns.questReview, ns.questGroups
    if InCombatLockdown() then return end
    window(t, log(), function(f)
        local c = f.byZone
        t:ok(c:IsShown() and c:GetChecked() and c.label:GetText() == "By zone", "on at first")
        t:ok(f.rows[2].band:IsShown() and not f.rows[1].band:IsShown() and f.rows[3].band:IsShown(), "zones are shaded, a continent isn't")
        t:ok(f.brackets[1].line:IsShown() and f.brackets[1].top:IsShown() and f.brackets[2].bottom:IsShown(), "a bracket for each continent")
        t:runs("pointing at it", c:GetScript("OnEnter"), c)
        t:ok((f.details:GetText() or ""):find("in the order your route goes", 1, true) ~= nil, "says what it does")
        t:runs("unticked", c:GetScript("OnClick"), c)
        t:eq(listed(f.lines), "Ghost-o-plasm Round Up, The Swarm Grows, Test of Lore, Hemet Nesingway, Martek the Exiled, [Later]", "one list, as your route goes")
        t:ok(not c:GetChecked() and ns.db.questReview.sort == "route", "off, and kept")
        t:ok(f.rows[1].zone:IsShown() and f.rows[1].inset == 0, "with its Zone column, and no indent")
        t:ok(not f.brackets[1].line:IsShown() and not f.brackets[2].bottom:IsShown(), "no brackets")
        QR.SetSort("log", "name")
        t:ok(not c:GetChecked(), "sorted by a header: still off")
        t:runs("ticked", c:GetScript("OnClick"), c)
        t:ok(c:GetChecked() and GR.On() and f.rows[1].group and ns.db.questReview.sort == "place", "back to the zones")
        QR.view = "zones"
        ns.questHere.Paint(f, {}, 0)
        t:ok(not c:IsShown(), "not in the Zones view")
        QR.view = "log"
    end)
end)

ns:Register("test", "click: a quest asked for is unfolded and in view; a look at some quests leaves your folds alone", function(t)
    local QR = ns.questReview
    if InCombatLockdown() then return end
    local rows = log()
    for i = 20, 45 do rows[#rows + 1] = quest(i, "More " .. i, "later", { { map = 1418 } }) end
    window(t, rows, function(f)
        local folded = { ["c:0"] = true, ["l:z:1434"] = true, ["z:1443"] = true }
        ns.db.questReview.folded = folded
        QR.PickFilter("log", "word", "now")
        QR.Paint()
        t:ok(not rowOf(f, 5), "folded and filtered: not there")
        QR.Select(5)
        t:ok(rowOf(f, 5) ~= nil and rowOf(f, 5).flowPicked:IsShown(), "the step card's link: the quest is in view, and lit")
        t:ok(folded["+g:later"] and not folded["l:z:1434"] and folded["z:1443"] and folded["c:0"], "only its own headings opened")
        QR.Select(45)
        t:ok(rowOf(f, 45) ~= nil and QR.offset > 0, "far down the list: scrolled to")
        -- Tidy up, the quests left behind, a rival's: everything open, your folds untouched.
        QR:Show({ [8] = true }, "log", "Just this one.")
        t:ok(rowOf(f, 8) ~= nil and #f.lines == 3, "a look at one quest: it's there, under its headings")
        t:ok(folded["z:1443"], "though you folded that zone")
        head(f, "Desolace"):GetScript("OnClick")(head(f, "Desolace"))
        t:ok(not rowOf(f, 8) and folded["z:1443"], "folded in that look")
        QR:Show({ [8] = true })
        t:ok(rowOf(f, 8) ~= nil, "asked for again: open again")
        f.all:GetScript("OnClick")(f.all)
        t:ok(folded["z:1443"] and #f.shown == #rows and not rowOf(f, 8), "Show every quest: all of them, folded as you left it")
    end)
end)

ns:Register("test", "quest groups: your own log is placed, each quest under one heading", function(t)
    local QR, GR = ns.questReview, ns.questGroups
    local ok, rows = pcall(QR.Rows)
    t:ok(ok, "your rows are made: " .. tostring(ok and #rows or rows))
    if not ok then return end
    local okA, lines, all = pcall(GR.Arrange, rows)
    t:ok(okA, "and arranged: " .. tostring(okA and #lines or lines))
    if not okA then return end
    t:eq(#all, #rows, "every one of them")
    for _, r in ipairs(rows) do
        t:ok(r.place and r.place.key, tostring(r.title) .. " has a place, or none known")
        t:ok(pcall(QR.DetailLines, r), tostring(r.title) .. ": its details")
    end
    for _, l in ipairs(lines) do if l.group then t:ok(pcall(GR.DetailLines, l.group), "the heading " .. tostring(l.group.name)) end end
end)
