-------------------------------------------------------------------------------
-- Flow - Crafting/TierItems.lua (26.53.186)
-- What a profession's training quest asks for, before you walk to it.
--
-- Artisan Cooking, First Aid and Fishing are taught by a quest, and the cook's wants things brought. His step said "accept the
-- quest", and only once you had it did Flow know what to get: a second trip across the sea for eggs and cheese.
--
-- Now the step that learns the next tier (SkillPlan.lua SP.TierGoal) says it: "Bring: 12 x ..., 10 x ...", with what you have
-- and what lies in your bank. With "Buy what's missing at the auction house" ticked for the profession, what you lack is bought
-- on the way there, as its other materials are: a step each ("tierbuy:<item>"), weighed between a vendor and the auction house
-- by Nav/BuyWays.lua. They only order the trip: one you skip, or can't pay, doesn't keep you from the quest. What you have of it
-- is kept until you've taken the quest; from then on it's a quest of your log like any other.
--
-- What it asks for is read from the quest data of the add-on you have (Questie), when it's needed; none of it is in Flow. The
-- data names the things, and how many only in the quest's own words, so a number that isn't there isn't said, and then nothing
-- is bought for it either.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local TI = {}
ns.tierItems = TI

TI.KEEP = 5    -- seconds the steps to buy are kept: a gathering asks for them more than once
TI.seen = {}   -- [profession] = { quest, title, items }: what the last gathering found
TI.made = {}   -- [profession] = { at, id, buys }
ns:Register("testAside", "training quest's things", { of = function() return TI end, empty = { "seen", "made" } })

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- What the quest asks for. raw: the quest as the data has it; words: its text; nameOf(id) -> the data's name, yours
-- -> { { id, name, want (nil: not known) } }
function TI.Items(raw, words, nameOf)
    local out = {}
    for _, o in ipairs(type(raw) == "table" and type(raw.ObjectiveData) == "table" and raw.ObjectiveData or {}) do
        if o.Type == "item" and o.Id then
            local theirs, yours = nameOf(o.Id)
            out[#out + 1] = { id = o.Id, name = yours or theirs or "?", want = ns.needsFirst.Number(words, theirs) }
        end
    end
    return out
end
-- "Bring: 12 x Giant Egg, Alterac Swiss." nil: nothing to bring.
function TI.Line(items)
    local parts = {}
    for _, i in ipairs(items or {}) do parts[#parts + 1] = (i.want and i.want .. " x " or "") .. i.name end
    return #parts > 0 and "Bring: " .. table.concat(parts, ", ") .. "." or nil
end
-- A line each, with what you have. bags, bank: fn(id) -> how many
function TI.Lines(items, bags, bank)
    local out = {}
    for _, i in ipairs(items or {}) do
        local b, k = bags(i.id), bank(i.id)
        local have = i.want and string.format("%d of %d", math.min(b + k, i.want), i.want) or tostring(b + k)
        out[#out + 1] = string.format("%s: you have %s%s", i.name, have, k > 0 and string.format(", %d of them in your bank: take them along", i.want and math.min(k, i.want) or k) or "")
    end
    return out
end
-- What's still to get: { { id, name, n } }, only of what the number is known.
function TI.Missing(items, bags, bank)
    local out = {}
    for _, i in ipairs(items or {}) do
        local n = i.want and i.want - bags(i.id) - bank(i.id) or 0
        if n > 0 then out[#out + 1] = { id = i.id, name = i.name, n = n } end
    end
    return out
end
-- The steps that buy it. missing: TI.Missing's; o: { prof, title ("Artisan Cooking"), optional, vendor(id) -> points, names, price;
-- price(id) -> copper each at the auction house; house: an auctioneer's places; money(copper) }
function TI.BuyGoals(missing, o)
    local out = {}
    for _, m in ipairs(missing) do
        local g = { key = "tierbuy:" .. m.id, item = m.id, prof = o.prof, title = o.title, optional = o.optional, weight = o.optional and 1.4 or 1.0,
            because = string.format("The quest that teaches %s asks for it, so you have it with you when you get there.", o.title),
            details = { string.format("For %s: its quest asks for it.", o.title) } }
        local points, names, each = o.vendor(m.id)
        local ah = o.price(m.id)
        if points and #points > 0 then
            g.kind, g.points, g.npcs, g.cost = "merchant", points, names, each and math.ceil(each * m.n) or nil
            g.buys = ns.skillPlan.VendorBuys(m.id, m.name, m.n, o.prof)
            g.text = string.format("Buy %d %s", m.n, m.name)
        elseif ah and #o.house > 0 then
            g.kind, g.points, g.cost = "buy", o.house, math.ceil(ah * m.n)
            g.buys = ns.skillPlan.AuctionBuys(m.id, m.name, m.n, ah, o.money, o.prof)
            g.text = ns.skillPlan.AuctionText(m.n, m.name, g.cost, o.money)
        else g = nil end
        out[#out + 1] = g
    end
    return out
end
-- The step that takes the quest comes after them: in order only, and not after one you skipped. hidden: { [key] = true }
function TI.After(goal, buys, hidden)
    for _, b in ipairs(buys) do
        if not hidden[b.key] then
            goal.deps, goal.softDeps = goal.deps or {}, goal.softDeps or {}
            goal.deps[#goal.deps + 1] = b.key
            goal.softDeps[b.key] = true
        end
    end
    return goal
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------
function TI.Bags(id) return A.Count(id) or 0 end
function TI.Bank(id) return ns.skillPlan.BankCount(id) or 0 end

-- What's to buy for this step now (none: buying is off for the profession, or you have it all).
function TI.Buys(goal, prof)
    if not goal.brings or not ns.profChoice.IsFast(prof) then return {} end
    local missing = TI.Missing(goal.brings, TI.Bags, TI.Bank)
    if #missing == 0 then return {} end
    local id = tostring(goal.optional)
    for _, m in ipairs(missing) do id = id .. " " .. m.id .. "x" .. m.n end
    local made = TI.made[prof]
    if made and made.id == id and GetTime() - made.at < TI.KEEP then return made.buys end
    local SP = ns.skillPlan
    made = { id = id, at = GetTime() }
    made.buys = TI.BuyGoals(missing, { prof = prof, title = goal.title, optional = goal.optional, money = ns.auction.Money or ns.Money,
        price = ns.buyWays.Prices(), house = ns.craftPlan.HousePoints(),
        vendor = function(id)
            local here, _, names, everywhere = SP.VendorPoints(id)
            return SP.PickPoints(here, everywhere), names, SP.Price(id)
        end })
    TI.made[prof] = made   -- (only once it's whole)
    return made.buys
end

-- From SP.TierGoal: the quest's step gets what to bring, and comes after what's bought for it.
function TI.Add(goal, prof, raw)
    local items = TI.Items(raw, ns.questGivers.Text(raw), function(id)
        local it = ns.quests:QuestieGet("GetItem", id)
        return it and it.name, ns.skillPlan.ItemName(id)
    end)
    TI.seen[prof] = { quest = raw.Id, title = goal.title, items = items }
    if #items == 0 then return goal end
    goal.brings = items
    goal.text = string.format("%s, bring %s", goal.text, #items == 1 and "what it asks for" or #items .. " things")
    return TI.After(goal, TI.Buys(goal, prof), ns.db.nav.hidden or {})
end

-- The professions whose next tier Flow plans: yours on the plan, and what a quest or professions mode aims at.
function TI.Planned()
    local out, had = {}, {}
    local function add(prof, optional) if not had[prof] then had[prof] = true; out[#out + 1] = { prof = prof, optional = optional } end end
    for _, p in ipairs(ns:ActiveProfessionPlan() or {}) do add(p.name, p.optional) end
    local more = {}
    for prof in pairs(ns.skillPlan.lastTargets or {}) do more[#more + 1] = prof end
    table.sort(more)
    for _, prof in ipairs(more) do add(prof, ns.skillPlan.lastTargets[prof].optional) end
    return out
end
ns:Register("navGoal", "tierbuy", { collect = function()
    wipe(TI.seen)
    local out, level, had = {}, A.Safe(UnitLevel("player")) or 0, {}
    for _, p in ipairs(TI.Planned()) do
        local goal = A.Skill(p.prof) and ns.skillPlan.TierGoal(p.prof, level, p.optional) or nil
        for _, g in ipairs(goal and TI.Buys(goal, p.prof) or {}) do
            if not had[g.key] then had[g.key] = true; out[#out + 1] = g end
        end
    end
    return out
end })

-- "Bring: ..." is on the step's tooltip; with Ctrl, what you have of each.
ns:Register("stepNote", "brings", { order = 5, rank = 25,
    now = function(goal) return TI.Line(goal.brings) end,
    lines = function(goal)
        if not goal.brings then return nil end
        local out = TI.Lines(goal.brings, TI.Bags, TI.Bank)
        table.insert(out, 1, TI.Line(goal.brings))
        return out
    end })

-- What you have of it isn't sold meanwhile.
function TI.Wants()
    local out = {}
    for _, s in pairs(TI.seen) do
        for _, i in ipairs(s.items) do
            if i.want then out[#out + 1] = { id = i.id, count = i.want, reason = "the quest that teaches " .. s.title .. " asks for it" } end
        end
    end
    return out
end
ns:Register("routeKeep", "tierquest", { wants = TI.Wants })

-- The diagnostics (under "skills").
function TI.DiagLines()
    local out = {}
    for prof, s in pairs(TI.seen) do
        local parts = {}
        for _, i in ipairs(s.items) do
            parts[#parts + 1] = string.format("%s %s (bags %d, bank %d)", i.want or "how many isn't said:", ns.itemName.Diag(i.id), TI.Bags(i.id), TI.Bank(i.id))
        end
        out[#out + 1] = string.format("training quest for %s (%s), buying %s: %s", tostring(s.title), tostring(s.quest), ns.profChoice.IsFast(prof) and "on" or "off",
            #parts > 0 and table.concat(parts, ", ") or "asks for no things, by the quest data")
    end
    table.sort(out)
    return out
end
