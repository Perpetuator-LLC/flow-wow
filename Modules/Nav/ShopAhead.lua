-------------------------------------------------------------------------------
-- Flow - Nav/ShopAhead.lua
-- What the steps ahead ask for is bought on the way there (26.53.189).
--
-- "it seems to only apply that buy what you need to specific scenarios ... I feel like it should be more of a global option ...
-- Flow should have just told me stop and pick up these mats. ... What do we need to get it at the auction house? Where are we
-- going? How are we getting there? And then just tell me to buy it before I get down there."
-- In Thunder Bluff, beside its auction house, the route said to fly to Gadgetzan, to a cook who wants eggs, clams and cheese.
--
-- Before each plan (Nav.lua N:Collect, SA.Apply) the steps of the route are asked what they take:
--   1. What is needed: the registry `stepNeeds`. Each source is asked about a step and says what it takes, or nothing. The quests
--      that teach a profession, the quests to pick up and those in your log are sources below; crafts have their own plan.
--   2. What you have: bags, bank, mail. A thing two steps want is counted once (SA.Share).
--   3. Whether to buy (SA.Judge): for a profession you're raising with buying on, whenever you can spare it. For any other quest
--      only when it costs less than the time gathering takes, and not when its things come along with other steps.
--   4. Where (SA.Place): the route is planned without these steps, and each goes in where it costs the least way before the first
--      step that needs it: a stop in the town you're in before the flight, never a long way back.
-- One step a place, whatever it's for. It says what it buys (`parts`, each with goal.buys), so Flow Auctions lists it all.
--
-- A step that has come up stays until it's bought or you leave that place (SA.Track). Leave without buying and it doesn't come back
-- there. What a step takes is kept, however it got into your bags, and what's bought for it until the quest is done (SA.Spoken).
-- One switch: "Buy what my route needs" (QuestBuy.lua); off, nothing is bought, and what you have is kept all the same.
-------------------------------------------------------------------------------

local _, ns = ...
local SA = {}
ns.shopAhead = SA
local P = ns.planner

SA.LOOK = 20         -- steps of the route looked ahead
SA.MUST_SECS = 600   -- a detour for a profession you're raising may take this long ...
SA.SECS = 180        -- ... and for any other quest this long
SA.STAY = 1.5        -- a step that has come up may take this many times as long
SA.TRY = 8           -- places weighed exactly, the best by straight lines
SA.SAME = 150        -- yards: places this near in cost are the same, and the first is taken
SA.FIRST = 1000      -- a step asked to go first keeps its place unless going after it costs this many yards more
SA.NEAR, SA.GONE = 600, 1200   -- yards: you were there; you've left
SA.DAYS = 14         -- days a thing bought ahead is kept, and a town you left without buying is remembered
SA.KILL, SA.WALK = 25, 8       -- seconds a kill and the walk to the next, where Flow hasn't seen yours
SA.CHANCE = 0.35     -- a drop's chance where it isn't known
SA.PICK = 30         -- seconds for a thing picked up in the world
local NONE = {}
local floor, max, min, huge = math.floor, math.max, math.min, math.huge

ns:OnLoad(function(saved) saved.nav.shop = saved.nav.shop or {} end)
ns:PerCharacter("nav.shop")   -- { offers, left, kept }: below
local function store()
    local nav = ns.db.nav
    nav.shop = nav.shop or {}
    local s = nav.shop
    s.offers, s.left, s.kept = s.offers or {}, s.left or {}, s.kept or {}
    return s
end

SA.asks = {}     -- [quest] = what a quest not taken yet asks for: { name, items } or false (nothing, or not known how many)
SA.how = {}      -- [quest] = how its things are got without buying (SA.LookAt), worked out one a frame
SA.each = {}     -- [step's key] = { secs = seconds one of its things takes, spots }
SA.groups = {}   -- [step's key] = what the step is made from (SA.Make)
SA.looked = {}   -- the last look: a line for each need (the diagnostics)
SA.last = {}     -- [step's key] = where the last plan put it
SA.way = {}      -- [item] = "ah" or "vendor", chosen last
SA.why = {}      -- [the key of a step that needs things] = why they aren't bought, when it's the price
ns:Register("testAside", "shop ahead", { of = function() return SA end, empty = { "asks", "how", "each", "groups", "looked", "last", "why", "way" }, none = { "after", "spoken", "spokenLast" } })
ns:Register("testAside", "shop ahead, saved", { of = function() return ns.db and ns.db.nav end, none = { "shop", "questBuy" } })

function SA.On() return ns.questBuy.On() end
SA.HOW = "untick \"Buy what my route needs\" in the Flow menu, Route (right-click the arrow)"

local function world(pt)
    if not pt then return nil end
    if pt.wx then return pt end
    local cont, wx, wy = ns.nav:ToWorld(pt.map, pt.x, pt.y)
    return wx and { cont = cont, wx = wx, wy = wy, map = pt.map, x = pt.x, y = pt.y, npc = pt.npc } or nil
end
local function placed(points)
    local out = {}
    for _, p in ipairs(points or NONE) do out[#out + 1] = world(p) end
    return out
end
local function yards(a, b) return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
local function apart(a, b) return a.cont ~= b.cont and huge or yards(a, b) end

-------------------------------------------------------------------------------
-- What you have of it (pure)
-------------------------------------------------------------------------------
-- needs: { { items = { { id, want } } } } in the route's order; held(id) -> { bags, bank, mail, coming }; claimed(id) -> how many
-- other steps keep. Each item gets: bags, bank, mail (on its way too) = what of it comes from there; left = what's still to get.
function SA.Share(needs, held, claimed)
    local pool = {}
    for _, need in ipairs(needs) do
        need.short = 0
        for _, it in ipairs(need.items) do
            local p = pool[it.id]
            if not p then
                local h, out = held(it.id, it.name), claimed and claimed(it.id) or 0
                p = { bags = h.bags or 0, bank = h.bank or 0, mail = (h.mail or 0) + (h.coming or 0) }
                p.all = p.mail
                for _, k in ipairs({ "bags", "bank" }) do local n = min(out, p[k]); p[k], out = p[k] - n, out - n end
                pool[it.id] = p
            end
            local left = it.want
            for _, k in ipairs({ "bags", "bank", "mail" }) do
                local n = min(left, p[k])
                it[k], p[k], left = n, p[k] - n, left - n
            end
            it.left, it.allMail = left, p.all
            need.short = need.short + left
        end
    end
    return needs
end

-------------------------------------------------------------------------------
-- Buy it? (pure)
-------------------------------------------------------------------------------
-- need: { must, short, missing = the name of a thing nobody is known to sell }; o: { cost, secs = the way there and back, budget,
--   pay = what the quest gives (nil: not known), offered = it has come up before, perHour,
--   gather = { secs (nil: no other way known), along } or nil (being looked at) }
-- -> bool, why: a word (SA.WHY)
function SA.Judge(need, o)
    if need.short <= 0 then return true, "have" end   -- (buying on or off: what's in the bank comes out)
    if need.off then return false, "off" end
    if need.missing then return false, "nowhere" end
    if o.cost > o.budget then return false, "dear" end
    if o.offered then return true, "offered" end
    if need.must then return true, "must" end
    if o.pay and o.cost > o.pay then return false, "pay" end
    if not o.gather then return false, "looking" end
    if o.gather.along then return false, "along" end
    if not o.gather.secs then return true, "only" end
    if o.cost + ns.buyWays.Fare(o.secs, o.cost, o.perHour) < o.gather.secs / 3600 * o.perHour then return true, "quicker" end
    return false, "gather"
end
SA.PART = { gather = true, along = true, pay = true }   -- (got some other way: what the bank has of it still comes along)
SA.WHY = {
    off = "buying is off for it", have = "you have it all", nowhere = "nobody known sells %s, and no price has been seen",
    dear = "more than you can spare", offered = "it has come up already", must = "you're raising the profession, with buying on",
    pay = "more than the quest gives", looking = "being looked at", along = "its things come along with other steps",
    only = "no other way to get it is known", quicker = "cheaper than the time it takes to gather", gather = "gathering it costs less",
    left = "you left without buying it", skipped = "you skipped it", later = "a town on the way after the crossing has an auction house",
    far = "no place to get it is near enough on the way", notYet = "the step that needs it is too far ahead", money = "you can't pay it yet",
}

-------------------------------------------------------------------------------
-- Its place in the route (pure)
-------------------------------------------------------------------------------
local function from(pt) return pt.lands or pt end   -- (a flight: where it puts you down)

-- The first step of the plan that needs it. keys: { [key] = true }; cont: where that step is, when it's over the sea (then it's
-- the crossing that leads there)
function SA.NeededAt(plan, keys, cont)
    for i, e in ipairs(plan or NONE) do
        if keys[e.goal.key] then return i end
        if cont ~= nil and e.goal.toCont == cont then return i end
    end
    return nil
end

-- plan: without it; points: where it can be got; need: the place of the step that needs it; me; o = { far(a, b) -> yards, most = yards
-- it may cost, first (a step asked to go first), picks = { [key] = true }, keys = { [key] = true } the steps that need it,
-- kept (it was the first step until now), stays(best, cost) -> bool: does it stay that for these yards (P.StaysFirst),
-- left = a place it isn't asked at again, late (a bank: the last one before it's needed) }
-- need: the step it's needed by; one more than the plan has: by none of them (BuyWhere.lua)
-- -> the place in the plan it goes before, the spot, the yards it costs, is there another town to get it in after that; or nil, nil, yards
function SA.Place(plan, points, need, me, o)
    local low = 1
    local function towards(g) local to = P.LeadsTo(g); return to ~= nil and o.keys[to] == true end   -- (the flight there)
    for i = 1, need - 1 do
        if o.picks and o.picks[plan[i].goal.key] and not towards(plan[i].goal) then low = i + 1 end
    end
    -- (Where you stand is a step being done: after it.)
    if low == 1 and need > 1 and not towards(plan[1].goal) and plan[1].goal.toCont == nil and apart(me, plan[1].point) <= 60 then low = 2 end
    local list = {}
    for at = low, need do
        local a, b = at > 1 and plan[at - 1].point or me, plan[at] and plan[at].point
        local s = from(a)
        for _, pt in ipairs(points) do
            if pt.cont == s.cont and (not b or pt.cont == b.cont) and not (o.left and apart(o.left, pt) <= SA.GONE) then
                list[#list + 1] = { at = at, pt = pt, a = a, b = b, guess = b and max(0, yards(s, pt) + yards(pt, b) - yards(s, b)) or yards(s, pt) }
            end
        end
    end
    table.sort(list, function(x, y)
        if x.guess ~= y.guess then return x.guess < y.guess end
        return x.at < y.at
    end)
    local straight, best, cheap, one = {}, nil, nil, nil
    for i = 1, min(#list, SA.TRY) do
        local c = list[i]
        straight[c.at] = straight[c.at] or c.b and o.far(c.a, c.b) or 0
        c.cost = max(0, o.far(c.a, c.pt) + (c.b and o.far(c.pt, c.b) or 0) - straight[c.at])
        if c.at == 1 and need > 1 and o.first and not (o.keys[o.first] or towards(plan[1].goal)) then c.cost = c.cost + SA.FIRST end
        cheap = min(cheap or huge, c.cost)
        if c.at == 1 and o.kept and (not one or c.cost < one.cost) then one = { c = c, cost = c.cost } end
        if c.at == 1 and o.kept then c.cost = max(0, c.cost - SA.SAME) end
        best = min(best or huge, c.cost)
    end
    if not best or best > o.most then return nil, nil, best end
    -- (26.53.291) First until now, and dearer there than its cheapest place: the rule every first step has says whether it stays.
    local won = one and one.cost > cheap + SA.SAME and one.cost <= o.most and o.stays and o.stays(cheap, one.cost) and one.c or nil
    local stays = won ~= nil
    for i = 1, stays and 0 or min(#list, SA.TRY) do
        local c = list[i]
        if not won or c.cost < won.cost or c.cost == won.cost and c.at < won.at then won = c end
    end
    -- Another town that's as near, sooner: there. What's bought is bought. (A bank keeps it as well: the last one.)
    for i = 1, stays and 0 or min(#list, SA.TRY) do
        local c = list[i]
        if o.late then
            if not (o.kept and won.at == 1) and c.cost <= best + SA.SAME and (c.at > won.at or c.at == won.at and c.cost < won.cost) then won = c end
        elseif c.at < won.at and c.cost <= best + SA.SAME and apart(c.pt, won.pt) > SA.GONE then won = c end
    end
    local later = false
    for _, c in ipairs(list) do if c.at >= won.at and apart(c.pt, won.pt) > SA.GONE and c.guess <= o.most then later = true end end
    return won.at, won.pt, won.cost, later
end

-------------------------------------------------------------------------------
-- The step (pure but for names and money's words)
-------------------------------------------------------------------------------
-- "Clamlette Surprise", "2 quests"
local function forWhat(needs)
    local had, n, one = {}, 0, nil
    for _, need in ipairs(needs) do if not had[need.title] then had[need.title] = true; n, one = n + 1, one or need.title end end
    return n == 1 and one or n .. " quests"
end
local function asking(need, many)
    local who = ns.bankFetch.To(need.who, need.place)
    return string.format("%s asks for %s", who or ("Your quest " .. need.title), many and "these" or "it")
end

-- group: { key, kind = "ah" | "vendor" | "bank" | "mail", points, npcs, place, sure, rows = { { need, item, n, each } } };
-- only: { [need's id] = true } the needs it's for now (nil: all) -> the step
function SA.Make(group, only)
    local money, BW, BS = ns.auction.Money or ns.Money, ns.buyWays, ns.buySteps
    local byId, parts, needs, had, cost, priced = {}, {}, {}, {}, 0, true
    for _, r in ipairs(group.rows) do
        if not only or only[r.need.id] then
            if not had[r.need.id] then had[r.need.id] = true; needs[#needs + 1] = r.need end
            local p = byId[r.item.id]
            if not p then p = { id = r.item.id, name = r.item.name, n = 0, want = 0, each = r.each, mail = r.item.allMail or 0 }; byId[p.id] = p; parts[#parts + 1] = p end
            p.n, p.want = p.n + r.n, p.want + r.item.want
        end
    end
    local title, buying = forWhat(needs), group.kind == "ah" or group.kind == "vendor"
    local g = { key = group.key, provider = "shopAhead", shop = group.kind, kind = group.kind == "ah" and "buy" or "merchant", weight = 1,
        routeKind = group.routeKind, points = group.points, npcs = group.npcs, title = title, level = needs[1] and needs[1].level, details = {}, serves = {}, needs = {} }
    for _, need in ipairs(needs) do
        g.needs[#g.needs + 1] = need.id
        for key in pairs(need.keys) do g.serves[key] = true end
    end
    for i, p in ipairs(parts) do
        local about = p.each and math.ceil(p.each * p.n) or nil
        if about then cost = cost + about else priced = false end
        local part = { key = group.key .. ":" .. p.id, kind = g.kind, item = p.id, cost = buying and about or nil, title = title,
            keeps = { id = p.id, count = p.want, reason = "for the quest " .. title } }
        if group.kind == "ah" then
            part.text = BW.HouseWords(p.n, p.name, about or 0, money)
            part.buys = { item = p.id, name = p.name, need = p.n + p.mail, price = p.each, from = "ah", bank = "counted",
                words = function(k, c) return BW.HouseWords(k, p.name, c or 0, money) end }
        elseif group.kind == "vendor" then
            part.text = BW.VendorWords(p.n, p.name, about, group.place, group.sure, money)
            part.buys = { item = p.id, name = p.name, need = p.n, price = p.each, from = "vendor" }
        elseif group.kind == "bank" then
            g.fetch = g.fetch or {}
            g.fetch[p.id] = p.n
            part.text = string.format("Take %d %s out of your bank", p.n, p.name)
        else part.text = BS.MailText(p.n, p.name) end
        parts[i] = part
        g.details[#g.details + 1] = string.format("%d %s%s", p.n, p.name, buying and about and string.format(", about %s", BW.About(about, money)) or "")
    end
    local many = #parts > 1
    if buying then
        g.parts, g.cost = parts, priced and cost or nil
        g.text = many and string.format("Buy %d things for %s%s", #parts, title, priced and string.format(" (about %s)", BW.About(cost, money)) or "")
            or (parts[1] and parts[1].text or "Buy") .. ": " .. title
    else
        local out = group.kind == "bank" and "bank" or "mailbox"
        g.text = many and string.format("Take %d things out of your %s for %s", #parts, out, title) or string.format("%s: %s", parts[1] and parts[1].text or "Take it", title)
        if group.kind == "mail" then g.mailbox, g.icon = true, BS.MAIL_ICON end
    end
    local why = {}
    for i, need in ipairs(needs) do if i <= 3 then why[i] = asking(need, many) end end
    g.because = { words = table.concat(why, "; ") .. ".", how = SA.HOW }
    return g, needs
end

-------------------------------------------------------------------------------
-- What the steps take: the sources
-------------------------------------------------------------------------------
-- ns:Register("stepNeeds", key, { order, of = function(goal, job) return need or a list of them end })
-- job: { goals, by = { [key] = goal }, log() -> your log's item objectives (QuestBuy.lua QB.Log) }
-- need: { id = its name, a text that stays the same; quest, title, who, place, level; must = always bought when you can spare it;
--   off = never; items = { { id, name, want } }: want = all it takes, what's in your bags included; gather(item) -> how it's got
--   otherwise ({ secs each, spots }, false: no way known, nil: not known yet) }
local function placeOf(goal)
    local pt = goal.points and goal.points[1]
    return pt and pt.map and ns.questBags.MapName(pt.map) or nil
end

-- What a quest asks for. raw: the quest as the data has it; words: its text; nameOf(id) -> the data's name, yours
-- -> { { id, name, want (nil: its words don't say how many) } }
function SA.Items(raw, words, nameOf)
    local out = {}
    for _, o in ipairs(type(raw) == "table" and type(raw.ObjectiveData) == "table" and raw.ObjectiveData or NONE) do
        if o.Type == "item" and o.Id then
            local theirs, yours = nameOf(o.Id)
            out[#out + 1] = { id = o.Id, name = yours or theirs or "?", want = ns.needsFirst.Number(words, theirs) }
        end
    end
    return out
end
-- A thing's name as the quest data has it, and as your game does.
function SA.Names(id)
    local it = ns.quests:QuestieGet("GetItem", id)
    return it and it.name, ns.skillPlan.ItemName(id)
end
-- A quest not taken yet: { name, level, items }, false when it asks for nothing. Read when it's needed from the quest data of the
-- add-on you have (Questie); none of it is in Flow.
function SA.Asks(id)
    local a = SA.asks[id]
    if a == nil then
        local raw = ns.quests:QuestieGet("GetQuest", id)
        if not raw then return nil end
        a = false
        if not (ns.repeatables and ns.repeatables.Is(raw)) then
            local items = SA.Items(raw, ns.questGivers.Text(raw), SA.Names)
            if #items > 0 then a = { name = raw.name, level = raw.level, items = items } end
        end
        SA.asks[id] = a
    end
    return a
end
-- The quest that teaches a profession's next tier (goal.teaches: SkillPlan.lua SP.TierGoal).
ns:Register("stepNeeds", "training", { order = 10, of = function(g)
    local id = g.teaches and g.takesQuest
    local a = id and SA.Asks(id)
    if not a then return nil end
    local items = {}
    for _, i in ipairs(a.items) do if i.want then items[#items + 1] = { id = i.id, name = i.name, want = i.want } end end
    return { id = tostring(id), quest = id, title = a.name, who = g.npcs and g.npcs[1], place = placeOf(g), must = true,
        off = not ns.profChoice.IsFast(g.teaches), items = items }
end })

-- A quest to pick up. Only one whose own words say how many of everything.
ns:Register("stepNeeds", "quests to pick up", { order = 20, of = function(g)
    local id = not g.teaches and not g.helping and ns.takeStep.Of(g)
    local a = id and SA.Asks(id)
    if not a then return nil end
    local items = {}
    for i, it in ipairs(a.items) do
        if not it.want then return nil end
        items[i] = { id = it.id, name = it.name, want = it.want }
    end
    return { id = tostring(id), quest = id, title = a.name, level = a.level, who = g.npcs and g.npcs[1], place = placeOf(g), items = items,
        gather = function(item) return SA.HowOf(id, item) end }
end })

-- What a quest in your log still asks for: with the step that collects it, or, where no place for it is known, with the hand-in.
ns:Register("stepNeeds", "quests in your log", { order = 30, of = function(g, job)
    local id, rest = tostring(g.key):match("^(%d+):(.+)$")
    id = tonumber(id)
    local q = id and not g.helping and job.log()[id]
    if not q then return nil end
    local out = {}
    for _, o in ipairs(q.objectives) do
        local own = tostring(o.i):match("^src(%d+)$")
        local key = id .. ":" .. (own and "item:" .. own or o.i)
        if (rest == "done" and not job.by[key] or g.key == key) and not job.taken["qbuy:" .. id .. ":" .. o.i] and not g.buys then
            out[#out + 1] = { id = id .. ":" .. o.i, quest = id, title = q.title or "in your log", level = q.level, log = true,
                items = { { id = o.itemId, name = o.name or ns.itemName.InStep(o.itemId, true), want = o.left + ns.api.Count(o.itemId) } },
                gather = function() if rest == "done" then return false end return SA.EachOf(g) end }
        end
    end
    return out
end })

-------------------------------------------------------------------------------
-- How long it takes to get without buying
-------------------------------------------------------------------------------
-- What one of a step's things takes: { secs, spots }. Asked once a session.
function SA.EachOf(g)
    local e = SA.each[g.key]
    if e then return e end
    local list = ns.killCost.ListFor(g)
    local top, secs = list and list[1], nil
    if top then
        local kill = top.kill and top.kill.secs + (top.kill.walk or SA.WALK) or SA.KILL + SA.WALK
        secs = kill / max(0.01, top.chance or SA.CHANCE)
    elseif #(g.points or NONE) > 0 then secs = SA.PICK end
    if not secs or g.blockedBy then return false end
    e = { secs = secs, spots = placed(g.points) }
    SA.each[g.key] = e
    return e
end
-- A quest that isn't in your log yet: its steps as they'd be made were it there. One a frame, when it's asked for.
function SA.LookAt(id)
    local Q, out = ns.quests, { items = {}, others = {} }
    local raw, db = Q:QuestieGet("GetQuest", id), Q.QuestieDB and Q.QuestieDB()
    if raw and db then
        local objectives, goals, asked = {}, {}, {}
        for i, o in ipairs(raw.ObjectiveData or NONE) do objectives[i] = { text = "", finished = false }; if o.Type == "item" then asked[o.Id] = true end end
        Q.QuestGoals(db, { id = id, title = raw.name, level = raw.level, complete = false, objectives = objectives }, goals, {})
        for _, g in ipairs(goals) do
            if not g.fetch and not tostring(g.key):find(":done$") then
                if g.item and asked[g.item] then out.items[g.item] = SA.EachOf(g) else out.others[#out.others + 1] = placed(g.points) end
            end
        end
    end
    return out
end
local queue, busy = {}, false
local work
work = ns.perf.Wrap("shop ahead: how a quest's things are got", function()
    local id = not ns.Paused() and not ns.InFight() and table.remove(queue, 1)
    if id then
        local ok, how = pcall(SA.LookAt, id)
        if not ok then ns.problems.Note("shop ahead", "quest " .. id, tostring(how)) end
        SA.how[id] = ok and how or { items = {}, others = {}, failed = true }
    end
    if #queue > 0 then ns.perf.After(id and 0 or 3, work) return end
    busy = false
    if id then ns.nav.RequestCollect("what the quests ahead ask for") end
end)
function SA.HowOf(id, item)
    local how = SA.how[id]
    if how then
        if how.failed then return nil end
        return how.items[item] or false
    end
    for _, q in ipairs(queue) do if q == id then return nil end end
    if ns.tests and ns.tests.running then return nil end
    queue[#queue + 1] = id
    if not busy then busy = true; ns.perf.After(0.2, work) end
    return nil
end

-- All a need's missing things: { secs, along }, nil: not known yet. others: the spots of the route's other steps;
-- trip(spots) -> seconds there and back
function SA.Gather(need, others, trip)
    local secs, along, any = 0, true, false
    for _, it in ipairs(need.items) do
        if it.left > 0 then
            local e = need.gather and need.gather(it.id)
            if e == nil then return nil end
            if e == false then return {} end
            any = true
            local shares = false
            for _, spots in ipairs(others) do if ns.lookAhead.Shares(e.spots, spots) then shares = true break end end
            if not shares then along = false; secs = secs + e.secs * it.left + min(trip(e.spots), SA.MUST_SECS) end
        end
    end
    return { secs = secs, along = along and any }
end

-------------------------------------------------------------------------------
-- From the game, before each plan
-------------------------------------------------------------------------------
-- What a need takes is kept from now on (SA.Spoken). live: only while a step of the route needs it; else bought for it, and
-- kept until the quest is done.
function SA.Keep(need, live)
    local kept, items = store().kept, {}
    for _, it in ipairs(need.items) do items[it.id] = it.want end
    local had = kept[need.id]
    kept[need.id] = { quest = need.quest, title = need.title, t = time(), items = items, live = live and (not had or had.live) or nil }
    SA.spoken = nil
end
-- A step you've been offered, and a place you've left: me, now.
function SA.Track(me, now)
    local s = store()
    for key, o in pairs(s.offers) do
        local at = o.at
        if me and me.wx and at then
            local d = apart(me, at)
            if o.first and d <= SA.NEAR then o.near = true end
            if o.near and d > SA.GONE then
                for _, id in ipairs(o.needs) do s.left[id] = { cont = at.cont, wx = at.wx, wy = at.wy, t = now } end
                s.offers[key] = nil
            end
        end
    end
    for _, list in ipairs({ s.left, s.kept }) do
        for id, r in pairs(list) do if now - (r.t or 0) > SA.DAYS * 86400 then list[id] = nil end end
    end
    for _, r in pairs(s.kept) do if r.quest and ns.quests:IsCompleted(r.quest) then r.t = 0 end end
end
-- The step this need was last on, when you skipped that step.
local function skippedBy(s, hidden, id)
    for key, o in pairs(s.offers) do
        if hidden[key] then for _, n in ipairs(o.needs) do if n == id then return key end end end
    end
    return nil
end

-- The job, a piece at a time: SA.Begin, then SA.Piece until it says done. goals is changed by the last piece only.
function SA.Begin(goals)
    local job = { goals = goals, by = {}, taken = {}, needs = {}, i = 0, me = ns.nav:PlayerPos(), stage = "needs" }
    for _, g in ipairs(goals) do
        if type(g.key) == "string" then job.by[g.key] = g end
        -- (A buying step something else counts on, a writ's or a group's, stays as it is.)
        for _, d in ipairs(g.deps or NONE) do job.taken[d] = true end
        for _, p in ipairs(g.rareBuy and g.parts or NONE) do job.taken[p.key] = true end
    end
    local log
    function job.log()
        if not log then
            log = {}
            local rows, done = ns.questBuy.Rows()
            for _, q in ipairs(rows) do log[q.id] = q end
            job.done = done
        end
        return log
    end
    job.at = {}
    for i, e in ipairs(ns.nav.plan or NONE) do job.at[e.goal.key] = job.at[e.goal.key] or i end
    SA.Track(job.me, time())
    return job
end

local function addNeed(job, g, need)
    need.keys = need.keys or { [g.key] = true }
    need.at, need.n = job.at[g.key] or 900, #job.needs
    need.routeKind = ns.nav.StepKind(g)
    local cont = ns.nav.AwayCont(g, job.me.cont)
    need.cont = cont
    if not SA.On() then need.off = true end   -- (what you have of it is kept, and comes out of the bank, all the same)
    need.points = g.points
    for _, had in ipairs(job.needs) do if had.id == need.id then had.keys[g.key] = true; had.at = min(had.at, need.at) return end end
    job.needs[#job.needs + 1] = need
end

local function spare(goals)
    local out = ns.rareDrops.Spare()
    local have = ns.mounts.Have()
    for _, g in ipairs(goals) do if g.cost and not g.buys and tostring(g.key):find("^train:") then have = have - g.cost end end
    return max(0, min(out, have))
end

-- Is there an auction house of your side over there, near where the crossing lands or the step itself?
local function houseOver(job, need)
    local near = placed({ need.points and need.points[1] })
    for _, g in ipairs(job.goals) do if g.toCont == need.cont and g.land and g.land.wx then near[#near + 1] = g.land end end
    for _, w in ipairs(ns.buyWhere.Houses()) do
        for _, n in ipairs(near) do if apart(w, n) <= 2500 then return true end end
    end
    return false
end

local pieces = {}
-- One step of the route a piece: what does it take?
function pieces.needs(job)
    for _ = 1, 8 do
        job.i = job.i + 1
        local g = job.goals[job.i]
        if not g then job.stage = "offers" return end
        if not g.blockedBy and not g.shop and type(g.key) == "string" then
            for _, src in ns:Each("stepNeeds") do
                local got = src.of(g, job)
                for _, need in ipairs(got and (got.items and { got } or got) or NONE) do if #need.items > 0 then addNeed(job, g, need) end end
            end
        end
    end
end
-- What you have, and where the rest is sold.
function pieces.offers(job)
    local s, hidden = store(), ns.db.nav.hidden or {}
    table.sort(job.needs, function(a, b)
        if (a.must or false) ~= (b.must or false) then return a.must == true end
        if a.at ~= b.at then return a.at < b.at end
        return a.n < b.n
    end)
    job.log()
    local claims = {}   -- (what a finished quest hands in, and what other steps keep)
    for id, n in pairs(job.done or NONE) do claims[id] = n end
    for _, g in ipairs(job.goals) do
        local k = g.keeps
        if k and k.id and not tostring(g.key):find("^qbuy:") then claims[k.id] = (claims[k.id] or 0) + (k.count or 0) end
    end
    SA.Share(job.needs, ns.buyLog.Held, function(id) return claims[id] or 0 end)
    local ids, short = {}, false
    for key in pairs(SA.groups) do ids[key] = true end
    for _, n in ipairs(job.needs) do
        n.left, n.skipped = s.left[n.id], skippedBy(s, hidden, n.id)
        if n.short > 0 and not n.off then short = true end
    end
    job.stage = "judge"
    if not short then return end
    local ask = ns.buyWays.Ask(ids)
    job.ask = ask
    local things, by = {}, {}
    for _, n in ipairs(job.needs) do
        for _, it in ipairs(n.off and NONE or n.items) do
            if it.left > 0 then
                local e = by[it.id]
                if not e then e = { id = it.id, name = it.name, need = 0, steps = {} }; by[it.id] = e; things[#things + 1] = e end
                e.need = e.need + it.left
            end
        end
    end
    for _, e in ipairs(things) do e.vendor = ask.vendor(e) end
    -- Everything at one house: the one with a price for the most, then the cheapest.
    local best
    for _, h in ipairs(#ask.houses > 0 and ask.houses or { { points = {}, secs = 0, price = function() end } }) do
        local o = { house = h, each = {}, left = 0, cost = 0 }
        for _, e in ipairs(things) do
            o.each[e.id] = not ns.trader.DearOf(e.id) and h.price(e) or nil   -- (not one just found far over its usual price)
            if o.each[e.id] then o.cost = o.cost + o.each[e.id] * e.need elseif not e.vendor then o.left = o.left + 1 end
        end
        if not best or o.left < best.left or o.left == best.left and o.cost < best.cost then best = o end
    end
    local weigh = {}
    for _, e in ipairs(things) do
        e.ah, e.was = best.each[e.id] and { each = best.each[e.id] } or nil, SA.way and SA.way[e.id]
        if e.ah or e.vendor then weigh[#weigh + 1] = e end
    end
    local way = ns.buyWays.Choose(weigh, { perHour = ask.perHour, trips = ask.trips, ahSecs = best.house.secs })
    SA.way = way
    job.things, job.way, job.house = by, way, best.house
    -- The places the other steps are at, and the way from the route to a place.
    job.bases = { job.me }
    for i, e in ipairs(ns.nav.plan or NONE) do if i <= SA.LOOK and e.point and e.point.wx then job.bases[#job.bases + 1] = e.point end end
end


-- Where the route's other steps are, for "does it come along?". Its own step isn't one of them.
local function others(job, need)
    local out = {}
    for _, g in ipairs(job.goals) do
        local pts = g.points
        if pts and pts[1] and not (need.keys[g.key] or g.optional or g.shop or g.anywhere) then out[#out + 1] = pts[1].wx and pts or placed(pts) end
    end
    for _, spots in ipairs(SA.how[need.quest] and SA.how[need.quest].others or NONE) do out[#out + 1] = spots end
    return out
end

-- One need a piece: is it bought?
function pieces.judge(job)
    job.j = (job.j or 0) + 1
    local need = job.needs[job.j]
    if not need then job.stage = "steps" return end
    local s, ask = store(), job.ask
    job.budget = job.budget or spare(job.goals)
    local cost, secs, speed = 0, 0, ns.nav.TripSpeed()
    for _, it in ipairs(need.items) do
        if it.left > 0 and not need.off then
            local e, w = job.things[it.id], job.way[it.id]
            if not w then need.missing = it.name
            elseif w == "ah" then it.each = e.ah.each; secs = max(secs, job.house.secs)
            else it.each = e.vendor.each or e.ah and e.ah.each; secs = max(secs, ask.trips[e.vendor.trip] or 0) end
            it.way = w
            cost = cost + math.ceil((it.each or 0) * it.left)
        end
    end
    need.cost = cost
    local offered = false
    for _, o in pairs(s.offers) do for _, id in ipairs(o.needs) do if id == need.id then offered = true end end end
    local o = { cost = cost, secs = secs, budget = job.budget, offered = offered, perHour = ask and ask.perHour or 0, gather = NONE }
    -- (How it's got otherwise is asked only when that could decide.)
    if need.short > 0 and not need.off and not need.must and not offered and not need.missing and cost <= job.budget then
        o.pay = need.quest and ns.rareDrops._pay(need.quest) or nil
        if not (o.pay and cost > o.pay) then
            o.gather = SA.Gather(need, others(job, need), function(spots) return (select(2, ns.buyWays.Detour(spots, job.bases, speed))) or 0 end)
        end
    end
    need.ok, need.why = SA.Judge(need, o)
    if need.skipped then need.ok = false; need.why = "skipped" end
    if need.ok and need.cont ~= nil and need.short > 0 and houseOver(job, need) then need.ok, need.why = false, "later" end
    if need.ok then job.budget = job.budget - cost end
    if need.why == "dear" then
        for key in pairs(need.keys) do
            job.why = job.why or {}
            job.why[key] = string.format("What it asks for costs about %s, more than the %s you can spare: it isn't bought ahead.", ns.Money(cost), ns.Money(job.budget))
        end
    end
end

-- The steps, one a place.
function pieces.steps(job)
    local s, hidden, groups, order = store(), ns.db.nav.hidden or {}, {}, {}
    local function row(name, make, need, it, n, each)
        name = name .. (need.left and "+" or "") .. (need.skipped or "")
        local grp = groups[name]
        if not grp then
            grp = make()
            grp.rows, grp.left, grp.hiddenBy = {}, need.left, need.skipped
            groups[name] = grp
            order[#order + 1] = grp
        end
        grp.rows[#grp.rows + 1] = { need = need, item = it, n = n, each = each }
        grp.must, grp.routeKind = grp.must or need.must, grp.routeKind or need.routeKind
    end
    for _, need in ipairs(job.needs) do
        -- (Got some other way: what the bank has of it still comes along.)
        local part = not need.ok and SA.PART[need.why]
        if need.ok or part or need.skipped and (need.cost or 0) > 0 then
            for _, it in ipairs(need.items) do
                if part then it.way = nil end
                if it.left > 0 and it.way == "ah" then row("ah", function() return { kind = "ah", points = placed(job.house.points) } end, need, it, it.left, it.each)
                elseif it.left > 0 and it.way then
                    local v = job.things[it.id].vendor
                    row("vendor" .. tostring(v.trip), function() return { kind = "vendor", tag = "vendor" .. it.id, points = placed(v.points), npcs = v.npcs, place = v.place, sure = v.sure } end, need, it, it.left, it.each)
                end
                -- (What a quest in your log has in the bank has its own step: BankFetch.lua.)
                if it.bank > 0 and not need.log and not need.skipped then
                    row("bank", function() local pts, names = ns.skillPlan.BankerPoints(); return { kind = "bank", points = placed(pts), npcs = #names > 0 and names or nil } end, need, it, it.bank)
                end
            end
        end
    end
    -- The mail comes after the buying: one visit to the mailbox for all of it.
    if not groups["ah"] and not groups["ah+"] then
        for _, need in ipairs(job.needs) do
            for _, it in ipairs(need.ok and need.items or NONE) do
                if it.mail > 0 then row("mail", function() return { kind = "mail", tag = "ah", points = placed(ns.buySteps.Mailboxes()) } end, need, it, it.mail) end
            end
        end
    end
    SA.groups = {}
    local out, inMail = {}, {}
    for _, grp in ipairs(order) do
        -- Its name stays while it's for one of the same needs (a step you were sent to isn't another one tomorrow).
        local tag, key = "shop:" .. (grp.tag or grp.kind) .. ":", grp.hiddenBy
        for _, r in ipairs(key and NONE or grp.rows) do
            for had, o in pairs(s.offers) do
                if not key and had:find(tag, 1, true) == 1 and not SA.groups[had] and not hidden[had] then
                    for _, id in ipairs(o.needs) do if id == r.need.id then key = had end end
                end
            end
        end
        grp.key = key or tag .. grp.rows[1].need.id
        if #grp.points > 0 and not SA.groups[grp.key] then
            SA.groups[grp.key] = grp
            out[#out + 1] = grp
            if grp.kind == "mail" then for _, r in ipairs(grp.rows) do inMail["mail:" .. r.item.id] = true end end
        end
    end
    -- From here on the route's list is changed: nothing below may fail half way.
    local made = {}
    for _, grp in ipairs(out) do made[#made + 1] = (SA.Make(grp)) end
    local handled = {}
    for _, need in ipairs(job.needs) do if need.log then handled["qbuy:" .. need.id] = true end end
    for i = #job.goals, 1, -1 do
        local key = job.goals[i].key
        if handled[key] or inMail[key] then table.remove(job.goals, i) end
    end
    for _, g in ipairs(made) do
        if hidden[g.key] then
            if ns.nav.hiddenGoals then table.insert(ns.nav.hiddenGoals, g) end
        else job.goals[#job.goals + 1] = g end
    end
    ns.buySteps.NoteBags(made)
    SA.why, SA.looked = job.why or {}, job.needs
    -- (26.53.194) What a step of the route takes is kept, however it got into your bags: bought by hand, looted, there already. (A
    -- quest in your log has rules of its own for that.) A step that's gone needs nothing any more.
    local now = {}
    for _, need in ipairs(job.needs) do
        now[need.id] = true
        if not need.log or s.kept[need.id] then SA.Keep(need, true) end
    end
    for id, r in pairs(s.kept) do if r.live and not now[id] then s.kept[id] = nil end end
    SA.spoken = nil
    -- (A step that's gone because all of it is bought isn't one you left.)
    for key in pairs(s.offers) do if not SA.groups[key] and not hidden[key] then s.offers[key] = nil end end
    job.stage = nil
end

-- One piece. -> is there more?
function SA.Piece(job)
    pieces[job.stage](job)
    return job.stage ~= nil
end
SA.timed = ns.perf.Wrap("shop ahead: what the steps ask for", SA.Piece)

-- From Nav.lua's Collect, on the route's own steps. rest: lets the frame end between two pieces. An error leaves the steps as they were.
function SA.Apply(goals, rest)
    local me = ns.nav:PlayerPos()
    if ns.Paused() or not (me and me.wx) then SA.groups, SA.looked, SA.why = {}, {}, {} return end
    local ok, job = ns.fallBack.Try("shop ahead", SA.Begin, goals)
    while ok and job do
        local more
        ok, more = ns.fallBack.Try("shop ahead", SA.timed, job)
        if not ok then SA.groups, SA.looked, SA.why = {}, {}, {} return end
        if not more then return end
        rest("what the steps ahead ask for")
    end
end

-------------------------------------------------------------------------------
-- In the plan
-------------------------------------------------------------------------------
-- Which steps the plan is made without. One you put first is a step like any other. -> { goal }, the rest
function SA.Take(goals, opts)
    local mine, rest
    for i, g in ipairs(goals) do
        local out = g.shop and not (opts and (opts.first == g.key or (opts.picks and opts.picks[g.key]) or (opts.tour and opts.tour[g.key])))
        if out and not mine then
            mine, rest = {}, {}
            for k = 1, i - 1 do rest[k] = goals[k] end
        end
        if out then mine[#mine + 1] = g elseif mine then rest[#rest + 1] = g end
    end
    return mine, rest or goals
end

-- One step into the plan. o: SA.Place's, and speed = yards a second. -> where it went ({ at, pt, cost, later, goal, needs, dropped }), or nil
-- and a word of SA.WHY. What's needed first decides; with no place on the way before that, the step is for the rest.
function SA.Put(plan, g, group, me, o)
    local at, needs = {}, {}
    for _, r in ipairs(group.rows) do
        local n = r.need
        if at[n.id] == nil then
            at[n.id] = SA.NeededAt(plan, n.keys, n.cont) or false
            if at[n.id] and at[n.id] <= SA.LOOK then needs[#needs + 1] = n end
        end
    end
    if #needs == 0 then return nil, "notYet" end
    table.sort(needs, function(a, b) if at[a.id] ~= at[b.id] then return at[a.id] < at[b.id] end return a.id < b.id end)
    local dropped = 0
    for first = 1, #needs do
        local keys, only, must = {}, {}, false
        for i = first, #needs do
            only[needs[i].id] = true
            must = must or needs[i].must
            for key in pairs(needs[i].keys) do keys[key] = true end
        end
        local most = (must and SA.MUST_SECS or SA.SECS) * o.speed * (o.offered and SA.STAY or 1)
        local i, pt, cost, later = SA.Place(plan, group.points, at[needs[first].id], me,
            { far = o.far, most = most, first = o.first, picks = o.picks, kept = o.kept, stays = o.stays, keys = keys, left = group.left, late = o.late })
        if i then
            local goal, for1 = g, needs
            if dropped > 0 or #needs < #g.needs then goal, for1 = SA.Make(group, only) end
            return { at = i, pt = pt, cost = cost, later = later, goal = goal, needs = for1, dropped = dropped }
        end
        dropped = dropped + 1
        if first >= 3 then break end
    end
    return nil, group.left and "left" or "far"
end

-- The plan that's shown: the step has come up. What it's for is remembered, and kept in your bags.
local function offered(key, r, group)
    local s, ids = store(), {}
    for i, n in ipairs(r.needs) do ids[i] = n.id; SA.Keep(n) end
    local was = s.offers[key]
    local same = was and was.at and apart(was.at, r.pt) <= SA.NEAR
    s.offers[key] = { needs = ids, first = r.at == 1, near = same and was.near or nil, at = { cont = r.pt.cont, wx = r.pt.wx, wy = r.pt.wy } }
    if group.kind == "ah" and not r.later then
        r.goal.because.words = r.goal.because.words:gsub("%.$", "") .. ", and there's no other auction house of yours on the way."
    end
end

local plan = P.Plan
function P.Plan(self, me, goals, opts)
    local mine, rest
    if me and me.wx and goals then mine, rest = SA.Take(goals, opts) end
    if not mine then return plan(self, me, goals, opts) end
    local o, kept = {}, nil
    for k, v in pairs(opts or NONE) do o[k] = v end
    for _, g in ipairs(mine) do
        if o.keep == g.key then
            -- (The step it came before keeps its place.)
            kept, o.keep, o.keepCostly, o.challenger = g.key, SA.after, nil, nil
        end
        if o.keepElse == g.key then o.keepElse = nil end
    end
    local out = plan(self, me, rest, o)   -- (no pcall round it: a plan made over frames stands still in there, PlanJob.lua)
    if not out then return nil end
    local last, offers = {}, store().offers
    for _, g in ipairs(mine) do
        local group = SA.groups[g.key]
        local ok, r, why
        if group then
            ok, r, why = ns.fallBack.Try("shop ahead", SA.Put, out, g, group, me, { far = function(a, b) return P._Far(a, b, o) end, speed = ns.nav.TripSpeed(),
                first = o.first, picks = o.picks, kept = kept == g.key,
                stays = kept == g.key and function(best, cost) return P.StaysFirst(opts, out, g, best, cost) end or nil, offered = offers[g.key] ~= nil, late = g.shop == "bank" })
        end
        if ok and r then
            ns.bankFetch.Put(out, r.at, r.goal, r.pt, me)
            if opts and opts.main then ns.fallBack.Try("shop ahead", offered, g.key, r, group) end
        elseif out.left then out.left[g.key] = { code = "shop", why = why } end
        last[g.key] = ok and r or { why = why or "error" }
        if o.due then P.Rest(o) end
    end
    if opts and opts.main then
        SA.last = last
        SA.after = out[1] and out[1].goal.shop and out[2] and out[2].goal.key or nil
    end
    if kept and not (P.keepWhy and P.keepWhy.key == kept) then
        if opts.challenger then pcall(opts.challenger, nil) end   -- (nothing was weighed: the settling starts again)
        local first = out[1] and out[1].goal.key == kept
        P.keepWhy = { key = kept, code = first and "first" or "shop", text = not first and "what it buys is got somewhere else on the way, or not at all" or nil }
    end
    return out
end

-------------------------------------------------------------------------------
-- Kept until it's handed in
-------------------------------------------------------------------------------
-- "I bought the items by hand, and the bank step asked me to put those very items in the bank, right beside the quest giver."
-- What's spoken for, all steps together: { [item] = { n, reason } }. The one list: the keep rule (Items/RouteKeep.lua, and with it
-- what's sold, posted and put away), the food your buttons offer (Rotation/BuffItems.lua) and the crafts (SA.Bags, SA.Bank).
function SA.Spoken()
    if SA.spoken and GetTime() - SA.spokenAt < 5 then return SA.spoken end
    local out, ids = {}, {}
    local kept = store().kept
    for id in pairs(kept) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, key in ipairs(ids) do
        local r = kept[key]
        if not (r.quest and ns.quests:IsCompleted(r.quest)) then
            local mine = r.quest and ns.quests:InLog(r.quest)
            for id, n in pairs(r.items or NONE) do
                local e = out[id]
                if e then e.n, e.quests = e.n + n, e.quests + 1; e.reason = string.format("for %d quests your route goes to", e.quests)
                else out[id] = { n = n, quests = 1, reason = "for " .. tostring(r.title) .. (mine and "" or ", which you're about to take") } end
            end
        end
    end
    -- (Another list: who picks food by it picks again.)
    local was, moved = SA.spokenLast or NONE, false
    for id, e in pairs(out) do moved = moved or not was[id] or was[id].n ~= e.n end
    for id in pairs(was) do moved = moved or not out[id] end
    if moved then SA.spokenGen = SA.spokenGen + 1 end
    SA.spoken, SA.spokenLast, SA.spokenAt = out, out, GetTime()
    return out
end
SA.spokenGen = 0
-- How many of it in your bags, and in your bank, aren't spoken for.
function SA.Bags(id)
    local e, n = SA.Spoken()[id], ns.api.Count(id) or 0
    return e and max(0, n - e.n) or n
end
function SA.Bank(id)
    local e, n = SA.Spoken()[id], ns.skillPlan.BankCount(id) or 0
    return e and max(0, n - max(0, e.n - (ns.api.Count(id) or 0))) or n
end
function SA.Wants()
    local out = {}
    for id, e in pairs(SA.Spoken()) do out[#out + 1] = { id = id, count = e.n, reason = e.reason } end
    return out
end
ns:Register("routeKeep", "shopAhead", { wants = SA.Wants })

-------------------------------------------------------------------------------
-- What's said
-------------------------------------------------------------------------------
ns:Register("stepNote", "shop ahead", { order = 13, rank = 40,
    now = function(goal) return SA.why[goal.key] end,
    lines = function(goal)
        if goal.shop then return goal.details[1] and { table.concat(goal.details, "; ") .. "." } or nil end
        return SA.why[goal.key] and { SA.why[goal.key] } or nil
    end })

function SA.WhyWords(need) return string.format(SA.WHY[need.why or "looking"] or tostring(need.why), tostring(need.missing)) end
-- The diagnostics ("--- shop ahead").
function SA.Lines()
    local money, s = ns.auction.Money or ns.Money, store()
    local out = { string.format("  buy what my route needs: %s; %s can go on it now", SA.On() and "on" or "off", money(ns.rareDrops.Spare())) }
    for _, n in ipairs(SA.looked) do
        local bits = {}
        for _, it in ipairs(n.items) do
            bits[#bits + 1] = string.format("%d %s (bags %d, bank %d, mail %d, to get %d%s)", it.want, ns.itemName.Diag(it.id), it.bags or 0, it.bank or 0, it.mail or 0, it.left or 0,
                it.way and string.format(": %s, %s each", it.way == "ah" and "auction house" or "vendor", it.each and money(it.each) or "price not known") or "")
        end
        out[#out + 1] = string.format("    %s \"%s\"%s: %s -> %s: %s", n.id, tostring(n.title), n.must and ", a profession you're raising" or "", table.concat(bits, ", "),
            n.ok and "yes" or "no", SA.WhyWords(n))
    end
    if #SA.looked == 0 then out[#out + 1] = "    no step of the route asks for a thing Flow knows the number of" end
    for key, r in pairs(SA.last) do
        out[#out + 1] = string.format("    %s: %s", key, r.at and string.format("step %d, %s, %d yd out of the way%s%s", r.at, tostring(r.pt.npc or ns.questBags.MapName(r.pt.map)), floor(r.cost + 0.5),
            r.later and ", another place for it later" or "", r.dropped > 0 and string.format("; not for %d need(s) that come before it", r.dropped) or "") or SA.WHY[r.why] or tostring(r.why))
    end
    for id, r in pairs(s.left) do out[#out + 1] = string.format("    %s: you left a town without buying it (%d min ago)", id, floor((time() - r.t) / 60)) end
    return out
end
