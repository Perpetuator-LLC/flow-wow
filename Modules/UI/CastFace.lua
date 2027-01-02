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
--   CF.Secs(f, words)            what stands at the right. Said before the name: a name with a count leaves it the room of its widest (CF.WIDEST), so
--                                neither the time nor the count is ever cut, and nothing moves as the time goes. On a bar too small for that both have smaller letters
--   CF.Whole(f, at, of)          how far the whole is (nil: no line)
-- It asks for no choice of yours and runs nothing: whoever uses it does.
-------------------------------------------------------------------------------

local _, ns = ...
local CF = {}
ns.castFace = CF

CF.PAD = 4               -- beside the words
-- (26.53.303) "The total time until complete, I think, or maybe I missed it": it was there, as "1m 4s", where a cast's own seconds stand. So it says "left".
CF.WIDEST = { "58s left", "8m 48s left", "58m 48s left" }     -- the widest a time of so many letters can be, shortest first
CF.SECS = 0.5            -- the width of one letter in heights of a letter, while the game can't measure it yet
CF.NAME = 6              -- the least room for a name with its count, in the same ("Ch... 10/200")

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
    f.gauge = f.top:CreateFontString(nil, "OVERLAY")         -- (never seen: it measures)
    f.gauge:Hide()
    f.wide, f.kind = {}, 1
    return f
end
-- Pure: how high the letters are where `want` would leave a name with its count too little room. space: for the name and the time together;
-- wide: the time's width in heights of a letter.
function CF.Fit(want, space, wide) return math.max(9, math.min(want, math.floor(space / (wide + CF.NAME)))) end
-- How wide the widest times are in letters that high, into f.wide. -> the last one's
local function measure(f, letters)
    ns.style.Letters(f.gauge, letters)
    for i, words in ipairs(CF.WIDEST) do
        f.gauge:SetText(words)
        local w = ns.textFit.FullWidth(f.gauge)
        f.wide[i] = w and w > 0 and w or #words * letters * CF.SECS
    end
    return f.wide[#f.wide]
end
-- Pure: which of CF.WIDEST these words need the room of.
function CF.Kind(words)
    for i, w in ipairs(CF.WIDEST) do if #words <= #w then return i end end
    return #CF.WIDEST
end

-- What's left for a name with its count beside the time that stands there.
local function room(f) f.room = f.space - (f.timed and f.wide[f.kind] + CF.PAD or 0) end

local function letter(f, size)
    if f.size == size then return end
    f.size = size
    ns.style.Letters(f.name, size)
    ns.style.Letters(f.secs, size)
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
    f.space = w - x - 2 * CF.PAD
    f.letters, f.small, f.size = letters, letters, nil
    if secs then
        f.small = CF.Fit(letters, f.space - CF.PAD, measure(f, letters) / letters)
        if f.small < letters then measure(f, f.small) end
    end
    letter(f, f.said and f.small or letters)
    f.secs:SetShown(secs)
    f.name:ClearAllPoints()
    f.name:SetPoint("LEFT", f.bar, "LEFT", CF.PAD, 0)
    if secs then f.name:SetPoint("RIGHT", f.secs, "LEFT", -CF.PAD, 0) else f.name:SetPoint("RIGHT", f.bar, "RIGHT", -CF.PAD, 0) end
    f.timed = secs
    room(f)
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
        letter(f, f.letters)
        f.name:SetText(name)
        return
    end
    if f.said == name and f.count == count and f.saidIn == f.room then return end
    f.said, f.count, f.saidIn = name, count, f.room
    letter(f, f.small)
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
    local kind = words ~= "" and CF.Kind(words) or f.kind          -- (none, as after the last of them: the name stays as it is)
    if kind ~= f.kind then f.kind = kind; room(f) end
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
