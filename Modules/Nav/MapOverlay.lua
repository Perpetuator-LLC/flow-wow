-- World map overlay: your route as numbered checkpoints and lines.
--   checkpoint label: "3 [9]" = 3rd step, quest level 9; "!2 [8]" = 2nd quest pickup
--   colours (Theme.lua): the route and arrow colour shows the order mode
--     (purple = Auto, blue = Shortest path, orange = your Custom route); hovering a ^ shows only
--     the route you'd follow, in legendary orange. Your own waypoint is a
--     green line and (o) of its own. /flow settings has a colour-blind palette.
--   The step you're heading to (route step 1) has a white ring, the rest black.
--   Click a step: open it. The ^ in the Flow Router: go there first.
--   The "Clean trail" look (MapTrail.lua, a Flow Settings tick) draws this
--   same route the Z-Flow way instead: dashes for the legs, numbered discs
--   for the steps, a gold X on the step you're heading to. Nothing about
--   the route changes -- only how the legs and pins below are drawn.

local _, ns = ...
local M = {}
ns.mapOverlay = M

-- The trail's `live` flag: false = your next step (the arrow's colour, by
-- its distance), nil = a plain route leg (its own colour). Written out:
-- `x and false or nil` is always nil in Lua, which kept the next step's
-- trail in the route colour (0.35.127).
function M.LegLive(first, alpha)
    if first and alpha == nil then return false end
    return nil
end

local host           -- frame on the map canvas holding lines
local lines, pins = {}, {}
local nLines, nPins = 0, 0
local previewKey, hoverKey
-- Pointing at a step in a list (the Flow Router's rows, the Flow Tracker):
-- the map shows that step alone, between the step before and the one after
-- (drawSolo). Pointing at a pin on the map itself doesn't: the pins stay.
local hoverSolo = false
local focusKey, focusUntil = nil, 0   -- a step opened from the tracker / arrow menu
-- (26.52.64) A step that isn't on the route, shown while its line in a list is pointed at (alone, as a row's
-- step is) or held by a click (over the route): where your professions send you (ProfTarget.lua). A plan entry
-- ({ goal, point }), found by its goal's key.
local offStop
-- (26.53.61) Pointing at something with no place to show is a state of its own, not "pointing at nothing": "Fishing has
-- nothing known, and it still shows the route, so it looks like those are the fishing spots". While it is, the map has
-- nothing of Flow's on it but these words, which say why; off it, everything is back. nowhere: no place is known at all
-- (then the minimap is cleared too); false: they're on another map. Every way of pointing ends here, with words or none.
M.none = nil
ns:Register("testAside", "pointed at, no place", { of = function() return M end, none = { "none" } })
local function setNone(text, nowhere)
    M.none = text
    if ns.minimapPin then ns.minimapPin:SetEmpty(text ~= nil and nowhere ~= false) end
end

local function theme() return ns.theme end

-- The clean-trail look (MapTrail.lua): Z-Flow's drawing of this same
-- route -- dashes for legs, numbered discs for pins, a gold X on the
-- step you're heading to. Read at draw time (MapTrail loads after this
-- file); the route itself is worked out exactly the same either way.
local function trailOn() return ns.mapTrail ~= nil and ns.mapTrail.On() end

-- "Point the arrow here": your own waypoint at this step (the arrow goes there
-- first; the planned route stays as it is and carries on after).
local function canvas()
    if not WorldMapFrame then return nil end
    if WorldMapFrame.GetCanvas then return WorldMapFrame:GetCanvas() end
    return WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
end

local function canvasScale()
    local sc = WorldMapFrame.ScrollContainer
    return (sc and sc.GetCanvasScale and sc:GetCanvasScale()) or 1
end

-- Position (0-1) of a route point on the map being shown.
local function toMap(pt, mapID)
    if not pt then return nil end
    if pt.map == mapID and pt.x then return pt.x, pt.y end
    if pt.wx and pt.cont and C_Map.GetMapPosFromWorldPos and CreateVector2D then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, pt.cont, CreateVector2D(pt.wx, pt.wy), mapID)
        if ok and pos then
            local x, y = pos:GetXY()
            if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then return x, y end
        end
    end
end
-- pt: the spot shown, when it isn't the step's own (a herb's mark: 26.53.42).
function M.PointHere(goal, pt)
    if not (goal and ns.waypoint) then return end
    pt = pt or ns.nav:Spot(goal)   -- (the same spot the arrow and the step card use)
    local map, x, y = pt and pt.map, pt and pt.x, pt and pt.y
    if pt and not (map and x) then map = map or (ns.nav:PlayerPos() or {}).map; x, y = toMap(pt, map) end
    if map and x then ns.waypoint:Set(map, x, y, goal.text or goal.title) end
end
-- The same, wherever it falls: beside the map too (x or y under 0 or over 1).
-- For a line that leaves the map towards a step in the next zone.
local function toMapRaw(pt, mapID)
    if not pt then return nil end
    if pt.map == mapID and pt.x then return pt.x, pt.y end
    if pt.wx and pt.cont and C_Map.GetMapPosFromWorldPos and CreateVector2D then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, pt.cont, CreateVector2D(pt.wx, pt.wy), mapID)
        if ok and pos then
            local x, y = pos:GetXY()
            if x and y then return x, y end
        end
    end
end

-- Route lines and pins live one frame strata above the map, so the map's own
-- objects (lake, town art, other pins) can't cover them; frame levels alone
-- weren't enough. The map's scroll area still clips them to the map.
local STRATA = { "BACKGROUND", "LOW", "MEDIUM", "HIGH", "DIALOG", "FULLSCREEN", "FULLSCREEN_DIALOG" }
local function aboveMap()
    local s = WorldMapFrame:GetFrameStrata()
    for i, name in ipairs(STRATA) do
        if name == s then return STRATA[math.min(i + 1, #STRATA)] end
    end
    return "DIALOG"
end

-- The step you're heading to (set by pin, recoloured by keepUp) and the
-- arrow's colour (arrowColor, below); declared here for pin().
local targetPin, arrowColor
-- A colour as one number, to tell whether it changed (0.35.489). The route's
-- colour is ONE table that's written into when the order changes (Theme.lua),
-- so "is it the same table" said nothing had changed: "all the other dots went
-- from blue to purple, but the marching ants to that item did not".
local function colKey(c)
    if not c then return nil end
    return math.floor((c[1] or 0) * 255 + 0.5) * 65536 + math.floor((c[2] or 0) * 255 + 0.5) * 256 + math.floor((c[3] or 0) * 255 + 0.5)
end
M.ColKey = colKey

local function line(c, x1, y1, x2, y2, color, alpha)
    nLines = nLines + 1
    local l = lines[nLines]
    if not l then
        l = host:CreateLine(nil, "OVERLAY")
        lines[nLines] = l
    end
    local w, h = c:GetWidth(), c:GetHeight()
    l:SetThickness(2.5 / canvasScale())  -- thin, solid, fully opaque: the exact route colour
    l:SetColorTexture(color[1], color[2], color[3], alpha or 0.9)
    l:SetStartPoint("TOPLEFT", c, x1 * w, -y1 * h)
    l:SetEndPoint("TOPLEFT", c, x2 * w, -y2 * h)
    l:Show()
end

-- target: the step you're heading to (route step 1), drawn as Flow's target
-- marker (o) with a faint white ring; the other steps have black rings.
M.TARGET_SIZE = 12          -- was 16: the heading-there pin drowned the map
M.TARGET_RING_ALPHA = 0.45
-- The step you point at: was 18, a red blot over its neighbours ("make the
-- red dot smaller, so it looks like it fills the centre of the point").
M.HOVER_SIZE = 12
-- How near the mouse must come for a step's point to answer (0.35.733). The
-- point is drawn small, but it answers across HIT_SIZE (in the pin's own
-- units), or across the game's own waypoint pin when one is on the map and is
-- bigger: "the map pin's tooltip shows up when I'm a little outside your dot,
-- yours only when I'm right on it". Now Flow's step turns red and shows its
-- tooltip as soon as the game's pin would.
M.HIT_SIZE = 30
-- Pure: the hit-rect inset (negative: outward) that makes a frame size across
-- answer across want. Never shrinks it.
function M.HitInset(size, want)
    size, want = tonumber(size), tonumber(want)
    if not (size and want) or want <= size then return 0 end
    return -(want - size) / 2
end
-- The game's waypoint pin on the world map: how wide it is on screen, or nil
-- when there's none. Looked up at most twice a second (a redraw places every
-- pin, and walking the map's pins for each would be wasted work).
local gamePinAt, gamePinSeen = -1, nil
function M.GamePinScreen()
    local now = GetTime()
    if now - gamePinAt < 0.5 then return gamePinSeen end
    gamePinAt, gamePinSeen = now, nil
    local fm = WorldMapFrame
    if not (fm and fm.EnumerateAllPins and fm:IsShown()) then return nil end
    pcall(function()
        for p in fm:EnumerateAllPins() do
            local t = p.pinTemplate
            if type(t) == "string" and t:find("Waypoint") and p:IsShown() then
                gamePinSeen = p:GetWidth() * p:GetEffectiveScale()
                M.gamePinTemplate, M.gamePinLast = t, gamePinSeen   -- (the diagnostics: the last one seen)
                return
            end
        end
    end)
    return gamePinSeen
end
-- Widen what a step's point answers to (its look stays the same size).
local function setReach(p)
    local want = M.HIT_SIZE
    local screen = M.GamePinScreen()
    local es = p:GetEffectiveScale()
    if screen and es and es > 0 then want = math.max(want, screen / es) end
    local i = M.HitInset(p:GetWidth(), want)
    p:SetHitRectInsets(i, i, i, i)
    p.reach = math.max(p:GetWidth(), want)
    M.lastReach, M.lastDrawn = p.reach, p:GetWidth()
end
M._setReach = setReach   -- (tests)

-- Shift-click a step's point: it's shared in chat, as Shift-clicking the
-- game's own map pin does (0.35.735: "regular click does the thing, Shift-
-- click, we'll share it"). The link is the game's map pin link for that
-- spot, with the step's words after it. Ctrl stays Flow's key for "more".
M.PIN_WORDS = MAP_PIN_HYPERLINK or "Map Pin Location"   -- (the game's own words for its pin link)
M.STEP_FOOTER = "Click: open it. Shift-click: share it in chat. Right-click: only this, do it first, and more."
-- Pure: what a click on a step's point does: "share", "menu" or "open".
function M.PinClickKind(button, shift)
    if shift then return "share" end
    return button == "RightButton" and "menu" or "open"
end
-- Pure: words without the codes chat won't take (colours, icons, links).
function M.Plain(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|H.-|h(.-)|h", "%1")
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end
-- Pure: the chat text for a spot on a map: the game's map pin link, then the words.
function M.ShareText(mapID, x, y, words)
    if not (mapID and x and y) then return nil end
    local link = string.format("|cffffff00|Hworldmap:%d:%d:%d|h[%s]|h|r", mapID,
        math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5), M.PIN_WORDS)
    words = M.Plain(words)
    if words ~= "" then link = link .. " " .. words end
    return link
end
-- Into the chat line you're typing, or a new one.
function M.InsertChat(text)
    if not text then return false end
    if ChatEdit_InsertLink and ChatEdit_InsertLink(text) then return true end
    if ChatFrame_OpenChat then ChatFrame_OpenChat(text); return true end
    return false
end
function M.Share(p)
    local g = p and p.stop and p.stop.goal
    local mapID = WorldMapFrame and WorldMapFrame.GetMapID and WorldMapFrame:GetMapID()
    local text = g and M.ShareText(mapID, p.fx, p.fy, g.text or g.title)
    return M.InsertChat(text)
end
-- A step point's tooltip; again when Ctrl goes down or up, so holding it
-- shows the details at once (every mob and its drop rate, the quest's words).
local function stepTip(self)
    ns.Tip(self, "ANCHOR_RIGHT")
    -- A disc wears no words beside it: its label (the step's type icon,
    -- number and quest level) heads its tooltip instead, so pointing at a
    -- disc says everything pointing at a pin did.
    -- (0.35.856) With its number on the route, how far, why it's there, and the other steps at the same
    -- spot (MarkTip.lua): the points of steps at one spot lie on top of each other.
    local head = (trailOn() and self.full) or nil
    local MK = ns.markTip
    if not (MK and pcall(MK.Fill, GameTooltip, self.stop.goal, { footer = M.STEP_FOOTER, head = head, spot = self.stop.point })) then
        GameTooltip:ClearLines()
        ns.nav:FillTooltip(GameTooltip, self.stop.goal, M.STEP_FOOTER, head)
    end
    GameTooltip:Show()
end
M._stepTip = stepTip   -- (tests)
-- A herb's or vein's mark, or a beast's (goal.fill: ProfDrawer.lua), isn't a step: nothing to open or hide, only its
-- profession's menu, with the arrow to point there (StepMenu.lua). point: its spot. -> true: it was one.
function M.NodeClick(goal, button, point)
    if not (goal and (goal.nearby or goal.fill)) then return false end
    if button == "RightButton" then ns.nav.OpenProfMenu({ goal = goal, point = point }) end
    return true
end
-- top: the step under your mouse (bigger, in the hover colour, on top).
-- Pure: a checkpoint's label without its quest level ("3 [9]" -> "3"), plain or coloured (QuestLevels.lua).
function M.ShortLabel(label)
    local s = tostring(label or ""):gsub(" |cff%x%x%x%x%x%x%[%d+%]|r", "")
    s = s:gsub(" %[%d+%]", "")
    return s
end
function M.NewPin(c)
        local p = CreateFrame("Button", nil, c)
        -- A small round point: dark ring + coloured dot (the portrait mask
        -- is a white circle, tinted).
        p:SetSize(11, 11)
        local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
        p.edge = p:CreateTexture(nil, "BACKGROUND")
        p.edge:SetPoint("TOPLEFT", -2, 2)
        p.edge:SetPoint("BOTTOMRIGHT", 2, -2)
        p.edge:SetTexture(CIRCLE)
        p.edge:SetVertexColor(0, 0, 0, 0.9)
        p.hole = p:CreateTexture(nil, "BORDER", nil, 1)
        p.hole:SetTexture(CIRCLE)
        p.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
        p.bg = p:CreateTexture(nil, "BORDER", nil, 2)
        p.bg:SetAllPoints()
        p.bg:SetTexture(CIRCLE)
        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        p.text:SetPoint("LEFT", p, "RIGHT", 3, 0)
        -- The clean-trail look's face: the step's number inside the disc,
        -- and the gold X's two strokes over the step you're heading to.
        p.num = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        p.num:SetPoint("CENTER", p, "CENTER", 0, 0)
        p.num:Hide()
        -- (The step you're heading to wears a gold ring on the disc's own edge, not an X over it: the X's
        -- strokes sat over the disc and the game's own pin under it fought for the tooltip.)
        -- Like a row in the Flow Router list: hover = the step's details (and
        -- it's highlighted), click = open it, right-click = menu. Previewing
        -- and changing the route is only the ^ handle in the list.
        p:SetScript("OnEnter", function(self)
            hoverKey = self.stop.goal.key
            hoverSolo = false
            M.PinPointed(hoverKey)
            ns.nav:ClickCursor(true)
            stepTip(self)
            -- Highlight in place (redrawing would move the point under the mouse).
            if trailOn() then self:SetSize(ns.mapTrail.DISC, ns.mapTrail.DISC) else self:SetSize(M.HOVER_SIZE, M.HOVER_SIZE) end
            setReach(self)
            self.edge:SetVertexColor(1, 1, 1, 1)
            if not self.raised then self:SetFrameLevel(self:GetFrameLevel() + 100); self.raised = true end
            pcall(M.Brighten, self.order)
        end)
        p:SetScript("OnLeave", function(self)
            ns.nav:ClickCursor(false)
            hoverKey = nil
            M.PinPointed(nil)
            pcall(M.Brighten, nil)
            GameTooltip:Hide()
            if trailOn() then
                self:SetSize(ns.mapTrail.DISC, ns.mapTrail.DISC)
                local rc = self.ring or { 0, 0, 0, 0.9 }
                self.edge:SetVertexColor(rc[1], rc[2], rc[3], rc[4] or 1)
            elseif self.isTarget then
                self:SetSize(M.TARGET_SIZE, M.TARGET_SIZE)                   -- faint white ring: where you're heading
                self.edge:SetVertexColor(1, 1, 1, M.TARGET_RING_ALPHA)
            else
                self:SetSize(11, 11); self.edge:SetVertexColor(0, 0, 0, 0.9)
            end
            setReach(self)
            -- (Only what OnEnter raised: a redraw since then has set its level afresh.)
            if self.raised then self:SetFrameLevel(math.max(1, self:GetFrameLevel() - 100)); self.raised = nil end
        end)
        p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        p:SetScript("OnClick", function(self, button)
            local g = self.stop.goal
            if M.PinClickKind(button, ns.hands.Shift()) == "share" then
                M.Share(self)
                return
            end
            if M.NodeClick(g, button, self.stop.point) then return end
            if button == "RightButton" then
                local items = ns.stepMenu.AddProf(ns.stepMenu.Items(g, { owner = self }), g)   -- (26.53.42: one list for every step's menu)
                items[#items + 1] = { sep = true }
                for _, it in ipairs(ns.menu:RouteItems()) do items[#items + 1] = it end
                ns.menu:Open(items)
                return
            end
            ns.nav:OpenStop(g, self)
        end)
        return p
end
local function pin(c, x, y, label, color, stop, top, target)
    nPins = nPins + 1
    local p = pins[nPins]
    if not p then p = M.NewPin(c); pins[nPins] = p end
    p.stop = stop
    p.fx, p.fy, p.raised = x, y, nil   -- (where it is on the map shown: Shift-click shares it)
    p:SetAlpha(1)
    p.isTarget, p.color = (target and not top) and true or false, color
    p:SetParent(c)
    -- The hovered step: bigger, white ring, above every other pin and line.
    -- Relative to the map canvas: fixed numbers could end up under the map's own
    -- art (lakes, towns) when the canvas itself sits at a high level.
    local base = math.min(c:GetFrameLevel() + 1000, 9000)
    p:SetFrameStrata(aboveMap())
    p:SetFrameLevel(top and base + 200 or base + 100)
    local size = top and M.HOVER_SIZE or (target and M.TARGET_SIZE or 11)
    p:SetSize(size, size)
    p.text:SetFontObject((top or target) and "GameFontNormal" or "GameFontHighlightSmall")
    p:SetScale(1 / canvasScale())
    p:ClearAllPoints()
    local s = p:GetScale()
    p:SetPoint("CENTER", c, "TOPLEFT", x * c:GetWidth() / s, -y * c:GetHeight() / s)
    p.bg:ClearAllPoints()
    p.edge:ClearAllPoints(); p.edge:SetPoint("TOPLEFT", -2, 2); p.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    if target and not top then
        -- (o), the step you're heading to: a thin, faint white ring, a dark
        -- gap, the dot in the arrow's colour. Kept small so it marks the spot
        -- without drowning the map. Every other step has a black ring.
        p.edge:ClearAllPoints(); p.edge:SetPoint("TOPLEFT", -1, 1); p.edge:SetPoint("BOTTOMRIGHT", 1, -1)
        p.edge:SetVertexColor(1, 1, 1, M.TARGET_RING_ALPHA)
        p.hole:ClearAllPoints(); p.hole:SetPoint("TOPLEFT", 0, 0); p.hole:SetPoint("BOTTOMRIGHT", 0, 0)
        p.hole:Show()
        p.bg:SetPoint("TOPLEFT", 2, -2); p.bg:SetPoint("BOTTOMRIGHT", -2, 2)
    else
        p.edge:SetVertexColor(top and 1 or 0, top and 1 or 0, top and 1 or 0, top and 1 or 0.9)
        p.hole:Hide()
        p.bg:SetAllPoints()
    end
    if target and not top then
        -- Its dot wears the arrow's colour (kept up on the map tick).
        targetPin = p
        color = arrowColor(false) or color
    end
    if trailOn() then
        -- A numbered disc instead of a labelled dot: the disc at DISC
        -- across with its number inside it, a black ring, no words beside
        -- it (the declutter pass doesn't run in this look), and -- on the
        -- step you're heading to -- the gold X over it. The disc wears
        -- the colour this pin was given, as the dot did.
        local D = ns.mapTrail.DISC
        p:SetSize(D, D)
        p.edge:ClearAllPoints(); p.edge:SetPoint("TOPLEFT", -2, 2); p.edge:SetPoint("BOTTOMRIGHT", 2, -2)
        p.ring = (target and not top) and ns.theme.arrow or nil   -- gold edge: where you're heading
        local rc = p.ring or { 0, 0, 0, 0.9 }
        p.edge:SetVertexColor(rc[1], rc[2], rc[3], rc[4] or 1)
        p.hole:Hide()
        p.bg:ClearAllPoints(); p.bg:SetAllPoints()
        p.text:Hide()
        if p.leader then p.leader:Hide() end   -- (a leader left by the labelled look)
        p.num:SetText(ns.mapTrail.Number(label) or "")
        p.num:Show()
    else
        p.num:Hide()
        p.ring = nil
        p.text:Show()
    end
    p.bg:SetVertexColor(color[1], color[2], color[3], 1)
    p.liveCol = colKey(color)
    p.text:SetText(label)
    p.full, p.short = label, M.ShortLabel(label)   -- "3 [9]" and "3" (for the declutter)
    p.top = top and true or false
    p:Show()
    setReach(p)
    return p
end
M._pin = pin   -- (tests)

-- Draws one route as a faint dotted trail through round points, like a
-- treasure map: it shows the way without covering the map. Steps on another
-- map are skipped, and the trail joins the ones on this map. Each point's
-- label carries the step's type icon and number ("[icon] 3 [9]"). The trail
-- from you to the step you're heading to wears the arrow's colour (and the
-- step's dot too), a little stronger; the rest of the route is fainter.
-- Legs are kept from the last draw; the dots are drawn again only when you
-- move or the arrow's colour changes. The dots drift slowly toward the next
-- step, so the trail shows which way it goes (0.35.170): the game moves them
-- (a looping animation on each dot), so still nothing of Flow's runs per frame.
local legs, dots, nDots = {}, {}, 0
local DOT_GAP = 12     -- screen pixels between dots
local DOT_SIZE = 4     -- screen pixels across
local DOT_CLEAR = 9    -- no dots this close to either end (under the steps' points)
local DOT_CYCLE = 2    -- seconds a dot takes to drift to the next dot's place (6 pixels a second)
local FIRST_ALPHA, REST_ALPHA = 0.8, 0.45
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- Does the trail move? Yes, unless you turned it off ("Path moves along the
-- route") or Flow is in lite mode.
function M.PathMoves()
    if ns.Lite and ns.Lite() then return false end
    return ns.db.nav.pathMotion ~= false
end

-- "Path opacity" (Flow Settings, /flow map opacity): 0.1 to 1. The default,
-- 0.5, is the look the trail always had (the leg to your next step at 0.8,
-- the rest at 0.45); 1 doubles that, up to fully solid.
M.PATH_ALPHA = 0.5
function M.PathAlpha()
    local v = tonumber(ns.db.nav.pathAlpha) or M.PATH_ALPHA
    return math.max(0.1, math.min(1, v))
end
function M:SetPathAlpha(v)
    v = math.max(0.1, math.min(1, tonumber(v) or M.PATH_ALPHA))
    ns.db.nav.pathAlpha = v
    M.PathChanged()
    return v
end
-- A leg's own alpha under your setting (pure: the tests pass both).
function M.LegAlpha(alpha, setting)
    return math.max(0.05, math.min(1, (alpha or 1) * (setting or M.PATH_ALPHA) / M.PATH_ALPHA))
end

-- The arrow's colour right now (Nav sets it each time it turns the arrow),
-- for the trail to where it points: the route's first step (waypoint false)
-- or your waypoint (true). nil: the arrow points somewhere else.
function arrowColor(waypoint)
    local N = ns.nav
    if not (N and N.arrowColor) then return nil end
    if (N.arrowWaypoint and true or false) ~= waypoint then return nil end
    return N.arrowColor
end

-- Where along a leg len long the dots go: evenly, about gap apart, none
-- within clear of either end. Also returns the step between two dots.
-- moving: the last dot is left out, because each dot drifts one step on, to
-- the next dot's place (the last of them to where that one would be).
local function dotSpots(len, gap, clear, moving)
    local out = {}
    local span = len - 2 * clear
    if span < gap * 0.5 then return out, 0 end
    local n = math.max(1, math.floor(span / gap + 0.5))
    local step = span / n
    for i = 0, moving and n - 1 or n do out[#out + 1] = clear + i * step end
    return out, step
end
M._dotSpots = dotSpots   -- (tests)

-- Lines that start at you (to the first step, to your waypoint). Between
-- route changes only these move, so the 0.5 s map tick moves just them
-- (followPlayer) instead of drawing everything again. l: a line, or nil (a
-- dotted trail: only its leg moves).
local links = { n = 0 }
local function addLink(st, l, leg)
    st.n = st.n + 1
    local k = st[st.n] or {}
    k.line, k.leg = l, leg
    st[st.n] = k
end

local function dot()
    nDots = nDots + 1
    local d = dots[nDots]
    if not d then
        d = host:CreateTexture(nil, "OVERLAY", nil, 6)
        d:SetTexture(CIRCLE)
        dots[nDots] = d
    end
    return d
end

-- A dot drifts one step (ox, oy) to the next dot's place, then starts again,
-- over and over: the trail seems to flow toward the step. The game moves it
-- (a looping Translation). No ox: it stands still.
local canDrift = true   -- false once this client refused the animation
local function drift(d, ox, oy)
    if not ox then
        if d.moving then d.ag:Stop(); d.moving = false end
        return
    end
    if not d.ag then
        local ok, err = pcall(function()
            d.ag = d:CreateAnimationGroup()
            d.ag:SetLooping("REPEAT")
            d.tr = d.ag:CreateAnimation("Translation")
            d.tr:SetDuration(DOT_CYCLE)
        end)
        if not ok then
            canDrift, d.ag = false, nil
            ns:Log("map", "the trail can't move on this client: " .. tostring(err))
            return
        end
    end
    -- The same step as before: it carries on (a redraw doesn't restart it).
    if d.moving and math.abs(d.ox - ox) < 0.01 and math.abs(d.oy - oy) < 0.01 then return end
    d.ag:Stop()
    d.tr:SetOffset(ox, oy)
    d.ox, d.oy, d.moving = ox, oy, true
    -- Started partway, by the clock: every dot is at the same point of its
    -- step, so the leg from you (drawn again as you walk) doesn't jump back.
    d.ag:Play(false, GetTime() % DOT_CYCLE)
end
M._drift = drift   -- (tests)

local function drawDots()
    local c = canvas()
    if not (c and host) then return end
    local old = nDots
    nDots = 0
    local w, h, sc = c:GetWidth(), c:GetHeight(), canvasScale()
    local gap, size, clear = DOT_GAP / sc, DOT_SIZE / sc, DOT_CLEAR / sc
    local moving = canDrift and M.PathMoves()
    local strength = M.PathAlpha()
    for _, leg in ipairs(legs) do
        local x1, y1, x2, y2 = leg[1] * w, -leg[2] * h, leg[3] * w, -leg[4] * h
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local col = M.LegColor(leg)
        local a = M.LegAlpha(leg.alpha, strength)
        if len > 0 then
            local ux, uy = dx / len, dy / len
            local spots, step = dotSpots(len, gap, clear, moving)
            for _, along in ipairs(spots) do
                if nDots >= 600 then break end
                local d = dot()
                -- Only what changed is set again (size, colour, showing).
                if d.size ~= size then d:SetSize(size, size); d.size = size end
                local ck = colKey(col)
                if d.a ~= a or d.ck ~= ck then d:SetVertexColor(col[1], col[2], col[3], a); d.a, d.ck = a, ck end
                d:ClearAllPoints()
                d:SetPoint("CENTER", c, "TOPLEFT", x1 + ux * along, y1 + uy * along)
                if not d.on then d:Show(); d.on = true end
                if moving then drift(d, ux * step, uy * step) else drift(d) end
            end
        end
    end
    for i = nDots + 1, old do dots[i]:Hide(); dots[i].on = false; drift(dots[i]) end
end

-- Every dot off the map: the clean-trail look draws dashes over the same legs instead, and before this
-- the dots drawn while it was off stayed up, frozen, beside the dashes until /reload.
local function hideDots()
    for i = 1, nDots do dots[i]:Hide(); dots[i].on = false; drift(dots[i]) end
    nDots = 0
end
-- (tests) How many dots are up.
M._DotCount = function()
    local n = 0
    for i = 1, #dots do if dots[i].on then n = n + 1 end end
    return n
end

-- Pointing at a step's point (or a zone's mark): the trail into it and out of
-- it shows stronger (0.35.503: "if I'm hovering on the 3, those two should
-- become more prominent"). Only the dots are drawn again: the point under the
-- mouse stays where it is.
M.HOT_ALPHA = 1.6
-- A leg's colour: the hover red while its step is pointed at on the map (0.35.721), else the arrow's colour
-- when the arrow points its way, else its own. (Both looks use it: the dots here, the dashes in MapTrail.lua.)
function M.LegColor(leg)
    if leg.hot then return theme().hover end
    if leg.live ~= nil then
        local col = arrowColor(leg.live)
        if col then return col end
    end
    return leg.color
end
-- Pure: is this stretch of the trail one that comes into or leaves id?
function M.LegHot(leg, id)
    return id ~= nil and id ~= 0 and leg ~= nil and (leg.to == id or leg.from == id)
end
-- (0.35.721) "If I hover over the dots ... it would be nice to see the in and out just kind of change to the
-- red, just like that dot is the red." Pointing at a step's point on the map (not a Flow Router row: that
-- stays as it is) turns the trail into it and out of it the hover red too (leg.hot, M.LegColor).
function M.Brighten(id)
    M.hotId = id   -- (kept: a redraw builds the legs again, M.ApplyHot puts it back on them)
    local any = false
    for _, leg in ipairs(legs) do
        local base = leg.base or leg.alpha
        local hot = M.LegHot(leg, id)
        local want = hot and M.HOT_ALPHA or base
        if leg.alpha ~= want or (leg.hot or false) ~= hot then leg.base, leg.alpha, leg.hot, any = base, want, hot or nil, true end
    end
    if any then
        -- Only the path is drawn again (dashes or dots), never the pins: a full redraw hid and re-laid the
        -- pin under the mouse, so it left and entered at once and the tooltips flashed.
        if M._DrawTrail then pcall(M._DrawTrail) else pcall(drawDots) end
    end
    return any
end
M._Legs = function() return legs end

-- The map closed: the dots stop drifting (they start again at the next draw).
function M.StopDots()
    for i = 1, #dots do drift(dots[i]) end
end

-- "Path opacity" or "Path moves" changed: the trail is drawn again if the map is open.
function M.PathChanged()
    if WorldMapFrame and WorldMapFrame:IsShown() then
        if trailOn() then pcall(M.Redraw, M, true) else pcall(drawDots) end
    end
end
-- "Clean trail on the world map" turned on or off: everything is drawn again if the map is open, as the
-- look changes the pins and labels too, not only the path. (PathChanged drew only the dots, so turning
-- the look off left the dashes and discs up.)
-- (0.35.716) Is the world map open? Its own function, so a test can stand in for it: standing in for
-- WorldMapFrame:IsShown (a test of PR 43 did) writes a key on the game's own frame and taints the map.
function M.MapOpen() return WorldMapFrame ~= nil and WorldMapFrame:IsShown() and true or false end
function M.LookChanged()
    if M.MapOpen() then pcall(M.Redraw, M) end
end
-- Timed apart from the redraws so /flow perf shows it.
local drawDotsTimed = ns.perf.Wrap("world map (route dots)", drawDots)

-- The legs, drawn: the drifting dots, or -- the clean-trail look on --
-- MapTrail's still dashes over these same legs (and its dashes hidden
-- again when the look is off, so the two never draw at once).
-- The step pointed at (M.Brighten), on the legs as they are now: a redraw made them again.
function M.ApplyHot()
    local id = M.hotId
    if not id then return end
    for _, leg in ipairs(legs) do
        if M.LegHot(leg, id) and not leg.hot then
            leg.base = leg.base or leg.alpha
            leg.alpha, leg.hot = M.HOT_ALPHA, true
        end
    end
end
local function drawTrail()
    pcall(M.ApplyHot)
    if trailOn() then
        hideDots()
        if ns.mapTrail then ns.mapTrail.Draw(canvas(), legs) end
    else
        if ns.mapTrail then ns.mapTrail:Hide() end
        drawDots()
    end
end
M._DrawTrail = drawTrail   -- (tests)

-- A step you put at the top (the ^ handle, "Add to my custom route"). The route
-- is planned from it, so it's step 1 and wears the (o) like any first step;
-- no other mark. It stays first until it's done or you click its (o).
function M.IsChosen(key)
    return ns.picks.Is(key)
end

-- Areas: a step that's a whole area (mobs to kill, things to loot, a farm step) shows the ground where its mobs live,
-- under the lines, instead of only the one point the route passes. Whose are drawn: MapAreas.lua.
-- (26.53.37) As regions, as the game draws a quest's area: "it just shows the dot circles of where to go, and I'd like
-- it if those showed the whole regions." Each spot was a see-through disc of its own, so an area was a heap of
-- circles. Now each patch (AreaShapes.lua, the minimap's) is one filled outline, more solid where mobs stand thick,
-- and the spots in it are MobSpots.lua's dots. Three things make one:
--   fills   the strips it's filled with, pictures only (the game can't draw a filled shape)
--   lines   its outline
--   blobs   a button at each spot, not drawn, for the mouse: a frame over a whole region would take every click and
--           right-click on that part of the game's map. A spot alone in its region is drawn by its button: a round one.
local blobs, nBlobs = {}, 0
local fills, nFills = {}, 0
local drawn, nDrawn = {}, 0   -- the regions drawn, a step each: { goal, color, alpha, from, to (its fills), blobFrom, blobTo }
local AREA_YARDS = 45                       -- same radius as the arrow's ring (Nav.lua)
local function blobRadius(c, mapID)
    local w
    if C_Map.GetMapWorldSize then
        local ok, width = pcall(C_Map.GetMapWorldSize, mapID)
        if ok then w = width end
    end
    local frac = (w and w > 0) and (AREA_YARDS / w) or 0.015
    return math.max(6, math.min(frac * c:GetWidth(), 60))
end
-- How solid a region is where mobs stand thin, and its border: the one pointed at in a list (lit), the step the arrow
-- leads to (plain), a later step (faint), any other while one is pointed at (dim). HOT: under the mouse. Where they
-- stand thick there's as much again on top (SH.Weight).
M.AREA_LEVELS = { lit = { 0.26, 0.95 }, plain = { 0.18, 0.9 }, faint = { 0.08, 0.6 }, dim = { 0.05, 0.35 } }
M.AREA_HOT, M.AREA_FADE = 0.32, 0.5
M.AREA_FILLS = 1500      -- strips at most, all the regions together
M.AREA_ROWS = 120        -- ... and one outline's
M.AREA_JOIN = 24         -- pixels on screen: spots nearer than this can't be told apart, so they're one region
M.AREA_LONE = 12         -- pixels on screen: at least this far round a step's only spot (its pin covers the middle)
M.drawnAreas = {}   -- the steps whose areas are on the map now
-- Lights the areas of these steps ({ step's entry }, n of them: AreaTip.lua) and fades the rest; n = 0: as they were.
local function lightBlobs(found, n)
    for i = 1, nDrawn do
        local d = drawn[i]
        local on = false
        for k = 1, n do
            local e = found[k]
            for j = 1, e.members and #e.members or 1 do
                local g = e.members and e.members[j] or e.goal
                on = on or g == d.goal or g.key == d.goal.key
            end
        end
        local col, times = d.color, on and M.AREA_HOT / d.alpha or n > 0 and M.AREA_FADE or 1
        d.times = times
        for j = d.from, d.to do
            local t = fills[j]
            t.now = t.alpha * times
            t:SetColorTexture(col[1], col[2], col[3], t.now)
        end
        for j = d.blobFrom, d.blobTo do blobs[j].tex:SetVertexColor(col[1], col[2], col[3], blobs[j].alpha * times) end
    end
end
M._Areas = function() return drawn, nDrawn, fills, nFills, blobs, nBlobs end   -- (tests)
local onlyMe = { {} }
-- Hovering a disc: every area under the mouse lights up, and the tooltip says
-- which step it is and what you need there (Loot Stringy Wolf Meat 9/66);
-- with several over each other, each one (AreaTip.lua).
local function blobEnter(self)
    local AT = ns.areaTip
    local footer = "Click: open it. Right-click: menu."
    local okU, found, _, n = pcall(AT.MapUnder, self)
    if not okU or n == 0 then onlyMe[1].goal = self.goal; found, n = onlyMe, 1 end
    lightBlobs(found, n)
    self.under, self.first = M.UnderKey(found, n), nil
    ns.Tip(self, "ANCHOR_CURSOR")
    M.WatchDisc(self)
    if n > 1 then
        local okF, first = pcall(AT.FillMap, GameTooltip, self, "Click: open the first. Right-click: its menu.")
        if okF and first then
            self.first = first
            GameTooltip:Show()
            return
        end
    end
    -- (0.35.856: its number, how far, why, and the other steps there: MarkTip.lua.)
    local MK = ns.markTip
    if not (MK and pcall(MK.Fill, GameTooltip, self.goal, { footer = footer, head = self.label and ("|cffffffff" .. self.label .. "|r") or nil })) then
        GameTooltip:ClearLines()
        GameTooltip:AddLine(string.format("|cffffffff%s|r  %s", self.label or "", self.goal.text or self.goal.title or ""), nil, nil, nil, true)
        ns.nav:FillTooltip(GameTooltip, self.goal, footer)
    end
    GameTooltip:Show()
end
-- Ctrl pressed or let go over a step (its point or its area): its tooltip
-- again, with or without the details.
function M.CtrlChanged()
    if not (GameTooltip and GameTooltip:IsShown()) then return false end
    for i = 1, nPins do
        local p = pins[i]
        if p and p:IsShown() and p.stop and GameTooltip:IsOwned(p) then stepTip(p); return true end
    end
    for i = 1, nBlobs do
        local b = blobs[i]
        if b and b:IsShown() and GameTooltip:IsOwned(b) then blobEnter(b); return true end
    end
    return false
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key == "LCTRL" or key == "RCTRL" then pcall(M.CtrlChanged) end
end)
-- What tells one set of areas under the mouse from another.
function M.UnderKey(found, n)
    local s = ""
    for i = 1, n do s = s .. tostring(found[i].goal.key) .. ";" end
    return s
end
-- The mouse moved on within a disc, onto or off another step's area: the tooltip follows.
M.BLOB_LOOK = 0.15
local blobWatch = CreateFrame("Frame")
blobWatch:Hide()
ns.perf.SetOnUpdate(blobWatch, function(self, elapsed)
    self.wait = (self.wait or 0) - (elapsed or 0)
    if self.wait > 0 then return end
    self.wait = M.BLOB_LOOK
    local b = self.disc
    if not (b and b:IsVisible() and GameTooltip:IsOwned(b)) then self:Hide() return end
    local ok, found, _, n = pcall(ns.areaTip.MapUnder, b)
    if ok and n > 0 and M.UnderKey(found, n) ~= b.under then blobEnter(b) end
end)
function M.WatchDisc(b) blobWatch.disc = b; blobWatch:Show() end
-- (26.53.37) The same for a dot in an area (MobSpots.lua): its region lights, and a click does what one beside it does.
function M.DotEnter(dot)
    local okU, found, _, n = pcall(ns.areaTip.MapUnder, dot)
    if not okU or n == 0 then onlyMe[1].goal = dot.goal; found, n = onlyMe, 1 end
    lightBlobs(found, n)
end
function M.DotLeave() lightBlobs(nil, 0) end
local function blobLeave(self)
    blobWatch:Hide()
    lightBlobs(nil, 0)
    self.under, self.first = nil, nil
    GameTooltip:Hide()
end
local function blobClick(self, button)
    local g = self.first or self.goal
    if M.NodeClick(g, button) then return end
    if button == "RightButton" then
        ns.menu:Open(ns.stepMenu.AddProf(ns.stepMenu.Items(g, { owner = self }), g))
        return
    end
    ns.nav:OpenStop(g, self)
end
M.DotClick = blobClick

-- Convex hull (monotone chain) of {x, y} points, counter-clockwise.
local function hull(p)
    table.sort(p, function(a, b) return a[1] < b[1] or (a[1] == b[1] and a[2] < b[2]) end)
    if #p < 3 then return p end
    local function cross(o, a, b) return (a[1] - o[1]) * (b[2] - o[2]) - (a[2] - o[2]) * (b[1] - o[1]) end
    local lower, upper = {}, {}
    for i = 1, #p do
        while #lower >= 2 and cross(lower[#lower - 1], lower[#lower], p[i]) <= 0 do lower[#lower] = nil end
        lower[#lower + 1] = p[i]
    end
    for i = #p, 1, -1 do
        while #upper >= 2 and cross(upper[#upper - 1], upper[#upper], p[i]) <= 0 do upper[#upper] = nil end
        upper[#upper + 1] = p[i]
    end
    lower[#lower] = nil; upper[#upper] = nil
    for _, q in ipairs(upper) do lower[#lower + 1] = q end
    return lower
end

-- Spawn points (pixels) -> groups of points that lie close together, each
-- its own patch of ground with its own border.
local function clusters(pts, gap)
    local group, out = {}, {}
    local function find(i) while group[i] ~= i do i = group[i] end return i end
    for i = 1, #pts do group[i] = i end
    for i = 1, #pts do
        for j = i + 1, #pts do
            local dx, dy = pts[i][1] - pts[j][1], pts[i][2] - pts[j][2]
            if dx * dx + dy * dy < gap * gap then group[find(i)] = find(j) end
        end
    end
    local byRoot = {}
    for i = 1, #pts do
        local r = find(i)
        if not byRoot[r] then byRoot[r] = {}; out[#out + 1] = byRoot[r] end
        table.insert(byRoot[r], pts[i])
    end
    return out
end
M._hull, M._clusters = hull, clusters  -- (tests)
-- (0.35.986) For MobSpots.lua: the frame its pins sit on, and the map's own lines and positions.
M.Host = function() return host end
M._line, M._toMapRaw = line, toMapRaw
M._OffStop = function() return offStop end   -- (tests)
M._Pins = function() return pins, nPins end

-- The patch the route actually goes to: the group holding the point nearest
-- the route's spot for this step (all of them when there's no route spot).
local function routePatch(groups, rx, ry)
    if not rx then return nil end
    local best, bestD
    for gi, group in ipairs(groups) do
        for _, p in ipairs(group) do
            local d = (p[1] - rx) ^ 2 + (p[2] - ry) ^ 2
            if not bestD or d < bestD then best, bestD = gi, d end
        end
    end
    return best
end
M._routePatch = routePatch  -- (tests)

-- An area's shape on this map, in 0-1 map positions: discs = its spots, x1, y1, x2, y2...; lone[i]: spot i is a region
-- by itself; edges = x1, y1, x2, y2 per border piece; fills = { { rows = strips (SH.Strips), weight = nil for the ground,
-- else how thick the group on it stands } }; n regions. Working it out is the slow part (grouping up to 80 spawns, then a
-- hull over 12 points round each), so it's kept per step and map and only worked out again when its spawns, its route
-- spot, the map or how far it's joined at this zoom change. Shapes not drawn in a full redraw are dropped, but for the
-- last few you pointed at (shapesWarm): going up and down a list works each one out once.
local shapes, shapesNext = {}, {}
local shapesWarm, nWarm = {}, 0
M.SHAPES_WARM = 60   -- kept beside the ones drawn (then all of them are let go)
M._shapeBuilds = 0   -- (tests)
-- (26.53.55) Opening the map, or turning it to another zone, worked every area out in that one frame (50 to 97 ms with all the
-- rest). A redraw spends M.SHAPES_MS on new shapes; the areas left over come a moment later, all at once, worked out a few ms a
-- frame (shapesSoon). The route's lines and points never wait for them.
M.SHAPES_MS = 3
-- (26.53.66) And their strips: hundreds of them put in place at once were a long frame by themselves. After this many new
-- ones a redraw leaves the areas that are left to the next frame; the ones there stay as they are, so it only adds.
M.FILLS_NEW, M.fillsSet = 300, 0
local shapesReady = {}               -- worked out between two redraws, for the next
local shapesOwed, shapesSpent = nil, 0   -- during a redraw: { { goal, routePt, allPatches } } left for later, and ms spent (nil: work out all)
local shapesJob
local lonePt = {}    -- (a step with one place: its only spot, for the length of a call)
local function areaShape(c, mapID, goal, routePt, allPatches, keep)
    keep = keep or shapesNext
    local SH = ns.areaShapes
    local r, scale = blobRadius(c, mapID), canvasScale()
    local w, h = c:GetWidth(), c:GetHeight()
    local pts = goal.area and goal.points or nil
    if not (pts and pts[1]) then lonePt[1] = routePt or goal.points and goal.points[1]; pts = lonePt end
    local n, sum = #pts, 0
    for _, pt in ipairs(pts) do sum = sum + (pt.x or pt.wx or 0) * 7 + (pt.y or pt.wy or 0) end
    if n == 1 then r = math.max(r, M.AREA_LONE / scale) end
    local rx, ry = toMap(routePt, mapID)
    local join, fine = SH.Join(r, M.AREA_JOIN / scale), math.max(1, math.floor(scale))
    local key = goal.key .. (allPatches and "|all|" or "|") .. tostring(mapID)
    local s = shapesNext[key] or shapesReady[key] or shapes[key] or shapesWarm[key]
    if s and s.n == n and s.sum == sum and s.r == r and s.w == w and s.h == h and s.join == join and s.fine == fine
        and (allPatches or (s.rx == rx and s.ry == ry)) then
        keep[key] = s
        return s
    end
    if shapesOwed and shapesSpent >= M.SHAPES_MS then
        shapesOwed[#shapesOwed + 1] = { goal, routePt, allPatches }
        if s and s.w == w and s.h == h then keep[key] = s return s end   -- (as it was drawn last, till then)
        return nil
    end
    local t0 = shapesOwed and debugprofilestop() or 0
    M._shapeBuilds = M._shapeBuilds + 1
    local all = {}
    for _, pt in ipairs(pts) do
        local x, y = toMap(pt, mapID)
        if x then all[#all + 1] = { x * w, y * h } end
    end
    local regions = SH.Regions(all, r, join, goal.separate or goal.nearby or goal.fill)
    if not allPatches and rx then
        local groups = {}
        for i, region in ipairs(regions) do groups[i] = region.spots end
        local at = routePatch(groups, rx * w, ry * h)
        if at then regions = { regions[at] } end
    end
    s = { n = n, sum = sum, r = r, w = w, h = h, rx = rx, ry = ry, join = join, fine = fine, discs = {}, lone = {}, edges = {}, fills = {},
          regions = #regions }
    local function fillWith(edge, weight)
        local lo, hi = math.huge, -math.huge
        for _, v in ipairs(edge) do lo, hi = math.min(lo, v[2]), math.max(hi, v[2]) end
        local rows = SH.Strips(edge, math.max(2 / fine, (hi - lo) / M.AREA_ROWS))
        for i = 1, #rows, 2 do rows[i], rows[i + 1] = rows[i] / w, rows[i + 1] / h end
        s.fills[#s.fills + 1] = { rows = rows, weight = weight }
    end
    for _, region in ipairs(regions) do
        for _, p in ipairs(region.spots) do
            s.discs[#s.discs + 1] = p[1] / w
            s.discs[#s.discs + 1] = p[2] / h
            s.lone[#s.discs / 2] = region.n == 1
        end
        if region.n > 1 then
            fillWith(region.edge)
            for _, g in ipairs(region.thick) do fillWith(g.edge, SH.Weight(g.n)) end
        end
        local edge, e = region.edge, s.edges
        for i = 1, #edge do
            local a, b = edge[i], edge[i % #edge + 1]
            e[#e + 1], e[#e + 2], e[#e + 3], e[#e + 4] = a[1] / w, a[2] / h, b[1] / w, b[2] / h
        end
    end
    if shapesOwed then shapesSpent = shapesSpent + debugprofilestop() - t0 end
    keep[key] = s
    if allPatches then
        if shapesWarm[key] == nil then nWarm = nWarm + 1 end
        if nWarm > M.SHAPES_WARM then shapesWarm, nWarm = {}, 1 end
        shapesWarm[key] = s
    end
    return s
end
M._areaShape = areaShape   -- (tests)
-- The areas a redraw left over: worked out a few ms a frame, with the strips they'll need made, then drawn.
local function shapesSoon(c, mapID, owed)
    if shapesJob then shapesJob.Stop() end
    shapesReady = {}
    local mine
    mine = ns.perf.Spread("world map: the areas' shapes", function(rest)
        local rows = nFills
        for _, o in ipairs(owed) do
            local s = areaShape(c, mapID, o[1], o[2], o[3], shapesReady)
            rest()
            for _, f in ipairs(s and s.fills or {}) do rows = rows + #f.rows / 4 end
        end
        for i = #fills + 1, math.min(rows, M.AREA_FILLS) do
            fills[i] = host:CreateTexture(nil, "BACKGROUND")
            fills[i]:Hide()
            rest()
        end
    end, function(ok, err)
        if shapesJob == mine then shapesJob = nil end
        if not ok then M.NoteError("the areas on the map", err) end
        if WorldMapFrame:IsShown() and WorldMapFrame:GetMapID() == mapID then pcall(M.Redraw, M, true) end
        shapesReady = {}
    end)
    shapesJob = mine
end

-- A shape's strips on the map. A strip that is where it was in the last redraw is left alone: you walking redraws the map
-- every second, and only what changed is set again.
local function fill(c, rows, color, alpha)
    local w, h, ck = c:GetWidth(), c:GetHeight(), colKey(color)
    for i = 1, #rows - 3, 4 do
        if nFills >= M.AREA_FILLS then return end
        nFills = nFills + 1
        local t = fills[nFills]
        if not t then
            t = host:CreateTexture(nil, "BACKGROUND")
            fills[nFills] = t
        end
        if t.rows ~= rows or t.at ~= i or t.w ~= w or t.h ~= h then
            t.rows, t.at, t.w, t.h = rows, i, w, h
            M.fillsSet = M.fillsSet + 1
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", c, "TOPLEFT", rows[i] * w, -rows[i + 1] * h)
            t:SetPoint("BOTTOMRIGHT", c, "TOPLEFT", rows[i + 2] * w, -rows[i + 3] * h)
        end
        if t.now ~= alpha or t.ck ~= ck then
            t.now, t.ck = alpha, ck
            t:SetColorTexture(color[1], color[2], color[3], alpha)
        end
        t.alpha = alpha
        if not t.on then t.on = true; t:Show() end
    end
end

-- routePt: where the route goes for this step. Only that patch is drawn,
-- unless allPatches (the step you point at: every place its mobs live).
-- level: M.AREA_LEVELS. Its colour is the step's own (AreaColors.lua), as on the minimap; one with no colour (a step at
-- one place, one that isn't on the route) has the arrow's, or the pointed-at one's.
-- A step at one place has a small region round it, when it's the one you're on or point at.
local function drawArea(c, mapID, goal, level, label, routePt, allPatches)
    if not goal then return end
    if shapesOwed and M.fillsSet >= M.FILLS_NEW then M.moreAreas = true return end   -- (in the next frame: M.Rest)
    local strong = level == "lit" or level == "plain"
    if not (goal.area and goal.points and goal.points[1]) and not (strong and (routePt or goal.points and goal.points[1])) then return end
    local color, look = ns.areaColors.Of(goal) or (level == "lit" and theme().hover or theme().route), M.AREA_LEVELS[level]
    local s = areaShape(c, mapID, goal, routePt, allPatches)
    if not s then return end   -- (later: shapesSoon)
    local r, w, h = s.r, s.w, s.h
    local alpha = look[1]
    local discs = s.discs
    if #discs == 0 then return end
    M.drawnAreas[#M.drawnAreas + 1] = goal
    nDrawn = nDrawn + 1
    local d = drawn[nDrawn]
    if not d then d = {}; drawn[nDrawn] = d end
    d.goal, d.color, d.alpha, d.from, d.blobFrom, d.times, d.level = goal, color, alpha, nFills + 1, nBlobs + 1, 1, level
    for _, f in ipairs(s.fills) do fill(c, f.rows, color, f.weight and alpha * f.weight or alpha) end
    d.to = nFills
    for i = 1, #discs - 1, 2 do
        local x, y = discs[i], discs[i + 1]
        if nBlobs < 300 then
            nBlobs = nBlobs + 1
            local b = blobs[nBlobs]
            if not b then
                b = CreateFrame("Button", nil, host)
                b.tex = b:CreateTexture(nil, "BACKGROUND")
                b.tex:SetAllPoints()
                b.tex:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
                b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
                b:SetScript("OnEnter", blobEnter)
                b:SetScript("OnLeave", blobLeave)
                b:SetScript("OnClick", blobClick)
                blobs[nBlobs] = b
            end
            b.goal, b.label, b.alpha = goal, label, s.lone[(i + 1) / 2] and alpha or 0
            b:SetFrameStrata(host:GetFrameStrata())
            b:SetFrameLevel(host:GetFrameLevel() + (strong and 3 or 1))   -- under the route's pins
            b:SetSize(r * 2, r * 2)
            b:ClearAllPoints()
            b:SetPoint("CENTER", c, "TOPLEFT", x * w, -y * h)
            b.tex:SetVertexColor(color[1], color[2], color[3], b.alpha)
            b:Show()
        end
    end
    d.blobTo = nBlobs
    local e = s.edges
    for i = 1, #e - 3, 4 do
        line(c, e[i], e[i + 1], e[i + 2], e[i + 3], color, look[2])
    end
end


-- Map labels push each other apart instead of piling up: each label tries
-- eight places around its point (right first, then left, above, below and
-- the corners) and takes the first that doesn't cover another label or
-- point. No room with its level ("3 [9]"): just the number ("3"). No room at
-- all: the place where it overlaps least. The step you point at goes first,
-- then the route in order.
local CANDS = {   -- anchor on the label, anchor on the point, x, y
    { "LEFT", "RIGHT", 3, 0 }, { "RIGHT", "LEFT", -3, 0 }, { "BOTTOM", "TOP", 0, 2 }, { "TOP", "BOTTOM", 0, -2 },
    { "BOTTOMLEFT", "TOPRIGHT", 1, 0 }, { "TOPLEFT", "BOTTOMRIGHT", 1, 0 },
    { "BOTTOMRIGHT", "TOPLEFT", -1, 0 }, { "TOPRIGHT", "BOTTOMLEFT", -1, 0 },
}
-- Further out, when there's no room right by the point ("it gets to be a lot
-- with numbers and dots and paths: can the text float out a little further",
-- 0.35.204): the same eight places one and two steps away. A label out
-- there gets a thin line back to its point.
M.LABEL_NEAR = #CANDS
M.LABEL_STEP = 13
M.LABEL_PAD = 2      -- room kept between a label and anything else
for ring = 1, 2 do
    local g = M.LABEL_STEP * ring
    local d = math.floor(g * 0.7 + 0.5)
    for k = 1, M.LABEL_NEAR do
        local a = CANDS[k]
        local dx = a[2]:find("RIGHT") and 1 or (a[2]:find("LEFT") and -1 or 0)
        local dy = a[2]:find("TOP") and 1 or (a[2]:find("BOTTOM") and -1 or 0)
        local step = (dx ~= 0 and dy ~= 0) and d or g
        CANDS[#CANDS + 1] = { a[1], a[2], a[3] + dx * step, a[4] + dy * step }
    end
end
-- The label's box for candidate k, around a point at cx, cy of half size s.
function M.LabelBox(k, cx, cy, s, w, h)
    local a = CANDS[k]
    local lx, ly
    if a[2]:find("RIGHT") then lx = cx + s + a[3] elseif a[2]:find("LEFT") then lx = cx - s + a[3] else lx = cx + a[3] end
    if a[2]:find("TOP") then ly = cy + s + a[4] elseif a[2]:find("BOTTOM") then ly = cy - s + a[4] else ly = cy + a[4] end
    local l, b
    if a[1]:find("LEFT") then l = lx elseif a[1]:find("RIGHT") then l = lx - w else l = lx - w / 2 end
    if a[1]:find("BOTTOM") then b = ly elseif a[1]:find("TOP") then b = ly - h else b = ly - h / 2 end
    return l, b, l + w, b + h
end
local function overlap(l1, b1, r1, t1, l2, b2, r2, t2)
    local w = math.min(r1, r2) - math.max(l1, l2)
    local h = math.min(t1, t2) - math.max(b1, b2)
    return (w > 0 and h > 0) and w * h or 0
end
-- Pure: the place for one label. cx, cy, s: its point and half size; sizes:
-- { { w, h }, ... } for its texts, longest first; boxes: what's taken
-- ({ l, b, r, t } each); own: the index in boxes of its own point (never in
-- the way: every place stands clear of it). The nearest place that touches
-- nothing, the label's box grown by `pad` on every side; none: the one that
-- covers least. -> place (index into the candidates), text index, overlap.
function M.PickLabel(cx, cy, s, sizes, boxes, own, pad)
    pad = pad or M.LABEL_PAD
    local bestK, bestText, bestHit
    for ti, size in ipairs(sizes) do
        for k = 1, #CANDS do
            local l, b, r, t = M.LabelBox(k, cx, cy, s, size[1], size[2])
            local hit = 0
            for i, o in ipairs(boxes) do
                if i ~= own then hit = hit + overlap(l - pad, b - pad, r + pad, t + pad, o[1], o[2], o[3], o[4]) end
            end
            if not bestHit or hit < bestHit then bestK, bestText, bestHit = k, ti, hit end
            if hit == 0 then break end
        end
        if bestHit == 0 then break end
    end
    return bestK, bestText, bestHit
end

local function declutter()
    local list, boxes = {}, {}
    for i = 1, nPins do
        local p = pins[i]
        local cx, cy = p:GetCenter()
        if p.leader then p.leader:Hide() end
        if cx and p.full and p.full ~= "" then
            boxes[#boxes + 1] = { cx - p:GetWidth() / 2, cy - p:GetHeight() / 2, cx + p:GetWidth() / 2, cy + p:GetHeight() / 2 }
            list[#list + 1] = { p = p, cx = cx, cy = cy, s = p:GetWidth() / 2, own = #boxes }
        end
    end
    table.sort(list, function(a, b)
        if a.p.top ~= b.p.top then return a.p.top end
        if a.p.isTarget ~= b.p.isTarget then return a.p.isTarget end
        return (a.p.order or 0) < (b.p.order or 0)
    end)
    for _, e in ipairs(list) do
        local p = e.p
        local texts, sizes = { p.full, p.short }, {}
        for i, text in ipairs(texts) do
            p.text:SetText(text)
            sizes[i] = { p.text:GetStringWidth() + 2, p.text:GetStringHeight() + 1 }
        end
        local k, ti = M.PickLabel(e.cx, e.cy, e.s, sizes, boxes, e.own)
        p.text:SetText(texts[ti])
        local a = CANDS[k]
        p.text:ClearAllPoints()
        p.text:SetPoint(a[1], p, a[2], a[3], a[4])
        local l, b, r, t = M.LabelBox(k, e.cx, e.cy, e.s, sizes[ti][1], sizes[ti][2])
        boxes[#boxes + 1] = { l, b, r, t }
        -- Moved away from its point: a thin line back to it.
        if k > M.LABEL_NEAR then
            if not p.leader then
                p.leader = p:CreateLine(nil, "ARTWORK")
                p.leader:SetThickness(1)
                p.leader:SetColorTexture(1, 1, 1, 0.45)
            end
            p.leader:SetStartPoint("CENTER", p, 0, 0)
            p.leader:SetEndPoint(a[1], p.text, 0, 0)
            p.leader:Show()
        end
    end
end

-- Pure: does the map show only your own waypoint? has: one is set; on: the
-- setting; pointing: you point at a step (in a list, on the tracker, a preview).
function M.WaypointOnly(has, on, pointing)
    return (has and on and not pointing) and true or false
end

-- One step alone ("as I hover over the waypoints in the Flow Router, hide
-- all the other things and routes and show just that one objective; leave
-- the previous and the next, without their area, a little muted, so I see
-- the flow to it", 0.35.204).
-- Pure: where in the plan the step you point at is (nil: not on the route).
function M.SoloAt(plan, key)
    if not key then return nil end
    for i, s in ipairs(plan or {}) do
        if s.goal and s.goal.key == key then return i end
    end
    return nil
end
-- Pure: the steps shown with it: itself, alone (0.35.289: "I don't want to
-- see the from and to when I hover an item in the Flow Router, just that one
-- item and its areas". It showed the step before and after, muted, with the
-- lines between.)
function M.SoloStops(n, at)
    if at and at >= 1 and at <= (n or 0) then return { at } end
    return {}
end
-- (26.53.256) also: { [key] = true }, more steps shown with it: a stop of Flow Planner is several (M.PointAtSteps).
function M.SoloAlso(plan, at, also)
    local out = M.SoloStops(#(plan or {}), at)
    if not (out[1] and also) then return out end
    for i, s in ipairs(plan) do if i ~= at and s.goal and also[s.goal.key] then out[#out + 1] = i end end
    return out
end
local function drawSolo(c, mapID, plan, at, T)
    local labels = ns.nav:PlanLabels(plan)
    local pts = {}
    for _, j in ipairs(M.SoloAlso(plan, at, M.also)) do
        local s = plan[j]
        if not M.FollowsYou(s) then
            local x, y = toMap(ns.nav.LeadSpot(s), mapID)   -- (0.35.984: where the arrow goes, Nav.lua)
            if x then pts[#pts + 1] = { j = j, x = x, y = y, s = s } end
        end
    end
    -- (No lines: the step alone, with its areas.)
    for _, e in ipairs(pts) do
        local kind = ns.theme.kinds[ns.nav:StopKind(e.s.goal)]
        local icon = kind and string.format("|T%s:12:12|t", kind.icon) or ""
        if e.j == at then
            pin(c, e.x, e.y, icon .. labels[e.j], T.hover, e.s, true)
            pins[nPins].order = e.j   -- (its own number, so the trail in and out stays red)
        else   -- (another step of the same stop)
            pin(c, e.x, e.y, icon .. labels[e.j], T.hover, e.s)
            pins[nPins].order = e.j
        end
    end
end
-- (26.52.64) A step that isn't on the route (offStop), over whatever else is drawn: its area, its spots, and the
-- one to go to first as the hovered step's point, named.
local function drawOff(c, mapID, s, T)
    local g = s.goal
    if ns.mapAreas.On() then drawArea(c, mapID, g, "lit", "", s.point, true) end
    if ns.mobSpots then pcall(ns.mobSpots.Map, c, mapID, g, s, ns.areaColors.Of(g) or T.hover, M) end
    local x, y = toMap(s.point, mapID)
    if not x then return end
    local kind = ns.theme.kinds[ns.nav:StopKind(g)]
    local icon = g.icon or g.nearby and ns.nearby.ICON[g.nearby.prof] or kind and kind.icon
    pin(c, x, y, (icon and string.format("|T%s:12:12|t ", icon) or "") .. tostring(g.text or g.title or ""), T.hover, s, true)
    pins[nPins].order = nil   -- (no number on the route: no trail to brighten)
end
-- Pure: how much lower the Router's rows start when its title wraps: the
-- height past one line, and a little room under it.
M.TITLE_LINE, M.TITLE_PAD = 13, 4
function M.TitleExtra(height, line)
    line = line or M.TITLE_LINE
    if type(height) ~= "number" or height <= line * 1.4 then return 0 end
    return math.ceil(height - line) + M.TITLE_PAD
end
-- Pure: where everything under the Router's title goes, each under the one before (26.52.64: "the professions
-- thing in the flow route is kind of hovering over the text ... I thought we had something in there that would
-- move it down if the text got too long above it". Only the rows moved down: your waypoint's line and the
-- professions' stood at a fixed height, on the title's second line).
--   titleHeight: the title's words as they stand; wp, prof: whether each standing line is there; tabs: whether your
--   professions' row of tabs is (ProfDrawer.lua); drawer: how tall their open drawer is when it's kept open;
--   way: "On your way" (26.53.37, OnYourWay.lua), nil: no such section, else { rows = steps done in passing listed in it, folded }:
--   its heading stands over the professions, its rows under them; (26.53.167) all of it in one panel under the heading
--   lead: the line that names what leads the route stands over the title (RouteMode.lua RM.Lead, 26.53.195)
--   -> { wp, way, prof, tabs (nil: not there), drawer (where it opens), ways (its first row), foot (where its panel ends; nil:
--        nothing under the heading), rows } as offsets from the Router's top
M.LEAD_H = 16
M.CUSTOM_X = 146   -- where "Build a custom route" starts, after Auto and Shortest
M.TITLE_TOP, M.TITLE_GAP = 84, 5   -- the title's own offset, and the room under one line of it
M.WAY_HEAD = 18                    -- the heading of "On your way", a bar you click
M.WAY_IN = 3                       -- inside its panel, over and under what's in it
M.WAY_PAD = 7                      -- under the section, before the steps in order
function M.HeadLayout(titleHeight, wp, prof, tabs, drawer, way, lead)
    local out = {}
    local y = M.TITLE_TOP + (lead and M.LEAD_H or 0) + M.TITLE_LINE + M.TITLE_GAP + M.TitleExtra(titleHeight, M.TITLE_LINE)
    if wp then out.wp = -y; y = y + M.ROW_H end
    if way then
        y = y + M.PROF_PAD
        out.way = -y
        y = y + M.WAY_HEAD + (way.folded and 0 or M.WAY_IN)
    end
    local top = y
    if prof then
        if not way then y = y + M.PROF_PAD end
        out.prof = -y
        y = y + M.ROW_H
    end
    if tabs then
        if not (prof or way) then y = y + M.PROF_PAD end
        out.tabs = -y
        y = y + M.ROW_H
        out.drawer = -y
        y = y + (drawer or 0)
    end
    if way then
        out.ways = -y
        y = y + (way.rows or 0) * M.ROW_H
        if not way.folded then
            local any = y > top
            y = y + M.WAY_IN
            if any then out.foot = -y end
        end
        y = y + M.WAY_PAD
    end
    out.rows = -y
    return out
end
-- Pure: how many rows there's room for under that, in a Router this tall.
function M.HeadFit(height, head, most)
    return math.max(0, math.min(most, math.floor(((height or 0) + head.rows - 6) / M.ROW_H)))
end

-- Draws one route as a dotted trail through round points, starting at you.
-- Steps on another map are skipped, and the trail joins the ones on this
-- map. Each point's label carries the step's type icon and number.
-- A "make it where you stand" step (crafting with no station): it follows
-- you, so the world map gives it no pin, area or line.
function M.FollowsYou(s) return (s and s.goal and s.goal.anywhere) and true or false end
-- The dotted path follows the way you'd really walk (0.35.172): the leg from
-- you along the trail the arrow follows, and any leg into another region
-- (up Thunder Bluff, into the next zone) through the gate (N.LegVia). Pure:
-- the points one leg is drawn through on this map, start and end included.
--   mids: world points between the ends (or nil); place(pt) -> x, y on the
--   map shown, or nil when it isn't on it.
function M.LegChain(sx, sy, ex, ey, mids, place)
    local chain = { { sx, sy } }
    for _, m in ipairs(mids or {}) do
        local mx, my = place(m)
        if mx then chain[#chain + 1] = { mx, my } end
    end
    chain[#chain + 1] = { ex, ey }
    return chain
end

-- Your next step is on another map than the one shown (0.35.245: "currently
-- there is nothing if the next step is in a different zone"): the line still
-- starts at you and goes the way you'd walk, through the gate when it's on
-- this map, and stops at the map's edge. Looking at the step's own map, it
-- comes in from the edge (or the gate) to the step. Pure:
--   where a line from a spot on the map (ix, iy) to one beside it leaves it.
function M.ClipToMap(ix, iy, ox, oy)
    local t = 1
    local dx, dy = ox - ix, oy - iy
    if ox > 1 then t = math.min(t, (1 - ix) / dx) elseif ox < 0 then t = math.min(t, (0 - ix) / dx) end
    if oy > 1 then t = math.min(t, (1 - iy) / dy) elseif oy < 0 then t = math.min(t, (0 - iy) / dy) end
    return ix + dx * t, iy + dy * t
end
local function onMap(p) return p[1] >= 0 and p[1] <= 1 and p[2] >= 0 and p[2] <= 1 end
--   the stretches of a leg through pts ({ x, y } each, on the map or beside
--   it) that are on the map, in walking order: { x1, y1, x2, y2, from = k }.
--   A stretch between two points that are both off the map isn't drawn.
function M.LegParts(pts)
    local out = {}
    for k = 1, #pts - 1 do
        local a, b = pts[k], pts[k + 1]
        local ain, bin = onMap(a), onMap(b)
        if ain and bin then
            out[#out + 1] = { a[1], a[2], b[1], b[2], from = k }
        elseif ain then
            local cx, cy = M.ClipToMap(a[1], a[2], b[1], b[2])
            out[#out + 1] = { a[1], a[2], cx, cy, from = k }
        elseif bin then
            local cx, cy = M.ClipToMap(b[1], b[2], a[1], a[2])
            out[#out + 1] = { cx, cy, b[1], b[2], from = k }
        end
    end
    return out
end
--   does the leg to your next step cross the map's edge? (You on it and the
--   step not, or the step on it and you not.)
function M.CrossesEdge(youOn, stopOn) return (youOn and true or false) ~= (stopOn and true or false) end

-- (26.53.143) The way from one step to the next along the paths you've walked (N.LegVia) is a search through thousands of
-- points, kept once it's found. The first redraw after a new plan made them all, 79 ms of one frame at worst. A redraw never
-- searches now: a leg not known yet is drawn as it was last time, or straight, and the ways come a moment later, all at
-- once, searched a few ms a frame (M.WaysSoon), as the areas do (shapesSoon).
M.ways, M.waysN, M.WAYS_KEPT = {}, 0, 300   -- [leg] = its points as last drawn, or false: straight
M.waysOwed = nil    -- during a redraw: the legs to search, { from, to } each (nil: search there and then, as in a self-test)
M.waysList, M.waysJob = {}, nil
-- a, b: the two steps' points; live: the leg that starts at you, the arrow's own way, never a search. -> points or nil
function M.WayOf(a, b, live)
    local owed = not live and a.wx and b.wx and M.waysOwed or nil
    local later = false
    local ok, list = pcall(ns.nav.LegVia, a, b, live, owed and function() later = true return true end or nil)
    list = ok and list or nil
    if not owed then return list end
    local key = string.format("%s:%.0f:%.0f:%.0f:%.0f", tostring(a.cont), a.wx, a.wy, b.wx, b.wy)
    if later then
        owed[#owed + 1] = { a, b }
        return M.ways[key] or list   -- (list: the gates on the way, which need no search)
    end
    if M.ways[key] == nil then
        if M.waysN >= M.WAYS_KEPT then M.ways, M.waysN = {}, 0 end
        M.waysN = M.waysN + 1
    end
    M.ways[key] = list or false
    return list
end
-- The legs a redraw left over. One more redraw meanwhile only changes the list: the search that's on goes on.
function M.WaysSoon(owed)
    M.waysList = owed
    if M.waysJob then return end
    M.waysJob = ns.perf.Spread("world map: the ways between steps", function(rest)
        while M.waysList[1] and M.MapOpen() do
            local leg = table.remove(M.waysList, 1)
            ns.nav.TrailLeg(leg[1], leg[2], nil, rest)
            rest()
        end
    end, function(ok, err)
        M.waysJob = nil
        if not ok then M.NoteError("the ways between steps", err)
        elseif M.MapOpen() then pcall(M.Redraw, M, true) end
    end)
end

local function drawRoute(c, mapID, plan, color, withPins, alpha, pinsOnly)
    if not plan then return end
    local you = ns.nav:PlayerPos()
    local px, py = toMap(you, mapID)
    local labels = ns.nav:PlanLabels(plan)
    local hovered
    local fromYou = px ~= nil   -- the next line drawn starts at you
    local broken = false        -- a hidden step since the last one drawn
    local prevPt = fromYou and you or nil   -- where the leg being drawn starts, in the world
    local prevI = 0                         -- ... and which step that is (0: you)
    local function place(m) return toMap(m, mapID) end
    for i, s in ipairs(plan) do
        -- A "make it where you stand" step follows you: its spot is wherever you
        -- stood when the route was planned, so it gets no pin (it sat on your
        -- character, or where you used to be). It's listed, not placed.
        local x, y
        if not M.FollowsYou(s) then x, y = toMap(i == 1 and ns.nav.LeadSpot(s) or s.point, mapID) end   -- (0.35.984: the next step where the arrow goes)
        -- Your next step, on another map than you: the part of the way that's on this one.
        if i == 1 and alpha == nil and not pinsOnly and you and not M.FollowsYou(s)
            and s.point and s.point.cont == you.cont and M.CrossesEdge(px, x) and ns.nav:StopVisible(i, false) then
            local pts = {}
            local function add(pt)
                local rx, ry = toMapRaw(pt, mapID)
                if rx then pts[#pts + 1] = { rx, ry } end
            end
            add(you)
            local okV, list = pcall(ns.nav.LegVia, you, s.point, true)
            for _, m in ipairs(okV and list or {}) do add(m) end
            add(s.point)
            for _, part in ipairs(M.LegParts(pts)) do
                legs[#legs + 1] = { part[1], part[2], part[3], part[4],
                                    color = theme().route, live = M.LegLive(true, nil), alpha = FIRST_ALPHA }
                if px and part.from == 1 then addLink(links, nil, legs[#legs]) end
            end
            -- (No line from you to a later step on this map: you aren't going there next.)
            px, fromYou, prevPt = nil, false, nil
        end
        local pointed = s.goal.key == hoverKey or (focusKey and s.goal.key == focusKey and GetTime() < focusUntil)
        -- Steps on the map: past your limit only the step you point at shows (a pin, no line).
        local beyond = not ns.nav:StopVisible(i, false)
        -- A step that isn't shown breaks the trail: no line from step 2 to
        -- step 5 when 3 and 4 come between (the route doesn't go that way).
        if x and beyond then broken = true end
        if x and (not beyond or (pointed and withPins)) then
            if broken and not beyond then px = nil end   -- (a new stretch starts here)
            if px and not pinsOnly and not beyond then
                -- From you to the first step: the arrow's colour and stronger,
                -- so it's clear where to go now; the rest fainter. (A preview,
                -- alpha given, keeps its own colour.)
                local first = (i == 1)
                local col = first and alpha == nil and theme().route or color
                local live, la = M.LegLive(first, alpha), (first and FIRST_ALPHA or REST_ALPHA) * (alpha or 1)
                -- (A preview keeps straight lines: it's a sketch of another order.)
                local mids
                if alpha == nil and prevPt and ns.nav.LegVia then
                    M.drawMark("route")
                    mids = M.WayOf(prevPt, s.point, first and fromYou)
                    M.drawMark("the ways between steps")
                end
                local chain = M.LegChain(px, py, x, y, mids, place)
                for k = 1, #chain - 1 do
                    legs[#legs + 1] = { chain[k][1], chain[k][2], chain[k + 1][1], chain[k + 1][2],
                                        color = col, live = live, alpha = la, from = prevI, to = i }
                    -- Only the stretch that starts at you follows you between redraws.
                    if fromYou and k == 1 then addLink(links, nil, legs[#legs]) end
                end
            end
            fromYou = false
            px, py = x, y
            prevPt = s.point
            prevI = i
            if not beyond then broken = false end
            if withPins then
                local kind = ns.theme.kinds[ns.nav:StopKind(s.goal)]
                local icon = kind and string.format("|T%s:12:12|t", kind.icon) or ""
                if pointed then
                    hovered = { x, y, icon .. labels[i], s, i }
                else
                    pin(c, x, y, icon .. labels[i], color, s, nil, i == 1 and not pinsOnly)
                    pins[nPins].order = i
                end
            end
        end
    end
    -- The step you're pointing at (here or in the list) goes on top of everything.
    if hovered then
        pin(c, hovered[1], hovered[2], hovered[3], pinsOnly and color or theme().hover, hovered[4], true)
        pins[nPins].order = hovered[5]   -- (its own number: 0 turned the red trail in and out off at the next redraw, 0.35.735)
    end
end

-- Your own waypoint on the map: a green line from you to it and a green
-- (o), apart from the route (which is drawn as usual). Right-click: clear it.
local wpPin
local function clearWaypoint()
    if ns.waypoint then ns.waypoint:Clear() end
    ns:Print("waypoint cleared: back to your route")
    GameTooltip:Hide()
    pcall(M.Redraw, M)
end
local function makeWaypointPin()
    local p = CreateFrame("Button", nil, UIParent)
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    p.ring = p:CreateTexture(nil, "BACKGROUND"); p.ring:SetPoint("TOPLEFT", -2, 2); p.ring:SetPoint("BOTTOMRIGHT", 2, -2)
    p.ring:SetTexture(CIRCLE)
    p.hole = p:CreateTexture(nil, "BORDER", nil, 1); p.hole:SetPoint("TOPLEFT", 1, -1); p.hole:SetPoint("BOTTOMRIGHT", -1, 1)
    p.hole:SetTexture(CIRCLE); p.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
    p.dot = p:CreateTexture(nil, "BORDER", nil, 2); p.dot:SetPoint("TOPLEFT", 4, -4); p.dot:SetPoint("BOTTOMRIGHT", -4, 4)
    p.dot:SetTexture(CIRCLE)
    p.text = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.text:SetPoint("LEFT", p, "RIGHT", 3, 0)
    p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    p:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.menu:Open({ { title = true, text = "Your waypoint" }, { text = "Clear it (back to the route)", func = clearWaypoint } })
        end
    end)
    p:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        local w = ns.waypoint and ns.waypoint:Get()
        -- (0.35.856: the same words as on the minimap and the game's pin, MarkTip.lua.)
        if not (ns.markTip and pcall(ns.markTip.Own, GameTooltip, w, { footer = "Right-click: clear it." })) then
            GameTooltip:AddLine("Your waypoint" .. ((w and w.note) and (": " .. w.note) or ""))
            GameTooltip:AddLine("Not a step on the route: the arrow points here in green until you get there.", 1, 1, 1, true)
            GameTooltip:AddLine("Right-click: clear it.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return p
end
local function drawWaypoint(c, mapID)
    local w = ns.waypoint and ns.waypoint:Get()
    local choice = w and ns.nav.WaypointChoice and ns.nav.WaypointChoice(ns.nav:PlayerPos())
    local x, y
    if w then x, y = toMap(choice and choice.point or { map = w.map, x = w.x, y = w.y }, mapID) end
    if not x then if wpPin then wpPin:Hide() end return end
    local col = theme().waypoint
    local px, py = toMap(ns.nav:PlayerPos(), mapID)
    if px and host then   -- (host: the map's line layer, made on the first redraw)
        legs[#legs + 1] = { px, py, x, y, color = col, live = true, alpha = FIRST_ALPHA }   -- dots, like the route
        addLink(links, nil, legs[#legs])
    end
    wpPin = wpPin or makeWaypointPin()
    wpPin:SetParent(c)
    wpPin:SetFrameStrata(aboveMap())
    wpPin:SetFrameLevel(math.min(c:GetFrameLevel() + 1000, 9000) + 150)
    wpPin:SetSize(16, 16)
    wpPin:SetScale(1 / canvasScale())
    wpPin.ring:SetVertexColor(col[1], col[2], col[3], 1)
    wpPin.dot:SetVertexColor(col[1], col[2], col[3], 1)
    -- The clean-trail look: the waypoint is its solid green line and the
    -- ring, with no words beside it (its tooltip still says what it is).
    if trailOn() then wpPin.text:SetText("") else wpPin.text:SetText("|cff" .. col.hex .. "Your waypoint|r") end
    local s = wpPin:GetScale()
    wpPin:ClearAllPoints()
    wpPin:SetPoint("CENTER", c, "TOPLEFT", x * c:GetWidth() / s, -y * c:GetHeight() / s)
    wpPin:Show()
end
M._drawWaypoint = drawWaypoint   -- (tests)

-- The profession route (the faint arrow's steps, Nav N.profPlan): a dotted
-- path from you through its next steps and a pin on the first, in the
-- profession arrow's colour (plain smoked glass: no outline, no centre).
M.PROF_STOPS = 5
M.PROF_PIN = "Where the faint profession arrow points. The dotted path is your next profession steps."
local profPin
local function makeProfPin()
    local p = CreateFrame("Button", nil, UIParent)
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    p.ring = p:CreateTexture(nil, "BACKGROUND"); p.ring:SetPoint("TOPLEFT", -2, 2); p.ring:SetPoint("BOTTOMRIGHT", 2, -2)
    p.ring:SetTexture(CIRCLE)
    p.hole = p:CreateTexture(nil, "BORDER", nil, 1); p.hole:SetPoint("TOPLEFT", 1, -1); p.hole:SetPoint("BOTTOMRIGHT", -1, 1)
    p.hole:SetTexture(CIRCLE)
    p.dot = p:CreateTexture(nil, "BORDER", nil, 2); p.dot:SetPoint("TOPLEFT", 5, -5); p.dot:SetPoint("BOTTOMRIGHT", -5, 5)
    p.dot:SetTexture(CIRCLE)
    p.text = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    p.text:SetPoint("LEFT", p, "RIGHT", 3, 0)
    p:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        -- (0.35.856) The profession step's own tooltip (MarkTip.lua), then what the pin is.
        local MK = ns.markTip
        ns.stepTip.Keep(self)
        if not (self.goal and MK and pcall(MK.Fill, GameTooltip, self.goal, { footer = M.PROF_PIN })) then
            GameTooltip:ClearLines()
            GameTooltip:AddLine("Profession: " .. (self.label or "next step"))
            GameTooltip:AddLine(M.PROF_PIN, 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    p:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    p:SetScript("OnClick", function(self, button)   -- (26.53.42)
        if not self.goal then return end
        if button == "RightButton" then ns.nav.OpenProfMenu({ goal = self.goal, point = self.point, owner = self }) else ns.nav:OpenStop(self.goal, self) end
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return p
end
-- Profession steps worth a line on the map: not "do it where you stand".
function M.ProfStops(plan, max)
    local out = {}
    for _, s in ipairs(plan or {}) do
        if #out >= (max or M.PROF_STOPS) then break end
        if s.point and not (s.goal and s.goal.anywhere) then out[#out + 1] = s end
    end
    return out
end
-- Pure: does the world map draw the profession path? Not on "On the minimap only" (0.35.684: "when we
-- select 'minimap only' for professions, I don't even want it on the main map"), nor with no profession
-- arrow at all (then they're steps on the route, drawn as such).
function M.ProfOnWorldMap(pointerOn, mode)
    return pointerOn == true and mode ~= "minimap"
end
local function drawProf(c, mapID)
    local N = ns.nav
    local on = M.ProfOnWorldMap(N.ProfPointerOn and N:ProfPointerOn() or false, N.ProfShow and N.ProfShow() or nil)
    local stops = on and M.ProfStops(N.profPlan) or {}
    local col = theme().profPointer
    local px, py = toMap(ns.nav:PlayerPos(), mapID)
    local first
    for i, s in ipairs(stops) do
        local x, y = toMap(s.point, mapID)
        if x and px and host then
            legs[#legs + 1] = { px, py, x, y, color = col, alpha = i == 1 and FIRST_ALPHA or 0.55 }
            if i == 1 then addLink(links, nil, legs[#legs]) end
        end
        if x and not first then first = { x, y, s.goal, s.point } end
        if x then px, py = x, y end
    end
    if not first then if profPin then profPin:Hide() end return end
    profPin = profPin or makeProfPin()
    profPin:SetParent(c)
    profPin:SetFrameStrata(aboveMap())
    profPin:SetFrameLevel(math.min(c:GetFrameLevel() + 1000, 9000) + 140)
    profPin:SetSize(16, 16)
    profPin:SetScale(1 / canvasScale())
    profPin.ring:Hide()   -- no light outline: this pin is meant to be discreet
    profPin.hole:SetVertexColor(col[1], col[2], col[3], 1)
    profPin.dot:Hide()
    local g = first[3] or {}
    profPin.label, profPin.goal, profPin.point = ns.craftFirst.Text(g), first[3], first[4]
    if trailOn() then
        profPin.text:SetText("")   -- (the clean-trail look: no words beside the mark; its tooltip still names it)
    else
        profPin.text:SetText("|cff" .. ns.theme.muted.hex .. (profPin.label or "Profession") .. "|r")   -- (the theme's muted grey)
    end
    local sc = profPin:GetScale()
    profPin:ClearAllPoints()
    profPin:SetPoint("CENTER", c, "TOPLEFT", first[1] * c:GetWidth() / sc, -first[2] * c:GetHeight() / sc)
    profPin:Show()
end
M.ProfPin = function() return profPin end   -- (tests)

-- A prepared dungeon run's steps on another continent: the route plans only
-- the one you're on, so they get pins of their own on that continent's maps
-- (the Barrens' quest givers while you're in Silverpine), in the route colour.
local function awayStops()
    local p = ns.nav:PlayerPos()
    if not (p and ns.dungeons and ns.dungeons.AwayGoals) then return {} end
    local ok, away = pcall(ns.dungeons.AwayGoals, ns.dungeons, ns.nav:Goals(), p.cont)
    -- (26.53.154: not the ones the route has behind its crossing: WholeWay.lua.)
    local on, out = {}, {}
    for _, s in ipairs(ns.nav.plan or {}) do on[s.goal.key] = true end
    for _, a in ipairs(ok and away or {}) do if not on[a.goal.key] then out[#out + 1] = a end end
    return out
end
M._awayStops = awayStops   -- (tests)

local function drawAway(c, mapID)
    local col = theme().route
    for _, a in ipairs(awayStops()) do
        local g = a.goal
        for _, pt in ipairs(g.points or {}) do
            local x, y = toMap(pt, mapID)
            if x then
                pin(c, x, y, (g.kind == "accept" and g.title) or g.text or g.title or "?", col, { goal = g, point = pt })
                break
            end
        end
    end
end
M.WaypointPin = function() return wpPin end

-------------------------------------------------------------------------------
-- Route panel: the trip plan as a routed quest log, just outside the map on
-- the right (to the right of the quest log), so it never covers the map or
-- the quest log (RouterDock.lua). The Flow Router opens and closes with the
-- square map button; the quest log with the game's own button. Same numbers
-- and colours as the map pins; hover a row to preview, click to choose.
-------------------------------------------------------------------------------

local list
local MAX_ROWS = 26
local ROW_H = 18
M.ROW_H, M.MAX_ROWS = ROW_H, MAX_ROWS

local function collapsed() return ns.db.nav.mapListCollapsed == true end

-- Flow never opens or closes the game's quest log panel itself. Doing that
-- (WorldMapFrame:HandleUserActionToggleSidePanel) from add-on code resized
-- the map from Flow's code, which tainted the map's scroll data; in a fight
-- the map's own pins were then blocked ("Button:SetPassThroughButtons()",
-- 0.35.47). The two are separate: Flow's square button sits just above the
-- game's own side-panel button, and each opens and closes its own panel.
function M:SetDrawer(open)
    ns.db.nav.mapListCollapsed = not open
    if list then list:SetShown(open and ns.nav:PlayerPos() ~= nil) end   -- (at once: its rows follow, M.RouterShown)
    -- The list opens or closes even when drawing the route on the map fails
    -- ("I'm clicking the button for Flow Router to show the list and it
    -- doesn't pull out", 0.35.315): the failure is noted for the diagnostics.
    local ok, err = pcall(M.Redraw, M)
    if not ok then
        M.NoteError("drawing the map", err)
        if M._UpdateList then
            local ok2, err2 = pcall(M._UpdateList)
            if not ok2 then M.NoteError("the Flow Router's list", err2) end
        end
    end
end

-- Something on the map failed: logged once per message (the map draws twice
-- a second), and counted for the diagnostics' "world map" lines.
M.errors = 0
function M.NoteError(what, err)
    M.errors = M.errors + 1
    local msg = what .. " failed: " .. tostring(err)
    if msg ~= M.lastError then
        M.lastError, M.lastErrorAt = msg, date("%H:%M:%S")
        ns:Log("map", msg)
    end
end

-- Pure: which way the Flow Router button's arrow points: 1 = right (the
-- list is closed: it comes out on the right), -1 = left (open: push it back).
function M.DrawerArrow(open) return open and -1 or 1 end
-- The button's arrow is filled, like the game's quest log button's (0.35.381),
-- and drawn from thin upright lines so it can point either way: from its
-- back (the tallest line) to its tip.
M.ARROW_LINES = 9
-- Pure: the lines of an arrow `size` long pointing `dir` (1 right, -1 left):
-- { { x = offset from its middle, half = half the line's height } }.
function M.ArrowLines(n, size, dir)
    local out = {}
    for i = 1, n do
        local f = n > 1 and (i - 1) / (n - 1) or 0
        out[i] = { x = dir * (f - 0.5) * size, half = math.max(0.5, (1 - f) * size * 0.72) }
    end
    return out
end

local button
-------------------------------------------------------------------------------
-- Flow's button on the map (one since 0.35.810, MapButton.lua: it was four round
-- switches) stands in the map's top left corner, with the buttons other add-ons
-- put there (0.35.504: "they should be in the top left corner next to the Questie
-- button that toggles the Questie icons"). Flow looks for those buttons each time
-- the map opens and continues their column, at their height; with none there it
-- starts the column itself. /flow nav why's map lines name what was found.
-------------------------------------------------------------------------------
M.CORNER_X, M.CORNER_Y, M.CORNER_SIZE, M.CORNER_GAP = 8, 8, 28, 4
M.CORNER_REACH_X, M.CORNER_REACH_Y = 70, 240   -- how far from the corner a button still counts as "there"
-- Pure: where Flow's button number `index` goes, from the buttons found there
-- ({ { left, top, w, h } }, measured from the map's top left, down is +).
--   -> x, y (from the map's top left), size
function M.CornerSpot(found, index, size, gap)
    local x, y, s = M.CORNER_X, M.CORNER_Y, size or M.CORNER_SIZE
    gap = gap or M.CORNER_GAP
    if found and #found > 0 then
        local low, left
        for _, f in ipairs(found) do
            if not low or f.top + f.h > low then low = f.top + f.h end
            if not left or f.left < left then left = f.left end
        end
        x, y, s = left, low + gap, found[1].w
    end
    return x, y + ((index or 1) - 1) * (s + gap), s
end
-- Pure: is a button this big, this far from the corner, one of the corner's?
function M.IsCorner(left, top, w, h)
    return w >= 16 and w <= 64 and h >= 16 and h <= 64 and math.abs(w - h) <= 8
        and left >= -6 and left <= M.CORNER_REACH_X and top >= -6 and top <= M.CORNER_REACH_Y
end
-- The other add-ons' buttons in the map's top left corner, in the map's own units.
function M.CornerFrames()
    local out = {}
    local sc = WorldMapFrame and (WorldMapFrame.ScrollContainer or WorldMapFrame)
    if not (sc and sc.GetLeft and sc:GetLeft() and sc:GetTop()) then return out end
    local k = sc:GetEffectiveScale() or 1
    local left0, top0 = sc:GetLeft() * k, sc:GetTop() * k
    local seen = {}
    local function look(parent)
        if not (parent and parent.GetChildren) then return end
        for _, f in ipairs({ parent:GetChildren() }) do
            local name = f.GetName and f:GetName() or nil
            local ours = f.flowCorner or (type(name) == "string" and name:find("^Flow") ~= nil)
            if not seen[f] and not ours and f.IsShown and f:IsShown() and f.GetObjectType and f:GetObjectType() == "Button"
                and f.GetLeft and f:GetLeft() and f:GetTop() then
                seen[f] = true
                local fk = f:GetEffectiveScale() or 1
                local l, t = (f:GetLeft() * fk - left0) / k, (top0 - f:GetTop() * fk) / k
                local w, h = f:GetWidth() * fk / k, f:GetHeight() * fk / k
                if M.IsCorner(l, t, w, h) then out[#out + 1] = { left = l, top = t, w = w, h = h, name = name or "(no name)" } end
            end
        end
    end
    pcall(look, WorldMapFrame)
    pcall(look, sc)
    pcall(look, canvas())
    table.sort(out, function(a, b) return a.top < b.top end)
    return out
end
-- Puts Flow's button in the corner (index 1: the top of Flow's part of the column). A button
-- with a CornerWidth(size) is as tall as the column's buttons and as wide as it says, and
-- keeps its own square look; one without is round, the column's size each way, as the one
-- Flow button is (MapButton.lua; 0.35.816: it was a wide block with "Flow" and its version).
function M.PlaceCorner(btn, index)
    local sc = WorldMapFrame and (WorldMapFrame.ScrollContainer or WorldMapFrame)
    if not (btn and sc) then return false end
    local ok, found = pcall(M.CornerFrames)
    found = ok and found or {}
    M.cornerFound = found
    local x, y, s = M.CornerSpot(found, index, nil, M.CORNER_GAP)
    local w = s
    if btn.CornerWidth then
        local okW, cw = pcall(btn.CornerWidth, btn, s)
        if okW and type(cw) == "number" and cw > 0 then w = cw end
    end
    btn.round, btn.flowCorner = btn.CornerWidth == nil, true
    btn:ClearAllPoints()
    btn:SetSize(w, s)
    btn:SetPoint("TOPLEFT", sc, "TOPLEFT", x, -y)
    M.cornerRight = x + w   -- (the zone card stands right of it: MapZoneLevels.lua)
    if btn.Draw then pcall(btn.Draw, btn) end
    return true
end
-- Again (the other add-ons' buttons may only be there once the map is open). Since
-- 0.35.810 Flow has one button there (MapButton.lua); the route, flight masters, walked
-- paths and Flow Dungeon Map are in its right-click menu.
function M.PlaceCorners()
    local B = ns.mapButton
    local b = B and B.Button and B.Button()
    if b then return M.PlaceCorner(b, 1) end
    return false
end
-- A switch's ground and edge: a square with a thin edge, or (round = true) the
-- game's own minimap-button pieces, as Questie's map button and the other
-- corner buttons are made: a dark round ground, the gold tracking ring and the
-- round highlight (0.35.551: "make them match what is going on with the
-- Questie icons and the waypoint icon. It does not match at all right now").
-- Sizes are the game's 32-wide recipe, scaled to the button.
M.MM_BG = "Interface\\Minimap\\UI-Minimap-Background"
M.MM_RING = "Interface\\Minimap\\MiniMap-TrackingBorder"
M.MM_GLOW = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"
function M.PaintToggle(self, look)
    if self.round then
        local k = (self:GetWidth() or 32) / 32
        if not self.mmRing then
            self.mmGround = self:CreateTexture(nil, "BACKGROUND", nil, -1)
            self.mmGround:SetTexture(M.MM_BG)
            self.mmRing = self:CreateTexture(nil, "OVERLAY", nil, 7)
            self.mmRing:SetTexture(M.MM_RING)
            if self.SetHighlightTexture then self:SetHighlightTexture(M.MM_GLOW, "ADD") end
        end
        self.mmGround:ClearAllPoints()
        self.mmGround:SetPoint("TOPLEFT", 2 * k, -4 * k)
        self.mmGround:SetSize(25 * k, 25 * k)
        self.mmRing:ClearAllPoints()
        self.mmRing:SetPoint("TOPLEFT", 0, 0)
        self.mmRing:SetSize(54 * k, 54 * k)
        self.mmGround:Show(); self.mmRing:Show()
        -- (Off: the ring a little dimmer, as the icon greys; the route's colour is in the icon's own dots.)
        local on = look.on ~= false
        self.mmRing:SetVertexColor(1, 1, 1, on and 1 or 0.75)
        self.bg:SetColorTexture(0, 0, 0, 0)
        if self.ring then self.ring:Hide() end
        for _, t in ipairs(self.edge or {}) do t:Hide() end
        -- (The square hover glow doesn't fit a round button: the game's round highlight instead.)
        local g = self.hoverGlow
        if g then
            g.halo:Hide(); g.wash:Hide()
            for _, t in ipairs(g.edge or {}) do t:Hide() end
        end
    else
        if self.mmRing then self.mmRing:Hide(); self.mmGround:Hide() end
        if self.ring then self.ring:Hide() end
        local g = self.hoverGlow
        if g then
            g.halo:Show(); g.wash:Show()
            for _, t in ipairs(g.edge or {}) do t:Show() end
        end
        self.bg:SetColorTexture(look.bg[1], look.bg[2], look.bg[3], 0.92)
        self.bg:SetVertexColor(1, 1, 1, 1)
        for _, t in ipairs(self.edge or {}) do
            t:SetColorTexture(look.edge[1], look.edge[2], look.edge[3], look.edge[4])
            t:Show()
        end
    end
end

local function buildButton()
    local blizz = WorldMapFrame.SidePanelToggle
    local b = CreateFrame("Button", "FlowMapDrawerButton", WorldMapFrame)
    -- (The Flow Router's own button stays here, above the game's quest list
    -- button. 0.35.503 moved all three of Flow's buttons into the bar above
    -- the map: "wait, the Flow Router button should remain over next to the
    -- quest button, just as it was". The others are one Flow button in the
    -- map's top left corner now, 0.35.810: MapButton.lua.)
    local w, h = 32, 32
    if blizz and blizz.GetSize then
        local bw, bh = blizz:GetSize()
        if bw and bw > 10 then w, h = bw, bh end
    end
    b:SetSize(w, h)
    if blizz then
        b:SetPoint("BOTTOM", blizz, "TOP", 0, 4)
    else
        b:SetPoint("BOTTOMRIGHT", WorldMapFrame, "BOTTOMRIGHT", -6, 46)
    end
    b:SetFrameStrata("HIGH")
    b:SetFrameLevel((blizz and blizz:GetFrameLevel() or 10) + 5)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                           { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "BORDER")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
        b.edge[i] = t
    end
    -- A filled arrow on the left, pointing the way the game's own quest log
    -- button does: right while the list is closed (it comes out on the
    -- right), left while it's open (0.35.315). Beside it, on the right, a
    -- little route list (three rows, a dot in the route's colour and a line
    -- each). 0.35.381: "it would be nice if it had the arrow on the left, a
    -- filled-in arrow, and matched the quest one built into the game, but
    -- ours a little more high-tech": the arrow was a thin chevron on the
    -- right. A faint second chevron trails it.
    b.rows = {}
    for i = 1, 3 do
        local d = b:CreateTexture(nil, "ARTWORK")
        d:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        d:SetSize(5, 5)
        local l = b:CreateLine(nil, "ARTWORK")
        l:SetThickness(1.5)
        b.rows[i] = { dot = d, line = l }
    end
    b.tri = {}
    for i = 1, M.ARROW_LINES do
        b.tri[i] = b:CreateLine(nil, "OVERLAY")
        b.tri[i]:SetThickness(1.7)
    end
    b.trail = { b:CreateLine(nil, "ARTWORK"), b:CreateLine(nil, "ARTWORK") }
    for _, l in ipairs(b.trail) do l:SetThickness(1.5) end
    theme():HoverGlow(b)
    function b:Draw()
        local open = not collapsed()
        local c = theme().route
        local hot = self:IsMouseOver()
        local w, h = self:GetWidth(), self:GetHeight()
        if not ns.ui.New(self, "draw", open, hot, w, h, c[1], c[2], c[3], self.round and true or false) then return end   -- (26.53.72: twice a second otherwise)
        local look = theme().ToggleLook(open, hot, c)
        self.look = look
        M.PaintToggle(self, look)
        c = look.ink   -- (closed: grey, like the other two buttons when they're off)
        for i, r in ipairs(self.rows) do
            local y = (2 - i) * h * 0.22
            r.dot:ClearAllPoints()
            r.dot:SetPoint("CENTER", self, "CENTER", w * 0.06, y)
            r.dot:SetVertexColor(c[1], c[2], c[3], 1)
            r.line:SetStartPoint("CENTER", self, w * 0.16, y)
            r.line:SetEndPoint("CENTER", self, w * 0.36, y)
            r.line:SetColorTexture(1, 1, 1, hot and 0.95 or 0.75)
        end
        local dir = M.DrawerArrow(open)
        local s = math.min(w, h) * 0.3
        local cx = -w * 0.2
        for i, seg in ipairs(M.ArrowLines(#self.tri, s, dir)) do
            local l = self.tri[i]
            l:SetStartPoint("CENTER", self, cx + seg.x, seg.half)
            l:SetEndPoint("CENTER", self, cx + seg.x, -seg.half)
            l:SetColorTexture(hot and 1 or c[1], hot and 1 or c[2], hot and 1 or c[3], 1)
        end
        -- (The trail: a faint chevron behind the arrow's back.)
        local back = cx - dir * (s * 0.5 + 3)
        for i, l in ipairs(self.trail) do
            l:SetStartPoint("CENTER", self, back, (i == 1 and 1 or -1) * s * 0.6)
            l:SetEndPoint("CENTER", self, back + dir * s * 0.42, 0)
            l:SetColorTexture(c[1], c[2], c[3], hot and 0.8 or 0.45)
        end
    end
    b:SetScript("OnClick", function() M:SetDrawer(collapsed()) end)
    b:SetScript("OnEnter", function(self)
        self:Draw()
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Flow Router")
        GameTooltip:AddLine(collapsed() and "Open Flow's route list (beside the map, right of the quest log)."
            or "Close Flow's route list.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self:Draw(); GameTooltip:Hide() end)
    return b
end

-- Beside the map, to the right of the quest log (RouterDock.lua; just right
-- of the map if that file didn't load).
local function place()
    if ns.routerDock and ns.routerDock.Place then ns.routerDock.Place(list) return end
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", WorldMapFrame, "TOPRIGHT", 2, 0)
    list:SetSize(300, math.max(200, WorldMapFrame:GetHeight()))
end

-- The quest selected in the game's own map and quest list (0.35.489: "if I
-- click it, it selects it and kind of focuses it ... it at least shows what is
-- the WoW selected one inside of the Flow Router. So just like a golden square
-- around the chevron"). Flow only READS which quest that is; it never sets it.
M.GOLD, M.GOLD_EDGE = { 1, 0.82, 0 }, 2
-- The quest the game is pointing at (a number), or nil.
function M.GameQuest()
    local ST = C_SuperTrack
    if not (ST and ST.GetSuperTrackedQuestID) then return nil end
    local ok, id = pcall(ST.GetSuperTrackedQuestID)
    id = ok and ns.api.Safe(id) or nil
    if type(id) == "number" and id > 0 then return id end
    return nil
end
-- Pure: is this step one of that quest's? key: "914:3", "914:done".
function M.IsGameQuest(key, quest)
    if not quest or type(key) ~= "string" then return false end
    return tonumber(key:match("^(%d+):")) == quest
end
function M.GameQuestLines()
    local ST = C_SuperTrack
    local sel = C_QuestLog and C_QuestLog.GetSelectedQuest and select(2, pcall(C_QuestLog.GetSelectedQuest)) or nil
    return { string.format("Flow: the game's selected quest (gold square in the Flow Router): tracked %s; the quest list's own selection: %s; can be read: %s",
        tostring(M.GameQuest()), tostring(ns.api.Safe(sel)), (ST and ST.GetSuperTrackedQuestID) and "yes" or "no") }
end

-- (26.52.101) Pure: the ^'s tooltip: the words of every such entry as Ctrl goes (Nav.lua N.CustomAddLabel), then what the
-- click does. route: the route that carries on after the step, in words (N.OrderWords); ctrl: Ctrl is held; lines: you're
-- on a custom route of picked lines, which it joins; down: a row of "On your way", whose chevron points down: the steps it
-- goes to the top of are under it; kind: N.AddKind's (nil: a quest's step).
M.DOWN_ADDS = "Click: it goes to the top of your steps below, and they all stay after it."
M.DOWN_JOINS = "Click: it joins your custom route, at the top of your steps below."
function M.UpTipLines(route, ctrl, lines, down, kind)
    local N = ns.nav
    if ctrl then return { N.CustomAddLabel(true, kind), N.CLICK_ONLY } end
    local adds, joins = down and M.DOWN_ADDS or N.CLICK_ADDS, down and M.DOWN_JOINS or N.CLICK_JOINS
    return {
        N.CustomAddLabel(false, kind, true),
        lines and joins or (adds .. " When it's done you're back on " .. tostring(route or "your route") .. "."),
        N.CTRL_ONLY,
    }
end

-- The row handle: a ^ chevron ("do this first"; with Ctrl held and the mouse on it, a line under it: only
-- this), or Flow's (o) target marker on the active step. Also drawn in the help legend, so they look the same.
-- down (26.53.167): the chevron points down. "Normally that means it's going to become the top item, but they're above the
-- current item. So maybe we do a down chevron, so it's really clear that you're pushing it down into the top list."
function M.MakeHandle(parent, size, down)
    local go = CreateFrame("Button", nil, parent)
    go:SetSize(size, size)
    go.bg = go:CreateTexture(nil, "BACKGROUND")
    go.bg:SetAllPoints()
    go.down = down and true or false
    go.arms = { go:CreateLine(nil, "ARTWORK"), go:CreateLine(nil, "ARTWORK") }
    for k, l in ipairs(go.arms) do
        l:SetThickness(2)
        l:SetStartPoint("CENTER", go, (k == 1 and -1 or 1) * 4, down and 3 or -2)
        l:SetEndPoint("CENTER", go, 0, down and -2 or 3)
    end
    go.under = go:CreateTexture(nil, "ARTWORK")
    go.under:SetSize(10, 2); go.under:SetPoint("CENTER", 0, -6)
    go.under:SetColorTexture(1, 1, 1, 1)
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    local function disc(sub, d)
        local t = go:CreateTexture(nil, "ARTWORK", nil, sub)
        t:SetPoint("CENTER"); t:SetSize(d, d); t:SetTexture(CIRCLE); t:Hide()
        return t
    end
    go.ring, go.hole, go.dot = disc(1, 12), disc(2, 9), disc(3, 6)
    -- A gold square round it: the quest you selected on the game's own map
    -- (go.selected, 0.35.489). Flow only shows it; a click on the ^ makes it
    -- Flow's next step as for any other row.
    go.gold = {}
    for i, pts in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
                           { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = go:CreateTexture(nil, "OVERLAY")
        t:SetPoint(pts[1]); t:SetPoint(pts[2])
        if i <= 2 then t:SetHeight(M.GOLD_EDGE) else t:SetWidth(M.GOLD_EDGE) end
        t:SetColorTexture(M.GOLD[1], M.GOLD[2], M.GOLD[3], 1)
        t:Hide()
        go.gold[i] = t
    end
    function go:Paint(hot)
        local c = theme().route
        local on = self.active and true or false
        local rc = self.ringColor or c   -- (o): the route colour (your waypoint's: green)
        local under = hot == true and not on and ns.nav.CtrlHeld() and true or false
        if not ns.ui.New(self, "paint", on, hot and true or false, self.selected == true, under, c[1] + 2 * c[2] + 4 * c[3], rc[1] + 2 * rc[2] + 4 * rc[3]) then return end
        for _, t in ipairs(self.gold) do t:SetShown(self.selected == true) end
        self.bg:SetColorTexture(c[1], c[2], c[3], on and 0 or (hot and 0.55 or 0.18))
        for _, l in ipairs(self.arms) do
            l:SetColorTexture(1, 1, 1, hot and 1 or 0.8)
            l:SetShown(not on)
        end
        self.under:SetShown(under)
        self.ring:SetShown(on); self.hole:SetShown(on); self.dot:SetShown(on)
        self.ring:SetVertexColor(rc[1], rc[2], rc[3], 1)
        self.dot:SetVertexColor(rc[1], rc[2], rc[3], 1)
        self.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
    end
    go:Paint(false)
    return go
end

-- Ctrl went down or up while the mouse is on a row's ^: its picture and its tooltip say what a click does now.
function M.PaintUp()
    local go = M.hotUp
    if not go then return end
    go:Paint(true)
    if not go.active and GameTooltip:GetOwner() == go then go:UpTip(); GameTooltip:Show() end
end

-- Your waypoint's line in the Flow Router: a green (o), "Your waypoint:
-- <note>", how far, and an X to clear it. Hidden while none is set.
-- :Update() shows or hides it and returns whether it's shown.
function M.MakeWaypointRow(f)
    local w = CreateFrame("Button", nil, f)
    w:SetHeight(ROW_H - 2)
    w:SetPoint("TOPLEFT", 8, -102); w:SetPoint("TOPRIGHT", -8, -102)
    w.bg = w:CreateTexture(nil, "BACKGROUND"); w.bg:SetAllPoints()
    w.mark = M.MakeHandle(w, ROW_H - 2)
    w.mark:SetPoint("LEFT")
    w.mark.active = true
    w.mark:EnableMouse(false)
    local function clear()
        if ns.waypoint then ns.waypoint:Clear() end
        ns:Print("waypoint cleared: back to your route")
        GameTooltip:Hide()
        M:Redraw()
    end
    w.clear = CreateFrame("Button", nil, w)
    w.clear:SetSize(14, 14); w.clear:SetPoint("RIGHT", -2, 0)
    w.clear:SetNormalTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
    w.clear:SetHighlightTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Highlight")
    w.clear:SetScript("OnClick", clear)
    w.clear:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Clear your waypoint")
        GameTooltip:AddLine("The arrow goes back to your route.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    w.clear:SetScript("OnLeave", function() GameTooltip:Hide() end)
    w.leg = w:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    w.leg:SetPoint("RIGHT", w.clear, "LEFT", -6, 0)
    w.text = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.text:SetPoint("LEFT", w.mark, "RIGHT", 5, 0)
    w.text:SetPoint("RIGHT", w.leg, "LEFT", -6, 0)
    w.text:SetJustifyH("LEFT"); w.text:SetWordWrap(false)
    w:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    w:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.menu:Open({ { title = true, text = "Your waypoint" }, { text = "Clear it", func = clear } })
        end
    end)
    w:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Your waypoint")
        GameTooltip:AddLine("Not a step on the route: the arrow points here in green, along the green line on the map, until you get there. Then it's back to the route below.", 1, 1, 1, true)
        GameTooltip:AddLine("X or right-click: clear it.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function w:Update()
        local wp = ns.waypoint and ns.waypoint:Get()
        if not wp then self:Hide() return false end
        local col = theme().waypoint
        self.mark.ringColor = col
        self.mark:Paint(false)
        self.bg:SetColorTexture(col[1], col[2], col[3], 0.14)
        self.text:SetText("|cff" .. col.hex .. "Your waypoint|r" .. (wp.note and ("  " .. wp.note) or ""))
        local c = ns.nav.WaypointChoice and ns.nav.WaypointChoice(ns.nav:PlayerPos())
        self.leg:SetText(c and string.format("%d yd", c.d) or "other zone")
        self:Show()
        return true
    end
    w:Hide()
    return w
end

-- (0.35.623) A standing line for your professions, under your waypoint's and above the route: "In these
-- modes where we're doing professions on the side, they aren't really part of the route. I'd like to see
-- them move to the very top, just above the current focus item ... we're looking for these herbs. It's a
-- standing item." Shown while profession steps are on the minimap, the needle or the small arrow (on the
-- route they're steps in the list); hidden with nothing of yours near that still raises your skill.
-- Pure: the line's words. names: herbs or ore near you (nearest first); ranks: { [prof] = rank }; step:
-- the small arrow's step text, if it has one.
function M.ProfLine(names, ranks, step)
    if step then return step end
    if not names or #names == 0 then return nil end
    local shown = {}
    for i = 1, math.min(3, #names) do shown[i] = names[i] end
    local skills = {}
    for prof, rank in pairs(ranks or {}) do skills[#skills + 1] = string.format("%s %d", prof, rank) end
    table.sort(skills)
    return "Looking for: " .. table.concat(shown, ", ") .. (#names > 3 and string.format(" and %d more", #names - 3) or "")
        .. (#skills > 0 and ("  (" .. table.concat(skills, ", ") .. ")") or "")
end
-- A profession step's icon: its profession's, else its kind's.
function M.ProfStepIcon(g)
    local prof = g.prof or tostring(g.key):match("^train:(.+)$") or tostring(g.key):match("^skill:(.+)$")
    local kind = theme().kinds[ns.nav:StopKind(g)]
    return prof and ns.disposition and ns.disposition.PROF_ICON[prof] or kind and kind.icon or ns.nearby.ICON.Herbalism
end
M.PROF_PAD = 6   -- (0.35.649) pixels above the professions' line in the Flow Router
function M.MakeProfRow(f)
    local w = CreateFrame("Button", nil, f)
    w:SetHeight(ROW_H - 2)
    w.bg = w:CreateTexture(nil, "BACKGROUND"); w.bg:SetAllPoints()
    w.icon = w:CreateTexture(nil, "ARTWORK")
    w.icon:SetSize(ROW_H - 6, ROW_H - 6); w.icon:SetPoint("LEFT", 2, 0)
    w.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    w.leg = w:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    w.leg:SetPoint("RIGHT", -4, 0)
    w.text = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.text:SetPoint("LEFT", w.icon, "RIGHT", 6, 0)
    w.text:SetPoint("RIGHT", w.leg, "LEFT", -6, 0)
    w.text:SetJustifyH("LEFT"); w.text:SetWordWrap(false)
    w:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- Left: opens your profession step; with none, the nearest herb or vein stays on the map a while, as a
    -- step opened from the Flow Tracker does. Right: the menu.
    w:SetScript("OnClick", M.ProfLineClick)
    -- (26.52.64) Pointing at it: the map shows the place it's about (M.HoverProf), and the tooltip says it in words.
    function w:Tip()
        local T, stop = M.ProfPointed()
        local o = ns.profTarget.About(T, stop, M.OffShownMap(T and T.point))
        o.click = M.ProfLineWords(T)
        ns.Tip(self, "ANCHOR_RIGHT")
        ns.profTarget.Fill(GameTooltip, T, o)
        GameTooltip:Show()
    end
    ns.hoverList.Cover(w, ROW_H, ROW_H - 2)
    w:SetScript("OnEnter", function(self)
        M.hover:Enter(self)
        M.HoverProf(self)
        self:Tip()
    end)
    w:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        M.hover:Leave(self)
    end)
    -- (26.52.64: the words are the place the profession arrow or the minimap's pointer goes to, ProfTarget.lua.
    -- With a step far off and a herb near, the line named the step while the pointer went to the herb.)
    function w:Update()
        local NB, PT = ns.nearby, ns.profTarget
        local T, near = PT.Now()
        if not T then self:Hide() return false end   -- (0.35.635: off: nowhere; and nothing to go to)
        -- (26.52.125: the step and your gathering professions are tabs, ProfDrawer.lua; this line is for when they're off.)
        if ns.profDrawer and ns.profDrawer.Covers(T) then self:Hide() return false end
        local g, c = T.goal, theme().profSide
        if T.kind == "node" then
            local prof = T.spot.prof
            c = NB.COLOR[prof]
            self.icon:SetTexture(NB.ICON[prof])
            local rank = ns.api.Skill(prof)
            self.text:SetText(M.ProfLine(PT.Names(near), { [prof] = (rank or 0) > 0 and rank or nil }))
        else
            self.icon:SetTexture(M.ProfStepIcon(g))
            self.text:SetText(M.ProfLine(nil, nil, ns.craftFirst.Text(g) or "Your next profession step"))
        end
        self.bg:SetColorTexture(c[1], c[2], c[3], 0.12)
        self.leg:SetText(T.kind == "here" and "here" or T.d and string.format("%d yd", math.floor(T.d)) or "")
        self:Show()
        return true
    end
    w:Hide()
    return w
end

-- "?" help: a small legend drawn with the same handle and (o) marker as the rows.
local function buildHelp(f)
    local q = CreateFrame("Button", nil, f)
    q:SetSize(18, 18)
    q:SetPoint("RIGHT", f.header, "RIGHT", -6, 0)
    q:SetFrameLevel(f.header:GetFrameLevel() + 2)   -- above the header bar
    q.ring = q:CreateTexture(nil, "BACKGROUND")
    q.ring:SetAllPoints(); q.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    q.text = q:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    q.text:SetPoint("CENTER"); q.text:SetText("?")

    local pop = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
    pop:SetSize(250, 108)
    pop:SetPoint("TOPRIGHT", q, "BOTTOMRIGHT", 0, -4)
    pop:SetFrameStrata("TOOLTIP")
    if pop.SetBackdrop then
        pop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        pop:SetBackdropColor(0.02, 0.02, 0.03, 0.97)
    end
    local function line(y, handle, text)
        local fs = pop:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", handle and 30 or 8, y - 2); fs:SetPoint("TOPRIGHT", -8, y - 2)
        fs:SetJustifyH("LEFT"); fs:SetText(text)
        if handle then
            local h = M.MakeHandle(pop, ROW_H - 2, handle == "down")
            h:SetPoint("TOPLEFT", 8, y); h:EnableMouse(false)
            h.active = handle == "active"
            pop[handle] = h
        end
    end
    line(-8, "go", "Do this first (Ctrl+click: only this)")
    line(-36, "down", "The same, for a step on your way")
    line(-56, "active", "Where you're heading: always the top row")
    line(-76, nil, "Click a step's name to open it. Right-click to skip it or for more.")
    pop:Hide()
    function q:Paint(hot)
        local c = theme().route
        self.ring:SetVertexColor(c[1], c[2], c[3], hot and 0.55 or 0.25)
        if pop.SetBackdropBorderColor then pop:SetBackdropBorderColor(c[1], c[2], c[3], 1) end
    end
    q:Paint(false)
    q:SetScript("OnEnter", function(self)
        self:Paint(true)
        pop.go:Paint(false); pop.down:Paint(false); pop.active:Paint(false)  -- follow the current route colour
        pop:Show()
    end)
    q:SetScript("OnLeave", function(self) self:Paint(false); pop:Hide() end)
    return q
end

-- rest: between its rows, for M.Make
local function buildList(rest)
    local f = CreateFrame("Frame", "FlowMapRoute", WorldMapFrame)
    f:HookScript("OnShow", function()
        ns.planJob.Hurry("route")   -- (26.53.55: a route being worked out is served first now)
        local ok, err = pcall(M.RouterShown)
        if not ok then M.NoteError("the Flow Router's list", err) end
    end)
    f:SetFrameStrata("HIGH")
    f:EnableMouse(false)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    -- Near-black, so the map doesn't show through behind the list.
    f.bg:SetColorTexture(0.015, 0.015, 0.025, 0.985)

    -- The roll-up bar: always visible. A dark header with an orange accent,
    -- a map icon, the title, and a +/- button on the right.
    local t = CreateFrame("Button", "FlowMapRouteToggle", f)
    t:SetHeight(26)
    t:SetPoint("TOPLEFT", 0, 0)
    t:SetPoint("TOPRIGHT", 0, 0)
    local o = theme().arrow
    t.bg = t:CreateTexture(nil, "BACKGROUND")
    t.bg:SetAllPoints()
    t.bg:SetColorTexture(0.11, 0.09, 0.06, 0.97)
    t.accent = t:CreateTexture(nil, "BORDER")
    t.accent:SetPoint("TOPLEFT"); t.accent:SetPoint("BOTTOMLEFT")
    t.accent:SetWidth(4)
    t.accent:SetColorTexture(o[1], o[2], o[3], 1)
    t.line = t:CreateTexture(nil, "BORDER")
    t.line:SetPoint("BOTTOMLEFT"); t.line:SetPoint("BOTTOMRIGHT")
    t.line:SetHeight(1)
    t.line:SetColorTexture(o[1], o[2], o[3], 0.8)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(18, 18)
    t.icon:SetPoint("LEFT", 10, 0)
    t.icon:SetTexture("Interface\\Icons\\INV_Misc_Map_01")
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    t.text:SetPoint("LEFT", t.icon, "RIGHT", 8, 0)
    t.state = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    t.state:SetPoint("RIGHT", -32, 0)
    t.pm = t:CreateTexture(nil, "ARTWORK")
    t.pm:SetSize(18, 18)
    t.pm:SetPoint("RIGHT", -8, 0)
    t.hl = t:CreateTexture(nil, "HIGHLIGHT")
    t.hl:SetAllPoints()
    t.hl:SetColorTexture(o[1], o[2], o[3], 0.12)
    t:SetScript("OnClick", function()
        M:SetDrawer(collapsed())
    end)
    t:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine(collapsed() and "Show Flow's routed quest list" or "Hide it and use the game's own map and quest log")
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.toggle = t
    t:Hide()  -- the square map button opens and closes the drawer now

    -- How to use it, and which route to follow.
    -- Header: Flow's title bar (Theme.lua), like the Flow Tracker's and
    -- Flow Seller's; Flow's logo for the route (0.35.827; it was a spyglass), "?" help on the right.
    local hd = ns.theme:TitleBar(f, "Flow Router", ns.theme.LOGO)
    f.header = hd
    f.hint = hd   -- (older name: shown and hidden with the list)
    f.help = buildHelp(f)   -- how to use it: the "?" on the right

    local function choice(y, mode, text, tip)
        local cb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        cb:SetSize(20, 20)
        cb:SetPoint("TOPLEFT", 6, y)
        cb.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        cb.label:SetText(text)
        cb.mode = mode
        cb:SetScript("OnClick", function()
            ns.nav:SetMode(mode)
            M:Redraw()
        end)
        cb:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return cb
    end
    f.modeQuests = choice(-30, "quests", "Quests only",
        "Only the quests already in your log: their objectives, then turn-ins.")
    f.modeOptimal = choice(-48, "optimal", "Follow optimal path",
        "Everything worth doing nearby: your quests plus quests to pick up, trainers, and fishing or gathering when it's on the way.")

    -- Include professions (trainers to learn/raise them, and skill-up steps).
    local pc = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    pc:SetSize(20, 20)
    pc:SetPoint("TOPLEFT", 26, -68)
    pc.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pc.label:SetPoint("LEFT", pc, "RIGHT", 2, 0)
    pc.label:SetText("Include professions")
    pc:SetScript("OnClick", function(self)
        ns.nav:SetKind("professions", self:GetChecked() and true or false)
        M:Redraw()
    end)
    pc:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Trainers for professions you plan or have capped, and fishing / mining stops when a skill is behind your level.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    pc:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.profs = pc

    -- Show skipped steps (greyed out at the end of the list; click to clear the skip).
    local hc = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    hc:SetSize(20, 20)
    hc:SetPoint("TOPLEFT", 170, -92)
    hc.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hc.label:SetPoint("LEFT", hc, "RIGHT", 2, 0)
    hc.label:SetText("Show skipped steps")
    hc:SetScript("OnClick", function(self)
        ns.db.nav.showHidden = self:GetChecked() and true or false
        M:Redraw()
    end)
    hc:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Right-click any step (here or on the map) to skip it. Tick this to see the skipped ones, and click one to clear the skip.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    hc:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.showHidden = hc

    -- Show the route on the map (dotted trail, points); off = the list only.
    local rc = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    rc:SetSize(20, 20)
    rc:SetPoint("TOPLEFT", 170, -68)
    rc.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rc.label:SetPoint("LEFT", rc, "RIGHT", 2, 0)
    rc.label:SetText("Show route on map")
    rc:SetScript("OnClick", function(self) ns.db.nav.mapLines = self:GetChecked() and true or false; M:Redraw() end)
    f.showLines = rc
    hc:Hide(); hc.label:Hide()  -- skipped steps are always listed now

    -- One dropdown for the route instead of the checkboxes above (which
    -- couldn't reach Completionist, and had professions as an odd sub-box):
    -- "Route: Optimal, professions on" opens the same list as the arrow's
    -- right-click menu. (The map's route on/off button sits above Flow's
    -- drawer button, so the checkbox for it goes too.)
    for _, cb in ipairs({ f.modeQuests, f.modeOptimal, pc, rc }) do cb:Hide(); cb.label:Hide(); cb.retired = true end
    local dd = CreateFrame("Button", nil, f)
    dd:SetHeight(22)
    dd:SetPoint("TOPLEFT", 8, -30); dd:SetPoint("TOPRIGHT", -8, -30)
    dd.bg = dd:CreateTexture(nil, "BACKGROUND"); dd.bg:SetAllPoints()
    dd.bg:SetColorTexture(1, 1, 1, 0.06)
    dd.hl = dd:CreateTexture(nil, "HIGHLIGHT"); dd.hl:SetAllPoints()
    dd.hl:SetColorTexture(1, 1, 1, 0.08)
    dd.text = dd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dd.text:SetPoint("LEFT", 8, 0); dd.text:SetPoint("RIGHT", -20, 0); dd.text:SetJustifyH("LEFT")
    dd.arms = { dd:CreateLine(nil, "ARTWORK"), dd:CreateLine(nil, "ARTWORK") }
    for k, l in ipairs(dd.arms) do                         -- a small down chevron: "opens a list"
        l:SetThickness(1.5)
        l:SetStartPoint("RIGHT", dd, -14 + (k == 1 and -4 or 4), 2)
        l:SetEndPoint("RIGHT", dd, -14, -2)
        l:SetColorTexture(1, 1, 1, 0.8)
    end
    dd:SetScript("OnClick", function() ns.menu:Open(ns.menu:RouteItems()) end)
    dd:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Choose the route", 1, 1, 1)
        GameTooltip:AddLine("Tick what the route includes (current quests, new quests, training, professions...), send the arrow to the nearest repairer or vendor, and pick the order.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    dd:SetScript("OnLeave", function() GameTooltip:Hide() end)
    function dd:Update()
        -- What the route includes (the menu's ticks), in a few words; or
        -- the dungeon run, while "Only the dungeon run" is on (Dungeons.lua).
        local N = ns.nav
        local what = N.KindsSummary(function(k) return N:Includes(k) end)
        local D = ns.dungeons
        if D and D.RunOnly and D:RunOnly() then
            what = "Dungeon run: " .. ((D.RunRec() and D.RunRec().name) or "?")
        end
        local PF = ns.profFocus
        if PF and PF.On() then what = PF.BarText(1) end
        if ns.focus.State() == "lines" then what = ns.focus.StateText()   -- (26.53.214)
        else what = ns.routeMode.Ask("short") or ns.routeMode.Ask("title") or what end
        self.text:SetText("|cffffd200Route:|r " .. what)
    end
    f.routeDrop = dd

    -- Route state (XpValue.lua): one row of radios, each in its route colour.
    -- Custom route (orange) is on from the moment you change the route yourself
    -- (a ^ in the list below) until nothing of yours is left in it; Auto or
    -- Shortest undoes it at once.
    -- (26.53.256) The third is a button with words: "Build a custom route" opens Flow Planner on the route you have, "Edit custom route"
    -- once you're on one. It's the one way in (there was a radio that did nothing until you had one, and "Plan" over it).
    f.sorts = {}
    local SORTS = {
        { "auto", ns.focusMode.NAME, 6, ns.focusMode.TIP },
        { "distance", "Shortest", 68, "Shortest path: the nearest steps first, in the zones you ticked. Quests 3 or more levels above you wait. Change the order yourself and it's a Custom route." },
    }
    for _, sdef in ipairs(SORTS) do
        local rb = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
        rb:SetSize(20, 20)
        rb:SetPoint("TOPLEFT", sdef[3], -58)
        rb.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        rb.label:SetPoint("LEFT", rb, "RIGHT", 1, 0)
        rb.label:SetText(ns.theme:ModeText(sdef[1], sdef[2]))
        rb.mode = sdef[1]
        rb:SetScript("OnClick", function() ns.routeMode.Choose(sdef[1]); M:Redraw() end)
        rb:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(sdef[4], 1, 1, 1, true)
            local lead = ns.routeMode.Lead()
            if lead and ns.routeMode.Order() ~= sdef[1] then GameTooltip:AddLine("Click: " .. lead.words .. " ends, and your route goes by this.", 1, 0.82, 0, true) end
            GameTooltip:Show()
        end)
        rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.sorts[#f.sorts + 1] = rb
    end
    local cb = ns.theme.PanelButton(f, "", 130, 20)
    cb:SetPoint("TOPLEFT", M.CUSTOM_X, -58); cb:SetPoint("TOPRIGHT", -8, -58)
    cb.mode, cb.label = "custom", cb:GetFontString()
    cb.lit = cb:CreateTexture(nil, "OVERLAY")   -- (a line under it while you're on one, where the other two have their dot)
    cb.lit:SetPoint("BOTTOMLEFT", 3, 0); cb.lit:SetPoint("BOTTOMRIGHT", -3, 0); cb.lit:SetHeight(2)
    function cb:SetChecked(on)
        local r = ns.theme:ModeColor("custom")
        self.lit:SetColorTexture(r[1], r[2], r[3], 1)
        self.lit:SetShown(on and true or false)
    end
    function cb:GetChecked() return self.lit:IsShown() end
    cb:SetScript("OnClick", function() GameTooltip:Hide(); ns.planView.Entry().func(); M:Redraw() end)
    ns.TipOnHover(cb, function() local e = ns.planView.Entry() return { e.text, e.tip } end)
    f.sorts[#f.sorts + 1] = cb

    -- (26.53.195) What leads the route in place of the three, right under them: "Professions mode: Cooking". A click changes it.
    f.lead = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.lead:SetPoint("TOPLEFT", 10, -M.TITLE_TOP + 2)
    f.lead:SetPoint("TOPRIGHT", -8, -M.TITLE_TOP + 2)
    f.lead:SetJustifyH("LEFT"); f.lead:SetWordWrap(false)
    f.modeBtn = ns.routeMode.Cover(f, f.lead)

    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.title:SetJustifyH("LEFT")
    function f:PlaceTitle(led)
        if self.led == led then return end
        self.led = led
        local y = -M.TITLE_TOP - (led and M.LEAD_H or 0)
        self.title:ClearAllPoints()
        self.title:SetPoint("TOPLEFT", 8, y)
        self.title:SetPoint("TOPRIGHT", -8, y)
    end
    f:PlaceTitle(false)

    -- Your own waypoint (Waypoint.lua), when you've set one: a green line
    -- above the route, not a step in it. The arrow follows it (orange) until
    -- you get there or clear it; the route below carries on as it was.
    f.wp = M.MakeWaypointRow(f)
    f.profRow = M.MakeProfRow(f)   -- (0.35.623; there while ProfDrawer.lua's tabs are off)
    ns.nav.OnCtrl(M.PaintUp)

    -- Each row: [^] handle, then the step.
    --   ^ handle    "Do this first" (26.52.101): the step goes to the top, the route you were on
    --               carries on after it, and it gets the (o); Ctrl+click: only its quest; hovering
    --               it previews that route
    --   (o)         the step you're heading to, always the top row
    --   row hover   the step's details (quest objectives and text)
    --   row click   open it (its card)
    --   right-click menu
    f.rows = {}
    -- (0.35.857) Pointing down the list: each row's mouse area covers the gap to
    -- the next, and the map goes back to your step only once the mouse has left
    -- the rows for a moment (HoverList.lua): no flicker of your step between rows.
    M.hover = M.hover or ns.hoverList.New("Flow Router", function() M.HoverClear() end)
    local hover = M.hover
    f.way = M.MakeWayHead(f)   -- (26.53.37: "On your way", over the professions and what's done in passing)
    f.ways = {}
    -- down: a row of "On your way": its chevron points down, at the steps
    function f.NewRow(i, down)
        local r = CreateFrame("Button", nil, f)
        r:SetHeight(ROW_H - 2)
        r:SetPoint("TOPLEFT", 8, -102 - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", -8, -102 - (i - 1) * ROW_H)
        ns.hoverList.Cover(r, ROW_H, ROW_H - 2)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.1)
        r.lit = M.RowLight(r)
        r.go = M.MakeHandle(r, ROW_H - 2, down)
        r.go:SetPoint("LEFT", 0, 0)
        -- The ^'s own words, again as Ctrl goes down and up (M.PaintUp).
        function r.go:UpTip()
            ns.Tip(self, "ANCHOR_RIGHT")
            local g = self:GetParent().goal
            for n, l in ipairs(M.UpTipLines(ns.nav.OrderWords(), ns.nav.CtrlHeld(), ns.focus.State() == "lines", self.down, g and ns.nav.AddKind(g) or nil)) do
                if n == 1 then GameTooltip:AddLine(l) else GameTooltip:AddLine(l, 1, 1, 1, true) end
            end
        end
        r.go:SetScript("OnEnter", function(self)
            M.hotUp = self
            self:Paint(true); ns.nav:ClickCursor(true)
            local row = self:GetParent()
            hover:Enter(self)
            hoverKey, hoverSolo = row.key, false   -- (as it was when the row's own leave came first)
            if M.none then setNone(nil); M.Pointed() end
            ns.Tip(self, "ANCHOR_RIGHT")
            if self.active then
                M:Preview(nil)   -- (another row's preview, kept while the mouse moved here, goes)
                -- (0.35.786: the dot makes what you're heading to your whole route: OnlyQuest.lua.)
                local it = row.goal and ns.onlyQuest.StepItem(row.goal)
                GameTooltip:AddLine("Where you're heading")
                if it then
                    GameTooltip:AddLine("Click: " .. it.text .. ".", 1, 1, 1, true)
                    GameTooltip:AddLine(it.tip, 0.8, 0.8, 0.8, true)
                end
            else
                M:Preview(row.key)
                self:UpTip()
            end
            if self.selected then
                GameTooltip:AddLine("Gold square: the quest you selected on the game's map." .. (self.active and "" or " Click to make it Flow's next step too."),
                    M.GOLD[1], M.GOLD[2], M.GOLD[3], true)
            end
            GameTooltip:Show()
        end)
        r.go:SetScript("OnLeave", function(self)
            M.hotUp = nil
            self:Paint(false); ns.nav:ClickCursor(false)
            GameTooltip:Hide()
            hover:Leave(self)   -- (the step and its preview stay until the mouse settles elsewhere)
        end)
        r.go:SetScript("OnClick", function(self)
            local row = self:GetParent()
            M:Preview(nil)
            if self.active then
                if row.goal then ns.onlyQuest.StepItem(row.goal).func() end
            elseif row.key then
                -- (26.52.101) What "Do this first" does everywhere, with Ctrl too (Nav.lua N.CustomAdd).
                ns.nav:PutFirst(row.key, ns.nav.CtrlHeld(), row.goal and (row.goal.text or row.goal.title) or nil)
            end
            GameTooltip:Hide()
            M:Redraw()
        end)
        r.leg = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.leg:SetPoint("RIGHT", 0, 0)
        r.leg:SetJustifyH("RIGHT")
        r.leg:SetWordWrap(false)   -- (a long reason is cut with "...", never spilled out of the Router)
        -- (0.35.786) D or 2/10: the dungeon or the quest line it's part of (QuestLine.lua).
        r.badge = ns.questLine and ns.questLine.MakeBadge(r) or nil
        if r.badge then r.badge:SetPoint("RIGHT", r.leg, "LEFT", -4, 0) end
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", r.go, "RIGHT", 5, 0)
        r.text:SetPoint("RIGHT", r.badge or r.leg, "LEFT", -6, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r:SetScript("OnEnter", function(self)
            if self.more then
                ns.Tip(self, "ANCHOR_RIGHT")
                for k, l in ipairs(self.more) do GameTooltip:AddLine(l, k == 1 and 1 or 0.85, k == 1 and 1 or 0.85, k == 1 and 1 or 0.85, true) end
                GameTooltip:Show()
                return
            end
            if self.fold then
                ns.Tip(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine((M.FoldWords(self.fold, self.foldSteps or {}, M.openFolds[self.fold])), 1, 1, 1)
                for k, g in ipairs(self.foldSteps or {}) do
                    if k > 12 then GameTooltip:AddLine(string.format("and %d more", #self.foldSteps - 12), 0.6, 0.6, 0.6) break end
                    GameTooltip:AddLine((g.text or g.title or "?") .. "  |cffff7070" .. tostring(ns.nav.ShortBlocked(g)) .. "|r", 0.7, 0.7, 0.7)
                end
                GameTooltip:AddLine(M.openFolds[self.fold] and "Click: fold them away." or "Click: list them.", 0.4, 0.8, 1)
                GameTooltip:Show()
                return
            end
            local g = self.blocked or self.goal
            if not g then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            local footer
            if self.isHidden then footer = "Skipped. Click to clear the skip."
            elseif self.blocked then footer = "Joins the route by itself once that's sorted. Right-click: menu."
            elseif self.way then footer = ns.stepMenu.LEFT_WORDS
            else footer = "Click: open it. ^: do it first. Right-click: only this, and more." end
            if not self.blocked then ns.nav:ClickCursor(true) end
            ns.stepTip.Keep(self)
            ns.nav:FillTooltip(GameTooltip, g, footer)
            GameTooltip:Show()
            hover:Enter(self)
            M.PointAt(self.key, g)
        end)
        r:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
            ns.nav:ClickCursor(false)
            hover:Leave(self)
        end)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, button)
            M:Preview(nil)
            if self.more then   -- (26.53.37: the rest of what's done on the way)
                M.waysOpen = not M.waysOpen
                GameTooltip:Hide()
                M._updateList()
                return
            end
            if self.fold then   -- (0.35.708) open or close the fold
                M.openFolds[self.fold] = not M.openFolds[self.fold] or nil
                GameTooltip:Hide()
                if M._updateList then M._updateList() end
                return
            end
            local g = self.blocked or self.goal
            local left = self.way and button ~= "RightButton"   -- (26.53.95: under "On your way" a left click has the menu too)
            if self.isHidden then
                ns.nav:Unhide(self.key)        -- either click brings it back
            elseif (left or button == "RightButton") and g then
                local SM = ns.stepMenu   -- (26.53.42: one list for every step's menu)
                local items = SM.Items(g, { owner = self, blocked = self.blocked ~= nil, left = left })
                for _, it in ipairs(ns.lookEye and ns.lookEye.MenuItems(g, self.members) or {}) do items[#items + 1] = it end   -- (26.52.93: Flow Look)
                for _, it in ipairs(ns.focus and ns.focus.MenuItems(g) or {}) do items[#items + 1] = it end
                SM.AddProf(items, g)
                if not left then
                    items[#items + 1] = { sep = true }
                    for _, it in ipairs(ns.menu:RouteItems()) do items[#items + 1] = it end
                end
                ns.menu:Open(items)
            elseif self.blocked then
                ns:Print((g.text or "that step") .. ": " .. (g.blockedBy or "blocked"))
            elseif g then
                ns.nav:OpenStop(g, self)
            end
            M:Redraw()
        end)
        return r
    end
    for i = 1, MAX_ROWS do
        f.rows[i] = f.NewRow(i)
        if rest then rest() end
    end
    return f
end

-- (26.53.37) The Flow Router's "On your way": its heading (a click folds the section away, and brings it back), your
-- professions' tabs under it, then the steps done in passing. What's in it is OnYourWay.lua's, the same as in the Flow Tracker.
-- (26.53.167) The heading is a bar, and all of it stands in a light panel under it (UI/Drawer.lua).
M.waysOpen = false     -- "and N more" clicked
M.WAY_LEAVE = 4        -- rows of the ordered steps there's always room for under it
function M.WayFolded() return ns.db.nav.wayFolded == true end
function M.MakeWayHead(f)
    local w = CreateFrame("Button", nil, f)
    w:SetHeight(M.WAY_HEAD)
    w.sign = w:CreateTexture(nil, "ARTWORK")
    w.sign:SetSize(14, 14); w.sign:SetPoint("LEFT", 5, 0)
    w.text = w:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    w.text:SetPoint("LEFT", w.sign, "RIGHT", 5, 0); w.text:SetPoint("RIGHT", -4, 0)
    w.text:SetJustifyH("LEFT"); w.text:SetWordWrap(false)
    w.hl = w:CreateTexture(nil, "HIGHLIGHT"); w.hl:SetAllPoints()
    w.hl:SetColorTexture(1, 1, 1, 0.12)
    w:SetScript("OnClick", function()
        ns.db.nav.wayFolded = not M.WayFolded() or nil
        GameTooltip:Hide()
        M._updateList()
    end)
    ns.TipOnHover(w, function()
        return { ns.onYourWay.TITLE, "Your professions here, and what your quests need that's found all over the area. Get it while you go to the steps below; the arrow doesn't lead to it. Point at one to see where it is.",
            M.WayFolded() and "Click: open it." or "Click: fold it away." }
    end)
    w:Hide()
    return w
end
-- The section's bar and panel, where head (M.HeadLayout's) puts them; nil: none. One that can't be drawn is left out: the
-- heading and the rows stand without it.
M.WAY_X = 4   -- from the Router's sides: a little wider than the rows
function M.PaintWay(f, head)
    local ok, err = pcall(function()
        if not (head and head.way) then
            if f.wayDrawer then f.wayDrawer:Hide() end
            return
        end
        f.wayDrawer = f.wayDrawer or ns.ui.Drawer(f, { left = M.WAY_X, right = M.WAY_X, edge = true })
        f.wayDrawer:Put(head.way, M.WAY_HEAD, head.foot)
    end)
    if ok then return true end
    M.NoteError("the panel of On your way", err)
    if f.wayDrawer then pcall(f.wayDrawer.Hide, f.wayDrawer); f.wayDrawer.flowLooks = nil end
    return false
end
-- Pure: the section's rows. list: OnYourWay.lua's OW.List; open: "and N more" clicked; most: rows there's room for
-- -> { { goal, i } | { more = its words, tip = its tooltip's lines } }
function M.WayRows(list, open, most)
    local OW, out = ns.onYourWay, {}
    if #list == 0 or most < 1 then return out end
    local show, last = OW.Cut(#list, open, most)
    for k = 1, show do out[k] = list[k] end
    if last then
        local rest = {}
        for k = show + 1, #list do rest[#rest + 1] = list[k].goal end
        local words, tip = OW.MoreWords(rest, last == "fewer", show == 0)
        out[#out + 1] = { more = words, tip = tip }
    end
    return out
end

-- (0.35.708) "Is there anything we can do about these gray quests at the bottom?" 18 steps held off the
-- route, one row each: 8 inside dungeons, 5 until a level or a group, 4 turn-ins waiting for those, 1 that
-- needs an item. Now the ones of a kind fold into one line that opens on a click; a step you can do
-- something about now (an item to get) keeps its own row, above them.
M.FOLDS = {
    { kind = "dungeon", match = { "^Inside ", "^Handed in inside " } },
    { kind = "level", match = { "^elite, hard to solo", "^level %d+ quest" } },
    { kind = "turnin", match = { "^Its quest isn't finished yet" } },
    { kind = "lean", match = {} },   -- (new quests that wait: goal.leanHeld, LeanLog.lua)
}
M.openFolds = M.openFolds or {}
-- Pure: which fold a held step goes in, or nil (its own row).
function M.FoldOf(goal)
    local why = type(goal) == "table" and goal.blockedBy
    if type(why) ~= "string" then return nil end
    if goal.leanHeld then return "lean" end
    for _, f in ipairs(M.FOLDS) do
        for _, pat in ipairs(f.match) do if why:find(pat) then return f.kind end end
    end
    -- (0.35.814) Any other step held until a level (goal.heldAt) goes in the level fold too: the rest of a
    -- quest that waits for its level-35 objective ("the quest waits for Silithid Invader ..., so this waits
    -- too: back on the route at level 33") had rows of their own above the fold, as if there were something
    -- to do about them now.
    if tonumber(goal.heldAt) then return "level" end
    return nil
end
-- Pure: a fold's line. kind; steps: its held steps. -> text, right-hand words
function M.FoldWords(kind, steps, open)
    local n = #steps
    local sign = open and "|cffffd200-|r " or "|cffffd200+|r "
    if kind == "dungeon" then
        local names, count = {}, 0
        for _, g in ipairs(steps) do
            local name = tostring(g.blockedBy or ""):match("^Inside ([^:]+):") or tostring(g.blockedBy or ""):match("^Handed in inside ([^:]+):")
            if name and not names[name] then names[name] = true; count = count + 1 end
        end
        return sign .. string.format("|cff9a9a9a%d step%s in %d dungeon%s|r", n, n == 1 and "" or "s", count, count == 1 and "" or "s"),
               "|cffff7070Flow menu, Dungeons|r"
    elseif kind == "level" then
        local lo, hi
        for _, g in ipairs(steps) do
            local lv = tonumber(tostring(g.blockedBy or ""):match("at level (%d+)"))
            if lv then lo, hi = math.min(lo or lv, lv), math.max(hi or lv, lv) end
        end
        local at = lo and (lo == hi and string.format("at level %d", lo) or string.format("at level %d-%d", lo, hi)) or "later"
        return sign .. string.format("|cff9a9a9a%d step%s until you level or group|r", n, n == 1 and "" or "s"), "|cffff7070" .. at .. "|r"
    elseif kind == "lean" then
        return sign .. string.format("|cff9a9a9a%d new quest%s for later|r", n, n == 1 and "" or "s"), "|cffff7070finish yours first|r"
    end
    return sign .. string.format("|cff9a9a9a%d turn-in%s waiting for their quest|r", n, n == 1 and "" or "s"), "|cffff7070click to show|r"
end
-- Pure: the route part of the list (0.35.861). plan: { { goal, leg } }; fold: Areas.lua's AR.FoldOf(plan) or nil.
-- -> entries: { stop, i } for a step's own row; { stop, i, members, leg } for an area's kills on one row,
--    at the first of them, with the yards of all of them.
function M.RouteEntries(plan, fold)
    local out, at = {}, {}
    for i, s in ipairs(plan or {}) do
        local lead = fold and fold.leadOf[i] or i
        if lead == i then
            local e = { stop = s, i = i, members = fold and fold.members[i] or nil }
            if e.members then e.leg = s.leg or 0 end
            out[#out + 1] = e
            at[i] = e
        elseif at[lead] then
            at[lead].leg = (at[lead].leg or 0) + (s.leg or 0)
        end
    end
    return out
end
-- Pure: the held part of the list. blocked: the held steps; open: { [kind] = true }.
-- -> entries: { blocked = goal } for a row of its own or an opened fold's step, { fold = kind, steps } for a fold's line
function M.FoldBlocked(blocked, open)
    local out, byKind = {}, {}
    for _, b in ipairs(blocked or {}) do
        local kind = M.FoldOf(b)
        if kind then
            byKind[kind] = byKind[kind] or {}
            table.insert(byKind[kind], b)
        else
            out[#out + 1] = { blocked = b }
        end
    end
    for _, f in ipairs(M.FOLDS) do
        local steps = byKind[f.kind]
        if steps then
            out[#out + 1] = { fold = f.kind, steps = steps }
            if open and open[f.kind] then
                for _, b in ipairs(steps) do out[#out + 1] = { blocked = b, folded = true } end
            end
        end
    end
    return out
end

-- A locked step's reason in the Router's list: as wide as its words, never
-- wider than its column (the step's name gets the rest of the 300).
M.REASON_W = 130
function M.ReasonWidth(textWidth) return math.min((textWidth or 0) + 2, M.REASON_W) end
-- (Tests) the rows of the Router's list, once it's built.
function M._ListRows() return list and list.rows end

-- The Flow Router's list scrolls (0.35.500). "It is showing me that I have 28
-- steps, but it only shows me the next 10 ... and it's still not all 28. Can
-- we make it so that I can view all of the different items?" Every step of
-- the route is in the list now, then the held ones, the ones overseas and the
-- hidden ones; the mouse wheel moves through them.
M.SCROLL_STEP = 3
-- Pure: the first row's place in the whole list, kept inside it.
function M.ScrollClamp(offset, total, fit)
    local most = math.max(0, (total or 0) - math.max(fit or 0, 1))
    return math.max(0, math.min(tonumber(offset) or 0, most))
end
-- Pure: the line under the rows when there's more than fits. nil: all shown.
--   steps: on the route; held: held back, overseas or hidden
function M.ScrollNote(offset, fit, total, steps, held)
    if (total or 0) <= (fit or 0) then return nil end
    local last = math.min(total, offset + fit)
    -- (One short line, 0.35.502: two lines ran into the last row. How many are
    -- steps and how many are held back is in the title above the rows.)
    local _, _ = steps, held
    return string.format("Rows %d-%d of %d: scroll with the mouse wheel", offset + 1, last, total)
end

-- The words at a row's right end. narrow: a reason, in a column of its own width (M.ReasonWidth)
function M.SayRight(leg, words, narrow)
    narrow = narrow and true or false
    if not ns.ui.Say(leg, words) and leg.narrow == narrow then return end
    leg.narrow = narrow
    leg:SetWidth(0)
    if narrow then leg:SetWidth(M.ReasonWidth(leg.GetUnboundedStringWidth and leg:GetUnboundedStringWidth() or leg:GetStringWidth())) end
end

-- One row of "On your way". e: M.WayRows'
function M.FillWayRow(r, e)
    r.fold, r.foldSteps, r.members, r.isHidden, r.blocked = nil, nil, nil, false, nil
    r.way = true
    r.more = e.more and e.tip or nil
    M.SayRight(r.leg, "")
    if e.more then
        r.key, r.goal = "ways", nil
        r.go:Hide()
        ns.ui.Say(r.text, "|cff888888" .. e.more .. "|r")
    else
        r.key, r.goal = e.goal.key, e.goal
        r.go.active, r.go.selected = false, M.IsGameQuest(e.goal.key, M.GameQuest())
        r.go:Paint(r.go:IsMouseOver())
        r.go:Show()
        ns.ui.Say(r.text, ns.onYourWay.Row(e.goal))
    end
    r:Show()
    if r.badge and ns.questLine then ns.questLine.SetBadge(r.badge, r.goal) end
end
function M._WayRows() return list and list.ways, list and list.way end   -- (tests)

-- (26.53.72) The Flow Router, whole: only what's new is written (UI/Same.lua). rest: between two pieces, for M.FillRows,
-- which does this over frames; nil: all of it now. A row's words and what a click on it does change together.
local function updateList(rest)
    rest = rest or M.NoRest
    local pause = rest
    if M.opening then M.opening, rest = nil, M.NoRest end   -- (just opened: no frame without the right first step)
    if M.making and not list then M.making.Rush() end   -- (it's being made just now: the rest of that first)
    list = list or buildList()
    -- (Before anything else can fail: the list opens or closes.)
    if collapsed() or not ns.nav:PlayerPos() then list:Hide() end
    button = button or buildButton()
    button:Draw()
    local plan = ns.nav.plan
    -- Keep the panel up even with an empty route, so the mode can be switched back.
    plan = plan or {}
    if not ns.nav:PlayerPos() then list:Hide() return end
    if collapsed() then list:Hide() return end
    local okP, errP = pcall(place)
    if not okP then M.NoteError("placing the Flow Router", errP) end
    M.showing = true   -- (its OnShow has nothing to do: this fills it)
    list:Show()
    M.showing = nil
    local hidden = collapsed()
    ns.ui.Say(list.toggle.text, "Flow Router")
    if ns.ui.Say(list.toggle.state, hidden and "show" or "hide") then
        ns.ui.FoldSign(list.toggle.pm, hidden)
    end
    list.bg:SetShown(not hidden)
    list.title:SetShown(not hidden)
    list.hint:SetShown(not hidden)
    list.routeDrop:SetShown(not hidden)
    list.routeDrop:Update()
    -- (Following a party's shared route: that's what leads, and the title says so.)
    local following = (ns.party and ns.party:Following()) or (ns.partyHelp and ns.partyHelp:Joined())
    local lead = not following and ns.routeMode.Lead() or nil
    local lit = following and ns.xpValue:Mode() or ns.routeMode.Order()
    for _, rb in ipairs(list.sorts) do
        local on = lit == rb.mode
        rb:SetChecked(on)
        rb:SetShown(not hidden); rb.label:SetShown(not hidden)
        if rb.mode == "custom" then
            local words = ns.theme:ModeText("custom", ns.planView.Entry().text)
            if rb.said ~= words then rb.said = words; rb:SetText(words) end
        end
    end
    ns.ui.Say(list.lead, lead and ns.routeMode.LeadText(lead) .. "  |cff888888(click: change)|r" or "")
    list.lead:SetShown(lead ~= nil and not hidden)
    list.modeBtn:SetShown(lead ~= nil and not hidden)
    list:PlaceTitle(lead ~= nil)
    if hidden then
        -- Rolled up: only the bar remains, at the top of the area.
        for i = 1, MAX_ROWS do list.rows[i]:Hide() end
        list.wp:Hide()
        if list.profRow then list.profRow:Hide() end
        list.way:Hide()
        M.PaintWay(list, nil)
        for _, r in ipairs(list.ways) do r:Hide() end
        if ns.profDrawer then ns.profDrawer.HideAll() end
        if list.more then list.more:Hide() end
        return
    end
    rest()
    local nBlocked = ns.nav.blockedGoals and #ns.nav.blockedGoals or 0
    local profsOnly = ns.profFocus and ns.profFocus.On()
    -- (0.35.861) An area's kills are one row (Areas.lua): counted, listed and numbered as one.
    local fold = ns.areas and ns.areas.FoldOf and ns.areas.FoldOf(plan)
    -- (26.53.5) Things that drop rarely from everything around: one step for all of them, after the route's (RareDrops.lua).
    local rare = ns.rareDrops.OnWay()
    local wayList = ns.onYourWay.List(plan, ns.onYourWay.Groups())   -- (26.53.37: the groups found here; one elsewhere stays after the steps)
    local title = string.format("%s: %d steps, about %d yd%s%s%s",
        following and "Party route" or not lead and (ns.xpValue:IsCustom() and ns.theme:ModeText("custom", "Custom route")) or "Your route",
        (fold and #fold.rows or #plan) + #rare, ns.wholeWay.HeadYards(plan) or 0, plan.tailAt and " to the crossing" or "",
        nBlocked > 0 and string.format("  |cffff7070(%d blocked, listed below)|r", nBlocked) or "",
        (ns.nav.zoneNote and ("  |cff888888" .. ns.nav.zoneNote .. "|r") or "")
            .. (lead and ns.focus.State() == "first" and ("  " .. ns.theme:ModeText("custom", "(changed by you)")) or ""))   -- (professions mode: none of the three orders)
    if #plan == 0 and #rare == 0 then title = ns.routeReady.EmptyText() or profsOnly and ns.profFocus.EmptyText() or ns.routeMode.Ask("empty") or ns.routeChoices.Line() or "Nothing on this route right now. Try Route: Optimal (above)." end
    -- A dungeon run's steps on another continent (not on the route): where they are.
    local away = awayStops()
    if #plan == 0 and #away > 0 then
        title = string.format("Nothing on this continent. %s", ns.dungeons.TravelHint(away[1].cont, UnitFactionGroup("player")) or "")
    end
    -- (26.53.9) Your custom route waits: why, in the title, not only once in chat (Focus.lua).
    local waits = not following and ns.focus.WaitText()
    if waits then title = title .. "\n" .. ns.theme:ModeText("custom", waits) end
    -- Your quest log is nearly full: no new quests for now (LeanLog.lua).
    local lean = ns.leanLog.RouterLine(#plan)
    if lean then title = title .. "\n|cff9a9a9a" .. lean .. "|r" end
    ns.ui.Say(list.title, title)
    -- The title has its words now, and it can take two lines or more ("... (4 blocked, listed below)  Finish the
    -- Barrens first"): your waypoint's line, your professions' (0.35.623) and the rows go under it, one under
    -- another (0.35.279: "it runs into the first line under it").
    local wpShown = list.wp:Update()
    local okR, profShown = pcall(list.profRow.Update, list.profRow)
    if not okR then M.NoteError("the professions' line", profShown); list.profRow:Hide() end
    local tall = list.title:GetStringHeight()
    -- (26.53.37) All of it is one section, "On your way": your professions, then the steps done in passing. Folded: its
    -- heading only. Nothing in it: not even that.
    local folded = M.WayFolded()
    profShown = okR and profShown or false
    local anyProf = profShown
    if folded then list.profRow:Hide(); profShown = false end
    local function layout(tabs, kept, n)
        return M.HeadLayout(tall, wpShown, profShown, tabs, kept, (anyProf or tabs or #wayList > 0) and { rows = n, folded = folded } or nil, lead ~= nil)
    end
    -- (26.52.125) Your professions, a tab each in one row, and the drawer under them (ProfDrawer.lua).
    local PD = ns.profDrawer
    local tabs, kept = false, 0
    rest()
    if PD then
        local okD, errD = pcall(function()
            if folded then
                anyProf = anyProf or #PD.Tabs() > 0
                PD.HideAll()
                return
            end
            tabs = PD.Fill(list)
            kept = PD.FillDrawer(list, M.HeadFit(list:GetHeight(), layout(tabs, 0, 0), 99))
        end)
        if not okD then M.NoteError("your professions' tabs", errD); PD.HideAll(); tabs, kept = false, 0 end
    end
    local wayRows = folded and {} or M.WayRows(wayList, M.waysOpen, M.HeadFit(list:GetHeight(), layout(tabs, kept, 0), 99) - M.WAY_LEAVE)
    local head = layout(tabs, kept, #wayRows)
    local labels = ns.nav:PlanLabels(plan)
    rest()
    -- (From here to the rows' own words nothing rests: the head and the rows under it move together.)
    if tabs then PD.Place(head) end
    local put = ns.ui.Across
    if head.wp then put(list.wp, head.wp) end
    if head.prof then put(list.profRow, head.prof) end
    list.way:SetShown(head.way ~= nil)
    if head.way then
        put(list.way, head.way, M.WAY_X)
        ns.ui.FoldSign(list.way.sign, folded)
        ns.ui.Say(list.way.text, ns.onYourWay.TITLE .. (folded and #wayList > 0 and string.format(" (%d)", #wayList) or ""))
    end
    M.PaintWay(list, head)
    for k, e in ipairs(wayRows) do
        local r = list.ways[k]
        if not r then r = list.NewRow(k, true); list.ways[k] = r end
        put(r, head.ways - (k - 1) * ROW_H)
        M.FillWayRow(r, e)
    end
    for k = #wayRows + 1, #list.ways do list.ways[k]:Hide() end
    for i = 1, MAX_ROWS do put(list.rows[i], head.rows - (i - 1) * ROW_H) end
    M.listHead = head   -- (tests)
    local fit = M.HeadFit(list:GetHeight(), head, MAX_ROWS)
    -- Route steps first, then blocked steps (lock + reason), then (if
    -- ticked) skipped steps, greyed out.
    local blocked = ns.nav.blockedGoals or {}
    local hiddenGoals = ns.nav.hiddenGoals or {}  -- always listed, greyed out
    -- One list of rows: route steps, then blocked, then hidden. Blocked and
    -- hidden rows always get room (up to half the list), so a full route
    -- can't push them out of sight.
    local entries = {}
    -- (An area's kills: one row, at the first of them, its yards all of theirs.)
    -- (26.53.37) What's done on the way is in the section above, not among the numbered steps; these keep their numbers.
    for _, e in ipairs(M.RouteEntries(plan, fold)) do if not ns.onYourWay.Is(e.stop, e.i) then entries[#entries + 1] = e end end
    for _, g in ipairs(rare) do if not ns.rareDrops.Here(g) then entries[#entries + 1] = { way = g } end end
    local nRoute = #entries
    for _, e in ipairs(M.FoldBlocked(blocked, M.openFolds)) do entries[#entries + 1] = e end
    for _, a in ipairs(away) do entries[#entries + 1] = { away = a } end
    for _, h in ipairs(hiddenGoals) do entries[#entries + 1] = { hidden = h } end
    -- More than fits: the last row's place is the line that says so, and the wheel scrolls.
    if not list.more then
        list.more = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        list.more:SetPoint("BOTTOMLEFT", 12, 8)
        list.more:SetPoint("BOTTOMRIGHT", -12, 8)
        list.more:SetJustifyH("LEFT")
        list.more:SetWordWrap(false)
        list:EnableMouseWheel(true)
        list:SetScript("OnMouseWheel", function(_, delta) M.ScrollList(delta) end)
    end
    if #entries > fit then fit = math.max(1, fit - 1) end
    M.listOffset = M.ScrollClamp(M.listOffset, #entries, fit)
    M.listTotal, M.listFit = #entries, fit
    local off = M.listOffset
    local note = M.ScrollNote(off, fit, #entries, nRoute, #entries - nRoute)
    ns.ui.Say(list.more, note or "")
    list.more:SetShown(note ~= nil)
    local gameQuest = M.GameQuest()
    for i = 1, MAX_ROWS do
        if i > 1 then pause() end
        local r, e = list.rows[i], entries[i + off]
        r.fold, r.foldSteps, r.members = nil, nil, nil
        if e and i <= fit and e.fold then
            -- (0.35.708) A fold's line: click opens or closes it.
            r.key, r.isHidden, r.blocked, r.goal = "fold:" .. e.fold, false, nil, nil
            r.fold, r.foldSteps = e.fold, e.steps
            r.go:Hide()
            local text, right = M.FoldWords(e.fold, e.steps, M.openFolds[e.fold])
            ns.ui.Say(r.text, text)
            M.SayRight(r.leg, right, true)
            r:Show()
        elseif e and i <= fit and e.stop then
            local s = e.stop
            r.key, r.isHidden, r.blocked = s.goal.key, false, nil
            r.goal = s.goal
            -- The (o) is always the top row: the step you're heading to. A
            -- step you moved first IS the top row, so it needs no other mark.
            r.go.active = (e.i == 1)
            r.go.selected = M.IsGameQuest(s.goal.key, gameQuest)
            r.go:Paint(r.go:IsMouseOver())
            r.go:Show()
            r.members = e.members   -- (0.35.861: an area's kills, one row: Areas.lua)
            ns.ui.Say(r.text, ns.nav:FormatStop(e.i, s.goal, labels[e.i], e.members))
            M.SayRight(r.leg, string.format("+%d yd", e.leg or s.leg or 0))
            r:Show()
        elseif e and i <= fit and e.way then
            local g = e.way
            r.key, r.isHidden, r.blocked, r.goal = g.key, false, nil, g
            r.go.active, r.go.selected = false, false
            r.go:Paint(r.go:IsMouseOver())
            r.go:Show()
            ns.ui.Say(r.text, ns.nav:FormatStop(0, g))
            M.SayRight(r.leg, "|cff888888" .. (ns.rareDrops.ZoneWords(g) or "elsewhere") .. "|r")
            r:Show()
        elseif e and i <= fit and e.blocked then
            local b = e.blocked
            r.key, r.isHidden, r.blocked, r.goal = b.key, false, b, b
            r.go:Hide()
            local text, why = ns.nav:FormatBlocked(b)
            ns.ui.Say(r.text, e.folded and ("   " .. text) or text)   -- (a step of an opened fold, set in under its line)
            -- (Never wider than the row has room for: the rest is in its tooltip.)
            M.SayRight(r.leg, why, true)
            r:Show()
        elseif e and i <= fit and e.away then
            local g = e.away.goal
            r.key, r.isHidden, r.blocked, r.goal = g.key, false, nil, g
            r.go:Hide()
            ns.ui.Say(r.text, "|cff9a9a9a" .. (g.text or g.title or "?") .. "|r")
            M.SayRight(r.leg, "|cffffd200" .. (ns.dungeons.CONTINENTS[e.away.cont] or "other continent") .. "|r")
            r:Show()
        elseif e and i <= fit and e.hidden then
            local h = e.hidden
            r.key, r.isHidden, r.blocked, r.goal = h.key, true, nil, h
            r.go:Hide()
            -- (0.35.871) A step skipped for a while says when it comes back.
            local until_ = ns.nav.HiddenUntilText and ns.nav.HiddenUntilText(ns.db.nav.hidden and ns.db.nav.hidden[h.key])
            ns.ui.Say(r.text, "|cff777777(" .. (until_ or "skipped") .. ") " .. (h.text or h.title or "?") .. "|r")
            M.SayRight(r.leg, "|cff777777click to clear|r")
            r:Show()
        else
            r:Hide()
        end
        -- (0.35.786) Its D or 2/10 badge, for a quest's step.
        if r.badge and ns.questLine then
            ns.questLine.SetBadge(r.badge, (r:IsShown() and not r.fold and not r.isHidden) and r.goal or nil)
        end
    end
end
function M.NoRest() end
local filling, again   -- the fill that's under way (a handle of P.Spread), and whether another was asked for meanwhile
-- All of it now: what a click on the list itself does (the wheel, a fold, the professions' drawer), and the tests.
local function fillNow()
    if filling then filling.Stop() end   -- (this one has all of it, and newer)
    filling, again = nil, nil
    updateList()
    M.rowsPlan = ns.nav.plan
end
M._updateList, M._UpdateList = fillNow, fillNow
-- (26.53.72) The rows brought up to date, a few ms a frame in Flow's one line (Turns.lua): one fill at a time, the top rows
-- first. Asked for again meanwhile, or with a new route by then, it's done once more after.
-- hand: you clicked or opened it; now: its first piece in this very frame
function M.FillRows(hand, now)
    if not ns.planJob.On() then fillNow() return end
    if filling then
        again = true
        filling.hand = filling.hand or hand
        return
    end
    local plan, first = ns.nav.plan, now
    local mine = ns.perf.Spread("world map: the Flow Router's rows", updateList, function(ok, err)
        filling = nil
        if ok then M.rowsPlan = plan; if M.pinKey then M.onPin[1](M.pinKey) end else M.NoteError("the Flow Router's list", err) end
        local more = again or ok and ns.nav.plan ~= plan
        again = nil
        if more and M.MapOpen() then M.FillRows() end
    end, function(_, go, h)
        h.hand = h.hand or hand
        if first then first = nil; filling = h; go() else ns.turns.Next(go, h) end
    end)
    if not mine.over then filling = mine end
end
-- The Router comes up with the map, before Flow's own look at it: the first rows are written in that frame. Rows of a route
-- that isn't yours any more aren't shown meanwhile.
function M.RouterShown()
    if M.showing or not (ns.planJob.On() and list and list.rows and ns.nav) or collapsed() then return end
    if M.rowsPlan ~= ns.nav.plan then
        for _, r in ipairs(list.rows) do r:Hide() end
        for _, r in ipairs(list.ways) do r:Hide() end
    end
    if filling then filling.Stop(); filling, again = nil, nil end   -- (begun while it was shut: from the top, now)
    M.opening = true
    M.FillRows(true, true)
end
-- The mouse wheel over the list: up is towards the top.
function M.ScrollList(delta)
    local was = M.listOffset or 0
    M.listOffset = M.ScrollClamp(was - (delta or 0) * M.SCROLL_STEP, M.listTotal, M.listFit)
    if M.listOffset ~= was then fillNow() end
    return M.listOffset
end

-- Pointing at a step somewhere else (a row of the Flow Tracker): the map,
-- when it's open, lights that step the way pointing at it in the Flow Router
-- does. nil: none.
-- goal: the step itself, for one that isn't in the route's order (M.OffPlan).
function M.Hover(key, goal)
    local off, none, had = offStop, M.none, M.also
    M.LeaveProf()
    if hoverKey == key and (key or not none) and not had then
        if off and off.goal.key == key then offStop = off end   -- (the same row again: still shown)
        M.none = none
        return
    end
    hoverKey, hoverSolo = key, key ~= nil
    M.OffPlan(goal)
    M.Pointed()
end
-- (26.53.37) The step pointed at isn't in the route's order (held back, hidden, a group of rare things): the map shows its
-- places alone, as it does a step's. Pointing at one of those lit nothing: the map only looked for it among the route's.
-- (26.53.61) None of them on this map, or none known at all: the map is cleared and says so (M.none).
function M.OffPlan(goal)
    if not (goal and hoverKey) then setNone(nil) return end
    local at = M.SoloAt(ns.nav.plan, hoverKey)
    if at then
        local s = ns.nav.plan[at]
        setNone((M.FollowsYou(s) or not s.point) and M.NoneText(M.NoneWhy(goal)) or nil)
        return
    end
    local g = ns.onYourWay.Placed(goal, nil)   -- (in any zone: the map may show another than the one you're in)
    if not (g.points and g.points[1]) then
        hoverKey, hoverSolo = nil, false
        setNone(M.NoneText(M.NoneWhy(goal)))
        return
    end
    setNone(nil)
    if not M.MapOpen() then return end
    local mapID = WorldMapFrame:GetMapID()
    local ok, stop = pcall(ns.onYourWay.StopFor, goal, mapID, function(pt) return toMap(pt, mapID) ~= nil end)
    if not ok then M.NoteError("where a step is", stop) end
    if ok and stop then offStop = stop return end
    hoverKey, hoverSolo = nil, false
    setNone(M.ElsewhereText(M.ZoneName(g.points[1]), false, (M.NoneWhy(goal))), false)
end
-- Pure: the line at the top of the map while something with no place is pointed at. what: its name; why: nil: not known yet
function M.NoneText(what, why) return string.format("%s: %s.", what, why or "Flow knows no place for it yet") end
-- A step's name, and why it has no place (nil: Flow doesn't know one).
function M.NoneWhy(goal)
    return goal.rare and ns.onYourWay.Plain(goal) or goal.text or goal.title or "This step",
        goal.nowhere or goal.anywhere and "you do it where you are, so there's no place to go to" or nil
end
-- Of a place that isn't on the route (a kind of herb, the professions' line): the words when none of it is on the map
-- that's open. nil: some is, or no map is open.
function M.StopElsewhere(stop)
    if not (stop and M.MapOpen()) then return nil end
    local mapID = WorldMapFrame:GetMapID()
    if toMap(stop.point, mapID) then return nil end
    for _, pt in ipairs(stop.goal.points or {}) do if toMap(pt, mapID) then return nil end end
    return M.ElsewhereText(M.ZoneName(stop.point), false, stop.goal.nearby and stop.goal.nearby.name or (M.NoneWhy(stop.goal)))
end
function M.ZoneName(pt)
    local zone = pt and pt.map and ns.nav.ZoneOf(pt.map)
    local info = zone and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    return info and info.name or nil
end
-- The same from a row of the Flow Router, on the minimap too. (26.53.256: and from Flow Planner, Flow Quest Log and Flow Quest Line.)
-- also: { [key] = true }, the other steps of the same stop
function M.PointAt(key, goal, also)
    M.LeaveProf()
    M.also = also
    hoverKey, hoverSolo, previewKey = key, true, nil   -- (a dot's preview, from this row or the last, goes)
    M.OffPlan(goal)
    if ns.minimapPin then ns.minimapPin:SetHover(ns.onYourWay.Placed(goal, (ns.nav:PlayerPos() or {}).map)) end
    M.Pointed()
end
-- Several steps at once: a stop of Flow Planner (26.53.256). The first with a place is the one the minimap shows.
function M.PointAtSteps(goals)
    local lead, also = nil, nil
    for _, g in ipairs(goals) do
        if not lead and not g.anywhere and g.points and g.points[1] then lead = g end
    end
    lead = lead or goals[1]
    if not lead then M.HoverClear() return end
    for _, g in ipairs(goals) do if g ~= lead then also = also or {}; also[g.key] = true end end
    M.PointAt(lead.key, lead, also)
end
-- A quest's row in any list (26.53.256): its steps on your route; one that waits or is skipped: that; none at all: where the quest
-- data has it (QuestPlaces.lua), while the map is open. -> how it was shown: "route", "step", "places"
function M.QuestSteps(id)
    local N, F, out = ns.nav, ns.focus, {}
    for _, s in ipairs(N.plan or {}) do if F.QuestOf(s.goal.key) == id then out[#out + 1] = s.goal end end
    if out[1] then return out, "route" end
    for _, l in ipairs({ N.alongGoals or {}, N.blockedGoals or {}, N.hiddenGoals or {} }) do
        for _, g in ipairs(l) do if F.QuestOf(g.key) == id and g.points and g.points[1] then return { g }, "step" end end
    end
    return out, "places"
end
function M.PointAtQuest(id)
    local goals, how = M.QuestSteps(id)
    if goals[1] then M.PointAtSteps(goals) return how end
    M.HoverClear()
    pcall(ns.questPlaces.Show, id)
    return how
end
-- And back: the step pointed at on the map lights its row in every list that shows it. fn(key, or nil: none any more)
M.onPin = {}
function M.PinPointed(key)
    M.pinKey = key
    for _, fn in ipairs(M.onPin) do pcall(fn, key) end
end
M.onPin[1] = function(key)   -- (the Flow Router's own rows)
    for _, r in ipairs(list and list.rows or {}) do if r.lit then r.lit:SetShown(key ~= nil and r.key == key) end end
end
-- A row's own light for it.
function M.RowLight(row)
    local t = row:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetAllPoints(); t:SetColorTexture(1, 1, 1, 0.14)
    t:Hide()
    return t
end
function M._HoverKey() return hoverKey end
function M._PreviewKey() return previewKey end

-- The mouse has left the Flow Router's rows (and the grace has run out,
-- HoverList.lua): the map goes back to the step you're heading to.
function M.HoverClear()
    local none = M.none
    M.LeaveProf()
    setNone(nil)
    if ns.minimapPin then ns.minimapPin:SetHover(nil) end
    if hoverKey == nil and previewKey == nil and not none then return end
    hoverKey, hoverSolo, previewKey = nil, false, nil
    M.Pointed()
end

-- (26.52.64) Pointing at the professions' line, here or in the Flow Tracker: the map shows the place it's about,
-- alone, as it shows a row's step: "it'd be really nice if on the map it showed the area that the little arrow is
-- pointing to". What that is comes from ProfTarget.lua, worked out when the mouse arrives and again only when
-- the target is another one (M.KeepProf, on the map's tick).
-- owner: the line pointed at; its Tip() writes its tooltip, its Target() (a profession's own line, ProfDrawer.lua)
-- says what it's about when that's not the arrow's. T: the target, when it's known.
M.profHover = nil   -- { owner, key, sig, T, stop } while the line is pointed at
function M.HoverProf(owner, T)
    local PT = ns.profTarget
    local list
    if owner and owner.Target then T, list = owner:Target() else T = T or PT.Now() end
    local stop = PT.Stop(T, list)
    local key = stop and stop.goal.key or nil
    M.profHover = { owner = owner, key = key, sig = PT.Sig(T), T = T, stop = stop }
    if stop then offStop = stop; setNone(M.StopElsewhere(stop), false)
    elseif T then setNone(M.NoneText(M.NoneWhy(T.goal)))
    else setNone(M.NoneText("Your professions", "nothing to go to right now")) end
    hoverKey, hoverSolo, previewKey = key, key ~= nil, nil
    M.Pointed()
    return T, stop
end
-- (26.52.108) Pointing at something of a profession's with places of its own, not the arrow's target (a kind of herb,
-- the beasts to skin: ProfDrawer.lua): the map shows them alone. stop: a plan entry of its own, or nil: no place known, and then what it is and why
-- (M.NoneText).
function M.HoverStop(stop, what, why)
    M.LeaveProf()
    local key = stop and stop.goal.key or nil
    if stop then offStop = stop; setNone(M.StopElsewhere(stop), false)
    else setNone(what and M.NoneText(what, why) or nil) end
    hoverKey, hoverSolo, previewKey = key, key ~= nil, nil
    M.Pointed()
end
-- What the pointed-at line is about: its target and what the map shows for it.
function M.ProfPointed()
    local h = M.profHover
    if h then return h.T, h.stop end
end
-- The line isn't pointed at any more (what a click holds stays until its time is up).
local heldStop   -- what a click holds: back when the mouse leaves another kind's line
function M.LeaveProf()
    M.profHover, M.none, M.also = nil, nil, nil
    if heldStop and not (focusKey == heldStop.goal.key and GetTime() < focusUntil) then heldStop = nil end
    offStop = heldStop
end
-- The target moved on under the mouse (you walked, a herb was picked): the map and the tooltip follow. -> true: it did.
function M.KeepProf()
    local h = M.profHover
    if not h or hoverKey ~= h.key then return false end
    local T
    if h.owner and h.owner.Target then T = h.owner:Target() else T = ns.profTarget.Now() end
    if ns.profTarget.Sig(T) == h.sig then return false end
    M.HoverProf(h.owner, T)
    if h.owner and h.owner.Tip and GameTooltip:IsOwned(h.owner) then h.owner:Tip() end
    return true
end
-- A click on the line with no step to open: its place stays on the map for M.HOLD seconds, the route with it; on
-- another map, the banner says where. stop: what to hold (a kind clicked in the drawer); nil: the line's target.
M.HOLD = 20
function M.HoldProf(stop)
    stop = stop or ns.profTarget.Stop((ns.profTarget.Now()))
    if not stop then return false end
    offStop, heldStop = stop, stop
    M:Focus(stop.goal.key, M.HOLD)
    return true
end
-- Is this spot off the map that's open? (nil: no map open, or no spot.)
function M.OffShownMap(pt)
    if not (pt and M.MapOpen()) then return nil end
    return toMap(pt, WorldMapFrame:GetMapID()) == nil
end

-- (26.53.42) A click on the line your professions have, the Flow Router's and the Flow Tracker's: the step's menu (26.53.95:
-- a left click too, your custom route first); with no step, the nearest herb or vein stays on the map a while.
function M.ProfLineClick(self, button)
    local N = ns.nav
    local left = button ~= "RightButton"
    if left and not (N.profChoice and N.profChoice.goal) then M.HoldProf() return end
    local what = ns.stepMenu.Now(self)
    if what then what.left = left end
    N.OpenProfMenu(what)
end
function M.ProfLineWords(T)
    local step = T and (T.next or T.kind ~= "node")
    if step then return ns.stepMenu.LEFT_WORDS end
    return (T and "Click: keep it on the map a while. " or "") .. "Right-click: menu."
end

-- The step you point at: under the mouse, opened from the tracker, or previewed.
local function pointedKey()
    return hoverKey or (focusKey and GetTime() < focusUntil and focusKey) or previewKey or nil
end
M._PointedKey = function() return pointedKey() end   -- (tests)

-- What the map drawing depends on, apart from where you stand: the map and
-- its zoom, the route (each step, its spot, its text and how many spawns it
-- has), the step you point at, the route colour, your waypoint and whether
-- you're on this map. The route's tables are made again every few seconds
-- with the same steps in them, so this compares what's in them, not which
-- table it is. st keeps the last values; true = something changed.
local EMPTY = {}
local function setv(st, k, v)
    if st[k] ~= v then st[k] = v; return true end
    return false
end
local function changed(st, c, mapID, pointed)
    local T, p = theme(), ns.nav:PlayerPos()
    local w = ns.waypoint and ns.waypoint:Get()
    local route = T.route or { 1, 1, 1 }
    local d = false
    d = setv(st, "map", mapID or false) or d
    d = setv(st, "w", c:GetWidth()) or d
    d = setv(st, "h", c:GetHeight()) or d
    d = setv(st, "scale", canvasScale()) or d
    d = setv(st, "pointed", pointed or false) or d
    d = setv(st, "preview", previewKey or false) or d
    d = setv(st, "none", M.none or false) or d
    d = setv(st, "also", M.also or false) or d
    d = setv(st, "lines", ns.db.nav.mapLines ~= false) or d
    d = setv(st, "palette", T.palette or false) or d
    d = setv(st, "r", route[1]) or d
    d = setv(st, "g", route[2]) or d
    d = setv(st, "b", route[3]) or d
    d = setv(st, "wpMap", w and w.map or false) or d
    d = setv(st, "wpX", w and w.x or false) or d
    d = setv(st, "wpY", w and w.y or false) or d
    d = setv(st, "cont", p and p.cont or false) or d
    -- (A dungeon run's pins on another continent: drawAway.)
    d = setv(st, "run", (ns.dungeons and ns.dungeons:Prepared()) or false) or d
    d = setv(st, "runOnly", ns.db.nav.dungeonOnly == true) or d
    d = setv(st, "here", (mapID and toMap(p, mapID)) ~= nil) or d
    -- The arrow's way changed (a trail point passed, a gate reached): the path is drawn again.
    d = setv(st, "path", (ns.nav.PathStamp and ns.nav.PathStamp()) or false) or d
    local plan = ns.nav.plan or EMPTY
    local sp = st.plan or {}
    st.plan = sp
    d = setv(st, "stops", #plan) or d
    d = setv(st, "limit", (ns.nav:AreaMode() and "area") or ns.nav:StopsShown() or false) or d   -- Steps on the map changed
    for i, s in ipairs(plan) do
        local g, pt, b = s.goal, s.point or EMPTY, (i - 1) * 6
        local key, text, n = g.key, g.text or g.title or false, g.points and #g.points or 0
        local m, x, y = pt.map or false, pt.x or pt.wx or false, pt.y or pt.wy or false
        if sp[b + 1] ~= key or sp[b + 2] ~= m or sp[b + 3] ~= x or sp[b + 4] ~= y or sp[b + 5] ~= n or sp[b + 6] ~= text then
            sp[b + 1], sp[b + 2], sp[b + 3], sp[b + 4], sp[b + 5], sp[b + 6] = key, m, x, y, n, text
            d = true
        end
    end
    -- The faint profession arrow's step (its pin and path): redraw when it
    -- moves on too, not only when the main route does.
    local pc = ns.nav.profChoice
    local ppt = pc and pc.point or EMPTY
    d = setv(st, "profKey", pc and pc.goal and pc.goal.key or false) or d
    d = setv(st, "profX", ppt.x or ppt.wx or false) or d
    d = setv(st, "profY", ppt.y or ppt.wy or false) or d
    return d
end
M._changed = changed   -- (tests)

-- Nothing changed but you moved: move the lines that start at you (and the
-- dots' legs with them). st = the lines (links); false = nothing to move.
local function followPlayer(st, c, mapID)
    local px, py = toMap(ns.nav:PlayerPos(), mapID)
    if not px or (px == st.px and py == st.py) then return false end
    st.px, st.py = px, py
    local w, h = c:GetWidth(), c:GetHeight()
    for i = 1, st.n do
        local k = st[i]
        if k.line then k.line:SetStartPoint("TOPLEFT", c, px * w, -py * h) end
        k.leg[1], k.leg[2] = px, py
    end
    return true
end
M._followPlayer, M._links = followPlayer, links   -- (tests)

local last = {}          -- what the last full redraw drew (changed())
M._fullDraws = 0         -- (tests)

-------------------------------------------------------------------------------
-- The route from far out (0.35.501). "If we could collapse all the different
-- paths and routes into a collection where you have these big groups, and as
-- you zoom out, if you're viewing a continent, it should show a big macro,
-- like you're doing 10 quests in this one area, and then a line that goes
-- over to another area." On a continent's map (or the world's) every step's
-- own point, patch and line is too much: there the route is one numbered
-- mark a zone, in the order you visit them, joined by lines. A zone you come
-- back to later gets a second mark. Pointing at a step in the Flow Router
-- still shows that step alone, as on any map.
-------------------------------------------------------------------------------
M.OVERVIEW_MAX = 14      -- marks drawn
M.OVERVIEW_LISTED = 12   -- steps named in a mark's tooltip
function M.OverviewOn() return ns.db.nav.mapOverview ~= false end
function M.SetOverview(on)
    ns.db.nav.mapOverview = on and true or false
    if WorldMapFrame and WorldMapFrame:IsShown() then pcall(M.Redraw, M) end
end
-- How many zones' marks show (0.35.503: "under the Zones menu option ... next
-- zone and its area, next 3 zones, next 5 zones, next 10 zones, and all
-- zones. This way the user can toggle what they see when they zoom out").
-- nil: all of them.
M.ZONE_CHOICES = { 1, 3, 5, 10 }
function M.ZonesShown()
    local v = ns.db.nav.zonesShown
    if v == "all" then return nil end
    return tonumber(v) or 1
end
function M.SetZonesShown(n)
    ns.db.nav.zonesShown = tonumber(n) or "all"
    if WorldMapFrame and WorldMapFrame:IsShown() then pcall(M.Redraw, M) end
end
-- Pure: a choice's words.
function M.ZonesShownLabel(n)
    if n == nil then return "All zones" end
    if n == 1 then return "Next zone" end
    return string.format("Next %d zones", n)
end
-- The choices, for the Flow menu (one choice, stays open): under "Zoomed out" in its section On the map (OnTheMap.lua).
function M.ZoneShownItems()
    local items = {}
    local function what(n)
        if n == 1 then return "One mark, on the zone of your next step." end
        if n then return string.format("A mark on each of the %d zones you visit next.", n) end
        return string.format("A mark on every zone of the route (%d at most).", M.OVERVIEW_MAX)
    end
    local function add(n)
        items[#items + 1] = { text = M.ZonesShownLabel(n), radio = true, stay = true, minor = true, indent = true, zonesShown = n or "all",
            tipLines = { "Zoomed out: " .. M.ZonesShownLabel(n), what(n), ns.onMap.OUT_TIP },
            checked = M.ZonesShown() == n,
            refresh = function(it) it.checked = M.ZonesShown() == n end,
            func = function() M.SetZonesShown(n) end }
    end
    for _, n in ipairs(M.ZONE_CHOICES) do add(n) end
    add(nil)
    return items
end

-- Pure: is this map far enough out? mapType: the game's kind of map (cosmic
-- 0, world 1, continent 2, zone 3 ...).
function M.IsOverview(mapType, on, continentType)
    return on ~= false and type(mapType) == "number" and mapType <= (continentType or 2)
end
-- Pure: the route as runs of steps in one zone, in order.
--   stops: one a step: { zone = its zone (nil: a step with no place), x, y = its spot on this map (nil: not on it) }
--   -> { { zone, n, first, last, steps = { step numbers }, x, y (the middle of those on this map, nil: none) } }
function M.Groups(stops)
    local out = {}
    for i, s in ipairs(stops or {}) do
        if s.zone ~= nil then
            local g = out[#out]
            if not g or g.zone ~= s.zone then
                g = { zone = s.zone, n = 0, first = i, steps = {}, sx = 0, sy = 0, placed = 0 }
                out[#out + 1] = g
            end
            g.n, g.last = g.n + 1, i
            g.steps[#g.steps + 1] = i
            if s.x and s.y then g.sx, g.sy, g.placed = g.sx + s.x, g.sy + s.y, g.placed + 1 end
        end
    end
    for _, g in ipairs(out) do
        if g.placed > 0 then g.x, g.y = g.sx / g.placed, g.sy / g.placed end
    end
    return out
end
-- Pure: a mark's words: "Stonetalon Mountains: 12 steps".
function M.GroupLabel(name, n)
    return string.format("%s: %d step%s", tostring(name or "?"), n or 0, n == 1 and "" or "s")
end
-- Pure: the tooltip's lines for a mark. texts: each of its steps' words.
function M.GroupLines(order, name, texts, max)
    local out = { string.format("%d. %s", order, M.GroupLabel(name, #texts)) }
    for i, text in ipairs(texts) do
        if i > (max or M.OVERVIEW_LISTED) then
            out[#out + 1] = string.format("... and %d more", #texts - (max or M.OVERVIEW_LISTED))
            break
        end
        out[#out + 1] = "- " .. tostring(text)
    end
    return out
end

local groupPins, nGroups = {}, 0
-- (0.35.779) Lets clicks through a frame to what's beneath, keeping its hover: the client's own ways, the first it
-- has. -> how ("clicks off, hover kept", "clicks passed on", "no mouse at all") for the diagnostics and tests.
function M.ClickThrough(f)
    if f.SetMouseClickEnabled and pcall(f.SetMouseClickEnabled, f, false) then return "clicks off, hover kept" end
    if f.SetPropagateMouseClicks and pcall(f.SetPropagateMouseClicks, f, true) then return "clicks passed on" end
    f:EnableMouse(false)
    return "no mouse at all"
end
local function zoneNameOf(zone)
    local info = zone and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    return (info and info.name) or "Elsewhere"
end
-- What a mark says. clean: the clean-trail look, where it's a numbered disc and its zone and steps are in its tooltip only.
function M.WriteMark(p, order, name, texts, clean)
    p.num:SetText(order)
    p.text:SetText(clean and "" or M.GroupLabel(name, #texts))
    p.lines = M.GroupLines(order, name, texts)
end
local function groupPin(c, x, y, order, g, plan, color)
    nGroups = nGroups + 1
    local p = groupPins[nGroups]
    if not p then
        p = CreateFrame("Button", nil, c)
        p:SetSize(20, 20)
        local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
        p.edge = p:CreateTexture(nil, "BACKGROUND")
        p.edge:SetPoint("TOPLEFT", -2, 2)
        p.edge:SetPoint("BOTTOMRIGHT", 2, -2)
        p.edge:SetTexture(CIRCLE)
        p.edge:SetVertexColor(0, 0, 0, 0.9)
        p.bg = p:CreateTexture(nil, "BORDER")
        p.bg:SetAllPoints()
        p.bg:SetTexture(CIRCLE)
        p.num = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        p.num:SetPoint("CENTER", 0, 0)
        p.num:SetTextColor(0, 0, 0)
        p.num:SetShadowOffset(0, 0)
        p.text = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        p.text:SetPoint("LEFT", p, "RIGHT", 5, 0)
        p:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_RIGHT")
            for i, l in ipairs(self.lines or {}) do
                if i == 1 then GameTooltip:AddLine(l) else GameTooltip:AddLine(l, 1, 1, 1) end
            end
            GameTooltip:AddLine("Click to open that zone's map, with each step. The Flow Router lists them all.", 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
            pcall(M.Brighten, self.order)   -- (the trail in and the trail out)
        end)
        p:SetScript("OnLeave", function() GameTooltip:Hide(); pcall(M.Brighten, nil) end)
        -- (0.35.779) Clicks go through to the map beneath, so a click on a zone's mark opens that zone as a click
        -- on the zone does: "they're so big, they take up most of the zone, and then you can't even click into the
        -- zone." Not by Flow opening the map itself (SetMapID from add-on code taints the map: Nav.lua, 0.35.47):
        -- the mark just stops taking the click, and keeps its tooltip on hover.
        M.groupClicks = M.ClickThrough(p)
        groupPins[nGroups] = p
    end
    p:SetParent(c)
    local base = math.min(c:GetFrameLevel() + 1000, 9000)
    p:SetFrameStrata(aboveMap())
    p:SetFrameLevel(base + 150)
    p:SetScale(1 / canvasScale())
    p:ClearAllPoints()
    local sc = p:GetScale()
    p:SetPoint("CENTER", c, "TOPLEFT", x * c:GetWidth() / sc, -y * c:GetHeight() / sc)
    p.bg:SetVertexColor(color[1], color[2], color[3], 1)
    local name = zoneNameOf(g.zone)
    local texts = {}
    for _, i in ipairs(g.steps) do
        local goal = plan[i] and plan[i].goal
        texts[#texts + 1] = goal and (goal.text or goal.title) or "?"
    end
    M.WriteMark(p, order, name, texts, trailOn())
    p.group, p.order = g, order
    p:Show()
    return p
end
M._GroupPins = function() return groupPins, nGroups end

-- The route on a far-out map: one mark a zone, lines between them.
local function drawOverview(c, mapID, plan, T)
    local stops = {}
    for i, s in ipairs(plan or {}) do
        local e = {}
        if not M.FollowsYou(s) and s.point then
            e.zone = (s.point.map and ns.nav.ZoneOf(s.point.map)) or s.point.map
            e.x, e.y = toMap(s.point, mapID)
        end
        stops[i] = e
    end
    local groups = M.Groups(stops)
    local px, py = toMap(ns.nav:PlayerPos(), mapID)
    local first, fromYou = true, px ~= nil
    local limit = math.min(M.ZonesShown() or M.OVERVIEW_MAX, M.OVERVIEW_MAX)
    for order, g in ipairs(groups) do
        if order > limit then break end
        if g.x then
            if px then
                legs[#legs + 1] = { px, py, g.x, g.y, color = T.route, live = M.LegLive(first, nil), alpha = first and FIRST_ALPHA or REST_ALPHA,
                                    from = order - 1, to = order }
                if fromYou then addLink(links, nil, legs[#legs]) end
            end
            groupPin(c, g.x, g.y, order, g, plan, T.route)
            px, py = g.x, g.y
        else
            px = nil   -- (not on this map, another continent: the line stops and starts again)
        end
        first, fromYou = false, false
    end
    M.overview = { map = mapID, groups = #groups, drawn = nGroups }
    return groups
end

M._Drawn = function() return nPins, nLines, nBlobs + nFills, nGroups end   -- (tests: what the last draw put on the map)
-- (26.53.66) By part in /flow perf: a redraw took 80 ms once, and nothing said of what.
M.drawMark = ns.perf.Marker("world map (full redraw)")
M.areaCost = { cost = 0 }
-- The areas a redraw had no room for: the next one adds them.
function M.Rest()
    ns.turns.Once("world map: more areas", function() if M.MapOpen() then pcall(M.Redraw, M, true) end end, M.areaCost)
end
-- mapOnly: what's drawn on the map alone. What the mouse points at changes no row of the Flow Router beside it.
local function fullDraw(mapOnly)
    M.pointDue = nil   -- (this draws what's pointed at)
    M.drawMark()
    local c = canvas()
    if not (c and M.MapOpen() and ns.nav and ns.db.nav.mapRoute ~= false) then return end
    pcall(M.Banner, WorldMapFrame:GetMapID())
    if not host then
        host = CreateFrame("Frame", nil, c)
        host:SetAllPoints(c)
        host:EnableMouse(false)
    end
    M._fullDraws = M._fullDraws + 1
    -- (The Flow button in the map's corner is placed by its own tick, MapButton.lua: it
    -- stays while this draws nothing.)
    host:SetFrameStrata(aboveMap())
    host:SetFrameLevel(math.min(c:GetFrameLevel() + 1000, 9000))
    -- Reuse frames in place and only hide leftovers afterwards: hiding the
    -- pin under the mouse would fire OnLeave and make previews flicker.
    local oldLines, oldPins = nLines, nPins
    legs = {}
    links.n = 0
    targetPin = nil
    nLines, nPins = 0, 0
    local oldBlobs, oldFills = nBlobs, nFills
    nBlobs, nFills, nDrawn = 0, 0, 0
    for i = #M.drawnAreas, 1, -1 do M.drawnAreas[i] = nil end
    if ns.mobSpots then ns.mobSpots.MapBegin() end   -- (0.35.986: its own pin pool, MobSpots.lua)
    local oldGroups = nGroups
    nGroups = 0
    M.overview = nil
    shapesNext = {}
    shapesOwed, shapesSpent = ns.planJob.On() and {} or nil, 0
    M.waysOwed = ns.planJob.On() and {} or nil
    M.fillsSet, M.moreAreas = 0, nil
    local mapID = WorldMapFrame:GetMapID()
    changed(last, c, mapID, pointedKey())   -- remember what this draw is of
    links.px, links.py = toMap(ns.nav:PlayerPos(), mapID)
    if mapID and ns.db.nav.mapLines ~= false then  -- "Show route on map" (Flow Router)
        local T = theme()
        local plan = ns.nav.plan or {}
        local pointed = pointedKey()
        local labels = ns.nav:PlanLabels(plan)
        -- (26.52.64) Your professions' place, which isn't on the route: alone while its line is pointed at, over
        -- the route while a click holds it.
        -- (26.53.61) Something with no place on this map is pointed at: nothing of Flow's is drawn (M.none).
        local none = M.none ~= nil and not previewKey
        local off = offStop and not none and not previewKey and pointed == offStop.goal.key and offStop or nil
        local offAlone = off ~= nil and hoverSolo and hoverKey == pointed
        local soloAt = not off and not none and M.SoloAt(plan, hoverSolo and not previewKey and hoverKey or nil) or nil
        -- Your own waypoint is set: the map shows it alone, without Flow's route
        -- ("it gets super confusing ... should we hide Flow's objectives when
        -- one is selected? we are showing so much", 0.35.210). Pointing at a
        -- step in a list still shows that step.
        local wayOnly = not none and M.WaypointOnly(ns.waypoint ~= nil and ns.waypoint:Get() ~= nil, ns.db.nav.mapWaypointOnly ~= false,
            pointed ~= nil)
        -- Far out (a continent, the world): one mark a zone instead of every step.
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
        local overview = M.IsOverview(info and info.mapType, M.OverviewOn(), Enum and Enum.UIMapType and Enum.UIMapType.Continent)
            and not wayOnly and not previewKey and not soloAt and not offAlone and not none
        -- The areas: which ones, and how solid, is MapAreas.lua's (a switch of their own, in either look).
        -- The step you're on and the one you point at: every place its mobs live, each spot, a patrol's path; a later
        -- step: the patch the route goes to. Each in its own colour (AreaColors.lua). Drawn last = on top.
        M.drawMark("what's on it")
        for _, e in ipairs(ns.mapAreas.Plan({ plan = plan, on = ns.mapAreas.On(), clean = trailOn(), pointed = pointed, soloAt = soloAt,
            none = wayOnly or overview or offAlone or none, follows = M.FollowsYou,
            visible = function(i) return ns.nav:StopVisible(i, false) end,
            also = soloAt and M.also or nil,
            members = function(g) return ns.areas and ns.areas.MembersOf(plan, g) end })) do
            local s = plan[e.i]
            drawArea(c, mapID, s.goal, e.level, labels[e.i], ns.nav.LeadSpot(s), e.all)
            if e.spots and ns.mobSpots then pcall(ns.mobSpots.Map, c, mapID, s.goal, s, ns.areaColors.Of(s.goal) or (e.level == "lit" and T.hover or T.route), M) end
        end
        M.drawMark("areas")
        if wayOnly then
            drawWaypoint(c, mapID)
            if profPin then profPin:Hide() end
        elseif previewKey then
            -- Only the route you'd follow, all in one colour: its lines, and the
            -- steps as points (kept where they are so the one under the mouse
            -- doesn't jump).
            drawRoute(c, mapID, ns.nav.plan, T.proposed, true, 0.95, true)
            drawRoute(c, mapID, ns.nav:PlanFor(previewKey), T.proposed, false, 0.95)
        elseif offAlone or none then   -- (drawn below, or nothing is)
        elseif soloAt then
            drawSolo(c, mapID, plan, soloAt, T)
        elseif overview then
            local okO, errO = pcall(drawOverview, c, mapID, plan, T)
            if not okO then M.NoteError("the route's overview", errO) end
        else
            drawRoute(c, mapID, ns.nav.plan, T.route, true)
        end
        if wayOnly then   -- (drawn above)
        elseif soloAt or offAlone or none then
            if wpPin then wpPin:Hide() end
            if profPin then profPin:Hide() end
        elseif overview then
            if profPin then profPin:Hide() end
            drawWaypoint(c, mapID)
        else
            drawAway(c, mapID)
            drawProf(c, mapID)
            drawWaypoint(c, mapID)
        end
        if off then drawOff(c, mapID, off, T) end
    else
        if wpPin then wpPin:Hide() end
        if profPin then profPin:Hide() end
    end
    for i = nLines + 1, oldLines do lines[i]:Hide() end
    for i = nPins + 1, oldPins do pins[i]:Hide() end
    M.drawMark("route")
    if not trailOn() then pcall(declutter) end   -- labels push apart (a disc has no label to place)
    M.drawMark("labels")
    for i = nBlobs + 1, oldBlobs do blobs[i]:Hide() end
    for i = nFills + 1, oldFills do fills[i]:Hide(); fills[i].on = false end
    if blobWatch:IsShown() and blobWatch.disc and blobWatch.disc:IsShown() then M.DotEnter(blobWatch.disc) end   -- (still under the mouse: still lit)
    if ns.mobSpots then ns.mobSpots.MapEnd() end
    for i = nGroups + 1, math.max(oldGroups, #groupPins) do if groupPins[i] then groupPins[i]:Hide() end end
    shapes = shapesNext   -- area shapes not drawn this time are dropped
    local owed = shapesOwed
    shapesOwed = nil
    if owed and #owed > 0 then shapesSoon(c, mapID, owed) elseif M.moreAreas then M.Rest() end
    local ways = M.waysOwed
    M.waysOwed = nil
    if ways and #ways > 0 then M.WaysSoon(ways) end
    drawTrail()
    M.drawMark("path")
    if not mapOnly then
        M.FillRows(true)
        M.drawMark("the Flow Router's rows")
    end
end
-- (26.53.66) Before the first draw of a session, its parts are made: the points, the Flow Router beside the map. A few ms a
-- frame, so the map opens at once and the route is on it a moment later. -> true when there was something to make
function M.Make(done)
    local c = canvas()
    if host or not (c and ns.planJob.On() and ns.nav and ns.db.nav.mapRoute ~= false) then return false end
    host = CreateFrame("Frame", nil, c)
    host:SetAllPoints(c)
    host:EnableMouse(false)
    local h = ns.perf.Spread("world map: made for the first time", function(rest)
        for i = #pins + 1, math.min(#(ns.nav.plan or {}), M.PINS_FIRST) do
            pins[i] = M.NewPin(c)
            pins[i]:Hide()
            rest()
        end
        if ns.nav:PlayerPos() then
            list = list or buildList(rest)
            rest()
            button = button or buildButton()
        end
    end, function(...)
        M.making = nil
        if done then done(...) end
    end)
    h.hand = true
    M.making = h
    return true
end
M.PINS_FIRST = 25

-- Everything drawn again: on a click, hover, preview, colour or waypoint
-- change (whoever calls it), and when the map opens.
function M:Redraw(mapOnly)
    ns.startUp.Need("route")   -- (you look at the map just after a load: the route is gathered now)
    fullDraw(mapOnly)
end
-- (26.53.72) The mouse points at something else: the map is drawn for it once, in the next frame with room, however many
-- rows it went over. Each row entered and each one left drew the whole map and filled every row of the Flow Router again:
-- six times in one frame, 68 ms.
M.pointCost = { hand = true, cost = 0 }
function M.Pointed()
    if not M.MapOpen() then return end
    local function draw()
        local ok, err = pcall(M.Redraw, M, true)
        if not ok then M.NoteError("drawing the map", err) end
    end
    if not ns.planJob.On() then draw() return end
    M.pointDue = true
    ns.turns.Once("world map: what you point at", function() if M.pointDue and M.MapOpen() then draw() end end, M.pointCost)
end

-- The map's 0.5 s tick. Only when something on it changed (changed())
-- is it all drawn again; otherwise only the lines from you follow you and
-- the Flow Router's rows refresh. Returns true when a full redraw is due
-- (M:Tick does it, so the two are timed apart in /flow perf).
M.TRAIL_REDRAW = 1   -- seconds between full redraws of the clean trail as you move
local lastTrailRedraw = 0
-- Pure: whether the clean trail is due a full redraw.
function M.TrailRedrawDue(last, now) return (now or 0) - (last or 0) >= M.TRAIL_REDRAW end
local function keepUp()
    local c = canvas()
    if not (c and WorldMapFrame:IsShown() and ns.nav and ns.db.nav.mapRoute ~= false) then return false end
    local mapID = WorldMapFrame:GetMapID()
    M.KeepProf()
    if not host or changed(last, c, mapID, pointedKey()) then return true end
    local moved = followPlayer(links, c, mapID)
    -- The arrow's colour changed (orange to green as you close in): the step's
    -- dot and the trail to it follow.
    local col = arrowColor(false)
    local recolor = false
    local ck, wk, rk = colKey(col), colKey(arrowColor(true)), colKey(theme().route)
    if targetPin and targetPin:IsShown() and col and targetPin.liveCol ~= ck then
        targetPin.bg:SetVertexColor(col[1], col[2], col[3], 1)
        targetPin.liveCol = ck
        recolor = true
    end
    if ck ~= links.col or wk ~= links.wcol or rk ~= links.rcol then
        links.col, links.wcol, links.rcol, recolor = ck, wk, rk, true
    end
    if moved or recolor then
        -- The dashes are plain lines, not dots the tick can slide along:
        -- in the clean-trail look, you moving or the arrow changing
        -- colour means drawing it all again (M:Tick does, on this true).
        -- At most once a second: a full redraw is the whole plan, its pins and
        -- every leg, too much to do each time you take a step.
        if trailOn() then
            local now = GetTime()
            if M.TrailRedrawDue(lastTrailRedraw, now) then lastTrailRedraw = now; return true end
            M.FillRows()
            return false
        end
        drawDotsTimed()
    end
    M.FillRows()
    return false
end
keepUp = ns.perf.Wrap("world map (keeping up with you)", keepUp)
-- (26.53.66) What nobody clicked for has a frame with room for it: the route changed, or you walked on.
M.tickCost = { cost = 0 }
function M:Tick()
    if not keepUp() then return end
    if not ns.planJob.On() then M:Redraw() return end
    ns.turns.Once("world map: redraw", function()
        if not M.MapOpen() then return end
        local ok, err = pcall(M.Redraw, M)
        if not ok then M.NoteError("drawing the map", err) end
    end, M.tickCost)
end

-- Highlight one step for a few seconds (opened from the tracker or arrow menu).
-- "Show on map" for a step in another zone (0.35.289: "it should open the
-- right zone too"). Flow can't turn the game's map to another zone: doing
-- that from an add-on taints the map, and in a later fight its buttons are
-- blocked (0.35.47), which is why Flow never touches it. So it says where
-- the step is, across the top of the map, for as long as it's highlighted:
-- "This step is in The Barrens: right-click the map to zoom out, then click
-- The Barrens." Pure: the words, or nil when the step is on the map shown.
-- what: a place that isn't on the route, by name ("Kingsblood").
function M.ElsewhereText(zone, onThisMap, what)
    if onThisMap then return nil end
    if what then
        return zone and string.format("%s is in %s: right-click the map to zoom out, then click %s.", what, zone, zone)
            or (what .. " isn't on this map: right-click the map to zoom out and find it.")
    end
    if not zone then return "This step isn't on this map: right-click the map to zoom out and find it." end
    return string.format("This step is in %s: click \"Show on map\" again (or right-click the map) to zoom out, then click %s.", zone, zone)
end
-- The step with this key and its zone's name, from the route and what Flow can't place.
local function stepOf(key)
    if not key then return nil end
    if offStop and offStop.goal.key == key then
        return offStop.point, offStop.goal.nearby and offStop.goal.nearby.name or offStop.goal.text
    end
    for _, s in ipairs(ns.nav.plan or {}) do
        if s.goal and s.goal.key == key then return s.point or (s.goal.points and s.goal.points[1]) end
    end
    return nil
end
function M.Banner(mapID)
    local key = (focusKey and GetTime() < focusUntil and focusKey) or nil
    local pt, what = stepOf(key)
    local text
    if pt then
        local x = toMap(pt, mapID)
        local zone = pt.map and ns.nav.ZoneOf and ns.nav.ZoneOf(pt.map)
        local info = zone and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
        text = M.ElsewhereText(info and info.name or nil, x ~= nil, what)
    end
    if M.none and not previewKey then text = M.none end
    if not text then
        if M.banner then M.banner:Hide() end
        return nil
    end
    if not M.banner then
        local b = CreateFrame("Frame", nil, WorldMapFrame.ScrollContainer or WorldMapFrame)
        b:SetPoint("TOP", 0, -10)
        b:SetSize(520, 22)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetColorTexture(0, 0, 0, 0.75)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.text:SetPoint("CENTER")
        M.banner = b
    end
    M.banner:SetFrameStrata(aboveMap())
    M.banner.text:SetText(text)
    M.banner:SetWidth(M.banner.text:GetStringWidth() + 24)
    M.banner:Show()
    return text
end

function M:Focus(key, secs)
    focusKey, focusUntil = key, GetTime() + (secs or 6)
    M:Redraw()
    C_Timer.After((secs or 6) + 0.1, function() if WorldMapFrame:IsShown() then M:Redraw() end end)
end

function M:Preview(key)
    if previewKey == key then return end
    previewKey = key
    M.Pointed()
end

ns:OnLoad(function()
    local open = false
    local driver = CreateFrame("Frame")
    ns.perf.SetOnUpdate(driver, function()
        if WorldMapFrame and WorldMapFrame:IsShown() then
            -- Just opened: draw it all; open: keep up (cheap unless it changed).
            local ok, err
            if open then ok, err = pcall(M.Tick, M)
            elseif M.Make(function() if M.MapOpen() then pcall(M.Redraw, M) end end) then ok = true
            else ok, err = pcall(M.Redraw, M) end
            if not ok then M.NoteError("drawing the map", err) end
            open = true
        else
            if open then pcall(M.StopDots) end   -- (the dots stop drifting while it's closed)
            open = false
        end
    end, function() return ns.Lite() and 2 or 0.5 end)   -- lite: every 2 s
end)

-- Everything the route drew on the map taken away at once (the Flow button switched off, or
-- /flow map off): lines, points, areas, zone marks, your waypoint and the banner. The Flow
-- Router's list beside the map is a window of its own, with its own button: it stays.
function M.HideDrawn()
    for i = 1, nLines do lines[i]:Hide() end
    for i = 1, nPins do pins[i]:Hide() end
    for i = 1, nBlobs do blobs[i]:Hide() end
    for _, p in ipairs(groupPins) do p:Hide() end
    if wpPin then wpPin:Hide() end
    if profPin then profPin:Hide() end
    if M.banner then M.banner:Hide() end
    legs, links.n = {}, 0
    drawTrail()   -- no legs: the dots (or dashes) go too
    for k in pairs(last) do last[k] = nil end
end

-- (0.35.810) The route's ticks in the Flow button's right-click menu (MapButton.lua). The
-- switch was a round button of its own in the map's corner; its setting is the same
-- (nav.mapLines), so everyone keeps their choice.
ns:Register("mapLayer", "route", {
    order = 10,
    label = "Route, steps and quest areas", same = "Show the route on the world map",
    tip = "Your route on the map: the path between your steps, each step's point and label, the areas of your quests, your waypoint.",
    get = function() return ns.db.nav.mapLines ~= false end,
    set = function(on) ns.db.nav.mapLines = on and true or false end,
    refresh = function()
        if ns.mapButton.AllOn() then if WorldMapFrame and WorldMapFrame:IsShown() then M:Redraw() end
        else M.HideDrawn() end
    end,
})
ns:Register("mapLayer", "overview", {
    order = 11, under = "route",
    label = "One mark a zone when zoomed out", same = "World map: one mark a zone when zoomed out",
    tip = "On a continent's map (or the world's), the route is one numbered mark for each zone, in the order you visit them.",
    get = function() return M.OverviewOn() end,
    set = function(on) M.SetOverview(on) end,
})
ns:Register("mapView", "router", {
    order = 30,
    label = "Flow Router",
    tip = "Flow's route list beside the map (also the button above the game's quest list button).",
    open = function() M:SetDrawer(true) end,
})

ns.commands.map = function(arg)
    arg = (arg or ""):lower()
    local pct = arg:match("^opacity%s+(%d+)%%?$")
    if pct then
        local v = M:SetPathAlpha(tonumber(pct) / 100)
        ns:Print(string.format("path opacity %d%%", v * 100 + 0.5))
        return
    end
    local move = arg:match("^move%s+(o[nf]f?)$")
    if move then
        ns.db.nav.pathMotion = (move == "on")
        M.PathChanged()
        ns:Print("the path on the map " .. (move == "on" and "moves toward your next steps" or "stands still"))
        return
    end
    if arg == "on" or arg == "off" then
        -- (0.35.810) The same as a click on the Flow button on the map: everything Flow draws there.
        if ns.mapButton and ns.mapButton.SetAll then ns.mapButton.SetAll(arg == "on")
        else ns.db.nav.mapRoute = (arg == "on"); if arg == "off" then M.HideDrawn() end end
        ns:Print("Flow on the world map " .. arg)
    else
        ns:Print("/flow map on|off, /flow map opacity 10-100, /flow map move on|off. Hover a checkpoint to preview, click to choose. Alt-click the map to set a waypoint.")
    end
end

-- Timed for /flow perf (with "keeping up with you" and "route dots").
M.Redraw = ns.perf.Wrap("world map (full redraw)", M.Redraw)

-- For Flow's other layers on the map (MapFlights.lua: flight masters): where
-- a spot falls on the map shown, the map's canvas and zoom, the strata the
-- route is drawn in, and the Flow Router's button (theirs stacks above it).
M.ToMap, M.Canvas, M.CanvasScale, M.AboveMap = toMap, canvas, canvasScale, aboveMap
function M.DrawerButton() return button end

-- (26.53.210) How the path looks, in the Flow button's menu: two of Flow Settings' sliders, as a choice of a few. A value
-- between them (an older choice, or one typed) is one more row.
M.ALPHA_CHOICES = { 10, 25, 50, 75, 100 }
M.JOIN_CHOICES = { 8, 12, 16, 24, 32, 40 }
-- Pure: the choices with the one in use among them, smallest first.
function M.WithNow(choices, now)
    local out, seen = {}, false
    for _, v in ipairs(choices) do out[#out + 1] = v; seen = seen or v == now end
    if not seen then out[#out + 1] = now; table.sort(out) end
    return out
end
function M.PathRows()
    local out = {}
    local function pct() return math.floor(M.PathAlpha() * 100 + 0.5) end
    local function few(name, tip, find, choices, now, words, set)
        out[#out + 1] = { text = name, disabled = true, caption = true, tip = tip }
        for _, v in ipairs(M.WithNow(choices, now())) do
            out[#out + 1] = { text = words(v), choice = name, radio = true, stay = true, indent = true, minor = true, tip = tip, find = find,
                checked = now() == v, refresh = function(it) it.checked = now() == v end, func = function() set(v) end }
        end
    end
    few("Path opacity", "How strongly the dotted path between your steps is drawn. 50% is the usual look. Any other: /flow map opacity 10-100.",
        { "alpha", "faint", "strength" }, M.ALPHA_CHOICES, pct, function(v) return v .. "%" end, function(v) M:SetPathAlpha(v / 100) end)
    out[#out + 1] = { rule = true }
    few("Walked tracks join within", "Tracks you've walked closer than this become one path, in their middle. Smaller keeps side-by-side paths apart; larger joins more. From the next tidy on (after login, or /flow paths tidy).",
        { "paths", "roads" }, M.JOIN_CHOICES, ns.nav.JoinRadius, function(v) return v .. " yd" end, function(v) ns.db.nav.pathJoin = v end)
    out[#out + 1] = { rule = true }
    return out
end

ns:OnLoad(function()
    if not (ns.settings and ns.settings.AddCheck) then return end
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Show the route on the world map",
        tip = "Your route on the map: the path between your steps, each step's point and label, the areas of your quests, your waypoint.",
        get = function() return ns.db.nav.mapLines ~= false end,
        -- (As its layer does it: ticked while the Flow button is off, it comes on with it.)
        set = function(on) ns.mapButton.SetLayer("route", on) end }
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Path moves along the route",
        tip = "The dots of the path on the world map drift slowly from each step toward the next, so you can see which way the route goes. Off: they stand still. (The game moves them; it costs Flow nothing while they drift.)",
        get = function() return ns.db.nav.pathMotion ~= false end,
        set = function(on) ns.db.nav.pathMotion = on and true or false; M.PathChanged() end }
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "World map: one mark a zone when zoomed out",
        tip = "On a continent's map (or the world's), the route is one numbered mark for each zone, in the order you visit them, "
            .. "joined by lines, in place of every step's own point. A zone's own map shows each step as before.",
        get = M.OverviewOn, set = M.SetOverview }
end)
-- The diagnostics' "world map" lines: is the Flow Router open, where, and
-- did drawing fail.
function M.Lines()
    local out = {}
    local open = not collapsed()
    out[#out + 1] = string.format("Flow Router: %s; the list %s; button %s", open and "open" or "closed",
        list and (list:IsShown() and "shown" or "hidden") or "not built yet", button and "built" or "not built yet")
    if list and list:IsShown() then
        local l, b, w, h = list:GetRect()
        local s = list:GetEffectiveScale() / UIParent:GetEffectiveScale()
        out[#out + 1] = string.format("  the list at %s, left %d bottom %d, %d x %d (screen %d x %d)",
            tostring(ns.routerDock and ns.routerDock.lastSpot), (l or 0) * s, (b or 0) * s, (w or 0) * s, (h or 0) * s,
            UIParent:GetWidth(), UIParent:GetHeight())
    end
    local names = {}
    for _, f in ipairs(M.cornerFound or {}) do
        names[#names + 1] = string.format("%s (%d x %d at %d, %d)", tostring(f.name), f.w, f.h, f.left, f.top)
    end
    out[#out + 1] = "  other buttons in the map's top left corner: " .. (#names > 0 and table.concat(names, "; ") or "none found (or the map hasn't been open)")
    for _, l in ipairs(ns.mapButton and ns.mapButton.Lines and ns.mapButton.Lines() or {}) do out[#out + 1] = "  " .. l end   -- (0.35.810: MapButton.lua)
    out[#out + 1] = string.format("  a step's point answers the mouse %s across (drawn %s); the game's waypoint pin: %s",
        M.lastReach and string.format("%.0f", M.lastReach) or "?", M.lastDrawn and string.format("%.0f", M.lastDrawn) or "?",
        M.gamePinLast and string.format("%.0f px on screen (%s)", M.gamePinLast, tostring(M.gamePinTemplate)) or "none seen on the map")
    out[#out + 1] = string.format("  map drawing failed %d time(s) this session%s", M.errors,
        M.lastError and (": last at " .. tostring(M.lastErrorAt) .. ", " .. M.lastError) or "")
    return out
end
