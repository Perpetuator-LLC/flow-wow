-- Self-tests for the trip to your class trainer (Modules/Nav/TrainTrip.lua, 26.52.82).
-- "I'm being told by Flow Improvements that I need to go do all these class trainers because they got a level, but I
-- can't really do that at Undercity, so it's kind of annoying."
-- Same harness as Modules/Tests.lua. Trainers, ways and spells are made up; only Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local TT, Adv = ns.trainTrip, ns.advisor

local MIN = 60
-- A druid in Hillsbrad, home in Undercity: Moonglade by the teleport, Thunder Bluff by zeppelin and flight.
local function moonglade(left) return { goCast = { { name = "Teleport: Moonglade", sec = 1 * MIN } }, back = 25 * MIN, left = left, cast = 20, goHome = 16 * MIN, backHome = 4 * MIN, straight = 1 * MIN } end
local function bluff(left) return { go = 14 * MIN, goCast = { { name = "Teleport: Moonglade", sec = 6 * MIN } }, back = 14 * MIN, left = left, cast = 20, goHome = 13 * MIN, backHome = 4 * MIN, straight = 1 * MIN } end

ns:Register("test", "class training: there by your own spell and back by the hearthstone, its cooldown counted", function(t)
    local r = TT.Round(moonglade(0))
    t:ok(r.by == "Teleport: Moonglade" and r.backBy == "hearth", "the teleport there, the hearthstone back")
    t:near(r.sec, 1 * MIN + TT.TALK + 20 + 4 * MIN - 1 * MIN, 1, "less the way you'd go anyway")
    t:eq(TT.How(r), "Teleport: Moonglade there, your hearthstone back", "in words")
    local waits = TT.Round(moonglade(12 * MIN))
    t:near(waits.sec - r.sec, 12 * MIN - 1 * MIN - TT.TALK, 1, "12 min left on it: what's left once you're done there")
    local none = TT.Round(moonglade(nil))
    t:ok(none.backBy == nil and none.back == 25 * MIN, "no hearthstone: the long way back")
    local home = TT.Round({ left = 0, cast = 20, goHome = 30, back = 5 * MIN, straight = 0 })
    t:ok(home.by == "hearth" and home.backBy == nil, "a trainer at your inn: the hearthstone there, the road back")
    t:eq(TT.Round({ back = 5 }), nil, "no way there: nothing to weigh")
end)

ns:Register("test", "class training: the quicker trainer wins, and a trip has to be worth the spells", function(t)
    local function list(left)
        return { { name = "Turak", place = "Thunder Bluff", now = TT.Round(bluff(left)), ready = TT.Round(bluff(0)) },
                 { name = "Loganaar", place = "Moonglade", now = TT.Round(moonglade(left)), ready = TT.Round(moonglade(0)) } }
    end
    local state, e = TT.Judge(list(0), TT.Allowed(5, 3))
    t:ok(state == "trip" and e.name == "Loganaar", "five you use, the stone ready: Moonglade, not Thunder Bluff")
    state, e = TT.Judge(list(40 * MIN), TT.Allowed(2, 3))
    t:ok(state == "hearth" and e.name == "Loganaar", "the stone isn't ready: once it is")
    state = TT.Judge(list(0), TT.Allowed(0, 4))
    t:eq(state, "pass", "none of them used in fights: no trip of its own")
    t:eq(TT.Allowed(20, 0), TT.MOST, "never more than so long")
    t:eq(TT.Allowed(2, 0, true), TT.Allowed(2, 0) / 2, "half of it when money is tight")
    t:ok(TT.Dear(200, 1000) and not TT.Dear(50, 1000) and not TT.Dear(200, nil), "dear against what riding still needs; not saving: never")
    local n, others, price = TT.Payable({ { cost = 900, matters = false }, { cost = 500, matters = true }, { cost = 300, matters = true }, { cost = 50, matters = false } }, 700)
    t:ok(n == 1 and others == 1 and price == 300, "only what your money reaches counts, those you use first")
    n, others = TT.Payable({ { cost = 900, matters = true }, { matters = false } })
    t:ok(n == 1 and others == 1, "money not known: all of them")
    -- A yes doesn't flicker.
    local edge = { { name = "A", place = "A", now = { sec = 400 } } }
    t:eq((TT.Judge(edge, 360, false)), "pass", "a little too long: no")
    t:eq((TT.Judge(edge, 360, true)), "trip", "it was worth it a moment ago: it stays")
    t:eq((TT.Judge({}, 360)), "pass", "no trainer known: no trip")
    t:ok(TT.Teaches(60, 38) and TT.Teaches(nil, 38) and not TT.Teaches(6, 38) and TT.Teaches(6, 38, true), "a beginners' trainer isn't one for a level 38, unless you trained there last")
end)

local function spells()
    return { { text = "Train Claw at your class trainer", name = "Claw", cost = 4000, goalKey = "train:class", importance = 80 },
             { text = "Train Soothe Animal at your class trainer", name = "Soothe Animal", cost = 8000, goalKey = "train:class", importance = 80 },
             { text = "Maul: after Bear Form", waitsFor = "Bear Form", goalKey = "train:class", importance = 40 } }
end
local coin = function(c) return c .. "c" end
local use = function(s) return s == "Claw" and "fights" or nil end

ns:Register("test", "class training: one row for the spells, with the price, where and when", function(t)
    local two = { spells()[1], spells()[2] }
    local row = TT.Row(two, use, { state = "trip", place = "Moonglade", r = { sec = 6 * MIN, by = "Teleport: Moonglade", backBy = "hearth" } }, coin, 99999)
    t:eq(row.text, "2 spells to train at your class trainer, about 12000c: Moonglade and back in about 6 min (Teleport: Moonglade there, your hearthstone back)", "worth a trip")
    t:ok(row.importance >= 70 and not row.away and #row.sub == 2, "it stands up, and opens to both")
    t:eq(row.sub[1].short, "Claw, 4000c: you use it in fights", "the one that matters first")
    row = TT.Row(two, use, { state = "pass", place = "Thunder Bluff", r = { sec = 25 * MIN } }, coin, 5000)
    t:eq(row.text, "2 spells to train at your class trainer, about 12000c (more than you carry): Thunder Bluff, when you're next there", "not worth one")
    t:ok(row.importance < 40 and row.away and Adv.Urgency(row) == "later", "low and white")
    t:ok(not ns.leaving.Counts(row), "and not in \"before you leave\"")
    row = TT.Row({ spells()[1] }, use, { state = "hearth", place = "Moonglade", r = { sec = 300 }, left = 700 }, coin)
    t:eq(row.text, "1 spell to train at your class trainer (Claw), about 4000c: Moonglade, once your hearthstone is ready (12 min)", "one, waiting for the stone")
    t:ok(not TT.Row(two, use, nil, coin).text:find(": ", 1, true), "not weighed yet: no place promised")
    local rows
    with(TT, "Now", function() return nil end, function() rows = TT.Rows(spells(), function(i) return i.name == "Claw" end) end)
    t:eq(#rows, 3, "one you hid stays hidden on its own, one that waits stays its own row")
end)

ns:Register("test", "class training: click: the row opens to the list and folds away", function(t)
    local row = TT.Row({ spells()[1], spells()[2] }, use, nil, coin)
    row.source = "trainer"
    local key = Adv.KeyOf(row)
    local r = Adv.Rows({ row, { text = "B" } }, {}, false, 16, { [key] = true })
    t:ok(#r == 4 and r[1].open and r[2].kind == "sub" and r[3].kind == "sub" and r[4].item.text == "B", "opened: its spells under it")
    t:eq(#Adv.Rows({ row, { text = "B" } }, {}, false, 16, {}), 2, "folded: two rows")
    t:eq(#Adv.Rows({ row }, {}, false, 2, { [key] = true }), 2, "never more rows than fit")
    -- The list itself, clicked as a player would.
    local was = _G.FlowAdvicePanel and _G.FlowAdvicePanel:IsShown()
    with(Adv, "Collect", function() return { row } end, function()
        with(Adv, "IsHidden", function() return false end, function()
            if was then Adv:TogglePanel() end
            Adv:TogglePanel()
            local f = _G.FlowAdvicePanel
            if f and f:IsShown() and not InCombatLockdown() then
                Adv:Refresh()
                t:ok(pcall(f.rows[1]:GetScript("OnEnter"), f.rows[1]), "pointing at it")
                local ok, err = pcall(f.rows[1]:GetScript("OnClick"), f.rows[1], "LeftButton")
                t:ok(ok, "the click: " .. tostring(err))
                t:ok(f.rows[2]:IsShown() and f.rows[2].row.kind == "sub", "Claw's row under it")
                t:ok(pcall(f.rows[2]:GetScript("OnEnter"), f.rows[2]) and pcall(f.rows[2]:GetScript("OnClick"), f.rows[2], "LeftButton"), "one under it, pointed at and clicked")
                pcall(f.rows[1]:GetScript("OnClick"), f.rows[1], "LeftButton")
                t:ok(not f.rows[2]:IsShown(), "again: folded")
                f.opened = nil
            end
            if f and f:IsShown() then Adv:TogglePanel() end
        end)
    end)
    Adv:Refresh()
    if was then Adv:TogglePanel() end
end)

ns:Register("test", "class training: the step is a trip of its own only when it's worth one", function(t)
    local two = { { name = "Turak", points = { { map = 1456, x = 76, y = 27 } }, place = "Thunder Bluff", zone = 1456 },
                  { name = "Loganaar", points = { { map = 1450, x = 52, y = 40 } }, place = "Moonglade", zone = 1450 } }
    with(TT, "Trainers", function() return two end, function()
        with(TT, "Now", function() return { state = "trip", name = "Loganaar", place = "Moonglade", allowed = 900, r = { sec = 360, by = "Teleport: Moonglade", backBy = "hearth" } } end, function()
            local s = TT.Step()
            t:ok(s.trip and #s.names == 1 and s.names[1] == "Loganaar" and s.points[1].map == 1450, "at the trainer the trip is to")
        end)
        with(TT, "Now", function() return { state = "pass", allowed = 0 } end, function()
            local s = TT.Step()
            t:ok(not s.trip and #s.points == 2 and s.detour >= TT.DETOUR, "else at whichever you pass")
        end)
        with(TT, "Now", function() return nil end, function() t:ok(not TT.Step().trip, "not weighed yet: no trip promised") end)
    end)
    t:ok(pcall(TT.Look), "yours is weighed")
    t:ok(pcall(TT.Lines), "the diagnostics' lines")
    local found = false
    for _, n in ipairs(ns.places:TrainersFor("class:DRUID")) do if n == "Loganaar" then found = true end end
    t:ok(found or (ns.places.CanUse and not ns.places.CanUse("Loganaar", "trainer")), "a druid's trainer in Moonglade is known")
end)

ns:Register("test", "class training: a city without your trainer says so; a level says how many", function(t)
    t:eq(TT.CityLine("Undercity", "druid", { "Thunder Bluff", "Moonglade", "Darnassus" }), "Undercity has no druid trainer: yours are in Thunder Bluff and Moonglade.", "two of them named")
    t:eq(TT.InnLine({ town = "Tarren Mill" }, 1424), nil, "a village's inn: nothing said")
    local list = { { level = 38, category = "unavailable" }, { level = 38, category = "used" }, { level = 40, category = "unavailable" } }
    t:eq(TT.NewAt(38, list), 1, "one new at 38")
    t:eq(TT.NewAt(39, list), 0, "none at 39: nothing said")
end)

-- The whole weighing, from Hillsbrad with the home in Undercity: only the ways and places are made up.
ns:Register("test", "class training: weighed from Hillsbrad: Moonglade by the teleport, back by the hearthstone", function(t)
    local N, W, C, H = ns.nav, ns.hearthWhere, ns.crossings, ns.hearth
    local spots = { [1424] = { 0, 0, 0 }, [1458] = { 0, 1500, 0 }, [1456] = { 1, 0, 0 }, [1450] = { 1, 9000, 0 } }
    local left, plan, kept = 0, N.plan, ns.db.trainer.trip
    local yards = function() return function(a, b)
        if a.cont ~= b.cont then return 7 * 20 * MIN end   -- (the zeppelin: 20 minutes)
        return math.abs(a.wx - b.wx) + 70
    end end
    local function look()
        local v
        with(TT, "Items", function() return { spells()[1], { text = "Train Rake", name = "Rake", cost = 100, goalKey = "train:class" }, spells()[2] } end, function()
        with(ns.spellUse, "Of", function(s) return s ~= "Soothe Animal" and "fights" or nil end, function()
        with(ns.sellNotWear, "Saving", function() return false end, function()
        with(N, "PlayerPos", function() return { cont = 0, wx = 0, wy = 0, map = 1424 } end, function()
        with(N, "ToWorld", function(_, map) local s = spots[map]; if s then return s[1], s[2], s[3] end end, function()
        with(TT, "Money", function() return 99999 end, function()
        with(N, "TravelSpeed", function() return 7 end, function()
        with(W, "CostFn", yards, function()
        with(C, "OnwardFn", function() return function() end end, function()
        with(C, "List", function() return {} end, function()
        with(ns.travelSpells, "Mine", function() return { { name = "Teleport: Moonglade", map = 1450 } } end, function()
        with(H, "BindPoint", function() return { map = 1458, x = 0.5, y = 0.5 }, "Undercity" end, function()
        with(H, "CooldownLeft", function() return left end, function()
        with(TT, "Trainers", function() return {
            { name = "Turak", place = "Thunder Bluff", points = {}, spot = { cont = 1, wx = 0, wy = 0, map = 1456 } },
            { name = "Loganaar", place = "Moonglade", points = {}, spot = { cont = 1, wx = 9000, wy = 0, map = 1450 } } } end, function()
            N.plan = {}
            local ok, r = pcall(TT.Look)
            N.plan = plan
            t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(r))))
            v = ok and r or nil
        end) end) end) end) end) end) end) end) end) end) end) end) end) end)
        return v
    end
    ns.db.trainer.trip = nil
    local v = look()
    t:ok(v and v.state == "trip" and v.name == "Loganaar", "worth it, at Loganaar: " .. tostring(v and v.state) .. ", " .. tostring(v and v.name))
    t:ok(v and v.r.by == "Teleport: Moonglade" and v.r.backBy == "hearth" and v.matter == 2 and #v.list == 2, "there by the teleport, back by the stone; both trainers weighed")
    t:ok(v and v.r.sec > 4 * MIN and v.r.sec < 6 * MIN, "about 5 minutes: " .. tostring(v and math.floor(v.r.sec)))
    left = 40 * MIN
    v = look()
    t:ok(v and v.state == "hearth" and v.name == "Loganaar", "the stone not ready and the zeppelin long: once it's ready: " .. tostring(v and v.state))
    left = nil
    v = look()
    t:eq(v and v.state, "pass", "no hearthstone: when you're next there")
    ns.db.trainer.trip = kept
end)
