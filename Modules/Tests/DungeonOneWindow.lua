-- Self-tests for the one dungeon window (26.52.74): the wings and their floors (Modules/Nav/DungeonWings.lua), pointing
-- at a boss or quest (DungeonPoint.lua), and quests that start inside and are done outside (DungeonQuests.lua,
-- Dungeons.lua's D.QuestParts and D.DoneIn). Same harness as Modules/Tests.lua; only Flow's functions are stood in for.

local _, ns = ...
local with = ns.tests.With

local SM = { { key = 796, name = "Scarlet Monastery", wings = { { name = "Graveyard", title = "Scarlet Monastery Graveyard" },
    { name = "Library", title = "Scarlet Monastery Library" }, { name = "Armory" }, { name = "Cathedral" } } }, { key = 721, name = "Gnomeregan" } }

ns:Register("test", "dungeon wings: a wing's name, its floor of the picture, and the area you're in", function(t)
    local DG, DA = ns.dungeonWings, ns.dungeonArt
    local base, key, wing = DG.SplitName("Scarlet Monastery Library", SM)
    t:ok(base == "Scarlet Monastery" and key == 796 and wing == "Library", "a wing's name: its dungeon and the wing")
    base, key, wing = DG.SplitName("the scarlet monastery", SM)
    t:ok(base == "Scarlet Monastery" and key == 796 and wing == nil, "a dungeon's own name: no wing")
    t:eq(DG.SplitName("Uldaman", SM), nil, "one not in the list: nothing made up")
    t:eq(DG.SplitName(nil, SM), nil, "none: none")
    t:eq(DG.FloorFor(796, { "Library" }), 2, "the Library is the second floor (it opened on floor 1, the Graveyard)")
    t:eq(DG.FloorFor(796, { "Library", "Cathedral" }, 4), 4, "a quest in two wings: the one shown stays")
    t:eq(DG.FloorFor(1583, { "Lower" }), nil, "Blackrock Spire's halves share floors: not known")
    t:eq(DG.FloorFor(796, {}), nil, "no wing: no floor")
    t:eq(DG.WingOfFloor(796, 3), "Armory", "a floor's wing")
    t:eq(DG.WingOfFloor(2557, 5), "East", "Dire Maul: two floors a wing")
    for id, wings in pairs(DG.WING_FLOORS) do
        local known = {}
        for _, w in ipairs(ns.dungeons.WINGS[id] or {}) do known[w.name] = true end
        for _, w in pairs(ns.dungeons.WING) do known[w] = true end
        for w in pairs(wings) do t:ok(known[w], "a wing of that name: " .. id .. " " .. w) end
    end
    local m = DA.MapOf({ name = "Scarlet Monastery", base = "ScarletMonastery", floors = { 1, 2, 3, 4 } }, 2)
    t:ok(m.floors[2].name == "Library" and m.floors[4].name == "Cathedral", "the floor buttons say the wing")
    t:eq(DA.MapOf({ name = "X", base = "X", floors = { 1, 2 } }).floors[2].name, "Floor 2", "a picture whose floors Flow has no names for")
    t:eq(DG.WingOfZone(796, "Huntsman's Cloister"), "Library", "the small area you're in tells the wing")
    t:eq(DG.WingOfZone(796, "Jagdkloster", { ["796:Jagdkloster"] = "Library" }), "Library", "or one learned, in any language")
    t:eq(DG.WingOfZone(796, ""), nil, "no area: not known")
    t:eq(DG.Words({ "Library", "Armory", "Cathedral" }), "the Library, Armory and Cathedral", "in words")
    t:eq(DG.Words({ "Undead" }), "the Undead side", "Stratholme's")
end)

ns:Register("test", "dungeon wings: a boss met teaches the area's wing, a person met is in it", function(t)
    local DG, D = ns.dungeonWings, ns.dungeons
    local met = DG.met
    with(ns.db.nav, "wingZones", {}, function()
    with(ns.db.nav, "npcWing", {}, function()
    with(D, "WingNames", function() return SM[1].wings end, function()
        t:eq(DG.Meet(796, 6487, false, "Studierzimmer"), "Library", "Arcanist Doan: the Library")
        t:eq(ns.db.nav.wingZones["796:Studierzimmer"], "Library", "the area he stands in is the Library's")
        with(D, "Current", function() return 796 end, function()
            t:eq(DG.Now("Studierzimmer"), "Library", "so that's where you are")
            t:eq(DG.Meet(796, 999001, true, "Studierzimmer"), "Library", "someone friendly there")
        end)
        t:eq(DG.WingOf(796, 999001), "Library", "is kept with the wing")
        t:eq(DG.WingOf(796, 3981), "Graveyard", "Vorrel Sengutz: known from the start")
        t:eq(DG.Meet(796, 999002, false, "Studierzimmer"), nil, "a mob of no wing Flow knows teaches nothing")
    end) end) end)
    DG.met = met
    t:ok(type(DG.Lines()[1]) == "string", "the diagnostics line builds")
end)

ns:Register("test", "dungeon wings: the bosses stand wing by wing", function(t)
    local DB = ns.dungeonBosses
    local function boss(name, npc, place) return { name = name, place = place, rows = {}, boss = { npcs = { npc } } } end
    local built = { bosses = { boss("Herod", 3, 1), boss("Vishas", 1), boss("Somebody", 9), boss("Doan", 2, 2), boss("Thalnos", 11) } }
    local wings = { [1] = "Graveyard", [11] = "Graveyard", [2] = "Library", [3] = "Armory" }
    DB.ByWing(built, "x", function(npcs) return wings[npcs[1]] end, { "Graveyard", "Library", "Armory", "Cathedral" })
    local order = {}
    for i, b in ipairs(built.bosses) do order[i] = b.name end
    t:eq(table.concat(order, ", "), "Vishas, Thalnos, Doan, Herod, Somebody", "in the wings' order, the unknown one last")
    local heads = {}
    for _, l in ipairs(DB.Lines(built, "Scarlet Monastery")) do if l.kind == "wing" then heads[#heads + 1] = l.text end end
    t:eq(table.concat(heads, ", "), "Graveyard, Library, Armory, Wing not known", "each under its wing")
end)

ns:Register("test", "dungeon point: the words say where it is, and no more than Flow knows", function(t)
    local DP = ns.dungeonPoint
    local herod = DP.OfBoss({ at = { name = "Herod", wing = "Armory", boss = { npcs = { 3975 } } } })
    local s = DP.Say(herod, { floor = 3, floors = 4 })
    t:ok(s:find("in the Armory, somewhere on this floor", 1, true) and s:find("doesn't give the spot", 1, true), "a boss: its floor, and that the spot isn't known: " .. s)
    t:ok(DP.Say(herod, { floor = 3, floors = 4, lit = 1 }):find("the lit mark", 1, true), "with a mark on the picture: that")
    t:ok(DP.Say({ kind = "boss", name = "X", wings = {} }, { floors = 3 }):find("doesn't know which floor", 1, true), "no wing, several floors: said")
    t:ok(DP.Say({ kind = "boss", name = "X", wings = {} }, { floors = 1 }):find("somewhere on this picture", 1, true), "one floor: on it")
    t:ok(DP.Say({ kind = "boss", name = "X", wings = {} }, { floors = 0 }):find("somewhere in here", 1, true), "no picture: only that it's in here")
    local ring = DP.OfQuest({ id = 1051, name = "Vorrel's Revenge", wing = "Graveyard", giver = "Vorrel Sengutz", elsewhere = "Nancy Vishas, Alterac Mountains" })
    s = DP.Say(ring, { floor = 1, floors = 4 })
    t:ok(s:find("starts in the Graveyard (Vorrel Sengutz)", 1, true) and s:find("done outside: Nancy Vishas, Alterac Mountains", 1, true), "a quest done outside: both places: " .. s)
    t:eq(#DP.OfQuest({ wing = "Library, Armory" }).wings, 2, "a quest in two wings")
    t:eq(DP.OfBoss({}), nil, "a heading: nothing to point at")
    t:ok(DP.Same(herod, { kind = "boss", npc = 3975, name = "?" }) and DP.Same(herod, { kind = "boss", name = "herod" }), "his mark, by number or name")
    t:ok(not DP.Same(herod, { kind = "boss", npc = 1, name = "Doan" }), "not another's")
    t:ok(DP.Same(ring, { kind = "need", questId = 1051 }) and not DP.Same(ring, { kind = "need", questId = 2 }), "a quest's marks")
end)

ns:Register("test", "dungeon quests: one given inside and done outside says who, where and what comes after", function(t)
    local DQ, DW = ns.dungeonQuests, ns.dungeonWindow
    local parts = { giver = { name = "Vorrel Sengutz", inside = true, wing = "Graveyard" },
        needs = { { what = "Monogrammed Sash", from = { { name = "Nancy Vishas", zone = "Alterac Mountains", elite = true } } } },
        ender = { name = "Monika Sengutz", zone = "Hillsbrad Foothills" } }
    local lines, away = DQ.PartLines(parts)
    t:eq(lines[1], "You take it in there, from Vorrel Sengutz, in the Graveyard.", "who gives it, and which wing")
    t:eq(lines[2], "Monogrammed Sash: not in here: Nancy Vishas (elite), Alterac Mountains.", "what it needs isn't in here, and where it is")
    t:eq(lines[3], "Then hand it in to Monika Sengutz, Hillsbrad Foothills.", "who takes it")
    t:eq(away, "Nancy Vishas, Alterac Mountains", "so it's done outside")
    local next_ = DQ.Next({ state = "inside" }, "inside", nil, nil, 37, lines, away)
    t:ok(#next_ == 4 and next_[1]:find("starts inside the dungeon", 1, true), "all of it in its tooltip")
    t:ok(DQ.Next({ state = "ready" }, "on", nil, nil, 37, lines, away)[1]:find("outside the dungeon", 1, true), "once it's in your log: outside")
    t:eq(DW.SubLine({ wing = "Graveyard", giver = "Vorrel Sengutz", elsewhere = away }),
        "Graveyard \194\183 done outside: Nancy Vishas, Alterac Mountains \194\183 Vorrel Sengutz", "and on its row")
    parts.needs[1].from[2] = { name = "Herod", inside = true, wing = "Armory" }
    lines, away = DQ.PartLines(parts)
    t:ok(away == nil and lines[2] == "Monogrammed Sash: Herod, in the Armory.", "something in here has it too: that one")
    parts.needs[1].from = { { name = "A", inside = true }, { name = "B", inside = true }, { name = "C", inside = true } }
    t:eq(DQ.PartLines(parts)[2], "Monogrammed Sash: A, in here; B, in here; and 1 more.", "many: two named, the rest counted")
    t:eq(#DQ.PartLines(nil), 0, "nothing read: no lines")
end)

-- The route: a quest of the log whose mob stands outside is a step there, elite, not "inside a dungeon".
ns:Register("test", "dungeon quests: one done outside gets its steps on the route, the mob marked elite", function(t)
    local D, DT, DF = ns.dungeons, ns.dungeonTracker, ns.dungeonFocus
    local QID, NANCY, MONIKA, SASH = -1051, -3984, -3982, -5538
    local npcs = { [NANCY] = { id = NANCY, name = "Nancy Vishas", minLevel = 33, maxLevel = 33, rank = 1, spawns = { [36] = { { 40, 80 } } } },
        [MONIKA] = { id = MONIKA, name = "Monika Sengutz", spawns = { [267] = { { 62, 20 } } } } }
    local db = {
        GetQuest = function(id) return id == QID and { name = "Test Revenge", level = 33, ObjectiveData = { { Type = "item", Id = SASH } }, Finisher = { NPC = { MONIKA } } } or nil end,
        GetNPC = function(id) return npcs[id] end,
        GetItem = function(id) return id == SASH and { name = "Test Sash", npcDrops = { NANCY }, objectDrops = {} } or nil end,
    }
    -- (26.52.86: the two zones' maps given here, so it runs without Questie too: it had never run outside the game, and there it
    -- looked for "Elite", the old mark, when the step names the mob with its rank since 0.35.984.)
    with(ns.quests, "UiMapForArea", function(_, area) return ({ [36] = 1416, [267] = 1424 })[area] end, function()
        local goals = {}
        ns.quests.QuestGoals(db, { id = QID, title = "Test Revenge", complete = false, objectives = { { text = "Test Sash: 0/1", finished = false } } },
            goals, { level = 37, grouped = true, waypoint = function() return nil end })
        local kill, turnIn
        for _, g in ipairs(goals) do
            if g.key == QID .. ":1" then kill = g elseif g.key == QID .. ":done" then turnIn = g end
        end
        t:ok(kill and #(kill.points or {}) > 0 and not kill.blockedBy, "a step at Nancy Vishas")
        t:ok(kill and kill.elite and tostring(kill.text):find("Nancy Vishas (elite)", 1, true), "marked elite: " .. tostring(kill and kill.text))
        t:ok(turnIn and #(turnIn.points or {}) > 0, "and one to hand it in")
    end)
    t:eq(DT.Belongs({ id = QID, header = "Scarlet Monastery" }, "Scarlet Monastery", function() return false end), false,
        "not one of the dungeon's to finish, whatever its heading in the log")
    t:eq(DF.Next("Scarlet Monastery", { { id = QID, title = "Test Revenge", header = "Scarlet Monastery", objectives = {} } }, function() return false end), nil,
        "nor the map's next quest in there")
    -- (26.52.110: "/flow test" right after a reload, Questie's dungeons not all read.)
    t:eq(D.DoneSay("Scarlet Monastery", false, false), "Scarlet Monastery", "not all read yet: where it's done isn't known, never \"outside\"")
    t:eq(D.DoneSay("Scarlet Monastery", true, false), false, "all read, nothing of it in there: done outside")
    t:eq(D.DoneSay("Scarlet Monastery", true, true), "Scarlet Monastery", "something of it in there: that dungeon's")
    t:eq(D.DoneSay(nil, true, false), nil, "no dungeon's")
    if D:Catalog() and D.Of(1051) then
        t:eq(D.DoneIn(1051), false, "Vorrel's Revenge itself, by Questie: done outside")
        local lines, away = ns.dungeonQuests.Parts(1051)
        t:ok(away and away:find("Alterac", 1, true), "where, in words: " .. tostring(away))
        t:ok(lines[1] and lines[1]:find("Vorrel", 1, true) and lines[1]:find("Graveyard", 1, true), "who gives it: " .. tostring(lines[1]))
    end
end)

ns:Register("test", "dungeon map: the window fits the screen, with the list folded where there's no room", function(t)
    local DM = ns.dungeonMap
    local list, w, scale = DM.Layout(2133, 1200, nil)
    t:ok(list and w <= 2133 and scale == 1, "a wide screen: all three parts, full size")
    list, w, scale = DM.Layout(1280, 768, nil)
    t:ok(not list and w * scale <= 1280 and scale == 1, "a narrower one: the list folded away")
    list, w, scale = DM.Layout(1024, 768, true)
    t:ok(list and w * scale <= 1024 and scale < 1, "the list opened there by hand: smaller, all of it on the screen")
end)

ns:Register("test", "click: pointing at a boss turns the picture to its floor, away goes back, a click keeps it", function(t)
    local DM, DA, DB, DG, DW, DP, D, HL = ns.dungeonMap, ns.dungeonArt, ns.dungeonBosses, ns.dungeonWings, ns.dungeonWindow, ns.dungeonPoint, ns.dungeons, ns.hoverList
    if InCombatLockdown() then return end
    local f0 = DM._Frame()
    local had, was, selWas = f0 and f0:IsShown(), f0 and { f0.dungeon, f0.shown, f0.tab }, DW.selected
    local art = function(name, fl) return DA.MapOf({ name = name, base = "ScarletMonastery", floors = { 1, 2, 3, 4 } }, fl) end
    local inst = { id = 987654321, bosses = { { npcs = { 3983 }, items = {} }, { npcs = { 6487 }, items = { 101 } }, { npcs = { 3975 }, items = {} } } }
    local rowsFor = function() return { { id = 1051, name = "Test Revenge", kind = "inside", wing = "Graveyard", elsewhere = "Nancy Vishas", giver = "Vorrel", lines = { "x" } } } end
    -- (26.53.14: drops learned from corpses are listed under their boss too. A player who had looted the Armory's boss had two of
    -- his at the end of this list, and the test took the last drop for the Library's. So what's learned is given here, one off him.)
    local learned = { drops = { [3975] = { [102] = 1 } }, loots = { [3975] = 1 } }
    local ok, err = pcall(function()
        with(HL, "After", function() end, function()
        with(ns.db, "dungeonBosses", learned, function()
        with(DB.View(), "upOnly", nil, function()
        with(DA, "ArtFor", art, function()
        with(DB, "InstanceOf", function() return inst, "areas" end, function()
        with(DB, "ReadItem", function(id) return DB.LootRow(id, { name = "Item " .. id }, nil, nil, 0, "dps") end, function()
        with(DB, "Names", DB.Names, function()
        with(DG, "Split", function(n) return DG.SplitName(n, SM) end, function()
        with(D, "WingNames", function() return SM[1].wings end, function()
        with(DW, "RowsFor", rowsFor, function()
        with(D, "Available", function() return true end, function()
        with(D, "Catalog", function() return { { key = 796, name = "Scarlet Monastery", lo = 30, hi = 46 } } end, function()
        with(D, "QuestList", function() return { dungeon = 796, name = "Scarlet Monastery", list = {}, runKeys = {} } end, function()
            if f0 then f0:Hide() end
            DM:Open("Scarlet Monastery Library", "bosses")
            local f = DM._Frame()
            t:ok(f.dungeon == "Scarlet Monastery" and f.wing == "Library" and f.shown == "art:2", "a wing opens on its own floor: " .. tostring(f.shown))
            t:eq(f.floors[2]:GetText(), "Library", "its button says the wing")
            t:ok((f.name:GetText() or ""):find("Scarlet Monastery: Library", 1, true), "and the title")
            local herod, drop, his, head
            for _, r in ipairs(f.bossRows) do
                if r:IsShown() then
                    if r.lineKind == "boss" and r.boss.wing == "Armory" then herod = r end
                    if r.item and r.item.id == 101 then drop = r elseif r.item and r.item.id == 102 then his = r end
                    if r.wing == "Cathedral" or r.wing == "Graveyard" then head = r end
                end
            end
            t:ok(herod and drop and his and head, "bosses, a listed drop, a learned one and wing headings are listed")
            herod:GetScript("OnEnter")(herod)
            t:eq(f.shown, "art:3", "pointing at the Armory's boss: the Armory's floor")
            t:ok(f.pointBar:IsShown() and f.pointBar.text:GetText():find("the circle, in the Armory", 1, true), "and the words under it: " .. f.pointBar.text:GetText())
            herod:GetScript("OnLeave")(herod)
            HL.Flush()
            t:ok(f.shown == "art:2" and not f.pointBar:IsShown(), "pointing away: back")
            his:GetScript("OnEnter")(his)
            t:eq(f.shown, "art:3", "a drop learned off the Armory's boss: his floor")
            his:GetScript("OnLeave")(his)
            HL.Flush()
            t:eq(f.shown, "art:2", "and back")
            herod:GetScript("OnClick")(herod, "LeftButton")
            drop:GetScript("OnEnter")(drop)
            t:eq(f.shown, "art:2", "the Library's drop, the Armory's boss kept: the Library's floor")
            drop:GetScript("OnLeave")(drop)
            HL.Flush()
            t:eq(f.shown, "art:3", "the one clicked stays")
            herod:GetScript("OnClick")(herod, "LeftButton")
            DP.Back()
            t:eq(f.shown, "art:2", "clicked again: let go")
            -- A quest, on the other tab.
            DM:SetTab("quests")
            local q = f.rows[1]
            t:ok(q and q:IsShown(), "the quest's row")
            q:GetScript("OnEnter")(q)
            t:ok(f.shown == "art:1" and f.pointBar.text:GetText():find("done outside", 1, true), "pointing at a quest: where it starts, and that it's done outside")
            q:GetScript("OnLeave")(q)
            HL.Flush()
            -- (26.53.9) A click: its quest line, the picture kept on its floor; again: both go.
            local QL, opened, closed = ns.questLine, nil, nil
            with(QL, "Show", function(_, id, _, o) opened = { id = id, o = o } end, function() q:GetScript("OnClick")(q, "LeftButton") end)
            t:ok(opened and opened.id == 1051 and opened.o ~= nil, "a click on a quest opens Flow Quest Line on it")
            t:ok(DP.kept and DP.kept.id == 1051, "and its floor stays")
            with(QL, "IsOn", function(id) return id == 1051 end, function()
            with(QL, "Hide", function() closed = true end, function() q:GetScript("OnClick")(q, "LeftButton") end) end)
            t:ok(closed and DP.kept == nil, "again: closed, and let go")
            DP.Back()
            -- A mark pointed at lights its row.
            t:eq(DP.OnMark({ kind = "boss", npc = 3975 }), 1, "a mark lights its boss's row")
            t:ok(herod.hot and herod.hot:IsShown(), "lit")
            DP.OffMark()
            t:ok(not herod.hot:IsShown(), "and not after")
            -- A floor's button and a wing's heading.
            f.floors[4]:GetScript("OnClick")(f.floors[4])
            t:ok(f.wing == "Cathedral" and f.shown == "art:4", "a floor clicked: that wing")
            DP.Keep({ kind = "wing", name = "Graveyard", wings = { "Graveyard" } })
            t:ok(f.wing == "Graveyard" and f.shown == "art:1", "a wing's heading clicked: that wing")
            -- The list folded away and back.
            with(ns.db.nav, "dungeonList", true, function()
                DM:FitScreen()
                f.listButton:GetScript("OnClick")(f.listButton)
                t:ok(not f.left:IsShown() and f.pick:IsShown(), "the list folds away, and the Dungeons button takes its place")
                f.listButton:GetScript("OnClick")(f.listButton)
                t:ok(f.left:IsShown() and not f.pick:IsShown(), "and back")
            end)
        end) end) end) end) end) end) end) end) end) end) end) end) end)
    end)
    DW.selected = selWas
    local f = DM._Frame()
    if f then DM:FitScreen() end
    if had then pcall(DM.ShowMap, DM, was[1], was[2]); DM:SetTab(was[3]) elseif f then f:Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)
