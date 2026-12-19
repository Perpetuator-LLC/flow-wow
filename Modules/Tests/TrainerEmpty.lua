-- Self-tests (0.35.1049): a trainer's window is the answer, an empty one too.
-- "Flow is currently telling me that I need to stop the first aid trainer to see what you can
-- learn. It says you hold materials for 3 recipes you don't know. And I got to the first aid
-- trainer and there's nothing there for me ... it should clear."
-- Before, an empty window was never kept (RecipeSources.lua and Trainer.lua both stopped at "no
-- lessons"), so the step stayed after the visit. The game's answers are passed in here
-- (RS.Take, TR.Take): a test may not stand in for the game's own functions (CLAUDE.md, taint).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)).

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local PROF = "Flow Test Aid"   -- (a profession no character has: nothing saved of yours is touched)
local FIN, LEATHER, SAC, THREAD = 1468, 4304, 1288, 4291
local BOOK = {
    ["Clever Poultice"] = { item = 255717, reagents = { [FIN] = 1 } },
    ["Leather Tourniquet"] = { item = 255721, reagents = { [LEATHER] = 2, [THREAD] = 2 } },
    ["Strong Anti-Venom"] = { item = 6453, reagents = { [SAC] = 1 } },
    ["Linen Bandage"] = { item = 1251, reagents = { [2589] = 1 } },
}
local HAVE = { [FIN] = 13, [LEATHER] = 2, [SAC] = 1 }
local function have(id) return HAVE[id] or 0 end

-- The skill plan's question for PROF at a skill and cap, with the saved list as it stands.
local function ask(rank, max)
    local H, SP = ns.heldMats, ns.skillPlan
    local out
    with(ns.api, "Skill", function(name) if name == PROF then return rank, max end end, function()
        with(ns.recipes, "Known", function(_, name) if name == PROF then return { ["Linen Bandage"] = { diff = "trivial" } } end end, function()
            local ctx = H.Ctx(PROF, have)
            ctx.vendor = function(id) return id == THREAD end
            local learn, n, _, asked = H.ToLearn(BOOK, ctx)
            out = { ctx = ctx, learn = learn, ask = n, asked = asked, step = SP.AskTrainer(n, ctx.list) }
        end)
    end)
    return out
end

ns:Register("test", "event: an empty profession trainer window clears \"see what you can learn\" at once, and it stays cleared", function(t)
    local RS = ns.recipeSources
    local was = ns.db.recipeSources[PROF]
    ns.db.recipeSources[PROF] = nil
    local ok, err = pcall(function()
        local before = ask(194, 225)
        t:eq(before.ask, 3, "no trainer's list read: 3 recipes nobody can judge (the report's \"3 recipes you don't know\")")
        t:eq(table.concat(before.asked, ", "), "Clever Poultice, Leather Tourniquet, Strong Anti-Venom", "and they're named")
        t:ok(before.step, "so the route asks you to see the trainer")

        -- The window opens and lists nothing at all.
        local w = { trade = true, total = 0, services = {}, fallback = PROF, npc = "Test Trainer",
                    skills = { [PROF] = { rank = 194, max = 225 } } }
        local filed, names, line
        with(ns.nav, "RequestCollect", function() end, function()
            with(ns.disposition, "Invalidate", function() end, function()
                with(ns.skillPlan, "lastStops", { { key = "trainerlist:" .. PROF }, { key = "trainerlist:Cooking" } }, function()
                    filed, names = RS.Take(w, 1000)
                    line = RS.Filed(filed, names, w)
                end)
            end)
        end)
        t:ok(filed and filed[PROF] ~= nil, "the empty window is filed under the trainer's profession")
        local e = ns.db.recipeSources[PROF]
        t:ok(e and #e.rows == 0 and e.total == 0 and e.rank == 194 and e.max == 225, "kept with no rows, and the skill and cap it was read at")
        t:eq(RS.ListState(e), "read", "an empty window is a read, not a failure")
        t:ok(line and line:find("0 lesson(s) listed", 1, true) and line:find("step trainerlist:" .. PROF .. " cleared", 1, true) ~= nil,
            "the log says what the window held and which step it cleared: " .. tostring(line))
        t:ok(line and not line:find("trainerlist:Cooking", 1, true), "only the profession read is said cleared")

        local after = ask(194, 225)
        t:ok(after.ask == 0 and not after.step, "the step is gone: nothing is left to ask")
        t:ok(ask(218, 225).ask == 0, "and stays gone while your skill rises less than " .. RS.RECHECK .. " points")
        local later = ask(219, 225)
        t:ok(later.ask == 3 and later.step and later.ctx.stale, RS.RECHECK .. " points later the trainer is asked again")
        t:ok(ask(200, 300).step, "and when your cap rises (a new tier)")

        -- A window that hides lessons still answers the step, but isn't a whole list.
        w.partial = true
        with(ns.nav, "RequestCollect", function() end, function() RS.Take(w, 1001) end)
        t:eq(RS.ListState(ns.db.recipeSources[PROF]), "partial", "a window that hid lessons is partial")
        t:ok(not ask(194, 225).step, "it still answers the step")
        t:ok(not RS.Take({ trade = false, total = 0, fallback = PROF }, 1), "a class trainer's window isn't a profession's list")
    end)
    ns.db.recipeSources[PROF] = was
    if not ok then error(err, 0) end
end)

ns:Register("test", "trainer: a list saved with lessons is unchanged, and an empty window with no profession files nothing", function(t)
    local RS = ns.recipeSources
    t:eq(RS.ListState({ rows = {}, total = 0 }), "read", "nothing listed: read")
    t:eq(RS.ListState({ rows = {}, total = 4 }), "failed", "lessons listed, none filed: failed, as before")
    t:eq(RS.ListState({ rows = {} }), "failed", "saved before 0.35.1049 with no rows: failed, as before")
    t:ok(not RS.Stale({ rows = {} }, 300, 300), "a list saved before 0.35.1049 (no skill kept) stands")
    t:ok(RS.Stale({ rank = 100, max = 150 }, 125, 150) and not RS.Stale({ rank = 100, max = 150 }, 124, 150), "stale from RS.RECHECK points on")
    local was = ns.db.recipeSources["(none)"]
    local filed = RS.Take({ trade = true, total = 0, services = {}, npc = "Someone" }, 1)
    t:ok(filed and next(filed) == nil, "no profession by its title: nothing filed (Problems says so)")
    t:eq(ns.db.recipeSources["(none)"], was, "and nothing saved")
    t:eq(#RS.AskSteps({ { key = "trainerlist:Cooking" }, { key = "craft:Cooking:X" } }, { Cooking = {} }), 1, "the step a read answers")
    t:eq(#RS.AskSteps(nil, { Cooking = {} }), 0, "no plan: none")
end)

ns:Register("test", "facts: a recipe a profession trainer's whole list didn't have isn't asked about again, and is shared", function(t)
    local F = ns.facts
    local lacks = {}
    local known = { ["Linen Bandage"] = true }
    t:eq(F.NoteProfLacks(lacks, "First Aid", {}, 194, BOOK, known), 3, "three recipes not listed and not yours")
    t:eq(lacks["First Aid"]["Clever Poultice"], 194, "kept with the skill it was read at")
    t:eq(lacks["First Aid"]["Linen Bandage"], nil, "one you know isn't a lack (the window may hide what you know)")
    t:eq(F.NoteProfLacks(lacks, "First Aid", {}, 150, BOOK, known), 0, "a read at a lower skill adds nothing")
    t:eq(F.NoteProfLacks(lacks, "First Aid", { { name = "Clever Poultice", state = "available" } }, 200, BOOK, known), 3,
        "a list that has it takes the fact back (and the other two move up to 200)")
    t:eq(lacks["First Aid"]["Clever Poultice"], nil, "Clever Poultice is taught after all")
    t:eq(F.NoteProfLacks({}, "First Aid", {}, 194, BOOK, nil), 0, "your recipes never read: nothing is said")

    local own = { profLacks = { ["First Aid"] = { ["Clever Poultice"] = 194 } } }
    local none = { profLacks = {} }
    t:ok(F.ProfNotTaught("First Aid", "Clever Poultice", 194, own, none, {}), "read at 194: not taught at 194")
    t:ok(F.ProfNotTaught("First Aid", "Clever Poultice", 100, own, none, {}), "nor below")
    t:ok(not F.ProfNotTaught("First Aid", "Clever Poultice", 194 + ns.recipeSources.RECHECK, own, none, {}), "asked again once your skill is well past it")
    t:ok(F.ProfNotTaught("First Aid", "Clever Poultice", 194, { profLacks = {} }, own, {}), "one shared with Flow counts too")
    t:ok(not F.ProfNotTaught("First Aid", "Clever Poultice", 194, own, none,
        { ["First Aid"] = { rows = { { name = "Clever Poultice", state = "unavailable" } } } }), "a list of yours that has it wins")
    local lines = F.ShareLines({ profLacks = own.profLacks })
    local found
    for _, l in ipairs(lines) do if l == "P|First Aid|Clever Poultice|194" then found = true end end
    t:ok(found, "shared as P|profession|recipe|skill (tools\\share-facts.ps1)")
    t:ok(F.Shared().profLacks ~= nil, "what came with Flow has a place for them")

    local H = ns.heldMats
    t:eq(H.LearnState(194, nil, nil, false, nil, true), "nowhere", "a lack with no list read: not sent to ask")
    t:eq(H.LearnState(194, nil, nil, false, nil, false), "unseen", "no lack, no list: still asked")
    t:eq(H.LearnState(194, { state = "available", skill = 190 }, nil, false, nil, true), "trainer", "a row of a list you read wins over a lack")
    local ctx = { rank = 194, known = {}, have = have, vendor = function(id) return id == THREAD end,
                  lacks = function(name) return name == "Clever Poultice" end }
    local _, n, _, asked = H.ToLearn(BOOK, ctx)
    t:ok(n == 2 and asked[1] == "Leather Tourniquet", "the recipe a trainer doesn't teach isn't counted: " .. table.concat(asked, ", "))
end)

ns:Register("test", "event: an empty class trainer window is your class trainer's answer", function(t)
    local TR, T = ns.trainer, ns.trainerAdvice
    t:ok(TR.EmptyIsClass("Turak", "class:DRUID", "DRUID", {}, false, false), "by its title, Druid Trainer")
    t:ok(TR.EmptyIsClass("Turak", nil, "DRUID", { "Turak" }, false, false), "or by its name among your class's trainers")
    t:ok(not TR.EmptyIsClass("Turak", "class:DRUID", "DRUID", {}, true, false), "not a profession trainer")
    t:ok(not TR.EmptyIsClass("Turak", "class:DRUID", "DRUID", {}, false, true), "not a window that hides what you can learn now")
    t:ok(not TR.EmptyIsClass("Kar", "Riding", "DRUID", { "Turak" }, false, false), "not another trainer")
    local db = ns.db.trainer
    local npc, services, seenAt = db.npc, db.services, db.seenAt
    local ok, err = pcall(function()
        local line
        with(ns.facts, "TrainerRead", function() return 2 end, function()
            with(ns.nav, "RequestCollect", function() end, function()
                line = TR.Take("Turak", {}, 30, "DRUID", {})
            end)
        end)
        t:ok(type(db.services) == "table" and #db.services == 0 and db.seenAt == 30 and db.npc == "Turak", "the empty list is kept, read at 30")
        t:ok(line and line:find("0 lesson(s) listed", 1, true) ~= nil, "the log says so: " .. tostring(line))
        t:ok(T.TrainerLacks("Cure Poison", db.services, db.seenAt, 30), "a class-list spell due by 30 that it didn't list isn't advised")
        t:ok(not T.TrainerLacks("Cure Poison", db.services, db.seenAt, 32), "one due after the level it was read at is still advised")
    end)
    db.npc, db.services, db.seenAt = npc, services, seenAt
    if not ok then error(err, 0) end
end)
