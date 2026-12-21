-------------------------------------------------------------------------------
-- Flow - Crafting/CraftBank.lua
-- A craft step whose materials lie in your bank: take them out first (26.51.28).
--
-- The route's first step was "Cook 1 Brilliant Smallfish (Well Fed: about +5% XP from kills for 15 min)",
-- at the cooking fires Flow had seen work. The one Raw Brilliant Smallfish was in the bank ("1 (0 in your
-- bags, 1 in your bank)"): the recipe counted it as held, but no step took it out, so the player would have
-- reached the fire with nothing to cook. The skill plans already had their "Get from your bank" step
-- (SkillPlan.lua, bank:<profession>); a craft from anywhere else (the XP-bonus cook, and any later one) had none.
--
-- The kind of case: a craft step that counts what's in your bank as yours. Before each plan (Nav.lua
-- N:Collect), for every craft step on the route whose own maker didn't already plan its bank visit
-- (goal.stocked: SkillPlan sets your bags and bank against its steps and makes its own bank step):
--   * its materials are set against your bags first, then your bank, shared by every such step in the
--     list (and less what another step already takes out), so nothing is counted twice;
--   * whatever must come from the bank becomes a step at a banker before it: "Bank: take out 1 Raw
--     Brilliant Smallfish (for Brilliant Smallfish)", with the numbers Flow Banker's Take out reads
--     (goal.fetch) and "Not here: use another" on its menu (ServiceSwap.lua: a step with fetch is a bank's);
--   * the craft waits for it (its deps), is the step the bank visit is for (goal.before: going to the bank
--     first keeps the craft's promise, RouteWatch.lua RW.WayTo), and says where its materials are;
--   * an optional craft's bank step is optional too, and is weighed with it (goal.helps, Planner.lua's
--     prune): both stay on the route or both go, never a bank visit for a craft that was dropped;
--   * no banker known: the bank step is locked with the reason, and so is the craft.
-- Nothing is merged: the bank and the fire (or the anvil) in one town are two steps side by side, and the
-- planner puts them one after the other because they are close.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local CB = {}
ns.craftBank = CB

CB.KEY = "bank:"          -- the bank step's key: "bank:" .. the craft's key (Tracking.lua reads "^bank:" as a bank)

-- Pure: one shared count of your bags and bank for the steps of one plan. bagsOf / bankOf(id) -> count.
-- st:Take(id, need) -> { id, need, bags, bank, short }: what of `need` comes from your bags, what from your
-- bank, what's missing (and it's no longer there for the next step). st:Claim(id, n): n of the bank's are
-- already taken out by another step.
function CB.Stock(bagsOf, bankOf)
    local st = { bags = {}, bank = {} }
    local function left(t, f, id)
        if t[id] == nil then t[id] = math.max(0, tonumber(f and f(id)) or 0) end
        return t[id]
    end
    function st:Take(id, need)
        need = math.max(0, tonumber(need) or 0)
        local b = math.min(need, left(self.bags, bagsOf, id))
        self.bags[id] = self.bags[id] - b
        local k = math.min(need - b, left(self.bank, bankOf, id))
        self.bank[id] = self.bank[id] - k
        return { id = id, need = need, bags = b, bank = k, short = need - b - k }
    end
    function st:Claim(id, n)
        left(self.bank, bankOf, id)
        self.bank[id] = math.max(0, self.bank[id] - (tonumber(n) or 0))
    end
    return st
end

-- Pure: is this a craft step whose materials this file looks after?
function CB.Wants(g)
    return type(g) == "table" and g.kind == "craft" and type(g.reagents) == "table" and next(g.reagents) ~= nil
        and not g.blockedBy and not g.stocked and type(g.key) == "string" or false
end

-- Pure: does the step already wait for a visit to the bank? byKey: { [key] = goal } of the list.
function CB.Covered(g, byKey)
    for _, d in ipairs(type(g) == "table" and g.deps or {}) do
        if type(d) == "string" and (d:find("^bank:") or d:find("^bankget:")) then return true end
        local o = byKey and byKey[d]
        if type(o) == "table" and type(o.fetch) == "table" and next(o.fetch) then return true end
    end
    return false
end

-- Pure: what the craft's materials take from where. g: the craft step; st: CB.Stock.
-- -> rows { { id, need, bags, bank, short } }, sorted by item ID, and whether any comes from the bank.
function CB.Takes(g, st)
    local count = math.max(1, tonumber(g.makeCount) or tonumber(g.planned) or 1)
    local ids = {}
    for id, q in pairs(g.reagents) do
        if type(id) == "number" and type(q) == "number" and q > 0 then ids[#ids + 1] = id end
    end
    table.sort(ids)
    local rows, any = {}, false
    for _, id in ipairs(ids) do
        local r = st:Take(id, count * g.reagents[id])
        rows[#rows + 1] = r
        any = any or r.bank > 0
    end
    return rows, any
end

-- Pure: where a craft's materials are, in a few words for "can make N (...)": nil when none is in the bank.
-- rows: CB.Takes'; nameOf(id) -> name.
--   all of it in the bank: "the Raw Brilliant Smallfish is in your bank" ("the 4 Raw Rockscale Cod are ...");
--   part of it: "3 of the 5 Mild Spices are in your bank". Several: joined with "; ".
function CB.Where(rows, nameOf)
    local parts = {}
    for _, r in ipairs(rows or {}) do
        if (r.bank or 0) > 0 then
            local name = (nameOf and nameOf(r.id)) or ("item " .. tostring(r.id))
            if (r.bags or 0) == 0 and r.bank == r.need then
                parts[#parts + 1] = r.need == 1 and string.format("the %s is in your bank", name)
                    or string.format("the %d %s are in your bank", r.need, name)
            else
                parts[#parts + 1] = string.format("%d of the %d %s %s in your bank", r.bank, r.need, name, r.bank == 1 and "is" or "are")
            end
        end
    end
    return #parts > 0 and table.concat(parts, "; ") or nil
end

-- Pure: "can make 1" with where its materials are: "can make 1 (the Raw Brilliant Smallfish is in your bank)".
function CB.CanWords(can, rows, nameOf)
    local where = CB.Where(rows, nameOf)
    return string.format("can make %d", tonumber(can) or 0) .. (where and (" (" .. where .. ")") or "")
end

-- Pure: the craft's first line: "You can make 1 (the Raw Brilliant Smallfish is in your bank): take it out at
-- the bank first, the step before this one." Never "you can make it now" while the bank comes first.
function CB.FirstLine(g, rows, nameOf)
    local n = math.max(1, tonumber(g.makeCount) or tonumber(g.planned) or 1)
    local out = 0
    for _, r in ipairs(rows or {}) do if (r.bank or 0) > 0 then out = out + r.bank end end
    return string.format("You %s: take %s out at the bank first, the step before this one.", CB.CanWords(n, rows, nameOf),
        out == 1 and "it" or "them")
end

-- Pure: the bank step for a craft. rows: CB.Takes'; bank = { points, names, note }: where a banker is.
function CB.Step(g, rows, bank, nameOf)
    local fetch, words = {}, {}
    for _, r in ipairs(rows) do
        if r.bank > 0 then
            fetch[r.id] = r.bank
            words[#words + 1] = string.format("%d %s", r.bank, (nameOf and nameOf(r.id)) or ("item " .. tostring(r.id)))
        end
    end
    local what = tostring(g.recipe or g.title or "the next step")
    local pts = bank and bank.points or {}
    local blocked = #pts == 0 and "Flow doesn't know where a bank is" or nil
    return {
        key = CB.KEY .. g.key, kind = "merchant", bank = true, provider = g.provider,
        before = g.key, helps = g.key, optional = g.optional, weight = g.weight,
        points = pts, npcs = bank and bank.names or nil, fetch = fetch, icon = g.icon,
        title = g.title, text = string.format("Bank: take out %s (for %s)", table.concat(words, ", "), what),
        details = { string.format("For the step after it: %s.", tostring(g.text or what)),
                    "At the banker, Flow Banker's Take out brings them to your bags.",
                    bank and bank.note or nil },
        blockedBy = blocked, blockedShort = blocked and ns.nav and ns.nav.NO_SPOT or nil,
    }
end

-- Pure: the bank steps for the craft steps of a list, and the crafts made to wait for them (changed in place).
--   list: the steps; st: CB.Stock; bank = { points, names, note }; nameOf(id) -> name. -> { new steps }
function CB.Plan(list, st, bank, nameOf)
    local byKey = {}
    for _, g in ipairs(list or {}) do if type(g) == "table" and g.key then byKey[g.key] = g end end
    -- What other steps already take out isn't there for these.
    for _, g in ipairs(list or {}) do
        for id, n in pairs(type(g) == "table" and type(g.fetch) == "table" and g.fetch or {}) do
            if type(id) == "number" then st:Claim(id, n) end
        end
    end
    local added = {}
    for _, g in ipairs(list or {}) do
        if CB.Wants(g) and not CB.Covered(g, byKey) and not byKey[CB.KEY .. g.key] then
            local rows, fromBank = CB.Takes(g, st)
            if fromBank then
                local step = CB.Step(g, rows, bank, nameOf)
                added[#added + 1] = step
                g.deps = g.deps or {}
                g.deps[#g.deps + 1] = step.key
                g.details = g.details or {}
                table.insert(g.details, 1, CB.FirstLine(g, rows, nameOf))
                g.fromBank = step.fetch   -- (what comes out for it: the diagnostics and the tests)
                if step.blockedBy then
                    g.blockedBy = "take them out of your bank first: " .. step.blockedBy
                end
            end
        end
    end
    return added
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

local function itemName(id)
    local n = A.ItemInfo and A.ItemInfo(id)
    return n or ("item " .. tostring(id))
end

local function bagsOf(id) return A.Count and A.Count(id) or 0 end
local function bankOf(id)
    local SP = ns.skillPlan
    if SP and SP.BankCount then return SP.BankCount(id) end
    return ns.db.bank and ns.db.bank.items and ns.db.bank.items[id] or 0
end
CB.BagsOf, CB.BankOf, CB.ItemName = bagsOf, bankOf, itemName

-- Where the bank is: the bankers you've used (not one marked "Not here"), else the nearest Flow knows.
function CB.Bank()
    local SP = ns.skillPlan
    local pts, names = {}, nil
    if SP and SP.BankerPoints then
        local ok, p, n = pcall(SP.BankerPoints)
        if ok then pts, names = p or {}, n end
    end
    for _, pt in ipairs(pts) do
        if pt.wx == nil and pt.map and ns.nav and ns.nav.ToWorld then
            local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
            pt.cont, pt.wx, pt.wy = cont, wx or false, wy
        end
    end
    local note = SP and SP.BankNote and SP.BankNote(ns.db.bank and ns.db.bank.seenAt) or nil
    return { points = pts, names = names and #names > 0 and names or nil, note = note }
end

CB.last = {}   -- the last plan's bank steps, for the diagnostics
-- Before each plan (Nav.lua N:Collect): the bank steps go into the list.
function CB.Apply(list)
    if type(list) ~= "table" then return 0 end
    local any = false
    for _, g in ipairs(list) do if CB.Wants(g) then any = true break end end
    if not any then CB.last = {} return 0 end
    local added = CB.Plan(list, CB.Stock(bagsOf, bankOf), CB.Bank(), itemName)
    for _, s in ipairs(added) do list[#list + 1] = s end
    CB.last = added
    return #added
end

-- The diagnostics ("--- craft bank").
function CB.Lines()
    local out = { string.format("  craft steps whose materials come out of your bank first: %d", #CB.last) }
    for _, s in ipairs(CB.last) do
        out[#out + 1] = string.format("    %s -> before %s%s%s", tostring(s.text), tostring(s.before), s.optional and " (optional, weighed with it)" or "",
            s.blockedBy and ("; locked: " .. s.blockedBy) or "")
    end
    return out
end
