-- Self-tests for who touched the game's action buttons (26.53.67, BarTaint.lua), and for which press a lower rank is put
-- down to (Ranks.lua). The watch is given buttons, a clock and an `issecurevariable` of its own: the game's are never stood in for.

local _, ns = ...
local BT, R, CC = ns.barTaint, ns.ranks, ns.clickCheck

-- A watch over n made-up buttons. -> watch, its world { now, marks = { [table] = { [field] = who } }, fight, notes, saved, buttons }
local function made(n)
    local w = { now = 100, marks = {}, notes = {}, saved = { blocks = {}, turns = {} }, buttons = {} }
    local places = {}
    for i = 1, n do
        local b = {}
        w.buttons[i] = b
        places[#places + 1] = { t = b, field = "autoCastEnabled", name = "ActionButton" .. i }
        places[#places + 1] = { t = b, field = "action", name = "ActionButton" .. i }
    end
    local W = BT.New({
        now = function() return w.now end, places = function() return places end, saved = function() return w.saved end,
        fight = function() return w.fight end, stamp = function() return "then" end,
        ask = function(t, field) local who = w.marks[t] and w.marks[t][field]; return who == nil, who end,
        note = function(...) w.notes[#w.notes + 1] = { ... } end,
    })
    function w.mark(i, field, who) w.marks[w.buttons[i]] = { [field] = who } end
    return W, w
end
local STACK = "[string \"=[C]\"]: in function 'EditMacro'\n[Interface/AddOns/Flow/Modules/Nav/Look.lua]:888: in function <x>\n"
    .. "[Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua]:343: in function <y>\n[Interface/AddOns/Questie/Modules/Tracker/X.lua]:12: in function <z>\n"

ns:Register("test", "bar taint: a call's stack names the add-ons it came through, not the game's own files", function(t)
    t:eq(BT.From(STACK), "Flow/Look.lua:888 < Questie/X.lua:12", "both, the nearest first")
    t:eq(BT.From("[Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua]:343: in main chunk"), "the game", "only the game's")
    t:eq(BT.From(nil), "the game", "no stack")
    t:eq(BT.From("Interface/AddOns/Questie/Modules/Y.lua:7: attempt to index a nil value"), "Questie/Y.lua:7", "an error's own words")
    t:eq(BT.From("[Interface/AddOns/Flow/Modules/BarTaint.lua]:9: in x\n[Interface/AddOns/Flow/Core.lua]:80: in y"), "Flow/Core.lua:80", "this file's lines are left out")
end)

ns:Register("test", "bar taint: a mark laid out of a fight is said once, with what ran just before", function(t)
    local W, w = made(3)
    W.Look("the first look")
    t:ok(#w.saved.turns == 0 and #w.notes == 0, "the first look is where it stood")
    w.now = 110
    W.Called("SetCVar", STACK)
    t:eq(#w.saved.turns, 0, "a call that left nothing: nothing kept")
    w.now = 112
    w.mark(1, "autoCastEnabled", "Questie") w.mark(2, "autoCastEnabled", "Questie")
    W.Called("EditMacro", STACK)
    local e = w.saved.turns[1]
    t:ok(e and e.field == "autoCastEnabled" and e.who == "Questie" and e.n == 2 and e.when == "right after EditMacro", "seen at the call that laid it")
    t:ok(e.calls[1]:find("EditMacro from Flow/Look.lua:888", 1, true) ~= nil and e.calls[2]:find("2.0 s before", 1, true) ~= nil, "with the calls: " .. tostring(e.calls[1]))
    t:ok(#w.notes == 1 and w.notes[1][3]:find("Questie left its mark on their autoCastEnabled", 1, true) ~= nil, "on the problems list")
    W.Look("a look round") W.Look("a look round")
    t:ok(#w.notes == 1 and #w.saved.turns == 1, "once")
    w.marks = {}
    W.Look("a look round")
    t:ok(#w.saved.turns == 2 and w.saved.turns[2].who == nil and #w.notes == 1, "the game's own again: kept, no problem")
end)

ns:Register("test", "bar taint: a mark from the start, or from a fight, isn't put down to the last call", function(t)
    local W, w = made(2)
    w.mark(1, "action", "Other")
    W.Look("the first look")
    W.Look("a look round")
    t:ok(#w.saved.turns == 0 and #w.notes == 0, "there from the start: only in the lines")
    W.Look("as a fight began") W.fought, w.fight = true, true
    w.mark(2, "autoCastEnabled", "Questie")
    W.Called("SetCVar", STACK)
    t:eq(#w.saved.turns, 0, "no look in a fight")
    w.fight = false
    W.Look("as a fight ended")
    local fight = 0
    for _, e in ipairs(w.saved.turns) do if e.who == "Questie" and e.fight then fight = fight + 1 end end
    t:ok(fight == 1 and #w.notes == 0, "seen as it ends, and said to be from the fight")
    t:ok(not W.fought, "the next is out of a fight again")
end)

ns:Register("test", "bar taint: a blocked action keeps what stood then, one entry a moment", function(t)
    local W, w = made(2)
    W.Look("the first look")
    W.Called("EditMacro", STACK)
    W.Erred("Interface/AddOns/Questie/Modules/Y.lua:7: a value's words", "")
    W.events.SPELL_UPDATE_ICON = 104.9
    w.now, w.fight = 105, true
    w.mark(1, "autoCastEnabled", "Questie")
    local asked = 0
    local function notes(now) asked = asked + 1 return BT.QuestieWords({ notes = { { label = "OnShow", time = now - 2, combat = true } } }, true, now) end
    for _ = 1, 36 do W.Blocked("Questie", "MultiBarRightButton8:SetAttribute()", notes) end
    local m = w.saved.blocks[1]
    t:ok(#w.saved.blocks == 1 and m.n == 36 and asked == 1, "36 at once: one entry, looked at once")
    t:ok(m.state:find("autoCastEnabled: Questie (ActionButton1)", 1, true) ~= nil and m.before == "all the game's own", "the fields then and at the last look")
    t:ok(m.calls[1]:find("5.0 s before", 1, true) ~= nil and m.events[1]:find("SPELL_UPDATE_ICON 0.1 s", 1, true) ~= nil, "the calls and the event")
    t:ok(m.errors[1]:find("Questie/Y.lua:7", 1, true) ~= nil and not m.errors[1]:find("words", 1, true), "whose error, never its words")
    t:eq(m.questie[1], "OnShow, 2.0 s before, in the fight", "Questie's own notes")
    t:ok(BT.QuestieWords({}, false, 1)[1]:find("debug mode", 1, true) ~= nil and BT.QuestieWords(nil, false, 1) == nil, "its watch off, and no Questie")
    for i = 1, BT.BLOCKS + 3 do w.now = 200 + i * 5; W.Blocked("Questie", "x") end
    t:eq(#w.saved.blocks, BT.BLOCKS, "only the last few are kept")
    local lines = table.concat(BT.LinesOf(W, w.saved, {}), "\n")
    t:ok(lines:find("blocked x1, first x, Questie blamed", 1, true) ~= nil, "the diagnostics say it")
end)

-- (26.53.281) "blocked ... UNKNOWN()" four times in a fight, and nothing said who had asked.
ns:Register("test", "bar taint: a blocked action says which line of Flow's asked for it", function(t)
    local bus = "[Interface/AddOns/Flow/Modules/BarTaint.lua]:402: in function <x>\n[string \"=[C]\"]: in function 'xpcall'\n[Interface/AddOns/Flow/Modules/Perf.lua]:37: in function 'guard'\n"
        .. "[Interface/AddOns/Flow/Core.lua]:81: in function <y>\n[Interface/AddOns/Flow/Core.lua]:103: in function <z>\n"
    local from = "[string \"=[C]\"]: in function 'pcall'\n[Interface/AddOns/Flow/Modules/PlateMissing.lua]:28: in function 'asked'\n[Interface/AddOns/Flow/Modules/PlateMissing.lua]:46: in function 'Facts'\n"
        .. "[Interface/AddOns/Flow/Core.lua]:81: in function <y>\n"
    local lines = "Flow/PlateMissing.lua:28 < Flow/PlateMissing.lua:46 < Flow/Core.lua:81"
    t:eq(BT.Blame(bus .. "[string \"=[C]\"]: in function <0x1f>\n" .. from), lines, "through a pcall: the lines")
    t:eq(BT.Blame(bus .. "[string \"=[C]\"]: in function 'CheckInteractDistance'\n" .. from), "CheckInteractDistance, " .. lines, "and its name, where the game has it")
    t:ok(BT.Blame(bus):find("nobody the stack names", 1, true) and BT.Blame(nil):find("nobody", 1, true), "told of later: it says so")
    t:eq(BT.Blame(bus .. "[Interface/AddOns/Blizzard_ActionBar/Shared/ActionButton.lua]:3: in function <z>"), "the game", "the game's own code")
    local W, w = made(1)
    W.Blocked("Flow", "UNKNOWN()", nil, "Flow/A.lua:1") W.Blocked("Flow", "UNKNOWN()", nil, "Flow/A.lua:1") W.Blocked("Flow", "UNKNOWN()", nil, "Flow/B.lua:2")
    t:eq(w.saved.blocks[1].by, "Flow/A.lua:1; and Flow/B.lua:2", "two lines in one moment: both, once each")
    t:ok(table.concat(BT.LinesOf(W, w.saved, {}), "\n"):find("asked for by: Flow/A.lua:1", 1, true) ~= nil, "the diagnostics say it")
end)

ns:Register("test", "bar taint: a burst of calls costs a few looks, and the same call again only counts", function(t)
    local W, w = made(1)
    W.Look("the first look")
    local looks, look = 0, W.Look
    W.Look = function(when) looks = looks + 1 return look(when) end
    for _ = 1, 50 do W.Called("SetCVar", STACK) end
    t:eq(looks, BT.LOOKS, "looks in one frame")
    t:ok(#W.calls == 1 and W.calls[1].n == 50, "one line for fifty")
    for i = 1, 40 do W.Called("call" .. i, "") end
    t:ok(#W.calls == BT.KEEP and #w.notes == 0, "the last " .. BT.KEEP .. " are kept")
end)

ns:Register("test", "bar taint: the lines are under Flow problems, and looking writes nothing on a button", function(t)
    t:ok(table.concat(ns.problems.Lines(), "\n"):find("action buttons: ", 1, true) ~= nil, "/flow problems has them")
    local W, w = made(2)
    W.Look("the first look") W.Called("EditMacro", STACK) W.Blocked("Questie", "x") W.Look("a look round")
    t:ok(next(w.buttons[1]) == nil and next(w.buttons[2]) == nil, "nothing written")
end)

ns:Register("test", "spell ranks: a lower rank is put down to a Flow press only when it was set to that spell", function(t)
    local bite = { what = "button 2's key", set = "Ferocious Bite", at = 10 }
    t:eq(R.Blame(bite, "Mark of the Wild", 5234, 11, "Alt + Left button"), nil, "29 Dec: the bite's key didn't cast the Mark")
    t:eq(R.Blame(bite, "Mark of the Wild", 5234, 11, nil), nil, "nor when no click binding holds it")
    local mark = { what = "button 2's key", set = "Mark of the Wild", at = 10 }
    t:eq(R.Blame(mark, "Mark of the Wild", 5234, 11, nil), "button 2's key, set to \"Mark of the Wild\"", "the key set to it did")
    t:eq(R.Blame(mark, "Mark of the Wild", 5234, 12, nil), nil, "two seconds on: not the press")
    local macro = { what = "button 1's key", set = "/cast [@player] Mark of the Wild", at = 10 }
    t:ok(R.Blame(macro, "Mark of the Wild", 5234, 11, nil) ~= nil, "a macro that casts it did")
    t:ok(R.Sets(5234, "Mark of the Wild", 5234) == true and R.Sets("1075", "Mark of the Wild", 5234) == false, "a press set by number")
    local blank = { what = "button 3's key", at = 10 }
    t:eq(R.Blame(blank, "Thorns", 1075, 11, nil), "button 3's key", "what it was set to isn't known: still the likeliest")
    t:eq(R.Blame(blank, "Thorns", 1075, 11, "Alt + Middle button"), nil, "unless a click binding holds that rank")
    t:eq(R.Blame(nil, "Thorns", 1075, 11, nil), nil, "no press")
end)

ns:Register("test", "spell ranks: the click binding that holds the lower rank is named", function(t)
    local list = { { type = 3, actionID = 1, button = "LeftButton", modifiers = 0 }, { type = 1, actionID = 5234, button = "LeftButton", modifiers = 48 },
        { type = 2, actionID = 1075, button = "RightButton", modifiers = 48 }, { type = 1, actionID = 1075, button = "MiddleButton", modifiers = 48 } }
    local function words(m) return m == 48 and "Alt + " or "" end
    t:eq(CC.Holds(list, 5234, words), "Alt + Left button", "the Mark")
    t:eq(CC.Holds(list, 1075, words), "Alt + Middle button", "Thorns: the spell's, not a macro with that number")
    t:eq(CC.Holds(list, 9, words), nil, "none")
    t:ok(R.FromWords(nil, "F Mark of the Wi", "Alt + Left button"):find("Alt + Left button in the game's Click Casting holds that rank; bind Flow's macro 'F Mark of the Wi'", 1, true) ~= nil,
        "the problem says which to change")
    t:ok(CC.RankWords("Thorns", 3, 4, "F Thorns", true, "Alt + Middle button"):find("Alt + Middle button in Click Casting holds that rank. Bind 'F Thorns'", 1, true) ~= nil, "and so does the chat line")
end)
