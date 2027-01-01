-------------------------------------------------------------------------------
-- Flow - Gear/SetChange.lua
-- What putting a gear set on would change, piece by piece (26.52.83).
--
-- "When I hover over the different gear sets that are at the top of the bag, it would be nice if it showed the
-- pieces of gear highlighted in my bags that I'm just going to equip ... when I hover over to go equip it, it
-- doesn't show me what I was going to put on."
--
-- One list for both: the slots lit up in your bags and the lines of the tooltip. It plays the click through:
-- the set's pieces go on (each from where it is), a two-hander takes the off hand off, and a spec's set is then
-- brought up to date with what's better in your bags (KeepSets.lua, K:TopUp), counting what the set took off.
-- What's different from what you wear now is the list.
--
--   local rows = ns.setChange.For(set)     -- set: { id, name, worn }
--     { slot, state = "on",  id, link, bag, bagSlot, up, off = { id, link } }   goes on (up: a better piece than the set's)
--     { slot, state = "off", off }                                              comes off, nothing in its place
--     { slot, state = "bank" or "missing", id }                                 the set has it, you don't carry it
-- and, beside it (26.52.126), what's better for the spec and stays behind, each with why (KeepSets.lua, K.Plan).
-------------------------------------------------------------------------------

local _, ns = ...
local SX = {}
ns.setChange = SX

-- The slots in the order the character window reads, each with its word.
SX.ORDER = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
SX.SLOTS = { [1] = "Head", [2] = "Neck", [3] = "Shoulders", [4] = "Shirt", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet",
    [9] = "Wrists", [10] = "Hands", [11] = "First ring", [12] = "Second ring", [13] = "First trinket", [14] = "Second trinket",
    [15] = "Back", [16] = "Main hand", [17] = "Off hand", [18] = "Ranged", [19] = "Tabard" }
SX.TWIN = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }

-- Pure: the game's packed place of a set's piece. -> "missing", "empty", "ignored", or { slot } / { bag, slot } / { bank }
-- (The two numbers under 2 and the -1 are the game's words; the rest is one number with a bit for where and the slot in it.)
function SX.Unpack(loc)
    if type(loc) ~= "number" then return nil end
    if loc == -1 then return "missing" elseif loc == 0 then return "empty" elseif loc == 1 then return "ignored" end
    local function has(bit) return math.floor(loc / bit) % 2 == 1 end
    if has(0x400000) then return { bank = true } end
    if has(0x200000) then return { bag = math.floor(loc / 256) % 256, slot = loc % 256 } end
    if has(0x100000) then return { worn = loc % 256 } end
    return nil
end

-- Pure: the list. d:
--   set { [slot] = item ID }, ignored { [slot] = true }, empties { [slot] = true } (the set leaves that slot empty)
--   at { [slot] = { bag, slot } } (where the game would take it from, checked), on: the game says all of it is on
--   worn { [slot] = { id, link } }, bags { { id, link, bag, slot } }, bank(id) -> how many
--   two(piece) -> a two-hander?
--   ups(used { ["bag:slot"] = true }, loose { { id, link, slot } }, linkOf(slot)) -> { { id, link, bag, bagSlot, wornSlot, slot } }: what
--     goes on after it because it's better, and what's better and stays; loose: what the set takes off; linkOf: what's on by then
--   -> the list, what stays
function SX.Change(d)
    local worn, set = d.worn or {}, d.on and {} or d.set or {}
    local ignored, two = d.ignored or {}, d.two or function() return false end
    local state, placed, used, taken, lost = {}, {}, {}, {}, {}
    local function wants(s) local id = set[s]; return type(id) == "number" and id > 1 and not ignored[s] and id or nil end
    local function put(s, p) state[s] = p; placed[s] = true end
    for s, w in pairs(worn) do state[s] = { id = w.id, link = w.link, worn = s } end
    -- The set's pieces: where the game says it takes it from; worn there already; on the other hand; in a bag.
    for s = 1, 19 do
        local id, at = wants(s), d.at and d.at[s]
        if id and at then
            for _, b in ipairs(d.bags or {}) do
                if b.bag == at.bag and b.slot == at.slot and b.id == id and not used[b.bag .. ":" .. b.slot] then
                    used[b.bag .. ":" .. b.slot] = true
                    put(s, { id = id, link = b.link, bag = b.bag, bagSlot = b.slot })
                end
            end
        end
    end
    for s = 1, 19 do
        if wants(s) and not placed[s] and worn[s] and worn[s].id == wants(s) then placed[s] = true; taken[s] = true end
    end
    for s = 1, 19 do
        local id, tw = wants(s), SX.TWIN[s]
        if id and not placed[s] then
            if tw and worn[tw] and worn[tw].id == id and not taken[tw] then
                taken[tw] = true
                put(s, { id = id, link = worn[tw].link, worn = tw })
                if state[tw] and state[tw].worn == tw then state[tw] = nil end
            else
                for _, b in ipairs(d.bags or {}) do
                    if b.id == id and not used[b.bag .. ":" .. b.slot] and not placed[s] then
                        used[b.bag .. ":" .. b.slot] = true
                        put(s, { id = id, link = b.link, bag = b.bag, bagSlot = b.slot })
                    end
                end
            end
            if not placed[s] then lost[s] = { slot = s, id = id, state = d.bank and (d.bank(id) or 0) > 0 and "bank" or "missing" } end
        end
    end
    if not d.on then for s in pairs(d.empties or {}) do if not placed[s] and not ignored[s] then state[s] = nil end end end
    if state[16] and state[17] and two(state[16]) then
        if placed[17] and not placed[16] then state[16] = nil else state[17] = nil end
    end
    -- Then what's better in your bags.
    local stay
    if d.ups then
        local loose, still = {}, {}
        for _, p in pairs(state) do if p.worn then still[p.worn] = true end end
        for s = 1, 19 do if worn[s] and not still[s] then loose[#loose + 1] = { id = worn[s].id, link = worn[s].link, slot = s } end end
        local on
        on, stay = d.ups(used, loose, function(s) return state[s] and state[s].link end)
        for _, u in ipairs(on or {}) do
            local s = u.slot
            if s then
                state[s] = { id = u.id, link = u.link, bag = u.bag, bagSlot = u.bagSlot, worn = u.wornSlot, up = true, diff = u.diff }
                lost[s] = nil
                if s == 16 and two(state[16]) then state[17] = nil end
                if s == 17 and state[16] and two(state[16]) then state[16] = nil end
            end
        end
    end
    -- What's different from what you wear.
    local rows, gone, still = {}, {}, {}
    for _, p in pairs(state) do if p.worn then still[p.worn] = true end end
    for s, w in pairs(worn) do if not still[s] then gone[s] = { id = w.id, link = w.link } end end
    for s, p in pairs(state) do
        if not p.worn then
            rows[#rows + 1] = { slot = s, state = "on", id = p.id, link = p.link, bag = p.bag, bagSlot = p.bagSlot, up = p.up, diff = p.diff, off = gone[s] }
            gone[s] = nil
        end
    end
    for _, r in ipairs(rows) do
        local tw = SX.TWIN[r.slot]
        if not r.off and tw and gone[tw] then r.off = gone[tw]; gone[tw] = nil end
    end
    for s, w in pairs(gone) do rows[#rows + 1] = { slot = s, state = "off", off = w } end
    for _, r in pairs(lost) do rows[#rows + 1] = r end
    local at = {}
    for i, s in ipairs(SX.ORDER) do at[s] = i end
    table.sort(rows, function(a, b)
        if a.slot ~= b.slot then return (at[a.slot] or 99) < (at[b.slot] or 99) end
        return a.state < b.state
    end)
    return rows, stay or {}
end

-- Pure: the bag slots to light up: { ["bag:slot"] = true }, and how many.
function SX.Slots(rows)
    local out, n = {}, 0
    for _, r in ipairs(rows or {}) do
        if r.bag and r.bagSlot then out[r.bag .. ":" .. r.bagSlot] = true; n = n + 1 end
    end
    return out, n
end

-- Pure: the tooltip's lines. name(piece) -> its coloured name; icon(piece) -> its picture
function SX.Lines(rows, name, icon)
    local out = {}
    local function piece(p) return string.format("|T%s:14:14|t %s", tostring(icon(p) or 134400), tostring(name(p))) end
    for _, r in ipairs(rows or {}) do
        local slot = SX.SLOTS[r.slot] or "?"
        if r.state == "on" then
            out[#out + 1] = piece(r) .. "|cff999999" .. (r.off and (", for " .. "|r" .. name(r.off)) or (", " .. slot:lower() .. ": empty now|r"))
                .. (r.up and "  |cff1eff00better than the set's|r" or "")
        elseif r.state == "off" then
            out[#out + 1] = piece(r.off) .. "|cff999999 comes off|r"
        else
            out[#out + 1] = piece(r) .. (r.state == "bank" and "|cffff9933: in your bank|r" or "|cffff5555: not in your bags or bank|r")
        end
    end
    return out
end

-- Pure: a line for each better piece that stays behind. At most `max`, then how many more.
function SX.StayLines(stay, name, icon, max)
    local out = {}
    for i, p in ipairs(stay or {}) do
        if i > (max or 4) then out[#out + 1] = string.format("|cff999999and %d more|r", #stay - i + 1) break end
        out[#out + 1] = string.format("|T%s:14:14|t %s|cffffff66: %s|r", tostring(icon(p) or 134400), tostring(name(p)), ns.keepSets.WhyText(p))
    end
    return out
end

-------------------------------------------------------------------------------
-- Read from the game
-------------------------------------------------------------------------------
local CE = C_EquipmentSet
local function idOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) end

-- A piece's name in its colour, and its picture.
function SX.Name(p)
    local link = p and p.link
    if type(link) ~= "string" or not link:find("|h%[") then
        local ok, name, full = pcall(ns.api.ItemInfo, p and p.id)
        link = ok and full or (ok and name) or ns.itemName.Say(p and p.id)
    end
    local color, name = link:match("^(|c.-)|H"), link:match("%[(.-)%]")
    if not name then return link end
    return (color or "|cffffffff") .. name .. "|r"
end
function SX.Icon(p)
    local ok, tex = pcall(ns.api.ItemIcon, p and p.id)
    return ok and tex or nil
end

-- The slots a set leaves alone: { [slot] = true }, and whether the game can say.
function SX.Ignored(id)
    if not (CE and CE.GetIgnoredSlots and id) then return {}, false end
    local ok, list = pcall(CE.GetIgnoredSlots, id)
    if not ok or type(list) ~= "table" then return {}, false end
    local out = {}
    for slot, yes in pairs(list) do if yes then out[slot] = true end end
    return out, true
end
-- A set's pieces: { [slot] = item ID }.
function SX.Items(id)
    local out = {}
    if not (CE and CE.GetItemIDs and id) then return out end
    local ok, list = pcall(CE.GetItemIDs, id)
    for slot, item in pairs(ok and type(list) == "table" and list or {}) do
        item = tonumber(item)
        if item and item > 1 then out[slot] = item end
    end
    return out
end
function SX.Worn()
    local out = {}
    for slot = 1, 19 do
        local link = GetInventoryItemLink("player", slot)
        if link then out[slot] = { id = idOf(link), link = link } end
    end
    return out
end
function SX.Bags()
    local out = {}
    local D = ns.disposition
    if D and D.EachBagItem then
        D:EachBagItem(function(bag, slot, link) out[#out + 1] = { id = idOf(link), link = link, bag = bag, slot = slot } end)
    end
    return out
end
function SX.Two(p)
    local G = ns.gear
    local ok, item = pcall(G.Describe, G, p and p.link)
    return ok and item ~= nil and item.equipLoc == "INVTYPE_2HWEAPON"
end

-- Everything the list goes by (the tests stand in for it). pace: of a job over frames (K.Plan's).
function SX.Read(set, pace)
    local d = { set = SX.Items(set.id), worn = SX.Worn(), bags = SX.Bags(), on = set.worn, two = SX.Two, empties = {}, at = {} }
    local known
    d.ignored, known = SX.Ignored(set.id)
    d.bank = function(id) return ns.skillPlan and ns.skillPlan.BankCount and ns.skillPlan.BankCount(id) or 0 end
    if CE and CE.GetItemLocations then
        local ok, locs = pcall(CE.GetItemLocations, set.id)
        for slot, loc in pairs(ok and type(locs) == "table" and locs or {}) do
            local at = SX.Unpack(loc)
            if at == "empty" then d.empties[slot] = true
            elseif at == "ignored" then d.ignored[slot] = true
            elseif type(at) == "table" and at.bag then d.at[slot] = at end   -- (used only when that piece is there: SX.Change checks)
        end
    elseif known then
        for slot = 1, 19 do if not d.set[slot] and not d.ignored[slot] then d.empties[slot] = true end end
    end
    -- A click on a spec's set also brings it up to date (K.Clicked).
    SX.Ups(d, ns.keepSets.RoleOfSet(set.name), pace)
    return d
end
function SX.Ups(d, role, pace)
    local K = ns.keepSets
    if role then
        d.ups = function(used, loose, linkOf)
            local on, stay = K.Plan(role, { skip = function(bag, slot) return used[bag .. ":" .. slot] end, worn = loose, linkOf = linkOf, pace = pace })
            if K.FollowOn() then return on, stay end
            -- (Your setting: the set goes on as it was saved. What's better is only said.)
            for i, p in ipairs(on) do p.why = "off"; table.insert(stay, i, p) end
            return {}, stay
        end
    end
    return d
end
-- pace (26.53.182): worked out over frames (KeepSets.lua, K.AskMarks); it rests inside, which a pcall can't.
function SX.For(set, pace)
    if not (set and set.id) then return {}, {} end
    local ok, rows, stay = (pace and ns.perf.Try or pcall)(function() return SX.Change(SX.Read(set, pace)) end)
    if not ok then ns:Log("gear", "what " .. tostring(set.name) .. " changes: " .. tostring(rows)) return {}, {} end
    return rows, stay
end
