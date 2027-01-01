-------------------------------------------------------------------------------
-- Flow - UI/CastFace.lua
-- (26.53.290) What a cast bar of Flow's looks like, one for all of them: Flow Cast Bar (Rotation/CastBar.lua), the bar of a crafting batch where
-- that stands alone (Crafting/CraftBar.lua), and their sample in Flow HUD.
--
--   CF.New(f)                    gives the frame its parts:
--       f.icon      at its left, inside the frame: so a bar that's centred is centred with its icon
--       f.bar       what fills; f.stretch under it is its track, and Flow Cast Bar's blue end
--       f.line      that end's fine line
--       f.whole     a thin line along the lower edge, inside the bar: the whole batch, over the cast in hand
--       f.name, f.secs
--   CF.Lay(f, w, h, icon, secs)  where they stand, by the size, the line round Flow's bars and the screen's pixels
--   CF.Say(f, name, count)       its name. With a count behind it ("3/10"), a name too long for the bar is cut and the count stays whole
--   CF.Secs(f, words)            what stands at the right
--   CF.Whole(f, at, of)          how far the whole is (nil: no line)
-- It asks for no choice of yours and runs nothing: whoever uses it does.
-------------------------------------------------------------------------------

local _, ns = ...
local CF = {}
ns.castFace = CF

CF.PAD = 4               -- beside the words
CF.SECS = 3.6            -- the seconds' room beside a name with a count, in heights of a letter ("12m 30s")

function CF.New(f)
    f.black = ns.barParts.Black(f)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local level = f:GetFrameLevel()
    f.stretch = ns.ui.Bar(f, { area = "cast" })
    f.stretch:SetFrameLevel(level + 1)
    f.stretch:SetMinMaxValues(0, 1)
    f.stretch:SetValue(0)
    ns.barParts.Track(f.stretch)
    f.bar = ns.ui.Bar(f, { area = "cast" })
    f.bar:SetFrameLevel(level + 2)
    f.whole = ns.ui.Bar(f, { area = "cast" })
    f.whole:SetFrameLevel(level + 3)
    ns.barParts.Track(f.whole)
    local w = ns.theme.batch
    f.whole:SetStatusBarColor(w[1], w[2], w[3], 1)
    f.whole:Hide()
    f.top = CreateFrame("Frame", nil, f)
    f.top:SetAllPoints()
    f.top:SetFrameLevel(level + 4)
    f.line = f.top:CreateTexture(nil, "ARTWORK")
    local c = ns.theme.queued
    f.line:SetColorTexture(c[1], c[2], c[3], 1)
    f.line:Hide()
    f.secs = f.top:CreateFontString(nil, "OVERLAY")
    f.secs:SetPoint("RIGHT", f.bar, "RIGHT", -CF.PAD, 0)
    f.secs:SetJustifyH("RIGHT")
    f.name = f.top:CreateFontString(nil, "OVERLAY")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    return f
end

function CF.Lay(f, w, h, icon, secs)
    local BP = ns.barParts
    local k = BP.PixelsOf(f)
    local edge, px = BP.Edge(ns.style.Line(), k), BP.Px(1, k)
    f:SetSize(w, h)
    BP.Behind(f.black, f, 0, h, "black", edge)
    local x = 0
    f.icon:SetShown(icon)
    if icon then x = h + math.max(edge, px) end
    f.icon:SetSize(h, h)
    for _, b in ipairs({ f.stretch, f.bar }) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, 0)
        b:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    end
    local thin = math.max(2 * px, BP.Px(h * 0.12, k))
    f.whole:ClearAllPoints()
    f.whole:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, 0)
    f.whole:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.whole:SetHeight(thin)
    ns.bars.High(f.whole, thin)
    f.line:SetWidth(px)
    local letters = math.floor(math.max(9, math.min(16, h * 0.58)) + 0.5)
    ns.style.Letters(f.name, letters)
    ns.style.Letters(f.secs, letters)
    f.secs:SetShown(secs)
    f.name:ClearAllPoints()
    f.name:SetPoint("LEFT", f.bar, "LEFT", CF.PAD, 0)
    if secs then f.name:SetPoint("RIGHT", f.secs, "LEFT", -CF.PAD, 0) else f.name:SetPoint("RIGHT", f.bar, "RIGHT", -CF.PAD, 0) end
    f.room = w - x - 2 * CF.PAD - (secs and letters * CF.SECS + CF.PAD or 0)
    f.said = nil
end

-- Pure: the name and its count, the name cut until fits(words) says yes. (Never inside a letter of more than one byte.)
function CF.Cut(name, count, fits)
    local words, n = name .. " " .. count, #name
    while n > 1 and not fits(words) do
        n = n - 1
        while n > 1 and (name:byte(n + 1) or 0) >= 128 and name:byte(n + 1) < 192 do n = n - 1 end
        words = name:sub(1, n):gsub("%s+$", "") .. "... " .. count
    end
    return words
end
-- (Without a count the name may be one the game hides: it's written and never looked at.)
function CF.Say(f, name, count)
    if not count then
        f.said = nil
        f.name:SetText(name)
        return
    end
    if f.said == name and f.count == count then return end
    f.said, f.count = name, count
    CF.Cut(name, count, function(words)
        f.name:SetText(words)
        return (ns.textFit.FullWidth(f.name) or 0) <= f.room
    end)
end
-- (f.secsSaid = nil where something else wrote there: what the game hides can't be compared.)
function CF.Secs(f, words)
    if f.secsSaid == words then return end
    f.secsSaid = words
    f.secs:SetText(words)
end
-- The blue end: `long` of `total` from the bar's end back (right: that's its right end), with its line; 0: none. total may be a number the game
-- hides: it works out itself how wide that is.
function CF.Ends(f, long, total, right)
    local shown = long > 0
    f.stretch:SetMinMaxValues(0, shown and total or 1)
    f.stretch:SetValue(long)
    f.stretch:SetReverseFill(right)
    local fill, side = f.stretch:GetStatusBarTexture(), right and "LEFT" or "RIGHT"
    f.line:ClearAllPoints()
    f.line:SetPoint("TOP" .. side, fill, "TOP" .. side)
    f.line:SetPoint("BOTTOM" .. side, fill, "BOTTOM" .. side)
    f.line:SetShown(shown)
end
function CF.Whole(f, at, of)
    f.whole:SetShown(at ~= nil)
    if at then f.whole:SetMinMaxValues(0, of); f.whole:SetValue(at) end
end
