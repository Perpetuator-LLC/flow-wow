-------------------------------------------------------------------------------
-- Flow - UI/BarParts.lua
-- (26.53.156) The parts a plate or a unit frame is put together from, each of use by itself at any width and height. A nameplate
-- (PlateSlim.lua) is one way to put them together, a unit frame may be another:
--
--   the bar            ns.ui.Bar (UI/Bar.lua), in the style you picked
--   whole pixels       BP.PerUnit, BP.Px: a thin line is never blurred, nor gone
--   the gap            BP.Gap: clear, black or none; BP.Black and BP.Behind draw the black one
--   a line round them  BP.LINES, BP.Edge (26.53.237): black, so many of the screen's pixels, round every bar; between two it's one line, and no gap
--   lines in a column  BP.Stack
--   words in a bar     BP.Into
--   health in words    BP.Health: amount, percent, both, full, ends, apart (ns.numbers writes them, hidden or not)
--   which of them      BP.MIXES, BP.NumberTicks: amount, total and percent, each ticked or not; BP.Shorter, BP.Without: where there isn't the room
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
-- between: "clear", "black" or "none"; edge: the line round them (BP.Edge), which is all there is between two then. -> units between two bars
function BP.Gap(between, k, edge)
    if edge and edge > 0 then return edge end
    return between == "none" and 0 or BP.Px(BP.GAP, k)
end
BP.LINES = {
    { key = "0", label = "None" },
    { key = "1", label = "1 pixel", tip = "A thin black line round every bar. Bars that touch share it: no gap between them." },
    { key = "2", label = "2 pixels", tip = "The same, twice as wide." },
}
-- line: a key of those. -> how wide, in units: whole pixels of the screen
function BP.Edge(line, k) return (tonumber(line) or 0) / k end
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
    ns.bars.High(region, h)        -- (a very thin bar gets a fill made for one)
end
-- The black behind a column of bars: what shows of it is only what's between them.
function BP.Black(f)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    t:SetColorTexture(0, 0, 0, 1)
    t:Hide()
    return t
end
-- x, w: where the bars begin and how wide they are (nil: all of f). edge: the line round them, outside of the bars.
function BP.Behind(black, f, top, foot, between, edge, x, w)
    edge = edge or 0
    local shown = between ~= "clear" or edge > 0
    black:SetShown(shown)
    if not shown then return end
    black:ClearAllPoints()
    black:SetPoint("TOPLEFT", f, "TOPLEFT", (x or 0) - edge, edge - top)
    if w then black:SetWidth(w + 2 * edge) else black:SetPoint("TOPRIGHT", f, "TOPRIGHT", edge, edge - top) end
    black:SetHeight(foot - top + 2 * edge)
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
-- (26.53.237) "Amount, total, percent": three ticks, any mix, in place of a list with a few of them. What's saved is one word for each mix (the
-- first four of them from before). says: what BP.Health writes for it. The total alone is the amount and the total.
BP.MIXES = {
    { key = "full", label = "Amount / total (%)", amount = true, total = true, percent = true, says = "full" },
    { key = "total", label = "Amount / total", amount = true, total = true, says = "health" },
    { key = "amount", label = "Amount", amount = true, says = "amount" },
    { key = "percent", label = "Percent", percent = true, says = "percent" },
    { key = "pair", label = "Amount (%)", amount = true, percent = true, says = "both" },
    { key = "onlytotal", label = "Total", total = true, says = "health" },
    { key = "totalpercent", label = "Total (%)", total = true, percent = true, says = "full" },
    { key = "none", label = "None", says = "" },
}
local mixes = {}
for _, m in ipairs(BP.MIXES) do mixes[m.key] = m end
function BP.Mix(key) return mixes[key] or BP.MIXES[1] end
-- The mix with one of the three turned on or off. -> its key
function BP.Mixed(key, part, on)
    local was = BP.Mix(key)
    for _, m in ipairs(BP.MIXES) do
        local same = true
        for _, p in ipairs({ "amount", "total", "percent" }) do
            local want
            if p == part then want = on else want = was[p] end
            same = same and (m[p] or false) == (want or false)
        end
        if same then return m.key end
    end
end
-- The three ticks for a page (ns.ui.ChoiceLines). get() -> a mix's key; set(key).
local PARTS = {
    { "amount", "Amount", "What's left: 1.24K." },
    { "total", "Total", "All there can be, behind what's left: 1.24K/2.01K. Without the room for it, it goes first." },
    { "percent", "Percent", "62%. Without the room for it, it goes after the total." },
}
function BP.NumberTicks(get, set)
    local out = {}
    for i, p in ipairs(PARTS) do
        out[i] = { key = p[1], label = p[2], tip = p[3], get = function() return BP.Mix(get())[p[1]] or false end, set = function(on) set(BP.Mixed(get(), p[1], on)) end }
    end
    return out
end
-- Where it's too narrow: the total goes, then the percent. Never something else than what was asked for. width(what) -> how wide that is.
BP.LESS = { full = "both", both = "amount", health = "amount", ends = "apart", apart = "amount" }
function BP.Shorter(what, room, width)
    while BP.LESS[what] and width(what) > room do what = BP.LESS[what] end
    return what
end
-- What of it went, in words; nil: nothing.
local HAS = { full = 3, ends = 3, health = 1, both = 2, apart = 2 }         -- (1: the total, 2: the percent)
function BP.Without(asked, what)
    local gone = (HAS[asked] or 0) - (HAS[what] or 0)
    return gone == 3 and "the total and the percent" or gone == 2 and "the percent" or gone == 1 and "the total" or nil
end
-- texts: { health, percent }, two texts. what: "health" 1.24K/2.01K, "amount" 1.24K, "percent" 62%, "both" 1.24K (62%), "full" 1.24K/2.01K (62%);
-- "ends": 1.24K/2.01K in the one, the percent in the other; "apart": 1.24K and the percent. Where the game gives no percent for a health it
-- hides, the amount stands there.
-- power: it's mana, rage or energy, not health. -> true when an amount stands in the place of a percent
function BP.Health(texts, what, unit, cur, max, power)
    local NU = ns.numbers
    if what == "health" or what == "ends" then NU.Health(texts.health, cur, max)
    elseif what == "both" then NU.Both(texts.health, unit, cur, max, false, power)
    elseif what == "full" then NU.Both(texts.health, unit, cur, max, true, power)
    elseif what == "amount" or what == "apart" then NU.Health(texts.health, cur) end
    if what ~= "percent" and what ~= "ends" and what ~= "apart" then return false end
    if NU.Percent(texts.percent, unit, cur, max, power) or not (NU.Hidden(cur) or NU.Hidden(max)) then return false end
    NU.NoPercent()
    if what ~= "percent" then return false end                          -- (the amount is there already, in the other)
    return NU.Health(texts.percent, cur)
end
