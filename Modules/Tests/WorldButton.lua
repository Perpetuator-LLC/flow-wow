-- Self-tests for whose button a step is (26.52.54: Modules/Rotation/StepPress.lua), from 24 Dec on 26.52.52:
--   "I moved my fourth button, F, to cast for fishing ... after it casts, button 1 is what I have to hit to reel it in"
--   -> SP.Owner, X:Current(b), BP.Plan: every kind of step on the button with its job, 1 to 4, and on button 1 with nobody's
--   F with the lure on it, seven presses, "sent nothing" -> SP.Attrs' target-slot, Au.AfterWords
-- Same harness as Modules/Tests.lua. Flow's own functions are stood in for, never the game's; no secure button is pressed.

local _, ns = ...
local with = ns.tests.With

-- The kinds in one order, the same at every run (pairs has none: 26.52.58).
local KINDS = { "look", "reel", "gather", "clear", "target", "click", "equip", "item", "spell" }
-- One of each kind of step, as Actions.lua, MoneyMode.lua and BuffItems.lua make them.
local function steps()
    return {
        reel = { type = "interact", label = "Press when the bobber splashes", urgent = true },
        look = { type = "look", label = "Target Lolo the Lookout" },
        gather = { type = "interact", label = "Gather (stand next to it and press)" },
        clear = { type = "clear", label = "Clear your target", urgent = true },
        target = { type = "target", unit = "nameplate4", label = "Target Injured Deathguard", urgent = true },
        click = { type = "click", button = UIParent, label = "Make 4" },
        equip = { type = "equip", equipSlot = 11, tipItem = 2933, label = "Equip Test Ring", before = function() end },
        item = { type = "item", item = "item:6530", targetSlot = 16, label = "Put Nightcrawlers on your pole" },
        spell = { type = "spell", spell = "Fishing", unit = "player", label = "Cast your line" },
    }
end

-- Flow with these buttons: jobs = { [b] = { "fight", ... } }, keys = { [b] = "F" } (button 1 always has one); fn runs in it.
-- world: what the first of the Flow Actions gives; cands: the plan's other candidates; pins: spells you gave presses.
local function set(jobs, keys, o, fn)
    local J, BP, X, BB = ns.buttons, ns.buttonPlan, ns.actions, ns.buffButton
    o = o or {}
    local map = { v = 3, count = #jobs, btn = {} }
    for b, list in ipairs(jobs) do
        map.btn[b] = { jobs = {}, only = true }
        for _, job in ipairs(list) do map.btn[b].jobs[job] = true end
    end
    local first = ns:Get("action", "loot:corpse")
    local get, homes = first.get, BP.homes
    first.get = function() return o.world end
    BP.homes = { sig = nil, byForm = {} }
    local ok, err = pcall(function()
        with(J, "Map", function() return map end, function()
        with(J, "KeyOf", function(b, n) return n ~= 2 and (keys[b] or (b == 1 and "Q")) or nil end, function()
        with(J, "LookHost", function() return o.host end, function()
        with(BB, "Fishes", function() return o.selfFishes == true end, function()
        with(X, "FishOnTarget", function() return o.selfFishes ~= true end, function()
        with(BP, "Candidates", function() return { unpack(o.cands or {}) } end, function()
        with(BP, "PinsNow", function() return o.pins end, function()
            BP.Invalidate()
            fn(function(b)
                BP.Invalidate()
                local s = b == 1 and X:Current() or nil
                if b ~= 1 then s = (BP.Plan(false, false)[b] or {}).key end
                return s
            end)
        end) end) end) end) end) end) end)
    end)
    first.get, BP.homes = get, homes
    BP.Invalidate()
    if not ok then error(err, 0) end
end

local KEYS = { "Q", "E", "R", "F" }
-- The player's: Fight on Q and E, heals on R, Cures, Buffs, Rest and Out in the world on F.
local MINE = { { "fight" }, { "fight" }, { "heal" }, { "cures", "buffs", "rest", "world" } }

ns:Register("test", "world button: whose a step is, by its job: the first of its buttons with a key, else button 1", function(t)
    local SP = ns.stepPress
    local all = steps()
    local keyed = function(b) return b ~= 3 end
    local function at(list, s, host) return SP.OwnerOf(list, s, keyed, host) end
    for _, name in ipairs(KINDS) do
        local s = all[name]
        t:eq(at({ 1 }, s), 1, name .. ": button 1's job"); t:eq(at({ 2 }, s), 2, name .. ": button 2's"); t:eq(at({ 4 }, s), 4, name .. ": button 4's")
        t:eq(at({}, s), 1, name .. ": nobody's: button 1"); t:eq(at({ 2, 4 }, s), 2, name .. ": on two: the first, each time")
        t:eq(at({ 1, 4 }, s), 1, name .. ": button 1 and 4: button 1"); t:eq(at({ 3, 4 }, s), 4, name .. ": the first of them with a key")
    end
    t:eq(at({ 3 }, all.reel), 1, "no key on its button: nothing to reel in with there, so button 1")
    t:eq(at({ 3 }, all.spell), 3, "a spell can be clicked: button 3 without a key")
    t:eq(at({ 4 }, all.reel, 4), 1, "its key is Flow Look's: button 1 reels in")
    t:eq(at({ 4 }, all.spell, 4), 4, "but a spell goes on its Shift, Ctrl or Alt")
    t:eq(ns:Get("action", "buff:camp").job, "rest", "the campfire is Rest's")
end)

ns:Register("test", "world button: every kind of step is on the button with Out in the world, 1 to 4, and only there", function(t)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or ns.db.actions.enabled == false then return end
    local all = steps()
    for _, name in ipairs(KINDS) do
        local s = all[name]
        for owner = 0, 4 do
            local jobs = { { "fight" }, { "heal" }, { "buffs" }, { "cures" } }
            if owner > 0 then table.insert(jobs[owner], "world") end
            local want = owner == 0 and 1 or owner
            set(jobs, KEYS, { world = s }, function(on)
                for b = 1, 4 do
                    local got = on(b)
                    if b == want then t:ok(got == s, string.format("%s, the job on %d: button %d has it (%s)", name, owner, b, ns.stepPress.Words(got)))
                    else t:ok(got ~= s, string.format("%s, the job on %d: not button %d", name, owner, b)) end
                end
            end)
        end
    end
end)

-- "move looting to F too - all of the things, skinning etc": Flow's own steps for a kill, not stand-ins.
ns:Register("test", "world button: looting and skinning your kills are F's too, and every Flow Action has a button job", function(t)
    local X = ns.actions
    ns:Each("action", function(key, a)
        t:ok(a.job == nil or ns:Get("buttonJob", a.job) ~= nil, tostring(key) .. " names a job there is: " .. tostring(a.job))
    end)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or ns.db.actions.enabled == false then return end
    local loot, skin = ns:Get("action", "loot:corpse"), ns:Get("action", "gather:corpse")
    local dead = { dead = true, guid = "Creature-0-0-0-0-1-FlowTest", name = "Boar", hasLoot = true }
    local ctx = { lootTarget = dead, corpseLines = { X.CORPSE_LINES[1].text }, corpseRed = {}, hasProf = function() return true end, inRange = true }
    local cands = { { step = { spell = "Thorns", kind = "buff", unit = "player" }, kind = "buff", score = 75, due = true, from = "buff", now = "soft" } }
    local function ask(what, verb)
        with(ns.db.actions, "loot", true, function() with(ns.db.actions, "skin", true, function()
            local at
            with(X, "Context", function() return ctx end, function()
                for b = 1, 4 do
                    with(ns.stepPress, "Owner", function() return 4 end, function()
                        local s = X:Current(b)
                        if s and s.label and s.label:find(verb, 1, true) then
                            at = (at and at .. "," or "") .. b
                            t:eq(ns.stepPress.Command(s), "INTERACTTARGET", what .. ": the key is the game's Interact")
                            t:ok(s.urgent, what .. ": before a buff that's due")
                        end
                    end)
                end
            end)
            t:eq(at, "4", what .. ": button 4 and no other")
        end) end)
    end
    if loot and skin then
        ask("looting", "Loot Boar")
        dead.hasLoot = false
        ask("skinning", "Skin Boar")
    end
    set(MINE, KEYS, { world = { type = "interact", label = "Loot Boar", urgent = true }, cands = cands }, function(on)
        t:ok(on(4) and on(4).label == "Loot Boar" and on(1) == nil, "Thorns due after the kill: F loots first, Q nothing")
    end)
    local tip = ns:Get("buttonJob", "world") and ns:Get("buttonJob", "world").tip or ""
    for _, word in ipairs({ "looting", "skinning", "herbs", "ore", "reeling in", "quest items", "things to use" }) do t:ok(tip:find(word, 1, true) ~= nil, "the job's tip names " .. word) end
    -- Buttons 2 to 4 look again at once when a fight ends, a target changes, a corpse is emptied.
    with(ns.extraButtons, "pokeNow", nil, function() with(ns.buffButton, "pokeNow", nil, function()
        ns.extraButtons.Poke()
        t:ok(ns.extraButtons.pokeNow == true and ns.buffButton.pokeNow == true, "the press right after a kill is for the corpse")
    end) end)
end)

ns:Register("test", "world button: your line is out: F reels in, whatever is due, and Q shows nothing of it", function(t)
    if InCombatLockdown() or UnitIsDeadOrGhost("player") or ns.db.actions.enabled == false then return end
    local BP, X, SP = ns.buttonPlan, ns.extraButtons, ns.stepPress
    local thorns = { spell = "Thorns", kind = "buff", unit = "player" }
    local cure = { spell = "Remove Curse", kind = "dispel", unit = "player", onYou = true }
    local food = { item = "item:6290", kind = "heal", rest = true }
    local cands = {
        { step = thorns, kind = "buff", score = 75, due = true, from = "buff", now = "soft" },
        { step = cure, kind = "cure", score = 86, due = true, from = "cure", now = "soft" },
        { step = food, kind = "food", score = 88, due = true, from = "rest", now = true },
    }
    local reel = steps().reel
    set(MINE, KEYS, { world = reel, cands = cands }, function(on)
        t:ok(on(4) == reel, "a buff, a cure and food due: F still reels in")
        t:ok(on(1) == nil, "Q: Fight only, nothing of it")
        for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do t:ok(BP.Plan(false, false)[4][slot] ~= reel, "not on its " .. slot) end
        t:ok(on(2) ~= reel and on(3) ~= reel, "nor on E or R")
    end)
    -- Every press some spell's own, so the food would take the key: not from a line that's out.
    local buttons = { { b = 4, kinds = BP.KindsOf({ "rest", "world" }), pinned = { shift = thorns, ctrl = cure, alt = { spell = "A" }, more = { spell = "B" } } } }
    local world = { step = reel, kind = "world", score = 200, due = true, from = "route", now = true, to = 4 }
    local plan, _, waits = BP.Allocate({ world, cands[3] }, buttons, {}, {})
    t:ok(plan[4].key == reel and waits[BP.Id(food)] ~= nil, "no press free: the food waits, F reels in")
    -- A spell you gave F's key: aside while it's urgent, and nowhere else; not for a herb.
    local mine = { spell = "Travel Form" }
    set(MINE, KEYS, { world = reel, pins = { [4] = { key = mine } } }, function(on) t:ok(on(4) == reel, "your own spell on F's key: reeling in comes first") end)
    set(MINE, KEYS, { world = steps().gather, pins = { [4] = { key = mine } } }, function(on)
        t:ok(on(4) == mine, "a herb beside you: your own spell stays on the key")
        t:ok(on(1) == nil, "and the herb isn't button 1's either")
    end)
    -- Between two casts the lure and the next cast come before the buff too.
    set(MINE, KEYS, { world = steps().spell, cands = cands }, function(on) t:eq(on(4) and on(4).spell, "Fishing", "then F casts again") end)
    -- Up while it's out, and it never goes quiet.
    local why, ids = X.DueWhy({ reel }, false, false)
    t:ok(type(why) == "string" and why:find("bobber", 1, true) ~= nil and ids == nil, "F is on screen for it, for as long as it's out: " .. tostring(why))
    t:ok(X.KeyAgrees(reel, nil, SP.Text(reel)) and not X.KeyAgrees(reel, { spell = "Thorns" }, "Thorns@player"), "its icon shows it only while its key does it")
    t:eq(X.StepWords(reel), "Press when the bobber splashes", "and says so under the icon"); t:eq(X.StepWords(thorns), "", "a buff has no words there, as before")
end)

ns:Register("test", "world button: Flow's own set-ups fish as they did, and the self button fishes when that's ticked", function(t)
    local SP, J = ns.stepPress, ns.buttons
    local fish = steps().reel
    fish.fish = true
    for n = 1, 4 do
        for _, role in ipairs({ "dps", "heal" }) do
            local jobs = {}
            for b = 1, n do
                jobs[b] = {}
                for job in pairs(J.Default(n, role)[b].jobs) do table.insert(jobs[b], job) end
            end
            set(jobs, KEYS, {}, function() t:eq(SP.Owner("world", fish), 1, string.format("%d button(s), %s: button 1 reels in", n, role)) end)
            if n > 1 then set(jobs, KEYS, { selfFishes = true }, function()
                t:eq(SP.Owner("world", fish), 2, "\"Fishing on the self button\": button 2")
                t:eq(SP.Owner("world", steps().gather), 1, "a herb is still button 1's")
            end) end
        end
    end
end)

ns:Register("test", "world button: what a key does for each kind of step, the same on every button", function(t)
    local SP, C, X, EP = ns.stepPress, ns.cast, ns.extraButtons, ns.emptyPress
    local all = steps()
    t:eq(SP.Command(all.reel), "INTERACTTARGET", "reel in: the game's Interact"); t:eq(SP.Command({ type = "sit" }), "SITORSTAND", "by a campfire: Sit/Stand")
    for _, name in ipairs({ "clear", "target", "click", "equip", "item", "spell" }) do t:eq(SP.Command(all[name]), nil, name .. ": a click on the button") end
    t:eq(SP.Command({ type = "wait" }), nil, "stay sitting: a press does nothing"); t:eq(C.KeyCommandFor(all.reel, true), "INTERACTTARGET", "button 1 asks the same")
    local a = SP.Attrs(all.clear)
    t:ok(a.type == "target" and a.unit == "none", "clear: the game's target button on nobody")
    a = SP.Attrs(all.target); t:ok(a.type == "target" and a.unit == "nameplate4", "target: the quest's person")
    a = SP.Attrs(all.click); t:ok(a.type == "click" and a.clickbutton == UIParent, "click: that button")
    for _, name in ipairs({ "reel", "equip" }) do t:eq(SP.Attrs(all[name]).type, false, name .. ": nothing for the mouse to cast") end
    a = SP.Attrs(all.item)
    t:ok(a.type == "item" and a["target-slot"] == 16, "a lure goes on your main hand")
    -- Buttons 3 and 4: the key, its other name, and a press; the slot was never there, so the game waited for a click.
    local at = X.Attrs({ all.item, { item = "item:2862", targetSlot = 17 }, all.clear }, function(s) return s.unit end, "")
    t:ok(at["target-slot"] == 16 and at["*target-slot-" .. EP.KEY] == 16, "on button 3 or 4 too")
    t:ok(at["shift-item1"] == "item:2862" and at["shift-target-slot1"] == 17, "a stone on Shift: the off hand")
    t:eq(at["alt-type1"], EP.OFF, "an empty press still does nothing")
    t:eq(X.Attrs({ all.reel }, function() end, "")["type"], EP.OFF, "reeling in: a click of the mouse does nothing, not the last spell")
    t:eq(X.PressAttrs({ item = "item:2862", targetSlot = 17 }, true)["target-slot"], 17, "a click on the small icon as well")
    t:eq(select(4, ns.careKeys.Attributes(all.item)), 16, "button 2's presses"); t:eq(select(4, C.SlotAttributes(all.item)), 16, "button 1's presses")
    t:eq(ns.careKeys.SlotAttrs("carealt", "item", "item:2862", nil, "", 17)["*target-slot-carealt"], 17, "written on it")
    -- Reeling in and gathering are the same press, the game's Interact; no other kind reads as another, so a change is
    -- always written. Each is held against every other, so the order they come in can't matter (it passed or failed by
    -- which of the two came first).
    t:eq(SP.Text(all.reel), SP.Text(all.gather), "reel in and gather: one press, nothing to write between them")
    for i, name in ipairs(KINDS) do
        for j = i + 1, #KINDS do
            local other = KINDS[j]
            if not (name == "reel" and other == "gather") then
                t:ok(SP.Text(all[name]) ~= SP.Text(all[other]), name .. " and " .. other .. " read differently: " .. SP.Text(all[name]))
            end
        end
    end
    local count = 0
    for _ in pairs(all) do count = count + 1 end
    t:eq(count, #KINDS, "every kind of step is in the list these tests go through")
end)

ns:Register("test", "world button: a fight begins: no key is left on the game's Interact or Sit", function(t)
    local X, SP, BB = ns.extraButtons, ns.stepPress, ns.buffButton
    local list = { [3] = {}, [4] = { flowCommand = "INTERACTTARGET", flowText = "step:interact|-" } }
    t:ok(X.ForgetCommands(list) and list[4].flowCommand == nil, "F's key is put back to a click")
    t:eq(list[4].flowText, nil, "and is set anew after the fight, also when the step is the same")
    t:ok(not X.ForgetCommands(list), "and once is enough")
    for _, s in ipairs({ { spell = "Claw", kind = "damage" }, { item = "item:858", type = "item", kind = "emergency" }, { spell = "Regrowth", kind = "heal" } }) do
        t:eq(SP.Command(s), nil, "nothing a fight puts on a key is a game command")
    end
    if InCombatLockdown() then
        t:eq(BB.KeyCommand(), nil, "button 2 in a fight: a click")
        for _, btn in pairs(X._Buttons()) do t:eq(btn.flowCommand, nil, "and buttons 3 and 4") end
    end
end)

ns:Register("test", "world button: the campfire sits you down on the button with Rest", function(t)
    local BB = ns.buffButton
    local a = ns:Get("action", "buff:camp")
    local get = a.get
    local sit = { type = "sit", urgent = true, label = "Sit by the campfire" }
    a.get = function() return sit end
    local ok, err = pcall(function()
        local function whose(jobs, keys)
            local got
            sit.to = nil
            set(jobs, keys, {}, function() got = BB._PickCamp({}) end)
            return got and got.to or 1
        end
        t:eq(whose(MINE, KEYS), 4, "Rest on F: F sits you")
        t:eq(whose({ { "fight", "world" }, { "rest", "buffs" } }, KEYS), 2, "two buttons: button 2, as before")
        t:eq(whose({ { "fight", "world" }, { "rest", "buffs" } }, {}), 1, "button 2 with no key: Flow's key, as before")
        t:eq(whose({ { "fight", "rest" }, { "buffs" } }, KEYS), 1, "Rest on button 1: button 1")
        local BP = ns.buttonPlan
        sit.to = 4
        local plan = BP.Allocate({ { step = sit, kind = "food", score = 50, due = true, from = "camp", now = true, to = 4 } },
            { { b = 2, kinds = BP.KindsOf({ "rest" }) }, { b = 4, kinds = BP.KindsOf({ "rest" }) } }, {})
        t:ok(plan[4].key == sit and plan[2].key == nil, "in the plan too: that button's key and no other")
    end)
    a.get = get
    if not ok then error(err, 0) end
end)

ns:Register("test", "press log: what came of an item: equipped, on your weapon, or still waiting for a click", function(t)
    local Au = ns.audit
    t:eq(Au.AfterWords(true, false, false), "the game waits for you to click what it goes on, nothing on your weapon", "a lure with nowhere to go says so")
    t:eq(Au.AfterWords(false, false, true), "your weapon has a temporary enchant", "a lure that went on")
    t:eq(Au.AfterWords(false, true, nil), "it's equipped", "the pole: \"sent nothing\", and it's on")
    t:eq(Au.AfterWords(nil, nil, nil), nil, "nothing to say")
    local line = Au.PressLine({ at = "12:12:19", b = 4, press = "LeftButton", icon = "item:6530", type = "item", set = "item:6530", slot = 16, speed = 0, after = "it's equipped" })
    t:ok(line:find("slot 16", 1, true) and line:find("then: it's equipped", 1, true), "the kept line has both: " .. line)
    line = Au.PressLine({ at = "12:13:34", b = 4, press = "LeftButton", words = "Clear your target", type = "target", speed = 0 })
    t:ok(line:find("icon Clear your target", 1, true) ~= nil, "a step with no spell is named: " .. line)
end)
