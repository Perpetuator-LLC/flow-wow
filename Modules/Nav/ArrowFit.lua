-------------------------------------------------------------------------------
-- Flow - ArrowFit.lua
-- The arrow and its lines between Flow Top Bar and the game's red messages (26.53.86).
--
-- "Can we make it low enough profile that it just fits right up there between where the top bar in its
-- default mode with the XP and reputation bar shown under it, and the arrow ... you have the 2 lines, the
-- arrow, and then finally the bottom line." The bottom line (a custom route, a professions focus) lay on the
-- first red line ("Out of range"). The size and the gaps are in Nav.lua (N.ARROW_SIZE, N.ArrowGaps); here:
--   * the sum: where each part ends, and whether it fits (N.ArrowFit);
--   * a place saved for the bigger arrow, moved once so the step's name stays where it was (N.KeepPlace);
--   * the sum for your screen, in the diagnostics' "--- screen" (N.FitLine).
-- The game's red text is only read, never moved.
-------------------------------------------------------------------------------

local _, ns = ...
local N = ns.nav
if not N then return end

N.TITLE_H, N.SUB_H = 12, 10   -- the two lines' heights (GameFontNormal, GameFontHighlightSmall)
-- The arrow before 26.53.86: its frame, and the gap to the line above it.
N.ARROW_WAS = { size = 56, above = 4 }

-- Pure: where each part ends, from the top of the screen down, in the arrow's own units.
--   o.bar: the bottom of what's over it (Flow Top Bar and its strips; 0: nothing); o.top: where the step's name
--   starts (nil: its dark band right under the bar); o.title, o.sub, o.line: the lines' heights (line nil: none
--   under the arrow); o.size: the arrow's frame; o.above, o.below: the gaps beside it; o.red: where the game's red
--   text (with its band) starts, nil when it can't be told.
-- -> { title, sub, arrow, line (nil without one), ends, spare (nil without red), fits }
function N.ArrowFit(o)
    local at = {}
    at.top = o.top or ((o.bar or 0) + ns.errorBand.PAD_Y)
    at.title = at.top + (o.title or N.TITLE_H)
    at.sub = at.title + N.LINE_GAP + (o.sub or N.SUB_H)
    at.arrow = at.sub + (o.above or 0) + (o.size or N.ARROW_SIZE)
    at.ends = at.arrow
    if o.line then at.line = at.arrow + (o.below or 0) + o.line; at.ends = at.line end
    if o.red then at.spare = o.red - at.ends end
    at.fits = at.spare == nil or at.spare >= 0
    return at
end

-- Pure: a saved place with the arrow's middle where it was, whatever point of the arrow it's kept by.
--   q: { point, relativePoint, x, y }; was, now: the arrow's size then and now; up: how much higher as well.
function N.SamePlace(q, was, now, up)
    local p, d = tostring(q[1]), (was - now) / 2
    local x, y = tonumber(q[3]) or 0, (tonumber(q[4]) or 0) + (up or 0)
    if p:find("LEFT") then x = x + d elseif p:find("RIGHT") then x = x - d end
    if p:find("BOTTOM") then y = y + d elseif p:find("TOP") then y = y - d end
    return { q[1], q[2], x, y }
end

-- Pure: how much higher the arrow's middle goes so the step's name stays where it was: 0 unless its text sat
-- against the screen's top edge or the bar there (less than a line of text would fit between).
--   middle: the arrow's middle, from the top of the screen; screenH; bar: the bar's bottom, from the top;
--   lock: N.TextSide(); above: the gap over the arrow now
function N.TitleRise(middle, screenH, bar, lock, above)
    local was = N.ARROW_WAS
    if lock == "below" or (lock ~= "above" and middle > screenH / 2) then return 0 end
    local words = middle - was.size / 2 - was.above          -- the distance line's bottom edge
    local top = words - N.SUB_H - N.LINE_GAP - N.TITLE_H     -- the step's name's top edge
    if lock ~= "above" and top < 1 then return 0 end          -- (no room above: its text hung below the arrow)
    if math.abs(top - bar) >= N.TITLE_H then return 0 end
    return (was.size / 2 + was.above) - (N.ARROW_SIZE / 2 + above)
end

-- Once: a place saved for the bigger arrow. After login and when the screen changes, as Flow puts its frames back
-- (ScreenChange.lua). nav.pointSize is the size the saved place is for. -> true when it was moved
function N.KeepPlace(f)
    local nav = ns.db.nav
    if nav.pointSize == N.ARROW_SIZE then return false end
    local q = nav.point
    if type(q) ~= "table" then nav.pointSize = N.ARROW_SIZE return false end
    if not ns.MovableNow(f) then return false end
    local function put(p) f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    local p = N.SamePlace(q, N.ARROW_WAS.size, N.ARROW_SIZE)
    put(p)
    local _, cy = f:GetCenter()
    if not cy then put(q) return false end   -- (not laid out yet: the next time)
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local screenH = (UIParent:GetHeight() or 768) / k
    local up = N.TitleRise(screenH - cy, screenH, ns.infoBar.Ends() / k, N.TextSide(), (N.ArrowGaps(N:ArrowStyle())))
    p[4] = p[4] + up
    put(p)
    nav.point, nav.pointSize = p, N.ARROW_SIZE
    f.stackSig = nil
    ns:Log("screen", string.format("the arrow is smaller now: its place %s, middle %.1f from the top (was %.1f)",
        up ~= 0 and "moved up so the step's name stays where it was" or "kept", screenH - cy - up, screenH - cy))
    return true
end

-- The sum for this screen, in the screen's units: for the diagnostics.
function N.FitLine()
    local f = N.arrowFrame
    local red, bar = ns.errorBand.Starts(), ns.infoBar.Ends()
    local tail = string.format("the bar ends at %.1f, the red text starts at %s", bar, red and string.format("%.1f", red) or "?")
    local top = f and f:IsVisible() and f.stackSide == "above" and f.text:GetTop()
    if not top then return "the arrow's lines: not above it on the screen now; " .. tail end
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local line   -- (all the lines under the arrow together)
    for _, l in ipairs(f.stackOther or {}) do line = (line and line + N.LINE_GAP or 0) + l.h end
    -- (The gaps as they were laid out: the long profession arrow, or its echo, asks for more.)
    local at = N.ArrowFit({ top = (UIParent:GetHeight() or 768) / k - top, title = f.text:GetHeight(), sub = f.sub:GetHeight(),
        above = f.stackFirst, below = f.stackOtherFirst, line = line, red = red and red / k })
    return string.format("the arrow's lines, from the top: name %.1f to %.1f, distance to %.1f, arrow to %.1f, line under it %s; %s%s", at.top * k, at.title * k,
        at.sub * k, at.arrow * k, at.line and string.format("to %.1f", at.line * k) or "none", tail,
        at.spare and at.top * k < red and string.format(": %s by %.1f", at.fits and "fits" or "goes past", math.abs(at.spare) * k) or "")
end
