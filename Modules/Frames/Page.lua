-------------------------------------------------------------------------------
-- Flow - Frames/Page.lua
-- (Flow Unit Frames) The page for the unit frames: the tab Unit frames of Flow HUD (EditPanes.lua).
-- Pick a frame at the top, see it below with made-up numbers, change it there: "We want some very basic, simple options that the
-- people pick." The rest is under More. "All" is what every bar of Flow's has in common, the nameplates' too (UI/Style.lua), and what
-- is one for all the frames: which ones stand, the game's own, lock them, back to their default places.
--
-- It draws what Frames/Choices.lua and ns.style.CHOICES list: a choice more there is a row more here.
-- The samples: Frames/Sample.lua. The lines: ns.ui.ChoiceLines.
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
PG.ROW = 20                              -- a line of choices
PG.ALL = "all"
PG.CORNER = 104                          -- kept clear at a page's lower right: Flow HUD's Done, or Move them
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
    local wide, high = SM.Put(h, size, true)
    local l, r, over, under = ns.auraArea.Room(h.areas)
    local pl, pr, pt, pb = ns.auraArea.Past(h.areas)                -- (a row longer than the frame: in sight too)
    over, under = math.max(over, pt), math.max(under, pb)
    local whole = high + math.max(over, ns.frameDraw.Over(p) * p:GetScale()) + math.max(under, ns.frameDraw.Under(p) * p:GetScale()) + 12
    local k = math.min(1, page.box:GetHeight() / whole, (PG.W - 48) / (wide + math.max(l, pl) + math.max(r, pr)))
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
    page.lines:Forget()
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
        -- (One by itself that has a cast bar: as it is, and casting beside it. With the crests: one of each side.)
        local alone = PG.picked ~= PG.ALL
        local cast = alone and C.Spec(kind).cast
        for i = 1, math.max(SM.Many(kind), alone and (cast or C.Spec(kind).crest) and 2 or 1) do
            local h = sample(kind, i)
            h.draw.always = cast and i == 2 or nil
            h.draw.nth = alone and C.Spec(kind).crest and i or nil
            fill(h)
            local l, r = ns.auraArea.Room(h.areas)
            local pl, pr = ns.auraArea.Past(h.areas)
            l, r = math.max(l, pl), math.max(r, pr)
            local own, many = h:GetWidth() * h.k, SM.Many(kind) > 1 or pl + pr > 0
            local wide = own + (many and (l + r) * h.k + 10 or 64)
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
-- (Pure but for the saved choices: the tests read it.) card: which of PG.Cards() it's in.
PG.ALL_CARDS = { { key = "bars", title = "Bars", col = 1 }, { key = "words", title = "Name and numbers", col = 1 },
    { key = "frames", title = "Which ones", col = 2 }, { key = "game", title = "Hide WoW's", col = 2 }, { key = "auras", title = "Buffs and debuffs", col = 2 } }
function PG.Cards() return PG.picked == PG.ALL and PG.ALL_CARDS or C.CARDS end
function PG.Rows()
    local out = {}
    if PG.picked == PG.ALL then
        for _, row in ipairs(ns.bars.Choices(function() return page end)) do row.card = "bars"; out[#out + 1] = row end        -- (how they're filled)
        for _, d in ipairs(ns.style.CHOICES) do
            out[#out + 1] = { key = d.key, label = d.label, options = d.options(), get = d.get, set = d.set, card = d.key == "font" and "words" or d.key == "times" and "auras" or "bars" }
        end
        local UF, NT, which, tones = ns.unitFrames, ns.nameTone, {}, {}
        for i, d in ipairs(NT.CHOICES) do tones[i] = { d.key, d.label, d.tip } end
        out[#out + 1] = { key = "names", label = "Name's colour", tip = "The nameplates' too. A name that stands in the health bar stays white.", options = tones, get = NT.Choice,
            set = function(k) ns.style.Set("names", k) end, card = "words" }
        out[#out + 1] = { key = "text", label = "Health as", ticks = ns.barParts.NumberTicks(UF.TextMode, UF.SetText), card = "words" }
        out[#out + 1] = { key = "powerText", label = "Power as", ticks = ns.barParts.NumberTicks(UF.PowerMode, UF.SetPower), card = "words" }
        for i, k in ipairs(C.KINDS) do which[i] = PG.ShowTick(k.key, k.label) end
        out[#out + 1] = { label = "Frames", ticks = which, card = "frames", said = true }
        for _, row in ipairs(PG.GameRows()) do row.card, row.said = "game", true; out[#out + 1] = row end
        out[#out + 1] = { card = "frames", ticks = { { key = "lock", label = "Lock them where they are", tip = "No handles in Flow Edit Mode: nothing of Flow Unit Frames moves. Also /flow frames lock and unlock.",
            get = UF.Locked, set = UF.SetLocked } } }
        return out
    end
    local kind, ticks = PG.picked, {}              -- ticks: a card's line of them
    for _, f in ipairs(C.FIELDS) do
        if C.Used(kind, f) and (PG.more or not C.Behind(kind, f)) then
            local function get() return C.Get(kind, f.key) end
            local function set(v) C.Set(kind, f.key, v) end
            local card = C.CardOf(f)
            if f.options == C.NUMBERS then out[#out + 1] = { key = f.key, label = f.label, ticks = ns.barParts.NumberTicks(get, set), card = card }
            elseif f.options == C.ON then
                if not ticks[card] then ticks[card] = {}; out[#out + 1] = { ticks = ticks[card], card = card } end
                table.insert(ticks[card], { key = f.key, label = f.label, tip = f.tip, get = get, set = set })
            else
                local label, tip = C.Say(kind, f)
                out[#out + 1] = { key = f.key, label = label, tip = tip, options = C.Options(kind, f), get = get, set = set, own = C.Own(kind, f), under = f.area ~= nil, card = card }
            end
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
    return { { label = "Hide WoW's", ticks = ns.frameHide.Ticks() } }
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

-- Over the sample: what the numbers of its size are. "It said like 184 or something", and the frame in Flow Edit Mode was 240 wide (Frames/Corner.lua).
function PG.Size()
    local h = PG.picked ~= PG.ALL and page and page.samples[PG.picked]
    return h and h.draw.layout and ns.frameCorner.Say(h.draw.lay, C.Spec(PG.picked)) or ""
end
-- What of the numbers you ticked a sample has no room for.
function PG.Less()
    for _, h in pairs(page and page.samples or {}) do
        local less = h.draw.less or h.draw.lacks
        if h:IsShown() and less then return "Too narrow here for " .. less .. (h.draw.less and "." or " of its power.") end
    end
end
function PG.Note()
    local less = PG.Less()
    if less then return less end
    if PG.picked ~= PG.ALL and C.Get(PG.picked, "buffs") ~= "off" and C.Get(PG.picked, "buffWhich") == "watch" and #ns.frameActs.Gives() == 0 then
        return "You know no buff for others yet, so none stands there."
    end
    return PG.NOTE
end

function PG.Tabs()
    local list = { { key = PG.ALL, name = "All", icon = PG.ICONS.all } }
    for _, k in ipairs(C.KINDS) do list[#list + 1] = { key = k.key, name = k.tab, icon = PG.ICONS[k.key], dim = not ns.unitFrames.Shows(k.key) } end
    page.tabs:Put(list, PG.W - 24)
end
function PG.Fill()
    if not page then return end
    ns.unitFrames.Carry()
    local lines, rows = page.lines, PG.Rows()
    lines:Begin()
    PG.Tabs()
    lines:Draw({ { ticks = PG.Ticks() } }, PG.TAB_H + 8)
    local high = math.max(PG.BOX_LEAST, math.min(PG.BOX_H, PG.H - PG.BOX_Y - 10 - lines:CardsHigh(rows, PG.Cards()) - PG.FOOT))
    page.box:SetHeight(high)
    samples()
    lines:Cards(rows, PG.Cards(), PG.BOX_Y + high + 10)
    lines:End()
    local own = PG.picked ~= PG.ALL
    page.moreButton:SetShown(own); page.reset:SetShown(own); page.copy:SetShown(own)
    page.undo:SetShown(own and PG.before[PG.picked] ~= nil)
    page.first:SetShown(not own)
    page.moreButton:SetText(PG.more and "Less" or "More")
    page.tabs:Choose(PG.picked)
    page.size:SetText(PG.Size())
    page.note:SetText(PG.Note())
end
-- Which one it can be made like: every other.
function PG.CopyRows()
    local kind = PG.picked
    local rows = { { title = true, text = C.Kind(kind).label .. ": as" } }
    for _, k in ipairs(C.KINDS) do
        if k.key ~= kind then rows[#rows + 1] = { kind = "copy", from = k.key, text = k.label, func = function() PG.Remember(kind); C.Copy(k.key, kind); PG.Fill() end } end
    end
    return rows
end
-- (26.53.227) "As it came" took every choice of a frame away at one click. It says what goes and asks, and Undo brings all of it back until
-- the window is closed; so it does after Copy from.
PG.before = {}                           -- kind -> what it was, before the last of these
function PG.Remember(kind) PG.before[kind] = { look = C.Take(kind), sizes = ns.unitFrames.Sizes(kind) } end
function PG.Undo()
    local kind = PG.picked
    local was = PG.before[kind]
    if not was then return false end
    PG.before[kind] = nil
    C.Give(kind, was.look)
    ns.unitFrames.SetSizes(was.sizes)
    PG.Fill()
    return true
end
function PG.Closed() PG.before = {} end
function PG.ResetRows()
    local kind = PG.picked
    return { { title = true, text = "Reset " .. C.Kind(kind).tab .. "?" },
        { label = true, text = "Its size, colours and everything else you chose for it go back to Flow's default." },
        { label = true, text = "Its place stays." },
        { kind = "reset", text = "Yes, reset it", func = function()
            PG.Remember(kind)
            C.Reset(kind)
            local none = {}
            for unit in pairs(PG.before[kind].sizes) do none[unit] = false end
            ns.unitFrames.SetSizes(none)
            PG.Fill()
        end } }
end
-- (All of them at once, and no way back: so it asks.)
function PG.FirstRows()
    return { { title = true, text = "All of them back to their default places and sizes?" },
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
    page.samples = {}
    page.lines = ns.ui.ChoiceLines(page, { width = PG.W, row = PG.ROW, again = function() PG.Fill() end })
    page.radios, page.ticks = page.lines.radios, page.lines.ticks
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
    page.size = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    page.size:SetPoint("TOPRIGHT", -14, -PG.TAB_H - 12)
    page.moreButton = ns.theme.PanelButton(page, "More", 70, 20)
    page.moreButton:SetPoint("BOTTOMLEFT", 12, 10)
    page.moreButton:SetScript("OnClick", function() PG.more = not PG.more; PG.Fill() end)
    ns.TipOnHover(page.moreButton, { "More", "The rest of what can be chosen for this frame." })
    page.reset = ns.theme.PanelButton(page, "Reset to default", 120, 20)
    page.reset:SetPoint("LEFT", page.moreButton, "RIGHT", 6, 0)
    page.reset:SetScript("OnClick", function() ns.menu:Open(PG.ResetRows()) end)
    ns.TipOnHover(page.reset, { "Reset to default", "Everything you chose for this frame back to Flow's default. Its place stays. It asks first." })
    page.copy = ns.theme.PanelButton(page, "Copy from", 90, 20)
    page.copy:SetPoint("LEFT", page.reset, "RIGHT", 6, 0)
    page.undo = ns.theme.PanelButton(page, "Undo", 60, 20)
    page.undo:SetPoint("LEFT", page.copy, "RIGHT", 6, 0)
    page.undo:SetScript("OnClick", function() PG.Undo() end)
    ns.TipOnHover(page.undo, { "Undo", "This frame as it was before the reset or the copy. Until you close this window." })
    page.copy:SetScript("OnClick", function() ns.menu:Open(PG.CopyRows()) end)
    ns.TipOnHover(page.copy, { "Copy from", "This frame gets all the choices of another one. Its place and size stay." })
    page.first = ns.theme.PanelButton(page, "Default places", 110, 20)
    page.first:SetPoint("BOTTOMLEFT", 12, 10)
    page.first:SetScript("OnClick", function() ns.menu:Open(PG.FirstRows()) end)
    ns.TipOnHover(page.first, { "Default places", "Every frame back to its default place and size. It asks first." })

    page.note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    page.note:SetPoint("BOTTOMRIGHT", -PG.CORNER, 14)
    page.note:SetText(PG.NOTE)
    page:SetScript("OnHide", PG.Rest)
    return page
end
function PG.Shown() return page ~= nil and page:IsVisible() end
function PG.Open(kind)
    ns.editPanes.Show("unitframes", kind)
end
-- at: whose frame was clicked, or a kind, or "all".
function PG.At(at)
    local kind = at == PG.ALL and at or C.KindOf(at)
    if kind == PG.ALL or C.Kind(kind) then PG.picked = kind end
end
ns:Register("editPane", "unitframes", { name = "Flow Unit Frames", short = "Unit frames", order = 4, icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    page = PG.Build, fill = PG.Fill, at = PG.At, follow = true })
