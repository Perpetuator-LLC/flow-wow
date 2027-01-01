-- Self-tests: what your professions can do with the materials you hold (0.35.952,
-- Modules/Crafting/HeldMats.lua), the trainer's list it goes by (RecipeSources.lua) and
-- the amount the keep rule takes from it (KeepAmount.lua). The case is the one of
-- 13 Dec 2026: a bank full of meat "for Cooking: <a recipe never learned>", keep all.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)).

local _, ns = ...

local TURTLE, SPICE, CLAM, HOT, LIZARD, RAT, EGG = 3712, 3713, 5504, 2692, 5470, 5051, 3685
local with = ns.tests.With
local function money(c) return c .. "c" end
local function vendor(id) return id == SPICE or id == HOT end
local function haveOf(t) return function(id) return t[id] or 0 end end

-- The recipes of the case, as the recipe book has them.
local BOOK = { Cooking = {
    ["Soothing Turtle Bisque"] = { item = 1, reagents = { [TURTLE] = 1, [SPICE] = 1 } },
    ["Savory Turtle Stew"] = { item = 2, reagents = { [TURTLE] = 3, [SPICE] = 3 } },
    ["Goblin Deviled Clams"] = { item = 3, reagents = { [CLAM] = 1, [HOT] = 1 } },
    ["Crispy Lizard Tail"] = { item = 4, reagents = { [LIZARD] = 1, [HOT] = 1 } },
    ["Half Read"] = { item = 5, reagents = { [TURTLE] = 1 }, partial = true },
} }

ns:Register("test", "held materials: every recipe is filed under each material it takes, the first book wins", function(t)
    local H = ns.heldMats
    local mine = { Cooking = { ["Soothing Turtle Bisque"] = { item = 1, diff = "optimal", reagents = { [TURTLE] = 2 } } } }
    local idx = H.Index({ mine, BOOK, "junk", { [""] = { X = { reagents = { [TURTLE] = 1 } } } } })
    t:ok(idx[TURTLE] and idx[TURTLE].Cooking, "Turtle Meat has Cooking recipes")
    t:eq(idx[TURTLE].Cooking["Soothing Turtle Bisque"].reagents[TURTLE], 2, "your own read of a recipe comes before the book's")
    t:ok(idx[TURTLE].Cooking["Savory Turtle Stew"] ~= nil, "a recipe only the book has is there too")
    t:ok(idx[TURTLE].Cooking["Half Read"] == nil, "a recipe without all its materials isn't filed")
    t:ok(idx[SPICE].Cooking["Savory Turtle Stew"] ~= nil, "and under its other material")
    t:ok(idx[TURTLE][""] == nil, "a list under no name is left out")
    t:ok(next(H.Index(nil)) == nil, "nothing in, nothing out")
end)

ns:Register("test", "held materials: how many a recipe allows; what a vendor sells never limits it", function(t)
    local H = ns.heldMats
    local can, buy, lack = H.Can(BOOK.Cooking["Soothing Turtle Bisque"], haveOf({ [TURTLE] = 12 }), vendor)
    t:eq(can, 12, "12 Turtle Meat and no spices: 12, the spices are bought")
    t:eq(buy[SPICE], 1, "one Soothing Spices a craft, from a vendor")
    t:eq(lack, nil, "nothing missing")
    can = H.Can(BOOK.Cooking["Savory Turtle Stew"], haveOf({ [TURTLE] = 12 }), vendor)
    t:eq(can, 4, "three a craft: 4")
    can, _, lack = H.Can(BOOK.Cooking["Goblin Deviled Clams"], haveOf({ [TURTLE] = 12 }), vendor)
    t:eq(can, 0, "none of its own material: none")
    t:eq(lack, CLAM, "and the one missing is named")
    can = H.Can({ reagents = { [SPICE] = 1, [HOT] = 1 } }, haveOf({}), vendor)
    t:eq(can, 0, "a recipe made only of what a vendor sells isn't held")
    can, buy = H.Can(BOOK.Cooking["Soothing Turtle Bisque"], haveOf({ [TURTLE] = 2, [SPICE] = 5 }), vendor)
    t:ok(can == 2 and buy[SPICE] == nil, "spices already held aren't bought")
end)

ns:Register("test", "held materials: a recipe you haven't learned stands by what the trainer's list said", function(t)
    local H = ns.heldMats
    local function st(...) local s, soon = H.LearnState(...); return s .. (soon and "+" or "-") end
    t:eq(st(130, nil, nil, false, 80), "unseen+", "no trainer's list read: Flow can't say, kept for now")
    t:eq(st(130, nil, "partial", false, 80), "unseen+", "a list that hid what you can't learn yet: the same")
    t:eq(st(130, nil, "failed", false, 80), "unseen+", "a list Flow couldn't read: the same")
    t:eq(st(130, nil, "read", false, 80), "nowhere-", "a whole list without it: nobody you've seen teaches it")
    t:eq(st(130, { state = "available", skill = 125, cost = 500 }, "read", false, 80), "trainer+", "learn it now")
    t:eq(st(130, { state = "unavailable", skill = 150 }, "read", false, 80), "later+", "20 points off: soon")
    t:eq(st(130, { state = "unavailable", skill = 130 + H.SOON + 1 }, "read", false, 80), "far-", "past H.SOON: not kept for")
    t:eq(st(130, { state = "available", skill = 50 }, "read", false, 80), "greyLikely-", "taught 80 points ago: it would give no skill")
    t:eq(st(130, { state = "available", skill = 50 }, "read", false, nil), "trainer+", "no guide to estimate from: not judged grey")
    t:eq(st(130, { state = "known", skill = 50 }, "read", false, 80), "known+", "the trainer says you know it")
    t:eq(st(130, nil, "read", true, 80), "guide+", "the levelling guide's own recipe is the plan's business")
    t:eq(H.GreySpan({ { learn = 1, grey = 85 }, { learn = 100, grey = 180 }, { learn = 50, grey = 120 }, { learn = 5 } }), 70, "the shortest learn-to-grey of the guide")
    t:eq(H.GreySpan(nil), nil, "no guide: no estimate")
end)

-- What the keep rule is told for Turtle Meat, by case.
local function opinion(list, rows, known, have)
    local H = ns.heldMats
    local idx = H.Index({ BOOK })
    local ctx = { rank = 130, known = known or {}, list = list, span = 80, have = haveOf(have or { [TURTLE] = 12 }), vendor = vendor,
                  rows = function(name) return rows and rows[name] end, onGuide = function() return false end }
    local uses = H.Uses("Cooking", TURTLE, idx[TURTLE].Cooking, ctx)
    return H.Opinion(uses, function(name) return rows and rows[name] and "Zamja teaches it, 500c" or nil end, 130, "Zamja"), uses
end

ns:Register("test", "held materials: a material only unlearned recipes take is kept for a few crafts, or not at all", function(t)
    local H = ns.heldMats
    local op, uses = opinion(nil, nil)
    t:eq(#uses, 2, "both Turtle Meat recipes are judged")
    t:eq(uses[1].recipe, "Soothing Turtle Bisque", "the one you could make most of first")
    t:ok(not op.drop and op.more == 3 * H.LEARN_CRAFTS, "no list read: kept for " .. H.LEARN_CRAFTS .. " crafts of the hungriest recipe, not all of it")
    t:ok(op.why and op.why:find("hasn't read a Cooking trainer's list", 1, true) ~= nil, "and the reason says a trainer's list would tell")

    op = opinion("read", {})
    t:ok(op.drop == true and op.more == nil, "the trainer's whole list has neither: Cooking doesn't keep it")
    t:eq(op.sell, "Cooking's Soothing Turtle Bisque takes it, but you haven't learned it and Zamja doesn't teach it", "the sale reason says why")

    op = opinion("read", { ["Soothing Turtle Bisque"] = { state = "available", skill = 125, cost = 500 } })
    t:ok(not op.drop and op.more == 1 * H.LEARN_CRAFTS, "one the trainer teaches now: kept for " .. H.LEARN_CRAFTS .. " of it")
    t:eq(op.recipe, "Soothing Turtle Bisque", "named by the recipe you can learn")
    t:eq(op.why, "not learned yet: Zamja teaches it, 500c", "with who teaches it and the price")

    op = opinion("read", { ["Soothing Turtle Bisque"] = { state = "available", skill = 40, cost = 500 } })
    t:ok(op.drop == true and op.sell:find("too low to give skill at 130 (an estimate)", 1, true) ~= nil, "one that would be grey isn't kept for, and it says it's an estimate")

    op = opinion("read", { ["Soothing Turtle Bisque"] = { state = "unavailable", skill = 225, cost = 500 } })
    t:ok(op.drop == true and op.sell:find("it needs Cooking 225 (yours is 130)", 1, true) ~= nil, "one far above your skill isn't kept for")

    -- A recipe you know: KeepAmount's amount stands, Flow adds nothing of its own.
    op = opinion(nil, nil, { ["Soothing Turtle Bisque"] = { diff = "optimal" } })
    t:ok(not op.drop and op.recipe == "Soothing Turtle Bisque" and op.verdict == "make", "known, orange, materials held: make it")
    t:eq(op.more, 3 * H.LEARN_CRAFTS, "the unlearned stew still adds its share")
    op = opinion("read", {}, { ["Soothing Turtle Bisque"] = { diff = "trivial" } })
    t:ok(not op.drop and op.more == nil and op.verdict == "grey", "known and grey: no drop, no amount of its own (KeepAmount keeps one craft)")
    t:eq(H.Opinion({}, nil, 130), nil, "no recipe: no opinion")
end)

ns:Register("test", "held materials: KeepAmount takes the amount for unlearned recipes", function(t)
    local K = ns.keepAmount
    t:eq(K.Need(TURTLE, 130, false, nil, {}, nil, false, nil, nil, nil), nil, "nobody judged them: all kept, as before")
    t:eq(K.Need(TURTLE, 130, false, nil, {}, nil, false, nil, nil, 20), 20, "judged: that amount")
    t:eq(K.Need(TURTLE, 130, false, nil, { Bisque = { diff = "trivial", item = 9, reagents = { [TURTLE] = 1 } } }, nil, false, nil, nil, 20), 21,
        "on top of a grey recipe's one craft")
    local guide = { steps = { { recipe = "Omelet", learn = 130, yellow = 170, green = 190, grey = 210, mats = { [EGG] = 1 }, use = { 130, 175 } } } }
    t:eq(K.Need(EGG, 130, false, guide, {}, nil, false, nil, nil, nil), math.ceil(45 * K.MARGIN), "the guide's count is untouched")
    t:eq(K.Need(EGG, 130, true, guide, {}, nil, false, nil, nil, 5), nil, "a skill the game isn't reporting: still no amount")
end)

ns:Register("test", "held materials: what gives skill is made from what you hold first, the surest colour first", function(t)
    local H = ns.heldMats
    local cands = {
        { recipe = "Crispy Lizard Tail", reagents = { [LIZARD] = 1, [HOT] = 1 }, chance = 1, diff = "optimal", cap = 20 },
        { recipe = "Dig Rat Stew", reagents = { [RAT] = 1 }, chance = 0.6, diff = "medium", cap = 15 },
        { recipe = "Grey Thing", reagents = { [TURTLE] = 1 }, chance = 0 },
    }
    local list, rank = H.HeldFirst(130, 200, cands, haveOf({ [LIZARD] = 5, [RAT] = 10, [TURTLE] = 12, [HOT] = 2 }), vendor)
    t:eq(#list, 2, "two recipes are made; the grey one isn't")
    t:eq(list[1].recipe, "Crispy Lizard Tail", "orange first")
    t:ok(list[1].count == 5 and list[1].from == 130 and list[1].to == 135, "5 tails: 130 to 135")
    t:eq(list[1].buy[HOT], 3, "2 Hot Spices held, 3 to buy")
    t:ok(list[2].recipe == "Dig Rat Stew" and list[2].count == 10 and list[2].from == 135, "then the yellow stew, all 10")
    t:near(rank, 141, 0.01, "about 141 after both")
    t:eq(H.MakeText("Cooking", list[1]), "Cook 5 Crispy Lizard Tail (Cooking 130 to 135)", "the step's words")
    t:eq(H.MakeText("Cooking", list[2]), "Cook 10 Dig Rat Stew (Cooking 135 to about 141)", "a yellow one says about")
    t:eq(H.MakeText("Blacksmithing", { recipe = "Copper Bracers", count = 3, from = 1, to = 4, chance = 1 }), "Make 3 Copper Bracers (Blacksmithing 1 to 4)", "other professions make")

    list, rank = H.HeldFirst(130, 132, cands, haveOf({ [LIZARD] = 5 }), vendor)
    t:ok(list[1].count == 2 and rank == 132, "no more than reaches the target")
    list = H.HeldFirst(130, 200, { { recipe = "Tail", reagents = { [LIZARD] = 1 }, chance = 1, cap = 3 } }, haveOf({ [LIZARD] = 50 }), vendor)
    t:eq(list[1].count, 3, "no more than the colour has left in it (cap)")
    list = H.HeldFirst(130, 200, { { recipe = "A", reagents = { [LIZARD] = 2 }, chance = 1 }, { recipe = "B", reagents = { [LIZARD] = 1 }, chance = 0.6 } },
        haveOf({ [LIZARD] = 5 }), vendor)
    t:ok(list[1].count == 2 and list[2].count == 1, "two recipes share one material: nothing is counted twice")
    list, rank = H.HeldFirst(130, 200, { { recipe = "Spice Only", reagents = { [HOT] = 1 }, chance = 1 } }, haveOf({ [HOT] = 9 }), vendor)
    t:ok(#list == 0 and rank == 130, "a recipe of vendor goods only isn't made 'from what you hold'")
    t:eq(#H.HeldFirst(200, 200, cands, haveOf({ [LIZARD] = 5 }), vendor), 0, "at the target: nothing")
end)

ns:Register("test", "held materials: the recipes to learn are the ones you hold the materials for", function(t)
    local H = ns.heldMats
    local rows = { ["Goblin Deviled Clams"] = { state = "available", skill = 125, cost = 500 },
                   ["Soothing Turtle Bisque"] = { state = "unavailable", skill = 150, cost = 900 },
                   ["Savory Turtle Stew"] = { state = "available", skill = 120, cost = 300 } }
    local ctx = { rank = 130, known = { ["Crispy Lizard Tail"] = { diff = "optimal" } }, list = "read", span = 80, vendor = vendor,
                  have = haveOf({ [TURTLE] = 12, [CLAM] = 10, [LIZARD] = 4 }), rows = function(n) return rows[n] end, onGuide = function() return false end }
    local learn, ask, wait = H.ToLearn(BOOK.Cooking, ctx)
    t:eq(#learn, 2, "two a trainer teaches now")
    t:ok(learn[1].recipe == "Goblin Deviled Clams" and learn[1].can == 10 and learn[1].cost == 500, "the one you can make most of first, with its price")
    t:ok(learn[2].recipe == "Savory Turtle Stew" and learn[2].can == 4, "then the stew")
    t:ok(#wait == 1 and wait[1].recipe == "Soothing Turtle Bisque", "one taught soon waits")
    t:eq(ask, 0, "with a list read, nothing is left to ask")
    t:eq(H.NameList(learn), "Goblin Deviled Clams, Savory Turtle Stew", "the step names them")
    t:eq(H.NameList({ { recipe = "A" }, { recipe = "B" }, { recipe = "C" }, { recipe = "D" } }), "A, B and 2 more", "two, then how many more")
    ctx.list, ctx.rows = nil, function() return nil end
    learn, ask = H.ToLearn(BOOK.Cooking, ctx)
    t:ok(#learn == 0 and ask == 3, "no list read: three recipes nobody can judge (the known one and the half-read one aside)")
    ctx.have = haveOf({})
    learn, ask = H.ToLearn(BOOK.Cooking, ctx)
    t:ok(#learn == 0 and ask == 0, "holding nothing: nothing to learn for")
end)

ns:Register("test", "held materials: the lines for /flow held read plainly", function(t)
    local H = ns.heldMats
    local nameOf = function(id) return ({ [SPICE] = "Soothing Spices", [CLAM] = "Tangy Clam Meat" })[id] or ("item " .. id) end
    t:eq(H.UseText({ recipe = "Soothing Turtle Bisque", q = 1, verdict = "unseen", can = 12, buy = { [SPICE] = 1 } }, nameOf, money),
        "Soothing Turtle Bisque x1 [not learned; no trainer's list read] can make 12 with Soothing Spices from a vendor", "an unlearned recipe")
    t:eq(H.UseText({ recipe = "Goblin Deviled Clams", q = 1, verdict = "trainer", can = 0, lack = CLAM, buy = {}, row = { skill = 125, cost = 500 } }, nameOf, money),
        "Goblin Deviled Clams x1 [not learned; a trainer teaches it now, at skill 125, 500c] can make 0 (no Tangy Clam Meat)", "one a trainer teaches, a material missing")
    t:eq(H.UseText({ recipe = "Crispy Lizard Tail", q = 1, known = true, diff = "optimal", can = 3, buy = {} }, nameOf, money),
        "Crispy Lizard Tail x1 [known, orange] can make 3", "one you know, with its colour")
    for verdict in pairs(H.ORDER) do t:ok(H.DECIDED[verdict] ~= nil, "a decision is worded for: " .. verdict) end
    t:ok(H.KeptForText("Alchemy", 63, 12000, money):find("You keep 63 materials for Alchemy, which you haven't learned (about 12000c at the auction house)", 1, true) ~= nil,
        "the Flow Improvements line names the profession, how many and what they'd fetch")
    t:ok(H.KeptForText("Alchemy", 63, 0, money):find("auction house", 1, true) == nil, "no price seen: none said")
    local D = ns.disposition
    t:eq(D.NotLearnedText("Alchemy", "Fermenter", 75), "Alchemy's Fermenter takes it, but you don't have Alchemy and its first 75 points take none", "a profession you haven't learned")
    t:eq(D.NotKeptText({ Cooking = "b", Alchemy = "a" }), "a; b", "every reason, in a steady order")
    t:eq(D.NotKeptText(nil), nil, "none: nothing")
end)

ns:Register("test", "held materials: /flow held and the diagnostics section run on this character", function(t)
    local H = ns.heldMats
    local ok, lines = pcall(H.Lines)
    t:ok(ok, "the lines are made" .. (ok and "" or (": " .. tostring(lines))))
    if ok then
        t:ok(type(lines) == "table" and #lines >= 3, "a heading, the trainers' lists and the plan's steps at least")
        t:ok(lines[1]:find("materials you hold", 1, true) ~= nil, "headed as what it is")
    end
    t:ok(type(ns.commands.held) == "function", "/flow held is a command")
    H.Forget()
    t:ok(type(H.Live()) == "table", "the index is rebuilt after it's forgotten")
    -- A profession you don't have, or whose window Flow hasn't read: no opinion, the old rule stands.
    t:eq(H.Use("No Such Profession", TURTLE), nil, "no opinion on a profession Flow knows nothing of")
    t:eq(H.Ctx("No Such Profession"), nil, "and no context for it")
end)

ns:Register("test", "recipe sources: the trainer's answers are read as the game gives them", function(t)
    local RS = ns.recipeSources
    -- Forever's and classic's "what skill does it ask": the skill's name, then the rank.
    local s = RS.Service("Goblin Deviled Clams", "available", nil, "Cooking", 125, 500, "First Aid")
    t:ok(s.profession == "Cooking" and s.skill == 125 and s.cost == 500, "the name is the profession, the second answer the rank")
    s = RS.Service("X", "available", "Cooking", "Cooking", 125, 500, nil)
    t:eq(s.profession, "Cooking", "the skill line, when the game has that call")
    s = RS.Service("X", "available", nil, 125, nil, 500, "Cooking")
    t:ok(s.profession == "Cooking" and s.skill == 125, "a client that answers the rank alone: the trainer's own profession")
    s = RS.Service("X", "unavailable", nil, nil, nil, nil, nil)
    t:ok(s.profession == nil and s.skill == nil, "nothing said: nothing made up")
    s = RS.Service("X", "available", "", "", 0, 0, "Cooking")
    t:eq(s.profession, "Cooking", "empty names are no answer")
    local lists = RS.Lists({ RS.Service("Goblin Deviled Clams", "available", nil, "Cooking", 125, 500, nil) })
    t:ok(lists.Cooking and lists.Cooking.rows[1].skill == 125, "and the row keeps its rank (it was dropped: a name stood there)")

    t:eq(RS.ListState(nil), nil, "no trainer seen")
    t:eq(RS.ListState({ rows = {} }), "failed", "lessons listed, none filed")
    t:eq(RS.ListState({ rows = { { name = "X", state = "available" } }, partial = true }), "partial", "the window hid what you can't learn yet")
    t:eq(RS.ListState({ rows = { { name = "X", state = "available" } } }), "read", "a whole list")
    local saved = { Cooking = { npc = "Zamja", at = 0, total = 3, rows = {
        { name = "A", state = "unavailable", skill = 150 }, { name = "A", state = "available", skill = 125, cost = 5 }, { name = "B", state = "known" } } } }
    t:eq(RS.Row("Cooking", "A", saved).state, "available", "the row you can learn now wins")
    t:eq(RS.Row("Cooking", "B", saved).state, "known", "a known one is told")
    t:eq(RS.Row("Cooking", "C", saved), nil, "not on the list")
    t:eq(RS.Row("First Aid", "A", saved), nil, "another profession's list isn't read")
    local lines = RS.Lines(saved, 86400 * 2)
    t:ok(lines[1]:find("Cooking: Zamja, read (2 d ago): 1 to learn now, 1 not yet, 1 known; the window listed 3", 1, true) ~= nil, "the diagnostics line: " .. tostring(lines[1]))
end)

ns:Register("test", "recipes: a recipe a trainer just taught is filed under the profession whose book has it", function(t)
    local R = ns.recipes
    local book = { Cooking = { ["Goblin Deviled Clams"] = {} }, Alchemy = { ["Mana Well"] = {}, ["Twice"] = {} }, ["First Aid"] = { ["Twice"] = {} } }
    t:eq(R.BookProfession("Goblin Deviled Clams", book, {}, { Cooking = true }), "Cooking", "by the book")
    t:eq(R.BookProfession("Mana Well", book, {}, { Cooking = true }), nil, "not a profession you have: not yours")
    t:eq(R.BookProfession("Mana Well", book, {}, nil), "Alchemy", "nobody said which you have: any")
    t:eq(R.BookProfession("Twice", book, {}, { Alchemy = true, ["First Aid"] = true }), nil, "two of yours have one of that name: not guessed")
    t:eq(R.BookProfession("Shared Only", {}, { Cooking = { ["Shared Only"] = {} } }, { Cooking = true }), "Cooking", "the book that came with Flow counts")
    t:eq(R.BookProfession("Nobody's", book, {}, nil), nil, "unknown: nil")
end)

-- "Cook 1 Roast Raptor (Cooking 225 to about 225)", with a trip for its Hot Spices (26.53.204).
ns:Register("test", "held materials: a craft that can't be expected to give a point is no step, unless something wants what it makes", function(t)
    local H = ns.heldMats
    local MEAT, SPICE, FISH = 910001, 910002, 910003
    local function run(meat, fish, needed)
        local have = { [MEAT] = meat, [FISH] = fish }
        return H.HeldWorth(225, 300, { { recipe = "Raptor", reagents = { [MEAT] = 1, [SPICE] = 1 }, chance = H.CHANCE.medium },
                                       { recipe = "Fish", reagents = { [FISH] = 1 }, chance = H.CHANCE.easy } },
            function(id) return have[id] or 0 end, function(id) return id == SPICE end, needed)
    end
    local out, rank, dropped = run(1, 0)
    t:ok(#out == 0 and rank == 225 and dropped[1] == "Raptor", "one yellow craft: 0.6 of a point, not made")
    out = run(2, 0)
    t:ok(#out == 1 and out[1].count == 2, "two of them: a point, made")
    out = run(1, 4)
    t:eq(#out, 0, "four green ones and one yellow: neither gives a point of its own")
    out = run(2, 4)
    t:ok(#out == 1 and out[1].recipe == "Raptor", "the green ones go, the yellow ones stay")
    out = run(1, 0, function(name) return name == "Raptor" end)
    t:ok(#out == 1 and out[1].count == 1, "something wants one: made")
    local guide = { { recipe = "Stew", mats = { [910009] = 2 } } }
    with(ns.quests, "LogEntries", function() return {} end, function()
        t:ok(H.Needed("Raptor", 910009, {}, guide), "another recipe of the guide takes it")
        t:ok(H.Needed("Raptor", 910009, { Stew = { diff = "medium", reagents = { [910009] = 1 } } }, {}), "or one you know that still gives skill")
        with(ns.api, "ItemInfo", function() return "Flow Test Roast" end, function()
            t:ok(not H.Needed("Raptor", 910009, { Stew = { diff = "trivial", reagents = { [910009] = 1 } } }, {}), "not a grey one")
        end)
    end)
    local quest = { { title = "Dinner", objectives = { { text = "Flow Test Roast: 0/2", finished = false } } } }
    with(ns.quests, "LogEntries", function() return quest end, function()
        with(ns.api, "ItemInfo", function() return "Flow Test Roast" end, function()
            t:ok(H.Needed("Raptor", 910009, {}, {}), "or a quest in your log asks for it")
        end)
    end)
end)
