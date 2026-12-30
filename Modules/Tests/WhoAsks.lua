-- Self-tests for 26.53.68: who asks for what isn't decided yet waits for it, and is remembered when the verdicts are
-- forgotten; what was still done in one frame (the zones' list, the quest scans, a map's names) rests on the way.

local _, ns = ...
local with = ns.tests.With
local PJ, P, TU = ns.planJob, ns.perf, ns.turns

-- Work asked for waits in q; step() = one of them. Every rest is one: no share of a frame at all.
local function held(fn)
    local q = {}
    local function put(f) q[#q + 1] = f end
    with(PJ, "stand", true, function() with(P, "SPREAD_MS", -1, function() with(ns, "InFight", function() return false end, function()
        with(TU, "Next", put, function() with(TU, "After", function(_, f) put(f) end, function() with(TU, "Once", function(_, f) put(f) end, function()
            fn(function() local f = table.remove(q, 1); if f then f() return true end return false end, q)
        end) end) end)
    end) end) end)
end

-------------------------------------------------------------------------------
-- The verdicts
-------------------------------------------------------------------------------
-- A bank of `n` made-up things and empty bags, all of it decided. fn(D, count()): count = how many of the bank's were decided
local function banked(n, fn)
    local D, bank, asked = ns.disposition, {}, 0
    for i = 1, n do bank[990000 + i] = 1 end
    with(D, "EachBagItem", function() end, function() with(D, "followers", {}, function()
        with(D, "DecideId", function() asked = asked + 1 end, function() with(ns.db, "bank", { items = bank }, function()
            for _ = 1, 3 do   -- (what somebody still waited for from before: through with it)
                D:Invalidate()
                for _ = 1, 9 do if D.WarmStep(1e6) then break end end
            end
            D.Warmed(true)
            D.WarmStep(1e6)
            asked = 0
            fn(D, function() return asked end)
        end) end)
    end) end)
    D:Invalidate()
end

ns:Register("test", "verdicts: asked for with the bank while they stand forgotten, the bank is decided too, decided before or not", function(t)
    banked(12, function(D, count)
        t:ok(D.Warmed(true) and count() == 0, "all decided, the bank's things too")
        D:Invalidate()
        t:eq(D.Warmed(true), false, "forgotten: not decided")
        D.WarmStep(1e6)
        t:eq(count(), 12, "asked for meanwhile: the bank's twelve")
        t:eq(D.Warmed(true), true, "and then it's all decided")
        D:Invalidate()
        local ran, saw = 0, nil
        t:eq(D.WhenWarm(function() ran = ran + 1; saw = D.Warmed(true) end, true), false, "somebody waits for them")
        D.WarmStep(1e6)
        t:ok(ran == 1 and saw == true and count() == 24, "and has them, the bank's too: " .. count())
    end)
end)

ns:Register("test", "verdicts: nobody asked for the bank since: it isn't decided again, bag change after bag change", function(t)
    banked(12, function(D, count)
        for _ = 1, 3 do
            D:Invalidate()
            t:eq(D.Warmed(), false, "asked for your bags only")
            D.WarmStep(1e6)
        end
        t:eq(count(), 0, "three corpses: none of the bank's")
        t:eq(D.WhenWarm(function() end), true, "your bags are decided")
    end)
end)

ns:Register("test", "verdicts: forgotten again by the last of them, who waits for the bank still gets it", function(t)
    banked(6, function(D)
        local n, saw = 0, nil
        with(D, "DecideId", function() n = n + 1; if n == 6 then D:Invalidate() end end, function()
            D:Invalidate()
            D.WhenWarm(function() saw = n end, true)
            D.WarmStep(1e6)
            t:eq(saw, nil, "forgotten as the sixth was decided: not run yet")
            D.WarmStep(1e6)
            t:eq(saw, 12, "all six again, then it runs")
        end)
    end)
end)

ns:Register("test", "verdicts: a test that forgets them drops its own asking for the bank, not yours", function(t)
    banked(6, function(D, count)
        D:Invalidate()
        D.Warmed(true)          -- you
        D.TestKeep()
        D:Invalidate()
        D.TestBack()
        D.WarmStep(1e6)
        t:eq(count(), 6, "yours: decided after the test")
        D.TestKeep()
        D:Invalidate()
        D.Warmed(true)          -- the test
        D.TestBack()
        D:Invalidate()
        D.WarmStep(1e6)
        t:eq(count(), 6, "the test's: gone with it")
    end)
end)

ns:Register("test", "verdicts: who can't wait any longer has them decided one at a time, again when they're forgotten on the way", function(t)
    banked(5, function(D, count)
        D:Invalidate()
        local rests = 0
        t:eq(D.Settle(function() rests = rests + 1 end, true), true, "all decided")
        t:ok(rests == 5 and count() == 5, "a rest after each: " .. rests)
        rests = 0
        t:eq(D.Settle(function() rests = rests + 1; if rests == 2 then D:Invalidate() end end, true), true, "forgotten at the second")
        t:eq(rests, 10, "so all five once more")
        rests = 0
        t:eq(D.Settle(function() rests = rests + 1; D:Invalidate() end, true), false, "forgotten every time")
        t:eq(rests, 5 * D.ROUNDS, "not for ever")
    end)
end)

-- (26.53.74) 30 Dec 00:35:35: "tidy" in Flow Improvements rested on its way, a bag change forgot the verdicts, and its next line had
-- 66 things decided in one frame, 77 ms.
ns:Register("test", "verdicts: forgotten while work over frames rests, they all stand again when it goes on", function(t)
    banked(5, function(D, count)
        local rests, forget, waited = 0, false, 0
        local rest = D.Resting(function() rests = rests + 1; if forget then forget = false; D:Invalidate() end end, true, function() waited = waited + 1 end)
        rest(); rest()
        t:ok(rests == 2 and count() == 0 and waited == 0, "nothing changed: a rest like any other")
        forget = true
        rest()
        t:ok(count() == 5 and waited == 1, "forgotten during it: the queue gets its time, then all five are decided: " .. count())
        t:eq(rests, 8, "with a rest after each of them")
        rest()
        t:eq(count(), 5, "and not again until something changes")
    end)
end)

ns:Register("test", "verdicts: who decides within a share of the frame isn't put down as one who had them all decided", function(t)
    local D = ns.disposition
    with(D, "spots", {}, function()
        local function ask() for _ = 1, D.SPOT + 1 do D.OnTheSpot(-5, function() return "" end) end return "v" end
        t:eq(D.Paced(ask), "v", "it gives the answer")
        t:eq(next(D.spots), nil, "nobody is named")
        t:ok(not pcall(D.Paced, function() error("x") end), "an error is still one")
        ask()
        t:ok(next(D.spots) ~= nil, "and the next one, without a share, is named")
    end)
end)

ns:Register("test", "advice: a bag change while an advisor rests: its next line finds everything decided", function(t)
    local Adv, D = ns.advisor, ns.disposition
    local ready, order = true, {}
    with(Adv, "later", nil, function() held(function(step)
        with(Adv, "Paint", function() end, function() with(Adv, "MS", -1, function() with(Adv, "READY", 0, function() with(D, "Warmed", function() return ready end, function()
        with(D, "Settle", function(rest) order[#order + 1] = "decided"; rest(); ready = true return true end, function()
        with(Adv, "Collect", function(_, rest) rest(); order[#order + 1] = "first line"; rest(); order[#order + 1] = "next line " .. tostring(ready) return {} end, function()
            Adv.Start()
            local n = 0
            while Adv.Working() and n < 30 do
                step(); n = n + 1
                if #order == 1 then ready = false end   -- (looted while it rests)
            end
            t:eq(table.concat(order, ", "), "first line, decided, next line true", "in that order")
        end) end) end) end) end) end)
    end) end)
end)

ns:Register("test", "leftovers: for work over frames your bags are read a slot at a time", function(t)
    local L, D = ns.leftovers, ns.disposition
    local q = { Source = function() return true end, LogIds = function() return {} end, QuestieGet = function() end }
    local got, rested = "none", 0
    local function rest() rested = rested + 1 end
    with(ns, "quests", q, function() with(D, "Inventory", function(_, breathe) got = breathe return {} end, function()
        L.Now(rest)
        t:ok(got == rest and rested == 1, "it hands its rest on")
        L.Now()
        t:eq(got, nil, "asked at once: in one go, as ever")
    end) end)
end)

ns:Register("test", "bags: the marks' turn comes after a bag change: they wait for the verdicts again", function(t)
    local B, D = ns.bagIcons, ns.disposition
    with(D, "Warmed", function() return false end, function() t:eq(B.NotYet(), true, "forgotten since: not now") end)
    with(D, "Warmed", function() return true end, function() t:eq(B.NotYet(), false, "decided: painted") end)
end)

ns:Register("test", "banker: after a change its lists are drawn once everything is decided, once for several changes", function(t)
    local B, D = ns.banker, ns.disposition
    local waits, fills, hurried = {}, 0, 0
    with(B, "frame", { IsShown = function() return true end }, function() with(B, "Fill", function() fills = fills + 1 end, function()
    with(B, "LookSoon", function() end, function() with(ns.questBags, "Now", function() end, function() with(D, "Hurry", function() hurried = hurried + 1 end, function()
    with(D, "WhenWarm", function(fn, bank) waits[#waits + 1] = bank and fn or nil return false end, function()
        B.SyncNow(); B.SyncNow()
        t:ok(#waits == 1 and fills == 0 and hurried == 1, "two changes: one waits, nothing drawn yet, and it's hurried")
        waits[1]()
        t:eq(fills, 1, "decided: drawn once")
        B.SyncNow()
        t:eq(#waits, 2, "and the next change waits its turn")
        waits[2]()
    end) end) end) end) end) end)
    D:Invalidate()
end)

ns:Register("test", "verdicts: many decided in one frame are put down to the line that asked; the queue's own aren't", function(t)
    local D = ns.disposition
    local stack = [=[
[string "@Interface/AddOns/Flow/Modules/Items/Disposition.lua"]:440: in function 'Decide'
[string "@Interface/AddOns/Flow/Modules/Gear/Some.lua"]:12: in function 'Look']=]
    with(D, "spots", {}, function()
        local function ask(now, n) for _ = 1, n do D.OnTheSpot(now, function() return stack end) end end
        ask(-1, D.SPOT - 1)
        t:eq(next(D.spots), nil, "a few in a frame: nothing")
        ask(-2, D.SPOT + 3)
        ask(-3, D.SPOT)
        local s = D.spots["Some.lua:12"]
        t:ok(s and s.frames == 2 and s.most == D.SPOT + 3, "two frames, the most in one")
        t:ok(D.SpotLines()[1]:find("Some.lua:12 (2 frames, up to " .. (D.SPOT + 3) .. ")", 1, true) ~= nil, "said: " .. D.SpotLines()[1])
    end)
end)

-------------------------------------------------------------------------------
-- Who asks
-------------------------------------------------------------------------------
ns:Register("test", "upgrades: a look waits for the verdicts, several are one, and the slow look stops when they're forgotten", function(t)
    local U, D = ns.upgradeNotice, ns.disposition
    local waits, looks, ready = {}, {}, false
    with(D, "WhenWarm", function(fn) waits[#waits + 1] = fn return false end, function() with(U, "Look", function(why) looks[#looks + 1] = why end, function()
        U.LookSoon("a"); U.LookSoon("b")
        t:ok(#waits == 1 and #looks == 0, "two asked: one waits, none looked")
        waits[1]()
        t:eq(table.concat(looks, " "), "a", "decided: it looks, once")
        U.LookSoon("c")
        t:eq(#waits, 2, "and the next may come")
        waits[2]()
    end) end)
    local again = 0
    with(D, "Warmed", function() return ready end, function() with(D, "Redecide", function() again = again + 1 end, function()
        with(U, "job", { kept = {}, was = {}, i = 1, slots = { { 0, 1, "[A]" }, { 0, 2, "[B]" } } }, function()
            t:ok(U.Step() == false and U.job == nil and again == 0, "forgotten on the way: dropped, nothing decided")
        end)
    end) end)
end)

ns:Register("test", "advice: out of patience, it has what's left decided a thing at a time, before the first advisor asks", function(t)
    local Adv, D = ns.advisor, ns.disposition
    local order = {}
    with(Adv, "later", nil, function() held(function(step)
        with(Adv, "Paint", function() end, function() with(Adv, "MS", -1, function() with(Adv, "READY", 0, function() with(D, "Warmed", function() return false end, function()
        with(D, "Settle", function(rest, bank) for i = 1, 3 do order[#order + 1] = "thing " .. i; rest() end order[#order + 1] = "bank " .. tostring(bank) return true end, function()
        with(Adv, "Collect", function(_, _, wait) wait(); order[#order + 1] = "advisor" return {} end, function()
            Adv.Start()
            local n = 0
            while Adv.Working() and n < 30 do step(); n = n + 1 end
            t:eq(table.concat(order, ", "), "thing 1, thing 2, thing 3, bank true, advisor", "in that order")
            t:ok(n >= 4, "over " .. n .. " frames")
        end) end) end) end) end) end)
    end) end)
end)

ns:Register("test", "route: out of patience, a gathering has your bags decided over frames first, faster when you clicked", function(t)
    local N, D = ns.nav, ns.disposition
    local name, h, begun
    held(function() with(N, "READY", 0, function() with(D, "Warmed", function() return false end, function()
        with(N, "Gatherer", function() begun = true end, function() with(P, "Spread", function(n) name, h = n, {} return h end, function()
            with(N, "gatherHand", nil, function() N._collectSpread() end)
            t:ok(name == D.SETTLE_PERF and not begun and not h.hand, "decided first, no source asked yet")
            with(D, "Hurry", function() end, function() with(N, "gatherHand", true, function() N._collectSpread({ since = GetTime() - 1 }) end) end)
            t:ok(h.hand and h.ms == PJ.HAND_MS, "you clicked: a bigger share")
        end) end)
    end) end) end)
end)

ns:Register("test", "route: your bags change between two of a gathering's sources: the next one waits for the verdicts", function(t)
    local N, D = ns.nav, ns.disposition
    local ready, went, settles = true, {}, 0
    local function go(sure) went[#went + 1] = tostring(sure) end
    held(function(step, q)
        with(D, "Warmed", function() return ready end, function() with(D, "Settle", function(rest) settles = settles + 1; rest() return true end, function()
            local w = {}
            t:eq(N.BagsReady(w, go), true, "all decided: on it goes")
            ready = false
            t:ok(N.BagsReady(w, go) == false and #went == 0 and #q == 1, "forgotten: it waits")
            step()
            t:ok(#went == 1 and settles == 0, "and asks again a frame later")
            w.since = GetTime() - N.READY - 1
            t:eq(N.BagsReady(w, go), false, "waited long enough")
            for _ = 1, 5 do step() end
            t:ok(settles == 1 and went[2] == "true", "decided one at a time, then on it goes, sure")
        end) end)
    end)
    with(PJ, "stand", false, function() with(D, "Warmed", function() return false end, function()
        t:eq(N.BagsReady({}, go), true, "no frames to wait for: at once, as ever")
    end) end)
end)

-------------------------------------------------------------------------------
-- What was done whole in one frame
-------------------------------------------------------------------------------
ns:Register("test", "where next: the zones made up over frames are the ones made up at once", function(t)
    local W, Q, N = ns.whereNext, ns.quests, ns.nav
    local function zones()
        local out = {}
        for i = 1, 4 do
            local z
            for k = 1, 3 + i do z = W.Add(out, 100 + i, { level = 20 + k }, 100 * k) end
            z.list, z.givers, z.spacings = {}, { { i, i }, { 900, 900 } }, { 20 * i }
        end
        return out
    end
    local every = {}
    for i = 1, 4 do every[100 + i] = { zone = 100 + i, ids = { i, 10 + i, 20 + i }, levels = { 20, 21, 22 + i } } end
    local keep = { zones = W.zones, byUi = W.byUi, ofLevel = W.ofLevel, stale = W.stale, said = W.said, every = W.every, everyByUi = W.everyByUi }
    local function said()
        local out = {}
        for i, z in ipairs(W.zones) do out[i] = table.concat({ z.zone, tostring(z.name), z.quests, z.xp, z.places, z.biggest, tostring(z.spacing), tostring(z.gather), tostring(z.ui), tostring(z.suggested) }, ":") end
        local e = {}
        for ui, r in pairs(W.everyByUi) do e[#e + 1] = table.concat({ ui, tostring(r.name), r.quests, r.min, r.max, #r.ids }, ":") end
        table.sort(e)
        return table.concat(out, "\n") .. "\n" .. table.concat(e, "\n")
    end
    with(Q, "UiMapForArea", function(_, area) return area == 104 and 9003 or 9000 + area - 100 end, function() with(Q, "ZoneName", function(_, z) return "zone " .. z end, function()
        with(N, "ZoneOf", function(m) return m end, function() with(N, "ZoneNameOf", function(m) return "map " .. m end, function() with(N, "ToWorld", function() return 1 end, function()
            W._finish(zones()); W.FinishEvery(every)
            local whole = said()
            local rests, h, over = 0, nil, false
            held(function(step)
                h = P.Spread("test", function(breathe)
                    local function rest() rests = rests + 1; breathe() end
                    local ok, err = P.Try(W._finish, zones(), rest)
                    t:ok(ok, "made up with rests " .. tostring(err))
                    P.Try(W.FinishEvery, every, rest)
                end, function() over = true end)
                for _ = 1, 400 do if over or not step() then break end end
            end)
            t:ok(over and h.slices > 8, "over " .. h.slices .. " frames, " .. rests .. " rests")
            t:eq(said(), whole, "the same zones, names, places and counts")
            t:ok(#W.zones == 4 and W.everyByUi[9003].quests == 6, "four zones; two areas on one map are one row: " .. #W.zones .. ", " .. tostring((W.everyByUi[9003] or {}).quests))
        end) end) end)
    end) end)
    for _, k in ipairs({ "zones", "byUi", "ofLevel", "stale", "said", "every", "everyByUi" }) do W[k] = keep[k] end
end)

ns:Register("test", "where next: looking stays 'looking' until the zones are there; what each quest is to you is counted a few a frame", function(t)
    local W, Q = ns.whereNext, ns.quests
    local keep = {}
    local NAMES = { "zones", "byUi", "ofLevel", "stale", "said", "every", "everyByUi", "scanning", "forLevel", "recounting", "countedAt" }
    for _, k in ipairs(NAMES) do keep[k] = W[k] end
    local level = UnitLevel("player")
    local ids = {}
    for i = 1, 6 do ids[i] = 980000 + i end
    local src = { allIds = function() return ids end, get = function(id) return { id = id, name = "Q" .. id, level = level, minLevel = 1, zoneId = 100, raw = {} } end }
    W.scanning, W.recounting, W.zones, W.said = false, false, {}, true
    with(Q, "Source", function() return src end, function() with(Q, "Offered", function() return true end, function() with(ns, "dungeons", nil, function()
        with(ns, "zonesLeft", nil, function() with(Q, "UiMapForArea", function() return nil end, function() with(W, "AskNow", function() return {} end, function()
            with(W, "Kind", function() return "take" end, function() with(W, "FinishEvery", function(e, rest) rest(); W.every = e end, function()
                held(function(step)
                    W.Scan(true)
                    local n, early = 0, false
                    while W.scanning and n < 60 do step(); n = n + 1; if W.scanning and #W.zones == 0 and W.forLevel == level and keep.forLevel ~= level then early = true end end
                    t:ok(n >= 6 and not W.scanning and not early, "a rest after each quest: " .. n .. " frames")
                    t:ok(#W.zones == 1 and W.zones[1].quests == 6 and W.every[100] ~= nil, "then the zone and its six are there")
                    t:ok(W.recounting, "and what they are to you is being counted")
                    n = 0
                    while W.recounting and n < 60 do step(); n = n + 1 end
                    t:ok(n >= 6 and W.zones[1].take == 6, "a rest after each: " .. n .. " frames, six to take")
                end)
            end) end)
        end) end) end)
    end) end) end)
    for _, k in ipairs(NAMES) do W[k] = keep[k] end
end)

ns:Register("test", "quests: the zones you quested in are found over frames, a quest handed in meanwhile or not", function(t)
    local Q = ns.quests
    local done, log = {}, { [50] = true }
    for i = 1, 20 do done[i] = true end
    local n = 0
    local ok, zones = pcall(Q.PickupZones, done, log, function(id) return { zoneId = 1000 + id } end, 7, function()
        n = n + 1
        if n == 5 then wipe(done); for i = 1, 60 do done[i + 100] = true end; log[50] = nil end
    end, { [8] = true })
    t:ok(ok, "no error: " .. tostring(ok or zones))
    t:eq(n, 21, "a rest after each quest")
    local all = ok and zones[1050] and zones[7] and zones[8]
    for i = 1, 20 do all = all and ok and zones[1000 + i] end
    t:ok(all, "every zone of the quests it began with, your own and the picked one")
end)

ns:Register("test", "quests: a continent's maps are read once, the first of a name counts", function(t)
    local Q = ns.quests
    local reads, kept = 0, {}
    local function read() reads = reads + 1 return { { name = "A", mapID = 1 }, { name = "B", mapID = 2 }, { name = "A", mapID = 3 }, { mapID = 4 } } end
    t:eq(Q.MapNames(12, read, kept).A, 1, "the first A")
    t:ok(Q.MapNames(12, read, kept).B == 2 and Q.MapNames(12, read, kept).C == nil, "B, and no C")
    t:eq(reads, 1, "read once")
    Q.MapNames(13, function() return {} end, kept)
    t:eq(kept[13], nil, "nothing there yet: asked again the next time")
end)

ns:Register("test", "turns: work that stands still in a fight goes on after it", function(t)
    local fight, ran = true, 0
    held(function(step, q)
        with(ns, "InFight", function() return fight end, function()
            P.OutOfFights(1)(0, function() ran = ran + 1 end, {})
            step()
            t:ok(ran == 0 and #q == 1, "a fight: it looks again")
            fight = false
            step(); step()
            t:eq(ran, 1, "over: it goes on")
        end)
    end)
end)

ns:Register("test", "diagnostics: a section that was dear while you played isn't taken for cheap by one quick read", function(t)
    local D = ns.diag
    t:eq(D.TookNow(nil, 3), 3, "never read before: as it is")
    t:eq(D.TookNow(5, 40), 40, "dearer now: that")
    t:ok(D.TooLong(D.TookNow(62, 2)), "62 ms the last time, 2 as you left: still not read while you play")
    local took, n = 62, 0
    while D.TooLong(took) and n < 200 do took = D.TookNow(took, 2); n = n + 1 end
    t:ok(n > 10 and n < 100, "until it has been quick " .. n .. " times")
end)
