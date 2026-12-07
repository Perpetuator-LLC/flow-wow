-- Self-tests for 0.35.818: a full trail network forgets its least-walked points (Modules/Nav/Nav.lua,
-- N.Forget), and dungeon pictures count every floor whose tiles all load (Modules/Nav/DungeonArt.lua,
-- DA.Floors; Flow Dungeon Map's floor buttons, DungeonMap.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- A line of `n` points 100 yd apart, each joined to the next, each walked `w` times.
local function line(n, w)
    local g = { x = {}, y = {}, adj = {}, w = {} }
    for i = 1, n do
        g.x[i], g.y[i], g.w[i] = i * 100, 0, w or 1
        local a = {}
        if i > 1 then a[#a + 1] = i - 1 end
        if i < n then a[#a + 1] = i + 1 end
        g.adj[i] = a
    end
    return g
end

ns:Register("test", "trails: a full network forgets the tips of tracks walked once, not the busy road (0.35.818)", function(t)
    -- "continent 1: full: 6000 points, a tidy made no room": nothing new was learned on Kalimdor all day.
    local N = ns.nav
    -- A spur walked once (points 1-3) off a road walked five times (4-8), with a time on its last stretch.
    local g = {
        x = { 0, 0, 0, 0, 100, 200, 300, 400 }, y = { 300, 200, 100, 0, 0, 0, 0, 0 },
        adj = { { 2 }, { 1, 3 }, { 2, 4 }, { 3, 5 }, { 4, 6 }, { 5, 7 }, { 6, 8 }, { 7 } },
        w = { 1, 1, 1, 5, 5, 5, 5, 5 }, t = { [7] = { [8] = 12.5 } }, indoor = { [8] = true },
    }
    local out, n = N.Forget(g, 2)
    t:eq(n, 2, "two forgotten")
    t:eq(#out.x, 6, "six left")
    t:eq(out.y[1], 100, "the spur eaten back from its end: its point nearest the road stays")
    t:eq(out.w[2], 5, "the road is all there")
    out, n = N.Forget(g, 3)
    t:eq(n, 3, "three forgotten")
    t:eq(#out.x, 5, "the whole spur gone, the road kept")
    t:eq(out.adj[1][1], 2, "the road's joins renumbered")
    t:eq(out.t and out.t[4] and out.t[4][5], 12.5, "the time on its last stretch kept, renumbered")
    t:ok(out.indoor and out.indoor[5], "indoor marks kept, renumbered")
    t:eq(#g.x, 8, "the network given isn't changed")
    -- No track walked once ends anywhere (a ring): the least walked, the oldest, go.
    local ring = { x = { 0, 100, 100, 0 }, y = { 0, 0, 100, 100 }, adj = { { 2, 4 }, { 1, 3 }, { 2, 4 }, { 1, 3 } }, w = { 2, 1, 1, 3 } }
    out, n = N.Forget(ring, 1)
    t:eq(n, 1, "one forgotten")
    t:eq(out.x[1], 0, "point 1 (walked twice) kept")
    t:eq(out.y[2], 100, "point 2 (walked once, the oldest of those) gone")
    out, n = N.Forget(ring, 10)
    t:eq(n, 4, "never more than there are")
    t:eq(#out.x, 0, "so none left")
    out, n = N.Forget(ring, 0)
    t:eq(n, 0, "none asked: none")
    t:ok(out == ring, "and the same network back")
    -- Login: a network walked since its tidy, or left stuck full, is tidied.
    t:ok(N.TidyAtLogin({ x = { 1 }, added = 3 }), "walked since: tidied")
    t:ok(not N.TidyAtLogin({ x = { 1 }, added = 0 }), "nothing new: not")
    t:ok(N.TidyAtLogin({ x = { 1 }, added = 0, stuck = { count = 6000, radius = 16 } }), "stuck full: tidied, to make room")
    t:ok(not N.TidyAtLogin({ x = {} }), "empty: not")
end)

ns:Register("test", "trails: a full network a join can't shrink makes room by forgetting, and learns again (0.35.818)", function(t)
    local N = ns.nav
    local all = ns.db.nav.graphs
    local A = 98768
    local ver, told = N.graphVersion[A], N.fullTold[A]
    local ok, err = pcall(function()
        with(ns, "Log", function() end, function()
            with(ns.perf, "Idle", function() end, function()
                -- 6000 points no join can bring together (Converge stood in for: it would change nothing).
                local g = line(6000, 1)
                g.stuck = { count = 6000, radius = 16 }
                all[A] = g
                with(N, "Converge", function(net, radius)
                    return net, { before = #net.x, joined = #net.x, after = #net.x, radius = radius }
                end, function()
                    local st = N.ConvergeInPlace(A, 16)
                    t:eq(st and st.outcome, "room", "room made")
                    t:ok(st and st.forgot and st.forgot >= 600, "at least a tenth forgotten: " .. tostring(st and st.forgot))
                    t:ok(#all[A].x <= 5400, "5400 or fewer left: " .. #all[A].x)
                    t:eq(all[A].stuck, nil, "not stuck any more")
                    t:eq(N.graphVersion[A], (ver or 0) + 1, "the map's drawing is told")
                    t:eq(all[A].tidy and all[A].tidy.forgot, st and st.forgot, "the tidy's record says so")
                    t:eq(all[A].x[1], 301 * 100, "eaten from both ends: the first 300 gone")
                end)
            end)
        end)
    end)
    all[A] = nil
    N.graphVersion[A], N.fullTold[A] = ver, told
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "dungeon map: a picture's floors are counted past six, and only when all their tiles load (0.35.818)", function(t)
    -- Shadowfang Keep, Blackrock Spire, Dire Maul, Naxxramas and Karazhan all came out at exactly 6 floors.
    local DA = ns.dungeonArt
    local function tiles(map) return function(fl) return map[fl] or 0 end end
    local all12 = {}
    for fl = 1, 7 do all12[fl] = 12 end
    local fl = DA.Floors(tiles(all12))
    t:eq(#fl, 7, "seven floors: seven, not the old cap of six")
    local kara = {}
    for f = 1, 17 do kara[f] = 12 end
    t:eq(#DA.Floors(tiles(kara)), 17, "Karazhan's seventeen")
    t:eq(DA.Floors(tiles({ [0] = 12, [1] = 12 }))[1], 0, "a floor 0 counts")
    local part
    fl, part = DA.Floors(tiles({ [1] = 12, [2] = 1, [3] = 12 }))
    t:eq(#fl, 2, "a floor with one tile isn't counted")
    t:eq(part[1], "2:1", "it's kept apart for the diagnostics")
    t:eq(#DA.Floors(tiles({ [1] = 12, [2] = 12, [6] = 12 })), 2, "three missing in a row: no more looked for")
    local calls = 0
    fl = DA.Floors(function() calls = calls + 1 return 0 end)
    t:eq(#fl, 0, "none there: none")
    t:eq(calls, 3, "and only floors 0 to 2 asked")
    -- Names: the part before a colon; a wing draws its dungeon's picture.
    local b = DA.Bases("Ahn'kahet: The Old Kingdom")
    local has = false
    for _, x in ipairs(b) do if x == "Ahnkahet" then has = true end end
    t:ok(has, "Ahn'kahet's folder tried: " .. table.concat(b, ", "))
    local found = { ["Scarlet Monastery"] = { base = "ScarletMonastery", floors = { 1, 2, 3, 4 } }, ["Scarlet"] = { base = "X" } }
    t:eq(DA.Within("Scarlet Monastery Graveyard", found), "Scarlet Monastery", "a wing: its dungeon (the longest name that fits)")
    local one = { ["Scarlet Monastery"] = found["Scarlet Monastery"] }
    t:eq(DA.Within("Scarlet Monastery2", one), nil, "whole words only")
    t:eq(DA.Within("Scarlet Monastery", one), nil, "the name itself isn't a wing of it")
    -- The floor buttons fit one row; too many for "Floor 12" say "12".
    local DM = ns.dungeonMap
    local w, short = DM.FloorLayout(2)
    t:eq(w, DM.FLOOR_W, "two floors: full-width buttons")
    t:ok(not short, "with their names")
    w, short = DM.FloorLayout(17)
    t:ok(17 * w + 16 * DM.FLOOR_GAP <= DM.MAX_W, "seventeen fit in the window's width: " .. w)
    t:ok(short, "and say just the number")
    t:ok(DM.FLOORS >= 17, "enough buttons for Karazhan")
    -- A dungeon with no picture says the names tried.
    local line1 = DM.RunLine("Nowhere Deeps", function() return nil end)
    t:ok(line1:find("tried Interface\\WorldMap\\ NowhereDeeps", 1, true) ~= nil, "the names tried: " .. line1)
end)

ns:Register("test", "click: Flow Dungeon Map shows all seventeen floors of a picture, by number (0.35.818)", function(t)
    local DA, DM = ns.dungeonArt, ns.dungeonMap
    local wasShown = DM._Frame() and DM._Frame():IsShown()
    local floors = {}
    for f = 1, 17 do floors[f] = f end
    local art = function(name, fl) return name == "Test Tower" and DA.MapOf({ name = name, base = "TestTower", floors = floors }, fl) or nil end
    with(DA, "ArtFor", art, function()
        local ok, err = pcall(DM.ShowMap, DM, "Test Tower", nil)
        t:ok(ok, "drawn (" .. tostring(err) .. ")")
        local f = DM._Frame()
        if not f then return end
        t:ok(f.floors[17] and f.floors[17]:IsShown(), "the seventeenth floor's button shows")
        t:ok(not (f.floors[18] and f.floors[18]:IsShown()), "and no more")
        t:eq(f.floors[17]:GetText(), "17", "it says its number")
        t:eq(f.floors[17].tipName, "Floor 17", "its name on hover")
        t:ok(pcall(f.floors[17]:GetScript("OnEnter"), f.floors[17]), "hovering runs")
        pcall(f.floors[17]:GetScript("OnLeave"), f.floors[17])
        t:ok(pcall(f.floors[17]:GetScript("OnClick"), f.floors[17]), "a click runs")
        t:eq(f.shown, "art:17", "and shows that floor")
        pcall(DM.ShowMap, DM, "Test Tower", "art:1")
        pcall(f.closeButton:GetScript("OnClick"), f.closeButton)
    end)
    if wasShown then pcall(DM.Show, DM) end
end)
