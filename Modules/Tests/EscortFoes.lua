-- Self-tests for escorts waiting until you're strong enough (0.35.869: Quests/EscortFoes.lua). Same harness
-- as Modules/Tests.lua; nothing of the game's is stood in for, and the saved table they touch is put back.
--
-- "About a football field down the road a bunch of level 37s and 40s spawned and smashed me" (on the level 38
-- Gizelton Caravan, 0.35.870's diagnostics showed). An escort waits only once its attackers are known.

local _, ns = ...

ns:Register("test", "escorts: held, solo, below what attacked them, and only then", function(t)
    local EF = ns.escortFoes
    -- (0.35.870) Nothing known: no hold (the Quest levels setting decides, as for any quest: the player is
    -- happy to take a level 35 escort at 33).
    t:eq(EF.Need(nil), nil, "nothing known: no level of its own")
    t:eq(EF.Held(nil, 33, false), nil, "a level 33 on an escort nothing has attacked yet: not held")
    local foe = { hi = 40, name = "Test Ambusher" }
    t:eq(EF.Need(foe), 38, "attacked by level 40: waits for 38")
    local text, need = EF.Held(foe, 35, false)
    t:ok(text and need == 38 and text:find("attacked by level 40 (Test Ambusher)", 1, true) and text:find("back on the route at level 38", 1, true),
        "held by what attacked it: " .. tostring(text))
    t:eq(EF.Held(foe, 38, false), nil, "within 2 levels of it: planned")
    t:eq(EF.Held(foe, 33, true), nil, "in a group: yours to judge")
    -- On a step.
    local g = { key = "pickup:987654850", text = "Accept: Test Escort", details = {} }
    local was = ns.db.facts.escortFoes
    ns.db.facts.escortFoes = { [987654850] = { hi = 200, name = "Test Giant" } }
    local okH, held = pcall(EF.Hold, g, 987654850)
    ns.db.facts.escortFoes = was
    if IsInGroup and IsInGroup() then
        t:ok(okH and not held, "in a group now: not held")
    else
        t:ok(okH and held and g.blockedBy and g.blockedBy:find("attacked by level 200 (Test Giant)", 1, true) and g.heldAt == 198,
            "a step held with the reason: " .. tostring(g.blockedBy))
    end
    local already = { key = "pickup:1", blockedBy = "not offered", details = {} }
    t:ok(not EF.Hold(already, 987654850), "a step held for another reason keeps it")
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
