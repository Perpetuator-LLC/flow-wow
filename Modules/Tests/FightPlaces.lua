-- Self-tests for 26.53.313: which press of a Fight button is easy, said in one place (FightOrder.lua FO.PLACES, FO.PRESS):
-- what a fight presses often is on Alt, what it seldom needs on Ctrl. Saved layouts change over once. Pure: a class's own
-- list and a spell list given here, never the character playing.
--   "Alt is a little more natural to press ... my thumb naturally lands there"
--   "control becomes this kind of harder one to hit ... but for things like dash, where I rarely use them ... that makes sense"

local _, ns = ...

local TWO = { { b = 1, heals = false }, { b = 2, heals = false } }
local ONE = { { b = 1, heals = false } }
local SLOTS = { "key", "shift", "ctrl", "alt", "more" }

local CAT_KNOWS = { Claw = true, Rake = true, ["Ferocious Bite"] = true, Rip = true, Shred = true, Ravage = true, Dash = true, Cower = true,
    ["Faerie Fire"] = true, Prowl = true, ["Feral Charge"] = true, ["Feral Charge (Cat)"] = true, ["War Stomp"] = true, Moonfire = true,
    Maul = true, Swipe = true, Bash = true, Growl = true, ["Demoralizing Roar"] = true, ["Challenging Roar"] = true }
local function catKnows(s) return CAT_KNOWS[s] == true end
local function dropsCat(s) return s == "Moonfire" end
-- The cat's two buttons, as asked for.
local CAT = { { key = "Claw", shift = "Rake", alt = "Faerie Fire", ctrl = "Dash", more = "Feral Charge (Cat)" },
    { key = "Ferocious Bite", shift = "Rip", alt = "Shred", ctrl = "Cower", more = "War Stomp" } }

-- Nothing saved, and what's saved in here gone after.
local function unsaved(fn)
    local keep, saved = ns.db.buttonsFightKeep, ns.db.fightKeep
    ns.db.buttonsFightKeep, ns.db.fightKeep = nil, {}
    local ok, err = pcall(fn)
    ns.db.buttonsFightKeep, ns.db.fightKeep = keep, saved
    if not ok then error(err, 0) end
end

local function orderOf(class, form, lock, knows)
    return ns.fightOrder.Order(ns:Get("rotation", class), { form = form, knows = knows, lock = lock, rare = ns.buttonPlan.UTILITY })
end
-- The presses of a form, as the plan asks for them.
local function rowsOf(class, form, lock, buttons, knows, save, drops)
    local FO = ns.fightOrder
    return ns.fightKinds.Rows(FO.LayoutFor(orderOf(class, form, lock, knows), buttons, lock, lock, form, save, drops))
end
local function same(t, got, want, what)
    for _, slot in ipairs(SLOTS) do t:eq((got or {})[slot], (want or {})[slot], what .. ", " .. slot) end
end
local function but(row, slot) local out = ns.DeepCopy(row) out[slot] = nil return out end

ns:Register("test", "fight places: the cat: Faerie Fire and Shred on Alt, Dash and Cower on Ctrl", function(t) unsaved(function()
    local rows = rowsOf("DRUID", "Cat Form", "Claw", TWO, catKnows, false, dropsCat)
    same(t, rows[1], but(CAT[1], "key"), "button 1")   -- (its key is the pull's: Claw)
    same(t, rows[2], but(CAT[2], "more"), "button 2")   -- (War Stomp is no fight spell of the list: the plan puts it there)
end) end)

ns:Register("test", "fight places: one button that only fights: a finisher on Alt; one that heals too keeps Alt for the potion", function(t) unsaved(function()
    local FO = ns.fightOrder
    local one = rowsOf("DRUID", "Cat Form", "Claw", ONE, catKnows, false, dropsCat)[1] or {}
    t:eq(one.shift, "Rake", "Shift: the debuff")
    t:eq(one.alt, "Ferocious Bite", "Alt: the finisher")
    t:ok(ns.fightKinds.RARE[ns.fightKinds.Of(one.ctrl or "")], "Ctrl: a rare one (" .. tostring(one.ctrl) .. ")")
    local heals = rowsOf("DRUID", "Cat Form", "Claw", { { b = 1, heals = true } }, catKnows, false, dropsCat)[1] or {}
    t:ok(heals.shift == nil and heals.alt == nil, "a button that heals too: Shift and Alt stay the heal's and the potion's")
    t:eq(heals.ctrl, "Ferocious Bite", "and Ctrl keeps the finisher it had")
    t:ok(FO.Takes("ctrl", true) and not FO.Takes("alt", true) and FO.Takes("alt", false), "FO.Takes says the same")
end) end)

ns:Register("test", "fight places: every class: what's often needed on Alt, never a rare one; the rare ones on Ctrl", function(t) unsaved(function()
    local FK = ns.fightKinds
    local locks = { DRUID = "Wrath", HUNTER = false, MAGE = false, PALADIN = "Judgement", PRIEST = false, ROGUE = "Sinister Strike",
        SHAMAN = false, WARLOCK = "Corruption", WARRIOR = "Mortal Strike" }
    for class, lock in pairs(locks) do
        local order = orderOf(class, nil, lock or nil)
        local rows = rowsOf(class, nil, lock or order[1], TWO)
        for b = 1, 2 do
            local row = rows[b] or {}
            t:ok(not (row.alt and FK.RARE[FK.Of(row.alt)]), class .. " button " .. b .. ": Alt isn't a rare one (" .. tostring(row.alt) .. ")")
            t:ok(row.alt or not (row.ctrl and not FK.RARE[FK.Of(row.ctrl)]), class .. " button " .. b .. ": nothing often pressed on Ctrl with Alt empty")
        end
    end
    -- A rogue and a warrior with what gets them away, in and through it too.
    local rogue = FK.Rows(FK.Layout({ "Sinister Strike", "Eviscerate", "Rupture", "Slice and Dice", "Gouge", "Sprint", "Evasion", "Vanish" }, TWO, FK.Of,
        { ["Sinister Strike"] = true }))
    same(t, rogue[1], { shift = "Gouge", ctrl = "Sprint", more = "Vanish" }, "rogue, button 1")
    same(t, rogue[2], { key = "Eviscerate", shift = "Rupture", alt = "Slice and Dice", ctrl = "Evasion" }, "rogue, button 2")
    local war = FK.Rows(FK.Layout({ "Mortal Strike", "Rend", "Sunder Armor", "Overpower", "Intercept", "Shield Wall" }, TWO, FK.Of, { ["Mortal Strike"] = true }))
    same(t, war[1], { shift = "Rend", alt = "Sunder Armor", ctrl = "Intercept" }, "warrior, button 1")
    same(t, war[2], { key = "Overpower", ctrl = "Shield Wall" }, "warrior, button 2")
    local lock = rowsOf("WARLOCK", nil, "Corruption", TWO)
    t:ok(lock[1].shift == "Curse of Agony" and lock[1].alt == "Immolate", "warlock: the dots on Shift and Alt (" .. tostring(lock[1].alt) .. ")")
end) end)

ns:Register("test", "fight places: a layout saved before changes over once: Ctrl and Alt trade places, the rest stays", function(t) unsaved(function()
    local FO = ns.fightOrder
    t:eq(FO.SavedId("1:ctrl"), "1:thumb", "what was on Ctrl goes to the thumb's press")
    t:eq(FO.SavedId("2:alt"), "2:far", "what was on Alt to the far one")
    for _, id in ipairs({ "1:key", "1:near", "1:thumb", "1:more", "1:far" }) do t:eq(FO.SavedId(id), id, "one that's a place already stays: " .. id) end
    -- A bear whose own history gave it other presses than a fresh layout would.
    local was = { Swipe = "2:key", ["Faerie Fire"] = "2:shift", ["Demoralizing Roar"] = "1:shift", Moonfire = "1:ctrl", ["Challenging Roar"] = "1:alt",
        Growl = "1:more", ["Feral Charge"] = "2:alt", Bash = "2:ctrl", ["Frenzied Regeneration"] = "2:more" }
    local want = { { shift = "Demoralizing Roar", alt = "Moonfire", ctrl = "Challenging Roar", more = "Growl" },
        { key = "Swipe", shift = "Faerie Fire", alt = "Bash", ctrl = "Feral Charge" } }
    ns.db.fightKeep = { ["Bear Form"] = ns.DeepCopy(was), ["Cat Form"] = { Dash = "1:alt", ["Faerie Fire"] = "1:ctrl" } }
    for i = 1, 3 do
        local rows = rowsOf("DRUID", "Bear Form", "Maul", TWO, catKnows, true)
        same(t, rows[1], want[1], "time " .. i .. ", button 1")
        for slot, spell in pairs(want[2]) do t:eq((rows[2] or {})[slot], spell, "time " .. i .. ", button 2, " .. slot) end
    end
    local kept = ns.db.fightKeep["Bear Form"]
    t:ok(kept.Moonfire == "1:thumb" and kept["Challenging Roar"] == "1:far", "saved by place now")
    t:eq(kept["Frenzied Regeneration"], "2:more", "a spell that's away keeps its claim")
    t:eq(ns.db.fightKeep["Cat Form"].Dash, "1:alt", "a form you weren't in is as it was")
    local cat = rowsOf("DRUID", "Cat Form", "Claw", TWO, catKnows, true, dropsCat)
    t:ok(cat[1].ctrl == "Dash" and cat[1].alt == "Faerie Fire", "and changes over when it's used")
end) end)

-- A plan as in a fight: the cells from the layout, button 1's key held.
local function plan(lock, pins2, extra, buttons3)
    local BP, FO = ns.buttonPlan, ns.fightOrder
    local order = orderOf("DRUID", "Cat Form", "Claw", catKnows)
    local layout = FO.LayoutFor(order, TWO, lock, "Claw", "Cat Form", false, dropsCat)
    local cands = {}
    local function add(spell, i, cell)
        cands[#cands + 1] = { step = { spell = spell, kind = "damage", unit = "target" }, kind = "attack", score = 100 - i * 0.05, order = i, due = true,
            lock = spell == lock or nil, cell = cell, rare = nil }
    end
    for i, s in ipairs(order) do
        if s ~= lock and not dropsCat(s) then
            local b, slot = tostring(layout[s] or ""):match("^(%d+):(%a+)$")
            add(s, i, b and { b = tonumber(b), slot = slot } or false)
        end
    end
    add(lock, 0, false)
    cands[#cands + 1] = { step = { spell = "War Stomp", kind = "other" }, kind = "utility", score = 20 }
    for _, c in ipairs(extra or {}) do cands[#cands + 1] = c end
    local fight = BP.KindsOf({ "fight" })
    local buttons = { { b = 1, kinds = fight, fights = true, keyHeld = true, keyRepeat = true, pinned = { key = { spell = lock } }, pinWhy = {} },
        { b = 2, kinds = fight, fights = true, pinned = pins2, pinWhy = pins2 and { ctrl = "yours", alt = "yours" } or nil } }
    for _, btn in ipairs(buttons3 or {}) do buttons[#buttons + 1] = btn end
    return BP.Allocate(cands, buttons, {}, {})
end
local function names(row)
    local out = {}
    for slot, s in pairs(row or {}) do out[slot] = s.spell end
    return out
end

ns:Register("test", "fight places: the plan has them there, and hiding changes only button 1's key", function(t) unsaved(function()
    local open, hid = plan("Claw"), plan("Ravage")
    same(t, names(open[1]), CAT[1], "button 1")
    same(t, names(open[2]), CAT[2], "button 2")
    t:eq(hid[1].key and hid[1].key.spell, "Ravage", "hidden: the opener on the key")
    same(t, but(names(hid[1]), "key"), but(CAT[1], "key"), "hidden, button 1")
    same(t, names(hid[2]), CAT[2], "hidden, button 2")
end) end)

ns:Register("test", "fight places: a press you chose stays where you put it, the rest go round it", function(t) unsaved(function()
    local p = plan("Claw", { ctrl = { spell = "Shred" }, alt = { spell = "Cower" } })
    t:ok(p[2].ctrl.spell == "Shred" and p[2].alt.spell == "Cower", "yours on Ctrl and Alt, the old way, stay")
    same(t, names(p[1]), CAT[1], "button 1 as it was")
    t:ok(p[2].key.spell == "Ferocious Bite" and p[2].shift.spell == "Rip", "and button 2's others")
end) end)

ns:Register("test", "fight places: a button without the job Fight keeps its presses, beside a Fight button or not", function(t) unsaved(function()
    local BP = ns.buttonPlan
    local heal = BP.KindsOf({ "heal" })
    local function cands()
        local out = {}
        for i, s in ipairs({ "Rejuvenation", "Healing Touch", "Regrowth", "Swiftmend", "Tranquility" }) do
            out[i] = { step = { spell = s, kind = "heal" }, kind = "heal", score = 50 - i }
        end
        return out
    end
    local function button() return { b = 3, kinds = heal, only = true } end
    local alone = BP.Allocate(cands(), { button() }, {}, {})
    local beside = plan("Claw", nil, cands(), { button() })
    t:ok(alone[3] and alone[3].key and alone[3].ctrl and alone[3].alt, "its five presses are filled")
    same(t, names(beside[3]), names(alone[3]), "the heal button")
    t:eq(names(alone[3]).ctrl, "Regrowth", "the third still on Ctrl")
    t:eq(names(alone[3]).alt, "Tranquility", "the last on Alt")
end) end)

ns:Register("test", "fight places: a change of form in a fight gives button 1 the plan's presses, with a saved layout too", function(t) unsaved(function()
    local FO, C = ns.fightOrder, ns.cast
    local def = ns:Get("rotation", "DRUID")
    local slots = { "ctrl", "shift", "alt", "more" }
    local base = (def.formKeys() or {})["Cat Form"]
    local function knows(s) return catKnows(s) and not dropsCat(s) end
    local function handler()
        local keys = FO.FormKeys({ ["Cat Form"] = base }, def, TWO, knows, nil, slots, ns.buttonPlan.UTILITY)
        local _, out = C.FormPlan({ { name = "Cat Form", index = 3 } }, keys, nil, slots)
        return out[3]
    end
    same(t, handler(), CAT[1], "nothing saved")
    ns.db.fightKeep = { ["Cat Form"] = { Rake = "1:shift", ["Faerie Fire"] = "1:ctrl", Dash = "1:alt", ["Feral Charge (Cat)"] = "1:more" } }
    same(t, handler(), CAT[1], "a layout saved before")
    same(t, names(plan("Claw")[1]), CAT[1], "and the plan says the same")
end) end)
