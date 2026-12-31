-- Self-tests for a fight in a group (Modules/Fight/GroupFight.lua) and what a cat is told in one (Classes/Druid/Rotation.lua),
-- 26.53.84. Same harness as Modules/Tests.lua. The form, the energy, the enemies and the people are Flow's own functions
-- stood in for, never the game's.

local _, ns = ...
local with = ns.tests.With
local A = ns.api

-- Several stood in for at once: { { table, name, value }, ... }
local function stand(list, fn, i)
    i = i or 1
    local s = list[i]
    if not s then return fn() end
    with(s[1], s[2], s[3], function() stand(list, fn, i + 1) end)
end

local COST = { Claw = 45, Rake = 40, Shred = 60, ["Ferocious Bite"] = 35, Rip = 30, Cower = 20, ["Faerie Fire"] = 0, Ravage = 60 }
local CAT = { "Claw", "Rake", "Shred", "Ferocious Bite", "Rip", "Cower", "Faerie Fire", "Ravage", "Dire Bear Form", "Bear Form", "War Stomp",
    "Regrowth", "Healing Touch", "Rejuvenation", "Nature's Grasp" }
local TANK, HEALER, ROGUE = { kind = "tank", class = "PALADIN" }, { kind = "healer", class = "PRIEST" }, { kind = "melee", class = "ROGUE" }

-- One look at a fight with the druid's real rotation. o: { form ("none": yourself), energy, points, on (your effects on the target),
-- attackers, onYou, group (false: alone), units, me (your kind), assigned, role, target (true: it's on you), hurt, low, knows,
-- costs, kind (of fight), ttd, held (what the key holds), behind (the game said you aren't) } -> the advice
local function look(o)
    local E, GF = ns.rotation, ns.groupFight
    local def, knows, costs = ns:Get("rotation", "DRUID"), {}, setmetatable(o.costs or {}, { __index = COST })
    for _, s in ipairs(o.knows or CAT) do knows[s] = true end
    local energy, on, form = o.energy or 100, o.on or {}, o.form or "Cat Form"
    if form == "none" then form = nil end
    local ctx = { hostile = true, inCombat = true, attackers = o.attackers or 1, onYou = o.onYou or 0, inGroup = o.group ~= false,
        fightType = o.kind or "elite", hp = 0, maxHp = 0, hpPct = 1, dtps = 0, selfTTD = math.huge, targetTTD = o.ttd or math.huge,
        latency = 0, role = o.role or "dps", lowHealth = o.low or false, engine = E }
    local function usable(s)
        local short = form == "Cat Form" and energy < (costs[s] or 0)
        return not short, short
    end
    local out
    stand({
        { E, "Definition", function() return def end }, { E, "Knows", function(_, s) return knows[s] == true end },
        { E, "Ready", function(_, s) return knows[s] == true and (usable(s)) end }, { E, "GroupUnits", function() return o.units or { HEALER, TANK, ROGUE } end },
        { E, "Context", function() return ctx end }, { E, "hurt", o.hurt or 0 }, { E, "HealStep", function() return nil end },
        { E, "TargetCasting", function() return nil end }, { E, "Dispel", function() return nil end }, { E, "EngageStep", function() return nil end },
        { E, "Stealthed", function() return false end }, { E, "OnEnergy", function() return form == "Cat Form" end },
        { E, "lastCtx", nil }, { E, "lastEarlyLog", nil }, { E, "overwhelmedSaid", nil }, { ns, "Log", function() end },
        { ns.cast, "Held", function() return { spell = o.held or "Claw" } end },
        { ns.tankHeal, "Me", function(d) return { class = "DRUID", kind = o.me or "melee", assigned = o.assigned, role = o.role or "dps", forms = d.tankForms, form = form } end },
        { GF, "TargetOnYou", function() return o.target or false end }, { GF, "notBehind", o.behind or false },
        { ns.powerBar, "CostOf", function(s) return { known = costs[s] } end },
        { A, "Form", function() return form end }, { A, "Buff", function() return false, 0 end }, { A, "Debuff", function(_, s) return on[s] == true, on[s] and 5 or 0 end },
        { A, "IsCurrent", function() return true end }, { A, "ComboPoints", function() return o.points or 0 end }, { A, "Usable", usable },
        { A, "Cooldown", function() return 0 end }, { A, "InRange", function() return true end }, { A, "LossOfControl", function() return nil end },
    }, function()
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)
        GF.Forget()
        out = E:Choose()
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)
        GF.Forget()
    end)
    return out, out and out.spell or "nothing"
end
local function says(t, want, o, msg)
    local _, got = look(o)
    t:eq(got, want, msg)
end

ns:Register("test", "cat: Rake first, Faerie Fire while the energy comes back, then Claw", function(t)
    for _, kind in ipairs({ "normal", "aoe", "elite", "boss" }) do
        says(t, "Rake", { kind = kind }, kind .. ": neither is on it: Rake")
        says(t, "Faerie Fire", { kind = kind, on = { Rake = true }, energy = 60 }, kind .. ": Rake is on: Faerie Fire")
        says(t, "Claw", { kind = kind, on = { Rake = true, ["Faerie Fire"] = true } }, kind .. ": both on: Claw")
        says(t, "Rake", { kind = kind, on = { ["Faerie Fire"] = true } }, kind .. ": Rake ran out: again")
    end
    says(t, "Faerie Fire", { energy = 10 }, "no energy for Rake: Faerie Fire costs none")
    says(t, "Ferocious Bite", { points = 5, kind = "aoe" }, "five points: the bite before either")
    says(t, "Rip", { points = 5, on = { Rake = true } }, "a long fight: Rip")
    says(t, "Claw", { knows = { "Claw" } }, "level 20, Claw only: Claw")
    says(t, "Claw", { ttd = 2 }, "dead in 2 seconds: no bleed, no Faerie Fire")
    says(t, "Rake", { ttd = 4 }, "in 4: one tick makes Rake worth it")
    says(t, "Claw", { ttd = 4, on = { Rake = true } }, "but not Faerie Fire")
    t:ok(ns.DruidRake(true, nil) and not ns.DruidRake(false, nil), "how long it lives isn't known: by the bleed alone")
end)

ns:Register("test", "cat: with no energy the next one is named, but not what the key shows already", function(t)
    local on = { ["Faerie Fire"] = true }
    local s, name = look({ energy = 10, on = on })
    t:eq(name, "Rake", "Rake is next")
    t:ok(s and s.waiting and s.reason:find("energy", 1, true) ~= nil, "and says it waits for energy")
    says(t, "nothing", { energy = 10, on = { Rake = true, ["Faerie Fire"] = true } }, "Claw is next: the key shows it, greyed")
    says(t, "Claw", { energy = 10, on = { Rake = true, ["Faerie Fire"] = true }, held = "Ravage" }, "the key holds another: Claw is named")
    says(t, "Ferocious Bite", { energy = 20, points = 5, on = { Rake = true, ["Faerie Fire"] = true }, kind = "aoe" }, "five points: the bite is next")
end)

ns:Register("test", "rotation: a spell with patience shown 3 s and not cast steps aside for 12", function(t)
    local E, turns = ns.rotation, {}
    local shown, first, back = 0, nil, nil
    for i = 0, 200 do
        local yes = E.TakeTurn(turns, "X", 1000 + i / 10)
        if yes then shown = shown + 1 elseif not first then first = i / 10 end
        if yes and first and not back then back = i / 10 end
    end
    t:near(first, E.OW_PATIENCE, 0.21, "it steps aside after its patience")
    t:near(back - first, E.OW_REST, 0.21, "and is back after its rest")
    t:ok(E.TakeTurn(turns, "Y", 1005), "another spell has its own")
    -- A look now and then (other advice in between) isn't time it was shown.
    turns = {}
    for i = 0, 9 do t:ok(E.TakeTurn(turns, "X", 1000 + i * 2), "seen every 2 s: still offered") end
    -- Your cast of it starts it over.
    with(E, "turns", { X = { shown = 0, rest = 9e9 } }, function()
        with(E, "Knows", function() return false end, function() with(E, "spent", E.spent, function() with(A, "SpellInfo", function(s) return s end, function()
            E.OnOwnCast("player", nil, "X")
        end) end) end)
        t:eq(E.turns.X, nil, "cast: its turn starts over")
    end)
end)

ns:Register("test", "in a group: several in the fight aren't several on you, and a damage dealer with a tank isn't told to turn bear", function(t)
    local done = { Rake = true, ["Faerie Fire"] = true }
    -- The Drowned City: four in the pull, all on the paladin.
    says(t, "Claw", { attackers = 4, onYou = 0, on = done, kind = "aoe" }, "four on the tank: Claw goes on")
    says(t, "Claw", { attackers = 4, onYou = 4, on = done, kind = "aoe" }, "four on you and a tank there: no bear")
    says(t, "Cower", { attackers = 4, onYou = 4, target = true, hurt = 5, on = done, kind = "aoe" }, "and hurting you: Cower")
    says(t, "Rejuvenation", { form = "none", attackers = 4, onYou = 4, knows = { "Rejuvenation", "Dire Bear Form", "Wrath" }, kind = "aoe" }, "no form: a heal that ticks")
    says(t, "Wrath", { form = "none", attackers = 4, onYou = 4, knows = { "Dire Bear Form", "Wrath" }, kind = "aoe" }, "and no bear after it")
    says(t, "Wrath", { form = "none", attackers = 4, onYou = 1, knows = { "War Stomp", "Nature's Grasp", "Wrath" }, kind = "aoe" }, "one on you, three on the tank: no stun, no roots")
    -- As before: alone, without a tank, and when you're the tank.
    says(t, "Dire Bear Form", { attackers = 4, onYou = 4, group = false, on = done, kind = "aoe" }, "alone: Bear Form")
    says(t, "Dire Bear Form", { attackers = 4, onYou = 0, group = false, on = done, kind = "aoe" }, "alone, all you're fighting count")
    says(t, "Dire Bear Form", { attackers = 4, onYou = 3, units = { HEALER, ROGUE }, on = done, kind = "aoe" }, "a group without a tank, three on you: Bear Form")
    says(t, "Dire Bear Form", { attackers = 4, onYou = 0, me = "tank", assigned = "TANK", on = done, kind = "aoe" }, "you're the tank, still a cat: Bear Form")
end)

ns:Register("test", "in a group: who counts as a tank, and how many are on you", function(t)
    local GF = ns.groupFight
    t:ok(GF.IsOn(3) and GF.IsOn(2), "it's on you")
    t:ok(not GF.IsOn(1) and not GF.IsOn(0) and not GF.IsOn(nil), "on somebody else, or not said")
    t:eq(GF.Count(5, 1, true, false), 1, "in a group: those on you")
    t:eq(GF.Count(5, 1, true, true), 5, "tanking: all of them")
    t:eq(GF.Count(5, 1, false, false), 5, "alone: all of them")
    t:eq(GF.Count(5, nil, true, false), 5, "not counted: as before")
    local forms = { ["Bear Form"] = true }
    t:ok(GF.IsTank({ kind = "tank" }), "the role you chose")
    t:ok(GF.IsTank({ kind = "melee", assigned = "NONE", role = "tank", forms = forms, form = "Cat Form" }), "none chosen: the one Flow plays you as")
    t:ok(not GF.IsTank({ kind = "melee", assigned = "DAMAGER", role = "tank", forms = forms, form = "Cat Form" }), "a tank by talents who came to deal damage isn't one")
    t:ok(GF.HasTank({ HEALER, TANK }) and not GF.HasTank({ HEALER, ROGUE }) and not GF.HasTank(nil), "a tank among the others")
    local info = ns.fight:Info()
    t:ok(type(info.attackers) == "number" and type(info.onYou) == "number" and info.onYou <= info.attackers, "both are counted, those on you among all")
end)

ns:Register("test", "cat: Cower only when your target is on you, hurts you, and somebody tanks", function(t)
    local C = ns.DruidCower
    t:ok(C({ inCombat = true, onYou = true, hurt = 5 }), "on you and hurting: yes")
    t:ok(C({ inCombat = true, onYou = true, hurt = 0, low = true }), "the low-health warning: yes")
    t:ok(not C({ inCombat = true, onYou = true, hurt = 1 }), "it only looked round: no")
    t:ok(not C({ inCombat = true, onYou = false, hurt = 30 }) and not C({ inCombat = true, onYou = nil, hurt = 30 }), "on somebody else, or not said: no")
    says(t, "Cower", { target = true, hurt = 5 }, "with a tank: Cower")
    says(t, "Rake", { target = true, hurt = 5, group = false }, "alone: as ever")
    says(t, "Rake", { target = true, hurt = 5, units = { HEALER, ROGUE } }, "nobody tanks: as ever")
    says(t, "Rake", { target = true, hurt = 5, me = "tank", assigned = "TANK" }, "you're the tank: as ever")
    says(t, "Rake", { target = true, hurt = 5, knows = { "Claw", "Rake" } }, "not learned yet: as ever")
end)

ns:Register("test", "cat: Shred in a fight only from behind, and only where it's more for the energy than Claw", function(t)
    local S = ns.DruidShred
    t:ok(not S({ group = true, onYou = false, shred = 60, claw = 45 }), "60 against 45: 2.3 a point of energy against 2.7: Claw")
    t:ok(S({ group = true, onYou = false, shred = 48, claw = 45 }), "made cheaper by the talent: Shred")
    t:ok(not S({ group = true, onYou = true, shred = 48, claw = 45 }), "it's on you, so it faces you: Claw")
    t:ok(not S({ group = true, onYou = nil, shred = 48, claw = 45 }) and not S({ onYou = false, shred = 48, claw = 45 }), "not said, or alone: Claw")
    t:ok(not S({ group = true, onYou = false, notBehind = true, shred = 48, claw = 45 }), "the last one failed on it: Claw")
    t:ok(not S({ group = true, onYou = false, shred = nil, claw = 45 }) and not S({ group = true, onYou = false, shred = 0, claw = 0 }), "a cost hidden, or a free one: Claw")
    local on = { Rake = true, ["Faerie Fire"] = true }
    says(t, "Claw", { on = on }, "as measured: Claw")
    says(t, "Shred", { on = on, costs = { Shred = 48 } }, "cheaper: Shred")
    says(t, "Claw", { on = on, costs = { Shred = 48 }, behind = true }, "and after a failure Claw again")
    local B = ns.groupFight.SaysBehind
    t:ok(B("You must be behind your target.", nil) and B("Hinter dem Ziel", "Hinter dem Ziel"), "the game's words for it, in any language")
    t:ok(not B(nil, nil) and not B("Out of range.", "You must be behind your target."), "hidden, or something else: no")
end)

ns:Register("test", "rotation: with the target's ID hidden, what you cast on the last enemy isn't on the next", function(t)
    local mem = A._debuffMemory
    stand({ { mem, "Rake", nil }, { mem, "Faerie Fire", nil }, { mem, "Demoralizing Roar", nil } }, function()
        A.RememberDebuff("Faerie Fire", nil, 100)
        A.RememberDebuff("Demoralizing Roar", nil, 100)
        A.RememberDebuff("Rake", "mob-1", 100)
        t:ok(A.DebuffFromMemory("Faerie Fire", nil, 103), "the same target: on it")
        A.ForgetLastTarget("mob-2")
        t:ok(not A.DebuffFromMemory("Faerie Fire", nil, 103), "another target: not on it (it was, for 40 s)")
        t:ok(A.DebuffFromMemory("Demoralizing Roar", nil, 103), "a roar lands on all of them: still there")
        t:ok(not A.DebuffFromMemory("Rake", "mob-2", 103) and A.DebuffFromMemory("Rake", "mob-1", 103), "IDs known: each by its own, and it's still there when you turn back")
        A.ForgetLastTarget(nil)
        t:ok(not A.DebuffFromMemory("Rake", nil, 103), "the next one's ID hidden: not taken for the last")
    end)
end)
