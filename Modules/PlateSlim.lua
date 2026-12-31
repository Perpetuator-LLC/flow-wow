-------------------------------------------------------------------------------
-- Flow - PlateSlim.lua
-- (26.53.99) How Flow's own nameplate is drawn: "really thin ... no borders ... 3 on the health, 2 on the threat, 1 on the
-- combo, and then if they start casting, I think it should be 2 pixels tall." One plate, top to bottom:
--
--   the name's line     the name, its level when that matters, and at the right the share of threat (when ticked)
--   the cast line       only while it casts: the spell's name takes the name's line, the seconds left stand at the right
--   health
--   threat              the threat bar's own picture (PlateThreatBar.lua), without its edge
--   combo points        five short dashes across the plate, or the round dots (PlateCombo.lua); your target's only
--
-- Each has a dark track and stands one unit from the next. While a mob casts only the name's line moves, up by the cast
-- line; nothing under it does. (A taller cast bar with the words inside would be another S.Lay and another place for
-- the words: S.Words and S.Lay are the two that say so.)
--
-- Drawn the same way on the samples (PlateThreatSample.lua) and on the real nameplates (PlateOwn.lua). A number the game
-- may hide is only ever handed on: to a bar's SetValue, a text's SetText.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local B, PC = P.bar, ns.plateCombo
local S = {}
ns.plateSlim = S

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
S.CAST, S.GAP, S.NAME, S.FONT = 2, 1, 10, 9     -- the cast line, between two lines, the name's line and its letters
S.RIGHT = 28                                     -- room at the right for the seconds or the share
S.WIDTH = 124                                    -- how wide, where the game doesn't say
S.HOSTILE, S.NEUTRAL, S.TAPPED = { 0.80, 0.14, 0.12 }, { 0.88, 0.76, 0.12 }, { 0.50, 0.50, 0.50 }
S.AMBER, S.GREY = { 1.00, 0.70, 0.15 }, { 0.62, 0.62, 0.64 }     -- a cast you can interrupt, one you can't
S.TRACK = { 0.05, 0.05, 0.07, 0.85 }

-- Pure: one of a list by its key, else the first.
function S.Of(list, key)
    for _, d in ipairs(list) do if d.key == key then return d end end
    return list[1]
end
function S.Size() return S.Of(S.SIZES, cfg().size) end
function S.Look() return S.Of(S.LOOKS, cfg().combo).key end
function S.Numbers() return cfg().numbers == true end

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
-- has: { threat, combo, casting, dots }. out: a table to fill again. -> out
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
    out.gap = gap
    return out
end

-- Which words stand on the name's line. -> what the line says ("name", "spell"), what stands at its right ("share", "secs", "")
function S.Words(casting, numbers)
    if casting then return "spell", "secs" end
    return "name", numbers and "share" or ""
end

-- The level, only when it says something: an elite or a rare one, one that's three levels or more above you, one whose
-- level the game won't say.
function S.Level(level, mine, class)
    level, mine = tonumber(level), tonumber(mine)
    if not level then return "" end
    local mark = (class == "elite" or class == "rareelite") and "+" or class == "rare" and " rare" or ""
    if level < 0 then return "??" .. mark end
    if mark == "" and not (mine and level >= mine + 3) then return "" end
    return level .. mark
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
local function words(f, justify)
    local t = f:CreateFontString(nil, "OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT, S.FONT, "OUTLINE")
    t:SetJustifyH(justify)
    t:SetWordWrap(false)
    t:SetHeight(S.NAME)
    return t
end
local function line(f, y, h, region)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    region:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -y)
    region:SetHeight(h)
end

function S.New(parent, up)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetSize(S.WIDTH, 3)
    f.level, f.name, f.right = words(f, "LEFT"), words(f, "LEFT"), words(f, "RIGHT")
    f.health = ns.ui.Bar(f, { area = "plates" })
    f.health:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.health, f.health)
    f.cast = ns.ui.Bar(f, { area = "plates" })
    f.cast:SetFrameLevel(f:GetFrameLevel() + 1)
    track(f.cast, f.cast)
    f.cast:Hide()
    f.bar = B.New(f, 1, true)
    f.bar:Hide()
    f.bar.away = true
    f.has, f.lay, f.wide = {}, {}, S.WIDTH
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
    local right = (casting or S.Numbers()) and S.RIGHT or 0
    f.right:ClearAllPoints()
    f.right:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, y)
    f.right:SetWidth(S.RIGHT)
    f.right:SetShown(right > 0)
    local left = 0
    if not casting and f.levelWords and f.levelWords ~= "" then
        left = (tonumber(A.Safe(f.level:GetStringWidth())) or 14) + 3
    end
    f.level:SetShown(left > 0)
    f.level:ClearAllPoints()
    f.level:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, y)
    f.name:ClearAllPoints()
    f.name:SetPoint("BOTTOMLEFT", f, "TOPLEFT", left, y)
    f.name:SetWidth(math.max(20, f.wide - left - right))
end
-- Every line in its place (after a change of size, scale, or of what shows).
function S.Place(f)
    local k = pixels(f)
    f.k = k
    f.has.dots = S.Look() == "dots"
    local L = S.Lay(S.Size(), k, f.has, f.lay)
    f:SetSize(f.wide, math.max(L.health, L.under))
    line(f, 0, L.health, f.health)
    line(f, L.castY, L.cast, f.cast)
    line(f, L.threatY, L.threat, f.bar)
    if f.dots then
        local d = f.dots
        d:ClearAllPoints()
        if f.has.dots then d:SetPoint("TOP", f, "TOP", 0, -L.comboY)
        else line(f, L.comboY, L.combo, d) end
    end
    placeWords(f)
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
function S.Name(f, name, level)
    f.said = name                       -- (may be hidden: only ever handed on)
    if f.levelWords ~= level then
        f.levelWords = level
        f.level:SetText(level)
        f.level:SetTextColor(1, 0.82, 0.2)
        placeWords(f)
    end
    if not f.has.casting then f.name:SetText(name) end
end
local function nameColor(f)
    if f.has.casting then return end
    local c = f.target and 1 or 0.8
    f.name:SetTextColor(c, c, c)
end
-- target: it's your target (its name is white, the others' a little darker; the game itself fades those plates).
function S.Target(f, target)
    if f.target == target then return end
    f.target = target
    nameColor(f)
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
    if f.has.casting then return end    -- (the seconds are there)
    local v, key
    if r and S.Numbers() then v, key = S.Share(r, B.Hidden) end
    S.Write(f, v, key)
end
S.PLAIN = { 0.9, 0.9, 0.9 }          -- (a hidden share: whether it's close can't be told)
S.refused = nil      -- why the game wouldn't take a hidden share in a text (nil: it has, or never had to)
S.wrote = 0          -- hidden shares written
function S.Write(f, v, key)
    if key == nil then
        if f.wrote ~= nil then f.wrote = nil; f.right:SetText("") end
        return
    end
    if f.wroteKey ~= key or f.wrote == nil then
        f.wroteKey = key
        local c = B.COLORS[key] or S.PLAIN
        f.right:SetTextColor(c[1], c[2], c[3])
    end
    if B.Hidden(v) then
        if S.refused then return end
        local ok, err = B.Give(f.right.SetFormattedText, v, f.right, "%.0f%%", v)
        if ok then S.wrote = S.wrote + 1 else S.refused = tostring(err); f.right:SetText("") end
        f.wrote = false
        return
    end
    v = math.floor(v + 0.5)
    if f.wrote == v then return end
    f.wrote = v
    f.right:SetFormattedText("%d%%", v)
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
    f.wrote, f.wroteKey = nil, nil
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
end
function S.Casting(f) return casts[f] ~= nil end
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
        if not S.Numbers() and not f.has.casting then S.Write(f, nil) end
    end
end
S.heard = {}
function S.OnChange(fn) S.heard[#S.heard + 1] = fn end
-- what: "size", "combo", "numbers"; Flow's own first choice is kept as none.
function S.Choose(what, value)
    if value == false or (what == "size" and value == S.SIZES[1].key) or (what == "combo" and value == S.LOOKS[1].key) then value = nil end
    ns.db.plateOwn[what] = value
    S.Again()
    for _, fn in ipairs(S.heard) do fn() end
end
