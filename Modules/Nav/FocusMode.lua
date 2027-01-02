-------------------------------------------------------------------------------
-- Flow - Nav/FocusMode.lua
-- Auto (26.52.85, called Focus until 26.53.228): one tick, and Flow picks what's worth doing at your level and says why.
--
-- "It doesn't feel like we're really following a nice clean path through the game that will keep my bags clean, keep my
-- quests clean, keep us focused and lean." "I want Flow to just tell me what is the optimal thing for me to go do."
--
-- A route mode (RouteMode.lua): your zones, dungeon runs, custom route and ticks are never written, and count again the
-- moment it ends. The arithmetic is in FocusPick.lua, what a quest is for in Quests/Purpose.lua, the design in
-- docs/proposals/AUTO-MODE.md. Off until you tick it (the Flow menu, Order or Zones).
--
-- It's one of the three orders (26.53.228): Auto, Shortest path, Custom route (RouteMode.lua, RM.Order). Its steps are weighed by XP
-- and level (XpValue.lua, "auto"). The files, this table, the mode's key and the saved table keep the old name: who had it on has it on.
--
--   1. Flow works one zone, or two when the first has little: the most XP a minute, the way there included, and another
--      than the one you're in only for a clear gain (FK.Stays). It stays until nothing you can do is left there. A level
--      gained or a better zone doesn't move you. Or you tick zones (26.53.216): then it works through those, one at a
--      time (FK.Order), and a ticked one with nothing for you leaves by itself. None left: Flow picks again.
--      Which of the two it is, is the tick at the top of the Zones menu, "Let Auto manage zones" (FM.ZONES, FM.Mine).
--   2. While there's something to do in the area you're in, the route doesn't leave it (FK.Split, FK.BREAKS).
--   3. A quest far below you is skipped unless it's for your class, a run you ticked, a bonus, a profession or a quest
--      at your level. Everything else in your log is parked, with the reason, or safe to drop. With your Low-level quests
--      tick on (26.53.306) one is a quest like any other in the zone being worked and the area being finished; no zone is
--      chosen by them, no trip made for one, and with the log nearly full they wait first (LeanLog.lua, LogRoom.lua).
--   4. Hand-ins and errands elsewhere are done when they're on the way (the planner's optional steps).
--
-- One thing leads at a time, the last you asked for: ticking Auto stops professions mode and puts the
-- custom route aside; starting either of those puts Auto aside, and it goes on when they end.
--
-- (26.53.314) The dungeon, its quests and the question "Take me there?": AutoDungeons.lua (ns.autoDungeons, loaded after this one).
--
-- (Focus.lua is the custom route, ns.focus: an older name. This is ns.focusMode.)
--
-- ns.db.focusMode = { on, n (goes up with each choice of yours), zones = { { zone, name, why, at, now } } being worked,
--   pin = { [zone] = name } the ones you ticked (nil: Flow picks; until 26.53.216 one zone's number: FM.Picks reads both),
--   kept = { [zone] = name } the ones you had ticked when you let Flow pick, for when you choose yours again (nil: none),
--   skip = { [zone] = name } (you said no), stuck = { [zone] = { level, done } } (nothing could be done there at that level),
--   low = { [quest] = true } (far below you, taken while that tick was on: not one to drop),
--   dungeons = AutoDungeons.lua's, area = zone (the one you're finishing), custom (your custom route leads), pick (its first step, put away meanwhile), log = { line }, weighed = { line } }
-------------------------------------------------------------------------------

local _, ns = ...
local FK, QP = ns.focusPick, ns.questPurpose
local FM = {}
ns.focusMode = FM

FM.NAME = "Auto"
FM.ROW = FM.NAME .. ": Flow plans your route"   -- (not "your zones", 26.53.310: that's a tick of its own while it's on; every name the player reads comes from these two: a new name is one edit)
FM.LOOKS, FM.DONE_SECS, FM.STUCK_SECS = 3, 10, 60   -- gatherings and seconds with nothing left before a zone is done
FM.LOGIN_SECS = 25    -- never in the first seconds: the quest log and the quest data come in bit by bit
FM.SETTLE, FM.OUT = 30, 300   -- seconds in another zone before it's the area you're in (FK.Area)
FM.HAND_YARDS = 1300  -- how far out of the way a finished quest's hand-in may be (half of what Flow Planner calls a trip's worth, PS.FAR)
FM.ERRAND_YARDS = 800 -- and an errand that isn't urgent
FM.TOGETHER = 300     -- hand-ins this close are one stop
FM.AGAIN = 300        -- seconds before it looks again when no zone had anything
FM.LOG = 14
FM.PICK_SECS = 1.5    -- seconds after your last tick before it chooses: several ticks move the route once
FM.gen = 0            -- gatherings it has cut
FM.how, FM.aside, FM.left, FM.waits, FM.held, FM.ids = {}, {}, {}, {}, {}, {}
FM.lowIds = {}        -- { [quest] = true }: the ones counted in FM.left that are there for the Low-level quests tick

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
-- Your custom route leads: you added to it after ticking Auto, and it's still the route's order.
local function customLeads(s)
    return s.custom == true and ns.db.nav.sorter == "custom" and #ns.focus.Lines() > 0
end
-- (26.53.228) It had an error too often: your own route and zones are back until a /reload. s.on stays, so the /reload tries again.
function FM.Down() return ns.fallBack.IsDown("auto") end
function FM.On()
    local s = S()
    if s.on ~= true or FM.noData or FM.Down() or not (s.zones and s.zones[1]) or customLeads(s) then return false end
    if ns.tests and ns.tests.running and not FM.testing then return false end
    return not (ns.profFocus and ns.profFocus.On())
end
-- Does the route follow it now?
function FM.Leads() return select(2, ns.routeMode.On()) == "focus" end
-- Ticked, and nothing else leads: this is the order that's lit, also while it can't do anything (no quest data, no zone).
function FM.Lit() return S().on == true and not FM.CanLead() end
-- Ticked, and about to lead: its first zone isn't chosen yet.
function FM.Choosing()
    local s = S()
    if s.on ~= true or FM.noData or FM.nothing or FM.Down() or (s.zones and s.zones[1]) then return false end
    if ns.tests and ns.tests.running and not FM.testing then return false end
    return not FM.CanLead()
end
-- What it waits for, in words, or nil.
function FM.Waits()
    local s = S()
    if s.on ~= true then return nil end
    if FM.Down() then return FM.NAME .. " had an error: your own route and zones are back until a /reload" end
    if FM.noData then return FM.NAME .. " needs Questie's quest data: your route is as it was" end
    if ns.profFocus and ns.profFocus.On() then return FM.NAME .. " waits for professions mode" end
    if customLeads(s) then return FM.NAME .. " waits for your custom route" end
    local _, key = ns.routeMode.On()
    if key and key ~= "focus" then return FM.NAME .. " waits for " .. tostring(ns.routeMode.On().word) end
    if not (s.zones and s.zones[1]) then return FM.NAME .. (FM.nothing and ": no zone has quests for you now, so your own count" or ": choosing your zone...") end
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
-- The zones you ticked: { [zone] = name }, empty when Flow picks. (A save from before 26.53.216 has one zone's number.)
function FM.Picks()
    local s = S()
    if type(s.pin) == "number" then
        local name
        for _, z in ipairs(s.zones or {}) do if z.zone == s.pin then name = z.name end end
        s.pin = { [s.pin] = name or tostring(ns.nav.ZoneNameOf(s.pin)) }
    end
    return type(s.pin) == "table" and s.pin or {}
end
-- Who picks the zones (26.53.307): false: Auto; true: you, so only the ones you tick. "It's just not clear to me why I can pick zones."
-- Ticks of yours are that choice. Chosen with none ticked (FM.asking = when) it stands while the menu is open and a moment after: the
-- route goes on where it is, and with the menu closed and still none ticked Flow picks, so that's what the menu says then.
function FM.Mine()
    if next(FM.Picks()) then return true end
    if FM.asking and not ns.menu.IsUp() and GetTime() - FM.asking > FM.PICK_SECS then FM.asking = nil end
    return FM.asking ~= nil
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
    ns:Log("auto", words)
end
FM.Note = note   -- (AutoDungeons.lua writes in the same list)

-- The route changed hands, or its zones did: everything that kept an answer looks again.
function FM.Changed(why)
    zoneSet = nil
    FM.none, FM.split = {}, nil
    local N = ns.nav
    N.ByHand()
    pcall(ns.quests.ZonesPicked, ns.quests)
    if ns.dungeons then ns.dungeons.dirty = true end
    N.RequestCollect("Auto: " .. why)
    -- (A crossing is made from the steps the last gathering left: the new zone's are only known then.)
    C_Timer.After(3, function() N.RequestCollect("Auto: the way there") end)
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

-- (Kept through a logout: without it the zone you log in to while crossing it would be the area at once. 26.53.297: never one you
-- skipped: you're standing in it, and it would hold the route all the same.)
function FM.AreaZone()
    local s = S()
    local zone = FM.area and FM.area.zone or s.area
    return not (s.skip and s.skip[zone or 0]) and zone or nil
end
-- Your Low-level quests tick (Route includes).
function FM.TakesLow() return ns.nav:Includes("lowQuests") and true or false end
-- Is it a quest to pick up that only that tick makes one for the route?
function FM.LowOne(id, level) return FK.Low(tonumber(level), FM.Level(), true) and not QP.For(id) end
-- One you took while it was on isn't one to drop because it's far below you, for as long as the tick stays.
function FM.Took(id) return FM.TakesLow() and (S().low or {})[id] == true end
function FM.Taken(id)
    local src = ns.quests:Source()
    local q = FM.On() and FM.TakesLow() and src and src.get(id)
    if not (type(q) == "table" and FM.LowOne(id, q.level)) then return end
    local s = S()
    s.low = s.low or {}
    s.low[id] = true
end
function FM.Gone(id) if S().low then S().low[id] = nil end end
ns:On("QUEST_ACCEPTED", function(a, b) FM.Taken(b or a) end)
ns:On("QUEST_REMOVED", function(id) FM.Gone(id) end)

local function context()
    local N, me = ns.nav, ns.nav:PlayerPos()
    return { zones = FM.Zones(), area = FM.AreaZone(), level = FM.Level(), low = FM.TakesLow(),
        myCont = me and me.cont, me = me, pick = N.selection and N.selection.first or nil }
end

-- One quest step's place on the route: FK.Judge's answer, and the facts it had.
local function judge(g, id, c, ready)
    local N, D = ns.nav, ns.dungeons
    local zone, cont = placeOf(g, c)
    if c.myCont ~= nil then
        local away = N.AwayCont(g, c.myCont)   -- (nil: some of it is on this side)
        cont = away or c.myCont
    end
    local pickup, level = tostring(g.key):find("^pickup:") ~= nil, tonumber(g.level)
    -- (What it's for is only asked when that decides: a zone has a hundred quests to pick up.)
    local plain = (pickup and c.zones[zone] and not FK.Low(level, c.level, true))
    local come = ns.autoDungeons.Role(id)
    local s = { pickup = pickup, finished = (g.finished or ready) and true or false, level = level, mine = c.level,
        zone = zone, city = N.IsCity(zone), cont = cont, myCont = c.myCont, purpose = not plain and QP.For(id) or nil,
        come = come, takes = come and ns.autoDungeons.Takes(id) or nil,
        unpicked = come ~= "own" and not g.finished and D:Unpicked(id) and true or nil,
        battleground = ns.quests.GoalIsBattleground(g) and true or nil }
    if not s.purpose and (g.classQuest or g.questKind == "class") then s.purpose = { code = "class", ahead = 0 } end
    if not s.purpose and g.boon then s.purpose = { code = "boon", what = "XP bonus", ahead = 0 } end
    local how, why = FK.Judge(s, c)
    s.low = c.low and not s.finished and not s.purpose and (how == "zone" or how == "area") and FK.Low(level, c.level, pickup)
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
    local how, aside, quests, all, kept, lows = {}, {}, {}, {}, {}, {}
    local hidden = ns.db.nav.hidden or {}
    local parked = {}   -- { [zone] = { [quest] = true } }: yours at your level that only wait for their zone's turn
    FM.all = list
    for _, g in ipairs(list) do all[g.key] = g end
    -- Quests first: what's done of a quest decides for its hand-in too.
    local waiting = {}
    for _, g in ipairs(list) do
        local key = g.key
        local id = questOf(key)
        if key == c.pick then how[key] = "pick"
        elseif g.helping or key:find("^party:") or g.provider == "dungeon" then how[key] = "other"
        elseif id and not g.toHand then   -- (26.53.217: wherever its bank is, such a step goes with what needs its things: below)
            if not g.finished and key:find(":done$") then waiting[#waiting + 1] = g
            else
                local h, why, s = judge(g, id, c)
                how[key] = h
                if s.low then lows[id] = true end
                quests[id] = quests[id] or { open = false }
                quests[id].any = true
                if s.zone and not s.pickup and (h == "way" or why == "zone" or why == "sea") and not g.blockedBy and not hidden[key] and N.StepAtLevel(g) then
                    parked[s.zone] = parked[s.zone] or {}
                    parked[s.zone][id] = true
                end
                if h then quests[id].open = true
                elseif not aside[id] then aside[id] = { why = why, zone = s.zone, cont = s.cont, level = s.level, purpose = s.purpose, finished = s.finished } end
            end
        end
    end
    ns.autoDungeons.Cut(list, how, aside)   -- (for the dungeon in mind: no more than there's room for)
    for _, g in ipairs(waiting) do
        local id = questOf(g.key)
        local q = quests[id]
        local h, why, s = judge(g, id, c, ns.bankFetch.Ready(g, all))
        if q and q.any then
            -- (Its hand-in elsewhere is made on the way, as it will be once it's done.)
            how[g.key] = q.open and ((h == "zone" or h == "area" or h == "need") and h or "way") or nil
        else
            how[g.key] = h
            if not h then aside[id] = { why = why, zone = s.zone, cont = s.cont, level = s.level, purpose = s.purpose } end
        end
    end
    for _, b in ipairs(list) do
        if b.toHand and not how[b.key] then
            for _, g in ipairs(list) do
                if how[g.key] then for _, dep in ipairs(g.deps or {}) do if dep == b.key then how[b.key] = "other" end end end
            end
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
            if not hidden[g.key] and (g.finished or ns.bankFetch.Ready(g, all)) and not g.blockedBy then riders[#riders + 1] = g end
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
    local left, on = {}, {}
    local counted = {}   -- { [zone] = { [quest] = true } }: the ones counted (FM.Held)
    for _, g in ipairs(kept) do on[g.key] = g end
    for _, g in ipairs(kept) do
        local id = questOf(g.key)
        if id and not g.optional and not g.blockedBy and not hidden[g.key] and not g.toHand and how[g.key] ~= "way" then
            local zone = placeOf(g, c)
            local elsewhere = false
            for _, dep in ipairs(g.deps or {}) do
                if on[dep] and placeOf(on[dep], c) ~= zone then elsewhere = true end
            end
            if zone and not elsewhere and not (counted[zone] and counted[zone][id]) then
                counted[zone] = counted[zone] or {}
                counted[zone][id] = true
                left[zone] = (left[zone] or 0) + 1
            end
        end
    end
    for id in pairs(aside) do if quests[id] and quests[id].open then aside[id] = nil end end
    local waits = {}
    for zone, ids in pairs(parked) do
        waits[zone] = 0
        for _ in pairs(ids) do waits[zone] = waits[zone] + 1 end
    end
    FM.how, FM.aside, FM.left, FM.waits = how, aside, left, waits
    FM.ids, FM.lowIds, FM.counting = counted, lows, true   -- (until FM.Held: some of them may turn out to be held)
    FM.kept, FM.of, FM.gen = #kept, #list, FM.gen + 1
    return kept
end

-- Does this step stay whatever zones count? (Nav.lua N:Collect: a quest to pick up outside them is dropped.)
function FM.Keeps(g) return FM.how[g.key] == "need" or FM.how[g.key] == "come" end

-- (26.53.299) A quest held for its elites, its level or your death there (Goals.lua, EliteAreas.lua, EliteDeaths.lua) is settled
-- after FM.Filter: it was counted as one to do, so "2 quests at your level" stood there with nothing of them on the route, and
-- the zone was never done. The mode's last word on the route takes them off the count, and keeps them to be said:
-- FM.held = { [zone] = { n, names = { "Call to Arms (you died here twice to ...)" } } }.
FM.HARD = { elite = true, elites = true, level = true, died = true }
-- Pure: { [quest] = its held step }: quests with a step held for being too hard alone, and no objective on the route
function FM.HardOnes(shown, blocked)
    local out = {}
    for _, g in ipairs(blocked or {}) do
        local id = g.heldAt and FM.HARD[g.heldWhy or ""] and not g.key:find("^pickup:") and questOf(g.key)
        if id and (not out[id] or g.heldWhy == "died" and out[id].heldWith) then out[id] = g end
    end
    for _, g in ipairs(next(out) and shown or {}) do
        local id = questOf(g.key)
        if id and out[id] and not g.key:find(":done$") then out[id] = nil end
    end
    return out
end
local function uncount(id)
    for zone, ids in pairs(FM.ids) do
        if ids[id] then ids[id] = nil; FM.left[zone] = math.max(0, (FM.left[zone] or 0) - 1) end
    end
end
-- How many of the quests left in a zone are there for your Low-level quests tick.
function FM.LowLeft(zone)
    local n = 0
    for id in pairs(FM.ids[zone] or {}) do if FM.lowIds[id] then n = n + 1 end end
    return n
end
function FM.Held(shown, blocked)
    local held, c = {}, context()
    -- (One far below you that waits for room in your quest log doesn't keep you in its zone.)
    for _, g in ipairs(blocked or {}) do
        local id = g.leanHeld and tostring(g.key):find("^pickup:") and questOf(g.key)
        if id and FM.lowIds[id] then uncount(id) end
    end
    for id, g in pairs(FM.HardOnes(shown, blocked)) do
        uncount(id)
        local zone = ns.quests:InLog(id) and FM.how[g.key] and FM.how[g.key] ~= "way" and placeOf(g, c)
        if zone then
            local h = held[zone] or { n = 0, names = {} }
            held[zone] = h
            h.n, h.names[h.n + 1] = h.n + 1, string.format("%s (%s)", tostring(g.title or g.text or id), g.heldTo or "level " .. g.heldAt)
        end
    end
    for _, h in pairs(held) do table.sort(h.names) end
    FM.held, FM.counting = held, nil
    return shown
end
-- "1 quest waits: too hard alone", or nil
function FM.HeldWords(zone)
    local h = FM.held[zone or 0]
    return h and (h.n == 1 and "1 quest waits: too hard alone" or h.n .. " quests wait: too hard alone") or nil
end
-- The lines about them: each zone being worked, and the one you're in. -> { { text, tip } }
function FM.HeldLines()
    local out, seen, area = {}, {}, FM.AreaZone()
    local function add(zone, name)
        local words = not seen[zone] and FM.HeldWords(zone)
        seen[zone] = true
        if words then
            out[#out + 1] = { zone = zone, text = name .. ": " .. words,
                tip = table.concat(FM.held[zone].names, "; ") .. ". Back on the route at a higher level or in a group. To do one now, right-click it in Flow Quest Log." }
        end
    end
    for _, z in ipairs(S().zones or {}) do add(z.zone, tostring(z.name)) end
    if area then add(area, tostring(ns.nav.ZoneNameOf(area))) end
    return out
end
-- You've taken one back (EliteDeaths.lua): its zone isn't done after all.
function FM.Reopen(zone)
    local stuck = S().stuck
    if not (zone and stuck and stuck[zone]) then return false end
    stuck[zone] = nil
    return true
end

-- N:Options' cut: what's here comes before everything elsewhere (FK.Split). near: yards that count as right beside you.
function FM.Area(goals, me, near)
    local N, area = ns.nav, FM.AreaZone()
    local function beside(g)
        for _, pt in ipairs(g.points or {}) do
            if me and pt.wx and pt.cont == me.cont and (pt.wx - me.wx) ^ 2 + (pt.wy - me.wy) ^ 2 < near * near then return true end
        end
        return false
    end
    -- (26.53.314) A run you said yes to comes before the area and the zone, until it's over: a promise like a pick.
    local run = ns.autoDungeons.Area(goals, me, beside)
    if run then FM.split = nil return run end
    local here, away, n = FK.Split(goals, area, N.ZoneOf, questOf, beside)
    FM.split = here and { zone = area, n = n } or nil
    if here and not next(away) then here, away = nil, nil end
    local r = { here = here, away = away, words = "after this area" }
    if here and not FM.Zones()[area] then r.note = "Finishing " .. tostring(N.ZoneNameOf(area)) .. " first" end
    return r
end
-- Is a step part of the area being finished? A crossing never leaves one of those behind (WholeWay.lua).
function FM.Stays(g)
    if ns.autoDungeons.holds and ns.autoDungeons.Going() then return ns.autoDungeons.Holds(g) end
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
                hand = 0, handXP = 0, need = 0, quests = 0, sum = 0 }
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
                    z.take, z.takeXP, z.sum = z.take + 1, z.takeXP + (q.xp or 0), z.sum + (q.level or level)
                    local p = QP.For(q.id)
                    if p and p.code ~= "xp" then z.need = z.need + 1 end
                elseif q.kind == "after" then z.after, z.afterXP = z.after + 1, z.afterXP + (q.xp or 0) end
                pause()
            end
        end
    end
    -- Your quest log: each quest where it's done, or where it's handed in once it's finished.
    local seen, work, hard = {}, {}, FM.HardOnes(nil, N.blockedGoals)   -- (one that's held is no reason to go there)
    for _, g in ipairs(N.allSteps or {}) do
        local id = questOf(g.key)
        if id and Q:InLog(id) and not g.key:find("^pickup:") and not g.key:find(":done$") then work[id] = true end
    end
    for _, g in ipairs(N.allSteps or {}) do
        local id = questOf(g.key)
        local hand = g.finished and true or false
        if id and Q:InLog(id) and not seen[id] and not g.key:find("^pickup:") and not g.blockedBy and not g.optional
            and (hand or not (hard[id] or ns.eliteDeaths.Waits(g.key)))
            and (hand or (not (g.key:find(":done$") and work[id]) and not (D.Of(id)) and not ns.quests.GoalIsBattleground(g))) then
            local z = at(N.GoalZone(g))
            local p = z and QP.For(id)
            if z and (hand or p or not FK.Low(tonumber(g.level), level, false)) then
                seen[id] = true
                local xp = X.Worth(id, tonumber(g.level), level, true) or 0
                if hand then z.hand, z.handXP = z.hand + 1, z.handXP + xp
                else
                    z.log, z.logXP, z.sum = z.log + 1, z.logXP + xp, z.sum + (tonumber(g.level) or level)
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
        if z.take + z.log > 0 then z.level = math.floor(z.sum / (z.take + z.log) + 0.5) end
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

-- The ones that were done when they left, and have had nothing new since: { [zone] = true }.
function FM.DoneZones()
    local stuck, out = S().stuck or {}, {}
    for zone, why in pairs(FM.Skips()) do if why == "stuck" and stuck[zone] and stuck[zone].done then out[zone] = true end end
    return out
end
-- The zone you're standing in (nil: on a flight, or not known).
function FM.Here()
    local me = not FM.OnTaxi() and ns.nav:PlayerPos()
    return me and me.map and ns.nav.ZoneOf(me.map) or nil
end

-- What it would pick from those counts. without: a zone left out, as if you had skipped it. -> FK.Pick's
local function pickFrom(list, full, without)
    local all, picks, known, skip = {}, {}, {}, FM.Skips()
    for zone, name in pairs(FM.Picks()) do if zone ~= without then picks[zone] = name end end
    if without then skip[without] = true end
    for i, z in ipairs(list) do all[i] = z; known[z.zone] = true end
    for zone, name in pairs(picks) do   -- (one you ticked that has nothing at your level: listed, and last)
        if not known[zone] then all[#all + 1] = { zone = zone, name = name } end
    end
    local first = (S().zones or {})[1]
    return FK.Pick(all, { full = full, skip = skip, picks = next(picks) and picks or nil, here = FM.Here(), work = first and first.zone })
end

-- The zones picked now. list, full: FM.Tally's; why: what set it off, in words; left: the zone just done, or nil
function FM.Take(list, full, why, left)
    local s = S()
    local first = s.zones and s.zones[1]
    local out, ranked = pickFrom(list, full)
    local same = first ~= nil and #out == #s.zones
    for i, z in ipairs(out) do same = same and s.zones[i].zone == z.zone end
    s.zones, s.weighed = {}, {}
    for i, z in ipairs(out) do s.zones[i] = { zone = z.zone, name = z.name, why = FK.Why(z), at = time(), now = z.of.now } end
    for i, z in ipairs(ranked) do if i <= 8 then s.weighed[i] = FK.Line(z) end end
    FM.ranked = ranked
    FM.nothing = #out == 0 or nil
    FM.lookedAt = GetTime()
    local free = FM.ranOut and "no zone of yours is left, so Flow picks" or nil
    FM.ranOut = nil
    if same then   -- (you ticked a zone for later: nothing moves)
        note(why .. ": still " .. FM.Names())
        if left then ns:Print(string.format("%s: %s. Still on %s.", FM.NAME, why, FM.Names())) end   -- (you asked: it says where it stands)
        return ns.routeMode.Update()
    end
    if #out == 0 then
        note(why .. ": no zone has quests for you now")
        ns:Print(FM.NAME .. ": " .. why .. ". No zone Flow knows has quests for you now, so your own route is back. Flow looks again as you level.")
    else
        note(string.format("%s: %s (%s)", why, FM.Names(), s.zones[1].why))
        ns:Print(string.format("%s: %s%s: %s.", FM.NAME, left and (why .. (free and (". " .. free:gsub("^n", "N") .. ": ") or ". Next: ")) or "", FM.Names(), s.zones[1].why))
    end
    FM.Changed("zones: " .. (#out > 0 and FM.Names() or "none"))
    if ns.menu.IsUp() then pcall(ns.menu.Redraw, ns.menu) end   -- (the zones menu, still open from the tick: "choosing" becomes the zone)
end

-- Counts what there is in each zone, a few milliseconds a frame, then done(true, list, full), or done(false, the error).
local function weigh(done)
    local step = ns.nav.Sliced(function(pause)
        local list, full = FM.Tally(pause)
        return { list = list, full = full }
    end)
    step = ns.perf.Wrap("Auto: weighing the zones", step)
    local function go()
        local ok, fin, res = pcall(step)
        if ok and not fin then ns.perf.Later(0, go) return end
        if not ok then return done(false, fin) end
        FM.weighed = { list = res.list, full = res.full, at = GetTime(), level = FM.Level() }
        done(true, res.list, res.full)
    end
    ns.perf.Later(0, go)
end

-- Looks for the zones once the quest data has been counted for your level. FM.Tick comes back until it is.
function FM.Choose(why, left)
    FM.wants = FM.wants or { why = why, left = left }
    if FM.choosing then return end
    local W, level = ns.whereNext, FM.Level()
    W.ByZone()
    if W.forLevel ~= level or W.scanning or W.recounting then return end
    if W.stale and #W.zones > 0 then W.Recount() return end
    if not QP.ready then QP.Start() return end
    FM.choosing = true
    weigh(function(ok, list, full)
        local want = FM.wants or {}
        FM.choosing, FM.wants = nil, nil
        if not ok then   -- (again in FM.AGAIN seconds)
            FM.nothing, FM.lookedAt = true, GetTime()
            ns.fallBack.Slip("auto", list)
            return
        end
        if S().on then ns.fallBack.Run("auto", FM.Take, list, full, want.why or "chosen", want.left) end
    end)
end

-- (26.53.297) The zone that would come after one you skip, for the menu: what Auto itself would pick from the same counts with that one
-- left out. Nothing is changed by asking. The counts are kept FM.WEIGHED seconds; when they're older, LookAhead has them made
-- over some frames (only from quest data that's ready: it never starts a reading), and the menu says it once they're in.
FM.WEIGHED = 60
local function counts()
    local w = FM.weighed
    return w and w.level == FM.Level() and GetTime() - w.at < FM.WEIGHED and w or nil
end
function FM.LookAhead()
    local W = ns.whereNext
    if counts() or FM.looking or FM.choosing or not FM.On() then return false end
    if W.forLevel ~= FM.Level() or W.scanning or W.recounting or W.stale or not QP.ready then return false end
    FM.looking = true
    weigh(function(ok, err)
        FM.looking = nil
        if not ok then ns:Log("auto", "what comes next: " .. tostring(err)) return end
        if ns.menu.IsUp() then ns.menu:Redraw() end
    end)
    return true
end
-- -> its name, or nil: not known now
function FM.Next(zone)
    local zones = S().zones or {}
    if not FM.Zones()[zone] then return zones[1] and zones[1].name end   -- (only the one you're in: the one being worked is next)
    for _, z in ipairs(zones) do if z.zone ~= zone then return z.name end end
    local w = counts()
    if not w then return nil end
    local out = pickFrom(w.list, w.full, zone)
    return out[1] and out[1].name or nil
end

-- One of its zones, or one you ticked for later, is behind you: it's ticked no longer.
function FM.Leave(zone, words, why)
    local s, picks = S(), FM.Picks()
    local yours = picks[zone] ~= nil
    if yours then
        picks[zone] = nil
        if not next(picks) then s.pin, FM.ranOut = nil, true end
    end
    for i, z in ipairs(s.zones or {}) do
        if z.zone == zone then
            if #s.zones > 1 then
                table.remove(s.zones, i)
                note(words .. "; on with " .. FM.Names())
                FM.ranOut = nil
                ns:Print(string.format("%s: %s. On with %s.", FM.NAME, words, FM.Names()))
                return FM.Changed(why)
            end
            return FM.Choose(words, zone)
        end
    end
    if yours then
        FM.ranOut = nil
        note(words .. ": ticked no longer")
        ns:Print(string.format("%s: %s, so it's ticked no longer.", FM.NAME, words))
        ns.routeMode.Update()
    end
end

-- What may be done: each zone being worked, then each you ticked for later, with what's left there for you.
-- -> { { zone, name, left, take } }. The later ones by the Zones list's own rule (N.ZoneWork, N.SpentZones), on what Auto
-- counted there: quests of yours that only wait for their zone's turn, and those to take.
function FM.Watched()
    local N, W, out, later, rows = ns.nav, ns.whereNext, {}, {}, {}
    local new = FM.TakesNew()
    for _, z in ipairs(S().zones or {}) do
        out[#out + 1] = { zone = z.zone, name = z.name, left = FM.left[z.zone] or 0, take = new and W.byUi[z.zone] and W.Take(W.byUi[z.zone]) or 0 }
    end
    for zone, name in pairs(FM.Picks()) do
        if not FM.Zones()[zone] then
            later[zone] = true
            rows[#rows + 1] = { zone = zone, name = name, now = (FM.waits[zone] or 0) + (FM.left[zone] or 0) }
        end
    end
    local spent = {}
    for _, z in ipairs(N.SpentZones(later, (N.ZoneWork(later, rows, new and W.byUi or {}, nil, N.ZoneNameOf, N.IsCity)))) do spent[z.zone] = true end
    table.sort(rows, function(a, b) return tostring(a.name) < tostring(b.name) end)
    for _, z in ipairs(rows) do out[#out + 1] = { zone = z.zone, name = z.name, left = spent[z.zone] and 0 or 1, take = 0 } end
    return out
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
        note("your custom route is done: it goes on")
        FM.Changed("your custom route is done")
    end
    if now - (FM.loadedAt or now) < FM.LOGIN_SECS then return end
    local src = ns.quests:Source()
    local noData = not (src and src.allIds) or nil
    if noData ~= FM.noData then
        FM.noData = noData
        if noData then ns:Print(FM.NAME .. " needs Questie's quest data to choose. Your route stays as it was.") end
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
    if not FM.Leads() or FM.Settle(now) then return end
    ns.autoDungeons.Tick()
    local N = ns.nav
    local me = N:PlayerPos()
    if not FM.OnTaxi() then
        local lead = N.plan and N.plan[1] and N.plan[1].goal
        local was = FM.AreaZone()
        local zone = me and N.ZoneOf(me.map)
        ns.carried.Look()
        FM.area = FK.Area(FM.area or (was and { zone = was }), zone, lead and N.GoalZone(lead), now,
            { settle = FM.SETTLE, out = FM.OUT, carried = ns.carried.Here(zone) })
        s.area = FM.area.zone
        if FM.AreaZone() ~= was then N.RequestCollect("Auto: you're in " .. tostring(N.ZoneNameOf(FM.area.zone))) end
    end
    if ns.autoDungeons.holds and ns.autoDungeons.Going() then FM.none = {} return end   -- (on your way to a dungeon: the zone you left waits as it is)
    if FM.counting then return end   -- (the steps are being gathered: not counted yet)
    FM.none = FM.none or {}
    local W = ns.whereNext
    if W.scanning or W.recounting or W.forLevel ~= FM.Level() then W.ByZone() return end
    for _, z in ipairs(FM.Watched()) do
        local verdict
        verdict, FM.none[z.zone] = FK.Done(z.left, z.take, FM.none[z.zone], now, FM.gen,
            { looks = FM.LOOKS, secs = FM.DONE_SECS, stuck = FM.STUCK_SECS })
        if verdict == "stuck" and ns.quests:FreeSlots() == 0 then
            -- (Another zone's quests wouldn't fit either: it says so once, and stays.)
            if not FM.full then
                FM.full = true
                note("your quest log is full: " .. z.name .. "'s quests can't be taken")
                ns:Print(FM.NAME .. ": your quest log is full, so " .. z.name .. "'s quests can't be taken. Flow Quest Log says which are safe to drop.")
            end
        elseif verdict then
            FM.none[z.zone], FM.full = nil, nil
            s.stuck = s.stuck or {}
            s.stuck[z.zone] = { level = FM.Level(), done = verdict == "done" or nil }
            local held = FM.HeldWords(z.zone)   -- (said here, once: it goes on without them)
            return FM.Leave(z.zone, verdict == "done" and (z.name .. " is done for now" .. (held and " (" .. held .. ")" or "")) or ("nothing in " .. z.name .. " can be done now"), "a zone done")
        elseif FM.none[z.zone] and now - (FM.asked or 0) >= 3 then
            FM.asked = now
            if W.stale then W.Recount() end
            N.RequestCollect("Auto: is this zone done?")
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
        -- What you put first on your own route isn't this route's: put away, and back when Auto ends.
        s.pick = ns.picks.Away()
    end
    if s.on ~= true then   -- (what's here first)
        s.zones, s.stuck, s.pin, s.area, FM.area, FM.batch = {}, {}, nil, nil, nil, nil
        s.kept, FM.asking = nil, nil
    end
    s.on, s.custom = true, nil
    FM.nothing, FM.noData, FM.wants = nil, nil, nil
    yours(s)
    note("ticked by you")
    ns:Print(FM.NAME .. " is on: Flow picks the zone worth doing at your level and stays there until it's done. Your own zones, runs and custom route wait as they are.")
    if FM.Down() then ns:Print(FM.Waits() .. ".") end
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
    s.on, s.custom, s.zones, s.pin, s.kept = nil, nil, {}, nil, nil
    FM.wants, FM.batch, FM.ranOut, FM.asking = nil, nil, nil, nil
    pickBack(s)
    yours(s)
    note("turned off by you")
    if quiet ~= true then ns:Print(FM.NAME .. " is off: your own zones, dungeon runs and route are back.") end
    FM.Changed("off")
end
function FM.Toggle()
    if FM.Lit() then FM.Stop() else FM.Start() end
end
-- Something else leads. Ticked all the same, a click makes Auto lead again.
function FM.CanLead()
    local s = S()
    local _, key = ns.routeMode.On()
    return (ns.profFocus and ns.profFocus.On()) or customLeads(s) or (key ~= nil and key ~= "focus")
end
-- "Skip Arathi Highlands": that very zone. One being worked: Auto looks for another, after the area you're finishing when there is one.
-- (26.53.298) Any other, as the one being finished first: you leave it now for the one being worked. Its quests wait; nothing is dropped.
function FM.Skip(zone)
    local s, picks = S(), FM.Picks()
    local z
    for _, e in ipairs(s.zones or {}) do if e.zone == zone or zone == nil then z = z or e end end
    local worked = z ~= nil
    if not worked and zone ~= nil then z = { zone = zone, name = tostring(ns.nav.ZoneNameOf(zone)) } end
    if not z then return end
    s.skip, s.skipTicked = s.skip or {}, s.skipTicked or {}
    s.skip[z.zone], s.skipTicked[z.zone] = z.name, picks[z.zone] ~= nil or nil   -- (ticked by you: bringing it back ticks it again)
    yours(s)
    if worked then return FM.Leave(z.zone, z.name .. " skipped", "a zone skipped") end
    picks[z.zone] = nil
    if not next(picks) then s.pin = nil end
    note(z.name .. " skipped")
    ns:Print(string.format("%s: %s skipped. On with %s.", FM.NAME, z.name, FM.Names()))
    FM.Changed("a zone skipped")
end
-- "Bring back Arathi Highlands": it may be picked again, and Auto looks where to go now. One you had ticked is ticked again; so is any
-- while you have zones of your own ticked, for it goes only by those.
function FM.BringBack(zone)
    local s = S()
    local name = s.skip and s.skip[zone]
    if not name then return end
    if next(FM.Picks()) or (s.skipTicked and s.skipTicked[zone]) then
        FM.nothing = nil   -- (it had no zone to go to: it looks at once)
        FM.SetPick(zone, true, name)
        ns:Print(string.format("%s: %s is back, one of your zones again.", FM.NAME, name))
        return
    end
    FM.Unskip(zone)
    FM.Choose(name .. " is back", zone)
end
-- Your ticks (26.53.216). "Why can't I just tell it, I want to do Arathi Highlands, I want to do Stranglethorn Vale ... and it can
-- just guide me through those." Each click is kept at once; the zone is chosen once, when you've stopped ticking (FM.Settle).
local function picksChange(fn)
    local s, picks, had = S(), FM.Picks(), {}
    if s.on ~= true then return end
    for zone in pairs(picks) do had[zone] = true end
    FM.batch = FM.batch or { had = had }
    FM.batch.at, FM.batch.free = GetTime(), nil
    picks = fn(picks, s) or picks
    s.pin = next(picks) and picks or nil
    yours(s)
    ns.nav.ByHand()
    ns.routeMode.Update()
end
local function wanted(s, zone)   -- (you ask for it: no longer one you said no to, or one that was done)
    if s.skip then s.skip[zone] = nil end
    if s.skipTicked then s.skipTicked[zone] = nil end
    if s.stuck then s.stuck[zone] = nil end
end
-- The ticks you had when you let Flow pick, less those you skipped or that have nothing for you now: { [zone] = name }.
function FM.Kept()
    local out, skips = {}, FM.Skips()
    for zone, name in pairs(S().kept or {}) do if not skips[zone] then out[zone] = name end end
    return out
end
-- (While Flow picks, a zone ticked is the other choice: your ticks of before are there again, and this one.)
function FM.SetPick(zone, on, name)
    picksChange(function(picks, s)
        if on then
            if not FM.Mine() then for z, n in pairs(FM.Kept()) do picks[z] = n end end
            wanted(s, zone)
            s.kept = nil
        elseif s.kept then s.kept[zone] = nil end
        local had = next(picks) ~= nil
        picks[zone] = on and (name or tostring(ns.nav.ZoneNameOf(zone))) or nil
        -- (Your last tick taken off in the menu: you're about to tick another.)
        FM.asking = had and not next(picks) and ns.menu.IsUp() and GetTime() or (not next(picks) and FM.asking or nil)
        note((on and "ticked by you: " or "unticked by you: ") .. (name or tostring(ns.nav.ZoneNameOf(zone))))
    end)
end
-- Exactly these: { [zone] = true }. None: Flow picks.
function FM.SetPicks(set)
    if not next(set) then return FM.LetFlow() end
    picksChange(function(_, s)
        local picks = {}
        s.kept, FM.asking = nil, nil
        for zone in pairs(set) do wanted(s, zone); picks[zone] = tostring(ns.nav.ZoneNameOf(zone)) end
        note("ticked by you: " .. ns.nav.ZoneNames(picks))
        return picks
    end)
end
-- "Let Auto manage zones" ticked. The zone being worked stays until it's done, and your ticks are kept for when it's off again.
function FM.LetFlow()
    if not FM.Mine() then return end
    picksChange(function(picks, s)
        local kept = {}
        for zone, name in pairs(picks) do kept[zone] = name end
        for zone in pairs(s.skipTicked or {}) do kept[zone] = s.skip and s.skip[zone] end   -- (brought back later it's Flow's to pick, and yours here)
        s.kept, s.skipTicked, FM.asking = next(kept) and kept or nil, nil, nil
        note("you let Flow pick")
        return {}
    end)
    if FM.batch then FM.batch.free = true end
end
-- The same tick taken off: only the zones you tick, first those you had ticked before. None: it asks for one, and the route goes on where it is.
function FM.OnlyMine()
    if FM.Mine() then return end
    picksChange(function(_, s)
        local picks = FM.Kept()
        s.kept, FM.asking = nil, not next(picks) and GetTime() or nil
        note("only the zones you tick: " .. ns.nav.ZoneNames(picks))
        return picks
    end)
end
-- Will what you ticked just now move you, once you've stopped? (The one being worked goes on when it's still ticked, unless
-- you ticked the one you're in.)
function FM.Moves()
    local b, picks, first = FM.batch, FM.Picks(), (S().zones or {})[1]
    if not (b and first) then return false end
    if next(picks) then return not picks[first.zone] or (first.zone ~= FM.Here() and picks[FM.Here() or 0] ~= nil) end
    return b.had[first.zone] == true and not b.free
end
-- After your last tick, with the menu closed: one choice for all of them. -> true while that's still going on
function FM.Settle(now)
    local b, picks, first = FM.batch, FM.Picks(), (S().zones or {})[1]
    if b and (now - b.at < FM.PICK_SECS or ns.menu.IsUp()) then return true end
    local moves, changed = FM.Moves(), false
    FM.batch = nil
    if b then
        for zone in pairs(b.had) do changed = changed or picks[zone] == nil end
        for zone in pairs(picks) do changed = changed or not b.had[zone] end
    end
    -- (A /reload right after a tick: the zone being worked isn't one of yours.)
    if moves or (next(picks) and (changed or not picks[first.zone])) then FM.Choose("your zones") return true end
    return false
end
function FM.Unskip(zone)
    local s = S()
    if s.skip then s.skip[zone] = nil end
    if s.skipTicked then s.skipTicked[zone] = nil end
    if FM.nothing then FM.nothing = nil end
    yours(s)
end

-- A step you pick goes first, then Auto goes on. One that joins a custom route makes that one lead (FM.CustomAdded).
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
    ns:Print("Your custom route leads now. " .. FM.NAME .. " waits, and goes on when you clear it or pick another order.")
    FM.Changed("your custom route leads")
end

-------------------------------------------------------------------------------
-- What it says
-------------------------------------------------------------------------------
function FM.Title()
    local s = S()
    local z = s.zones and s.zones[1]
    if not z then return FM.NAME end
    if FM.wants then return FM.NAME .. ": " .. FM.wants.why .. ", looking for the next zone" end
    local run = ns.autoDungeons.holds and ns.autoDungeons.Going()
    if run then return string.format("%s: %s first, then %s", FM.NAME, tostring(run.name), FM.Names()) end
    if FM.split and not FM.Zones()[FM.split.zone] then
        return string.format("%s: %s first (%s), then %s", FM.NAME, tostring(ns.nav.ZoneNameOf(FM.split.zone)), plural(FM.split.n, "quest", "quests"), FM.Names())
    end
    local n, low = 0, 0
    for _, e in ipairs(s.zones) do n, low = n + (FM.left[e.zone] or 0), low + FM.LowLeft(e.zone) end
    local held
    for _, e in ipairs(n == 0 and s.zones or {}) do held = held or FM.HeldWords(e.zone) end
    if n == 0 then n = z.now or 0 end
    local after, count = #FM.After(), plural(n - low, "quest", "quests") .. " at your level"
    if low > 0 then count = (n > low and count .. " and " or "") .. plural(low, "low-level one", "low-level ones") end
    return string.format("%s: %s, %s%s", FM.NAME, FM.Names(), held or count, after > 0 and (", then " .. plural(after, "more zone", "more zones")) or "")
end
-- The zones you ticked that come after the ones being worked, by name.
function FM.After()
    local names = {}
    for zone, name in pairs(FM.Picks()) do if not FM.Zones()[zone] then names[#names + 1] = tostring(name) end end
    table.sort(names)
    return names
end

-- Who picks the zones, in the words of the menu's tick, and which it is now: "Auto manages zones: Arathi Highlands now",
-- "Only the zones you tick: ...". FM.NowWords: the second half, and true when a zone is being worked with nothing about to change.
FM.MANAGES, FM.YOURS = FM.NAME .. " manages zones", "Only the zones you tick"
function FM.NowWords()
    local first = (S().zones or {})[1]
    if FM.Mine() and not next(FM.Picks()) then return "tick a zone" .. (first and " (" .. FM.Names() .. " goes on until you do)" or "") end
    if not first then return "choosing one..." end
    if FM.Moves() then return "it starts " .. (ns.menu.IsUp() and "when you close this menu" or "in a moment") end
    if FM.wants then return "looking for the next one..." end
    return FM.Names() .. " now", true
end
function FM.PickLine() return (FM.Mine() and FM.YOURS or FM.MANAGES) .. ": " .. (FM.NowWords()) end
function FM.Short()
    local run = ns.autoDungeons.holds and ns.autoDungeons.Going()
    if run then return FM.NAME .. ": " .. tostring(run.name) .. " first" end
    if FM.split and not FM.Zones()[FM.split.zone] then return FM.NAME .. ": " .. tostring(ns.nav.ZoneNameOf(FM.split.zone)) .. " first" end
    return FM.NAME .. ": " .. FM.Names(1)
end
function FM.Empty()
    if FM.wants then return FM.Title() .. "..." end
    return "Nothing left to do in " .. FM.Names() .. ": " .. FM.NAME .. " looks for the next zone in a moment."
end
-- Why a step is on the route (WhyHere.lua). What a quest is needed for is said there, by the same function for every route.
function FM.Why(g)
    local how, N = FM.how[g.key], ns.nav
    if how == "zone" then
        local zone = placeOf(g, context())
        return string.format("%s is %s: %s.", tostring(N.ZoneNameOf(zone)), FM.Picks()[zone] and "one of the zones you ticked" or "the zone " .. FM.NAME .. " picked", tostring((S().zones[1] or {}).why))
    end
    if how == "area" then return string.format("You're in %s, and %s finishes what you can do here before you leave.", tostring(N.ZoneNameOf(FM.AreaZone())), FM.NAME) end
    if how == "come" then
        local mind = ns.autoDungeons.State().mind
        return string.format("It's for %s, the dungeon %s has in mind, and who gives it is where you are.", tostring(mind and mind.name or "a dungeon"), FM.NAME)
    end
    if how == "way" then return string.format("It's handed in when your way goes past it: %s makes no trip for it.", FM.NAME) end
    if how == "errand" then return string.format("It's close to your way: %s makes no trip for an errand.", FM.NAME) end
    return nil
end
-- A quest of your log Auto leaves off the route: why, in words, and true when nothing needs it.
function FM.Parked(id)
    local a = FM.aside[id]
    local on = FM.Names()
    if not a then
        return FM.all ~= nil and FM.riding(id) and "handed in when your way goes past it" or nil
    end
    local where = a.zone and tostring(ns.nav.ZoneNameOf(a.zone))
    local cont = ns.crossings.NAMES[a.cont]
    if a.finished then return cont and ("handed in when you're next in " .. cont) or "handed in when you're next there" end
    local AD = ns.autoDungeons
    if a.why == "come" then return string.format("parked: for %s, the dungeon %s has in mind", tostring((AD.State().mind or {}).name), FM.NAME) end
    if a.why == "run" then return AD.On() and string.format("parked: for a dungeon %s doesn't have in mind now", FM.NAME) or "parked: for a dungeon you haven't ticked" end
    if a.why == "low" then
        if AD.Role(id) then return string.format("parked: it opens a quest for %s", tostring((AD.State().mind or {}).name)) end
        if a.purpose then return string.format("parked: %s, and %s is on %s", QP.Short(a.purpose), FM.NAME, on) end
        if FM.Took(id) then return string.format("parked: low-level%s, and %s is on %s", where and (", in " .. where) or "", FM.NAME, on) end
        return string.format("level %s, %d levels under you, and nothing needs it", tostring(a.level), (FM.Level()) - (a.level or 0)), true
    end
    if where and FM.Picks()[a.zone] then return string.format("parked: %s comes after %s", where, on) end
    return string.format("parked: %s%s is on %s", where and ("it's in " .. where .. ", and ") or "", FM.NAME, on)
end
function FM.riding(id) return FM.how[id .. ":done"] == "way" end
-- Why a quest given here isn't on the route (OffRoute.lua), or nil: not for Auto's reasons. And "low" when it's your Low-level quests
-- tick that would change it. (A zone counts by who gives the quest too: a delivery may be filed under where it goes.)
FM.LOW_OFF = "it's low-level for you, and Low-level quests is off"
function FM.Refuses(id)
    local src, ZQ, AD = ns.quests:Source(), ns.zoneQuests, ns.autoDungeons
    local q = src and src.get and src.get(id)
    if type(q) == "table" then
        if AD.Role(id) then   -- (for the dungeon in mind: taken from a giver where you are)
            if not AD.Takes(id) then return AD.Role(id) == "own" and AD.NotNow(id) or nil end
            local ui = q.starter and ZQ.UiOf(q.starter.zoneId or 0)
            local zone = ui and ns.nav.ZoneOf(ui)
            if zone and (FM.Zones()[zone] or zone == FM.AreaZone() or zone == FM.Here() or ns.nav.IsCity(zone)) then return nil end
        end
        for _, area in ipairs({ q.zoneId or 0, q.starter and q.starter.zoneId or 0 }) do
            local ui = area > 0 and ZQ.UiOf(area)
            if ui and FM.Zones()[ns.nav.ZoneOf(ui)] then
                -- (One for a dungeon you haven't ticked: that's why, and it's said as on any route.)
                if not FM.TakesLow() and FM.LowOne(id, q.level) and not ns.dungeons:Unpicked(id) then return FM.LOW_OFF, "low" end
                return nil
            end
        end
    end
    return FM.NAME .. " takes new quests only in " .. FM.Names()
end

FM.TIP = "Flow picks the zones and quests worth doing at your level, finishes one place before the next, and hands in on the way. "
    .. "Your own zones wait, and come back when you turn it off."
-- (26.53.307: how it differs from Shortest, for the tick at the top of the Zones menu.)
FM.VS = FM.NAME .. " finishes one zone before the next and leaves quests that aren't worth it. Shortest goes by distance through everything in the zones you ticked."
function FM.Tip()
    local s, out = S(), { FM.Title() }
    for _, z in ipairs(s.zones or {}) do out[#out + 1] = z.name .. ": " .. tostring(z.why) .. "." end
    local after = FM.After()
    out[#out + 1] = (FM.Mine() and FM.YOURS or FM.MANAGES) .. (after[1] and ". After this: " .. table.concat(after, ", ") or "") .. "."
    if FM.split then out[#out + 1] = string.format("In %s now: the route doesn't leave while there's something to do here.", tostring(ns.nav.ZoneNameOf(FM.split.zone))) end
    for _, l in ipairs(FM.HeldLines()) do out[#out + 1] = l.text .. "." end
    local dungeon = ns.autoDungeons.Line()
    if dungeon then out[#out + 1] = dungeon .. "." end
    local parked, drop = FM.Counts()
    if parked + drop > 0 then
        out[#out + 1] = string.format("In your quest log: %d parked%s. Flow Quest Log says why.", parked, drop > 0 and string.format(", %d nothing needs", drop) or "")
    end
    out[#out + 1] = "Click: who picks the zones, skip one, or turn it off."
    return out
end
function FM.Counts()
    local parked, drop = 0, 0
    for id, a in pairs(FM.aside) do
        if ns.quests:InLog(id) and not a.finished then
            if select(2, FM.Parked(id)) then drop = drop + 1 else parked = parked + 1 end
        end
    end
    return parked, drop
end

-- The zones menus (Nav.lua, N.ZoneMenuItems; 26.53.228). "I'd almost want none selected and then just have this one option at the top
-- ... if the user checks this option, it just disables all of them and says being managed by Flow." The menu stays open at a click, so
-- every row is there from the start and says itself whether it shows now (gone).
local function shows(it, refresh)
    it.refresh = refresh
    refresh(it)
    return it
end
-- Auto's own switch, at the top while it doesn't lead. (leads: while it's on it's what the folded Zones row of the Flow menu says, not a
-- tick to count: Menu.SectionState.) Once it leads, the tick for the zones stands there instead (FM.ZONES), and its way out is FM.OffItem.
function FM.TopItem()
    return shows({ text = ns.theme:ModeText("auto", FM.ROW), stay = true, autoRow = true, leads = true, state = FM.NAME, func = FM.Toggle }, function(it)
        it.gone = ns.routeMode.Zoned() ~= nil or nil
        it.checked = FM.Lit()
        it.tipLines = { FM.ROW, FM.VS, "Your own zones wait, and come back when you turn it off." }
        if S().on and not it.checked then it.tipLines[4] = "Click: " .. FM.NAME .. " leads again." end
    end)
end
-- (26.53.310) "Let Auto manage zones": the one tick at the top while Auto leads. "Under each, like zones, dungeons, we have a toggle that says
-- let auto manage, and then it just kind of shows it all disabled. The user can go through and click on one of them, and if they do, it
-- unchecks that." What a list needs for it is a part like this one (Menu.AutoTick, Menu.AutoDim); the zone rows are N.ZoneMenuItems'.
FM.ZONES = { what = "zones",
    shows = function() return ns.routeMode.Zoned() ~= nil end,
    on = function() return not FM.Mine() end,
    set = function(on) if on then FM.LetFlow() else FM.OnlyMine() end end,
    now = function(zone) return (ns.routeMode.Ask("zones") or {})[zone] end,
    tip = function()
        local out = { "Let " .. FM.NAME .. " manage zones", "Ticked: " .. FM.NAME .. " goes to the zone worth most at your level, then the next. Your ticks are kept.",
            "Not ticked: " .. FM.NAME .. " stays in the zones you tick, one at a time. When they're done this is ticked again.",
            FM.NAME .. " itself is on either way. \"Turn " .. FM.NAME .. " off\" is at the end of the list." }
        if FM.On() then out[5] = "Now " .. tostring(S().zones[1].name) .. ": " .. tostring(S().zones[1].why) .. "." end
        return out
    end }
-- The way out of Auto, at the end of the list: only while the switch at the top isn't there.
FM.OFF_TIP = "Your own zones, dungeon runs and route are back."
function FM.OffItem()
    return shows({ text = "Turn " .. FM.NAME .. " off", stay = true, autoOff = true, func = function() FM.Stop() end, tip = FM.OFF_TIP }, function(it)
        it.gone = ns.routeMode.Zoned() == nil or nil
    end)
end
-- Under it only what nothing else in the list says: tick a zone, it's choosing, it starts when the menu closes, or what Auto waits for.
-- (The zone of now has its sign in the list.)
function FM.LineItem()
    return shows({ label = true, whoPicks = true, indent = true }, function(it)
        local words, settled = FM.Waits(), false
        if ns.routeMode.Zoned() then words, settled = FM.NowWords() end
        it.gone = S().on ~= true or settled or not words or nil
        words = tostring(words or ""):gsub("^%l", string.upper)
        it.text = (words:find("^Tick a zone") and "|cffffd200" or "|cff999999") .. words .. "|r"
    end)
end
-- What a click on a zone does, for its tooltip.
function FM.ZoneTip(zone)
    if FM.Mine() then
        return FM.Picks()[zone] and "Ticked: one of the zones " .. FM.NAME .. " stays in." or "Not ticked: " .. FM.NAME .. " doesn't go there."
    end
    local with = {}
    for z, name in pairs(FM.Kept()) do if z ~= zone then with[#with + 1] = tostring(name) end end
    table.sort(with)
    return FM.MANAGES .. " now. Click: only the zones you tick, with this one ticked" .. (with[1] and ", and " .. table.concat(with, ", ") .. " as before" or "") .. "."
end
FM.BACK_MAX = 2   -- (more skipped zones than this are in a pull-out)
-- Its own menu's list of zones: the Flow menu's, so there's one list with one set of ticks.
function FM.ZoneItems()
    local items = { { title = true, text = "Zones" } }
    for _, it in ipairs(ns.nav.ZoneMenuItems()) do items[#items + 1] = it end
    return items
end
-- (26.53.297) "When I go there it says not Arathi Highlands. Pick another. What does that mean?" First what it's doing now and who chose
-- that, then what a click does, with where it would take you. (26.53.298) It may be on two in words: finishing the area you're in before the
-- zone it works ("Auto: Arathi Highlands first (2 quests), then Stranglethorn Vale"). Each has its line here, and a Skip of its own.
-- `finish`: the area; `after`: the area that comes before this one.
function FM.NowLines()
    local s, out, area = S(), {}, FM.split and not FM.Zones()[FM.split.zone] and FM.split.zone or nil
    if not FM.On() then return { { text = FM.Waits() or "Now: choosing your zone..." } } end
    if FM.wants then return { { text = "Now: looking for the next zone..." } } end
    if area then
        out[1] = { zone = area, name = tostring(ns.nav.ZoneNameOf(area)), finish = true,
            tip = "You're in it, so it's finished before the route leaves." }
        out[1].text = string.format("Now: finishing %s (%s)", out[1].name, plural(FM.split.n, "quest", "quests"))
    end
    for i, z in ipairs(s.zones) do
        out[#out + 1] = { zone = z.zone, name = tostring(z.name), after = area and out[1].name or nil, tip = z.why and z.why .. "." or nil,
            text = (i > 1 and "And: " or area and "Next: " or "Now: ") .. tostring(z.name) .. (FM.Picks()[z.zone] and " (you ticked it)" or " (" .. FM.NAME .. "'s pick)") }
    end
    return out
end
function FM.MenuItems()
    local items = { { title = true, text = FM.NAME } }
    local function add(text, func, tip, more)
        local it = { text = text, func = func, tip = tip }
        for k, v in pairs(more or {}) do it[k] = v end
        items[#items + 1] = it
    end
    local lines = FM.NowLines()
    local AD, run = ns.autoDungeons, ns.autoDungeons.Going()
    if run then add("Now: " .. AD.Line(), nil, "Its quests, then its entrance. " .. FM.Names() .. " goes on afterwards.", { label = true, dungeonLine = true }) end
    for _, l in ipairs(lines) do add(run and l.text:gsub("^Now: ", "Then: ", 1) or l.text, nil, l.tip, { label = true, now = true }) end
    if not run and FM.On() and AD.Line() then add(AD.Line(), nil, tostring(AD.State().mind.why) .. ". " .. FM.NAME .. " asks you when it's worth going.", { label = true, dungeonLine = true }) end
    for _, l in ipairs(FM.On() and FM.HeldLines() or {}) do add(l.text, nil, l.tip, { label = true, heldZone = l.zone }) end
    items[#items + 1] = { rule = true }
    if run then
        add("Skip " .. tostring(run.name), function() AD.Refuse(run) end, string.format("Its quests wait, none is dropped, and %s goes on with %s. It isn't asked about again until level %d.",
            FM.NAME, FM.Names(), FM.Level() + AD.AGAIN), { skipRun = run.key })
    end
    for _, l in ipairs(lines) do
        if l.zone then
            local function words(it)
                local to = FM.Next(l.zone)
                local stays = to ~= nil and to == l.after   -- (without this one it would go on where you are)
                it.text = "Skip " .. l.name .. (to and not stays and "  |cff888888next: " .. to .. "|r" or "")
                local go = l.finish and "Leave now" .. (to and ", on to " .. to or "") .. ". Its quests wait, none is dropped."
                    or stays and FM.NAME .. " stays in " .. to .. "."
                    or l.after and "First " .. l.after .. " is finished, then " .. (to and to .. " instead." or "another zone: " .. FM.NAME .. " picks it.")
                    or to and "On to " .. to .. "." or FM.NAME .. " picks the next."
                it.tip = go .. " " .. l.name .. " isn't picked again until you bring it back, in this menu."
            end
            add("", function() FM.Skip(l.zone) end, nil, { skipZone = l.zone, refresh = words })
            words(items[#items])
        end
    end
    local back = {}
    for zone, name in pairs(S().on and S().skip or {}) do   -- (also with every zone skipped: it can do nothing then, and this is the way out)
        back[#back + 1] = { text = tostring(name), backZone = zone, func = function() FM.BringBack(zone) end, tip = "You skipped it. " .. FM.NAME .. " may pick it again." }
    end
    table.sort(back, function(a, b) return a.text < b.text end)
    if #back > FM.BACK_MAX then items[#items + 1] = { section = true, entry = true, text = "Bring back", sub = back }
    else for _, it in ipairs(back) do it.text = "Bring back " .. it.text; items[#items + 1] = it end end
    FM.LookAhead()
    if FM.On() then
        if not items[#items].rule then items[#items + 1] = { rule = true } end
        add("Choose zones", function() C_Timer.After(0.05, function() ns.menu:Open(FM.ZoneItems()) end) end,
            "Let " .. FM.NAME .. " manage zones, or tick the ones it stays in.", { opens = true })
        add("Choose dungeons", function() C_Timer.After(0.05, function() ns.menu:Open(ns.dungeons:MenuItems()) end) end,
            "Let " .. FM.NAME .. " manage dungeons, or tick the ones you want.", { opens = true })
        add("What's parked, and why", function() ns.questHere.ShowAll() end,
            "Flow Quest Log: every quest you have, with why it waits or that nothing needs it.")
    end
    add("Turn " .. FM.NAME .. " off", FM.Stop, FM.OFF_TIP)
    return items
end
-- The Flow menu's row, the first of the three under Order (Menu.lua).
function FM.Rows()
    local waits = FM.Waits()
    local z = FM.On() and S().zones[1]
    local row = { text = ns.theme:ModeText("auto", FM.NAME), radio = true, checked = ns.routeMode.Order() == "auto", focusMode = true, func = function() ns.routeMode.Choose("auto") end,
        tipLines = { FM.NAME, FM.TIP, waits and (waits .. ".") or z and (FM.Title() .. ": " .. tostring(z.why) .. ".") or nil } }
    if waits and FM.CanLead() then row.tipLines[#row.tipLines + 1] = "Click: " .. FM.NAME .. " leads again." end
    return { row }
end

-- (26.53.228) An error in it never leaves you without a route: three in twenty minutes, and your own order and zones lead again. They were
-- never written over, so there's nothing to put back but to ask for the steps again.
ns:Register("fallBack", "auto", {
    words = FM.NAME .. " had an error, so your own route and zones are back. /reload tries it again.",
    back = { { "your own route", function() FM.Changed("an error") end, fight = true } },
    stands = function() return S().on == true end,
    many = 3, soon = 1200,
})
-- What the route asks of it, each through there. An error: the answer that changes nothing.
local function safely(fn, otherwise)
    return function(...)
        local ok, a = ns.fallBack.Run("auto", fn, ...)
        if ok then return a end
        return otherwise and otherwise(...) or nil
    end
end

ns:Register("routeMode", "focus", {
    order = 20, word = FM.NAME, everyday = true, on = FM.On, zones = FM.Zones, pick = FM.TakePick,
    filter = safely(function(list) return FM.Filter(list) end, function(list) return list end),
    objective = "auto", start = function() FM.Start() end, started = function() return S().on == true end, lit = FM.Lit, choosing = FM.Choosing,
    ended = FM.NAME .. " is off, and your own zones are back.", color = function() return ns.theme:ModeColor("auto") end,
    runs = safely(function() return ns.autoDungeons.Rec() end), setRun = function(key, on) ns.autoDungeons.SetRun(key, on) end,
    yourTicks = true, zonesFirst = true, yourRuns = true, whyHow = "click " .. FM.NAME .. " under the Flow Tracker",
    area = safely(function(...) return FM.Area(...) end), stays = FM.Stays, keeps = FM.Keeps, parked = FM.Parked, took = FM.Took,
    lowLast = function(id, level) return FM.TakesLow() and FM.LowOne(id, level) end, customAdded = FM.CustomAdded,
    setZone = FM.SetPick, setZones = FM.SetPicks, picks = FM.Picks, doneZones = FM.DoneZones, zoneLine = FM.PickLine,
    flowPicks = function() return not FM.Mine() end, zoneTip = FM.ZoneTip,
    aside = function() if type(FM.all) == "table" then return FM.all, FM.NAME end end,
    asideBy = function(words) if words == FM.NAME then return FM.NAME, "turn it off" end end,
    last = safely(function(shown, blocked) return FM.Held(shown, blocked) end, function(shown) return shown end),
    title = FM.Title, short = FM.Short, empty = FM.Empty, refuses = FM.Refuses, why = FM.Why, menu = FM.MenuItems, tip = FM.Tip,
    stop = FM.Stop, row = true,
    idle = FM.Waits, choice = function() return "focus" .. tostring(S().n or 0) end,
})

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function FM.Lines()
    local s, N = S(), ns.nav
    local out = { "auto: " .. (s.on and (FM.Waits() or FM.Title()) or "off") }
    local function add(...) out[#out + 1] = "  " .. string.format(...) end
    if s.on then
        for _, z in ipairs(s.zones or {}) do add("working %s: %s", tostring(z.name), tostring(z.why)) end
        local yourZones = {}
        for zone, name in pairs(FM.Picks()) do
            yourZones[#yourZones + 1] = string.format("%s (%d of your quests wait, %d to take)", tostring(name), FM.waits[zone] or 0, ns.whereNext.Take(ns.whereNext.byUi[zone]))
        end
        table.sort(yourZones)
        add("who picks: %s%s%s", FM.PickLine(), yourZones[1] and ("; yours: " .. table.concat(yourZones, ", ")) or "",
            s.kept and "; ticked before, kept: " .. N.ZoneNames(s.kept) or "")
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
    if s.on then for _, l in ipairs(ns.autoDungeons.Lines()) do out[#out + 1] = l end end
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
ns.commands.auto = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" then FM.Start()
    elseif arg == "off" then FM.Stop()
    elseif arg == "skip" and FM.On() then FM.Skip()
    else for _, l in ipairs(FM.Lines()) do print(l) end end
end
ns.commands.focusmode = ns.commands.auto   -- (its name until 26.53.228: a macro with it goes on working)
ns:Register("help", "auto", { order = 8.5, title = FM.NAME, lines = {
    "/flow auto on - Flow picks the zone worth doing at your level, and the next when it's done (the Flow menu, Order or Zones); off turns it off",
    "/flow auto skip - not this zone: on to the next",
    "/flow zones on <zone> - with it on: only the zones you tick, this one too; /flow zones none: Auto manages zones",
    "/flow auto - who picks, the zone being worked and why, the zones it weighed, and which quests are parked",
} })

ns:OnLoad(function()
    FM.loadedAt = GetTime()
    ns.perf.Every(2, "Auto: is the zone done? (every 2 s)", function() ns.fallBack.Run("auto", FM.Tick) end, { calm = true, outside = "last" })
end)
