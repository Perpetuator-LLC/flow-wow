-- Levelling builds for every class but the druid, so /flow talents
-- (Modules/Talents.lua) lays a build over their trees too. The druid's build
-- is in Classes/Druid/Data.lua, read from the game. These are NOT read from
-- the game: written from general knowledge of each class (ported from the
-- Z-Flow class packs), so each is marked untested and Flow Talents says so
-- ("not checked in game yet"), in the window and in the confirmation before
-- spending. A talent the game doesn't have under that name is shown as "left
-- out" and skipped. Flow spends a point only after you confirm it. When a
-- build has been checked in game (/flow talents dump), give it its own
-- registration without `untested` and drop its entry here.

local _, ns = ...

local function build(class, b)
    b.untested = true   -- (Flow Talents: "not checked in game yet")
    ns:Register("talentBuild", class, b)
end

build("HUNTER", {
    name = "Beast Mastery levelling build",
    role = "dps",
    trees = { "Beast Mastery", "Marksmanship", "Survival" },
    order = {
        { "Improved Aspect of the Hawk", 5, why = "Your ranged attacks now and then gain speed, with the aspect you keep on." },
        { "Endurance Training", 5, why = "Your pet has more health, so it holds the enemy longer." },
        { "Unleashed Fury", 5, why = "Your pet hits harder, and it does much of your killing." },
        { "Ferocity", 5, why = "Your pet lands more critical hits." },
        { "Spirit Bond", 2, why = "You and your pet heal over time, so fewer rests between pulls." },
        { "Intimidation", 1, why = "A pet attack that stuns the enemy and pulls it back off you." },
        { "Bestial Swiftness", 1, why = "Your pet runs faster outdoors, so it reaches the enemy first." },
        { "Improved Mend Pet", 2, why = "Mend Pet costs less and can clear a curse or poison from your pet." },
        { "Bestial Discipline", 2, why = "Your pet builds focus faster, so it uses its attacks more often." },
        { "Frenzy", 5, why = "Your pet attacks faster after its critical hits." },
        { "Bestial Wrath", 1, why = "A cooldown that makes your pet hit much harder for a short time." },
    },
})

build("MAGE", {
    name = "Frost levelling build",
    role = "dps",
    trees = { "Arcane", "Fire", "Frost" },
    order = {
        { "Improved Frostbolt", 5, why = "Frostbolt casts faster, the spell you cast most." },
        { "Elemental Precision", 3, why = "Fewer of your frost and fire spells are resisted." },
        { "Ice Shards", 5, why = "Frost spell crits hit harder." },
        { "Permafrost", 3, why = "Your chill effects last longer and slow more." },
        { "Piercing Ice", 3, why = "More damage from every frost spell." },
        { "Cold Snap", 1, why = "Resets your frost cooldowns when a pull goes wrong." },
        { "Frost Channeling", 3, why = "Frost spells cost less mana, so fewer drinking breaks." },
        { "Shatter", 5, why = "More crits on a frozen enemy, after Frost Nova." },
        { "Ice Block", 1, why = "Stops all damage for a few seconds to get out of trouble." },
        { "Improved Cone of Cold", 3, why = "More damage from Cone of Cold on enemies close in." },
        { "Winter's Chill", 5, why = "Your frost spells make the enemy easier to crit." },
        { "Ice Barrier", 1, why = "An absorb shield you can cast before a pull." },
    },
})

build("PALADIN", {
    name = "Retribution levelling build",
    role = "dps",
    trees = { "Holy", "Protection", "Retribution" },
    order = {
        { "Benediction", 5, why = "Your seals and judgements cost less mana." },
        { "Improved Judgement", 2, why = "You can judge more often." },
        { "Deflection", 3, why = "You parry more, so you take less damage while you fight." },
        { "Conviction", 5, why = "More critical hits with your weapon." },
        { "Seal of Command", 1, why = "A seal that adds holy damage to your slow two-handed swings." },
        { "Vindication", 3, why = "Your hits now and then lower the strength and agility of the enemy." },
        { "Pursuit of Justice", 1, why = "You run faster, so less time walking between pulls." },
        { "Two-Handed Weapon Specialization", 3, why = "More damage with the two-handed weapon you level with." },
        { "Sanctity Aura", 1, why = "An aura that adds to the holy damage of your seal." },
        { "Eye for an Eye", 1, why = "Part of the damage of a critical hit on you is dealt back." },
        { "Vengeance", 5, why = "After a critical hit, your damage goes up for a while." },
        { "Repentance", 1, why = "Holds one humanoid still, for a second enemy that joins the fight." },
    },
})

build("PRIEST", {
    name = "Shadow levelling build",
    role = "dps",
    trees = { "Discipline", "Holy", "Shadow" },
    order = {
        { "Spirit Tap", 5, why = "A kill gives you spirit, so your mana comes back faster between pulls." },
        { "Improved Shadow Word: Pain", 2, why = "Shadow Word: Pain lasts longer for the same mana." },
        { "Shadow Focus", 5, why = "Fewer of your shadow spells are resisted." },
        { "Mind Flay", 1, why = "A channelled spell that damages and slows the enemy, your main filler." },
        { "Improved Mind Blast", 2, why = "Mind Blast is ready again sooner." },
        { "Shadow Reach", 3, why = "Your shadow spells reach farther." },
        { "Improved Fade", 2, why = "Fade is ready again sooner, for when the enemy turns on you in a group." },
        { "Vampiric Embrace", 1, why = "Part of your shadow damage heals you and your group." },
        { "Shadow Affinity", 3, why = "Your shadow spells make less threat." },
        { "Silence", 1, why = "Stops an enemy caster from casting for a few seconds." },
        { "Darkness", 5, why = "More damage from every shadow spell." },
        { "Shadowform", 1, why = "More shadow damage and less physical damage taken." },
    },
})

build("ROGUE", {
    name = "Combat levelling build",
    role = "dps",
    trees = { "Assassination", "Combat", "Subtlety" },
    order = {
        { "Improved Sinister Strike", 2, why = "Sinister Strike costs less energy, the attack you use most." },
        { "Lightning Reflexes", 5, why = "You dodge more, so you take less damage." },
        { "Precision", 5, why = "Fewer of your weapon attacks miss." },
        { "Riposte", 1, why = "A strike after you parry that also disarms the enemy." },
        { "Endurance", 2, why = "Sprint and Evasion are ready again sooner." },
        { "Dual Wield Specialization", 5, why = "More damage from your off-hand weapon." },
        { "Blade Flurry", 1, why = "For a short time you attack faster and hit a second enemy too." },
        { "Sword Specialization", 5, why = "Your sword hits now and then give an extra attack." },
        { "Weapon Expertise", 2, why = "More skill with swords, so fewer misses and glancing blows." },
        { "Aggression", 3, why = "More damage from Sinister Strike and Eviscerate." },
        { "Adrenaline Rush", 1, why = "Your energy comes back much faster for a short time." },
    },
})

build("SHAMAN", {
    name = "Enhancement levelling build",
    role = "dps",
    trees = { "Elemental", "Enhancement", "Restoration" },
    order = {
        { "Ancestral Knowledge", 5, why = "More mana, so longer between drinking breaks." },
        { "Thundering Strikes", 5, why = "More critical hits with your weapon." },
        { "Two-Handed Axes and Maces", 1, why = "Lets you wield a two-handed axe or mace." },
        { "Improved Ghost Wolf", 2, why = "Ghost Wolf comes faster, so less time walking between pulls." },
        { "Enhancing Totems", 2, why = "Your strength and agility totems give more." },
        { "Flurry", 5, why = "After a critical hit, your next few swings come faster." },
        { "Elemental Weapons", 3, why = "Your Rockbiter and Windfury weapon enchants are stronger." },
        { "Parry", 1, why = "You can parry, so you take less damage while you fight." },
        { "Toughness", 1, why = "More armor from your items." },
        { "Weapon Mastery", 5, why = "More damage with every weapon." },
        { "Stormstrike", 1, why = "A strike that hits twice and makes your next nature spells hit harder." },
    },
})

build("WARLOCK", {
    name = "Affliction levelling build",
    role = "dps",
    trees = { "Affliction", "Demonology", "Destruction" },
    order = {
        { "Improved Corruption", 5, why = "Corruption casts faster, then instantly." },
        { "Improved Curse of Agony", 3, why = "More damage from Curse of Agony." },
        { "Suppression", 2, why = "Fewer of your affliction spells are resisted." },
        { "Amplify Curse", 1, why = "Makes your next curse stronger." },
        { "Nightfall", 2, why = "Your drains sometimes give an instant Shadow Bolt." },
        { "Fel Concentration", 5, why = "Damage taken pushes back your drains less." },
        { "Grim Reach", 2, why = "Your affliction spells reach farther." },
        { "Siphon Life", 1, why = "A damage over time that heals you." },
        { "Shadow Mastery", 5, why = "More damage from every shadow spell." },
    },
})

build("WARRIOR", {
    name = "Arms levelling build",
    role = "dps",
    trees = { "Arms", "Fury", "Protection" },
    order = {
        { "Improved Heroic Strike", 3, why = "Heroic Strike costs less rage." },
        { "Deflection", 2, why = "You parry more, so you take less damage." },
        { "Improved Charge", 2, why = "Charge gives more rage to start the fight." },
        { "Tactical Mastery", 3, why = "You keep rage when you change stance, for Overpower and Hamstring." },
        { "Anger Management", 1, why = "You gain rage slowly even out of a hit." },
        { "Deep Wounds", 3, why = "Your critical hits make the enemy bleed." },
        { "Improved Overpower", 1, why = "Overpower lands more critical hits." },
        { "Two-Handed Weapon Specialization", 5, why = "More damage with the two-handed weapon you level with." },
        { "Impale", 2, why = "Your critical hits with abilities deal more damage." },
        { "Sweeping Strikes", 1, why = "Your next few attacks also hit a second enemy." },
        { "Axe Specialization", 5, why = "More critical hits with an axe." },
        { "Improved Hamstring", 2, why = "Hamstring now and then roots the enemy, so it cannot run off." },
        { "Mortal Strike", 1, why = "A heavy strike that also cuts the healing the enemy takes." },
    },
})
