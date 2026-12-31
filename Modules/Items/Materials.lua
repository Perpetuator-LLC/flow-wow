-------------------------------------------------------------------------------
-- Flow - Items/Materials.lua
-- Every material you hold, in one plan: kept for what, and the rest (0.35.654).
--
-- "I have 98 of the [Mageroyal], I have 127 peace bloom, I have 38 bruceweed,
-- I have 50 briarthorn, and like I have no clue if I'm actually going to need
-- those amounts ... can it put together like an optimal holistic plan for the
-- profession stuff?" Flow decided each stack on its own (Disposition.lua: kept
-- for a profession, up to an amount; the rest to the auction house or a
-- vendor), but never showed it as one plan. This is that plan: each material
-- in your bags and bank, how many of them Flow keeps and for which
-- profession, and what the spare is for (a Waylaid Crate, the auction house,
-- a vendor), with what it fetches. /flow materials prints it; the
-- diagnostics have it; Flow Improvements sums it up when there's much spare.
-------------------------------------------------------------------------------

local _, ns = ...
local MT = {}
ns.materials = MT

-- Pure: one material's line in the plan.
--   m: { name, bags, bank, keep (nil: all kept, no amount), why, action, each (copper each it fetches), crate }
function MT.Row(m, coin)
    local have = (m.bags or 0) + (m.bank or 0)
    local spare = m.keep and math.max(0, have - m.keep) or 0
    local where = (m.bank or 0) > 0 and string.format(" (%d in your bags, %d in your bank)", m.bags or 0, m.bank or 0) or ""
    local kept = m.keep and string.format("keep %d", m.keep) or "keep all"
    local rest = ""
    if spare > 0 then
        local to = m.crate and ("a Waylaid Crate: " .. m.crate)
            or (m.action == "ah" and "the auction house") or (m.action == "sell" and "a vendor") or "spare"
        rest = string.format("; %d spare: %s%s", spare, to, (m.each and m.each > 0) and string.format(" (%s)", coin(m.each * spare)) or "")
    end
    return string.format("%s: %d%s; %s%s%s", tostring(m.name), have, where, kept, m.why and (" (" .. m.why .. ")") or "", rest), spare
end

-- What you hold: { [id] = { name, bags, bank, keep, why, action, each } }, materials only (trade goods).
-- rest (26.53.127; nil: in one go): called between two things, by who makes it over frames.
function MT.Holdings(rest)
    local D = ns.disposition
    local out = {}
    if not (D and D.EachBagItem) then return out end
    local function add(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        local ok, v = pcall(D.Decide, D, bag, slot, link)
        if id and ok and v and v.item and v.item.classID == 7 then
            local m = out[id]
            if not m then
                m = { id = id, name = link:match("%[(.-)%]"), bags = 0, bank = 0 }
                out[id] = m
            end
            local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            m.bags = m.bags + ((type(info) == "table" and info.stackCount) or 1)
            if v.keepCount then m.keep = math.max(m.keep or 0, v.keepCount) end
            if v.action ~= "keep" then m.action = m.action or v.action end
            if v.action == "keep" and not v.keepCount then m.keepAll = true end
            m.why = m.why or D.ShortReason(v.reason)
            m.each = m.each or (D.AuctionPrice and D:AuctionPrice(link)) or (v.item.sellPrice or 0)
        end
    end
    if rest then
        local held = {}
        D:EachBagItem(function(bag, slot, link) held[#held + 1] = { bag, slot, link } end)
        for _, h in ipairs(held) do
            rest()
            -- (What has left its place meanwhile isn't there any more.)
            if not (C_Container and C_Container.GetContainerItemLink) or C_Container.GetContainerItemLink(h[1], h[2]) == h[3] then add(h[1], h[2], h[3]) end
        end
    else D:EachBagItem(add) end
    -- The bank's, from what Flow saw there (the bank's contents are only known while it's open).
    local bank = ns.db.bank and ns.db.bank.items or {}
    if rest then   -- (it may change while this rests)
        local now = {}
        for id, n in pairs(bank) do now[id] = n end
        bank = now
    end
    for id, n in pairs(bank) do
        if type(n) == "number" and n > 0 then
            if rest then rest() end
            local m = out[id]
            if m then m.bank = n
            else
                local okV, v = pcall(D.DecideId, D, id)
                if okV and v and v.item and v.item.classID == 7 then
                    out[id] = { id = id, name = v.item.name, bags = 0, bank = n, keep = v.keepCount, action = v.action ~= "keep" and v.action or nil,
                                keepAll = v.action == "keep" and not v.keepCount, why = D.ShortReason(v.reason),
                                each = (D.AuctionPrice and v.item.link and D:AuctionPrice(v.item.link)) or (v.item.sellPrice or 0) }
                end
            end
        end
    end
    for _, m in pairs(out) do
        if m.keepAll then m.keep = nil
        elseif not m.keep and m.action then m.keep = 0 end   -- (none kept: all of it is spare)
    end
    -- What a crate in your bags would take.
    local CR = ns.crates
    if CR and CR.Now then
        local okC, crates
        if rest then okC, crates = ns.perf.Try(CR.Now, rest) else okC, crates = pcall(CR.Now) end
        for _, e in ipairs(okC and crates or {}) do
            for _, b in ipairs(e.bundles or {}) do
                for _, m in pairs(out) do if m.name == b.name then m.crate = m.crate or e.name end end
            end
        end
    end
    return out
end

-- (26.53.66) The same, once for all the advisors of one list (Adv:Collect), while the verdicts stand.
function MT.Shared(rest)
    local s, D = ns.advisor and ns.advisor.shared, ns.disposition
    if not s then return MT.Holdings(rest) end
    if not s.holdings or s.holdingsGen ~= D.gen then
        local gen = D.gen   -- (your bags changed while it rested: the next to ask has it made again)
        s.holdings, s.holdingsGen = MT.Holdings(rest), gen
    end
    return s.holdings
end

function MT.Lines(rest)
    local coin = ns.auction and ns.auction.Money or ns.Money
    local list = {}
    for _, m in pairs(MT.Shared(rest)) do list[#list + 1] = m end
    table.sort(list, function(a, b) return ((a.bags or 0) + (a.bank or 0)) > ((b.bags or 0) + (b.bank or 0)) end)
    local out = { string.format("Flow: your materials (bags and bank): %d kind(s)", #list) }
    local spareTotal, spareValue = 0, 0
    for _, m in ipairs(list) do
        local text, spare = MT.Row(m, coin)
        out[#out + 1] = "  " .. text
        spareTotal = spareTotal + spare
        spareValue = spareValue + spare * (m.each or 0)
    end
    out[#out + 1] = string.format("  spare in all: %d, about %s", spareTotal, coin(spareValue))
    return out, spareTotal, spareValue
end
ns.commands.materials = function()
    local lines = MT.Lines()
    for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else print(l) end end
end

-- Flow Improvements: a lot spare is worth a look.
ns:Register("advisor", "materials", {
    check = function(rest)
        local ok, _, spare, value = (rest and ns.perf.Try or pcall)(MT.Lines, rest)
        if not ok or (spare or 0) < 40 then return nil end
        local coin = ns.auction and ns.auction.Money or ns.Money
        return { { importance = 40, improves = { "Bags" },
            text = string.format("%d materials are spare: more than your professions keep (about %s). /flow materials lists each, what's kept for what, and where the rest goes.", spare, coin(value)) } }
    end,
})
