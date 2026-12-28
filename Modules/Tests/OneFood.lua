-- One food (Items/OneFood.lua, 26.53.11), and what keeps its place beside it.
local _, ns = ...

local function foods()
    return {
        { id = 3771, name = "Wild Hog Shank", power = 1054, level = 25, count = 6 },
        { id = 8364, name = "Mithril Head Trout", power = 1054, level = 25, count = 3, fed = true, gain = { AttackPower = 20 }, score = 10 },
        { id = 4593, name = "Bristle Whisker Catfish", power = 664, level = 15, count = 8, fed = true, gain = {} },
        { id = 21215, name = "Graccu's Mince Meat Fruitcake", power = 2100, level = 40, count = 1, noSale = true },
    }
end
local function id(e) return e and e.id end

ns:Register("test", "one food: the one that heals about as well and makes you Well Fed is kept, another only while it's nearly out (26.53.11)", function(t)
    local OF = ns.oneFood
    local o = { level = 40, xp = true, dish = true }
    local f = foods()
    local c = OF.Choose(f, o)
    t:eq(id(c.pick), 8364, "heals the same as the best, and Well Fed: the one kept")
    t:eq(id(c.backup), 4593, "three left, and the XP bonuses are on: the other Well Fed food stays")
    t:eq(c.dish, nil, "no third")
    t:eq(OF.Say(f[1], c, o), "go", "the plain food goes")
    t:eq(OF.Say(f[4], c, o), nil, "a lone holiday treat isn't judged: its own rule says to eat it")
    local _, why = OF.Say(f[3], c, o)
    t:ok(why:find("you have only 3 Mithril Head Trout", 1, true), "and it says why the second one is still there: " .. why)
    _, why = OF.Say(f[1], c, o)
    t:eq(why, "one food is enough: you have 3 Mithril Head Trout (restores 1054 health, Well Fed: +20 Attack Power)", "why one goes")
    c = OF.Choose(f, { level = 40, xp = true })
    t:eq(id(c.backup), 3771, "without the XP bonuses' steps: the one that heals best stays till then")
    f[2].count = 12
    c = OF.Choose(f, o)
    t:ok(id(c.pick) == 8364 and not c.backup and not c.dish, "enough of it: that one alone")
end)

ns:Register("test", "one food: a weak Well Fed dish doesn't take the healing food's place (26.53.11)", function(t)
    local OF = ns.oneFood
    local f = { foods()[1], foods()[3] }
    local c = OF.Choose(f, { level = 40, xp = true })
    t:ok(id(c.pick) == 3771 and not c.dish, "it heals under four fifths as much: the plain food is the one, and the dish goes")
    c = OF.Choose(f, { level = 40, xp = true, dish = true })
    t:eq(id(c.dish), 4593, "Get my XP bonuses on: the dish stays, or the route would have you make it again")
    f[1].count = 2
    c = OF.Choose(f, { level = 40, xp = true, dish = true })
    t:ok(id(c.backup) == 4593 and not c.dish, "nearly out of the first: the dish is the other one, once")
    -- What the route has just had you make isn't let go for an older one held in ones and twos.
    c = OF.Choose({ { id = 1, name = "A", power = 1000, level = 1, count = 2, fed = true, score = 9 },
        { id = 2, name = "B", power = 990, level = 1, count = 1, fed = true, score = 8 },
        { id = 3, name = "C", power = 500, level = 1, count = 6, fed = true, score = 1 } }, { level = 40, xp = true, dish = true })
    t:ok(id(c.pick) == 1 and id(c.backup) == 3, "enough of one before a better one in ones: no buying it twice")
    -- At the top level a Well Fed food whose stats are nothing to you is plain food.
    c = OF.Choose({ { id = 1, name = "A", power = 1000, level = 1, count = 9 }, { id = 2, name = "B", power = 990, level = 1, count = 9, fed = true, score = 0 } }, { level = 60 })
    t:eq(id(c.pick), 1, "no XP to gain and nothing for you in it: healing decides")
    -- "Don't eat Well Fed food just to heal" is yours to say.
    c = OF.Choose(foods(), { level = 40, xp = true, apart = true })
    t:ok(id(c.pick) == 3771 and id(c.dish) == 8364, "Well Fed food not eaten to heal: one to heal with, one for the bonus")
    t:eq(OF.Choose({}, {}).pick, nil, "no food: no pick")
    t:eq(id(OF.Choose({ foods()[1] }, { level = 10 }).pick), nil, "one you can't eat yet isn't it")
end)

ns:Register("test", "one food: the Eat button offers only what the bags keep (26.53.11)", function(t)
    local BI = ns.buffItems
    local function gone(i) return i == 4593 end
    local out = BI.Agreed({ { id = 8364, sub = 5 }, { id = 4593, sub = 5 }, { id = 9, sub = 2 }, { id = 4593, kind = "food", buff = true },
        { id = 3771, kind = "food" } }, gone)
    local ids = {}
    for _, it in ipairs(out) do ids[#ids + 1] = it.id end
    t:eq(table.concat(ids, ","), "8364,9,3771", "the dish on its way out isn't offered, everything else is")
    t:runs("what's kept of your own food is worked out", ns.oneFood.Now)
    t:runs("and said in the diagnostics", ns.oneFood.Line)
    t:eq(ns.oneFood.Goes(-1), false, "something you don't hold isn't going")
end)

ns:Register("test", "one food: a food that gives back a share of your health is read (26.53.11)", function(t)
    local D = ns.disposition
    local cake = "Use: Restores 5% of your health and mana per second for 20 sec.  Must remain seated while eating.  You should also probably like the taste of fruitcake."
    t:eq(D.RestorePercent({ { left = cake } }, "food"), 100, "5% a second for 20 seconds: all of it")
    t:eq(D.RestorePercent({ cake }, "drink"), 100, "and mana")
    t:eq(D.RestorePercent({ "Use: Restores 2% of your health per second for 25 sec." }, "drink"), nil, "health isn't mana")
    t:eq(D.RestorePercent({ "Use: Restores 10% of your health every 3 sec for 30 sec." }, "food"), 100, "every 3 seconds")
    t:eq(D.RestorePercent({ "Use: Restores 40% of your maximum health." }, "food"), 40, "at once")
    t:eq(D.RestorePercent({ "Use: Restores 1054 health over 27 sec." }, "food"), nil, "a number isn't a share")
    t:ok(D.FullBar("food") > 0, "how much a full bar is, or a guess by level")
    t:ok(D.UnsellableAdvice({ { left = cake } }):find("^eat it"), "one vendors won't buy: it says to eat it")
end)

ns:Register("test", "leftovers: a quest coming up doesn't keep what's cheap to buy back (26.53.11)", function(t)
    local D = ns.disposition
    local far = { quest = "A Writ", level = 60 }
    t:eq(D.ComingLetGo(far, 40, 7, 31, false, false), true, "7 Lesser Mana Potions at 31c for a level 60 quest at 40: 2.17s, let go")
    t:eq(D.ComingLetGo(far, 40, 7, 141, false, false), true, "7 Mana Potions at 1.41s: 9.87s, just under")
    t:eq(D.ComingLetGo(far, 40, 8, 141, false, false), false, "8 of them: over the 10 silver, kept")
    t:eq(D.ComingLetGo(far, 40, 7, nil, false, false), false, "no price known: kept")
    t:eq(D.ComingLetGo(far, 40, 7, 31, true, false), false, "soulbound: can't be bought back")
    t:eq(D.ComingLetGo(far, 40, 7, 31, false, true), false, "the quest is a step now: kept, or you'd buy it right back")
    t:eq(D.ComingLetGo(far, 55, 7, 31, false, false), false, "5 levels away: kept")
    t:eq(D.ComingLetGo(far, 54, 7, 31, false, false), true, "6 levels away: not")
    t:eq(D.ComingLetGo({ level = 60, inLog = true }, 40, 7, 31, false, false), false, "a quest in your log: never")
    t:eq(D.ComingLetGo({ level = 0 }, 40, 7, 31, false, false), false, "a level the data doesn't say: kept")
    local map = {}
    local add = ns.quests.AddQuestItems
    add(map, { name = "Late", level = 60, ObjectiveData = { { Type = "item", Id = 777 } } }, 1, false)
    add(map, { name = "Soon", level = 42, ObjectiveData = { { Type = "item", Id = 777 } } }, 2, false)
    t:ok(map[777].quest == "Soon" and map[777].level == 42 and map[777].questID == 2, "two coming up ask for it: the nearer one is gone by")
end)

ns:Register("test", "gear: what needs a profession you don't have isn't an upgrade, nor kept (26.53.11)", function(t)
    local G, D = ns.gear, ns.disposition
    local skills = { Tailoring = 150 }
    local function skill(n) return skills[n], skills[n] and 225 end
    local needs = ns.api.SkillNeeds({ { left = "Requires Engineering" } })
    local n = G.ProfShort(needs, skill, true)
    t:ok(n and n.name == "Engineering" and n.have == nil, "\"Requires Engineering\", no number: not yours")
    t:eq(G.ProfMissing(n, false), true, "of no use")
    t:eq(G.ProfMissing(n, true), false, "in your plan: kept for it")
    t:eq(G.ProfText(n), "needs Engineering, which you don't have", "the words")
    t:eq(G.ProfMissing(G.ProfShort(needs, skill, false), false), false, "your professions not read yet: nothing is let go for it")
    n = G.ProfShort({ { name = "Tailoring", need = 200 } }, skill, true)
    t:ok(n and n.have == 150 and not G.ProfMissing(n, false), "a profession of yours, too low: kept")
    t:eq(G.ProfText(n), "needs Tailoring 200 (yours is 150)", "with both numbers")
    t:eq(G.ProfShort({ { name = "Tailoring", need = 150 } }, skill, true), nil, "enough: nothing in the way")
    t:eq(G.ProfShort({ { name = "Lockpicking", need = 1 } }, skill, true), nil, "not a profession: other rules")
    local function no() return false end
    t:eq(D.UseNeedsProf(nil, true, no, skill, true), "Engineering", "an explosive is Engineering's, said or not")
    t:eq(D.UseNeedsProf(nil, true, function() return true end, skill, true), nil, "Engineering in your plan: kept")
    t:eq(D.UseNeedsProf(nil, true, no, function() return 1 end, true), nil, "you have it: kept")
    t:eq(D.UseNeedsProf(nil, true, no, skill, false), nil, "professions not read yet: kept")
    t:eq(D.UseNeedsProf(nil, false, no, skill, true), nil, "anything else you use: as before")
    t:runs("the rule for things you use", ns:Get("disposition", "useNeedsProfession").check, { classID = 0, id = 1, link = "item:1" })
end)
