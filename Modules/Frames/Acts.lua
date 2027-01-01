-------------------------------------------------------------------------------
-- Flow - Frames/Acts.lua
-- (Flow Unit Frames, stage a) What you can do for somebody, for the unit frames: "the things I can decurse and poison". From the
-- class's own lists (Classes/: def.dispels), which the target button goes by too: no second list. By the spells you know now.
-------------------------------------------------------------------------------

local _, ns = ...
local AC = {}
ns.frameActs = AC

-- The lists of your class. (Not only when its rotation is in use: what removes a curse is no guess at how to fight.)
function AC.Of(class) return ns:Get("rotation", class) or {} end
function AC.Mine()
    local _, class = UnitClass("player")
    return AC.Of(class)
end
function AC.Knows(spell) return ns.rotation:Knows(spell) end
-- Pure: the kinds of debuff these spells take off, as the game names them: { Curse = true, ... }; n: how many.
function AC.Kinds(dispels, knows)
    local out, n = {}, 0
    for _, rule in ipairs(dispels or {}) do
        if knows(rule.spell) then
            for kind in pairs(rule.types) do
                if not out[kind] then out[kind] = true; n = n + 1 end
            end
        end
    end
    return out, n
end
function AC.Removes() return AC.Kinds(AC.Mine().dispels, AC.Knows) end
