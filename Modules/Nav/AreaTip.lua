-------------------------------------------------------------------------------
-- Flow - Nav/AreaTip.lua
-- Pointing at an area on the minimap says what to look for there.
--
-- "If I hover over an area in the minimap, it would be nice if the tooltip said
-- what quest or thing I'm looking for in that area, because it's like I get a
-- whole bunch of these. Maybe I'm doing a couple quests or there's a couple of
-- things in the area and I don't know which bubble, which area is for which part
-- of the quest."
--
--   (teal) Silky Sutures: Surgical Spidersilk 9/12
--   from Plains Creeper, Giant Plains Creeper
--   Step 1: where the arrow leads
--
-- Every step with an area answers, drawn on the minimap or not: the arrow's, the
-- later ones, what's done along the way and what's off the route now (the game
-- may draw quest areas of its own there, which an add-on can't read). Over several,
-- each is named, the arrow's first, with its area's colour beside it
-- (AreaColors.lua). While you point, those areas light up and the others fade.
--
-- It never stands in the way of the minimap: no frame lies over it. While the
-- mouse is over the minimap, Flow asks where the cursor is and which area that is
-- (AreaShapes.lua). Flow's words are in a tooltip of Flow's own, under the game's
-- when that shows one (a herb, a player, a flight master); nothing is written into
-- the game's, and over another add-on's button, or a mark of Flow's with a tooltip
-- of its own, there is none.
--
-- The world map's areas list what's under the cursor with the same words
-- (AT.FillMap), where they lie over each other.
-------------------------------------------------------------------------------

local _, ns = ...
local AT = {}
ns.areaTip = AT

AT.CAP = 3            -- areas named before "and N more" (Ctrl: as many as a tooltip has room for, TipRows.lua)
AT.NAMES = 2          -- mobs named before "and N more"
AT.MORE_NAMES = 12    -- and with Ctrl
AT.DETAILS = 4        -- detail lines an area, with several of them and Ctrl held
AT.WAIT = 0.2         -- seconds between looks at whether the mouse is over the minimap
AT.EVERY = 0.08       -- seconds between looks at which area, while it is
AT.LINE_PX = 5        -- pixels: this near a patrol's line, or a spot, you point at it
AT.KEEP = 8           -- pointings kept for the diagnostics

AT.lit, AT.nLit = {}, 0   -- the steps whose areas are under the cursor (MinimapPin.lua lights them)
AT.version = 0            -- goes up when they change

-------------------------------------------------------------------------------
-- Words (pure)
-------------------------------------------------------------------------------

-- What to look for: "Silky Sutures: Surgical Spidersilk 9/12", "Wolves: kill Gray Wolf 3/8", "Pick Liferoot".
-- members: the steps of an area's one row (Areas.lua); spot: the herb or vein there.
function AT.What(goal, members, spot)
    local AR, MK = ns.areas, ns.markTip
    if members and #members > 1 then
        local text = AR.FoldText(members)
        if text then return text end
    end
    if spot or goal.nearby then return MK.GatherWords(spot or goal.nearby) end
    if goal.loot then
        local s = "Loot " .. tostring(goal.loot)
        if goal.need then s = string.format("%s %d/%d", s, goal.have or 0, goal.need) end
        return s .. (goal.prof and (", for " .. goal.prof) or "")
    end
    local have, need, name = AR.Count(goal)
    if need and name ~= goal.title and name ~= goal.key and name ~= "?" then
        if goal.kind == "kill" then name = "kill " .. name end
        return string.format("%s%s %d/%d", goal.title and (goal.title .. ": ") or "", name, have, need)
    end
    return (tostring(goal.text or goal.title or "?"):gsub("(%d+) %-> (%d+)", "%1/%2"))
end

-- Who gives it or drops it: "from Plains Creeper, Giant Plains Creeper", or nil. The likeliest first.
function AT.From(goal, max)
    if goal.nearby then return nil end
    local names, seen = {}, {}
    local function add(n)
        if type(n) == "string" and n ~= "" and n ~= goal.target and not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    if type(goal.droppers) == "table" and ns.quests and ns.quests.ByRate then
        for _, m in ipairs(ns.quests.ByRate(goal.droppers)) do add(m.name) end
    end
    for _, n in ipairs(type(goal.npcs) == "table" and goal.npcs or {}) do add(n) end
    if #names == 0 then return nil end
    local shown = math.min(#names, max or AT.NAMES)
    local s = table.concat(names, ", ", 1, shown)
    if #names > shown then s = string.format("%s and %d more", s, #names - shown) end
    return ((goal.kind == "kill" and not goal.loot) and "such as " or "from ") .. s
end

-- Whether it's the step the arrow leads to, a later one, or something else.
-- e: { goal, role ("lead", "next", "later", "way", "along", "prof", "off"), n (its row's number), why (off: the reason) }
function AT.Role(e)
    if e.role == "lead" then return string.format("Step %d: where the arrow leads", e.n or 1) end
    if e.role == "next" then return string.format("Step %d: next on your route", e.n or 1) end
    if e.role == "later" then return string.format("Step %d: later on your route", e.n or 1) end
    if e.role == "way" then return "On the way to your next steps: as you meet them" end
    if e.role == "along" then return "Along the way: loot it as you meet them, no trip of its own" end
    if e.role == "prof" then return "Your profession step, beside the route" end
    return "Not on your route now" .. (e.why and e.why ~= "" and (": " .. e.why) or "")
end

-- A square of a colour ({ r, g, b }), for a line of text.
function AT.Swatch(c)
    local function n(v) return math.floor((v or 1) * 255 + 0.5) end
    return string.format("|TInterface\\Buttons\\WHITE8X8:10:10:0:0:8:8:0:8:0:8:%d:%d:%d|t", n(c[1]), n(c[2]), n(c[3]))
end

-- The tooltip's lines, { text, r, g, b }. list: { { goal, members, role, n, why, color, spot, how } }, the
-- arrow's step first; how: "path" (a patrol's line), "been" (a spot you've looked at).
-- opts: { more (Ctrl held), footer }
function AT.Lines(list, opts)
    opts = opts or {}
    local out, n = {}, #(list or {})
    local function add(text, r, g, b) out[#out + 1] = { text, r, g, b } end
    local shown = opts.more and n or math.min(n, AT.CAP)
    local blocks = {}
    for i = 1, shown do
        local e = list[i]
        out = {}
        add(AT.Swatch(e.color or { 1, 1, 1 }) .. " " .. AT.What(e.goal, e.members, e.spot), 1, 1, 1)
        local from = not (e.members and #e.members > 1) and not e.spot and AT.From(e.goal, opts.more and AT.MORE_NAMES or nil) or nil
        if from then add(from, 0.85, 0.85, 0.85) end
        if e.how == "path" then add("It walks along this line", 0.85, 0.85, 0.85) end
        if e.how == "been" then add("You've looked here: it wasn't there", 0.85, 0.85, 0.85) end
        if opts.more then
            local k = 0
            for _, d in ipairs(e.goal.details or {}) do
                if k < AT.DETAILS and not d:find("^Quest: ") and not d:find("^Objective: ") and not d:find("^In this area with ") then
                    k = k + 1
                    add(d, 0.7, 0.7, 0.7)
                end
            end
        end
        local lead = e.role == "lead"
        add(AT.Role(e), lead and 1 or 0.6, lead and 0.82 or 0.6, lead and 0.25 or 0.6)
        blocks[i] = { head = table.remove(out, 1), lines = out }
    end
    -- (26.53.2) Every area's name first, the arrow's with all of its lines, then as many of the others' as fit.
    out = ns.tipRows.Blocks(blocks, ns.tipRows.TALL, { " ", 1, 1, 1 }, function(text) return { text, 0.6, 0.6, 0.6 } end)
    if n > shown then add(string.format("and %d more here", n - shown), 0.6, 0.6, 0.6) end
    if not opts.more and n > 0 then add(ns.nav and ns.nav.MORE_HINT or "Hold Ctrl for details", 0.5, 0.5, 0.5) end
    if opts.footer then add(opts.footer, 0.55, 0.55, 0.55) end
    return out
end

-- Where Flow's tooltip goes beside the game's: under it, over it when there's no room under it.
-- bottom: its lower edge; height: Flow's -> point, relative point, y
function AT.Beside(bottom, height)
    if bottom and height and bottom < height + 4 then return "BOTTOMRIGHT", "TOPRIGHT", 2 end
    return "TOPRIGHT", "BOTTOMRIGHT", -2
end

-------------------------------------------------------------------------------
-- The steps with an area, the arrow's first
-------------------------------------------------------------------------------

-- Pure: ctx: { plan, fold (Areas.lua), along, blocked, prof (a goal), leads (the arrow is on the route's first step),
-- short(goal) -> why it's off the route } -> { { goal, members, role, n, why } }
function AT.Steps(ctx)
    local out, seen = {}, {}
    local function add(goal, role, n, why, members)
        if not goal or (goal.key and seen[goal.key]) then return end
        if goal.key then seen[goal.key] = true end
        if members then
            local any = false
            for _, m in ipairs(members) do
                if m.key then seen[m.key] = true end
                any = any or (m.area and m.points and #m.points > 0)
            end
            if not any then return end
        elseif not (goal.area and goal.points and #goal.points > 0) then return end
        out[#out + 1] = { goal = goal, members = members, role = role, n = n, why = why }
    end
    for i, s in ipairs(ctx.plan or {}) do
        local row = ctx.fold and ctx.fold.rowOf[i] or i
        if s.along then add(s.goal, "way")   -- (its mobs are all over: done on the way to the others, Spread.lua)
        else add(s.goal, row > 1 and "later" or (ctx.leads and "lead" or "next"), row, nil, ctx.fold and ctx.fold.members[i] or nil) end
    end
    for _, g in ipairs(ctx.along or {}) do add(g, "along") end
    add(ctx.prof, "prof")
    for _, g in ipairs(ctx.blocked or {}) do add(g, "off", nil, ctx.short and ctx.short(g) or nil) end
    return out
end

local steps, madeOf = {}, {}
-- The steps now; worked out again when the route is another one.
function AT.Now()
    local N = ns.nav
    if not N then return steps end
    local pc, cur = N.profChoice, N.current
    local prof = pc and pc.goal or nil
    local leads = not (cur and cur.waypoint)
    local m = madeOf
    if m.plan ~= N.plan or m.along ~= N.alongGoals or m.blocked ~= N.blockedGoals or m.prof ~= prof or m.leads ~= leads then
        m.plan, m.along, m.blocked, m.prof, m.leads = N.plan, N.alongGoals, N.blockedGoals, prof, leads
        steps = AT.Steps({ plan = N.plan, fold = ns.areas and N.plan and ns.areas.FoldOf(N.plan) or nil, along = N.alongGoals,
            blocked = N.blockedGoals, prof = prof, leads = leads, short = N.ShortBlocked })
    end
    return steps
end

-- How a place is in a step's area: "area", "path", "been" (a spot you've looked at), or nil. near: yards that
-- count as on a line or a spot.
local function howAt(goal, cont, wx, wy, near)
    local SH, MS = ns.areaShapes, ns.mobSpots
    local paths = MS and MS.PathsOf(goal)
    if paths then
        local d = SH.PathYards(paths, cont, wx, wy)
        if d and d <= near then return "path" end
    end
    if not SH.Hit(goal, cont, wx, wy) then return nil end
    if MS then
        local pt, d = SH.Nearest(goal, cont, wx, wy)
        if pt and d <= near and MS.Been(goal, pt) then return "been" end
    end
    return "area"
end

-- The steps under a place, in order. out: { step, ... }, how: { how each, ... } (both used again). -> how many
function AT.Under(list, cont, wx, wy, near, out, how)
    local n = 0
    for _, e in ipairs(list) do
        local h
        if e.members then
            for _, g in ipairs(e.members) do h = h or (g.area and howAt(g, cont, wx, wy, near)) or nil end
        else h = howAt(e.goal, cont, wx, wy, near) end
        if h then
            n = n + 1
            out[n], how[n] = e, h
        end
    end
    return n
end

-- What AT.Lines reads, from the steps found.
local function entries(found, how, n, cont, wx, wy, skip)
    local out = {}
    for i = 1, n do
        local e = found[i]
        if not (skip and (e.goal == skip or e.goal.key == skip.key)) then
            local pt = e.goal.nearby and ns.areaShapes.Nearest(e.goal, cont, wx, wy) or nil
            out[#out + 1] = { goal = e.goal, members = e.members, role = e.role, n = e.n, why = e.why, how = how[i],
                spot = pt and pt.spot or nil, color = ns.minimapPin.CloudColor(e.goal) }
        end
    end
    return out
end

local function put(tt, lines)
    for _, l in ipairs(lines) do tt:AddLine(l[1], l[2], l[3], l[4], true) end
end

-------------------------------------------------------------------------------
-- The minimap
-------------------------------------------------------------------------------

local found, foundHow, nFound = {}, {}, 0
local at = {}        -- the last look: the cursor, you, the minimap's scale and turn, the steps
local shown = {}     -- what the tooltip says now: version, Ctrl, the game's tooltip under it
local tip, driver
AT.log = {}

-- Is the mouse over the minimap, not turning the camera?
function AT.Over()
    if not (Minimap and Minimap:IsVisible() and Minimap:IsMouseOver()) then return false end
    return not (IsMouselooking and IsMouselooking())
end

-- The cursor, in pixels right and up of the minimap's middle.
local function cursor()
    local s = Minimap:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local cx, cy = Minimap:GetCenter()
    if not (x and cx and s and s > 0) then return nil end
    return x / s - cx, y / s - cy
end

-- Frames the minimap itself is: anything else under the mouse has a tooltip of its own, or lies over it.
AT.PLAIN = { Minimap = true, MinimapCluster = true, MinimapBackdrop = true, WorldFrame = true }
-- -> true when nothing but the minimap is under the mouse, else false and that frame's name
function AT.Free()
    local f
    if GetMouseFoci then
        local ok, foci = pcall(GetMouseFoci)
        f = ok and type(foci) == "table" and foci[1] or nil
    elseif GetMouseFocus then
        local ok, one = pcall(GetMouseFocus)
        f = ok and one or nil
    end
    if f == nil or f == Minimap or f == WorldFrame then return true end
    local ok, name = pcall(function() return f:GetName() end)
    name = ok and ns.api.Safe(name) or nil
    if name and AT.PLAIN[name] then return true end
    return false, name or "a frame with no name"
end

-- The game's own tooltip (or an add-on's in it), while it's up.
local function gameTipUp()
    return GameTooltip ~= nil and ns.api.Safe(GameTooltip:IsShown()) == true
end

-- For the diagnostics: where you pointed, what was there and which tooltip said it.
function AT.Note(east, south, list, owner)
    local names = {}
    for i, e in ipairs(list) do names[i] = string.format("%s [%s, %s]", tostring(e.goal.key), e.role, e.how or "area") end
    local what = table.concat(names, "; ")
    local last = AT.log[#AT.log]
    if last and last.what == what and last.owner == owner then last.n = last.n + 1 return end
    AT.log[#AT.log + 1] = { t = date("%H:%M:%S"), east = east, south = south, what = what, owner = owner, n = 1 }
    if #AT.log > AT.KEEP then table.remove(AT.log, 1) end
end

local function redraw()
    local P = ns.minimapPin
    AT.version = AT.version + 1
    if P and P.lastP and not P.hidden then P:UpdateAreas(P.lastP, P.lastGoal, true) end
end

-- The steps found are the ones to light: said to the minimap when they're others than before.
local function light(n)
    local k, same = 0, true
    for i = 1, n do
        local e = found[i]
        for j = 1, e.members and #e.members or 1 do
            local g = e.members and e.members[j] or e.goal
            k = k + 1
            if AT.lit[k] ~= g then AT.lit[k], same = g, false end
        end
    end
    if k ~= AT.nLit then same = false end
    for i = k + 1, #AT.lit do AT.lit[i] = nil end
    AT.nLit = k
    if not same then redraw() end
end

local function hideTip()
    if tip and tip:IsShown() then tip:Hide() end
end

local function makeTip()
    if tip then return tip end
    tip = CreateFrame("GameTooltip", "FlowAreaTip", UIParent, "GameTooltipTemplate")
    tip:SetFrameStrata("TOOLTIP")
    return tip
end
AT._Tip = function() return tip end   -- (tests)

-- Flow's tooltip, for the steps found. up: the game's is there; told: the step it already has Flow's lines for.
local function say(cont, wx, wy, east, south, more, up, told)
    local list = entries(found, foundHow, nFound, cont, wx, wy, told)
    AT.Note(east, south, list, up and (told and "the game's, with Flow's lines for the step" or "the game's, Flow's beside it") or "Flow's")
    if #list == 0 then hideTip() return end
    local tt = makeTip()
    if up then tt:SetOwner(Minimap, "ANCHOR_NONE") else ns.Tip(Minimap, "ANCHOR_LEFT", tt) end
    tt:ClearLines()
    local whole = #list == 1 and more and not list[1].spot and ns.markTip.Fill(tt, list[1].goal)
    if not whole then put(tt, AT.Lines(list, { more = more })) end
    tt:Show()
    if up then
        local point, rel, y = AT.Beside(ns.api.Safe(GameTooltip:GetBottom()), tt:GetHeight())
        tt:ClearAllPoints()
        tt:SetPoint(point, GameTooltip, rel, 0, y)
    end
end

-- One look: the cursor at x, y (pixels from the middle), you at p, half the minimap's width, its scale and turn.
-- free: nothing but the minimap under the mouse (AT.Free), asked only over an area.
function AT.Look(x, y, p, radius, scale, c, s, free, force)
    local SH, N = ns.areaShapes, ns.nav
    local list = AT.Now()
    local more = N.MoreHeld() and true or false
    local up = gameTipUp()
    local a = at
    local moved = force or a.x ~= x or a.y ~= y or a.px ~= p.wx or a.py ~= p.wy or a.cont ~= p.cont or a.scale ~= scale or a.c ~= c or a.s ~= s or a.list ~= list
    if not moved and shown.more == more and shown.up == up then return nFound end
    if moved then
        a.x, a.y, a.px, a.py, a.cont, a.scale, a.c, a.s, a.list = x, y, p.wx, p.wy, p.cont, scale, c, s, list
        a.inside = SH.InMap(x, y, radius, SH.Square())
        nFound = 0
        if a.inside then
            a.east, a.south = SH.FromMini(x, y, scale, c, s)
            a.wx, a.wy = N.FromOffset(p, a.east, a.south)
            if a.wx then nFound = AT.Under(list, p.cont, a.wx, a.wy, AT.LINE_PX / scale, found, foundHow) end
        end
    end
    if nFound > 0 then
        local ok, name = free()
        if not ok then
            AT.Note(a.east, a.south, entries(found, foundHow, nFound, p.cont, a.wx, a.wy), "none: " .. tostring(name) .. " is over the minimap")
            nFound = 0
        end
    end
    light(nFound)
    if nFound == 0 then hideTip(); shown.version = nil return 0 end
    -- The words again only when they'd be others: other steps, a new count, Ctrl, the game's tooltip come or
    -- gone or about another mark, onto a patrol's line or a spot, or the area turned the arrow's colour.
    local here = ns.minimapPin.hereColor
    local told = up and ns.markTip.ToldStep(GameTooltip) or nil
    local same = shown.version == AT.version and shown.list == list and shown.more == more and shown.up == up and shown.here == here and shown.told == told
    for i = 1, nFound do
        if shown[i] ~= foundHow[i] then shown[i], same = foundHow[i], false end
    end
    if not same then
        shown.version, shown.list, shown.more, shown.up, shown.here, shown.told = AT.version, list, more, up, here, told
        say(p.cont, a.wx, a.wy, a.east, a.south, more, up, told)
    end
    return nFound
end

-- The mouse left the minimap: no tooltip, and the areas as they were.
function AT.Leave()
    if driver then driver:Hide() end
    nFound = 0
    at.x, shown.version = nil, nil
    hideTip()
    if AT.nLit > 0 then light(0) end
end

function AT.On()
    local P = ns.minimapPin
    return P ~= nil and not P.hidden and P.AreasOn() and ns.nav ~= nil
end

local wait = 0
local function follow(_, elapsed)
    local P = ns.minimapPin
    if not (AT.Over() and AT.On() and P.lastP) then AT.Leave() return end
    wait = wait - (elapsed or 0)
    if wait > 0 then return end
    wait = AT.EVERY
    local x, y = cursor()
    if not x then AT.Leave() return end
    local scale, c, s = P.View()
    AT.Look(x, y, P.lastP, Minimap:GetWidth() / 2, scale, c, s, AT.Free)
end
follow = ns.perf.Wrap("area tip", follow)

-- Is the mouse over the minimap? Then the driver follows it; otherwise nothing runs but this question.
function AT.Wake()
    if driver and driver:IsShown() then return end
    if not (AT.Over() and AT.On() and ns.minimapPin.lastP) then return end
    if not driver then
        driver = CreateFrame("Frame")
        driver:Hide()
        ns.perf.SetOnUpdate(driver, function(self, e)
            if not pcall(follow, self, e) then AT.Leave() end
        end)
    end
    wait = 0
    driver:Show()
end
ns.perf.Every(AT.WAIT, "area tip (is the mouse there?)", AT.Wake)

-------------------------------------------------------------------------------
-- The world map
-------------------------------------------------------------------------------

local mapFound, mapHow = {}, {}
-- The drawn steps under a place of the world map, the arrow's first; the one pointed at is always one of them.
-- drawn: { goal, ... }; -> { steps }, { how each }, n
function AT.OnMap(list, drawn, goal, cont, wx, wy, near)
    local n = 0
    for _, e in ipairs(list) do
        local on = false
        for _, g in ipairs(e.members or { e.goal }) do
            for _, d in ipairs(drawn) do on = on or d == g or d.key == g.key end
        end
        if on then
            local mine, h = false, nil
            for _, g in ipairs(e.members or { e.goal }) do
                mine = mine or g == goal or g.key == goal.key
                h = h or (cont and g.area and howAt(g, cont, wx, wy, near)) or nil
            end
            if h or mine then
                n = n + 1
                mapFound[n], mapHow[n] = e, h or "area"
            end
        end
    end
    return mapFound, mapHow, n
end

-- Where the cursor is on the world map: continent, x, y in yards (nil: not known), and yards a pixel.
local function mapPlace()
    if not (WorldMapFrame and WorldMapFrame.GetNormalizedCursorPosition) then return nil end
    local map = WorldMapFrame:GetMapID()
    local ok, x, y = pcall(WorldMapFrame.GetNormalizedCursorPosition, WorldMapFrame)
    if not (ok and map and x) then return nil end
    return ns.nav:ToWorld(map, x, y)
end

-- What's under the cursor over a mark of an area on the world map. region: { goal }
function AT.MapUnder(region)
    local cont, wx, wy = mapPlace()
    local M = ns.mapOverlay
    return AT.OnMap(AT.Now(), M and M.drawnAreas or {}, region.goal, cont, wx, wy, 10)
end

-- Several areas lie over each other there: each one's words. -> the first of them (nil, nothing added: only one)
function AT.FillMap(tt, region, footer)
    if region.goal.nearby then return nil end
    local f, how, n = AT.MapUnder(region)
    if n < 2 then return nil end
    local list = {}
    for i = 1, n do
        local e = f[i]
        list[i] = { goal = e.goal, members = e.members, role = e.role, n = e.n, why = e.why, how = how[i],
            color = ns.areaColors.Of(e.goal) }
    end
    put(tt, AT.Lines(list, { more = ns.nav.MoreHeld(), footer = footer }))
    return list[1].goal
end

-------------------------------------------------------------------------------
-- Diagnostics
-------------------------------------------------------------------------------

function AT.DiagLines()
    local out = { string.format("areas pointed at on the minimap: %s; %d step(s) with an area; shapes worked out %d time(s)",
        AT.On() and "on" or "off", #AT.Now(), ns.areaShapes.builds) }
    local C = ns.areaColors
    for _, e in ipairs(AT.Now()) do
        out[#out + 1] = string.format("  %s: %s, row %s, colour %s, %d spots", tostring(e.goal.key), e.role, tostring(e.n or "-"),
            tostring(C.Hex(e.goal) or "-"), #(e.goal.points or {}))
        if #out > 14 then out[#out + 1] = "  ..." break end
    end
    if #AT.log == 0 then out[#out + 1] = "  nothing pointed at this session" end
    for _, l in ipairs(AT.log) do
        out[#out + 1] = string.format("  %s at %.0f yd east, %.0f yd south: %s; tooltip: %s%s", l.t, l.east or 0, l.south or 0,
            l.what ~= "" and l.what or "nothing Flow would add", l.owner, l.n > 1 and string.format(" (%d times)", l.n) or "")
    end
    return out
end
