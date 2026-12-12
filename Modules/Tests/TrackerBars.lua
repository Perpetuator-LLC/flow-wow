-- Self-tests for the bars under the Flow Tracker (0.35.901: RouteTracker.lua RT.Hang / RT.StackBars).
-- The custom route bar (Focus.lua) and the quicker-way bar (BetterRoute.lua) both hung from the
-- tracker's bottom, so with both up one was drawn over the other, and the quicker-way bar's second
-- line of words ran under its buttons (it was a fixed 44 tall). Anything these tests touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "tracker bars: in order, and the quicker-way bar is as tall as its words", function(t)
    local RT, BR = ns.routeTracker, ns.betterRoute
    t:eq(BR.BarHeight(12), 4 + 12 + 4 + 18 + 4, "one line: room for it and the buttons' row")
    t:eq(BR.BarHeight(24) - BR.BarHeight(12), 12, "a second line makes it a line taller")
    local function bar(shown) return { IsShown = function() return shown end } end
    local a, b, c = bar(true), bar(false), bar(true)
    local list = RT.HungShown({ { bar = a, order = 10 }, { bar = b, order = 20 }, { bar = c, order = 30 } })
    t:ok(#list == 2 and list[1].bar == a and list[2].bar == c, "the hidden one is skipped, the order kept")
end)

ns:Register("test", "click: the custom route bar and a quicker way under the Flow Tracker don't overlap", function(t)
    local RT, BR, F, N = ns.routeTracker, ns.betterRoute, ns.focus, ns.nav
    local tracker = _G.FlowTracker
    if not (tracker and tracker:IsShown()) then t:ok(true, "(the Flow Tracker isn't shown: nothing hangs under it)") return end
    pcall(F.UpdateBar)
    local fb = F.bar
    if not fb then t:ok(false, "no custom route bar") return end
    local trip, saved, declined, offer, showing = N.trip, ns.db.nav.trip, BR.declined, BR.offer, BR.showing
    local fbShown, fbText = fb:IsShown(), fb.text:GetText()
    local function plan(a, b, total)
        return { { goal = { key = a, text = a }, cum = total / 2 }, { goal = { key = b, text = b }, cum = total } }
    end
    -- A long step name, so the words wrap onto a second line as in the player's picture.
    local long = "Agility for Agility (1 Blood Shard in your bank) and a few more words to wrap"
    local o = BR.Judge(plan("1195:done", "824:done", 9000), plan(long, "1195:done", 8000), {})
    BR.declined = {}
    local ok, err = pcall(function()
        with(ns.mapOverlay, "Preview", function() end, function()
        with(ns, "Print", function() end, function()
        with(ns, "Log", function() end, function()
            N.trip = { key = "1195:done", why = "hearthstone", till = time() + 60 }
            fb.text:SetText("Custom route: test")
            fb:Show()
            BR.Set(o)
            local qb = BR.Bar()
            t:ok(qb:IsShown(), "the quicker-way bar is up")
            local tb, ft, fbot, qt, qbot = tracker:GetBottom(), fb:GetTop(), fb:GetBottom(), qb:GetTop(), qb:GetBottom()
            t:ok(tb and ft and fbot and qt and qbot, "both bars are placed")
            if tb and ft and fbot and qt and qbot then
                t:ok(ft <= tb + 0.5, "the custom route bar starts under the tracker")
                t:ok(qt <= fbot + 0.5, string.format("the quicker-way bar starts under the custom route bar (%.1f under %.1f)", qt, fbot))
                t:ok(qbot < qt, "and has a height")
            end
            local tbot, st = qb.text:GetBottom(), qb.show:GetTop()
            t:ok(tbot and st and tbot >= st - 0.5, string.format("its words end above its buttons (%s, %s)", tostring(tbot), tostring(st)))
            t:ok(qb:GetHeight() >= BR.BarHeight(qb.text:GetStringHeight()) - 0.5, "the bar is as tall as its words and buttons")
            -- The custom route bar goes: the quicker way moves up under the tracker.
            fb:Hide()
            local qt2 = qb:GetTop()
            t:ok(qt2 and tb and math.abs(qt2 - (tb - RT.BAR_GAP)) < 1, "custom route gone: the quicker way hangs under the tracker")
            fb:Show()
            local qt3, fbot3 = qb:GetTop(), fb:GetBottom()
            t:ok(qt3 and fbot3 and qt3 <= fbot3 + 0.5, "back: under the custom route bar again")
            -- Its buttons still work where they are now.
            qb.show:GetScript("OnClick")(qb.show)
            t:ok(BR.showing == true and qb.show:GetText() == "Hide", "Show: drawn on the map")
            qb.show:GetScript("OnClick")(qb.show)
            qb.keep:GetScript("OnClick")(qb.keep)
            t:ok(BR.offer == nil and not qb:IsShown(), "Keep mine: the bar goes")
            BR.Set(o)
            qb.take:GetScript("OnClick")(qb.take)
            t:ok(BR.offer == nil and N.trip == nil, "Take it: the hold ends")
        end)
        end)
        end)
    end)
    N.trip, ns.db.nav.trip, BR.declined, BR.showing = trip, saved, declined, showing
    BR.offer = offer
    pcall(BR.Paint)
    fb.text:SetText(fbText)
    fb:SetShown(fbShown)
    pcall(F.UpdateBar)
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
end)
