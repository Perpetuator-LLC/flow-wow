-- Colours used across Flow. Swap the values here to re-theme everything.

local _, ns = ...

local function rgb(hex)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255,
             tonumber(hex:sub(5, 6), 16) / 255, hex = hex }
end

-- Route colours (map lines, pins, the nav arrow, the minimap dot). The route
-- and the arrow share one colour, and it tells you the route's state:
--   Auto                epic purple   Flow chooses the zones and the quests (FocusMode.lua)
--   Shortest path       rare blue     optimised
--   Custom route        legendary orange: you picked the next step (a ^);
--                       stays until you choose Auto or Shortest again
-- Your own waypoint is green (uncommon green), its own colour so it never
-- reads as a Custom route: the arrow and a line on the map to it. Hovering a
-- ^ previews that route in orange. The step under your mouse is red.
-- Colour-blind palette (/flow settings): Okabe-Ito equivalents that stay
-- apart for the common kinds of colour blindness.
local PALETTES = {
    standard = {
        modes    = { auto = rgb("A335EE"), distance = rgb("0070DD"), custom = rgb("FF8000"), selected = rgb("FF8000") },
        proposed = rgb("FF8000"),  -- legendary orange: the route you'd follow if you pick the hovered step
        waypoint = rgb("1EFF00"),  -- uncommon green: your own waypoint (arrow, map line, Router line)
        changed  = rgb("9A9A9A"),  -- grey: your route while previewing another
        hover    = rgb("FF4A4A"),  -- red: the step under your mouse
        -- The modern arrow's colour by how close you are (Nav.lua, N.ArrowColor):
        -- grey while the step is in another zone, then red (far) through
        -- yellow to green (close), and blue once you're in its area.
        arrowAway = rgb("9EA0A8"),
        arrowFar  = rgb("FF8C1A"),  -- orange, not red: red reads as "can't", and the arrow says "go"
        arrowMid  = rgb("FFD91A"),
        arrowNear = rgb("33F24D"),
        arrowHere = rgb("4DA6FF"),
        -- The areas of the steps the arrow isn't on (AreaColors.lua picks from these): teal, yellow, pink,
        -- white, copper. None is near the route's colours, the waypoint's green or the "you're in it" blue.
        areas = { rgb("00D2BE"), rgb("FFE14D"), rgb("FF6EC7"), rgb("F2F2F2"), rgb("A8743A") },
    },
    colorblind = {
        modes    = { auto = rgb("CC79A7"), distance = rgb("0072B2"), custom = rgb("E69F00"), selected = rgb("E69F00") },
        proposed = rgb("E69F00"),
        waypoint = rgb("009E73"),  -- bluish green
        changed  = rgb("9A9A9A"),
        hover    = rgb("D55E00"),
        arrowAway = rgb("9EA0A8"),
        arrowFar  = rgb("E69F00"),  -- orange (not vermillion: red reads as "can't")
        arrowMid  = rgb("F0E442"),  -- yellow
        arrowNear = rgb("009E73"),  -- bluish green
        arrowHere = rgb("56B4E9"),  -- sky blue
        areas = { rgb("F0E442"), rgb("0072B2"), rgb("F2F2F2"), rgb("E69F00"), rgb("8C5A2B") },
    },
}

ns.theme = {
    arrow    = rgb("E69F00"),  -- orange: Flow's accent colour on panels and buttons
    user     = rgb("56B4E9"),  -- sky blue: your own waypoint
    muted    = rgb("BBBBBB"),
    good     = rgb("66FF66"),  -- green: worth doing (a dungeon run with your group)
    bad      = rgb("FF6666"),  -- red: worse than what you have (gear)
    even     = rgb("FFFF66"),  -- yellow: neither better nor worse (gear)
    flightHave = rgb("66FF66"),  -- green: a flight path you have, on the world map (MapFlights.lua;
                                 -- one you don't have yet wears kinds.flight's colour, as its route step does)
    flightCant = rgb("E8443A"),  -- red: a flight you can't take yet (one end not learned), on the world map
    -- (0.35.640) Both profession arrows, their minimap target and their map lines in one violet: "maybe we
    -- should just make both arrows match". It was near-black smoked glass under the main arrow.
    profPointer = rgb("B48CFF"),
    profSide = rgb("B48CFF"),     -- violet: the small profession arrow beside the main one (0.35.599), apart from the main arrow's orange-to-green and blue
    queued = rgb("56B4E9"),       -- sky blue: a press now is kept and cast next (the cast bar on a Flow button, 26.53.62); apart from the bar's gold for every kind of colour blindness
    batch = rgb("F2F2F2"),        -- near white: how far a whole crafting batch is, along the lower edge of the cast bar; seen on its gold and on the dark behind it
    -- (26.53.111) The two auction houses on the price chart: your own side's in Flow's orange, the neutral one in violet. Both
    -- apart from the marks on it (green, grey, blue).
    houseOwn = rgb("E69F00"),
    houseNeutral = rgb("C69BFF"),
    walked = rgb("FFD23F"),       -- warm yellow: the paths you've walked, on the world map (MapPaths.lua; 0.35.570: "more of a yellow")
    -- (26.53.170) Round a spot where two such paths cross and nobody can go from the one to the other (a bridge, a tunnel: TrailLevels.lua), the
    -- second one: pale blue, rose, sage, the next one where two such spots are close. Pale, so none reads as the route's purple, blue or orange.
    walkedOver = { rgb("9CCBE3"), rgb("E3A7A7"), rgb("B5D3A0") },
}

-- Panel skins: the look of Flow's own windows, chosen by the player and
-- kept apart from the route palettes above (a palette says what route
-- colours MEAN; a skin only says what panels look like). "classic" is
-- Flow's shipped look and stays the default: nothing in this section
-- changes a panel until the player picks the other skin.
-- "modern" is the two-grey look ported from Z-Flow (its owner's art pass,
-- 2026-12-02): window ground #17171a, cards/rows the lighter grey
-- #2e2e34, needed/sunk rows #101013, and the game's artifact gold
-- #e6cc80 as the one accent. Its depth is baked into texture files
-- (Modules/Nav/Art/Modern*.tga, made by tools/make-modern-art.py) because
-- the game draws texture files and its own fonts -- there is no CSS.
-- The sheets and their nine-slice geometry (frame slice 48 drawn at
-- 0.5, card slice 32 at 0.5, button cap 32 at 0.5) are Z-Flow's
-- UI/Kit/Skin.lua plan, carried over unchanged in the data below;
-- panels that want the frame/card/button sheets can plan from it the
-- same way. This PR wires the title sheet and the ground sheet, which
-- are the two every panel already draws.
local ART = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\"
ns.theme.SKINS = {
    classic = {
        bar = { 0.11, 0.09, 0.06, 0.92 },   -- the dark bar itself (also Flow's buttons on WoW's windows)
    },
    modern = {
        bar = { 0.133, 0.133, 0.133, 1 },   -- #222222, the title strip's flat tone
        accent = rgb("E6CC80"),             -- artifact gold, the skin's one accent
        ground = { 0.09, 0.09, 0.102, 0.92 },   -- #17171a
        surface = { 0.180, 0.180, 0.204, 1 },   -- #2e2e34, cards and rows
        sunk = { 0.063, 0.063, 0.075, 1 },      -- #101013, needed / not-ready rows
        art = {
            frame = { tex = "ModernFrame", texSize = 256, slice = 48, scale = 0.5, out = 8, band = 12, radius = 10 },
            title = { tex = "ModernTitle", texW = 256, texH = 64 },
            card = { tex = "ModernCard", texSize = 128, slice = 32, scale = 0.5 },
            button = { tex = "ModernButton", texW = 128, texH = 64, cap = 32, scale = 0.5, down = "ModernButtonDown" },
            ground = { tex = "ModernGround" },
        },
    },
}
ns.theme.skin = "classic"
ns.theme.BAR = { 0.11, 0.09, 0.06, 0.92 }   -- the current skin's bar (classic values; UseSkin rewrites)

-- A list in blocks (Flow Quest Log's zones): one shade, then the other, over the panel's ground. And the line that holds blocks together.
ns.theme.BANDS = { { 0, 0, 0, 0.28 }, { 1, 1, 1, 0.055 } }
ns.theme.BRACKET = { 0.62, 0.56, 0.42, 0.85 }
-- (26.53.167) A heading that opens like a drawer (UI/Drawer.lua): its bar, the panel under it and the line that ends it, one
-- warm tint in three strengths over whatever ground the window has.
-- (26.53.239) A card of choices on a page (UI/ChoiceLines.lua): a little lighter than the window, no edge.
ns.theme.CARD = { 1, 1, 1, 0.05 }
ns.theme.DRAWER = { lid = { 0.95, 0.80, 0.50, 0.20 }, panel = { 0.95, 0.80, 0.50, 0.10 }, edge = { 0.95, 0.80, 0.50, 0.40 } }

-- Weak registries so UseSkin can repaint what is already on screen, the
-- way UsePalette recolours live references.
ns.theme._bars = setmetatable({}, { __mode = "k" })
ns.theme._grounds = setmetatable({}, { __mode = "k" })

-- The game path of one skin art file, or nil under the classic skin.
function ns.theme:SkinArt(what)
    local s = self.SKINS[self.skin or "classic"]
    if not (s and s.art and s.art[what]) then return nil end
    return ART .. s.art[what].tex
end

function ns.theme:ModernSkin() return self.skin == "modern" end

-- Paints one title bar's bg and accent for the current skin. The modern
-- title sheet is drawn whole across the bar (it is a gradient strip
-- with the gold hairline baked into its foot), so the accent edge is
-- the sheet's own and the separate accent strip hides.
local function paintBar(theme, h)
    local s = theme.SKINS[theme.skin or "classic"] or theme.SKINS.classic
    local titleArt = theme:SkinArt("title")
    if titleArt then
        h.bg:SetTexture(titleArt)
        h.bg:SetVertexColor(1, 1, 1, 1)
    else
        h.bg:SetColorTexture(s.bar[1], s.bar[2], s.bar[3], s.bar[4])
    end
    local a = s.accent or theme.arrow
    h.accent:SetColorTexture(a[1], a[2], a[3], 1)
    if titleArt then h.accent:Hide() else h.accent:Show() end
end

-- Paints a panel's ground texture for the current skin, keeping the
-- alpha the panel asked for. Under classic this is exactly the colour
-- panels painted for themselves before (0.05, 0.05, 0.08); the call
-- sites in the panels pass their own alpha through unchanged.
function ns.theme:PaintGround(tex, alpha)
    self._grounds[tex] = alpha or 0.95
    local groundArt = self:SkinArt("ground")
    if groundArt then
        tex:SetTexture(groundArt)
        tex:SetVertexColor(1, 1, 1, alpha or 0.95)
    else
        -- (the modern skin tinted it; back to plain, or the ground would be drawn see-through)
        tex:SetVertexColor(1, 1, 1, 1)
        tex:SetColorTexture(0.05, 0.05, 0.08, alpha or 0.95)
    end
    return tex
end

-- Chooses the panel skin and repaints every bar and ground already
-- drawn. Saved as ns.db.skin by SetSkin; restored on load below.
function ns.theme:UseSkin(name)
    local s = self.SKINS[name]
    if s then self.skin = name else self.skin = "classic" end
    local bar = self.SKINS.classic.bar
    if s and s.bar then bar = s.bar end
    self.BAR[1], self.BAR[2], self.BAR[3], self.BAR[4] = bar[1], bar[2], bar[3], bar[4]
    for h in pairs(self._bars) do paintBar(self, h) end
    for tex, alpha in pairs(self._grounds) do self:PaintGround(tex, alpha) end
end

function ns.theme:SetSkin(name)
    if ns.db then
        if name == "modern" then ns.db.skin = "modern" else ns.db.skin = nil end
    end
    self:UseSkin(name)
end

-- Flow's panel title bar, the brand on every Flow panel (Flow Tracker, Flow
-- Router, Flow Seller): a dark bar with the orange accent down its left edge,
-- an icon and the title in gold. One recipe, so the panels can't drift apart.
-- Under the modern skin the bar is the baked title sheet and the accent
-- strip hides (see paintBar). frameType "Button" when the bar is clickable.
-- Returns the bar with .bg, .accent, .icon and .text (the title).
-- A plain game-style button with words, `h` tall (22 unless given). 26.51.38: one for the panels that each made
-- their own (Party, PartyHelp, NewSpell, Setup, AskClaude: 22; ButtonsSituations, EditPanes: 20).
-- (26.52.1) Its words never run past its edges: a step smaller, else cut with "..." and whole on hover
-- (Modules/TextFit.lua, which also fits every other button in a Flow window when the window shows).
function ns.theme.PanelButton(parent, text, w, h)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    b:SetText(text)
    if ns.textFit then ns.textFit.Watch(b) end
    return b
end

ns.theme.TITLE_H = 24
function ns.theme:TitleBar(parent, title, icon, frameType)
    local h = CreateFrame(frameType or "Frame", nil, parent)
    h.flowTitleBar = true
    h:SetHeight(self.TITLE_H)
    h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT")
    h.bg = h:CreateTexture(nil, "BACKGROUND"); h.bg:SetAllPoints()
    h.accent = h:CreateTexture(nil, "BORDER")
    h.accent:SetPoint("TOPLEFT"); h.accent:SetPoint("BOTTOMLEFT"); h.accent:SetWidth(4)
    paintBar(self, h)
    self._bars[h] = true
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(16, 16); h.icon:SetPoint("LEFT", 9, 0)
    if icon then h.icon:SetTexture(icon) end
    h.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.text:SetPoint("LEFT", h.icon, "RIGHT", 6, 0)
    h.text:SetText(title or "")
    -- (0.35.987) Every title given, so a self-test can check each view is in the Flow menu's Windows.
    self.titles = self.titles or {}
    if type(title) == "string" and title ~= "" then self.titles[title] = true end
    -- (0.35.1019) A view whose settings live on it gets a cog beside its title, and a right-click on the bar does the
    -- same: its own menu (26.53.210, S:OpenFor). A bar that's a button has clicks
    -- of its own: it opens the menu in its OnClick.
    local S = ns.settings
    local home = S and S.HomeOfTitle and type(title) == "string" and S.HomeOfTitle(title)
    if home then
        local cog = CreateFrame("Button", nil, h)
        cog:SetSize(14, 14)
        cog:SetPoint("LEFT", h.text, "RIGHT", 6, 0)
        cog:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
        cog:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton", "ADD")
        cog:SetScript("OnClick", function() S:OpenFor(home) end)
        cog:SetScript("OnEnter", function(b)
            ns.Tip(b, "ANCHOR_RIGHT", GameTooltip)
            GameTooltip:SetText(title .. ": its settings")
            GameTooltip:AddLine("Click, or right-click the title bar.", 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end)
        cog:SetScript("OnLeave", function() GameTooltip:Hide() end)
        h.settingsCog, h.settingsHome = cog, home
        if frameType ~= "Button" then
            -- (The window takes the click, not the bar: the bar is lifted over its contents, and would take the clicks of
            -- what stands on it, and the window's own drag.)
            parent:HookScript("OnMouseUp", function(_, button)
                if button == "RightButton" and h:IsVisible() and h:IsMouseOver() then S:OpenFor(home) end
            end)
        end
    end
    -- (0.35.817) A panel with a title bar is a Flow window: it stacks whole above or
    -- under the others (Modules/Windows.lua).
    if ns.windows then ns.windows.FromTitleBar(parent) end
    return h
end

local function set(self, k, c)
    if self[k] then
        self[k][1], self[k][2], self[k][3], self[k].hex = c[1], c[2], c[3], c.hex
    else
        self[k] = { c[1], c[2], c[3], hex = c.hex }
    end
end

-- Colour of a route state ("auto", "distance", "custom") in the current palette:
-- menus and the map list colour their labels with it.
function ns.theme:ModeColor(mode)
    local p = PALETTES[self.palette or "standard"]
    return p.modes[mode] or p.modes.distance
end
function ns.theme:ModeText(mode, text) return "|cff" .. self:ModeColor(mode).hex .. text .. "|r" end

-- How an on/off button on the map looks (0.35.489: "I'd like to see some
-- consistency across those buttons. Maybe the border just goes gray, and when
-- it's on it goes to whatever that color is now, blue for shortest, purple for
-- most XP, orange for a custom route"). The three by the map (Flow Router, the
-- route's lines, flight masters) each had a look of their own, and all three
-- kept a coloured border when off.
--   on: in the route's colour, border, picture and a tint behind it
--   off: grey, border and picture, on the plain dark
-- Pure. c: the route's colour. -> { bg = {r,g,b}, edge = {r,g,b,a}, ink = {r,g,b}, on }
ns.theme.OFF_GREY = 0.5
function ns.theme.ToggleLook(on, hot, c)
    c = c or { 1, 1, 1 }
    if on then
        return { on = true, bg = { c[1] * 0.25, c[2] * 0.25, c[3] * 0.25 }, edge = { c[1], c[2], c[3], hot and 1 or 0.85 },
                 ink = { c[1], c[2], c[3] } }
    end
    local g = ns.theme.OFF_GREY
    return { on = false, bg = { 0.05, 0.05, 0.08 }, edge = { g, g, g, hot and 0.9 or 0.6 }, ink = { g, g, g } }
end

-- Route colour from the order mode (call after the mode changes).
function ns.theme:UpdateRoute()
    local p = PALETTES[self.palette or "standard"]
    local mode = ns.db and ns.db.nav and ns.xpValue and ns.xpValue:Mode() or "distance"   -- (26.52.101: Custom route as soon as you changed it)
    local obj = ns.Get and ns:Get("routeObjective", mode)
    local PF = ns.profFocus   -- (professions mode: the professions' violet)
    set(self, "route", (PF and PF.On() and self.profPointer) or p.modes[mode] or (obj and obj.color) or p.modes.distance)
    self.current = self.route  -- older name
end

-- Copies a palette's colours into ns.theme (the tables are shared, so code
-- that kept a reference sees the change too).
function ns.theme:UsePalette(name)
    local p = PALETTES[name] or PALETTES.standard
    self.palette = PALETTES[name] and name or "standard"
    for k, c in pairs(p) do if k ~= "modes" and k ~= "areas" then set(self, k, c) end end
    self.areas = p.areas
    self:UpdateRoute()
end
ns.theme:UsePalette("standard")

function ns.theme:ColorBlind() return self.palette == "colorblind" end
function ns.theme:SetColorBlind(on)
    ns.db.colorblind = on and true or false
    self:UsePalette(on and "colorblind" or "standard")
    if ns.mapOverlay and ns.mapOverlay.Redraw then pcall(ns.mapOverlay.Redraw, ns.mapOverlay) end
end

ns:OnLoad(function(saved)
    ns.theme:UsePalette(saved.colorblind and "colorblind" or "standard")
    if saved.skin == "modern" then ns.theme:UseSkin("modern") else ns.theme:UseSkin("classic") end
end)

-- Step types on the route: a colour AND an icon each, so colour is never
-- the only cue. (Quests yellow, dailies blue, kills red were chosen by the
-- player; the rest are picked to stay apart from those.)
local R = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
ns.theme.kinds = {
    accept       = { color = rgb("F0E442"), icon = "Interface\\GossipFrame\\AvailableQuestIcon", label = "Accept quest" },
    turnin       = { color = rgb("FFD100"), icon = "Interface\\GossipFrame\\ActiveQuestIcon", label = "Turn in" },
    daily        = { color = rgb("4DA6FF"), icon = "Interface\\GossipFrame\\AvailableQuestIcon", label = "Daily quest" },
    kill         = { color = rgb("E8443A"), icon = R .. "8", label = "Kill" },
    collect      = { color = rgb("E69F00"), icon = R .. "3", label = "Collect (drops)" },
    use          = { color = rgb("C8A165"), icon = "Interface\\Icons\\INV_Misc_Gear_01", label = "Use / click" },
    talk         = { color = rgb("8FD694"), icon = "Interface\\GossipFrame\\GossipGossipIcon", label = "Talk to" },
    proftrainer  = { color = rgb("B07CFF"), icon = "Interface\\GossipFrame\\TrainerGossipIcon", label = "Profession trainer" },
    classtrainer = { color = rgb("2EC4B6"), icon = "Interface\\GossipFrame\\TrainerGossipIcon", label = "Class trainer" },
    merchant     = { color = rgb("D4AF37"), icon = "Interface\\GossipFrame\\VendorGossipIcon", label = "Merchant" },
    hearth       = { color = rgb("E0E0E0"), icon = "Interface\\Icons\\INV_Misc_Rune_01", label = "Hearthstone" },
    flight       = { color = rgb("7FD1FF"), icon = "Interface\\GossipFrame\\TaxiGossipIcon", label = "Flight path to learn" },
    skill        = { color = rgb("57C785"), icon = "Interface\\Icons\\Trade_Fishing", label = "Skill-up" },
    gather       = { color = rgb("B5651D"), icon = "Interface\\Icons\\Trade_Mining", label = "Gather (mine, herbs)" },
    craft        = { color = rgb("CFCFCF"), icon = "Interface\\Icons\\Trade_BlackSmithing", label = "Craft / smelt" },
    waypoint     = { color = rgb("56B4E9"), icon = "Interface\\Minimap\\MinimapArrow", label = "Your waypoint" },
    party        = { color = rgb("56B4E9"), icon = "Interface\\FriendsFrame\\UI-Toast-FriendOnlineIcon", label = "Party route" },
}

-- Progress reads as a path, where you are -> where you're going: "9 -> 66",
-- never "9/66". ProgressText rewrites the game's "0/7 Murloc slain".
function ns.Progress(have, need) return tostring(have) .. " -> " .. tostring(need) end
function ns.ProgressText(text)
    if type(text) ~= "string" then return text end
    return (text:gsub("(%d+)%s*/%s*(%d+)", "%1 -> %2"))
end

-------------------------------------------------------------------------------
-- Flow's logo (0.35.827): three gold currents meeting in one arrow, picked by the
-- player from four candidates (art/logo-candidates: the big pictures and how this
-- 64x64 TGA was made). On whatever stands for Flow itself: its button on the world
-- map, its minimap button, the Flow Tracker's and Flow Router's title bars, the
-- add-on list. The other views keep an icon of what they are about.
-------------------------------------------------------------------------------
ns.theme.LOGO = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\FlowLogo"

-- A round icon: the picture masked to a circle (or, on a client without masks, its edges
-- trimmed). (0.35.833) Once masked, the game names the texture by its mask ("mask40"), not
-- by the file it shows, so anything that asks which picture an icon shows (a self-test, a
-- diagnostics line) can't tell from GetTexture: the file is kept on the texture, and
-- ns.theme.IconFile reads it back.
ns.theme.ROUND_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
function ns.theme.RoundIcon(tex, file, mask)
    tex:SetTexture(file)
    tex.flowFile = file
    local masked = tex.SetMask and pcall(tex.SetMask, tex, mask or ns.theme.ROUND_MASK) or false
    if not masked then tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    tex.masked = masked and true or false
    return tex.masked
end
-- Pure: which picture a texture shows, as GetTexture names an unmasked one (a path or a file
-- number). A masked one reads by its mask, "mask" and a number: then the file it was given.
function ns.theme.IconFile(tex)
    if not (tex and tex.GetTexture) then return nil end
    local got = tex:GetTexture()
    if type(got) == "string" and got:find("^mask%d+$") and tex.flowFile ~= nil then
        return tex.flowFile, true
    end
    return got, false
end

-------------------------------------------------------------------------------
-- A blue glow while the mouse is over one of Flow's square buttons (0.35.381:
-- "as the user hovers over Flow flight masters or Flow route it doesn't
-- really highlight that well ... it should give it a nice glow, like the game
-- does, in blue"). Drawn on the button's highlight layer, so the game shows
-- and hides it with the mouse and nothing needs redrawing: a soft halo round
-- the button, a faint wash inside it, and a bright edge.
--   ns.theme:HoverGlow(button) -> the glow's parts (button.hoverGlow)
-------------------------------------------------------------------------------
ns.theme.GLOW = { 0.35, 0.65, 1 }
ns.theme.GLOW_HALO = 1.9   -- the halo's size, in button widths
function ns.theme:HoverGlow(b)
    if not (b and b.CreateTexture) then return nil end
    if b.hoverGlow then return b.hoverGlow end
    local c = self.GLOW
    local g = {}
    g.halo = b:CreateTexture(nil, "HIGHLIGHT")
    g.halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    g.halo:SetBlendMode("ADD")
    g.halo:SetVertexColor(c[1], c[2], c[3], 0.9)
    g.halo:SetPoint("CENTER")
    g.wash = b:CreateTexture(nil, "HIGHLIGHT")
    g.wash:SetAllPoints()
    g.wash:SetBlendMode("ADD")
    g.wash:SetColorTexture(c[1], c[2], c[3], 0.16)
    g.edge = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                           { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "HIGHLIGHT")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(1.5) else t:SetWidth(1.5) end
        t:SetColorTexture(c[1], c[2], c[3], 1)
        g.edge[i] = t
    end
    function g.Size()
        local w, h = b:GetWidth(), b:GetHeight()
        g.halo:SetSize(w * ns.theme.GLOW_HALO, h * ns.theme.GLOW_HALO)
    end
    g.Size()
    b:HookScript("OnSizeChanged", g.Size)
    b.hoverGlow = g
    return g
end
