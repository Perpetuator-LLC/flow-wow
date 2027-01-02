-------------------------------------------------------------------------------
-- Flow - Rotation/CastPage.lua
-- (26.53.292) The tab "Cast bar" of Flow HUD: a sample that runs by itself, a spell and then a batch of three, over every choice of Flow Cast Bar
-- and Flow Crafting Bar. The choices are the rows of Flow Cast Bar's own right-click menu (Rotation/CastBar.lua), so one more there is one more
-- here; the sample is drawn by the code the bars themselves are drawn by (UI/CastFace.lua), in their size.
--
-- What the sample shows is told from the time alone (CP.Story, pure): nothing is kept between two looks, and it's the same in every window.
-------------------------------------------------------------------------------

local _, ns = ...
local FC, CB, CF, R = ns.castBar, ns.craftBar, ns.castFace, ns.rowPages
local CP = {}
ns.castPage = CP

local ICON = "Interface\\Icons\\"
CP.SPELL = { name = "Healing Touch", icon = ICON .. "Spell_Nature_HealingTouch", long = 3, next = { spell = "Wrath", icon = ICON .. "Spell_Nature_AbolishMagic" } }
CP.MAKE = { name = "Charred Wolf Meat", icon = ICON .. "INV_Misc_Food_15", long = 2, total = 3 }
CP.AFTER, CP.BETWEEN = 0.7, 0.4                -- seconds after the spell and after the last one made; between two that are made

-- Pure: what the sample shows at t. -> "spell", seconds into it; or "make", seconds into the one being made, how many are done.
function CP.Story(t)
    local S, M = CP.SPELL, CP.MAKE
    local first, each = S.long + CP.AFTER, M.long + CP.BETWEEN
    t = t % (first + M.total * each - CP.BETWEEN + CP.AFTER)
    if t < first then return "spell", math.min(t, S.long) end
    t = t - first
    local done = math.min(M.total - 1, math.floor(t / each))
    local into = t - done * each
    if into >= M.long then return "make", M.long, done + 1 end
    return "make", into, done
end

local function face(parent, blue)
    local f = CreateFrame("Frame", nil, parent)
    CF.New(f)
    if blue then FC.Dress(f) end
    f.bar:Show()
    return f
end
local function sample(box)
    local s = CreateFrame("Frame", nil, box)
    s:SetAllPoints()
    s.cast, s.craft = face(s, true), face(s)
    return s
end
-- The bars' size and parts, and where they stand in the box: the cast bar in the middle, the batch's own under it while that's the one.
local function lay(s, box)
    local w, h = FC.Size()
    local icon, secs = FC.Has("icon"), FC.Has("secs")
    for _, f in ipairs({ s.cast, s.craft }) do CF.Lay(f, w, h, icon, secs) end
    s.cast.mark:SetSize(h, h)
    s.cast:SetScale(R.Scale(FC.Scale(), w + 2 * (h + 8), h, box:GetWidth(), box:GetHeight() / 2))
    s.craft:SetScale(R.Scale(CB.Scale(), w, h, box:GetWidth(), box:GetHeight() / 2))
    s.cast:ClearAllPoints()
    s.cast:SetPoint("BOTTOM", s, "CENTER", 0, 3)
    s.craft:ClearAllPoints()
    s.craft:SetPoint("TOP", s, "CENTER", 0, -3)
    s.cast:SetAlpha(FC.On() and 1 or 0.4)          -- (off, the game's own is there)
    s.craft:SetShown(CB.Stands())
end
local function color(f, c) f.bar:SetStatusBarColor(c[1], c[2], c[3], 1) end
local function left(f, seconds) CF.Secs(f, seconds and string.format("%.1fs", math.max(0, seconds)) or "") end

local function paint(s, box, moving)
    if not moving then lay(s, box) end
    local what, into, done = CP.Story(CP.now or GetTime())
    local f, secs = s.cast, FC.Has("secs")
    local d = what == "spell" and CP.SPELL or CP.MAKE
    local blue = what == "spell" and FC.Has("next") and ns.spellQueue.Window() or 0
    f.icon:SetTexture(d.icon)
    f.bar:SetMinMaxValues(0, d.long)
    f.bar:SetValue(into)
    CF.Ends(f, blue, d.long, true)
    color(f, blue > 0 and into >= d.long - blue and ns.theme.queued or ns.castLine.AMBER)
    if blue > 0 and into >= d.long - blue and into < d.long then ns.spellQueue.Dress(f.mark, d.next, "queued") else f.mark:Hide() end
    if what == "spell" then
        CF.Say(f, d.name)
        CF.Whole(f, nil)
        left(f, secs and d.long - into)
        color(s.craft, ns.castLine.AMBER)
        s.craft:SetAlpha(0.4)                       -- (nothing to show now: that it has a place there)
        CF.Say(s.craft, CB.NAME)
        CF.Secs(s.craft, "")
        s.craft.bar:SetValue(0)
        return
    end
    -- (A batch as CraftBar.lua keeps one, with the time it says: "6s left".)
    local b = { name = d.name, total = d.total, done = done, castSecs = d.long, castStart = -into }
    local name, count = CB.Words(b)
    local whole = math.min(d.total, done + (into < d.long and into / d.long or 0))
    local all = secs and CB.Secs(b, into < d.long and 0 or -into) or ""
    if FC.Has("batch") then
        CF.Secs(f, all)
        CF.Say(f, name, count)
        CF.Whole(f, whole, d.total)
    else
        CF.Say(f, name)
        left(f, secs and d.long - into)
        CF.Whole(f, nil)
    end
    s.craft:SetAlpha(1)
    s.craft.icon:SetTexture(d.icon)
    s.craft.bar:SetMinMaxValues(0, d.total)
    s.craft.bar:SetValue(whole)
    color(s.craft, ns.castLine.AMBER)
    CF.Secs(s.craft, all)
    CF.Say(s.craft, name, count)
end

-- The lines in cards: what it shows, the batch, the size.
CP.CARDS = { { key = "shows", title = FC.NAME, col = 1 }, { key = "batch", title = FC.MAKING, col = 2 }, { key = "size", title = "Size", col = 2 } }
function CP.Dealt(lines)
    local out, card = {}, "shows"
    for _, row in ipairs(lines) do
        if row.head == FC.MAKING then card = "batch"
        else
            if row.label then card = "size" end
            row.card, out[#out + 1] = card, row
        end
    end
    return out
end

R.Page("castbar", { name = FC.NAME, short = "Cast bar", order = 3.5, icon = ICON .. "Spell_Nature_HealingTouch",
    sample = sample, paint = paint, every = 0.02, rows = function() return FC.MenuRows() end, cards = CP.CARDS, dealt = CP.Dealt,
    note = "Your casts, in place of the game's bar. Here: a spell, then three of something made one after another." })
