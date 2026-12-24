-- Self-tests for bags that stay clean (26.52.11, Items/BagSweep.lua and the rules it leans on). Same harness as
-- Modules/Tests.lua. Pure: bags, quests and steps are tables of the test's own; no game function is stood in for;
-- the one setting a click test flips is put back.
--
-- The case: a level 36 druid's bags and bank after a sweep ("we should probably only keep like the latest set ...
-- 1 stack of silk bandages in my bank and 1 stack in my bags ... just keep the most powerful stack [of food]").

local _, ns = ...

local function orderOf(key)
    local r = ns:Get("disposition", key)
    return r and r.order
end
-- A "sale" that says what it was asked: the auction house or a vendor is Disposition's to decide.
local function sale(what) return { action = "sell", reason = what, sold = true } end

ns:Register("test", "bag sweep: potions: the best of each kind is kept, a stack; weaker ones of that kind go", function(t)
    local BS = ns.bagSweep
    local heal, p1 = BS.Effect("Restores 455 to 585 health.")
    local heal2 = BS.Effect("Restores 140 to 180 health.")
    local mana = BS.Effect("Restores 280 to 360 mana.")
    t:eq(heal, "restores # to # health.", "what it does, its numbers taken out")
    t:eq(p1, 455, "and how much: the first number")
    t:eq(heal, heal2, "Healing Potion and Greater Healing Potion are one kind")
    t:ok(heal ~= mana, "a mana potion is another kind")
    t:eq(BS.Effect(nil), nil, "no Use: line: not judged")
    local greater = { id = 1710, name = "Greater Healing Potion", kind = "potion", power = 455, level = 21, count = 4, stack = 5 }
    local plain = { id = 929, name = "Healing Potion", kind = "potion", power = 140, level = 12, count = 2, stack = 5 }
    local major = { id = 13446, name = "Major Healing Potion", kind = "potion", power = 1050, level = 45, count = 1, stack = 5 }
    local list = { greater, plain, major }
    local best = BS.Best(list, 36)
    t:eq(best and best.id, 1710, "the best you can use at 36 (a Major Healing Potion asks level 45)")
    t:eq(BS.Place(greater, best), "best", "kept")
    t:eq(BS.Place(plain, best), "lower", "the weaker one goes")
    t:eq(BS.Place(major, best), nil, "a better one you can't use yet: left to the other rules (kept)")
    t:eq(BS.Place(plain, { id = 1710, power = 455, count = 2 }), nil, "too few of the best (2): the weaker ones stay")
    local v = BS.KeepVerdict(greater)
    t:eq(v.action, "keep", "the best: keep")
    t:eq(v.keepCount, 5, "a stack (5)")
    t:ok(v.bankOver and v.keepWords:find("best potion", 1, true), "the bank's copies over it come out, said as such")
    local w = BS.Goes({ sellPrice = 75 }, BS.LowerText(plain, greater), sale)
    t:ok(w.sold and w.reason:find("Greater Healing Potion (4)", 1, true), "goes, naming the better one: " .. tostring(w.reason))
    t:eq(BS.Goes({ sellPrice = 75, bound = true }, "x", sale).action, "sell", "soulbound: to a vendor")
    local d = BS.Goes({ sellPrice = 0 }, "x", sale)
    t:ok(d.action == "keep" and d.destroy and d.reason:find("drop it", 1, true), "worth nothing: marked to drop, Flow drops nothing")
end)

ns:Register("test", "bag sweep: bandages: the best you can use, a stack with you and a stack in the bank; wool goes", function(t)
    local BS, D = ns.bagSweep, ns.disposition
    t:eq(BS.SkillNeed({ { left = "Requires First Aid (150)" } }, "First Aid"), 150, "the skill a bandage asks")
    local a = BS.Effect("Heals 400 damage over 8 sec.")
    t:eq(a, BS.Effect("Heals 161 damage over 6 sec."), "Silk and Wool bandages are one kind")
    local silk = { id = 6450, name = "Silk Bandage", kind = "bandage", power = 400, need = 100, count = 86, stack = 20 }
    local wool = { id = 3530, name = "Wool Bandage", kind = "bandage", power = 161, need = 50, count = 20, stack = 20 }
    local heavyWool = { id = 3531, name = "Heavy Wool Bandage", kind = "bandage", power = 301, need = 75, count = 14, stack = 20 }
    local heavySilk = { id = 6451, name = "Heavy Silk Bandage", kind = "bandage", power = 640, need = 125, count = 3, stack = 20 }
    local best = BS.Best({ silk, wool, heavyWool, heavySilk }, 36, 120)
    t:eq(best and best.id, 6450, "at First Aid 120 Heavy Silk (125) can't be used: Silk is the best")
    t:eq(BS.Place(heavyWool, best), "lower", "Heavy Wool goes")
    t:eq(BS.Place(wool, best), "lower", "Wool goes")
    t:eq(BS.Best({ silk, heavySilk }, 36, nil).id, 6451, "First Aid not known: taken as able")
    local v = BS.KeepVerdict(silk)
    t:eq(v.keepCount, 20, "a stack in the bank")
    t:eq(v.bagKeep, 20, "and a stack with you")
    -- What Disposition makes of it: 20 counted with the bank, 20 more in your bags; "a bandage: ..." keeps no amount.
    v.whys = { { rule = "bestTier", action = "keep", keepCount = v.keepCount, bagKeep = v.bagKeep, keepWords = v.keepWords },
               { rule = "consumablePurpose", action = "keep", reason = "a bandage: First Aid heals with it" } }
    local keep, inBags, words = D.KeepTotal(v)
    t:eq(keep, 20, "20 counted with the bank")
    t:eq(inBags, 20, "20 in your bags")
    t:ok(words and words:find("best bandage", 1, true), "the words for the copies over it: " .. tostring(words))
    -- And Flow Banker takes the bank's copies over the stack out to sell.
    local B = ns.banker
    local rows = B.TakeOutRows({ [999970] = 62 }, function()
        return { action = "keep", rule = "bestTier", bankOver = true, keepCount = 20, keepWords = v.keepWords, reason = v.reason,
            reasons = { v.reason, "a bandage: First Aid heals with it" }, whys = v.whys, item = { name = "Flow Test Bandage", classID = 0 } }
    end)
    t:eq(#rows, 1, "one row to take out")
    t:eq(rows[1] and rows[1].count, 42, "62 in the bank, 20 stay: 42 come out")
    t:eq(rows[1] and rows[1].action, "sell", "to sell")
end)

ns:Register("test", "bag sweep: food and drink: the best of each is kept, the rest goes", function(t)
    local BS = ns.bagSweep
    t:eq(BS.KindOf(5, "drink"), "drink", "a drink")
    t:eq(BS.KindOf(5, nil), "food", "food when the game doesn't say")
    t:eq(BS.KindOf(8, nil), nil, "Consumable: Other isn't judged (Trogg Brew)")
    local brie = { id = 1707, name = "Stormwind Brie", kind = "food", power = 874, level = 25, count = 10, stack = 20 }
    local shank = { id = 3771, name = "Wild Hog Shank", kind = "food", power = 874, level = 25, count = 7, stack = 20 }
    local mold = { id = 4607, name = "Delicious Cave Mold", kind = "food", power = 294, level = 15, count = 5, stack = 20 }
    local deviate = { id = 6522, name = "Deviate Fish", kind = "food", power = nil, level = 0, count = 11, stack = 20 }
    local best = BS.Best({ brie, shank, mold, deviate }, 36)
    t:eq(best and best.id, 1707, "two heal as much: the larger stack, Stormwind Brie")
    t:eq(BS.Place(shank, best), "lower", "Wild Hog Shank goes")
    t:eq(BS.Place(mold, best), "lower", "Delicious Cave Mold goes")
    t:eq(BS.Place(deviate, best), "lower", "Deviate Fish (what it heals not read) goes")
    local v = BS.KeepVerdict(brie)
    t:ok(v.keepCount == 20 and v.reason:find("restores 874 health", 1, true), "the best food: a stack, and what it heals")
    local nectar = { id = 1708, name = "Sweet Nectar", kind = "drink", power = 1344, level = 25, count = 4, stack = 20 }
    t:eq(BS.Place(nectar, BS.Best({ nectar }, 36)), "best", "the best drink is kept, alone in its group")
    t:ok(BS.LowerText(shank, brie):find("Stormwind Brie (restores 874)", 1, true), "the reason names the better food")
    -- The order: the Well Fed dish (routeKeep), your choice, a quest's and Flow Trader's resale come first; the
    -- outgrown and weak food rules after.
    t:ok(orderOf("routeKeep") < orderOf("bestTier") and orderOf("boughtToResell") < orderOf("bestTier")
        and orderOf("questNeeds") < orderOf("bestTier"), "the route's food pick, quests and resale first")
    t:ok(orderOf("bestTier") < orderOf("outgrownConsumable") and orderOf("bestTier") < orderOf("weakConsumable")
        and orderOf("bestTier") < orderOf("consumablePurpose"), "before the other food rules")
end)

ns:Register("test", "bag sweep: your own keep or sell choice wins over every sweep rule", function(t)
    local D = ns.disposition
    for _, key in ipairs({ "bestTier", "questStarter", "unusedReagent", "leftover" }) do
        t:ok(orderOf("yourChoice") < orderOf(key), "your choice before " .. key)
    end
    t:eq(D.ChoiceVerdict("keep", 75, 1).action, "keep", "a keep of yours keeps a Healing Potion the sweep would sell")
    t:eq(D.ChoiceVerdict("sell", 0, 1), nil, "a sell of yours on what no vendor buys: the rules decide")
    t:eq(D.ChoiceVerdict("sell", 50, 1).action, "sell", "a sell of yours sells a Stormwind Brie the sweep keeps")
end)

ns:Register("test", "bag sweep: a thing that begins a quest keeps one copy, none once its quest can't be yours", function(t)
    local BS = ns.bagSweep
    t:ok(BS.StartsQuest({ { left = "Artisan" }, { left = "This Item Begins a Quest" } }), "its tooltip says so")
    t:ok(not BS.StartsQuest({ { left = "Use: Melt the key" } }), "not a quest starter")
    local writ = { id = 264142, sellPrice = 1 }
    local v = BS.StarterVerdict(writ, {}, sale)
    t:ok(v.action == "keep" and v.keepCount == 1 and v.bankOver, "one copy kept, the rest (bags and bank) go")
    local e = BS.StarterVerdict(writ, { prof = "Engineering" }, sale)
    t:ok(e.sold and e.reason:find("Engineering, which you don't have", 1, true), "a profession you don't have: all of it goes")
    t:ok(BS.StarterVerdict(writ, { done = true }, sale).sold, "its quest done: goes")
    t:ok(orderOf("waylaidCrate") < orderOf("questStarter") and orderOf("questStarter") < orderOf("unsellable"),
        "after the crates' rule, before \"vendors won't buy it\"")
end)

ns:Register("test", "bag sweep: reagents nobody of yours uses go; Flow Auctions gives up after 10 unsold", function(t)
    local BS, P = ns.bagSweep, ns.posting
    t:ok(BS.IsReagent(15, 1), "Miscellaneous: Reagent (Fish Oil)")
    t:ok(BS.IsReagent(5, 0), "the Reagent class")
    t:ok(not BS.IsReagent(15, 0), "Miscellaneous: Junk isn't")
    t:ok(orderOf("professionMaterial") < orderOf("unusedReagent") and orderOf("ownClassReagent") < orderOf("unusedReagent")
        and orderOf("unusedReagent") < orderOf("notGear"), "after your professions and your class's reagents, before \"not gear\"")
    -- Posting: an item back unsold 10 times with a 0c deposit is given up (it never "ate the gain").
    local rec = {}
    for _ = 1, P.MAX_UNSOLD - 1 do rec = P.Note(P.Note(rec, "posted", 0, nil, 1), "expired") end
    t:ok(not rec.gaveUp, "nine times: still tried")
    rec = P.Note(P.Note(rec, "posted", 0, nil, 1), "expired")
    t:ok(rec.gaveUp == true, "ten times, deposits 0c: given up")
    t:ok(P.GivesUp({ expired = 35 }), "an old record of 35 unsold is given up at once")
    t:ok(not P.GivesUp({ expired = 2 }), "two: not yet")
    rec = P.Note(rec, "sold", nil, nil, 5)
    t:ok(not P.GivesUp(rec), "a sale starts it again")
end)

ns:Register("test", "bag sweep: quest items whose quest isn't in your log or on your route go; nothing known goes by its worth", function(t)
    local L = ns.leftovers
    local opts = { letGo = true, coin = ns.Money }
    local what, why = L.Advice({ { name = "The Essence of Aku'Mai", level = 22, done = false, onRoute = false } }, 0, 36, opts)
    t:eq(what, "destroy", "a quest off your route, no vendor price: marked to drop")
    t:ok(why:find("isn't in your log or on your route", 1, true), "in words: " .. tostring(why))
    what = L.Advice({ { name = "The Essence of Aku'Mai", level = 22, done = false, onRoute = true } }, 0, 36, opts)
    t:eq(what, "keep", "on your route: kept")
    what = L.Advice({ { name = "The Essence of Aku'Mai", level = 22, done = false, onRoute = false } }, 0, 36)
    t:eq(what, "keep", "the setting off (no opts): kept, as before")
    what = L.Advice({ { name = "X", level = 22, done = false } }, 0, 36, opts)
    t:eq(what, "keep", "Flow can't tell the route (onRoute nil): kept")
    what = L.Advice({}, 40, 36, opts)
    t:eq(what, "sell", "no quest known, a vendor pays: sold")
    what = L.Advice({}, 0, 36, { letGo = true, ah = 600, coin = ns.Money })
    t:eq(what, "ah", "no quest known, the auction house pays: posted")
    what = L.Advice({}, 0, 36, { letGo = true, ah = 23, coin = ns.Money })
    t:eq(what, "destroy", "no quest known, 23c at the auction house: marked to drop")
    t:eq(L.Advice({}, 40), "keep", "no opts: no quest known is still kept (the setting off)")
    -- On the route: by the keys of the steps Flow knows.
    local keys = { ["pickup:1092"] = true, ["5763"] = true }
    t:eq(L.OnRoute(1092, keys), true, "its pickup is a step")
    t:eq(L.OnRoute(5763, keys), true, "one of its objectives is a step")
    t:eq(L.OnRoute(1000, keys), false, "no step of it")
    t:eq(L.OnRoute(1000, nil), nil, "no route yet: can't tell")
end)

ns:Register("test", "bag sweep: a blue Flow can't tell is soulbound is never vendored unseen", function(t)
    local D = ns.disposition
    t:ok(D.MayTrade(nil), "not known: may still trade (a blue mailed by another player)")
    t:ok(D.MayTrade(false), "not soulbound: trades")
    t:ok(not D.MayTrade(true), "soulbound: doesn't")
end)

ns:Register("test", "bag sweep: what a crate step collects is kept for the route", function(t)
    local CS = ns.crateSteps
    local crate = { id = 248686, name = "Waylaid Crate: Journeyman Herbs", kind = "bundles",
        bundles = { { n = 10, name = "Wild Steelbloom" }, { n = 10, name = "Kingsblood" } } }
    local function stock(name) if name == "Wild Steelbloom" then return 4, 0, 3355 end return 0, 0, 3356 end
    local steps = CS.CrateSteps(crate, stock, "You're Hired!")
    local mats = steps[1]
    t:ok(mats and mats.key == "crate:mats:248686", "a step to get the herbs")
    t:ok(mats and mats.keeps and mats.keeps.id == 3355 and mats.keeps.count == 10, "it keeps the 10 Wild Steelbloom it collects")
    t:ok(mats and mats.keeps.reason:find("You're Hired!", 1, true), "and says for what")
    t:ok(steps[2] and steps[2].keeps and steps[2].keeps.id == 3355, "the fill step keeps them too")
    t:eq(CS.Keeps(nil, { n = 10 }, "x", "y"), nil, "no item ID: nothing to keep")
end)

ns:Register("test", "bag sweep: library books are a step to the librarian; the ticks work and are put back", function(t)
    local BS = ns.bagSweep
    local g = BS.BookStep(7, "Owen Thadd", "in the Magic Quarter of Undercity", { { map = 1458, x = 0.8, y = 0.2 } })
    t:ok(g and g.text == "Turn in 7 library books to Owen Thadd" and g.points and not g.blockedBy, "a step with his spot")
    local b = BS.BookStep(1, "Owen Thadd", "in the Magic Quarter of Undercity", {})
    t:ok(b and b.blockedBy and b.blockedBy:find("talk to him once", 1, true), "his spot not known: listed with the reason")
    t:eq(BS.BookStep(0, "Owen Thadd"), nil, "no books: no step")
    -- Click test: each tick's get and set, put back after.
    local was = {}
    for k in pairs(BS.DEFAULTS) do was[k] = ns.db.sell.sweep and ns.db.sell.sweep[k] end
    local ok, err = pcall(function()
        for k, def in pairs(BS.DEFAULTS) do
            t:eq(BS.On(k), (was[k] == nil and def) or was[k] == true, k .. ": as saved, else its default")
            BS.Set(k, false)
            t:eq(BS.On(k), false, k .. ": off")
            BS.Set(k, true)
            t:eq(BS.On(k), true, k .. ": on")
        end
    end)
    for k in pairs(BS.DEFAULTS) do ns.db.sell.sweep[k] = was[k] end
    ns.disposition:Invalidate()
    t:ok(ok, "the ticks run: " .. tostring(err))
    local found = 0
    for _, def in ipairs(ns.settings.extraChecks or {}) do
        if type(def) == "table" and type(def.label) == "string" and (def.label:find("^Keep only your best") or def.label:find("^Let go of quest items")
            or def.label:find("^Library books")) then
            found = found + 1
            t:ok(pcall(def.get), def.label .. ": its get runs")
        end
    end
    t:eq(found, 5, "five ticks in Flow Settings")
end)

-- 26.52.15: what a vendor won't take; quest-data scans asked for while one runs.

ns:Register("test", "bag sweep: an item asked for while the quest data is looked through waits for a whole look of its own", function(t)
    local L = ns.leftovers
    local scan, queue = { [1] = {} }, {}
    t:eq(L.ScanJoin(1, scan, nil, queue), "done", "looked through already")
    t:eq(L.ScanJoin(2, scan, nil, queue), "start", "nothing running: a look starts")
    local running = { want = { [3] = {} } }
    t:eq(L.ScanJoin(3, scan, running, queue), "done", "in the look under way from its start")
    t:eq(L.ScanJoin(4, scan, running, queue), "queued", "a look part way round: it waits")
    t:ok(queue[4] and not running.want[4], "queued, not joined part way (it would miss the quests already passed)")
    local R = ns.repeatables
    t:ok(R.UseKey(5075, { { id = 5046 } }, 25) ~= R.UseKey(5075, { { id = 5046 }, { id = 5047 } }, 25),
        "what hand-ins take is kept apart for each set of quests: a look with fewer doesn't answer for more")
    t:eq(R.UseKey(5075, { { id = 2 }, { id = 1 } }, 25), R.UseKey(5075, { { id = 1 }, { id = 2 } }, 25), "the order doesn't matter")
end)

ns:Register("test", "bag sweep: what a vendor won't take is never offered to one: the auction house, or marked to drop", function(t)
    local D, V, B = ns.disposition, ns.vendor, ns.banker
    local sell = { action = "sell", reason = "more than the one copy its quest takes", rule = "questStarter" }
    t:eq(D.RefusedVerdict(sell, false, true), sell, "not refused: as it was")
    t:eq(D.RefusedVerdict({ action = "ah", reason = "x" }, true, false).action, "ah", "only a sale to a vendor changes")
    local ah = D.RefusedVerdict(sell, true, true)
    t:ok(ah.action == "ah" and ah.reason:find("a vendor won't take it", 1, true), "it can be posted: the auction house, said why")
    local drop = D.RefusedVerdict(sell, true, false)
    t:ok(drop.action == "keep" and drop.destroy and drop.reason:find("drop it when you need the room", 1, true), "it can't: marked to drop")
    t:eq(sell.action, "sell", "the rules' own verdict isn't changed")
    -- The record: twice in your bags at a vendor (V.GaveUp), then never offered again; a sale clears it.
    local ID = 999960
    ns.db.sell = ns.db.sell or {}
    local hadList = ns.db.sell.refused
    ns.db.sell.refused = hadList or {}
    local was = ns.db.sell.refused[ID]
    local ok, err = pcall(function()
        ns.db.sell.refused[ID] = nil
        V.GaveUp({ id = ID, link = "|cffffffff|Hitem:" .. ID .. "::::|h[Flow Test Writ]|h|r" })
        t:eq(D.Refused(ID), nil, "once: may have been the game being slow, tried again")
        V.GaveUp({ id = ID, link = "|cffffffff|Hitem:" .. ID .. "::::|h[Flow Test Writ]|h|r" })
        local r = D.Refused(ID)
        t:ok(r and r.n == 2 and r.name == "Flow Test Writ", "twice: refused, by name")
        t:eq(D.InsteadOfVendor({ id = ID, bound = true }), "drop", "soulbound: marked to drop")
        t:eq(D.InsteadOfVendor({ id = ID }), "drop", "no auction price: marked to drop")
        t:eq(D.InsteadOfVendor({ id = ID + 1 }), nil, "another item: not refused")
        -- Flow Banker doesn't take the bank's spare copies out for a vendor.
        local rows = B.TakeOutRows({ [ID] = 4 }, function()
            return { action = "keep", rule = "questStarter", bankOver = true, keepCount = 1, reason = "it begins a quest",
                keepWords = "more than the one copy its quest takes", reasons = { "it begins a quest" },
                whys = { { rule = "questStarter", action = "keep", keepCount = 1 } }, item = { id = ID, name = "Flow Test Writ", classID = 0 } }
        end)
        t:eq(#rows, 0, "no row to take out: nobody buys it")
        D.ClearRefused(ID)
        t:eq(D.Refused(ID), nil, "it sold after all: cleared")
    end)
    ns.db.sell.refused[ID] = was
    if hadList == nil and next(ns.db.sell.refused) == nil then ns.db.sell.refused = nil end
    D:Invalidate()
    t:ok(ok, "ran: " .. tostring(err))
    -- The bank step counts only what someone buys.
    local bought = B.Bought({ { action = "sell" }, { action = "destroy" }, { action = "ah" } })
    t:eq(#bought, 2, "what's only marked to drop doesn't send you to the bank")
end)
