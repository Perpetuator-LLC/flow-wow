-------------------------------------------------------------------------------
-- Flow - PlateSquare.lua
-- What stands beside a nameplate of Flow's, and its unit frames: who it is at the left, what you want of it at the right.
-- (26.53.147 drew all that in a dark square, hence the file's name. "Very blocky and nasty": since 26.53.153 there's no square
-- and nothing black, only the signs. 26.53.161: "so many icons on the left and they are not stacking", so they're split.)
--
-- EACH SIGN HAS A CORNER THAT'S ALWAYS ITS OWN (26.53.253: "we have these northeast, northwest, southeast, southwest locations, and that's where we
-- should be placing all these, both on the nameplates and on the target"), so the eye learns it, and nothing moves because another comes:
--
--       mark                     todo 2/15      a nameplate's: round its picture, and at the other end of the bars what you want of it, the (o) under that
--          ( picture )  ======   (o)            (26.53.286: "move that to the right and just put that below the icon"). Left edges in line, and the (o) has that
--       side         level                      place without a count too, targeted or not. On a name without bars all that is one line: todo, count, (o)
--
--              level  The name   todo 2/15      without a picture: one narrow column beside the bars (26.53.274: "the number is on the same line as the name, and the
--       mark   side   ======     (o)            faction symbol is just below"), the mirror of the one at the right; outward of it the raid mark
--
--       mark         (o)         a unit frame's, which has nothing at its right: the (o) is a corner of the picture too. Mirrored (Q.Spot) with the picture at the
--          ( picture )           right: (o) and level are always next to the bars
--       side         level
--
--   the level      in the game's own difficulty colours; a skull where the game shows one. On a picture in a small round bubble
--   (o)            the same (o) as on the map: it's for the step you're on now, or a later one (smaller)
--   the mark       the raid mark
--   the side       the crest of the Horde or the Alliance, on players
-- A fifth and more stand between the corners, always in the same order: left, top, bottom, right (Q.MIDDLES). An elite's or a rare one's sign, where no
-- dragon is round the picture, is the first of them; without a picture it has the place of the crest, which no mob has. All round a picture are one size (Q.Box).
--
-- At the right of the bars only what to do: its sign (Flow's own plain ones, SignKill and so on) and how many, brighter for your step, and the (o).
-- Only the level's room is always kept. The plate itself never moves, and what comes or goes on one side doesn't shift the other.
--
-- LOOKS of the level: "plain" (a number with a soft shadow close behind it), "soft" (a soft dark patch behind every sign),
-- "name" (it stands before the name, with a picture too; the signs stay here).
-- LOW: where the game keeps something of its own beside the plate and won't let Flow put it aside, all of it stands in one row
-- under the plate instead (PlateOwn.lua).
--
-- YOUR TARGET'S PICTURE, if you chose one, stands right beside the bars: round, in a ring of the level's colour (26.53.164),
-- or in the game's own dragon, gold for an elite, silver for a rare one. Then there's no sign for that, and no ring: the dragon
-- stands where it would be, and the level's number has the colour.
-- THE MOVING ONE IS SQUARE (26.53.202): the game cuts pictures round, never a model ("it seems to force it to be square"; shrunk into
-- the circle until then, it was too small). In the same place and as large, a line round it in the level's colour. No
-- dragon fits a square: the small sign stands in the middle of its left side.
-- THE RING, that line and the bubble's edge are whole pixels of the screen, two at least, three round a large picture (Q.Line; 26.53.213:
-- at 0.8 of a unit they were 1.4 pixels, blurred and uneven). They stand within the picture's size, so nothing beside it makes room for them. Flow
-- cuts the still picture itself, by a round shape of its own (Q.DISCS), and the ring is the same shape under it: the game's own cut is
-- as coarse as its 64 pixels. A client without such cuts, or without the shape, has the game's.
-- A dragon's head is at the upper left: there the raid mark stands beyond it.
--
-- The dragons, the star and the skull are the game's own pictures, as its nameplates have them, each with letters to fall back on.
--
-- HIDDEN VALUES. Levels and kinds are readable everywhere, by the game's own papers; a raid mark's number may be hidden. It's
-- only ever handed on (SetSpriteSheetCell takes one). Whoever calls passes what's hidden of the rest as nil: then it isn't there.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local Q = {}
ns.plateSquare = Q

Q.GOLD, Q.SILVER = { 1.00, 0.82, 0.00 }, { 0.82, 0.86, 0.92 }
-- The game's pictures for the signs, and the letters where a client hasn't one.
Q.PICTURES = {
    dragon = { atlas = "nameplates-icon-elite-gold", word = "+", color = Q.GOLD },
    silver = { atlas = "nameplates-icon-elite-silver", word = "R+", color = Q.SILVER },
    star = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star", word = "R", color = Q.SILVER },
}
-- (A player's side: the small flat crests of the game's own quest log.)
Q.PICTURES.horde = { atlas = "questlog-questtypeicon-horde", word = "H", color = { 0.90, 0.25, 0.20 }, small = true }
Q.PICTURES.alliance = { atlas = "questlog-questtypeicon-alliance", word = "A", color = { 0.35, 0.60, 1.00 }, small = true }
-- One each, as the game's nameplates have them: a rare elite is the elite's dragon in the rare one's silver.
Q.SIGNS = { elite = "dragon", worldboss = "dragon", rare = "star", rareelite = "silver", Horde = "horde", Alliance = "alliance" }
-- The frame round a picture, as the game's target frame has it, and how far it hangs over that frame's corner.
Q.RINGS = {
    elite = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold", x = 0, y = 1 },
    worldboss = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold-Winged", x = 11, y = -4 },
    rare = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", x = 8, y = -7 },
    rareelite = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver-Winged", x = 8, y = -7 },
}
Q.PORTRAIT, Q.PORTRAIT_X, Q.PORTRAIT_Y = 58, 55, 48       -- that frame's picture: how wide, and its middle from the same corner
Q.SKULL = "ui-hud-nameplates-levelindicator-skull"
Q.SKULL_FILE = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
Q.MARK_FILE, Q.MARK_SHEET = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d", "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
-- Flow's own (tools/make-plate-signs.ps1): the raid marks' skull, diamond and star would pass for raid marks here.
local ART = "Interface\\AddOns\\Flow\\Modules\\UI\\Art\\"
Q.SOFT = ART .. "Soft"
Q.TODO = { kill = ART .. "SignKill", item = ART .. "SignLoot", talk = ART .. "SignTalk", use = ART .. "SignUse" }
Q.PICTURED = { drop = "Interface\\GossipFrame\\AvailableQuestIcon" }          -- (as it is, in its own colours: it starts a quest)
Q.ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"       -- (the game's, where a client won't have Flow's)
Q.DISC_FILE, Q.DISCS = ART .. "Disc%d", { 16, 32, 64, 128, 256 }   -- the same round shape, so many pixels wide
Q.FLAT = "Interface\\Buttons\\WHITE8X8"
Q.NOW, Q.LATER = { 1, 1, 1 }, { 0.66, 0.66, 0.68 }        -- for your step, and on your way

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- The game's own steps for a creature's level beside yours, as its nameplates have them. range: how many levels below you
-- one stops giving anything. -> the name of the colour
function Q.Tone(level, mine, range)
    level, mine = tonumber(level), tonumber(mine)
    if not (level and mine) then return "plain" end
    if level <= 0 then return "red" end
    local d = level - mine
    if d < -(tonumber(range) or 8) then return "grey" end
    if d <= -3 then return "green" end
    if d <= 2 then return "yellow" end
    if d <= 4 then return "orange" end
    return "red"
end
-- Each in the game's own colour where it has one by that name, else Flow's copy of it.
Q.COLORS = {
    grey   = { "TRIVIAL_DIFFICULTY_COLOR", 0.50, 0.50, 0.50 },
    green  = { "EASY_DIFFICULTY_COLOR", 0.25, 0.75, 0.25 },
    yellow = { "FAIR_DIFFICULTY_COLOR", 1.00, 0.82, 0.00 },
    orange = { "DIFFICULT_DIFFICULTY_COLOR", 1.00, 0.50, 0.25 },
    red    = { "IMPOSSIBLE_DIFFICULTY_COLOR", 1.00, 0.10, 0.10 },
    plain  = { false, 1.00, 0.82, 0.00 },         -- (not one you fight: the game's gold)
}
function Q.Color(tone, from)
    local c = Q.COLORS[tone] or Q.COLORS.plain
    local own = c[1] and (from or _G)[c[1]]
    if type(own) == "table" and type(own.r) == "number" then return own.r, own.g, own.b end
    return c[2], c[3], c[4]
end

-- How many pixels wide the line round something is that's so many pixels large. least: never under this (nil: a small one, as the
-- level's bubble on a low screen, may have one: two would leave its number no room).
Q.LINE, Q.LINE_SHARE, Q.LINE_FROM = 2, 0.03, 20
function Q.Line(pixels, least)
    return math.max(least or (pixels >= Q.LINE_FROM and Q.LINE or 1), math.floor(pixels * Q.LINE_SHARE + 0.5))
end
-- The shape to draw a circle so many pixels large with: never stretched, nor shrunk to less than half while there's a smaller one.
function Q.Disc(pixels)
    for _, n in ipairs(Q.DISCS) do if pixels <= n + 0.5 then return n end end
    return Q.DISCS[#Q.DISCS]
end
-- v, in units, moved to a whole pixel. k: how many pixels a unit is (nil: as it is).
function Q.Whole(v, k) return k and math.floor(v * k + 0.5) / k or v end

-- What its level and kind say. framed: the frame round its picture says the kind already. -> the level's words (""; "skull":
-- drawn as one), the sign (or nil)
function Q.What(level, class, framed)
    level = tonumber(level)
    local words = not level and "" or level <= 0 and "skull" or tostring(math.floor(level))
    return words, not framed and Q.SIGNS[class] or nil
end
-- A picture w by h in a box, its shape kept. -> width, height
function Q.Fit(w, h, box)
    w, h = tonumber(w) or 0, tonumber(h) or 0
    if w <= 0 or h <= 0 then return box, box end
    local k = box / math.max(w, h)
    return w * k, h * k
end

Q.LEVEL_W, Q.LEVEL_H, Q.MARK, Q.DO, Q.APART = 13, 10, 15, 11, 2      -- at a plate Q.USUAL high (4, 3, 2)
Q.OUT = 3                                          -- how far a unit frame's signs may stand out of its picture over the bars
Q.USUAL = 22
-- A picture's signs, the level's bubble too: one size, a share of the picture's, between these. So three in a row just fill a side of it.
Q.BOX, Q.BOX_LEAST, Q.BOX_MOST, Q.BOX_LETTERS = 0.40, 11, 18, 0.75
function Q.Box(side, k) return Q.Whole(math.max(Q.BOX_LEAST, math.min(Q.BOX_MOST, Q.BOX * side)), k) end
-- (26.53.268) HOW MUCH OF A SIGN COVERS THE PICTURE: this share of it, at every corner and every size; the rest hangs outside ("a little more, off of the profile image"). The one
-- number to change for more or less.
Q.COVER = 0.30
-- A nameplate's raid mark is larger than the other signs, at most as large as the game's own there (22): what the game shows from afar doesn't shrink when you walk up.
Q.MARK_MORE, Q.MARK_MOST = 1.35, 22
-- Pure: what share of a round sign (its radius r) lies on a round picture (R), their middles d apart.
function Q.Share(d, R, r)
    if d >= R + r then return 0 elseif d <= R - r then return 1 end
    local a, b = math.acos((d * d + r * r - R * R) / (2 * d * r)), math.acos((d * d + R * R - r * r) / (2 * d * R))
    return (r * r * (a - math.sin(2 * a) / 2) + R * R * (b - math.sin(2 * b) / 2)) / (math.pi * r * r)
end
-- Pure: where a sign stands for that share. -> how far right (and up) of the picture's middle at a corner, and how far out between two corners
function Q.Away(side, size, square)
    local R, r = side / 2, size / 2
    local corner, middle
    if square then corner, middle = R - size * (math.sqrt(Q.COVER) - 0.5), R - size * (Q.COVER - 0.5)
    else
        local near, far = math.max(0, R - r), R + r
        for _ = 1, 16 do
            local d = (near + far) / 2
            if Q.Share(d, R, r) > Q.COVER then near = d else far = d end
        end
        corner, middle = near / math.sqrt(2), near
    end
    -- (One between two corners is clear of both.)
    return corner, math.max(middle, size > corner and corner + math.sqrt(size * size - corner * corner) or 0)
end
-- Where each stands round a picture: right and up are 1. Then the places between, in the order they're taken.
Q.CORNERS = { now = { 1, 1 }, mark = { -1, 1 }, side = { -1, -1 }, level = { 1, -1 } }
Q.MIDDLES = { { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 0 } }
-- Pure, for nameplates and unit frames. what: one of Q.CORNERS' keys, or the number of a middle; side: the picture's size; size: the sign's; mirror: the
-- picture stands at the right of the bars; past: how far a dragon reaches past it (its head is where the mark is); square: the picture is; most: how far it may
-- stand out at the side of the bars (nil: as far as it likes). -> x, y from the picture's middle
function Q.Spot(what, side, size, mirror, past, square, most)
    local c = Q.CORNERS[what] or Q.MIDDLES[what]
    local corner, middle = Q.Away(side, size, square)
    local far = Q.CORNERS[what] and corner or middle
    local x = c[1] * far
    if most and x > 0 then x = math.min(x, side / 2 + most - size / 2) end
    if what == "mark" and (past or 0) > 0 then x = -(side / 2 + past + size / 2 - 1) end
    return mirror and -x or x, c[2] * far
end
-- Where each stands. has: { sign, mark, todo, count (how wide its words are), now, picture (how large one is; nil: none), over (how
-- far its dragon reaches past it), crowned (it's in a dragon), square (the picture is), small (its sign is a crest: a player's side), clear (how far past the bars somebody else's icon reaches at the left: Flow's own stand beyond it), at ({ x, y, mirror }: the picture stands there, a unit frame's), k (pixels in a unit: then picture and bubble stand on whole ones), line (the middle of the row at the right; nil: its top is the plate's), tall (how high the bars are), middle (the
-- middle of the name's line over their foot), letters, number (the level's letters, and how wide it is) }; high: the plate, from
-- the top of the name to the foot of the last bar; named: the level stands in the name; low: one row under the plate.
-- -> out: [what] = { x, y (the middle, from the foot of the bars at the plate's side: todo, count and (out.beyond) the (o) at its right side, the
-- rest at its left; low: from the row's left end), size } or false; out.out: how far the signs stand over and under the picture; out.bubble: how large the level's is, or false; out.unit: one of
-- Q.USUAL's units; out.room: what's always kept at the left; out.wide, out.far: how far it reaches at the left and the right
local function put(out, what, x, y, size)
    local p = out["_" .. what] or {}
    out["_" .. what] = p
    p.x, p.y, p.size = x, y, size
    out[what] = p
end
local LEFT = { "level", "sign", "picture", "mark" }
function Q.Plan(has, high, named, low, out)
    out = out or {}
    local u = math.max(0.9, math.min(1.3, high / Q.USUAL))
    local lw, lh, gap = Q.LEVEL_W * u, Q.LEVEL_H * u, Q.APART
    out.unit, out.level, out.sign, out.mark, out.todo, out.count, out.now = u, false, false, false, false, false, false
    out.picture, out.bubble, out.far, out.beyond = false, false, 0, false
    local count = has.todo and has.count and has.count > 0 and has.count or 0
    local side, over, k = has.picture or nil, has.over or 0, has.k or nil
    local ring = math.max(over, Q.OUT)                 -- (how far a dragon reaches)
    -- (big: its raid mark is larger than the rest.)
    local function larger(size) return has.big and Q.Whole(math.max(size, math.min(Q.MARK_MOST, Q.MARK_MORE * size)), k) or size end
    -- How far its signs stand out of the picture.
    local past = 0
    if side then
        local size = Q.Box(side, k)
        past = math.max(0, Q.Away(side, size, has.square) + size / 2 - side / 2)
        out.out = past
        if has.mark then size = larger(size); out.out = math.max(past, Q.Away(side, size, has.square) + size / 2 - side / 2) end
    else out.out = 0 end
    -- A picture with its middle there, and its signs round it.
    local function picture(px, py, mirror)
        local size = Q.Box(side, k)
        local function round(what, corner, letters)
            local size = what == "mark" and larger(size) or size
            local x, y = Q.Spot(corner, side, size, mirror, has.crowned and ring, has.square, has.at and Q.OUT or nil)
            if what == "level" then x, y = Q.Whole(px + x - size / 2, k) + size / 2 - px, Q.Whole(py + y - size / 2, k) + size / 2 - py end
            put(out, what, px + x, py + y, letters or size)
        end
        put(out, "picture", px, py, side)
        if not named then round("level", "level", Q.BOX_LETTERS * size); out.bubble = size end
        if has.now and has.at then round("now", "now") end             -- (a unit frame's)
        if has.mark then round("mark", "mark") end
        if has.sign then round("sign", has.small and "side" or 1) end
    end
    local function row(x, what, size, wide)
        put(out, what, x + (wide or size) / 2, 0, size)
        return x + (wide or size) + gap
    end
    if low then
        local x = 0
        if side then
            -- (Nothing left of the row's beginning: a larger mark, one clear of a dragon's head, an elite's sign between the corners.)
            if has.mark then over = has.crowned and ring + larger(Q.Box(side, k)) - 1 or math.max(over, out.out) end
            if has.sign and not has.small then over = math.max(over, select(2, Q.Away(side, Q.Box(side, k), has.square)) + Q.Box(side, k) / 2 - side / 2) end
            over = math.max(over, past)
            local px = Q.Whole(over, k) + side / 2
            picture(px, Q.Whole((Q.DO - side) / 2 - side / 2, k) + side / 2)        -- (its top in line with the row's, the rest under it)
            x = px + side / 2 + past + gap
        else
            if not named then x = row(x, "level", lh, lw) end
            if has.sign then x = row(x, "sign", lw) end
            if has.mark then x = row(x, "mark", larger(lw)) end
        end
        if has.now then x = row(x, "now", Q.DO * u) end
        if has.todo then x = row(x, "todo", Q.DO * u) end
        if count > 0 then row(x, "count", count) end
        out.room, out.wide = 0, 0
        return out
    end
    out.room = named and 0 or lw
    local flat = not side and high < 1.6 * lw          -- (the height of a name only)
    if has.tall then flat = has.tall <= 0 end          -- (said: there are no bars)
    local x = out.room
    if side then
        local a = has.at
        if a then picture(a.x, a.y, a.mirror)
        else picture(Q.Whole(-(past + side) - 0.49 / (k or 1e9), k) + side / 2, side / 2) end
        x = past + side + math.max(over, past)
    else
        local size = lw
        local m = larger(size)
        if flat and high < 1.6 * size then
            -- One row where there's the height of a name only. (A larger mark grows outwards.)
            local first = named and 0 or lw + gap
            if not named then put(out, "level", -lw / 2, high / 2, lh) end
            if has.sign then put(out, "sign", -first - size / 2, high / 2, size) end
            if has.mark then put(out, "mark", -first - (has.sign and size + gap or 0) - m / 2, high / 2, m) end
        else
            -- (26.53.274) One narrow column beside the bars: the level on the name's line, up against the bars' start, and right under it one sign, as high as the
            -- bars allow: an elite's or a rare one's, or a player's side. Outward of it the raid mark, whether there's a sign or not.
            local tall, line = has.tall or 0.6 * high, has.middle or 0.8 * high
            local box = Q.Whole(math.max(Q.BOX_LEAST, math.min(Q.BOX_MOST, tall)), k)
            local col = math.max(lw, box) + gap
            if not named then put(out, "level", -(has.number or lw) / 2, line, has.letters or lh) end
            if has.sign then put(out, "sign", -box / 2, Q.Whole(tall - box, k) + box / 2, box) end
            if has.mark then put(out, "mark", -col - m / 2, high / 2, m) end
        end
    end
    for _, what in ipairs({ "now", "sign", "mark" }) do                -- (the (o): a unit frame's)
        local p = out[what]
        if p then x = math.max(x, p.size / 2 - p.x) end
    end
    local clear = has.clear or 0
    if clear > 0 then
        for _, what in ipairs(LEFT) do if out[what] then out[what].x = out[what].x - clear end end
        x = x + clear
    end
    out.wide = x
    -- At the right: one line, the sign always first, so that it never moves for what comes behind it. The (o) right under it, no higher than the bars' top, as the
    -- sign at the left; behind it all where there are no bars.
    local size = Q.DO * u
    local y, far = has.line or high - size / 2, 0
    if has.todo then put(out, "todo", size / 2, y, size); far = size end
    if count > 0 then
        far = far + (far > 0 and 1 or 0)
        put(out, "count", far + count / 2, y, count)
        far = far + count
    end
    if has.now and not has.at then
        out.beyond = true
        if flat then
            put(out, "now", far + (far > 0 and gap or 0) + size / 2, y, size)
            far = out.now.x + size / 2
        else
            put(out, "now", size / 2, math.min(y - size - 1, (has.tall or 0.6 * high) - size / 2), size)
            far = math.max(far, size)
        end
    end
    out.far = far
    return out
end

-----
--------------------------------------------------------------------------
-- The game's calls, each through one of Flow's own (the self-tests stand in for these, never for the game's: taint)
-------------------------------------------------------------------------------
function Q.Hidden(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
-- How many levels below you one is grey. Asked again when your level changes.
local rangeAt, rangeNow
function Q.Range(mine)
    if rangeNow and rangeAt == mine then return rangeNow end
    local ok, v = false, nil
    if C_QuestLog and C_QuestLog.GetTrivialRange then ok, v = pcall(C_QuestLog.GetTrivialRange) end
    v = ok and tonumber(A.Safe(v)) or nil
    rangeAt, rangeNow = mine, v or 8
    return rangeNow
end
-- -> the picture's width and height, its file and where in it (left, right, top, bottom), or nil: this client hasn't got it
function Q.Info(atlas)
    local T = _G.C_Texture
    if not (T and T.GetAtlasInfo) then return nil end
    local ok, i = pcall(T.GetAtlasInfo, atlas)
    if not ok or type(i) ~= "table" then return nil end
    return i.width, i.height, i.file, i.leftTexCoord, i.rightTexCoord, i.topTexCoord, i.bottomTexCoord
end
local sizes = {}
local function info(atlas)
    local s = sizes[atlas]
    if s == nil then
        s = { Q.Info(atlas) }
        if not s[1] then s = false end
        sizes[atlas] = s
    end
    return s
end
function Q.Cell(tex, index) tex:SetSpriteSheetCell(index, 4, 4, 64, 64) end      -- (index may be hidden: this call takes one)
Q.refused = nil         -- why the game wouldn't draw a mark whose number it hides (nil: it did, or never had to)

-- How wide words are, measured away from any nameplate (the game won't have those measured), each once. size: the letters'.
local ruler
local measured, kept = {}, 0
function Q.Wide(text, size)
    local key = size .. text
    local w = measured[key]
    if w then return w end
    if not ruler then
        local f = CreateFrame("Frame", nil, UIParent)
        f:Hide()
        ruler = f:CreateFontString(nil, "OVERLAY")
    end
    ns.style.Letters(ruler, size)
    ruler:SetText(text)
    w = math.ceil(tonumber(A.Safe(ruler:GetStringWidth())) or size * 0.6 * #text)
    if kept >= 400 then wipe(measured); kept = 0 end          -- (names and counts come and go)
    measured[key], kept = w, kept + 1
    return w
end
function Q.Forget() wipe(sizes); wipe(measured); kept = 0 end      -- (tests)

-------------------------------------------------------------------------------
-- Drawing it
-------------------------------------------------------------------------------
Q.SHADE, Q.PATCH = 0.75, 0.9               -- how dark the shadow behind a plain number is, and a soft patch, in the middle
Q.RIM, Q.GROUND = { 0.56, 0.50, 0.38 }, { 0.06, 0.06, 0.08 }       -- the bubble's edge, and its ground
local function texture(q, layer, sub, file)
    local t = q:CreateTexture(nil, layer, nil, sub)
    if file then t:SetTexture(file) end
    t:Hide()
    return t
end
-- The round shape for a circle so many pixels large, on a texture or a mask. (nil: as Flow's units are on most screens.)
local GONE = {}                                -- (shapes this client wouldn't have: the game's instead)
local function round(t, pixels)
    local n = Q.Disc(pixels or 32)
    if t.disc == n then return end
    t.disc = n
    if t.SetSnapToPixelGrid and not t.loose then               -- (else ring and picture are each moved to a pixel of their own as the plate moves)
        t.loose = { t:IsSnappingToPixelGrid(), t:GetTexelSnappingBias() }
        t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0)
    end
    local file, edge = Q.DISC_FILE:format(n), "CLAMPTOBLACKADDITIVE"
    if GONE[n] or t:SetTexture(file, edge, edge) == false then
        GONE[n] = true
        t:SetTexture(Q.ROUND, edge, edge)
    end
end
-- Straight edges again, each on a pixel as the bars' are.
local function straight(t)
    if t.loose then t:SetSnapToPixelGrid(t.loose[1]); t:SetTexelSnappingBias(t.loose[2]) end
    t.disc, t.loose = nil, nil
    t:SetTexture(Q.FLAT)
end
local function words(q)
    local t = q:CreateFontString(nil, "OVERLAY")
    ns.style.Letters(t, 10)
    t:SetWordWrap(false)
    return t
end
function Q.New(parent)
    local q = CreateFrame("Frame", nil, parent)
    q:SetSize(1, 1)
    q.behind = {}                                   -- the soft patches: behind the level, the sign, ...
    q.top = CreateFrame("Frame", nil, q)            -- (the level, its bubble and the sign: over a picture, a moving one too, which is a frame)
    q.top:SetAllPoints(q)
    q.top:SetFrameLevel(q:GetFrameLevel() + 6)
    q.level, q.skull = words(q.top), texture(q.top, "ARTWORK", 2)
    q.rim, q.disc = texture(q.top, "BACKGROUND", 0), texture(q.top, "BACKGROUND", 1)
    q.rim:SetVertexColor(Q.RIM[1], Q.RIM[2], Q.RIM[3], 1); q.disc:SetVertexColor(Q.GROUND[1], Q.GROUND[2], Q.GROUND[3], 1)
    q.right = CreateFrame("Frame", nil, q)          -- (what the signs at the right hang on: whoever draws the plate puts it there)
    q.right:SetSize(1, 1)
    q.right:SetPoint("CENTER", q, "CENTER")
    q.sign = { pic = texture(q.top, "ARTWORK", 2), word = words(q.top) }
    q.marked = CreateFrame("Frame", nil, q.top)     -- (a frame of its own, for Q.Solid)
    q.marked:SetAllPoints(q.top)
    q.mark = texture(q.marked, "ARTWORK", 0)        -- (over a picture too)
    q.cell = texture(q.marked, "ARTWORK", 0)           -- (a mark whose number is hidden is cut out of the sheet, and that picture stays cut)
    q.todo, q.count = texture(q.right, "ARTWORK", 2), words(q.right)
    q.now = {}                                      -- (the (o))
    q.high, q.look, q.low, q.plan, q.has = Q.USUAL, "plain", false, {}, {}
    q.room, q.wide, q.far, q.line, q.tall, q.middle, q.letters = Q.LEVEL_W, Q.LEVEL_W, 0, false, false, false, false
    return q
end
-- (26.53.268) The raid mark as strong as ever while what it stands on is faded: "if I don't have them selected, so it's faded, the raid icon should stay solid". It's
-- hidden with the rest all the same.
function Q.Solid(q, on) if q.marked.SetIgnoreParentAlpha then q.marked:SetIgnoreParentAlpha(on and true or false) end end
Q.AT_RIGHT = { todo = true, count = true }
local function from(q, what) return (Q.AT_RIGHT[what] or what == "now" and q.plan.beyond) and q.right or q end
local function at(q, region, p)
    region:ClearAllPoints()
    region:SetPoint("CENTER", q, "CENTER", p.x, p.y)
end
-- The soft patch behind one of them. (nil size: none)
local function behind(q, what, p, w, h, dark)
    local t = q.behind[what]
    if not w then if t then t:Hide() end return end
    if not t then
        t = texture(from(q, what), "BACKGROUND", 0, Q.SOFT)
        q.behind[what] = t
    end
    t:SetVertexColor(0, 0, 0, dark)
    t:SetSize(w, h)
    at(from(q, what), t, p)
    t:Show()
end

-- How large the sign is that it has now.
function Q.SignSize(q, size)
    local d = q.key and Q.PICTURES[q.key]
    local have = d and info(d.atlas)
    if have then q.sign.pic:SetSize(Q.Fit(have[1], have[2], size))
    elseif d then ns.style.Letters(q.sign.word, math.max(6, math.floor(size * 0.8 + 0.5))) end
end
local function sign(q, key, p)
    local s = q.sign
    local d = key and Q.PICTURES[key]
    local have = d and info(d.atlas)
    s.pic:SetShown(have and true or false)
    s.word:SetText(d and not have and d.word or "")
    if not d then return end
    if have then
        s.pic:SetAtlas(d.atlas)
        at(q, s.pic, p)
    else
        s.word:SetTextColor(d.color[1], d.color[2], d.color[3])
        at(q, s.word, p)
    end
    Q.SignSize(q, p.size)
end
-- The raid mark. -> true, or false: the game won't draw one whose number it hides
local function mark(q, index, p)
    local hidden = Q.Hidden(index)
    local t, other = q.mark, q.cell
    if hidden then t, other = other, t end
    other:Hide()
    t:SetSize(p.size, p.size)
    at(q, t, p)
    if not hidden then
        t:SetTexture(Q.MARK_FILE:format(index))
        t:Show()
        return true
    end
    t:SetTexture(Q.MARK_SHEET)
    local ok, err = pcall(Q.Cell, t, index)
    if not ok then Q.refused = tostring(err) end
    t:SetShown(ok)
    return ok
end
-- Flow's (o), as on the map: a ring, a dark gap, a dot, with a dark edge.
local DOT = { { "edge", 1.16, 0 }, { "ring", 1, 1 }, { "hole", 0.72, 2 }, { "dot", 0.42, 3 } }
-- soon: for a later step, smaller and fainter. k: how many pixels a unit is. on: what it's drawn on; from: what p is from.
local function dot(d, on, from, p, color, soon, k)
    if not p then for _, t in pairs(d) do t:Hide() end return end
    for _, part in ipairs(DOT) do
        local key = part[1]
        local t = d[key]
        if not t then
            t = texture(on, "ARTWORK", part[3])
            if key == "edge" then t:SetVertexColor(0, 0, 0, 0.9) elseif key == "hole" then t:SetVertexColor(0.05, 0.05, 0.08, 1) end
            d[key] = t
        end
        if key == "ring" or key == "dot" then t:SetVertexColor(color[1], color[2], color[3], soon and 0.6 or 1) end
        local size = p.size * part[2] * (soon and 0.75 or 1)
        round(t, k and size * k)
        t:SetSize(size, size)
        at(from, t, p)
        t:Show()
    end
end

-- The (o) somewhere else (a unit frame without a picture, Frames/Draw.lua): its middle from `on`'s upper left corner.
function Q.NowAt(q, on, x, y)
    for _, t in pairs(q.now) do t:ClearAllPoints(); t:SetPoint("CENTER", on, "TOPLEFT", x, y) end
end

-- The level's number or skull, `size` high: here, or in the name's line (PlateSlim.lua puts it there).
local function level(q, text, tone, size)
    if text == "skull" then
        local have = info(Q.SKULL)
        if have then q.skull:SetAtlas(Q.SKULL) else q.skull:SetTexture(Q.SKULL_FILE) end
        q.skull:SetSize(Q.Fit(have and have[1], have and have[2], size * 1.1))
        q.skull:Show()
        q.level:SetText("")
        return
    end
    q.skull:Hide()
    if text ~= "" then
        ns.style.Letters(q.level, math.floor(size + 0.5))
        q.level:SetTextColor(Q.Color(tone))
    end
    q.level:SetText(text)
end

-- The level's bubble, its middle at p. (nil size: none) k: how many pixels a unit is.
local function bubble(q, p, size, k)
    q.rim:SetShown(size and true or false); q.disc:SetShown(size and true or false)
    if not size then return end
    k = k or 1
    local pixels = math.floor(size * k + 0.5)
    local within = size - 2 * Q.Line(pixels) / k
    round(q.rim, pixels); round(q.disc, pixels)           -- (one shape for both, so that the edge is as wide all the way round)
    q.rim:SetSize(size, size); q.disc:SetSize(within, within)
    at(q, q.rim, p); at(q, q.disc, p)
end

-- s: { level, mine (your level), class, friend (not one you fight), range (nil: asked), mark (1 to 8, may be hidden; nil:
-- none), todo ({ kind, label, icon }: what to do with it, or nil), now ("route" or "follow": for your step; "next": one of the steps after it, smaller and fainter), framed (its picture's
-- frame says its kind), picture (how large its picture is, nil: none shows; whoever draws it puts it at q.plan.picture), over (how
-- far that frame reaches past it), at ({ x, y, mirror }: a picture that stands elsewhere), k (how many pixels a unit is; nil: 1), square (it's a square one), big (its raid mark is larger than the rest: a nameplate's), clear (as Q.Plan has it), edge (that ring or line, p.edge: it takes the level's colour) }.
-- -> false when the mark can't be drawn by Flow.
function Q.Put(q, s)
    local hidden = Q.Hidden(s.mark)
    local index = not hidden and s.mark or nil
    local text, key = Q.What(s.level, s.class, s.framed)
    local tone = (s.friend or not s.level) and "plain" or Q.Tone(s.level, s.mine, s.range or Q.Range(s.mine))
    if s.edge then s.edge:SetVertexColor(Q.Color(tone)) end         -- (also when nothing else changed: the picture may be new)
    local todo, named = s.todo, q.look == "name"
    local sig = table.concat({ text, key or "-", tone, tostring(index), todo and todo.kind or "-", todo and todo.label or "-", todo and tostring(todo.icon) or "-",
        s.now or "-", s.k or "-", q.high, q.look, q.low and "low" or "-", q.line or "-", q.tall or "-", q.middle or "-", q.letters or "-", s.picture or "-", s.picture and s.over or "-", s.framed and "framed" or "-", s.square and "square" or "-", s.big and "big" or "-", s.clear or "-", s.at and s.at.x or "-", s.at and s.at.y or "-" }, "|")
    if not hidden and q.sig == sig then return true end
    q.sig = not hidden and sig or nil
    q.text, q.tone, q.class, q.key, q.index = text, tone, s.class, key, index

    local has, P = q.has, q.plan
    local label = todo and todo.label or ""
    local unit = math.max(0.9, math.min(1.3, q.high / Q.USUAL))
    local letters = math.floor(9 * unit + 0.5)
    has.sign, has.mark, has.todo, has.now = key ~= nil, hidden or index ~= nil, todo and true or false, s.now and true or false
    has.count = label ~= "" and Q.Wide(label, letters) or 0
    has.picture, has.over, has.line, has.crowned, has.square, has.k = s.picture or nil, s.over, q.line or nil, s.framed and true or false, s.square or false, s.k
    has.big = s.big or nil
    has.tall, has.middle, has.letters = q.tall or nil, q.middle or nil, q.letters or nil
    has.number = q.letters and text ~= "" and (text == "skull" and 11 or Q.Wide(text, q.letters)) or nil
    has.small, has.clear, has.at = key and Q.PICTURES[key].small or false, s.clear, s.at or nil
    Q.Plan(has, q.high, named, q.low, P)
    q.room, q.wide, q.far = P.room, P.wide, P.far

    level(q, text, tone, named and 9 or P.level.size)
    if P.level then
        at(q, q.level, P.level); at(q, q.skull, P.level)
    end
    bubble(q, P.level, text ~= "" and P.bubble or nil, s.k)
    sign(q, key, P.sign)
    local drew = true
    if has.mark then drew = mark(q, s.mark, P.mark) else q.mark:Hide(); q.cell:Hide() end
    q.todo:SetShown(has.todo)
    q.count:SetText(label)
    if todo then
        local c = s.now and s.now ~= "next" and Q.NOW or Q.LATER
        local own = Q.TODO[todo.kind]
        -- (A profession's own icon, or the "!" of a quest it starts, in their own colours.)
        q.todo:SetTexture(own or Q.PICTURED[todo.kind] or todo.icon or Q.TODO.item)
        if own or not todo.trim then q.todo:SetTexCoord(0, 1, 0, 1) else q.todo:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        if own then q.todo:SetVertexColor(c[1], c[2], c[3]) else q.todo:SetVertexColor(1, 1, 1) end
        q.todo:SetSize(P.todo.size, P.todo.size)
        at(q.right, q.todo, P.todo)
        if P.count then
            ns.style.Letters(q.count, letters)
            q.count:SetTextColor(c[1], c[2], c[3])
            at(q.right, q.count, P.count)
        end
    end
    dot(q.now, q.top, from(q, "now"), P.now, ns.theme and (s.now == "follow" and ns.theme.waypoint or ns.theme.route) or Q.GOLD, s.now == "next", s.k)

    local soft = q.look == "soft"
    local there = P.level and text ~= "" and P.level
    if there and P.bubble then behind(q, "level")                -- (the bubble is dark enough)
    elseif there then
        -- (Past the number by 2 on every side, as round as it's high for the patch; the shadow is close to it.)
        local w, h = Q.LEVEL_W * P.unit, 0.8 * there.size
        if soft then behind(q, "level", there, w + 6, w + 6, Q.PATCH) else behind(q, "level", there, w + 5, h + 6, Q.SHADE) end
    else behind(q, "level") end
    for _, what in ipairs({ "sign", "mark", "todo", "now" }) do
        local p = soft and not P.picture and P[what]
        if p then behind(q, what, p, p.size * 1.35, p.size * 1.35, Q.PATCH) else behind(q, what) end
    end
    if soft and P.count then behind(q, "count", P.count, P.count.size + 8, 15 * P.unit, Q.PATCH) else behind(q, "count") end
    return drew
end
-- high: the plate's whole height; look: the level's; low: in a row under it; line: how high over the bars' foot the middle of the
-- signs at the right is (nil: as high as they can). -> true: what's in it has to be put again
function Q.Set(q, high, look, low, line)
    low, line = low and true or false, line or false
    if q.high == high and q.look == look and q.low == low and q.line == line then return false end
    q.high, q.look, q.low, q.line, q.sig = high, look, low, line, nil
    return true
end
-- What the columns beside the bars go by (Q.Plan has the words). -> true: again
function Q.Beside(q, tall, middle, letters)
    if q.tall == tall and q.middle == middle and q.letters == letters then return false end
    q.tall, q.middle, q.letters, q.sig = tall, middle, letters, nil
    return true
end

-------------------------------------------------------------------------------
-- A picture of somebody
-------------------------------------------------------------------------------
Q.KINDS = {
    { key = "none", label = "None", tip = "No picture." },
    { key = "still", label = "Still", tip = "Your target's picture at the left, round, its level in a small bubble at the corner. The ring round it has the level's colour: how hard it is for you, from grey and green (easy) over yellow to orange and red. An elite stands in the game's gold dragon instead, a rare one in the silver. At its upper left corner its raid mark." },
    { key = "moving", label = "Moving", tip = "Your target itself, moving, in a square: the game can't cut it round. The line round it has the level's colour, and an elite or a rare one has its small sign at the left. In dungeons the game may keep that from add-ons: then a still one stands in the same square." },
}
-- The game cuts it round, unless it's told not to (square: it is one, or Flow cuts it); a client that doesn't know that gives a round one in the square.
function Q.Portrait(tex, unit, square) SetPortraitTexture(tex, unit, square or false) end
function Q.Seen(unit) return ns.rotation.Yes(UnitIsVisible(unit), true) end
-- As close as the game's own portrait, then a step back: that camera stands so near that a big head fills it ("only its beard").
Q.BACK = 1.5

function Q.Model(m, unit)
    local ok = m:SetUnit(unit)
    m:SetPortraitZoom(1)
    if m.SetCamDistanceScale then m:SetCamDistanceScale(Q.BACK) end
    return A.Safe(ok) ~= false
end
function Q.NewStats() return { still = 0, moving = 0, instead = 0, ms = 0, most = 0 } end
Q.stats = Q.NewStats()

function Q.NewPicture(parent)
    local p = CreateFrame("Frame", nil, parent)
    p.over = 0
    p.still = p:CreateTexture(nil, "BORDER")
    p.edge = texture(p, "BACKGROUND", 0)                        -- (the ring round one without a dragon, or a square one's line; Q.Put gives it its colour)
    p.edge:SetAllPoints(p)
    p.edge:SetVertexColor(Q.RIM[1], Q.RIM[2], Q.RIM[3], 1)
    p.ground = texture(p, "BACKGROUND", 1, Q.FLAT)              -- (what a square one stands on: all but the line)
    p.ground:SetVertexColor(Q.GROUND[1], Q.GROUND[2], Q.GROUND[3], 1)
    p.front = CreateFrame("Frame", nil, p)                      -- (the dragon: over a model, which is a frame)
    p.front:SetAllPoints(p)
    p.front:SetFrameLevel(p:GetFrameLevel() + 3)
    p.ring = texture(p.front, "ARTWORK", 1)
    Q.PictureSize(p, 20, 1)
    Q.Shape(p, false)
    p:Hide()
    return p
end
-- Flow's own round cut of the still picture, made once. -> it, or false: this client has none
local function cut(p)
    if p.cut ~= nil then return p.cut end
    p.cut = false
    if p.CreateMaskTexture and p.still.AddMaskTexture and p.still.RemoveMaskTexture then
        local ok, m = pcall(p.CreateMaskTexture, p)
        if ok and m then m:SetAllPoints(p.still); p.cut = m end
    end
    return p.cut
end
-- How much of its place the picture fills: all of it in a dragon, else what its ring or line leaves.
local function fill(p, whole)
    local to = whole and p or p.ground
    if p.fills == to then return end
    p.fills = to
    p.still:ClearAllPoints()
    p.still:SetAllPoints(to)
end
-- Round or square. Its ring or line is within its size, so the whole is flush with the bars beside it.
function Q.Shape(p, square)
    if p.square == square then return end
    p.square = square
    local m = cut(p)
    if square then
        straight(p.edge)
        fill(p)
    else round(p.edge, p.pixels) end
    if m then
        if square then p.still:RemoveMaskTexture(m) else round(m, p.pixels); p.still:AddMaskTexture(m) end
    end
    p.ground:SetShown(square)
end
-- The moving one: only when it's asked for, and one frame for each place.
local function moving(p, unit)
    if not p.model then
        p.model = CreateFrame("PlayerModel", nil, p)
        p.model:SetAllPoints(p.ground)
        p.model:SetFrameLevel(p:GetFrameLevel() + 1)
    end
    p.model:Show()
    return Q.Model(p.model, unit)
end
-- The dragon round it, or the ring. The game's looks out to the right; this one stands at the left, so it's turned round.
-- right: the picture stands at the right (a unit frame), where the game's own looks out.
-- A square one has its line, never a dragon. p.over: how far the dragon reaches past the picture. -> does it say what kind it is?
function Q.Ring(p, class, right)
    local d = p.shows and not p.square and Q.RINGS[class] or nil
    local have = d and info(d.atlas)
    p.ring:SetShown(have and true or false)
    p.edge:SetShown(p.shows and not have and true or false)
    fill(p, have and true or false)
    p.over = 0
    if not have then return false end
    local k = p.side / Q.PORTRAIT
    local x, y = (Q.PORTRAIT_X + d.x) * k, (Q.PORTRAIT_Y + d.y) * k
    p.ring:SetSize(have[1] * k, have[2] * k)
    p.ring:ClearAllPoints()
    if have[3] and have[4] and have[7] then
        p.ring:SetTexture(have[3])
        if right then
            p.ring:SetTexCoord(have[4], have[5], have[6], have[7])
            p.ring:SetPoint("TOPRIGHT", p, "CENTER", x, y)
        else
            p.ring:SetTexCoord(have[5], have[4], have[6], have[7])
            p.ring:SetPoint("TOPLEFT", p, "CENTER", -x, y)
        end
        p.over = math.max(0, x - p.side / 2)
    else
        p.ring:SetAtlas(d.atlas)
        p.ring:SetPoint("TOPRIGHT", p, "CENTER", x, y)
        p.over = math.max(0, have[1] * k - x - p.side / 2)
    end
    return true
end
-- side: in units; k: how many pixels a unit is. Its ring is measured anew with either.
function Q.PictureSize(p, side, k)
    if p.side == side and p.k == k then return end
    p.side, p.k, p.pixels = side, k, math.floor(side * k + 0.5)
    local line = Q.Line(p.pixels, Q.LINE) / k
    p.line = line
    p:SetSize(side, side)
    p.ground:ClearAllPoints()
    p.ground:SetPoint("TOPLEFT", p, "TOPLEFT", line, -line)
    p.ground:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -line, line)
    if p.square == false then
        round(p.edge, p.pixels)
        if p.cut then round(p.cut, p.pixels) end
    end
end
-- kind: one of Q.KINDS' keys; unit: nil puts it away. -> what shows: "still", "moving" or nil
function Q.Picture(p, kind, unit)
    if not unit or kind == nil or kind == "none" then
        if p.model then p.model:Hide(); p.model:ClearModel() end
        p.shows = nil
        p:Hide()
        return nil
    end
    local st = Q.stats
    -- (The shape goes by your choice, not by what the game gives: where it won't give the model, in dungeons or for one too far away,
    -- a still one stands in the same square. Else the frame would jump between a circle with a dragon and a square as you change targets.)
    Q.Shape(p, kind == "moving")
    p:Show()
    local shows = "still"
    if kind == "moving" and Q.Seen(unit) then
        local t = debugprofilestop and debugprofilestop() or 0
        local ok, drawn = pcall(moving, p, unit)
        t = (debugprofilestop and debugprofilestop() or 0) - t
        st.ms, st.most = st.ms + t, math.max(st.most, t)
        if ok and drawn then shows = "moving"; st.moving = st.moving + 1
        else
            st.instead = st.instead + 1
            if not ok then st.why = tostring(drawn) end
        end
    end
    if shows == "still" then
        if p.model then p.model:Hide(); p.model:ClearModel() end
        st.still = st.still + 1
        local ok, err = pcall(Q.Portrait, p.still, unit, p.square or p.cut and true or false)
        if not ok then
            st.noStill = tostring(err)
            p.shows = nil
            p:Hide()
            return nil
        end
    end
    p.still:SetShown(shows == "still")
    p.shows = shows
    return shows
end

function Q.Lines()
    local st, missing = Q.stats, {}
    for _, key in ipairs({ "dragon", "silver", "star", "horde", "alliance" }) do if not info(Q.PICTURES[key].atlas) then missing[#missing + 1] = key end end
    if not info(Q.SKULL) then missing[#missing + 1] = "skull" end
    for _, key in ipairs({ "elite", "worldboss", "rare" }) do if not info(Q.RINGS[key].atlas) then missing[#missing + 1] = "the frame for " .. key end end
    return {
        "  the signs: pictures this client hasn't got: " .. (#missing > 0 and table.concat(missing, ", ") or "none")
            .. (Q.refused and ("; a hidden raid mark was refused: " .. Q.refused) or ""),
        string.format("  your target's picture: still %d, moving %d (%.1f ms in all to start, %.1f the longest), still instead of moving %d%s%s", st.still, st.moving, st.ms, st.most, st.instead,
            st.why and (": " .. st.why) or "", st.noStill and ("; no still one: " .. st.noStill) or ""),
    }
end
