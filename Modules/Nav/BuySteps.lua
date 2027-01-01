-------------------------------------------------------------------------------
-- Flow - Nav/BuySteps.lua
-- What a step has you buy, said once, in one field (26.52.30).
--
-- "flow is telling me to go buy 9 things, I get to the AH in TB and Flow
-- Auctions has no clue what to buy, these things are supposed to be in sync."
--
-- The step was "Buy 9 Rockscale Cod (Well Fed ...)". Flow Auctions took its
-- list from steps of kind "buy" whose words read "Buy N X at the auction
-- house"; this one had another kind (the kind picks the map's icon and how
-- the step is planned) and other words, so it was left out without a word.
--
-- Now whoever makes a step that buys something sets goal.buys:
--   { item  = item ID,
--     name  = its name,
--     need  = how many are still missing by the maker's own count (before your
--             mailbox and what's on its way by mail are taken off: that's here),
--     price = copper each (nil: not known),
--     from  = "ah" or "vendor",
--     bank  = "counted" (need is already less what your bank holds), "add" (your
--             bank's count comes off too: a quest counts only your bags), nil (the
--             bank doesn't matter),
--     same  = a name shared by makers that count the same shortfall (the skill
--             plan and the crafting plan): their needs aren't added up,
--     profs = the professions it's for ({ name, ... }), when a vendor and the
--             auction house will both do: Nav/BuyWays.lua weighs the two and
--             makes one step of them (26.53.129); learn: a recipe's skill,
--     words = fn(n, cost) -> the step's text for n of them }
-- and everything reads that: Flow Auctions' list (Trader.lua T.RouteNeeds), the
-- step's own count, its tooltip and the checks. Never the words, the kind or the key.
--
-- Before each plan (Nav.lua N:Collect, BS.Apply), each auction step is set
-- against what you've bought already: some of it in your mailbox or on its
-- way, the step asks for the rest; all of it, the step becomes "Take 9
-- Rockscale Cod out of your mailbox", at a mailbox, with the same key (so what
-- waits for it, and its place on the route, stay). A quest's step goes by itself
-- when you hold enough (QuestBuy.lua): BS.QuestMail makes its mailbox step.
--
-- It catches itself: a step that looks like a purchase with no field, and an
-- auction step with no row when the auction house opens, go on Flow's problems
-- list (BS.LooksBought, BS.Check).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local BS = {}
ns.buySteps = BS

BS.MAIL_ICON = "Interface\\Icons\\INV_Letter_15"
BS.MAIL_POINTS = 20       -- mailboxes given to the planner, nearest first
BS.QUEST_DETOUR = 1500    -- yards out of your way a quest's bought material is worth

-- Pure but for the names it asks: what a step has you buy, or nil. QuestBuy.lua's steps carry it as item, questLeft,
-- qty and cost (their own fields, set by that maker); any other step in goal.buys.
function BS.FieldOf(g)
    if type(g) ~= "table" then return nil end
    if type(g.buys) == "table" then return tonumber(g.buys.item) and g.buys or nil end
    if tonumber(g.questLeft) and tonumber(g.item) and type(g.key) == "string" and g.key:find("^qbuy:") then
        local qty = tonumber(g.qty) or g.questLeft
        local name = BS.NameOf(g.item)
        return { item = tonumber(g.item), name = name, need = g.questLeft, from = "ah", bank = "add",
                 price = (g.cost and qty > 0) and g.cost / qty or nil,
                 words = function(n, cost)
                     return ns.skillPlan.AuctionText(n, name, cost or 0, ns.auction and ns.auction.Money) .. (g.title and (": " .. g.title) or "")
                 end }
    end
    return nil
end
-- An item's name as a step says it, behind its number (Items/ItemName.lua).
function BS.NameOf(id) return ns.itemName.InStep(id, true) end

-- Pure: does a step look like a purchase though it says nothing of what it buys? For the checks only: nothing
-- is bought or listed by this guess. (A quest's own objective or a party member's step may start with "Buy".)
function BS.LooksBought(g)
    if type(g) ~= "table" or type(g.key) ~= "string" or g.parts or BS.FieldOf(g) then return false end   -- (parts: several in one, each says its own)
    local k = g.key
    if k:find("^%d") or k:find("^pickup:") or k:find("^party:") or k:find("^user:") then return false end
    if g.kind == "buy" or k:find("^buy:") or k:find(":buy:", 1, true) or k:find("^qbuy:") or k:find("^craftbuy:") then return true end
    return type(g.text) == "string" and g.text:find("^Buy ") ~= nil
end

-- Pure: the auction steps of a list, by item, each item once, with what's left to buy of it.
--   extraOf(id, name, quest) -> what you hold that the steps' counts don't know of (your mailbox, what's on
--   its way; quest: your bank too), and its parts { bags, bank, mail, coming } (Trader.lua T.ExtraOf)
-- -> { { id, name, price, need, left, held, parts, texts, steps = { { g, f, need, left } } } }, in the list's order
-- Two steps for one item add up, unless they count the same shortfall (f.same). What you hold is counted once:
-- each step took your bags off its own need, so with two of them the bags are put back once.
-- from: "vendor" for the steps that buy at one (26.53.92, VendorBuy.lua); nil: the auction house's.
function BS.Merge(goals, extraOf, from)
    from = from or "ah"
    local out, byId, seen = {}, {}, {}
    for _, g in ipairs(goals or {}) do
        local f = BS.FieldOf(g)
        local need = f and tonumber(f.need) or 0
        if f and f.from == from and need > 0 and not (g.key and seen[g.key]) then
            if g.key then seen[g.key] = true end
            local it = byId[f.item]
            if not it then
                it = { id = f.item, name = f.name or ns.itemName.InStep(f.item, true), steps = {}, groups = {}, texts = {} }
                byId[f.item] = it
                out[#out + 1] = it
            end
            it.price = it.price or f.price
            local group
            for _, x in ipairs(it.groups) do if f.same and x.same == f.same then group = x end end
            if not group then
                group = { same = f.same, need = 0, bank = f.bank }
                it.groups[#it.groups + 1] = group
            end
            group.need = math.max(group.need, need)
            it.steps[#it.steps + 1] = { g = g, f = f, need = need, group = group }
            it.texts[#it.texts + 1] = g.text
        end
    end
    for _, it in ipairs(out) do
        local need, counted, add = 0, 0, false
        for _, x in ipairs(it.groups) do
            need = need + x.need
            if x.bank == "counted" then counted = counted + 1 elseif x.bank == "add" then add = true end
        end
        local held, parts = 0, nil
        if extraOf then held, parts = extraOf(it.id, it.name, add and counted == 0) end
        held = math.max(0, tonumber(held) or 0)
        local twice = (#it.groups - 1) * (parts and parts.bags or 0) + math.max(0, counted - 1) * (parts and parts.bank or 0)
        it.need, it.held, it.parts = need + twice, held, parts
        it.left = math.max(0, it.need - held)
        -- Which step still lacks what: the first in the list is covered first.
        local cover = need - it.left
        for i, x in ipairs(it.groups) do
            local c = (i == #it.groups) and cover or math.max(0, math.min(x.need, cover))
            x.left = math.max(0, x.need - c)
            cover = cover - c
        end
        for _, s in ipairs(it.steps) do s.left = math.max(0, s.need - math.max(0, s.group.need - s.group.left)) + math.max(0, s.group.left - s.group.need) end
    end
    return out
end

-- Pure: the words for what's in the mailbox.
function BS.MailText(n, name) return string.format("Take %d %s out of your mailbox", n or 1, tostring(name)) end

-- A step's copy with some of its fields changed (the maker may keep its own and hand it in again: never changed in place).
local function with(g, changes, without)
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    for k, v in pairs(changes) do c[k] = v end
    for _, k in ipairs(without or {}) do c[k] = nil end
    return c
end
-- Pure: a buy step whose whole need is in the mail: the same step (its key, its weight, what waits for it), at a mailbox.
function BS.MailStep(g, f, points)
    local pts = points or {}
    return with(g, {
        kind = "merchant", mailbox = true, icon = BS.MAIL_ICON, points = pts,
        text = BS.MailText(f.need, f.name),
        details = { (f.need == 1 and "It's" or "They're") .. " in your mail already (bought, or sent to you): nothing left to buy.",
                    "The step it was for: " .. tostring(g.text or "") .. "." },
    }, #pts > 0 and { "cost", "qty", "npcs", "blockedBy", "blockedShort", "anywhere" } or { "cost", "qty", "npcs", "blockedShort", "anywhere" })
end

-- Pure: the list with each auction step set against what you hold by mail. hidden: { [key] = true }: steps you skipped
-- take nothing. points(): where mailboxes are (asked only when one is needed).
-- -> { [index] = the step in its place }, how many changed
function BS.Plan(list, extraOf, hidden, points)
    local at, open = {}, {}
    for i, g in ipairs(list or {}) do
        if BS.FieldOf(g) and not (hidden and hidden[g.key]) then at[g] = i; open[#open + 1] = g end
    end
    local swap, n = {}, 0
    for _, it in ipairs(BS.Merge(open, extraOf)) do
        for _, s in ipairs(it.steps) do
            local g, f = s.g, s.f
            local new
            if s.left <= 0 then
                local pts = points and points() or {}
                new = BS.MailStep(g, f, pts)
                if #pts == 0 then new.blockedBy = "Flow doesn't know where a mailbox is yet: open one once" end
            elseif s.left ~= s.need and f.words then
                local cost = f.price and math.ceil(f.price * s.left) or nil
                new = with(g, { text = f.words(s.left, cost), qty = s.left, cost = cost })
            end
            if new then swap[at[g]] = new; n = n + 1 end
        end
    end
    return swap, n
end

-- Pure: the mailbox steps for quests' materials you've bought. quests: QuestBuy.lua's QB.Log rows ({ title, level,
-- objectives = { { itemId, name, left } } }); mailOf(id, name) -> how many are in the mail. -> { steps }
function BS.QuestMail(quests, mailOf, points)
    local out, byId = {}, {}
    for _, q in ipairs(quests or {}) do
        for _, o in ipairs(q.objectives or {}) do
            local n = o.itemId and (o.left or 0) > 0 and mailOf(o.itemId, o.name) or 0
            if n > 0 and not byId[o.itemId] then
                n = math.min(n, o.left)
                byId[o.itemId] = true
                out[#out + 1] = {
                    key = "mail:" .. o.itemId, provider = "questbuy", kind = "merchant", mailbox = true, icon = BS.MAIL_ICON,
                    optional = true, detour = BS.QUEST_DETOUR, weight = 1, points = points, item = o.itemId, title = q.title, level = q.level,
                    mailN = n,   -- (RareDrops.lua counts them for one trip)
                    text = BS.MailText(n, o.name or BS.NameOf(o.itemId)) .. (q.title and (": " .. q.title) or ""),
                    because = string.format("Your quest %s asks for it, and it's in your mail.", tostring(q.title or "in your log")),
                    details = { "Quest: " .. tostring(q.title or "?"), "You bought or were sent them: they're in your mail, and the quest counts them once they're in your bags." },
                }
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

-- The mailboxes Flow knows (yours, and those other players shared), nearest first, on this continent.
function BS.Mailboxes()
    local N, P = ns.nav, ns.places
    local me = N and N.PlayerPos and N:PlayerPos()
    if not (me and me.wx) then return {} end
    local out, seen = {}, {}
    local shared = P and P.Shared and P.Shared() or {}
    for _, list in ipairs({ ns.db.mailboxes or {}, shared.mailboxes or {} }) do
        for _, m in ipairs(list) do
            local ok, cont, wx, wy = pcall(N.ToWorld, N, m.map, m.x, m.y)
            local spot = ok and wx and (math.floor(wx / 20) .. ":" .. math.floor(wy / 20))
            if spot and cont == me.cont and not seen[spot] then
                seen[spot] = true
                out[#out + 1] = { map = m.map, x = m.x, y = m.y, cont = cont, wx = wx, wy = wy, d = (wx - me.wx) ^ 2 + (wy - me.wy) ^ 2 }
            end
        end
    end
    table.sort(out, function(a, b) return a.d < b.d end)
    for i = #out, BS.MAIL_POINTS + 1, -1 do out[i] = nil end
    for _, p in ipairs(out) do p.d = nil end
    return out
end

local noted = {}
-- A step that looks like a purchase and doesn't say what it buys: a problem, once a session for each maker.
local function noteMissing(g)
    local id = tostring(g.provider) .. ":" .. g.key:gsub("%d+", "N")
    if noted[id] or (ns.tests and ns.tests.running) then return end
    noted[id] = true
    local BL = ns.buyLog
    if BL and BL.Problem then BL.Problem("buy step", string.format("%s (from %s) doesn't say what it buys (goal.buys)", g.key, tostring(g.provider))) end
end

-- (26.53.92) A vendor's step says what was missing when it was made. How many of it you carried when the route took it
-- in, by its goal.buys, so that what you've bought since comes off at once.
BS.had = setmetatable({}, { __mode = "k" })
local function noteBags(list)
    for _, g in ipairs(list) do
        local f = BS.FieldOf(g)
        if f and f.from == "vendor" and BS.had[f] == nil then BS.had[f] = A.Count(f.item) end
    end
end
function BS.NoteBags(goals) for _, g in ipairs(goals) do if g.parts then noteBags(g.parts) end end end
function BS.Gained(f)
    local had = BS.had[f]
    return had and math.max(0, A.Count(f.item) - had) or 0
end

BS.last = {}   -- the last plan's changed steps, for the diagnostics
-- Before each plan (Nav.lua N:Collect).
function BS.Apply(list)
    if type(list) ~= "table" then return 0 end
    for _, g in ipairs(list) do if BS.LooksBought(g) then noteMissing(g) end end
    ns.buyWays.Apply(list)   -- (a vendor or the auction house, one step a thing)
    noteBags(list)
    local T, BL, QB = ns.trader, ns.buyLog, ns.questBuy
    local pts
    local function points()
        pts = pts or BS.Mailboxes()
        return pts
    end
    local swap, n = BS.Plan(list, T and T.ExtraOf, ns.db.nav and ns.db.nav.hidden, points)
    BS.last = {}
    for i, g in pairs(swap) do list[i] = g; BS.last[#BS.last + 1] = g end
    if BL and BL.AnyMail and BL.AnyMail() and QB and QB.Log and QB.On() then
        local quests = QB.Rows()
        local steps = BS.QuestMail(quests, function(id, name) return BL.MailCount(id, name) + BL.Coming(id) end, nil)
        for _, g in ipairs(steps) do
            g.points = points()
            if #g.points == 0 then g.blockedBy = "Flow doesn't know where a mailbox is yet: open one once" end
            list[#list + 1] = g
            BS.last[#BS.last + 1] = g
        end
    end
    return n
end

-- The steps the list is made from: the route's, and the professions' own (kept apart while they have an arrow of their
-- own, N.profGoals: a skill plan's "Buy 8 ..." never reached the list then). An optional step left off the plan for
-- being out of your way is among them: standing at the auctioneer, it isn't any more. Not a step you skipped, nor a
-- locked one (you can't pay it yet): Flow isn't sending you to buy those; the log names the locked ones.
function BS.Goals()
    local N, out, seen = ns.nav, {}, {}
    for _, l in ipairs({ N and N.Goals and N:Goals() or {}, N and N.profGoals or {} }) do
        for _, g in ipairs(l) do
            if g.key == nil or not seen[g.key] then
                if g.key then seen[g.key] = true end
                -- (26.53.5: several things in one step, RareDrops.lua: each is listed.)
                if g.rareBuy or g.shop and g.parts then for _, p in ipairs(g.parts) do out[#out + 1] = p end   -- (26.53.189: ShopAhead.lua)
                else out[#out + 1] = g end
            end
        end
    end
    -- (26.53.198: one that waits for an auction house on the way: you may be standing in one.)
    for _, g in ipairs(N and N.blockedGoals or {}) do if g.waitsPlace and not seen[g.key] then out[#out + 1] = g end end
    return out
end

-- Pure: the auction steps with neither a row nor their need met. rows, met: T.RouteNeeds'. -> { step, ... }
function BS.Missing(goals, rows, met)
    local has, out = {}, {}
    for _, l in ipairs({ rows or {}, met or {} }) do for _, r in ipairs(l) do has[r.id] = true end end
    for _, g in ipairs(goals or {}) do
        local f = BS.FieldOf(g)
        if (f and f.from == "ah" and (f.need or 0) > 0 and not has[f.item]) or (not f and BS.LooksBought(g)) then out[#out + 1] = g end
    end
    return out
end
-- Pure: the steps that buy at the auction house, in words, for the log.
function BS.Words(goals)
    local out = {}
    for _, g in ipairs(goals or {}) do
        local f = BS.FieldOf(g)
        if f and f.from == "ah" then
            out[#out + 1] = string.format("%s: %d %s%s", tostring(g.key), f.need or 0, tostring(f.name), g.mailbox and " (in your mail)" or "")
        end
    end
    return #out > 0 and table.concat(out, "; ") or "none"
end
-- The auction house opened: both lists go in the log, and a step with no row on the problems list. -> how many had none
function BS.Check(rows, met)
    local goals = BS.Goals()
    local BL, N = ns.buyLog, ns.nav
    if BL and BL.Add then
        local locked = BS.Words(N and N.blockedGoals)
        BL.Add("steps", "the route's steps that buy here: " .. BS.Words(goals) .. (locked ~= "none" and ("; locked, not listed: " .. locked) or ""))
    end
    local missing = BS.Missing(goals, rows, met)
    for _, g in ipairs(missing) do
        if BL and BL.Problem then BL.Problem("buy list", string.format("step %s buys at the auction house but isn't on Flow Auctions' list", tostring(g.key))) end
    end
    return #missing
end

-- Pointing at the step: who buys it.
-- Pure: the lines.
function BS.NoteLines(g)
    local f = BS.FieldOf((g.rareBuy or g.shop and g.parts) and g.parts[1] or g)
    if not f or f.from ~= "ah" then return nil end
    if g.mailbox then return { "|cff66ccffIn your mail already:|r take it out of a mailbox." } end
    return { "|cff66ccffFlow Auctions buys it:|r at the auctioneer, press Buy for my route. Each payment is your own click." }
end
ns:Register("stepNote", "buys", { order = 12, lines = function(goal) return BS.NoteLines(goal) end })

-- The diagnostics ("--- buy steps").
function BS.Lines()
    local out = { "  steps that buy at the auction house: " .. BS.Words(BS.Goals()) }
    out[#out + 1] = "  locked: " .. BS.Words(ns.nav and ns.nav.blockedGoals)
    out[#out + 1] = string.format("  changed by what's in your mail at the last plan: %d", #BS.last)
    for _, g in ipairs(BS.last) do out[#out + 1] = string.format("    %s: %s%s", tostring(g.key), tostring(g.text), g.blockedBy and ("; locked: " .. g.blockedBy) or "") end
    for _, l in ipairs(ns.buyWays.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.buyWhere.Lines()) do out[#out + 1] = l end
    return out
end
