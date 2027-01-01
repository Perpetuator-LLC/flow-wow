-------------------------------------------------------------------------------
-- Flow - Nav/RareDrops.lua
-- Quest things that drop rarely from nearly every mob around are one step, on the way (26.53.5).
--
-- "Should the Green Hills pages be one route step instead of a dozen?" "Yes, one step." The four chapters want 15
-- pages, each about 1 in 100 from some hundred kinds of mob in Stranglethorn. Each page was a step of its own, led to
-- one of those mobs ("Kill Bookie Herod, Murkgill Oracle or others for ... Page 6"), and filled the Flow Tracker.
--
-- The rule (RD.Rare): more than DC.MANY kinds of mob drop it, and the best tenth of them less often than DC.WORTH in a
-- hundred. Not when a few mobs drop it well: those are where to go (Tough Wolf Meat, Duskbat Wing). One or two high
-- numbers over a body near 1 in 100 are few kills counted, not a good place: every page has a mob "at 50%". Your own
-- looting overrules it. Not a thing that's also picked up in the world, nor one whose chances aren't known.
--
-- Such steps leave the list and one group step takes their place (RD.Apply, from Nav.lua N:Collect):
--   { key = "rare:...", rare = true, along = true, parts = { the steps in it }, text = "Green Hills pages: 15 to get" }
-- along: listed with the things to get on the way, never planned, so it's never first, never leads you to a far mob
-- and never keeps you in a zone. Which belong together: DropTip.lua's groups (one family of names, quest or line).
-- What waits for one of them (a chapter's hand-in) says so; with none left of a chapter its hand-in is a step as ever.
--
-- Buying them (QuestBuy.lua's steps, one a page) is one step too, when they cost little against what their quests pay
-- (RD.Shop), at the auction house whose prices they are: a neutral one's own. Flow Auctions still lists each of them
-- (BuySteps.lua BS.Goals). What's in your mail is one trip to the mailbox.
--
-- The quest data has its quests a few seconds before its drop chances at login. (26.53.6) An answer stands only for the
-- chances it was made from: until then the first look, with none known, said "not rare" for the whole session, and all
-- the pages stayed single steps. What was rare last time (ns.db.nav.rareSeen) counts until this session's chances are in.
-- A thing that drops all over but isn't in a group says why in the diagnostics (RD.Is), and buying it has the same limit.
--
-- Whoever looks up a step by a quest's or an item's number asks RD.With(goals): the steps, and those in a group.
-------------------------------------------------------------------------------

local _, ns = ...
local RD = {}
ns.rareDrops = RD

RD.WELL = 10        -- percent a kill: a mob that drops it well
RD.NOISE = 2        -- this many of those may be few kills counted, while the rest drop it at all often:
RD.BODY = 0.5       -- percent, the best tenth. Under it the few good ones are the place to go
RD.COPPER_XP = 2    -- copper a quest's XP is worth, when its things are bought (at the top level the game pays 6)
RD.SHARE = 0.25     -- of your money, at most, when you aren't saving for riding (then TrainTrip.lua's TT.DEAR of what's to save)
RD.ICON = "Interface\\Icons\\INV_Misc_Note_01"
RD.WAITS = "Its quest isn't finished yet, and what's left is waiting: "

local NONE = {}

-------------------------------------------------------------------------------
-- Pure: which things
-------------------------------------------------------------------------------
-- rates: each mob's chance, percent (those that are known). -> true: rare from many; the chance of an ordinary one, of
-- the best tenth, and how many drop it well
function RD.Rare(rates)
    local DC, r = ns.dropChance, {}
    for _, v in ipairs(rates or NONE) do if type(v) == "number" then r[#r + 1] = v end end
    if #r <= DC.MANY then return false end
    table.sort(r, function(a, b) return a > b end)
    local tenth, mid, well = r[math.floor(#r * 0.1) + 1], r[math.floor(#r * 0.5) + 1], 0
    for _, v in ipairs(r) do if v >= RD.WELL then well = well + 1 end end
    return tenth < DC.WORTH and well <= (tenth >= RD.BODY and RD.NOISE or 0), mid, tenth, well
end
-- Is this step one? judge(step) -> rare, chance, its numbers in words, enough chances known; tally(step) -> { looted, got } (your own looting) or nil.
-- -> true, chance; or false, nil, why not, the numbers, whether it drops well enough to go for (no why: few kinds of mob
-- drop it, so it was never a question)
function RD.Is(g, judge, tally)
    if type(g) ~= "table" or not g.item or g.along or type(g.key) ~= "string" then return false end
    if g.allOver then return true end   -- (the quest data's own word: too many sources to place, Goals.lua)
    if g.kind ~= "collect" and g.kind ~= "daily" or type(g.droppers) ~= "table" or #g.droppers <= ns.dropChance.MANY then return false end
    local rare, chance, say, known = judge(g)
    local well = known and not rare or false
    if g.dungeonStep then return false, nil, "a dungeon's", say, well end
    if g.inWorld then return false, nil, "picked up in the world too", say, well end
    -- (Held for its level: these come from what you fight anyway.)
    if g.blockedBy and g.heldWhy ~= "level" then return false, nil, "held back for something else", tostring(g.blockedShort or g.blockedBy), well end
    if not rare then return false, nil, well and "it drops well enough somewhere to go for it" or "too few of its chances are known", say, well end
    local t = tally and tally(g)
    if t and t.looted >= ns.dropChance.LOOTED and t.got / t.looted * 100 >= ns.dropChance.WORTH then
        return false, nil, "your own looting says it drops", string.format("%d from %d", t.got, t.looted), true
    end
    return true, chance
end

-------------------------------------------------------------------------------
-- Pure: a group and its words
-------------------------------------------------------------------------------
-- members: DropTip.lua's group, { { g, name, stem } }. -> its name, its key's end, one of them ("Page") or nil
function RD.Name(members)
    local DT, stem = ns.dropTip, members[1].stem
    local titles, seen = {}, {}
    for _, m in ipairs(members) do
        if m.stem ~= stem then stem = nil end
        local q = tostring(m.g.title or "your quests")
        if not seen[q] then seen[q] = true; titles[#titles + 1] = q end
    end
    table.sort(titles)
    if stem then
        local name, noun = DT.FamilyName(stem)
        return name, stem:lower(), noun
    end
    if #members == 1 then return members[1].name, tostring(members[1].g.item) end
    return "things for " .. titles[1] .. (#titles > 1 and string.format(" and %d more", #titles - 1) or ""), "quest:" .. titles[1]:lower()
end
-- The steps in groups, the unfolded left out. steps: the rare ones; chain(step): what its line is known by.
function RD.Groups(steps, chain)
    local list = ns.dropTip.Groups(steps, { chain = chain })
    for _, m in ipairs(list) do
        table.sort(m, function(a, b)
            local qa, qb = tostring(a.g.title), tostring(b.g.title)
            if qa ~= qb then return qa < qb end
            local na, nb = tonumber(a.name:match("%d+")), tonumber(b.name:match("%d+"))
            if na and nb and na ~= nb then return na < nb end
            return a.g.key < b.g.key
        end)
    end
    return list
end
-- Pure: the lines of a group by quest: "Chapter I [38]: pages 1 (3s), 4, 6". left(step) -> how many are still to get;
-- cost(item) -> copper or nil; coin. One with none left (it's in the mail) isn't missing.
function RD.Lines(members, noun, left, cost, coin)
    local out, by, order = {}, {}, {}
    for _, m in ipairs(members) do
        local n = left(m.g)
        if n > 0 then
            local q = tostring(m.g.title or "your quest")
            if not by[q] then by[q] = { level = m.g.level }; order[#order + 1] = q end
            local _, tag = ns.dropTip.Family(m.name)
            local price = cost(m.g.item)
            table.insert(by[q], (noun and tag or m.name) .. (n > 1 and (" x" .. n) or "") .. (price and (" (" .. coin(price) .. ")") or ""))
        end
    end
    for _, q in ipairs(order) do
        local e = by[q]
        out[#out + 1] = string.format("%s%s: %s%s", q, e.level and string.format(" [%d]", e.level) or "",
            noun and ((noun:lower()) .. (#e > 1 and "s " or " ")) or "", table.concat(e, ", "))
    end
    return out
end
-- "Green Hills pages, 15 to get" (under a heading that says it's on the way: OnYourWay.lua), and with those words
function RD.What(g)
    return tostring(g.title) .. ((g.left or 0) > 0 and string.format(", %d to get", g.left) or ", on their way to you")
end
function RD.Words(g) return "On the way: " .. RD.What(g) end

-------------------------------------------------------------------------------
-- Pure: what's worth buying
-------------------------------------------------------------------------------
-- things: { { key, quest, n, price } } (copper each); pay(quest) -> what the quest gives, in copper (nil: not known);
-- budget: copper in all (nil: no limit). The cheapest first, while its quest pays for them all and the budget lasts.
-- -> { [key] = true }, the cost of all of them, how many are too dear
function RD.Shop(things, pay, budget)
    local list, take, spent, total, dear = {}, {}, {}, 0, 0
    for i, x in ipairs(things or NONE) do list[i] = x end
    table.sort(list, function(a, b)
        local ca, cb = a.price * a.n, b.price * b.n
        if ca ~= cb then return ca < cb end
        return a.key < b.key
    end)
    for _, x in ipairs(list) do
        local cost, worth = math.ceil(x.price * x.n), pay(x.quest)
        local mine = (spent[x.quest] or 0) + cost
        if (worth and mine > worth) or (budget and total + cost > budget) then dear = dear + 1
        else spent[x.quest], total, take[x.key] = mine, total + cost, true end
    end
    return take, total, dear
end
-- Buying steps that are in no group though the things drop all over: which of them cost too much, by the same rule.
-- spent: what the groups' buying costs already; budget: in all; dear(item): found over its limit a moment ago. -> { [step] = true }
function RD.TooDear(steps, pay, budget, spent, dear)
    local things, out = {}, {}
    for _, b in ipairs(steps) do
        local n = b.qty or 1
        things[#things + 1] = not dear(b.item) and { key = b.key, quest = tonumber(b.key:match("^qbuy:(%d+):")), n = n, price = (b.cost or 0) / n } or nil
    end
    local take = RD.Shop(things, pay, math.max(0, budget - spent))
    for _, b in ipairs(steps) do if not take[b.key] then out[b] = true end end
    return out
end
-- What may go on them in all. money: yours; need: what riding still takes (nil or 0: not saving)
function RD.Budget(money, need)
    if need and need > 0 then return math.min(money, math.floor(need * ns.trainTrip.DEAR)) end
    return math.floor(money * RD.SHARE)
end
-- The house to buy at. offers: { { house, take, n, cost } }, your own side's first. The most things, then the cheapest.
function RD.House(offers)
    local best
    for _, o in ipairs(offers) do
        if o.n > 0 and (not best or o.n > best.n or (o.n == best.n and o.cost < best.cost)) then best = o end
    end
    return best
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local judged = {}   -- [item] = { rare, chance, words, enough, known, of, at }: the answer, and how many of its mobs' chances it's from
RD.again = { n = 0, rare = 0 }   -- how often an answer changed as the chances came in (the diagnostics)
-- An answer is kept while its chances are the same ones: the quest data's come in after its quests. None known yet:
-- what was seen before counts. store, seen: a test's own.
local function judge(g, store, seen)
    local own = store == nil
    store = store or judged
    if own then seen = ns.db.nav.rareSeen or NONE end
    local of, known = #g.droppers, 0
    for _, m in ipairs(g.droppers) do if type(m.rate) == "number" then known = known + 1 end end
    local j = store[g.item]
    if j and j.known == known and j.of == of then return j[1], j[2], j[3], j[4] end
    local rare, chance, words, tenth, well
    if known == 0 and seen[g.item] then
        rare, chance, words = true, seen[g.item], "as last time: this session's chances aren't in yet"
    else
        local rates = {}
        for i, m in ipairs(g.droppers) do rates[i] = m.rate or false end
        rare, chance, tenth, well = RD.Rare(rates)
        words = string.format("%d of %d kinds of mob with a chance known", known, of)
            .. (tenth and string.format(", the best tenth from %.2f%%, %d at %d%% or more", tenth, well, RD.WELL) or "")
    end
    local now = GetTime()
    if own and not ns.tests.running then
        if j then RD.again.n, RD.again.rare, RD.again.secs, RD.again.from = RD.again.n + 1, RD.again.rare + (rare and 1 or 0), now - j.at, j.known end
        if known > 0 and (rare or seen[g.item]) then
            ns.db.nav.rareSeen = ns.db.nav.rareSeen or {}
            ns.db.nav.rareSeen[g.item] = rare and chance or nil
        end
    end
    local enough = rare or known > ns.dropChance.MANY
    store[g.item] = { rare, chance, words, enough, known = known, of = of, at = j and j.at or now }
    return rare, chance, words, enough
end
RD._judge = judge   -- (tests)
-- The quest data isn't all there yet, and a thing's chances are missing: the route is gathered again when it is, not a
-- minute later. api: Questie.API. -> asked now?
function RD.WhenReady(api, again)
    if RD.waiting or type(api) ~= "table" or api.isReady ~= false or type(api.RegisterOnReady) ~= "function" then return false end
    RD.waiting = pcall(api.RegisterOnReady, again)
    return RD.waiting
end
local function tally(g)
    local names = {}
    for i, m in ipairs(g.droppers or NONE) do names[i] = m.name end
    return ns.dropTip.Tally(g.item, names)
end
-- (QuestLine.lua keeps the lines it knows; before the quest data is in, a quest is its own line, and that isn't kept.)
local function chain(g)
    local ok, c = pcall(ns.dropTip._chain, g)
    return ok and c or nil
end
-- How many of a step's thing are still to get: what lies in your bank or mail, or is on its way, is yours.
function RD.Left(g)
    local n = math.max(1, tonumber(g.left) or 1)
    if g.helping then return n end
    local QH = ns.questHeld
    local ok, away = pcall(function() return QH.InBank(g.item) + QH.InMail(g.item) + ns.buyLog.Coming(g.item) end)
    return math.max(0, n - (ok and away or 0))
end
local places = {}   -- [item] = { [zone] = true }: where its mobs stand, the same all session
local function zonesOf(g)
    local z = places[g.item]
    if not z then
        z = {}
        local maps = {}
        for _, p in ipairs(g.points or NONE) do if p.map then maps[p.map] = true end end
        for m in pairs(maps) do local at = ns.nav.ZoneOf(m); if at then z[at] = true end end
        if next(z) then places[g.item] = z end
    end
    return z
end
-- Are you where a group's things drop? Not known where (the quest data can't place them): yes.
function RD.Here(g)
    if next(g.zones or NONE) == nil then return true end
    local p = ns.nav:PlayerPos()
    local at = p and ns.nav.ZoneOf(p.map)
    return at ~= nil and g.zones[at] == true
end
function RD.ZoneWords(g)
    local names = {}
    for z in pairs(g.zones or NONE) do names[#names + 1] = tostring(ns.nav.ZoneNameOf(z)) end
    table.sort(names)
    if #names == 0 or #names > 2 then return nil end
    return table.concat(names, " and ")
end

-- The groups on the way now: for the Flow Tracker (here: only where they drop) and the Flow Router.
function RD.OnWay(here)
    local out = {}
    for _, g in ipairs(ns.nav and ns.nav.alongGoals or NONE) do
        if g.rare and (not here or RD.Here(g)) then out[#out + 1] = g end
    end
    return out
end
-- A list of steps with those inside its groups after them; along: the groups on the way too (the route's own list
-- hasn't got them). The same table when there are none.
function RD.With(goals, along)
    local out
    local function add(list, whole)
        for _, g in ipairs(list or NONE) do
            if type(g) == "table" and g.parts then
                if not out then out = {}; for i, x in ipairs(goals or NONE) do out[i] = x end end
                if whole then out[#out + 1] = g end
                for _, p in ipairs(g.parts) do out[#out + 1] = p end
            end
        end
    end
    add(goals)
    if along then add(along, true) end
    return out or goals or NONE
end

-- What a quest gives, in copper: its money and its XP. nil: not known.
local function pay(id)
    local ok, xp = pcall(ns.xpValue.Worth, id, nil, ns.api.Safe(UnitLevel("player")) or 1, true)
    if not (ok and xp) then return nil end
    local okM, money = pcall(function() return GetQuestLogRewardMoney and ns.api.Safe(GetQuestLogRewardMoney(id)) end)
    return (okM and tonumber(money) or 0) + xp * RD.COPPER_XP
end
local function toSave()
    if not ns.sellNotWear.Saving() then return nil end
    return math.max(0, ns.mounts.Price(ns.db.mount and ns.db.mount.riding) - (GetMoney() or 0))
end
RD._pay, RD._toSave = pay, toSave   -- (tests stand in for these: RD._pay, RD._toSave are what's asked)

local function budgetNow()
    local okN, need = pcall(RD._toSave)
    return RD.Budget(GetMoney and GetMoney() or 0, okN and need or nil)
end

-- Is one thing for a quest within the same limit: no more than the quest gives (when that's known), nor than you can spare?
function RD.Fits(cost, quest)
    local worth = quest and RD._pay(quest)
    return cost <= budgetNow() and (not worth or cost <= worth)
end
function RD.BudgetWords() return string.format("what its quest gives, or the %s you can spare", ns.Money(budgetNow())) end

-- The auction house's steps for a group's things as one. steps: QuestBuy.lua's; -> the step or nil, how many are too dear
function RD.BuyStep(steps, name, key)
    local AH = ns.auction
    local spots = { own = {}, neutral = {} }
    for _, p in ipairs(steps[1].points or NONE) do local s = AH.NeutralSpot(p) and spots.neutral or spots.own; s[#s + 1] = p end
    local budget = budgetNow()
    local offers, dear, coin = {}, 0, AH.Money or ns.Money
    for _, house in ipairs({ "own", "neutral" }) do
        if #spots[house] > 0 and (AH.house == nil or (AH.house == "Neutral") == (house == "neutral")) then
            local things = {}
            for _, g in ipairs(steps) do
                local price = AH:PriceAt(g.item, house == "neutral")
                if price and not ns.trader.DearOf(g.item) then
                    things[#things + 1] = { key = g.key, quest = tonumber(g.key:match("^qbuy:(%d+):")), n = g.qty or 1, price = price }
                end
            end
            local take, cost, over = RD.Shop(things, function(id) return RD._pay(id) end, budget)
            local n = 0
            for _ in pairs(take) do n = n + 1 end
            offers[#offers + 1] = { house = house, take = take, n = n, cost = cost }
            dear = math.max(dear, over)
        end
    end
    local best = RD.House(offers)
    if not best then return nil, dear end
    local parts, n, points = {}, 0, spots[best.house]
    for _, g in ipairs(steps) do
        if best.take[g.key] then
            local c = {}
            for k, v in pairs(g) do c[k] = v end
            c.points, c.cost = points, math.ceil(AH:PriceAt(g.item, best.house == "neutral") * (g.qty or 1))
            parts[#parts + 1], n = c, n + (g.qty or 1)
        end
    end
    local what = n == 1 and ns.buySteps.NameOf(parts[1].item) or name
    local lines = { string.format("They drop rarely from nearly everything around, and cost little against what their quests give%s.",
        best.house == "neutral" and " (" .. ns.houseWords.The("Neutral") .. ", with its own prices)" or "") }
    for _, p in ipairs(parts) do lines[#lines + 1] = string.format("- %s: about %s", ns.buySteps.NameOf(p.item), coin(p.cost)) end
    if dear > 0 then lines[#lines + 1] = string.format("%d more cost too much for what their quests give, or for what you're saving: those stay \"on the way\".", dear) end
    return { key = "qbuy:" .. key, provider = "questbuy", kind = "buy", optional = true, weight = 1.5, points = points, cost = best.cost,
        parts = parts, rareBuy = true, title = name, details = lines,
        text = ns.skillPlan.AuctionText(n, what, best.cost, coin),
        because = { words = "Your quests ask for them, and Flow has seen them at the auction house.",
            how = "untick \"Offer the auction house for a quest's materials\" in Flow Settings" } }, dear
end

-- One group's step. led: you put it first yourself: a step like any other, to where they drop.
local function keyOf(members, stem)
    local who = members[1].g.helping
    return "rare:" .. (who and (tostring(who) .. ":") or "") .. stem
end
local function groupStep(members, led, dear)
    local AH, coin = ns.auction, ns.auction.Money or ns.Money
    local name, stem, noun = RD.Name(members)
    local parts, total, zones, rates = {}, 0, {}, {}
    for i, m in ipairs(members) do
        parts[i], total = m.g, total + RD.Left(m.g)
        for z in pairs(zonesOf(m.g)) do zones[z] = true end
        rates[i] = m.g.droppers and select(2, judge(m.g)) or false
    end
    local who = members[1].g.helping
    local g = { key = keyOf(members, stem), rare = true, along = not led or nil, canPick = true, kind = "collect",
        icon = RD.ICON, provider = "rare", parts = parts, zones = zones, left = total, points = {}, helping = who,
        title = name .. (who and (" for " .. tostring(who)) or "") }
    g.text = g.title .. (total > 0 and string.format(": %d to get", total) or ": on their way to you by mail")
    local where = RD.ZoneWords(g)
    g.details = { string.format("Nearly everything%s drops them now and then: %s. Get them while you do your other quests%s; there's no mob to go to.",
        where and (" in " .. where) or "", ns.dropTip.Odds(ns.dropTip.AnyOf(rates)), where and " there" or "") }
    for _, l in ipairs(RD.Lines(members, noun, RD.Left, function(item) return (AH:Price(item)) end, coin)) do g.details[#g.details + 1] = l end
    if (dear or 0) > 0 then
        g.details[#g.details + 1] = string.format("%d cost too much at the auction house for what their quests give, or for what you're saving.", dear)
    end
    if led then
        g.points, g.area, g.npcs = parts[1].points or {}, true, parts[1].npcs
        if #g.points == 0 then g.points, g.area, g.along = {}, nil, true end
    end
    return g, noun or "thing"
end

-- What waits for a step that's in a group now can't be done yet: it says so. groupOf: { [step's key] = { say(n), short(n) } }
local function hold(g, groupOf)
    local e, n = nil, 0
    for _, d in ipairs(g.deps or NONE) do
        if groupOf[d] and not (g.softDeps and g.softDeps[d]) then e, n = groupOf[d], n + 1 end
    end
    if e and (not g.blockedBy or g.heldAt) then
        g.blockedBy, g.blockedShort, g.heldAt, g.heldWhy = RD.WAITS .. e.say(n), e.short(n), nil, nil
    end
end

-- One trip to the mailbox for what's in the mail of one family: BuySteps.lua's steps, one a thing, and the locked
-- ones that say "in your mail" (Goals.lua). -> list
function RD.FoldMail(list)
    local by, out = {}, {}
    for _, g in ipairs(list) do
        local stem = type(g.key) == "string" and g.key:find("^mail:") and not g.parts and ns.dropTip.Family(ns.buySteps.NameOf(g.item))
        if stem then
            local e = by[stem]
            if not e then e = { at = #out + 1 }; by[stem] = e; out[e.at] = g end
            e[#e + 1] = g
        else out[#out + 1] = g end
    end
    local inMail, name1 = {}, nil
    for stem, e in pairs(by) do
        if #e > 1 then
            local c, n, lines = {}, 0, {}
            for k, v in pairs(e[1]) do c[k] = v end
            for _, g in ipairs(e) do
                n = n + (g.mailN or 1)
                inMail[g.item] = true
                lines[#lines + 1] = string.format("- %s, for %s", ns.buySteps.NameOf(g.item), tostring(g.title or "your quest"))
            end
            local name = ns.dropTip.FamilyName(stem)
            name1 = name1 or name
            c.key, c.parts, c.item, c.title, c.level = "mail:" .. stem:lower(), e, nil, name, nil
            c.text, c.details = ns.buySteps.MailText(n, name), lines
            c.because = "Your quests ask for them, and they're in your mail."
            out[e.at] = c
        end
    end
    if not name1 then return out end
    local kept, groupOf, W = {}, {}, ns.questHeld.WORDS
    local e = { say = function(n) return string.format("%d of its things are in your mail", n) end, short = function() return W.mail end }
    for _, g in ipairs(out) do
        if g.blockedBy and inMail[g.item or 0] and (g.blockedShort == W.mail or g.blockedShort == W.both) then groupOf[g.key] = e
        else kept[#kept + 1] = g end
    end
    for _, g in ipairs(kept) do hold(g, groupOf) end
    return kept
end

RD.DEAR_LINE = "Flow doesn't send you to buy it: it costs more than its quest gives, or than you can spare."
-- Before each plan (Nav.lua N:Collect). o: hidden = { [key] = true }; own(key): you put that very step first;
-- first(key): you put the group first; gone(steps, group): they left the list for it. -> the new list, the groups, and
-- those that drop all over but stay steps of their own: { { g, why, say, well = worth going for, dear = its buying step went } }
function RD.Fold(list, o)
    local rare, loose = {}, {}
    for _, g in ipairs(list) do
        local is, _, why, say, well = RD.Is(g, o.judge or judge, o.tally or tally)
        if is and o.hidden[g.key] then is, why = false, "you skipped it"
        elseif is and o.own(g.key) then is, why = false, "you put it first by itself" end
        if is then rare[#rare + 1] = g elseif why then loose[#loose + 1] = { g = g, why = why, say = say, well = well } end
    end
    if #rare == 0 and #loose == 0 then return RD.FoldMail(list), {}, loose end
    local buys, groupOf, made, steps, of, spent = {}, {}, {}, {}, {}, 0
    for _, g in ipairs(list) do
        local at = type(g.key) == "string" and g.key:match("^qbuy:(%d+:.+)$")
        if at and not g.parts then buys[(at:gsub(":src(%d+)$", ":item:%1"))] = g end
    end
    local taken = {}
    for _, m in ipairs(RD.Groups(rare, o.chain or chain)) do
        local name, stem = RD.Name(m)
        local shop = {}
        for _, e in ipairs(m) do
            local b = buys[e.g.key]
            if b and not o.hidden[b.key] and not o.own(b.key) then shop[#shop + 1] = b; taken[b] = true end
        end
        local key = keyOf(m, stem)
        local buy, dear
        if #shop > 0 and not o.hidden[key] then buy, dear = RD.BuyStep(shop, name, key) end
        local g, noun = groupStep(m, o.first(key), dear)
        steps[#steps + 1] = g
        if buy then steps[#steps + 1] = buy; spent = spent + buy.cost end
        made[#made + 1] = g
        of[#made] = m
        local one = noun:lower()
        local e1 = { say = function(n) return string.format("%s, %d to get", g.title, n) end,
            short = function(n) return string.format("%d %s%s to get", n, one, n == 1 and "" or "s") end }
        for _, e in ipairs(m) do taken[e.g] = true; groupOf[e.g.key] = e1 end
        o.gone(g.parts, g)
        if #shop > 0 then o.gone(shop, buy or g) end
    end
    -- (26.53.6) Those in no group: bought one by one, but never past the same limit. (What there's a place to go for
    -- is bought as any quest's materials are.)
    local single = {}
    for _, e in ipairs(loose) do
        local b = buys[e.g.key]
        if b and not e.well and not o.hidden[b.key] and not o.own(b.key) then single[#single + 1] = b end
    end
    if #single > 0 then
        local dear = RD.TooDear(single, function(id) return RD._pay(id) end, budgetNow(), spent, ns.trader.DearOf)
        for _, e in ipairs(loose) do
            local b = buys[e.g.key]
            if b and dear[b] then
                taken[b], e.dear = true, true
                local d = e.g.details or {}
                if d[#d] ~= RD.DEAR_LINE then d[#d + 1] = RD.DEAR_LINE end
                e.g.details = d
                o.gone({ b }, e.g)
            end
        end
    end
    local out = {}
    for _, g in ipairs(list) do
        if not taken[g] then
            hold(g, groupOf)
            out[#out + 1] = g
        end
    end
    -- On a custom route with nothing else to do they're what's left to go for.
    if o.only and made[1] and steps[1] == made[1] and not o.hidden[made[1].key] then
        local any = #steps > #made   -- (there's something to buy)
        for _, g in ipairs(out) do any = any or not (g.blockedBy or g.along or o.hidden[g.key]) end
        if not any then steps[1] = groupStep(of[1], true); made[1] = steps[1] end
    end
    for _, g in ipairs(steps) do out[#out + 1] = g end
    return RD.FoldMail(out), made, loose
end

-- A group you put first, or made your custom route, has to last through the cuts before the fold as the steps in it:
-- each says which group it goes into (Focus.lua F.Keeps, Picks.lua PK.StepsOf). Only while you have picked one.
function RD.Tag(list, picked)
    if not picked then
        for _, l in ipairs({ ns.picks.List(), ns.focus.State() == "lines" and ns.db.nav.focus or NONE }) do
            for _, e in ipairs(l) do picked = picked or (type(e.key) == "string" and e.key:find("^rare:") ~= nil) end
        end
        if not picked then return end
    end
    local rare = {}
    for _, g in ipairs(list) do if RD.Is(g, judge, tally) then rare[#rare + 1] = g end end
    for _, m in ipairs(RD.Groups(rare, chain)) do
        local _, stem = RD.Name(m)
        for _, e in ipairs(m) do e.g.inGroup = keyOf(m, stem) end
    end
end

RD.last, RD.loose = {}, {}
-- watch: WhyOff.lua's list of steps followed through the cuts: those in a group aren't cut.
function RD.Apply(list, watch)
    local PK = ns.picks
    local function own(key)
        for _, e in ipairs(PK.List()) do if e.key == key then return true end end
        return false
    end
    local out, made, loose = RD.Fold(list, { hidden = ns.db.nav.hidden or NONE, own = own, first = own,
        only = ns.focus.State() == "lines",
        gone = function(steps) for _, g in ipairs(steps) do if watch then watch.on[g.key] = nil end end end })
    RD.last, RD.loose, RD.failed = made, loose, nil
    -- (Chances missing, or last session's standing in for them.)
    local missing = false
    for _, e in ipairs(loose) do local j = judged[e.g.item]; missing = missing or (j ~= nil and j.known == 0) end
    for _, m in ipairs(made) do for _, p in ipairs(m.parts) do local j = judged[p.item]; missing = missing or (j ~= nil and j.known == 0) end end
    if missing and not ns.tests.running then
        RD.WhenReady(Questie and Questie.API, function() ns.nav.RequestCollect("the quest data's drop chances") end)
    end
    return out
end
-- It failed (Nav.lua): on the problems list, and said in its own section.
function RD.Failed(err)
    RD.failed = tostring(err)
    ns:Log("nav", "rare drops: " .. RD.failed)
    pcall(ns.problems.Caught, err)
end

-- Pure: why things that drop all over are steps of their own, a line a reason. loose: RD.Fold's. -> lines
RD.WHY_KEYS = 6
function RD.WhyLines(loose)
    local out, by, order = {}, {}, {}
    for _, e in ipairs(loose) do
        local w = by[e.why]
        if not w then w = { keys = {}, n = 0, dear = 0, say = e.say and (e.g.key .. ": " .. e.say) }; by[e.why] = w; order[#order + 1] = e.why end
        w.n, w.dear = w.n + 1, w.dear + (e.dear and 1 or 0)
        if w.n <= RD.WHY_KEYS then w.keys[w.n] = e.g.key end
    end
    for _, why in ipairs(order) do
        local w = by[why]
        out[#out + 1] = string.format("  %d on their own, though more than %d kinds of mob drop them: %s%s [%s%s]%s", w.n, ns.dropChance.MANY, why,
            w.say and (" (" .. w.say .. ")") or "", table.concat(w.keys, ", "), w.n > RD.WHY_KEYS and ", ..." or "",
            w.dear > 0 and string.format("; %d not to be bought: too dear", w.dear) or "")
    end
    return out
end

-- The diagnostics' lines.
function RD.DiagLines()
    local out = {}
    for _, g in ipairs(RD.last) do
        out[#out + 1] = string.format("  %s [%s]: %d in it%s%s", g.text, g.key, #g.parts,
            g.along and ", on the way" or ", put first", RD.Here(g) and "" or ", not here")
        for _, l in ipairs(g.details) do out[#out + 1] = "    " .. l end
    end
    for _, g in ipairs(ns.nav:Goals() or NONE) do if g.rareBuy then out[#out + 1] = "  " .. g.text end end
    if #out == 0 then out[1] = "  none" end
    for _, l in ipairs(RD.WhyLines(RD.loose)) do out[#out + 1] = l end
    if RD.failed then out[#out + 1] = "  FAILED the last time, so nothing was put together: " .. RD.failed end
    local a = RD.again
    if a.n > 0 then
        out[#out + 1] = string.format("  the quest data's chances came in after Flow's first look: %d answer(s) made again, the last %.1f s later (%d of its mobs' chances known before), %d of them rare",
            a.n, a.secs, a.from, a.rare)
    end
    return out
end
