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
            t:eq(r and r.code or "none", ({ "none", "dungeon", "level" })[id], n .. "the reason")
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

-- "actually I don't have that dungeon selected so maybe not" (26.52.44): only a dungeon you've picked brings its quests.
ns:Register("test", "dungeons: one you haven't picked brings no quest onto the route, and that's the reason given", function(t)
    local D, OR, W, ZQ = ns.dungeons, ns.offRoute, ns.whereNext, ns.zoneQuests
    -- City of Dalaran was the run on the route; The Drowned City (16550) wasn't.
    t:ok(not D.PickedIn({ "2817:" }, 16550, {}), "another dungeon's run")
    t:ok(D.PickedIn({ "2817:", "16550:" }, 16550, {}), "picked, beside another")
    t:ok(D.PickedIn({ "796:Library" }, 796, { "Armory", "Library" }) and not D.PickedIn({ "796:Library" }, 796, { "Armory" }), "a wing brings its own")
    t:ok(D.PickedIn({ "796:Library" }, 796, {}) and D.PickedIn({ "796:" }, 796, { "Armory" }), "no wing known: any of them")
    t:ok(not D.PickedIn({}, 796, {}) and not D.PickedIn(nil, 796), "nothing picked")
    local words = D.UnpickedWords("The Drowned City", 35, 42, true)
    t:eq(words, "it's for The Drowned City (level 35 to 42), which isn't one of your dungeon runs", "why, with its levels")
    t:eq(D.UnpickedWords("Molten Core", 60, 60), "it's for Molten Core (level 60), which isn't one of your dungeon runs", "a raid's too")
    t:ok(D.UnpickedWords("X", 45, 50, false):find("above your level and isn't one of your dungeon runs", 1, true) ~= nil, "too high as well: both")
    local function reason(more)
        local f = { level = 40, myLevel = 36, above = 2, fit = city(36), unpicked = { words = words }, known = true, giver = true, zoneOn = true, looked = true, doable = true }
        for k, v in pairs(more or {}) do f[k] = v end
        return OR.Reason(f)
    end
    t:eq(reason().code, "unpicked", "not its level")
    t:eq(OR.Words(reason()), words .. " (Flow Router, Dungeons)", "with where to pick it")
    t:eq(reason({ fit = false, level = 60 }).code, "unpicked", "a raid's: the same, though its level is over the limit")
    t:eq(reason({ why = "race" }).code, "data:race", "the other faction's: that first")
    t:eq(reason({ unpicked = { reading = true } }).code, "looking", "the dungeons aren't read yet: not judged")
    t:eq(reason({ unpicked = false }), nil, "picked: nothing of the kind")
    local o = { taken = function() return false end, whyNot = function() end, hidden = function() return false end, rival = function() return false end,
        ceiling = 38, fits = function() return true end, unpicked = function(id) return id == 1 end }
    t:eq(W.Kind({ id = 1, level = 36, giver = true }, o), "dungeon", "a zone's count leaves it out")
    t:eq(W.Kind({ id = 2, level = 40, giver = true }, o), "take", "and counts it once its dungeon is picked")
    local c = W.Count({ { level = 36, kind = "dungeon" }, { level = 36, kind = "take" } })
    t:ok(c.take == 1 and c.quests == 1 and (W.OtherWords(c.kinds) or ""):find("1 for a dungeon that isn't one of your runs", 1, true) ~= nil, "said apart")
    local word, _, long = ZQ.Word({ dungeon = "The Drowned City", fit = city(36), unpicked = words, myLevel = 36 })
    t:ok(word == "run" and long:find("isn't one of your dungeon runs", 1, true) and long:find("Flow Router, Dungeons", 1, true), "Flow Quest Log: " .. long)
    -- Your own runs and the quest data installed here.
    t:eq(D:Unpicked(987654301), nil, "a quest nobody knows: not a dungeon's")
    local fit = D.Fit(96774, 36)
    if fit then
        t:ok(fit.name:find("Drowned City", 1, true) ~= nil and fit.ok == (D.Band(fit.lo, fit.hi, 36) ~= "high"), "Ancient Gurubashi Idol goes by " .. fit.words)
        with(ns.db.nav, "dungeonRun", {}, function()
            local off = D:Unpicked(96774)
            t:ok(off and off.words:find("isn't one of your dungeon runs", 1, true) ~= nil, "with no run picked it's left")
        end)
        with(ns.db.nav, "dungeonRun", { key = "16550:" }, function() t:eq(D:Unpicked(96774), nil, "with the dungeon picked it isn't") end)
    end
end)
