-- Self-tests for a Waylaid Crate's worth (26.51.10, Items/CrateValue.lua) and the kept things worth selling
-- (Items/KeptWorth.lua). Same harness as Modules/Tests.lua; everything they stand in for is Flow's own, and put back.
--
-- "We have these waylaid crates that keep coming in ... Should we be turning those in?" Sell a crate empty,
-- unless a quest wants it or you'd spend its Merchant's Favor: then the cheapest crates first, in numbers.

local _, ns = ...

local with = ns.tests.With

local function m(c) return tostring(math.floor(c + 0.5)) .. "c" end

local JOURNEY, FLOWER, EARTHLY = 987655001, 987655002, 987655003

-- The player's two crates, as the 20 Dec snapshot priced them.
local function journey(over)
    local e = { id = JOURNEY, name = "Waylaid Crate: Journeyman Herbs", count = 1, family = "Waylaid Crate",
        sale = 3419, fill = { bundle = { n = 10, name = "Bruiseweed" }, cost = 280, each = 28 } }
    for k, v in pairs(over or {}) do e[k] = v end
    return e
end
local function flower(over)
    local e = { id = FLOWER, name = "Waylaid Crate: Flowering Expert Herbs", count = 1, family = "Waylaid Crate",
        sale = 0, fill = { bundle = { n = 20, name = "Purple Lotus" }, cost = 6660, each = 333 } }
    for k, v in pairs(over or {}) do e[k] = v end
    return e
end

ns:Register("test", "crate value: a crate's tier and kind from its name", function(t)
    local CV = ns.crateValue
    local tier, kind = CV.Tier("Waylaid Crate: Earthly Expert Herbs")
    t:eq(tier, "Expert", "the tier")
    t:eq(kind, "Herbs", "the kind")
    t:eq((CV.Tier("Waylaid Crate: Journeyman Herbs")), "Journeyman", "a two-word name")
    t:eq((CV.Tier(nil)), nil, "no name: nothing")
end)

ns:Register("test", "crate value: the cheapest bundle by what its materials fetch", function(t)
    local CV = ns.crateValue
    local values = { Kingsblood = 50, Peacebloom = 10, Liferoot = nil }
    local f = CV.FillCost({ { n = 10, name = "Kingsblood" }, { n = 20, name = "Peacebloom" }, { n = 10, name = "Liferoot" } },
        function(name) return values[name] end)
    t:eq(f and f.bundle.name, "Peacebloom", "20 Peacebloom (200c) beats 10 Kingsblood (500c); Liferoot has no price")
    t:eq(f and f.cost, 200, "its cost")
    t:eq(CV.FillCost({ { n = 10, name = "Liferoot" } }, function() return nil end), nil, "nothing priced: nil")
end)

ns:Register("test", "crate value: what a hand-in pays, learned or like one handed in", function(t)
    local CV = ns.crateValue
    local learned = {
        pay = { [111] = { favor = 10, money = 500 }, [222] = { favor = 15, money = 0 } },
        sealedOf = { [JOURNEY] = 111, [EARTHLY] = 222 },
        info = { [JOURNEY] = { name = "Waylaid Crate: Journeyman Herbs", quality = 2 },
                 [EARTHLY] = { name = "Waylaid Crate: Earthly Expert Herbs", quality = 3 } },
    }
    local own = CV.PayOf(JOURNEY, "Waylaid Crate: Journeyman Herbs", 2, learned)
    t:ok(own and own.favor == 10 and own.money == 500 and own.how == "learned", "its own Sealed crate's pay")
    local like = CV.PayOf(FLOWER, "Waylaid Crate: Flowering Expert Herbs", 3, learned)
    t:ok(like and like.favor == 15 and like.how == "like" and like.like == "Waylaid Crate: Earthly Expert Herbs",
        "another Expert Herbs crate of its quality paid 15")
    t:eq(CV.PayOf(FLOWER, "Waylaid Crate: Flowering Expert Herbs", 2, learned), nil, "another quality: not guessed")
    t:eq(CV.PayOf(FLOWER, "Waylaid Crate: Flowering Expert Herbs", 3, {}), nil, "nothing learned: unknown")
end)

ns:Register("test", "crate value: with nothing wanted, a crate that fetches something is sold empty", function(t)
    local CV = ns.crateValue
    local plan = CV.Plan({ journey(), flower() }, { need = {}, want = 0 })
    t:eq(plan[JOURNEY].act, "sell", "Journeyman Herbs (34s empty): sell")
    t:eq(plan[FLOWER].act, "keep", "Flowering Expert (worth nothing empty): kept")
    t:eq(plan[JOURNEY].cost, 3419 + 280, "filling it costs the sale given up plus the herbs")
    local unpriced = journey()
    unpriced.sale = nil   -- (journey{ sale = nil } changes nothing: pairs skips a nil)
    local none = CV.Plan({ unpriced }, {})
    t:eq(none[JOURNEY].act, "lookup", "no price known: looked up first")
end)

ns:Register("test", "crate value: a quest takes the cheapest crates to fill, only as many as it wants", function(t)
    local CV = ns.crateValue
    local plan = CV.Plan({ journey(), flower() }, { need = { ["waylaid crate"] = { n = 1, title = "You're Hired!" } } })
    t:eq(plan[JOURNEY].act, "quest", "Journeyman (3.7s all told) goes to the quest")
    t:eq(plan[JOURNEY].title, "You're Hired!", "named for it")
    t:eq(plan[FLOWER].act, "keep", "Flowering Expert (66.6s of Purple Lotus) isn't needed: kept, not filled")
    local two = CV.Plan({ journey(), flower() }, { need = { ["waylaid crate"] = { n = 2, title = "You're Hired!" } } })
    t:ok(two[JOURNEY].act == "quest" and two[FLOWER].act == "quest", "it wants 2: both")
end)

ns:Register("test", "crate value: Favor goes to the cheapest Favor first, until what you want is covered", function(t)
    local CV = ns.crateValue
    local a = journey({ pay = { favor = 10, money = 0 } })                          -- 3699c / 10 = 370c a Favor
    local b = flower({ pay = { favor = 15, money = 0 } })                           -- 6660c / 15 = 444c a Favor
    local plan = CV.Plan({ a, b }, { need = {}, want = 10 })
    t:eq(plan[JOURNEY].act, "favor", "the cheaper Favor is filled")
    t:near(plan[JOURNEY].per, 369.9, 0.1, "its price a Favor")
    t:eq(plan[FLOWER].act, "keep", "10 wanted is covered: the other isn't filled")
    t:eq(plan[FLOWER].rank, 2, "ranked second")
    local more = CV.Plan({ a, b }, { need = {}, want = 20 })
    t:eq(more[FLOWER].act, "favor", "20 wanted: both")
    local spare = CV.Plan({ a, b }, { want = 0, spare = true })
    t:ok(spare[JOURNEY].act == "spare" and spare[FLOWER].act == "spare", "the collector setting: the old way for all")
end)

ns:Register("test", "crate value: the reason says it in numbers", function(t)
    local CV = ns.crateValue
    local plan = CV.Plan({ journey(), flower() }, { want = 0 })
    local sell = CV.Reason(plan[JOURNEY], { listed = 3599, wantWhy = "nothing for your professions you don't already know" }, m)
    t:ok(sell:find("3419c empty", 1, true) and sell:find("3599c listed", 1, true), "sale and listing: " .. sell)
    t:ok(sell:find("10 Bruiseweed (280c)", 1, true), "what filling it takes")
    t:ok(sell:find("isn't known yet", 1, true), "an unknown hand-in is said so")
    local keep = CV.Reason(plan[FLOWER], { listed = 1 }, m)
    t:ok(keep:find("Worth nothing empty", 1, true) and keep:find("20 Purple Lotus (6660c)", 1, true), "kept: " .. keep)
    local fav = CV.Plan({ journey({ pay = { favor = 10, money = 500 } }) }, { want = 30 })
    local r = CV.Reason(fav[JOURNEY], { want = 30, wantWhy = "Recipe: Smoothie 30" }, m)
    t:ok(r:find("30 more", 1, true) and r:find("10 Merchant's Favor and 500c", 1, true) and r:find("a Favor", 1, true), "Favor: " .. r)
    local q = CV.Plan({ flower() }, { need = { ["waylaid crate"] = { n = 1, title = "You're Hired!" } } })
    local qr = CV.Reason(q[FLOWER], {}, m)
    t:ok(qr:find("Fill it for You're Hired!", 1, true) and qr:find("fetches nothing empty", 1, true), "quest: " .. qr)
end)

ns:Register("test", "crate value: a recipe's needs read from its tooltip", function(t)
    local CV = ns.crateValue
    local prof, skill, standing = CV.Requires({ { left = "Recipe: Fruit Smoothie" }, { left = "Requires Cooking (180)" },
        { left = "Requires Friendly with Durotar Supply and Logistics" } })
    t:eq(prof, "Cooking", "the profession")
    t:eq(skill, 180, "the skill")
    t:eq(standing, "Friendly with Durotar Supply and Logistics", "the standing")
    t:eq((CV.Requires({ "Requires First Aid (150)" })), "First Aid", "plain strings, a two-word profession")
    t:eq((CV.Requires({ { left = "Requires Level 30" } })), nil, "a level isn't a profession")
end)

ns:Register("test", "crate value: the Favor wanted, from your professions, the next tier and what you hold", function(t)
    local CV = ns.crateValue
    local shop = {
        [1] = { name = "Recipe: A", cost = 30, prof = "Cooking", skill = 150 },
        [2] = { name = "Recipe: B", cost = 60, prof = "Cooking", skill = 300 },     -- past 225 + 75: not yet
        [3] = { name = "Pattern: C", cost = 40, prof = "Tailoring", skill = 50 },   -- not your profession
        [4] = { name = "Recipe: D", cost = 30, prof = "Cooking", skill = 100 },     -- known
        [5] = { name = "Recipe: E", cost = 60, prof = "Cooking", skill = 225 },
    }
    local rec = CV.WantedRecipes(shop, function(p) if p == "Cooking" then return 140, 225 end end,
        function(id) return id == 4 end)
    t:eq(#rec.list, 2, "A and E: your profession, within the next tier, not known")
    t:eq(rec.total, 90, "their Favor")
    t:eq(rec.list[1].name, "Recipe: A", "lowest skill first")
    local want, why = CV.Want(rec, 25, true)
    t:eq(want, 65, "less the 25 you hold")
    t:ok(why:find("Recipe: A 30", 1, true) and why:find("25 you hold", 1, true), "why: " .. why)
    t:eq((CV.Want(rec, 100, true)), 0, "you hold enough: none")
    local w0, why0 = CV.Want(rec, 0, false)
    t:ok(w0 == 0 and why0:find("vendor", 1, true) ~= nil, "no vendor's list seen: none wanted, and said why")
    local wn, whyn = CV.Want(rec, nil, true)
    t:ok(wn == 90 and whyn:find("isn't read", 1, true) ~= nil, "Favor held not read: counted as none, and said")
    t:eq((CV.Want({ list = {}, total = 0 }, 0, true)), 0, "nothing for you: zero, every crate is for sale")
end)

ns:Register("test", "crate value: what filling a crate made, from the bags before and after", function(t)
    local FC = ns.filledCrates
    local names = { [JOURNEY] = "Waylaid Crate: Journeyman Herbs", [FLOWER] = "Waylaid Crate: Flowering Expert Herbs", [5] = "Bruiseweed",
        [777] = "Sealed Journeyman Crate", [778] = "Shipping Label", [779] = "Sealed Expert Crate", [780] = "Linen Cloth", [781] = "Packed Goods" }
    local tiers = { journeyman = true, expert = true }
    -- looks: { { seconds, bags } }, one after the other. -> what the last one taught
    local function fill(looks)
        local st, a, b, c = {}, nil, nil, nil
        for i = 2, #looks do
            a, b, c = FC.Fill(st, looks[i - 1][2], looks[i][2], { [JOURNEY] = true, [FLOWER] = true }, looks[i][1],
                function(id) return names[id] or "" end, tiers, function(id) return id == 781 end)
            if a then break end
        end
        return a, b, c
    end
    local sealed, crate = fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, { [777] = 1 } } })
    t:ok(sealed == 777 and crate == JOURNEY, "in one bag event: the filled crate, from that one")
    local s2, c2, after = fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, {} }, { 1.4, { [777] = 1 } } })
    t:ok(s2 == 777 and c2 == JOURNEY, "the crate gone in one event, the filled one there in the next: learned (it wasn't)")
    t:near(after, 0.4, 0.001, "and how long after")
    t:eq((fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, { [JOURNEY] = 1, [777] = 1 } }, { 1.2, { [777] = 1 } } })), 777, "the other way round too")
    t:eq((fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, { [777] = 1, [778] = 1 } } })), 777, "a Shipping Label with it, as at your first: the crate of the two")
    t:eq((fill({ { 0, { [JOURNEY] = 1 } }, { 1, {} }, { 2, { [779] = 1 } } })), nil, "a filled one of another tier: not from this crate")
    t:eq((fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, { [780] = 1 } } })), nil, "loot in the same moment: nothing learned from it")
    t:eq((fill({ { 0, { [JOURNEY] = 1, [5] = 10 } }, { 1, { [781] = 1 } } })), 781, "called something else: the one new thing, soulbound and worth nothing")
    t:eq((fill({ { 0, { [JOURNEY] = 1 } }, { 1, { [JOURNEY] = 1, [777] = 1 } } })), nil, "no crate went: can't tell")
    t:eq((fill({ { 0, { [JOURNEY] = 1, [FLOWER] = 1 } }, { 1, { [777] = 1 } } })), nil, "two crates went at once: can't tell")
    t:eq((fill({ { 0, { [JOURNEY] = 1 } }, { 1, {} }, { 1 + FC.NEAR + 1, { [777] = 1 } } })), nil, "long after: not from that one")
end)

ns:Register("test", "crate value: the bag verdict keeps quest and Favor crates, lists the rest", function(t)
    local CV = ns.crateValue
    local s = CV.Verdict({ act = "sell" }, "why")
    t:ok(s.action == "ah" and s.ahCandidate and s.reason == "why", "sell: Flow Auctions lists it, with its reason")
    t:eq(CV.Verdict({ act = "lookup" }).action, "ah", "lookup: Flow Auctions looks it up")
    t:eq(CV.Verdict({ act = "quest" }).action, "keep", "quest: kept")
    t:eq(CV.Verdict({ act = "favor" }).action, "keep", "favor: kept")
    t:eq(CV.Verdict({ act = "keep" }).action, "keep", "worth nothing empty: kept")
    t:eq(CV.Verdict(nil), nil, "no plan: no verdict")
    local rule = ns:Get("disposition", "waylaidCrate")
    t:ok(rule and rule.order < 2, "the rule comes before 'vendors won't buy it'")
end)

ns:Register("test", "crate value: a quest's crates and what it wants are kept per character", function(t)
    local CV = ns.crateValue
    local saved = ns.db.crateValue
    ns.db.crateValue = { need = {} }
    local ok, err = pcall(function()
        t:ok(CV.SetQuestNeed("Waylaid Crate", 2, "You're Hired!"), "a new need: changed")
        t:ok(not CV.SetQuestNeed("Waylaid Crate", 2, "You're Hired!"), "the same again: unchanged")
        t:eq(ns.db.crateValue.need["waylaid crate"].n, 2, "kept by family")
        t:ok(not CV.KeepOnly({ ["waylaid crate"] = true }), "still wanted: kept")
        t:ok(CV.KeepOnly({}), "no quest wants it: let go")
        t:eq(ns.db.crateValue.need["waylaid crate"], nil, "gone")
        CV.SetQuestNeed("Waylaid Crate", 2, "x")
        t:ok(CV.SetQuestNeed("Waylaid Crate", 0, "x"), "none left to deliver: cleared")
    end)
    ns.db.crateValue = saved
    t:ok(ok, tostring(err))
    local a = { id = 1, count = 1, value = { act = "quest" } }
    local b = { id = 2, count = 1, value = { act = "sell" } }
    local got = CV.QuestCrates({ a, b }, 1)
    t:ok(#got == 1 and got[1] == a, "the plan's crates for the quest")
    t:eq(#CV.QuestCrates({ a, b }, 2), 2, "not enough kept: all, the old way")
end)

ns:Register("test", "click: the setting to fill every crate with spare materials", function(t)
    local def
    for _, d in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if d.label == "Fill every Waylaid Crate you have spare materials for" then def = d end
    end
    t:ok(def ~= nil, "it's among the settings")
    if not def then return end
    t:eq(def.group, "loot", "under Loot and selling")
    local was = ns.db.crates and ns.db.crates.fillSpare
    local ok, err = pcall(function()
        def.set(true)
        t:ok(def.get(), "ticked: on")
        def.set(false)
        t:ok(not def.get(), "unticked: off")
    end)
    ns.db.crates.fillSpare = was
    t:ok(ok, "a click runs: " .. tostring(err))
end)

ns:Register("test", "click: a crate's row in Flow Auctions says why it's listed", function(t)
    local P = ns.posting
    local lines = P.HoverLines(0, "It sells for about 34s empty")
    t:ok(lines[1] and lines[1]:find("Why it's listed: It sells", 1, true) ~= nil, "the reason first")
    t:eq(#lines, #P.HoverLines(0) + 1, "then the usual lines")
    t:ok(P.WHY_RULES.waylaidCrate, "crates' rows carry their reason")
    local r = { row = { id = 6948, name = "Hearthstone", why = "test" }, icon = UIParent }
    local ok, err = pcall(P.HoverRow, r)
    pcall(P.LeaveRow, r)
    t:ok(ok, "hovering the row runs: " .. tostring(err))
end)

ns:Register("test", "kept worth: food the auction house pays well for is named, never sold", function(t)
    local KW = ns.keptWorth
    local rows = {
        { id = 6522, name = "Deviate Fish", count = 12, action = "keep", rule = "consumablePurpose", reason = "food", sell = 4, ah = 334 },
        { id = 1, name = "Totem", count = 7, action = "keep", rule = "unsellable", reason = "vendors won't buy it", sell = 0, ah = 770 },
        { id = 2, name = "Cheap Bread", count = 20, action = "keep", rule = "consumablePurpose", sell = 25, ah = 60 },     -- not 5x
        { id = 3, name = "Bound Thing", count = 5, action = "keep", rule = "unsellable", sell = 0, ah = 9000, bound = true },
        { id = 4, name = "Quest Thing", count = 5, action = "keep", rule = "quest", sell = 0, ah = 9000 },               -- a quest's
        { id = 5, name = "One Fish", count = 1, action = "keep", rule = "consumablePurpose", sell = 1, ah = 100 },       -- under 20s
        { id = 6, name = "Listed", count = 5, action = "ah", rule = "consumablePurpose", sell = 1, ah = 9000 },
    }
    local list = KW.Find(rows, 0.05)
    t:eq(#list, 2, "the fish and the totems only")
    t:eq(list[1].name, "Totem", "most gained first (7 x 7.3s)")
    t:near(list[2].net, 317.3, 0.1, "a fish after the cut")
    local text = KW.Text(list[2], m)
    t:ok(text:find("12 Deviate Fish", 1, true) and text:find("334c each", 1, true) and text:find("a vendor pays 4c", 1, true)
        and text:find("3807c for all 12", 1, true) and text:find("Flow won't", 1, true), "its words: " .. text)
    t:ok(KW.Text(list[1], m):find("vendors won't buy it", 1, true) ~= nil, "no vendor price: said so")
    local ok, out = pcall(ns:Get("advisor", "keptWorthSelling").check)
    t:ok(ok and type(out) == "table", "the Flow Improvements line builds: " .. tostring(out))
end)

ns:Register("test", "crate value: the player's two crates, with You're Hired! wanting 2", function(t)
    local CV = ns.crateValue
    local savedValue, savedCrates = ns.db.crateValue, ns.db.crates
    ns.db.crateValue = { need = { ["waylaid crate"] = { n = 2, title = "You're Hired!" } } }
    ns.db.crates = { info = {}, pay = {}, sealedOf = {}, shop = {} }
    local entries = {
        { id = JOURNEY, kind = "fill", name = "Waylaid Crate: Journeyman Herbs", count = 1, family = "Waylaid Crate",
          bundles = { { n = 10, name = "Bruiseweed" }, { n = 20, name = "Kingsblood" } } },
        { id = FLOWER, kind = "fill", name = "Waylaid Crate: Flowering Expert Herbs", count = 1, family = "Waylaid Crate",
          bundles = { { n = 20, name = "Purple Lotus" } } },
    }
    local values = { Bruiseweed = 28, Kingsblood = 100, ["Purple Lotus"] = 333 }
    local sales = { [JOURNEY] = { 3419, 3599 }, [FLOWER] = { 0, 1 } }
    local ok, err = pcall(function()
        with(CV, "ValueOf", function(name) return values[name] end, function()
            with(CV, "SaleOf", function(id) return sales[id][1], sales[id][2] end, function()
                with(CV, "Wanted", function() return { want = 0, why = "none", rec = { list = {}, total = 0 } } end, function()
                    CV.Apply(entries)
                end)
            end)
        end)
    end)
    ns.db.crateValue, ns.db.crates = savedValue, savedCrates
    t:ok(ok, "it runs: " .. tostring(err))
    t:eq(entries[1].value and entries[1].value.act, "quest", "Journeyman Herbs: kept for the quest")
    t:eq(entries[2].value and entries[2].value.act, "quest", "Flowering Expert: kept for the quest too")
    t:eq(entries[1].fill and entries[1].fill.bundle.name, "Bruiseweed", "filled with the cheapest herbs")
    t:ok(type(entries[1].reason) == "string" and entries[1].reason:find("You're Hired!", 1, true) ~= nil, "its reason names the quest")
    t:eq(CV.Verdict(entries[1].value, entries[1].reason).action, "keep", "so the bags keep it")
end)
