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

-- (0.35.897, review of pull request 57) The seven rotations are first guesses: Flow uses them only
-- once you turn them on, and every suggestion says it hasn't been checked in game. The druid's and
-- the paladin's, checked in game, are used as before and say nothing new.
ns:Register("test", "rotation: a first-guess rotation is off until you turn it on, and says it isn't checked", function(t)
    local E = ns.rotation
    for _, class in ipairs(CLASSES) do
        local def = ns:Get("rotation", class)
        t:ok(def and def.untested == true, class .. ": marked not checked in game")
        t:eq(E.InUse(def, false), nil, class .. ": not used while the setting is off")
        t:ok(E.InUse(def, true) == def, class .. ": used once it's on")
        local bad
        for _, r in ipairs(def and rules(def) or {}) do
            if not tostring(r.reason):find(E.UNTESTED, 1, true) then bad = r.spell end
        end
        t:ok(bad == nil, class .. ": every suggestion says it isn't checked" .. (bad and (" (" .. bad .. ")") or ""))
    end
    for _, class in ipairs({ "DRUID", "PALADIN" }) do
        local def = ns:Get("rotation", class)
        t:ok(def and not def.untested, class .. ": not marked")
        t:ok(E.InUse(def, false) == def, class .. ": used with the setting off")
        local said
        for _, list in ipairs({ def and def.priority or {} }) do
            for _, r in ipairs(list) do if tostring(r.reason or ""):find(E.UNTESTED, 1, true) then said = r.spell end end
        end
        t:ok(said == nil, class .. ": its suggestions say nothing new")
    end
    t:eq(E.InUse(nil, true), nil, "no rotation: none")
end)

ns:Register("test", "click: the first-guess rotation setting turns on and off, and is filed under Easy keys", function(t)
    local E = ns.rotation
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.label == E.FIRST_GUESS_LABEL then def = d end
    end
    t:ok(def ~= nil, "the setting is there")
    if not def then return end
    t:eq(def.group, "key", "in Easy keys")
    t:eq(def.topic, "combat.rotation", "filed under Next spell")
    local was = ns.db.rotation.firstGuess
    local ok = pcall(def.set, true)
    t:ok(ok and def.get() == true and E.FirstGuessOn(), "ticked: on")
    ok = pcall(def.set, false)
    t:ok(ok and def.get() == false and ns.db.rotation.firstGuess == nil, "unticked: off, nothing kept")
    ns.db.rotation.firstGuess = was
end)
