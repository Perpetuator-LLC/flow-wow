-------------------------------------------------------------------------------
-- Flow - Rotation/NoFight.lua (0.35.880)
-- Spells the game won't cast in a fight stay off the fight's presses.
--
-- The pull record (0.35.866) had Prowl on a Fight button's press at every Cat Form pull (button 1's
-- Shift, then button 2's key while prowling): pressed in the fight, the game only says "You are in
-- combat". Nothing in the buttons' plan knew a spell can't be cast in a fight: Prowl came in from the
-- class's own lists for Cat Form (its Ctrl + Shift, to leave stealth out of a fight) and scored as an
-- attack.
--
-- Two ways Flow knows such a spell:
--   * NF.SEED: the stealth spells (Prowl, Stealth), the ones the pull record showed, and the resurrections;
--   * what the game said: a spell of yours that failed in a fight while the game said "You are in
--     combat" (or "You can't do that while in combat") at the same moment is kept for the account
--     (FlowDB.noFight: a spell name and when; a game fact, nothing about you). It's never offered on a
--     press in a fight again; out of a fight it's offered as before.
-- The plan asks NF.No at the pull and through the fight (ButtonPlan.lua BP.Candidates, BP.ClassPresses).
-------------------------------------------------------------------------------

local _, ns = ...
local NF = {}
ns.noFight = NF

NF.SEED = { ["Prowl"] = true, ["Stealth"] = true }
-- (26.52.115) And each class's resurrection for after a fight (Revive, Redemption ...; a druid's Rebirth is the one
-- for a fight). Pulled in no form, Revive was dealt to an empty press as "any other spell" and could only fail there.
for _, list in pairs(ns.actions and ns.actions.RES_SPELLS or {}) do
    for _, spell in ipairs(list) do NF.SEED[spell] = true end
end
NF.PAIR_SECS = 0.5   -- the failed cast and the game's words come in the same moment

ns:OnLoad(function(saved)
    saved.noFight = saved.noFight or {}
end)

-- Can't this spell be cast in a fight? learned: { [spell] = when } (FlowDB.noFight by default).
function NF.No(spell, learned)
    if type(spell) ~= "string" then return false end
    if NF.SEED[spell] then return true end
    if learned == nil then learned = ns.db and ns.db.noFight end
    return type(learned) == "table" and learned[spell] ~= nil
end

-- The game's words for "not in a fight" (its own strings, so any language).
function NF.Words()
    return { _G.SPELL_FAILED_AFFECTING_COMBAT, _G.ERR_NOT_IN_COMBAT }
end
-- Pure: is msg one of words?
function NF.IsCombatError(msg, words)
    if type(msg) ~= "string" then return false end
    for _, w in ipairs(words or {}) do
        if type(w) == "string" and w ~= "" and msg == w then return true end
    end
    return false
end

-- Pure: pair a failed cast ("spell", its name) with the game's words ("error") that came within secs of
-- it, either first. state: kept between calls. -> the spell to learn, or nil.
function NF.Pair(state, kind, value, now, secs)
    secs = secs or NF.PAIR_SECS
    if kind == "spell" then
        if type(value) ~= "string" then return nil end
        state.spell, state.spellAt = value, now
    elseif kind == "error" then
        state.errAt = now
    end
    if state.spell and state.spellAt and state.errAt and math.abs(state.spellAt - state.errAt) <= secs then
        local spell = state.spell
        state.spell, state.spellAt, state.errAt = nil, nil, nil
        return spell
    end
    return nil
end

-- Pure: keep a spell the game refused in a fight. -> true when it's new.
function NF.Learn(store, spell, now)
    if type(store) ~= "table" or type(spell) ~= "string" or spell == "" or NF.SEED[spell] or store[spell] ~= nil then return false end
    store[spell] = now or true
    return true
end

function NF.Got(spell)
    if not (spell and ns.db and NF.Learn(ns.db.noFight, spell, time())) then return false end
    ns:Log("rotation", string.format("%s: the game won't cast it in a fight (\"%s\"): kept off the fight's presses",
        spell, tostring(_G.SPELL_FAILED_AFFECTING_COMBAT or "You are in combat")))
    if ns.buttonPlan and ns.buttonPlan.Invalidate then ns.buttonPlan.Invalidate() end
    return true
end

local pairing = {}
local function inFight() return (InCombatLockdown and InCombatLockdown()) and true or false end
ns:On("UNIT_SPELLCAST_FAILED", function(unit, _, spellID)
    if unit ~= "player" or not inFight() then return end
    local A = ns.api
    local name = A and A.SpellInfo and A.SpellInfo(A.Safe(spellID) or 0)
    NF.Got(NF.Pair(pairing, "spell", name, GetTime()))
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    if not inFight() then return end
    local A = ns.api
    if not NF.IsCombatError(A and A.Safe and A.Safe(msg) or nil, NF.Words()) then return end
    NF.Got(NF.Pair(pairing, "error", true, GetTime()))
end)

-- The snapshot's lines ("--- no fight").
function NF.Lines()
    local learned = {}
    for spell in pairs(ns.db and ns.db.noFight or {}) do learned[#learned + 1] = spell end
    table.sort(learned)
    local seed = {}
    for spell in pairs(NF.SEED) do seed[#seed + 1] = spell end
    table.sort(seed)
    return { string.format("Flow: spells kept off a fight's presses: %s (built in); learned from the game: %s",
        table.concat(seed, ", "), #learned > 0 and table.concat(learned, ", ") or "none yet") }
end
