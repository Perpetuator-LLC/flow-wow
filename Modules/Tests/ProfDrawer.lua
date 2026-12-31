-- Self-tests for your gathering professions at the top of the Flow Router (26.52.108): what each offers in the zone
-- (Crafting/ZoneGather.lua), and their tabs, the drawer and what pointing and clicking do (Nav/ProfDrawer.lua).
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
    local FK = ns.fishSkill   -- (nothing on you, in your bags or for sale: FishSkill.lua's tests have those)
    local function none() return {} end
    FK.Forget()
    with(FK, "On", function() return FK.SumUp(0, {}) end, function() with(FK, "Bag", none, function() with(FK, "Sold", none, function()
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
    end) end) end)
    FK.Forget()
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

ns:Register("test", "professions here: the drawer's words, and how many kinds fit", function(t)
    local PD = ns.profDrawer
    local all = here()
    local text, d = PD.RowWords(all[1])
    t:eq(text, "Herbalism 207/225: Liferoot, Goldthorn", "the ones that raise your skill, nearest first")
    t:eq(d, 90, "the yards to the nearest of them")
    text, d = PD.RowWords(all[2])
    t:eq(text, "Skinning 232/300: Highland Strider 30-31, Highland Fleshstalker 36-37", "the beasts you've skinned")
    t:eq(d, 400, "not the nearer one you haven't tried")
    text, d = PD.RowWords(all[3])
    t:ok(text == "Fishing 123/150: the water here needs 130" and d == nil, "a skill too low says so: " .. text)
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

ns:Register("test", "router: your professions' tabs are one line under your waypoint's, and a drawer kept open moves the steps down", function(t)
    local M = ns.mapOverlay
    for _, on in ipairs({ { false, false }, { true, false }, { false, true }, { true, true } }) do
        local h = M.HeadLayout(13, on[1], on[2], true)
        local y = -(M.TITLE_TOP + 13)
        for _, top in ipairs({ h.wp or false, h.prof or false, h.tabs, h.rows }) do
            if top then t:ok(top <= y, "each under the one above"); y = top - (M.ROW_H - 2) end
        end
        t:eq(h.tabs - h.rows, M.ROW_H, "one line for all of them")
        t:eq(h.drawer, h.rows, "the drawer opens over the steps")
        t:eq(M.HeadLayout(13, on[1], on[2], true, 90).rows, h.rows - 90, "kept open: the steps under it")
        t:eq(M.HeadLayout(13, on[1], on[2], false).tabs, nil, "none: no room taken")
    end
end)

ns:Register("test", "professions: your step first, then a tab each, grey with nothing here", function(t)
    local PD, all = ns.profDrawer, here()
    all[4] = { prof = "Mining", rank = 0, max = 0, unsure = true, kinds = {}, note = "nothing here" }
    all[5] = { prof = "Mining", rank = 5, max = 75, kinds = {}, more = true, note = "still looking" }
    local STEP = { goal = { key = "skill:Cooking", prof = "Cooking", text = "Buy 18 Hot Spices" }, point = at(500), d = 500 }
    with(ns.db.nav, "profRows", true, function()
    with(ns.zoneGather, "Now", function() return all end, function()
    with(ns.nearby, "NearYou", function() return { { d = 20, spot = all[1].kinds[1].points[1].spot } } end, function()
    with(ns.nav, "profChoice", STEP, function()
        with(ns.nav, "ProfShow", function() return "minimap" end, function()
            local tabs = PD.Tabs()
            t:eq(#tabs, 6, "the step and every profession")
            t:ok(tabs[1].key == PD.STEP and tabs[1].name == "Buy 18 Hot Spices" and tabs[1].mark == "!", "the step first, marked as one, though a herb is nearer")
            t:eq(tabs[1].icon, ns.disposition.PROF_ICON.Cooking, "with its profession's icon")
            t:ok(not PD.StepTarget().pointer, "and it doesn't say the pointer goes there: that's on the herb")
            t:ok(tabs[2].name == "Herbalism" and tabs[2].number == 207 and not tabs[2].dim, "a profession: its name and skill")
            t:ok(not tabs[4].dim, "fish known, the skill too low: not grey")
            t:ok(tabs[5].dim and tabs[5].number == nil, "nothing here: grey, and no number for a skill the game hides")
            t:ok(not tabs[6].dim, "still looking: not grey yet")
            t:ok(PD.Covers({ kind = "step" }) and PD.Covers({ kind = "node", spot = { prof = "Herbalism" } }), "the one line of before isn't needed")
            t:ok(not PD.Covers({ kind = "node", spot = { prof = "Enchanting" } }), "but for something with no tab")
        end)
        with(ns.nav, "ProfShow", function() return "route" end, function()
            t:eq(PD.Tabs()[1].key, "Herbalism", "profession steps on the route: no tab for them, they're in the list")
        end)
        with(ns.db.nav, "profRows", false, function() t:ok(#PD.Tabs() == 0 and not PD.Covers({ kind = "step" }), "off: none") end)
    end) end) end) end)
    t:ok(PD.Along(30, 5) and PD.Along(2, 3) and PD.Along(0, 0), "along the row")
    t:ok(not PD.Along(10, -12) and not PD.Along(30, -15) and not PD.Along(0, 9), "down or up through it")
end)

-- The Router with the test's professions, its own timers, a mouse at rest and no map drawn. choice: the profession step.
-- fn(q, tabs, drawer(), mouse): tabs by key; mouse: where it is
local function router(t, fn, choice)
    local mouse = { 0, 0 }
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
    with(ns, "CursorAt", function() return mouse[1], mouse[2] end, function()
    -- (An empty route: the list is filled at each step here, and none of its own steps matter.)
    with(ns.nav, "plan", {}, function()
    with(ns.nav, "blockedGoals", {}, function()
    with(ns.nav, "hiddenGoals", {}, function()
    with(ns.nav, "Goals", function() return {} end, function()
    with(ns.nav, "profChoice", choice, function()
    with(ns.nearby, "NearYou", function() return {} end, function()
    with(ns.nearby, "Spots", function() return {} end, function()
    with(ns.nav, "PlayerPos", function() return ME end, function()
    with(ZG, "Now", function() return all end, function()
        M._updateList()
        local row, d = PD._Frames()
        if d then d:Hide() end
        PD.Forget()
        fn(q, row.tabs, function() return (select(2, PD._Frames())) end, mouse)
        nav.profPinned = nil
        PD.Forget()
        M:Focus(nil, 0)
        M.HoverClear()
    end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end) end)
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
-- The mouse comes to rest: its time on the tab, then the look whether it still moves.
local function rest(q) q.Run(); q.Run() end
local function firstRow() local _, _, _, _, y = ns.mapOverlay._ListRows()[1]:GetPoint(1); return y end
local function open(d) return d ~= nil and d:IsShown() and true or false end

ns:Register("test", "hover list: resting on a profession's tab opens its drawer over the steps, crossing it doesn't, and leaving closes it", function(t)
    local M, PD = ns.mapOverlay, ns.profDrawer
    router(t, function(q, tabs, drawer, mouse)
        local herbs, skins, fish = tabs.Herbalism, tabs.Skinning, tabs.Fishing
        local row = PD._Frames()
        t:ok(herbs:IsShown() and skins:IsShown() and fish:IsShown() and #row.order == 3, "a tab for each profession you have")
        t:ok(row.order[1] == herbs and row.order[3] == fish, "in their order")
        t:ok(not open(drawer()) and not row.close:IsShown(), "closed until you point at one")
        local top = firstRow()
        script(t, skins, "OnEnter")
        t:eq(M._HoverKey(), "gather:Skinning", "at once: every place to skin is lit on the map")
        t:eq(#M._OffStop().goal.points, 5, "the beasts you've skinned, not the ones not tried")
        t:eq(M._OffStop().point.wx, 400, "named at the nearest")
        script(t, skins, "OnLeave"); rest(q); rest(q)
        t:ok(not open(drawer()), "crossing it opens nothing")
        script(t, skins, "OnEnter")
        for i = 1, 4 do q.Run(); mouse[1] = i * 40 end
        t:ok(not open(drawer()), "nor does a slow way along it: the mouse hasn't come to rest")
        rest(q)
        local d = drawer()
        t:ok(open(d) and row.close:IsShown(), "resting there does")
        has(t, d.head:GetText(), "Skinning 232/300: Highland Strider 30-31", "its first line: the profession, its skill, what's here")
        t:eq(d.leg:GetText(), "400 yd", "and how far the nearest is")
        t:ok(d.lines[1].kind.id == "Highland Fleshstalker" and d.lines[2].kind.id == "Highland Strider" and d.lines[3].kind.apart, "the best for your skill first, the ones not tried last")
        t:ok(d:GetFrameLevel() > M._ListRows()[1]:GetFrameLevel() + 3, "over the steps")
        t:eq(firstRow(), top, "which stay where they were")
        t:ok(not skins.line:IsShown(), "pointed at, not kept: no line under its tab")
        -- To the next tab: at once. Down through a tab into the drawer: nothing changes.
        PD.Track(1); mouse[1] = mouse[1] + 30; PD.Track(1)
        script(t, skins, "OnLeave"); script(t, fish, "OnEnter")
        has(t, d.head:GetText(), "Fishing 123/150", "along the row to the next tab: that one's at once")
        t:eq(M._HoverKey(), nil, "no place known: nothing lit")
        t:eq(M.none, "Fishing: any water in this zone; Flow keeps each place you catch something.", "and the map is cleared, with why")
        script(t, fish, "OnLeave"); script(t, skins, "OnEnter")
        has(t, d.head:GetText(), "Skinning", "and back")
        t:eq(M.none, nil, "the map has its places again")
        PD.Track(1); mouse[1], mouse[2] = mouse[1] + 10, mouse[2] - 12
        script(t, skins, "OnLeave"); script(t, fish, "OnEnter")
        t:ok(d.lines[1].kind.id == "Highland Fleshstalker" and M._HoverKey() == "gather:Skinning", "on the way down past a neighbour: still Skinning's")
        script(t, fish, "OnLeave")
        local strider = d.lines[2]
        script(t, strider, "OnEnter"); rest(q)
        t:ok(open(d) and d.lines[2].kind.id == "Highland Strider", "in the drawer: still open, still Skinning's")
        t:eq(M._HoverKey(), "gather:Skinning:Highland Strider", "a kind: only its places")
        t:eq(#M._OffStop().goal.points, 3, "all of them")
        t:ok(ns.areaColors.Of(M._OffStop().goal) ~= nil and M._OffStop().goal.fill ~= nil, "with a colour and a tooltip of its own")
        -- Up out of the drawer through another tab.
        script(t, strider, "OnLeave"); script(t, herbs, "OnEnter")
        has(t, d.head:GetText(), "Skinning", "out of the drawer through another tab: it doesn't flash up")
        script(t, herbs, "OnLeave")
        t:ok(open(d), "just left: not yet")
        q.Run()
        t:ok(not open(d) and not row.close:IsShown(), "gone: closed")
        t:ok(M._HoverKey() == nil and M._OffStop() == nil, "and the map as it was")
        script(t, herbs, "OnEnter")
        t:ok(not open(d), "the next visit waits for a rest again")
        script(t, herbs, "OnLeave"); rest(q)
        -- A fish with no place known: the map is cleared, a click holds nothing, and leaving brings the map back.
        script(t, fish, "OnEnter"); rest(q)
        local cod = d.lines[1]
        script(t, fish, "OnLeave"); script(t, cod, "OnEnter")
        has(t, M.none, "Raw Rockscale Cod: any water in this zone", "a kind with no place the same way")
        script(t, cod, "OnClick", "LeftButton")
        t:eq(M._PointedKey(), nil, "a click on it holds nothing on the map")
        script(t, cod, "OnLeave"); rest(q)
        t:ok(M.none == nil and M._OffStop() == nil, "left: the map as it was")
        -- The Router closing takes it along.
        script(t, skins, "OnEnter"); rest(q)
        d:Hide()
        script(t, d, "OnHide")   -- (the game tells it only while it can be seen, and the map may be closed here)
        t:eq(PD.Shown(), nil, "closed with the map: it doesn't open by itself next time")
    end)
end)

ns:Register("test", "click: a profession's tab keeps its drawer open, another lies over it while pointed at, the - closes it", function(t)
    local PD = ns.profDrawer
    router(t, function(q, tabs, drawer)
        local herbs, skins = tabs.Herbalism, tabs.Skinning
        local row, top = PD._Frames(), firstRow()
        script(t, skins, "OnEnter")
        script(t, skins, "OnClick", "LeftButton")
        local d = drawer()
        t:ok(open(d) and skins.line:IsShown() and not herbs.line:IsShown(), "a click opens it at once, and its tab looks chosen")
        t:eq(ns.db.nav.profPinned, "Skinning", "kept over a reload")
        local under = firstRow()
        t:near(under, top - d:GetHeight(), 0.5, "and the steps move down under it")
        script(t, skins, "OnLeave"); rest(q)
        t:ok(open(d), "leaving doesn't close it")
        script(t, herbs, "OnEnter")
        has(t, d.head:GetText(), "Skinning", "crossing another: nothing changes")
        rest(q)
        has(t, d.head:GetText(), "Herbalism", "resting on another shows that one's")
        t:ok(skins.line:IsShown() and firstRow() == under and d:GetHeight() >= top - under - 0.5, "over the one that's kept, and no step moves")
        script(t, herbs, "OnLeave"); q.Run()
        has(t, d.head:GetText(), "Skinning", "and the kept one comes back after")
        script(t, herbs, "OnEnter"); script(t, herbs, "OnClick", "LeftButton")
        t:ok(herbs.line:IsShown() and not skins.line:IsShown() and ns.db.nav.profPinned == "Herbalism", "a click on another: that one instead")
        local menus = 0
        with(ns.nav, "OpenProfMenu", function() menus = menus + 1 end, function()
            script(t, herbs, "OnClick", "RightButton")
            script(t, d.lines[1], "OnClick", "RightButton")
        end)
        t:ok(menus == 2 and open(d), "right-click: how profession steps show, the drawer as it is")
        script(t, herbs, "OnClick", "LeftButton")
        t:ok(not open(d) and firstRow() == top and ns.db.nav.profPinned == nil, "a second click closes it, and the steps go back up")
        rest(q)
        t:ok(not open(d), "and it stays closed under the mouse")
        script(t, herbs, "OnLeave"); q.Run()
        script(t, skins, "OnClick", "LeftButton")
        script(t, row.close, "OnEnter"); script(t, row.close, "OnClick", "LeftButton")
        t:ok(not open(d) and ns.db.nav.profPinned == nil and not row.close:IsShown() and firstRow() == top, "the - closes whatever is open")
    end)
end)

ns:Register("test", "click: a kind in a profession's drawer stays on the map, and the setting takes the tabs away", function(t)
    local M, PD = ns.mapOverlay, ns.profDrawer
    router(t, function(q, tabs, drawer)
        script(t, tabs.Skinning, "OnClick", "LeftButton")
        local d = drawer()
        local one, two = d.lines[1], d.lines[2]
        script(t, one, "OnEnter")
        script(t, one, "OnClick", "LeftButton")
        t:eq(M._PointedKey(), "gather:Skinning:Highland Fleshstalker", "a kind clicked stays on the map")
        script(t, one, "OnLeave"); script(t, two, "OnEnter")
        t:eq(M._HoverKey(), "gather:Skinning:Highland Strider", "pointing at another shows that")
        script(t, two, "OnLeave"); q.Run()
        t:ok(M._OffStop() and M._OffStop().goal.key == "gather:Skinning:Highland Fleshstalker", "and goes back to the one you clicked")
        t:ok(M.NodeClick(M._OffStop().goal, "LeftButton"), "a click on its mark opens no step")
        local row = PD._Frames()
        PD.Set(false)
        t:ok(not row:IsShown() and not open(d) and not PD.Has("Herbalism"), "off: no tabs, no drawer")
        PD.Set(true)
        t:ok(row:IsShown(), "on: back")
    end)
end)

ns:Register("test", "click: your profession step's tab says what, where and why, and its drawer opens the step", function(t)
    local M, PD = ns.mapOverlay, ns.profDrawer
    local goal = { key = "skill:Cooking", prof = "Cooking", text = "Buy 18 Hot Spices" }
    router(t, function(q, tabs, drawer)
        local step, row, top = tabs[PD.STEP], PD._Frames(), firstRow()
        t:ok(step and step:IsShown() and row.order[1] == step, "first in the row")
        t:ok(not _G.FlowMapRoute.profRow:IsShown(), "and no line of its own any more")
        script(t, step, "OnEnter")
        t:ok(M._HoverKey() == goal.key and M._OffStop().goal == goal, "its place on the map")
        rest(q)
        local d = drawer()
        t:ok(open(d) and firstRow() == top, "resting there opens it, over the steps")
        t:ok(d.head:GetText() == "Buy 18 Hot Spices" and d.leg:GetText() == "500 yd", "what, and how far")
        has(t, d.body:GetText(), "500 yd away")
        has(t, d.body:GetText(), "Click the tab: keep this open.")
        local opened
        with(ns.nav, "OpenStop", function(_, g) opened = g end, function()
            script(t, step, "OnClick", "LeftButton")
            t:ok(opened == nil and ns.db.nav.profPinned == PD.STEP and firstRow() < top, "a click keeps it open, as the others")
            has(t, d.body:GetText(), "Click the tab: close this.")
            script(t, d.lines[1], "OnEnter")
            t:eq(M._HoverKey(), goal.key, "its line keeps the place lit")
            script(t, d.lines[1], "OnClick", "LeftButton")
            t:eq(opened, goal, "and opens the step, as a click on its line did")
            -- (26.53.91) Right under it: the custom route's entry, a click or a Ctrl+click.
            local N, line, held, got = ns.nav, d.lines[2], false, nil
            t:ok(line and line:IsShown() and line.custom, "a second line under it")
            with(N, "CtrlHeld", function() return held end, function()
            with(ns.focus, "OffItem", function() return nil end, function()
            with(N, "CustomAdd", function(clear, add) got = { clear, add } end, function()
                N.CtrlChanged(false)
                has(t, line.text:GetText(), N.CUSTOM_ADD)
                script(t, line, "OnEnter")
                script(t, line, "OnClick", "LeftButton")
                t:ok(got and got[1] == false and type(got[2]) == "function", "a click adds it")
                held = true
                N.CtrlChanged(true)
                has(t, line.text:GetText(), N.CUSTOM_SET)
                script(t, line, "OnClick", "LeftButton")
                t:eq(got[1], true, "with Ctrl held it's set, the route cleared first")
                held = false
                N.CtrlChanged(false)
                has(t, line.text:GetText(), N.CUSTOM_ADD)
            end) end) end)
            local off = 0
            with(ns.focus, "OffItem", function() return { text = ns.focus.OFF, tip = "x", func = function() off = off + 1 end } end, function()
            with(N, "CtrlHeld", function() return false end, function()
                M._updateList()
                has(t, line.text:GetText(), ns.focus.OFF)
                script(t, line, "OnClick", "LeftButton")
                t:eq(off, 1, "on your custom route already: a click takes it off")
            end) end)
            script(t, line, "OnLeave")
        end)
        script(t, d.lines[1], "OnLeave"); q.Run()
        script(t, tabs.Skinning, "OnEnter"); rest(q)
        t:ok(not d.body:IsShown() and d.lines[1].step == nil and not d.lines[1].custom and d.lines[1].kind ~= nil, "another tab: nothing of the step's left in it")
        script(t, tabs.Skinning, "OnLeave"); q.Run()
        ns.nav.profChoice = nil
        M._updateList()
        t:ok(not step:IsShown() and not open(d) and firstRow() == top, "the step done: its tab and drawer go")
    end, { goal = goal, point = at(500), d = 500 })
end)

ns:Register("test", "professions: a kind's tooltip says what, how far and what a click does", function(t)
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
    local s = words(function(tt) PD.FillProf(tt, all[2]) end)
    has(t, s, "Highland Strider 30-31")
    has(t, s, "Medium Leather")
    t:eq(PD.KindStop(all[3].kinds[1]), nil, "and nothing for the map")
    has(t, words(function(tt) PD.FillRest(tt, { all[2].kinds[1] }) end), "Highland", "the kinds with no room for a line are named")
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
