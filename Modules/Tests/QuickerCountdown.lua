-- Self-tests for the quicker way's countdown (0.35.945, BetterRoute.lua, RouteWatch.lua).
-- "What if the auto accept the faster route had like a burn down timer that would auto accept after 5
-- seconds, so the user can cancel, or it'll just auto accept?" An offer counts down BR.COUNT seconds and
-- is then taken; not in a fight, not while the mouse is over the bar or Show's preview is open; Keep mine
-- cancels it; a tick turns it off (then it waits, as before). RouteWatch tells a take by the countdown
-- from your click. Anything these tests touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local function plan(a, b, total)
    return { { goal = { key = a, text = "Step " .. a }, cum = total / 2 }, { goal = { key = b, text = "Step " .. b }, cum = total } }
end

ns:Register("test", "quicker way: the countdown's states (counts, waits in a fight, while pointed at or shown, off)", function(t)
    local BR = ns.betterRoute
    t:eq(BR.COUNT, 5, "five seconds")
    local on = { auto = true }
    local left, state = BR.Tick(nil, 0.2, on)
    t:ok(state == "run" and math.abs(left - 4.8) < 0.001, "a new offer starts from 5")
    left, state = BR.Tick(4.8, 4.7, on)
    t:ok(state == "run" and left > 0, "0.1 s left: still counting")
    left, state = BR.Tick(left, 0.2, on)
    t:ok(state == "take" and left == 0, "at zero: taken")
    -- Never in a fight, while the mouse is over the bar, while Show's preview is open, or unseen: it starts again.
    for _, k in ipairs({ "fight", "showing", "hover", "unseen" }) do
        left, state = BR.Tick(0.1, 3, { auto = true, [k] = true })
        t:ok(state == k and left == BR.COUNT, k .. ": not taken, and back to 5")
    end
    left, state = BR.Tick(BR.COUNT, 0.2, on)
    t:ok(state == "run" and left < BR.COUNT, "the fight over: it counts again")
    -- The tick off: no countdown at all, whatever else.
    left, state = BR.Tick(0.1, 60, { auto = false })
    t:ok(left == nil and state == "off", "off: nothing counts down")
    t:eq(select(2, BR.Tick(0.1, 60, { auto = false, fight = true })), "off", "off in a fight too")
    -- What the bar says.
    t:eq(BR.CountWords("run", 4.8), "Taking the quicker way in 5...", "4.8 s reads 5")
    t:eq(BR.CountWords("run", 0.3), "Taking the quicker way in 1...", "0.3 s reads 1")
    t:eq(BR.CountWords("off"), nil, "off: no second line")
    t:ok(BR.CountWords("fight"):find("after the fight", 1, true) ~= nil, BR.CountWords("fight"))
    t:ok(BR.CountWords("hover"):find("Keep mine", 1, true) ~= nil, BR.CountWords("hover"))
    t:ok(BR.CountWords("showing"):find("map", 1, true) ~= nil, BR.CountWords("showing"))
    local o = { text = "Step B", saves = 1000 }
    t:eq(BR.Text(o, "off"), BR.Words(o), "off: the bar's words as before")
    t:ok(BR.Text(o, "run", 3):find("\nTaking the quicker way in 3...", 1, true) ~= nil, "on: the countdown under them")
    -- The shrinking line.
    t:near(BR.Burn("run", 2.5), 0.5, 0.001, "half the time left: half the line")
    t:eq(BR.Burn("fight", 5), 1, "waiting: the whole line")
    t:eq(BR.Burn("off"), nil, "off: no line")
end)

ns:Register("test", "click: the quicker way's countdown takes it, Keep mine cancels it, Take it takes at once", function(t)
    local BR, N, RW = ns.betterRoute, ns.nav, ns.routeWatch
    local trip, saved, offer, showing, last = N.trip, ns.db.nav.trip, BR.offer, BR.showing, BR.last
    local auto, takes, lastTake, took, dirty = ns.db.nav.quickerAuto, ns.db.nav.quickerTakes, BR.lastTake, RW.took, N.planDirty
    local held, alt = plan("1195:done", "824:done", 9000), plan("824:done", "1195:done", 8000)
    local seen = { auto = true }
    local logged = {}
    local function hold()
        N.trip = { key = "1195:done", why = "hearthstone", till = time() + 600 }
        ns.db.nav.trip = N.trip
    end
    local ok, err = pcall(function()
        with(ns.mapOverlay, "Preview", function() end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function(_, _, line) logged[#logged + 1] = tostring(line) end, function()
            ns.db.nav.quickerAuto, ns.db.nav.quickerTakes = nil, nil
            BR.offer, BR.showing = nil, nil
            hold()
            local f = BR.Bar()
            BR.Set(BR.Judge(held, alt, BR.Rec()))
            t:ok(f:IsShown() and BR.offer.left == BR.COUNT, "offered: the bar, with 5 s to go")
            t:ok(f.text:GetText():find("Taking the quicker way in 5...", 1, true) ~= nil, "the bar says so: " .. tostring(f.text:GetText()))
            t:ok(f.burn:IsShown(), "and the line under it")
            -- It counts.
            t:eq(BR.Run(2, seen), "run", "2 s on")
            t:ok(f.text:GetText():find("in 3...", 1, true) ~= nil and N.trip ~= nil, "3 to go, your route still held")
            -- A new look at the same offer (every BR.EVERY) doesn't start it again.
            BR.Set(BR.Judge(held, alt, BR.Rec(), nil, true))
            t:near(BR.offer.left, 3, 0.001, "looked at again: still 3 to go")
            -- A fight: it doesn't run out there, and starts again after.
            t:eq(BR.Run(10, { auto = true, fight = true }), "fight", "in a fight")
            t:ok(BR.offer ~= nil and N.trip ~= nil and BR.offer.left == BR.COUNT, "not taken in a fight; 5 again after it")
            t:ok(f.text:GetText():find("after the fight", 1, true) ~= nil, "the bar says it waits for the fight's end")
            -- The mouse over the bar.
            BR.Run(4, seen)
            t:eq(BR.Run(10, { auto = true, hover = true }), "hover", "pointed at")
            t:ok(BR.offer ~= nil and N.trip ~= nil and BR.offer.left == BR.COUNT, "not taken while pointed at; 5 again after")
            -- Show's preview open.
            t:ok(pcall(f.show:GetScript("OnClick"), f.show), "Show clicks")
            t:ok(BR.showing == true, "the preview is open")
            local state = BR.Run(10, { auto = true, showing = BR.showing and true or false })
            t:ok(state == "showing" and BR.offer ~= nil and N.trip ~= nil, "not taken while it's shown")
            f.show:GetScript("OnClick")(f.show)
            -- Keep mine during the countdown: cancelled, the route stays, and nothing counts after.
            BR.Run(3, seen)
            t:ok(pcall(f.keep:GetScript("OnClick"), f.keep), "Keep mine clicks")
            t:ok(BR.offer == nil and not f:IsShown() and N.trip ~= nil and N.trip.offers.answer == "kept", "Keep mine: gone, your route held, kept on the hold")
            t:eq(BR.Run(10, seen), nil, "nothing left to count down")
            t:ok(N.trip ~= nil, "and nothing taken later")
            t:eq((BR.Judge(held, alt, BR.Rec())), nil, "the same way isn't offered again: the countdown brings no more offers")
            -- It runs out: taken, as Take it would, and told apart.
            hold()
            BR.Set(BR.Judge(held, alt, BR.Rec()))
            BR.Run(4.9, seen)
            t:ok(BR.offer ~= nil, "4.9 s: not yet")
            t:eq(BR.Run(0.2, seen), "take", "5 s: taken")
            t:ok(BR.offer == nil and N.trip == nil and ns.db.nav.trip == nil and not f:IsShown(), "the hold ended, the bar gone")
            t:ok(BR.lastTake and BR.lastTake.how == "countdown" and ns.db.nav.quickerTakes.countdown == 1, "noted as the countdown's")
            t:ok(RW.took and RW.took.how == "countdown" and RW.took.held == "1195:done", "and RouteWatch is told")
            local said
            for _, l in ipairs(logged) do if l:find("better route: taken by the countdown", 1, true) then said = true end end
            t:ok(said, "logged: taken by the countdown")
            -- Take it, clicked: at once.
            hold()
            BR.Set(BR.Judge(held, alt, BR.Rec()))
            t:ok(pcall(f.take:GetScript("OnClick"), f.take), "Take it clicks")
            t:ok(BR.offer == nil and N.trip == nil, "Take it: the hold ends at once")
            t:ok(BR.lastTake.how == "click" and ns.db.nav.quickerTakes.click == 1 and RW.took.how == "click", "noted as your click")
            local lines = table.concat(BR.Lines(), "\n")
            t:ok(lines:find("1 by the countdown, 1 by a click", 1, true) ~= nil, "the diagnostics count both: " .. lines)
        end)
        end)
        end)
    end)
    N.trip, ns.db.nav.trip, BR.showing, BR.last = trip, saved, showing, last
    ns.db.nav.quickerAuto, ns.db.nav.quickerTakes, BR.lastTake, RW.took, N.planDirty = auto, takes, lastTake, took, dirty
    BR.offer = offer
    pcall(BR.Paint)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: the tick for taking a quicker way by itself, off waits as before", function(t)
    local BR, N, RW = ns.betterRoute, ns.nav, ns.routeWatch
    local def
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == "Take a quicker way by itself after 5 seconds" then def = d end end
    t:ok(def and def.get and def.set, "the tick is there")
    if not (def and def.get and def.set) then return end
    t:ok(def.group == "route" and def.topic == "travel.route", "filed beside the offer's own tick")
    local trip, saved, offer, showing = N.trip, ns.db.nav.trip, BR.offer, BR.showing
    local auto, takes, lastTake, took = ns.db.nav.quickerAuto, ns.db.nav.quickerTakes, BR.lastTake, RW.took
    local ok, err = pcall(function()
        with(ns.mapOverlay, "Preview", function() end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, function()
            ns.db.nav.quickerAuto = nil
            t:eq(def.get(), true, "on unless you turn it off")
            BR.offer, BR.showing = nil, nil
            N.trip = { key = "1195:done", why = "hearthstone", till = time() + 600 }
            ns.db.nav.trip = N.trip
            local f = BR.Bar()
            BR.Set(BR.Judge(plan("1195:done", "824:done", 9000), plan("824:done", "1195:done", 8000), BR.Rec()))
            t:ok(BR.offer.left == BR.COUNT, "on: an offer counts down")
            -- Unticked while an offer is up: the countdown goes, the offer stays.
            t:ok(pcall(def.set, false), "unticking it works")
            t:ok(def.get() == false and ns.db.nav.quickerAuto == false, "off")
            t:ok(BR.offer ~= nil and BR.offer.left == nil and f:IsShown(), "the offer stays, with no countdown")
            t:eq(f.text:GetText(), BR.Words(BR.offer), "the bar's words as before")
            t:ok(not f.burn:IsShown(), "no line under it")
            t:eq(BR.Run(60, BR.State()), "off", "a minute on: nothing taken")
            t:ok(BR.offer ~= nil and N.trip ~= nil, "your route still held")
            -- Off: left alone BR.IGNORE seconds it goes as Keep mine, as before.
            t:eq(BR.Age(BR.IGNORE), true, "left " .. BR.IGNORE .. " s: it goes")
            t:ok(BR.offer == nil and N.trip ~= nil and N.trip.offers.answer == "ignored", "as Keep mine")
            -- And back on.
            t:ok(pcall(def.set, true) and def.get() == true and ns.db.nav.quickerAuto == nil, "ticked again: on")
            N.trip.offers = nil
            BR.Set(BR.Judge(plan("1195:done", "824:done", 9000), plan("824:done", "1195:done", 8000), BR.Rec()))
            t:ok(BR.offer and BR.offer.left == BR.COUNT, "a new offer counts down again")
            BR.Set(nil)
        end)
        end)
        end)
    end)
    N.trip, ns.db.nav.trip, BR.showing = trip, saved, showing
    ns.db.nav.quickerAuto, ns.db.nav.quickerTakes, BR.lastTake, RW.took = auto, takes, lastTake, took
    BR.offer = offer
    pcall(BR.Paint)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "route watch: a quicker way taken by the countdown is its own theme, your click is your pick", function(t)
    local RW, P = ns.routeWatch, ns.planner
    -- Whose doing is a change of first step?
    local took = { held = "1195:done", how = "countdown", t = 1000 }
    t:eq(RW.TookHow(took, "1195:done", 1003), "countdown", "the change right after: the countdown's")
    t:eq(RW.TookHow(took, "77:pickup", 1003), nil, "a change from another step: not its doing")
    t:eq(RW.TookHow(took, "1195:done", 1000 + RW.TOOK_SECS + 1), nil, "much later: not its doing")
    t:eq(RW.TookHow(nil, "1195:done", 1003), nil, "nothing taken")
    t:eq(RW.TookHow({ held = "1195:done", how = "click", t = 1000 }, "1195:done", 1001), "click", "Take it, clicked")
    t:eq(RW.Theme({ newKey = "824:done", took = "countdown", forcedBy = "trip", steadyWon = true }), "countdown", "its own theme, whatever else")
    t:ok(RW.Theme({ newKey = "824:done", took = "click", steadyWon = true }) ~= "countdown", "a click isn't the countdown's")
    t:ok(type(RW.THEMES.countdown) == "string", "the theme has words")
    local e = { to = "824:done", toText = "B", from = "1195:done", fromText = "A", took = "countdown" }
    t:ok(RW.MoreLine(e):find("taken by the countdown", 1, true) ~= nil, "the change's line says so: " .. tostring(RW.MoreLine(e)))
    -- The record.
    local saved, now, trip0, steady, keepWhy = ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy
    local noted = 0
    local ok, err = pcall(function()
        ns.db.nav.promises, RW.promisesNow, P.steady, P.keepWhy = {}, {}, nil, nil
        local old = { key = "1195:done", text = "Turn in: A", yards = 200, onRoute = true, newToOld = 3000 }
        local new = { key = "824:done", text = "Turn in: B", yards = 2900 }
        with(ns.problems, "Note", function() noted = noted + 1 end, function()
        with(ns, "Log", function() end, function()
            RW.trip0 = { key = "1195:done", yards = 2000, t = 100 }
            local rec = RW.CheckPromise(old, new, { t = 200, took = "countdown" })
            t:ok(rec and rec.theme == "countdown", "the countdown's take, 1800 yd toward the step: recorded, theme countdown")
            t:ok(rec and rec.more and rec.more:find("taken by the countdown", 1, true) ~= nil, "and it says why: " .. tostring(rec and rec.more))
            t:ok(ns.db.nav.promises.themes and ns.db.nav.promises.themes.countdown and ns.db.nav.promises.themes.countdown.n == 1, "counted across sessions")
            t:eq(noted, 0, "not a problem: it's a setting doing what it says")
            RW.trip0 = { key = "1195:done", yards = 2000, t = 100 }
            t:eq(RW.CheckPromise(old, new, { t = 200, took = "click" }), nil, "Take it, clicked: your pick, no broken promise")
            -- Through RW.Changed, as Nav.lua calls it: the take is read once and marks the change.
            -- (The record is put back as it was: this test's change isn't the player's.)
            local was, hist, flips, sk, s, forced, ld = RW.took, RW.history, RW.flips, RW.sinceKey, RW.since, RW.forced, RW.lastDiff
            RW.history, RW.flips, RW.forced = {}, 0, nil
            RW.took = { held = "test:held", how = "countdown", t = 300 }
            local okc, ch = pcall(RW.Changed, { key = "test:held", text = "Held" }, { key = "test:quick", text = "Quick", yards = 10 }, 3, nil, 302)
            local read = RW.took == nil
            RW.took, RW.history, RW.flips, RW.sinceKey, RW.since, RW.forced, RW.lastDiff = was, hist, flips, sk, s, forced, ld
            t:ok(okc and type(ch) == "table" and ch.took == "countdown" and read, "the change carries it, once")
        end)
        end)
    end)
    ns.db.nav.promises, RW.promisesNow, RW.trip0, P.steady, P.keepWhy = saved, now, trip0, steady, keepWhy
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)
