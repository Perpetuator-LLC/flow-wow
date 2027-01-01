-------------------------------------------------------------------------------
-- Flow - Nav/FocusMode.lua
-- Focus (26.52.85): one tick, and Flow picks what's worth doing at your level and says why.
--
-- "It doesn't feel like we're really following a nice clean path through the game that will keep my bags clean, keep my
-- quests clean, keep us focused and lean." "I want Flow to just tell me what is the optimal thing for me to go do."
--
-- A route mode (RouteMode.lua): your zones, dungeon runs, custom route and ticks are never written, and count again the
-- moment it ends. The arithmetic is in FocusPick.lua, what a quest is for in Quests/Purpose.lua, the design in
-- docs/proposals/FOCUS-MODE.md. Off until you tick it (the Flow menu, Order).
--
--   1. Flow works one zone, or two when the first has little: the most XP a minute, the way there included. It stays
--      until nothing you can do is left there. A level gained or a better zone doesn't move you.
--   2. While there's something to do in the area you're in, the route doesn't leave it (FK.Split, FK.BREAKS).
--   3. A quest far below you is skipped unless it's for your class, a run you ticked, a bonus, a profession or a quest
--      at your level. Everything else in your log is parked, with the reason, or safe to drop.
--   4. Hand-ins and errands elsewhere are done when they're on the way (the planner's optional steps).
--
-- One thing leads at a time, the last you asked for: ticking Focus stops professions mode, pauses Flow Plan and puts the
-- custom route aside; starting any of those puts Focus aside, and it goes on when they end.
--
-- (Focus.lua is the custom route, ns.focus: an older name. This is ns.focusMode.)
--
-- ns.db.focusMode = { on, n (goes up with each choice of yours), zones = { { zone, name, why, at, now } }, pin = zone,
--   skip = { [zone] = name } (you said no), stuck = { [zone] = { level, done } } (nothing could be done there at that level),
--   area = zone (the one you're finishing), custom (your custom route leads), pick (its first step, put away meanwhile), log = { line }, weighed = { line } }
-------------------------------------------------------------------------------

local _, ns = ...
local FK, QP = ns.focusPick, ns.questPurpose
local FM = {}
ns.focusMode = FM

FM.NAME = "Focus"
FM.ROW = "Focus: Flow picks what's worth doing"
FM.LOOKS, FM.DONE_SECS, FM.STUCK_SECS = 3, 10, 60   -- gatherings and seconds with nothing left before a zone is done
FM.LOGIN_SECS = 25    -- never in the first seconds: the quest log and the quest data come in bit by bit
FM.SETTLE, FM.OUT = 30, 300   -- seconds in another zone before it's the area you're in (FK.Area)
FM.HAND_YARDS = 1300  -- how far out of the way a finished quest's hand-in may be (half of what Flow Plan calls a trip's worth, PS.FAR)
FM.ERRAND_YARDS = 800 -- and an errand that isn't urgent
FM.TOGETHER = 300     -- hand-ins this close are one stop
FM.AGAIN = 300        -- seconds before it looks again when no zone had anything
FM.LOG = 14
FM.gen = 0            -- gatherings it has cut
FM.how, FM.aside, FM.left = {}, {}, {}

ns:OnLoad(function(saved) saved.focusMode = saved.focusMode or {} end)
ns:PerCharacter("focusMode")

local function S()
    local s = ns.db and ns.db.focusMode
    return type(s) == "table" and s or {}
end
FM.State = S
function FM.Level() return UnitLevel("player") or 0 end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-------------------------------------------------------------------------------
-- Is it on, and does it lead?
-------------------------------------------------------------------------------
-- Your custom route leads: you added to it after ticking Focus, and it's still the route's order.
local function customLeads(s)
    return s.custom == true and ns.db.nav.sorter == "custom" and #(ns.db.nav.focus or {}) > 0
end
function FM.On()
    local s = S()
    if s.on ~= true or FM.noData or not (s.zones and s.zones[1]) or customLeads(s) then return false end
    if ns.tests and ns.tests.running and not FM.testing then return false end
    return not (ns.profFocus and ns.profFocus.On())
end
-- Does the route follow it now?
function FM.Leads() return select(2, ns.routeMode.On()) == "focus" end
-- What it waits for, in words, or nil.
function FM.Waits()
    local s = S()
    if s.on ~= true then return nil end
    if FM.noData then return "Focus needs Questie's quest data: your route is as it was" end
    if ns.profFocus and ns.profFocus.On() then return "Focus waits for professions mode" end
    if customLeads(s) then return "Focus waits for your custom route" end
    local _, key = ns.routeMode.On()
    if key and key ~= "focus" then return "Focus waits for " .. tostring(ns.routeMode.On().word) end
    if not (s.zones and s.zones[1]) then return FM.nothing and "Focus: no zone has quests for you now" or "Focus: choosing your zone..." end
    return nil
end

local zoneSet
function FM.Zones()
    if not zoneSet then
        zoneSet = {}
        for _, z in ipairs(S().zones or {}) do zoneSet[z.zone] = true end
    end
    return zoneSet
end
function FM.Names(max)
    local names = {}
    for i, z in ipairs(S().zones or {}) do if i <= (max or 2) then names[i] = tostring(z.name) end end
    return table.concat(names, " and ")
end

local function note(words)
    local s = S()
    s.log = s.log or {}
    s.log[#s.log + 1] = string.format("%s level %s: %s", date and date("%m-%d %H:%M") or "?", tostring(FM.Level()), words)
    while #s.log > FM.LOG do table.remove(s.log, 1) end
    ns:Log("focus", words)
end

-- The route changed hands, or its zones did: everything that kept an answer looks again.
function FM.Changed(why)
    zoneSet = nil
    FM.none, FM.split = {}, nil
    local N = ns.nav
    N.ByHand()
    pcall(ns.quests.ZonesPicked, ns.quests)
    if ns.dungeons then ns.dungeons.dirty = true end
    N.RequestCollect("Focus: " .. why)
    -- (A crossing is made from the steps the last gathering left: the new zone's are only known then.)
    C_Timer.After(3, function() N.RequestCollect("Focus: the way there") end)
    if ns.theme then ns.theme:UpdateRoute() end
    ns.routeMode.Update()
end
local function yours(s) s.n = (s.n or 0) + 1 end   -- (a choice of yours: LoginPromise.lua, RouteWatch.lua)

-------------------------------------------------------------------------------
-- Which steps are on the route
-------------------------------------------------------------------------------
local questOf = ns.focus.QuestOf

-- Where a step is, for FK.Judge: one of the zones being worked when any of its places is, else the area, else its first.
local function placeOf(g, c)
    local N, first, cont, area = ns.nav, nil, nil, nil
    for _, pt in ipairs(g.points or {}) do
        local zone = pt.map and N.ZoneOf(pt.map)
        if zone then
            if c.zones[zone] then return zone, pt.cont end
            if zone == c.area then area = area or pt end
            if not first then first, cont = zone, pt.cont end
        end
    end
    if area then return c.area, area.cont end
    return first, cont
end

-- (Kept through a logout: without it the zone you log in to while crossing it would be the area at once.)
function FM.AreaZone() return FM.area and FM.area.zone or S().area end
local function context()
    local N, me = ns.nav, ns.nav:PlayerPos()
    return { zones = FM.Zones(), area = FM.AreaZone(), level = FM.Level(),
        myCont = me and me.cont, me = me, pick = N.selection and N.selection.first or nil }
end

-- One quest step's place on the route: FK.Judge's answer, and the facts it had.
local function judge(g, id, c)
    local N, D = ns.nav, ns.dungeons
    local zone, cont = placeOf(g, c)
    if c.myCont ~= nil then
        local away = N.AwayCont(g, c.myCont)   -- (nil: some of it is on this side)
        cont = away or c.myCont
    end
    local pickup, level = tostring(g.key):find("^pickup:") ~= nil, tonumber(g.level)
    -- (What it's for is only asked when that decides: a zone has a hundred quests to pick up.)
    local plain = (pickup and c.zones[zone] and not FK.Low(level, c.level, true))
    local s = { pickup = pickup, finished = g.finished and true or false, level = level, mine = c.level,
        zone = zone, city = N.IsCity(zone), cont = cont, myCont = c.myCont, purpose = not plain and QP.For(id) or nil,
        unpicked = not g.finished and D:Unpicked(id) and true or nil,
        battleground = ns.quests.GoalIsBattleground(g) and true or nil }
    if not s.purpose and (g.classQuest or g.questKind == "class") then s.purpose = { code = "class", ahead = 0 } end
    if not s.purpose and g.boon then s.purpose = { code = "boon", what = "XP bonus", ahead = 0 } end
    local how, why = FK.Judge(s, c)
    return how, why, s
end

-- A step as the planner takes it "when it's on the way": a copy, so what its source keeps isn't changed.
local function asRider(g, yards)
    local c = {}
    for k, v in pairs(g) do c[k] = v end
    c.optional, c.detour = true, yards
    return c
end
-- An errand that may wait for a stop the route makes anyway? (Not an urgent one, one your level opened, or a leg of a trip.)
function FM.IsErrand(g)
    local key = tostring(g.key)
    if g.optional or g.urgentYards or g.milestone or g.anywhere or g.along or g.toCont ~= nil or g.before or g.forStep or g.helps then return false end
    return not (key:find("^party:") or key:find("^dungeon:") or key:find("^flightpath:") or key:find("^fly:") or key:find("^ride:") or key:find("^hearth:"))
end

-- Finished quests handed in within FM.TOGETHER of each other are one stop: worth the way together, and kept or left
-- together (the planner's goal.helps). riders: { step }, changed in place
function FM.Join(riders, near)
    table.sort(riders, function(a, b) return a.key < b.key end)
    local leaders = {}
    for _, g in ipairs(riders) do
        local with
        for _, l in ipairs(leaders) do if near(l, g) then with = l break end end
        if with then
            with.detour = with.detour + g.detour
            g.helps, g.together = with.key, true
        else leaders[#leaders + 1] = g end
    end
end

-- Pure: errands that need each other (the materials, the crafting, the hand-in of what's made) stay or go together: the
-- planner weighs each optional step by itself, and would drop the shopping and keep the crafting. One of each such
-- group is weighed, a last one of it, and the others go with it (goal.helps). errands: { step }, changed in place
function FM.Bind(errands)
    local byKey, group, wanted = {}, {}, {}
    for _, g in ipairs(errands) do byKey[g.key], group[g.key] = g, g.key end
    local function root(k) while group[k] ~= k do k = group[k] end return k end
    for _, g in ipairs(errands) do
        for _, dep in ipairs(g.deps or {}) do
            if byKey[dep] then wanted[dep] = true; group[root(dep)] = root(g.key) end
        end
    end
    local leader = {}
    for _, g in ipairs(errands) do
        local r = root(g.key)
        if not wanted[g.key] and not leader[r] then leader[r] = g end
    end
    for _, g in ipairs(errands) do
        local l = leader[root(g.key)]
        if l and l ~= g then g.helps = l.key end
    end
end

-- Pure: drops from `kept` every step that waits for one the cut took out, and what waits for those: a hand-in of work
-- elsewhere looked ready once its work was off the route. (A run's entrance and your pick stay.)
function FM.DropWaiting(kept, list, pick)
    local cut, again = {}, true
    for _, g in ipairs(list) do cut[g.key] = true end
    for _, g in ipairs(kept) do cut[g.key] = nil end
    while again do
        again = false
        local out = {}
        for _, g in ipairs(kept) do
            local waits = false
            if g.key ~= pick and not g.finished and not g.key:find("^dungeon:") then
                for _, dep in ipairs(g.deps or {}) do
                    if cut[dep] and not (g.softDeps and g.softDeps[dep]) then waits = true break end
                end
            end
            if waits then cut[g.key] = true; again = true else out[#out + 1] = g end
        end
        kept = out
    end
    return kept
end

-- N:Collect's cut.
function FM.Filter(list)
    local N, c = ns.nav, context()
    local how, aside, quests, all, kept = {}, {}, {}, {}, {}
    local hidden = ns.db.nav.hidden or {}
    FM.all = list
    for _, g in ipairs(list) do all[g.key] = g end
    -- Quests first: what's done of a quest decides for its hand-in too.
    local waiting = {}
    for _, g in ipairs(list) do
        local key = g.key
        local id = questOf(key)
        if key == c.pick then how[key] = "pick"
        elseif g.helping or key:find("^party:") or g.provider == "dungeon" then how[key] = "other"
        elseif id then
            if not g.finished and key:find(":done$") then waiting[#waiting + 1] = g
            else
                local h, why, s = judge(g, id, c)
                how[key] = h
                quests[id] = quests[id] or { open = false }
                quests[id].any = true
                if h then quests[id].open = true
                elseif not aside[id] then aside[id] = { why = why, zone = s.zone, cont = s.cont, level = s.level, purpose = s.purpose, finished = s.finished } end
            end
        end
    end
    for _, g in ipairs(waiting) do
        local id = questOf(g.key)
        local q = quests[id]
        local h, why, s = judge(g, id, c)
        if q and q.any then
            -- (Its hand-in elsewhere is made on the way, as it will be once it's done.)
            how[g.key] = q.open and ((h == "zone" or h == "area" or h == "need") and h or "way") or nil
        else
            how[g.key] = h
            if not h then aside[id] = { why = why, zone = s.zone, cont = s.cont, level = s.level, purpose = s.purpose } end
        end
    end
    -- A step you picked brings what comes before it, parked or not.
    local function bring(g)
        for _, dep in ipairs(g and g.deps or {}) do
            if all[dep] and not how[dep] then how[dep] = "other"; bring(all[dep]) end
        end
    end
    bring(c.pick and all[c.pick])
    -- What a step kept needs stays as it is; other errands join a stop the route makes anyway.
    local needed, conts, again = {}, {}, true
    while again do
        again = false
        for _, g in ipairs(list) do
            if how[g.key] or needed[g.key] then
                for _, dep in ipairs(g.deps or {}) do if all[dep] and not needed[dep] then needed[dep] = true; again = true end end
            end
        end
    end
    for _, g in ipairs(list) do
        if not how[g.key] and not questOf(g.key) then how[g.key] = (FM.IsErrand(g) and not needed[g.key]) and "errand" or "other" end
    end
    -- A crossing only for what's on the route over there; a leg of a trip only with the step it's for.
    for _, g in ipairs(list) do
        local h = how[g.key]
        if h and h ~= "way" and h ~= "errand" and not g.optional and g.toCont == nil and c.myCont ~= nil then
            local cont = N.AwayCont(g, c.myCont)
            if cont ~= nil then conts[cont] = true end
        end
    end
    for _, g in ipairs(list) do
        local to = g.before or g.forStep
        if g.key ~= c.pick and ((g.toCont ~= nil and not conts[g.toCont]) or (to and all[to] and not how[to])) then how[g.key] = nil end
    end
    local riders, errands = {}, {}
    for _, g in ipairs(list) do
        local h = how[g.key]
        if h == "way" then
            g = asRider(g, FM.HAND_YARDS)
            if not hidden[g.key] and g.finished and not g.blockedBy then riders[#riders + 1] = g end
        elseif h == "errand" then
            g = asRider(g, FM.ERRAND_YARDS)
            errands[#errands + 1] = g
        end
        if h then kept[#kept + 1] = g end
    end
    FM.Bind(errands)
    FM.Join(riders, function(a, b)
        local p, q = a.points and a.points[1], b.points and b.points[1]
        return p and q and p.wx and q.wx and p.cont == q.cont and (p.wx - q.wx) ^ 2 + (p.wy - q.wy) ^ 2 <= FM.TOGETHER ^ 2 or false
    end)
    kept = FM.DropWaiting(kept, list, c.pick)
    -- What's left to do in each zone, for "is it done?" and the title.
    local left, counted, on = {}, {}, {}
    for _, g in ipairs(kept) do on[g.key] = g end
    for _, g in ipairs(kept) do
        local id = questOf(g.key)
        if id and not g.optional and not g.blockedBy and not hidden[g.key] and how[g.key] ~= "way" then
            local zone = placeOf(g, c)
            local elsewhere = false
            for _, dep in ipairs(g.deps or {}) do
                if on[dep] and placeOf(on[dep], c) ~= zone then elsewhere = true end
            end
            if zone and not elsewhere and not counted[zone .. ":" .. id] then
                counted[zone .. ":" .. id] = true
                left[zone] = (left[zone] or 0) + 1
            end
        end
    end
    for id in pairs(aside) do if quests[id] and quests[id].open then aside[id] = nil end end
    FM.how, FM.aside, FM.left = how, aside, left
    FM.kept, FM.of, FM.gen = #kept, #list, FM.gen + 1
    return kept
end

-- Does this step stay whatever zones count? (Nav.lua N:Collect: a quest to pick up outside them is dropped.)
function FM.Keeps(g) return FM.how[g.key] == "need" end

-- N:Options' cut: what's here comes before everything elsewhere (FK.Split). near: yards that count as right beside you.
function FM.Area(goals, me, near)
    local N, area = ns.nav, FM.AreaZone()
    local here, away, n = FK.Split(goals, area, N.ZoneOf, questOf, function(g)
        for _, pt in ipairs(g.points or {}) do
            if me and pt.wx and pt.cont == me.cont and (pt.wx - me.wx) ^ 2 + (pt.wy - me.wy) ^ 2 < near * near then return true end
        end
        return false
    end)
    FM.split = here and { zone = area, n = n } or nil
    if here and not next(away) then here, away = nil, nil end
    local r = { here = here, away = away, words = "after this area" }
    if here and not FM.Zones()[area] then r.note = "Finishing " .. tostring(N.ZoneNameOf(area)) .. " first" end
    return r
end
-- Is a step part of the area being finished? A crossing never leaves one of those behind (WholeWay.lua).
function FM.Stays(g)
    local area = FM.AreaZone()
    if not (area and questOf(g.key)) or g.optional then return false end
    for _, pt in ipairs(g.points or {}) do if pt.map and ns.nav.ZoneOf(pt.map) == area then return true end end
    return false
end

-------------------------------------------------------------------------------
-- Choosing the zones
-------------------------------------------------------------------------------
-- Are quests to pick up on your route at all? (Your own tick: Route includes, New quests.)
function FM.TakesNew() return ns.nav:Includes("newQuests") and true or false end
-- What there is in each zone, for FK.Weigh. pause: a slice's (N.Sliced)
function FM.Tally(pause)
    local N, Q, X, W, D = ns.nav, ns.quests, ns.xpValue, ns.whereNext, ns.dungeons
    local level = FM.Level()
    local out, list, new = {}, {}, FM.TakesNew()
    local function at(zone)
        if not zone or N.IsCity(zone) then return nil end
        local z = out[zone]
        if not z then
            z = { zone = zone, name = tostring(N.ZoneNameOf(zone)), take = 0, takeXP = 0, after = 0, afterXP = 0, log = 0, logXP = 0,
                hand = 0, handXP = 0, need = 0, quests = 0 }
            z.spot = ns.flowPlan.SpotOf({ map = zone, x = 0.5, y = 0.5 })
            z.cont = z.spot and z.spot.cont
            out[zone], list[#list + 1] = z, z
        end
        return z
    end
    for ui, w in pairs(W.byUi or {}) do
        local z = at(ui)
        if z then
            z.quests, z.places, z.biggest, z.spacing, z.elites = w.quests, w.places, w.biggest, w.spacing, w.elites
            for _, q in ipairs(new and w.list or {}) do
                if q.kind == "take" then
                    z.take, z.takeXP = z.take + 1, z.takeXP + (q.xp or 0)
                    local p = QP.For(q.id)
                    if p and p.code ~= "xp" then z.need = z.need + 1 end
                elseif q.kind == "after" then z.after, z.afterXP = z.after + 1, z.afterXP + (q.xp or 0) end
                pause()
            end
        end
    end
    -- Your quest log: each quest where it's done, or where it's handed in once it's finished.
    local seen, work = {}, {}
    for _, g in ipairs(N.allSteps or {}) do
        local id = questOf(g.key)
        if id and Q:InLog(id) and not g.key:find("^pickup:") and not g.key:find(":done$") then work[id] = true end
    end
    for _, g in ipairs(N.allSteps or {}) do
        local id = questOf(g.key)
        local hand = g.finished and true or false
        if id and Q:InLog(id) and not seen[id] and not g.key:find("^pickup:") and not g.blockedBy and not g.optional
            and (hand or (not (g.key:find(":done$") and work[id]) and not (D.Of(id)) and not ns.quests.GoalIsBattleground(g))) then
            local z = at(N.GoalZone(g))
            local p = z and QP.For(id)
            if z and (hand or p or not FK.Low(tonumber(g.level), level, false)) then
                seen[id] = true
                local xp = X.Worth(id, tonumber(g.level), level, true) or 0
                if hand then z.hand, z.handXP = z.hand + 1, z.handXP + xp
                else
                    z.log, z.logXP = z.log + 1, z.logXP + xp
                    if p and p.code ~= "xp" then z.need = z.need + 1 end
                end
            end
            pause()
        end
    end
    local me = ns.flowPlan.Me()
    local cost = me and ns.flowPlan.KeptCost()
    for _, z in ipairs(list) do
        z.yards = me and z.spot and cost(me, z.spot) or nil
        if me and me.map and N.ZoneOf(me.map) == z.zone then z.yards = 0 end
        pause()
    end
    return list, X.Estimate(level)
end

function FM.Skips()
    local s, out = S(), {}
    for zone, name in pairs(s.skip or {}) do out[zone] = name end
    for zone, e in pairs(s.stuck or {}) do
        -- (One that was done comes back as soon as there's a quest to take there.)
        local w = ns.whereNext.byUi[zone]
        if e.level == FM.Level() and not (e.done and w and ns.whereNext.Take(w) > 0) then out[zone] = out[zone] or "stuck" end
    end
    return out
end

-- The zones picked now. list, full: FM.Tally's; why: what set it off, in words; left: the zone just done, or nil
function FM.Take(list, full, why, left)
    local s = S()
    local out, ranked = FK.Pick(list, { full = full, skip = FM.Skips(), pin = s.pin })
    s.zones, s.weighed = {}, {}
    for i, z in ipairs(out) do s.zones[i] = { zone = z.zone, name = z.name, why = FK.Why(z), at = time(), now = z.of.now } end
    for i, z in ipairs(ranked) do if i <= 8 then s.weighed[i] = FK.Line(z) end end
    FM.ranked = ranked
    FM.nothing = #out == 0 or nil
    FM.lookedAt = GetTime()
    if #out == 0 then
        note(why .. ": no zone has quests for you now")
        ns:Print("Focus: " .. why .. ". No zone Flow knows has quests for you now, so your own route is back. Flow looks again as you level.")
    else
        note(string.format("%s: %s (%s)", why, FM.Names(), s.zones[1].why))
        ns:Print(string.format("Focus: %s%s: %s.", left and (why .. ". Next: ") or "", FM.Names(), s.zones[1].why))
    end
    FM.Changed("zones: " .. (#out > 0 and FM.Names() or "none"))
end

-- Looks for the zones, a few milliseconds a frame, once the quest data has been counted for your level. FM.Tick comes
-- back until it is.
function FM.Choose(why, left)
    FM.wants = FM.wants or { why = why, left = left }
    if FM.choosing then return end
    local W, level = ns.whereNext, FM.Level()
    W.ByZone()
    if W.forLevel ~= level or W.scanning or W.recounting then return end
    if W.stale and #W.zones > 0 then W.Recount() return end
    if not QP.ready then QP.Start() return end
    FM.choosing = true
    local step = ns.nav.Sliced(function(pause)
        local list, full = FM.Tally(pause)
        return { list = list, full = full }
    end)
    step = ns.perf.Wrap("Focus: weighing the zones", step)
    local function go()
        local ok, fin, res = pcall(step)
        if ok and not fin then ns.perf.Later(0, go) return end
        local want = FM.wants or {}
        FM.choosing, FM.wants = nil, nil
        if not ok then   -- (again in FM.AGAIN seconds)
            ns:Log("focus", "weighing the zones: " .. tostring(fin))
            FM.nothing, FM.lookedAt = true, GetTime()
            return
        end
        if S().on then FM.Take(res.list, res.full, want.why or "chosen", want.left) end
    end
    ns.perf.Later(0, go)
end

-- One of its zones is behind you.
function FM.Leave(zone, words, why)
    local s = S()
    for i, z in ipairs(s.zones or {}) do
        if z.zone == zone then
            if s.pin == zone then s.pin = nil end
            if #s.zones > 1 then
                table.remove(s.zones, i)
                note(words .. "; on with " .. FM.Names())
                ns:Print(string.format("Focus: %s. On with %s.", words, FM.Names()))
                return FM.Changed(why)
            end
            return FM.Choose(words, zone)
        end
    end
end

-- Where no zone is judged. (26.52.67: functions of their own, so the self-tests can say where you are.)
function FM.OnTaxi() return ns.going.Flight() or false end
function FM.Inside() return (ns.inside.Where()) end
-- Is a zone done? (every 2 s)
function FM.Tick()
    local s, now = S(), GetTime()
    if s.on ~= true or (ns.tests and ns.tests.running and not FM.testing) then return end
    if s.custom and not customLeads(s) then
        s.custom = nil
        note("your custom route is done: Focus goes on")
        FM.Changed("your custom route is done")
    end
    if now - (FM.loadedAt or now) < FM.LOGIN_SECS then return end
    local src = ns.quests:Source()
    local noData = not (src and src.allIds) or nil
    if noData ~= FM.noData then
        FM.noData = noData
        if noData then ns:Print("Focus needs Questie's quest data to choose. Your route stays as it was.") end
        FM.Changed(noData and "no quest data" or "the quest data is in")
    end
    if noData or FM.Inside() then return end
    if not QP.ready and not FM.readsQP then
        FM.readsQP = true   -- (a quest kept for what it leads to is only known then)
        QP.Start(function() ns.nav.RequestCollect("what your quests lead to is known") end)
    end
    if not (s.zones and s.zones[1]) then
        if not FM.nothing or FM.wants or now - (FM.lookedAt or 0) > FM.AGAIN or FM.lookedLevel ~= FM.Level() then
            FM.lookedLevel = FM.Level()
            FM.Choose("chosen")
        end
        return
    end
    if FM.wants then return FM.Choose(FM.wants.why, FM.wants.left) end
    if not FM.Leads() then return end
    local N = ns.nav
    local me = N:PlayerPos()
    if not FM.OnTaxi() then
        local lead = N.plan and N.plan[1] and N.plan[1].goal
        local was = FM.AreaZone()
        FM.area = FK.Area(FM.area or (was and { zone = was }), me and N.ZoneOf(me.map), lead and N.GoalZone(lead), now, { settle = FM.SETTLE, out = FM.OUT })
        s.area = FM.area.zone
        if FM.area.zone ~= was then N.RequestCollect("Focus: you're in " .. tostring(N.ZoneNameOf(FM.area.zone))) end
    end
    FM.none = FM.none or {}
    local W = ns.whereNext
    if W.scanning or W.recounting or W.forLevel ~= FM.Level() then W.ByZone() return end
    for _, z in ipairs(s.zones) do
        local take = FM.TakesNew() and W.byUi[z.zone] and W.Take(W.byUi[z.zone]) or 0
        local verdict
        verdict, FM.none[z.zone] = FK.Done(FM.left[z.zone] or 0, take, FM.none[z.zone], now, FM.gen,
            { looks = FM.LOOKS, secs = FM.DONE_SECS, stuck = FM.STUCK_SECS })
        if verdict == "stuck" and ns.quests:FreeSlots() == 0 then
            -- (Another zone's quests wouldn't fit either: it says so once, and stays.)
            if not FM.full then
                FM.full = true
                note("your quest log is full: " .. z.name .. "'s quests can't be taken")
                ns:Print("Focus: your quest log is full, so " .. z.name .. "'s quests can't be taken. Flow Quest Log says which are safe to drop.")
            end
        elseif verdict then
            FM.none[z.zone], FM.full = nil, nil
            s.stuck = s.stuck or {}
            s.stuck[z.zone] = { level = FM.Level(), done = verdict == "done" or nil }
            return FM.Leave(z.zone, verdict == "done" and (z.name .. " is done for now") or ("nothing in " .. z.name .. " can be done now"), "a zone done")
        elseif FM.none[z.zone] and now - (FM.asked or 0) >= 3 then
            FM.asked = now
            if W.stale then W.Recount() end
            N.RequestCollect("Focus: is this zone done?")
        end
    end
end

-------------------------------------------------------------------------------
-- What you can say to it
-------------------------------------------------------------------------------
function FM.Start()
    local s = S()
    local PF = ns.profFocus
    if PF and PF.On() then PF.Stop() end   -- (what you asked for last leads)
    if s.on ~= true or s.custom then
        -- What you put first on your own route isn't this route's: put away, and back when Focus ends.
        s.pick = ns.picks.Away()
    end
    if s.on ~= true then s.zones, s.stuck, s.pin, s.area, FM.area = {}, {}, nil, nil, nil end   -- (what's here first)
    s.on, s.custom = true, nil
    FM.nothing, FM.noData, FM.wants = nil, nil, nil
    yours(s)
    note("ticked by you")
    ns:Print("Focus is on: Flow picks the zone worth doing at your level and stays there until it's done. Your own zones, runs and custom route wait as they are.")
    if not (s.zones and s.zones[1]) then FM.Choose("chosen") end
    FM.Changed("on")
end
local function pickBack(s)
    if s.pick and not ns.picks.Any() then ns.picks.Back(s.pick) end
    s.pick = nil
end
function FM.Stop(quiet)   -- (quiet == true: you chose an order, which says it itself)
    local s = S()
    if s.on ~= true then return end
    s.on, s.custom, s.zones, s.pin = nil, nil, {}, nil
    FM.wants = nil
    pickBack(s)
    yours(s)
    note("turned off by you")
    if quiet ~= true then ns:Print("Focus is off: your own zones, dungeon runs and route are back.") end
    FM.Changed("off")
end
function FM.Toggle() if S().on and not FM.Waits() then FM.Stop() elseif S().on and not FM.CanLead() then FM.Stop() else FM.Start() end end
-- Ticked, but something you asked for later leads: a click makes Focus lead again.
function FM.CanLead()
    local s = S()
    local _, key = ns.routeMode.On()
    return (ns.profFocus and ns.profFocus.On()) or customLeads(s) or (key ~= nil and key ~= "focus")
end
-- "Not this zone": on to the next.
function FM.Skip(zone)
    local s = S()
    local z
    for _, e in ipairs(s.zones or {}) do if e.zone == zone or zone == nil then z = z or e end end
    if not z then return end
    s.skip = s.skip or {}
    s.skip[z.zone] = z.name
    yours(s)
    FM.Leave(z.zone, "not " .. z.name .. ", as you said", "a zone skipped")
end
-- Work this zone, until it's done.
function FM.Pin(zone, name)
    local s = S()
    if s.on ~= true then return end
    name = name or tostring(ns.nav.ZoneNameOf(zone))
    if s.skip then s.skip[zone] = nil end
    if s.stuck then s.stuck[zone] = nil end
    s.pin = zone
    yours(s)
    local kept
    for _, z in ipairs(s.zones or {}) do if z.zone == zone then kept = z end end
    local why
    for _, z in ipairs(FM.ranked or {}) do if z.zone == zone and z.of then why = FK.Why(z) end end
    s.zones = { kept or { zone = zone, name = name, why = why or "your pick", at = time() } }
    note("pinned by you: " .. name)
    ns:Print("Focus: " .. name .. ", until it's done.")
    FM.Changed("pinned " .. name)
end
function FM.Unpin()
    local s = S()
    s.pin = nil
    yours(s)
    FM.Changed("no zone pinned")
end
function FM.Unskip(zone)
    local s = S()
    if s.skip then s.skip[zone] = nil end
    if FM.nothing then FM.nothing = nil end
    yours(s)
end

-- A step you pick goes first, then Focus goes on. "Set as my custom route" (Ctrl) makes that one lead (FM.CustomAdded).
function FM.TakePick(nav, key, toCustom)
    if key and toCustom then FM.CustomAdded() return false end
    if key == nil then
        if not ns.picks.Undo("a pick cleared") then nav.planDirty = true; nav.RequestCollect("a pick cleared") end
    else ns.picks.Lead({ key = key }) end
    return true
end
function FM.CustomAdded()
    local s = S()
    if s.on ~= true or s.custom then return end
    s.custom, s.pick = true, nil
    ns.db.nav.sorter = "custom"
    yours(s)
    note("you added to your custom route: it leads")
    ns:Print("Your custom route leads now. Focus waits, and goes on when you clear it or pick another order.")
    FM.Changed("your custom route leads")
end

-------------------------------------------------------------------------------
-- What it says
-------------------------------------------------------------------------------
function FM.Title()
    local s = S()
    local z = s.zones and s.zones[1]
    if not z then return FM.NAME end
    if FM.wants then return "Focus: " .. FM.wants.why .. ", looking for the next zone" end
    if FM.split and not FM.Zones()[FM.split.zone] then
        return string.format("Focus: %s first (%s), then %s", tostring(ns.nav.ZoneNameOf(FM.split.zone)), plural(FM.split.n, "quest", "quests"), FM.Names())
    end
    local n = 0
    for _, e in ipairs(s.zones) do n = n + (FM.left[e.zone] or 0) end
    if n == 0 then n = z.now or 0 end
    return string.format("Focus: %s, %s at your level%s", FM.Names(), plural(n, "quest", "quests"), s.pin and " (pinned)" or "")
end
function FM.Short()
    if FM.split and not FM.Zones()[FM.split.zone] then return "Focus: " .. tostring(ns.nav.ZoneNameOf(FM.split.zone)) .. " first" end
    return "Focus: " .. FM.Names(1)
end
function FM.Empty()
    if FM.wants then return FM.Title() .. "..." end
    return "Nothing left to do in " .. FM.Names() .. ": Focus looks for the next zone in a moment."
end
-- Why a step is on the route (WhyHere.lua). What a quest is needed for is said there, by the same function for every route.
function FM.Why(g)
    local how, N = FM.how[g.key], ns.nav
    if how == "zone" then return string.format("%s is what Focus picked: %s.", tostring(N.ZoneNameOf((placeOf(g, context())))), tostring((S().zones[1] or {}).why)) end
    if how == "area" then return string.format("You're in %s, and Focus finishes what you can do here before you leave.", tostring(N.ZoneNameOf(FM.AreaZone()))) end
    if how == "way" then return "It's handed in when your way goes past it: Focus makes no trip for it." end
    if how == "errand" then return "It's close to your way: Focus makes no trip for an errand." end
    return nil
end
-- A quest of your log Focus leaves off the route: why, in words, and true when nothing needs it.
function FM.Parked(id)
    local a = FM.aside[id]
    local on = FM.Names()
    if not a then
        return FM.all ~= nil and FM.riding(id) and "handed in when your way goes past it" or nil
    end
    local where = a.zone and tostring(ns.nav.ZoneNameOf(a.zone))
    local cont = ns.crossings.NAMES[a.cont]
    if a.finished then return cont and ("handed in when you're next in " .. cont) or "handed in when you're next there" end
    if a.why == "run" then return "parked: for a dungeon you haven't ticked" end
    if a.why == "low" then
        if a.purpose then return string.format("parked: %s, and Focus is on %s", QP.Short(a.purpose), on) end
        return string.format("level %s, %d levels under you, and nothing needs it", tostring(a.level), (FM.Level()) - (a.level or 0)), true
    end
    return string.format("parked: %sFocus is on %s", where and ("it's in " .. where .. ", and ") or "", on)
end
function FM.riding(id) return FM.how[id .. ":done"] == "way" end
-- Why a quest given here isn't on the route (OffRoute.lua), or nil: not for Focus's reasons.
function FM.Refuses(id)
    local src, ZQ = ns.quests:Source(), ns.zoneQuests
    local q = src and src.get and src.get(id)
    if type(q) == "table" then
        if FK.Low(tonumber(q.level), FM.Level(), true) and not QP.For(id) then return "it's far below you, and nothing needs it" end
        local ui = q.zoneId and ZQ and ZQ.UiOf and ZQ.UiOf(q.zoneId)
        if ui and FM.Zones()[ns.nav.ZoneOf(ui)] then return nil end
    end
    return "Focus takes new quests only in " .. FM.Names()
end

FM.TIP = "Flow picks the zone that's worth the most XP a minute at your level, stays until it's done, then takes the next. "
    .. "Quests far below you are skipped, unless your class, a dungeon you ticked, a profession or a better quest needs them. "
    .. "Hand-ins and errands elsewhere are done on the way. Your own zones, runs and custom route wait as they are."
function FM.Tip()
    local s, out = S(), { FM.Title() }
    for _, z in ipairs(s.zones or {}) do out[#out + 1] = z.name .. ": " .. tostring(z.why) .. "." end
    if FM.split then out[#out + 1] = string.format("In %s now: the route doesn't leave while there's something to do here.", tostring(ns.nav.ZoneNameOf(FM.split.zone))) end
    local parked, drop = FM.Counts()
    if parked + drop > 0 then
        out[#out + 1] = string.format("In your quest log: %d parked%s. Flow Quest Log says why.", parked, drop > 0 and string.format(", %d nothing needs", drop) or "")
    end
    out[#out + 1] = "Click: another zone, stay in this one, or turn it off."
    return out
end
function FM.Counts()
    local parked, drop = 0, 0
    for id, a in pairs(FM.aside) do
        if ns.quests:InLog(id) and not a.finished then
            if a.why == "low" and not a.purpose then drop = drop + 1 else parked = parked + 1 end
        end
    end
    return parked, drop
end

-- Every zone it weighed, the best first.
function FM.ZoneItems()
    local items, skip = { { title = true, text = "Focus on" } }, S().skip or {}
    for i, z in ipairs(FM.ranked or {}) do
        if i <= 10 and (FK.Can(z, 1) or skip[z.zone]) then
            items[#items + 1] = { text = z.name .. (skip[z.zone] and " (you said not this one)" or ""), radio = true, checked = FM.Zones()[z.zone] == true, zone = z.zone,
                tip = FK.Why(z) .. ".", func = function() FM.Pin(z.zone, z.name) end }
        end
    end
    if #items == 1 then items[2] = { text = "|cff888888Flow is still weighing the zones|r", disabled = true } end
    return items
end
function FM.MenuItems()
    local s, items = S(), { { title = true, text = FM.NAME } }
    local function add(text, func, tip, more)
        local it = { text = text, func = func, tip = tip }
        for k, v in pairs(more or {}) do it[k] = v end
        items[#items + 1] = it
    end
    for _, z in ipairs(FM.On() and s.zones or {}) do
        add("Not " .. z.name .. ": pick another", function() FM.Skip(z.zone) end, "Focus goes on with the next best zone, and doesn't pick this one again until you do.")
    end
    if FM.On() then
        local z = s.zones[1]
        add("Stay in " .. z.name .. " until it's done", function() if S().pin then FM.Unpin() else FM.Pin(z.zone, z.name) end end,
            "Only this zone, until nothing is left there that you can do.", { checked = s.pin == z.zone, stay = true, refresh = function(it) it.checked = S().pin == z.zone end })
        add("Choose the zone yourself", function() C_Timer.After(0.05, function() ns.menu:Open(FM.ZoneItems()) end) end, "The zones it weighed, the best first, each with what it's worth.", { opens = true })
        add("What's parked, and why", function() ns.questHere.ShowAll() end,
            "Flow Quest Log: every quest you have, with why it waits or that nothing needs it.")
    end
    add("Turn Focus off", FM.Stop, "Your own zones, dungeon runs and route are back.")
    return items
end
-- The Flow menu's row, at the top of Order (Menu.lua).
function FM.Rows()
    local waits = FM.Waits()
    local on = S().on == true
    local z = on and S().zones and S().zones[1]
    local row = { text = FM.ROW, checked = on, focusMode = true, func = FM.Toggle,
        tipLines = { FM.ROW, waits and (waits .. ".") or (z and (FM.Title() .. ": " .. tostring(z.why) .. ".")) or "Off.", FM.TIP } }
    if on and waits and FM.CanLead() then row.tipLines[#row.tipLines + 1] = "Click: Focus leads again." end
    return { row }
end

ns:Register("routeMode", "focus", {
    order = 20, word = FM.NAME, on = FM.On, zones = FM.Zones, filter = FM.Filter, pick = FM.TakePick,
    yourTicks = true, zonesFirst = true, yourRuns = true, whyHow = "click Focus under the Flow Tracker",
    area = FM.Area, stays = FM.Stays, keeps = FM.Keeps, parked = FM.Parked, customAdded = FM.CustomAdded,
    setZone = function(zone, on) if on then FM.Pin(zone) elseif FM.Zones()[zone] then FM.Skip(zone) end end,
    aside = function() if type(FM.all) == "table" then return FM.all, FM.NAME end end,
    asideBy = function(words) if words == FM.NAME then return FM.NAME, "turn it off" end end,
    title = FM.Title, short = FM.Short, empty = FM.Empty, refuses = FM.Refuses, why = FM.Why, menu = FM.MenuItems, tip = FM.Tip,
    stop = FM.Stop, row = true,
    idle = FM.Waits, choice = function() return "focus" .. tostring(S().n or 0) end,
})

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function FM.Lines()
    local s, N = S(), ns.nav
    local out = { "focus: " .. (s.on and (FM.Waits() or FM.Title()) or "off") }
    local function add(...) out[#out + 1] = "  " .. string.format(...) end
    if s.on then
        for _, z in ipairs(s.zones or {}) do add("picked %s: %s%s", tostring(z.name), tostring(z.why), s.pin == z.zone and " (pinned)" or "") end
        local names = {}
        for zone, name in pairs(FM.Skips()) do names[#names + 1] = (name == "stuck" and tostring(N.ZoneNameOf(zone)) .. " (nothing could be done)") or tostring(name) end
        table.sort(names)
        if #names > 0 then add("not picked again: %s", table.concat(names, ", ")) end
        add("the area: %s%s; quest purposes: %s", FM.AreaZone() and tostring(N.ZoneNameOf(FM.AreaZone())) or "not known",
            FM.split and string.format(", held by %d quest(s) (left only for: %s)", FM.split.n, table.concat(FK.BREAKS, "; ")) or ", nothing holds you",
            QP.ready and string.format("read (%s quests)", tostring(QP.read)) or "still reading")
        if FM.Leads() and FM.kept then
            local by = {}
            for _, h in pairs(FM.how) do by[h] = (by[h] or 0) + 1 end
            local parts = {}
            for h, n in pairs(by) do parts[#parts + 1] = h .. " " .. n end
            table.sort(parts)
            add("steps: %d of %d kept (%s)", FM.kept, FM.of, table.concat(parts, ", "))
        end
    end
    if s.weighed and #s.weighed > 0 then
        out[#out + 1] = "  zones weighed at the last choice, the best first:"
        for _, l in ipairs(s.weighed) do out[#out + 1] = "    " .. l end
    end
    if s.on then
        local lines, ids = {}, {}
        for id in pairs(ns.quests:LogIds()) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local p, words, drop = QP.For(id), FM.Parked(id)
            local name = tostring(ns.questReview.QuestName(id) or id)
            if words then lines[#lines + 1] = string.format("    %s [%d]: %s%s", name, id, words, drop and " (safe to drop)" or "")
            elseif p and FM.Leads() then lines[#lines + 1] = string.format("    %s [%d]: kept, %s", name, id, QP.Short(p)) end
        end
        if #lines > 0 then out[#out + 1] = "  your quest log:" end
        for _, l in ipairs(lines) do out[#out + 1] = l end
    end
    if s.log and #s.log > 0 then
        out[#out + 1] = "  what it did:"
        for _, l in ipairs(s.log) do out[#out + 1] = "    " .. l end
    end
    return out
end

ns.commands = ns.commands or {}
ns.commands.focusmode = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" then FM.Start()
    elseif arg == "off" then FM.Stop()
    elseif arg == "skip" and FM.On() then FM.Skip()
    else for _, l in ipairs(FM.Lines()) do print(l) end end
end
ns:Register("help", "focusmode", { order = 8.5, title = "Focus", lines = {
    "/flow focusmode on - Flow picks the zone worth doing at your level, and the next when it's done (the Flow menu, Order); off turns it off",
    "/flow focusmode skip - not this zone: on to the next best",
    "/flow focusmode - what it picked and why, the zones it weighed, and which quests are parked",
} })

ns:OnLoad(function()
    FM.loadedAt = GetTime()
    ns.perf.Every(2, "Focus: is the zone done? (every 2 s)", function() FM.Tick() end, { calm = true, outside = "last" })
end)
