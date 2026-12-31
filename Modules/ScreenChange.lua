-------------------------------------------------------------------------------
-- Flow - ScreenChange.lua
-- Flow's frames where Flow keeps them, whatever the screen did (0.35.547).
--
-- "I connected in through remote desktop and that had a different resolution,
-- then I came into the game and the easy button and other ui elements were a
-- mess." Three things went wrong, all fixed here:
--
-- 1. The game kept its own copy of where four Flow frames sat (the easy
--    button, the buff button, the arrow, the advice button: any named frame
--    dragged with StartMoving is "user placed"), in the character's
--    layout-local.txt, and put them back there after Flow had placed them.
--    It wrote that copy while the screen was still in its remote-desktop
--    state, 8% off, and kept it. Flow's own saved places were overruled.
--    Now Flow tells the game not to keep its copy (SetUserPlaced(false),
--    SetDontSavePosition) and puts its frames back itself after login.
-- 2. Places were kept as distances from the screen's bottom-left corner, so on
--    a smaller screen everything slid up and right (the easy button crossed
--    the middle and its icons flipped sides; the tracker was pushed into the
--    corner). Now a place is kept from the nearest edge or the middle, as the
--    game does: ns.EdgeAnchor.
-- 3. Nothing was laid out again when the screen or the UI scale changed while
--    the game ran. Now every frame here is put back (out of a fight).
--
-- A moved frame says how it's put back: ns.Placed(frame, restore).
-------------------------------------------------------------------------------

local _, ns = ...
local SC = {}
ns.screenChange = SC

SC.SETTLE = 0.5    -- seconds after the screen changes before laying out again

-- Pure: where to keep a spot from: the nearest edge, or the middle, on each
-- axis (the screen in thirds). x, y: the spot from the bottom-left corner; w, h:
-- the screen, in the same units. -> the screen's anchor point, dx, dy
function ns.EdgeAnchor(x, y, w, h)
    local horiz, vert, dx, dy
    if x < w / 3 then horiz, dx = "LEFT", x
    elseif x > w * 2 / 3 then horiz, dx = "RIGHT", x - w
    else horiz, dx = "", x - w / 2 end
    if y < h / 3 then vert, dy = "BOTTOM", y
    elseif y > h * 2 / 3 then vert, dy = "TOP", y - h
    else vert, dy = "", y - h / 2 end
    local anchor = vert .. horiz
    if anchor == "" then anchor = "CENTER" end
    return anchor, dx, dy
end

-- Pins a frame's point (default its centre) to the screen by the nearest edge,
-- where it is now. -> { point, anchor, dx, dy } to save, or nil (not laid out)
function ns.PinToScreen(frame, point)
    point = point or "CENTER"
    local l, b, w, h = frame:GetRect()
    if not (l and w) then return nil end
    local x = (point:find("LEFT") and l) or (point:find("RIGHT") and l + w) or (l + w / 2)
    local y = (point:find("BOTTOM") and b) or (point:find("TOP") and b + h) or (b + h / 2)
    -- (The frame's own units: its scale may differ from the screen's.)
    local k = (UIParent:GetEffectiveScale() or 1) / (frame:GetEffectiveScale() or 1)
    local anchor, dx, dy = ns.EdgeAnchor(x, y, (UIParent:GetWidth() or 0) * k, (UIParent:GetHeight() or 0) * k)
    frame:ClearAllPoints()
    frame:SetPoint(point, UIParent, anchor, dx, dy)
    return { point, anchor, dx, dy }
end

-------------------------------------------------------------------------------
-- The frames, and keeping the game's copy out of it
-------------------------------------------------------------------------------
local placed, order = {}, {}
-- Tells the game not to keep its own copy of where this frame is. (A secure
-- frame can't be told in a fight: then it waits.)
function SC.NotUserPlaced(frame)
    if not frame then return false end
    if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return false end
    if frame.SetUserPlaced then pcall(frame.SetUserPlaced, frame, false) end
    if frame.SetDontSavePosition then pcall(frame.SetDontSavePosition, frame, true) end
    return true
end
-- A frame you can move: how to put it back where Flow keeps it.
function ns.Placed(frame, restore)
    if not frame then return end
    if not placed[frame] then order[#order + 1] = frame end
    placed[frame] = restore
    SC.NotUserPlaced(frame)
end
-- After a drag: the game mustn't keep its own copy (StartMoving makes it user placed).
function SC.AfterDrag(frame) SC.NotUserPlaced(frame) end

-- Puts every frame back. -> how many, and how many wait for the end of a fight. (26.51.47: in a fight Flow's
-- plain frames go back at once; only a secure one, which the game won't move then, waits. fight: stands in
-- for the game's lockdown, for the tests.)
local waiting
function SC.PutBack(why, fight)
    if fight == nil then fight = InCombatLockdown() and true or false end
    local n, held = 0, 0
    for _, frame in ipairs(order) do
        if not ns.MovableNow(frame, fight) then
            held = held + 1
        else
            SC.NotUserPlaced(frame)
            local restore = placed[frame]
            if restore and pcall(restore) then n = n + 1 end
        end
    end
    waiting = held > 0 and (why or waiting or "after the fight") or nil
    -- (The arrow's lines and the button's side are worked out again from the new place.)
    local arrow = _G.FlowNavArrow
    if arrow then arrow.stackSig = nil end
    ns:Log("screen", string.format("put %d Flow frame(s) back (%s); %s", n, tostring(why or "?"), SC.Size()))
    pcall(SC.Check)
    return n, held
end

-------------------------------------------------------------------------------
-- Looking for trouble by itself (0.35.549): "capture it in the future without
-- me having to tell you". Each one goes in the problems list (Problems.lua),
-- which the diagnostics carry.
-------------------------------------------------------------------------------
-- Pure: is less than half of a frame on the screen? l, b, w, h: the frame; sw, sh: the screen.
function SC.OffScreen(l, b, w, h, sw, sh)
    if not (l and b and w and h and sw and sh) or w <= 0 or h <= 0 then return false end
    local seenW = math.max(0, math.min(l + w, sw) - math.max(l, 0))
    local seenH = math.max(0, math.min(b + h, sh) - math.max(b, 0))
    return seenW * seenH < w * h / 2
end
-- Pure: the screen as one short text (to tell sessions apart).
function SC.ScreenKey(w, h, pw, ph)
    return string.format("%.0fx%.0f (window %sx%s)", w or 0, h or 0, tostring(pw or "?"), tostring(ph or "?"))
end
function SC.Check()
    local PR = ns.problems
    if not PR then return 0 end
    local found = 0
    -- The screen since last time (kept for the whole account: a screen isn't a character's).
    local pw, ph
    if GetPhysicalScreenSize then pw, ph = GetPhysicalScreenSize() end
    local key = SC.ScreenKey(UIParent:GetWidth(), UIParent:GetHeight(), pw, ph)
    if ns.db then
        local was = ns.db.screenLast
        if was and was ~= key then
            PR.Note("screen", "the screen", "changed size: " .. tostring(was) .. " -> " .. key)
            ns:Log("screen", "the screen changed size since last time: " .. tostring(was) .. " -> " .. key)
            found = found + 1
        end
        ns.db.screenLast = key
    end
    local k = UIParent:GetEffectiveScale() or 1
    local sw, sh = (UIParent:GetWidth() or 0) * k, (UIParent:GetHeight() or 0) * k
    for _, f in ipairs(order) do
        local name = f.GetName and f:GetName() or "a Flow frame"
        local okU, user = pcall(function() return f.IsUserPlaced and f:IsUserPlaced() end)
        if okU and user then
            PR.Note("screen", name, "the game kept its own copy of where it is (it puts it there over Flow's place)")
            found = found + 1
        end
        if f:IsShown() then
            local l, b, w, h = f:GetRect()
            local s = f:GetEffectiveScale() or 1
            if l and SC.OffScreen(l * s, b * s, w * s, h * s, sw, sh) then
                PR.Note("screen", name, string.format("mostly off the screen (%.0f, %.0f on %s)", l * s / k, b * s / k, key))
                found = found + 1
            end
        end
    end
    return found
end
function SC.Size()
    local w, h = UIParent:GetWidth() or 0, UIParent:GetHeight() or 0
    local pw, ph
    if GetPhysicalScreenSize then pw, ph = GetPhysicalScreenSize() end
    return string.format("screen %.0fx%.0f (window %sx%s pixels, scale %.3f)", w, h, tostring(pw or "?"), tostring(ph or "?"),
        UIParent:GetEffectiveScale() or 0)
end

-- Every Flow frame the game still keeps a copy of (old saves, frames that
-- aren't in the list): by name. -> how many it let go of
function SC.Sweep()
    local n = 0
    for name, f in pairs(_G) do
        if type(name) == "string" and name:sub(1, 4) == "Flow" and type(f) == "table" and type(f.IsUserPlaced) == "function" then
            local ok, user = pcall(f.IsUserPlaced, f)
            if ok and user and SC.NotUserPlaced(f) then n = n + 1 end
        end
    end
    return n
end

-- For the diagnostics: each frame, whether the game keeps a copy, and where it is.
function SC.Lines()
    local out = { "screen: " .. SC.Size() }
    for _, f in ipairs(order) do
        local ok, user = pcall(function() return f.IsUserPlaced and f:IsUserPlaced() end)
        local p, rel, a, x, y = f:GetPoint(1)
        -- (0.35.560: and what it hangs from: "where did button 3 go?")
        local relName = rel and rel.GetName and rel:GetName() or "UIParent"
        out[#out + 1] = string.format("  %s: %s of %s %s %.1f, %.1f%s%s", tostring(f.GetName and f:GetName() or "?"), tostring(p), tostring(relName), tostring(a),
            tonumber(x) or 0, tonumber(y) or 0, f:IsShown() and "" or " (hidden)", (ok and user) and " (the game keeps a copy!)" or "")
    end
    -- (26.53.86: the arrow and its lines, between the bar at the top and the game's red text)
    local okF, fit = pcall(ns.nav.FitLine)
    out[#out + 1] = "  " .. (okF and tostring(fit) or ("the arrow's lines: " .. tostring(fit)))
    return out
end

-------------------------------------------------------------------------------
-- When
-------------------------------------------------------------------------------
-- After login: Flow's places win over any copy the game put back.
local entered
ns:On("PLAYER_ENTERING_WORLD", function()
    if entered then return end
    entered = true
    ns.perf.After(1, function() pcall(SC.PutBack, "after login") end)
end)
-- The screen or the UI scale changed while the game ran.
local pending
local function changed(event)
    if pending then return end
    pending = true
    C_Timer.After(SC.SETTLE, function()
        pending = nil
        pcall(SC.PutBack, event)
    end)
end
ns:On("DISPLAY_SIZE_CHANGED", function() changed("the screen changed size") end)
ns:On("UI_SCALE_CHANGED", function() changed("the UI scale changed") end)
ns:On("PLAYER_REGEN_ENABLED", function() if waiting then pcall(SC.PutBack, waiting) end end)
-- Before the game writes its copy at logout: nothing of Flow's in it.
ns:On("PLAYER_LOGOUT", function()
    for _, f in ipairs(order) do SC.NotUserPlaced(f) end
    pcall(SC.Sweep)
end)

ns.commands.screen = function(arg)
    if (arg or ""):lower():match("^%s*fix") then
        local n, held = SC.PutBack("you asked (/flow screen fix)")
        ns:Print(string.format("put %d Flow frame(s) back where Flow keeps them.", n or 0)
            .. ((held or 0) > 0 and string.format(" %d of Flow's buttons go back after this fight.", held) or ""))
        return
    end
    for i, l in ipairs(SC.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow screen fix: put Flow's frames back where Flow keeps them now")
end
