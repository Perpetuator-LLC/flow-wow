-------------------------------------------------------------------------------
-- Flow - Items/BankBags.lua
-- A bigger bag goes into the bank before it's sold (26.52.119).
--
-- "It should not sell a bag that's 12 slots if I have 10-slot bags in the bank.
-- I should swap it with one of those and then sell the 10-slot bags." A spare
-- bag was weighed against the four you wear and nothing else.
--
--   * At an open bank Flow remembers the bags in its bag slots: how big, which
--     item, how full, and the slots you've bought that are empty
--     (ns.db.bank.bags, this character's).
--   * Every bag you carry (and every one lying in the bank) is given a place:
--     the biggest first, on you before in the bank, the smallest bag there
--     first, and only as many as there are places. No place: a spare, sold or
--     auctioned. Never seen the bank: one bigger than BB.UNREAD_MIN waits.
--   * A profession's bag (herbs, ore...) only takes the place of its own kind,
--     or an empty slot.
--   * Flow Banker's Summary shows the swap and does it with a click, one at a
--     time, out of a fight. The game is asked again after it: nothing changed,
--     nothing is left on your pointer, and you're told to do it by hand.
--     A bank bag with things in it: only once Flow has seen this client carry
--     them over when you did it yourself (ns.db.bankBagsMove).
-- What this client says about its bank is in the diagnostics ("--- bank bags").
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local D = ns.disposition
local S = ns.bagSlots
local BB = {}
ns.bankBags = BB

BB.UNREAD_MIN = 6     -- a bag bigger than this is kept until Flow has seen the bank's
BB.LARGEST = 36       -- a container bigger than this, with no bag to read, is the bank itself
BB.TRIES, BB.WAIT = 10, 0.3   -- looks after a swap, and the seconds between them

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the bank's bags. ids: its containers, in order. q: { main = { [id] = true } (never a bag), slots(id), used(id),
--   inv(id) (equipment slot or nil), item(inv) (the bag's item or nil), kind(itemID), bought(id, i) (i: its number among the bag slots) }
--   -> { { bag, size, used, inv, id, kind, sure } }: size 0 is a bought slot with no bag; sure: the game names its item
function BB.Read(ids, q)
    local out, i = {}, 0
    for _, id in ipairs(ids or {}) do
        local size = not q.main[id] and q.slots(id) or nil
        local inv = size and q.inv(id) or nil
        local item = inv and q.item(inv) or nil
        if item and not q.kind(item) then item, inv = nil, nil end   -- (not a bag: then that isn't its slot, never touched)
        if size and (item or size <= BB.LARGEST) then
            i = i + 1
            if size > 0 or q.bought(id, i) then
                out[#out + 1] = { bag = id, size = size, used = q.used(id) or 0, inv = inv, id = item, kind = item and q.kind(item) or nil, sure = item and true or nil }
            end
        end
    end
    return out
end
-- Pure: the bank's bags from a bank read before 26.52.119 ({ bag, slots, used } a container), so the ones it saw count
-- before you're next there.
function BB.FromParts(parts, main)
    local out = {}
    for _, p in ipairs(parts or {}) do
        if p.bag and not main[p.bag] and (p.slots or 0) > 0 and p.slots <= BB.LARGEST then
            out[#out + 1] = { bag = p.bag, size = p.slots, used = p.used or 0 }
        end
    end
    return out
end
-- Pure: did a bag change for another with things in it, and were they still there? -> true, or nil (nothing to learn)
function BB.Moved(old, new)
    local was = {}
    for _, b in ipairs(old or {}) do was[b.bag] = b end
    for _, b in ipairs(new or {}) do
        local o = was[b.bag]
        if o and o.id and b.id and o.id ~= b.id and (o.used or 0) > 0 and (b.used or 0) >= o.used then return true end
    end
    return nil
end
-- Pure: the same bags as before (how full they are doesn't count)?
function BB.Same(a, b)
    if #(a or {}) ~= #(b or {}) then return false end
    for i, x in ipairs(a or {}) do
        local y = b[i]
        if x.bag ~= y.bag or x.size ~= y.size or x.id ~= y.id then return false end
    end
    return true
end

-- Pure: may this bag go in that place? An empty one takes any; else its own kind, smaller. (nil kind: an ordinary bag)
local function fits(c, p)
    if p.size == 0 then return not p.only or (c.kind or 0) ~= 0 end
    return (c.kind or 0) == (p.kind or 0) and p.size < c.size
end
-- Pure: who goes where. carried: { { key, size, kind, away } }; worn, bank: { { size, kind, bag, used, only } }
--   (only: the pouch's slot, for a profession's bag); seen: the bank has been read.
--   -> { [key] = { what = "wear" | "bank" | "unread" | "spare", place, taken = a place it would have had went to another } }
function BB.Judge(carried, worn, bank, seen)
    local list, out, gone = {}, {}, {}
    for i, c in ipairs(carried or {}) do if c.size then list[#list + 1] = { c = c, i = i } end end
    table.sort(list, function(a, b)
        if a.c.size ~= b.c.size then return a.c.size > b.c.size end
        if (a.c.away and 1 or 0) ~= (b.c.away and 1 or 0) then return not a.c.away end
        return a.i < b.i
    end)
    local function best(c, places)
        local found, taken
        for _, p in ipairs(places or {}) do
            if fits(c, p) then
                if gone[p] then taken = true
                elseif not found or p.size < found.size or (p.size == found.size and (p.used or 0) < (found.used or 0)) then found = p end
            end
        end
        return found, taken
    end
    for _, e in ipairs(list) do
        local c = e.c
        local p, t1 = best(c, worn)
        local what, t2 = "wear", nil
        if not p then p, t2 = best(c, bank); what = "bank" end
        if p then gone[p] = true
        elseif not seen and c.size > BB.UNREAD_MIN then what = "unread"
        else what = "spare" end
        out[c.key] = { what = what, place = p, taken = t1 or t2, seen = seen }
    end
    return out
end
-- Pure: "a 12-slot bag", "an 8-slot bag".
local function aBag(size) return string.format("%s %d-slot bag", (size == 8 or size == 11 or size == 18) and "an" or "a", size) end
-- Pure: the words for a verdict.
function BB.Words(size, r)
    local p = r.place
    if r.what == "wear" then
        if p.size == 0 then return aBag(size) .. ", and a bag slot of yours is empty: put it on" end
        return string.format("%s, bigger than a %d-slot one you wear: put it on", aBag(size), p.size)
    elseif r.what == "bank" then
        if p.size == 0 then return aBag(size) .. ", and a bag slot of your bank is empty: put it in there" end
        return string.format("%s, bigger than a %d-slot one in your bank: swap it in there", aBag(size), p.size)
    elseif r.what == "unread" then
        return aBag(size) .. ": kept until you've opened your bank once, in case it's bigger than one there"
    end
    if r.taken then return string.format("spare %d-slot bag: other bags of yours take every place for one", size) end
    if not r.seen then return string.format("spare %d-slot bag: every bag you wear is as big or bigger", size) end
    return string.format("spare %d-slot bag: every bag you wear, and every one in your bank, is as big or bigger", size)
end
-- Pure: why a swap can't be done with a click, or nil. o: { atBank, fight, moves (this client carries a bag's things
-- over), failed (it was tried and the game didn't), free (empty slots in the bank outside that bag) }
function BB.WhyNot(p, o)
    if not o.atBank then return "At a bank." end
    if o.fight then return "After the fight." end
    if o.failed then return "The game didn't do it for Flow: drag the bag onto that bag slot of your bank yourself." end
    if not p.inv or (p.size > 0 and not p.sure) then return "Flow can't reach that bag slot here: drag the bag onto it yourself." end
    if (p.used or 0) > 0 and not o.moves then
        if (o.free or 0) >= p.used then return string.format("Take the %d thing(s) out of the %d-slot bag first: the rest of your bank has room for them.", p.used, p.size) end
        return string.format("The %d-slot bag has %d thing(s) in it, and the rest of your bank has no room for them.", p.size, p.used)
    end
    return nil
end
-- Pure: the step's words for these swaps ("swap a 12-slot bag in"), or nil.
function BB.StepWords(swaps)
    local n = #(swaps or {})
    if n == 0 then return nil end
    if n > 1 then return string.format("swap %d bigger bags in", n) end
    local s = swaps[1]
    return string.format("%s %s in", s.place.size == 0 and "put" or "swap", aBag(s.size))
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
-- A bag's kind: 0 an ordinary one, else a number of its own (herbs, ore, a quiver); nil: not a bag, or not loaded.
function BB.KindOf(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (id and f) then return nil end
    local ok, _, _, _, _, _, class, sub = pcall(f, id)
    if not ok then return nil end
    if class == 1 then return sub or 0 end
    if class == 11 then return 100 + (sub or 0) end   -- (quivers and ammo pouches)
    return nil
end
function BB.SizeOf(link)
    local G = ns.gear
    if not (link and G and G.TooltipLines) then return nil end
    local ok, lines = pcall(G.TooltipLines, G, link)
    return ok and D.BagSize(lines) or nil
end
-- The bags you wear, and the profession pouch (only: an empty one is for a profession's bag).
function BB.Worn()
    local out, IB = {}, ns.infoBar
    local sizes = D.WornBags()
    for bag = 1, 4 do
        local id = S.Held(IB.BagInvSlot(bag))
        out[#out + 1] = { bag = bag, size = sizes[bag], kind = BB.KindOf(id) }
    end
    if IB.POUCH then
        out[#out + 1] = { bag = IB.POUCH, size = S.Slots(IB.POUCH), kind = BB.KindOf((S.Held(IB.BagInvSlot(IB.POUCH)))), only = true }
    end
    return out
end
-- The containers that are never a bag in a slot: the bank's own, the reagent bank, the keyring.
local function mains()
    local out = { [-1] = true }
    for _, id in ipairs({ BANK_CONTAINER or false, REAGENTBANK_CONTAINER or false, ns.infoBar and ns.infoBar.KEYRING or false }) do
        if id then out[id] = true end
    end
    return out
end
-- The bank's bags as last seen, and whether the bank was ever read.
function BB.Bank()
    local bank = ns.db.bank or {}
    if not bank.seenAt then return {}, false end
    return bank.bags or BB.FromParts(bank.parts, mains()), true
end

-- Which of the bank's bag slots you've bought, as this client says it: the bank's tabs by number, or a count.
-- -> { [container] = true } or nil, count or nil
local function bought()
    local C, ids, n = C_Bank, nil, nil
    local kind = Enum and Enum.BankType and Enum.BankType.Character
    if C and C.FetchPurchasedBankTabData and kind then
        local ok, list = pcall(C.FetchPurchasedBankTabData, kind)
        for _, tab in ipairs(ok and type(list) == "table" and list or {}) do
            if type(tab) == "table" and tab.ID then ids = ids or {}; ids[tab.ID] = true end
        end
    end
    if type(GetNumBankSlots) == "function" then
        local ok, c = pcall(GetNumBankSlots)
        n = ok and tonumber(A.Safe(c)) or nil
    end
    return ids, n
end
-- What this client answers about its bank, in lines, for the diagnostics (kept with the bank: it only answers there).
local function asked(ids, used)
    local out = {}
    local function has(t, ...)
        local bits = {}
        for _, name in ipairs({ ... }) do bits[#bits + 1] = name .. (type((t or {})[name]) == "function" and " yes" or " no") end
        return table.concat(bits, ", ")
    end
    out[#out + 1] = "C_Container: " .. has(C_Container, "ContainerIDToInventoryID", "PutItemInBag", "PickupBagFromSlot", "PickupContainerItem", "GetBagName")
    out[#out + 1] = "functions: " .. has(_G, "PutItemInBag", "PickupBagFromSlot", "PickupInventoryItem", "BankButtonIDToInvSlotID", "GetNumBankSlots", "PurchaseSlot")
    local names = {}
    for k, v in pairs(type(C_Bank) == "table" and C_Bank or {}) do if type(v) == "function" then names[#names + 1] = k end end
    table.sort(names)
    out[#out + 1] = "C_Bank: " .. (#names > 0 and table.concat(names, ", ") or "none")
    local index = {}
    for k, v in pairs(Enum and Enum.BagIndex or {}) do index[#index + 1] = tostring(k) .. " " .. tostring(v) end
    table.sort(index)
    out[#out + 1] = "Enum.BagIndex: " .. (#index > 0 and table.concat(index, ", ") or "none")
        .. "; BANK_CONTAINER " .. tostring(BANK_CONTAINER) .. ", NUM_BANKBAGSLOTS " .. tostring(NUM_BANKBAGSLOTS)
    local tabs, n = bought()
    local t = {}
    for id in pairs(tabs or {}) do t[#t + 1] = tostring(id) end
    table.sort(t)
    out[#out + 1] = "bought: tabs " .. (tabs and table.concat(t, ", ") or "not said") .. "; GetNumBankSlots " .. tostring(n)
    for _, id in ipairs(ids) do
        local inv = S.InvSlot(id)
        local item, link = S.Held(inv)
        out[#out + 1] = string.format("container %s: %d slot(s), %d used, equipment slot %s, holds %s [%s]", tostring(id), S.Slots(id), used[id] or 0, tostring(inv),
            type(link) == "string" and link:match("%[(.-)%]") or "nothing the game names", tostring(item))
    end
    return out
end
-- At an open bank, as SkillPlan.lua reads what's in it: ids its containers, parts { { bag, slots, used } }.
-- -> the bags, the game's answers
function BB.ReadNow(ids, parts)
    local used = {}
    for _, p in ipairs(parts or {}) do used[p.bag] = p.used end
    local tabs, n = bought()
    local bags = BB.Read(ids, { main = mains(), slots = S.Slots, used = function(id) return used[id] end, inv = S.InvSlot, item = S.Held, kind = BB.KindOf,
        bought = function(id, i) return tabs and tabs[id] or (not tabs and n ~= nil and i <= n) or false end })
    return bags, asked(ids, used)
end
-- The bank was read again: what the change says, and the verdicts on your bags with it. old: the bank before
function BB.Was(old)
    local now = ns.db.bank and ns.db.bank.bags
    if BB.Moved(old and old.bags, now) then ns.db.bankBagsMove = true end
    if old and old.bags and BB.Same(old.bags, now) then return false end
    D:Invalidate()
    local B = ns.banker
    if B and B.AtBank() and not (B.frame and B.frame:IsShown()) and #BB.Swaps() > 0 then B.BankOpened() end
    return true
end

-------------------------------------------------------------------------------
-- The verdict (it was in Disposition.lua until 26.52.119)
-------------------------------------------------------------------------------
-- Every bag you carry, and those lying in the bank: { { key, bag, slot, link, id, name, size, kind, away } }
function BB.Carried()
    local out = {}
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        local kind = BB.KindOf(id)
        local mine = kind and D.Choice(id)   -- (one you chose to sell takes no place)
        if kind and kind < 100 and (mine == nil or mine == "keep") then
            out[#out + 1] = { key = bag .. ":" .. slot, bag = bag, slot = slot, link = link, id = id, name = link:match("%[(.-)%]"), size = BB.SizeOf(link), kind = kind }
        end
    end)
    for id, n in pairs(ns.db.bank and ns.db.bank.items or {}) do
        local kind = BB.KindOf(id)
        local link = kind and kind < 100 and A.ItemInfo and select(2, A.ItemInfo(id)) or nil
        if type(link) == "string" then
            for i = 1, math.min(tonumber(n) or 1, 8) do
                out[#out + 1] = { key = "id:" .. id .. (i > 1 and ":" .. i or ""), link = link, id = id, name = link:match("%[(.-)%]"), size = BB.SizeOf(link), kind = kind, away = true }
            end
        end
    end
    return out
end
local memo = {}
-- Who goes where now: -> { [key] = verdict }, the bags. Kept until your bags, the bank or a tooltip change.
function BB.Now(more)
    if not more and memo.gen == D.keyGen and memo.bank == ns.db.bank then return memo.by, memo.carried end
    local carried = BB.Carried()
    if more then carried[#carried + 1] = more end
    local bank, seen = BB.Bank()
    local by = BB.Judge(carried, BB.Worn(), bank, seen)
    if not more then memo.gen, memo.bank, memo.by, memo.carried = D.keyGen, ns.db.bank, by, carried end
    return by, carried
end
function BB.Forget() memo.gen = nil end

-- What a bag's verdict comes to. sell(why): the auction house or a vendor, for one that may be traded.
function BB.Verdict(i, size, r, sell)
    local why = BB.Words(size, r)
    if r.what ~= "spare" then return { action = "keep", reason = why } end
    if (i.sellPrice or 0) <= 0 then return nil end
    -- (0.35.466: "Flow vendored a Red Woolen Bag of mine ... they're selling on
    -- the auction house for 20 silver, and the item's price is 7 silver". A
    -- bag you can still trade goes to the auction house when Flow has seen a
    -- price that's worth it, like any other thing; else to the vendor.)
    if D.SpareBagTrades(i.bound) then return sell(why) end
    return { action = "sell", reason = why }
end
ns:Register("disposition", "spareBag", { order = 28, check = function(i)
    if i.classID ~= 1 or not i.link then return nil end
    local size = BB.SizeOf(i.link)
    if not size then return nil end
    local key = i.bag and (i.bag .. ":" .. i.slot) or "id:" .. tostring(i.id)
    local r = BB.Now()[key]
    if not r then r = BB.Now({ key = key, size = size, kind = i.subclassID or 0, away = i.away })[key] end
    return BB.Verdict(i, size, r, function(why) return D.SaleOf(i, why) end)
end })

-------------------------------------------------------------------------------
-- The swap
-------------------------------------------------------------------------------
-- The bags that go into the bank: { { bag, slot (where it lies; nil: in the bank), link, id, name, size, place } }, those
-- into an empty bag first.
function BB.Swaps()
    local by, carried = BB.Now()
    local out = {}
    for _, c in ipairs(carried) do
        local r = by[c.key]
        -- (Another rule may part with it: bought to sell again. That one isn't offered.)
        local v = r and r.what == "bank" and not c.away and D:Decide(c.bag, c.slot, c.link)
        if r and r.what == "bank" and not (v and v.action ~= "keep") then
            out[#out + 1] = { bag = c.bag, slot = c.slot, away = c.away, link = c.link, id = c.id, name = c.name, size = c.size, place = r.place }
        end
    end
    table.sort(out, function(a, b)
        if (a.place.used or 0) ~= (b.place.used or 0) then return (a.place.used or 0) < (b.place.used or 0) end
        return a.place.bag < b.place.bag
    end)
    return out
end
BB.failed = {}   -- [container] = true: the game didn't do it, this session
-- Why this one can't be done with a click now, or nil.
function BB.Why(s)
    local B = ns.banker
    local free = 0
    for _, p in ipairs(ns.db.bank and ns.db.bank.parts or {}) do
        if p.bag ~= s.place.bag then free = free + math.max(0, (p.slots or 0) - (p.used or 0)) end
    end
    return BB.WhyNot(s.place, { atBank = B.AtBank(), fight = InCombatLockdown(), moves = ns.db.bankBagsMove, failed = BB.failed[s.place.bag], free = free })
end
-- Pure: a swap's line in Flow Banker, and its tooltip.
function BB.Line(s)
    return string.format("%s, %d slots%s", tostring(s.name), s.size, s.place.size > 0 and string.format(" (for a %d-slot one)", s.place.size) or " (an empty bag slot)")
end
function BB.Tip(s, why)
    return { "Goes into a bag slot of your bank.",
             s.place.size > 0 and string.format("Why: it's bigger than the %d-slot bag there. That one comes out, and Flow sells it if it's no use elsewhere.", s.place.size)
                 or "Why: that bag slot of your bank is empty.",
             why or "Click: put it in." }
end

-- Pure: is the new bag in its slot? size, id: what the slot holds now
function BB.Settled(s, size, id) return size == s.size and (id == nil or id == s.id) end
-- Does one swap: the bag onto the pointer, into the slot, and then looks whether the game did it. s: BB.Swaps' (nil: the
-- first that can be done). after(ok): when it's known. -> true when it began, else false and why
function BB.Swap(s, after)
    if BB.busy then return false, "One is still on its way." end
    if not s then
        for _, one in ipairs(BB.Swaps()) do if not BB.Why(one) then s = one break end end
    end
    if not s then return false, "No bag to swap now." end
    local why = BB.Why(s)
    if why then return false, why end
    if S.CursorFull() then return false, "Something is on your pointer: put it down first." end
    local bag, slot = s.bag, s.slot
    if s.away then
        local at = ns.skillPlan.BankSlotsWith({ [s.id] = true })[1]
        if at then bag, slot = at[1], at[2] end
    end
    local there = bag and slot and S.LinkAt(bag, slot)
    if not there or tonumber(there:match("item:(%d+)")) ~= s.id then return false, "That bag has moved: look again." end
    S.Pick(bag, slot)
    if not S.CursorFull() then return false, "The game didn't pick the bag up." end
    S.Call("put", s.place.inv)
    BB.busy = true
    BB.Look(s, 1, after)
    return true
end
-- One look after a swap (and the next one, BB.WAIT later, until it's there or BB.TRIES are over).
function BB.Look(s, try, after)
    local function look()
        local ok = BB.Settled(s, S.Slots(s.place.bag), (S.Held(s.place.inv)))
        if not ok and try < BB.TRIES and ns.banker.AtBank() then return BB.Look(s, try + 1, after) end
        BB.Done(s, ok)
        if after then after(ok) end
    end
    C_Timer.After(BB.WAIT, look)
end
-- It's in, or it isn't: nothing stays on the pointer either way.
function BB.Done(s, ok)
    BB.busy = nil
    if S.CursorFull() then
        local bag, slot = nil, nil
        if ok and not InCombatLockdown() then bag, slot = S.EmptySlot() end
        if bag then S.Pick(bag, slot) end
        if S.CursorFull() then S.Drop() end
    end
    if ok then
        ns:Print(string.format("Flow Banker: %s (%d slots) is in your bank's bag slot now%s.", s.link or s.name, s.size,
            s.place.size > 0 and string.format(", and the %d-slot bag is out", s.place.size) or ""))
    else
        BB.failed[s.place.bag] = true
        ns:Print(string.format("Flow Banker: the game didn't put %s in that bag slot. Drag it there yourself: the bag slots are on your bank's window.", s.link or s.name))
    end
    ns:Log("bank", string.format("bag swap: %s (%d slots) into container %s (%d slots, %d used), equipment slot %s: %s", tostring(s.name), s.size, tostring(s.place.bag),
        s.place.size, s.place.used or 0, tostring(s.place.inv), ok and "done" or "not done"))
    D:Invalidate()
    if ns.skillPlan and ns.skillPlan.ReadBank then pcall(ns.skillPlan.ReadBank) end
    if ns.banker.frame and ns.banker.frame:IsShown() then ns.banker:Fill() end
end
-- Flow Banker's button and its line: do it, or say why not. -> did it begin
function BB.Click(s)
    local ok, why = BB.Swap(s)
    if not ok then ns:Print("Flow Banker: " .. tostring(why)) end
    return ok
end

-------------------------------------------------------------------------------
-- For the diagnostics
-------------------------------------------------------------------------------
function BB.Lines()
    local bank = ns.db.bank or {}
    local bags, seen = BB.Bank()
    local out = { string.format("bags in your bank (%s): %d", not seen and "never read" or (bank.bags and "read " or "from a bank read before 26.52.119, ") .. date("%d %b %H:%M", bank.seenAt), #bags) }
    local function line(p, where)
        return string.format("  %s %s: %s, kind %s%s%s", where, tostring(p.bag), p.size == 0 and "empty" or p.size .. " slots", tostring(p.kind),
            p.used and string.format(", %d used", p.used) or "", p.id and string.format(" [%s], equipment slot %s", tostring(p.id), tostring(p.inv)) or "")
    end
    for _, p in ipairs(bags) do out[#out + 1] = line(p, "bank") end
    for _, p in ipairs(BB.Worn()) do out[#out + 1] = line(p, "worn") end
    local by, carried = BB.Now()
    for _, c in ipairs(carried) do
        local r = by[c.key]
        out[#out + 1] = string.format("  carried %s [%s] at %s: %s", tostring(c.name), tostring(c.id), c.key, r and BB.Words(c.size, r) or "size not read yet")
    end
    for _, s in ipairs(BB.Swaps()) do out[#out + 1] = "  to swap in: " .. BB.Line(s) .. ": " .. (BB.Why(s) or "one click") end
    out[#out + 1] = "  a bank bag's things go along when it's swapped: " .. (ns.db.bankBagsMove and "yes, seen" or "not known")
    for _, l in ipairs(bank.asked or { "the game's own answers: none yet, open the bank once" }) do out[#out + 1] = "  " .. l end
    return out
end
