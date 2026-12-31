-------------------------------------------------------------------------------
-- Flow - Tests/ArrowFit.lua
-- Self-tests for 26.53.86: the arrow and its lines between Flow Top Bar and the game's red messages.
-- The numbers are the player's screen (3840x2160, 1200 units high), measured on screenshots of 27 and 29 Dec.
-------------------------------------------------------------------------------

local _, ns = ...
local with = ns.tests.With

local SCREEN, BAR, RED = 1200, 32.8, 118.9
-- The sum as Flow lays it out, with an arrow style.
local function fit(o, style)
    local N = ns.nav
    o.above, o.below = N.ArrowGaps(style)
    return N.ArrowFit(o)
end

ns:Register("test", "arrow fit: two lines, the arrow and the line under it end above the red text", function(t)
    local N = ns.nav
    for _, top in ipairs({ 34.3, 36.6 }) do   -- (where the step's name stood on 29 Dec, and on 30 Dec)
        local at = fit({ top = top, line = 10, red = RED })
        t:ok(at.fits and at.spare >= 1, string.format("name at %.1f: ends at %.1f, %.1f to spare", top, at.ends, at.spare))
    end
    local at = fit({ bar = BAR, line = 10, red = RED })
    t:near(at.top, BAR + ns.errorBand.PAD_Y, 0.01, "no place given: the name's dark band right under the bar")
    t:ok(at.top < at.title and at.title < at.sub and at.sub < at.arrow and at.arrow < at.line and at.line == at.ends, "one under the other")
    t:near(at.arrow - at.sub, N.ARROW_SIZE + (N.ArrowGaps()), 0.01, "the arrow's frame right under the distance")
    for _, style in ipairs({ "modern", "3d", "flat" }) do t:ok(fit({ bar = BAR, line = 10, red = RED }, style).fits, "every style: " .. style) end
    -- The arrow as it was: over the red text, on the same screen.
    local was = N.ArrowFit({ top = 34.3, size = 56, above = 4, below = 5, line = 10, red = RED })
    t:ok(not was.fits and was.spare < -10, "at its old size it didn't")
    t:near(was.arrow, 118.3, 0.1, "(and the sum gives what was measured: the frame's end")
    t:near(was.line, 133.3, 0.6, "and the bottom line's)")
    -- Without the strips, without the bar, without a line under it, with no red text to read.
    t:ok(fit({ bar = 22, line = 10, red = RED }).spare > at.spare + 10, "without the XP and reputation strips: more room")
    t:ok(fit({ bar = 0, line = 10, red = RED }).spare > at.spare + 32, "without Flow Top Bar: more still")
    local none = fit({ bar = BAR, red = RED })
    t:ok(none.line == nil and none.ends == none.arrow and none.arrow == at.arrow and none.title == at.title, "no line under it: nothing else moves")
    t:ok(fit({ bar = BAR, line = 10 }).spare == nil and fit({ bar = BAR, line = 10 }).fits, "red text that can't be read: no promise, no complaint")
    -- The game's own frames and Flow's are both in the screen's units: any UI scale gives the same sum. An arrow sized by hand doesn't.
    for _, k in ipairs({ 0.8, 1 }) do t:ok(fit({ bar = BAR / k, line = 10, red = RED / k }).fits, "the arrow at " .. k) end
    t:ok(not fit({ bar = BAR / 1.3, line = 10, red = RED / 1.3 }).fits, "made a third bigger by hand: it goes past, and says so")
end)

ns:Register("test", "arrow fit: it turns all the way round without touching a line, in each style", function(t)
    local N = ns.nav
    for style, reach in pairs(N.ARROW_REACH) do
        local above, below = N.ArrowGaps(style)
        t:ok(N.ARROW_SIZE / 2 + above > reach[1] * N.ARROW_K + 0.5, style .. ": clear of the line above")
        t:ok(N.ARROW_SIZE / 2 + below > reach[2] * N.ARROW_K + 0.5, style .. ": clear of the line below")
    end
    -- The 3D arrow's corners, turned: its slab floats up to 11.1 over the ground, its shadow lies 5 under it.
    local hi, lo = 0, 0
    for deg = 0, 355, 5 do
        for _, p in ipairs({ { 0, 26 }, { -18, -16 }, { 18, -16 } }) do
            local _, y = N.Project3D(p[1], p[2], math.rad(deg))
            hi, lo = math.max(hi, y + 11.1 + 1.3), math.min(lo, y - 5 - 3.5)
        end
    end
    t:ok(hi <= N.ARROW_REACH["3d"][1] and -lo <= N.ARROW_REACH["3d"][2], string.format("3D: %.1f up, %.1f down, within what's said", hi, -lo))
    t:near(N.ARROW_K, N.ARROW_SIZE / 56, 0.001, "all of it from the one size")
    t:ok(N.PROF_LEN / 2 < N.ARROW_SIZE / 2 + N.NeedleClearance(nil), "the long profession arrow too")
end)

ns:Register("test", "arrow fit: a place against the bar or the edge keeps the step's name where it was, any other its middle", function(t)
    local N = ns.nav
    local above = N.ArrowGaps("modern")
    local rise = 32 - N.ARROW_SIZE / 2 - above   -- (the distance line's bottom edge was 28 + 4 over the middle)
    local function up(middle, bar, lock) return N.TitleRise(middle, SCREEN, bar, lock, above) end
    t:eq(up(90.3, BAR), rise, "the player's place of 29 Dec")
    t:eq(up(92.6, BAR), rise, "and of 30 Dec")
    -- The name's top edge before and after.
    local before = 92.6 - 28 - 4 - N.SUB_H - N.LINE_GAP - N.TITLE_H
    local after = 92.6 - rise - N.ARROW_SIZE / 2 - above - N.SUB_H - N.LINE_GAP - N.TITLE_H
    t:near(after, before, 0.01, "the name hasn't moved")
    t:ok(fit({ top = after, line = 10, red = RED }).fits, "and there it fits")
    t:eq(up(59, 0), rise, "no bar, its text on the screen's edge (the magnet's stop)")
    t:eq(up(90.3, 0), 0, "no bar and the text well below the edge: left alone")
    t:eq(up(160, BAR), 0, "further down the screen: left alone")
    t:eq(up(28, 0), 0, "the arrow itself on the edge, its text below it: left alone")
    t:eq(up(90.3, BAR, "below"), 0, "its text locked below it: left alone")
    t:eq(up(900, BAR), 0, "the bottom half: left alone")
    -- Whatever point of the arrow a place is kept by, its middle stays.
    local function middle(q, size)
        local d = size / 2
        return q[3] + (q[1]:find("LEFT") and d or q[1]:find("RIGHT") and -d or 0), q[4] + (q[1]:find("BOTTOM") and d or q[1]:find("TOP") and -d or 0)
    end
    for _, p in ipairs({ "CENTER", "TOP", "BOTTOM", "LEFT", "RIGHT", "TOPLEFT", "BOTTOMRIGHT" }) do
        local q = { p, "TOP", 10, -90 }
        local n = N.SamePlace(q, 56, N.ARROW_SIZE)
        local x, y = middle(q, 56)
        local x2, y2 = middle(n, N.ARROW_SIZE)
        t:ok(math.abs(x - x2) < 0.01 and math.abs(y - y2) < 0.01 and n[1] == p and n[2] == "TOP", "kept by its " .. p)
    end
end)

-- The real arrow, put where the player's was: moved once, and never again.
ns:Register("test", "arrow fit: a saved place is moved once; one dragged since isn't", function(t)
    local N, nav = ns.nav, ns.db.nav
    local f = N.arrowFrame
    if not f or not ns.MovableNow(f) then t:ok(true, "(no arrow, or not now)") return end
    local point, size = nav.point, nav.pointSize
    local pts = { f:GetPoint(1) }
    with(ns, "Log", function() end, function() with(N, "TextSide", function() return nil end, function()
        with(ns.infoBar, "Ends", function() return BAR end, function()
            nav.point, nav.pointSize = { "CENTER", "TOP", 0, -92.6 }, nil
            local moved = N.KeepPlace(f)
            t:ok(moved and nav.pointSize == N.ARROW_SIZE, "a place from the bigger arrow: moved, and noted")
            local above = N.ArrowGaps(N:ArrowStyle())
            t:near(nav.point[4], -(92.6 - 32 + N.ARROW_SIZE / 2 + above), 0.01, "the step's name where it was")
            local y = nav.point[4]
            t:ok(not N.KeepPlace(f) and nav.point[4] == y, "the next login: nothing")
            nav.point, nav.pointSize = { "CENTER", "CENTER", 40, 30 }, nil
            t:ok(N.KeepPlace(f) and nav.point[3] == 40 and nav.point[4] == 30, "in the middle of the screen: as it was")
            nav.point, nav.pointSize = nil, nil
            t:ok(not N.KeepPlace(f) and nav.point == nil and nav.pointSize == N.ARROW_SIZE, "never moved: nothing to move")
            nav.pointSize = nil
            t:runs("a drag's end", f.savePlace)
            t:eq(nav.pointSize, N.ARROW_SIZE, "a drag saves a place for the arrow as it is now")
        end)
    end) end)
    nav.point, nav.pointSize = point, size
    f:ClearAllPoints()
    if pts[1] then f:SetPoint(unpack(pts)) end
    f.stackSig = nil
end)

ns:Register("test", "arrow fit: on the real arrow a line under it comes and goes and nothing else moves", function(t)
    local N = ns.nav
    local f = N.arrowFrame
    if not (f and f.text and f:IsVisible()) then t:ok(true, "(no arrow on screen)") return end
    local title, sub = f.text:GetText(), f.sub:GetText()
    local F = ns.focus
    local had = F.toggle
    local line = CreateFrame("Button", nil, f)
    line.text = line:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    line.text:SetAllPoints()
    line.text:SetText("Custom route: The Drowned City first, then the rest")
    local function places()
        f.stackSig = nil
        N.LayoutLines(f)
        local _, _, _, _, y1 = f.text:GetPoint(1)
        local _, _, _, _, y2 = f.sub:GetPoint(1)
        return y1, y2, f:GetHeight()
    end
    f.text:SetText("The Gurubashi Legends of Old: 0 -> 1")
    f.sub:SetText("1048 yd ~2m 57s")
    with(N, "TextSide", function() return "above" end, function()
        F.toggle = line
        local a1, a2, ah = places()
        local l
        for _, o in ipairs(f.stackOther or {}) do if o.key == "custom" then l = o end end
        t:ok(l ~= nil, "the custom route's line is under the arrow")
        t:near(ah, N.ARROW_SIZE, 0.01, "the arrow's size")
        if l and #f.stackOther == 1 and not f.prof:IsShown() then
            local _, below = N.ArrowGaps(N:ArrowStyle())
            local p, rel, _, _, y = line:GetPoint(1)
            t:ok(p == "TOP" and rel == f, "hung from the arrow's bottom")
            t:near(-y + (math.max(16, l.h) - l.h) / 2, below, 0.01, "its words right after the gap, whatever the button's height")
        end
        line:Hide()
        local b1, b2, bh = places()
        t:ok(math.abs(a1 - b1) < 0.01 and math.abs(a2 - b2) < 0.01 and ah == bh, "gone: the two top lines and the arrow stay")
    end)
    F.toggle = had
    line:Hide()
    f.text:SetText(title or "")
    f.sub:SetText(sub or "")
    f.stackSig = nil
    N.LayoutLines(f)
end)

ns:Register("test", "arrow fit: the bar's end and the red text are read from the frames themselves, and the diagnostics have the sum", function(t)
    local IB, EB = ns.infoBar, ns.errorBand
    local function ends(screen)
        local at
        with(ns.db, "screen", screen, function() at = IB.Ends() end)
        return at
    end
    local both = ends({ infoBar = true })
    local bar = ends({ infoBar = true, infoBarProgress = false })
    t:ok(bar > 0 and bar < both, "at the top: the bar, and its strips when they're on")
    t:eq(ends({ infoBar = false }), 0, "no Flow Top Bar: nothing over the arrow")
    t:eq(ends({ infoBar = true, infoBarDock = "bottom" }), 0, "docked at the bottom: nothing over the arrow")
    local red = EB.Starts()
    local top = UIErrorsFrame and ns.api.Safe(UIErrorsFrame:GetTop())
    t:ok(top == nil and red == nil or type(red) == "number", "the red text's start: " .. tostring(red))
    local said = ns.nav.FitLine()
    t:ok(said:find("red text starts at", 1, true) ~= nil, "in the diagnostics: " .. said)
end)
