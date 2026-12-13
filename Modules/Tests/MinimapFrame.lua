-- Self-tests for the minimap frame's groove markers (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "minimap frame: groove dots sit on the groove, toward the spot", function(t)
    local M = ns.minimapFrame
    local r = (140 + M.OUTSET) / 2 * M.TRACK
    local x, y = M.GroovePoint(50, 0, 140)
    t:ok(math.abs(x - r) < 0.001 and math.abs(y) < 0.001, "a spot due east: the dot on the groove, east")
    x, y = M.GroovePoint(0, -900, 140)
    t:ok(math.abs(x) < 0.001 and math.abs(y + r) < 0.001, "far south, past the minimap: still on the groove, south")
    x, y = M.GroovePoint(3, 4, 140)
    t:ok(math.abs(x - 0.6 * r) < 0.001 and math.abs(y - 0.8 * r) < 0.001, "a slant: the same way, at the groove's radius")
    t:eq(M.GroovePoint(0, 0, 140), nil, "right under you: no dot")
    t:eq(M.GroovePoint(nil, 1, 140), nil, "no spot: no dot")
    t:ok(r < (140 + M.OUTSET) / 2 * M.LETTER_SHARE, "the groove is inside the letter band")
end)

ns:Register("test", "minimap frame: no groove dot while the frame is off", function(t)
    local M = ns.minimapFrame
    local was = ns.db.nav.minimapFrame
    ns.db.nav.minimapFrame = nil
    M:Refresh()
    M:SetDot("step", 30, 30, { 1, 1, 1 })
    t:ok(not M.DotShown("step"), "frame off (the default): no dot")
    ns.db.nav.minimapFrame = was
    M:Refresh()
end)

ns:Register("test", "minimap frame: markers style, ticks and one marker per target", function(t)
    local M = ns.minimapFrame
    t:eq(M.Style(nil), "dots", "nothing saved: dots")
    t:eq(M.Style({ minimapMarkers = "arrows" }), "arrows", "small arrows when chosen")
    t:eq(M.Style({ minimapMarkers = "nonsense" }), "dots", "anything else: dots")
    t:ok(M.KindOn("step", {}) and M.KindOn("prof", {}), "step and profession on by default")
    t:ok(M.KindOn("party", {}) and M.KindOn("dungeon", {}), "party and dungeon on by default too")
    t:ok(not M.KindOn("dungeon", { markDungeon = false }), "unticked: off")
    t:ok(not M.KindOn("step", { markStep = false }), "unticked: off")
    t:ok(not M.KindOn("corpse", {}), "an unknown kind: off")
    t:eq(M.Placement(true, true, true, true), "groove", "past the edge: the groove marker, not the rim arrow too")
    t:eq(M.Placement(true, true, false, true), "pin", "in view: the pin marks the place")
    t:eq(M.Placement(true, true, false, false), "groove", "pin off: the groove marker")
    t:eq(M.Placement(false, true, true, true), "pin", "frame off: the pin as before")
    t:eq(M.Placement(true, false, true, true), "pin", "kind unticked: the pin as before")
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
end)

ns:Register("test", "minimap frame: dungeon marker keeps your pick, else the nearest for your level", function(t)
    local D = ns.dungeons
    local cat = { { key = 1, minQ = 15, maxQ = 20 }, { key = 2, minQ = 17, maxQ = 24 }, { key = 3, minQ = 40, maxQ = 45 } }
    local yards = { [1] = 2000, [2] = 800, [3] = 10 }
    local function to(k) return yards[k] end
    t:eq(D.MarkerPick(cat, 18, 3, to), 3, "your pick, even above you")
    t:eq(D.MarkerPick(cat, 18, nil, to), 2, "no pick: the nearest that suits your level")
    t:eq(D.MarkerPick(cat, 18, 99, to), 2, "a pick the catalog doesn't know: the nearest")
    t:eq(D.MarkerPick(cat, 18, nil, function() return nil end), nil, "no entrance on your continent: none")
    t:eq(D.MarkerPick(nil, 18, 1, to), nil, "catalog not ready: none")
end)
