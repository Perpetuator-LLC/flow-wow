-------------------------------------------------------------------------------
-- Flow - Items/CrateSteps.lua
-- A quest that wants crates you fill: get the materials, fill, then deliver (0.35.908).
--
-- "I had the quest 'You're Hired!', which says to turn in 3 Waylaid Crates. And I have the crates, but I
-- don't have the materials to fill them. So it should tell me to get the materials to fill them, and it
-- should not tell me to turn them in until I have all those materials in and they're filled."
--
-- What the game said (the player's snapshot, 0.35.890): the objective is "1/3 Waylaid Crates delivered"; it
-- went from 0 to 1 when they handed in "A Sealed Crate" (a repeatable hand-in at the same NPC); their bags held
-- two crates still to fill ("Waylaid Crate: Journeyman Herbs", "...: Flowering Expert Herbs") and nothing to
-- deliver. Flow's step for the objective stood at the quest's NPC, so the route sent them there to deliver
-- crates they couldn't deliver yet.
--
-- The kind of case: an objective that counts things you make by filling an item you carry with materials.
-- Before each plan (N:Collect), for every quest objective of your log whose words name a family of such
-- items you carry ("Waylaid Crates" and "Waylaid Crate: Journeyman Herbs"), and while you don't carry
-- enough ready to deliver:
--   * each crate still to fill becomes steps: read its label; take its materials out of the bank; or, short
--     of them, "Get 10 Kingsblood for ..." (listed with what you have, off the route until you have them);
--     then "Fill Waylaid Crate: Journeyman Herbs: 10 Kingsblood" (the Flow key does it);
--   * the objective waits for those steps (its deps), so it and the quest's turn-in stay off the route,
--     listed with "first: ...", until the crates are filled. The game's own count still decides when it's done.
-- What a filled crate turns into and is handed in as is learned from the game: at a hand-in, the items it
-- takes (QUEST_PROGRESS's required items) are kept by item number when their name or the quest's shares the
-- family's last word (ns.db.crates.handIn), so a filled crate in your bags counts as ready to deliver.
-------------------------------------------------------------------------------

local _, ns = ...
local CS = {}
ns.crateSteps = CS

ns:OnLoad(function(saved)
    saved.crates = saved.crates or {}
    saved.crates.handIn = saved.crates.handIn or {}   -- [itemID] = { q = questID, name, title }: a game fact, every character's
    saved.crates.families = saved.crates.families or {}   -- [family] = true: crates seen in bags ("Waylaid Crate")
end)

local function lower(s) return type(s) == "string" and s:lower() or "" end

-- The end of a materials step's reason: where they come from (tools/route-check.ps1 reads it).
CS.GET = ": gather them, or buy them at the auction house"

-- Pure: an objective's own words from its step text ("You're Hired!: 1 -> 3 Waylaid Crates delivered" with the
-- title "You're Hired!" -> "1 -> 3 Waylaid Crates delivered"), so a word of the quest's title never counts.
function CS.Words(g)
    local text = type(g) == "table" and type(g.text) == "string" and g.text or ""
    local title = type(g) == "table" and g.title
    if type(title) == "string" and title ~= "" then
        local at = text:find(title .. ": ", 1, true)
        if at then return text:sub(at + #title + 2) end
    end
    return text
end

-- Pure: the families (CR.Family) the objective's words name, among those given: { family, ... }.
function CS.FamiliesIn(words, families)
    local out, w = {}, lower(words)
    for _, f in ipairs(families or {}) do
        if f ~= "" and w:find(lower(f), 1, true) then out[#out + 1] = f end
    end
    return out
end

-- Pure: how many are still to deliver: the step's own count (goal.left), else its "1 -> 3", else 1.
function CS.Left(g)
    if type(g) ~= "table" then return 1 end
    if tonumber(g.left) then return tonumber(g.left) end
    local have, need = CS.Words(g):match("(%d+)%s*%->%s*(%d+)")
    if have then return math.max(0, tonumber(need) - tonumber(have)) end
    return 1
end

-- Pure: the bundle to aim for: the one you're nearest to (bags and bank together, as a share of what it
-- takes), the first on the crate's list on a tie. stock(name) -> bags, bank. -> bundle, bags, bank
function CS.Nearest(bundles, stock)
    local best, bestShare, bags, bank
    for _, b in ipairs(bundles or {}) do
        local inBags, inBank = stock(b.name)
        inBags, inBank = tonumber(inBags) or 0, tonumber(inBank) or 0
        local share = math.min(1, (inBags + inBank) / math.max(1, b.n))
        if not best or share > bestShare then best, bestShare, bags, bank = b, share, inBags, inBank end
    end
    return best, bags, bank
end

local function listOf(bundles, max)
    local parts = {}
    for i, b in ipairs(bundles or {}) do if i <= (max or 5) then parts[#parts + 1] = b.n .. " " .. b.name end end
    if #(bundles or {}) > (max or 5) then parts[#parts + 1] = "..." end
    return table.concat(parts, ", ")
end

-- (26.52.11) Pure: what a crate step keeps for the route (RouteKeep.lua): { id, count, reason }, or nil with no item ID.
function CS.Keeps(matId, bundle, crateName, questTitle)
    if type(matId) ~= "number" or type(bundle) ~= "table" or not tonumber(bundle.n) then return nil end
    return { id = matId, count = tonumber(bundle.n), reason = string.format("to fill %s for %s", tostring(crateName or "a Waylaid Crate"),
        tostring(questTitle or "your quest")) }
end

-- Pure: one crate's steps, last first in `deps`: what the objective waits for.
--   e: a crate of CR.Now ({ id, name, kind, bundles }); stock(name) -> bags, bank, itemID.
--   -> steps, the key the objective waits for
function CS.CrateSteps(e, stock, questTitle)
    local why = string.format("For %s: each one you fill is one to deliver.", questTitle or "your quest")
    if e.kind == "unread" then
        local key = "crate:read:" .. e.id
        return { { key = key, kind = "use", anywhere = true, useItem = e.id, crate = e.id,
            text = "Read the " .. e.name .. "'s label",
            details = { why, "Its label says which materials fill it. Your Flow key reads it." } } }, key
    end
    local fillKey = "crate:fill:" .. e.id
    local fill = { key = fillKey, kind = "use", anywhere = true, useItem = e.id, crate = e.id, details = { why } }
    if #(e.bundles or {}) == 0 then
        fill.text = "Fill " .. e.name
        fill.blockedBy = "Flow can't read what fills it yet: hover over it in your bags to see its list"
        fill.blockedShort = "list not read"
        return { fill }, fillKey
    end
    local b, bags, bank = CS.Nearest(e.bundles, stock)
    fill.text = string.format("Fill %s: %d %s", e.name, b.n, b.name)
    table.insert(fill.details, "It takes one of: " .. listOf(e.bundles) .. ". Your Flow key fills it.")
    local _, _, matId = stock(b.name)
    -- (26.52.11) What fills it is kept while the crate waits (RouteKeep.lua's goal.keeps): Flow Seller sold the 4 Wild
    -- Steelbloom a Journeyman Herbs crate was waiting on, as "crafting material none of your professions use".
    fill.keeps = CS.Keeps(matId, b, e.name, questTitle)
    if bags >= b.n then return { fill }, fillKey end
    if bags + bank >= b.n then
        local key = "crate:bank:" .. e.id
        fill.deps = { key }
        return { { key = key, kind = "merchant", bank = true, crate = e.id, fetch = matId and { [matId] = b.n - bags } or nil,
            text = string.format("Bank: take out %d %s (for %s)", b.n - bags, b.name, e.name),
            details = { why, string.format("%s takes %d %s: %d in your bags, %d in your bank.", e.name, b.n, b.name, bags, bank) } },
            fill }, fillKey
    end
    local key = "crate:mats:" .. e.id
    fill.deps = { key }
    local have = bags + bank
    local mats = CS.Keeps(matId, b, e.name, questTitle)
    -- (0.35.915) Where they come from, in the reason: the step has no place, so the route can't send you
    -- (route-check listed it as "CHECK: other reason"). CS.GET's words also tell route-check it's expected.
    return { { key = key, kind = "collect", anywhere = true, crate = e.id,
        text = string.format("Get %d %s for %s", b.n, b.name, e.name),
        details = { why, "It takes one of: " .. listOf(e.bundles) .. ".", "Gather them, or buy them at the auction house." },
        blockedBy = string.format("you have %d of %d %s%s%s", have, b.n, b.name,
            #e.bundles > 1 and string.format(" (or one of: %s)", listOf((function()
                local others = {}
                for _, o in ipairs(e.bundles) do if o ~= b then others[#others + 1] = o end end
                return others
            end)(), 3)) or "", CS.GET),
        blockedShort = "get materials", keeps = mats },
        fill }, fillKey
end

-- Pure: the plan for one objective.
--   g: the objective's step; crates: CR.Now's entries of its family; ready: how many you carry ready to deliver;
--   stock(name) -> bags, bank, itemID.
--   -> { steps = { goals }, deps = { keys the objective waits for }, left, ready, short = how many crates you lack }
function CS.Plan(g, crates, ready, stock)
    local left = CS.Left(g)
    local plan = { steps = {}, deps = {}, left = left, ready = ready or 0, short = 0 }
    local need = left - (ready or 0)
    if need <= 0 then return plan end
    -- Readiest first: one you can fill now, then from the bank, then the rest; a label to read last.
    local function rank(e)
        if e.kind == "unread" then return 4 end
        if #(e.bundles or {}) == 0 then return 3 end
        local b, bags, bank = CS.Nearest(e.bundles, stock)
        if bags >= b.n then return 0 end
        if bags + bank >= b.n then return 1 end
        return 2
    end
    local list = {}
    for i, e in ipairs(crates or {}) do list[#list + 1] = { e = e, r = rank(e), i = i } end
    table.sort(list, function(a, b) if a.r ~= b.r then return a.r < b.r end return a.i < b.i end)
    for _, it in ipairs(list) do
        if need <= 0 then break end
        local steps, waitKey = CS.CrateSteps(it.e, stock, g.title)
        for _, s in ipairs(steps) do plan.steps[#plan.steps + 1] = s end
        plan.deps[#plan.deps + 1] = waitKey
        need = need - math.max(1, tonumber(it.e.count) or 1)
    end
    plan.short = math.max(0, need)
    return plan
end

-- Pure: what a hand-in took that belongs to a family, by the family's last word ("Crate") in the item's
-- name or the quest's title. took: { { id, name } }; families: { "Waylaid Crate" }. -> { { id, name } }
function CS.Belongs(took, title, families)
    local out = {}
    for _, it in ipairs(took or {}) do
        for _, f in ipairs(families or {}) do
            local noun = lower(f):match("(%w+)%s*$")
            if noun and (lower(it.name):find(noun, 1, true) or lower(title):find(noun, 1, true)) then
                out[#out + 1] = it
                break
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The game
-------------------------------------------------------------------------------

local idOfLink = ns.bagIcons.IdOf

-- bags, bank, itemID of a material, by name.
function CS.Stock(name)
    local CR = ns.crates
    local bags, id = 0, nil
    if CR and CR.HaveOf then bags, id = CR.HaveOf(name) end
    if not id and ns.api and ns.api.ItemInfo then
        local ok, _, link = pcall(ns.api.ItemInfo, name)
        if ok then id = idOfLink(link) end
    end
    local SP = ns.skillPlan
    local bank = (id and SP and SP.BankCount and SP.BankCount(id)) or 0
    return bags or 0, bank, id
end

-- How many of a family you carry ready to deliver: items a hand-in of that family took before.
local function readyOf(family)
    local learned = ns.db and ns.db.crates and ns.db.crates.handIn or {}
    local D = ns.disposition
    local n = 0
    if not (D and D.EachBagItem) then return 0 end
    local noun = lower(family):match("(%w+)%s*$")
    D:EachBagItem(function(bag, slot, link)
        local id = idOfLink(link)
        local rec = id and learned[id]
        if rec and noun and (lower(rec.name):find(noun, 1, true) or lower(rec.title):find(noun, 1, true)) then
            local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
            n = n + ((type(info) == "table" and info.stackCount) or 1)
        end
    end)
    return n
end
CS.ReadyOf = readyOf

local function here()
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if p then return { map = p.map, x = p.x, y = p.y, cont = p.cont, wx = p.wx, wy = p.wy } end
end

local function placed(step)
    step.provider = "crates"
    if step.bank then
        local SP = ns.skillPlan
        local pts, names = {}, nil
        if SP and SP.BankerPoints then pts, names = SP.BankerPoints() end
        step.points, step.npcs = pts or {}, names
        if #step.points == 0 and not step.blockedBy then
            step.blockedBy, step.blockedShort = "Flow doesn't know where a bank is", ns.nav.NO_SPOT
        end
    else
        local p = here()
        step.points = p and { p } or {}
    end
    for _, pt in ipairs(step.points) do
        if pt.wx == nil and pt.map and ns.nav.ToWorld then
            local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
            pt.cont, pt.wx, pt.wy = cont, wx or false, wy
        end
    end
    return step
end

CS.last = {}   -- the last plan's objectives, for the diagnostics

-- Before each plan (Nav.lua N:Collect): the crate steps, and the objectives wait for them.
function CS.Apply(list)
    local CR = ns.crates
    if not (CR and CR.Cached) then return end
    local wanted, last = {}, {}
    local crates = CR.Cached()
    -- The families of crates you carry, and of any you've carried (kept: once they're all filled, the hand-in
    -- that counts them is still read and learned).
    local known = ns.db.crates and ns.db.crates.families or {}
    local families, seenFamily = {}, {}
    for _, e in ipairs(crates) do
        if (e.kind == "fill" or e.kind == "unread") and e.family and not seenFamily[e.family] then
            seenFamily[e.family] = true
            families[#families + 1] = e.family
            known[e.family] = true
        end
    end
    for f in pairs(known) do
        if not seenFamily[f] then seenFamily[f] = true; families[#families + 1] = f end
    end
    if #families == 0 then CR.wanted = wanted; CS.last = last return end
    local present = {}
    for _, g in ipairs(list) do if type(g.key) == "string" then present[g.key] = true end end
    local added = {}
    -- (26.51.10) How many crates each quest still wants, for CrateValue.lua: the cheapest crates are kept for it and
    -- the rest sold empty, so the quest plans for the ones kept (CV.QuestCrates).
    local CV, needSeen, needChanged = ns.crateValue, {}, false
    for _, g in ipairs(list) do
        if type(g.key) == "string" and g.key:match("^%d+:%d+$") and not g.helping then
            local fams = CS.FamiliesIn(CS.Words(g), families)
            if #fams > 0 then
                local family = fams[1]
                wanted[lower(family)] = g.title or true
                local ready = readyOf(family)
                if CV and CV.SetQuestNeed then
                    needSeen[lower(family)] = true
                    if CV.SetQuestNeed(family, CS.Left(g) - ready, g.title) then
                        needChanged = true
                        CR.Forget()
                        crates = CR.Cached()
                    end
                end
                local mine = {}
                for _, e in ipairs(crates) do if e.family == family and (e.kind == "fill" or e.kind == "unread") then mine[#mine + 1] = e end end
                if CV and CV.QuestCrates then mine = CV.QuestCrates(mine, CS.Left(g) - ready) end
                CS.Confirm(family, CS.Left(g))
                local plan = CS.Plan(g, mine, ready, CS.Stock)
                last[#last + 1] = { text = g.text, title = g.title, family = family, plan = plan }
                if #plan.deps > 0 then
                    local deps = {}
                    for _, d in ipairs(g.deps or {}) do deps[#deps + 1] = d end
                    for _, d in ipairs(plan.deps) do deps[#deps + 1] = d end
                    g.deps = deps
                    g.details = g.details or {}
                    table.insert(g.details, 1, string.format("Fill your %ss first: each one filled is one to deliver.", family))
                    if plan.short > 0 then
                        table.insert(g.details, 2, string.format("You carry %d fewer %ss than it asks for: more turn up as loot.", plan.short, family))
                    end
                end
                for _, s in ipairs(plan.steps) do
                    if not present[s.key] and not added[s.key] then
                        added[s.key] = true
                        s.because = string.format("Your quest %s counts the crates you fill.", tostring(g.title or "in your log"))
                        list[#list + 1] = placed(s)
                    end
                end
            end
        end
    end
    CR.wanted, CS.last = wanted, last
    -- (26.51.10) A quest done or dropped wants no crates: they're sold again. The bag marks follow either change.
    if CV and CV.KeepOnly and CV.KeepOnly(needSeen) then needChanged = true end
    if needChanged then
        CR.Forget()
        if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
    end
    -- What to watch in your bags for a re-plan: the crates and the materials their steps name.
    local watch = {}
    for _, l in ipairs(last) do
        for _, s in ipairs(l.plan.steps) do
            for _, e in ipairs(crates) do
                if e.id == s.crate then
                    watch[e.name] = true
                    for _, b in ipairs(e.bundles or {}) do watch[b.name] = true end
                end
            end
        end
    end
    CS.watch = watch
end

-- Pure: a signature of what you carry of the crates and the watched materials, so a re-plan happens only when
-- one of them changes (a crate filled or read, materials looted or taken out of the bank).
--   items: { { name, count } }; watch: { [name] = true }; kindOf(name) -> a crate kind or nil.
function CS.Signature(items, watch, kindOf)
    local by = {}
    for _, it in ipairs(items or {}) do
        if (watch and watch[it.name]) or kindOf(it.name) then by[it.name] = (by[it.name] or 0) + (it.count or 1) end
    end
    local keys = {}
    for k in pairs(by) do keys[#keys + 1] = k end
    table.sort(keys)
    for i, k in ipairs(keys) do keys[i] = k .. "=" .. by[k] end
    return table.concat(keys, ";")
end

local lastSig
ns:On("BAG_UPDATE_DELAYED", function()
    local CR, D = ns.crates, ns.disposition
    if not (CR and next(CR.wanted or {}) and D and D.EachBagItem) then return end
    local items = {}
    D:EachBagItem(function(bag, slot, link)
        local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
        items[#items + 1] = { name = link:match("%[(.-)%]"), count = (type(info) == "table" and info.stackCount) or 1 }
    end)
    local sig = CS.Signature(items, CS.watch, CR.Kind)
    if sig == lastSig then return end
    local first = lastSig == nil
    lastSig = sig
    if first then return end
    CR.Forget()
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("crates or their materials in your bags") end
end)

-- For the diagnostics (Crates.lua's section).
function CS.Lines()
    local out = {}
    for _, l in ipairs(CS.last or {}) do
        local p = l.plan
        out[#out + 1] = string.format("  quest step %s: %d to deliver, %d ready in your bags%s", tostring(l.text), p.left, p.ready,
            p.short > 0 and string.format(", %d more %s(s) than you carry", p.short, l.family) or "")
        for _, s in ipairs(p.steps) do
            out[#out + 1] = string.format("    %s [%s]%s", s.text, s.key, s.blockedBy and (" - " .. s.blockedBy) or "")
        end
        if #p.deps == 0 then out[#out + 1] = "    nothing to fill first: the step stands" end
    end
    local learned = ns.db and ns.db.crates and ns.db.crates.handIn or {}
    local ids = {}
    for id in pairs(learned) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local r = learned[id]
        out[#out + 1] = string.format("  handed in for %s [%s]: %s [%d]", tostring(r.title), tostring(r.q), tostring(r.name), id)
    end
    return out
end

-- Learning what a hand-in takes: the quest window's required items, then the quest that was handed in.
local pending
ns:On("QUEST_PROGRESS", function()
    local took = {}
    local n = GetNumQuestItems and tonumber((select(2, pcall(GetNumQuestItems)))) or 0
    for i = 1, n do
        local okN, name = pcall(GetQuestItemInfo, "required", i)
        local okL, link = pcall(GetQuestItemLink, "required", i)
        local id = okL and idOfLink(link) or nil
        if id and okN and type(name) == "string" then took[#took + 1] = { id = id, name = name } end
    end
    local okT, title = pcall(GetTitleText)
    pending = #took > 0 and { took = took, title = okT and title or nil, at = GetTime() } or nil
end)

ns:On("QUEST_TURNED_IN", function(questID)
    local p = pending
    pending = nil
    if not (p and GetTime() - p.at < 300) then return end
    local CR = ns.crates
    local families = {}
    for f in pairs(CR and CR.wanted or {}) do families[#families + 1] = f end
    for f in pairs(ns.db.crates and ns.db.crates.families or {}) do families[#families + 1] = f end
    for _, e in ipairs(CR and CR.Cached and CR.Cached() or {}) do if e.family then families[#families + 1] = e.family end end
    local names = {}
    for _, it in ipairs(p.took) do names[#names + 1] = it.name .. " [" .. it.id .. "]" end
    ns:Log("quests", string.format("hand-in %s [%s] took: %s", tostring(p.title), tostring(questID), table.concat(names, ", ")))
    -- Kept only once the game counts it: the objective's count must go up after this hand-in (CS.Confirm, at
    -- the next plan), so a hand-in that only shares a word ("Crate With Holes") is never taken for a crate.
    local items = CS.Belongs(p.took, p.title, families)
    if #items > 0 then
        local left = {}
        for _, l in ipairs(CS.last or {}) do left[lower(l.family)] = l.plan.left end
        CS.toConfirm = { items = items, title = p.title, q = questID, at = GetTime(), left = left }
    end
    if CR and CR.Forget then CR.Forget() end
end)

-- Pure: whether a hand-in waiting to be confirmed counted for the family: its objective now has fewer to go.
--   pend: CS.toConfirm; family; leftNow: the objective's count still to deliver. -> true when it did
function CS.Counted(pend, family, leftNow)
    local before = type(pend) == "table" and pend.left and pend.left[lower(family)]
    return before ~= nil and tonumber(leftNow) ~= nil and leftNow < before
end

-- At a plan: a hand-in the game counted toward a family's objective is learned (ns.db.crates.handIn).
function CS.Confirm(family, leftNow)
    local pend = CS.toConfirm
    if not pend then return end
    if GetTime() - pend.at > 120 then CS.toConfirm = nil return end
    if not CS.Counted(pend, family, leftNow) then return end
    CS.toConfirm = nil
    local learned = ns.db.crates and ns.db.crates.handIn
    if not learned then return end
    for _, it in ipairs(pend.items) do
        if not learned[it.id] then
            learned[it.id] = { q = pend.q, name = it.name, title = pend.title }
            ns:Log("quests", string.format("learned: %s counts for %ss delivered (handed in for %s)", it.name, family, tostring(pend.title)))
        end
    end
end
