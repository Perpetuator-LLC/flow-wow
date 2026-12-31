-- Self-tests for the windows that wait for a key (Modules/UI/KeyCatch.lua, 26.53.114): a text box that has the keyboard
-- comes first, in Flow Key Bindings and wherever else Flow says "press a key".
-- Same harness as Modules/Tests.lua. Nobody is typing in a test (the testAside "typing"); these put a box in ns.ui.typing.

local _, ns = ...
local U = ns.ui

local BOX = {}   -- (stands for a text box of the game's: chat, a search box)

ns:Register("test", "keys: a window that waits for a key lets a text box have the keyboard, and takes it again (26.53.114)", function(t)
    t:ok(U.CatcherHas(true, nil) and not U.CatcherHas(true, BOX) and not U.CatcherHas(false, nil), "waiting, and nobody typing")
    local f, got, aside = CreateFrame("Frame", nil, UIParent), {}, {}
    U.CatchKeys(f, { onKey = function(key) got[#got + 1] = key end, onAside = function(a) aside[#aside + 1] = tostring(a) end })
    local press = f:GetScript("OnKeyDown")
    t:ok(not f:IsKeyboardEnabled(), "made: it takes no keys yet")
    U.Catch(f, true)
    t:ok(f:IsKeyboardEnabled(), "waiting for a key: it has the keyboard")
    press(f, "F")
    U.typing = BOX
    press(f, "C")
    t:ok(not f:IsKeyboardEnabled(), "a box is entered: the keyboard is the box's, whole, also in a fight")
    press(f, "ESCAPE")
    t:eq(table.concat(got, " "), "F", "and no key meant for the box counts here, Escape neither")
    U.typing = false
    U.LookKeys()
    t:ok(f:IsKeyboardEnabled(), "the box is left: it waits for its key again")
    press(f, "ESCAPE")
    t:eq(table.concat(got, " "), "F ESCAPE", "the next Escape is its own")
    t:eq(table.concat(aside, " "), "false true false", "and it's told each time, to say so")
    U.typing = BOX
    U.Catch(f, false)
    U.typing = false
    U.LookKeys()
    t:ok(not f:IsKeyboardEnabled() and U.Catching(f) == false, "done waiting: it takes none, whoever types")
    f:Hide()
end)

ns:Register("test", "keys: asked for a key, a box of Flow's lets go, one of the game's is left alone (26.53.114)", function(t)
    local f = CreateFrame("Frame", nil, UIParent)
    U.CatchKeys(f, { onKey = function() end, whileShown = true })
    local left = 0
    local mine = { ClearFocus = function() left = left + 1; U.typing = false end, HasFocus = function() return false end }
    U.boxes[mine] = mine
    f:Hide()
    U.typing = mine
    f:Show()
    t:ok(left == 1 and f:IsKeyboardEnabled(), "shown: you asked for a key, so the box you were in is left")
    U.Catch(f, true, true)
    f:Hide()
    t:ok(not f:IsKeyboardEnabled(), "hidden: done")
    U.typing = mine
    U.Catch(f, true, true)
    t:ok(left == 1 and not f:IsKeyboardEnabled(), "only put back: the box stays")
    U.Catch(f, false)
    U.boxes[mine] = nil
    U.typing = { ClearFocus = function() error("touched") end }
    t:runs("the game's own box isn't touched", U.Catch, f, true)
    t:ok(not f:IsKeyboardEnabled(), "and keeps the keyboard until you leave it")
    U.Catch(f, false)
end)

-- Flow Key Bindings with a button under the mouse. -> its catcher, its panel; done() closes it
local function hovering(t, fn)
    local B = ns.bind
    if InCombatLockdown() then t:ok(true, "in a fight: key bindings don't open") return end
    local ok, err = pcall(function()
        B:Start()
        local panel, cap = _G.FlowBindPanel, _G.FlowBindCapture
        local over = panel.keys[1].flowBindOverlay
        over:GetScript("OnEnter")(over)
        fn(B, panel, cap, function(key) cap:GetScript("OnKeyDown")(cap, key) end)
    end)
    GameTooltip:Hide()
    if B:Active() then B:Stop("closed by a self-test") end
    t:ok(ok, "no error: " .. tostring(err))
end

ns:Register("test", "click: Flow Key Bindings leaves Ctrl+A and Ctrl+C to the text box you're in, and binds when you're not (26.53.114)", function(t)
    hovering(t, function(B, panel, cap, press)
        ns.tests.With(ns, "Print", function() end, function()
            local function changes() return select(2, (panel.list:GetText() or ""):gsub("%-> ", "")) end
            t:ok(cap:IsKeyboardEnabled() and changes() == 0, "open: it has the keyboard")
            press("F11")
            t:eq(changes(), 1, "a key over a button is a change, as ever")
            U.typing = BOX
            U.LookKeys()
            t:ok(not cap:IsKeyboardEnabled(), "Flow Copy opens with its text ready to copy: the keyboard is that box's")
            t:ok(panel:IsShown() and panel.help:GetText():find(B.TYPING, 1, true) ~= nil, "the window stays, and says why keys don't bind")
            press("C"); press("ESCAPE")
            t:ok(B:Active() and changes() == 1, "a key meant for the box isn't bound, and its Escape doesn't close this")
            U.typing = false
            U.LookKeys()
            t:ok(cap:IsKeyboardEnabled() and not panel.help:GetText():find(B.TYPING, 1, true), "the box is left: keys bind again")
            press("F12")
            t:eq(changes(), 2, "with what you hadn't saved still there")
            press("ESCAPE")
            t:ok(not B:Active() and not cap:IsKeyboardEnabled(), "Escape now is this window's")
        end)
    end)
end)

ns:Register("test", "click: Flow Key Bindings closed by its tab says what wasn't saved (26.53.114)", function(t)
    hovering(t, function(B, _, _, press)
        local said = {}
        ns.tests.With(ns, "Print", function(_, s) said[#said + 1] = s end, function()
            press("F11")
            B:Stop()
        end)
        t:eq(table.concat(said, " "), "key binding mode closed: 1 change(s) not saved", "never without a word")
    end)
end)

ns:Register("test", "tests: Flow Key Bindings as you have it is put aside for each test, unsaved changes and all (26.53.114)", function(t)
    local A = ns.testAside
    hovering(t, function(B, panel, cap, press)
        ns.tests.With(ns, "Print", function() end, function()
            press("F11")
            local yours = panel.list:GetText()
            -- A test that never touches it.
            A.Take()
            local during = B:Active()
            A.Back()
            t:ok(not during and B:Active() and panel.list:GetText() == yours, "during a test: closed. After it: yours")
            press("F12")
            local two = panel.list:GetText()
            t:ok(two ~= yours, "and you go on where you were")
            -- One that opens it and leaves it on.
            A.Take()
            B:Start()
            local empty = panel.list:GetText()
            A.Back()
            t:ok(empty ~= two and B:Active() and panel:IsShown() and cap:IsKeyboardEnabled() and panel.list:GetText() == two, "a test that opened it: yours is back, with both changes")
            B:Stop("closed")
            A.Take()
            B:Start()
            local _, left = A.Back()
            t:ok(not B:Active() and not panel:IsShown() and not cap:IsKeyboardEnabled(), "not open before: closed again after it")
            t:eq(left and left["Flow Key Bindings"], "left open", "and it's said")
        end)
    end)
end)
