-- Self-tests for the bugs the duplication audit found (docs/proposals/DRY-AUDIT.md, "Bugs the audit found on
-- the way"), fixed in 26.51.42 and after. Same harness as Modules/Tests.lua. Everything stood in for is Flow's
-- own (ns.api.Safe, ns.problems, ns.Placed ...), never the game's: a "hidden" value is a table that the stood-in
-- Safe turns into nil, the way the game's issecretvalue does for a secret.

local _, ns = ...

local with = ns.tests.With

-- A stand-in for a value the game hides, and a Safe that hides it.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local function hidingSafe(v) if v == SECRET then return nil end return v end

-------------------------------------------------------------------------------
-- 26.51.42: hidden values never tested (bugs 1, 2, 3)
-------------------------------------------------------------------------------

ns:Register("test", "secrets: a crate's and the quests-ahead reader give nil for a hidden value, not the value", function(t)
    with(ns.api, "Safe", hidingSafe, function()
        t:eq(ns.crateValue.Safe(SECRET), nil, "crate value: hidden -> nil (it gave the hidden value back)")
        t:eq(ns.projection.Safe(SECRET), nil, "quests ahead: hidden -> nil")
        t:eq(ns.crateValue.Safe(7), 7, "a plain number comes through")
        t:eq(ns.crateValue.Safe(false), false, "a plain false stays false")
        t:eq(ns.projection.Safe("x"), "x", "a plain string comes through")
    end)
end)

ns:Register("test", "secrets: the buttons' yes is no for a hidden value, and never tests it", function(t)
    local yes = ns.buttonPlan and ns.buttonPlan.Yes
    t:ok(type(yes) == "function", "ButtonPlan's yes is there")
    if not yes then return end
    with(ns.api, "Safe", hidingSafe, function()
        t:eq(yes(SECRET), false, "hidden: no (it fell through to `v and true`, which is yes)")
        t:eq(yes(true), true, "a plain yes")
        t:eq(yes(false), false, "a plain no")
        t:eq(yes(nil), false, "nothing: no")
    end)
end)

ns:Register("test", "secrets: an item's cooldown is unwrapped before any sum", function(t)
    local get = function() return SECRET, SECRET end
    with(ns.api, "Safe", hidingSafe, function()
        local s, d, rs, rd = ns.ItemCooldown(6948, get)
        t:eq(s, 0, "hidden start -> 0")
        t:eq(d, 0, "hidden duration -> 0")
        t:ok(rs == SECRET and rd == SECRET, "the game's own two values come too, for the sweep")
        t:eq(ns.CooldownText(s, d, 100), "", "no timer for a hidden cooldown")
        local s2, d2 = ns.ItemCooldown(6948, function() return 90, 30 end)
        t:eq(s2, 90, "a plain start")
        t:eq(d2, 30, "a plain duration")
        t:eq(ns.CooldownText(s2, d2, 100), "20", "and its timer")
        local s3, d3 = ns.ItemCooldown(6948, function() error("no such item") end)
        t:ok(s3 == 0 and d3 == 0, "a reader that fails: no cooldown")
        local s4 = ns.ItemCooldown(nil, get)
        t:eq(s4, 0, "no item: no cooldown")
    end)
end)

-------------------------------------------------------------------------------
-- 26.51.43: every window is put back after a screen change (bug 8)
-------------------------------------------------------------------------------

ns:Register("test", "windows: a place kept under a name of its own reads back, so it can be put back", function(t)
    local store = { panelPoint = { "TOP", "TOP", 1, 2 } }
    local save = ns.PointIn(function() return store end, "panelPoint")
    t:eq(save.point and save.point[3], 1, "reads the window's own saved place")
    save.point = { "LEFT", "LEFT", 5, 6 }
    t:eq(store.panelPoint[1], "LEFT", "writes it under its own name")
    t:eq(save.point[4], 6, "and reads the new one back")
    t:eq(save.other, nil, "only .point")
    local gone = ns.PointIn(function() return nil end, "point")
    t:eq(gone.point, nil, "no saved table yet: nothing, no error")
    gone.point = { "TOP" }   -- (no table to write to: dropped, no error)
    local plain = ns.PointIn(store, "panelPoint")
    t:eq(plain.point[1], "LEFT", "a table works as well as a function")
    t:ok(ns.ReadsBack(save), "it reads back")
    t:ok(ns.ReadsBack({}), "a plain table reads back")
    local old = setmetatable({}, { __newindex = function() end })
    local ok, why = ns.ReadsBack(old)
    t:ok(not ok and why and why:find("only be written") ~= nil, "the old write-only proxy is caught: " .. tostring(why))
end)

-- One frame, made once (a frame can't be thrown away): MakeMovable is run on it with ns.Placed and the
-- problems list stood in, so nothing is added to the real put-back list.
local probe
local function probeFrame()
    probe = probe or CreateFrame("Frame", nil, UIParent)
    probe:Hide()
    probe:SetSize(10, 10)
    probe:ClearAllPoints()
    probe:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return probe
end

ns:Register("test", "windows: MakeMovable puts a window back from its own name, and notes one it can't", function(t)
    local f = probeFrame()
    local restores, noted = {}, {}
    local fakeProblems = { Note = function(kind, where, text) noted[#noted + 1] = { kind = kind, where = where, text = text } end }
    with(ns, "Placed", function(frame, restore) restores[frame] = restore end, function()
        with(ns, "problems", fakeProblems, function()
            local store = { myPoint = { "BOTTOMLEFT", "BOTTOMLEFT", 30, 40 } }
            ns:MakeMovable(f, ns.PointIn(function() return store end, "myPoint"), true)
            t:eq(#noted, 0, "a save that reads back: nothing noted")
            t:ok(restores[f] ~= nil, "it asked to be put back after a screen change")
            f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            pcall(restores[f])
            local a, _, b, x, y = f:GetPoint()
            t:ok(a == "BOTTOMLEFT" and b == "BOTTOMLEFT" and x == 30 and y == 40,
                "put back where it was kept: " .. tostring(a) .. " " .. tostring(x) .. "," .. tostring(y))
            -- A drag (as the mouse would end one): the new place is kept under the window's own name.
            f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 11, -12)
            local stop = f:GetScript("OnDragStop")
            local okDrag = pcall(stop, f)
            t:ok(okDrag, "the end of a drag runs")
            -- (26.52.8) The game writes the frame's point again as a drag ends (StopMovingOrSizing takes the
            -- nearest corner of the screen), so TOPLEFT 11,-12 may read back as another corner's numbers. What's
            -- kept is where the frame stands once the drag is over, and putting it back lands it there.
            local da, _, db, dx, dy = f:GetPoint()
            local kept = store.myPoint
            t:ok(type(kept) == "table" and kept[1] == da and kept[2] == db and kept[3] == dx and kept[4] == dy,
                "the drag's place is kept under its own name: " .. tostring(kept and kept[1]) .. " " .. tostring(kept and kept[3])
                .. "," .. tostring(kept and kept[4]) .. " (the frame stands at " .. tostring(da) .. " " .. tostring(dx) .. "," .. tostring(dy) .. ")")
            t:ok(not (kept and kept[1] == "BOTTOMLEFT" and kept[3] == 30 and kept[4] == 40), "not the place from before the drag")
            f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            pcall(restores[f])
            local ra, _, rb, rx, ry = f:GetPoint()
            t:ok(ra == da and rb == db and rx == dx and ry == dy, "and put back after a screen change, it's where the drag left it")
            t:eq(#noted, 0, "and nothing noted")
            -- The old write-only proxy: noted on the problems list, as a screen problem.
            ns:MakeMovable(f, setmetatable({}, { __newindex = function() end }), true)
            t:ok(#noted >= 1 and noted[1].kind == "screen" and noted[1].text:find("can't be put back") ~= nil,
                "a window that can't be put back goes on the problems list")
        end)
    end)
    f:ClearAllPoints()
    f:SetScript("OnDragStart", nil); f:SetScript("OnDragStop", nil)
end)

-------------------------------------------------------------------------------
-- 26.51.44: Flow Seller's cut, a quest's item kept to the number it asks for, the post log kept clean
-------------------------------------------------------------------------------

ns:Register("test", "selling: Flow Seller weighs the auction house with the cut your letters show, not 5%", function(t)
    local V, R = ns.vendor, ns.rollHint
    -- 14s there, 10s from a vendor: after 5% it pays 13.3s (over 1.25 x the vendor), after 15% only 11.9s.
    t:eq(V.TightSell(1, 1000, 1400, 0.05), false, "at 5%: kept for the auction house")
    t:eq(V.TightSell(1, 1000, 1400, 0.15), true, "at 15%: the vendor, to make room")
    with(ns.ledger, "Cut", function() return 0.15 end, function()
        t:eq(V.TightSell(1, 1000, 1400), true, "no cut given: the one your sale letters show (D.Cut)")
        local line = V.RoomLine("Silk Cloth", 2, 1000, 1400)
        -- (26.52.8) Said the way Flow says money everywhere (ns.Money: "1.9s"), not in copper: the test looked for
        -- "1s 90c" or "190" and failed on a line that was right. At 5% it would be 3.3s.
        local at15 = ns.Money(math.floor(1400 * (1 - 0.15) - 1000))
        local at5 = ns.Money(math.floor(1400 * (1 - 0.05) - 1000))
        t:ok(line:find("give up about " .. at15, 1, true) ~= nil and at15 ~= at5, "what you'd give up at 15%: " .. line)
        local _, _, lose = V.RoomTotals({ { price = 1000, ah = 1400 } })
        t:near(lose, 190, 0.01, "the make-room total at 15%")
    end)
    t:near(select(3, V.RoomTotals({ { price = 1000, ah = 1400 } }, 0.05)), 330, 0.01, "and at 5%, given")
    -- A loot roll's "then the auction house": 2.5s there, 1s from a vendor.
    t:eq(R.Fate({ roll = "greed" }, false, false, 250, 100, true, 0.05), "ah", "at 5%: the auction house")
    t:eq(R.Fate({ roll = "greed" }, false, false, 250, 100, true, 0.15), "sell", "at 15%: the vendor")
end)

ns:Register("test", "bags: a quest you're on keeps the number it asks for, and the rest goes by the usual rules", function(t)
    local K, D, Q = ns.keepAmount, ns.disposition, ns.quests
    -- What's spare in each slot, the slot that crosses the amount too.
    local spare = K.SpareInSlots({ 8 }, 2)
    t:eq(spare[1], 6, "one stack of 8 Bloodbelly Fish, 2 needed: 6 spare (no whole slot was over)")
    spare = K.SpareInSlots({ 20, 20, 16 }, 25)
    t:ok(spare[1] == nil and spare[2] == 15 and spare[3] == 16, "25 kept of 20, 20, 16: 15 of the second and the third")
    t:eq(next(K.SpareInSlots({ 1, 1 }, 5)), nil, "fewer than the amount: nothing spare")
    t:eq(K.SpareInSlots({ 3 }, 0)[1], 3, "nothing to keep: all of it")
    -- How many your log asks for, from the game's objectives.
    local quests = {
        { data = { { Type = "item", Id = 777 }, { Type = "monster", Id = 1 } }, objs = { { numRequired = 2, numFulfilled = 8 }, { numRequired = 5 } } },
        { data = { { Type = "item", Id = 777 } }, objs = { { numRequired = 3 } } },
    }
    t:eq(Q.CountAsked(777, quests), 5, "two quests ask for 2 and 3: 5")
    t:eq(Q.CountAsked(888, quests), nil, "none asks for it: nothing")
    t:eq(Q.CountAsked(777, { { data = { { Type = "item", Id = 777 } }, objs = {} } }), nil, "one that doesn't say how many: all of it is kept")
    -- One coming up asks for it too: marked, so the quest you're on doesn't keep only its number.
    local map = {}
    Q.AddQuestItems(map, { name = "On", level = 10, ObjectiveData = { { Type = "item", Id = 777 } } }, 1, true)
    t:ok(map[777].inLog and not map[777].later, "a quest you're on")
    Q.AddQuestItems(map, { name = "Later", level = 12, ObjectiveData = { { Type = "item", Id = 777 } } }, 2, false)
    t:ok(map[777].inLog and map[777].later, "and one coming up: later")
    local map2 = {}
    Q.AddQuestItems(map2, { name = "Later", level = 12, ObjectiveData = { { Type = "item", Id = 777 } } }, 2, false)
    Q.AddQuestItems(map2, { name = "On", level = 10, ObjectiveData = { { Type = "item", Id = 777 } } }, 1, true)
    t:ok(map2[777].inLog and map2[777].later, "the other way round too")
    -- The amounts a keep is for.
    local keep, inBags, words = D.KeepTotal({ action = "keep", whys = { { rule = "questNeeds", action = "keep", keepCount = 2, inBags = true } } })
    t:ok(keep == 0 and inBags == 2 and words == "more than your quests need", "a quest: 2, in your bags")
    keep, inBags, words = D.KeepTotal({ action = "keep", whys = {
        { rule = "questNeeds", action = "keep", keepCount = 3, inBags = true },
        { rule = "professionMaterial", action = "keep", keepCount = 10 } } })
    t:ok(keep == 10 and inBags == 3 and words == "more than your quests and professions need", "a quest and a profession: both amounts")
    keep, inBags, words = D.KeepTotal({ action = "keep", whys = { { rule = "professionMaterial", action = "keep", keepCount = 4 } } })
    t:ok(keep == 4 and inBags == 0 and words == nil, "a profession alone: as before")
    t:eq(D.KeepTotal({ action = "keep", whys = { { rule = "questNeeds", action = "keep", keepCount = 2, inBags = true },
        { rule = "classKeep", action = "keep" } } }), nil, "a reason that keeps it all: all of it")
    t:eq(D.KeepTotal({ action = "sell", whys = {} }), nil, "not kept: nothing")
    local v = D.SurplusVerdict(2, "for your quest: Fish in a Bucket", 400, nil, function(c) return c .. "c" end, false, nil, "more than your quests need")
    t:ok(v.reason:find("more than your quests need (2 kept, for your quest: Fish in a Bucket)", 1, true) ~= nil, "and says why: " .. tostring(v.reason))
end)

ns:Register("test", "selling: part of a stack is split off and sold, the rest stays", function(t)
    local V = ns.vendor
    local bags = { ["0:1"] = "fish" }
    local splits, used = {}, {}
    local function linkAt(bag, slot) return bags[bag .. ":" .. slot] end
    local function use(bag, slot) used[#used + 1] = bag .. ":" .. slot; bags[bag .. ":" .. slot] = nil end
    local function split(bag, slot, n) splits[#splits + 1] = { bag, slot, n }; bags["1:4"] = "fish"; return true, 1, 4 end
    local q = { items = { { bag = 0, slot = 1, link = "fish", split = 6 } }, i = 1, sold = {} }
    local what = V.Step(q, 100, linkAt, use, split)
    t:eq(what, "split", "first the spare 6 are split off")
    t:ok(splits[1] and splits[1][3] == 6, "6 of the stack, no more")
    t:eq(V.Step(q, 100.1, linkAt, use, split), "waiting", "then it gives the game a moment")
    t:eq(V.Step(q, 100 + V.SPLIT_SETTLE + 0.1, linkAt, use, split), "sent", "then sells the part")
    t:eq(used[1], "1:4", "from where it was set down, not the kept stack")
    t:ok(bags["0:1"] == "fish", "the kept 2 stay in their slot")
    t:eq(V.Step(q, 102, linkAt, use, split), "sold", "and it's gone")
    -- No room to split into: left alone, never the whole stack sold.
    local q2 = { items = { { bag = 0, slot = 1, link = "fish", split = 6 } }, i = 1, sold = {} }
    t:eq(V.Step(q2, 200, linkAt, use, function() return false end), "skipped", "no empty slot: skipped")
    t:eq(#used, 1, "and the kept stack wasn't sold")
end)

ns:Register("test", "auctions: the self-tests leave your post log alone, and the pairs they left go once", function(t)
    local PL, L = ns.postLog, ns.ledger
    local function n() local s = ns.db.postLog; return s and s.list and #s.list or 0 end
    local before = n()
    ns.tests.WithLedger({}, function()
        L.Posted(2589, "Linen Cloth", 20, 15, 120, 13)
        L.Posted(5370, "Bent Spoon", 1, 20000, 7, 37, "game")
        t:ok(ns.db.postLog and ns.db.postLog.list and #ns.db.postLog.list == 2, "the posts went to the stood-in log")
    end)
    t:eq(n(), before, "your own post log has none of them")
    -- The pairs already saved: both exactly as the tests made them, within a few seconds, unsold.
    local function linen(tm, o) local p = { id = 2589, name = "Linen Cloth", qty = 20, each = 15, src = "flow", dep = 120, sold = 0, back = 0, t = tm }; for k, v in pairs(o or {}) do p[k] = v end return p end
    local function spoon(tm, o) local p = { id = 5370, name = "Bent Spoon", qty = 1, each = 20000, src = "game", sold = 0, back = 0, t = tm }; for k, v in pairs(o or {}) do p[k] = v end return p end
    local real = { id = 4232, name = "Medium Hide", qty = 1, each = 393, src = "flow", t = 50 }
    local list = { real, linen(100), spoon(101), linen(500), spoon(9000), linen(700, { sold = 20 }), spoon(701), spoon(1000), linen(1001) }
    local gone = PL.DropTestPairs(list)
    t:eq(gone, 4, "two pairs went (one in each order)")
    t:eq(#list, 5, "five stay")
    t:ok(list[1] == real, "a real post stays")
    t:ok(list[2].t == 500 and list[3].t == 9000, "a lone Linen Cloth and a lone Bent Spoon (hours apart) stay")
    t:ok(list[4].sold == 20, "one that sold stays (it was real)")
    t:eq(PL.DropTestPairs({}), 0, "an empty log: nothing")
end)

-------------------------------------------------------------------------------
-- 26.51.45: professions read one way (bugs 9 to 13)
-------------------------------------------------------------------------------

ns:Register("test", "professions: the reminder card and Flow Improvements agree on the next tier", function(t)
    local P, SP = ns.professions, ns.skillPlan
    local money = function(c) return c .. "c" end
    local function skillOf(ranks) return function(n) local r = ranks[n]; if r then return r[1], r[2] end end end
    -- Cooking 200 of 225 at level 40: Artisan Cooking comes from a quest at 225, so not yet (the card said "train" here).
    local cook = { { name = "Cooking" } }
    local steps = P.NextSteps(cook, skillOf({ Cooking = { 200, 225 } }), 40, nil, nil, money)
    t:eq(#steps, 0, "Cooking 200 of 225: no card (the quest asks for 225)")
    local tier = SP.Tier("Cooking", 200, 225, 40)
    t:ok(tier and not tier.ready, "and Flow Improvements' rule says the same")
    steps = P.NextSteps(cook, skillOf({ Cooking = { 225, 225 } }), 40, nil, nil, money)
    t:ok(#steps == 1 and steps[1].text:find("from its quest", 1, true) ~= nil, "at 225: learn it from its quest: " .. tostring(steps[1] and steps[1].text))
    -- Expert Cooking is a book.
    steps = P.NextSteps(cook, skillOf({ Cooking = { 130, 150 } }), 25, nil, nil, money)
    t:ok(#steps == 1 and steps[1].text:find("Learn Expert Cooking from its book", 1, true) ~= nil, "Expert Cooking: its book: " .. tostring(steps[1] and steps[1].text))
    -- A trainer's tier carries its price: what the trainer said, else what's known for that tier.
    local seen = { cap = 75, level = 0, skill = 50, cost = 500 }
    steps = P.NextSteps({ { name = "Skinning" } }, skillOf({ Skinning = { 58, 75 } }), 12, function() return seen end, nil, money)
    t:ok(#steps == 1 and steps[1].text == "Train the next Skinning tier (58/75, 500c)" and steps[1].cost == 500,
        "the trainer's word and its price: " .. tostring(steps[1] and steps[1].text))
    steps = P.NextSteps({ { name = "Mining" } }, skillOf({ Mining = { 60, 75 } }), 12, nil, function() return 500 end, money)
    t:ok(#steps == 1 and steps[1].text:find("500c", 1, true) ~= nil, "not read yet: the price known for that tier")
    -- The two answer alike, profession by profession.
    for _, c in ipairs({ { "Cooking", 200, 225, 40 }, { "Skinning", 58, 75, 12 }, { "Fishing", 125, 150, 20 }, { "Mining", 130, 150, 15 } }) do
        local ready = P.TierReady(c[1], c[2], c[3], c[4], nil)
        local tr = SP.Tier(c[1], c[2], c[3], c[4], nil)
        t:eq(ready, tr ~= nil and tr.ready == true, c[1] .. " " .. c[2] .. "/" .. c[3] .. ": one answer")
    end
end)

ns:Register("test", "professions: one reader of the open window, never the base profession beside a line reader", function(t)
    local R = ns.recipes
    local function line(name, rank) return function() return name, rank end end
    local function base(name) return function() return { professionName = name, skillLevel = 90 } end end
    t:eq((R.OpenOf(line("First Aid", 120), nil, base("Cooking"))), "First Aid", "the window's own line")
    t:eq((R.OpenOf(nil, line("First Aid"), base("Cooking"))), "First Aid", "the trade skill UI's line")
    t:eq((R.OpenOf(line("UNKNOWN"), nil, base("Cooking"))), nil, "a line reader that says nothing: not the base profession (it said Cooking with First Aid open)")
    t:eq((R.OpenOf(nil, line(""), base("Cooking"))), nil, "the same for the trade skill UI's")
    local name, rank = R.OpenOf(nil, nil, base("Cooking"))
    t:ok(name == "Cooking" and rank == 90, "no line reader at all: the base profession")
    t:eq((R.OpenOf(function() error("closed") end, nil, nil)), nil, "a reader that fails: nothing")
    t:eq((R.OpenOf(nil, nil, nil)), nil, "nothing to ask: nothing")
    t:ok(pcall(R.OpenName), "the game's own readers can be asked")
    t:ok(pcall(ns.craftHint.OpenProfession), "and the craft panel's goes through it")
end)

ns:Register("test", "professions: a trainer's skill asked for, in either shape the game answers", function(t)
    local RS = ns.recipeSources
    t:eq(RS.Service(nil, nil, nil, "Skinning", 50).skill, 50, "(the skill's name, the rank)")
    t:eq(RS.Service(nil, nil, nil, 50, nil).skill, 50, "the rank alone (it read as asking for nothing)")
    t:eq(RS.Service(nil, nil, nil, nil, nil).skill, nil, "nothing: nothing")
    t:ok(pcall(ns.trainer and ns.trainer.ReadTier or function() end), "reading a trainer that isn't open does nothing")
end)

ns:Register("test", "bank: every reader counts the bank the one way (what Flow saw, or what the game says)", function(t)
    local SP, XB = ns.skillPlan, ns.xpBonus
    local ID = 987650501
    with(ns.db, "bank", { items = { [ID] = 2 } }, function()
        with(ns.api, "ItemCount", function(_, withBank) return withBank and 9 or 3 end, function()
            with(ns.api, "Count", function() return 3 end, function()
                t:eq(SP.BankCount(ID), 6, "the game counts 9 with the bank, 3 in your bags: 6 banked (Flow saw 2)")
                t:eq(XB.BankCount(ID), 6, "Well Fed food counts the same")
            end)
        end)
    end)
end)

ns:Register("test", "professions: the craft key lights only for what Flow Batch can make", function(t)
    local X, B = ns.actions, ns.craftBatch
    local bags = { [2672] = 3 }
    local n = function(id) return bags[id] or 0 end
    local partial = { ["Charred Wolf Meat"] = { reagents = { [2672] = 1 }, partial = true } }
    t:eq(B.CanMake(partial["Charred Wolf Meat"], n), 0, "Flow Batch: a recipe read in part counts 0")
    t:ok(not X.CanMakeWith(partial, n), "so the key doesn't open Cooking for it")
    local whole = { ["Charred Wolf Meat"] = { reagents = { [2672] = 1 } } }
    t:ok(X.CanMakeWith(whole, n) and B.CanMake(whole["Charred Wolf Meat"], n) == 3, "read whole: both say yes")
end)

-------------------------------------------------------------------------------
-- 26.51.46: escorts, new ranks on your bars, where you stand (bugs 5, 6, 7, 14)
-------------------------------------------------------------------------------

ns:Register("test", "escorts: a caravan's attackers are kept, the escorts read by either rule from the shared log", function(t)
    local EF = ns.escortFoes
    local raws = {
        [101] = { triggerEnd = { "Travel with the caravan to Ratchet" } },   -- a caravan: the quest data's words
        [102] = { triggerEnd = { "Kill things" } },
    }
    local log = {
        { id = 101, objectives = { { text = "Caravan safely delivered", finished = false } } },
        { id = 102, objectives = { { text = "Escort Gilthares Firebough back to Ratchet", finished = false } } },
        { id = 103, objectives = { { text = "Caravan Raider slain: 0/8", finished = false } } },
        { id = 104, complete = true, objectives = { { text = "Escort someone", finished = true } } },
        { id = 105, failed = true, objectives = { { text = "Escort someone", finished = false } } },
    }
    local ids = EF.EscortsIn(log, function(id) return raws[id] end)
    local set = {}
    for _, id in ipairs(ids) do set[id] = true end
    t:ok(set[101], "the caravan (its quest data says so): kept now (the objective's words alone missed it)")
    t:ok(set[102], "an escort by its objective's words, as before")
    t:ok(not set[103], "a kill quest about caravan raiders isn't one")
    t:ok(not set[104] and not set[105], "a done or failed one isn't to do")
    t:eq(#EF.EscortsIn(nil, nil), 0, "no log: none")
    t:ok(pcall(EF.ActiveEscorts), "the escorts in your log are read through the shared reader")
end)

ns:Register("test", "spells: a new rank on your bars is the best one in your spellbook, not the one the name gives", function(t)
    local NS = ns.newSpell
    local book = { Regrowth = { id = 8941, n = 4 } }
    t:eq(NS.TopId("Regrowth", 8938, book), 8941, "the name gave Rank 2 (8938): the bar gets Rank 4 (8941)")
    t:eq(NS.TopId("Attack", 6603, book), 6603, "a spell with no ranks: the name's own")
    t:eq(NS.TopId("Regrowth", 8938, nil), 8938, "no spellbook read: the name's own, as before")
end)

ns:Register("test", "api: the shape of the player's map position is said in the diagnostics", function(t)
    local A = ns.api
    t:eq(A.PosShape(nil), "nothing", "none")
    t:eq(A.PosShape({ GetXY = function() return 0.5, 0.5 end, x = 0.5, y = 0.5 }), "a vector (GetXY)", "a vector")
    t:eq(A.PosShape({ x = 0.5, y = 0.4 }), "a plain table (no GetXY)", "a plain table")
    t:eq(A.PosShape(5), "something else", "anything else")
    t:ok(pcall(A.PlayerMapPos), "the game can be asked")
    t:ok(pcall(A.PosShape, A.PlayerMapPos()), "and its answer named: " .. tostring(A.PosShape(A.PlayerMapPos())))
end)
