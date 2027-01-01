-- Self-tests for the minimap frame's groove markers (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested (values passed in: the player's own minimap is never re-skinned),
-- and anything touched is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "minimap frame: groove markers sit on the groove, toward the spot", function(t)
    local M = ns.minimapFrame
    local r = (140 + M.OUTSET) / 2 * M.TRACK
    local x, y = M.GroovePoint(50, 0, 140)
    t:ok(math.abs(x - r) < 0.001 and math.abs(y) < 0.001, "a spot due east: the marker on the groove, east")
    x, y = M.GroovePoint(0, -900, 140)
    t:ok(math.abs(x) < 0.001 and math.abs(y + r) < 0.001, "far south, past the minimap: still on the groove, south")
    x, y = M.GroovePoint(3, 4, 140)
    t:ok(math.abs(x - 0.6 * r) < 0.001 and math.abs(y - 0.8 * r) < 0.001, "a slant: the same way, at the groove's radius")
    t:eq(M.GroovePoint(0, 0, 140), nil, "right under you: no marker")
    t:eq(M.GroovePoint(nil, 1, 140), nil, "no spot: no marker")
    t:ok(r < (140 + M.OUTSET) / 2 * M.LETTER_SHARE, "the groove is inside the letter band")
end)

ns:Register("test", "minimap frame: on a square frame the markers follow the square's groove", function(t)
    local M = ns.minimapFrame
    local r = (140 + M.OUTSET) / 2 * M.TRACK
    local x, y = M.GroovePoint(50, 0, 140, true)
    t:near(x, r, 0.001, "due east: the same place as on the round frame"); t:near(y, 0, 0.001, "and level")
    x, y = M.GroovePoint(300, 300, 140, true)
    t:near(x, r, 0.001, "toward a corner: in the corner's groove"); t:near(y, r, 0.001, "not inside the map")
    x, y = M.GroovePoint(-10, 40, 140, true)
    t:near(y, r, 0.001, "mostly north: on the top side"); t:near(x, -r / 4, 0.001, "at the same slant")
    local rx, ry = M.GroovePoint(300, 300, 140, false)
    t:ok(rx < r and ry < r, "(the round frame keeps the circle)")
    t:eq(M.GroovePoint(0, 0, 140, true), nil, "right under you: no marker")
end)

ns:Register("test", "minimap frame: every marker is off until ticked, and never without the frame", function(t)
    local M = ns.minimapFrame
    for _, kind in ipairs(M.KINDS) do
        t:ok(not M.KindOn(kind, {}), kind .. ": off for a player who never chose")
        t:ok(not M.KindOn(kind, nil), kind .. ": off with nothing saved")
        t:ok(not M.KindOn(kind, { [M.TICK[kind]] = false }), kind .. ": off when unticked")
        t:ok(M.KindOn(kind, { [M.TICK[kind]] = true }), kind .. ": on when ticked")
        t:ok(not M.Shows(false, kind, { [M.TICK[kind]] = true }), kind .. ": ticked but the frame is off: no marker")
        t:ok(M.Shows(true, kind, { [M.TICK[kind]] = true }), kind .. ": frame on and ticked: a marker")
        t:ok(not M.Shows(true, kind, {}), kind .. ": frame on, not ticked: none")
        t:ok(type(M.Colour(kind)) == "table" and M.Colour(kind)[1] ~= nil, kind .. ": its colour is the theme's")
    end
    t:ok(not M.KindOn("corpse", { markCorpse = true }), "an unknown kind: off")
    t:eq(M.Style(nil), "dots", "nothing saved: dots")
    t:eq(M.Style({ minimapMarkers = "arrows" }), "arrows", "small arrows when chosen")
    t:eq(M.Style({ minimapMarkers = "nonsense" }), "dots", "anything else: dots")
end)

ns:Register("test", "minimap frame: a kind that's off keeps the pin and its rim arrow", function(t)
    local M = ns.minimapFrame
    for _, kind in ipairs(M.KINDS) do
        local off, on = M.KindOn(kind, {}), M.KindOn(kind, { [M.TICK[kind]] = true })
        -- off: the pin, whatever else is so (frame on or off, in view or past the edge, pin on or off)
        for _, frameOn in ipairs({ true, false }) do
            for _, edge in ipairs({ true, false }) do
                for _, pinOn in ipairs({ true, false }) do
                    t:eq(M.Placement(frameOn, off, edge, pinOn), "pin", kind .. " off: the pin's own rules, as before")
                end
            end
        end
        t:eq(M.Placement(true, on, true, true), "groove", kind .. " on, past the edge: the groove marker, not the rim arrow too")
        t:eq(M.Placement(true, on, false, true), "pin", kind .. " on, in view: the pin marks the place")
        t:eq(M.Placement(true, on, false, false), "groove", kind .. " on, pin off: the groove marker")
        t:eq(M.Placement(false, on, true, true), "pin", kind .. " on, frame off: the pin as before")
    end
end)

ns:Register("test", "minimap frame: one marker per target, drawn again only when it changed", function(t)
    local M = ns.minimapFrame
    t:ok(M.SameSpot(100, 100, 110, 105), "a member a few yards from the step's spot: the step's marker is theirs")
    t:ok(not M.SameSpot(100, 100, 400, 100), "a member elsewhere: their own marker")
    t:ok(M.SameSpot(0, 0, 0, M.SAME_YARDS), "right at the limit: the same")
    t:ok(not M.SameSpot(0, 0, nil, nil), "the step has no marker: nothing to share")
    t:ok(not M.SameSpot(nil, nil, 5, 5), "no spot: not the same")
    local c = { 1, 0.5, 0 }
    local at = { x = 10, y = 20, style = "dots", r = 1, g = 0.5, b = 0 }
    t:ok(not M.DotChanged(at, 10, 20, "dots", c), "same place, look and colour: left alone")
    t:ok(not M.DotChanged(at, 10 + M.MOVE / 2, 20, "dots", c), "moved less than you'd see: left alone")
    t:ok(M.DotChanged(at, 12, 20, "dots", c), "moved: drawn again")
    t:ok(M.DotChanged(at, 10, 20, "arrows", c), "the look changed: drawn again")
    t:ok(M.DotChanged(at, 10, 20, "dots", { 0, 1, 0 }), "the colour changed: drawn again")
    t:ok(M.DotChanged({}, 10, 20, "dots", c), "never drawn: drawn")
    t:ok(M.DotChanged(nil, 10, 20, "dots", c), "nothing kept: drawn")
end)

ns:Register("test", "minimap frame: small arrows point out toward the target", function(t)
    local M = ns.minimapFrame
    t:ok(math.abs(M.ArrowTurn(0, 10)) < 0.001, "north: no turn (the art points up)")
    t:ok(math.abs(M.ArrowTurn(10, 0) + math.pi / 2) < 0.001, "east: a quarter turn clockwise")
    t:ok(math.abs(M.ArrowTurn(-10, 0) - math.pi / 2) < 0.001, "west: a quarter turn the other way")
end)

ns:Register("test", "minimap frame: party marker picks the leader, else the nearest", function(t)
    local M = ns.minimapFrame
    local units = { { unit = "party1", yards = 300 }, { unit = "party2", leader = true, yards = 900 }, { unit = "party3", yards = 50 } }
    t:eq(M.PartyPick(units, false), "party2", "you follow: the leader, however far")
    t:eq(M.PartyPick(units, true), "party3", "you lead: the nearest member")
    t:eq(M.PartyPick({ { unit = "party1", yards = 40 }, { unit = "party2", yards = 20 } }, false), "party2",
        "leader not on your map: the nearest")
    t:eq(M.PartyPick({}, false), nil, "nobody on your map: no marker")
    t:eq(M.PartyPick(nil, false), nil, "no list: no marker")
    t:ok(ns.follow and type(ns.follow.LiveFrom) == "function", "a member's place comes from Follow's own reader")
    t:eq(ns.follow.LiveFrom(nil), nil, "no unit: no place")
end)

ns:Register("test", "minimap frame: the prepared dungeon's entrance is asked for once and kept", function(t)
    local M = ns.minimapFrame
    t:ok(not M.EntranceDue({}, nil, 1, 100), "no dungeon prepared: nothing asked")
    t:ok(M.EntranceDue({}, 209, 1, 100), "a dungeon just prepared: asked")
    t:ok(M.EntranceDue(nil, 209, 1, 100), "nothing kept: asked")
    local kept = { key = 209, stamp = 1, at = 100, found = true }
    t:ok(not M.EntranceDue(kept, 209, 1, 100.2), "the next tick: kept")
    t:ok(not M.EntranceDue(kept, 209, 1, 9000), "hours later, same zone and level: still kept")
    t:ok(M.EntranceDue(kept, 491, 1, 101), "another dungeon prepared: asked again")
    t:ok(M.EntranceDue(kept, 209, 2, 101), "a new zone or a level gained: asked again")
    local waiting = { key = 209, stamp = 1, at = 100, found = false }
    t:ok(not M.EntranceDue(waiting, 209, 1, 100 + M.DUNGEON_RETRY - 1), "not known yet: not asked every tick")
    t:ok(M.EntranceDue(waiting, 209, 1, 100 + M.DUNGEON_RETRY), "not known yet: asked again after a while")
    t:eq(ns.dungeons.MarkerPick, nil, "no marker for a dungeon nobody prepared")
    t:eq(ns.dungeonWindow and ns.dungeonWindow.picked, nil, "browsing Flow Dungeon Quests aims nothing")
    t:eq(ns.dungeons:EntranceFor(nil, nil), nil, "no dungeon: no entrance")
end)

ns:Register("test", "click: the minimap frame's marker ticks and /flow nav markers", function(t)
    local M, nav = ns.minimapFrame, ns.db.nav
    local saved = { style = nav.minimapMarkers }
    for _, kind in ipairs(M.KINDS) do saved[kind] = nav[M.TICK[kind]] end
    local changed = 0
    -- (Flow's own redraw stood in for: the player's minimap is left alone.)
    local ok, err = pcall(with, M, "MarkersChanged", function() changed = changed + 1 end, function()
        local function tick(label)
            for _, d in ipairs(ns.settings.extraChecks) do if d.label == label then return d end end
        end
        for _, kind in ipairs(M.KINDS) do
            local def = tick(M.LABELS[kind])
            t:ok(def and def.get and def.set, "the tick is in Flow Settings: " .. tostring(M.LABELS[kind]))
            if def and def.get and def.set then
                t:ok(def.label:find("not checked in game yet", 1, true) ~= nil, kind .. ": says it hasn't been checked in game")
                t:ok(def.tip:find("Minimap frame", 1, true) ~= nil, kind .. ": says it needs the minimap frame")
                t:ok(ns.settings.PlaceOf(def, "subject") == "travel.map" and ns.settings.PlaceOf(def, "use") == "route",
                    kind .. ": filed under finding your way, and the map")
                local before = changed
                t:ok(pcall(def.set, true) and def.get() == true and nav[M.TICK[kind]] == true, kind .. ": a click ticks it")
                t:ok(pcall(def.set, false) and def.get() == false, kind .. ": a click unticks it")
                t:eq(changed, before + 2, kind .. ": and the markers are drawn again each time")
            end
        end
        local style = tick(M.STYLE_LABEL)
        t:ok(style and style.get and style.set, "the dots-or-arrows tick is in Flow Settings")
        if style and style.get and style.set then
            t:ok(pcall(style.set, true) and style.get() == true and M.Style(nav) == "arrows", "a click: small arrows")
            t:ok(pcall(style.set, false) and style.get() == false and M.Style(nav) == "dots", "a click back: dots")
        end
        with(ns, "Print", function() end, function()
            t:ok(pcall(ns.commands.nav, "markers arrows") and M.Style(nav) == "arrows", "/flow nav markers arrows")
            t:ok(pcall(ns.commands.nav, "markers dots") and M.Style(nav) == "dots", "/flow nav markers dots")
            t:ok(pcall(ns.commands.nav, "markers") and M.Style(nav) == "dots", "/flow nav markers alone only says which")
        end)
    end)
    nav.minimapMarkers = saved.style
    for _, kind in ipairs(M.KINDS) do nav[M.TICK[kind]] = saved[kind] end
    t:ok(ok, "the clicks ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: the thin ring and the minimap menu: both off until ticked", function(t)
    local M, nav = ns.minimapFrame, ns.db.nav
    local saved = { style = nav.minimapFrameStyle, menu = nav.minimapMenu, frame = nav.minimapFrame }
    for _, kind in ipairs(M.KINDS) do saved[kind] = nav[M.TICK[kind]] end
    t:eq(M.FrameStyle({}), "full", "the full frame unless chosen")
    t:eq(M.FrameStyle({ minimapFrameStyle = "ring" }), "ring", "the ring when chosen")
    local gx, gy = M.GroovePoint(10, 0, 140, false, "ring")
    t:ok(math.abs(gx - (140 + M.RING_OUTSET) / 2 * M.RING_SHARE) < 0.01 and gy == 0, "a marker on the ring's line")
    local rows = M.MenuRows({})
    t:ok(rows[1].title and #rows == #M.KINDS + 6, "its name, a heading and the markers, a heading, the frame and its two styles")

    local function tick(label)
        for _, d in ipairs(ns.settings.extraChecks) do if d.label == label then return d end end
    end
    -- (Flow's own redraws stood in for: the player's minimap is left alone.)
    local ok, err = pcall(with, M, "Refresh", function() end, function()
        with(M, "MarkersChanged", function() end, function()
            local ring, menu = tick(M.RING_LABEL), tick(M.MENU_LABEL)
            t:ok(ring and menu, "both ticks are in Flow Settings")
            if not (ring and menu) then return end
            nav.minimapFrameStyle, nav.minimapMenu = nil, nil
            t:ok(ring.get() == false and menu.get() == false, "off as they come")
            t:ok(pcall(ring.set, true) and M.FrameStyle(nav) == "ring", "a click: thin ring")
            t:ok(pcall(ring.set, false) and M.FrameStyle(nav) == "full", "a click back: full")
            t:ok(pcall(menu.set, true) and menu.get() == true, "a click: the menu is on")
            t:ok(pcall(menu.set, false) and menu.get() == false, "a click back: off")
            for _, row in ipairs(M.MenuRows(nav)) do
                if row.func then t:ok(pcall(row.func), "the menu row: " .. row.text) end
                if row.text == "Thin ring" then t:ok(M.FrameStyle(nav) == "ring", "Thin ring picks the ring") end
            end
            with(ns, "Print", function() end, function()
                t:ok(pcall(ns.commands.nav, "frame full") and M.FrameStyle(nav) == "full", "/flow nav frame full")
                t:ok(pcall(ns.commands.nav, "frame ring") and M.FrameStyle(nav) == "ring", "/flow nav frame ring")
            end)
        end)
    end)
    nav.minimapFrameStyle, nav.minimapMenu, nav.minimapFrame = saved.style, saved.menu, saved.frame
    for _, kind in ipairs(M.KINDS) do nav[M.TICK[kind]] = saved[kind] end
    t:ok(ok, "the clicks ran" .. (ok and "" or (": " .. tostring(err))))
end)

-- (26.52.28) The menu hangs on no hook: on Forever every click on the game's minimap is a ping, the right button's too.
ns:Register("test", "click: Shift+right-click the minimap opens Flow's menu; without Shift, or unticked, every click is the game's", function(t)
    local M, nav = ns.minimapFrame, ns.db.nav
    local was = nav.minimapMenu
    local held, opened = false, 0
    local ok, err = pcall(function()
        with(M, "ShiftHeld", function() return held end, function()
        with(ns.menu, "Open", function(_, rows) opened = opened + 1; t:ok(rows and rows[1].title, "with Flow's rows") end, function()
            M.SetMenu(false)
            held = true
            t:eq(M.CatchClicks(), false, "unticked: Shift puts nothing over the map")
            M.SetMenu(true)
            local c = M.Catcher()
            t:ok(c and c:IsShown(), "ticked, Shift held: Flow's clear frame takes the click, so the game doesn't ping")
            t:ok(c and not c:GetScript("OnEnter"), "it takes clicks only")
            t:ok(pcall(c:GetScript("OnMouseUp"), c, "LeftButton") and opened == 0, "Shift+left-click: no menu")
            t:ok(pcall(c:GetScript("OnMouseUp"), c, "RightButton") and opened == 1, "Shift+right-click: the menu")
            held = false
            t:ok(pcall(c:GetScript("OnMouseUp"), c, "RightButton") and opened == 1 and not c:IsShown(), "Shift already up: no menu, and it goes")
            t:eq(M.CatchClicks(), false, "Shift up: the map's clicks are the game's")
            held = true
            M.CatchClicks()
            M.SetMenu(false)
            t:ok(not c:IsShown(), "unticked with Shift held: it goes at once")
        end)
        end)
    end)
    nav.minimapMenu = was
    M.CatchClicks()
    t:ok(ok, "the clicks ran" .. (ok and "" or (": " .. tostring(err))))
end)
