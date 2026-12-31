-------------------------------------------------------------------------------
-- Flow - Tests/Hands.lua
-- Self-tests for Modules/Hands.lua (26.53.80): what you hold down while the tests run isn't theirs.
-------------------------------------------------------------------------------

local _, ns = ...
local with = ns.tests.With

ns:Register("test", "hands: a self-test starts with nothing held, whatever you hold, and says itself what is", function(t)
    local H = ns.hands
    t:ok(H.stand == H.NOTHING and next(H.NOTHING) == nil, "nothing is held as a test starts")
    t:ok(not (H.Ctrl() or H.Shift() or H.Alt() or H.Mouse("LeftButton") or H.Mouse("RightButton") or H.Modified("CHATLINK")), "no key, no button")
    t:ok(not ns.MoveKeyDown() and not ns.MouseHeld(), "so Flow's own questions say no too")
    H.stand = { ctrl = true, RightButton = true, CHATLINK = true }
    t:ok(H.Ctrl() and H.Mouse("RightButton") and H.Modified("CHATLINK"), "what the test says is held")
    t:ok(not (H.Shift() or H.Alt() or H.Mouse("LeftButton") or H.Modified("AUTOLOOTTOGGLE")), "and nothing else")
    t:ok(ns.MoveKeyDown(), "Ctrl is the key that moves things")
    -- Out of a test the game is asked: an answer, whatever it is.
    H.stand = nil
    t:eq(type(H.Ctrl()) .. type(H.Shift()) .. type(H.Alt()) .. type(H.Mouse("LeftButton")) .. type(H.Modified("CHATLINK")), ("boolean"):rep(5), "yes or no from the game")
    H.stand = H.NOTHING
end)

-- The arrow a test let go of with the player's button down stayed "taken" (30 Dec): both halves of that, said by the test.
ns:Register("test", "hands: the small arrow stays taken while the button is held, and is let go of when it isn't", function(t)
    local N, H = ns.nav, ns.hands
    local f = N.arrowFrame
    if not (f and f.prof and f.prof.drag) or InCombatLockdown() then return end
    local drag, cfg = f.prof.drag, ns.db.nav
    local free, freeAt, side, point = cfg.profFree, cfg.profFreeAt, f.prof.side, cfg.point
    cfg.profFree, cfg.profFreeAt = nil, nil
    N.PlaceProf(f, true)
    N.testing = true
    with(ns, "MoveKeyDown", function() return true end, function()
        H.stand = { LeftButton = true }
        t:runs("the press", drag:GetScript("OnMouseDown"), drag, "LeftButton")
        t:runs("a frame, held", drag:GetScript("OnUpdate"), drag, 0.01)
        t:ok(drag.group == true, "held: still taken")
        H.stand = H.NOTHING
        t:runs("a frame, let go", drag:GetScript("OnUpdate"), drag, 0.01)
        t:ok(not drag.group, "let go: free again")
    end)
    N.testing = nil
    cfg.profFree, cfg.profFreeAt, cfg.point = free, freeAt, point
    if type(point) == "table" then f:ClearAllPoints(); pcall(f.SetPoint, f, point[1], UIParent, point[2], point[3], point[4]) end
    N.PlaceProf(f, side and true or false)
    f.stackSig = nil
end)
