-- Self-tests for the numbers behind "vendor or auction house" (Disposition.lua D.AuctionNeed, D.PriceFacts,
-- D.PriceReason, D.PriceWords; 0.35.917): "I just sold a bunch of stuff and the AH had it for more, so what
-- is the criteria when we actually try to AH it?" The reason said "the auction house wouldn't pay enough
-- more than a vendor"; now it says the vendor price, the cheapest listing, how old it is and the price Flow
-- would auction it from, read from the rule's own threshold.
-- Same harness as Modules/Tests.lua. Nothing saved is changed; D.AH_FEE and ns.api.Skill, changed for a
-- moment, are put back.

local _, ns = ...

-- The money the way the tests read it: plain copper.
local function copper(c) return c .. "c" end

ns:Register("test", "sell reasons: a vendor verdict says the vendor price, the cheapest listing, its age and the price Flow auctions from", function(t)
    local D = ns.disposition
    -- The player's shield (910): vendor 25.2s, cheapest listing 28s, read a day ago.
    local now = 1000000
    local v = D.AuctionOrVendor(2800, 2520, "tradeable gear that's no better than yours for any role", true, ns.Money, 0.05,
        { at = now - 25 * 3600, own = true })
    t:eq(v.action, "sell", "28s against a 25.2s vendor price: the vendor")
    t:eq(v.reason, "tradeable gear that's no better than yours for any role; vendor 25.2s, cheapest listing 28s: Flow auctions it from about 61s",
        "the reason says the numbers")
    t:eq(D.PriceWords(v.price, now), "Vendor 25.2s. Cheapest listing 28s (any suffix, seen 1 day ago). Flow auctions it from about 61s.",
        "the tooltip's words, with the price's age")
    t:ok(not v.reason:find("wouldn't pay", 1, true), "not the old words")
    -- Auctionator's price: no age Flow can tell, and said so.
    local p = D.PriceFacts(2800, 2520, 0.05, { own = false })
    t:eq(D.PriceSeen(p, now), "Auctionator's price", "a price from Auctionator says so")
end)

ns:Register("test", "sell reasons: an auction verdict says the cheapest listing and the vendor price: worth posting", function(t)
    local D = ns.disposition
    local now = 1000000
    local v = D.AuctionOrVendor(12000, 2520, "tradeable gear that's no better than yours for any role", true, ns.Money, 0.05,
        { at = now - 3 * 3600, own = true })
    t:eq(v.action, "ah", "1.2g against a 25.2s vendor price: the auction house")
    t:ok(v.reason:find("; cheapest listing 1.2g, vendor 25.2s: worth posting", 1, true) ~= nil, "the reason: " .. tostring(v.reason))
    t:eq(D.PriceWords(v.price, now), "Cheapest listing 1.2g (any suffix, seen 3 h ago), vendor 25.2s: worth posting.", "the tooltip's words")
end)

ns:Register("test", "sell reasons: no auction price says so, with the vendor price (sold, or held by the setting)", function(t)
    local D = ns.disposition
    local v = D.AuctionOrVendor(nil, 2520, "a gem", true, ns.Money, 0.05)
    t:eq(v.action, "sell", "no price, the setting on: the vendor")
    t:eq(v.reason, "a gem; no auction price seen yet: vendor 25.2s", "the reason")
    t:eq(D.PriceWords(v.price, 1000), "No auction price seen yet: vendor 25.2s.", "the tooltip's words")
    v = D.AuctionOrVendor(nil, 2520, "a gem", false, ns.Money, 0.05)
    t:eq(v.action, "ah", "no price, the setting off: held for the auction house")
    t:eq(v.reason, "a gem; no auction price seen yet (vendor 25.2s): check the auction house before vendoring", "the reason")
    t:eq(D.PriceSeen(v.price, 1000), nil, "no price, no age")
end)

ns:Register("test", "sell reasons: soulbound gear goes to the vendor with no auction numbers", function(t)
    -- (the rule itself, from the registry)
    local rule = ns:Get("disposition", "unneededGear")
    local skill = ns.api.Skill
    ns.api.Skill = function() return nil end   -- (Flow's own function: no Enchanting, so no disenchanting)
    local ok, v = pcall(rule.check, { quality = 2, bound = true, sellPrice = 2520, link = "item:15522" })
    local okB, blue = pcall(rule.check, { quality = 3, bound = false, sellPrice = 2520, link = "item:1" })
    ns.api.Skill = skill
    t:ok(ok and v and v.action == "sell", "a soulbound green: the vendor")
    t:ok(ok and v and v.price == nil and not tostring(v.reason):find("listing", 1, true), "and no auction numbers: " .. tostring(ok and v and v.reason))
    -- (A tradeable blue with no price is held, and says the vendor price beside it.)
    t:ok(okB and blue and blue.action == "ah" and tostring(blue.reason):find("no auction price seen yet (vendor 25.2s)", 1, true) ~= nil,
        "a tradeable blue, no price: held, with the vendor price: " .. tostring(okB and blue and blue.reason))
end)

ns:Register("test", "sell reasons: the price the words give is the one the rule decides by", function(t)
    local D = ns.disposition
    for _, vendor in ipairs({ 0, 5, 100, 445, 1470, 2520, 2790, 5100, 123456 }) do
        for _, cut in ipairs({ 0.05, 0.15 }) do
            local need = D.AuctionNeed(vendor, cut)
            local at = math.ceil(need)
            t:ok(D.WorthAuction(at, vendor, cut), string.format("vendor %d, cut %.2f: %d is enough", vendor, cut, at))
            t:ok(not D.WorthAuction(at - 1, vendor, cut), string.format("vendor %d, cut %.2f: %d isn't", vendor, cut, at - 1))
            local v = D.AuctionOrVendor(at - 1, vendor, "x", true, copper, cut)
            t:ok(v.action == "sell" and v.reason:find("from about " .. at .. "c", 1, true) ~= nil,
                string.format("vendor %d: the words say %dc: %s", vendor, at, v.reason))
            v = D.AuctionOrVendor(at, vendor, "x", true, copper, cut)
            t:eq(v.action, "ah", string.format("vendor %d: at %dc, the auction house", vendor, at))
        end
    end
    -- The fee changed: the words and the decision move together.
    local fee = D.AH_FEE
    t:eq(D.AuctionOrVendor(2500, 1000, "x", true, copper, 0.05).action, "ah", "2500c against 1000c, the usual fee: the auction house")
    D.AH_FEE = 0.5
    local ok, v = pcall(D.AuctionOrVendor, 2500, 1000, "x", true, copper, 0.05)
    D.AH_FEE = fee
    t:ok(ok and v.action == "sell" and v.reason:find("cheapest listing 2500c: Flow auctions it from about 2632c", 1, true) ~= nil,
        "a bigger fee moves the rule and its words alike: " .. tostring(ok and v.reason))
end)

ns:Register("test", "click: pointing at a Flow Seller row shows why it's sold, with the numbers", function(t)
    local V, D = ns.vendor, ns.disposition
    if InCombatLockdown() or not (V and V.Panel) then return end
    local f = V:Panel()
    local r = f and f.propRows and f.propRows[1]
    if not r then t:ok(false, "no Flow Seller row") return end
    local old = { r.link, r.reason, r.facts }
    local now = time()
    local v = D.AuctionOrVendor(2800, 2520, "tradeable gear that's no better than yours for any role", true, ns.Money, 0.05,
        { at = now - 25 * 3600, own = true })
    -- (0.35.930) A row is pointed at only while the Flow Seller is up. Away from a vendor it's hidden,
    -- and a tooltip whose owner is hidden is put away with its lines as it shows: on 924 the test read
    -- none. It stands the panel and row up for the moment. The item is the hearthstone in your bags,
    -- which the game has loaded (an item it hasn't gives the tooltip nothing to show yet).
    local fShown, rShown = f:IsShown(), r:IsShown()
    f:Show(); r:Show()
    r.link, r.reason, r.facts = "item:6948", v.reason, v.price
    local ok = pcall(r:GetScript("OnEnter"), r)
    local lines = {}
    for i = 1, GameTooltip:NumLines() do
        local fs = _G["GameTooltipTextLeft" .. i]
        lines[#lines + 1] = fs and fs:GetText() or ""
    end
    pcall(r:GetScript("OnLeave"), r)
    r.link, r.reason, r.facts = old[1], old[2], old[3]
    if not rShown then r:Hide() end
    if not fShown then f:Hide() end
    local all = table.concat(lines, "\n")
    t:ok(ok, "the row's tooltip opens")
    -- What the row hands the tooltip, whatever the game has loaded: the reason and D.PriceWords, as OnEnter asks.
    local words = D.PriceWords(v.price, now, ns.auction and ns.auction.Money or nil)
    t:eq(v.reason, "tradeable gear that's no better than yours for any role; vendor 25.2s, cheapest listing 28s: Flow auctions it from about 61s",
        "the reason, with the numbers")
    t:eq(words, "Vendor 25.2s. Cheapest listing 28s (any suffix, seen 1 day ago). Flow auctions it from about 61s.", "and the price's age")
    -- (On a new level 1 warlock the game hadn't loaded the hearthstone at the reload and the tooltip came
    -- up with no lines at all: the lines on screen are read only when the game drew the item.)
    if #lines > 0 then
        t:ok(all:find("Flow: " .. v.reason, 1, true) ~= nil, "the tooltip says the reason")
        t:ok(all:find(words, 1, true) ~= nil, "and the price's age")
    end
    -- The sell log's line for it.
    t:eq(V.SoldLine({ link = "|cff1eff00|Hitem:15522::::::::|h[Spiked Chain Shield of the Wolf]|h|r", reason = v.reason, facts = v.price }, now),
        "  sold Spiked Chain Shield of the Wolf: " .. v.reason .. " (price: any suffix, seen 1 day ago)", "the sell log says the numbers and the age")
    t:eq(V.SoldLine({ id = 7, reason = "junk" }, now), "  sold 7: junk", "a line with no price: as before")
end)

ns:Register("test", "sell reasons: /flow inventory says how old an auction price is", function(t)
    local D = ns.disposition
    local now = 1000000
    local rows = D.InventoryRows({
        { id = 15522, name = "Spiked Chain Shield of the Wolf", count = 1, action = "sell", reason = "r", rule = "unneededGear", sell = 2520,
          quality = 2, ah = 2800, ahAt = now - 25 * 3600 },
    })
    local line = D.InventoryLine(rows[1], ns.Money, now)
    t:ok(line:find("vendor 25.2s each, auction 28s each, seen 1 day ago", 1, true) ~= nil, "the line: " .. line)
end)
