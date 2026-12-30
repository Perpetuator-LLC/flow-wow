-- Self-tests for where bosses stand on Flow Dungeon Map's picture: the spots (Modules/Nav/BossSpotData.lua), the numbered
-- skulls and the circles (DungeonSpots.lua). Same harness as Modules/Tests.lua; only Flow's functions are stood in for.

local _, ns = ...
local with = ns.tests.With

-- Three floors: 11 on one, 12 roughly on two, 13 in either of two places on one, 14 with no spot, 15 beside 11.
local SPOTS = { [11] = { { 1, 0.5, 0.5 } }, [12] = { { 2, 0.25, 0.75, true } }, [13] = { { 1, 0.1, 0.1 }, { 1, 0.9, 0.9 } }, [15] = { { 1, 0.503, 0.5 } } }
local function entry(name, npc) return { name = name, rows = {}, boss = { npcs = { npc } } } end
local function list() return { entry("Ann", 12), entry("Bob", 11), entry("Cid", 14), entry("Dot", 13), entry("Eve", 15) } end

ns:Register("test", "boss spots: the data's shape: known bosses, shares of the picture, floors that exist", function(t)
    local data, known = ns.BossSpotData, {}
    for _, inst in ipairs(ns.BossLootData.instances) do for _, b in ipairs(inst.bosses) do for _, n in ipairs(b.npcs) do known[n] = true end end end
    local floors = {}
    for base, names in pairs(ns.dungeonWings.FLOORS) do floors[base:lower()] = #names end
    local bad, bosses, folders = {}, 0, 0
    for base, by in pairs(data.spots) do
        folders = folders + 1
        if base ~= base:lower() then bad[#bad + 1] = base .. " isn't lower case" end
        for npc, spots in pairs(by) do
            bosses = bosses + 1
            if not known[npc] then bad[#bad + 1] = npc .. " isn't a boss of the loot list" end
            if #spots == 0 then bad[#bad + 1] = npc .. " has none" end
            for _, s in ipairs(spots) do
                local top = base == "blackrockspire" and 7 or floors[base] or 1   -- (its seventh floor has no name in the game's table)
                if not (s[1] >= 0 and s[1] <= top) then bad[#bad + 1] = npc .. " on floor " .. tostring(s[1]) .. " of " .. top end
                if not (s[2] > 0 and s[2] < 1 and s[3] > 0 and s[3] < 1) then bad[#bad + 1] = npc .. " is off the picture" end
                if s[4] ~= nil and s[4] ~= true then bad[#bad + 1] = npc .. ": rough is true or nothing" end
            end
        end
    end
    t:eq(table.concat(bad, "; "), "", "nothing wrong with it")
    t:ok(folders >= 15 and bosses >= 150, "and it's all there: " .. bosses .. " bosses in " .. folders)
    t:eq(data.spots.scholomance, nil, "Scholomance's picture is of another building: no spots")
end)

ns:Register("test", "boss spots: a spot's place, the floor to turn to, sure, rough, several and none", function(t)
    local DS, DM = ns.dungeonSpots, ns.dungeonMap
    local sure, rough, two = DS.Of(SPOTS, { 11 }), DS.Of(SPOTS, { 12 }), DS.Of(SPOTS, { 13 })
    t:ok(#sure == 1 and sure[1].floor == 1 and not sure[1].rough, "one it's sure of")
    local x, y = DM.Spot(sure[1].x, sure[1].y, 600, 400)
    t:ok(x == 300 and y == 200, "the middle of the picture, whatever its size")
    t:ok(rough[1].rough == true and #two == 2, "a rough one; one with two places")
    t:eq(#DS.Of(SPOTS, { 11, 15 }), 1, "two creatures of one boss on one spot: one circle")
    t:ok(#DS.Of(SPOTS, { 14 }) == 0 and #DS.Of(nil, { 11 }) == 0 and #DS.Of(SPOTS, nil) == 0, "none known, no picture's data, no boss: none")
    local many = { { floor = 3, rough = true }, { floor = 2 }, { floor = 4 } }
    t:eq(DS.Floor(many, 4), 4, "the floor shown, when it's on it too")
    t:eq(DS.Floor(many, 1), 2, "else the first it's sure of")
    t:eq(DS.Floor({ many[1] }, 1), 3, "else the rough one's")
    t:eq(DS.Floor({}, 1), nil, "none: no floor")
    t:eq(DS.Where(sure), "the circle", "in words")
    t:eq(DS.Where(rough), "about here", "a rough one never says it's there")
    t:eq(DS.Where(two), "at one of the 2 circles", "several")
    t:eq(DS.Where({ sure[1] }, 1), "the circle, or on another floor", "one more elsewhere")
    t:eq(DS.Where({}, 1), nil, "none here")
    local found = { { name = "Ann", spots = sure }, { name = "Bob", spots = rough } }
    t:eq(DS.Say(found, 1, true), "Ann, the circle; Bob, on another floor", "a quest that needs two bosses")
    t:eq(DS.FloorFor(found, 2), 2, "keeps the floor shown if either is on it")
    local DP = ns.dungeonPoint
    local say = DP.Say({ kind = "boss", name = "Ann", wings = { "Armory" } }, { floor = 3, floors = 4, spot = "the circle" })
    t:ok(say:find("the circle, in the Armory.", 1, true) and not say:find("doesn't give", 1, true), say)
    say = DP.Say({ kind = "boss", name = "Ann", wings = { "Armory" } }, { floor = 3, floors = 4 })
    t:ok(say:find("somewhere on this floor", 1, true) and say:find("doesn't give the spot", 1, true), "one with none says what it said: " .. say)
end)

ns:Register("test", "boss spots: the skulls have the list's numbers, stand apart, and dim when beaten", function(t)
    local DS = ns.dungeonSpots
    local marks = DS.Marks(list(), SPOTS, 1, function(b) return b.name == "Bob" end)
    local says = {}
    for i, m in ipairs(marks) do says[i] = DS.Number(m) .. " " .. m.entries[1].name .. (m.beaten and " beaten" or "") end
    t:eq(table.concat(says, ", "), "2 Bob beaten, 4 Dot, 4 Dot, 5 Eve", "their places in the list, on this floor only")
    t:eq(DS.Number(DS.Marks(list(), SPOTS, 2)[1]), "1?", "a rough one has a question mark")
    -- Two that share their places.
    local two = { [1] = { { 1, 0.1, 0.1 }, { 1, 0.9, 0.9 } }, [2] = { { 1, 0.11, 0.1 }, { 1, 0.9, 0.91 } }, [3] = { { 1, 0.1, 0.1 } } }
    local rares = { entry("X", 1), entry("Y", 2), entry("Z", 3) }
    local both = DS.Marks(rares, two, 1, function(b) return b.name == "X" end)
    t:ok(#both == 3 and DS.Number(both[1]) == "1-2" and DS.Number(both[2]) == "1-2" and DS.Number(both[3]) == "3", "one skull a place for both, the one with a single place has its own")
    t:ok(not both[1].beaten and #both[1].entries == 2 and #both[1].npcs == 2, "one of them beaten: not dimmed while the other may be there")
    t:eq(DS.Number({ ns = { 1, 3 }, rough = true }), "1,3?", "numbers apart")
    DS.Spread(marks, 600, 400, 17)
    for i = 1, #marks do
        for j = i + 1, #marks do
            local d = math.sqrt((marks[i].px - marks[j].px) ^ 2 + (marks[i].py - marks[j].py) ^ 2)
            t:ok(d > 16.5, says[i] .. " and " .. says[j] .. " stand " .. math.floor(d) .. " apart")
        end
    end
    t:ok(marks[1].px < marks[4].px and math.abs(marks[1].px - 300) < 12, "side by side at their spot, not sent away")
    t:ok(marks[2].px == 60 and marks[2].py == 40, "one by itself isn't moved")
    local corner = DS.Spread({ { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }, 600, 400, 17)
    for _, m in ipairs(corner) do t:ok(m.px >= 8 and m.py >= 8, "never off the picture") end
    local lines = table.concat(DS.TipLines({ ns = { 1 }, many = 2, rough = true, beaten = true }), " ")
    t:ok(lines:find("Beaten this run", 1, true) and lines:find("2 places", 1, true) and lines:find("isn't sure", 1, true), lines)
    -- The run: this dungeon's visits that still go on, a wing each.
    local on = { name = "Test Depths", npcs = { [11] = true }, kills = { "Zed" } }
    local old, other = { name = "Test Depths", npcs = { [13] = true }, over = true }, { name = "Elsewhere", npcs = { [15] = true } }
    local npcs, names = DS.BeatenIn({ on, old, other }, "Test Depths", nil, function(v) return not v.over end)
    t:ok(npcs[11] and names[ns.dungeons.Plain("Zed")], "this run's, by creature and by name")
    t:ok(not npcs[13] and not npcs[15], "not the last run's, nor another dungeon's")
    t:ok(DS.BeatenIn({ old }, "Test Depths", old, function() return false end)[13], "the one you're standing in always counts")
end)

ns:Register("test", "boss spots: every boss with a spot is found from its dungeon's picture", function(t)
    -- (The picture's folder as the game has it, in whatever letters: a dungeon's own candidates lead to its spots.)
    local DS, DA = ns.dungeonSpots, ns.dungeonArt
    local reached = {}
    for _, name in ipairs({ "Blackfathom Deeps", "Blackrock Depths", "Blackrock Spire", "Dire Maul", "Gnomeregan", "Maraudon", "Onyxia's Lair", "Ragefire Chasm",
        "Razorfen Downs", "Razorfen Kraul", "Scarlet Monastery", "Shadowfang Keep", "Stratholme", "The Deadmines", "The Stockade", "Sunken Temple", "Uldaman",
        "Wailing Caverns", "Zul'Farrak" }) do
        local hit
        for _, base in ipairs(DA.Bases(name)) do if DS.On(base) then hit = base:lower() end end
        t:ok(hit, name .. " has its spots")
        reached[hit or ""] = true
    end
    for base in pairs(ns.BossSpotData.spots) do t:ok(reached[base], base .. " belongs to a dungeon Flow opens") end
    t:eq(DA.MapOf({ name = "X", base = "ZulFarrak", floors = {} }).base, "ZulFarrak", "the picture says which it is")
    t:ok(DS.On("ScarletMonastery") == ns.BossSpotData.spots.scarletmonastery and DS.On("Nowhere") == nil and DS.On(nil) == nil, "by its folder")
end)

ns:Register("test", "click: a boss's circle on the picture, moving down the list, its drops, the skulls and a quest", function(t)
    local DM, DA, DB, DS, DP, DW, DF, D, HL = ns.dungeonMap, ns.dungeonArt, ns.dungeonBosses, ns.dungeonSpots, ns.dungeonPoint, ns.dungeonWindow, ns.dungeonFocus, ns.dungeons, ns.hoverList
    if InCombatLockdown() then return end
    local f0 = DM._Frame()
    local had, was, selWas, askedWas = f0 and f0:IsShown(), f0 and { f0.dungeon, f0.shown, f0.tab }, DW.selected, DF.asked
    local floors, base = { 1, 2 }, "TestDepths"
    local function art(name, fl) return DA.MapOf({ name = name, base = base, floors = floors }, fl) end
    local inst = { id = 987654322, bosses = { { npcs = { 12 }, items = { 101 } }, { npcs = { 11 }, items = {} }, { npcs = { 14 }, items = {} }, { npcs = { 13 }, items = {} } } }
    local names = { [11] = "Bob", [12] = "Ann", [13] = "Dot", [14] = "Cid" }
    local visit = { name = "Test Depths", npcs = { [13] = true }, kills = {}, seen = time() }
    local ok, err = pcall(function()
        with(HL, "After", function() end, function()
        with(ns.BossSpotData, "spots", { testdepths = SPOTS, testflat = { [11] = { { 0, 0.5, 0.5 } } } }, function()
        with(ns.db, "dungeonBosses", { names = names }, function()
        with(ns.db, "dungeonLeft", { visits = { visit } }, function()
        with(DB.View(), "upOnly", nil, function()
        with(DA, "ArtFor", art, function()
        with(DM, "MapFor", function() return nil end, function()
        with(DM, "NeedsOf", function(id) return id == 77 and { { kind = "npc", id = 11 } } or {} end, function()
        with(DB, "InstanceOf", function() return inst, "areas" end, function()
        with(DB, "ReadItem", function(id) return DB.LootRow(id, { name = "Item " .. id }, nil, nil, 0, "dps") end, function()
        with(ns.dungeonWings, "Split", function() return nil end, function()
        with(D, "QuestList", function() return nil end, function()
            if f0 then f0:Hide() end
            DF.asked = nil
            DM:Open("Test Depths", "bosses")
            local f = DM._Frame()
            local rows, drop = {}, nil
            for _, r in ipairs(f.bossRows) do
                if r:IsShown() and r.lineKind == "boss" then rows[#rows + 1] = r end
                if r:IsShown() and r.item and r.item.id == 101 then drop = r end
            end
            t:eq(#rows, 4, "four bosses listed")
            local function skulls()
                local out = {}
                for _, b in ipairs(f.spotMarks or {}) do if b:IsShown() then out[#out + 1] = b end end
                return out
            end
            local function rings()
                local out = {}
                for _, c in ipairs(f.spotRings or {}) do if c:IsShown() then out[#out + 1] = c end end
                return out
            end
            -- (The game gives a size back a hair off what it was set to, at most screens' scale: 26.53.49.)
            local function across(r, size) return math.abs(r:GetWidth() - size) < 0.5 end
            local function point(r) r:GetScript("OnEnter")(r) end
            local function away(r) r:GetScript("OnLeave")(r); HL.Flush() end
            t:eq(f.shown, "art:1", "it opens on floor 1")
            local s = skulls()
            t:ok(#s == 3 and s[1].num:GetText() == "2" and s[2].num:GetText() == "4", "its bosses stand on it with the list's numbers")
            for _, b in ipairs(s) do
                local n = b.mark.ns[1]
                t:ok(rows[n] and rows[n].text:GetText():find(n .. ". " .. b.mark.entries[1].name, 1, true), "number " .. n .. " is that line of the list")
            end
            t:ok(s[2].mark.beaten and not s[1].mark.beaten, "the one beaten this run is dimmed")
            t:eq(#rings(), 0, "no circle until you point")
            -- Down the list.
            point(rows[1])
            local r = rings()
            t:ok(f.shown == "art:2" and #r == 1 and r[1].spot.rough and across(r[1], DS.ROUGH), "Ann: her floor, one wide circle")
            t:ok(f.pointBar.text:GetText():find("about here", 1, true), f.pointBar.text:GetText())
            point(rows[2])
            r = rings()
            t:ok(f.shown == "art:1" and #r == 1 and across(r[1], DS.SURE), "Bob: floor 1, a small circle")
            t:ok(f.pointBar.text:GetText():find("the circle", 1, true), f.pointBar.text:GetText())
            t:ok(skulls()[1].lit and not skulls()[2].lit, "and his skull lit")
            point(rows[3])
            t:ok(#rings() == 0 and f.pointBar.text:GetText():find("doesn't give the spot", 1, true), "Cid: no spot, and it says so")
            point(rows[4])
            t:ok(#rings() == 2 and f.pointBar.text:GetText():find("one of the 2 circles", 1, true), "Dot: both places")
            away(rows[4])
            t:ok(#rings() == 0 and not f.pointBar:IsShown() and not skulls()[1].lit, "pointing away: gone")
            t:ok(drop, "a drop is listed")
            if drop then point(drop); t:ok(f.shown == "art:2" and #rings() == 1, "one of Ann's drops: her circle"); away(drop) end
            t:eq(f.shown, "art:1", "and back to the floor it was on")
            -- A click keeps it, also while the list is drawn again.
            rows[2]:GetScript("OnClick")(rows[2], "LeftButton")
            HL.Flush(); DP.Back()
            t:ok(#rings() == 1, "clicked: it stays")
            DB.Redraw()
            t:ok(#rings() == 1 and skulls()[1].lit, "the list drawn again leaves it")
            rows[2]:GetScript("OnClick")(rows[2], "LeftButton"); DP.Back()
            t:eq(#rings(), 0, "clicked again: let go")
            -- A skull.
            local bob = skulls()[1]
            bob:GetScript("OnEnter")(bob)
            t:ok(rows[2].hot and rows[2].hot:IsShown() and not (rows[4].hot and rows[4].hot:IsShown()), "pointing at a skull lights its line")
            bob:GetScript("OnLeave")(bob)
            t:ok(not rows[2].hot:IsShown(), "and not after")
            DM:SetTab("quests")
            bob:GetScript("OnClick")(bob)
            t:ok(f.tab == "bosses" and #rings() == 1 and DP.kept and DP.kept.name == "Bob", "a click on it: its loot, and the circle kept")
            DP.OffMark(); DP.kept = nil; DP.Back()
            -- A quest that needs a boss.
            local _, words = DP.Show({ kind = "quest", id = 77, name = "Bob Must Go", wings = {} })
            t:ok(#rings() == 1 and words:find("Bob, the circle", 1, true), "a quest that asks for Bob: his circle: " .. tostring(words))
            DP.Show({ kind = "quest", id = 77, name = "Bob Must Go", wings = {}, outside = "Elwynn" })
            t:eq(#rings(), 0, "one done outside: none")
            DP.Back()
            DF.Show("Test Depths", 77, "Bob Must Go")
            t:ok(#rings() == 1 and DP.kept and DP.kept.id == 77, "opened on that quest: the circle is there at once")
            t:ok(skulls()[1].ring:IsShown() and not skulls()[2].ring:IsShown(), "and the boss it needs has its ring")
            DF.asked = nil
            -- A picture without floors, and one Flow has no spots for.
            floors, base = {}, "TestFlat"
            DM:ShowMap("Test Depths")
            t:eq(#skulls(), 1, "a picture without floors has its boss")
            for _, x in ipairs(f.bossRows) do if x:IsShown() and x.lineKind == "boss" and x.boss.name == "Bob" then point(x) end end
            t:ok(#rings() == 1 and not f.pointBar.edges[1]:IsShown(), "and its circle")
            base = "TestNowhere"
            DM:ShowMap("Test Depths")
            t:ok(#skulls() == 0 and #rings() == 0, "one with no spots: as before")
            t:runs("the diagnostics lines are made", DS.Lines)
        end) end) end) end) end) end) end) end) end) end) end) end)
    end)
    DW.selected, DF.asked = selWas, askedWas
    DP.kept = nil
    GameTooltip:Hide()
    local f = DM._Frame()
    if f then DS.Hide(f) end
    if had then pcall(DM.ShowMap, DM, was[1], was[2]); DM:SetTab(was[3]) elseif f then f:Hide() end
    t:ok(ok, "no error: " .. tostring(err))
end)
