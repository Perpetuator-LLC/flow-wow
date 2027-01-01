-------------------------------------------------------------------------------
-- Flow - Items/OneFood.lua
-- One food (26.53.11).
--
-- "I kind of want to just have one of those foods ... I'm not too worried about healing or foods, really. I want
-- more of the drinks." A level 40 druid carried four: 6 Wild Hog Shank (the bags' rule: heals most), 3 Mithril Head
-- Trout (the Eat button's pick: heals the same and gives Well Fed), 8 Bristle Whisker Catfish (the XP bonuses' pick,
-- because most were held) and a fruitcake. Three parts of Flow each had a favourite, and each kept its own. Now they
-- ask here:
--   * the pick: a food that heals about as well as your best (OF.CLOSE of it) and also gives a Well Fed bonus worth
--     something to you comes before a plain one; of several, the better bonus, then the healing;
--   * the pick nearly out (under OF.NEARLY_OUT): one other food stays with it, to be eaten up too, so you're never
--     left with nothing to eat;
--   * a Well Fed dish stays beside the food that heals when nothing does both and Get my XP bonuses is on (the route
--     would have you make the dish the bags had just let go), or when you've told Flow not to heal with Well Fed food;
--   * every other food goes.
--   * (26.53.190) Food that gives XP is none of these while you level: it's kept apart, by its own rule (XpFood.lua), so
--     it never takes the healing food's place and never goes for it. Only when you hold no other is it the pick too.
-- What asks: the bags (BagSweep.lua), the Eat button (BuffItems.lua BI.Agreed) and the XP bonuses (XpBonuses.lua).
-- Drinks aren't part of it. A hunter's food isn't either: a pet eats what its master wouldn't. Your own keep choice,
-- a quest's or a profession's food and what a step of your route just had you make are kept by their own rules.
-------------------------------------------------------------------------------

local _, ns = ...
local D, BS = ns.disposition, ns.bagSweep
if not (D and BS) then return end
local OF = {}
ns.oneFood = OF

OF.CLOSE = 0.8         -- "heals about as well": this share of the best you hold
OF.NEARLY_OUT = 5      -- fewer than this many of the pick: another food stays too (Boons.lua BN.FOOD_WANT, the same number)
OF.UNKNOWN = 0.1       -- a Well Fed bonus whose words Flow can't score (BuffItems' own value for one)

-- Pure: does its Well Fed bonus give you something? xp: you still level (every Well Fed food gives XP from kills).
function OF.Feeds(e, xp)
    return e.fed and (xp or (e.score or OF.UNKNOWN) > 0) and true or false
end

-- Pure: is it food that gives XP, while you have XP to gain? Kept apart from the one food.
function OF.Apart(e, o) return e.gives ~= nil and o.xp == true end

-- Pure: which foods you keep.
--   foods: { { id, name, power (what it heals; nil: not read), level, count, fed, score, noSale, gives (XpFood.lua) } }
--   o: { level = yours, xp = Well Fed gives you XP (below the top level), dish = Get my XP bonuses is on,
--        apart = you don't want Well Fed food eaten just to heal (its own setting) }
-- -> { pick, backup (the pick is nearly out), dish } (entries or nil)
function OF.Choose(foods, o)
    o = o or {}
    local list, xpFood, top = {}, {}, 0
    for _, e in ipairs(foods or {}) do
        -- (A few of something no vendor buys, a holiday's fruitcake: a treat to eat, not the food you live on.)
        local treat = e.noSale and (e.count or 0) < OF.NEARLY_OUT
        if (e.count or 0) > 0 and not treat and BS.Usable(e, o.level) then
            local l = OF.Apart(e, o) and xpFood or list
            l[#l + 1] = e
        end
    end
    local held = #xpFood > 0   -- (there's food for Well Fed: no dish is kept beside the pick for it)
    if #list == 0 then list = xpFood end
    for _, e in ipairs(list) do top = math.max(top, e.power or 0) end
    if #list == 0 then return {} end
    local function close(e) return (e.power or 0) >= top * OF.CLOSE end
    local function feeds(e) return OF.Feeds(e, o.xp) end
    local function byBonus(a, b)
        local sa, sb = a.score or OF.UNKNOWN, b.score or OF.UNKNOWN
        if sa ~= sb then return sa > sb end
        return BS.Better(a, b)
    end
    -- fedFirst: Well Fed counts before healing.
    local function before(a, b, fedFirst)
        local fa, fb, ca, cb = feeds(a), feeds(b), close(a), close(b)
        if fedFirst and fa ~= fb then return fa end
        -- (With Get my XP bonuses, enough of it before a better one held in ones and twos: with too few the route sends
        -- you for more.)
        local na, nb = (a.count or 0) >= OF.NEARLY_OUT, (b.count or 0) >= OF.NEARLY_OUT
        if fedFirst and o.dish and fa and na ~= nb then return na end
        if ca ~= cb then return ca end
        if ca and fa ~= fb then return fa end
        if ca and fa then return byBonus(a, b) end
        return BS.Better(a, b)
    end
    local function best(fedFirst, skip, only)
        local out
        for _, e in ipairs(list) do
            if e ~= skip and (not only or only(e)) and (not out or before(e, out, fedFirst)) then out = e end
        end
        return out
    end
    local function plain(e) return not feeds(e) end
    local c = { pick = o.apart and best(false, nil, plain) or best(false) }
    if (c.pick.count or 0) < OF.NEARLY_OUT then c.backup = best(o.dish and not o.apart and not held, c.pick, o.apart and plain or nil) end
    if (o.dish or o.apart) and not held and not feeds(c.pick) and not (c.backup and feeds(c.backup)) then c.dish = best(true, c.pick, feeds) end
    return c
end

-- Pure: is it one of those kept? c: OF.Choose's.
function OF.Keeps(c, id)
    for _, k in ipairs({ "pick", "backup", "dish" }) do
        if c and c[k] and c[k].id == id then return k end
    end
    return nil
end

-- Pure: "restores 1054 health, Well Fed: +20 Attack Power".
function OF.What(e, xp)
    local parts = {}
    if e.power then parts[#parts + 1] = "restores " .. e.power .. " health" end
    if OF.Feeds(e, xp) then
        local words = D.FedWords(e.gain)
        parts[#parts + 1] = "Well Fed" .. (words and (": " .. words) or "")
    end
    return table.concat(parts, ", ")
end
-- Pure: why a food is kept or goes. -> "keep" / "go" / nil (not judged: too high a level, a treat), the words
function OF.Say(e, c, o)
    o = o or {}
    if not (e and c and c.pick) then return nil end
    if OF.Apart(e, o) then return "keep", ns.xpFood.Words(e.gives) end
    local role, p = OF.Keeps(c, e.id), c.pick
    local pick = tostring(p.name or "your food")
    if role == "pick" then
        local what = OF.What(e, o.xp)
        return "keep", "the one food Flow keeps for you" .. (what ~= "" and (": " .. what) or "")
    elseif role == "backup" then
        return "keep", string.format("kept to eat up too: you have only %d %s, the food Flow keeps for you", p.count or 0, pick)
    elseif role == "dish" then
        return "keep", string.format("kept to be Well Fed: your %s is the one to heal with", pick)
    end
    if not BS.Usable(e, o.level) or (e.noSale and (e.count or 0) < OF.NEARLY_OUT) then return nil end
    local what = OF.What(p, o.xp)
    return "go", string.format("one food is enough: you have %d %s%s", p.count or 0, pick, what ~= "" and (" (" .. what .. ")") or "")
end

-------------------------------------------------------------------------------
-- The live side
-------------------------------------------------------------------------------

-- Is it on? Not for a hunter, and only with "Keep only your best food and drink" ticked.
function OF.On()
    return BS.On("food") and select(2, UnitClass("player")) ~= "HUNTER"
end
local memo, memoKey
-- What's kept of what you hold (bags and bank): OF.Choose's answer and what it was asked with. nil: not judged.
-- (Kept until a bag change, a new level or spec: the button asks several times a second.)
function OF.Now()
    if not OF.On() then return nil end
    local BI, XB = ns.buffItems, ns.xpBonus
    local class, role = BI.FoodFor()
    local level = ns.api.Safe(UnitLevel("player")) or 1
    local dish = XB.On()
    local apart = (ns.db.rotation or {}).recoverBuffFood == false
    local key = table.concat({ tostring(D.keyGen or D.gen), tostring(class), tostring(role), level, tostring(dish), tostring(apart) }, ":")
    if memo and memoKey == key then return memo.c, memo.o, memo.byId end
    local foods, byId = {}, {}
    for _, e in ipairs((BS.Groups()).food or {}) do
        e.score = e.gain and BI.FoodScore(e.gain, class, role) or nil
        foods[#foods + 1] = e
        byId[e.id] = e
    end
    local o = { level = level, xp = level < XB.MAX_LEVEL, dish = dish, apart = apart }
    memo, memoKey = { c = OF.Choose(foods, o), o = o, byId = byId }, key
    return memo.c, memo.o, byId
end
-- Is this food on its way out? (The Eat button doesn't offer it, the XP bonuses don't count it.)
function OF.Goes(id)
    local ok, c, o, byId = pcall(OF.Now)
    if not (ok and c and c.pick) or OF.Keeps(c, id) or D.Choice(id) == "keep" then return false end
    -- (What a step of your route just made or bought is kept a while: Items/RouteKeep.lua.)
    local made = ns.db.routeKeep and ns.db.routeKeep.made
    if made and made[id] then return false end
    return byId[id] ~= nil and OF.Say(byId[id], c, o) == "go"
end
-- For the diagnostics.
function OF.Line()
    local c, o = OF.Now()
    if not c then return "  one food: not judged (a hunter, or the food tick is off)" end
    local parts = {}
    for _, k in ipairs({ "pick", "backup", "dish" }) do
        if c[k] then parts[#parts + 1] = string.format("%s %s x%d (%s)", k, tostring(c[k].name), c[k].count or 0, OF.What(c[k], o.xp)) end
    end
    return "  one food: " .. (#parts > 0 and table.concat(parts, "; ") or "none held")
end
-- The bags' verdict for a food (BagSweep.lua BS.Check). e: its entry; i: the disposition item; sale(what): D.SaleOf.
function OF.Verdict(i, e, sale)
    local c, o = OF.Now()
    local what, why = OF.Say(e, c, o)
    if not what then return nil end
    if what == "go" then return BS.Goes(i, why, sale) end
    local v = BS.KeepVerdict(e)
    v.reason = string.format("%s (Flow keeps %d)", why, v.keepCount)
    return v
end
