-------------------------------------------------------------------------------
-- Flow - Items/CrateShare.lua (26.53.122)
-- What fills a crate, when something else of yours is counting on it too.
--
-- The save of 31 December: 25 Mageweave Cloth, 16 of them bought for the First Aid plan's 25 bandages, and the crate's step
-- said "you have 25 of 40 Mageweave Cloth". With 15 more the Flow key would have filled the crate with the plan's cloth, and
-- the plan would have bought it again. A quest's crate is filled from everything in your bags (0.35.908), but what your
-- crafting plan counts on, by its own count (Crafting/PlanKeeps.lua), and what another step had you get isn't free for it.
-- The step says how many more you have and what they're for: filling the crate with them by hand is your choice.
-------------------------------------------------------------------------------

local _, ns = ...
local SH = {}
ns.crateShare = SH

SH.steps = {}   -- { [itemID] = { n, why } }: what the route's other steps keep, noted at each plan (CrateSteps.lua CS.Apply)

-- Pure: what a list's steps keep, but for the crates' own. -> { [itemID] = { n, why } }, the largest count of each
function SH.Kept(list)
    local out = {}
    for _, g in ipairs(list or {}) do
        local k = type(g) == "table" and not g.crate and g.keeps
        if type(k) == "table" and type(k.id) == "number" and tonumber(k.count) and (not out[k.id] or k.count > out[k.id].n) then
            out[k.id] = { n = math.floor(k.count), why = k.reason }
        end
    end
    return out
end

-- Pure: how many something else counts on, and what. plans: { { prof, n } }; step: SH.Kept's entry (what a step bought for a
-- plan is part of that plan's count, so the larger of the two stands). -> n, what ("First Aid"), nil what when 0
function SH.Sum(plans, step)
    local n, names = 0, {}
    for _, p in ipairs(plans or {}) do
        if (p.n or 0) > 0 then n = n + p.n; names[#names + 1] = p.prof end
    end
    if step and step.n > n then return step.n, #names > 0 and table.concat(names, " and ") or "another step of your route" end
    if n == 0 then return 0, nil end
    return n, table.concat(names, " and ")
end

-- Pure: what's free of what you hold. What's kept is held in the bank first (KeepAmount.lua). -> bags, bank
function SH.Free(bags, bank, held)
    held = held or 0
    return math.max(0, bags - math.max(0, held - bank)), math.max(0, bank - held)
end

-- Pure: the words after a count of the free ones. all: bags and bank together; free: of those. nil: nothing held back
function SH.Words(all, free, what)
    if not what or all <= free then return nil end
    return string.format("%d more %s for %s", all - free, all - free == 1 and "is" or "are", what)
end

-- What your crafting plans and the route's other steps count on, of an item. -> n, what
function SH.Held(id)
    local plans = {}
    for prof, g in ns:Each("profGuide") do
        if g.kind == "craft" and ns.craftAim.Get(prof) ~= ns.craftAim.NOT.key and not ns.professions.ForGold(prof) then
            local n = ns.planKeeps.Plan(prof)[id]
            if n and n > 0 then plans[#plans + 1] = { prof = prof, n = n } end
        end
    end
    table.sort(plans, function(a, b) return a.prof < b.prof end)
    return SH.Sum(plans, SH.steps[id])
end

-- An item's number by its name, when the game doesn't give it (it only knows names it has loaded): Flow's own list of
-- materials. "no price is known for anything that fills it" was said of a crate Liferoot fills, with its price read that day.
local byName
function SH.IdOf(name)
    if not byName then
        byName = {}
        for id, s in ns:Each("itemSource") do
            if type(id) == "number" and type(s) == "table" and type(s.name) == "string" then byName[s.name] = id end
        end
    end
    return byName[name]
end

-- A material for a quest's crate, by name. -> free in your bags, free in your bank, itemID, and with some held back the words
function SH.Stock(name)
    local bags, bank, id = ns.crateSteps.Stock(name)
    if not id then return bags, bank, id end
    local held, what = SH.Held(id)
    local fb, fk = SH.Free(bags, bank, held)
    return fb, fk, id, SH.Words(bags + bank, fb + fk, what), held
end
