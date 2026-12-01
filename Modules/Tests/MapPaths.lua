-- Self-tests for the walked paths on the world map (Modules/Nav/MapPaths.lua, 0.35.553).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- "I'm really struggling to see the pathing working ... show the paths on the map.
-- Make it a toggle ... I want to see it all converging."
ns:Register("test", "map paths: walked joins drawn bold where walked often, the most walked first", function(t)
    local P = ns.mapPaths
    local thin, faint = P.Look(1)
    local bold, strong = P.Look(40)
    t:ok(thin < bold and faint < strong, "walked once: thin and faint; walked often: bold and strong")
    t:near(thin, P.THIN, 0.01, "once: the thinnest")
    t:near(bold, P.BOLD, 0.01, "16 times or more: the boldest")
    local g = { x = { 0, 10, 20, 30 }, y = { 0, 0, 0, 0 }, adj = { { 2 }, { 1, 3 }, { 2, 4 }, { 3 } }, w = { 1, 5, 5, 2 } }
    local joins = P.Joins(g)
    t:eq(#joins, 3, "each join once")
    t:ok(joins[1][1] == 2 and joins[1][2] == 3 and joins[1][3] == 5, "the most walked first (a join counts as its less walked end)")
    t:eq(#P.Joins(g, 2), 2, "at most so many")
    t:ok(type(P.Lines()[1]) == "string", "/flow paths lists them")
end)

ns:Register("test", "click: the walked paths switch in the map's corner", function(t)
    if InCombatLockdown() then return end
    local P = ns.mapPaths
    local b = P.Button and P.Button()
    if not b then return end
    t:eq(b:GetName(), "FlowMapPathsToggle", "a third switch beside the route's and the flight masters'")
    with(ns.db.nav, "mapPaths", false, function()
        local ok = pcall(b:GetScript("OnClick"), b)
        t:ok(ok and P.On(), "a click shows the paths")
        ok = pcall(b:GetScript("OnClick"), b)
        t:ok(ok and not P.On(), "another hides them")
        local okE = pcall(b:GetScript("OnEnter"), b)
        t:ok(okE, "pointing at it says what it is")
        pcall(b:GetScript("OnLeave"), b)
    end)
    b.round = true
    t:ok(pcall(b.Draw, b) and b.mmRing ~= nil and b.mmRing:IsShown(), "it wears the corner's round look (the game's ring)")
    local said = {}
    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() ns.commands.paths("") end)
    t:ok(said[1] and said[1]:find("Flow paths", 1, true) ~= nil, "/flow paths says it")
    -- Drawing with the map shut: nothing, and no error.
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then
        local okD, n = pcall(P.Draw)
        t:ok(okD and n == nil, "the map shut: nothing drawn")
    end
end)
