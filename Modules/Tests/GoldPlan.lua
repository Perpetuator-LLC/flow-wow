-- Self-tests for Flow Auctions' Gold view (26.53.53): the plan and its page (Modules/Items/GoldPlan.lua) and the mobs whose
-- drops sell (Modules/Items/MobDrops.lua). Same harness as Modules/Tests.lua. The numbers are made up. Where a click is
-- tried, Flow's own functions stand in, and your waypoint isn't touched.
--
-- "I was hoping to be able to see it while I'm out, so I know what I can work on, see a plan for this thing."

local _, ns = ...

local GOLD = 10000
local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end
local function name(id) return "item" .. id end
local function has(t, list, text, msg)
    local all = table.concat(list, "\n")
    t:ok(all:find(text, 1, true) ~= nil, msg .. ": " .. all)
end
-- A plan's lines as text, without colours: "left | right".
local function words(o)
    local out = {}
    for i, l in ipairs(ns.goldPlan.Plan(o, coin)) do out[i] = (l.left .. " | " .. l.right):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
    return out
end

ns:Register("test", "gold plan: what you're saving for, then what to do, in order", function(t)
    local farm = { kind = "mobs", row = { name = "Raptor", place = "Highlands", perHour = 4 * GOLD, skin = 1, skinned = 83 } }
    local o = { goal = { what = "Learn riding", need = 90 * GOLD, level = 40, from = "read" }, have = 63 * GOLD, level = 40, cut = 0.05, worked = true, ago = "2 h ago",
        sold = { n = 2, total = 1 * GOLD }, post = { n = 7, total = 2 * GOLD, rows = { { name = "Hide", count = 1, v = 900 } } }, up = { n = 19, total = 8 * GOLD, ended = 3 }, farm = farm, farmTip = { "tip" } }
    local w = words(o)
    t:eq(w[1], "Learn riding: 270000c to go | 630000c of 900000c", "the target, what's in hand, what's left")
    t:eq(w[2], "1. Empty your mailbox: 2 auctions sold | about 10000c", "gold already made first")
    t:eq(w[3], "2. List 7 things from your bags at an auction house | about 20000c", "then what to list")
    t:eq(w[4], "Still up: 19 auctions | 80000c if all sell", "what's up isn't something to do")
    t:eq(w[5], "3. Kill and skin Raptor in Highlands | 40000c an hour, 83 skinned", "the farm, where, and how sure")
    t:eq(w[6], "Then you have it after about 4.0 h of that if the rest sells, 6.8 h if nothing does. | ", "how long, both ways")
    t:ok(#w <= ns.goldPlan.ROWS, "all of it fits the page")
    o.atHouse = true
    t:ok(words(o)[3]:find("from your bags |", 1, true) ~= nil, "at an auction house it doesn't send you to one")
    farm.row.hint, farm.row.skinned = true, 9
    has(t, words(o), "only 9 skinned", "a hint says how little"); has(t, words(o), "a guess: too little measured", "and so does the time")
    o.have = 85 * GOLD
    has(t, words(o), "If the rest sells you have it without farming", "enough on its way: said")
    o.have = 91 * GOLD
    w = words(o)
    t:ok(#w == 1 and w[1]:find("you have the gold", 1, true) ~= nil, "enough in hand: that, and nothing to do")
end)

ns:Register("test", "gold plan: nothing to save for, a new character, and while it's still working", function(t)
    local none = { n = 0, total = 0, ended = 0, rows = {} }
    local new = words({ have = 300, level = 5, cut = 0.05, worked = true, post = none, up = none, sold = none })
    t:eq(new[1], "For more gold | you have 300c", "no target: the same without it")
    t:ok(#new == 2 and new[2]:find("No farm measured yet", 1, true) == 1, "level 5 with 3 silver: what fills it in, no numbers made up")
    local w = words({ have = 300, cut = 0.05, up = none, sold = none })
    has(t, w, "Looking through your bags", "the bags are still gone through"); has(t, w, "Working out the best farm", "and the farm worked out")
    w = words({ have = 0, cut = 0.05, worked = true, post = none, sold = none, up = { n = 0, total = 0, ended = 4 } })
    has(t, w, "1. Look in your mailbox: 4 auctions ended", "auctions that ran out: in the mail")
    w = words({ goal = { what = "Learn riding", need = 1000, from = "x" }, have = 0, cut = 0.05, worked = true, post = none, up = none, sold = none })
    t:ok(not table.concat(w):find("Then you have it", 1, true), "no farm: no hours")
    w = words({ have = 0, cut = 0.05, worked = true, post = none, up = none, sold = none, try = { left = "Rocks, Badlands", right = "earth, chance not known" } })
    has(t, w, "Or try Rocks, Badlands | earth, chance not known", "nothing measured: one worth a try")
    local GP = ns.goldPlan
    t:ok(GP.Hours(0.3) == "20 min" and GP.Hours(7.56) == "7.6 h" and GP.Hours(24) == "24 h" and GP.Hours(500) == "over 100 h", "hours in words")
    local ago = function(s) return s .. " s ago" end
    t:ok(GP.PriceWords(false, 10, 70, true, ago):find("not at an auction house: prices are its listings from 60 s ago", 1, true) ~= nil, "away: how old the prices are")
    t:ok(GP.PriceWords(false, nil, 70, false, ago):find("No auction prices yet", 1, true) == 1, "never been to one: said")
    t:ok(not GP.PriceWords(true, 10, 70, true, ago):find("not at an", 1, true), "at one: not")
end)

ns:Register("test", "gold plan: your auctions, what's sold and what's still up", function(t)
    local GP = ns.goldPlan
    local list = { { id = 1, q = 10, price = 5000, status = "sold", aid = 1 }, { id = 1, q = 2, price = 800, status = "sold", aid = 2 },
        { id = 2, q = 12, price = 50, status = "up", left = 9000, aid = 3 }, { id = 3, q = 1, price = 700, status = "up", left = 100, aid = 4 }, { id = 2, q = 4, price = 50, status = "up", left = 9000, aid = 5 } }
    local posts = { { aid = 1, each = 500, qty = 10 }, { aid = 2, each = 400, qty = 2, out = "sold" }, { aid = 5, each = 50, qty = 4, out = "cancelled" } }
    local up, sold = GP.Auctions(list, 1000, posts, 2000, 0.05, nil)
    t:ok(sold.n == 1, "one sold and not yet in your bags (the other's letter was read)"); t:near(sold.total, 4750, 0.01, "10 for 50s, after the cut")
    t:ok(up.n == 1 and up.ended == 1, "one up, one whose time ran out, one cancelled"); t:near(up.total, 570, 0.01, "12 at 50c: a price up is for one")
    up, sold = GP.Auctions(list, 1000, posts, 9000, 0.05, 1000 + GP.STALE)
    t:ok(sold.n == 0 and up.ended == 0, "you've been to your mailbox since: nothing waits there")
    up, sold = GP.Auctions(nil, nil, nil, 2000, 0.05, nil)
    t:ok(up.n == 0 and sold.n == 0, "never at an auction house: none, no error")
    local l = GP.ToList({ { name = "a", count = 5, each = 100 }, { name = "b", count = 1, each = 900 }, { name = "c", count = 2 } }, 0.05)
    t:ok(l.n == 3 and l.rows[1].name == "b", "the dearest stack first"); t:near(l.total, 1330, 0.01, "after the cut; no price yet counts nothing")
end)

ns:Register("test", "gold plan: the farm is one you can do alone, measured before a hint", function(t)
    local GP = ns.goldPlan
    local function outdoors(zone) return ({ Moor = true, Downs = false })[zone] end
    local d = { zones = { { zone = "Downs", perHour = 900, secs = 9000 }, { zone = "Moor", perHour = 200, secs = 9000 } },
        mobs = { { name = "Hint", perHour = 800, hint = true }, { name = "Slow", perHour = 700, slow = 1 }, { name = "Sure", perHour = 300 } }, runs = {} }
    local best, inside = GP.Farm(d, outdoors)
    t:eq(best and best.row.name, "Sure", "not the dungeon, the hint or what sells slowly")
    t:eq(inside and inside.row.zone, "Downs", "the dungeon that brought more is named apart")
    d.mobs[3] = nil
    t:eq(GP.Farm(d, outdoors).row.zone, "Moor", "a zone, when it's the best measured")
    d.zones = {}
    t:eq(GP.Farm(d, outdoors).row.name, "Slow", "what sells slowly before a hint")
    d.mobs[2] = nil
    t:eq(GP.Farm(d, outdoors).row.name, "Hint", "a hint when there's nothing else")
    t:eq(GP.Farm({ zones = { { zone = "Downs", perHour = 9, secs = 1 } }, mobs = {}, runs = {} }, outdoors), nil, "only a dungeon: no farm to do alone")
    t:eq(GP.Farm(nil, outdoors), nil, "nothing worked out yet: none")
    t:eq(GP.Farm({ zones = { { zone = "?", perHour = 9, secs = 1 } }, mobs = {}, runs = {} }, outdoors).row.zone, "?", "a zone the game can't place isn't called a dungeon")
end)

ns:Register("test", "mob drops: only things that sell, dear enough to be worth the kills", function(t)
    local MD = ns.mobDrops
    local v = { [1] = 11000, [2] = 11000, [3] = 11000, [4] = 90, [5] = 3000, [6] = 11000 }
    local o = { value = function(id) return v[id] end, rate = function(id) return ({ 46, 2, nil, 99, 99, 99 })[id] end, is = function(id) return id == 6 and "leather" or "thing" end }
    local list = MD.Items({ 1, 2, 3, 4, 5, 6 }, o, nil)
    t:ok(#list == 2 and list[1].id == 1 and list[2].id == 5, "not what hardly sells, isn't followed, is worth pennies or has a list of its own")
    list = MD.Items({ 1, 5 }, o, 4 * GOLD)
    t:ok(#list == 1 and list[1].id == 1, "with 4g an hour already, 30s each isn't worth a try")
    local many = {}
    for i = 1, 40 do many[i] = i end
    local all = MD.Items(many, { value = function() return 5000 end, rate = function() return 50 end, is = function() return "thing" end }, nil)
    t:eq(#all, MD.ITEMS, "only so many are looked up")
end)

ns:Register("test", "mob drops: mobs you can farm alone, in the zone with most of them", function(t)
    local MD = ns.mobDrops
    local rock = { name = "Rock", minLevel = 37, maxLevel = 39 }
    t:ok(MD.Fits(rock, 40, false) and MD.Fits(rock, 37, false), "about your level or below it")
    t:ok(not MD.Fits(rock, 36, false), "three above you: not"); t:ok(not MD.Fits(rock, 5, false), "nor at level 5")
    t:ok(not MD.Fits(rock, 40, true), "a friend of yours: not"); t:ok(not MD.Fits(rock, nil, false), "your level not known: not, and no error")
    for _, rank in ipairs({ 1, 2, 3, 4 }) do t:ok(not MD.Fits({ name = "R", maxLevel = 20, rank = rank }, 40, false), "elite, rare or a boss: not") end
    local mapOf = function(area) return ({ [3] = 1418, [9] = 1418, [45] = 1417 })[area] end
    local s = MD.Spots({ spawns = { [3] = { { 10, 20 }, { 11, 21 } }, [9] = { { 12, 22 } }, [45] = { { 50, 50 } }, [700] = { { -1, -1 } } } }, mapOf)
    t:ok(s[1418] and #s[1418] == 3 and #s[1417] == 1, "places by zone, none for a dungeon"); t:near(s[1418] and s[1418][1][1] > 1 and 9 or 0, 0, 0, "as shares of the map")
    local a, b = { name = "A", spots = { [1] = { {}, {} }, [2] = { {} } } }, { name = "B", spots = { [1] = { {}, {}, {} } } }
    local z = MD.Zone({ a, b })
    t:ok(z and z.map == 1 and z.places == 5 and z.mobs[1].name == "B", "both kinds together, the commoner named first")
    t:eq(MD.Zone({ { name = "C", spots = { [1] = { {}, {} } } } }), nil, "two places are no farm")
    local list = { { 0.1, 0.1 }, { 0.5, 0.5 }, { 0.51, 0.5 }, { 0.5, 0.52 } }
    local x = MD.Camp(list, nil); t:ok(x and x >= 0.5, "from afar: where most stand together")
    x = MD.Camp(list, { x = 0.12, y = 0.1 }); t:eq(x, 0.1, "in the zone: the nearest"); t:eq(MD.Camp({}, nil), nil, "no places: none")
end)

ns:Register("test", "mob drops: a chance not counted is said so, never as gold an hour", function(t)
    local MD = ns.mobDrops
    local mobs = { { name = "Rock", lo = 39, hi = 40 }, { name = "Lesser Rock", lo = 37, hi = 39 } }
    local looted, got = MD.Count({ Rock = { a = 5, l = { [7] = 1 } }, ["Lesser Rock"] = { a = 7 }, Boar = { a = 90, l = { [7] = 9 } } }, mobs, 7)
    t:ok(looted == 12 and got == 1, "your corpses of both, not another mob's"); t:eq((MD.Count(nil, mobs, 7)), 0, "nothing looted ever: 0")
    local r = { id = 7, each = 11000, rate = 46, place = "Badlands", places = 40, mobs = mobs, looted = 0, got = 0 }
    local left, right = MD.Cells(r, coin, name)
    t:eq(left, "Rock or Lesser Rock, Badlands", "who and where"); t:eq(right, "item7, 11000c each; chance not known: try 50 kills", "what, and that the chance isn't known")
    local tip = MD.Tip(r, coin, name)
    has(t, tip, "Only an example: if one in 10 had it, a kill would bring 1100c", "an example at most"); has(t, tip, "Rock (39-40), Lesser Rock (37-39): 40 places in Badlands", "their levels and places")
    r.looted, r.got = 12, 1
    has(t, { select(2, MD.Cells(r, coin, name)) }, "1 of 12 looted had it, go on to 50", "some looted: how far you are")
    for _, l in ipairs(MD.Tip(r, coin, name)) do t:ok(not l:find("c an hour", 1, true), "no gold an hour in: " .. l) end
    t:eq(MD.Names({ mobs[1], mobs[2], { name = "x" }, { name = "y" } }), "Rock, Lesser Rock or 2 more kinds", "many kinds: the first two")
end)

ns:Register("test", "click: Flow Auctions' Gold view: the plan, the lists, and the arrow to a farm", function(t)
    if InCombatLockdown() then return end
    local H, GP, G, MD, P, W, S = ns.auctionHub, ns.goldPlan, ns.goldHour, ns.mobDrops, ns.posting, ns.waypoint, ns.services
    local putBack = H.Keep()
    local keep = { state = GP.State, look = GP.Look, now = G.Now, start = G.Start, go = MD.GoTo, set = W.Set, at = P.AtHouse, to = S.GoTo, quiet = H.PaintButtons }
    local mob = { name = "Test Raptor", map = 1417, place = "Test Highlands", places = 9, perHour = 36900, skinned = 83, kills = 30, fight = 40, walk = 16, secs = 56, skin = 200, loot = 100, each = 300, looted = 50, parts = {}, lucky = {} }
    local try = { id = 7067, each = 11000, rate = 46, map = 1418, place = "Test Badlands", places = 4, looted = 0, got = 0,
        mobs = { { name = "Test Rock", lo = 39, hi = 40, spots = { [1418] = { { 0.2, 0.3 } } } } } }
    local d = { zones = { { zone = "Test Moor", perHour = 23400, secs = 3600, hint = true, lucky = {}, row = { by = { kills = 100 }, coin = 0, items = {}, acts = {} } } },
        mobs = { mob }, runs = {}, nodes = { { name = "Test Herb", prof = "Herbalism", skill = 1, each = 1600, picked = 0, where = {} } }, drops = { try } }
    local after, pointed, went, set, house
    local ok, err = pcall(function()
        G.Now = function() return nil end
        G.Start = function(fn) after = fn return true end
        GP.Look = function() end
        P.AtHouse = function() return house or false end
        H.PaintButtons = function() end
        S.GoTo = function(_, kind) went = kind end
        W.Set = function(_, map, x, y, note) set = { map, x, y, note } end
        GP.State = function(_, dd) return { goal = { what = "Learn riding", need = 90 * GOLD, level = 40, from = "The trainer's price." }, have = 63 * GOLD, level = 40, cut = 0.05, atHouse = house, worked = dd ~= nil,
            post = { n = 2, total = 900, rows = { { name = "Hide", count = 1, v = 900 } } }, sold = { n = 1, total = 5 }, up = { n = 0, total = 0, ended = 0 }, farm = dd and { kind = "mobs", row = mob } or nil, farmTip = { "How sure." } } end
        ns.commands.gold("")
        local f = GP._Frame()
        local hf = H._Frame()
        t:ok(H.view == "gold" and f and f:IsShown() and H.IsOpen(), "/flow gold opens Flow Auctions on Gold, away from an auction house")
        if not (f and hf) then return end
        t:ok(not hf.postBar:IsShown() and not hf.buyBar:IsShown(), "and nothing there looks as if you could post or buy")
        local lists = {}
        for _, r in ipairs(f.plan) do if r:IsShown() then lists[#lists + 1] = r.left:GetText() end end
        has(t, lists, "Working out the best farm", "while it works, it says so")
        G.Now = function() return d end
        t:ok(type(after) == "function", "opening the view starts it"); after()
        local function row(text)
            for _, r in ipairs(f.plan) do if r:IsShown() and (r.left:GetText() or ""):find(text, 1, true) then return r end end
            t:ok(false, "a line with '" .. text .. "'")
        end
        -- Every line can be pointed at; one with a click says what it does.
        local lines = { f.tryHead, f.tries[1] }
        for _, r in ipairs(f.plan) do if r:IsShown() then lines[#lines + 1] = r end end
        for _, c in pairs(f.gold.cols) do lines[#lines + 1] = c.head; lines[#lines + 1] = c.rows[1] end
        for _, r in ipairs(lines) do
            local fine, why = pcall(r:GetScript("OnEnter"), r)
            t:ok(fine, "pointing at a line works" .. (fine and "" or (": " .. tostring(why))))
            r:GetScript("OnLeave")(r)
        end
        local mail, list, farm = row("Empty your mailbox"), row("List 2 things"), row("Kill and skin Test Raptor in Test Highlands")
        if not (mail and list and farm) then return end
        mail:GetScript("OnClick")(mail); t:eq(went, "mail", "the mailbox: the arrow to the nearest")
        list:GetScript("OnClick")(list); t:eq(went, "auction", "to list: the arrow to an auctioneer")
        MD.GoTo = function(who, map) pointed = { who, map } return true end
        farm:GetScript("OnClick")(farm); t:eq(pointed and pointed[1], "Test Raptor", "the farm: the arrow to its mob")
        pointed = nil
        local m = f.gold.cols.mobs.rows[1]
        m:GetScript("OnClick")(m); t:eq(pointed and pointed[1], "Test Raptor", "the same from the list")
        MD.GoTo = keep.go
        local try1 = f.tries[1]
        t:ok((try1.right:GetText() or ""):find("chance not known: try 50 kills", 1, true) ~= nil, "a mob worth a try, its chance not made up")
        try1:GetScript("OnClick")(try1)
        t:ok(set and set[1] == 1418 and set[2] == 0.2 and set[4] == "Test Rock", "a click sets your waypoint at its place")
        t:ok(not f.gold.cols.mobs.rows[2]:IsShown() and not f.tries[2]:IsShown(), "no empty lines to point at")
        t:eq(f.gold.cols.zones.rows[1].left:GetText(), "Test Moor", "the zones are here too")
        t:ok(ns.market._Frame() == nil or ns.market._Frame().gold == nil, "and no longer on the Market page")
        -- At an auction house: the buttons are back, and the list line opens Sell.
        house = true
        H:Fill()
        t:ok(hf.postBar:IsShown() and hf.buyBar:IsShown(), "at an auction house Post next and Buy next are there")
        local show, to = H.Show, nil
        H.Show = function(_, v) to = v end
        local l2 = row("List 2 things")
        local fine = l2 and pcall(l2:GetScript("OnClick"), l2)
        H.Show = show
        t:ok(fine and to == "sell", "and the things to list open the Sell view")
        H:Hide()
        t:ok(not f:IsShown(), "closed with the window")
    end)
    GP.State, GP.Look, G.Now, G.Start, MD.GoTo, W.Set, P.AtHouse, S.GoTo, H.PaintButtons = keep.state, keep.look, keep.now, keep.start, keep.go, keep.set, keep.at, keep.to, keep.quiet
    putBack()
    t:ok(ok, "the view works" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "gold plan: closed, nothing is worked out any more, and opened again it starts over", function(t)
    local G, P, D, H = ns.goldHour, ns.posting, ns.disposition, ns.auctionHub
    local putBack = H.Keep()
    local keep = { job = G.Job, after = ns.perf.After, keepFor = G.KEEP, spread = P.Spread, warmed = D.Warmed, buttons = H.PaintButtons, when = D.WhenWarm }
    local due, steps, lists, stopped, warm, waits = {}, 0, 0, 0, false, {}
    local function frame() local now = due; due = {}; for _, fn in ipairs(now) do fn() end end
    H:Hide()   -- (open as you left it: closed first, as it is in most sessions)
    G.Stop()
    local ok, err = pcall(function()
        -- (A job that's never done, so no answer of the test's is kept.)
        G.Job = function() local job = { at = 1, d = {} }; job.steps = { function() steps = steps + 1; job.at = 1; error("frame over", 0) end }; return job end
        local run = G.Run
        G.KEEP = 0
        ns.perf.After = function(_, fn) due[#due + 1] = fn end
        P.Spread = function() lists = lists + 1; return { Stop = function() stopped = stopped + 1 end } end
        D.Warmed = function() return warm end
        D.WhenWarm = function(fn) waits[#waits + 1] = fn end
        H.PaintButtons = function() end
        G.Run = function(job) pcall(job.steps[1]) return false end
        local fine, why = pcall(function()
            -- (26.53.143) Just after a load, your bags not decided yet: it waits for them, and closing it ends that wait.
            H:Show("gold")
            t:ok(#waits == 1 and lists == 0, "bags not decided yet: it waits for them")
            H:Hide(); warm = true
            H:Show("gold")
            t:eq(lists, 1, "closed and opened once they are: gone through at once, not waiting for the wait from before")
            waits[1]()
            t:eq(lists, 1, "that one's answer, when it comes, starts nothing more")
            H:Hide()
            steps, lists, stopped, due = 0, 0, 0, {}
            H:Show("gold"); frame(); frame()
            t:ok(steps == 2 and lists == 1, "open: a part a frame")
            H:Hide(); frame(); frame()
            t:eq(steps, 2, "closed: the rest isn't worked out"); t:eq(stopped, 1, "nor your bags gone through"); t:eq(#due, 0, "and nothing waits for a next frame")
            H:Show("gold"); H:Hide(); H:Show("gold")
            frame(); t:eq(steps, 3, "closed and opened in one frame: one round of work, not two")
            H:Show("sum"); frame()
            t:eq(steps, 3, "another view: it stops too")
        end)
        G.Run = run
        if not fine then error(why, 0) end
    end)
    G.Stop()
    G.Job, ns.perf.After, G.KEEP, P.Spread, D.Warmed, H.PaintButtons, D.WhenWarm = keep.job, keep.after, keep.keepFor, keep.spread, keep.warmed, keep.buttons, keep.when
    putBack()
    t:ok(ok, "it works" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "gold plan: your week is priced one thing at a time, and comes out the same", function(t)
    local F = ns.farmLog
    local d = { [5] = { Moor = { s = 4000, c = 10, i = { kill = { [1] = 2, [2] = 5 } } }, Fen = { s = 900, c = 0, i = { herb = { [3] = 4 } } } } }
    local function value(id) return id * 10 end
    local n = 0
    local a, b = F.Rows(d, 1, value, nil), F.Rows(d, 1, value, nil, function() n = n + 1 end)
    t:eq(n, 3, "a breath for each thing"); t:ok(#a == 2 and #b == 2 and a[1].zone == b[1].zone and a[1].total == b[1].total and a[2].total == b[2].total, "the same zones and gold")
    local asked = false
    t:eq(ns.quests:NPCsByName({ "No Such Mob Of Flow's" }, function() asked = true return false end), nil, "a search by name for a closed view gives nothing")
    t:ok(asked or ns.quests.QuestieDB() == nil, "and isn't begun")
end)

ns:Register("test", "click: the Flow menu's Gold and a step waiting for gold open the plan", function(t)
    local GP, SM = ns.goldPlan, ns.stepMenu
    local show, n = GP.Show, 0
    local ok, err = pcall(function()
        GP.Show = function() n = n + 1 end
        local entry
        for _, it in ipairs(ns.menuWindows.Items()) do if it.menuWindow == "gold" then entry = it end end
        t:ok(entry and entry.text == "Gold" and not entry.disabled, "Gold is in the menu's windows")
        if entry then entry.func() end
        t:eq(n, 1, "a click opens it")
        local function find(g) for _, it in ipairs(SM.Items(g)) do if it.text == SM.GOLD then return it end end end
        local it = find({ key = "mount:riding", text = "Learn riding", unpayable = true })
        t:ok(it ~= nil, "a step you can't pay has it in its right-click"); if it then it.func() end
        t:eq(n, 2, "and it opens the plan"); t:eq(find({ key = "mount:riding", text = "Learn riding" }), nil, "one you can pay for hasn't")
    end)
    GP.Show = show
    t:ok(ok, "both work" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "gold plan: the diagnostics say what it decided, in any state", function(t)
    local ok, lines = t:runs("with nothing known", ns.goldPlan.Lines, nil, nil)
    if not ok then return end
    has(t, lines, "gold plan (Flow Auctions, Gold", "which view"); t:ok(#lines >= 3 and not table.concat(lines):find("|c", 1, true), "its lines, without colours")
end)
