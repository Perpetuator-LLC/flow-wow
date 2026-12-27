-- Skill books and other "+N skill" items: when to use them.
--
-- The first points of a skill are trivial; the last points before a cap are
-- the slow, expensive ones. So a "+2 Mining (up to 15)" book is worth most
-- when used at 13, and is partly wasted at 14 and mostly wasted at 1. Flow
-- spots these items in your bags, tells you to hold them, and tells you the
-- moment to use them (advisor + item tooltip).
--
-- Recognised text (English client), e.g.:
--   "Use: Increases your Mining skill by 2, up to a maximum of 15."
--   "+2 Mining (up to 15)"
--
-- (26.52.89) Only what's used up. Apothecary Gloves ("Equip: Increased Herbalism +2.") were read as a book:
-- "Hold them until Herbalism is 223", and at 225 it would have said to sell them. Something you wear lifts the
-- skill while it's on, so it's never one, whatever its tooltip says: gloves, fishing poles, tools, enchants.
-- What it's for is said by the bag's own reason (BagPurpose.lua).

local _, ns = ...
local SB = {}
ns.skillBooks = SB

-- Skill names Flow knows to look for. Add more here (or from a class file).
local SKILLS = {
    "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy",
    "Leatherworking", "Tailoring", "Enchanting", "Jewelcrafting", "Inscription",
    "First Aid", "Cooking", "Fishing", "Lockpicking",
}

-- rank, max for a skill (nil if not learned). Shared lookup that works on
-- both newer and classic clients.
local function skill(name) return ns.api.Skill(name) end

-- Pure: is it something you wear? loc: the game's word for its slot ("INVTYPE_HAND"; "" or a NON_EQUIP one: none).
function SB.IsWorn(loc)
    return type(loc) == "string" and loc:find("^INVTYPE_") ~= nil and not loc:find("NON_EQUIP", 1, true)
end

-- Pure: the points a line of a book's tooltip gives a skill, and the most it takes it to, or nil.
-- A book says "Use:" or how far it goes ("up to 15"); a bare "+2 Mining" is an enchant's or a gem's. A lure or a
-- drink ("for 10 min") wears off, and a recipe or an enchant's scroll gives it to gear.
local function points(text, s)
    local amount = tonumber(text:match(s .. " skill by (%d+)"))
        or tonumber(text:match("%+(%d+)%s+" .. s))
        or tonumber(text:match(s .. "%s+%+(%d+)"))
    if not amount then return nil end
    local cap = tonumber(text:match("maximum of (%d+)")) or tonumber(text:match("up to (%d+)"))
    if not (cap or text:find("^Use:")) then return nil end
    if text:find("%d+ sec") or text:find("%d+ min") or text:find("%d+ hour") then return nil end
    if text:find("Teaches", 1, true) or text:lower():find("enchant ", 1, true) then return nil end
    return amount, cap
end

-- Pure: the skill book a tooltip describes, or nil. lines: { { left } }; worn: you put it on (SB.IsWorn).
--   -> { skill, amount, cap = the most it takes the skill to, nil when it doesn't say }
function SB.Book(lines, worn)
    if worn then return nil end
    for _, l in ipairs(lines or {}) do
        if (l.left or ""):find("^Equip:") then return nil end
    end
    for _, l in ipairs(lines or {}) do
        local text = l.left or ""
        for _, s in ipairs(SKILLS) do
            if text:find(s, 1, true) then
                local amount, cap = points(text, s)
                if amount then return { skill = s, amount = amount, cap = cap } end
            end
        end
    end
    return nil
end

-- The game's word for an item's slot (it knows without asking the server). The tests stand in for it.
function SB.SlotOf(id)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return nil end
    local ok, _, _, _, loc = pcall(get, id)
    return ok and loc or nil
end

-- The skill book an item is, or nil. Kept only from a whole tooltip (Gear/TipLines.lua).
local cache = {}
ns:Register("tipReadAgain", "skillBoosters", function(id) if id then cache[id] = nil end end)
local function booster(link)
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id then return nil end
    if cache[id] ~= nil then return cache[id] or nil end
    local lines, whole = ns.gear:TooltipLines(link)
    local found = SB.Book(lines, SB.IsWorn(SB.SlotOf(id)))
    if whole then cache[id] = found or false end
    return found
end

-- What to do with it right now: "use", "hold", "late" or "learn", plus the
-- best skill to use it at.
local function verdict(b)
    local rank, max = skill(b.skill)
    if not rank then return "learn", nil, nil end
    local cap = b.cap or max
    local best = math.max(0, cap - b.amount)
    if rank >= cap then return "wasted", best, rank end
    if rank == best then return "use", best, rank end
    if rank > best then return "late", best, rank end
    return "hold", best, rank
end

local function advice(link, b)
    local v, best, rank = verdict(b)
    local cap = b.cap and (" (up to " .. b.cap .. ")") or ""
    if v == "learn" then
        return 30, string.format("Hold %s: learn %s first", link, b.skill)
    elseif v == "use" then
        return 65, string.format("Use %s now: %s is %d, the best moment for +%d%s", link, b.skill, rank, b.amount, cap)
    elseif v == "late" then
        return 60, string.format("Use %s now: %s is %d; waiting longer wastes more of it", link, b.skill, rank)
    elseif v == "wasted" then
        return 25, string.format("%s does nothing now (%s %d is at its cap): sell it", link, b.skill, rank)
    end
    return 15, string.format("Hold %s until %s is %d (now %d): the last points are the slow ones", link, b.skill, best, rank)
end

function SB.BagLinks()
    local out = {}
    local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local linkOf = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
    if not numSlots then return out end
    for bag = 0, 4 do
        for slot = 1, numSlots(bag) or 0 do
            local link = linkOf(bag, slot)
            if link then out[#out + 1] = link end
        end
    end
    return out
end

ns:Register("advisor", "skillBoosters", {
    check = function()
        local out = {}
        for _, link in ipairs(SB.BagLinks()) do
            local b = booster(link)
            if b then
                local importance, text = advice(link, b)
                out[#out + 1] = { importance = importance, text = text, improves = { b.skill } }
            end
        end
        return out
    end,
})

ns:Register("itemTip", "skillBoosters", function(tooltip, link)
    local b = booster(link)
    if not b then return end
    local _, text = advice("it", b)
    tooltip:AddLine("Flow: " .. text, 1, 0.82, 0.25, true)
    tooltip:Show()
end)
