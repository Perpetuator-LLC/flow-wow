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
            t:ok(store.myPoint[1] == "TOPLEFT" and store.myPoint[3] == 11, "the drag's place is kept under its own name")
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
        t:ok(line:find("give up about 1s 90c", 1, true) ~= nil or line:find("190", 1, true) ~= nil, "what you'd give up at 15%: " .. line)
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
