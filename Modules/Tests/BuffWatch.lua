-- Self-tests for 26.52.113's Flow Missing Buffs (Modules/Rotation/BuffWatch.lua): a buff that's off is shown whatever
-- the buttons are doing. Same harness as Modules/Tests.lua; anything they touch is put back.
--   "I'm not getting any of my flow buttons to show me to buff myself when my buffs fall off ... I'm not getting them
--    for my party members ... I have a bunch of other buff foods and scrolls in my bag"

local _, ns = ...
local with = ns.tests.With

local SLOTS = { "key", "shift", "ctrl", "alt", "more" }
local function idOf(s) return s.spell and ("spell:" .. s.spell) or s.item end
local function has(t, s, words, msg) t:ok(type(s) == "string" and s:find(words, 1, true) ~= nil, msg .. ": " .. tostring(s)) end

ns:Register("test", "missing buffs: a druid's buff is missing in every form, and the words say why the key waits", function(t)
    local H = ns.DruidBuffHeld
    if not H then return end
    t:eq(H({ caster = true }), nil, "in your own form nothing holds it")
    t:eq(H({ animal = true, form = "Cat Form" }), nil, "Cat Form, nobody near: the key may offer it, as before")
    has(t, H({ animal = true, stealthed = true, form = "Cat Form" }), "prowling", "prowling")
    has(t, H({ animal = true, hostile = true, form = "Cat Form" }), "enemy is targeted", "an enemy targeted")
    has(t, H({ form = "Travel Form" }), "Travel Form", "Travel Form, by its name")
    has(t, H({ inCombat = true, caster = true }), "fight", "a fight")
    for _, s in ipairs({ { caster = true }, { animal = true, stealthed = true }, { form = "Travel Form" } }) do
        t:eq(ns.DruidBuffNow(s), H(s) == nil, "the key's rule is the same answer")
    end
end)

ns:Register("test", "missing buffs: a rotation's rule says missing apart from why a press waits (every class)", function(t)
    local E, BB, A = ns.rotation, ns.buffButton, ns.api
    local off, held = true, "you're prowling: casting it would show you"
    local rule = E.KeepRule{ spell = "Test Ward", held = function() return held end, missing = function() return off end }
    t:eq(rule.kind, "buff", "a buff's rule")
    t:eq(rule.when({}), false, "held: the key doesn't offer it")
    held = nil
    t:eq(rule.when({}), true, "not held: it does")
    off = false
    t:eq(rule.when({}), false, "on you: nothing")
    off, held = true, "you're in a fight"
    t:eq(E.HeldInFight({ inCombat = true }), "you're in a fight", "a class without forms waits for the fight only")
    t:eq(E.HeldInFight({}), nil, "and out of one for nothing")
    with(E, "Knows", function() return true end, function() with(E, "Ready", function() return true end, function() with(A, "Buff", function() return false, 0 end, function()
        local rows = BB.BuffRows({ priority = { rule } }, {})
        local list = ns.buffWatch.Yours(rows)
        t:eq(#list, 1, "held or not, it's missing")
        t:eq(list[1] and list[1].held, "you're in a fight", "with the reason")
        has(t, BB.BuffRowText(rows[1]), "you're in a fight", "and the diagnostics name it")
        t:ok(BB.BuffRowText(rows[1]):find("its rule says", 1, true) == nil, "not \"its rule says not here\"")
        -- Prowl, Nature's Grasp: for a moment, not kept up, so never "missing".
        rows = BB.BuffRows({ priority = { { kind = "buff", spell = "A Moment", when = function() return true end } } }, {})
        t:eq(#ns.buffWatch.Yours(rows), 0, "a buff for the moment isn't missing")
    end) end) end)
    -- Every buff kept up in the rotations Flow comes with is written so; these are for a moment.
    local MOMENT = { ["Prowl"] = true, ["Nature's Grasp"] = true }
    local n = 0
    for class, def in ns:Each("rotation") do
        for _, r in ipairs(def.priority or {}) do
            if r.kind == "buff" and r.spell and not BB.OnAction(r) and not MOMENT[r.spell] then
                n = n + 1
                t:ok(type(r.missing) == "function", tostring(class) .. ": " .. r.spell .. " says when it's missing")
            end
        end
    end
    t:ok(n > 0, "some were looked at")
end)

ns:Register("test", "missing buffs: the one reason it isn't on a key, for each thing that used to hide it", function(t)
    local W = ns.buffWatch
    local key, alt = { b = 4, slot = "key", up = true }, { b = 4, slot = "alt", up = true }
    t:eq(W.KeyWhy({ press = key, ready = true }), nil, "on a key you see: no icon needed")
    has(t, W.KeyWhy({ press = { b = 4, slot = "key", up = false }, ready = true, quiet = true }), "left it alone", "30 seconds unpressed: the button went, the icon stays")
    has(t, W.KeyWhy({ press = alt, held = "you're prowling: casting it would show you", ready = true }), "prowling", "prowling")
    has(t, W.KeyWhy({ press = alt, ready = true, onKey = "Eat: Fish" }), "Eat: Fish has button 4's key", "something else on the key")
    has(t, W.KeyWhy({ press = alt, ready = true, drops = "Cat Form", onKey = "x" }), "takes you out of Cat Form", "it would drop your form")
    has(t, W.KeyWhy({ ready = false }), "can't be cast", "no mana, a cooldown")
    has(t, W.KeyWhy({ ready = true, waits = "food has the key for now" }), "food has the key", "the plan's own words")
    has(t, W.KeyWhy({ ready = true, noJob = true }), "Buffs job", "no button does buffs")
    t:ok(W.KeyWhy({ ready = true }) ~= nil, "there's always a reason")
end)

ns:Register("test", "missing buffs: its press is found where the plan put it, a step out in the world on the key or not", function(t)
    local W = ns.buffWatch
    local e = { id = "own:Thorns", kind = "own", spell = "Thorns" }
    local world = { [4] = { key = { item = "item:77" }, alt = { spell = "Thorns", unit = "player" } } }
    local p = W.PressOf(e, world, SLOTS, idOf, { [4] = true })
    t:eq(p and p.slot, "alt", "its own press, beside the world's step")
    t:eq(W.PressWord(p, "F"), "Alt F", "said shortly")
    t:eq(W.PressWord(p, nil), nil, "a button without a key has no word")
    t:eq(W.PressOf(e, { [2] = { shift = { spell = "Thorns" } }, [3] = { key = { spell = "Thorns" } } }, SLOTS, idOf, {}).b, 3, "a key before a modifier")
    t:eq(W.PressOf(e, { [2] = { key = { spell = "Thorns", unit = "party1" } } }, SLOTS, idOf, {}), nil, "a press for someone else isn't yours")
    t:ok(W.PressOf({ kind = "group", spell = "Thorns" }, { [2] = { key = { spell = "Thorns", unit = "party1" } } }, SLOTS, idOf, {}) ~= nil, "it's theirs")
    t:eq(W.PressOf(e, {}, SLOTS, idOf, {}), nil, "on no button")
end)

ns:Register("test", "missing buffs: your group's come with the name, in Cat and Bear Form too", function(t)
    local W, E = ns.buffWatch, ns.rotation
    local mark, thorns = { spell = "Mark", who = function() return true end }, { spell = "Spikes", who = function(u) return u.tank end }
    local list = { mark, thorns }
    local units = { { name = "Ada", guid = "a" }, { name = "Bo", guid = "b", tank = true }, { name = "Cy", guid = "c" } }
    local peopleWas = W.people
    W.people = {}
    local reads = 0
    with(E, "Knows", function() return true end, function()
        local lacks = W.ReadGroup(list, units, 10, function(u, rule) reads = reads + 1; return u.name == "Ada" and rule == mark end)
        t:eq(reads, 4, "each one asked once for what they'd get")
        local out = W.Group(list, lacks, "you're in a form")
        t:eq(#out, 2, "one entry a spell")
        t:eq(W.Label(out[1]), out[1].who[1] .. " +1", "the first name and how many more")
        t:eq(W.Label(out[2]), "Bo", "or the one name")
        t:eq(out[2].held, "you're in a form", "why the key can't, with it")
        local big = {}
        for i = 1, 40 do big[i] = { name = "r" .. i, guid = "r" .. i } end
        reads = 0
        W.ReadGroup({ mark }, big, 10, function() reads = reads + 1; return true end)
        t:eq(reads, W.PEOPLE, "a raid takes turns: a few people a second")
        W.ReadGroup({ mark }, {}, 10, function() return true end)
        t:eq(next(W.people), nil, "who left the group is forgotten")
    end)
    W.people = peopleWas
    -- The key's gate for the group.
    t:eq(E.GroupCan({ held = function() return nil end, canCast = function() return false end }), true, "the class's own words come before the caster-form rule")
    t:eq(E.GroupCan({ held = function() return "you're prowling" end }), "you're prowling", "held: the words")
    t:eq(E.GroupHeld({}, true, {}, false, "you're prowling"), "you're prowling", "and the group's line says them")
    t:eq(E.GroupHeld({}, true, {}, false, true), nil, "Cat or Bear Form: nothing holds it")
end)

ns:Register("test", "missing buffs: a buff item is known by its own words, and once used it counts as on", function(t)
    local BI = ns.buffItems
    t:eq(BI.BuffUse({ "Call of the Raptor", "Use: Increases your Agility by 12 for 30 min. (1 Sec Cooldown)" }), 30, "Call of the Raptor, filed as something else")
    t:eq(BI.BuffUse({ "Use: Increases Armor by 250 for 1 hour." }), 60, "an hour")
    t:eq(BI.BuffUse({ "Use: Increases your Strength by 60 for 15 sec." }), nil, "for one fight: no")
    t:eq(BI.BuffUse({ "Use: Increases Fishing skill by 75 for 10 min." }), nil, "a skill: no")
    t:eq(BI.BuffUse({ "Equip: Increases your Agility by 12 for 30 min." }), nil, "worn: no")
    t:eq(BI.BuffUse({ "Use: Restores 100 health over 20 sec." }), nil, "food: no")
    t:eq(BI.BuffUse(nil), nil, "no tooltip yet")
    local store = { used = {}, seen = {} }
    local it = { spell = "Raptor's Call", minutes = 30 }
    t:eq(BI.ItemBuffOn(it, false, 100, store), false, "never used: off")
    store.used["Raptor's Call"] = 100
    t:eq(BI.ItemBuffOn(it, false, 100 + 29 * 60, store), true, "used, and its buff goes by another name: on for its time")
    t:eq(BI.ItemBuffOn(it, false, 100 + 31 * 60, store), false, "then off")
    t:eq(BI.ItemBuffOn(it, true, 200, store), true, "seen by its name")
    t:eq(BI.ItemBuffOn(it, false, 210, store), false, "then the game's list is the answer: gone is gone")
    t:eq(BI.ItemBuffOn({ spell = "Elixir" }, false, 200, store), false, "an elixir as before")
end)

ns:Register("test", "missing buffs: what you carry, one icon a kind, moving or not", function(t)
    local BI, W = ns.buffItems, ns.buffWatch
    local items = { { id = 1, sub = 5, name = "Fish", spell = "Food", rank = 1 }, { id = 2, sub = 4, name = "Scroll of Agility", spell = "Agility", rank = 1 },
                    { id = 3, sub = 2, name = "Call of the Raptor", spell = "Raptor", minutes = 30, rank = 1 } }
    local on = {}
    local out = BI.MissingOf(items, function(it) return on[it.id] end, false, nil, false)
    t:eq(#out, 2, "the food, and the first of the rest")
    t:eq(out[1] and out[1].kind, "food", "food first")
    t:eq(out[2] and out[2].more, 1, "and how many more")
    on[2] = true
    out = BI.MissingOf(items, function(it) return on[it.id] end, true, nil, false)
    t:eq(#out, 1, "fed, the scroll on: one left")
    t:eq(out[1] and out[1].it.id, 3, "the tooltip-only item")
    on[3] = true
    t:eq(#BI.MissingOf(items, function(it) return on[it.id] end, true, nil, false), 0, "all on: nothing")
    local list = W.Items({ { kind = "food", it = items[1], more = 0 }, { kind = "item", it = items[3], more = 0 } }, nil, true, true)
    has(t, list[1].held, "standing still", "food while you move: still there, with why")
    t:eq(list[2].held, nil, "a scroll can be used running")
    has(t, W.Items({ { kind = "item", it = items[3] } }, nil, false, false)[1].held, "waits for a fight", "no fight near: there, with why")
end)

ns:Register("test", "missing buffs: the icon stays until the buff is on, and the changes are written down", function(t)
    local W = ns.buffWatch
    local st, log = {}, {}
    local e = { id = "own:Thorns", kind = "own", spell = "Thorns", why = "you're prowling" }
    for now = 0, 600, 10 do
        local list = W.Faces({ e })
        t:ok(#list == 1, "shown at " .. now .. " s")
        W.Follow(st, log, { e }, { [e.id] = true }, nil, now, "12:00")
    end
    t:eq(st[e.id].off, 0, "off since the first look")
    t:eq(st[e.id].shown, 0, "shown since then too, ten minutes on")
    t:eq(st[e.id].secs["you're prowling"], 600, "and the time that reason held it")
    t:eq(#log, 2, "one line for off, one for the reason, not one a second")
    e.why = nil
    t:eq(#(W.Faces({ e })), 0, "on a key you see: not twice")
    W.Follow(st, log, { e }, {}, nil, 610, "12:10")
    W.Follow(st, log, {}, {}, nil, 620, "12:10")
    t:eq(next(st), nil, "on again: forgotten")
    has(t, log[#log], "on again after 620 s", "and said")
    for i = 1, 40 do W.Follow(st, log, { { id = "x" .. i, kind = "own", spell = "x" .. i, why = "y" } }, {}, nil, i, "") end
    t:ok(#log <= W.LOG, "the list stays short")
    local many = {}
    for i = 1, 9 do many[i] = { id = "m" .. i, why = "y" } end
    local list, more = W.Faces(many)
    t:eq(#list, W.MAX, "no more than fit")
    t:eq(more, 3, "the rest counted")
end)

ns:Register("test", "missing buffs: hidden in a fight, dead, on a flight, or turned off, and never else", function(t)
    local W = ns.buffWatch
    t:eq(W.HiddenWhy({ on = true }), nil, "else they stand")
    has(t, W.HiddenWhy({ on = true, combat = true }), "fight", "a fight")
    has(t, W.HiddenWhy({ on = true, dead = true }), "dead", "dead")
    has(t, W.HiddenWhy({ on = true, taxi = true }), "flight", "a flight")
    has(t, W.HiddenWhy({ on = false }), "turned off", "off")
    local tip = select(2, W.TipOf({ kind = "own", spell = "Thorns", word = "Alt F", drops = "Cat Form", why = "Eat: Fish has button 4's key" }))
    has(t, table.concat(tip, " "), "Press Alt F", "the tooltip has the press")
    has(t, table.concat(tip, " "), "takes you out of Cat Form", "and that it drops your form")
end)

ns:Register("test", "click: the two missing buffs settings, on as they come", function(t)
    ns.db.screen = ns.db.screen or {}
    local W, S = ns.buffWatch, ns.db.screen
    local a, b = S.missingBuffs, S.missingItems
    with(W, "Look", function() end, function()
        S.missingBuffs, S.missingItems = nil, nil
        t:ok(W.On() and W.ItemsOn(), "both on")
        t:runs("the tick off", W.Set, false); t:runs("the items' tick off", W.SetItems, false)
        t:ok(not W.On() and not W.ItemsOn(), "off")
        t:runs("and on", W.Set, true); t:runs("the items' on", W.SetItems, true)
        t:ok(W.On() and W.ItemsOn(), "on again")
    end)
    S.missingBuffs, S.missingItems = a, b
end)

ns:Register("test", "missing buffs: the icons draw, with a tooltip, and let your clicks through", function(t)
    local W = ns.buffWatch
    local list = { { id = "own:a", kind = "own", spell = "Thorns", word = "Alt F", why = "x" }, { id = "group:b", kind = "group", spell = "Thorns", who = { "Ada", "Bo" }, why = "x" } }
    t:runs("drawn", W.Draw, list, 0)
    t:ok(W.frame and W.frame:IsShown(), "there")
    t:eq(W.faces[1].label:GetText(), "Alt F", "the press under yours")
    t:eq(W.faces[2].label:GetText(), "Ada +1", "the name under theirs")
    if W.faces[1].IsMouseClickEnabled then t:ok(W.faces[1]:IsMouseClickEnabled() ~= true, "a click goes through") end
    t:runs("the tooltip", W.faces[2]:GetScript("OnEnter"), W.faces[2])
    t:runs("and away", W.faces[2]:GetScript("OnLeave"), W.faces[2])
    t:runs("the lines", W.Lines)
    t:runs("gone", W.Draw, {}, 0)
    t:ok(not W.frame:IsShown(), "nothing missing: nothing on screen")
    t:runs("a real look", W.Look)
end)

ns:Register("test", "missing buffs: a whole look, from a buff that's off to its icon and its line in the diagnostics", function(t)
    local W, E, BB, BI, BP, A = ns.buffWatch, ns.rotation, ns.buffButton, ns.buffItems, ns.buttonPlan, ns.api
    local S = { W.entries, W.state, W.log, W.hidden, W.stale }
    W.entries, W.state, W.log = {}, {}, {}
    local rows = { { spell = "Thorns", known = true, on = false, missing = true, ready = true, held = "you're prowling: casting it would show you" } }
    local buffs, plan = {}, { { key = { spell = "Wrath" }, alt = { spell = "Thorns", unit = "player" } } }
    with(W, "HiddenWhy", function() return nil end, function() with(E, "Definition", function() return { priority = {} } end, function()
    with(A, "Buffs", function() return buffs end, function() with(BB, "BuffRows", function() return rows end, function()
    with(BI, "Missing", function() return {} end, function() with(BP, "Plan", function() return plan, {} end, function()
        t:runs("a look", W.Look)
        local f = W.faces[1]
        t:ok(f and f:IsShown() and f.entry and f.entry.spell == "Thorns", "its icon is up")
        local text = table.concat(W.Lines(), "\n")
        has(t, text, "Thorns: off", "the diagnostics have it")
        has(t, text, "not on a key: you're prowling", "with the reason")
        buffs, rows = nil, {}
        t:runs("the game hides your buffs", W.Look)
        t:ok(W.faces[1].entry ~= nil, "nothing is called on or off by a list Flow can't read: it stays")
        buffs = {}
        t:runs("it's on", W.Look)
        t:ok(W.faces[1].entry == nil or W.faces[1].entry.sample, "and its icon goes")
    end) end) end) end) end) end)
    W.entries, W.state, W.log, W.hidden, W.stale = S[1], S[2], S[3], S[4], S[5]
    t:runs("back to your own", W.Look)
end)
