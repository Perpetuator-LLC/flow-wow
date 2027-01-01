-- Rotations for the seven classes Flow had none for: Hunter, Mage, Priest,
-- Rogue, Shaman, Warlock, Warrior.
--
-- Where this comes from: the Z-Flow class packs (ZFlow/Classes/<Class>.lua)
-- hold the spell lists, upkeep buffs, heals and interrupts. Those were written
-- from general knowledge of the classes and marked "first guess": NOTHING here
-- was read from the game, a guide or another addon, and none of it has been
-- tried in the client. Treat every list as a first draft to be checked in play.
--
-- What is carried over, and what is not:
--   * kept: self buffs (armor, shouts, shields) out of a fight, auto attack,
--     the single-target attack list, a group attack, self-heals, and the
--     Alt key's interrupt or stun;
--   * (0.35.983) damage-over-time spells are in now, for the warlock, priest and hunter: each only
--     while A.Debuff says yours is not on the target (see dot() below);
--   * (stage b of Flow Unit Frames) the buffs for your group and what takes off a curse, poison, disease or magic are in now
--     (groupBuffs, dispels): the spells' ranks were read from combat logs;
--   * left out on purpose: (until 0.35.983 damage-over-time spells: no debuff read here, so
--     they would be suggested again and again), pets, stealth and stances,
--     channelled spells and wands.
--
-- Safety: every rule names a spell, and the engine skips a spell you don't
-- know, so the lists can run ahead of your level. Rules read only the engine's
-- own context and ns.api (Buff, IsCurrent), which cope with hidden values.

local _, ns = ...
local A = ns.api

-- Is any of `names` on you with more than `secs` left? (A.Buff copes with
-- auras the game hides; then it answers from what you cast.)
local function haveAny(names, secs)
    local set = {}
    for _, n in ipairs(names) do set[n] = true end
    local found, left = A.Buff("player", function(n) return n and set[n] or false end)
    if not found then return false end
    return (left or 0) > secs
end

-- A buff rule: out of a fight, none of `group` up (or under `secs` left).
local function upkeep(spell, group, secs, reason)
    return ns.rotation.KeepRule{ spell = spell, reason = reason or "Keep it up", held = ns.rotation.HeldInFight,
        missing = function() return not haveAny(group, secs or 0) end }
end

-- A self buff that is one of several (armors, auras): only the first one in
-- `group` you know is asked for; `group` is best first.
local function oneOf(group, secs, reason)
    local out = {}
    for _, spell in ipairs(group) do
        out[#out + 1] = ns.rotation.KeepRule{
            spell = spell, reason = reason, held = ns.rotation.HeldInFight,
            missing = function(c)
                for _, better in ipairs(group) do
                    if better == spell then break end
                    if c.engine:Knows(better) then return false end
                end
                return not haveAny(group, secs or 0)
            end,
        }
    end
    return out
end

local function hit(spell, reason, when)
    return { spell = spell, target = true, reason = reason, adaptive = false,
        when = when or function(c) return c.hostile end }
end

-- (0.35.983) An effect of yours that stays on the target (Corruption, Immolate, a sting): only while
-- it isn't there, or is about to end. A.Debuff reads your own effects on the target, and where the
-- game hides them goes by what you cast (Compat.lua). Until this there were none here at all.
local function dot(spell, reason)
    return hit(spell, reason or (spell .. " isn't on the target"), function(c)
        if not c.hostile then return false end
        local ok, found, left = pcall(A.Debuff, "target", spell)
        return not (ok and found and (left or 0) > 1.5)
    end)
end

local function melee()
    return {
        { spell = "Attack", target = true, reason = "Start attacking",
          when = function(c) return c.hostile and not A.IsCurrent("Attack") end },
        { spell = "Auto Attack", target = true, reason = "Start attacking",
          when = function(c) return c.hostile and not A.IsCurrent("Auto Attack") end },
    }
end

local join = ns.rotation.JoinRules

local function inFight(c) return c.inCombat and true or false end

-- Rogue finishers need combo points; ask the game, and say nothing if it
-- won't tell.
local function comboPoints()
    if not GetComboPoints then return nil end
    local ok, n = pcall(GetComboPoints, "player", "target")
    if not ok then return nil end
    return A.Safe(n)
end

-- The registration -----------------------------------------------------------

-- (0.35.897, review of pull request 57) Every rotation here is a first guess: it is marked
-- untested, so Flow uses it only when you turn it on (ns.rotation.InUse, Flow Settings, Easy
-- keys), and each suggestion's reason says it hasn't been checked in game.
local function mark(list)
    for _, rule in ipairs(list or {}) do
        if not rule.untestedSaid then
            rule.untestedSaid = true
            rule.reason = (rule.reason or rule.spell) .. " (" .. ns.rotation.UNTESTED .. ")"
        end
    end
end

local function register(class, def)
    -- Never replace a rotation another file already registered for the class.
    if ns:Get("rotation", class) then return end
    def.untested = true
    mark(def.priority)
    for _, list in pairs(def.priorities or {}) do mark(list) end
    ns:Register("rotation", class, def)
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "keys", label = ns.rotation.FIRST_GUESS_LABEL,
        tip = "Hunter, Mage, Priest, Rogue, Shaman, Warlock and Warrior: what your key suggests, written from general "
            .. "knowledge of the class and never tried in the game. Off, your key suggests nothing for these classes, "
            .. "as before. Druid and Paladin aren't changed by this.",
        synonyms = { "rotation", "first guess", "untested rotation" },
        get = function() return ns.rotation.FirstGuessOn() end,
        set = function(on) ns.db.rotation.firstGuess = on and true or nil end }
end

local function fightKeys(ctrl, alt)
    return function() return { ctrl = ctrl, alt = alt } end
end

-- (0.35.983) fightOrder: the fight's spells, best first: the order they take the easy buttons' presses
-- in (Modules/Rotation/FightOrder.lua: button 1's key, button 2's key, then each one's Shift, Ctrl ...).
-- Used for where the spells sit even while the rotation itself is off (a key that casts your first
-- fight spell beats an empty one); like everything here, a first guess, not checked in game.

-- Who has any use for intellect: everybody with mana.
local function mana(u) return u.class ~= "WARRIOR" and u.class ~= "ROGUE" end
local function anybody() return true end

register("MAGE", {
    heals = {},
    groupBuffs = { { spell = "Arcane Intellect", aura = { "Arcane Intellect", "Arcane Brilliance" }, minutes = 30, rebuff = 60, who = mana } },
    dispels = { { spell = "Remove Lesser Curse", types = { Curse = true } } },
    fightKeys = fightKeys({ "Fire Blast", "Frost Nova" }, { "Counterspell" }),
    fightOrder = { "Fire Blast", "Frostbolt", "Fireball", "Arcane Missiles", "Frost Nova", "Cone of Cold", "Arcane Explosion", "Counterspell", "Scorch" },
    priority = join(
        oneOf({ "Mage Armor", "Ice Armor", "Frost Armor" }, 30, "No armor on"),
        { upkeep("Arcane Intellect", { "Arcane Intellect", "Arcane Brilliance" }, 60, "Arcane Intellect missing or running out") },
        {
            hit("Fire Blast", "Fire Blast: instant damage"),
            hit("Frostbolt", "Frostbolt: damage, and it slows"),
            hit("Fireball", "Fireball", function(c) return c.hostile and not c.engine:Knows("Frostbolt") end),
        }),
    priorities = {
        aoe = join(
            oneOf({ "Mage Armor", "Ice Armor", "Frost Armor" }, 30, "No armor on"),
            { upkeep("Arcane Intellect", { "Arcane Intellect", "Arcane Brilliance" }, 60, "Arcane Intellect missing or running out") },
            { { spell = "Arcane Explosion", reason = "Several enemies", when = inFight } },
            { hit("Fire Blast", "Fire Blast: instant damage"), hit("Frostbolt", "Frostbolt"),
              hit("Fireball", "Fireball", function(c) return c.hostile and not c.engine:Knows("Frostbolt") end) }),
    },
})

register("PRIEST", {
    heals = { "Flash Heal", "Heal", "Greater Heal", "Lesser Heal" },
    -- (Not Shadow Protection: that's for some fights, and would be missing on everybody all the time.)
    groupBuffs = {
        { spell = "Power Word: Fortitude", aura = { "Power Word: Fortitude", "Prayer of Fortitude" }, minutes = 30, rebuff = 60, who = anybody },
        { spell = "Divine Spirit", aura = { "Divine Spirit", "Prayer of Spirit" }, minutes = 30, rebuff = 60, who = mana },
    },
    dispels = {
        { spell = "Dispel Magic", types = { Magic = true } },
        { spell = "Abolish Disease", types = { Disease = true } },
        { spell = "Cure Disease", types = { Disease = true } },
    },
    fightKeys = fightKeys({ "Mind Blast", "Smite" }, { "Psychic Scream" }),
    fightOrder = { "Shadow Word: Pain", "Mind Blast", "Smite", "Holy Fire", "Mind Flay", "Devouring Plague", "Psychic Scream" },
    priority = join(
        { upkeep("Power Word: Fortitude", { "Power Word: Fortitude", "Prayer of Fortitude" }, 60, "Fortitude missing or running out"),
          upkeep("Inner Fire", { "Inner Fire" }, 0, "Inner Fire is off") },
        {
            dot("Shadow Word: Pain"),
            hit("Mind Blast", "Mind Blast"),
            hit("Smite", "Smite"),
        }),
})

register("SHAMAN", {
    heals = { "Lesser Healing Wave", "Healing Wave" },
    dispels = { { spell = "Cure Poison", types = { Poison = true } }, { spell = "Cure Disease", types = { Disease = true } } },
    fightKeys = fightKeys({ "Stormstrike", "Earth Shock" }, { "Earth Shock" }),
    fightOrder = { "Stormstrike", "Flame Shock", "Earth Shock", "Lightning Bolt", "Frost Shock", "Chain Lightning" },
    priority = join(
        melee(),
        { upkeep("Lightning Shield", { "Lightning Shield", "Water Shield" }, 0, "No shield on") },
        {
            hit("Stormstrike", "Stormstrike"),
            hit("Earth Shock", "Earth Shock"),
            hit("Lightning Bolt", "Lightning Bolt", function(c) return c.hostile and not c.engine:Knows("Stormstrike") end),
        }),
})

register("WARLOCK", {
    heals = {},
    fightKeys = fightKeys({ "Shadow Bolt" }, {}),
    fightOrder = { "Corruption", "Curse of Agony", "Immolate", "Shadow Bolt", "Siphon Life", "Drain Life", "Searing Pain", "Curse of Weakness" },
    priority = join(
        oneOf({ "Fel Armor", "Demon Armor", "Demon Skin" }, 30, "No armor on"),
        { dot("Corruption"), dot("Curse of Agony"), dot("Immolate"), hit("Shadow Bolt", "Shadow Bolt") }),
})

register("WARRIOR", {
    heals = {},
    fightKeys = fightKeys({ "Mortal Strike", "Bloodthirst", "Heroic Strike" }, { "Pummel", "Shield Bash" }),
    fightOrder = { "Mortal Strike", "Bloodthirst", "Rend", "Heroic Strike", "Overpower", "Execute", "Thunder Clap", "Hamstring", "Pummel", "Shield Bash" },
    priority = join(
        { upkeep("Battle Shout", { "Battle Shout" }, 30, "Battle Shout missing or running out") },
        melee(),
        {
            hit("Execute", "Execute"),
            hit("Mortal Strike", "Mortal Strike"),
            hit("Bloodthirst", "Bloodthirst"),
            hit("Heroic Strike", "Heroic Strike: spend rage"),
        }),
    priorities = {
        aoe = join(
            { upkeep("Battle Shout", { "Battle Shout" }, 30, "Battle Shout missing or running out") },
            melee(),
            { { spell = "Thunder Clap", reason = "Several enemies", when = inFight },
              { spell = "Whirlwind", reason = "Several enemies", when = inFight } },
            { hit("Heroic Strike", "Heroic Strike: spend rage") }),
    },
})

register("ROGUE", {
    heals = {},
    fightKeys = fightKeys({ "Sinister Strike", "Eviscerate" }, { "Kick" }),
    fightOrder = { "Sinister Strike", "Eviscerate", "Slice and Dice", "Backstab", "Gouge", "Kick", "Kidney Shot" },
    priority = join(
        melee(),
        {
            hit("Eviscerate", "Eviscerate: spend your combo points", function(c)
                local cp = comboPoints()
                return c.hostile and cp ~= nil and cp >= 4
            end),
            hit("Sinister Strike", "Sinister Strike: build combo points"),
        }),
})

register("HUNTER", {
    heals = {},
    fightKeys = fightKeys({ "Arcane Shot", "Raptor Strike" }, { "Concussive Shot" }),
    fightOrder = { "Serpent Sting", "Arcane Shot", "Hunter's Mark", "Concussive Shot", "Multi-Shot", "Raptor Strike", "Wing Clip", "Mongoose Bite" },
    priority = join(
        { upkeep("Aspect of the Hawk", { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah",
            "Aspect of the Viper", "Aspect of the Wolf", "Aspect of the Beast", "Aspect of the Pack",
            "Aspect of the Wild", "Aspect of the Fox", "Aspect of the Eagle" }, 0, "No aspect on") },
        {
            hit("Raptor Strike", "Raptor Strike: they're in melee range"),
            dot("Serpent Sting"),
            hit("Arcane Shot", "Arcane Shot"),
            { spell = "Auto Shot", target = true, reason = "Start shooting",
              when = function(c) return c.hostile and not A.IsCurrent("Auto Shot") end },
        }),
})
