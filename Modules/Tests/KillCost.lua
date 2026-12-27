-- Self-tests for how long a drop takes from each mob (Modules/Fight/KillCost.lua, 26.52.92).
-- "tracking how long it takes us to get drop items from the different mobs is different than the drop percentage"
-- Same harness as Modules/Tests.lua. Everything goes into tables of the test's own; only Flow's functions are stood in for.

local _, ns = ...
local With = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
-- A window run through: { { seconds after the fight, what } }. -> w, still open
local function run(steps, moving)
    local K = ns.killCost
    local w, open = K.Open(100, moving), true
    for _, s in ipairs(steps) do open = K.Step(w, 100 + s[1], s[2]) end
    return w, open
end

ns:Register("test", "kill cost: the time after a fight: looting and healing are the mob's, the walk and idling aren't", function(t)
    local w = run({ { 1, "move" }, { 3, "stop" }, { 4, "loot" }, { 6, "move" }, { 16 } })
    t:near(w.rest, 6, 0.01, "two seconds to its corpse, and the looting: its own")
    t:near(w.walk, 10, 0.01, "the walk to the next one: apart")
    w = run({ { 1, "food" }, { 2, "food" }, { 29, "move" }, { 40 } })
    t:near(w.rest, 29, 0.01, "eating and drinking until you get up")
    w = run({ { 2, "act" }, { 5, "act" }, { 6, "act" }, { 7, "move" }, { 9 } })
    t:near(w.rest, 7, 0.01, "healing up")
    w = run({ { 1, "channel" }, { 9, "move" } })
    t:near(w.rest, 9, 0.01, "a bandage")
    w = run({ { 45, "move" } })
    t:ok(w.rest == ns.killCost.CAP.stop and w.idle == 39, "standing about: a few seconds, no more")
    w = run({ { 2, "move" }, { 10, "stop" }, { 11, "other" }, { 14, "move" }, { 20 } })
    t:near(w.rest, 3, 0.01, "a herb on the way isn't the mob's")
    local _, open = run({ { 1, "loot" }, { 200, "move" } })
    t:ok(not open, "minutes with nothing: you were away")
    _, open = run({ { 1, "move" }, { 90, "stop" } })
    t:ok(not open, "a long way on foot: off to something else")
    w = run({ { 20, "stop" }, { 21, "loot" }, { 22 } }, true)
    t:near(w.walk, 20, 0.01, "a loot window long after isn't this one's corpse")
end)

ns:Register("test", "kill cost: what a cast after a fight is", function(t)
    local K = ns.killCost
    t:eq(K.CastKind("Drink"), "food", "a drink")
    t:eq(K.CastKind("Rejuvenation", true), "act", "a heal")
    t:eq(K.CastKind("Skinning"), "act", "skinning is the mob's")
    t:eq(K.CastKind("Mining", nil, nil, true), "other", "a vein isn't")
    t:eq(K.CastKind("Fireball", false, true, true), "aim", "a cast at the next one")
    t:eq(K.CastKind("Healing Touch", true, true, true), "act", "a heal with an enemy targeted")
end)

ns:Register("test", "kill cost: which fights count, and how many died", function(t)
    local K = ns.killCost
    local function judge(over)
        local f = { alone = true, seen = { a = { name = "Test Strider", level = 30, dead = true } }, xp = {} }
        for k, v in pairs(over or {}) do f[k] = v end
        return K.Judge(f)
    end
    local why, name, level, n = judge()
    t:ok(why == nil and name == "Test Strider" and level == 30 and n == 1, "one, dead")
    t:eq(judge({ alone = false }), "in a group", "a group")
    t:eq(judge({ player = true }), "a player", "a player")
    t:eq(judge({ town = true }), "in a town or an instance", "a town")
    t:eq(judge({ tapped = true }), "someone else's", "hit first by someone else")
    t:eq(judge({ seen = {} }), "no mob seen", "nothing seen")
    local alive = { a = { name = "Test Strider", level = 30 } }
    t:eq(judge({ seen = alive }), "not seen to die", "no sign that it died")
    why, _, _, n = judge({ seen = alive, xp = { ["Test Strider"] = 1 } })
    t:ok(why == nil and n == 1, "its experience line says so")
    t:eq(judge({ seen = { a = { name = "A", dead = true }, b = { name = "B", dead = true } } }), "more than one kind", "two kinds")
    t:eq(judge({ xp = { Other = 1 } }), "more than one kind", "another kind's experience line")
    local two = { a = { name = "A", level = 30, dead = true }, b = { name = "A", level = 31 } }
    t:eq(judge({ seen = two }), "not all seen to die", "one of two")
    why, _, level, n = judge({ seen = two, xp = { A = 2 } })
    t:ok(why == nil and n == 2 and level == 31, "two of a kind")
    why, name = judge({ died = true, seen = alive })
    t:ok(why == "you died" and name == "Test Strider", "you died: whose it was is known")
end)

ns:Register("test", "kill cost: the sums: shared by a pull, faded by levels, capped, trimmed", function(t)
    local K, s = ns.killCost, {}
    K.Add(s, { name = "A", level = 30, my = 38, t = 1, kills = 1, fight = 14, rest = 6 })
    K.Add(s, { name = "A", level = 31, my = 38, t = 2, kills = 2, fight = 32 })
    K.Add(s, { name = "A", my = 38, t = 2, walk = 12 })
    local a = K.Of(s, "A", 38)
    t:ok(a.n == 3 and a.rn == 1 and a.lo == 30 and a.hi == 31, "three kills, one with its time afterwards")
    t:near(a.fight, 46 / 3, 0.01, "two at once share the time")
    t:ok(a.rest == 6 and a.walk == 12, "afterwards and the walk, apart")
    t:near(K.Of(s, "A", 39).n, 3 * K.AGE, 0.001, "a level on: counts for less")
    t:near(K.Of(s, "A", 39).fight, 46 / 3, 0.01, "the same average")
    t:eq(K.Of(s, "A", 42), nil, "four levels on: nothing")
    K.Add(s, { name = "A", level = 30, my = 39, t = 3, kills = 1, fight = 10 })
    t:near(K.Of(s, "A", 39).n, 3 * K.AGE + 1, 0.001, "a new one counts whole")
    K.Add(s, { name = "A", my = 39, t = 4, died = true })
    t:ok(K.Of(s, "A", 39).d == 1 and K.Of(s, "A", 39).n < 3, "a death is counted by itself")
    for i = 1, 100 do K.Add(s, { name = "B", level = 30, my = 39, t = 10 + i, kills = 1, fight = 20, rest = 5 }) end
    t:near(K.Of(s, "B", 39).n, K.KEEP, 0.001, "never more than so many")
    t:near(K.Of(s, "B", 39).fight, 20, 0.001, "and still their average")
    t:near(K.Overall(s, 39), 5, 0.1, "afterwards over all of them")
    t:eq(K.Overall({}, 39), nil, "too few: not said")
    K.Add(s, { name = "C", level = 30, my = 39, t = 0, kills = 1, fight = 20 })
    t:ok(K.Trim(s, 2) == 1 and s.C == nil and s.A and s.B, "the one not fought for longest goes")
end)

ns:Register("test", "kill cost: starts from the fights already kept, the fight alone", function(t)
    local K, s = ns.killCost, {}
    local fights = {
        { t = 1, killed = true, targetLevel = 31, targetName = "A", level = 38, duration = 12 },
        { t = 2, kills = 2, targetLevel = 30, targetName = "A", level = 38, duration = 32 },
        { t = 3, targetLevel = 30, targetName = "A", level = 38, duration = 90 },   -- (not seen to die)
    }
    t:eq(K.Seed(s, fights), 2, "the two that count")
    local a = K.Of(s, "A", 38)
    t:ok(a.n == 3 and a.rest == nil, "three kills, nothing of the time afterwards")
    t:near(a.fight, 44 / 3, 0.01, "their average")
    t:eq(K.Seed(s, fights), 0, "once only")
    local by = ns.fightSpeed.ByMob(fights, 38)
    t:ok(#by == 1 and by[1].n == 2 and by[1].secs == 14, "a pull of two there too: 12 and 16")
end)

ns:Register("test", "kill cost: the chance moves from the quest data's to your own as you loot", function(t)
    local K = ns.killCost
    t:near(K.Chance(20), 0.2, 0.0001, "nothing looted: the data's")
    local last = 0.2
    for _, n in ipairs({ 1, 5, 20, 100, 1000 }) do
        local c = K.Chance(20, { looted = n, got = n * 0.5 })
        t:ok(c > last and c < 0.5, "never a jump: " .. n .. " looted, " .. c)
        last = c
    end
    t:near(K.Chance(20, { looted = 20, got = 10 }), 0.35, 0.0001, "as many corpses as the data counts for: half way")
    t:ok(K.Chance(20, { looted = 60, got = 0 }) == 0.05, "sixty with none: far less likely")
    t:eq(K.Chance(nil, { looted = 3, got = 2 }), nil, "2 of 3 and no data: too few to say")
    t:near(K.Chance(nil, { looted = 10, got = 3 }), 0.3, 0.0001, "3 of 10 and no data: your own")
    t:eq(K.Chance(nil, { looted = 10, got = 0 }), nil, "none of 10 and no data: not known")
    t:eq(K.Chance(nil), nil, "nothing at all")
end)

ns:Register("test", "kill cost: only the corpses that could have had a quest's item count", function(t)
    local DL, store = ns.dropLog, {}
    store.A = { n = 12, items = {} }
    store.B = { n = 12, items = { [7] = 4 } }
    local need = true
    local o = { at = 1, nameOf = function(g) return g:sub(1, 1) end, skinning = function() end, done = {}, skins = {},
        needs = function() return need and { 7 } or {} end }
    local function loot(guid, n) DL.Take(store, { [guid] = n and { [7] = { n = n, c = 12 } } or {} }, o) end
    loot("A1", 1); loot("A2"); loot("B1", 1)
    need = false
    loot("A3"); loot("B2")
    local a, b = DL.Tally(store, 7, { "A" }), DL.Tally(store, 7, { "B" })
    t:ok(a.looted == 2 and a.got == 1, "the 12 before the quest and the one after it don't: " .. a.got .. " of " .. a.looted)
    t:ok(b.looted == 13 and b.got == 5, "where it had dropped before, that count goes on")
    t:ok(store.A.n == 15 and store.A.items[7] == 1, "the whole count is as it was")
end)

ns:Register("test", "kill cost: a mob never fought is guessed from the ones near its level", function(t)
    local K = ns.killCost
    local gaps = { { gap = -8, n = 6, secs = 13 }, { gap = -4, n = 8, secs = 21 }, { gap = -3, n = 4, secs = 24 } }
    local g = K.Guess(gaps, -3)
    t:ok(g > 21 and g < 24, "between them, nearer its own: " .. g)
    t:eq(K.Guess(gaps, 5), nil, "none near: no guess")
    local k = K.Kill(nil, g, 6)
    t:ok(k.about and k.n == 0 and k.secs == g + 6, "with the usual time afterwards")
    t:eq(K.Kill(nil, nil, 6), nil, "nothing to guess from")
    k = K.Kill({ n = 5, fight = 14, rn = 1, rest = 40, wn = 0 }, 99, 7)
    t:near(k.secs, 14 + (40 + 14) / 3, 0.01, "one long meal is weighed with your usual")
    t:ok(K.Kill({ n = 5, fight = 14, rn = 1, rest = 40 }, nil, nil).alone, "too few known of any: the fight alone, for all of them")
end)

local function kill(secs, n, walk) return { secs = secs, n = n, walk = walk } end
local function rank(rows)
    local drop, by, tally = {}, {}, {}
    for _, r in ipairs(rows) do
        drop[#drop + 1] = { name = r[1], min = r[2], max = r[3], rate = r[4] }
        by[r[1]], tally[r[1]] = r[5], r[6]
    end
    return ns.killCost.Rank(drop, { kill = function(m) return by[m.name] end, tally = function(name) return tally[name] end })
end
ns:Register("test", "kill cost: quickest first, and a fastest only when the numbers tell", function(t)
    local K = ns.killCost
    local list = rank({ { "Slow", 33, 34, 50, kill(60, 20) }, { "Unknown", 30, 30, nil, kill(10, 20) }, { "Quick", 30, 31, 30, kill(14, 20) } })
    t:ok(list[1].name == "Quick" and list[2].name == "Slow" and list[3].name == "Unknown", "by the time a drop, not the chance; not known last")
    t:near(list[1].each, 14 / 0.3, 0.01, "a kill's time over the chance")
    t:eq((K.Verdict(list)), "win", "47 s against 2 min, twenty kills each")
    t:eq((K.Verdict(rank({ { "Slow", 33, 34, 50, kill(60, 20) }, { "Quick", 30, 31, 30, kill(14, 2) } }))), "few", "two kills aren't enough")
    t:eq((K.Verdict(rank({ { "A", 33, 34, 50, kill(20, 4) }, { "B", 30, 31, 50, kill(14, 4) } }))), "few", "a third quicker over four kills: too little")
    t:eq((K.Verdict(rank({ { "A", 33, 34, 80, kill(20, 30, nil), { looted = 200, got = 160 } }, { "B", 30, 31, 80, kill(19, 30), { looted = 200, got = 160 } } }))), "same", "no real difference")
    t:eq((K.Verdict(rank({ { "A", 33, 34, 50, kill(60, 20, 10) }, { "B", 30, 31, 50, kill(20, 20, 60) } }))), "few", "quicker, but a long walk to each: not called fastest")
    t:eq((K.Verdict(rank({ { "A", 33, 34, 50, { secs = 60, n = 0, about = true } }, { "B", 30, 31, 50, { secs = 10, n = 0, about = true } } }))), nil, "neither fought: nothing to say")
    t:eq((K.Verdict(rank({ { "A", 33, 34, 50, kill(60, 20) } }))), nil, "one mob: nothing to compare")
    list = rank({ { "Twin", 30, 30, 20, kill(10, 5) }, { "Twin", 32, 33, 40, kill(10, 5) } })
    t:ok(#list == 1 and list[1].min == 30 and list[1].max == 33 and list[1].rate == 30, "one name twice in the data: one line")
end)

ns:Register("test", "kill cost: the lines under Ctrl", function(t)
    local DT = ns.dropTip
    local lines = DT.ListLines(rank({ { "Highland Strider", 30, 31, 40, kill(14, 20), { looted = 20, got = 8 } }, { "Highland Thrasher", 33, 34, 20, kill(24, 20) },
        { "Highland Fleshstalker", 36, 37, 20, { secs = 31, n = 0, about = true } } }))
    t:eq(lines[1], "  Dropped by, quickest first:", "the heading")
    t:eq(lines[2], "    Highland Strider (30-31): 40%, your 8 of 20, 14 s a kill, about 35 s each (fastest for you, best chance, lowest level)", "the fastest, beside the other marks")
    t:eq(lines[3], "    Highland Thrasher (33-34): 20%, 24 s a kill, about 2 min each", "the second")
    t:eq(lines[4], "    Highland Fleshstalker (36-37): 20%, about 31 s a kill (guessed from its level), about 2.5 min each", "a guess says so")
    t:eq(#lines, 4, "nothing under it")
    lines = DT.ListLines(rank({ { "A", 30, 30, 40, { secs = 14, n = 3, alone = true } }, { "B", 30, 30, 40, { secs = 17, n = 3, alone = true } } }))
    local text = table.concat(lines, "|")
    has(t, text, "Which is fastest: too few kills to tell yet")
    has(t, text, "(the fights alone so far")
    t:ok(not text:find("lowest level", 1, true) and not text:find("best chance", 1, true) and not text:find("fastest for you", 1, true), "the same level and chance: no marks")
    lines = DT.DropperLines({ { name = "A", min = 30, rate = 20 }, { name = "B", min = 31, rate = 30 } })
    t:ok(lines[1]:find("best chance first", 1, true) and lines[2]:find("B (31): 30%", 1, true) and not table.concat(lines):find("a kill", 1, true), "in a fight: no times")
    -- A profession's: only with something known, and only on its own mobs.
    local goals = { { { key = "farm:1", farm = { 1 }, npcs = { "A", "B" }, loot = "Raptor Flesh", prof = "Cooking", have = 2, need = 9 } } }
    local known = rank({ { "A", 30, 30, nil, kill(14, 5), { looted = 10, got = 5 } }, { "B" } })
    local rows = DT.FarmRows(goals, "A", function() return known end)
    t:eq(rows[1], "Flow: Raptor Flesh (Cooking, 2/9)", "what and for which")
    has(t, rows[3], "A (30): 50%, your 5 of 10, 14 s a kill, about 30 s each (best chance)")
    t:eq(#DT.FarmRows(goals, "C", function() return known end), 0, "not a mob of its")
    t:eq(#DT.FarmRows(goals, "A", function() return rank({ { "A" } }) end), 0, "nothing known: nothing")
end)

ns:Register("test", "kill cost: the step says which mob and how long, only when it's clear, never in a fight", function(t)
    local K, N = ns.killCost, ns.nav
    local list = rank({ { "Highland Strider", 30, 31, 40, kill(20, 20) }, { "Highland Thrasher", 33, 34, 30, kill(30, 20) } })
    t:eq(K.StepLine(list, 7), "7 to go: about 6 min from Highland Striders, about 12 min from Highland Thrashers (without the walking)", "both, and what's left out")
    local walked = rank({ { "Highland Strider", 30, 31, 40, kill(20, 20, 20) }, { "Highland Thrasher", 33, 34, 30, kill(40, 20, 20) } })
    t:eq(K.StepLine(walked, 3), "3 to go: about 5 min from Highland Striders, about 10 min from Highland Thrashers", "with the walks where both are known")
    t:eq(K.StepLine(list, 0), nil, "none to go")
    t:eq(K.StepLine(rank({ { "A", 30, 30, 40, kill(20, 20) }, { "B", 30, 30, 40, kill(22, 20) } }), 7), nil, "no real difference: nothing")
    local goal = { key = "990001:1", item = 1, left = 7, droppers = {} }
    local note = ns:Get("stepNote", "killCost")
    With(K, "ListFor", function() return list end, function()
        With(K, "Busy", function() return false end, function()
            t:ok(note.lines(goal) and #note.lines(goal) == 1, "one line on the step")
            t:eq(note.lines({ key = "x", droppers = {} }), nil, "a step that collects nothing: none")
        end)
        With(K, "Busy", function() return true end, function() t:eq(note.lines(goal), nil, "nothing in a fight") end)
    end)
    t:ok(type(N.StepNotes(goal)) == "table", "the card asks it without failing")
    t:eq(K.Left({ farm = { 1 }, have = 2, need = 9 }), 7, "a profession's step: how many are left")
    t:ok(K.Many("Syndicate Watchman") == "Syndicate Watchmen" and K.Many("Gnawed Corpse") == "Gnawed Corpses" and K.Many("Plains Harpy") == "Plains Harpies"
        and K.Many("Highland Lynx") == "Highland Lynxes", "more than one of them")
    for s, words in pairs({ [14.4] = "14 s", [36] = "35 s", [89] = "90 s", [100] = "1.5 min", [118] = "2 min", [700] = "12 min", [7200] = "2.0 h" }) do t:eq(K.Secs(s), words, "a time") end
end)

ns:Register("test", "kill cost: /flow speed and the diagnostics say it all", function(t)
    local lines
    t:runs("the lines", function() lines = ns.fightSpeed.Lines() end)
    local text = table.concat(lines or {}, "\n")
    has(t, text, "What a kill costs you, by mob")
    has(t, text, "this session: ")
    t:ok(ns:Get("fightProbe", "killCost") ~= nil, "it follows your fights")
end)
