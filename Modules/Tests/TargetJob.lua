-- Self-tests for the job "Flow Look's key" in a button's "Its jobs" (Rotation/Buttons.lua J.EXTRA_ONLY /
-- J.CanTake / J.LookHost, Rotation/ButtonPlan.lua BP.Buttons' held key, Rotation/ExtraButton.lua X.Host /
-- X.HostSteps / X.HostWhy, Nav/Look.lua L.Host / L.KeyPlan / L.JobNote). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)). No game function is stood in for; what a test changes is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function find(items, pattern)
    for _, it in ipairs(items or {}) do
        if type(it.text) == "string" and it.text:find(pattern) then return it end
    end
    return nil
end
local JOB_ROW = "^Flow Look's key"

-- The job: only buttons 3 and 4 take it, never on by itself, on one button at most whatever the tick "A job
-- is on one button only" says, and it does nothing until its button has a key.
ns:Register("test", "buttons: the job Flow Look's key is buttons 3 and 4 only, off until ticked, on one button, and waits for a key", function(t)
    local J = ns.buttons
    local def = ns:Get("buttonJob", "target")
    t:ok(def ~= nil, "the job is registered")
    t:ok(def and def.name:find("Flow Look's key", 1, true) ~= nil and not def.name:lower():find("target button", 1, true), "named for Flow Look's key, never \"target button\" (that's button 1)")
    t:eq(J.CanTake(1, "target"), false, "not on button 1"); t:eq(J.CanTake(2, "target"), false, "not on button 2")
    t:eq(J.CanTake(3, "target"), true, "button 3 can"); t:eq(J.CanTake(4, "target"), true, "button 4 can")
    t:eq(J.CanTake(1, "fight"), true, "other jobs are not held back")
    for _, role in ipairs({ "dps", "heal" }) do
        for n = 1, J.MAX do
            local map = { v = 2, count = n, btn = J.Default(n, role) }
            t:eq(#J.ButtonsOfMap(map, "target"), 0, role .. ", " .. n .. ": Flow's own set-up never has it")
        end
    end
    local one = { v = 2, count = 1, btn = J.Default(1, "dps") }
    t:eq(J.HasOf(one, 1, "target"), false, "one button: not 'every job' either")
    local map = { v = 2, count = 4, btn = J.Default(4, "dps") }
    local on1 = J.WithJobOn(map, 1, "target", true, false)
    t:eq(J.HasOf(on1, 1, "target"), false, "ticked on button 1: refused")
    local on4 = J.WithJobOn(map, 4, "target", true, false)
    t:eq(J.HasOf(on4, 4, "target"), true, "ticked on button 4: on")
    t:eq(J.ButtonsOfMap(on4, "target")[1], 4, "button 4 has it")
    -- (The tick passed in as off: the job is on one button by itself.)
    t:eq(J.OneOnly("target", false), true, "one button at most is the job's own rule")
    t:eq(J.OneOnly("buffs", false), false, "which the other jobs haven't, with the tick off")
    local on3 = J.WithJobOn(on4, 3, "target", true, false)
    t:eq(#J.ButtonsOfMap(on3, "target"), 1, "one button at a time, with the tick off too")
    t:eq(J.ButtonsOfMap(on3, "target")[1], 3, "the last tick holds it")
    t:eq(J.HasOf(J.WithJobOn(on4, 4, "target", false, false), 4, "target"), false, "and off again")
    local both = J._copyMap(on4)
    both.btn[3].jobs.target = true
    local tidy, moved = J.Tidy(both, false)
    t:ok(moved and #moved == 1 and moved[1].to == 4 and #J.ButtonsOfMap(tidy, "target") == 1, "a set-up with it on two: tidied to one when saved, tick off or on")
    local swapped = J.WithSwap(on4, 2, 4)
    t:eq(#J.ButtonsOfMap(swapped, "target"), 0, "swapped onto button 2: it doesn't come along")
    t:ok(J.Default(4, "dps")[4].jobs.target == nil, "never in the defaults")
    -- It waits for a key: no key, no host (Flow Look's small button stays, the plan deals the key as ever).
    local function keys(k1, k2) return function(_, n) return n == 2 and k2 or k1 end end
    t:eq(J.LookHostOf(on4, keys(nil, nil)), nil, "ticked, no key: nothing changes yet")
    t:eq(J.LookHostOf(on4, keys("", nil)), nil, "an empty key isn't one")
    t:eq(J.LookHostOf(on4, keys("F5", nil)), 4, "with a key: that button's key is Flow Look's")
    t:eq(J.LookHostOf(on4, keys(nil, "F6")), 4, "its second key counts")
    t:eq(J.LookHostOf(map, keys("F5", nil)), nil, "not ticked: no button")
    -- (Pull request 79) Flow Look's key as a button's only job, or beside others.
    local alone = J._copyMap(on4)
    alone.btn[4].jobs = { target = true }
    t:eq(J.LookAloneOf(alone, 4), true, "only Flow Look's key on button 4: alone")
    t:eq(J.LookAloneOf(on4, 4), false, "with its other jobs besides: not alone")
    t:eq(J.LookAloneOf(map, 4), false, "a button without the job: not alone")
    t:eq(J.LookAloneOf(alone, 3), false, "another button of the same map: not alone")
    t:eq(J.LookAlone(nil), false, "no jobs: not alone")
end)

-- (Pull request 79, 0.35.1047) "My 4th button that only has target as a job shows extra options though and
-- they are in the way." Nothing of the plan's fills such a button's Shift, Ctrl, Alt and Ctrl + Shift, so it
-- wears no small icons; a spell you gave one of its presses still stays there (and shows).
ns:Register("test", "button plan: a button whose only job is Flow Look's key takes no fillers, but keeps your own presses", function(t)
    local BP = ns.buttonPlan
    local jobs = { { "fight", "world" }, { "heal" }, { "target" } }
    local stub = { Count = function() return 3 end, JobsOf = function(b) return jobs[b] end, Only = function() return false end,
        LookHost = function() return 3 end }
    local pin = { spell = "Thorns" }
    local buttons = BP.Buttons(stub, { spell = "Claw" }, nil, { [3] = { alt = pin } })
    t:ok(buttons[3].only == true, "Flow Look's key alone: the plan treats it as Only these jobs")
    t:ok(not buttons[1].only and not buttons[2].only, "the other buttons as they were set")
    local out = BP.Allocate({
        { step = { spell = "Mark of the Wild" }, kind = "buff", score = 75, due = true },
        { step = { spell = "Wrath", unit = "target" }, kind = "attack", score = 70 },
        { step = { spell = "Hibernate" }, kind = "cc", score = 40, rare = true },
    }, { buttons[3] }, {})
    t:eq(out[3].alt, pin, "your own press stays")
    for _, slot in ipairs({ "key", "shift", "ctrl", "more" }) do
        t:eq(out[3][slot], nil, slot .. ": nothing of the plan's")
    end
    local mixed = BP.Buttons({ Count = function() return 3 end, JobsOf = function(b) return b == 3 and { "buffs", "target" } or { "fight" } end,
        Only = function() return false end, LookHost = function() return 3 end }, nil, nil, nil)
    t:ok(not mixed[3].only, "with another job beside it, the button is filled as before")
end)

-- The pull bug: out of a fight the button's steps were moved down a press by hand, and at the pull they
-- weren't, so in a fight its first step sat on the key, which Flow Look's macro has. Now the plan itself
-- keeps off that key (keyHeld, as it does for button 1's), so the presses are the same in a fight and out.
ns:Register("test", "button plan: a button whose key is Flow Look's keeps its jobs off that key, in a fight and out of one", function(t)
    local BP = ns.buttonPlan
    local jobs = { { "fight", "world" }, { "heal" }, { "buffs", "rest", "target" } }
    local function stub(host)
        return { Count = function() return 3 end, JobsOf = function(b) return jobs[b] end, Only = function() return false end,
            LookHost = function() return host end }
    end
    local pin, pin2 = { spell = "Thorns" }, { spell = "Mark of the Wild" }
    local buttons = BP.Buttons(stub(3), { spell = "Claw" }, nil, { [3] = { key = pin, shift = pin2 } })
    t:ok(buttons[1].keyHeld and not buttons[2].keyHeld and buttons[3].keyHeld, "button 1's key is Flow's pick, the host's is Flow Look's; button 2's is dealt")
    t:ok(buttons[3].lookKey and not buttons[1].lookKey, "and the plan says whose")
    t:ok(not (buttons[3].pinned and buttons[3].pinned.key) and buttons[3].pinned and buttons[3].pinned.shift == pin2, "a spell you gave that key waits; one on its Shift stays")
    local plain = BP.Buttons(stub(nil), { spell = "Claw" }, nil, { [3] = { key = pin } })
    t:ok(not plain[3].keyHeld and plain[3].pinned and plain[3].pinned.key == pin, "no host: button 3's key is dealt, and takes your pin, as ever")
    t:ok(BP.Sig(buttons) ~= BP.Sig(BP.Buttons(stub(nil), { spell = "Claw" }, nil, { [3] = { shift = pin2 } })), "each spell's press is learned again when the key becomes Flow Look's")
    t:ok(pcall(BP.Buttons, { Count = function() return 1 end, JobsOf = function() return { "fight" } end, Only = function() return false end }, nil, nil, nil),
        "a set of buttons that knows no host still plans")
    -- Dealt: out of a fight (buffs, food that's wanted now) and in one (attacks, heals), the key stays empty.
    local function deal(cands, homes)
        local host = { { b = 3, kinds = BP.KindsOf({ "buffs", "rest", "heal", "fight" }), fights = true, keyHeld = true, lookKey = true } }
        return BP.Allocate(cands, host, {}, homes)
    end
    local out = deal({
        { step = { item = "item:117", kind = "heal", rest = true }, kind = "food", score = 88, due = true, now = true },
        { step = { spell = "Mark of the Wild" }, kind = "buff", score = 75, due = true },
        { step = { spell = "Thorns" }, kind = "buff", score = 74 },
    }, { ["spell:Thorns"] = { b = 3, slot = "key" } })
    t:eq(out[3].key, nil, "out of a fight: nothing on the host's key, not food that's wanted now, not a spell that once had the key")
    local n = 0
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do if out[3][slot] then n = n + 1 end end
    t:eq(n, 3, "its three steps are on its Shift, Ctrl and the rest")
    local fight = deal({
        { step = { spell = "Wrath", unit = "target" }, kind = "attack", score = 90 },
        { step = { spell = "Healing Touch", kind = "heal" }, kind = "heal", score = 80 },
    })
    t:eq(fight[3].key, nil, "in a fight: the same, nothing on its key")
    t:ok(fight[3].shift ~= nil and fight[3].ctrl ~= nil, "and its attack and heal on Shift and Ctrl, where they are out of a fight")
    -- The button's own list: whatever built it, the key casts nothing.
    local X = ns.extraButtons
    local a, b2 = { spell = "A" }, { spell = "B" }
    local l = X.HostSteps({ a, b2 })
    t:ok(l[1] == nil and l[2] == b2, "the host's list: the key is left to Flow Look, the presses stay where they are")
    t:eq(X.HostSteps({ a }), nil, "only a key step: nothing left")
    t:eq(X.HostSteps(nil), nil, "nothing to start with")
    -- Staying up (ButtonsStay.lua): a name to look for keeps it, and never goes quiet; none: the button's own rules.
    local why, quiet = X.HostWhy(true, nil, false)
    t:ok(why == X.LOOK_WHY and quiet == false, "a name to look for keeps the host up with nothing else due")
    why, quiet = X.HostWhy(true, "Thorns on Shift is due (buff)", true)
    t:ok(why == X.LOOK_WHY and quiet == false, "and when a due buff has gone quiet: the key is how you target the mob")
    why, quiet = X.HostWhy(true, "Thorns on Shift is due (buff)", false)
    t:ok(why:find("Thorns", 1, true) ~= nil and quiet == false, "a due job that isn't quiet keeps its own words")
    why, quiet = X.HostWhy(false, "Thorns on Shift is due (buff)", true)
    t:ok(why:find("Thorns", 1, true) ~= nil and quiet == true, "nothing to look for: it goes quiet as any button")
    why = X.HostWhy(false, nil, false)
    t:eq(why, nil, "nothing to look for, nothing due: hidden (or kept by Always show)")
end)

-- What each key is bound to: with a host and nothing to look for, the host's key stays Flow's (it does
-- nothing) so the press never reaches whatever the game has on that key.
ns:Register("test", "look: the host button's key runs the macro, and stays Flow's with nothing to look for", function(t)
    local L = ns.look
    local keyOf = function(_, n) return ({ "F5", "" })[n] end
    local ks = L.HostKeys(4, keyOf)
    t:eq(#ks, 1, "the host's keys: the empty one is skipped"); t:eq(ks[1], "F5", "the first")
    t:eq(#L.HostKeys(nil, keyOf), 0, "no host: no keys")
    local plan, sig = L.KeyPlan("F4", { "F5", "F4" }, true, true)
    t:ok(#plan == 2 and plan[1].key == "F4" and plan[2].key == "F5", "each key once, Flow Look's own first")
    t:ok(plan[1].how == "macro" and plan[2].how == "macro", "a name to look for: both run the macro")
    plan = L.KeyPlan("F4", { "F5" }, true, false)
    t:ok(plan[1].how == "click" and plan[2].how == "click", "the macro couldn't be made: the press is counted on Flow Look's button, as before")
    local idle, sig2 = L.KeyPlan("F4", { "F5" }, false, true)
    t:ok(#idle == 1 and idle[1].key == "F5" and idle[1].how == "idle", "nothing to look for: the host's key stays Flow's and does nothing; Flow Look's own key is free, as ever")
    t:ok(sig ~= sig2 and sig2 ~= nil, "and the keys are bound again when that changes")
    local none, sig3 = L.KeyPlan("F4", {}, false, true)
    t:ok(#none == 0 and sig3 == nil, "no host, nothing to look for: no key bound (as before the job)")
    none = L.KeyPlan(nil, nil, true, true)
    t:eq(#none, 0, "no keys at all")
    -- The words on the host button.
    local _, line = L.HostView()
    t:ok(type(line) == "string" and line:find("^Key: ") ~= nil, "the host button says what its key does")
end)

-- The tip: what the job does, in full, and what's wrong now when the macro can't be made.
ns:Register("test", "look: the job's tip says key only, the macro it keeps, not checked in game, and Flow Look's error when the macro failed", function(t)
    local J, L = ns.buttons, ns.look
    local def = ns:Get("buttonJob", "target")
    local tip = def and def.tip or ""
    t:ok(tip:find("mouse click on the button does nothing", 1, true) ~= nil, "the key only: a mouse click does nothing")
    t:ok(tip:find("macro of this character's named \"Flow Look\"", 1, true) ~= nil, "it keeps a character macro named Flow Look")
    t:ok(tip:find("tag spell", 1, true) ~= nil, "which may also cast your tag spell")
    t:ok(tip:lower():find("(not checked in game yet.)", 1, true) ~= nil, "not checked in game yet")
    t:eq(L.JobNote(true, nil, true), nil, "all well: nothing more to say")
    t:ok(L.JobNote(false, nil, nil):find("Give the button a key first", 1, true) ~= nil, "no key yet: it says so")
    local failed = L.JobNote(true, "your character's macros are full", false)
    t:ok(failed:find("your character's macros are full", 1, true) ~= nil and failed:find("targets nothing", 1, true) ~= nil, "the macro couldn't be made: Flow Look's own error, and what it means")
    t:eq(L.JobNote(true, "an old error", true), nil, "an error from before the macro was made isn't shown")
    -- And in the menu, as the player reads it.
    if InCombatLockdown() or not ns.db then return end
    local key = J.Shared() and "buttonsAll" or "buttons"
    with(ns.db, key, { v = 2, count = 4, btn = J.Default(4, "dps") }, function()
        with(L, "macroError", "your character's macros are full", function()
            with(L, "macroOk", false, function()
                local it = find(J.MenuItems(4), JOB_ROW)
                t:ok(it and it.tip:find("your character's macros are full", 1, true) ~= nil, "the menu's tip shows Flow Look's error")
            end)
        end)
        local off = find(J.MenuItems(2), JOB_ROW)
        t:ok(off and off.disabled and off.tip:find("Buttons 3 and 4 only", 1, true) ~= nil, "on button 2 it can't be ticked, and says why")
    end)
end)

ns:Register("test", "click: Flow Look's key ticked in a button's menu, Flow Look's menu from that button, and the settings tick reads on", function(t)
    if InCombatLockdown() or not ns.db then return end
    local J, L = ns.buttons, ns.look
    local key = J.Shared() and "buttonsAll" or "buttons"
    local base = { v = 2, count = 4, btn = J.Default(4, "dps") }
    with(ns.db, key, base, function()
        -- (Flow's own save stood in for: the real one shows, hides and keys your buttons.)
        with(J, "Save", function(map) ns.db[key] = map end, function()
            local items = J.MenuItems(4)
            local it = find(items, JOB_ROW)
            t:ok(it ~= nil and it.checked == false and not it.disabled, "button 4's menu has the job, not ticked")
            t:ok(find(items, "^Flow Look%.%.%.$") == nil, "no Flow Look row until the button has the job")
            local ok = it and pcall(it.func)
            t:ok(ok and J.Has(4, "target"), "click: ticked on button 4")
            items = J.MenuItems(4)
            it = find(items, JOB_ROW)
            t:ok(it and it.checked == true, "and the menu shows it ticked")
            -- Flow Look's own menu, reachable while its small button is put away.
            local row = find(items, "^Flow Look%.%.%.$")
            t:ok(row ~= nil, "the button's menu has a Flow Look row")
            local opened = 0
            with(L, "Menu", function() opened = opened + 1 end, function()
                t:ok(row and pcall(row.func), "click: it runs")
            end)
            t:eq(opened, 1, "and opens Flow Look's menu")
            -- Ticked on button 3: it moves (one button only is the job's own rule).
            local it3 = find(J.MenuItems(3), JOB_ROW)
            t:ok(it3 and it3.tip:find("takes it off button 4", 1, true) ~= nil, "button 3's tip says ticking it there takes it off button 4")
            t:ok(it3 and pcall(it3.func) and J.Has(3, "target") and not J.Has(4, "target"), "click on button 3: it moves there")
            ok = pcall(find(J.MenuItems(3), JOB_ROW).func)
            t:ok(ok and #J.ButtonsOf("target") == 0, "click again: off")
        end)
    end)
    t:ok(ns.db[key] ~= base, "the player's own set-up is back")
    -- "Flow Look watches for the mob your step names" reads on while a button's job has it on.
    local def
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == "Flow Look watches for the mob your step names" then def = d end end
    local d = ns.db.look
    if def and d then
        with(d, "step", nil, function()
            with(L, "Host", function() return 4 end, function()
                t:eq(def.get(), true, "a button has the job: the tick reads on")
                local row = find(L.MenuItems(d), "^The mob your step names")
                t:ok(row and row.checked == true and row.text:find("button 4", 1, true) ~= nil, "Flow Look's menu shows it on, and says which button")
            end)
            with(L, "Host", function() return nil end, function()
                t:eq(def.get(), false, "no button has it, and the tick is off: off")
            end)
        end)
        t:ok(def.tip:find("Flow Look's key", 1, true) ~= nil, "and its tip says a button's job turns it on")
    end
end)
