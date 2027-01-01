-- Self-tests for what the reputation on Flow Top Bar is good for (Modules/Quests/RepGood.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)). Everything learned goes into tables of the test's own, and
-- only Flow's own functions are stood in for. The quests and their amounts are the shape the quest data has them in; the
-- numbers of made-up quests are ones nobody has done (900001 and up).

local _, ns = ...

local with = ns.tests.With
local GELKIS, MAGRAM = 92, 93
local LABELS = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local function labelOf(n) return LABELS[n] end
local function shown(o)
    local v = { name = "Gelkis Clan Centaur", id = GELKIS, reaction = 5, label = "Friendly", min = 3000, max = 9000, value = 7610 }
    for k, x in pairs(o or {}) do v[k] = x end
    return v
end
local function quest(id, name, rep, kind, zone, level) return { id = id, name = name, rep = rep, kind = kind, zone = zone, level = level or 38 } end
local function noShop() return ns.repGood.Shop(nil, 5, function() return false end) end
-- Several of Flow's functions of one table stood in for at once: set = { Name = fn }.
local function all(tbl, set, fn)
    local k, v = next(set)
    if k == nil then return fn() end
    local rest = {}
    for a, b in pairs(set) do if a ~= k then rest[a] = b end end
    return with(tbl, k, v, function() return all(tbl, rest, fn) end)
end
local WORDS = {}
for n, w in ipairs(LABELS) do WORDS[w] = n end
local FMT, HEAD = "Requires %s - %s", "Requires "

ns:Register("test", "reputation: how far the next standing is, in the game's own words", function(t)
    local RG = ns.repGood
    t:eq(RG.Num(1390), "1,390", "thousands")
    t:eq(RG.Num(1234567), "1,234,567", "millions")
    t:eq(RG.Num(0) .. " " .. RG.Num(999) .. " " .. RG.Num(-15000), "0 999 -15,000", "small, and below 0")
    t:eq(RG.Standing(shown(), labelOf), "Friendly: 1,390 to Honored", "the next one")
    t:eq(RG.Standing(shown({ reaction = 2, label = "Hostile", min = -6000, max = -3000, value = -3500 }), labelOf), "Hostile: 500 to Unfriendly", "below 0")
    t:eq(RG.Standing(shown({ reaction = 8, label = "Exalted", min = 42000, max = 43000, value = 42500 }), labelOf), "Exalted: the highest standing", "the top")
    t:eq(RG.Standing(shown({ reaction = false }), labelOf), nil, "the game doesn't say which: no guess")
    t:eq(RG.Lines(shown({ reaction = false }), nil, labelOf)[1], "Friendly", "then its word alone")
end)

ns:Register("test", "reputation: quests in your log first, then those to take; one that costs it never counts as one that gives it", function(t)
    local RG = ns.repGood
    t:eq(RG.RepOf({ { GELKIS, 1000 }, { MAGRAM, -5000 } }, GELKIS), 1000, "what it gives one")
    t:eq(RG.RepOf({ { GELKIS, 1000 }, { MAGRAM, -5000 } }, MAGRAM), -5000, "and costs another")
    t:eq(RG.RepOf({ { MAGRAM, 5 } }, GELKIS), nil, "not touched")
    t:eq(RG.RepOf(nil, GELKIS), nil, "no reputations at all")
    local q = RG.Quests({
        quest(900001, "Ongeku", 1000, "log"), quest(900002, "One", 250, "take", "Desolace"), quest(900003, "Two", 250, "take", "Feralas"),
        quest(900004, "Three", 100, "take", "Desolace"), quest(900005, "For the others", -15000, "take", "Desolace"),
        quest(900006, "Later", 500, "after"), quest(900007, "Done", 500, "done"), quest(900008, "Grey", 50, "low"),
    })
    t:eq(RG.QuestWords(q), "In your log: Ongeku +1,000. 3 more to take, most in Desolace.", "the player's case")
    t:eq(#q.take, 3, "the one that costs it isn't to take")
    t:eq(table.concat(q.left["costs it"], ","), "For the others", "and is said to cost it")
    t:ok(q.left.after and q.left.done and q.left.low, "why the others weren't counted is kept")
    q = RG.Quests({ quest(900001, "Ongeku", -5000, "log") })
    t:eq(RG.QuestWords(q), "Ongeku costs you 5,000.", "one in the log that costs a lot is named")
    t:eq(#q.log, 0, "and isn't one that raises it")
    t:eq(RG.QuestWords(RG.Quests({ quest(900001, "Small", -25, "log") })), nil, "one that costs a little isn't")
    t:eq(RG.QuestWords(RG.Quests({ quest(900002, "One", 250, "take", "Desolace") })), "1 quest to take, in Desolace.", "one to take")
    t:eq(RG.QuestWords(RG.Quests({ quest(900002, "One", 250, "take") })), "1 quest to take.", "its zone not known: not said")
    t:eq(RG.QuestWords(RG.Quests({ quest(1, "A", 1, "log"), quest(2, "B", 3, "log"), quest(3, "C", 2, "log") })), "In your log: B +3, C +2 and 1 more.", "the biggest first, two named")
    t:eq(RG.QuestWords(RG.Quests({})), nil, "none: nothing said")
    t:eq(RG.QuestWords(nil), nil, "no quest data: nothing said")
end)

ns:Register("test", "reputation: a thing's tooltip says the standing it needs, both ways the game has", function(t)
    local RG = ns.repGood
    local function need(...) return RG.Need({ ... }, WORDS, FMT, HEAD) end
    local s, who = need({ left = "Sword" }, { left = "|cffff2020Requires Argent Dawn - Honored|r" })
    t:ok(s == 6 and who == "Argent Dawn", "the faction named, in red: " .. tostring(s) .. " " .. tostring(who))
    s, who = need("Requires Honored with this faction.")
    t:ok(s == 6 and who == nil, "the vendor's own faction")
    s, who = need("Requires Revered with Timbermaw Hold.")
    t:ok(s == 7 and who == "Timbermaw Hold", "that form, the faction named")
    t:eq(need("Requires Level 40", "Requires Tailoring (225)", "Requires Herbalism", "Friendly", ""), nil, "a level, a skill, a word alone: no standing")
    t:eq(need("Requires Honoredness"), nil, "a longer word isn't the standing")
    t:eq(RG.Need({ "Argent Dawn: Honored" }, WORDS, "%1$s: %2$s", ""), 6, "a language that numbers its places is no error")
    t:eq(RG.Need(nil, WORDS, FMT, HEAD), nil, "nothing to read")
    local own = RG.FactionOf({ { left = "Gelkis Clan Centaur" }, { left = "Supplies" }, { left = "Argent Dawn" } }, function(x) return x == "Argent Dawn" or x == "Gelkis Clan Centaur" end)
    t:eq(own, "Argent Dawn", "a vendor's faction from under its name, never the name itself")
end)

ns:Register("test", "reputation: what a vendor asks is kept by faction, and never grows without end", function(t)
    local RG = ns.repGood
    local kept = {}
    local who = { id = 7, name = "Trader", map = 66 }
    t:ok(RG.Note(kept, "Argent Dawn", 100, 6, 5000, who, 10), "new")
    t:ok(not RG.Note(kept, "Argent Dawn", 100, 6, 5000, who, 11), "the same again: not new")
    t:ok(RG.Note(kept, "Argent Dawn", 100, 7, 5000, who, 12) and kept["Argent Dawn"].items[100].s == 7, "the standing changed: the new one")
    for i = 1, RG.ITEMS + 5 do RG.Note(kept, "Argent Dawn", 1000 + i, 5, nil, { id = i, name = "N" .. i }, 100 + i) end
    for i = 1, RG.FACTIONS + 3 do RG.Note(kept, "F" .. i, 1, 5, nil, nil, 1000 + i) end
    RG.Tidy(kept)
    local factions, things, vendors = 0, 0, 0
    for _ in pairs(kept) do factions = factions + 1 end
    t:eq(factions, RG.FACTIONS, "as many factions as are kept")
    t:ok(not kept["Argent Dawn"] and not kept.F1 and kept["F" .. (RG.FACTIONS + 3)], "the longest unseen went")
    kept = {}
    for i = 1, RG.ITEMS + 5 do RG.Note(kept, "A", i, 5, nil, { id = i, name = "N" .. i }, i) end
    RG.Tidy(kept)
    for _ in pairs(kept.A.items) do things = things + 1 end
    for _ in pairs(kept.A.who) do vendors = vendors + 1 end
    t:ok(things == RG.ITEMS and vendors == RG.VENDORS and not kept.A.items[1] and kept.A.items[RG.ITEMS + 5], "things and vendors too")
end)

ns:Register("test", "reputation: an open vendor is read once, each thing under the faction that asks for it", function(t)
    local RG, A = ns.repGood, ns.api
    local kept = { facts = { repSells = {} } }
    local shop = {
        { id = 101, price = 1000, stack = 5, lines = { { left = "Arrow" }, { left = "Requires Argent Dawn - Honored" } } },
        { id = 102, price = 400, stack = 1, lines = { { left = "Cloak" }, { left = "Requires Revered with this faction." } } },
        { id = 103, price = 10, stack = 1, lines = { { left = "Bread" }, { left = "Requires Level 5" } } },
    }
    local function read(npc, still)
        kept.facts.repSells = {}
        local n, last
        with(ns, "db", setmetatable(kept, { __index = ns.db }), function()
            all(A, { MerchantCount = function() return #shop end, MerchantItem = function(i) return shop[i] end }, function()
                all(RG, { ShopLines = function(i) return shop[i].lines end, Words = function() return WORDS end, Format = function() return FMT, HEAD end,
                    FactionName = function(id) return id == 5 and "Gelkis Clan Centaur" or nil end, lastShop = false, names = false, IDS = 10, Changed = function() end }, function()
                    n = RG.ReadShop(function() end, { id = 1, name = "Trader", map = 66 }, npc, still)
                    last = RG.lastShop
                end)
            end)
        end)
        return n, last
    end
    local n, last = read({ { left = "Trader" }, { left = "Gelkis Clan Centaur" } })
    local sells = kept.facts.repSells
    t:eq(n, 2, "two need a standing")
    local a = sells["Argent Dawn"] and sells["Argent Dawn"].items[101]
    t:ok(a and a.s == 6 and a.p == 200, "the named faction's, at the price of one")
    t:eq(last.faction, "Gelkis Clan Centaur", "the vendor's own faction, from its tooltip")
    t:ok(sells["Gelkis Clan Centaur"] and sells["Gelkis Clan Centaur"].items[102].s == 7, "and its thing")
    n, last = read({ { left = "Trader" }, { left = "Level 30" } })
    t:eq(n, 2, "a vendor that names no faction: seen all the same")
    t:eq(last.faction, false, "said so for the diagnostics")
    local factions = 0
    for _ in pairs(kept.facts.repSells) do factions = factions + 1 end
    t:eq(factions, 1, "and nothing is kept for a faction that's a guess")
    local looks = 0
    n = read({ { left = "Trader" } }, function() looks = looks + 1; return looks < 2 end)
    t:eq(n, 1, "the window closed, or another vendor's: no more is read")
end)

ns:Register("test", "reputation: what its vendors sell that you could use, at the nearest standing", function(t)
    local RG = ns.repGood
    local use = { [1] = true, [2] = true, [3] = true, [4] = false }
    local rec = { items = { [1] = { s = 6, p = 5 }, [2] = { s = 6 }, [3] = { s = 7 }, [4] = { s = 5 } }, who = { [9] = { name = "Trader", t = 1 } } }
    local function shop(mine, u) return RG.Shop(rec, mine, function(id) return (u or use)[id] end) end
    t:eq(RG.ShopWords(shop(5), labelOf), "At Honored: 2 things you could use", "the next standing with something")
    t:eq(RG.ShopWords(shop(6), labelOf), "You could use: 2 things now, 1 more at Revered", "some already, more to come")
    t:eq(RG.ShopWords(shop(7), labelOf), "For sale to you now: 3 things you could use", "all of it already")
    t:eq(RG.ShopWords(shop(5, { false, false, true, false }), labelOf), "At Revered: 1 thing you could use", "one thing")
    t:eq(RG.ShopWords(shop(5, { false, false, false, false }), labelOf), "Sold for a standing: nothing you could use", "seen, and nothing for you")
    t:eq(RG.ShopWords(shop(5, {}), labelOf), nil, "the game hasn't sent them yet: nothing said")
    t:eq(RG.ShopWords(noShop(), labelOf), RG.UNSEEN, "no vendor seen")
    t:eq(shop(5).who, "Trader", "who sells it")
end)

ns:Register("test", "reputation: a thing is of use when it's an upgrade you can wear now, or a recipe you can learn", function(t)
    local RG, E = ns.repGood, ns.zoneRewards.E
    local kind, prof, whole, record, have, level, tip = "gear", nil, true, { diffs = { tank = 5 } }, 0, 1, {}
    local asked, good, why = 0, nil, nil
    local function use()
        all(E, { kind = function() return kind, prof end, hasItem = function() return whole end, askItem = function() asked = asked + 1 end, judge = function() return record end }, function()
            all(ns.api, { Count = function() return have end, Skill = function() return 200 end, ItemInfo = function() return "Thing", nil, 2, 30, level end }, function()
                all(ns.keepSets, { CountRoles = function() return { "tank" } end }, function()
                    with(ns.gear, "ReadTip", function() return tip end, function() good, why = RG.Use(1) end)
                end)
            end)
        end)
        return good
    end
    t:ok(use() == true and tostring(why):find("for ", 1, true), "an upgrade for a spec that counts: " .. tostring(why))
    level = 255
    t:ok(use() == false and tostring(why):find("from level 255", 1, true), "not yet at your level: said, not counted")
    level, have = 1, 1
    t:eq(use(), false, "one you have already")
    have, record = 0, false
    t:eq(use(), false, "no upgrade")
    whole = false
    t:ok(use() == nil and asked == 1, "the game hasn't sent it: asked for, not judged")
    whole, kind, prof = true, "recipe", "Tailoring"
    tip = { { left = "Requires Tailoring (225)" } }
    t:ok(use() == true and why == "Tailoring 225", "a recipe for later, and the skill it wants")
    tip = { { left = "Requires Tailoring (150)" } }
    t:ok(use() == true and why == "Tailoring", "one to learn now")
    kind = "no"
    t:eq(use(), false, "bread, or another profession's recipe")
end)

ns:Register("test", "reputation: four lines at most, the lists under Ctrl", function(t)
    local RG = ns.repGood
    local list = { quest(900001, "Ongeku", 1000, "log"), quest(900020, "Dear", -5000, "log") }
    for i = 1, 9 do list[#list + 1] = quest(900001 + i, "Q" .. i, 100 * i, "take", "Desolace") end
    local info = { quests = RG.Quests(list), shop = RG.Shop({ items = { [1] = { s = 6, p = 500 }, [2] = { s = 7 } } }, 5, function(id) return id == 1, "+5% for Tank" end) }
    with(RG, "Name", function(id) return "Thing " .. id end, function()
        local short = RG.Lines(shown(), info, labelOf)
        t:eq(#short, 4, "four")
        t:eq(short[1], "Friendly: 1,390 to Honored", "how far")
        t:ok(short[2]:find("Ongeku %+1,000") and short[2]:find("Dear costs you 5,000", 1, true), "the quests: " .. tostring(short[2]))
        t:eq(short[3], "At Honored: 1 thing you could use", "the vendors")
        t:eq(short[4], ns.tipRows.HINT, "Ctrl for more")
        local long = table.concat(RG.Lines(shown(), info, labelOf, true), "\n")
        t:ok(long:find("4,610 of 6,000 (76%)", 1, true), "Ctrl: the numbers the strip had before")
        t:ok(long:find("Q9 (38) +900, Desolace", 1, true), "a quest to take, its level and zone")
        t:ok(long:find("and 5 more", 1, true) and not long:find("Q4 ", 1, true), "a long list is cut")
        t:ok(long:find("Honored: Thing 1", 1, true) and long:find("+5% for Tank", 1, true), "what you could use, and why")
        t:ok(long:find("Also sold for a standing:", 1, true) and long:find("Revered: Thing 2", 1, true), "and the rest")
        t:ok(not long:find(ns.tipRows.HINT, 1, true), "no hint while it's held")
    end)
    t:eq(#RG.Lines(shown(), nil, labelOf), 2, "not worked out yet: how far, and the hint")
    local bare = RG.Lines(shown(), { shop = noShop() }, labelOf)
    t:eq(table.concat(bare, "|", 1, 2), "Friendly: 1,390 to Honored|" .. RG.UNSEEN, "without quest data: the standing and the vendors")
end)

ns:Register("test", "reputation: worked out when the tooltip asks, and again only when something changed", function(t)
    local RG = ns.repGood
    local jobs, busy = {}, false
    with(ns.tests, "running", false, function()
        all(ns, { InFight = function() return busy end, Paused = function() return false end }, function()
            with(ns.perf, "Spread", function(_, fn, done) local h = { fn = fn, done = done }; jobs[#jobs + 1] = h; return h end, function()
                all(RG, { info = false, job = false, Look = function() return nil end, Use = function() return false end }, function()
                    local told = 0
                    local function ask(v) return RG.Ask(v or shown(), function() told = told + 1 end) end
                    local function finish() local h = jobs[#jobs]; h.done(true, h.fn(function() end)) end
                    busy = true
                    ask()
                    t:eq(#jobs, 0, "nothing in a fight")
                    busy = false
                    t:ok(not ask() and #jobs == 1 and jobs[1].hand, "asked for: one job, nothing known yet")
                    ask()
                    t:eq(#jobs, 1, "not a second one while it runs")
                    finish()
                    t:eq(told, 1, "the tooltip is told")
                    t:ok(ask() and #jobs == 1, "kept")
                    t:ok(ask(shown({ value = 7700 })) and #jobs == 2, "the standing moved: again, the last answer shown meanwhile")
                    finish()
                    RG.Changed()
                    ask(shown({ value = 7700 }))
                    t:eq(#jobs, 3, "the log or level changed: again")
                    finish()
                    t:ok(not ask(shown({ name = "Argent Dawn", id = 529 })), "another faction: never this one's answer")
                end)
            end)
            with(ns, "Paused", function() return true end, function()
                with(ns.perf, "Spread", function() t:ok(false, "nothing in a dungeon") end, function() all(RG, { info = false, job = false }, function() RG.Ask(shown()) end) end)
            end)
        end)
    end)
    t:ok(RG.Due({ stamp = "a", t = 0, shop = { pending = 1 } }, "a", RG.AGAIN + 1, nil), "things the game hadn't sent: asked about again")
    t:ok(not RG.Due({ stamp = "a", t = 0, shop = { pending = 1 } }, "a", 1, nil), "not at once")
end)

ns:Register("test", "reputation: every quest that touches the faction is found once, from any quest data", function(t)
    local RG = ns.repGood
    local reads = 0
    local has = { [900001] = { { GELKIS, 1000 } }, [900002] = { { MAGRAM, 50 } }, [900003] = { { GELKIS, -50 } } }
    local ids = {}
    local src = { allIds = function() return ids end, rep = function(id) reads = reads + 1; return has[id] end }
    with(RG, "index", {}, function()
        RG.Index(src, GELKIS, function() end)
        t:eq(RG.index.fid, nil, "the quest data isn't ready yet: not kept as none")
        ids = { 900001, 900002, 900003 }
        local by = RG.Index(src, GELKIS, function() end)
        t:ok(by[900001] == 1000 and by[900003] == -50 and by[900002] == nil and RG.index.n == 2, "those that touch it")
        RG.Index(src, GELKIS, function() end)
        t:eq(reads, 3, "read once")
        by = RG.Index({ allIds = src.allIds, get = function(id) return { raw = { reputationReward = has[id] } } end }, MAGRAM, function() end)
        t:eq(by[900002], 50, "a source without `rep`: from its quests")
    end)
    with(ns.quests, "Source", function() return nil end, function() t:eq(RG.Look(GELKIS, function() end), nil, "no quest data: no quests, no error") end)
end)

ns:Register("test", "reputation: the diagnostics say what was counted, what not and why, and what vendors showed", function(t)
    local RG = ns.repGood
    local info = { name = "Gelkis Clan Centaur", id = GELKIS, shop = noShop(), quests = RG.Quests({ quest(900001, "Ongeku", 1000, "log"), quest(900006, "Later", 500, "after") }) }
    local all_ = {}
    RG.Note(all_, "Argent Dawn", 100, 6, 5, { id = 1, name = "Trader" }, 1)
    local text = table.concat(RG.Report(shown(), info, { fid = GELKIS, n = 2 }, all_, { name = "Trader", n = 1, new = 1, half = 0, said = { ["Requires Honored with this faction."] = 1 } }), "\n")
    for _, w in ipairs({ "7610 of 3000 to 9000", "2 quest(s) in the quest data", "log 1: Ongeku [900001] 1000", "not counted, after another quest: 1 (Later)", "Argent Dawn: 1 thing(s) (100 at 6) from Trader", "last vendor read: Trader", "1x \"Requires Honored with this faction.\"" }) do
        t:ok(text:find(w, 1, true), "says: " .. w)
    end
    t:runs("nothing known at all", RG.Report, false, nil, {}, {}, nil)
    t:runs("this character's own", RG.DiagLines)
end)

ns:Register("test", "click: the strip's tooltip and the Reputation item's say the same; its menu opens the game's reputation window", function(t)
    local IB, RG = ns.infoBar, ns.repGood
    with(RG, "TipLines", function(_, full) return { full and "all of it" or "in short" } end, function()
        local function both(want, msg)
            local tip, s = IB.ItemTip("rep", shown(), {}), IB.ProgressSections(nil, shown())
            t:eq(table.concat(s[1], "|"), "Reputation: Gelkis Clan Centaur|" .. want, msg .. ": the strip")
            t:eq(table.concat(tip, "|"), table.concat(s[1], "|") .. "|" .. IB.CLICK, msg .. ": the item, with its click")
        end
        both("in short", "nothing held")
        with(ns.hands, "stand", { ctrl = true }, function() both("all of it", "Ctrl") end)
    end)
    t:ok(table.concat(IB.ItemTip("rep", false, {}), "|"):find("no faction watched", 1, true), "none watched: said as before")
    t:eq(IB.RepFromData({ name = "Gelkis Clan Centaur", factionID = GELKIS, reaction = 5 }, labelOf).id, GELKIS, "the faction's number is read")
    if InCombatLockdown() then return end
    local row
    for _, r in ipairs(IB.ItemRows("rep")) do if r.kind == "repWindow" then row = r end end
    t:ok(row ~= nil, "the row is in its menu")
    local asked
    with(IB, "CallGame", function(kind, name, arg) asked = table.concat({ kind, name, tostring(arg) }, " "); return true end, function()
        t:ok(row and pcall(row.func), "a click is no error")
    end)
    t:eq(asked, "func ToggleCharacter ReputationFrame", "the game's own window, its reputation page")
end)
