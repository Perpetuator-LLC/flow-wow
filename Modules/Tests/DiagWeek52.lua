-- Self-tests for 26.52.5 to 26.52.8, from the diagnostics of 23 Dec (a druid of 36 in Desolace and Stonetalon, 26.51.47).
-- Same harness as Modules/Tests.lua; nothing of the game's is stood in for, and what a test touches is put back.
--   "food was offered but no button on screen showed it" x58      -> BP.Allocate: a passing step takes another press
--   "button 2: it showed one thing and cast another" x27          -> Au.Judge: a plain press can send only its own
--   "the arrow's way for one step flipped back and forth" x124    -> N.TakeTrail, N.TrailLeadsOk, N.NextWay, RW.Moved
--   "[nav] trip: you flew to Thunder Bluff ..." (a test's flight)  -> D.TestLogBack: a test's lines leave your log

local _, ns = ...

-------------------------------------------------------------------------------
-- 26.52.5: food after a fight, when the route's thing to use has the key
-------------------------------------------------------------------------------

ns:Register("test", "buttons: food after a fight gets a press when the route's thing to use has the Rest button's key", function(t)
    local BP = ns.buttonPlan
    -- Button 4 as the snapshot had it: Cures, Buffs, Rest, Out in the world, every press some spell's home.
    local function buttons()
        return {
            { b = 1, kinds = { attack = true, utility = true }, fights = true, keyHeld = true, keyRepeat = true },
            { b = 4, kinds = { cure = true, buff = true, group = true, food = true, bandage = true, world = true } },
        }
    end
    local world = { item = "item:6290", kind = "use" }
    local food = { item = "item:5468", kind = "heal", food = true, rest = true, label = "Eat: Bloodbelly Fish" }
    local function cands(thornsDue, cureDue)
        return {
            { step = world, kind = "world", score = 200, due = true, from = "route", now = true },
            { step = food, kind = "food", score = 88, due = true, from = "rest", now = true },
            { step = { spell = "Mark of the Wild", kind = "buff", unit = "player" }, kind = "buff", score = 75, from = "buff" },
            { step = { spell = "Thorns", kind = "buff", unit = "player" }, kind = "buff", score = 74.9, from = "buff",
              due = thornsDue or nil, now = thornsDue and "soft" or nil },
            { step = { spell = "Abolish Poison", kind = "dispel", unit = "player" }, kind = "cure", score = cureDue and 85 or 59, from = "cure", due = cureDue or nil },
            { step = { spell = "Remove Curse", kind = "dispel", unit = "player" }, kind = "cure", score = cureDue and 84 or 58, from = "cure", due = cureDue or nil },
        }
    end
    local function homes()
        return {
            ["spell:Mark of the Wild"] = { b = 4, slot = "shift" },
            ["spell:Thorns"] = { b = 4, slot = "ctrl" },
            ["spell:Abolish Poison"] = { b = 4, slot = "alt" },
            ["spell:Remove Curse"] = { b = 4, slot = "more" },
        }
    end
    local function where(plan, id)
        for _, slot in ipairs(BP.SLOTS) do
            local s = plan[4] and plan[4][slot]
            if s and BP.Id(s) == id then return slot end
        end
    end
    local foodId = BP.Id(food)
    t:ok(foodId ~= nil, "food has an id: " .. tostring(foodId))
    -- (26.52.25: it took Mark of the Wild's press, and Alt + F ate a fish. Every press here is a buff's or a cure's
    -- own, so the food takes the key from the route's thing to use until you've eaten.)
    local plan, why, waits = BP.Allocate(cands(false, false), buttons(), {}, homes())
    local at = where(plan, foodId)
    t:ok(at ~= nil, "the food is on button 4 (it was placed nowhere): " .. tostring(at))
    t:eq(at, "key", "the key, from the route's thing to use: every press is a spell's own")
    t:eq(why[4][at or "key"], "now", "taken for as long as it's wanted")
    t:ok(waits[BP.Id(world)] ~= nil, "the route's thing to use waits, and the diagnostics say why")
    local function kept(p, when)
        for id, h in pairs(homes()) do t:eq(where(p, id), h.slot, when .. ": " .. id .. " keeps its own press") end
    end
    kept(plan, "nothing else due")
    -- Thorns off (due), then everything due (a poison, a curse): the same, never dropped and never on a spell's press.
    plan = BP.Allocate(cands(true, false), buttons(), {}, homes())
    t:eq(where(plan, foodId), "key", "Thorns due: the same"); kept(plan, "Thorns due")
    plan = BP.Allocate(cands(true, true), buttons(), {}, homes())
    t:ok(where(plan, foodId) ~= nil, "everything due: the food is still on the button: " .. tostring(where(plan, foodId))); kept(plan, "everything due")
    -- A press nobody calls home: the route's keeps the key, the food goes there.
    local h = homes(); h["spell:Remove Curse"] = nil
    local four = cands(false, false); table.remove(four)
    plan = BP.Allocate(four, buttons(), {}, h)
    t:eq(plan[4].key and BP.Id(plan[4].key), BP.Id(world), "a free press: the route's thing to use keeps the key (it came first)")
    t:eq(where(plan, foodId), "more", "and the food is on the free one")
    -- No route step: as before, the food takes the key.
    local c = cands(false, false)
    table.remove(c, 1)
    plan = BP.Allocate(c, buttons(), {}, homes())
    t:eq(plan[4].key and BP.Id(plan[4].key), foodId, "no route step: the food is on the key, as since 0.35.948")
    -- A buff that's off (soft) doesn't take a press this way: it waits on its own.
    t:ok(BP.PASSING.rest and BP.PASSING.route and not BP.PASSING.buff, "only passing steps (food, the route's) take another press")
end)

-------------------------------------------------------------------------------
-- 26.52.6: the press audit: another key's cast isn't this press's
-------------------------------------------------------------------------------

ns:Register("test", "buttons: the press audit doesn't put another key's cast down to a plain press that agreed", function(t)
    local Au = ns.audit
    local fb = { icon = "Ferocious Bite", set = "Ferocious Bite", plain = true }
    t:eq(Au.Judge(fb, "Claw"), "nothing", "icon and attribute Ferocious Bite, Claw went off: another key's (it was 'something else')")
    t:eq(Au.Judge({ icon = "Starfire", set = "Starfire", plain = true }, "Wrath"), "nothing", "Starfire pressed, Wrath sent: button 1's, not this press's")
    t:eq(Au.Judge(fb, "Ferocious Bite"), "ok", "its own spell: ok")
    t:eq(Au.Judge(fb, nil), "nothing", "no cast: nothing")
    t:eq(Au.Judge({ icon = "Moonfire", set = "Wrath", plain = true }, "Wrath"), "key", "icon and attribute apart: still caught (the real fault)")
    t:eq(Au.Judge({ icon = "Moonfire", set = "Wrath", plain = true }, "Thorns"), "other", "apart, and a third spell: still something else")
    t:eq(Au.Judge({ icon = "Healing Touch", set = "Healing Touch" }, "Wrath"), "other", "not known to be a plain press: as before")
    t:eq(Au.Judge({ icon = "item:6450", set = "item:6450", plain = true }, "First Aid", function() return "First Aid" end), "ok",
        "an item that casts its own spell: ok")
end)

-------------------------------------------------------------------------------
-- 26.52.7: the arrow's way: a margin and a hold
-------------------------------------------------------------------------------

ns:Register("test", "route: the arrow's way for a step has a margin and a hold, so a step or two doesn't flip it", function(t)
    local N, RW = ns.nav, ns.routeWatch
    t:ok(N.WAY_HOLD > RW.HOW_SECS, "the hold is longer than a flip's window: a held way can't flip")
    -- Taiga Wisemane, 23 Dec 21:53: 550 yd straight; the trail from one spot 1266, from the next 800.
    t:eq(N.TakeTrail(1266, 550, false, false, false, false, nil), false, "1266 against 550: too long")
    t:eq(N.TakeTrail(800, 550, false, false, false, false, nil), true, "800 against 550, nothing chosen yet: a trail")
    local take, why = N.TakeTrail(800, 550, false, false, false, true, nil)
    t:ok(take == false and why == "margin", "straight already: 800 isn't enough better to turn onto the trail (" .. tostring(why) .. ")")
    t:eq(N.TakeTrail(650, 550, false, false, false, true, nil), true, "straight already, a clearly shorter trail: taken")
    take, why = N.TakeTrail(650, 550, false, false, false, true, 5)
    t:ok(take == false and why == "held", "but not 5 s after the way last changed: it holds")
    t:eq(N.TakeTrail(650, 550, false, false, false, true, N.WAY_HOLD + 1), true, "after the hold: taken")
    t:eq(N.TakeTrail(1266, 550, false, false, true, false, 3), true, "a trail being followed, 3 s after it was taken: kept")
    t:eq(N.TakeTrail(1266, 550, false, false, true, false, nil), false, "kept only within its give after the hold")
    t:eq(N.TakeTrail(900, 550, true, false, false, true, 2), true, "a step indoors keeps its trail in, hold or not")
    -- A walk past spots that give a trail just over and just under the limit: the way doesn't change back and forth.
    local way, flips, last = nil, 0, nil
    local trails = { 830, 820, 830, 815, 835, 810, 828 }   -- the limit is 825 (1.5 x 550)
    for i, tr in ipairs(trails) do
        local now = i * 1.0
        local straight = way and way.how ~= "path"
        local had = way and way.how == "path"
        local held = way and way.at > -math.huge and (now - way.at) or nil
        local how = N.TakeTrail(tr, 550, false, false, had, straight, held) and "path" or "direct"
        if last and how ~= last then flips = flips + 1 end
        last = how
        way = N.NextWay(way, "s", how, now)
    end
    t:ok(flips <= 1, "trails of 810 to 835 yd against a limit of 825, a second apart: at most one change, not a flip: " .. flips)
    -- The record: a change for the same step starts the hold; another step starts again.
    local w = N.NextWay(nil, "a", "direct", 10)
    t:eq(w.at, -math.huge, "the first way for a step: no hold")
    w = N.NextWay(w, "a", "path", 11)
    t:eq(w.at, 11, "a change of way: held from now")
    t:eq(N.NextWay(w, "a", "path", 15).at, 11, "the same way: still from then")
    t:eq(N.NextWay(w, "b", "direct", 16).at, -math.huge, "another step: no hold")
    -- A trail that bends away a few steps on isn't taken.
    local toward = { { 10, 0 }, { 30, 0 }, { 50, 0 }, { 70, 0 }, { 90, 0 } }
    local bends = { { 10, 0 }, { 30, 0 }, { 28, 30 }, { 22, 50 }, { 15, 66 } }
    t:ok(N.TrailLeadsOk(toward, 0, 0, 500, 0), "a trail straight at the step: it leads")
    t:ok(not N.TrailLeadsOk(bends, 0, 0, 500, 0), "a trail that turns off at a right angle a few steps on: not taken")
    -- The step's spot moving (the next portal, a giver walking) is a new start, not a flip.
    t:eq(RW.HowChange({ key = "s", how = "direct", prev = "path", at = 10, target = "step", pt = { wx = 0, wy = 0 } }, "s", "path", 12, nil, "step", { wx = 300, wy = 0 }),
        "new", "the step's spot moved 300 yd: a new start")
    t:eq(RW.HowChange({ key = "s", how = "direct", prev = "path", at = 10, target = "step", pt = { wx = 0, wy = 0 } }, "s", "path", 12, nil, "step", { wx = 20, wy = 0 }),
        "flip", "moved 20 yd: still a flip")
    t:ok(not RW.Moved(nil, { wx = 1, wy = 1 }), "no spot kept: not moved")
end)

-------------------------------------------------------------------------------
-- 26.52.8: a test's lines leave your log
-------------------------------------------------------------------------------

ns:Register("test", "diag: what a self-test logs leaves your log once it ends, and is kept apart", function(t)
    local D = ns.diag
    local log = { "a", "b", "c", "b" }
    t:eq(D.TakeOut(log, { "b" }), 1, "one line out")
    t:ok(log[1] == "a" and log[2] == "b" and log[3] == "c" and log[4] == nil, "the latest copy came out")
    t:eq(D.TakeOut(log, { "zz" }), 0, "a line not there: nothing")
    t:ok(D.KEEP_IN_LOG.blocked, "a blocked action stays in your log whoever set it off")
    local d = ns.db and ns.db.diag
    if not (d and d.log) then return end
    local mark = "a test's own line " .. tostring(math.random(1e6))
    ns:Log("tests", mark)
    t:ok(d.log[#d.log] and d.log[#d.log]:find(mark, 1, true) ~= nil, "while the test runs it's in the log (a test may read it)")
    D.TestLogBack()
    local still = false
    for _, l in ipairs(d.log) do if l:find(mark, 1, true) then still = true end end
    t:ok(not still, "once the test is over: out of your log")
    t:ok(d.testLog and d.testLog[#d.testLog] and d.testLog[#d.testLog]:find(mark, 1, true) ~= nil, "and in the tests' own")
end)
