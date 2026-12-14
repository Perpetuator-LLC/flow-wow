-- Self-tests for the two ways to have the jobs (Rotation/Buttons.lua): one job on several buttons, its
-- spells dealt across them (Flow's own, 0.35.843), or, with "A job is on one button only" ticked, a job
-- other than Fight and Heal your group on one button (pull request 63; J.OneButton / J.OneOnly / J.Tidy /
-- J.SetOneButton). And a class's own buffs as the Buffs job's (Rotation/ButtonPlan.lua BP.ClassBuffs).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). The tick is read through J.OneButton, which
-- the tests stand in for; no game function is stood in for, and what a test changes is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function find(items, pattern)
    for _, it in ipairs(items or {}) do
        if type(it.text) == "string" and it.text:find(pattern) then return it end
    end
    return nil
end
local function yes() return true end
local function no() return false end
local LABEL = "A job is on one button only (ticking it on another moves it)"
-- A set-up saved with Buffs and Out in the world on buttons 1 and 2.
local function dupMap()
    return { v = 2, count = 2, btn = { { jobs = { fight = true, buffs = true, world = true } }, { jobs = { heal = true, buffs = true, world = true } } } }
end

ns:Register("test", "buttons: not ticked, a job can be on several buttons and no set-up is changed", function(t)
    local J = ns.buttons
    with(J, "OneButton", no, function()
        local four = { v = 2, count = 4, btn = J.Default(4, "dps") }
        local on = J.WithJobOn(four, 3, "buffs", true)
        t:eq(table.concat(J.ButtonsOfMap(on, "buffs"), ","), "3,4", "Buffs ticked on button 3 too: on both")
        local dup = dupMap()
        local tidy, moved = J.Tidy(dup)
        t:ok(tidy == dup and moved == nil, "a set-up with a job on two buttons is left as it is")
        for _, j in ipairs(J.Jobs()) do
            if j.key ~= "target" then t:eq(J.OneOnly(j.key), false, j.def.name .. ": may be on several") end
        end
    end)
    t:eq(J.OneOnly("buffs", false), false, "the tick passed in: off")
    t:eq(J.OneOnly("buffs", true), true, "on")
    t:eq(J.OneOnly("group", true), true, "an old job's name works too")
end)

-- Pull request 63's own tests, under the tick.
ns:Register("test", "buttons: ticked, a job other than Fight or Heal your group is on one button; a set-up with one on several is tidied, and said in order", function(t)
    local J = ns.buttons
    with(J, "OneButton", yes, function()
        local four = { v = 2, count = 4, btn = J.Default(4, "dps"), layout = "row" }
        local on = J.WithJobOn(four, 3, "buffs", true)
        t:ok(J.HasOf(on, 3, "buffs") and not J.HasOf(on, 4, "buffs") and J.HasOf(four, 4, "buffs"), "Buffs ticked on button 3 moves there: one button only (the map it came from is left alone)")
        t:eq(table.concat(J.ButtonsOfMap(on, "buffs"), ","), "3", "its one button")
        t:eq(table.concat(J.ButtonsOfMap(J.WithJobOn(four, 3, "fight", true), "fight"), ","), "1,2,3", "Fight can be on several buttons")
        t:eq(J.OneOnly("fight"), false, "Fight: several"); t:eq(J.OneOnly("healOthers"), false, "Heal your group: several")
        local dup = dupMap()
        local tidy, moved = J.Tidy(dup)
        t:ok(not J.HasOf(tidy, 1, "buffs") and J.HasOf(tidy, 2, "buffs") and not J.HasOf(tidy, 1, "world") and J.HasOf(tidy, 2, "world"), "tidied: Buffs and Out in the world on button 2 only")
        t:ok(J.HasOf(dup, 1, "buffs"), "the set-up it came from is left alone")
        t:eq(moved and #moved or 0, 2, "two jobs moved, each said")
        t:ok(moved and moved[1].job == "buffs" and moved[2].job == "world", "in Flow's own order, the same every time")
        t:ok(select(2, J.Tidy(tidy)) == nil, "a tidy set-up is left alone")
        local words = moved and J.MovedWords(moved[1]) or ""
        t:ok(words:find("^Buffs was on buttons 1 and 2: it's on button 2 only now") ~= nil, "what Flow says names the button it keeps: " .. words)
        t:ok(J.HasOf(tidy, moved[1].to, "buffs"), "and that button has it")
    end)
end)

ns:Register("test", "click: the tick A job is on one button only tidies the set-up when turned on, and changes nothing when turned off", function(t)
    local J = ns.buttons
    local def
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == LABEL then def = d end end
    t:ok(def ~= nil, "a tick in Flow Settings")
    t:eq(def and def.group, "key", "with the buttons' set-up: Easy keys")
    t:ok(def and ns.settings.InWindow(def, "buttons"), "and in the buttons' right-click menu")
    t:ok(def and ns.settings.PlaceOf(def, "subject") ~= nil, "filed by subject too")
    if not def or not ns.db or InCombatLockdown() then return end
    local key = J.Shared() and "buttonsAll" or "buttons"
    local mine = ns.db[key]
    with(ns.db, "buttonsOneJob", nil, function()
        with(ns.db, key, dupMap(), function()
            -- (Flow's own "write the settings the buttons read" stood in for: the real one shows, hides and keys your buttons.)
            with(J, "Mirror", function() end, function()
                local said = {}
                with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
                    t:eq(def.get(), false, "off as it comes")
                    local before = J.Map()
                    t:ok(pcall(J.Save, before) and J.Map() == before and #said == 0, "off: saving a set-up with Buffs on two buttons changes nothing and says nothing")
                    t:ok(pcall(def.set, true) and def.get() == true, "click: on")
                    t:eq(table.concat(J.ButtonsOf("buffs"), ","), "2", "the set-up is tidied now: Buffs on button 2")
                    t:eq(table.concat(J.ButtonsOf("world"), ","), "2", "and Out in the world")
                    t:eq(#said, 2, "each move said once")
                    t:ok(said[1] and said[1]:find("^Buffs was on buttons 1 and 2") ~= nil, "Buffs first")
                    pcall(J.Map); pcall(J.Map)
                    t:eq(#said, 2, "reading the set-up (four times a second) never tidies or says anything")
                    local tidy = J.Map()
                    t:ok(pcall(def.set, false) and def.get() == false, "click: off")
                    t:ok(J.Map() == tidy and #said == 2, "off again: nothing is changed, nothing said")
                end)
            end)
        end)
    end)
    t:ok(ns.db[key] == mine, "the player's own set-up is back")
end)

ns:Register("test", "click: a job ticked on another button in its menu moves there when the tick is on, and is on both when it's off", function(t)
    local J = ns.buttons
    if not ns.db or InCombatLockdown() then return end
    local key = J.Shared() and "buttonsAll" or "buttons"
    local function click(one)
        local result, tip
        with(ns.db, key, { v = 2, count = 4, btn = J.Default(4, "dps") }, function()
            with(J, "Mirror", function() end, function()
                with(J, "OneButton", one and yes or no, function()
                    with(ns, "Print", function() end, function()
                        local it = find(J.MenuItems(3), "^Buffs$")
                        tip = it and it.tip or ""
                        t:ok(it and it.checked == false and pcall(it.func), "click: Buffs on button 3")
                        result = table.concat(J.ButtonsOf("buffs"), ",")
                    end)
                end)
            end)
        end)
        return result, tip
    end
    local got, tip = click(true)
    t:eq(got, "3", "ticked: Buffs moved from button 4 to button 3")
    t:ok(tip:find("takes it off button 4", 1, true) ~= nil, "and the menu's tip said it would")
    got, tip = click(false)
    t:eq(got, "3,4", "not ticked: Buffs is on buttons 3 and 4")
    t:ok(not tip:find("One button only", 1, true), "and the tip says nothing of moving")
end)

-- An old switch ("the self button heals you") is a change of the job map: it never takes a job off buttons
-- 3 and 4 unless the tick is on.
ns:Register("test", "buttons: an old switch takes a job off buttons 3 and 4 only with A job is on one button only ticked", function(t)
    local J = ns.buttons
    if not ns.db then return end
    local key = J.Shared() and "buttonsAll" or "buttons"
    local function after(one, what, on)
        local map = { v = 2, count = 4, btn = J.Default(4, "dps") }
        map.btn[2].jobs.heal, map.btn[2].jobs.buffs = nil, nil
        map.btn[3].jobs.heal, map.btn[4].jobs.buffs = true, true
        local out
        with(ns.db, key, map, function()
            with(J, "Mirror", function() end, function()
                with(J, "OneButton", one and yes or no, function()
                    J.Noted(what, on)
                    out = J.Map()
                end)
            end)
        end)
        return out
    end
    local m = after(false, "care", true)
    t:eq(table.concat(J.ButtonsOfMap(m, "heal"), ","), "2,3", "not ticked: Heal yourself goes on button 2 and stays on button 3")
    m = after(true, "care", true)
    t:eq(table.concat(J.ButtonsOfMap(m, "heal"), ","), "2", "ticked: it moves to button 2")
    m = after(false, "groupBuffs", true)
    t:eq(table.concat(J.ButtonsOfMap(m, "buffs"), ","), "1,4", "not ticked: the group's buffs on button 1 too, as before")
    m = after(false, "groupBuffs", false)
    t:eq(table.concat(J.ButtonsOfMap(m, "buffs"), ","), "4", "not ticked, off: only button 1's is taken off, as before")
    m = after(true, "groupBuffs", true)
    t:eq(table.concat(J.ButtonsOfMap(m, "buffs"), ","), "4", "ticked: Buffs stays where it is")
    m = after(true, "groupBuffs", false)
    t:eq(#J.ButtonsOfMap(m, "buffs"), 0, "ticked, off: nobody buffs")
end)

-- "Now my number two button is only showing Purify instead of all of my buffs": a class's own buff rules
-- are the Buffs job's. For every class: never a shapeshift, a stance or going hidden (a druid's Bear Form
-- and Prowl are rules of kind "buff" too).
ns:Register("test", "button plan: a class's own buffs are the Buffs job's for a paladin and a druid alike, never a form or stealth, and read once", function(t)
    local BP = ns.buttonPlan
    local roles = { ["Bear Form"] = "form", ["Dire Bear Form"] = "form", ["Prowl"] = "stealth", ["Battle Stance"] = "form",
        ["Shadowmeld"] = "hide", ["Nature's Grasp"] = "defensive" }
    local function roleOf(spell) return roles[spell] end
    local paladin = { priority = {
        { spell = "Devotion Aura", kind = "buff" }, { spell = "Righteous Fury", kind = "buff" },
        { spell = "Blessing of Might", kind = "buff" }, { spell = "Seal of Righteousness", kind = "buff" },
        { spell = "Attack", target = true },
    }, priorities = { aoe = { { spell = "Blessing of Kings", kind = "buff" } } } }
    local set = BP.ClassBuffs(paladin, roleOf)
    t:ok(set["Blessing of Might"] and set["Seal of Righteousness"] and set["Devotion Aura"] and set["Righteous Fury"] and set["Blessing of Kings"], "a paladin: blessings, seal, aura and Righteous Fury")
    t:ok(not set["Attack"], "an attack isn't")
    local druid = { priority = {
        { spell = "Mark of the Wild", kind = "buff" }, { spell = "Thorns", kind = "buff" },
        { spell = "Dire Bear Form", kind = "buff" }, { spell = "Bear Form", kind = "buff" }, { spell = "Prowl", kind = "buff" },
        { spell = "Nature's Grasp", kind = "buff" }, { spell = "Wrath", target = true },
    }, priorities = { aoe = { { spell = "Bear Form", kind = "buff" } } },
        buffs = { "Omen of Clarity", { spell = "Travel Form" }, "Battle Stance", "Shadowmeld", "Ghost Wolf" } }
    set = BP.ClassBuffs(druid, roleOf)
    t:ok(set["Mark of the Wild"] and set["Thorns"] and set["Omen of Clarity"], "a druid: Mark of the Wild, Thorns, Omen of Clarity")
    t:ok(not set["Bear Form"] and not set["Dire Bear Form"] and not set["Travel Form"] and not set["Ghost Wolf"], "never a shapeshift")
    t:ok(not set["Prowl"] and not set["Shadowmeld"], "nor going hidden")
    t:ok(not set["Battle Stance"], "nor a stance")
    -- With the game's own roles (SpellRoles.lua), as the plan reads it.
    set = BP.ClassBuffs(druid)
    t:ok(set["Thorns"] and not set["Bear Form"] and not set["Prowl"], "the same with Flow's own list of roles")
    t:eq(BP.OtherKind(nil, nil, true), "buff", "a class buff filler is a buff")
    t:eq(BP.OtherKind("defensive", nil, set["Nature's Grasp"]), "utility", "a defence stays the fight's (Nature's Grasp, Blessing of Protection)")
    t:eq(BP.OtherKind(nil, nil, set["Bear Form"]), "other", "a form is no buff")
    -- Kept for each class plan: asked four times a second, read once.
    local first = BP.ClassBuffsNow(druid)
    t:ok(first["Thorns"] and BP.ClassBuffsNow(druid) == first, "the same table at the next ask")
    t:ok(BP.ClassBuffsNow(paladin) ~= first and BP.ClassBuffsNow(paladin)["Blessing of Might"], "another class plan has its own")
    t:ok(next(BP.ClassBuffsNow(nil)) == nil, "no class plan: none")
    -- On a button with only its jobs: the buffs and the cure, no form.
    local cands = { { step = { spell = "Purify" }, kind = "cure", score = 59 } }
    set = BP.ClassBuffs(paladin, roleOf)
    for i, spell in ipairs({ "Blessing of Might", "Seal of Righteousness", "Devotion Aura", "Righteous Fury" }) do
        cands[#cands + 1] = { step = { spell = spell, standby = true }, kind = BP.OtherKind(nil, nil, set[spell]), score = 20 - i * 0.01 }
    end
    local plan = BP.Allocate(cands, { { b = 1, kinds = BP.KindsOf({ "fight" }), only = true, fights = true, keyHeld = true },
        { b = 2, kinds = BP.KindsOf({ "rest", "buffs", "cures", "world" }), only = true } }, {})
    local on2 = {}
    for _, slot in ipairs(BP.SLOTS) do local s = plan[2][slot]; if s then on2[s.spell] = true end end
    t:ok(on2["Purify"] and on2["Blessing of Might"] and on2["Seal of Righteousness"] and on2["Devotion Aura"] and on2["Righteous Fury"], "a paladin's button 2 with Buffs and Only these jobs: Purify and all four buffs")
end)
