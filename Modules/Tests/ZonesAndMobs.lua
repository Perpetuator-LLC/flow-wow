-- Self-tests (26.52.41): what a zone's "to pick up" counts (Nav/WhereNext.lua), whether a quest's mobs can be attacked
-- (Quests/MobSides.lua), aboard a boat or not (Nav/AloftPlan.lua), and a profession planned over several frames.
local _, ns = ...

ns:Register("test", "zones: \"to pick up\" is what you can take now; the rest is said apart", function(t)
    local W, N = ns.whereNext, ns.nav
    -- Desolace on 24 December: sixteen counted, none of them to be had.
    local why = { [2] = "needs", [3] = "high", [5] = "crumb", [7] = "eligible" }
    local o = { ceiling = 38, taken = function(id) return id == 9 end, whyNot = function(raw) return why[raw] end,
        hidden = function(id) return id == 6 end, rival = function(id) return id == 8 end }
    local function kind(id, level, giver) return W.Kind({ id = id, raw = id, level = level or 35, giver = giver ~= false }, o) end
    t:eq(kind(1), "take", "nothing in the way: to pick up")
    t:eq(kind(2), "after", "waits for an earlier part")
    t:eq(kind(7), "after", "wants a reputation or skill first")
    t:eq(kind(3), "level", "not offered at your level yet")
    t:eq(kind(4, 39), "level", "over your limit for quest levels")
    t:eq(kind(5), "not", "only leads to a quest you've done")
    t:eq(kind(8), "not", "the other side of one of yours")
    t:eq(kind(6), "hidden", "you skipped it")
    t:eq(kind(1, 35, false), "found", "nobody gives it")
    t:eq(kind(9), nil, "in your log or done: not counted at all")
    o.leadIn = function(id) return id == 1 and { by = 10 } or nil end
    t:eq(kind(1), "after", "the quest that leads to it goes first: not to pick up yet, as the route says")
    o.leadIn = nil
    local list = {}
    for k, n in pairs({ after = 8, level = 3, hidden = 2, ["not"] = 2, found = 1 }) do
        for _ = 1, n do list[#list + 1] = { level = 35, xp = 100, kind = k } end
    end
    local c = W.Count(list)
    t:ok(c.take == 0 and c.later == 11 and c.quests == 11 and c.xp == 1100, "none now, 11 later, the other five not at all")
    c.name = "Desolace"
    t:eq(N.ZoneChoiceText({ name = "Desolace", on = true, route = { steps = 1 }, where = c, range = { 30, 40 } }),
        "Desolace 30-40: 1 step, 8 wait for another quest, 3 above your level", "its row")
    list[#list + 1] = { level = 34, xp = 100, kind = "take" }
    local d = W.Count(list)
    d.name = "Desolace"
    t:eq(N.ZoneChoiceText({ name = "Desolace", on = true, where = d, range = { 30, 40 } }),
        "Desolace 30-40: 1 to pick up, 8 wait for another quest, 3 above your level", "with one to be had")
    local tip = table.concat(W.TipLines(c), "|")
    t:ok(tip:find("Nothing to pick up now", 1, true) and tip:find("Later: 8 after another quest", 1, true) and tip:find("3 from a higher level", 1, true)
        and tip:find("Not counted: 2 you skipped", 1, true), "its tooltip says why: " .. tip)
    -- A zone you picked with nothing to do now is done for now; one with nothing to start on isn't suggested.
    local work = N.ZoneWork({ [1] = true }, {}, { [1] = c }, nil, function() return "Desolace" end)
    t:ok(work[1].done and work[1].pickup == 0, "nothing to do there now: done for now")
    local a, b = { name = "A", quests = 11, take = 0, xp = 9000 }, { name = "B", quests = 6, take = 2, xp = 5000 }
    W.Suggest({ a, b })
    t:ok(b.suggested and not a.suggested, "suggested: one you can start on")
    t:eq(W.Take({ quests = 7 }), 7, "not asked yet: as before")
    t:ok(pcall(W.Lines), "/flow where builds")
end)

ns:Register("test", "quests: whether a quest's mobs can be attacked goes by their faction template, then by the game", function(t)
    local MS = ns.mobSides
    -- The Dalaran mobs of Stone Tokens: "friendly" to both, with a template that is an enemy of the Horde.
    t:eq(MS.Judge("AH", 4, "Horde"), "fight", "an enemy of the Horde, for a tauren")
    t:eq(MS.Judge("AH", 4, "Alliance"), "unsure", "for a dwarf the data only says friendly")
    t:eq(MS.Judge("AH", 12, "Horde"), "fight", "enemies of several")
    t:eq(MS.Judge("AH", 1, "Alliance"), "fight", "an enemy of every player")
    t:eq(MS.Judge("AH", nil, "Horde"), "unsure", "no template: not sure")
    t:eq(MS.Judge("A", 0, "Horde"), "fight", "the other side's")
    t:eq(MS.Judge(nil, nil, "Horde"), "fight", "a plain mob")
    t:eq(MS.Judge("AH", 4, "Horde", false), "no", "the game's own answer comes first")
    t:eq(MS.Judge("AH", nil, "Horde", true), "fight", "either way")
    local side = { [1] = "fight", [2] = "unsure", [3] = "no" }
    local function of(id) return side[id] end
    t:eq(MS.LineFor({ { id = 1, name = "A" }, { id = 2, name = "B" } }, of), nil, "one you can fight is enough")
    t:ok(tostring(MS.LineFor({ { id = 2, name = "Dalaran Worker" } }, of)):find("isn't sure you can attack Dalaran Worker", 1, true) ~= nil, "not sure: said on the step")
    t:ok(tostring(MS.LineFor({ { id = 3, name = "Dalaran Worker" } }, of)):find("you can't attack Dalaran Worker", 1, true) ~= nil, "the game said no: said")
    t:eq(MS.LineFor({}, of), nil, "no mobs: nothing")
    -- Kept for your side only, and no longer asked for.
    local with = ns.tests.With
    local all = ns.db.quests.sides
    ns.db.quests.sides = {}
    MS.watch[-5] = "check"
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function() MS.Keep(-5, true, 2, "Test Mob", "Horde", "check") end)
        t:ok(ns.db.quests.sides.Horde and ns.db.quests.sides.Horde[-5].attack == true and not ns.db.quests.sides.Alliance, "the game's answer, for the Horde")
        t:eq(MS.watch[-5], nil, "asked once")
        t:ok(pcall(MS.Lines), "the diagnostics say it")
    end)
    MS.watch[-5], ns.db.quests.sides = nil, all
    if not ok then error(err, 0) end
end)

ns:Register("test", "route: aboard a boat only once it has left, not for a jump by the dock", function(t)
    local AP = ns.aloftPlan
    local by = { key = "ratchet-bootybay", to = "Booty Bay", board = { cont = 1, wx = 0, wy = 0 } }
    local function p(x) return { cont = 1, wx = x, wy = 0 } end
    local run = AP.RunStep(nil, p(10), p(18), 1, by, 100)
    t:ok(not AP.HasLeft(run), "one second, 8 yards: a stop or a landing, not the boat")
    for i = 1, 3 do run = AP.RunStep(run, p(10 + i * 8), p(18 + i * 8), 1, by, 100 + i) end
    t:ok(not AP.HasLeft(run), "four seconds: not yet")
    local boat
    for i = 0, 5 do boat = AP.RunStep(boat, p(10 + i * 20), p(30 + i * 20), 1, by, 100 + i) end
    t:ok(AP.HasLeft(boat), "six seconds and 120 yards out: it has left")
    local inward
    for i = 0, 5 do inward = AP.RunStep(inward, p(400 - i * 20), p(380 - i * 20), 1, by, 100 + i) end
    t:ok(not AP.HasLeft(inward), "carried toward the dock: it's coming in")
    local none
    for i = 0, 5 do none = AP.RunStep(none, p(i * 20), p(20 + i * 20), 1, nil, 100 + i) end
    t:ok(not AP.HasLeft(none) and not AP.HasLeft(nil), "by no boarding place: no crossing")
    local words = AP.RunText(boat)
    t:ok(words:find("carried 6 s, 120 yd (fastest 20 yd/s)", 1, true) and words:find("120 yd further from it", 1, true), "the log says how long, how far and how fast: " .. words)
end)

ns:Register("test", "route: a flight from a flight master by the dock isn't the boat", function(t)
    local AP = ns.aloftPlan
    t:eq(AP.NotAboard(true, nil, 100, true), "flight", "the game says it's a flight")
    local trip = { from = "Ratchet", to = "Thunder Bluff", start = 100 }
    t:eq(AP.NotAboard(false, trip, 107, true), "chosen", "seven seconds after choosing it, the game hasn't said so yet: still the flight")
    t:eq(AP.NotAboard(false, trip, 100 + AP.CHOSEN_WAIT, true), nil, "chosen long ago and never flown: a boat can be a boat")
    t:eq(AP.NotAboard(false, trip, 50, true), nil, "a trip from another login's clock")
    t:eq(AP.NotAboard(false, nil, 100, false), "control", "control taken from you: a ride, not a boat")
    t:eq(AP.NotAboard(false, nil, 100, true), nil, "standing on deck: nothing against it")
    t:ok(not AP.Carried({ cont = 1, wx = 0, wy = 0 }, { cont = 1, wx = 300, wy = 0 }, 10, false, false), "ten seconds between two looks: a loading screen, not a boat")
end)

ns:Register("test", "hitches: a slow profession is planned over several frames, to the same steps", function(t)
    local SP, N = ns.skillPlan, ns.nav
    local clock, did = 0, {}
    local function one(prof, _, out)
        return N.Sliced(function(pause)
            for i = 1, 3 do clock = clock + 6; did[#did + 1] = prof .. i; pause() end
            out[#out + 1] = { key = prof }
        end, 5, function() return clock end)
    end
    local step = SP.Slices(function() return {}, { { prof = "Cooking" }, { prof = "Tailoring" } } end, one, function(out) return out end)
    local frames, done, steps = 0, false, nil
    while not done and frames < 30 do frames = frames + 1; done, steps = step() end
    t:eq(table.concat(did, ","), "Cooking1,Cooking2,Cooking3,Tailoring1,Tailoring2,Tailoring3", "each piece once, in order")
    t:ok(steps and #steps == 2 and steps[1].key == "Cooking", "the same steps")
    t:eq(frames, 9, "the start, then a frame a piece")
end)
