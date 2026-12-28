-- Self-tests for what makes you the most gold an hour (26.53.16, Modules/Items/GoldHour.lua), over Flow Auctions'
-- Market view. Same harness as Modules/Tests.lua. The numbers are made up; nothing saved is read or changed but in the
-- last two, which only read.
--
-- "What is the fastest way that we have found to make gold? Is it running dungeons? Is it gathering herbs? Is it
-- skinning? From what areas?"

local _, ns = ...

local function coin(c) return string.format("%dc", math.floor(c + 0.5)) end
local function name(id) return "item" .. id end
local function has(t, list, text, msg)
    local all = table.concat(list, "\n")
    t:ok(all:find(text, 1, true) ~= nil, msg .. ": " .. all)
end

ns:Register("test", "gold an hour: a beast's corpse and skin over a kill's own time", function(t)
    local G, F = ns.goldHour, ns.farmLog
    local price = { [1] = 200, [2] = 500, [3] = 50, [4] = 100000 }
    local function value(id) return price[id] end
    -- 40 skinned: 32 good leather, 8 better. 50 looted whole: 25 flesh, and one thing worth 10g.
    local e = { a = 50, l = { [3] = 25, [4] = 1 }, s = 40, k = { [1] = 32, [2] = 8 }, g = "Skinning" }
    local m = G.Mob(e, { secs = 40, walk = 20, n = 12 }, 99, value, F.Luck)
    if not m then return t:ok(false, "a beast fought and skinned is listed") end
    t:near(m.skin, 260, 0.01, "its skin: 80% at 2s and 20% at 5s")
    t:near(m.loot, 25, 0.01, "its loot, without the thing that came once")
    t:eq(m.lucky[1] and m.lucky[1].id, 4, "which is luck")
    t:eq(m.secs, 60, "the fight, afterwards and its own walk")
    t:near(m.perHour, 17100, 0.01, "2.85s a minute, for an hour"); t:eq(m.hint, nil, "40 skinned is no hint")
    t:eq(m.parts[1].id, 1, "what brings most first")
    -- Poor leather quickly against good leather slowly.
    local quick = G.Mob({ s = 40, k = { [3] = 40 } }, { secs = 8, walk = 4, n = 9 }, nil, value, F.Luck)
    local slow = G.Mob({ s = 40, k = { [2] = 40 } }, { secs = 180, walk = 20, n = 9 }, nil, value, F.Luck)
    t:ok(quick and slow and quick.perHour > slow.perHour, "half a silver in 12 s beats 5 silver in 200 s")
    t:eq(quick and quick.loot, nil, "with too few corpses looted whole its loot isn't counted")
    local few = G.Mob({ s = 6, k = { [1] = 6 } }, { secs = 30, n = 4 }, 10, value, F.Luck)
    t:ok(few and few.hint and few.anyWalk and few.walk == 10, "6 skinned is a hint, and your usual walk stands in for its own")
    t:eq(G.Mob({ s = 4, k = { [1] = 4 } }, { secs = 30, n = 9 }, 10, value, F.Luck), nil, "4 skinned says nothing")
    t:eq(G.Mob({ s = 40, k = { [1] = 40 } }, nil, 10, value, F.Luck), nil, "nor one never timed")
    t:eq(G.Mob({ s = 40, k = { [9] = 40 } }, { secs = 30, n = 9 }, 10, value, F.Luck), nil, "nor one whose skin has no price")
    m.name, m.place, m.places, m.slow = "Test Raptor", "Test Highlands", 12, 1
    local tip = G.MobTip(m, coin, name)
    has(t, tip, "60 s a kill, 285c a kill with its skin", "the tip says the time and what a kill gives")
    has(t, tip, "40 s fighting, looting and healing up, 20 s walking to it", "and what the time is made of")
    has(t, tip, "Its skin, 260c: item1 80%, item2 20%", "the leathers and how often")
    has(t, tip, "Most of them: Test Highlands, 12 places", "where"); has(t, tip, "Slow to sell", "and that it sells slowly")
    has(t, G.MobTip(few, coin, name), "A hint: only 6 skinned and 4 kills timed", "a hint says so")
end)

ns:Register("test", "gold an hour: herbs and ore, tried or not, and where they grow", function(t)
    local G = ns.goldHour
    -- Questie's own shape: a name and spawns by area; two objects of one kind.
    local mapOf = function(area) return ({ [36] = 1416, [45] = 1417, [46] = 1417 })[area] end
    local a = G.Places({ name = "Wintersbite", spawns = { [36] = { { 40, 50 }, { 41, 51 }, { -1, -1 } }, [45] = { { 1, 1 } }, [46] = { { 2, 2 } }, [999] = { { 3, 3 } } } }, "Wintersbite", mapOf)
    t:ok(a and a[1416] == 2 and a[1417] == 2, "places by zone: two areas of one zone together, none for a dungeon's -1 or an area with no map")
    t:eq(G.Places({ name = "Old Chest", spawns = {} }, "Wintersbite", mapOf), nil, "another object under that number is left alone")
    t:eq(G.Places(nil, "Wintersbite", mapOf), nil, "no Questie: nothing, and no error")
    local where, all = G.Where({ a, { [1416] = 5 } }, { [1417] = 1, [1420] = 3 })
    t:eq(all, 12, "all of them, with those you gathered at"); t:ok(where[1].map == 1416 and where[1].n == 7, "the zone with most first")
    t:ok(where[2].map == 1420 and where[3].n == 2, "your own spots count where Questie has fewer")
    where[1].name, where[2].name, where[3].name = "Alterac", "Tirisfal", "Arathi"
    local new = { name = "Wintersbite", prof = "Herbalism", skill = 195, each = 1600, picked = 0, where = where, beside = { "Goldthorn 82" } }
    local l, r = G.NodeCells(new, coin)
    t:ok(l == "Wintersbite" and r == "1600c each, not tried", "never gathered: a price and that it's not tried: " .. r)
    local tip = G.NodeTip(new, coin)
    has(t, tip, "there's no gold an hour to say", "and no gold an hour is made up")
    has(t, tip, "Alterac 7, Tirisfal 3, Arathi 2", "its zones and places"); has(t, tip, "In Alterac too: Goldthorn 82", "and what grows beside it")
    has(t, tip, "How fast it sells isn't known", "nothing followed: said")
    local got = { name = "Fadeleaf", prof = "Herbalism", skill = 160, each = 170, picked = 21, rate = 3, looks = 0.4, slow = true, where = {} }
    t:eq(select(2, G.NodeCells(got, coin)), "170c each, got 21, slow", "gathered, and slow to sell")
    has(t, G.NodeTip(got, coin), "Where it grows isn't known", "no Questie and no spots of yours")
    has(t, G.NodeTip(got, coin), "About 3 go an hour at your auction house, over 0.4 h of looks: slow", "how fast, and from how long a look")
    t:eq(select(2, G.NodeCells({ name = "X", picked = 0 }, coin)), "no price, not tried", "no price is said")
    -- Every herb and vein has its item, and the item's name fits it.
    local NB = ns.nearby
    local items = NB.Items(function() return nil end)
    for n in ns:Each("gatherNode") do t:ok(type(items[n]) == "number", "Flow knows what comes out of " .. n) end
    t:ok(NB.Fits("Gold Vein", "Gold Ore") and NB.Fits("Fadeleaf", "Fadeleaf") and not NB.Fits("Gold Vein", "Silver Ore"), "an item whose name doesn't fit isn't used")
    t:eq(NB.Items(function(id) return id == 3818 and "Wrong Thing" or nil end)["Fadeleaf"], nil, "a wrong number does no harm")
end)

ns:Register("test", "gold an hour: the best is said first, a hint as a hint, and slow things as slow", function(t)
    local G = ns.goldHour
    t:ok(G.Slow(5, 20) and not G.Slow(50, 20) and not G.Slow(nil, 20), "fewer go than you'd bring: slow; not known isn't")
    local items = { { id = 1, n = 20, v = 900 }, { id = 2, n = 4, v = 300 }, { id = 3, n = 1, v = 80 }, { id = 4, n = 1, v = 5000 } }
    local slow, unknown = G.Sales(items, { items[4] }, 3600, function(id) return ({ [1] = 10, [2] = 10 })[id] end)
    t:ok(#slow == 1 and slow[1] == 1, "20 an hour of a thing that goes 10 an hour"); t:eq(unknown, 80, "what nobody followed, without the luck")
    local runs = G.Runs({ { zone = "A", acts = { herbs = { secs = 1200, v = 4000 }, kills = { secs = 9000, v = 1 } } },
        { zone = "B", acts = { mining = { secs = 9000, v = 20000 }, herbs = { secs = 60, v = 900 } } } }, 600)
    t:eq(#runs, 2, "herbs or ore of a zone with ten minutes of it; not its kills"); t:ok(runs[1].zone == "A" and runs[1].hint, "best first, 20 minutes a hint")
    t:ok(runs[2].source == "mining" and not runs[2].hint, "2.5 hours of ore is none")
    local d = { zones = { { zone = "Dungeon", perHour = 9000, secs = 1800, hint = true, lucky = {} }, { zone = "Moor", perHour = 5000, secs = 9000, lucky = {} } },
        mobs = { { name = "Raptor", perHour = 7000, skinned = 60 } }, runs = {}, nodes = { { name = "Goldthorn", each = 900, picked = 4 }, { name = "Firebloom", each = 700, picked = 0 } } }
    local best, sure = G.Best(d)
    t:ok(best and best.row.zone == "Dungeon" and sure and sure.row.name == "Raptor", "the best of all, and the best that's more than a hint")
    local say = G.Headline(d, coin)
    for _, text in ipairs({ "Dungeon, 9000c (a hint, only 0.5 h)", "Surer: kill and skin Raptor, about 7000c", "Not tried: Firebloom, 700c each", "not sales" }) do
        t:ok(say:find(text, 1, true) ~= nil, "the sentence says '" .. text .. "': " .. say)
    end
    d.zones[1].hint = nil
    t:eq(select(2, G.Best(d)), nil, "a sure best needs no second")
    t:ok(G.Headline({ zones = {}, mobs = {}, runs = {}, nodes = {} }, coin):find("not known yet", 1, true) ~= nil, "a new character: said plainly")
    -- The lists: what isn't known yet, what this character can't do, and five lines at most.
    local empty = { zones = {}, mobs = {}, runs = {}, nodes = {} }
    t:eq(G.ListOf("zones", nil, {}, coin, name)[1].left, "Working it out...", "still working")
    t:eq(G.ListOf("mobs", empty, {}, coin, name)[1].left, "This needs Skinning.", "no Skinning")
    t:eq(G.ListOf("nodes", empty, {}, coin, name)[1].left, "This needs Herbalism or Mining.", "no gathering")
    t:ok(G.ListOf("mobs", empty, { Skinning = true }, coin, name)[1].left:find("Skin 5", 1, true) ~= nil, "Skinning and nothing skinned: what fills it")
    local many = { zones = {}, mobs = {}, runs = {}, nodes = d.nodes }
    for i = 1, 9 do many.runs[i] = { source = "herbs", zone = "Z" .. i, perHour = 10 - i, secs = 9000 } end
    local list = G.ListOf("nodes", many, {}, coin, name)
    t:eq(#list, G.SHOWN, "five lines"); t:eq(list[1].left, "Herbs, Z1", "your own rate first, once you've gathered"); t:eq(list[5].left, "Firebloom", "and what you haven't tried still there")
    -- A zone's tip.
    local z = { zone = "Moor", perHour = 5000, secs = 9000, lucky = { { id = 4, n = 1, v = 5000 } }, slow = { 1 }, unknown = 80,
        row = { by = { kills = 6000, herbs = 200 }, coin = 300, items = items, acts = { herbs = { secs = 1200, v = 200 } } } }
    local tip = G.ZoneTip(z, coin, name)
    has(t, tip, "In all, luck too: kills 6000c, coin 300c, herbs 200c", "what it came from"); has(t, tip, "Left out as luck (came once or twice, worth a lot): item4 5000c", "the luck, apart")
    has(t, tip, "by what you did: herbs 20 min", "the time by what you did"); has(t, tip, "Slow to sell", "what sells slowly"); has(t, tip, "80c of it is things", "and what nobody followed")
end)

ns:Register("test", "gold an hour: worked out a few milliseconds a frame, and an error stops nothing", function(t)
    local G = ns.goldHour
    local clock, did = 0, 0
    local function step(ms) return function() clock = clock + ms; did = did + 1 end end
    local job = { at = 1, d = {}, steps = { step(3), step(3), step(3), step(9), step(1) } }
    local now = function() return clock end
    t:eq(G.Run(job, 4, now), false, "not done"); t:eq(did, 2, "stops at the first step past the budget")
    G.Run(job, 4, now); t:eq(did, 4, "then goes on where it was")
    t:eq(G.Run(job, 4, now), true, "until it's done"); t:ok(job.goes == 3 and job.slow == 9 and job.slowAt == 4, "and it knows its slowest step")
    local note = ns.problems.Note
    ns.problems.Note = function() end
    local bad = { at = 1, d = {}, steps = { function() error("nope") end, step(1) } }
    local ok, done = pcall(G.Run, bad, 4, now)
    ns.problems.Note = note
    t:ok(ok and done and tostring(bad.err):find("nope", 1, true) ~= nil, "a step that fails is noted and the rest still done")
end)

ns:Register("test", "gold an hour: works with no Questie", function(t)
    local G, Q = ns.goldHour, ns.quests
    local db, get = Q.QuestieDB, Q.QuestieGet
    Q.QuestieDB, Q.QuestieGet = function() return nil end, function() error("asked for Questie") end
    local nodes = { { name = "No Such Herb", objects = { 999999991 } } }
    local ok, err = pcall(G.Settle, nodes)
    Q.QuestieDB, Q.QuestieGet = db, get
    t:ok(ok, "no error" .. (ok and "" or (": " .. tostring(err)))); t:ok(nodes[1].where and #nodes[1].where == 0, "no places, said as not known")
end)

ns:Register("test", "click: Flow Auctions' Market view says what makes the most gold an hour, and explains each line", function(t)
    if InCombatLockdown() then return end
    local H, M, G = ns.auctionHub, ns.market, ns.goldHour
    local putBack = H.Keep()
    local gather, rows0, offset0, now0, start0 = M.Gather, M.rows, M.offset, G.Now, G.Start
    local d = { zones = { { zone = "Test Moor", perHour = 23400, secs = 3600, hint = true, lucky = {}, row = { by = { kills = 100 }, coin = 0, items = {}, acts = {} } } },
        mobs = { { name = "Test Raptor", perHour = 36900, skinned = 83, kills = 30, fight = 40, walk = 16, secs = 56, skin = 200, loot = 100, looted = 50, parts = {} } },
        runs = {}, nodes = { { name = "Test Herb", prof = "Herbalism", skill = 1, each = 1600, picked = 0, where = {} } } }
    local after
    M.Gather = function() return {} end
    G.Now = function() return after and d or nil end
    G.Start = function(fn) after = after or fn return true end
    local ok, err = pcall(function()
        G.Now = function() return nil end
        H:Show("market")
        local f = M._Frame()
        local g = f and f.gold
        t:ok(g and g:IsShown(), "the lists stand on the Market page itself")
        if not g then return end
        t:ok((g.say:GetText() or ""):find("working it out", 1, true) ~= nil, "while it's worked out, it says so")
        G.Now = function() return d end
        t:ok(type(after) == "function", "opening the view starts it"); after()
        t:ok((g.say:GetText() or ""):find("Test Raptor", 1, true) ~= nil, "the best of all in the sentence: " .. tostring(g.say:GetText()))
        t:eq(g.cols.zones.rows[1].left:GetText(), "Test Moor", "a zone"); t:eq(g.cols.mobs.rows[1].left:GetText(), "Test Raptor", "a beast")
        t:ok((g.cols.nodes.rows[1].right:GetText() or ""):find("not tried", 1, true) ~= nil, "a herb you haven't tried")
        t:ok(not g.cols.mobs.rows[2]:IsShown(), "no empty lines to point at")
        for key, c in pairs(g.cols) do
            for _, r in ipairs({ c.head, c.rows[1] }) do
                local fine, why = pcall(r:GetScript("OnEnter"), r)
                t:ok(fine and GameTooltip:NumLines() >= 2, "pointing at a line of " .. key .. " explains it" .. (fine and "" or (": " .. tostring(why))))
                r:GetScript("OnLeave")(r)
            end
        end
        H:Hide()
    end)
    G.Now, G.Start = now0, start0
    M.Gather, M.rows, M.offset = gather, rows0, offset0
    putBack()
    t:ok(ok, "the view works" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "gold an hour: the diagnostics print the same comparison", function(t)
    local G = ns.goldHour
    local d = { zones = { { zone = "Test Moor", perHour = 23400, secs = 3600, hint = true, lucky = {}, row = { by = {}, coin = 0, items = {}, acts = {} } } }, mobs = {}, runs = {}, nodes = {}, whole = true }
    local ok, lines = t:runs("the lines build", G.Lines, d)
    if not ok then return end
    has(t, lines, "Test Moor: ", "a zone's line"); has(t, lines, "kill and skin: 0", "an empty list says it's empty")
    t:ok(not table.concat(lines):find("|c", 1, true), "no colours in the text file")
end)
