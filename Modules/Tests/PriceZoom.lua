-- Self-tests for Flow Prices' zoom (Ctrl + scroll, the newest look kept at the right edge) and its prices on the right
-- (26.53.118). Same harness as Modules/Tests.lua.

local _, ns = ...

local ID, OTHER = 987610011, 987610012   -- (no such items)
local DAY = 86400
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
local function shown(list) local n = 0 for _, x in ipairs(list) do if x:IsShown() then n = n + 1 end end return n end
-- fn(PC, f, soon) with the chart open on ID. store: { own = entry, neutral = entry }, asked at every read (store.reads counts
-- them); marks: the ledger's entries. soon: what was put off to the next frame, by name; soon.run() is that frame.
local function chart(t, store, marks, fn)
    local PC, AH = ns.priceChart, ns.auction
    local was, wasItem = PC._Frame() and PC._Frame():IsShown(), PC.item
    local soon = { asked = 0, by = {} }
    soon.run = function() local by = soon.by; soon.by = {}; for _, go in pairs(by) do go() end end
    store.reads = 0
    swaps({
        { AH, "EntryAt", function(_, neutral) store.reads = store.reads + 1; if neutral then return store.neutral end return store.own end },
        { ns.perf, "Soon", function(name, go) soon.asked = soon.asked + 1; soon.by[name] = go end },
    }, function()
        ns.tests.WithLedger({ entries = marks or {} }, function()
            if t:runs("it opens", PC.Show, PC, ID) and PC._Frame() then fn(PC, PC._Frame(), soon) end
        end)
    end)
    ns.hands.stand = ns.hands.NOTHING
    PC.TakeWheel()
    PC.item, PC.zoom = wasItem, 0
    if was then pcall(PC.Fill, PC) elseif PC._Frame() then PC._Frame():Hide() end
end
-- n looks, one a day, the last one now.
local function daily(n, now, price)
    local h = {}
    for i = 1, n do h[#h + 1], h[#h + 2] = now - (n - i) * DAY, price(i) end
    return { price = h[#h], at = now, h = h }
end
local function wheel(f, delta, times)
    for _ = 1, times or 1 do f.plot:GetScript("OnMouseWheel")(f.plot, delta) end
end

ns:Register("test", "price zoom: a step shows three quarters of the time before it, the newest stays at the right edge", function(t)
    local PC = ns.priceChart
    local t0, t1 = 1000, 1000 + 20 * DAY
    local function most1(from, to, ...)   -- each house: the times it was looked at
        local houses = {}
        for i, times in ipairs({ ... }) do
            houses[i] = { points = {} }
            for n, at in ipairs(times) do houses[i].points[n] = { at = at, price = 1 } end
        end
        return PC.ZoomMost(from, to, houses)
    end
    local times = {}
    for i = 0, 20 do times[#times + 1] = t0 + i * DAY end
    t:eq(PC.ZoomFrom(t0, t1, 0), t0, "not zoomed: all of it, to the second")
    t:near(t1 - PC.ZoomFrom(t0, t1, 1), 15 * DAY, 1, "one step: 15 of 20 days, the last ones")
    t:near(t1 - PC.ZoomFrom(t0, t1, 2), 11.25 * DAY, 1, "two: three quarters of that")
    local most = most1(t0, t1, times)
    t:ok(t1 - PC.ZoomFrom(t0, t1, most) >= 2 * DAY and t1 - PC.ZoomFrom(t0, t1, most + 1) < 2 * DAY, "the closest still has the last three looks: " .. most)
    local steps = 0
    for _ = 1, 50 do steps = PC.ZoomTurn(steps, 1, most) end
    t:eq(steps, most, "never closer than that")
    for _ = 1, 3 do steps = PC.ZoomTurn(steps, -1, most) end
    for _ = 1, 3 do steps = PC.ZoomTurn(steps, 1, most) end
    t:eq(steps, most, "three out and three in: the same again")
    for _ = 1, 50 do steps = PC.ZoomTurn(steps, -1, most) end
    t:eq(steps, 0, "never wider than all of it")
    -- Too little to zoom.
    t:eq(most1(nil, nil), 0, "no looks")
    t:eq(most1(5, 5, { 5 }), 0, "one")
    t:eq(most1(5, 5 + DAY, { 5, 5 + DAY }), 0, "two")
    t:eq(most1(5, 5 + DAY, { 5, 5 + DAY }, { 5, 5 + DAY }), 0, "two at each house")
    t:eq(most1(5, 5 + DAY, { 5, 9, 5 + DAY }), 0, "three: all of them are kept")
    t:eq(most1(0, 1800, { 0, 600, 1200, 1800 }), 0, "half an hour in all: close enough")
    t:eq(most1(t0, t1, times, { t0, t1 - 3600, t1 - 60 }), most, "both houses: three of your own side's are kept, whatever the other adds")
    t:eq(most1(t0, t1, { t0, t0 + 5 }, times), most, "a house with too few looks doesn't hold it back")
    most = most1(0, 10 * DAY, { 0, 10 * DAY - 1300, 10 * DAY - 650, 10 * DAY })
    t:ok(10 * DAY - PC.ZoomFrom(0, 10 * DAY, most) >= PC.ZOOM_LEAST, "the last three minutes apart: an hour at least")
end)

ns:Register("test", "price zoom: a line from before the left edge starts at the edge, at its height there", function(t)
    local PC = ns.priceChart
    local pts = { { at = 0, price = 500 }, { at = 100, price = 100 }, { at = 200, price = 300 }, { at = 300, price = 200 } }
    local seen = PC.InView(pts, 150)
    t:eq(#seen, 3, "the edge and the two looks after it")
    t:ok(seen[1].edge and seen[1].at == 150 and seen[1].price == 200, "halfway from 100 to 300: " .. tostring(seen[1].price))
    t:ok(seen[2] == pts[3] and not seen[2].edge, "then the looks themselves")
    t:eq(#PC.InView(pts, 0), 4, "all of the time: just the looks")
    seen = PC.InView(pts, 100)
    t:ok(#seen == 3 and seen[1] == pts[2], "a look right on the edge is that look, once")
    t:eq(#PC.InView(pts, 301), 0, "none since then: nothing, no line either")
    t:eq(#PC.InView({}, 5), 0, "no looks: nothing")
    -- The axis goes by what's in view, the line at the edge too, so nothing leaves the plot.
    seen = PC.InView(pts, 150)
    local _, _, lo, hi = PC.Scale(seen, {})
    t:ok(lo == 200 and hi == 300, "the 500 and the 100 from before don't count: " .. lo .. " to " .. hi)
    for i, p in ipairs(PC.Place(seen, 400, 100, nil, { 150, 300, lo, hi })) do
        t:ok(p.x >= 0 and p.x <= 400 and p.y > 0 and p.y < 100, "point " .. i .. " inside the plot")
    end
end)

ns:Register("test", "price zoom: no two labels under or beside the chart read the same", function(t)
    local PC = ns.priceChart
    local t1 = 1000 * DAY + 5 * 3600
    for _, span in ipairs({ 3600, 5 * 3600, 1.9 * DAY, 2 * DAY, 2.5 * DAY, 3.2 * DAY, 10 * DAY, 60 * DAY }) do
        local said = {}
        for _, tk in ipairs(PC.Ticks(t1 - span, t1, PC.TICKS)) do
            t:ok(tk.text ~= "" and not said[tk.text], string.format("%.1f h: %s, once", span / 3600, tk.text))
            said[tk.text] = true
            if span < 2 * DAY then t:ok(tk.text:find("%d:%d") ~= nil, "under two days: with the hour: " .. tk.text) end
        end
    end
    local ticks = PC.Ticks(60000, 60060, 4)
    t:ok(ticks[1].text ~= "" and (ticks[2].text == "" or ticks[2].text ~= ticks[1].text), "a minute in all: said once")
    -- The prices.
    local out = PC.PriceTexts({ 100, 150, 200 })
    t:ok(out[1] == ns.Money(100) and out[2] == ns.Money(150) and out[3] == ns.Money(200), "short where that tells them apart")
    out = PC.PriceTexts({ 1234567, 1234590, 1234613 })
    t:eq(out[1], "123g 45s 67c", "a price that hardly moved: to the copper")
    t:ok(out[1] ~= out[2] and out[2] ~= out[3], "each its own: " .. table.concat(out, ", "))
    out = PC.PriceTexts({ 100, 101, 101 })
    t:ok(out[1] ~= out[2] and out[3] == "", "a copper between them: said once")
    t:eq(PC.Exact(0), "0c", "nothing")
    t:eq(PC.Exact(20005), "2g 5c", "without the parts that are 0")
end)

ns:Register("test", "click: Ctrl + scroll zooms Flow Prices in on the latest, over the plot and over a dot, and back out", function(t)
    if InCombatLockdown() then return end
    local now = time()
    local store = { own = daily(21, now, function(i) return i <= 15 and 5000 or 100 + i end) }
    local marks = { { kind = "buy", id = ID, name = "x", qty = 1, money = -4000, t = now - 18 * DAY }, { kind = "post", id = ID, name = "x", qty = 1, each = 118, t = now - 3600 } }
    chart(t, store, marks, function(PC, f, soon)
        local words = f.stats:GetText()
        local firstTime, topPrice = f.timeLabels[1]:GetText(), f.priceLabels[3]:GetText()
        t:ok(shown(f.dots) == 21 and shown(f.lines) == 20 and shown(f.marks) == 2, "opened: all of its time")
        -- Without Ctrl the wheel isn't the chart's.
        t:ok(not f.plot:IsMouseWheelEnabled(), "without Ctrl the plot leaves the wheel to the game")
        wheel(f, 1)
        t:ok(PC.zoom == 0 and soon.asked == 0, "and a turn that comes all the same does nothing")
        ns.hands.stand = { ctrl = true }
        PC.TakeWheel()
        t:ok(f.plot:IsMouseWheelEnabled(), "with Ctrl down the plot takes it")
        t:ok(not f.dots[1]:IsMouseWheelEnabled() and f.dots[1]:GetParent() == f.plot, "a dot doesn't: over one it's the plot's too")
        t:ok(not f.marks[1]:IsMouseWheelEnabled() and f.marks[1]:GetParent() == f.plot, "nor does a mark")
        -- Six steps: 0.75 ^ 6 of 20 days is 3.6 days.
        local reads, lines, dots = store.reads, #f.lines, #f.dots
        wheel(f, 1, 6)
        t:eq(shown(f.dots), 21, "nothing is drawn yet")
        soon.run()
        t:eq(PC.zoom, 6, "six turns: six steps")
        t:ok(next(soon.by) == nil and store.reads == reads, "one redraw, and no price read again")
        t:ok(#f.lines == lines and #f.dots == dots, "with the lines and dots there were")
        t:eq(shown(f.dots), 4, "the last four looks")
        t:ok(f.dots[21]:IsShown() and not f.dots[17]:IsShown(), "each dot still its own look's")
        t:eq(shown(f.lines), 4, "joined up, the first from the left edge")
        t:ok(not f.marks[1]:IsShown() and f.marks[2]:IsShown(), "your buy of 18 days ago is hidden, today's post isn't")
        t:ok(f.timeLabels[1]:GetText() ~= firstTime and f.priceLabels[3]:GetText() ~= topPrice, "the labels go by what's in view")
        t:eq(f.stats:GetText(), words, "the words above are about all of it still")
        t:ok((f.houseLabels[1]:GetText() or "") ~= "", "the line has its name")
        -- A new look: the zoom stays.
        store.own = daily(22, now, function(i) return 100 + i end)
        PC:Fill()
        t:ok(PC.zoom == 6 and shown(f.dots) < 8 and f.dots[22]:IsShown(), "a new look comes in: still zoomed in, the new one at the right")
        -- To the end, and all the way back.
        wheel(f, 1, 40); soon.run()
        t:ok(shown(f.dots) >= PC.ZOOM_KEEP and shown(f.dots) < 6, "the closest: the last few looks, " .. shown(f.dots))
        wheel(f, -1, 60); soon.run()
        t:ok(PC.zoom == 0 and shown(f.dots) == 22 and shown(f.lines) == 21, "down again: all of it")
        local asked = soon.asked
        wheel(f, -1)
        t:eq(soon.asked, asked, "and further is nothing to draw")
        -- Another item starts whole; so does this one opened again.
        wheel(f, 1, 3); soon.run()
        t:eq(PC.zoom, 3, "zoomed in")
        PC:Show(ID)
        t:eq(PC.zoom, 3, "the same item clicked again while it's open: as it was")
        PC:Show(OTHER)
        t:ok(PC.zoom == 0 and shown(f.dots) == 22, "another item: all of its time")
        ns.hands.stand = ns.hands.NOTHING
        PC.TakeWheel()
        t:ok(not f.plot:IsMouseWheelEnabled(), "Ctrl let go: the wheel is the game's again")
    end)
end)

ns:Register("test", "price zoom: a house with no look in view has no line and no name, and few looks zoom nowhere", function(t)
    if InCombatLockdown() then return end
    local now = time()
    local old = { price = 90000, at = now - 15 * DAY, h = { now - 18 * DAY, 80000, now - 15 * DAY, 90000 } }
    local store = { own = daily(21, now, function(i) return 100 + i end), neutral = old }
    chart(t, store, nil, function(PC, f, soon)
        ns.hands.stand = { ctrl = true }
        local function name(i) return f.houseLabels[i] and f.houseLabels[i]:GetText() or "" end
        t:ok(name(1):find(ns.houseFees.Own(), 1, true) and name(2):find("Neutral", 1, true), "both named")
        wheel(f, 1, 6); soon.run()
        t:ok(shown(f.dots) == 4 and shown(f.lines) == 4, "only your own side's line")
        t:ok(name(1):find(ns.houseFees.Own(), 1, true) and name(2) == "", "and only its name")
        -- The other way round: the neutral house alone in view.
        store.own, store.neutral = old, store.own
        PC:Fill()
        t:ok(PC.zoom == 6 and name(1):find("Neutral", 1, true) and name(2) == "", "only the neutral line: its own name on it: " .. name(1))
        t:ok(not f.dots[1]:IsShown() and not f.dots[2]:IsShown() and not f.dots[23].off, "and the axis goes by its prices")
        for _, few in ipairs({ { now, 100 }, { now - DAY, 100, now, 120 }, {} }) do
            store.own, store.neutral = #few > 0 and { h = few } or nil, nil
            t:runs(#few / 2 .. " looks", PC.Fill, PC)
            wheel(f, 1, 3); soon.run()
            t:ok(PC.zoom == 0 and shown(f.dots) == #few / 2, #few / 2 .. " looks: all shown, nothing to zoom")
        end
    end)
end)

ns:Register("test", "price chart: the prices stand on the right, inside the window, and the plot ends before them", function(t)
    if InCombatLockdown() then return end
    local PC = ns.priceChart
    local now = time()
    t:ok(PC.PLOT.right > PC.PLOT.left, "the room is on the right")
    chart(t, { own = daily(5, now, function(i) return 1234560 + i end) }, nil, function(_, f)
        t:ok((f.priceLabels[1]:GetText() or ""):find("^123g 45s %d+c$") ~= nil, "the longest kind of price: " .. tostring(f.priceLabels[1]:GetText()))
        for i, l in ipairs(f.priceLabels) do
            local at, to, side, x = l:GetPoint()
            t:ok(at == "LEFT" and to == f.plot and side == "BOTTOMRIGHT" and x > 0, "price " .. i .. " begins right of the plot")
            local r, edge, left, plot = l:GetRight(), f:GetRight(), l:GetLeft(), f.plot:GetRight()
            if r and edge and left and plot then
                t:ok(r <= edge, string.format("price %d ends inside the window: %.1f of %.1f", i, r, edge))
                t:ok(left > plot, "and beside the plot")
            end
        end
        local last = f.timeLabels[PC.TICKS]
        local at, to, side, x = last:GetPoint()
        t:ok(at == "TOPRIGHT" and to == f.plot and side == "BOTTOMLEFT", "the last time ends where the plot does")
        t:near(x, PC.W - PC.PLOT.left - PC.PLOT.right, 0.01, "not under the prices")
        local spot = PC.NameSpots({ { x = x, y = 50 } }, x, 150)[1]
        t:ok(spot.right and spot.x < x, "a house's name ends inside the plot")
    end)
end)
