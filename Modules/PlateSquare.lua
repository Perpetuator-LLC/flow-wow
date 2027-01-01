-------------------------------------------------------------------------------
-- Flow - PlateSquare.lua
-- (26.53.147) The square at the left of a nameplate of Flow's, as tall as the whole plate: how strong it is, what kind it
-- is, and the raid mark it wears. One thing fills it:
--   the level           in the game's own difficulty colours; a skull where the game shows one (a boss, one too far above you)
--   with its sign       elite, rare or rare elite: the sign stands over the level
--   a raid mark         the whole square; the level goes small in the lower right corner, its sign in the lower left
-- Its room is always kept, so nothing beside it moves. Beside it, if you want one, your target's picture: still or moving.
--
-- The signs are the game's own pictures (its nameplates use the same), each with letters to fall back on. A rare elite has
-- the star and the dragon: told by shape, not by colour alone.
--
-- HIDDEN VALUES. Levels and kinds are readable everywhere, by the game's own papers; a raid mark's number may be hidden. It's
-- only ever handed on (SetSpriteSheetCell takes one). Whoever calls passes what's hidden of the rest as nil: then it isn't there.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local Q = {}
ns.plateSquare = Q

Q.GROUND = { 0.05, 0.05, 0.07, 0.85 }        -- (the same dark as a bar's track)
Q.GOLD, Q.SILVER = { 1.00, 0.82, 0.00 }, { 0.82, 0.86, 0.92 }

-- The game's pictures for the signs, and the letters where a client hasn't one.
Q.PICTURES = {
    dragon = { atlas = "nameplates-icon-elite-gold", word = "+", color = Q.GOLD },
    silver = { atlas = "nameplates-icon-elite-silver", word = "+", color = Q.SILVER },
    star = { atlas = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Star", word = "R", color = Q.SILVER },
}
Q.SIGNS = { elite = { "dragon" }, rare = { "star" }, rareelite = { "star", "silver" } }
Q.SKULL = "ui-hud-nameplates-levelindicator-skull"
Q.SKULL_FILE = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
Q.MARK_FILE, Q.MARK_SHEET = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_%d", "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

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

-- What stands in it. marked: it wears a raid mark. -> what fills it ("mark", "skull", "level" or "sign"; nil: nothing), the
-- level's words (""; "skull": drawn as one), the signs (a list, or nil)
function Q.What(level, class, marked)
    level = tonumber(level)
    local signs = Q.SIGNS[class]
    local words = not level and "" or level <= 0 and "skull" or tostring(math.floor(level))
    if marked then return "mark", words, signs end
    if words == "skull" then return "skull", words, signs end
    if words ~= "" then return "level", words, signs end
    return signs and "sign" or nil, "", signs
end
-- A picture w by h in a box, its shape kept. -> width, height
function Q.Fit(w, h, box)
    w, h = tonumber(w) or 0, tonumber(h) or 0
    if w <= 0 or h <= 0 then return box, box end
    local k = box / math.max(w, h)
    return w * k, h * k
end

-------------------------------------------------------------------------------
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
-- -> the picture's width and height, or nil: this client hasn't got it
function Q.Info(atlas)
    local T = _G.C_Texture
    if not (T and T.GetAtlasInfo) then return nil end
    local ok, i = pcall(T.GetAtlasInfo, atlas)
    if not ok or type(i) ~= "table" then return nil end
    return i.width, i.height
end
local sizes = {}
local function info(atlas)
    local s = sizes[atlas]
    if s == nil then
        local w, h = Q.Info(atlas)
        s = w and { w, h } or false
        sizes[atlas] = s
    end
    return s
end
function Q.Forget() wipe(sizes) end      -- (tests)
function Q.Cell(tex, index) tex:SetSpriteSheetCell(index, 4, 4, 64, 64) end      -- (index may be hidden: this call takes one)
Q.refused = nil         -- why the game wouldn't draw a mark whose number it hides (nil: it did, or never had to)

-------------------------------------------------------------------------------
-- Drawing it
-------------------------------------------------------------------------------
local function picture(q, sub)
    local t = q:CreateTexture(nil, "ARTWORK", nil, sub)
    t:Hide()
    return t
end
local function words(q)
    local t = q:CreateFontString(nil, "OVERLAY")
    t:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    t:SetWordWrap(false)
    return t
end
local function ground(f)
    local t = f:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints(f)
    t:SetColorTexture(Q.GROUND[1], Q.GROUND[2], Q.GROUND[3], Q.GROUND[4])
    return t
end
function Q.New(parent)
    local q = CreateFrame("Frame", nil, parent)
    q:SetSize(20, 20)
    q.ground = ground(q)
    q.mark = picture(q, 0)
    q.cell = picture(q, 0)         -- (a mark whose number is hidden is cut out of the sheet, and that picture stays cut)
    q.mark:SetAllPoints(q); q.cell:SetAllPoints(q)
    q.skull = picture(q, 2)
    q.signs = {}
    for i = 1, 2 do q.signs[i] = { pic = picture(q, 2), word = words(q) } end
    q.level = words(q)
    q.side = 20
    return q
end
-- How big the level's letters are for a share of the square: as asked, or smaller where two digits wouldn't fit.
local fits = {}
local function size(q, share)
    local want = math.max(6, math.floor(q.side * share + 0.5))
    local key = want * 1000 + math.floor(q.side * 4)
    local got = fits[key]
    if not got then
        got = want
        q.level:SetFont(STANDARD_TEXT_FONT, want, "OUTLINE")
        q.level:SetText("88")
        local w = tonumber(A.Safe(q.level:GetStringWidth())) or 0
        local room = q.side * 0.94
        if w > room and room > 0 then got = math.max(6, math.floor(want * room / w)) end
        fits[key] = got
    end
    return got
end
-- x, y: from the square's middle, in shares of its side.
local function at(q, region, x, y)
    region:ClearAllPoints()
    region:SetPoint("CENTER", q, "CENTER", x * q.side, y * q.side)
end

local function sign(q, i, key, x, y, share)
    local s = q.signs[i]
    local p = key and Q.PICTURES[key]
    local have = p and info(p.atlas)
    s.pic:SetShown(have and true or false)
    s.word:SetText(p and not have and p.word or "")
    if not p then return end
    local box = share * q.side
    if have then
        s.pic:SetAtlas(p.atlas)
        s.pic:SetSize(Q.Fit(have[1], have[2], box))
        at(q, s.pic, x, y)
    else
        s.word:SetFont(STANDARD_TEXT_FONT, math.max(6, math.floor(box + 0.5)), "OUTLINE")
        s.word:SetTextColor(p.color[1], p.color[2], p.color[3])
        at(q, s.word, x, y)
    end
end
local function skull(q, x, y, share)
    local have = info(Q.SKULL)
    if have then q.skull:SetAtlas(Q.SKULL) else q.skull:SetTexture(Q.SKULL_FILE) end
    q.skull:SetSize(Q.Fit(have and have[1], have and have[2], share * q.side))
    at(q, q.skull, x, y)
    q.skull:Show()
end

-- The mark over the whole square. -> true, or false: the game won't draw one whose number it hides
local function mark(q, index)
    if not Q.Hidden(index) then
        q.mark:SetTexture(Q.MARK_FILE:format(index))
        q.cell:Hide()
        q.mark:Show()
        return true
    end
    q.mark:Hide()
    q.cell:SetTexture(Q.MARK_SHEET)
    local ok, err = pcall(Q.Cell, q.cell, index)
    if not ok then Q.refused = tostring(err) end
    q.cell:SetShown(ok)
    return ok
end

-- s: { level, mine (your level), class, friend (not one you fight), range (nil: asked), mark (1 to 8, may be hidden; nil:
-- none), theirs (the mark is drawn by the game itself: only make room) }. -> false when the mark can't be drawn by Flow.
function Q.Put(q, s)
    local hidden = Q.Hidden(s.mark)
    local marked = hidden or s.mark ~= nil or s.theirs == true
    local fills, text, signs = Q.What(s.level, s.class, marked)
    local tone = s.friend and "plain" or Q.Tone(s.level, s.mine, s.range or Q.Range(s.mine))
    local plain = not hidden and s.mark or nil
    if not hidden and not q.hid and q.fills == fills and q.text == text and q.class == s.class and q.tone == tone and q.index == plain
        and q.theirs == s.theirs and q.drawnAt == q.side then return true end
    q.fills, q.text, q.class, q.tone, q.index, q.theirs, q.hid, q.drawnAt = fills, text, s.class, tone, plain, s.theirs, hidden, q.side
    local drew = true
    if (hidden or plain) and not s.theirs then drew = mark(q, s.mark) else q.mark:Hide(); q.cell:Hide() end
    local one, two = signs and signs[1], signs and signs[2]
    local small = fills == "mark"
    if small then
        sign(q, 1, two or one, -0.27, -0.27, 0.46)
        sign(q, 2, two and one, -0.30, 0.30, 0.38)
    elseif fills == "sign" then
        sign(q, 1, one, two and -0.25 or 0, 0, two and 0.5 or 0.9)
        sign(q, 2, two, 0.25, 0, 0.5)
    else
        sign(q, 1, one, two and -0.25 or 0, 0.20, two and 0.52 or 0.60)
        sign(q, 2, two, 0.25, 0.20, 0.52)
    end
    local x, y = small and 0.24 or 0, small and -0.29 or one and -0.28 or 0
    if text == "skull" then skull(q, x, y, small and 0.46 or one and 0.46 or 0.90) else q.skull:Hide() end
    local number = text ~= "skull" and text or ""
    if number ~= "" then
        q.level:SetFont(STANDARD_TEXT_FONT, size(q, small and 0.42 or one and 0.52 or 0.72), "OUTLINE")
        q.level:SetTextColor(Q.Color(tone))
        at(q, q.level, x, y)
    end
    q.level:SetText(number)
    return drew
end
function Q.Size(q, side)
    if q.side == side then return end
    q.side = side
    q:SetSize(side, side)
end

-------------------------------------------------------------------------------
-- A picture of somebody, in a square of its own beside it
-------------------------------------------------------------------------------
Q.KINDS = {
    { key = "none", label = "None", tip = "No picture." },
    { key = "still", label = "Still", tip = "Your target's picture, in a square of its own at the left. The level and the marks keep theirs." },
    { key = "moving", label = "Moving", tip = "Your target itself, moving. In dungeons the game may keep that from add-ons: then it's the still one." },
}
function Q.Portrait(tex, unit) SetPortraitTexture(tex, unit, true) end
function Q.Seen(unit) return ns.rotation.Yes(UnitIsVisible(unit), true) end
function Q.Model(m, unit)
    local ok = m:SetUnit(unit)
    m:SetPortraitZoom(1)
    return A.Safe(ok) ~= false
end
Q.stats = { still = 0, moving = 0, instead = 0, ms = 0, most = 0 }

function Q.NewPicture(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetSize(20, 20)
    p.ground = ground(p)
    p.still = p:CreateTexture(nil, "ARTWORK")
    p.still:SetAllPoints(p)
    p:Hide()
    return p
end
-- The moving one: only when it's asked for, and one frame for each place.
local function moving(p, unit)
    if not p.model then
        p.model = CreateFrame("PlayerModel", nil, p)
        p.model:SetAllPoints(p)
    end
    p.model:Show()
    return Q.Model(p.model, unit)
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
        local ok, err = pcall(Q.Portrait, p.still, unit)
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
    for _, key in ipairs({ "dragon", "silver", "star" }) do if not info(Q.PICTURES[key].atlas) then missing[#missing + 1] = key end end
    if not info(Q.SKULL) then missing[#missing + 1] = "skull" end
    return {
        "  the square: pictures this client hasn't got: " .. (#missing > 0 and table.concat(missing, ", ") or "none")
            .. (Q.refused and ("; a hidden raid mark was refused: " .. Q.refused) or ""),
        string.format("  your target's picture: still %d, moving %d (%.1f ms in all to start, %.1f the longest), still instead of moving %d%s%s", st.still, st.moving, st.ms, st.most, st.instead,
            st.why and (": " .. st.why) or "", st.noStill and ("; no still one: " .. st.noStill) or ""),
    }
end
