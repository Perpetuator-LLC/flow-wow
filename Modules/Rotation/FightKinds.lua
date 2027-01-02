-------------------------------------------------------------------------------
-- Flow - Rotation/FightKinds.lua
-- What each fight spell is for, and the presses that follow from it (0.35.988).
--
-- "It starts with Ravage ... as soon as I hit them it switches to Claw. Perfect.
-- Shift is Rake, great, a dot. E, button 2, is Ferocious Bite, great. Then in
-- the middle of the fight E becomes Rake, and that's really bad ... E should be
-- the combo finisher and Q, button 1, builds combo points ... Ctrl becomes Dash,
-- not useful mid-fight ... Ctrl should be Faerie Fire. Do this in a general way
-- so it helps all classes." (a level 35 cat druid, 13 Dec 2026)
--
-- Why it moved: 0.35.983 dealt the fight's spells by their place in one order
-- (Q, E, Shift + Q, Shift + E ...). Prowling, the cat's order came from the
-- prowl list (Ravage first, then Shred), so one spell more at the front moved
-- every other press along: Ferocious Bite from E to Shift + Q, Rake to Shift + E.
--
-- Now every fight spell has a kind (registry "fightKind", FK.Of), and each kind
-- has its place (FK.Layout), the same for every class:
--   button 1   key: the opener, then the builder (the pull's lock, as before);
--              Shift and Alt: the debuffs you keep up (dots, Faerie Fire, Sunder,
--              curses), then more builders
--   button 2   key, Shift, Alt: the finishers (what spends combo points)
--   then       fillers and builders, debuffs, interrupts, holds, cooldowns on the
--              easy presses left; the rare kinds (getting away, staying alive,
--              closing in) on Ctrl and Ctrl + Shift, never Alt
-- With one Fight button: key, then a debuff on Shift and a finisher on Alt.
-- (26.53.313: until then Ctrl and Alt the other way round. Which press is easy is said in
-- one place, FightOrder.lua FO.PRESS; here only which kind goes on an easy one.)
-- And each spell keeps the press it was given (FK.Keep): a spell joining the
-- list takes a free press, one leaving frees its own; the others stay.
-- The names below are the game's; the kinds are Flow's own reading.
-------------------------------------------------------------------------------

local _, ns = ...
local FK = {}
ns.fightKinds = FK

FK.KINDS = { "opener", "builder", "finisher", "debuff", "filler", "cooldown", "control", "interrupt", "gapcloser", "escape", "defensive", "stealth" }
-- The ones a fight seldom needs: Ctrl and Ctrl + Shift ("Dash ... for getting away, a rare case").
FK.RARE = { escape = true, defensive = true, gapcloser = true }
-- Never given a press by the layout (Prowl and Stealth have their own place: button 2's standby).
FK.NONE = { stealth = true, none = true }   -- (none: it would take you out of your form)
-- What's left, best first (same rank: by the order).
FK.RANK = { filler = 1, builder = 1, debuff = 2, finisher = 3, opener = 4, interrupt = 5, control = 6, cooldown = 7 }

local function add(kind, list)
    for _, spell in ipairs(list) do
        if not ns:Get("fightKind", spell) then ns:Register("fightKind", spell, kind) end
    end
end
-- (26.53.315: a list of its own: Queue.lua's "stops" says what the game's text of each you know is.)
FK.OPENERS = { "Ravage", "Pounce", "Ambush", "Cheap Shot", "Garrote", "Premeditation" }
add("opener", FK.OPENERS)
add("builder", { "Claw", "Shred", "Maul", "Sinister Strike", "Backstab", "Hemorrhage", "Ghostly Strike", "Mortal Strike",
    "Bloodthirst", "Shield Slam", "Overpower", "Revenge", "Crusader Strike", "Holy Strike", "Raptor Strike",
    "Mongoose Bite", "Stormstrike", "Heroic Strike" })
add("finisher", { "Ferocious Bite", "Rip", "Eviscerate", "Slice and Dice", "Rupture", "Kidney Shot", "Expose Armor" })
add("debuff", { "Rake", "Faerie Fire", "Faerie Fire (Feral)", "Moonfire", "Insect Swarm", "Corruption", "Curse of Agony",
    "Curse of Weakness", "Curse of the Elements", "Curse of Recklessness", "Curse of Shadow", "Curse of Tongues",
    "Immolate", "Siphon Life", "Serpent Sting", "Scorpid Sting", "Viper Sting", "Hunter's Mark", "Shadow Word: Pain",
    "Devouring Plague", "Vampiric Embrace", "Flame Shock", "Rend", "Sunder Armor", "Demoralizing Shout",
    "Demoralizing Roar", "Thunder Clap", "Judgement of the Crusader" })
add("filler", { "Wrath", "Starfire", "Shadow Bolt", "Smite", "Mind Flay", "Mind Blast", "Holy Fire", "Fireball", "Frostbolt",
    "Fire Blast", "Scorch", "Arcane Missiles", "Arcane Explosion", "Lightning Bolt", "Chain Lightning", "Arcane Shot",
    "Multi-Shot", "Aimed Shot", "Steady Shot", "Drain Life", "Searing Pain", "Shadowburn", "Exorcism", "Consecration",
    "Judgement", "Hammer of Wrath", "Shield of the Righteous", "Swipe", "Cleave", "Whirlwind", "Slam", "Execute",
    "Frost Shock", "Holy Shock", "Cone of Cold", "Blizzard", "Flamestrike", "Drain Soul" })
add("control", { "Entangling Roots", "Hibernate", "Soothe Animal", "Polymorph", "Fear", "Hammer of Justice", "Gouge",
    "Blind", "Sap", "Frost Nova", "Wing Clip", "Hamstring", "Concussive Shot", "Psychic Scream", "Howl of Terror",
    "Seduction", "Repentance", "Scatter Shot", "Intimidating Shout", "Piercing Howl", "Freezing Trap", "Shackle Undead",
    "Turn Undead", "Banish", "Earthbind Totem", "Taunt", "Growl", "Mocking Blow" })
add("interrupt", { "Kick", "Pummel", "Shield Bash", "Bash", "Counterspell", "Earth Shock", "War Stomp", "Silence" })
add("gapcloser", { "Charge", "Intercept", "Feral Charge", "Feral Charge (Bear)", "Feral Charge (Cat)" })
add("escape", { "Dash", "Sprint", "Vanish", "Blink", "Disengage", "Feign Death", "Escape Artist", "Aspect of the Cheetah" })
add("defensive", { "Cower", "Feint", "Evasion", "Barkskin", "Frenzied Regeneration", "Shield Wall", "Last Stand",
    "Shield Block", "Divine Protection", "Divine Shield", "Blessing of Protection", "Ice Block", "Ice Barrier",
    "Nature's Grasp", "Stoneform", "Will of the Forsaken", "Death Coil", "Deterrence", "Fade", "Challenging Roar",
    "Challenging Shout", "Retaliation" })
add("cooldown", { "Tiger's Fury", "Enrage", "Bloodrage", "Berserker Rage", "Recklessness", "Death Wish", "Sweeping Strikes",
    "Adrenaline Rush", "Blade Flurry", "Cold Blood", "Arcane Power", "Combustion", "Presence of Mind", "Rapid Fire",
    "Bestial Wrath", "Berserking", "Blood Fury", "Inner Focus", "Elemental Mastery", "Innervate" })
add("stealth", { "Prowl", "Stealth", "Shadowmeld" })

-- Pure: a kind from the game's own text for a spell no list names (nil: can't tell).
function FK.FromText(text)
    if type(text) ~= "string" or text == "" then return nil end
    local t = text:lower()
    if t:find("finishing move", 1, true) then return "finisher" end
    if t:find("must be stealthed", 1, true) or t:find("requires stealth", 1, true) then return "opener" end
    if t:find("combo point", 1, true) then return "builder" end
    if t:find("armor", 1, true) and (t:find("reduces", 1, true) or t:find("decreases", 1, true)) then return "debuff" end
    if t:find("over %d+ sec") then return "debuff" end
    return nil
end

-- A spell's kind: the list above, else its role (SpellRoles.lua), else the game's text, else filler.
-- text: its tooltip text (nil: read the game's description, when it can).
FK.unread = 0   -- (26.53.85) times a kind was a guess because the game hadn't the spell's words yet: PullReady.lua keeps no layout made so
function FK.Of(spell, text)
    if type(spell) ~= "string" then return "filler" end
    local k = ns:Get("fightKind", spell)
    if k then return k end
    local SR = ns.spellRoles
    local role = SR and SR.Of and SR.Of(spell) or nil
    if role == "opener" then return "gapcloser" end
    if role == "interrupt" or role == "defensive" or role == "cooldown" or role == "stealth" then return role end
    if text == nil and ns.api and ns.api.Description then
        local ok, d = pcall(ns.api.Description, spell)
        text = ok and d or nil
        if text == nil or text == "" then FK.unread = FK.unread + 1 end
    end
    return FK.FromText(text) or "filler"
end

FK.WHY = {
    opener = "Opener: before the pull, from stealth",
    builder = "Builder: your main attack (builds combo points or rage)",
    finisher = "Finisher: spends your combo points",
    debuff = "A debuff to keep up on your target",
    filler = "Filler: cast between the others",
    cooldown = "Cooldown: for a hard pull",
    control = "Holds or stops an enemy",
    interrupt = "Interrupt: stops a cast",
    gapcloser = "Gap closer: to reach a target far away (rare)",
    escape = "Escape: to get away (rare)",
    defensive = "Defensive: to stay alive (rare)",
    stealth = "Stealth",
}
function FK.Why(kind) return FK.WHY[kind or ""] or FK.WHY.filler end

-- Pure: the form a spell needs, from the game's text ("Requires Bear Form, Dire Bear Form"), else its
-- role's (SpellRoles.lua). -> list of forms or nil (any).
function FK.Needs(spell, text)
    if type(text) == "string" then
        local plain = text:gsub("|[cC]%x%x%x%x%x%x%x%x", ""):gsub("|[rR]", "")
        local s, out = plain:match("Requires (.*)"), {}
        while s do
            local f, rest = s:match("^([%a' ]-Form)(.*)$")
            if not f then break end
            out[#out + 1] = f
            s = rest:match("^,%s*(.*)$") or rest:match("^%s+or%s+(.*)$")
        end
        if #out > 0 then return out end
    end
    local SR = ns.spellRoles
    if not (SR and SR.Of) then return nil end
    local _, needs = SR.Of(spell)   -- (not "SR and SR.Of(spell)": an "and" keeps only the first value)
    return needs
end

-------------------------------------------------------------------------------
-- The layout
-------------------------------------------------------------------------------
-- The lanes: which kinds each press takes first. b: the first, the second Fight button; at: how easy the press
-- is (FightOrder.lua FO.PLACES: near is Shift, thumb is Alt). Two Fight buttons or more:
FK.LANES_TWO = {
    { b = 1, at = "near", kinds = { "debuff", "builder", "opener" } },
    { b = 1, at = "thumb", kinds = { "debuff", "builder", "opener" } },
    { b = 2, at = "key", kinds = { "finisher" } },
    { b = 2, at = "near", kinds = { "finisher" } },
    { b = 2, at = "thumb", kinds = { "finisher" } },
}
FK.LANES_ONE = {
    { b = 1, at = "near", kinds = { "debuff", "finisher", "builder" } },
    { b = 1, at = "thumb", kinds = { "finisher", "debuff", "builder" } },
}

-- Pure: the presses of the buttons with Fight as "b:slot" -> true. buttons: FightOrder's FO.Cells input.
-- Button 1's key is never one of them: it's the pull's lock (the opener, then the builder).
function FK.CellSet(buttons)
    local FO = ns.fightOrder
    local out, first = {}, buttons and buttons[1] and buttons[1].b
    for _, c in ipairs(FO.Cells(buttons)) do
        if not (c.b == first and c.slot == "key") then out[c.b .. ":" .. c.slot] = true end
    end
    return out
end

local function cellOf(id)
    local b, slot = id:match("^(%d+):(%a+)$")
    return tonumber(b), slot
end

-- Pure: each spell's press. order: the fight's spells, best first; kindOf(spell) -> kind; buttons: the
-- Fight buttons ({ b, heals }); reserved: { [spell] = true } (button 1's key: the lock and the builder after
-- it); taken: { ["b:slot"] = true } presses already given (FK.Keep). -> { [spell] = "b:slot" | false }
-- (false: no room, or a kind the layout never places).
function FK.Layout(order, buttons, kindOf, reserved, taken)
    local FO = ns.fightOrder
    local cells = FK.CellSet(buttons)
    local used = {}
    for id in pairs(taken or {}) do used[id] = true end
    local out, pending = {}, {}
    for i, spell in ipairs(order or {}) do
        if not (reserved and reserved[spell]) then
            local kind = kindOf and kindOf(spell) or "filler"
            if FK.NONE[kind] then out[spell] = false
            else pending[#pending + 1] = { spell = spell, kind = kind, i = i } end
        end
    end
    local function free(id) return cells[id] and not used[id] end
    local function put(p, id) out[p.spell] = id; used[id] = true; p.done = true end
    -- 1. The lanes: debuffs on button 1, finishers on button 2.
    local lanes = (#(buttons or {}) >= 2) and FK.LANES_TWO or FK.LANES_ONE
    local function at(btn, place)   -- (nil: a healing button's heal or potion has it)
        local slot = btn and FO.PressAt(place, btn.heals)
        return slot and (btn.b .. ":" .. slot) or nil
    end
    for _, lane in ipairs(lanes) do
        local id = at(buttons and buttons[lane.b], lane.at)
        if id and free(id) then
            local pick
            for _, kind in ipairs(lane.kinds) do
                for _, p in ipairs(pending) do
                    if not p.done and p.kind == kind then pick = p break end
                end
                if pick then break end
            end
            if pick then put(pick, id) end
        end
    end
    -- 2. The rare ones: Ctrl, then Ctrl + Shift, button by button.
    local rareCells = {}
    for _, place in ipairs(FO.RARE_PLACES) do
        for _, btn in ipairs(buttons or {}) do rareCells[#rareCells + 1] = at(btn, place) end
    end
    for _, p in ipairs(pending) do
        if not p.done and FK.RARE[p.kind] then
            for _, id in ipairs(rareCells) do
                if free(id) then put(p, id) break end
            end
        end
    end
    -- 3. The rest by kind (fillers and builders first), then by the order: the easy presses, then the others.
    local rest = {}
    for _, p in ipairs(pending) do if not p.done and not FK.RARE[p.kind] then rest[#rest + 1] = p end end
    table.sort(rest, function(x, y)
        local rx, ry = FK.RANK[x.kind] or 9, FK.RANK[y.kind] or 9
        if rx ~= ry then return rx < ry end
        return x.i < y.i
    end)
    local all = FO.Cells(buttons)
    for pass = 1, 2 do
        for _, c in ipairs(all) do
            local id = c.b .. ":" .. c.slot
            if free(id) and (FO.EASY[c.at] and true or false) == (pass == 1) then
                for _, p in ipairs(rest) do
                    if not p.done then put(p, id) break end
                end
            end
        end
    end
    for _, p in ipairs(pending) do if not p.done then out[p.spell] = false end end
    return out
end

-- Pure: the layout, each spell keeping the press it had. prev: { [spell] = "b:slot" } (saved); a spell still
-- in the order keeps its press if it's still a Fight press; new ones take a free press by the layout, first
-- one no absent spell had (so a spell that comes back finds its press). -> { [spell] = "b:slot" | false }
function FK.Keep(order, buttons, kindOf, reserved, prev)
    if type(prev) ~= "table" or next(prev) == nil then return FK.Layout(order, buttons, kindOf, reserved) end
    local cells = FK.CellSet(buttons)
    local out, used, present = {}, {}, {}
    for _, spell in ipairs(order or {}) do present[spell] = true end
    for _, spell in ipairs(order or {}) do
        local id = prev[spell]
        if not (reserved and reserved[spell]) and type(id) == "string" and cells[id] and not used[id]
            and not FK.NONE[kindOf and kindOf(spell) or "filler"] then
            out[spell] = id; used[id] = true
        end
    end
    local rest = {}
    for _, spell in ipairs(order or {}) do if out[spell] == nil then rest[#rest + 1] = spell end end
    if #rest == 0 then return out end
    local claimed = {}
    for id in pairs(used) do claimed[id] = true end
    for spell, id in pairs(prev) do if not present[spell] and type(id) == "string" then claimed[id] = true end end
    local first = FK.Layout(rest, buttons, kindOf, reserved, claimed)
    local again = {}
    for _, spell in ipairs(rest) do
        if first[spell] then out[spell] = first[spell]; used[first[spell]] = true
        elseif first[spell] == false and not FK.NONE[kindOf and kindOf(spell) or "filler"] then again[#again + 1] = spell
        else out[spell] = first[spell] end
    end
    if #again > 0 then
        local second = FK.Layout(again, buttons, kindOf, reserved, used)
        for _, spell in ipairs(again) do out[spell] = second[spell] end
    end
    return out
end

-- Pure: a layout as rows. -> { [b] = { [slot] = spell } }
function FK.Rows(layout)
    local out = {}
    for spell, id in pairs(layout or {}) do
        if type(id) == "string" then
            local b, slot = cellOf(id)
            if b then out[b] = out[b] or {}; out[b][slot] = spell end
        end
    end
    return out
end
