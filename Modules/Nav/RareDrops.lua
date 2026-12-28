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
-- rates: each mob's chance, percent (those that are known). -> true: rare from many; the chance of an ordinary one
function RD.Rare(rates)
    local DC, r = ns.dropChance, {}
    for _, v in ipairs(rates or NONE) do if type(v) == "number" then r[#r + 1] = v end end
    if #r <= DC.MANY then return false end
    table.sort(r, function(a, b) return a > b end)
    local tenth, mid, well = r[math.floor(#r * 0.1) + 1], r[math.floor(#r * 0.5) + 1], 0
    for _, v in ipairs(r) do if v >= RD.WELL then well = well + 1 end end
    return tenth < DC.WORTH and well <= (tenth >= RD.BODY and RD.NOISE or 0), mid
end
-- Is this step one? judge(step) -> rare, chance; tally(step) -> { looted, got } (your own looting) or nil.
function RD.Is(g, judge, tally)
    if type(g) ~= "table" or not g.item or g.along or type(g.key) ~= "string" then return false end
    if g.allOver then return true end   -- (the quest data's own word: too many sources to place, Goals.lua)
    if g.kind ~= "collect" and g.kind ~= "daily" or g.dungeonStep or g.inWorld or type(g.droppers) ~= "table" then return false end
    if g.blockedBy and g.heldWhy ~= "level" then return false end   -- (held for its level: these come from what you fight anyway)
    local rare, chance = judge(g)
    if not rare then return false end
    local t = tally and tally(g)
    if t and t.looted >= ns.dropChance.LOOTED and t.got / t.looted * 100 >= ns.dropChance.WORTH then return false end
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
-- "On the way: Green Hills pages, 15 to get"
function RD.Words(g)
    return "On the way: " .. tostring(g.title) .. ((g.left or 0) > 0 and string.format(", %d to get", g.left) or ", on their way to you")
end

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
local judged = {}   -- [item] = { rare, chance }: the quest data's chances, the same all session
local function judge(g)
    local j = judged[g.item]
    if not j then
        local rates = {}
        for i, m in ipairs(g.droppers) do rates[i] = m.rate or false end
        local rare, chance = RD.Rare(rates)
        j = { rare, chance }
        judged[g.item] = j
    end
    return j[1], j[2]
end
local function tally(g)
    local names = {}
    for i, m in ipairs(g.droppers or NONE) do names[i] = m.name end
    return ns.dropTip.Tally(g.item, names)
end
local chains = {}
local function chain(g)
    local id = ns.focus and ns.focus.QuestOf(g.key)
    if not id then return nil end
    if chains[id] == nil then
        local ok, c = pcall(ns.dropTip._chain, g)
        chains[id] = ok and c or false
    end
    return chains[id] or nil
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
local function neutral(p) return ns.auction.NEUTRAL_MAPS[p.map] == true or ns.auction.NEUTRAL_MAPS[ns.nav.ZoneOf(p.map) or 0] == true end
RD._pay, RD._toSave = pay, toSave   -- (tests stand in for these: RD._pay, RD._toSave are what's asked)

-- The auction house's steps for a group's things as one. steps: QuestBuy.lua's; -> the step or nil, how many are too dear
function RD.BuyStep(steps, name, key)
    local AH = ns.auction
    local spots = { own = {}, neutral = {} }
    for _, p in ipairs(steps[1].points or NONE) do local s = neutral(p) and spots.neutral or spots.own; s[#s + 1] = p end
    local okN, need = pcall(RD._toSave)
    local budget = RD.Budget(GetMoney() or 0, okN and need or nil)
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
        best.house == "neutral" and " (a neutral auction house, with its own prices)" or "") }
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

-- Before each plan (Nav.lua N:Collect). o: hidden = { [key] = true }; own(key): you put that very step first;
-- first(key): you put the group first; gone(steps, group): they left the list for it. -> the new list, the groups
function RD.Fold(list, o)
    local rare = {}
    for _, g in ipairs(list) do
        if RD.Is(g, o.judge or judge, o.tally or tally) and not o.hidden[g.key] and not o.own(g.key) then rare[#rare + 1] = g end
    end
    if #rare == 0 then return RD.FoldMail(list), {} end
    local buys, groupOf, made, steps, of = {}, {}, {}, {}, {}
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
        if buy then steps[#steps + 1] = buy end
        made[#made + 1] = g
        of[#made] = m
        local one = noun:lower()
        local e1 = { say = function(n) return string.format("%s, %d to get", g.title, n) end,
            short = function(n) return string.format("%d %s%s to get", n, one, n == 1 and "" or "s") end }
        for _, e in ipairs(m) do taken[e.g] = true; groupOf[e.g.key] = e1 end
        o.gone(g.parts, g)
        if #shop > 0 then o.gone(shop, buy or g) end
    end
    local out = {}
    for _, g in ipairs(list) do
        if not taken[g] then
            hold(g, groupOf)
            out[#out + 1] = g
        end
    end
    -- On a custom route with nothing else to do they're what's left to go for.
    if o.only and steps[1] == made[1] and not o.hidden[made[1].key] then
        local any = #steps > #made   -- (there's something to buy)
        for _, g in ipairs(out) do any = any or not (g.blockedBy or g.along or o.hidden[g.key]) end
        if not any then steps[1] = groupStep(of[1], true); made[1] = steps[1] end
    end
    for _, g in ipairs(steps) do out[#out + 1] = g end
    return RD.FoldMail(out), made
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

RD.last = {}
-- watch: WhyOff.lua's list of steps followed through the cuts: those in a group aren't cut.
function RD.Apply(list, watch)
    local PK = ns.picks
    local function own(key)
        for _, e in ipairs(PK.List()) do if e.key == key then return true end end
        return false
    end
    local out, made = RD.Fold(list, { hidden = ns.db.nav.hidden or NONE, own = own, first = own,
        only = ns.focus.State() == "lines",
        gone = function(steps) for _, g in ipairs(steps) do if watch then watch.on[g.key] = nil end end end })
    RD.last = made
    return out
end

-- The diagnostics' lines.
function RD.DiagLines()
    local out = {}
    for _, g in ipairs(RD.last) do
        out[#out + 1] = string.format("  %s [%s]: %d in it%s%s", g.text, g.key, #g.parts, g.along and ", on the way" or ", put first", RD.Here(g) and "" or ", not here")
        for _, l in ipairs(g.details) do out[#out + 1] = "    " .. l end
    end
    for _, g in ipairs(ns.nav:Goals() or NONE) do if g.rareBuy then out[#out + 1] = "  " .. g.text end end
    if #out == 0 then out[1] = "  none" end
    return out
end
