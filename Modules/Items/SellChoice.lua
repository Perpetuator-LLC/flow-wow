-------------------------------------------------------------------------------
-- Flow - Items/SellChoice.lua
-- Your own choices about what's sold: said as they're made, with a way back (26.53.106).
--
-- Four stacks of silk sold by hand, and nobody could tell whether Flow had taken that for a rule: "a button that says,
-- like, no, don't always sell it ... it'd be cool if it just showed up like, hey, new override added. And the user would
-- be like, nope, cancel that." It never was a rule: a sale by hand is that sale and nothing more. Now it says so.
--
--   What you sold by hand and Flow would have kept: "You sold 4 x 20 Silk Cloth. Just this once.", with "Always sell it".
--   A choice that lasts, wherever it's made: "From now on Flow always sells Silk Cloth.", with "Undo".
--
-- One line an item, in Flow Seller under what was sold, gone when the vendor closes; in Flow Banker in place of the words
-- over the grid, until your next click. Nothing to answer. With Flow Seller folded or off it's a line in chat.
--
-- Every lasting choice is written by D.SetChoice or D.SetNever (Disposition.lua), and both note here how it came about
-- (ns.db.sell.how: by what click, when, what it was before): "--- sell choices" in the diagnostics. The list of them all
-- is Seller overrides (Flow Banker's page), as ever.
-------------------------------------------------------------------------------

local _, ns = ...
local D = ns.disposition
local SC = {}
ns.sellChoice = SC

SC.MAX = 6      -- lines in Flow Seller at most, the newest
SC.GONE = 30    -- choices since undone or dropped that are still told in the diagnostics
-- This visit to a vendor:
SC.lines = {}   -- the lines, the newest first: { id, name, sold = { stack sizes }, why = Flow's reason to keep it, what = a choice, before }
SC.hand = {}    -- [id] = the stacks you sold yourself
SC.offer = {}   -- [id] = the most of it Flow offered to sell
SC.flow = {}    -- [id] = how many Flow sold
SC.said = {}    -- [id] = said in chat already

ns:OnLoad(function(saved)
    saved.sell = saved.sell or {}
    saved.sell.how = saved.sell.how or {}
end)
ns:PerCharacter("sell.how")
ns:Register("testAside", "sell choices", { of = function() return ns.db and ns.db.sell end, empty = { "how" } })
ns:Register("testAside", "sell lines", { of = function() return SC end, empty = { "lines", "hand", "offer", "flow", "said" } })

-------------------------------------------------------------------------------
-- The words
-------------------------------------------------------------------------------
SC.WORDS = {
    sell = "From now on Flow always sells %s.",
    keep = "From now on Flow always keeps %s.",
    back = "From now on Flow never sells %s.",   -- (bought back at a vendor)
    list = "From now on Flow puts %s on the auction house and won't have you wear it.",
}
SC.SHORT = { sell = "always sell", keep = "always keep", back = "never sold again (bought back)", destroy = "marked to destroy",
             list = "to the auction house, not worn", wear = "wear it" }
-- Pure: what you sold yourself. sizes: the stacks, one number each
function SC.SoldWords(name, sizes)
    local n, total, even = #sizes, 0, true
    for _, c in ipairs(sizes) do
        total = total + c
        if c ~= sizes[1] then even = false end
    end
    local what
    if total <= 1 then what = tostring(name)
    elseif n == 1 or total == n then what = total .. " " .. tostring(name)
    elseif even then what = string.format("%d x %d %s", n, sizes[1], tostring(name))
    else what = string.format("%d %s in %d stacks", total, tostring(name), n) end
    return "You sold " .. what .. ". Just this once."
end
-- Pure: a line's words and its button's.
function SC.Words(line)
    if line.what then return string.format(SC.WORDS[line.what], tostring(line.name)), "Undo" end
    return SC.SoldWords(line.name, line.sold or {}), "Always sell it"
end
-- Pure: the button's tooltip, and the line's.
function SC.Tip(line)
    if line.what then
        return { "Undo", "Takes it back: " .. (line.before and line.before.words or "Flow decides again") .. ". Every choice of yours is in Seller overrides (Flow menu, Windows)." }
    end
    return { "Always sell it", "Flow Seller sells every " .. tostring(line.name) .. " from now on. Leave it, and nothing changes: this was one sale.",
        line.why and ("Flow keeps it now: " .. tostring(line.why) .. ".") or nil }
end

local function nameOf(id, name)
    if type(name) == "string" then return name:match("%[(.-)%]") or name end
    local known = ns.api.ItemInfo and ns.api.ItemInfo(id)
    return type(known) == "string" and known ~= "" and known or ("item " .. tostring(id))
end

-------------------------------------------------------------------------------
-- Making a choice, and taking it back
-------------------------------------------------------------------------------
-- What stands for an item now: "sell", "keep", "destroy", "list", "wear", "back" (bought back: never sold again), or nil.
function SC.State(id)
    return D.Choice(id) or (ns.db.sell.never and ns.db.sell.never[id] and "back") or nil
end
-- How it came about (called by D.SetChoice and D.SetNever, after the change). was: what stood before
function SC.Note(id, by, was)
    local how = ns.db.sell.how or {}
    ns.db.sell.how = how
    local now = SC.State(id)
    how[id] = { what = now, by = by, at = time(), was = was }
    ns:Log("sell", string.format("choice: %s [%s]: %s (it was: %s), by %s", nameOf(id), tostring(id), now and SC.SHORT[now] or "Flow decides",
        was and SC.SHORT[was] or "Flow decides", tostring(by or "something that didn't say")))
    -- (Those taken back are kept a while, not for good.)
    local n, oldest = 0, nil
    for k, h in pairs(how) do
        if not h.what then
            n = n + 1
            if not oldest or (h.at or 0) < (how[oldest].at or 0) then oldest = k end
        end
    end
    if n > SC.GONE then how[oldest] = nil end
end
-- A choice that lasts. what: "sell", "keep", "back" or "list"; by: the click, in words; name: its name or link.
-- -> its line (SC.Words, SC.Undo), or nil when it stood already
function SC.Make(id, what, by, name)
    if not id or not SC.WORDS[what] then return nil end
    local was = SC.State(id)
    local before = { mine = D.Choice(id), never = ns.db.sell.never[id] and true or nil,
        words = was and ("back to \"" .. SC.SHORT[was] .. "\"") or nil }
    local changed
    if what == "back" then
        -- (Bought back what you had chosen to sell: that choice is over, or the next vendor gets it again.)
        if before.mine == "sell" then changed = D.SetChoice(id, nil, by) end
        changed = D.SetNever(id, true, by) or changed
    else
        changed = D.SetChoice(id, what, by)
        if changed and what == "sell" and before.never then D.SetNever(id, false, by) end
    end
    if not changed then return nil end
    return { id = id, name = nameOf(id, name), what = what, before = before }
end
-- Does a line's choice still stand? (Seller overrides may have changed it since.)
function SC.Stands(line) return line.what ~= nil and SC.State(line.id) == line.what end
-- What was before the click is back. -> true when there was something to take back
function SC.Undo(line)
    local before = line and line.what and line.before
    if not before then return false end
    D.SetChoice(line.id, before.mine, "Undo")
    D.SetNever(line.id, before.never, "Undo")
    line.what, line.before = nil, nil
    return true
end

-------------------------------------------------------------------------------
-- The lines of this visit
-------------------------------------------------------------------------------
-- One line an item: a new one takes over what's said of it already, and stands first.
function SC.Put(line)
    for i, l in ipairs(SC.lines) do
        if l.id == line.id then
            table.remove(SC.lines, i)
            line.sold, line.why = line.sold or l.sold, line.why or l.why   -- (Undo goes back to "Just this once.")
            break
        end
    end
    if line.what == "back" then line.sold = nil; SC.TookBack(line.id) end
    table.insert(SC.lines, 1, line)
    while #SC.lines > SC.MAX do table.remove(SC.lines) end
    return line
end
-- It's yours again: nothing was sold by hand.
function SC.TookBack(id)
    SC.hand[id] = nil
    for _, l in ipairs(SC.lines) do if l.id == id then l.sold = nil end end
end
-- Those with something to say now.
function SC.Now()
    for i = #SC.lines, 1, -1 do
        local l = SC.lines[i]
        if l.what and not SC.Stands(l) then l.what, l.before = nil, nil end
        if not l.what and not l.sold then table.remove(SC.lines, i) end
    end
    return SC.lines
end
-- Shown in Flow Seller; when that's folded, off or not there, said in chat (once a visit for a sale). The caller draws
-- Flow Seller again. quiet: no chat line (the self-tests). -> true when Flow Seller has it
function SC.Say(line, quiet)
    line = SC.Put(line)
    if ns.vendor.Says() then return true end
    if quiet or (not line.what and SC.said[line.id]) then return false end
    SC.said[line.id] = SC.said[line.id] or not line.what
    ns:Print((SC.Words(line)) .. (line.what and " To undo it: Seller overrides (Flow menu, Windows)." or ""))
    return false
end
-- The line's button: "Always sell it", or "Undo". -> true when something changed
function SC.Click(line)
    if line.what then return SC.Undo(line) end
    local made = SC.Make(line.id, "sell", "\"Always sell it\" in Flow Seller", line.name)
    if made then SC.Put(made) end
    return made ~= nil
end

-------------------------------------------------------------------------------
-- Sold by hand
-------------------------------------------------------------------------------
-- What Flow Seller offers to sell (Vendor.lua, each time its list is made): the most of it this visit.
function SC.Offered(list)
    local n = {}
    for _, e in ipairs(list or {}) do if e.id then n[e.id] = (n[e.id] or 0) + (e.count or 1) end end
    for id, c in pairs(n) do if c > (SC.offer[id] or 0) then SC.offer[id] = c end end
end
function SC.FlowSold(id, n) SC.flow[id] = (SC.flow[id] or 0) + (n or 1) end
-- A stack you sold yourself (SalesLog.lua reads them from the buyback tab; never a grey one). It leaves no choice. -> its
-- line, or nil: Flow would have sold it anyway
function SC.Sold(id, n, link)
    local hand = SC.hand[id] or {}
    SC.hand[id] = hand
    hand[#hand + 1] = n or 1
    local total = 0
    for _, c in ipairs(hand) do total = total + c end
    if total <= (SC.offer[id] or 0) - (SC.flow[id] or 0) then return nil end   -- (over what's kept: on Flow Seller's own list)
    local v = D:DecideId(id)
    if not v or v.action == "sell" then return nil end
    return { id = id, name = nameOf(id, link), sold = hand, why = v.reason }
end
ns:On("MERCHANT_SHOW", function() for _, k in ipairs({ "lines", "hand", "offer", "flow", "said" }) do wipe(SC[k]) end end)
ns:On("MERCHANT_CLOSED", function() wipe(SC.lines) end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function SC.Lines()
    local function day(at) return at and date("%d %b %H:%M", at) or "?" end
    local how = ns.db.sell.how or {}
    local ids, seen, gone = {}, {}, {}
    for _, list in ipairs({ ns.db.sell.mine or {}, ns.db.sell.never or {} }) do
        for id in pairs(list) do if not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    end
    for id, h in pairs(how) do if not seen[id] then gone[#gone + 1] = { id = id, h = h } end end
    table.sort(ids, function(a, b)
        local x, y = how[a] and how[a].at or 0, how[b] and how[b].at or 0
        if x ~= y then return x > y end
        return tostring(a) < tostring(b)
    end)
    table.sort(gone, function(a, b) return (a.h.at or 0) > (b.h.at or 0) end)
    local out = { string.format("your lasting choices about selling: %d (a sale by hand never makes one)", #ids) }
    for _, id in ipairs(ids) do
        local h, now = how[id], SC.State(id)
        -- (A record of another choice than the one that stands tells nothing about it.)
        local told = h and h.what == now and string.format("%s, by %s%s", day(h.at), tostring(h.by or "something that didn't say"),
            h.was and (", it was: " .. SC.SHORT[h.was]) or "") or "made before Flow noted how (26.53.106)"
        out[#out + 1] = string.format("  %s [%s]: %s; %s", nameOf(id), tostring(id), tostring(SC.SHORT[now] or now), told)
    end
    if #gone > 0 then out[#out + 1] = string.format("undone or dropped (the last %d):", SC.GONE) end
    for _, g in ipairs(gone) do
        out[#out + 1] = string.format("  %s [%s]: was %s; dropped %s, by %s", nameOf(g.id), tostring(g.id), SC.SHORT[g.h.was or ""] or "?", day(g.h.at),
            tostring(g.h.by or "something that didn't say"))
    end
    return out
end
