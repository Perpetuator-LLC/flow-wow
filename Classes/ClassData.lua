-- Class data (specs, levelling advice, stat weights, weapon speed) for the
-- classes Flow has no class folder for yet, so /flow spec, the gear scoring
-- and the weapon-speed notes work for them too. Paladin and Druid keep
-- theirs in Classes/<Class>/Data.lua.
-- NOT read from the game: ported from the Z-Flow class packs
-- (ZFlow/Classes/<Class>.lua), which were written from general knowledge of
-- each class (marked "first guess" there). The numbers are relative and need a
-- check in the game client. What a class can equip is not here: Gear/Score.lua
-- already carries it (CLASS_PROFICIENCY). When a class gets its own folder,
-- give it class data read from the game and drop its entry here.

local _, ns = ...

-- A built-in icon per class and role (0.35.982), each that spec's signature spell, for when neither the game
-- nor the class data names one (Modules/SpecIcons.lua). Druid and Paladin give theirs in their own class data.
ns.SPEC_ICON_BUILTIN = {
    HUNTER  = { dps = "Interface\\Icons\\Ability_Marksmanship" },
    MAGE    = { dps = "Interface\\Icons\\Spell_Frost_FrostBolt02" },
    PRIEST  = { dps = "Interface\\Icons\\Spell_Shadow_ShadowWordPain", heal = "Interface\\Icons\\Spell_Holy_GreaterHeal" },
    ROGUE   = { dps = "Interface\\Icons\\Ability_Rogue_Eviscerate" },
    SHAMAN  = { dps = "Interface\\Icons\\Spell_Nature_LightningShield", caster = "Interface\\Icons\\Spell_Nature_Lightning", heal = "Interface\\Icons\\Spell_Nature_MagicImmunity" },
    WARLOCK = { dps = "Interface\\Icons\\Spell_Shadow_DeathCoil" },
    WARRIOR = { dps = "Interface\\Icons\\Ability_Warrior_SavageBlow", tank = "Interface\\Icons\\Ability_Warrior_DefensiveStance" },
}
-- Last of all, an icon for the role itself, so a role a class doesn't have (a warlock's heal) is never a
-- bare coloured square either.
ns.ROLE_ICON_FALLBACK = {
    dps  = "Interface\\Icons\\INV_Sword_04",
    heal = "Interface\\Icons\\Spell_Holy_Heal",
    tank = "Interface\\Icons\\Ability_Defend",
    caster = "Interface\\Icons\\Spell_Nature_StarFall",
}

ns:Register("class", "HUNTER", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Marksmanship" },
    },

    leveling = {
        role = "dps",
        why = {
            "Your pet holds the enemy while you shoot from range, so you take few hits.",
            "Little time is lost between fights: it is the pet's health you look after, not your own.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_AGILITY_SHORT = 1.0,
            ITEM_MOD_ATTACK_POWER_SHORT = 0.5,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_INTELLECT_SHORT = 0.25,
            ITEM_MOD_SPIRIT_SHORT = 0.05,
            ITEM_MOD_STRENGTH_SHORT = 0.1,
            ITEM_MOD_CRIT_RATING_SHORT = 0.8,
            ITEM_MOD_HIT_RATING_SHORT = 0.9,
            ITEM_MOD_HASTE_RATING_SHORT = 0.5,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.0,
            RESISTANCE0_NAME = 0.05,
        },
    },
})

ns:Register("class", "MAGE", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Frost" },
    },

    leveling = {
        role = "dps",
        why = {
            "Slowing and rooting enemies keeps them away from you, so you take few hits.",
            "Fights are safe more than fast, and the water you conjure fills your mana between them.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_INTELLECT_SHORT = 1.0,
            ITEM_MOD_SPELL_POWER_SHORT = 0.9,
            ITEM_MOD_HIT_RATING_SHORT = 0.8,
            ITEM_MOD_CRIT_RATING_SHORT = 0.7,
            ITEM_MOD_HASTE_RATING_SHORT = 0.5,
            ITEM_MOD_MASTERY_RATING_SHORT = 0.4,
            ITEM_MOD_VERSATILITY = 0.4,
            ITEM_MOD_SPIRIT_SHORT = 0.3,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_MANA_REGENERATION_SHORT = 0.8,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 0.5,
            RESISTANCE0_NAME = 0.02,
        },
    },
})

ns:Register("class", "PRIEST", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Shadow" },
        heal = { name = "Holy" },
    },

    leveling = {
        role = "dps",
        why = {
            "Damage that ticks over time, behind a shield, kills at a steady pace alone.",
            "Healing talents kill slowly alone. You can still heal a dungeon at your level without them.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_INTELLECT_SHORT = 1.0,
            ITEM_MOD_SPELL_POWER_SHORT = 0.9,
            ITEM_MOD_SPIRIT_SHORT = 0.6,
            ITEM_MOD_STAMINA_SHORT = 0.4,
            ITEM_MOD_HIT_RATING_SHORT = 0.8,
            ITEM_MOD_CRIT_RATING_SHORT = 0.5,
            ITEM_MOD_HASTE_RATING_SHORT = 0.6,
            ITEM_MOD_MANA_REGENERATION_SHORT = 1.0,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 1.0,
            RESISTANCE0_NAME = 0.03,
        },
        heal = {
            ITEM_MOD_INTELLECT_SHORT = 1.0,
            ITEM_MOD_SPELL_HEALING_DONE_SHORT = 0.9,
            ITEM_MOD_SPELL_POWER_SHORT = 0.85,
            ITEM_MOD_MANA_REGENERATION_SHORT = 1.5,
            ITEM_MOD_SPIRIT_SHORT = 0.7,
            ITEM_MOD_STAMINA_SHORT = 0.3,
            ITEM_MOD_CRIT_RATING_SHORT = 0.5,
            ITEM_MOD_HASTE_RATING_SHORT = 0.6,
            RESISTANCE0_NAME = 0.03,
        },
    },
})

ns:Register("class", "ROGUE", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Combat / Assassination / Subtlety" },
    },

    leveling = {
        role = "dps",
        why = {
            "A rogue has one role. Steady weapon damage and energy that comes back by itself mean little rest between fights.",
            "Stealth lets you choose your fights and skip the ones you do not want.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_AGILITY_SHORT = 1.0,
            ITEM_MOD_STRENGTH_SHORT = 0.5,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_ATTACK_POWER_SHORT = 0.5,
            ITEM_MOD_CRIT_RATING_SHORT = 0.8,
            ITEM_MOD_HIT_RATING_SHORT = 0.9,
            ITEM_MOD_HASTE_RATING_SHORT = 0.7,
            ITEM_MOD_MASTERY_RATING_SHORT = 0.6,
            ITEM_MOD_VERSATILITY = 0.6,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.0,
            RESISTANCE0_NAME = 0.05,
        },
    },

    weaponSpeed = {
        dps = { prefer = "slow", why = "Sinister Strike and Backstab hit for weapon damage, so a slow main hand hits harder for the same energy" },
    },
})

ns:Register("class", "SHAMAN", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Enhancement" },
        caster = { name = "Elemental" },   -- (the second kind of damage: Modules/Roles.lua)
        heal = { name = "Restoration" },
    },

    leveling = {
        role = "dps",
        why = {
            "Weapon hits with a weapon enchant on, and a shock now and then, kill at a steady pace for little mana.",
            "You can still heal yourself between fights, and heal a dungeon at your level without healing talents.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_STRENGTH_SHORT = 1.0,
            ITEM_MOD_AGILITY_SHORT = 0.7,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_INTELLECT_SHORT = 0.3,
            ITEM_MOD_SPIRIT_SHORT = 0.1,
            ITEM_MOD_ATTACK_POWER_SHORT = 0.5,
            ITEM_MOD_CRIT_RATING_SHORT = 0.8,
            ITEM_MOD_HIT_RATING_SHORT = 0.9,
            ITEM_MOD_HASTE_RATING_SHORT = 0.6,
            ITEM_MOD_SPELL_POWER_SHORT = 0.2,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.0,
            RESISTANCE0_NAME = 0.07,
        },
        -- Elemental: as the druid's Balance (Druid/Data.lua says what each goes by), a little more for critical strikes and
        -- mail's armor, next to nothing for spirit.
        caster = {
            ITEM_MOD_INTELLECT_SHORT = 1.0,
            ITEM_MOD_SPELL_POWER_SHORT = 1.0,
            ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 1.0,
            ITEM_MOD_MANA_REGENERATION_SHORT = 1.2,
            ITEM_MOD_HIT_RATING_SHORT = 0.8,
            ITEM_MOD_CRIT_RATING_SHORT = 0.8,
            ITEM_MOD_HASTE_RATING_SHORT = 0.5,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_SPIRIT_SHORT = 0.1,
            RESISTANCE0_NAME = 0.05,
        },
        heal = {
            ITEM_MOD_INTELLECT_SHORT = 1.0,
            ITEM_MOD_SPELL_HEALING_DONE_SHORT = 0.9,
            ITEM_MOD_SPELL_POWER_SHORT = 0.85,
            ITEM_MOD_MANA_REGENERATION_SHORT = 1.5,
            ITEM_MOD_SPIRIT_SHORT = 0.4,
            ITEM_MOD_STAMINA_SHORT = 0.3,
            ITEM_MOD_CRIT_RATING_SHORT = 0.6,
            ITEM_MOD_HASTE_RATING_SHORT = 0.7,
            RESISTANCE0_NAME = 0.07,
        },
    },

    weaponSpeed = {
        dps = { prefer = "slow", why = "Windfury Weapon and Stormstrike hit for weapon damage, so a slow weapon makes each extra swing bigger" },
    },
})

ns:Register("class", "WARLOCK", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Affliction" },
    },

    leveling = {
        role = "dps",
        why = {
            "Curses and other damage over time wear several enemies down while your demon holds them.",
            "You can turn health into mana and drain health back, so you seldom sit to drink.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_SPELL_POWER_SHORT = 1.0,
            ITEM_MOD_INTELLECT_SHORT = 0.9,
            ITEM_MOD_STAMINA_SHORT = 0.6,
            ITEM_MOD_HIT_RATING_SHORT = 0.8,
            ITEM_MOD_CRIT_RATING_SHORT = 0.6,
            ITEM_MOD_HASTE_RATING_SHORT = 0.5,
            ITEM_MOD_MASTERY_RATING_SHORT = 0.4,
            ITEM_MOD_VERSATILITY = 0.4,
            ITEM_MOD_SPIRIT_SHORT = 0.3,
            ITEM_MOD_MANA_REGENERATION_SHORT = 0.7,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 0.5,
            RESISTANCE0_NAME = 0.02,
        },
    },
})

ns:Register("class", "WARRIOR", {
    untested = true,   -- (written from general knowledge: /flow spec says so)
    specs = {
        dps  = { name = "Arms / Fury" },
        tank = { name = "Protection" },
    },

    leveling = {
        role = "dps",
        why = {
            "A big two-handed weapon is your fastest way to kill alone.",
            "Tanking talents make killing alone slow. With a shield on you can still tank a dungeon at your level without them.",
        },
    },

    weights = {
        dps = {
            ITEM_MOD_STRENGTH_SHORT = 1.0,
            ITEM_MOD_AGILITY_SHORT = 0.6,
            ITEM_MOD_STAMINA_SHORT = 0.35,
            ITEM_MOD_ATTACK_POWER_SHORT = 0.5,
            ITEM_MOD_CRIT_RATING_SHORT = 0.8,
            ITEM_MOD_HIT_RATING_SHORT = 0.9,
            ITEM_MOD_HASTE_RATING_SHORT = 0.6,
            ITEM_MOD_MASTERY_RATING_SHORT = 0.6,
            ITEM_MOD_VERSATILITY = 0.6,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 3.0,
            RESISTANCE0_NAME = 0.07,
        },
        tank = {
            ITEM_MOD_STAMINA_SHORT = 1.0,
            RESISTANCE0_NAME = 0.10,
            ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 1.2,
            ITEM_MOD_DODGE_RATING_SHORT = 1.0,
            ITEM_MOD_PARRY_RATING_SHORT = 0.9,
            ITEM_MOD_BLOCK_RATING_SHORT = 0.6,
            ITEM_MOD_BLOCK_VALUE_SHORT = 0.3,
            ITEM_MOD_STRENGTH_SHORT = 0.6,
            ITEM_MOD_AGILITY_SHORT = 0.5,
            ITEM_MOD_HIT_RATING_SHORT = 0.5,
            ITEM_MOD_VERSATILITY = 0.7,
            ITEM_MOD_DAMAGE_PER_SECOND_SHORT = 0.6,
        },
    },

    weaponSpeed = {
        dps = { prefer = "slow", why = "Mortal Strike, Whirlwind and Overpower hit for weapon damage, so a slow weapon hits harder for the same rage" },
        tank = { prefer = "fast", why = "more swings to turn into Heroic Strike, so threat comes steadily" },
    },
})
