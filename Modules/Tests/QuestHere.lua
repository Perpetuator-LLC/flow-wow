-- Self-tests for the ticks at the top of Flow Quest Log, "This zone" and "Worth dropping" (Quests/QuestHere.lua, 26.52.91).
-- Same harness as Modules/Tests.lua.
--
-- The case: 27 Dec 2026, level 38 in Arathi Highlands with 30 quests in the log, a dozen of them there.

local _, ns = ...

local with = ns.tests.With

local ARATHI, HILLS, STV, ORG = 1417, 1424, 1434, 1454
local ZONES = { [ARATHI] = { "Arathi Highlands", 0 }, [HILLS] = { "Hillsbrad Foothills", 0 }, [STV] = { "Stranglethorn Vale", 0 }, [ORG] = { "Orgrimmar", 1 },
    [1420] = { "Tirisfal Glades", 0 } }
local LOOK = {
    zoneOfMap = function(map) return ZONES[map] and map or nil end,
    uiOf = function() return nil end,
    nameOf = function(zone) return ZONES[zone] and ZONES[zone][1] or "?" end,
    contOf = function(zone) return ZONES[zone] and ZONES[zone][2] end,
    entrance = function(name) return name == "Scarlet Monastery" and { name = "Tirisfal Glades", zone = 1420, cont = 0 } or nil end,
}
-- A quest's row, placed as QR.Facts does it.
local function quest(id, title, word, steps, extra)
    local GR = ns.questGroups
    local r = { id = id, title = title, word = word, why = "a reason", level = 30 + id, inLog = true }
    for k, v in pairs(extra or {}) do r[k] = v end
    local all = GR.Steps(steps, r.complete)
    r.place = GR.Place(r, all[1], LOOK)
    r.zones = GR.Zones(all, r.place, LOOK)
    r.zone, r.zoneName = r.place.zone or r.zone, r.place.name or r.zoneName
    if r.place.unknown then r.zones[r.zone or "?"] = r.zones[r.zone or "?"] or { name = r.zoneName } end
    return r
end
local function log()
    return {
        quest(1, "Raising Spirits", "now", { { map = ARATHI, at = 1 } }),
        quest(2, "Land Ho!", "later", { { map = STV }, { map = ARATHI, blocked = true } }),
        quest(3, "Sigil of Strom", "later", { { map = HILLS }, { map = ARATHI, hand = true } }),
        quest(4, "Hemet Nesingwary", "later", { { map = STV, hand = true } }, { complete = true }),
        quest(5, "Into The Scarlet Monastery", "run", {}, { dungeon = "Scarlet Monastery" }),
        quest(6, "Encrusted Tail Fins", "drop", { { map = STV } }),
        quest(7, "Wanted: Baron Vardus", "drop", { { map = HILLS } }),
        quest(8, "Dirt-stained Map", "later", {}, { zone = HILLS, zoneName = "Hillsbrad Foothills", zoneBy = "start" }),
    }
end
local function ids(rows)
    local out = {}
    for i, r in ipairs(rows or {}) do out[i] = r.id end
    table.sort(out)
    return table.concat(out, " ")
end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- Runs fn(f, at) with Flow Quest Log opened as the player opens it, on rows of our own. at.zone: where you are (a
-- map, a dungeon's name, or nil), at.rows: the log. What was open is put back after.
local function window(t, fn, zone, rows)
    local QR, QH, GR, ZQ, db = ns.questReview, ns.questHere, ns.questGroups, ns.zoneQuests, ns.db.questReview
    if InCombatLockdown() then return end
    local at = { zone = zone or ARATHI, rows = rows or log() }
    ns.tests.QuestLogAside(function()
        QR.sortBy = { log = "place", zones = "what" }
        with(db, "folded", db.folded, function() with(QR, "Rows", function() return at.rows end, function()
        with(GR, "Here", function()
            return { cont = 0, zone = type(at.zone) == "number" and "z:" .. at.zone or (at.zone and "d:" .. at.zone) or nil }
        end, function() with(GR, "Main", function() return {} end, function() with(ZQ, "NameOf", LOOK.nameOf, function() with(QH, "OPENS_HERE", true, function()
            db.folded = nil
            t:runs("ran", function() fn(QR:Show(), at) end)
        end) end) end) end) end) end)
        ns.menu:Close()
    end)(t)
end
local function click(t, b, what)
    t:ok(b:IsShown(), what .. ": it's there")
    t:runs(what, b:GetScript("OnClick"), b, "LeftButton")
end
local function item(key) for _, it in ipairs(ns.menu.items or {}) do if it[key] then return it end end return {} end
local function zoneItem(v) for _, it in ipairs(ns.menu.items or {}) do if it.value == v or it.zone == v then return it end end return {} end

ns:Register("test", "quest log here: which zones a quest counts for", function(t)
    local QH, rows = ns.questHere, log()
    local function here(key) return ids(QH.Keep(rows, { hereOn = true, here = { key = key } })) end
    t:eq(here(ARATHI), "1 2 3", "a step here, a later step here, handed in here")
    t:eq(here(1420), "5", "a dungeon's quest: where its entrance is")
    t:eq(here("d:Scarlet Monastery"), "5", "and inside it")
    t:eq(here(HILLS), "3 7 8", "one Flow can't place: where it was taken")
    t:eq(QH.HereWords(rows[1], ARATHI), nil, "its next step is here: nothing to add")
    t:eq(QH.HereWords(rows[2], ARATHI), "a step here too", "a later one")
    t:eq(QH.HereWords(rows[3], ARATHI), "handed in here", "only its hand-in")
    t:eq(QH.HereWords(rows[5], 1420), "its dungeon is here", "its dungeon")
    t:ok(QH.In({ zone = 5 }, 5) and not QH.In({ zone = 5 }, 6) and QH.In({}, "?"), "a row that knows only its Zone column: that")
    -- What's elsewhere is counted; nothing here, or no zone known: every quest, with the reason.
    local kept, split = QH.Keep(rows, { hereOn = true, here = { key = ARATHI } })
    t:ok(#kept == 3 and split.n == 3 and split.away == 5 and not split.why, "3 here, 5 elsewhere")
    kept, split = QH.Keep(rows, { hereOn = true, here = { key = ORG } })
    t:ok(#kept == 8 and split.why == "none" and not split.n, "none in Orgrimmar: all of them")
    kept, split = QH.Keep(rows, { hereOn = true })
    t:ok(#kept == 8 and split.why == "where", "the zone isn't known: all of them")
    t:eq(ids(QH.Keep(rows, {})), "1 2 3 4 5 6 7 8", "unticked: all")
    t:eq(ids(QH.Keep(rows, { drop = true })), "6 7", "worth dropping: those, from every zone")
    t:eq(ids(QH.Keep(rows, { only = { [4] = true, [6] = true } })), "4 6", "certain quests")
    t:eq(ids(QH.Keep(rows, { picks = { all = false, set = { [STV] = true, [1420] = true } } })), "2 4 5 6", "zones picked in the header: the same way of counting")
    t:eq(#QH.Keep(nil, { hereOn = true, here = { key = 1 } }), 0, "no quests: none")
    -- The words.
    t:eq(QH.TickWords({ name = "Arathi Highlands", on = true, view = "log" }), "This zone (Arathi Highlands)", "the tick")
    t:eq(QH.TickWords({ name = "Orgrimmar", on = true, why = "none", view = "log" }), "This zone (Orgrimmar): no quests here, showing all", "a city")
    t:eq(QH.TickWords({ on = true, why = "where", view = "log" }), "This zone (not known): showing all", "no zone known")
    t:eq(QH.TickWords({ name = "Arathi Highlands", view = "zones" }), "This zone (Arathi Highlands). Now: all your questing zones", "Zones: what all is")
    t:eq(QH.TickWords({ name = "Arathi Highlands", view = "zones", picked = true }), "This zone (Arathi Highlands). Now: the zones you picked", "Zones: picked")
    t:eq(QH.LinkWords({ n = 12, away = 18 }), "12 here, 18 elsewhere: show all", "the link")
    t:eq(QH.LinkWords({ n = 12, away = 0 }), nil, "nothing elsewhere: no link")
    t:eq(QH.LinkWords({}), nil, "everything shown: no link")
    t:eq(QH.DropWords(3), "Worth dropping (3)", "to drop")
    t:eq(QH.DropWords(0), "Worth dropping: none", "none to drop")
end)

ns:Register("test", "click: Flow Quest Log opens on every zone, yours first; This zone and the link show all, and the Zone header is the same filter", function(t)
    local QR, QH = ns.questReview, ns.questHere
    window(t, function(f, at)
        t:ok(not f.here:GetChecked() and #f.shown == 8, "opened: every zone (26.53.150)")
        click(t, f.here, "This zone")
        t:ok(f.here:GetChecked() and ids(f.shown) == "1 2 3", "ticked: the zone's three: " .. ids(f.shown))
        t:eq(f.here.label:GetText(), "This zone (Arathi Highlands)", "its words")
        t:eq(f.elsewhere.text:GetText(), "3 here, 5 elsewhere: show all", "what's elsewhere is said")
        t:ok(plain(f.sum:GetText()):find("^8 quests: ") ~= nil, "over the count of them all: " .. tostring(f.sum:GetText()))
        local said
        for _, b in ipairs(f.rows) do if b:IsShown() and b.row and b.row.id == 3 then said = plain(b.text:GetText()) end end
        t:ok(tostring(said):find("handed in here", 1, true) ~= nil, "one listed under another zone says why it's here: " .. tostring(said))
        -- One click, and back.
        click(t, f.here, "a click unticks it")
        t:ok(not f.here:GetChecked() and #f.shown == 8 and not f.elsewhere:IsShown(), "every zone")
        click(t, f.here, "a click ticks it")
        t:eq(ids(f.shown), "1 2 3", "this zone again")
        click(t, f.elsewhere, "the link")
        t:ok(#f.shown == 8 and not QR.hereOn, "all of them")
        for _, b in ipairs({ f.here, f.drops, f.elsewhere }) do
            t:runs("pointing at it", b:GetScript("OnEnter"), b)
            t:ok(#(f.details:GetText() or "") > 60, "says what it does at the foot")
            t:runs("and leaving it", b:GetScript("OnLeave"), b)
        end
        -- The Zone header.
        QH.SetHere(true)
        click(t, f.heads.zone, "the Zone header")
        local this, all, stv = item("here"), item("all"), zoneItem(STV)
        t:ok(this.checked and not all.checked and not stv.checked, "This zone is ticked there, Show all isn't")
        t:eq(stv.text, "Stranglethorn Vale (3)", "each zone with the quests that count for it")
        if not ns.menu.Click then return end
        ns.menu.Click(stv)
        t:ok(not f.here:GetChecked() and ids(f.shown) == "2 4 6", "a zone picked: only it, and the tick is off: " .. ids(f.shown))
        t:eq(f.note:GetText(), "Showing 3 of 8 (the headers choose).", "and the rest is said")
        t:ok(stv.checked and not this.checked, "in the menu too")
        ns.menu.Click(this)
        t:ok(f.here:GetChecked() and ids(f.shown) == "1 2 3" and not stv.checked, "This zone ticked there")
        ns.menu.Click(all)
        t:ok(not f.here:GetChecked() and #f.shown == 8 and all.checked, "Show all there: unticked")
        -- Another zone while it's ticked: it follows.
        QH.SetHere(true)
        at.zone = STV
        QH.Follow()
        t:ok(ids(f.shown) == "2 4 6" and f.here.label:GetText() == "This zone (Stranglethorn Vale)", "you ride into the next zone: " .. ids(f.shown))
        at.zone = "Scarlet Monastery"
        QH.Follow()
        t:eq(ids(f.shown), "5", "into a dungeon: its quests")
        at.zone = ORG
        QH.Follow()
        t:ok(#f.shown == 8 and f.here:GetChecked() and f.here.label:GetText():find("no quests here, showing all", 1, true) ~= nil, "a city with none: all of them, and it says so")
        at.zone = nil
        QH.Follow()
        t:eq(#f.shown, 8, "a zone Flow can't tell: all of them")
        at.zone = ARATHI
        QH.Follow()
        QR.PickFilter("log", "word", "now"); QR.Paint()
        t:ok(ids(f.shown) == "1" and f.note:GetText() == "Showing 1 of 3 (the headers choose).", "the other headers as before: " .. tostring(f.note:GetText()))
        t:eq(QH.FilterWords(QR.filters.log), "What: Do now", "the diagnostics name them")
        t:ok(QH.Lines()[1]:find("This zone on (Arathi Highlands, 3 here, 5 elsewhere)", 1, true) ~= nil and QH.Lines()[1]:find("they hide 2 of 3", 1, true) ~= nil, QH.Lines()[1])
        QR.PickFilter("log", "zone", STV); QR.Paint()
        QR:Show()
        t:ok(not QR.hereOn and QR.AllOn(QR.filters.log.zone), "opened again: every zone")
    end)
end)

ns:Register("test", "click: Worth dropping shows the quests to drop from every zone, and unticked it's as it was", function(t)
    local QR, QH = ns.questReview, ns.questHere
    window(t, function(f, at)
        t:eq(f.drops.label:GetText(), "Worth dropping (2)", "the count is on it")
        QH.SetHere(true)
        click(t, f.drops, "a click ticks it")
        t:ok(f.drops:GetChecked() and ids(f.shown) == "6 7", "those of every zone: " .. ids(f.shown))
        t:ok(f.sum:GetText():find("2 of your 8 quests", 1, true) ~= nil and not f.here:GetChecked(), "said, and This zone is off")
        local asked
        for _, b in ipairs(f.rows) do
            if b:IsShown() and b.row then
                t:ok(b.drop:IsShown(), b.row.title .. " has its Drop button")
                if b.row.id == 7 then with(QR, "AskDrop", function(r) asked = r.id end, function() b.drop:GetScript("OnClick")(b.drop) end) end
            end
        end
        t:eq(asked, 7, "which asks about that quest")
        -- (The other tick narrows them; unticked, it's as it was all the same.)
        at.zone = HILLS
        click(t, f.here, "This zone too")
        t:ok(ids(f.shown) == "7" and f.elsewhere.text:GetText() == "1 here, 1 elsewhere: show all", "only the one here")
        at.zone = ARATHI
        click(t, f.drops, "a click unticks it")
        t:ok(f.here:GetChecked() and ids(f.shown) == "1 2 3" and QR.AllOn(QR.filters.log.word), "this zone, as before")
        -- With the zone tick off and a What pick: back to those.
        QH.SetHere(false)
        QR.PickFilter("log", "word", "later"); QR.Paint()
        click(t, f.drops, "ticked")
        t:eq(ids(f.shown), "6 7", "the What header's pick is put aside")
        click(t, f.drops, "unticked")
        t:ok(ids(f.shown) == "2 3 8" and not f.here:GetChecked(), "and it's back: " .. ids(f.shown))
        -- It's the What header's own "Could drop": a pick there ends it.
        click(t, f.drops, "ticked again")
        click(t, f.heads.word, "the What header")
        t:ok(zoneItem("drop").checked and not item("all").checked, "Could drop is what's ticked there")
        if ns.menu.Click then
            ns.menu.Click(zoneItem("run"))
            t:ok(not f.drops:GetChecked() and ids(f.shown) == "5 6 7", "For a run too: the tick is off, those are listed: " .. ids(f.shown))
        end
        QR.filters.log = {}
        -- In the Zones view: the same quests.
        QH.SetDrop(true)
        t:runs("the Zones tab", f.tabs.zones:GetScript("OnClick"), f.tabs.zones)
        t:ok(QR.view == "zones" and ids(f.shown) == "6 7", "Zones, ticked: the same two: " .. ids(f.shown))
        t:runs("Your quests", f.tabs.log:GetScript("OnClick"), f.tabs.log)
        -- The last ones dropped: as it was, and the tick is grey.
        at.rows = { at.rows[1], at.rows[4] }
        QR.Refresh()
        t:ok(not QR.dropOn and #f.shown == 2, "none left to drop: the list as it was")
        t:ok(not f.drops:IsEnabled() and f.drops.label:GetText() == "Worth dropping: none", "grey, and it says so")
        QH.SetDrop(true)
        t:ok(not QR.dropOn and #f.shown == 2, "nothing to show: it doesn't stay on")
        -- Flow Improvements' line opens on them.
        at.rows = log()
        QH.ShowDrop()
        t:eq(ids(f.shown), "6 7", "asked for from elsewhere")
        QR:Show()
        t:ok(not QR.dropOn and QR.AllOn(QR.filters.log.word), "opened again: off")
    end)
end)

ns:Register("test", "click: a link to certain quests shows them, in this zone or not", function(t)
    local QR, QH = ns.questReview, ns.questHere
    window(t, function(f)
        QR.PickFilter("log", "word", "now"); QR.Paint()
        QR:Show({ [4] = true, [6] = true })
        t:ok(ids(f.shown) == "4 6" and not f.here:GetChecked(), "two quests of other zones, a header on: both there: " .. ids(f.shown))
        t:ok(f.all:IsShown() and not f.elsewhere:IsShown(), "with the way back to all")
        click(t, f.here, "This zone")
        t:ok(QR.only == nil and ids(f.shown) == "1 2 3", "your quests here, no longer those two")
        QR:Show({ [4] = true })
        click(t, f.all, "Show every quest")
        t:eq(#f.shown, 8, "every one")
        -- A step's link.
        QR.Select(1)
        t:ok(#f.shown == 8, "a step's link: with every zone")
        QR.Select(4)
        t:ok(not QR.hereOn and #f.shown == 8, "one of another zone: with every zone")
        local lit
        for _, b in ipairs(f.rows) do if b:IsShown() and b.row and b.row.id == 4 then lit = b.flowPicked:IsShown() end end
        t:ok(lit, "in view and lit")
        QR:Show()
        t:eq(#f.shown, 8, "opened yourself: all of them")
        QH.ShowAll()
        t:eq(#f.shown, 8, "Auto's \"What's parked\": every zone")
    end)
end)

ns:Register("test", "click: the Zones view: this zone, or all your questing zones", function(t)
    local QH, ZQ, N = ns.questHere, ns.zoneQuests, ns.nav
    window(t, function(f, at)
        local asked, done
        local function names(set) local out = {} for z in pairs(set or {}) do out[#out + 1] = LOOK.nameOf(z) end table.sort(out) return table.concat(out, ", ") end
        with(N, "SelectedZones", function() return { [HILLS] = true, [STV] = true } end, function() with(ZQ, "result", nil, function()
        with(ZQ, "index", { [ARATHI] = {}, [HILLS] = {}, [STV] = {} }, function() with(ZQ, "Start", function(z, fn) asked, done = z, fn end, function()
            t:runs("the Zones tab", f.tabs.zones:GetScript("OnClick"), f.tabs.zones)
            t:ok(names(asked) == "Arathi Highlands" and f.here:GetChecked(), "ticked: only the zone you're in: " .. names(asked))
            t:eq(f.elsewhere.text:GetText(), "Only this zone: show all your questing zones", "and what else there is, a click away")
            click(t, f.elsewhere, "that link")
            t:eq(names(asked), "Arathi Highlands, Hillsbrad Foothills, Stranglethorn Vale", "your questing zones and this one, not every quest there is")
            t:ok(f.here.label:GetText():find("all your questing zones", 1, true) ~= nil and not f.here:GetChecked(), "the tick says so: " .. f.here.label:GetText())
            click(t, f.here, "ticked again")
            t:eq(names(asked), "Arathi Highlands", "this zone")
            click(t, f.heads.zone, "the Zone header")
            t:ok(item("here").checked and not item("all").checked and item("all").text == "All your questing zones", "the same choice in its menu: " .. tostring(item("all").text))
            if ns.menu.Click then
                ns.menu.Click(zoneItem(STV))
                t:ok(names(asked) == "Stranglethorn Vale" and not f.here:GetChecked(), "a zone picked there: only it")
                ns.menu.Click(item("all"))
                t:ok(item("all").checked and names(asked):find("Hillsbrad", 1, true) ~= nil, "all of them")
            end
            -- A zone the quest data has nothing for: your zones, and why.
            QH.SetHere(true)
            at.zone = ORG
            QH.Follow()
            t:ok(names(asked):find("Hillsbrad", 1, true) ~= nil and f.here:GetChecked(), "none here: your zones: " .. names(asked))
            t:ok(f.here.label:GetText():find("no quests here, showing your questing zones", 1, true) ~= nil, "it says so: " .. f.here.label:GetText())
            -- That only came out once the quest data was looked through: the rows in hand are of the wrong zones, so it asks again.
            asked = nil
            ZQ.result = { zones = { [ORG] = true }, rows = {}, counts = {} }
            t:runs("the first look is done", done)
            t:ok(asked ~= nil, "it looks through the right ones")
        end) end) end) end)
    end)
end)

ns:Register("test", "quest log here: the ticks, the lines under them and the headers don't overlap", function(t)
    local QR = ns.questReview
    window(t, function(f)
        if not f.here:GetBottom() then return end   -- (not laid out)
        t:ok(f.here:GetTop() <= f.tabs.log:GetBottom() and f.drops:GetTop() <= f.dungeons:GetBottom(), "under the tabs")
        t:ok(f.here.label:GetRight() <= f.byZone:GetLeft() and f.byZone.label:GetRight() <= f.drops:GetLeft(), "side by side")
        t:ok(f.drops.label:GetRight() <= f:GetRight(), "inside the window")
        t:ok(f.sum:GetTop() <= f.here:GetBottom(), "the count under them")
        t:ok(f.sum:GetTop() - f.sum:GetStringHeight() >= f.elsewhere:GetTop() - 1, "one line, clear of the link")
        t:ok(f.elsewhere:GetBottom() >= f.headRow:GetTop() and f.zoneLines[QR.ZONE_LINES]:GetBottom() >= f.headRow:GetTop() - 1, "both over the headers")
        t:ok(f.rows[1]:GetTop() <= f.headRow:GetBottom() + 2, "and the list under those")
        t:ok(f:GetHeight() <= UIParent:GetHeight(), "the window fits the screen")
    end)
end)
