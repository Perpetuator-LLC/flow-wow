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
--     Brilliant Smallfish (for Brilliant Smallfish)", with the numbers Flow Banker's Withdraw reads
--     (goal.fetch) and "Not here: use another" on its menu (ServiceSwap.lua: a step with fetch is a bank's);
--   * the craft waits for it (its deps), is the step the bank visit is for (goal.before: going to the bank
--     first keeps the craft's promise, RouteWatch.lua RW.WayTo), and says where its materials are;
--   * an optional craft's bank step is optional too, and is weighed with it (goal.helps, Planner.lua's
--     prune): both stay on the route or both go, never a bank visit for a craft that was dropped;
--   * no banker known: the bank step is locked with the reason, and so is the craft.
-- The bank and the fire (or the anvil) in one town are two steps side by side, and the planner puts them one
-- after the other because they are close.
--
-- (26.53.107) One bank step for all your crafts (CB.ALL). "Flow's telling me to cook 3 goblin deviled clams, but they're
-- in my bank ... it should just tell me to go to Booty Bay, get them out of the bank, and then do it." The Cooking plan's
-- own bank step already took those 3 clams out, so the Well Fed cook found none left there, got no bank step, and went
-- first as if you had them. Now:
--   * each craft says what it takes out (SkillPlan.lua: goal.bankTakes; the others: CB.Plan), and one step takes out all of
--     it: the same recipe from two sides once, never more than the bank has or your bags have room for (CB.Fetch);
--   * a craft that has its materials nowhere is locked with what's missing, never shown as something to do;
--   * with your profession steps beside the route, the bank visit is also on the route, as something to do in passing: at
--     most CB.DETOUR yards out of the way (CB.Split), as training is (TrainStop.lua). It never leads the route anywhere.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local CB = {}
ns.craftBank = CB

CB.ALL = "bank:crafts"    -- the one step for all of them
CB.DETOUR = 250           -- yards the bank may be out of the route's way (there and back), with your crafts beside the route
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
            local name = (nameOf and nameOf(r.id)) or ns.itemName.InStep(r.id, true)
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
            words[#words + 1] = string.format("%d %s", r.bank, (nameOf and nameOf(r.id)) or ns.itemName.InStep(r.id, true))
        end
    end
    local what = tostring(g.recipe or g.title or "the next step")
    local pts = bank and bank.points or {}
    local CF = ns.craftFirst
    local blocked = #pts == 0 and "Flow doesn't know where a bank is" or nil
    return {
        key = CB.KEY .. g.key, kind = "merchant", bank = true, provider = g.provider,
        before = g.key, helps = g.key, optional = g.optional, weight = g.weight,
        points = pts, npcs = bank and bank.names or nil, fetch = fetch, icon = g.icon,
        title = g.title, text = CF.BankWords(bank and bank.town, words, { CF.Do(g) }),
        details = { string.format("For the step after it: %s.", tostring(g.text or what)),
                    "At the banker, Flow Banker's Withdraw brings them to your bags.",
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
    -- (26.53.107: a profession plan's own bank step takes nothing away: it's the same visit, CB.Merge.)
    for _, g in ipairs(list or {}) do
        for id, n in pairs(type(g) == "table" and not g.craftFetch and type(g.fetch) == "table" and g.fetch or {}) do
            if type(id) == "number" then st:Claim(id, n) end
        end
    end
    local added = {}
    for _, g in ipairs(list or {}) do
        if CB.Wants(g) and not CB.Covered(g, byKey) and not byKey[CB.KEY .. g.key] then
            local rows, fromBank = CB.Takes(g, st)
            local missing = #(g.deps or {}) == 0 and CB.Missing(rows, nameOf) or nil
            if fromBank or missing then CB.Keep(g) end
            if missing then
                -- (Nothing on its way brings it either: not something you can do.)
                g.blockedBy = missing
            elseif fromBank then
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

-- Pure: "needs 3 more Tangy Clam Meat": what neither your bags nor your bank have. nil: nothing.
function CB.Missing(rows, nameOf)
    local bits = {}
    for _, r in ipairs(rows) do
        if r.short > 0 then bits[#bits + 1] = string.format("%d more %s", r.short, (nameOf and nameOf(r.id)) or ns.itemName.InStep(r.id, true)) end
    end
    return #bits > 0 and ("needs " .. table.concat(bits, " and ")) or nil
end
-- A step a provider may hand back at the next gathering: what it came with is kept on it, and put back before the next look.
local FIELDS = { "deps", "details", "blockedBy", "points", "anywhere", "fromBank", "atBank" }
function CB.Keep(g)
    if g.bankWas then return end
    local was = {}
    for _, k in ipairs(FIELDS) do was[k] = g[k] end
    g.bankWas = was
    for _, k in ipairs({ "deps", "details" }) do
        if was[k] then
            g[k] = {}
            for i, v in ipairs(was[k]) do g[k][i] = v end
        end
    end
end
function CB.Undo(g)
    local was = g.bankWas
    if not was then return end
    for _, k in ipairs(FIELDS) do g[k] = was[k] end
    g.bankWas = nil
end

-------------------------------------------------------------------------------
-- One visit for all of them (26.53.107)
-------------------------------------------------------------------------------
-- Pure: what comes out for these crafts. uses: { { recipe, takes = { [id] = n } } }, the first ones first;
--   o: { bank(id) -> how many it has, bags(id), free = empty bag slots (nil: not known), stack(id) -> a full stack }
-- One recipe wanted from two sides (the Cooking plan's omelets and the Well Fed ones) takes its materials once.
-- -> { [id] = n }, ids in order, { [id] = how many had no room } (nil: all fits)
function CB.Fetch(uses, o)
    local by, ids, sum = {}, {}, {}
    for _, u in ipairs(uses) do
        local mine = {}
        for id in pairs(u.takes) do mine[#mine + 1] = id end
        table.sort(mine)
        for _, id in ipairs(mine) do
            if not sum[id] then sum[id] = 0; ids[#ids + 1] = id end
            local key = tostring(u.recipe) .. "\0" .. id
            local more = math.max(0, u.takes[id] - (by[key] or 0))
            by[key] = (by[key] or 0) + more
            sum[id] = sum[id] + more
        end
    end
    local out, cut, left = {}, nil, o.free
    for _, id in ipairs(ids) do
        local n = o.bank and math.min(sum[id], o.bank(id)) or sum[id]
        if left then
            local full = math.max(1, o.stack and o.stack(id) or 1)
            local on = (o.bags and o.bags(id) or 0) % full
            local spare = on > 0 and full - on or 0
            local slots = math.ceil(math.max(0, n - spare) / full)
            if slots > left then
                local fits = math.min(n, spare + left * full)
                cut = cut or {}
                cut[id], n, slots = n - fits, fits, left
            end
            left = left - slots
        end
        if n > 0 then out[id] = n end
    end
    return out, ids, cut
end

-- (26.53.108) Pure: how many of each recipe these materials make, the first craft served first: two dishes that want the same
-- three clams can't both be cooked. stock: { [id] = n }. -> { [recipe] = n }, { [recipe] = { id, the recipe that has it } }
function CB.Makes(uses, stock)
    local want, order, left, taker = {}, {}, {}, {}
    for id, n in pairs(stock) do left[id] = n end
    for _, u in ipairs(uses) do
        local w = want[u.recipe]
        if not w then w = { n = 0, takes = {}, per = {} }; want[u.recipe] = w; order[#order + 1] = u.recipe end
        w.n = math.max(w.n, u.n)
        for id, k in pairs(u.takes) do w.takes[id], w.per[id] = math.max(w.takes[id] or 0, k), u.per[id] or 1 end
    end
    local makes, lost = {}, {}
    for _, recipe in ipairs(order) do
        local w = want[recipe]
        local n = w.n
        for id, k in pairs(w.takes) do
            local short = k - (left[id] or 0)
            if short > 0 then
                n = math.min(n, w.n - math.ceil(short / w.per[id]))
                lost[recipe] = { id = id, to = taker[id] }
            end
        end
        makes[recipe] = math.max(0, n)
        if n > 0 then
            for id, k in pairs(w.takes) do
                left[id] = math.max(0, (left[id] or 0) - math.max(0, k - (w.n - n) * w.per[id]))
                taker[id] = recipe
            end
        end
    end
    return makes, lost
end

-- Says and counts a bank step for the crafts it's for (step.uses), changed in place. o: CB.Fetch's, and nameOf
function CB.Fill(step, o)
    local fetch, ids, cut = CB.Fetch(step.uses, o)
    local makes = CB.Makes(step.uses, fetch)   -- (as many as what comes out makes)
    local things, dos, said, details, optional, weight, prof = {}, {}, {}, {}, true, nil, nil
    for _, id in ipairs(ids) do if fetch[id] then things[#things + 1] = string.format("%d %s", fetch[id], o.nameOf(id)) end end
    local serves = {}
    for _, u in ipairs(step.uses) do
        serves[u.key] = true
        optional = optional and u.optional
        prof = (prof == nil or prof == u.prof) and u.prof or false
        weight = math.min(weight or u.weight, u.weight)
        if not u.first and not said[u.recipe] and makes[u.recipe] > 0 then
            said[u.recipe] = true
            dos[#dos + 1] = ns.craftFirst.Do(u, makes[u.recipe])
        end
        local mats = {}
        for _, id in ipairs(ids) do if u.takes[id] then mats[#mats + 1] = string.format("%d %s", u.takes[id], o.nameOf(id)) end end
        details[#details + 1] = string.format("%s: %s.%s", tostring(u.name), table.concat(mats, ", "), u.first and (" " .. u.first) or "")
    end
    for _, id in ipairs(ids) do
        if cut and cut[id] then details[#details + 1] = string.format("%d %s more stay there: your bags have no room for them.", cut[id], o.nameOf(id)) end
    end
    details[#details + 1] = "At the banker, Flow Banker's Withdraw brings them to your bags."
    details[#details + 1] = step.note
    step.things, step.dos, step.prof = things, dos, prof or nil
    step.fetch, step.noRoom, step.serves, step.before = fetch, cut, serves, step.uses[1].key
    step.optional, step.weight, step.details = optional or nil, weight, details
    if #step.points == 0 then step.blockedBy, step.blockedShort = "Flow doesn't know where a bank is", ns.nav.NO_SPOT
    elseif not next(fetch) then step.blockedBy, step.blockedShort = "your bags are full: make room first", "bags full"
    else step.blockedBy, step.blockedShort = nil, nil end
    CB.Say(step, step.town)
    return step
end
-- Pure: names the town the bank is in.
function CB.Say(step, town)
    step.town = town
    if #step.things == 0 then step.text = "Bank" .. (town and (" in " .. town) or "") .. ": take out what your crafts need"
    else step.text = ns.craftFirst.BankWords(town, step.things, step.dos) end
end

local function use(g, takes, first)
    return { key = g.key, recipe = g.recipe or g.key, name = g.recipe or g.title or g.key, station = g.station,
             n = ns.craftFirst.Count(g), per = g.reagents or {}, prof = g.prof, detour = g.detour, takes = takes, optional = g.optional and true or false, weight = g.weight or 1, first = first }
end
-- Pure: one bank step for the crafts of a list, in place of each one's own.
--   list: the steps, changed in place; added: CB.Plan's; bank = { points, names, note, town }; o: CB.Fill's
-- -> the step, or nil: nothing comes out for a craft
function CB.Merge(list, added, bank, o)
    local byKey, own, uses, plan = {}, {}, {}, nil
    for _, g in ipairs(list) do byKey[g.key] = g end
    for _, s in ipairs(added) do own[s.helps] = s.fetch end
    local waits = {}   -- { craft }: they wait for the visit
    for _, g in ipairs(list) do
        local takes = own[g.key] or (g.stocked and g.bankTakes) or nil
        if takes and next(takes) and g.kind == "craft" then
            -- (A recipe you buy or learn on the same trip: byTrip is that step's key.)
            local trip = g.byTrip and byKey[g.byTrip]
            if not g.blockedBy or own[g.key] then
                uses[#uses + 1] = use(g, takes); waits[#waits + 1] = g
            elseif trip and not trip.blockedBy then
                uses[#uses + 1] = use(g, takes, "You learn it on the same trip.")
                uses[#uses].by = g.byTrip
            end
            if g.provider == "skillplan" then plan = true end
        end
    end
    for i = #list, 1, -1 do if list[i].craftFetch then table.remove(list, i) end end
    -- What the bank has goes to the first craft that wants it; one left with none isn't something to do now.
    local stock = {}
    for _, u in ipairs(uses) do for id, n in pairs(u.takes) do stock[id] = o.bank and o.bank(id) or n end end
    local makes, lost = CB.Makes(uses, stock)
    for i = #uses, 1, -1 do
        local u = uses[i]
        if makes[u.recipe] == 0 then
            table.remove(uses, i)
            for j = #waits, 1, -1 do
                local g = waits[j]
                if g.key == u.key then
                    CB.Keep(g)
                    local l = lost[u.recipe]
                    g.blockedBy = l.to and string.format("your %s goes to %s", o.nameOf(l.id), l.to) or string.format("needs more %s", o.nameOf(l.id))
                    table.remove(waits, j)
                end
            end
        end
    end
    if #uses == 0 then return nil end
    local step = { key = CB.ALL, kind = "merchant", bank = true, craftFetch = true, uses = uses, points = bank.points, npcs = bank.names,
                   note = bank.note, town = bank.town, provider = plan and "skillplan" or waits[1].provider, title = "Your bank" }
    CB.Fill(step, o)
    for _, g in ipairs(waits) do
        CB.Keep(g)
        local deps = { CB.ALL }
        for _, d in ipairs(g.deps or {}) do if d ~= CB.KEY .. g.key and not (g.stocked and d:find("^bank:")) then deps[#deps + 1] = d end end
        g.deps = deps
        -- What you'd do where you stand (a campfire) you do once you have it: at the bank, not back here.
        if g.anywhere then g.anywhere, g.points, g.atBank = nil, bank.points, true end
        if step.blockedBy then g.blockedBy = "take them out of your bank first: " .. step.blockedBy end
    end
    list[#list + 1] = step
    return step
end

-- Some of its crafts are off the route now (hidden, held, filtered out): the visit is for the others, or for none.
-- shown: the steps left, changed in place. -> the step, or nil
function CB.Settle(shown, o)
    local at, has = nil, {}
    for i, g in ipairs(shown) do
        has[g.key] = true
        if g.key == CB.ALL then at = i end
    end
    local step = at and shown[at]
    if not step then return nil end
    local uses = {}
    for _, u in ipairs(step.uses) do if has[u.by or u.key] then uses[#uses + 1] = u end end
    if #uses == 0 then table.remove(shown, at) return nil end
    if #uses < #step.uses then
        step.uses = uses
        CB.Fill(step, o)
    end
    return step
end

local function copyOf(step, uses, optional)
    local c = {}
    for k, v in pairs(step) do c[k] = v end
    c.serves = {}
    for _, u in ipairs(uses) do c.serves[u.key] = true end
    c.before, c.optional = uses[1] and uses[1].key or step.before, optional or nil
    return c
end
local function all(uses, what) for _, u in ipairs(uses) do if not u[what] then return false end end return true end
-- With your profession steps beside the route: the visit is in both, the same step with the same words.
--   quest, prof: N.SplitProfessions' two lists, changed in place; picked: you put the step first yourself (or it comes with one you did)
-- Beside the route it comes before the crafts that wait for it. On the route it's there for passing by, unless a step there
-- has to have it.
function CB.Split(quest, prof, picked)
    local step
    for _, l in ipairs({ quest, prof }) do
        for i = #l, 1, -1 do if l[i].key == CB.ALL then step = table.remove(l, i) end end
    end
    if not step then return end
    local inProf, here, beside = {}, {}, {}
    for _, g in ipairs(prof) do inProf[g.key] = true end
    for _, u in ipairs(step.uses) do
        local l = inProf[u.by or u.key] and beside or here
        l[#l + 1] = u
    end
    if #beside == 0 then quest[#quest + 1] = step return end   -- (no craft beside the route: any step's rules)
    -- (There it's what comes first, near or far: weighed as an optional step it went, and its crafts with it, and the line was empty.)
    prof[#prof + 1] = copyOf(step, beside, false)
    local main = copyOf(step, #here > 0 and here or beside, false)
    if not picked and all(here, "optional") then
        main.optional, main.passing, main.detour, main.serves = true, true, CB.DETOUR, nil
        main.because = "The route goes by a bank that has what your crafts need."
        for _, u in ipairs(here) do main.detour = math.max(main.detour, u.detour or 0) end   -- (one on the route may be worth more)
    end
    quest[#quest + 1] = main
end
CB.WHY = "you pass a bank with what your crafts need: at most " .. CB.DETOUR .. " yd out of the way"

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

local function itemName(id) return ns.skillPlan.ItemName(id) end   -- (one the game hasn't loaded yet: asked for, and said again once it has)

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
    return { points = pts, names = names and #names > 0 and names or nil, note = note, town = CB.TownNear(pts, ns.nav:PlayerPos()) }
end
-- The town of the bank nearest to you, until the route says which one it goes to (CB.AfterPlan).
function CB.TownNear(pts, p)
    local best, bestD
    for _, pt in ipairs(pts) do
        if pt.wx and p and p.wx and pt.cont == p.cont then
            local d = A.Dist(p.wx, p.wy, pt.wx, pt.wy)
            if not bestD or d < bestD then best, bestD = pt, d end
        end
    end
    return ns.craftFirst.TownAt(best)
end
-- After each plan: the bank it goes to, which needn't be the one nearest you now.
function CB.AfterPlan(plan)
    for _, s in ipairs(type(plan) == "table" and plan or {}) do
        local g = s.goal
        if g.key == CB.ALL and g.things and s.point then
            local town = ns.craftFirst.TownAt(s.point)
            CB.town, CB.planned = town or CB.town, town
            if town and town ~= g.town then CB.Say(g, town) end
        end
    end
end

local function stackOf(id)
    local ok, _, _, _, _, _, _, _, most = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, id)
    return ok and tonumber(A.Safe(most)) or 20
end
-- What CB.Fill asks of the game.
function CB.Ask()
    return { bank = CB.BankOf, bags = CB.BagsOf, nameOf = CB.ItemName, stack = stackOf, free = ns.lootRoom.Free(true) }
end

CB.step, CB.town, CB.short = nil, nil, {}   -- the visit as last planned; its town; the crafts with nothing to make them of (diagnostics)
-- (26.53.109: the town your own route goes to, CB.planned, named a self-test's bank; and those tests left all four empty.)
ns:Register("testAside", "craft bank", { of = function() return CB end, none = { "step", "town", "planned" }, empty = { "short" } })
-- Before each plan (Nav.lua N:Collect): the bank step goes into the list. -> how many (0 or 1)
function CB.Apply(list)
    if type(list) ~= "table" then return 0 end
    CB.step, CB.short = nil, {}
    local any = false
    for i = #list, 1, -1 do
        local g = list[i]
        CB.Undo(g)
        if g.key == CB.ALL then table.remove(list, i)
        elseif CB.Wants(g) or g.craftFetch or (g.stocked and g.bankTakes) then any = true end
    end
    if not any then CB.planned = nil return 0 end
    local bank = CB.Bank()
    -- (The town the plan chose stays: steps that say the same aren't planned again, and it's the plan that names it.)
    CB.town = CB.planned or bank.town
    bank.town = CB.town
    local added = CB.Plan(list, CB.Stock(CB.BagsOf, CB.BankOf), bank, CB.ItemName)
    CB.step = CB.Merge(list, added, bank, CB.Ask())
    for _, g in ipairs(list) do if g.bankWas and g.blockedBy then CB.short[#CB.short + 1] = g end end
    return CB.step and 1 or 0
end
-- And once the steps that are left are known (N:Collect): quest, prof as N.SplitProfessions gives them.
function CB.Settled(shown)
    if CB.step then CB.step = CB.Settle(shown, CB.Ask()) end
end

-- Flow Banker's Withdraw (Banker.lua B.ProfFetch: { [id] = { n, reason } }, changed in place) lists what the step does.
function CB.ForBanker(out)
    local s = CB.step
    if not s then return out end
    for id, n in pairs(s.fetch) do
        if out[id] then out[id].n = n else out[id] = { n = n, reason = "for your crafts" } end
    end
    for id in pairs(s.noRoom or {}) do if not s.fetch[id] then out[id] = nil end end
    return out
end

-- The diagnostics ("--- craft bank").
function CB.Lines()
    local s = CB.step
    local out = { string.format("  crafts whose materials come out of your bank first: %d", s and #s.uses or 0) }
    if s then
        out[#out + 1] = string.format("    %s%s", tostring(s.text), s.blockedBy and ("; locked: " .. s.blockedBy) or "")
        for _, u in ipairs(s.uses) do out[#out + 1] = string.format("      for %s%s", u.key, u.first and " (you learn it on the same trip)" or "") end
        local on = "not on the route"
        for _, g in ipairs(ns.nav:Goals() or {}) do
            if g.key == CB.ALL then on = g.passing and ("on the route: " .. CB.WHY) or "a step of the route" end
        end
        local left = ns.nav.plan and ns.nav.plan.left and ns.nav.plan.left[CB.ALL]
        out[#out + 1] = "    " .. on .. (left and string.format("; not in this order: %s%s", tostring(left.code), left.yards and string.format(", over %d yd", left.yards) or "") or "")
    end
    for _, g in ipairs(CB.short) do out[#out + 1] = string.format("    not something to do now: %s [%s]: %s", tostring(g.text), tostring(g.key), tostring(g.blockedBy)) end
    out[#out + 1] = "  who names which craft now, and what it waits for:"
    for _, l in ipairs(ns.craftFirst.Lines()) do out[#out + 1] = l end
    return out
end
