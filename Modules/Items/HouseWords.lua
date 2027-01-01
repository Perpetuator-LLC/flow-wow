-------------------------------------------------------------------------------
-- Flow - Items/HouseWords.lua
-- Which auction house this is and what it costs, in words: the one place that makes them (26.53.173).
--
-- "It says neutral house, 15% cut, deposits 5 times your own side's. First of all, that sounds really scary. ... But it's just
-- a few silver. So we need to make sure that we quantify that and show them what that really means ... I think we should
-- indicate clearly which kind of auction house we're currently looking at, which fees are currently applicable."
--
-- So: one calm line at every house, in the same place on every view of Flow Auctions (AuctionHub.lua): its name, what it keeps
-- of a sale, and the deposit of the next thing you'd post, in money. Pointing at it lays both houses side by side, with
-- examples. All of it comes out of HouseFees.lua, which learns it from your own letters and posts; no figure is written here.
--   HW.Name(house), HW.The(house)   "Neutral house", "the neutral house": what every other text calls it too
--   HW.Say(house)                   "Neutral house: keeps 15% of a sale, 10s more on 1g"
--   HW.Line(row)                    the line of Flow Auctions; row: the next thing to post, or nil
--   HW.TipLines(row, full)          its tooltip
--   HW.BothLine(row, here)          "After fees: about 2.1g here, 1.8g at the Horde house", or nil
-- "5 times" was true of the quote, not of what it costs: for things that stack a fifth of the quote leaves your purse
-- (docs/TRADING.md), so those cost the same at both houses. Everything here goes by what leaves your purse.
-------------------------------------------------------------------------------
local _, ns = ...
local HF = ns.houseFees
local HW = {}
ns.houseWords = HW

HW.GOLD = 10000
HW.KNOWN = 86400      -- seconds: a price of the other house older than this isn't compared with
HW.ONE = 100          -- copper: what a vendor gives for the made-up thing
HW.GAP = 20           -- between the two houses' columns

function HW.Short(house) return HF.Side(house or HF.House()) == "Neutral" and "Neutral" or HF.Own() end
function HW.Name(house) return HW.Short(house) .. " house" end
function HW.The(house)
    local s = HW.Short(house)
    return "the " .. (s == "Neutral" and "neutral" or s) .. " house"
end
local function pct(v) return string.format("%d%%", math.floor(v * 100 + 0.5)) end
local function round(v) return math.floor(v + 0.5) end

-- "keeps 15% of a sale, 10s more on 1g": more than your own side's house does.
function HW.Keeps(house, coin)
    coin = coin or ns.Money
    local cut = HF.Cut(house or HF.House())
    local more = round((cut - HF.Cut(HF.Own())) * HW.GOLD)
    return string.format("keeps %s of a sale%s", pct(cut),
        more ~= 0 and string.format(", %s %s on %s", coin(math.abs(more)), more > 0 and "more" or "less", coin(HW.GOLD)) or "")
end
function HW.Say(house, coin) return HW.Name(house) .. ": " .. HW.Keeps(house, coin) end

-- Pure: a deposit in money and what comes back of it. c: Posting.lua P.Reckon's.
function HW.DepositWords(c, coin)
    if c.cost < 1 then return "under 1c" end
    local text = coin(round(c.cost))
    if c.returns >= c.cost - 2 then return text .. ", back when it sells" end
    return c.returns < 1 and text .. ", gone also when it sells" or string.format("%s, %s of it back when it sells", text, coin(round(c.returns)))
end
function HW.Line(row, coin)
    coin = coin or ns.Money
    if not ns.posting.AtHouse() then
        local own = HF.Own()
        return string.format("No auction house is open. Flow reckons with %s: it %s.", HW.The(own), HW.Keeps(own, coin))
    end
    return string.format("|cffffd100%s:|r %s.%s", HW.Name(), HW.Keeps(nil, coin),
        row and row.each and " Deposit for the next thing you post: " .. HW.DepositWords(ns.posting.CostOf(row), coin) .. "." or "")
end

-------------------------------------------------------------------------------
-- Both houses side by side
-------------------------------------------------------------------------------
-- 300081 -> "300,081"
function HW.Count(n)
    local s = tostring(round(n))
    local head = (#s - 1) % 3 + 1
    return s:sub(1, head) .. s:sub(head + 1):gsub("(%d%d%d)", ",%1")
end
-- Pure: rows { what, a, b } as a tooltip's double lines { what, "a   b" }, each column's right edge in one line: a tooltip has only
-- one on the right, so b is moved over with spaces. A row that is a text stays one. width(text) -> how wide it is drawn
function HW.Columns(rows, width)
    local space = math.max(0.5, width("a a") - width("aa"))
    local most, out = 0, {}
    for _, r in ipairs(rows) do if type(r) == "table" then most = math.max(most, width(r[3])) end end
    for i, r in ipairs(rows) do
        out[i] = type(r) == "table" and { r[1], r[2] .. string.rep(" ", round((HW.GAP + most - width(r[3])) / space)) .. r[3] } or r
    end
    return out
end
local ruler
function HW.Width(text)
    ruler = ruler or UIParent:CreateFontString(nil, "OVERLAY", "GameTooltipText")
    ruler:Hide()
    ruler:SetText(text)
    return ruler:GetStringWidth() or 0
end
-- The thing the deposits are shown for: the one to post next, else a made-up one. -> its words, what a vendor pays for all of
-- it, does it stack
function HW.Thing(row)
    local worth = row and (row.vendor or 0) * (row.count or 1) or 0
    if worth < HF.LEAST then return nil end
    return tostring(row.name) .. ((row.count or 1) > 1 and " x" .. row.count or ""), worth, HF.Commodity(row.id)
end
function HW.TipRows(row, full, coin)
    coin = coin or ns.Money
    local own, open = HF.Own(), ns.posting.AtHouse()
    local houses = { own, "Neutral" }
    local out = {}
    local function add(what, fn) out[#out + 1] = { what, fn(own), fn("Neutral") } end
    out[1] = open and HW.Name() .. ": you're at this one" or "The two auction houses"
    add(" ", HW.Short)
    add("Keeps of a sale", function(h) return pct(HF.Cut(h)) end)
    add("Who sees your auctions", function(h) return h == "Neutral" and "both sides" or "the " .. own end)
    add("Listings when last seen", function(h) local n = ns.houseCheck.Size(h) return n and HW.Count(n) or "not seen yet" end)
    for _, g in ipairs({ HW.GOLD, 10 * HW.GOLD }) do
        add(string.format("Sells for %s: it keeps", coin(g)), function(h) return coin(round(g * HF.Cut(h))) end)
    end
    local function deposits(name, worth, com)
        out[#out + 1] = "Deposit for " .. name .. ":"
        for d = 2, 3 do
            add(string.format("    for %d h", ns.posting.HoursOf(d)), function(h) return coin(round(worth * HF.Dep(h, d, com))) end)
        end
    end
    local name, worth, com = HW.Thing(row)
    local made = "one thing a vendor gives " .. coin(HW.ONE) .. " for"
    if name then deposits(name, worth, com) else deposits(made, HW.ONE, false) end
    worth = worth or HW.ONE
    local whole = true
    for _, h in ipairs(houses) do
        local paid, back = HF.Paid(h, com), HF.Back(h, com)
        if back < paid - 0.02 then
            whole = false
            out[#out + 1] = string.format("At %s about %s of the %d h deposit comes back when it sells.", HW.The(h), coin(round(worth * HF.Quote(h, 3) * back)), ns.posting.HoursOf(3))
        end
    end
    out[#out + 1] = whole and "The deposit comes back when it sells. It's gone if it doesn't." or "It's gone if it doesn't sell."
    if open and HF.AtNeutral() then out[#out + 1] = "Every auctioneer in this town is this one house." end
    if not full then out[#out + 1] = ns.posting.CTRL_HINT return out end
    if name and com then deposits(made, HW.ONE, false) end
    -- What the game's own window quotes, where that isn't what leaves your purse.
    for _, h in ipairs(houses) do
        local quote, paid = HF.Quote(h, 3), HF.Dep(h, 3, true)
        if paid < quote * 0.98 then
            local n = HF.Model()[HF.Side(h)].n.paid.com
            out[#out + 1] = string.format("For a stack a vendor gives %s for, the game says %s at %s for %d h. Only %s leaves your purse%s.", coin(HW.ONE), coin(round(HW.ONE * quote)), HW.The(h),
                ns.posting.HoursOf(3), coin(round(HW.ONE * paid)), n > 0 and string.format(" (measured at %d of your posts)", n) or "")
        end
    end
    return out
end
function HW.TipLines(row, full, coin) return HW.Columns(HW.TipRows(row, full, coin), HW.Width) end

-------------------------------------------------------------------------------
-- Which is better for this thing
-------------------------------------------------------------------------------
-- What reaches you of a sale once all is paid. c: P.Reckon's.
function HW.Left(c) return c.net - (c.cost - c.returns) end
-- here: P.CostOf's for it at the house you're at. nil unless the other house's price is known and not old.
function HW.BothLine(row, here, now, coin)
    coin = coin or ns.Money
    local AH, P = ns.auction, ns.posting
    if not (P.AtHouse() and row and row.id and row.each and here) then return nil end
    local other = HF.AtNeutral() and HF.Own() or "Neutral"
    local each, at = AH:PriceAt(row.id, other == "Neutral")
    local age = (now or time()) - (at or 0)
    if not each or age > HW.KNOWN then return nil end
    local there = AH.At(other, P.CostOf, setmetatable({ each = each }, { __index = row }))
    return string.format("After fees: about %s here, %s at %s%s.", coin(round(HW.Left(here))), coin(round(HW.Left(there))), HW.The(other),
        age >= 3600 and " (price seen " .. AH.Ago(age) .. ")" or "")
end
