-- Self-tests for Flow Copy (Modules/CopyBox.lua, 26.53.120): the line that says how copying stands, and what a click, a key
-- and a lost keyboard make of it. Same harness as Modules/Tests.lua. They have a window of their own (the testAside "Flow
-- Copy"); what's held is ns.hands.stand, never the game's.

local _, ns = ...
local with = ns.tests.With
local C, H = ns.copyBox, ns.hands

local function press(f, key, held)
    with(H, "stand", held or H.NOTHING, function() f.edit:GetScript("OnKeyDown")(f.edit, key) end)
end
local function click(b) b:GetScript("OnClick")(b, "LeftButton") end
local function says(f, words, t, msg) t:ok((f.hint:GetText() or ""):find(words, 1, true) ~= nil, msg .. ": " .. tostring(f.hint:GetText())) end
local CTRL, CMD = { ctrl = true }, { meta = true }

ns:Register("test", "copy window: the line says how copying stands, and \"Copied\" only for what was seen (26.53.120)", function(t)
    local function say(s) s.lines = s.lines or 42; return C.Say(s, "Ctrl+C") end
    local words, kind = say({ sel = "all", keys = true })
    t:ok(words == "Selected. Press Ctrl+C." and kind == "ready", words)
    words, kind = say({ sel = "all", keys = true, done = "all" })
    t:ok(words == "Copied: 42 lines" and kind == "good", words)
    t:eq(say({ done = "all", lines = 1 }), "Copied: 1 line", "one line; and it stays when the keyboard is elsewhere after")
    words, kind = say({ sel = "all", keys = false })
    t:ok(words:find("keyboard has left", 1, true) and words:find("Click it", 1, true) and kind == "lost", words)
    words, kind = say({ keys = true })
    t:ok(words:find("Nothing is selected", 1, true) and kind == "lost", words)
    t:ok(say({ keys = true, sel = "part" }):find("A part", 1, true) and say({ keys = true, sel = "link" }):find("web address", 1, true), "a part, an address: said")
    words, kind = say({ view = true })
    t:ok(words:find("click the text", 1, true) and kind == "plain", "to read: how to copy it, no warning")
    words, kind = say({ sel = "all", keys = true, done = "all", old = "Old." })
    t:ok(words == "Old." and kind == "lost", "a text that's out of date: that first")
    t:ok(C.LineCount("") == 0 and C.LineCount("a") == 1 and C.LineCount("a\nb\n") == 2, "lines are counted, an empty one at the end isn't")
end)

ns:Register("test", "click: Flow Copy opens ready, and turns to Copied at Ctrl+C with the text selected (26.53.120)", function(t)
    local f = C:Show("test", { "one", "two", "three" })
    t:ok(f:IsShown() and f.edit:HasFocus(), "open, the keyboard in the text")
    says(f, "Selected. Press " .. C.KeyName(), t, "ready")
    press(f, "C")
    says(f, "Selected.", t, "a C without Ctrl copies nothing")
    press(f, "C", { ctrl = true, alt = true })
    says(f, "Selected.", t, "nor with Alt")
    press(f, "C", CTRL)
    says(f, "Copied: 3 lines", t, "Ctrl+C")
    local r, g, b = f.hint:GetTextColor()
    local good = ns.theme.good
    if r then t:ok(math.abs(r - good[1]) + math.abs(g - good[2]) + math.abs(b - good[3]) < 0.05, "in Flow's good colour") end
    t:eq(f.edit:GetText(), "one\ntwo\nthree", "the text is as it was")
    click(f.all)
    says(f, "Copied", t, "selected once more: still copied")
    C:Show("test", "another")
    says(f, "Selected.", t, "another text: not copied yet")
    press(f, "C", CMD)
    says(f, "Copied: 1 line", t, "Cmd+C, on a Mac")
    t:runs("its tooltips", function()
        for _, x in ipairs({ f.line, f.all, f.linkBtn }) do x:GetScript("OnEnter")(x); x:GetScript("OnLeave")(x) end
    end)
end)

ns:Register("test", "click: Flow Copy says when the keyboard or the selection is gone, and a click puts it right (26.53.120)", function(t)
    local f = C:Show("test", { "one", "two" })
    f.edit:ClearFocus()
    says(f, "The keyboard has left the text", t, "the keyboard went to the game")
    press(f, "C", CTRL)
    says(f, "The keyboard has left the text", t, "Ctrl+C that isn't the box's: not called copied")
    click(f.all)
    t:ok(f.edit:HasFocus(), "Select all: the keyboard is back")
    says(f, "Selected.", t, "and all is selected")
    press(f, "RIGHT")
    says(f, "Nothing is selected", t, "an arrow key: nothing selected")
    press(f, "C", CTRL)
    says(f, "Nothing is selected", t, "Ctrl+C with nothing selected copies nothing")
    C.MouseDown()
    C.MouseUp(f.downX, f.downY)
    says(f, "Selected.", t, "a click on the text: selected again")
    C.MouseDown()
    C.MouseUp(f.downX + 40, f.downY)
    says(f, "A part is selected", t, "dragged over: the part you picked")
    press(f, "C", CTRL)
    says(f, "Copied: the part", t, "and copied as that")
    press(f, "A", CTRL)
    says(f, "Selected.", t, "Ctrl+A: all of it, not copied yet")
    press(f, "HOME", { shift = true })
    says(f, "A part is selected", t, "Shift with a key that moves the cursor")
    f.edit:ClearFocus()
    t:runs("a click in the empty room under it", f.scroll:GetScript("OnMouseDown"), f.scroll, "LeftButton")
    t:ok(f.edit:HasFocus(), "the keyboard is in the text")
    says(f, "Selected.", t, "and all is selected")
end)

ns:Register("test", "click: View opens Flow Copy to read, an address is copied by itself, and old results say so (26.53.120)", function(t)
    local f = C:Show("test", "ready")
    C:View("test", { "see https://example.com/x", "two" }, { about = "made-up" })
    t:ok(f:IsShown() and not f.edit:HasFocus(), "the keyboard stays with the game")
    says(f, "To copy it: click the text", t, "how to copy it")
    t:ok(f.linkBtn:IsShown(), "it has a web address: a button for it")
    click(f.linkBtn)
    says(f, "The web address is selected", t, "picked")
    press(f, "C", CTRL)
    says(f, "Copied: the web address", t, "copied")
    t:ok(not C.Old("something else", "Old.") and C.Old("made-up", "Old.") and f.hint:GetText() == "Old.", "out of date: only when it's about that")
    C:Show("test", "no address here")
    t:ok(not f.linkBtn:IsShown(), "no address: no button")
    says(f, "Selected.", t, "a new text isn't old")
end)

ns:Register("test", "copy window: a self-test fills a window of its own, yours stays as it was (26.53.120)", function(t)
    local yours = _G.FlowCopyBox
    local text = yours and yours.text
    ns.testAside.Take()
    local f = C:Show("test", "the tests' own")
    local own, inside = f ~= yours and C.Frame() == f, C.testing
    ns.testAside.Take()
    local same = C.Frame() == f
    ns.testAside.Back()
    same = same and C.Frame() == f and f:IsShown()
    ns.testAside.Back()
    t:ok(own and inside, "not the one you read")
    t:ok(same, "a test inside a test: the same window")
    t:ok(_G.FlowCopyBox == yours and (yours and yours.text) == text, "yours has the text it had")
    f:Hide()
end)
