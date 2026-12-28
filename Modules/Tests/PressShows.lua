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
    local shift, cower = { spell = "Rip" }, { spell = "Cower" }
    local out, off = X.Truth({ { spell = "Ferocious Bite" }, shift, nil, cower }, getter({ ["shift-type1"] = "spell", ["shift-spell1"] = "Rip",
        ["alt-type1"] = "spell", ["alt-spell1"] = "Cower", ["ctrl-type1"] = "macro" }))
    t:ok(out[1] == nil and out[2] == shift and out[3] == nil and out[4] == cower, "the key replaced, the presses and holes kept")
    t:ok(#off == 1 and off[1] == 1, "and the key is the one that differed")
    t:eq(#(select(2, X.Truth({ nil, { type = "interact", label = "Skin Highland Strider" } }, getter({})))), 0, "a press following Flow's pick to a corpse: left as it is")
end)

-- (26.52.98) What a button shows against what its key does, as show() judges it (X.KeyAgrees). A step the game does by
-- a key of its own (loot, skin, gather, reel in, sit) is no spell and no item: nothing on the button's attributes says
-- it, only the text the key was set to. This test asked the attributes alone and failed on "Skin Highland Strider".
local function sees(btn)
    local X = ns.extraButtons
    local cast = X.AttrStep(btn)
    return X.KeyAgrees(btn.flowStep, cast, btn.flowKeyText),
        string.format("picture %s, key %s (set to %s)", ns.stepPress.Words(btn.flowStep), ns.stepPress.Words(cast), tostring(btn.flowKeyText))
end

ns:Register("test", "press shows: a key that loots, skins or gathers agrees with its picture", function(t)
    local function button(step, set, attrs)
        return { flowStep = step, flowKeyText = set, GetAttribute = function(_, n) return (attrs or {})[n] end }
    end
    local skin = { type = "interact", label = "Skin Highland Strider" }
    local text = ns.stepPress.Text(skin)
    t:ok((sees(button(skin, text))), "skinning, its key set to the game's Interact: agrees")
    t:ok(not sees(button(skin, "-")), "skinning shown, its key set to nothing: a mismatch")
    t:ok(not sees(button(skin, "Thorns@player", { type = "spell", spell = "Thorns" })), "skinning shown, the key still casts Thorns: a mismatch")
    t:ok(not sees(button(nil, text, { type = "spell", spell = "Thorns" })), "nothing shown, the key casts Thorns: a mismatch")
    t:ok((sees(button({ spell = "Thorns" }, "Thorns@player", { type = "spell", spell = "Thorns" }))), "a spell: read off the button, as before")
    t:ok(not sees(button({ spell = "Thorns" }, "Thorns@player")), "a spell shown, nothing on the button: a mismatch")
end)

ns:Register("test", "press shows: every button on screen shows what its key casts", function(t)
    local X = ns.extraButtons
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local n = 0
    for b, btn in pairs(X._Buttons()) do
        if b ~= X.Host() and btn.flowText ~= nil then
            n = n + 1
            local ok, words = sees(btn)
            t:ok(ok, "button " .. b .. ": " .. words)
        end
    end
    t:ok(true, n .. " button(s) looked at")
end)
