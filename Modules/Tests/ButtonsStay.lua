-- Self-tests for 0.35.948: food on a button's key, a due thing going quiet, a button staying while it's
-- pressed, and "Always show". Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they
-- touch is put back.
--   "It's not suggesting food"                          -> what's only there while wanted takes its button's
--                                                          key (BP.Allocate "now"); food, a bandage, a drink
--                                                          count as due (X.DueWhy s.rest); R.FoodWhy says why
--   "my fourth button seems to always stay activated"   -> BS.QuietStep: shown BS.QUIET_AFTER s, not pressed
--   "that timer just keeps resetting"                   -> BS.Pressed / AF.Pressed: every press, not only heals
--   "some of the buttons ... stay visible forever"      -> BS.Always, on the menu and in Flow Settings

local _, ns = ...

ns:Register("test", "rest: food takes its button's key while it's wanted, and the key's own spell comes back after", function(t)
    local BP = ns.buttonPlan
    local function cands(food)
        local out = {
            { step = { spell = "Remove Curse", kind = "dispel" }, kind = "cure", score = 59 },
            { step = { spell = "Abolish Poison", kind = "dispel" }, kind = "cure", score = 58 },
            { step = { spell = "Mark of the Wild", kind = "buff" }, kind = "buff", score = 40 },
            { step = { spell = "Tranquility", kind = "other", standby = true }, kind = "buff", score = 20, filler = true },
        }
        if food then out[#out + 1] = food end
        return out
    end
    local function buttons(pin)
        return {
            { b = 1, kinds = { attack = true }, fights = true, keyHeld = true },
            { b = 4, kinds = { cure = true, buff = true, food = true, bandage = true }, pinned = pin and { key = pin } or nil, pinWhy = pin and { key = "yours" } or nil },
        }
    end
    local brie = { item = "item:1707", kind = "heal", food = true, rest = true, label = "Eat: Stormwind Brie" }
    local homes = {}
    local plan = BP.Allocate(cands(), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Remove Curse", "nothing to eat: the key is the button's first spell")
    t:eq(plan[4].alt, nil, "and Alt, the last press dealt, is free (the diagnostics of 13 Dec: 'Alt -')")
    -- The way it was: food with no mark arrives after every spell is back on its own press.
    local old = BP.Allocate(cands({ step = brie, kind = "food", score = 88, due = true }), buttons(), {}, homes)
    t:ok(old[4].alt == brie and old[4].key.spell == "Remove Curse", "unmarked (before 0.35.948): food on Alt, a small icon, the big one still Remove Curse")
    homes = {}
    BP.Allocate(cands(), buttons(), {}, homes)
    local now, why = BP.Allocate(cands({ step = brie, kind = "food", score = 88, due = true, now = true }), buttons(), {}, homes)
    t:ok(now[4].key == brie, "wanted now: food is on the key")
    t:eq(why[4].key, "now", "and the plan says why")
    t:eq(now[4].alt and now[4].alt.spell, "Remove Curse", "the key's own spell waits on the free press")
    t:eq(now[4].shift.spell, "Abolish Poison", "the other presses keep their spells")
    t:eq(homes["item:1707"], nil, "food gets no press of its own")
    t:ok(homes["spell:Remove Curse"] ~= nil and homes["spell:Remove Curse"].slot == "key", "Remove Curse's own press is still the key")
    local after = BP.Allocate(cands(), buttons(), {}, homes)
    t:eq(after[4].key.spell, "Remove Curse", "eaten: the key's spell is back")
    t:eq(after[4].alt, nil, "and Alt is free again")
    -- A key you gave a spell is yours; button 1's key is Flow's pick.
    local mine = { spell = "Thorns", kind = "buff" }
    local pinned = BP.Allocate(cands({ step = brie, kind = "food", score = 88, due = true, now = true }), buttons(mine), {}, {})
    t:ok(pinned[4].key == mine and pinned[4].alt == brie, "a key you gave a spell keeps it; food takes the filler's press (26.52.25: Tranquility's, never a cure's or a buff's)")
    t:ok(pinned[4].shift.spell == "Remove Curse" and pinned[4].ctrl.spell == "Abolish Poison" and pinned[4].more.spell == "Mark of the Wild", "the cures and the buff keep theirs")
    local one = BP.Allocate({ { step = brie, kind = "food", score = 88, due = true, now = true } },
        { { b = 1, kinds = { attack = true, food = true }, fights = true, keyHeld = true } }, {}, {})
    t:ok(one[1].key == nil and one[1].shift == brie, "button 1's key is never dealt (its key after a kill is BB.RestKey's)")
    t:ok(BP.PASSING.rest and BP.PASSING.camp and BP.PASSING.route and not BP.PASSING.heal, "what counts as only there while wanted")
    -- An item of kind "heal" keeps its own unit (a heal spell takes the button's).
    local units = BP.WithUnits({ [4] = { key = brie, shift = { spell = "Regrowth", kind = "heal", unit = "auto" } } }, function() return "mouseover" end)
    t:ok(units[4].key == brie and units[4].key.unit == nil, "food isn't put on whoever the mouse is over")
    t:eq(units[4].shift.unit, "mouseover", "a heal spell still is")
end)

ns:Register("test", "rest: a button shows for food, a bandage or a drink (they read as a heal kept ready)", function(t)
    local X = ns.extraButtons
    local curse = { spell = "Remove Curse", kind = "dispel" }
    local brie = { item = "item:1707", kind = "heal", food = true, label = "Eat: Stormwind Brie" }
    t:ok(not X.Due({ curse, nil, nil, brie }, false, false), "an item of kind heal without the mark (a potion kept ready): not due")
    brie.rest = true
    local why, ids = X.DueWhy({ curse, nil, nil, brie }, false, false)
    t:ok(why ~= nil and why:find("rest", 1, true) ~= nil and why:find("Alt", 1, true) ~= nil, "marked as resting: due, and it says which press: " .. tostring(why))
    t:ok(type(ids) == "table" and ids[1] == "item:1707", "with what's due, for going quiet")
    local _, two = X.DueWhy({ brie, nil, { spell = "Mark of the Wild", kind = "buff" } }, false, false)
    t:eq(#two, 2, "every due press is listed")
    local hostile, none = X.DueWhy({ curse }, true, false)
    t:ok(hostile ~= nil and none == nil, "an enemy targeted: up, with nothing listed (that never goes quiet)")
end)

ns:Register("test", "rest: why food is or isn't offered after a fight, in the engine's order", function(t)
    local R = ns.restWhy
    t:ok(R ~= nil, "RestWhy is loaded")
    if not R then return end
    local function code(o) return (R.FoodWhy(o)) end
    local base = { hurt = 20, start = 6, big = 15, quite = true, any = true, food = "Eat: Stormwind Brie", first = "Eat: Stormwind Brie" }
    local function with(over)
        local o = {}
        for k, v in pairs(base) do o[k] = v end
        for k, v in pairs(over) do o[k] = v end
        if over.none then for _, k in ipairs(over.none) do o[k] = nil end end
        return o
    end
    t:eq(code(base), "offered", "hurt, food in your bags, first in your order: offered")
    t:eq(code(with({ inCombat = true })), "fight", "in a fight")
    t:eq(code(with({ eating = true })), "eating", "eating already")
    t:eq(code(with({ fine = true })), "fine", "health shown and above 80%")
    t:eq(code({ hurt = 3, start = 6, big = 15 }), "nothurt", "the estimate under the mark")
    local _, words = R.FoodWhy({ hurt = 3, start = 6, big = 15 })
    t:ok(words:find("3 s of hits", 1, true) ~= nil and words:find("6", 1, true) ~= nil, "and the line carries the estimate and the mark: " .. words)
    t:eq(code(with({ off = true })), "off", "Eat food unticked")
    t:eq(code(with({ mounted = true })), "mounted", "mounted")
    t:eq(code(with({ hostile = true })), "enemy", "an enemy targeted")
    t:eq(code(with({ hurt = 8, quite = false, first = "Bandage: Silk Bandage" })), "little", "a little hurt: the bandage, not a sit")
    t:eq(code(with({ hurt = 8, quite = false, sitting = true })), "offered", "a little hurt but you'd sit to drink: food with it")
    t:eq(code(with({ none = { "food" } })), "nofood", "nothing to eat")
    local c, w = R.FoodWhy(with({ first = "Bandage: Silk Bandage" }))
    t:ok(c == "after" and w:find("Silk Bandage", 1, true) ~= nil, "a bandage first in your order: said")
    -- Where it is.
    t:ok(R.Where({ b = 4, slot = "key", shown = true }):find("button 4's key", 1, true) ~= nil, "on the button's key")
    t:ok(R.Where({ b = 4, slot = "alt", shown = false }):find("NOT on screen", 1, true) ~= nil, "a button that isn't up is said")
    t:ok(R.Where({ rest = {} }):find("none has the Rest job", 1, true) ~= nil, "no button rests")
    t:ok(R.Where({ rest = { 1 } }):find("button 1", 1, true) ~= nil, "Rest on button 1 only")
    t:ok(R.Fault("offered", { b = 4, slot = "key", shown = false }), "offered on a hidden button: a problem")
    t:ok(R.Fault("offered", { rest = { 4 } }), "offered and on no button: a problem")
    t:ok(not R.Fault("offered", { b = 4, slot = "key", shown = true }) and not R.Fault("little", { rest = { 4 } }) and not R.Fault("offered", { rest = { 1 } }),
        "shown, not offered, or button 1's own: none")
    local ok, lines = pcall(R.Lines)
    t:ok(ok and type(lines) == "table" and lines[2] ~= nil and lines[2]:find("now:", 1, true) ~= nil, "the diagnostics read: " .. tostring(ok and lines[2] or lines))
end)

ns:Register("test", "buttons: a due thing shown and not pressed goes quiet, and wakes when something changes", function(t)
    local BS = ns.buttonsStay
    local Q = BS.QUIET_AFTER
    local st = {}
    local motw = { "spell:Mark of the Wild" }
    t:ok(not BS.QuietStep(st, motw, 100, false, nil), "just due: shown")
    t:ok(not BS.QuietStep(st, motw, 100 + Q - 1, false, nil), "still shown just under " .. Q .. " s")
    t:ok(BS.QuietStep(st, motw, 100 + Q, false, nil), "shown " .. Q .. " s and not pressed: quiet")
    t:ok(BS.QuietStep(st, motw, 100 + Q * 10, false, nil), "and it stays quiet (it stood 3 min 7 s in Orgrimmar)")
    t:ok(not BS.QuietStep(st, motw, 500, true, nil), "a fight, or leaving a rest area: back")
    t:ok(BS.QuietStep(st, motw, 500 + Q, false, nil), "for the same time again")
    t:ok(not BS.QuietStep(st, { "spell:Mark of the Wild", "item:1707" }, 600, false, nil), "something else due too: back")
    t:ok(BS.QuietStep(st, { "spell:Mark of the Wild", "item:1707" }, 600 + Q, false, nil), "left alone: quiet")
    t:ok(BS.QuietStep(st, motw, 601 + Q, false, nil), "one of the two done: nothing new, still quiet")
    t:ok(not BS.QuietStep(st, nil, 700, false, nil) and st.since == nil, "nothing due: forgotten")
    t:ok(not BS.QuietStep(st, motw, 710, false, nil), "the buff ran out again: shown afresh")
    t:ok(not BS.QuietStep(st, motw, 710 + Q + 5, false, 710 + Q - 2), "a press starts the wait again")
    t:ok(BS.QuietStep(st, motw, 710 + Q * 2, false, 710 + Q - 2), "and it goes quiet " .. Q .. " s after the last press")
    t:ok(not BS.QuietStep(st, motw, 2000, false, 1999), "pressing its key while it's quiet brings it back")
    -- The button's own look: an enemy targeted is never quiet; the setting off, never.
    local keep = { state = BS.state[9], pressed = BS.pressedAt[9], wakeAt = BS.wakeAt, wakeWhy = BS.wakeWhy, count = BS.quietCount[9], saved = ns.db.buttonsQuiet }
    local ok, err = pcall(function()
        ns.db.buttonsQuiet = nil
        BS.wakeAt = 0
        BS.state[9], BS.pressedAt[9], BS.quietCount[9] = nil, nil, nil
        t:ok(not BS.Quiet(9, motw, 100, false), "button's look: shown")
        t:ok(BS.Quiet(9, motw, 100 + Q, false), "quiet after " .. Q .. " s")
        t:eq(BS.quietCount[9], 1, "counted for the diagnostics")
        BS.Wake("a fight began", 100 + Q + 1)
        t:ok(not BS.Quiet(9, motw, 100 + Q + 2, false), "BS.Wake brings it back")
        t:ok(not BS.Quiet(9, motw, 100 + Q + 2 + Q * 3, true), "an enemy targeted: never quiet")
        ns.db.buttonsQuiet = false
        t:ok(not BS.Quiet(9, motw, 9000, false) and not BS.Quiet(9, motw, 9000 + Q * 2, false), "the setting off: it stays while the thing is due")
    end)
    BS.state[9], BS.pressedAt[9], BS.wakeAt, BS.wakeWhy, BS.quietCount[9] = keep.state, keep.pressed, keep.wakeAt, keep.wakeWhy, keep.count
    ns.db.buttonsQuiet = keep.saved
    if not ok then error(err, 0) end
    t:ok(BS.LeftRest(true, false) and not BS.LeftRest(false, true) and not BS.LeftRest(nil, false), "leaving a rest area wakes; entering one, or the first look, doesn't")
    t:ok(BS.QuietWords("Mark of the Wild on Ctrl is due (buff)"):find(tostring(Q) .. " s", 1, true) ~= nil, "buttons up says how long it waited")
    local okL, lines = pcall(ns.extraButtons.UpLines, 100)
    t:ok(okL and table.concat(lines, "\n"):find("goes quiet", 1, true) ~= nil, "and the rule is in the diagnostics")
end)

ns:Register("test", "buttons: every press out of a fight starts the time again, not only a heal that lands", function(t)
    local BS, AF = ns.buttonsStay, ns.afterFight
    local S = AF.SECS
    t:ok(BS.PressedUpAt(100, 100 + S - 0.1, S) and not BS.PressedUpAt(100, 100 + S + 0.1, S) and not BS.PressedUpAt(nil, 100, S), "a press keeps its button " .. S .. " s")
    local keep = { untilT = AF.untilT, castFrom = AF.castFrom, channel = AF.channel, p3 = BS.pressedAt[3], p1 = BS.pressedAt[1], saved = ns.db.buttonsAfterFight }
    local ok, err = pcall(function()
        ns.db.buttonsAfterFight = nil
        AF.untilT, AF.castFrom, AF.channel = nil, nil, false
        t:ok(not AF.Pressed(1000), "no fight just ended: a press brings the others up for nothing")
        AF.FightEnded(1000)
        t:ok(AF.Pressed(1000 + S - 1), "after a fight, while they're up: a press counts")
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1000 + S + 3), "and they're still up past the first " .. S .. " s (a cure, a buff, food: no heal landed)")
        t:ok(AF.Pressed(1000 + S + 3) and AF.UpAt(AF.untilT, AF.castFrom, 1000 + 2 * S + 2), "press again: again from that press")
        t:ok(not AF.UpAt(AF.untilT, AF.castFrom, 1000 + 2 * S + 3.1), "stop pressing: they go")
        -- A button's own press, any time out of a fight.
        BS.pressedAt[3], BS.pressedAt[1] = nil, nil
        t:ok(not BS.Pressed(3, 2000, true) and BS.pressedAt[3] == nil, "in a fight nothing is noted (nothing can be shown or hidden)")
        t:ok(not BS.Pressed(1, 2000, false) and BS.pressedAt[1] == nil, "button 1 is the Flow key: its presses don't count")
        AF.untilT = 2000 + 1
        t:ok(BS.Pressed(3, 2000, false), "a press of button 3")
        t:ok(BS.PressedUp(3, 2000 + S - 0.1) and not BS.PressedUp(3, 2000 + S + 0.1), "keeps button 3 for " .. S .. " s")
        t:near(AF.untilT, 2000 + S, 0.001, "and, after a fight, the rest with it")
        t:ok(BS.KeptWhy(3, 2001) == BS.PRESSED_WORDS, "buttons up says why it's still there")
        ns.db.buttonsAfterFight = false
        t:ok(not BS.PressedUp(3, 2001), "the setting off: a press keeps nothing")
    end)
    AF.untilT, AF.castFrom, AF.channel = keep.untilT, keep.castFrom, keep.channel
    BS.pressedAt[3], BS.pressedAt[1] = keep.p3, keep.p1
    ns.db.buttonsAfterFight = keep.saved
    if not ok then error(err, 0) end
    t:ok(AF.Line():find("each press", 1, true) ~= nil, "the diagnostics line says so")
    -- The real buttons are listened to.
    local okH, errH = pcall(BS.HookAll)
    t:ok(okH, "listening to the buttons' clicks works: " .. tostring(errH))
end)

ns:Register("test", "buttons: Always show keeps a button up with its key's spell; Hide is how it comes", function(t)
    local BS, BB, X = ns.buttonsStay, ns.buffButton, ns.extraButtons
    t:ok(not BS.AlwaysOf(2, nil) and BS.AlwaysOf(2, true), "button 2's is its 'always shows its key'")
    t:ok(not BS.AlwaysOf(3, nil, nil) and not BS.AlwaysOf(3, nil, {}) and BS.AlwaysOf(3, nil, { always = true }), "buttons 3 and 4 keep their own")
    t:ok(not BS.AlwaysOf(3, true, {}), "and button 2's tick isn't theirs")
    -- An always-shown button 2 with no heal of its own shows what its key casts by the plan.
    t:eq(BB.IdleWhat({ fill = true, key = { spell = "Wrath" } }), "key", "always show, a button that fights: its key's spell")
    t:eq(BB.IdleWhat({ fill = false, key = { spell = "Wrath" } }), "hide", "hide: it goes away")
    t:eq(BB.IdleWhat({ fill = true, heal = { spell = "Regrowth" }, key = { spell = "Wrath" } }), "heal", "a button that heals shows its heal, as before")
    t:eq(BB.IdleWhat({ fill = true, standby = { spell = "Prowl" }, key = { spell = "Wrath" } }), "standby", "a cat's Prowl first, as before")
    -- Buttons 3 and 4: wanted while it's set.
    t:ok(X.Wanted(false, false, BS.AlwaysOf(4, nil, { always = true })), "nothing due, always show: wanted")
    -- Saved, and put back.
    if InCombatLockdown() then return end
    ns.db.buffButton = ns.db.buffButton or {}
    local keep2, keepNext = ns.db.buffButton.fillKey, ns.db.buffButton.always
    local e4 = ns.buttons.Extra(4)
    local keep4 = e4.always
    local ok, err = pcall(function()
        t:ok(BS.SetAlways(4, true) and BS.Always(4), "button 4 set to always show")
        t:ok(BS.KeptWhy(4, 0):find("always show", 1, true) ~= nil, "buttons up says so")
        t:ok(BS.SetAlways(4, false) and not BS.Always(4) and e4.always == nil, "and back to hiding")
        t:ok(BS.SetAlways(2, true) and BB.FillKey(), "button 2's is the same tick as before")
        t:ok(BS.SetAlways(2, false) and not BB.FillKey(), "off again")
        t:ok(not BS.SetAlways(1, true) and not BS.Always(1), "button 1 is the Flow key: no such choice")
    end)
    ns.db.buffButton.fillKey, ns.db.buffButton.always, e4.always = keep2, keepNext, keep4
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: Hide when there's nothing to do / Always show, on a button's right-click menu", function(t)
    local J, BS = ns.buttons, ns.buttonsStay
    if InCombatLockdown() then return end
    local b = math.min(J.Count(), 3)
    if b < 2 then
        local okM, items = pcall(J.MenuItems, 1)
        local found = false
        for _, it in ipairs(okM and items or {}) do if it.text == "Always show" then found = true end end
        t:ok(okM and not found, "one button (the Flow key): no such choice on its menu")
        return
    end
    ns.db.buffButton = ns.db.buffButton or {}
    local keep2, keepNext, e = ns.db.buffButton.fillKey, ns.db.buffButton.always, b >= 3 and J.Extra(b) or nil
    local keepE = e and e.always
    local ok, err = pcall(function()
        BS.SetAlways(b, false)
        local items = J.MenuItems(b)
        local hide, always
        for _, it in ipairs(items) do
            if it.text == "Hide when there's nothing to do" then hide = it end
            if it.text == "Always show" then always = it end
        end
        t:ok(hide ~= nil and always ~= nil, "button " .. b .. "'s menu has both choices")
        if not (hide and always) then return end
        t:ok(hide.checked == true and always.checked == false, "it comes hiding with nothing to do")
        local okC, errC = pcall(always.func)
        t:ok(okC, "clicking Always show works: " .. tostring(errC))
        t:ok(BS.Always(b), "and the button is set to always show")
        pcall(always.refresh, always); pcall(hide.refresh, hide)
        t:ok(always.checked == true and hide.checked == false, "the ticks follow")
        okC, errC = pcall(hide.func)
        t:ok(okC and not BS.Always(b), "clicking Hide puts it back: " .. tostring(errC))
        local first = J.MenuItems(1)
        for _, it in ipairs(first) do t:ok(it.text ~= "Always show", "button 1's menu hasn't it") end
    end)
    ns.db.buffButton.fillKey, ns.db.buffButton.always = keep2, keepNext
    if e then e.always = keepE end
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: the buttons' new ticks in Flow Settings (On your screen)", function(t)
    local BS = ns.buttonsStay
    if InCombatLockdown() then return end
    local found = {}
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(d) == "table" and type(d.label) == "string" then found[d.label] = d end
    end
    ns.db.buffButton = ns.db.buffButton or {}
    local keep = { fill = ns.db.buffButton.fillKey, nextBuff = ns.db.buffButton.always, quiet = ns.db.buttonsQuiet, e3 = ns.buttons.Extra(3).always, e4 = ns.buttons.Extra(4).always }
    local ok, err = pcall(function()
        for b = 2, 4 do
            local d = found[string.format("Button %d always shows", b)]
            t:ok(d ~= nil and d.group == "screen" and d.topic == "general.windows", "button " .. b .. "'s tick is under On your screen")
            if d then
                local okS, errS = pcall(d.set, true)
                t:ok(okS and d.get() == true and BS.Always(b), "ticking it sets button " .. b .. " to always show: " .. tostring(errS))
                pcall(d.set, false)
                t:ok(d.get() == false and not BS.Always(b), "unticking it puts it back")
            end
        end
        local q = found["A button nobody presses goes away after half a minute"]
        t:ok(q ~= nil and q.group == "screen", "going quiet has its tick there too")
        if q then
            t:ok(pcall(q.set, false) and q.get() == false and not BS.QuietOn(), "unticked: a due thing holds its button for as long as it's due")
            t:ok(pcall(q.set, true) and q.get() == true and BS.QuietOn(), "ticked: it goes quiet")
        end
    end)
    ns.db.buffButton.fillKey, ns.db.buttonsQuiet = keep.fill, keep.quiet; ns.db.buffButton.always = keep.nextBuff
    ns.buttons.Extra(3).always, ns.buttons.Extra(4).always = keep.e3, keep.e4
    if not ok then error(err, 0) end
end)
