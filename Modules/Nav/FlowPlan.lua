-------------------------------------------------------------------------------
-- Flow - Nav/FlowPlan.lua
-- What you tick on the left of Flow Planner (26.53.132): the route's own choices, so a tick changes your route at once.
--
-- "It should be the same route I already have." Until 26.53.124 the window kept ticks of its own, made stops of them, and
-- none of it counted until "Start this plan". Now a dungeon ticked here is the run ticked in the Flow Router
-- (Dungeons.lua), a zone is one of your zones (N.SetZoneOn), which quests is the menu's own ticks (N:SetKind).
-- (26.53.265) Nothing is kept here any more: a quest added by name was in a list of this file's own (plan.quests), beside what you put
-- first and your custom route's lines. It's one of the route's own entries now (Picks.lua), or a line of a custom route of lines.
--
-- PlanList.lua is the right side, PlanMoves.lua changes the order and takes changes back, PlanView.lua is the window.
--
-- ns.db.plan = {
--   old = { runs = { [run key] = { dungeon, name } }, zones = { [zone] = name }, quests = { [id] = title } },
--                                 -- ticks from before 26.53.132 that never counted: offered, never put on by themselves
--   point (the window's place) }
-------------------------------------------------------------------------------

local _, ns = ...
local FP = {}
ns.flowPlan = FP
local NONE = {}

function FP.State()
    local st = ns.db and ns.db.plan
    return type(st) == "table" and st or {}
end

-------------------------------------------------------------------------------
-- Quests you add by name
-------------------------------------------------------------------------------
-- Is this one of them? (Asked where quests to pick up are chosen: QuestData.lua, Goals.lua, LogRoom.lua, LeanLog.lua...)
function FP.Wants(id) return ns.picks.Quests()[id] ~= nil end
function FP.WantsAny() return next(ns.picks.Quests()) ~= nil end
-- The steps of those quests, and of whatever else you only added to your route -> { [key] = true }, or nil. (N:Collect keeps them through
-- your ticks and zones, Auto and a custom route; not through "Only this quest", which is the whole route.)
function FP.Asked(list)
    if not ns.picks.Any() or ns.routeMode.Ask("whole") then return nil end
    local out, quests
    for _, e in ipairs(ns.picks.List()) do
        if e.quest and (e.free or e.alone) then quests = true end
        if e.free then for key in pairs(ns.picks.StepsOf(e, list)) do out = out or {}; out[key] = true end end
    end
    for _, g in ipairs(quests and list or NONE) do
        local id = ns.takeStep.About(g)
        if id and FP.Wants(id) then out = out or {}; out[g.key] = true end
    end
    return out
end
-- Pure: two sets of keys as one (either may be nil); neither is changed.
function FP.Both(a, b)
    if not (a and b) then return a or b end
    local out = {}
    for k, v in pairs(b) do out[k] = v end
    for k, v in pairs(a) do out[k] = v end
    return out
end
-- The steps `now` that a custom route or Auto kept, with those quests' from `before`, what they wait for and the crossing there.
function FP.Keep(now, before)
    local asked = FP.Asked(before)
    if not asked then return now end
    local N, conts = ns.nav, {}
    local me = N:PlayerPos()
    for _, g in ipairs(before) do
        local cont = asked[g.key] and me and me.cont ~= nil and N.AwayCont(g, me.cont) or nil
        if cont ~= nil then conts[cont] = true end
    end
    for _, g in ipairs(before) do if g.toCont ~= nil and conts[g.toCont] then asked[g.key] = true end end
    return ns.picks.Keep(now, before, ns.picks.WithDeps(asked, before))
end
-- Handed in, and not in your log again?
local function over(id) return not ns.quests:InLog(id) and ns.quests:IsCompleted(id) end

-------------------------------------------------------------------------------
-- The ticks. Each is undone by Undo (PlanMoves.lua).
-------------------------------------------------------------------------------
local function note(what, back) ns.planMoves.Note(what, back) end
local function onOff(name, on) return (on and "ticking " or "unticking ") .. tostring(name) end

function FP.SetKind(kind, on, name)
    local N = ns.nav
    local was = N:YourTick(kind) and true or false
    if was == on then return end
    note(onOff(name, on), function() N:SetKind(kind, was) end)
    N:SetKind(kind, on)
end
function FP.SetZone(zone, on, name)
    local N = ns.nav
    local was = N.ZoneTicked(zone) and true or false
    if was == on then return end
    local flow = ns.routeMode.AskZoned("flowPicks") == true   -- (Auto picked the zones: undone, it does again)
    note(onOff(name, on), function()
        N.SetZoneOn(zone, was)
        if flow and ns.routeMode.Zoned() then ns.routeMode.AskZoned("setZones", {}) end
    end)
    N.SetZoneOn(zone, on)
end
FP.Over = over
-- Pure: a list of entries with these quests added to it, by name. quests: { [id] = title }
function FP.WithQuests(list, quests)
    local out, ids = {}, {}
    for i, e in ipairs(list) do out[i] = e end
    for id in pairs(quests or NONE) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local has = false
        for _, e in ipairs(list) do has = has or e.quest == id end
        if not has then out[#out + 1] = { quest = id, alone = true, title = tostring(quests[id]), free = true } end
    end
    return out
end
-- Your custom route's lines as they are now -> fn() that puts them back.
local function keepLines()
    local again = ns.onlyQuest.Keep()
    if again then return again end
    local nav, lines = ns.db.nav, {}
    for i, l in ipairs(ns.focus.Lines()) do lines[i] = l end
    local sorter, base = nav.sorter, nav.baseSorter
    return function()
        if ns.onlyQuest.On() then ns.onlyQuest.Stop("other") end
        nav.focus, nav.sorter, nav.baseSorter = lines, sorter, base
        ns.nav.ByHand()
        ns.nav.Ticked("your custom route put back")
        ns.focus.UpdateBar()
        ns.theme:UpdateRoute()
    end
end
-- The line of your custom route that is this quest alone -> its number, or nil
local function lineOf(id)
    if ns.focus.State() ~= "lines" then return nil end
    for i, l in ipairs(ns.focus.Lines()) do if l.quest == id and l.alone then return i end end
    return nil
end
-- On a custom route of lines a quest joins it, or leaves it; else it's added to the route you're on (Picks.lua).
function FP.SetQuest(id, on, title)
    local PK, F = ns.picks, ns.focus
    local at, line = PK.Has({ quest = id }), lineOf(id)
    if (at ~= nil or line ~= nil) == on then return end
    local name = title or at and PK.List()[at].title or F.NameOf(id)
    if on then
        local lines = F.State() == "lines"
        note(onOff(name, on), lines and keepLines() or nil)
        if lines then F.AddQuest(id, name) else PK.Add({ quest = id, alone = true, title = name }) end
        return
    end
    note(onOff(name, on), line and keepLines() or nil)
    if at then PK.Remove(at) end
    if line then F.RemoveAt(line) end
end

-- On a custom route of quest lines a dungeon joins it, or leaves it; else it's one of your runs.
function FP.RunOn(key)
    if ns.focus.State() == "lines" then return ns.focus.HasDungeon(key) and true or false end
    return ns.dungeons:IsPrepared(key)
end
function FP.SetRun(key, on, name)
    local D, F = ns.dungeons, ns.focus
    if FP.RunOn(key) == on then return end
    local was = D:IsPrepared(key)
    if F.State() == "lines" then
        local back = keepLines()
        note(onOff(name, on), function()
            if was ~= D:IsPrepared(key) then if was then D:Prepare(key, true) else D:Unprepare(key, true) end end
            back()
        end)
        if on then F.AddDungeon(D:Run(key))
        else
            local only = ns.onlyQuest.On()   -- (your own ticks wait behind that one as they were)
            F.RemoveDungeon(key)
            if was and not only then D:Unprepare(key) end
        end
        return
    end
    -- (One added here is an entry of the route, unticked again with it; one you ticked elsewhere is a tick.)
    note(onOff(name, on), function()
        if was == D:IsPrepared(key) then return end
        if was then D:Prepare(key) else D:Unprepare(key) end
    end)
    if on then ns.picks.Add({ dungeon = key, title = name })
    else
        local at = ns.picks.Has({ dungeon = key })
        if at then ns.picks.Remove(at) end
        if D:IsPrepared(key) then D:Unprepare(key) end
    end
    D.TicksChanged()
end
function FP.RemoveLine(i)
    local line = ns.focus.Lines()[i]
    if not line then return end
    note("taking out " .. tostring(line.title or "a line"), keepLines())
    ns.focus.RemoveAt(i)
end
function FP.ClearLines()
    note("clearing your custom route", keepLines())
    ns.focus.ClearClick()
end
function FP.ToggleFocus()
    note(ns.focusMode.NAME, function() ns.focusMode.Toggle() end)
    ns.focusMode.Toggle()
end

-------------------------------------------------------------------------------
-- Plans from before 26.53.132
-------------------------------------------------------------------------------
-- Pure: a saved plan of then. -> what to do with it: { runs, zones, quests, order = { { key, title, own } } or nil }, "apply" (it was
-- running: that was your route) or "offer" (paused, or never started: it never was); nil: nothing to carry over
function FP.Carry(st)
    local w = st.want
    if type(w) ~= "table" then return nil end
    local out = { runs = w.runs or {}, zones = w.zones or {}, quests = w.quests or {} }
    if st.on and not st.paused and st.cur then
        out.order = {}
        local seen, stops = {}, { st.cur }
        for _, s in ipairs(st.stops or NONE) do stops[#stops + 1] = s end
        for _, s in ipairs(stops) do for _, j in ipairs(s.jobs or NONE) do
            if type(j.key) == "string" and (j.what == "do" or j.what == "hand" or j.what == "take") and not seen[j.key] then
                seen[j.key] = true
                out.order[#out.order + 1] = { key = j.key, title = j.title, own = true }
            end
        end end
        return out, "apply"
    end
    if not (next(out.runs) or next(out.zones) or next(out.quests)) then return nil end
    return out, "offer"
end
-- Those ticks on your route: runs beside yours, zones beside yours. (Its quests: FP.WithQuests.)
local function putOn(e)
    local nav, D = ns.db.nav, ns.dungeons
    for key, run in pairs(e.runs) do nav.dungeonRun = D.WithRun(nav.dungeonRun, key, run.dungeon, run.name) end
    if nav.zonesOn then for zone in pairs(e.zones) do nav.zonesOn[zone] = true end end   -- (not chosen yet: every zone is on)
end
-- At the load that brings this version. (Everything a plan of then kept about itself goes; its ticks don't.)
function FP.CarryOver(st, nav)
    local e, how = FP.Carry(st)
    for _, k in ipairs({ "on", "paused", "n", "startedAt", "cur", "stops", "done", "prev", "plan", "ran", "looked", "late", "took", "wait", "finished", "out", "order", "want" }) do
        st[k] = nil
    end
    local away = st.pick
    st.pick = nil
    if not e then return nil end
    if how == "offer" then st.old = e return how end
    putOn(e)
    -- (A custom route of quest lines waited for the plan: it leads again, as it would have when the plan ended.)
    if not (nav.sorter == "custom" and nav.focus and nav.focus[1]) then
        local list, seen = {}, {}
        for _, l in ipairs({ ns.picks.List(), e.order, ns.picks.Read(away or nil) }) do
            for _, p in ipairs(l) do
                local k = tostring(p.key or p.quest or p.dungeon)
                if not seen[k] then seen[k] = true; list[#list + 1] = p end
            end
        end
        ns.picks.Set(list[1] and list or nil)
    end
    FP.CarryQuests(e.quests, nav)
    ns:Print("Flow Planner is your route itself now, with nothing to start or stop. The plan you were on goes on: its dungeons, zones and quests are ticked on your route, in the plan's order. /flow plan shows it, and \"Back to ...\" there drops that order.")
    return how
end
-- The quests added by name, from the list this file had, where the route keeps what you add: lines of a custom route of lines, with
-- what waits behind "Only this quest", or entries of the route you're on.
function FP.CarryQuests(quests, nav)
    if type(nav.only) == "table" then
        nav.only.pick = ns.picks.Sorted(FP.WithQuests(ns.picks.Read(nav.only.pick or nil), quests))
        return
    end
    if nav.sorter == "custom" and nav.focus and nav.focus[1] then
        for _, e in ipairs(FP.WithQuests({}, quests)) do
            local has = false
            for _, l in ipairs(nav.focus) do has = has or l.quest == e.quest end
            if not has then nav.focus[#nav.focus + 1] = { quest = e.quest, alone = true, title = e.title } end
        end
        return
    end
    local list = FP.WithQuests(ns.picks.List(), quests)
    if #list > #ns.picks.List() then ns.picks.Set(list) end
end
ns:OnLoad(function(saved)
    saved.plan = saved.plan or {}
    if saved.plan.want then FP.CarryOver(saved.plan, saved.nav) end
    if saved.plan.quests then   -- (26.53.265: one list)
        FP.CarryQuests(saved.plan.quests, saved.nav)
        saved.plan.quests = nil
    end
end)
ns:PerCharacter("plan")

-- What of those old ticks isn't on your route yet: { runs, zones, quests }, and its names; nil: nothing.
function FP.Offer()
    local old = FP.State().old
    if type(old) ~= "table" then return nil end
    local D, N = ns.dungeons, ns.nav
    local out, names = { runs = {}, zones = {}, quests = {} }, {}
    local function add(kind, key, v, name) out[kind][key] = v; names[#names + 1] = tostring(name) end
    for key, run in pairs(old.runs or NONE) do
        local now = D:Run(key)
        if not D:IsPrepared(key) and not (now and now.finished) then add("runs", key, run, run.name) end
    end
    for zone, name in pairs(old.zones or NONE) do if not N.ZoneOn(zone) then add("zones", zone, name, name) end end
    for id, title in pairs(old.quests or NONE) do if not FP.Wants(id) and not over(id) then add("quests", id, title, title) end end
    if not names[1] then return nil end
    table.sort(names)
    return out, names
end
function FP.TakeOffer()
    local e = FP.Offer()
    if not e then return end
    local st, nav = FP.State(), ns.db.nav
    local old, rec, zones = st.old, nav.dungeonRun, {}
    for zone in pairs(e.zones) do zones[zone] = true end
    note("adding your earlier ticks", function()
        st.old, nav.dungeonRun = old, rec
        for zone in pairs(zones) do if nav.zonesOn then nav.zonesOn[zone] = nil end end
        ns.quests:MarkDirty()
        ns.nav.Ticked("your earlier ticks taken back")
    end)
    putOn(e)
    st.old = nil
    if next(e.quests) then ns.picks.Arrange(FP.WithQuests(ns.picks.List(), e.quests), "the quests of your earlier plan") end
    ns.quests:MarkDirty()
    ns.nav.Ticked("the ticks of your earlier plan")
    ns.dungeons.TicksChanged()
end
function FP.ForgetOffer()
    local st = FP.State()
    local old = st.old
    if not old then return end
    note("forgetting your earlier ticks", function() st.old = old end)
    st.old = nil
end

-------------------------------------------------------------------------------
-- From the game (LeadIns.lua, FocusMode.lua and PlanList.lua ask these too)
-------------------------------------------------------------------------------
local function spotOf(pt)
    local N = ns.nav
    if not pt then return nil end
    if pt.wx and pt.cont ~= nil then return { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map } end
    if not (pt.map and pt.x and N and N.ToWorld) then return nil end
    local ok, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont ~= nil and wx and { cont = cont, wx = wx, wy = wy, map = pt.map } or nil
end
FP.SpotOf = spotOf

-- Where you are, as a spot with its place's key; inside a dungeon, its entrance. nil: the game doesn't say.
function FP.Me()
    local N, D = ns.nav, ns.dungeons
    local ok, here = pcall(ns.questGroups.Here)
    local place = ok and here and here.zone or nil
    local p = N and N.PlayerPos and N:PlayerPos() or nil
    local inside = place and tostring(place):match("^d:(.+)$")
    if inside and D then
        local _, key = D.AreasOf(inside)
        local spot = key and spotOf(D:EntranceFor(key))
        if spot then spot.place = place return spot end
    end
    if p and p.wx and p.cont ~= nil then return { cont = p.cont, wx = p.wx, wy = p.wy, map = p.map, place = place } end
    return nil
end

-- Flow's own travel costs, in yards of running (HearthWhere.lua): on foot, flights, boats and zeppelins, travel spells.
function FP.Cost()
    local W, C, T, N = ns.hearthWhere, ns.crossings, ns.transit, ns.nav
    local speed = N.RUN_SPEED or 7
    local lands = {}
    local ok, mine = pcall(function() return ns.travelSpells.Mine() end)
    for _, s in ipairs(ok and mine or {}) do lands[#lands + 1] = spotOf({ map = s.map, x = 0.5, y = 0.5 }) end
    return W.CostFn(C.OnwardFn(), C.List(), lands, W.RIDE * speed, (T.CAST + T.LOAD) * speed)
end
-- The answers are kept while nothing about travel changed: a change of the order asks only for the new legs.
local kept, keptFor = {}, nil
local function spotKey(s) return string.format("%s:%d:%d", tostring(s.cont), math.floor(s.wx / 50), math.floor(s.wy / 50)) end
function FP.KeptCost()
    local FN = ns.flightNet
    local sig = tostring(FN and FN.gen) .. "|" .. tostring(UnitLevel("player"))
    if sig ~= keptFor then kept, keptFor = {}, sig end
    local n = 0
    for _ in pairs(kept) do n = n + 1 end
    if n > 3000 then kept = {} end
    local cost
    return function(a, b)
        local key = spotKey(a) .. ">" .. spotKey(b)
        local v = kept[key]
        if v == nil then
            cost = cost or FP.Cost()
            v = cost(a, b) or false
            kept[key] = v
        end
        return v or nil
    end
end

-------------------------------------------------------------------------------
-- What can be ticked
-------------------------------------------------------------------------------
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end
-- Pure: a run's row: "3 quests", "no quests for you", "all done".
function FP.RunWords(run)
    if run.finished then return "quests all done" end
    if run.empty or (run.count or 0) == 0 then return "no quests for you" end
    return plural(run.count, "quest", "quests")
end
-- Pure: a zone's: "4 started, 1 too hard", "2 started, 5 new", "5 new". z: PlanList.lua PL.Started's, or nil; take: to pick up there
function FP.ZoneWords(z, take)
    local n, hard = z and z.n or 0, z and z.hard or 0
    local parts = {}
    if n > 0 then parts[1] = n .. " started" end
    if hard > 0 then parts[#parts + 1] = hard .. " too hard"
    elseif (take or 0) > 0 then parts[#parts + 1] = take .. " new" end
    return #parts > 0 and table.concat(parts, ", ") or "nothing for you now"
end
-- Pure: its quests by name, for the window's foot: those you can go on with first. nil: none started.
FP.NAMES = 6
function FP.ZoneNames(z)
    if not (z and z.n > 0) then return nil end
    local by, out = { {}, {}, {} }, {}
    for _, q in ipairs(z.names) do
        local g = by[q.how == nil and 1 or q.how == "hand in" and 2 or 3]
        g[#g + 1] = q.title .. (q.how and (" (" .. q.how .. ")") or "")
    end
    for _, g in ipairs(by) do for _, s in ipairs(g) do out[#out + 1] = s end end
    local more = #out - FP.NAMES
    return "Started: " .. table.concat(out, ", ", 1, math.min(#out, FP.NAMES)) .. (more > 0 and (" and " .. more .. " more") or "") .. "."
end
-- Quests to pick up in a zone you can take now, by the last look at the quest data (WhereNext.lua). nil: not known.
function FP.ToTake(zone)
    local W = ns.whereNext
    if not W or not W.forLevel or not W.byUi then return nil end
    local z = W.byUi[zone]
    return z and W.Take(z) or 0
end
-- A run as a row of the lists.
function FP.RunRow(run)
    local on = FP.RunOn(run.key)
    return { key = run.key, name = run.name, words = FP.RunWords(run), n = run.count or 0, on = on,
        stale = on and (run.finished or nil), dungeon = run.dungeon, lo = run.lo, hi = run.hi }
end
-- The quests you added by name or put first: { { id, title, words } }, A to Z. (One handed in goes with the next look: Picks.lua PK.Look.)
function FP.Quests()
    local out, Q = {}, ns.quests
    for id, e in pairs(ns.picks.Quests()) do
        if not e.alone or not over(id) then
            out[#out + 1] = { id = id, title = tostring(e.title or ns.focus.NameOf(id)), line = not e.alone or nil,
                words = not e.alone and "its quest line" or Q:InLog(id) and "in your log" or "to pick up" }
        end
    end
    table.sort(out, function(a, b) return a.title < b.title end)
    return out
end
-- The dungeons at your level (and any you've ticked): { { key, name, words, n, on } }, those with quests first.
-- nil: not read yet, or no quest data; and which.
function FP.Dungeons()
    local D = ns.dungeons
    if not (D and D.Available and D:Available()) then return nil, "none" end
    if not D:Runs() then return nil, "reading" end
    local out, seen = {}, {}
    local function add(run)
        if not run or seen[run.key] then return end
        seen[run.key] = true
        out[#out + 1] = FP.RunRow(run)
    end
    for _, run in ipairs(D:AtLevel()) do add(run) end
    for _, key in ipairs(D:PreparedKeys()) do if not seen[key] then add(D:Run(key)) end end
    table.sort(out, function(a, b)
        if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end
        if (a.lo or 0) ~= (b.lo or 0) then return (a.lo or 0) < (b.lo or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
-- The zones with quests you've started, those you ticked and those Flow suggests: { { zone, name, n, take, words, names, on } },
-- those with most started first, one ticked with nothing left last.
function FP.Zones()
    local N, W = ns.nav, ns.whereNext
    local by, out, started = {}, {}, ns.planList.extra.started
    local function row(zone)
        if zone == nil or N.IsCity(zone) then return nil end
        local r = by[zone]
        if not r then
            r = { zone = zone, name = N.ZoneNameOf(zone), n = 0, take = FP.ToTake(zone), on = N.ZoneTicked(zone) and true or false }
            by[zone] = r
            out[#out + 1] = r
        end
        return r
    end
    for zone in pairs(started or NONE) do row(zone) end
    for _, z in ipairs(N.zoneSummary or NONE) do row(z.zone) end
    for zone in pairs(N.ZonesSel() or NONE) do row(zone) end
    for zone in pairs(N.ZonesTicked() or NONE) do row(zone) end
    for zone, z in pairs(W and W.byUi or NONE) do if z.suggested then local r = row(zone) if r then r.suggested = true end end end
    for _, r in ipairs(out) do
        local z = started and started[r.zone]
        r.n = z and z.n or 0
        r.words = started and FP.ZoneWords(z, r.take) or "..."   -- (your quest log is read when the window opens)
        r.names = (FP.ZoneNames(z) or "Nothing started there.") .. ((r.take or 0) > 0 and (" " .. plural(r.take, "new quest", "new quests") .. ".") or "")
        r.stale = r.on and started ~= nil and r.n == 0 and r.take == 0 or nil
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        if (a.take or 0) ~= (b.take or 0) then return (a.take or 0) > (b.take or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- What decides the route instead of some of these ticks, in a line; nil: they all count.
function FP.Leads()
    local F, D = ns.focus, ns.dungeons
    if ns.profFocus and ns.profFocus.On() then return "Professions mode is on: these ticks count again when you stop it." end
    if ns.focusMode.Leads() then return ns.focusMode.PickLine() .. ". New quests are taken there only." end
    if F.State() == "lines" then
        return F.idle and "Your custom route waits, so your usual route shows."
            or F.StateText() .. ". Quest kinds and zones wait. A dungeon or a quest you add joins it."
    end
    if D and D.RunOnly and D:RunOnly() then return "Your route is the dungeon run only (Flow Router, Dungeons)." end
    return nil
end
-- What the left list is made of (PlanView.lua V.Wishes).
FP.KINDS = { "quests", "newQuests", "lowQuests" }
function FP.Choices()
    local N, F = ns.nav, ns.focus
    local o = { leads = FP.Leads(), kinds = {}, lines = nil, zones = FP.Zones(), quests = FP.Quests(), zonesFirst = N.ZonesFirstOn() }
    if ns.routeMode.Zoned() then   -- (Auto's ticks: in its own words)
        o.zoneHead = ns.routeMode.AskZoned("flowPicks") and "Zones: Auto manages them" or "Zones: only the ones you tick"
        o.zoneTip = function(zone) return ns.routeMode.AskZoned("zoneTip", zone) end
    end
    for i, key in ipairs(FP.KINDS) do
        local def = ns:Get("routeKind", key)
        o.kinds[i] = { key = key, name = ns.whyHere.TickName(def.label), tip = def.tip, on = N:YourTick(key) and true or false }
    end
    if F.State() == "lines" then
        local _, _, titles = F.Sets()
        o.lines = {}
        for i in ipairs(F.Lines()) do o.lines[i] = tostring(titles[i]) end
    end
    o.dungeons, o.why = FP.Dungeons()
    o.focus = ns.focusMode.Rows()[1]
    o.focus.checked = ns.focusMode.Lit()   -- (Auto goes on choosing under what you change: the tick is for that)
    local _, names = FP.Offer()
    o.offer = names
    return o
end

-- For /flow plan why: the ticks, the route's stops with why each comes there, and what isn't on it.
function FP.Lines()
    local PL, out = ns.planList, {}
    local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
    local quests = {}
    for _, q in ipairs(FP.Quests()) do quests[#quests + 1] = q.title .. " (" .. q.id .. ")" end
    out[1] = "order: " .. PL.OrderWords() .. "; quests added by name: " .. (quests[1] and table.concat(quests, ", ") or "none")
    if FP.Leads() then out[#out + 1] = "  " .. FP.Leads() end
    local open = setmetatable({}, { __index = function() return true end })
    for _, l in ipairs(PL.Lines(PL.Now(), { open = {}, openKind = open, text = PL.StepText })) do out[#out + 1] = "  " .. (l.why and "   " or "") .. plain(l.text or l.why or l.say) end
    return out
end
