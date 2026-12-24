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
    -- Nothing due but the two passing ones: the route's on the key, the food on the first press whose owner can wait.
    local plan, why = BP.Allocate(cands(false, false), buttons(), {}, homes())
    t:eq(plan[4].key and BP.Id(plan[4].key), BP.Id(world), "the route's thing to use keeps the key (it came first)")
    local at = where(plan, foodId)
    t:ok(at ~= nil, "the food is on a press of button 4 (it was placed nowhere): " .. tostring(at))
    t:eq(at, "shift", "Shift, the easiest press, whose own spell (Mark of the Wild, on you) can wait")
    t:eq(why[4][at or "shift"], "now", "taken for as long as it's wanted")
    t:eq(where(plan, "spell:Thorns"), "ctrl", "Thorns keeps its own press")
    -- Thorns off (due): the food still takes a press whose owner isn't due, and Thorns keeps its own.
    plan = BP.Allocate(cands(true, false), buttons(), {}, homes())
    t:eq(where(plan, foodId), "shift", "Thorns due: the food takes Mark of the Wild's press, not Thorns'")
    t:ok(where(plan, "spell:Thorns") ~= nil, "and Thorns is still on a press")
    -- Every owner due (cures for a poison and a curse, Thorns off): the food is still placed, never dropped.
    plan = BP.Allocate(cands(true, true), buttons(), {}, homes())
    t:ok(where(plan, foodId) ~= nil, "everything due: the food is still on a press: " .. tostring(where(plan, foodId)))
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
