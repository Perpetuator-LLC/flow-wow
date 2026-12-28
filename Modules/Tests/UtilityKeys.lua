-------------------------------------------------------------------------------
-- Flow - Tests/UtilityKeys.lua
-- (0.35.995) The opener gives button 1's key to the builder the moment stealth breaks (pulls #294, #295 of
-- 13 Dec 2026), and a utility key holds the first of its spells whose condition is true now, else its default.
-------------------------------------------------------------------------------
local _, ns = ...

local CAT_KNOWS = { Claw = true, Rake = true, ["Ferocious Bite"] = true, Rip = true, Shred = true, Ravage = true, Dash = true,
    Cower = true, ["Faerie Fire"] = true, Prowl = true, ["Feral Charge (Cat)"] = true, Wrath = true, Moonfire = true }
local function catKnows(s) return CAT_KNOWS[s] == true end
local TWO = { { b = 1, heals = false }, { b = 2, heals = false } }

ns:Register("test", "fight order: stealth breaks and button 1's key goes from the opener to the builder (pull #294)", function(t)
    local FO, C, BP = ns.fightOrder, ns.cast, ns.buttonPlan
    local def = ns:Get("rotation", "DRUID")
    if not (def and def.formKeys) then return end
    local keys = def.formKeys()
    local slots = { "ctrl", "shift", "alt", "more" }
    local keepWas = ns.db.buttonsFightKeep
    ns.db.buttonsFightKeep = false
    local ok, err = pcall(function()
        local dealt = FO.FormKeys(keys, def, TWO, catKnows, nil, slots, BP.UTILITY)
        local _, plan = C.FormPlan({ { name = "Cat Form", index = 3 } }, dealt, catKnows, slots)
        local cat, prowl = plan[3], plan[C.STEALTH_STATE]
        t:eq(cat and cat.key, "Claw", "Cat Form in a fight: the key is the builder, never empty")
        if keys.stealth then
            t:eq(prowl and prowl.key, "Ravage", "prowling: the key is the opener")
            for _, slot in ipairs(slots) do
                t:eq(prowl and prowl[slot], cat and cat[slot], slot .. ": the same press prowling and after (only the key changes)")
            end
        end
        for state, row in pairs(plan) do
            if type(row) == "table" then
                for _, slot in ipairs(slots) do
                    t:ok(row[slot] ~= "Ravage" and row[slot] ~= "Claw", "state " .. tostring(state) .. " " .. slot .. ": neither the opener nor the builder takes another press")
                end
            end
        end
        -- The layout itself: an opener has no press of its own, whatever the key holds.
        t:eq(FO.PressKind("opener"), "none", "an opener is laid out as nothing")
        t:eq(FO.PressKind("builder"), "builder", "a builder as itself")
        local order = FO.Order(def, { form = "Cat Form", stealthed = false, knows = catKnows, lock = "Claw", rare = BP.UTILITY })
        local lay = FO.LayoutFor(order, TWO, "Claw", "Claw", "Cat Form", false)
        t:ok(type(lay.Ravage) ~= "string", "out of stealth too: Ravage has no press (it was button 2's Ctrl + Shift)")
        t:ok(type(lay.Claw) ~= "string", "nor Claw: it's button 1's key")
    end)
    ns.db.buttonsFightKeep = keepWas
    if not ok then error(err, 0) end
    -- Why an empty key meant "Ravage all fight": the handler leaves the key alone when it's told nothing.
    t:ok(C._FormSnippet():find('if k and k ~= ""', 1, true) ~= nil, "the handler changes the key only when it's given a spell")
    -- The plan: the builder isn't dealt a press by a later pass ("b2 CS:Claw(deal 100 order)").
    local function c(spell, order, cell, lock)
        return { step = { spell = spell, kind = "damage" }, kind = "attack", score = 100 - order, due = true, order = order, cell = cell, lock = lock }
    end
    local cands = { c("Ravage", 1, false, true), c("Claw", 2, false), c("Ferocious Bite", 3, { b = 2, slot = "key" }), c("Rake", 4, { b = 1, slot = "shift" }) }
    local buttons = {
        { b = 1, kinds = { attack = true }, fights = true, keyHeld = true, pinned = { key = cands[1].step } },
        { b = 2, kinds = { attack = true }, fights = true },
    }
    local plan, why = BP.Allocate(cands, buttons, {}, nil, true)
    for b = 1, 2 do
        for _, slot in ipairs(BP.SLOTS) do
            local s = plan[b][slot]
            if not (b == 1 and slot == "key") then
                t:ok(not (s and s.spell == "Claw"), "Claw isn't on button " .. b .. " " .. slot .. " (" .. tostring(why[b][slot]) .. ")")
            end
        end
    end
    t:eq(plan[2].key and plan[2].key.spell, "Ferocious Bite", "the finisher is on button 2's key")
end)

-- Button 4 as the player has it: Cures, Buffs, and bringing back the dead.
local function buttons()
    return {
        { b = 1, kinds = { attack = true }, fights = true, keyHeld = true },
        { b = 4, kinds = { cure = true, buff = true, group = true, rez = true } },
    }
end
-- o: curse, poison (true: on you; a name: on that person), dead (a name), motw / thorns ("off": due), group (a name lacking it)
local function cands(o)
    o = o or {}
    local out = {}
    local function cure(spell, on, score)
        local who = type(on) == "string" and on or nil
        out[#out + 1] = { step = { spell = spell, kind = "dispel", unit = who and "party1" or "player", target = who }, kind = "cure",
            score = on and score + 26 or score, due = on and true or nil, from = "cure", now = on and "soft" or nil }
    end
    cure("Remove Curse", o.curse, 59); cure("Abolish Poison", o.poison, 58)
    out[#out + 1] = { step = { spell = "Rebirth", kind = "rez", unit = o.dead and "party2" or "target", target = o.dead }, kind = "rez",
        score = o.dead and 99 or 40, rare = (not o.dead) or nil, due = o.dead and true or nil, from = "rez", now = o.dead and "soft" or nil }
    local function buff(spell, state, score, default)
        if state == "off" then
            out[#out + 1] = { step = { spell = spell, kind = "buff" }, kind = "buff", score = score, due = true, from = "buff", now = "soft" }
        else
            out[#out + 1] = { step = { spell = spell, kind = "other", standby = true }, kind = "buff", score = score - 55, from = "other", keyDefault = default or nil }
        end
    end
    buff("Mark of the Wild", o.motw, 75, o.default ~= "Thorns"); buff("Thorns", o.thorns, 74.9, o.default == "Thorns")
    if o.group then
        out[#out + 1] = { step = { spell = "Mark of the Wild", kind = "buff", unit = "party1", target = o.group }, kind = "group", score = 76, due = true, from = "groupbuff", now = "soft" }
    end
    return out
end
local function keyOf(o, fight, homes)
    local BP = ns.buttonPlan
    local plan, why = BP.Allocate(cands(o), buttons(), {}, homes, fight)
    local k = plan[4].key
    return k and k.spell or nil, why[4].key, k, plan
end

ns:Register("test", "utility keys: a key holds the first of its spells whose condition is true now, else its default; never a cure by default", function(t)
    local BP = ns.buttonPlan
    -- Nothing true: the default, the buff that comes off next. Never a cure.
    local spell, why, _, plan = keyOf({})
    t:eq(spell, "Mark of the Wild", "nothing to cure, nobody dead, every buff on: the buff that comes off next")
    t:eq(why, "default", "as the button's default")
    spell = keyOf({ default = "Thorns" })
    t:eq(spell, "Thorns", "Thorns comes off first: Thorns")
    local onPress = {}
    for _, slot in ipairs(BP.SLOTS) do if slot ~= "key" and plan[4][slot] then onPress[plan[4][slot].spell] = slot end end
    t:ok(onPress["Remove Curse"] and onPress["Abolish Poison"], "the cures keep presses of their own to be found on")
    t:ok(onPress["Rebirth"] == "alt" or onPress["Rebirth"] == "more", "bringing back the dead waits on a far press: " .. tostring(onPress["Rebirth"]))
    -- A cure: only while that kind of thing is on you or on someone of your group.
    spell, why = keyOf({ curse = true })
    t:eq(spell, "Remove Curse", "a curse on you: Remove Curse"); t:eq(why, "now", "for as long as it's there")
    spell = keyOf({ poison = true })
    t:eq(spell, "Abolish Poison", "a poison on you: Abolish Poison (not Remove Curse)")
    local _, _, step = keyOf({ poison = "Tessa" })
    t:ok(step and step.spell == "Abolish Poison" and step.target == "Tessa" and step.unit == "party1", "a poison on Tessa: Abolish Poison, on her")
    t:eq(ns.buttonTip.On(step), " on Tessa", "and the tooltip says who")
    -- Bringing back the dead: only while someone is dead; before anything else.
    spell, _, step = keyOf({ dead = "Bram", curse = true, motw = "off" })
    t:eq(spell, "Rebirth", "Bram is dead: Rebirth first, over a cure and a buff")
    t:eq(step and step.target, "Bram", "on Bram")
    -- A buff: only while it's missing; your group's the same way, on them.
    spell, why = keyOf({ motw = "off", thorns = "off" })
    t:eq(spell, "Mark of the Wild", "no buffs: Mark of the Wild"); t:eq(why, "now", "because it's off")
    spell = keyOf({ thorns = "off" })
    t:eq(spell, "Thorns", "Mark of the Wild up: Thorns")
    spell, _, step = keyOf({ group = "Tessa" })
    t:ok(spell == "Mark of the Wild" and step.target == "Tessa", "Tessa lacks Mark of the Wild: on her")
    spell = keyOf({ curse = true, motw = "off" })
    t:eq(spell, "Remove Curse", "a curse and a buff off: the cure first (the fixed order)")
    -- In a fight: a cure that's due still; with nothing due no buff and no cure on the key.
    spell = keyOf({ curse = true }, true)
    t:eq(spell, "Remove Curse", "at the pull with a curse on you: its cure")
    spell = keyOf({}, true)
    t:eq(spell, nil, "at the pull with nothing due: the key holds no buff and no cure")
    -- A cure whose own press was the key (before this version) finds another.
    local homes = { ["spell:Remove Curse"] = { b = 4, slot = "key" } }
    spell = keyOf({}, false, homes)
    t:ok(spell ~= "Remove Curse", "its old home on the key isn't kept")
    t:ok(homes["spell:Remove Curse"] == nil or homes["spell:Remove Curse"].slot ~= "key", "and it has a new one: " .. tostring(homes["spell:Remove Curse"] and homes["spell:Remove Curse"].slot))
    -- The rule itself, both ways for each condition.
    t:ok(not BP.KeyOK({ from = "cure" }) and BP.KeyOK({ from = "cure", due = true }), "a cure: only while due")
    t:ok(not BP.KeyOK({ from = "rez" }) and BP.KeyOK({ from = "rez", due = true }), "a res: only while someone is dead")
    t:ok(BP.KeyOK({ from = "other", kind = "buff" }) and not BP.KeyOK({ from = "other", kind = "buff" }, true), "a buff that's on: the default out of a fight, not in one")
    t:ok(BP.KeyOK({ from = "buff", kind = "buff", due = true }, true), "(one that's due is never barred)")
    t:ok(BP.KeyOK({ kind = "attack" }, true) and not BP.KeyOK(nil), "an attack always; nothing never")
    for _, from in ipairs({ "cure", "rez", "buff", "friend", "groupbuff" }) do t:ok(BP.KEY_WHEN_DUE[from], from .. " takes the key while true") end
    local at = {}
    for i, from in ipairs(BP.KEY_ORDER) do at[from] = i end
    t:ok(at.rez < at.cure and at.cure < at.buff and at.buff < at.friend and at.friend < at.groupbuff and at.groupbuff < at.buffitem and at.buffitem < at.back,
        "the fixed order: the dead, a cure, your buffs, your group's, a buff item, your form again")
end)

ns:Register("test", "utility keys: who is cursed, who is dead, which buff comes off next", function(t)
    local BP = ns.buttonPlan
    local on = { player = {}, party1 = { Poison = "Venom Sting" }, party2 = { Poison = "Other", Curse = "Curse of Weakness" } }
    local people = { { unit = "player" }, { unit = "party1", name = "Tessa" }, { unit = "party2", name = "Bram" } }
    local a = BP.Afflicted(people, function(u) return on[u] end)
    t:ok(a.Poison and a.Poison.unit == "party1" and a.Poison.name == "Tessa", "a poison on Tessa (the first who has it)")
    t:ok(a.Curse and a.Curse.name == "Bram", "a curse on Bram")
    on.player = { Poison = "Mine" }
    a = BP.Afflicted(people, function(u) return on[u] end)
    t:ok(a.Poison.unit == "player" and a.Poison.name == nil, "on you too: you first")
    t:eq(next(BP.Afflicted(people, function() return nil end)), nil, "nothing readable: nothing due")
    t:eq(next(BP.Afflicted(people, function() error("hidden") end)), nil, "a read the game refuses: nothing due, no error")
    local dispels = { { spell = "Remove Curse", types = { Curse = true } }, { spell = "Abolish Poison", types = { Poison = true } } }
    local function all() return true end
    local cures = BP.Cures(dispels, all, { Poison = { unit = "party1", name = "Tessa", what = "Venom Sting" } })
    t:ok(cures[1].due == false and cures[1].who == nil, "no curse anywhere: Remove Curse isn't due")
    t:ok(cures[2].due and cures[2].who.unit == "party1" and cures[2].who.name == "Tessa", "Abolish Poison is, for Tessa")
    cures = BP.Cures(dispels, all, { Curse = "Curse of Weakness" })
    t:ok(cures[1].due and cures[1].who.unit == "player", "a curse on you (the old reading): on you")
    -- The dead.
    t:eq(BP.DeadOf({ { unit = "party1", name = "Tessa" }, { unit = "party2", name = "Bram", dead = true } }).name, "Bram", "Bram is dead")
    t:eq(BP.DeadOf({ { unit = "party1", name = "Tessa" } }), nil, "nobody dead: nobody")
    t:eq(BP.DeadOf({ { unit = "party1", name = "Tessa", dead = true, far = true } }), nil, "dead but out of reach: not yet")
    t:eq(BP.DeadOf({ { unit = "party1", name = "Tessa", dead = true, online = false } }), nil, "dead and offline: no")
    t:ok(pcall(BP.DeadNow), "read from the game without error")
    -- The buff that comes off next.
    local rows = { { spell = "Mark of the Wild", known = true, on = true, left = 1500 }, { spell = "Thorns", known = true, on = true, left = 400 },
        { spell = "Omen of Clarity", known = false, on = true, left = 5 } }
    t:eq((BP.NextOff(rows)), "Thorns", "Thorns has less left")
    rows[2].on = false
    t:eq((BP.NextOff(rows)), "Mark of the Wild", "Thorns off: Mark of the Wild is the one still on")
    t:eq((BP.NextOff({ { spell = "Aura", known = true, on = true, left = 1e9 } })), nil, "one that never ends doesn't come off")
    t:eq(BP.KeyDefault({ { spell = "Mark of the Wild", known = true, on = false } }), "Mark of the Wild", "none on you: the first you know")
    t:eq(BP.KeyDefault({}), nil, "a class with no buffs: no default")
end)

ns:Register("test", "buttons: a fight spell on button 2's key is bright in a fight (no faded blue over Ferocious Bite)", function(t)
    local BB = ns.buffButton
    t:ok(BB.FightBright(false, false, true), "Ferocious Bite on the key, no buff wanted: bright")
    t:ok(BB.FightBright(true, false, false), "the buff the rotation wants: bright, as before")
    t:ok(BB.FightBright(false, true, false), "a heal wanted and the key heals: bright, as before")
    t:ok(not BB.FightBright(false, false, false), "a buff that isn't wanted in a fight: faded, as before")
    -- Grey then says one thing, the same as on every face: it can't be cast yet.
    t:ok((ns.StatusLook("3", nil)), "on cooldown: grey")
    t:ok(not (ns.StatusLook("", nil)), "ready: not grey")
end)
