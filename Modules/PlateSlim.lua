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
-- At its left stands who it is: its level and kind, or your target's picture with the level on it, and a raid mark. At its right,
-- what a quest of yours wants of it (PlateSquare.lua; in the thin sizes over the share of threat). Only the level's room is always there.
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
-- WHOSE (26.53.188): an enemy's as above. Somebody you don't fight has no threat, no points, no line for a finishing blow and no
-- colours for how hard it is, and numbers only as your target (S.Who). One of the town is its level and name alone, in the middle over
-- its head, until it's hurt or casts (S.Bare); then it's drawn as all the others.
--
-- Drawn the same way on the samples (PlateThreatSample.lua) and on the real nameplates (PlateOwn.lua). A number the game
-- may hide is only ever handed on: to a bar's SetValue, a text's SetText.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local B, PC, Q = P.bar, ns.plateCombo, ns.plateSquare
local BP, C = ns.barParts, ns.castLine            -- (the parts it's put together from: UI/BarParts.lua, UI/CastLine.lua)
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
    { key = "soft", label = "Soft circle", tip = "The same, with a soft dark patch behind it and behind each sign." },
    { key = "name", label = "In the name", tip = "The level stands before the name, and not in a bubble on your target's picture." },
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
-- (26.53.156) How health is written, for whoever Numbers says. "Sometimes you need to see the percent, sometimes you need to see
-- the health." Both means in one; Split stands apart, over the bar and in it, where a bar is high enough for that.
S.WRITTEN = {
    { key = "auto", label = "Auto", width = 62, tip = "Your target's as 1.24K/2.01K, the others' as 62%; in the big size both, 1.24K (62%)." },
    { key = "amount", label = "Amount", width = 78, tip = "What's left: 1.24K." },
    { key = "percent", label = "Percent", width = 78, tip = "62%." },
    { key = "both", label = "Both", width = 62, tip = "1.24K (62%): over the bar, or in it in the big size." },
    { key = "split", label = "Split", width = 62, tip = "In the big size the amount stands over the bar and the percent in it; while it casts, the spell stands over the cast bar and its seconds in it. In the other sizes no words fit in a bar: 1.24K (62%) over it." },
}
S.CAST, S.GAP, S.NAME, S.FONT = 2, BP.GAP, 10, 9     -- the cast line, between two lines, the name's line and its letters
S.BESIDE, S.PAST = 2, 4                          -- between the plate and what stands at its left, and at its right
S.SMALL = 8                                      -- the letters of the others' health
S.INSET = 3                                      -- a word in a bar, from the bar's end (the big size)
S.WIDTH = 124                                    -- how wide, where the game doesn't say
S.HOSTILE, S.NEUTRAL, S.TAPPED = { 0.80, 0.14, 0.12 }, { 0.88, 0.76, 0.12 }, { 0.50, 0.50, 0.50 }
S.AMBER, S.GREY, S.TRACK = C.AMBER, C.GREY, BP.TRACK
S.FRIENDLY = { 0.30, 0.80, 0.30 }                -- somebody friendly, without a class of their own or with that off
S.HEAL, S.SHIELD = { 0.20, 0.78, 0.66, 0.85 }, { 0.85, 0.93, 1.00, 0.70 }     -- healing on its way, and what a shield takes

-- Pure: one of a list by its key, else Flow's own choice (list.start, else the first).
function S.Of(list, key)
    for _, d in ipairs(list) do if d.key == key then return d end end
    return list[list.start or 1]
end
S.SIZES.start, S.NUMBERS.start = 2, 3          -- (26.53.147: 4, 3, 2 and every enemy's; it was 3, 2, 1 and your target's)
S.PICTURES = Q.KINDS
S.LISTS = { level = S.LEVELS, gap = S.GAPS, size = S.SIZES, combo = S.LOOKS, numbers = S.NUMBERS, written = S.WRITTEN, picture = S.PICTURES }
function S.Size() return S.Of(S.SIZES, cfg().size) end
function S.Level() return S.Of(S.LEVELS, cfg().level).key end
function S.Gap() return S.Of(S.GAPS, cfg().gap).key end
function S.Look() return S.Of(S.LOOKS, cfg().combo).key end
function S.Numbers()
    local v = cfg().numbers
    return S.Of(S.NUMBERS, v == true and "mine" or v).key      -- (true: the tick of 26.53.98)
end
function S.Written() return S.Of(S.WRITTEN, cfg().written).key end
function S.PictureKind() return S.Of(S.PICTURES, cfg().picture).key end
-- Elites and bosses in the big size, whatever the rest have.
function S.Bigger() return cfg().bigger == true end
-- A choice as this one has it: its own (f.own: a sample that always shows one thing), else yours.
local YOURS = { level = S.Level, gap = S.Gap, written = S.Written, picture = S.PictureKind }
function S.Has(f, what)
    local own = f.own and f.own[what]
    if type(own) == "function" then own = own() end
    return own or YOURS[what]()
end
-- The size of this one. f.size: its own (a unit frame, a sample); f.big: it's an elite or a boss.
function S.SizeOf(f) return f.size or (f.big and S.Bigger() and S.BIG) or S.Size() end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
S.PerUnit, S.Px = BP.PerUnit, BP.Px

-- Where every line stands. y: how far its top is under the top of the health bar (what's above it is below 0); h: how high.
-- has: { threat, combo, casting, dots, power (a unit frame: the second line is its power, and there's no third) }. between: the
-- gap's key. out: a table to fill again. -> out
-- (has.bare: no bars now, only the name's line.)
function S.Lay(size, k, has, out, between)
    out = out or {}
    local one = S.Px(S.GAP, k)
    local gap = BP.Gap(between, k)
    out.health = S.Px(size.health, k)
    out.threat, out.combo, out.cast = S.Px(size.threat, k), has.dots and PC.HEIGHT or S.Px(size.combo, k), S.Px(size.cast or S.CAST, k)
    out.bars = BP.Stack(out, gap, "health", true, "threat", has.threat, "combo", has.combo and not has.dots)   -- (the dots aren't a bar)
    if has.dots then out.comboY = out.bars + 2 * one end
    out.under = has.combo and out.comboY + out.combo or out.bars
    out.castY = -(gap + out.cast)
    out.nameY = (has.casting and out.castY or 0) - one        -- the bottom of the name's line
    -- For what stands at its left: from the top of the name's line (no cast) to the foot of the last line, if all of them showed.
    out.above = S.Px(S.NAME, k) + one
    -- (The big size has high lines: without threat the level would hang far under the one bar there is.)
    out.foot = out.health + ((has.threat or not size.words) and gap + out.threat or 0)
    if not has.power and (has.combo or not size.words) then out.foot = out.foot + (has.dots and 2 * one or gap) + out.combo end
    if has.bare then out.foot = 0 end
    out.side = out.above + out.foot
    out.gap = gap
    return out
end

-- Which numbers it has. numbers: "none", "mine", "all"; big: its bars are high enough for words; how: one of S.WRITTEN. -> its
-- health (as BP.Health has it, or "": none), and whether the share of threat is written
function S.Words(numbers, target, big, how)
    local mine = target and numbers ~= "none" or false
    if not (mine or numbers == "all") then return "", mine end
    if how == "split" and not big then how = "both" end
    if how and how ~= "auto" then return how, mine end
    return big and "both" or mine and "health" or "percent", mine
end

-- The health bar's colour. reaction: the game's 1 to 8; tapped: someone else's.
function S.Tone(reaction, tapped)
    if tapped then return S.TAPPED end
    reaction = tonumber(reaction)
    return reaction and reaction >= 4 and S.NEUTRAL or S.HOSTILE
end

-- The same for anybody: a player has its class's colour, if you have health by class (UI/Style.lua); a friend is green. attack: you may
-- fight it (false: red would say you can). -> one of the tables above, or a class's own
local classes = {}
function S.ClassTone(class)
    local c = type(class) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class] or nil
    if not c then return nil end
    local t = classes[class]
    if not t or t[1] ~= c.r or t[2] ~= c.g or t[3] ~= c.b then t = { c.r, c.g, c.b }; classes[class] = t end
    return t
end
function S.WhoTone(class, reaction, attack)
    local own = S.ClassTone(class)
    if own then return own end
    reaction = tonumber(reaction)
    if reaction and reaction > 4 then return S.FRIENDLY end
    return attack and S.Tone(reaction) or S.NEUTRAL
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
local function words(f, justify, size)
    local t = f:CreateFontString(nil, "OVERLAY")
    ns.style.Letters(t, size or S.FONT)
    t:SetJustifyH(justify)
    t:SetWordWrap(false)
    t:SetHeight(S.NAME)
    return t
end
-- How wide each number's column is: its longest, measured once in the game's own letters on words anyone may see.
S.LONGEST = { health = "188K/188K", healthPoint = "1.88K/1.88K", both = "1.88K (100%)", amount = "1.88K", percent = "100%", secs = "88.8" }
local columns
function S.Column(what)
    if not columns then
        local function long(size, s, least) return math.max(least, Q.Wide(s, size) + 2) end
        columns = { percent = long(S.SMALL, S.LONGEST.percent, 18), secs = long(S.FONT, S.LONGEST.secs, 18), share = long(S.FONT, S.LONGEST.percent, 20),
            both = long(S.FONT, S.LONGEST.both, 40), amount = long(S.FONT, S.LONGEST.amount, 24),
            health = math.max(long(S.FONT, S.LONGEST.health, 40), long(S.FONT, S.LONGEST.healthPoint, 40)) }
    end
    return columns[what] or 0
end
local line = BP.Line

-- opts, for a unit frame: power (it has that line), bright (its name is white, your target or not), ending = fn(f, big) -> its
-- health's numbers, as S.Words' first answer.
function S.New(parent, up, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetSize(S.WIDTH, 3)
    f.black = BP.Black(f)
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
    BP.Track(f.health)
    f.notch = BP.NewNotch(f.health)
    f.cast = ns.ui.Bar(f, { area = "plates" })
    f.cast:SetFrameLevel(f:GetFrameLevel() + 1)
    BP.Track(f.cast)
    f.cast:Hide()
    f.has, f.lay, f.wide, f.what = {}, {}, S.WIDTH, ""
    f.casts = false
    f.reach, f.room, f.low, f.framed, f.size, f.big, f.words, f.split, f.notchAt, f.own = 0, 0, false, false, false, false, false, false, false, false
    f.past = 0
    f.who, f.ally, f.only, f.bare, f.inset, f.tint = false, false, false, false, 0, false
    f.ending, f.bright, f.power = opts.ending or false, opts.bright or false, false
    f.layout = false                              -- (one of its own: Frames/Draw.lua, { Place(f, k), Words(f), Signs(f) }. The rest is the same.)
    if opts.power then
        f.power = ns.ui.Bar(f, { area = "plates" })
        f.power:SetFrameLevel(f:GetFrameLevel() + 1)
        BP.Track(f.power)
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
local function dress(f, big, split)
    local own = S.IN_BAR
    local function set(t, size, justify) ns.style.Letters(t, size); t:SetJustifyH(justify); t:SetHeight(S.NAME) end
    set(f.name, S.FONT, "LEFT")
    set(f.nums.health, big and not split and own.health or S.FONT, "RIGHT")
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
-- How far the right side reaches, and the edge there (f.far: what of the game's hangs on it).
local function placeRight(f)
    local q = f.square
    local signs = not f.low and q.far > 0 and S.PAST + q.far or 0
    f.past = math.max(signs, f.shares and not f.words and 3 + S.Column("share") or 0)
    if f.far then
        f.far:ClearAllPoints()
        f.far:SetPoint("LEFT", f, "TOPRIGHT", f.past - f.inset, f.has.bare and f.lay.above / 2 or -f.lay.health / 2)
    end
end
-- What stands at both sides hangs on the ends of the bars, or of the words where there are no bars.
local function hangSigns(f)
    local q, foot = f.square, f.lay.foot
    q:ClearAllPoints(); q.right:ClearAllPoints()
    if f.low then
        q:SetPoint("CENTER", f, "TOPLEFT", f.inset, -(foot + 3 + Q.DO / 2))
        q.right:SetPoint("CENTER", q, "CENTER")
    else
        q:SetPoint("CENTER", f, "TOPLEFT", f.inset - S.BESIDE, -foot)
        q.right:SetPoint("CENTER", f, "TOPRIGHT", S.PAST - f.inset, -foot)
    end
end
-- The level before the name, `left` from the plate's left end.
local function levelAt(f, left, y)
    local q = f.square
    for _, region in ipairs({ q.level, q.skull }) do
        region:ClearAllPoints()
        region:SetPoint("BOTTOMLEFT", f, "TOPLEFT", left, y + (region == q.skull and 0 or 0.5))
    end
end
S.WIDER = 1.4                                    -- how wide a name alone may be, of the plate's width, before it's cut
local edges
-- A name alone: in the middle, its level before it, and what stands beside it close to its ends. (One the game hides can't be
-- measured: in the middle of all the room, without a level.)
local function placeBare(f)
    local y, q = -f.lay.nameY, f.square
    local named = A.Safe(f.named)
    local level = q.look == "name" and (q.text or "") ~= "" and type(named) == "string"
    local left = level and (q.text == "skull" and 11 or Q.Wide(q.text, S.FONT)) + 2 or 0
    local wide = type(named) == "string" and math.min(Q.Wide(named, S.FONT) + 2, S.WIDER * f.wide - left) or f.wide
    local inset = math.floor((f.wide - left - wide) / 2 * f.k + 0.5) / f.k
    f.what = ""
    f.nums.health:Hide(); f.nums.percent:Hide(); f.share:Hide(); f.spell:Hide(); f.right:Hide()
    f.shares = false
    q.level:SetShown(level or q.look ~= "name"); q.skull:SetShown(level and q.text == "skull")
    if level then levelAt(f, inset, y) end
    f.name:Show()
    f.name:SetJustifyH(type(named) == "string" and "LEFT" or "CENTER")
    f.name:ClearAllPoints()
    f.name:SetPoint("BOTTOMLEFT", f, "TOPLEFT", inset + left, y)
    f.name:SetWidth(wide)
    if f.inset ~= inset then
        f.inset = inset
        hangSigns(f)
        edges(f)
    end
end
-- The words, in the room they have now.
local function placeWords(f)
    if f.layout then return f.layout.Words(f) end
    if f.has.bare then return placeBare(f) end
    local y, casting, big, q = -f.lay.nameY, f.has.casting or false, f.words, f.square
    local what, share
    if f.ending then what, share = f.ending(f, big), false else
        local numbers = S.Numbers()
        what, share = S.Words(f.ally and numbers == "all" and "mine" or numbers, f.target, big, S.Has(f, "written"))
        share = share and not f.ally
    end
    f.what = what
    local above = not big and (what == "percent" and f.nums.percent or what ~= "" and f.nums.health) or what == "split" and f.nums.health or nil
    local wide = what == "split" and "amount" or what == "percent" and f.short and "amount" or what
    f.nums.health:SetShown(what ~= "" and what ~= "percent")
    f.nums.percent:SetShown(what == "percent" or what == "split" or what == "ends")
    f.share:SetShown(share)
    if f.shares ~= share then f.shares = share; placeRight(f) end
    local over = casting and (not big or f.split)               -- (the spell stands over the bar, in the name's place)
    f.name:SetShown(not over)
    f.spell:SetShown(casting); f.right:SetShown(casting)
    -- The level before the name, if that's where it goes.
    local left = 0
    if q.look == "name" and (q.text or "") ~= "" then
        levelAt(f, 0, y)
        left = (q.text == "skull" and 11 or Q.Wide(q.text, S.FONT)) + 2
    end
    local room = f.wide - left
    if big then
        -- (Health at the right end, as over a thin bar: clear of the line for a finishing blow, and on what's empty first.)
        local all, secs = f.wide - 2 * S.INSET, S.Column("secs")
        BP.Into(f.nums.health, f.health, what == "ends" and "LEFT" or "RIGHT", all, S.INSET); BP.Into(f.nums.percent, f.health, "RIGHT", all, S.INSET)
        BP.Into(f.spell, f.cast, "LEFT", math.max(20, all - secs - 2), S.INSET); BP.Into(f.right, f.cast, "RIGHT", secs, S.INSET)
    end
    if above then
        above:ClearAllPoints()
        above:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, y)
        above:SetWidth(S.Column(wide))
        room = room - S.Column(wide) - 2
    end
    if over then
        -- As wide as it is, so the seconds come right behind it, or cut where there isn't the room. (One the game hides
        -- can't be measured: all the room.)
        local secs = not big and S.Column("secs") + 2 or 0
        local most = math.max(12, room - secs)
        local spell = A.Safe(f.spelling)
        f.spell:ClearAllPoints()
        f.spell:SetPoint("BOTTOMLEFT", f, "TOPLEFT", left, y)
        f.spell:SetWidth(type(spell) == "string" and math.min(most, Q.Wide(spell, S.FONT) + 2) or most)
        if not big then
            f.right:ClearAllPoints()
            f.right:SetPoint("BOTTOMLEFT", f.spell, "BOTTOMRIGHT", 2, 0)
            f.right:SetWidth(S.Column("secs"))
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
    local at = p and p.shows and q.plan.picture
    if at then
        p:ClearAllPoints()
        p:SetPoint("CENTER", q, "CENTER", at.x, at.y)
    end
    f.reach = reach
    if f.left then
        f.left:ClearAllPoints()
        f.left:SetPoint("RIGHT", f, "TOPLEFT", f.inset - reach, f.has.bare and L.above / 2 or -L.health / 2)
    end
    if f.room ~= room then
        f.room = room
        if f.moved then f.moved(f) end
    end
end
function edges(f) placeLeft(f); placeRight(f) end
-- What stands at both sides, put again. -> false: a mark Flow can't draw
local function putSigns(f)
    if f.layout then return f.layout.Signs(f) end
    local s = f.put or {}
    f.put = s
    local p = f.picture
    if p then
        Q.PictureSize(p, f.lay.side, S.Px(1, f.k))
        f.framed = Q.Ring(p, s.class)
    end
    local shows = p and p.shows
    s.framed, s.todo, s.now = shows and f.framed or nil, f.todo, f.now
    s.picture, s.over, s.edge, s.square = shows and p.side or nil, shows and p.over or nil, p and p.edge or nil, shows and p.square or nil
    local drew = Q.Put(f.square, s)
    placeLeft(f); placeRight(f)
    return drew
end

-- Every line in its place (after a change of size, scale, or of what shows).
function S.Place(f)
    local k = pixels(f)
    f.k = k
    if f.layout then return f.layout.Place(f, k) end
    f.has.dots = S.Look() == "dots"
    local bare = f.bare and not f.has.casting and true or nil
    if f.has.bare ~= bare then
        f.has.bare = bare
        f.health:SetShown(not bare)
        if not bare then                         -- (the bars' own ends again)
            f.inset, f.placedAt = 0, nil
            f.name:SetJustifyH("LEFT"); f.square.level:Show(); f.square.skull:SetShown(f.square.text == "skull")
        end
    end
    local size, between = S.SizeOf(f), S.Has(f, "gap")
    local big = size.words or false
    local split = big and not f.ending and S.Has(f, "written") == "split"
    local other = f.words ~= big or not f.dressed
    if other or f.split ~= split then
        f.words, f.split, f.dressed = big, split, true
        dress(f, big, split)
        if S.Casting(f) then S.CastColor(f, f.casts.locked) end
    end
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
    BP.Behind(f.black, f, f.has.casting and L.castY or 0, L.bars, bare and "clear" or between)
    if f.coming then f.coming:SetWidth(f.wide); f.shield:SetWidth(f.wide) end
    if f.notchAt then BP.Notch(f.notch, f.health, f.notchAt, f.wide, L.health, k) end
    local q = f.square
    -- (The signs at the right are in line with the name, over the share of threat; in the big size, where that's in its bar, in line
    -- with the health bar.)
    local again = Q.Set(q, L.side, S.Has(f, "level"), f.low, big and L.foot - L.health / 2 or nil)
    if f.picture then Q.PictureSize(f.picture, L.side, S.Px(1, k)) end
    if again or f.placedAt ~= L.foot then
        f.placedAt = L.foot
        hangSigns(f)
        putSigns(f)
    end
    placeWords(f)
end
-- How much room is always kept at the left, and how far what stands there now reaches; how far the right side does.
function S.Room(f) return f.room end
function S.Side(f) return f.reach end
function S.Past(f) return f.past end
-- A spot that follows the end of one side, for what stands beyond it: "left" or "far" (the right).
function S.Edge(f, side)
    if f[side] then return f[side] end
    local e = CreateFrame("Frame", nil, f)
    e:SetSize(1, 1)
    f[side] = e
    if side == "left" then placeLeft(f) else placeRight(f) end
    return e
end
-- In one row under it instead, clear of both sides (the game keeps something there that won't move).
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
-- (26.53.188) Whose plate it is, before it's placed: nil or "mob", one you fight; "foe", a player you may fight; "friend", a player; "calm",
-- one of the town, a pet or a totem of your side. A frame goes from one to the next, so all of it is said each time.
-- only: the game shows a friend by name alone (its own setting).
S.CALM = { level = "name", picture = "none" }    -- (what one of the town has, whatever you chose: quiet)
function S.Who(f, who, only)
    who, only = who ~= "mob" and who or false, only and true or false
    if f.who == who and f.only == only then return end
    f.who, f.ally, f.only = who, who == "friend" or who == "calm", only
    f.own = (only or who == "calm") and S.CALM or false
    f.bare = false
    if f.ally then S.Notch(f, false) end
    S.Tint(f, nil)
    S.Coming(f)
    S.Place(f)
end
-- Its name alone, as long as it doesn't cast. -> true: it wasn't so before
function S.Bare(f, on)
    on = on and true or false
    if f.bare == on then return end
    f.bare = on
    S.Place(f)
    if not on and f.tell then f.tell(f) end
    return true
end
-- Where a finishing blow starts to work, for your target. share: nil: the one of your own spells. It's a place on the bar: no
-- health is compared, so it works where the game hides it.
function S.Notch(f, on, share)
    share = on and not f.ally and (share or S.NotchShare()) or false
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
function S.Name(f, name)                                 -- (may be hidden: only ever handed on)
    f.named = name
    f.name:SetText(name)
    if f.has.bare then placeWords(f) end
end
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
-- (A unit frame has its own choice: f.pic.)
function S.PictureOf(f)
    if f.layout then return f.pic or "none", f.unit or nil end
    return S.Has(f, "picture"), f.target and f.unit or nil
end
function S.Picture(f)
    local kind, unit = S.PictureOf(f)
    if not f.picture then
        if kind == "none" or not unit then return end
        f.picture = Q.NewPicture(f)
    end
    Q.PictureSize(f.picture, f.lay.side, S.Px(1, f.k))
    Q.Picture(f.picture, kind, unit)
    putSigns(f)
end
local function nameColor(f)
    local c, t = (f.target or f.bright) and 1 or 0.8, f.tint
    if t then
        c = c == 1 and 1 or 0.92                        -- (a colour reads darker than white does)
        f.name:SetTextColor(t[1] * c, t[2] * c, t[3] * c)
    else f.name:SetTextColor(c, c, c) end
end
-- The name in a colour of its own (nil: white, as an enemy's).
function S.Tint(f, c)
    c = c or false
    if f.tint == c then return end
    f.tint = c
    nameColor(f)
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
    -- (Only what's left, if you chose that for every bar: UI/Style.lua.)
    local how = ns.style.Amount() == "left" and (what == "health" and "amount" or what == "ends" and "split") or what
    local short = BP.Health(f.nums, how, unit, cur, max)
    if (f.short or false) ~= short then f.short = short; placeWords(f) end      -- (an amount there wants more room than a percent)
end
function S.Color(f, c)
    if f.tone == c then return end
    f.tone = c
    f.health:SetStatusBarColor(c[1], c[2], c[3], 1)
end

-- Healing on its way, and behind that what a shield takes, from where the health ends: as the game's own friendly nameplates have them. Each
-- may be hidden: it's only handed to a bar as long as the plate, and what's past the end is cut off. Nothing given: both away.
local function given(v)
    if Q.Hidden(v) then return v, true end
    v = tonumber(v) or 0
    return v, v > 0
end
function S.Coming(f, max, heal, shield)
    local h, some = given(heal)
    local s, more = given(shield)
    if not f.coming then
        if not (some or more) then return end
        local clip = CreateFrame("Frame", nil, f.health)
        clip:SetAllPoints(f.health)
        clip:SetClipsChildren(true)
        local from = f.health
        for _, key in ipairs({ "coming", "shield" }) do
            local b, c = ns.ui.Bar(clip, { area = "plates" }), key == "coming" and S.HEAL or S.SHIELD
            local fill = from:GetStatusBarTexture()
            b:SetPoint("TOPLEFT", fill, "TOPRIGHT")
            b:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT")
            b:SetWidth(f.wide)
            b:SetStatusBarColor(c[1], c[2], c[3], c[4])
            f[key], from = b, b
        end
        f.clip = clip
    end
    f.clip:SetShown(some or more)
    if not (some or more) then return end
    f.coming:SetMinMaxValues(0, max); f.coming:SetValue(h)
    f.shield:SetMinMaxValues(0, max); f.shield:SetValue(s)
end

-- r: what B.Read found and B.Paint has drawn on f.bar, or nil: no threat to show.
function S.Threat(f, r)
    if f.ally then r = nil end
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
-- c: as C.Run has it (UI/CastLine.lua): { name, start, finish, channel, locked }, over() and after = fn(f), when it is.
local function castColor(f, locked)
    local text = not (f.words and not f.split) and f.spell or nil            -- (in the bar it's white)
    f.mixed = C.Color(f.cast, text, locked) or f.mixed
    if not text then C.Plain(f.spell); f.mixed = nil end
end
S.CastColor = castColor
function S.Cast(f, c)
    f.casts, c.text = c, f.right
    f.right:SetTextColor(0.95, 0.95, 0.95)
    f.spelling = c.name                 -- (may be hidden)
    f.spell:SetText(c.name)
    castColor(f, c.locked)
    if not c.ended then
        local after = c.after
        c.ended = true
        c.after = function() S.CastOver(f); if after then after(f) end end
    end
    C.Run(f.cast, c)
    if f.has.casting then placeWords(f) else set(f, "casting", true) end       -- (another spell: as wide as that one)
end
function S.CastOver(f)
    if not f.casts then return end
    C.Stop(f.cast)
    f.casts = false
    if f.mixed then f.mixed = nil; C.Plain(f.spell) end
    set(f, "casting", false)
end
function S.Casting(f) return f.casts and C.On(f.cast) or false end
-- A cast as the game says it: one table for each drawing, filled again for the next. unitOf() -> whose.
function S.NewCast(unitOf) return { over = function() return not ns.plateOwn.CastNow(unitOf()) end } end
-- What `unit` casts now, drawn or put away. -> true when a cast begins that wasn't there
function S.CastNow(f, c, unit)
    if not C.Read(c, unit) then S.CastOver(f) return false end
    local new = not S.Casting(f)
    S.Cast(f, c)
    return new
end

local function again(f)
    local points, max, ready = f.points, f.max, f.ready
    S.Combo(f, nil)
    S.Place(f)
    if points then S.Combo(f, points, max, ready) end
    if S.Numbers() == "none" then S.Write(f, nil) end
    if f.picture or S.PictureOf(f) ~= "none" then S.Picture(f) end
    if f.tell then f.tell(f) end
end
-- Every plate drawn so far, again: after a choice. An error in one keeps none of the others from it; f.slip(err) is whose it is (nil: told
-- as any other, when all are done).
function S.Again()
    local first
    for f in pairs(S.all) do
        local ok, err = pcall(again, f)
        if not ok then
            if f.slip then f.slip(err) else first = first or err end
        end
    end
    if first then error(first, 0) end
end
S.heard = {}
function S.OnChange(fn) S.heard[#S.heard + 1] = fn end
local function changed()
    S.Again()
    for _, fn in ipairs(S.heard) do fn() end
end
-- (Other letters, or amounts: every word again, and how wide they are.)
ns.style.OnChange(function()
    Q.Forget()
    columns = nil
    for f in pairs(S.all) do f.dressed = false end
    changed()
end)
-- what: a key of S.LISTS.
function S.Choose(what, value)
    ns.db.plateOwn[what] = S.Of(S.LISTS[what], value).key
    changed()
end
function S.SetBigger(on)
    ns.db.plateOwn.bigger = on and true or nil
    changed()
end
