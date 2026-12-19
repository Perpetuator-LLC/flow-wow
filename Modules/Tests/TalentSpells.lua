-- Self-tests: a spell a talent teaches says nothing until you take the talent (0.35.1032).
-- "It says Insect Swarm after you take its talent ... it should tell me that after I've done that."
local _, ns = ...

-- The advisor's trainer check with a made-up trainer line, talent sheet, spellbook and fact:
-- only Flow's own functions are stood in for, and all of it is put back.
local SPELL = "Flow Test Swarm"
local function advise(nodes, known, fact)
    local tr, R, TL, F = ns.db.trainer, ns.rotation, ns.talents, ns.facts
    local saved = { services = tr.services, seenAt = tr.seenAt, npc = tr.npc }
    local oldKnown, oldRead, oldFact = R.KnownSpells, TL.Read, F.TalentSpell
    local oldQuiet = ns.trainerAdvice.quiet
    tr.services = { { name = SPELL, sub = "", category = "unavailable", modern = true, level = 1, cost = 100 } }
    tr.seenAt, tr.npc = UnitLevel("player"), "Flow Test Trainer"
    R.KnownSpells = function() return known end
    TL.Read = function() return nodes, 0 end
    F.TalentSpell = function(_, name) return fact and name == SPELL or false end
    local ok, items = pcall(ns:Get("advisor", "trainer").check)
    local quiet = ns.trainerAdvice.quiet
    tr.services, tr.seenAt, tr.npc = saved.services, saved.seenAt, saved.npc
    R.KnownSpells, TL.Read, F.TalentSpell = oldKnown, oldRead, oldFact
    ns.trainerAdvice.quiet = oldQuiet
    if not ok then error(items, 0) end
    local lines = {}
    for _, it in ipairs(items or {}) do
        if (it.text or ""):find(SPELL, 1, true) then lines[#lines + 1] = it end
    end
    return lines, quiet
end
local function has(list, name)
    for _, n in ipairs(list or {}) do if n == name then return true end end
    return false
end

ns:Register("test", "trainer: a talent's spell has no line until you take the talent, then one to train it", function(t)
    -- Not taken: no advice, no "after" line, nothing for the trainer step; kept quiet instead.
    local lines, quiet = advise({ { name = SPELL, rank = 0 } }, {}, false)
    t:eq(#lines, 0, "talent not taken: no line (" .. tostring(lines[1] and lines[1].text) .. ")")
    t:ok(has(quiet, SPELL), "and it's listed as kept quiet, for the diagnostics")
    -- Taken: the spell is yours, the trainer has its next rank: train it.
    lines = advise({ { name = SPELL, rank = 1 } }, { [SPELL] = true }, false)
    t:ok(#lines == 1 and lines[1].goalKey == "train:class" and not lines[1].waitsFor,
        "talent taken: 'Train ...' at your class trainer (" .. tostring(lines[1] and lines[1].text) .. ")")
    -- The sheet can't be read, but a trainer showed it red for its talent (a fact): quiet until you know it.
    lines = advise({}, {}, true)
    t:eq(#lines, 0, "no talent sheet, a fact says it's a talent's: no line")
    lines = advise({}, { [SPELL] = true }, true)
    t:ok(#lines == 1 and lines[1].goalKey == "train:class", "and once it's in your spellbook: train it")
    -- Neither a talent nor a fact: as before, a line saying Flow can't tell why it was red.
    lines = advise({}, {}, false)
    t:ok(#lines == 1 and lines[1].waitsFor ~= nil, "not a talent Flow knows of: still says it waits")
end)

ns:Register("test", "trainer: the talent gate reads the sheet, then what the trainer says it needs, then the facts", function(t)
    local T = ns.trainerAdvice
    local nodes = { { name = "Insect Swarm", rank = 0 }, { name = "Feral Charge", rank = 1 } }
    t:eq(T.TalentGate("Insect Swarm", nodes, {}), "untaken", "on the sheet, no points: untaken")
    t:eq(T.TalentGate("Feral Charge", nodes, {}), "taken", "a point in it: taken")
    t:eq(T.TalentGate("Wrath", nodes, {}), nil, "not a talent")
    t:eq(T.TalentGate("Swarm Two", nodes, {}, false, "Insect Swarm"), "untaken", "what the trainer says it needs is an untaken talent")
    t:eq(T.TalentGate("Lacerate", {}, {}, true), "untaken", "no sheet, a fact, not known: untaken")
    t:eq(T.TalentGate("Lacerate", {}, { Lacerate = true }, true), "taken", "no sheet, a fact, known: taken")
    t:ok(T.Gated("Insect Swarm", nodes, {}), "gated while untaken and unknown")
    t:ok(not T.Gated("Insect Swarm", nodes, { ["Insect Swarm"] = true }), "never once you know the spell")
    t:ok(T.TalentTip(0, true):find("only after you take it", 1, true) ~= nil, "Flow Talents' tooltip says when it'll be mentioned")
    t:ok(T.TalentTip(1, true) ~= nil and T.TalentTip(0, false) == nil, "taken: its ranks; nothing at the trainer: no words")
    local ok, lines = pcall(T.Lines)
    t:ok(ok and type(lines) == "table" and #lines >= 2, "the diagnostics' trainer section: " .. tostring(ok and lines[1] or lines))
end)

ns:Register("test", "trainer: a line red for its talent is kept as a fact and shared", function(t)
    local TR, F = ns.trainer, ns.facts
    local services = {
        { name = "Insect Swarm", category = "unavailable", level = 30 },
        { name = "Swarm Two", category = "unavailable", level = 30, needs = "Insect Swarm" },
        { name = "Starfire", category = "unavailable", level = 30 },            -- (red for another reason)
        { name = "Lacerate", category = "unavailable", level = 40 },            -- (above your level)
        { name = "Feral Charge", category = "unavailable", level = 20 },        -- (you know it)
        { name = "Moonfire", category = "available", level = 30 },
    }
    local nodes = { { name = "Insect Swarm", rank = 0 }, { name = "Lacerate", rank = 0 }, { name = "Feral Charge", rank = 1 } }
    local got = TR.TalentGated(services, nodes, 35, { ["Feral Charge"] = true })
    t:eq(table.concat(got, ","), "Insect Swarm,Swarm Two", "red at your level for a talent (itself, or what it needs)")
    local into = {}
    t:ok(F.NoteTalentSpell(into, "DRUID", "Insect Swarm"), "new fact")
    t:ok(not F.NoteTalentSpell(into, "DRUID", "Insect Swarm"), "once")
    t:ok(F.TalentSpell("DRUID", "Insect Swarm", { talentSpells = into }, {}), "read back")
    t:ok(not F.TalentSpell("DRUID", "Moonfire", { talentSpells = into }, {}), "not another")
    t:ok(F.TalentSpell("DRUID", "Insect Swarm", {}, { talentSpells = into }), "from what came with Flow too")
    local share = F.ShareLines({ talentSpells = into }, {})
    t:ok(has(share, "T|DRUID|Insect Swarm"), "shared as a T line: " .. table.concat(share, " / "))
end)
