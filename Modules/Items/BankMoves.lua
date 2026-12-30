-------------------------------------------------------------------------------
-- Flow - Items/BankMoves.lua
-- What Flow Banker's buttons move, and the same said on its grids (26.53.76).
--
-- "I went under the withdraw tab and it was pretty confusing ... it just said withdraw all, and it looked like it was
-- going to withdraw all those things in the list, and that list is actually my selections."
--
-- Withdraw was still the old "To sell" list: what Flow Seller takes from your bags, what you chose to keep, and last
-- what comes out of the bank. Now Deposit is your bags and Withdraw is your bank, both as a grid, and each button moves
-- the green ones of its own grid and nothing else:
--   * One choice for both (B.Rules): "bank" stays in or goes into the bank, "carry" comes out or stays with you.
--     So what you take out is never put back by the next Deposit.
--   * The grids are made of the lists the buttons go by (B.List, B.TakeOut), never of a rule of their own.
--   * A button says how many stacks go now, by the room there is; with none it's grey and its tooltip says why.
-- The window itself, the lists and the moving are in Banker.lua.
-------------------------------------------------------------------------------

local _, ns = ...
local B = ns.banker

local function stacks(n) return string.format("%d stack%s", n, n == 1 and "" or "s") end

-------------------------------------------------------------------------------
-- The grids
-------------------------------------------------------------------------------
-- Pure: is a cell green? In your bags: it goes to the bank. In the bank: it comes out.
function B.Green(cell)
    if cell.side == "bank" then return cell.out == true end
    return cell.bank == true
end

local function greenFirst(a, b)
    local ga, gb = B.Green(a), B.Green(b)
    if ga ~= gb then return ga end
    if a.name ~= b.name then return tostring(a.name) < tostring(b.name) end
    return (a.id or 0) < (b.id or 0)
end

-- Pure: Deposit's cells (B.PutCells) put right by what the button moves (list: B.List's rows). Spare stacks go though the
-- thing itself stays, and what Flow just took out isn't put back, whatever the rules say of it.
function B.AgreePut(cells, list)
    local going = {}
    for _, r in ipairs(list or {}) do if r.id then going[r.id] = r end end
    for _, c in ipairs(cells) do
        local r = going[c.id]
        if r then
            if not c.bank then c.bank, c.why = true, r.waitWhy or r.reason end
            if (r.count or 0) < (c.count or 0) then c.of, c.count = c.count, r.count end
        elseif c.bank then
            c.bank, c.why = false, "Flow just took it out of the bank"
        end
    end
    table.sort(cells, greenFirst)
    return cells
end

-- Pure: Withdraw's cells: everything in your bank, what comes out first.
--   items: { [itemID] = count }; take: B.TakeOut's rows; stay: { [itemID] = why it's held back now };
--   rules: your choices; name(id) -> its name or nil
function B.OutCells(items, take, stay, rules, name)
    local coming, out = {}, {}
    for _, r in ipairs(take or {}) do if r.id then coming[r.id] = r end end
    for _, b in ipairs(B.BankRows(items, name)) do
        local r = coming[b.id]
        local n = r and math.min(r.count or b.count, b.count) or b.count
        out[#out + 1] = { id = b.id, name = b.name, count = n, of = n < b.count and b.count or nil, side = "bank",
                          out = r ~= nil, bank = r == nil, row = r, mine = rules and rules[b.id] or nil,
                          why = r == nil and stay and stay[b.id] or nil }
    end
    table.sort(out, greenFirst)
    return out
end

-- Pure: why a thing stays in the bank, when nothing holds it back: v is Flow's verdict on it (nil: not loaded).
--   -> the words after "Stays in the bank:", and Flow's reason to keep it
function B.StayWords(v)
    if type(v) ~= "table" then return "nothing needs it now" end
    if v.action == "keep" and not v.destroy then return "nothing needs it now", v.reason end
    if B.NOT_OUT[v.item and v.item.classID or 0] then return "gear and quest items come out only when you say so" end
    return "nothing needs it now"
end

-- Pure: a green cell of Withdraw: what for, and the reason behind it when there's more to say.
B.OUT_WORDS = { sell = "to sell at a vendor", ah = "to sell at the auction house", destroy = "to let go, nothing uses it",
                route = "for a step on your route" }
function B.OutWords(row)
    if row.action == "carry" then return "your choice" end
    if row.action == "quest" then return "for your quest " .. tostring(row.reason) end
    if row.action == "prof" then return tostring(row.reason) end
    return B.OUT_WORDS[row.action] or "Flow's choice", row.reason
end

-- A Withdraw cell's tooltip, three lines as Deposit's: where it goes, why, the clicks.
-- (Why one stays is asked of Flow only when it's pointed at.)
local function withWhy(cell)
    if cell.out or cell.mine or cell.why then return cell end
    local D = ns.disposition
    local ok, v = pcall(D.DecideId, D, cell.id)
    cell.why, cell.reason = B.StayWords(ok and v or nil)
    if ns.itemGoals and ns.itemGoals.Want and (ns.itemGoals.Want(cell.id) or 0) > 0 then cell.why = "you're saving it (/flow goal)" end
    return cell
end
function B.OutTip(cell)
    if cell.id then withWhy(cell) end
    local out = {}
    local n = cell.of and string.format("%d of %d, ", cell.count, cell.of) or ""
    if cell.out then
        local what, why = B.OutWords(cell.row or {})
        out[1] = { text = "Comes out to your bags: " .. n .. what .. ".", r = 0.2, g = 0.9, b = 0.3 }
        local short = ns.disposition.ShortReason(why)
        if short ~= "" then out[2] = { text = "Why: " .. short .. ".", r = 1, g = 0.82, b = 0 } end
    else
        out[1] = { text = "Stays in the bank: " .. (cell.mine and "your choice" or tostring(cell.why or "nothing needs it now")) .. ".",
                   r = 0.8, g = 0.8, b = 0.8 }
        local short = ns.disposition.ShortReason(cell.reason)
        if short ~= "" then out[2] = { text = "Flow keeps it: " .. short .. ".", r = 1, g = 0.82, b = 0 } end
    end
    out[#out + 1] = { text = "Click: " .. (cell.out and "leave it in the bank" or "take it out") .. ". Right-click: Flow's choice.", r = 0.6, g = 0.6, b = 0.6 }
    return out
end

-- Pure: cells in the places they stood in (order: { [itemID] = place }), new ones after them. A click that sent its cell
-- to the other end of the grid would leave the mouse on something else: a second click switches the same thing back.
function B.SameOrder(cells, order)
    if not order then return cells end
    local at = {}
    for i, c in ipairs(cells) do at[c] = order[c.id] or (100000 + i) end
    table.sort(cells, function(a, b) return at[a] < at[b] end)
    return cells
end
function B.KeepOrder()
    B.order = {}
    for i, c in ipairs(B.cellsNow or {}) do if c and c.id then B.order[c.id] = i end end
end

-- Pure: the words above a grid (two lines at most). way: "put" | "take"; green: stacks that go; n: how many fit now;
-- atBank; seen: "2 h ago" (Withdraw away from a bank); more: there's more to scroll to
function B.GridNote(way, green, n, atBank, seen, more)
    local put = way == "put"
    local tail = more and " (scroll)" or ""
    if way == "take" and not atBank then
        return "At a bank, only the green ones come out. Grey stays in the bank. Click one to switch it. Seen " .. tostring(seen) .. "." .. tail
    end
    if green <= 0 then
        return (put and "Nothing goes in: what Flow keeps here you carry or need soon. Click one to put it in the bank."
            or "Nothing comes out: Flow wants none of this now. Click one to take it out.") .. tail
    end
    local room = ""
    if atBank and n < green then room = n > 0 and string.format(", room for %d now", n) or ", no room now" end
    return string.format("Only the green ones %s: %s%s. Grey stays %s. Click one to switch it.%s", put and "go in" or "come out",
        stacks(green), room, put and "with you" or "in the bank", tail)
end

-------------------------------------------------------------------------------
-- What goes now
-------------------------------------------------------------------------------
-- Pure: room left on the stacks a thing already has in the bank: { [itemID] = how many more fit on them }.
--   layout: the bank slot by slot ({ id, count } or false); most(id) -> a full stack, or nil
function B.StackRoom(layout, most)
    local out = {}
    for _, s in ipairs(layout or {}) do
        if type(s) == "table" and s[1] then
            local full = most(s[1])
            if full and full > (s[2] or 1) then out[s[1]] = (out[s[1]] or 0) + full - (s[2] or 1) end
        end
    end
    return out
end
-- Pure: the bag slots that go in now. slots: { { bag, slot, itemID, count } }; free: the bank's empty slots (nil: not
-- known, all go); room: B.StackRoom's. A stack that fits on the ones there takes no slot.
function B.FitIn(slots, free, room)
    if free == nil then return slots or {} end
    local out, left, spare = {}, free, {}
    for id, n in pairs(room or {}) do spare[id] = n end
    for _, s in ipairs(slots or {}) do
        local id, n = s[3], s[4] or 1
        if (spare[id] or 0) >= n then
            spare[id] = spare[id] - n
            out[#out + 1] = s
        elseif left > 0 then
            left, spare[id] = left - 1, 0
            out[#out + 1] = s
        end
    end
    return out
end
local function fullStack(id)
    local ok, _, _, _, _, _, _, _, most = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
    return ok and tonumber(most) or nil
end
local function bagsFree() return ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil end

-- What each button moves: { green = stacks that go, n = how many of them fit now, slots = those }.
function B.PutPlan(list)
    local all = B.PutSlots(list)
    local fit = B.FitIn(all, B.BankFree(), B.StackRoom(ns.db.bank and ns.db.bank.layout, fullStack))
    return { green = #all, n = #fit, slots = fit }
end
function B.TakePlan(rows)
    local all = B.BankSlotsOut(rows)
    local fit = B.FitOut(all, B.UrgentOut(rows), bagsFree(), B.KEEP_FREE)
    return { green = #all, n = #fit, slots = fit }
end
-- Pure: which way Move all starts (B.FirstMove), by what's to go whether or not it fits yet. Where nothing fits either
-- way, a thing is swapped for a thing; where something does, that goes first.
function B.StartWith(bags, bank, put, take)
    local first = B.FirstMove(bags, bank, put.green, take.green)
    if put.green <= 0 or take.green <= 0 then return first end
    if put.n + take.n <= 0 then return "swap" end
    if first == "swap" then return put.n > 0 and "put" or "take" end
    return first
end
function B.FirstNow(put, take) return B.StartWith(bagsFree(), B.BankFree(), put, take) end

-- Pure: a button. way: "put" | "take" | "all"; plan: of its way; for "all" { put, take, first }.
--   -> its words, whether it can be pressed, its tooltip's lines
B.WAY_WORDS = { put = "Deposit", take = "Withdraw", all = "Move all" }
function B.Button(way, plan, atBank)
    local name = B.WAY_WORDS[way]
    if not atBank then return "At a bank", false, { name, "Works while your bank is open." } end
    if way == "all" then
        local put, take = plan.put, plan.take
        if put.green + take.green <= 0 then return name, false, { name, "Nothing to put away and nothing to take out." } end
        if plan.first ~= "swap" and put.n + take.n <= 0 then return name, false, { name, "No room: your bank is full, or your bags are." } end
        return name, true, { name, "Deposits and withdraws everything listed here, one side making room for the other. With no room on either it swaps a thing for a thing." }
    end
    if plan.green <= 0 then
        return name, false, { name, way == "put" and "Nothing to put away." or "Nothing to take out." }
    end
    if plan.n <= 0 then
        return name, false, { name, way == "put" and string.format("Your bank is full: %s to put away.", stacks(plan.green))
            or string.format("No room in your bags: %s to take out. It leaves %d slots free, except for a step, a quest or your own choice.", stacks(plan.green), B.KEEP_FREE) }
    end
    local words = name .. " " .. plan.n
    local rest = plan.green > plan.n and string.format(" %d more when there's room.", plan.green - plan.n) or ""
    return words, true, { words, (way == "put" and "Puts %s into your bank.%s" or "Takes %s out to your bags.%s"):format(stacks(plan.n), rest) }
end
-- A button drawn, its tooltip's lines kept on it.
function B.DrawButton(b, way, plan, atBank)
    local words, on, tip = B.Button(way, plan, atBank)
    b:SetText(words)
    b:SetEnabled(on)
    b.tip = tip
end

-------------------------------------------------------------------------------
-- What you chose to sell or keep: Flow Seller's Overrides button opens it
-------------------------------------------------------------------------------
-- (It was Withdraw's list, and its Overrides, until 26.53.76. No button of the bank's here: nothing on it moves.)
B.CHOICES_HEAD, B.SELLS_HEAD = "What you chose to sell or keep", "What Flow sells or lets go from your bags"
-- Where a choice made on Deposit is undone.
B.UNDO = "undo it in Seller overrides (Flow menu, Windows)"

-- Pure: one line of it.
function B.ChoiceLine(r)
    local count = (r.count or 1) > 0 and ((r.count or 1) .. " x ") or ""
    if r.kept then return string.format("   |cff999999Kept:|r %s%s  |cff999999(%s)|r", count, tostring(r.name), tostring(r.reason or "your choice")) end
    return string.format("   %s%s  |cff999999(%s: %s)|r", count, tostring(r.name), B.LEAVES[r.action] or tostring(r.action), tostring(r.reason or "no reason given"))
end
-- Pure: the page. mine: B.ChoiceRows'; bags: B.SellRows' (what's there by your own choice stands under yours already).
--   -> lines, ids ({ [line] = itemID }, none for a heading), rows
function B.ChoiceLines(mine, bags)
    local lines, ids, rows = {}, {}, {}
    local function part(head, list)
        lines[#lines + 1] = string.format("|cffffd100%s|r  |cff999999(%s)|r", head, #list > 0 and #list or "nothing")
        for _, r in ipairs(list) do
            lines[#lines + 1] = B.ChoiceLine(r)
            ids[#lines], rows[#lines] = r.id, r
        end
    end
    local flows = {}
    for _, r in ipairs(bags or {}) do if not (r.mine or r.kept) then flows[#flows + 1] = r end end
    part(B.CHOICES_HEAD, mine or {})
    part(B.SELLS_HEAD, flows)
    return lines, ids, rows
end
