-- Self-tests for an upgrade you'd rather sell (Modules/Items/SellNotWear.lua, 26.52.76): the choice "Sell it, don't
-- wear it" on every part of Flow that puts gear on or sells it, and the question before a pricey upgrade is worn.
-- "I have this ring ... which is a really nice upgrade, but it also says it's going to sell for 16 gold ... I
-- don't really want to equip it. I don't have a great way to hide it."
-- Same harness as Modules/Tests.lua. Your bags, your choices and your gear are stood in for (Flow's own functions
-- only) and put back.

local _, ns = ...
local with = ns.tests.With
local D, SN = ns.disposition, ns.sellNotWear

local RING, STAFF, SHIELD = 999701, 999702, 999703
local function linkOf(id, name) return "|cff1eff00|Hitem:" .. id .. "::::::::|h[" .. name .. "]|h|r" end

-- A bag with one thing in it. o: { id, name, loc, bound, price, at, vendor, diff, units, saving, item (more fields) }
local function bag(o, fn)
    local link = linkOf(o.id or RING, o.name or "Test Ring")
    o.link = link
    local function gear()
        local diffs = {}
        for _, r in ipairs(ns.gear.ROLES) do diffs[r] = o.diff or 11.5 end
        diffs[ns:LevelingRole()] = o.diff or 11.5
        return { canUse = o.canUse ~= false, needsTraining = o.needsTraining, subclassID = 1, skill = "Test", diffs = diffs,
            scores = { dps = 900, heal = 900, tank = 900 },
            item = { link = link, equipLoc = o.loc or "INVTYPE_FINGER", slots = o.slots or { 11, 12 }, minLevel = 1, stats = {} } }
    end
    local list = {
        { D, "EachBagItem", function(_, each) if not o.gone then each(4, 901, link) end end },
        { D, "IsBound", function() return o.bound end },
        { D, "Describe", function() return { bag = 4, slot = 901, link = link, id = o.id or RING, name = o.name or "Test Ring", quality = 3,
            minLevel = 1, sellPrice = o.vendor or 5000, classID = 4, subclassID = 0, bound = o.bound, gear = gear() } end },
        { D, "AuctionQuote", function() return o.price, o.price and (o.at or time() - 3600) or nil, true end },
        { ns.gear, "Compare", gear },
        { ns.gear, "Weigh", gear },
        { ns.gear, "CompareLink", function() return nil end },
        { ns.gear, "WornLink", function() return nil end },
        { ns.auctionBook, "Cheapest", function() return { [o.id or RING] = o.units and { u = o.units } or nil } end },
        { SN, "Saving", function() return o.saving or false end },
        { SN, "CanChoose", function() return o.bound == false end },
        { ns.advisor, "Refresh", function() end },
        { ns.nav, "RequestCollect", function() end },
        { ns.posting, "GaveUp", function() if o.gaveUp then return true, "didn't sell at auction 10 time(s)" end return false end },
        { ns.actions, "SwapLoop", function() return false end },
        { ns.db.sell, "mine", {} }, { ns.db.sell, "listed", {} }, { ns.db.sell, "never", {} }, { ns.db.sell, "askWear", nil },
    }
    local function nest(k)
        if not list[k] then
            D:Invalidate(); SN.ForgetRows()
            return fn(o)
        end
        with(list[k][1], list[k][2], list[k][3], function() nest(k + 1) end)
    end
    local ok, err = pcall(nest, 1)
    SN.ForgetRows()
    D:Invalidate()
    ns.actions.ForgetUpgrades()
    if not ok then error(err, 0) end
end
local function verdict(o) return D:Decide(4, 901, o.link) or {} end
local function advice(key) return ns:Get("advisor", key).check() end

ns:Register("test", "sell not wear: a listing's price counts as half when it's the only one, or old", function(t)
    local now = 5000000
    local w = SN.Weigh({ price = 160000, at = now - 60, units = 9, vendor = 5000 }, 0.05, now)
    t:near(w.net, 160000 * 0.95 - 1000, 1, "16g: what a sale leaves after the cut and the deposit")
    t:ok(w.counts == w.net and w.note == nil, "several listed, just seen: counts whole")
    w = SN.Weigh({ price = 160000, at = now - 60, units = 1, vendor = 5000 }, 0.05, now)
    t:ok(w.counts == w.net / 2 and w.note == "one listing only", "the only one listed: half")
    w = SN.Weigh({ price = 160000, at = now - 8 * 86400, vendor = 5000 }, 0.05, now)
    t:ok(w.counts == w.net / 2 and w.note == "an old price", "eight days old: half")
    t:eq(SN.Weigh({ price = 5200, vendor = 5000 }, 0.05, now), nil, "no better than a vendor: nothing to ask about")
    t:eq(SN.Weigh({ vendor = 5000 }, 0.05, now), nil, "no price: nothing")
    t:ok(SN.Asks(true, false, w, SN.Need(false)), "16g, old, not bound: asked")
    t:ok(not SN.Asks(true, true, w, SN.Need(false)), "soulbound: never")
    t:ok(not SN.Asks(true, nil, w, SN.Need(false)), "not known if it's bound: not asked")
    t:ok(not SN.Asks(false, false, w, SN.Need(false)), "the setting off: never")
    t:ok(SN.Need(true) < SN.Need(false), "saving for riding: asked sooner")
    t:eq(SN.AboutText({ price = 163456 }), "about 16g at the auction house", "in whole gold from 10g up")
    t:eq(SN.AboutText({ price = 163456, note = "one listing only" }), "about 16g at the auction house (one listing only)", "with its doubt")
end)

ns:Register("test", "sell not wear: an upgrade worth real gold waits for you; the Flow key doesn't put it on", function(t)
    bag({ bound = false, price = 160000 }, function(o)
        local v = verdict(o)
        t:ok(v.action == "keep" and v.held ~= nil, "a 16g ring: kept, asked about (got " .. tostring(v.action) .. ": " .. tostring(v.reason) .. ")")
        t:eq(#ns.actions.FindUpgrades(), 0, "the Flow key has nothing to put on")
        local on, stay = ns.keepSets.Plan(ns:LevelingRole())
        t:ok(#on == 0 and #stay == 1 and stay[1].why == "ask" and stay[1].worth ~= nil, "nor does a gear set take it: it stays, and why is known")
        t:eq(#advice("gear"), 0, "Flow Improvements doesn't say Equip")
        local rows = advice("sellOrWear")
        t:eq(#rows, 1, "it asks, in one row")
        t:ok(rows[1] and rows[1].text:find("Test Ring", 1, true) and rows[1].text:find("+12", 1, true) and rows[1].text:find("or about 16g at the auction house", 1, true),
            "its gain and its price: " .. tostring(rows[1] and rows[1].text))
        local junk, proposed, _, _, room = ns.vendor:Candidates()
        t:eq(#junk + #proposed + #room, 0, "no vendor gets it")
        t:eq((ns.banker.Banks({ id = RING, action = "keep", rule = v.rule, kind = "Armor: Miscellaneous" })), false, "nor the bank")
    end)
    bag({ bound = true, price = 160000 }, function(o)
        t:eq(#ns.keepSets.Wants(ns:LevelingRole()), 1, "the same ring already bound: a gear set takes it")
        t:eq(verdict(o).action, "equip", "the same ring already bound: put on, as before")
        t:eq(#ns.actions.FindUpgrades(), 1, "by the Flow key")
    end)
    bag({ bound = false, price = 20000 }, function(o) t:eq(verdict(o).action, "equip", "2g to list: put on") end)
    bag({ bound = false, price = 30000, saving = true }, function(o) t:eq(verdict(o).action, "keep", "3g while you save for riding: asked") end)
    bag({ bound = false, price = 60000, units = 1 }, function(o) t:eq(verdict(o).action, "equip", "6g on one listing: not trusted, put on") end)
    bag({ bound = false }, function(o) t:eq(verdict(o).action, "equip", "no price seen: put on") end)
    bag({ bound = false, price = 160000 }, function(o)
        ns.db.sell.askWear = false
        D:Invalidate()
        t:eq(verdict(o).action, "equip", "the setting off: put on")
    end)
end)

ns:Register("test", "sell not wear: what you chose to sell is never put on, suggested or sold to a vendor", function(t)
    for _, price in ipairs({ 160000, 8000, false }) do   -- (whatever it fetches, or no price yet)
        bag({ bound = false, price = price or nil }, function(o)
            local name = price and ns.Money(price) or "no price"
            t:ok(SN.Choose(RING, "list", "Test Ring", true), name .. ": chosen")
            local v = verdict(o)
            t:ok(v.action == "ah" and v.listed, name .. ": to the auction house (got " .. tostring(v.action) .. ")")
            t:eq(#ns.actions.FindUpgrades(), 0, name .. ": the Flow key never offers it")
            t:eq(#advice("gear"), 0, name .. ": Flow Improvements never says Equip")
            t:eq(#ns.keepSets.Wants(ns:LevelingRole()), 0, name .. ": no gear set takes it")
            local junk, proposed, _, _, room = ns.vendor:Candidates()
            t:eq(#junk + #proposed + #room, 0, name .. ": no vendor gets it")
            local rows = D:Inventory()
            local stacks, chosen = ns.posting.ToList(rows, true)
            t:ok(stacks == 1 and chosen == 1, name .. ": it's to list")
            t:eq(ns.posting.WorthTrip(stacks, 30, nil, chosen), "worth", name .. ": and worth the auction house on your way")
            t:ok(SN.Choose(RING, "wear", "Test Ring", true), name .. ": wear it after all")
            t:eq(verdict(o).action, "equip", name .. ": put on, whatever its price")
            t:eq(#ns.actions.FindUpgrades(), 1, name .. ": the Flow key offers it again")
        end)
    end
    bag({ bound = true, price = 160000 }, function(o)
        SN.Choose(RING, "list", "Test Ring", true)
        t:eq(verdict(o).action, "equip", "a soulbound one can't be listed: the usual rules")
    end)
    bag({ bound = false, price = 160000, gaveUp = true }, function(o)
        SN.Choose(RING, "list", "Test Ring", true)
        local v = verdict(o)
        t:ok(v.action == "keep" and v.gaveUp, "it kept coming back unsold: kept and said, not vendored")
        t:eq(#advice("sellOrWear"), 1, "with its row to choose again")
    end)
end)

ns:Register("test", "sell not wear: a weapon you sell isn't what goes on after fishing, nor a partner for another", function(t)
    bag({ id = STAFF, name = "Test Staff", loc = "INVTYPE_WEAPON", bound = false, price = 160000 }, function(o)
        SN.Choose(STAFF, "list", "Test Staff", true)
        t:eq(SN.NotToWear(4, 901, o.link), "yours", "not to be worn: your choice")
        local G = ns.gear
        with(G, "Describe", function() return { equipLoc = "INVTYPE_WEAPON", minLevel = 1, stats = {} } end, function()
        with(G, "Score", function() return { [ns:LevelingRole()] = 50 } end, function()
        with(G, "CanUse", function() return true end, function()
            local X = ns.actions
            X.ForgetBest()
            t:eq(X.BestWeapon(), nil, "not the weapon back on after fishing")
            G.ForgetPartners()
            t:eq((G:BestPartner({ equipLoc = "INVTYPE_SHIELD" }, ns:LevelingRole())), nil, "not a shield's partner")
            SN.Choose(STAFF, "wear", "Test Staff", true)
            X.ForgetBest()
            t:eq(X.BestWeapon(), STAFF, "wear it after all: it may")
            G.ForgetPartners()
            t:eq((G:BestPartner({ equipLoc = "INVTYPE_SHIELD" }, ns:LevelingRole())), 50, "and count as a partner")
            X.ForgetBest(); G.ForgetPartners()
        end) end) end)
    end)
    bag({ id = SHIELD, name = "Test Shield", bound = false, price = 160000, needsTraining = true, canUse = false }, function()
        t:ok(next(ns.weaponSkills.Wanted()) ~= nil, "a weapon you'd have to train for: worth the training")
        SN.Choose(SHIELD, "list", "Test Shield", true)
        t:ok(next(ns.weaponSkills.Wanted()) == nil, "not once you chose to sell it")
    end)
end)

ns:Register("test", "sell not wear: 'sell it' means the auction house when that clearly pays more", function(t)
    bag({ bound = false, price = 160000 }, function(o)
        D.SetChoice(RING, "sell")
        local v = verdict(o)
        t:ok(v.action == "ah" and v.listed, "16g there, 50s at a vendor: the auction house (got " .. tostring(v.action) .. ")")
    end)
    bag({ bound = false, price = 6000 }, function(o)
        D.SetChoice(RING, "sell")
        t:eq(verdict(o).action, "sell", "60s there: a vendor, as you said")
    end)
    bag({ bound = true, price = 160000 }, function(o)
        D.SetChoice(RING, "sell")
        t:eq(verdict(o).action, "sell", "soulbound: a vendor")
    end)
end)

ns:Register("test", "sell not wear: the choice ends when it's sold, worn or gone, not while it's posted", function(t)
    local now = 9000000
    local rec = { at = now - 3600 }
    t:eq(SN.Ended("list", rec, { bags = 1 }, now), nil, "in your bags: it holds")
    t:eq(SN.Ended("list", rec, { bank = 1 }, now), nil, "in your bank: it holds")
    t:eq(SN.Ended("list", rec, {}, now), nil, "just gone: not yet (it may be on the move)")
    t:eq(SN.Ended("list", rec, {}, now + SN.GONE_AFTER), "gone", "gone a minute later, never posted: over")
    rec = { at = now - 3600 }
    t:eq(SN.Ended("list", rec, { postedAt = now - 60 }, now + 5 * 86400), nil, "posted: it may come back, it holds")
    t:eq(SN.Ended("list", rec, { postedAt = now - 60, soldAt = now }, now), "sold", "sold: over")
    t:eq(SN.Ended("list", rec, { postedAt = now - 60, soldAt = now - 9000 }, now), nil, "a sale from before doesn't end it")
    t:eq(SN.Ended("list", rec, { postedAt = now - 60 }, now + 40 * 86400), "gone", "nothing for 40 days: over")
    t:eq(SN.Ended("list", rec, { worn = true }, now), "worn", "you put it on yourself: over")
    t:eq(SN.Ended("list", { at = now, worn = true }, { worn = true, postedAt = now }, now + 60), nil, "you wore one like it already: that doesn't end it")
    local posted, sold = SN.LastOf({ { kind = "post", name = "A", t = 1 }, { kind = "sale", name = "A", t = 5 }, { kind = "post", name = "A", t = 9 }, { kind = "sale", name = "B", t = 11 } }, "A")
    t:ok(posted == 9 and sold == 5, "the newest post and sale, by name")
    bag({ bound = false, price = 160000 }, function(o)
        with(D, "EachBagItem", function(_, each) if not o.gone then each(4, 901, o.link) else each(4, 902, linkOf(SHIELD, "Other")) end end, function()
        with(SN, "SettleSoon", function() end, function()
            ns.tests.WithLedger({ entries = {} }, function()
                SN.Choose(RING, "list", "Test Ring", true)
                t:eq(SN.Settle(now), 0, "held: nothing ends")
                o.gone = true
                t:eq(SN.Settle(now), 0, "just gone: not yet")
                t:eq(SN.Settle(now + 120), 1, "gone: the choice ends")
                t:eq(D.Choice(RING), nil, "and is forgotten")
                t:eq(ns.db.sell.listed[RING], nil, "with what was kept of it")
            end)
        end) end)
    end)
end)

-- Opens nothing: catches the menu a click would open.
local function menuOf(fn)
    local got
    with(ns.menu, "Open", function(_, items) got = items return true end, fn)
    return got
end
local function entry(items, text)
    for _, it in ipairs(items or {}) do if it.text == text then return it end end
end

ns:Register("test", "click: a right-click on a Flow Improvements row sells it instead of wearing it, and undoes it", function(t)
    bag({ bound = false, price = 160000 }, function(o)
        local Adv = ns.advisor
        local items = advice("sellOrWear")
        with(ns.db.advisor, "hidden", {}, function()
            local panel = _G.FlowAdvicePanel
            local up = panel and panel:IsShown()
            if not up then Adv:TogglePanel() end
            panel = _G.FlowAdvicePanel
            local r = panel.rows[1]
            local before = r.row
            r.row = { kind = "item", item = items[1] }
            local got = menuOf(function() t:runs("the right-click doesn't fail", r:GetScript("OnClick"), r, "RightButton") end)
            t:ok(entry(got, SN.LIST_LABEL) and entry(got, SN.WEAR_LABEL), "a menu with both choices")
            local left = menuOf(function() pcall(r:GetScript("OnClick"), r, "LeftButton") end)
            t:ok(entry(left, SN.LIST_LABEL) ~= nil, "a plain click opens the same")
            t:runs("its tooltip shows", r:GetScript("OnEnter"), r)
            GameTooltip:Hide()
            with(ns, "Print", function() end, function()
                if entry(got, SN.LIST_LABEL) then entry(got, SN.LIST_LABEL).func() end
                t:eq(D.Choice(RING), "list", "Sell it, don't wear it: chosen")
                t:eq(#ns.actions.FindUpgrades(), 0, "the Flow key doesn't offer it")
                items = advice("sellOrWear")
                t:eq(#items, 1, "its row says so")
                r.row = { kind = "item", item = items[1] }
                got = menuOf(function() pcall(r:GetScript("OnClick"), r, "RightButton") end)
                t:ok(entry(got, SN.AFTER_LABEL) ~= nil, "the same click has Wear it after all")
                if entry(got, SN.AFTER_LABEL) then entry(got, SN.AFTER_LABEL).func() end
                t:eq(D.Choice(RING), "wear", "chosen")
                t:eq(#ns.actions.FindUpgrades(), 1, "and the Flow key puts it on")
                -- A cheap one, still to put on: its Equip row has the choices too.
                o.price = 3000
                SN.Choose(RING, nil, "Test Ring", true)
                local gear = advice("gear")
                t:ok(gear[1] and gear[1].menu, "an Equip row for something not bound yet: the same right-click")
                r.row = { kind = "item", item = { text = "no choices" } }
                t:eq(menuOf(function() pcall(r:GetScript("OnClick"), r, "RightButton") end), nil, "advice without choices: a right-click does nothing")
            end)
            r.row = before
            if not up then panel:Hide() end
        end)
    end)
end)

ns:Register("test", "click: a right-click on a Sell row of Flow Auctions wears it after all", function(t)
    bag({ bound = false, price = 160000 }, function()
        local P = ns.posting
        SN.Choose(RING, "list", "Test Ring", true)
        local r = { row = { id = RING, name = "Test Ring" } }
        local got = menuOf(function() t:ok(P.ChoiceClick(r), "the right-click opens a menu") end)
        with(ns, "Print", function() end, function()
            if entry(got, SN.AFTER_LABEL) then entry(got, SN.AFTER_LABEL).func() end
        end)
        t:eq(D.Choice(RING), "wear", "Wear it after all: chosen")
    end)
    bag({ bound = true }, function()
        t:eq(menuOf(function() ns.posting.ChoiceClick({ row = { id = RING, name = "Test Ring" } }) end), nil, "nothing to choose: no menu")
    end)
end)

ns:Register("test", "click: Flow Banker sells it, not wears it, with Shift + click, and undoes it in your choices", function(t)
    local B = ns.banker
    bag({ bound = false, price = 160000 }, function()
        with(B, "Fill", function() end, function()
            local rows = D:Inventory()
            for _, r in ipairs(rows) do r.kind = "Armor: Miscellaneous" end
            local cell = B.PutCells(rows, {}, {})[1]
            t:ok(cell and cell.unbound and not cell.bank, "it stays with you, in Deposit's list")
            local tip = cell and B.CellTip(cell) or {}
            t:ok(tip[#tip] and tip[#tip].text:find("don't wear it", 1, true) ~= nil, "its tooltip says what Shift-click does")
            t:ok(B:CellClick({ cell = cell, quiet = true }, "LeftButton", false, true), "Shift + click")
            t:eq(D.Choice(RING), "list", "to the auction house, not worn")
            local line = B.SellRows(D:Inventory())[1]
            t:ok(line and line.notWorn and line.mine and line.action == "ah", "it's listed, as your choice")
            t:ok(line and B.RowTip("choices", line)[2]:find("wear it after all", 1, true) ~= nil, "its line says how to undo it")
            with(B, "view", "choices", function()
                B:RowClick({ id = RING, row = line }, "LeftButton")
                t:eq(D.Choice(RING), "wear", "a click: worn after all")
                local mine = B.ChoiceRows(ns.db.sell.mine, {}, function() return "Test Ring" end)[1]
                t:ok(mine and mine.wear, "and among your overrides")
                B:RowClick({ id = RING, row = mine }, "LeftButton")
                t:eq(D.Choice(RING), "list", "a click there: to sell again")
                B:RowClick({ id = RING, row = line }, "RightButton")
                t:eq(D.Choice(RING), nil, "a right-click: Flow's own choice")
            end)
            local out = B.TakeOutRows and B.TakeOutRows({ [RING] = 1 }, function() return { action = "ah", listed = true, rule = "yourChoice", reason = "x", item = { classID = 4, name = "Test Ring" } } end, {})
            t:ok(out and #out == 1, "one lying in your bank comes out to be listed")
        end)
    end)
end)
