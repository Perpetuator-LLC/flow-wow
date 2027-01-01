-- Self-tests: what a step's area says when you point at it (Nav/AreaTip.lua), its shape
-- (Nav/AreaShapes.lua) and its colour (Nav/AreaColors.lua).

local _, ns = ...
local with = ns.tests.With

local function spots(list)
    local out = {}
    for i, q in ipairs(list) do out[i] = { cont = 0, wx = q[1], wy = q[2], map = 1, x = 0.5, y = 0.5 } end
    return out
end
-- Two steps whose areas lie over each other (round 100, 0), and one apart.
local function silk()
    return { key = "test:at:1", kind = "collect", area = true, title = "Silky Sutures", target = "Surgical Spidersilk",
        text = "Kill Plains Creeper for Surgical Spidersilk 9 -> 12", points = spots({ { 0, 0 }, { 80, 0 } }),
        droppers = { { name = "Giant Plains Creeper", rate = 20 }, { name = "Plains Creeper", rate = 35 } },
        details = { "Quest: Silky Sutures", "Quest log: 9/12 silk", "They poison." } }
end
local function wolves()
    return { key = "test:at:2", kind = "kill", area = true, title = "Wolves at Our Heels", target = "Prairie Wolf",
        text = "Wolves at Our Heels: 3 -> 8 Prairie Wolf slain", points = spots({ { 100, 0 } }), npcs = { "Prairie Wolf" } }
end
local function far() return { key = "test:at:3", kind = "use", area = true, title = "Far", text = "Far: light the fire", points = spots({ { 5000, 0 } }) } end

ns:Register("test", "area tip: the cursor's place on the minimap, at every zoom and turn", function(t)
    local SH = ns.areaShapes
    for _, scale in ipairs({ 0.3, 0.45, 1.05, 2.8 }) do
        for _, turn in ipairs({ 0, 0.7, math.pi / 2, 4 }) do
            local c, s = math.cos(turn), -math.sin(turn)
            local x, y = SH.ToMini(37, -52, scale, c, s)
            local east, south = SH.FromMini(x, y, scale, c, s)
            t:near(east, 37, 0.001, "east, there and back"); t:near(south, -52, 0.001, "south, there and back")
        end
    end
    local x, y = SH.ToMini(10, 0, 2, 1, 0)
    t:near(x, 20, 0.001, "ten yards east at 2 pixels a yard: right"); t:near(y, 0, 0.001, "and level")
    local _, up = SH.ToMini(10, 0, 2, math.cos(math.pi * 1.5), -math.sin(math.pi * 1.5))
    t:near(up, 20, 0.001, "facing east on a rotating minimap: east is up")
    t:ok(SH.InMap(60, 60, 70, true) and not SH.InMap(60, 60, 70, false), "a corner is on a square minimap, not on a round one")
    t:ok(SH.InMap(0, -70, 70, false) and not SH.InMap(0, -71, 70, true), "the edge is, past it isn't")
end)

ns:Register("test", "area tip: which areas a place is in", function(t)
    local SH = ns.areaShapes
    local g = silk()
    t:ok(SH.Hit(g, 0, 40, 0), "between two spots close together: one patch")
    t:ok(SH.Hit(g, 0, -30, 0) and not SH.Hit(g, 0, -60, 0), "round a spot, not past its circle")
    t:ok(not SH.Hit(g, 1, 40, 0), "another continent: no")
    local built = SH.builds
    SH.Hit(silk(), 0, 40, 0)
    t:eq(SH.builds, built, "the same step made again with a new route: its shape is kept")
    local apart = { key = "test:at:apart", area = true, points = spots({ { 0, 0 }, { 400, 0 } }) }
    t:ok(not SH.Hit(apart, 0, 200, 0) and SH.Hit(apart, 0, 400, 20), "two patches: not the ground between them")
    t:eq(#SH.Patches(apart, 0), 2, "two patches")
    t:ok(not SH.Hit({ key = "test:at:none", points = spots({ { 0, 0 } }) }, 0, 0, 0), "a step without an area: none")
    local path = { { cont = 0, wx = 0, wy = 0 }, { cont = 0, wx = 100, wy = 0 }, { cont = 0, wx = 100, wy = 100 } }
    t:near(SH.PathYards({ path }, 0, 50, 8), 8, 0.001, "yards from a patrol's line")
    path.loop = true
    t:near(SH.PathYards({ path }, 0, 50, 50), 0, 0.001, "a loop's way back counts")
    t:eq(SH.PathYards({ path }, 1, 50, 8), nil, "another continent: none")
end)

ns:Register("test", "area tip: the words for one area", function(t)
    local AT = ns.areaTip
    t:eq(AT.What(silk()), "Silky Sutures: Surgical Spidersilk 9/12", "a drop: the quest, what it is, the count")
    t:eq(AT.From(silk()), "from Plains Creeper, Giant Plains Creeper", "the likeliest first")
    t:eq(AT.What(wolves()), "Wolves at Our Heels: kill Prairie Wolf 3/8", "a kill")
    t:eq(AT.From(wolves()), nil, "the mob isn't said twice")
    t:eq(AT.What(far()), "Far: light the fire", "no count: the step's own words")
    t:eq(AT.From({ kind = "collect", npcs = { "A", "B", "C", "D" } }), "from A, B and 2 more", "many mobs: cut short")
    t:eq(AT.What({ key = "farm:1", kind = "kill", loot = "Wool Cloth", have = 12, need = 20, prof = "First Aid", text = "x" }),
        "Loot Wool Cloth 12/20, for First Aid", "a crafting material: for what")
    t:eq(AT.What({ key = "nearby:x", nearby = { prof = "Mining", name = "Tin Vein" } }, nil, { prof = "Herbalism", name = "Liferoot" }),
        "Pick Liferoot", "a herb: the one right there")
    local lines = AT.Lines({ { goal = silk(), role = "lead", n = 1, color = { 1, 0, 0 } } })
    t:eq(#lines, 4, "what, from whom, which step, Ctrl")
    t:ok(lines[1][1]:find(":255:0:0|t Silky Sutures", 1, true), "a square in the area's colour first")
    t:eq(lines[3][1], "Step 1: where the arrow leads", "whether the arrow leads there")
    t:eq(AT.Role({ role = "later", n = 4 }), "Step 4: later on your route", "a later one")
    t:eq(AT.Role({ role = "off", why = "needs level 20" }), "Not on your route now: needs level 20", "one off the route says why")
    local been = AT.Lines({ { goal = silk(), role = "lead", n = 1, how = "been" } })
    t:eq(been[3][1], "You've looked here: it wasn't there", "a spot you've been to")
end)

ns:Register("test", "area tip: several areas over each other, the arrow's first", function(t)
    local AT = ns.areaTip
    local a, b, c = silk(), wolves(), far()
    local plan = { { goal = a }, { goal = { key = "test:at:turnin", points = spots({ { 0, 0 } }) } }, { goal = b } }
    local steps = AT.Steps({ plan = plan, leads = true, along = { c }, blocked = { { key = "test:at:off", area = true, points = spots({ { 90, 0 } }) } },
        short = function() return "later" end })
    t:eq(#steps, 4, "every step with an area, the hand-in left out")
    t:eq(steps[1].role .. steps[2].role .. steps[3].role .. steps[4].role, "leadlateralongoff", "the arrow's, the route's, along the way, off it")
    t:eq(steps[2].n, 3, "with its number on the route")
    local way = AT.Steps({ plan = { { goal = b }, { goal = a, along = true }, { goal = c } }, leads = true })
    t:ok(way[2].role == "way" and AT.Role(way[2]):find("On the way", 1, true), "one done on the way to the others says so")
    local out, how = {}, {}
    t:eq(AT.Under(steps, 0, 90, 0, 2, out, how), 3, "three lie there")
    t:ok(out[1].goal == a and out[2].goal == b, "the arrow's step first")
    t:eq(AT.Under(steps, 0, -20, 0, 2, out, how), 1, "one there")
    local many = {}
    for i = 1, 5 do many[i] = { goal = silk(), role = "later", n = i } end
    local lines, whole = AT.Lines(many), AT.Lines(many, { more = true })
    t:eq(lines[#lines - 1][1], "and 2 more here", "five: three named")
    local n = 0
    for _, l in ipairs(whole) do if l[1]:find("Silky Sutures: ", 1, true) then n = n + 1 end end
    t:eq(n, 5, "Ctrl: all of them")
    -- An area's kills on one row: one entry for the lot.
    local fold = { rowOf = { 1, 1 }, members = { [1] = { a, b } } }
    steps = AT.Steps({ plan = { { goal = a }, { goal = b } }, fold = fold, leads = true })
    t:eq(#steps, 1, "a row of several steps is one")
    t:eq(AT.Under(steps, 0, 140, 0, 2, out, how), 1, "found in any of its areas")
end)

ns:Register("test", "area tip: pointing lights the area and says it; leaving puts everything back", function(t)
    local AT, N, P, MK = ns.areaTip, ns.nav, ns.minimapPin, ns.markTip
    if not Minimap then return end
    local a, b = silk(), wolves()
    local p = { cont = 0, wx = 0, wy = 0, map = 1 }
    local drawn, isFree = 0, true
    local log, ver = AT.log, AT.version
    local function free() return isFree, "AnotherAddonsButton" end
    AT.Leave()
    with(N, "plan", { { goal = a }, { goal = b } }, function() with(N, "alongGoals", {}, function() with(N, "blockedGoals", {}, function()
    with(N, "FromOffset", function(q, e, s) return q.wx + e, q.wy + s end, function() with(P, "UpdateAreas", function() drawn = drawn + 1 end, function()
    with(P, "lastP", p, function() with(P, "hidden", false, function() with(MK, "ToldStep", function() return nil end, function() with(AT, "log", {}, function()
        t:runs("point at one", AT.Look, 10, 0, p, 70, 0.5, 1, 0, free, true)
        local tip = AT._Tip()
        t:ok(tip and tip:IsShown(), "over an area: a tooltip")
        t:ok(tip ~= GameTooltip, "of Flow's own, never the game's")
        t:ok(AT.nLit == 1 and AT.lit[1] == a and drawn == 1, "its area is lit, drawn once")
        t:runs("the same place again", AT.Look, 10, 0, p, 70, 0.5, 1, 0, free)
        t:eq(drawn, 1, "nothing moved: nothing drawn again")
        t:runs("point at two", AT.Look, 45, 0, p, 70, 0.5, 1, 0, free)
        t:eq(AT.nLit, 2, "both lit where they overlap")
        t:eq(#AT.log, 2, "both looks are in the diagnostics")
        isFree = false
        t:runs("over another add-on's button", AT.Look, 44, 0, p, 70, 0.5, 1, 0, free)
        t:ok(not tip:IsShown() and AT.nLit == 0, "a button over the minimap keeps its own tooltip: Flow's is gone")
        isFree = true
        t:runs("back", AT.Look, 10, 0, p, 70, 0.5, 1, 0, free)
        t:ok(tip:IsShown(), "back on the area")
        t:runs("off every area", AT.Look, 10, -60, p, 70, 0.5, 1, 0, free)
        t:ok(not tip:IsShown() and AT.nLit == 0, "off the areas: no tooltip, nothing lit")
        t:runs("and back", AT.Look, 10, 0, p, 70, 0.5, 1, 0, free)
        AT.Leave()
        t:ok(not tip:IsShown() and AT.nLit == 0, "the cursor left the minimap: no tooltip stays, the areas are as they were")
        t:runs("its diagnostics", AT.DiagLines)
    end) end) end) end) end) end) end) end) end)
    AT.Leave()
    t:ok(AT.log == log and AT.version >= ver, "put back")
end)

ns:Register("test", "area tip: beside the game's own tooltip", function(t)
    local AT = ns.areaTip
    local pt, rel = AT.Beside(500, 80)
    t:eq(pt .. ">" .. rel, "TOPRIGHT>BOTTOMRIGHT", "room under it: under it")
    pt, rel = AT.Beside(40, 80)
    t:eq(pt .. ">" .. rel, "BOTTOMRIGHT>TOPRIGHT", "none: over it")
end)

ns:Register("test", "minimap: which areas are drawn, and how brightly", function(t)
    local P = ns.minimapPin
    local a, b, c = silk(), wolves(), far()
    local out, n = P.WhatToDraw(a, {}, 0)
    t:ok(n == 1 and out[1].goal == a and out[1].level == "plain", "nothing pointed at: the arrow's step")
    out, n = P.WhatToDraw(a, { b, c }, 2, out)
    t:ok(n == 3 and out[1].level == "lit" and out[2].goal == c and out[3].goal == a and out[3].level == "dim", "two pointed at: they light up, the arrow's fades")
    out, n = P.WhatToDraw(a, { a, b }, 2, out)
    t:ok(n == 2 and out[1].goal == a and out[1].level == "lit", "the arrow's among them: lit too")
    t:ok(P.LEVELS.lit > P.LEVELS.plain and P.LEVELS.plain > P.LEVELS.dim, "brighter, as it was, fainter")
end)

ns:Register("test", "area colours: near steps never share one", function(t)
    local AC, T = ns.areaColors, ns.theme
    local function at(key, x, row) return { key = key, cont = 0, wx = x, wy = 0, row = row } end
    local got = AC.Assign({ at("a", 0), at("b", 100), at("c", 200), at("d", 5000) }, 5)
    t:ok(got.a ~= got.b and got.b ~= got.c and got.a ~= got.c, "three near each other: three colours")
    got = AC.Assign({ at("x", 50), at("b", 100), at("a", 0) }, 5, { a = 1, b = 2 })
    t:ok(got.a ~= got.x and got.b ~= got.x and got.a ~= got.b, "a new one comes first: still all apart")
    got = AC.Assign({ at("b", 100), at("a", 0) }, 5, { a = 4, b = 2 })
    t:ok(got.a == 4 and got.b == 2, "a step keeps its colour")
    got = AC.Assign({ at("a", 0, 2), at("b", 10, 2), at("c", 20, 3) }, 5)
    t:ok(got.a == got.b and got.c ~= got.a, "one row, one colour")
    got = AC.Assign({ at("a", 0), at("b", 1), at("c", 2) }, 2)
    t:ok(got.a and got.b and got.c, "more steps than colours: each still has one")
    -- The palettes: none of their colours can be taken for another, or for the route's.
    local was = T.palette
    for _, name in ipairs({ "standard", "colorblind" }) do
        T:UsePalette(name)
        for i = 1, #T.areas do
            for j = i + 1, #T.areas do t:ok(AC.Distance(T.areas[i], T.areas[j]) >= AC.APART, name .. ": " .. T.areas[i].hex .. " and " .. T.areas[j].hex) end
        end
        for _, mode in ipairs({ "auto", "distance", "custom" }) do
            t:ok(#AC.Usable(T.areas, { T:ModeColor(mode), T.arrowHere }) >= 3, name .. ", " .. mode .. ": at least three left beside the route's")
        end
    end
    T:UsePalette(was)
end)

ns:Register("test", "area colours: one source for the minimap, the map and the lists", function(t)
    local AC, N, T, P = ns.areaColors, ns.nav, ns.theme, ns.minimapPin
    local a, b = silk(), wolves()
    with(N, "plan", { { goal = a }, { goal = b } }, function() with(N, "alongGoals", {}, function() with(N, "blockedGoals", {}, function()
        t:eq(AC.Hex(a), T.route.hex, "the arrow's step: the route's colour")
        t:ok(AC.Distance(AC.Of(b), T.route) >= AC.APART, "the next one: clearly another")
        t:eq(P.CloudColor(b), AC.Of(b), "its cloud on the minimap")
        t:ok(N:FormatStop(2, b, "2"):find("|cff" .. AC.Hex(b) .. "2|r", 1, true), "its number in the Flow Tracker and the Flow Router")
        t:eq(AC.Of({ key = "test:at:none" }), nil, "a step without an area: none")
        t:ok(N:FormatStop(2, { key = "test:at:none", text = "x", kind = "talk" }, "2"):find("|cff9999992|r", 1, true), "its number stays grey")
    end) end) end)
end)

ns:Register("test", "world map: areas over each other are all named", function(t)
    local AT, M = ns.areaTip, ns.mapOverlay
    local a, b, c = silk(), wolves(), far()
    local steps = AT.Steps({ plan = { { goal = a }, { goal = b }, { goal = c } }, leads = true })
    local _, _, n = AT.OnMap(steps, { a, b, c }, b, 0, 90, 0, 2)
    t:eq(n, 2, "two under the cursor")
    local found
    found, _, n = AT.OnMap(steps, { a, b }, b, nil)
    t:ok(n == 1 and found[1].goal == b, "the cursor's place not known: the one pointed at")
    found, _, n = AT.OnMap(steps, { b }, b, 0, 90, 0, 2)
    t:ok(n == 1 and found[1].goal == b, "a step whose area isn't drawn isn't named")
    t:ok(M.UnderKey(steps, 1) ~= M.UnderKey(steps, 2), "moving onto another is told apart")
    t:ok(M.AREA_HOT > M.AREA_LEVELS.lit[1] and M.AREA_LEVELS.dim[1] < M.AREA_LEVELS.faint[1], "brighter under the mouse, the rest fainter")
end)

ns:Register("test", "world map: the tooltip over several areas, and a single one's own", function(t)
    local AT, N = ns.areaTip, ns.nav
    local a, b = silk(), wolves()
    local steps = AT.Steps({ plan = { { goal = a }, { goal = b } }, leads = true })
    local n = 2
    with(AT, "MapUnder", function() return steps, { "area", "path" }, n end, function()
        local tt = N._textTooltip()
        t:eq(AT.FillMap(tt, { goal = b }, "Click: open the first."), a, "a click opens the first of them")
        local all = table.concat(tt.lines, "\n")
        t:ok(all:find("Surgical Spidersilk", 1, true) and all:find("Prairie Wolf", 1, true), "both named")
        t:ok(all:find("Click: open the first.", 1, true), "and what a click does")
        n = 1
        tt = N._textTooltip()
        t:eq(AT.FillMap(tt, { goal = b }), nil, "one alone: its own tooltip, as before")
        t:eq(#tt.lines, 0, "nothing added to it")
    end)
end)

ns:Register("test", "minimap: the areas are drawn, lit and put back without an error", function(t)
    local AT, N, P = ns.areaTip, ns.nav, ns.minimapPin
    if not Minimap then return end
    local a, b = silk(), wolves()
    local p = { cont = 0, wx = 0, wy = 0, map = 1 }
    local axes = function(_, q, wx, wy) return wx - q.wx, wy - q.wy end
    with(N, "plan", { { goal = a }, { goal = b } }, function() with(N, "Offset", axes, function()
        with(AT, "lit", { b }, function() with(AT, "nLit", 1, function()
            t:runs("one lit, the arrow's dimmed", P.UpdateAreas, P, p, a, true)
        end) end)
        with(AT, "nLit", 0, function() t:runs("nothing pointed at", P.UpdateAreas, P, p, a, true) end)
    end) end)
    if P.lastP and not P.hidden then P:UpdateAreas(P.lastP, P.lastGoal, true) else P:Hide() end
end)
