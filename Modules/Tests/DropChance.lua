-- Self-tests for the "!" over mobs that drop something starting a quest (Modules/Quests/DropChance.lua, 26.52.77).
-- "It's got exclamation mark above a bunch of mobs, and that wasn't there before ... after I've killed tons of these
-- mobs", nothing dropped "that gives me the Crystal in the Mountains": a world drop from 287 kinds of mob.
-- Same harness as Modules/Tests.lua. The quests, mobs and chances are made up; Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local DC, Q, QM = ns.dropChance, ns.quests, ns.questMarks

local WORLD, LOCAL, KNOWN = 999801, 999802, 999803   -- items
-- QuestieDB's answers, made up: a world drop from 30 kinds of mob, a local one from two, one with chances known.
local function stand(fn)
    local function get(_, what, id)
        if what == "GetItem" then
            if id == WORLD then local l = {}; for i = 1, 30 do l[i] = 1000 + i end; return { name = "Test Pendant", npcDrops = l } end
            if id == LOCAL then return { name = "Test Deed", npcDrops = { 2001, 2002 } } end
            if id == KNOWN then return { name = "Test Necklace", npcDrops = { 3001, 3002 } } end
        elseif what == "GetNPC" then
            return { name = id == 1001 and "Camp Ogre" or ("Mob " .. id), spawns = { [id < 2000 and (36 + id % 3) or 40] = { { 50, 50 } } } }
        end
    end
    local list = {
        { id = 999811, name = "Crystal Test", level = 1, zoneId = 45, dropItem = WORLD },
        { id = 999812, name = "Deed Test", level = 1, zoneId = 40, dropItem = LOCAL },
        { id = 999813, name = "Necklace Test", level = 1, zoneId = 40, dropItem = KNOWN },
    }
    with(Q, "QuestieGet", get, function()
    with(Q, "DropRate", function(_, item, npc) if item == KNOWN then return npc == 3001 and 14 or 0.4 end end, function()
    with(Q, "TooManySources", function() return false end, function()
    with(Q, "Missed", function() return list end, function()
    with(Q, "MissedScanning", function() return false end, function()
    with(Q, "PickedAreas", function() return { [45] = true } end, function()
    with(Q, "HereArea", function() return 36 end, function()
    with(ns.db, "dropLog", {}, function()
    with(ns.db.quests, "dropSince", nil, function()
        fn(list)
    end) end) end) end) end) end) end) end) end)
    QM._readDrops()   -- (your own marks back)
end

ns:Register("test", "drop chance: worth a kill or a world drop, by the best that's known", function(t)
    local function j(o) return (DC.Judge(o)) end
    t:ok(j({ rate = 14, kinds = 287, zones = 15 }), "a known 14%: worth it, however many drop it")
    t:ok(not j({ rate = 0.4, kinds = 1, zones = 1 }), "a known 0.4%: not, even from one mob")
    t:ok(not j({ kinds = 287, zones = 15 }), "not known, 287 kinds in 15 zones: a world drop")
    t:ok(not j({ kinds = 35, zones = 1 }), "35 kinds in one zone: too")
    t:ok(not j({ kinds = 14, zones = 5 }), "14 kinds over 5 zones: too")
    t:ok(j({ kinds = 17, zones = 1 }), "17 kinds in one place: worth it")
    t:ok(j({ kinds = 4, zones = 4 }), "four bosses in four zones: worth it")
    t:ok(j({ kinds = 1, zones = 1 }), "one named mob: worth it")
    t:ok(not j({ kinds = 2, zones = 1, many = true }), "Questie says too many sources: not")
    t:ok(not j({ kinds = 2, zones = 1, looted = DC.LOOTED, got = 0 }), "you've looted plenty with none: not")
    t:ok(j({ kinds = 287, zones = 15, looted = 100, got = 9 }), "9 of the 100 you looted had it: worth it")
    t:ok(j({ kinds = 2, zones = 1, looted = 5, got = 0 }), "five looted says nothing yet")
    t:eq(DC.Words("chance", 14, {}), "about 1 in 7", "a chance, in words")
    t:eq(DC.Words("world", nil, { kinds = 287, zones = 15 }), "a rare drop from 287 kinds of mob in 15 zones", "a world drop, in words")
    t:ok(DC.Words("few", nil, { kinds = 1 }):find("not known", 1, true) ~= nil, "not known says so")
end)

ns:Register("test", "drop chance: a world drop gets no ! and no tracker line; a likely one keeps both", function(t)
    stand(function(list)
        QM._readDrops()
        t:ok(not QM.DropMark("camp ogre"), "a camp of world droppers: no !")
        t:ok(QM.DropMark("mob 2001"), "one of two kinds that drop it: marked")
        t:ok(QM.DropMark("mob 3001"), "14%: marked")
        t:ok(not QM.DropMark("mob 3002"), "0.4% from the other: not")
        t:ok(not QM.DropMark("someone else"), "drops nothing of the sort: not")
        local drops = Q:Drops()
        t:eq(#drops, 3, "all three are still known")
        t:eq(#DC.Near(drops[1].info).mobs, 0, "nothing of the world drop near you")
        t:eq(#DC.Near(drops[3].info).mobs, 1, "of the known one, the likely mob only")
        t:eq(#DC.Near(drops[3].info).spawns, 1, "at its own places")
        -- The tracker's line, everything standing where you do.
        with(Q, "SpreadPoints", function() return { { map = 1, x = 50, y = 50 } } end, function()
        with(ns.nav, "ToWorld", function() return 999, 10, 10 end, function()
            local here = { { cont = 999, wx = 10, wy = 10 } }
            list[2], list[3] = nil, nil
            t:eq(Q:DropNear(990001, here, 100), nil, "only the world drop: no line")
            list[1] = { id = 999813, name = "Necklace Test", level = 1, zoneId = 40, dropItem = KNOWN }
            local near = Q:DropNear(990002, here, 100)
            t:ok(near and near.mob == "Mob 3001" and near.words == "about 1 in 7", "the likely one: its mob and how likely")
        end) end)
    end)
end)

ns:Register("test", "drop chance: the mob's tooltip says what the ! means; a rare one only with Ctrl", function(t)
    stand(function()
        QM._readDrops()
        local function tip(name, full)
            local lines = {}
            for i, r in ipairs(ns.dropTip.Lay(QM.TipBlocks(name, full), full)) do lines[i] = type(r) == "table" and r[1] or r end
            return lines
        end
        local l = tip("Mob 3001")
        t:ok(#l == 2 and l[1]:find("Yellow !: it drops Test Necklace, which starts the quest Necklace Test (about 1 in 7)", 1, true),
            "a marked one: what, which quest, how likely, on one line (" .. table.concat(l, " / ") .. ")")
        l = tip("Mob 3001", true)
        t:ok(#l == 2 and l[2] == "  How likely: about 1 in 7", "with Ctrl: how likely on its own (" .. table.concat(l, " / ") .. ")")
        t:eq(#tip("Camp Ogre"), 0, "a rare one: nothing, and no hint for it alone")
        l = tip("Camp Ogre", true)
        t:ok(#l == 1 and l[1]:find("Can drop Test Pendant (starts Crystal Test), rarely: a rare drop from 30 kinds of mob in 3 zones", 1, true) == 1,
            "with Ctrl: one quiet line, and why (" .. table.concat(l, " / ") .. ")")
        t:eq(#tip("Someone Else"), 0, "nothing for a mob that drops none")
    end)
end)

ns:Register("test", "drop chance: the diagnostics say what's marked, how likely, since when and why", function(t)
    local store = DC.Follow({}, { [5] = true }, 1000, 38, function() return "a" end)
    DC.Follow(store, { [5] = true, [6] = true }, 2000, 39, function() return "b" end)
    t:ok(store[5].at == 1000 and store[5].lv == 38 and store[5].why == "a", "the first time is kept")
    t:ok(store[6].at == 2000, "a new one from now")
    DC.Follow(store, { [6] = true }, 3000, 39, function() return "c" end)
    t:eq(store[5], nil, "one that's gone is forgotten")
    t:eq(DC.WhyZone("Arathi Highlands", true, true), "Arathi Highlands is one of your zones", "a zone you picked")
    t:eq(DC.WhyZone("Arathi Highlands", nil, nil), "you've quested in Arathi Highlands", "or quested in")
    stand(function()
        QM._readDrops()
        t:ok(ns.db.quests.dropSince and ns.db.quests.dropSince[999811] and ns.db.quests.dropSince[999811].why:find("one of your zones", 1, true), "kept as the marks are read")
        local text = table.concat(QM.Lines(), "\n")
        t:ok(text:find("Test Pendant starts Crystal Test [999811]: 0 kind(s) of mob marked with a !, 30 too rare", 1, true), "the world drop: none marked")
        t:ok(text:find("Test Necklace starts Necklace Test [999813]: 1 kind(s) of mob marked with a !, 1 too rare; Mob 3001: about 1 in 7; counts since", 1, true), "the likely one, and since when")
    end)
end)
