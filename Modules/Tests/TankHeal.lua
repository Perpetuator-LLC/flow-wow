-- Self-tests for "you tank and your group has a healer" (Modules/Rotation/TankHeal.lua, 26.53.30). Same harness as
-- Modules/Tests.lua. Forms, buffs and people are Flow's own functions stood in for, never the game's.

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
-- People as E.GroupUnits lists them, from what the game says of each: { class, role in the group, power, dead, far, offline }.
local function people(...)
    local E, out = ns.rotation, {}
    for _, p in ipairs({ ... }) do
        if E.Reachable(true, false, not p.offline, p.dead or false, true, true, p.far or false) then
            out[#out + 1] = { class = p[1], kind = E.UnitKind(p[1], p[2] or "NONE", p[3] or 0) }
        end
    end
    return out
end
local HEALER = { "DRUID", "HEALER" }
local OTHERS = { { "ROGUE", "DAMAGER", 3 }, { "SHAMAN", "DAMAGER" }, { "PRIEST", "DAMAGER" } }
local function group(healer) return people(healer or OTHERS[1], OTHERS[1], OTHERS[2], OTHERS[3]) end

-- A look at a fight, with the class's real rotation. o: { class, form, me (your kind), units, hurt, low, attackers, knows, potion, inCombat, fury, assigned, role }
local MS = { Regrowth = 2000, ["Healing Touch"] = 3000, ["Flash of Light"] = 1500, ["Holy Light"] = 2500, ["Healing Wave"] = 2500 }
local function fight(o, fn)
    local E, TH = ns.rotation, ns.tankHeal
    local def = ns:Get("rotation", o.class or "DRUID")
    local knows = {}
    for _, s in ipairs(o.knows) do knows[s] = true end
    local ctx = { hostile = true, inCombat = o.inCombat ~= false, attackers = o.attackers or 1, fightType = (o.attackers or 1) > 1 and "aoe" or "elite",
        hp = 0, maxHp = 0, hpPct = 1, dtps = 0, selfTTD = math.huge, targetTTD = math.huge, latency = 0, role = "dps", lowHealth = o.low or false, engine = E }
    stand({
        { E, "Definition", function() return def end }, { E, "Knows", function(_, s) return knows[s] == true end },
        { E, "Ready", function(_, s) return knows[s] == true end }, { E, "GroupUnits", function() return o.units or {} end },
        { E, "hurt", o.hurt or 50 }, { E, "TargetCasting", function() return nil end }, { E, "Emergency", function() return o.potion end },
        { E, "lastEarlyLog", nil }, { E, "overwhelmedSaid", nil }, { E, "lastCtx", nil }, { E, "Context", function() return ctx end },
        { ns.adapt, "On", function() return false end }, { ns.buffButton, "On", function() return false end },
        { ns.formSpells, "Drops", function() return o.form ~= nil end },
        { TH, "Me", function(d)
            return { class = o.class or "DRUID", kind = o.me or "tank", forms = d.tankForms, form = o.form, fury = o.fury, assigned = o.assigned, role = o.role }
        end },
        { A, "Form", function() return o.form end }, { A, "Buff", function() return false, 0 end }, { A, "Debuff", function() return false, 0 end },
        { A, "IsCurrent", function() return false end }, { A, "ComboPoints", function() return 0 end },
        { A, "SpellInfo", function(s) return s, nil, MS[s] or 0 end },
    }, function()
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)   -- (advice that was waiting its turn: a clean start)
        TH.Forget()
        ctx.healer = ctx.inCombat and TH.Healer(def) or nil
        fn(E:Choose(), ctx, def)
        E:Overwhelmed({ inCombat = false, attackers = 0, engine = E }, def)
    end)
end
local BEAR = { "Regrowth", "Healing Touch", "Rejuvenation", "Swipe", "Demoralizing Roar", "Maul", "Bash", "Claw", "Rake", "Dire Bear Form" }
local TANKS = { Swipe = true, ["Demoralizing Roar"] = true, Maul = true }
local function skip(t) if ns.rotation.Dead() then t:ok(true, "you're dead: no heal is suggested whatever happens") return true end end

ns:Register("test", "tank heal: a badly hurt bear with a healer near is told Roar, Swipe and Maul, no heal and no Bash", function(t)
    if skip(t) then return end
    for _, form in ipairs({ "Bear Form", "Dire Bear Form" }) do
        for _, n in ipairs({ 1, 2, 4 }) do
            for _, low in ipairs({ false, true }) do
                fight({ form = form, units = group(HEALER), knows = BEAR, attackers = n, low = low }, function(s, ctx)
                    t:ok(s and TANKS[s.spell], string.format("%s, %d on you%s: got %s", form, n, low and ", the warning on" or "", tostring(s and s.spell)))
                    t:eq(ctx.healer and ctx.healer.class, "DRUID", "the healer is seen")
                    t:ok(ns.tankHeal.said, "the heal held back is noted")
                end)
            end
        end
    end
    -- What isn't a spell of yours, or is instant and yours to save you, is suggested as ever.
    local potion = { item = "item:929", kind = "emergency" }
    fight({ form = "Bear Form", units = group(HEALER), knows = BEAR, low = true, potion = potion }, function(s) t:eq(s, potion, "a potion at low health") end)
    t:ok(not ns.tankHeal.Holds("Frenzied Regeneration") and not ns.tankHeal.Holds("Lay on Hands"), "Frenzied Regeneration and Lay on Hands are never held back")
end)

ns:Register("test", "tank heal: no healer, or one dead, far away or offline, or only a guess: healed as before", function(t)
    if skip(t) then return end
    local none = { ["no healer"] = group(), alone = {}, dead = group({ "DRUID", "HEALER", dead = true }), far = group({ "PRIEST", "HEALER", far = true }),
        offline = group({ "PALADIN", "HEALER", offline = true }), ["a priest without a role"] = group({ "PRIEST", "NONE" }),
        ["a druid without a role"] = group({ "DRUID", "NONE" }) }
    for what, units in pairs(none) do
        for _, n in ipairs({ 1, 4 }) do
            fight({ form = "Dire Bear Form", units = units, knows = BEAR, attackers = n }, function(s, ctx)
                t:eq(ctx.healer, nil, what .. ": nobody has you")
                t:ok(s and (s.kind == "heal" or s.spell == "Bash"), string.format("%s, %d on you: got %s", what, n, tostring(s and s.spell)))
                t:eq(ns.tankHeal.said, nil, what .. ": nothing noted")
            end)
        end
    end
end)

ns:Register("test", "tank heal: a cat, yourself without a form, and out of a fight are as before", function(t)
    if skip(t) then return end
    for _, me in ipairs({ "melee", "tank" }) do   -- (a cat whose role in the group is tank holds nothing as a cat)
        fight({ form = "Cat Form", me = me, units = group(HEALER), knows = BEAR }, function(s, ctx)
            t:ok(ctx.healer == nil and s and s.kind == "heal", "Cat Form, " .. me .. ": got " .. tostring(s and s.spell))
        end)
        fight({ me = me, units = group(HEALER), knows = BEAR }, function(s, ctx)
            t:ok(ctx.healer == nil and s and s.kind == "heal", "no form, " .. me .. ": got " .. tostring(s and s.spell))
        end)
    end
    fight({ form = "Bear Form", units = group(HEALER), knows = BEAR, inCombat = false }, function(_, ctx) t:eq(ctx.healer, nil, "out of a fight nobody is asked for") end)
end)

ns:Register("test", "tank heal: another class's tank keeps its instant heal and loses the ones with a cast time", function(t)
    if skip(t) then return end
    local E, TH = ns.rotation, ns.tankHeal
    local casts, all = { "Flash of Light", "Holy Light", "Judgement" }, { "Flash of Light", "Holy Light", "Word of Glory", "Judgement" }
    local function heal(o, fn)
        o.class, o.hurt = "PALADIN", 30
        fight(o, function(_, ctx, def) fn(E:HealStep(ctx, def)) end)
    end
    heal({ fury = true, me = "melee", units = group(HEALER), knows = casts }, function(s) t:eq(s, nil, "Righteous Fury up, a healer near: no Flash of Light") end)
    heal({ fury = true, me = "melee", units = group(HEALER), knows = all }, function(s) t:eq(s and s.spell, "Word of Glory", "the instant one stays") end)
    heal({ fury = true, me = "melee", units = group(), knows = casts }, function(s) t:eq(s and s.spell, "Flash of Light", "no healer: as before") end)
    heal({ me = "melee", assigned = "DAMAGER", role = "tank", units = group(HEALER), knows = casts }, function(s)
        t:eq(s and s.spell, "Flash of Light", "tank talents, but there to deal damage: as before")
    end)
    -- Who holds the enemies.
    local bear = { ["Bear Form"] = true }
    t:ok(TH.Tank({ kind = "tank", class = "SHAMAN" }), "a tank by the role in the group, any class")
    t:ok(TH.Tank({ kind = "melee", class = "PALADIN", role = "tank" }), "no role in the group: the one Flow plays you as")
    t:ok(TH.Tank({ kind = "melee", class = "WARRIOR", form = "Defensive Stance" }), "Defensive Stance")
    t:ok(not TH.Tank({ kind = "melee", class = "WARRIOR", form = "Battle Stance" }), "Battle Stance")
    t:ok(not TH.Tank({ kind = "healer", class = "DRUID", forms = bear, form = "Bear Form" }), "you're the healer: no")
    t:ok(not TH.Tank({ kind = "tank", class = "DRUID", forms = bear, form = "Cat Form" }), "a druid only in the bear's forms")
    -- An instant heal with nothing lost, a heal over time in a form, War Stomp before a cast heal.
    t:ok(not TH.Costs(false, 0) and not TH.Costs(nil, nil), "instant, or not told: it costs nothing")
    t:ok(TH.Costs(true, 0) and TH.Costs(false, 1500), "leaves the form, or has a cast time: it does")
    t:ok(TH.IsHeld({ spell = "War Stomp", kind = "damage", early = true }) and not TH.IsHeld({ spell = "Bash", kind = "damage" }), "the stomp for a heal goes with it; one to stop a cast stays")
end)

ns:Register("test", "tank heal: the lock at the pull is never a heal", function(t)
    local TH, FS = ns.tankHeal, ns.formSpells
    local heal = { spell = "Regrowth", kind = "heal" }
    fight({ form = "Dire Bear Form", units = group(HEALER), knows = BEAR }, function(_, ctx, def)
        t:eq(TH.AtPull(heal), nil, "a heal suggested as you pull isn't kept")
        t:eq(def.pullLock(TH.AtPull(heal), ctx.engine), "Maul", "the key is Maul")
        local buff = { spell = "Thorns", kind = "buff" }
        t:eq(TH.AtPull(buff), buff, "anything else stays")
        with(FS, "FormOnlyDrops", function() return true end, function()
            with(FS, "heldBack", nil, function()
                with(ns.buttonPlan, "OwnJob", function() return false end, function() t:eq(FS.FightKey(heal, 2), nil, "nor is it a fight button's key") end)
                with(ns.buttonPlan, "OwnJob", function() return true end, function()
                    with(ns.db, "buttonsFormHold", nil, function() t:eq(FS.FightKey(heal, 3), heal, "a heal button's key still heals") end)
                end)
            end)
        end)
    end)
    fight({ form = "Dire Bear Form", units = group(), knows = BEAR }, function() t:eq(TH.AtPull(heal), heal, "no healer: as before") end)
    -- A class without a pull lock of its own: its first attack.
    fight({ class = "SHAMAN", units = group(HEALER), knows = { "Healing Wave", "Lightning Bolt", "Earth Shock" } }, function(_, _, def)
        local s = TH.AtPull({ spell = "Healing Wave", kind = "heal" })
        t:ok(def.pullLock ~= nil or (s and s.kind == "damage"), "a shaman's: got " .. tostring(s and s.spell))
    end)
end)

ns:Register("test", "tank heal: said once a fight in the log, with role and class and no name", function(t)
    local TH, logged = ns.tankHeal, {}
    with(ns, "Log", function(_, part, text) if part == "heal" then logged[#logged + 1] = text end end, function()
        with(A, "Form", function() return "Dire Bear Form" end, function()
            local ctx = { healer = { class = "DRUID", kind = "healer", name = "Somebody" } }
            TH.Note(ctx, "Regrowth")
            TH.Note(ctx, "Healing Touch")
        end)
    end)
    t:eq(#logged, 1, "one line")
    local line = logged[1] or ""
    t:ok(line:find("held back Regrowth: you're tanking in Dire Bear Form", 1, true) and line:find("druid", 1, true) and not line:find("Somebody", 1, true), line)
    local units = group(HEALER)
    units[1].name = "Somebody"
    local why = TH.Words(true, units[1], units, "Regrowth, 14:53:05")
    t:ok(why:find("healer", 1, true) and why:find("last held back: Regrowth", 1, true) and not why:find("Somebody", 1, true), why)
    why = TH.Words(true, nil, group())
    t:ok(why:find("nobody near", 1, true) and why:find("priest caster", 1, true), why)
    t:ok(TH.Words(false):find("not tanking", 1, true) ~= nil, "not tanking: says so")
    local E = ns.rotation
    local all = table.concat(E.DeathFindings({ fight = 40, level = 40, lowAt = 30, heals = 0, hurtMax = 60, healKnown = "Regrowth", healHeld = true }), " / ")
    t:ok(all:find("left the healing to them", 1, true) and not all:find("Shift +", 1, true) and not all:find("didn't suggest", 1, true), all)
end)
