-------------------------------------------------------------------------------
-- Flow - Nav/ProfTarget.lua
-- Where your professions send you right now (26.52.64): one answer for everything that says it.
--
-- "When I hover over [the professions line], it'd be really nice if on the map it showed the area that the
-- little arrow is pointing to and like the place I should go to do the professions."
--
-- The profession arrow and the minimap's pointer (Nav.lua's updateProf), the Flow Router's professions line,
-- its tooltip and what the map shows while you point at it all ask PT.Now(). Each worked it out for itself
-- before, and with a profession step further off the line named the step while the pointer went to a herb.
--
-- A target: { kind, goal, point, d, spot, next, pointer }
--   kind     "node": a herb or vein near you that still raises your skill; "step": your next profession
--            step; "here": a step you do where you stand (no place to show)
--   goal     what it is (a node's: MarkTip.lua's NodeGoal); point: the one spot to go to first; d: yards
--   spot     a node's own spot (Nearby.lua); next: with a node, the profession step that comes after it
--   pointer  an arrow or the minimap's pointer goes there
-------------------------------------------------------------------------------

local _, ns = ...
local PT = {}
ns.profTarget = PT

PT.YARDS = 900        -- how far away a herb or vein may be
PT.STEP_YARDS = 300   -- with a profession step to go to, only one this near comes before it
PT.LOOK = 40          -- the nearest spots the line goes by
PT.KINDS = 3          -- kinds the line names, and the map shows
PT.MAP_SPOTS = 80     -- spots the map shows at most

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- Pure: the target, or nil (nothing to go to).
--   mode: N.ProfShow(); choice: N.profChoice ({ goal, point, d }) or nil; near: NB.NearYou's list, nearest first
-- Only "On the minimap only" goes to a herb while there's a step: the arrows follow the step.
function PT.Pick(mode, choice, near)
    if not mode or mode == "route" or mode == "off" then return nil end
    local goal = choice and choice.goal
    local first = near and near[1]
    if first and (not goal or (mode == "minimap" and first.d <= PT.STEP_YARDS)) then
        local s = first.spot
        return { kind = "node", spot = s, d = first.d, pointer = mode == "minimap", next = goal and choice or nil,
                 goal = ns.markTip and ns.markTip.NodeGoal(s) or { key = "nearby:" .. tostring(s.name), text = s.name, nearby = s },
                 point = { cont = s.cont, wx = s.wx, wy = s.wy, map = s.map } }
    end
    if not goal then return nil end
    if goal.anywhere or not choice.point then return { kind = "here", goal = goal, pointer = false } end
    return { kind = "step", goal = goal, point = choice.point, d = choice.d, pointer = true }
end

-- Pure: the kinds in a list of near spots, nearest first, each once.
function PT.Names(near)
    local names, seen = {}, {}
    for _, e in ipairs(near or {}) do
        local name = e.spot.name
        if not seen[name] then seen[name] = true; names[#names + 1] = name end
    end
    return names
end

-- Pure: what tells one target from another (nil: none), so the map is only worked out again for a new one.
function PT.Sig(T)
    if not T then return nil end
    local pt = T.point or {}
    return string.format("%s|%s|%.0f|%.0f|%d", T.kind, tostring(T.goal.key), pt.wx or 0, pt.wy or 0, #(T.goal.points or {}))
end

-- Pure: the spots of these kinds, as points. list: near spots, nearest first
function PT.Points(list, names)
    local want, out = {}, {}
    for _, name in ipairs(names or {}) do want[name] = true end
    for _, e in ipairs(list or {}) do
        local s = e.spot
        -- (spot: which herb or vein it is, for its mark's and its area's tooltip.)
        if want[s.name] then out[#out + 1] = { cont = s.cont, wx = s.wx, wy = s.wy, map = s.map, spot = s } end
    end
    return out
end

-- Pure: the tooltip's lines, { { text, colour } }.
--   T: the target or nil; o: { mode, zone (its name), otherMap (it isn't on the map shown), spots (how many the
--   map shows), names (their kinds), rank (your skill now), prof, why (lines), after (words of the step after it), click }
function PT.Lines(T, o)
    o = o or {}
    local th = ns.theme
    local out = {}
    local function add(text, c) out[#out + 1] = { text, c } end
    if not T then
        add("Your professions, on the side", th.current)
        add("Nothing to go to right now: no profession step, and no herb or ore near you that still raises your skill.")
        if o.waits then add(o.waits) end   -- (26.53.198: what's bought where the route passes: BuyWhere.lua)
        add("Right-click: menu.", th.muted)
        return out
    end
    local node = T.kind == "node"
    add(ns.craftFirst.Text(T.goal) or "Your next profession step", node and ns.nearby.COLOR[T.spot.prof] or th.profSide)
    -- Where.
    if T.kind == "here" then
        add("Do it where you stand: there's no place to go to, so the map marks none.")
    else
        add(string.format("%d yd away%s.", math.floor((T.d or 0) + 0.5), o.zone and (", in " .. o.zone) or ""))
        if o.otherMap then
            add(string.format("That's not on the map you have open: right-click the map to zoom out%s.",
                o.zone and (", then click " .. o.zone) or " and find it"), th.waypoint)
        elseif node and (o.spots or 0) > 1 then
            add(string.format("On the map: %d spots of %s. Go to the named one first.", o.spots, table.concat(o.names or {}, ", ")))
        end
    end
    -- Why.
    if node then
        local need = tonumber(T.spot.skill) or 1
        add(o.rank and string.format("%s %d (it needs %d): still raises your skill, until about %d.", T.spot.prof, o.rank, need, need + 100)
            or string.format("%s: it needs %d.", tostring(T.spot.prof), need))
        local g = T.next and T.next.goal
        if g then
            add(string.format("Your next profession step comes after it: %s%s.", tostring(ns.craftFirst.Text(g) or g.key),
                (not g.anywhere and T.next.d) and string.format(", %d yd", math.floor(T.next.d + 0.5)) or ""))
        end
    else
        if o.rank and o.prof then add(string.format("Your %s is %d now.", o.prof, o.rank)) end
        for _, l in ipairs(o.why or {}) do add(l) end
        if o.after then add("The profession step after it: " .. o.after) end
    end
    -- What it is, in a few words.
    local how = "Not a step on your route."
    if T.pointer then
        how = how .. (o.mode == "minimap" and " The minimap's pointer goes there." or " The profession arrow points there.")
    end
    add(how, th.muted)
    if o.click then add(o.click, th.muted) end
    return out
end

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------

local function near(max)
    local NB = ns.nearby
    if not (NB and NB.NearYou) then return {} end
    local ok, list = pcall(NB.NearYou, PT.YARDS, max)
    return ok and list or {}
end

-- The target now, and the near spots it was picked from. choice: the profession arrow's own (nil: N.profChoice);
-- false: there's none.
function PT.Now(choice)
    local N = ns.nav
    if choice == nil then choice = N.profChoice end
    local mode = N.ProfShow()
    if mode == "route" or mode == "off" then return nil, {} end
    -- (An arrow with a step to go to: the herbs near you change nothing.)
    local list = (choice and mode ~= "minimap") and {} or near(PT.LOOK)
    return PT.Pick(mode, choice or nil, list), list
end

-- What the map shows for a target: a plan entry of its own ({ goal, point }), or nil (no place). A node's has
-- every spot of the kinds the line names; a step's is the step, its area and all. list: the near spots to show, when
-- they aren't all your professions' (one profession's line, ProfDrawer.lua).
function PT.Stop(T, list)
    if not (T and T.point) then return nil end
    if T.kind ~= "node" then return { goal = T.goal, point = T.point } end
    list = list or near(PT.MAP_SPOTS)
    local names = {}
    for i, name in ipairs(PT.Names(list)) do if i <= PT.KINDS then names[i] = name end end
    local pts = PT.Points(list, names)
    return { point = T.point, names = names, goal = { key = T.goal.key, text = ns.craftFirst.Text(T.goal), nearby = T.spot, area = #pts > 1 or nil, points = pts } }
end

-- The name of the zone a spot is in, or nil.
function PT.Zone(pt)
    local zone = pt and pt.map and (ns.nav.ZoneOf(pt.map) or pt.map)
    local info = zone and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    return info and info.name or nil
end

-- What the tooltip says besides the target itself (PT.Lines' o). stop: PT.Stop's; otherMap: it isn't on the map shown
function PT.About(T, stop, otherMap)
    local N = ns.nav
    local o = { mode = N.ProfShow(), zone = T and PT.Zone(T.point), otherMap = otherMap }
    if not T then o.waits = ns.buyWhere.Waiting() return o end
    o.prof = T.spot and T.spot.prof or T.goal.prof
    o.rank = o.prof and ns.api.Skill(o.prof) or nil
    if o.rank == 0 then o.rank = nil end   -- (known, but the game doesn't say how far)
    if T.kind == "node" then
        o.spots, o.names = stop and #stop.goal.points or 0, stop and stop.names
    else
        o.why = ns.whyHere and ns.whyHere.For(T.goal) or nil
        local s = N.profPlan and N.profPlan[2]
        o.after = s and s.goal and s.goal.key ~= T.goal.key and (s.goal.text or s.goal.title) or nil
    end
    return o
end

-- Those lines, into the game's tooltip.
function PT.Fill(tt, T, o)
    for i, l in ipairs(PT.Lines(T, o)) do
        local c = l[2]
        if c then tt:AddLine(l[1], c[1], c[2], c[3], i > 1) else tt:AddLine(l[1], 1, 1, 1, true) end
    end
end
