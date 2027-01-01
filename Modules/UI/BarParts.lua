-------------------------------------------------------------------------------
-- Flow - UI/BarParts.lua
-- (26.53.156) The parts a plate or a unit frame is put together from, each of use by itself at any width and height. A nameplate
-- (PlateSlim.lua) is one way to put them together, a unit frame may be another:
--
--   the bar            ns.ui.Bar (UI/Bar.lua), in the style you picked
--   whole pixels       BP.PerUnit, BP.Px: a thin line is never blurred, nor gone
--   the gap            BP.Gap: clear, black or none; BP.Black and BP.Behind draw the black one
--   lines in a column  BP.Stack
--   words in a bar     BP.Into
--   health in words    BP.Health: amount, percent, both, full, ends (ns.numbers writes them, hidden or not)
--   a line on a bar    BP.Notch: at a share of it
--   a cast             ns.castLine (UI/CastLine.lua): a bar that grows smoothly, its seconds and colours
--   level and signs    ns.plateSquare (PlateSquare.lua): Q.New, Q.Set, Q.Put
--   a picture          the same file: Q.NewPicture, Q.PictureSize, Q.Picture (round, or square where it moves), Q.Ring (the dragon round it)
--
-- None of them knows whose bar it is, and none asks for a choice of yours: whoever uses them says so.
-------------------------------------------------------------------------------

local _, ns = ...
local BP = {}
ns.barParts = BP

BP.GAP = 1                                       -- units between two bars
BP.TRACK = { 0.05, 0.05, 0.07, 0.85 }            -- what's behind a bar's fill

-------------------------------------------------------------------------------
-- Where things stand (pure)
-------------------------------------------------------------------------------
-- How many of the screen's own pixels one unit is. scale: the frame's whole scale; high: the screen's height in pixels.
function BP.PerUnit(scale, high)
    scale, high = tonumber(scale) or 1, tonumber(high) or 768
    local k = scale * high / 768
    return k > 0 and k or 1
end
-- The same for a frame as it stands on the screen now.
local high
function BP.PixelsOf(f)
    local Safe = ns.api.Safe
    if not high then
        local h
        if GetPhysicalScreenSize then h = select(2, GetPhysicalScreenSize()) end
        high = tonumber(Safe(h)) or 768
    end
    return BP.PerUnit(Safe(f:GetEffectiveScale()) or Safe(UIParent:GetEffectiveScale()), high)
end
ns:On("DISPLAY_SIZE_CHANGED", function() high = nil end)
-- A thickness of `units`, in units again, that is a whole number of pixels and never less than one.
function BP.Px(units, k) return math.max(1, math.floor(units * k + 0.5)) / k end
-- between: "clear", "black" or "none". -> units between two bars
function BP.Gap(between, k) return between == "none" and 0 or BP.Px(BP.GAP, k) end
-- Bars under each other, from the top: key, shown, key, shown, ... Each one's height is out[key]; where its top is goes to
-- out[key .. "Y"] (one that isn't shown: where it would be, and it takes no room). -> where the last one ends
function BP.Stack(out, gap, ...)
    local y = 0
    for i = 1, select("#", ...), 2 do
        local key, shown = select(i, ...)
        out[key .. "Y"] = y
        if shown then y = y + out[key] + gap end
    end
    return y > 0 and y - gap or 0
end

-------------------------------------------------------------------------------
-- Drawing them
-------------------------------------------------------------------------------
function BP.Track(bar)
    local c = BP.TRACK
    local t = bar:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(bar)
    t:SetColorTexture(c[1], c[2], c[3], c[4])
    return t
end
-- A region across `f`, y under its top, h high.
function BP.Line(f, y, h, region)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    region:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
    region:SetHeight(h)
end
-- The black behind a column of bars: what shows of it is only what's between them.
function BP.Black(f)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    t:SetColorTexture(0, 0, 0, 1)
    t:Hide()
    return t
end
function BP.Behind(black, f, top, foot, between)
    black:SetShown(between ~= "clear")
    if between ~= "clear" then BP.Line(f, top, foot - top, black) end
end
-- A text at an end of a bar: side "LEFT" or "RIGHT", `inset` from it, `wide` at most.
function BP.Into(t, bar, side, wide, inset)
    t:ClearAllPoints()
    t:SetPoint(side, bar, side, side == "LEFT" and inset or -inset, 0)
    t:SetWidth(wide)
    t:SetJustifyH(side)
end
-- A thin light line across a bar at a share of it. No value is compared, so it holds where the game hides them.
function BP.NewNotch(bar)
    local t = bar:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, 0.9)
    t:Hide()
    return t
end
function BP.Notch(t, bar, share, wide, high, k)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT", bar, "TOPLEFT", math.floor(wide * share * k + 0.5) / k, 0)
    t:SetSize(BP.Px(1, k), high)
end

-------------------------------------------------------------------------------
-- Health in words
-------------------------------------------------------------------------------
-- texts: { health, percent }, two texts. what: "health" 1.24K/2.01K, "amount" 1.24K, "percent" 62%, "both" 1.24K (62%), "full" 1.24K/2.01K (62%);
-- "ends": 1.24K/2.01K in the one, the percent in the other. Where the game gives no percent for a health it hides, the amount stands there.
-- -> true when an amount stands in the place of a percent
function BP.Health(texts, what, unit, cur, max)
    local NU = ns.numbers
    if what == "health" or what == "ends" then NU.Health(texts.health, cur, max)
    elseif what == "both" then NU.Both(texts.health, unit, cur, max)
    elseif what == "full" then NU.Both(texts.health, unit, cur, max, true)
    elseif what == "amount" then NU.Health(texts.health, cur) end
    if what ~= "percent" and what ~= "ends" then return false end
    if NU.Percent(texts.percent, unit, cur, max) or not (NU.Hidden(cur) or NU.Hidden(max)) then return false end
    NU.NoPercent()
    if what ~= "percent" then return false end                          -- (the amount is there already, in the other)
    return NU.Health(texts.percent, cur)
end
