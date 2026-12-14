-- Tests: a collect step names who drops it, and the arrow, minimap dot and world map share one spot
-- (0.35.984). Pure: nothing here depends on the character playing.
local _, ns = ...

ns:Register("test", "quests: a collect step names the mob that drops it", function(t)
    local Q = ns.quests
    local rok = { { name = "Rok'Alim the Pounder", rank = 1, spots = 2, rate = 100 } }
    t:eq(Q.DropperText("Fragments of Rok'Alim", 0, 1, rok), "Kill Rok'Alim the Pounder (elite) for Fragments of Rok'Alim 0/1",
        "one elite: its name, the rank, then the item and count")
    t:eq(Q.DropperText("Wolf Fang", 3, 8, { { name = "Gray Wolf", rank = 0, spots = 40 } }), "Kill Gray Wolf for Wolf Fang 3/8",
        "a normal mob: no rank word")
    t:eq(Q.DropperText("Hide", nil, nil, { { name = "Boar" } }), "Kill Boar for Hide", "no count known: none shown")
    local three = { { name = "A", rate = 10 }, { name = "B", rate = 60 }, { name = "C", rate = 30, rank = 4 } }
    t:eq(Q.DropperText("Gem", 0, 2, three), "Kill B, C (rare) or others for Gem 0/2", "several: the two that drop it most, then 'or others'")
    t:eq(Q.DropperText("Gem", 0, 2, { three[1], three[2] }), "Kill B or A for Gem 0/2", "two: both, best first")
    t:eq(Q.DropperText("Gem", 0, 2, {}), nil, "no mob: the quest's own words stay")
    t:eq(Q.DropperText(nil, 0, 2, rok), nil, "no item name: the quest's own words stay")
    t:eq(Q.RankWord(2), "rare elite", "rank 2"); t:eq(Q.RankWord(3), "boss", "rank 3"); t:eq(Q.RankWord(0), nil, "rank 0")
end)

ns:Register("test", "quests: a single named mob says it moves between a few places", function(t)
    local Q = ns.quests
    t:eq(Q.SpawnCount({ [400] = { { 1, 2 }, { 3, 4 } }, [17] = { { 5, 6 } } }), 3, "spawns counted across zones")
    t:eq(Q.SpawnCount(nil), 0, "no spawns: none")
    t:eq(Q.Roams({ { name = "Rok'Alim the Pounder", rank = 1, spots = 2 } }), 2, "one elite at two places")
    t:eq(Q.Roams({ { name = "Gray Wolf", rank = 0, spots = 2 } }), nil, "a normal mob isn't one named mob")
    t:eq(Q.Roams({ { name = "X", rank = 1, spots = 1 } }), nil, "one place: nowhere to move on to")
    t:eq(Q.Roams({ { name = "X", rank = 1, spots = 40 } }), nil, "forty places: a kind of mob, not one")
    t:eq(Q.Roams({ { name = "X", rank = 1, spots = 2 }, { name = "Y", rank = 1, spots = 2 } }), nil, "two mobs: not one")
    t:ok((Q.RoamLine("Rok'Alim the Pounder", 2) or ""):find("one of 2 places it's seen", 1, true) ~= nil, "the tooltip says one of 2 places")
end)

ns:Register("test", "nav: the arrow's next group is one spot, with 'not here' for a named mob", function(t)
    local H = ns.areaHop
    local a = { map = 1441, x = 0.171, y = 0.381, wx = 0, wy = 0, cont = 1 }
    local b = { map = 1441, x = 0.20, y = 0.40, wx = 480, wy = 0, cont = 1 }
    local groups = H.Groups({ { key = "1151:1", title = "Rok", points = { a, b } } }, 1)
    t:eq(#groups, 2, "two spots 480 yd apart: two groups")
    local far
    for _, g in ipairs(groups) do if g.x > 100 then far = g end end
    t:ok(far and H.SpotOf(far, 0, 0) == b, "the next group's spot is the step's own point (with its map and x, y)")
    t:eq(H.SpotOf({ spots = {} }, 0, 0), nil, "an empty group: no spot")
    t:eq(H.Text("go", nil, 480, nil, 2), "Not here: the next place it's seen, 480 yd", "a named mob: not here, the next place")
    t:eq(H.Text("go", nil, 80), "Next group: 80 yd", "any other step: as before")
    t:eq(H.Text("go", "Other", 80, nil, 2), "Next group: 80 yd (Other)", "another step's group: as before")
end)

ns:Register("test", "nav: the minimap dot and the world map go where the arrow goes", function(t)
    local N, H = ns.nav, ns.areaHop
    local goal = { key = "test:lead", area = true }
    local a, b = { wx = 0, wy = 0, cont = 1 }, { wx = 480, wy = 0, cont = 1 }
    local choice = { goal = goal, point = a }
    local was = H.cur
    H.cur = nil
    t:eq(N.LeadSpot(choice), a, "no hop: the route's spot")
    H.cur = { state = "go", key = "test:lead", point = b }
    local ok, err = pcall(function()
        t:eq(N.LeadSpot(choice), b, "the arrow went on: the spot it goes to")
        t:eq(N.LeadSpot({ goal = { key = "other" }, point = a }), a, "another step: its own spot")
        local held = { key = N.dotHeld.key, point = N.dotHeld.point }
        t:eq(N.DotPoint(choice, false), b, "the minimap dot: the arrow's spot, not the route's")
        N.dotHeld.key, N.dotHeld.point = held.key, held.point
        local rows = H.SpotRows({ a, b }, 0, 0, b, a, b, function(pt) return pt == a end)
        t:ok(rows[1]:find("been there", 1, true) ~= nil, "a spot you've been at says so")
        t:ok(rows[2]:find("arrow, map", 1, true) ~= nil, "the spot the arrow and map use is marked")
        t:ok(rows[#rows]:find("differ", 1, true) ~= nil, "an arrow and dot apart are said")
    end)
    H.cur = was
    t:ok(ok, "no error: " .. tostring(err))
end)
