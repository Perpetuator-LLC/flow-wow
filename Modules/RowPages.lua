-------------------------------------------------------------------------------
-- Flow - RowPages.lua
-- (26.53.219) The pages Cooldowns and Buffs of Flow HUD (EditPanes.lua): a sample with made-up spells at the top, every choice under it.
-- The choices are the rows of its own right-click menu, so a choice more there is one more here. The sample is drawn by the row's own code
-- (Cooldowns.lua, BuffStrip.lua), in the size and the way it has on your screen; smaller only when it wouldn't fit.
-------------------------------------------------------------------------------

local _, ns = ...
local P = ns.editPanes
local R = {}
ns.rowPages = R

R.BOX_Y, R.BOX_H, R.BOX_LEAST, R.LABEL = 30, 170, 120, 130
R.FOOT = 34                -- the window's own button stands there
-- Made-up ones: pictures of the game's own spells that every client has. left: seconds.
local ICON = "Interface\\Icons\\"
R.COOLING = { { icon = ICON .. "Ability_Rogue_Sprint", on = true }, { icon = ICON .. "Ability_Kick", left = 6 }, { icon = ICON .. "Spell_Holy_LayOnHands", left = 34 },
    { icon = ICON .. "Spell_Nature_Lightning", left = 95 }, { icon = ICON .. "Ability_Vanish", left = 240 } }
R.BUFFS = { { name = "Battle Shout", icon = ICON .. "Ability_Warrior_BattleShout", left = 74, full = 120 }, { name = "Rejuvenation", icon = ICON .. "Spell_Nature_Rejuvenation", left = 9, full = 12, comes = true },
    { name = "Mark of the Wild", icon = ICON .. "Spell_Nature_Regeneration", left = 1310, full = 1800 }, { name = "Thorns", icon = ICON .. "Spell_Nature_Thorns", left = 400, full = 600 },
    { name = "Well Fed", icon = ICON .. "Spell_Misc_Food", left = 700, full = 900 }, { name = "Power Word: Fortitude", icon = ICON .. "Spell_Holy_WordFortitude", left = 2900, full = 3600 },
    { name = "Cat Form", icon = ICON .. "Ability_Druid_CatForm", always = true }, { name = "Find Herbs", icon = ICON .. "INV_Misc_Flower_02", always = true } }
R.STONE = { name = "Sharpening stone", icon = ICON .. "INV_Stone_SharpeningStone_01", left = 1500, full = 1800 }
R.DEBUFFS = { { name = "Rend", icon = ICON .. "Ability_Gouge", left = 7, full = 21, harm = true }, { name = "Slow", icon = ICON .. "Spell_Nature_Slow", left = 11, full = 15, harm = true } }

-- (26.53.247) The heal over time of the sample comes and goes: so many seconds on you, so many not. That's how you see what an order does.
R.ON_YOU, R.GONE = 12, 4
-- -> the seconds it has left now; nil while it's gone
function R.Healing()
    local t = GetTime() % (R.ON_YOU + R.GONE)
    return t < R.ON_YOU and R.ON_YOU - t or nil
end

-- A page of this kind. def: the tab, with note, cards and dealt = fn(lines) where its choices stand in cards (ns.ui.ChoiceLines), every =
-- seconds where its sample moves, rows = fn -> the menu's rows, sample = fn(box) (made once) and paint = fn(sample, box, moving): moving where
-- only the time has gone on, home = fn where it has a first place to go back to. (The cast bar's: Rotation/CastPage.lua.)
local function page(key, def)
    local f
    function def.fill()
        f.lines:Begin()
        local lines = P.PaneRows(def.rows(), def.name)
        if def.cards then
            lines = def.dealt(lines)
            local high = math.max(R.BOX_LEAST, math.min(R.BOX_H, P.PAGE_H - R.BOX_Y - 10 - f.lines:CardsHigh(lines, def.cards) - R.FOOT))
            f.box:SetHeight(high)
            f.lines:Cards(lines, def.cards, R.BOX_Y + high + 10)
        else f.lines:Draw(lines, R.BOX_Y + R.BOX_H + 12) end
        f.lines:End()
        def.paint(f.sample, f.box)
    end
    function def.page(parent)
        f = CreateFrame("Frame", nil, parent)
        f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.note:SetPoint("TOPLEFT", 14, -8)
        f.note:SetText(def.note)
        if def.home then
            f.home = P.HomeButton(f)
            f.home:SetPoint("TOPRIGHT", -12, -5)
        end
        f.box = CreateFrame("Frame", nil, f)
        f.box:SetPoint("TOPLEFT", 12, -R.BOX_Y)
        f.box:SetSize(P.W - 24, R.BOX_H)
        f.box:SetClipsChildren(true)
        f.box.bg = f.box:CreateTexture(nil, "BACKGROUND")
        f.box.bg:SetAllPoints()
        f.box.bg:SetColorTexture(0.16, 0.20, 0.14, 0.9)             -- (grass, as on the page of the unit frames)
        f.sample = def.sample(f.box)
        if def.every then ns.perf.SetOnUpdate(f.sample, function() def.paint(f.sample, f.box, true) end, def.every) end      -- (only while you look at it)
        f.lines = ns.ui.ChoiceLines(f, { width = P.W, label = R.LABEL, again = def.fill })
        f:HookScript("OnHide", function() f.lines:Forget() end)
        return f
    end
    def.follow = true
    ns:Register("editPane", key, def)
end
R.Page = page
-- Pure: how much smaller a sample is drawn that reaches so far from its middle, in a box w by h: never bigger than it is.
function R.Scale(own, w, h, boxW, boxH) return own * math.min(1, (boxW - 12) / math.max(1, w * own), (boxH - 12) / math.max(1, h * own)) end

local function coolingSample(box)
    local CD = ns.cooldowns
    local s = CreateFrame("Frame", nil, box)
    s:SetSize(CD.SIZE, CD.SIZE)
    s.faces = {}
    for i, d in ipairs(R.COOLING) do
        local f = CD.NewFace(s)
        f:EnableMouse(false)
        CD.PaintMade(f, d.icon, d.on, d.left)
        f:Show()
        s.faces[i] = f
    end
    return s
end
-- (The row's place is the middle of the box: what "Line up" does is seen by it.)
local function coolingPaint(s, box)
    local CD = ns.cooldowns
    local dir, n = CD.Grow(), #s.faces
    local p, rp, x, y = ns.GrowChain(dir, CD.GAP)
    for i = 2, n do
        s.faces[i]:ClearAllPoints()
        s.faces[i]:SetPoint(p, s.faces[i - 1], rp, x, y)
    end
    s.faces[1]:ClearAllPoints()
    s.faces[1]:SetPoint("CENTER", s, "CENTER", CD.FirstAt(dir, n, CD.Centered()))
    local long = (CD.Centered() and n or 2 * n) * (CD.SIZE + CD.GAP)
    local up = dir == "up" or dir == "down"
    s:SetScale(R.Scale(CD.Scale(), up and CD.SIZE or long, up and long or CD.SIZE, box:GetWidth(), box:GetHeight()))
    s:SetAlpha(CD.On() and 1 or 0.4)
    s:ClearAllPoints()
    s:SetPoint("CENTER")
end
page("cooldowns", { name = ns.cooldowns.NAME, short = "Cooldowns", order = 2, icon = ICON .. "INV_Misc_PocketWatch_01",
    sample = coolingSample, paint = coolingPaint, rows = function() return ns.cooldowns.MenuRows() end, home = function() ns.cooldowns.Reset() end,
    note = "Your spells that are cooling, soonest ready first. The middle of this box is where the row starts on your screen." })

local function buffSample(box)
    local B = ns.buffStrip
    local s = CreateFrame("Frame", nil, box)
    s.more = s:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    s.faces, s.marks, s.dmarks = {}, ns.buffOrder.New(), ns.buffOrder.New()
    function s.Face(i)
        local f = s.faces[i]
        if not f then
            f = CreateFrame("Frame", nil, s)
            B.Parts(f)
            s.faces[i] = f
        end
        return f
    end
    return s
end
-- The made-up rows as the strip would have read them, by what's ticked. now: each ends its seconds after it.
-- healing: what the one that comes and goes has left; nil: it isn't there.
function R.Made(list, now, healing)
    local out = {}
    for _, d in ipairs(list) do
        local left = d.left
        if d.comes then left = healing end
        if left or not d.comes then
            out[#out + 1] = { name = d.name, icon = d.icon, at = left and now + left or math.huge, full = d.full, lasts = d.full, always = d.always, harm = d.harm }
        end
    end
    return out
end
local function buffPaint(s, box)
    local B, O, now, healing = ns.buffStrip, ns.buffOrder, GetTime(), R.Healing()
    local o, mode = B.LayoutOpts(), B.Opt("debuffs")
    local buffs, debuffs = R.Made(R.BUFFS, now, healing), mode ~= "off" and R.Made(R.DEBUFFS, now) or nil
    if B.WeaponShown() then buffs[#buffs + 1] = R.Made({ R.STONE }, now)[1] end
    O.Mark(s.marks, buffs)
    if debuffs then O.Mark(s.dmarks, debuffs) end
    if mode == "with" then
        for _, r in ipairs(debuffs) do buffs[#buffs + 1] = r end
        debuffs = nil
    end
    B.Sort(buffs)
    if debuffs then B.Sort(debuffs) end
    local icons
    if B.Opt("collapse") then buffs, icons = B.Split(buffs, {}, {}) end
    local lay = B.Stand(s, buffs, debuffs, icons, o, now)
    s:SetSize(math.max(1, lay.buffs.lineW), math.max(1, lay.buffs.cellH))
    -- (The room with all of them there: the sample stands still while one comes and goes.)
    local all, shown = #buffs + (icons and #icons or 0) + (healing and 0 or 1), #lay.buffs.at + #lay.always.at
    local extra = not healing and shown < B.Count() and 1 or 0
    local whole = B.Arrange(#lay.buffs.at + extra, #lay.debuffs.at, #lay.always.at, o)
    local b = B.Box(whole, o, all > B.Count()) or { l = 0, r = 1, lo = 0, hi = 1 }
    local w, h = b.r - b.l, b.hi - b.lo
    s:SetScale(R.Scale(B.Scale(), w, h, box:GetWidth(), box:GetHeight()))
    s:SetAlpha(B.Shown() and 1 or 0.4)
    s:ClearAllPoints()
    -- (Its box in the middle of ours: the strip itself is one row of it, at the end it grows from.)
    local up = o.dir == "up"
    s:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", box, "CENTER", -w / 2 - b.l, up and -h / 2 - b.lo or h / 2 + b.lo)
end
page("buffs", { name = ns.buffStrip.NAME, short = "Buffs", order = 3, icon = ICON .. "Spell_Holy_WordFortitude",
    sample = buffSample, paint = buffPaint, every = 1, rows = function() return ns.buffStrip.MenuRows() end,
    cards = ns.buffStrip.CARDS, dealt = ns.buffStrip.Dealt,
    note = "Your buffs; here a heal over time comes and goes. A right-click on one on your screen has these choices too." })
