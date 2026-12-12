-- Self-tests for the pull record (0.35.866: Rotation/PullRecord.lua): what every Flow button held at the
-- pull, and the rule that put each press there. Same harness as Modules/Tests.lua (ns:Register("test",
-- ...)); the buttons here are stand-in tables (no secure frame is touched), what they stand in for is
-- Flow's own, and every saved table they touch is put back.
--
-- "Button 1's key was Claw alone, Prowl was on a modifier, and Cower was locked on button 2 (E). The
-- diagnostics don't keep what each button held at the pull, so the chain can't be shown."

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- A stand-in button: GetAttribute from a table; any SetAttribute is counted (none may come).
local function fakeButton(attrs, sets)
    return {
        GetAttribute = function(_, name) return attrs[name] end,
        SetAttribute = function() sets.n = sets.n + 1 end,
        IsShown = function() return true end,
    }
end

-- The fight from the report: Cat Form, Claw locked on button 1's key, Prowl on its Ctrl + Shift,
-- Cower on button 2's key; button 3's key held back (it would drop the form); a potion on button 4.
local function scene(sets)
    local frames = {
        fakeButton({ type = "spell", spell = "Claw",
            ["*type-heal"] = "spell", ["*spell-heal"] = "Rake",
            ["*type-ctrl"] = "spell", ["*spell-ctrl"] = "Ferocious Bite",
            ["*type-more"] = "spell", ["*spell-more"] = "Prowl",
            ["*type-emerg"] = "spell", ["*spell-emerg"] = "Moonfire" }, sets),
        fakeButton({ type = "spell", spell = "Cower" }, sets),
        fakeButton({ ["shift-type1"] = "spell", ["shift-spell1"] = "Dash" }, sets),
        fakeButton({ ["ctrl-shift-type1"] = "item", ["ctrl-shift-item1"] = "item:929" }, sets),
    }
    local ctx = {
        lock = "Claw",
        plan = {
            [1] = { key = { spell = "Claw" }, shift = { spell = "Rake" }, ctrl = { spell = "Ferocious Bite" }, more = { spell = "Prowl" } },
            [2] = { key = { spell = "Cower" } },
            [3] = { shift = { spell = "Dash" } },
            [4] = { more = { item = "item:929" } },
        },
        why = { [1] = { key = "pin", shift = "deal", ctrl = "deal", more = "fill" }, [2] = { key = "deal" }, [3] = { shift = "fill" }, [4] = { more = "rare" } },
        byId = {
            ["spell:Rake"] = { score = 98, from = "list" }, ["spell:Ferocious Bite"] = { score = 97, from = "list" },
            ["spell:Prowl"] = { score = 94.6, from = "list" }, ["spell:Cower"] = { score = 95, from = "list" },
            ["spell:Dash"] = { score = 96, from = "list" }, ["item:929"] = { score = 80, from = "potion" },
        },
        held = { [3] = "Regrowth" },
    }
    return function(b) return frames[b] end, ctx
end

ns:Register("test", "pull record: one entry per button and press at a simulated pull, each naming its rule", function(t)
    local PR = ns.pullRecord
    local sets = { n = 0 }
    local frames, ctx = scene(sets)
    local rec = PR.Take(frames, ctx, 4)
    local n, named = 0, 0
    for b = 1, 4 do
        t:ok(rec.buttons[b] ~= nil, "button " .. b .. " is in the record")
        for _, slot in ipairs(PR.SLOTS) do
            local e = rec.buttons[b] and rec.buttons[b].presses[slot]
            if e then n = n + 1 end
            if e and type(e.rule) == "string" and e.rule ~= "" then named = named + 1 end
        end
    end
    t:eq(n, 20, "4 buttons x 5 presses: 20 entries")
    t:eq(named, 20, "every one names a rule")
    local p1, p2 = rec.buttons[1].presses, rec.buttons[2].presses
    t:ok(p1.key.what == "Claw" and p1.key.rule == "lock" and p1.key.score == 100, "button 1's key: Claw, the pull lock")
    t:ok(p1.shift.what == "Rake" and p1.shift.rule == "deal" and p1.shift.score == 98 and p1.shift.from == "list", "Shift: dealt from the class's list, its score")
    t:ok(p1.more.what == "Prowl" and p1.more.rule == "fill" and p1.more.score == 95, "Ctrl + Shift: Prowl, filled (score rounded)")
    t:eq(p1.alt.rule, "?", "Alt holds Moonfire, which the plan didn't give it: ?")
    t:ok(p2.key.what == "Cower" and p2.key.rule == "deal", "button 2's key: Cower, dealt")
    t:eq(p2.shift.rule, "empty", "button 2's Shift: empty")
    local p3 = rec.buttons[3].presses
    t:ok(p3.key.rule == "held" and p3.key.note == "Regrowth", "button 3's key held back: it says which spell")
    t:ok(p3.shift.what == "Dash" and p3.shift.rule == "fill", "button 3's Shift (shift-spell1)")
    local p4 = rec.buttons[4].presses
    t:ok(p4.more.rule == "rare" and p4.more.from == "potion", "button 4's Ctrl + Shift (ctrl-shift-item1): the potion, rare")
    t:eq(sets.n, 0, "the record set no attribute")
end)

ns:Register("test", "pull record: stealthed, the key is the opener and the list is the stealth one", function(t)
    local PR = ns.pullRecord
    local _, ctx = scene({ n = 0 })
    ctx.stealthed = true
    ctx.lock = "Ravage"
    t:eq((PR.Rule(1, "key", { spell = "Ravage" }, ctx)), "stealth", "the opener on the key")
    t:eq(select(3, PR.Rule(1, "more", { spell = "Prowl" }, ctx)), "list:stealth", "Prowl from the list turned round for stealth")
    ctx.stealthed, ctx.lock = false, nil
    ctx.pick = "Wrath"
    t:eq((PR.Rule(1, "key", { spell = "Wrath" }, ctx)), "pick", "no pull lock: the rotation's pick")
    ctx.helper = "Moonfire"
    t:eq((PR.Rule(1, "key", { spell = "Moonfire" }, ctx)), "helper", "the game's assistant spell")
    ctx.form = { ctrl = "Swipe" }
    t:eq((PR.Rule(1, "ctrl", { spell = "Swipe" }, ctx)), "form", "the form driver's spell for this press")
    t:eq((PR.Rule(2, "ctrl", { spell = "Swipe" }, ctx)), "?", "only button 1 follows the form")
    local rule, _, _, note = PR.Rule(2, "alt", { spell = "Rake" }, ctx)
    t:ok(rule == "?" and note == "plan: b1 S", "on another press than the plan's: says where the plan had it")
    ctx.pole = true
    t:eq((PR.Rule(2, "key", { item = "item:6256" }, ctx)), "pole", "button 2 is your weapon back")
end)

-- 0.35.903: the record's "no list" form came from the form you were in, even for a test's own pull (a
-- reload in Travel Form failed "/flow buttons pull: a line per button"); and the pulls kept span days
-- and versions, so each says its day and Flow's version.
ns:Register("test", "pull record: a made-up pull gets no form from you; each pull says its day and version", function(t)
    local PR = ns.pullRecord
    local frames, ctx = scene({ n = 0 })
    local rec = PR.Take(frames, ctx, 4)
    t:eq(rec.noList, nil, "the test's own context has no form without a list: none, whatever form you're in")
    ctx.noList = { form = "Aquatic Form", spells = { "Wrath" }, more = 0 }
    t:eq(PR.Take(frames, ctx, 4).noList, ctx.noList, "the context's own is kept")
    t:ok(type(rec.day) == "string" and rec.day:match("^%d%d%-%d%d$") ~= nil, "the day: " .. tostring(rec.day))
    t:ok(rec.v ~= nil, "Flow's version: " .. tostring(rec.v))
    t:eq(PR.When({ at = "21:30:10", day = "12-10", v = "0.35.903" }), "12-10 21:30:10 v0.35.903", "as words")
    t:eq(PR.When({ at = "21:30:10" }), "21:30:10", "one kept from before: the time only")
    t:ok(PR.Line({ id = 3, at = "21:30:10", day = "12-10", v = "0.35.903", buttons = {} }):find("^#3 12%-10 21:30:10 v0%.35%.899 ") ~= nil, "the [pull] line starts with it")
    local okC, live = pcall(PR.Context, PR.Situation())
    t:ok(okC and type(live) == "table", "the live context still reads: " .. tostring(not okC and live or ""))
end)

ns:Register("test", "pull record: the last 20 are kept, numbered", function(t)
    local PR = ns.pullRecord
    local store = {}
    for i = 1, 25 do PR.Push(store, { at = tostring(i), buttons = {} }, PR.MAX) end
    t:eq(PR.MAX, 20, "about 20")
    t:eq(#store.list, 20, "20 kept")
    t:eq(store.list[1].id, 6, "the oldest dropped first")
    t:eq(store.list[20].id, 25, "the newest last")
    t:eq(store.next, 26, "the next number")
end)

ns:Register("test", "pull record: the diagnostics get a [pull] line, a death the last pull's", function(t)
    local PR = ns.pullRecord
    local frames, ctx = scene({ n = 0 })
    local rec = PR.Take(frames, ctx, 4)
    rec.id = 7
    local line = PR.Line(rec)
    t:ok(line:find("#7 ", 1, true) ~= nil, "numbered: " .. line)
    t:ok(line:find("b1 K:Claw(lock 100)", 1, true) ~= nil, "button 1's key and its rule")
    t:ok(line:find("CS:Prowl(fill 95 list)", 1, true) ~= nil, "Ctrl + Shift with its score and source")
    t:ok(line:find("b3 K:-(held Regrowth)", 1, true) ~= nil, "a held key says what it held back")
    t:ok(line:find("b2 K:Cower(deal 95 list)", 1, true) ~= nil, "button 2's key")
    with(ns.db, "pulls", { list = { rec }, next = 8 }, function()
        local lines = PR.Lines()
        t:ok(lines[1]:find("^situation now: ") ~= nil, "the snapshot starts with the situation now")
        t:eq(lines[2], "[pull] " .. line, "then a [pull] line per pull kept")
        t:ok(PR.DeathLine():find("keys at the pull: #7", 1, true) ~= nil, "a death's line carries the last pull")
        local pl = PR.PrintLines()
        t:ok(#pl == 6 and pl[2]:find("button 1: key Claw(lock 100)", 1, true) ~= nil, "/flow buttons pull: a line per button")
    end)
    with(ns.db, "pulls", { list = {}, next = 1 }, function()
        t:ok(PR.DeathLine():find("not recorded", 1, true) ~= nil, "no pull yet: says so")
    end)
    -- The pull itself: one record saved and one "[pull]" line in the log (Flow's own log stood in for).
    local logged = {}
    local store = { list = {}, next = 1 }
    with(ns.db, "pulls", store, function()
        with(ns, "Log", function(_, cat, msg) logged[#logged + 1] = { cat, msg } end, function()
            PR.OnPull()
        end)
    end)
    t:eq(#store.list, 1, "the pull is kept")
    t:ok(logged[1] and logged[1][1] == "pull" and tostring(logged[1][2]):find("^#1 ") ~= nil, "and logged as [pull]")
end)

ns:Register("test", "pull record: reading the real buttons changes no secure attribute", function(t)
    local PR = ns.pullRecord
    local names = {}
    for b = 1, #PR.FRAMES do
        for _, n in pairs(PR.Names(b)) do
            for _, a in pairs(n) do names[#names + 1] = a end
            names[#names + 1] = (n.type:gsub("type", "unit"))
        end
    end
    local function snap()
        local out = {}
        for b = 1, #PR.FRAMES do
            local f = PR.Frame(b)
            for _, a in ipairs(names) do out[#out + 1] = tostring(f and f.GetAttribute and f:GetAttribute(a)) end
        end
        return table.concat(out, "|")
    end
    local before = snap()
    local ok, rec = pcall(PR.Take, nil, nil, #PR.FRAMES)
    t:ok(ok and type(rec) == "table", "the record is taken from the real buttons: " .. tostring(not ok and rec or ""))
    t:eq(snap(), before, "every attribute as it was")
end)

ns:Register("test", "pull record: the plan says why each press got its step", function(t)
    local BP = ns.buttonPlan
    local fight = BP.KindsOf({ "fight" })
    local cands = {
        { step = { spell = "Rake" }, kind = "attack", score = 98, from = "list" },
        { step = { spell = "Dash" }, kind = "attack", score = 97, from = "list" },
        { step = { spell = "Rebirth" }, kind = "rez", score = 70, rare = true },
        { step = { spell = "Thorns" }, kind = "buff", score = 75 },
    }
    local plan, why = BP.Allocate(cands, {
        { b = 1, kinds = fight, fights = true, keyHeld = true, pinned = { key = { spell = "Claw" } } },
        { b = 2, kinds = BP.KindsOf({ "healOthers" }), only = true },
    }, {})
    t:eq(why[1].key, "pin", "button 1's key: pinned")
    t:ok(plan[1].shift and plan[1].shift.spell == "Rake" and why[1].shift == "deal", "Rake dealt to Shift")
    t:ok(plan[1].ctrl and plan[1].ctrl.spell == "Dash" and why[1].ctrl == "deal", "Dash dealt to Ctrl")
    t:ok(plan[1].more and plan[1].more.spell == "Thorns" and why[1].more == "fill", "Thorns (another job's) filled Ctrl + Shift")
    t:eq(why[2].key, "up", "button 2's only spell (rare Rebirth, dealt to Alt) moved up into its key")
    t:ok(plan[2].key and plan[2].key.spell == "Rebirth" and why[2].alt == nil, "(it's Rebirth, and Alt is empty again)")
    local ok, p, w, byId = pcall(BP.Explain, true, false)
    t:ok(ok and type(p) == "table" and type(w) == "table" and type(byId) == "table", "BP.Explain gives the plan, why and the candidates")
end)

ns:Register("test", "click: /flow buttons pull prints the last pull", function(t)
    local PR = ns.pullRecord
    local asked = 0
    with(PR, "PrintLines", function() asked = asked + 1; return {} end, function()
        local ok, err = pcall(ns.commands.buttons, "pull")
        t:ok(ok, "it runs: " .. tostring(err))
    end)
    t:eq(asked, 1, "it asks the pull record")
end)
