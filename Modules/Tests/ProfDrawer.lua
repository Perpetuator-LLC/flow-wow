-- Self-tests for your gathering professions at the top of the Flow Router (26.52.108): what each offers in the zone
-- (Crafting/ZoneGather.lua), and the lines, the drawer and what pointing and clicking do (Nav/ProfDrawer.lua).
-- Everything goes into tables of the test's own; the game's functions are never stood in for.
local _, ns = ...
local with = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
local function timers()
    local q = {}
    q.After = function(_, fn) q[#q + 1] = fn end
    q.Run = function() local n = #q; for i = 1, n do q[i]() end; for i = n, 1, -1 do table.remove(q, i) end end
    return q
end
local function at(x, y) return { cont = 1, wx = x, wy = y or 0, map = 1417 } end
local ME = { cont = 1, wx = 0, wy = 0, map = 1417 }
-- What the tests point at: herbs, beasts and fish, made ready as the real lists are.
local function here()
    local ZG = ns.zoneGather
    local function spot(name, skill, x) local p = at(x); p.spot = { name = name, prof = "Herbalism", skill = skill, cont = 1, wx = x, wy = 0, map = 1417 }; return p end
    local function m(prof, rank, max, kinds, note) return { prof = prof, rank = rank, max = max, kinds = ZG.Finish(prof, kinds, ME), note = note } end
    return {
        m("Herbalism", 207, 225, {
            { name = "Liferoot", up = true, order = 150, points = { spot("Liferoot", 150, 90), spot("Liferoot", 150, 300) } },
            { name = "Goldthorn", up = true, order = 170, points = { spot("Goldthorn", 170, 200) } },
            { name = "Bruiseweed", up = false, order = 100, points = { spot("Bruiseweed", 100, 20) } } }),
        m("Skinning", 232, 300, {
            { id = "?", apart = true, name = "Not tried yet: 1 kind of beast", right = "", points = { at(50) } },
            { id = "Highland Strider", name = "Highland Strider 30-31", up = true, order = 31, right = "Medium Leather", points = { at(400), at(480), at(600) } },
            { id = "Highland Fleshstalker", name = "Highland Fleshstalker 36-37", up = true, order = 37, right = "Heavy Leather", points = { at(700), at(800) } } }),
        m("Fishing", 123, 150, { { name = "Raw Rockscale Cod", right = "11%", up = false, order = 11, points = {} } }, "the water here needs 130"),
    }
end

ns:Register("test", "professions here: a beast you meet is kept once, and nothing else is", function(t)
    local ZG = ns.zoneGather
    local store = {}
    local function keep(over)
        local o = { id = 2559, name = "Highland Strider", kind = "Beast", attack = true, owned = false }
        for k, v in pairs(over or {}) do o[k] = v end
        return ZG.Keep(store, o)
    end
    t:ok(keep(), "a beast you can attack")
    t:eq(store[2559], "Highland Strider", "by its number")
    t:ok(not keep(), "met again: nothing new")
    t:ok(not keep({ id = 1, kind = "Humanoid" }), "not a person")
    t:ok(not keep({ id = 2, kind = "Critter" }), "not a rabbit")
    t:ok(not keep({ id = 3, owned = true }), "not someone's pet")
    t:ok(not keep({ id = 4, attack = false }), "not one of your side's")
    local o = { id = 5, name = "X", owned = false, attack = true }
    t:ok(not ZG.Keep(store, o), "nor one whose kind the game hides")
    t:eq(store[1] or store[2] or store[3] or store[4] or store[5], nil, "none of them kept")
    t:ok(ZG.Missing(store, { ["Thrasher"] = { g = "Skinning" } }), "one you skinned with no number yet: worth a look through Questie")
    t:ok(not ZG.Missing(store, { ["Highland Strider"] = { g = "Skinning" }, ["Ogre"] = { a = 4 } }), "every one has its number: no look")
    with(ns.db, "dropLog", { ["Thrasher"] = { g = "Skinning" }, ["Ogre"] = { a = 4 } }, function()
    with(ns.db, "beasts", {}, function()
        t:ok(ZG.Offer(77, "Thrasher") and ns.db.beasts[77] == "Thrasher", "found there by name")
        t:ok(not ZG.Offer(78, "Ogre") and not ZG.Offer(79, nil), "not one you've never skinned")
    end) end)
    ZG.Forget()
end)

ns:Register("test", "professions here: beasts by what your own skinning says, one line a name", function(t)
    local ZG = ns.zoneGather
    local log = { ["Strider"] = { g = "Skinning", s = 11, k = { [2319] = 9, [4234] = 2 } }, ["Spider"] = { no = 3 }, ["Bog Beast"] = { g = "Herbalism" }, ["Wolf"] = { no = 1 } }
    local known, untried = ZG.Beasts({
        { name = "Strider", lo = 30, hi = 31, points = { at(1) } }, { name = "Strider", lo = 32, hi = 32, points = { at(2) } },
        { name = "Spider", lo = 30, hi = 30 }, { name = "Bog Beast", lo = 30, hi = 30 }, { name = "Wolf", lo = 28, hi = 29 }, { name = "Bear", lo = 33, hi = 33, elite = true },
    }, log)
    t:eq(#known, 1, "one you've skinned")
    t:ok(known[1].lo == 30 and known[1].hi == 32 and #known[1].points == 2, "two numbers of one name: one line, their levels and places together")
    t:eq(#untried, 2, "the wolf and the bear aren't tried; the spider has no hide, the bog beast is picked")
    t:eq(ZG.Levels(30, 31), "30-31", "levels")
    t:eq(ZG.Levels(30, 30), "30", "one level")
    t:eq(ZG.Levels(nil), nil, "none known")
    local names = { [2319] = "Medium Leather", [4234] = "Heavy Leather" }
    local function nameOf(id) return names[id] end
    local l = table.concat(ZG.SkinLines(log["Strider"], nameOf), "\n")
    has(t, l, "You've skinned 11:")
    has(t, l, "Medium Leather from 9 (82%)", "the commonest, with its share")
    l = table.concat(ZG.SkinLines({ s = 4, k = { [2319] = 2, [4234] = 2 } }, nameOf), "\n")
    has(t, l, "too few to call it a share")
    t:ok(not l:find("%", 1, true), "and none given: " .. l)
    has(t, table.concat(ZG.SkinLines({ g = "Skinning" }, nameOf), "\n"), "no skin of yours", "one the game only said you can skin")
end)

ns:Register("test", "professions here: herbs, hides and fish, each with what it needs", function(t)
    local ZG, NB = ns.zoneGather, ns.nearby
    local function lines(k) local out = {}; for _, l in ipairs(k.lines(k)) do out[#out + 1] = l[1] end; return table.concat(out, "\n") end
    local function s(name, prof, skill, x, learned) return { name = name, prof = prof, skill = skill, cont = 1, wx = x, wy = 0, map = 1417, learned = learned } end
    with(NB, "Spots", function() return { s("Liferoot", "Herbalism", 150, 500), s("Liferoot", "Herbalism", 150, 90, true), s("Peacebloom", "Herbalism", 1, 10), s("Iron Deposit", "Mining", 125, 30) } end, function()
        local kinds = ZG.Finish("Herbalism", ZG.Nodes({ prof = "Herbalism", rank = 207, map = 1417 }), ME)
        t:eq(#kinds, 2, "the herbs, not the ore")
        t:eq(kinds[1].name, "Liferoot", "what raises your skill first, though the other is nearer")
        t:ok(kinds[1].d == 90 and kinds[1].count == 2 and kinds[2].up == false, "its nearest place, how many, and one that's too easy")
        has(t, lines(kinds[1]), "It needs Herbalism 150, you have 207.")
        has(t, lines(kinds[1]), "until about 250")
        has(t, lines(kinds[1]), "1 of them learned from your own gathering")
        t:eq(#ZG.Nodes({ prof = "Mining", rank = 130, map = 1417 }), 1, "Mining the same way")
    end)
    with(ZG, "Here", function() return { { name = "Strider", lo = 30, hi = 31, points = { at(40) } }, { name = "Bear", lo = 33, hi = 33, points = { at(5) } } }, 0 end, function()
    with(ns.db, "dropLog", { ["Strider"] = { g = "Skinning", s = 11, k = { [2319] = 9 } } }, function()
    with(ns.services, "Scan", function() end, function()
    with(ns.skinLog, "Skill", function() return 200, 300, false, 0 end, function()
        local kinds = ZG.Finish("Skinning", ZG.Hides({ prof = "Skinning", rank = 200, zone = 1417, level = 38 }), ME)
        t:eq(#kinds, 2, "the one skinned, and a line for the ones not tried")
        t:eq(kinds[1].name, "Strider 30-31", "its levels")
        t:eq(kinds[1].key, "gather:Skinning:Strider", "its key on the map")
        t:ok(kinds[1].up == true, "45 over what it needs: still a point at times")
        has(t, lines(kinds[1]), "needs 155, you have 200")
        has(t, lines(kinds[1]), "the first game's rule", "and says that's a rule, not the game's word")
        t:ok(kinds[2].apart and kinds[2].name == "Not tried yet: 1 kind of beast", "last, the ones not tried: " .. kinds[2].name)
        has(t, lines(kinds[2]), "Bear 33")
        has(t, lines(kinds[2]), "can't say if you can", "nothing claimed about them")
    end) end) end) end)
    with(ns.db, "fishSpots", {}, function()
        local kinds, _, note = ZG.Fish({ prof = "Fishing", rank = 123, zone = 1417 })
        has(t, note, "needs 130", "the water asks for more than you have")
        t:ok(#kinds > 0 and kinds[1].up == false, "its fish are listed all the same")
        has(t, lines(kinds[1]), "the first game's records")
        has(t, lines(kinds[1]), "Flow knows no place to fish in this zone yet")
        _, _, note = ZG.Fish({ prof = "Fishing", rank = 140, zone = 1417 })
        t:eq(note, nil, "enough skill: nothing to say")
        t:eq(#ZG.Fish({ prof = "Fishing", rank = 140, zone = -5 }), 0, "a place with no water known")
    end)
    -- Every profession of yours, and only those.
    local mine = ZG.Mine(function(prof) if prof == "Skinning" then return 232, 300 elseif prof == "Mining" then return 0, 0, true end end)
    t:ok(#mine == 2 and mine[1].prof == "Mining" and mine[2].prof == "Skinning" and mine[1].unsure, "the ones you have, in order")
    -- Many places: spread out, not the first ones.
    local pts = {}
    for i = 1, 600 do pts[i] = at(i * 50) end
    local thin = ZG.Thin(pts, 40, 100)
    t:ok(#thin == 100 and thin[100].wx > 29000, "600 places: 100 of them, from end to end")
    t:eq(#ZG.Thin({ at(1), at(5), at(300) }, 40, 100), 2, "two side by side are one on the map")
end)

ns:Register("test", "professions here: the lines' words, and how many kinds fit", function(t)
    local PD = ns.profDrawer
    local all = here()
    local text, d = PD.RowWords(all[1])
    t:eq(text, "Herbalism 207: Liferoot, Goldthorn", "the ones that raise your skill, nearest first")
    t:eq(d, 90, "the yards to the nearest of them")
    text, d = PD.RowWords(all[2])
    t:eq(text, "Skinning 232: Highland Strider 30-31, Highland Fleshstalker 36-37", "the beasts you've skinned")
    t:eq(d, 400, "not the nearer one you haven't tried")
    text, d = PD.RowWords(all[3])
    t:ok(text == "Fishing 123: the water here needs 130" and d == nil, "a skill too low says so: " .. text)
    t:eq(PD.RowWords({ prof = "Skinning", rank = 0, unsure = true, kinds = { { apart = true, name = "Not tried yet: 2 kinds of beast", d = 5 } } }), "Skinning: not tried yet: 2 kinds of beast", "none skinned, a skill the game hides")
    has(t, PD.HeadWords(all[2]), "Skinning 232/300: 2 kinds in this zone")
    has(t, PD.HeadWords({ prof = "Herbalism", rank = 225, max = 225, kinds = { {} } }), "your cap: train first")
    has(t, (PD.KindWords({ name = "Liferoot", up = true, d = 90 })), "+skill", "words, not only a colour")
    t:ok(not (PD.KindWords({ name = "Liferoot", up = true, d = 90 }, true)):find("+skill", 1, true), "none at your cap")
    t:eq(select(2, PD.KindWords({ name = "Liferoot", d = 90.4 })), "90 yd", "its yards")
    t:eq(select(2, PD.KindWords({ name = "Strider", right = "Medium Leather", d = 90 })), "Medium Leather", "or what it gives")
    t:eq(PD.Fit(5, 20), 5, "room for all")
    local n, more = PD.Fit(20, 40)
    t:ok(n == PD.MOST - 1 and n + more == 20, "too many: the last line says how many more")
    for _, room in ipairs({ 0, 4, 10 }) do
        n = PD.Fit(20, room)
        t:ok(n >= 1 and n + 2 <= math.max(room, PD.LEAST + 1), "inside the room there is: " .. room)
    end
    t:ok(PD.Fit(20, 12, true) < PD.Fit(20, 12), "kept open: room left for steps")
end)

ns:Register("test", "router: your professions' lines stand under your waypoint's, and a drawer kept open moves the steps down", function(t)
    local M = ns.mapOverlay
    for _, on in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
        for n = 0, 4 do
            local h = M.HeadLayout(13, on[1], on[2], n)
            local y = -(M.TITLE_TOP + 13)
            local all = { h.wp or false, h.prof or false }
            for i = 1, n do all[#all + 1] = h.gather[i] end
            all[#all + 1] = h.rows
            for _, top in ipairs(all) do
                if top then t:ok(top <= y, "each under the one above"); y = top - (M.ROW_H - 2) end
            end
            if n == 0 then t:eq(h.rows, M.HeadLayout(13, on[1], on[2]).rows, "none: as it was") end
            if n > 0 then
                t:eq(h.drawer, h.rows, "the drawer opens over the steps")
                t:eq(M.HeadLayout(13, on[1], on[2], n, 90).rows, h.rows - 90, "kept open: the steps under it")
            end
        end
    end
end)

-- The Router with the test's professions, its own timers and no map drawn. fn(q, rows, drawer())
local function router(t, fn)
    local HL, M, PD, ZG = ns.hoverList, ns.mapOverlay, ns.profDrawer, ns.zoneGather
    local nav, was, q, all = ns.db.nav, M._HoverKey(), timers(), here()
    HL.Flush()
    with(nav, "mapListCollapsed", false, function()
    with(nav, "profRows", true, function()
    with(nav, "profPinned", nil, function()
    with(HL, "After", q.After, function()
    with(M, "Redraw", function() end, function()
    with(M, "MapOpen", function() return false end, function()
    with(ns.nav, "ProfShow", function() return "minimap" end, function()
    with(ns.nav, "profChoice", nil, function()
    with(ns.nearby, "NearYou", function() return {} end, function()
    with(ns.nearby, "Spots", function() return {} end, function()
    with(ns.nav, "PlayerPos", function() return ME end, function()
    with(ZG, "Now", function() return all end, function()
        M._updateList()
        local rows, d = PD._Frames()
        if d then d:Hide() end
        PD._st.open, PD._st.over = nil, nil
        fn(q, rows, function() return (select(2, PD._Frames())) end, all)
        nav.profPinned = nil
        PD._st.open, PD._st.over, PD._st.gen = nil, nil, PD._st.gen + 1
        M:Focus(nil, 0)
        M.HoverClear()
    end) end) end) end) end) end) end) end) end) end) end) end)
    HL.Flush()
    M.Hover(was)
    M._updateList()
    if not M.MapOpen() then _G.FlowMapRoute:Hide() end
    GameTooltip:Hide()
end
local function script(t, r, name, ...)
    local ok, err = pcall(r:GetScript(name), r, ...)
    t:ok(ok, name .. " runs: " .. tostring(err))
end
local function open(d) return d ~= nil and d:IsShown() and true or false end

ns:Register("test", "hover list: resting on a profession opens its drawer over the steps, and leaving closes it", function(t)
    local M, PD = ns.mapOverlay, ns.profDrawer
    router(t, function(q, rows, drawer)
        local herbs, skins = rows[1], rows[2]
        t:ok(herbs:IsShown() and skins:IsShown() and rows[3]:IsShown(), "a line for each profession you have")
        t:ok(not open(drawer()), "closed until you point at one")
        local _, _, _, _, top = M._ListRows()[1]:GetPoint(1)
        script(t, skins, "OnEnter")
        t:eq(M._HoverKey(), "gather:Skinning", "at once: every place to skin is lit on the map")
        t:eq(#M._OffStop().goal.points, 5, "the beasts you've skinned, not the ones not tried")
        t:eq(M._OffStop().point.wx, 400, "named at the nearest")
        t:ok(not open(drawer()), "passing over it opens nothing")
        q.Run()
        local d = drawer()
        t:ok(open(d), "resting there does")
        has(t, d.head:GetText(), "Skinning 232/300", "with its profession's name")
        t:ok(d.lines[1].kind.id == "Highland Fleshstalker" and d.lines[2].kind.id == "Highland Strider" and d.lines[3].kind.apart, "the best for your skill first, the ones not tried last")
        t:ok(d:GetFrameLevel() > M._ListRows()[1]:GetFrameLevel() + 3, "over the steps")
        local _, _, _, _, same = M._ListRows()[1]:GetPoint(1)
        t:eq(same, top, "which stay where they were")
        -- Into the drawer, past the line between.
        script(t, skins, "OnLeave")
        script(t, rows[3], "OnEnter")
        t:eq(M._HoverKey(), "gather:Skinning", "past another profession's line: nothing changes")
        script(t, rows[3], "OnLeave")
        local strider = d.lines[2]
        script(t, strider, "OnEnter")
        q.Run()
        t:ok(open(d) and d.lines[2].kind.id == "Highland Strider", "in the drawer: still open, still Skinning's")
        t:eq(M._HoverKey(), "gather:Skinning:Highland Strider", "a kind: only its places")
        t:eq(#M._OffStop().goal.points, 3, "all of them")
        t:ok(ns.areaColors.Of(M._OffStop().goal) ~= nil and M._OffStop().goal.fill ~= nil, "with a colour and a tooltip of its own")
        script(t, strider, "OnLeave")
        t:ok(open(d), "just left: not yet")
        q.Run()
        t:ok(not open(d), "gone: closed")
        t:ok(M._HoverKey() == nil and M._OffStop() == nil, "and the map as it was")
        -- Resting on another line with a drawer open: that one's.
        script(t, skins, "OnEnter"); q.Run(); script(t, skins, "OnLeave")
        script(t, herbs, "OnEnter"); q.Run()
        has(t, d.head:GetText(), "Herbalism 207/225", "resting on the next: its own")
        script(t, herbs, "OnLeave"); q.Run()
        -- A line with nowhere to show lights nothing.
        script(t, rows[3], "OnEnter")
        t:eq(M._HoverKey(), nil, "no place known: nothing lit")
        script(t, rows[3], "OnLeave"); q.Run()
        -- The Router closing takes it along.
        script(t, skins, "OnEnter"); q.Run()
        d:Hide()
        script(t, d, "OnHide")   -- (the game tells it only while it can be seen, and the map may be closed here)
        t:eq(PD.Shown(), nil, "closed with the map: it doesn't open by itself next time")
    end)
end)

ns:Register("test", "click: a profession's line keeps its drawer open, a kind stays on the map, right-click opens the menu", function(t)
    local M, PD = ns.mapOverlay, ns.profDrawer
    router(t, function(q, rows, drawer)
        local skins = rows[2]
        local _, _, _, _, top = M._ListRows()[1]:GetPoint(1)
        script(t, skins, "OnEnter")
        script(t, skins, "OnClick", "LeftButton")
        local d = drawer()
        t:ok(open(d), "a click opens it at once")
        local _, _, _, _, now = M._ListRows()[1]:GetPoint(1)
        t:near(now, top - d:GetHeight(), 0.5, "and the steps move down under it")
        script(t, skins, "OnLeave"); q.Run()
        t:ok(open(d), "leaving doesn't close it")
        script(t, rows[1], "OnEnter"); q.Run()
        has(t, d.head:GetText(), "Herbalism", "pointing at another shows that one's")
        script(t, rows[1], "OnLeave"); q.Run()
        has(t, d.head:GetText(), "Skinning", "and it comes back after")
        -- A kind, clicked: held; and still there after pointing at another.
        local one, two = d.lines[1], d.lines[2]
        script(t, one, "OnEnter")
        script(t, one, "OnClick", "LeftButton")
        t:eq(M._PointedKey(), "gather:Skinning:Highland Fleshstalker", "a kind clicked stays on the map")
        script(t, one, "OnLeave"); script(t, two, "OnEnter")
        t:eq(M._HoverKey(), "gather:Skinning:Highland Strider", "pointing at another shows that")
        script(t, two, "OnLeave"); q.Run()
        t:ok(M._OffStop() and M._OffStop().goal.key == "gather:Skinning:Highland Fleshstalker", "and goes back to the one you clicked")
        t:ok(M.NodeClick(M._OffStop().goal, "LeftButton"), "a click on its mark opens no step")
        local menus = 0
        with(ns.nav, "OpenProfMenu", function() menus = menus + 1 end, function()
            script(t, skins, "OnClick", "RightButton")
            script(t, one, "OnClick", "RightButton")
        end)
        t:eq(menus, 2, "right-click: how profession steps show")
        t:ok(open(d), "which leaves the drawer as it is")
        script(t, skins, "OnClick", "LeftButton")
        t:ok(not open(d), "a second click closes it")
        local _, _, _, _, back = M._ListRows()[1]:GetPoint(1)
        t:eq(back, top, "and the steps go back up")
        -- Its switch.
        PD.Set(false)
        t:ok(not rows[1]:IsShown() and not rows[2]:IsShown() and not PD.Has("Herbalism"), "off: no lines")
        PD.Set(true)
        t:ok(rows[1]:IsShown(), "on: back")
    end)
end)

ns:Register("test", "professions: a line's tooltip and a kind's say what, how far and what a click does", function(t)
    local PD, all = ns.profDrawer, here()
    local function words(fn)
        local out = {}
        fn({ AddLine = function(_, s) out[#out + 1] = s end })
        return table.concat(out, "\n")
    end
    local k = all[2].kinds[2]
    k.lines = { { "You've skinned 11:" } }
    with(ns.mapOverlay, "OffShownMap", function() return true end, function()
        local s = words(function(tt) PD.FillKind(tt, k, true) end)
        has(t, s, "Highland Strider 30-31")
        has(t, s, "The nearest is 400 yd away.")
        has(t, s, "not on the map you have open")
        has(t, s, "Click: keep it on the map a while.")
    end)
    t:ok(not words(function(tt) PD.FillKind(tt, all[3].kinds[1], true) end):find("Click", 1, true), "no place known: no click offered")
    local s = words(function(tt) PD.FillProf(tt, all[2], "Click: keep the list open.") end)
    has(t, s, "Highland Strider 30-31")
    has(t, s, "Medium Leather")
    t:eq(PD.KindStop(all[3].kinds[1]), nil, "and nothing for the map")
    -- The herbs keep what their line did: the nearest that raises your skill, and the kinds near it.
    local M, NB = ns.mapOverlay, ns.nearby
    local function s2(name, prof, skill, x) return { name = name, prof = prof, skill = skill, cont = 1, wx = x, wy = 0, map = 1417 } end
    with(ns.nav, "PlayerPos", function() return ME end, function()
    with(ns.nav, "ProfShow", function() return "minimap" end, function()
    with(ns.nav, "profChoice", nil, function()
    with(ns.zoneGather, "Now", function() return all end, function()
    with(NB, "NearYou", function() return { { d = 30, spot = s2("Iron Deposit", "Mining", 175, 30) } } end, function()
    with(NB, "Spots", function() return { s2("Iron Deposit", "Mining", 175, 30), s2("Liferoot", "Herbalism", 150, 90), s2("Goldthorn", "Herbalism", 170, 200) } end, function()
        local T, list = PD.Target("Herbalism")
        t:ok(T and T.spot.name == "Liferoot" and not T.pointer, "a vein is nearer, but this line is the herbs'")
        t:eq(#ns.profTarget.Stop(T, list).goal.points, 2, "and so are its places")
        t:eq(PD.Target("Skinning"), nil, "beasts aren't one spot to go to")
    end) end) end) end) end) end)
    M.HoverClear()
end)
