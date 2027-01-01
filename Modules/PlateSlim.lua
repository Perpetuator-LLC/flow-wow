-------------------------------------------------------------------------------
-- Flow - PlateSlim.lua
-- (26.53.99) How Flow's own nameplate is drawn: "really thin ... no borders ... 3 on the health, 2 on the threat, 1 on the
-- combo, and then if they start casting, I think it should be 2 pixels tall." One plate, top to bottom:
--
--   the name's line     the name, and its health in numbers at the right end
--   the cast line       only while it casts: the spell takes the name's place, with its seconds right behind it
--   health              with a thin light line where your finishing blow starts to work (S.Notch)
--   threat              the threat bar's own picture (PlateThreatBar.lua), without its edge; your target's share stands
--                       outside the plate at its right, so it takes no height
--   combo points        five short dashes across the plate, or the round dots (PlateCombo.lua); your target's only
--
-- At its left, foot on foot with the bars, stand the level and the signs, and beyond them your target's picture if you want one
-- (PlateSquare.lua). Only the level's room is always there.
--
-- Each has a dark track and stands one unit from the next: clear, black, or not at all (S.GAPS). While a mob casts only the
-- name's line moves, up by the cast line; nothing under it does.
--
-- NUMBERS (26.53.101). Each has one place, so the eye learns it, and a column of its own as wide as its longest, so the name
-- never moves as digits change (and nothing has to measure a text the game hides). (26.53.153) The health keeps its place while
-- the mob casts too: "they can't tell if they cross the threshold". Where room is short the spell's name is cut, never a number.
--
-- THE BIG SIZE (26.53.153) has bars high enough for words, so they stand in them: health with its amount and its percent, the
-- share of threat, the spell with its seconds; the name alone stays above. For everything, or only for elites and bosses
-- (f.big, S.Bigger); a unit frame has it once it's tall enough (f.size, UnitFrames.lua). S.Lay and placeWords are the two that
-- know the difference.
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
    { key = "big", label = "Big", health = 12, threat = 9, combo = 3, cast = 11, words = true,
      tip = "Bars high enough for the words to stand in them: health with its amount and percent, the share of threat, the spell with its seconds." },
}
S.BIG = S.SIZES[4]
S.LEVELS = {
    { key = "plain", label = "Plain number", tip = "The level at the left, with a soft shadow close behind it." },
    { key = "soft", label = "Soft circle", tip = "The same, with a soft dark patch behind it and behind each sign beside it." },
    { key = "name", label = "In the name", tip = "The level stands before the name. The signs stay at the left." },
}
S.GAPS = {
    { key = "clear", label = "Clear", tip = "A thin gap between the bars that you can see through." },
    { key = "black", label = "Black", tip = "The same gap, black." },
    { key = "none", label = "None", tip = "Bar to bar, nothing between them. Combo points keep a thin line between each other, so you can count them." },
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
S.BESIDE = 2                                     -- between the plate and what stands at its left
S.SMALL = 8                                      -- the letters of the others' health
S.INSET = 3                                      -- a word in a bar, from the bar's end (the big size)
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
S.LISTS = { level = S.LEVELS, gap = S.GAPS, size = S.SIZES, combo = S.LOOKS, numbers = S.NUMBERS, picture = S.PICTURES }
function S.Size() return S.Of(S.SIZES, cfg().size) end
function S.Level() return S.Of(S.LEVELS, cfg().level).key end
function S.Gap() return S.Of(S.GAPS, cfg().gap).key end
function S.Look() return S.Of(S.LOOKS, cfg().combo).key end
function S.Numbers()
    local v = cfg().numbers
    return S.Of(S.NUMBERS, v == true and "mine" or v).key      -- (true: the tick of 26.53.98)
end
function S.PictureKind() return S.Of(S.PICTURES, cfg().picture).key end
-- Elites and bosses in the big size, whatever the rest have.
function S.Bigger() return cfg().bigger == true end
-- The size of this one. f.size: its own (a unit frame, a sample); f.big: it's an elite or a boss.
function S.SizeOf(f) return f.size or (f.big and S.Bigger() and S.BIG) or S.Size() end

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
-- has: { threat, combo, casting, dots, power (a unit frame: the second line is its power, and there's no third) }. between: the
-- gap's key. out: a table to fill again. -> out
function S.Lay(size, k, has, out, between)
    out = out or {}
    local one = S.Px(S.GAP, k)
    local gap = between == "none" and 0 or one
    out.health = S.Px(size.health, k)
    out.threat, out.combo, out.cast = S.Px(size.threat, k), has.dots and PC.HEIGHT or S.Px(size.combo, k), S.Px(size.cast or S.CAST, k)
    local y = out.health + gap
    out.threatY = y
    if has.threat then y = y + out.threat + gap end
    out.bars = y - gap                                        -- (the foot of the bars: the dots aren't one)
    out.comboY = has.dots and out.bars + 2 * one or y
    if has.combo then
        y = out.comboY + out.combo + gap
        if not has.dots then out.bars = y - gap end
    end
    out.under = has.combo and out.comboY + out.combo or out.bars
    out.castY = -(gap + out.cast)
    out.nameY = (has.casting and out.castY or 0) - one        -- the bottom of the name's line
    -- For what stands at its left: from the top of the name's line (no cast) to the foot of the last line, if all of them showed.
    out.above = S.Px(S.NAME, k) + one
    -- (The big size has high lines: without threat the level would hang far under the one bar there is.)
    out.foot = out.health + ((has.threat or not size.words) and gap + out.threat or 0)
    if not has.power and (has.combo or not size.words) then out.foot = out.foot + (has.dots and 2 * one or gap) + out.combo end
    out.side = out.above + out.foot
    out.gap = gap
    return out
end

-- Which numbers it has. numbers: "none", "mine", "all"; big: they stand in the bars. -> its health ("health", "percent", "both"
-- or "": none), and whether the share of threat is written
function S.Words(numbers, target, big)
    local mine = target and numbers ~= "none" or false
    if big then return (mine or numbers == "all") and "both" or "", mine end
    return mine and "health" or (numbers == "all" and "percent") or "", mine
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
-- Finishing blows: a spell that can only be used on a target with little health left. key: its name; share: how little.
-- Another is one more registration.
-------------------------------------------------------------------------------
ns:Register("finisher", "Execute", { share = 0.20 })
ns:Register("finisher", "Hammer of Wrath", { share = 0.20 })
-- The highest share at which one your character knows can be used, or nil: none.
function S.NotchShare(knows)
    knows = knows or function(spell) return ns.rotation:Knows(spell) end
    local best
    for spell, def in ns:Each("finisher") do
        if knows(spell) and (not best or def.share > best) then best = def.share end
    end
    return best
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
        local function long(size, s, least) return math.max(least, Q.Wide(s, size) + 2) end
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

-- opts, for a unit frame: power (it has that line), bright (its name is white, your target or not), ending = fn(f, big) -> its
-- health's numbers, as S.Words' first answer.
function S.New(parent, up, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetSize(S.WIDTH, 3)
    f.black = f:CreateTexture(nil, "BACKGROUND", nil, -4)            -- (seen between the bars, if that's to be black)
    f.black:SetColorTexture(0, 0, 0, 1)
    f.square = Q.New(f)
    f.over = CreateFrame("Frame", nil, f)                             -- the words: over the bars, which are frames too
    f.over:SetAllPoints(f)
    f.over:SetFrameLevel(f:GetFrameLevel() + 12)
    f.name, f.spell = words(f.over, "LEFT"), words(f.over, "LEFT")
    f.spell:Hide()
    f.right = words(f.over, "LEFT")                                   -- the seconds of a cast
    f.nums = { health = words(f.over, "RIGHT"), percent = words(f.over, "RIGHT", S.SMALL) }
    f.share = words(f.over, "LEFT")                                   -- the threat
    f.health = ns.ui.Bar(f, { area = "plates" })
    f.health:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.health, f.health)
    f.notch = f.health:CreateTexture(nil, "OVERLAY")
    f.notch:SetColorTexture(1, 1, 1, 0.9)
    f.notch:Hide()
    f.cast = ns.ui.Bar(f, { area = "plates" })
    f.cast:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.cast, f.cast)
    f.cast:Hide()
    f.has, f.lay, f.wide, f.what = {}, {}, S.WIDTH, ""
    f.reach, f.room, f.low, f.framed, f.size, f.big, f.words, f.notchAt = 0, 0, false, false, false, false, false, false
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

-- The letters and colours of the words, which differ in a bar: white there, whatever the bar's own colour is.
S.IN_BAR = { health = 10, percent = 10, share = 8, spell = 9, secs = 9 }
local function dress(f, big)
    local own = S.IN_BAR
    local function set(t, size, justify) t:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE"); t:SetJustifyH(justify) end
    set(f.nums.health, big and own.health or S.FONT, big and "LEFT" or "RIGHT")
    set(f.nums.percent, big and own.percent or S.SMALL, "RIGHT")
    set(f.share, big and own.share or S.FONT, big and "RIGHT" or "LEFT")
    set(f.spell, big and own.spell or S.FONT, "LEFT")
    set(f.right, big and own.secs or S.FONT, big and "RIGHT" or "LEFT")
    local c = big and 1 or 0.66
    f.nums.percent:SetTextColor(c, c, c)
    f.share:ClearAllPoints()
    if f.bar then
        if big then f.share:SetPoint("RIGHT", f.bar, "RIGHT", -S.INSET, 0) else f.share:SetPoint("LEFT", f.bar, "RIGHT", 3, 0) end
    end
    f.share:SetWidth(S.Column("share"))
    f.wrote = nil                                 -- (its colour has to be said again)
    f.told = nil
end
-- One word at an end of a bar.
local function into(t, bar, side, wide)
    t:ClearAllPoints()
    t:SetPoint(side, bar, side, side == "LEFT" and S.INSET or -S.INSET, 0)
    t:SetWidth(wide)
end
-- The words, in the room they have now.
local function placeWords(f)
    local y, casting, big, q = -f.lay.nameY, f.has.casting or false, f.words, f.square
    local what, share
    if f.ending then what, share = f.ending(f, big), false else what, share = S.Words(S.Numbers(), f.target, big) end
    f.what = what
    f.nums.health:SetShown(what == "health" or what == "both")
    f.nums.percent:SetShown(what == "percent" or what == "both")
    f.share:SetShown(share)
    f.name:SetShown(big or not casting)
    f.spell:SetShown(casting); f.right:SetShown(casting)
    -- The level before the name, if that's where it goes.
    local left = 0
    if q.look == "name" and (q.text or "") ~= "" then
        for _, region in ipairs({ q.level, q.skull }) do
            region:ClearAllPoints()
            region:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, y + (region == q.skull and 0 or 0.5))
        end
        left = (q.text == "skull" and 11 or Q.Wide(q.text, S.FONT)) + 2
    end
    local room = f.wide - left
    if big then
        local half = f.wide - 2 * S.INSET
        into(f.nums.health, f.health, "LEFT", half); into(f.nums.percent, f.health, "RIGHT", half)
        into(f.spell, f.cast, "LEFT", math.max(20, half - S.Column("secs") - 2)); into(f.right, f.cast, "RIGHT", S.Column("secs"))
    else
        local text = f.nums[what]
        if text then
            text:ClearAllPoints()
            text:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, y)
            text:SetWidth(S.Column(what))
            room = room - S.Column(what) - 2
        end
        if casting then
            -- As wide as it is, so the seconds come right behind it, or cut where there isn't the room. (One the game hides
            -- can't be measured: all the room.)
            local secs = S.Column("secs")
            local most = math.max(12, room - secs - 2)
            local spell = A.Safe(f.spelling)
            f.spell:ClearAllPoints()
            f.spell:SetPoint("BOTTOMLEFT", f, "TOPLEFT", left, y)
            f.spell:SetWidth(type(spell) == "string" and math.min(most, Q.Wide(spell, S.FONT) + 2) or most)
            f.right:ClearAllPoints()
            f.right:SetPoint("BOTTOMLEFT", f.spell, "BOTTOMRIGHT", 2, 0)
            f.right:SetWidth(secs)
        end
    end
    f.name:ClearAllPoints()
    f.name:SetPoint("BOTTOMLEFT", f, "TOPLEFT", left, y)
    f.name:SetWidth(math.max(20, room))
end
S.PlaceWords = placeWords

-- How far the left side reaches, and the picture and the edge (f.left: what of the game's hangs on it) put there.
-- f.reach: that far; f.room: what of it is always kept. f.moved(f): called when that changes.
local function placeLeft(f)
    local L, q, p = f.lay, f.square, f.picture
    local reach = not f.low and q.wide > 0 and S.BESIDE + q.wide or 0
    local room = not f.low and q.room > 0 and S.BESIDE + q.room or 0
    if p and p.shows then
        p:ClearAllPoints()
        if f.low then p:SetPoint("LEFT", f, "TOPRIGHT", 5 + S.Column("share"), L.above - L.side / 2)
        else
            p:SetPoint("RIGHT", f, "TOPLEFT", -(reach + S.BESIDE), L.above - L.side / 2)
            reach = reach + S.BESIDE + p.side + p.over
        end
    end
    f.reach = reach
    if f.left then
        f.left:ClearAllPoints()
        f.left:SetPoint("RIGHT", f, "TOPLEFT", -reach, -L.health / 2)
    end
    if f.room ~= room then
        f.room = room
        if f.moved then f.moved(f) end
    end
end
-- What stands at the left, put again. -> false: a mark Flow can't draw
local function putSigns(f)
    local s = f.put
    if not s then placeLeft(f) return true end
    local p = f.picture
    if p then
        Q.PictureSize(p, f.lay.side)
        f.framed = Q.Ring(p, s.class)
    end
    s.framed, s.todo, s.now = p and p.shows and f.framed or nil, f.todo, f.now
    local drew = Q.Put(f.square, s)
    placeLeft(f)
    return drew
end

-- Every line in its place (after a change of size, scale, or of what shows).
function S.Place(f)
    local k = pixels(f)
    f.k = k
    f.has.dots = S.Look() == "dots"
    local size, between = S.SizeOf(f), S.Gap()
    local big = size.words or false
    local other = f.words ~= big or not f.dressed
    if other then f.words, f.dressed = big, true; dress(f, big) end
    local L = S.Lay(size, k, f.has, f.lay, between)
    if other and f.hung then f.hung(f) end                  -- (whoever hung it up: the big one wants room over it for its cast)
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
    -- (Behind all of them: what shows of it is only what's between.)
    f.black:SetShown(between ~= "clear")
    if between ~= "clear" then
        local top = f.has.casting and L.castY or 0
        line(f, top, L.bars - top, f.black)
    end
    if f.notchAt then
        f.notch:ClearAllPoints()
        f.notch:SetPoint("TOPLEFT", f.health, "TOPLEFT", math.floor(f.wide * f.notchAt * k + 0.5) / k, 0)
        f.notch:SetSize(S.Px(1, k), L.health)
    end
    local q = f.square
    local again = Q.Set(q, L.side, S.Level(), f.low)
    if again or f.placedAt ~= L.foot then
        f.placedAt = L.foot
        q:ClearAllPoints()
        if f.low then q:SetPoint("CENTER", f, "TOPLEFT", 0, -(L.foot + 3 + Q.DO / 2)) else q:SetPoint("CENTER", f, "TOPLEFT", -S.BESIDE, -L.foot) end
        putSigns(f)
    end
    placeWords(f)
end
-- How much room is always kept at the left, and how far what stands there now reaches.
function S.Room(f) return f.room end
function S.Side(f) return f.reach end
-- In one row under it instead, clear of the left (the game keeps something there that won't move).
function S.Low(f, on)
    on = on and true or false
    if f.low == on then return end
    f.low = on
    S.Place(f)
end
-- It's an elite or a boss: the big size, if you ticked that.
function S.Big(f, on)
    on = on and true or false
    if f.big == on then return end
    f.big = on
    S.Place(f); S.DashesAgain(f)
end
-- Where a finishing blow starts to work, for your target. share: nil: the one of your own spells. It's a place on the bar: no
-- health is compared, so it works where the game hides it.
function S.Notch(f, on, share)
    share = on and (share or S.NotchShare()) or false
    f.notch:SetShown(share and true or false)
    if f.notchAt == share then return end
    f.notchAt = share
    S.Place(f)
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
function S.Name(f, name) f.name:SetText(name) end         -- (may be hidden: only ever handed on)
-- Its level, kind and raid mark (Q.Put's table; kept, for a change of size). -> false: a mark Flow can't draw
function S.Square(f, s)
    f.put = s
    local was = f.square.text
    local drew = putSigns(f)
    if f.square.look == "name" and f.square.text ~= was then placeWords(f) end
    return drew
end
-- What to do with it for your quests: todo { kind, label, icon, trim } or nil; now: "route" or "follow" when it's for your step.
function S.Marks(f, todo, now)
    f.todo, f.now = todo, now
    putSigns(f)
end
-- Your target's picture. f.unit: whose it is (nil: nobody's).
function S.Picture(f)
    local kind = S.PictureKind()
    local unit = f.target and f.unit or nil
    if not f.picture then
        if kind == "none" or not unit then return end
        f.picture = Q.NewPicture(f)
    end
    Q.PictureSize(f.picture, f.lay.side)
    Q.Picture(f.picture, kind, unit)
    putSigns(f)
end
local function nameColor(f)
    local c = (f.target or f.bright) and 1 or 0.8
    f.name:SetTextColor(c, c, c)
end
-- target: it's your target (its name is white, the others' a little darker; the game itself fades those plates).
function S.Target(f, target)
    if f.target == target then return end
    f.target = target
    nameColor(f)
    S.Notch(f, target)
    placeWords(f)
    if not target then S.Write(f, nil) end
    S.Picture(f)
    if f.tell then f.tell(f) end
end
-- Its health in numbers, in the place it has now. cur, max: the game's (they may be hidden). f.tell(f) is whoever draws
-- the plate asked to say it again, when the place changed.
function S.Health(f, unit, cur, max)
    local what = f.what
    if what == "" then return end
    if B.Hidden(cur) or B.Hidden(max) then f.told = nil
    else
        local now = what == "percent" and ns.numbers.Share(cur, max) or cur
        if f.told == what and f.toldCur == now and (what == "percent" or f.toldMax == max) then return end
        f.told, f.toldCur, f.toldMax = what, now, max
    end
    if what ~= "percent" then ns.numbers.Health(f.nums.health, cur, max) end
    if what ~= "health" then ns.numbers.Percent(f.nums.percent, unit, cur, max) end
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
        local c = not f.words and B.COLORS[key] or S.PLAIN            -- (in the bar: the bar has the colour)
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
            t:SetWidth(i == max and math.max(w, f.wide - x) or w)           -- (the last one to the very end)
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

-- (The same colour for the line and the words: at two units high the line alone wouldn't tell. Words in the bar stay white.)
local amber, grey
local function castColor(f, locked)
    if B.Hidden(locked) then
        if not (f.spell.SetVertexColorFromBoolean and CreateColor) then locked = false
        else
            amber = amber or CreateColor(S.AMBER[1], S.AMBER[2], S.AMBER[3], 1)
            grey = grey or CreateColor(S.GREY[1], S.GREY[2], S.GREY[3], 1)
            local ok = pcall(function()
                f.spell:SetTextColor(1, 1, 1)
                if not f.words then f.spell:SetVertexColorFromBoolean(locked, grey, amber) end
                f.cast:GetStatusBarTexture():SetVertexColorFromBoolean(locked, grey, amber)
            end)
            f.mixed = true
            if ok then return end
            locked = false
        end
    end
    local c = locked and S.GREY or S.AMBER
    f.cast:SetStatusBarColor(c[1], c[2], c[3], 1)
    if f.words then f.spell:SetTextColor(1, 1, 1) else f.spell:SetTextColor(c[1], c[2], c[3]) end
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
    f.spelling = c.name                 -- (may be hidden)
    f.spell:SetText(c.name)
    castColor(f, c.locked)
    B.Give(f.cast.SetMinMaxValues, c.start, f.cast, c.start, c.finish)
    S.Run(f, c, GetTime())
    fast:Show()
    if f.has.casting then placeWords(f) else set(f, "casting", true) end       -- (another spell: as wide as that one)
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
    if f.mixed then f.mixed = nil; f.spell:SetVertexColor(1, 1, 1, 1) end
    set(f, "casting", false)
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
        if f.picture or S.PictureKind() ~= "none" then S.Picture(f) end
        if f.tell then f.tell(f) end
    end
end
S.heard = {}
function S.OnChange(fn) S.heard[#S.heard + 1] = fn end
local function changed()
    S.Again()
    for _, fn in ipairs(S.heard) do fn() end
end
-- what: a key of S.LISTS.
function S.Choose(what, value)
    ns.db.plateOwn[what] = S.Of(S.LISTS[what], value).key
    changed()
end
function S.SetBigger(on)
    ns.db.plateOwn.bigger = on and true or nil
    changed()
end
