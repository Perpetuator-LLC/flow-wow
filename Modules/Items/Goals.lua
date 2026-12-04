-- Item goals: "keep this many of this thing for later", and Flow holds
-- that many back from selling and from the bank's sell rows, whatever its
-- rules (or your own sell choice) say about the rest.
--
--   /flow goal add <item link or ID> <count>   keep that many for later
--   /flow goal remove <item link or ID>        stop keeping it
--   /flow goal list                            your goals (the bare word too)
--   /flow goal clean                           drop saved goals Flow can't read
--
-- Ported from Z-Flow (the ZFlow fork of Flow): there the same list is the
-- player's settings.goals, its claims are resolved by a claims engine
-- (ZFlow/Items/Resources.lua + Reservations.lua), and the disposition rule
-- "held" keeps the granted count. Flow has no claims engine, so the port
-- keeps the shape Flow already uses for a counted keep (Items/KeepAmount.lua,
-- 0.35.457): a disposition rule ("goalHeld", order 1.2; Z-Flow's "held" is at
-- 4) that speaks for the slots the goal covers, in bag order, and says
-- nothing about the rest, so the rules after it decide what's over the goal
-- exactly as they decide anything else. The bank is covered the same way,
-- through the by-ID verdicts (D:DecideId) the Banker already asks for.
--
-- What a goal holds is counted from your bank first; the bags hold the
-- rest (as every kept amount in Flow: KeepAmount's KeptInBags). A stack that
-- crosses the goal's count stays whole, as with KeepAmount's surplus slots:
-- a stack is never split by a verdict.
--
-- Deliberately not ported (see PR-DESCRIPTION.md): Z-Flow's recipe goals
-- ("make 5 of X" holds the materials for the ones you don't have yet) rest
-- on its ItemPlan/RecipeBook pair, which Flow has no equivalent of in this
-- shape; and its "reservations unknown, so no sell advice at all" state has
-- no counterpart here, where every verdict is read live, slot by slot.
--
-- Saved per character, like your sell choices: ns.db.goals, a list of
-- { id = itemID, count = n }. No settings row, as in Z-Flow: the list is
-- the player's own words, set with the word above, not a Flow option.

local _, ns = ...
local G = {}
ns.itemGoals = G

G.MAX_COUNT = 100000   -- the most a goal keeps (Z-Flow Items/Goals.lua, G-6)

local function isCount(n)
    return type(n) == "number" and n == n and n >= 1 and n < math.huge and n == math.floor(n)
end

-- Pure: how many of `id` a goal list wants, or nil when no goal names it.
-- A list entry that can't be read (no item, no whole count) wants nothing;
-- two entries for one item add up (Z-Flow's Set keeps one entry per item,
-- but a list written by hand is read as it stands).
function G.WantOf(list, id)
    if type(list) ~= "table" or type(id) ~= "number" then return nil end
    local total = nil
    for i = 1, #list do
        local g = list[i]
        if type(g) == "table" and g.id == id and isCount(g.count) then
            total = (total or 0) + g.count
        end
    end
    return total
end

-- Pure: a goal list as Flow keeps it: one entry per item (counts added),
-- entries that can't be read dropped, by item ID. -> list, how many dropped.
function G.Clean(list)
    local out, byId, dropped = {}, {}, 0
    if type(list) ~= "table" then return out, 0 end
    for i = 1, #list do
        local g = list[i]
        if type(g) == "table" and type(g.id) == "number" and isCount(g.count) then
            local held = byId[g.id]
            if held then
                held.count = held.count + g.count
            else
                held = { id = g.id, count = g.count }
                byId[g.id] = held
                out[#out + 1] = held
            end
        else
            dropped = dropped + 1
        end
    end
    -- (What a list holds past a hole, or under a name, can't be read either.)
    local n = #list
    for k in pairs(list) do
        if not (type(k) == "number" and k >= 1 and k <= n and k == math.floor(k)) then dropped = dropped + 1 end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out, dropped
end

-------------------------------------------------------------------------------
-- Saved data
-------------------------------------------------------------------------------

ns:OnLoad(function(saved)
    saved.goals = saved.goals or {}
end)
ns:PerCharacter("goals")

-- Your goals, cleaned: one entry per item, by item ID.
function G.List()
    local list = ns.db and ns.db.goals
    local out = G.Clean(list)
    return out
end

local function save(list)
    ns.db.goals = list
    local D = ns.disposition
    if D and D.Invalidate then D:Invalidate() end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end

-- Set a goal: keep `count` of `id`. True when the list changed.
function G.Set(id, count)
    if type(id) ~= "number" or not isCount(count) or count > G.MAX_COUNT then return false end
    local list = G.List()
    for i = 1, #list do
        if list[i].id == id then
            if list[i].count == count then return false end
            list[i].count = count
            save(list)
            return true
        end
    end
    list[#list + 1] = { id = id, count = count }
    table.sort(list, function(a, b) return a.id < b.id end)
    save(list)
    return true
end

-- Drop a goal. True when there was one.
function G.Remove(id)
    if type(id) ~= "number" then return false end
    local list, out, found = G.List(), {}, false
    for i = 1, #list do
        if list[i].id == id then found = true else out[#out + 1] = list[i] end
    end
    if not found then return false end
    save(out)
    return true
end

-- How many of `id` your goals want, or nil when none names it.
function G.Want(id)
    return G.WantOf(ns.db and ns.db.goals, id)
end

-------------------------------------------------------------------------------
-- What the goals hold
-------------------------------------------------------------------------------

-- How many of `id` are in your bags, or nil when Flow can't say.
function G.Bags(id)
    local A = ns.api
    if not (A and A.Count) then return nil end
    local ok, n = pcall(A.Count, id)
    if ok and type(n) == "number" then return n end
    return nil
end

-- How many of `id` your bank holds, as Flow last saw it; nil when not known.
function G.Bank(id)
    local SP = ns.skillPlan
    if not (SP and SP.BankCount) then return nil end
    local ok, n = pcall(SP.BankCount, id)
    if ok and type(n) == "number" then return n end
    return nil
end

-- Pure: how many a goal holds in your bags. The bank holds a goal's copies
-- first, as with every kept amount in Flow (KeepAmount's KeptInBags): the
-- bags hold only what the bank doesn't cover. (Counting the bags first made
-- Flow Banker bank the held bag copies and then offer the banked ones out.)
function G.HeldOf(want, bags, bank)
    return math.min(bags or 0, math.max(0, (want or 0) - (bank or 0)))
end

-- How many of `id` the goals hold in your bags. nil when there is no goal
-- for it, or the bags can't be counted.
function G.HeldInBags(id)
    local want = G.Want(id)
    if not want then return nil end
    local bags = G.Bags(id)
    if bags == nil then return nil end
    return G.HeldOf(want, bags, G.Bank(id))
end

local CC = C_Container
local function stackOf(bag, slot)
    if CC and CC.GetContainerItemInfo then
        local info = CC.GetContainerItemInfo(bag, slot)
        return info and tonumber(ns.api.Safe(info.stackCount)) or 1
    end
    return 1
end

-- Is this bag slot one of the held ones? Slots are counted in bag order
-- (D:EachBagItem's order): the held count covers the first slots, and the
-- slot that crosses it stays whole. nil when it can't be told (no goal, or
-- the bags can't be counted).
function G.SlotHeld(id, bag, slot)
    local held = G.HeldInBags(id)
    if held == nil then return nil end
    if held <= 0 then return false end
    local D = ns.disposition
    if not (D and D.EachBagItem) then return nil end
    local seen, found = 0, nil
    D:EachBagItem(function(b, s, link)
        if found ~= nil then return end
        if tonumber(link:match("item:(%d+)")) == id then
            if b == bag and s == slot then
                found = seen < held
            else
                seen = seen + stackOf(b, s)
            end
        end
    end)
    return found
end

-- The disposition rule. Order 1.2: after your choice (which it still
-- guards, see yourChoice) and before a quest's leftovers are sold.
local function goalVerdict(i)
    if not i.id then return nil end
    local want = G.Want(i.id)
    if not want then return nil end
    local reason = string.format("kept for your goal (you want %d)", want)
    if i.away then
        -- In your bank, decided by ID (D:DecideId): kept while the bags
        -- alone don't cover the goal. The bags not countable: kept, as
        -- Z-Flow keeps what it can't count.
        -- (The bank holds a goal's copies first: kept while the bank has no
        -- more than the goal. Over it, the other rules judge the stack, and
        -- Flow Banker takes out only what's over the goal.)
        local bank = G.Bank(i.id)
        if bank == nil or bank <= want then return { action = "keep", reason = reason, keepCount = want } end
        return nil
    end
    -- Kept unless the slot is known to be over the goal: when the bags can't be counted (SlotHeld nil),
    -- the stack is kept, the same as the bank above, rather than offered for sale.
    if G.SlotHeld(i.id, i.bag, i.slot) ~= false then return { action = "keep", reason = reason } end
    return nil
end
-- Order 1.2: before a quest's leftovers (1.5) are sold or flagged, so a goal
-- holds those too. (Every rule from 1 to 3 keeps anyway.)
ns:Register("disposition", "goalHeld", { order = 1.2, check = goalVerdict })
-- (For the tests, and any other caller that wants the verdict directly.)
G.Verdict = goalVerdict

-------------------------------------------------------------------------------
-- The word
-------------------------------------------------------------------------------

local function itemName(id)
    local get = ns.api and ns.api.ItemInfo
    if not get then return nil end
    local ok, name = pcall(get, id)
    if ok and type(name) == "string" and name ~= "" then return name end
    return nil
end

local function nameOf(id)
    return itemName(id) or ("item " .. tostring(id))
end

-- An item named in a word: a link, or a bare ID. -> itemID or nil.
function G.ParseItem(text)
    if type(text) ~= "string" then return nil end
    local id = tonumber(text:match("item:(%d+)"))
    if id then return id end
    return tonumber(text:match("^%s*(%d+)%s*$"))
end

local USAGE = "Say /flow goal add <item link> <count>, /flow goal remove <item link>, /flow goal list, or /flow goal clean."

local function sayList()
    local list = G.List()
    if #list == 0 then
        ns:Print("You have no item goals. " .. USAGE)
        return
    end
    ns:Print("Your item goals (Flow keeps these back from selling):")
    for _, g in ipairs(list) do
        local bags = G.Bags(g.id)
        local held = bags and math.min(g.count, bags) or nil
        print(string.format("  %s: keep %d%s", nameOf(g.id), g.count,
            held and string.format(" (%d in your bags now)", held) or ""))
    end
end

ns.commands.goal = function(arg)
    local text = tostring(arg or "")
    local word, rest = text:match("^%s*(%S+)%s*(.-)%s*$")
    word = word and word:lower() or ""
    if word == "" or word == "list" then
        sayList()
        return
    end
    if word == "clean" then
        local raw = ns.db and ns.db.goals
        local list, dropped = G.Clean(raw)
        if dropped == 0 and type(raw) == "table" and #list == #raw then
            ns:Print("Every saved goal can be read, so nothing was removed.")
            return
        end
        save(list)
        ns:Print(string.format("Removed %d saved goal(s) Flow couldn't read; %d kept.", dropped, #list))
        return
    end
    if word == "add" then
        -- The count is the last number; what's before it names the item
        -- (a link, or a bare ID: "add 2589 20").
        local countText = rest:match("(%d+)%s*$")
        local count = tonumber(countText)
        local idText = countText and rest:sub(1, #rest - #countText) or rest
        local id = G.ParseItem(idText) or tonumber(rest:match("item:(%d+)"))
        if not id or not count or not isCount(count) or count > G.MAX_COUNT then
            ns:Print("That goal can't be read. " .. USAGE)
            return
        end
        G.Set(id, count)
        ns:Print(string.format("Goal set: keep %d x %s. Flow won't sell them, or offer them from your bank.", count, nameOf(id)))
        return
    end
    if word == "remove" then
        local id = G.ParseItem(rest) or tonumber(rest:match("item:(%d+)")) or tonumber(rest:match("(%d+)"))
        if not id then
            ns:Print("That item can't be read. " .. USAGE)
            return
        end
        if G.Remove(id) then
            ns:Print("Goal removed: " .. nameOf(id) .. " is no longer kept back.")
        else
            ns:Print("You have no goal for " .. nameOf(id) .. ".")
        end
        return
    end
    ns:Print(USAGE)
end

ns:Register("help", "goal", { order = 44.5, title = "Item goals", lines = {
    "/flow goal add <item link> <count>: keep that many of the item for later. Flow won't sell them,",
    "and won't offer them from your bank, whatever its rules say about the rest.",
    "/flow goal remove <item link>: stop keeping it. /flow goal: your goals.",
} })
