-- Your current route step on the minimap: a dot in the route colour (with
-- the step type's icon on hover). At the edge of the minimap when it's
-- further away than the minimap shows.

local _, ns = ...
local P = {}
ns.minimapPin = P

-- Minimap diameter in yards per zoom level (as used by the common map libraries).
local OUTDOOR = { [0] = 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR  = { [0] = 300, 240, 180, 120, 80, 50 }

-- The step's spot when it's in view (0.35.264). "The Flow circle on the
-- minimap hides the up and down arrows of the quest icons: can it go behind
-- them?" It can't: the game draws its own icons into the minimap itself, and
-- anything an add-on shows is on top of that. So the marker no longer sits
-- ON the spot: in view it's a ring of small dots AROUND it, the middle left
-- clear for whatever the game shows there (its icon, and the little arrow
-- that says "above you" or "below you"). At the minimap's edge, where there
-- is nothing under it, it stays the solid (o).
P.RING_DOTS, P.RING_RADIUS, P.RING_DOT = 8, 11, 3
-- Pure: where the ring's dots sit round the spot ({ x, y } each).
-- The ring is turned half a step (22.5 degrees for eight dots, 0.35.305): a
-- dot sat straight above and straight below the spot, right where the game
-- draws its little up and down arrows. Now two dots flank the top and two the
-- bottom, and the arrow shows in the gap between them. (The dots can't go
-- under the game's own marks instead: those are drawn by the minimap itself,
-- below anything an add-on puts on it.)
P.RING_TURN = 0.5   -- of a step between two dots
function P.RingPoints(n, radius, turn)
    local out = {}
    for i = 1, n do
        local a = (i - 1 + (turn or P.RING_TURN)) * 2 * math.pi / n
        out[i] = { math.cos(a) * radius, math.sin(a) * radius }
    end
    return out
end
-- Pure: which look? "ring" in view, "dot" at the edge.
-- At the edge while the game draws its own arrow there for the same spot
-- (GamePin.lua): the ring too, the same eight dots at the same size, over the
-- game's arrow. (0.35.449 had four marks of their own there, 0.35.451 made
-- them wider: "way too big ... the 8 dots around the icon when it's in the
-- minimap is fine. Probably just use that same one." 0.35.452.)
-- The game draws its arrow further in from the rim than Flow's dot sat:
-- P.ARROW_INSET, against P.EDGE_INSET for the dot.
-- (0.35.453: 28 put the ring at the arrow's tail. The picture it was measured from was
-- twice life size, so the arrow's middle is about 13 further in than the dot, not 22.)
-- (0.35.454: "almost perfect ... a little bit further": 15, so the outer dots sit on the rim.)
P.EDGE_INSET, P.ARROW_INSET = 6, 15
-- (0.35.509: "when the native WoW waypoint arrow is not set we still show the
-- 8 dots in a circle around nothing, can we show an arrow when it is not
-- set?" At the edge with no arrow of the game's there, Flow draws its own
-- arrow, pointing the way, where the game's would be. It was a solid dot;
-- and the ring showed round nothing whenever the game's pin was Flow's but
-- the game was tracking something else: GamePin.lua GP.Drawn.)
-- (0.35.700) "Right now I have the dots that should go around the arrow, but there's no in-game arrow
-- ... it was an arrow and then it switched to the dots." The game said its pin was on the step, on
-- your map and tracked (2026-12-04, Stonetalon, about 470 yd off), and still drew no arrow at the rim.
-- Whether it does can't be read by an add-on (the minimap's marks aren't frames), and guessing it went
-- wrong three ways (0.35.509, 0.35.681, now). So at the rim it's always Flow's own arrow, where the
-- game's would sit: over the game's when that's drawn too, the only pointer when it isn't. In view the
-- ring stays round the game's marker. (gamePin is kept for the callers; it no longer changes the look.)
function P.Look(edge, _)
    if not edge then return "ring" end
    return "arrow"
end
P.ARROW_TEXTURE = "Interface\\Minimap\\MinimapArrow"
P.ARROW_SIZE = 22
-- (0.35.701) "The professions arrow should be 2x its current size and the main arrow 3-4x (try to match
-- the same size as the default WoW arrow)." The picture has a wide clear margin, so the arrow you see is
-- about half of it. (0.35.702: "make the main arrow 48 units and the professions 36": 66 and 44 were
-- too big.)
P.MAIN_ARROW_SIZE = 30   -- (0.35.709: "let's make the main arrow 30 and the professions arrow 20")
P.PROF_ARROW_SIZE = 20
-- Pure: how far in from the rim an arrow of this size sits, so its tip stays inside the minimap's edge
-- (the arrow drawn is about 0.35 of the picture each side of its middle). Never nearer than P.ARROW_INSET.
function P.ArrowInset(size) return math.max(P.ARROW_INSET or 15, math.floor((size or P.ARROW_SIZE) * 0.35 + 0.5)) end
-- Pure: how far to turn the arrow's picture (it points up) to point along
-- `angle` (radians, 0 = east, counter-clockwise).
function P.ArrowTurn(angle) return (angle or 0) - math.pi / 2 end
-- Pure: how far in from the rim the mark's middle sits at the edge.
function P.Inset(gamePin) return gamePin and P.ARROW_INSET or P.EDGE_INSET end
-- Pure: how far to turn the ring so the game's arrow points between two of
-- its dots. angle: the way the arrow points, in radians (0 = east, counter-
-- clockwise); n: how many dots. -> a turn, in steps between two dots.
function P.TurnFor(angle, n)
    n = n or P.RING_DOTS
    local step = 2 * math.pi / n
    return ((angle or 0) / step + 0.5) % 1
end

local pin, profPin
-- (Your waypoint and someone you follow aren't steps.)
function P.HasMenu(goal) return goal ~= nil and not tostring(goal.key):find("^user:") end
local function makePin(name)
    local pin = CreateFrame("Button", name, Minimap)
    pin:SetSize(14, 14)
    pin:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
    pin.edge = pin:CreateTexture(nil, "BACKGROUND")
    pin.edge:SetPoint("TOPLEFT", -2, 2); pin.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    pin.edge:SetTexture(CIRCLE)
    pin.edge:SetVertexColor(0, 0, 0, 0.9)
    -- Flow's target marker (o): ring in the route colour, a dark gap, the dot.
    pin.ring = pin:CreateTexture(nil, "BORDER")
    pin.ring:SetAllPoints()
    pin.ring:SetTexture(CIRCLE)
    pin.hole = pin:CreateTexture(nil, "ARTWORK", nil, 1)
    pin.hole:SetPoint("TOPLEFT", 2, -2); pin.hole:SetPoint("BOTTOMRIGHT", -2, 2)
    pin.hole:SetTexture(CIRCLE)
    pin.hole:SetVertexColor(0.05, 0.05, 0.08, 1)
    pin.dot = pin:CreateTexture(nil, "ARTWORK", nil, 2)
    pin.dot:SetPoint("TOPLEFT", 4, -4); pin.dot:SetPoint("BOTTOMRIGHT", -4, 4)
    pin.dot:SetTexture(CIRCLE)
    -- The ring of dots for a spot in view: each a dark square with the colour inside.
    pin.around = {}
    for i, pt in ipairs(P.RingPoints(P.RING_DOTS, P.RING_RADIUS)) do
        local back = pin:CreateTexture(nil, "BORDER")
        back:SetSize(P.RING_DOT + 2, P.RING_DOT + 2)
        back:SetPoint("CENTER", pin, "CENTER", pt[1], pt[2])
        back:SetColorTexture(0, 0, 0, 0.9)
        local dot = pin:CreateTexture(nil, "ARTWORK")
        dot:SetSize(P.RING_DOT, P.RING_DOT)
        dot:SetPoint("CENTER", pin, "CENTER", pt[1], pt[2])
        dot:SetColorTexture(1, 1, 1, 1)
        pin.around[i] = { back = back, dot = dot }
    end
    -- The ring turned to an angle (P.TurnFor): only moved when it changes.
    function pin:SetTurn(turn)
        turn = turn or P.RING_TURN
        if self.turn ~= nil and math.abs(self.turn - turn) < 0.02 then return end
        self.turn = turn
        for i, pt in ipairs(P.RingPoints(P.RING_DOTS, self.ringRadius or P.RING_RADIUS, turn)) do   -- (0.35.640: a pin may ring a smaller thing)
            local a = self.around[i]
            a.back:ClearAllPoints(); a.back:SetPoint("CENTER", self, "CENTER", pt[1], pt[2])
            a.dot:ClearAllPoints(); a.dot:SetPoint("CENTER", self, "CENTER", pt[1], pt[2])
        end
    end
    -- Flow's own arrow, for the edge when the game draws none there.
    pin.arrow = pin:CreateTexture(nil, "OVERLAY")
    pin.arrow:SetTexture(P.ARROW_TEXTURE)
    pin.arrow:SetSize(P.ARROW_SIZE, P.ARROW_SIZE)
    pin.arrow:SetPoint("CENTER")
    if pin.arrow.SetDesaturated then pin.arrow:SetDesaturated(true) end   -- (grey, so the route's colour shows true)
    pin.arrow:Hide()
    function pin:SetArrowSize(size)
        self.arrowSize = size
        self.arrow:SetSize(size, size)
    end
    function pin:SetArrow(angle)
        if self.arrowAngle ~= nil and math.abs(self.arrowAngle - angle) < 0.02 then return end
        self.arrowAngle = angle
        if self.arrow.SetRotation then self.arrow:SetRotation(P.ArrowTurn(angle)) end
    end
    function pin:SetLook(look, r, g, b)
        local ring, arrow = look == "ring", look == "arrow"
        self.look = look
        for _, part in ipairs({ self.edge, self.ring, self.hole, self.dot }) do part:SetShown(not ring and not arrow) end
        self.arrow:SetShown(arrow)
        self.arrow:SetVertexColor(r or 1, g or 1, b or 1, 1)
        for _, a in ipairs(self.around) do
            a.back:SetShown(ring)
            a.dot:SetShown(ring)
            a.dot:SetVertexColor(r or 1, g or 1, b or 1, 1)
        end
    end
    pin:SetScript("OnEnter", function(self)
        if not self.goal then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        -- (0.35.856) The step's own tooltip, as in the Flow Tracker: its number, how far, why it's there and
        -- every other step at the spot (MarkTip.lua). It was "Flow: <step>" and the yards.
        local MK = ns.markTip
        -- (What a click does waits for Ctrl on a step, StepTip.lua; a herb's or a beast's mark has no more to show.)
        local menu = P.HasMenu(self.goal) and "Right-click: menu." or nil
        local mark = self.goal.fill or self.goal.nearby
        local ok = MK and pcall(MK.Fill, GameTooltip, self.goal, { yards = self.yards, spot = self.spot, footer = not mark and menu or nil })
        if not ok then
            GameTooltip:AddLine("Flow: " .. (self.goal.text or self.goal.title or "next step"), 1, 1, 1, true)
            if self.yards then GameTooltip:AddLine(string.format("%d yd", self.yards), 0.8, 0.8, 0.8) end
        end
        if menu and (mark or not ok) then GameTooltip:AddLine(menu, 0.6, 0.6, 0.6) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (26.53.42) The step's own menu here too (StepMenu.lua). Right-click only: it did nothing on a click before.
    pin:RegisterForClicks("RightButtonUp")
    pin:SetScript("OnClick", function(self)
        if P.HasMenu(self.goal) then ns.nav.OpenProfMenu({ goal = self.goal, point = self.spot, owner = self }) end
    end)
    pin:Hide()
    return pin
end
local function build() pin = makePin("FlowMinimapPin"); pin:SetArrowSize(P.MAIN_ARROW_SIZE) end
P._MakePin = makePin   -- (tests)

local function indoors()
    return IsIndoors and IsIndoors() or false
end

-- How the minimap shows the world right now: pixels per yard, and the turn
-- (cos, sin) of a rotating minimap. Asked once per drawing, not per spot
-- (each spot used to ask the zoom, size, indoors, rotation and facing).
local function view()
    local zoom = Minimap:GetZoom() or 0
    local yards = (indoors() and INDOOR or OUTDOOR)[zoom] or 466
    local radius = Minimap:GetWidth() / 2
    local scale = radius / (yards / 2)            -- pixels per yard
    local c, s = 1, 0
    -- Rotating minimap: turn the offset with the player's facing.
    if GetCVar and GetCVar("rotateMinimap") == "1" then
        local f = ns.api.Safe(GetPlayerFacing and GetPlayerFacing())
        if f then c, s = math.cos(f), -math.sin(f) end   -- turn by -facing: what you face is up
    end
    return scale, c, s
end

-- World point -> minimap pixels from the centre (rotation included), and
-- pixels per yard, for a view().
local function toMiniWith(p, wx, wy, scale, c, s)
    local east, south = ns.nav:Offset(p, wx, wy)
    if not east then return nil end
    local x, y = ns.areaShapes.ToMini(east, south, scale, c, s)
    return x, y, scale, east, south
end
local function toMini(p, wx, wy)
    local scale, c, s = view()
    return toMiniWith(p, wx, wy, scale, c, s)
end
P.ToMini = toMini   -- (MinimapFrame.lua: the party and dungeon markers)
P.View = view       -- (AreaTip.lua: from the cursor back to the world)

-------------------------------------------------------------------------------
-- Areas on the minimap: the same areas as the world map, as soft clouds
-- for the step the arrow points at, and, while you hover a row in the Flow
-- Tracker or Flow Router, for that step too, brighter, with the arrow's dimmed.
-- Pointing at the minimap itself lights the areas under the cursor the same way
-- (AreaTip.lua). Each in its own colour (AreaColors.lua). So you can tell at a
-- glance whether you're standing in this step's area, the next one's, or both.
-------------------------------------------------------------------------------

-- Drawn as one cloud like the game's own quest areas, not a pile of circles:
-- the outline of all the spawn circles together (AreaShapes.lua), filled row
-- by row with thin strips that never overlap (overlapping see-through circles
-- pile up colour, which is what made each circle show). A smaller core on top
-- gives the soft edge. Clipped to the minimap, round or square.
local ROW = 2                -- pixels per strip
P.STRIPS = 900               -- at most (all the clouds together)
local discs, nDiscs = {}, 0  -- (the strips)
local hoverGoal
local areaHost
-- How solid a cloud's edge and its middle are, each: the one pointed at (lit), the step the arrow leads to
-- (plain), and that one while another is pointed at (dim).
P.LEVELS = { lit = 0.27, plain = 0.17, dim = 0.08 }

local function strip(x1, x2, y, color, alpha)
    nDiscs = nDiscs + 1
    local t = discs[nDiscs]
    if not t then
        t = areaHost:CreateTexture(nil, "BACKGROUND")
        discs[nDiscs] = t
    end
    t:SetColorTexture(color[1], color[2], color[3], alpha)
    t:ClearAllPoints()
    t:SetSize(math.max(1, x2 - x1), ROW)
    t:SetPoint("CENTER", Minimap, "CENTER", (x1 + x2) / 2, y)
    t:Show()
end

-- An outline in the world's yards, in the minimap's pixels now. The same list each time (its points are
-- kept and moved): it's filled at once and done with.
local placed, points_ = {}, {}
local function place(poly, p, vs, vc, vsin)
    local n = #poly
    for i = 1, n do
        local x, y = toMiniWith(p, poly[i][1], poly[i][2], vs, vc, vsin)
        if not x then return nil end
        local q = points_[i]
        if not q then q = {}; points_[i] = q end
        q[1], q[2] = x, y
        placed[i] = q
    end
    for i = n + 1, #placed do placed[i] = nil end
    return placed
end

-- One smooth outline per group of spawns (like the world map's areas), and a
-- smaller copy of it on top for the soft edge. level: P.LEVELS.
local function drawAreaMini(p, goal, color, level)
    local patches = ns.areaShapes and ns.areaShapes.Patches(goal, p.cont)
    if not patches then return end
    local radius, square = Minimap:GetWidth() / 2, ns.areaShapes.Square()
    local vs, vc, vsin = view()
    local alpha = P.LEVELS[level] or P.LEVELS.plain
    for _, patch in ipairs(patches) do
        local x, y = toMiniWith(p, patch.x, patch.y, vs, vc, vsin)
        local reach = patch.r * vs
        if x and x > -radius - reach and x < radius + reach and y > -radius - reach and y < radius + reach then
            P.FillShape(place(patch.edge, p, vs, vc, vsin), radius, color, alpha, square)
            P.FillShape(place(patch.core, p, vs, vc, vsin), radius, color, alpha, square)
        end
    end
end

-- A convex outline (list of {x, y}) shrunk towards its middle by `f`.
function P.Shrink(poly, f)
    local cx, cy = 0, 0
    for _, v in ipairs(poly) do cx, cy = cx + v[1], cy + v[2] end
    cx, cy = cx / #poly, cy / #poly
    local out = {}
    for i, v in ipairs(poly) do out[i] = { cx + (v[1] - cx) * f, cy + (v[2] - cy) * f } end
    return out
end

-- Where row y crosses a convex outline: x from, x to (nil if it doesn't).
function P.ShapeRow(poly, y)
    local lo, hi
    local m = #poly
    for i = 1, m do
        local a, b = poly[i], poly[i % m + 1]
        local y1, y2 = a[2], b[2]
        if (y >= y1 and y <= y2) or (y >= y2 and y <= y1) then
            local x = (y1 == y2) and a[1] or (a[1] + (y - y1) * (b[1] - a[1]) / (y2 - y1))
            if not lo or x < lo then lo = x end
            if not hi or x > hi then hi = x end
            if y1 == y2 then
                if b[1] < lo then lo = b[1] end
                if b[1] > hi then hi = b[1] end
            end
        end
    end
    return lo, hi
end

-- Fill a convex outline with strips, clipped to the minimap (round, unless square).
function P.FillShape(poly, radius, color, alpha, square)
    if not poly or #poly < 3 then return end
    local lo, hi = math.huge, -math.huge
    for _, v in ipairs(poly) do
        if v[2] < lo then lo = v[2] end
        if v[2] > hi then hi = v[2] end
    end
    lo, hi = math.max(lo, -radius), math.min(hi, radius)
    local y = lo + ROW / 2
    while y < hi and nDiscs < P.STRIPS do
        local a, b = P.ShapeRow(poly, y)
        local m2 = square and radius * radius or radius * radius - y * y
        if a and m2 > 0 then
            local m = math.sqrt(m2)
            a, b = math.max(a, -m), math.min(b, m)
            if b > a then strip(a, b, y, color, alpha) end
        end
        y = y + ROW
    end
end

-- Redraw only when something you'd see changed: you moved a pixel's worth
-- (at least 2 yards; zoomed out a pixel is ~3 yards, so less often there),
-- turned (rotating minimap), zoomed, or the step / hovered step changed.
local lastAreas, lastSig = 0, nil
local function signature(p, goal)
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    local f = rot and ns.api.Safe(GetPlayerFacing and GetPlayerFacing()) or 0
    local scale = view()
    local step = (scale and scale > 0) and math.max(2, 1 / scale) or 2   -- yards per pixel
    return string.format("%d:%d:%d:%d:%s:%s:%s:%d", math.floor(p.wx / step), math.floor(p.wy / step),
        math.floor((f or 0) * 20), Minimap:GetZoom() or 0, tostring(goal and goal.key),
        tostring(hoverGoal and hoverGoal.key), tostring(ns.db.nav.minimapAreas), Minimap:GetWidth())
        .. ":" .. tostring(ns.db.nav.nearbyNodes) .. ":" .. tostring(ns.nearby and ns.nearby.version)
        .. ":" .. tostring(ns.nav and ns.nav.planVersion) .. ":" .. tostring(ns.questMarks and ns.questMarks.StepDone(hoverGoal and hoverGoal.key))
        .. ":" .. tostring(P.empty) .. ":" .. tostring(P.hereColor ~= nil) .. ":" .. tostring(ns.areaTip and ns.areaTip.version)
end

-- Pure: the same step? (A step is made again with each new route: by its key.)
function P.SameStep(a, b) return a ~= nil and b ~= nil and (a == b or (a.key ~= nil and a.key == b.key)) end
-- The colour a step's cloud has now: in the area of the arrow's step, it takes the arrow's colour (it stands
-- in for the dot); else its own (AreaColors.lua).
function P.CloudColor(goal)
    if P.hereColor and P.SameStep(goal, P.lastGoal) then return P.hereColor end
    return ns.areaColors and ns.areaColors.Of(goal) or ns.theme.route
end

-- Pure: which steps' areas are drawn, and how solid each. goal: the arrow's step; lit: the steps pointed at
-- (in a list, or on the minimap itself), n of them. Those come first (they get the strips first).
-- -> out: { { goal, level } }, how many (its rows are used again: only the first n count)
function P.WhatToDraw(goal, lit, n, out)
    out = out or {}
    local k, seen = 0, false
    local function add(g, level)
        k = k + 1
        out[k] = out[k] or {}
        out[k].goal, out[k].level = g, level
    end
    for i = 1, n or 0 do
        add(lit[i], "lit")
        if P.SameStep(lit[i], goal) then seen = true end
    end
    if goal and not seen then add(goal, k > 0 and "dim" or "plain") end
    return out, k
end
local toDraw, one_ = {}, {}
-- The steps lit now: under the cursor on the minimap (AreaTip.lua), else the row pointed at in a list, with
-- the steps that share its row.
local function litNow()
    local AT = ns.areaTip
    if AT and (AT.nLit or 0) > 0 then return AT.lit, AT.nLit end
    if not hoverGoal then return one_, 0 end
    -- (26.52.102) Done while the mouse still rests on its row: its area goes with it.
    if ns.questMarks and ns.questMarks.StepDone(hoverGoal.key) then return one_, 0 end
    local row = ns.areas and ns.nav and ns.areas.MembersOf(ns.nav.plan, hoverGoal)
    if row then return row, #row end
    one_[1] = hoverGoal
    return one_, 1
end
-- (0.35.619) "Profession steps on the minimap only ... a dot for them that's very clear that it's there.
-- The user hovers it ... maybe the icon is on that area." The herbs and ore near you that still raise your
-- skill: the profession's icon on each (the nearest P.NODE_ICONS), in its colour; hover: what it is.
P.NODE_ICONS, P.NODE_ICON_SIZE = 24, 14   -- (0.35.622: every one in view, so none hops to another spot as you move)
P.NODE_DOT, P.NODE_GAP = 6, 9             -- (0.35.637) the others: a dot this wide; dots closer than this (pixels) are one
P.CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"   -- a plain round mask, tinted
-- Pure: which marks to draw. placed: { { e (its spot and yards), x, y } }, nearest first. The nearest
-- is an icon; each other is a dot unless it's within `gap` pixels of one already drawn (then it's merged
-- into that one, counted). -> { { e, x, y, icon, merged } }
function P.NodeMarks(placed, max, gap)
    local out = {}
    for _, m in ipairs(placed or {}) do
        local near
        for _, o in ipairs(out) do
            if (o.x - m.x) ^ 2 + (o.y - m.y) ^ 2 < (gap or 0) ^ 2 then near = o break end
        end
        if near then near.merged = (near.merged or 0) + 1
        elseif #out < (max or 24) then
            out[#out + 1] = { e = m.e, x = m.x, y = m.y, icon = #out == 0, merged = 0 }
        end
    end
    return out
end
local nodeIcons = {}
-- (0.35.640) "Why don't we do a very thin circle around where it would be, so then you can see if it's
-- there or not ... the center of it is transparent ... if that dot can indicate to me like it's ... grayed
-- out right now ... and then as I get closer it goes transparent so I can see if the dot's actually there."
-- Each spot near you that you can gather: a thin white ring, open in the middle, so the game's own
-- yellow dot shows inside it when one is up (and nothing does when it isn't). Further than the game
-- shows its dots (P.NodeSeen yards): a grey disc instead, "can't tell from here".
P.NODE_RING, P.NODE_SEGMENTS = 5, 10   -- pixels across the ring's middle; lines it's drawn with
P.NODE_SEEN = 100                      -- yards: nearer, the game shows a herb that's up (/flow nodes seen <yd>)
P.NODE_FAR_ALPHA = 0.3                 -- the grey middle, too far to tell: thin enough for the game's dot to show through
function P.NodeSeen() return tonumber(ns.db and ns.db.nav and ns.db.nav.nodeSeen) or P.NODE_SEEN end
-- Pure: how a spot looks. d: yards away; seen: P.NodeSeen(). -> "ring" (look for the game's dot) or "far"
function P.NodeLook(d, seen) return (d or 0) <= (seen or P.NODE_SEEN) and "ring" or "far" end
local function nodeIcon(i)
    local b = CreateFrame("Button", nil, Minimap)
    local size = P.NODE_RING * 2 + 4
    b:SetSize(size, size)
    b:SetFrameLevel(Minimap:GetFrameLevel() + 4)
    b.fill = b:CreateTexture(nil, "BACKGROUND")
    b.fill:SetPoint("CENTER")
    b.fill:SetSize(P.NODE_RING * 2, P.NODE_RING * 2)
    b.fill:SetTexture(P.CIRCLE)
    b.lines = {}
    for k = 1, P.NODE_SEGMENTS do
        local a1, a2 = (k - 1) / P.NODE_SEGMENTS * 2 * math.pi, k / P.NODE_SEGMENTS * 2 * math.pi
        local l = b:CreateLine(nil, "ARTWORK")
        l:SetThickness(1.2)
        l:SetStartPoint("CENTER", b, P.NODE_RING * math.cos(a1), P.NODE_RING * math.sin(a1))
        l:SetEndPoint("CENTER", b, P.NODE_RING * math.cos(a2), P.NODE_RING * math.sin(a2))
        b.lines[k] = l
    end
    -- (0.35.698) "Just in case we get that calculation wrong, it'd be cool if the yellow dot would appear on
    -- top of that gray circle." The game draws its yellow dots in the minimap itself, under every add-on
    -- frame, so nothing can lift them over Flow's. The grey middle is see-through instead (it was 75%
    -- solid): a herb that's up shows through it even when Flow guessed it was too far to tell.
    function b:SetLook(look)
        self.look = look
        local far = look == "far"
        self.fill:SetShown(far)
        self.fill:SetVertexColor(0.35, 0.35, 0.38, P.NODE_FAR_ALPHA)
        for _, l in ipairs(self.lines) do
            if far then l:SetColorTexture(0.15, 0.15, 0.18, 0.9) else l:SetColorTexture(1, 1, 1, 0.9) end
        end
    end
    b:SetScript("OnEnter", function(self)
        local s = self.spot
        if not s then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        -- (0.35.856) What to gather and why it's marked ("Pick Liferoot", your skill, the profession step it's
        -- for, "on the minimap only"): MarkTip.lua, the same lines as the minimap's profession pin.
        local MK = ns.markTip
        if MK and pcall(MK.Node, GameTooltip, s, { d = self.d, look = self.look, seen = P.NodeSeen(), merged = self.merged }) then
            GameTooltip:AddLine("Right-click: menu.", 0.6, 0.6, 0.6)
            GameTooltip:Show()
            return
        end
        local NB = ns.nearby
        local c = NB and NB.COLOR[s.prof] or { 1, 1, 1 }
        GameTooltip:AddLine(s.name, c[1], c[2], c[3])
        GameTooltip:AddLine(string.format("%s %d%s", s.prof, s.skill or 1, self.skillUp and ": still raises your skill" or ""), 1, 1, 1)
        if self.look == "far" then
            GameTooltip:AddLine(string.format("About %d yd: too far for the minimap to show whether one is up. Nearer than %d yd the ring opens: the game's yellow dot inside it means it's there.", self.d or 0, P.NodeSeen()), 0.7, 0.7, 0.7, true)
        else
            GameTooltip:AddLine(string.format("About %d yd. A yellow dot inside the ring: it's there. None: someone took it, or it hasn't come back yet.", self.d or 0), 0.7, 0.7, 0.7, true)
        end
        if s.learned then GameTooltip:AddLine("You've gathered one here before.", 0.6, 0.8, 1) end
        if (self.merged or 0) > 0 then GameTooltip:AddLine(string.format("And %d more spot(s) right by it.", self.merged), 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:RegisterForClicks("RightButtonUp")   -- (26.53.42)
    b:SetScript("OnClick", function(self)
        if self.spot then ns.nav.OpenProfMenu({ goal = ns.markTip.NodeGoal(self.spot), point = self.spot, owner = self }) end
    end)
    nodeIcons[i] = b
    return b
end
function P.DrawNodeIcons(p)
    local NB = ns.nearby
    local list = (p and NB and NB.AllNearYou and ns.db.nav.minimapPin ~= false and not P.OnFlight()) and NB.AllNearYou(700, 80) or {}
    local radius = (Minimap:GetWidth() or 0) / 2
    local placed = {}
    local ranks = {}
    for _, e in ipairs(list) do
        local x, y = toMini(p, e.spot.wx, e.spot.wy)
        if x and (x * x + y * y) <= (radius - 8) ^ 2 then placed[#placed + 1] = { e = e, x = x, y = y } end
    end
    local marks = P.NodeMarks(placed, P.NODE_ICONS, P.NODE_GAP)
    local seen = P.NodeSeen()
    for prof in pairs(NB.ICON or {}) do ranks[prof] = ns.api and ns.api.Skill and select(1, ns.api.Skill(prof)) or nil end
    for n, m in ipairs(marks) do
        local e = m.e
        local b = nodeIcons[n] or nodeIcon(n)
        b:SetLook(P.NodeLook(e.d, seen))
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", m.x, m.y)
        local rank = tonumber(ranks[e.spot.prof])
        b.spot, b.d, b.merged, b.skillUp = e.spot, math.floor(e.d), m.merged, rank and NB.SkillUp(e.spot.skill, rank) or nil
        b:Show()
    end
    for i = #marks + 1, #nodeIcons do nodeIcons[i]:Hide() end
    P.nodesShown = #marks
    return #marks
end
P._NodeIcons = function() return nodeIcons end   -- (tests)

-- (0.35.704) "The circles that we add to the minimap do not redraw at the same rate that the actual yellow
-- dots do ... it looks funny when the user flies ... if drawn on a point shouldn't they all move together?"
-- The game draws its dots inside the minimap's own picture, every frame; an add-on can only lay frames over
-- it and move them itself, and these were moved with the rest of Flow's marks: five times a second, once
-- you'd gone a couple of yards. Now each ring is moved every frame from its own spot (the spots themselves
-- are still found five times a second), and on a flight path they're hidden: nothing to gather up there.
-- Pure: where a ring goes, or nil when it's past the edge. x, y: its place from the middle; radius: the minimap's.
function P.NodeFollow(x, y, radius)
    if not (x and y and radius) then return nil end
    if x * x + y * y > (radius - 8) ^ 2 then return nil end
    return x, y
end
function P.OnFlight() return ns.going.Flight() or false end
local followSig
function P.FollowNodes(p)
    if not (p and Minimap) then return 0 end
    local sig = string.format("%.1f:%.1f:%.3f:%s", p.wx or 0, p.wy or 0,
        (GetCVar and GetCVar("rotateMinimap") == "1") and (ns.api.Safe(GetPlayerFacing and GetPlayerFacing()) or 0) or 0, tostring(Minimap:GetZoom()))
    if sig == followSig then return 0 end
    followSig = sig
    local radius, moved = (Minimap:GetWidth() or 0) / 2, 0
    for _, b in ipairs(nodeIcons) do
        if b:IsShown() and b.spot then
            local mx, my = toMini(p, b.spot.wx, b.spot.wy)
            local x, y = P.NodeFollow(mx, my, radius)
            if x then
                b:ClearAllPoints()
                b:SetPoint("CENTER", Minimap, "CENTER", x, y)
                b:SetAlpha(1)
                moved = moved + 1
            else
                b:SetAlpha(0)
            end
        end
    end
    return moved
end
local follower = CreateFrame("Frame")
ns.perf.SetOnUpdate(follower, function()
    if (P.nodesShown or 0) == 0 or not ns.nav then return end
    if P.OnFlight() then
        for _, b in ipairs(nodeIcons) do b:Hide() end
        P.nodesShown = 0
        return
    end
    local ok, p = pcall(ns.nav.PlayerPos, ns.nav)
    if ok and p then pcall(P.FollowNodes, p) end
end, function() return (P.nodesShown or 0) > 0 and 0 or 0.2 end)

-- Are the areas on the minimap at all?
function P.AreasOn()
    return ns.db.nav.minimapPin ~= false and ns.db.nav.minimapAreas ~= false and not (ns.Lite and ns.Lite())
end
function P:UpdateAreas(p, goal, force)
    if not Minimap then return end
    if not force and GetTime() - lastAreas < 0.2 then return end
    lastAreas = GetTime()
    if p then
        local sig = signature(p, goal)
        if not force and sig == lastSig then return end
        lastSig = sig
    end
    if not areaHost then
        areaHost = CreateFrame("Frame", nil, Minimap)
        areaHost:SetAllPoints(Minimap)
        areaHost:SetFrameLevel(Minimap:GetFrameLevel() + 2)   -- under the pin
    end
    local oldD = nDiscs
    nDiscs = 0
    local n = 0
    if P.AreasOn() and p and not P.empty then
        local lit, nLit = litNow()
        _, n = P.WhatToDraw(goal, lit, nLit, toDraw)
        for i = 1, n do drawAreaMini(p, toDraw[i].goal, P.CloudColor(toDraw[i].goal), toDraw[i].level) end
    end
    -- (0.35.986) Every spot of the step as a pin, and a patrolling mob's path (MobSpots.lua).
    local MS = ns.mobSpots
    if MS then
        MS.MiniBegin()
        for i = 1, n do
            local d = toDraw[i]
            pcall(MS.Mini, p, d.goal, ns.areaColors.Of(d.goal) or ns.theme.route, areaHost, toMini, d.level)
        end
        MS.MiniEnd()
    end
    -- Ore and herbs you can gather near you (Crafting/Nearby.lua): a thin ring on each spot.
    -- (0.35.640: no clouds round them any more: "I don't think we need these areas around it. I think we
    -- just need ... a little dot on each of the places where we know that we can get a herb from".)
    if ns.nearby and not (ns.Lite and ns.Lite()) then pcall(P.DrawNodeIcons, not P.empty and p or nil) end
    for i = nDiscs + 1, oldD do discs[i]:Hide() end
end
P.UpdateAreas = ns.perf.Wrap("minimap areas", P.UpdateAreas)   -- (/flow perf)

-- The Flow Tracker and the Flow Router call this while you hover one of their rows (nil = none).
function P:SetHover(goal)
    if goal == nil and hoverGoal == nil then return end
    hoverGoal = goal
    P.lastP = P.lastP or (ns.nav and ns.nav:PlayerPos())
    if not ns.planJob.On() then P:UpdateAreas(P.lastP, P.lastGoal, true) return end
    -- (26.53.72) Once, however many rows the mouse went over in this frame.
    ns.turns.Once("minimap areas: what you point at", function() P:UpdateAreas(P.lastP, P.lastGoal, true) end, P.hoverCost)
end
P.hoverCost = { hand = true, cost = 0 }

-- (26.53.61) What's pointed at in a list has no place known (MapOverlay.lua's M.none): for as long as it is, nothing of
-- the route is on the minimap, no area, ring, dot or arrow, so nothing there passes for its place. All of it is put away
-- and back at once, not at the next look.
P.empty = nil
ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Step areas on the minimap", synonyms = { "circles", "quest areas" },
    tip = "The area of the step the arrow points at, on the minimap (and the step you hover in the Flow Tracker). Point at the minimap over any step's area: it lights up, and a tooltip says what to look for there.",
    get = function() return ns.db.nav.minimapAreas ~= false end,
    set = function(on) ns.db.nav.minimapAreas = on and true or false; ns.minimapPin:Hide() end }

ns:Register("testAside", "minimap, no place", { of = function() return P end, none = { "empty" } })
local stepNow, profNow = {}, {}   -- what P:Update and P:UpdateProf were last told
function P:SetEmpty(on)
    on = on and true or nil
    if P.empty == on then return end
    P.empty = on
    if P.hidden or not (pin and P.lastP) then return end
    P:UpdateAreas(P.lastP, P.lastGoal, true)
    P:Update(P.lastP, stepNow.pt, P.lastGoal, stepNow.col, stepNow.here)
    if profPin then P:UpdateProf(P.lastP, profNow.pt, profNow.goal, nil, profNow.noArrow) end
end

-- p: player position (Nav:PlayerPos), pt: the step's point (nil: no dot),
-- goal: the step, col: the arrow's colour { r, g, b } (the dot matches it),
-- here: you've arrived.
function P:Update(p, pt, goal, col, here)
    if not Minimap then return end
    if not pin then build() end
    P.lastP, P.lastGoal, P.hidden = p, goal, nil
    stepNow.pt, stepNow.col, stepNow.here = pt, col, here
    P.markedPt = nil   -- (where the step's marker points, once one is drawn: MinimapFrame.lua, one marker per target)
    P.hereColor = (here and col) or nil
    pcall(P.UpdateAreas, P, p, goal)
    local MF = ns.minimapFrame
    if P.empty then pin:Hide(); if MF then MF:HideDot("step") end return end
    if not (p and pt and pt.wx and pt.cont == p.cont) then
        -- Arrived: a groove marker (only there when its tick is on) stays where it was, in the "here" colour.
        if MF then
            if here and col then MF:ColourDot("step", col) else MF:HideDot("step") end
        end
        pin:Hide()
        return
    end
    local x, y, _, east, south = toMini(p, pt.wx, pt.wy)
    if not x then pin:Hide(); if MF then MF:HideDot("step") end return end
    local radius = Minimap:GetWidth() / 2
    local d = math.sqrt(x * x + y * y)
    local edge = d > radius - P.EDGE_INSET
    local pinOn = ns.db.nav.minimapPin ~= false
    -- One marker per target. Only with Flow's minimap frame on AND its "your step" marker
    -- ticked (off by default: MinimapFrame.lua), a spot past the edge (or every spot, with the
    -- pin off) is the frame's groove marker, in the arrow's colour (green: your waypoint, a
    -- party member you follow). Otherwise all below is as it always was: the ring in view,
    -- the rim arrow (P.MAIN_ARROW_SIZE) past the edge.
    if MF and MF.Placement then
        if MF.Placement(MF.Applied(), MF.KindOn("step", ns.db.nav), edge, pinOn) == "groove" then
            local dc = col or ((goal and (goal.key == "user:wp" or goal.key == "user:follow")) and ns.theme.waypoint or ns.theme.route)
            MF:SetDot("step", x, y, dc)
            P.markedPt = pt
            pin:Hide()
            return
        end
        MF:HideDot("step")
    end
    if not pinOn then pin:Hide() return end
    local GP = ns.gamePin
    local gamePin = edge and GP ~= nil and GP.Shown ~= nil and GP.Shown() or false
    local look = P.Look(edge, gamePin)
    if edge then
        -- (Flow's own arrow sits where the game's would.)
        local inset = (look == "arrow") and P.ArrowInset(P.MAIN_ARROW_SIZE) or P.Inset(gamePin)
        x, y = x / d * (radius - inset), y / d * (radius - inset)
    end
    -- No arrow colour given: your waypoint, or a party member you follow, green.
    col = col or ((goal and (goal.key == "user:wp" or goal.key == "user:follow")) and ns.theme.waypoint or ns.theme.route)
    pin.dot:SetVertexColor(col[1], col[2], col[3], 1)
    pin.ring:SetVertexColor(col[1], col[2], col[3], 1)
    pin:SetSize(edge and 12 or 16, edge and 12 or 16)
    if pin.SetLook then pin:SetLook(look, col[1], col[2], col[3]) end
    -- In view: the gaps above and below (the game's up and down arrows). Over the
    -- game's arrow at the edge: turned so its tip points between two dots.
    if pin.SetTurn then pin:SetTurn((edge and gamePin) and P.TurnFor(math.atan2(y, x)) or P.RING_TURN) end
    if look == "arrow" and pin.SetArrow then pin:SetArrow(math.atan2(y, x)) end
    pin:SetAlpha((edge and not gamePin and look ~= "arrow") and 0.8 or 1)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", Minimap, "CENTER", x, y)
    pin.goal, pin.yards, pin.spot = goal, math.floor(math.sqrt(east * east + south * south)), pt
    P.markedPt = pt
    pin:Show()
end

function P.Pin() return pin end   -- (tests)

-- The profession step (or herb, or vein) the profession arrow points at.
-- (0.35.640) "The circle's black, and then the dots around it are white ... the black circle's masking
-- [the herb] ... the one the arrow's pointing at gets those dots around it. And then the dots around it
-- just need to match the arrow color." The same ring of 8 dots as the route's target, smaller (it rings
-- the game's small yellow dot), in the profession arrows' violet, the middle left open so the game's own
-- dot shows (or doesn't: then nothing's up there). At the edge: an arrow in the same colour.
P.PROF_RING_RADIUS = 8
-- (0.35.698) "If I don't have any of the professions arrows on, I don't think we should put the dots around
-- the circle ... it's really confusing the user if they don't have the arrow on." The violet ring says "this
-- is the one the arrow points at"; with no arrow of their own (On the minimap only) there's nothing it
-- belongs to, and every herb near you already has its own thin ring. Then a spot in view gets none; one
-- past the minimap's edge still gets the violet arrow on the rim, the only pointer that mode has.
-- Pure: edge: past the minimap's edge; arrowOn: a profession arrow of their own is showing.
-- -> "arrow", "ring" or nil (draw nothing).
function P.ProfLook(edge, arrowOn)
    if edge then return "arrow" end
    return arrowOn and "ring" or nil
end
function P:UpdateProf(p, pt, goal, color, noArrow)   -- (color: unused since 0.35.640: one profession colour)
    if not Minimap then return end
    if not profPin then
        profPin = makePin("FlowMinimapProfPin"); profPin:SetArrowSize(P.PROF_ARROW_SIZE)
        profPin:SetFrameLevel(Minimap:GetFrameLevel() + 7)   -- under the route dot
        profPin.ringRadius = P.PROF_RING_RADIUS
        profPin.turn = nil
        profPin:SetTurn(P.RING_TURN)
    end
    profNow.pt, profNow.goal, profNow.noArrow = pt, goal, noArrow
    local MF = ns.minimapFrame
    if P.empty or not (p and pt and pt.wx and pt.cont == p.cont) then
        profPin:Hide(); if MF then MF:HideDot("prof") end
        return
    end
    local x, y, _, east, south = toMini(p, pt.wx, pt.wy)
    if not x then profPin:Hide(); if MF then MF:HideDot("prof") end return end
    local radius = Minimap:GetWidth() / 2
    local d = math.sqrt(x * x + y * y)
    local edge = d > radius - 6
    local pinOn = ns.db.nav.minimapPin ~= false
    -- The frame's violet groove marker, only while a profession arrow of your own is on and its
    -- "profession step" marker is ticked (off by default): one marker per target, as the step's
    -- (the groove past the edge, the pin in view). Unticked: the pin and its rim arrow as ever.
    if MF and MF.Placement then
        if MF.Placement(MF.Applied(), (not noArrow) and MF.KindOn("prof", ns.db.nav), edge, pinOn) == "groove" then
            MF:SetDot("prof", x, y, ns.theme.profPointer)
            profPin:Hide()
            return
        end
        MF:HideDot("prof")
    end
    if not pinOn then profPin:Hide() return end
    local look = P.ProfLook(edge, not noArrow)
    if not look then profPin:Hide() return end
    if edge then local inset = P.ArrowInset(P.PROF_ARROW_SIZE); x, y = x / d * (radius - inset), y / d * (radius - inset) end
    local c = ns.theme.profPointer
    profPin:SetLook(look, c[1], c[2], c[3])
    if edge then profPin:SetArrow(math.atan2(y, x)) end
    profPin:SetSize(10, 10)
    profPin:SetAlpha(1)
    profPin:ClearAllPoints()
    profPin:SetPoint("CENTER", Minimap, "CENTER", x, y)
    profPin.goal, profPin.yards, profPin.spot = goal, math.floor(math.sqrt(east * east + south * south)), pt
    profPin:Show()
end
function P.ProfPin() return profPin end   -- (tests)

function P:Hide()
    if pin then pin:Hide() end
    if profPin then profPin:Hide() end
    if ns.minimapFrame then ns.minimapFrame:HideDot("step"); ns.minimapFrame:HideDot("prof") end
    P.hereColor = nil
    P.markedPt = nil
    P.hidden = true   -- (until the next P:Update: nothing to point at, AreaTip.lua)
    lastSig = nil   -- draw again next time
    for i = 1, nDiscs do discs[i]:Hide() end
    for _, b in ipairs(nodeIcons) do b:Hide() end   -- (0.35.619)
    P.nodesShown = 0
    nDiscs = 0
end

-- (0.35.640) /flow nodes seen <yards>: how near a herb or vein must be before the minimap shows whether
-- it's up (its ring opens). The game doesn't tell add-ons; 100 is a first guess, set it to what you see.
ns.commands.nodes = function(arg)
    local yd = tonumber((arg or ""):match("^%s*seen%s+(%d+)"))
    if yd then
        ns.db.nav.nodeSeen = math.max(20, math.min(400, yd))
        lastSig = nil
        ns:Print(string.format("herb and ore rings open (look for the game's yellow dot) within %d yd.", ns.db.nav.nodeSeen))
        return
    end
    ns:Print(string.format("herb and ore rings open within %d yd; nearer than that the minimap shows whether one is up. /flow nodes seen <yards> to change it.", P.NodeSeen()))
end

-- (0.35.856) Ctrl down or up over the minimap's step mark: its tooltip again, with or without the details,
-- as on any step (N.MoreHeld).
function P.CtrlChanged()
    if not (GameTooltip and GameTooltip:IsShown()) then return false end
    for _, f in ipairs({ pin, profPin }) do
        if f and f:IsShown() and GameTooltip:IsOwned(f) then
            local enter = f:GetScript("OnEnter")
            if enter then enter(f); return true end
        end
    end
    return false
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key == "LCTRL" or key == "RCTRL" then pcall(P.CtrlChanged) end
end)
