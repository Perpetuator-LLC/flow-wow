-------------------------------------------------------------------------------
-- Flow - Items/SalesLog.lua
-- What went to a vendor, and why (26.52.119).
--
-- "I'm pretty sure that we sold a 12-slot bag earlier." Nobody could say:
-- Flow Seller's sales were lines in the log, which holds a few hours. Now the
-- last SL.MAX are kept for this character: what, how many, for how much, when,
-- and Flow's reason; a bag with its size. What you sold yourself is there too,
-- read from the vendor's buyback tab (it holds 12, so in a long run of the
-- same item one may be missed). Grey items aren't kept: they'd push the rest
-- out in a day. "--- vendor sales" in the diagnostics. Sales at the auction
-- house are in the post log (PostLog.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local SL = {}
ns.salesLog = SL

SL.MAX = 200
SL.WAIT = 2   -- seconds after the vendor's list changed before the buyback tab is read

ns:OnLoad(function(saved) saved.sales = saved.sales or {} end)
ns:PerCharacter("sales")

-- Pure: one more in the list, the oldest out. e: { id, name, n, price (all of them, copper), at, why (nil: you sold it), slots (a bag's size), back }
function SL.Add(list, e, max)
    list[#list + 1] = e
    while #list > (max or SL.MAX) do table.remove(list, 1) end
    return e
end
-- Pure: what's new in the buyback tab. now: { { link, id, n, price } }; was: { [link] = how many } at the last look
-- -> the new ones, how many of each there are now
function SL.New(now, was)
    local out, counts = {}, {}
    for _, e in ipairs(now or {}) do
        if e.link then
            counts[e.link] = (counts[e.link] or 0) + 1
            if counts[e.link] > ((was or {})[e.link] or 0) then out[#out + 1] = e end
        end
    end
    return out, counts
end
-- Pure: a sale's line.
function SL.Line(e, money, day)
    return string.format("%s  %d x %s [%s]%s for %s: %s%s", day(e.at), e.n or 1, tostring(e.name), tostring(e.id),
        e.slots and string.format(" (a %d-slot bag)", e.slots) or "", money(e.price or 0), e.why or "sold by you", e.back and " (bought back)" or "")
end

local function record(link, id, n, price, why)
    ns.db.sales = ns.db.sales or {}
    return SL.Add(ns.db.sales, { id = id, name = link and link:match("%[(.-)%]"), n = n or 1, price = price, at = time(), why = why,
        slots = ns.bankBags and ns.bankBags.KindOf(id) and ns.bankBags.SizeOf(link) or nil })
end
local mine = {}       -- [id] = Flow's own sales the buyback tab hasn't shown yet
-- Flow Seller sold this (Vendor.lua's entry).
function SL.Note(e)
    local id = e.id or (type(e.link) == "string" and tonumber(e.link:match("item:(%d+)"))) or nil
    if not id then return nil end
    mine[id] = (mine[id] or 0) + 1
    ns.sellChoice.FlowSold(id, e.count)
    if e.junk then return nil end
    return record(e.link, id, e.count, e.price, e.reason or "Flow's choice")
end
-- It was bought back: the last sale of it says so.
function SL.Back(id)
    local list = ns.db.sales or {}
    for i = #list, 1, -1 do
        if list[i].id == id and not list[i].back then list[i].back = true return true end
    end
    return false
end

-- The vendor's buyback tab now: { { link, id, n, price } }
function SL.Tab()
    local out = {}
    for i = 1, GetNumBuybackItems and tonumber(A.Safe(GetNumBuybackItems())) or 0 do
        local link = GetBuybackItemLink and A.Safe(GetBuybackItemLink(i))
        local ok, _, _, price, n = pcall(GetBuybackItemInfo, i)
        if type(link) == "string" then
            out[#out + 1] = { link = link, id = tonumber(link:match("item:(%d+)")), n = ok and tonumber(A.Safe(n)) or 1, price = ok and tonumber(A.Safe(price)) or 0 }
        end
    end
    return out
end
local was, waiting = {}, false
-- What you sold yourself since the last look: everything new in the tab that Flow didn't sell. -> how many
function SL.Look()
    local new, counts = SL.New(SL.Tab(), was)
    was = counts
    local found, say = 0, {}
    for _, e in ipairs(new) do
        if (mine[e.id] or 0) > 0 then mine[e.id] = mine[e.id] - 1
        else
            local quality = A.ItemInfo and select(3, A.ItemInfo(e.id))
            if quality ~= 0 then
                record(e.link, e.id, e.n, e.price, nil)
                found = found + 1
                say[e.id] = ns.sellChoice.Sold(e.id, e.n, e.link)   -- (26.53.106: "Just this once.", where Flow would have kept it)
            end
        end
    end
    for _, line in pairs(say) do ns.sellChoice.Say(line) end
    if next(say) then ns.vendor.RefreshSoon() end
    return found
end
ns:On("MERCHANT_SHOW", function()
    wipe(mine)
    was = select(2, SL.New(SL.Tab(), nil))   -- (what was sold before this visit isn't new)
end)
local function lookSoon()
    if waiting then return end
    waiting = true
    ns.perf.Later(SL.WAIT, function()
        waiting = false
        if ns.vendor and ns.vendor.Selling() then return lookSoon() end   -- (Flow's own are still going)
        SL.Look()
    end)
end
ns:On("MERCHANT_UPDATE", lookSoon)

function SL.Lines()
    local list = ns.db.sales or {}
    local out = { string.format("vendor sales kept: %d (the last %d, grey items left out)", #list, SL.MAX) }
    local money = ns.auction and ns.auction.Money or ns.Money
    for i = #list, 1, -1 do out[#out + 1] = "  " .. SL.Line(list[i], money, function(at) return date("%d %b %H:%M", at or 0) end) end
    return out
end
