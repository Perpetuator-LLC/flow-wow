-- Self-tests for 26.53.41: out of a fight a buff of yours that's off is what the Buffs button offers, on its key, on screen,
-- until it's cast (ButtonsStay.lua BS.Keeps, ButtonPlan.lua BP.BuffsFirst, BuffButton.lua, BuffCycle.lua, BuffWatch.lua).
-- Same harness as Modules/Tests.lua; anything they touch is put back.
--   "The flow buttons still aren't suggesting that I use the buffs when my buffs fall off ... In the world one or the buff
--    one should just automatically default become the buff I need at the time ... As long as I'm out of combat."

local _, ns = ...
local with = ns.tests.With
local function has(t, s, words, msg) t:ok(type(s) == "string" and s:find(words, 1, true) ~= nil, msg .. ": " .. tostring(s)) end

-- Button 9 (nobody has one) as the buttons ask it, its state put back after.
local function asButton9(fn)
    local BS = ns.buttonsStay
    local keep = { BS.state[9], BS.pressedAt[9], BS.quietCount[9], BS.wakeAt, BS.wakeWhy }
    BS.state[9], BS.pressedAt[9], BS.quietCount[9], BS.wakeAt = nil, nil, nil, 0
    local ok, err = pcall(with, ns.db, "buttonsQuiet", nil, fn)
    BS.state[9], BS.pressedAt[9], BS.quietCount[9], BS.wakeAt, BS.wakeWhy = keep[1], keep[2], keep[3], keep[4], keep[5]
    if not ok then error(err, 0) end
end

ns:Register("test", "buff stays: ten minutes off out in the world, still up; in a city it goes quiet, and is up on leaving", function(t)
    local BS, E = ns.buttonsStay, ns.rotation
    local ids, steps = { "spell:Test Ward" }, { { spell = "Test Ward", kind = "buff", keepUp = true } }
    local city = false
    asButton9(function() with(E, "Resting", function() return city end, function()
        local up = true
        for now = 100, 700, 5 do up = up and not BS.Quiet(9, ids, now, false, steps) end
        t:ok(up, "off for ten minutes, never pressed: on screen all the time")
        has(t, BS.state[9].keeps, "a buff of yours is off", "and why is kept for the diagnostics")
        city = true
        t:ok(not BS.Quiet(9, ids, 710, false, steps), "into a city: shown a while")
        t:ok(BS.Quiet(9, ids, 710 + BS.QUIET_AFTER, false, steps), "then quiet, as before")
        city = false
        t:ok(not BS.Quiet(9, ids, 715 + BS.QUIET_AFTER, false, steps), "out of it: up at once")
        -- Food left alone still goes quiet: only what BS.Keeps names stays.
        t:ok(not BS.Quiet(9, { "item:1" }, 2000, false, { { item = "item:1", rest = true } }), "the buff cast, food due: shown afresh")
        t:ok(BS.Quiet(9, { "item:1" }, 2000 + BS.QUIET_AFTER, false, { { item = "item:1", rest = true } }), "and goes when it's left alone")
    end) end)
end)

ns:Register("test", "buff stays: what never goes quiet is said in one place", function(t)
    local BS, X = ns.buttonsStay, ns.extraButtons
    has(t, BS.Keeps({ spell = "Thorns", keepUp = true }, false), "buff of yours", "a buff you keep up, in the world")
    t:eq(BS.Keeps({ spell = "Thorns", keepUp = true }, true), nil, "not in a city or an inn")
    t:eq(BS.Keeps({ spell = "Prowl", kind = "buff" }, false), nil, "one for the moment may")
    has(t, BS.Keeps({ item = "item:1", here = true }, false), "quest's item", "a quest's item where it's used")
    t:eq(BS.Keeps({ item = "item:1" }, false), nil, "elsewhere it may")
    t:eq(BS.Keeps(nil, false), nil, "nothing")
    -- Buttons 3 and 4 hand their due steps on, whichever press they're on.
    local ward = { spell = "Test Ward", kind = "buff", keepUp = true }
    local _, _, due = X.DueWhy({ { item = "item:1", kind = "heal", rest = true }, nil, ward }, false, false)
    local why, s = BS.KeepsAny(due, false)
    t:ok(why ~= nil and s == ward, "off, and on Ctrl because food has the key: the button stays")
    _, _, due = X.DueWhy({ nil, { spell = "Test Ward", kind = "buff", standby = true } }, false, false)
    t:eq(BS.KeepsAny(due, false), nil, "a buff that's on, there to have: no reason to stay")
    local words = table.concat(BS.Lines(100), "\n")
    has(t, words, "never a buff of yours that's off out in the world", "the diagnostics say the rule")
    has(t, BS.CHOICES[1].tip, "until you cast it", "and the choice's words")
end)

-- A button with Buffs, Rest, Cures and Out in the world, in one moment. have: { [name] = true } of what's due.
local function key(have, o)
    local BP = ns.buttonPlan
    o = o or {}
    local cands = {}
    local function add(name, step, kind, score, from, now)
        if have[name] then cands[#cands + 1] = { step = step, kind = kind, score = score, from = from, now = now, due = true } end
    end
    add("item", { item = "item:77", key = "quest:item", kind = "action" }, "world", 200, "route", true)
    add("loot", { type = "interact", key = "loot:corpse", label = "Loot", urgent = true, kind = "action", atHand = true }, "world", 200, "route", true)
    add("res", { spell = "Test Rise", unit = "target", key = "res:target", kind = "action", urgent = true }, "world", 200, "route", true)
    add("dead", { spell = "Test Rise", unit = "party1" }, "rez", 99, "rez", "soft")
    add("cure", { spell = "Test Cure" }, "cure", 85, "cure", "soft")
    add("food", { item = "item:5", kind = "heal", rest = true }, "food", 88, "rest", true)
    add("ward", { spell = "Test Ward", kind = "buff", keepUp = true }, "buff", 78, "buff", "soft")
    add("skin", { spell = "Test Skin", kind = "buff", keepUp = true }, "buff", 77.99, "buff", "soft")
    add("theirs", { spell = "Test Ward", unit = "party1" }, "group", 76, "groupbuff", "soft")
    add("elixir", { item = "item:9" }, "buff", 65, "buffitem", true)
    add("heal", { spell = "Test Heal", kind = "heal" }, "heal", 95, "quick")
    add("attack", { spell = "Test Strike", kind = "damage" }, "attack", 100, "order")
    local kinds = { cure = true, buff = true, group = true, food = true, world = true, rez = true, heal = true, attack = true }
    local buttons = { { b = 4, kinds = kinds, fights = true, keyHeld = o.look, lookKey = o.look } }
    if o.look then BP.Lend(buttons, true) end
    BP.BuffsFirst(cands, { low = o.low or false, near = o.near or false, buffsOn = function() return true end })
    local k = BP.Allocate(cands, buttons, {}, o.homes or {})[4].key
    return k and (k.spell or k.item or k.label) or nil
end

ns:Register("test", "buff stays: two buffs off and a quest's item to use: buff, buff, then the item", function(t)
    for _, look in ipairs({ false, true }) do
        local where = look and " (the key lent by Flow Look)" or ""
        local have = { item = true, ward = true, skin = true, elixir = true, theirs = true, loot = false }
        t:eq(key(have, { look = look }), "Test Ward", "the first" .. where)
        have.ward = nil
        t:eq(key(have, { look = look }), "Test Skin", "cast: the next" .. where)
        have.skin = nil
        if not look then t:eq(key(have), "item:77", "both on: the item at once, before your group's and an elixir") end
        have.item = nil
        t:eq(key(have, { look = look }), "Test Ward", "then your group's" .. where)
        have.theirs = nil
        t:eq(key(have, { look = look }), "item:9", "and the elixir" .. where)
    end
    t:eq(key({ loot = true, ward = true }), "Test Ward", "something to loot waits for a buff too")
    t:eq(key({ res = true, ward = true }), "Test Rise", "a dead friend you target doesn't")
    t:eq(key({ dead = true, ward = true, item = true }), "Test Rise", "nor one of your group")
    t:eq(key({ cure = true, ward = true, item = true }), "Test Cure", "nor a poison on you")
    t:eq(key({ food = true, ward = true, item = true }, { low = true }), "item:5", "nor food when you're really hurt")
    t:eq(key({ food = true, ward = true, item = true }), "Test Ward", "food for a scratch, or a drink, waits")
    t:eq(key({ food = true, item = true }), "item:77", "with your buffs on the order is what it was")
end)

ns:Register("test", "buff stays: a heal or an attack that's due keeps the key from a buff only when you're hurt or a pull is near", function(t)
    local function homes(id) return { [id] = { b = 4, slot = "key" } } end
    local heal, hit = "spell:Test Heal", "spell:Test Strike"
    t:eq(key({ heal = true, ward = true }, { homes = homes(heal) }), "Test Ward", "a scratch: the buff has it")
    t:eq(key({ heal = true, ward = true }, { homes = homes(heal), low = true }), "Test Heal", "really hurt: your heal keeps it")
    t:eq(key({ attack = true, ward = true }, { homes = homes(hit) }), "Test Ward", "an enemy targeted far off: the buff")
    t:eq(key({ attack = true, ward = true }, { homes = homes(hit), near = true }), "Test Strike", "near enough to pull, on a button that fights: your opener")
    -- Button 1, where Flow's pick and a step out in the world meet.
    local BP = ns.buttonPlan
    local buff, spell = { spell = "Test Ward", keepUp = true }, { spell = "Test Strike" }
    t:ok(BP.ActionFirst({ key = "loot:corpse", urgent = true }, spell) and not BP.ActionFirst({ key = "loot:corpse", urgent = true }, buff), "a corpse: before a spell, after a missing buff")
    t:ok(BP.ActionFirst({ key = "fish:reel", urgent = true }, buff) and BP.ActionFirst({ key = "res:target", urgent = true }, buff), "a bite, a dead friend: before it")
    t:ok(BP.ActionFirst({ key = "quest:item" }, nil) and not BP.ActionFirst({ key = "quest:item" }, spell), "else as before")
end)

ns:Register("test", "buff stays: each reason a buff waits ends by itself, with no fight in between", function(t)
    local BB, BC, E = ns.buffButton, ns.buffCycle, ns.rotation
    local now, ready, off = {}, true, true
    local function rule(name) return E.KeepRule{ spell = name, held = function() return BC.Held(now) end, missing = function() return off end } end
    local def = { priority = { rule("Test Ward"), rule("Test Skin") } }
    local ctx = { fightType = "solo" }
    with(E, "Knows", function() return true end, function() with(E, "Ready", function() return ready end, function() with(BB, "OnAction", function() return false end, function()
        for _, w in ipairs({ { stealthed = true }, { taxi = true }, { busy = true }, { hostile = true, near = true } }) do
            now = w
            local name = next(w)
            t:eq(#BB.DueBuffs(def, ctx), 0, name .. ": they wait")
            has(t, BB.HeldBuff(def, ctx), "Test Ward: ", name .. ": and which, and why, is known")
            now = {}
            local due = BB.DueBuffs(def, ctx)
            t:ok(#due == 2 and due[1].keepUp and due[2].keepUp, name .. " over: both due at the next look, as buffs to keep up")
            t:eq(BB.HeldBuff(def, ctx), nil, name .. " over: nothing waits")
        end
        -- (26.53.296) On the move on a mount or in a form to travel in: both are due, and stay so as you start and stop.
        for _, w in ipairs({ { mounted = true }, { travel = "Test Form" } }) do
            for _, moving in ipairs({ true, false, true }) do
                now = { mounted = w.mounted, travel = w.travel, moving = moving }
                local due = BB.DueBuffs(def, ctx)
                t:ok(#due == 2 and due[1].spell == "Test Ward" and due[2].spell == "Test Skin", (w.travel or "riding") .. (moving and ", moving" or ", still") .. ": both due, in their order")
                t:eq(BB.HeldBuff(def, ctx), nil, "none waits")
            end
        end
        now = {}
        ready = false
        t:eq(#BB.DueBuffs(def, ctx), 0, "no mana, or a cooldown: they wait")
        t:eq(BB.HeldBuff(def, ctx), nil, "and food or an elixir may be offered meanwhile")
        ready = true
        t:eq(#BB.DueBuffs(def, ctx), 2, "mana back: due")
        off = false
        t:eq(#BB.DueBuffs(def, ctx), 0, "on: nothing")
    end) end) end)
    -- A moment's wait never lets an item take the key; nor does the tick after a fight.
    t:eq(BB.ItemsWaitFor(nil, false), nil, "nothing of yours off: buff items as before")
    has(t, BB.ItemsWaitFor("Test Ward: you're hidden", false), "your own buffs come first", "one waits: the items wait with it")
    has(t, BB.ItemsWaitFor(nil, true), "fight has just ended", "just after a fight: your buffs are read first")
    t:eq(BB.ItemsWaitFor(nil, false, "you're riding"), "you're riding", "on the move on a mount: food and elixirs wait, whatever of yours is off")
end)

ns:Register("test", "buff stays: an enemy you target holds them only where the key is your opener's", function(t)
    local BC, J = ns.buffCycle, ns.buttons
    local ctx = { hostile = true, near = true }
    local where = 4
    with(J, "Where", function() return where end, function() with(BC, "Held", function(s) return s.hostile and s.near ~= false and BC.NEAR_WORDS or nil end, function()
        BC.stand = nil   -- (the game asked, not a test's own state)
        t:runs("your own state is read", BC.State)
        for _, b in ipairs({ 2, 3, 4 }) do where = b; t:eq(BC.HeldNow(ctx), nil, "Buffs on button " .. b .. ": a mob targeted and near holds nothing") end
        where = 1
        t:eq(BC.HeldNow(ctx), BC.NEAR_WORDS, "on button 1: the pull comes first")
    end) end)
end)

ns:Register("test", "buff stays: every class's own buffs, one a press until all are on, whatever the fight before was", function(t)
    local BB, E, A = ns.buffButton, ns.rotation, ns.api
    local on = {}
    local function buff(_, match)
        for name in pairs(on) do
            if (type(match) == "function" and match(name)) or match == name then return true, 9999 end
        end
        return false, 0
    end
    local counts = {}
    with(E, "Knows", function() return true end, function() with(E, "Ready", function() return true end, function() with(A, "Buff", buff, function()
    with(E, "HeldInFight", function() return nil end, function() with(ns.buffCycle, "HeldNow", function() return nil end, function()
        for class, def in ns:Each("rotation") do
            local lists = { solo = def.priority }
            for kind, list in pairs(def.priorities or {}) do lists[kind] = list end
            local first
            for kind in pairs(lists) do
                on = {}
                local cast = {}
                local ctx = { fightType = kind, role = "dps", engine = E }
                for _ = 1, 12 do
                    local s
                    for _, d in ipairs(BB.DueBuffs(def, ctx)) do if d.keepUp then s = d break end end
                    if not s then break end
                    cast[#cast + 1] = s.spell
                    on[s.spell] = true
                end
                local all = table.concat(cast, ", ")
                t:ok(#cast < 12, class .. ": it ends (" .. all .. ")")
                first = first or all
                t:eq(all, first, class .. ": the same buffs after any kind of fight (" .. kind .. ")")
                counts[#cast] = (counts[#cast] or 0) + 1
            end
        end
    end) end) end) end) end)
    t:ok(counts[0] and counts[1], "a class with none and one with one were among them")
end)

ns:Register("test", "buff stays: after dying, or a buff cast on a friend, Flow doesn't take it for on", function(t)
    local A = ns.api
    local memory, keep = A._castMemory, {}
    for k, v in pairs(memory) do keep[k] = v end
    wipe(memory)
    local ok, err = pcall(function()
        A.RememberCast("Thorns")
        t:eq((A._fromMemory("Thorns")), true, "cast on you: on, where the game hides your list")
        A.RememberCast("Mark of the Wild"); A.CastOnOther("Mark of the Wild")
        t:eq((A._fromMemory("Mark of the Wild")), false, "cast on a friend: not on you")
        A.RememberCast("Thorns"); A.CastOnOther("Thorns")
        t:eq((A._fromMemory("Thorns")), true, "yours, and then a friend's: yours still")
        A.RememberCast("Devotion Aura")
        A.ForgetCasts()
        t:eq((A._fromMemory("Thorns")), false, "you died: gone")
        t:eq((A._fromMemory("Devotion Aura")), true, "an aura has no end")
    end)
    wipe(memory)
    for k, v in pairs(keep) do memory[k] = v end
    if not ok then error(err, 0) end
end)

ns:Register("test", "buff stays: the session's sums, and a buff that should have been on a key is a problem once", function(t)
    local W = ns.buffWatch
    local totals, st, log, noted = {}, {}, {}, {}
    local e = { id = "own:Test Ward", kind = "own", spell = "Test Ward", ready = true }
    local item = { id = "item:food", kind = "food", name = "Fish", why = "x" }
    local function look(secs, why, o)
        e.why, e.held, e.turn, e.ready, e.off, e.noJob = why, nil, nil, true, nil, nil
        for k, v in pairs(o or {}) do e[k] = v end
        local world = not (o and o.city)
        e.city = nil
        W.Follow(st, log, { e, item }, 0, "")
        W.Count(totals, { e, item }, secs, world)
        W.Missed(st, { e, item }, secs, world, function(x) noted[#noted + 1] = W.MissedWords(x) end)
    end
    look(100, nil)
    look(200, "you're hidden", { held = "you're hidden" })
    look(200, "it can't be cast now", { ready = false })
    look(200, "Test Skin has button 4's key", { turn = true })
    look(200, "the rotation helper is off", { off = "x" })
    look(200, "no button of yours has the Buffs job", { noJob = true })
    look(300, "that button isn't on screen", { city = true })
    t:eq(#noted, 0, "waiting for a good reason, its turn, your own set-up, or in a city: no problem")
    look(59, "something else has the key")
    t:eq(#noted, 0, "under a minute: not yet")
    look(2, "something else has the key"); look(500, "something else has the key")
    t:eq(#noted, 1, "a minute: noted, once each time it's off")
    has(t, noted[1], "Test Ward was off and could be cast for 60 s", "in words that stay the same, so the list counts them")
    t:eq(totals["Test Ward"].off, 1661, "all the time off in the world, the city left out")
    t:eq(totals["Test Ward"].key, 100, "how much of it on a key you see")
    t:eq(totals["Fish"], nil, "your own buffs only")
    local lines = table.concat(W.TotalLines(totals), "\n")
    has(t, lines, "Test Ward: off 1661 s, 100 s of them on a key you see; else: 561 s something else has the key", "the diagnostics' line")
    has(t, W.TotalLines({})[1], "no buff of yours was off", "or none")
    -- Whose turn it is on the key.
    local before = ns.buttonPlan.BEFORE_BUFFS
    t:ok(W.TurnOf({ step = { keepUp = true } }, "now", before) and W.TurnOf({ step = {}, from = "cure" }, "now", before) and W.TurnOf(nil, "yours", before), "another buff, a cure, a spell you put there: it waits its turn")
    t:ok(not W.TurnOf({ step = { key = "quest:item" }, from = "route" }, "now", before) and not W.TurnOf({ step = {}, from = "buffitem" }, "now", before) and not W.TurnOf(nil, "home", before), "a quest's item, an elixir: no turn of theirs")
    t:runs("the look itself", W.Reason, { { id = "own:Test Ward", kind = "own", spell = "Test Ward", ready = true } })
end)
