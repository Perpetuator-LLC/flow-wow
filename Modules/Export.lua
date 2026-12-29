-- /flow export: your character and the route Flow suggests, as lines a
-- script can read.
--
-- "Build a graph yourself of what you think my optimal path should be, and
-- as I play determine if Flow is suggesting the same path ... make it so you
-- can export quests / skills / etc so that you can read it, and export the
-- path it is currently suggesting" (0.35.196).
--
-- The lines go into the diagnostics snapshot (written at every /reload),
-- where tools\route-check.ps1 reads them, plans a route of its own over the
-- same steps, and says where the two differ and what is missing.
--
-- One line a record: E^<kind>^key=value^key=value ... (text last). The
-- fields are split by "^": the game reads "|" in a chat line as the start of
-- a colour or link code. No "^" inside a value. Kinds:
--   export  the version of this format, the game time, Flow's version
--   you     level, xp, where you are, money, bag room, hearthstone
--   opt     how the route is set (order, what it includes)
--   quest   a quest in your log;   obj  one of its objectives
--   skill   a profession and its rank
--   goal    every step Flow knows of: on the route, locked or hidden (state), its kind (step), with
--           its main spot (map and world yards) and what it waits for
--   plan    the route, in order: key, yards from the step before, total
--   flight  a flight path you know;  fm  a flight master Flow can find
--   gate    a way between maps you've learned;  ride  someone who carries you
--   improve a line of Flow Improvements
-- Nothing personal is in it but your character's name and class.

local _, ns = ...
local X = {}
ns.export = X
X.VERSION = 1
X.MAX_FM = 40   -- flight masters listed at most

-- Pure: a value as text with nothing that breaks a line or a field.
function X.Clean(v)
    if v == nil then return "" end
    if type(v) == "boolean" then return v and "1" or "0" end
    if type(v) == "number" then
        if v == math.floor(v) then return string.format("%d", v) end
        return string.format("%.1f", v)
    end
    local s = tostring(v)
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")
    s = s:gsub("[|%^\r\n]", " "):gsub("%s+", " ")
    return s
end

-- Pure: one record. fields: { { "key", value }, ... } in order; nil values
-- are left out.
function X.Line(kind, fields)
    local parts = { "E", kind }
    for _, f in ipairs(fields) do
        if f[2] ~= nil then parts[#parts + 1] = f[1] .. "=" .. X.Clean(f[2]) end
    end
    return table.concat(parts, "^")
end

-- Pure: a record back into a table (for the tests, and as the format's proof).
function X.Parse(line)
    if type(line) ~= "string" or line:sub(1, 2) ~= "E^" then return nil end
    local out, first = {}, true
    for part in line:sub(3):gmatch("[^%^]+") do
        if first then out.kind, first = part, false
        else
            local k, v = part:match("^([%w_]+)=(.*)$")
            if k then out[k] = v end
        end
    end
    return out
end

local function world(pt)
    if not pt then return nil end
    if pt.wx and pt.cont then return pt.cont, pt.wx, pt.wy end
    local N = ns.nav
    if not (N and pt.map and pt.x) then return nil end
    local ok, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    if ok and cont and wx then return cont, wx, wy end
    return nil
end

local function spot(fields, pt)
    if not pt then return end
    local cont, wx, wy = world(pt)
    fields[#fields + 1] = { "map", pt.map }
    fields[#fields + 1] = { "x", pt.x and pt.x * 100 or nil }
    fields[#fields + 1] = { "y", pt.y and pt.y * 100 or nil }
    fields[#fields + 1] = { "cont", cont }
    fields[#fields + 1] = { "wx", wx }
    fields[#fields + 1] = { "wy", wy }
end

function X.BagsFree()
    local free = 0
    local get = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    if not get then return nil end
    for bag = 0, 4 do
        local ok, n = pcall(get, bag)
        if ok and type(n) == "number" then free = free + n end
    end
    return free
end

-- Every line of the export, as it is right now.
function X.Lines()
    local out = {}
    local function add(kind, fields) out[#out + 1] = X.Line(kind, fields) end
    local N, A = ns.nav, ns.api
    add("export", { { "v", X.VERSION }, { "at", time and time() or 0 }, { "flow", ns.Version and ns.Version() or "?" } })

    -- You.
    local p = N and N:PlayerPos()
    local _, class = UnitClass("player")
    local you = {
        { "name", UnitName("player") }, { "class", class }, { "faction", UnitFactionGroup and UnitFactionGroup("player") },
        { "level", UnitLevel("player") }, { "xp", A.Safe(UnitXP and UnitXP("player")) }, { "xpmax", A.Safe(UnitXPMax and UnitXPMax("player")) },
        { "money", GetMoney and GetMoney() }, { "bagsfree", X.BagsFree() }, { "speed", N and N.TravelSpeed and N.TravelSpeed() },
        { "zone", GetZoneText and GetZoneText() }, { "hearth", GetBindLocation and GetBindLocation() },
    }
    local H = ns.hearth
    if H then
        local okC, left = pcall(H.CooldownLeft, H)
        you[#you + 1] = { "hearthleft", okC and left or nil }
        local okB, bp = pcall(H.BindPoint, H)
        if okB and bp then
            local cont, wx, wy = world(bp)
            you[#you + 1] = { "hcont", cont }; you[#you + 1] = { "hwx", wx }; you[#you + 1] = { "hwy", wy }
        end
    end
    spot(you, p)
    add("you", you)

    -- How the route is set.
    if N then
        local okK, kinds = pcall(function() return N.KindsSummary and N.KindsSummary() end)
        add("opt", {
            { "order", ns.xpValue and ns.xpValue.Mode and ns.xpValue:Mode() },
            -- (26.52.101) A custom route's kind: "first" (you put `picks` at the top, the rest is there) or "lines" (only what
            -- you picked); base: the order the rest is planned by.
            { "custom", ns.focus.State() }, { "picks", ns.picks.Choice() }, { "base", ns.xpValue:Base() },
            { "zonefirst", ns.db.nav.zoneFirst ~= false }, { "areafirst", ns.db.nav.areaFirst == true },
            { "zonesfirst", ns.db.nav.zonesFirst == true },
            { "zones", N.ZonesSel and N.ZonesSel() and N.ZoneNames and N.ZoneNames(N.ZonesSel()) or "not picked yet" },
            { "mode", ns.routeMode.Ask("title") },
            -- (26.51.21: the picked zones done for now, N.ZoneWork)
            { "zonesdone", N.zoneWork and N.ZoneNames and N.ZoneNames(N.DoneZones and N.DoneZones(N.zoneWork) or {}) or nil },
            { "trails", N.TrailsOn and N.TrailsOn() }, { "note", N.zoneNote },
            { "includes", okK and type(kinds) == "string" and kinds or nil },
        })
    end

    -- Your quest log.
    local log = ns.quests and ns.quests.LogEntries and ns.quests.LogEntries() or {}
    for _, q in ipairs(log) do
        -- (glevel, 0.35.848: the game's own level for it. "One of the three is level 35" when the quest
        -- data said 33 for both grouped quests: route-check sets the two side by side.)
        add("quest", { { "id", q.id }, { "complete", q.complete and true or false }, { "failed", q.failed and true or false }, { "n", #(q.objectives or {}) },
            { "glevel", ns.api.Safe and ns.api.Safe(q.level) or nil }, { "title", q.title } })
        local had = ns.questHeld.Of(q)
        for i, o in ipairs(q.objectives or {}) do
            add("obj", { { "had", had[i] }, { "quest", q.id }, { "i", i }, { "done", o.finished and true or false },
                { "type", o.type }, { "otype", o.objectiveType }, { "text", o.text } })
        end
    end

    -- Your professions.
    for _, pr in ipairs(A.Professions and A.Professions() or {}) do
        add("skill", { { "rank", pr.rank }, { "max", pr.max }, { "unsure", pr.unsure and true or nil }, { "name", pr.name } })
    end

    -- Every step Flow knows of.
    local planned = {}
    for i, s in ipairs(N and N.plan or {}) do planned[s.goal.key] = { i = i, point = s.point } end
    local function goals(list, state)
        for _, g in ipairs(list or {}) do
            local parts   -- (26.53.5: several steps in one, RareDrops.lua: which)
            for _, p in ipairs(g.parts or {}) do parts = (parts and (parts .. ",") or "") .. tostring(p.key) end
            local at = planned[g.key]
            local pt = (at and at.point) or (N.Spot and select(2, pcall(N.Spot, N, g))) or (g.points and g.points[1])
            if type(pt) ~= "table" then pt = g.points and g.points[1] end
            local fields = {
                { "key", g.key }, { "state", at and "route" or state }, { "stop", N.StopKind and N:StopKind(g) or g.kind },
                { "provider", g.provider }, { "level", g.level }, { "weight", g.weight },
                { "milestone", g.milestone and true or nil }, { "optional", g.optional and true or nil },
                { "cost", g.cost }, { "n", g.points and #g.points or 0 }, { "area", g.area and true or nil },
                { "deps", g.deps and #g.deps > 0 and table.concat(g.deps, ",") or nil },
                { "blocked", g.blockedBy }, { "parts", parts },
            }
            -- (0.35.812) Off the route because it's across the sea (it waits for its crossing step):
            -- route-check said "Flow has no step for it at all" for these.
            if not at and state == "off" and ns.crossings and ns.crossings.AwayOf then
                local okA, cont = pcall(ns.crossings.AwayOf, g)
                if okA and cont ~= nil then fields[#fields + 1] = { "away", cont } end
            end
            spot(fields, pt)
            -- (26.52.63) Why it's on the route, as its card says it (WhyHere.lua).
            if at then fields[#fields + 1] = { "why", (ns.whyHere.Plain(g)) }
            elseif state == "off" or state == "cut" then
                -- (26.52.84) And why it isn't, for every step off it (WhyOff.lua): code and words.
                local okW, words, code = pcall(ns.whyOff.Of, g)
                fields[#fields + 1] = { "offcode", okW and code or "none" }
                fields[#fields + 1] = { "off", okW and words or nil }
            end
            -- (26.52.95) All over its area (Spread.lua): done on the way to the steps with one place.
            local okS, wide = pcall(ns.spread.IsSpread, g, pt and pt.cont)
            fields[#fields + 1] = { "spread", okS and wide and true or nil }
            -- (26.53.38) What the quest data says to do first, whether Flow thinks it's done, and what it needs (HowTo.lua).
            fields[#fields + 1] = { "how", g.how and ns.howTo.Told(g.how) or nil }
            fields[#fields + 1] = { "text", g.text or g.title }
            add("goal", fields)
        end
    end
    if N then
        goals(N:Goals(), "off")       -- (collected, but not on the route as planned: dropped or waiting)
        goals(N.alongGoals, "way")    -- (26.53.5: got on the way, never led to)
        goals(N.blockedGoals, "locked")
        goals(N.hiddenGoals, "hidden")
        -- (26.52.84: and what your ticks, zones or a run left out: "Flow has no step for it at all" of those.)
        local cut = {}
        for _, e in ipairs(ns.whyOff.CutList(ns.whyOff.cut, N.blockedGoals, N.hiddenGoals)) do cut[#cut + 1] = e.goal end
        goals(cut, "cut")
        -- The route, in order.
        for i, s in ipairs(N.plan or {}) do
            local fields = { { "i", i }, { "key", s.goal.key }, { "leg", s.leg }, { "cum", s.cum } }
            if s.along then   -- (26.52.95: not led to until these are done; about how many are left of it then)
                fields[#fields + 1] = { "along", s.along.rest }
                fields[#fields + 1] = { "after", table.concat(s.along.after, ",") }
            end
            spot(fields, s.point)
            add("plan", fields)
        end
    end

    -- Ways to travel.
    for name, f in pairs(ns.db.flights or {}) do
        add("flight", { { "cont", f.cont }, { "wx", f.wx }, { "wy", f.wy }, { "name", name } })
    end
    -- (0.35.625) The flights the game flies without a stop, read from each flight map
    -- (FlightNet.lua): each pair once.
    for a, row in pairs(ns.db.flightHops or {}) do
        for b in pairs(row) do
            if a < b and ns.db.flights and ns.db.flights[a] then add("hop", { { "a", a }, { "b", b } }) end
        end
    end
    local S = ns.services
    if S and S.All and p then
        local okS, list = pcall(S.All, S, "flight", X.MAX_FM)
        for _, f in ipairs(okS and list or {}) do
            -- (0.35.523: learned the way the route decides it, FP.Learned. ns.db.flights
            -- is by the flight point's name, "Thunder Bluff, Mulgore", never the
            -- master's, "Tal": every one read "not known", and tools\route-check
            -- listed Thunder Bluff and Sun Rock as paths still to learn.)
            local FP = ns.flightPaths
            local okL, known = pcall(FP and FP.Learned or function() return false end, f, ns.db.flightTalked, ns.db.flights)
            local fields = { { "known", okL and known == true }, { "src", f.learned or "data" }, { "yards", f.yards } }
            spot(fields, f)
            fields[#fields + 1] = { "name", f.name }
            add("fm", fields)
        end
    end
    for _, g in ipairs(ns.db.nav and ns.db.nav.gates or {}) do
        add("gate", { { "a", g.a }, { "b", g.b }, { "cont", g.cont }, { "wx", g.wx }, { "wy", g.wy } })
    end
    if ns.rides and ns.rides.List then
        for _, r in ipairs(ns.rides.List()) do
            add("ride", { { "from", r.from }, { "to", r.to }, { "class", r.class }, { "faction", r.faction }, { "name", r.name } })
        end
    end

    -- What Flow thinks would make you stronger.
    local Adv = ns.advisor
    if Adv and Adv.Shown then
        local okA, shown = pcall(Adv.Shown, Adv)
        for _, it in ipairs(okA and shown or {}) do
            add("improve", { { "importance", it.importance }, { "goal", it.goalKey }, { "source", it.source }, { "text", it.text } })
        end
    end
    add("end", { { "lines", #out + 1 } })
    return out
end

-- /flow export: says how much there is (the lines themselves go into the
-- diagnostics); /flow export dump prints them.
ns.commands.export = function(arg)
    local ok, lines = pcall(X.Lines)
    if not ok then ns:Print("export failed: " .. tostring(lines)) return end
    if (arg or ""):lower():find("dump") then
        for _, l in ipairs(lines) do print(l) end
        return
    end
    ns:Print(string.format("export: %d lines (your quests, skills and Flow's route). They're saved with the diagnostics at your next /reload; tools\\route-check.ps1 reads them.", #lines))
end

ns:Register("help", "export", { order = 95, title = "Export for checking the route", lines = {
    "/flow export: your quests, skills and the route Flow suggests, written into the diagnostics at the next /reload.",
    "tools\\route-check.ps1 plans a route of its own over the same steps and says where the two differ.",
} })
