-------------------------------------------------------------------------------
-- Flow - Quests/DropLog.lua
-- What each kind of mob has dropped for you, counted (0.35.646).
--
-- "I have been out here and killed a tremendous amount of these things, and
-- none of them are dropping it ... the only thing that says I can get it from
-- is Saltspittle Warriors. Is that right?" Flow takes where a quest's things
-- drop from Questie, and couldn't say whether that held: it never counted.
-- Now every corpse you loot is counted by its name, with the quest items that
-- came off it:
--   ns.db.dropLog[mob name] = { n = corpses looted, items = { [itemID] = how many } }
-- A step to get something says what your own looting found ("You've looted
-- 87 Saltspittle Warriors: none dropped Page 6 (they dropped 9 other quest
-- items)"), and after many with none, that Questie may have it wrong. The
-- diagnostics list the mobs and what came off them, so a report is facts.
-------------------------------------------------------------------------------

local _, ns = ...
local DL = {}
ns.dropLog = DL

DL.MAX_MOBS = 400     -- mobs kept (the fewest looted go first)
DL.DOUBT = 40         -- looted this many of its droppers with none: say Questie may be wrong

local function log() ns.db.dropLog = ns.db.dropLog or {}; return ns.db.dropLog end

-- Pure: notes one looted corpse. store: the log; mob: its name; items: { [itemID] = count }.
function DL.Note(store, mob, items)
    if type(mob) ~= "string" or mob == "" then return nil end
    local e = store[mob]
    if not e then e = { n = 0, items = {} }; store[mob] = e end
    e.n = e.n + 1
    for id, c in pairs(items or {}) do e.items[id] = (e.items[id] or 0) + c end
    return e
end

-- Pure: keeps the store small: the mobs looted least go first.
function DL.Trim(store, max)
    local names = {}
    for name in pairs(store) do names[#names + 1] = name end
    if #names <= max then return 0 end
    table.sort(names, function(a, b) return (store[a].n or 0) < (store[b].n or 0) end)
    local gone = 0
    for i = 1, #names - max do store[names[i]] = nil; gone = gone + 1 end
    return gone
end

-- Pure: what your looting says of an item from its droppers. -> { looted, got, others } or nil (none looted)
function DL.Tally(store, itemID, droppers)
    local looted, got, others, names = 0, 0, 0, {}
    for _, mob in ipairs(droppers or {}) do
        local e = store[mob]
        if e and not names[mob] then
            names[mob] = true
            looted = looted + (e.n or 0)
            for id, c in pairs(e.items or {}) do
                if id == itemID then got = got + c else others = others + c end
            end
        end
    end
    if looted == 0 then return nil end
    return { looted = looted, got = got, others = others }
end

-- Pure: the words. t: DL.Tally's; who: the droppers' words; name: the item's.
function DL.Words(t, who, name, doubt)
    if not t then return nil end
    if t.got > 0 then
        return string.format("Your looting: %d of %d %s dropped %s (about 1 in %d).", t.got, t.looted, who, name, math.max(1, math.floor(t.looted / t.got + 0.5)))
    end
    local line = string.format("Your looting: %d %s, none dropped %s%s.", t.looted, who, name,
        t.others > 0 and string.format(" (they dropped %d other quest item%s)", t.others, t.others == 1 and "" or "s") or "")
    if t.looted >= (doubt or DL.DOUBT) then
        line = line .. " Questie may have where it drops wrong: look at the auction house, or ask in chat."
    end
    return line
end

-- The line for a step's details, or nil. droppers: the names Questie gave.
function DL.Line(itemID, droppers)
    local t = DL.Tally(log(), itemID, droppers)
    if not t then return nil end
    local name = (ns.api and ns.api.ItemInfo and ns.api.ItemInfo(itemID)) or ("item " .. tostring(itemID))
    local who = #droppers == 1 and (droppers[1] .. "s") or "of them"
    return DL.Words(t, who, name)
end

-------------------------------------------------------------------------------
-- Looting
-------------------------------------------------------------------------------
local done = {}   -- corpses counted this session (their GUIDs)
local function questItem(id)
    if not (id and C_Item and C_Item.GetItemInfoInstant) then return false end
    local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
    return ok and classID == 12
end
DL.Counts = questItem   -- (26.52.77: a drop of anything else isn't in the log, so "none had it" can't be said of it)
function DL.OnLoot()
    if not (UnitExists("target") and UnitIsDead("target")) then return end
    local mob = ns.api.Safe(UnitName("target"))
    local guid = ns.api.Safe(UnitGUID("target"))
    if type(mob) ~= "string" or type(guid) ~= "string" or done[guid] then return end
    if UnitIsPlayer("target") then return end
    -- (The loot window is this corpse's: the game says where its first slot came from.)
    if GetLootSourceInfo then
        local okS, src = pcall(GetLootSourceInfo, 1)
        src = okS and ns.api.Safe(src) or nil
        if type(src) == "string" and src ~= guid then return end
    end
    done[guid] = true
    local items = {}
    for slot = 1, (ns.api.Safe(GetNumLootItems()) or 0) do
        local link = GetLootSlotLink and ns.api.Safe(GetLootSlotLink(slot))
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        if id and questItem(id) then
            local _, _, count = GetLootSlotInfo(slot)
            items[id] = (items[id] or 0) + (tonumber(ns.api.Safe(count)) or 1)
        end
    end
    DL.Note(log(), mob, items)
    if math.random(20) == 1 then DL.Trim(log(), DL.MAX_MOBS) end
end
ns:On("LOOT_OPENED", function() pcall(DL.OnLoot) end)
ns:OnLoad(function(saved) saved.dropLog = saved.dropLog or {} end)

function DL.Lines()
    local store = log()
    local names = {}
    for name in pairs(store) do names[#names + 1] = name end
    table.sort(names, function(a, b) return (store[a].n or 0) > (store[b].n or 0) end)
    local out = { string.format("Flow: what mobs dropped for you (quest items): %d kind(s) of mob looted", #names) }
    for i = 1, math.min(12, #names) do
        local e = store[names[i]]
        local parts = {}
        for id, c in pairs(e.items or {}) do
            local name = (ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id)) or tostring(id)
            parts[#parts + 1] = string.format("%s x%d", name, c)
        end
        table.sort(parts)
        out[#out + 1] = string.format("  %s: looted %d; %s", names[i], e.n or 0, #parts > 0 and table.concat(parts, ", ") or "no quest items")
    end
    return out
end
