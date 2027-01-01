-------------------------------------------------------------------------------
-- Flow - Items/SellNotWear.lua
-- An upgrade you'd rather sell (26.52.76).
--
-- "I have this ring ... which is a really nice upgrade, but it also says it's going to sell for 16 gold. And
-- like, if that can get me to my mount faster, I don't really want to equip it. I don't have a great way to
-- hide it."
-- An upgrade in your bags was always one to put on: the Flow key offered it, Flow Improvements and chat said
-- so, a gear set took it by itself, and one press later it was soulbound and the gold gone. "Sell it" in Flow
-- Banker meant a vendor.
--
-- Now, for gear that isn't soulbound yet:
--   * a choice, "Sell it, don't wear it" (D.Choice "list"): it goes to the auction house through Flow Auctions,
--     nothing of Flow's puts it on or suggests it, and no vendor gets it. "Wear it after all" (D.Choice "wear")
--     undoes it. Right-click its Flow Improvements row or its row in Flow Auctions' Sell list; in Flow Banker,
--     Shift-click it in Deposit and click its line in Seller overrides. The choice ends by itself once the item is sold, worn or gone.
--   * and without a choice: an upgrade a sale would leave real gold for (SN.ASK, less while you save for riding:
--     SN.ASK_SAVING) isn't put on by a key press. It waits in your bags and Flow Improvements asks which.
--     A listing is what somebody asks, not a sale: a price from a single listing, or an old one, counts as half.
--     Off with its tick in Flow Settings (Loot and selling).
-- Soulbound gear is never touched by any of this.
-------------------------------------------------------------------------------
local _, ns = ...
local SN = {}
ns.sellNotWear = SN
local D = ns.disposition

SN.ASK = 50000            -- copper a sale must leave (after the cut and the deposit) before Flow asks: 5g
SN.ASK_SAVING = 20000     -- the same while you save for riding: 2g
SN.OLD = 7 * 86400        -- seconds: an older price counts as half
SN.DOUBT = 0.5            -- what a price from one listing, or an old one, counts for
SN.GONE_AFTER = 60        -- seconds it must be gone from your bags and bank before the choice ends
SN.POSTED_FOR = 32 * 86400 -- an auction and its mail take no longer than this
SN.ICON = "Interface\\Icons\\INV_Misc_Coin_01"

-- What the choices were made on: { [itemID] = { at, name, worn, goneAt } }, beside the choices themselves (sell.mine).
ns:OnLoad(function(saved)
    saved.sell = saved.sell or {}
    saved.sell.listed = saved.sell.listed or {}
end)
ns:PerCharacter("sell.listed")
local function records()
    ns.db.sell = ns.db.sell or {}
    ns.db.sell.listed = ns.db.sell.listed or {}
    return ns.db.sell.listed
end
local function money(c) return ns.Money(c) end

-------------------------------------------------------------------------------
-- What it would fetch
-------------------------------------------------------------------------------
-- Pure: a listing's price, as far as it can be trusted.
--   p: { price, at, units (how many were listed at the last look, nil: unknown), vendor }; cut; now
--   -> { price, net (what a sale leaves), counts (net, or half of it), note } or nil: no better than a vendor
function SN.Weigh(p, cut, now)
    if type(p) ~= "table" or not D.BoeWorth(p.price, p.vendor, cut, p.dep) then return nil end
    local net = D.BoeNet(p.price, p.vendor, cut, p.dep)
    local note
    if p.units and p.units <= 1 then note = "one listing only"
    elseif p.at and now and now - p.at > SN.OLD then note = "an old price" end
    return { price = p.price, net = net, counts = note and net * SN.DOUBT or net, note = note }
end
-- Pure: the least a sale must leave for Flow to ask.
function SN.Need(saving) return saving and SN.ASK_SAVING or SN.ASK end
-- Pure: "about 16g at the auction house (one listing only)"
function SN.AboutText(w)
    if not (w and w.price) then return "a price Flow has yet to look up" end
    local c = w.price
    c = (c >= 100000 and math.floor(c / 10000 + 0.5) * 10000) or (c >= 10000 and math.floor(c / 1000 + 0.5) * 1000) or c
    return "about " .. money(c) .. " at the auction house" .. (w.note and (" (" .. w.note .. ")") or "")
end

-- Are you saving for riding (Nav/Mounts.lua) and still short of it? Kept a minute: the mount journal is long.
local savingAt, saving = -100, false
function SN.Saving()
    if GetTime() - savingAt < 60 then return saving end
    savingAt = GetTime()
    local MT = ns.mounts
    local ok, yes = pcall(function()
        local seen = ns.db.mount and ns.db.mount.riding
        local step = MT.Next(MT:State(), seen)
        if step ~= "save" and step ~= "riding" then return false end
        local have = GetMoney and tonumber(ns.api.Safe(GetMoney()))
        return have ~= nil and have < (MT.Price(seen))
    end)
    saving = ok and yes or false
    return saving
end

-- What an item would fetch, weighed (nil: no price, or no better than a vendor).
function SN.WorthOf(id, link, vendor)
    local price, at = D:AuctionQuote(link)
    if not price then return nil end
    local AB = ns.auctionBook
    local okC, cheap = pcall(function() return AB and AB.Cheapest and AB.Cheapest() end)
    local c = okC and type(cheap) == "table" and id and cheap[id] or nil
    return SN.Weigh({ price = price, at = at, units = type(c) == "table" and tonumber(c.u) or nil, vendor = vendor, dep = ns.posting.DepShare(id) }, D.Cut(), time())
end
local function gaveUp(id)
    local P = ns.posting
    if P and P.GaveUp and id then return P.GaveUp(id) end
    return false
end

-------------------------------------------------------------------------------
-- The default: ask before a press binds real gold
-------------------------------------------------------------------------------
function SN.AskOn() return not (ns.db and ns.db.sell and ns.db.sell.askWear == false) end
-- Pure: ask about it? bound: true / false / nil (unknown: not asked); w: SN.Weigh's; need: copper
function SN.Asks(on, bound, w, need)
    return on and bound == false and w ~= nil and w.counts >= need
end
local function vendorOf(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, sell = pcall(function() return (select(11, get(link))) end)
    return ok and tonumber(sell) or 0
end
-- The same for an item in your bags. -> SN.Weigh's answer when Flow asks first, else nil
function SN.AskAbout(id, link, bound, vendor)
    if bound ~= false or not SN.AskOn() or gaveUp(id) then return nil end
    local w = SN.WorthOf(id, link, vendor or vendorOf(link))
    return SN.Asks(true, bound, w, SN.Need(SN.Saving())) and w or nil
end

-- One question for whatever puts gear on, or counts on it, without going by D:Decide's verdict (the gear sets, the
-- weapon after fishing, a one-hander's partner, Flow Improvements): may this bag item not be worn?
--   -> "yours" (you chose to sell it), "ask" (Flow asks you first) and what it's worth (SN.Weigh's), or nil (wear it)
function SN.NotToWear(bag, slot, link)
    local id = link and tonumber(tostring(link):match("item:(%d+)"))
    if not id then return nil end
    local c = D.Choice(id)
    if c == "wear" or c == "keep" then return nil end
    local bound = D:IsBound(bag, slot)
    if c == "list" then return bound ~= true and "yours" or nil end
    if c == "sell" or c == "destroy" then return "yours" end
    if bound ~= false then return nil end
    local w = SN.AskAbout(id, link, bound)
    if w then return "ask", w end
    return nil
end

-- Pure: which of your roles it's better for: the one you level as, else a spec whose set you keep.
--   diffs: Compare's; level: the role you level as; others: the other kept roles; empty: it fills an empty slot;
--   behind (26.52.121): no better than what you have on for `level`, only than its saved set (G:BeatsWorn)
--   -> role, diff, empty (or nil: no upgrade)
function SN.BetterFor(diffs, level, others, empty, behind)
    if type(diffs) ~= "table" then return nil end
    if (diffs[level] or 0) >= ns.UPGRADE_STEP and not behind then return level, diffs[level] end
    if empty and not behind and (diffs[level] or 0) >= 0 then return level, diffs[level] or 0, true end
    local best
    for _, r in ipairs(others or {}) do
        if (diffs[r] or 0) >= ns.UPGRADE_STEP and (not best or diffs[r] > diffs[best]) then best = r end
    end
    if best then return best, diffs[best] end
    return nil
end
local function keptRoles()
    local K, G = ns.keepSets, ns.gear
    if not (K and K.Keeps and K.KeptOf and G and G.ROLES) then return {} end
    return K.KeptOf(G.ROLES, K.Keeps)
end
local function betterFor(i)
    local g, G = i.gear, ns.gear
    if not (g and g.canUse and g.diffs) or (i.minLevel or 0) > (UnitLevel("player") or 1) then return nil end
    local empty = g.item and G and G.EmptySlot
        and G.EmptySlot(g.item, G.WornLink, function(l) return G:Describe(l) end) or nil
    local level = ns:LevelingRole()
    return SN.BetterFor(g.diffs, level, keptRoles(), empty ~= nil and empty ~= false, (g.diffs[level] or 0) >= ns.UPGRADE_STEP and not G:BeatsWorn(g, level))
end
-- Pure: "+12 DPS score", "+3 Healing score", "it fills an empty slot"
function SN.GainText(held)
    if held.empty and (held.diff or 0) < ns.UPGRADE_STEP then return "it fills an empty slot" end
    return string.format("+%d %s score", math.floor((held.diff or 0) + 0.5), tostring(held.label or held.role or ""))
end

-- Before "equip" (10): kept, asked about, and never banked (Banker.lua's LATER_RULES doesn't name it).
ns:Register("disposition", "sellOrWear", { order = 9.5, check = function(i)
    if i.bound ~= false or i.away or not i.gear or D.Choice(i.id) == "wear" then return nil end
    local role, diff, empty = betterFor(i)
    if not role then return nil end
    local w = SN.AskAbout(i.id, i.link, i.bound, i.sellPrice)
    if not w then return nil end
    local held = { role = role, label = ns.ROLE_LABEL[role] or ns:RoleName(role), diff = diff, empty = empty, worth = w }
    return { action = "keep", held = held, icon = SN.ICON, ahCandidate = true,
             reason = string.format("an upgrade (%s), or %s: Flow Improvements asks which", SN.GainText(held), SN.AboutText(w)) }
end })

-------------------------------------------------------------------------------
-- Your choice (asked by the yourChoice rule, Disposition.lua)
-------------------------------------------------------------------------------
-- Pure: the verdict for "Sell it, don't wear it". bound: true: the choice can't hold; w: SN.WorthOf's, or nil;
-- known: a price is known at all; gave: Flow Auctions gave up on it, why: in what words
function SN.ListVerdict(bound, w, known, gave, why)
    if bound == true then return nil end
    if gave then
        return { action = "keep", listed = true, gaveUp = true, reason = "you chose to sell it, not wear it, but it " .. tostring(why or "didn't sell") .. ": wear it, or sell it to a vendor yourself" }
    end
    return { action = "ah", ahCandidate = true, listed = true, boe = true, worth = w,
             reason = "you chose to sell it, not wear it: " .. (w and SN.AboutText(w)
                or known and "the auction house pays hardly more than a vendor now" or "Flow looks its price up at the auction house") }
end
-- Pure: gear you chose to sell, when the auction house pays clearly more: there, not at a vendor. (nil: the vendor)
function SN.SellVerdict(bound, w, vendor, gave)
    if bound ~= false or gave or not w or w.counts <= (vendor or 0) then return nil end
    return { action = "ah", ahCandidate = true, listed = true, boe = true, worth = w,
             reason = string.format("you chose to sell it: %s, a vendor gives %s", SN.AboutText(w), money(vendor or 0)) }
end
-- The verdict for an item with your choice `c` on it ("list" or "sell"), or nil: the other rules decide.
function SN.Verdict(i, c)
    if c == "list" then
        local gave, why = gaveUp(i.id)
        return SN.ListVerdict(i.bound, SN.WorthOf(i.id, i.link, i.sellPrice), D:AuctionQuote(i.link) ~= nil, gave, why)
    end
    if c == "sell" and i.gear and (i.quality or 0) >= 2 and i.bound == false then
        return SN.SellVerdict(i.bound, SN.WorthOf(i.id, i.link, i.sellPrice), i.sellPrice, gaveUp(i.id))
    end
    return nil
end

-- Gear in your bags that isn't bound yet: the choice can be made. (unbound: false = not bound)
function SN.CanChoose(id)
    if not id then return false end
    if D.Choice(id) == "list" then return true end
    local loc
    local ok = pcall(function() loc = select(4, (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id)) end)
    if not (ok and type(loc) == "string" and loc ~= "" and loc ~= "INVTYPE_NON_EQUIP_IGNORE" and loc ~= "INVTYPE_NON_EQUIP"
        and loc ~= "INVTYPE_BAG" and loc ~= "INVTYPE_AMMO") then return false end
    local free = false
    D:EachBagItem(function(bag, slot, link)
        if not free and tonumber(link:match("item:(%d+)")) == id and D:IsBound(bag, slot) == false then free = true end
    end)
    return free
end

-- Everything that shows the item follows at once: the key, the list, the arrow, Flow's open windows.
local function follow()
    local X, Adv, N, P, B = ns.actions, ns.advisor, ns.nav, ns.posting, ns.banker
    if X and X.ForgetUpgrades then X.ForgetUpgrades(); X.ForgetBest() end
    if ns.gear and ns.gear.ForgetPartners then ns.gear.ForgetPartners() end
    if Adv and Adv.Refresh then pcall(Adv.Refresh, Adv) end
    if N and N.RequestCollect then pcall(N.RequestCollect, "a sell or wear choice") end
    if P and P.RefreshShown and P.RefreshShown() then pcall(P.RefreshNow, "bags") end
    if B then pcall(B.FillSoon) end
end
SN.SAID = {
    list = "%s: Flow puts it on the auction house and won't have you wear it. Undo: right-click it in Flow Improvements, \"Wear it after all\".",
    wear = "%s: yours to wear. Your Flow key puts it on.",
    none = "%s: Flow's own rules decide again.",
}
-- Pure (26.52.126): what's said when you chose to wear it. now: it goes on; after: it goes on then ("when the fight ends"); others: the other specs whose set takes it
function SN.WearText(name, now, others, after)
    local sets = table.concat(others or {}, " and ")
    local later = sets ~= "" and string.format("Your %s set%s it at %s next click.", sets, #others == 1 and " takes" or "s take", #others == 1 and "its" or "their") or nil
    if now then return string.format("%s: Flow puts it on.%s", name, later and " " .. later or "") end
    if after then return string.format("%s: goes on %s.%s", name, after, later and " " .. later or "") end
    return later and string.format("%s: yours to wear. %s", name, later) or string.format(SN.SAID.wear, name)
end
-- what: "list", "wear" or nil (Flow decides). quiet: nothing in chat, and nothing put on. -> true when it changed
function SN.Choose(id, what, name, quiet)
    if not id or (what ~= nil and what ~= "list" and what ~= "wear") then return false end
    local changed = D.SetChoice(id, what, "the menu \"sell it or wear it\"")
    if not changed then return false end
    if what ~= "wear" then ns.gearWait.End("wear" .. id, "you chose otherwise") end   -- (it was to go on after the fight)
    follow()
    if not quiet then
        name = tostring(name or (ns.api.ItemInfo and ns.api.ItemInfo(id)) or ns.itemName.Say(id))
        local text
        if what == "wear" then
            local ok, now, others, after = pcall(ns.keepSets.WearChosen, id)
            if ok then text = SN.WearText(name, now, others, after) else ns:Log("gear", "wear it: " .. tostring(now)) end
        end
        ns:Print(text or string.format(SN.SAID[what or "none"], name))
    end
    return true
end

SN.LIST_LABEL, SN.WEAR_LABEL, SN.AFTER_LABEL = "Sell it, don't wear it", "Wear it", "Wear it after all"
SN.LIST_TIP = "Goes on the auction house at Flow Auctions' price. Until it's posted it stays in your bags: Flow never puts it on, never says to, and never sells it to a vendor. "
    .. "The choice ends when it's sold or gone."
SN.WEAR_TIP = "An upgrade goes on with your Flow key, as any other. Wearing it binds it to you: then it can't be sold at the auction house any more."
SN.AUTO_TIP = "Upgrades go on, except one a sale would leave a lot of gold for: Flow asks you about those."
-- The menu for an item: Flow Improvements' rows, Flow Auctions' Sell rows. (nil: nothing to choose, it's bound or not gear)
function SN.MenuItems(id, name)
    if not SN.CanChoose(id) then return nil end
    local c = D.Choice(id)
    local function pick(what) return function() SN.Choose(id, what, name) end end
    return {
        { text = tostring(name or "This item"), title = true },
        { text = SN.LIST_LABEL, radio = true, checked = c == "list", tip = SN.LIST_TIP, func = pick("list") },
        { text = c == "list" and SN.AFTER_LABEL or SN.WEAR_LABEL, radio = true, checked = c == "wear", tip = SN.WEAR_TIP, func = pick("wear") },
        { text = "Flow decides", radio = true, checked = c == nil, tip = SN.AUTO_TIP, func = pick(nil) },
    }
end
-- -> true when a menu opened
function SN.OpenMenu(id, name)
    local items = SN.MenuItems(id, name)
    if not (items and ns.menu and ns.menu.Open) then return false end
    return ns.menu:Open(items) ~= false
end
-- (26.52.126) The same menu from a link in chat: "[sell it or wear it]", an add-on link of the game's own kind.
SN.LINK = "addon:Flow:wear:"
function SN.ChooseLink(id) return string.format("|cff71d5ff|H%s%d|h[sell it or wear it]|h|r", SN.LINK, id) end
-- A link was clicked. -> true when it's one of these and the menu opened
function SN.LinkClicked(link)
    local id = type(link) == "string" and tonumber(link:match("^" .. SN.LINK .. "(%d+)"))
    if not id then return false end
    local name = ns.api.ItemInfo and ns.api.ItemInfo(id) or nil
    if SN.OpenMenu(id, name) then return true end
    ns:Print(string.format("%s: nothing to choose any more.", tostring(name or "That item")))
    return false
end
ns:On("PLAYER_LOGIN", function()
    if hooksecurefunc then
        pcall(hooksecurefunc, "SetItemRef", function(link)
            local ok, safe = pcall(function() return ns.api.Safe(link) end)
            if ok then pcall(SN.LinkClicked, safe) end
        end)
    end
end)
SN.MENU_HINT = "Right-click: sell it, don't wear it, or wear it."

-------------------------------------------------------------------------------
-- When a choice ends
-------------------------------------------------------------------------------
-- Pure: is this choice over? what: "list" / "wear"; rec: { at, worn, goneAt } (goneAt is kept up to date here)
--   s: { bags, bank (how many, not bound), worn, postedAt, soldAt }; now
--   -> "worn", "sold", "gone", or nil (it holds)
function SN.Ended(what, rec, s, now)
    if (s.bags or 0) + (s.bank or 0) > 0 then rec.goneAt = nil return nil end
    if s.worn and not rec.worn then return "worn" end
    if what == "list" and s.postedAt and s.postedAt >= (rec.at or 0) then
        -- On the auction house or in the mail: it may come back.
        if s.soldAt and s.soldAt >= s.postedAt then return "sold" end
        if now - s.postedAt < SN.POSTED_FOR then rec.goneAt = nil return nil end
        return "gone"
    end
    rec.goneAt = rec.goneAt or now
    if now - rec.goneAt >= SN.GONE_AFTER then return "gone" end
    return nil
end
-- Pure: the newest post and sale of a thing in the ledger's entries, by name.
function SN.LastOf(entries, name)
    local posted, sold
    for k = #(entries or {}), 1, -1 do
        local e = entries[k]
        if type(e) == "table" and e.name == name then
            if e.kind == "post" and not posted then posted = tonumber(e.t) end
            if e.kind == "sale" and not sold then sold = tonumber(e.t) end
            if posted and sold then break end
        end
    end
    return posted, sold
end
local function wornNow(id)
    for s = 1, 19 do if GetInventoryItemID and GetInventoryItemID("player", s) == id then return true end end
    return false
end
-- Kept with the choice (called by D.SetChoice).
function SN.Note(id, what)
    local list = records()
    if what ~= "list" and what ~= "wear" then list[id] = nil return end
    list[id] = { at = time(), name = ns.api.ItemInfo and ns.api.ItemInfo(id) or nil, worn = wornNow(id) or nil }
end
-- Looks at each choice. -> how many ended
function SN.Settle(now)
    local mine = ns.db.sell and ns.db.sell.mine
    if not mine then return 0 end
    local any = false
    for _, c in pairs(mine) do if c == "list" or c == "wear" then any = true break end end
    if not any then return 0 end
    now = now or time()
    local bags, seen = {}, 0
    D:EachBagItem(function(bag, slot, link)
        seen = seen + 1
        local id = tonumber(link:match("item:(%d+)"))
        local c = id and mine[id]
        if (c == "list" or c == "wear") and D:IsBound(bag, slot) ~= true then bags[id] = (bags[id] or 0) + 1 end
    end)
    if seen == 0 then return 0 end   -- (the game hasn't said what's in your bags yet)
    local entries = ns.db.ledger and ns.db.ledger.entries
    local bank = ns.db.bank and ns.db.bank.items or {}
    local over, wait = {}, false
    for id, c in pairs(mine) do
        if c == "list" or c == "wear" then
            local rec = records()[id]
            if not rec then SN.Note(id, c); rec = records()[id] end
            rec.name = rec.name or (ns.api.ItemInfo and ns.api.ItemInfo(id)) or nil
            local posted, sold
            if rec.name then posted, sold = SN.LastOf(entries, rec.name) end
            local at = posted or 0
            for _, house in ipairs({ ns.houseFees.Own(), "Neutral" }) do   -- (26.53.73: a record each)
                local p = ns.posting.Records(house)[id]
                at = math.max(at, type(p) == "table" and tonumber(p.postedAt) or 0)
            end
            local why = SN.Ended(c, rec, { bags = bags[id], bank = tonumber(bank[id]), worn = wornNow(id), postedAt = at > 0 and at or nil, soldAt = sold }, now)
            if why then over[id] = why elseif rec.goneAt then wait = true end
        end
    end
    local n = 0
    for id, why in pairs(over) do
        n = n + 1
        ns:Log("gear", string.format("the choice to %s item %d ended: %s", mine[id] == "list" and "sell" or "wear", id, why))
        D.SetChoice(id, nil, "Flow: it ended, " .. tostring(why))
    end
    if n > 0 then follow() end
    if wait then SN.SettleSoon(SN.GONE_AFTER + 2) end
    return n
end
local due
function SN.SettleSoon(secs)
    if due then return end
    due = true
    ns.perf.Later(secs or 2, function() due = nil; pcall(SN.Settle) end)
end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED" }) do ns:On(ev, function() SN.SettleSoon() end) end

-------------------------------------------------------------------------------
-- Flow Improvements, and the words in chat
-------------------------------------------------------------------------------
-- What waits for your answer, and what you chose to sell: { { id, link, name, held or worth, listed } }.
-- Verdicts are decided a few a frame (D.Warmed): meanwhile the list before stands. now: there and then.
local memo = {}
function SN.ForgetRows() memo = {} end   -- (tests)
function SN.Rows(now)
    if memo.gen == D.gen and not now then return memo.rows end
    if not now and memo.rows and D.Warmed and not D.Warmed() then
        if not memo.wait and D.WhenWarm then
            memo.wait = true
            D.WhenWarm(function()
                memo.wait = nil
                if ns.advisor and ns.advisor.Refresh then ns.advisor:Refresh() end
            end)
        end
        return memo.rows
    end
    local rows, seen = {}, {}
    D:EachBagItem(function(bag, slot, link)
        local ok, v = pcall(D.Decide, D, bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        if ok and v and id and not seen[id] and (v.held or v.listed) then
            seen[id] = true
            rows[#rows + 1] = { id = id, link = link, name = link:match("%[(.-)%]") or "it", held = v.held, listed = v.listed, worth = v.worth, gaveUp = v.gaveUp }
        end
    end)
    memo.gen, memo.rows = D.gen, rows
    return rows
end
-- Pure: a row's words.
function SN.RowText(r)
    if r.held then return string.format("%s: %s, or %s", r.link or r.name, SN.GainText(r.held), SN.AboutText(r.held.worth)) end
    if r.gaveUp then return string.format("%s: you chose to sell it, but it didn't sell at the auction house", r.link or r.name) end
    return string.format("%s: to the auction house, not worn (your choice%s)", r.link or r.name, r.worth and (", " .. SN.AboutText(r.worth)) or "")
end
-- Pure: the lines its tooltip adds. cut: the house's share
function SN.RowTip(r, cut)
    if r.held then
        local w = r.held.worth
        return { string.format("It isn't bound to you yet. A sale would leave you about %s after the house's %d%% and the deposit; wearing it binds it for good.",
                money(w.net), math.floor((cut or 0) * 100 + 0.5)) .. (w.note and " What's listed is what somebody asks, not a sale: with " .. w.note .. ", Flow counts half of it." or
                " What's listed is what somebody asks, not a sale."),
            "Flow doesn't put it on or sell it until you choose.",
            "Click or right-click: \"" .. SN.LIST_LABEL .. "\" or \"" .. SN.WEAR_LABEL .. "\"." }
    end
    return { r.gaveUp and "Flow Auctions gave up on it: its deposits ate the gain." or SN.LIST_TIP, "Click or right-click: \"" .. SN.AFTER_LABEL .. "\"." }
end
ns:Register("advisor", "sellOrWear", { check = function()
    local out = {}
    for _, r in ipairs(SN.Rows()) do
        local open = function() SN.OpenMenu(r.id, r.name) end
        out[#out + 1] = { importance = (r.held or r.gaveUp) and 90 or 10, arrow = r.held and (r.held.diff or 0) >= ns.UPGRADE_STEP and r.held.role or nil, text = SN.RowText(r), hideAs = (r.held and "ask " or "listed ") .. r.id,
            open = open, openLabel = "the choice: sell it or wear it", menu = open, tips = SN.RowTip(r, D.Cut()),
            improves = r.held and { r.held.label } or nil }
    end
    return out
end })

-- Said once a session, as a new upgrade is (UpgradeNotice.lua calls it). quiet: only noted (at login).
SN.said = {}
function SN.NoticeText(r)
    return string.format("%s is an upgrade (%s), and %s. Flow isn't putting it on: choose in Flow Improvements (the ! button).",
        r.link or r.name, SN.GainText(r.held), SN.AboutText(r.held.worth))
end
function SN.SayNew(quiet)
    local n = 0
    for _, r in ipairs(SN.Rows(true)) do
        if r.held and not SN.said[r.id] then
            SN.said[r.id] = true
            if not quiet then
                n = n + 1
                ns:Print(SN.NoticeText(r))
            end
        end
    end
    if n > 0 and ns.advisor then
        if ns.advisor.Pulse then pcall(ns.advisor.Pulse) end
        if ns.advisor.Refresh then pcall(ns.advisor.Refresh, ns.advisor) end
    end
    return n
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "gear", label = "Ask before wearing an upgrade worth real gold",
        note = "(5g or more to you if sold; 2g while you save for riding)",
        tip = "An upgrade that isn't bound to you yet, and that a sale would leave 5g or more for after the auction house's cut (2g while you save for riding), "
            .. "isn't put on by your Flow key. Flow Improvements (the ! button) shows its gain and its price: click the row to sell it or wear it. "
            .. "A price from a single listing, or a week old, counts as half. Off: every upgrade goes on, as before.",
        synonyms = { "sell", "upgrade", "equip", "bind on equip", "boe", "auction", "mount", "ring" },
        get = function() return SN.AskOn() end,
        set = function(on)
            if on then ns.db.sell.askWear = nil else ns.db.sell.askWear = false end
            D:Invalidate()
            follow()
        end }
end
