-- Self-tests for the buttons the player can count on (0.35.875 on): every small icon casts its press on a
-- click (a heal on you), a heal button's key heals in a form, the buttons stay up after a fight while you
-- heal, the presses keep their spells, and each press can be given a spell in Flow Buttons.
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back. No game
-- function is stood in for (CLAUDE.md: it would taint the Flow key); no secure button is clicked (a click
-- from add-on code would be a blocked action): what a click would cast is read from its attributes.
--
-- The report (a level 33 feral druid, 2026-12-10): "after a fight the buttons disappear, even while I'm
-- healing myself"; "spells move between buttons"; "clicking one of the smaller buttons to heal didn't cast
-- on me"; "edit buttons shows all the options, but I can't assign what each button holds"; and R and F
-- showed a "?" in Cat Form fights.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local _ = with

-------------------------------------------------------------------------------
-- 0.35.875: a click on any small icon casts its press, a heal on a friendly target else you
-------------------------------------------------------------------------------
ns:Register("test", "click: a small icon's click unit is one the game knows (a heal: your friendly target, else you)", function(t)
    t:eq(ns.ClickUnit("auto", true), nil, "auto: the game's own choice (a friendly target, else you)")
    t:eq(ns.ClickUnit("auto", false), "player", "auto with the game not putting heals on you: you")
    t:eq(ns.ClickUnit("mouseover", true), nil, "hover: the mouse is on the icon, so the game's own choice")
    t:eq(ns.ClickUnit("mouseover", false), "player", "hover, the game not putting heals on you: you")
    t:eq(ns.ClickUnit("target", true), "target", "an attack stays on your target")
    t:eq(ns.ClickUnit("player", true), "player", "you stays you")
    local X = ns.extraButtons
    local a = X.PressAttrs({ spell = "Regrowth", kind = "heal", unit = "auto" }, true)
    t:ok(a.type == "spell" and a.spell == "Regrowth" and a.unit == false and a.item == false, "a heal's icon: casts it, no unit (the game picks)")
    a = X.PressAttrs({ spell = "Regrowth", kind = "heal", unit = "mouseover" }, true)
    t:ok(a.unit == false, "a hover heal's icon: never on whoever the mouse is over (that's the icon)")
    a = X.PressAttrs({ spell = "Rake", kind = "damage", unit = "target" }, true)
    t:ok(a.type == "spell" and a.unit == "target", "an attack's icon: on your target")
    a = X.PressAttrs({ item = "item:2290", kind = "buff" }, true)
    t:ok(a.type == "item" and a.item == "item:2290" and a.unit == false and a.spell == false, "an item's icon: uses the item")
    a = X.PressAttrs(nil, true)
    t:ok(a.type == false and a.spell == false and a.unit == false, "nothing on the press: every attribute cleared")
end)

ns:Register("test", "click: every button's small icons are secure buttons set to cast what their press casts", function(t)
    local X = ns.extraButtons
    local any = false
    for b, btn in pairs(X._Buttons()) do
        for i, p in ipairs(btn.presses or {}) do
            t:ok(p:GetObjectType() == "Button" and p.GetAttribute ~= nil, "button " .. b .. " icon " .. i .. ": a button, not a picture")
            t:eq(p:GetAttribute("*type2"), "macro", "button " .. b .. " icon " .. i .. ": a right-click casts nothing")
            local s = btn.flowSteps and btn.flowSteps[i + 1]
            if s and btn.flowText then
                any = true
                local want = X.PressAttrs(s)
                t:eq(p:GetAttribute("type"), want.type or nil, "button " .. b .. " icon " .. i .. ": its click casts its press's kind")
                t:eq(p:GetAttribute(s.spell and "spell" or "item"), s.spell or s.item, "button " .. b .. " icon " .. i .. ": the press's own spell or item")
            end
            local u = p:GetAttribute("unit")
            t:ok(u ~= "auto" and u ~= "mouseover", "button " .. b .. " icon " .. i .. ": never a unit a click can't mean (" .. tostring(u) .. ")")
        end
    end
    -- Button 1's (ClickSlots.lua) and button 2's (CareKeys.lua) small icons: the same rule.
    for slot, sb in pairs(ns.clickSlots and ns.clickSlots.buttons or {}) do
        local u = sb:GetAttribute("unit")
        t:ok(u ~= "auto" and u ~= "mouseover", "button 1's " .. slot .. " icon: a unit a click can mean (" .. tostring(u) .. ")")
    end
    for slot, ic in pairs(ns.careKeys and ns.careKeys._icons or {}) do
        local u = ic:GetAttribute("unit")
        t:ok(u ~= "auto" and u ~= "mouseover", "button 2's " .. slot .. " icon: a unit a click can mean (" .. tostring(u) .. ")")
    end
    if not any then t:ok(true, "(no press set on buttons 3 and 4 now: only the frames checked)") end
    -- The tooltip says a click casts it.
    local btn = X._Buttons()[3] or X._Buttons()[4]
    if btn and btn.presses and btn.presses[1] then
        local ok = pcall(X.PressTip, btn.presses[1], { spell = "Regrowth", kind = "heal" }, 1, 3)
        GameTooltip:Hide()
        local said = false
        for _, l in ipairs(X.lastTip or {}) do if l:find("Click: cast it", 1, true) then said = true end end
        t:ok(ok and said, "pointing at a small icon says a click casts it")
    end
end)

-------------------------------------------------------------------------------
-- 0.35.876: a heal button's key heals in a form (R and F showed "?" all fight in Cat Form)
-------------------------------------------------------------------------------
ns:Register("test", "buttons: in a form, a button's own heal or cure stays on its key; a heal that isn't its job waits", function(t)
    local FS, BP = ns.formSpells, ns.buttonPlan
    local heal = { spell = "Rejuvenation", kind = "heal" }
    local s, held = FS.KeyStep(heal, true, false, true, false)
    t:ok(s == heal and not held, "Cat Form, the heal button's own heal: on its key")
    s, held = FS.KeyStep(heal, true, false, true, true)
    t:ok(s == nil and held, "with \"waits until critical\" ticked: held, as 0.35.838 did")
    s, held = FS.KeyStep(heal, true, false, false, false)
    t:ok(s == nil and held, "a heal that isn't the button's job: held (\"E healed me out of Cat Form\")")
    s, held = FS.KeyStep(heal, true, true, false, false)
    t:ok(s == heal and not held, "critical: any heal stays")
    -- Whose job: the plan's kind against the button's.
    local healer = BP.KindsOf({ "heal", "healOthers" })
    local curer = BP.KindsOf({ "cures", "buffs", "rest", "world" })
    local fighter = BP.KindsOf({ "fight" })
    t:ok(BP.IsOwn("heal", healer), "a heal on button 3 (Heal yourself): its own")
    t:ok(BP.IsOwn("cure", curer), "Remove Curse on button 4 (Cures): its own")
    t:ok(not BP.IsOwn("heal", fighter), "a heal on a fight button: not its own")
    t:ok(not BP.IsOwn("attack", fighter) and not BP.IsOwn("utility", fighter), "a fight's own spells: never \"own\" here (they're the fight's)")
    t:ok(not BP.IsOwn(nil, healer), "a step the plan doesn't know: not its own")
    -- The pull, Flow's own functions stood in for: button 3's Rejuvenation in Cat Form.
    local oldDrops, oldCrit, oldHeld, oldOwn = FS.Drops, ns.rotation.Critical, FS.heldBack, BP.OwnJob
    local oldHold = ns.db.buttonsFormHold
    local ok, err = pcall(function()
        FS.Drops = function() return true end
        ns.rotation.Critical = function() return false end
        BP.OwnJob = function(b) return b == 3 end
        ns.db.buttonsFormHold = nil
        local k, h = FS.FightKey(heal, 3)
        t:ok(k == heal and not h, "the pull in Cat Form: button 3's key keeps Rejuvenation")
        k, h = FS.KeyStep(heal, true, false, false, FS.HoldOwn())
        t:ok(k == nil and h, "the same heal where it isn't the job: held")
        ns.db.buttonsFormHold = true
        k, h = FS.FightKey(heal, 3)
        t:ok(k == nil and h, "with the setting ticked: held")
    end)
    FS.Drops, ns.rotation.Critical, FS.heldBack, BP.OwnJob = oldDrops, oldCrit, oldHeld, oldOwn
    ns.db.buttonsFormHold = oldHold
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: the form-hold setting is on every button's right-click, off by default", function(t)
    local FS = ns.formSpells
    local old = ns.db.buttonsFormHold
    ns.db.buttonsFormHold = nil
    t:ok(not FS.HoldOwn(), "off by default: a heal button heals in a form")
    local found
    local okW, rows = pcall(ns.settings.WindowItems, ns.settings, "buttons", "More for the buttons")
    for _, it in ipairs(okW and rows or {}) do
        if type(it.text) == "string" and it.text:find("heal button's key waits", 1, true) then found = it end
        for _, sub in ipairs(type(it.sub) == "table" and it.sub or {}) do
            if type(sub.text) == "string" and sub.text:find("heal button's key waits", 1, true) then found = sub end
        end
    end
    t:ok(found ~= nil, "it's under More for the buttons")
    if found and found.func then
        local okC = pcall(found.func, found)
        t:ok(okC and FS.HoldOwn(), "a click ticks it")
        pcall(found.func, found)
        t:ok(not FS.HoldOwn(), "a second click unticks it")
    end
    ns.db.buttonsFormHold = old
end)

-------------------------------------------------------------------------------
-- 0.35.877: the buttons stay up after a fight, and each heal starts the time again from when it lands
-------------------------------------------------------------------------------
ns:Register("test", "buttons: after a fight they stay up AF.SECS, a heal keeps them up and starts it again as it lands", function(t)
    local AF = ns.afterFight
    local S = AF.SECS
    local saved = { untilT = AF.untilT, castFrom = AF.castFrom, channel = AF.channel, now = AF.Now }
    local ok, err = pcall(function()
        local clock = 1000
        AF.Now = function() return clock end
        AF.untilT, AF.castFrom, AF.channel = nil, nil, false
        t:ok(not AF.UpAt(AF.untilT, AF.castFrom, clock), "before any fight: not up")
        t:ok(not AF.Began(clock) and AF.castFrom == nil, "a heal with no fight just ended brings nothing up")
        AF.FightEnded(1000)
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1000 + S - 0.1), "the fight ended: up for " .. S .. " s")
        t:ok(not AF.UpAt(AF.untilT, AF.castFrom, 1000 + S + 0.1), "and gone after")
        -- Regrowth: begun 5 s later, a 2 s cast.
        t:ok(AF.Began(1005), "a heal begun while up")
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1000 + S + 1), "up all the while it's cast, past the first " .. S .. " s")
        t:ok(AF.Landed(1007), "it lands")
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1007 + S - 0.1) and not AF.UpAt(AF.untilT, AF.castFrom, 1007 + S + 0.1),
            "up " .. S .. " s from when it landed")
        -- Several in a row: an instant one, then a bandage's channel.
        AF.Landed(1012)
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1012 + S - 0.1), "an instant heal: again from when it landed")
        AF.Began(1015, true)
        t:ok(AF.channel and AF.UpAt(AF.untilT, AF.castFrom, 1023), "a bandage: up while its channel runs")
        AF.Landed(1023)
        t:ok(AF.UpAt(AF.untilT, AF.castFrom, 1023 + S - 0.1) and not AF.UpAt(AF.untilT, AF.castFrom, 1023 + S + 0.1), "and " .. S .. " s from its end")
        -- A cast the game never said ended doesn't keep them up for good.
        AF.FightEnded(2000)
        AF.Began(2001)
        t:ok(not AF.UpAt(AF.untilT, AF.castFrom, 2001 + AF.MAX_CAST + 0.1), "a cast with no end: up at most " .. AF.MAX_CAST .. " s")
        -- Long after: a heal brings nothing up.
        AF.castFrom = nil
        t:ok(not AF.Began(3000) and not AF.Landed(3000), "a heal long after the fight: nothing comes up")
    end)
    AF.untilT, AF.castFrom, AF.channel, AF.Now = saved.untilT, saved.castFrom, saved.channel, saved.now
    t:ok(ok, "ran: " .. tostring(err))
    local def = { heals = { "Regrowth", "Healing Touch" }, hots = { "Rejuvenation" } }
    t:ok(AF.IsHeal("Regrowth", def) and AF.IsHeal("Rejuvenation", def), "your class's heals and heals over time")
    t:ok(AF.IsHeal("Flash of Light", nil, "heal"), "any spell whose role is a heal (every class)")
    t:ok(AF.IsHeal("First Aid", nil) and AF.IsHeal("Heavy Wool Bandage", nil) and AF.IsHeal("Greater Healing Potion", nil), "a bandage or a healing potion")
    t:ok(not AF.IsHeal("Wrath", def) and not AF.IsHeal(nil, def), "an attack isn't")
end)

ns:Register("test", "click: after a fight every button is up (as while you hold a modifier), the tick turns it off", function(t)
    local AF, PV, X = ns.afterFight, ns.buttonPreview, ns.extraButtons
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local saved = { untilT = AF.untilT, castFrom = AF.castFrom, now = AF.Now, active = PV.active, on = ns.db.buttonsAfterFight }
    local ok, err = pcall(function()
        local clock = 5000
        AF.Now = function() return clock end
        ns.db.buttonsAfterFight = nil
        AF.FightEnded(clock)
        t:ok(PV.AfterFight(), "the fight just ended: the buttons are wanted")
        PV.Step(PV.AfterFight(), 0.1)
        t:ok(PV.active and PV.PressesUp(), "every button up, its small icons too")
        t:ok(X.Wanted(false, false, PV.active), "a button with nothing due stays")
        clock = clock + AF.SECS + 1
        t:ok(not PV.AfterFight(), AF.SECS .. " s on, no heal: no longer wanted (the usual fade follows)")
        -- The tick, as a click on it (every button's More for the buttons).
        local found
        local okW, rows = pcall(ns.settings.WindowItems, ns.settings, "buttons", "More for the buttons")
        for _, it in ipairs(okW and rows or {}) do
            if it.text == "Keep the buttons up after a fight while you heal" then found = it end
        end
        t:ok(found ~= nil and found.checked, "the tick is on a button's right-click, on by default")
        if found then
            pcall(found.func, found)
            AF.FightEnded(clock)
            t:ok(not AF.On() and not PV.AfterFight(), "a click turns it off: nothing kept up")
            pcall(found.func, found)
            t:ok(AF.On(), "a second click turns it back on")
        end
        t:ok(AF.Line():find("after a fight", 1, true) ~= nil, "the diagnostics line")
    end)
    AF.untilT, AF.castFrom, AF.Now = saved.untilT, saved.castFrom, saved.now
    ns.db.buttonsAfterFight = saved.on
    if PV.active and not saved.active then PV._Finish() end
    t:ok(ok, "ran: " .. tostring(err))
end)
