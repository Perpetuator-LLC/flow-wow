-------------------------------------------------------------------------------
-- Flow - Quests/Writs.lua (26.53.133, 26.53.139)
-- A quest that counts other quests, the ones that things in your bags begin: left to you, and done right when you ask.
--
-- The save of 31 December: Special Deliveries, "1/3 Craftsman's Writs fulfilled". The quest data has no place for that, so
-- its step stood at the quest's own NPC, as the first of the route, with nothing to do there; the hearthstone to the other
-- continent waited for it too. A writ is fulfilled somewhere else: it begins a quest of its own, that quest asks for one
-- made thing and is handed in to a customer, each writ to another one, often zones away.
--
-- "this is a mess now I need to run to ashenvale to turn that in!? what do I get for all of this? XP, gold? items? is this
-- worth it? if not I want out" (26.53.139). It pays reputation and Favor. So:
--   * By default the quest that counts them and the writs' own quests are off the route, and say why: what each costs, who
--     and where its customer is, what it pays. What's off the route holds nothing: no crossing, no hand-in, and buys nothing.
--   * One that can be done now (you have what it asks for, can make it, or it's cheap to buy) and whose customer stands
--     beside a step you go to anyway (WR.NEAR) is a step.
--   * You put it on your route yourself ("Add to my custom route", "Only this quest", Flow Plan): all of it is planned. The
--     writs you have first; for the rest the cheapest at the auction house, the writ and what it asks for and the trip to
--     its customer added up (WR.Pick), at WR.CHEAP each at most; then each customer, and the hand-in once all are done.
--     A writ's own quest put on it stands as it is, whatever it costs: you asked for that very one.
--   * The objective itself is never a place to go: the game counts it when a writ's own quest is handed in.
-- Flow never opens a sealed one, reads one or takes its quest for you: these steps give the Flow key nothing to press, and
-- auto accept leaves a writ's quest to you unless it's on your route (WR.OfferWords, AutoTurnIn.lua). A writ's tooltip says
-- where it goes, what it asks for and what it sells for; one you don't want is for sale when it's worth it (WR.Verdict).
-------------------------------------------------------------------------------

local _, ns = ...
local WR = {}
ns.writs = WR

WR.CHEAP = 10000      -- copper: more than 1 gold for one of these is never "cheap", however much you have
WR.NEAR, WR.NEAR_KEEP = 300, 900   -- yards from a step of your route to a customer that's on the way; and once it's on your route
WR.FRESH = 2 * 86400  -- seconds: an older price is no price to send you to the auction house for
WR.KNOWN = { "Craftsman's Writ" }   -- the family Flow has seen (its quest is known for what it is with none in your bags)
WR.PAYS = { ["Craftsman's Writ"] = "reputation and Favor" }   -- (what one is worth in XP and gold isn't known: docs/TRADING.md)
WR.WHY = "writs or what they ask for in your bags"
WR.SHORT = "left to you"
WR.HOW = "To do it anyway: right-click it, \"Add to my custom route\" or \"Only this quest\". Flow then plans the cheapest ones, and each customer."

ns:OnLoad(function(saved)
    saved.writs = saved.writs or {}
    saved.writs.families = saved.writs.families or {}   -- [family] = true: others seen in bags (a game fact, every character's)
    saved.writs.near = saved.writs.near or {}           -- [quest] = true: on the route because its customer is on the way
    saved.writs.buying = saved.writs.buying or {}       -- [quest] = true: the ones chosen to buy, until they're read
end)
ns:PerCharacter("writs.near")
ns:PerCharacter("writs.buying")

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function safe(x) return ns.api.Safe(x) end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- "Craftsman's Writ: Mana Potion", "Craftsman's Writ - Mana Potion" -> "Craftsman's Writ", "Mana Potion"; nil: no such name
function WR.Split(name)
    if type(name) ~= "string" then return nil end
    local family, what = name:match("^(.-):%s+(.+)$")
    if not family then family, what = name:match("^(.-)%s+%-%s+(.+)$") end
    return family, what
end

-- "writ", "writs"
local function noun(family, n) return (ns.filledCrates.Noun(family) or "one") .. (n == 1 and "" or "s") end

-- Is this one still sealed ("Sealed Expert's Writ")? It names no quest until it's opened.
function WR.IsSealed(name, family)
    return WR.Split(name) == nil and ns.filledCrates.Named(name, ns.filledCrates.Noun(family)) and lower(name):find("^sealed%f[%A]") ~= nil
end

-- One thing its quest asks for. need: { name, n (nil: not known before it's read), have, price (each), make = { prof, recipe,
-- short = { { n, name } } } }; fits(cost): is that cheap enough? noBuy: the auction house isn't offered for quests.
-- -> "held", "make", "buy" (these three can be done), "short", "dear", "off" or "none"; words; cost
function WR.JudgeNeed(need, fits, coin, noBuy)
    local n = math.max(1, tonumber(need.n) or 1)
    local miss = n - (tonumber(need.have) or 0)
    if miss <= 0 then
        return "held", need.n and string.format("you have the %d %s it asks for", n, need.name)
            or string.format("you have %d %s; how many it asks for shows when you read it", need.have, need.name), 0
    end
    local make = need.make
    if make and #(make.short or {}) == 0 then return "make", string.format("you can make %d %s with your %s", miss, need.name, make.prof), 0 end
    local cost = need.price and math.ceil(need.price * miss) or nil
    if cost and not noBuy and fits(cost) then return "buy", string.format("%d %s cost%s about %s", miss, need.name, miss == 1 and "s" or "", coin(cost)), cost end
    if make then
        local parts = {}
        for _, s in ipairs(make.short) do parts[#parts + 1] = s.n .. " more " .. s.name end
        return "short", string.format("%s: you can make it, with %s", need.name, table.concat(parts, " and ")), cost
    end
    if cost and noBuy then return "off", need.name .. ": to buy, and you've told Flow not to offer that", cost end
    if cost then return "dear", string.format("%s costs about %s", need.name, coin(cost)), cost end
    return "none", string.format("%s: you have none, and Flow has seen none for sale", need.name), nil
end

WR.CAN = { held = 1, make = 2, buy = 3 }   -- the easiest first
-- One writ. w: { name, what, done, level (asked), needs }; me: { level }. -> state, words, cost
function WR.Judge(w, me, fits, coin, noBuy)
    if w.done then return "done", tostring(w.what) .. " is done, and each counts once" end
    if (w.level or 0) > (me.level or 0) then return "level", string.format("%s asks for level %d", tostring(w.what), w.level) end
    local state, words, total, spent = "held", {}, 0, false
    for _, need in ipairs(w.needs or {}) do
        local s, say, cost = WR.JudgeNeed(need, fits, coin, noBuy)
        if not WR.CAN[s] then return s, say, cost end   -- (one that can't be had is enough)
        if WR.CAN[s] > WR.CAN[state] then state = s end
        words[#words + 1], total, spent = say, total + (cost or 0), spent or s == "buy"
    end
    if #words == 0 then return "unread", tostring(w.what) .. ": Flow doesn't know what it asks for" end
    -- (Two things to buy, each cheap: together they have to be, too.)
    if spent and not fits(total) then return "dear", string.format("%s: what it asks for costs about %s", tostring(w.what), coin(total)), total end
    return state, table.concat(words, "; "), total
end

-- "to Ash'alari in Ashenvale", or nil. who: { name, zone }
function WR.ToWords(who)
    if not who then return nil end
    return who.zone and string.format("%s in %s", tostring(who.name), who.zone) or tostring(who.name)
end
-- One writ left to you, in a list: "Blue Glittering Axe: about 3.8g, to Scout Raroul in Desolace".
function WR.EntryWords(w, coin)
    local s, what = w.state, tostring(w.what or w.name)
    local say = s == "held" and "you have what it asks for" or s == "make" and "you can make it" or w.cost and w.cost > 0 and "about " .. coin(w.cost)
    if not say then return w.words end   -- (done, too low for it, none for sale: that's what there is to say)
    local to = WR.ToWords(w.who)
    return what .. ": " .. say .. (to and ", to " .. to or "")
end
-- Why a writ's own quest is off the route: who takes it, what it still costs, what it pays.
function WR.LeftWords(w, family, coin)
    local to, pays = WR.ToWords(w.who), WR.PAYS[family]
    local parts = { to and "its customer is " .. to or "it's handed in to a customer of its own" }
    if w.cost and w.cost > 0 then parts[#parts + 1] = string.format("what it asks for costs about %s", coin(w.cost)) end
    if pays then parts[#parts + 1] = "it pays " .. pays end
    return "left to you: " .. table.concat(parts, ", ")
end

-- The objective's plan. o: { left, family, asked (you put it on your route), writs = { { id, name, what, quest, inLog, inBank,
-- state, words, cost, on (it's to be done: asked for, or its customer is on the way) } }, sealed = n, buy = { WR.Pick's },
-- noBuy = why there's none to buy }; coin
-- -> { read = { writs to read, the easiest first }, buy, why, short }
function WR.Plan(o, coin)
    local can, inLog, cant, leave = {}, nil, {}, {}
    local left = math.max(1, o.left or 1)
    for _, w in ipairs(o.writs or {}) do
        if not w.on then leave[#leave + 1] = WR.EntryWords(w, coin)
        elseif not WR.CAN[w.state] then cant[#cant + 1] = w.words
        elseif w.inLog then inLog = inLog or w; left = left - 1
        else can[#can + 1] = w end
    end
    table.sort(can, function(a, b)
        if a.state ~= b.state then return WR.CAN[a.state] < WR.CAN[b.state] end
        if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) < (b.cost or 0) end
        return a.name < b.name
    end)
    local plan = { read = {}, buy = o.buy or {}, left = o.left, sealed = o.sealed or 0 }
    for i = 1, math.min(#can, math.max(0, left)) do plan.read[i] = can[i] end
    local one = noun(o.family, 1)
    if inLog then
        plan.why, plan.short = string.format("first: %s, in your quest log: handing it in is what counts here", inLog.name), "its " .. one .. " first"
    elseif plan.read[1] then
        plan.why, plan.short = string.format("first: read %s: its own quest is what counts here", plan.read[1].name), "read the " .. one
    elseif plan.buy[1] then
        plan.why, plan.short = string.format("first: buy %s and what it asks for: its own quest is what counts here", plan.buy[1].name), "buy the " .. one
    else
        local parts, said = {}, o.asked and cant or leave
        if plan.sealed > 0 then
            parts[1] = plan.sealed == 1 and "open the sealed one to see what it asks" or string.format("open the %d sealed ones to see what they ask", plan.sealed)
        end
        for i = 1, math.min(3, #said) do parts[#parts + 1] = said[i] end
        if #said > 3 then parts[#parts + 1] = string.format("and %d more", #said - 3) end
        if o.asked then
            if o.noBuy then parts[#parts + 1] = o.noBuy end
            if #parts == 0 then parts[1] = "you have none" end
            plan.why = string.format("no %s you can fulfil: %s", one, table.concat(parts, "; "))
            plan.short = plan.sealed > 0 and "open the sealed " .. noun(o.family, plan.sealed) or "no " .. one .. " to fulfil"
        else
            local pays = WR.PAYS[o.family]
            plan.why = string.format("left to you: each %s is handed in to a customer of its own%s%s", one, pays and ", and it pays " .. pays or "",
                #parts > 0 and ". " .. table.concat(parts, "; ") or "")
            plan.short = WR.SHORT
        end
    end
    return plan
end

-- Which ones to buy: n of cands, one after the other, so a customer beside one already chosen costs no trip.
-- cands: { { quest, name, writ (copper), items (copper), who } }; o: { limit (each), fits(sum so far) (can you spare that?),
-- trip(cand, chosen) -> copper: what the way to its customer counts as, kept = { [quest] = true }: chosen before }
-- -> the chosen, what they cost, that and the trips; when none: the cheapest there was
function WR.Pick(cands, n, o)
    local out, spent, sum, taken, cheapest = {}, 0, 0, {}, nil
    for _, c in ipairs(cands) do
        c.money = c.writ + c.items
        if not cheapest or c.money < cheapest.money then cheapest = c end
    end
    while #out < n do
        local best, at
        for _, c in ipairs(cands) do
            if not taken[c.quest] and c.money <= o.limit and o.fits(spent + c.money) then
                local score = (c.money + o.trip(c, out)) * (o.kept and o.kept[c.quest] and 0.8 or 1)   -- (it changes for a fifth, not a copper)
                if not at or score < at or score == at and c.name < best.name then best, at = c, score end
            end
        end
        if not best then break end
        taken[best.quest], out[#out + 1] = true, best
        spent, sum = spent + best.money, sum + at
    end
    return out, spent, sum, cheapest
end

-- The steps for one to buy: the writ, what it asks for, and its customer. c: WR.Pick's, with id, needs; house: { points };
-- coin -> steps
function WR.BuySteps(c, house, title, coin)
    local to = WR.ToWords(c.who)
    local why = string.format("%s counts the %s you fulfil. %s: about %s in all, to %s.", tostring(title or "Your quest"), noun((WR.Split(c.name)), 2),
        tostring(c.what), coin(c.money), tostring(to))
    local steps, deps = {}, {}
    local function buy(key, id, name, n, price, more)
        local function words(k, cost) return string.format("Buy %s%s at the auction house (about %s%s)", k > 1 and k .. " " or "", name, coin(cost or 0), more or "") end
        local cost = math.ceil(price * n)
        steps[#steps + 1] = { key = key, kind = "buy", points = house.points, cost = cost, title = title, writ = c.quest, text = words(n, cost), because = why,
            keeps = { id = id, count = n, reason = "for " .. c.name }, details = { why, "The price there changes: look before you buy." },
            buys = { item = id, name = name, need = n, price = price, from = "ah", bank = "add", words = words } }
        deps[#deps + 1] = key
    end
    buy("writ:buy:" .. c.id, c.id, c.name, 1, c.writ, string.format(", %s with what it asks for", coin(c.money)))
    for _, need in ipairs(c.needs) do
        if need.miss > 0 then buy(string.format("writ:item:%d:%d", c.quest, need.id), need.id, need.name, need.miss, need.price) end
    end
    steps[#steps + 1] = WR.ToStep(c, deps, title)
    return steps
end
-- Its customer, for one that isn't in your log yet (then its own hand-in stands there).
function WR.ToStep(w, deps, title)
    if not (w.who and #w.who.points > 0 and w.quest) then return nil end
    return { key = "writ:to:" .. w.quest, kind = "turnin", points = w.who.points, npcs = { w.who.name }, deps = deps, title = title, writ = w.quest,
        text = string.format("%s: hand in \"%s\"", tostring(w.who.name), w.name), because = "Each one is handed in to a customer of its own.",
        details = { "Read it first: right-click it in your bags. Its quest is handed in here." } }
end

-- The steps for a writ to read: out of the bank first when it lies there. -> steps
function WR.ReadSteps(w, title)
    local why = string.format("%s counts the %s you fulfil: %s.", tostring(title or "Your quest"), noun((WR.Split(w.name)), 2), w.words)
    local key = "writ:read:" .. w.id
    local read = { key = key, kind = "use", anywhere = true, writ = w.id, title = title, text = "Read " .. w.name,
        because = why, keeps = { id = w.id, count = 1, reason = "for " .. tostring(title or "your quest") },
        details = { why, "Right-click it in your bags: it begins a quest, and that quest has steps of its own.", "Flow doesn't read it for you." } }
    if not w.inBank then return { read } end
    read.deps = { "writ:bank:" .. w.id }
    return { { key = read.deps[1], kind = "merchant", bank = true, writ = w.id, title = title, fetch = { [w.id] = 1 },
        text = string.format("Bank: take out %s", w.name), because = why, details = { why } }, read }
end

-- The steps of a writ's quest in your log (its objectives, its hand-in) wait with this reason; what it would buy goes (a
-- step to buy that waits says "you have the money now" when you do, and Flow doesn't send you to buy this). -> how many
function WR.Block(list, quest, why, short)
    local n = 0
    for i = #list, 1, -1 do
        local g = list[i]
        local key = type(g.key) == "string" and g.key or ""
        if tonumber(key:match("^qbuy:(%d+):")) == quest then table.remove(list, i)
        elseif tonumber(key:match("^(%d+):")) == quest and not g.helping then
            g.blockedBy, g.blockedShort, g.blockIcon, g.canPick, n = why, short, nil, true, n + 1
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- The game
-------------------------------------------------------------------------------

function WR.Families()
    local out, seen = {}, {}
    local function add(f) if not seen[f] then seen[f] = true; out[#out + 1] = f end end
    for _, f in ipairs(WR.KNOWN) do add(f) end
    for f in pairs(ns.db.writs and ns.db.writs.families or {}) do add(f) end
    return out, seen
end

-- What you have, by number: { { id, name, inBank } }, your bags first.
function WR.Items()
    local out, seen = {}, {}
    ns.disposition:EachBagItem(function(_, _, link)
        local id, name = tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")
        if id and name and not seen[id] then seen[id] = true; out[#out + 1] = { id = id, name = name, n = tonumber(safe(ns.api.Count(id))) or 1 } end
    end)
    for id, n in pairs(ns.db.bank and ns.db.bank.items or {}) do
        if type(id) == "number" and not seen[id] and (tonumber(n) or 0) > 0 then
            local name = ns.itemName.Game(id)
            if name then seen[id] = true; out[#out + 1] = { id = id, name = name, n = n, inBank = true } end
        end
    end
    return out
end

-- The quest a thing begins, or nil.
function WR.QuestOf(id)
    local ok, list = pcall(ns.starterItems.QuestsOf, id)
    return ok and type(list) == "table" and list[1] or nil
end
function WR.Raw(quest)
    local ok, raw = pcall(ns.quests.QuestieGet, ns.quests, "GetQuest", quest)
    return ok and type(raw) == "table" and raw or nil
end
-- The game's own objectives of a quest, in your log or not (it may have to fetch them: asked once).
local asked = {}
function WR.Objectives(quest)
    local ok, objs = pcall(ns.stepTip.Objectives, quest)
    if ok and type(objs) == "table" and #objs > 0 then return objs end
    if not asked[quest] and C_QuestLog and C_QuestLog.RequestLoadQuestByID then asked[quest] = true; pcall(C_QuestLog.RequestLoadQuestByID, quest) end
    return {}
end

-- How many of an item are yours to use, bags and bank: not what your crafting plans or another step count on. own: its quest
-- is in your log, so what's kept is kept for it.
function WR.Have(id, own)
    local bags, bank = tonumber(safe(ns.api.Count(id))) or 0, tonumber(ns.skillPlan.BankCount(id)) or 0
    if own then return bags + bank end
    local fb, fk = ns.crateShare.Free(bags, bank, (ns.crateShare.Held(id)))
    return fb + fk
end

-- How you'd make `n` of an item, by a recipe of yours, or nil: { prof, recipe, reagents, short = what's missing }.
function WR.Make(id, n)
    local prof, recipe = ns.keepCorner.MadeBy(id, ns.db.crafting)
    local r = prof and ns.db.crafting[prof].recipes[recipe]
    if not (r and type(r.reagents) == "table" and next(r.reagents)) or r.partial then return nil end
    local make = { prof = prof, recipe = recipe, reagents = r.reagents, n = n, short = {} }
    for rid, q in pairs(r.reagents) do
        local miss = q * n - WR.Have(rid)
        if miss > 0 then make.short[#make.short + 1] = { n = miss, name = ns.itemName.InStep(rid, true) } end
    end
    table.sort(make.short, function(a, b) return a.name < b.name end)
    return make
end
function WR.Price(id) return ns.disposition.BuyBackEach(id, "item:" .. id) end

-- What a writ's quest asks for besides the writ. { { id, name, n, have, price, make } }; without quest data, by the writ's own
-- name ("Craftsman's Writ: Mana Potion").
function WR.Needs(w)
    local raw, objs, out = w.quest and WR.Raw(w.quest), w.quest and WR.Objectives(w.quest) or {}, {}
    local function add(id, name, n)
        local have = id and WR.Have(id, w.inLog) or 0
        local miss = math.max(1, (n or 1) - have)
        out[#out + 1] = { id = id, name = name, n = n, have = have, price = id and WR.Price(id), make = id and WR.Make(id, miss) }
    end
    for i, od in ipairs(raw and raw.ObjectiveData or {}) do
        if od.Type == "item" and od.Id and (w.inLog or od.Id ~= w.id) then
            local okI, item = pcall(ns.quests.QuestieGet, ns.quests, "GetItem", od.Id)
            local name = okI and type(item) == "table" and item.name or od.Id ~= w.id and w.what
            add(od.Id, name or ns.itemName.InStep(od.Id, true), tonumber(objs[i] and safe(objs[i].numRequired)))
        end
    end
    if #out == 0 and w.what then
        local _, _, id = ns.crateSteps.Stock(w.what)
        add(id, w.what, nil)
    end
    return out
end

-- Who takes a writ's quest: { name, points, zone }, or nil when the quest data has no place for them.
local people = {}
function WR.Customer(quest)
    if not quest then return nil end
    if people[quest] then return people[quest] end
    local Q, name, tables = ns.quests, nil, {}
    local fin = Q.FinisherOf(WR.Raw(quest))
    for _, e in ipairs({ { "GetNPC", fin.NPC }, { "GetObject", fin.GameObject } }) do
        for _, id in ipairs(e[2] or {}) do
            local who = Q:QuestieGet(e[1], id)
            if who and who.spawns then name = name or who.name; tables[#tables + 1] = who.spawns end
        end
    end
    local points = {}
    for _, p in ipairs(#tables > 0 and Q.SpreadPoints(tables, 3) or {}) do
        local cont, wx, wy = ns.nav:ToWorld(p.map, p.x, p.y)
        if wx then points[#points + 1] = { map = p.map, x = p.x, y = p.y, cont = cont, wx = wx, wy = wy, npc = name } end
    end
    if not (name and points[1]) then return nil end
    people[quest] = { name = name, points = points, zone = ns.mapOverlay.ZoneName(points[1]) }
    return people[quest]
end

-- The quests you put on your route yourself, whichever way: { [quest] = true }.
function WR.Asked()
    local out, F, OQ = {}, ns.focus, ns.onlyQuest
    local function line(e)
        if e.dungeon then return end
        local own = F.QuestOf(e.key)
        if own then out[own] = true end
        for _, id in ipairs(e.quest and F.IdsOf(e) or {}) do out[id] = true end
    end
    for _, e in ipairs(ns.picks.List()) do line(e) end
    if F.Active() then for _, e in ipairs(ns.db.nav.focus or {}) do line(e) end end
    if OQ.On() then for id in pairs((OQ.Quests())) do out[id] = true end end
    for id, on in pairs(ns.flowPlan.State().quests or {}) do if on then out[id] = true end end
    return out
end

-- Where you go anyway: you, and the plan's steps but for the writs' own. -> places, is there a plan, the quest of its first step
function WR.Bases(mine)
    local N, out = ns.nav, {}
    local me = N:PlayerPos()
    if me and me.wx then out[1] = me end
    local plan = N.plan or {}
    for _, s in ipairs(plan) do
        local g = s.goal
        if g and not g.writ and not mine[ns.focus.QuestOf(g.key) or 0] and s.point and s.point.wx then out[#out + 1] = s.point end
    end
    local g = plan[1] and plan[1].goal
    return out, #plan > 0, g and (g.writ or ns.focus.QuestOf(g.key)) or nil
end
-- Pure: is a customer on the way? was: it's on your route for that already. -> true / false
function WR.IsNear(points, bases, was)
    local most = was and WR.NEAR_KEEP or WR.NEAR
    for _, p in ipairs(points or {}) do
        for _, b in ipairs(bases) do
            if p.cont == b.cont and (p.wx - b.wx) ^ 2 + (p.wy - b.wy) ^ 2 <= most ^ 2 then return true end
        end
    end
    return false
end

-- asked: it's on your route by your own hand, so what its quest gives doesn't limit what it may cost.
local function judged(w, me, asked)
    local raw = w.quest and WR.Raw(w.quest)
    w.done = w.quest and not w.inLog and ns.quests:IsCompleted(w.quest) and true or nil
    w.level = not w.inLog and raw and tonumber(raw.requiredLevel) or nil
    w.needs = WR.Needs(w)
    w.who = WR.Customer(w.quest)
    w.state, w.words, w.cost = WR.Judge(w, me, function(cost) return cost <= WR.CHEAP and ns.rareDrops.Fits(cost, not asked and w.quest or nil) end,
        ns.Money, not ns.questBuy.On())
    return w
end

-------------------------------------------------------------------------------
-- The ones the auction house has
-------------------------------------------------------------------------------
-- Which things in Flow's prices are writs isn't written down anywhere here: their names are asked of the quest data, a few a
-- frame, once you've asked for such a quest, and again after a visit to the auction house.
WR.found = {}     -- [item] = { id, name, what, family, quest, level }
local looked, scanning, scanned = {}, false, false
local function questieDB()
    local L = QuestieLoader
    local ok, db = pcall(function() return L and L:ImportModule("QuestieDB") end)
    return ok and type(db) == "table" and type(db.QueryItemSingle) == "function" and db or nil
end
function WR.Look()
    if scanning or scanned or (ns.tests and ns.tests.running) then return end
    local db = questieDB()
    if not db then return end
    scanning = true
    ns.perf.Spread("writs at the auction house", function(breathe)
        local _, known = WR.Families()
        local ids = {}
        for _, l in pairs(ns.db.ah and ns.db.ah.now or {}) do
            for id in pairs(type(l) == "table" and l.p or {}) do if not looked[id] then ids[#ids + 1] = id end end
        end
        for _, id in ipairs(ids) do
            local ok, name = pcall(db.QueryItemSingle, id, "name")
            local family, what = WR.Split(ok and name or nil)
            if family and known[family] then
                local quest = WR.QuestOf(id)
                local raw = quest and WR.Raw(quest)
                if raw then WR.found[id] = { id = id, name = name, what = what, family = family, quest = quest, level = tonumber(raw.requiredLevel) } end
            end
            looked[id] = true
            breathe()
        end
    end, function(ok, err)
        scanning, scanned = false, true
        if not ok then ns:Log("nav", "writs at the auction house: " .. tostring(err)) end
        if next(WR.found) then ns.nav.RequestCollect(WR.WHY) end
    end)
end
ns:On("AUCTION_HOUSE_CLOSED", function() scanned = false end)

-- The auction houses you'd buy at, each with its own prices: your side's, and the neutral one while you're in its town.
-- -> { { points, secs, price(id) -> copper or nil } }
function WR.Houses(bases)
    local AH, BW, spots, out = ns.auction, ns.buyWays, { own = {}, neutral = {} }, {}
    for _, p in ipairs(ns.craftPlan.HousePoints()) do
        local cont, wx, wy = ns.nav:ToWorld(p.map, p.x, p.y)
        local l = AH.NeutralSpot(p) and spots.neutral or spots.own
        if wx then l[#l + 1] = { map = p.map, x = p.x, y = p.y, npc = p.npc, cont = cont, wx = wx, wy = wy } end
    end
    for _, name in ipairs({ "own", "neutral" }) do
        local _, secs = BW.Detour(spots[name], bases, ns.nav.TripSpeed())
        if secs and (name == "own" or AH.InNeutralTown()) then
            out[#out + 1] = { points = spots[name], secs = secs, price = function(id)
                local p, at = AH:PriceAt(id, name == "neutral")
                return type(p) == "number" and p > 0 and type(at) == "number" and time() - at <= WR.FRESH and p or nil
            end }
        end
    end
    return out
end

-- The ones to buy for a quest you asked for: n of them. has: { [quest] = true }: in your log or your bags already.
-- -> WR.Pick's chosen, the house, why there are none
function WR.Buy(family, n, has, me, bases)
    if n <= 0 then return {} end
    if not ns.questBuy.On() then return {}, nil, "to buy one, tick \"Offer the auction house for a quest's materials\" in Flow Settings" end
    WR.Look()
    local BW, kept = ns.buyWays, ns.db.writs.buying or {}
    local perHour, speed = BW.PerHour(), ns.nav.TripSpeed()
    local best, cheapest
    for _, house in ipairs(WR.Houses(bases)) do
        local cands = {}
        for _, f in pairs(WR.found) do
            local writ = f.family == family and not has[f.quest] and (f.level or 0) <= me.level and not ns.quests:IsCompleted(f.quest) and house.price(f.id)
            local who = writ and WR.Customer(f.quest)
            if who then
                local c = { quest = f.quest, id = f.id, name = f.name, what = f.what, who = who, writ = writ, items = 0, needs = {} }
                -- (Every one seen in the game asked for one; its quest says so once it's read.)
                for _, od in ipairs((WR.Raw(f.quest) or {}).ObjectiveData or {}) do
                    if od.Type == "item" and od.Id and od.Id ~= f.id and c then
                        local miss = math.max(0, 1 - WR.Have(od.Id))
                        local price = miss > 0 and house.price(od.Id) or 0
                        if not price then c = nil
                        else
                            c.needs[#c.needs + 1] = { id = od.Id, name = ns.itemName.InStep(od.Id, true), miss = miss, price = price }
                            c.items = c.items + price * miss
                        end
                    end
                end
                if c and #c.needs > 0 then cands[#cands + 1] = c end
            end
        end
        local list, spent, sum, low = WR.Pick(cands, n, { limit = WR.CHEAP, kept = kept, fits = function(all) return ns.rareDrops.Fits(all) end,
            trip = function(c, chosen)
                local from = {}
                for _, b in ipairs(bases) do from[#from + 1] = b end
                for _, x in ipairs(chosen) do from[#from + 1] = x.who.points[1] end
                local _, secs = BW.Detour(c.who.points, from, speed)
                return BW.Fare(secs or 2 * BW.SEA, c.money, perHour)
            end })
        if low and (not cheapest or low.money < cheapest.money) then cheapest = low end
        sum = sum + BW.Fare(house.secs, spent, perHour)
        if #list > 0 and (not best or #list > #best.list or #list == #best.list and sum < best.sum) then best = { list = list, sum = sum, house = house } end
    end
    if best then return best.list, best.house end
    if cheapest then
        return {}, nil, string.format("the cheapest to buy, %s, comes to about %s: more than Flow sends you to spend on it", tostring(cheapest.what), ns.Money(cheapest.money))
    end
    return {}, nil, scanning and "Flow is still looking through its prices" or "none to buy at a price Flow has seen in the last 2 days: open the auction house once"
end

-- The making of what a writ in your log asks for: a step while everything for it is yours. -> step or nil
function WR.MakeStep(w, title)
    for _, need in ipairs(w.needs) do
        local m = need.make
        if m and #m.short == 0 and need.have < (need.n or 1) then
            return { key = string.format("writ:make:%d:%d", w.quest, need.id), kind = "craft", anywhere = true, weight = 0.5, writ = w.id or w.quest,
                prof = m.prof, recipe = m.recipe, makeCount = m.n, planned = m.n, reagents = m.reagents, title = title,
                keeps = { id = need.id, count = need.n or 1, reason = "for " .. w.name },
                text = string.format("Make %d x %s for %s", m.n, m.recipe, w.name), because = "Its quest asks for it, and you have what it's made from.",
                details = { "Quest: " .. w.name, string.format("With your %s, from what you have.", m.prof) } }, need.id
        end
    end
end

function WR.Level() return tonumber(safe(UnitLevel("player"))) or 0 end

WR.last, WR.watch, WR.on = {}, {}, {}

-- As the steps are gathered, before any route of your own chooses among them (Nav.lua N:Collect): the steps of the writs in
-- your log go with the quest that counts them, so "Only this quest" has them too.
function WR.Link(list)
    local _, known = WR.Families()
    local mine, counts = {}, {}
    for _, g in ipairs(list) do
        local key = type(g.key) == "string" and not g.helping and g.key or ""
        local family = WR.Split(g.title)
        if family and known[family] then
            if key:find("^%d+:") or key:find("^qbuy:") then mine[family] = mine[family] or {}; table.insert(mine[family], g) end
        elseif key:find("^%d+:%d+$") and not g.item then counts[#counts + 1] = g end
    end
    if not next(mine) then return end
    for _, g in ipairs(counts) do
        local family = ns.crateSteps.FamiliesIn(ns.crateSteps.Words(g), (WR.Families()))[1]
        if family and mine[family] then
            local deps, has = {}, {}
            for _, d in ipairs(g.deps or {}) do deps[#deps + 1] = d; has[d] = true end
            for _, x in ipairs(mine[family]) do
                if not has[x.key] then deps[#deps + 1] = x.key end
                x.inGroup = x.inGroup or g.key   -- (put first, they lead: Picks.lua PK.StepsOf)
            end
            g.deps = deps
        end
    end
end

-- Before each plan (Nav.lua N:Collect).
function WR.Apply(list)
    local last, watch, words = {}, {}, {}
    for _, g in ipairs(list) do
        if type(g.key) == "string" and g.key:match("^%d+:%d+$") and not g.helping and not g.item then words[#words + 1] = g end
    end
    local items = WR.Items()
    local fams, known = WR.Families()
    -- (A family not seen before: things that begin a quest, by the words of an objective of yours.)
    for _, it in ipairs(items) do
        local f = WR.Split(it.name)
        if f and not known[f] and not ns.crates.Kind(it.name) then
            for _, g in ipairs(words) do
                if #ns.crateSteps.FamiliesIn(ns.crateSteps.Words(g), { f .. "s" }) > 0 and WR.Split(g.title) ~= f and WR.QuestOf(it.id) then
                    known[f], fams[#fams + 1] = true, f
                    ns.db.writs.families[f] = true
                    break
                end
            end
        end
    end
    -- The writs in your log, and the objectives that count them.
    local mine, logs, groups = {}, {}, {}
    for q in pairs(ns.quests:LogIds() or {}) do
        local raw = WR.Raw(q)
        local name = raw and raw.name or ns.filledCrates.Title(q)
        local f, what = WR.Split(name)
        if f and known[f] then
            mine[q] = f
            logs[f] = logs[f] or {}
            table.insert(logs[f], { name = name, what = what, quest = q, inLog = true })
        end
    end
    local counted = {}
    for _, g in ipairs(words) do
        local family = ns.crateSteps.FamiliesIn(ns.crateSteps.Words(g), fams)[1]
        -- (Not a writ's own quest, whose words name the writ too.)
        if family and WR.Split(g.title) ~= family then counted[family] = true; groups[#groups + 1] = { g = g, family = family } end
    end
    for f in pairs(logs) do if not counted[f] then groups[#groups + 1] = { family = f } end end
    WR.asked, WR.on = nil, {}
    if #groups == 0 then WR.last, WR.watch = last, watch return end

    local asked, me = WR.Asked(), { level = WR.Level() }
    WR.asked = {}
    local bases, planned, leads = WR.Bases(mine)
    local near, buying = {}, {}
    local was = ns.db.writs.near or {}
    local present = {}
    for _, g in ipairs(list) do if type(g.key) == "string" then present[g.key] = true end end
    local function put(s, key)
        if not s or present[s.key] then return end
        present[s.key] = true
        local points = s.points
        s = ns.crateSteps.Placed(s)
        if points then s.points = points end   -- (Placed: where you stand, or a bank)
        s.provider, s.inGroup = "writs", key
        list[#list + 1] = s
    end
    for _, e in ipairs(groups) do
        local g, family = e.g, e.family
        local o = { left = g and ns.crateSteps.Left(g) or 0, family = family, writs = {}, sealed = 0, asked = g and asked[ns.focus.QuestOf(g.key)] or nil }
        if o.asked then WR.asked[family] = true end
        local has = {}
        local function add(w)
            local own = w.quest and asked[w.quest] or nil
            w = judged(w, me, o.asked or own)
            w.own = own
            local q = w.quest
            local close = not (o.asked or own) and WR.CAN[w.state] and q and w.who ~= nil
                and (WR.IsNear(w.who.points, bases, was[q]) or was[q] and (not planned or leads == q))   -- (on your way there, or just loaded: it stays)
            if close then near[q] = true end
            w.on = (o.asked or own or close) and true or false
            if w.on and q then WR.on[q] = true end
            if q then has[q] = true end
            o.writs[#o.writs + 1] = w
        end
        for _, w in ipairs(logs[family] or {}) do add(w) end
        for _, it in ipairs(g and items or {}) do
            local f, what = WR.Split(it.name)
            if f == family then
                local q = WR.QuestOf(it.id)
                if not (q and has[q]) then add({ id = it.id, name = it.name, what = what, quest = q, inBank = it.inBank }) end
            elseif WR.IsSealed(it.name, family) then o.sealed = o.sealed + math.max(1, it.n or 1) end
        end
        table.sort(o.writs, function(a, b) return a.name < b.name end)
        local house
        if o.asked then
            local ready = 0
            for _, w in ipairs(o.writs) do if WR.CAN[w.state] then ready = ready + 1 end end
            o.buy, house, o.noBuy = WR.Buy(family, o.left - ready, has, me, bases)
            for _, c in ipairs(o.buy) do buying[c.quest] = true; WR.on[c.quest] = true end
        end
        local plan = WR.Plan(o, ns.Money)
        if g then
            g.blockedBy, g.blockedShort, g.canPick = plan.why, plan.short, true
            g.details = g.details or {}
            local line = string.format("Nothing to do at the one who gave you this: each %s begins a quest of its own, and handing that in counts.", noun(family, 1))
            if g.details[1] ~= line then
                table.insert(g.details, 1, line)
                if not o.asked then table.insert(g.details, 2, WR.HOW) end
            end
            for _, w in ipairs(plan.read) do
                local steps = WR.ReadSteps(w, g.title)
                for _, s in ipairs(steps) do put(s, g.key) end
                put(WR.ToStep(w, { steps[#steps].key }, g.title), g.key)
            end
            for _, c in ipairs(plan.buy) do for _, s in ipairs(WR.BuySteps(c, house, g.title, ns.Money)) do put(s, g.key) end end
        end
        for _, w in ipairs(o.writs) do
            for _, need in ipairs(w.needs) do
                if need.id then watch[need.id] = true end
                for rid in pairs(need.make and need.make.reagents or {}) do watch[rid] = true end
            end
            if w.inLog then
                if not w.on then WR.Block(list, w.quest, WR.LeftWords(w, family, ns.Money), WR.SHORT)
                elseif w.state == "dear" and not w.own then
                    WR.Block(list, w.quest, w.words .. ": more than Flow sends you to spend on it", "too dear")
                elseif w.state == "make" then
                    local s, id = WR.MakeStep(w, w.name)
                    if s then
                        -- (Not bought as well.)
                        for i = #list, 1, -1 do
                            if list[i].item == id and type(list[i].key) == "string" and list[i].key:find("^qbuy:" .. w.quest .. ":") then table.remove(list, i) end
                        end
                        put(s, g and g.key)
                    end
                end
            end
        end
        last[#last + 1] = { g = g, o = o, plan = plan }
    end
    ns.db.writs.near, ns.db.writs.buying = near, buying
    WR.last, WR.watch = last, watch
    WR.Settle(items)
end

-- What Flow does with the writs in your bags goes by which are on your route: decided again when that changed.
local settled = {}
function WR.Settle(items)
    local changed = {}
    for _, it in ipairs(items) do
        local q = WR.Split(it.name) and WR.QuestOf(it.id)
        if q then
            local now = WR.Wants(it.name, q)
            if settled[it.id] ~= now then settled[it.id], changed[it.id] = now, true end
        end
    end
    ns.disposition.ForgetItems(changed)
end

-------------------------------------------------------------------------------
-- A writ by itself: offered, on its tooltip, in your bags
-------------------------------------------------------------------------------
-- Is this one of the family, and is it wanted: on your route, or its quest counts for one you put there? -> true / false, nil: no writ
function WR.Wants(name, quest)
    local f = WR.Split(name)
    local _, known = WR.Families()
    if not (f and known[f]) then return nil end
    return WR.on[quest] == true or WR.asked ~= nil and WR.asked[f] == true
end

-- What there is to know of one before you take it: { quest, family, what, who, needs, cost (what's still to buy), done }.
function WR.About(name, quest, id)
    local f, what = WR.Split(name)
    local _, known = WR.Families()
    if not (f and known[f] and quest) then return nil end
    local a = { quest = quest, family = f, what = what, who = WR.Customer(quest), done = ns.quests:IsCompleted(quest) and true or nil,
        inLog = ns.quests:InLog(quest) and true or nil }
    a.needs, a.cost = WR.Needs({ id = id, name = name, what = what, quest = quest, inLog = a.inLog }), 0
    for _, n in ipairs(a.needs) do
        local miss = math.max(0, (n.n or 1) - n.have)
        a.short = a.short or miss > 0
        a.cost = a.cost and (miss == 0 and a.cost or n.price and a.cost + n.price * miss) or nil
    end
    return a
end
-- Pure: its words. sale: what the writ itself goes for at the auction house (nil: not known). -> one line, { the rest }
function WR.TipLines(a, sale, coin)
    if a.done then return "Its quest is done, and each counts once.", {} end
    local to, names = WR.ToWords(a.who), {}
    for _, n in ipairs(a.needs) do if n.name ~= nil and n.id ~= nil then names[#names + 1] = n.name end end
    local parts = { to and "To " .. to or "Flow doesn't know its customer" }
    local need = #names > 0 and table.concat(names, " and ") or a.what
    parts[#parts + 1] = string.format("asks for %s (%s)", tostring(need), not a.short and "you have it" or a.cost and "about " .. coin(a.cost) or "none seen for sale")
    if sale then parts[#parts + 1] = "sells for about " .. coin(sale) end
    local more = {}
    if WR.PAYS[a.family] then more[1] = "It pays " .. WR.PAYS[a.family] .. ", once for each writ." end
    more[#more + 1] = "Reading it begins a quest; Flow leaves taking it to you."
    return table.concat(parts, "; "), more
end
ns:Register("itemTipPart", "writ", { order = 13, write = function(tt, link, id)
    local name = id and type(link) == "string" and link:match("%[(.-)%]")
    if not (name and WR.Split(name)) then return end
    local a = WR.About(name, WR.QuestOf(id), id)
    if not a then return end
    local line, more = WR.TipLines(a, ns.disposition:AuctionPrice(link), ns.Money)
    tt:AddLine(line, 0.6, 0.9, 1, true)
    for _, l in ipairs(more) do tt:AddLine(l, 0.75, 0.8, 1, true) end
end })

-- Why auto accept leaves a writ's quest to you (AutoTurnIn.lua), or nil: not a writ, or one on your route.
function WR.OfferWords(quest, title)
    if not quest or WR.Wants(title, quest) ~= false then return nil end
    local a = WR.About(title, quest)
    if not a then return nil end
    return (WR.LeftWords({ who = a.who, cost = a.cost }, a.family, ns.Money):gsub("^left to you: ", "yours to take or not: "))
end

-- One you don't want: for sale when that's worth it, else kept as before (BagSweep.lua). -> a verdict or nil
function WR.Verdict(i)
    if not i.id or i.bound or i.gear or not WR.Split(i.name) then return nil end
    local quest = WR.QuestOf(i.id)
    if not quest or WR.Wants(i.name, quest) ~= false or ns.quests:InLog(quest) then return nil end
    local v = ns.disposition.SaleOf(i, "its quest isn't on your route: put it there and it's kept")
    return v and v.action == "ah" and v or nil
end
ns:Register("disposition", "writNotWanted", { order = 1.955, check = function(i) return WR.Verdict(i) end })

-- A writ opened, read, bought or put away, or what one asks for: the route is worked out again. -> the bags' signature
function WR.Signature(items, watch, fams)
    local out = {}
    for _, it in ipairs(items) do
        local mine = watch[it.id]
        for _, f in ipairs(fams) do mine = mine or WR.Split(it.name) == f or WR.IsSealed(it.name, f) end
        if mine then out[#out + 1] = it.id .. "=" .. tostring(it.n) .. (it.inBank and "b" or "") end
    end
    table.sort(out)
    return table.concat(out, ";")
end
local sig
ns:On("BAG_UPDATE_DELAYED", function()
    if #WR.last == 0 then sig = nil return end
    local now, was = WR.Signature(WR.Items(), WR.watch, (WR.Families())), sig
    sig = now
    if was and was ~= now then ns.nav.RequestCollect(WR.WHY) end
end)

-- The diagnostics ("--- writs").
function WR.Lines()
    local n = 0
    for _ in pairs(WR.found) do n = n + 1 end
    local out = { string.format("Flow: quests that count other quests, begun by things in your bags: %d; cheap to buy is %s at most, and within %s; %d in Flow's prices", #WR.last,
        ns.Money(WR.CHEAP), ns.rareDrops.BudgetWords(), n) }
    for _, l in ipairs(WR.last) do
        out[#out + 1] = string.format("  %s [%s]: %d to go, %d sealed, %s; %s", tostring(l.g and l.g.title or l.o.family), tostring(l.g and l.g.key or "no quest counts them"),
            l.o.left, l.o.sealed, l.o.asked and "you put it on your route" or "left to you", l.plan.why)
        for _, w in ipairs(l.o.writs) do
            out[#out + 1] = string.format("    %s [%s] quest %s%s: %s, %s; to %s; %s", w.name, tostring(w.id or "not looked up"), tostring(w.quest or "not known"),
                w.inLog and ", in your log" or w.inBank and ", in your bank" or "", w.state, w.words, tostring(WR.ToWords(w.who)),
                w.own and "you put it on your route" or w.on and "on your route" or "left to you")
            for _, need in ipairs(w.needs) do
                out[#out + 1] = string.format("      asks for %s %s [%s]: %d free to use, %s", need.n and tostring(need.n) or "(the game hasn't said how many)", tostring(need.name),
                    tostring(need.id or "no number"), need.have, need.price and ns.Money(need.price) .. " each" or "no price seen")
            end
            -- (What one pays isn't known: the game says it for a quest in your log.)
            if w.inLog then
                local okX, xp = pcall(function() return safe(GetQuestLogRewardXP(w.quest)) end)
                local okM, money = pcall(function() return safe(GetQuestLogRewardMoney(w.quest)) end)
                out[#out + 1] = string.format("      the game says it pays %s XP and %s", okX and tostring(xp) or "?", okM and tonumber(money) and ns.Money(money) or "?")
            end
        end
        for _, w in ipairs(l.plan.read) do out[#out + 1] = "    to read: " .. w.name end
        for _, c in ipairs(l.plan.buy) do
            out[#out + 1] = string.format("    to buy: %s [%d], %s and %s for what it asks, to %s", c.name, c.id, ns.Money(c.writ), ns.Money(c.items), tostring(WR.ToWords(c.who)))
        end
        if l.o.noBuy then out[#out + 1] = "    none to buy: " .. l.o.noBuy end
    end
    return out
end
