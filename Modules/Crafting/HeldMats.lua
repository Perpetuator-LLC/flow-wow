-------------------------------------------------------------------------------
-- Flow - Crafting/HeldMats.lua
-- What your professions can do with the materials you already hold (0.35.952).
--
-- "I also have a lot of cooking stuff, and it's like, why have we not told me
-- to go sit down and do cooking stuff for a while?" (13 Dec 2026: a bank at 76
-- of 78 slots, about 25 kinds in it kept "for Cooking: <recipe>", every line
-- "keep all", and a Cooking plan that used none of it.)
--
-- What the saved data said: the character knew 13 Cooking recipes and not one
-- of them took anything in the bank. Flow kept each material because SOME
-- recipe in the Cooking window's list takes it (Reagents.lua files every
-- recipe the window lists, learned or not), and "a recipe exists" had no
-- amount, so all of it was kept. The skill plan only makes the levelling
-- guide's recipes, so nothing looked at what was held. And Flow had never
-- read a Cooking trainer's list (RecipeSources.lua kept none), so it couldn't
-- say which of those recipes can be learned, for how much, or where.
--
-- So, for every crafting profession:
--   * each recipe that takes a material you hold is judged: one you know (its
--     colour as your window showed it), or one you don't, by what a trainer's
--     list said of it (learn it now, not yet, never offered), or "not seen"
--     while no trainer's list has been read;
--   * the skill plan makes what gives skill from held materials first
--     (H.HeldFirst), then learns at the trainer the recipes you hold the
--     materials for (H.ToLearn), and only then buys or farms (SkillPlan.lua);
--   * a material is kept for a recipe you haven't learned only while it can
--     still be learned and would give skill, and then for H.LEARN_CRAFTS
--     crafts, not all of it; one no trainer you've seen teaches, or one long
--     grey, isn't kept for: it's sold or posted, and the reason says why
--     (Disposition.lua asks H.Use);
--   * /flow held and the diagnostics' "held materials" list each material,
--     its recipes, known or where to learn, colour, how many can be made, and
--     what was decided.
-- Nothing here comes from another add-on or from memory of the game: recipes
-- are the windows' (Recipes.lua, the recipe book), trainers' lists are read
-- at the trainer, and where a colour has to be estimated (a recipe not
-- learned yet) it's from Flow's own levelling guides and said to be a guess.
-------------------------------------------------------------------------------

local _, ns = ...
local H = {}
ns.heldMats = H

H.SOON = 25            -- a trainer's recipe this many points above your skill is still worth keeping materials for
H.LEARN_CRAFTS = 20    -- how many crafts' worth is kept for a recipe you can learn (an orange recipe's stretch, KeepAmount.lua)
-- (26.51.37) Shared, not copied: SkillPlan's chance a craft gives a point, and KeepAmount's crafts a colour still has in it.
H.CHANCE = ns.skillPlan.CHANCE
H.CAP = ns.keepAmount.CRAFTS_LEFT
H.COLOUR = { optimal = "orange", medium = "yellow", easy = "green", trivial = "grey" }

-- Which verdict is shown first for a material with several recipes.
H.ORDER = { make = 1, trainer = 2, short = 3, guide = 4, later = 5, known = 6, unseen = 7, colour = 8,
            grey = 9, greyLikely = 10, far = 11, nowhere = 12 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function sortedIds(t)
    local ids = {}
    for id in pairs(t or {}) do ids[#ids + 1] = id end
    table.sort(ids, function(a, b) return tostring(a) < tostring(b) end)
    return ids
end

-- Pure: every recipe by the material it takes.
--   books: a list of { [profession] = { [recipe] = { item, reagents = { [itemID] = n }, partial } } };
--   the first book that has a recipe whole wins (yours, your account's book, the one that came with Flow).
-- -> { [itemID] = { [profession] = { [recipe] = that recipe } } }
function H.Index(books)
    local idx, seen = {}, {}
    for _, book in ipairs(books or {}) do
        for prof, list in pairs(type(book) == "table" and book or {}) do
            if type(prof) == "string" and prof ~= "" and type(list) == "table" then
                seen[prof] = seen[prof] or {}
                for name, r in pairs(list) do
                    local re = type(r) == "table" and r.reagents
                    if not seen[prof][name] and type(re) == "table" and next(re) and not r.partial then
                        seen[prof][name] = true
                        for id, q in pairs(re) do
                            if type(q) == "number" and q > 0 then
                                idx[id] = idx[id] or {}
                                idx[id][prof] = idx[id][prof] or {}
                                idx[id][prof][name] = r
                            end
                        end
                    end
                end
            end
        end
    end
    return idx
end

-- Pure: how many of a recipe the materials you hold allow.
--   have(id) -> how many you hold (bags and bank); vendor(id) -> a vendor sells it
-- A material a vendor sells never limits it (spices are bought when the cooking is due), but a
-- recipe made only of such things isn't "held".
-- -> can, buy = { [itemID] = per craft, the sold ones you don't hold enough of for one }, lack (the first material missing)
function H.Can(r, have, vendor)
    local can, buy, lack, mine = nil, {}, nil, 0
    for _, id in ipairs(sortedIds(r and r.reagents)) do
        local q = r.reagents[id]
        local held = have and have(id) or 0
        if vendor and vendor(id) then
            if held < q then buy[id] = q end
        else
            mine = mine + 1
            local n = math.floor(held / q)
            if n == 0 then lack = lack or id end
            can = can and math.min(can, n) or n
        end
    end
    if mine == 0 then return 0, buy, nil end
    return can or 0, buy, lack
end

-- Pure: how long a recipe gives skill after it can be learned, from a levelling guide's
-- steps (the smallest "learn to grey" of them). Flow's own data and approximate: an estimate.
-- nil: no guide says.
function H.GreySpan(steps)
    local best
    for _, s in ipairs(steps or {}) do
        if type(s.learn) == "number" and type(s.grey) == "number" and s.grey > s.learn then
            local d = s.grey - s.learn
            if not best or d < best then best = d end
        end
    end
    return best
end

-- Pure: how a recipe you don't know stands.
--   rank: your skill; row: the trainer's row for it ({ state, skill, cost }) or nil;
--   list: RecipeSources' RS.ListState of that profession's saved list;
--   onGuide: the levelling guide makes it (the guide's own steps buy or learn it);
--   span: H.GreySpan (nil: no estimate)
--   lacked: (0.35.1049) a trainer's whole list, on any character or a player who shared, didn't have it
--           (Facts.lua F.ProfNotTaught): not sent to a trainer to ask about it
-- -> state, soon (true: worth keeping materials for)
--   "guide"       the skill plan's own business
--   "known"       the trainer says you know it: your window was read before you learned it
--   "greyLikely"  taught so far below your skill that it would give none (an estimate)
--   "trainer"     learn it now      "later"  within H.SOON points      "far"  further off
--   "nowhere"     a trainer's whole list was read and it isn't on it
--   "unseen"      no trainer's list read (or it couldn't be read whole): Flow can't say
function H.LearnState(rank, row, list, onGuide, span, lacked)
    if onGuide then return "guide", true end
    if type(row) == "table" then
        if row.state == "known" then return "known", true end
        local need = type(row.skill) == "number" and row.skill or nil
        if need and need > 0 and rank and span and rank >= need + span then return "greyLikely", false end
        if row.state == "available" then return "trainer", true end
        if need and rank and need - rank > H.SOON then return "far", false end
        return "later", true
    end
    if list == "read" or lacked then return "nowhere", false end
    return "unseen", true
end

-- Pure: every recipe of one profession that takes a material, judged, best first.
--   entries: { [recipe] = { item, reagents } } (H.Index()[id][prof])
--   ctx: { rank, known = { [recipe] = { diff } }, rows(recipe) -> trainer row, list, onGuide(recipe),
--          span, have(id), vendor(id) }
-- -> { { prof, recipe, item, q, known, diff, gives, state, soon, row, can, buy, lack, verdict } }
function H.Uses(prof, id, entries, ctx)
    ctx = ctx or {}
    local out = {}
    for name, r in pairs(entries or {}) do
        local u = { prof = prof, recipe = name, item = r.item, q = r.reagents[id] or 1, reagents = r.reagents }
        u.can, u.buy, u.lack = H.Can(r, ctx.have, ctx.vendor)
        local k = ctx.known and ctx.known[name]
        if type(k) == "table" then
            u.known, u.diff, u.gives = true, k.diff, H.CHANCE[k.diff]
            u.verdict = (u.gives == nil and "colour") or (u.gives == 0 and "grey") or (u.can > 0 and "make") or "short"
        else
            u.row = ctx.rows and ctx.rows(name) or nil
            u.state, u.soon = H.LearnState(ctx.rank, u.row, ctx.list, ctx.onGuide and ctx.onGuide(name) or false, ctx.span,
                ctx.lacks and ctx.lacks(name) or false)
            u.verdict = u.state
        end
        out[#out + 1] = u
    end
    table.sort(out, function(a, b)
        local oa, ob = H.ORDER[a.verdict] or 99, H.ORDER[b.verdict] or 99
        if oa ~= ob then return oa < ob end
        if a.can ~= b.can then return a.can > b.can end
        return a.recipe < b.recipe
    end)
    return out
end

-- Pure: why a material is kept for a recipe you haven't learned, in a few words.
--   hint: RecipeSources' RS.Hint for it ("Zamja teaches it, 5s; your Cooking must be 150"), or nil
function H.Why(u, hint)
    if u.verdict == "trainer" or u.verdict == "later" then
        return "not learned yet" .. (hint and (": " .. hint) or "")
    elseif u.verdict == "known" then
        return "learned since Flow read your " .. u.prof .. " window: open it"
    elseif u.verdict == "unseen" then
        return "not learned yet; Flow hasn't read a " .. u.prof .. " trainer's list to say if you can"
    end
    return nil
end

-- Pure: why a material ISN'T kept for a recipe that takes it (the sale reason's words).
--   rank: your skill; npc: the trainer whose list was read (nil: "the trainer you saw")
function H.SellWhy(u, rank, npc)
    local what = string.format("%s's %s takes it, but ", u.prof, u.recipe)
    local need = u.row and u.row.skill
    if u.verdict == "nowhere" then
        return what .. "you haven't learned it and " .. (npc or ("the " .. u.prof .. " trainer you saw")) .. " doesn't teach it"
    elseif u.verdict == "far" then
        return what .. string.format("it needs %s %s (yours is %s)", u.prof, tostring(need or "?"), tostring(rank or "?"))
    elseif u.verdict == "greyLikely" then
        return what .. string.format("it's taught from %s %s, too low to give skill at %s (an estimate)", u.prof, tostring(need or "?"), tostring(rank or "?"))
    end
    return what .. "you haven't learned it"
end

-- Pure: what the keep rule should do with one material for one profession.
--   uses: H.Uses' list; hintOf(recipe) -> RS.Hint's words; rank, npc: for the words
-- -> nil (no opinion: as before), or
--    { recipe (the one to name), verdict, more (how many are kept for recipes not learned yet; the
--      amounts for recipes you know and the guide's are KeepAmount's), why (words after the recipe),
--      drop (true: this profession doesn't keep it), sell (why not, for the sale reason) }
function H.Opinion(uses, hintOf, rank, npc)
    local best = uses and uses[1]
    if not best then return nil end
    local mine, more, soonest = false, 0, nil
    for _, u in ipairs(uses) do
        if u.known or u.verdict == "guide" then
            mine = true
        elseif u.soon then
            more = math.max(more, (u.q or 1) * H.LEARN_CRAFTS)
            soonest = soonest or u
        end
    end
    -- (With a recipe you know or the guide's, no amount of its own unless one not learned adds to it:
    -- KeepAmount's "can't tell" stays what it was.)
    local out = { recipe = best.recipe, verdict = best.verdict, more = more > 0 and more or nil }
    if mine then return out end
    if more > 0 then
        out.recipe, out.verdict = soonest.recipe, soonest.verdict
        out.why = H.Why(soonest, hintOf and hintOf(soonest.recipe) or nil)
        return out
    end
    out.drop, out.sell = true, H.SellWhy(best, rank, npc)
    return out
end

-- Pure: make what gives skill from what you hold, before anything is bought or farmed.
--   cands: { { recipe, reagents, chance (a point per craft: H.CHANCE of its colour), cap (crafts
--            that colour still has in it; nil: no limit) } }, in the order ties go
--   avail(id) -> how many you could have in hand (bags, bank); vendor(id) -> a vendor sells it
-- The best chance first; each craft uses up what it takes. A vendor's material is used when held and
-- bought when not (buy). The colour is the one your window showed: it's kept through the climb, so
-- `cap` bounds it and the points are "about".
-- -> { { recipe, reagents, chance, count, from, to, points, buy = { [itemID] = n } } } in order, and the skill after
function H.HeldFirst(rank, target, cands, avail, vendor)
    local left, out, by = {}, {}, {}
    local function has(id)
        if left[id] == nil then left[id] = avail and avail(id) or 0 end
        return left[id]
    end
    local r, guard = rank or 0, 0
    while r < (target or 0) and guard < 2000 do
        guard = guard + 1
        local best
        for _, c in ipairs(cands or {}) do
            local e = by[c]
            if (c.chance or 0) > 0 and (not c.cap or not e or e.count < c.cap) then
                local ok, mine = true, 0
                for id, q in pairs(c.reagents or {}) do
                    if not (vendor and vendor(id)) then
                        mine = mine + 1
                        if has(id) < q then ok = false end
                    end
                end
                if ok and mine > 0 and (not best or c.chance > best.chance) then best = c end
            end
        end
        if not best then break end
        local e = by[best]
        if not e then
            e = { recipe = best.recipe, reagents = best.reagents, chance = best.chance, diff = best.diff,
                  count = 0, from = math.floor(r + 1e-9), points = 0, buy = {} }
            by[best] = e
            out[#out + 1] = e
        end
        for id, q in pairs(best.reagents) do
            if has(id) >= q then left[id] = left[id] - q
            else e.buy[id] = (e.buy[id] or 0) + q end
        end
        e.count = e.count + 1
        e.points = e.points + best.chance
        r = r + best.chance
        e.to = math.min(math.floor(r + 1e-9), target)
    end
    return out, r
end

-- (26.53.204) Pure: HeldFirst, without what can't be expected to give a skill point ("Cook 1 Roast Raptor (Cooking 225 to about
-- 225)", with a trip for its Hot Spices: one yellow craft). Dropped one at a time, the least first: what it took may be another's.
-- The materials stay kept as they were, so it's back once you hold enough of them for a point.
--   needed(recipe) -> something else wants what it makes (asked only for those)
-- -> as HeldFirst, and the recipes dropped
H.POINT = 1 - 1e-6
function H.HeldWorth(rank, target, cands, avail, vendor, needed)
    local list, dropped, keeps = cands or {}, {}, {}
    while true do
        local out, after = H.HeldFirst(rank, target, list, avail, vendor)
        local least
        for _, e in ipairs(out) do
            if e.points < H.POINT and (not least or e.points < least.points) then
                if keeps[e.recipe] == nil then keeps[e.recipe] = needed and needed(e.recipe) and true or false end
                if not keeps[e.recipe] then least = e end
            end
        end
        if not least then return out, after, dropped end
        dropped[#dropped + 1] = least.recipe
        local rest = {}
        for _, c in ipairs(list) do if c.recipe ~= least.recipe then rest[#rest + 1] = c end end
        list = rest
    end
end
-- Does something else want what this recipe makes: a quest in your log, a recipe you can still learn from, the levelling guide?
--   item: what it makes; known: your recipes; steps: the guide's
function H.Needed(recipe, item, known, steps)
    if not item then return false end
    for _, s in ipairs(steps or {}) do if s.recipe ~= recipe and s.mats and s.mats[item] then return true end end
    for name, r in pairs(known or {}) do
        if name ~= recipe and type(r) == "table" and (H.CHANCE[r.diff] or 0) > 0 and r.reagents and r.reagents[item] then return true end
    end
    return (ns.craftCap.Wanted(recipe, ns.api.ItemInfo(item) or recipe, nil, ns.quests.LogEntries())) > 0
end

-- Pure: of a profession's recipes, the ones you don't know and hold the materials for.
--   recipes: { [name] = { item, reagents } } (every recipe of the profession Flow has seen whole)
--   ctx: as H.Uses
-- -> learn = { { recipe, can, cost, skill, buy } } (a trainer teaches them now), ask (how many nobody
--    can judge until a trainer's list is read), wait = { ... } (taught within H.SOON points),
--    asked = { names of those "ask" counts }, sorted (0.35.1049: the step and the diagnostics name them)
function H.ToLearn(recipes, ctx)
    ctx = ctx or {}
    local learn, wait, ask, asked = {}, {}, 0, {}
    for name, r in pairs(recipes or {}) do
        if not (ctx.known and ctx.known[name]) and type(r) == "table" and not r.partial then
            local can, buy = H.Can(r, ctx.have, ctx.vendor)
            if can > 0 then
                local row = ctx.rows and ctx.rows(name) or nil
                local state = H.LearnState(ctx.rank, row, ctx.list, ctx.onGuide and ctx.onGuide(name) or false, ctx.span,
                    ctx.lacks and ctx.lacks(name) or false)
                local e = { recipe = name, can = can, buy = buy, cost = row and row.cost or nil, skill = row and row.skill or nil,
                            reagents = r.reagents, item = r.item }
                if state == "trainer" then learn[#learn + 1] = e
                elseif state == "later" then wait[#wait + 1] = e
                elseif state == "unseen" then ask = ask + 1; asked[#asked + 1] = name end
            end
        end
    end
    local function byCan(a, b)
        if a.can ~= b.can then return a.can > b.can end
        return a.recipe < b.recipe
    end
    table.sort(learn, byCan)
    table.sort(wait, byCan)
    table.sort(asked)
    return learn, ask, wait, asked
end

-- Pure: "Goblin Deviled Clams, Carrion Surprise and 3 more".
function H.NameList(list, max)
    max = max or 2
    local names = {}
    for i = 1, math.min(#list, max) do names[#names + 1] = list[i].recipe end
    local text = table.concat(names, ", ")
    if #list > max then text = text .. string.format(" and %d more", #list - max) end
    return text
end

-- Pure: the verb for a profession's craft step ("Cook 12 Soothing Turtle Bisque").
function H.Verb(prof) return prof == "Cooking" and "Cook" or "Make" end

-- Pure: the words of a "make it from what you hold" step.
function H.MakeText(prof, e, num)
    local about = (e.chance or 1) < 1 and "about " or ""
    return string.format("%s %s %s (%s %d to %s%d)", H.Verb(prof), tostring(num or e.count), tostring(e.recipe), prof, e.from or 0, about, e.to or 0)
end

-- Pure: one use, for /flow held and the diagnostics.
function H.UseText(u, nameOf, money)
    local bits = {}
    if u.known then
        bits[#bits + 1] = "known, " .. (H.COLOUR[u.diff] or "colour not read")
    else
        local how = ({ guide = "not learned; on the levelling guide", known = "the trainer says you know it (open the window)",
                       trainer = "not learned; a trainer teaches it now", later = "not learned; a trainer teaches it soon",
                       far = "not learned; taught much later", greyLikely = "not learned; would be grey (estimate)",
                       nowhere = "not learned; not on the trainer's list", unseen = "not learned; no trainer's list read" })[u.verdict]
        bits[#bits + 1] = how or tostring(u.verdict)
        if u.row and u.row.skill then bits[#bits + 1] = "at skill " .. u.row.skill end
        if u.row and u.row.cost and money then bits[#bits + 1] = tostring(money(u.row.cost)) end
    end
    local can = string.format("can make %d", u.can or 0)
    local buy = {}
    for _, id in ipairs(sortedIds(u.buy)) do buy[#buy + 1] = (nameOf and nameOf(id)) or ns.itemName.Diag(id) end
    if #buy > 0 then can = can .. " with " .. table.concat(buy, ", ") .. " from a vendor" end
    if (u.can or 0) == 0 and u.lack then can = can .. " (no " .. ((nameOf and nameOf(u.lack)) or ns.itemName.Diag(u.lack)) .. ")" end
    return string.format("%s x%d [%s] %s", tostring(u.recipe), u.q or 1, table.concat(bits, ", "), can)
end

-- Pure: what was decided for a material, in a few words (the last column).
H.DECIDED = {
    make = "make them now", trainer = "learn it, then make them", short = "kept: the rest of its materials are missing",
    guide = "the levelling plan decides", later = "kept until you can learn it", known = "open the profession window",
    unseen = "kept for now: a trainer's list will say", colour = "kept: its colour wasn't read",
    grey = "one craft's worth kept, the rest sold or posted", greyLikely = "not kept: sold or posted",
    far = "not kept: sold or posted", nowhere = "not kept: sold or posted",
}

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

local index
function H.Forget() index = nil end

-- Every recipe Flow has seen whole, by material: yours first, then your account's book, then the shared one.
function H.Live()
    if index then return index end
    local mine = {}
    for prof, d in pairs(ns.db and ns.db.crafting or {}) do
        if type(d) == "table" and type(d.recipes) == "table" then mine[prof] = d.recipes end
    end
    local R = ns.recipes
    index = H.Index({ mine, ns.db and ns.db.recipeBook or {}, R and R.Shared and R.Shared() or {} })
    return index
end

local function vendorSells(id)
    local s = ns:Get("itemSource", id)
    return (s and s.vendor) and true or false
end
local function held(id)
    local A, SP = ns.api, ns.skillPlan
    local n = (A and A.Count and A.Count(id)) or 0
    if SP and SP.BankCount then
        local ok, b = pcall(SP.BankCount, id)
        if ok and type(b) == "number" then n = n + b end
    end
    return n
end
H._held = held

-- What the pure parts need for one profession of yours. nil: you don't have it, the game doesn't
-- report its skill, or its window hasn't been read (then nothing here has an opinion).
--   have: in place of bags and bank (the skill plan passes its own stock)
function H.Ctx(prof, have)
    local A, R, RS, D = ns.api, ns.recipes, ns.recipeSources, ns.disposition
    if not (A and R and prof) then return nil end
    local rank, max, unsure = A.Skill(prof)
    if rank == nil or unsure then return nil end
    local known = R:Known(prof)
    if type(known) ~= "table" then return nil end
    local lists = ns.db and ns.db.recipeSources or nil
    local entry = type(lists) == "table" and lists[prof] or nil
    local g = ns:Get("profGuide", prof)
    -- (0.35.1049) A list read before your skill or cap rose is asked for again (RS.Stale); until
    -- then it's the trainer's answer, an empty one too.
    local stale = RS and RS.Stale and RS.Stale(entry, rank, max) or false
    local F = ns.facts
    return {
        prof = prof, rank = rank, known = known,
        list = (not stale) and RS and RS.ListState and RS.ListState(entry) or nil, stale = stale or nil,
        visited = RS and RS.Visited(prof, rank, max) or nil,   -- (26.53.204: you've been to a trainer since, read or not)
        npc = type(entry) == "table" and entry.npc or nil,
        rows = function(name) return RS and RS.Row and RS.Row(prof, name, lists) or nil end,
        onGuide = function(name) return D and D.GuideOf and D.GuideOf(name) == prof end,
        span = H.GreySpan(g and g.steps),
        lacks = function(name) return F and F.ProfNotTaught and F.ProfNotTaught(prof, name, rank) or false end,
        have = have or held, vendor = vendorSells,
    }
end

-- What the keep rule asks (Disposition.lua, "professionMaterial"): H.Opinion for one material and
-- one profession of yours. nil: no opinion.
function H.Use(prof, id)
    local entries = H.Live()[id]
    entries = entries and entries[prof]
    if not entries then return nil end
    -- (26.52.47) What you hold is counted once a material for the answer: the spices and meats of a dozen recipes
    -- are the same few, and each count asks the game about your bags and Flow about your bank.
    local counts = {}
    local ctx = H.Ctx(prof, function(i)
        local n = counts[i]
        if not n then n = held(i); counts[i] = n end
        return n
    end)
    if not ctx then return nil end
    local RS = ns.recipeSources
    return H.Opinion(H.Uses(prof, id, entries, ctx),
        function(name) return RS and RS.LearnHint and RS.LearnHint(prof, name) or nil end, ctx.rank, ctx.npc)
end

-- Every recipe of a profession Flow has seen whole: { [name] = { item, reagents } }.
function H.RecipesOf(prof)
    local out = {}
    local R = ns.recipes
    local books = { ns.db and ns.db.crafting and ns.db.crafting[prof] and ns.db.crafting[prof].recipes or {},
                    ns.db and ns.db.recipeBook and ns.db.recipeBook[prof] or {},
                    R and R.Shared and R.Shared()[prof] or {} }
    for _, book in ipairs(books) do
        for name, r in pairs(type(book) == "table" and book or {}) do
            if out[name] == nil and type(r) == "table" and type(r.reagents) == "table" and next(r.reagents) and not r.partial then
                out[name] = r
            end
        end
    end
    return out
end

-- /flow held and the diagnostics' "held materials".
function H.Lines()
    local A, SP, RS, R = ns.api, ns.skillPlan, ns.recipeSources, ns.recipes
    local out = { "Flow: the materials you hold (bags and bank) and what your professions can do with them" }
    local nameOf = function(id) return SP and SP.ItemName and SP.ItemName(id) or ns.itemName.Diag(id) end
    local money = ns.auction and ns.auction.Money or ns.Money
    -- The trainers' lists: without one, a recipe you haven't learned can't be judged.
    local lists = RS and RS.Lines and RS.Lines(ns.db and ns.db.recipeSources, time()) or {}
    out[#out + 1] = "  trainers' lists read: " .. (#lists > 0 and "" or "none (talk to a profession trainer: Flow reads what it teaches, at what skill and for how much)")
    for _, l in ipairs(lists) do out[#out + 1] = "    " .. l end
    -- What you hold.
    local have, D = {}, ns.disposition
    if D and D.EachBagItem then
        pcall(D.EachBagItem, D, function(_, _, link)
            local id = tonumber(link:match("item:(%d+)"))
            if id and have[id] == nil then have[id] = A.Count(id) or 0 end
        end)
    end
    for id, n in pairs(ns.db and ns.db.bank and ns.db.bank.items or {}) do
        if type(n) == "number" and n > 0 then have[id] = (have[id] or 0) + n end
    end
    local idx = H.Live()
    local PR = ns.professions
    for _, p in ipairs(A.Professions and A.Professions() or {}) do
        local prof = p.name
        local ctx = H.Ctx(prof)
        local known, seenRank = R:Known(prof)
        local nKnown, nAll = 0, 0
        for _ in pairs(known or {}) do nKnown = nKnown + 1 end
        for _ in pairs(H.RecipesOf(prof)) do nAll = nAll + 1 end
        if not ctx then
            if nAll > 0 then
                out[#out + 1] = string.format("  %s: no opinion (%s)", prof, known and "the game doesn't report its skill" or "its window hasn't been read: open it once")
            end
        else
            out[#out + 1] = string.format("  %s %d: %d recipe(s) known (window read at skill %s), %d seen in all; trainer's list: %s%s", prof, ctx.rank, nKnown,
                tostring(seenRank or "?"), nAll, tostring(ctx.list or "not read"),
                ctx.span and string.format("; a recipe is taken to go grey %d points after it's taught (Flow's guide, an estimate)", ctx.span) or "")
            local rows = {}
            for id, n in pairs(have) do
                local entries = idx[id] and idx[id][prof]
                if entries and n > 0 then
                    local uses = H.Uses(prof, id, entries, ctx)
                    local op = H.Opinion(uses, nil, ctx.rank, ctx.npc)
                    local better, whyBetter = ns.betterRecipe.For(prof, id)   -- (26.53.11)
                    local parts = {}
                    for i = 1, math.min(#uses, 3) do parts[#parts + 1] = H.UseText(uses[i], nameOf, money) end
                    if #uses > 3 then parts[#parts + 1] = string.format("+%d more", #uses - 3) end
                    rows[#rows + 1] = { n = n, text = string.format("    %s x%d: %s -> %s", nameOf(id), n, table.concat(parts, " | "),
                        better and string.format("kept for %s: %s", better, whyBetter) or op and (op.drop and ("not kept for " .. prof .. ": sold or posted") or (H.DECIDED[op.verdict] or tostring(op.verdict))) or "no opinion") }
                end
            end
            table.sort(rows, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.text < b.text end)
            for _, r in ipairs(rows) do out[#out + 1] = r.text end
            if #rows == 0 then out[#out + 1] = "    nothing you hold is taken by a recipe Flow has seen" end
            local learn, ask, wait, asked = H.ToLearn(H.RecipesOf(prof), ctx)
            out[#out + 1] = string.format("    you hold the materials for: %d recipe(s) a trainer teaches now%s, %d taught soon, %d nobody can judge until a trainer's list is read%s%s",
                #learn, #learn > 0 and (" (" .. H.NameList(learn, 4) .. ")") or "", #wait, ask,
                #asked > 0 and (" (" .. table.concat(asked, ", ") .. ")") or "", (ctx.stale and "; the list read before was asked for again (your skill or cap rose since)" or "")
                .. (ctx.visited and "; you've been to a trainer since, so the route asks no more" or ""))
        end
    end
    -- A profession you keep materials for and haven't learned.
    if PR and PR.KeepForSet then
        for prof, on in pairs(PR.KeepForSet()) do
            if on and not A.Skill(prof) then
                out[#out + 1] = string.format("  %s: you don't have it; its materials are kept because it's ticked to be kept for (saved as prof.choice, prof.keepFor): what its levelling guide takes up to skill %d, nothing else",
                    prof, ns.keepAmount and ns.keepAmount.LATER_TO or 75)
            end
        end
    end
    -- What the plan made of it.
    local steps = {}
    for _, g in ipairs(SP and SP.lastStops or {}) do
        if g.held then steps[#steps + 1] = string.format("    step: %s%s", tostring(g.text), g.blockedBy and ("  [blocked: " .. g.blockedBy .. "]") or "") end
    end
    out[#out + 1] = "  the plan's steps from what you hold: " .. (#steps > 0 and "" or "none")
    for _, s in ipairs(steps) do out[#out + 1] = s end
    return out
end
ns.commands.held = function()
    local ok, lines = pcall(H.Lines)
    if not ok then ns:Print("held materials: " .. tostring(lines)) return end
    for i, l in ipairs(lines) do if i == 1 then ns:Print((l:gsub("^Flow: ", ""))) else print(l) end end
end

-- Flow Improvements: materials kept for a profession you haven't learned, and what they'd fetch.
-- Pure: the line. n: how many are kept for it alone; worth: copper at the auction house (0: no price seen).
function H.KeptForText(prof, n, worth, money)
    return string.format("You keep %d materials for %s, which you haven't learned%s. If you won't take it up, choose \"Not now\" on %s's button in Flow Professions (/flow profchoice %s off) and Flow sells or posts them.",
        n, prof, (worth or 0) > 0 and string.format(" (about %s at the auction house)", tostring((money or ns.Money)(worth))) or "", prof, prof:lower())
end
H.KEPT_MIN = 20
ns:Register("advisor", "keptForUnlearned", {
    check = function(rest)
        local out = {}
        local PR, A, MT = ns.professions, ns.api, ns.materials
        if not (PR and PR.KeepForSet and A and MT and MT.Holdings) then return out end
        local okH, holdings = (rest and ns.perf.Try or pcall)(MT.Shared or MT.Holdings, rest)
        if not okH then return out end
        for prof, on in pairs(PR.KeepForSet()) do
            if on and not A.Skill(prof) then
                local n, worth = 0, 0
                for _, m in pairs(holdings) do
                    local why = m.why or ""
                    local _, uses = why:gsub("for [%a ]+:", "")
                    if uses == 1 and why:find("for " .. prof .. ":", 1, true) then
                        local have = (m.bags or 0) + (m.bank or 0)
                        local kept = m.keep and math.min(have, m.keep) or have
                        n = n + kept
                        worth = worth + kept * (m.each or 0)
                    end
                end
                if n >= H.KEPT_MIN then
                    out[#out + 1] = { importance = 30, improves = { "Bags" }, text = H.KeptForText(prof, n, worth, ns.auction and ns.auction.Money or nil) }
                end
            end
        end
        return out
    end,
})
