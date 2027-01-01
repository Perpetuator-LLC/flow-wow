-- Self-tests: what gets away, whether a lure pays, and where to fish (26.53.96: Crafting/FishCasts.lua, FishPlan.lua).
-- The casts, the places and what's for sale are the tests' own; the game's functions are never stood in for.
local _, ns = ...
local with = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
local function row(o) local r = { c = 0, k = 0, a = 0, e = 0, g = 0, x = 0, p = 0, u = 0, s = 0, t = 0 }; for k, v in pairs(o) do r[k] = v end return r end
local BAUBLE = { id = 6529, name = "Shiny Bauble", amount = 25, mins = 10, need = 1, kind = "lure", price = 100, d = 100 }
-- Places as FP.Places gives them: a city's water, a zone's, and one that asks for all of 130.
local function places()
    return {
        { zone = 1458, name = "Undercity", need = 1, clean = 75, sec = 240, learned = true },
        { zone = 1431, name = "Duskwood", need = 55, clean = 150, min = 18, sec = 500, learned = true },
        { zone = 1434, name = "Stranglethorn Vale", need = 130, clean = 225, min = 30, sec = 0, here = true, learned = true, anywhere = true },
    }
end
local function ctx(o)
    local c = { own = 130, max = 150, points = 20, per = 2.7, cast = 22, level = 42, timed = {}, gear = 0 }
    for k, v in pairs(o or {}) do c[k] = v end
    return c
end

ns:Register("test", "fish casts: each cast ends one way, and its time and points are its own", function(t)
    local FC = ns.fishCasts
    local rows = {}
    with(FC, "Rows", function() return rows end, function()
        FC.Forget()
        FC.Out({ zone = 1, own = 100, bonus = 0, at = 0, ends = 30 }); FC.Got("k")
        FC.Out({ zone = 1, own = 101, bonus = 0, at = 20, ends = 50 }); FC.Got("a")
        FC.Out({ zone = 1, own = 101, bonus = 0, at = 44, ends = 74 }); FC.Got("e")
        FC.Out({ zone = 1, own = 101, bonus = 0, at = 60, ends = 90 })
        FC.Out({ zone = 1, own = 101, bonus = 0, at = 95, ends = 125 })
        FC.Out({ zone = 1, own = 101, bonus = 8, at = 100, ends = 130 })
        FC.Out({ zone = 1, own = 105, bonus = 0, at = 400, ends = 430 })
        FC.Forget()
        local r = rows[1]["100+0"]
        t:ok(r.c == 5 and r.k == 1 and r.a == 1 and r.e == 1 and r.g == 1 and r.x == 1, "caught, got away, too early, let go, broken off: one each")
        t:ok(r.p == 1 and r.u == 1, "one catch, one point")
        t:ok(r.t == 5 and r.s == 100, "the time from each cast to the next")
        t:ok(rows[1]["100+8"].g == 1 and rows[1]["100+8"].t == 0, "with a bonus: a row of its own; five minutes' pause is no cast's time")
        t:ok(rows[1]["105+0"].u == 0, "four points at once: somebody else's skill, not this catch's")
    end)
    t:eq(FC.Ended(20, 30), "x", "over before its time"); t:eq(FC.Ended(30, 30), "g", "run out")
end)

ns:Register("test", "fish casts: what gets away is a share only when enough was seen, and it can be trusted", function(t)
    local FC = ns.fishCasts
    local rows = { [1434] = { ["130+0"] = row({ c = 30, k = 28, a = 2 }), ["150+0"] = row({ c = 40, k = 40 }) }, [1458] = { ["130+0"] = row({ c = 12, k = 12 }) } }
    local share, n, away = FC.Rate(rows, 1434, 130)
    t:near(share, 28 / 30, 0.001, "2 of 30 got away"); t:ok(n == 30 and away == 2, "of how many")
    t:eq((FC.Rate(rows, 1458, 130)), nil, "12 fish: too few to say")
    t:eq((FC.Rate(rows, 1434, 200)), nil, "seen at another skill: it doesn't tell of yours")
    t:eq((FC.Rate({ [1] = { ["100+0"] = row({ c = 40, k = 30, x = 10 }) } }, 1, 100)), nil, "a quarter broken off with nothing said: no misses isn't believed")
    t:near(FC.PerPoint({ [1] = { ["125+0"] = row({ p = 19, u = 7 }) } }, 130), 19 / 7, 0.001, "catches a point")
    t:eq((FC.PerPoint({ [1] = { ["125+0"] = row({ p = 9, u = 5 }) } }, 130)), nil, "nine catches: too few")
    t:eq((FC.CastSecs({ [1] = { a = row({ s = 60, t = 3 }) } })), nil, "three casts: no time yet")
    -- What was kept before: catches and points, nothing about misses.
    rows = FC.Seed({}, { { what = "catch", zone = 1458, own = 123, bonus = 0, n = 2 }, { what = "catch", zone = 1458, own = 124, bonus = 0, n = 3 },
        { what = "low", zone = 1434, own = 124, bonus = 0 }, { what = "catch", zone = 1458, own = 20, bonus = 0 } })
    t:ok(rows[1458]["120+0"].p == 5 and rows[1458]["120+0"].u == 1 and rows[1458]["120+0"].k == 0, "the old log: five catches, one point, no word on misses")
end)

ns:Register("test", "fish plan: the first game's rule, and your own count over it", function(t)
    local FP = ns.fishPlan
    t:eq(FP.Share(129, 130, 225), 0, "below what the water asks: nothing")
    t:near(FP.Share(130, 130, 225), 0.05, 0.0001, "just enough: 5 of 100")
    t:near(FP.Share(155, 130, 225), 0.30, 0.0001, "a bauble's 25 more: 30")
    t:eq(FP.Share(225, 130, 225), 1, "from 225 all of them"); t:eq(FP.Share(130, 1, 75), 1, "a city's water at 130")
    local p = { need = 130, clean = 225, seen = { share = 0.5, n = 30, away = 15, at = 130 } }
    t:near(FP.Landed(p, 130), 0.5, 0.0001, "counted: that")
    t:near(FP.Landed(p, 155), 0.75, 0.0001, "and a lure on top of what was counted")
    t:eq(FP.Landed(p, 100), 0, "too low is too low")
    t:eq(FP.MissWords(p, 130), "15 of 30 fish got away there", "said as counted")
    t:eq(FP.MissWords({ need = 1, clean = 75 }, 130), "nothing should get away", "said as a rule")
    t:eq(FP.MissWords({ need = 130, clean = 225 }, 130), "about 95 of 100 should get away", "and this one")
end)

ns:Register("test", "fish plan: how long it takes, with a food or a lure that runs out", function(t)
    local FP = ns.fishPlan
    local function rate(bonus) return bonus >= 25 and 1 or 0.5 end
    t:near(FP.Run({ cast = 20, fish = 30, rate = rate }), 1200, 0.01, "half of them land: twice the casts")
    t:near(FP.Run({ cast = 20, fish = 30, rate = rate, timed = { { amount = 25, secs = 300 } } }), 900, 0.01, "five minutes with a lure, the rest without")
    local secs, fish = FP.Run({ cast = 20, secs = 600, rate = rate, timed = { { amount = 25, secs = 300 } } })
    t:ok(secs == 600 and math.abs(fish - 22.5) < 0.01, "or how many in ten minutes")
    t:eq(FP.Run({ cast = 20, fish = 30, rate = function() return 0 end }), nil, "never")
    -- What you carry: the biggest food and lure, for as long as you have of them.
    local on = ns.fishSkill.SumUp(0, { { name = "a pole", amount = 5, kind = "gear" }, { name = "Well Fed", amount = 8, kind = "food", left = 100 } })
    local timed, gear = FP.Boosts(on, { { id = 1, name = "Fish", amount = 8, mins = 15, n = 4, kind = "food" }, { id = 2, name = "Bright Baubles", amount = 75, mins = 10, n = 1, need = 100, kind = "lure" } }, 90)
    t:ok(gear == 5 and #timed == 1 and timed[1].secs == 3600, "four fish: an hour of it; a lure your skill can't use doesn't count")
end)

ns:Register("test", "fish plan: a lure only where fish get away, and only when it saves its trip", function(t)
    local FP = ns.fishPlan
    local city, wood, stv = unpack(places())
    t:eq(FP.Lure(city, ctx(), { BAUBLE }, 10), nil, "nothing gets away: no lure")
    t:eq(FP.Lure(wood, ctx(), { BAUBLE }, 10), nil, "one in ten on the way to 150: a bauble saves under two minutes")
    local low = ctx({ own = 100, points = 50 })
    local l = FP.Lure(wood, low, { BAUBLE }, 10)
    t:ok(l and l.b == BAUBLE and l.n >= 1 and l.saves >= FP.SAVE_SECS, "one in four, for fifty points: worth it beside you")
    t:eq(FP.Lure(wood, low, { setmetatable({ d = 12000 }, { __index = BAUBLE }) }, 10), nil, "its seller twenty minutes off: not worth it")
    t:eq(FP.Lure(wood, ctx({ own = 100, points = 2 }), { BAUBLE }, 10), nil, "two points to go: not worth it")
    t:eq(FP.Lure(wood, ctx({ own = 100, points = 50, timed = { { amount = 25, secs = 1200, lure = true } } }), { BAUBLE }, 10), nil, "you carry as good a one: none to buy")
    l = FP.Lure(stv, ctx(), { BAUBLE }, 10)
    t:ok(l and l.n == 5, "nearly all of them do: as many as the points take: " .. tostring(l and l.n))
    l = FP.Lure(stv, ctx({ points = 60 }), { BAUBLE }, 10)
    t:ok(l and l.n == FP.LURES, "an hour's worth, no more")
    t:eq(FP.Lure(stv, ctx({ own = 100 }), { BAUBLE }, 10), nil, "water your skill can't fish at all: a lure isn't what's missing")
    has(t, FP.LureWords({ n = 3, b = BAUBLE, saves = 300 }), "3 Shiny Bauble (+25 for 10 min each)", "how many")
    has(t, FP.LureWords({ n = 3, b = BAUBLE, saves = 300 }), ", 3s: about 5 min sooner, if a bonus counts here", "the price, what it saves, and what isn't known")
end)

ns:Register("test", "fish plan: the best place to level is the soonest, and it holds", function(t)
    local FP = ns.fishPlan
    local list = places()
    local level = FP.Rank(list, ctx())
    t:eq(level[1].p.zone, 1458, "four minutes to a city where nothing gets away beats water beside you where nearly all does")
    t:near(level[1].secs, 20 * 2.7 * 22, 1, "twenty points there")
    t:eq(level[#level].p.zone, 1434, "the water beside you is last")
    level = FP.Rank(list, ctx({ own = 220, max = 225, points = 5 }))
    t:eq(level[1].p.zone, 1434, "at 220 it's the water beside you")
    -- Two about as good: the one you're heading for.
    list[2].sec, list[2].clean = 300, 130
    t:eq(FP.Rank(list, ctx())[1].p.zone, 1458, "a little nearer")
    t:eq(FP.Rank(list, ctx(), 1431)[1].p.zone, 1431, "but on the way to the other: it stays that")
    list[2].sec = 3000
    t:eq(FP.Rank(list, ctx(), 1431)[1].p.zone, 1458, "much further: it changes")
    -- A zone far above you, and your training after it.
    list = places(); list[1].min = 45
    t:ok(FP.TripSecs({ sec = 100, min = 58, learned = false }, 42) == nil and FP.TripSecs({ sec = 100, min = 58, learned = true }, 42) == 100, "sixteen levels above you: only where you've fished")
    list = places(); list[1].after = 9000
    t:eq(FP.Rank(list, ctx())[1].p.zone, 1431, "hours from the trainer you need next: another water")
    t:eq(#(FP.Rank(places(), ctx({ points = 0 }))), 0, "at your cap: nowhere to level")
end)

ns:Register("test", "fish plan: the best catch counts the trip and what gets away", function(t)
    local FP = ns.fishPlan
    local list = places()
    list[1].value, list[1].valued, list[1].valuedBy = 100, "own", 38
    list[2].value, list[2].valued = 150, "guess"
    list[3].value, list[3].valued = 900, "guess"
    local _, catch = FP.Rank(list, ctx())
    t:eq(catch[1].p.zone, 1431, "dearer fish, further, one in five lost: still the most")
    t:eq(catch[#catch].p.zone, 1434, "dear fish that nearly all get away: the least")
    list[2].sec = 2000
    _, catch = FP.Rank(list, ctx())
    t:eq(catch[1].p.zone, 1458, "half an hour's ride: no longer")
    has(t, FP.CatchWords(catch[1]), "by the 38 things you've fished there", "by your own catch")
    has(t, FP.CatchWords(catch[2]), "a guess", "or said to be a guess")
    local each, n, lucky = FP.Average({ { n = 17, v = 80 }, { n = 19, v = 45 }, { n = 2, v = 1600 } })
    t:ok(n == 38 and lucky and math.abs(each - (17 * 80 + 19 * 45) / 38) < 0.01, "two dear ones that are half of it: luck, not counted")
    each, n, lucky = FP.Average({ { n = 17, v = 80 }, { n = 2, v = 100 } })
    t:ok(n == 19 and not lucky and math.abs(each - 1560 / 19) < 0.01, "two that change little: counted")
    list[1].value, list[2].value, list[3].value = nil, nil, nil
    _, catch = FP.Rank(list, ctx())
    t:eq(#catch, 0, "no prices: nothing is said")
end)

ns:Register("test", "fish plan: the next tier first when it's nearer than the water", function(t)
    local FP = ns.fishPlan
    t:eq(FP.Train({ ready = false }), nil, "not yet: nothing to do")
    t:eq(FP.Train({ ready = true, pay = true, sec = 100, placeSec = 240 }), "first", "on this side: before you go")
    t:eq(FP.Train({ ready = true, pay = true, sec = 900, placeSec = 240 }), "then", "far off: after")
    t:eq(FP.Train({ ready = true, pay = false, sec = 100, placeSec = 240 }), "then", "you can't pay it yet: after")
    t:eq(FP.Train({ ready = true, pay = true, placeSec = 240 }), "then", "no place known: after")
    local w = FP.TrainWords({ when = "first", text = "Buy the book", cost = 10000, sec = 120, cap = 150 })
    has(t, w, "Before you go: Buy the book (1g), 2 min away. Your skill stops at 150 without it.", "when, what, the price, and why")
    has(t, FP.TrainWords({ skill = 125, name = "Expert", cap = 150 }), "From 125 you can learn Expert Fishing", "not yet: from when")
end)

-- An answer made of the tests' own places. fn(a)
local function plan(o, fn)
    local FP, FK, N = ns.fishPlan, ns.fishSkill, ns.nav
    local me = { cont = 0, wx = 0, wy = 0, map = 1434, x = 0.5, y = 0.5 }
    local keep = ns.db.prof.fishPlace
    ns.db.prof.fishPlace = nil
    FP.Forget(); FK.Forget()
    local ok, err = pcall(function()
        with(N, "PlayerPos", function() return me end, function() with(N, "ZoneOf", function(m) return m end, function()
        with(FK, "On", function() return FK.SumUp(0, {}) end, function() with(FK, "Bag", function() return o.bag or {} end, function()
        with(FK, "Sold", function() return o.sold or {} end, function() with(FK, "Seen", function() return o.seen end, function()
        with(FP, "Places", function() local l = o.places or places(); for _, p in ipairs(l) do p.yd, p.pt = p.sec * N.TripSpeed(), { map = p.zone, x = 0.5, y = 0.5, cont = 0, wx = p.sec, wy = 0 } end return l end, function()
        with(FP, "Value", function() end, function() with(ns, "transit", nil, function() with(N, "RequestCollect", function() end, function()
        with(ns.skillPlan, "TierGoal", function() if o.train then return o.train, { ready = true } end end, function()
        with(ns.api, "Skill", function(name) if name == "Fishing" then return o.own or 130, 150 end end, function()
        with(ns.perf, "Spread", function(_, work, done) work(function() end); done(true); return { Stop = function() end } end, function()
            fn(FP)
        end) end) end) end) end) end) end) end) end) end) end) end) end)
    end)
    ns.db.prof.fishPlace = keep
    FP.Forget(); FK.Forget()
    if not ok then error(err, 0) end
end

ns:Register("test", "fish plan: the Fishing step, its card and the lure before it", function(t)
    plan({ sold = { setmetatable({ at = { map = 1434, x = 0.3, y = 0.3 }, who = "Nerrist" }, { __index = BAUBLE }) } }, function(FP)
        local a = FP.Spots(130, 150)
        t:ok(a.where == "Undercity" or a.where == "any water in Undercity", "to the city: " .. tostring(a.where))
        t:ok(a.zone == 1458 and not a.buy, "and no lure, with one for sale beside you: nothing gets away there")
        t:eq(ns.skillPlan:LureGoal("Fishing", a), nil, "so no step for one")
        has(t, a.details[1], "Best to level: Undercity, 4 min away. Nothing should get away; 20 points in about 20 min of fishing.", "the reason, in one line")
        has(t, a.details[#a.details], "the first game's rule until you've had 20 fish on the hook there", "and whose word it is")
    end)
    local far = places(); table.remove(far, 1)
    plan({ own = 100, places = far, sold = { setmetatable({ at = { map = 1434, x = 0.3, y = 0.3 }, who = "Nerrist" }, { __index = BAUBLE }) } }, function(FP)
        local a = FP.Spots(100, 150)
        t:ok(a.zone == 1431 and a.buy, "only water where some get away: a lure, bought on the way")
        local g = ns.skillPlan:LureGoal("Fishing", a)
        t:ok(g and g.key == "buy:6529" and g.cost == 100 * a.buyN and g.npcs[1] == "Nerrist", "a step of its own, with the price of all of them")
        has(t, g and g.because, "Fish would get away in", "and why")
    end)
    plan({ own = 100, places = (function() local l = places(); table.remove(l, 1); return l end)(), seen = false, sold = { BAUBLE } }, function(FP)
        t:eq(FP.Spots(100, 150).buy, nil, "a bonus seen not to count: no lure anywhere")
    end)
end)

ns:Register("test", "fish plan: the route with Fishing in focus, with a lure step and without", function(t)
    local SP = ns.skillPlan
    local lure = { setmetatable({ at = { map = 1434, x = 0.3, y = 0.3 }, who = "Nerrist" }, { __index = BAUBLE }) }
    local book = { key = "train:Fishing", text = "Buy the book", cost = 1, points = { { cont = 0, wx = 100, wy = 0 } } }
    local function route()
        local by = {}
        with(SP, "Targets", function() return { Fishing = { target = 300, mode = true } } end, function()
            with(SP, "ToolGoal", function() end, function()
                local list = {}
                ns.nav._gatherFrom("skillplan", ns:Get("navGoal", "skillplan"), list)
                for _, g in ipairs(list) do by[g.key] = g end
            end)
        end)
        return by
    end
    plan({ sold = lure, train = book }, function()
        local by = route()
        local fish = by["skill:Fishing"]
        t:ok(fish and fish.fishZone == 1458 and fish.points[1].map == 1458, "the step goes to the city")
        t:ok(fish and fish.deps and #fish.deps == 1 and fish.deps[1] == "train:Fishing", "after the book, which is on this side")
        t:eq(by["buy:6529"], nil, "no lure step: nothing gets away there")
        has(t, fish and ns.stepTip.Now({ fish }), "Best to level: Nothing should get away", "the reason in its tooltip")
    end)
    local far = places(); table.remove(far, 1)
    plan({ own = 100, places = far, sold = lure }, function()
        local by = route()
        local fish = by["skill:Fishing"]
        t:ok(fish and fish.fishZone == 1431 and by["buy:6529"], "water where some get away: a lure step")
        t:ok(fish and fish.deps and fish.deps[1] == "buy:6529", "and it comes first")
    end)
end)

-- (26.53.172) A step for its aim alone: on your way, and nothing bought for it.
ns:Register("test", "fish plan: for its aim alone it's done where you are, when the water there suits you, and asks for no lure", function(t)
    local SP = ns.skillPlan
    local lure = { setmetatable({ at = { map = 1434, x = 0.3, y = 0.3 }, who = "Nerrist" }, { __index = BAUBLE }) }
    local book = { key = "train:Fishing", text = "Buy the book", cost = 1, points = { { cont = 0, wx = 100, wy = 0 } } }
    local function route()
        local by = {}
        with(SP, "Targets", function() return { Fishing = { target = 240, optional = true } } end, function() with(SP, "ToolGoal", function() end, function()
            with(ns, "ActiveProfessionPlan", function() return { { name = "Fishing" } } end, function()
                local list = {}
                ns.nav._gatherFrom("skillplan", ns:Get("navGoal", "skillplan"), list)
                for _, g in ipairs(list) do by[g.key] = g end
            end)
        end) end)
        return by
    end
    -- Stranglethorn's water at 130: nearly all gets away. The best one is elsewhere: optional, so only when it's on the way.
    plan({ sold = lure, train = book }, function(FP)
        t:eq(FP.Passing(FP.Now()), nil, "5 of 100 stay on the hook here: not here")
        local fish = route()["skill:Fishing"]
        t:ok(fish and fish.optional and not fish.along and fish.fishZone == 1458, "the best place, an optional step")
        t:ok(fish and not fish.deps, "waiting for nothing: you can gain points up to your cap as you are")
        has(t, fish and fish.text, "Fish 130 -> 150", "up to the cap; training is a step of its own")
    end)
    -- The water where you are suits you: there, though another is better.
    local near = places(); near[3].need, near[3].clean = 55, 150; near[1].sec = 30
    plan({ places = near, sold = lure }, function(FP)
        t:eq(FP.Now().zone, 1458, "the best one to level in is another")
        local by = route()
        local fish = by["skill:Fishing"]
        t:ok(fish and fish.fishZone == 1434 and fish.along and fish.inPassing and fish.canPick, "where you are, on your way")
        has(t, fish and fish.text, "any water in Stranglethorn Vale", "which it says")
        t:ok(FP.Spots(130, 150).passing == nil and FP.Spots(130, 150).zone == 1458, "on a trip to fish, the best one still")
    end)
    -- Some get away there: a lure on a trip, none for this.
    local far = places(); table.remove(far, 1)
    plan({ own = 100, places = far, sold = lure }, function(FP)
        t:ok(FP.Spots(100, 150).buy and not FP.Spots(100, 150, true).buy, "a lure to buy on a trip to fish, none for its aim alone")
        t:eq(route()["buy:6529"], nil, "so no step for one")
    end)
    t:eq(SP.PlannedCatch({ Fishing = { target = 9999, optional = true } }), 0, "fish that may never come aren't counted on for Cooking")
end)

-- (26.53.209) "Enough for the zone I'm in": to the place Flow Improvements names, whichever is best by now (FishZone.lua).
ns:Register("test", "fish plan: the step for the water where you quest goes to the place named, says both numbers and buys no lure", function(t)
    local SP, led, to = ns.skillPlan, false, 1431
    local lure = { setmetatable({ at = { map = 1434, x = 0.3, y = 0.3 }, who = "Nerrist" }, { __index = BAUBLE }) }
    local function route()
        local list = {}
        with(SP, "Targets", function() return { Fishing = { target = 130, optional = true, water = { zone = 1417, to = to } } } end, function()
        with(SP, "ToolGoal", function() end, function() with(ns.fishZone, "Led", function() return led end, function()
        with(ns, "ActiveProfessionPlan", function() return { { name = "Fishing" } } end, function()
            ns.nav._gatherFrom("skillplan", ns:Get("navGoal", "skillplan"), list)
        end) end) end) end)
        return list
    end
    plan({ own = 105, sold = lure }, function(FP)
        t:eq(FP.Now().zone, 1458, "another is the best one by now")
        local list = route()
        local fish = list[1]
        t:ok(#list == 1 and fish.key == "skill:Fishing", "one step, and nothing to buy: " .. #list)
        if not fish then return end
        t:ok(fish.fishZone == 1431 and fish.optional and not fish.along and not fish.blockedBy, "to the place named, optional")
        has(t, fish.text, "Fish 105 -> 130, ", "up to what the water asks")
        t:eq(fish.because, "The water in Arathi Highlands needs Fishing 130, you have 105.", "why: the zone and both numbers")
        t:eq(fish.details[1], "Fishing 105 -> 130, for the water in Arathi Highlands", "its details too")
        for _, d in ipairs(fish.details) do t:ok(not d:find("level", 1, true), "nothing about your level: " .. d) end
        to = 1443
        t:eq(#route(), 0, "no way there from here: no step, and no other place instead")
    end)
    local near = places(); near[3].need, near[3].clean = 55, 150; to = 1434
    plan({ own = 105, places = near }, function()
        local fish = route()[1]
        t:ok(fish and fish.along and fish.inPassing, "there on your way through: on your way")
        led = true
        fish = route()[1]
        t:ok(fish and not fish.along and fish.optional, "led there to fish: a step still, the arrow doesn't turn back at the border")
    end)
end)

ns:Register("test", "fish plan: a click on another place goes there, and again is Flow's own choice", function(t)
    plan({ train = { key = "train:Fishing", text = "Buy the book", points = { { cont = 0, wx = 100, wy = 0 } } } }, function(FP)
        local a = FP.Spots(130, 150)
        t:eq(a.train, "train:Fishing", "the book is nearer: it comes first")
        FP.Pick(1431)
        t:ok(FP.Now().zone == 1431 and FP.Now().why == "pick", "picked: there")
        with(ns.profFocus, "Picked", function() return true end, function()
            local kinds = ns.zoneGather.Fish({ rank = 130, zone = 1434 })
            local n, mine = 0, nil
            for _, k in ipairs(kinds) do if k.pick then n = n + 1; if k.picked then mine = k end end end
            t:ok(n == 2 or n == 3, "two or three places on the Fishing tab: " .. n)
            t:ok(mine and mine.name:find("Duskwood", 1, true), "yours marked")
            for _, k in ipairs(kinds) do if k.pick then t:runs("its tooltip: " .. k.name, ns.profDrawer.FillKind, ns.nav._textTooltip(), k, true) end end
            t:eq(#ns.zoneGather.Fish({ rank = 130, zone = 1418 }), n, "in a zone with no water: the places all the same")
            t:runs("a click on it", ns.profDrawer.ClickKind, { kind = mine }, "LeftButton")
        end)
        t:eq(FP.Now().zone, 1458, "clicked again: Flow's own")
        has(t, FP.Line(), "Best to level: Nothing should get away", "the step's tooltip says why")
        t:runs("the diagnostics", FP.Lines)
    end)
    with(ns.profFocus, "Picked", function() return false end, function()
        for _, k in ipairs(ns.zoneGather.Fish({ rank = 130, zone = 1434 })) do t:ok(not k.pick, "Fishing not in focus: the tab is as it was") end
    end)
end)

ns:Register("test", "fish plan: the lure on your pole only where fish get away", function(t)
    local FP, FK = ns.fishPlan, ns.fishSkill
    local k = { zone = 1458, need = 1, own = 130, bonus = 0 }
    with(ns.fishCasts, "Rows", function() return {} end, function() with(FK, "Here", function() return k end, function()
        t:eq(FP.LureHelps(), false, "a city at 130: keep it")
        k.own = 40
        t:eq(FP.LureHelps(), true, "at 40: put it on")
        k.counts = false
        t:eq(FP.LureHelps(), false, "a bonus that doesn't count: keep it")
        k = nil
        t:eq(FP.LureHelps(), nil, "water Flow doesn't know: as before")
    end) end)
end)

ns:Register("test", "fish plan: asked for real, from where you stand", function(t)
    local ok, res = pcall(ns:Get("profSpots", "Fishing"), 1)
    ns.fishPlan.Forget()
    t:ok(ok, "it runs: " .. tostring(not ok and res or ""))
    t:ok(not ok or res == nil or #res.points > 0 or res.blockedBy, "a place, or why there's none")
    t:runs("the diagnostics", ns.fishSpots.Lines)
end)
