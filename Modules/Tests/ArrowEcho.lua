-- Self-tests: the profession echo's place under the main arrow (0.35.975; a contributor's, pull request
-- 64; not checked in game yet). Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything
-- they touch is put back. The echo is one more way to show the profession arrow, only when chosen:
-- without it the needle under the main arrow and the small arrow beside it are as they were.
--
-- "The same arrow underneath that would point in different directions, but when it got close to
-- pointing the same way, it offset." Within ECHO_SPREAD it's tucked under the main arrow; past it it
-- slides out below; ECHO_BAND keeps it from flapping at the edge.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function shown() return true end

ns:Register("test", "profession echo: the spread between two headings, the short way round", function(t)
    local N = ns.nav
    t:near(N.EchoSpread(0, math.rad(20)), math.rad(20), 0.0001, "20 degrees apart")
    t:near(N.EchoSpread(math.rad(20), 0), math.rad(20), 0.0001, "either way round")
    t:near(N.EchoSpread(math.rad(350), math.rad(10)), math.rad(20), 0.0001, "across north: 20, not 340")
    t:near(N.EchoSpread(0, math.pi), math.pi, 0.0001, "opposite: half a turn")
    t:near(N.EchoSpread(0, 4 * math.pi + 0.1), 0.1, 0.0001, "whole turns don't count")
    t:eq(N.EchoSpread(nil, 1), nil, "no main heading: not known")
    t:eq(N.EchoSpread(1, nil), nil, "no profession heading: not known")
end)

ns:Register("test", "profession echo: tucked within 30 degrees, slid past it, a 5-degree band, slid when not known", function(t)
    local N = ns.nav
    local d = math.rad
    t:ok(not N.EchoSlid(d(10), nil), "10 degrees, first look: tucked under")
    t:ok(not N.EchoSlid(d(29), nil), "29: tucked")
    t:ok(N.EchoSlid(d(31), nil), "31: slid out")
    -- The band: the last place holds between 25 and 35.
    t:ok(not N.EchoSlid(d(33), false), "tucked, now 33: stays tucked (inside 35)")
    t:ok(N.EchoSlid(d(36), false), "tucked, now 36: slides out")
    t:ok(N.EchoSlid(d(27), true), "slid, now 27: stays slid (outside 25)")
    t:ok(not N.EchoSlid(d(24), true), "slid, now 24: tucks back under")
    t:ok(N.EchoSlid(nil, false), "no spread (no main heading): slid, nothing to tuck under")
    t:ok(N.EchoSlid(0 / 0, false), "a spread that isn't a number: slid")
    t:ok(N.EchoSlid(math.huge, nil), "an endless spread: slid")
    t:ok(not N.EchoSlid(-d(10), nil), "a negative spread counts by its size")
end)

ns:Register("test", "profession echo: how far under the main arrow it sits", function(t)
    local N = ns.nav
    t:eq(N.EchoDrop(56, false), N.ECHO_NEST, "tucked: a little under its middle")
    t:eq(N.EchoDrop(56, nil), N.ECHO_NEST, "not decided yet: tucked")
    t:eq(N.EchoDrop(56, true), 56 + N.ARROW_GAP, "slid: below the main arrow, a gap between")
    t:eq(N.EchoDrop(nil, true), 56 + N.ARROW_GAP, "no size: the main arrow's usual 56")
    t:ok(N.ECHO_NEST < 56 / 2, "tucked, it overlaps the main arrow")
    t:ok(N.ECHO_ALPHA > 0 and N.ECHO_ALPHA < 1, "see-through")
end)

-- updateProf's decision, with the values passed in: N.EchoStep(spread, was, slid, dragging).
ns:Register("test", "profession echo: tucked or slid from the two headings, no flicker in the band, held still under a drag", function(t)
    local N = ns.nav
    local d = math.rad
    local function step(main, prof, was, slid, dragging)
        return N.EchoStep(N.EchoSpread(main, prof), was, slid, dragging)
    end
    local slid, was, place = step(d(0), d(10), nil, nil, false)
    t:ok(slid == false and was == false and place == true, "the first look, 10 degrees apart: tucked, placed once")
    slid, was, place = step(d(0), d(10), false, false, false)
    t:ok(slid == false and was == false and place == false, "the same again: nothing re-placed")
    slid, was, place = step(d(350), d(10), nil, nil, false)
    t:ok(slid == false and was == false and place == true, "350 and 10: 20 apart across north, tucked")
    slid, was, place = step(d(0), d(33), false, false, false)
    t:ok(slid == false and was == false and place == false, "tucked, now 33 apart: stays (inside the band)")
    slid, was, place = step(d(0), d(36), false, false, false)
    t:ok(slid == true and was == true and place == true, "36 apart: slides out, placed")
    slid, was, place = step(d(0), d(27), true, true, false)
    t:ok(slid == true and was == true and place == false, "slid, back to 27: stays slid (inside the band)")
    slid, was, place = step(d(0), d(24), true, true, false)
    t:ok(slid == false and was == false and place == true, "24 apart: tucks back under")
    -- Walking the edge: 28 to 32 and back, over and over, never moves it.
    local moves, at, last = 0, false, false
    for i = 1, 40 do
        local deg = 28 + (i % 5)
        local s, w, p = step(d(0), d(deg), last, at, false)
        if p then moves = moves + 1 end
        at, last = s, w
    end
    t:eq(moves, 0, "between 28 and 32 degrees it never flickers")
    slid, was, place = step(nil, d(10), false, false, false)
    t:ok(slid == true and was == nil and place == true, "no main heading: slid out, and the band forgotten")
    -- A drag going: the answer is kept, nothing moves; the first look after it places.
    slid, was, place = step(d(0), d(90), false, false, true)
    t:ok(slid == false and was == true and place == false, "dragging: not re-placed under your hand")
    slid, was, place = step(d(0), d(90), was, slid, false)
    t:ok(slid == true and was == true and place == true, "let go: placed where it belongs now")
    t:ok(N.ProfDragging({ moving = true }) and N.ProfDragging({ press = { x = 0, y = 0 } }) and N.ProfDragging({ group = true })
        and N.ProfDragging({ viaGuides = true }), "a drag: moving, a right-press, both arrows, the alignment lines")
    t:ok(not N.ProfDragging({}) and not N.ProfDragging(nil), "nothing held: no drag")
end)

ns:Register("test", "profession echo: the main arrow's lines keep clear of it and its name", function(t)
    local N = ns.nav
    t:eq(N.EchoRoom(56, false, 0), N.ECHO_NEST + 4, "tucked, no name: just past its tip")
    t:eq(N.EchoRoom(56, true, N.ECHO_WORDS), 56 + N.ARROW_GAP + N.ECHO_WORDS + 4, "slid, with its name: past the echo and the name")
    local cfg = ns.db.nav
    local name = { IsShown = shown, GetText = function() return "Pick Liferoot" end }
    local fake = { GetHeight = function() return 56 end, prof = { side = "echo", slid = true, IsShown = shown, text = name } }
    with(cfg, "profFree", nil, function()
        t:eq(N.EchoRoomOf(fake), N.EchoRoom(56, true, N.ECHO_WORDS), "the docked echo: its room")
        fake.prof.side = true
        t:eq(N.EchoRoomOf(fake), nil, "the small arrow beside: none, as before")
        fake.prof.side = false
        t:eq(N.EchoRoomOf(fake), nil, "the needle: none, as before")
        fake.prof.side = "echo"
    end)
    with(cfg, "profFree", true, function() t:eq(N.EchoRoomOf(fake), nil, "Free: it's somewhere else") end)
    local f = N.arrowFrame
    if not (f and f.text and f:IsVisible()) then return end
    with(N, "EchoRoomOf", function() return 90 end, function()
        f.stackSig = nil
        N.LayoutLines(f)
        t:ok(f.stackNeed and f.stackNeed.below >= 90, "the room below the arrow counts the echo")
        if f.stackSide == "below" then t:ok((f.stackFirst or 0) >= 90, "the lines below start past it") end
    end)
    f.stackSig = nil
    N.LayoutLines(f)
end)

ns:Register("test", "profession echo: not chosen, the needle and the small arrow beside are as they were", function(t)
    local N = ns.nav
    local cfg = ns.db.nav
    local keep = { cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho }
    cfg.profArrowEcho = nil
    cfg.profArrow, cfg.profMinimap, cfg.profArrowSide = true, nil, true
    t:eq(N.ProfMode(), "beside", "a saved 'beside' stays beside")
    t:eq(N.ProfLook(), true, "drawn beside")
    cfg.profArrowSide = false
    t:eq(N.ProfMode(), "under", "the needle under the main arrow")
    t:eq(N.ProfLook(), false, "drawn as the needle")
    t:ok(cfg.profArrowEcho == nil and cfg.profArrowSide == false, "reading the way saves nothing")
    t:eq(#N.EchoMenuItems(), 0, "nothing of the echo's in the main arrow's menu")
    t:ok(N.ProfTakesMouse({ side = true }) and not N.ProfTakesMouse({ side = false }), "beside takes the mouse, the needle doesn't")
    t:ok(not N.ProfTakesMouse({ side = "echo", slid = false, IsShown = shown }) or N.ProfFree(), "the tucked echo doesn't")
    t:ok(N.ProfTakesMouse({ side = "echo", slid = true, IsShown = shown }), "the slid echo does")
    local f = N.arrowFrame
    if f and f.prof and not InCombatLockdown() then
        local was, free, at = f.prof.side, cfg.profFree, cfg.profFreeAt
        cfg.profFree, cfg.profFreeAt = nil, nil
        N.PlaceProf(f, false)
        t:ok(f.prof.side == false and f.prof.arrow == f.prof.needle, "under: the long needle")
        t:near(f.prof:GetAlpha(), 0.85, 0.01, "as faint as it was")
        N.PlaceProf(f, true)
        local mini = f.prof.mini
        t:ok(f.prof.side == true and mini ~= nil and f.prof.arrow == mini, "beside: the small copy")
        if mini then
            t:near(mini:GetScale(), N.PROF_SIDE.scale, 0.01, "at its small size")
            t:near(mini:GetAlpha(), 1, 0.01, "not see-through")
        end
        local _, rel, _, x, y = f.prof:GetPoint(1)
        t:ok(rel == f and math.abs((x or 0) - f:GetWidth() * N.PROF_SIDE.x) < 0.5 and math.abs((y or 0) - f:GetHeight() * N.PROF_SIDE.y) < 0.5,
            "down and to the right of the main arrow")
        cfg.profFree, cfg.profFreeAt = free, at
        N.PlaceProf(f, was)
        f.stackSig = nil
    end
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho = keep[1], keep[2], keep[3], keep[4]
end)

ns:Register("test", "profession echo: full size, see-through art, its words full strength; a saved Free place kept", function(t)
    local N = ns.nav
    local f = N.arrowFrame
    if not (f and f.prof) or InCombatLockdown() then t:ok(true, "no arrow here (or in a fight)") return end
    local cfg = ns.db.nav
    local was, slid, free, at, above = f.prof.side, f.prof.slid, cfg.profFree, cfg.profFreeAt, cfg.profTextAbove
    cfg.profFree, cfg.profFreeAt, cfg.profTextAbove = nil, nil, nil
    f.prof.slid = false
    N.PlaceProf(f, "echo")
    local mini = f.prof.mini
    t:ok(f.prof.side == "echo" and mini ~= nil and f.prof.arrow == mini, "the echo: a copy of the main arrow")
    if mini then
        t:near(mini:GetScale(), 1, 0.01, "the main arrow's size")
        t:near(mini:GetAlpha(), N.ECHO_ALPHA, 0.01, "its art see-through")
    end
    t:near(f.prof:GetAlpha(), 1, 0.01, "its words at full strength")
    local _, rel, _, x, y = f.prof:GetPoint(1)
    t:ok(rel == f and math.abs(x or 9) < 0.5 and math.abs((y or 0) + N.ECHO_NEST) < 0.5, "tucked: just under the main arrow's middle")
    f.prof.slid = true
    N.PlaceProf(f, "echo")
    _, rel, _, x, y = f.prof:GetPoint(1)
    t:ok(rel == f and math.abs(x or 9) < 0.5 and math.abs((y or 0) + f:GetHeight() + N.ARROW_GAP) < 0.5, "slid: below the main arrow, a gap between")
    cfg.profTextAbove = true
    N.PlaceProf(f, "echo")
    local tp, trel = f.prof.text:GetPoint(1)
    t:ok(tp == "TOP" and trel == f.prof, "docked, its name is under it whatever you chose: above would lie on the main arrow")
    cfg.profTextAbove = nil
    -- Free: where you put it, tucked or slid.
    local place = { "CENTER", "CENTER", 40, -30 }
    cfg.profFree, cfg.profFreeAt = true, place
    for _, s in ipairs({ true, false }) do
        f.prof.slid = s
        N.PlaceProf(f, "echo")
        local _, frel, _, fx, fy = f.prof:GetPoint(1)
        t:ok(frel == UIParent and math.abs((fx or 0) - 40) < 0.5 and math.abs((fy or 0) + 30) < 0.5, "Free: at its saved place, " .. (s and "slid" or "tucked"))
    end
    t:ok(cfg.profFreeAt == place and place[3] == 40 and place[4] == -30, "and the saved place untouched")
    -- And back: the small arrow beside is itself again.
    cfg.profFree, cfg.profFreeAt = nil, nil
    N.PlaceProf(f, true)
    if mini then t:ok(math.abs(mini:GetScale() - N.PROF_SIDE.scale) < 0.01 and math.abs(mini:GetAlpha() - 1) < 0.01, "beside again: small, not see-through") end
    cfg.profFree, cfg.profFreeAt, cfg.profTextAbove = free, at, above
    f.prof.slid = slid
    N.PlaceProf(f, was)
    f.stackSig = nil
end)

ns:Register("test", "click: the echo is one more way, off until chosen: its menus, the Route menu, /flow nav profarrow echo", function(t)
    local N, M = ns.nav, ns.menu
    local cfg = ns.db.nav
    local keep = { cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho }
    local LABEL = "Echo of the main arrow (not checked in game yet)"
    local included = true
    local function run()
        -- Everyone's default: on the minimap only.
        cfg.profArrow, cfg.profMinimap, cfg.profArrowSide, cfg.profArrowEcho = true, true, false, nil
        local echo, under
        for _, it in ipairs(N.ProfMenuItems()) do
            if it.text == LABEL then echo = it end
            if it.text == "A faint needle under the main arrow" then under = it end
        end
        t:ok(echo ~= nil and under ~= nil, "the profession arrow's menu offers the echo beside the ways it had")
        if not (echo and under) then return end
        t:ok(not echo.checked and N.ProfShow() == "minimap", "not chosen by default")
        local ok, err = pcall(echo.func)
        t:ok(ok, "the click runs" .. (ok and "" or (": " .. tostring(err))))
        t:ok(cfg.profArrowEcho == true and N.ProfShow() == "echo" and N.ProfArrowShown(), "the echo is the way now")
        t:eq(N.ProfLook(), "echo", "and drawn as it")
        echo.refresh(echo)
        t:ok(echo.checked, "and it shows chosen")
        -- Tucked, it takes no mouse: its options are in the main arrow's menu too.
        local okA, items = pcall(N.ArrowMenuItems, N, true)
        local head, docked, free
        for _, it in ipairs(okA and items or {}) do
            if it.text == "The profession echo" and it.caption then head = true end
            if it.text == "Docked: beside the main arrow" then docked = it end
            if it.text == "Free: Ctrl + drag it anywhere" then free = it end
        end
        t:ok(okA and head and docked and free, "the main arrow's menu has the echo's Docked and Free")
        t:ok(docked and not docked.disabled, "and they can be clicked")
        ok = pcall(under.func)
        t:ok(ok and cfg.profArrowEcho == nil and N.ProfShow() == "under", "the needle again: the echo off, nothing of it saved")
        t:eq(#N.EchoMenuItems(), 0, "and out of the main arrow's menu")
        -- The Flow menu's Route, Profession steps.
        local okK, kinds = pcall(M.KindItems)
        local way
        for _, it in ipairs(okK and kinds or {}) do if it.profMode == "echo" then way = it end end
        t:ok(way ~= nil and way.text == LABEL and way.radio, "Route, Profession steps: the echo is a choice there")
        if way then
            t:ok(pcall(way.func) and N.ProfShow() == "echo", "a click there chooses it")
        end
        N:SetProfArrowSide(true)
        t:ok(N.ProfMode() == "beside" and cfg.profArrowEcho == nil, "Flow Settings' 'beside' tick: beside, not the echo too")
        with(ns, "Print", function() end, function()
            t:ok(pcall(ns.commands.nav, "profarrow echo") and N.ProfShow() == "echo", "/flow nav profarrow echo chooses it")
            t:ok(pcall(ns.commands.nav, "profarrow on") and N.ProfShow() == "echo", "profarrow on keeps the way you had")
            t:ok(pcall(ns.commands.nav, "profarrow off") and N.ProfShow() == "minimap" and cfg.profArrowEcho == nil, "profarrow off: the minimap only")
            t:ok(pcall(ns.commands.nav, "profarrow on") and N.ProfShow() == "under", "and on again without it: the needle, as before")
        end)
    end
    local okRun, errRun = pcall(function()
        with(N, "Collect", function() end, function()
            with(N, "Includes", function(_, kind) return kind == "professions" and included end, function()
                with(N, "SetKind", function(_, kind, on) if kind == "professions" then included = on end end, run)
            end)
        end)
    end)
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho = keep[1], keep[2], keep[3], keep[4]
    if not okRun then error(errRun, 0) end
end)
