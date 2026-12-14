-- Self-tests for 0.35.983: the fight's spells in priority order across the Fight buttons (FightOrder.lua),
-- the ring on the press to use next (FightMark.lua), sending the pet with button 1's key (PetSend.lua), and
-- the first-time set-up (ButtonsView.lua V.CHOICES / V.GuidePick / V.GuideDone). Same harness as
-- Modules/Tests.lua. Pure where they can be: each class's own list, never the character playing.
--   "it's putting all of my attack buttons on button 2"    -> FO.Order / FO.Deal / BP.Allocate's "order" pass
--   "button 1 Q is the highest priority ... then E ..."    -> FO.Cells: Q, E, Shift + Q, Shift + E ...
--   "I need to get my imp to where it starts attacking"    -> PS.Body / PS.CommandFor, opt-in, no blocked action
--   "only 1, 2, 3 (no 4) ... pressing Q cast nothing"      -> V.CHOICES, PV.Fresh, V.FirstKeyWords

local _, ns = ...

local function knowsAll() return nil end   -- (FO.Order: nil knows = every spell counts as known)
local TWO = { { b = 1, heals = false }, { b = 2, heals = false } }

-- The order for a class's registered list and form, dealt onto buttons. -> plan { [b] = { [slot] = spell } }, order
local function dealFor(class, form, buttons)
    local FO = ns.fightOrder
    local def = ns:Get("rotation", class)
    local order0 = FO.Order(def, { form = form, knows = knowsAll(), rare = ns.buttonPlan.UTILITY })
    local lock = FO.LockOf(def, nil, order0, { Knows = function() return true end })
    local order = FO.Order(def, { form = form, knows = knowsAll(), rare = ns.buttonPlan.UTILITY, lock = lock })
    return FO.Deal(order, buttons or TWO), order, lock
end

ns:Register("test", "fight order: two Fight buttons fill Q, E, Shift + Q, Shift + E, then Ctrl", function(t)
    local FO = ns.fightOrder
    local cells = FO.Cells(TWO)
    local want = { "1key", "2key", "1shift", "2shift", "1ctrl", "2ctrl", "1more", "2more", "1alt", "2alt" }
    for i, w in ipairs(want) do t:eq(cells[i] and (cells[i].b .. cells[i].slot), w, "press " .. i) end
    local plan = FO.Deal({ "A", "B", "C", "D", "E" }, TWO)
    t:ok(plan[1].key == "A" and plan[2].key == "B" and plan[1].shift == "C" and plan[2].shift == "D" and plan[1].ctrl == "E",
        "the order fills the easiest presses first, button by button")
    -- A button that also heals keeps Shift and Alt for its heal and your potion.
    local healing = FO.Cells({ { b = 1, heals = true } })
    for _, c in ipairs(healing) do t:ok(c.slot ~= "shift" and c.slot ~= "alt", "a healing button keeps " .. c.slot .. " out of the order") end
    local hole = FO.Deal({ false, "B", "C" }, TWO)
    t:ok(hole[1].key == nil and hole[2].key == "B", "no key spell (false): its place stays empty, the rest move on")
end)

ns:Register("test", "fight order: the warlock of 13 Dec (first rotation off) gets Corruption on Q, Immolate on E, Shadow Bolt on Shift + Q", function(t)
    local FO = ns.fightOrder
    local def = ns:Get("rotation", "WARLOCK")
    t:ok(def and def.untested and ns.rotation.InUse(def, false) == nil, "its first rotation is off by default (unchanged)")
    local known = { Corruption = true, Immolate = true, ["Shadow Bolt"] = true, ["Curse of Weakness"] = true, ["Demon Skin"] = true }
    local knows = function(s) return known[s] == true end
    local order0 = FO.Order(def, { knows = knows })
    t:eq(table.concat(order0, ","), "Corruption,Immolate,Shadow Bolt,Curse of Weakness", "its order from the class list, only what it knows, no armor")
    local lock = FO.LockOf(def, nil, order0)
    t:eq(lock, "Corruption", "no pullLock: the first of the order holds the key (it was empty)")
    local plan = FO.Deal(FO.Order(def, { knows = knows, lock = lock }), TWO)
    t:eq(plan[1].key, "Corruption", "Q")
    t:eq(plan[2].key, "Immolate", "E")
    t:eq(plan[1].shift, "Shadow Bolt", "Shift + Q")
    t:eq(plan[2].shift, "Curse of Weakness", "Shift + E")
    t:eq(FO.LockOf(def, { spell = "Demon Skin", kind = "buff" }, order0), "Corruption", "a buff Flow was about to suggest never holds the key")
    t:eq(FO.LockOf(def, { spell = "Shadow Bolt" }, order0), "Shadow Bolt", "Flow's own pick holds it when it's a fight spell")
end)

ns:Register("test", "fight order: druid caster, cat and bear, and the paladin, by the same rule", function(t)
    -- (The druid's pullLock reads your form now: as yourself its answer is Wrath, given here.)
    local def = ns:Get("rotation", "DRUID")
    local order = ns.fightOrder.Order(def, { lock = "Wrath", rare = ns.buttonPlan.UTILITY })
    local p = ns.fightOrder.Deal(order, TWO)
    t:eq(p[1].key, "Wrath", "caster: Wrath holds Q")
    t:ok(p[1].key == "Wrath" and p[2].key == "Moonfire" and p[1].shift == "Entangling Roots", "caster: Wrath, Moonfire, Entangling Roots")
    for _, s in ipairs(order) do
        t:ok(s ~= "Regrowth" and s ~= "Thorns" and s ~= "Mark of the Wild" and s ~= "Hibernate" and s ~= "Nature's Grasp", "caster: not a heal, buff or rare one: " .. s)
    end
    local catOrder = ns.fightOrder.Order(def, { form = "Cat Form", lock = "Claw", rare = ns.buttonPlan.UTILITY })
    local cat = ns.fightOrder.Deal(catOrder, TWO)
    t:ok(cat[1].key == "Claw" and cat[2].key == "Ferocious Bite" and cat[1].shift == "Rake" and cat[2].shift == "Rip",
        "cat: Claw, Ferocious Bite, Rake, Rip (" .. table.concat(catOrder, ",") .. ")")
    local bearOrder = ns.fightOrder.Order(def, { form = "Bear Form", lock = "Maul", rare = ns.buttonPlan.UTILITY })
    local bear = ns.fightOrder.Deal(bearOrder, TWO)
    t:ok(bear[1].key == "Maul" and bear[2].key == "Swipe" and bear[1].shift == "Bash", "bear: Maul, Swipe, Bash (" .. table.concat(bearOrder, ",") .. ")")
    local pal = dealFor("PALADIN", nil)
    t:eq(pal[1].key, "Judgement", "paladin: Judgement holds Q (its pullLock)")
    t:eq(pal[2].key, "Crusader Strike", "paladin: Crusader Strike on E")
    for b = 1, 2 do for _, s in pairs(pal[b]) do t:ok(s ~= "Flash of Light" and s ~= "Holy Light", "paladin: no heal in the fight order") end end
end)

ns:Register("test", "fight order: every untested class has an order that names known kinds of spell, none twice", function(t)
    for _, class in ipairs({ "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local def = ns:Get("rotation", class)
        t:ok(def and type(def.fightOrder) == "table" and #def.fightOrder > 0, class .. ": a fight order")
        local order = ns.fightOrder.Order(def, {})
        local seen = {}
        for _, s in ipairs(order) do
            t:ok(not seen[s], class .. ": " .. s .. " once"); seen[s] = true
        end
        local plan = ns.fightOrder.Deal(order, TWO)
        t:ok(plan[1].key ~= nil, class .. ": button 1's key has a spell")
    end
end)

ns:Register("test", "fight order: BP.Allocate places the order, leaves your pins where you put them", function(t)
    local BP = ns.buttonPlan
    local function c(spell, i, lock) return { step = { spell = spell, kind = "damage", unit = "target" }, kind = "attack", score = 100 - i, order = i, lock = lock } end
    local cands = { c("Corruption", 1, true), c("Immolate", 2), c("Shadow Bolt", 3), c("Curse of Weakness", 4),
        { step = { spell = "Will of the Forsaken", kind = "other" }, kind = "utility", score = 20 } }
    local buttons = {
        { b = 1, kinds = { attack = true, utility = true }, fights = true, keyHeld = true, keyRepeat = true, pinned = { key = { spell = "Corruption" } }, pinWhy = {} },
        { b = 2, kinds = { attack = true, utility = true }, fights = true },
    }
    local plan, why = BP.Allocate(cands, buttons, {}, {})
    t:eq(plan[1].key and plan[1].key.spell, "Corruption", "Q: the lock")
    t:eq(plan[2].key and plan[2].key.spell, "Immolate", "E")
    t:eq(plan[1].shift and plan[1].shift.spell, "Shadow Bolt", "Shift + Q")
    t:eq(plan[2].shift and plan[2].shift.spell, "Curse of Weakness", "Shift + E")
    t:eq(why[2].key, "order", "and the plan says why")
    local pinned = {
        { b = 1, kinds = { attack = true }, fights = true, keyHeld = true, keyRepeat = true, pinned = { key = { spell = "Corruption" } }, pinWhy = {} },
        { b = 2, kinds = { attack = true }, fights = true, pinned = { shift = { spell = "Immolate" } }, pinWhy = { shift = "yours" } },
    }
    local p2 = BP.Allocate(cands, pinned, {}, {})
    t:eq(p2[2].shift and p2[2].shift.spell, "Immolate", "a spell you gave Shift + E stays there")
    t:eq(p2[2].key and p2[2].key.spell, "Shadow Bolt", "and the order goes on past it")
    local twice = 0
    for _, row in pairs(p2) do for _, s in pairs(row) do if s.spell == "Immolate" then twice = twice + 1 end end end
    t:eq(twice, 1, "never on two presses")
end)

ns:Register("test", "fight order: FO.FormKeys hands the form handler the presses the plan would, crossed for C.FormPlan", function(t)
    local FO, C = ns.fightOrder, ns.cast
    local def = ns:Get("rotation", "DRUID")
    local keys = def.formKeys()
    local slots = { "ctrl", "shift", "alt", "more" }
    -- (0.35.988: by kind, and not from the presses this character has kept: the setting off for the test.)
    local keepWas = ns.db.buttonsFightKeep
    ns.db.buttonsFightKeep = false
    local ok, err = pcall(function()
        local dealt = FO.FormKeys(keys, def, { { b = 1, heals = false } }, nil, nil, slots, ns.buttonPlan.UTILITY)
        local _, plan = C.FormPlan({ { name = "Cat Form", index = 3 } }, dealt, nil, slots)
        local cat = plan[3]
        t:ok(cat and cat.key == "Claw" and cat.shift == "Rake" and cat.ctrl == "Ferocious Bite",
            "one Fight button, Cat Form in a fight: Claw, Shift Rake (a debuff), Ctrl Ferocious Bite (a finisher) (" .. tostring(cat and cat.shift) .. ", " .. tostring(cat and cat.ctrl) .. ")")
        local two = FO.FormKeys(keys, def, TWO, nil, nil, slots, ns.buttonPlan.UTILITY)
        local _, plan2 = C.FormPlan({ { name = "Cat Form", index = 3 } }, two, nil, slots)
        t:ok(plan2[3] and plan2[3].shift == "Rake", "two Fight buttons: button 1's Shift is the debuff (Rake)")
    end)
    ns.db.buttonsFightKeep = keepWas
    if not ok then error(err, 0) end
end)

ns:Register("test", "fight ring: the first that could be pressed now, a ticking dot steps aside, a rotation's pick wins", function(t)
    local FM, FO = ns.fightMark, ns.fightOrder
    local cells = { { b = 1, slot = "key", spell = "Corruption" }, { b = 2, slot = "key", spell = "Immolate" }, { b = 1, slot = "shift", spell = "Shadow Bolt" } }
    local index = { Corruption = 1, Immolate = 2, ["Shadow Bolt"] = 3 }
    local ticking = { Corruption = true }
    local due = function(s) return not ticking[s] end
    t:eq(FM.Pick(cells, index, due, nil).spell, "Immolate", "Corruption still on the target: Immolate on E is ringed")
    ticking.Immolate = true
    t:eq(FM.Pick(cells, index, due, nil).spell, "Shadow Bolt", "both dots on: Shadow Bolt on Shift + Q")
    t:eq(FM.Pick(cells, index, due, "Corruption").spell, "Corruption", "a rotation in use: its pick")
    t:eq(FM.Pick(cells, index, due, "Healing Touch"), nil, "it advises a heal: no ring on a fight spell")
    t:ok(FO.DueOf(true, true, 0, 0) and not FO.DueOf(true, true, 0, 5) and not FO.DueOf(true, true, 4, 0) and not FO.DueOf(true, false, 0, 0),
        "due: known, usable, off cooldown, not ticking")
    t:ok(FM.Wanted(true, false) and FM.Wanted(false, true) and not FM.Wanted(false, false), "only in a fight or with an enemy targeted")
end)

ns:Register("test", "pet: the macro is one press of the game's own, only for an attack, only when written for that spell", function(t)
    local PS = ns.petSend
    t:eq(PS.Body("Shadow Bolt"), "/petattack\n/cast Shadow Bolt", "the macro's lines")
    local bolt = { spell = "Shadow Bolt", kind = "damage", unit = "target" }
    t:eq(PS.CommandFor(bolt, true, true, "Shadow Bolt"), "MACRO " .. PS.MACRO, "on, a pet, written for it: the key runs the macro")
    t:eq(PS.CommandFor(bolt, false, true, "Shadow Bolt"), nil, "off (the default): the key clicks Flow's button")
    t:eq(PS.CommandFor(bolt, true, false, "Shadow Bolt"), nil, "no pet: the button")
    t:eq(PS.CommandFor(bolt, true, true, "Immolate"), nil, "written for another spell: the button (never a macro casting the wrong thing)")
    t:eq(PS.CommandFor({ spell = "Demon Skin", kind = "buff" }, true, true, "Demon Skin"), nil, "a buff: the button")
    t:eq(PS.CommandFor({ spell = "Health Funnel", kind = "heal", unit = "pet" }, true, true, "Health Funnel"), nil, "a heal: the button")
    local j = PS.Judge(10, 12.5, 12.6)
    t:ok(j.late and math.abs(j.cast - 2.5) < 0.01, "the pet began after a 2.5 s cast landed: late")
    t:ok(not PS.Judge(10, 12.5, 10.2).late, "the pet began with the cast: not late")
    t:ok(PS.Judge(10, nil, nil).late, "the pet never began: late")
    local log = {}
    for _ = 1, 4 do log[#log + 1] = { late = true } end
    t:eq((PS.Verdict(log)), "late", "four late of four: late")
    t:eq((PS.Verdict({ { late = true } })), nil, "one pull: too few to say")
    t:ok(PS.Advice("late", 4, 4, false) ~= nil and PS.Advice("late", 4, 4, true) == nil and PS.Advice("ok", 0, 4, false) == nil,
        "the advice speaks only when late and the setting is off")
end)

ns:Register("test", "taint: the pet's key and the fight ring leave the game's own functions alone", function(t)
    for _, name in ipairs({ "PetAttack", "CastPetAction", "CreateMacro", "EditMacro", "SetOverrideBindingMacro", "SetOverrideBindingClick", "GetPetActionInfo" }) do
        if _G[name] ~= nil then
            local secure, by = issecurevariable(name)
            t:ok(secure, name .. " is untainted" .. (by and (" (tainted by " .. by .. ")") or ""))
        end
    end
    -- Flow never calls PetAttack itself (a blocked action from add-on code): only a macro of the game's runs it.
    t:ok(ns.petSend.Body("X"):find("^/petattack") ~= nil, "the pet goes by the macro's line, a key press of yours")
end)

ns:Register("test", "click: the fight order, the ring and the pet's tick in Flow Settings and the buttons' menu", function(t)
    if InCombatLockdown() then return end
    local found = {}
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(d) == "table" and type(d.label) == "string" then found[d.label] = d end
    end
    ns.db.settings = ns.db.settings or {}
    local keep = { o = ns.db.buttonsFightOrder, m = ns.db.buttonsFightMark, p = ns.db.petSendOn, f = ns.db.settings.fuse }
    local ok, err = pcall(function()
        for _, label in ipairs({ "Fight spells in priority order across your Fight buttons", "Sparks on the fight spell to press next", ns.petSend.LABEL }) do
            local d = found[label]
            t:ok(d ~= nil and d.group == "key" and d.window == "buttons", label .. ": in Easy keys and on the buttons' menu")
            if d then
                local was = d.get()
                local okS = pcall(d.set, not was)
                t:ok(okS and d.get() == not was, label .. ": clicking it turns it " .. (was and "off" or "on"))
                pcall(d.set, was)
                t:eq(d.get(), was, label .. ": and back")
            end
        end
        t:ok(ns.fightOrder.On() and ns.fightMark.On() and not ns.petSend.On() or keep.o ~= nil or keep.m ~= nil or keep.p ~= nil or keep.f ~= nil,
            "defaults: the order and the ring on, the pet off")
        local rows = ns.settings:WindowItems("buttons", "More for the buttons")
        local row
        for _, it in ipairs(rows) do if it.text == ns.petSend.LABEL then row = it end end
        t:ok(row ~= nil, "the pet's tick is on the buttons' right-click menu")
    end)
    ns.db.buttonsFightOrder, ns.db.buttonsFightMark, ns.db.petSendOn = keep.o, keep.m, keep.p
    ns.db.settings.fuse = keep.f
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: the pet advice's button turns the setting on", function(t)
    if InCombatLockdown() then return end
    local keep = ns.db.petSendOn
    local a = ns.petSend.Advice("late", 3, 5, false)
    local ok = pcall(a.open)
    t:ok(ok and ns.petSend.On(), "clicking it ticks \"" .. ns.petSend.LABEL .. "\"")
    ns.db.petSendOn = keep
    pcall(ns.petSend.Set, keep == true)
end)

-- (0.35.983) The first-time set-up, from no saved data at all: "only 1, 2, 3 (no 4) ... I picked one ...
-- bound Q ... pressing Q cast nothing and the button never appeared."
ns:Register("test", "first time: four choices, and from no saved data each count gives button 1 a fight spell for every class", function(t)
    local J, V, FO = ns.buttons, ns.buttonsView, ns.fightOrder
    t:eq(#V.CHOICES, J.MAX, "a choice for every count the buttons can have")
    t:ok(V.ChoicesFit(J.MAX), "1 to " .. J.MAX .. ", each with what it does")
    local real = ns.db
    local ok, err = pcall(function()
        ns.db = {}   -- (a fresh install: Flow's own saved table, nothing in it)
        local fresh = J.Map()
        t:eq(fresh.count, 1, "nothing saved: one button")
        for n = 1, J.MAX do
            local map = J.WithCountKept(fresh, n, "dps")
            t:eq(map.count, n, n .. " picked: " .. n .. " buttons")
            local fight = {}
            for b = 1, n do
                if b == 1 or J.HasOf(map, b, "fight") then fight[#fight + 1] = { b = b, heals = J.HasOf(map, b, "heal") } end
            end
            t:ok(fight[1] and fight[1].b == 1, n .. ": button 1 fights")
            for _, class in ipairs({ "DRUID", "PALADIN", "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
                local def = ns:Get("rotation", class)
                local order = FO.Order(def, { rare = ns.buttonPlan.UTILITY })
                local lock = FO.LockOf(def, nil, order, { Knows = function() return true end })
                local plan = FO.Deal(FO.Order(def, { lock = lock, rare = ns.buttonPlan.UTILITY }), fight)
                t:ok(plan[1].key ~= nil, string.format("%d button(s), %s: button 1's key casts %s", n, class, tostring(plan[1].key)))
                if n == 4 then t:ok(plan[2] and plan[2].key ~= nil, class .. ": with four, button 2's key has the second") end
            end
        end
    end)
    ns.db = real
    if not ok then error(err, 0) end
    t:eq(V.FirstKeyWords("Corruption", "Q"), "Target an enemy and press Q: button 1 casts Corruption.", "the line once set up")
    t:ok(V.FirstKeyWords(nil, "Q"):find("nothing to cast", 1, true) ~= nil, "nothing to cast: said, with the fix")
    t:ok(V.FirstKeyWords("Wrath", nil):find("no key", 1, true) ~= nil, "no key: said, with the fix")
    local PV = ns.buttonPreview
    t:ok(PV.FreshAt(100, 50) and not PV.FreshAt(100, 150) and not PV.FreshAt(nil, 1), "just set up: every button shows until the time's up")
end)

ns:Register("test", "click: the first-time guide's four choices, and Escape skipping a key", function(t)
    local V = ns.buttonsView
    if InCombatLockdown() then return end
    local keepAsked = ns.db.buttonsAsked
    local f = V:Open()
    if not f then t:ok(true, "(Flow Buttons can't open now)") return end
    local okG = pcall(V.Guide, V)
    t:ok(okG and f.guide and f.guide:IsShown(), "the guide opens")
    local picked
    local real, realNext = V.GuidePick, V.GuideNext
    local ok, err = pcall(function()
        V.GuidePick = function(n) picked = n end   -- (Flow's own function stood in: no count or key is changed)
        t:eq(#f.guide.choices, #V.CHOICES, "a button for each choice")
        for i, b in ipairs(f.guide.choices) do
            picked = nil
            local okC = pcall(b:GetScript("OnClick"), b)
            t:ok(okC and picked == i, "clicking \"" .. V.CHOICES[i].text .. "\" picks " .. i)
        end
        local nexts = 0
        V.GuideNext = function() nexts = nexts + 1 end
        V.guiding = { next = 2, count = 2 }
        f.cap:Show()
        local okE = pcall(f.cap:GetScript("OnKeyDown"), f.cap, "ESCAPE")
        t:ok(okE and nexts == 1 and not f.cap:IsShown(), "Escape skips that button's key and goes on to the next")
    end)
    V.GuidePick, V.GuideNext, V.guiding = real, realNext, nil
    if f.guide then f.guide:Hide() end
    if f.cap then f.cap:Hide() end
    ns.db.buttonsAsked = keepAsked
    if ns.buttonEdit and ns.buttonEdit.Leave then pcall(ns.buttonEdit.Leave) end
    if not ok then error(err, 0) end
end)
