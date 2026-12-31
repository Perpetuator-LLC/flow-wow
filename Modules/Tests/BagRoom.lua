-- Self-tests for what costs least to drop when your bags are nearly full (26.53.82, Items/BagRoom.lua): which stacks, what
-- each is worth, when it's worked out, the amber x and its tooltip. Same harness as Modules/Tests.lua.
-- Bags, prices and verdicts are made up; only Flow's own functions are stood in for.

local _, ns = ...

-- Flow's own functions stood in for while fn runs, then put back.
local function swaps(list, fn)
    local was = {}
    for i, s in ipairs(list) do was[i] = s[1][s[2]]; s[1][s[2]] = s[3] end
    local ok, err = pcall(fn)
    for i = #list, 1, -1 do list[i][1][list[i][2]] = was[i] end
    if not ok then error(err, 0) end
end
local function linkOf(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::42:::::|h[" .. name .. "]|h|r" end

-- Your bags, made up: slots = { { id, name, n, action, sell (a vendor's, each), ah (the listing), ask (Flow Auctions' price),
-- usual, quality, class, bound, bag, v = more of the verdict, gear, sets } }, one bag slot after another.
-- o: { free, fight, warmed, kept, special = { [bag] = true }, gaveUp = { [id] = true }, yours = { [id] = {} } }
local function bags(slots, o, fn)
    o = o or {}
    local D, P, LR, G = ns.disposition, ns.posting, ns.lootRoom, ns.gear
    local at, looks = {}, { n = 0 }
    for i, s in ipairs(slots) do
        s.bag, s.slot, s.link = s.bag or 0, i, linkOf(s.id, s.name)
        s.verdict = { action = s.action, reason = "made up", rule = "test",
            item = { id = s.id, name = s.name, link = s.link, sellPrice = s.sell or 0, quality = s.quality or 1, classID = s.class or 7, bound = s.bound or false, gear = s.gear } }
        for k, x in pairs(s.v or {}) do s.verdict[k] = x end
        at[s.bag .. ":" .. i] = s
    end
    local function byId(id) for _, s in ipairs(slots) do if s.id == id then return s end end end
    local function verdict(_, bag, slot) local s = at[bag .. ":" .. slot]; return s and not s.undecided and s.verdict or nil end
    swaps({
        { D, "EachBagItem", function(_, each) looks.n = looks.n + 1; for _, s in ipairs(slots) do if s.n ~= 0 then each(s.bag, s.slot, s.link) end end end },
        { D, "Cached", verdict }, { D, "Decide", verdict },
        { D, "AuctionQuote", function(_, link) local s = byId(tonumber(link:match("item:(%d+)"))); return s and s.ah, nil, true end },
        { D, "VendorPays", function(_, price) return price end },
        { D, "KindOf", function() return "Trade Goods" end },
        { D, "Warmed", function() return o.warmed ~= false end },
        { P, "Cut", function() return 0.15 end }, { P, "AllowCopper", function() return true end },
        { P, "GaveUp", function(id) return o.gaveUp and o.gaveUp[id] or false end },
        { P, "Yours", function(id) return o.yours and o.yours[id] or nil end },
        { P, "UsualOf", function(r) return byId(r.id).usual end },
        { P, "RowOf", function(r)
            local s = byId(r.id)
            if not s.ask then return nil, nil, { id = r.id } end
            return { each = s.ask, have = r.count, count = 1, vendor = r.sell }
        end },
        { LR, "Kept", function() return o.kept or {} end },
        { LR, "FreeIn", function(bag) return 0, o.special and o.special[bag] or false end },
        { G.sets, "RolesContaining", function(_, link) return byId(tonumber(link:match("item:(%d+)"))).sets or {} end },
        { ns.bagRoom, "CountAt", function(bag, slot) local s = at[bag .. ":" .. slot]; if s and s.unread then return nil end return s and (s.n or 1) end },
        { ns.bagBorder, "FreeNow", function() return o.free or 2 end },
        { ns.export, "BagsFree", function() return o.free or 2 end },
        { ns, "InFight", function() return o.fight == true end },
    }, function() fn(looks, at) end)
end
local function names(list)
    local out = {}
    for i, it in ipairs(list) do out[i] = it.name end
    return table.concat(out, ", ")
end

ns:Register("test", "bag room: a stack is judged whole: 20 at 10 silver each is 2 gold and never marked", function(t)
    local BR = ns.bagRoom
    bags({
        { id = 990201, name = "Dear pile", n = 20, action = "sell", sell = 1000 },
        { id = 990202, name = "One of it", n = 1, action = "sell", sell = 1000 },
        { id = 990203, name = "Cheap pile", n = 20, action = "sell", sell = 7 },
        { id = 990204, name = "A copper over", n = 1, action = "sell", sell = 1001 },
    }, nil, function()
        local list = BR.Judge()
        t:eq(names(list), "Cheap pile, One of it", "10 silver for the whole stack at most, the cheapest first")
        t:eq(list[1].worth, 140, "20 at 7c: 1s 40c")
        t:ok(list[1].first and not list[2].first, "one to drop first")
    end)
    t:eq(BR.MAX_WORTH, 1000, "10 silver")
end)

ns:Register("test", "bag room: the better of a vendor and the auction house after its cut, never by one hopeful listing", function(t)
    local BR = ns.bagRoom
    local function worth(s, o)
        s.id, s.name = 990210, "Thing"
        local got
        bags({ s }, o, function() local it = BR.Judge()[1]; got = it and math.floor(it.worth + 0.5) end)
        return got
    end
    t:eq(worth({ n = 2, action = "ah", sell = 100, ah = 420, ask = 400 }), 680, "2 asked at 4s: less the house's 15%")
    t:eq(worth({ n = 1, action = "ah", sell = 5, ah = 90000, ask = 89000, usual = 200 }), 170, "listed at 9g by one hopeful seller, usually 2s: 2s")
    t:eq(worth({ n = 1, action = "ah", sell = 300, ah = 320, ask = 310 }), 300, "never under a vendor's")
    t:eq(worth({ n = 10, action = "sell", sell = 10, ah = 30 }), 255, "for a vendor, but the auction house has it for more: that")
    t:eq(worth({ n = 20, action = "sell", sell = 10, ah = 90 }), nil, "and 20 of those are over 10 silver there: not marked")
    t:eq(worth({ n = 20, action = "sell", sell = 10, ah = 90 }, { gaveUp = { [990210] = true } }), 200, "it kept coming back unsold: a vendor's price")
    t:eq(worth({ n = 1, action = "sell", quality = 0, sell = 42, ah = 50000 }), 42, "a grey thing listed at 5g: nobody buys it, a vendor's price")
    t:eq(worth({ n = 1, action = "sell", bound = true, sell = 42, ah = 50000 }), 42, "soulbound: a vendor's price")
end)

ns:Register("test", "bag room: a thing with no known price isn't cheap, it's unknown", function(t)
    local BR = ns.bagRoom
    bags({
        { id = 990221, name = "Not looked up yet", action = "ah", sell = 5 },
        { id = 990222, name = "No price at all", action = "sell", sell = 0 },
        { id = 990223, name = "Green, never seen listed", action = "sell", sell = 200, quality = 2, class = 4 },
        { id = 990224, name = "Recipe, never seen listed", action = "sell", sell = 200, class = 9 },
        { id = 990225, name = "Count not readable", action = "sell", sell = 5, unread = true },
        { id = 990226, name = "No verdict yet", action = "sell", sell = 5, undecided = true },
        { id = 990227, name = "Soulbound green", action = "sell", sell = 200, quality = 2, class = 4, bound = true },
        { id = 990228, name = "Plain meat, never listed", action = "sell", sell = 6 },
    }, nil, function()
        local list, unsure = BR.Judge()
        t:eq(names(list), "Plain meat, never listed, Soulbound green", "only what a vendor's price settles")
        t:eq(unsure, 1, "the one still to decide is counted, not decided")
    end)
end)

ns:Register("test", "bag room: never a quest item, or anything Flow or you keep, wear in a set or sell yourself", function(t)
    local BR = ns.bagRoom
    local up = { canUse = true, diffs = { cat = 3 } }
    bags({
        { id = 990231, name = "Kept", action = "keep", sell = 5 },
        { id = 990232, name = "To wear", action = "equip", sell = 5 },
        { id = 990233, name = "To disenchant", action = "de", sell = 5 },
        { id = 990234, name = "Quest item", action = "sell", sell = 5, class = 12 },
        { id = 990235, name = "You keep it, or bought it back", action = "sell", sell = 5 },
        { id = 990236, name = "You sell it there", action = "ah", sell = 5, ask = 20, v = { listed = true } },
        { id = 990237, name = "Bought to resell", action = "ah", sell = 5, ask = 20, v = { resale = true } },
        { id = 990238, name = "Your price", action = "ah", sell = 5, ask = 20 },
        { id = 990239, name = "In a set", action = "sell", sell = 5, class = 4, gear = { canUse = true, diffs = {} }, sets = { "bear" } },
        { id = 990240, name = "Soulbound upgrade", action = "sell", sell = 5, class = 4, bound = true, gear = up },
        { id = 990241, name = "Part of it kept", n = 8, action = "ah", sell = 5, ask = 20, v = { spare = 3 } },
        { id = 990242, name = "Arrows' bag", action = "sell", sell = 5, bag = 3 },
        { id = 990243, name = "Junk", action = "sell", sell = 5, quality = 0 },
    }, { kept = { [990235] = true }, yours = { [990238] = { each = 40 } }, special = { [3] = true } }, function()
        t:eq(names((BR.Judge())), "Junk", "only the junk")
    end)
end)

ns:Register("test", "bag room: outgrown food goes, with a Well Fed bonus too; the food Flow keeps for you doesn't", function(t)
    local OF, D, BS, BR = ns.oneFood, ns.disposition, ns.bagSweep, ns.bagRoom
    local shank = { id = 990251, name = "Shank", kind = "food", power = 1054, level = 35, count = 9 }
    local kabob = { id = 990252, name = "Kabob", kind = "food", power = 294, level = 5, count = 10, fed = true, score = 2, gain = { Stamina = 2 } }
    local bread = { id = 990253, name = "Bread", kind = "food", power = 552, level = 25, count = 3 }
    local o = { level = 42, xp = true }
    local c = OF.Choose({ shank, kabob, bread }, o)
    local function sale(ah, vendor) return function(what) return D.AuctionOrVendor(ah, vendor, what, true, nil, 0.15, {}) end end
    local slots = {}
    for i, x in ipairs({ { shank, 50, 50 }, { kabob, 30, 10 }, { bread, 50, 50 } }) do
        local e = x[1]
        local what, why = OF.Say(e, c, o)
        local v = what == "go" and BS.Goes({ sellPrice = x[3], bound = false }, why, sale(x[2], x[3])) or BS.KeepVerdict(e)
        slots[i] = { id = e.id, name = e.name, n = e.count, action = v.action, sell = x[3], ah = x[2], class = 0 }
    end
    t:eq(slots[1].action, "keep", "the food Flow keeps: kept")
    t:eq(slots[2].action, "sell", "food with a Well Fed bonus Flow doesn't keep: sold")
    local drink = BS.KeepVerdict({ kind = "drink", stack = 20, power = 2394 })
    slots[4] = { id = 990254, name = "Juice", n = 3, action = drink.action, sell = 100, class = 0 }
    bags(slots, nil, function() t:eq(names((BR.Judge())), "Bread, Kabob", "both go, the cheapest first; your food and drink aren't marked") end)
end)

ns:Register("test", "bag room: what has the red X goes first and gets no second one", function(t)
    local BR, B = ns.bagRoom, ns.bagIcons
    bags({
        { id = 990261, name = "Junk", action = "sell", sell = 5, quality = 0 },
        { id = 990262, name = "Useless", action = "keep", sell = 0, v = { destroy = true } },
    }, nil, function(_, at)
        BR.Take((BR.Judge()))
        t:eq(names(BR.list), "Useless, Junk", "the one marked to destroy first")
        t:ok(not BR.list[1].first and not BR.list[2].first, "with a red X in the bags no amber one is the first")
        t:eq(BR.MarkAt(0, 2, 990262), nil, "the red X stands alone")
        local pick = B.PickMarks(B.MarkList(), { v = at["0:2"].verdict, id = 990262, bag = 0, slot = 2 })
        t:ok(pick.action == "destroy" and pick.drop == nil, "in the corner: the red one, no amber one beside it")
        t:ok(BR.Line(BR.list, 2):find("Useless (worth nothing), Junk (5c)", 1, true) ~= nil, "Flow Improvements names the same, in the same order")
    end)
end)

ns:Register("test", "bag room: worked out only when nearly full, after a fight, once the verdicts are in", function(t)
    local BR = ns.bagRoom
    local slots = { { id = 990271, name = "Junk", action = "sell", sell = 5, quality = 0 } }
    local todo = {}
    local function later(_, go) todo[#todo + 1] = go end
    bags(slots, { free = BR.TIGHT + 1 }, function(looks)
        t:eq(BR.Weigh(later), "room", "5 free: nothing to say")
        t:ok(looks.n == 0 and #todo == 0, "and your bags weren't gone through")
    end)
    bags(slots, { free = BR.TIGHT, fight = true }, function(looks)
        t:eq(BR.Weigh(later), "fight", "in a fight: after it")
        t:eq(looks.n, 0, "nothing looked at")
    end)
    bags(slots, { free = BR.TIGHT, warmed = false }, function(looks)
        t:eq(BR.Weigh(later), "wait", "verdicts still to come: after them")
        t:eq(looks.n, 0, "nothing decided for it")
    end)
    bags(slots, { free = BR.TIGHT }, function(looks)
        local job = BR.Weigh(later)
        t:eq(#todo, 1, "4 free: one job, in Flow's one line")
        todo[1]()
        t:ok(job.over and looks.n == 1, "your bags gone through once")
        t:eq(names(BR.list), "Junk", "and the list is there")
        t:ok(BR.MarkAt(0, 1, 990271) ~= nil, "it's marked")
        t:eq(BR.MarkAt(0, 1, 990272), nil, "something else in that slot since: not marked")
        slots[1].n = 3
        t:eq(BR.MarkAt(0, 1, 990271), nil, "more of it in that slot since: not marked")
        slots[1].n = 1
        t:ok(not BR.Take((BR.Judge())), "the same list again: no repaint")
    end)
    bags(slots, { free = BR.TIGHT + 1 }, function()
        t:eq(BR.MarkAt(0, 1, 990271), nil, "room again: no mark at once")
        BR.Weigh(later)
        t:eq(#BR.list, 0, "and the list is empty")
    end)
end)

ns:Register("test", "bag room: only the free slots a drop can go in are counted", function(t)
    local LR = ns.lootRoom
    swaps({ { LR, "FreeIn", function(bag) return bag == 0 and 1 or bag == 1 and 2 or bag == 2 and 12 or nil, bag == 2 end } }, function()
        t:eq(LR.Free(true), 3, "the herb bag's 12 don't count")
        t:eq(ns.export.BagsFree(), 3, "nor for Flow's bag room, Flow Banker and Flow Seller")
        t:eq(LR.Free(), 15, "all of them, when all are asked for")
    end)
end)

ns:Register("test", "click: the amber x in your bags, and pointing at it says what the stack is worth", function(t)
    local BR, B, IT = ns.bagRoom, ns.bagIcons, ns.itemTip
    local slots = {
        { id = 990281, name = "Cheapest", n = 5, action = "sell", sell = 20, quality = 0 },
        { id = 990282, name = "Hide", n = 1, action = "ah", sell = 100, ah = 420, ask = 400 },
        { id = 990283, name = "Fang", n = 20, action = "sell", sell = 1000 },
        { id = 990283, name = "Fang", n = 1, action = "sell", sell = 900 },
    }
    local was = ns.db.bags.enabled
    ns.db.bags.enabled = true
    local host = CreateFrame("Frame", nil, UIParent)
    local ok, err = pcall(bags, slots, nil, function(_, at)
        BR.Take((BR.Judge()))
        local function button(i)
            local b = CreateFrame("Frame", nil, host)
            b:SetSize(37, 37)
            b:SetPoint("CENTER", (i - 2) * 40, 0)
            local m, s = B._Marks(b), at["0:" .. i]
            m.bag, m.slot = 0, i
            B.ShowMarks(m, { v = s.verdict, id = s.id, bag = 0, slot = i })
            return b, m.marks
        end
        local first, m1 = button(1)
        local hide, m2 = button(2)
        local pile, m3 = button(3)
        local _, m4 = button(4)
        t:ok(m1.drop:IsShown() and m1.sell:IsShown() and not m1.destroy:IsShown(), "the cheapest: the x beside its coin, and no red X")
        t:ok(m1.drop.text:GetText() == "X" and m1.drop.edge:IsShown(), "it's the one in a box")
        t:ok(m2.drop:IsShown() and m2.drop.text:GetText() == "x" and not m2.drop.edge:IsShown(), "another: a small x, no box")
        t:ok(m2.ah:IsShown() or m2.ahLetters:IsShown(), "beside the auction house's mark")
        t:ok(not m3.drop:IsShown() and m3.sell:IsShown(), "20 worth 2 gold: the coin alone")
        t:ok(m4.drop:IsShown(), "one of the same thing in another slot: the x")
        -- What the mouse over each says.
        local function tip(b, i)
            GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            t:runs("the tooltip is filled", IT.Fill, GameTooltip, slots[i].link, false)
            local out = {}
            for n = 1, GameTooltip:NumLines() do out[n] = _G["GameTooltipTextLeft" .. n]:GetText() or "" end
            GameTooltip:Hide()
            return table.concat(out, "\n")
        end
        t:ok(tip(first, 1):find("Worth 1s in all: drop this first if you need the room", 1, true) ~= nil, "the first: what the stack is worth, and to drop it first")
        t:ok(tip(hide, 2):find("Worth 3.4s: it can go if you need the room", 1, true) ~= nil, "another: it can go")
        t:ok(not tip(pile, 3):find("if you need the room", 1, true), "the pile worth 2 gold says nothing of the kind, though one of it lies in another slot")
    end)
    ns.db.bags.enabled = was
    host:Hide()
    if not ok then error(err, 0) end
end)

ns:Register("test", "bag room: the x leaves the other marks readable", function(t)
    local BR, B = ns.bagRoom, ns.bagIcons
    local x, y = BR.MarkSpot({ action = "sell" })
    local coin, ah = ns:Get("bagMark", "sell"), ns:Get("bagMark", "ah")
    t:ok(x >= coin.x + 14 and x >= ah.x + 15, "right of the coin and of the auctioneer's mark")
    t:ok(x + 12 <= 37 + B.CORNER.kind.x - 14, "left of what's in the other corner")
    t:eq(y, ns:Get("bagMark", "destroy").y, "as high as the red X")
    t:ok(BR.MarkSpot({ action = "ah" }, true) > x, "the letters AH are wider: further along")
    t:ok(select(2, BR.MarkSpot({ action = "ah", boe = true })) < 0, "with BoE in the other corner: under the auctioneer's mark")
end)
