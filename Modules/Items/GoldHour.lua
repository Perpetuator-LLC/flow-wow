-------------------------------------------------------------------------------
-- Flow - Items/GoldHour.lua
-- What makes you the most gold an hour: in Flow Auctions' Gold view, under the plan (26.53.16; 26.53.53: GoldPlan.lua).
--
-- "What is the fastest way that we have found to make gold? Is it running dungeons? Is it gathering herbs? Is it
-- skinning? From what areas? ... like higher quality leather will sell for more, but maybe we get less. Or, the higher
-- quality herbs, what areas are they frequently there, or are they disparate?"
--
-- Three short lists beside each other, each best first (and a sentence with the best of all for the diagnostics):
--   1. zones    what an hour in each zone or dungeon brought you this week, luck left out (FarmLog.lua F.Zones)
--   2. mobs     what you've fought and looted, beasts you skin and any other (26.53.53): what a corpse and its skin give
--               (DropLog.lua) at today's prices, over a kill's own time: the fight, afterwards, the walk to the next
--               (KillCost.lua). This sets poor leather quickly against good leather slowly, and either against a mob
--               whose drops sell
--   3. nodes    herbs and ore your skill can gather, tried or not: the price of one, and where it grows and in how
--               many places (Questie's data read as it is, never copied; your own spots). How many are up at once
--               isn't known, so there is no gold an hour here until you've gathered: then your own rate (FarmLog.lua's
--               time by what you did) stands over them, zone by zone
-- And mobs you haven't tried whose drops sell, with no gold an hour made up: MobDrops.lua, a step of the same job.
-- Prices are F.Value's: today's listing after the house's cut, or a vendor's when that's more. A listing isn't a sale:
-- said once, over the lists; what goes slower than you'd bring it says "slow".
--
-- G.Start works it out over frames, a few milliseconds each, when the view is opened; nothing runs at a reload but the
-- diagnostics' lines (G.Lines), which stop at a time limit too.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local G = {}
ns.goldHour = G

G.KEEP = 120        -- seconds an answer is kept
G.BUDGET = 4        -- milliseconds a frame
G.LINES_MS = 12     -- milliseconds the diagnostics' lines may take working it out
G.SHOWN = 5         -- lines a list
G.HINT_SECS = 7200  -- less time than this in a zone is a hint
G.SKINS = 5         -- skinned of a beast before it's listed
G.SKINS_SURE = 20   -- skinned before it's more than a hint
G.KILLS = 3         -- its fights timed before it's listed
G.KILLS_SURE = 5
G.CORPSES = 10      -- corpses looted whole before their loot counts
G.CORPSES_SURE = 30 -- and before a mob you don't skin is more than a hint
G.PICKS = 20        -- fewer than this many of a herb or ore going an hour is slow (about what an hour of gathering brings)

-------------------------------------------------------------------------------
-- Pure: the three lists
-------------------------------------------------------------------------------
-- Does it go slower than you'd bring it? rate: gone an hour at the auction house (nil: not known).
function G.Slow(rate, perHour) return rate ~= nil and rate < (perHour or 1) end

-- What was dear and slow, and how much came from things whose sales nobody followed. items: F.Rows'; lucky: left out.
-- -> { ids that sell slowly, dearest first }, copper from things with no rate known
function G.Sales(items, lucky, secs, rate)
    local out, unknown, skip = {}, 0, {}
    for _, it in ipairs(lucky or {}) do skip[it.id] = true end
    for _, it in ipairs(items or {}) do
        if not skip[it.id] then
            local r = rate(it.id)
            if r == nil then unknown = unknown + it.v
            elseif G.Slow(r, it.n / secs * 3600) then out[#out + 1] = it.id end
        end
    end
    return out, unknown
end

-- One kind of mob. e: its DropLog entry; kill: K.Kill's; walk: the walk to any mob (its own when known); value(id); luck: F.Luck;
-- bare: you can't skin it (its skin came to another character of yours).
-- -> { perHour, secs, skin (nil: not one you skin), loot (copper a corpse; nil: too few looted whole), skinned, looted, kills,
--      walk, anyWalk, hint, parts = { { id, share, v (copper a corpse) } }, lucky } or nil
function G.Mob(e, kill, walk, value, luck, bare)
    if not (e and kill) or kill.n < G.KILLS then return nil end
    local skins = not bare and (e.s or 0) >= G.SKINS
    if not skins and (e.a or 0) < G.CORPSES then return nil end
    local m = { skinned = skins and e.s or 0, looted = e.a or 0, kills = kill.n, fight = kill.secs, walk = kill.walk or walk, anyWalk = not kill.walk or nil,
                skin = skins and 0 or nil, parts = {}, lucky = {} }
    m.secs = kill.secs + (m.walk or 0)
    if m.secs <= 0 then return nil end
    for id, n in pairs(skins and e.k or {}) do
        local v = (value(id) or 0) * n / e.s
        m.skin = m.skin + v
        m.parts[#m.parts + 1] = { id = id, share = n / e.s, v = v, skin = true }
    end
    if m.looted >= G.CORPSES then
        local skin = m.skin or 0
        local items, total = {}, skin * m.looted
        for id, n in pairs(e.l or {}) do
            local v = (value(id) or 0) * n
            items[#items + 1] = { id = id, n = n, v = v, from = { kills = n } }
            total = total + v
        end
        local left, lucky = luck(items, total, m.secs * m.looted)
        m.loot, m.lucky = math.max(0, left / m.looted - skin), lucky
        local out = {}
        for _, it in ipairs(lucky) do out[it.id] = true end
        for _, it in ipairs(items) do
            if not out[it.id] then m.parts[#m.parts + 1] = { id = it.id, share = it.n / m.looted, v = it.v / m.looted } end
        end
    end
    table.sort(m.parts, function(a, b) if a.v ~= b.v then return a.v > b.v end return a.id < b.id end)
    m.each = (m.skin or 0) + (m.loot or 0)
    m.perHour = m.each / m.secs * 3600
    m.hint = m.kills < G.KILLS_SURE or (skins and m.skinned < G.SKINS_SURE) or (not skins and m.looted < G.CORPSES_SURE) or nil
    return m.perHour > 0 and m or nil
end

-- Where one kind grows. maps: { [map] = places }, one for each of its objects; learned: { [map] = places you gathered at }.
-- -> { { map, n } } most places first, how many in all
function G.Where(maps, learned)
    local by, out, all = {}, {}, 0
    for _, one in ipairs(maps or {}) do for map, n in pairs(one) do by[map] = (by[map] or 0) + n end end
    for map, n in pairs(learned or {}) do by[map] = math.max(by[map] or 0, n) end   -- (the same places, mostly)
    for map, n in pairs(by) do out[#out + 1] = { map = map, n = n }; all = all + n end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.map < b.map end)
    return out, all
end

-- The runs that were timed: herbs, ore or fish of one zone. rows: F.Rows'. -> { { source, zone, perHour, secs, hint } }
G.RUNS = { herbs = "Herbs", mining = "Ore", fishing = "Fishing" }
function G.Runs(rows, least)
    local out = {}
    for _, r in ipairs(rows or {}) do
        for source, act in pairs(r.acts or {}) do
            if G.RUNS[source] and act.secs >= least and act.v > 0 and r.zone ~= "?" then
                out[#out + 1] = { source = source, zone = r.zone, secs = act.secs, perHour = act.v / act.secs * 3600, hint = act.secs < G.HINT_SECS or nil }
            end
        end
    end
    table.sort(out, function(a, b)
        if a.perHour ~= b.perHour then return a.perHour > b.perHour end
        return a.zone .. a.source < b.zone .. b.source
    end)
    return out
end

-- The best of all with a gold an hour, and the best that's more than a hint (nil when that's the same).
-- d: { zones, mobs, runs }. -> { kind, row }, { kind, row }
function G.Best(d)
    local best, sure
    for _, kind in ipairs({ "zones", "mobs", "runs" }) do
        for _, row in ipairs(d[kind] or {}) do
            if row.perHour > 0 then
                if not best or row.perHour > best.row.perHour then best = { kind = kind, row = row } end
                if not row.hint and (not sure or row.perHour > sure.row.perHour) then sure = { kind = kind, row = row } end
            end
        end
    end
    if best and sure and sure.row == best.row then sure = nil end
    return best, sure
end

-------------------------------------------------------------------------------
-- Pure: words
-------------------------------------------------------------------------------
local function hours(secs) return string.format("%.1f h", secs / 3600) end
local function many(n, one, more) return string.format("%d %s", n, n == 1 and one or (more or one .. "s")) end

-- How much stands behind a mob's number: "83 skinned", "only 12 looted".
function G.Behind(m) return string.format("%s%d %s", m.hint and "only " or "", m.skin and m.skinned or m.looted, m.skin and "skinned" or "looted") end
-- One of the best, for the sentence: "kill and skin Highland Fleshstalker, about 2.9g while they keep coming (83 skinned)"
function G.Say(b, coin)
    local r = b.row
    if b.kind == "mobs" then
        return string.format("%s %s, about %s while they keep coming (%s%s)", r.skin and "kill and skin" or "kill", r.name, coin(r.perHour), r.hint and "a hint, " or "", G.Behind(r))
    end
    local what = b.kind == "runs" and (G.RUNS[r.source]:lower() .. " in " .. r.zone) or r.zone
    return string.format("%s, %s (%s%s)", what, coin(r.perHour), r.hint and "a hint, only " or "over ", hours(r.secs))
end
-- The sentence over the lists.
function G.Headline(d, coin)
    local best, sure = G.Best(d)
    local out = {}
    if best then
        out[1] = "|cffffd100Most gold an hour for you:|r " .. G.Say(best, coin) .. "."
        if sure then out[2] = "Surer: " .. G.Say(sure, coin) .. "." end
    else
        out[1] = "|cffffd100Most gold an hour for you:|r not known yet. Flow fills this in as you loot, skin and gather."
    end
    for _, n in ipairs(d.nodes or {}) do
        if n.each and n.picked == 0 then
            out[#out + 1] = string.format("Not tried: %s, %s each.", n.name, coin(n.each))
            break
        end
    end
    out[#out + 1] = "Prices are today's listings after the cut, not sales."
    return table.concat(out, " ")
end

-- A line's two halves. -> left, right
function G.ZoneCells(z, coin) return z.zone, string.format("%s, %s%s", coin(z.perHour), z.hint and "only " or "", hours(z.secs)) end
function G.MobCells(m, coin)
    return m.name, string.format("%s, %s%s", coin(m.perHour), G.Behind(m), m.slow and ", slow" or "")
end
function G.RunCells(r, coin)
    return G.RUNS[r.source] .. ", " .. r.zone, string.format("%s an hour, %s%s", coin(r.perHour), r.hint and "only " or "", hours(r.secs))
end
function G.NodeCells(n, coin)
    return n.name, string.format("%s, %s%s", n.each and coin(n.each) .. " each" or "no price", n.picked == 0 and "not tried" or "got " .. n.picked, n.slow and ", slow" or "")
end

-- What stands in a tooltip, after its name. name(id) -> text; coin; rate(id).
local function slowLine(ids, name)
    if #ids == 0 then return nil end
    local list = {}
    for i = 1, math.min(3, #ids) do list[i] = tostring(name(ids[i])) end
    return string.format("Slow to sell: fewer go in an hour than you'd bring: %s%s.", table.concat(list, ", "), #ids > 3 and string.format(" and %d more", #ids - 3) or "")
end
function G.ZoneTip(z, coin, name)
    local r, out = z.row, {}
    out[1] = string.format("%s an hour over %s in the last 7 days.%s", coin(z.perHour), hours(z.secs), z.hint and " That's a hint, not a measure: too little time." or "")
    local by = {}
    for s, v in pairs(r.by) do if v > 0 then by[#by + 1] = { s, v } end end
    if r.coin > 0 then by[#by + 1] = { "coin", r.coin } end
    table.sort(by, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    for i, e in ipairs(by) do by[i] = e[1] .. " " .. coin(e[2]) end
    if #by > 0 then out[#out + 1] = "In all, luck too: " .. table.concat(by, ", ") .. "." end
    local top = {}
    for i = 1, math.min(3, #r.items) do top[i] = string.format("%s x%d %s", tostring(name(r.items[i].id)), r.items[i].n, coin(r.items[i].v)) end
    if #top > 0 then out[#out + 1] = "Most from " .. table.concat(top, ", ") .. "." end
    if #z.lucky > 0 then
        local v, l = 0, {}
        for i, it in ipairs(z.lucky) do
            v = v + it.v
            if i <= 3 then l[i] = string.format("%s %s", tostring(name(it.id)), coin(it.v)) end
        end
        out[#out + 1] = string.format("Left out as luck (came once or twice, worth a lot): %s%s, %s in all.", table.concat(l, ", "),
            #z.lucky > 3 and string.format(" and %d more", #z.lucky - 3) or "", coin(v))
    end
    local timed = ns.farmLog.ActWords(r, coin)
    if timed then out[#out + 1] = "Your time there, by what you did: " .. timed .. "." end
    out[#out + 1] = slowLine(z.slow or {}, name)
    if (z.unknown or 0) > 0 then out[#out + 1] = string.format("%s of it is things Flow hasn't followed at the auction house: they may sell slowly.", coin(z.unknown)) end
    return out
end
function G.MobTip(m, coin, name)
    local out = {}
    out[1] = string.format("About %s an hour if there's always a next one: %d s a kill, %s a kill%s.", coin(m.perHour),
        math.floor(m.secs + 0.5), coin(m.each), m.skin and " with its skin" or "")
    if m.hint then out[#out + 1] = string.format("A hint: %s and %s timed.", G.Behind(m), many(math.floor(m.kills + 0.5), "kill")) end
    out[#out + 1] = string.format("The time: %d s fighting, looting and healing up%s.", math.floor(m.fight + 0.5),
        m.walk and string.format(", %d s walking to it%s", math.floor(m.walk + 0.5), m.anyWalk and " (your usual walk: its own isn't known)" or "") or "; the walk isn't known")
    local skin, loot = {}, {}
    for _, p in ipairs(m.parts) do
        local to = p.skin and skin or loot
        if #to < 4 and p.v > 0 then to[#to + 1] = string.format("%s %d%%", tostring(name(p.id)), math.max(1, math.floor(p.share * 100 + 0.5))) end
    end
    if m.skin then out[#out + 1] = string.format("Its skin, %s: %s.", coin(m.skin), #skin > 0 and table.concat(skin, ", ") or "nothing with a price") end
    if m.loot then
        out[#out + 1] = string.format("Its loot, %s: %s. Coin, grey things and gear aren't counted.", coin(m.loot), #loot > 0 and table.concat(loot, ", ") or "nothing with a price")
    else
        out[#out + 1] = string.format("Its loot isn't counted yet (%d of %d corpses).", m.looted, G.CORPSES)
    end
    if #m.lucky > 0 then out[#out + 1] = string.format("Left out as luck (came once or twice, worth a lot): %s.", tostring(name(m.lucky[1].id))) end
    if m.place then out[#out + 1] = string.format("Most of them: %s, %s.", m.place, many(m.places, "place")) end
    out[#out + 1] = slowLine(m.slow and { m.slow } or {}, name)
    return out
end
function G.RunTip(r, coin)
    return { string.format("%s an hour over %s of it, the walks to each counted (at most 5 minutes a walk).%s", coin(r.perHour), hours(r.secs),
        r.hint and " That's a hint, not a measure: too little time." or "") }
end
function G.NodeTip(n, coin)
    local out = {}
    out[1] = string.format("%s; it needs %s %d.", n.each and coin(n.each) .. " each" or "Flow has no price for it", n.prof, n.skill)
    out[#out + 1] = n.picked == 0 and "Not tried: you have looted none in the last 30 days, so there's no gold an hour to say."
        or string.format("You looted %d in the last 30 days.", n.picked)
    if n.where and #n.where > 0 then
        local list = {}
        for i = 1, math.min(4, #n.where) do list[i] = string.format("%s %d", n.where[i].name or "?", n.where[i].n) end
        out[#out + 1] = string.format("Places where one can grow: %s%s. How many are up at once isn't known.", table.concat(list, ", "),
            #n.where > 4 and string.format(", and %s more", many(#n.where - 4, "zone")) or "")
    else
        out[#out + 1] = n.where and "Where it grows isn't known: Questie has that, and it isn't here or has none." or "Where it grows: not looked up yet."
    end
    if n.beside and #n.beside > 0 then out[#out + 1] = string.format("In %s too: %s.", n.where[1].name or "?", table.concat(n.beside, ", ")) end
    if n.rate then out[#out + 1] = string.format("About %.0f go an hour at your auction house, over %.1f h of looks%s.", n.rate, n.looks or 0, n.slow and ": slow" or "")
    else out[#out + 1] = "How fast it sells isn't known: Flow follows what you carry or post." end
    if n.listed then out[#out + 1] = string.format("%d were listed at the last whole read.", n.listed) end
    return out
end

-------------------------------------------------------------------------------
-- Working it out, a few milliseconds at a time
-------------------------------------------------------------------------------
local spawns = {}    -- [object number] = { [map] = places } (false: Questie hasn't it), this session: they never move
local function mapName(map)
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or nil
end
-- Pure: a kind's places by map, from one object of Questie's. o: { name, spawns = { [area] = { { x, y } } } }; mapOf(area).
function G.Places(o, name, mapOf)
    if type(o) ~= "table" or type(o.spawns) ~= "table" then return nil end
    if type(o.name) == "string" and o.name:lower() ~= name:lower() then return nil end
    local out = {}
    for area, list in pairs(o.spawns) do
        local map, n = mapOf(area), 0
        for _, c in ipairs(list) do if c[1] and c[1] >= 0 then n = n + 1 end end
        if map and n > 0 then out[map] = (out[map] or 0) + n end
    end
    return out
end
local function rateOf()
    local B = ns.auctionBook
    local market = B and B.Market and B.Market() or {}
    return function(id)
        local mk = market[id]
        local d = mk and B.Demand(mk.d) or nil
        if not d then return nil end
        return d.short or d.perHour, d.short and d.shortHours or d.hours   -- (as the table under it has it, and over how long)
    end
end

-- What there is to do, a step at a time: each does a little of d. -> job = { d, steps, at }
function G.Job()
    local F, K = ns.farmLog, ns.killCost
    local d = { zones = {}, mobs = {}, runs = {}, nodes = {}, drops = {}, left = {} }
    local job = { d = d, at = 1 }
    local rate = rateOf()
    local nodes, pricing
    job.steps = {
        -- (Pricing your week is the dearest: one thing at a time, this step again until it's done. Kept, so the next has it.)
        function()
            pricing = pricing or coroutine.create(function() F.Week(nil, coroutine.yield) end)
            local ok, err = coroutine.resume(pricing)
            if not ok then error(err, 0) end
            if coroutine.status(pricing) ~= "dead" then job.at = job.at - 1 end
        end,
        function()
            local rows = F.Week()
            d.zones, d.runs = F.Zones(rows), G.Runs(rows, F.MIN_RATE)
            for _, z in ipairs(d.zones) do
                z.hint = z.secs < G.HINT_SECS or nil
                z.slow, z.unknown = G.Sales(z.row.items, z.lucky, z.secs, rate)
            end
        end,
        function()
            local my, store = A.Safe(UnitLevel("player")), ns.db.killCost or {}
            if type(my) ~= "number" then return end
            local overall, walk = K.Overall(store, my), K.Walking(store, my)
            for name, e in pairs(ns.db.dropLog or {}) do
                if store[name] and ((e.s or 0) >= G.SKINS or (e.a or 0) >= G.CORPSES) then
                    local m = G.Mob(e, K.Kill(K.Of(store, name, my), nil, overall), walk, F.Value, F.Luck, not (e.g and A.Skill(e.g)))
                    if m then
                        m.name = name
                        local top = m.parts[1]
                        if top and G.Slow(rate(top.id), top.share * 3600 / m.secs) then m.slow = top.id end
                        d.mobs[#d.mobs + 1] = m
                    end
                end
            end
            table.sort(d.mobs, function(a, b) if a.perHour ~= b.perHour then return a.perHour > b.perHour end return a.name < b.name end)
        end,
        function()
            local counted, items = F.Counted(), ns.nearby.Items(function(id) return A.ItemInfo and (A.ItemInfo(id)) or nil end)
            nodes = {}
            for name, n in ns:Each("gatherNode") do
                local rank, id = A.Skill(n.prof), items[name]
                if id and rank and rank >= n.skill then
                    local e = ns.auction and ns.auction.Entry and ns.auction.Entry(id) or nil
                    local row = { name = name, id = id, prof = n.prof, skill = n.skill, each = F.Value(id), picked = counted[id] or 0,
                                  listed = e and e.qty or nil, objects = n.objects }
                    row.rate, row.looks = rate(id)
                    row.slow = G.Slow(row.rate, G.PICKS) or nil
                    nodes[#nodes + 1] = row
                end
            end
            table.sort(nodes, function(a, b)
                if (a.each or -1) ~= (b.each or -1) then return (a.each or -1) > (b.each or -1) end
                return a.name < b.name
            end)
            d.nodes = nodes
            local here = ns.quests.QuestieDB and ns.quests.QuestieDB()
            -- (Where each lives, last: Questie takes a moment for each. The mobs shown, then the kinds, the dearest first.)
            job.steps[#job.steps + 1] = function()
                local names = {}
                for i = 1, math.min(G.SHOWN, #d.mobs) do names[i] = d.mobs[i].name end
                ns.mobDrops.Ask(names)
            end
            for i = 1, math.min(G.SHOWN, #d.mobs) do
                local m = d.mobs[i]
                job.steps[#job.steps + 1] = function() G.Live(m) end
            end
            job.steps[#job.steps + 1] = function() ns.mobDrops.Add(job, rate, mapName) end   -- (26.53.53: what you haven't tried)
            for _, n in ipairs(nodes) do
                for _, id in ipairs(n.objects or {}) do
                    if here and spawns[id] == nil then
                        job.steps[#job.steps + 1] = function()
                            spawns[id] = G.Places(ns.quests:QuestieGet("GetObject", id), n.name, function(area) return ns.quests:UiMapForArea(area) end) or false
                        end
                    end
                end
            end
            job.steps[#job.steps + 1] = function() G.Settle(nodes); d.whole = true end
        end,
    }
    return job
end
-- Each kind's zones, from what's been looked up so far.
function G.Settle(nodes)
    local grows = {}
    for _, n in ipairs(nodes or {}) do
        local maps, learned, waits = {}, {}, false
        for _, id in ipairs(n.objects or {}) do
            if spawns[id] then maps[#maps + 1] = spawns[id] elseif spawns[id] == nil then waits = true end
        end
        for _, s in ipairs(ns.db.gatherSpots and ns.db.gatherSpots[n.name] or {}) do learned[s.map] = (learned[s.map] or 0) + 1 end
        local where = G.Where(maps, learned)
        if #where > 0 or not waits or not (ns.quests.QuestieDB and ns.quests.QuestieDB()) then n.where = where end
        for i, w in ipairs(where) do
            if i <= 4 then w.name = mapName(w.map) end
            grows[w.map] = grows[w.map] or {}
            table.insert(grows[w.map], { name = n.name, n = w.n })
        end
    end
    -- (What else you'd pick in its best zone, the dearest first: the kinds come in that order.)
    for _, n in ipairs(nodes or {}) do
        n.beside = {}
        for _, o in ipairs(n.where and n.where[1] and grows[n.where[1].map] or {}) do
            if o.name ~= n.name and #n.beside < 4 then n.beside[#n.beside + 1] = o.name .. " " .. o.n end
        end
    end
end
-- Does steps until `budget` milliseconds have gone. -> done
function G.Run(job, budget, clock)
    clock = clock or debugprofilestop
    local t0 = clock()
    local t = t0
    job.goes = (job.goes or 0) + 1
    repeat
        local step = job.steps[job.at]
        if not step then return true end
        local this = job.at
        job.at = this + 1
        local ok, err = pcall(step)   -- (a step that isn't done sets job.at back to itself)
        local t1 = clock()
        if t1 - t > (job.slow or 0) then job.slow, job.slowAt = t1 - t, this end
        t = t1
        if not ok then
            job.err = tostring(err)
            if ns.problems then ns.problems.Note("lua error", "GoldHour.lua", job.err) end
        end
    until t - t0 >= budget
    return job.steps[job.at] == nil
end

-- The answer, kept G.KEEP seconds; worked out again over frames when it's older. after(): when there's a new one.
local kept, at, going
G.last = nil        -- how that went for the view: the frames it took and its slowest step (the diagnostics)
function G.Now() return kept end
function G.Start(after)
    if going or (kept and GetTime() - at < G.KEEP) then return false end
    local job = G.Job()
    going = job
    local function step()
        if going ~= job then return end   -- (stopped, and perhaps begun again since)
        if G.Run(job, G.BUDGET) then
            G.last = { goes = job.goes, slow = job.slow or 0, slowAt = job.slowAt or 0, steps = #job.steps }
            kept, at, going = job.d, GetTime(), nil
            if after then after() end
        else ns.perf.After(0, step) end
    end
    ns.perf.After(0, step)
    return true
end
-- The view was closed before it was done: the rest isn't worked out. Opened again, it starts over.
function G.Stop() going = nil end

-------------------------------------------------------------------------------
-- The diagnostics (the end of "--- farming")
-------------------------------------------------------------------------------
function G.Lines(d)
    if not d then
        local job = G.Job()
        local done = G.Run(job, G.LINES_MS)
        d = job.d
        if not done then G.Settle(d.nodes) end
        d.err = job.err
        G.lined = d   -- (the plan's lines, just after, go by the same: GoldPlan.lua)
    end
    local coin = ns.Money
    local function name(id) return A.ItemInfo and (A.ItemInfo(id)) or ns.itemName.Diag(id) end
    local out = { "Flow: gold an hour, as Flow Auctions' Gold view has it" .. (d.whole and "" or " (where things live and grow: not all looked up in the time given)")
        .. (d.err and ("; failed: " .. d.err) or "") }
    out[2] = "  " .. (G.Headline(d, coin):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    local function list(title, rows, cells, tip, max)
        out[#out + 1] = string.format("  %s: %d", title, #rows)
        for i = 1, math.min(max, #rows) do
            local l, r = cells(rows[i], coin)
            out[#out + 1] = string.format("    %s: %s | %s", l, r, table.concat(tip(rows[i], coin, name), " "))
        end
    end
    list("zones", d.zones, G.ZoneCells, G.ZoneTip, 8)
    list("mobs, looted and skinned", d.mobs, G.MobCells, G.MobTip, 8)
    list("gathering, timed", d.runs, G.RunCells, G.RunTip, 8)
    list("herbs and ore your skill can gather", d.nodes, G.NodeCells, G.NodeTip, 8)
    -- (26.53.53) Mobs whose drops sell and that you haven't tried enough of, and what was looked up and left out.
    out[#out + 1] = string.format("  drops worth a try: %d (of %d things that sell and could come near your best)", #(d.drops or {}), d.looked or 0)
    for _, r in ipairs(d.drops or {}) do
        local l, right = ns.mobDrops.Cells(r, coin, name)
        out[#out + 1] = string.format("    %s: %s | %s", l, right, table.concat(ns.mobDrops.Tip(r, coin, name), " "))
    end
    for _, x in ipairs(d.left or {}) do out[#out + 1] = string.format("    left out: %s: %s", tostring(name(x.id)), x.why) end
    if G.last then
        out[#out + 1] = string.format("  the view's last answer: %d steps over %d frames, the slowest %.1f ms (step %d)", G.last.steps, G.last.goes, G.last.slow, G.last.slowAt)
    end
    return out
end

-------------------------------------------------------------------------------
-- Its place in the Gold view (GoldPlan.lua makes the page and calls these)
-------------------------------------------------------------------------------
G.TOP, G.LINE = 16, 15              -- the headings; a line
G.H = G.TOP + G.SHOWN * G.LINE
local COLS = {
    { key = "zones", title = "An hour there brought you", tip = "Your last 7 days by zone or dungeon, at least half an hour there: all you looted at today's prices, over the time you were out. "
        .. "A dear thing that came once or twice is luck and left out; point at a line to see it. Less than 2 hours is a hint." },
    { key = "mobs", title = "Kill and loot, an hour", tip = "What a corpse, and its skin if you skin, has given you, over the time a kill takes you: the fight, looting and healing up, and the walk to the next. "
        .. "It holds as long as there's always a next one. Coin and gear aren't in it. Click one: the arrow points there." },
    { key = "nodes", title = "Herbs and ore you can gather", tip = "What one of each is worth, the dearest first, and whether you've tried it. How many are up at once isn't known, so an hour of it is only said once "
        .. "you've gathered for ten minutes in a zone: those lines come first. Click one: the arrow points at a place." },
}
-- Pure: a list's lines. d: G.Job's d (nil: not yet); has: { [profession] = true }. -> { { left, right, tip = fn, title } }
function G.ListOf(key, d, has, coin, name)
    local out = {}
    local function add(rows, cells, tip, kind)
        for _, r in ipairs(rows) do
            if #out >= G.SHOWN then return end
            local left, right = cells(r, coin)
            out[#out + 1] = { left = left, right = right, title = left, tip = function() return tip(r, coin, name) end, kind = kind or key, row = r }
        end
    end
    if not d then return { { left = "Working it out...", right = "" } } end
    if key == "zones" then
        add(d.zones, G.ZoneCells, G.ZoneTip)
        if #out == 0 then out[1] = { left = "Half an hour in a zone fills this.", right = "" } end
    elseif key == "mobs" then
        add(d.mobs, G.MobCells, G.MobTip)
        if #out == 0 then out[1] = { left = has.Skinning and string.format("Skin %d of a kind to see it.", G.SKINS) or string.format("Loot %d of a kind to see it.", G.CORPSES), right = "" } end
    else
        add(d.runs, G.RunCells, G.RunTip, "runs")
        -- (Room is kept for two of the kinds, so what you haven't tried is still there.)
        for i = #out, G.SHOWN - 1, -1 do if #d.nodes >= 2 then out[i] = nil end end
        add(d.nodes, G.NodeCells, G.NodeTip)
        if #out == 0 then out[1] = { left = (has.Herbalism or has.Mining) and "Nothing yet." or "This needs Herbalism or Mining.", right = "" } end
    end
    return out
end

-- Made inside page f, its headings `top` under the page's top. A line is clicked through click(line) (GoldPlan.lua).
function G.Build(f, top, click)
    local b = CreateFrame("Frame", nil, f)
    b:SetPoint("TOPLEFT", 10, -top); b:SetPoint("TOPRIGHT", -10, -top)
    b:SetHeight(G.H)
    b.cols = {}
    local w = (f:GetWidth() - 20 + 12) / #COLS   -- (12 between two lists)
    for c, col in ipairs(COLS) do
        local list = { rows = {} }
        for i = 0, G.SHOWN do
            local r = G.LineOf(b, w - 12, i == 0, click)
            r:SetPoint("TOPLEFT", (c - 1) * w, i == 0 and 0 or -(G.TOP + (i - 1) * G.LINE))
            if i == 0 then list.head = r else list.rows[i] = r end
        end
        G.SetLine(list.head, { left = col.title, right = "", title = col.title, tip = function() return { col.tip } end })
        b.cols[col.key] = list
    end
    f.gold = b
    return b
end
-- One line of a list: words at the left, cut where the right ones begin; pointing at it explains it, a click is click(line).
function G.LineOf(parent, width, head, click)
    local r = CreateFrame("Button", nil, parent)
    r:SetSize(width, G.LINE)
    r.right = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.right:SetPoint("RIGHT"); r.right:SetJustifyH("RIGHT"); r.right:SetWordWrap(false)
    r.left = r:CreateFontString(nil, "OVERLAY", head and "GameFontNormalSmall" or "GameFontHighlightSmall")
    r.left:SetPoint("LEFT"); r.left:SetPoint("RIGHT", r.right, "LEFT", -4, 0)
    r.left:SetJustifyH("LEFT"); r.left:SetWordWrap(false)
    if not head then
        r.hl = r:CreateTexture(nil, "HIGHLIGHT")
        r.hl:SetAllPoints()
        r.hl:SetColorTexture(1, 1, 1, 0.08)
    end
    r:SetScript("OnEnter", function(self)
        local l = self.line
        if not (l and l.tip) then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(l.title, 1, 0.82, 0)
        for _, text in ipairs(l.tip()) do GameTooltip:AddLine(text, 0.85, 0.85, 0.85, true) end
        if l.click then GameTooltip:AddLine("Click: " .. l.click, 0.4, 0.8, 1, true) end
        local hint = ns.priceChart.ClickHint(self)
        if hint then GameTooltip:AddLine(hint, 0.4, 0.8, 1, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if click then
        r:SetScript("OnClick", function(self) if self.line and self.line.click then click(self.line) end end)
        ns.priceChart.AltClick(r, function(self) local l = self.line return l and l.row and l.row.id end)
    end
    return r
end
function G.SetLine(r, l)
    r.line = l
    r.left:SetText(l and l.left or ""); r.right:SetText(l and l.right or "")
    r:SetShown(l ~= nil)
end
-- Where a mob lives, when that wasn't known yet (its places come with a search of the quest data that takes a moment).
function G.Live(m)
    if m.map then return end
    m.map, m.places = ns.mobDrops.Home(m.name)
    m.place = m.map and mapName(m.map) or nil
end
-- can(kind, row) -> what a click on such a line does, in words, or nil
function G.Paint(f, can)
    local b = f and f.gold
    if not b then return end
    local d, coin = G.Now(), ns.Money
    local has = {}
    for _, p in ipairs({ "Skinning", "Herbalism", "Mining" }) do has[p] = A.Skill(p) ~= nil end
    for i = 1, math.min(G.SHOWN, d and #d.mobs or 0) do G.Live(d.mobs[i]) end
    local function name(id) return A.ItemInfo and (A.ItemInfo(id)) or ns.itemName.Say(id) end
    for _, col in ipairs(COLS) do
        local lines = G.ListOf(col.key, d, has, coin, name)
        for i, r in ipairs(b.cols[col.key].rows) do
            local l = lines[i]
            if l and l.row then l.click = can and can(l.kind, l.row) or nil end
            G.SetLine(r, l)
        end
    end
end
