-- Self-tests for 26.53.315: the game's self-cast key (Alt, unless you changed it) picks a press on Flow's buttons and
-- nothing else. Same harness as Modules/Tests.lua.
--   "the heal yourself hold alt. Like, we're hitting that for a modifier to pick the spell. It shouldn't modify my heals to
--   go to me."

local _, ns = ...

ns:Register("test", "alt key: a heal on Alt goes on the same one as on every other press", function(t)
    local X, K, EP = ns.extraButtons, ns.careKeys, ns.emptyPress
    ns.hands.stand = { alt = true }
    local heal = { spell = "Regrowth", kind = "heal", unit = "auto" }
    for _, unit in ipairs({ "auto", "mouseover", "player" }) do
        heal.unit = unit
        local a = X.Attrs({ heal, heal, heal, heal, heal }, function() return ns.SecureUnit(unit, true) end, "")
        local want = a["unit-none"] or a["shift-unit1"]
        for _, p in ipairs(X.PRESSES) do
            t:eq(a[p.mod .. "-unit1"], want, unit .. ": " .. p.mod .. " with the mouse")
            t:eq(a["*unit-" .. EP.SLOT[p.slot]], want, unit .. ": " .. p.mod .. " with the key")
        end
        t:eq(ns.SecureUnit(unit, true), unit ~= "auto" and unit or nil, unit .. ": its friendly target first when there's no unit")
        local shift, alt = K.SlotAttrs("careshift", "spell", "Regrowth", unit), K.SlotAttrs("carealt", "spell", "Regrowth", unit)
        t:eq(alt["*unit-carealt"], shift["*unit-careshift"], unit .. ": button 2's too")
    end
    ns.hands.stand = ns.hands.NOTHING
end)

-- The game's buttons ask for the self-cast key only with this set on them (SecureTemplates.lua, checked on Forever's source).
ns:Register("test", "alt key: none of Flow's buttons asks for the game's self-cast key", function(t)
    local function clean(name, f)
        for _, what in ipairs({ "checkselfcast", "checkfocuscast", "checkmouseovercast" }) do
            for _, prefix in ipairs({ "", "*", "alt-", "shift-", "ctrl-" }) do
                for _, suffix in ipairs({ "", "*", "1", "-flowkey", "-carealt", "-emerg" }) do
                    if f:GetAttribute(prefix .. what .. suffix) then t:ok(false, name .. " has " .. prefix .. what .. suffix) end
                end
            end
        end
        t:ok(true, name .. " is clean")
    end
    for _, name in ipairs({ "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }) do
        if _G[name] then clean(name, _G[name]) end
    end
    for id, f in pairs(ns.fightMark.Faces()) do if f.GetAttribute then clean(id, f) end end
end)

ns:Register("test", "alt key: a cure with nobody known to need it goes where the heals go", function(t)
    local BP = ns.buttonPlan
    local function unit(step, where)
        local out = BP.WithUnits({ [4] = { alt = step } }, function() return where end)
        return out[4].alt.unit
    end
    local cure = { spell = "Remove Curse", kind = "dispel", unit = "player" }
    t:eq(unit(cure, "auto"), "auto", "your friendly target, else you")
    t:eq(unit(cure, "mouseover"), "player", "a button for whoever the mouse is over: on you, or it'd do nothing")
    t:eq(unit({ spell = "Remove Curse", kind = "dispel", unit = "player", onYou = true }, "auto"), "player", "a curse on you: on you")
    t:eq(unit({ spell = "Remove Curse", kind = "dispel", unit = "party1", onYou = true, target = "X" }, "auto"), "party1", "on a friend: on them")
    t:eq(unit({ spell = "Barkskin", kind = "other", unit = "player" }, "auto"), "player", "what's only ever for you: on you")
    t:eq(cure.unit, "player", "the plan's own step isn't touched")
end)

ns:Register("test", "alt key: the option's tip says it's for the game's own bars", function(t)
    local row
    for _, d in ipairs(ns.keyRules.OWN) do if d.key == "selfcast" then row = d end end
    t:ok(row and row.label:find("game's", 1, true), "whose key it is: " .. tostring(row and row.label))
    t:ok(row.tip:find("action bars", 1, true) and row.tip:find("nothing on Flow's buttons", 1, true), "and what it's not for")
end)
