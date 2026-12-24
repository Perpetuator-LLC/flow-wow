-- Self-tests for Hearthstone suggestions (Modules/Nav/HearthWhere.lua and the step in Modules/Hearth.lua): which inn
-- your hearthstone saves the most travelling at. Same harness as Modules/Tests.lua; everything here is passed in,
-- and what a test touches is put back.
--
-- The world is a few inns at about their real places, straight-line travel, and two crossings. Each old report about
-- the "Set hearthstone" step is a case in it, by its quote.

local _, ns = ...

local with = ns.tests.With

-- key = { continent, x, y }. (The keys are Flow's own inns, so their names, zones and cities are the real ones.)
local AT = {
    thunderbluff = { 1, -1280, 140 }, bloodhoof = { 1, -2350, -370 }, crossroads = { 1, -440, -2650 }, taurajo = { 1, -2370, -1990 },
    freewind = { 1, -5450, -2450 }, orgrimmar = { 1, 1650, -4440 }, sunrock = { 1, 970, 940 }, ratchet = { 1, -980, -3680 },
    auberdine = { 1, 6410, 510 },
    undercity = { 0, 1630, 240 }, tarrenmill = { 0, -30, -940 }, bootybay = { 0, -14450, 460 }, gromgol = { 0, -12400, 160 },
    stormwind = { 0, -8870, 670 }, southshore = { 0, -850, -530 },
}
local HORDE = { "thunderbluff", "bloodhoof", "crossroads", "taurajo", "freewind", "orgrimmar", "sunrock", "ratchet", "undercity", "tarrenmill", "bootybay", "gromgol" }
local ALLIANCE = { "auberdine", "ratchet", "bootybay", "stormwind", "southshore" }
local function spot(key, dx, dy)
    local a = AT[key]
    return { cont = a[1], wx = a[2] + (dx or 0), wy = a[3] + (dy or 0) }
end
local BOATS = {
    { key = "ratchet-bootybay", a = { cont = 1, wx = -990, wy = -3830 }, b = { cont = 0, wx = -14280, wy = 560 } },
    { key = "org-uc", a = { cont = 1, wx = 1320, wy = -4650 }, b = { cont = 0, wx = 2060, wy = 280 } },
}
local function straight(a, b) return { yards = ns.api.Dist(a.wx, a.wy, b.wx, b.wy) } end

-- n quest steps round an inn, 700 yd apart so that each is a place of its own. o: { ready, city, w, far = yards }
local nextQuest = 0
local function steps(list, n, key, o)
    o = o or {}
    for i = 1, n do
        nextQuest = nextQuest + 1
        list[#list + 1] = { key = (700000 + nextQuest) .. (o.ready and ":done" or ":1"), w = o.w or (o.ready and 0.5 or 1), ready = o.ready, city = o.city,
                            pt = spot(key, (o.far or 0) + 500 * ((i % 3) - 1), 700 * (math.floor((i - 1) / 3) - 1)) }
    end
    return list
end
-- The answer W.Look would give. o: { at, home, bind, inns, lands, on, zone, over = { [cont] = spot } }
local function answer(list, o)
    local W = ns.hearthWhere
    local inns = {}
    for _, key in ipairs(o.inns or HORDE) do
        local inn = ns:Get("innkeeper", key)
        if inn then inns[#inns + 1] = { key = key, name = inn.name, town = inn.town, zone = inn.zone, city = inn.city, hub = inn.city or inn.hub, spot = spot(key) } end
    end
    local cost = W.CostFn(o.on or straight, BOATS, o.lands, W.RIDE * 7, 140)
    local places = W.Places(list)
    local m = W.Matrix(inns, places, cost, nil, o.home and AT[o.home] and spot(o.home) or nil)
    local function from(pt)
        local start, reach = {}, {}
        for j, p in ipairs(places) do start[j] = cost(pt, p.pt) end
        for _, inn in ipairs(inns) do reach[inn.key] = cost(pt, inn.spot) end
        return W.Rank(inns, list, places, m, start, reach)
    end
    local me = spot(o.at)
    local now = { sig = "test", at = 0, me = me, home = o.home, bind = o.bind or (o.home and ns:Get("innkeeper", o.home).town) or "Nowhere", steps = list, ranked = from(me), over = {} }
    for cont, pt in pairs(o.over or {}) do now.over[cont] = from(pt) end
    return now
end
-- What the step would be, standing at o.at's inn. o also: { accepted = true: a quest taken here has an objective
-- round it, off = the zones ticked leave this one out, promised, passed, offered }. -> the inn's key or nil, why, now
local function choose(list, o)
    local W, H, N = ns.hearthWhere, ns.hearth, ns.nav
    local now = answer(list, o)
    local key, why
    with(W, "now", now, function()
    with(W, "Promised", function(k) return k == o.promised end, function()
    with(H, "AcceptedAt", function(k) return o.accepted == true and k == o.at end, function()
    with(H, "offered", o.offered, function()
    with(ns.db.hearth, "passed", o.passed, function()
    with(ns.db.hearth, "binds", nil, function()
    with(N, "ZoneOf", function() return o.off and 1 or nil end, function()
    with(N, "ZoneOn", function() return not o.off end, function()
        local best
        best, why = H.Choose(ns:Get("innkeeper", o.at).zone, now, "zones")
        key = best and best.e.key or nil
    end) end) end) end) end) end) end) end)
    return key, why, now
end

ns:Register("test", "hearthstone: every old report about the step, by weighing the two homes", function(t)
    local key, why
    -- 0.35.212: "I'm questing in the Crossroads and just came to Orgrimmar for a dungeon; it tells me to set my hearth
    -- here and I don't think I should."
    key, why = choose(steps(steps({}, 8, "crossroads"), 1, "orgrimmar"), { at = "orgrimmar", home = "crossroads", accepted = true })
    t:ok(key == nil, "0.35.212, Orgrimmar for a dungeon: the Crossroads stays your home (" .. tostring(why) .. ")")
    -- 0.35.379: "Undercity is turned off in my zones ... I'm just coming through for Trial of the Sea Lion."
    local round = steps({}, 9, "undercity", { far = 900 })
    key, why = choose(round, { at = "undercity", home = "crossroads", accepted = true, off = true })
    t:ok(key == nil and tostring(why):find("isn't one of your zones", 1, true) ~= nil, "0.35.379, a zone that's off: no step (" .. tostring(why) .. ")")
    -- 0.35.392: only once you've taken a quest there to do round it.
    round = steps({}, 4, "crossroads")
    key, why = choose(round, { at = "crossroads", home = "freewind" })
    t:ok(key == nil and tostring(why):find("passing through", 1, true) ~= nil, "0.35.392, four steps round it, none taken here: passing through (" .. tostring(why) .. ")")
    t:eq(choose(round, { at = "crossroads", home = "freewind", accepted = true }), "crossroads", "and with one taken here to do round it: offered")
    t:eq(choose(steps({}, 6, "crossroads"), { at = "crossroads", home = "freewind" }), "crossroads", "six to quest at round it, wherever you took them: offered")
    -- 0.35.425: "we're just turning in quests ... hearthing back there would be ideal. So setting my hearth in
    -- Crossroads is not ideal."
    key, why = choose(steps(steps({}, 5, "taurajo"), 4, "crossroads", { ready = true }), { at = "crossroads", home = "taurajo", accepted = true })
    t:ok(key == nil, "0.35.425, the Crossroads for hand-ins: Camp Taurajo stays (" .. tostring(why) .. ")")
    -- 0.35.520: "I'm in Undercity ... and now it's telling me to set my hearthstone": every step in Stonetalon.
    key, why = choose(steps(steps({}, 8, "sunrock"), 1, "undercity"), { at = "undercity", home = "sunrock", accepted = true })
    t:ok(key == nil, "0.35.520, your quests are across the sea by your home: it stays (" .. tostring(why) .. ")")
    -- 0.35.776: "we're just turning in these quests and we're out of here": hand-ins, a dungeon's quest, the rest in
    -- Tarren Mill and Kalimdor.
    key, why = choose(steps(steps(steps({}, 4, "undercity", { ready = true }), 3, "tarrenmill"), 6, "freewind"), { at = "undercity", home = "freewind", accepted = true })
    t:ok(key == nil, "0.35.776, hand-ins at the Undercity: no step (" .. tostring(why) .. ")")
    -- 0.35.777: "it's kind of weird to quest in a city".
    key, why = choose(steps(steps({}, 6, "undercity", { city = true }), 2, "undercity", { far = 1500 }), { at = "undercity", home = "freewind", accepted = true })
    t:ok(key == nil and tostring(why):find("outside the city", 1, true) ~= nil, "0.35.777, errands inside the city: no step (" .. tostring(why) .. ")")
    t:eq(choose(steps({}, 7, "undercity", { far = 1200 }), { at = "undercity", home = "freewind", accepted = true }), "undercity", "questing round the city: offered")
    key, why = choose(steps(steps({}, 5, "undercity", { far = 1200 }), 14, "freewind"), { at = "undercity", home = "freewind", accepted = true })
    t:ok(key == nil, "0.35.777, a lot more left to do back home across the sea: your home stays (" .. tostring(why) .. ")")
    -- 0.35.178: a city or hub beats a village next door, never the other way.
    local mul = steps({}, 6, "bloodhoof")
    key = choose(mul, { at = "bloodhoof", home = "thunderbluff", accepted = true })
    t:eq(key, nil, "0.35.178, Bloodhoof Village with your home in Thunder Bluff, close by: keep the city")
    -- Your home already.
    t:eq(choose(mul, { at = "bloodhoof", home = "bloodhoof", accepted = true }), nil, "your home already: none")
end)

ns:Register("test", "hearthstone: an inn your own teleport gives you is worth little (a druid at Thunder Bluff)", function(t)
    -- Six steps round Thunder Bluff and six across the sea: the way back is what the stone would save.
    local function ahead() return steps(steps({}, 6, "thunderbluff", { far = 1000 }), 6, "gromgol") end
    local key = choose(ahead(), { at = "thunderbluff", home = "freewind", accepted = true })
    t:eq(key, "thunderbluff", "a class without a teleport: worth it")
    -- Moonglade's flight master puts a druid down in Thunder Bluff.
    local glade = { cont = 1, wx = 7980, wy = -2500 }
    local function on(a, b)
        if a == glade then return { yards = 300 + ns.api.Dist(-1280, 140, b.wx, b.wy) } end
        return straight(a, b)
    end
    local why, now
    key, why, now = choose(ahead(), { at = "thunderbluff", home = "freewind", accepted = true, lands = { glade }, on = on })
    t:ok(key == nil and tostring(why):find("you get back there without it", 1, true) ~= nil, "a druid: Teleport: Moonglade and the flight do it already (" .. tostring(why) .. ")")
    local W = ns.hearthWhere
    local tb, gg = W.Of(now.ranked, "thunderbluff"), W.Of(now.ranked, "gromgol")
    t:ok(tb and gg and gg.score > tb.score, "and the inn across the sea is the better one")
end)

ns:Register("test", "hearthstone: across the sea, the crossing's card names the inn there (this player's case)", function(t)
    local W, H = ns.hearthWhere, ns.hearth
    -- At Thunder Bluff, home Freewind Post with one step left, the rest in Stranglethorn.
    local list = steps(steps(steps({}, 1, "freewind"), 6, "bootybay"), 2, "gromgol")
    local o = { at = "thunderbluff", home = "freewind", accepted = true, over = { [0] = BOATS[1].b } }
    local key, _, now = choose(list, o)
    t:eq(key, nil, "nothing to set at Thunder Bluff")
    with(W, "now", now, function()
        local e, why = W.ForCrossing(0)
        t:eq(e and e.key, "bootybay", "over there: Booty Bay " .. tostring(why or ""))
        t:eq(select(1, W.ForCrossing(1)), nil, "a crossing that wasn't weighed: nothing")
        if not e then return end
        t:eq(W.CrossingLine(e), string.format("Set your hearthstone in Booty Bay when you get there: %d of your steps are round it.", e.round), "one line")
        -- The hook: the line goes last on the card, the step's others where they were; and the word is kept.
        local note = ns:Get("crossingNote", "hearthstone")
        with(ns.db.hearth, "off", nil, function() with(ns.db.hearth, "promised", nil, function()
            local g = { key = "cross:x", toCont = 0, details = { "first", "second" } }
            local ok, err = pcall(note, { g, { key = "cross:y", toCont = 0 }, { key = "ride:z", details = {} } })
            t:ok(ok, "the hook runs " .. tostring(err or ""))
            t:ok(#g.details == 3 and g.details[1] == "first" and g.details[3]:find("Booty Bay", 1, true) ~= nil, "added at the end")
            t:ok(W.Promised("bootybay") and not W.Promised("undercity"), "and remembered for when you land")
            ns.db.hearth.promised.at = time() - W.PROMISE - 5
            t:ok(not W.Promised("bootybay"), "for a few hours")
        end) end)
        with(ns.db.hearth, "off", true, function()
            local g = { key = "cross:x", toCont = 0, details = {} }
            pcall(note, { g })
            t:eq(#g.details, 0, "suggestions off: no line")
        end)
    end)
    -- Landed: the step keeps the crossing's word though no quest was taken there; without it, passing through.
    local few = steps(steps({}, 1, "freewind"), 4, "bootybay")
    t:eq(choose(few, { at = "bootybay", home = "freewind" }), nil, "four steps round it, nothing taken there: no step")
    t:eq(choose(few, { at = "bootybay", home = "freewind", promised = "bootybay" }), "bootybay", "named on the crossing's card: the step is there")
    -- The other way about, and the other side.
    local org = answer(steps({}, 6, "crossroads"), { at = "undercity", home = "tarrenmill", over = { [1] = spot("orgrimmar") } })
    with(W, "now", org, function()
        t:eq((W.ForCrossing(1)), nil, "landing in Orgrimmar, the steps a long way off round the Crossroads: no line (out of the way)")
    end)
    local ally = answer(steps(steps({}, 1, "auberdine"), 6, "bootybay"), { at = "auberdine", home = "auberdine", inns = ALLIANCE, over = { [0] = BOATS[1].b } })
    with(W, "now", ally, function()
        local e = W.ForCrossing(0)
        t:eq(e and e.key, "bootybay", "an Alliance player on the same boat: Booty Bay as well")
        t:eq(W.Of(ally.ranked, "gromgol"), nil, "and never a Horde inn")
    end)
    t:ok(H.LABEL == "Hearthstone suggestions", "by its name")
end)

ns:Register("test", "hearthstone: the inns weighed are the ones you can use; none known, no word", function(t)
    local W, N = ns.hearthWhere, ns.nav
    -- (P:Points has no place for the other faction's innkeepers, nor for one Flow doesn't know the place of.)
    local function inns(known)
        local out = {}
        W.Forget()
        with(ns.places, "Points", function(_, name) return known[name] and { { map = 1, x = 0.5, y = 0.5 } } or {} end, function()
            with(N, "ToWorld", function() return 0, 10, 20 end, function()
                for _, i in ipairs(W.Inns()) do out[i.key] = i end
            end)
        end)
        W.Forget()
        return out
    end
    local got = inns({ ["Innkeeper Skindle"] = true, ["Innkeeper Allison"] = true })
    t:ok(got.bootybay and got.stormwind and not got.orgrimmar and not got.undercity, "only those with a place for you")
    t:ok(got.bootybay and got.bootybay.hub and got.stormwind and got.stormwind.hub, "Booty Bay is a hub, and so is a city")
    t:eq(next(inns({})), nil, "none known: an empty list")
    local list = steps({}, 5, "bootybay")
    local now = answer(list, { at = "bootybay", home = "freewind", inns = {} })
    t:eq(#now.ranked, 0, "nothing to rank")
    with(W, "now", now, function()
        t:ok(pcall(W.Lines), "the diagnostics' lines build")
        t:eq((W.ForCrossing(0)), nil, "no line on a crossing")
        local ok, best = pcall(ns.hearth.Choose, "Stranglethorn Vale", now, "zones")
        t:ok(ok and best == nil, "and no step")
    end)
    -- A home Flow doesn't know the place of: weighed as nothing, said by its name.
    local lines = W.CardLines({ round = 4, saves = 1400, inn = { town = "Booty Bay", hub = true } }, nil, "Somewhere", 7, function(s) return string.format("~%ds", s) end)
    t:ok(lines[1]:find("4 of your steps ahead are round Booty Bay", 1, true) ~= nil, lines[1])
    t:ok(lines[2]:find("saves about 200s", 1, true) ~= nil, lines[2])
    t:ok(lines[3]:find("Somewhere", 1, true) ~= nil, lines[3])
    lines = W.CardLines({ round = 1, saves = 0, inn = { town = "Tarren Mill" } }, { round = 1, inn = { town = "Freewind Post" } }, "x", 7, tostring)
    t:ok(#lines == 2 and lines[1]:find("1 of your steps ahead is round Tarren Mill.", 1, true) ~= nil, lines[1])
    t:eq(lines[2], "Freewind Post, your home now: 1 step left there.", "what you'd lose")
end)

ns:Register("test", "hearthstone: how a step counts, and a clear lead", function(t)
    local W, H = ns.hearthWhere, ns.hearth
    t:eq(W.Weight({ key = "893:1" }), 1, "an objective")
    t:eq(W.Weight({ key = "893:done", finished = true }), W.READY, "a finished hand-in: half")
    t:eq(W.Weight({ key = "893:done", deps = { "893:1" } }), 1, "a hand-in still to be earned: whole")
    local after = { "cross:1" }
    t:eq(W.Weight({ key = "893:done", deps = after, crossDeps = after, crossBase = false }), W.READY, "one that only comes after the crossing in this plan: still half")
    t:eq(W.Weight({ key = "893:1" }, true), W.LATER, "in a zone you haven't ticked: less")
    t:eq(W.Weight({ key = "train:class" }), nil, "an errand says nothing")
    t:eq(W.Weight({ key = "893:1", optional = true }), nil, "nor does an optional step")
    t:eq(W.Weight({ key = "893:1", blockedBy = "level 40" }), nil, "nor a locked one")
    t:eq(W.Weight({ key = "893:1", blockedBy = "across the sea", awayHeld = true }), 1, "one that only waits for the crossing does")
    local home = { key = "h", score = 100, round = 3, open = 3, saves = 900, inn = { town = "H" } }
    local function here(score, o) return { key = "i", score = score, round = 6, open = 6, saves = 900, inn = o or { town = "I" } } end
    t:ok(not W.Better(here(150), home, {}), "half as good again: not a clear lead")
    t:ok(W.Better(here(200), home, {}) and W.Better(here(10), nil, {}), "twice as good, or no home Flow knows: yes")
    t:ok(W.Better(here(120), home, { promised = true }), "the crossing's card named it: better is enough")
    t:ok(W.Better(here(90, { town = "I", hub = true }), home, { near = 800 }), "a hub next door, about as good: yes")
    t:ok(not W.Better(here(500), { key = "h", score = 100, inn = { town = "H", hub = true } }, { near = 800 }), "a village next door to your hub: no")
    t:ok(not W.Better(nil, home, {}), "an inn that couldn't be weighed: no")
    -- Passed up.
    t:ok(H.PassedUp({ uc = { sig = "1", round = 4 } }, "uc", "1", 5), "passed up, about as many steps round it: not again")
    t:ok(not H.PassedUp({ uc = { sig = "1", round = 4 } }, "uc", "1", 8), "twice as many now: offered again")
    t:ok(not H.PassedUp({ uc = { sig = "1", round = 4 } }, "uc", "2", 4), "other zones ticked: offered again")
    local list = steps({}, 6, "crossroads")
    t:eq(choose(list, { at = "crossroads", home = "freewind", passed = { crossroads = { sig = "zones", round = 6 } } }), nil, "and so the step stays away")
    -- The inn already offered stays while it's right, whatever the order.
    local two = steps(steps({}, 6, "crossroads"), 6, "ratchet")
    local _, _, now = choose(two, { at = "crossroads", home = "freewind" })
    t:ok(#now.ranked >= 2, "two inns to weigh")
    -- A tick moved out of the town errands: off there stays off.
    local function moved(town, off) local s = { hearth = { off = off }, nav = { kinds = { town = town } } } H.OwnTick(s) return s.hearth end
    t:eq(moved(false).off, true, "town errands unticked before: suggestions start off")
    t:eq(moved(nil).off, nil, "as it came: on")
    t:eq(moved(false, false).off, false, "chosen before with /flow hearth on: kept")
    local again = { hearth = { ownTick = true }, nav = { kinds = { town = false } } }
    H.OwnTick(again)
    t:eq(again.hearth.off, nil, "moved over once only")
end)

ns:Register("test", "hearthstone: a piece a frame gives the same answer; a kept answer goes stale when your steps change", function(t)
    local W, N = ns.hearthWhere, ns.nav
    local list = steps(steps(steps({}, 5, "crossroads"), 6, "bootybay"), 4, "undercity")
    local inns = {}
    for _, k in ipairs(HORDE) do inns[#inns + 1] = { key = k, spot = spot(k), town = k } end
    local places = W.Places(list)
    local cost = W.CostFn(straight, BOATS, nil, 1680, 140)
    local whole = W.Matrix(inns, places, cost)
    local clock, frames, done, cut = 0, 0, false, nil
    local go = N.Sliced(function(pause) return W.Matrix(inns, places, cost, pause) end, W.SLICE_MS, function() clock = clock + 0.5 return clock end)
    while not done and frames < 2000 do frames = frames + 1; done, cut = go() end
    t:ok(done and frames > 3, "it took " .. frames .. " frames")
    local same = true
    for j = 1, #places do
        same = same and whole.base[j] == cut.base[j]
        for _, i in ipairs(inns) do same = same and whole.from[i.key][j] == cut.from[i.key][j] end
    end
    t:ok(same, "and the same numbers")
    t:ok(#W.Places(steps(steps(steps({}, 9, "crossroads"), 9, "undercity"), 9, "freewind")) <= W.PLACES + 4, "a long route is weighed by a few places")
    local me = { cont = 1, wx = 0, wy = 0 }
    local sig = W.Sig(list, "Home", 1)
    local kept = { sig = sig, at = 100, me = me }
    t:ok(W.Fresh(kept, sig, 130, me), "nothing changed: kept")
    t:ok(W.Fresh(kept, sig, 130, { cont = 1, wx = 1500, wy = 0 }), "travelling: kept for a minute")
    t:ok(not W.Fresh(kept, sig, 200, { cont = 1, wx = 1500, wy = 0 }), "then asked again")
    t:ok(not W.Fresh(kept, sig, 130, { cont = 0, wx = 0, wy = 0 }), "another continent: asked again")
    t:ok(sig ~= W.Sig(list, "Elsewhere", 1) and sig ~= W.Sig({ list[1] }, "Home", 1), "another home or other steps: another answer")
    -- The route's own source of the step, both ways.
    local def = ns:Get("navGoal", "hearth")
    local ok, res = pcall(def.collect)
    t:ok(ok and (res == nil or type(res) == "table"), "the step's source runs " .. (ok and "" or tostring(res)))
    local okS, slice = pcall(def.slices)
    t:ok(okS and (slice == nil or type(slice) == "function"), "and a piece a frame")
    local n, fin, err = 0, slice == nil, nil
    while not fin and n < 5000 do
        n = n + 1
        local okP, f = pcall(slice)
        if not okP then err = f break end
        fin = f
    end
    t:ok(fin and not err, "to its end " .. tostring(err or ""))
    local okL, lines = pcall(W.Lines)
    t:ok(okL and #lines >= 2, "the diagnostics' section builds " .. (okL and "" or tostring(lines)))
end)

ns:Register("test", "click: Hearthstone suggestions is one setting: the route menu's tick, Flow Settings' and /flow hearth", function(t)
    local H, N, M = ns.hearth, ns.nav, ns.menu
    local off, offered, why = ns.db.hearth.off, H.offered, H.why
    local collects = 0
    local ok, err = pcall(with, N, "Collect", function() collects = collects + 1 end, function()
        ns.db.hearth.off = nil
        t:ok(H.On() and N:Includes("hearth"), "on as it comes")
        t:eq(N.KindOf({ key = "hearth:bootybay", provider = "hearth" }, 36), "hearth", "the step belongs to it, not to the town errands")
        -- The route menu, the way a click does.
        local row
        local items = M.KindItems()
        for _, it in ipairs(items) do if it.kind == "hearth" then row = it end end
        t:ok(row and row.checked and row.tip == H.TIP, "a ticked row in the route menu, with its tip")
        if row then
            t:ok(pcall(row.func) and ns.db.hearth.off == true, "a click turns them off")
            if row.refresh then row.refresh(row) end
            t:ok(not N:Includes("hearth") and not row.checked, "and its tick shows it")
            t:ok(collects > 0, "the route is worked out again at once")
        end
        t:eq(ns:Get("navGoal", "hearth").collect(), nil, "off: no step")
        -- Flow Settings has the same one.
        local def
        for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do if d.label == H.LABEL then def = d end end
        t:ok(def and def.group == "route" and def.topic == "travel.route", "in Finding your way, under the route's subject")
        if def then
            t:eq(def.get(), false, "it shows what the menu set")
            t:ok(pcall(def.set, true) and H.On(), "ticked there: on")
            if row and row.refresh then row.refresh(row) t:ok(row.checked, "and the menu shows it") end
        end
        -- A custom route's tick is the same one.
        ns.focus.SetKind("hearth", false)
        t:ok(not H.On() and not ns.focus.KindOn("hearth"), "a custom route's tick: the same setting")
        with(ns, "Print", function() end, function()
            ns.commands.hearth("on")
            t:ok(H.On(), "/flow hearth on")
            ns.commands.hearth("off")
            t:ok(not H.On() and ns.db.hearth.off == true, "/flow hearth off")
        end)
    end)
    ns.db.hearth.off, H.offered, H.why = off, offered, why
    if not ok then error(err, 0) end
end)
