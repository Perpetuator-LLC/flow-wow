-------------------------------------------------------------------------------
-- Flow - Items/BoeList.lua
-- Bind-on-equip gear worth listing goes to the auction house, not a vendor (0.35.1015).
--
-- "Almost all my green items that are BoE are just getting vendored, and sometimes they sell for 2 or 3
-- times the price on the auction house; why aren't we trying to sell those?"
-- Why they went: Disposition.lua's unneededGear rule sends tradeable gear through D.WorthAuction, which
-- asks the cheapest listing to leave, after the cut and a 30% fee, twice the vendor's price and a silver
-- more: about 2.4 times the vendor's price. Greens' cheapest listings sit at 1 to 2.2 times it
-- (docs/TRADING.md), so nearly all were vendored, even at 2 times.
-- Now, before that rule (order 49, unneededGear is 50): a tradeable (not yet bound) green or better piece of
-- gear none of your roles wants, with a price Flow has seen, is kept for the auction house when what a sale
-- leaves after the house's cut, less the deposit as if it came back unsold (about 20% of the vendor price for
-- 24 hours: Bristlebark Boots, 1.59s on 7.95s, 10 Dec 2026), is at least D.BOE_X times the vendor's price and
-- D.BOE_MORE more. It gets its own mark (green "BoE" letters) and a "list it" reason with the numbers.
-- An enchanter's greens still go to disenchanting (unneededGear), and an item that kept coming back unsold
-- until the deposits ate the gain still goes to a vendor (Posting.lua P.GaveUp).
-------------------------------------------------------------------------------
local _, ns = ...
local D = ns.disposition

D.BOE_DEPOSIT = 0.20   -- the deposit, as a share of the vendor price, counted as lost, when the caller doesn't say (dep: 26.53.73: the house's own, Posting.lua P.DepShare)
D.BOE_X = 1.5          -- what a sale leaves must be this many times the vendor's price
D.BOE_MORE = 100       -- and this much more than the vendor's price (copper)

-- Pure: what a sale at `ah` leaves after the cut, less the deposit as if it came back unsold.
function D.BoeNet(ah, vendor, cut, dep)
    return (tonumber(ah) or 0) * (1 - (cut or D.AH_CUT)) - math.max(0, tonumber(vendor) or 0) * (dep or D.BOE_DEPOSIT)
end
-- Pure: the least cheapest listing that makes it worth listing.
function D.BoeNeed(vendor, cut, dep)
    vendor = math.max(0, tonumber(vendor) or 0)
    local keep = 1 - (cut or D.AH_CUT)
    if keep <= 0 then return math.huge end
    return (math.max(vendor * D.BOE_X, vendor + D.BOE_MORE) + vendor * (dep or D.BOE_DEPOSIT)) / keep
end
-- Pure: worth listing? (nil price: no.)
function D.BoeWorth(ah, vendor, cut, dep)
    ah = tonumber(ah)
    if not ah or ah <= 0 then return false end
    return ah >= D.BoeNeed(vendor, cut, dep) - 1e-6
end
-- Pure: the reason's words. money: copper -> text; seen: "any suffix, seen 2 h ago" (D.PriceSeen) or nil;
-- why (26.52.121): the spec or set it's for that you don't keep (KeepSets.lua K.NotKept), or nil.
function D.BoeReason(ah, vendor, cut, seen, money, why, dep)
    money = money or ns.Money
    local net = D.BoeNet(ah, vendor, cut, dep)
    return string.format("list it: bind on equip, %s. Cheapest listing %s%s against a vendor's %s:"
        .. " about %s more after the house's %d%% and the deposit.", why or "not better for any role of yours", money(math.floor(ah + 0.5)), seen and (" (" .. seen .. ")") or "",
        money(math.floor((vendor or 0) + 0.5)), money(math.floor(math.max(0, net - (vendor or 0)) + 0.5)), math.floor((cut or D.AH_CUT) * 100 + 0.5))
end

ns:Register("disposition", "boeList", { order = 49, check = function(i)
    if not (i.gear and i.bound == false and (i.quality or 0) >= 2 and (i.sellPrice or 0) > 0) then return nil end
    if ns.api.Skill and ns.api.Skill("Enchanting") then return nil end   -- (disenchanting first: unneededGear)
    local P = ns.posting
    local id = i.link and tonumber(i.link:match("item:(%d+)"))
    if P and P.GaveUp and id and P.GaveUp(id) then return nil end
    local price, at, own = D:AuctionQuote(i.link)
    local cut, dep = D.Cut(), P and P.DepShare and P.DepShare(id) or nil
    if not D.BoeWorth(price, i.sellPrice, cut, dep) then return nil end
    local p = D.PriceFacts(price, i.sellPrice, cut, { at = at, own = own })
    p.worth = true
    return { action = "ah", ahCandidate = true, boe = true, price = p,
             reason = D.BoeReason(price, i.sellPrice, cut, D.PriceSeen(p, time()), ns.auction and ns.auction.Money or nil,
                 ns.keepSets and ns.keepSets.NotKept(i.link, i.gear.diffs) or nil, dep) }
end })

-- Its mark: green "BoE" letters where the auction house's mark sits (before it: order 39).
-- (0.35.1028) Top right, as what it is (KeepCorner.lua); the auctioneer's mark top left says what Flow does.
ns:Register("bagMark", "boe", { group = "kind", order = 39, x = -1, y = -2,
    build = function(m)
        local s = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        s:SetText("BoE")
        s:SetTextColor(0.12, 1, 0)
        return s
    end,
    wants = function(ctx) return ctx.v and ctx.v.action == "ah" and ctx.v.boe == true end })
