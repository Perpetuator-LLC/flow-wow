-- Druid rotation. Spells you don't know yet are skipped automatically, so
-- the list grows with you: a caster at first (Moonfire, Wrath), Bear Form
-- from 10, Cat Form from 20. What's suggested follows the form you're in.
--
-- Rule fields: spell, kind (damage/buff/heal), reason, target (needs a
-- hostile target in range), when = function(ctx) -> bool,
-- adaptive = true (part of a group the profiler may reorder; see Engine).

local _, ns = ...
local A = ns.api

local BEAR = { ["Bear Form"] = true, ["Dire Bear Form"] = true }
local function inCat() return A.Form() == "Cat Form" end
local function inBear() return BEAR[A.Form() or ""] == true end
-- Caster form: no form, or Moonkin. (Travel and Aquatic Form: nothing to cast.)
local function caster()
    local f = A.Form()
    return f == nil or f == "Moonkin Form"
end
local function inAnimal() return inCat() or inBear() end
local function stealthed() return ns.rotation.Stealthed() end   -- (prowling)
-- What to open with from stealth, the best you know first. Ravage and Shred
-- only land from behind the mob; Pounce stuns from anywhere. Below those
-- levels it's Rake: the bleed starts ticking while you Claw.
local OPENERS = { "Ravage", "Pounce", "Shred", "Rake" }
-- Not enough mana for Wrath (the game says so: "usable, but no mana").
local function outOfMana()
    local _, noMana = A.Usable("Wrath")
    return noMana == true
end

-- Missing, or under `secs` left.
local function needBuff(name, secs)
    local up, left = A.Buff("player", name)
    return not up or left < secs
end
local function missingOnTarget(spell)
    local up = A.Debuff("target", spell)
    return not up
end

-- Pure: a tank, a fight to take (hostile target or in combat), not in Bear yet.
function ns.DruidWantsBear(role, fight, bear)
    return role == "tank" and fight and not bear
end

-- Your own buffs, also from Cat or Bear Form (0.35.478). "As soon as I get
-- into Cat Form, it doesn't suggest that anymore ... maybe that's because it
-- would break me out of Cat Form, but healing does that on the self focus, so
-- it seems like we should be able to do that too." They were only asked for
-- with no form on, so a druid who travels and fights as a cat ran without
-- them. Now, out of a fight:
--   no form: as before;
--   Cat or Bear Form: also, when nothing is targeted to fight and you aren't
--     prowling (casting it takes you out of the form: its tooltip says so, as
--     a heal's does). With an enemy targeted the pull comes first.
-- (26.53.4) Now by the one rule for every class (BuffCycle.lua BC.Held): any form you fight from, and Travel or Aquatic Form
-- once you stand still a moment. "Why isn't that just flashing saying, hey, you need thorns": Thorns was off for 32
-- minutes, 24 of them in Travel Form. The way back into the form is the key's next press.
local buffHeld = ns.rotation.HeldInFight
local KeepRule = ns.rotation.KeepRule
local buffs = {
    KeepRule{ spell = "Mark of the Wild", reason = "Mark of the Wild missing or running out",
      held = buffHeld, missing = function() return needBuff("Mark of the Wild", 60) end },
    KeepRule{ spell = "Thorns", reason = "Thorns missing or running out",
      held = buffHeld, missing = function() return needBuff("Thorns", 30) end },
    -- Prowl before a pull (0.35.335: "in Cat Form it would be nice if the easy
    -- buttons were suggesting to use stealth"). Only with an enemy targeted:
    -- prowling slows you, so it isn't asked for while you travel. Once you
    -- prowl, the target key holds your opener (the cat list below).
    -- Tanking (your role: "Your role" Tank, /flow spec tank, or Auto with
    -- tank talents; ns:LevelingRole()): into Bear Form
    -- when there's a fight to take, the druid's Righteous Fury. Dire Bear
    -- Form first once you know it. Not while you travel with nothing targeted.
    { spell = "Dire Bear Form", kind = "buff", reason = "Tanking: Bear Form",
      when = function(c) return ns.DruidWantsBear(c.role, c.hostile or c.inCombat, inBear()) end },
    { spell = "Bear Form", kind = "buff", reason = "Tanking: Bear Form",
      when = function(c)
          return ns.DruidWantsBear(c.role, c.hostile or c.inCombat, inBear()) and not c.engine:Knows("Dire Bear Form")
      end },
    { spell = "Prowl", kind = "buff", reason = "Prowl before you pull: your key then holds your opener from stealth",
      -- (With nothing targeted it isn't asked for, but button 2's key holds it, dim: its role,
      -- Modules/Rotation/SpellRoles.lua, BuffButton.lua BB.Standby.)
      when = function(c) return not c.inCombat and c.hostile and inCat() and not stealthed() end },
}

-- Auto attack in Cat or Bear Form ("Attack" on older clients).
-- Not while prowling (0.35.327): with an enemy targeted the key said "Attack",
-- and auto attack on means you swing the moment you're in reach, which
-- throws the opener away. The opener starts your swings by itself.
local melee = {
    { spell = "Attack", target = true, reason = "Start attacking",
      when = function(c) return c.hostile and inAnimal() and not stealthed() and not A.IsCurrent("Attack") end },
    { spell = "Auto Attack", target = true, reason = "Start attacking",
      when = function(c) return c.hostile and inAnimal() and not stealthed() and not A.IsCurrent("Auto Attack") end },
}

-- Pure: is Faerie Fire asked for? s = { cat (in Cat Form), inCombat, stealthed,
-- missing (not on the target), usable (the game will cast it now), ttd (seconds it has left to live, nil: not known) }.
ns.DRUID_FF_LIVES = 5     -- one with less left isn't worth the press
function ns.DruidFaerieFire(s)
    return (s.cat and s.inCombat and not s.stealthed and s.missing and s.usable and (s.ttd or math.huge) >= ns.DRUID_FF_LIVES) and true or false
end
-- Pure: Rake? missing: yours isn't on it; ttd: seconds it has left (nil: not known). Its hit alone is less for the energy
-- than Claw's; with one tick (3 s) it's more.
ns.DRUID_RAKE_TICK = 3
function ns.DruidRake(missing, ttd) return (missing and (ttd or math.huge) >= ns.DRUID_RAKE_TICK) and true or false end
-- Pure: give your target back to the tank? s = { inCombat, onYou (true: it's on you), hurt (E.hurt: seconds of being hit),
-- low (the low-health warning) }. Not for one that only looked round: it has to be hurting you.
ns.DRUID_COWER_HURT = 3
function ns.DruidCower(s)
    return (s.inCombat and s.onYou == true and (s.low == true or (s.hurt or 0) >= ns.DRUID_COWER_HURT)) and true or false
end
-- Pure: Shred instead of Claw, outside stealth? It lands only from behind, and no add-on can tell which way an enemy faces:
-- in a group, one that's on somebody else mostly has its back to you. And only where it gives more for the energy. Measured
-- 27 to 30 Dec 2026: Shred hits 1.13 times as hard as Claw (138 against 122) and costs 60 against 45, so it doesn't; with
-- the talent that makes it cheaper it does (50 or less). The costs are the game's own, read now.
-- s = { group, onYou (false: on somebody else; nil: not said), notBehind (it just failed on this one), shred, claw (costs) }
ns.DRUID_SHRED_HIT = 1.13
function ns.DruidShred(s)
    if not (s.group and s.onYou == false) or s.notBehind then return false end
    if not (s.shred and s.claw) or s.shred <= 0 or s.claw <= 0 then return false end   -- (0: the next one is free)
    return s.shred <= s.claw * ns.DRUID_SHRED_HIT
end
local function shredNow(c)
    local GF = ns.groupFight
    local function cost(spell) local p = ns.powerBar.CostOf(spell); return p and p.known or nil end
    if not (c.inCombat and c.inGroup) or GF.notBehind then return false end
    return ns.DruidShred({ group = true, onYou = GF.TargetOnYou(), notBehind = GF.notBehind, shred = cost("Shred"), claw = cost("Claw") })
end
local function faerieFire(c, spell)
    if not inCat() then return false end
    local usable = A.Usable(spell)
    return ns.DruidFaerieFire({ cat = true, inCombat = c.inCombat, stealthed = stealthed(),
        missing = missingOnTarget("Faerie Fire") and missingOnTarget("Faerie Fire (Feral)"), usable = usable == true, ttd = c.targetTTD })
end

local cat = {
    -- Prowling: the opener (0.35.326). After it lands you're out of stealth and
    -- the list below takes over; in a fight the key itself is moved on by the
    -- game (Cast.lua C.STEALTH_STATE).
    { spell = "Ravage", target = true, reason = "Open from stealth (from behind the mob)",
      when = function(c) return c.hostile and inCat() and stealthed() end },
    { spell = "Pounce", target = true, reason = "Open from stealth (it stuns)",
      when = function(c) return c.hostile and inCat() and stealthed() end },
    { spell = "Shred", target = true, reason = "Open from stealth (from behind the mob)",
      when = function(c) return c.hostile and inCat() and stealthed() end },
    -- (26.53.84) It turned on you though somebody tanks: give it back. Cheap (20 energy), and you hit on.
    { spell = "Cower", target = true, patience = true, reason = "It's on you, not on your tank: Cower sends it back",
      when = function(c)
          return c.hostile and inCat() and not stealthed() and ns.DruidCower({ inCombat = c.inCombat, onYou = ns.groupFight.TargetOnYou(),
              hurt = c.engine.hurt, low = c.lowHealth }) and ns.groupFight.Tanked(c)
      end },
    { spell = "Ferocious Bite", target = true, reason = "Spend 4+ combo points",
      when = function(c) return c.hostile and inCat() and A.ComboPoints() >= 4 end },
    { spell = "Rip", target = true, reason = "Spend combo points (bleed)",
      when = function(c)
          return c.hostile and inCat() and A.ComboPoints() >= 4 and not c.engine:Knows("Ferocious Bite")
              and missingOnTarget("Rip")
      end },
    -- Rake, then Faerie Fire (26.53.84). Faerie Fire stood first (0.35.462: "I hit them from behind, and then I almost
    -- always immediately want Faerie Fire on ... that'll lower their armor"). It costs no energy, so it was always ready,
    -- and one not pressed hid Rake for the rest of the fight: 38% of all that was shown, Rake 5% (The Drowned City, 30 Dec).
    -- Rake is the most damage for its energy a cat has (about 376 for 40, Claw 153 for 45), and after an opener you have the
    -- energy for just that; Faerie Fire then goes on while your energy comes back, so it costs you nothing. It's still
    -- worth a press: 7 to 9% more from everyone's weapons. Not on one about to die, and only when the game will cast it in
    -- this form (ns.DruidFaerieFire).
    { spell = "Rake", target = true, reason = "Rake bleed missing",
      when = function(c) return c.hostile and inCat() and ns.DruidRake(missingOnTarget("Rake"), c.targetTTD) end },
    { spell = "Faerie Fire (Feral)", target = true, patience = true, reason = "Faerie Fire: its armour down for every hit that follows",
      when = function(c) return c.hostile and faerieFire(c, "Faerie Fire (Feral)") end },
    { spell = "Faerie Fire", target = true, patience = true, reason = "Faerie Fire: its armour down for every hit that follows",
      when = function(c) return c.hostile and not c.engine:Knows("Faerie Fire (Feral)") and faerieFire(c, "Faerie Fire") end },
    { spell = "Shred", target = true, reason = "Behind it: more for your energy than Claw",
      when = function(c) return c.hostile and inCat() and not stealthed() and shredNow(c) end },
    { spell = "Claw", target = true, reason = "Build combo points",
      when = function(c) return c.hostile and inCat() end },
}

-- A long fight (0.35.463: a boss, an elite, a mob well above you;
-- FightTypes.lua F.LONG). "We have two competing things, the opener and then
-- the sustained damage." The same list with one rule more: at 4 combo points
-- Rip goes on first when it isn't on the target (a bleed is worth more the
-- longer the fight lasts), and Ferocious Bite takes the points after that.
-- Faerie Fire and Rake are put back whenever they run out, as in any fight.
local catLong = {}
for _, rule in ipairs(cat) do
    if rule.spell == "Ferocious Bite" then
        catLong[#catLong + 1] = { spell = "Rip", target = true, reason = "A long fight: Rip first (it bleeds all the way), then Ferocious Bite",
            when = function(c) return c.hostile and inCat() and not stealthed() and A.ComboPoints() >= 4 and missingOnTarget("Rip") end }
    end
    catLong[#catLong + 1] = rule
end

local bear = {
    { spell = "Demoralizing Roar", reason = "Weaken what's hitting you",
      when = function(c) return c.inCombat and c.hostile and inBear() and missingOnTarget("Demoralizing Roar") end },
    { spell = "Maul", target = true, reason = "Maul on your next swing",
      when = function(c) return c.hostile and inBear() and not A.IsCurrent("Maul") end },
}

local bearAoe = {
    { spell = "Swipe", target = true, reason = "Several enemies",
      when = function(c) return c.hostile and inBear() end },
}

-- Entangling Roots holds a melee mob back while you cast (outdoors only: the
-- game says when it can't). Before the pull it's the opener the key casts
-- (the fight starts when it lands, then the key stays on Wrath); in a fight
-- it shows on the icon when the mob is on you again: press it on your bar.
-- Not on a mob with mana: it may cast from where it stands. (26.53.287: by its kind of power. Flow asked for the most mana it can have,
-- which the game hides for every creature, so all of them counted as fighters. In December's combat logs 24 of 107 roots went on mobs
-- with mana, and some cast at you from there. Some of those do fight hand to hand, and Flow can't see that: no roots for them either.)
-- hasMana: true, false, or nil (the game doesn't say: a fighter, as most are).
function ns.MeleeMob(hasMana) return hasMana ~= true end
local function meleeMob() return ns.MeleeMob(ns.unitFrames.HasMana("target")) end
local function targetOnYou()
    return A.Safe(UnitIsUnit("targettarget", "player")) == true
end
-- It has hit you (or swung at you) in the last few seconds: it's in melee.
-- (The game won't measure the distance to an enemy in a fight.)
local function hittingYou()
    local T = ns.tracker
    if not (T and T.HitBy) then return false end
    return T:HitBy(A.Safe(UnitGUID("target")), A.Safe(UnitName("target")), 3)
end
local roots = {
    -- A melee mob on you and hitting you: Nature's Grasp (instant: its next
    -- hits may root it), then step back and cast. Entangling Roots below is
    -- for one still on its way: under its blows the cast is pushed back.
    -- Mana sense: only with enough left to cast after it.
    { spell = "Nature's Grasp", kind = "buff", reason = "It's hitting you: Nature's Grasp may root it on its next hit",
      when = function(c)
          local E = c.engine
          return c.inCombat and c.hostile and caster() and meleeMob() and targetOnYou() and hittingYou()
              and missingOnTarget("Entangling Roots") and needBuff("Nature's Grasp", 0)
              and E.CanSpare(E.ManaShare(), E.CantAfford(E:Definition()), 0.2)
      end },
    { spell = "Entangling Roots", target = true, reason = "Root it before it reaches you, then cast",
      when = function(c)
          return c.hostile and caster() and meleeMob() and missingOnTarget("Entangling Roots")
              and (not c.inCombat or targetOnYou())
      end },
}

-- Several enemies on you (Engine: def.overwhelmed, 0.35.439). Healing in
-- caster form under four or five attackers doesn't keep up; a bear takes far
-- less. So:
--   caster: War Stomp when it's ready (everything round you is stunned: time
--           for one cast), Nature's Grasp (the next that hits you is rooted:
--           step back); badly hurt: the usual heals go on from there; else
--           Rejuvenation (it keeps ticking in Bear Form), then Bear Form.
--   cat:    Bear Form; badly hurt: a heal (casting it leaves the form).
--   bear:   badly hurt: Bash the one on you, then a heal (casting it leaves
--           the form); else Demoralizing Roar on all of them, then Swipe.
-- (0.35.443, from a fight that was lost: War Stomp was shown 75 times and
-- Demoralizing Roar 58, neither was cast, and nothing behind them was ever
-- shown: no heal in Bear Form with the low-health warning on for 53 s. The
-- engine now moves on from advice that isn't taken, and the badly-hurt
-- steps come first.)
-- (26.53.84) "On you" is what it says now: in a group, what your tank holds isn't counted (Fight/GroupFight.lua). With a
-- tank there nobody who isn't one is told to turn bear, however many are on them: a cat gives them back (Cower, in the cat
-- list) and hits on, a healer heals. The stun, the roots and the heals stay: they're only asked for with three on you.
-- The parts are pure, so they can be checked without a fight.
ns.DRUID_BAD_HURT = 40   -- Flow's estimate of how hurt you are (Engine E.hurt), from here "badly"
local function formName()
    if inBear() then return "bear" end
    if inCat() then return "cat" end
    if caster() then return "caster" end
    return nil
end
local function badly(c)
    return c.lowHealth == true or ((c.engine and c.engine.hurt) or 0) >= ns.DRUID_BAD_HURT
end
-- (26.53.30) A bear with a healer in the group (c.healer: TankHeal.lua) isn't told to stun and heal, however hurt: Roar,
-- Swipe and Maul go on. The two heals below still ask plain `badly`: the engine holds them back and says so in the log.
local function badlyHurt(c) return not c.healer and badly(c) end
function ns.DruidStomp(form) return form == "caster" end
function ns.DruidGrasp(form, hasGrasp) return form == "caster" and not hasGrasp end
function ns.DruidPreHot(form, bad, hasRejuv) return form == "caster" and not bad and not hasRejuv end
function ns.DruidToBear(form, bad, tanked) return (form == "caster" or form == "cat") and not bad and not tanked end
function ns.DruidBash(form, bad) return form == "bear" and bad == true end
function ns.DruidShiftHeal(form, bad) return (form == "bear" or form == "cat") and bad == true end
function ns.DruidRoar(form, bad, missing) return form == "bear" and not bad and missing == true end
function ns.DruidSwipe(form, bad) return form == "bear" and not bad end
local overwhelmed = {
    { spell = "War Stomp", kind = "emergency", reason = "Several on you: stun them all, then heal or shift",
      when = function() return ns.DruidStomp(formName()) end },
    { spell = "Nature's Grasp", kind = "buff", reason = "Several on you: the next that hits you is rooted, then step back",
      when = function() return ns.DruidGrasp(formName(), not needBuff("Nature's Grasp", 0)) end },
    -- Badly hurt in a form: a stun, then a heal (casting it leaves the form).
    { spell = "Bash", target = true, kind = "emergency", reason = "Badly hurt: stun the one on you, then heal behind it",
      when = function(c) return c.hostile and ns.DruidBash(formName(), badlyHurt(c)) end },
    { spell = "Regrowth", kind = "heal", shift = true, reason = "Badly hurt: heal now (casting it takes you out of the form)",
      when = function(c) return ns.DruidShiftHeal(formName(), badly(c)) and needBuff("Regrowth", 3) end },
    { spell = "Healing Touch", kind = "heal", shift = true, reason = "Badly hurt: heal now (casting it takes you out of the form)",
      when = function(c) return ns.DruidShiftHeal(formName(), badly(c)) end },
    { spell = "Rejuvenation", kind = "heal", reason = "Several on you: a heal that keeps ticking",
      when = function(c) return ns.DruidPreHot(formName(), badlyHurt(c), not needBuff("Rejuvenation", 2)) end },
    { spell = "Dire Bear Form", kind = "buff", reason = "Several on you: Bear Form takes far less damage",
      when = function(c) return ns.DruidToBear(formName(), badlyHurt(c), ns.groupFight.Tanked(c)) end },
    { spell = "Bear Form", kind = "buff", reason = "Several on you: Bear Form takes far less damage",
      when = function(c) return ns.DruidToBear(formName(), badlyHurt(c), ns.groupFight.Tanked(c)) and not c.engine:Knows("Dire Bear Form") end },
    { spell = "Demoralizing Roar", reason = "Several on you: weaken all of them",
      when = function(c) return c.hostile and ns.DruidRoar(formName(), badlyHurt(c), missingOnTarget("Demoralizing Roar")) end },
    { spell = "Swipe", target = true, reason = "Several on you: hit them all",
      when = function(c) return c.hostile and ns.DruidSwipe(formName(), badlyHurt(c)) end },
}

local casterDamage = {
    { spell = "Moonfire", target = true, reason = "Moonfire missing on the target",
      when = function(c) return c.hostile and caster() and missingOnTarget("Moonfire") end },
    { spell = "Wrath", target = true, reason = "Wrath",
      when = function(c) return c.hostile and caster() end },
    -- Out of mana in caster form: hit it with your staff (in one 66 s fight
    -- Flow had nothing to suggest for 52 of 131 checks once the mana ran out).
    { spell = "Attack", target = true, reason = "Out of mana: hit it with your weapon",
      when = function(c) return c.hostile and caster() and outOfMana() and not A.IsCurrent("Attack") end },
    { spell = "Auto Attack", target = true, reason = "Out of mana: hit it with your weapon",
      when = function(c) return c.hostile and caster() and outOfMana() and not A.IsCurrent("Auto Attack") end },
}

local join = ns.rotation.JoinRules

-- Plain-language rotation for /flow rot guide, using only spells you know.
local function guide(e)
    local k = function(s) return e:Knows(s) end
    local out = {}
    local function add(s) out[#out + 1] = s end
    add("Before a pull:")
    if k("Mark of the Wild") then add("  - Mark of the Wild on yourself (30 minutes).") end
    if k("Thorns") then add("  - Thorns on yourself (10 minutes): melee mobs hurt themselves.") end
    add("As a caster:")
    if k("Entangling Roots") then add("  1. Entangling Roots on a melee mob to open (the key casts it): it can't reach you.") end
    if k("Moonfire") then add("  2. Moonfire (instant, damage over time).") end
    if k("Wrath") then add("  3. Wrath until it dies; the cast key stays on Wrath for the fight.") end
    if k("Entangling Roots") then add("  - It comes for you again: Entangling Roots on your bar, step back, keep casting.") end
    if k("War Stomp") then add("  - It starts casting close to you: War Stomp on your bar stops it.") end
    if k("Bear Form") then
        add("Several on you (the icon says so): War Stomp, Rejuvenation, then Bear Form.")
        add("Bear Form (tough pulls, several mobs):")
        if k("Demoralizing Roar") then add("  1. Demoralizing Roar.") end
        if k("Maul") then add("  2. Maul on every swing (the cast key stays on Maul).") end
        if k("Swipe") then add("  - Several enemies: Swipe.") end
    end
    if k("Cat Form") then
        add("Cat Form (fastest kills, no mana):")
        if k("Prowl") and k("Shred") then add("  - Prowl, get behind it, Shred (the key holds it while you prowl; it never turns auto attack on).") end
        if k("Rake") then add("  1. Rake first, and again when it runs out (9 s): the most damage for your energy.") end
        if k("Faerie Fire") then add("  2. Faerie Fire while your energy comes back (it costs none): its armour down.") end
        if k("Claw") then add("  3. Claw to build combo points (the cast key stays on Claw).") end
        if k("Ferocious Bite") then add("  4. Ferocious Bite at 4-5 combo points.")
        elseif k("Rip") then add("  4. Rip at 4-5 combo points.") end
        if k("Rake") then add("  - Several enemies: Rake each one you turn to, they bleed on while you hit the next.") end
        if k("Shred") then add("  - Shred in a fight only when it costs little more than Claw (the talent that makes it cheaper): Flow says so.") end
        if k("Cower") then add("  - In a group, your target turns on you: Cower, and the tank has it back.") end
    end
    add("Healing (caster form):")
    if k("Rejuvenation") then add("  - Rejuvenation after a fight (instant, heals over time).") end
    if k("Healing Touch") then add("  - Healing Touch when hurt; mid-fight only when Flow flashes gold.") end
    if k("Regrowth") then add("  - Regrowth: quick heal plus a heal over time.") end
    return out
end

-- Your party or raid (Engine GroupBuff): Mark of the Wild for everyone, then
-- Thorns for everyone (26.53.4: "each person who doesn't have the buff"; it was
-- for a tank or a warrior only).
-- (26.52.113) From Cat and Bear Form too, by the rule for your own (BuffCycle.lua). A heal on a friend only as yourself.
local groupBuffs = {
    canHeal = caster,
    { spell = "Mark of the Wild", aura = { "Mark of the Wild", "Gift of the Wild" }, minutes = 30,
      who = function() return true end },
    { spell = "Thorns", minutes = 10, who = function() return true end },
}

-- Curses and poisons on you or your group (Engine Dispel). Caster form only.
local dispels = {
    canCast = caster,
    { spell = "Remove Curse", types = { Curse = true } },
    { spell = "Abolish Poison", types = { Poison = true } },
    { spell = "Cure Poison", types = { Poison = true } },
}

-- What the key and each modifier cast, form by form (the first spell of a
-- list you know; no spell twice in a form). Read at the pull (fightKeys) and
-- handed to the game for a change of form in a fight (formKeys).
local FORMS   -- (built once: the key asks ten times a second)
local function druidForms()
    if FORMS then return FORMS end
    local caster = { key = "Wrath", ctrl = { "Moonfire", "Entangling Roots" }, shift = { "Entangling Roots", "Nature's Grasp" },
                     alt = { "Nature's Grasp", "War Stomp" }, more = { "Entangling Roots", "Nature's Grasp", "War Stomp" } }
    local bear = { key = "Maul", ctrl = { "Swipe", "Demoralizing Roar" }, shift = { "Bash", "Growl", "Demoralizing Roar" },
                   alt = { "Enrage", "Growl" }, more = { "Demoralizing Roar", "Growl", "Enrage" } }
    local cat = { key = "Claw", ctrl = { "Ferocious Bite", "Rip", "Rake" }, shift = { "Rake", "Rip" },
                  alt = { "Faerie Fire (Feral)", "Faerie Fire", "Tiger's Fury", "Dash" }, more = { "Rip", "Prowl" } }
    -- No empty presses (0.35.396: "notice how many little squares are missing ...
    -- we could have Nature's Grasp or Entangling Roots or sleep: the icons should
    -- always be filled with useful skills"). At level 22 a cat knows Claw and
    -- Rake and little else on these lists, so two presses were bare. After each
    -- press's own spells come the form's other useful ones, then the caster's
    -- that get you out of trouble (casting one takes you out of the form: its
    -- tooltip says so). First you know that no other press has, as before.
    local out = { "Nature's Grasp", "Entangling Roots", "Hibernate", "Moonfire", "Faerie Fire" }
    local fill = {
        caster = { "Hibernate", "Faerie Fire", "Starfire", "Insect Swarm", "Soothe Animal", "Thorns" },
        -- (0.35.988) Feral Charge, each form's own (the talent's text: "Requires Bear Form, Dire Bear Form";
        -- the game also casts "Feral Charge (Cat)" in Cat Form), and Shred, which only the prowl list had.
        bear = { "Faerie Fire (Feral)", "Challenging Roar", "Frenzied Regeneration", "Feral Charge (Bear)", "Feral Charge" },
        cat = { "Faerie Fire (Feral)", "Dash", "Cower", "Shred", "Feral Charge (Cat)", "Prowl" },
    }
    local function filled(form, also)
        for _, slot in ipairs({ "ctrl", "shift", "alt", "more" }) do
            local list = {}
            for _, spell in ipairs(form[slot] or {}) do list[#list + 1] = spell end
            for _, extra in ipairs(also) do
                for _, spell in ipairs(extra) do list[#list + 1] = spell end
            end
            form[slot] = list
        end
    end
    filled(caster, { fill.caster })
    filled(bear, { fill.bear, out })
    filled(cat, { fill.cat, out })
    -- Prowling in Cat Form: the opener on the key, the rest as in Cat Form, but Ctrl + Shift is Prowl
    -- itself, to step out of stealth (0.35.648: "once I'm in prowl, I can't get out with Flow buttons ... I
    -- have to have it on my actual action bar to get out of it"; Rip there needed combo points stealth never has).
    local prowlMore = { "Prowl" }
    for _, spell in ipairs(cat.more) do if spell ~= "Prowl" then prowlMore[#prowlMore + 1] = spell end end
    local prowl = { form = "Cat Form", key = { "Ravage", "Pounce", "Shred", "Rake", "Claw" },
                    ctrl = cat.ctrl, shift = cat.shift, alt = cat.alt, more = prowlMore }
    FORMS = { none = caster, ["Moonkin Form"] = caster, ["Bear Form"] = bear, ["Dire Bear Form"] = bear, ["Cat Form"] = cat,
              stealth = prowl }
    return FORMS
end

ns:Register("rotation", "DRUID", {
    guide = guide,
    groupBuffs = groupBuffs,
    dispels = dispels,

    -- Self-heals, considered before anything else (see Engine HealDecision).
    -- In Cat or Bear Form they're not usable, so they're skipped there.
    heals = { "Regrowth", "Healing Touch", "Rejuvenation" },
    -- Several enemies on you: this before the heals (Engine E:Overwhelmed).
    overwhelmed = overwhelmed,
    -- Spells that wait for your next swing instead of going off at once: the
    -- target button blinks red while one waits (Display.lua, E.UpdateQueued).
    nextSwing = { "Maul" },
    -- Shifts form: Flow learns which spells take you out of a form and says
    -- so in their tooltips (Modules/Rotation/FormSpells.lua).
    shapeshifts = true,
    -- You hold the enemies only in these (TankHeal.lua: as a cat or yourself you heal as ever, whatever your role).
    tankForms = BEAR,
    -- Heals over time: put on early (Engine EarlyHeal), counted as on you for
    -- their duration after you cast them.
    hots = { "Rejuvenation" },
    hotDuration = { Rejuvenation = 12 },
    -- Regrowth heals at once and then for 21 s more: while that's on you it
    -- isn't suggested again (Engine EarlyHeal).
    lingers = { Regrowth = 21 },

    -- What the cast key stays on for a fight (it can't change in combat):
    -- the form's main attack, so pressing it all fight keeps hitting.
    -- Moonfire, Rake and Roar show on the Flow icon to press yourself.
    pullLock = function(s, engine)
        if s and (s.kind == "heal" or s.kind == "emergency") then s = nil end
        if inCat() then
            -- Prowling: the opener, when the game is set to move the key on
            -- once stealth breaks (else it would sit on the key all fight).
            if stealthed() and ns.cast and ns.cast.StealthReady and ns.cast.StealthReady() then
                for _, spell in ipairs(OPENERS) do
                    if engine:Knows(spell) then return spell end
                end
            end
            if engine:Knows("Claw") then return "Claw" end
        elseif inBear() then
            if engine:Knows("Maul") then return "Maul" end
        elseif engine:Knows("Wrath") then
            return "Wrath"
        end
        return s and s.spell
    end,

    -- The target button's queue (Queue.lua): what Ctrl + key and Alt + key cast
    -- in a fight, for the form you're in at the pull (the first you know).
    -- Caster: Moonfire beside Wrath on Ctrl; Entangling Roots on Ctrl + Shift
    -- (to hold a mob off you while you cast); on Alt, when no healthstone or
    -- potion holds it, Nature's Grasp, else War Stomp.
    -- Cat: your finisher beside Claw (Rake until you have one). Bear: Swipe
    -- beside Maul, Bash to stop a cast.
    -- Shift + key is your heal; Alt is your healthstone or potion if you carry one.
    -- (0.35.227: one list for both: what a form's presses are at the pull and
    -- after a change of form mid-fight. Two lists disagreed: Bash could be on
    -- two presses.)
    fightKeys = function()
        local all = druidForms()
        local k = all[A.Form() or "none"] or all.none
        if k == all["Cat Form"] and stealthed() then k = all.stealth end   -- (0.35.648: prowling: Prowl on Ctrl + Shift, to leave it)
        return { ctrl = k.ctrl, shift = k.shift, alt = k.alt, more = k.more }
    end,

    -- What the key and Ctrl + key cast in each form, for a change of form
    -- in the middle of a fight (Cast.lua: the key follows your form).
    formKeys = function() return druidForms() end,

    -- (0.35.881) What a form the lists above don't describe can cast (Modules/Rotation/FormsNoList.lua):
    -- in Aquatic Form and Travel Form, nothing but a change of form (and an item: a potion). A form left
    -- out here gets the same: only what Flow has seen keep it, or a button's own heal or cure, or your pin.
    -- (The pull record had Wrath on the key and caster and cat spells on every press in Aquatic Form.)
    formCasts = { ["Aquatic Form"] = {}, ["Travel Form"] = {} },

    -- Default priority (first match wins).
    priority = join(buffs, melee, cat, bear, roots, casterDamage),

    -- Per fight type (see Modules/Fight/FightTypes.lua). Missing types use `priority`.
    priorities = {
        aoe = join(buffs, melee, cat, bearAoe, bear, casterDamage),   -- (several mobs: no roots, they keep coming)
        -- Long fights: the cat's sustained order (catLong, above); the rest as usual.
        boss = join(buffs, melee, catLong, bear, roots, casterDamage),
        elite = join(buffs, melee, catLong, bear, roots, casterDamage),
        tough = join(buffs, melee, catLong, bear, roots, casterDamage),
    },
})
