-------------------------------------------------------------------------------
-- Flow - Rotation/SpellUse.lua
-- Which of your spells you really use (26.52.79).
--
-- Two suggestions needed the same answer: a reagent is only worth buying for a
-- spell you'd cast (SpellReagents.lua), and a trip to your class trainer is worth
-- more for Claw than for Soothe Animal (TrainTrip.lua). Asked of what Flow has
-- already, for any class:
--   "fights"  you cast it in your last fights (Profiler.lua keeps them)
--   "keys"    your class's rotation has it: its heals, buffs, cures, and the
--             presses of each form
--   "bars"    it stands on your action bars
--   nil       none of these
-------------------------------------------------------------------------------

local _, ns = ...
local SU = {}
ns.spellUse = SU

SU.FIGHTS = 40      -- your last fights looked at
SU.MATTERS = { fights = true, keys = true }

-- Pure: how many of the last `most` fights had each spell cast. fights: { { casts = { [spell] = n } } }, newest last
function SU.CastIn(fights, most)
    local out, n = {}, 0
    for i = #(fights or {}), 1, -1 do
        if n >= (most or SU.FIGHTS) then break end
        n = n + 1
        for spell in pairs(type(fights[i]) == "table" and fights[i].casts or {}) do out[spell] = (out[spell] or 0) + 1 end
    end
    return out, n
end

-- Pure: every spell a rotation definition names: heals, buffs, cures and the presses of each form.
function SU.InRotation(def)
    local out = {}
    if type(def) ~= "table" then return out end
    local function take(v, deep)
        if type(v) == "string" then out[v] = true
        elseif type(v) == "table" and deep < 4 then
            if type(v.spell) == "string" then out[v.spell] = true end
            for _, x in ipairs(v) do take(x, deep + 1) end
        end
    end
    for _, field in ipairs({ "heals", "hots", "buffs", "groupBuffs", "dispels", "spells" }) do take(def[field], 0) end
    local ok, forms = false, nil
    if type(def.formKeys) == "function" then ok, forms = pcall(def.formKeys) end
    if not ok and type(def.fightKeys) == "function" then
        ok, forms = pcall(def.fightKeys)
        forms = ok and { forms } or nil
    end
    for _, keys in pairs(ok and type(forms) == "table" and forms or {}) do
        for _, v in pairs(type(keys) == "table" and keys or {}) do take(v, 1) end
    end
    return out
end

-- Pure: how a spell is used, from what was read ({ fights, keys, bars }: sets).
function SU.Judge(spell, read)
    for _, how in ipairs({ "fights", "keys", "bars" }) do
        if read and read[how] and read[how][spell] then return how end
    end
    return nil
end

local function onBars()
    local on = {}
    if not (HasAction and GetActionInfo) then return on end
    for slot = 1, 120 do
        if HasAction(slot) then
            local kind, id = GetActionInfo(slot)
            local name = kind == "spell" and id and ns.api.SpellInfo(id) or nil
            if name then on[name] = true end
        end
    end
    return on
end

-- Read at most every few seconds: a list of advice asks for a dozen spells in a row.
local read, readAt
function SU.Read()
    if read and GetTime() - readAt < 5 then return read end
    local def = ns.rotation and ns.rotation.Definition and ns.rotation:Definition() or nil
    local fights = SU.CastIn(ns.db and ns.db.profiler and ns.db.profiler.fights or {})
    local keys = SU.InRotation(def)
    -- (The spell that brings back the dead is a press of its own: ButtonPlan.lua, "rez".)
    local X = ns.actions
    local okR, res = pcall(function()
        return X and X.ResSpell and X.ResSpell(select(2, UnitClass("player")), function(s) return ns.rotation:Knows(s) end)
    end)
    if okR and type(res) == "string" then keys[res] = true end
    if ns.rotation and ns.rotation:Knows("Rebirth") then keys["Rebirth"] = true end
    local okB, bars = pcall(onBars)
    read, readAt = { fights = fights, keys = keys, bars = okB and bars or {} }, GetTime()
    return read
end
function SU.Forget() read = nil end

function SU.Of(spell) return SU.Judge(spell, SU.Read()) end
