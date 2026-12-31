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
-- (26.53.119) With enough filled ones in your bags (FilledCrates.lua knows them) nothing is asked for: the objective says
-- what to do, "hand in 2 sealed crates to Dokimi", and the quest's own turn-in comes after it at the same visit.
-- What a hand-in takes is learned from the game: the items it takes (QUEST_PROGRESS's required items) are kept by item
-- number when their name or the quest's shares the family's last word (ns.db.crates.handIn), once the quest's count went up
-- after it; one that didn't move the count is kept too (notFor), and no longer taken for a filled crate.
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
    if type(g) == "table" and g.logWords then return g.logWords end   -- (its text says what to do by now: CS.Apply)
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
-- takes), on a tie the cheapest to buy (cheapest: the crate's e.fill.bundle, 26.53.122), else the first on the crate's
-- list. stock(name) -> bags, bank. -> bundle, bags, bank
function CS.Nearest(bundles, stock, cheapest)
    local best, bestShare, bags, bank
    for _, b in ipairs(bundles or {}) do
        local inBags, inBank = stock(b.name)
        inBags, inBank = tonumber(inBags) or 0, tonumber(inBank) or 0
        local share = math.min(1, (inBags + inBank) / math.max(1, b.n))
        if not best or share > bestShare or share == bestShare and b == cheapest then best, bestShare, bags, bank = b, share, inBags, inBank end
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
--   e: a crate of CR.Now ({ id, name, kind, bundles }); stock(name) -> bags, bank, itemID, and (CrateShare.lua) the words
--   for what more you have that something else counts on, and how many that counts on.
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
    local b, bags, bank = CS.Nearest(e.bundles, stock, e.fill and e.fill.bundle)
    fill.text = string.format("Fill %s: %d %s", e.name, b.n, b.name)
    table.insert(fill.details, "It takes one of: " .. listOf(e.bundles) .. ". Your Flow key fills it.")
    local _, _, matId, more, held = stock(b.name)
    if more then table.insert(fill.details, string.format("Of your %s, %s: Flow doesn't count those for the crate.", b.name, more)) end
    -- (26.52.11) What fills it is kept while the crate waits (RouteKeep.lua's goal.keeps): Flow Seller sold the 4 Wild
    -- Steelbloom a Journeyman Herbs crate was waiting on, as "crafting material none of your professions use".
    fill.keeps = CS.Keeps(matId, b, e.name, questTitle)
    -- (The crate's and the other's: Flow Seller keeps the larger of two wants of one thing, and here both are wanted.)
    if fill.keeps and more then fill.keeps.count = fill.keeps.count + held end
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
    local mats = fill.keeps
    -- (0.35.915) Where they come from, in the reason: the step has no place, so the route can't send you
    -- (route-check listed it as "CHECK: other reason"). CS.GET's words also tell route-check it's expected.
    return { { key = key, kind = "collect", anywhere = true, crate = e.id,
        text = string.format("Get %d %s for %s", b.n, b.name, e.name),
        details = { why, "It takes one of: " .. listOf(e.bundles) .. ".", "Gather them, or buy them at the auction house.",
            more and string.format("You have %d to spare: %s.", have, more) or nil },
        blockedBy = string.format("you have %d of %d %s%s%s%s", have, b.n, b.name, more and (" to spare, " .. more) or "",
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
        local b, bags, bank = CS.Nearest(e.bundles, stock, e.fill and e.fill.bundle)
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
    id = id or ns.crateShare.IdOf(name)
    local SP = ns.skillPlan
    local bank = (id and SP and SP.BankCount and SP.BankCount(id)) or 0
    return bags or 0, bank, id
end

-- How many of a family you carry ready to deliver, and which (FilledCrates.lua says what a filled one is).
function CS.ReadyOf(family) return ns.filledCrates.Ready(family) end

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

CS.Placed = placed   -- (Quests/Writs.lua's steps are placed the same way)

CS.last = {}   -- the last plan's objectives, for the diagnostics

-- Before each plan (Nav.lua N:Collect): the crate steps, and the objectives wait for them.
function CS.Apply(list)
    local CR = ns.crates
    if not (CR and CR.Cached) then return end
    local wanted, last = {}, {}
    ns.crateShare.steps = ns.crateShare.Kept(list)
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
    CS.ConfirmNow()
    local FC = ns.filledCrates
    for _, f in ipairs(FC.Families()) do if not seenFamily[f] then seenFamily[f] = true; families[#families + 1] = f end end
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
                local ready, filled = CS.ReadyOf(family)
                -- (Enough of them filled: the rest are filled for no quest.)
                if CS.Left(g) > ready then wanted[lower(family)] = g.title or true end
                local npc = g.npcs and g.npcs[1] or nil
                FC.NoteNpc(tonumber(g.key:match("^(%d+)")), npc)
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
                local plan = CS.Plan(g, mine, ready, ns.crateShare.Stock)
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
                -- (26.53.119) Something to hand in: the step says so, in place of the log's "1 -> 3 Waylaid Crates delivered".
                if ready > 0 then
                    local lines
                    g.logWords, g.area = CS.Words(g), nil   -- (one person to go to, no area to search)
                    g.text, lines = FC.Step({ title = g.title, list = filled, n = math.min(ready, plan.left), family = family, npc = npc,
                        called = CS.CalledOf(filled), auto = ns.autoTurnIn.TurnInOn() })
                    g.details = g.details or {}
                    for i, l in ipairs(lines) do table.insert(g.details, i, l) end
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
    -- (26.53.119) Nor stands the reason a filled one is kept, once the quest's count or who takes it is another.
    local stamp = FC.Stamp()
    if CS.stamp ~= stamp then CS.stamp, needChanged = stamp, true end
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
    if not (CR and #CS.last > 0 and D and D.EachBagItem) then return end
    local items = {}
    D:EachBagItem(function(bag, slot, link)
        local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
        items[#items + 1] = { name = link:match("%[(.-)%]"), count = (type(info) == "table" and info.stackCount) or 1 }
    end)
    -- (A filled one may come a moment after the crate went: it counts as a change of its own.)
    local FC, nouns = ns.filledCrates, {}
    for _, l in ipairs(CS.last) do nouns[#nouns + 1] = FC.Noun(l.family) end
    local sig = CS.Signature(items, CS.watch, function(name)
        for _, noun in ipairs(nouns) do if FC.Named(name, noun) then return true end end
        return CR.Kind(name)
    end)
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
    local pend = CS.toConfirm
    if pend then out[#out + 1] = string.format("  %d hand-in(s) of %s: waiting for the quest's count to go up", pend.n or 1, tostring(pend.title)) end
    for _, l in ipairs(CS.last or {}) do
        local p = l.plan
        out[#out + 1] = string.format("  quest step %s: %d to deliver, %d ready in your bags%s", tostring(l.text), p.left, p.ready,
            p.short > 0 and string.format(", %d more %s(s) than you carry", p.short, l.family) or "")
        for _, s in ipairs(p.steps) do
            out[#out + 1] = string.format("    %s [%s]%s", s.text, s.key, s.blockedBy and (" - " .. s.blockedBy) or "")
        end
        if #p.deps == 0 then out[#out + 1] = "    nothing to fill first: the step stands" end
    end
    for _, l in ipairs(ns.filledCrates.Lines()) do out[#out + 1] = l end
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
    if #took == 0 then pending = nil return end
    -- What your quests want of each family before it, from the log itself: the route may be one without them.
    local left, q = {}, {}
    for _, w in ipairs(ns.filledCrates.Wants(true)) do
        local f = lower(w.family)
        if w.left > 0 and not left[f] then left[f], q[f] = w.left, w.q end
    end
    pending = { took = took, title = okT and title or nil, at = GetTime(), left = left, wants = q }
end)

ns:On("QUEST_TURNED_IN", function(questID)
    local p = pending
    pending = nil
    if not (p and GetTime() - p.at < 300) then return end
    local CR = ns.crates
    local names = {}
    for _, it in ipairs(p.took) do names[#names + 1] = it.name .. " [" .. it.id .. "]" end
    ns:Log("quests", string.format("hand-in %s [%s] took: %s", tostring(p.title), tostring(questID), table.concat(names, ", ")))
    -- Kept only once the game counts it: the objective's count must go up after this hand-in (CS.ConfirmNow, at
    -- the next plan), so a hand-in that only shares a word ("Crate With Holes") is never taken for a crate.
    local items = CS.Belongs(p.took, p.title, ns.filledCrates.Families())
    if #items > 0 then CS.toConfirm = CS.Pend(CS.toConfirm, items, p, questID, GetTime()) end
    if CR and CR.Forget then CR.Forget() end
end)

-- Pure: a hand-in waiting to be confirmed, added to those already waiting (two crates handed in before the next plan).
function CS.Pend(pend, items, p, questID, at)
    if not (pend and at - pend.at < 120) then pend = { items = {}, n = 0, left = p.left or {}, wants = p.wants or {} } end
    for _, it in ipairs(items) do pend.items[#pend.items + 1] = { id = it.id, name = it.name, title = p.title, q = questID } end
    pend.n, pend.title, pend.at = pend.n + 1, p.title, at
    return pend
end

-- Pure: whether the hand-ins waiting to be confirmed counted for the family: its objective now has as many fewer to go.
--   pend: CS.toConfirm; family; leftNow: the objective's count still to deliver. -> true when they did
function CS.Counted(pend, family, leftNow)
    local before = type(pend) == "table" and pend.left and pend.left[lower(family)]
    return before ~= nil and tonumber(leftNow) ~= nil and leftNow <= before - (pend.n or 1)
end

-- What the hand-in was called, as learned from one of yours. list: FC.Ready's
function CS.CalledOf(list)
    local learned = ns.db.crates and ns.db.crates.handIn or {}
    for _, e in ipairs(list or {}) do if learned[e.id] and learned[e.id].title then return learned[e.id].title end end
    return nil
end

-- At a plan: a hand-in the game counted toward a family's objective is learned (ns.db.crates.handIn), one it didn't is
-- too (notFor), CS.SETTLE s after it: the count had its time.
CS.SETTLE = 10
function CS.ConfirmNow()
    local pend = CS.toConfirm
    if not pend then return end
    for f, q in pairs(pend.wants) do
        local family
        for _, name in ipairs(ns.filledCrates.Families()) do if lower(name) == f then family = name end end
        if family and CS.Confirm(family, ns.filledCrates.LeftFor(q, family)) then return end
    end
    if GetTime() - pend.at > 120 then CS.toConfirm = nil end
end
function CS.Confirm(family, leftNow)
    local pend, c = CS.toConfirm, ns.db.crates
    if not (pend and c and c.handIn and tonumber(leftNow)) then return false end
    local before = pend.left[lower(family)]
    if CS.Counted(pend, family, leftNow) then
        for _, it in ipairs(pend.items) do
            if c.notFor then c.notFor[it.id] = nil end
            if not c.handIn[it.id] then
                c.handIn[it.id] = { q = it.q, name = it.name, title = it.title }
                ns:Log("quests", string.format("learned: %s counts for %ss delivered (handed in for %s)", it.name, family, tostring(it.title)))
            end
        end
    elseif leftNow == before and GetTime() - pend.at >= CS.SETTLE then
        for _, it in ipairs(pend.items) do
            if c.notFor and not c.handIn[it.id] and ns.filledCrates.Named(it.name, ns.filledCrates.Noun(family)) then
                c.notFor[it.id] = it.name
                ns:Log("quests", string.format("learned: %s doesn't count for %ss delivered", it.name, family))
            end
        end
    else
        return false   -- (not yet, or some of them did: which can't be told)
    end
    CS.toConfirm = nil
    ns.crates.Forget()
    ns.disposition:Invalidate()
    return true
end
