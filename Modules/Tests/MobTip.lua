-- Self-tests for the Ctrl lines on a mob's tooltip: what skinning it gives you (Quests/SkinLog.lua), what its
-- kind has dropped for you (Quests/DropLog.lua), and the one hook that asks for them (UnitTip.lua).
-- Everything goes into tables of the test's own; the game's functions are never stood in for.
local _, ns = ...
local With = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
local function line(over)
    local o = { prof = "Skinning", sure = true, level = 37, myLevel = 38, rank = 201, max = 225, bonus = 0 }
    for k, v in pairs(over or {}) do o[k] = v end
    return ns.skinLog.Line(o)
end

ns:Register("test", "mob tooltip: the skill a mob needs by its level", function(t)
    local S = ns.skinLog
    for level, need in pairs({ [1] = 1, [10] = 1, [11] = 10, [15] = 50, [20] = 100, [21] = 105, [37] = 185, [60] = 300 }) do
        t:eq(S.Need(level), need, "level " .. level)
    end
    t:eq(S.Need(-1), nil, "a hidden level")
    t:eq(S.Need(nil), nil, "none")
end)

ns:Register("test", "mob tooltip: skinning in words, assumed until your own record says", function(t)
    local S = ns.skinLog
    local text, band = line()
    t:eq(text, "Skinning: needs 185, you have 201: probably a point nearly every time (orange); less often from about 210, none from about 285", "16 over")
    t:eq(band, "orange", "its colour")
    text, band = line({ rank = 215 })
    has(t, text, "probably often a point (yellow); less often from about 235, none from about 285")
    t:eq(band, "yellow", "30 over")
    has(t, line({ rank = 240, max = 300 }), "a point now and then (green); none from about 285")
    text, band = line({ rank = 290, max = 300 })
    has(t, text, "no more points (grey)")
    t:ok(not text:find(";", 1, true), "nothing comes after grey: " .. text)
    t:eq(band, "grey", "105 over")
    t:ok(not line({ level = 50, rank = 260, max = 300 }):find("none from", 1, true), "past 300 nothing is said")
    -- Too low, at the cap, gear, a hidden level, a skill the game won't say, a kind only guessed.
    text, band = line({ level = 43 })
    t:eq(text, "Skinning: needs 215, you have 201", "too low")
    t:eq(band, "red", "in red")
    has(t, line({ level = 46, rank = 225 }), "your cap: train first")
    has(t, line({ rank = 225 }), "your cap: no points until you train")
    has(t, line({ rank = 300, max = 300 }), "as high as it goes")
    text = line({ level = 41, bonus = 10 })
    has(t, text, "needs 205, you have 201 +10 from gear: ", "the bonus gets you there")
    has(t, line({ level = -1 }), "its level is hidden, so it needs at least 240, you have 201")
    t:ok(not line({ level = -1, rank = 260, max = 300 }):find("point", 1, true), "no chance named for a hidden level")
    has(t, line({ level = false }), "isn't known")
    has(t, line({ rank = 0, max = 0, unsure = true }), "can't read your skill")
    has(t, line({ sure = false }), "Skinning, if it can be skinned: needs 185")
    t:eq(S.Line({ prof = "Skinning", level = 20 }), nil, "without the profession: nothing")
    -- The corpse's own word wins over the rule.
    has(t, line({ red = true }), "the game says your skill is too low")
    has(t, line({ level = 41, can = true }), "a point nearly every time", "the game says you can")
end)

ns:Register("test", "mob tooltip: your own skinning and the game's colours take over from the assumed steps", function(t)
    local S = ns.skinLog
    local rec = S.Rec({}, "Skinning")
    for i = 1, 9 do S.Note(rec, 14, i <= 5, 0) end
    has(t, line({ rec = rec }), "probably", "nine tries: too few")
    S.Note(rec, 18, false, 0)
    local text, band = line({ rec = rec })
    has(t, text, "you got a point 5 of 10 times around this skill; less often from about 210")
    t:eq(band, "yellow", "half: yellow")
    t:eq(S.Near(rec, 60), 0, "far from there: none of them count")
    -- The game's colours: yellow from 21 at the latest, orange up to 19.
    rec = S.Rec({}, "Skinning")
    S.NoteColor(rec, "yellow", 5)
    t:eq(S.Steps(rec).yellow, 25, "one colour alone may be how it always writes it: says nothing")
    rec = S.Rec({}, "Skinning")
    S.NoteColor(rec, "orange", 10); S.NoteColor(rec, "orange", 19); S.NoteColor(rec, "yellow", 21)
    t:ok(S.Told(rec, "orange", 3) and not S.Told(rec, "yellow", 30), "orange at 19 over: orange below it too; yellow at 21 says nothing of 30")
    local steps, known = S.Steps(rec)
    t:ok(steps.yellow == 21 and known.yellow == true, "yellow starts at 21, seen: " .. tostring(steps.yellow))
    t:ok(steps.green == 50 and not known.green, "green still assumed")
    text = line({ rec = rec })
    has(t, text, "201: a point nearly every time (orange); less often from 206, none from about 285")
    S.Note(rec, 110, true, 0)
    t:eq(S.Steps(rec).grey, 111, "a point at 110 over: none starts later")
    -- Done with less than the rule asks: the rule gives way.
    S.Note(rec, -5, true, 0)
    local _, red = line({ rank = 181, rec = rec })
    t:ok(red ~= "red", "4 short, once done with 5 short: not called too low")
    _, red = line({ rank = 170, rec = rec })
    t:eq(red, "red", "15 short: too low")
    t:eq(S.ColorOf(1, 0.5, 0.25), "orange", "orange"); t:eq(S.ColorOf(1, 1, 0), "yellow", "yellow")
    t:eq(S.ColorOf(0.25, 0.75, 0.25), "green", "green"); t:eq(S.ColorOf(0.5, 0.5, 0.5), "grey", "grey")
    t:eq(S.ColorOf(1, 0.13, 0.13), "red", "red"); t:eq(S.ColorOf(1, 1, 1), nil, "white says nothing")
    t:eq(S.ColorOf(1, 0.82, 0), nil, "nor gold"); t:eq(S.ColorOf(nil), nil, "nor nothing")
end)

ns:Register("test", "mob tooltip: a skinning is kept once, and not at your cap", function(t)
    local S, db = ns.skinLog, {}
    local cast = { prof = "Skinning", rank = 201, max = 225, need = 185, bonus = 0, done = true }
    t:ok(S.Settle(cast, 202, db), "a point")
    t:ok(not S.Settle(cast, 202, db), "the same one again: no")
    t:ok(S.Settle({ prof = "Skinning", rank = 201, max = 225, need = 185, bonus = 0, done = true }, 201, db), "none this time")
    t:ok(not S.Settle({ prof = "Skinning", rank = 225, max = 225, need = 185, done = true }, 225, db), "at the cap: not kept")
    t:ok(not S.Settle({ prof = "Skinning", rank = 201, max = 225, need = 185 }, 201, db), "a cast that didn't finish: not kept")
    t:ok(not S.Settle({ prof = "Skinning", rank = 201, max = 225, done = true }, 202, db), "a hidden level: not kept")
    local e = db.Skinning.d[16]
    t:ok(e[1] == 2 and e[2] == 1, "one point of two, 16 over")
end)

ns:Register("test", "mob tooltip: can it be skinned: the game's word, then its kind, never against what you found", function(t)
    local S = ns.skinLog
    local kinds = { { text = "Skinnable", prof = "Skinning" }, { text = "Requires Herbalism", prof = "Herbalism" } }
    local prof, sure = S.CanBe(nil, "Beast")
    t:ok(prof == "Skinning" and sure == false, "a beast: probably")
    t:eq(S.CanBe(nil, "Humanoid"), nil, "a humanoid: no")
    prof, sure = S.CanBe({ g = "Herbalism" }, "Elemental")
    t:ok(prof == "Herbalism" and sure, "the game named herbs on one: herbs")
    local db, entry, n = {}, { n = 1, items = {} }, 0
    local function see(lines, colors, over)
        n = n + 1
        local o = { kinds = kinds, emptied = true, alone = true, skill = function(p) if p == "Skinning" then return 201, 225, nil, 0 end end }
        for k, v in pairs(over or {}) do o[k] = v end
        return S.SeeCorpse({ guid = "test-" .. n, name = "Test Bird", level = 30, kind = "Beast" }, lines, colors, o, db, entry)
    end
    see({ "Test Bird", "Level 30 Beast" }, nil, { alone = false }); see({ "Test Bird" }, nil, { emptied = false })
    t:eq(entry.no, nil, "in a group, or not emptied: says nothing")
    for _ = 1, S.NO_AFTER do see({ "Test Bird", "Level 30 Beast" }) end
    t:eq(S.CanBe(entry, "Beast"), nil, "emptied three times with no line: not claimed")
    t:eq(see({ "Test Bird", "Skinnable" }, { nil, { 1, 1, 0 } }), "Skinning", "then one that says so")
    prof, sure = S.CanBe(entry, "Beast")
    t:ok(prof == "Skinning" and sure and entry.no == nil, "the game's word settles it")
    t:eq(db.Skinning.c.yellow[1], 51, "its colour is kept, 51 over")
    t:eq(#db.seen, 1, "one kind of mob: one line for the diagnostics")
    local kept = S.Keep({ "Test Bird", "Level 30 Beast", "Somebody: 3/8", "Skinnable" })
    t:eq(table.concat(kept, "|"), "Level 30 Beast|Skinnable", "never a group member's quest line")
    local out = table.concat(S.Lines(db, function(p) if p == "Skinning" then return 201, 225, nil, 0 end end), "\n")
    has(t, out, "Test Bird (level 30, needs 150 by the rule, you had 201 +0): \"Skinnable\", yellow", "the diagnostics")
end)

ns:Register("test", "mob tooltip: a corpse counts once, its skin apart, and a group's not at all", function(t)
    local DL = ns.dropLog
    local store, done, skins, skinning = {}, {}, {}, nil
    local function take(slots, over)
        local o = { at = 1, nameOf = function(g) return g ~= "chest" and "Test Raptor" or nil end, skinning = function() return skinning end,
                    alone = true, done = done, skins = skins }
        for k, v in pairs(over or {}) do o[k] = v end
        return DL.Take(store, DL.ByCorpse(slots), o)
    end
    local meat, grey = { id = 1, count = 2, q = 1, c = 7, from = { "a" } }, { id = 2, count = 1, q = 0, c = 15, from = { "a" } }
    local axe, paw = { id = 3, count = 1, q = 2, c = 2, from = { "a" } }, { id = 4, count = 3, q = 1, c = 12, from = { "a" } }
    t:eq(take({ meat, grey, axe, paw }), 1, "one corpse")
    t:eq(take({ meat, grey }), 0, "its window opened again: nothing")
    local e = store["Test Raptor"]
    t:ok(e.n == 1 and e.a == 1 and e.l[1] == 1 and e.junk == 1 and e.gear == 1, "what it had, once each")
    t:ok(e.items[4] == 3 and e.l[4] == nil, "a quest's item: in the quest count only")
    skinning = "Skinning"
    local _, s = take({ { id = 5, count = 1, q = 1, c = 7, from = { "a" } } })
    take({ { id = 5, count = 1, q = 1, c = 7, from = { "a" } } })
    t:ok(s == 1 and e.s == 1 and e.k[5] == 1 and e.a == 1 and e.l[5] == nil, "its skin: apart, and once")
    t:eq(e.g, "Skinning", "and it can be skinned")
    skinning = nil
    take({ { id = 1, count = 1, q = 1, c = 7, from = { "b" } } }, { alone = false })
    t:ok(e.n == 2 and e.a == 1, "in a group: the quest count only")
    -- An area loot: each corpse its own; a chest isn't a mob.
    t:eq(take({ { id = 1, count = 2, q = 1, c = 7, from = { "c", "d" } }, { id = 1, count = 1, q = 1, c = 7, from = { "chest" } } }), 2, "two corpses in one window")
    t:ok(e.a == 3 and e.l[1] == 3, "both had the meat")
    -- Kept small.
    for id = 101, 130 do DL.NoteAll(e, { [id] = { q = 1, c = 7 } }) end
    local n = 0
    for _ in pairs(e.l) do n = n + 1 end
    t:ok(n == DL.MAX_ITEMS and e.l[1] == 3, "at most " .. DL.MAX_ITEMS .. " items, the common ones stay: " .. n)
    local tally = DL.Tally({ X = { n = 40, items = {}, a = 12, l = { [1] = 3 } } }, 1, { "X" }, true)
    t:ok(tally.looted == 12 and tally.got == 3, "an item that isn't a quest's: from the corpses read whole")
end)

local NAMES, PRICES = { "Raptor Flesh", "Wool Cloth", "Elemental Earth", "Old Bone", "Fang", "Claw" }, { [2] = 30, [3] = 9000 }
local WORDS = { name = function(id) return NAMES[id] end, value = function(id) return PRICES[id] end, wanted = function(id) return id == 1 end }
ns:Register("test", "mob tooltip: what it dropped, best first, and nothing said of a few", function(t)
    local DL = ns.dropLog
    local e = { n = 100, items = {}, a = 100, l = { [1] = 22, [2] = 41, [3] = 2, [4] = 30, [5] = 9, [6] = 1 }, junk = 63, gear = 4, s = 23, k = { [2] = 20 }, g = "Skinning" }
    local lines = DL.TipLines(e, WORDS)
    t:eq(lines[1], "Dropped for you (100 looted): Raptor Flesh 22% (you need it), Elemental Earth 2%, Wool Cloth 41%, Old Bone 30%, Fang 9%, and 1 more, armor or weapons 4%, grey junk 63%", "one you need, then by what it brings, then the commonest")
    t:eq(lines[2], "Skinned by you (23): Wool Cloth 87%", "its skin apart")
    t:eq(DL.TipLines({ n = 4, items = {}, a = 4, l = {} }, WORDS)[1], "Dropped for you: too few to say yet (4 looted)", "four")
    has(t, DL.TipLines({ n = 32, items = {} }, WORDS)[1], "nothing counted yet", "looted before this was counted")
    t:eq(#DL.TipLines(nil, WORDS), 0, "never looted: nothing")
    t:eq(DL.Share(1, 400), "under 1%", "a rare one")
end)

ns:Register("test", "mob tooltip: only a mob's, only with Ctrl, in one order", function(t)
    local MT, UT = ns.mobTip, ns.unitTip
    local mob = { name = "Test Raptor", npcId = 1, level = 37, myLevel = 38, kind = "Beast" }
    local o = { entry = { n = 4, items = {}, a = 4, l = {}, g = "Skinning" }, skill = function() return 201, 225, nil, 0 end, name = WORDS.name }
    local lines = MT.Lines(mob, o)
    t:eq(#lines, 2, "skinning, then the loot")
    has(t, lines[1] and lines[1][1], "Skinning: needs 185, you have 201")
    for what, v in pairs({ player = true, owned = true, friend = true, kind = "Critter" }) do
        With(mob, what, v, function() t:eq(#MT.Lines(mob, o), 0, "no lines: " .. what) end)
    end
    With(mob, "npcId", nil, function() t:eq(#MT.Lines(mob, o), 0, "nor when the game hides who it is") end)
    t:eq(#MT.Lines(mob, { entry = o.entry, skill = function() end, name = WORDS.name }), 1, "without Skinning: the loot only")
    local w = MT.Collecting({ { item = 5 }, { loot = "Kodo Meat" } })
    t:ok(w[5] and w["kodo meat"], "what your route collects")
    -- The hook: parts in order, a Ctrl part only with Ctrl, one failing part doesn't stop the rest.
    local asked, shown = {}, 0
    local function part(key, ctrl, fn) return { key = key, def = { ctrl = ctrl, write = function() asked[#asked + 1] = key; return fn and fn() end } } end
    local parts = { part("a"), part("b", nil, function() error("no") end), part("c", true, function() return true end) }
    local tt = { GetUnit = function() return "x", "mouseover" end, Show = function() shown = shown + 1 end }
    UT.Fill(tt, false, parts)
    t:ok(table.concat(asked) == "ab" and shown == 0, "Ctrl up: the Ctrl part isn't even asked")
    asked = {}
    UT.Fill(tt, true, parts)
    t:ok(table.concat(asked) == "abc" and shown == 1, "Ctrl held: it is, and the tooltip sized once")
    local real, last = UT.Parts(), nil
    for _, p in ipairs(real) do
        t:ok(last == nil or (p.def.order or 50) >= last, "in order: " .. p.key)
        last = p.def.order or 50
    end
    t:ok(ns:Get("unitTipPart", "mob").ctrl == true, "Flow's own mob lines wait for Ctrl")
end)
