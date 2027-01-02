-- Self-tests for 26.53.4's buff cycle (Modules/Rotation/BuffCycle.lua): the key of the button with Buffs offers what's
-- missing out of a fight, one thing a press, then your form again. Same harness as Modules/Tests.lua; anything they
-- touch is put back.
--   "just like single button click through and it'll automatically target everybody in the group and buff them"
--   "why isn't that just flashing saying, hey, you need thorns, hey, you need this other one?"

local _, ns = ...
local with = ns.tests.With
local function has(t, s, words, msg) t:ok(type(s) == "string" and s:find(words, 1, true) ~= nil, msg .. ": " .. tostring(s)) end

ns:Register("test", "buff cycle: when a buff waits, for every class: each form, moving and still, an enemy near or far", function(t)
    local H = ns.buffCycle.Held
    t:eq(H({}), nil, "nothing going on: now")
    t:eq(H({ form = "Cat Form", moving = true }), nil, "a form you fight from, running: now (casting takes you out, the way back is next)")
    has(t, H({ inCombat = true }), "fight", "a fight: never")
    has(t, H({ stealthed = true }), "hidden", "prowling: never")
    -- (26.53.296) "I was just riding around and it wasn't telling me to buff": yours don't wait for that, moving or still.
    local R = ns.buffCycle.Riding
    for _, s in ipairs({ { travel = "Travel Form" }, { travel = "Ghost Wolf" }, { mounted = true } }) do
        local name = s.travel or "on a mount"
        t:ok(H(s) == nil and R(s) == nil, name .. ", standing still: now, for anybody")
        s.moving = true
        t:eq(H(s), nil, name .. ", on the move: yours, now")
        has(t, R(s), "stand still", name .. ", on the move: somebody else's, food and elixirs wait")
    end
    t:eq(R({ form = "Cat Form", moving = true }), nil, "in a form you fight from nothing waits for that")
    has(t, H({ taxi = true }), "flight", "on a flight: no")
    has(t, H({ busy = true }), "eating", "eating: it would stop it")
    has(t, H({ hostile = true, near = true }), "pull comes first", "an enemy near enough to pull")
    has(t, H({ hostile = true }), "pull comes first", "the game won't say how near: as if near")
    t:eq(H({ hostile = true, near = false }), nil, "one far off holds nothing")
    local N = ns.buffCycle.NearOf
    t:eq(N(true, false), true, "within 28 yards: near")
    t:eq(N(false, true), true, "your pull reaches it: near")
    t:eq(N(false, nil), false, "not within 28 yards: far")
    t:eq(N(nil, nil), nil, "not said")
    ns.buffCycle.stand = nil   -- (the game asked, not a test's own state)
    t:runs("your own state now", ns.buffCycle.HeldNow, {})
    -- Travel or Aquatic Form go by what the form is for (FormsNoList.lua), so no form's name stands in the rule.
end)

ns:Register("test", "buff cycle: the way back into the form casting took you out of", function(t)
    local BC = ns.buffCycle
    local function shift(f) return f:find("Form", 1, true) ~= nil end
    local last = { spell = "Thorns", at = 100 }
    local back = BC.AfterForm(nil, last, "Cat Form", nil, shift, 100.3)
    t:eq(back and back.form, "Cat Form", "Thorns took you out of Cat Form: that's where you go back")
    t:eq(BC.AfterForm(nil, last, "Cat Form", nil, shift, 110), nil, "a form you left yourself, later: nothing")
    t:eq(BC.AfterForm(nil, nil, "Cat Form", nil, shift, 100), nil, "no buff cast: nothing")
    t:eq(BC.AfterForm(nil, last, "Battle Stance", nil, shift, 100.3), nil, "a stance isn't left by casting")
    t:eq(BC.AfterForm(back, last, nil, "Bear Form", shift, 105), nil, "you took a form yourself: forgotten")
    t:eq(BC.AfterForm(back, last, nil, nil, shift, 105), back, "else kept, through the next buffs")
    local s = BC.BackStep(back, 105, nil)
    t:ok(s and s.spell == "Cat Form" and s.kind == "form", "offered")
    has(t, s and s.reason, "Back into Cat Form", "in words")
    t:eq(BC.BackStep(back, 105, "Cat Form"), nil, "in a form: not offered")
    t:eq(BC.BackStep(back, 100.3 + BC.BACK, nil), nil, "after a while: not any more")
end)

-- The plan for one moment: buttons 1 (attacks) and 4 (cures, buffs, rest, out in the world; Flow Look's key), out of a fight.
local FROM = { rez = { "rez", 99 }, rest = { "food", 88, true }, route = { "world", 200, true }, wait = { "world", 60, true }, buff = { "buff", 78 },
               friend = { "group", 76.5 }, groupbuff = { "group", 76 }, buffitem = { "buff", 65, true }, back = { "buff", 64 } }
local function moment(due, look, looking)
    local BP = ns.buttonPlan
    local cands = { { step = { spell = "Mark of the Wild", standby = true }, kind = "buff", score = 19, from = "nextoff" } }
    for i, d in ipairs(due) do
        local f = FROM[d[1]]
        if d[1] == "buff" then d[2].keepUp = true end
        cands[#cands + 1] = { step = d[2], kind = f[1], score = f[2] - i * 0.01, due = true, from = d[1] == "wait" and "route" or d[1], now = f[3] or "soft",
                              drops = d.drops, through = d.through, keyOnly = d[1] == "back" or nil }
    end
    local buttons = { { b = 1, kinds = { attack = true }, fights = true, keyHeld = true },
                      { b = 4, kinds = { cure = true, buff = true, group = true, food = true, world = true, rez = true }, keyHeld = look, lookKey = look } }
    if look then BP.Lend(buttons, looking) end
    BP.BuffsFirst(cands, { low = true, near = false, buffsOn = function(b) return b == 4 end })
    local plan, why = BP.Allocate(cands, buttons, {}, {})
    return plan[4].key, plan[4], why[4]
end

ns:Register("test", "buff cycle: the order on the key, one thing a press until all are on", function(t)
    local all = {
        { "rez", { spell = "Revive", unit = "party1" } }, { "rest", { item = "item:1", rest = true } }, { "buff", { spell = "Mark of the Wild" } }, { "buff", { spell = "Thorns" } },
        { "groupbuff", { spell = "Mark of the Wild", unit = "party2", target = "Tessa" } }, { "buffitem", { item = "item:2" } }, { "back", { spell = "Cat Form" } },
    }
    local want = { "Revive", "item:1", "Mark of the Wild", "Thorns", "Mark of the Wild", "item:2", "Cat Form" }
    for i = 1, #want do
        local key = moment(all)
        t:eq(key and (key.spell or key.item), want[1], "press " .. i)
        if i == 5 then t:eq(key and key.target, "Tessa", "and that one is on Tessa") end
        table.remove(all, 1); table.remove(want, 1)
        if #want == 0 then break end
    end
    -- (26.53.41: "own buffs before the rest of Out in the world": it was the other way round.)
    t:eq(moment({ { "route", { item = "item:21" } }, { "buff", { spell = "Thorns" } } }).spell, "Thorns", "something to do in reach: after your buffs")
    t:eq(moment({ { "route", { item = "item:21" } } }).item, "item:21", "and there the moment they're on")
    t:eq(moment({ { "wait", { spell = "Travel Form", canWait = true } }, { "buff", { spell = "Thorns" } } }).spell, "Thorns", "a form to travel in waits for them")
    t:eq(moment({ { "buff", { spell = "Thorns" }, drops = true, through = true } }).spell, "Thorns", "one that may is")
    t:eq(moment({ { "buff", { spell = "Thorns" }, drops = true, through = true }, { "rest", { item = "item:1", rest = true } } }).item, "item:1", "hurt: food first, as before")
    -- Your form again is the key's alone: no press learns it.
    local _, row = moment({ { "rest", { item = "item:1", rest = true } }, { "back", { spell = "Cat Form" } } })
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do t:ok(not row[slot] or row[slot].spell ~= "Cat Form", "not on " .. slot) end
    -- Orders of the things out in the world: tracking and a form to travel in can wait, a corpse can't.
    local X = ns.actions
    t:ok(X.CanWait({ order = 80 }) and not X.CanWait({ order = 0.2 }) and not X.CanWait({}), "by the action's own order")
end)

ns:Register("test", "buff cycle: Flow Look's key is lent to what's due, and is its own again after", function(t)
    local key = moment({ { "buff", { spell = "Thorns" } } }, true, true)
    t:eq(key and key.spell, "Thorns", "a buff off: on the key, though Flow Look has a mob to look for")
    key = moment({}, true, true)
    t:eq(key, nil, "nothing due: the key is Flow Look's (no default is dealt to it)")
    key = moment({ { "route", { item = "item:22" } } }, true, true)
    t:eq(key, nil, "a mob to look for: your route's things leave it the key")
    key = moment({ { "route", { item = "item:23", atHand = true } } }, true, true)
    t:eq(key and key.item, "item:23", "but a corpse in reach takes it")
    key = moment({ { "route", { item = "item:22" } } }, true, false)
    t:eq(key and key.item, "item:22", "nothing to look for: your route's too")
    -- What the key is bound to.
    local L = ns.look
    local plan = L.KeyPlan(nil, { "F" }, true, true)
    t:eq(plan[1] and plan[1].how, "macro", "Flow Look's: its macro")
    plan = L.KeyPlan(nil, { "F" }, true, true, true)
    t:eq(plan[1] and plan[1].how, "idle", "lent: a click on the button itself")
    t:eq(#plan, 1, "once")
    plan = L.KeyPlan("T", { "F" }, true, true, true)
    t:eq(#plan, 2, "Flow Look's own key as well as before")
end)

ns:Register("test", "buff cycle: a group of five, some covered: one buff for everybody, then the next, a press each", function(t)
    local E = ns.rotation
    local mark, thorns = { spell = "Mark of the Wild" }, { spell = "Thorns" }
    local list = { mark, thorns }
    local units, wants, on = {}, {}, { ["Ada:Thorns"] = true, ["Cy:Mark of the Wild"] = true }
    for i, n in ipairs({ "Ada", "Bo", "Cy", "Di" }) do units[i] = { name = n }; wants[i] = { [mark] = true, [thorns] = true } end
    local function covered(u, r) return on[u.name .. ":" .. r.spell] == true end
    local far = {}
    local function ready(_, u) return not far[u.name] end
    local said = {}
    for _ = 1, 20 do
        local r, u = E.GroupNext(list, units, wants, covered, ready)
        if not r then break end
        said[#said + 1] = r.spell:sub(1, 1) .. ":" .. u.name
        on[u.name .. ":" .. r.spell] = true   -- (cast)
    end
    t:eq(table.concat(said, " "), "M:Ada M:Bo M:Di T:Bo T:Cy T:Di", "each who lacks it, each once, and Thorns for all")
    on, far = {}, { Ada = true }
    local r, u, lacks = E.GroupNext(list, units, wants, covered, ready)
    t:ok(r == mark and u.name == "Bo", "one out of reach is passed over")
    t:eq(#lacks, 3, "who's left")
    -- In a raid: your own party has all of them before anybody else.
    units[1].rest, units[2].rest, far, said = true, true, {}, {}
    for _ = 1, 20 do
        local r2, u2 = E.GroupNext(list, units, wants, covered, ready)
        if not r2 then break end
        said[#said + 1] = r2.spell:sub(1, 1) .. ":" .. u2.name
        on[u2.name .. ":" .. r2.spell] = true
    end
    t:eq(table.concat(said, " "), "M:Cy M:Di T:Cy T:Di M:Ada M:Bo T:Ada T:Bo", "your party first")
    t:runs("your raid's parties are read", E.SubgroupNow, 2)
end)

ns:Register("test", "buff cycle: low on mana your group's buffs stop, and say so", function(t)
    local E = ns.rotation
    local list = { { spell = "Thorns", who = function() return true end } }
    local ctx = { fightType = "solo" }
    local share = 0.9
    local stopWas, saidWas = E.groupStop, E.groupStopSaid
    E.groupStop, E.groupStopSaid = nil, GetTime()   -- (no chat line from a test)
    -- (26.53.6) On any set-up: whichever button has Buffs asks for your group, and button 1's own ask gives nothing while
    -- that's another one (ExtraButton.lua). The test asked as button 1 always, and failed with Buffs on button 4.
    local J, X = ns.buttons, ns.extraButtons
    local on = 1
    local function ask(as1)
        local s
        with(J, "Count", function() return 4 end, function() with(J, "Has", function(b, job) return b == on and job == "buffs" end, function()
        with(E, "GroupHeld", function() return nil end, function() with(E, "GroupUnits", function() return { { unit = "party1", name = "Ada", kind = "tank" } } end, function()
        with(E, "GroupCovered", function() return false end, function() with(E, "Knows", function() return true end, function()
        with(E, "Ready", function() return true end, function() with(E, "ManaShare", function() return share end, function()
            E.ClearGroupCache()
            if on == 1 or as1 then s = E:GroupBuff(ctx, { groupBuffs = list }, 5000)
            else for _, x in ipairs(X.Steps(on, ctx, { groupBuffs = list }) or {}) do if x.unit == "party1" then s = s or x end end end
            E.ClearGroupCache()
        end) end) end) end) end) end) end) end)
        return s
    end
    for _, b in ipairs({ 1, 4 }) do
        on, share = b, 0.9
        local where = ", Buffs on button " .. b
        local s = ask()
        t:ok(s and s.unit == "party1" and s.target == "Ada", "mana enough: on Ada, by unit, your own target stays" .. where)
        t:eq(E.groupStop, nil, "nothing to say" .. where)
        share = 0.2
        t:eq(ask(), nil, "low: the group's wait (yours don't: they aren't asked here)" .. where)
        has(t, E.groupStop, "low on mana", "and why" .. where)
        has(t, E.groupStop, "Ada still lacks one", "and who's left" .. where)
        share = 0.9
        t:ok(ask() ~= nil and E.groupStop == nil, "after a drink it goes on" .. where)
    end
    t:eq(ask(true), nil, "button 1's own ask: nothing, they're button 4's")
    has(t, E.GroupStopText({ "A", "B", "C", "D" }), "A, B and 2 more still lack one", "many")
    E.groupStop, E.groupStopSaid = stopWas, saidWas
end)

ns:Register("test", "buff cycle: cast on them a moment ago is on, and someone out of reach waits a moment", function(t)
    local E, BC = ns.rotation, ns.buffCycle
    local u = { unit = "party1", name = "Flowtest Tessa", guid = "Flowtest-guid-2" }
    local rule = { spell = "Thorns", minutes = 10, rebuff = 30 }
    local function none() return false, 0 end
    t:eq(E.GroupCovered(u, rule, 1000, none), false, "missing")
    E.buffMemory[u.guid] = { Thorns = 999.5 }
    t:eq(E.GroupCovered(u, rule, 1000, none), true, "cast half a second ago: on, the next press is for the next one")
    t:eq(E.GroupCovered(u, rule, 1005, none), false, "the game's list still says no: missing again")
    E.buffMemory[u.guid] = nil
    local store = { [u.guid] = { Thorns = 1000 } }
    t:ok(BC.Skipped(u, "Thorns", 1005, store), "out of reach: the others first")
    t:ok(not BC.Skipped(u, "Mark of the Wild", 1005, store), "for that spell only")
    t:ok(not BC.Skipped(u, "Thorns", 1000 + BC.SKIP, store), "then asked again")
    local g = { SPELL_FAILED_OUT_OF_RANGE = "Zu weit", SPELL_FAILED_AURA_BOUNCED = "Stronger one there", SPELL_FAILED_LINE_OF_SIGHT = "Nicht im Blickfeld", SPELL_FAILED_LOWLEVEL = "Zu niedrig" }
    t:eq(BC.NoOf("Zu weit", g), "far", "out of range, in the game's own words")
    t:eq(BC.NoOf("Nicht im Blickfeld", g), "far", "out of sight")
    t:eq(BC.NoOf("Zu niedrig", g), "low", "too low for your rank")
    t:eq(BC.NoOf("Not enough mana", g), nil, "anything else: not about them")
    t:eq(BC.NoOf(nil, g), nil, "nothing said")
    local was = BC.mine["Flowtest Ward"]
    BC.mine["Flowtest Ward"] = 1000
    t:ok(BC.JustMine("Flowtest Ward", 1001) and not BC.JustMine("Flowtest Ward", 1003), "your own the same")
    BC.mine["Flowtest Ward"] = was
    local def = { groupBuffs = { { spell = "Thorns" } }, dispels = { { spell = "Remove Curse" } }, priority = {} }
    t:ok(BC.Ours(def, "Thorns") and BC.Ours(def, "Remove Curse") and not BC.Ours(def, "Cat Form") and not BC.Ours(nil, "Thorns"), "a buff, a cure; not a form")
end)

ns:Register("test", "buff cycle: one buff item, the one you used last", function(t)
    local BI = ns.buffItems
    local food, ribs, elixir, stone = { id = 1, sub = 5, name = "Fish", spell = "Food" }, { id = 2, sub = 5, name = "Ribs", spell = "Food" },
        { id = 3, sub = 2, name = "Elixir", spell = "Agility" }, { id = 4, sub = 6, name = "Rough Sharpening Stone", spell = "Sharpen" }
    local bag = { food, ribs, elixir, stone }
    local on = {}
    local function active(spell, item) if item then return on[item.id] or false end return on[spell] or false end
    local function ask(used, items, now, enchanted) local it, why = BI.Suggest(items or bag, used, now or 10000, active, 7, enchanted or false); return it and it.name, why end
    t:eq(ask({}), "Fish", "none used yet: the best you carry")
    on[BI.WELL_FED] = true
    t:eq(ask({}), nil, "and with that on nothing more: never through the elixirs in a row")
    on = { [3] = true }
    t:eq(ask({}), nil, "an elixir on: the same")
    on = {}
    t:eq(ask({ [2] = 9000, [1] = 500 }), "Ribs", "the food you ate last")
    t:eq(ask({ [3] = 9000, [2] = 500 }), "Elixir", "or the elixir, if that was last")
    on = { [3] = true }
    t:eq(ask({ [3] = 9000, [2] = 500 }), nil, "it's on: nothing, the ribs of long ago aren't next")
    on = {}
    local both = { [2] = 9000, [3] = 9100 }
    t:eq(ask(both), "Ribs", "used together last time: one,")
    on = { [BI.WELL_FED] = true }
    t:eq(ask(both), "Elixir", "then the other,")
    on[3] = true
    t:eq(ask(both), nil, "then done")
    on = {}
    t:eq(ask({ [9] = 9000, [2] = 500 }), nil, "the last one used up a while ago: it may be on you still")
    t:eq(ask({ [9] = 9000, [2] = 500 }, nil, 9000 + BI.STILL_ON), "Ribs", "long ago: the last of those you carry")
    t:eq(ask({ [9] = 100 }), "Fish", "none of those you've used left: the best you carry,")
    on = { [BI.WELL_FED] = true }
    t:eq(ask({ [9] = 100 }), nil, "and one is enough then too")
    on = {}
    t:eq(ask({ [4] = 9000 }), "Rough Sharpening Stone", "a stone for your weapon")
    t:eq(ask({ [4] = 9000 }, nil, nil, true), nil, "that has one on")
    -- Seen from the bags: its spell went off and one fewer is there.
    local used = {}
    local was, is = { [1] = { n = 5, spell = "Food" }, [2] = { n = 3, spell = "Food" } }, { [1] = { n = 5 }, [2] = { n = 2 } }
    t:eq(BI.NoteUsed(used, was, is, { Food = 100 }, 777, 101), 2, "the ribs, by the count (two foods have one spell)")
    t:eq(used[2], 777, "and when")
    t:eq(BI.NoteUsed(used, was, is, { Food = 50 }, 888, 101), nil, "sold or banked: not used")
    t:eq(BI.NoteUsed(used, nil, is, {}, 888, 101), nil, "the first look")
    t:runs("the diagnostics' line", BI.UsedLines)
end)

ns:Register("test", "buff cycle: the next one stands on the key as soon as one is cast", function(t)
    local BB, X = ns.buffButton, ns.extraButtons
    local mark, thorns, omen = { spell = "Mark of the Wild" }, { spell = "Thorns" }, { spell = "Omen of Clarity" }
    local cast = {}
    local function just(s) return cast[s] == true end
    local a, more = BB.Uncast(mark, { thorns, omen }, just)
    t:ok(a == mark and #more == 2, "none cast: as they were")
    cast["Mark of the Wild"] = true
    a, more = BB.Uncast(mark, { thorns, omen }, just)
    t:ok(a == thorns and #more == 1 and more[1] == omen, "the first cast: Thorns, though the list is a moment old")
    cast.Thorns, cast["Omen of Clarity"] = true, true
    t:eq(BB.Uncast(mark, { thorns, omen }, just), nil, "all cast: none")
    local friends = { spell = "Mark of the Wild", unit = "target" }
    t:eq(BB.Uncast(friends, nil, just), friends, "one for a friend isn't yours")
    -- Letting go of the key after the last one doesn't run Flow Look's macro.
    local P = ns.buttonsStay.pressedAt
    local was = P[4]
    P[4] = 100
    t:eq(X.StillPressed({ flowLent = true }, 4, 100.2), true, "just pressed: still the button's")
    t:eq(X.StillPressed({ flowLent = true }, 4, 101), false, "then Flow Look's again")
    t:ok(not X.StillPressed({}, 4, 100.2), "it was never lent: Flow Look's all along")
    P[4] = was
end)

ns:Register("test", "buff cycle: what the key offered is written down, with the person and why", function(t)
    local BC = ns.buffCycle
    local log = {}
    t:ok(BC.Note(log, BC.OfferText({ spell = "Thorns", target = "Ada", reason = "Thorns for Ada (tank): missing or running out" }), "12:00", "Cat Form"), "noted")
    has(t, log[1].text, "Thorns on Ada", "the person")
    has(t, log[1].text, "missing or running out", "and why")
    t:ok(not BC.Note(log, log[1].text, "12:01"), "the same again: not twice")
    has(t, BC.OfferText(nil, "Thorns is missing, but you're hidden"), "nothing: Thorns is missing", "nothing, and why")
    for i = 1, 60 do BC.Note(log, "x" .. i, "12:02") end
    t:eq(#log, BC.KEEP, "the last twenty")
    has(t, BC.NothingWhy({ { spell = "Mark" }, { spell = "Thorns", why = "you're hidden" } }, function(e) return e.spell end), "Thorns is missing, but you're hidden", "the first that waits")
    t:eq(BC.NothingWhy({}, tostring), nil, "nothing missing")
    t:runs("a look now", BC.Look)
    local text = table.concat(BC.Lines(), "\n")
    has(t, text, "buff cycle", "the diagnostics have it")
    -- The icon says for whom.
    t:eq(ns.extraButtons.StepWords({ spell = "Thorns", kind = "buff", unit = "party1", target = "Ada" }), "Ada", "the name under the button")
    t:eq(ns.extraButtons.StepWords({ spell = "Thorns", kind = "buff", unit = "player" }), "", "none for yourself")
end)

ns:Register("test", "buff cycle: the edge pulses while it's offered, and has its own colour again after", function(t)
    local tex = UIParent:CreateTexture(nil, "BACKGROUND")
    local BC, back = ns.buffCycle, 0
    local function restore() back = back + 1 end
    t:runs("on", BC.Glow, tex, true, restore)
    t:ok(ns.pulse.Has(tex), "on the beat")
    t:runs("still on", BC.Glow, tex, true, restore)
    t:runs("off", BC.Glow, tex, false, restore)
    t:ok(not ns.pulse.Has(tex), "off it")
    t:runs("still off", BC.Glow, tex, false, restore)
    t:eq(back, 1, "its colour put back once")
    tex:Hide()
    -- Button 1 with the Buffs job: the same, by what stands on it.
    t:ok(BC.On1({ kind = "buff", spell = "Thorns" }, true), "a buff on button 1: yes")
    t:ok(BC.On1({ kind = "form", spell = "Cat Form", reason = "Back into Cat Form" }, true), "your form again: yes")
    t:ok(not BC.On1({ kind = "buff", spell = "Thorns" }, false), "Buffs is another button's: no")
    for _, s in ipairs({ { kind = "damage" }, { kind = "heal" }, { kind = "buff", rest = true }, { kind = "buff", standby = true }, { kind = "action" } }) do
        t:ok(not BC.On1(s, true), "not " .. s.kind)
    end
    t:runs("nothing on it", BC.Glow1, nil, nil)
    local BB = ns.buffButton
    t:eq(BB.NotSoon({ item = "item:1", soon = true }), nil, "an elixir with no fight ahead isn't offered")
    t:ok(BB.NotSoon({ item = "item:1" }) ~= nil, "with one it is")
end)
