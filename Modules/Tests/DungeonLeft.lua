-- Self-tests for what a dungeon still has of yours (Nav/DungeonLeft.lua, DungeonPickups.lua, DungeonNotice.lua, and what
-- they changed in DungeonTracker.lua and Dungeons.lua; 26.52.120). They stand in for Flow's own functions only.

local _, ns = ...
local with = ns.tests.With

local SM = "Scarlet Monastery"
local function dungeonOf(id) return id ~= 5 and SM or nil end
-- The player's log on 27 December: two books, a quest over three wings, one finished.
local function log()
    return {
        { id = 5, title = "Elsewhere", objectives = { { text = "Wolf Meat: 0/8", type = "item" } } },
        { id = 1048, title = "Into The Scarlet Monastery", objectives = {
            { text = "High Inquisitor Whitemane slain: 0/1", type = "monster" },
            { text = "Herod slain: 0/1", type = "monster" },
            { text = "Houndmaster Loksey slain: 0/1", type = "monster" } } },
        { id = 1160, title = "Test of Lore", objectives = { { text = "Beginnings of the Undead Threat: 0/1", type = "item" } } },
        { id = 1049, title = "Compendium of the Fallen", objectives = { { text = "Compendium of the Fallen: 0/1", type = "item" } } },
        { id = 1113, title = "Hearts of Zeal", complete = true, objectives = { { text = "Heart of Zeal: 20/20", type = "item", finished = true } } },
    }
end
local NEEDS = {
    [1048] = { wings = { "Library", "Armory", "Cathedral" }, needs = {
        { i = 1, type = "monster", from = { { id = 3977, name = "High Inquisitor Whitemane", inside = true, wing = "Cathedral" } } },
        { i = 2, type = "monster", from = { { id = 3975, name = "Herod", inside = true, wing = "Armory" } } },
        { i = 3, type = "monster", from = { { id = 3974, name = "Houndmaster Loksey", inside = true, wing = "Library" } } } } },
    [1160] = { wings = { "Library" }, needs = { { i = 1, type = "item", what = "Beginnings of the Undead Threat", from = {} } } },
    [1049] = { wings = { "Library" }, needs = { { i = 1, type = "item", what = "Compendium of the Fallen", from = {} } } },
}
local function words(names) return #names == 1 and "the " .. names[1] or "the " .. table.concat(names, " and ") end
local function read(wing, held, l)
    return ns.dungeonLeft.Adjust(l or log(), { name = SM, wing = wing, dungeonOf = dungeonOf, wingWords = words,
        held = function(q) if held and held[q.id] and not q.complete then return { "bank" }, "bank" end return {}, nil end,
        needsOf = function(id) return NEEDS[id] end, where = function(id) return id == 1160 and "On a table" or nil end })
end
local function by(list, id) for _, q in ipairs(list) do if q.id == id then return q end end end

ns:Register("test", "dungeon left: what's left in this wing, the things that lie there first; the rest names its wings; in the bank is done", function(t)
    local DL, DT = ns.dungeonLeft, ns.dungeonTracker
    local l = read("Library", { [1049] = true })
    local left = DL.Left(l, SM, dungeonOf)
    t:eq(#left, 2, "the book and the wing's boss; not the finished one, the one in the bank, or the other wings' bosses")
    t:eq(left[1].quest, 1160, "what lies there comes first")
    t:ok(left[1].pick, "as a thing to pick up")
    t:eq(left[1].text, "pick up Beginnings of the Undead Threat (0/1)", "in words")
    t:eq(left[1].where, "On a table", "with where it is, when that's known")
    t:eq(left[2] and left[2].text, "0/1 Houndmaster Loksey slain", "a kill reads as the tracker has it")
    t:eq(DL.Rest(by(l, 1048)), "the Armory and Cathedral", "the rest of a quest over several wings is named")
    t:eq(DT.State(by(l, 1049)), "done", "its thing in the bank for the hand-in: finished, though the game counts 0/1 again")
    t:eq(by(l, 1049).had, "bank", "and marked so")
    local row = DT.QuestRow(by(l, 1049), SM, true)
    t:ok(row.text:find("Compendium of the Fallen: done, in your bank", 1, true) and table.concat(row.tip, "\n"):find("take it out before you hand it in", 1, true), "its row says where it is, and what to do: " .. row.text)
    t:eq(DT.State(by(l, 1113)), "done", "a finished quest has nothing left")
    t:ok(rawequal(by(l, 5), by(l, 5)) and by(l, 5).npcs == nil, "a quest of another place isn't touched")
    -- In the Armory, Herod dead: nothing left here for the quest, and it isn't done either.
    local a = log()
    a[2].objectives[2].finished = true
    local arm = read("Armory", { [1049] = true }, a)
    t:eq(#DL.Left(arm, SM, dungeonOf), 0, "the Armory has nothing of yours left: nothing is said there")
    t:eq(DT.State(by(arm, 1048)), "else", "the rest is elsewhere")
    t:eq(#DL.Left(read(nil, nil), SM, dungeonOf), 5, "a wing Flow can't tell: all of the dungeon's")
    -- No Questie: the log's words alone.
    local bare = DL.Left(DL.Adjust(log(), { name = SM, dungeonOf = dungeonOf }), SM, dungeonOf)
    t:eq(#bare, 5, "no quest data: every objective not done")
    t:eq(DL.Words({ text = "Beginnings: 0/1", type = "item" }), "0/1 Beginnings", "not called a pick-up without knowing")
end)

ns:Register("test", "dungeon left: a pick-up is told from a drop, and something done outside isn't left in here", function(t)
    local DL = ns.dungeonLeft
    t:ok(DL.ReadNeed({ type = "item", what = "Book", from = {} }, {}).pick, "an item nobody drops lies there")
    t:ok(DL.ReadNeed({ type = "item", what = "Tuber", from = { { name = "Tuber mound", inside = true } } }, {}).pick, "one in a thing on the ground too")
    t:eq(DL.ReadNeed({ type = "item", what = "Head", from = { { id = 9, name = "Doan", inside = true } } }, {}).pick, nil, "one a creature drops doesn't")
    t:eq(DL.ReadNeed({ type = "monster", from = { { id = 9, name = "Doan", inside = true } } }, {}).pick, nil, "a kill isn't one")
    local ring = DL.ReadNeed({ type = "item", what = "Ring", from = { { id = 9, name = "Nancy", zone = "Alterac Mountains" } } }, {})
    t:eq(ring.outside, "Alterac Mountains", "all of it outside: where")
    local many = DL.ReadNeed({ type = "item", what = "Heart", from = { { id = 1, name = "A", inside = true }, { id = 2, name = "B", inside = true }, { id = 3, name = "C", inside = true } } }, { "Library", "Armory" })
    t:eq(many.source, nil, "a long list of mobs isn't named")
    t:ok(many.wings.Library and many.wings.Armory, "no wing of their own: any wing the quest has something in")
    local m = DL.Match({ { i = 1, what = "Apple", from = {} }, { i = 2, what = "Pear", from = {} } }, { { text = "Pear: 0/1" }, { text = "Something else: 0/1" } })
    t:eq(m[1] and m[1].what, "Pear", "matched by name, whatever the order")
    t:eq(m[2], nil, "and nothing made up for the other")
end)

ns:Register("test", "dungeon left: the tracker marks what's left once the last boss is dead, and counts this wing's bosses only", function(t)
    local DT = ns.dungeonTracker
    local built = { bosses = {
        { name = "Interrogator Vishas", wing = "Graveyard", boss = { npcs = { 3983 } }, rows = {} },
        { name = "Houndmaster Loksey", wing = "Library", boss = { npcs = { 3974 } }, rows = {} },
        { name = "Arcanist Doan", wing = "Library", boss = { npcs = { 6487 } }, rows = {} } } }
    local function rows(over, killed)
        return (DT.Rows(SM, read("Library", { [1049] = true }), { dungeonOf = dungeonOf, built = built, wing = "Library", killed = killed, over = over }))
    end
    local function row(list, id) for _, r in ipairs(list) do if r.quest == id then return r end end end
    local before, after = rows(false, { [3974] = true }), rows(true, { [3974] = true, [6487] = true })
    t:ok(before[1].text:find("2 to do", 1, true), "two of your quests have something here: " .. before[1].text)
    t:ok(not row(before, 1160).text:find("Still here", 1, true), "while the run goes on, a row like the others")
    t:ok(row(after, 1160).text:find("Still here: Test of Lore", 1, true) and row(after, 1160).text:find(DT.LEFT, 1, true), "the last boss dead: it stands out, in words and a mark")
    t:ok(not row(after, 1113).text:find("Still here", 1, true), "a finished one doesn't")
    local last = {}
    for _, r in ipairs(before) do if r.kind == "boss" then last[1] = r.text end end
    for _, r in ipairs(after) do if r.kind == "boss" then last[2] = r.text end end
    t:ok(last[1] and last[1]:find("Arcanist Doan", 1, true) and last[1]:find("2 of 2", 1, true), "the next boss of this wing: " .. tostring(last[1]))
    t:ok(last[2] and last[2]:find("All 2 bosses beaten", 1, true), "all of this wing's: " .. tostring(last[2]))
    t:eq(DT.OfWing(built, "Nowhere"), built, "a wing the list doesn't have: the whole list")
    local l = log()
    l[2].objectives[3].finished = true
    local e = row((DT.Rows(SM, read("Library", {}, l), { dungeonOf = dungeonOf, over = true })), 1048)
    t:ok(e.text:find("the rest is in", 1, true) and e.text:find("Armory", 1, true), "a quest with its part here done names the other wings: " .. e.text)
end)

ns:Register("test", "dungeon left: when the run of a wing is over: its last boss, every boss, or every boss your quests ask for", function(t)
    local DL = ns.dungeonLeft
    local bosses = { { npcs = { 1 }, rare = true }, { npcs = { 2 } }, { npcs = { 3 } }, { npcs = { 4 } } }
    local function over(dead, needed, list) return DL.Over(list or bosses, function(b) return dead[b.npcs[1]] == true end, needed) end
    t:eq(over({}, {}), nil, "none dead: no")
    t:eq(over({ [2] = true }, {}), nil, "the first of three: no")
    t:eq(over({ [4] = true }, {}), "last", "the last one, others walked past")
    t:eq(over({ [2] = true, [3] = true, [4] = true }, {}), "all", "every one that's always there; a rare one isn't waited for")
    t:eq(over({ [2] = true }, { [2] = true }), "yours", "the only one your quests ask for")
    t:eq(over({ [2] = true }, { [2] = true, [3] = true }), nil, "one of two they ask for: no")
    t:eq(over({ [2] = true }, { [99] = true }), nil, "one that's in another wing doesn't count")
    t:eq(over({ [3] = true }, {}, { { npcs = { 2 }, place = 1 }, { npcs = { 3 }, place = 3 }, { npcs = { 4 }, place = 2 } }), "last", "the one you've always beaten last")
    t:eq(over({}, {}, {}), nil, "no boss list: no")
end)

ns:Register("test", "dungeon left: a visit is one wing of one copy; a death walk is the same one, a reset or another copy isn't", function(t)
    local DL = ns.dungeonLeft
    local visits = {}
    local v, new = DL.Step(visits, { name = SM, wing = "Library" }, 1000)
    t:ok(new, "walking in: a new visit")
    v.kills[1], v.closed = "Loksey", true
    v.out = 1100
    local same = DL.Step(visits, { name = SM, wing = "Library", copy = "189-7" }, 1300)
    t:ok(same == v and v.out == nil and v.closed, "back after a death: the same one, its closed reminder too")
    t:eq(v.copy, "189-7", "a creature tells the copy later")
    v.out = 1400
    local g = DL.Step(visits, { name = SM, wing = "Graveyard" }, 1500)
    t:ok(g ~= v and #g.kills == 0, "another wing: another visit")
    g.out = 9000
    t:eq(DL.Step(visits, { name = SM, wing = "Library", copy = "189-7" }, 99999), v, "the same copy hours later: still that run")
    v.out = 100000
    local again, fresh = DL.Step(visits, { name = SM, wing = "Library", copy = "189-8" }, 100010)
    t:ok(fresh and #again.kills == 0 and not again.closed, "another copy ten seconds later: a new run, with no boss beaten")
    again.out, again.reset = 100020, true
    t:ok(select(2, DL.Step(visits, { name = SM, wing = "Library" }, 100030)), "the game reset it: a new run")
    t:eq(#visits, DL.KEEP, "the last three are kept")
    local u = DL.Step({}, { name = SM }, 1)
    t:eq(DL.Step({ u }, { name = SM, wing = "Library" }, 2).wing, "Library", "a wing not known at first is filled in")
    t:ok(not DL.Same({ name = SM, wing = "Library", seen = 0, out = 0 }, { name = SM, wing = "Library" }, DL.OUT_GAP + 1), "long gone, no copy known: a new one")
    t:eq(DL.Copy("Creature-0-1465-189-43-4542-000012"), "189-43", "the copy is in a creature's number")
    t:eq(DL.Copy("Player-1465-0000AB"), nil, "never read from a player's")
    t:eq(DL.Copy(nil), nil, "hidden: not known")
    t:ok(DL.CanGoBack({ out = 10 }, 20) and not DL.CanGoBack({ out = 10, reset = true }, 20) and not DL.CanGoBack({ out = 10 }, 11 + DL.OUT_GAP), "back in: while the run is there")
    t:ok(DL.WasIn(796, "Library", 50, { { key = 796, wing = "Library", out = 60 } }), "in that wing since")
    t:ok(not DL.WasIn(796, "Armory", 50, { { key = 796, wing = "Library", out = 60 } }), "not in the other")
    t:ok(DL.WasIn(796, "Armory", 50, {}), "no visit kept: as if you were")
end)

ns:Register("test", "dungeon left: ways out by cast, the group breaking up, and what holds the reminder back", function(t)
    local DL = ns.dungeonLeft
    local names = { [8690] = "Ruhestein", [556] = "Astral Recall" }
    local function nameOf(id) return names[id] end
    t:ok(DL.IsWayOut(8690, "Ruhestein", nameOf, {}), "the hearthstone, by its number")
    t:ok(DL.IsWayOut(777, "Ruhestein", nameOf, {}), "another number, the same name in your language")
    t:ok(DL.IsWayOut(1, "Teleport: Moonglade", nameOf, { ["Teleport: Moonglade"] = true }), "a teleport Flow knows")
    t:ok(not DL.IsWayOut(2, "Healing Touch", nameOf, {}), "a heal isn't")
    t:ok(not DL.IsWayOut(2, nil, nameOf, {}), "nor a cast the game doesn't name")
    t:ok(DL.GroupGoing(5, 2) and DL.GroupGoing(5, 0) and not DL.GroupGoing(5, 3) and not DL.GroupGoing(5, 4), "two or fewer of five left: breaking up; one gone isn't")
    t:ok(not DL.GroupGoing(0, 0) and not DL.GroupGoing(1, 1), "alone: no group to break up")
    t:ok(DL.MayShow({ on = true, left = 1 }), "something left: shown")
    t:ok(not DL.MayShow({ on = true, left = 0 }), "nothing left: never")
    t:ok(not DL.MayShow({ on = false, left = 1 }), "its setting off: no")
    t:ok(not DL.MayShow({ on = true, left = 1, closed = true }), "closed this visit: no")
    local ok, why = DL.MayShow({ on = true, left = 1, fight = true })
    t:ok(not ok and why:find("^in a fight"), "in a fight: it waits")
    local v = {}
    DL.Note(v, 1, "a"); DL.Note(v, 5, "a"); DL.Note(v, 6, "b")
    t:ok(#v.notes == 2 and v.notes[1].at == 5, "the same note again moves its time only")
end)

ns:Register("test", "dungeon left: going in says what's here once, things that lie there first", function(t)
    local DL = ns.dungeonLeft
    local left = DL.Left(read("Library", { [1049] = true }), SM, dungeonOf)
    local lines = DL.EnterLines("the Library", left)
    t:eq(lines[1], "in the Library, yours to do:", "the wing")
    t:ok(lines[2]:find("Don't miss", 1, true) and lines[2]:find("Beginnings of the Undead Threat", 1, true) and lines[2]:find("On a table", 1, true), "the book, called out: " .. lines[2])
    t:eq(#lines, 3, "a line for each thing")
    t:eq(#DL.EnterLines("the Library", {}), 0, "nothing of yours: nothing said")
    local cut = DL.EnterLines("the Library", { left[1], left[1], left[1] }, 2)
    t:ok(cut[4]:find("1 more", 1, true) and #cut == 4, "a long list is cut")
end)

-- Runs fn with a visit of its own and Flow's readers stood in for; everything is put back.
local function visiting(state, fn)
    local DL, DN = ns.dungeonLeft, ns.dungeonNotice
    local cur, pending, check = DL.cur, DL.pending, DL.check
    DL.cur, DL.pending, DL.check = { name = SM, key = 796, wing = "Library", start = 1, seen = 1, kills = {}, npcs = {}, notes = {} }, nil, nil
    local ok, err = pcall(with, DL, "On", function() return state.on ~= false end, function()
        with(DL, "LeftIn", function() return state.left, {} end, function()
            with(ns, "InFight", function() return state.fight == true end, function() fn(DL, DN, DL.cur) end)
        end)
    end)
    DN.Hide()
    DL.cur, DL.pending, DL.check = cur, pending, check
    pcall(DL.Refresh)
    if not ok then error(err, 0) end
end
local function shown() local f = ns.dungeonNotice._Frame() return f ~= nil and f:IsShown() and true or false end
local ONE = { { quest = 1160, title = "Test of Lore", text = "pick up Beginnings of the Undead Threat (0/1)", where = "On a table", pick = true } }

ns:Register("test", "dungeon left: the reminder comes at each moment, waits for a fight's end, goes when it's done and says to go back in", function(t)
    for _, why in ipairs({ "last", "all", "yours", "cast", "summon", "group", "going", "boot" }) do
        visiting({ left = ONE }, function(DL)
            t:ok(DL.Moment(why) and shown(), "shown when " .. DL.MOMENTS[why])
        end)
    end
    local s = { left = ONE, fight = true }
    visiting(s, function(DL, DN, v)
        t:ok(not DL.Moment("last") and not shown(), "never over a fight")
        t:eq(DL.pending, "last", "kept for its end")
        s.fight = false
        t:ok(DL.Moment(DL.pending) and shown(), "then shown")
        s.fight = true
        DL.Refresh()
        t:ok(not shown() and v.open, "a fight begins: out of the way")
        s.fight = false
        DL.Refresh()
        t:ok(shown(), "and back after it")
        v.out = time()
        DL.Moment("out")
        t:ok(shown() and tostring(DN._Frame().title:GetText()):find("go back in", 1, true) ~= nil, "out: it says to go back in: " .. tostring(DN._Frame().title:GetText()))
        v.out = time() - DL.OUT_SECS - 5
        DL.Refresh()
        t:ok(not shown(), "out for a while: gone, the route has it")
        t:ok(DL.Moment("asked") and shown(), "asked for later: shown again")
    end)
    s = { left = ONE }
    visiting(s, function(DL, _, v)
        DL.Moment("last")
        s.left = {}
        DL.Refresh()
        t:ok(not shown() and not v.open, "the book picked up: gone by itself")
        t:ok(not DL.Moment("cast") and not shown(), "nothing left: the hearthstone brings up nothing")
    end)
    visiting({ left = ONE, on = false }, function(DL, _, v)
        t:ok(not DL.Moment("last") and not shown(), "the setting off: never")
        t:ok(v.notes[1].what:find("setting is off", 1, true) ~= nil, "and the diagnostics say why: " .. v.notes[1].what)
    end)
end)

ns:Register("test", "click: Flow Dungeon Reminder closes by Got it and by the X, for the whole visit; the map button runs", function(t)
    for _, name in ipairs({ "ok", "close" }) do
        visiting({ left = ONE }, function(DL, DN, v)
            DL.Moment("last")
            local f = DN._Frame()
            t:ok(shown(), "up")
            t:ok(tostring(f.title:GetText()):find("Before you leave the Library", 1, true) ~= nil, "headed by the wing: " .. tostring(f.title:GetText()))
            t:ok(tostring(f.text:GetText()):find("Test of Lore", 1, true) and tostring(f.text:GetText()):find("On a table", 1, true), "the quest and where")
            t:runs("the click runs", f[name]:GetScript("OnClick"), f[name], "LeftButton")
            t:ok(not shown() and v.closed, "closed")
            t:ok(not DL.Moment("cast") and not shown(), "the hearthstone doesn't bring it back this visit")
            t:ok(DL.Moment("asked") and shown(), "/flow dungeonleft does")
        end)
    end
    visiting({ left = ONE }, function(DL, DN)
        DL.Moment("last")
        local opened
        with(ns.dungeonTracker, "OpenMap", function(name, quest) opened = tostring(name) .. ":" .. tostring(quest) end, function()
            t:runs("the map button", DN._Frame().map:GetScript("OnClick"), DN._Frame().map, "LeftButton")
        end)
        t:eq(opened, SM .. ":1160", "opens Flow Dungeon Map on the first of them")
        local escape
        for _, n in ipairs(UISpecialFrames) do if n == "FlowDungeonReminder" then escape = true end end
        t:ok(not escape, "Escape pressed for something else doesn't close it for the visit")
    end)
    local _, lines = ns.dungeonNotice.Text("the Library", { ONE[1], ONE[1], ONE[1], ONE[1], ONE[1], ONE[1], ONE[1], ONE[1] })
    t:ok(#lines == ns.dungeonNotice.MAX + 1 and lines[#lines]:find("2 more", 1, true), "a long list is cut")
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == "Say what's left before you leave a dungeon" then def = d end end
    t:ok(def and def.group == "group" and def.topic == "party" and def.window == "tracker", "its tick is with the dungeon ones")
    local was = ns.db.tracker.dungeonLeft
    if def then
        def.set(false); t:ok(not ns.dungeonLeft.On(), "unticked: off")
        def.set(true); t:eq(ns.db.tracker.dungeonLeft, nil, "ticked: as at first, on")
    end
    ns.db.tracker.dungeonLeft = was
end)

ns:Register("test", "dungeon left: the same boss beaten again is another run, and a boss dead asks whether it's over", function(t)
    visiting({ left = ONE, fight = true }, function(DL, _, v)
        local keep = DL.Store().visits
        DL.Store().visits = { v }
        local ok, err = pcall(with, DL, "Inside", function() return SM, 796 end, function()
            DL.Killed(nil, "Arcanist Doan")
            DL.Killed(6487)
            t:ok(DL.cur == v and v.npcs[6487] and #v.kills == 1 and v.last == 6487, "the game's word and the corpse: one boss")
            t:ok(DL.check, "asked after the fight")
            DL.Killed(nil, "Arcanist Doan")
            t:ok(DL.cur ~= v and #DL.cur.kills == 1 and next(DL.cur.npcs) == nil, "beaten again: a new run")
        end)
        DL.Store().visits = keep
        t:ok(ok, tostring(err))
    end)
end)

ns:Register("test", "dungeon pickups: a thing picked up is told from a kill's drop, kept by the game's name for the place, and shared", function(t)
    local DP = ns.dungeonPickups
    t:eq(DP.Count({ text = "Book: 1/3" }), 1, "the count")
    t:eq(DP.Count({ text = "Free him", finished = true }), 1, "no count: done is one")
    local yes, name = DP.Judge({ type = "item", now = 10, loot = { kind = "GameObject", t = 9 }, opened = { name = "Old Book", t = 8 }, kill = 8 })
    t:ok(yes and name == "Old Book", "out of a thing: picked up, by its name")
    t:ok(not DP.Judge({ type = "item", now = 10, loot = { kind = "Creature", t = 9 } }), "off a creature: a drop")
    t:ok(not DP.Judge({ type = "monster", now = 10 }), "a kill count: no")
    t:ok(not DP.Judge({ type = "item", now = 10, kill = 7 }), "nothing seen and a kill just before: a drop")
    t:ok(not DP.Judge({ type = "item", now = 10, fight = true }), "in a fight: not sure, so not learned")
    t:ok((DP.Judge({ type = "item", now = 10, kill = 1, loot = { kind = "Creature", t = 2 } })), "with no kill behind it: picked up")
    local store = {}
    t:ok(DP.Note(store, 1160, 1, "Gallery of Treasures", 3974, "Old Book"), "a new place")
    t:ok(not DP.Note(store, 1160, 1, "Gallery of Treasures"), "known: counted")
    t:eq(store[1160][1][1].n, 2, "twice")
    t:ok(not DP.Note(store, 1160, 1, "bad|name"), "a name that would break the list isn't kept")
    t:ok(not DP.Note(store, 1160, 1, nil), "no name, nothing kept")
    local lines = DP.ShareLines(store)
    t:eq(table.concat(lines, "\n"), "I|1160|1|Gallery of Treasures|3974|Old Book", "the shared line: the place, the boss, the thing, nothing about you")
    local into = DP.SharedInto({}, { pickups = { [1160] = { [1] = { { area = "Gallery of Treasures", after = 3974 } } } } })
    t:eq(into.pickups[1160][1][1].area, "Gallery of Treasures", "and read back from what came with Flow")
    t:eq(#ns.facts.ShareLines({ pickups = store }), 1, "it goes with the other facts")
    local rec = ns.share.FactRecords(lines)[1]
    t:ok(type(rec) == "string" and rec:find("pickup", 1, true) and rec:find("1160", 1, true), "and as a record: " .. tostring(rec))
end)

ns:Register("test", "dungeon pickups: a guide's words are said to be a guide's until the place is confirmed", function(t)
    local DP = ns.dungeonPickups
    local hint = DP.HINTS[1160][1]
    local s, how = DP.Words(nil, hint)
    t:ok(how == "guide" and s:find("^Guides say: ") and s:find("not checked", 1, true), "not checked: said so: " .. s)
    s, how = DP.Words({ { area = "Gallery of Treasures" } }, hint)
    t:ok(how == "both" and not s:find("Guides", 1, true) and s:find("Gallery of Treasures", 1, true), "picked up there: confirmed")
    s, how = DP.Words({ { area = "Athenaeum", after = 6487 } }, hint, function() return "Arcanist Doan" end)
    t:ok(how == "learned" and not s:find("side room", 1, true) and s:find("Athenaeum, after Arcanist Doan", 1, true), "picked up elsewhere: that wins: " .. s)
    s = DP.Words({ { area = "Athenaeum" } }, DP.HINTS[1049][1])
    t:ok(s:find("Athenaeum", 1, true) and s:find("not checked", 1, true), "a hint that names no place stays a guide's word")
    s = DP.Words(nil, DP.HINTS[1049][1])
    t:ok(s:find("^The blue book on the bottom left shelf") and s:find("reddish", 1, true) and s:find("Guides say: it's the bookcase", 1, true), "what a player found is said as it is, the rest as a guide's: " .. s)
    t:eq(DP.Words(nil, nil), nil, "neither: nothing made up")
    local n = 0
    for _ in pairs(DP.HINTS) do n = n + 1 end
    t:eq(n, 2, "two hints only: more are the maintainer's call")
end)

ns:Register("test", "dungeon left: a run with something of yours left stays on the route, the other wings and dungeons too", function(t)
    local D, DL = ns.dungeons, ns.dungeonLeft
    t:ok(D.QuestsLeft({ ready = { 1, 2 } }, { [1] = true }), "one of two not finished")
    t:ok(not D.QuestsLeft({ ready = { 1 } }, { [1] = true }), "all finished")
    local rec = { key = "796:Library", dungeon = 796, name = "Library", also = {
        ["796:Graveyard"] = { dungeon = 796, name = "Graveyard" }, ["796:Armory"] = { dungeon = 796, name = "Armory" }, ["491:"] = { dungeon = 491, name = "Razorfen Kraul" } } }
    local out = D.AfterRun(rec, 796, function(k) return k end, function(k) return k == "796:Graveyard" end)
    t:eq(table.concat(D.KeysOf(out), ","), "796:Library,491:,796:Armory", "only the wing that's over goes")
    t:eq(#D.KeysOf(D.AfterRun(rec, 796, function(k) return k end, function() return true end)), 1, "all of them over: the other dungeon's stays")
    t:eq(D.AfterRun({}, 796, function() end, function() return true end).key, nil, "no run: none")
    local keep = DL.Store().visits
    DL.Store().visits = { { name = SM, key = 796, wing = "Library", out = time(), notes = {} } }
    local ok, err = pcall(with, DL, "LeftIn", function() return ONE end, function()
        local lines = DL.RouteLines(796, "Library")
        t:ok(lines[1] and lines[1]:find("Still in there: Test of Lore: pick up", 1, true), "the step says what's left: " .. tostring(lines[1]))
        t:ok(lines[2] and lines[2]:find("Go back in", 1, true), "and to go back in")
        t:eq(#DL.RouteLines(796, "Armory"), 0, "a wing you weren't in: nothing")
        t:runs("the diagnostics", DL.Lines)
    end)
    DL.Store().visits = keep
    t:ok(ok, tostring(err))
end)
