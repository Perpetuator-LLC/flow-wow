-- Self-tests for which of button 1's modifier presses are bound (0.35.942: Rotation/Cast.lua
-- C.BoundSlots, C.KeysStale, C.KeyFaults, C.CheckKeys). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)). No game function is stood in for (CLAUDE.md: it would taint the Flow
-- key): the pure functions take what the game would say as a plain function of the test's own.
--
-- "I was just in combat casting and it would not cast my shift + bind on button 1." The pulls before it
-- began in Travel Form, with nothing on Shift or Ctrl + Shift, so those two keys were left unbound; the
-- change to Cat Form mid-fight put Ferocious Bite and Rip on the button with no key to press them.

local _, ns = ...

-- The druid's forms as the game orders them, and what a fight gives each (as /flow key test listed it).
local FORMS = { { name = "Bear Form", index = 1 }, { name = "Aquatic Form", index = 2 }, { name = "Cat Form", index = 3 }, { name = "Travel Form", index = 4 } }
local function plan(C, keys)
    local _, p = C.FormPlan(FORMS, keys, nil, C.FORM_SLOTS)
    return p
end
local DRUID = {
    none = { key = "Wrath", ctrl = "Moonfire", shift = "Entangling Roots", alt = "Nature's Grasp", more = "War Stomp" },
    ["Bear Form"] = { key = "Maul", ctrl = "Swipe", shift = "Bash", alt = "Enrage", more = "Demoralizing Roar" },
    ["Cat Form"] = { key = "Claw", ctrl = "Ferocious Bite", shift = "Rake", alt = "Faerie Fire", more = "Rip" },
    stealth = { form = "Cat Form", key = "Ravage", ctrl = "Ferocious Bite", shift = "Rake", alt = "Faerie Fire", more = "Prowl" },
}

ns:Register("test", "cast key: a press a form can fill mid-fight is bound at the pull (Travel Form, then Cat Form)", function(t)
    local C = ns.cast
    -- The pull in Travel Form: only Ctrl (Nature's Grasp) and Alt (War Stomp) held something.
    local set = { ctrl = "spell:Nature's Grasp@target", alt = "spell:War Stomp@target" }
    local old = C.BoundSlots(set, nil)
    t:ok(old.ctrl and old.alt and not old.shift and not old.more, "by the pull alone: Shift and Ctrl + Shift had no binding (the report)")
    local p = plan(C, DRUID)
    t:ok(p[3] and p[3].shift and p[3].more, "Cat Form's table has a spell for Shift and for Ctrl + Shift")
    t:eq(p[4], nil, "Travel Form has no table")
    local bound, states = C.BoundSlots(set, p)
    t:ok(bound.shift and bound.more and bound.ctrl and bound.alt, "with every form's table: all four are bound")
    t:eq(C.BoundSig(bound), "ctrl,shift,alt,more", "as one value, in the presses' order")
    local has = {}
    for _, i in ipairs(states.shift or {}) do has[i] = true end
    t:ok(has[0] and has[1] and has[3] and has[C.STEALTH_STATE] and not has[4], "Shift: no form, Bear, Cat and Cat stealthed give it a spell; Travel Form doesn't")
    -- Nothing held at the pull at all (a pull in Aquatic Form): still bound, for the form you change to.
    bound = C.BoundSlots({}, p)
    t:eq(C.BoundSig(bound), "ctrl,shift,alt,more", "a pull with empty presses: bound all the same")
    -- Only the stealth state has it: that counts (the handler can switch there).
    bound = C.BoundSlots({}, { [C.STEALTH_STATE] = { key = "Ravage", more = "Prowl" } })
    t:eq(C.BoundSig(bound), "more", "the stealth state counts")
end)

ns:Register("test", "cast key: a press empty in every form stays unbound (your own binding on that key works)", function(t)
    local C = ns.cast
    -- A class whose forms give Ctrl and Ctrl + Shift only (the heal and potion are Shift's and Alt's).
    local keys = { none = { key = "Wrath", ctrl = "Moonfire" }, ["Bear Form"] = { key = "Maul", ctrl = "Swipe", more = "Bash" } }
    local _, p = C.FormPlan(FORMS, keys)
    local bound = C.BoundSlots({ ctrl = "spell:Moonfire@target" }, p)
    t:eq(C.BoundSig(bound), "ctrl,more", "Ctrl (now) and Ctrl + Shift (Bear Form's) are bound; Shift and Alt aren't")
    t:eq(C.BoundSig(C.BoundSlots({}, nil)), "", "no form handler and nothing on a press: none bound")
    t:eq(C.BoundSig(C.BoundSlots(nil, nil)), "", "nothing known: none")
    t:eq(C.BoundSig(C.BoundSlots({ alt = "item:118" }, nil)), "alt", "a class with no forms: as before, what holds something")
    t:eq(C.BoundSig(C.BoundSlots({}, { [0] = { key = "Wrath" }, stealthForm = 3 })), "", "a table with only the key's spell binds no modifier")
    -- With a press unbound, nothing is asked of it: no fault whatever the game has on that key.
    local faults = C.KeyFaults({ "Q" }, bound, function(k)
        if k == "CTRL-Q" then return "CLICK FlowCastButton:ctrl" end
        if k == "CTRL-SHIFT-Q" then return "CLICK FlowCastButton:more" end
        return "MY_OWN_BINDING"
    end, nil)
    t:eq(#faults, 0, "your own binding on Shift + key and Alt + key is no fault")
    t:eq(C.KeyWordsFor("Q", bound, faults), "S -, C bound, A -, CS bound", "the pull record says which are bound")
end)

ns:Register("test", "cast key: the bindings are set again when the set of presses to bind changes", function(t)
    local C = ns.cast
    local set = { ctrl = "spell:Nature's Grasp@target", alt = "spell:War Stomp@target" }
    local before = C.BoundSig(C.BoundSlots(set, nil))
    t:ok(not C.KeysStale(before, set, nil), "nothing changed: left alone")
    t:ok(C.KeysStale(before, set, plan(C, DRUID)), "the forms' tables arrive (after login, a new spell): set again")
    local all = C.BoundSig(C.BoundSlots(set, plan(C, DRUID)))
    t:ok(not C.KeysStale(all, {}, plan(C, DRUID)), "a form change that empties the presses now: the same set, left alone")
    t:ok(C.KeysStale(all, set, nil), "the key no longer follows your form (the setting off): set again, to unbind")
    t:ok(C.KeysStale(nil, {}, nil), "never set: set")
    local grown = { none = DRUID.none, ["Bear Form"] = { key = "Maul" } }
    local small = C.BoundSig(C.BoundSlots({}, { [1] = { key = "Maul" } }))
    t:ok(C.KeysStale(small, {}, plan(C, grown)), "a table gains its first spell for a press: set again")
    -- In the game, out of a fight: after the handler is given its tables, the keys are bound for them.
    if not InCombatLockdown() and C.KeysApplied and C.KeysStaleNow then
        local ok, err = pcall(C.SetFormKeys)
        t:ok(ok, "the handler is set up without error: " .. tostring(err))
        t:ok(not C.KeysStaleNow(), "after it, the bindings are the ones wanted now (applied: " .. tostring(C.KeysApplied()) .. ")")
        local words = C.KeyWords()
        if words then t:ok(not words:find("NOT BOUND", 1, true), "and the game has each wanted press on Flow's button: " .. words) end
    end
end)

ns:Register("test", "cast key: a press that should be bound and isn't is found, and said in words", function(t)
    local C = ns.cast
    local bound, states = C.BoundSlots({ ctrl = "x", alt = "y" }, plan(C, DRUID))
    -- What the game said in the report: Ctrl and Alt on Flow's button, Shift and Ctrl + Shift on nothing.
    local game = { ["CTRL-Q"] = "CLICK FlowCastButton:ctrl", ["ALT-Q"] = "CLICK FlowCastButton:emerg" }
    local faults = C.KeyFaults({ "Q" }, bound, function(k) return game[k] or "" end, nil)
    t:eq(#faults, 2, "two faults")
    local by = {}
    for _, f in ipairs(faults) do by[f.key] = f end
    t:ok(by["SHIFT-Q"] and by["SHIFT-Q"].slot == "shift" and by["SHIFT-Q"].want == "CLICK FlowCastButton:heal", "Shift + Q should press the button's 'heal' click")
    t:ok(by["CTRL-SHIFT-Q"] and by["CTRL-SHIFT-Q"].slot == "more", "and Ctrl + Shift + Q its 'more' click")
    local names = { [0] = "no form", [1] = "Bear Form", [3] = "Cat Form", [C.STEALTH_STATE] = "Cat Form, stealthed" }
    local text = C.FaultText(by["SHIFT-Q"], states, names, "the pull")
    t:ok(text:find("SHIFT-Q isn't bound", 1, true) and text:find("Cat Form", 1, true) and text:find("the pull", 1, true), "the problem names the key, the forms and when: " .. text)
    t:ok(text:find("the game has it as: nothing", 1, true) ~= nil, "and what the game has on the key")
    t:ok(not text:find("Ferocious", 1, true), "no spell names in a problem's words")
    t:eq(C.KeyWordsFor("Q", bound, faults), "S NOT BOUND, C bound, A bound, CS NOT BOUND", "the pull record's words")
    t:eq(C.StatesText(nil, names), "the press now", "a press that only holds something now")
    t:eq(C.StatesText({ 7 }, names), "form 7", "a form with no name known")
    -- All bound: nothing.
    game["SHIFT-Q"], game["CTRL-SHIFT-Q"] = "CLICK FlowCastButton:heal", "CLICK FlowCastButton:more"
    t:eq(#C.KeyFaults({ "Q" }, bound, function(k) return game[k] or "" end, nil), 0, "all four on Flow's button: no fault")
    -- Another add-on's or your own binding in its place is one too.
    game["SHIFT-Q"] = "ACTIONBUTTON3"
    faults = C.KeyFaults({ "Q" }, bound, function(k) return game[k] or "" end, nil)
    t:ok(#faults == 1 and faults[1].got == "ACTIONBUTTON3", "something else on a wanted key is found, and named")
    -- While the key is Start Attack every modifier is too: that's the binding wanted.
    faults = C.KeyFaults({ "Q" }, bound, function() return "STARTATTACK" end, "STARTATTACK")
    t:eq(#faults, 0, "Start Attack on the key and its modifiers: as wanted")
    -- A second key gets the same; a key that has Shift in it has no Shift press to check.
    faults = C.KeyFaults({ "Q", "SHIFT-E" }, bound, function() return "" end, nil)
    local n = 0
    for _, f in ipairs(faults) do if f.key:find("E", 1, true) then n = n + 1 end end
    t:eq(n, 2, "Shift + E: only its Ctrl and Alt presses are asked of")
    t:eq(#C.KeyFaults({}, bound, function() return "" end, nil), 0, "no key set: nothing to check")
    -- In the game: the check runs without error and says what it saw (a problem is noted only for a fault).
    if not InCombatLockdown() then
        pcall(C.SetFormKeys)
        local ok, found = pcall(C.CheckKeys, "a self-test")
        t:ok(ok and type(found) == "table", "the check runs: " .. tostring(found))
        t:ok(C.lastKeyCheck and C.lastKeyCheck.when == "a self-test", "and keeps when it last looked")
        if ok and type(found) == "table" then t:eq(#found, 0, "out of a fight, nothing that should be bound is unbound") end
    end
    -- The pull record carries the words.
    local PR = ns.pullRecord
    if PR and PR.Line then
        local line = PR.Line({ id = 1, at = "22:35:11", buttons = {}, keys = "S bound, C bound, A bound, CS bound" })
        t:ok(line:find("b1 keys: S bound, C bound, A bound, CS bound", 1, true) ~= nil, "the [pull] line says which modifiers are bound")
        t:ok(not PR.Line({ id = 1, at = "22:35:11", buttons = {} }):find("b1 keys", 1, true), "an older pull: no such part")
    end
end)
