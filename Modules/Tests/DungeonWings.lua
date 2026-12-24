-- Self-tests: a dungeon quest over several wings, one opened by a finished quest's hand-in, and the quests to take
-- before crossing the sea for a dungeon (Nav/Dungeons.lua, 26.52.39).
local _, ns = ...

-- Scarlet Monastery's wings as D.WINGS and the quest data make them.
local WINGS = {
    { name = "Graveyard", bosses = { [3983] = true }, lo = 32, hi = 34 },
    { name = "Library", bosses = { [3974] = true, [6487] = true }, lo = 34, hi = 37 },
    { name = "Armory", bosses = { [3975] = true }, lo = 40, hi = 40 },
    { name = "Cathedral", bosses = { [4542] = true, [3976] = true, [3977] = true }, lo = 40, hi = 42 },
}
local function kill(id, name, level) return { creatures = { { id = id, name = name, level = level } } } end
local function into()
    return { kill(3977, "High Inquisitor Whitemane", 42), kill(3976, "Scarlet Commander Mograine", 42), kill(3975, "Herod", 40), kill(3974, "Houndmaster Loksey", 34) }
end

ns:Register("test", "dungeons: a quest with bosses in several wings stands under each, with what's there", function(t)
    local D = ns.dungeons
    local found = D.WingsFor(into(), WINGS)
    t:eq(found[1], nil, "nothing in the Graveyard")
    t:eq(found[2] and found[2][1], "Houndmaster Loksey is here", "the Library has one of them")
    t:eq(found[3] and found[3][1], "Herod is here", "the Armory one")
    t:eq(found[4] and #found[4], 2, "the Cathedral two")
    local done = into()
    done[4].done = true
    t:eq(D.WingsFor(done, WINGS)[2], nil, "Loksey dead: the Library has nothing left for it")
    t:ok(D.ObjectiveDone("Houndmaster Loksey", { { text = "Houndmaster Loksey slain: 1/1", finished = true } }), "read from your log")
    t:ok(not D.ObjectiveDone("Herod", { { text = "Herod slain: 0/1", finished = false } }) and not D.ObjectiveDone(nil, {}), "not done, or not in your log")
    -- An item: the boss's wing; from plain mobs, every wing whose levels they fit.
    found = D.WingsFor({ { item = "Mythology of the Titans", creatures = { { id = 6487, name = "Arcanist Doan", level = 37 }, { id = 9, level = 41 } } } }, WINGS)
    t:ok(found[2] and found[2][1] == "Arcanist Doan drops Mythology of the Titans here" and not found[4], "a boss's drop is his wing's")
    found = D.WingsFor({ { item = "Hearts of Zeal", creatures = { { id = 1, level = 33 }, { id = 2, level = 35 }, { id = 3, level = 40 }, { id = 4, level = 12 } } } }, WINGS)
    t:ok(found[1] and found[2] and found[3] and found[4], "mobs of several wings drop it: each of them, and both that fit a level alike")
    t:ok(found[2][1]:find("^Hearts of Zeal drops here") ~= nil and #found[2] == 1, tostring(found[2][1]))
    t:eq(D.GivesLine({ "Herod is here" }, { "Library", "Cathedral" }), "Herod is here; the rest is in Library and Cathedral", "in words")
    t:eq(D.GivesLine(nil, nil), nil, "one wing: nothing to add")
end)

ns:Register("test", "dungeons: each wing's run counts such a quest, and its XP once over them all", function(t)
    local D = ns.dungeons
    local base = { id = 1048, name = "Into The Scarlet Monastery", level = 42, dungeon = 796, dungeonName = "Scarlet Monastery", state = "ready" }
    local list = D.WingEntries(base, { { name = "Library", gives = { "Houndmaster Loksey is here" }, others = { "Armory" } },
        { name = "Armory", gives = { "Herod is here" }, others = { "Library" } } })
    t:ok(#list == 2 and list[2].wing == "Armory" and list[2].parts == 2 and base.wing == nil, "an entry a wing, the quest itself untouched")
    t:eq(#D.WingEntries(base, {}), 1, "no wing known: one entry")
    local runs = D.CutRuns(list, 40, 35)
    t:eq(#runs, 2, "two wings with something to do")
    local armory
    for _, r in ipairs(runs) do if r.wing == "Armory" then armory = r end end
    t:ok(armory and armory.ready[1] == 1048 and armory.count == 1, "the Armory has it in your log")
    local lines = D.QuestLines(armory, function() return { name = "Into The Scarlet Monastery", level = 42, giver = "Varimathras" } end)
    t:eq(lines[1], "In your log: Into The Scarlet Monastery (42) - Herod is here; the rest is in Library", "and says what's there")
    local o = { level = 40, estimate = function() return 1000 end, share = function() return 1 end }
    t:eq(D.Worth(runs[1], o).questXP + D.Worth(runs[2], o).questXP, 1000, "its XP is shared between them")
    local note = table.concat(D.StepNoteLines("Scarlet Monastery", runs, function() return "Into" end), "\n")
    t:ok(note:find("In your log (1):", 1, true) ~= nil, "a step's card names it once: " .. note)
end)

ns:Register("test", "dungeons: a part finished and handed in outside counts as done for the one after it", function(t)
    local D, DQ = ns.dungeons, ns.dungeonQuests
    local quests = { [2842] = { Id = 2842, name = "Chief Engineer Scooty", level = 35 }, [2843] = { Id = 2843, name = "Gnomer-gooooone!", level = 35, preQuestSingle = { 2842 } } }
    local function ctx(finished)
        return { get = function(id) return quests[id] end, done = {}, log = { [2842] = true }, level = 36, eligible = function() return true end,
            dungeonOf = function() return 721 end, atEntrance = function() return false end, handIn = function(id) return finished and id == 2842 end }
    end
    t:eq((D.State(quests[2843], ctx(false))), "nextrun", "not finished: it's done inside first")
    local st, info = D.State(quests[2843], ctx(true))
    t:ok(st == "unlock" and info[1].handIn and info[1].inLog, "finished: it opens at the hand-in (" .. tostring(st) .. ")")
    local e = { id = 2843, name = "Gnomer-gooooone!", level = 35, dungeon = 721, dungeonName = "Gnomeregan", state = st, info = info }
    local run = D.CutRuns({ e }, 36, 30)[1]
    t:ok(run and #run.opens == 1 and #run.leadIns == 0, "the run knows it, with nothing else to pick up for it")
    t:ok(D.WorkInside(run, function() return true end), "so there's a reason to go in")
    t:eq(D.Counts(run).missing, 1, "it's still to be had")
    t:ok(D.HaveLine(run):find("1 still to pick up", 1, true) ~= nil, D.HaveLine(run))
    local kind = DQ.Kind(e, false, 36, 2)
    local next_ = DQ.Next(e, kind, { giver = "Scooty", zone = "Stranglethorn Vale" }, function() return { name = "Chief Engineer Scooty" } end, 36)
    t:eq(next_[2], "1. Hand in Chief Engineer Scooty (finished, in your log).", "its row says what opens it")
    t:eq(next_[3], "2. Then pick it up from Scooty, Stranglethorn Vale.", "and who gives it")
end)

ns:Register("test", "dungeons: a quest for one across the sea, given close by, is a step before you cross", function(t)
    local D = ns.dungeons
    local runs = { { key = "796:Library", name = "Scarlet Monastery Library", pickups = { 1049, 7, 8 }, to = 0 },
                   { key = "721:", name = "Gnomeregan", pickups = { 4601 }, to = 0 }, { key = "9:", name = "Razorfen Downs", pickups = { 5 }, to = 1 } }
    local spots = { [1049] = { cont = 1, wx = 300, wy = 0 }, [7] = { cont = 1, wx = 1200, wy = 0 }, [8] = { cont = 0, wx = 0, wy = 0 },
                    [4601] = { cont = 1, wx = 10, wy = 0 }, [5] = { cont = 1, wx = 5, wy = 0 } }
    local o = { me = { cont = 1, wx = 0, wy = 0 }, crossTo = { [0] = true }, contOf = function(r) return r.to end,
        prepared = function(k) return k == "721:" end, take = function() return true end, giver = function(id) return spots[id] end }
    local near, far = D.BeforeSea(runs, o)
    t:ok(#near == 1 and near[1].id == 1049 and near[1].run == "Scarlet Monastery Library", "Compendium of the Fallen, 300 yd off")
    t:ok(#far == 1 and far[1].id == 7, "one 1,200 yd off is for the crossing's card; not one given over there, on your route already, or for a dungeon here")
    o.was = { [7] = true }
    t:eq(#(D.BeforeSea(runs, o)), 2, "a step already stays one a little further, so it doesn't come and go")
    o.was, o.take = nil, function() return false end
    t:eq(#(D.BeforeSea(runs, o)), 0, "not one you can't take now")
    o.take, o.crossTo = function() return true end, {}
    near, far = D.BeforeSea(runs, o)
    t:eq(#near + #far, 0, "no crossing on your route: nothing")
    o.crossTo = { [0] = true }
    local many = { { key = "m", name = "M", to = 0, pickups = {} } }
    for i = 1, 6 do many[1].pickups[i] = 100 + i; spots[100 + i] = { cont = 1, wx = i, wy = 0 } end
    near, far = D.BeforeSea(many, o)
    t:ok(#near == D.SEA_MAX and #far == 6 - D.SEA_MAX and near[1].id == 101, "never a flood: the nearest few")
    t:eq(D.SeaLine({}, D.QuestInfo), nil, "none: no line")
    t:eq(D.SeaLine({ { id = 1, run = "Scarlet Monastery Library" } }, function() return { name = "Compendium of the Fallen", giver = "Sage Truthseeker", zone = "Thunder Bluff" } end),
        "For dungeons over there, still to be had on this side: Compendium of the Fallen (for Scarlet Monastery Library) from Sage Truthseeker, Thunder Bluff.", "the card's line")
    local ok, err = pcall(D.SeaPicks, D)
    t:ok(ok, "your own are read: " .. tostring(err))
end)
