-- Self-tests for Flow Top Bar's right end (26.53.208): the clock in the corner, the zone beside it, the world map on a
-- click on the zone, and tooltips that don't say their title twice. The secure button is only looked at, never clicked:
-- its scripts are called as the game would, and Flow's own "is the map up?" is stood in for.

local _, ns = ...

local with, sandbox = ns.tests.With, ns.tests.BarSandbox

-- The items on the right, left to right, as the bar lays them out. width: the bar's (nil: as wide as they need).
local function rightToLeft(ids, sides, width)
    local IB = ns.infoBar
    local specs, tiles = {}, IB.Tiles(ids, {}, sides)
    for i, tile in ipairs(tiles) do specs[i] = { w = 50, side = tile.side, edge = tile.edge } end
    local spots, seps = IB.Layout(specs, width, 10)
    local shown = {}
    for i, tile in ipairs(tiles) do if spots[i] then shown[#shown + 1] = { id = tile.id, x = spots[i] } end end
    table.sort(shown, function(a, b) return a.x < b.x end)
    local out = {}
    for i, s in ipairs(shown) do out[i] = s.id end
    return table.concat(out, " "), seps, spots
end

ns:Register("test", "info bar: the clock in the right corner, the zone beside it, then the coordinates, then the rest as chosen", function(t)
    local IB = ns.infoBar
    local right = { hearth = "right", addons = "right", gold = "left" }
    t:eq(rightToLeft({ "gold", "clock", "hearth", "location", "fps", "coords", "addons" }, right), "gold hearth fps addons coords location clock",
        "whatever the order they were ticked in")
    t:eq(rightToLeft({ "gold", "clock", "fps" }, nil), "gold fps clock", "no zone: the clock in the corner")
    t:eq(rightToLeft({ "location", "fps", "gold" }, nil), "gold fps location", "no clock: the zone in it")
    t:eq(rightToLeft({ "gold", "location", "coords", "xp", "clock" }, { location = "left" }), "gold location coords xp clock",
        "the zone put on the left: it stays where it was there, the coordinates with it")
    t:eq(rightToLeft({ "clock", "gold", "location" }, { clock = "left" }), "clock gold location", "the clock put on the left: in its place there")
    t:eq(IB.Side("location", nil), "right", "the zone stands on the right at first")
    t:eq(IB.Side("coords", nil), "right", "and so do the coordinates")
    t:eq(IB.Side("coords", { location = "right", coords = "left" }), "left", "unless you put them elsewhere")
    -- Any item another file registers can be drawn there: the layout knows no names.
    local spots = IB.Layout({ { w = 10, side = "right", edge = 5 }, { w = 10, side = "right" }, { w = 10, side = "right", edge = 1 } }, 200, 5)
    t:ok(spots[2] < spots[3] and spots[3] < spots[1], "by the pull alone")
end)

ns:Register("test", "info bar: a narrow bar drops the left items first, then the right ones, the clock never", function(t)
    local ids, sides = { "gold", "bags", "clock", "fps", "location", "latency" }, nil   -- (each 50 wide, 20 between: 70 an item)
    t:eq(rightToLeft(ids, sides, 420), "gold bags fps latency location clock", "room for all")
    t:eq(rightToLeft(ids, sides, 419), "gold fps latency location clock", "a little less: the last one on the left goes")
    t:eq(rightToLeft(ids, sides, 280), "fps latency location clock", "no room on the left")
    t:eq(rightToLeft(ids, sides, 210), "fps location clock", "then the last chosen on the right")
    t:eq(rightToLeft(ids, sides, 140), "location clock", "then the other")
    local text, seps, spots = rightToLeft(ids, sides, 139)
    t:eq(text, "clock", "the clock is the last to stay")
    t:eq(#seps, 0, "with no line beside it")
    t:eq(spots[3], 139 - 10 - 50, "still in the corner")
    t:eq(rightToLeft(ids, sides, 40), "clock", "even in a bar narrower than itself")
    t:eq(rightToLeft({ "gold", "clock", "fps" }, { clock = "left" }, 70), "clock", "on the left it stays too")
end)

ns:Register("test", "info bar: a tooltip's title isn't said again under it", function(t)
    local IB = ns.infoBar
    local v = { zone = "Arathi Highlands", sub = "Hammerfall", x = 0.732, y = 0.326 }
    local tip = IB.ItemTip("location", v, {})
    t:eq(tip[1], "Arathi Highlands", "the zone is the title")
    t:eq(tip[2], "Hammerfall", "the place in it under that")
    t:eq(tip[3], "Coordinates: 73.2, 32.6", "then the coordinates")
    t:eq(#tip, 4, "and what a click does")
    t:eq(IB.ItemTip("location", { zone = "Arathi Highlands", sub = "Arathi Highlands" }, {})[2], "Coordinates: not available here", "no place of its own: none said")
    tip = IB.ItemTip("location", nil, {})
    t:ok(tip[1] == "Location" and tip[2] == "Not available", "the game won't say where you are: said once")
    t:eq(IB.Detail("location", v), "Location: Arathi Highlands, Hammerfall", "where the line stands alone it still says what it is")
    t:eq(IB.ItemTip("gold", 30000, {})[2], ns.Money(30000), "the gold")
    t:eq(IB.ItemTip("hearth", 0, {})[2], "Ready", "the hearthstone")
    t:eq(IB.ItemTip("guild", { online = 3, total = 9 }, {})[2], "3 of 9 online", "the guild, by its short name")
    t:eq(IB.NotTwice("Golden: 1", "Gold"), "Golden: 1", "another word that starts the same is left")
    t:eq(IB.NotTwice("Local time (L): 07:05", "Clock", nil, "Clock"), "Local time (L): 07:05", "a line with words of its own too")
    for _, it in ipairs(IB.Items()) do
        for _, val in ipairs({ "x", 5 }) do
            local lines = IB.ItemTip(it.id, val, {})
            t:ok(not (lines[2] and lines[1] and lines[2]:find(lines[1] .. ":", 1, true) == 1), it.id .. ": " .. tostring(lines[2]))
        end
    end
end)

ns:Register("test", "info bar: what a click on the zone does is said, in a fight and with the minimap in the bar too", function(t)
    local IB, O = ns.infoBar, ns.mapOpen
    t:eq(IB.ZoneTip(false, false, "M"), "Click: the world map, again to close it. Right-click: this item's options", "as it is")
    t:eq(IB.ZoneTip(true, false, "M"), "Click: the minimap. Ctrl + click: the world map, again to close it. Right-click: this item's options", "the minimap in the bar")
    t:ok(IB.ZoneTip(false, true, "M"):find("in a fight: press M", 1, true), "in a fight: your key")
    t:ok(IB.ZoneTip(false, true, nil):find("not from here in a fight", 1, true), "in a fight without a key")
    t:eq(IB.MapWords(true, "M"), "press M for the world map (a click here can't open it in a fight).", "the click in a fight")
    t:ok(IB.MapWords(true, nil):find("Key Bindings", 1, true) and not IB.MapWords(false, nil):find("in a fight", 1, true), "no key: where to set one")
    t:ok(O.IsMapClick("LeftButton", false, {}) and O.IsMapClick("LeftButton", true, {}), "the left button is the map's")
    t:ok(not O.IsMapClick("RightButton", false, {}) and not O.IsMapClick("LeftButton", false, { ctrl = true }), "the right one isn't, nor a plain click where Ctrl is asked for")
    t:ok(O.IsMapClick("LeftButton", true, { ctrl = true }), "Ctrl + click is")
    t:runs("your key is read", O.MapKey)
    with(O, "toggled", { passed = 3, failed = 1, path = "MinimapCluster.ZoneTextButton" }, function()
        t:eq(O.ToggleLine(), "zone: 3 click(s) passed to MinimapCluster.ZoneTextButton, the map stayed as it was 1 time(s)", "the diagnostics' line")
    end)
end)

-- The bar up with these items, the mouse on its zone. fn(zone's button, the secure button, state, d, calls): state.open is
-- what Flow is told of the map.
local function onZone(t, metrics, fn, before)
    local IB, O = ns.infoBar, ns.mapOpen
    if InCombatLockdown() then return end   -- (a secure button can't be placed)
    sandbox(function(d, calls)
        d.infoBar, d.infoBarMetrics = true, metrics
        if before then before(d) end
        local state = { open = false }
        with(O, "MapShown", function() return state.open end, function()
            with(O, "MapKey", function() return "M" end, function()
                with(O, "Target", function() return UIParent, "test" end, function()
                    with(O, "Rect", function() return 0, 0, 2, 2 end, function()
                        with(O, "toggled", nil, function()
                            t:runs("the bar comes up", IB.Refresh)
                            local zone
                            for _, b in ipairs(IB.Buttons()) do if b.id == "location" and b:IsShown() then zone = b end end
                            t:ok(zone ~= nil, "the zone is on it")
                            if zone then
                                t:runs("the mouse comes onto it", zone:GetScript("OnEnter"), zone)
                                local ok, err = pcall(fn, zone, O._Overlay(), state, d, calls)
                                pcall(zone:GetScript("OnLeave"), zone)
                                O.Disarm()
                                if not ok then error(err, 0) end
                            end
                        end)
                    end)
                end)
            end)
        end)
    end)
end
local function click(t, over, button, after)
    t:runs(button .. ": before it", over:GetScript("PreClick"), over, button, false)
    if after then after() end
    t:runs(button .. ": after it", over:GetScript("PostClick"), over, button, false)
end

ns:Register("test", "click: the zone on Flow Top Bar: the game's own button opens the world map, and closes it", function(t)
    local IB, O = ns.infoBar, ns.mapOpen
    onZone(t, "gold location clock", function(zone, over, state, _, calls)
        t:ok(O.ArmedOn(zone), "a secure button lies over it")
        t:eq(over:GetAttribute("*type1"), "click", "the left button is passed on")
        t:ok(over:GetAttribute("type") == nil and over:GetAttribute("ctrl-type1") == nil, "and no other")
        t:eq(over:GetAttribute("clickbutton"), UIParent, "to the game's button")
        t:eq(over:GetAttribute("useOnKeyDown"), false, "on the release")
        click(t, over, "LeftButton", function() state.open = true end)
        t:ok(O.ArmedOn(zone), "the map is open: the next click is ready")
        t:runs("the bar ticks meanwhile", IB.AfterLayout)
        t:ok(O.ArmedOn(zone), "and stays so")
        click(t, over, "LeftButton", function() state.open = false end)
        t:eq(#calls.said, 0, "opened and closed: nothing to say")
        t:ok(O.toggled and O.toggled.passed == 2 and O.toggled.failed == 0, "both counted")
        click(t, over, "LeftButton")
        t:ok(calls.said[1] and calls.said[1]:find("press M for the world map", 1, true), "the map didn't come up: your key for it is said")
        t:eq(O.toggled.failed, 1, "and it's in the diagnostics")
        -- The map open as the mouse comes: only this link may be armed then.
        O.Disarm()
        state.open = true
        t:eq(O.Arm(zone, "map"), false, "a step card's link isn't, with the map open")
        t:runs("the mouse on the zone", zone:GetScript("OnEnter"), zone)
        t:ok(O.ArmedOn(zone), "the zone is: its click closes the map")
        -- Off it, and the item going.
        t:runs("the mouse leaves", over:GetScript("OnLeave"), over)
        t:ok(not O.ArmedOn(zone) and not over:IsShown(), "nothing is left over the bar")
        t:runs("on it again", zone:GetScript("OnEnter"), zone)
        t:runs("the bar turned off", IB.SetShown, false)
        t:ok(not O.ArmedOn(zone), "the bar off: gone with it")
    end)
end)

ns:Register("test", "click: the zone on Flow Top Bar: a right-click its options; the plain click in a fight says your key", function(t)
    local IB, O = ns.infoBar, ns.mapOpen
    onZone(t, "location clock", function(zone, over, _, _, calls)
        local got
        with(IB, "OpenItemMenu", function(id) got = id; return true end, function() click(t, over, "RightButton") end)
        t:eq(got, "location", "the item's options")
        t:ok(not O.ArmedOn(zone), "with nothing lying over the menu")
        -- What a fight leaves: the item's own click.
        t:runs("the plain click", zone:GetScript("OnClick"), zone, "LeftButton")
        t:ok(calls.said[1] and calls.said[1]:find("press M for the world map", 1, true), "says the key")
        t:ok(not O.CanArm(true, false, {}), "(in a fight it's never armed)")
    end)
end)

ns:Register("test", "click: the zone with the minimap in the bar: a click pops the minimap, Ctrl + click opens the map", function(t)
    local IB, O = ns.infoBar, ns.mapOpen
    onZone(t, "location clock", function(zone, over, state, _, calls)
        t:ok(over:GetAttribute("*type1") == nil and over:GetAttribute("ctrl-type1") == "click", "only Ctrl + click goes to the game")
        click(t, over, "LeftButton")
        t:ok(IB.Popped(), "a click: the minimap pops out")
        t:runs("still on it", zone:GetScript("OnEnter"), zone)
        with(ns.hands, "stand", { ctrl = true }, function()
            click(t, over, "LeftButton", function() state.open = true end)
        end)
        t:ok(IB.Popped() and O.toggled and O.toggled.passed == 1 and O.toggled.failed == 0, "Ctrl + click: the map, and the minimap stays")
        t:eq(#calls.said, 0, "nothing to say")
    end, function(d) d.infoBarMinimap = "popup" end)
end)

ns:Register("test", "click: a free Flow Top Bar is dragged by its zone too, and that is no click", function(t)
    local IB, O = ns.infoBar, ns.mapOpen
    onZone(t, "location clock", function(zone, over, _, d)
        local did = {}
        with(IB, "DragBar", function(on) did[#did + 1] = on and "start" or "stop" end, function()
            t:runs("dragged", over:GetScript("OnDragStart"), over)
            t:eq(table.concat(did, " "), "start", "the bar comes along")
            t:eq(over:GetAttribute("*type1"), nil, "letting go opens no map")
            t:runs("the mouse is off the button", over:GetScript("OnLeave"), over)
            t:runs("the bar ticks", IB.AfterLayout)
            t:ok(over:IsShown() and #did == 1, "it goes on till it's let go")
            click(t, over, "LeftButton")
            t:eq(O.toggled, nil, "no click is counted")
            t:runs("let go", over:GetScript("OnDragStop"), over)
            t:eq(table.concat(did, " "), "start stop", "the bar stays there")
            t:ok(not O.ArmedOn(zone), "and the button is gone from its old place")
            d.infoBarLocked = true
            t:runs("locked: the mouse on it", zone:GetScript("OnEnter"), zone)
            t:runs("dragged", over:GetScript("OnDragStart"), over)
            t:ok(#did == 2 and over:GetAttribute("*type1") == "click", "the bar stays, a click is a click")
        end)
    end, function(d) d.infoBarDock = "free" end)
end)
