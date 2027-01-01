-------------------------------------------------------------------------------
-- Flow - Nav/EliteAreas.lua
-- A step in the middle of elites says so, and waits while you're alone (26.52.127).
--
-- The Vile Reef's tablet lies on the sea floor among the Saltscale, all elite. Flow sent a level 39 druid there alone
-- as the first step, and they died to a Saltscale Hunter (36, elite) after 130 seconds. Encrusted Tail Fins, among
-- the same murlocs, was held: only a step that asks you to KILL an elite was looked at (Goals.lua). A step to pick
-- something up, use something, reach a place or talk to somebody never looked at what lives round its spot.
--
-- What counts as "among elites" (EA.Judge), measured on every quest spot in the quest data (5,900 steps, both sides):
--   * the hostile mobs seen within EA.NEAR yards of the spot: at least EA.LEAST elite ones, of EA.KINDS kinds or more,
--     and at least EA.SHARE of all the hostile ones there. The Vile Reef: 11 of 18. Stromgarde, Pyrewood, Dun Garok,
--     Hearthglen and Mo'grosh come out; a camp with one elite walking through doesn't (7 in 20 at the most).
--   * one kind alone isn't a camp: it's one mob seen at many places, or an event's (Thorium Point's invaders).
--   * a mob seen in more than EA.ZONES zones, or EA.ABOVE levels above the quest, is an event's or somebody's pet
--     (the level 30 Infernals of Durotar), and somebody with a job (a flight master) isn't part of a camp.
--   * a step with several spots goes by its easiest one; alone, its spots among elites are left out.
-- Such a step follows "Hold hard and elite quests while solo", by the kill steps' own rule: held until you're
-- ns.quests.ELITE_SOLO_ABOVE levels above them. In a group, with that off, or picked by you, it stays on the route and
-- Flow says "Elites ahead" once on the way there. A step you died at to an elite is held at that level too.
--
-- Heights aren't known: a giver on the hill over a cave of elites reads as among them. A dungeon's own doorstep
-- (EA.DOOR) is left alone for that and because you go there with a group.
--
-- Cost: the quest data is read once a session anyway (Services.lua); that pass keeps which mobs each zone has. A
-- zone's spots are laid out a few milliseconds a frame, each step's spot is counted once and kept, and those among
-- elites are kept over a reload, so the route knows before its first plan.
-------------------------------------------------------------------------------

local _, ns = ...
local EA = {}
ns.eliteAreas = EA

EA.NEAR = 60        -- yards round a step's spot
EA.LEAST = 4        -- elite mobs there, at least
EA.KINDS = 2        -- of so many kinds
EA.SHARE = 0.5      -- and this share of all the hostile ones
EA.ZONES = 3        -- a mob seen in more zones than this isn't at home in any
EA.ABOVE = 8        -- levels above the quest: not one of its place's own
EA.DOOR = 250       -- yards round the entrance of a dungeon on your route
EA.AHEAD = 250      -- yards from the spot: "Elites ahead" is said
EA.AGAIN = 500      -- yards: this far away, the next visit is a new one
EA.SLICE_MS = 3     -- a frame's work while a zone is laid out
EA.AT_ONCE = 40     -- new spots counted in one route build; the rest on the frames after
EA.GRIDS = 5        -- zones kept laid out
EA.KEEP = 60        -- spots among elites kept over a reload
EA.STAY_SECS = 60   -- on your route this long, and you're at it: it stays
EA.STAY_YARDS = 100
EA.DIED_AMONG, EA.DIED_NEAR = 200, 100   -- yards from the step's spot: you died "there"
EA.DEATHS = 40      -- deaths kept
EA.MET = 150        -- mobs kept that the quest data doesn't have, or has with another rank

local dist = ns.api.Dist
local floor, max = math.floor, math.max

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- Is this rank an elite's? (1 elite, 2 rare elite, 3 boss; 0 normal, 4 rare.)
function EA.IsElite(rank)
    rank = tonumber(rank) or 0
    return rank >= 1 and rank <= 3
end
-- Does it attack you on sight? enemyOf: whom its faction is an enemy of (MobSides.lua); flag: who the data calls it
-- friendly to; side: yours. A neutral one doesn't.
function EA.Hostile(enemyOf, flag, side)
    if type(enemyOf) == "number" then
        return enemyOf % 2 == 1 or floor(enemyOf / (side == "Horde" and 4 or 2)) % 2 == 1
    end
    return not (type(flag) == "string" and flag:find(side == "Horde" and "H" or "A", 1, true))
end
-- A mob that can be part of a camp. npc: the quest data's; hostile: EA.Hostile's word.
function EA.Lives(npc, hostile)
    if not hostile or type(npc) ~= "table" or type(npc.spawns) ~= "table" then return false end
    local top = tonumber(npc.maxLevel) or 0
    if top <= 0 or top > 100 or (tonumber(npc.npcFlags) or 0) ~= 0 then return false end
    local n = 0
    for _, list in pairs(npc.spawns) do if type(list) == "table" and next(list) then n = n + 1 end end
    return n >= 1 and n <= EA.ZONES
end
function EA.Levels(k)
    if not (k.max and k.max > 0) then return "?" end
    return (k.min and k.min > 0 and k.min < k.max) and (k.min .. "-" .. k.max) or tostring(k.max)
end
-- "Saltscale Warrior (35-36), Saltscale Oracle (36-37) and 2 more"
function EA.Names(kinds, most)
    local out = {}
    for i = 1, math.min(most or 2, #kinds) do out[i] = string.format("%s (%s)", tostring(kinds[i].name), EA.Levels(kinds[i])) end
    return table.concat(out, ", ") .. (#kinds > #out and string.format(" and %d more", #kinds - #out) or "")
end

-- What lives round a spot -> is it among elites? kinds: { { name, min, max, elite, n } } (EA.Count); level: the quest's
-- (nil: not one). -> { among, elite, all, kinds = the elite ones, most first, top = the level they count as }
function EA.Judge(kinds, level)
    local v = { elite = 0, all = 0, kinds = {} }
    for _, k in ipairs(kinds or {}) do
        if not (level and level > 0 and k.max > level + EA.ABOVE) then
            v.all = v.all + k.n
            if k.elite then v.elite = v.elite + k.n; v.kinds[#v.kinds + 1] = k end
        end
    end
    table.sort(v.kinds, function(a, b) if a.n ~= b.n then return a.n > b.n end return tostring(a.name) < tostring(b.name) end)
    -- (Their level: the highest of a kind seen more than once. One named mob doesn't set it for the whole camp.)
    local single
    for _, k in ipairs(v.kinds) do
        if k.n > 1 then v.top = max(v.top or 0, k.max) end
        single = max(single or 0, k.max)
    end
    v.top = v.top or single
    v.among = v.elite >= EA.LEAST and #v.kinds >= EA.KINDS and v.elite >= v.all * EA.SHARE
    return v
end

-- A step by its spots. facts: { kinds or false (not counted yet) } a spot; level: the quest's.
-- -> { state = "clear" | "among" | "some" | "unknown", v = the easiest spot's verdict, bad = { [spot] = verdict }, nBad }
function EA.Step(facts, level)
    local s = { bad = {}, nBad = 0 }
    local unknown = false
    for i, kinds in ipairs(facts) do
        if not kinds then
            unknown = true
        else
            local v = EA.Judge(kinds, level)
            if v.among then s.bad[i] = v; s.nBad = s.nBad + 1 end
            local w = v.elite / max(1, v.all)
            if not s.v or w < s.w or (w == s.w and v.elite < s.v.elite) then s.v, s.w = v, w end
        end
    end
    if unknown then s.state = "unknown"
    elseif s.nBad == 0 then s.state = "clear"
    else s.state = s.nBad == #facts and "among" or "some" end
    return s
end

-- The level it comes back at, for a step among these (the kill steps' rule).
function EA.SoloAt(v) return (v.top or 0) + ns.quests.ELITE_SOLO_ABOVE end
-- Why a held step waits. v: the verdict (nil: only a death); d: the death there (nil: none); at: the level; cap: the highest there is.
function EA.HeldText(v, d, at, cap)
    local why
    if d then why = string.format("you died here to %s", EA.Killer(d))
    else why = string.format("among elites (%s, %s), hard alone", tostring(v.kinds[1].name), EA.Levels(v.kinds[1])) end
    if cap and at > cap then return why .. ": back on the route in a group", "in a group" end
    return string.format("%s: back on the route at level %d (or in a group)", why, at), "at level " .. at
end
function EA.Killer(d)
    return string.format("%s (%selite)", tostring(d.name), (tonumber(d.mob) or 0) > 0 and (d.mob .. ", ") or "")
end
-- "Elites ahead: Saltscale Warrior (35-36), Saltscale Oracle (36-37). Hard alone." n: how many you are; there: already among them.
function EA.Warning(v, n, there)
    return string.format("Elites %s: %s. %s", there and "here" or "ahead", EA.Names(v.kinds, 2), (n or 1) > 1 and "Hard with two." or "Hard alone.")
end
-- Say it now? i = { yards, said (this visit), fight, level, at (EA.SoloAt), n (in your group, you too), top }
function EA.WarnNow(i)
    if i.said or i.fight or not i.yards or i.yards > EA.AHEAD then return false end
    if i.level >= i.at then return false end
    return not ((i.n or 1) >= 3 or ((i.n or 1) == 2 and i.level >= i.top))
end
-- Which step you died at. steps: the route's, in order: { { key, yards, among } } -> its key, or nil. The first step
-- counts from further off: the fight drifts.
function EA.DiedAt(steps)
    local best
    for i, s in ipairs(steps) do
        if s.yards and s.yards <= ((i == 1 and s.among) and EA.DIED_AMONG or EA.DIED_NEAR) then
            if i == 1 then return s.key end
            if not best or s.yards < best.yards then best = s end
        end
    end
    return best and best.key
end

-- Has the step a mob of its own, or no spot to look round? Those aren't judged here.
function EA.Counts(g)
    if type(g.key) ~= "string" or g.blockedBy or g.along or g.anywhere then return false end
    if not (g.points and g.points[1]) then return false end
    if (g.droppers and g.droppers[1]) or (g.mobIds and g.mobIds[1]) then return false end
    return not (g.key:find("^dungeon:") or g.key:find("^cross:") or g.key:find("^tour:") or g.key:find("^ride:") or g.key:find("^flight"))
end

-------------------------------------------------------------------------------
-- What lives where: the quest data's mobs by zone, a zone's spots laid out, the count round one spot
-------------------------------------------------------------------------------

EA.byArea = {}      -- [the data's zone] = { npc ids that can be part of a camp }
EA.facts = {}       -- [spot] = kinds, counted this session
EA.grids = {}       -- [ui map] = { x = {}, y = {}, kind = {}, cells = { [cell] = { i, ... } }, cont, used }
local areasOf       -- [ui map] = { the data's zones }

local function side() return ns.api.Safe(UnitFactionGroup and UnitFactionGroup("player")) or "Horde" end
-- Each NPC of the quest data, from Services.lua's one pass over them.
function EA.Offer(id, npc)
    if not EA.Lives(npc, true) then return end   -- (cheap: most stop here)
    local e = ns.mobSides and ns.mobSides.EnemyOf(npc)
    if not EA.Lives(npc, EA.Hostile(e, npc.friendlyToFaction, side())) then return end
    for area, list in pairs(npc.spawns) do
        if type(list) == "table" and next(list) then
            local t = EA.byArea[area]
            if not t then t = {}; EA.byArea[area] = t end
            t[#t + 1] = id
        end
    end
end
function EA.AreasOf(map)
    if not areasOf then
        areasOf = {}
        for area in pairs(EA.byArea) do
            local m = ns.quests:UiMapForArea(area)
            if m then areasOf[m] = areasOf[m] or {}; table.insert(areasOf[m], area) end
        end
    end
    return areasOf[map]
end

local CELL = EA.NEAR
local function cellOf(x, y) return floor(x / CELL) * 100000 + floor(y / CELL) end
function EA.Grid(cont) return { cont = cont, x = {}, y = {}, kind = {}, cells = {} } end
function EA.Put(grid, kind, x, y)
    local n = #grid.x + 1
    grid.x[n], grid.y[n], grid.kind[n] = x, y, kind
    local c = cellOf(x, y)
    local t = grid.cells[c]
    if t then t[#t + 1] = n else grid.cells[c] = { n } end
end
-- The hostile mobs within EA.NEAR yards of a spot: { { name, min, max, elite, n } }.
function EA.Count(grid, x, y)
    local out, at = {}, {}
    local cx, cy = floor(x / CELL), floor(y / CELL)
    for i = cx - 1, cx + 1 do
        for j = cy - 1, cy + 1 do
            for _, n in ipairs(grid.cells[i * 100000 + j] or {}) do
                if dist(x, y, grid.x[n], grid.y[n]) <= EA.NEAR then
                    local k = grid.kind[n]
                    local o = at[k]
                    if not o then
                        o = { name = k.name, min = k.min, max = k.max, elite = k.elite, n = 0 }
                        at[k] = o; out[#out + 1] = o
                    end
                    o.n = o.n + 1
                end
            end
        end
    end
    return out
end

local function met() return ns.db.nav.eliteMet or {} end
local function kindOf(id, npc)
    local m = met()[id]
    return { name = npc.name, min = tonumber(npc.minLevel), max = tonumber(npc.maxLevel), elite = EA.IsElite(npc.rank) or (m and m.elite) or false }
end
-- Lays out one zone's spots; pause() between its mobs (N.Sliced). -> its grid, or false (the data has no such zone).
function EA.Lay(map, pause)
    local ids = {}
    for _, area in ipairs(EA.AreasOf(map) or {}) do for _, id in ipairs(EA.byArea[area]) do ids[#ids + 1] = { id, area } end end
    local grid
    local function put(kind, m, x, y)
        local cont, wx, wy = ns.nav:ToWorld(m, x, y)
        if not wx then return end
        grid = grid or EA.Grid(cont)
        if cont == grid.cont then EA.Put(grid, kind, wx, wy) end
    end
    for _, e in ipairs(ids) do
        local npc = ns.quests:QuestieGet("GetNPC", e[1])
        local kind = npc and kindOf(e[1], npc)
        for _, c in ipairs(kind and npc.spawns and npc.spawns[e[2]] or {}) do
            if c[1] and c[1] >= 0 and c[2] and c[2] >= 0 then put(kind, map, c[1] / 100, c[2] / 100) end
        end
        if pause then pause() end
    end
    for _, m in pairs(met()) do
        if m.new then
            local kind = { name = m.name, min = m.min, max = m.max, elite = m.elite or false }
            for _, s in ipairs(m.spots or {}) do if s.map == map then put(kind, s.map, s.x, s.y) end end
        end
    end
    return grid or false
end

-- (26.53.55: each spot's words are made once. Every gathering made them again for every spot of every step, two or three
-- times: a third of what putting the steps in order for the route cost.)
local words = {}   -- { [continent] = { [a number for the spot] = its key } }
local function spotKey(pt)
    local x, y = floor(pt.wx + 0.5), floor(pt.wy + 0.5)
    local of = words[pt.cont or ""]
    if not of then of = {}; words[pt.cont or ""] = of end
    local n = (x + 1048576) * 2097152 + y + 1048576
    local key = of[n]
    if not key then key = string.format("%s:%d:%d", tostring(pt.cont), x, y); of[n] = key end
    return key
end
EA.SpotKey = spotKey
-- The kinds round a spot: counted this session, else kept from before the reload, else nil.
local function known(pt)
    local key = spotKey(pt)
    local f = EA.facts[key]
    if f then return f end
    local kept = ns.db.nav.eliteSpots and ns.db.nav.eliteSpots[key]
    return kept and kept.kinds or nil
end
-- Counts one spot. A spot among elites is kept for the next session; one that isn't any more goes.
local function count(pt)
    local grid = EA.grids[pt.map]
    if grid == nil then return nil end
    local key = spotKey(pt)
    local kinds = (grid and grid.cont == pt.cont) and EA.Count(grid, pt.wx, pt.wy) or {}
    EA.facts[key] = kinds
    local kept = ns.db.nav.eliteSpots or {}
    ns.db.nav.eliteSpots = kept
    kept[key] = EA.Judge(kinds).among and { kinds = kinds, at = time() } or nil
    if grid then grid.used = GetTime() end
    return kinds
end
-- Pure: the oldest of a table of { at } go until `most` are left.
function EA.Trim(t, most)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    if #keys <= most then return 0 end
    table.sort(keys, function(a, b) return (t[a].at or 0) > (t[b].at or 0) end)
    for i = most + 1, #keys do t[keys[i]] = nil end
    return #keys - most
end

-------------------------------------------------------------------------------
-- The spots not counted yet, on the frames after a route build
-------------------------------------------------------------------------------

EA.waiting = {}   -- [ui map] = { [spot key] = pt }
local working = false
EA.cost = { ms = 0, frames = 0, worst = 0, zones = 0, spots = 0 }

function EA.Work(pause)
    local N, found = ns.nav, false
    while next(EA.waiting) do
        local here = N:PlayerPos()
        local map = (here and EA.waiting[here.map]) and here.map or next(EA.waiting)
        if EA.grids[map] == nil then
            EA.grids[map] = EA.Lay(map, pause)
            if EA.grids[map] then EA.grids[map].used = GetTime() end
            EA.cost.zones = EA.cost.zones + 1
        end
        local list = EA.waiting[map] or {}
        EA.waiting[map] = nil
        for _, pt in pairs(list) do
            found = EA.Judge(count(pt)).elite > 0 or found
            EA.cost.spots = EA.cost.spots + 1
            pause()
        end
    end
    local laid = {}
    for map, g in pairs(EA.grids) do if g then laid[map] = { at = g.used } end end
    EA.Trim(laid, EA.GRIDS)
    for map, g in pairs(EA.grids) do if g and not laid[map] then EA.grids[map] = nil end end
    EA.Trim(ns.db.nav.eliteSpots or {}, EA.KEEP)
    return found
end
function EA.Start()
    if working or not next(EA.waiting) then return end
    -- (Not before the quest data is there: Services.lua's pass would take it for missing, for good.)
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    if not (db and db.NPCPointers) then return end
    working = true
    local step = ns.nav.Sliced(EA.Work, EA.SLICE_MS)
    local clock = debugprofilestop or function() return 0 end
    local function go()
        if (ns.InFight and ns.InFight()) or ns.services:Scan() == "running" then ns.perf.After(2, go) return end
        local t0 = clock()
        local ok, done, found = pcall(step)
        local ms = clock() - t0
        EA.cost.ms, EA.cost.frames, EA.cost.worst = EA.cost.ms + ms, EA.cost.frames + 1, max(EA.cost.worst, ms)
        if ok and not done then ns.perf.Later(0, go) return end
        working = false
        if not ok then
            EA.waiting = {}
            ns:Log("nav", "elites round your steps: " .. tostring(done))
            ns.problems.Job("elites round your steps", done)
        elseif found then
            ns.nav.RequestCollect("what lives round your steps")   -- (only when some have elites near)
        end
        EA.Start()   -- (asked for meanwhile)
    end
    ns.perf.After(0, go)
end

-------------------------------------------------------------------------------
-- The route's steps (Nav.lua N:Collect)
-------------------------------------------------------------------------------

EA.judged = {}       -- the last build's: { { key, text, s, held, why } } for the diagnostics
local onRoute = {}   -- [step key] = when it first was on the route, not held, this session

-- The steps you picked yourself: put first, or a line of your custom route. Not a dungeon run's: you picked the run.
function EA.Picked(list)
    local out = {}
    for _, e in ipairs(ns.picks.List()) do
        if not e.dungeon then for key in pairs(ns.picks.StepsOf(e, list)) do out[key] = true end end
    end
    for key in pairs(ns.routeMode.Ask("keys", list) or {}) do out[key] = true end   -- (26.53.125: "Only this quest")
    local F = ns.focus
    if F and F.Active and F.Active() then
        local quests = {}
        for _, line in ipairs(ns.db.nav.focus or {}) do
            if line.quest then for _, id in ipairs(F.IdsOf(line) or {}) do quests[id] = true end end
            if line.key and not line.quest and not line.dungeon then out[line.key] = true end
        end
        if next(quests) then
            for _, g in ipairs(list) do
                local id = F.QuestOf(g.key)
                if id and quests[id] then out[g.key] = true end
            end
        end
    end
    return out
end

-- (Its tooltip says so before anything else about it: StepTip.lua.)
ns:Register("stepNote", "elites", { rank = 40, now = function(goal)
    local v = goal.amongElites
    return v and string.format("Among elites: %s. Hard alone at your level.", EA.Names(v.kinds, 2))
        or goal.elite and "Elite: hard to solo at this level." or nil
end })

-- Pure: one step with what's known of its place. -> the step to use (a copy when anything changes: a source may hand
-- back the same step next time), whether it's held. s: EA.Step's; d: your death there (or nil);
-- o = { level, hold (the setting), group, picked, stay (you're at it already), door (a dungeon's), cap }
function EA.Dress(g, s, d, o)
    local v = s.state == "among" and s.v or nil
    if v and o.level >= EA.SoloAt(v) then v = nil end
    local alone = o.hold and not o.group and not o.picked and not o.door
    local some = {}
    if s.state == "some" and alone then
        for i, b in pairs(s.bad) do if o.level < EA.SoloAt(b) then some[i] = b end end
    end
    if not (v or d or next(some)) then return g, false end
    local c, details = {}, {}
    for k, x in pairs(g) do c[k] = x end
    for i, l in ipairs(g.details or {}) do details[i] = l end
    c.details = details
    if next(some) then
        local pts, names = {}, nil
        for i, pt in ipairs(g.points) do
            if some[i] then names = names or EA.Names(some[i].kinds, 2) else pts[#pts + 1] = pt end
        end
        details[#details + 1] = string.format("%d of its %d spots %s among elites: %s. While you're alone, Flow leaves %s out.",
            #g.points - #pts, #g.points, #g.points - #pts == 1 and "is" or "are", names, #g.points - #pts == 1 and "it" or "them")
        c.points = pts
    end
    if v then
        c.amongElites = v
        c.text = tostring(g.text or g.title or g.key) .. " (elites)"
        c.weight = (g.weight or 1) * 1.6   -- (planned later, as a kill step's elites are)
        details[#details + 1] = string.format("Among elites: %s. Hard alone at your level.", EA.Names(v.kinds, 4))
    end
    if d then details[#details + 1] = string.format("You died here to %s, at level %s.", EA.Killer(d), tostring(d.me)) end
    -- (A death holds it at the level you died at; the place itself, until you're above its mobs.)
    local again = d and o.level <= (tonumber(d.me) or 0)
    if alone and (again or (v and not o.stay)) then
        local at = max(v and EA.SoloAt(v) or 0, again and d.me + 1 or 0)
        c.heldAt, c.heldWhy = at, "elites"
        c.canPick = true   -- (its menu's "Add to my custom route" isn't grey: Nav.lua N.CustomStepItem)
        c.blockedBy, c.blockedShort = EA.HeldText(v, again and d or nil, at, o.cap)
        details[#details + 1] = "Held off the route while you're alone (setting: Hold hard and elite quests while solo). Your call: put it first and it stays, and it counts if you do it."
        return c, true
    end
    return c, false
end

local function yardsTo(g, p)
    local best
    for _, pt in ipairs(p and g.points or {}) do
        if pt.wx and pt.cont == p.cont then
            local d = dist(p.wx, p.wy, pt.wx, pt.wy)
            if not best or d < best then best = d end
        end
    end
    return best
end

local function apply(list)
    local N, now, p = ns.nav, GetTime(), ns.nav:PlayerPos()
    local deaths = ns.db.nav.eliteDeaths or {}
    local level = UnitLevel("player")
    local doors = {}
    for _, g in ipairs(list) do
        if type(g.key) == "string" and g.key:find("^dungeon:") and g.points then doors[#doors + 1] = g.points[1] end
    end
    local o = { level = level, hold = ns.quests.HoldHard(), group = IsInGroup ~= nil and IsInGroup() or false,
                cap = GetMaxPlayerLevel and ns.api.Safe(GetMaxPlayerLevel()) or 60 }
    local picked = EA.Picked(list)
    local counted, judged, held, yours = 0, {}, {}, {}
    for i, g in ipairs(list) do
        local mine, d = EA.Counts(g), type(g.key) == "string" and deaths[g.key] or nil
        if mine or (d and not g.blockedBy) then
            local facts = {}
            for k, pt in ipairs(mine and g.points or {}) do
                local f
                if pt.wx and pt.map then
                    f = known(pt)
                    if not (f and EA.facts[spotKey(pt)]) then
                        if EA.grids[pt.map] ~= nil and counted < EA.AT_ONCE then
                            counted = counted + 1
                            f = count(pt)
                        else
                            EA.waiting[pt.map] = EA.waiting[pt.map] or {}
                            EA.waiting[pt.map][spotKey(pt)] = pt
                        end
                    end
                else
                    f = {}   -- (no such place on the map: nothing to count)
                end
                facts[k] = f or false
            end
            local s = EA.Step(facts, tonumber(g.level))
            if #facts == 0 then s.state = "clear" end
            local pt = g.points and g.points[1]
            o.picked, o.door, o.stay = picked[g.key] or false, false, false
            for _, e in ipairs(doors) do
                if pt and pt.wx and e.wx and e.cont == pt.cont and dist(e.wx, e.wy, pt.wx, pt.wy) <= EA.DOOR then o.door = true end
            end
            -- (A step you're at already, and that was on your route till now, isn't pulled from under you: a group
            -- that broke up, a mob Flow has just met.)
            local cur = N.current and N.current.goal
            if cur and cur.key == g.key and onRoute[g.key] and now - onRoute[g.key] >= EA.STAY_SECS then
                local y = yardsTo(g, p)
                o.stay = y ~= nil and y <= EA.STAY_YARDS
            end
            local was = g
            local isHeld
            g, isHeld = EA.Dress(g, s, d, o)
            if g ~= was then list[i] = g end
            if isHeld then
                onRoute[g.key] = nil
                local quest = g.key:match("^(%d+:)")
                if quest then held[quest] = true end
            else
                onRoute[g.key] = onRoute[g.key] or now
                local quest = (o.picked or o.stay) and g.key:match("^(%d+:)")
                if quest then yours[quest] = true end
            end
            judged[#judged + 1] = { key = g.key, text = was.text, s = s, held = isHeld and g.heldAt or nil, danger = g.amongElites ~= nil,
                picked = o.picked, door = o.door, stay = o.stay, died = d }
        end
    end
    -- (A quest with a held objective waits whole, as for a kill step: Goals.lua. Not when you picked one of its steps.)
    for quest in pairs(held) do if not yours[quest] then ns.quests.HoldTogether(list, 1, quest) end end
    EA.judged = judged
    if next(EA.waiting) then EA.Start() end
    return list
end
local timed
function EA.Apply(list)
    timed = timed or ns.perf.Wrap("route: elites round your steps", apply)
    return timed(list)
end

-------------------------------------------------------------------------------
-- "Elites ahead", once a visit
-------------------------------------------------------------------------------

local said   -- { key }: the step it was said for, this visit
function EA.Say(line)
    ns:Print("|cffff9933" .. line .. "|r")
    if UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, line, 1, 0.6, 0.2) end
end
function EA.Look()
    local N = ns.nav
    local first = N and N.current and N.current.goal
    local v = first and first.amongElites
    if not (v or said) then return false end
    local p = N:PlayerPos()
    if not p then return false end
    if said and (not first or first.key ~= said.key or (yardsTo(first, p) or math.huge) > EA.AGAIN) then
        -- (Another step first for a moment isn't a new visit.)
        if not said.pt or said.pt.cont ~= p.cont or dist(p.wx, p.wy, said.pt.wx, said.pt.wy) > EA.AGAIN then said = nil end
    end
    if not v then return false end
    local y = yardsTo(first, p)
    local n = GetNumGroupMembers and max(1, tonumber(ns.api.Safe(GetNumGroupMembers())) or 1) or 1
    if not EA.WarnNow({ yards = y, said = said ~= nil and said.key == first.key, fight = ns.InFight and ns.InFight() or false,
        level = UnitLevel("player"), at = EA.SoloAt(v), top = v.top, n = n }) then return false end
    said = { key = first.key, pt = { cont = p.cont, wx = p.wx, wy = p.wy } }
    EA.Say(EA.Warning(v, n, y <= EA.NEAR))
    ns:Log("nav", string.format("elites ahead: said for %s, %d yd before it", tostring(first.key), y))
    return true
end
function EA._Forget() said = nil end   -- (tests)
ns.perf.Every(1, "elites ahead (1/s)", EA.Look, { outside = true })

-------------------------------------------------------------------------------
-- What you met there yourself, and where you died
-------------------------------------------------------------------------------

-- You died (Engine.lua). enemy: { name, level, class }: what you were fighting.
function EA.Died(enemy, level)
    local class = enemy and enemy.class
    if not (class == "elite" or class == "rareelite" or class == "worldboss") then return nil end
    if select(2, ns.inside.Where()) ~= "none" then return nil end
    local N = ns.nav
    local p = N:PlayerPos()
    local steps = {}
    for i, s in ipairs(N.plan or {}) do
        if i > 10 then break end
        steps[i] = { key = s.goal.key, yards = yardsTo(s.goal, p), among = s.goal.amongElites ~= nil }
    end
    local key = EA.DiedAt(steps)
    if not key then return nil end
    ns.db.nav.eliteDeaths = ns.db.nav.eliteDeaths or {}
    ns.db.nav.eliteDeaths[key] = { name = enemy.name or "an elite", mob = enemy.level, me = level, at = time() }
    EA.Trim(ns.db.nav.eliteDeaths, EA.DEATHS)
    ns:Log("nav", string.format("died to an elite at a step: %s to %s, level %s", key, tostring(enemy.name), tostring(level)))
    N.RequestCollect("you died to an elite at a step")
    return key
end

-- Pure: keeps a mob met. store: [npc id] = { name, min, max, elite, new, spots, at }; m = { id, name, level, elite, new
-- (the quest data doesn't have it), map, x, y }; near(a, b) -> is that the same place? -> true when it says something new
function EA.Keep(store, m, near, now)
    local e = store[m.id]
    local fresh = not e
    if not e then e = { name = m.name, min = m.level, max = m.level, new = m.new or nil, spots = {} }; store[m.id] = e end
    if m.elite and not e.elite then e.elite = true; fresh = true end
    if m.level < e.min then e.min = m.level end
    if m.level > e.max then e.max = m.level end
    e.at = now
    if m.new and #e.spots < 12 then
        for _, s in ipairs(e.spots) do if near(s, m) then return fresh end end
        e.spots[#e.spots + 1] = { map = m.map, x = m.x, y = m.y }
        fresh = true
    end
    return fresh
end
local looked = {}   -- [npc id] = "same" (as the quest data has it), "new" or "elite"
local function see(unit)
    local id = ns.whoGives and ns.whoGives.NpcIdOf and ns.whoGives.NpcIdOf(unit)
    if not id or looked[id] == "same" then return end
    if ns.api.Safe(UnitIsPlayer(unit)) or ns.api.Safe(UnitPlayerControlled(unit)) or select(2, ns.inside.Where()) ~= "none" then return end
    local reaction, level = ns.api.Safe(UnitReaction(unit, "player")), ns.api.Safe(UnitLevel(unit))
    if not (type(reaction) == "number" and reaction <= 3 and type(level) == "number" and level > 0) then return end
    local class = ns.api.Safe(UnitClassification(unit))
    local elite = class == "elite" or class == "rareelite" or class == "worldboss"
    if not looked[id] then
        local npc = ns.quests:QuestieGet("GetNPC", id)
        if not npc and not (ns.quests.QuestieDB and ns.quests.QuestieDB()) then return end
        local new = not (npc and npc.spawns and next(npc.spawns))
        looked[id] = new and "new" or (elite and not EA.IsElite(npc.rank)) and "elite" or "same"
        if looked[id] == "same" then return end
    end
    local p = ns.nav:PlayerPos()
    if not p then return end
    ns.db.nav.eliteMet = met()
    local fresh = EA.Keep(ns.db.nav.eliteMet, { id = id, name = ns.api.Safe(UnitName(unit)) or "?", level = level, elite = elite,
        new = looked[id] == "new", map = p.map, x = p.x, y = p.y }, function(a, b)
            if a.map ~= b.map then return false end
            local _, ax, ay = ns.nav:ToWorld(a.map, a.x, a.y)
            return ax ~= nil and dist(ax, ay, p.wx, p.wy) < 30
        end, time())
    if fresh then
        EA.Trim(ns.db.nav.eliteMet, EA.MET)
        EA.grids[p.map] = nil   -- (laid out again, and its spots counted again, at the next route build)
        for key in pairs(EA.facts) do
            local cont, x, y = key:match("^(.-):(%-?%d+):(%-?%d+)$")
            if cont == tostring(p.cont) and dist(tonumber(x), tonumber(y), p.wx, p.wy) <= 2 * EA.NEAR then EA.facts[key] = nil end
        end
    end
end
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(see, unit) end)
ns:On("PLAYER_TARGET_CHANGED", function() pcall(see, "target") end)

ns:PerCharacter("nav.eliteDeaths")

-------------------------------------------------------------------------------
-- The diagnostics' "elite areas"
-------------------------------------------------------------------------------

function EA.Line(j)
    local v, s = j.s.v, j.s
    local what = {}
    for k, e in ipairs(v and v.kinds or {}) do if k <= 5 then what[k] = string.format("%s %s x%d", tostring(e.name), EA.Levels(e), e.n) end end
    local verdict = s.state == "unknown" and "not counted yet" or s.state == "clear" and "clear"
        or s.state == "some" and string.format("%d of its spots among elites", s.nBad) or "AMONG ELITES"
    if j.held then verdict = verdict .. ", held until level " .. j.held
    elseif j.danger then verdict = verdict .. ", on the route" .. (j.picked and " (you picked it)" or j.door and " (a dungeon's doorstep)" or j.stay and " (you're at it)" or "")
    elseif s.state == "among" then verdict = verdict .. ", but you're far enough above them" end
    if j.died then verdict = verdict .. string.format("; you died here to %s at level %s", EA.Killer(j.died), tostring(j.died.me)) end
    return string.format("  %s [%s]: %d of %d hostile round it elite%s: %s", tostring(j.text), j.key, v and v.elite or 0, v and v.all or 0,
        #what > 0 and (" (" .. table.concat(what, ", ") .. ")") or "", verdict)
end
function EA.Lines()
    local c = EA.cost
    local n, clear, w = 0, 0, 0
    for _ in pairs(EA.byArea) do n = n + 1 end
    for _, l in pairs(EA.waiting) do for _ in pairs(l) do w = w + 1 end end
    local out = { string.format("elites within %d yd of a step that has no mob of its own: %d or more, of %d kinds, at least %d%% of the hostile ones there",
        EA.NEAR, EA.LEAST, EA.KINDS, EA.SHARE * 100),
        string.format("  the quest data's mobs in %d zone(s); %d zone(s) laid out and %d spot(s) counted in %d frame(s), %.1f ms in all, the longest %.1f ms; %d spot(s) waiting",
            n, c.zones, c.spots, c.frames, c.ms, c.worst, w) }
    local st = ns.perf.stats and ns.perf.stats["route: elites round your steps"]
    if st and st.calls > 0 then out[#out + 1] = string.format("  in the route's build: %d time(s), %.2f ms each, %.1f ms at most", st.calls, st.total / st.calls, ns.perf.Longest(st)) end
    for _, j in ipairs(EA.judged) do
        if j.s.state == "clear" and not j.died and not (j.s.v and j.s.v.elite > 0) then clear = clear + 1
        elseif #out < 45 then out[#out + 1] = EA.Line(j) end
    end
    out[#out + 1] = string.format("  no elite near: %d other step(s)", clear)
    for id, m in pairs(met()) do
        if #out < 55 then out[#out + 1] = string.format("  met: %s (%s) %s%s, %d place(s)", tostring(m.name), tostring(id), EA.Levels(m),
            m.elite and " elite" or "", #(m.spots or {})) end
    end
    return out
end
