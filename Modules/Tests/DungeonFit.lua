-- Self-tests for which level counts for a dungeon's quest (Dungeons.lua D.Fit, QuestData.lua Q.LevelFits, 26.52.43).
-- "flow did not suggest I take ancient gurubashi idol, should I take it?": a level 40 quest for The Drowned City (35 to
-- 42 by the game), offered to a level 36 and left alone as "4 above your level".
-- Same harness as Modules/Tests.lua; nothing saved is touched.

local _, ns = ...

local with = ns.tests.With

local function city(level) return ns.dungeons.FitOf({ name = "The Drowned City", lo = 35, hi = 42, min = 30, level = level }) end

ns:Register("test", "dungeons: a dungeon's quest fits by the dungeon's levels, not its own", function(t)
    local D = ns.dungeons
    local fit = city(36)
    t:ok(fit.ok and fit.why == nil and fit.words == "The Drowned City is for level 35 to 42", "Ancient Gurubashi Idol at 36: " .. fit.words)
    t:ok(city(33).ok and not city(32).ok, "from two under where it starts, as the Dungeons list has it")
    t:eq(city(32).why, "The Drowned City is for level 35 to 42 (Flow takes its quests from level 33)", "too high: said by the dungeon")
    local eye = { name = "Razorfen Downs", lo = 37, hi = 46, min = 34, level = 36 }
    t:ok(D.FitOf(eye).ok, "The Coldbringer's Eye at 36: a dungeon one level above you is on the list, and so is its quest")
    eye.min = 37
    t:ok(not D.FitOf(eye).ok and D.FitOf(eye).from == 37, "but not before the game gives it")
    t:eq(D.FitOf({ name = "X", min = 30, level = 36 }), nil, "no known levels: no answer")
    t:eq(D.FitOf({ name = "X", lo = 60, level = 60 }).words, "X is for level 60", "one level")
    -- Done outside though it's filed under the dungeon: not the dungeon's to say.
    t:ok(D.DoneOutside({ { [267] = {} } }, { [16544] = true }), "its mobs are all outside")
    t:ok(not D.DoneOutside({ { [267] = {} }, { [16544] = {} } }, { [16544] = true }), "one of them is inside")
    t:ok(not D.DoneOutside({}, { [16544] = true }), "nothing placed: the dungeon it's filed under")
    -- Its words, when nothing it asks for is placed.
    local names = { [16550] = "The Drowned City", [722] = "Razorfen Downs", [491] = "Razorfen Kraul" }
    t:eq(D.NamedIn("Recover an Ancient Gurubashi Idol from the Drowned City.", names), 16550, "the dungeon it names")
    t:eq(D.NamedIn("Bring 5 Razorfen Tusks to Sutara.", names), nil, "a part of a name isn't one")
    t:eq(D.NamedIn(nil, names), nil, "no words: none")
    t:eq(D.BackHere({ 7 }, { 7 }, "Mazu'kon"), "Hand it in back here, to Mazu'kon: you come back with it after the run.", "handed in where it's given: said")
    t:eq(D.BackHere({ 7 }, { 8 }, "Mazu'kon"), nil, "to someone else: not")
end)

ns:Register("test", "dungeons: the route, the reasons, the counts and the lists give one answer for its level", function(t)
    local D, Q, OR, ZQ, W, DQ, QS = ns.dungeons, ns.quests, ns.offRoute, ns.zoneQuests, ns.whereNext, ns.dungeonQuests, ns.questShare
    -- 1: a dungeon that fits; 2: one too high; 3: no dungeon decides (outside, a raid's, no known levels). All level 40, at 36.
    local fits = { city(36), D.FitOf({ name = "Krol'dok Stronghold", lo = 40, hi = 47, level = 36 }) }
    local want = { true, false, false }
    with(D, "Fit", function(id) return fits[id] end, function()
    with(ns.db.nav, "questsAbove", nil, function()
        for id = 1, 3 do
            local n = "quest " .. id .. ": "
            t:eq((Q.LevelFits(id, 40, 36)), want[id], n .. "the route")
            local r = OR.Reason({ level = 40, myLevel = 36, above = 2, fit = fits[id], known = true, giver = true, looked = true, doable = true })
            t:eq(r.code, ({ "cause", "dungeon", "level" })[id], n .. "the reason")
            local kind = W.Kind({ id = id, level = 40, giver = true }, { taken = function() return false end, whyNot = function() end,
                hidden = function() return false end, rival = function() return false end, ceiling = 38, fits = D.Fits })
            t:eq(kind, want[id] and "take" or "level", n .. "the zone's count")
            local ok = D.Fits(id)
            t:eq(DQ.Kind({ state = "pickup", level = 40, fits = ok }, nil, 36, 2), want[id] and "get" or "later", n .. "Flow Dungeon Quests")
            local runs = D.CutRuns({ { id = id, name = "Q", level = 40, dungeon = 9, dungeonName = "Nine", state = "pickup", fits = ok } }, 36, 31)
            t:eq(#runs, want[id] and 1 or 0, n .. "the Dungeons list")
            t:eq((QS.Fit({ known = true, level = 40, myLevel = 36, free = 11, dungeon = "Nine", fit = fits[id] })), want[id], n .. "shared by your party")
        end
        t:eq((Q.LevelFits(3, 38, 36)), true, "outside, two above you: within Quest levels, as before")
        t:eq(ZQ.Word({ dungeon = "Krol'dok Stronghold", fit = fits[2], myLevel = 36 }), "high", "Flow Quest Log: above you")
        t:eq(ZQ.Word({ dungeon = "The Drowned City", fit = fits[1], myLevel = 36 }), "run", "and one that fits is for a run")
        local words = OR.Words(OR.Reason({ level = 40, myLevel = 36, above = 2, fit = fits[2] })) or ""
        t:ok(words:find("Krol'dok Stronghold is for level 40 to 47", 1, true) and not words:find("Quest levels", 1, true), "the real reason: " .. words)
        t:ok(DQ.Next({ state = "pickup", level = 40, fits = false, fitWords = fits[2].why }, "later", nil, nil, 36)[1]:find("level 40 to 47", 1, true) ~= nil, "in its row too")
    end) end)
    -- The other faction's, though the dungeon fits.
    local why = OR.Reason({ level = 40, myLevel = 36, above = 2, fit = fits[1], known = true, why = "race", whyText = "for another race or faction" })
    t:eq(why.code, "data:race", "the other faction's: that's the reason, and no step")
    local runs, _, empty = D.CutRuns({ { id = 1, level = 40, dungeon = 9, dungeonName = "Nine", state = "notforyou", info = "for another race or faction", fits = true } }, 36, 31)
    t:ok(#runs == 0 and #empty == 1, "and not one of the dungeon's quests for you")
    -- Taking it isn't weighed as a quest four levels above you.
    local g = { key = "pickup:987654301", level = (UnitLevel("player") or 1) + 4, dungeonFit = true, details = {} }
    ns.xpValue:Apply({ g })
    t:eq(g.levelsAbove, 0, "no wait for being above you")
end)

ns:Register("test", "dungeons: a quest for one at your level is a step where you stand, a few at most", function(t)
    local D = ns.dungeons
    local spots = { [1] = 20, [2] = 300, [3] = 10, [4] = 5 }
    local runs = { { key = "a", name = "The Drowned City", dungeon = 16550, pickups = { 1, 2 } }, { key = "b", name = "Molten Core", dungeon = 2717, pickups = { 3 } },
                   { key = "c", name = "Gnomeregan", dungeon = 721, pickups = { 4 } } }
    local o = { me = { cont = 1, wx = 0, wy = 0 }, prepared = function(k) return k == "c" end, take = function() return true end,
                giver = function(id) return { cont = 1, wx = spots[id] or id - 100, wy = 0 } end }
    local list = D.Beside(runs, o)
    t:ok(#list == 1 and list[1].id == 1 and list[1].run == "The Drowned City", "the one beside you: not one 300 yd off, a raid's, or your prepared run's")
    o.was = { [2] = true }
    t:eq(#D.Beside(runs, o), 2, "a step already stays until 400 yd")
    o.was, o.take = nil, function() return false end
    t:eq(#D.Beside(runs, o), 0, "not one you can't take")
    o.take = function() return true end
    local many = { { key = "m", name = "M", pickups = { 101, 102, 103, 104, 105 } } }
    t:eq(#D.Beside(many, o), D.SEA_MAX, "never a flood")
    local ok, err = pcall(D.BesidePicks, D)
    t:ok(ok, "your own are read: " .. tostring(err))
    -- The quest data installed here, when it has them.
    local fit = D.Fit(96774, 36)
    if fit then
        t:ok(fit.name:find("Drowned City", 1, true) ~= nil, "Ancient Gurubashi Idol is The Drowned City's: " .. fit.words)
        t:eq(fit.ok, D.Band(fit.lo, fit.hi, 36) ~= "high", "and goes by its levels")
        t:ok(#D.PickupLines(96774) >= 1, "its step says so")
    end
    t:eq(D.Fit(987654301), nil, "a quest nobody knows: no answer")
end)
