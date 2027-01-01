-------------------------------------------------------------------------------
-- Flow - Frames/Draw.lua
-- (Flow Unit Frames, stage a) The full look of a unit frame: "you're making my unit frames look just like nameplates. That's not
-- the mission at all." High bars, the level and name over them, the amount and the share of health in them, power under it, a
-- cast bar, and a picture at one side: round, in the game's own elite dragon, or square where it moves (26.53.202).
--
-- It is a nameplate's drawing (PlateSlim.lua S.New) with a layout of its own (f.layout): health, cast, numbers, level, raid mark and
-- picture are one code for both, and only where they stand differs. So FD says where, and S and Q draw.
--
--   FD.Lay(spec, k, between, out, edge)   pure: where everything stands. spec: Frames/Choices.lua's C.Spec(kind)
--   FD.Use(f, spec)        this drawing looks like that now; nil: like a nameplate (slim)
-- Nothing here is secure, and nothing secure hangs on it: it may all change in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local S, Q = ns.plateSlim, ns.plateSquare
local FD = {}
ns.frameDraw = FD

FD.NAME = 13             -- the line of the name over the bars
FD.APART = 4             -- between the picture and the bars
FD.INSET = 4             -- a word in a bar, from its end
FD.SIGNS = 20            -- the signs' size, as Q.Plan counts: about 13 high
FD.TODO = 110            -- what to do with your target, and how many, stands in the name's line of a frame at least this wide
FD.POWER, FD.CAST = 0.4, 0.55      -- how high power and the cast bar are, of health
FD.CAST_LEAST = 11       -- a cast bar has words in it
FD.WORDED = 11           -- so has a power bar with numbers: never lower than this
FD.COMBO, FD.MANA = 4, 3 -- the line of combo points (dashes), and a druid's mana in a form
FD.LEAST = 10            -- what's left of health at least, when those take their lines from it
FD.SPEC = { look = "full", width = 180, high = 20, picture = "none", side = "left", words = "above", power = true, cast = false }

-- (26.53.285) The letters in its bars: one size, whatever the height. They went by "Height" less the lines that may come, and a mob without
-- power has a bar twice that high: so a higher bar had smaller letters than a low one beside it. One size is the only rule by which the same
-- height has the same letters whoever is in it, and a higher bar never smaller ones. Its digits fit the lowest bar there is; where a bar is too short
-- for all of the numbers, fewer of them (FD.Fitting). Bigger all in all: the frame's "Size".
FD.LETTERS = 12
-- (26.53.289) Its power and its cast stand in lower bars, and 12 touched their edges: on a picture of the game at 1.8 pixels a unit the numbers are
-- 18 pixels high, a little over the middle, in a bar of 20. So they go by that bar, which goes by "Height" alone: still the same whoever is in it.
FD.SMALL, FD.TALL = 10, 12.5
function FD.Letters(bar) return bar >= FD.TALL and FD.LETTERS or FD.SMALL end
FD.LOW = 10              -- a power bar lower than this has no words in it

local NOTHING = {}
-- Pure. k: how many pixels one unit is; between: the gap's key; edge: the line round the bars (inside of the frame, at its sides). All from the
-- frame's top left corner, down and right.
-- now: what shows of what comes and goes: { combo, mana, dots, powerless (it has no mana, rage or energy at all) }. Their lines are taken from health, so the frame is as high with them as without.
-- With the cast bar inside (spec.cast "in") its room is part of the frame, always: health and power have it while nobody casts (now.squeeze:
-- 0 to 1, how much of it the bar has; Squeeze.lua). spec.high is health's height while somebody does.
-- -> { x, w (the bars'), healthY, health, powerY, power (false: none), manaY, mana, comboY, combo,
--      powerLeast (its power, as low as it ever gets), castY, cast, nameY (false: in the bar), text (the words' room in the bar), high (all of it, without
--      the cast), room (the cast bar's, under it), side (the picture's size), taken (that and what's between it and the bars), pictureX, width (all of it) }
function FD.Lay(spec, k, between, out, edge, now)
    out, edge, now = out or {}, edge or 0, now or NOTHING
    local gap = ns.barParts.Gap(between, k, edge)
    out.cast = S.Px(math.max(FD.CAST_LEAST, spec.high * FD.CAST), k)
    out.inside = spec.cast == "in" and gap + out.cast or 0
    local rest = Q.Whole(out.inside * (1 - (now.squeeze or 0)), k)           -- (what health and power have of it now)
    local mine = out.inside - rest
    local above = spec.words == "above"
    local y = edge + (above and S.Px(FD.NAME, k) + S.Px(1, k) or 0)
    out.nameY = above and 0 or false
    -- (The line counts in its height: a frame is as high with it as without.)
    out.healthY, out.health = y, S.Px(spec.high, k) - 2 * edge
    out.combo, out.mana = S.Px(now.dots and ns.plateCombo.HEIGHT or FD.COMBO, k), S.Px(FD.MANA, k)
    local combo, mana = gap + out.combo, gap + out.mana
    local most = (spec.combo and combo or 0) + (spec.mana and mana or 0)
    out.health = math.max(out.health, math.min(out.health, S.Px(FD.LEAST, k)) + most)        -- (a low one is higher by what it lacks, always)
    out.health = out.health - (now.combo and combo or 0) - (now.mana and mana or 0)
    local worded = spec.powerText and spec.powerText ~= "none"
    out.power = spec.power and S.Px(math.max(3, spec.high * FD.POWER, worded and FD.WORDED or 0), k) or false
    -- (26.53.270: one that has no power of any kind: health has that bar's room too, and the frame is as high as ever.)
    if now.powerless and out.power then out.health, out.power = out.health + gap + out.power, false end
    out.powerLeast = out.power
    local small = out.health
    if out.power then
        local part = Q.Whole(rest * out.power / (out.power + out.health), k)
        out.power, rest = out.power + part, rest - part
    end
    out.health = out.health + rest
    -- (With your buffs standing on the bar, the words in it keep to its upper part.)
    local function text(high) return not above and spec.buffs == "on" and math.max(10, high - spec.buffSize - 2) or high end
    out.text = not above and spec.buffs == "on" and text(small) or out.health
    y = y + out.health
    if out.power then out.powerY = y + gap; y = out.powerY + out.power end
    if now.mana then out.manaY = y + gap; y = out.manaY + out.mana end
    if now.combo then out.comboY = y + gap; y = out.comboY + out.combo end
    out.castY = y + gap
    out.room = spec.cast and out.inside == 0 and gap + out.cast or 0
    if out.inside > 0 then
        y = y + mine
        out.castHigh = math.max(0, y - out.castY)
    else out.castHigh = out.cast end
    y = y + edge
    out.high = y
    -- (26.53.280: the width is the bars', and stays that. A picture is as high as the frame and stands beside them: the frame is wider by it.
    -- most: one that was smaller than that before stays so until you choose: Widths.lua.)
    out.side = math.floor(math.min(y, spec.most or y) * k + 0.001) / k                  -- (whole pixels, as all of it: its ring is as wide on each side)
    out.taken = spec.picture ~= "none" and out.side + FD.APART or 0
    out.gap, out.width, out.edge = gap, spec.width + out.taken, edge
    out.right = spec.side == "right"
    out.x, out.w = edge + (out.right and 0 or out.taken), spec.width - 2 * edge
    out.pictureX = out.right and out.width - out.side or 0
    out.pictureY = Q.Whole((y - out.side) / 2 + 0.001, k)           -- (half a pixel always goes the same way)
    return out
end

-- Pure: which numbers stand where. numbers: the choice; state: "Dead" and the like, said instead; above: the name has its own line;
-- power: there's a power bar with nothing written in it. -> S.Health's word (as BP.Health has them, or ""), and where the amount goes ("left", "right", "power")
FD.TWO = { full = "ends", both = "apart" }       -- (the percent at the other end, where there are two)
function FD.Says(numbers, state, above, power)
    if state then return "health", above and "left" or "right" end
    local what = ns.barParts.Mix(numbers).says
    if what == "" or what == "percent" then return what end
    if what == "amount" then return what, above and "left" or "right" end
    if above or power then return FD.TWO[what] or what, above and "left" or "power" end
    return what, "right"
end
FD.NUMBERS = 0.62                                -- of a bar with the name in it too, as much as this for its numbers
-- Pure but for the letters: what there's room for. half: the bar's, for words; size, low: the letters' in health and in power.
function FD.Fitting(what, at, half, size, low)
    local BP = ns.barParts
    if at == "power" then
        -- (Two bars: the amount has one to itself, the percent stands in the other with the name.)
        if S.Column(S.ENDS[what] or what, low) <= half then return what end
        return BP.LESS[what] or what
    end
    return BP.Shorter(what, at == "right" and half * FD.NUMBERS or half, function(w) return S.Needs(w, size) end)
end

local OWN = {}
-- (26.53.264) The level stands in its bubble at the picture's lower corner next to the bars, as on a nameplate; without a picture before the name.
local function levelLook(f) return f.picture and f.picture.shows and "plain" or "name" end
FD.OWN = OWN
-- What a frame can do without, each by itself (Back.lua, FB.EXTRAS). -> ok, and what fn says
local function extra(what, fn, ...) return ns.frameBack.Extra(what, fn, ...) end
-- (Two with something of the game's in their place: Extra.lua.)
local function swapped(key, fn, ...) return ns.fallBack.Must(key, fn, ...) end
local function comboLine(f, L)
    if f.has.dots then f.dots:ClearAllPoints(); f.dots:SetPoint("TOP", f, "TOPLEFT", L.x + L.w / 2, -L.comboY)
    else FD.Line(f, f.dots, L.x, L.comboY, L.w, L.combo) end
end
local function castLine(f, L, k, squeeze)
    local seen = L.castHigh * k >= 0.9
    FD.Line(f, f.cast, L.x, L.castY, L.w, seen and L.castHigh or L.cast)
    f.cast:SetAlpha(seen and 1 or 0)
    if not f.has.casting then                 -- (over, and its room not taken back yet: the empty bar)
        f.cast:SetShown(squeeze > 0)
        if squeeze > 0 then f.cast:SetMinMaxValues(0, 1); f.cast:SetValue(0) end
    end
end
local function line(f, region, x, y, w, h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    region:SetSize(w, h)
end
FD.Line = line
local function word(t, size, justify, high)
    ns.style.Letters(t, size)
    t:SetJustifyH(justify)
    t:SetHeight(math.max(high, size + 2))         -- (never lower than its letters: they're held by their middle)
    t:ClearAllPoints()
end

function OWN.Place(f, k)
    local spec = f.spec or FD.SPEC
    f.has.dots = S.Look() == "dots"
    local squeeze = ns.frameSqueeze.Now(f)
    local L = FD.Lay(spec, k, S.Gap(), f.lay, ns.barParts.Edge(S.LineOf(f), k), f.has)
    f.words, f.dressed = true, true               -- (the cast's words stand in its bar: white)
    f.wide = L.w
    f:SetSize(L.width, L.high)
    line(f, f.health, L.x, L.healthY, L.w, L.health)
    extra("cast", castLine, f, L, k, squeeze)
    if f.power then
        f.power:SetShown(L.power and true or false)
        if L.power then line(f, f.power, L.x, L.powerY, L.w, L.power) end
    end
    if f.mana and f.has.mana then swapped("druid mana", line, f, f.mana, L.x, L.manaY, L.w, L.mana) end
    if f.dots and f.has.combo then swapped("combo points", comboLine, f, L) end
    extra("line", ns.barParts.Behind, f.black, f, L.healthY, f.has.casting and L.inside == 0 and L.castY + L.cast or L.high - L.edge, S.Gap(), L.edge, L.x, L.w)
    if f.notchAt then ns.barParts.Notch(f.notch, f.health, f.notchAt, L.w, L.health, k) end
    if f.picture then extra("picture", Q.PictureSize, f.picture, L.side, k) end
    extra("signs", Q.Set, f.square, FD.SIGNS, levelLook(f), false)
    if f.put then OWN.Signs(f) else OWN.Words(f) end                 -- (and the signs with them: round the picture, where that stands now)
end

-- The signs and the level: round its picture as on a nameplate (Q.Spot, 26.53.253), and what's left of them in the name's line.
local function signs(f)
    local L, q = f.lay, f.square
    local top, high = L.nameY or L.healthY, L.nameY and FD.NAME or L.text
    local mid = -(top + high / 2)
    local x = L.x + (L.nameY and 0 or FD.INSET)
    if q.look == "name" then
        for _, region in ipairs({ q.level, q.skull }) do
            region:ClearAllPoints()
            region:SetPoint("LEFT", f, "TOPLEFT", x, mid)
        end
    end
    -- At the other end of the name's line; with the name in the bar, on the bar's upper edge, clear of the numbers.
    local from = L.nameY and L.x + L.w or L.x + L.w * 0.5 + 8
    if not L.nameY then mid = -L.healthY end
    local taken = 0
    local function put(region, wide)
        region:ClearAllPoints()
        region:SetPoint("RIGHT", f, "TOPLEFT", from - taken, mid)
        return wide
    end
    local round, now, todo = q.has.picture, q.has.now, q.has.todo
    -- (Without a picture from the line's end inwards, each in its turn: (o), raid mark, sign, what to do.)
    if now and not round then
        local wide = q.plan.now.size
        Q.NowAt(q, f, from - wide / 2, mid)
        taken = wide + 2
    end
    if q.has.mark and not round then
        local wide = q.plan.mark.size
        put(q.mark, wide); put(q.cell, wide)
        taken = taken + wide + 2
    end
    if q.has.sign and not round then
        put(q.sign.pic); put(q.sign.word)
        taken = taken + q.plan.sign.size + 2
    end
    if todo then
        q.right:ClearAllPoints()
        q.right:SetPoint("CENTER", f, "TOPLEFT", from - taken - q.plan.far, mid - q.plan.todo.y)
        taken = taken + q.plan.far + 3
    end
    f.taken = taken
end

-- The numbers of its power, in its bar: what's left at the one end, the percent at the other, as its health's. (Written by UF.PowerText.)
function OWN.Power(f)
    local spec, L = f.spec or FD.SPEC, f.lay
    local what = L.power and spec.powerText and ns.barParts.Mix(spec.powerText).says or ""
    if what == "" and not f.pows then f.powered, f.lacks = "", nil return end
    if not f.pows then
        f.pows = { health = f.over:CreateFontString(nil, "OVERLAY"), percent = f.over:CreateFontString(nil, "OVERLAY") }
        for _, t in pairs(f.pows) do t:SetWordWrap(false) end
    end
    local half = L.w - 2 * FD.INSET
    local size = FD.Letters(L.powerLeast or 0)
    local asked = FD.TWO[what] or what
    what = ns.barParts.Shorter(asked, half, function(w) return S.Needs(w, size) end)
    f.powered, f.lacks = what, ns.barParts.Without(asked, what)
    for key, t in pairs(f.pows) do
        local left = key == "health"
        word(t, size, left and "LEFT" or "RIGHT", L.power or 8)
        t:SetPoint(left and "LEFT" or "RIGHT", f.power, left and "LEFT" or "RIGHT", left and FD.INSET or -FD.INSET, 0)
        t:SetWidth(half)
    end
    f.pows.health:SetShown(what ~= "" and what ~= "percent")
    f.pows.percent:SetShown(what == "percent" or S.ENDS[what] ~= nil)
end

local function castWords(f, L, half)
    local letters = FD.Letters(L.cast)
    local secs = S.Column("secsIn", letters)
    word(f.spell, letters, "LEFT", L.cast)
    f.spell:SetPoint("LEFT", f.cast, "LEFT", FD.INSET, 0)
    f.spell:SetWidth(math.max(20, half - secs - 2))
    word(f.right, letters, "RIGHT", L.cast)
    f.right:SetPoint("RIGHT", f.cast, "RIGHT", -FD.INSET, 0)
    f.right:SetWidth(secs)
end
-- -> how much of the name's line the level takes
local function level(f, size)
    local q = f.square
    local text = q.text or ""
    if q.look ~= "name" then signs(f) return 0 end              -- (at its picture)
    if text ~= "" and text ~= "skull" then ns.style.Letters(q.level, size) end
    signs(f)
    return text == "" and 0 or (text == "skull" and 11 or Q.Wide(text, size)) + 3
end
function OWN.Words(f)
    local spec, L = f.spec or FD.SPEC, f.lay
    extra("power", OWN.Power, f)
    f.powered = f.powered or ""
    local above, size = L.nameY ~= false, FD.LETTERS
    local up = (L.health - L.text) / 2
    local casting = f.has.casting and (L.inside == 0 or f.has.squeeze == 1) or false         -- (its words when there's all of its room)
    local what, at = FD.Says(f.numbers and f.numbers(f) or spec.numbers, f.state, above, L.power and f.powered == "" and L.powerLeast >= FD.LOW - 0.5)
    local half = L.w - 2 * FD.INSET
    local low = at == "power" and L.power
    local small = low and FD.Letters(L.powerLeast)
    local asked = what
    if not f.state then what = FD.Fitting(what, at, half, size, small) end
    f.what, f.told, f.less = what, nil, ns.barParts.Without(asked, what)
    local amount, percent = f.nums.health, f.nums.percent
    amount:SetShown(what ~= "" and what ~= "percent")
    percent:SetShown(what == "percent" or S.ENDS[what] ~= nil)
    f.share:SetShown(false)
    f.name:SetShown(true)
    f.spell:SetShown(casting); f.right:SetShown(casting)
    percent:SetTextColor(1, 1, 1)
    -- The health's numbers.
    word(amount, small or size, at == "left" and "LEFT" or "RIGHT", low or L.health)
    if at == "left" then amount:SetPoint("LEFT", f.health, "LEFT", FD.INSET, up) else amount:SetPoint("RIGHT", low and f.power or f.health, "RIGHT", -FD.INSET, low and 0 or up) end
    amount:SetWidth(half)
    word(percent, size, "RIGHT", L.health)
    percent:SetPoint("RIGHT", f.health, "RIGHT", -FD.INSET, up)
    percent:SetWidth(half)
    -- The cast's.
    extra("cast", castWords, f, L, half)
    -- The level, then the name in what's left of its line.
    local named = above and 11 or size
    local drawn, lead = extra("signs", level, f, named)
    lead = drawn and lead or 0
    f.taken = f.taken or 0
    local x = L.x + (above and 0 or FD.INSET) + lead
    local room
    if above then room = L.w - lead - f.taken
    else
        -- (In the bar: what its numbers don't take.)
        local number = (what == "" or not S.ENDS[what] and at == "power") and 0 or S.ENDS[what] and S.Column("percent", size) or f.state and math.ceil(size * 2.6) or S.Column(what, size)
        room = half - lead - number - 2
    end
    word(f.name, named, "LEFT", above and FD.NAME or L.text)
    f.name:SetPoint("LEFT", f, "TOPLEFT", x, -((L.nameY or L.healthY) + (above and FD.NAME or L.text) / 2))
    f.name:SetWidth(math.max(16, room))
end

local function placePicture(f, class)
    local L, p = f.lay, f.picture
    Q.PictureSize(p, L.side, f.k)
    p:ClearAllPoints()
    p:SetPoint("TOPLEFT", f, "TOPLEFT", L.pictureX, -L.pictureY)
    return class ~= nil and Q.Ring(p, class, L.right)
end
local function putLevel(f)
    local s, p = f.put, f.picture
    local L, shows = f.lay, p and p.shows or nil
    s.framed, s.now = f.framed or nil, f.now
    -- (What to do with it: where the name has a line of its own, and there's the room.)
    s.todo = L.nameY and L.w >= FD.TODO and f.todo or nil
    s.k = f.k
    s.picture, s.over, s.edge, s.square = shows and L.side, shows and p.over, shows and p.edge, shows and p.square
    if shows then
        -- (Q counts up, the frame down.)
        s.at = s.at or {}
        s.at.x, s.at.y, s.at.mirror = L.pictureX + L.side / 2, -(L.pictureY + L.side / 2), L.right
    else s.at = nil end
    Q.Set(f.square, FD.SIGNS, levelLook(f), false)
    -- (Without the level: nothing else about it changes, the sign of an elite stays.)
    local written = s.level
    if f.spec and f.spec.level == false then s.level = nil end
    local drew = Q.Put(f.square, s)
    s.level = written
    return drew
end
-- Its level, kind, raid mark and picture. -> false: a mark Flow can't draw
function OWN.Signs(f)
    local s, p = f.put, f.picture
    local ok, framed
    if p and p.shows then ok, framed = extra("picture", placePicture, f, s and s.class) end
    if not s then return true end
    f.framed = ok and framed or false
    local put, drew = extra("signs", putLevel, f)
    OWN.Words(f)
    return not put or drew
end

-- f: a drawing made by S.New with { power = true }. Out of a fight or in one.
function FD.Use(f, spec)
    local full = spec and spec.look == "full" or false
    local other = (f.layout ~= false) ~= full
    f.spec, f.layout = spec, full and OWN or false
    f.pic = spec and spec.picture or "none"
    if other then
        f.has.squeeze = nil
        f.cast:SetAlpha(1)
        f.cast:SetShown(S.Casting(f))
        f.dressed, f.placedAt, f.square.sig = false, nil, nil
        if f.power then f.power:Show(); f.power:SetAlpha(1) end
        f.has.powerless = nil
        for _, t in pairs(f.pows or NOTHING) do t:SetShown(false) end
        f.powered, f.lacks = "", nil
        if not full and f.picture then Q.Picture(f.picture, nil) end
        f.framed = false
        f.square:ClearAllPoints()
        f.square:SetPoint("CENTER", f, "TOPLEFT", 0, 0)
    end
end
-- The room of a cast bar inside: what stands on the frame keeps off it.
function FD.Inside(f) return f.layout and f.lay.inside or 0 end
-- How high the cast bar under it reaches, that other things keep clear of it. (A slim one's is over its bars.)
-- (Nor has it a line for combo points: they hang under it, when your class has them there.)
function FD.Under(f)
    if f.layout then return f.lay.room or 0 end
    return f.spec and f.spec.combo and 2 * S.GAP + ns.plateCombo.HEIGHT or 0
end
function FD.Over(f) return not f.layout and f.spec and f.spec.cast and -f.lay.castY or 0 end
