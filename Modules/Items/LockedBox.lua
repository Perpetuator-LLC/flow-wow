-------------------------------------------------------------------------------
-- Flow - Items/LockedBox.lua
-- A locked box isn't something to open (26.52.79).
--
-- "The game was also telling me to ... hotkey push to open [the iron lockbox],
-- but it won't open because it's locked." Flow took the slot's own isLocked for
-- a lock on the box. That flag means the slot is busy (its item is being moved);
-- a lockbox says it holds loot like a clam does. The lock is in its words: the
-- game writes "Locked" (LOCKED, in your language) and under it what opens it
-- ("Requires Pick Lock (70)"). Read from the bag slot itself, so a box a rogue
-- has opened for you is one to open from then on, though its item number and its
-- link stay the same.
--
--   * BagRoom.lua asks LB.Read: the Flow key and "Open ..." leave a locked one out.
--   * What it needs is said once, low in Flow Improvements, and as Flow Seller's
--     and Flow Banker's reason: your own Pick Lock or key when you have it, else
--     who opens it and what it fetches as it is. With an auction price that
--     clearly beats the vendor's and nothing of yours to open it, it goes there.
--   * (26.52.118) A key of yours counts only when you may use it: a Golden Skeleton
--     Key asks for Blacksmithing too, and its own tooltip says how much. One you
--     can't use is named with what it lacks, after who does open the box.
--   * A press that did nothing (LB.Pressed): the thing isn't offered again until
--     your bags change, whatever the reason was.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local LB = {}
ns.lockedBox = LB

LB.WAIT = 2       -- seconds after a press for something to happen

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: what a tooltip says of a lock: nil (none), else { text = its next line ("Requires Pick Lock (70)"),
-- what = "Pick Lock", skill = 70 }. lines: { { left } }; word: the game's "Locked"
function LB.Lock(lines, word)
    word = word or "Locked"
    for i, l in ipairs(lines or {}) do
        local text = type(l.left) == "string" and l.left:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "") or ""
        if text == word then
            local nxt = lines[i + 1] and lines[i + 1].left
            nxt = type(nxt) == "string" and nxt:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or nil
            local skill = nxt and tonumber(nxt:match("%((%d+)%)"))
            local what = nxt and (nxt:match("^Requires (.-)%s*%(%d+%)%s*$") or nxt:match("^Requires (.-)%s*$")) or nil
            -- (A line about something else, its level or its price, isn't about the lock.)
            if not (skill or what) then nxt = nil end
            return { text = nxt, what = what, skill = skill }
        end
    end
    return nil
end

-- Pure: what of yours opens it: "pick" (your Pick Lock), "low" (it's too low yet), "key" (a key you carry), nil.
-- Third answer: a key you carry that would open it and that you can't use (nil: none, or no need of it).
--   o: { picks = you know Pick Lock, skill = your lockpicking or nil,
--        keys = { { name, opens = up to, or nil, short = A.SkillShort's: what you lack to use it, or nil } } }
function LB.Opener(lock, o)
    local need = lock.skill
    if o.picks and not (need and o.skill and o.skill < need) then return "pick" end
    local cant
    for _, k in ipairs(o.keys or {}) do
        if k.name == lock.what or (need and k.opens and k.opens >= need) then
            if not k.short then return "key", k.name end
            cant = cant or k
        end
    end
    if o.picks then return "low", o.skill, cant end
    return nil, nil, cant
end

-- Pure: why a key you carry doesn't do it: "your Golden Skeleton Key needs Blacksmithing 125 (yours is 9)".
function LB.CantUse(k)
    local s = k.short
    local need = s.need > 1 and string.format("%s %d", s.name, s.need) or s.name
    local have = s.unsure and "Flow can't read yours" or s.have > 0 and "yours is " .. s.have or "you don't have it"
    return string.format("your %s needs %s (%s)", k.name, need, have)
end
-- Pure: the words after "locked": what opens it, for you. cant: LB.Opener's third answer
function LB.Words(lock, how, what, cant)
    if cant then return LB.Words(lock, how, what) .. "; " .. LB.CantUse(cant) end
    if how == "pick" then return "your Pick Lock opens it" end
    if how == "key" then return "your " .. tostring(what) .. " opens it" end
    if how == "low" then return string.format("your lockpicking is %d, it needs %d", what or 0, lock.skill or 0) end
    -- (A lock with a skill to it is a rogue's; one that names a thing asks for that thing.)
    if lock.skill then return string.format("a rogue with lockpicking %d opens it", lock.skill) end
    if lock.what then return "it takes " .. lock.what end
    return "a rogue may open it"
end
-- Pure: what it fetches as it is ("a vendor gives 87c"), or nil. ah, vendor: copper or nil
function LB.Worth(ah, vendor, money)
    if ah and ah > 0 and ah > (vendor or 0) then return "about " .. money(ah) .. " at the auction house as it is" end
    if vendor and vendor > 0 then return "a vendor gives " .. money(vendor) .. " as it is" end
    return nil
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
-- The very item in the slot, else the item in general (the bank, an old client).
function LB.Lines(bag, slot, link)
    if bag and slot and C_TooltipInfo and C_TooltipInfo.GetBagItem then
        local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
        local lines = {}
        for _, l in ipairs(ok and type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
            lines[#lines + 1] = { left = A.Safe(l.leftText) or "" }
        end
        if #lines > 0 then return lines end
    end
    local G = ns.gear
    local ok, lines = pcall(function() return G and G.TooltipLines and link and G:TooltipLines(link) end)
    return ok and lines or nil
end
function LB.Read(bag, slot, link) return LB.Lock(LB.Lines(bag, slot, link), LOCKED) end

-- The keys you carry that open locks by their skill, each with what its own words say: "up to 125", and what it asks
-- of you ("Requires Blacksmithing (125)").
local function keys()
    local out = {}
    local D, G = ns.disposition, ns.gear
    if not (D and D.EachBagItem) then return out end
    D:EachBagItem(function(_, _, link)
        local name = link:match("%[(.-)%]")
        if name and (name:find("Skeleton Key", 1, true) or name:find(" Key$")) then
            local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines(link) end)
            local opens
            for _, l in ipairs(ok and type(lines) == "table" and lines or {}) do
                local text = type(l.left) == "string" and l.left or ""
                if text:find("^Use:") then opens = tonumber(text:match("(%d+)%D*$")) or opens end
            end
            local short = A.SkillShort(A.SkillNeeds(ok and type(lines) == "table" and lines or nil), A.Skill)
            out[#out + 1] = { name = name, opens = opens, short = short }
        end
    end)
    return out
end
function LB.Yours()
    return { picks = ns.rotation and ns.rotation:Knows("Pick Lock") or false,
             skill = A.Skill and (A.Skill("Lockpicking") or A.Skill("Pick Lock")) or nil, keys = keys() }
end

-- A locked box's words for you, and whether you can open it.
function LB.Say(lock)
    local how, what, cant = LB.Opener(lock, LB.Yours())
    return LB.Words(lock, how, what, cant), how == "pick" or how == "key"
end

-------------------------------------------------------------------------------
-- What Flow Seller and Flow Banker say of one
-------------------------------------------------------------------------------
-- Pure: the verdict. sale: D.SaleOf's for it, or nil (bound).
function LB.Verdict(words, mine, sale, worth)
    if not mine and sale and sale.action == "ah" and sale.price and sale.price.worth then return sale end
    return { action = "keep", reason = "locked: " .. words .. (not mine and worth and ("; " .. worth) or ""), mine = mine or nil }
end
ns:Register("disposition", "lockedBox", { order = 1.9, check = function(i)
    if i.gear or i.classID ~= 15 then return nil end   -- (Miscellaneous: only those are asked)
    local lock = LB.Read(i.bag, i.slot, i.link)
    if not lock then return nil end
    local words, mine = LB.Say(lock)
    local D = ns.disposition
    local okS, sale = pcall(function() return not i.bound and D.SaleOf(i, "locked: " .. words) or nil end)
    sale = okS and sale or nil
    local ah = sale and sale.price and sale.price.ah or nil
    return LB.Verdict(words, mine, sale, LB.Worth(tonumber(ah), i.sellPrice, ns.auction and ns.auction.Money or ns.Money))
end })

-------------------------------------------------------------------------------
-- A press that did nothing
-------------------------------------------------------------------------------
LB.dud = {}            -- [itemID] = true: a press on it did nothing, until your bags change
local moves, waiting = 0, nil
-- Pure: did nothing happen? before, now: { moves, count }; casting: it's still being opened
function LB.Nothing(before, now, casting)
    return not casting and before.moves == now.moves and before.count == now.count
end
function LB.Pressed(id, name)
    if waiting and waiting.id == id then return end   -- (one press clicks twice, key down and up)
    local mine = { id = id, moves = moves, count = A.Count(id) }
    waiting = mine
    local function look()
        if waiting ~= mine then return end
        local casting = UnitCastingInfo and UnitCastingInfo("player") ~= nil
        if casting then C_Timer.After(LB.WAIT, look) return end
        waiting = nil
        if LB.Nothing(mine, { moves = moves, count = A.Count(id) }, casting) then
            LB.dud[id] = true
            if ns.bagRoom and ns.bagRoom.Forget then ns.bagRoom.Forget() end
            ns:Log("action", string.format("Open %s: nothing happened in %d s: not offered again until your bags change", tostring(name), LB.WAIT))
        end
    end
    C_Timer.After(LB.WAIT, look)
end
local function moved() moves = moves + 1; if next(LB.dud) then wipe(LB.dud) end end
ns:On("BAG_UPDATE_DELAYED", moved)
ns:On("LOOT_OPENED", moved)
