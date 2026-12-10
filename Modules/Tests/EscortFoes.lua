-- Self-tests for escorts waiting until you're strong enough (0.35.869: Quests/EscortFoes.lua). Same harness
-- as Modules/Tests.lua; nothing of the game's is stood in for, and the saved table they touch is put back.
--
-- "Flow told me to accept Bodyguard for Hire (level 35). About a football field down the road a bunch of
-- level 37s and 40s spawned and smashed me. We're going to have to be a higher level before we do that."

local _, ns = ...

ns:Register("test", "escorts: planned from their own level, solo, and held with the reason", function(t)
    local EF = ns.escortFoes
    t:eq(EF.Need(35, nil), 35, "nothing known: the quest's own level (no slack above you)")
    local text, need = EF.Held(35, nil, 33, false)
    t:ok(text and need == 35 and text:find("level 35 escort", 1, true) and text:find("back on the route at level 35", 1, true),
        "a level 33 on a level 35 escort: held, and says why: " .. tostring(text))
    t:eq(EF.Held(35, nil, 35, false), nil, "at its level: planned")
    t:eq(EF.Held(35, nil, 33, true), nil, "in a group: yours to judge")
    -- What attacked it.
    local foe = { hi = 40, name = "Test Ambusher" }
    t:eq(EF.Need(35, foe), 38, "attacked by level 40: planned from 38")
    text, need = EF.Held(35, foe, 35, false)
    t:ok(text and need == 38 and text:find("attacked by level 40 (Test Ambusher)", 1, true), "held by what attacked it: " .. tostring(text))
    t:eq(EF.Need(35, { hi = 36 }), 35, "weaker attackers never lower it below the quest's level")
    -- On a step.
    local g = { key = "pickup:987654850", text = "Accept: Test Escort", details = {} }
    local was = ns.db.facts.escortFoes
    ns.db.facts.escortFoes = { [987654850] = { hi = 200, name = "Test Giant" } }
    local okH, held = pcall(EF.Hold, g, 987654850, 1)
    ns.db.facts.escortFoes = was
    if IsInGroup and IsInGroup() then
        t:ok(okH and not held, "in a group now: not held")
    else
        t:ok(okH and held and g.blockedBy and g.blockedBy:find("attacked by level 200 (Test Giant)", 1, true) and g.heldAt == 198,
            "a step held with the reason: " .. tostring(g.blockedBy))
    end
    local already = { key = "pickup:1", blockedBy = "not offered", details = {} }
    t:ok(not EF.Hold(already, 987654850, 999), "a step held for another reason keeps it")
end)

ns:Register("test", "escorts: the strongest attacker is kept for each escort and shared", function(t)
    local EF, F = ns.escortFoes, ns.facts
    local store = {}
    t:ok(EF.Note(store, 987654851, 37, "Raider", 33), "the first attacker is kept")
    t:ok(EF.Note(store, 987654851, 40, "Brute", 33), "a stronger one replaces it")
    t:ok(not EF.Note(store, 987654851, 38, "Other", 33), "a weaker one doesn't")
    t:eq(store[987654851].hi, 40, "level 40 kept")
    t:ok(EF.Note(store, 987654852, -1, "Boss", 33) and store[987654852].hi == 33 + EF.SKULL, "a ?? enemy counts as far above you")
    t:ok(not EF.Note(store, 987654853, "x", "Bad", 33), "no level: nothing")
    local lines = {}
    for _, l in ipairs(F.ShareLines({ escortFoes = store })) do lines[l] = true end
    t:ok(lines["A|987654851|40|Brute"], "shared as an A line")
    t:eq(EF.Of(987654851, store, { [987654851] = { hi = 44 } }).hi, 44, "a stronger shared one wins")
    t:eq(EF.Of(987654851, store, {}).hi, 40, "yours alone")
    t:ok(pcall(EF._NoteUnit, "target"), "a unit with no escort in the fight: nothing, no error")
    t:ok(pcall(EF.ActiveEscorts), "the escorts in your log can be read on this client")
    t:ok(pcall(EF.Lines), "its diagnostics build")
end)
