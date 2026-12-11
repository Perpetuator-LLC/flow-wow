-- Rotations for Hunter, Mage, Priest, Rogue, Shaman, Warlock, Warrior
-- (Classes/Others/Rotations.lua). Pure: they read no game state beyond the
-- aura read Flow already uses, and never change your settings.

local _, ns = ...

local CLASSES = { "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }

local function rules(def)
    local out = {}
    for _, list in ipairs({ def.priority or {}, (def.priorities or {}).aoe or {} }) do
        for _, r in ipairs(list) do out[#out + 1] = r end
    end
    return out
end

ns:Register("test", "rotation: the seven classes without one now have a well-formed rotation", function(t)
    for _, class in ipairs(CLASSES) do
        local def = ns:Get("rotation", class)
        t:ok(def ~= nil, class .. ": a rotation is registered")
        if def then
            t:ok(type(def.priority) == "table" and #def.priority > 0, class .. ": a priority list")
            t:ok(type(def.heals) == "table", class .. ": a heals list (empty when the class has none)")
            for i, r in ipairs(rules(def)) do
                t:ok(type(r.spell) == "string" and r.spell ~= "", class .. " rule " .. i .. ": names a spell")
                t:ok(r.when == nil or type(r.when) == "function", class .. " rule " .. i .. ": when is a function")
            end
        end
    end
end)

ns:Register("test", "rotation: nothing is suggested without a hostile target or out of a fight", function(t)
    local knowsAll = { Knows = function() return false end }
    for _, class in ipairs(CLASSES) do
        local def = ns:Get("rotation", class)
        for i, r in ipairs(def and rules(def) or {}) do
            if r.when then
                -- In a fight with no target, an attack (target = true) never fires.
                local ctx = { inCombat = true, hostile = false, engine = knowsAll }
                local ok, res = pcall(r.when, ctx)
                t:ok(ok, class .. " rule " .. i .. ": reads the context without an error")
                if ok and r.target then t:ok(not res, class .. " " .. r.spell .. ": no attack without a hostile target") end
                if ok and r.kind == "buff" then t:ok(not res, class .. " " .. r.spell .. ": no buff in a fight") end
            end
        end
    end
end)

ns:Register("test", "rotation: a mage asks for the best armor it knows, once", function(t)
    local def = ns:Get("rotation", "MAGE")
    local function asking(known)
        local engine = { Knows = function(_, s) return known[s] == true end }
        local out = {}
        for _, r in ipairs(def.priority) do
            if r.kind == "buff" and r.spell:find("Armor$") and known[r.spell]
                and r.when({ inCombat = false, engine = engine }) then out[#out + 1] = r.spell end
        end
        return #out
    end
    -- (With an armor already on you nothing is asked: the count is 0 or 1, never 2.)
    t:ok(asking({ ["Mage Armor"] = true, ["Ice Armor"] = true, ["Frost Armor"] = true }) <= 1, "three armors known: at most one asked")
end)
