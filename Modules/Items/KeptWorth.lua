-------------------------------------------------------------------------------
-- Flow - Items/KeptWorth.lua (26.51.10)
-- Things Flow keeps that the auction house would pay well for: a line in Flow Improvements, never a sale.
--
-- From the gold research (docs/TRADING.md, 2026-12): the player carried 12 Deviate Fish, kept as food, that sold
-- for 3.34s each at the auction house (a vendor pays 4c), and 7 Carved Centaur Totems, kept because vendors won't
-- buy them, at 7.7s each. Flow is right to keep food and things it can't place, so nothing is sold for you: it
-- says what they'd fetch, so you can decide. Only what Flow keeps for what it is (food, drink, a potion, a
-- bandage, something to use, something vendors won't buy), not what a quest, a profession or your gear keeps,
-- and only when the auction house pays many times a vendor's price and the lot adds up to something.
-------------------------------------------------------------------------------

local _, ns = ...
local KW = {}
ns.keptWorth = KW

-- Rules whose keep is about what the thing is, not what it's for.
KW.RULES = { consumablePurpose = true, unsellable = true }
KW.TIMES = 5         -- the auction house, after its cut, pays at least this many times a vendor's price
KW.MIN_EACH = 50     -- and at least 50c more each
KW.MIN_ALL = 2000    -- and 20s more for all you carry

-- Pure: the kept things worth selling. rows: D:Inventory's ({ id, name, count, action, rule, reason, sell, ah,
-- bound }); cut: the house's cut. -> { { id, name, count, each, net, vendor, gain, reason } }, most gained first
function KW.Find(rows, cut)
    local out = {}
    cut = cut or 0.05
    for _, r in ipairs(rows or {}) do
        if r.action == "keep" and KW.RULES[r.rule or ""] and not r.bound and type(r.ah) == "number" and r.ah > 0 then
            local vendor = math.max(0, tonumber(r.sell) or 0)
            local net = r.ah * (1 - cut)
            local count = math.max(1, tonumber(r.count) or 1)
            local gain = (net - vendor) * count
            if net >= vendor * KW.TIMES and net - vendor >= KW.MIN_EACH and gain >= KW.MIN_ALL then
                out[#out + 1] = { id = r.id, name = r.name, count = count, each = r.ah, net = net, vendor = vendor, gain = gain,
                    reason = r.reason }
            end
        end
    end
    table.sort(out, function(a, b) return a.gain > b.gain end)
    return out
end

-- Pure: its line. money(copper) -> text.
function KW.Text(k, money)
    money = money or ns.Money
    local why = ns.disposition and ns.disposition.ShortReason and ns.disposition.ShortReason(k.reason) or tostring(k.reason)
    local vendor = k.vendor > 0 and string.format("a vendor pays %s", money(k.vendor)) or "vendors won't buy it"
    return string.format("%d %s: Flow keeps %s (%s), but the auction house pays about %s each (%s): about %s for all %d after the house's cut. "
        .. "Sell %s yourself if you won't use %s; Flow won't.",
        k.count, tostring(k.name), k.count == 1 and "it" or "them", why, money(math.floor(k.each)), vendor,
        money(math.floor(k.net * k.count)), k.count, k.count == 1 and "it" or "them", k.count == 1 and "it" or "them")
end

-- The rows read now (D:Inventory decides each bag slot; its verdicts are cached).
function KW.Now()
    local D, P = ns.disposition, ns.posting
    if not (D and D.Inventory) then return {} end
    local ok, rows = pcall(D.Inventory, D)
    if not ok then return {} end
    return KW.Find(rows, P and P.Cut and P.Cut() or nil)
end

ns:Register("advisor", "keptWorthSelling", {
    check = function()
        local out = {}
        local money = ns.auction and ns.auction.Money or ns.Money
        for i, k in ipairs(KW.Now()) do
            if i > 3 then break end
            out[#out + 1] = { importance = 25, improves = { "Gold" }, text = KW.Text(k, money) }
        end
        return out
    end,
})

-- For the diagnostics (the inventory section).
function KW.Lines()
    local list = KW.Now()
    local out = { string.format("Flow: kept things the auction house pays well for: %d", #list) }
    local money = ns.auction and ns.auction.Money or ns.Money
    for _, k in ipairs(list) do out[#out + 1] = "  " .. KW.Text(k, money) end
    return out
end
