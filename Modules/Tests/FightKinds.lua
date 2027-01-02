-- Self-tests for 0.35.988: each fight spell's kind and the press that follows from it (FightKinds.lua), kept
-- where it is (FK.Keep), the form's own order whether you prowl or not (FightOrder.lua FO.Now), and the
-- setting "Keep my fight presses where they are". Pure: each class's own list and a spell list given here,
-- never the character playing.
--   "in the middle of the fight E becomes Rake, and that's really bad"   -> stealth changes only button 1's key
--   "E should be the combo finisher and Q, button 1, builds combo points" -> FK.LANES_TWO
--   "Ctrl becomes Dash, not useful mid-fight"                            -> FK.RARE on Ctrl and Ctrl + Shift (26.53.313: Ctrl is the one pressed on purpose)
--   "Feral Charge ... Requires Bear Form"                                -> FK.Needs, FO.Order drops it in Cat Form

local _, ns = ...

local TWO = { { b = 1, heals = false }, { b = 2, heals = false } }
local ONE = { { b = 1, heals = false } }

-- The cat of 13 Dec 2026 (level 35, diagnostics 20:14, 0.35.986): what it knew.
local CAT_KNOWS = { Claw = true, Rake = true, ["Ferocious Bite"] = true, Rip = true, Shred = true, Ravage = true, Dash = true,
    Cower = true, ["Faerie Fire"] = true, Prowl = true, ["Tiger's Fury"] = true, ["Entangling Roots"] = true, Moonfire = true,
    ["Nature's Grasp"] = true, Hibernate = true, ["Feral Charge"] = true, ["Feral Charge (Cat)"] = true, ["War Stomp"] = true,
    Wrath = true, Maul = true, Swipe = true, Bash = true, ["Demoralizing Roar"] = true, Growl = true, Enrage = true,
    ["Frenzied Regeneration"] = true, ["Challenging Roar"] = true, Starfire = true, ["Insect Swarm"] = true }
local function catKnows(s) return CAT_KNOWS[s] == true end
-- Casting these takes a cat out of Cat Form (what Flow recorded for that player).
local CAT_DROPS = { Moonfire = true, ["Entangling Roots"] = true, ["Nature's Grasp"] = true, Hibernate = true, Wrath = true }
local function catKind(s) if CAT_DROPS[s] then return "none" end return ns.fightKinds.Of(s) end

-- A class's layout: { rows, order }. lock: button 1's key for the fight; mate: its builder after the opener.
local function layoutOf(class, form, lock, mate, buttons, knows, kindOf, stealthed)
    local FO, FK = ns.fightOrder, ns.fightKinds
    local def = ns:Get("rotation", class)
    local order = FO.Order(def, { form = form, stealthed = stealthed, knows = knows, lock = lock, rare = ns.buttonPlan.UTILITY })
    local reserved = {}
    if lock then reserved[lock] = true end
    if mate then reserved[mate] = true end
    local lay = FK.Layout(order, buttons or TWO, kindOf or FK.Of, reserved)
    return FK.Rows(lay), order, lay
end

local function show(rows)
    local parts = {}
    for b = 1, 4 do
        for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
            if rows[b] and rows[b][slot] then parts[#parts + 1] = b .. slot .. "=" .. rows[b][slot] end
        end
    end
    return table.concat(parts, " ")
end

ns:Register("test", "fight kinds: every class's fight spells have a kind, the rare ones are named", function(t)
    local FK = ns.fightKinds
    t:eq(FK.Of("Ferocious Bite"), "finisher", "Ferocious Bite spends combo points")
    t:eq(FK.Of("Claw"), "builder", "Claw builds them")
    t:eq(FK.Of("Rake"), "debuff", "Rake: a debuff to keep up")
    t:eq(FK.Of("Faerie Fire"), "debuff", "Faerie Fire: a debuff")
    t:eq(FK.Of("Ravage"), "opener", "Ravage: an opener")
    t:eq(FK.Of("Dash"), "escape", "Dash: getting away")
    t:eq(FK.Of("Feral Charge"), "gapcloser", "Feral Charge: closing in")
    t:eq(FK.FromText("Finishing move that causes damage per combo point"), "finisher", "the game's words: a finisher")
    t:eq(FK.FromText("Causes 120 Shadow damage over 18 sec."), "debuff", "the game's words: a dot")
    t:eq(FK.FromText("Ambush the target. Must be stealthed."), "opener", "the game's words: an opener")
    t:eq(FK.FromText(nil), nil, "no text: can't tell")
    for _, class in ipairs({ "HUNTER", "MAGE", "PRIEST", "ROGUE", "SHAMAN", "WARLOCK", "WARRIOR" }) do
        local def = ns:Get("rotation", class)
        for _, s in ipairs(def and def.fightOrder or {}) do
            t:ok(ns:Get("fightKind", s) ~= nil, class .. ": " .. s .. " has a kind of its own")
        end
    end
    t:ok(FK.Why("finisher"):find("combo", 1, true) ~= nil, "why this press: a finisher says so")
    t:ok(ns.fightOrder.Reason(2, false, "finisher"):find("Finisher", 1, true) == 1, "the press's tooltip line starts with its kind")
end)

ns:Register("test", "fight kinds: a form's spell is read from the game's text (Feral Charge: Requires Bear Form)", function(t)
    local FK, FO = ns.fightKinds, ns.fightOrder
    local text = "|CFFFF2020Requires Bear Form, Dire Bear Form|R Charge an enemy, immobilizing them and interrupting any spell they are casting for 4 sec."
    local needs = FK.Needs("No Such Spell", text)
    t:eq(needs and table.concat(needs, ","), "Bear Form,Dire Bear Form", "both forms read from the tooltip")
    t:ok(FK.Needs("No Such Spell", "Deals damage.") == nil, "no form named: any")
    local _, catOrder = layoutOf("DRUID", "Cat Form", "Claw", "Claw", TWO, catKnows, catKind)
    local _, bearOrder = layoutOf("DRUID", "Bear Form", "Maul", "Maul", TWO, catKnows)
    local inCat, inBear, catCharge = false, false, false
    for _, s in ipairs(catOrder) do
        if s == "Feral Charge" then inCat = true end
        if s == "Feral Charge (Cat)" then catCharge = true end
    end
    for _, s in ipairs(bearOrder) do if s == "Feral Charge" then inBear = true end end
    t:ok(not inCat, "as a cat, Bear Form's Feral Charge isn't offered")
    t:ok(inBear, "in Bear Form it is")
    t:ok(catCharge, "the cat's own Feral Charge (Cat) is")
    local bound = table.concat(FO.FormBound("Cat Form", catKnows), "; ")
    t:ok(bound:find("Feral Charge (Bear Form", 1, true) ~= nil, "the diagnostics name it, known and placed only in Bear Form: " .. bound)
end)

ns:Register("test", "fight kinds: the cat of 13 Dec: Q Claw, Shift+Q Rake, Alt+Q Faerie Fire, E Ferocious Bite, Shift+E Rip", function(t)
    local rows, order = layoutOf("DRUID", "Cat Form", "Claw", "Claw", TWO, catKnows, catKind)
    local r1, r2 = rows[1] or {}, rows[2] or {}
    local where = show(rows) .. " (" .. table.concat(order, ",") .. ")"
    t:eq(r1.key, nil, "button 1's key isn't dealt: it's the pull's lock")
    t:eq(r1.shift, "Rake", "Shift + Q: Rake, the dot " .. where)
    t:eq(r1.alt, "Faerie Fire", "Alt + Q: Faerie Fire")
    t:eq(r2.key, "Ferocious Bite", "E: the finisher")
    t:eq(r2.shift, "Rip", "Shift + E: the other finisher")
    t:eq(r2.alt, "Shred", "Alt + E: Shred, a builder")
    for b = 1, 2 do
        for slot, s in pairs(rows[b] or {}) do
            local k = ns.fightKinds.Of(s)
            if ns.fightKinds.RARE[k] then t:ok(slot == "ctrl" or slot == "more", s .. " (" .. k .. ") only on Ctrl or Ctrl + Shift") end
            t:ok(not CAT_DROPS[s], s .. ": nothing that drops Cat Form has a press")
        end
    end
    t:eq(r1.ctrl, "Dash", "Ctrl + Q: Dash")
    t:eq(r2.ctrl, "Cower", "Ctrl + E: Cower")
end)

ns:Register("test", "fight kinds: Ravage from Prowl changes only button 1's key (the pulls #284 to #287 of 13 Dec)", function(t)
    local FO = ns.fightOrder
    local def = ns:Get("rotation", "DRUID")
    -- What 0.35.986 did: prowling, the prowl list's order dealt by place moved every press along.
    local prowlOrder = FO.Order(def, { form = "Cat Form", stealthed = true, knows = catKnows, lock = "Claw", rare = ns.buttonPlan.UTILITY })
    local catOrder = FO.Order(def, { form = "Cat Form", stealthed = false, knows = catKnows, lock = "Claw", rare = ns.buttonPlan.UTILITY })
    t:ok(table.concat(prowlOrder, ",") ~= table.concat(catOrder, ","), "the cause: the prowl list's order isn't the cat's")
    -- Now: the cat's own order either way; prowling, the lock is Ravage and Claw waits on the key after it.
    local plain = layoutOf("DRUID", "Cat Form", "Claw", "Claw", TWO, catKnows, catKind, false)
    local prowl = layoutOf("DRUID", "Cat Form", "Ravage", "Claw", TWO, catKnows, catKind, false)
    for b = 1, 2 do
        for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
            t:eq((prowl[b] or {})[slot], (plain[b] or {})[slot], "b" .. b .. " " .. slot .. " the same prowling")
        end
    end
    local twice = 0
    for b = 1, 2 do for _, s in pairs(prowl[b] or {}) do if s == "Ravage" or s == "Claw" then twice = twice + 1 end end end
    t:eq(twice, 0, "Ravage and Claw take no press but button 1's key")
end)

ns:Register("test", "fight kinds: a spell joining or leaving moves no other press", function(t)
    local FK, FO = ns.fightKinds, ns.fightOrder
    local def = ns:Get("rotation", "DRUID")
    -- (Without Tiger's Fury: then a press is left for the spell learned below.)
    local order = {}
    for _, s in ipairs(FO.Order(def, { form = "Cat Form", knows = catKnows, lock = "Claw", rare = ns.buttonPlan.UTILITY })) do
        if s ~= "Tiger's Fury" then order[#order + 1] = s end
    end
    local reserved = { Claw = true }
    local first = FK.Keep(order, TWO, catKind, reserved, nil)
    -- Faerie Fire (Feral) learned: a debuff, which would go first in its lane.
    local more = { "Claw", "Faerie Fire (Feral)" }
    for i = 2, #order do more[#more + 1] = order[i] end
    local after = FK.Keep(more, TWO, catKind, reserved, first)
    for spell, id in pairs(first) do
        if id then t:eq(after[spell], id, spell .. " stays on its press when a spell is learned") end
    end
    local used = {}
    for _, id in pairs(first) do if id then used[id] = true end end
    t:ok(type(after["Faerie Fire (Feral)"]) == "string" and not used[after["Faerie Fire (Feral)"]], "the new one takes a free press: " .. tostring(after["Faerie Fire (Feral)"]))
    -- Shred gone (a level you're not yet): the rest stay, and Shred finds its press when it's back.
    local less = {}
    for _, s in ipairs(order) do if s ~= "Shred" then less[#less + 1] = s end end
    local saved = {}
    for s, id in pairs(first) do saved[s] = id end
    local gone = FK.Keep(less, TWO, catKind, reserved, saved)
    for spell, id in pairs(first) do if id and spell ~= "Shred" then t:eq(gone[spell], id, spell .. " stays when Shred is away") end end
    local back = FK.Keep(order, TWO, catKind, reserved, saved)
    t:eq(back.Shred, first.Shred, "and Shred is back on its own press")
    -- A button that stops fighting: its presses are given again, the rest kept.
    local moved = FK.Keep(order, ONE, catKind, reserved, first)
    t:eq(moved.Rake, first.Rake, "button 1's own presses stay with one Fight button")
end)

ns:Register("test", "fight kinds: one Fight button: key, a debuff on Shift, a finisher on Alt", function(t)
    local rows = layoutOf("DRUID", "Cat Form", "Claw", "Claw", ONE, catKnows, catKind)
    t:eq(rows[1] and rows[1].shift, "Rake", "Shift: Rake")
    t:eq(rows[1] and rows[1].alt, "Ferocious Bite", "Alt: Ferocious Bite")
end)

ns:Register("test", "fight kinds: every class by the same rule (caster and bear druid, paladin, warlock, rogue, warrior)", function(t)
    local FK = ns.fightKinds
    local function check(name, rows)
        for b = 1, 2 do
            for slot, s in pairs(rows[b] or {}) do
                local k = FK.Of(s)
                if FK.RARE[k] then t:ok(slot == "ctrl" or slot == "more", name .. ": " .. s .. " (" .. k .. ") on Ctrl or Ctrl + Shift") end
                if k == "finisher" then t:eq(b, 2, name .. ": " .. s .. " on button 2") end
            end
        end
    end
    local caster = layoutOf("DRUID", nil, "Wrath", "Wrath")
    check("caster", caster)
    t:eq(caster[1] and caster[1].shift, "Moonfire", "caster: Shift + Q Moonfire " .. show(caster))
    t:eq(caster[2] and caster[2].key, "Starfire", "caster: E Starfire")
    local bear = layoutOf("DRUID", "Bear Form", "Maul", "Maul")
    check("bear", bear)
    t:eq(bear[1] and bear[1].shift, "Demoralizing Roar", "bear: Shift + Q Demoralizing Roar " .. show(bear))
    t:eq(bear[2] and bear[2].key, "Swipe", "bear: E Swipe")
    local pal = layoutOf("PALADIN", nil, "Judgement", nil)
    check("paladin", pal)
    t:eq(pal[1] and pal[1].shift, "Crusader Strike", "paladin: Shift + Q Crusader Strike " .. show(pal))
    local lock = layoutOf("WARLOCK", nil, "Corruption", nil)
    check("warlock", lock)
    t:eq(lock[1] and lock[1].shift, "Curse of Agony", "warlock: the dots on button 1 " .. show(lock))
    t:eq(lock[1] and lock[1].alt, "Immolate", "warlock: Immolate on Alt + Q")
    t:eq(lock[2] and lock[2].key, "Shadow Bolt", "warlock: E Shadow Bolt")
    local rogue = layoutOf("ROGUE", nil, "Sinister Strike", nil)
    check("rogue", rogue)
    t:eq(rogue[2] and rogue[2].key, "Eviscerate", "rogue: E Eviscerate " .. show(rogue))
    t:eq(rogue[2] and rogue[2].shift, "Slice and Dice", "rogue: Shift + E Slice and Dice")
    local war = layoutOf("WARRIOR", nil, "Mortal Strike", nil)
    check("warrior", war)
    t:eq(war[1] and war[1].shift, "Rend", "warrior: Shift + Q Rend " .. show(war))
end)

ns:Register("test", "click: \"Keep my fight presses where they are\" in Flow Settings, on by default", function(t)
    if InCombatLockdown() then return end
    local d
    for _, x in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(x) == "table" and x.label == "Keep my fight presses where they are" then d = x end
    end
    t:ok(d ~= nil and d.group == "key" and d.window == "buttons", "beside the fight order setting")
    if not d then return end
    local keep, saved = ns.db.buttonsFightKeep, ns.db.fightKeep
    local ok, err = pcall(function()
        local was = d.get()
        t:ok(pcall(d.set, not was) and d.get() == not was, "clicking it turns it " .. (was and "off" or "on"))
        pcall(d.set, was)
        t:eq(d.get(), was, "and back")
        t:ok(ns.fightOrder.KeepOn() or keep ~= nil, "on by default")
    end)
    ns.db.buttonsFightKeep, ns.db.fightKeep = keep, saved
    ns.fightOrder.Forget()
    if not ok then error(err, 0) end
end)
