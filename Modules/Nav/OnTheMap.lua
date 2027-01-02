local _, ns = ...

-- "Map" in the Flow menu ("On the map" until 26.53.297): what Flow draws on the world map, then how much of the route it
-- draws (26.52.81).
--
-- "You have that zones, and then under it, down in there, it says next zone and its steps, and then under
-- steps, it has next step in its area, or next 3 steps ... those both need to be combined ... What do you show
-- in a continent view? What do you show in a zone view?" They are two choices, one for each kind of map:
--   * zoomed out (a continent, the world): one numbered mark a zone; how many zones  (MapOverlay.lua, zonesShown)
--   * zoomed in (a zone): the steps themselves; how many steps                       (Nav.lua, stopsShown)
-- Both stand here under a heading each, in the Flow menu and the map button's, in the same words. With the world map
-- open, the heading of the one that applies to it says so. What you chose before is kept: only the place and the
-- words are new.
local OM = {}
ns.onMap = OM

OM.TITLE = ns.menu.MAP   -- "Map"
OM.OUT, OM.IN = "Zoomed out (a continent): how many zones", "Zoomed in (a zone): how many steps"

OM.OUT_TIP = "A continent's map (or the world's) draws one numbered mark for each zone, in the order you visit them, joined by lines. This is how many zones get a mark."
OM.IN_TIP = "A zone's own map draws the steps themselves, with the path to each. This is how many. The Flow Tracker lists the same ones; the Flow Router always lists the whole route."
OM.NOW = "your map now"
OM.SAME = "Zoomed out (a continent): the same steps as zoomed in"
OM.SAME_TIP = "\"One mark a zone when zoomed out\" is off (right-click the Flow button on the map), so a continent's map draws the steps too. Turn it on to choose how many zones it marks instead."

-- Which of the two the open world map is on: "out", "in", or nil (it's closed).
function OM.ViewNow()
    local map = WorldMapFrame
    if not (map and map.IsShown and map:IsShown() and map.GetMapID) then return nil end
    local okI, id = pcall(map.GetMapID, map)
    local info = okI and id and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
    if type(info) ~= "table" then return nil end
    return ns.mapOverlay.IsOverview(info.mapType, true, Enum and Enum.UIMapType and Enum.UIMapType.Continent) and "out" or "in"
end

-- Pure: a heading's words. view: OM.ViewNow's; which: "out" | "in"; marks: zoomed out draws a mark a zone (else
-- the steps, as zoomed in: then that one choice is the open map's either way).
function OM.Heading(which, view, marks)
    local text = which == "out" and (marks and OM.OUT or OM.SAME) or OM.IN
    local now = view ~= nil and (view == which or (which == "in" and not marks))
    if which == "out" and not marks then now = false end
    return text, now
end

local function heading(which)
    local it = { disabled = true, caption = true, mapView = which }
    it.refresh = function(row)
        local marks = ns.mapOverlay.OverviewOn()
        local text, now = OM.Heading(which, OM.ViewNow(), marks)
        row.now = now
        row.text = text .. (now and ("  |r|cffffd200(" .. OM.NOW .. ")|r") or "")
        row.tip = which == "in" and OM.IN_TIP or marks and OM.OUT_TIP or OM.SAME_TIP
    end
    it.refresh(it)
    return it
end

-- What a choice of steps draws, for its tooltip. n: nil = all.
function OM.StepTip(n)
    local what = "The whole route."
    if n == 1 then what = ns.nav.NEXT_TIP
    elseif n then what = string.format("Your next %d steps, however far apart they are.", n) end
    return { "Zoomed in: " .. ns.nav:StopsShownLabel(n or 0), what, OM.IN_TIP }
end

-- The choices of steps: one a row, and all of them. (state, for the folded row: the words without the count.)
function OM.StepItems()
    local nav = ns.nav
    local items = {}
    local function add(n)
        local function on() return (not nav:AreaMode() and nav:StopsShown() == n) or (n == 1 and nav:AreaMode()) end
        local label = nav:StopsShownLabel(n or 0)
        items[#items + 1] = { radio = true, stay = true, indent = true, stepsShown = n or "all",
            text = n and label or string.format("%s (%d on the route now)", label, nav.plan and #nav.plan or 0),
            state = label, tipLines = OM.StepTip(n), checked = on(),
            refresh = function(it) it.checked = on() end,
            func = function() nav:SetStopsShown(n) end }
    end
    for _, n in ipairs(nav.STOP_CHOICES) do add(n) end
    add(nil)
    return items
end

-- How much of the route: a heading and its choices, twice.
function OM.RouteItems()
    local items = { heading("out") }
    if ns.mapOverlay.OverviewOn() then
        for _, it in ipairs(ns.mapOverlay.ZoneShownItems()) do items[#items + 1] = it end
    end
    items[#items + 1] = { rule = true }
    items[#items + 1] = heading("in")
    for _, it in ipairs(OM.StepItems()) do items[#items + 1] = it end
    return items
end

-- Pure: a menu of titled sections as one section: a line between them, and a section's title as a grey heading, unless its
-- first row is a heading itself. leave(it): a row that isn't for here.
function OM.AsOne(items, leave)
    local out, line = {}, false
    local function add(it)
        if it.rule then line = #out > 0 return end
        if line then out[#out + 1] = { rule = true } end   -- (never two lines together, nor one at an end)
        line = false
        out[#out + 1] = it
    end
    for i, sec in ipairs(ns.settings.Sections(items)) do
        local rows = {}
        for _, it in ipairs(sec.rows) do if not leave(it) then rows[#rows + 1] = it end end
        if i > 1 and #rows > 0 then
            add({ rule = true })
            if sec.title and not rows[1].caption then add({ text = sec.title.text, disabled = true, caption = true }) end
        end
        for _, it in ipairs(rows) do add(it) end
    end
    return out
end

-- (26.53.312) The menu's section: the map button's own menu (MapButton.lua), row for row. "I think we should have the show
-- flight paths setting there. I can right click on it over on the actual map ... but it doesn't show in the actual route." It
-- had two of the map's ticks (26.53.37). Left out is what this menu has elsewhere: Flow's windows (Windows), and the few of
-- the minimap's that stand in Show.
function OM.Items()
    local shown = {}
    for _, it in ipairs(ns.showMenu.Items()) do if it.same then shown[it.same] = true end end
    return OM.AsOne(ns.mapButton.SafeMenuItems(), function(it) return it.view or shown[it.same or it.text or ""] end)
end
