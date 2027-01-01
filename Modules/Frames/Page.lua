-------------------------------------------------------------------------------
-- Flow - Frames/Page.lua
-- (Flow Unit Frames) The page for the unit frames, beside the nameplates' (PlateThreatSample.lua, which says where the two stand: in the
-- window Flow Unit Frames, or in Flow Edit Mode's).
-- Pick a frame at the top, see it below with made-up numbers, change it there: "We want some very basic, simple options that the
-- people pick." The rest is under More. "All" is what every bar of Flow's has in common, the nameplates' too (UI/Style.lua), and what
-- is one for all the frames: which ones stand, the game's own, lock them, back to their first places.
--
-- It draws what Frames/Choices.lua and ns.style.CHOICES list: a choice more there is a row more here.
-- The samples: Frames/Sample.lua.
--
--   ns.framePage.Open(kind)     the page, at that kind ("all": what they share; nil: the one it had)
-------------------------------------------------------------------------------

local _, ns = ...
local S, Q, C, SM = ns.plateSlim, ns.plateSquare, ns.frameChoices, ns.frameSample
local PG = {}
ns.framePage = PG

PG.W, PG.H = 850, 560                  -- (every tab with its name)
PG.TAB_H = 20
PG.BOX_Y, PG.BOX_H, PG.BOX_LEAST = 54, 190, 90     -- the sample's box, under the tabs and the ticks; lower while there are many choices under it
PG.FOOT = 40                             -- the line of buttons at the bottom
PG.ROW, PG.LABEL = 20, 90                -- a line of choices, and its label's room
PG.ALL = "all"
PG.CORNER = 104                          -- a button at the page's lower right corner: Move them, or Flow Edit Mode's Done
PG.NOTE = "Not checked in game yet."
PG.ICONS = { all = "Interface\\Icons\\INV_Misc_Gear_01", player = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02", target = "Interface\\Icons\\Ability_Hunter_SniperShot",
    targettarget = "Interface\\Icons\\Ability_Hunter_MarkedForDeath", focus = "Interface\\Icons\\Ability_Hunter_EagleEye", focustarget = "Interface\\Icons\\Ability_TrackEverything",
    pet = "Interface\\Icons\\Ability_Hunter_BeastCall", party = "Interface\\Icons\\INV_Misc_GroupLooking",
    raid = "Interface\\Icons\\INV_Misc_GroupNeedMore", partypet = "Interface\\Icons\\Ability_Hunter_BeastTaming", boss = "Interface\\Icons\\INV_Misc_Head_Dragon_01" }
PG.picked, PG.more = "player", false

-------------------------------------------------------------------------------
-- The samples
-------------------------------------------------------------------------------
local page
-- Made once for a kind (i: the i-th of them), drawn again after every choice.
local function sample(kind, i)
    local key = i > 1 and kind .. i or kind
    local h = page.samples[key]
    if not h then
        h = SM.New(page.box, kind, i)
        page.samples[key] = h
    end
    return h
end
-- (One with more round it than the box is high is drawn smaller, all of it: nothing of it is cut off.)
local function fill(h)
    local p, size = h.draw, ns.unitFrames.ScaleFor(nil, 1, h.draw.kind)
    h:SetScale(1)
    local _, high = SM.Put(h, size, true)
    local _, _, over, under = ns.auraArea.Room(h.areas)
    local whole = high + math.max(over, ns.frameDraw.Over(p) * p:GetScale()) + math.max(under, ns.frameDraw.Under(p) * p:GetScale()) + 12
    local k = math.min(1, page.box:GetHeight() / whole)
    if k < 1 then
        h:SetScale(k)
        SM.Put(h, size, true)
    end
    h.k, h.off = k, (under - over) / 2
    p.unit = "player"
    if p.picture or S.PictureOf(p) ~= "none" then S.Picture(p) end
    SM.Casts(p, C.Spec(p.kind).cast)
end
-- Out of sight: nothing of them goes on running.
function PG.Rest()
    for _, h in pairs(page.samples) do
        h.draw.made = nil
        S.CastOver(h.draw)
        if h.draw.picture then Q.Picture(h.draw.picture, nil) end
    end
end
-- Side by side in the box: for "All" you and your target, for a group as many of it as there is room for, else the one.
function PG.Kinds() return PG.picked == PG.ALL and { "player", "target" } or { PG.picked } end
local function samples()
    local on, row, across = {}, {}, 0
    for _, kind in ipairs(PG.Kinds()) do
        for i = 1, SM.Many(kind) do
            local h = sample(kind, i)
            fill(h)
            local l, r = ns.auraArea.Room(h.areas)
            local own, many = h:GetWidth() * h.k, SM.Many(kind) > 1
            local wide = own + (many and (l + r) * h.k + 10 or 90)
            if i > 1 and across + wide > PG.W - 24 then break end
            row[#row + 1] = { h = h, from = across + (wide - own + (many and (l - r) * h.k or 0)) / 2 }
            across = across + wide
            on[h] = true
        end
    end
    for _, d in ipairs(row) do
        d.h:ClearAllPoints()
        d.h:SetPoint("LEFT", page.box, "LEFT", ((PG.W - 24 - across) / 2 + d.from) / d.h.k, d.h.off)
        d.h:Show()
    end
    for _, h in pairs(page.samples) do
        if not on[h] then h:Hide(); h.draw.made = nil; S.CastOver(h.draw) end
    end
end

-------------------------------------------------------------------------------
-- The choices
-------------------------------------------------------------------------------
-- The lines for what's picked now: { label, options = { { value, words, tip } }, get, set, tip } or { label (or none), ticks = { { label, tip, get, set } } }.
-- (Pure but for the saved choices: the tests read it.)
function PG.Rows()
    local out = {}
    if PG.picked == PG.ALL then
        for _, d in ipairs(ns.style.CHOICES) do out[#out + 1] = { key = d.key, label = d.label, options = d.options(), get = d.get, set = d.set } end
        local UF, modes, which = ns.unitFrames, {}, {}
        for i, m in ipairs(UF.TEXT_MODES) do modes[i] = { m, UF.TEXT_NAMES[m] } end
        out[#out + 1] = { key = "text", label = "Numbers", tip = "For every unit frame. One frame's own: on its page, under More.", options = modes, get = UF.TextMode, set = UF.SetText }
        for i, k in ipairs(C.KINDS) do which[i] = PG.ShowTick(k.key, k.label) end
        out[#out + 1] = { label = "Frames", ticks = which }
        for _, row in ipairs(PG.GameRows()) do out[#out + 1] = row end
        out[#out + 1] = { ticks = { { key = "lock", label = "Lock them where they are", tip = "No handles in Flow Edit Mode: nothing of Flow Unit Frames moves. Also /flow frames lock and unlock.",
            get = UF.Locked, set = UF.SetLocked } } }
        return out
    end
    local kind, ticks = PG.picked, nil
    for _, f in ipairs(C.FIELDS) do
        if C.Used(kind, f) and (PG.more or not C.Behind(kind, f)) then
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
-- Does one kind of frame stand?
function PG.ShowTick(kind, label)
    local UF = ns.unitFrames
    return { key = "show", of = kind, label = label, tip = "This one of Flow's frames. Unticked, the game's own stays.",
        get = function() return UF.Shows(kind) end, set = function(on) UF.SetShows(kind, on) end }
end
-- What of the game's goes while Flow's are used.
function PG.GameRows()
    local UF = ns.unitFrames
    return { { ticks = { { key = "hidegame", label = "Hide the game's own", tip = "While Flow's are used, the game's own go, each only where Flow's stands in for it. Unticked, or with Flow's off, they're back as they were.",
        get = UF.StockHidden, set = UF.SetStockHidden } } } }
end
-- The line of ticks over the sample: this frame, all of them, and what the samples show (the ones on the screen in Flow Edit Mode too).
function PG.Ticks()
    local UF = ns.unitFrames
    local out = {
        { key = "frames", label = "Use these unit frames", tip = "Flow's own frames, each that's ticked. Click one to target it, right-click for its menu; your click casts work on them. Not checked in game yet.",
          get = UF.Enabled, set = UF.SetEnabled },
        { key = "casting", label = "Casting", tip = "Shows every sample casting that has a cast bar. In Flow Edit Mode the frames on your screen too.", get = function() return SM.casting end, set = SM.SetCasting },
        { key = "full", label = "Full of buffs and debuffs", tip = "As many as each may show, so you see the room they take. Unticked, a few. In Flow Edit Mode the frames on your screen too.",
          get = function() return SM.full end, set = SM.SetFull },
    }
    if PG.picked ~= PG.ALL then table.insert(out, 1, PG.ShowTick(PG.picked, "Show this frame")) end
    return out
end

function PG.Note()
    if PG.picked ~= PG.ALL and C.Get(PG.picked, "buffs") ~= "off" and C.Get(PG.picked, "buffWhich") == "watch" and #ns.frameActs.Gives() == 0 then
        return "You know no buff for others yet, so none stands there."
    end
    return PG.NOTE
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
-- Pure: a row of ticks, each in its place: onto the next line where there's no room left. -> { { x, line } }, how many lines
function PG.Flow(widths, from, room)
    local out, x, line = {}, from, 1
    for i, w in ipairs(widths) do
        if x > from and x + w > room then x, line = from, line + 1 end
        out[i] = { x, line }
        x = x + w
    end
    return out, line
end
local function flow(row)
    local widths = {}
    for i, d in ipairs(row.ticks) do widths[i] = wide(d.label) end
    return PG.Flow(widths, row.label and 11 + PG.LABEL or 11, PG.W - 8)
end
local function ticked(row, y)
    local at, lines = flow(row)
    for i, d in ipairs(row.ticks) do
        local c = part(false)
        c.def, c.option = d, nil
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", at[i][1], -(y + (at[i][2] - 1) * PG.ROW) + 2)
        c:Put(d.label, wide(d.label), d.get(), { d.label, d.tip })
    end
    return lines
end
-- How many lines all of these take.
function PG.Lines(rows)
    local n = 0
    for _, row in ipairs(rows) do n = n + (row.ticks and select(2, flow(row)) or 1) end
    return n
end
function PG.Tabs()
    local list = { { key = PG.ALL, name = "All", icon = PG.ICONS.all } }
    for _, k in ipairs(C.KINDS) do list[#list + 1] = { key = k.key, name = k.tab, icon = PG.ICONS[k.key], dim = not ns.unitFrames.Shows(k.key) } end
    page.tabs:Put(list, PG.W - 24)
end
function PG.Fill()
    if not page then return end
    page.radios.n, page.ticks.n = 0, 0
    PG.Tabs()
    ticked({ ticks = PG.Ticks() }, PG.TAB_H + 8)
    local rows = PG.Rows()
    local high = math.max(PG.BOX_LEAST, math.min(PG.BOX_H, PG.H - PG.BOX_Y - 10 - PG.Lines(rows) * PG.ROW - PG.FOOT))
    page.box:SetHeight(high)
    samples()
    local y, n = PG.BOX_Y + high + 10, 0
    for _, row in ipairs(rows) do
        local lines = 1
        if row.label and row.ticks then
            n = n + 1
            local l = words(n)
            l:ClearAllPoints()
            l:SetPoint("TOPLEFT", 14, -y - 3)
            l:SetText(row.label)
        end
        if row.ticks then lines = ticked(row, y)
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
        y = y + lines * PG.ROW
    end
    for i = n + 1, #page.labels do page.labels[i]:Hide() end
    for _, pool in ipairs({ page.radios, page.ticks }) do for i = pool.n + 1, #pool do pool[i]:Hide() end end
    local own = PG.picked ~= PG.ALL
    page.moreButton:SetShown(own); page.reset:SetShown(own); page.copy:SetShown(own)
    page.first:SetShown(not own); page.settings:SetShown(not own)
    page.moreButton:SetText(PG.more and "Less" or "More")
    page.tabs:Choose(PG.picked)
    page.note:SetText(PG.Note())
end
-- Which one it can be made like: every other.
function PG.CopyRows()
    local kind = PG.picked
    local rows = { { title = true, text = C.Kind(kind).label .. ": as" } }
    for _, k in ipairs(C.KINDS) do
        if k.key ~= kind then rows[#rows + 1] = { kind = "copy", from = k.key, text = k.label, func = function() C.Copy(k.key, kind); PG.Fill() end } end
    end
    return rows
end
-- (All of them at once, and no way back: so it asks.)
function PG.FirstRows()
    return { { title = true, text = "All of them back to their first places and sizes?" },
        { kind = "reset", text = "Yes, all of them", func = function() ns.unitFrames.Reset(); PG.Fill() end } }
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
    page.tabs = ns.ui.Tabs(page, { height = PG.TAB_H, tint = function() return ns.theme.muted end, onClick = function(tab) PG.Pick(tab.key) end,
        onEnter = function(tab) if page.tabs.level ~= "name" then ns.Tip(tab, "ANCHOR_BOTTOM"); GameTooltip:SetText(tab.item.name); GameTooltip:Show() end end,
        onLeave = function() GameTooltip:Hide() end })
    page.tabs:SetPoint("TOPLEFT", 12, -2)
    page.tabs:SetSize(PG.W - 24, PG.TAB_H)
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
    page.copy = ns.theme.PanelButton(page, "Copy from", 90, 20)
    page.copy:SetPoint("LEFT", page.reset, "RIGHT", 6, 0)
    page.copy:SetScript("OnClick", function() ns.menu:Open(PG.CopyRows()) end)
    ns.TipOnHover(page.copy, { "Copy from", "This frame gets all the choices of another one. Its place and size stay." })
    page.first = ns.theme.PanelButton(page, "First places", 90, 20)
    page.first:SetPoint("BOTTOMLEFT", 12, 10)
    page.first:SetScript("OnClick", function() ns.menu:Open(PG.FirstRows()) end)
    ns.TipOnHover(page.first, { "First places", "Every frame back where it was at first, in its first size. It asks once more." })
    page.settings = ns.theme.PanelButton(page, "Flow Settings", 100, 20)
    page.settings:SetPoint("LEFT", page.first, "RIGHT", 6, 0)
    page.settings:SetScript("OnClick", function() ns.settings:OpenFor("unitframes") end)
    ns.TipOnHover(page.settings, { "Flow Settings", "At Flow Unit Frames." })
    page.note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    page.note:SetPoint("BOTTOMRIGHT", -PG.CORNER, 14)
    page.note:SetText(PG.NOTE)
    page:SetScript("OnHide", PG.Rest)
    return page
end
function PG.Shown() return page ~= nil and page:IsVisible() end
function PG.Open(kind)
    if kind == PG.ALL or C.Kind(kind) then PG.picked = kind end
    ns.plateThreat.sample.Show(true, "units")
end
ns.style.OnChange(function() if PG.Shown() then PG.Fill() end end)
