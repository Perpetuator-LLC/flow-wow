-- Self-tests for the quests offered beside you that aren't steps (Modules/Quests/OffRoute.lua), a zone just
-- picked putting its quests on the route, and the pickups gathered over several frames (26.52.17).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local with = ns.tests.With

-- A quest you could take: level 29 at 36, its zone picked, nothing in the way.
local function facts(more)
    local f = { level = 29, myLevel = 36, above = 2, floor = 32, lowOn = true, newOn = true, known = true, giver = true,
                zoneOn = true, zoneName = "Mulgore", looked = true, doable = true }
    for k, v in pairs(more or {}) do f[k] = v end
    return f
end
local function code(more)
    local r = ns.offRoute.Reason(facts(more))
    return r and r.code or nil, r and r.quiet or false
end

ns:Register("test", "offered quests: why one isn't a step, and what changes it", function(t)
    local OR = ns.offRoute
    t:eq(code({ step = true }), nil, "a step: no reason")
    local r = OR.Reason(facts({ zoneOn = false }))
    t:eq(r and r.code, "zone", "its zone isn't picked")
    t:eq(OR.Words(r), "Mulgore isn't one of your zones (/flow zones on Mulgore)", "said with what to type")
    r = OR.Reason(facts({ level = 40 }))
    t:eq(r and r.code, "level", "four above you, and Quest levels takes two")
    t:ok((OR.Words(r) or ""):find("4 levels above yours", 1, true) ~= nil, "in words: " .. tostring(OR.Words(r)))
    t:eq(code({ level = 38 }), nil, "two above is within it: one for the route")
    t:eq(code({ lowOn = false }), "low", "low-level quests off")
    t:eq(code({ lowOn = false, level = 33 }), nil, "but not one near your level")
    t:eq(code({ known = false }), "unknown", "not in the quest data")
    t:eq(code({ giver = false }), "place", "no place for its giver")
    t:eq(code({ logFull = true }), "full", "the quest log is full")
    t:eq(code({ held = "after another step" }), "held", "a step that waits")
    t:eq(code({ run = "Razorfen Downs" }), "run", "a dungeon run's")
    t:eq(code({ bgOff = true }), "battleground", "a battleground's, with those off your route (26.52.84)")
    t:ok((OR.Words(OR.Reason(facts({ bgOff = true }))) or ""):find("Battlegrounds", 1, true) ~= nil, "naming the tick")
    t:eq(code({ cityQuest = true }), "city", "a city's")
    t:eq(code({ looked = false }), "zoneNotLooked", "its zone wasn't looked through")
    t:eq(code({ after = "Part One" }), "after", "an earlier part first")
    t:eq(OR.Words(OR.Reason(facts({ after = "Part One", afterWhy = "little out of your way" }))),
        "it comes after Part One, which you can do first: little out of your way", "and why that one goes first")
    t:eq(code({ doable = false }), "questie", "Questie's word")
    t:eq(code({ why = "needs", whyText = "after Part One" }), "data:needs", "offered though the quest data says no")
    -- What you chose yourself says nothing.
    for _, own in ipairs({ { profs = true }, { hidden = true }, { custom = true }, { repeatable = true }, { newOn = false, lowOn = false },
                           { zoneOn = false, declined = true }, { reading = true }, { runOnly = true }, { party = true } }) do
        local c, quiet = code(own)
        t:ok(c ~= nil and quiet == true, tostring(c) .. ": kept, not said")
    end
    t:eq(OR.Reason(facts()), nil, "nothing against it: one for the route (26.53.69: \"Flow can't say why\" is no answer)")
end)

ns:Register("test", "offered quests: one line when you open it, once a quest", function(t)
    local OR = ns.offRoute
    local r = OR.Reason(facts({ zoneOn = false }))
    t:eq(OR.Say(987654001, "Test Quest", 29, r, {}), "Test Quest (level 29) isn't on your route: Mulgore isn't one of your zones (/flow zones on Mulgore).", "the line")
    t:eq(OR.Say(987654001, "Test Quest", 29, r, { [987654001] = true }), nil, "said before: nothing")
    t:eq(OR.Say(987654001, "Test Quest", 29, nil, {}), nil, "a step: nothing")
    t:eq(OR.Say(987654001, "Test Quest", 29, OR.Reason(facts({ hidden = true })), {}), nil, "one you skipped: nothing")
    t:eq(OR.Reason(facts({ hidden = true })).words, "you skipped it", "asked, it says so")
    t:eq(OR.FixWords({ unhide = "pickup:1" }), "to clear the skip", "and what a click does")
    local low = OR.Reason(facts({ lowOn = false }))
    t:ok(OR.Say(987654001, "Test Quest", 29, low, {}) ~= nil, "a low-level one: said")
    t:eq(OR.Say(987654002, "Another", 29, low, { low = true }), nil, "but not again for the next low-level one")
    -- Kept: one entry a quest, the oldest out.
    local list = {}
    for i = 1, 4 do OR.Keep(list, { id = i, t = "Q" .. i, lv = 29, npc = "Test Giver", code = "zone", words = "w", at = 1000 }, 3) end
    t:ok(#list == 3 and list[1].id == 2, "the oldest goes")
    OR.Keep(list, { id = 2, t = "Q2", lv = 29, npc = "Test Giver", code = "zone", words = "w", at = 1000 }, 3)
    t:ok(#list == 3 and list[3].id == 2 and list[3].n == 2, "seen again: one entry, counted")
    local line = OR.Line({ id = 2, t = "Q2", lv = 29, npc = "Test Giver", zone = "Mulgore", x = 0.33, y = 0.215, code = "zone", words = "w" })
    t:eq(line, "2 Q2 (level 29) from Test Giver at Mulgore 33.0, 21.5: [zone] w", "a line of the diagnostics")
    t:ok(pcall(OR.Facts, 987654001, { level = 29 }), "the game's facts for a quest nobody knows: no error")
    t:ok(pcall(OR.Lines), "the diagnostics' lines")
end)

ns:Register("test", "click: a zone ticked is looked through at once, and its quests come onto the route", function(t)
    local N, Q = ns.nav, ns.quests
    -- Pure: a zone picked counts, though you've no quest there and aren't in it.
    local zones = Q.PickupZones({}, {}, function() return nil end, 141, nil, { [215] = true })
    t:ok(zones[141] and zones[215], "where you stand, and the zone you picked")
    t:ok(Q.InPickupZone({ zoneId = 215 }, zones), "its quests count")
    t:ok(Q.NotLooked({ [215] = true }, { [141] = true }), "picked and not looked through: a look is wanted")
    t:ok(not Q.NotLooked({ [215] = true }, { [215] = true }) and not Q.NotLooked({}, nil), "looked through already, or none picked: not")
    -- The tick itself, as a click on the Zones list does it. (987654: no such zone.)
    local zone, wasOn, wasPick, wasDirty = 987654, ns.db.nav.zonesOn, N.zonePick, N.planDirty
    local looked, asked = 0, nil
    local items = N.EveryZoneItems({ { zone = zone, name = "Test Zone", cont = 1, quests = 3, min = 5, max = 9 } }, 1, N.ZoneOn, nil)
    local tick
    for _, it in ipairs(items) do if it.every == zone then tick = it end end
    t:ok(tick and type(tick.func) == "function", "the zone has a tick")
    ns.db.nav.zonesOn = { [1] = true }
    local ok, err = pcall(function()
        with(Q, "ZonesPicked", function() looked = looked + 1 end, function()
        with(N, "RequestCollect", function(why) asked = why end, function()
        with(ns.zoneNotice, "Check", function() end, function()
            if tick then tick.func(); tick.refresh(tick) end
        end) end) end)
        t:ok(ns.db.nav.zonesOn[zone] == true and tick.checked == true, "ticked: one of your zones")
        t:eq(looked, 1, "its quests are looked for now")
        t:eq(asked, "a zone picked", "and the route is gathered again")
        t:ok(N.zonePick and N.zonePick.zone == zone, "how long it takes is timed")
    end)
    ns.db.nav.zonesOn, N.zonePick, N.planDirty = wasOn, wasPick, wasDirty
    t:ok(ok, "a click runs" .. (ok and "" or (": " .. tostring(err))))
    -- Pure: when its quests are there.
    local plan = { { goal = { provider = "pickups", z = 5 } }, { goal = { provider = "errands", z = 7 } }, { goal = { provider = "pickups", z = 7 } } }
    local function zoneOf(g) return g.z end
    t:eq(N.PickLanded({ zone = 7, at = 100 }, plan, 102, zoneOf), 1, "one of its quests is on the route")
    t:eq(N.PickLanded({ zone = 8, at = 100 }, plan, 102, zoneOf), nil, "none yet: still waiting")
    t:eq(N.PickLanded({ zone = 8, at = 100 }, plan, 100 + N.PICK_WAIT, zoneOf), 0, "none after a while: said so")
end)

ns:Register("test", "hitches: the quests to pick up are gathered over several frames, to the same steps", function(t)
    local N = ns.nav
    -- Pure: three pieces of 4 ms with 5 ms a frame: two in the first frame, the third in the next.
    local now, order = 0, {}
    local step = N.Sliced(function(pause)
        for i = 1, 3 do
            order[#order + 1] = i
            now = now + 4
            pause(function() order[#order + 1] = "out" end, function() order[#order + 1] = "back" end)
        end
        return { "done" }
    end, 5, function() return now end)
    t:eq(step(), false, "the first frame: not done")
    t:eq(table.concat(order, ","), "1,2,out", "stopped once it had its share, and cleared up for the wait")
    local done, res = step()
    t:ok(done == true and res and res[1] == "done", "the next frame: done, with what it found")
    t:eq(table.concat(order, ","), "1,2,out,back,3", "each piece once, in order")
    local bad = N.Sliced(function() error("boom") end, 5, function() return 0 end)
    t:ok(not pcall(bad), "an error ends it, as in a gathering all in one go")
    -- The real one: the same steps as in one go.
    local def = ns:Get("navGoal", "pickups")
    t:ok(def and type(def.slices) == "function", "the quests to pick up gather in pieces")
    if not (def and def.slices) then return end
    local whole = def.collect() or {}
    local st, n, fin, found, okAll = def.slices(), 0, false, nil, true
    while not fin and n < 200 do
        n = n + 1
        local ok, d, f = pcall(st)
        if not ok then okAll = false break end
        fin, found = d, f
    end
    t:ok(okAll and fin, "the pieces run to the end (" .. n .. " frames)")
    local a, b = {}, {}
    for _, g in ipairs(whole) do a[#a + 1] = tostring(g.key) end
    for _, g in ipairs(found or {}) do b[#b + 1] = tostring(g.key) end
    table.sort(a); table.sort(b)
    t:eq(table.concat(b, "|"), table.concat(a, "|"), "the same steps as gathered whole")
end)
