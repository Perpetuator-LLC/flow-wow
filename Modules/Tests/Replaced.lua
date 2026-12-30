-- Self-tests: a spell that takes another's place counts as having the one it replaced (Rotation/Replaced.lua).
-- "I already have Bear Form ... I just got Dire, so I'm not sure why it's telling me to get Bear Form."
-- They hold for any player: the druid's own list at level 1, with Flow's functions stood in for, never the game's.
local _, ns = ...

local BEAR, DIRE = "Bear Form", "Dire Bear Form"
local function none() end

-- Runs fn with these fields of Flow's own set ({ table, key, value }), all put back after.
local function with(sets, fn)
    local old = {}
    for i, s in ipairs(sets) do old[i] = rawget(s[1], s[2]); s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #sets, 1, -1 do sets[i][1][sets[i][2]] = old[i] end
    if not ok then error(err, 0) end
end
-- fn as a druid of a level that has the whole list: known: the spellbook; o.quests: { [id] = true } done;
-- o.teaches: what the game says a quest teaches; o.services: what the trainer listed.
local function asDruid(known, o, fn)
    local list = {}
    for i, s in ipairs(ns:Get("classSpells", o.class or "DRUID")) do
        list[i] = {}
        for k, v in pairs(s) do list[i][k] = v end
        list[i].level = 1
    end
    local get, Q = ns.Get, ns.quests
    with({
        { ns, "Get", function(self, kind, key) if kind == "classSpells" then return list end return get(self, kind, key) end },
        { ns, "Log", none },
        { ns.rotation, "KnownSpells", function() return known end },
        { ns.newSpell, "BaseName", none },
        { ns.talents, "Read", function() return {}, 0 end },
        { ns.facts, "TalentSpell", function() return false end },
        { ns.facts, "NotTaught", function() return false end },
        { ns.classQuests, "Teaches", function() return o.teaches end },
        { Q, "IsCompleted", function(_, id) return o.quests ~= nil and o.quests[id] == true end },
        { ns.db, "trainer", { npc = "Flow Test Trainer", seenAt = o.services and UnitLevel("player") or nil, services = o.services } },
        { ns.trainerAdvice, "quiet", ns.trainerAdvice.quiet },
    }, fn)
end
-- The trainer's advice, asked for once: gives a function for the line that starts with `start`, or nil.
local function advice()
    local items = ns:Get("advisor", "trainer").check()
    return function(start)
        for _, it in ipairs(items) do
            if it.text:sub(1, #start) == start then return it end
        end
    end
end

ns:Register("test", "trainer: with Dire Bear Form nobody is sent for Bear Form, and nothing waits for it", function(t)
    asDruid({}, {}, function()
        local line = advice()
        t:ok(line("Get Bear Form") ~= nil, "neither: Bear Form's class quest is advised")
        local maul = line("Maul: after Bear Form")
        t:ok(maul and maul.waitsFor == BEAR, "neither: Maul waits for it")
    end)
    for name, known in pairs({ ["Dire only"] = { [DIRE] = true }, both = { [BEAR] = true, [DIRE] = true }, ["Bear only"] = { [BEAR] = true } }) do
        asDruid(known, {}, function()
            local line = advice()
            t:eq(line("Get Bear Form"), nil, name .. ": no 'Get Bear Form'")
            for _, spell in ipairs({ "Maul", "Swipe", "Bash", "Growl", "Enrage", "Demoralizing Roar", "Frenzied Regeneration" }) do
                local it = line("Get " .. spell)
                t:ok(it and it.goalKey == "train:class" and not it.waitsFor, name .. ": " .. spell .. " is one to train")
            end
            t:eq(line("Get Dire Bear Form") ~= nil, not known[DIRE], name .. ": Dire Bear Form is advised only until you have it")
        end)
    end
end)

ns:Register("test", "trainer: ranks of the bear spells aren't held back by Dire Bear Form, a replaced spell's are", function(t)
    local services = {
        { name = "Swipe", sub = "", category = "available", modern = true, level = 1, cost = 700 },
        { name = "Maul", sub = "", category = "available", modern = true, level = 1, cost = 500 },
        { name = "Cure Poison", sub = "", category = "available", modern = true, level = 1, cost = 300 },
    }
    asDruid({ [DIRE] = true, Maul = true, ["Abolish Poison"] = true }, { services = services }, function()
        local line = advice()
        local swipe, maul = line("Train Swipe"), line("Train Maul")
        t:ok(swipe and swipe.cost == 700, "Swipe, not known yet: trained, with its price")
        t:ok(maul and maul.cost == 500, "Maul's next rank too")
        t:eq(line("Train Cure Poison"), nil, "Abolish Poison does all Cure Poison did: not paid for")
    end)
    asDruid({}, { services = services }, function()
        local line = advice()
        t:ok(line("Swipe: after Bear Form") ~= nil, "no bear form at all: Swipe waits")
        t:ok(line("Train Cure Poison") ~= nil, "and Cure Poison is one to train")
    end)
end)

ns:Register("test", "trainer: a class quest you've done has given its spell, unless the game says it teaches another", function(t)
    asDruid({}, { quests = { [6002] = true } }, function()
        local line = advice()
        t:eq(line("Get Bear Form"), nil, "Body and Heart is done, the game says nothing: yours")
        t:ok(line("Get Maul") ~= nil, "and Maul doesn't wait")
    end)
    asDruid({}, { quests = { [6002] = true }, teaches = { [BEAR] = true, Growl = true } }, function()
        local line = advice()
        t:eq(line("Get Bear Form"), nil, "the game says it teaches Bear Form: yours")
    end)
    asDruid({}, { quests = { [6002] = true }, teaches = { Wrath = true } }, function()
        local line = advice()
        t:ok(line("Get Bear Form") ~= nil, "the game says it teaches something else: still to get")
    end)
    local RP = ns.replaced
    local guessed = { spell = "Cat Form", quest = { 1 }, questFromData = true }
    t:ok(not RP.QuestGave(guessed, function() return true end, none), "a quest Flow guessed from its level: only by the game's word")
    t:ok(RP.QuestGave(guessed, function() return true end, function() return { ["Cat Form"] = true } end), "with it: yours")
end)

ns:Register("test", "route: no class quest step for a replaced form, and what needs it can go ahead", function(t)
    local Q = ns.quests
    local function steps()
        local out = {}
        for _, e in ipairs(Q:ClassQuestSteps()) do out[e.spell] = true end
        return out
    end
    local source = { { Q, "Source", function() return { get = none } end } }
    asDruid({ [DIRE] = true }, {}, function() with(source, function()
        local s = steps()
        t:ok(not s[BEAR], "Dire Bear Form: none for Bear Form")
        t:ok(s["Aquatic Form"], "one for Aquatic Form, which you don't have")
        t:ok(ns:Get("need", "spell").met(BEAR), "a step that needs Bear Form isn't held")
    end) end)
    asDruid({}, {}, function() with(source, function() t:ok(steps()[BEAR], "neither: Bear Form's quest is a step") end) end)
end)

ns:Register("test", "replaced: the pairs are sound, and a class's list changes nothing for another", function(t)
    local RP = ns.replaced
    local paladin = ns:Get("classSpells", "PALADIN")
    local have, past = RP.With({ [DIRE] = true, Purify = true }, paladin)
    t:ok(have[DIRE] and have.Purify and not have[BEAR] and next(past) == nil, "a paladin's list knows nothing of bears")
    t:ok(RP.With({ Cleanse = true }, paladin).Purify, "Cleanse stands for Purify")
    t:ok(not RP.With({ Purify = true }, paladin).Cleanse, "never the other way round")
    -- (One replaced in its turn, and a base spell the game names.)
    local list = { { spell = "A", replacedBy = { "B" } }, { spell = "B", replacedBy = { "C" } }, { spell = "D" } }
    have, past = RP.With({ C = true }, list, { D = true })
    t:ok(have.A and have.B and past.A == "C" and have.D and not past.D, "through a chain, and by the game's base spell")
    local n = 0
    for class, spells in ns:Each("classSpells") do
        for old, news in pairs(RP.PairsOf(spells)) do
            n = n + 1
            for _, new in ipairs(news) do
                t:ok(new ~= old and not RP.NowFor(new, { [old] = true }, RP.PairsOf(spells)), class .. ": " .. new .. " takes " .. old .. "'s place, not both")
            end
        end
    end
    t:ok(n >= 6, "pairs listed: " .. n)
end)

ns:Register("test", "buttons: what you chose for Bear Form works in Dire Bear Form", function(t)
    local RP, P, S, FS, E = ns.replaced, ns.buttonPins, ns.situations, ns.formSpells, ns.rotation
    local druid = RP.PairsOf(ns:Get("classSpells", "DRUID"))
    local store = {
        [1] = { key = { ["Bear Form|fight"] = { spell = "Maul" } }, shift = { ["none|calm"] = { spell = BEAR } } },
        [2] = { key = { ["Bear Form|fight"] = { spell = "Bash" }, ["Dire Bear Form|fight"] = { spell = "Swipe" } },
                ctrl = { ["Bear Form|calm"] = { flow = true }, ["Cat Form|fight"] = { spell = "Rake" } },
                alt = { ["Bear Form|fight"] = { spell = "Swipe" } } },
    }
    local off = { ["Bear Form|calm"] = true, ["Cat Form|calm"] = true }
    t:eq(RP.MoveAll(store, off, { [BEAR] = true, [DIRE] = true }, druid), 0, "you still have Bear Form: nothing moves")
    t:eq(RP.MoveAll(store, off, { [BEAR] = true }, druid), 0, "nor without Dire Bear Form")
    t:ok(RP.MoveAll(store, off, { [DIRE] = true }, druid) > 0, "Bear Form gone, Dire Bear Form there: they move")
    local key = "Dire Bear Form|fight"
    t:eq(store[1].key[key] and store[1].key[key].spell, "Maul", "button 1's key: Maul")
    t:eq(store[1].shift["none|calm"].spell, DIRE, "the press that cast Bear Form casts Dire Bear Form")
    t:eq(store[2].key[key].spell, "Swipe", "what you chose for Dire Bear Form itself stays")
    t:eq(store[2].alt[key], nil, "and Swipe isn't on a second press there")
    t:ok(store[2].ctrl["Dire Bear Form|calm"].flow and store[2].ctrl["Cat Form|fight"].spell == "Rake", "\"Flow's default\" too; Cat Form's is as it was")
    t:ok(off["Dire Bear Form|calm"] and not off["Bear Form|calm"] and off["Cat Form|calm"], "\"Use Flow's choices\" goes with its form")
    t:eq(RP.MoveAll(store, off, { [DIRE] = true }, druid), 0, "a second time: nothing left to move")
    -- They can be cast there.
    local abil = FS.FormAbilities("DRUID")
    t:eq(abil.Maul, BEAR, "Maul is Bear Form's")
    t:eq(abil[DIRE], nil, "Dire Bear Form is a form, not an ability of Bear Form: cast from anywhere")
    local oldAbil, oldKnows = FS.FormAbilities, E.Knows
    with({ { FS, "FormAbilities", function() return abil end }, { E, "Knows", function() return true end } }, function()
        local can = P.UsableNow()
        t:ok(can({ spell = "Maul" }, DIRE) and can({ spell = "Maul" }, BEAR), "a press with Maul works in both")
        t:ok(not can({ spell = "Maul" }, "Cat Form") and not can({ spell = "Maul" }, nil), "not as a cat or as yourself")
        t:ok(can({ spell = DIRE }, nil) and can({ spell = DIRE }, "Cat Form"), "a press with Dire Bear Form works out of it")
    end)
    t:ok(FS.FormAbilities == oldAbil and E.Knows == oldKnows, "put back")
    t:ok(S.CastableOf(true, nil, BEAR, DIRE, false, true, false, false), "Flow Buttons lists it as castable there")
    t:ok(not S.CastableOf(true, nil, DIRE, BEAR, false, true, false, false), "an ability of the new form isn't the old one's")
    t:ok(not FS.DropsOf({ spell = "Enrage", kind = "other" }, DIRE, false, nil, BEAR), "Enrage doesn't take you out of Dire Bear Form")
    t:ok(FS.DropsOf({ spell = "Regrowth", kind = "heal" }, DIRE, false, nil, nil), "a heal does")
end)

ns:Register("test", "facts: a spell a trainer has listed is never one 'no trainer has'", function(t)
    local F = ns.facts
    local facts = {
        spells = { DRUID = { [DIRE] = { name = DIRE, level = 40, cost = 9000 }, ["Rake (Rank 2)"] = { name = "Rake", level = 32 } } },
        lacks = { DRUID = { [DIRE] = 40, ["Tiger's Fury"] = 40 }, WARLOCK = { Corruption = 4 } }, first = {},
    }
    t:eq(table.concat(F.TakeBack(facts), ", "), "DRUID: Dire Bear Form", "noted before: taken back")
    t:ok(facts.lacks.DRUID["Tiger's Fury"] == 40 and facts.lacks.WARLOCK.Corruption == 4, "the ones no trainer listed stay")
    -- The moment you buy it: the trainer's list no longer has it, and your spellbook doesn't yet.
    with({ { ns.db, "facts", facts }, { ns, "Log", none } }, function()
        F.TrainerRead("DRUID", { { name = "Rake", sub = "Rank 3", level = 40, cost = 100 } }, 40, { Wrath = true, ["Abolish Poison"] = true })
        t:eq(facts.lacks.DRUID[DIRE], nil, "bought just now: not noted")
        t:eq(facts.lacks.DRUID["Cure Poison"], nil, "Cure Poison with Abolish Poison: not missing either")
        t:eq(facts.lacks.DRUID.Innervate, 40, "one no trainer ever listed: noted as before")
        facts.lacks.DRUID.Starfire = 40
        F.TrainerRead("DRUID", { { name = "Starfire", sub = "", level = 20, cost = 100 } }, 40, {})
        t:eq(facts.lacks.DRUID.Starfire, nil, "listed after all: taken back at once")
    end)
end)

ns:Register("test", "spells: your word on the old spell holds for the new one, and a swap is said in the log", function(t)
    local NS = ns.newSpell
    with({ { ns.db.spellbar, "muted", { [BEAR] = true } } }, function()
        t:ok(NS.Muted(BEAR) and NS.Muted(DIRE), "\"not on my bars\" for Bear Form: Dire Bear Form too")
        t:ok(not NS.Muted("Cat Form") and not NS.Muted(nil), "no other")
    end)
    t:eq(NS.SwapLine({ [BEAR] = true, Wrath = true }, { [DIRE] = true, Wrath = true }, { DIRE }), "Bear Form left your spellbook as Dire Bear Form came", "said")
    t:eq(NS.SwapLine({ Wrath = true }, { Wrath = true, [DIRE] = true }, { DIRE }), nil, "nothing left: nothing to say")
    t:eq(NS.SwapLine({ Wrath = true, Rake = true }, { Wrath = true }, {}), nil, "gone for a moment in another form: nothing new, nothing to say")
end)
