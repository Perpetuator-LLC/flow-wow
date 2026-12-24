-- Self-tests for 26.52.25, from what a druid of 36 reported on 24 Dec on 26.52.21:
--   "button 2 shows a faded Thorns, its only job is Fight"          -> BB.NextOf, BS.AlwaysOf, BS.Words
--   "I pressed Alt + F for Mark of the Wild and it ate my fish"     -> EmptyPress.lua, X.Attrs, BP.Allocate, BI.Moving
--   "which press ate it?" (nothing Flow had kept could say)         -> Au.KeepPress, Au.PressLine, Au.PressFaults
-- Same harness as Modules/Tests.lua. The game's own reader of a button's attributes is asked, never stood in for, and
-- no secure button is clicked: a press is read, the way the game would, from what the button holds.

local _, ns = ...
local with = ns.tests.With

local MOTW, THORNS = "Mark of the Wild", "Thorns"
local FISH = "item:6290"

-- What the game would use for a press of a button: type, what, unit. mod: "alt-" ("" for none); suffix: "1" (the left
-- mouse button, which a key clicks as) or "-name" for a click of its own name.
local function reads(btn, mod, suffix)
    local get = SecureButton_GetModifiedAttribute
    local name = (suffix == "1" and "LeftButton") or (suffix == "2" and "RightButton") or suffix:sub(2)
    local ty = get(btn, "type", name, mod, suffix)
    return ty, (ty == "spell" or ty == "item") and get(btn, ty, name, mod, suffix) or nil, get(btn, "unit", name, mod, suffix)
end

-------------------------------------------------------------------------------
-- Button 2 and your next buff
-------------------------------------------------------------------------------

ns:Register("test", "button 2: your next buff keeps it up only while Buffs is its job, and one answer says whether it stays", function(t)
    local BB, BS = ns.buffButton, ns.buttonsStay
    t:ok(not BB.NextOf(true, false), "ticked, no Buffs on button 2 (its job is Fight): it does nothing")
    t:ok(BB.NextOf(true, true), "ticked, with Buffs: the buff that runs out first, as before")
    t:ok(not BB.NextOf(nil, true) and not BB.NextOf(false, true), "not ticked: no")
    t:eq(BB.IdleWhat({ fill = false, always = BB.NextOf(true, false) }), "hide", "Fight only, set to hide: it hides (it showed a faded Thorns)")
    t:eq(BB.IdleWhat({ fill = true, always = BB.NextOf(true, false), key = { spell = "Wrath" } }), "key", "Fight only, set to always show: its own key's spell, not a buff")
    t:eq(BB.IdleWhat({ fill = false, always = BB.NextOf(true, true) }), "next", "Buffs on it: your next buff, faded")
    t:ok(BS.AlwaysOf(2, nil, nil, true) and not BS.AlwaysOf(2, nil, nil, false), "the menu's answer counts it")
    t:ok(not BS.AlwaysOf(3, nil, nil, true), "it's button 2's only")
    if InCombatLockdown() then return end
    ns.db.buffButton = ns.db.buffButton or {}
    local d = ns.db.buffButton
    local keepFill, keepNext = d.fillKey, d.always
    local ok, err = pcall(function()
        d.fillKey, d.always = nil, true
        with(BB, "JobHere", function() return false end, function()
            t:ok(not BB.NextBuff() and not BS.Always(2), "no Buffs: the menu says Hide, and that's so")
            t:ok(BS.Words(2):find("Buffs isn't its job", 1, true) ~= nil, "the diagnostics say the tick does nothing: " .. BS.Words(2))
            t:eq(d.always, true, "your tick is kept for when it has Buffs again")
        end)
        with(BB, "JobHere", function(job) return job == "buffs" end, function()
            t:ok(BB.NextBuff() and BS.Always(2), "Buffs on it: the menu says Always show, and it stays")
            t:ok(BS.Words(2):find("your next buff", 1, true) ~= nil, "in words: " .. BS.Words(2))
            BS.SetAlways(2, false)
            t:ok(not BS.Always(2) and d.always == nil and d.fillKey == nil, "picking Hide on the menu hides it: both ticks go")
        end)
    end)
    d.fillKey, d.always = keepFill, keepNext
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: \"Self button always shows my next buff\" and \"Button 2 always shows\" agree", function(t)
    if InCombatLockdown() then return end
    local BB, BS = ns.buffButton, ns.buttonsStay
    local tick, key
    for _, def in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(def) == "table" and def.label == "Self button always shows my next buff" then tick = def end
        if type(def) == "table" and def.label == "Button 2 always shows" then key = def end
    end
    t:ok(tick ~= nil and key ~= nil, "both ticks are in Flow Settings")
    if not (tick and key) then return end
    ns.db.buffButton = ns.db.buffButton or {}
    local d = ns.db.buffButton
    local keepFill, keepNext = d.fillKey, d.always
    local ok, err = pcall(function()
        d.fillKey, d.always = nil, nil
        with(BB, "JobHere", function() return true end, function()
            t:ok(pcall(tick.set, true), "ticking it works")
            t:ok(tick.get() and key.get() and BS.Always(2), "with Buffs: button 2 stays up, everywhere it's said")
            t:ok(pcall(key.set, false), "unticking \"Button 2 always shows\" works")
            t:ok(not tick.get() and not key.get() and not BS.Always(2), "and it hides, everywhere it's said")
        end)
        with(BB, "JobHere", function() return false end, function()
            pcall(tick.set, true)
            t:ok(tick.get() and not key.get() and not BS.Always(2), "without Buffs: ticked, and button 2 still hides")
        end)
    end)
    d.fillKey, d.always = keepFill, keepNext
    if not ok then error(err, 0) end
end)

-------------------------------------------------------------------------------
-- An empty press does nothing
-------------------------------------------------------------------------------

ns:Register("test", "buttons: an empty press does nothing, for a key and for the mouse (the game's own reader)", function(t)
    local EP, X = ns.emptyPress, ns.extraButtons
    t:eq(EP.PrefixOf("F"), "", "F: no modifier"); t:eq(EP.PrefixOf("CTRL-SHIFT-F"), "ctrl-shift-", "Ctrl + Shift + F: both, as the game spells them")
    t:eq(EP.PrefixOf("ALT--"), "alt-", "Alt + the minus key"); t:eq(EP.PrefixOf("-"), "", "the minus key alone")
    t:eq(EP.ClickFor("F"), "LeftButton", "a plain key clicks as the left button"); t:eq(EP.ClickFor("SHIFT-F"), EP.KEY, "one with a modifier under its own name")
    if type(SecureButton_GetModifiedAttribute) ~= "function" then t:ok(true, "(the game's reader isn't there to ask)") return end
    local seen = EP.Look()
    t:ok(seen ~= nil, "the game can be asked: " .. tostring(EP.failed))
    t:ok(seen and seen.off, "the empty press stops the fall to the key's own (" .. EP.Line() .. ")")
    -- A button of the test's own (it isn't a secure one: nothing can cast from it), set as button 4 was: the fish on
    -- the key, Mark of the Wild on Alt, nothing on Shift, Ctrl and Ctrl + Shift.
    local f = CreateFrame("Button")
    f:Hide()
    for n, v in pairs(EP.Rest()) do f:SetAttribute(n, v or nil) end
    f:SetAttribute("*type2", "macro"); f:SetAttribute("*macrotext2", "")
    local function set(list)
        for n, v in pairs(X.Attrs(list, function(s) return s.unit end)) do f:SetAttribute(n, v or nil) end
    end
    set({ { item = FISH }, nil, nil, { spell = MOTW, unit = "player" } })
    local ty, what = reads(f, "", "1")
    t:ok(ty == "item" and what == FISH, "the key: the fish")
    local unit; ty, what, unit = reads(f, "alt-", "1")
    t:ok(ty == "spell" and what == MOTW and unit == "player", "Alt: Mark of the Wild on you")
    for _, mod in ipairs({ "shift-", "ctrl-", "ctrl-shift-", "alt-shift-", "alt-ctrl-", "alt-ctrl-shift-" }) do
        ty, what = reads(f, mod, "1")
        t:ok(EP.Empty(ty) and what == nil, mod .. " with nothing on it: nothing, not the fish (" .. tostring(ty) .. ")")
    end
    for _, mod in ipairs({ "", "shift-", "alt-" }) do t:ok(EP.Empty((reads(f, mod, "2"))), mod .. "right-click: nothing") end
    t:ok(EP.Empty((reads(f, "shift-", "3"))), "Shift and the middle button: nothing")
    ty, what = reads(f, "shift-", "-" .. EP.KEY)
    t:ok(ty == "item" and what == FISH, "Shift + F as the key itself: the key's own step")
    -- A press with no unit of its own doesn't take the key's.
    set({ { spell = MOTW, unit = "player" }, { spell = "Regrowth" } })
    ty, what, unit = reads(f, "shift-", "1")
    t:ok(ty == "spell" and what == "Regrowth", "Shift: Regrowth")
    if seen and seen.noUnit then t:eq(unit, nil, "on nobody in particular (your target, else you), not the key's \"player\"") end
    -- Emptied again: nothing left behind.
    set(nil)
    for _, mod in ipairs({ "", "shift-", "ctrl-", "alt-", "ctrl-shift-" }) do t:ok(EP.Empty((reads(f, mod, "1"))), (mod == "" and "the key" or mod) .. ": empty") end
end)

ns:Register("test", "buttons: button 2's presses hold their own, and nothing when empty", function(t)
    local K, EP = ns.careKeys, ns.emptyPress
    local a = K.SlotAttrs("careshift", nil)
    t:ok(a["*type-careshift"] == "macro" and a["*macrotext-careshift"] == "", "empty: a type that does nothing")
    a = K.SlotAttrs("carealt", "item", FISH, nil, "")
    t:ok(a["*type-carealt"] == "item" and a["*item-carealt"] == FISH and a["*unit-carealt"] == "", "an item with no unit: says so")
    a = K.SlotAttrs("carectrl", "spell", "Regrowth", "player")
    t:ok(a["*spell-carectrl"] == "Regrowth" and a["*unit-carectrl"] == "player", "a spell on you")
    t:ok(ns.pullRecord.ReadPress == nil or EP.Empty("macro"), "and the pull record reads an empty press as nothing")
end)

-- The real buttons, read and not clicked.
ns:Register("test", "click: no modifier on buttons 1 to 4 uses the key's own spell or item unless Flow put it there", function(t)
    if type(SecureButton_GetModifiedAttribute) ~= "function" then t:ok(true, "(the game's reader isn't there to ask)") return end
    local EP, n = ns.emptyPress, 0
    local own = {}
    for _, key in ipairs(ns.cast and ns.cast.Keys and ns.cast:Keys() or {}) do own[EP.PrefixOf(key)] = true end
    for b, name in ipairs({ "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }) do
        local btn = _G[name]
        if btn then
            for _, mod in ipairs(EP.PREFIXES) do
                local set = btn:GetAttribute(mod .. "type1")
                local ty, what = reads(btn, mod, "1")
                if not (b == 1 and own[mod]) and EP.Empty(set) then
                    n = n + 1
                    t:ok(EP.Empty(ty), string.format("button %d, %s and nothing on it: nothing (%s %s)", b, mod, tostring(ty), tostring(what)))
                end
            end
        end
    end
    t:ok(n > 0 or not _G.FlowBuffButton, "empty presses looked at: " .. n)
end)

-------------------------------------------------------------------------------
-- Whose press it is
-------------------------------------------------------------------------------

local function button4() return { { b = 4, kinds = { cure = true, buff = true, group = true, food = true, bandage = true, world = true } } } end
local function buff(spell, score, due, drops)
    return { step = { spell = spell, kind = "buff", unit = "player" }, kind = "buff", score = score, from = "buff",
        due = due or nil, now = due and "soft" or nil, drops = drops or nil }
end
local function cure(spell, score) return { step = { spell = spell, kind = "dispel", unit = "player" }, kind = "cure", score = score, from = "cure" } end
local function fish(from, score) return { step = { item = FISH, still = true, label = "Eat: Brilliant Smallfish" }, kind = from == "rest" and "food" or "buff", score = score or 65, due = true, from = from or "buffitem", now = true } end
local function where(plan, id)
    local out = {}
    for _, slot in ipairs(ns.buttonPlan.SLOTS) do
        if ns.buttonPlan.Id(plan[4] and plan[4][slot]) == id then out[#out + 1] = slot end
    end
    return table.concat(out, ",")
end
local function learned()
    return { ["spell:" .. THORNS] = { b = 4, slot = "shift", kind = "buff" }, ["spell:Remove Curse"] = { b = 4, slot = "ctrl", kind = "cure" },
        ["spell:" .. MOTW] = { b = 4, slot = "alt", kind = "buff" }, ["spell:Abolish Poison"] = { b = 4, slot = "more", kind = "cure" } }
end

ns:Register("test", "buttons: a buff on the key keeps its own press too, and food never takes a buff's, a cure's or a res's", function(t)
    local BP = ns.buttonPlan
    local cures = { cure("Remove Curse", 59), cure("Abolish Poison", 58) }
    local function plan(list, homes, buttons)
        local c = { cures[1], cures[2] }
        for _, x in ipairs(list) do c[#c + 1] = x end
        return BP.Allocate(c, buttons or button4(), {}, homes)
    end
    -- Mark of the Wild is off: on the key, and still on Alt.
    local p = plan({ buff(MOTW, 75, true), buff(THORNS, 74.9) }, learned())
    t:eq(where(p, "spell:" .. MOTW), "key,alt", "Mark of the Wild off: on the key and still on Alt")
    t:eq(where(p, "spell:" .. THORNS), "shift", "Thorns on Shift")
    -- The same moment with the fish wanted too.
    p = plan({ buff(MOTW, 75, true), buff(THORNS, 74.9), fish() }, learned())
    t:eq(where(p, "spell:" .. MOTW), "key,alt", "with a fish to eat as well: Alt is still Mark of the Wild")
    t:eq(where(p, "item:6290"), "", "the fish waits: every press is a spell's own")
    -- Both on, the fish wanted: the key, and no press.
    p = plan({ buff(MOTW, 75), buff(THORNS, 74.9), fish() }, learned())
    t:eq(where(p, "item:6290"), "key", "nothing due: the fish has the key")
    t:ok(where(p, "spell:" .. MOTW) == "alt" and where(p, "spell:" .. THORNS) == "shift", "and the buffs their presses")
    -- One of them can't be cast just now (it isn't offered): its press is still its own.
    local _, waits
    p, _, waits = plan({ buff(THORNS, 74.9, true), fish() }, learned())
    t:eq(where(p, "item:6290"), "", "Mark of the Wild not offered: the fish doesn't move into Alt")
    t:ok(waits["item:6290"] ~= nil, "and the diagnostics say why it waits: " .. tostring(waits["item:6290"]))
    -- After a /reload no press is learned yet.
    local homes = {}
    p = plan({ buff(MOTW, 75, true), buff(THORNS, 74.9), fish() }, homes)
    local first = where(p, "spell:" .. MOTW)
    t:ok(first:find("^key,") ~= nil, "after a /reload: Mark of the Wild on the key and on a press of its own (" .. first .. ")")
    p = plan({ buff(MOTW, 75), buff(THORNS, 74.9), fish() }, homes)
    t:eq("key," .. where(p, "spell:" .. MOTW), first, "and that press stays its own once it's cast")
    -- A press nobody calls home is there for it.
    local h = learned(); h["spell:Abolish Poison"] = nil
    p = BP.Allocate({ cures[1], buff(MOTW, 75, true), buff(THORNS, 74.9), fish() }, button4(), {}, h)
    t:eq(where(p, "item:6290"), "more", "a free press: the fish takes it")
    -- Another class: a paladin's blessing and cleanse, the same rule.
    p = BP.Allocate({ buff("Blessing of Might", 75, true), cure("Cleanse", 59), fish() }, button4(), {},
        { ["spell:Blessing of Might"] = { b = 4, slot = "alt", kind = "buff" }, ["spell:Cleanse"] = { b = 4, slot = "shift", kind = "cure" } })
    t:ok(where(p, "spell:Blessing of Might") == "key,alt" and where(p, "spell:Cleanse") == "shift", "a paladin's: the same")
end)

ns:Register("test", "buttons: food doesn't come under your finger just after a press, nor ahead of a buff your form holds back", function(t)
    local BP = ns.buttonPlan
    t:ok(not BP.HoldAt(nil, 100), "never pressed: no wait")
    t:ok(BP.HoldAt(99, 100) and not BP.HoldAt(97, 100), "a second after a press: wait; three: no")
    local function plan(hold, had, list, homes)
        local b = button4(); b[1].hold, b[1].had = hold, had
        return BP.Allocate(list, b, {}, homes or learned())
    end
    local on = { buff(MOTW, 75), buff(THORNS, 74.9), cure("Remove Curse", 59), cure("Abolish Poison", 58), fish() }
    local p, _, waits = plan(true, {}, on)
    t:eq(where(p, "item:6290"), "", "just pressed: the fish waits")
    t:eq(waits["item:6290"], BP.JUST_PRESSED, "and says why")
    t:eq(where(plan(false, {}, on), "item:6290"), "key", "two seconds on: it has the key")
    t:eq(where(plan(true, { ["item:6290"] = true }, on), "item:6290"), "key", "already there when you pressed: it stays")
    local food = { on[1], on[2], on[3], on[4], fish("rest", 88) }
    t:eq(where(plan(true, {}, food), "item:6290"), "", "food after a fight waits the same way")
    -- Travel Form: Mark of the Wild is off, and casting it would take you out.
    local travel = { buff(MOTW, 75, true, true), buff(THORNS, 74.9, nil, true), cure("Remove Curse", 59), cure("Abolish Poison", 58), fish() }
    p = plan(false, {}, travel)
    t:eq(where(p, "item:6290"), "", "a buff your form holds back is missing: the fish doesn't get the key for that")
    t:ok(where(p, "spell:" .. MOTW):find("alt", 1, true) ~= nil, "Alt is Mark of the Wild")
    local rest = { travel[1], travel[2], travel[3], travel[4], fish("rest", 88) }
    t:eq(where(plan(false, {}, rest), "item:6290"), "key", "food after a fight comes before buffs, in a form as out of one")
end)

-------------------------------------------------------------------------------
-- Food while you move
-------------------------------------------------------------------------------

ns:Register("test", "rest: food, a drink, a bandage and the campfire aren't offered while you move, and come back once you stand", function(t)
    local BI, E, R = ns.buffItems, ns.rotation, ns.restWhy
    local moving, at = BI.MovingAt(7, nil, 100)
    t:ok(moving and at == 100, "running: moving, at once")
    moving, at = BI.MovingAt(0, at, 100.4)
    t:ok(moving and at == 100, "stopped a moment ago: not yet (a step or two between mobs doesn't make the key flicker)")
    moving, at = BI.MovingAt(0, at, 101.1)
    t:ok(not moving and at == nil, "a second still: offered again")
    t:ok(not BI.MovingAt(nil, 100, 100.1), "the game hides your speed: as before, offered")
    local meal, stone = { item = FISH, still = true }, { item = "item:2862" }
    with(BI, "Moving", function() return true end, function()
        t:ok(BI.Offer(meal) == nil and BI.Offer(stone) == stone and BI.Offer(nil) == nil, "moving: not a meal; a sharpening stone, yes")
    end)
    with(BI, "Moving", function() return false end, function() t:ok(BI.Offer(meal) == meal, "standing: the meal") end)
    -- The recovery order: what you'd do first keeps its place, so a heal after it doesn't jump in.
    local r = ns.db.rotation
    local keep = { r.recoverOrder, r.recoverBandage, r.recoverHeal, r.recoverSmart, r.recoverCannibalize, E.hurt, r.recoverFood }
    local ok, err = pcall(function()
        r.recoverOrder, r.recoverBandage, r.recoverHeal, r.recoverSmart, r.recoverCannibalize = "bandage,heal,food", nil, nil, false, false
        r.recoverFood = false
        E.hurt = E.HURT.outBig
        local ctx = { inCombat = false, maxHp = 0, hp = 0, hpPct = 1, lowHealth = true }
        local band = { type = "item", item = "item:3530", kind = "heal", bandage = true, still = true }
        with(E, "RecoverBusy", function() return false end, function() with(E, "HealthFine", function() return false end, function()
        with(E, "Mounted", function() return false end, function() with(E, "EarlyHeal", function() return { spell = "Regrowth", kind = "heal" } end, function()
        with(BI, "BandageStep", function() return band end, function()
            with(BI, "Moving", function() return false end, function() t:ok(E:Recover(ctx, {}, "all") == band, "standing: the bandage you put first") end)
            with(BI, "Moving", function() return true end, function()
                t:eq(E:Recover(ctx, {}, "all"), nil, "moving: nothing to press, and no heal in its place")
                local all = {}
                E:Recover(ctx, {}, "all", all)
                for _, s in ipairs(all) do t:ok(s ~= band, "nor in the list of everything you could do") end
            end)
        end) end) end) end) end)
    end)
    r.recoverOrder, r.recoverBandage, r.recoverHeal, r.recoverSmart, r.recoverCannibalize, E.hurt = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6]
    r.recoverFood = keep[7]
    if not ok then error(err, 0) end
    -- The check after a fight says so, and it's no fault.
    local code, why = R.FoodWhy({ hurt = 30, start = 5, big = 15, quite = true, food = "Eat: Brie", moving = true })
    t:eq(code, "moving", "after a fight, running: " .. tostring(why))
    t:ok(not R.Fault(code, { rest = { 4 } }), "not a problem of Flow's")
    t:ok(not R.Fault("offered", { rest = { 4 }, waits = ns.buttonPlan.JUST_PRESSED }), "nor is waiting two seconds after a press")
    t:ok(R.Fault("offered", { rest = { 4 } }), "offered and on no button: still one")
end)

-------------------------------------------------------------------------------
-- The record of presses
-------------------------------------------------------------------------------

ns:Register("test", "buttons: each press of buttons 2 to 4 is written down whole, the last 40", function(t)
    local Au, EP = ns.audit, ns.emptyPress
    local steps, key = { [2] = "shift step", [4] = "alt step" }, "key step"
    t:eq(Au.StepFor("LeftButton", nil, steps, key), key, "no modifier: the key's")
    t:eq(Au.StepFor("LeftButton", "alt", steps, key), "alt step", "Alt: Alt's")
    t:eq(Au.StepFor("LeftButton", "ctrl", steps, key), nil, "Ctrl with nothing on it: empty, not the key's")
    t:eq(Au.StepFor(EP.KEY, "shift", steps, key), key, "Shift + F as the key: the key's")
    t:eq(Au.PressName(EP.KEY .. "+shift"), "key", "and it's called the key"); t:eq(Au.PressName("icon:alt"), "small icon Alt", "a click on a small icon")
    t:eq(Au.Judge({ empty = true }, "Claw"), "nothing", "an empty press: a cast that follows is another key's")
    local line = Au.PressLine({ at = "07:56:12", b = 4, press = "LeftButton+alt", icon = MOTW, type = "spell", set = MOTW, unit = "player", speed = 9.8, form = "Travel Form", sent = MOTW })
    for _, word in ipairs({ "07:56:12", "button 4 Alt", "icon " .. MOTW, "spell " .. MOTW .. " on player", "moving (9.8 yd/s)", "Travel Form", "sent " .. MOTW }) do
        t:ok(line:find(word, 1, true) ~= nil, "the line says \"" .. word .. "\": " .. line)
    end
    line = Au.PressLine({ at = "1", b = 3, press = "LeftButton+ctrl", type = EP.OFF, speed = 0 })
    t:ok(line:find("icon empty; set to nothing; standing still; no form; sent nothing", 1, true) ~= nil, "an empty press: " .. line)
    -- What goes in Flow's problems list.
    local bad = { mod = true, type = "item", set = FISH, keyItem = FISH, icon = MOTW }
    t:eq(#Au.PressFaults(bad), 1, "Alt used the key's own fish: a problem")
    bad.icon = FISH
    t:eq(#Au.PressFaults(bad), 0, "Alt's own item, the same as the key's: not one")
    t:eq(#Au.PressFaults({ type = "item", set = FISH, keyItem = FISH, icon = FISH }), 0, "the key itself: not one")
    local ran = { type = "item", set = FISH, icon = FISH, still = true, speed = 7 }
    t:eq(#Au.PressFaults(ran, "ok"), 1, "food used on the run: a problem")
    t:eq(#Au.PressFaults(ran, "nothing"), 0, "refused: not one")
    ran.speed = 0; t:eq(#Au.PressFaults(ran, "ok"), 0, "standing still: not one")
    ran.speed = nil; t:eq(#Au.PressFaults(ran, "ok"), 0, "speed hidden: not one")
    local list, noted = {}, 0
    with(ns.problems, "Note", function() noted = noted + 1 end, function()
        for i = 1, Au.PRESS_KEEP + 5 do Au.KeepPress({ b = 4, press = "LeftButton", n = i }, list) end
        t:ok(#list == Au.PRESS_KEEP and list[1].n == 6, "the last " .. Au.PRESS_KEEP .. " kept, the oldest dropped")
        t:eq(noted, 0, "nothing wrong with those")
        bad.icon = MOTW; Au.KeepPress(bad, list)
        t:eq(noted, 1, "the wrong one is noted")
    end)
end)

ns:Register("test", "click: a press of buttons 2 to 4 is recorded, and the diagnostics have their own part for it", function(t)
    local Au = ns.audit
    local lines = Au.PressLines()
    t:ok(lines[1]:find("presses of buttons 2 to 4", 1, true) ~= nil and lines[2]:find("empty presses", 1, true) ~= nil, "its heading, and what this client does with an empty press")
    t:ok(pcall(Au._HookAll), "listening to the buttons and their small icons works")
    if InCombatLockdown() or Au._Other() then return end
    -- Flow's own handler, run as the game runs it after a click: the secure button itself isn't clicked.
    local d = ns.db.audit
    local keep = { shots = d.shots, disagreed = d.disagreed, n = #d.list }
    for name, b in pairs(Au.OTHERS) do
        local btn = _G[name]
        if btn then
            local was = {}
            for i, r in ipairs(Au.presses) do was[i] = r end
            d.shots = false
            local ok, err = pcall(with, ns.problems, "Note", function() end, function() Au._OnClick(btn, "LeftButton") end)
            local r = Au.presses[#Au.presses]
            t:ok(ok and r ~= nil and r ~= was[#was] and r.b == b, "button " .. b .. ": written down: " .. tostring(ok and r and Au.PressLine(r) or err))
            Au._ForgetOther()
            wipe(Au.presses)
            for i, x in ipairs(was) do Au.presses[i] = x end
            while #d.list > keep.n do table.remove(d.list) end
        end
    end
    d.shots, d.disagreed = keep.shots, keep.disagreed
end)
