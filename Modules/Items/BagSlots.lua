-------------------------------------------------------------------------------
-- Flow - Items/BagSlots.lua
-- Bags in their slots: which equipment slot holds a bag, what's in it, and
-- moving one there (26.52.119).
--
-- Flow Top Bar's bag slots did this for the bags you wear (26.52.75). The bags
-- in the bank's bag slots are moved the same way, so the one place that touches
-- the game's bags is here: the strip (InfoBar.lua), the bank's bags
-- (BankBags.lua) and Flow Banker's part-stacks go through it, and the tests
-- stand in for these, never for a game function. Bags aren't protected:
-- nothing here taints. Only out of a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S = {}
ns.bagSlots = S

local function num(v) v = A.Safe(v); return type(v) == "number" and v or nil end
local function container(name) return (C_Container and C_Container[name]) or _G[name] end

-- The equipment slot that holds a container's bag, as the game says it; nil when it doesn't.
function S.InvSlot(bag)
    local f = container("ContainerIDToInventoryID")
    if type(f) ~= "function" then return nil end
    local ok, s = pcall(f, bag)
    return ok and num(s) or nil
end
-- The item in an equipment slot: -> id, link (nil: empty, or the game doesn't say)
function S.Held(inv)
    if not inv then return nil end
    local okI, id = pcall(GetInventoryItemID, "player", inv)
    local okL, link = pcall(GetInventoryItemLink, "player", inv)
    link = okL and A.Safe(link) or nil
    return okI and num(id) or (type(link) == "string" and tonumber(link:match("item:(%d+)"))) or nil, link
end
-- How many slots a container has (0: no bag there).
function S.Slots(bag)
    local f = container("GetContainerNumSlots")
    if type(f) ~= "function" then return 0 end
    local ok, n = pcall(f, bag)
    return ok and num(n) or 0
end
function S.LinkAt(bag, slot)
    local f = container("GetContainerItemLink")
    if type(f) ~= "function" then return nil end
    local ok, link = pcall(f, bag, slot)
    return ok and A.Safe(link) or nil
end
-- An empty slot in the bags you carry: -> bag, slot
function S.EmptySlot()
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, S.Slots(bag) do
            if not S.LinkAt(bag, slot) then return bag, slot end
        end
    end
    return nil
end

function S.CursorFull()
    local f = _G.CursorHasItem
    if type(f) ~= "function" then return false end
    local ok, v = pcall(f)
    return ok and A.Safe(v) == true
end
-- What's on the pointer goes back where it came from.
function S.Drop() if type(_G.ClearCursor) == "function" then pcall(ClearCursor) end end
-- The item on the pointer: -> id, link (nil: none, or it isn't an item)
function S.OnCursor()
    local f = _G.GetCursorInfo
    if type(f) ~= "function" then return nil end
    local ok, kind, id, link = pcall(f)
    if not ok or A.Safe(kind) ~= "item" then return nil end
    return num(id), A.Safe(link)
end
-- Where an item lies in the bags you carry: -> bag, slot
function S.Find(id)
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, S.Slots(bag) do
            local link = S.LinkAt(bag, slot)
            if id and link and tonumber(link:match("item:(%d+)")) == id then return bag, slot end
        end
    end
    return nil
end
-- After a bag was swapped: nothing stays on the pointer. fits: what's there may go into an empty slot of yours.
function S.PutAway(fits)
    if not S.CursorFull() then return end
    local bag, slot = nil, nil
    if fits and not InCombatLockdown() then bag, slot = S.EmptySlot() end
    if bag then S.Pick(bag, slot) end
    if S.CursorFull() then S.Drop() end
end
-- The thing in a bag slot onto the pointer, or what's on the pointer into that slot.
function S.Pick(bag, slot)
    local f = container("PickupContainerItem")
    return type(f) == "function" and pcall(f, bag, slot) and true or false
end
-- "put" (the bag on the pointer into equipment slot inv), "pick" (the bag in it onto the pointer).
function S.Call(kind, inv)
    if not inv then return false end   -- (never a guessed slot: it could be one of your worn items)
    local f
    if kind == "put" then f = container("PutItemInBag") elseif kind == "pick" then f = container("PickupBagFromSlot") end
    return type(f) == "function" and pcall(f, inv) and true or false
end
