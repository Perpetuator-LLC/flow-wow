-------------------------------------------------------------------------------
-- Flow - Nav/DungeonFirst.lua (26.53.236)
-- Before a dungeon's entrance: its quests.
--
-- "It tells me to enter Gnomeregan though there's quests I need to get first." (1 January) "Enter Gnomeregan" waits for its
-- pick-up (goal.deps), and a step that waits for one that isn't there at all counts as free: the thing is done. But the
-- pick-up was cut by a tick under "Route includes" (New quests), and the entrance is of no kind, so no tick cuts it. It was the
-- one step left on the route.
--
-- So, for every dungeon run on your route, whatever cuts steps:
--   DF.Bring    an entrance that stays brings back what it waits for, and the boat to it. After the ticks, the modes, the zones
--               and the order, so no one of them can part the two.
--   DF.Guard    after the last cut: one whose quest still went missing waits, and says for which. And when a part of Flow failed to
--               answer, or a source of steps came back with an error, it waits for a better look (three at most).
-- The quests themselves: who gives each (DF.GiverAt), one the quest data has under several numbers (DF.Twins), and the words
-- for what's to fetch (DF.FetchLines). Where a run's numbers come from is D.Counts (Dungeons.lua), for every place that says them.
-------------------------------------------------------------------------------

local _, ns = ...
local DF = { TRIES = 3, AGAIN = 3 }
ns.dungeonFirst = DF

-------------------------------------------------------------------------------
-- Who gives a quest
-------------------------------------------------------------------------------

-- Pure: where a quest's givers are. givers: { { key, spawns = { [area] = spots }, zoneID } }; areas: the dungeon's, a set;
-- takes(key) -> that one takes another of this dungeon's quests.
-- -> "in" the dungeon (all of them), "out", "nowhere" (known by name only), or nil: nobody in the quest data gives it
function DF.GiverAt(givers, areas, takes)
    if not (givers and givers[1]) then return nil end
    local placed = false
    for _, g in ipairs(givers) do
        local any = false
        for zone in pairs(g.spawns or {}) do
            if not areas[zone] then return "out" end
            any = true
        end
        if not any and g.zoneID and g.zoneID ~= 0 then
            if not areas[g.zoneID] then return "out" end
            any = true
        end
        placed = placed or any
    end
    if placed then return "in" end
    -- (No spot at all for it: one who takes other quests of this dungeon stands in it.)
    for _, g in ipairs(givers) do if takes and takes(g.key) then return "in" end end
    return "nowhere"
end

-------------------------------------------------------------------------------
-- One quest under several numbers
-------------------------------------------------------------------------------

local function has(list, id)
    for _, v in ipairs(type(list) == "table" and list or {}) do if v == id then return true end end
    return false
end
-- Does one come after the other? Parts of a chain often share their title and giver, and are quests of their own.
local function chained(a, b, ida, idb)
    return has(a.preQuestSingle, idb) or has(a.preQuestGroup, idb) or a.nextQuestInChain == idb or a.parentQuest == idb
        or has(b.preQuestSingle, ida) or has(b.preQuestGroup, ida) or b.nextQuestInChain == ida or b.parentQuest == ida
end
-- Which of them stands for all: the one you're on, one you've done, one you can get.
DF.RANK = { ready = 1, done = 2, pickup = 3, unlock = 4, inside = 5, followup = 6, unknown = 7, nextrun = 8, toolong = 9, notforyou = 10 }

-- Pure: "The Sparklematic 5200!" is three numbers in the quest data, all from the one machine. list: { { id, name, state } };
-- get(id) -> the quest; giver(q) -> who gives it, as a key (nil: not known); take(id) -> you can take it now
-- -> those to go by, in their order; and the groups: { { id = the one gone by, ids = { every number }, told = the quest data says
--    only one of them can be had (else it's judged by title and giver alone, and the diagnostics say so) } }
function DF.Twins(list, get, giver, take)
    local by, order = {}, {}
    for _, e in ipairs(list) do
        local q = get(e.id)
        local who = q and e.name and giver(q)
        if who then
            local key = e.name .. "|" .. who
            if not by[key] then by[key] = {}; order[#order + 1] = key end
            table.insert(by[key], { e = e, q = q })
        end
    end
    local out, groups = {}, {}
    for _, key in ipairs(order) do
        local all = by[key]
        local apart, told = #all < 2, #all > 1
        for i = 1, #all do
            for j = i + 1, #all do
                local a, b = all[i], all[j]
                if chained(a.q, b.q, a.e.id, b.e.id) then apart = true end
                if not (has(a.q.exclusiveTo, b.e.id) or has(b.q.exclusiveTo, a.e.id)) then told = false end
            end
        end
        if not apart then
            local best, rank, can
            for _, x in ipairs(all) do
                local r = DF.RANK[x.e.state] or 99
                if best and r == rank and can == nil then can = take(best.id) and true or false end
                if not best or r < rank or (r == rank and not can and take(x.e.id)) then
                    best, rank, can = x.e, r, best and r == rank and true or nil
                end
            end
            local ids = {}
            for _, x in ipairs(all) do
                ids[#ids + 1] = x.e.id
                if x.e ~= best then out[x.e.id] = true end
            end
            groups[#groups + 1] = { id = best.id, name = best.name, ids = ids, told = told }
        end
    end
    if #groups == 0 then return list, groups end
    local kept = {}
    for _, e in ipairs(list) do if not out[e.id] then kept[#kept + 1] = e end end
    return kept, groups
end

-------------------------------------------------------------------------------
-- The words
-------------------------------------------------------------------------------

DF.NAMED = 2   -- this many quests to fetch by name; all of them with Ctrl held
local function named(f)
    local at = f.giver and f.giver .. (f.zone and ", " .. f.zone or "") or f.zone
    return tostring(f.name or "a quest") .. (at and " (" .. at .. ")" or "")
end
-- Pure: what's to fetch before you go in, in short lines. fetch: D.ToFetch's answer; all: true: each of them; false: the first few,
-- and that Ctrl says them all; nil: the first few.
--   "Before you go: Rig Wars (Nogg, Orgrimmar)", "Left out: Rig Wars (you skipped it)", "Not to be had now: ...",
--   "No spot known for who gives: ..."
function DF.FetchLines(fetch, all)
    local sets = { go = {}, noplace = {}, skipped = {}, cant = {} }
    for _, f in ipairs(fetch or {}) do
        local set = sets[f.state]
        if set then
            set[#set + 1] = f.state == "skipped" and tostring(f.name) .. " (you skipped it)"
                or f.state == "cant" and tostring(f.name) .. (f.why and " (" .. f.why .. ")" or "")
                or named(f)
        end
    end
    local out = {}
    local function say(head, set)
        if #set == 0 then return end
        if all or #set <= DF.NAMED then out[#out + 1] = head .. table.concat(set, "; ") return end
        out[#out + 1] = string.format("%s%s; and %d more%s", head, table.concat(set, "; ", 1, DF.NAMED), #set - DF.NAMED, all == false and " (Ctrl: all)" or "")
    end
    say("Before you go: ", sets.go)
    say("No spot known for who gives: ", sets.noplace)
    say("Left out: ", sets.skipped)
    say("Not to be had now: ", sets.cant)
    return out
end

-------------------------------------------------------------------------------
-- The entrance and what it waits for
-------------------------------------------------------------------------------

function DF.IsEntrance(g) return g.provider == "dungeon" and type(g.key) == "string" and g.key:find("^dungeon:") ~= nil end
-- The steps the entrances among these wait for, and what those wait for: { [key] = true }, or nil: no entrance, or a free one.
-- lean: false leaves out the runs that wait their turn (LeanLog.lua). steps: where they're looked up.
function DF.Keys(list, steps, lean)
    local keys
    for _, g in ipairs(list) do
        if DF.IsEntrance(g) and not (lean == false and g.lean) then
            for _, dep in ipairs(g.deps or {}) do keys = keys or {}; keys[dep] = true end
        end
    end
    return keys and ns.picks.WithDeps(keys, steps) or nil
end
-- now: the steps after a cut; before: the same before it. What an entrance still there waits for is put back, and the boat or the
-- zeppelin to it. -> now
function DF.Bring(now, before)
    local keys = DF.Keys(now, before)
    if not keys then return now end
    now = ns.picks.Keep(now, before, keys)
    local mine = {}
    for _, g in ipairs(now) do if not g.lean then mine[#mine + 1] = g end end
    for _, g in ipairs(ns.focus.WaysOver(mine, before)) do now[#now + 1] = g end
    return now
end

-- Pure: after the last cut. shown: the route's steps; present: { [key] = step } every step that wasn't cut by your ticks; unsure: words,
-- or nil: a source of steps failed, so no entrance goes yet
-- -> the steps that stay, the entrances held (each with its reason)
function DF.Guard(shown, present, unsure)
    local on, kept, held = {}, {}, {}
    for _, g in ipairs(shown) do on[g.key] = true end
    for _, g in ipairs(shown) do
        local wait
        if DF.IsEntrance(g) then
            for _, dep in ipairs(g.deps or {}) do
                if present[dep] and not on[dep] and not (g.softDeps and g.softDeps[dep]) then wait = present[dep] break end
            end
        end
        if wait then
            g.blockedBy = "first: " .. tostring(wait.title or wait.text or wait.key) .. " (" .. (wait.blockedBy or "not on your route") .. ")"
            g.blockedShort = "its quests first"
        elseif unsure and DF.IsEntrance(g) then
            g.blockedBy, g.blockedShort = unsure, "still reading"
        end
        if g.blockedBy then held[#held + 1] = g else kept[#kept + 1] = g end
    end
    return kept, held
end
DF.UNSURE = "Flow couldn't read all your steps just now: it looks again in a moment"
DF.MISSING = "Flow couldn't read all your steps: a quest for it may be missing."
-- And as the route is made (Nav.lua, N:Collect).
function DF.Settle(shown, present, blocked)
    local failed = ns.routeReady.Failed()
    if not failed then DF.tries = nil end
    local unsure
    for _, g in ipairs(shown) do
        if failed and DF.IsEntrance(g) then
            DF.tries = (DF.tries or 0) + 1
            if DF.tries <= DF.TRIES then
                unsure = DF.UNSURE
                ns.perf.Later(DF.AGAIN, function() ns.nav.RequestCollect("a source of steps failed") end)
            elseif g.details then g.details[#g.details + 1] = DF.MISSING end
            break
        end
    end
    local kept, held = DF.Guard(shown, present, unsure)
    for _, g in ipairs(held) do blocked[#blocked + 1] = g end
    return kept
end

-- The quests with a place that are still to get for the run whose entrance this step is: { D.ToFetch's }.
function DF.StillToGet(goal)
    if not DF.IsEntrance(goal) then return {} end
    local D, out = ns.dungeons, {}
    for _, f in ipairs(D.ToFetch(D:Run(goal.key:match("^dungeon:(.+)$")))) do if f.state == "go" then out[#out + 1] = f end end
    return out
end
-- The route's first step changed (Nav.lua, N.NoteFirst): an entrance that leads with quests still to get is a fault of Flow's.
function DF.Led(goal)
    local left = DF.StillToGet(goal)
    if #left == 0 then return false end
    local names = {}
    for i, f in ipairs(left) do names[i] = tostring(f.name) end
    ns.problems.Note("route", "dungeon entrance", string.format("%s led the route with quests still to get: %s", tostring(goal.text), table.concat(names, ", ")))
    return true
end

-- The diagnostics' lines (under "first 30 seconds"): the quests counted once under several numbers.
function DF.Lines()
    local out, D = {}, ns.dungeons
    for top, groups in pairs(D.twins or {}) do
        for _, g in ipairs(groups) do
            out[#out + 1] = string.format("  one quest, %d numbers: %s [%s] in %s, gone by %s: %s", #g.ids, tostring(g.name), table.concat(g.ids, ", "),
                tostring(D.NameOf(top) or top), tostring(g.id),
                g.told and "the quest data says only one can be had" or "the quest data doesn't say so: judged by its title and who gives it")
        end
    end
    table.sort(out)
    return out
end
ns:Register("testAside", "dungeon first", { of = function() return DF end, none = { "tries" } })
