-- Self-tests for 0.35.989: a Flow button never shows a spell its key won't cast. Same harness as
-- Modules/Tests.lua; pure, never the character playing.
--   "It's showing me Ferocious Bite on E ... I'm smashing it, and nothing happens"
--     -> pull #290 was from Prowl: FS.FightKey emptied E's key ("would drop your stealth") for the whole
--        fight and the icon kept the spell. FS.FormOnlyDrops (stealth doesn't hold a key), X.AttrStep
--        (the picture is the key's attribute), problem kind "press" for a mismatch.

local _, ns = ...

ns:Register("test", "press shows: a pull from stealth leaves the fight key its spell", function(t)
    local FS, A = ns.formSpells, ns.api
    local oldForm, oldHeld, oldCrit = A.Form, FS.heldBack, ns.rotation.Critical
    local ok, err = pcall(function()
        ns.rotation.Critical = function() return false end
        local bite = { spell = "Ferocious Bite", kind = "attack" }
        -- Stealthed and in no form the game reports (a rogue): nothing is held.
        A.Form = function() return nil end
        t:ok(not FS.FormOnlyDrops(bite), "no form: an attack never counts as dropping one, stealthed or not")
        t:ok(not FS.FormOnlyDrops({ spell = "Regrowth", kind = "heal" }), "no form: a heal neither")
        local k, h = FS.FightKey(bite, 2)
        t:ok(k == bite and not h, "the key keeps Ferocious Bite at the pull")
        -- Cat Form (prowling or not): the form's own attack stays, a heal is still held.
        A.Form = function() return "Cat Form" end
        k, h = FS.FightKey(bite, 2)
        t:ok(k == bite and not h, "Cat Form: Ferocious Bite stays on the key")
        t:ok(FS.DropsOf(bite, "Cat Form", true, nil, "Cat Form", nil), "the stealth rule itself is as it was (for suggestions)")
        t:ok(not FS.DropsOf(bite, "Cat Form", false, nil, "Cat Form", nil), "and without stealth the form's ability keeps it")
    end)
    A.Form, FS.heldBack, ns.rotation.Critical = oldForm, oldHeld, oldCrit
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "press shows: the picture is read from the key's attributes", function(t)
    local X = ns.extraButtons
    local function getter(tbl) return function(n) return tbl[n] end end
    t:eq(X.AttrStepOf(getter({ type = "spell", spell = "Claw" })).spell, "Claw", "a spell")
    t:eq(X.AttrStepOf(getter({ type = "item", item = "item:1708" })).item, "item:1708", "an item")
    t:ok(X.AttrStepOf(getter({})) == nil, "nothing set: nothing shown")
    t:ok(X.AttrStepOf(getter({ spell = "Claw" })) == nil, "a spell left over with no type: nothing")
    t:ok(X.SameStep(nil, nil) and X.SameStep({ spell = "A" }, { spell = "A" }), "the same")
    t:ok(not X.SameStep({ spell = "Ferocious Bite" }, nil), "a picture with an empty key: a mismatch")
    t:ok(not X.SameStep({ spell = "A" }, { spell = "B" }), "two spells: a mismatch")
    local shift = { spell = "Rip" }
    local out = X.WithKey({ { spell = "Ferocious Bite" }, shift, nil, { spell = "Cower" } }, nil)
    t:ok(out[1] == nil and out[2] == shift and out[3] == nil and out[4].spell == "Cower", "the key replaced, the presses and holes kept")
end)

ns:Register("test", "press shows: every button on screen shows what its key casts", function(t)
    local X = ns.extraButtons
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local n = 0
    for b, btn in pairs(X._Buttons()) do
        if b ~= X.Host() and btn.flowText ~= nil then
            n = n + 1
            t:ok(X.SameStep(btn.flowStep, X.AttrStep(btn)), "button " .. b .. ": picture " ..
                tostring(btn.flowStep and (btn.flowStep.spell or btn.flowStep.item)) .. ", key " ..
                tostring(X.AttrStep(btn) and (X.AttrStep(btn).spell or X.AttrStep(btn).item)))
        end
    end
    t:ok(true, n .. " button(s) looked at")
end)
