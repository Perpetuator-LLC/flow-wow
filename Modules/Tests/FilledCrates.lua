-- Self-tests for crates you've filled (26.53.119, Items/FilledCrates.lua): known in your bags before any hand-in was
-- learned, on the route as a delivery, kept in your bags, handed in once for each. Everything stood in for is Flow's own.
--
-- "I am trying to go get rid of these waylaid crates. I have 2 of them filled, and I think it completes the quest." The
-- save of 31 December: two sealed crates and two empty ones, "2 to deliver, 0 ready in your bags".

local _, ns = ...

local with = ns.tests.With

local FAMILY = "Waylaid Crate"
local TEXTILES, EARTHLY = 987654921, 987654922
local EXPERT, JOURNEY = 987654931, 987654932

local function info()
    return { [TEXTILES] = { name = "Waylaid Crate: Expert Textiles" }, [EARTHLY] = { name = "Waylaid Crate: Earthly Expert Herbs" },
        [987654923] = { name = "Waylaid Crate: Journeyman Herbs" } }
end
local function facts(more)
    local f = { handIn = {}, notFor = {}, sealedOf = {}, info = info(), tiers = ns.filledCrates.Tiers(info()) }
    for k, v in pairs(more or {}) do f[k] = v end
    return f
end
local function expert() return { id = EXPERT, name = "Sealed Expert Crate", bound = true, sell = 0, count = 1 } end
local function journey() return { id = JOURNEY, name = "Sealed Journeyman Crate", bound = true, sell = 0, count = 1 } end
local function empties()
    return { { id = TEXTILES, name = "Waylaid Crate: Expert Textiles", kind = "fill", count = 1, family = FAMILY, sale = 1270,
            bundles = { { n = 40, name = "Mageweave Cloth" }, { n = 20, name = "Heavy Leather" } } },
        { id = EARTHLY, name = "Waylaid Crate: Earthly Expert Herbs", kind = "fill", count = 1, family = FAMILY, sale = 4280,
            bundles = { { n = 20, name = "Liferoot" } } } }
end
-- What FC.InBags makes of these items.
local function judged(items, f)
    local out = {}
    for _, it in ipairs(items) do
        local counted, how, why = ns.filledCrates.Judge(it, FAMILY, f)
        if counted ~= nil then out[#out + 1] = { id = it.id, name = it.name, count = it.count, counted = counted, how = how, why = why } end
    end
    return out
end
local function byKey(list)
    local out = {}
    for _, g in ipairs(list) do out[g.key] = g end
    return out
end

-- The plan pass with these filled crates and the two empty ones. -> the steps by key, what quests want, CR.wanted
local function pass(t, filled)
    local FC, CS, CR = ns.filledCrates, ns.crateSteps, ns.crates
    local was = { crates = ns.db.crates, value = ns.db.crateValue, wanted = CR.wanted, last = CS.last, watch = CS.watch, confirm = CS.toConfirm, stamp = CS.stamp }
    ns.db.crates, ns.db.crateValue = { handIn = {}, families = {}, info = info() }, { need = {} }
    CS.toConfirm = nil
    local list = {
        { key = "100361:1", title = "You're Hired!", text = "You're Hired!: 1 -> 3 Waylaid Crates delivered", left = 2, kind = "talk",
            npcs = { "Dokimi" }, points = {}, details = {}, area = true },
        { key = "100361:done", title = "You're Hired!", text = "Dokimi: turn in \"You're Hired!\"", deps = { "100361:1" } } }
    local need, wanted
    local ok, err = pcall(function()
        with(CR, "Cached", empties, function()
        with(CS, "Stock", function(name) return name == "Mageweave Cloth" and 9 or 0, 0, nil end, function()
        with(FC, "InBags", function() return judged(filled, facts()) end, function()
        with(FC, "Wants", function() return {} end, function()
            CS.Apply(list)
            need, wanted = ns.db.crateValue.need, CR.wanted
        end) end) end) end)
    end)
    ns.db.crates, ns.db.crateValue = was.crates, was.value
    CR.wanted, CS.last, CS.watch, CS.toConfirm, CS.stamp = was.wanted, was.last, was.watch, was.confirm, was.stamp
    t:ok(ok, "the pass runs: " .. tostring(err))
    return byKey(list), need or {}, wanted or {}, list
end

ns:Register("test", "filled crates: two sealed, two empty, 2 to deliver: hand them in, nothing to fill", function(t)
    local s, need, wanted, list = pass(t, { expert(), journey() })
    local g = s["100361:1"]
    t:eq(g.text, "You're Hired!: hand in 2 sealed crates to Dokimi", "what to do, and with whom")
    t:eq(#(g.deps or {}), 0, "it waits for nothing")
    t:ok(not g.blockedBy and not g.area, "nothing in its way, one person to go to")
    t:eq(#list, 2, "no step to get materials or to fill one")
    local tip = table.concat(g.details, " | ")
    t:ok(tip:find("Sealed Expert Crate, Sealed Journeyman Crate", 1, true) and tip:find("one crate each time", 1, true), "the tooltip: which, and how the hand-in works: " .. tip)
    t:ok(tip:find("Fill your", 1, true) == nil, "and nothing of filling more")
    t:eq(next(need), nil, "the empty ones are weighed as with no quest wanting them")
    t:eq(next(wanted), nil, "and the Flow key fills none for it")
    local kept, held = ns.nav.HoldForDropped({ g, s["100361:done"] }, s)
    t:ok(#kept == 2 and #held == 0, "the delivery and the quest's own turn-in are both on the route")
    -- The empty ones, weighed so.
    local plan = ns.crateValue.Plan(empties(), { need = need, want = 0 })
    t:ok(plan[TEXTILES].act == "sell" and plan[EARTHLY].act == "sell", "both sold empty")
    -- Its words read once more, as a second pass would.
    t:eq(ns.crateSteps.Words(g), "1 -> 3 Waylaid Crates delivered", "the log's own words are kept beside it")
end)

ns:Register("test", "filled crates: one ready of two asks for one more; none ready for two", function(t)
    local s, need, wanted = pass(t, { expert() })
    local g = s["100361:1"]
    t:eq(#(g.deps or {}), 1, "one more to fill first")
    t:eq(need["waylaid crate"] and need["waylaid crate"].n, 1, "one of the empty ones kept for it")
    t:ok(wanted["waylaid crate"] ~= nil, "which the Flow key may fill")
    t:eq(g.text, "You're Hired!: hand in Sealed Expert Crate to Dokimi", "the one that's ready, by name")
    s, need = pass(t, {})
    g = s["100361:1"]
    t:eq(#(g.deps or {}), 2, "none ready: both to fill")
    t:eq(need["waylaid crate"] and need["waylaid crate"].n, 2, "both kept for it")
    t:eq(g.text, "You're Hired!: 1 -> 3 Waylaid Crates delivered", "the log's words stand")
end)

ns:Register("test", "filled crates: known from what was learned, else from the item itself, and never any old crate", function(t)
    local FC = ns.filledCrates
    local function judge(it, more) return FC.Judge(it, FAMILY, facts(more)) end
    local yes, how, why = judge(expert())
    t:ok(yes and how == "looks" and why:find("inferred", 1, true), "Sealed Expert Crate: counted, and said to be inferred")
    yes, how = judge(expert(), { sealedOf = { [TEXTILES] = EXPERT } })
    t:ok(yes and how == "filled", "filling one of yours made it: known")
    yes, how = judge(expert(), { handIn = { [EXPERT] = { q = 91900, name = "Sealed Expert Crate", title = "A Sealed Crate" } } })
    t:ok(yes and how == "handed", "one was handed in and counted: known")
    t:eq((judge(expert(), { notFor = { [EXPERT] = "Sealed Expert Crate" } })), false, "one was handed in and didn't count: not any more")
    yes, how = judge({ id = 5, name = "Packed Goods", bound = true, sell = 0 }, { sealedOf = { [TEXTILES] = 5 } })
    t:ok(yes and how == "filled", "made by filling one, whatever it's called")
    t:eq((judge({ id = 5, name = "Sealed Artisan Crate", bound = true, sell = 0 })), true, "a tier you've had no crate of")
    t:eq((judge({ id = 5, name = "Expert Crate", bound = true, sell = 0 })), true, "not called sealed, of a tier crates come in")
    for _, it in ipairs({
        { id = 5, name = "Lost Shipping Crate", bound = true, sell = 0 },
        { id = 5, name = "Sealed Supply Crate", bound = true, sell = 0, quest = true },
        { id = 5, name = "Sealed Crate", bound = false, sell = 0 },
        { id = 5, name = "Sealed Crate", sell = 0 },
        { id = 5, name = "Sealed Crate", bound = true, sell = 25 },
        { id = 5, name = "Sealed Crate", bound = true, sell = 0, opens = true } }) do
        local no, _, words = judge(it)
        t:ok(no == false and type(words) == "string", it.name .. ": not counted, and said why: " .. tostring(words))
    end
    t:eq((judge({ id = 5, name = "Sealed Expert's Writ", bound = true, sell = 0 })), nil, "a writ: nothing to do with it")
    t:eq((judge({ id = 5, name = "Crate With Holes", bound = true, sell = 0 })), nil, "nor a crate of another kind")
    t:eq((judge({ id = TEXTILES, name = "Waylaid Crate: Expert Textiles", bound = true, sell = 0 })), nil, "nor one still to fill")
end)

ns:Register("test", "filled crates: the bags keep one, and say which quest it's for", function(t)
    local FC, D = ns.filledCrates, ns.disposition
    local rule = ns:Get("disposition", "filledCrate")
    t:ok(rule.order < ns:Get("disposition", "leftover").order and rule.order < ns:Get("disposition", "unsellable").order, "asked before what sells, banks or throws out")
    local item = { id = EXPERT, name = "Sealed Expert Crate", bound = true, sellPrice = 0, classID = 15, quality = 1 }
    local saved = ns.db.crateValue
    ns.db.crateValue = { need = {}, who = { [100361] = "Dokimi", last = "Dokimi" } }
    local wanted, free, other
    local ok, err = pcall(function()
        with(FC, "Facts", facts, function()
        with(FC, "WantFor", function() return { q = 100361, title = "You're Hired!", family = FAMILY, left = 2 } end, function() wanted = rule.check(item) end)
        with(FC, "WantFor", function() return nil end, function()
            free = rule.check(item)
            other = rule.check({ id = 7, name = "Lost Shipping Crate", bound = true, sellPrice = 0, quality = 1 })
        end) end)
    end)
    ns.db.crateValue = saved
    t:ok(ok, tostring(err))
    t:ok(wanted and wanted.action == "keep" and not wanted.destroy, "kept")
    t:eq(wanted and wanted.reason, "Hand it in to Dokimi for You're Hired!: a filled crate, and it still wants 2", "with its reason")
    t:ok(free and free.action == "keep" and free.reason:find("Merchant's Favor", 1, true), "no quest wants it: kept for its Favor")
    t:eq(other, nil, "another crate: left to the other rules")
    local row = { id = EXPERT, action = "keep", rule = "filledCrate", reason = wanted and wanted.reason, kind = "Miscellaneous: Junk", count = 1, stacks = 1 }
    t:eq((ns.banker.Banks(row, {}, {}, {}, {})), false, "never put in the bank")
    t:ok(ns.bagRoom.Stays({ id = EXPERT, action = "keep" }, {}) ~= nil, "never one to drop")
    t:ok(D ~= nil, "the bags' rules are there")
end)

ns:Register("test", "filled crates: what a quest wants is read from its line in the log", function(t)
    local FC = ns.filledCrates
    local w = FC.WantOf("1/3 Waylaid Crates delivered", { FAMILY })
    t:ok(w and w.left == 2 and w.family == FAMILY, "1/3: two more")
    w = FC.WantOf("Waylaid Crates delivered: 3/3", { FAMILY })
    t:eq(w and w.left, 0, "3/3: none, the count last as well")
    t:eq(FC.WantOf("0/10 Thistlefur Totems", { FAMILY }), nil, "another objective: nothing")
end)

ns:Register("test", "filled crates: a hand-in teaches which item counts, and which doesn't", function(t)
    local CS, FC = ns.crateSteps, ns.filledCrates
    local saved, pend = ns.db.crates, CS.toConfirm
    local yes, no, waits
    local ok, err = pcall(function()
        local function run(left, ago)
            ns.db.crates = { handIn = {}, notFor = {}, sealedOf = {}, info = info() }
            CS.toConfirm = CS.Pend(nil, { { id = EXPERT, name = "Sealed Expert Crate" } },
                { left = { ["waylaid crate"] = 1 }, wants = { ["waylaid crate"] = 100361 }, title = "A Sealed Crate" }, 91901, GetTime() - ago)
            with(FC, "LeftFor", function() return left end, CS.ConfirmNow)
            return ns.db.crates, CS.toConfirm ~= nil
        end
        yes = run(0, 1)      -- (the last one: the quest has them all, its step is gone from the route)
        no = run(1, CS.SETTLE + 1)
        waits = select(2, run(1, 1))
    end)
    ns.db.crates, CS.toConfirm = saved, pend
    t:ok(ok, tostring(err))
    t:ok(yes and yes.handIn[EXPERT] and yes.handIn[EXPERT].q == 91901, "the count went up: learned, with the hand-in that took it")
    t:eq(no and no.notFor[EXPERT], "Sealed Expert Crate", "it didn't, and has had its time: not taken for one again")
    t:eq(waits, true, "right after the hand-in: not decided yet")
end)

ns:Register("test", "filled crates: auto turn-in presses through what takes a filled crate your quest wants, nothing else", function(t)
    local FC, AT = ns.filledCrates, ns.autoTurnIn
    local mine = function(id) return id == EXPERT or id == JOURNEY end
    t:ok(FC.MayPress({ { id = EXPERT, n = 1 } }, mine, 2), "one filled crate, two wanted: yes")
    t:ok(not FC.MayPress({ { id = EXPERT, n = 1 } }, mine, 0), "the quest has enough: yours to press")
    t:ok(not FC.MayPress({ { id = EXPERT, n = 1 }, { id = 9, n = 5 } }, mine, 2), "something else goes with it: yours")
    t:ok(not FC.MayPress({ { id = 9, n = 1 } }, mine, 2) and not FC.MayPress({}, mine, 2), "something else, or nothing the game names: yours")
    -- Which of nine hand-ins of the same name takes the crate you have.
    local opened
    local list = { { id = 91899, title = "A Sealed Crate", repeatable = true, open = function() opened = 1 end },
        { id = 91901, title = "A Sealed Crate", repeatable = true, open = function() opened = 2 end } }
    local words = { [91899] = { "0/1 Sealed Apprentice Crate" }, [91901] = { "1/1 Sealed Expert Crate" } }
    local ready = { { id = EXPERT, name = "Sealed Expert Crate", count = 1, counted = true } }
    t:eq(FC.FromList(list, ready, {}, function(id) return words[id] end), 2, "the game's own words for it say which")
    t:eq(FC.FromList(list, ready, { [EXPERT] = { q = 91899 } }, function() end), 1, "or an earlier hand-in of yours")
    t:eq(FC.FromList(list, ready, {}, function() end), nil, "neither: left for you to pick, never tried")
    -- The whole of it, two to give and two wanted: opened twice, then no more.
    local page, given, asked, atPage = FC.page, 0, FC.asked, AT.page
    FC.asked = {}
    local ok, err = pcall(function()
        local left = 2
        with(FC, "Wants", function() return { { q = 100361, title = "You're Hired!", family = FAMILY, left = left } } end, function()
        with(FC, "Ready", function() return 2, ready end, function()
        with(FC, "QuestWords", function(id) return words[id] end, function()
        with(ns.perf, "Later", function() end, function()
            for _ = 1, 4 do
                opened = nil
                if AT._openCrate("gossip", list) then
                    t:eq(opened, 2, "the right one is opened")
                    t:ok(FC.Page(91901, { { id = EXPERT, name = "Sealed Expert Crate", n = 1 } }), "its page: pressed")
                    t:ok(FC.Page(91901), "its reward page: taken")
                    t:ok(not FC.Page(91899), "not another quest's")
                    FC.Given(91901)
                    given = given + 1
                end
                if given == 1 then left = 1 end   -- (the log moves after the first, and is late after the second)
            end
        end) end) end) end)
    end)
    FC.page, FC.asked, AT.page = page, asked, atPage
    t:ok(ok, tostring(err))
    t:eq(given, 2, "two handed in, though the log was late after the second")
end)

ns:Register("test", "filled crates: the diagnostics name each that may be one, counted or not, and why", function(t)
    local FC = ns.filledCrates
    local saved, lines = ns.db.crates, nil
    ns.db.crates = { handIn = {}, notFor = {}, sealedOf = {}, info = info(), fills = { { t = 1798000000, crate = "Waylaid Crate: Expert Textiles" } } }
    local ok, err = pcall(function()
        with(FC, "InBags", function() return judged({ expert(), { id = 5, name = "Lost Shipping Crate", bound = true, count = 1 } }, facts()) end, function()
        with(FC, "Wants", function() return {} end, function() lines = table.concat(FC.Lines(), "\n") end) end)
    end)
    ns.db.crates = saved
    t:ok(ok, tostring(err))
    lines = lines or ""
    t:ok(lines:find("Sealed Expert Crate [" .. EXPERT .. "] x1: counted, inferred", 1, true) ~= nil, "counted, and why: " .. lines)
    t:ok(lines:find("Lost Shipping Crate [5] x1: not counted, its name", 1, true) ~= nil, "not counted, and why")
    t:ok(lines:find("nothing like a filled crate came", 1, true) ~= nil, "a crate that went and made nothing Flow knew")
end)
