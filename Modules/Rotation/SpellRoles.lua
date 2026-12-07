-------------------------------------------------------------------------------
-- Flow - Rotation/SpellRoles.lua
-- What a spell is for, every class's (registry "spellRole", 0.35.809):
--   stealth    you go in hidden (Stealth, Prowl): button 2's key holds it, dim,
--              when nothing is due (BuffButton.lua BB.Standby)
--   hide       you hide where you stand (Shadowmeld)
--   opener     you close in on the next pull (Charge, Intercept, Feral Charge)
--   interrupt  stops a cast, or a stun that does (Kick, Pummel, Earth Shock)
--   defensive  keeps you alive or gets you away (Evasion, Shield Wall, Ice Block)
--   cooldown   a long one you plan a pull around (Innervate, Recklessness, Sprint)
--   form       a form or stance (Ghost Wolf, Shadowform): no face of its own
-- needs: the forms or stances it's cast in (nil: any), as the game names them
-- (A.Form(): the active stance-bar spell).
--
-- "The spells coming back" faces (ComingBack.lua) watch every spell here you
-- know, whatever your class, and they read its role, not a class's list:
-- "fixes must be generic, for every class and spec, not just the druid case".
-- A spell missing here can be added with one line; a class's own rotation
-- spells still count when their cooldown is one to plan around (CB.PLAN_SECS).
-- The names are the game's; nothing here is copied from another add-on.
-------------------------------------------------------------------------------

local _, ns = ...
local SR = {}
ns.spellRoles = SR

SR.ROLES = { stealth = true, hide = true, opener = true, interrupt = true, defensive = true, cooldown = true, form = true }
-- The roles that get a face in "spells coming back" (a form has no cooldown worth one).
SR.FACES = { stealth = true, hide = true, opener = true, interrupt = true, defensive = true, cooldown = true }

local BEAR = { "Bear Form", "Dire Bear Form" }
local function add(role, list, needs)
    for _, spell in ipairs(list) do ns:Register("spellRole", spell, { role = role, needs = needs }) end
end

-- Stealth and hiding
add("stealth", { "Stealth" })
add("stealth", { "Prowl" }, { "Cat Form" })
add("hide", { "Shadowmeld" })
-- Closing in
add("opener", { "Charge" }, { "Battle Stance" })
add("opener", { "Intercept" }, { "Berserker Stance" })
add("opener", { "Feral Charge", "Feral Charge (Bear)" }, BEAR)
add("opener", { "Feral Charge (Cat)" }, { "Cat Form" })
-- Stopping a cast
add("interrupt", { "Pummel" }, { "Berserker Stance" })
add("interrupt", { "Shield Bash" }, { "Battle Stance", "Defensive Stance" })
add("interrupt", { "Bash" }, BEAR)
add("interrupt", { "Kick", "Gouge", "Kidney Shot", "Earth Shock", "Counterspell", "Silence", "Hammer of Justice",
    "War Stomp", "Scatter Shot", "Intimidation", "Concussion Blow" })
-- Staying alive, getting away
add("defensive", { "Shield Wall" }, { "Defensive Stance" })
add("defensive", { "Retaliation" }, { "Battle Stance" })
add("defensive", { "Frenzied Regeneration", "Challenging Roar" }, BEAR)
add("defensive", { "Last Stand", "Intimidating Shout", "Evasion", "Vanish", "Blind", "Barkskin", "Nature's Grasp",
    "Grounding Totem", "Stoneclaw Totem", "Psychic Scream", "Fade", "Desperate Prayer", "Blink", "Frost Nova",
    "Ice Block", "Ice Barrier", "Feign Death", "Disengage", "Deterrence", "Death Coil", "Howl of Terror",
    "Divine Protection", "Divine Shield", "Blessing of Protection", "Lay on Hands", "Blessing of Freedom",
    "Will of the Forsaken", "Stoneform", "Escape Artist" })
-- Planned around
add("cooldown", { "Recklessness", "Berserker Rage" }, { "Berserker Stance" })
add("cooldown", { "Sweeping Strikes" }, { "Battle Stance" })
add("cooldown", { "Dash" }, { "Cat Form" })
add("cooldown", { "Enrage" }, BEAR)
add("cooldown", { "Bloodrage", "Death Wish", "Sprint", "Adrenaline Rush", "Blade Flurry", "Cold Blood", "Preparation",
    "Innervate", "Rebirth", "Tranquility", "Nature's Swiftness", "Elemental Mastery", "Mana Tide Totem",
    "Inner Focus", "Power Infusion", "Evocation", "Cold Snap", "Arcane Power", "Combustion", "Presence of Mind",
    "Rapid Fire", "Bestial Wrath", "Berserking", "Blood Fury", "Perception" })
-- Forms and stances
add("form", { "Ghost Wolf", "Shadowform", "Battle Stance", "Defensive Stance", "Berserker Stance", "Cat Form",
    "Bear Form", "Dire Bear Form", "Travel Form", "Aquatic Form", "Moonkin Form" })

-- A spell's role (nil: none known).
function SR.Of(spell)
    local def = spell and ns:Get("spellRole", spell)
    return def and def.role or nil, def and def.needs or nil
end
-- Pure: can it be cast in this form or stance? needs: the list (nil: any); form: the one you're in (nil: none).
function SR.FormOK(needs, form)
    if type(needs) ~= "table" or #needs == 0 then return true end
    for _, f in ipairs(needs) do if f == form then return true end end
    return false
end
-- Every registered spell with a role, sorted: { { spell, role, needs } }. Built once (button 2 asks
-- four times a second); a spell registered later (another file, a test) builds it again.
local all, allCount
function SR.All()
    local n = 0
    for _ in ns:Each("spellRole") do n = n + 1 end
    if all and allCount == n then return all end
    all, allCount = {}, n
    for spell, def in ns:Each("spellRole") do all[#all + 1] = { spell = spell, role = def.role, needs = def.needs } end
    table.sort(all, function(a, b) return a.spell < b.spell end)
    return all
end
