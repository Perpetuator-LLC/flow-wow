-- Self-tests for how often "A quicker way" is offered (0.35.934, BetterRoute.lua).
-- "I keep getting this pop-up that a quicker way was found ... it keeps popping up." One held step
-- gets one offer; "Keep mine" stays with the hold (over a reload and a logout: it's on nav.trip, which
-- is saved); an offer left alone goes by itself as kept; a tick turns the offers off.
-- Anything these tests touch is put back.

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

ns:Register("test", "quicker way: one offer a held step, again only for a clearly better one", function(t)
    local BR = ns.betterRoute
    t:eq(BR.Better(1000), 2000, "after 1000 yd: twice as much")
    t:eq(BR.Better(300), 1300, "after 300 yd: 1000 yd more")
    t:eq(BR.May(nil, 400), "first", "nothing offered yet")
    t:eq(BR.May({ n = 0 }, 400), "first", "a record with no offer yet")
    t:eq(BR.May({ n = 1, best = 400 }, 350), "open", "the one not answered yet may come back")
    t:eq((BR.May({ n = 1, best = 1000, answer = "kept" }, 1900)), nil, "kept: 1900 isn't clearly better than 1000")
    t:eq(BR.May({ n = 1, best = 1000, answer = "kept" }, 2000), "better", "kept: 2000 is")
    t:eq((BR.May({ n = 1, best = 1000, answer = "ignored" }, 1500)), nil, "left unanswered counts the same")
    local held = plan("1195:done", "824:done", 9000)
    local kept = { n = 1, best = 1000, answer = "kept" }
    -- Another candidate step, a little more saved: it was a new offer before (the pair of steps differed).
    local o, why = BR.Judge(held, plan("77:pickup", "1195:done", 7800), kept)
    t:ok(o == nil and type(why) == "string", "another step first, 1200 yd: not asked again (" .. tostring(why) .. ")")
    o = BR.Judge(held, plan("77:pickup", "1195:done", 6500), kept)
    t:ok(o and o.why == "better" and o.saves == 2500, "2500 yd: clearly better, offered")
    -- An offer that's up doesn't blink around 300 yd.
    t:eq((BR.Judge(held, plan("824:done", "1195:done", 8800), {})), nil, "200 yd: not offered")
    t:ok(BR.Judge(held, plan("824:done", "1195:done", 8800), {}, nil, true) ~= nil, "200 yd, already up: it stays")
    t:eq((BR.Judge(held, plan("824:done", "1195:done", 8900), {}, nil, true)), nil, "100 yd, already up: it goes")
end)

ns:Register("test", "click: a quicker way is said once, Keep mine stays with the hold, left alone it goes", function(t)
    local BR, N = ns.betterRoute, ns.nav
    local trip, saved, offer, showing, last = N.trip, ns.db.nav.trip, BR.offer, BR.showing, BR.last
    local held, alt = plan("1195:done", "824:done", 9000), plan("824:done", "1195:done", 8000)
    local said = 0
    local ok, err = pcall(function()
        with(ns.mapOverlay, "Preview", function() end, function()
        with(ns, "Print", function() said = said + 1 end, function()
        with(ns, "Log", function() end, function()
            BR.offer = nil
            N.trip = { key = "1195:done", why = "hearthstone", till = time() + 600 }
            ns.db.nav.trip = N.trip
            local f = BR.Bar()
            BR.Set(BR.Judge(held, alt, BR.Rec()))
            t:ok(f:IsShown() and said == 1 and N.trip.offers.n == 1, "offered: the bar and one line in chat")
            -- It dips and comes back before you answered: the bar again, no second line, still offer 1.
            BR.Set(nil)
            local back = BR.Judge(held, alt, BR.Rec())
            t:ok(back and back.why == "open", "not answered yet: it may come back")
            BR.Set(back)
            t:ok(f:IsShown() and said == 1 and N.trip.offers.n == 1, "back: no second line in chat, still the same offer")
            -- Keep mine, clicked.
            t:ok(pcall(f.keep:GetScript("OnClick"), f.keep), "Keep mine clicks")
            t:ok(BR.offer == nil and not f:IsShown() and N.trip.offers.answer == "kept", "Keep mine: gone, kept on the hold")
            t:ok(ns.db.nav.trip.offers == N.trip.offers, "and saved with the hold (a reload or logout keeps it)")
            -- A reload: only the saved hold is left. The same way, and another step a bit better, aren't offered.
            N.trip = nil
            N.trip = ns.db.nav.trip
            t:eq((BR.Judge(held, alt, BR.Rec())), nil, "after a reload: the same way isn't offered again")
            t:eq((BR.Judge(held, plan("77:pickup", "1195:done", 7700), BR.Rec())), nil, "nor another step 1300 yd shorter")
            local better = BR.Judge(held, plan("77:pickup", "1195:done", 6000), BR.Rec())
            t:ok(better ~= nil, "3000 yd shorter is")
            BR.Set(better)
            t:ok(f:IsShown() and said == 2 and N.trip.offers.n == 2 and N.trip.offers.answer == nil, "the clearly better one: offer 2, said in chat")
            -- Left alone: it goes by itself and counts as kept.
            t:eq(BR.Age(BR.IGNORE - 30), false, "not long enough yet")
            t:ok(f:IsShown(), "still up")
            t:ok(pcall(f.show:GetScript("OnClick"), f.show), "Show clicks")
            t:eq(N.trip.offers.secs, 0, "looking at it starts the wait again")
            f.show:GetScript("OnClick")(f.show)
            BR.Age(BR.IGNORE - 30)
            t:eq(BR.Age(30), true, "left " .. BR.IGNORE .. " s: it goes")
            t:ok(BR.offer == nil and not f:IsShown() and N.trip.offers.answer == "ignored" and N.trip ~= nil, "gone as Keep mine, your route still held")
            -- The same step held again (a second flight toward it): the answer stays with it.
            local key = N.trip.key
            local rec = N.trip.offers
            local dirty = N.planDirty
            N.Commit(key, "flight", time())
            t:ok(N.trip.offers == rec, "held again for the same step: your answer stays")
            N.Commit("824:done", "flight", time())
            t:ok(N.trip.offers == nil, "another step held: a new start")
            N.planDirty = dirty
            t:ok(type(BR.Lines()) == "table" and #BR.Lines() >= 1, "the diagnostics lines build")
        end)
        end)
        end)
    end)
    N.trip, ns.db.nav.trip, BR.showing, BR.last = trip, saved, showing, last
    BR.offer = offer
    pcall(BR.Paint)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "click: the tick that turns quicker-way offers off", function(t)
    local BR, N = ns.betterRoute, ns.nav
    local def
    for _, d in ipairs(ns.settings.extraChecks) do if d.label == "Offer a quicker way while your route is held" then def = d end end
    t:ok(def and def.get and def.set, "the tick is there, under Finding your way")
    if not (def and def.get and def.set) then return end
    t:ok(def.group == "route" and def.topic == "travel.route", "filed under Finding your way / The way there")
    local was, trip, saved, offer = ns.db.nav.quickerWay, N.trip, ns.db.nav.trip, BR.offer
    local ok, err = pcall(function()
        with(ns.mapOverlay, "Preview", function() end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, function()
            ns.db.nav.quickerWay = nil
            t:eq(def.get(), true, "on unless you turn it off")
            BR.offer = nil
            N.trip = { key = "1195:done", why = "hearthstone", till = time() + 600 }
            BR.Set(BR.Judge(plan("1195:done", "824:done", 9000), plan("824:done", "1195:done", 8000), BR.Rec()))
            local f = BR.Bar()
            t:ok(f:IsShown(), "an offer is up")
            t:ok(pcall(def.set, false), "unticking it works")
            t:ok(def.get() == false and BR.offer == nil and not f:IsShown(), "off: the offer goes")
            t:eq(BR.Look(), nil, "off: nothing is looked for")
            t:ok(BR.offer == nil and N.trip ~= nil, "and your route stays held")
            t:ok(pcall(def.set, true) and def.get() == true and ns.db.nav.quickerWay == nil, "and back on")
        end)
        end)
        end)
    end)
    ns.db.nav.quickerWay, N.trip, ns.db.nav.trip = was, trip, saved
    BR.offer = offer
    pcall(BR.Paint)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)
