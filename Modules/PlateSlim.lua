-------------------------------------------------------------------------------
-- Flow - PlateSlim.lua
-- (26.53.99) How Flow's own nameplate is drawn: "really thin ... no borders ... 3 on the health, 2 on the threat, 1 on the
-- combo, and then if they start casting, I think it should be 2 pixels tall." One plate, top to bottom:
--
--   the name's line     the name, and its health in numbers at the right end
--   the cast line       only while it casts: the spell's name takes the name's line, the seconds left the number's place
--   health
--   threat              the threat bar's own picture (PlateThreatBar.lua), without its edge; your target's share stands
--                       outside the plate at its right, so it takes no height
--   combo points        five short dashes across the plate, or the round dots (PlateCombo.lua); your target's only
--
-- At its left, as tall as all of it, stands the square with its level, sign and raid mark (26.53.147, PlateSquare.lua), and
-- your target's picture beside that if you want one. The square's room is always there and as high as every line together,
-- whichever of them show now.
--
-- Each has a dark track and stands one unit from the next. While a mob casts only the name's line moves, up by the cast
-- line; nothing under it does. (A taller cast bar with the words inside would be another S.Lay and another place for
-- the words: S.Words and S.Lay are the two that say so.)
--
-- NUMBERS (26.53.101). None stands on a bar: 3 high holds no words. Each has one place, so the eye learns it, and a column
-- of its own as wide as its longest, so the name never moves as digits change (and nothing has to measure a text the game
-- hides). Health at the left end, before the name, was drawn too: the names then start at a different place on your target
-- than on the others, and jump as you change target.
--
-- UNIT FRAMES (26.53.148, UnitFrames.lua) are this same drawing, a little larger: S.New(parent, up, { power = true, ... }) has
-- a line for mana, rage or energy where a plate has its threat, and no room kept for combo points.
--
-- Drawn the same way on the samples (PlateThreatSample.lua) and on the real nameplates (PlateOwn.lua). A number the game
-- may hide is only ever handed on: to a bar's SetValue, a text's SetText.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local B, PC, Q = P.bar, ns.plateCombo, ns.plateSquare
local S = {}
ns.plateSlim = S

-- What's saved is what you chose yourself, Flow's own first choice too: then that can change without changing yours.
ns:OnLoad(function(saved) saved.plateOwn = saved.plateOwn or {} end)
local function cfg() return ns.db and ns.db.plateOwn or {} end

-------------------------------------------------------------------------------
-- What you can choose
-------------------------------------------------------------------------------
S.SIZES = {
    { key = "321", label = "3, 2, 1", health = 3, threat = 2, combo = 1 },
    { key = "432", label = "4, 3, 2", health = 4, threat = 3, combo = 2 },
    { key = "642", label = "6, 4, 2", health = 6, threat = 4, combo = 2 },
}
S.LOOKS = {
    { key = "dashes", label = "Dashes", tip = "Five short lines across the plate." },
    { key = "dots", label = "Dots", tip = "Small round ones in the middle." },
}
S.NUMBERS = {
    { key = "none", label = "None", tip = "Only the seconds of a cast. The level stays." },
    { key = "mine", label = "My target", tip = "Your target's health, as 1.24K/2.01K, and the share of threat at which it turns, beside the threat bar: yours, or while you tank the closest player's. The seconds of every cast." },
    { key = "all", label = "All enemies", tip = "The same, and each other enemy's health in percent." },
}
S.CAST, S.GAP, S.NAME, S.FONT = 2, 1, 10, 9     -- the cast line, between two lines, the name's line and its letters
S.BESIDE = 2                                     -- between the plate and the square at its left
S.SMALL = 8                                      -- the letters of the others' health
S.WIDTH = 124                                    -- how wide, where the game doesn't say
S.HOSTILE, S.NEUTRAL, S.TAPPED = { 0.80, 0.14, 0.12 }, { 0.88, 0.76, 0.12 }, { 0.50, 0.50, 0.50 }
S.AMBER, S.GREY = { 1.00, 0.70, 0.15 }, { 0.62, 0.62, 0.64 }     -- a cast you can interrupt, one you can't
S.TRACK = { 0.05, 0.05, 0.07, 0.85 }

-- Pure: one of a list by its key, else Flow's own choice (list.start, else the first).
function S.Of(list, key)
    for _, d in ipairs(list) do if d.key == key then return d end end
    return list[list.start or 1]
end
S.SIZES.start, S.NUMBERS.start = 2, 3          -- (26.53.147: 4, 3, 2 and every enemy's; it was 3, 2, 1 and your target's)
S.PICTURES = Q.KINDS
S.LISTS = { size = S.SIZES, combo = S.LOOKS, numbers = S.NUMBERS, picture = S.PICTURES }
function S.Size() return S.Of(S.SIZES, cfg().size) end
function S.Look() return S.Of(S.LOOKS, cfg().combo).key end
function S.Numbers()
    local v = cfg().numbers
    return S.Of(S.NUMBERS, v == true and "mine" or v).key      -- (true: the tick of 26.53.98)
end
function S.PictureKind() return S.Of(S.PICTURES, cfg().picture).key end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- How many of the screen's own pixels one unit is. scale: the frame's whole scale; high: the screen's height in pixels.
function S.PerUnit(scale, high)
    scale, high = tonumber(scale) or 1, tonumber(high) or 768
    local k = scale * high / 768
    return k > 0 and k or 1
end
-- A thickness of `units`, in units again, that is a whole number of pixels and never less than one.
function S.Px(units, k) return math.max(1, math.floor(units * k + 0.5)) / k end

-- Where every line stands. y: how far its top is under the top of the health bar (what's above it is below 0); h: how high.
-- has: { threat, combo, casting, dots, power (a unit frame: the second line is its power, and there's no third) }. out: a table to fill again. -> out
function S.Lay(size, k, has, out)
    out = out or {}
    local gap = S.Px(S.GAP, k)
    out.health = S.Px(size.health, k)
    out.threat, out.combo, out.cast = S.Px(size.threat, k), has.dots and PC.HEIGHT or S.Px(size.combo, k), S.Px(S.CAST, k)
    local y = out.health + gap
    out.threatY = y
    if has.threat then y = y + out.threat + gap end
    out.comboY = y + (has.dots and gap or 0)
    if has.combo then y = out.comboY + out.combo + gap end
    out.under = y - gap
    out.castY = -(gap + out.cast)
    out.nameY = has.casting and out.castY - gap or -gap       -- the bottom of the name's line
    -- The square: from the top of the name's line (no cast) to the bottom of the last line, if all of them showed.
    out.above = S.Px(S.NAME, k) + gap
    out.side = out.above + out.health + gap + out.threat
    if not has.power then out.side = out.side + gap + (has.dots and gap or 0) + out.combo end
    out.gap = gap
    return out
end

-- Which words stand on the name's line. numbers: "none", "mine", "all". -> what the line says ("name", "spell"), what
-- stands at its right ("health", "percent", "secs", ""), and whether the share of threat stands beside its bar
function S.Words(casting, numbers, target)
    local mine = target and numbers ~= "none" or false
    if casting then return "spell", "secs", mine end
    return "name", mine and "health" or (numbers == "all" and "percent") or "", mine
end

-- The health bar's colour. reaction: the game's 1 to 8; tapped: someone else's.
function S.Tone(reaction, tapped)
    if tapped then return S.TAPPED end
    reaction = tonumber(reaction)
    return reaction and reaction >= 4 and S.NEUTRAL or S.HOSTILE
end

-- The share of threat to write, from what B.Read found. hidden(v): the game hides it. -> the number (it may be hidden) and
-- the colour's name, or nil: none to write. While you tank it's the closest of the others'; several hidden ones can't be
-- told apart, so none is written.
function S.Share(r, hidden)
    if not r or r.mode == "loose" then return nil end      -- (that one is an amount, not a share)
    local best, one, n
    n = 0
    for i = 1, r.n do
        if r.has[i] then
            n = n + 1
            local v = r.vals[i]
            if hidden(v) then one = v; best = best or false
            elseif type(v) == "number" and (not best or v > best) then best = v end
        end
    end
    if n == 0 then return nil end
    if best == false then
        if n > 1 then return nil end
        return one, "plain"
    end
    if one ~= nil then return nil end
    return best, (r.mode == "hold" or r.mode == "pull") and B.Band(best) or "blue"
end

-------------------------------------------------------------------------------
-- One plate
-------------------------------------------------------------------------------
S.all = setmetatable({}, { __mode = "k" })       -- every one made
local function track(f, over)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(over)
    t:SetColorTexture(S.TRACK[1], S.TRACK[2], S.TRACK[3], S.TRACK[4])
    return t
end
local function words(f, justify, size)
    local t = f:CreateFontString(nil, "OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT, size or S.FONT, "OUTLINE")
    t:SetJustifyH(justify)
    t:SetWordWrap(false)
    t:SetHeight(S.NAME)
    return t
end
-- How wide each number's column is: its longest, measured once in the game's own letters on words anyone may see.
S.LONGEST = { health = "188K/188K", healthPoint = "1.88K/1.88K", percent = "100%", secs = "88.8" }
local columns
function S.Column(what)
    if not columns then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        local function long(size, s, least)
            local t = words(f, "LEFT", size)
            t:SetText(s)
            return math.max(least, math.ceil((tonumber(A.Safe(t:GetStringWidth())) or 0) + 2))
        end
        columns = { percent = long(S.SMALL, S.LONGEST.percent, 18), secs = long(S.FONT, S.LONGEST.secs, 18), share = long(S.FONT, S.LONGEST.percent, 20),
            health = math.max(long(S.FONT, S.LONGEST.health, 40), long(S.FONT, S.LONGEST.healthPoint, 40)) }
    end
    return columns[what] or 0
end
local function line(f, y, h, region)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    region:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
    region:SetHeight(h)
end

-- opts, for a unit frame: power (it has that line), bright (its name is white, your target or not), ending = fn(f, casting) -> what
-- stands at the right of the name's line, as S.Words' second answer.
function S.New(parent, up, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetSize(S.WIDTH, 3)
    f.square = Q.New(f)
    f.name = words(f, "LEFT")
    f.right = words(f, "RIGHT")                                       -- the seconds of a cast
    f.nums = { health = words(f, "RIGHT"), percent = words(f, "RIGHT", S.SMALL) }
    f.nums.percent:SetTextColor(0.66, 0.66, 0.66)
    f.share = words(f, "LEFT")                                        -- the threat, outside at the right
    f.share:SetWidth(S.Column("share"))
    f.health = ns.ui.Bar(f, { area = "plates" })
    f.health:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.health, f.health)
    f.cast = ns.ui.Bar(f, { area = "plates" })
    f.cast:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.cast, f.cast)
    f.cast:Hide()
    f.has, f.lay, f.wide = {}, {}, S.WIDTH
    f.ending, f.bright, f.power = opts.ending or false, opts.bright or false, false
    if opts.power then
        f.power = ns.ui.Bar(f, { area = "plates" })
        f.power:SetFrameLevel(f:GetFrameLevel() + 1)
        track(f.power, f.power)
        f.has.power, f.has.threat = true, true
    else
        f.bar = B.New(f, 1, true)
        f.bar:Hide()
        f.bar.away = true
        f.share:SetPoint("LEFT", f.bar, "RIGHT", 3, 0)
    end
    S.Place(f)
    S.all[f] = true
    return f
end

local high
local function pixels(f)
    if not high then
        local _, h
        if GetPhysicalScreenSize then _, h = GetPhysicalScreenSize() end
        high = tonumber(A.Safe(h)) or 768
    end
    return S.PerUnit(A.Safe(f:GetEffectiveScale()) or A.Safe(UIParent:GetEffectiveScale()), high)
end
ns:On("DISPLAY_SIZE_CHANGED", function() high = nil end)

-- The words across the line, in the room they have now.
local function placeWords(f)
    local y, casting = -f.lay.nameY, f.has.casting
    local what, share, _
    if f.ending then what, share = f.ending(f, casting), false else _, what, share = S.Words(casting, S.Numbers(), f.target) end
    local right = S.Column(what)
    f.what = what
    for key, text in pairs(f.nums) do text:SetShown(key == what) end
    f.right:SetShown(what == "secs")
    f.share:SetShown(share)
    local text = what == "secs" and f.right or f.nums[what]
    if text then
        text:ClearAllPoints()
        text:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, y)
        text:SetWidth(right)
        right = right + 2
    end
    f.name:ClearAllPoints()
    f.name:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, y)
    f.name:SetWidth(math.max(20, f.wide - right))
end
S.PlaceWords = placeWords
-- Every line in its place (after a change of size, scale, or of what shows).
function S.Place(f)
    local k = pixels(f)
    f.k = k
    f.has.dots = S.Look() == "dots"
    local L = S.Lay(S.Size(), k, f.has, f.lay)
    f:SetSize(f.wide, math.max(L.health, L.under))
    line(f, 0, L.health, f.health)
    line(f, L.castY, L.cast, f.cast)
    line(f, L.threatY, L.threat, f.power or f.bar)
    if f.dots then
        local d = f.dots
        d:ClearAllPoints()
        if f.has.dots then d:SetPoint("TOP", f, "TOP", 0, -L.comboY)
        else line(f, L.comboY, L.combo, d) end
    end
    placeWords(f)
    if f.sideNow ~= L.side then
        f.sideNow = L.side
        Q.Size(f.square, L.side)
        f.square:ClearAllPoints()
        f.square:SetPoint("TOPRIGHT", f, "TOPLEFT", -S.BESIDE, L.above)
        if f.put then Q.Put(f.square, f.put) end
        if f.picture then f.picture:SetSize(L.side, L.side) end
        if f.moved then f.moved(f) end
    end
end
-- How much room the square takes at the left, and your target's picture with it. (f.moved(f): called when that changes.)
function S.Side(f)
    return f.lay.side + S.BESIDE + (f.picture and f.picture.shows and f.lay.side + S.BESIDE or 0)
end
-- Its scale may have changed since (the game grows your target's plate).
function S.Fit(f)
    if math.abs(pixels(f) - f.k) > 0.01 then S.Place(f); S.DashesAgain(f) end
end
function S.Wide(f, wide)
    if f.wide == wide then return end
    f.wide = wide
    S.Place(f); S.DashesAgain(f)
end
local function set(f, what, on)
    on = on and true or false
    if (f.has[what] or false) == on then return end
    f.has[what] = on
    S.Place(f)
end

-------------------------------------------------------------------------------
-- What it shows
-------------------------------------------------------------------------------
function S.Name(f, name)
    f.said = name                       -- (may be hidden: only ever handed on)
    if not f.has.casting then f.name:SetText(name) end
end
-- What stands in the square (Q.Put's table; kept, for a change of size). -> false: a mark Flow can't draw
function S.Square(f, s)
    f.put = s
    return Q.Put(f.square, s)
end
-- Your target's picture. f.unit: whose it is (nil: nobody's).
function S.Picture(f)
    local kind = S.PictureKind()
    local unit = f.target and f.unit or nil
    if not f.picture then
        if kind == "none" or not unit then return end
        f.picture = Q.NewPicture(f)
        f.picture:SetSize(f.lay.side, f.lay.side)
        f.picture:SetPoint("TOPRIGHT", f.square, "TOPLEFT", -S.BESIDE, 0)
    end
    local was = f.picture.shows
    Q.Picture(f.picture, kind, unit)
    if (was == nil) ~= (f.picture.shows == nil) and f.moved then f.moved(f) end
end
local function nameColor(f)
    if f.has.casting then return end
    local c = (f.target or f.bright) and 1 or 0.8
    f.name:SetTextColor(c, c, c)
end
-- target: it's your target (its name is white, the others' a little darker; the game itself fades those plates).
function S.Target(f, target)
    if f.target == target then return end
    f.target = target
    nameColor(f)
    placeWords(f)
    if not target then S.Write(f, nil) end
    S.Picture(f)
    if f.tell then f.tell(f) end
end
-- Its health in numbers, in the place it has now. cur, max: the game's (they may be hidden). f.tell(f) is whoever draws
-- the plate asked to say it again, when the place changed.
function S.Health(f, unit, cur, max)
    local what = f.what
    local text = f.nums[what]
    if not text then return end
    if B.Hidden(cur) or B.Hidden(max) then f.told = nil
    else
        local now = what == "percent" and ns.numbers.Share(cur, max) or cur
        if f.told == what and f.toldCur == now and (what == "percent" or f.toldMax == max) then return end
        f.told, f.toldCur, f.toldMax = what, now, max
    end
    if what == "percent" then ns.numbers.Percent(text, unit, cur, max) else ns.numbers.Health(text, cur, max) end
end
function S.Color(f, c)
    if f.tone == c then return end
    f.tone = c
    f.health:SetStatusBarColor(c[1], c[2], c[3], 1)
end

-- r: what B.Read found and B.Paint has drawn on f.bar, or nil: no threat to show.
function S.Threat(f, r)
    if not r then B.Off(f.bar) end
    set(f, "threat", r ~= nil)
    local v, key
    if r and f.target and S.Numbers() ~= "none" then v, key = S.Share(r, B.Hidden) end
    S.Write(f, v, key)
end
S.PLAIN = { 0.9, 0.9, 0.9 }          -- (a hidden share: whether it's close can't be told)
S.refused = nil      -- why the game wouldn't take a hidden share in a text (nil: it has, or never had to)
S.wrote = 0          -- hidden shares written
function S.Write(f, v, key)
    if key == nil then
        if f.wrote ~= nil then f.wrote = nil; f.share:SetText("") end
        return
    end
    if f.wroteKey ~= key or f.wrote == nil then
        f.wroteKey = key
        local c = B.COLORS[key] or S.PLAIN
        f.share:SetTextColor(c[1], c[2], c[3])
    end
    if B.Hidden(v) then
        if S.refused then return end
        local ok, err = B.Give(f.share.SetFormattedText, v, f.share, "%d%%", v)
        if ok then S.wrote = S.wrote + 1 else S.refused = tostring(err); f.share:SetText("") end
        f.wrote = false
        return
    end
    v = math.floor(v)
    if f.wrote == v then return end
    f.wrote = v
    f.share:SetFormattedText("%d%%", v)
end

-- Combo points: five short dashes as wide as the plate together.
local function dash(d, i)
    local t = d.lines[i]
    if not t then t = d:CreateTexture(nil, "ARTWORK"); d.lines[i] = t end
    return t
end
-- Pure: how wide one of `max` dashes is, in whole pixels, with a gap of two units between.
function S.DashWide(wide, max, k)
    local gap = S.Px(2, k)
    return math.max(1, math.floor((wide - (max - 1) * gap) / max * k)) / k, gap
end
local function drawDashes(d, f, points, max, ready)
    local w, gap = S.DashWide(f.wide, max, f.k)
    local r, g, b = PC.BarColor(_G.PowerBarColor)
    if ready then r, g, b = PC.GREEN[1], PC.GREEN[2], PC.GREEN[3] end
    local e = S.TRACK
    for i = 1, math.max(max, #d.lines) do
        local t = dash(d, i)
        t:SetShown(i <= max)
        if i <= max then
            local x = (i - 1) * (w + gap)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", d, "TOPLEFT", x, 0)
            t:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", x, 0)
            t:SetWidth(w)
            if i <= points then ns.bars.Fill(t, r, g, b, 1, "plates") else ns.bars.Fill(t, e[1] + 0.12, e[2] + 0.12, e[3] + 0.10, e[4], "plates") end
        end
    end
end
-- points: nil puts them away. ready: a finisher could be cast now (green).
function S.Combo(f, points, max, ready)
    local look = S.Look()
    if points == nil then
        if f.dots and f.has.combo then f.dots:Hide(); set(f, "combo", false) end
        f.points = nil
        return
    end
    if f.points == points and f.max == max and f.ready == ready and f.look == look then return end
    f.points, f.max, f.ready = points, max, ready
    if f.look ~= look then
        if f.dots then f.dots:Hide() end
        f.looks = f.looks or {}
        local d = f.looks[look]
        if not d then
            if look == "dots" then d = PC.New(f) else d = CreateFrame("Frame", nil, f); d.lines = {} end
            d:SetFrameLevel(f:GetFrameLevel() + 1)
            f.looks[look] = d
        end
        f.look, f.dots = look, d
        f.has.combo = true
        S.Place(f)
    else set(f, "combo", true) end
    if look == "dots" then PC.Draw(f.dots, points, max, ready) else drawDashes(f.dots, f, points, max, ready) end
    f.dots:Show()
end
function S.DashesAgain(f)
    if f.look == "dashes" and f.points then drawDashes(f.dots, f, f.points, f.max, f.ready) end
end

-------------------------------------------------------------------------------
-- A cast
-------------------------------------------------------------------------------
-- c: { name, start, finish (in the game's thousandths of a second; both may be hidden), channel, locked (may be hidden),
--      left = fn() -> seconds left (may be hidden) or nil, over = fn() -> is it over?, after = fn(f), when it is }
-- The line runs in every frame, and only while something casts. (The game has a timer of its own for bars,
-- SetTimerDuration, but the length of someone's cast is always handed to add-ons hidden, UnitCastingDuration, and that
-- call takes nothing hidden from an add-on. SetValue does.)
S.CHECK = 0.1            -- seconds between two looks at the seconds left, only while something casts
local casts, n = {}, 0
S._casts = casts   -- (tests)
local slow, fast = CreateFrame("Frame"), CreateFrame("Frame")
slow:Hide(); fast:Hide()

-- (The same colour for the line and the words: at two units high the line alone wouldn't tell.)
local amber, grey
local function castColor(f, locked)
    if B.Hidden(locked) then
        if not (f.name.SetVertexColorFromBoolean and CreateColor) then locked = false
        else
            amber = amber or CreateColor(S.AMBER[1], S.AMBER[2], S.AMBER[3], 1)
            grey = grey or CreateColor(S.GREY[1], S.GREY[2], S.GREY[3], 1)
            local ok = pcall(function()
                f.name:SetTextColor(1, 1, 1)
                f.name:SetVertexColorFromBoolean(locked, grey, amber)
                f.cast:GetStatusBarTexture():SetVertexColorFromBoolean(locked, grey, amber)
            end)
            f.mixed = true
            if ok then return end
            locked = false
        end
    end
    local c = locked and S.GREY or S.AMBER
    f.cast:SetStatusBarColor(c[1], c[2], c[3], 1)
    f.name:SetTextColor(c[1], c[2], c[3])
end
S.CastColor = castColor

local function seconds(f, c, now)
    if c.readable then
        local left = math.max(0, c.finish / 1000 - now)
        local tenth = math.floor(left * 10 + 0.01)
        if c.tenth ~= tenth then c.tenth = tenth; f.right:SetFormattedText("%.1f", tenth / 10) end
        return
    end
    if c.noSecs then return end
    local ok, left = pcall(c.left)
    if ok and (B.Hidden(left) or left ~= nil) then ok = pcall(f.right.SetFormattedText, f.right, "%.1f", left) else ok = false end
    if not ok then c.noSecs = true; f.right:SetText("") end
end

function S.Cast(f, c)
    if not casts[f] then n = n + 1 end
    casts[f] = c
    c.readable = not (B.Hidden(c.start) or B.Hidden(c.finish)) and type(c.start) == "number" and type(c.finish) == "number"
    f.right:SetText("")
    f.right:SetTextColor(0.95, 0.95, 0.95)
    f.name:SetText(c.name)
    castColor(f, c.locked)
    B.Give(f.cast.SetMinMaxValues, c.start, f.cast, c.start, c.finish)
    S.Run(f, c, GetTime())
    fast:Show()
    set(f, "casting", true)
    f.cast:Show()
    seconds(f, c, GetTime())
    slow:Show()
end
-- (A channel runs down; one whose times are hidden fills up, as a cast does: the difference can't be worked out.)
function S.Run(f, c, now)
    local ms = now * 1000
    if c.channel and c.readable then ms = c.start + c.finish - ms end
    f.cast:SetValue(ms)
end
function S.CastOver(f)
    if not casts[f] then return end
    casts[f] = nil
    n = n - 1
    if n == 0 then slow:Hide(); fast:Hide() end
    f.cast:Hide()
    f.right:SetText("")
    if f.mixed then f.mixed = nil; f.name:SetVertexColor(1, 1, 1, 1) end
    set(f, "casting", false)
    nameColor(f)
    f.name:SetText(f.said)
    if f.tell then f.tell(f) end        -- (its health has the place again)
end
function S.Casting(f) return casts[f] ~= nil end
-- A cast as the game says it: one table for each drawing, filled again for the next. unitOf() -> whose.
function S.NewCast(unitOf)
    local c
    c = {
        over = function() return not ns.plateOwn.CastNow(unitOf()) end,
        left = function()
            local get = c.channel and UnitChannelDuration or UnitCastingDuration
            return get(unitOf()):GetRemainingDuration()
        end,
    }
    return c
end
local function said(c, channel, ...)
    if select("#", ...) < 5 then return false end
    local spell, _, _, start, finish, _, seventh, eighth = ...
    c.name, c.start, c.finish, c.channel = spell, start, finish, channel
    if channel then c.locked = seventh else c.locked = eighth end
    c.tenth, c.noSecs = nil, nil
    return true
end
-- What `unit` casts now, drawn or put away. -> true when a cast begins that wasn't there
function S.CastNow(f, c, unit)
    if not (said(c, false, UnitCastingInfo(unit)) or said(c, true, UnitChannelInfo(unit))) then S.CastOver(f) return false end
    local new = not S.Casting(f)
    S.Cast(f, c)
    return new
end
function S.CastLook(now)
    for f, c in pairs(casts) do
        if (c.over and c.over()) or (c.readable and now >= c.finish / 1000 + 0.3) then
            S.CastOver(f)
            if c.after then c.after(f) end
            break                                  -- (one a look: the list changed)
        end
        seconds(f, c, now)
    end
end
ns.perf.SetOnUpdate(slow, function() S.CastLook(GetTime()) end, S.CHECK)
ns.perf.SetOnUpdate(fast, function()
    local now = GetTime()
    for f, c in pairs(casts) do S.Run(f, c, now) end
end)

-- Every plate drawn so far, again: after a choice.
function S.Again()
    for f in pairs(S.all) do
        local points, max, ready = f.points, f.max, f.ready
        S.Combo(f, nil)
        S.Place(f)
        if points then S.Combo(f, points, max, ready) end
        if S.Numbers() == "none" then S.Write(f, nil) end
        S.Picture(f)
        if f.tell then f.tell(f) end
    end
end
S.heard = {}
function S.OnChange(fn) S.heard[#S.heard + 1] = fn end
-- what: "size", "combo", "numbers", "picture".
function S.Choose(what, value)
    ns.db.plateOwn[what] = S.Of(S.LISTS[what], value).key
    S.Again()
    for _, fn in ipairs(S.heard) do fn() end
end
