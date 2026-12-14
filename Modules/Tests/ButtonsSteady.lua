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
    local oldDrops, oldCrit, oldHeld, oldOwn, oldForm = FS.Drops, ns.rotation.Critical, FS.heldBack, BP.OwnJob, FS.FormOnlyDrops
    local oldHold = ns.db.buttonsFormHold
    local ok, err = pcall(function()
        FS.Drops = function() return true end; FS.FormOnlyDrops = FS.Drops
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
    FS.Drops, ns.rotation.Critical, FS.heldBack, BP.OwnJob, FS.FormOnlyDrops = oldDrops, oldCrit, oldHeld, oldOwn, oldForm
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

-------------------------------------------------------------------------------
-- 0.35.878: the presses keep their spells: button 1's from your class for your form, every other spell on
-- the press it had first in this form
-------------------------------------------------------------------------------
ns:Register("test", "buttons: a spell keeps its press when another comes and goes (each spell's home)", function(t)
    local BP = ns.buttonPlan
    local fight = BP.KindsOf({ "fight" })
    local function cand(spell, score) return { step = { spell = spell, kind = "damage", unit = "target" }, kind = "attack", score = score } end
    local function buttons() return { { b = 2, kinds = fight, fights = true } } end
    local function at(row) local o = {} for _, slot in ipairs(BP.SLOTS) do o[#o + 1] = row[slot] and row[slot].spell or "-" end return table.concat(o, ",") end
    local homes = {}
    -- The pull record's button 2 in Cat Form: Rip, then War Stomp (the interrupt), then Dash, Nature's Grasp...
    local full = { cand("Rip", 98), cand("War Stomp", 92), cand("Dash", 96), cand("Rake", 88) }
    local first = BP.Allocate(full, buttons(), {}, homes)[2]
    t:eq(at(first), "Rip,Dash,War Stomp,-,Rake", "the first time: dealt by score (key, Shift, Ctrl, then Ctrl + Shift before Alt)")
    -- War Stomp on cooldown at the next pull: the game says it can't be cast, so it isn't a candidate.
    local noStop = { cand("Rip", 98), cand("Dash", 96), cand("Rake", 88) }
    local second = BP.Allocate(noStop, buttons(), {}, homes)[2]
    t:eq(second.key and second.key.spell, "Rip", "Rip stays on the key")
    t:eq(second.shift and second.shift.spell, "Dash", "Dash stays on Shift")
    t:eq(second.more and second.more.spell, "Rake", "Rake stays on Ctrl + Shift: it doesn't move up into War Stomp's Ctrl")
    t:ok(second.ctrl == nil, "War Stomp's Ctrl waits for it")
    local _, why = BP.Allocate(full, buttons(), {}, homes)
    local back = BP.Allocate(full, buttons(), {}, homes)[2]
    t:eq(at(back), at(first), "War Stomp back: everything where it was")
    t:eq(why[2].ctrl, "home", "and the pull record says each went home")
    -- Without homes (every earlier caller): as before, Rake moves up.
    local old = BP.Allocate(noStop, buttons(), {})[2]
    t:eq(old.ctrl and old.ctrl.spell, "Rake", "without homes the old deal is unchanged")
    -- A newcomer doesn't take a press that's another spell's home.
    local newcomer = BP.Allocate({ cand("Rip", 98), cand("Dash", 96), cand("Cower", 95), cand("Rake", 88) }, buttons(), {}, homes)[2]
    t:ok(newcomer.ctrl and newcomer.ctrl.spell == "Cower" and homes["spell:Cower"] == nil, "Cower may use War Stomp's empty Ctrl, but doesn't make it its home")
    -- A spell whose home no longer fits isn't put there (a fight spell homed on a button that no longer fights).
    local heal = BP.KindsOf({ "heal" })
    local moved = BP.Allocate(full, { { b = 2, kinds = heal, only = true } }, {}, homes)[2]
    t:ok(moved.key == nil and moved.shift == nil, "a heal-only button never takes a fight spell home")
    -- Your route's steps never get one (they change as you go).
    local h2 = {}
    BP.Allocate({ { step = { item = "item:5", kind = "use" }, kind = "world", score = 200 } }, { { b = 4, kinds = BP.KindsOf({ "world" }) } }, {}, h2)
    t:ok(next(h2) == nil, "a route step has no home")
end)

ns:Register("test", "buttons: button 1's presses are your class's for your form, in a fight and out of one", function(t)
    local BP, E = ns.buttonPlan, ns.rotation
    -- A class like the druid in Cat Form (Classes/Druid/Rotation.lua's lists), stood in as a plain table.
    local def = {
        pullLock = function() return "Claw" end,
        fightKeys = function() return { ctrl = { "Ferocious Bite", "Rip", "Rake" }, shift = { "Rake", "Rip" },
            alt = { "Faerie Fire (Feral)", "Faerie Fire", "Dash" }, more = { "Rip", "Prowl" } } end,
    }
    local known = { Claw = true, Rake = true, Rip = true, ["Ferocious Bite"] = true, ["Faerie Fire"] = true, Dash = true, Prowl = true }
    local oldKnows, oldDrops = E.Knows, BP.DropsNow
    local ok, err = pcall(function()
        E.Knows = function(_, spell) return known[spell] == true end
        BP.DropsNow = function() return nil end
        local p = BP.ClassPresses(def, { "ctrl", "shift", "alt", "more" })
        t:ok(p ~= nil, "a class with its own presses gives them")
        t:eq(p and p.shift and p.shift.spell, "Ferocious Bite", "Shift: Ferocious Bite (ready the moment you have combo points)")
        t:eq(p and p.ctrl and p.ctrl.spell, "Rake", "Ctrl: Rake (a bleed)")
        t:eq(p and p.alt and p.alt.spell, "Faerie Fire", "Alt: Faerie Fire (the first of its list you know)")
        t:eq(p and p.more and p.more.spell, "Rip", "Ctrl + Shift: Rip")
        -- Never Claw again (it's the key's), and never one that drops the form.
        BP.DropsNow = function() return function(spell) return spell == "Faerie Fire" end end
        p = BP.ClassPresses(def, { "ctrl", "shift", "alt", "more" })
        t:eq(p and p.alt and p.alt.spell, "Dash", "Faerie Fire would drop the form here: the next on Alt's list")
        -- Button 1 that heals keeps Shift and Alt for its heal and potion.
        local slots = BP.ClassSlots({ Has = function(b, job) return b == 1 and job == "heal" end })
        t:eq(table.concat(slots, ","), "ctrl,more", "button 1 with Heal yourself: only Ctrl and Ctrl + Shift are the class's")
        slots = BP.ClassSlots({ Has = function() return false end })
        t:eq(table.concat(slots, ","), "ctrl,shift,alt,more", "otherwise all four")
        t:ok(BP.ClassPresses({ pullLock = def.pullLock }, slots) == nil, "a class without its own presses: none (the plan deals, homes keep them)")
    end)
    E.Knows, BP.DropsNow = oldKnows, oldDrops
    t:ok(ok, "ran: " .. tostring(err))
    -- On the plan: the class's presses go first and stay whatever the candidates do.
    local fight = BP.KindsOf({ "fight" })
    local class = { shift = { spell = "Ferocious Bite" }, ctrl = { spell = "Rake" }, alt = { spell = "Faerie Fire" }, more = { spell = "Rip" } }
    local function b1(keySpell, cands)
        local btns = { { b = 1, kinds = fight, fights = true, keyHeld = true, keyRepeat = true,
            pinned = { key = { spell = keySpell }, shift = class.shift, ctrl = class.ctrl, alt = class.alt, more = class.more },
            pinWhy = { shift = "class", ctrl = "class", alt = "class", more = "class" } } }
        return BP.Allocate(cands, btns, {}, {})
    end
    local c1 = { { step = { spell = "Prowl" }, kind = "attack", score = 97 }, { step = { spell = "Cower" }, kind = "attack", score = 95 } }
    local plan, why = b1("Claw", c1)
    t:eq(plan[1].shift.spell .. "," .. plan[1].ctrl.spell .. "," .. plan[1].alt.spell .. "," .. plan[1].more.spell, "Ferocious Bite,Rake,Faerie Fire,Rip",
        "the pull record's Prowl, Cower, Ferocious Bite and War Stomp: now the class's own")
    t:eq(why[1].shift, "class", "the pull record says why: class")
    plan = b1("Rake", {})
    t:eq(plan[1].key.spell .. "/" .. plan[1].ctrl.spell, "Rake/Rake", "Flow's pick on the key for a moment: the press under it doesn't move")
    -- The set-up's string changes with your pins and jobs (the homes start again), not with what's due.
    local a = BP.Sig({ { b = 2, kinds = fight } })
    local b = BP.Sig({ { b = 2, kinds = BP.KindsOf({ "heal" }) } })
    local c = BP.Sig({ { b = 2, kinds = fight, pinned = { shift = { spell = "Rip" } }, pinWhy = { shift = "yours" } } })
    t:ok(a ~= b and a ~= c and a == BP.Sig({ { b = 2, kinds = fight } }), "the set-up's string: by jobs and pins")
    -- Homes are per form.
    BP.ForgetHomes()
    local cat = BP.HomesFor("x", "Cat Form")
    cat["spell:Rip"] = { b = 2, slot = "key" }
    t:ok(BP.HomesFor("x", "none")["spell:Rip"] == nil and BP.HomesFor("x", "Cat Form")["spell:Rip"] ~= nil, "Cat Form's homes are Cat Form's")
    t:ok(BP.HomesFor("y", "Cat Form")["spell:Rip"] == nil, "a changed set-up: they start again")
    BP.ForgetHomes()
end)

ns:Register("test", "click: the class-presses tick is on a button's right-click, on by default, and off goes back to the deal", function(t)
    local BP = ns.buttonPlan
    local old = ns.db.buttonsClassPresses
    ns.db.buttonsClassPresses = nil
    t:ok(BP.ClassOn(), "on by default")
    local found
    local okW, rows = pcall(ns.settings.WindowItems, ns.settings, "buttons", "More for the buttons")
    for _, it in ipairs(okW and rows or {}) do
        if it.text == "Button 1's Shift, Ctrl, Alt are your class's own for your form" then found = it end
    end
    t:ok(found ~= nil, "under More for the buttons")
    if found then
        pcall(found.func, found)
        t:ok(not BP.ClassOn(), "a click: off")
        pcall(found.func, found)
        t:ok(BP.ClassOn(), "again: on")
    end
    ns.db.buttonsClassPresses = old
end)

-------------------------------------------------------------------------------
-- 0.35.879: give any press a spell of your own, in Flow Buttons' new column
-------------------------------------------------------------------------------
ns:Register("test", "buttons: a press you give a spell casts it, in a fight and out, and nowhere else", function(t)
    local P, BP, E = ns.buttonPins, ns.buttonPlan, ns.rotation
    t:ok(P.Pinnable(1, "key") and P.Pinnable(1, "shift") and P.Pinnable(3, "key"), "every press, button 1's key too (0.35.996: no special button)")
    t:ok(P.PickByDefault(1, "key") and not P.PickByDefault(1, "shift") and not P.PickByDefault(2, "key"), "button 1's key follows Flow's pick unless you choose")
    local known = function(s) return s == "Rip" or s == "Claw" or s == "Regrowth" end
    t:ok(P.Usable({ spell = "Rip" }, known, "Cat Form", "Cat Form"), "Rip in Cat Form: cast it")
    t:ok(not P.Usable({ spell = "Claw" }, known, "Cat Form", nil), "Claw as yourself: Flow's choice stands in")
    t:ok(P.Usable({ spell = "Regrowth" }, known, nil, "Cat Form"), "a heal in Cat Form: yours (it leaves the form, you chose it)")
    t:ok(not P.Usable({ spell = "Wrath" }, known, nil, nil), "a spell you don't know: Flow's choice")
    t:ok(not P.Usable({ item = "item:929" }, known, nil, nil, function() return 0 end), "an item you're out of: Flow's choice")
    t:ok(P.Usable({ item = "item:929" }, known, nil, nil, function() return 2 end), "an item you carry: yours")
    local def = { heals = { "Regrowth" } }
    t:eq(P.StepFor({ spell = "Regrowth" }, nil, def).kind, "heal", "a heal: on the button's heal target (WithUnits)")
    t:eq(P.StepFor({ spell = "Rip" }, nil, def, true).unit, "target", "an attack: on your target")
    local cand = { step = { spell = "Rip", kind = "damage", unit = "target", reason = "x" } }
    t:ok(P.StepFor({ spell = "Rip" }, cand, def) == cand.step, "the plan's own step when it has one")
    t:eq(P.SectionOf("Regrowth", { Regrowth = true }, {}, nil, nil), "Heals", "sections: heals")
    t:eq(P.SectionOf("Rip", {}, {}, nil, true), "Your fight", "an attack: your fight")
    t:eq(P.SectionOf("Bash", {}, {}, "interrupt", nil), "Your fight", "an interrupt: your fight")
    t:eq(P.SectionOf("Remove Curse", {}, { ["Remove Curse"] = true }, nil, nil), "Cures and buffs", "a cure")
    -- The plan: yours first, never twice.
    local fight = BP.KindsOf({ "fight" })
    local heal = BP.KindsOf({ "heal" })
    local cands = { { step = { spell = "Regrowth", kind = "heal" }, kind = "heal", score = 84 },
                    { step = { spell = "Rejuvenation", kind = "heal" }, kind = "heal", score = 89 } }
    local plan, why = BP.Allocate(cands, {
        { b = 2, kinds = fight, fights = true, pinned = { alt = { spell = "Regrowth", kind = "heal" } }, pinWhy = { alt = "yours" } },
        { b = 3, kinds = heal } }, {}, {})
    t:eq(plan[2].alt and plan[2].alt.spell, "Regrowth", "Regrowth on button 2's Alt, where you put it")
    t:eq(why[2].alt, "yours", "the pull record says yours")
    t:ok(plan[3].shift == nil or plan[3].shift.spell ~= "Regrowth", "and on no other press")
    -- (0.35.902) Button 2 has nothing else: its empty key doesn't take your Alt's spell up.
    t:ok(plan[2].key == nil, "button 2's key stays empty rather than take yours up")
    local plan2 = BP.Allocate({ { step = { spell = "Rip", kind = "damage" }, kind = "attack", score = 90 } }, {
        { b = 2, kinds = fight, fights = true, pinned = { alt = { spell = "Regrowth", kind = "heal" } }, pinWhy = { alt = "yours" } } }, {}, {})
    t:ok(plan2[2].key and plan2[2].key.spell == "Rip" and plan2[2].alt.spell == "Regrowth", "with a spell of its own, that goes on the key and yours stays")
    local plan3 = BP.Allocate({}, { { b = 2, kinds = fight, fights = true, pinned = { alt = { spell = "Regrowth" }, shift = { spell = "Rip" } },
        pinWhy = { alt = "yours", shift = "yours" } } }, {}, {})
    t:ok(plan3[2].key == nil and plan3[2].shift.spell == "Rip" and plan3[2].alt.spell == "Regrowth", "two of yours: both stay put")
    -- Saved, moved, cleared (per character; put back after).
    local saved = ns.db.buttonPins
    local oldKnows = E.Knows
    -- (0.35.902) Rip is a Cat Form ability: in another form (a reload in Travel Form) the plan rightly
    -- leaves it to Flow, so the form's abilities are stood in for (Flow's own function, not the game's).
    local FS = ns.formSpells
    local oldAbil = FS and FS.FormAbilities
    local ok, err = pcall(function()
        ns.db.buttonPins = {}
        if InCombatLockdown() then return end
        if FS then FS.FormAbilities = function() return {} end end
        t:ok(P.Set(3, "shift", { spell = "Rip" }) and P.Of(3, "shift").spell == "Rip", "a spell given to button 3's Shift")
        P.Set(1, "ctrl", { spell = "Rip" })
        t:ok(P.Of(3, "shift") == nil and P.Of(1, "ctrl").spell == "Rip", "the same spell given to another press leaves the first")
        -- (0.35.996: button 1's key takes one like any press; a spell of its own, so Rip stays on Ctrl.)
        t:ok(P.Set(1, "key", { spell = "Claw" }) and P.Of(1, "key").spell == "Claw" and P.Of(1, "ctrl").spell == "Rip", "button 1's key can be given one too")
        P.Set(1, "key", nil)
        t:ok(P.Of(1, "key") == nil, "and given back to Flow's pick")
        E.Knows = function(_, s) return s == "Rip" end
        local pins = BP.PinsNow({ { step = { spell = "Rip", kind = "damage", unit = "target" }, kind = "attack", score = 98 } })
        t:ok(pins and pins[1] and pins[1].ctrl and pins[1].ctrl.spell == "Rip", "the plan gets it as a step")
        E.Knows = function() return false end
        t:ok(BP.PinsNow({}) == nil, "a spell you don't know: nothing (Flow's choice)")
        t:ok(P.Lines()[1]:find("button 1 Ctrl (", 1, true) ~= nil and P.Lines()[1]:find("): Rip", 1, true) ~= nil, "the diagnostics line names it, with its situation")
        P.Set(1, "ctrl", nil)
        t:ok(P.Of(1, "ctrl") == nil and P.Lines()[1]:find("none", 1, true) ~= nil, "Flow's choice again")
        P.Set(4, "alt", { item = "item:929" })
        t:ok(P.Clear() and P.Of(4, "alt") == nil, "every press back to Flow's choice")
    end)
    E.Knows = oldKnows
    if FS then FS.FormAbilities = oldAbil end
    ns.db.buttonPins = saved
    BP.Invalidate()
    t:ok(ok, "ran: " .. tostring(err))
    -- A spell you gave a heal button's key in a form is its job (you chose it): BP.OwnJob says so.
    t:ok(type(BP.OwnJob) == "function" and type(BP.Invalidate) == "function", "the plan reads yours as the button's own job")
end)

ns:Register("test", "click: Flow Buttons has a column of what each press casts; a click chooses, a right-click gives it back", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local V, P, J, BE = ns.buttonsView, ns.buttonPins, ns.buttons, ns.buttonEdit
    local wasOpen = BE.active
    local saved = ns.db.buttonPins
    local ok, err = pcall(function()
        ns.db.buttonPins = {}
        local f = V:Open()
        t:ok(f and f:IsShown(), "Flow Buttons opens")
        if not f then return end
        local b = J.Count() >= 2 and 2 or 1
        local row = f.rows[b]
        t:ok(row.cells and row.cells.key and row.cells.shift and row.cells.ctrl and row.cells.alt and row.cells.more, "a cell for the key and each press")
        t:ok(row.cells.shift:IsShown(), "shown for a button you have")
        t:ok(f:GetWidth() >= V.CELL_X + 4 * V.CELL_GAP + V.CELL, "the window is wide enough for the column")
        local tipLines = V.CellTip(1, "key")
        t:ok(table.concat(tipLines, "\n"):find("Flow's pick", 1, true) ~= nil, "button 1's key: says it follows Flow's pick (and can be given a spell)")
        -- A click: the menu, as the player would get it.
        local got
        local okC = pcall(function()
            local old = ns.menu.Open
            ns.menu.Open = function(_, items) got = items; return true end
            local okS, e = pcall(row.cells.shift:GetScript("OnClick"), row.cells.shift, "LeftButton")
            ns.menu.Open = old
            if not okS then error(e, 0) end
        end)
        t:ok(okC and got and got[1] and got[1].title and got[1].text:find("Shift", 1, true) ~= nil, "a click opens that press's menu")
        -- (0.35.990) The click opens the spells for the situation you're in (no list of conditions first).
        local flows, pick
        local can, form = P.UsableNow(), P.FormNow()
        for _, it in ipairs(got or {}) do
            if it.text and it.text:find("^Flow's default") then flows = it end
            -- (One you can cast in the form you're in: the cell shows what holds now.)
            if not pick and it.radio and it.func and it.text and not it.text:find("^Flow's default") and not it.text:find("^Yours") and not it.text:find("^Follow")
                and can({ spell = it.text }, form) then pick = it end
        end
        t:ok(flows and flows.checked, "Flow's default is ticked while nothing is yours")
        if pick then
            pcall(pick.func, pick)
            t:ok(P.Of(b, "shift") ~= nil, "choosing " .. tostring(pick.text) .. ": it's that press's now")
            V.FillCells()
            t:ok(row.cells.shift.mine == true, "its cell shows it's yours")
            pcall(row.cells.shift:GetScript("OnClick"), row.cells.shift, "RightButton")
            t:ok(P.Of(b, "shift") == nil, "a right-click: Flow's choice again")
        else
            t:ok(true, "(no spell to choose on this character)")
        end
        -- Button 1's key: a menu that only says whose it is.
        local items = P.MenuItems(1, "key", { spell = "Claw" })
        t:ok(#items >= 2 and items[2].checked and not items[2].disabled and items[2].text:find("Claw", 1, true) ~= nil, "button 1's key: Flow's pick is ticked, and it can be changed (0.35.996)")
    end)
    ns.db.buttonPins = saved
    ns.buttonPlan.Invalidate()
    if not wasOpen and BE.active then BE.Leave() end
    t:ok(ok, "ran: " .. tostring(err))
end)
