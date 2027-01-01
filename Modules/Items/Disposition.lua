-- What to do with each item in your bags: equip, keep, sell, auction house
-- (AH) or disenchant (DE). Used by the bag icons and the vendor panel.
--
-- Rules are registered and checked in order (lowest `order` first); the
-- first rule that returns a verdict decides. Add your own:
--   ns:Register("disposition", key, { order = n, check = function(item) -> verdict end })
-- item   = { bag, slot, link, id, quality, classID, sellPrice, bound, minLevel, gear = Compare result }
-- verdict = { action = "equip"|"keep"|"sell"|"ah"|"de", reason = "..." }

local _, ns = ...
local D = {}
ns.disposition = D

local ACTION_LABEL = { equip = "Equip", keep = "Keep", sell = "Sell", ah = "Auction house", de = "Disenchant" }
D.LABEL = ACTION_LABEL

-------------------------------------------------------------------------------
-- Bag helpers
-------------------------------------------------------------------------------

local CC = C_Container
local numSlots = (CC and CC.GetContainerNumSlots) or GetContainerNumSlots
local linkOf = (CC and CC.GetContainerItemLink) or GetContainerItemLink

-- pouch (26.53.24): and what lies in the profession pouch, after the bags. An outgrown Maple Seed was never offered: the
-- rule had it down to sell, and it lay in the pouch, which nothing of Flow's looked in. Asked for only by what sells,
-- posts and says so: the pouch takes no room in your bags, so what stays (the bank, the room you have) leaves it be.
function D.PouchBag() return ns.infoBar and ns.infoBar.POUCH or nil end
function D:EachBagItem(fn, pouch)
    if not numSlots then return end
    local function each(bag)
        for slot = 1, numSlots(bag) or 0 do
            local link = linkOf(bag, slot)
            if link then fn(bag, slot, link) end
        end
    end
    for bag = 0, 4 do each(bag) end
    local extra = pouch and D.PouchBag() or nil
    if extra then each(extra) end
end

-- Is the item in this bag slot soulbound? true/false, or nil if unknown.
function D:IsBound(bag, slot)
    if C_Item and C_Item.IsBound and ItemLocation then
        local ok, r = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(bag, slot))
        if ok then return r end
    end
    if CC and CC.GetContainerItemInfo then
        local info = CC.GetContainerItemInfo(bag, slot)
        if info and info.isBound ~= nil then return info.isBound end
    end
    return nil
end

local function itemInfo(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local _, _, quality, _, minLevel, _, _, _, equipLoc, _, sellPrice, classID, subclassID = get(link)
    return quality, minLevel, sellPrice, classID, equipLoc, subclassID
end

-- Icons shown in bags for "keep" reasons.
D.ICON_QUEST = "Interface\\GossipFrame\\AvailableQuestIcon"
local PROF_ICON = {
    ["Mining"] = "Interface\\Icons\\Trade_Mining",
    ["Blacksmithing"] = "Interface\\Icons\\Trade_BlackSmithing",
    ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    ["Cooking"] = "Interface\\Icons\\INV_Misc_Food_15",
    ["Fishing"] = "Interface\\Icons\\Trade_Fishing",
    ["Tailoring"] = "Interface\\Icons\\Trade_Tailoring",
    ["Leatherworking"] = "Interface\\Icons\\Trade_LeatherWorking",
    ["Alchemy"] = "Interface\\Icons\\Trade_Alchemy",
    ["Engineering"] = "Interface\\Icons\\Trade_Engineering",
    ["Enchanting"] = "Interface\\Icons\\Trade_Engraving",
    ["Herbalism"] = "Interface\\Icons\\Trade_Herbalism",
    ["Skinning"] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",
}
D.PROF_ICON = PROF_ICON
-- A profession's icon for the arrow and the target button (0.35.483). "I'm
-- cooking the Strider Stew and it's showing the gem icon ... when I've got a
-- body selected, the target button is showing me that I can skin, but it uses
-- that jewel icon." Those icons were the profession's spell's, as the game
-- gives it, and on WoW: Forever that isn't the profession's own picture.
-- Flow's own icon for the profession comes first; the game's only for a
-- profession Flow has none for.
D.PROF_ALIAS = { ["Herb Gathering"] = "Herbalism", ["Smelting"] = "Mining", ["Find Herbs"] = "Herbalism", ["Find Minerals"] = "Mining" }
-- Pure: name: a profession or its gathering spell; gameIcon: what the game gives for it.
function D.ProfIcon(name, gameIcon)
    return PROF_ICON[name] or PROF_ICON[D.PROF_ALIAS[name] or ""] or gameIcon
end
-- Pure: the icon for skinning: your skinning knife's when you carry one.
D.SKINNING_KNIFE = 7005
function D.SkinIcon(knifeIcon, gameIcon)
    return knifeIcon or D.ProfIcon("Skinning", gameIcon)
end

-- Trade goods (item class 7) subclass -> professions that use that kind of material.
local MATERIAL = {
    [1] = { "Engineering" }, [2] = { "Engineering" }, [3] = { "Engineering" },
    [5] = { "First Aid", "Tailoring" },
    [6] = { "Leatherworking" },
    [7] = { "Mining", "Blacksmithing", "Engineering" },
    [8] = { "Cooking" },
    [9] = { "Alchemy" },
    [12] = { "Enchanting" },
}
local MATERIAL_NAME = { [1] = "parts", [2] = "explosives", [3] = "devices", [5] = "cloth",
    [6] = "leather", [7] = "metal & stone", [8] = "meat", [9] = "herbs", [12] = "enchanting materials" }

-- Bag slot holding an item (first match), for tooltips.
function D:FindInBags(link)
    local id = tonumber(link:match("item:(%d+)"))
    local found
    self:EachBagItem(function(bag, slot, l)
        if not found and (l == link or tonumber(l:match("item:(%d+)")) == id) then found = { bag, slot, l } end
    end, true)
    if found then return found[1], found[2], found[3] end
end

-- Market price from an auction addon if one is installed (Auctionator), else nil.
-- (0.35.917) D:AuctionQuote also says where it came from, for the words beside it: price, at (time() Flow
-- read it; nil: Auctionator's, whose age Flow can't tell), own (Flow's own read: the cheapest listing of
-- the item, any suffix).
function D:AuctionQuote(link)
    if Auctionator and Auctionator.API and Auctionator.API.v1 and Auctionator.API.v1.GetAuctionPriceByItemLink then
        local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemLink, "Flow", link)
        if ok and type(p) == "number" then return p, nil, false end
    end
    -- Flow's own prices from the auction houses you've opened (Items/Auction.lua).
    local id = link and tonumber(link:match("item:(%d+)"))
    if not (id and ns.auction and ns.auction.Price) then return nil end
    local p, at = ns.auction:Price(id)
    if p then return p, at, true end
    return nil
end
function D:AuctionPrice(link) return (self:AuctionQuote(link)) end

-------------------------------------------------------------------------------
-- Deciding
-------------------------------------------------------------------------------

local cache = {}
local overMemo = {}   -- [itemID] = the bag slots over the amount kept (D.OverSlots)
D._cache = cache   -- (tests)
-- (0.35.936) What's decided again a few each frame after the verdicts are forgotten (D.Warmed, below).
local warm = { list = {}, i = 1, n = 0, pending = true, bank = false, wantBank = false, waitBank = false, waiting = {} }
D.decided = 0   -- (26.53.115) counts every verdict decided (did a self-test decide some? D.TestBack)
D.gen = 0   -- counts every time the verdicts are forgotten
-- (26.52.29) ... and D.keyGen every time but for a price or the route's keep list: what isn't about prices
-- (RouteKeep.lua's list of what the route keeps, BagSweep.lua's potions and food by tier) is kept across them. At
-- the auction house each answer forgets the verdicts (Auction.lua keep): on 23 Dec 22:53, 23 answers and a whole
-- read each built the route's keep list again, once in 59 ms (a hitch).
-- why: "prices" for a new price, "routeKeep" for a new keep list (RouteKeep.lua); nil for anything else.
D.keyGen = 0
D.SAME_KEY = { prices = true, routeKeep = true }
function D:Invalidate(why)
    wipe(cache); wipe(overMemo); warm.pending = true; D.gen = D.gen + 1
    if not D.SAME_KEY[why] then D.keyGen = D.keyGen + 1 end
end

function D:Describe(bag, slot, link)
    local quality, minLevel, sellPrice, classID, _, subclassID = itemInfo(link)
    if quality == nil then return nil end  -- not loaded yet
    return {
        bag = bag, slot = slot, link = link, id = tonumber(link:match("item:(%d+)")),
        name = link:match("%[(.-)%]"),
        quality = quality, minLevel = minLevel or 0, sellPrice = sellPrice or 0, classID = classID,
        subclassID = subclassID,
        bound = self:IsBound(bag, slot),
        gear = ns.gear and ns.gear:Compare(link) or nil,
    }
end

-- Pure: a verdict's reasons, for a tooltip (0.35.347). A keep lists every
-- reason ("vendors won't buy it; quest item; for your quest: X"): the ones
-- that only say what kind of thing it is are dropped when a real one stands
-- beside them ("for your quest: X").
D.PLAIN_REASONS = {
    ["vendors won't buy it"] = true, ["quest item"] = true, ["not gear (materials, food, potions...)"] = true,
}
function D.ShortReason(reason)
    if type(reason) ~= "string" or reason == "" then return "" end
    local real, all = {}, {}
    for part in (reason .. "; "):gmatch("(.-); ") do
        if part ~= "" then
            all[#all + 1] = part
            if not D.PLAIN_REASONS[part] then real[#real + 1] = part end
        end
    end
    if #real == 0 then return all[1] or reason end
    return table.concat(real, "; ")
end

-- Rules whose "keep" is a fallback, not a reason worth listing with others.
local GENERIC = { notGear = true, unneededGear = true }
local sorted
local function rules()
    if not sorted then
        sorted = {}
        for key, r in ns:Each("disposition") do sorted[#sorted + 1] = { key = key, r = r } end
        table.sort(sorted, function(a, b) return (a.r.order or 100) < (b.r.order or 100) end)
    end
    return sorted
end

-- (0.35.1028) Every rule's answer for a described item, in the rules' order: { { rule, action, reason } }.
-- The tooltip's Flow Seller block (KeepCorner.lua) lists the deciding one first and the rest after, so a
-- food Flow sells still says it was food ("would keep: food: eat it ..."). The rules' own words: no second
-- guess written for the tooltip. Not the generic fallbacks (notGear, unneededGear), unless one decided.
function D.AllReasons(item)
    local out = {}
    if type(item) ~= "table" then return out end
    for _, e in ipairs(rules()) do
        if not GENERIC[e.key] then
            local ok, w = pcall(e.r.check, item)
            if ok and type(w) == "table" and w.reason then
                out[#out + 1] = { rule = e.key, action = w.action, reason = w.reason }
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- (26.52.15) What a vendor won't take is never offered to one. Flow Seller tried a Craftsman's Writ three times
-- in two minutes ("didn't leave your bags within 1.5 s ... 1 didn't go"): it has a vendor price of 1c, but it stays
-- in your bags at a vendor. An item that stays put D.REFUSE_TRIES times (Vendor.lua's V.GaveUp) is kept in
-- ns.db.sell.refused; a sale of it clears that. Its "sell" becomes the auction house when it can be posted, else
-- marked to drop, with the reason. The diagnostics' "--- bag sweep" lists them.
-------------------------------------------------------------------------------
D.REFUSE_TRIES = 2
D.REFUSED_WORDS = "a vendor won't take it (it stayed in your bags when Flow sold it)"
-- The record of an item vendors refused often enough, or nil.
function D.Refused(id)
    local list = id and ns.db and ns.db.sell and ns.db.sell.refused
    local r = type(list) == "table" and list[id] or nil
    if type(r) == "table" and (tonumber(r.n) or 0) >= D.REFUSE_TRIES then return r end
    return nil
end
-- One more time it stayed in your bags at a vendor. -> its record
function D.NoteRefused(id, name, now)
    if type(id) ~= "number" or not ns.db then return nil end
    ns.db.sell = ns.db.sell or {}
    ns.db.sell.refused = ns.db.sell.refused or {}
    local r = ns.db.sell.refused[id] or {}
    r.n, r.at, r.name = (tonumber(r.n) or 0) + 1, now or (time and time()) or 0, name or r.name
    ns.db.sell.refused[id] = r
    if D.Invalidate then D:Invalidate() end
    return r
end
-- It sold after all: tried again from now on.
function D.ClearRefused(id)
    local list = id and ns.db and ns.db.sell and ns.db.sell.refused
    if type(list) == "table" and list[id] then
        list[id] = nil
        if D.Invalidate then D:Invalidate() end
    end
end
-- Pure: the verdict for something vendors refused. v: the rules' verdict; refused: it's on the list; canPost: the
-- auction house can still take it (not soulbound, Flow Auctions hasn't given up on it, a price is known).
function D.RefusedVerdict(v, refused, canPost)
    if not refused or type(v) ~= "table" or v.action ~= "sell" then return v end
    local w = {}
    for k, x in pairs(v) do w[k] = x end
    w.refused = true
    if canPost then
        w.action, w.reason = "ah", string.format("%s; %s: the auction house instead", tostring(v.reason), D.REFUSED_WORDS)
    else
        w.action, w.destroy = "keep", true
        w.reason = string.format("%s; %s, and it doesn't sell at the auction house either: drop it when you need the room",
            tostring(v.reason), D.REFUSED_WORDS)
    end
    w.whys = { { rule = v.rule, action = w.action, reason = w.reason } }
    return w
end
-- What's done instead of a vendor for an item vendors refused: "ah", "drop", or nil (not refused).
function D.InsteadOfVendor(item)
    if type(item) ~= "table" or not item.id or not D.Refused(item.id) then return nil end
    if item.bound then return "drop" end
    local P = ns.posting
    if P and P.GaveUp and P.GaveUp(item.id) then return "drop" end
    local ok, ah = pcall(function() return D.AuctionQuote and D:AuctionQuote(item.link) end)
    return (ok and tonumber(ah) and ah > 0) and "ah" or "drop"
end
local function refusedGuard(v, item)
    if type(v) ~= "table" or v.action ~= "sell" then return v end
    local how = D.InsteadOfVendor(item)
    if not how then return v end
    return D.RefusedVerdict(v, true, how == "ah")
end

-- (26.53.60) One answer for the mark in your bags, Flow Auctions' Sell list, Flow Seller, the route's count and what your
-- bags would bring. Several rules say "the auction house" by a price of their own, or by none; the list goes by what it
-- would ask, and left out what doesn't leave a tenth more than a vendor pays. Such a thing was marked for the auction
-- house, on no list and no vendor's: it stayed in the bags for good (four pages of the Green Hills of Stranglethorn,
-- asked at 5s against a vendor's 3.75s, 29 Dec). Now every such mark is put to the list's own rule (Posting.lua
-- P.Refuses) as it's decided, and what the list wouldn't take goes the other way, saying why.
-- What vendors pay for it: nothing, once they've refused it.
function D.VendorPays(id, sellPrice) return (id and D.Refused(id)) and 0 or sellPrice end
-- What Flow Auctions would say of an item with this verdict. -> nil (it lists it, or looks its price up first), or
-- { kind, why } (Posting.lua P.LeftOut's)
function D.ListRefuses(v, item)
    local P = ns.posting
    if not (P and P.Refuses and type(v) == "table" and v.action == "ah" and type(item) == "table" and item.id) then return nil end
    -- (Decided by the list's own rule already, or held for a look: nothing to ask again. That's most materials.)
    local c = type(v.check) == "table" and v.check or nil
    if c and (c.pays or c.hold or c.none) and item.bound ~= true then return nil end
    local ok, e = pcall(function()
        local ah, at = D:AuctionQuote(item.link)
        local n = not item.away and tonumber((ns.api.Safe(ns.api.Count(item.id)))) or 1
        return P.Refuses({ id = item.id, name = item.name, link = item.link, count = math.max(1, n), action = "ah", rule = v.rule, reason = v.reason,
            check = v.check, listed = v.listed, bound = item.bound, quality = item.quality, kind = D.KindOf(item.link),
            sell = D.VendorPays(item.id, item.sellPrice), ah = ah, ahAt = at }, P.Cut())
    end)
    return ok and e or nil
end
-- Pure: the verdict for something the list wouldn't take (changed in place). refusal: D.ListRefuses'; vendor: what one pays.
-- What you chose to sell and not wear is never a vendor's by itself, and what no vendor buys stays: both say why.
function D.NotListed(v, refusal, vendor, quality)
    if not refusal then return v end
    local sells = not v.listed and ((tonumber(vendor) or 0) > 0 or quality == 0)
    v.action, v.unlisted, v.price, v.boe = sells and "sell" or "keep", refusal.kind, nil, nil
    if not sells and v.listed then v.gaveUp = true end
    if not sells and v.refused then v.destroy = true end
    v.reason = string.format("%s; but %s%s", tostring(v.reason), refusal.why,
        sells and ": to a vendor" or v.listed and ": wear it, or sell it to a vendor yourself" or ", and no vendor buys it")
    if type(v.whys) == "table" and type(v.whys[1]) == "table" then v.whys[1].action, v.whys[1].reason = v.action, v.reason end
    return v
end
local function listGuard(v, item)
    local refusal = D.ListRefuses(v, item)
    if not refusal then return v end
    return D.NotListed(v, refusal, D.VendorPays(item.id, item.sellPrice), item.quality)
end

-- The rules' verdict for a described item (kept under `key`). mark: the timing marker of
-- "bags: deciding an item" (D:Decide's own; nil from elsewhere): each rule's time is a part.
local function verdictOf(item, key, mark)
    local list = rules()
    for idx, e in ipairs(list) do
        local ok, v = pcall(e.r.check, item)
        if mark then mark(e.key) end
        if ok and v then
            v.rule = e.key
            v.item = item
            -- Keeping it: list every reason, not just the first (Linen Cloth
            -- can be for a class quest AND First Aid bandages).
            -- (0.35.1028) Every keep reason with the rule that gave it and its own icon (v.whys): the bag's
            -- top-right corner picks one of them by KeepCorner.lua's order, and the tooltip's Flow Seller
            -- block lists them all, in the rules' own words.
            v.whys = { { rule = e.key, action = v.action, reason = v.reason, icon = v.icon, icons = v.icons, role = v.role, roles = v.roles,
                keepCount = v.keepCount, inBags = v.inBags, bagKeep = v.bagKeep, keepWords = v.keepWords } }
            if v.action == "keep" and v.reason and not GENERIC[e.key] then
                local reasons, seen = { v.reason }, { [v.reason] = true }
                for j = idx + 1, #list do
                    local e2 = list[j]
                    if not GENERIC[e2.key] then
                        local ok2, w = pcall(e2.r.check, item)
                        if mark then mark(e2.key) end
                        if ok2 and w and w.action == "keep" and w.reason and not seen[w.reason] then
                            reasons[#reasons + 1] = w.reason
                            seen[w.reason] = true
                            v.whys[#v.whys + 1] = { rule = e2.key, action = "keep", reason = w.reason, icon = w.icon, icons = w.icons, role = w.role, roles = w.roles,
                                keepCount = w.keepCount, inBags = w.inBags, bagKeep = w.bagKeep, keepWords = w.keepWords }
                            v.icon = v.icon or w.icon
                        end
                    end
                end
                v.reasons = reasons
                v.reason = table.concat(reasons, "; ")
            end
            v = refusedGuard(v, item)
            -- (26.53.60: bought to resell, and the auction house doesn't pay for it: said where it goes instead.)
            if item.resaleNote and v.action ~= "keep" and v.reason then v.reason = v.reason .. "; " .. item.resaleNote end
            -- (26.53.11: a quest coming up wants it, and it's cheap to buy back, or one your route won't send you to: said where it goes.)
            if item.cheapLater and v.action ~= "keep" and v.reason then v.reason = v.reason .. "; " .. item.cheapLater end
            cache[key], D.decided = v, D.decided + 1
            return v
        end
    end
    local v = { action = "keep", reason = "no rule matched", item = item }
    cache[key], D.decided = v, D.decided + 1
    return v
end
local function verdictFor(item, key, mark)
    item.memo = {}
    local v = listGuard(verdictOf(item, key, mark), item)   -- (every rule is run protected in there)
    if mark then mark("what Flow Auctions would say") end
    item.memo = nil
    return v
end

-- (0.35.831) A verdict worked out afresh is its own row in /flow perf, its rules its parts: every bag
-- change forgets every verdict, and whatever asks next (the bag icons, the Flow key's upgrade check)
-- decided the whole bag at once: 50 to 78 ms hitches, and nothing said which rule cost what.
D.PERF = "bags: deciding an item"
local decideMark = ns.perf.Marker(D.PERF)
local decideNew
local guardSold   -- (26.51.27: Flow Seller's guard, defined with the material rule below)

-- Verdict for the item in a bag slot (cached per link + bound state).
-- (26.53.68) Who had many decided in one frame, instead of waiting for them (D.WhenWarm, D.Settle)? Counted by the line of
-- Flow's that asked, for "--- turns": the frames were on record as "bags: deciding an item", which says what, not whose.
D.SPOT = 5   -- so many in one frame, outside the queue
D.spots = {}   -- { [file:line] = { frames, most } }
local queued, spot = false, { n = 0 }
function D.OnTheSpot(now, stack)
    if queued then return end
    if now ~= spot.at then spot.at, spot.n, spot.who = now, 0, nil end
    spot.n = spot.n + 1
    if spot.n < D.SPOT then return end
    if not spot.who then
        spot.who = ns.perf.Where(stack(), "Disposition") or "?"
        local s = D.spots[spot.who] or { frames = 0, most = 0 }
        s.frames, D.spots[spot.who] = s.frames + 1, s
    end
    local s = D.spots[spot.who]
    if s and spot.n > s.most then s.most = spot.n end
end
-- (26.53.74) fn(...) by who has a share of the frame of its own and stops when it's used up (the slots' marks, a list made with
-- breathe): not put down as one who had them all decided at once.
function D.Paced(fn, ...)
    local was = queued
    queued = true
    local ok, a = pcall(fn, ...)
    queued = was
    if not ok then error(a, 0) end
    return a
end
local function stackNow() return debugstack and debugstack(4, 14, 0) or nil end
local function onTheSpot() if ns.perf.deep and not (ns.tests and ns.tests.running) then D.OnTheSpot(GetTime(), stackNow) end end
function D.SpotLines()
    local list = {}
    for who, s in pairs(D.spots) do list[#list + 1] = { who, s.frames, s.most } end
    table.sort(list, function(a, b) return a[2] > b[2] or a[2] == b[2] and a[1] < b[1] end)
    for i, s in ipairs(list) do list[i] = string.format("%s (%d frames, up to %d)", s[1], s[2], s[3]) end
    return { "  " .. D.SPOT .. " or more of your things decided in one frame for: " .. (#list > 0 and table.concat(list, ", ", 1, math.min(6, #list)) or "nobody") }
end

function D:Decide(bag, slot, link)
    local key = link .. ":" .. bag .. ":" .. slot
    if cache[key] then return cache[key] end
    onTheSpot()
    return decideNew(self, bag, slot, link, key)
end

-- (26.53.73) At a neutral house every price and fee is that house's: a cut of 15% and, for a single thing, a higher deposit. What doesn't
-- pay there may pay at home. Such a thing isn't a vendor's: it's judged once more as you'd find it away from there, and
-- one for the auction house then stays so (v.elsewhere: Flow Auctions doesn't offer it here, and says so).
-- Pure: which of the two stands. v: the verdict at the neutral house; w: at home.
function D.Elsewhere(v, w)
    if not (w and w.action == "ah") then return v end
    w.elsewhere = true
    w.reason = tostring(w.reason) .. "; at your own side's auction house, not this one"
    return w
end
local function orAtHome(key, v, decide, ...)
    local HF = ns.houseFees
    if v and HF.AtNeutral() and (v.action == "sell" or v.unlisted) and (v.item and v.item.quality or 1) > 0 then
        v = D.Elsewhere(v, HF.Home(decide, ...))
        cache[key] = v
    end
    return v
end
local decideHere
decideNew = function(self, bag, slot, link, key)
    return orAtHome(key, decideHere(self, bag, slot, link, key), decideHere, self, bag, slot, link, key)
end
decideHere = function(self, bag, slot, link, key)
    decideMark()
    local item = self:Describe(bag, slot, link)
    decideMark("reading the item and its gear score")
    if not item then return nil end
    local v = verdictFor(item, key, decideMark)
    -- A material kept for a profession, and for nothing else, has an amount
    -- (0.35.457): the slots over it go to the auction house.
    -- (26.51.44) So does a quest you're on (the number it asks for), and an item kept for both is kept for
    -- the two amounts together (D.KeepTotal). What's over them goes by the usual rules, part of a stack too
    -- (w.spare): "all 8 Bloodbelly Fish are kept where the quest needs 2".
    local keep, inBags, words = D.KeepTotal(v)
    if keep and D.OverSlots then
        -- (A goal's copies are on top of the professions' amount: /flow goal, Goals.lua.)
        local goal = ns.itemGoals and ns.itemGoals.Want and ns.itemGoals.Want(item.id) or 0
        local ok, over = pcall(D.OverSlots, item.id, keep + goal, inBags)
        local spare = ok and over[bag .. ":" .. slot]
        if spare then
            local unsold
            local P = ns.posting
            if P and P.GaveUp then
                local gave, why = P.GaveUp(item.id)
                if gave then unsold = why end
            end
            local ah, ahAt = self:AuctionQuote(link)
            local w = D.SurplusVerdict(keep + inBags, v.reason, ah, unsold, ns.auction and ns.auction.Money or nil, D.NoCopper(), D.CheckOf(item.id, ah, item.sellPrice, item.name, ahAt), words)
            w.item = item
            if type(spare) == "table" and spare.n and spare.of and spare.n < spare.of then w.spare = spare.n end
            w = listGuard(refusedGuard(w, item), item)
            cache[key] = w
            return w
        end
    end
    if guardSold and v.action == "sell" then v = listGuard(guardSold(self, v, item, link), item) end
    return v
end
decideNew = ns.perf.Wrap(D.PERF, decideNew)

-- The verdict kept for a bag slot, or nil: nothing is decided (UpgradeNotice's fresh look).
function D:Cached(bag, slot, link)
    return cache[link .. ":" .. bag .. ":" .. slot]
end

-- (0.35.831) One bag slot decided again, its kept verdict (and its item's amount over what's kept)
-- forgotten first: the rest stay. The half-minute fresh look goes one slot a frame with this
-- instead of forgetting every verdict at once. -> the new verdict, or nil (item not loaded).
function D:Redecide(bag, slot, link)
    local key = link .. ":" .. bag .. ":" .. slot
    local was = cache[key]
    cache[key] = nil
    local id = tonumber(link:match("item:(%d+)"))
    if id then overMemo[id] = nil end
    local v = self:Decide(bag, slot, link)
    if was and (not v or v.action ~= was.action) then   -- (it goes, or stays after all)
        if ns.bagWorth then ns.bagWorth.Soon() end
        if ns.bagRoom then ns.bagRoom.Soon() end
    end
    return v
end

-- Verdict for something you don't have in a bag slot: what's in your bank,
-- by item ID (0.35.341: "Linen Cloth says sell, your First Aid is past it,
-- but it doesn't take it back out of my bank"). The same rules; whether it's
-- soulbound isn't known from here (item.bound is nil, item.away is true).
-- nil while the game hasn't loaded the item.
function D:DecideId(id)
    local key = "id:" .. tostring(id)
    if cache[key] then return cache[key] end
    onTheSpot()
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok, name, link = pcall(get, id)
    if not (ok and type(name) == "string" and type(link) == "string") then return nil end
    local quality, minLevel, sellPrice, classID, _, subclassID = itemInfo(link)
    if quality == nil then return nil end
    local item = {
        link = link, id = id, name = name, away = true,
        quality = quality, minLevel = minLevel or 0, sellPrice = sellPrice or 0, classID = classID, subclassID = subclassID,
        gear = ns.gear and ns.gear:Compare(link) or nil,
    }
    return orAtHome(key, verdictFor(item, key), verdictFor, item, key)
end

-- Let Flow sell something you once bought back (0.35.341: "it says you
-- bought it back before, so now Flow thinks I want to keep it forever, and
-- that's not true"). True when it was on the list.
-- by: the click, in words (D.SetChoice).
function D.Forget(id, by)
    local was = D.SetNever(id, false, by)
    -- (And a "keep" of your own: Flow's rules decide again.)
    if D.Choice(id) == "keep" then D.SetChoice(id, nil, by); was = true end
    return was
end

-------------------------------------------------------------------------------
-- (26.53.32) In a dungeon or a raid (ns.Paused, InsidePause.lua) a bag change forgets only the verdicts it can touch: the
-- slots that changed, and every stack of what was or is in them (how many are kept counts them all). Each loot decided the
-- whole bag again, about 10 ms of every second in Razorfen Downs on 28 Dec. What hangs on something finer (which of your
-- potions is the best tier now) is put right by D.Whole, before anything can leave your bags (a vendor's window, a sale)
-- and when you're out. A loot roll never went by these: it asks the gear scores itself.
-------------------------------------------------------------------------------
D.partial = nil          -- something was left as it was: D.Whole has work to do
local seenLink, seenCount, seenAt, look = {}, {}, {}, 0   -- each slot as last looked at, by bag * 1000 + slot
-- Your bags against the last look. -> the item IDs of the slots that changed ({ [id] = true }), or nil at the first look
local function bagsMoved()
    local first = look == 0
    look = look + 1
    local ids = {}
    local function touch(link)
        local id = link and tonumber(link:match("item:(%d+)"))
        if id then ids[id] = true end
    end
    D:EachBagItem(function(bag, slot, link)
        local k = bag * 1000 + slot
        local n = D.CountAt(bag, slot)
        if seenLink[k] ~= link or seenCount[k] ~= n then touch(seenLink[k]); touch(link) end
        seenLink[k], seenCount[k], seenAt[k] = link, n, look
    end, true)
    for k, link in pairs(seenLink) do
        if seenAt[k] ~= look then
            touch(link)
            seenLink[k], seenCount[k], seenAt[k] = nil, nil, nil
        end
    end
    if first then return nil end
    return ids
end
function D.CountAt(bag, slot)
    local info = CC and CC.GetContainerItemInfo and CC.GetContainerItemInfo(bag, slot)
    return info and tonumber(ns.api.Safe(info.stackCount)) or 1
end
-- Forgets the verdicts of these items, wherever they lie. -> how many went
function D.ForgetItems(ids)
    if not next(ids) then return 0 end
    local n = 0
    for key in pairs(cache) do
        local id = tonumber(key:match("item:(%d+)") or key:match("^id:(%d+)"))
        if id and ids[id] then cache[key] = nil; n = n + 1 end
    end
    for id in pairs(ids) do overMemo[id] = nil end
    warm.pending, D.partial, D.gen = true, true, D.gen + 1
    return n
end
-- Your bags changed. why: the game's event. -> "all", "some", "none" or "later" (what was forgotten)
function D.Changed(why)
    if not ns.Paused() then
        look = 0
        wipe(seenLink); wipe(seenCount); wipe(seenAt)
        D:Invalidate()
        return "all"
    end
    -- (A weapon skill goes up many times a fight; what a profession's new skill changes can wait till you're out.)
    if why == "SKILL_LINES_CHANGED" then D.partial = true return "later" end
    if why ~= "BAG_UPDATE_DELAYED" then D:Invalidate() return "all" end
    local ids = bagsMoved()
    if not ids then D:Invalidate() return "all" end
    if not next(ids) then return "none" end
    D.ForgetItems(ids)
    return "some"
end
-- The slots with no verdict yet are asked again (an item whose details have come in since).
function D.Again() warm.pending = true end
-- Everything decided again, when something was left as it was. -> true when it was
function D.Whole()
    if not D.partial then return false end
    D.partial = nil
    D:Invalidate()
    return true
end
ns:Register("insidePause", "bags", { went = function() D.Whole() end })
ns:Register("testAside", "bags inside", { of = function() return D end, none = { "partial" } })
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP",
                      "EQUIPMENT_SETS_CHANGED", "SKILL_LINES_CHANGED" }) do
    ns:On(ev, function() D.Changed(ev) end)
end

-------------------------------------------------------------------------------
-- (0.35.936) Decided again a few each frame. Every bag change forgets every
-- verdict (above), and whoever asked next decided the whole bag, or the whole
-- bank, in one frame: Flow Banker's list 45 ms and the bank's take-out list
-- 56 ms ("bags: marks on the slots", x20 over 50 ms on 0.35.933), the Flow
-- key's upgrade check 63 ms and its selling errand 58 ms ("flow actions").
-- 0.35.930 spread the painting of the slots; the lists still decided all of
-- it first. Now Flow itself decides the bag slots again, D.WARM_MS a frame
-- (always at least one), and the bank's things too once somebody asks for
-- them (D.Warmed(true)). Whoever needs every verdict at once asks D.Warmed()
-- and goes by its last answer until it says yes, or leaves a function with
-- D.WhenWarm. One slot asked for by itself (a tooltip) is still decided there
-- and then.
-------------------------------------------------------------------------------
D.WARM_MS = 4
D.WARM_PERF = "bags: deciding again, a few each frame"
D.warmAgain = 0   -- times the queue began again before it was through (/flow bags)
-- Pure: works through a flat list (3 to an entry) from i to n, calling fn(a, b, c), until budget ms
-- have gone by clock(), and always at least one. -> the next i (past n: all done)
function D.Drain(list, i, n, budget, clock, fn)
    if i > n then return i end
    local t0 = clock()
    repeat
        fn(list[i], list[i + 1], list[i + 2])
        i = i + 3
    until i > n or clock() - t0 >= budget
    return i
end
local function warmAdd(a, bag, slot)
    local n = warm.n
    warm.list[n + 1], warm.list[n + 2], warm.list[n + 3] = a, bag or false, slot or false
    warm.n = n + 3
end
-- What's in your bank, as last read (Flow Banker's take-out list asks about each).
local function eachBanked(fn)
    local items = ns.db and ns.db.bank and ns.db.bank.items
    for id, count in pairs(type(items) == "table" and items or {}) do
        if type(id) == "number" and type(count) == "number" and count > 0 then fn(id) end
    end
end
local function warmBank()
    warm.bank, warm.wantBank = true, false
    eachBanked(warmAdd)
end
-- (26.53.68) Does anybody still want the bank's things? Asked for while the verdicts stood forgotten (wantBank), by a
-- function that hasn't run yet (waitBank), or in the queue and not through.
local function bankAsked() return warm.wantBank or warm.waitBank or warm.bank and warm.i <= warm.n end
local function warmStart()
    -- (0.35.952) The bank's things again when they were in the queue being dropped: the verdicts forgotten
    -- midway (a bag change, a price read) began again with your bags only, the functions left with
    -- D.WhenWarm(fn, true) ran with the bank undecided, and D.Warmed(true) then said no (the self-test
    -- of 13 Dec: "all decided, the bank's things too: got false", 59 left).
    -- (26.53.66) Not when they were all decided and nobody has asked for them since: once asked for, the whole bank was
    -- decided again after every corpse looted, for nobody.
    local bank = bankAsked()
    if warm.i <= warm.n then D.warmAgain = D.warmAgain + 1 end
    wipe(warm.list)
    warm.i, warm.n, warm.pending, warm.bank = 1, 0, false, false
    pcall(D.EachBagItem, D, function(bag, slot, link) warmAdd(link, bag, slot) end, true)
    if bank then warmBank() end
end
local function warmOne(a, bag, slot)
    queued = true
    if bag then pcall(D.Decide, D, bag, slot, a) else pcall(D.DecideId, D, a) end
    queued = false
end
-- Is every bag slot decided since the verdicts were last forgotten (withBank: and everything in
-- your bank)? Asking with the bank puts its things in the queue.
-- (26.53.68) While they stand forgotten, asking with the bank always counts. It did only when the bank hadn't been decided
-- before: else it was dropped with the rest, and Flow Banker's list decided all of it in one frame ("all decided, the
-- bank's things too: got false", 29 Dec).
function D.Warmed(withBank)
    if withBank then
        if warm.pending then warm.wantBank = true elseif not warm.bank then warmBank() end
    end
    return (not warm.pending) and warm.i > warm.n
end
-- fn() once everything is decided (straight away when it already is).
function D.WhenWarm(fn, withBank)
    if D.Warmed(withBank) then fn() return true end
    warm.waiting[#warm.waiting + 1] = fn
    if withBank then warm.waitBank = true end
    return false
end
-- (26.53.68) For who has waited long enough (after a login they're forgotten every other second, as the items' details come
-- in): decided now, but one thing at a time, with rest() between two (P.Spread's breathe). The first to ask had them all
-- decided in its own frame, 53 ms. -> true: all of them; false: forgotten on the way each time
D.SETTLE_PERF, D.ROUNDS = "bags: deciding what couldn't wait", 3
function D.Settle(rest, withBank)
    for _ = 1, D.ROUNDS do
        local gen, list = D.gen, {}
        D:EachBagItem(function(bag, slot, link) list[#list + 1] = { link, bag, slot } end, true)
        if withBank then eachBanked(function(id) list[#list + 1] = { id } end) end
        for _, e in ipairs(list) do
            warmOne(e[1], e[2], e[3])
            rest()
        end
        if D.gen == gen then return true end
    end
    return false
end
-- (26.53.74) The rest of work over frames that goes by many verdicts: a bag change while it rests forgets them all, and its
-- next line had them all decided in its own frame ("tidy" in Flow Improvements, 77 ms, 66 of them). After this rest they
-- stand, whatever happened meanwhile. breathe: P.Spread's; wait (nil: none): called first, to give the queue its time.
function D.Resting(breathe, withBank, wait)
    local sure   -- the D.gen they were all decided at
    return function()
        breathe()
        if D.gen == sure or D.Warmed(withBank) then return end
        if wait then wait() end
        if not D.Warmed(withBank) and D.Settle(breathe, withBank) then sure = D.gen end
    end
end
-- How many are still to decide (-1: not begun). (tests, /flow bags)
function D.WarmLeft() return warm.pending and -1 or math.max(0, (warm.n - warm.i + 1) / 3) end
-- (26.53.60) fn() each time everything has been decided again: for what follows the verdicts for good (D.WhenWarm: once).
D.followers = {}
function D.Follow(fn) D.followers[#D.followers + 1] = fn end
-- One frame's share. budget, clock: for the tests. -> true when all is decided
function D.WarmStep(budget, clock)
    if warm.pending then warmStart() end
    warm.i = D.Drain(warm.list, warm.i, warm.n, budget or D.WARM_MS, clock or debugprofilestop or function() return 0 end, warmOne)
    -- (Forgotten again by something on the way: from the start, next frame.)
    if warm.pending or warm.i <= warm.n then return false end
    if warm.waiting[1] then
        local list = warm.waiting
        warm.waiting, warm.waitBank = {}, false
        for _, fn in ipairs(list) do pcall(fn) end
    end
    for _, fn in ipairs(D.followers) do pcall(fn) end
    return true
end
-- (0.35.947) For the self-tests: the verdicts as they stand, and back. A test that forgets them (a setting
-- flipped and put back, a click on a To sell line) left the next test that fills a list to decide every
-- bag and bank item again, about 1 ms each: the Flow Banker click tests were the slowest of every run.
-- The tests put back what they touch, so the verdicts from before one hold after it.
--   D.TestKeep() before a test; D.TestBack() after -> true when the test had forgotten them
local kept = { cache = {}, over = {} }
function D.TestKeep()
    wipe(kept.cache); wipe(kept.over)
    for k, v in pairs(cache) do kept.cache[k] = v end
    for k, v in pairs(overMemo) do kept.over[k] = v end
    kept.gen, kept.done, kept.bank, kept.want = D.gen, (not warm.pending) and warm.i > warm.n, warm.bank, bankAsked()
    kept.decided, kept.at = D.decided, warm.i
end
-- (26.53.115) Nothing forgotten, but some decided: a test goes by the usual choices for your professions, not yours, so
-- what it decided isn't your verdict. Those go, and whoever goes by the count looks again.
local function undecide()
    for k in pairs(cache) do if kept.cache[k] == nil then cache[k] = nil end end
    for k in pairs(overMemo) do if kept.over[k] == nil then overMemo[k] = nil end end
    for k, v in pairs(kept.cache) do cache[k] = v end
    for k, v in pairs(kept.over) do overMemo[k] = v end
    if not kept.done and warm.i ~= kept.at then warm.pending = true end   -- (decided ahead by the test: from the start)
    D.gen, D.keyGen = D.gen + 1, D.keyGen + 1
end
function D.TestBack()
    if kept.gen == D.gen and kept.decided ~= D.decided then undecide() kept.gen = nil return false end
    if kept.gen == nil or kept.gen == D.gen then kept.gen = nil return false end
    wipe(cache); wipe(overMemo)
    for k, v in pairs(kept.cache) do cache[k] = v end
    for k, v in pairs(kept.over) do overMemo[k] = v end
    -- (All decided before: all decided now. Still deciding before: from the start, as after any change.)
    if kept.done then
        warm.pending, warm.i, warm.bank = false, warm.n + 1, kept.bank
    else
        warm.pending = true
    end
    warm.wantBank = not kept.done and kept.want or false   -- (26.53.68: asked for before the test: still wanted. By the test: not.)
    kept.gen = nil
    return true
end
-- (26.53.32) Pure: do they wait? In a dungeon or a raid, for the end of the fight. (One asked for by itself, a tooltip or a
-- sale, is decided there and then, as ever: D:Decide.)
function D.WarmHolds(paused, fight) return paused and fight and true or false end
-- (26.53.66) Its share comes from the one line (Turns.lua). Somebody waits for them at a vendor (D.Hurry): before the rest,
-- and more a frame. Not while Flow sells: each thing sold forgets them all, and they're asked for when the sale is over.
D.warmTurn = { slack = 1 }
function D.Hurry() D.warmTurn.hand = true end
do
    local step = ns.perf.Wrap(D.WARM_PERF, function()
        local h = D.warmTurn
        if D.WarmStep(ns.turns.Share(h.hand and ns.planJob.HAND_MS or D.WARM_MS, h.slack)) then h.hand = nil end
    end)
    local driver = CreateFrame("Frame")
    local work = ns.turns.Worker(function() return warm.pending or warm.i <= warm.n or warm.waiting[1] ~= nil end, step, D.warmTurn)
    ns.perf.SetOnUpdate(driver, function()
        if not (warm.pending or warm.i <= warm.n or warm.waiting[1]) then return end
        if D.WarmHolds(ns.Paused(), ns.InFight()) or ns.vendor and ns.vendor.Selling() then return end
        local RK = ns.routeKeep
        if RK and RK.FirstWait and RK.FirstWait() then return end   -- (26.52.36: the route's first keep list is on its way)
        work()
    end, function() return (warm.pending or warm.i <= warm.n or warm.waiting[1]) and 0 or 0.1 end)
end

ns:OnLoad(function(saved)
    saved.sell = saved.sell or {}
    saved.sell.never = saved.sell.never or {}
end)
-- Items you bought back: per character. The old shared list is kept for
-- every character (it only ever stops a sale).
ns:PerCharacter("sell.never", { adopt = function(old) return old end })

-- Your own choice for an item (0.35.343): "sell" or "keep", whatever Flow's
-- rules say. "Should we have a way to set 'sell this item', just like we
-- have for 'bank it'?" Set and undone in Flow Banker (To sell, To bank).
ns:OnLoad(function(saved)
    saved.sell = saved.sell or {}
    saved.sell.mine = saved.sell.mine or {}
end)
ns:PerCharacter("sell.mine")
function D.Choice(id)
    local mine = ns.db.sell and ns.db.sell.mine
    return mine and id and mine[id] or nil
end
-- what: "sell", "keep", "destroy" (0.35.662: a flag only, Flow never destroys), "list" (26.52.76: sell it at the
-- auction house, don't wear it), "wear" (wear it after all: both SellNotWear.lua), or nil for Flow's own
-- choice. True when it changed.
-- by (26.53.106): the click that made it, in words ("Shift-click in Flow Banker"), for the diagnostics. This and
-- D.SetNever are the only two places a lasting choice is written; one the player should see made goes through
-- ns.sellChoice.Make (SellChoice.lua), which has the words and the way back.
D.CHOICES = { sell = true, keep = true, destroy = true, list = true, wear = true }
local function chosen(id, by, was)
    ns.sellChoice.Note(id, by, was)
    D:Invalidate()
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    return true
end
function D.SetChoice(id, what, by)
    if not id or (what ~= nil and not D.CHOICES[what]) then return false end
    ns.db.sell.mine = ns.db.sell.mine or {}
    if ns.db.sell.mine[id] == what then return false end
    local was = ns.sellChoice.State(id)
    ns.db.sell.mine[id] = what
    if ns.sellNotWear then ns.sellNotWear.Note(id, what) end
    return chosen(id, by, was)
end
-- Bought back at a vendor: never sold again (on), or no longer so. True when it changed.
function D.SetNever(id, on, by)
    local never = ns.db.sell and ns.db.sell.never
    if not (never and id) or (never[id] and true or false) == (on and true or false) then return false end
    local was = ns.sellChoice.State(id)
    never[id] = on and true or nil
    return chosen(id, by, was)
end
-- Every sell or keep choice of yours, and every buy-back, forgotten: Flow
-- decides again (0.35.348). -> how many there were.
function D.ResetChoices(by)
    local n, was = 0, {}
    for _, list in ipairs({ ns.db.sell and ns.db.sell.mine or {}, ns.db.sell and ns.db.sell.never or {} }) do
        for id in pairs(list) do n = n + 1; was[id] = ns.sellChoice.State(id) or was[id] end
    end
    wipe(ns.db.sell and ns.db.sell.mine or {}); wipe(ns.db.sell and ns.db.sell.never or {})
    for id, w in pairs(was) do ns.sellChoice.Note(id, by, w) end
    D:Invalidate()
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    return n
end
-- Pure: the verdict your choice gives, or nil (no choice, or one that can't
-- be: a vendor won't buy the thing).
function D.ChoiceVerdict(mine, sellPrice, quality)
    if mine == "keep" then return { action = "keep", reason = "you chose to keep it" } end
    -- (0.35.662) Marked to destroy: a flag. It stays in your bags (never banked); its border turns yellow as
    -- your bags fill and red when they're full, so you know what to let go. Flow destroys nothing.
    if mine == "destroy" then return { action = "keep", destroy = true, reason = "you marked it to destroy when you need the room" } end
    if mine == "sell" and ((sellPrice or 0) > 0 or quality == 0) then return { action = "sell", reason = "you chose to sell it" } end
    return nil
end

-------------------------------------------------------------------------------
-- Built-in rules
-------------------------------------------------------------------------------

local function reg(key, order, check) ns:Register("disposition", key, { order = order, check = check }) end

-- Your own choice comes first.
reg("yourChoice", 0.5, function(i)
    -- What a goal of yours holds (/flow goal, Items/Goals.lua) is never sold
    -- or flagged to destroy by a choice: the goalHeld rule (order 4) says how
    -- much is held. A quest item you chose to sell is sold: that's how a
    -- quest's leftovers (a writ you won't use) leave your bags. A keep choice
    -- is untouched: it already keeps.
    -- Only the copies the goal holds: the ones over it follow your choice.
    local c = D.Choice(i.id)
    -- (0.35.829) That one flipped: the goals branch stopped every sell choice on a quest item, the
    -- 0.35.677 review sold it again. Both are a setting now (Loot and selling); selling is the default.
    if c == "sell" and i.classID == 12 and not D.SellQuestChoice() then return nil end
    if c == "sell" or c == "destroy" or c == "list" then
        local G = ns.itemGoals
        local held = G and G.Verdict and G.Verdict(i)
        if held then return held end
    end
    -- (26.52.76) "Sell it, don't wear it": to the auction house, never a vendor. Gear you chose to sell that isn't
    -- bound goes there too when it clearly pays more.
    if (c == "sell" or c == "list") and ns.sellNotWear then
        local v = ns.sellNotWear.Verdict(i, c)
        if v or c == "list" then return v end
    end
    return D.ChoiceVerdict(c, i.sellPrice, i.quality)
end)

-- You bought it back after Flow sold it once: never sell it again.
reg("neverSell", 1, function(i)
    if ns.db.sell.never[i.id] then return { action = "keep", reason = "you bought it back before" } end
end)

-- Bought to resell (Flow Trader, 0.35.525): back to the auction house, never
-- to a vendor for a few copper. Not once Flow Auctions has given up on it
-- (the deposits ate the gain): then the other rules decide, as for loot.
-- (26.53.60) Only a resale deal is: Flow Trader buys what a step of your route needs too, and what a vendor pays more
-- for, and one left over from those said "bought to resell" all the same (14 pages bought for The Green Hills of
-- Stranglethorn). A resale deal has the price it was bought to fetch (h.resale); the others go by the usual rules.
-- Pure. h: Ledger's L.Holding; gaveUp: Posting's verdict.
function D.ResaleVerdict(h, gaveUp, money)
    if not h or gaveUp or not tonumber(h.resale) then return nil end
    return { action = "ah", ahCandidate = true, resale = true,
             reason = string.format("bought to resell through Flow Trader (%d left, paid about %s each): back on the auction house",
                 h.left or 0, (money or ns.Money)(h.each or 0)) }
end
-- The verdict for an item bought to resell, or nil: it wasn't, Flow Auctions gave up on it, or (26.53.60) wouldn't list it
-- at what it was bought to fetch: then it's judged like anything else you carry, and the reason says so (i.resaleNote).
-- (The leftover rule asks too, Leftovers.lua: a quest's thing bought to resell.)
function D.ResaleOf(i)
    local L, P = ns.ledger, ns.posting
    local h = L and L.Holding and i.name and L.Holding(i.name)
    if not h then return nil end
    local v = D.ResaleVerdict(h, P and P.GaveUp and i.id and P.GaveUp(i.id) or false)
    local refusal = v and D.ListRefuses(v, i)
    if refusal then
        i.resaleNote = "bought to resell, but " .. refusal.why
        return nil
    end
    return v
end
reg("boughtToResell", 8, function(i) return D.ResaleOf(i) end)

-- (0.35.620) "What is with these waylaid crates I keep getting them, what should I be doing with them?"
-- "Vendors won't buy it" said why Flow kept it, not what to do with it. The item's own words say: one to
-- open, one to use (its "Use:" line), one that begins a quest; else what it fetches at the auction house.
-- Pure: the advice from its tooltip lines ({ left }), opened / use / quest words, and its auction price.
D.OPEN_WORDS = { "Right Click to Open", "<Right Click to Open>" }
function D.UnsellableAdvice(lines, ahPrice, money)
    local use
    for _, l in ipairs(lines or {}) do
        local text = type(l.left) == "string" and l.left or ""
        if text == (LOCKED or "Locked") then return "locked: it opens once its lock is picked (vendors won't buy it)" end   -- (26.52.79; LockedBox.lua says who)
        for _, w in ipairs(D.OPEN_WORDS) do
            if text:find(w, 1, true) then return "open it: right-click it in your bags (vendors won't buy it)" end
        end
        if text:find("This Item Begins a Quest", 1, true) then return "it begins a quest: right-click it to read it" end
        if not use and text:find("^Use: ") then use = text:sub(6) end
    end
    if use and use:find("while eating", 1, true) then return "eat it (right-click), vendors won't buy it: " .. use end   -- (26.53.11)
    if use then return "use it (right-click): " .. use end
    if ahPrice and ahPrice > 0 then
        return string.format("vendors won't buy it; about %s at the auction house", (money or tostring)(ahPrice))
    end
    return "vendors won't buy it"
end
reg("unsellable", 2, function(i)
    if i.sellPrice <= 0 and i.quality ~= 0 then
        local G = ns.gear
        local okT, lines = pcall(function() return G and G.TooltipLines and i.id and G:TooltipLines("item:" .. i.id) end)
        local okA, ah = pcall(function() return i.link and D:AuctionPrice(i.link) end)
        return { action = "keep", reason = D.UnsellableAdvice(okT and lines or nil, okA and ah or nil, ns.auction and ns.auction.Money or nil) }
    end
end)

-- Profession tools (Mining Pick, Blacksmith Hammer, Skinning Knife, fishing
-- poles...): kept while you have or plan that profession, whatever their
-- gear score says (several are weapons on paper).
local TOOLS = {
    [2901] = "Mining", [5956] = "Blacksmithing", [6219] = "Engineering", [7005] = "Skinning",
    [6256] = "Fishing", [6365] = "Fishing", [6366] = "Fishing", [6367] = "Fishing", [12225] = "Fishing",
    [19022] = "Fishing", [19970] = "Fishing", [12709] = "Skinning", [19901] = "Skinning",
    -- Enchanting rods (each recipe wants its own rod, so all are kept) and
    -- the Gyromatic Micro-Adjustor.
    [6218] = "Enchanting", [6339] = "Enchanting", [11130] = "Enchanting", [11145] = "Enchanting",
    [16207] = "Enchanting", [10498] = "Engineering",
}
local TOOL_NAMES = { { "Mining Pick", "Mining" }, { "Blacksmith Hammer", "Blacksmithing" },
    { "Skinning Knife", "Skinning" }, { "Fishing Pole", "Fishing" }, { "Arclight Spanner", "Engineering" },
    { "Runed Copper Rod", "Enchanting" }, { "Runed Silver Rod", "Enchanting" }, { "Runed Golden Rod", "Enchanting" },
    { "Runed Truesilver Rod", "Enchanting" }, { "Runed Arcanite Rod", "Enchanting" }, { "Gyromatic Micro-Adjustor", "Engineering" } }
-- Another profession's tools a profession also needs: engineers work
-- with a Blacksmith Hammer.
local TOOL_ALSO = { Blacksmithing = { "Engineering" } }
D.TOOLS = TOOLS

-- Which profession a tool is for (by item ID, else by name), or nil.
function D:ToolProfession(id, name)
    local prof = TOOLS[id]
    if not prof and name then
        for _, t in ipairs(TOOL_NAMES) do if name:find(t[1], 1, true) then return t[2] end end
    end
    return prof
end

-- Do you carry (or wear) a tool for this profession? Any version of it:
-- Forever's tools can have other item IDs than the classic ones.
function D:HasTool(prof)
    local found = false
    self:EachBagItem(function(_, _, link)
        if not found and self:ToolProfession(tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")) == prof then found = true end
    end)
    for slot = 16, 18 do
        local link = not found and GetInventoryItemLink("player", slot)
        if link and self:ToolProfession(tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")) == prof then found = true end
    end
    return found
end

reg("professionTool", 3, function(i)
    local own = D:ToolProfession(i.id, i.name)
    if not own then return nil end
    local plan = ns:ProfessionPlan() or {}
    for _, prof in ipairs({ own, unpack(TOOL_ALSO[own] or {}) }) do
        local planned = false
        for _, p in ipairs(plan) do if p.name == prof then planned = true end end
        if ns.api.Skill(prof) or planned then
            return { action = "keep", icon = PROF_ICON[prof], reason = "tool for " .. prof }
        end
    end
end)

-- Quest items (classID 12).
-- (0.35.722) A quest's item that a repeatable hand-in takes too: the yellow mark and the blue one, so you
-- know a real quest still wants it; once that's done, only the blue (Leftovers.lua). QuestIcons.lua.
local function questMarks(i, why)
    local QI = ns.questIcons
    local both = QI and i.id and QI.ItemRepeats(i.id, i.sellPrice)
    if both then return { action = "keep", reason = why .. "; a repeatable hand-in takes it too", icon = D.ICON_QUEST, icons = QI.BagMarks(true, true) } end
    return { action = "keep", reason = why, icon = D.ICON_QUEST }
end
reg("quest", 5, function(i)
    if i.classID == 12 then return questMarks(i, "quest item") end
end)

-- (26.53.11) A quest coming up doesn't keep what's cheap to buy back when its time comes: "I don't know that we
-- necessarily want to keep things that are easy to buy at the AH and that are cheap. So maybe we add a threshold."
-- Seven Lesser Mana Potions sat in the bags and bank of a level 40 for a level 60 writ. Not kept when all of it holds:
-- its quest isn't in your log, it's more than D.COMING_LEVELS levels above you, and what you hold of it costs less
-- than D.COMING_COST to buy again, by a price Flow has seen. No price, soulbound, or a quest whose level the data
-- doesn't say: kept as before. Never while the quest is a step of your route: Flow would send you to take it, then to
-- buy what it had just sold (Quests/QuestBuy.lua buys only for quests in your log).
D.COMING_LEVELS = 5
D.COMING_COST = 1000   -- copper: 10 silver
-- Pure. need: Quests' { level, inLog, later }; level: yours; held: how many you hold, bank too; each: copper to buy
-- one (nil: no price known); bound: soulbound; onRoute: its quest is a step now
function D.ComingLetGo(need, level, held, each, bound, onRoute)
    if type(need) ~= "table" or need.inLog or bound or onRoute then return false end
    if type(each) ~= "number" or each <= 0 or type(level) ~= "number" then return false end
    if (tonumber(need.level) or 0) <= level + D.COMING_LEVELS then return false end
    return (tonumber(held) or 0) * each < D.COMING_COST
end
-- What one costs to buy: the least of a vendor's price you've seen and the auction house's latest (nil: neither).
function D.BuyBackEach(id, link)
    local vendor = tonumber(ns.db.prices and ns.db.prices[id])
    local ah = tonumber(D:AuctionPrice(link))
    if vendor and vendor <= 0 then vendor = nil end
    if ah and ah <= 0 then ah = nil end
    return vendor and ah and math.min(vendor, ah) or vendor or ah
end
local function questOnRoute(need)
    local L = ns.leftovers
    local ok, on = pcall(function() return need.questID and L.OnRoute(need.questID, L.RouteKeys()) end)
    return ok and on or false
end
local function comingLetGo(i, need)
    if need.inLog or i.bound then return false end
    local level = ns.api.Safe(UnitLevel("player"))
    if type(level) ~= "number" or (tonumber(need.level) or 0) <= level + D.COMING_LEVELS then return false end
    local each = D.BuyBackEach(i.id, i.link)
    if not each then return false end
    local held = (tonumber(ns.api.Count(i.id)) or 0) + (tonumber(ns.skillPlan.BankCount(i.id)) or 0)
    if not D.ComingLetGo(need, level, held, each, i.bound, false) then return false end
    return D.ComingLetGo(need, level, held, each, i.bound, questOnRoute(need))
end
-- (26.53.70) Can it be had again when a quest does come? Not what's soulbound, a quest's own item, or anything Flow has seen
-- no price for. How much it comes to doesn't matter here: the quest is one your route won't send you to (Quests/QuestData.lua
-- Q.ComingRefused), and D.COMING_COST kept nine stacks of silk for it where one stack would have gone.
function D.EasyAgain(i)
    return not i.bound and i.classID ~= 12 and D.BuyBackEach(i.id, i.link) ~= nil
end

-- Needed by a quest you're on, or one coming up within a few levels.
reg("questNeeds", 6, function(i)
    local need = ns.quests and ns.quests.QuestItems and ns.quests:QuestItems()[i.id]
    if need and need.refused and not need.inLog and D.EasyAgain(i) and not questOnRoute(need) then
        i.cheapLater = ns.quests.ComingWords(need.refused, need.quest, need.level)
        return nil
    end
    if need and comingLetGo(i, need) then
        i.cheapLater = string.format("cheap to buy again for %s (level %d)", need.quest or "a quest coming up", need.level or 0)
        return nil
    end
    if need then
        local v = questMarks(i, need.inLog and ("for your quest: " .. (need.quest or "?"))
                or string.format("for an upcoming quest: %s (level %d)", need.quest or "?", need.level or 0))
        -- (26.51.44) A quest you're on keeps the number it asks for, in your bags; the rest goes by the usual
        -- rules (decideNew, D.KeepTotal). One coming up (or one on and one coming up), or one that doesn't say
        -- how many: all of it.
        local Q = ns.quests
        -- (26.53.70: one coming up that your route won't send you to adds nothing, unless it can't be had again.)
        if need.inLog and not need.later and not (need.laterOut and not D.EasyAgain(i)) and Q and Q.CountInLog then
            local ok, n = pcall(Q.CountInLog, Q, i.id)
            if ok and type(n) == "number" then v.keepCount, v.inBags = n, true end
        end
        return v
    end
end)

-- Class data: items to hold for class quests, e.g. Linen Cloth for Redemption.
reg("classKeep", 7, function(i)
    local d = ns:ClassData()
    local k = d and d.keepItems and d.keepItems[i.id]
    if k and (not k.untilLevel or UnitLevel("player") < k.untilLevel) then
        return { action = "keep", reason = k.why, icon = D.ICON_QUEST }
    end
end)

-- A material your skill has moved past (0.35.262). "I have Linen Cloth,
-- which says to keep for First Aid, but I'm past that and on the wool: it
-- should tell me to auction or vendor it." A levelling guide's step says the
-- skill range it's made in (use = { from, to }); once you're at the end of
-- every step that takes the item, that profession no longer wants it.
-- Pure: is this step behind you? (No range given: when it goes grey.)
function D.StepPast(step, rank)
    local to = ns.keepAmount.EndOf(step) or step.grey   -- (26.53.103: a step with several stretches gave an error)
    return to ~= nil and (rank or 0) >= to
end
-- Pure: the recipe that used to take the item, when every step of the guide
-- that takes it is behind you; nil while one still wants it, or none does.
function D.OutgrownBy(itemId, rank, guide)
    local last
    for _, step in ipairs((guide and guide.steps) or {}) do
        if step.mats and step.mats[itemId] then
            if not D.StepPast(step, rank) then return nil end
            last = step.recipe
        end
    end
    return last
end

-- Materials your professions use: exact recipes once you've opened that
-- profession's window, otherwise by kind of material.
local function professionMaterial(i)
    i.outgrown = nil
    i.notKept = nil
    -- (0.35.952, HeldMats.lua) more: how many a profession keeps for recipes you haven't learned yet;
    -- notes: what's said after such a recipe's name.
    local more, notes = {}, {}
    local HM = ns.heldMats
    -- Every profession you have that uses it (recipes you've seen in a
    -- profession window, Flow's levelling guides, then by kind of material).
    -- counted (26.53.103, PlanKeeps.lua): what the skill plan counts on, by profession.
    local found, order, planned, counted = {}, {}, {}, {}
    for _, p in ipairs(ns:ProfessionPlan() or {}) do planned[p.name] = true end
    -- (0.35.447, Professions.lua: a profession you gather with to sell keeps
    -- nothing; one you mean to take up later keeps its materials.)
    local PR = ns.professions
    -- (0.35.600: "keep for", as many crafts as you like: PR.KeptFor.)
    local function add(prof, what, fromGuide)
        -- Professions you have, and ones in your plan you haven't learned yet.
        if found[prof] then return end
        -- (26.53.95) Fish you sell while Cooking goes on with meat (ProfChoice.lua, PC.SIDE).
        local from = ns.profChoice and ns.profChoice.SoldFrom(prof, i)
        if from then
            i.notKept = i.notKept or {}
            i.notKept[prof] = ns.profChoice.SoldWhy(from, prof)
            return
        end
        if PR and PR.Keeps then
            if not PR.Keeps(ns.api.Skill(prof) ~= nil, planned[prof] == true, PR.KeptFor and PR.KeptFor(prof) or false, PR.ForGold(prof)) then return end
        elseif not (ns.api.Skill(prof) or planned[prof]) then return end
        local past = D.OutgrownBy(i.id, ns.api.Skill(prof) or 0, ns:Get("profGuide", prof))
        local plan = ns.planKeeps.Of(prof, i.id)
        counted[prof] = plan
        if past and plan and plan.beside > 0 then
            past, what, fromGuide = nil, plan.recipe or past, true   -- (past its stretch, and still made)
        end
        if past then
            i.outgrown = i.outgrown or {}
            i.outgrown[prof] = past
            return
        end
        if not fromGuide and type(what) == "string" then
            local KAx = ns.keepAmount
            if ns.api.Skill(prof) == nil then
                -- (0.35.952) A profession you haven't learned (in your plan, or "keep for"): only what
                -- its levelling guide takes in its first stretch is kept. A recipe off the guide was
                -- "can't tell", so all of it was kept: Swiftthistle "for Alchemy: Fermenter".
                -- (Where the guide does take it, the guide's loop below adds it, by the guide's recipe.)
                if KAx and D.HasGuide(prof) then
                    i.notKept = i.notKept or {}
                    i.notKept[prof] = D.NotLearnedText(prof, what, KAx.LATER_TO)
                    return
                end
            elseif HM and HM.Use and not (KAx and KAx.ODD[prof]) then
                -- (0.35.952) A profession of yours: every recipe that takes it, judged (HeldMats.lua).
                -- One you haven't learned keeps a bounded amount while it can be learned, and nothing
                -- when no trainer you've seen teaches it or it would be grey.
                local okU, use = pcall(HM.Use, prof, i.id)
                if okU and type(use) == "table" then
                    if use.drop then
                        -- (A levelling guide's step that takes it still adds it, below.)
                        i.notKept = i.notKept or {}
                        i.notKept[prof] = use.sell
                        return
                    else
                        what = use.recipe or what
                        more[prof], notes[prof] = use.more, use.why
                    end
                end
            end
        end
        -- (26.53.11) Kept for the guide's better recipe, which you haven't got: that one is named, and what's missing.
        -- "for First Aid: Silk Bandage" was said of an amount that's Heavy Silk Bandage's.
        if ns.api.Skill(prof) then
            local okB, better, why = pcall(ns.betterRecipe.For, prof, i.id)
            if okB and better then what, notes[prof] = better, why end
        end
        if plan and plan.why then notes[prof] = (notes[prof] and (notes[prof] .. ", and ") or "") .. plan.why end
        found[prof] = what or true
        if i.notKept then i.notKept[prof] = nil end
        order[#order + 1] = prof
    end
    -- (0.35.457: only a use by the profession it's filed under: K.RealUse.)
    local KA = ns.keepAmount
    local recorded = ns.db and ns.db.crafting
    local known = {}
    for prof, rec in pairs(type(recorded) == "table" and recorded or {}) do
        if type(rec) == "table" and type(rec.recipes) == "table" then known[prof] = rec.recipes end
    end
    for prof, recipe in pairs(ns.reagents and ns.reagents:UsedBy(i.id) or {}) do
        -- (0.35.655) an extra of a gathering profession isn't kept for (D.SkipExtra)
        if not D.SkipExtra(prof, recipe, KA and KA.ODD, D.GuideOf, D.KeepExtras())
            and (not KA or KA.RealUse(prof, recipe, i.id, known, D.GuideOf)) then
            add(prof, type(recipe) == "string" and recipe or nil)
        end
    end
    for _, use in ipairs(D.GuideUses(i.id)) do add(use[1], use[2], true) end
    -- By kind (cloth, herbs, meat) only for a profession Flow has no levelling guide for (0.35.656): one
    -- with a guide says what it takes. "Spider's Silk, Bolt of Linen Cloth: for First Aid: cloth": no
    -- bandage takes either, and both sat in the bank, kept.
    if i.classID == 7 and MATERIAL[i.subclassID] then
        for _, prof in ipairs(MATERIAL[i.subclassID]) do
            if not D.HasGuide(prof) then add(prof, MATERIAL_NAME[i.subclassID]) end
        end
    end
    if #order == 0 then return nil end
    local parts = {}
    for _, prof in ipairs(order) do
        local what = found[prof]
        parts[#parts + 1] = "for " .. prof .. (type(what) == "string" and (": " .. what) or "") .. ((PR and PR.KeptFor and PR.KeptFor(prof) and not ns.api.Skill(prof)) and string.format(" (you don't have %s: kept for later, by its tick in Flow Professions, enough to skill %d)", prof, KA and KA.LATER_TO or 75) or "")
            .. (notes[prof] and (" (" .. notes[prof] .. ")") or "")
    end
    -- How many those professions need, where Flow can tell (0.35.457,
    -- KeepAmount.lua): what's over it is sold (D:Decide, slot by slot).
    local cap
    if KA then
        cap = 0
        for _, prof in ipairs(order) do
            local rank, _, unsure = ns.api.Skill(prof)
            -- (0.35.654) Not learned, only kept for: its first stretch (KA.LATER_TO), not all of it.
            local upTo = (rank == nil) and KA.LATER_TO or nil
            local n = KA.Need(i.id, rank or 0, unsure, ns:Get("profGuide", prof), known[prof], D.IsMaterial, KA.ODD[prof],
                UnitFactionGroup and UnitFactionGroup("player") or nil, upTo, more[prof], counted[prof])
            if n == nil then cap = nil break end
            cap = cap + n
        end
    end
    -- Every profession it's for (0.35.473: "Peacebloom can be used for Herbalism,
    -- Cooking and First Aid, and because of that we're showing just a Cooking
    -- icon"): by name, so the same ones always show in the same order.
    table.sort(order)
    local icons = D.ProfIcons(order)
    return { action = "keep", icon = icons[1] or PROF_ICON[order[1]], icons = icons, reason = table.concat(parts, "; "), keepCount = cap }
end
-- (26.52.47) Asked up to three times for one verdict: by the leftover rule and the best-of-each-kind rule (does
-- a profession keep it?) and in its own turn, 1.2 ms each time and the dearest part of "bags: deciding an item".
-- One answer for the whole verdict now (i.memo, there only while verdictFor works on it).
reg("professionMaterial", 25, function(i)
    local memo = i.memo
    if not memo then return professionMaterial(i) end
    if memo.profession == nil then memo.profession = professionMaterial(i) or false end
    return memo.profession or nil
end)

-- Pure (0.35.655): is this use an extra of a profession that levels by gathering, not kept?
-- "Light Leather, Medium Leather: for Skinning: Camp Chair, Field Guide, Trapper's Workbench ... do I
-- really need these? Can't I just level skinning by skinning things?" You can: Skinning and Herbalism
-- (odd) level by gathering, and what their windows list are extras nobody needs to level. So those
-- materials go the way of any spare (the auction house) unless you tick "keep" (keepExtras). A recipe
-- on that profession's own levelling guide is still kept for.
--   guideOf(recipe) -> the profession whose guide has it
function D.SkipExtra(prof, recipe, odd, guideOf, keepExtras)
    if keepExtras or not (odd and odd[prof]) then return false end
    if type(recipe) == "string" and guideOf and guideOf(recipe) == prof then return false end
    return true
end
-- Pure: why a profession you haven't learned doesn't keep a material.
function D.NotLearnedText(prof, recipe, upTo)
    return string.format("%s's %s takes it, but you don't have %s and its first %d points take none", prof, tostring(recipe), prof, upTo or 75)
end
-- Pure: "Cooking's Westfall Stew takes it, but ...; ..." (nil: nothing to say).
function D.NotKeptText(notKept)
    local parts = {}
    for _, why in pairs(notKept or {}) do if type(why) == "string" then parts[#parts + 1] = why end end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, "; ") or nil
end
function D.HasGuide(prof)
    local g = prof and ns:Get("profGuide", prof)
    return type(g) == "table" and type(g.steps) == "table" and #g.steps > 0
end
function D.KeepExtras() return ns.db ~= nil and ns.db.sell ~= nil and ns.db.sell.keepExtras == true end
-- (0.35.829) A quest item you chose to sell is sold (ticked, as it comes), or the quest rules decide.
function D.SellQuestChoice() return not (ns.db and ns.db.sell and ns.db.sell.questChoiceKeeps == true) end
function D.SetSellQuestChoice(on)
    ns.db.sell = ns.db.sell or {}
    ns.db.sell.questChoiceKeeps = (not on) or nil
    D:Invalidate()
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Sell a quest item you chose to sell",
        tip = "Ticked: a quest item you told Flow to sell (Shift-click in the Flow Banker) is sold at the next vendor. "
            .. "Unticked: your choice doesn't sell quest items; Flow's quest rules decide (a quest item your log uses is kept).",
        get = D.SellQuestChoice, set = D.SetSellQuestChoice }
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Keep materials for Skinning and Herbalism extras",
        tip = "A Camp Chair, a Field Guide, an Incense Candle: things those windows can make. You level Skinning and "
            .. "Herbalism by gathering, so Flow sells their materials like any spare unless this is ticked.",
        get = D.KeepExtras, set = function(on) ns.db.sell = ns.db.sell or {}; ns.db.sell.keepExtras = on and true or nil end }
end

-- The levelling guides that take a material, in the guides' order: { { profession, the first recipe that takes it } }.
-- (26.52.47: looked up. Every step of every guide was read again for each item in your bags and bank.)
local guideUses
local NO_USES = {}
function D.GuideUses(id)
    if not guideUses then
        guideUses = {}
        for prof, g in ns:Each("profGuide") do
            for _, step in ipairs(g.steps or {}) do
                for mid in pairs(step.mats or {}) do
                    local l = guideUses[mid] or {}
                    guideUses[mid] = l
                    if not (l[#l] and l[#l][1] == prof) then l[#l + 1] = { prof, step.recipe } end
                end
            end
        end
    end
    return id and guideUses[id] or NO_USES
end

-- The profession whose levelling guide has a recipe of that name (nil: none).
local guideRecipes
function D.GuideOf(recipe)
    if not guideRecipes then
        guideRecipes = {}
        for prof, g in ns:Each("profGuide") do
            for _, step in ipairs(g.steps or {}) do
                if step.recipe and guideRecipes[step.recipe] == nil then guideRecipes[step.recipe] = prof end
            end
        end
    end
    return recipe and guideRecipes[recipe] or nil
end

-- Pure: the icons of a list of professions, without repeats, at most `max` (3).
function D.ProfIcons(profs, max, iconOf)
    local out, seen = {}, {}
    for _, prof in ipairs(profs or {}) do
        local tex = (iconOf or PROF_ICON)[prof]
        if tex and not seen[tex] and #out < (max or 3) then
            seen[tex] = true
            out[#out + 1] = tex
        end
    end
    return out
end

-- Is an item used in recipes (a bar, a bolt of cloth)? A recipe that makes one
-- isn't an extra: its materials have no amount.
local guideMats
function D.IsMaterial(id)
    if not id then return false end
    for prof in pairs(ns.reagents and ns.reagents:UsedBy(id) or {}) do
        if prof ~= "" then return true end
    end
    if not guideMats then
        guideMats = {}
        for _, g in ns:Each("profGuide") do
            for _, step in ipairs(g.steps or {}) do
                for mid in pairs(step.mats or {}) do guideMats[mid] = true end
            end
        end
    end
    return guideMats[id] == true
end

-- (26.51.44) Pure: how many a "keep" verdict keeps, when every reason it keeps for has an amount: a profession's
-- (v.keepCount, D.KeepAmount: your bank counts) and a quest you're on (the number it asks for, kept in your bags:
-- a quest counts only your bags). -> keep (bank counts), inBags, the words for what's over them; nil when any
-- reason keeps it all (a class quest, a quest coming up, a tool, a quest item the game won't let you sell).
-- (26.52.11, BagSweep.lua) A reason that only says what a thing is (D.PLAIN_KEEP: "a potion: for when a fight goes
-- wrong") keeps no amount of its own: beside one that has an amount it doesn't keep all of it. A why's bagKeep is how
-- many stay in your bags on top of its keepCount (the bank's: "a stack with you, a stack in the bank"), and its
-- keepWords say what the copies over it are more than ("more than the stack of your best potion Flow keeps").
D.PLAIN_KEEP = { consumablePurpose = true }
function D.KeepTotal(v)
    if type(v) ~= "table" or v.action ~= "keep" then return nil end
    local keep, inBags, quest, prof, any, own = 0, 0, false, false, false, nil
    for _, w in ipairs(v.whys or {}) do
        if w.action == "keep" and not (D.PLAIN_KEEP[w.rule or ""] and type(w.keepCount) ~= "number") then
            if type(w.keepCount) ~= "number" then return nil end
            if w.inBags then inBags = inBags + w.keepCount else keep = keep + w.keepCount end
            if type(w.bagKeep) == "number" then inBags = inBags + w.bagKeep end
            if w.rule == "questNeeds" then quest = true else prof = true end
            own = own or w.keepWords
            any = true
        end
    end
    if not any then return nil end
    local words = (quest and prof) and "more than your quests and professions need"
        or quest and "more than your quests need" or own or nil
    return keep, inBags, words
end

-- Pure: the verdict for what's over the amount your professions need.
function D.NoCopper() return ns.db ~= nil and ns.db.ah ~= nil and ns.db.ah.copper == false end
-- (26.51.44) words: what it's more than ("more than your quest needs"; nil: your professions, as before).
function D.SurplusVerdict(keepCount, keepReason, ahPrice, unsold, money, noCopper, check, words)
    local v = D.MaterialVerdict(string.format("%s (%d kept, %s)", words or "more than your professions need", keepCount or 0, tostring(keepReason or "")),
        ahPrice, unsold, money, noCopper, check)
    v.rule = "surplusMaterial"
    return v
end


-------------------------------------------------------------------------------
-- Leaner bags (0.35.176): "I want to keep my bags as empty as possible, just
-- what I need to quest and handle current professions, the rest can go."
-- Three rules that came out of going through one druid's 40 slots:
--   * the auction house only on a price Flow has seen, that beats the vendor
--     after the house's cut and the listing fee; without one, the vendor
--   * ammunition a class can't shoot
--   * spell reagents that belong to other classes
-------------------------------------------------------------------------------

-- Is the auction house worth it? Only on a price Flow has seen (ahPrice, per
-- item), and only when what's left after the house's cut and the listing fee
-- is at least twice the vendor's price and a silver more. "If it fails on
-- the AH the listing fee can eat the profit: before we know, just vendor."
--   The cut is 5%. The fee (lost when it doesn't sell) is taken as 30% of
--   the vendor price, classic's rate for a day's listing; not checked on
--   WoW: Forever, where Flow can't read auction prices yet anyway.
-- (0.35.524: the cut is the one your sale letters show, Ledger.lua's L.Cut:
-- 15% on 13 of 14 sales, where 5% was assumed. cut: given by the caller;
-- nil: D.AH_CUT.)
D.AH_CUT, D.AH_FEE = 0.05, 0.30
-- (26.53.73) house: nil: the one you're at, else your own side's (HouseFees.lua).
function D.Cut(house)
    local L = ns.ledger
    local ok, c = pcall(L and L.Cut or function() return D.AH_CUT end, house)
    return ok and tonumber(c) or D.AH_CUT
end
-- (0.35.917) Pure: the least cheapest listing that's worth it: what's left after the cut and the fee
-- (net = listing x (1 - cut) - fee x vendor) at least twice the vendor's price and a silver more. The
-- rule and the words both read this one number, so "Flow auctions it from about 61s" is what it
-- decides by. ("I just sold a bunch of stuff and the AH had it for more, so what is the criteria":
-- the reason said only "the auction house wouldn't pay enough more than a vendor".)
function D.AuctionNeed(vendorPrice, cut)
    vendorPrice = math.max(0, tonumber(vendorPrice) or 0)
    local keep = 1 - (cut or D.AH_CUT)
    if keep <= 0 then return math.huge end
    return math.max(vendorPrice * (2 + D.AH_FEE), vendorPrice * (1 + D.AH_FEE) + 100) / keep
end
function D.WorthAuction(ahPrice, vendorPrice, cut)
    if type(ahPrice) ~= "number" or ahPrice <= 0 then return false end
    return ahPrice >= D.AuctionNeed(vendorPrice, cut) - 1e-6
end

-- (0.35.917) Pure: the numbers a vendor-or-auction verdict went by, kept on it (v.price) for the words
-- wherever it shows: ah (copper; nil: none seen), vendor, need (D.AuctionNeed), at (when Flow read the
-- price; nil: not known), own (false: Auctionator's), worth (D.WorthAuction's answer), held (no price,
-- and held for the auction house by the setting).
-- (26.52.31) A price seen of 0c (p.zero) is known, not missing: it isn't held for the auction house, and the reason
-- says what was seen.
function D.PriceFacts(ahPrice, vendorPrice, cut, seen, held)
    local ah = type(ahPrice) == "number" and ahPrice > 0 and ahPrice or nil
    local zero = type(ahPrice) == "number" and ahPrice < 1 or nil
    seen = type(seen) == "table" and seen or {}
    return { ah = ah, zero = zero, vendor = math.max(0, tonumber(vendorPrice) or 0), need = D.AuctionNeed(vendorPrice, cut),
             at = seen.at, own = seen.own, worth = D.WorthAuction(ah, vendorPrice, cut), held = (not ah and not zero and held) or nil }
end
local function ago(seconds)
    local AH = ns.auction
    if AH and AH.Ago then return AH.Ago(seconds) end
    return string.format("%d h ago", math.floor(math.max(0, seconds or 0) / 3600))
end
local function coins(money, c) return (money or ns.Money)(math.floor((tonumber(c) or 0) + 0.5)) end
local function vendorWords(p, money)
    return p.vendor > 0 and ("vendor " .. coins(money, p.vendor)) or "no vendor price"
end
-- Pure: where the price came from and how old it is: "any suffix, seen 1 day ago" (Flow's own reads keep
-- the cheapest listing of the item whatever its suffix). nil: no price. now: time().
function D.PriceSeen(p, now)
    if type(p) ~= "table" or not p.ah then return nil end
    if p.own == false then return "Auctionator's price" end
    if p.at and now then return "any suffix, seen " .. ago(now - p.at) end
    return "any suffix"
end
-- Pure: the short words, part of the verdict's reason (no age: a verdict is kept a while):
-- "vendor 25.2s, cheapest listing 28s: Flow auctions it from about 61s".
function D.PriceReason(p, money)
    if type(p) ~= "table" then return nil end
    if not p.ah then
        if p.zero then return "the auction house's cheapest is " .. coins(money, 0) .. ": worth nothing there; " .. vendorWords(p, money) end
        if p.held then return "no auction price seen yet (" .. vendorWords(p, money) .. "): check the auction house before vendoring" end
        return "no auction price seen yet: " .. vendorWords(p, money)
    end
    if p.worth then return string.format("cheapest listing %s, %s: worth posting", coins(money, p.ah), vendorWords(p, money)) end
    return string.format("%s, cheapest listing %s: Flow auctions it from about %s", vendorWords(p, money), coins(money, p.ah),
        coins(money, math.ceil(p.need)))
end
-- Pure: all of it, for a tooltip and the sell log: "Vendor 25.2s. Cheapest listing 28s (any suffix, seen
-- 1 day ago). Flow auctions it from about 61s." now: time().
function D.PriceWords(p, now, money)
    if type(p) ~= "table" then return nil end
    local vendor = vendorWords(p, money)
    if not p.ah then
        if p.zero then return "The auction house's cheapest is " .. coins(money, 0) .. ": worth nothing there. " .. vendor:sub(1, 1):upper() .. vendor:sub(2) .. "." end
        if p.held then return "No auction price seen yet (" .. vendor .. "): check the auction house before vendoring." end
        return "No auction price seen yet: " .. vendor .. "."
    end
    local seen = D.PriceSeen(p, now)
    local listing = "Cheapest listing " .. coins(money, p.ah) .. (seen and (" (" .. seen .. ")") or "")
    if p.worth then return listing .. ", " .. vendor .. ": worth posting." end
    return string.format("%s%s. %s. Flow auctions it from about %s.", vendor:sub(1, 1):upper(), vendor:sub(2), listing,
        coins(money, math.ceil(p.need)))
end

-- With no price known: the vendor (the default), or hold it for the auction
-- house as Flow used to ("Sell what has no auction price", Flow Settings).
function D.VendorUnpriced() return not (ns.db.sell and ns.db.sell.vendorUnpriced == false) end

-- The verdict for something tradeable that could go to the auction house:
-- there on a price that's worth it, else to the vendor (or held, by the
-- setting). what: "crafting material none of your professions use"...
--   -> verdict. ahCandidate marks what the price scan should look up.
-- (0.35.917: the reason says the numbers, D.PriceReason; v.price keeps them for the words with the
-- price's age. seen: { at, own }, D:AuctionQuote's.)
function D.AuctionOrVendor(ahPrice, vendorPrice, what, vendorUnpriced, money, cut, seen)
    local p = D.PriceFacts(ahPrice, vendorPrice, cut, seen, not vendorUnpriced)
    local action = (p.worth or p.held) and "ah" or "sell"
    return { action = action, ahCandidate = true, price = p, reason = tostring(what) .. "; " .. D.PriceReason(p, money) }
end

local function auctionOrVendor(i, what)
    -- It kept coming back unsold until the deposits ate the gain (Posting.lua):
    -- to the vendor, and the reason says so.
    local P = ns.posting
    local id = i.link and tonumber(i.link:match("item:(%d+)"))
    if P and P.GaveUp and id then
        local gave, why = P.GaveUp(id)
        if gave then return { action = "sell", reason = what .. "; " .. why .. ": to a vendor" } end
    end
    local price, at, own = D:AuctionQuote(i.link)
    return D.AuctionOrVendor(price, i.sellPrice, what, D.VendorUnpriced(),
        ns.auction and ns.auction.Money or nil, D.Cut(), { at = at, own = own })
end
-- (26.52.11) For rules in other files (BagSweep.lua): something tradeable that goes, the auction house or a vendor.
D.SaleOf = auctionOrVendor

-- Ammunition (arrows, bullets) for a class that can't shoot it.
D.SHOOTS = { HUNTER = true, WARRIOR = true, ROGUE = true }
function D.AmmoIsUseless(classID, class) return classID == 6 and not D.SHOOTS[class or ""] end
reg("ammoNotYours", 23, function(i)
    local _, class = UnitClass("player")
    if D.AmmoIsUseless(i.classID, class) and i.sellPrice > 0 then
        return { action = "sell", reason = "ammunition your class can't shoot" }
    end
end)

-- Spell reagents, by the classes whose spells use them (by name: Forever's
-- item numbers can differ). Add more: ns:Register("classReagent", name, { CLASS = true }).
for name, classes in pairs({
    ["Light Feather"] = { MAGE = true, PRIEST = true },           -- Slow Fall, Levitate
    ["Rune of Teleportation"] = { MAGE = true },
    ["Rune of Portals"] = { MAGE = true },
    ["Arcane Powder"] = { MAGE = true },
    ["Holy Candle"] = { PRIEST = true },
    ["Sacred Candle"] = { PRIEST = true },
    ["Ankh"] = { SHAMAN = true },
    ["Symbol of Divinity"] = { PALADIN = true },
    ["Flash Powder"] = { ROGUE = true },
    ["Maple Seed"] = { DRUID = true }, ["Stranglethorn Seed"] = { DRUID = true }, ["Ashwood Seed"] = { DRUID = true },
    ["Hornbeam Seed"] = { DRUID = true }, ["Ironwood Seed"] = { DRUID = true },
    ["Wild Berries"] = { DRUID = true }, ["Wild Thornroot"] = { DRUID = true },
}) do ns:Register("classReagent", name, classes) end

-- Pure: is it a spell reagent of other classes only? (nil: not a reagent Flow knows.)
function D.ReagentOfOthers(name, class, classesOf)
    local classes = classesOf(name)
    if not classes then return nil end
    return not classes[class or ""]
end
-- (After the profession rules, so a reagent one of your recipes uses stays.)
reg("otherClassReagent", 26, function(i)
    local _, class = UnitClass("player")
    if i.sellPrice > 0 and D.ReagentOfOthers(i.name, class, function(n) return ns:Get("classReagent", n) end) then
        return { action = "sell", reason = "a spell reagent for other classes" }
    end
end)

-- Flow Settings, "Loot and selling".
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "bags",
        label = "Sell what has no auction price",
        note = "(off: hold green items for the auction house)",
        tip = "Green gear you have no use for goes to the auction house only when Flow has seen a "
            .. "price there that beats the vendor after the house's cut and the listing fee (a listing that doesn't "
            .. "sell costs you the fee). With no price known they're sold to a vendor. Off: they're held with the "
            .. "auction house mark until you've looked, as Flow used to do. Crafting materials go to the auction house unless "
            .. "a vendor pays about as much (after the house's cut and the deposit); with no price yet they're looked up there first. "
            .. "One cheap listing doesn't send a material to a vendor when it was a few odd units, or old, and you've sold it for more "
            .. "in the last 30 days: it's kept until it's looked up again at the auction house, and then it's listed or it's a vendor's.",
        get = function() return D.VendorUnpriced() end,
        set = function(on) ns.db.sell.vendorUnpriced = on and true or false; D:Invalidate() end,
    })
end

-- Crafting materials (trade goods) that none of your professions, learned
-- or planned, use, or that your skill is past: the auction house, never a
-- vendor. "I don't want this to sell any professional materials. That should
-- all go on the auction house." With a price Flow has seen, the reason gives
-- it; one that keeps coming back unsold says so, and still isn't vendored.
-- Quest and class-quest needs were checked before this.
-- Pure: "your First Aid is past it (Heavy Linen Bandage)".
function D.OutgrownText(outgrown)
    local parts = {}
    for prof, recipe in pairs(outgrown or {}) do parts[#parts + 1] = string.format("your %s is past it (%s)", prof, recipe) end
    table.sort(parts)
    return #parts > 0 and table.concat(parts, "; ") or nil
end
-- Pure: the verdict for such a material. what: why no profession of yours
-- wants it; ahPrice: Flow's price each (nil: none seen); unsold: why it
-- keeps coming back from the auction house (nil: it doesn't).
--   noCopper (0.35.471): this auction house has refused a price under a
--   silver (Posting.lua): what's worth less than one each can't be listed
--   there, so it goes to a vendor and says so.
-- (26.51.2) check: Flow Auctions' one rule for it (Posting.lua P.Check: { pays, ask, net, need }; nil: not
-- asked, or no price to ask from). One that doesn't pay is the vendor's, here as in Flow Auctions' list: "it
-- looks like it wants me to sell them, but then it doesn't give me the option when I'm at the auction house".
-- With no price seen, it's held for the auction house and says it's looked up there first (no price made up).
function D.MaterialVerdict(what, ahPrice, unsold, money, noCopper, check)
    money = money or ns.Money
    -- (26.52.31) Given up on at the auction house (unsold: Posting.lua P.GaveUp's words): to a vendor, as for loot
    -- (auctionOrVendor), and marked to drop where vendors refuse it (refusedGuard). It only said so in the reason and
    -- went on marking it for the auction house: a Craftsman's Writ back unsold 28 times was still "Auction house".
    if unsold then
        return { action = "sell", ahCandidate = true, reason = string.format("%s; %s: to a vendor", what, unsold) }
    end
    -- (26.52.31) A price Flow has seen of nothing (0c): known, and worth nothing there. It said "no auction price
    -- known yet" under a tooltip that showed the 0c, and kept it for the auction house.
    if type(ahPrice) == "number" and ahPrice < 1 then
        return { action = "sell", ahCandidate = true, reason = string.format("%s; the auction house's cheapest is %s: worth nothing there, to a vendor",
            what, money(0)) }
    end
    if noCopper and type(ahPrice) == "number" and ahPrice > 0 and ahPrice < 100 then
        return { action = "sell", noPost = true, reason = string.format("%s; worth %s each, and this auction house takes no price under a silver: to a vendor",
            what, money(math.floor(ahPrice))) }
    end
    -- (26.51.27) What the rule went by, said in the reason (SellEvidence.lua): Wild Steelbloom and Heavy Leather
    -- went to a vendor on one cheapest listing five hours old, while Flow had sold them for more.
    local SE = ns.sellEvidence
    local ago = ns.auction and ns.auction.Ago or nil
    local went = (type(check) == "table" and SE and SE.Words and check.need and check.seen) and (" (" .. SE.Words(check, money, ago) .. ")") or ""
    if type(check) == "table" and check.hold then
        return { action = "ah", ahCandidate = true, check = check, reason = string.format("%s; %s, and %s: %s%s",
            what, SE.Against(check, money), SE.WhyHeld(check, money), SE.UntilWords(check, ago), went) }
    end
    -- (26.53.8) Looked up at the auction house, and nobody else lists it: there at what yours sold for, else a vendor's.
    -- One a vendor won't buy, or a rare one, isn't thrown away for that: it says so, and it's looked up at each visit.
    if type(check) == "table" and check.none then
        if check.pays then
            return { action = "ah", ahCandidate = true, check = check, reason = string.format(
                "%s; nobody else lists it at the auction house now, and %s: listed at about that%s", what, SE.WhyHeld(check, money), went) }
        end
        if check.rare or (check.vendor or 0) <= 0 then
            return { action = "ah", ahCandidate = true, check = check, reason = string.format(
                "%s; nobody else lists it at the auction house now, and %s: Flow looks again at each visit%s", what,
                check.rare and "it's rare, so it isn't sold to a vendor unpriced" or "no vendor buys it", went) }
        end
        return { action = "sell", ahCandidate = true, check = check, reason = string.format(
            "%s; nobody else lists it at the auction house now, and you haven't sold it for enough over a vendor's %s: to a vendor%s", what,
            money(math.floor(check.vendor)), went) }
    end
    if type(check) == "table" and check.pays == false then
        return { action = "sell", ahCandidate = true, check = check, reason = string.format(
            "%s; cheapest listing %s, a vendor pays %s: %sposted at %s it would leave about %s after the house's cut and the deposit, and Flow wants %s (a tenth more than a vendor): to a vendor%s",
            what, money(math.floor(ahPrice or 0)), money(math.floor(check.vendor or 0)),
            (tonumber(ahPrice) or 0) > (check.vendor or 0) and "more than a vendor, but too little: " or "",
            money(math.floor(check.ask or 0)), money(math.max(0, math.floor(check.net or 0))), money(math.ceil(check.need or 0)), went) }
    end
    local reason = what .. "; no auction price known yet: Flow looks it up at the auction house before it's posted"
    if type(check) == "table" and check.from == "past" and check.past then
        reason = string.format("%s; about %s each at the auction house: the cheapest (%s) is %s, the price past %s pays%s",
            what, money(math.floor(check.past)), money(math.floor(ahPrice or 0)),
            check.book and check.book.mn > (check.seen or 0) and "yours or gone already" or "only a few units",
            check.book and check.book.mn > (check.seen or 0) and "it" or "them", went)
    elseif type(ahPrice) == "number" and ahPrice > 0 then
        reason = string.format("%s; about %s each at the auction house", what, money(math.floor(ahPrice)))
    end
    if unsold then reason = reason .. " (" .. unsold .. ")" end
    return { action = "ah", ahCandidate = true, reason = reason, check = type(check) == "table" and check or nil }
end
-- Flow Auctions' rule for an item (Posting.lua P.Check), or nil (no price, or Flow Auctions not loaded).
-- (26.51.27) name, at: the item's name and when its price was seen. When the cheapest alone doesn't pay, what
-- else Flow knows is gathered (SellEvidence.lua SE.Gather: its book, your sales, a week's median) and weighed.
function D.CheckOf(id, ahPrice, vendor, name, at)
    local P = ns.posting
    local SE = ns.sellEvidence
    -- (26.53.8) No price at all: only a look-up that found nobody listing it says something (else it's looked up first).
    if P and id and ahPrice == nil and SE and SE.Gather then
        local okE, ev = pcall(SE.Gather, id, name, at)
        if not (okE and type(ev) == "table" and ev.none) then return nil end
        local okW, c = pcall(P.Weigh, id, nil, vendor, ev)
        return okW and D.MarkRare(c, id) or nil
    end
    if not (P and P.Check and id and type(ahPrice) == "number" and ahPrice > 0) then return nil end
    local ok, c = pcall(P.Check, id, ahPrice, vendor, { at = at })
    if not ok then return nil end
    if type(c) == "table" and not c.pays and SE and SE.Gather then
        local okE, ev = pcall(SE.Gather, id, name, at)
        if okE and type(ev) == "table" then
            local ok2, c2 = pcall(P.Check, id, ahPrice, vendor, ev)
            if ok2 and type(c2) == "table" then c = D.MarkRare(c2, id) end
        end
    end
    return c
end
-- (26.53.8) A check of something nobody lists: is it a rare one? (Only asked then.)
function D.MarkRare(c, id)
    if type(c) == "table" and c.none and not c.pays then
        local ok, _, _, q = pcall(ns.api.ItemInfo, id)
        c.rare = ok and (tonumber(q) or 0) >= 3 or nil
    end
    return c
end

-- (26.51.27) Flow Seller's guard: a tradeable crafting material that another rule would send to a vendor stays
-- for the auction house when you sold it for enough over a vendor in the last SE.DAYS days and no current price
-- says otherwise (SE.Weigh's "hold"), and (26.53.8) once that look says it pays: it was held for that look, and
-- without this the vendor got it for having gone up. Not for your own choice, what can't be posted here (v.noPost), what Flow
-- Auctions gave up on (its unsold deposits ate the gain), or a verdict the one rule already weighed (v.check).
-- Pure: item: D:Describe's; check: SE.Weigh's for it (nil: none). -> the verdict, changed or not.
D.GUARD_SKIP = { yourChoice = true, experiment = true }
function D.GuardApplies(v, item)
    return type(v) == "table" and v.action == "sell" and type(item) == "table" and item.classID == 7 and not item.bound
        and (item.sellPrice or 0) > 0 and not v.check and not v.noPost and not D.GUARD_SKIP[v.rule or ""]
end
function D.KeepSold(v, item, check, money)
    if not (D.GuardApplies(v, item) and type(check) == "table" and (check.hold or (check.pays and check.sold))) then return v end
    local SE = ns.sellEvidence
    local ago = ns.auction and ns.auction.Ago or nil
    money = money or ns.Money
    v.action, v.ahCandidate, v.check, v.guarded = "ah", true, check, v.rule
    v.reason = string.format("%s; but %s%s: %s (%s)", tostring(v.reason), check.hold and (SE.Against(check, money) .. ", and ") or "", SE.WhyHeld(check, money),
        check.hold and SE.UntilWords(check, ago) or string.format("the auction house, at about %s each", money(math.floor(check.ask or 0))), SE.Words(check, money, ago))
    if type(v.whys) == "table" and type(v.whys[1]) == "table" then v.whys[1].action, v.whys[1].reason = v.action, v.reason end
    return v
end
guardSold = function(self, v, item, link)
    if not D.GuardApplies(v, item) then return v end
    local P, SE = ns.posting, ns.sellEvidence
    if not (P and SE and SE.Gather and SE.Weigh) then return v end
    if P.GaveUp and P.GaveUp(item.id) then return v end
    local ah, at = self:AuctionQuote(link)
    local ok, check = pcall(function() return P.Weigh(item.id, ah, item.sellPrice, SE.Gather(item.id, item.name, at)) end)
    if not ok then return v end
    return D.KeepSold(v, item, check, ns.auction and ns.auction.Money or nil)
end
reg("unusedMaterial", 27, function(i)
    if i.classID ~= 7 then return nil end
    -- (0.35.952) and why a recipe that takes it doesn't keep it (not learned, nowhere to learn it): D.NotKeptText.
    local past, unlearned = D.OutgrownText(i.outgrown), D.NotKeptText(i.notKept)
    local what = (past and unlearned and (past .. "; " .. unlearned)) or past or unlearned or "crafting material none of your professions use"
    local unsold
    local P = ns.posting
    if P and P.GaveUp and i.id then
        local gave, why = P.GaveUp(i.id)
        if gave then unsold = why end
    end
    local ah, ahAt = D:AuctionQuote(i.link)
    return D.MaterialVerdict(what, ah, unsold, ns.auction and ns.auction.Money or nil, D.NoCopper(), D.CheckOf(i.id, ah, i.sellPrice, i.name, ahAt))
end)

-- Gear you should wear now.
reg("equip", 10, function(i)
    local g = i.gear
    if not (g and g.canUse) then return nil end
    local role = ns:LevelingRole()
    -- (26.52.121: and than what you have on, when your saved set is behind it: else the one you took off is next.)
    if g.diffs[role] >= ns.UPGRADE_STEP and i.minLevel <= UnitLevel("player") and ns.gear:BeatsWorn(g, role) then
        return { action = "equip", reason = string.format("+%d %s", g.diffs[role] + 0.5, ns.ROLE_LABEL[role]) }
    end
end)

-- Part of a gear set.
reg("inSet", 15, function(i)
    local sets = ns.gear and ns.gear.sets
    local roles = sets and sets:RolesContaining(i.link) or {}
    -- Only a set you keep counts ("Keep set for" on your bags, KeepSets.lua).
    if ns.keepSets then roles = ns.keepSets.KeptOf(roles, ns.keepSets.Keeps) end
    if #roles > 0 then
        local names = {}
        for _, r in ipairs(roles) do names[#names + 1] = ns:RoleName(r) end
        return { action = "keep", reason = "in your " .. table.concat(names, " / ") .. " set" }
    end
end)

-- Grey items: always junk.
reg("junk", 20, function(i)
    if i.quality == 0 then return { action = "sell", reason = "junk" } end
end)

-------------------------------------------------------------------------------
-- Food and drink you've outgrown: when you carry at least KEEP_BETTER of a
-- better tier of the same kind (food, or drink) for your level, the weaker
-- kind is sold. Tiers go by the level the item needs (Tough Jerky 5, Haunch
-- of Meat 15...): a step of 5+ levels is a better tier.
-------------------------------------------------------------------------------
local KEEP_BETTER, TIER_STEP = 10, 5
local function consumableKind(id)
    local spell = C_Item and C_Item.GetItemSpell and C_Item.GetItemSpell(id)
    if not spell and GetItemSpell then spell = GetItemSpell(id) end
    if type(spell) ~= "string" then return nil end
    if spell:find("Drink") then return "drink" end
    if spell:find("Food") then return "food" end
end
D.ConsumableKind = consumableKind
-- What you carry, per kind: { food = { {id, level, count}... }, drink = ... }
local carried, carriedFor
local function carriedConsumables()
    local level = UnitLevel("player")
    if carried and carriedFor == level and next(cache) ~= nil then return carried end
    carried, carriedFor = { food = {}, drink = {} }, level
    local seen = {}
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        if id and not seen[id] then
            seen[id] = true
            local kind = consumableKind(id)
            if kind then
                local minLevel = select(5, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(link)) or 0
                table.insert(carried[kind], { id = id, level = minLevel, count = ns.api.Count(id), restore = D.RestoreOfLink(link, kind) })
            end
        end
    end)
    return carried
end
-- The best tier you carry enough of, for a kind: its level, or nil.
function D:BestConsumableTier(kind)
    local e = D.BestCarried(carriedConsumables()[kind], UnitLevel("player"))
    return e and e.level, e
end
-- Pure: the best tier you carry KEEP_BETTER or more of, at your level: its entry ({ id, level, count, restore }).
function D.BestCarried(list, level)
    local best
    for _, e in ipairs(list or {}) do
        if e.level <= (level or 0) and (e.count or 0) >= KEEP_BETTER and (not best or e.level > best.level) then best = e end
    end
    return best
end
-- Pure (0.35.1028): is it outgrown? Its level is a tier (TIER_STEP) or more below the better one you carry
-- enough of, and it doesn't restore more than that one: a food that heals more is still the best you have,
-- whatever level it asks. (Goblin Deviled Clams were sold with nothing said but "outgrown".)
function D.Outgrown(minLevel, restore, better)
    if type(better) ~= "table" or (minLevel or 0) + TIER_STEP > (better.level or 0) then return false end
    if restore and better.restore and restore > better.restore then return false end
    return true
end
-- Pure: the reason's words, naming the better one. name: its name (nil: not known yet).
function D.OutgrownFoodText(kind, minLevel, better, name)
    return string.format("outgrown: %s for level %d; you carry %d %s (level %d%s)", kind, minLevel or 0, better.count or KEEP_BETTER,
        name or ("better " .. kind), better.level or 0, better.restore and (", restores " .. better.restore) or "")
end
-- (0.35.1031) Pure: what a food's Well Fed buff gives, in words ("+6 Stamina, +6 Spirit"), or nil when it
-- has none. gain: BuffItems' WellFedGain ({ Stamina = 6, mp5 = 3 }).
D.FED_NAMES = { AttackPower = "Attack Power", SpellDamage = "Spell Damage", mp5 = "mana every 5 sec", hp5 = "health every 5 sec" }
function D.FedWords(gain)
    if type(gain) ~= "table" then return nil end
    local keys = {}
    for k in pairs(gain) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do parts[#parts + 1] = string.format("+%s %s", tostring(gain[k]), D.FED_NAMES[k] or k) end
    return #parts > 0 and table.concat(parts, ", ") or nil
end
-- Pure: the words added to a food's sell reason when it has a Well Fed buff. isFed: its tooltip says
-- "well fed"; gain: what the buff gives (may be empty when Flow can't read the numbers).
-- "I think the food buff is too low, but it's still a food buff, so why?" Flow keeps food for the healing:
-- a buff doesn't keep it on its own, and the reason now says so.
function D.FedNote(isFed, gain)
    if not isFed then return "" end
    local words = D.FedWords(gain)
    return string.format("; its Well Fed buff%s doesn't keep it on its own", words and (" (" .. words .. ")") or "")
end
-- The note for an item link (its tooltip read through Flow's gear reader).
function D.FedNoteOf(link)
    local BI = ns.buffItems
    if not (link and BI and ns.gear and ns.gear.TooltipLines) then return "" end
    local ok, lines = pcall(ns.gear.TooltipLines, ns.gear, link)
    if not (ok and type(lines) == "table") then return "" end
    local text = {}
    for _, l in ipairs(lines) do text[#text + 1] = type(l) == "table" and l.left or l end
    local okF, fed = pcall(BI.IsBuffFood, text)
    local okG, gain = pcall(BI.WellFedGain, text)
    return D.FedNote(okF and fed, okG and gain or nil)
end
reg("outgrownConsumable", 22, function(i)
    if i.classID ~= 0 or not i.id then return nil end
    local kind = consumableKind(i.id)
    if not kind then return nil end
    local _, better = D:BestConsumableTier(kind)
    if D.Outgrown(i.minLevel, D.RestoreOfLink(i.link, kind), better) then
        local okN, name = pcall(function() return (ns.api.ItemInfo(better.id)) end)
        return { action = "sell", reason = D.OutgrownFoodText(kind, i.minLevel, better, okN and name or nil) .. (kind == "food" and D.FedNoteOf(i.link) or "") }
    end
end)

-------------------------------------------------------------------------------
-- Food and drink too weak to be worth a slot (0.35.484)
--
-- "Flow is suggesting that we keep all of these Strider Stews ... they only
-- feed 58 health over 18 seconds. I have 1,180 health, and the most recent
-- foods are like this Moist Cornbread, which is 530 over 24 ... I don't want
-- to keep a bunch of stuff that isn't that useful." The rule above only sells
-- a weaker food once you carry ten of a better one. This one needs no better
-- food in your bags:
--   * it was made for someone 20 or more levels below you (two tiers back), or
--   * it restores a quarter or less of the best food (or drink) you carry.
-- After the profession rule, so food a recipe of yours still uses stays. Not
-- for a hunter's food: a pet eats what its master wouldn't.
-------------------------------------------------------------------------------
D.OLD_FOOD_LEVELS, D.WEAK_SHARE = 20, 0.25
-- Pure: what a food or drink restores, from its tooltip's lines ({ left = text }).
function D.RestoreOf(lines, kind)
    local word = kind == "drink" and "mana" or "health"
    for _, l in ipairs(lines or {}) do
        local text = type(l) == "table" and l.left or l
        if type(text) == "string" then
            local n = text:match("[Rr]estores ([%d,%.]+) " .. word)
            if n then return tonumber((n:gsub("[,%.]", ""))) end
        end
    end
    return nil
end
-- (26.53.11) Pure: the share of your health (or mana) one gives back, in percent, when its tooltip says it that way:
-- "Restores 5% of your health and mana per second for 20 sec." is 100. A fruitcake read as "?" and was called weaker
-- than a Wild Hog Shank.
function D.RestorePercent(lines, kind)
    local word = kind == "drink" and "mana" or "health"
    for _, l in ipairs(lines or {}) do
        local text = type(l) == "table" and l.left or l
        local s = type(text) == "string" and text:match("[Rr]estores [%d%.]+%%[^%.]*") or nil
        if s and s:find(word, 1, true) then
            local n = tonumber(s:match("([%d%.]+)%%")) or 0
            local secs = tonumber(s:match("for (%d+) sec")) or tonumber(s:match("over (%d+) sec"))
            local each = (s:find("per sec", 1, true) or s:find("every sec", 1, true) or s:find("each sec", 1, true)) and 1
                or tonumber(s:match("every (%d+) sec"))
            if each and each > 0 and secs then n = n * secs / each end
            return n > 0 and math.min(n, 100) or nil
        end
    end
    return nil
end
-- How much health (or mana) you have when full. WoW: Forever can hide it: then a rough guess by your level, only good
-- enough to tell a food that fills all of it from one that fills a part.
D.HEALTH_A_LEVEL = 50
function D.FullBar(kind)
    local A = ns.api
    local ok, n = pcall(function()
        if kind == "drink" then return A.Safe(UnitPowerMax("player", 0)) end
        return A.Safe(UnitHealthMax("player"))
    end)
    if ok and type(n) == "number" and n > 0 then return n end
    return (A.Safe(UnitLevel("player")) or 1) * D.HEALTH_A_LEVEL
end
function D.RestoreOfLink(link, kind)
    if not (link and ns.gear and ns.gear.TooltipLines) then return nil end
    local ok, lines = pcall(ns.gear.TooltipLines, ns.gear, link)
    if not ok then return nil end
    local n = D.RestoreOf(lines, kind)
    local share = not n and D.RestorePercent(lines, kind) or nil
    return n or (share and math.floor(share / 100 * D.FullBar(kind) + 0.5)) or nil
end
-- Pure: is it too weak to keep? -> "level" | "restore" | nil
--   minLevel: the level it needs (0 or nil: not known); restore, best: what it
--   and the best of its kind you carry restore (nil: not known)
function D.WeakConsumable(minLevel, level, restore, best, class, kind)
    if kind == "food" and class == "HUNTER" then return nil end
    if (minLevel or 0) > 0 and level and level - minLevel >= D.OLD_FOOD_LEVELS then return "level" end
    if restore and best and restore <= best * D.WEAK_SHARE then return "restore" end
    return nil
end
-- Pure: the reason's words.
function D.WeakText(why, kind, minLevel, level, restore, best)
    local what = kind == "drink" and "mana" or "health"
    if why == "level" then
        return string.format("%s for level %d, too weak at %d%s", kind == "drink" and "a drink" or "food", minLevel, level,
            restore and string.format(" (restores %d %s)", restore, what) or "")
    end
    return string.format("restores %d %s: a quarter or less of the best %s you carry (%d)", restore, what, kind, best)
end
-- The most any food (or drink) you carry restores.
function D:BestRestore(kind)
    local best
    for _, e in ipairs(carriedConsumables()[kind] or {}) do
        if e.restore and e.level <= UnitLevel("player") and (not best or e.restore > best) then best = e.restore end
    end
    return best
end
reg("weakConsumable", 25.5, function(i)
    if i.classID ~= 0 or not i.id then return nil end
    local kind = consumableKind(i.id)
    if not kind then return nil end
    local level = UnitLevel("player")
    local restore = D.RestoreOfLink(i.link, kind)
    local best = D:BestRestore(kind)
    local why = D.WeakConsumable(i.minLevel, level, restore, best, select(2, UnitClass("player")), kind)
    if not why then return nil end
    return { action = "sell", reason = D.WeakText(why, kind, i.minLevel or 0, level, restore, best) .. (kind == "food" and D.FedNoteOf(i.link) or "") }
end)

-- Only another class can use it (0.35.270). "I have a ton of these mage
-- scrolls and nothing says what to do with them." Their tooltip does:
-- "Classes: Mage". Something that isn't gear, that names classes and not
-- yours, is no use to you: the auction house when the price there is worth
-- it (a Mage will want it), else a vendor.
-- Pure: the classes a tooltip names ("Classes: Mage, Warlock"), or nil.
function D.ClassesOf(lines)
    for _, l in ipairs(lines or {}) do
        local list = type(l.left) == "string" and l.left:match("^Classes: (.+)$")
        if list then
            local out = {}
            for name in list:gmatch("[^,]+") do out[#out + 1] = (name:gsub("^%s+", ""):gsub("%s+$", "")) end
            return out
        end
    end
    return nil
end
-- Pure: is your class one of them? (nil list: anyone can use it.)
function D.ForYourClass(classes, mine)
    if not classes then return true end
    for _, c in ipairs(classes) do if c == mine then return true end end
    return false
end
reg("otherClassItem", 29, function(i)
    if i.gear or not i.link or not (ns.gear and ns.gear.TooltipLines) then return nil end
    local ok, lines = pcall(ns.gear.TooltipLines, ns.gear, i.link)
    local classes = ok and D.ClassesOf(lines) or nil
    local mine = UnitClass("player")
    if D.ForYourClass(classes, mine) then return nil end
    local what = "only a " .. table.concat(classes, " or ") .. " can use it"
    if (i.sellPrice or 0) <= 0 then return { action = "keep", reason = what .. ", and vendors won't take it" } end
    if i.bound then return { action = "sell", reason = what } end
    return auctionOrVendor(i, what)
end)

-- A recipe (0.35.302): "I have a tailoring and a leatherworking pattern and
-- it doesn't tell me what to do with them." A recipe for a profession you
-- don't have is no use to you: the auction house when it's worth it there,
-- else a vendor. For one of yours: learn it now, keep it until your skill
-- reaches what it asks, or let it go when you already know it.
D.RECIPE_PROF = { [1] = "Leatherworking", [2] = "Tailoring", [3] = "Engineering", [4] = "Blacksmithing", [5] = "Cooking",
                  [6] = "Alchemy", [7] = "First Aid", [8] = "Enchanting", [9] = "Fishing", [10] = "Jewelcrafting", [11] = "Inscription" }
-- Pure: what a recipe is to you. prof: its profession; rank: your skill in it
-- (nil: you don't have it); lines: its tooltip; known: the game's "Already known".
--   -> "other" (not your profession) | "known" | "later", skill | "learn"
function D.RecipeAdvice(prof, rank, lines, known)
    if not prof then return nil end
    if not rank then return "other" end
    local need
    for _, l in ipairs(lines or {}) do
        if type(l.left) == "string" then
            if known and l.left == known then return "known" end
            need = need or tonumber(l.left:match("^Requires " .. prof .. " %((%d+)%)"))
        end
    end
    if need and rank > 0 and rank < need then return "later", need end
    return "learn", need
end
reg("recipe", 29.5, function(i)
    local prof = i.classID == 9 and D.RECIPE_PROF[i.subclassID or -1] or nil
    if not prof then return nil end
    local rank = ns.api.Skill and ns.api.Skill(prof) or nil
    local lines
    if i.link and ns.gear and ns.gear.TooltipLines then
        local ok, l = pcall(ns.gear.TooltipLines, ns.gear, i.link)
        lines = ok and l or nil
    end
    local what, need = D.RecipeAdvice(prof, rank, lines, _G.ITEM_SPELL_KNOWN)
    if what == "learn" then
        return { action = "keep", reason = string.format("a %s recipe you can learn: right-click it", prof) }
    elseif what == "later" then
        return { action = "keep", reason = string.format("a %s recipe: learn it at %s %d (you have %d)", prof, prof, need, rank) }
    end
    local why = what == "known" and string.format("a %s recipe you already know", prof)
        or string.format("a %s recipe, and you don't have %s", prof, prof)
    if (i.sellPrice or 0) <= 0 and i.bound then return { action = "keep", reason = why .. ", and vendors won't take it" } end
    if i.bound then return { action = "sell", reason = why } end
    return auctionOrVendor(i, why)
end)

-- A bag in your bags (0.35.262): worth putting on when it's bigger than one
-- you wear (or a bag slot is empty), or in your bank (26.52.119); else it's a
-- spare taking a slot. The rule ("spareBag") is in Items/BankBags.lua.
-- Pure: how many slots a bag's tooltip says ("8 Slot Bag").
function D.BagSize(lines)
    for _, l in ipairs(lines or {}) do
        local n = type(l.left) == "string" and l.left:match("(%d+) Slot")
        if n then return tonumber(n) end
    end
    return nil
end

-- Pure: can a spare bag still be traded? (bound: true once it has been worn
-- and is soulbound; nil: not known, in the bank: taken as tradeable there.)
function D.SpareBagTrades(bound) return bound ~= true end
function D.WornBags()
    local out = {}
    for bag = 1, 4 do out[#out + 1] = (numSlots and numSlots(bag)) or 0 end
    return out
end

-- Non-gear: trade goods, reagents, consumables, recipes, bags, gems... keep.
-- (PLACEHOLDER: sell trade goods none of your professions use.)
reg("notGear", 30, function(i)
    if not i.gear then return { action = "keep", reason = "not gear (materials, food, potions...)" } end
end)

-- (26.53.229) Every spec you keep a set for that gear is better for, in the order of your ticks: the corner shows each.
-- Pure: diffs: G:Compare's; row: K.CountRoles().row
function D.BetterFor(diffs, row)
    local out = {}
    for _, role in ipairs(row or {}) do
        if (diffs and diffs[role] or 0) >= ns.UPGRADE_STEP then out[#out + 1] = role end
    end
    return out
end

-- An upgrade once you train its weapon skill (a sword before you've learned
-- Swords): keep it; the route plans the weapon master.
reg("needsTraining", 35, function(i)
    local g = i.gear
    if not (g and g.needsTraining) then return nil end
    -- (26.52.123: for any spec whose set you keep, not only the one you level as.)
    local roles = ns.keepSets.CountRoles()
    local role = ns.keepSets.BestGain(g.diffs, roles)
    if role then
        return { action = "keep", role = role, roles = D.BetterFor(g.diffs, roles.row), reason = "upgrade" .. ns.keepSets.ForText(role, roles) .. " once you train " .. (g.skill or "its weapon skill") .. " (weapon master)" }
    end
end)

-- (26.53.11) Gear that needs more of a profession you have, or one you mean to learn: kept, and it says for what. One
-- you don't have and don't plan: "unneededGear" below lets it go.
reg("needsProfession", 34, function(i)
    local n = i.gear and i.gear.needsProf
    if not n or ns.gear.ProfMissing(n, ns.gear.ProfPlanned(n.name)) then return nil end
    return { action = "keep", reason = ns.gear.ProfText(n) .. (n.have == nil and not n.unsure and ", but it's in your plan" or "") }
end)
-- ... and anything you use that needs a profession you don't have: "Hi-Explosive Bomb ... I don't think I need that
-- for anything. We shouldn't be keeping that." It was kept for its "Use:" line. An explosive is Engineering's whether
-- its tooltip says so or not. (Before "use it (right-click)", 29.9; recipes have their own rule, 29.5.)
-- Pure: the profession, or nil. needs: G.ProfShort's; explosive: the game files it under explosives; planned(name),
-- skill(name): do you mean to learn it, your skill; any: your professions can be read.
function D.UseNeedsProf(needs, explosive, planned, skill, any)
    if needs and ns.gear.ProfMissing(needs, planned(needs.name)) then return needs.name end
    if explosive and any and skill("Engineering") == nil and not planned("Engineering") then return "Engineering" end
    return nil
end
-- Does the game file it under explosives? ("Consumable: Explosives", read from a save.)
function D.IsExplosive(link)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (get and link) then return false end
    local ok, _, _, sub, _, _, classID = pcall(get, link)
    return ok and classID == 0 and type(sub) == "string" and sub:find("Explosive", 1, true) ~= nil or false
end
reg("useNeedsProfession", 29.8, function(i)
    if i.gear or i.classID ~= 0 or not i.link then return nil end
    local G = ns.gear
    local prof = D.UseNeedsProf(G:ProfNeeds(i.link), D.IsExplosive(i.link), G.ProfPlanned, ns.api.Skill, #(ns.api.Professions() or {}) > 0)
    if not prof then return nil end
    local what = "needs " .. prof .. ", which you don't have"
    if i.bound then return { action = "sell", reason = what } end
    return auctionOrVendor(i, what)
end)

-- Upgrade later, or better for another role.
reg("laterOrOtherRole", 40, function(i)
    local g = i.gear
    if not g.canUse then return nil end
    local main = ns:LevelingRole()
    local better = D.BetterFor(g.diffs, ns.keepSets.CountRoles().row)
    if g.diffs[main] >= ns.UPGRADE_STEP then
        return { action = "keep", role = main, roles = better, reason = i.minLevel > UnitLevel("player") and "upgrade at level " .. i.minLevel
            or ns.gear.SetBehindText(ns:RoleName(main)) }
    end
    -- Another spec, when you keep its set ("Keep set for" on your bags).
    for _, role in ipairs(ns.gear.ROLES) do
        local kept = ns.keepSets and ns.keepSets.Keeps(role)
        if ns.keepSets == nil then kept = ns.db.gear.keepOffspec end
        if role ~= main and kept and (g.diffs[role] or 0) >= ns.UPGRADE_STEP then
            local names = {}
            for _, r in ipairs(better) do names[#names + 1] = ns:RoleName(r) end
            return { action = "keep", role = role, roles = better, reason = "better for " .. (#names > 1 and table.concat(names, " and ") or ns:RoleName(role)) }
        end
    end
end)

-- Unneeded gear: disenchant if you can, auction if it's worth more there,
-- otherwise vendor.
-- (26.52.11) Pure: may this gear still be traded? Only a known "soulbound" says no. "I could have sworn that Z sent me
-- a blue item, and that blue item probably should have been sold on the auction house, not vendored": Flow Seller sold a
-- Bleeding Crescent (blue) with "not better than your gear for any role", the words of the last branch below, which
-- the rule reached because the bound state read nil (not known), and nil was taken as soulbound. A thing mailed to you
-- by another player was tradeable when it was sent: unknown now goes the tradeable way, to the auction house when it
-- pays and never to a vendor unseen for a rare.
function D.MayTrade(bound) return bound ~= true end
-- (26.52.121) A piece of a set you don't keep, or one better only for such a spec, says that instead of "not better for
-- any role": "Inventor's League Ring ... not better than your gear for any role" was in the Restoration set (K.NotKept).
reg("unneededGear", 50, function(i)
    local needs = i.gear and i.gear.needsProf
    local why = needs and ns.gear.ProfText(needs) or ns.keepSets and ns.keepSets.NotKept(i.link, i.gear and i.gear.diffs) or nil
    if ns.api.Skill("Enchanting") and i.quality >= 2 then
        return { action = "de", reason = "you can disenchant it" .. (why and "; " .. why or "") }
    end
    local trades = D.MayTrade(i.bound)
    if trades and i.quality >= 3 and not D:AuctionPrice(i.link) then
        -- Rare or better, tradeable, and no price known: never to a vendor
        -- unseen (a blue drop can be worth far more than its vendor price).
        local p = D.PriceFacts(nil, i.sellPrice, D.Cut(), nil, true)
        return { action = "ah", ahCandidate = true, price = p,
                 reason = (i.bound == nil and "rare gear that may still trade (Flow can't tell if it's soulbound); " or "tradeable rare gear; ") .. (why and why .. "; " or "")
                     .. D.PriceReason(p, ns.auction and ns.auction.Money or nil) }
    end
    if trades and i.quality >= 2 then
        if why then return auctionOrVendor(i, (i.bound == nil and "gear that may still trade, " or "tradeable gear, ") .. why) end
        return auctionOrVendor(i, i.bound == nil and "gear that's no better than yours for any role (it may still trade)"
            or "tradeable gear that's no better than yours for any role")
    end
    return { action = "sell", reason = why or "not better than your gear for any role" }
end)

-------------------------------------------------------------------------------
-- Inventory: your bags as Flow sees them (/flow inventory, and saved with
-- the diagnostics at every /reload). One line an item, its stacks added up:
-- what Flow would do with it, why, which rule said so, what a vendor pays,
-- and what the auction house asked when Flow last looked. For going through
-- the bags with a reason for every slot ("keep my bags as empty as possible:
-- just what I need to quest and for my professions, the rest can go").
-------------------------------------------------------------------------------
local QUALITY = { [0] = "grey", [1] = "white", [2] = "green", [3] = "blue", [4] = "purple", [5] = "orange" }
local ACTION_ORDER = { sell = 1, ah = 2, de = 3, equip = 4, keep = 5 }
local ACTION_SHORT = { sell = "SELL", ah = "AH", de = "DE", equip = "EQUIP", keep = "KEEP" }

D.LETS_GO = { sell = true, ah = true, de = true }   -- (what leaves your bags)
-- Pure: one row an item and verdict, from the slots. stacks: the bag slots it fills (pouch: a slot of the profession
-- pouch, none of your bags').
--   slots: { { id, name, count, action, reason, rule, sell, quality, bound, kind, ah, pouch } }
-- Sorted: what leaves first (sell, auction, disenchant), then equip, then
-- keep; by name within each.
function D.InventoryRows(slots)
    local byKey, rows = {}, {}
    for _, s in ipairs(slots) do
        local key = tostring(s.id) .. ":" .. tostring(s.action) .. ":" .. tostring(s.rule)
        local r = byKey[key]
        if not r then
            r = { id = s.id, name = s.name, action = s.action, reason = s.reason, rule = s.rule, sell = s.sell,
                  quality = s.quality, bound = s.bound, kind = s.kind, ah = s.ah, ahAt = s.ahAt, destroy = s.destroy, count = 0, stacks = 0,
                  link = s.link, check = s.check, listed = s.listed, elsewhere = s.elsewhere }
            byKey[key] = r
            rows[#rows + 1] = r
        end
        r.count = r.count + (s.count or 1)
        r.stacks = r.stacks + (s.pouch and 0 or 1)
    end
    table.sort(rows, function(a, b)
        local ao, bo = ACTION_ORDER[a.action] or 9, ACTION_ORDER[b.action] or 9
        if ao ~= bo then return ao < bo end
        return tostring(a.name) < tostring(b.name)
    end)
    return rows
end

-- Pure: one row as text. money(copper) -> "1s 20c". now: time() (0.35.917: when the auction price was
-- read, "auction 28s each, seen 1 day ago"; nil: time()).
function D.InventoryLine(r, money, now)
    money = money or ns.Money
    local bits = { QUALITY[r.quality or 1] or "?" }
    if r.kind and r.kind ~= "" then bits[#bits + 1] = r.kind end
    if r.bound then bits[#bits + 1] = "soulbound" end
    bits[#bits + 1] = (r.sell or 0) > 0 and ("vendor " .. money(r.sell) .. " each") or "no vendor price"
    if r.ah then
        bits[#bits + 1] = "auction " .. money(r.ah) .. " each" .. (r.ahAt and (", seen " .. ago((now or time()) - r.ahAt)) or "")
    end
    return string.format("%-5s %3d x %s [%s] in %d slot%s (%s): %s {%s}", ACTION_SHORT[r.action] or tostring(r.action),
        r.count, tostring(r.name), tostring(r.id), r.stacks, r.stacks == 1 and "" or "s", table.concat(bits, ", "),
        tostring(r.reason), tostring(r.rule or "no rule"))
end

-- Pure: the heading: slots used, and how many Flow would empty.
function D.InventorySummary(rows, used, total)
    local n = { sell = 0, ah = 0, de = 0 }
    local value = 0
    for _, r in ipairs(rows) do
        if n[r.action] then n[r.action] = n[r.action] + r.stacks end
        if r.action == "sell" then value = value + (r.sell or 0) * r.count end
    end
    return string.format("%d of %d bag slots used; Flow would empty %d (sell %d, auction house %d, disenchant %d)",
        used or 0, total or 0, n.sell + n.ah + n.de, n.sell, n.ah, n.de), value
end

-- The kind of thing an item is, in the game's words ("Armor: Mail"), or nil.
function D.KindOf(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not (get and link) then return nil end
    local ok, _, _, _, _, _, itemType, subType = pcall(get, link)
    if not (ok and itemType) then return nil end
    return (subType and subType ~= "" and subType ~= itemType) and (itemType .. ": " .. subType) or itemType
end

local function stackOf(bag, slot)
    if CC and CC.GetContainerItemInfo then
        local info = CC.GetContainerItemInfo(bag, slot)
        return info and info.stackCount or 1
    end
    local _, count = GetContainerItemInfo(bag, slot)
    return count or 1
end

-- The bag slots of an item that are over the amount kept: { ["bag:slot"] = { n = how many of that slot
-- are spare, of = its stack } }. Your bank holds the kept ones first (materials for later live there); your bags the rest, the
-- first slots in bag order. (26.51.44) inBags: how many must stay in your bags whatever the bank holds
-- (a quest counts only your bags); and part of the slot that crosses the amount is spare too: it was whole
-- slots only, so one stack of 8 Bloodbelly Fish was all kept for a quest that needs 2.
function D.OverSlots(id, keep, inBags)
    local m = overMemo[id]
    if m then return m end
    m = {}
    local KA, SP = ns.keepAmount, ns.skillPlan
    local bank = 0
    if SP and SP.BankCount then
        local ok, n = pcall(SP.BankCount, id)
        if ok and type(n) == "number" then bank = n end
    end
    local counts, keys = {}, {}
    D:EachBagItem(function(bag, slot, link)
        if tonumber(link:match("item:(%d+)")) == id then
            counts[#counts + 1] = ns.api.Safe(stackOf(bag, slot)) or 1
            keys[#keys + 1] = bag .. ":" .. slot
        end
    end)
    for idx, n in pairs(KA.SpareInSlots(counts, (inBags or 0) + KA.KeptInBags(keep, bank))) do
        m[keys[idx]] = { n = n, of = counts[idx] }
    end
    overMemo[id], D.decided = m, D.decided + 1
    return m
end

-- The bags, read now: rows, slots used, slots in all.
-- (26.53.24) And from the profession pouch what Flow would let go: it takes no bag slot, so it isn't counted as one.
-- breathe: called between slots, by who builds it over several frames (26.53.36). going (26.53.60): only what leaves your bags,
-- by the verdicts kept: nothing is decided for it, and the fourth answer is how many slots have none yet.
function D:Inventory(breathe, going)
    local unsure = 0
    local slots, used, total = {}, 0, 0
    for bag = 0, 4 do total = total + ((numSlots and numSlots(bag)) or 0) end
    local pouch = D.PouchBag()
    self:EachBagItem(function(bag, slot, link)
        if breathe then breathe() end
        local v
        if going then v = self:Cached(bag, slot, link)
        elseif breathe then v = D.Paced(self.Decide, self, bag, slot, link)
        else v = self:Decide(bag, slot, link) end
        if going and not (v and D.LETS_GO[v.action]) then
            if not v then unsure = unsure + 1 end
            return
        end
        if bag == pouch then
            if not (v and D.LETS_GO[v.action]) then return end
        else used = used + 1 end
        local item = v and v.item
        slots[#slots + 1] = {
            id = tonumber(link:match("item:(%d+)")), name = link:match("%[(.-)%]"), count = (v and v.spare) or stackOf(bag, slot),
            action = v and v.action or "?", reason = v and v.reason or "not loaded yet", rule = v and v.rule, destroy = v and v.destroy or nil,
            sell = item and D.VendorPays(item.id, item.sellPrice), quality = item and item.quality, bound = item and item.bound, kind = D.KindOf(link),
            pouch = bag == pouch or nil,
            link = link,   -- (0.35.1005: Flow Auctions' Sell rows show the item as the game does)
            listed = v and v.listed or nil,   -- (26.52.76: you chose to sell it, not wear it)
            elsewhere = v and v.elsewhere or nil,
            check = v and v.check or nil,   -- (26.51.27: what the one rule went by, SellEvidence.lua; Flow Auctions asks from it)
        }
        slots[#slots].ah, slots[#slots].ahAt = self:AuctionQuote(link)
    end, true)
    return D.InventoryRows(slots), used, total, unsure
end

ns.commands.inventory = function()
    local rows, used, total = D:Inventory()
    local money = ns.Money
    local head, value = D.InventorySummary(rows, used, total)
    ns:Print("inventory: " .. head .. (value > 0 and (", " .. money(value) .. " at a vendor") or ""))
    for _, r in ipairs(rows) do print("  " .. D.InventoryLine(r, money)) end
    -- What the game says the things Flow can't place are for (their "Use:" line),
    -- so a rule can be written for them from the game's own words.
    local said = {}
    D:EachBagItem(function(bag, slot, link)
        local name = link:match("%[(.-)%]")
        if not name or said[name] then return end
        local okV, v = pcall(D.Decide, D, bag, slot, link)
        if not (okV and type(v) == "table" and v.rule == "notGear") then return end
        local okL, lines = pcall(ns.gear.TooltipLines, ns.gear, link)
        for _, l in ipairs(okL and lines or {}) do
            if type(l.left) == "string" and l.left:find("^Use:") then
                said[name] = true
                print(string.format("  what it's for, in the game's words: %s: %s", name, l.left:sub(1, 160)))
                break
            end
        end
        -- No "Use:" line (the scrolls): everything its tooltip says, so it can be read.
        if not said[name] then
            said[name] = true
            local parts = {}
            for n, l in ipairs(okL and lines or {}) do
                if n > 1 and n <= 8 and type(l.left) == "string" and l.left ~= "" then parts[#parts + 1] = l.left:sub(1, 120) end
            end
            if #parts > 0 then print(string.format("  what its tooltip says: %s: %s", name, table.concat(parts, " | "))) end
        end
    end)
    -- Which auction house this client has (Flow's price scan needs the classic one).
    print(string.format("  auction house: classic search %s, newer one %s; Flow knows a price for %d item(s) here",
        (QueryAuctionItems and GetAuctionItemInfo) and "yes" or "no", C_AuctionHouse and "yes" or "no",
        ns.auction and ns.auction.Known and ns.auction:Known() or 0))
end
ns.commands.inv = ns.commands.inventory

ns:Register("help", "inventory", { order = 44, title = "Inventory", lines = {
    "/flow inventory: every item in your bags with what Flow would do (sell, auction house, keep) and why. It's saved with the diagnostics.",
} })

-------------------------------------------------------------------------------
-- Gear the score can't judge (0.35.388, Gear/Score.lua): for an empty slot,
-- put it on; with an effect, never sold by Flow.
-------------------------------------------------------------------------------
-- Something you can wear in a slot that's empty: put it on. (After "equip":
-- a real upgrade says its number. Not when it scores below nothing.)
reg("emptySlot", 10.5, function(i)
    local g, G = i.gear, ns.gear
    if not (g and g.canUse and g.item and G and G.EmptySlot) then return nil end
    if (i.minLevel or 0) > (UnitLevel("player") or 1) then return nil end
    local role = ns:LevelingRole()
    if (g.diffs and g.diffs[role] or 0) < 0 then return nil end
    local empty = G.EmptySlot(g.item, G.WornLink, function(link) return G:Describe(link) end)
    if empty then
        return { action = "equip", emptySlot = true, reason = string.format("your %s slot is empty: put it on", G.SlotName(g.item)) }
    end
end)

-- Pure: do you wear, in one of these slots, something with this same effect?
--   effectOf(slot) -> the worn item's effect text, or nil
function D.WornHasEffect(effect, slots, effectOf)
    for _, slot in ipairs(slots or {}) do
        if effect ~= nil and effectOf(slot) == effect then return true end
    end
    return false
end
-- Gear you can use with an effect Flow can't put a number on: kept. Before
-- "unneededGear", which would sell it as no better than what you wear.
reg("unscoredEffect", 45, function(i)
    local g, G = i.gear, ns.gear
    if not (g and g.canUse and i.link and G and G.Effect and G.TooltipLines) then return nil end
    local ok, lines = pcall(G.TooltipLines, G, i.link)
    local effect = ok and G.Effect(lines, g.item and g.item.stats) or nil
    -- (You wear one with the very same effect: then the scores do compare, and the next rule may sell it.)
    if effect and g.item and D.WornHasEffect(effect, g.item.slots, function(slot)
        local worn = GetInventoryItemLink("player", slot)
        local okW, wl = pcall(G.TooltipLines, G, worn)
        return worn and okW and G.Effect(wl) or nil
    end) then return nil end
    if effect then
        return { action = "keep", reason = "has an effect Flow can't score (" .. G.EffectShort(effect) .. "): yours to judge. Shift-click it in the Flow Banker to sell" }
    end
end)
