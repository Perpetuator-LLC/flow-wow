-------------------------------------------------------------------------------
-- Flow - Frames/Page.lua
-- (Flow Unit Frames, stage a) The page for the unit frames in the window Flow Unit Frames, beside the nameplates' (PlateThreatSample.lua).
-- Pick a frame at the top, see it below with made-up numbers, change it there: "We want some very basic, simple options that the
-- people pick." The rest is under More. "All" is what every bar of Flow's has in common, the nameplates' too (UI/Style.lua).
--
-- It draws what Frames/Choices.lua and ns.style.CHOICES list: a choice more there is a row more here.
-- The samples are the real drawing (UF.Draw) and the real areas (Frames/Auras.lua), on a plain frame.
--
--   ns.framePage.Open(kind)     the window, at that page
-------------------------------------------------------------------------------

local _, ns = ...
local S, Q, C, AR = ns.plateSlim, ns.plateSquare, ns.frameChoices, ns.auraArea
local PG = {}
ns.framePage = PG

PG.W, PG.H = 680, 560
PG.TAB_H = 20
PG.BOX_Y, PG.BOX_H = 54, 190             -- the sample's box, under the tabs and the ticks
PG.ROW, PG.LABEL = 20, 90                -- a line of choices, and its label's room
PG.ALL = "all"
PG.NOTE = "Not checked in game yet. To move and size them: Flow Edit Mode."
-- Made-up people. hp, mp: how much of how much; color and power: as UF.NameColor and UF.POWER_COLORS have them.
PG.SAMPLES = {
    player = { name = "You", you = true, hp = { 1902, 2010 }, mp = { 1450, 1900 }, power = 0, friend = true },
    target = { name = "Ogre Warlord", level = 42, class = "elite", hp = { 1249, 2010 }, mp = { 30, 100 }, power = 1, reaction = 2 },
    targettarget = { name = "Its target", hp = { 1880, 1880 }, mp = { 620, 1200 }, power = 0, reaction = 5, friend = true },
    focus = { name = "Dark Caster", level = 41, hp = { 1500, 1920 }, mp = { 900, 1400 }, power = 0, reaction = 2 },
    focustarget = { name = "Its target", hp = { 980, 2010 }, mp = { 620, 1200 }, power = 0, reaction = 5, friend = true },
    pet = { name = "Your pet", level = 39, hp = { 890, 1420 }, mp = { 80, 100 }, power = 3, reaction = 5, friend = true },
    party = { name = "Your priest", level = 41, mark = 1, hp = { 640, 1880 }, mp = { 900, 2400 }, power = 0, role = "PRIEST", friend = true },
}
PG.ICONS = { all = "Interface\\Icons\\INV_Misc_Gear_01", player = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02", target = "Interface\\Icons\\Ability_Hunter_SniperShot",
    targettarget = "Interface\\Icons\\Ability_Hunter_MarkedForDeath", focus = "Interface\\Icons\\Ability_Hunter_EagleEye", focustarget = "Interface\\Icons\\Ability_TrackEverything",
    pet = "Interface\\Icons\\Ability_Hunter_BeastCall", party = "Interface\\Icons\\INV_Misc_GroupLooking" }
PG.LEVEL, PG.RANGE = 40, 8
PG.picked, PG.more, PG.casting = "player", false, false

-------------------------------------------------------------------------------
-- The samples
-------------------------------------------------------------------------------
local page
-- What one shows: made once for a kind, drawn again after every choice.
local function sample(kind)
    local h = page.samples[kind]
    if h then return h end
    local UF, row = ns.unitFrames, PG.SAMPLES[kind]
    h = CreateFrame("Frame", nil, page.box)
    h.unit, h.row = false, row
    local p = UF.Draw(h, kind, 1, false)
    h.draw = p
    h.areas = { AR.New(h, true, true), AR.New(h, false, true) }
    S.Name(p, row.name)
    p.tell = function(q) UF.Numbers(q, nil, row.hp[1], row.hp[2]) end
    page.samples[kind] = h
    return h
end
local function castAgain(p)
    local now = GetTime() * 1000
    S.Cast(p, { name = "Healing Wave", start = now, finish = now + 3000, channel = false, locked = false,
        after = function(g) if PG.casting and PG.Shown() and g:GetParent():IsShown() then castAgain(g) end end })
end
local function fill(h)
    local UF, p, row = ns.unitFrames, h.draw, h.row
    UF.Dress(p, p.kind, UF.ScaleFor(nil, 1, p.kind), true)
    UF.Hang(p)
    local w, high = UF.Extent(p)
    h:SetSize(w, high)
    UF.DressAreas(h.areas, p, w, high)
    AR.Sample(h.areas[1], 4); AR.Sample(h.areas[2], 4)
    S.Square(p, { level = row.level or PG.LEVEL, mine = PG.LEVEL, range = PG.RANGE, class = row.class or "normal", mark = row.mark, friend = row.friend })
    local role = ns.style.Colour() == "class" and (row.role or row.you and select(2, UnitClass("player"))) or nil
    p.health:SetStatusBarColor(UF.NameColor(role ~= nil, role, row.reaction or 5))
    p.health:SetMinMaxValues(0, row.hp[2]); p.health:SetValue(row.hp[1])
    p.power:SetStatusBarColor(UF.PowerColor(row.power))
    p.power:SetMinMaxValues(0, row.mp[2]); p.power:SetValue(row.mp[1])
    p.unit = "player"
    if p.picture or S.PictureOf(p) ~= "none" then S.Picture(p) end
    S.PlaceWords(p); p.told = nil; p.tell(p)
    if PG.casting and C.Spec(p.kind).cast then
        if not S.Casting(p) then castAgain(p) end
    else S.CastOver(p) end
end
-- Out of sight: nothing of them goes on running.
function PG.Rest()
    PG.casting = false
    for _, h in pairs(page.samples) do
        S.CastOver(h.draw)
        if h.draw.picture then Q.Picture(h.draw.picture, nil) end
    end
end
-- Side by side in the box: one, or for "All" you and your target.
function PG.Kinds() return PG.picked == PG.ALL and { "player", "target" } or { PG.picked } end
local function samples()
    local on = {}
    for i, kind in ipairs(PG.Kinds()) do
        local h = sample(kind)
        on[h] = true
        h:ClearAllPoints()
        h:SetPoint("CENTER", page.box, "CENTER", PG.picked == PG.ALL and (i * 2 - 3) * 150 or 0, 0)
        h:Show()
        fill(h)
    end
    for _, h in pairs(page.samples) do
        if not on[h] then h:Hide(); S.CastOver(h.draw) end
    end
end

-------------------------------------------------------------------------------
-- The choices
-------------------------------------------------------------------------------
-- The lines for what's picked now: { label, options = { { value, words, tip } }, get, set, tip } or { ticks = { { label, tip, get, set } } }.
-- (Pure but for the saved choices: the tests read it.)
function PG.Rows()
    local out = {}
    if PG.picked == PG.ALL then
        for _, d in ipairs(ns.style.CHOICES) do out[#out + 1] = { key = d.key, label = d.label, options = d.options(), get = d.get, set = d.set } end
        return out
    end
    local kind, ticks = PG.picked, nil
    for _, f in ipairs(C.FIELDS) do
        if C.Used(kind, f) and (PG.more or not f.more) then
            local function get() return C.Get(kind, f.key) end
            local function set(v) C.Set(kind, f.key, v) end
            if f.options == C.ON then
                if not ticks then ticks = {}; out[#out + 1] = { ticks = ticks } end
                ticks[#ticks + 1] = { key = f.key, label = f.label, tip = f.tip, get = get, set = set }
            else out[#out + 1] = { key = f.key, label = f.label, tip = f.tip, options = f.options, get = get, set = set, under = f.area ~= nil } end
        end
    end
    return out
end
-- The line of ticks over the sample.
function PG.Ticks()
    local UF = ns.unitFrames
    local out = {
        { key = "frames", label = "Use these unit frames", tip = "Flow's own frames, each that's ticked. Click one to target it, right-click for its menu; your click casts work on them. Not checked in game yet.",
          get = UF.Enabled, set = UF.SetEnabled },
        { key = "hidegame", label = "Hide the game's own", tip = "While Flow's are used, the game's own go, each only where Flow's stands in for it. Unticked, or with Flow's off, they're back as they were.",
          get = UF.StockHidden, set = UF.SetStockHidden },
        { key = "casting", label = "Casting", tip = "Shows the sample casting.", get = function() return PG.casting end, set = function(on) PG.casting = on end },
    }
    if PG.picked ~= PG.ALL then
        local kind = PG.picked
        table.insert(out, 1, { key = "show", label = "Show this frame", tip = "This one of Flow's frames. Unticked, the game's own stays.",
            get = function() return UF.Shows(kind) end, set = function(on) UF.SetShows(kind, on) end })
    end
    return out
end

-- A tick or a round one, used again for the next line.
local function part(radio)
    local pool = radio and page.radios or page.ticks
    pool.n = pool.n + 1
    local c = pool[pool.n]
    if not c then
        c = ns.ui.Check(page, { radio = radio, onClick = function(self)
            if radio then self.def.set(self.option[1]) else self.def.set(not self.def.get()) end
            PG.Fill()
        end })
        pool[pool.n] = c
    end
    c:Show()
    return c
end
local function words(i)
    local l = page.labels[i]
    if not l then
        l = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l:SetJustifyH("LEFT")
        page.labels[i] = l
    end
    l:Show()
    return l
end
local function wide(s) return Q.Wide(s, 10) + 38 end
local function ticked(defs, x, y)
    for _, d in ipairs(defs) do
        local c = part(false)
        c.def, c.option = d, nil
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", x, -y + 2)
        c:Put(d.label, wide(d.label), d.get(), { d.label, d.tip })
        x = x + wide(d.label)
    end
end
function PG.Fill()
    if not page then return end
    page.radios.n, page.ticks.n = 0, 0
    ticked(PG.Ticks(), 11, PG.TAB_H + 8)
    samples()
    local y, n = PG.BOX_Y + PG.BOX_H + 10, 0
    for _, row in ipairs(PG.Rows()) do
        if row.ticks then ticked(row.ticks, 11, y)
        else
            n = n + 1
            local l = words(n)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", row.under and 24 or 14, -y - 3)
            l:SetText(row.label)
            local x = 14 + PG.LABEL
            for _, o in ipairs(row.options) do
                local c = part(true)
                c.def, c.option = row, o
                c:ClearAllPoints()
                c:SetPoint("TOPLEFT", x, -y)
                c:Put(o[2], wide(o[2]), row.get() == o[1], { o[2], o[3] or row.tip })
                x = x + wide(o[2])
            end
        end
        y = y + PG.ROW
    end
    for i = n + 1, #page.labels do page.labels[i]:Hide() end
    for _, pool in ipairs({ page.radios, page.ticks }) do for i = pool.n + 1, #pool do pool[i]:Hide() end end
    local own = PG.picked ~= PG.ALL
    page.moreButton:SetShown(own); page.reset:SetShown(own)
    page.moreButton:SetText(PG.more and "Less" or "More")
    page.tabs:Choose(PG.picked)
end
function PG.Pick(kind)
    if kind ~= PG.ALL and not C.Kind(kind) then return end
    PG.picked = kind
    PG.Fill()
end

-------------------------------------------------------------------------------
-- The page
-------------------------------------------------------------------------------
function PG.Build(parent)
    page = CreateFrame("Frame", nil, parent)
    PG.page = page
    page.samples, page.radios, page.ticks, page.labels = {}, { n = 0 }, { n = 0 }, {}
    page.tabs = ns.ui.Tabs(page, { height = PG.TAB_H, tint = function() return ns.theme.muted end, onClick = function(tab) PG.Pick(tab.key) end })
    page.tabs:SetPoint("TOPLEFT", 12, -2)
    page.tabs:SetSize(PG.W - 24, PG.TAB_H)
    local list = { { key = PG.ALL, name = "All", icon = PG.ICONS.all } }
    for _, k in ipairs(C.KINDS) do list[#list + 1] = { key = k.key, name = k.tab, icon = PG.ICONS[k.key] } end
    page.tabs:Put(list, PG.W - 24)
    page.box = CreateFrame("Frame", nil, page)
    page.box:SetPoint("TOPLEFT", 12, -PG.BOX_Y)
    page.box:SetSize(PG.W - 24, PG.BOX_H)
    page.box:SetClipsChildren(true)
    page.box.bg = page.box:CreateTexture(nil, "BACKGROUND")
    page.box.bg:SetAllPoints()
    page.box.bg:SetColorTexture(0.16, 0.20, 0.14, 0.9)             -- (grass: what a frame usually stands on)
    page.moreButton = ns.theme.PanelButton(page, "More", 70, 20)
    page.moreButton:SetPoint("BOTTOMLEFT", 12, 10)
    page.moreButton:SetScript("OnClick", function() PG.more = not PG.more; PG.Fill() end)
    ns.TipOnHover(page.moreButton, { "More", "The rest of what can be chosen for this frame." })
    page.reset = ns.theme.PanelButton(page, "As it came", 90, 20)
    page.reset:SetPoint("LEFT", page.moreButton, "RIGHT", 6, 0)
    page.reset:SetScript("OnClick", function() C.Reset(PG.picked); PG.Fill() end)
    ns.TipOnHover(page.reset, { "As it came", "This frame's choices back to Flow's own. Its place stays." })
    page.note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    page.note:SetPoint("BOTTOMRIGHT", -14, 14)
    page.note:SetText(PG.NOTE)
    page:SetScript("OnHide", PG.Rest)
    return page
end
function PG.Shown() return page ~= nil and page:IsShown() and ns.plateThreat.sample.Shown() end
function PG.Open(kind)
    if kind then PG.picked = C.Kind(kind) and kind or PG.picked end
    ns.plateThreat.sample.Show(true, "units")
end
ns.style.OnChange(function() if PG.Shown() then PG.Fill() end end)
