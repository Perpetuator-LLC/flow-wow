-------------------------------------------------------------------------------
-- Flow - Hands.lua
-- What you're holding down: Ctrl, Shift, Alt and the mouse buttons. The one place that asks the game (26.53.80).
--
-- /flow test runs while you play, so a self-test can run with your hand on a key. On 30 Dec the left button was down
-- when one let go of the small arrow in a test: Flow saw a button still held, so the arrow stayed "taken", and hidden as
-- it was in a dungeon nothing let go of it after: two more tests failed for that. Some twenty-five more fail with a key or
-- the right button held.
--
-- Everything asks here now (tools\lint.ps1 refuses the game's own calls elsewhere). For a self-test nothing is held,
-- whatever you hold (the `testAside` below); one that wants a key or a button puts it in H.stand:
-- { ctrl = true, shift = true, alt = true, LeftButton = true, RightButton = true, CHATLINK = true }.
-------------------------------------------------------------------------------

local _, ns = ...
local H = {}
ns.hands = H

H.NOTHING = {}
H.stand = nil     -- (self-tests: what's held, in place of the game's answer)

function H.Ctrl()
    if H.stand then return H.stand.ctrl == true end
    return IsControlKeyDown and IsControlKeyDown() and true or false
end
function H.Shift()
    if H.stand then return H.stand.shift == true end
    return IsShiftKeyDown and IsShiftKeyDown() and true or false
end
function H.Alt()
    if H.stand then return H.stand.alt == true end
    return IsAltKeyDown and IsAltKeyDown() and true or false
end
-- Ctrl, or the Cmd key of a Mac: what copies and pastes there (26.53.120).
function H.Command()
    if H.stand then return H.stand.ctrl == true or H.stand.meta == true end
    return H.Ctrl() or (IsMetaKeyDown and IsMetaKeyDown()) and true or false
end
-- button: "LeftButton", "RightButton"...
function H.Mouse(button)
    if H.stand then return H.stand[button] == true end
    return IsMouseButtonDown and IsMouseButtonDown(button) and true or false
end
-- The game's own "is this click a ...": "CHATLINK", "AUTOLOOTTOGGLE" (whatever keys the player has for it).
function H.Modified(action)
    if H.stand then return H.stand[action] == true end
    return IsModifiedClick and IsModifiedClick(action) and true or false
end

ns:Register("testAside", "hands", {
    of = function() return H end,
    keep = { "stand" },
    start = function() H.stand = H.NOTHING end,
})
