-------------------------------------------------------------------------------
-- Flow - UI/KeyCatch.lua
-- "Press a key": the windows that wait for one, and who has the keyboard meanwhile (26.53.114).
--
-- "I'm hitting Control-A to select all and Control-C to copy, and it's not doing anything ... I think it was because the
-- flow key bindings dialog was up." Flow Key Bindings lies over the whole screen and took every key, also the ones meant
-- for the text box in Flow Copy. (Letters still reached the box, Ctrl with a letter didn't.) Four other windows of Flow's
-- wait for a key in the same way.
--
-- One rule for all of them: while a text box has the keyboard, Flow's own or the game's, the keys are the box's. The
-- catcher lets go of the keyboard altogether, and has it again as soon as the box is left. So Escape leaves the box
-- first, and the next one is the catcher's.
--
--   ns.ui.CatchKeys(frame, { onKey = function(key) ... end, onAside = function(aside) ... end, whileShown = true })
--   ns.ui.Catch(frame, on)      starts and stops it (whileShown: showing and hiding the frame does)
--   ns.ui.Typing()              the text box that has the keyboard, or nil: the one place that asks the game
--
-- It's done with EnableKeyboard, never by passing single keys on (SetPropagateKeyboardInput): the game refuses that in a
-- fight, and a box can be typed in then too.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.typing = nil   -- (self-tests: the box that has the keyboard, false: none; nil asks the game)
U.catchers = setmetatable({}, { __mode = "k" })   -- [frame] = { opts, on, has }

function U.Typing()
    if U.typing ~= nil then return U.typing or nil end
    if GetCurrentKeyBoardFocus then return GetCurrentKeyBoardFocus() end
    for b in pairs(U.boxes) do if b:HasFocus() then return b end end
    return nil
end

local watch
-- Pure: does a catcher have the keyboard? on: it waits for a key; typing: the box that's being typed in, or nil.
function U.CatcherHas(on, typing) return (on and not typing) and true or false end

local function settle(frame, c)
    local has = U.CatcherHas(c.on, U.Typing())
    if c.has ~= has then
        c.has = has
        frame:EnableKeyboard(has)
    end
    local aside = c.on and not has or false
    if c.aside ~= aside then
        c.aside = aside
        if c.opts.onAside then ns.fallBack.Try("keys", c.opts.onAside, aside) end
    end
end
-- Who has the keyboard now? Flow's boxes say so themselves as they're entered (TextBox.lua); the game says nothing about
-- its own, so it's looked at each frame, only while something waits for a key. A box that's left is always found that
-- way, never at once: the Escape that left it mustn't reach the catcher too.
function U.LookKeys()
    local any = false
    for frame, c in pairs(U.catchers) do
        if c.on then any = true end
        if c.on or c.has then settle(frame, c) end
    end
    if watch and not any then watch:Hide() end
end

-- Makes a frame wait for keys. opts:
--   onKey(key)       a key was pressed, and it isn't a text box's
--   onAside(aside)   it lets go of the keyboard for a text box (true), or has it again (false)
--   whileShown       it waits for as long as the frame is on the screen
--   letGo()          closes what it belongs to, after an error (nil: the frame, if it waits while shown)
-- (26.53.171) An error in onKey, Escape's included, left the whole keyboard caught: no walking, no chat, no way out but the
-- mouse. Now it's let go of first of all, then the window closes; it can be opened again at once.
ns:Register("fallBack", "keys", { name = "A window that waits for a key" })
U.BROKE = "A window of Flow's had an error while it waited for a key, so it closed and your keys are yours again."
function U.Broke(frame, err)
    local c, FB = U.catchers[frame], ns.fallBack
    c.on, c.has = false, false
    FB.Try("keys", frame.EnableKeyboard, frame, false)
    FB.Note("keys", err)
    if c.opts.letGo then FB.Try("keys", c.opts.letGo) elseif c.opts.whileShown then FB.Try("keys", frame.Hide, frame) end
    FB.Tell("keys", U.BROKE)
end
function U.CatchKeys(frame, opts)
    local c = { opts = opts, on = false }
    U.catchers[frame] = c
    -- (A new frame keeps the keys it takes already; the game refuses this call in a fight, when a window may be built.)
    if frame.SetPropagateKeyboardInput and not InCombatLockdown() then frame:SetPropagateKeyboardInput(false) end
    frame:SetScript("OnKeyDown", function(_, key)
        if U.Typing() then U.LookKeys() return end   -- (a box was entered this very moment)
        local ok, err = ns.perf.Guard(opts.onKey, key)
        if not ok then U.Broke(frame, err) end
    end)
    settle(frame, c)   -- (setting the script gave it the keyboard)
    if opts.whileShown then
        frame:HookScript("OnShow", function(self) U.Catch(self, true) end)
        frame:HookScript("OnHide", function(self) U.Catch(self, false) end)
    end
end

-- Starts or stops the waiting. The player just asked for a key, so a box of Flow's lets go of the keyboard (what's in it
-- is kept, as by a click elsewhere). Never one of the game's: leaving it for them could block the game's own buttons.
-- keepBox: not asked for just now (it's put back after a self-test): the box stays.
function U.Catch(frame, on, keepBox)
    local c = U.catchers[frame]
    if not c then return end
    c.on = on and true or false
    if c.on then
        local box = not keepBox and U.Typing()
        if box and U.boxes[box] then box:ClearFocus() end
        if not watch then
            watch = CreateFrame("Frame")
            ns.perf.SetOnUpdate(watch, U.LookKeys)
        end
        watch:Show()
    end
    settle(frame, c)
end
-- Does this one wait for a key now, and has it the keyboard? (nil: it isn't a catcher)
function U.Catching(frame)
    local c = U.catchers[frame]
    if not c then return nil end
    return c.on, c.has
end

-- For a self-test nobody is typing, whatever box you're in; one that wants it puts a box in U.typing.
ns:Register("testAside", "typing", {
    of = function() return U end,
    keep = { "typing" },
    start = function() U.typing = false end,
})
