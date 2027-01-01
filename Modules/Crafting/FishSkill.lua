-------------------------------------------------------------------------------
-- Flow - Crafting/FishSkill.lua
-- Your Fishing skill against what a zone's water asks: your own, what's on you now, and what you could put on (26.53.61).
--
-- "I'm at 123, and this area needs 130 ... it should just tell me what I can use to get there. I have the fish that gives
-- plus 8 in my bags." Flow compared your own skill with the zone's number and sent you to another zone.
--
-- Three numbers, never mixed up:
--   your own    trains, learns recipes, gains points: ns.api.Skill("Fishing"), as everywhere else in Flow
--   on you      a food, a potion, a lure on your pole, the pole itself (FK.On): counted wherever a zone's water is
--               compared (FK.Water: the zone card, the Fishing tab, the Fishing step)
--   to put on   in your bags, or sold near you (FK.Way): said as a way to fish here, never counted as skill you have
--
-- How much, for how long and what a lure asks for are read from the game's own text of the item or the buff (FK.Read).
-- Nothing about an item is written down here but which ones are lures (Actions.lua's X.LURES).
--
-- NOT KNOWN: does a bonus count for a zone's water on this client? It did in the first game; nobody has seen it here yet.
-- So Flow says "if bonuses count here as they did in the first game", and keeps each catch and each refusal with your own
-- skill, the bonus and what the zone asks (FK.Note, in the diagnostics with the fishing spots). A catch your own skill
-- was too low for settles it one way, a refusal that names your own number the other (FK.Counts); Flow goes by that.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local FK = {}
ns.fishSkill = FK

FK.KEEP = 1            -- seconds what's on you and in your bags is kept
FK.SOLD_KEEP = 30      -- ... and what's sold near you
FK.NEAR = 1000         -- yards: a vendor over the zone's border this near is near you
FK.LOG = 40            -- catches and refusals kept
FK.SPARE = 60          -- seconds a bonus must have left when you get to a spot for it to count there
FK.SLOTS = { 16, 1, 10, 8 }   -- where gear raises Fishing: the pole, a hat, gloves, boots

-- (For every character: what it tells is how the game counts, not something about one of them.)
ns:OnLoad(function(saved) saved.fishLog = saved.fishLog or {} end)

-------------------------------------------------------------------------------
-- Pure: what the game's text says
-------------------------------------------------------------------------------
local AMOUNT = {
    "(%d+) fishing skill",                      -- "you will become well fed and gain 8 Fishing Skill for 15 min"
    "fishing skill is increased by (%d+)", "fishing skill by (%d+)", "fishing by (%d+)", "fishing is increased by (%d+)",
    "fishing %+(%d+)", "fishing skill %+(%d+)", "%+(%d+) fishing", "fishing lure %(?%+(%d+)",
}
-- One line -> how much it raises Fishing by, for how many minutes (nil: it doesn't say). nil: it isn't about that.
function FK.Read(text)
    if type(text) ~= "string" then return nil end
    local s = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|4(%w+):%w+;", "%1"):lower()
    if not s:find("fishing", 1, true) or s:find("^%s*requires") or s:find("^%s*teaches") then return nil end
    for _, p in ipairs(AMOUNT) do
        local _, to, n = s:find(p)
        n = tonumber(n)
        if n and n > 0 then
            local rest = s:sub(to + 1)
            local much, unit = rest:match("for (%d+) (%a+)")
            if not much then much, unit = rest:match("%((%d+) (%a+)") end
            local per = unit and (unit:find("^min") and 1 or (unit:find("^h") and 60) or (unit:find("^sec") and 1 / 60)) or nil
            return n, much and per and tonumber(much) * per or nil
        end
    end
    return nil
end
-- An item's tooltip -> what it does for Fishing: { amount, mins, kind = "food", "use" or "lure", need = the skill it asks for };
-- nil: nothing you put on for a while (a pole and a hat aren't: they've no minutes).
function FK.Boost(lines, isLure)
    local all = ""
    for _, l in ipairs(lines or {}) do all = all .. "\n" .. tostring(l) end
    for _, l in ipairs(lines or {}) do
        local amount, mins = FK.Read(l)
        if amount and mins then
            local low, need = all:lower(), nil
            for _, n in ipairs(A.SkillNeeds(lines)) do if n.name == "Fishing" then need = n.need end end
            local lure = isLure or low:find("your fishing pole", 1, true) ~= nil
            return { amount = amount, mins = mins, need = need or 1,
                     kind = lure and "lure" or (low:find("eating", 1, true) or low:find("well fed", 1, true)) and "food" or "use" }
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Pure: what gets you there
-------------------------------------------------------------------------------
-- o: { need = what the water asks, own, bonus = on you and counted, food, lure = how much of that is food's, a lure's;
--      bag = { boost } (each also id, name, n), sold = { boost } (also who, d, price), nearest first }
-- -> nil: you can fish it. Else { short, use = { boosts to put on, in order }, buy = the last of them is bought }; use nil:
--    nothing Flow knows of is enough.
-- In the order you'd do it: a food or a potion you carry, a lure you carry that your own skill can put on, one of each,
-- one sold near you (with a food you carry when it takes both). Of two that are enough, the smaller: the big one keeps.
-- A food takes the place of the food that's on you, a lure of the lure on your pole.
function FK.Way(o)
    local short = o.need - o.own - (o.bonus or 0)
    if short <= 0 then return nil end
    local function gain(b) return b.amount - (b.kind == "food" and o.food or b.kind == "lure" and o.lure or 0) end
    local foods, lures = {}, {}
    for _, b in ipairs(o.bag or {}) do
        if b.kind ~= "lure" then foods[#foods + 1] = b elseif (b.need or 1) <= o.own then lures[#lures + 1] = b end
    end
    local function least(list, than)
        local best
        for _, b in ipairs(list) do if gain(b) >= than and gain(b) > 0 and (not best or gain(b) < gain(best)) then best = b end end
        return best
    end
    local function most(list)
        local best
        for _, b in ipairs(list) do if gain(b) > 0 and (not best or gain(b) > gain(best)) then best = b end end
        return best
    end
    local one = least(foods, short) or least(lures, short)
    if one then return { short = short, use = { one } } end
    local top = most(foods)
    local with = top and least(lures, short - gain(top))
    if with then return { short = short, use = { least(foods, short - gain(with)), with } } end
    for _, both in ipairs({ false, true }) do
        for _, b in ipairs((not both or top) and o.sold or {}) do
            if (b.need or 1) <= o.own and gain(b) + (both and gain(top) or 0) >= short then
                return { short = short, use = both and { least(foods, short - gain(b)), b } or { b }, buy = true }
            end
        end
    end
    return { short = short }
end
-- Every single thing that would be enough, the way's own left out: the ones said with Ctrl.
function FK.Others(o, way)
    local out, taken = {}, {}
    for _, b in ipairs(way and way.use or {}) do taken[b.id] = true end
    for _, list in ipairs({ o.bag or {}, o.sold or {} }) do
        for _, b in ipairs(list) do
            if not taken[b.id] then
                local alone = FK.Way({ need = o.need, own = o.own, bonus = o.bonus, food = o.food, lure = o.lure, [list == o.bag and "bag" or "sold"] = { b } })
                if alone and alone.use then taken[b.id] = true; out[#out + 1] = b end
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------
local function mins(b) return string.format("+%d for %d min", b.amount, math.floor(b.mins + 0.5)) end
FK.Gain = mins
-- "eat a Bristle Whisker Catfish (+8 for 15 min)"
function FK.Do(b)
    if b.who then
        local at = {}
        if b.price then at[#at + 1] = ns.Money(b.price) end
        if b.d then at[#at + 1] = string.format("%d yd", math.floor(b.d + 0.5)) end
        return string.format("buy %s from %s%s and put it on your pole (%s)", b.name, b.who, #at > 0 and (" (" .. table.concat(at, ", ") .. ")") or "", mins(b))
    end
    if b.kind == "lure" then return string.format("put %s on your pole (%s)", b.name, mins(b)) end
    return string.format("%s %s %s (%s)", b.kind == "food" and "eat" or "use", b.name:find("^[AEIOUaeiou]") and "an" or "a", b.name, mins(b))
end
function FK.Short(n) return string.format("%d point%s short", n, n == 1 and "" or "s") end
-- "7 points short: eat a Bristle Whisker Catfish (+8 for 15 min) and fish here"
function FK.Words(way)
    if not way.use then return FK.Short(way.short) end
    local parts = {}
    for i, b in ipairs(way.use) do parts[i] = FK.Do(b) end
    return FK.Short(way.short) .. ": " .. table.concat(parts, ", ") .. " and fish here"
end
-- What it comes to, and what isn't known about it. counts: FK.Counts'
function FK.Sum(way, own, bonus, need, food, lure, counts)
    local all = own + bonus
    for _, b in ipairs(way.use) do all = all + b.amount - (b.kind == "food" and food or b.kind == "lure" and lure or 0) end
    return string.format("That makes %d of the %d it asks%s.", all, need, counts and "" or ", if a bonus counts here as it did in the first game")
end

-- What the catches and refusals say: does a bonus count for a zone's water? true, false, or nil: not seen yet. The latest
-- that tells decides. log: { { own, bonus, need, what = "catch" or "low", said = the number the game named } }
function FK.Counts(log)
    for i = #(log or {}), 1, -1 do
        local e = log[i]
        if (e.bonus or 0) > 0 and e.need then
            if e.what == "catch" and e.own < e.need and e.own + e.bonus >= e.need then return true end
            if e.what == "low" and e.said and e.own < e.said and e.own + e.bonus >= e.said then return false end
        end
    end
    return nil
end
-- Keeps one: the same again in a row is counted.
function FK.Add(log, e, max)
    local last = log[#log]
    if last and last.zone == e.zone and last.own == e.own and last.bonus == e.bonus and last.what == e.what and last.said == e.said then
        last.n, last.at = (last.n or 1) + 1, e.at
        return last
    end
    log[#log + 1] = e
    while #log > (max or FK.LOG) do table.remove(log, 1) end
    return e
end

-------------------------------------------------------------------------------
-- On you now
-------------------------------------------------------------------------------
local function texts(data)
    local out = {}
    for _, l in ipairs(data and data.lines or {}) do
        local s = A.Safe(l.leftText)
        if type(s) == "string" and s ~= "" then out[#out + 1] = s end
    end
    return out
end
local said = {}   -- [a buff's spell number] = how much its text raises Fishing by, or false (kept once the game has the text)
-- Your buffs that raise Fishing: { { name, amount, left } }
function FK.Buffs()
    local out = {}
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex and C_TooltipInfo and C_TooltipInfo.GetUnitAura) then return out end
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not (ok and a) then break end
        local id = A.Safe(a.spellId)
        local amount = id and said[id]
        if amount == nil then
            local okT, data = pcall(C_TooltipInfo.GetUnitAura, "player", i, "HELPFUL")
            local lines = okT and texts(data) or {}
            for _, l in ipairs(lines) do amount = amount or FK.Read(l) end
            if id and #lines > 1 then said[id] = amount or false end   -- (its name alone: the text hasn't come yet)
        end
        if amount then
            local ends = A.Safe(a.expirationTime)
            out[#out + 1] = { name = A.Safe(a.name) or "a buff", amount = amount, kind = "food",
                              left = type(ends) == "number" and ends > 0 and math.max(0, ends - GetTime()) or nil }
        end
    end
    return out
end
-- What you wear that raises it, and the lure on your pole.
function FK.Gear()
    local out = {}
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem and GetInventoryItemID) then return out end
    for _, slot in ipairs(FK.SLOTS) do
        local id = GetInventoryItemID("player", slot)
        if id and (slot ~= 16 or ns.actions.IsPole(id)) then
            local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
            for _, l in ipairs(ok and texts(data) or {}) do
                local amount, m = FK.Read(l)
                if amount then
                    local lure = slot == 16 and (m ~= nil or l:lower():find("lure", 1, true) ~= nil)
                    out[#out + 1] = { name = lure and "the lure on your pole" or (A.ItemInfo(id)) or "what you wear", amount = amount,
                                      kind = lure and "lure" or "gear", left = lure and FK.LureLeft() or nil }
                end
            end
        end
    end
    return out
end
function FK.LureLeft()
    if not GetWeaponEnchantInfo then return nil end
    local ok, has, ms = pcall(GetWeaponEnchantInfo)
    ms = ok and A.Safe(has) and tonumber(A.Safe(ms))
    return ms and ms / 1000 or nil
end

-- Pure: the bonus. game: the modifier the game gives with the skill (nil or 0: none, or it doesn't say; whether it has food and
-- a lure in it isn't known, so the larger of the two counts, never both); parts: what Flow read itself
-- -> { bonus, game, parts, food, lure }
function FK.SumUp(game, parts)
    local read, food, lure = 0, 0, 0
    for _, p in ipairs(parts) do
        read = read + p.amount
        if p.kind == "food" then food = food + p.amount elseif p.kind == "lure" then lure = lure + p.amount end
    end
    return { bonus = math.max(game or 0, read), game = game or 0, read = read, parts = parts, food = food, lure = lure }
end
local on, onAt = nil, -100
function FK.On()
    if on and GetTime() - onAt < FK.KEEP then return on end
    local parts = {}
    for _, get in ipairs({ FK.Buffs, FK.Gear }) do
        local ok, list = pcall(get)
        if ok then for _, p in ipairs(list) do parts[#parts + 1] = p end
        else ns.problems.Note("data", "what raises your Fishing now", tostring(list)) end
    end
    local _, _, _, game = ns.skinLog.Skill("Fishing")
    on, onAt = FK.SumUp(game, parts), GetTime()
    return on
end
function FK.Forget() on, onAt, FK.now = nil, -100, nil end

function FK.Seen() return FK.Counts(ns.db.fishLog) end
-- The bonus that counts for a zone's water now. after: seconds from now (you're on your way): what has run out by then
-- doesn't.
function FK.Bonus(after)
    if FK.Seen() == false then return 0 end
    local o = FK.On()
    if not after then return o.bonus end
    local gone = 0
    for _, p in ipairs(o.parts) do if p.left and p.left < after + FK.SPARE then gone = gone + p.amount end end
    return math.max(0, o.bonus - gone)
end
-- Your skill as a zone's water sees it. own: your own (nil: unknown, and so is this)
function FK.Water(own, after) return own and own + FK.Bonus(after) end

-------------------------------------------------------------------------------
-- In your bags, and sold near you
-------------------------------------------------------------------------------
local boosts, tries = {}, {}   -- [item] = FK.Boost's, or false: it isn't one (kept once the game has its text)
function FK.BoostOf(id)
    if boosts[id] ~= nil then return boosts[id] or nil end
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    local lines = ok and texts(data) or {}
    local name = A.ItemInfo(id)
    if (not name or #lines < 2) and (tries[id] or 0) < 5 then   -- (after that: a thing of one line, a stone)
        tries[id] = (tries[id] or 0) + 1
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
        return nil
    end
    local lure = false
    for _, l in ipairs(ns.actions.LURES) do if l == id then lure = true end end
    local b = FK.Boost(lines, lure)
    if b then b.id, b.name = id, name end
    boosts[id] = b or false
    return b
end
-- What you carry that raises Fishing for a while and you can use.
function FK.Bag()
    local out, seen = {}, {}
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return out end
    for bag = 0, 4 do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local id = C.GetContainerItemID(bag, slot)
            if id and not seen[id] then
                seen[id] = true
                local b = FK.BoostOf(id)
                -- (A lure goes by the skill it asks for: the game may call it unusable for want of a pole in your hand.)
                if b and (b.kind == "lure" or not A.IsUsableItem or A.IsUsableItem(id) ~= false) then
                    out[#out + 1] = setmetatable({ n = A.Count(id) }, { __index = b })
                end
            end
        end
    end
    return out
end
-- Who sells an item near you, nearest first: { { name, d, map, x, y } }. (Questie's sellers and the ones Flow has read;
-- never the other side's.)
function FK.Sellers(id, me, zone)
    local N, out = ns.nav, {}
    local function add(name, map, x, y)
        local cont, wx, wy = N:ToWorld(map, x, y)
        if not wx or cont ~= me.cont then return end
        local d = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2)
        if d <= FK.NEAR or N.ZoneOf(map) == zone then out[#out + 1] = { name = name, d = d, map = map, x = x, y = y } end
    end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    for _, npc in ipairs(ns.skillPlan.SellersOf(id)) do
        if ns.places.FriendlyTo(npc.faction, mine) then
            for area, list in pairs(npc.spawns) do
                local map = ns.quests:UiMapForArea(area)
                for _, c in ipairs(map and list or {}) do if c[1] and c[1] >= 0 then add(npc.name, map, c[1] / 100, c[2] / 100) end end
            end
        end
    end
    for _, s in ipairs(ns.sellers.Known(id)) do add(s.name, s.map, s.x, s.y) end
    table.sort(out, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.name < b.name end)
    return out
end
local sold, soldAt, soldZone = nil, -100, nil
-- The lures sold near you, each at its nearest seller, nearest first.
function FK.Sold(me, zone)
    if sold and soldZone == zone and GetTime() - soldAt < FK.SOLD_KEEP then return sold end
    local out, whole = {}, true
    for _, id in ipairs(ns.actions.LURES) do
        local b = FK.BoostOf(id)
        if boosts[id] == nil then whole = false end
        local s = b and FK.Sellers(id, me, zone)[1]
        if s then out[#out + 1] = setmetatable({ who = s.name, d = s.d, at = s, price = ns.skillPlan.Price(id) }, { __index = b }) end
    end
    table.sort(out, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.amount < b.amount end)
    -- (An item's text still on its way: asked again soon.)
    sold, soldZone, soldAt = out, zone, whole and GetTime() or GetTime() - FK.SOLD_KEEP + 3
    return out
end

-- The water where you are: { zone, need, own, bonus (counted), on, way (nil: you can fish it), others }, or nil: no water
-- Flow knows of, or your skill or place isn't known. own: your skill, when the caller has it; zone: likewise.
function FK.Here(own, zone)
    local me = ns.nav:PlayerPos()
    if not own then own = ns.mapZoneLevels.OwnSkill() end
    zone = zone or (me and me.map and (ns.nav.ZoneOf(me.map) or me.map))
    local need = own and zone and ns.fishSpots.Need(zone, ns.mapZoneLevels.ZONES)
    if not need then return nil end
    local k = FK.now
    if k and k.own == own and k.zone == zone and GetTime() - k.at < FK.KEEP then return k end
    k = { zone = zone, need = need, own = own, on = FK.On(), bonus = FK.Bonus(), counts = FK.Seen(), at = GetTime() }
    if own + k.bonus < need then
        local o = { need = need, own = own, bonus = k.bonus, food = k.on.food, lure = k.on.lure }
        if k.counts ~= false then
            o.bag = FK.Bag()
            o.sold = me and me.wx and FK.Sold(me, zone) or {}
        end
        k.way = FK.Way(o)
        k.others = k.way and FK.Others(o, k.way) or {}
    end
    FK.now = k
    return k
end
-- Its tooltip lines when the water asks too much: { { text, colour } }. ctrl: the rest too
function FK.WellFed() return (A.Buff("player", "Well Fed")) == true end   -- (any food's: a new one takes its place)
function FK.Lines(k, ctrl)
    local out, T = {}, ns.theme
    local way = k and k.way
    if not way then return out end
    if way.use then
        out[1] = { FK.Sum(way, k.own, k.bonus, k.need, k.on.food, k.on.lure, k.counts), T.good }
        if #k.others > 0 and not ctrl then out[#out + 1] = { "Ctrl: other ways to fish here.", T.muted } end
    end
    if ctrl then
        if way.use and way.use[1].kind == "food" and k.on.food == 0 and FK.WellFed() then
            out[#out + 1] = { "It takes the place of the Well Fed you have now." }
        end
        for _, b in ipairs(k.others) do out[#out + 1] = { "Or " .. FK.Do(b) .. "." } end
        out[#out + 1] = { k.counts and "Flow has seen a bonus count for a zone's water: you caught fish your own skill was too low for."
            or k.counts == false and "The game turned you away by your own skill with a bonus on you, so Flow counts none here."
            or "Flow hasn't seen yet whether a bonus counts for a zone's water in this game. Your next catch or refusal tells it.", T.muted }
    end
    return out
end
-- The Fishing step's short tooltip (StepTip.lua), one line: what to put on to fish here, when here is where it goes
-- (26.53.96); else why it goes where it does (FishPlan.lua).
ns:Register("stepNote", "fishing", { rank = 32, now = function(goal)
    if goal.key ~= "skill:Fishing" then return nil end
    local k = FK.Here()
    if k and k.way and k.way.use and k.zone == (goal.fishZone or k.zone) then return FK.Words(k.way) .. "." end
    return goal.fishZone and not goal.forWater and ns.fishPlan.Line(goal.fishZone) or nil
end })
-- What says whether the answer is another one.
function FK.Sig(k)
    local ids = {}
    for i, b in ipairs(k and k.way and k.way.use or {}) do ids[i] = b.id .. (b.who and "$" or "") end
    return k and string.format("%d|%d|%s", k.own, k.bonus, table.concat(ids, ",")) or "none"
end

-------------------------------------------------------------------------------
-- The button: eat it before the first cast
-------------------------------------------------------------------------------
-- Only at your own fishing (your pole on, at the water), when the food or potion is what makes this water fishable. A lure
-- has its own step (X.LureStep). While you eat it nothing is cast: that stands you up before it's on you.
function FK.Busy()   -- an enemy targeted, or your line is out
    if UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDead("target") then return true end
    return UnitChannelInfo ~= nil and A.Safe((UnitChannelInfo("player"))) == "Fishing"
end
function FK.Step(ctx)
    if not (ctx and ctx.fishing and ctx.pole) or ctx.noWater then return nil end
    local k = FK.Here()
    if not (k and k.way) then return nil end
    -- (The one this step offered is gone from your bags and you're eating: it may have been your last. The game takes a
    -- moment to say you're eating: a second press in it would use up another.)
    local o = FK.offer
    local used = o and o.food and GetTime() - o.at < 40 and A.Count(o.id) < o.n
    if used then o.gone = o.gone or GetTime() end
    if used and (ns.rotation.EatingNow() or GetTime() - o.gone < 2) then
        return { type = "wait", icon = A.ItemIcon(o.id), fish = true, label = "Stay sitting: +" .. o.amount .. " Fishing comes as you eat",
                 reason = "The water here asks for more than your skill, and what you're eating makes it up" }
    end
    local b = k.way.use and k.way.use[1]
    if not b or b.kind == "lure" or b.who then return nil end
    if FK.Busy() then return nil end
    local icon = A.ItemIcon(b.id)
    if ns.buffItems.Moving() then return nil end
    FK.offer = { id = b.id, n = A.Count(b.id), at = GetTime(), food = b.kind == "food", amount = b.amount }
    return { type = "item", item = "item:" .. b.id, icon = icon, fish = true, still = true, wellFed = b.kind == "food" or nil,
             label = (b.kind == "food" and "Eat: " or "Use: ") .. b.name,
             reason = string.format("The water here needs Fishing %d, you have %d: this is %s", k.need, k.own + k.bonus, mins(b)) }
end
ns:Register("action", "fish:boost", { order = 15, get = FK.Step })

-------------------------------------------------------------------------------
-- What the game did, for the next save to settle it
-------------------------------------------------------------------------------
-- Pure: what a message says about fishing: "low" (and the number it names), "away" (it got away), "early" (nothing was on
-- the hook yet), or nil.
-- g: the game's own words
function FK.Refusal(msg, g)
    if type(msg) ~= "string" then return nil end
    for _, e in ipairs({ { g.SPELL_FAILED_FISHING_TOO_LOW, "low" }, { g.ERR_FISH_ESCAPED, "away" }, { g.ERR_FISH_NOT_HOOKED, "early" } }) do
        if type(e[1]) == "string" then
            local p = e[1]:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0"):gsub("%%%d?%$?d", "(%%d+)"):gsub("%%%d?%$?s", ".-")
            local _, to, n = msg:find("^" .. p .. "$")
            if to then return e[2], tonumber(n) end
        end
    end
    return nil
end
function FK.Note(what, number)
    FK.Forget()
    local k = FK.Here()
    if not k then return nil end
    local e = FK.Add(ns.db.fishLog, { at = date and date("%m-%d %H:%M") or nil, zone = k.zone, need = k.need, own = k.own, bonus = k.on.bonus,
                                      game = k.on.game, what = what, said = number })
    FK.Forget()
    return e
end
ns:On("LOOT_OPENED", function()
    if not IsFishingLoot then return end
    local ok, fishing = pcall(IsFishingLoot)
    if ok and A.Safe(fishing) == true then pcall(FK.Note, "catch") end
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    local what, number = FK.Refusal(A.Safe(msg), _G)
    if what and what ~= "early" then pcall(FK.Note, what, number) end
end)

function FK.Diag()
    local o = FK.On()
    local bits = {}
    for _, p in ipairs(o.parts) do bits[#bits + 1] = string.format("%s +%d%s", p.name, p.amount, p.left and string.format(" (%d s left)", p.left) or "") end
    local seen = FK.Seen()
    local out = { string.format("  a bonus on your Fishing now: +%d (the game's own number %d; read by Flow: %s). Does one count for a zone's water? %s",
        o.bonus, o.game, #bits > 0 and table.concat(bits, ", ") or "nothing", seen == nil and "not seen yet" or seen and "yes, seen" or "no, seen") }
    local k = FK.Here()
    if k then
        out[#out + 1] = string.format("  the water here (zone %d) asks %d, yours is %d +%d: %s", k.zone, k.need, k.own, k.bonus, k.way and FK.Words(k.way) or "enough")
        for _, b in ipairs(k.others or {}) do out[#out + 1] = "    or " .. FK.Do(b) end
    end
    for _, e in ipairs(ns.db.fishLog) do
        out[#out + 1] = string.format("  %s %s%s in zone %d (asks %d): own %d, bonus %d (the game's %d)%s", tostring(e.at),
            e.what == "catch" and "caught something" or e.what == "low" and "refused, too low" or "it got away",
            e.said and (" (it named " .. e.said .. ")") or "", e.zone, e.need, e.own, e.bonus, e.game or 0, e.n and (" x" .. e.n) or "")
    end
    return out
end
