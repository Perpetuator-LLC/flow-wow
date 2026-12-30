-- Self-tests for your Fishing skill against what a zone's water asks (26.53.61: Crafting/FishSkill.lua): what's read from
-- the game's words, what counts, what gets you there, and where it's said and used. What's on you, in your bags and for
-- sale is the tests' own; the game's functions are never stood in for.
local _, ns = ...
local with = ns.tests.With

local function has(t, text, part, msg)
    t:ok(type(text) == "string" and text:find(part, 1, true) ~= nil, (msg or part) .. ": " .. tostring(text))
end
local CATFISH = { id = 4593, name = "Bristle Whisker Catfish", n = 8, amount = 8, mins = 15, need = 1, kind = "food" }
local BAUBLE = { id = 6529, name = "Shiny Bauble", n = 2, amount = 25, mins = 10, need = 1, kind = "lure" }
local CRAWLERS = { id = 6530, name = "Nightcrawlers", n = 2, amount = 50, mins = 10, need = 50, kind = "lure" }
local BRIGHT = { id = 6532, name = "Bright Baubles", n = 2, amount = 75, mins = 10, need = 100, kind = "lure" }
local function sold(b, who, d, price)
    return setmetatable({ who = who, d = d, price = price, at = { name = who, map = 1434, x = 0.3, y = 0.3 } }, { __index = b })
end
-- Stranglethorn Vale (its water asks 130 by Flow's table) with this on you, in your bags and for sale. seen: FK.Counts'
local STV = 1434
local ME = { cont = 0, wx = 0, wy = 0, map = STV, x = 0.5, y = 0.5 }
local function water(o, fn)
    local FK = ns.fishSkill
    local function forget() FK.Forget(); FK.offer = nil; ns.zoneGather.Forget(); ns.fishSpots.Forget() end
    forget()
    with(FK, "On", function() return FK.SumUp(0, o.on or {}) end, function()
    with(FK, "Bag", function() return o.bag or {} end, function()
    with(FK, "Sold", function() return o.sold or {} end, function()
    with(FK, "Seen", function() return o.seen end, function() with(FK, "WellFed", function() return o.fed == true end, function()
    with(ns.mapZoneLevels, "OwnSkill", function() return o.own or 123 end, function()
    with(ns.nav, "PlayerPos", function() return ME end, function()
    with(ns.nav, "ZoneOf", function(map) return map end, function()
    with(ns.nav, "CtrlHeld", function() return o.ctrl == true end, function()
        local ok, err = pcall(fn, FK)
        if not ok then error(err, 0) end
    end) end) end) end) end) end) end) end) end)
    forget()
end
local ATE = { name = "Well Fed", amount = 8, kind = "food", left = 840 }

ns:Register("test", "fishing skill: how much and for how long, in the game's own words", function(t)
    local FK = ns.fishSkill
    local function is(text, amount, mins, msg)
        local a, m = FK.Read(text)
        t:ok(a == amount and (m == mins or (m and mins and math.abs(m - mins) < 0.01)), (msg or text) .. ": got " .. tostring(a) .. ", " .. tostring(m))
    end
    local fish = "Use: Restores 664 health over 24 sec.  Must remain seated while eating. If you spend at least 10 sec eating, you will become well fed and gain 8 Fishing Skill for 15 min. Additionally, experience gained from kills is increased by 5%."
    is(fish, 8, 15, "a food: not its health, its seconds or its experience")
    is("Your Fishing Skill is increased by 8.  Experience gained from kills is increased by 5%.", 8, nil, "its buff")
    is("Use: When applied to your fishing pole, increases Fishing by 25 for 10 min.", 25, 10, "a lure")
    is("Use: Increases your Fishing skill by 10 for 1 hour.", 10, 60, "an hour")
    is("Fishing Lure (+25 Fishing Skill) (10 min)", 25, 10, "a lure on the pole")
    is("Fishing Lure +75", 75, nil, "in fewer words")
    is("Equip: Increased Fishing +5.", 5, nil, "a pole")
    is("|cff00ff00+2 Fishing Skill|r", 2, nil, "with its colour")
    is("gain 5 Fishing Skill for 10 |4minute:minutes;.", 5, 10, "the game's one or many")
    for _, no in ipairs({ "Requires Fishing (100)", "Requires 100 Fishing skill", "Teaches you Fishing up to 225 fishing skill.", "Use: Restores 664 health over 24 sec.", "Fishing Pole", "Increases Agility by 8 for 15 min." }) do is(no, nil, nil, no) end
    t:eq(FK.Read(nil), nil, "nothing hidden trips it")
    local b = FK.Boost({ "Bristle Whisker Catfish", fish })
    t:ok(b and b.kind == "food" and b.amount == 8 and b.mins == 15 and b.need == 1, "a food")
    b = FK.Boost({ "Nightcrawlers", "Requires Fishing (50)", "Use: When applied to your fishing pole, increases Fishing by 50 for 10 min." })
    t:ok(b and b.kind == "lure" and b.need == 50, "a lure, with the skill it asks for")
    b = FK.Boost({ "Elixir", "Use: Increases Fishing by 10 for 30 min." })
    t:ok(b and b.kind == "use", "a potion")
    t:eq(FK.Boost({ "Strong Fishing Pole", "Equip: Increased Fishing +5." }), nil, "a pole isn't put on for a while")
end)

ns:Register("test", "fishing skill: what gets you there: a food you carry, a lure, both, one sold near you", function(t)
    local FK = ns.fishSkill
    local function way(o) o.need, o.own = o.need or 130, o.own or 123; return FK.Way(o) end
    local function ids(w) local s = {}; for i, b in ipairs(w and w.use or {}) do s[i] = b.id end; return table.concat(s, ",") end
    t:eq(way({ own = 130 }), nil, "enough by your own skill")
    t:eq(way({ bonus = 8, food = 8 }), nil, "enough with what's on you")
    local w = way({ bag = { BAUBLE, CATFISH } })
    t:ok(w.short == 7 and ids(w) == "4593" and not w.buy, "a food before a lure")
    t:eq(FK.Words(w), "7 points short: eat a Bristle Whisker Catfish (+8 for 15 min) and fish here", "in words")
    t:eq(ids(way({ bag = { BRIGHT, BAUBLE, CRAWLERS } })), "6529", "of the lures the smallest that's enough")
    t:eq(FK.Words(way({ bag = { BAUBLE } })), "7 points short: put Shiny Bauble on your pole (+25 for 10 min) and fish here", "a lure's words")
    t:eq(ids(way({ own = 40, need = 60, bag = { CRAWLERS } })), "", "a lure that asks more than your own skill isn't one")
    t:eq(ids(way({ own = 100, bag = { CATFISH, BAUBLE } })), "4593,6529", "30 short: the food and the lure together")
    t:eq(ids(way({ own = 100, bag = { CATFISH } })), "", "the food alone isn't enough")
    t:eq(FK.Words(way({ own = 100, bag = { CATFISH } })), "30 points short", "and nothing is made up")
    t:eq(FK.Words(way({ own = 129 })), "1 point short", "one point")
    -- What's on you is replaced, not added to.
    t:eq(ids(way({ own = 115, bonus = 8, food = 8, bag = { CATFISH } })), "", "a second fish adds nothing to the first")
    t:eq(ids(way({ own = 80, bonus = 25, lure = 25, bag = { BAUBLE, CRAWLERS } })), "6530", "a lure takes the other's place")
    -- Sold.
    w = way({ sold = { sold(CRAWLERS, "Nerrist", 320, 250), sold(BAUBLE, "Old Man Heming", 900, 50) } })
    t:ok(w.buy and ids(w) == "6530", "nothing carried: the nearest that's enough")
    has(t, FK.Words(w), "buy Nightcrawlers from Nerrist (" .. ns.Money(250) .. ", 320 yd) and put it on your pole (+50 for 10 min)")
    t:ok(not FK.Words(way({ sold = { sold(BAUBLE, "Nerrist") } })):find("()", 1, true), "no price and no distance known: none said")
    t:ok(not way({ bag = { CATFISH }, sold = { sold(CRAWLERS, "Nerrist", 5) } }).buy, "not while you carry enough")
    w = way({ own = 100, bag = { CATFISH }, sold = { sold(BAUBLE, "Nerrist", 5) } })
    t:ok(w.buy and ids(w) == "4593,6529", "one sold and the food you carry together")
    local o = { need = 130, own = 123, bag = { CATFISH, BAUBLE }, sold = { sold(BAUBLE, "Nerrist", 5), sold(CRAWLERS, "Nerrist", 5) } }
    local others = FK.Others(o, FK.Way(o))
    t:ok(#others == 2 and others[1].id == 6529 and not others[1].who and others[2].id == 6530, "the other ways, each once")
end)

ns:Register("test", "fishing skill: what your catches and refusals say about a bonus", function(t)
    local FK = ns.fishSkill
    local function e(own, bonus, what, said_) return { zone = STV, need = 130, own = own, bonus = bonus, what = what, said = said_ } end
    t:eq(FK.Counts({}), nil, "nothing seen: not known")
    t:eq(FK.Counts({ e(140, 8, "catch"), e(123, 0, "catch"), e(110, 8, "catch") }), nil, "catches that don't tell")
    t:eq(FK.Counts({ e(123, 8, "catch") }), true, "a catch only the bonus explains")
    t:eq(FK.Counts({ e(123, 8, "low", 130) }), false, "refused though the two together are enough")
    t:eq(FK.Counts({ e(123, 8, "low") }), nil, "refused with no number: it may be Flow's table that's wrong")
    t:eq(FK.Counts({ e(123, 8, "low", 150), e(123, 8, "away") }), nil, "too low either way, or one that got away: not told")
    t:eq(FK.Counts({ e(123, 8, "low", 130), e(123, 8, "catch") }), true, "the latest decides")
    local log = {}
    FK.Add(log, e(123, 8, "catch")); FK.Add(log, e(123, 8, "catch"))
    t:ok(#log == 1 and log[1].n == 2, "the same again: counted")
    for i = 1, 60 do FK.Add(log, e(i, 0, "catch")) end
    t:ok(#log == FK.LOG and log[#log].own == 60, "no more than so many, the oldest go")
    local g = { SPELL_FAILED_FISHING_TOO_LOW = "Requires Fishing %d", ERR_FISH_ESCAPED = "Your fish got away!" }
    local what, n = FK.Refusal("Requires Fishing 130", g)
    t:ok(what == "low" and n == 130, "the game's words for too low, and its number")
    t:eq(FK.Refusal("Your fish got away!", g), "away", "one that got away")
    t:ok(FK.Refusal("You are dead", g) == nil and FK.Refusal(nil, g) == nil and FK.Refusal("Requires Fishing 130", {}) == nil, "anything else: nothing")
    with(ns.db, "fishLog", {}, function() water({ on = { ATE } }, function()
        FK.Note("catch")
        local k = ns.db.fishLog[1]
        t:ok(k and k.own == 123 and k.bonus == 8 and k.need == 130 and k.zone == STV, "kept with your own skill, the bonus and what's asked")
        has(t, table.concat(FK.Diag(), "\n"), "own 123, bonus 8", "and in the diagnostics")
    end) end)
end)

ns:Register("test", "fishing skill: a bonus counts for a zone's water, and your own stays your own", function(t)
    local FK, ZL = ns.fishSkill, ns.mapZoneLevels
    t:eq(FK.SumUp(5, { ATE }).bonus, 8, "the larger of what the game says and what Flow read, never both")
    t:eq(FK.SumUp(33, { ATE }).bonus, 33, "either way round")
    water({}, function()
        t:ok(ZL.Skill() == 123 and select(4, ZL.FishColor(ZL.ZONES[STV], ZL.Skill())) == "red", "nothing on you: the zone card's number is red")
    end)
    water({ on = { ATE } }, function()
        t:ok(ZL.Skill() == 131 and ZL.OwnSkill() == 123, "+8 on you")
        t:eq(select(4, ZL.FishColor(ZL.ZONES[STV], ZL.Skill())), "yellow", "no longer red")
        t:eq(FK.Water(123, 300), 131, "in five minutes: still")
        t:eq(FK.Water(123, 820), 123, "after it has run out: not")
    end)
    water({ on = { ATE }, seen = false }, function() t:eq(ZL.Skill(), 123, "the game was seen not to count it: Flow doesn't either") end)
end)

ns:Register("test", "professions here: Fishing too low says how to fish here now", function(t)
    local ZG, PD = ns.zoneGather, ns.profDrawer
    local function fish(rank)
        local kinds, _, note, about = ZG.Fish({ prof = "Fishing", rank = rank or 123, zone = STV })
        return { prof = "Fishing", rank = rank or 123, max = 150, kinds = ZG.Finish("Fishing", kinds, ME), note = note, about = about }
    end
    local function lines(k) local out = {}; for _, l in ipairs(k.lines(k)) do out[#out + 1] = l[1] end; return table.concat(out, "\n") end
    with(ns.db, "fishSpots", {}, function()
        water({ bag = { CATFISH, BAUBLE } }, function()
            local m = fish()
            has(t, PD.HeadWords(m), "7 points short: eat a Bristle Whisker Catfish (+8 for 15 min) and fish here", "the tab's tooltip")
            t:eq(PD.RowWords(m), "Fishing 123/150: the water here needs 130", "the drawer's first line")
            local way = m.kinds[1]
            local name, right = PD.KindWords(way)
            has(t, name, "Eat a Bristle Whisker Catfish", "the first line under it")
            t:eq(right, "+8 for 15 min", "what it gives")
            has(t, lines(way), "That makes 131 of the 130 it asks, if a bonus counts here as it did in the first game.", "nothing claimed that isn't known")
            has(t, lines(way), "Ctrl: other ways")
            t:ok(not lines(way):find("Shiny Bauble", 1, true), "which wait for Ctrl")
            has(t, lines(m.kinds[2]), "you have 123. 7 points short: eat a Bristle", "a fish says it too")
            t:ok(m.kinds[2].up == false, "and it doesn't raise your skill as you are")
            t:eq(PD.KindStop(way), nil, "no place known: none made up")
        end)
        water({ bag = { CATFISH, BAUBLE }, ctrl = true, seen = true, fed = true }, function()
            local text = lines(fish().kinds[1])
            has(t, text, "Or put Shiny Bauble on your pole (+25 for 10 min).", "with Ctrl the others")
            has(t, text, "That makes 131 of the 130 it asks.", "seen to count: said plainly")
            has(t, text, "It takes the place of the Well Fed you have now.", "another food's bonus is lost, and that's said")
        end)
        water({ on = { ATE } }, function()
            local m = fish()
            t:ok(m.note == nil and m.kinds[1].up == true and not m.kinds[1].first, "eaten: nothing is short")
            has(t, PD.HeadWords(m), "Fishing 123/150 (+8 on you)", "your own skill, and what's on you beside it")
        end)
        water({}, function()
            local m = fish()
            has(t, PD.HeadWords(m), "7 points short", "nothing to put on: the points missing")
            t:ok(not m.kinds[1].first and not PD.HeadWords(m):find("fish here", 1, true), "and no way made up")
        end)
        water({ sold = { sold(CRAWLERS, "Nerrist", 320) } }, function()
            has(t, (PD.KindWords(fish().kinds[1])), "Buy Nightcrawlers from Nerrist", "one sold near you")
        end)
    end)
end)

ns:Register("test", "hover: Fishing's tab and its first line say what to eat, and Ctrl has the rest", function(t)
    local PD, ZG, M = ns.profDrawer, ns.zoneGather, ns.mapOverlay
    with(ns.db, "fishSpots", {}, function() with(M, "Redraw", function() end, function()
        water({ bag = { CATFISH } }, function()
            local kinds, _, note, about = ZG.Fish({ prof = "Fishing", rank = 123, zone = STV })
            local m = { prof = "Fishing", rank = 123, max = 150, kinds = ZG.Finish("Fishing", kinds, ME), note = note, about = about }
            local said = {}
            local tt = { AddLine = function(_, s) said[#said + 1] = s end }
            PD.FillKind(tt, m.kinds[1], true)
            has(t, table.concat(said, "\n"), "Eat a Bristle Whisker Catfish (+8 for 15 min) and fish here.", "pointing at the line")
            t:ok(not table.concat(said, "\n"):find("Click:", 1, true), "no click offered that would do nothing")
            t:eq(PD.Nowhere(m), "any water in this zone; Flow keeps each place you catch something", "why the map shows no place")
            t:runs("a click on it", PD.ClickKind, { kind = m.kinds[1] }, "LeftButton")
            t:eq(M._OffStop(), nil, "holds nothing")
            t:ok(#about.tip(true) > #about.tip(false), "Ctrl: more")
        end)
        t:runs("Ctrl with nothing pointed at", PD.CtrlChanged)
    end) end)
end)

ns:Register("test", "actions: at your own fishing the food that makes the water fishable comes before the first cast", function(t)
    local FK = ns.fishSkill
    if InCombatLockdown() then return end
    local eating, moving, busy = false, false, false
    local ctx = { fishing = true, pole = true }
    with(ns.rotation, "EatingNow", function() return eating end, function() with(ns.buffItems, "Moving", function() return moving end, function() with(FK, "Busy", function() return busy end, function()
        water({ bag = { CATFISH } }, function()
            local s = FK.Step(ctx)
            t:ok(s and s.item == "item:4593" and s.type == "item" and s.fish and s.still, "the catfish, at the water with your pole on")
            t:eq(s and s.label, "Eat: Bristle Whisker Catfish", "says so")
            t:eq(FK.Step({ fishing = false, pole = true }), nil, "not when you aren't fishing")
            t:eq(FK.Step({ fishing = true, pole = false }), nil, "not before the pole is on")
            t:eq(FK.Step({ fishing = true, pole = true, noWater = true }), nil, "not with no water in front of you")
            moving = true
            t:eq(FK.Step(ctx), nil, "not while you walk")
            moving, busy = false, true
            t:eq(FK.Step(ctx), nil, "not with your line out, or an enemy targeted")
            busy = false
            -- Eating it: nothing is cast, that would stand you up.
            FK.Step(ctx)
            if FK.offer then FK.offer.n = ns.api.Count(4593) + 1 end
            eating = true
            s = FK.Step(ctx)
            t:ok(s and s.type == "wait" and s.item == nil, "while you eat it: stay sitting, no second one and no cast")
            eating = false
        end)
        water({ bag = { BAUBLE } }, function() t:eq(FK.Step(ctx), nil, "a lure has its own press") end)
        water({ sold = { sold(BAUBLE, "Nerrist", 5) } }, function() t:eq(FK.Step(ctx), nil, "nothing for one still to be bought") end)
        water({ own = 130, bag = { CATFISH } }, function() t:eq(FK.Step(ctx), nil, "enough skill: the fish is yours to keep") end)
        water({ on = { ATE }, bag = { CATFISH } }, function() t:eq(FK.Step(ctx), nil, "on you: not again") end)
    end) end) end)
    t:runs("whether you're busy", FK.Busy)
    t:eq(ns:Get("action", "fish:boost").get, FK.Step, "one of Flow's actions")
end)

ns:Register("test", "step tooltip: the Fishing step says what to put on to fish here, without Ctrl", function(t)
    local step = { key = "skill:Fishing", kind = "skill", prof = "Fishing", text = "Fish 123 -> 150", points = {} }
    local function now(goal) return ns.stepTip.Now({ goal }) end
    water({ bag = { CATFISH } }, function()
        t:eq(now(step), "7 points short: eat a Bristle Whisker Catfish (+8 for 15 min) and fish here.", "too low, with a fish that makes it up")
        t:eq(now({ key = "skill:Mining", kind = "skill", points = {} }), nil, "not on another profession's step")
        t:eq(now({ key = "skill:Fishing", points = {}, blockedBy = "needs a Fishing Pole" }), "Blocked: needs a Fishing Pole", "locked: that comes first")
        local tt = ns.nav._textTooltip()
        ns.stepTip.Overview(tt, step, {})
        has(t, table.concat(tt.lines, " / "), "7 points short: eat a Bristle Whisker Catfish", "in the overview itself")
    end)
    water({}, function() t:eq(now(step), nil, "nothing to put on: the step is elsewhere, nothing to add") end)
    water({ bag = { CATFISH }, own = 130 }, function() t:eq(now(step), nil, "skill enough: nothing") end)
end)

ns:Register("test", "fishing spots: a boost in your bags keeps the Fishing step here, a lure sold near is bought first", function(t)
    local FS, N = ns.fishSpots, ns.nav
    -- One spot in another zone your own skill can fish, a short walk off.
    local spots = { { map = 1431, x = 0.5, y = 0.5 } }
    with(ns.db, "fishSpots", spots, function() with(N, "ToWorld", function(_, _, x, y) return 0, x * 100, y * 100 end, function()
    with(ns.places, "TrainersFor", function() return {} end, function() with(ns, "transit", nil, function()
        water({}, function()
            local a = FS.Spots(123)
            t:ok(a and not a.anywhere and a.points[1].map == 1431, "too low here: the other zone, as before")
        end)
        water({ bag = { CATFISH } }, function()
            local a = FS.Spots(123)
            has(t, a.where, "any water in Stranglethorn Vale", "a fish that makes it up: here")
            t:ok(a.anywhere and not a.buy, "wherever you are, nothing to buy")
            has(t, a.details[1], "eat a Bristle Whisker Catfish (+8 for 15 min) and fish here", "and it says what to eat")
        end)
        water({ on = { ATE } }, function()
            local a = FS.Spots(123)
            has(t, a.where, "Stranglethorn Vale", "eaten: still here, not off to the other zone")
            has(t, a.details[1], "131 with what's on you", "with why")
        end)
        water({ sold = { sold(CRAWLERS, "Nerrist", 320, 250) } }, function()
            local a = FS.Spots(123)
            t:ok(a.anywhere and a.buy and a.buy.id == 6530, "one sold near you: here too, bought first")
            local g = ns.skillPlan:LureGoal("Fishing", a.buy)
            t:ok(g and g.key == "buy:6530" and g.kind == "merchant" and g.cost == 250 and g.npcs[1] == "Nerrist" and g.points[1].map == STV, "a step of its own, at that vendor, with its price")
        end)
        spots[2] = { map = STV, x = 0.2, y = 0.2 }
        water({ bag = { CATFISH } }, function()
            local a = FS.Spots(123)
            t:ok(not a.anywhere and a.points[1].map == STV, "a spot of yours in this zone: that one")
        end)
        water({}, function() t:eq(FS.Spots(123).points[1].map, 1431, "but not with nothing to put on") end)
    end) end) end) end)
end)
