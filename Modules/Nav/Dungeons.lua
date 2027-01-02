-------------------------------------------------------------------------------
-- Dungeon runs: which dungeon quests you can do on *this* trip, how to get
-- them before you go, and whether the trip beats questing.
--
-- Flow never plans "a dungeon". It plans one run at a time: the dungeon's
-- quests you can do now, at your level, in one wing. Later parts of a chain,
-- quests above you and other wings are the next run, and show up only once
-- they're ready. That handles phased dungeons with no per-dungeon scripts.
--
-- Each quest gets one state (D.State):
--   ready      in your log
--   pickup     doable now, the giver is outside
--   unlock     earlier quests come first; they're doable now and short:
--              they go on the route as "unlocks <quest>"
--   inside     starts inside (an item that drops there, a giver inside)
--   followup   needs an earlier part of this dungeon's chain, but the giver
--              is at the entrance or inside: same run
--   nextrun    needs an earlier part turned in outside, or is above you
--   notforyou  class, race, reputation, profession, faction, or ruled out
--              by a quest you did (the reason is kept, said once)
--   toolong    the lead-in is more than 3 quests, or starts above you
-- "At your level" is the dungeon's level, not the quest's own (D.Fit, 26.52.43).
--
-- Reads Questie (and QuestieDB) at runtime; without them it stays hidden.
-- Flow ships no quest data.
-------------------------------------------------------------------------------

local _, ns = ...
local D = {}
ns.dungeons = D

-- Pure: a dungeon's name to compare by: lower case, no leading "the ", letters and digits only
-- ("The Deadmines" and "Deadmines" match). 26.51.35: one for the six dungeon files that each had a copy.
function D.Plain(s)
    return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%a%d]", ""))
end

D.LEVEL_ABOVE = 2      -- a dungeon that starts up to 2 levels above you is at your level (D.Fit, D.Band)
D.FLOOR = 5            -- quests more than 5 levels below you aren't worth it
D.MAX_STEPS = 3        -- lead-in quests allowed before "too long"
D.LONG_STEPS = 6       -- ... with "Include long lead-ins" on
D.MIN_QUESTS = 3       -- a run worth suggesting has at least this many quests
D.THRESHOLD = 1.25     -- and beats your questing XP per hour by this much
D.RUN_MINUTES = 45     -- a run's length until Flow has timed yours
D.KILLS = 100          -- elites killed in a run (rough, any dungeon)
D.PARTY_SHARE = 0.26   -- your part of a kill's XP in a group of 5 (with the group bonus)
D.STOP_MINUTES = 2     -- each pickup: talk, read, accept
D.RUN_SPEED = 7        -- yards per second on foot (mounts only make it better)
D.BREADCRUMB_YARDS = 150 -- a breadcrumb is taken when its giver is this close to a step you make anyway

-- Wings Questie keeps as their own areas (only Dire Maul files its creatures
-- under them; the others give a wing its own entrance).
D.WING = {
    [10008] = "Library", [10009] = "Armory", [10010] = "Cathedral",
    [10022] = "North", [10023] = "West", [10024] = "West", [10025] = "West",
    [10026] = "East", [10027] = "East",
}
-- Wings told apart by their bosses (Questie files every creature in these
-- under the one dungeon). A quest that targets a boss, or an item a boss
-- drops, is that boss's wing; any other creature goes to the wing whose
-- boss levels it fits. { name, title (the run's name), bosses = { npc ids }, people = { npc ids: who gives a
-- quest in there; Flow learns the others as you meet them, DungeonWings.lua } }
D.WINGS = {
    [796] = {   -- Scarlet Monastery
        { name = "Graveyard", bosses = { 3983, 4543, 6488, 6489, 6490 }, people = { 3981 } },
        { name = "Library", bosses = { 3974, 6487 } },
        { name = "Armory", bosses = { 3975 } },
        { name = "Cathedral", bosses = { 4542, 3976, 3977 } },
    },
    [1583] = {  -- Blackrock Spire
        { name = "Lower", title = "Lower Blackrock Spire", bosses = { 9196, 9236, 9237, 10596, 10584, 9736,
            10220, 10268, 9568, 9596, 9718, 10376, 10509, 9219 } },
        { name = "Upper", title = "Upper Blackrock Spire", bosses = { 9816, 10264, 10899, 10429, 10339,
            10430, 10363, 16042 } },
    },
    [2017] = {  -- Stratholme
        { name = "Live", title = "Stratholme (Live)", bosses = { 10558, 10516, 10808, 11032, 10997, 10811,
            10813, 10393, 11143 } },
        { name = "Undead", title = "Stratholme (Undead)", bosses = { 10435, 10437, 10438, 10439, 10436,
            10440, 10809 } },
    },
}
-- Dire Maul's wings (and Stratholme's Gauntlet) are listed as dungeons of
-- their own: one dungeon.
local ALIAS = { [10022] = 2557, [10023] = 2557, [10024] = 2557, [10025] = 2557, [10026] = 2557, [10027] = 2557,
                [10001] = 2017 }
-- Battlegrounds Questie lists with the dungeons.
local SKIP = { [2597] = true, [3277] = true, [3358] = true }

local band = bit and bit.band

local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end

-------------------------------------------------------------------------------
-- Pure logic (tested in Tests.lua)
-------------------------------------------------------------------------------

-- The quests that must come first, traced back to what you can do now.
-- q: a Questie quest ({ Id, name, level, requiredLevel, preQuestGroup,
-- preQuestSingle, exclusiveTo }). ctx:
--   get(id) -> quest or nil;  done, log : { [id] = true }
--   eligible(q) -> ok, why;   dungeonOf(id) -> dungeon key or nil
--   atEntrance(q) -> true when its giver is at the entrance or inside
-- Returns the steps in the order you do them ({ id, name, level, minLevel,
-- inLog }), or nil, reason ("nextrun" | "followup" | "notforyou" | "toolong"), why.
function D.Trace(q, ctx)
    local myDungeon = ctx.dungeonOf and ctx.dungeonOf(q.Id)
    local trace
    local function need(id, node, depth, path)
        if ctx.done[id] then return {} end
        if path[id] then return nil, "toolong", "a chain that loops" end
        -- (26.52.39) Finished in your log and handed in outside: done before you go in. "Chief Engineer Scooty" was
        -- complete, and "Gnomer-gooooone!" still said an earlier part had to be done inside first.
        if ctx.log[id] and ctx.handIn and ctx.handIn(id) then return { { id = id, inLog = true, handIn = true } } end
        if myDungeon and ctx.dungeonOf(id) == myDungeon then
            -- An earlier part of this dungeon's own chain.
            if node == q and ctx.atEntrance and ctx.atEntrance(q) then return nil, "followup" end
            return nil, "nextrun", "after an earlier part"
        end
        if ctx.log[id] then return { { id = id, inLog = true } } end
        local p = ctx.get(id)
        if not p then return nil, "notforyou", "an earlier quest Flow can't find" end
        local ok, why = ctx.eligible(p)
        if not ok then return nil, "notforyou", why end
        for _, ex in ipairs(p.exclusiveTo or {}) do
            if ctx.done[ex] or ctx.log[ex] then return nil, "notforyou", "ruled out by a quest you did" end
        end
        path[id] = true
        local sub, r, w = trace(p, depth + 1, path)
        path[id] = nil
        if not sub then return nil, r, w end
        sub[#sub + 1] = { id = id, name = p.name, level = p.level, minLevel = p.requiredLevel }
        return sub
    end
    trace = function(node, depth, path)
        if depth > 8 then return nil, "toolong", "a very long chain" end
        local out = {}
        for _, id in ipairs(node.preQuestGroup or {}) do            -- all of them
            local s, r, w = need(id, node, depth, path)
            if not s then return nil, r, w end
            for _, st in ipairs(s) do out[#out + 1] = st end
        end
        local single = node.preQuestSingle or {}
        if #single > 0 then                                          -- one of them
            local best, firstR, firstW
            for _, id in ipairs(single) do
                if ctx.done[id] then best = {} break end
                local s, r, w = need(id, node, depth, path)
                if s and (not best or #s < #best) then best = s end
                if not s and not firstR then firstR, firstW = r, w end
            end
            if not best then return nil, firstR, firstW end
            for _, st in ipairs(best) do out[#out + 1] = st end
        end
        return out
    end
    local steps, r, w = trace(q, 0, { [q.Id or 0] = true })
    if not steps then return nil, r, w end
    local seen, out = {}, {}
    for _, st in ipairs(steps) do
        if not seen[st.id] then seen[st.id] = true; out[#out + 1] = st end
    end
    return out
end

-- One quest's state (see the top of the file). ctx as D.Trace, plus level,
-- maxSteps, inside(q) -> starts inside, fits(id) -> true / false for a quest its
-- dungeon decides (D.Fit), nil for any other. Returns state, info: the reason
-- (notforyou, toolong, nextrun) or the lead-in steps (unlock).
function D.State(q, ctx)
    local id = q.Id
    if ctx.done[id] then return "done" end
    if ctx.log[id] then return "ready" end
    local ok, why = ctx.eligible(q)
    if not ok then return "notforyou", why end
    for _, ex in ipairs(q.exclusiveTo or {}) do
        if ctx.done[ex] or ctx.log[ex] then return "notforyou", "ruled out by a quest you did" end
    end
    if (q.requiredLevel or 0) > ctx.level then return "nextrun", "from level " .. q.requiredLevel end
    local steps, reason, why2 = D.Trace(q, ctx)
    if not steps then return reason, why2 end
    local todo = 0
    for _, st in ipairs(steps) do
        if not st.inLog then
            todo = todo + 1
            if (st.minLevel or 0) > ctx.level or D.EntryHigh({ level = st.level, fits = ctx.fits and ctx.fits(st.id) }, ctx.level) then
                return "toolong", "a lead-in above your level"
            end
        end
    end
    if todo > (ctx.maxSteps or D.MAX_STEPS) then
        return "toolong", string.format("a long lead-in (%d quests)", todo)
    end
    if #steps > 0 then return "unlock", steps end
    if ctx.inside and ctx.inside(q) then return "inside" end
    if ctx.unknown and ctx.unknown(q) then return "unknown" end   -- (Flow doesn't know who gives it: DungeonFirst.lua)
    return "pickup"
end

-- Cuts the quests into runs: one per dungeon wing, with the quests that fit
-- this trip. entries: { { id, name, level, dungeon, dungeonName, wing, state,
-- info, wingTitle (the run's name, optional), fits (D.Fit's answer, optional) } }.
-- Quests whose dungeon is above you (D.EntryHigh) are the next run; below floor they count, and are counted apart
-- too (run.grey: D.Fresh). Returns the runs with at least one quest, most quests first:
--   { key, dungeon, wing, name, ready, pickups, inside, followups = { ids },
--     unlocks = { { id, steps } }, leadIns = { steps to pick up },
--     quests = { ids counted }, levels = { [id] = level }, next = n,
--     skipped = { [why] = n }, toolong = { { id, name, why } }, count = n }
-- Pure: an empty run of one dungeon (or one wing of it), the shape D.CutRuns makes.
function D.NewRun(dungeon, dungeonName, wing, wingTitle)
    return { key = tostring(dungeon) .. ":" .. (wing or ""), dungeon = dungeon, wing = wing,
             name = wingTitle or ((dungeonName or "?") .. (wing and (" " .. wing) or "")),
             ready = {}, pickups = {}, inside = {}, followups = {}, unlocks = {}, leadIns = {}, breadcrumbs = {},
             unknown = {},   -- (nobody in the quest data gives them: never "to pick up outside")
             opens = {},   -- (26.52.39: the unlocks that only wait for finished quests to be handed in, { id, steps })
             waits = {}, grey = 0,   -- (26.53.9: the unlocks that wait for a quest in your log you haven't finished; how many quests are far below you)
             parts = {}, gives = {},   -- (26.52.39: a quest with something in several wings: how many, and what it's here for)
             quests = {}, levels = {}, next = 0, skipped = {}, toolong = {}, count = 0, done = 0,
             list = {} }   -- (0.35.426: every quest, whatever its state: DungeonQuests.lua)
end

-- Returns the runs with a quest for you (most quests first), the finished
-- ones, and (0.35.929) the empty ones: a dungeon or wing none of whose quests
-- you can do on this trip (another faction's, later in a chain, above you).
-- Those were dropped, and the dungeon vanished from the list ("I just don't
-- see Scarlet Monastery in my list at all"); they're listed now, saying so.
function D.CutRuns(entries, level, floor)
    local runs, order = {}, {}
    for _, e in ipairs(entries) do
        local key = tostring(e.dungeon) .. ":" .. (e.wing or "")
        local run = runs[key]
        if not run then
            run = D.NewRun(e.dungeon, e.dungeonName, e.wing, e.wingTitle)
            runs[key] = run
            order[#order + 1] = run
        end
        run.list[#run.list + 1] = { id = e.id, name = e.name, level = e.level, state = e.state, info = e.info, gives = e.gives, others = e.others,
            fits = e.fits, fitWords = e.fitWords }
        run.parts[e.id], run.gives[e.id] = e.parts, D.GivesLine(e.gives, e.others)
        local lv = e.level or 0
        local s = e.state
        if s == "done" then
            run.done = run.done + 1   -- (said beside the run: "2 done")
        elseif s == "notforyou" then
            local why = e.info or "not for you"
            run.skipped[why] = (run.skipped[why] or 0) + 1
        elseif s == "toolong" then
            run.toolong[#run.toolong + 1] = { id = e.id, name = e.name, why = e.info }
        elseif s == "nextrun" or D.EntryHigh(e, level) then
            run.next = run.next + 1
        else
            -- (26.53.9) One far below you counts like any other: the level only keeps Flow from suggesting it (D.Fresh). It was
            -- left out here, so City of Dalaran at level 40 had "1 to get" in Flow Dungeon Map, "all done" in the menu, and
            -- set as the custom route it was over at once: "it doesn't change my route".
            if s ~= "ready" and floor and lv < floor and not e.low then run.grey = run.grey + 1 end
            local list = (s == "ready" and run.ready) or (s == "pickup" and run.pickups)
                or (s == "inside" and run.inside) or (s == "followup" and run.followups) or (s == "unknown" and run.unknown)
            if s == "unlock" then
                run.unlocks[#run.unlocks + 1] = { id = e.id, name = e.name, steps = e.info }
                local only, mine = true, true
                for _, st in ipairs(e.info or {}) do
                    if not st.handIn then only = false end
                    if not st.inLog then mine = false end
                end
                if only then run.opens[#run.opens + 1] = { id = e.id, name = e.name, steps = e.info }
                elseif mine then run.waits[#run.waits + 1] = { id = e.id, name = e.name, steps = e.info } end
                for _, st in ipairs(e.info or {}) do
                    if not st.inLog then
                        local dup = false
                        for _, have in ipairs(run.leadIns) do if have.id == st.id then dup = true break end end
                        if not dup then st.unlocks = e.name; run.leadIns[#run.leadIns + 1] = st end
                    end
                end
            elseif list then
                list[#list + 1] = e.id
            end
            if list or s == "unlock" then
                run.quests[#run.quests + 1] = e.id
                run.levels[e.id] = lv
                run.count = run.count + 1
            end
        end
    end
    local out = {}
    for _, run in ipairs(order) do if run.count > 0 then out[#out + 1] = run end end
    table.sort(out, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.key < b.key
    end)
    -- (Second: dungeons at your level whose quests you've all done.)
    local finished, empty = {}, {}
    for _, run in ipairs(order) do
        -- (0.35.493: the run itself, so a finished dungeon still opens its menu.)
        if run.count == 0 and run.done > 0 then run.finished = true; finished[#finished + 1] = run end
        if run.count == 0 and run.done == 0 then run.empty = true; empty[#empty + 1] = run end
    end
    return out, finished, empty
end

-- Pure: two level ranges as one (either may be missing).
function D.MergeRange(lo, hi, lo2, hi2)
    if lo2 and (not lo or lo2 < lo) then lo = lo2 end
    if hi2 and (not hi or hi2 > hi) then hi = hi2 end
    return lo, hi
end
-- Pure: "32-34", "40", or nil.
function D.RangeText(lo, hi)
    if not lo then return nil end
    hi = hi or lo
    return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end
-- Pure: a run's level range: its quests' levels, widened by its wing's
-- bosses (wingLo, wingHi). -> lo, hi or nil.
function D.RunRange(run, wingLo, wingHi)
    local lo, hi
    for _, e in ipairs(run.list or {}) do
        local lv = tonumber(e.level)
        if lv and lv > 0 then lo, hi = D.MergeRange(lo, hi, lv, lv) end
    end
    return D.MergeRange(lo, hi, wingLo, wingHi)
end

-- Pure: the word for a way on the map. east, south: yards (or any unit).
local DIRS = { "north", "northeast", "east", "southeast", "south", "southwest", "west", "northwest" }
function D.Compass(east, south)
    if not (east and south) or (east == 0 and south == 0) then return nil end
    local b = math.atan2(east, -south)   -- clockwise from north
    local i = math.floor((b % (2 * math.pi)) / (2 * math.pi) * 8 + 0.5) % 8
    return DIRS[i + 1]
end
D.TOWN_YARDS = 2500   -- a town this close names where an entrance is ("northeast of Brill")
D.NEAR_YARDS = 200    -- ... this close: "by Brill"
-- Pure: where an entrance is, in words. zone: the zone it's in; town: the
-- nearest town (nil: none near); dir: from the town (or, in a city, from
-- the city's middle); yards: from the town.
--   "Tirisfal Glades, northeast of Brill", "Ironforge, west side", "Alterac Mountains"
function D.WhereText(zone, town, dir, yards)
    if not zone then return town end
    if town and town == zone then return dir and (zone .. ", " .. dir .. " side") or zone end
    if not town then return zone end
    if yards and yards <= D.NEAR_YARDS then return zone .. ", by " .. town end
    if dir then return zone .. ", " .. dir .. " of " .. town end
    return zone .. ", near " .. town
end

-- The dungeon a quest's objectives are in. tops: one entry per objective,
-- where its creatures / objects / item droppers are: a dungeon key, false
-- (somewhere outside, or more than one place) or nil (Questie doesn't say).
-- Every objective Questie places must be in the same dungeon; else nil.
function D.ObjectivesTop(tops)
    local top
    for i = 1, #tops do
        local t = tops[i]
        if t == false then return nil end
        if t ~= nil then
            if top and top ~= t then return nil end
            top = t
        end
    end
    return top
end

-- The wing a quest belongs to. objectives: { { creatures = { { id, level } } } }
-- (the creature to kill, or the ones that drop the item); wings: { { name,
-- bosses = { [id] = true }, lo, hi } } (boss levels). A boss is 2 votes for
-- its wing; any other creature 1 vote for the one wing whose levels it fits
-- (within 2). Most votes wins, a tie the later wing; no votes: the quest's
-- level. Returns the wing or nil.
function D.WingFor(objectives, wings, questLevel)
    if not (wings and #wings > 0) then return nil end
    local function byLevel(lv)
        local best, bd, tie = nil, math.huge, false
        for i, w in ipairs(wings) do
            local d = (lv < w.lo and w.lo - lv) or (lv > w.hi and lv - w.hi) or 0
            if d < bd then best, bd, tie = i, d, false elseif d == bd then tie = true end
        end
        if best and not tie and bd <= 2 then return best end
    end
    local votes = {}
    for _, o in ipairs(objectives or {}) do
        local hit, boss = {}, false
        for _, c in ipairs(o.creatures or {}) do
            for i, w in ipairs(wings) do
                if w.bosses[c.id] then hit[i], boss = 2, true end
            end
        end
        if not boss then
            for _, c in ipairs(o.creatures or {}) do
                local i = c.level and byLevel(c.level)
                if i then hit[i] = 1 end
            end
        end
        for i, v in pairs(hit) do votes[i] = (votes[i] or 0) + v end
    end
    local best, bv = nil, 0
    for i = 1, #wings do
        local v = votes[i] or 0
        if v > 0 and v >= bv then best, bv = i, v end
    end
    if not best and questLevel then best = byLevel(questLevel) end
    return best and wings[best] or nil
end

-- (26.52.39) What each wing has for a quest. "Into The Scarlet Monastery" asks for a boss in the Library, one in the
-- Armory and two in the Cathedral; D.WingFor files a quest under one wing, so the Armory said "Flow knows no quest in
-- there" and the Library left it out. Now it stands under every wing with something for it, saying what.
-- Pure: objectives, wings: as D.WingFor's, each creature with its name, each objective with item (the item's name, when
-- it's something to loot) and done (true: you have it). A boss is its wing's; any other mob counts for each wing whose
-- levels it fits best. -> { [wing's place] = { "Houndmaster Loksey is here", ... } }
function D.WingsFor(objectives, wings)
    local out = {}
    local function say(i, text)
        out[i] = out[i] or {}
        for _, have in ipairs(out[i]) do if have == text then return end end
        table.insert(out[i], text)
    end
    for _, o in ipairs(objectives or {}) do
        if not o.done then
            local boss = false
            for _, c in ipairs(o.creatures or {}) do
                for i, w in ipairs(wings or {}) do
                    if w.bosses[c.id] then
                        boss = true
                        local who = tostring(c.name or "a boss")
                        say(i, o.item and (who .. " drops " .. o.item .. " here") or (who .. " is here"))
                    end
                end
            end
            for _, c in ipairs(not boss and o.creatures or {}) do
                local best = 2
                for _, w in ipairs(c.level and wings or {}) do
                    best = math.min(best, (c.level < w.lo and w.lo - c.level) or (c.level > w.hi and c.level - w.hi) or 0)
                end
                for i, w in ipairs(c.level and wings or {}) do
                    if ((c.level < w.lo and w.lo - c.level) or (c.level > w.hi and c.level - w.hi) or 0) <= best then
                        say(i, (o.item and (o.item .. " drops here") or (tostring(c.name or "a mob for it") .. " is here")) .. " (by its mobs' levels)")
                    end
                end
            end
        end
    end
    return out
end
-- Pure: "Houndmaster Loksey is here; the rest is in Armory and Cathedral", or nil.
function D.GivesLine(gives, others)
    if not (gives and #gives > 0 and others and #others > 0) then return nil end
    local rest = #others == 1 and others[1] or (table.concat(others, ", ", 1, #others - 1) .. " and " .. others[#others])
    return table.concat(gives, ", ") .. "; the rest is in " .. rest
end

-- The breadcrumbs worth taking: those whose giver is within radius yards of
-- a step you make anyway. cands: { { at = { cont, wx, wy }, ... } }.
function D.NearStops(cands, stops, radius)
    local out = {}
    for _, c in ipairs(cands or {}) do
        for _, s in ipairs(stops or {}) do
            if c.at and s.cont == c.at.cont then
                local dx, dy = s.wx - c.at.wx, s.wy - c.at.wy
                if dx * dx + dy * dy <= radius * radius then out[#out + 1] = c break end
            end
        end
    end
    return out
end

-- Minutes to gather the pickups on foot, nearest first, ending at the
-- entrance. from, steps, entrance: { cont, wx, wy } (world yards); another
-- continent counts as a long trip.
function D.GatherMinutes(from, stops, entrance)
    local function dist(a, b)
        if not (a and b) then return 0 end
        if a.cont ~= b.cont then return 1500 end
        local dx, dy = a.wx - b.wx, a.wy - b.wy
        return math.sqrt(dx * dx + dy * dy)
    end
    local left, at, yards = {}, from, 0
    for i, s in ipairs(stops or {}) do left[i] = s end
    while #left > 0 do
        local bi, bd = 1, math.huge
        for i, s in ipairs(left) do
            local d = dist(at, s)
            if d < bd then bi, bd = i, d end
        end
        yards = yards + bd
        at = table.remove(left, bi)
    end
    if entrance then yards = yards + dist(at, entrance) end
    return #(stops or {}) * D.STOP_MINUTES + yards / D.RUN_SPEED / 60
end

-- Is the run worth it? o = { level, rate (your XP per hour), runMinutes,
-- gatherMinutes, estimate(questLevel), share(questLevel, myLevel),
-- worth(questId, questLevel, myLevel) (optional: what that quest pays you,
-- nil when unknown; then the level estimate counts) }.
-- Returns { questXP, mobXP, minutes, perHour, ratio (nil without a rate) }.
function D.Worth(run, o)
    local questXP = 0
    local function add(id, lv)
        local n = run.parts and run.parts[id] or 1   -- (26.52.39: done over several wings: its part here)
        local xp = o.worth and o.worth(id, lv, o.level)
        if xp then questXP = questXP + xp / n
        elseif lv and lv > 0 then questXP = questXP + o.estimate(lv) * o.share(lv, o.level) / n end
    end
    for _, id in ipairs(run.quests) do add(id, run.levels[id]) end
    for _, st in ipairs(run.leadIns) do add(st.id, st.level) end
    for _, st in ipairs(run.breadcrumbs or {}) do add(st.id, st.level) end
    local mobXP = D.KILLS * (o.level * 5 + 45) * 2 * D.PARTY_SHARE
    local minutes = (o.runMinutes or D.RUN_MINUTES) + (o.gatherMinutes or 0)
    local perHour = (questXP + mobXP) / minutes * 60
    return { questXP = questXP, mobXP = mobXP, minutes = minutes, perHour = perHour,
             ratio = (o.rate and o.rate > 0) and perHour / o.rate or nil }
end

-- Your questing XP per hour from samples ({ { t = seconds, xp = gained } },
-- oldest first): the last 2 hours, gaps over 10 minutes (a break, a trip
-- to the auction house) count as 10. Needs 15 minutes of play, else nil.
function D.RateFrom(samples, now)
    local from = now - 7200
    local xp, secs, last = 0, 0, nil
    for _, s in ipairs(samples or {}) do
        if s.t >= from and s.t <= now then
            if last then
                secs = secs + math.min(s.t - last, 600)
                xp = xp + (s.xp or 0)
            end
            last = s.t
        end
    end
    if secs < 900 then return nil end
    return xp / secs * 3600
end

-- Learns a dungeon's run time: a running average of your last 10 runs
-- (minutes). Runs under 5 or over 240 minutes (a peek inside, a night
-- away) don't count. rec: { avg, n } or nil.
function D.LearnTime(rec, minutes)
    if not minutes or minutes < 5 or minutes > 240 then return rec end
    if not rec or not rec.avg then return { avg = minutes, n = 1 } end
    local n = math.min((rec.n or 1) + 1, 10)
    return { avg = rec.avg + (minutes - rec.avg) / n, n = n }
end

-------------------------------------------------------------------------------
-- Questie
-------------------------------------------------------------------------------

local function module(name)
    if not QuestieLoader then return nil end
    local ok, m = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and m or nil
end

local function db() return ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB() end

function D:Available()
    local src = ns:Get("questSource", "questie")
    return src ~= nil and src.available() and module("ZoneDB") ~= nil
end

-- Dungeons: { [top area] = { key, name, areas = { [area] = true },
-- entrances = { { zone, x, y } }, wingEntrance = { [wing] = entrances },
-- ids = { quest ids }, minQ, maxQ } }; area -> top.
local dungeons, areaTop
local function buildDungeons()
    local zdb = module("ZoneDB")
    local ok, list = pcall(function() return zdb:GetDungeons() end)
    if not (ok and type(list) == "table") then return false end
    dungeons, areaTop = {}, {}
    local function top(area)
        local key = ALIAS[area] or area
        local d = dungeons[key]
        if not d then
            local entry = list[key] or {}
            local nameOk, name = pcall(function() return zdb:GetLocalizedDungeonName(key) end)
            d = { key = key, name = (nameOk and name) or entry[1] or ("Dungeon " .. key),
                  areas = { [key] = true }, entrances = entry[4] or {}, wingEntrance = {}, ids = {} }
            dungeons[key] = d
            areaTop[key] = key
        end
        return d
    end
    for area, entry in pairs(list) do
        if not SKIP[area] and type(entry) == "table" then
            local d = top(area)
            d.areas[area] = true
            areaTop[area] = d.key
            if D.WING[area] and entry[4] then d.wingEntrance[D.WING[area]] = entry[4] end
            for _, alt in ipairs(entry[2] or {}) do
                d.areas[alt] = true
                areaTop[alt] = d.key
            end
        end
    end
    return true
end

-- Where Questie places things: the dungeon (key), false (outside or more
-- than one place) or nil (nowhere). Cached; reads QuestieDB directly.
-- rest (26.53.145): called between the mobs that drop one thing (a few hundred, for some).
-- top: { [area] = the dungeon it's part of }.
local function placer(qdb, top, rest)
    local function q(fn, id, field)
        if not (fn and id) then return nil end
        local ok, v = pcall(fn, id, field)
        return ok and v or nil
    end
    local function topOf(spawns)
        if type(spawns) ~= "table" then return nil end
        local t
        for zone in pairs(spawns) do
            local z = top[zone]
            if not z or (t and t ~= z) then return false end
            t = z
        end
        return t
    end
    local function merge(a, b)
        if a == false or b == false then return false end
        if a == nil then return b end
        if b == nil or a == b then return a end
        return false
    end
    local npcTop, objTop, itemTop = {}, {}, {}
    local P = {}
    function P.npc(id)
        if npcTop[id] == nil then
            local t = topOf(q(qdb.QueryNPCSingle, id, "spawns"))
            npcTop[id] = (t == nil) and "none" or t
        end
        local t = npcTop[id]
        if t == "none" then return nil end
        return t
    end
    function P.object(id)
        if objTop[id] == nil then
            local t = topOf(q(qdb.QueryObjectSingle, id, "spawns"))
            objTop[id] = (t == nil) and "none" or t
        end
        local t = objTop[id]
        if t == "none" then return nil end
        return t
    end
    function P.item(id)
        if itemTop[id] == nil then
            local t
            for _, n in ipairs(q(qdb.QueryItemSingle, id, "npcDrops") or {}) do t = merge(t, P.npc(n)); if rest then rest() end end
            for _, o in ipairs(q(qdb.QueryItemSingle, id, "objectDrops") or {}) do t = merge(t, P.object(o)); if rest then rest() end end
            itemTop[id] = (t == nil) and "none" or t
        end
        local t = itemTop[id]
        if t == "none" then return nil end
        return t
    end
    -- Raw objectives: { creatures, objects, items, reputation, kill credit }. -> the dungeon or nil, and whether
    -- Questie places any of them at all.
    function P.quest(obj)
        if type(obj) ~= "table" then return nil end
        local tops = {}
        for _, c in ipairs(obj[1] or {}) do tops[#tops + 1] = P.npc(c[1]) end
        for _, o in ipairs(obj[2] or {}) do tops[#tops + 1] = P.object(o[1]) end
        for _, it in ipairs(obj[3] or {}) do tops[#tops + 1] = P.item(it[1]) end
        for _, kc in ipairs(type(obj[5]) == "table" and obj[5] or {}) do
            local t
            for _, n in ipairs(kc[1] or {}) do t = merge(t, P.npc(n)) end
            tops[#tops + 1] = t
        end
        return D.ObjectivesTop(tops), #tops > 0
    end
    return P
end

-- (26.52.43) Pure: the dungeon a quest's own words name ("Recover an Ancient Gurubashi Idol from the Drowned City"),
-- or nil. names: { [key] = name }. The longest name wins, as a word of its own.
function D.NamedIn(text, names)
    if type(text) ~= "string" then return nil end
    text = " " .. text:lower():gsub("[^%w']", " ") .. " "
    local best, bn
    for key, name in pairs(names or {}) do
        local n = tostring(name):lower():gsub("^the ", ""):gsub("[^%w']", " ")
        if #n > 3 and (not bn or #n > bn) and text:find(" " .. n .. " ", 1, true) then best, bn = key, #n end
    end
    return best
end

-- Which quests belong to which dungeon: the quest's zone, else where all
-- its objectives are (a quest filed under the giver's zone), else (26.52.43: nothing it
-- asks for is placed) the game's own dungeon tag and the dungeon its words name. Built once, in
-- the background, a few ms a frame. (26.53.145: it was 300 questions to the quest data a frame, whatever they took.)
-- o: { dungeons, top = { [area] = key }, qdb, raw(id) -> the quest (where qdb can't be asked a field at a time),
-- file(id, key, zone) }; rest(): called after each quest and between the mobs that drop one thing.
D.INDEX_PERF = "dungeons: which quests belong to which"
function D.FileQuests(ids, o, rest)
    local qdb = o.qdb
    local query = qdb and qdb.QueryQuestSingle
    local place = query and placer(qdb, o.top, rest)
    local names = {}
    for key, d in pairs(o.dungeons) do names[key] = d.name end
    for _, id in ipairs(ids) do
        local zone
        if query then
            local ok, z = pcall(query, id, "zoneOrSort")
            zone = ok and z or nil
        else
            local raw = o.raw(id)
            zone = raw and raw.zoneOrSort
        end
        local t = zone and zone > 0 and o.top[zone]
        if not t and place then
            local ok, obj = pcall(query, id, "objectives")
            local placed
            if ok then t, placed = place.quest(obj) end
            zone = nil
            if not t and not placed and qdb.IsDungeonQuest then
                local okT, text = pcall(query, id, "objectivesText")
                local named = okT and D.NamedIn(type(text) == "table" and table.concat(text, " ") or text, names)
                if named then
                    local okG, tagged = pcall(qdb.IsDungeonQuest, id)
                    t = okG and tagged and named or nil
                end
            end
        end
        if t then
            local d = o.dungeons[t]
            d.ids[#d.ids + 1] = id
            o.file(id, t, zone)
            local lv
            if query then
                local ok, l = pcall(query, id, "questLevel")
                lv = ok and l or nil
            end
            if lv and lv > 0 then
                d.minQ = math.min(d.minQ or lv, lv)
                d.maxQ = math.max(d.maxQ or lv, lv)
            end
        end
        rest()
    end
end
local indexState = "none"   -- none | building | ready | failed
local dungeonOfId, wingOfZone = {}, {}
local function buildIndex()
    if indexState ~= "none" then return end
    local src = ns:Get("questSource", "questie")
    if not (src and src.available()) then return end
    if not buildDungeons() then indexState = "failed" return end
    indexState = "building"
    local o = {
        dungeons = dungeons, top = areaTop, qdb = db(),
        raw = function(id) return ns.quests:QuestieGet("GetQuest", id) end,
        file = function(id, key, zone) dungeonOfId[id] = key; wingOfZone[id] = D.WING[zone] end,
    }
    ns.perf.Spread(D.INDEX_PERF, function(breathe) D.FileQuests(src.allIds(), o, breathe) end, function(ok, err)
        if not ok then
            indexState = "failed"
            ns:Log("quests", "dungeon index failed: " .. tostring(err))
            return
        end
        indexState = "ready"
        D.dirty = true
        -- A run you prepared before the index was ready: its steps now.
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("dungeon list ready") end
    end, ns.perf.OutOfFights(1))
end

-------------------------------------------------------------------------------
-- Who can do what (the parts of a quest's requirements Questie knows)
-------------------------------------------------------------------------------

local PROFESSION = {
    [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy",
    [182] = "Herbalism", [185] = "Cooking", [186] = "Mining", [197] = "Tailoring",
    [202] = "Engineering", [333] = "Enchanting", [356] = "Fishing", [393] = "Skinning",
}

-- (Only what was found is kept: asked before the quest data can be read, "nobody" was kept for the whole session.)
local npcCache = {}
local function npc(id)
    if not id then return nil end
    if npcCache[id] == nil then npcCache[id] = ns.quests:QuestieGet("GetNPC", id) or nil end
    return npcCache[id]
end
local objectCache = {}
local function object(id)
    if objectCache[id] == nil then objectCache[id] = ns.quests:QuestieGet("GetObject", id) or nil end
    return objectCache[id]
end

local questCache = {}
local function quest(id)
    if questCache[id] == nil then questCache[id] = ns.quests:QuestieGet("GetQuest", id) or nil end
    return questCache[id]
end

local function starterNPC(q) return q.Starts and q.Starts.NPC and npc(q.Starts.NPC[1]) end
-- Everyone and everything that gives a quest, or takes it (from: its Starts or its Finisher): { { key, name, spawns, zoneID } }.
local function peopleOf(from)
    local out = {}
    local function add(kind, n, who)
        if who then out[#out + 1] = { key = kind .. n, name = who.name, spawns = who.spawns, zoneID = who.zoneID } end
    end
    for _, n in ipairs(from and from.NPC or {}) do add("npc", n, npc(n)) end
    for _, n in ipairs(from and from.GameObject or {}) do add("object", n, object(n)) end
    return out
end

function D.Eligible(q)
    if band then
        local _, _, raceID = UnitRace("player")
        local _, _, classID = UnitClass("player")
        if q.requiredRaces and q.requiredRaces ~= 0 and raceID
            and band(q.requiredRaces, 2 ^ (raceID - 1)) == 0 then return false, "for another race or faction" end
        if q.requiredClasses and q.requiredClasses ~= 0 and classID
            and band(q.requiredClasses, 2 ^ (classID - 1)) == 0 then return false, "for another class" end
    end
    if q.requiredMinRep or q.requiredMaxRep then
        local rep = module("QuestieReputation")
        if rep and rep.HasFactionAndReputationLevel then
            local ok, aboveMin, hasMin, belowMax, hasMax = pcall(rep.HasFactionAndReputationLevel, rep,
                q.requiredMinRep, q.requiredMaxRep)
            if ok and not (aboveMin and hasMin and belowMax and hasMax) then
                local fid = (q.requiredMinRep or q.requiredMaxRep)[1]
                local name = fid and GetFactionInfoByID and GetFactionInfoByID(fid)
                return false, "needs reputation" .. (name and (" with " .. name) or "")
            end
        end
    end
    if q.requiredSkill then
        local prof = module("QuestieProfessions")
        if prof and prof.HasProfessionAndSkillLevel then
            local ok, has, level = pcall(prof.HasProfessionAndSkillLevel, prof, q.requiredSkill)
            if ok and not (has and level) then
                local name = PROFESSION[q.requiredSkill[1]] or "a profession"
                return false, "needs " .. name .. ((q.requiredSkill[2] or 0) > 0 and (" " .. q.requiredSkill[2]) or "")
            end
        end
    end
    if q.requiredSpell and q.requiredSpell ~= 0 and IsSpellKnown then
        local known = IsSpellKnown(math.abs(q.requiredSpell))
        if q.requiredSpell > 0 and not known then return false, "needs a spell you don't have" end
        if q.requiredSpell < 0 and known then return false, "ruled out by a spell you know" end
    end
    local giver = starterNPC(q)
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    local f = giver and giver.friendlyToFaction
    if f and ((mine == "Alliance" and f == "H") or (mine == "Horde" and f == "A")) then
        return false, "the other faction's quest"
    end
    return true
end

-- Where a quest's giver is: inside the dungeon, or at its entrance (within
-- a few yards of the doorway on the zone map).
-- (A thing that gives quests counts as a person does: the Sparklematic 5200 in Gnomeregan was "to pick up outside".)
local function giverInside(q, d)
    local function takes(key)
        if not d.takers then
            d.takers = {}
            for _, id in ipairs(d.ids) do
                local other = quest(id)
                for _, p in ipairs(other and peopleOf(ns.quests.FinisherOf(other)) or {}) do
                    d.takers[p.key] = d.takers[p.key] or {}
                    table.insert(d.takers[p.key], id)
                end
            end
        end
        for _, id in ipairs(d.takers[key] or {}) do if id ~= (q.Id or q.id) then return true end end
        return false
    end
    return ns.dungeonFirst.GiverAt(peopleOf(q.Starts), d.areas, takes) == "in"
end

local function giverAtEntrance(q, d)
    if giverInside(q, d) then return true end
    local g = starterNPC(q)
    if not (g and g.spawns) then return false end
    for _, e in ipairs(d.entrances) do
        for _, c in ipairs(g.spawns[e[1]] or {}) do
            if math.abs(c[1] - e[2]) < 4 and math.abs(c[2] - e[3]) < 4 then return true end
        end
    end
    return false
end

local function startsInside(q, d)
    local s = q.Starts or {}
    if not (s.NPC and s.NPC[1]) and not (s.GameObject and s.GameObject[1]) and s.Item and s.Item[1] then
        return true   -- an item that drops in there
    end
    return giverInside(q, d)
end
local function giverUnknown(q)
    local s = q.Starts or {}
    return not (s.Item and s.Item[1]) and #peopleOf(s) == 0
end

-- A dungeon's boss-defined wings, each with the level band of its bosses
-- (built once per dungeon).
local wingCache = {}
local function wingsOf(d)
    if wingCache[d.key] ~= nil then return wingCache[d.key] or nil end
    local out = {}
    for _, def in ipairs(D.WINGS[d.key] or {}) do
        local w = { name = def.name, title = def.title, bosses = {} }
        for _, id in ipairs(def.bosses) do
            w.bosses[id] = true
            local n = npc(id)
            local lo = n and n.minLevel
            if lo and lo > 0 then
                local hi = n.maxLevel or lo
                w.lo = math.min(w.lo or lo, lo)
                w.hi = math.max(w.hi or hi, hi)
            end
        end
        if w.lo then out[#out + 1] = w end
    end
    wingCache[d.key] = #out >= 2 and out or false
    return wingCache[d.key] or nil
end

local function creature(id)
    local n = npc(id)
    local lo = n and n.minLevel
    return { id = id, name = n and n.name, level = (lo and lo > 0) and math.floor((lo + (n.maxLevel or lo)) / 2) or nil }
end

local function droppers(itemId)
    local qdb = db()
    if not (qdb and qdb.QueryItemSingle) then return {} end
    local ok, list = pcall(qdb.QueryItemSingle, itemId, "npcDrops")
    return (ok and type(list) == "table") and list or {}
end

-- Pure: is an objective (its mob's or item's name) among the finished ones of your log? list: { { text, finished } }
function D.ObjectiveDone(name, list)
    if type(name) ~= "string" or name == "" then return false end
    for _, o in ipairs(list or {}) do
        if o.finished and type(o.text) == "string" and o.text:find(name, 1, true) then return true end
    end
    return false
end
-- The wings a quest has something in: { { name, title, gives, others } } (gives, others: only when there are
-- several), the one it belongs to alone when that's all, or {} (no wing). Its zone (Dire Maul), else its bosses
-- and creature levels (D.WINGS), else where most of its creatures are filed. inLog: the log's objectives, or nil.
local function wingsFor(id, q, d, inLog)
    if wingOfZone[id] then return { { name = wingOfZone[id] } } end
    local wings = wingsOf(d)
    if wings then
        local objectives = {}
        -- (26.52.74) What stands only outside the dungeon says nothing of its wings: Vorrel's Revenge asks for a ring
        -- Nancy Vishas has in Alterac Mountains, and her level put it in the Graveyard "by its mobs' levels".
        local function add(cs, n)
            local who = npc(n)
            if not D.DoneOutside({ who and who.spawns or {} }, d.areas) then cs[#cs + 1] = creature(n) end
        end
        for _, o in ipairs(q.ObjectiveData or {}) do
            local cs, item = {}, nil
            if o.Type == "monster" and o.Id then
                add(cs, o.Id)
            elseif o.Type == "killcredit" then
                for _, n in ipairs(o.IdList or {}) do add(cs, n) end
            elseif o.Type == "item" and o.Id then
                for _, n in ipairs(droppers(o.Id)) do add(cs, n) end
                local it = ns.quests:QuestieGet("GetItem", o.Id)
                item = it and it.name or "its item"
            end
            if #cs > 0 then
                objectives[#objectives + 1] = { creatures = cs, item = item, done = D.ObjectiveDone(item or cs[1].name, inLog) }
            end
        end
        local found, out = D.WingsFor(objectives, wings), {}
        for i, w in ipairs(wings) do
            if found[i] then out[#out + 1] = { name = w.name, title = w.title, gives = found[i], others = {} } end
        end
        if #out > 1 then
            for i, w in ipairs(out) do
                for j, x in ipairs(out) do if j ~= i then w.others[#w.others + 1] = x.name end end
            end
            return out
        elseif #out == 1 then return { { name = out[1].name, title = out[1].title } } end
        local w = D.WingFor(objectives, wings, q.level)
        return { w and { name = w.name, title = w.title } or nil }
    end
    if count(d.wingEntrance) == 0 then return {} end
    local votes = {}
    for _, o in ipairs(q.ObjectiveData or {}) do
        local m = o.Type == "monster" and npc(o.Id)
        for zone in pairs(m and m.spawns or {}) do
            local w = D.WING[zone]
            if w then votes[w] = (votes[w] or 0) + 1 end
        end
    end
    local best, bn = nil, 0
    for w, n in pairs(votes) do if n > bn then best, bn = w, n end end
    return { best and { name = best } or nil }
end
-- Pure: the entries a quest makes, one for each wing it has something in (none known: one without a wing).
-- base: { id, name, level, state, info, ... }; wings: wingsFor's.
function D.WingEntries(base, wings)
    local out = {}
    for i = 1, math.max(1, #wings) do
        local e, w = {}, wings[i]
        for k, v in pairs(base) do e[k] = v end
        if w then e.wing, e.wingTitle, e.gives, e.others = w.name, w.title, w.gives, w.others end
        if #wings > 1 then e.parts = #wings end
        out[i] = e
    end
    return out
end
-- Your log for the dungeons: { [id] = its objectives }, and handIn(d) -> function(id): that quest is finished and
-- handed in outside dungeon d, so the parts after it can be taken before you go in (26.52.39).
local function logState()
    local log = ns.quests.LogEntries and ns.quests.LogEntries() or {}
    local objectives, complete = {}, ns.questHeld.Finished(log)
    for _, q in ipairs(log) do objectives[q.id] = q.objectives or {} end
    return objectives, function(d)
        return function(id)
            local q = complete[id] and quest(id)
            if not q then return false end
            for _, n in ipairs(ns.quests.FinisherOf(q).NPC or {}) do
                local who = npc(n)
                for zone in pairs(who and who.spawns or {}) do if not d.areas[zone] then return true end end
            end
            return false
        end
    end
end

-------------------------------------------------------------------------------
-- Runs (cached; recomputed when your log or level changes)
-------------------------------------------------------------------------------

D.dirty = true
local runs, lastCompute = nil, 0

local function charData(field)
    ns.db.nav[field] = ns.db.nav[field] or {}
    return ns.db.nav[field]
end
ns:PerCharacter("nav.dungeonRun")
ns:PerCharacter("nav.dungeonIn")
ns:PerCharacter("nav.dungeonTimes")
ns:PerCharacter("nav.xpSamples")
ns:PerCharacter("nav.dungeonLong")
ns:PerCharacter("nav.dungeonOnly")   -- ("Only the dungeon run": this character's, like the run it follows)

-- Is the key above the Flow Tracker on? Its tick stands in two menus (the Dungeons there, and Route), by one name that says what
-- you see (26.53.308; it was "Suggest dungeons" in one: "I don't know exactly what that means. I never see flow suggest a dungeon").
function D:Suggest() return ns.db.nav.dungeonSuggest ~= false end
D.KEY_TEXT = "Dungeon key above the tracker"
D.KEY_TIP = string.format("A gold key above the Flow Tracker when a dungeon run is worth doing now: at least %d quests for you there, and %g times your "
    .. "questing XP an hour or more. It shows a run that's on your route too, and it's away in a dungeon and on a custom route. Point at it "
    .. "for the run. Nothing goes on your route until you click it.", D.MIN_QUESTS, D.THRESHOLD)
-- -> the row; both menus' (what they add beside it is their own).
function D:KeyItem()
    return { text = D.KEY_TEXT, tip = D.KEY_TIP, checked = self:Suggest(), minor = true, stay = true,
        refresh = function(it) it.checked = D:Suggest() end,
        func = function() ns.db.nav.dungeonSuggest = not D:Suggest() end }
end
function D:LongLeadIns(top) return charData("dungeonLong")[top] == true end
-- Its longer chains (D.LONG_STEPS) on or off; the runs are worked out again when that changes.
function D:SetLong(top, on)
    local long, want = charData("dungeonLong"), on and true or nil
    if long[top] ~= want then long[top] = want; D.dirty = true end
end

local function areaPoint(zone, x, y)
    local map = ns.quests:UiMapForArea(zone)
    return map and { map = map, x = x / 100, y = y / 100 } or nil
end

local function starterPoints(q)
    local g = starterNPC(q)
    if not (g and g.spawns) then return {} end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
    return (ns.quests.SpreadPoints({ g.spawns }, 6, { map = map })) or {}
end

local function world(p)
    if not (p and ns.nav and ns.nav.ToWorld) then return nil end
    local cont, wx, wy = ns.nav:ToWorld(p.map, p.x, p.y)
    return cont and { cont = cont, wx = wx, wy = wy } or nil
end

-- The run's entrance: the wing's own door, else the nearest of the dungeon's.
local function entranceOf(run, from)
    local d = dungeons[run.dungeon]
    local list = (run.wing and d.wingEntrance[run.wing]) or d.entrances
    local best, bd
    for _, e in ipairs(list or {}) do
        local p = areaPoint(e[1], e[2], e[3])
        local w = world(p)
        local dd = (from and w and from.cont == w.cont) and ((from.wx - w.wx) ^ 2 + (from.wy - w.wy) ^ 2) or math.huge
        if p and (not best or dd < bd) then best, bd = p, dd end
    end
    return best
end

function D.QuestingRate()
    local r = D.RateFrom(charData("xpSamples"), time())
    if r then return r, false end
    return ns.xpValue.Estimate(UnitLevel("player")) * 6, true
end

-- Breadcrumbs to the run's pickups and lead-ins you could take: not done,
-- none of the target's breadcrumbs in your log, your level, for you, and a
-- giver Flow can find. { { id, name, level, leadsTo, at = world point } }.
local function breadcrumbsFor(run, ctx)
    local out, seen = {}, {}
    local function open(bq)
        for _, p in ipairs(bq.preQuestGroup or {}) do if not ctx.done[p] then return false end end
        local single = bq.preQuestSingle or {}
        local any = #single == 0
        for _, p in ipairs(single) do if ctx.done[p] then any = true break end end
        for _, x in ipairs(bq.exclusiveTo or {}) do if ctx.done[x] or ctx.log[x] then return false end end
        return any
    end
    local function consider(targetId)
        local target = quest(targetId)
        local list = target and target.breadcrumbs
        local qdb = db()
        if list == nil and target and qdb and qdb.QueryQuestSingle then
            local ok, l = pcall(qdb.QueryQuestSingle, targetId, "breadcrumbs")
            list = ok and l or nil
        end
        if type(list) ~= "table" then return end
        for _, b in ipairs(list) do if ctx.log[b] then return end end
        for _, b in ipairs(list) do
            local bq = not seen[b] and not ctx.done[b] and quest(b)
            seen[b] = true
            if bq and (bq.requiredLevel or 0) <= ctx.level and open(bq) and D.Eligible(bq) then
                local at = world(starterPoints(bq)[1])
                if at then
                    out[#out + 1] = { id = b, name = bq.name, level = bq.level, leadsTo = target.name, at = at }
                end
            end
        end
    end
    for _, id in ipairs(run.pickups) do consider(id) end
    for _, st in ipairs(run.leadIns) do consider(st.id) end
    return out
end

-- Pure: where a dungeon's quests (levels minQ..maxQ) sit against your level.
-- "now": the Dungeons list; "low": every quest more than D.FLOOR levels below
-- you (Lower level dungeons, 0.35.492: "I would like to complete one of the
-- quests in an old dungeon that is now too low level for me"); "high": later.
function D.Band(minQ, maxQ, level)
    if (maxQ or 0) < level - D.FLOOR then return "low" end
    if (minQ or 99) > level + D.LEVEL_ABOVE then return "high" end
    return "now"
end

-- A dungeon's level range: its quests' levels (any faction's), widened by
-- its wings' bosses (D.WINGS). -> lo, hi or nil (Questie knows neither).
-- (Forever's own dungeons have no creature levels in Questie: their quests
-- are all there is.)
-- (0.35.957) That is Flow's own guess, and it's what read "Blackrock Depths
-- 1-60". The game's own levels come first (DungeonLevels.lua): what its group
-- finder lists now, else what it listed on an earlier day or for another
-- player, and only then this guess. Every reader asks dungeonRange / D.Levels.
local function guessRange(d)
    local lo, hi = d.minQ, d.maxQ
    for _, w in ipairs(wingsOf(d) or {}) do lo, hi = D.MergeRange(lo, hi, w.lo, w.hi) end
    return lo, hi
end
-- -> lo, hi, from ("game", "learned", "shared", "guess").
local function resolved(key, wing, lo, hi)
    local DL = ns.dungeonLevels
    if DL and DL.Of then
        local ok, l, h, from = pcall(DL.Of, key, wing, lo, hi)
        if ok and l then return l, h, from end
    end
    if lo then return lo, hi or lo, "guess" end
    return nil
end
-- (26.52.73) A dungeon in wings reaches over all of them: the game lists "Scarlet Monastery" as level 30 and its
-- wings as 30-38 up to 38-46, so the whole read "30", and at 37 it counted as below you.
local function dungeonRange(d)
    local lo, hi, from = resolved(d.key, nil, guessRange(d))
    for _, w in ipairs(wingsOf(d) or {}) do
        local wl, wh = resolved(d.key, w.name, w.lo, w.hi)
        lo, hi = D.MergeRange(lo, hi, wl, wh)
    end
    return lo, hi, from
end
-- A dungeon's levels (wing: one wing's), whoever asks. guessLo, guessHi: the
-- asker's own guess (a run's quests); without one, Flow's for the dungeon.
-- -> lo, hi, from, or nil when nothing is known.
function D.Levels(key, wing, guessLo, guessHi)
    local d = dungeons and dungeons[key]
    if not guessLo and d then
        if wing then
            for _, w in ipairs(wingsOf(d) or {}) do if w.name == wing then guessLo, guessHi = w.lo, w.hi end end
        else
            return dungeonRange(d)
        end
    end
    return resolved(key, wing, guessLo, guessHi)
end
-- What Flow would say by itself, for DungeonLevels.lua to set beside the
-- game's: { { key, name, lo, hi, quests, wings = { { name, title, lo, hi } } } }, or nil (no index yet).
function D.LevelGuesses()
    if not dungeons then return nil end
    local out = {}
    for key, d in pairs(dungeons) do
        local lo, hi = guessRange(d)
        local e = { key = key, name = d.name, lo = lo, hi = hi, quests = #d.ids, wings = {} }
        for _, w in ipairs(wingsOf(d) or {}) do e.wings[#e.wings + 1] = { name = w.name, title = w.title, lo = w.lo, hi = w.hi } end
        out[#out + 1] = e
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end
-------------------------------------------------------------------------------
-- Does a dungeon's quest fit your level? (26.52.43)
--
-- "flow did not suggest I take ancient gurubashi idol, should I take it?" A level 40 quest for The Drowned City,
-- which the game gives as level 35 to 42, offered to a level 36: left alone five times, "4 above your level, and Flow
-- takes up to 2". That limit (Quest levels) is for the quests you do on your own, where the quest's level is its mobs'.
-- A dungeon's quest is done with a group, in there, so the dungeon's levels decide, and the level the game lets you
-- take it at. One rule, D.Fit, asked by the route, auto accept, the reasons, the zone counts, Flow Dungeon Quests and
-- Flow Quest Log (most of them through ns.quests.LevelFits). It is the Dungeons list's own rule (D.Band): a dungeon
-- that starts up to D.LEVEL_ABOVE above you is on that list, and so are its quests.
-- A raid's quest, one done outside though it's filed under a dungeon, and a dungeon with no known levels have no
-- answer here: Quest levels decides, as for any quest.
-------------------------------------------------------------------------------
-- Raids Questie lists with the dungeons (by area).
D.RAIDS = { [1977] = true, [2159] = true, [2677] = true, [2717] = true, [3428] = true, [3429] = true, [3456] = true }

-- Pure: o = { name, lo, hi (its levels), min (the level the game gives the quest from), level (yours) }
-- -> nil (no levels known), or { ok, name, lo, hi, from (the level it's offered from), words (its levels), why (not ok) }
function D.FitOf(o)
    if not (o and o.lo and o.level) then return nil end
    local lo, hi = o.lo, math.max(o.hi or o.lo, o.lo)
    local fit = { name = tostring(o.name or "The dungeon"), lo = lo, hi = hi, from = math.max(1, lo - D.LEVEL_ABOVE, o.min or 0) }
    fit.words = string.format("%s is for level %s", fit.name, lo == hi and tostring(lo) or (lo .. " to " .. hi))
    fit.ok = D.Band(lo, hi, o.level) ~= "high" and (o.min or 0) <= o.level
    if not fit.ok then fit.why = string.format("%s (Flow takes its quests from level %d)", fit.words, fit.from) end
    return fit
end
-- Pure: is a dungeon quest above you for this run? e: { level, fits }: the dungeon's answer when it has one, else its own level.
function D.EntryHigh(e, level, above)
    if e.fits ~= nil then return e.fits == false end
    return (e.level or 0) > level + (above or D.LEVEL_ABOVE)
end
-- Pure: is a quest done outside dungeon areas ({ [area] = true })? spawns: a list of where the things it asks for are
-- ({ [area] = ... } each). Nothing placed: no.
function D.DoneOutside(spawns, areas)
    local placed = false
    for _, s in ipairs(spawns or {}) do
        for area in pairs(s) do
            if areas[area] then return false end
            placed = true
        end
    end
    return placed
end

local fitPlace = {}   -- [quest id] = { min, wings = { names }, name, raid = true (Quest levels decides) }, or false: done outside its dungeon
local function placeOf(id, top, d)
    local p = fitPlace[id]
    if p ~= nil then return p end
    local q = quest(id)
    if not q then return false end
    p = false
    local qdb = db()
    local okR, raid = pcall(function() return qdb and qdb.IsRaidQuest and qdb.IsRaidQuest(id) end)
    local spawns = {}
    local function add(it) if it and type(it.spawns) == "table" then spawns[#spawns + 1] = it.spawns end end
    local function object(n) add(n and ns.quests:QuestieGet("GetObject", n)) end
    for _, o in ipairs(q.ObjectiveData or {}) do
        if o.Type == "monster" then add(npc(o.Id))
        elseif o.Type == "object" then object(o.Id)
        elseif o.Type == "killcredit" then for _, n in ipairs(o.IdList or {}) do add(npc(n)) end
        elseif o.Type == "item" and o.Id then
            for _, n in ipairs(droppers(o.Id)) do add(npc(n)) end
            local it = ns.quests:QuestieGet("GetItem", o.Id)
            for _, n in ipairs(it and it.objectDrops or {}) do object(n) end
        end
    end
    if not D.DoneOutside(spawns, d.areas) then
        p = { min = q.requiredLevel, wings = {}, name = d.name, raid = (D.RAIDS[top] or okR and raid) and true or nil }
        for _, w in ipairs(wingsFor(id, q, d)) do p.wings[#p.wings + 1] = w.name; p.name = w.title or (d.name .. " " .. w.name) end
        if #p.wings > 1 then p.name = d.name end
    end
    fitPlace[id] = p
    return p
end
-- A quest's dungeon: placeOf's answer and the dungeon's key, or nil (no dungeon's, or done outside it).
local function dungeonFor(id)
    if type(id) ~= "number" then return nil end
    if indexState == "none" then buildIndex() end
    local top = indexState == "ready" and dungeonOfId[id]
    local d = top and dungeons[top]
    local p = d and placeOf(id, top, d)
    if p then return p, top, d end
end
-- Its levels. A quest over several wings goes by all of them together: you can begin it in the lowest.
local function levelsFor(p, top, d)
    local lo, hi
    for _, w in ipairs(p.wings) do
        local l, h = D.Levels(top, w)
        lo, hi = D.MergeRange(lo, hi, l, h)
    end
    if not lo then lo, hi = dungeonRange(d) end
    return lo, hi
end
-- (26.52.74) The dungeon a quest of your log is done in: its name, or false when everything it asks for is outside
-- (Vorrel's Revenge: given in Scarlet Monastery, done in Alterac Mountains), or nil (no dungeon's).
-- (26.52.110) While Questie's dungeons are still being read, the seconds after a reload, where it's done isn't known yet:
-- its name, not "outside" (the Flow Tracker's dungeon group and the map's next quest left it out until then).
function D.DoneIn(id)
    local name = D.Of(id)
    if not name or not quest(id) then return name end
    return D.DoneSay(name, indexState == "ready", dungeonFor(id) ~= nil)
end
-- Pure: name: the dungeon it's filed under; ready: all dungeons read; inside: something it asks for is in there.
function D.DoneSay(name, ready, inside)
    if not name or not ready then return name end
    return inside and name or false
end
-- (26.52.74) A dungeon's wings by name, whatever tells them apart (their bosses, or their own doors):
-- { { name, title = the run's name } }, or nil.
function D.WingNames(key)
    local d = dungeons and dungeons[key]
    local out, seen = {}, {}
    local function add(name, title)
        if not seen[name] then seen[name] = true; out[#out + 1] = { name = name, title = title or (d.name .. " " .. name) } end
    end
    if not d then return nil end
    for _, w in ipairs(wingsOf(d) or {}) do add(w.name, w.title) end
    if #out == 0 then
        for w in pairs(d.wingEntrance or {}) do add(w) end
        table.sort(out, function(a, b) return a.name < b.name end)
    end
    return #out > 1 and out or nil
end
-- The wing a creature or person stands in, or nil: a boss or a person Flow knows (D.WINGS), else the area Questie
-- files it under (Dire Maul).
function D.WingOfNpc(key, id)
    for _, w in ipairs(D.WINGS[key] or {}) do
        for _, list in ipairs({ w.bosses, w.people or {} }) do
            for _, n in ipairs(list) do if n == id then return w.name end end
        end
    end
    local who = npc(id)
    for area in pairs(who and who.spawns or {}) do if D.WING[area] then return D.WING[area] end end
    return nil
end
-- (26.52.74) Who a quest starts with, what it needs and where that is, and who takes it: read from Questie as it's
-- asked. "I'm supposed to get the wedding ring from Vorrel, and we saw him down here, but we don't know how we
-- actually get the ring." -> { giver = place, item = the thing that starts it, drops = { places },
--   needs = { { what, from = { places } } }, ender = place }, a place { id, name, inside, wing, zone, elite }, or nil
function D.QuestParts(id)
    local q, top = quest(id), dungeonOfId[id]
    local d = top and dungeons and dungeons[top]
    if not q then return nil end
    local function place(n, isObject)
        local who
        if isObject then who = ns.quests:QuestieGet("GetObject", n) else who = npc(n) end
        if type(who) ~= "table" then return nil end
        local p = { id = not isObject and n or nil, name = who.name, elite = (tonumber(who.rank) or 0) >= 1 or nil }
        local zone
        for area in pairs(who.spawns or {}) do
            if d and d.areas[area] then p.inside = true elseif not zone or area < zone then zone = area end
        end
        if p.inside then p.wing = p.id and ns.dungeonWings and ns.dungeonWings.WingOf(top, p.id) or nil
        elseif zone then p.zone = ns.quests:ZoneName(zone) end
        return p.name and p or nil
    end
    local function dropped(item)
        local out = {}
        for _, n in ipairs(droppers(item)) do out[#out + 1] = place(n) end
        local it = ns.quests:QuestieGet("GetItem", item)
        for _, n in ipairs(it and it.objectDrops or {}) do out[#out + 1] = place(n, true) end
        return out, it and it.name or nil
    end
    local parts = { needs = {} }
    local s = q.Starts or {}
    if s.NPC and s.NPC[1] then parts.giver = place(s.NPC[1])
    elseif s.GameObject and s.GameObject[1] then parts.giver = place(s.GameObject[1], true)
    elseif s.Item and s.Item[1] then parts.drops, parts.item = dropped(s.Item[1]) end
    for i, o in ipairs(q.ObjectiveData or {}) do
        local from, what = {}, nil
        if o.Type == "monster" and o.Id then from[1] = place(o.Id)
        elseif o.Type == "object" and o.Id then from[1] = place(o.Id, true)
        elseif o.Type == "killcredit" then for _, n in ipairs(o.IdList or {}) do from[#from + 1] = place(n) end
        elseif o.Type == "item" and o.Id then from, what = dropped(o.Id) end
        if what or #from > 0 then parts.needs[#parts.needs + 1] = { what = what, from = from, i = i, type = o.Type } end
    end
    local fin = ns.quests.FinisherOf(q)
    if fin.NPC and fin.NPC[1] then parts.ender = place(fin.NPC[1])
    elseif fin.GameObject and fin.GameObject[1] then parts.ender = place(fin.GameObject[1], true) end
    return parts
end
-- (26.52.120, DungeonLeft.lua) A quest done in a dungeon: what it needs (QuestParts' needs) and the wings it has
-- something in (none: a dungeon without wings, or not known). nil: Questie doesn't say, or isn't read yet.
function D.NeedsOf(id)
    local p = dungeonFor(id)
    if not p then return nil end
    local parts = D.QuestParts(id)
    return { needs = parts and parts.needs or {}, wings = p.wings }
end
-- A boss that isn't always there (Questie's rank: 2 a rare elite, 4 a rare).
function D.IsRare(id)
    local n = npc(id)
    local rank = n and tonumber(n.rank)
    return rank == 2 or rank == 4
end
-- D.FitOf for a quest at your level (level: another's), or nil when no dungeon decides.
function D.Fit(id, level)
    local p, top, d = dungeonFor(id)
    if not p or p.raid then return nil end
    local lo, hi = levelsFor(p, top, d)
    return D.FitOf({ name = p.name, lo = lo, hi = hi, min = p.min, level = level or UnitLevel("player") })
end
-- The same as a yes or no with the reason, or nil when no dungeon decides.
function D.Fits(id)
    local fit = D.Fit(id)
    if not fit then return nil end
    return fit.ok, fit.why
end
-- Is the quest data still being read for its dungeons? (WhereNext.lua waits for it.)
function D.Indexing()
    if indexState == "none" then buildIndex() end
    return indexState == "building"
end

-------------------------------------------------------------------------------
-- Is it for one of your dungeon runs? (26.52.44)
--
-- 26.52.43 made Ancient Gurubashi Idol a step because The Drowned City fits a level 36: "actually I don't have that
-- dungeon selected so maybe not". A dungeon you haven't picked (put on your route: D:Prepare) brings none of its quests:
-- no step, and so no auto accept, whatever zones you picked. The quest says so when it's offered, and taking it yourself
-- is fine. Raids too. The quests to take before a crossing (D.BeforeSea) are the one exception, as they were.
-------------------------------------------------------------------------------
-- Pure: is one of your runs (keys: "<dungeon>:<wing>") for this dungeon, and one of these wings? A run or a quest with no
-- wing goes with any of them.
function D.PickedIn(keys, top, wings)
    for _, key in ipairs(keys or {}) do
        local t, wing = tostring(key):match("^([^:]*):?(.*)$")
        if t == tostring(top) then
            if wing == "" or #(wings or {}) == 0 then return true end
            for _, w in ipairs(wings) do if w == wing then return true end end
        end
    end
    return false
end
-- Pure: why a quest for a dungeon you haven't picked isn't a step. fits: D.Fit's ok (nil: no dungeon's levels decide).
function D.UnpickedWords(name, lo, hi, fits)
    local levels = lo and string.format(" (level %s)", (hi or lo) <= lo and tostring(lo) or (lo .. " to " .. hi)) or ""
    return string.format("it's for %s%s, which %s", tostring(name or "a dungeon"), levels,
        fits == false and "is above your level and isn't one of your dungeon runs" or "isn't one of your dungeon runs")
end
-- Is a quest for one of these runs' dungeons (LeanLog.lua: the runs that wait)?
function D.PickedOf(id, keys)
    local p, top = dungeonFor(id)
    return p ~= nil and D.PickedIn(keys, top, p.wings) or false
end
-- nil: not a dungeon's quest, or for a run of yours; else { name, words }. While the quest data is still being read for
-- its dungeons, one the game tags as a dungeon's gives { reading = true }, so it isn't a step for a moment and then gone.
function D:Unpicked(id)
    if D.Indexing() then
        local qdb = db()
        local ok, tagged = pcall(function() return qdb and qdb.IsDungeonQuest and qdb.IsDungeonQuest(id) end)
        return ok and tagged and { reading = true } or nil
    end
    local p, top, d = dungeonFor(id)
    if not p or D.PickedIn(self:PreparedKeys(), top, p.wings) or self:Claims(id) then return nil end
    local lo, hi = levelsFor(p, top, d)
    local fit = not p.raid and D.FitOf({ name = p.name, lo = lo, hi = hi, min = p.min, level = UnitLevel("player") }) or nil
    return { name = p.name, words = D.UnpickedWords(p.name, lo, hi, fit and fit.ok) }
end

-- Pure: "Hand it in back here, to Mazu'kon.", or nil when someone else takes it in (or several do).
--   starts, ends: the NPCs that give it and take it in ({ ids })
function D.BackHere(starts, ends, name)
    if not (starts and ends and starts[1] and #ends == 1 and ends[1] == starts[1]) then return nil end
    return string.format("Hand it in back here%s: you come back with it after the run.", name and (", to " .. name) or "")
end
-- What the step to take a dungeon's quest adds: the dungeon's levels, and whether it brings you back. {} for any other.
function D.PickupLines(id)
    local fit, q = D.Fit(id), quest(id)
    if not (fit and q) then return {} end
    local out = { fit.words .. "." }
    local g = starterNPC(q)
    out[#out + 1] = D.BackHere(q.Starts and q.Starts.NPC, ns.quests.FinisherOf(q).NPC, g and g.name)
    return out
end

D._dungeonRange = function(key)   -- (tests)
    local d = dungeons and dungeons[key]
    if not d then return nil end
    return dungeonRange(d)
end

-- Where a run's entrance is, in words ("Tirisfal Glades, northeast of
-- Brill"): its zone, and the nearest town with an inn Flow knows (the
-- "innkeeper" registry, Hearth.lua; their places from Questie). Cached.
local inns
local function innPoints()
    if inns then return inns end
    inns = {}
    for _, inn in ns:Each("innkeeper") do
        local n = inn.id and npc(inn.id)
        for zone, spots in pairs(n and n.spawns or {}) do
            local s = type(spots) == "table" and spots[1]
            local p = s and s[1] and s[1] > 0 and areaPoint(zone, s[1], s[2])
            local w = p and world(p)
            if w then inns[#inns + 1] = { town = inn.town or inn.zone, wx = w.wx, wy = w.wy, cont = w.cont } break end
        end
    end
    return inns
end
-- (26.53.107) The town a spot is in: the nearest one with an inn, within so many yards (nil: none).
function D.TownNear(cont, wx, wy, yards)
    local best, bd
    for _, inn in ipairs(wx and innPoints() or {}) do
        if inn.cont == cont then
            local dd = math.sqrt((inn.wx - wx) ^ 2 + (inn.wy - wy) ^ 2)
            if dd <= yards and (not bd or dd < bd) then best, bd = inn.town, dd end
        end
    end
    return best
end
function D.WhereOfRun(run)
    local e = run and run.entrance
    if not e then return nil end
    local zone = D.ZoneOfRun(run)
    local w = world(e)
    local best, bd
    for _, inn in ipairs(w and innPoints() or {}) do
        if inn.cont == w.cont then
            local dd = math.sqrt((inn.wx - w.wx) ^ 2 + (inn.wy - w.wy) ^ 2)
            if dd <= D.TOWN_YARDS and (not bd or dd < bd) then best, bd = inn, dd end
        end
    end
    if best and best.town == zone then
        -- (A dungeon in a city: which side of it.)
        return D.WhereText(zone, best.town, D.Compass(e.x - 0.5, e.y - 0.5))
    end
    local dir
    if best and ns.nav and ns.nav.Offset then
        local okO, east, south = pcall(ns.nav.Offset, ns.nav, { map = e.map, wx = best.wx, wy = best.wy }, w.wx, w.wy)
        if okO then dir = D.Compass(east, south) end
    end
    return D.WhereText(zone, best and best.town, dir, bd)
end

-- One dungeon's quests with each counted once (DungeonFirst.lua DF.Twins): the quest data has some under several numbers.
-- list: { { id, name, state, info } } -> those to go by. The rest are kept for the diagnostics, and so a second number of a
-- quest the run picks up isn't a step of its own beside it.
D.twins = {}   -- { [dungeon] = { { id = the one gone by, ids = { all }, told = the quest data rules the others out } } }
function D.Once(top, list)
    local kept, groups = ns.dungeonFirst.Twins(list, quest, function(q)
        local all = {}
        for _, p in ipairs(peopleOf(q.Starts)) do all[#all + 1] = p.key end
        table.sort(all)
        return #all > 0 and table.concat(all, ",") or nil
    end, function(id) return D.TakeNow(quest(id) or {}) end)
    D.twins[top] = #groups > 0 and groups or nil
    return kept
end
-- The other numbers of a quest the run goes by, or {}.
function D.TwinsOf(id)
    for _, g in ipairs(D.twins[dungeonOfId[id] or ""] or {}) do if g.id == id then return g.ids end end
    return {}
end

-- low: the lower level dungeons instead (none of whose quests is in your log:
-- those are in the usual list), with every quest counted whatever its level.
-- rest (26.53.55): may stop here for the next frame (runSpread); nil: in one go.
-- ahead (26.53.314): those above you that start up to D.AHEAD levels up, for the quests of a run to come (AutoDungeons.lua): each
-- quest you can have already counts, whatever the dungeon's levels say.
D.AHEAD = 4
local function compute(low, rest, ahead)
    rest = rest or function() end
    local level = UnitLevel("player")
    local Q = ns.quests
    questCache = {}
    local done = setmetatable({}, { __index = function(_, id) return Q:IsCompleted(id) end })
    local ctx = { get = quest, done = done, log = Q:LogIds(), level = level, eligible = D.Eligible, unknown = giverUnknown,
                  dungeonOf = function(id) return dungeonOfId[id] end, fits = D.Fits }
    local entries = {}
    local relevantTops = {}
    local inLog, handIn = logState()
    for top, d in pairs(dungeons) do
        -- (0.35.929: the band of the dungeon's whole range, its wings' bosses too:
        -- a wing at your level counts though the dungeon's quests are above you.)
        local dlo, dhi = dungeonRange(d)
        local band = D.Band(dlo, dhi, level)
        local relevant = #d.ids > 0 and band == "now"
        if not relevant then
            for _, id in ipairs(d.ids) do if ctx.log[id] then relevant = true break end end
        end
        if low then relevant = #d.ids > 0 and band == "low" and not relevant end
        if ahead then relevant = #d.ids > 0 and band == "high" and dlo ~= nil and dlo <= level + D.AHEAD end
        if relevant then
            relevantTops[top] = d
            ctx.maxSteps = D:LongLeadIns(top) and D.LONG_STEPS or D.MAX_STEPS
            ctx.inside = function(q) return startsInside(q, d) end
            ctx.atEntrance = function(q) return giverAtEntrance(q, d) end
            ctx.handIn = handIn(d)
            if ahead then
                ctx.fits = function(id)
                    local ok = D.Fits(id)
                    if ok == false and dungeonOfId[id] == top then return true end
                    return ok
                end
            end
            d.takers = nil
            local mine = {}
            for _, id in ipairs(d.ids) do
                rest()
                local q = quest(id)
                if q and (q.level or 0) > 0 then
                    local ok, st, info = pcall(D.State, q, ctx)
                    if ok then mine[#mine + 1] = { id = id, name = q.name, state = st, info = info } end
                end
            end
            for _, m in ipairs(D.Once(top, mine)) do
                rest()
                local q = quest(m.id)
                local fits, fitWords = D.Fits(m.id)
                if ahead and fits == false then fits = true end
                for _, e in ipairs(D.WingEntries({ id = m.id, name = q.name, level = q.level, dungeon = top, fits = fits, fitWords = fitWords,
                    dungeonName = d.name, state = m.state, info = m.info, low = band == "low" or nil }, wingsFor(m.id, q, d, inLog[m.id]))) do
                    entries[#entries + 1] = e
                end
            end
        end
    end
    local out, finished, empty = D.CutRuns(entries, level, level - D.FLOOR)
    -- (0.35.929) A wing none of your quests falls in is a run of its own too, empty:
    -- every wing at your level is listed, whatever its quests.
    local have = {}
    for _, list in ipairs({ out, finished, empty }) do
        for _, run in ipairs(list) do have[run.key] = run end
    end
    for top, d in pairs(relevantTops) do
        for _, w in ipairs(wingsOf(d) or {}) do
            local run = D.NewRun(top, d.name, w.name, w.title)
            if not have[run.key] then run.empty = true; empty[#empty + 1] = run; have[run.key] = run end
        end
    end
    -- Each run's level range (its quests, its wing's bosses); the empty ones
    -- are kept when that range fits you (in the lower level list: below you).
    local function setRange(run)
        local d = dungeons[run.dungeon]
        local wing
        for _, w in ipairs(run.wing and d and wingsOf(d) or {}) do if w.name == run.wing then wing = w end end
        local glo, ghi = D.RunRange(run, wing and wing.lo, wing and wing.hi)
        if not glo and d and not run.wing then glo, ghi = guessRange(d) end
        -- (0.35.957) The game's levels for the dungeon or the wing when it gives them; the run's own
        -- quests and bosses are the guess. run.levelsFrom says which.
        run.lo, run.hi, run.levelsFrom = resolved(run.dungeon, run.wing, glo, ghi)
    end
    local fits = {}
    for _, list in ipairs({ out, finished, empty }) do for _, run in ipairs(list) do setRange(run) end end
    for _, run in ipairs(empty) do
        if run.lo and D.Band(run.lo, run.hi, level) == (low and "low" or "now") then fits[#fits + 1] = run end
    end
    table.sort(fits, function(a, b)
        if a.lo ~= b.lo then return a.lo < b.lo end
        return tostring(a.name) < tostring(b.name)
    end)
    empty = fits
    -- (0.35.493: "it says all done, 6 quests, and I can't select anything in
    -- it anymore ... let me go to the entrance in case I want to meet friends
    -- there." A finished dungeon gets its entrance and the rest too.)
    local all = {}
    for _, run in ipairs(out) do all[#all + 1] = run end
    for _, run in ipairs(finished) do all[#all + 1] = run end
    for _, run in ipairs(empty) do all[#all + 1] = run end
    for _, run in ipairs(all) do run.low, run.ahead = low or nil, ahead end
    local rate, estimated = D.QuestingRate()
    local here = ns.nav and ns.nav:PlayerPos()
    local from = here and { cont = here.cont, wx = here.wx, wy = here.wy }
    local times = charData("dungeonTimes")
    for _, run in ipairs(all) do
        rest()
        run.entrance = entranceOf(run, from)
        local okW, where = pcall(D.WhereOfRun, run)
        run.where = okW and where or nil
        local stops = {}
        for _, id in ipairs(run.pickups) do
            local w = world(starterPoints(quest(id) or {})[1])
            if w then stops[#stops + 1] = w end
        end
        for _, st in ipairs(run.leadIns) do
            local w = world(starterPoints(quest(st.id) or {})[1])
            if w then stops[#stops + 1] = w end
        end
        run.breadcrumbs = D.NearStops(breadcrumbsFor(run, ctx), stops, D.BREADCRUMB_YARDS)
        for _, b in ipairs(run.breadcrumbs) do stops[#stops + 1] = b.at end
        run.gatherMinutes = from and D.GatherMinutes(from, stops, world(run.entrance)) or #stops * D.STOP_MINUTES
        local t = times[run.dungeon]
        run.runMinutes = (t and t.avg) or D.RUN_MINUTES
        run.worth = D.Worth(run, { level = level, rate = rate, runMinutes = run.runMinutes,
            gatherMinutes = run.gatherMinutes, estimate = ns.xpValue.Estimate, share = ns.xpValue.Share,
            worth = function(id, lv, me) return (ns.xpValue.Worth(id, lv, me, ns.quests:InLog(id))) end })
        run.estimatedRate = estimated
    end
    table.sort(out, function(a, b) return (a.worth.ratio or 0) > (b.worth.ratio or 0) end)
    if ahead then return out end
    if low then D.lowFinished, D.lowEmpty = finished, empty else D.finished, D.empty = finished, empty end
    return out
end

-- Timed in /flow perf ("dungeon runs"): it reads every dungeon's quests.
local timedCompute = (ns.perf and ns.perf.Wrap) and ns.perf.Wrap("dungeon runs", compute) or compute

-- (26.53.55) A few ms a frame, out of a fight: it was 20 to 74 ms in one, whenever a quest changed. The last list stands
-- meanwhile; when it's whole, a run you've ticked has its steps gathered again.
D.SPREAD_MS = 3
local working = {}   -- { [low] = its handle }
local function runSpread(low, done, ahead)
    local which = ahead and "ahead" or low
    if working[which] then return end
    working[which] = ns.perf.Spread("dungeon runs", function(breathe) return compute(low, breathe, ahead) end, function(ok, r)
        working[which] = nil
        if ok then done(r)
        else
            if not which then D.dirty = true end
            ns:Log("quests", (ahead and "higher level " or low and "lower level " or "") .. "dungeon runs failed: " .. tostring(r))
        end
    end, function(_, go)
        local function look() if InCombatLockdown() then ns.perf.Later(1, look) else go() end end
        ns.perf.Later(0, look)
    end)
    working[which].ms = D.SPREAD_MS
end

-- (26.53.314) The dungeons you grow into next (compute's ahead), or nil while they're read. Read over frames only, and again once
-- a minute at most: nothing but Auto's choice asks (AutoDungeons.lua). D.ahead is the last list, D.aheadGen counts them.
D.AHEAD_EVERY = 60
function D:Ahead()
    if not self:Runs() then return nil end
    local level, now = UnitLevel("player"), GetTime()
    if D.aheadFor ~= level then D.ahead = nil end
    if (not D.ahead or D.aheadOf ~= D.gen and now - (D.aheadAt or 0) > D.AHEAD_EVERY) and not InCombatLockdown() then
        local gen = D.gen
        runSpread(false, function(r) D.ahead, D.aheadFor, D.aheadOf, D.aheadAt, D.aheadGen = r, level, gen, now, (D.aheadGen or 0) + 1 end, true)
    end
    return D.ahead
end

-- The runs at your level (best first), or nil while Questie's data is read.
function D:Runs()
    if not self:Available() then return nil end
    if indexState == "none" then buildIndex() end
    if indexState ~= "ready" then return nil end
    if (self.dirty or not runs) and not InCombatLockdown() and GetTime() - lastCompute > 3 and not ns.routeReady.TooEarly() then
        lastCompute = GetTime()
        if ns.planJob.On() then
            if working[false] then return runs end   -- (still at it; what changed since comes after)
            D.dirty = false
            local at = GetTime()
            runSpread(false, function(r)
                runs, D.gen, D.madeAt = r, (D.gen or 0) + 1, at
                if #D:PreparedKeys() > 0 and ns.nav.RequestCollect then ns.nav.RequestCollect("dungeon list ready") end
            end)
            return runs
        end
        local ok, r = pcall(timedCompute)
        if ok then runs, self.dirty = r, false; D.gen, D.madeAt = (D.gen or 0) + 1, lastCompute
        else ns:Log("quests", "dungeon runs failed: " .. tostring(r)) end
    end
    return runs
end

-- The lower level dungeons with a quest left for you (worked out when asked
-- for: the menu's Lower level dungeons, or a low run on your route), or nil
-- while Questie's data is read.
-- wait (26.53.55): nil is fine till it's worked out (the route's own look-up); without it the first list is made at once, for a menu.
local lowRuns, lowGen = nil, nil
function D:LowRuns(wait)
    if not self:Runs() then return nil end
    if (not lowRuns or lowGen ~= D.gen) and not InCombatLockdown() then
        if (lowRuns or wait) and ns.planJob.On() then
            local gen = D.gen
            runSpread(true, function(r)
                lowRuns, lowGen = r, gen
                D.lowMade = (D.lowMade or 0) + 1   -- (the open window looks again: DW:Signature)
                -- (26.53.236: each time, when a run of yours is one of these: its steps stayed those of the log before.)
                if D:LowPrepared() and ns.nav.RequestCollect then ns.nav.RequestCollect("dungeon list ready") end
            end)
            return lowRuns
        end
        local ok, r = pcall(compute, true)
        if ok then lowRuns, lowGen = r, D.gen; D.lowMade = (D.lowMade or 0) + 1
        else ns:Log("quests", "lower level dungeon runs failed: " .. tostring(r)) end
    end
    return lowRuns
end

-- Is a run on your route one of the lower level dungeons (or not known among the others)?
function D:LowPrepared()
    local usual = {}
    for _, list in ipairs({ runs or {}, D.finished or {}, D.empty or {} }) do for _, run in ipairs(list) do usual[run.key] = true end end
    for _, key in ipairs(D:PreparedKeys()) do if not usual[key] then return true end end
    return false
end
-- When the working out of the runs on your route, as they're known now, began (GetTime()); nil: not worked out yet.
function D:RunsFrom()
    if not self:Runs() or not D.madeAt then return nil end
    if D:LowPrepared() then
        self:LowRuns(true)
        if not lowRuns or lowGen ~= D.gen then return nil end   -- (made after the others, from as much)
    end
    return D.madeAt
end

function D:Run(key)
    if not key then return nil end
    for _, run in ipairs(self:Runs() or {}) do if run.key == key then return run end end
    for _, run in ipairs(self:LowRuns(true) or {}) do if run.key == key then return run end end
    for _, run in ipairs(D.finished or {}) do if run.key == key then return run end end
    for _, run in ipairs(D.lowFinished or {}) do if run.key == key then return run end end
    -- (0.35.929: a dungeon or wing with no quest for you, at your level or below it.)
    for _, run in ipairs(D.empty or {}) do if run.key == key then return run end end
    for _, run in ipairs(D.lowEmpty or {}) do if run.key == key then return run end end
    for _, run in ipairs(D.ahead or {}) do if run.key == key then return run end end
end

-- Every run at your level: those with quests (best first), then the ones
-- without a quest for you (lowest first). (/flow dungeons <name>)
function D:AtLevel()
    local out = {}
    for _, run in ipairs(self:Runs() or {}) do out[#out + 1] = run end
    for _, run in ipairs(D.empty or {}) do out[#out + 1] = run end
    return out
end

-- Every dungeon Questie names, A to Z (Flow Dungeon Map's list). {} without Questie.
function D:AllNames()
    local out, seen = {}, {}
    if not self:Available() then return out end
    if indexState == "none" then buildIndex() end
    for _, d in pairs(dungeons or {}) do
        if type(d.name) == "string" and d.name ~= "" and not seen[d.name] then
            seen[d.name] = true
            out[#out + 1] = d.name
        end
    end
    table.sort(out)
    return out
end

-- Every dungeon Questie names, with what Flow knows of each: { { key, name, quests, lo, hi, from } }, one a name
-- (Questie has two Scholomances: the one with quests, else with levels). {} without Questie. (DungeonNow.lua's list)
function D:Every()
    if not self:Available() then return {} end
    if indexState == "none" then buildIndex() end
    local by = {}
    for key, d in pairs(dungeons or {}) do
        if type(d.name) == "string" and d.name ~= "" then
            local lo, hi, from = dungeonRange(d)
            local e, had = { key = key, name = d.name, quests = #d.ids, lo = lo, hi = hi, from = from }, by[d.name]
            if not had or e.quests > had.quests or (e.quests == had.quests and e.lo and not had.lo) then by[d.name] = e end
        end
    end
    local out = {}
    for _, e in pairs(by) do out[#out + 1] = e end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Every dungeon the index knows, in the order you'd come to them (lowest
-- quests first, then by name): { { key, name, minQ, maxQ, quests } }, or
-- nil while Questie or the index isn't ready. (The Dungeon Quests window's
-- list; D:AllNames is the names alone, for the map.)
-- (26.53.7) And one with no quest Flow knows when this game itself gives its levels (Demon Fall Canyon): it exists
-- here, and the list is every dungeon. A name only Questie has, with no levels, isn't in it (Icecrown Citadel).
-- Pure: is it one of those? e: { quests, lo, from (D.Levels) }; zone: its area is an outdoor zone (Westfall).
function D.InThisGame(e, zone)
    if (e.quests or 0) > 0 then return true end
    return e.lo ~= nil and e.from ~= nil and e.from ~= "guess" and not zone
end
-- Is the dungeon's area an outdoor zone of the same name? (Westfall, which the game's group finder lists too.)
local function outdoors(key, name)
    local map = type(key) == "number" and ns.quests:UiMapForArea(key) or nil
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map) or nil
    return info ~= nil and info.mapType == 3 and info.name == name   -- (3: a zone; a dungeon's own map is 4)
end
function D:Catalog()
    if not self:Available() then return nil end
    if indexState == "none" then buildIndex() end
    if indexState ~= "ready" then return nil end
    local out, bare, named = {}, {}, {}
    for key, d in pairs(dungeons) do
        if #d.ids == 0 then
            bare[#bare + 1] = d
        else
            named[D.Plain(d.name)] = true
            -- (0.35.957) lo, hi: the dungeon's levels as the game has them (D.Levels): the list's order and
            -- what it shows; minQ, maxQ stay its quests' levels.
            local lo, hi, from = dungeonRange(d)
            out[#out + 1] = { key = key, name = d.name, minQ = d.minQ, maxQ = d.maxQ, quests = #d.ids, lo = lo, hi = hi, levelsFrom = from }
        end
    end
    -- (Questie has a second Scholomance, with no quests: one a name.)
    for _, d in ipairs(bare) do
        local plain = D.Plain(d.name)
        if plain ~= "" and not named[plain] then
            local lo, hi, from = dungeonRange(d)
            if lo and D.InThisGame({ quests = 0, lo = lo, from = from }, outdoors(d.key, d.name)) then
                named[plain] = true
                out[#out + 1] = { key = d.key, name = d.name, quests = 0, lo = lo, hi = hi, levelsFrom = from }
            end
        end
    end
    table.sort(out, function(a, b)
        local la, lb = a.lo or a.minQ, b.lo or b.minQ
        if la and lb and la ~= lb then return la < lb end
        if la and not lb then return true end
        if lb and not la then return false end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- The minimap frame's dungeon marker (MinimapFrame.lua). A dungeon's entrance
-- nearest `from` ({ cont, wx, wy }: Nav:PlayerPos), from Questie's own
-- entrance data (the same entranceOf a run uses): { map, x, y, name }, or nil
-- while Questie or the index isn't ready or the dungeon has no entrance.
-- wing (26.53.33): by that wing's own door, when it has one (InsideView.lua: where you come out).
-- It never starts the index build (that reads all of Questie's quests): the
-- marker waits for whatever asked for the dungeons first. One dungeon's few
-- entrances are looked at, never the whole list; the caller keeps the answer.
function D:EntranceFor(key, from, wing)
    if key == nil or indexState ~= "ready" then return nil end
    local d = dungeons and dungeons[key]
    if not d then return nil end
    local p = entranceOf({ dungeon = key, wing = wing }, from)
    if not p then return nil end
    return { map = p.map, x = p.x, y = p.y, name = d.name }
end

-- One dungeon's quests, all of them, whatever their state: the entries
-- compute() would make for that dungeon alone, its wings merged into one
-- list. (D:Runs cuts this trip's runs; the Dungeon Quests window wants the
-- whole dungeon — the quests above and below you too.) Reading only: the
-- states are D.State's, worked out with the same ctx compute() builds;
-- nothing here decides what a quest is. Returns a run-shaped table
--   { dungeon, name, list = { every quest entry }, done, entrance }
-- or nil while Questie or the index isn't ready. Cached until the runs
-- are worked out again (D.gen moves, or the log changes: D.dirty).
-- breathe (26.53.220): called after each quest, for a job that reads it a few ms a frame (P.Spread's).
local questLists = {}
function D:QuestList(key, breathe)
    if not self:Available() then return nil end
    if indexState == "none" then buildIndex() end
    if indexState ~= "ready" then return nil end
    local d = dungeons[key]
    if not d then return nil end
    local cached = questLists[key]
    if cached and cached.gen == (D.gen or 0) and not D.dirty then return cached.run end
    local gen = D.gen or 0
    local level = UnitLevel("player")
    local Q = ns.quests
    local done = setmetatable({}, { __index = function(_, id) return Q:IsCompleted(id) end })
    local maxSteps = D.MAX_STEPS
    if D:LongLeadIns(key) then maxSteps = D.LONG_STEPS end
    local inLog, handIn = logState()
    local ctx = { get = quest, done = done, log = Q:LogIds(), level = level, eligible = D.Eligible,
                  dungeonOf = function(id) return dungeonOfId[id] end, fits = D.Fits,
                  maxSteps = maxSteps, handIn = handIn(d), unknown = giverUnknown,
                  inside = function(q) return startsInside(q, d) end,
                  atEntrance = function(q) return giverAtEntrance(q, d) end }
    local mine, list, doneCount = {}, {}, 0
    for _, id in ipairs(d.ids) do
        local q = quest(id)
        if q and (q.level or 0) > 0 then
            local ok, st, info = pcall(D.State, q, ctx)
            if ok then mine[#mine + 1] = { id = id, name = q.name, state = st, info = info } end
        end
        if breathe then breathe() end
    end
    for _, m in ipairs(D.Once(key, mine)) do
        local id, q = m.id, quest(m.id)
        -- (26.52.39: one row, naming every wing it has something in.)
        local names = {}
        for _, w in ipairs(wingsFor(id, q, d, inLog[id])) do names[#names + 1] = w.name end
        local fits, fitWords = D.Fits(id)
        list[#list + 1] = { id = id, name = q.name, level = q.level, state = m.state, info = m.info, fits = fits, fitWords = fitWords,
            wing = #names > 0 and table.concat(names, ", ") or nil }
        if m.state == "done" then doneCount = doneCount + 1 end
        if breathe then breathe() end
    end
    local here = ns.nav and ns.nav:PlayerPos()
    local from
    if here then from = { cont = here.cont, wx = here.wx, wy = here.wy } end
    local run = { dungeon = key, name = d.name, list = list, done = doneCount,
                  entrance = entranceOf({ dungeon = key }, from) }
    -- (Kept as of when it was begun: what changed since asks for it again.)
    if D:Runs() then questLists[key] = { gen = gen, run = run } end
    return run
end

-- (26.53.9) Pure: how many of a run's quests are a reason for Flow to suggest it: not those far below you.
function D.Fresh(run) return (run.count or 0) - (run.grey or 0) end
-- The one run worth suggesting: at least MIN_QUESTS quests and THRESHOLD x
-- your questing rate. Only the best.
function D:Best()
    local best
    for _, run in ipairs(self:Runs() or {}) do
        local r = run.worth.ratio
        if D.Fresh(run) >= D.MIN_QUESTS and r and r >= D.THRESHOLD and (not best or r > best.worth.ratio) then best = run end
    end
    return best
end

-- (26.52.51) The runs on your route now: a route mode's (Flow Planner, RouteMode.lua) while one is on, else those you
-- prepared. Every reader asks here; only what you prepare by hand writes nav.dungeonRun.
function D.RunRec() return ns.routeMode.Ask("runs") or ns.db.nav.dungeonRun end
function D:Prepared() local rec = D.RunRec() return rec and rec.key end
-- (26.53.314) The run the dungeon key and the minimap's button are about: one on your route, else the best (Auto: the one it has in mind).
function D:KeyRun()
    if ns.autoDungeons.On() then return ns.autoDungeons.KeyRun() end
    local key = self:Prepared()
    return key and self:Run(key) or self:Best()
end

-- Several runs at once (0.35.476). "Just like we have the zones, I think
-- dungeons should be selectable. It seems like you can only have one or the
-- other ... I should be able to do multiples." There was one prepared run:
-- preparing a second dropped the first, so two dungeons could never be on your
-- route together, on "With my questing" or in a custom route. Now the run you
-- prepared last is the first of a set (dungeonRun.key, as before: the map, the
-- key badge and the "only" tick go by it), and the others stay beside it
-- (dungeonRun.also = { [key] = { dungeon, name } }). Every one of them puts
-- its quests and its entrance on your route.
-- Pure: the keys of a saved run record, the one prepared last first.
function D.KeysOf(rec)
    local out, seen = {}, {}
    if type(rec) ~= "table" then return out end
    if rec.key then out[1] = rec.key; seen[rec.key] = true end
    local rest = {}
    for key in pairs(type(rec.also) == "table" and rec.also or {}) do
        if not seen[key] then rest[#rest + 1] = key; seen[key] = true end
    end
    table.sort(rest, function(a, b) return tostring(a) < tostring(b) end)
    for _, key in ipairs(rest) do out[#out + 1] = key end
    return out
end
-- Pure: the record with `key` (and what it is) put first; the one that was first stays beside it.
function D.WithRun(rec, key, dungeon, name)
    local also = {}
    for k, v in pairs(type(rec) == "table" and type(rec.also) == "table" and rec.also or {}) do also[k] = v end
    if type(rec) == "table" and rec.key and rec.key ~= key then also[rec.key] = { dungeon = rec.dungeon, name = rec.name } end
    also[key] = nil
    return { key = key, dungeon = dungeon, name = name, also = also }
end
-- Pure: the record without `key`; another of the set takes its place when it was first.
function D.WithoutRun(rec, key)
    if type(rec) ~= "table" then return {} end
    local also = {}
    for k, v in pairs(type(rec.also) == "table" and rec.also or {}) do
        if k ~= key then also[k] = v end
    end
    if rec.key ~= key then
        return { key = rec.key, dungeon = rec.dungeon, name = rec.name, also = also }
    end
    local nextKey = D.KeysOf({ also = also })[1]
    if not nextKey then return {} end
    local v = also[nextKey]
    also[nextKey] = nil
    return { key = nextKey, dungeon = v.dungeon, name = v.name, also = also }
end
function D:PreparedKeys() return D.KeysOf(D.RunRec()) end
function D:IsPrepared(key)
    if key == nil then return false end
    for _, k in ipairs(self:PreparedKeys()) do if k == key then return true end end
    return false
end
-- Takes one run off your route; the others stay.
function D:Unprepare(key, more)
    ns.db.nav.dungeonRun = D.WithoutRun(ns.db.nav.dungeonRun, key)
    D.GoIn(key, false)
    if not ns.db.nav.dungeonRun.key then ns.db.nav.dungeonOnly = nil end
    ns.routeMode.Ask("setRun", key, false)   -- (a run you tick by hand while a route mode is on: in both)
    if not more then
        if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
        D.TicksChanged()
    end
end
-- (26.53.7) A dungeon ticked or unticked: Flow Dungeon Map's list, when it's open, shows it at once.
function D.TicksChanged()
    if ns.dungeonWindow and ns.dungeonWindow.RouteChanged then ns.dungeonWindow.RouteChanged() end
end

-- more: another follows at once, so the route is gathered after the last one only.
function D:Prepare(key, more)
    local run = self:Run(key)
    if not run then return end
    local function gather()
        if more then return end
        if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
        D.TicksChanged()
    end
    ns.routeMode.Ask("setRun", key, true)   -- (first: whether you had ticked it is known to it)
    ns.db.nav.dungeonRun = D.WithRun(ns.db.nav.dungeonRun, key, run.dungeon, run.name)
    D.GoIn(key, D.NothingLeft(run))
    if D.NothingLeft(run) then
        ns:Print(string.format("%s: %s; the route takes you to its entrance%s.", run.name,
            (run.next or 0) + #(run.toolong or {}) > 0 and "none of its quests can be done now" or "your quests there are all done",
            run.where and (" (" .. run.where .. ")") or ""))
        gather()
        return
    end
    if run.empty then
        ns:Print(string.format("%s: no quests for you there; the route takes you to its entrance%s.", run.name,
            run.where and (" (" .. run.where .. ")") or ""))
        gather()
        return
    end
    local extra = {}
    if #run.leadIns > 0 then extra[#extra + 1] = string.format("%d to get first", #run.leadIns) end
    if #run.breadcrumbs > 0 then extra[#extra + 1] = string.format("%d on the way", #run.breadcrumbs) end
    ns:Print(string.format("%s: %d to pick up%s, then the entrance. The route takes you to each.", run.name,
        #run.pickups + #run.leadIns + #run.breadcrumbs,
        #extra > 0 and (" (" .. table.concat(extra, ", ") .. ")") or ""))
    for _, line in ipairs(D.QuestLines(run, D.QuestInfo)) do ns:Print("  " .. line) end
    gather()
end

function D:Cancel()
    local keys = self:PreparedKeys()
    ns.db.nav.dungeonRun, ns.db.nav.dungeonGo = {}, nil
    ns.db.nav.dungeonOnly = nil
    for _, key in ipairs(keys) do ns.routeMode.Ask("setRun", key, false) end
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
    D.TicksChanged()
end

-- The dungeon a quest is filed under: its name, or nil (not a dungeon's, or
-- the index isn't built yet).
function D.Of(questID)
    local t = questID and dungeonOfId[questID]
    local d = t and dungeons and dungeons[t]
    return d and d.name or nil
end

-- (0.35.689) The dungeon a step is for: its key in the dungeon list, or nil. A dungeon run's own steps
-- ("dungeon:<dungeon>:<wing>") and any step of a quest filed under a dungeon.
function D.TopOfGoal(goal, topOf)
    if type(goal) ~= "table" or type(goal.key) ~= "string" then return nil end
    local top = goal.key:match("^dungeon:([^:]+)")
    if top then return tonumber(top) or top end
    local qid = tonumber(goal.key:match("^pickup:(%d+)$") or goal.key:match("^(%d+):"))
    return qid and (topOf or function(id) return dungeonOfId[id] end)(qid) or nil
end

-- Pure (0.35.689): the step card's lines for a dungeon. "When I'm clicking on a step ... it should
-- tell me what dungeon it's for ... I'm right next to that dungeon, it's telling me to go in: let's make
-- sure I have all the quests now." name: the dungeon's; runs: its runs (D.CutRuns' shape, one a wing);
-- nameOf(id) -> a quest's name.
D.NOTE_MAX = 4   -- quests named on a line; the rest counted
-- (26.52.63) named: "Why it's here" on the same card names the dungeon already (WhyHere.lua): not a second time.
function D.StepNoteLines(name, runs, nameOf, named)
    if not name then return {} end
    local out = {}
    if not named then out[1] = "|cffffd200Dungeon:|r " .. name end
    if not (runs and #runs > 0) then return out end
    local function names(ids)
        local list = {}
        for i, id in ipairs(ids) do
            if i > D.NOTE_MAX then list[#list + 1] = string.format("and %d more", #ids - D.NOTE_MAX) break end
            list[#list + 1] = tostring(nameOf(id) or ("quest " .. tostring(id)))
        end
        return table.concat(list, ", ")
    end
    local ready, pick, inside, lead, opens, waits, unknown, later, done = {}, {}, {}, {}, {}, {}, {}, 0, 0
    local seen = {}   -- (26.52.39: a quest over several wings is in several runs, and named once)
    local function put(list, id) if not seen[id] then seen[id] = true; list[#list + 1] = id end end
    for _, run in ipairs(runs) do
        for _, id in ipairs(run.ready or {}) do put(ready, id) end
        for _, id in ipairs(run.pickups or {}) do put(pick, id) end
        for _, id in ipairs(run.inside or {}) do put(inside, id) end
        for _, id in ipairs(run.unknown or {}) do put(unknown, id) end
        for _, st in ipairs(run.leadIns or {}) do put(lead, st.id) end
        for _, u in ipairs(run.opens or {}) do put(opens, u.id) end
        for _, u in ipairs(run.waits or {}) do put(waits, u.id) end
        later = later + (run.next or 0)
        done = done + (run.done or 0)
    end
    if #ready > 0 then out[#out + 1] = string.format("|cff66ff66In your log (%d):|r %s", #ready, names(ready)) end
    if #pick > 0 then out[#out + 1] = string.format("|cffff9933Not picked up yet (%d):|r %s", #pick, names(pick)) end
    if #lead > 0 then out[#out + 1] = string.format("|cffff9933Lead-ins to do first (%d):|r %s", #lead, names(lead)) end
    if #opens > 0 then out[#out + 1] = string.format("|cffff9933Opens when you hand in a finished one (%d):|r %s", #opens, names(opens)) end
    if #waits > 0 then out[#out + 1] = string.format("|cffff9933Opens after one you're on (%d):|r %s", #waits, names(waits)) end
    if #inside > 0 then out[#out + 1] = string.format("Given inside (%d): %s", #inside, names(inside)) end
    if #unknown > 0 then out[#out + 1] = string.format("Flow doesn't know who gives %s: %s", #unknown == 1 and "it" or "them", names(unknown)) end
    if #pick == 0 and #lead == 0 and #opens == 0 then
        out[#out + 1] = "|cff66ff66You have every quest for it you can take now.|r"
    else
        out[#out + 1] = "Flow menu, Dungeons: the dungeon run gathers them before you go in."
    end
    if later > 0 or done > 0 then
        out[#out + 1] = string.format("|cff999999%s%s%s|r", later > 0 and string.format("%d for a later level", later) or "",
            (later > 0 and done > 0) and "; " or "", done > 0 and string.format("%d done", done) or "")
    end
    return out
end

-- (0.35.692, DungeonPlan.lua) A dungeon by its name: its areas ({ [areaID] = true }) and key, or nil.
function D.AreasOf(name)
    for key, d in pairs(dungeons or {}) do
        if d.name == name then return d.areas, key end
    end
    return nil
end

-- The runs (every wing, at your level, lower, or finished) of one dungeon.
function D:RunsOf(top)
    local out = {}
    for _, list in ipairs({ self:Runs() or {}, D.finished or {}, self:LowRuns() or {}, D.lowFinished or {} }) do
        for _, run in ipairs(list) do if run.dungeon == top then out[#out + 1] = run end end
    end
    return out
end

ns:Register("stepNote", "dungeon", { order = 20, lines = function(goal)
    local top = D.TopOfGoal(goal)
    local d = top and dungeons and dungeons[top]
    if not d then return nil end
    local named = false
    for _, r in ipairs(D.WhyRuns(goal)) do if r.dungeon == top then named = true end end
    return D.StepNoteLines(d.name, D:RunsOf(top), function(id) local q = quest(id) return q and q.name end, named)
end })

-- (26.52.63) What a quest is to a run, from the lists its steps are made of. Pure.
-- -> "own" (one of its quests), "before" (it comes before one of them), "opens" (finished: handing it in opens one),
--    "crumb" (it leads to one), or nil; and the quest it leads to: its number, its name when the run has it
function D.RoleIn(run, id)
    for _, q in ipairs(run.quests or {}) do if q == id then return "own" end end
    for _, u in ipairs(run.opens or {}) do
        for _, st in ipairs(u.steps or {}) do if st.id == id then return "opens", u.id, u.name end end
    end
    for _, u in ipairs(run.unlocks or {}) do
        for _, st in ipairs(u.steps or {}) do if st.id == id then return "before", u.id, u.name end end
    end
    for _, st in ipairs(run.leadIns or {}) do if st.id == id then return "before", nil, st.unlocks end end
    for _, b in ipairs(run.breadcrumbs or {}) do if b.id == id then return "crumb", nil, b.leadsTo end end
    return nil
end
-- The runs on your route a step is for: { { name, wing, dungeon, role (D.RoleIn's, or "entrance"), other (a quest's name) } }.
-- (Not one whose steps a custom route leaves out: D.OnRouteNow, as the source of the steps asks it.)
function D.WhyRuns(goal)
    local out, keys = {}, D:PreparedKeys()
    if #keys == 0 or type(goal) ~= "table" or type(goal.key) ~= "string" then return out end
    local F = ns.focus
    local custom = F.Active()
    local anyLine = custom and F.AnyDungeon() or false
    local at, id = goal.key:match("^dungeon:(.+)$"), F.QuestOf(goal.key)
    for _, key in ipairs(keys) do
        local run = (at == nil and id or at == key) and D.OnRouteNow(custom, anyLine, anyLine and F.HasDungeon(key)) and D:Run(key) or nil
        if run then
            local role, other, name = "entrance", nil, nil
            if not at then role, other, name = D.RoleIn(run, id) end
            if role then
                if other and not name then local q = quest(other); name = q and q.name or ("quest " .. tostring(other)) end
                out[#out + 1] = { name = run.name, wing = run.wing, dungeon = run.dungeon, role = role, other = name }
            end
        end
    end
    -- (The step was made for a run whose lists have been worked out again since: what it was made for stands.)
    if #out == 0 and goal.forRun then out[1] = goal.forRun end
    return out
end

-- "(D)" on every dungeon step (0.35.521: "Can we have the dungeon steps have
-- a (D) somewhere?"): a dungeon run's pickups and its entrance, and any step
-- for a quest filed under a dungeon (its pickup, its objectives, its hand-in),
-- wherever the step is listed (Flow Tracker, Flow Router, the map), the way
-- "[Elite] " marks an elite one. At the end, so nothing that reads a step's
-- first words is thrown. Pure but for the lookup, which the tests pass in.
D.TAG = " (D)"
function D.IsDungeonStep(goal, of)
    if type(goal) ~= "table" then return false end
    if goal.provider == "dungeon" or (type(goal.key) == "string" and goal.key:find("^dungeon:")) then return true end
    local key = goal.key
    local qid = type(key) == "string" and tonumber(key:match("^pickup:(%d+)$") or key:match("^(%d+):")) or nil
    return qid ~= nil and (of or D.Of)(qid) ~= nil
end
function D.Tag(list, of)
    local n = 0
    for _, g in ipairs(list or {}) do
        if D.IsDungeonStep(g, of) then
            g.dungeonStep = true
            local text = g.text
            if type(text) == "string" and text:sub(-#D.TAG) ~= D.TAG then g.text = text .. D.TAG; n = n + 1 end
        end
    end
    return n
end

function D:GoToEntrance(key)
    local run = self:Run(key)
    if run and run.entrance then ns.waypoint:Set(run.entrance.map, run.entrance.x, run.entrance.y, run.name) end
end

-- The prepared run's pickups and lead-ins: the pickups provider leaves
-- these to us (so they're tagged with the dungeon and not listed twice).
local claimedFor, claimed = nil, {}
function D:Claims(id)
    for _, s in ipairs(self:SeaPicks()) do if s.id == id then return true end end   -- (26.52.39: D.BeforeSea's, below)
    local keys = self:PreparedKeys()
    if #keys == 0 then return false end
    -- (Every run on your route claims its own: 0.35.476. Worked out again when the set, or a run's list, changes.)
    local runs, sig = {}, {}
    -- (One that waits its turn, LeanLog.lua, claims its own quests only: one that opens them is an ordinary quest meanwhile.)
    local first = ns.leanLog.Others()
    for _, key in ipairs(keys) do
        local run = self:Run(key)
        if run then runs[#runs + 1] = run; sig[#sig + 1] = tostring(run) end
    end
    sig[#sig + 1] = first and first.key or ""
    local now = table.concat(sig, "|")
    if now ~= claimedFor then
        claimedFor, claimed = now, {}
        for _, run in ipairs(runs) do
            for _, q in ipairs(run.pickups or {}) do
                claimed[q] = true
                for _, twin in ipairs(D.TwinsOf(q)) do claimed[twin] = true end
            end
            local mine = not ns.leanLog.RunWaits(run.key)
            for _, st in ipairs(mine and run.leadIns or {}) do claimed[st.id] = true end
            for _, b in ipairs(mine and run.breadcrumbs or {}) do claimed[b.id] = true end
        end
    end
    return claimed[id] == true
end

-------------------------------------------------------------------------------
-- Inside: the route shows only the dungeon's quests
-------------------------------------------------------------------------------

local function currentDungeon()
    if not dungeons then return nil end
    local inside, kind = ns.inside.Where()
    if not inside or kind ~= "party" then return nil end
    return D.KeyNamed((ns.inside.Info()))
end
-- A dungeon or a raid by the name the game gives it. -> its key, or nil
-- (26.53.81) Kept for each name: every look at where you are asks it, and it went through every area of every dungeon.
local keyNamed, keyNamedOf = {}, nil
local keyOf
function D.KeyNamed(name)
    if not (name and dungeons) then return nil end
    if keyNamedOf ~= dungeons then keyNamed, keyNamedOf = {}, dungeons end
    if D.Indexing() then return keyOf(name) end   -- (their areas are still coming in)
    if keyNamed[name] == nil then keyNamed[name] = keyOf(name) or false end
    return keyNamed[name] or nil
end
function keyOf(name)
    for key, d in pairs(dungeons) do
        if d.name == name then return key end
        for area in pairs(d.areas) do
            if C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(area) == name then return key end
        end
    end
end

D.Current = currentDungeon   -- (the key of the dungeon you're in, or nil)
function D.NameOf(key) local d = key and dungeons and dungeons[key] return d and d.name or nil end

-------------------------------------------------------------------------------
-- Walking in: which of this dungeon's quests you have, and which you don't
-------------------------------------------------------------------------------
-- "While I was in that dungeon there were some quests I missed: how can we
-- prevent that? It would be great if it showed, when zoning in to an
-- instance, the quests missing for that one." (0.35.211) Said once in chat
-- when you enter (and kept in the log); /flow dungeon says it again.
-- Bosses and where they stand aren't here yet: Flow has no dungeon maps.

-- Pure: this dungeon's quests, split. ids: its quests; get(id) -> quest;
-- inLog[id]; done(id); eligible(q) -> bool; level: yours.
--   -> have (names in your log), missing ({ id, name, level, from })
function D.EnterSplit(ids, get, inLog, done, eligible, level)
    local have, missing = {}, {}
    for _, id in ipairs(ids or {}) do
        local q = get(id)
        if q and q.name then
            if inLog[id] then
                have[#have + 1] = q.name
            elseif not done(id) and eligible(q) and (not level or (q.requiredLevel or 0) <= level) then
                missing[#missing + 1] = { id = id, name = q.name, level = q.level, from = q.from }
            end
        end
    end
    table.sort(have)
    table.sort(missing, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return have, missing
end

-- Pure: the lines to say. max: how many missing quests are named.
function D.EnterLines(name, have, missing, max)
    max = max or 6
    local out = {}
    if #have == 0 and #missing == 0 then return out end
    out[1] = string.format("%s: %d of its quests in your log%s", name, #have, #have > 0 and (": " .. table.concat(have, ", ")) or "")
    if #missing > 0 then
        local names = {}
        for i = 1, math.min(max, #missing) do
            local m = missing[i]
            names[i] = m.name .. (m.from and (" (" .. m.from .. ")") or "")
        end
        out[2] = string.format("Not in your log (%d): %s%s", #missing, table.concat(names, "; "),
            #missing > max and string.format("; and %d more", #missing - max) or "")
        out[3] = "Some may need an earlier quest first. Leave and pick them up, or ask your group to share them."
    end
    return out
end

function D.HereLines()
    local here = currentDungeon()
    local d = here and dungeons and dungeons[here]
    if not d then return {}, nil end
    local Q = ns.quests
    local function get(id)
        local q = quest(id)
        if not q then return nil end
        local giver = starterNPC(q)
        return { name = q.name, level = q.level, requiredLevel = q.requiredLevel, raw = q, from = giver and giver.name or nil }
    end
    local have, missing = D.EnterSplit(d.ids, get, Q:LogIds(), function(id) return Q:IsCompleted(id) end,
        function(q) local ok, yes = pcall(D.Eligible, q.raw); return ok and yes == true end, UnitLevel("player"))
    return D.EnterLines(d.name, have, missing), here
end

local saidFor
local function onEnter()
    local ok, lines, here = pcall(D.HereLines)
    if not ok then ns:Log("quests", "dungeon entry check failed: " .. tostring(lines)) return end
    if not here then saidFor = nil return end
    if here == saidFor then return end
    saidFor = here
    -- (26.52.120: what's yours to do in this wing is said by DungeonLeft.lua, a line for each thing: not the names twice.)
    local theirs = ns.dungeonLeft.Says(here)
    for i, l in ipairs(lines) do
        if i == 1 and not theirs then ns:Print(l)
        elseif i == 2 and theirs then ns:Print(tostring(D.NameOf(here)) .. ": " .. l:sub(1, 1):lower() .. l:sub(2))
        elseif i > 1 then print("  " .. l) end
        ns:Log("quests", "dungeon entry: " .. l)
    end
    -- (DungeonVisit.lua: your last run here, and the bosses this visit has beaten already.)
    local V, DB = ns.dungeonVisit, ns.dungeonBosses
    if V and V.Lines then
        local okI, inst = pcall(function() return DB and DB.InstanceOf(here) end)
        local okV, extra = pcall(V.Lines, here, okI and inst and inst.bosses and #inst.bosses or nil)
        for i, l in ipairs(okV and extra or {}) do
            if i == 1 and #lines == 0 then ns:Print(here .. ": " .. l) else print("  " .. l) end
            ns:Log("quests", "dungeon entry: " .. l)
        end
    end
end
for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
    ns:On(ev, function() if C_Timer then ns.perf.After(4, onEnter) end end)
end
ns.commands.dungeon = function()
    local ok, lines, here = pcall(D.HereLines)
    if not ok then ns:Print("dungeon check failed: " .. tostring(lines)) return end
    if not here then ns:Print("you're not in a dungeon Flow knows (it says this dungeon's quests when you walk in)") return end
    if #lines == 0 then ns:Print("no quests of this dungeon for you that Flow knows of") return end
    for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else print("  " .. l) end end
end

local function questOf(key)
    return tonumber(key:match("^(%d+):") or key:match("^pickup:(%d+)$") or "")
end

-- Does step g stay on the route inside dungeon `here`? Its quests, your own
-- waypoint, a party member's quests and the shared party route.
-- (A shared party step's key is "party:<id>"; it has no kind.)
function D.KeepInside(g, here, dungeonOf)
    local k = g.key or ""
    local id = questOf(k)
    return (id ~= nil and dungeonOf(id) == here) or k:find("^user:") ~= nil or k:find("^help:") ~= nil
        or k:find("^party:") ~= nil
end

function D:FilterInside(list)
    local here = currentDungeon()
    if not here then return list end
    local out = {}
    local function dungeonOf(id) return dungeonOfId[id] end
    for _, g in ipairs(list) do
        if D.KeepInside(g, here, dungeonOf) then out[#out + 1] = g end
    end
    -- None of your quests here are filed under this dungeon: keep the route.
    for _, g in ipairs(out) do
        local id = g.key and questOf(g.key)
        if id then return out end
    end
    return list
end

-------------------------------------------------------------------------------
-- Route: Dungeon run (the Route menu). Only the prepared run's steps: its
-- pickups and entrance, the objectives and turn-ins of its quests in your log
-- (with their unlock and on-the-way quests), your waypoint and the party's.
-------------------------------------------------------------------------------

function D:RunOnly() return ns.db.nav.dungeonOnly == true and self:Prepared() ~= nil and not ns.routeMode.On() end

-- Route: Dungeon run for `key` (else the run you prepared, else the best
-- one); false turns it off (the run stays prepared).
function D:SetRunOnly(key)
    if key == false then
        ns.db.nav.dungeonOnly = nil
        if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
        return
    end
    key = key or self:Prepared() or (self:Best() and self:Best().key)
    if not key then
        ns:Print("no dungeon run to follow: open Dungeons in the Route menu and prepare one")
        return
    end
    ns.db.nav.dungeonOnly = true
    if self:Prepared() ~= key then self:Prepare(key)
    elseif ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
end

-- Its tick in the Route menu, under what the route includes (Menu.lua); nil
-- without Questie's dungeons. A tick, not one of several routes (the three
-- routes became ticks in 0.35.157): on, only the run's steps stay, whatever
-- else is ticked; click it again for your ticks back.
function D:RouteItem()
    if not self:Available() then return nil end
    local key = self:Prepared()
    local name = key and D.RunRec().name
    if not name then
        local best = self:Best()
        name = best and best.name
    end
    if not name then
        return { text = "|cff777777Only the dungeon run|r", disabled = true, tip = "Prepare a run first: under Dungeons, in this menu." }
    end
    return { text = "Only the dungeon run: " .. name, checked = self:RunOnly(),
             tip = "Only this run's steps: its quests, then the entrance. Click again to go back to what you ticked above.",
             func = function() if self:RunOnly() then self:SetRunOnly(false) else self:SetRunOnly() end end }
end

-- (26.53.9) A run you put on your custom route, or first, by hand: with nothing left of its quests, its entrance is the step.
function D:Asked(key)
    if D.NothingLeft(self:Run(key)) then D.GoIn(key, true) end
end

-- Every quest the run needs: the ones it counts, their unlocks, lead-ins and
-- the quests on the way.
function D.RunIds(run)
    local ids = {}
    for _, id in ipairs(run.quests or {}) do ids[id] = true end
    for _, st in ipairs(run.leadIns or {}) do ids[st.id] = true end
    for _, u in ipairs(run.unlocks or {}) do
        for _, st in ipairs(u.steps or {}) do ids[st.id] = true end
    end
    for _, b in ipairs(run.breadcrumbs or {}) do ids[b.id] = true end
    return ids
end

-- Getting ready for the run (0.35.263). "When I say I'm going to do the
-- dungeon, it should also have me hit the trainer, maybe the bank, and get
-- prepped: I don't want to miss my class training while I'm in Thunder Bluff
-- for the dungeon quest." The dungeon route used to drop everything but the
-- run's own steps. It keeps the errands now: training that's waiting (class
-- spells, a profession tier, a weapon skill), selling and repairing, and
-- your bank. They're planned in with the run's steps, so the one in the
-- town the run takes you to is done on the way.
D.PREP_PROVIDERS = { merchant = true, repair = true, banker = true, weaponskill = true }
-- Pure: is this step an errand to do before a run?
function D.IsPrep(g)
    if not g then return false end
    if D.PREP_PROVIDERS[g.provider or ""] then return true end
    local k = g.key or ""
    return k:find("^train:") ~= nil
end
function D:PrepOn() return ns.db.nav.dungeonPrep ~= false end

-- Does step g stay on Route: Dungeon run? ids = D.RunIds(run). prep: keep
-- the errands too (nil: as the setting says).
function D.KeepForRun(g, ids, prep)
    if g.provider == "dungeon" then return true end
    if prep and D.IsPrep(g) then return true end
    local k = g.key or ""
    local id = questOf(k)
    if id then return ids[id] == true end
    return k:find("^user:") ~= nil or k:find("^help:") ~= nil or k:find("^party:") ~= nil
end

function D:FilterOnly(list)
    if not self:RunOnly() then return list end
    local run = self:Run(self:Prepared())
    if not run then return list end
    local ids, out = D.RunIds(run), {}
    for _, g in ipairs(list) do
        if D.KeepForRun(g, ids, self:PrepOn()) then out[#out + 1] = g end
    end
    return out
end

-- The route only plans the continent you're on, so a run whose quest givers
-- are across the sea would show nothing. These say where they are: map pins
-- (MapOverlay.lua), rows in the Flow Router and the arrow's text.
D.CONTINENTS = { [0] = "Eastern Kingdoms", [1] = "Kalimdor" }

-- How to cross to continent `to` (Classic: zeppelins for the Horde, boats for
-- the Alliance, Booty Bay - Ratchet for anyone).
function D.TravelHint(to, faction)
    if to == 1 then
        if faction == "Horde" then
            return "Zeppelin to Orgrimmar: the tower outside Undercity (Tirisfal Glades) or Grom'gol (Stranglethorn Vale)."
        elseif faction == "Alliance" then
            return "Boat from Menethil Harbor (Wetlands) to Auberdine or Theramore."
        end
        return "Boat from Booty Bay to Ratchet."
    elseif to == 0 then
        if faction == "Horde" then
            return "Zeppelin from the tower outside Orgrimmar (Durotar) to Undercity or Grom'gol."
        elseif faction == "Alliance" then
            return "Boat from Auberdine (Darkshore) or Theramore to Menethil Harbor."
        end
        return "Boat from Ratchet to Booty Bay."
    end
end

-- The run's steps with no spot on continent `cont`: { { goal, cont } }. With
-- Route: Dungeon run every step counts (the route holds nothing else);
-- otherwise only the run's own (pickups, entrance).
function D:AwayGoals(goals, cont)
    local out = {}
    if not (cont and self:Prepared()) then return out end
    local only = self:RunOnly()
    for _, g in ipairs(goals or {}) do
        if (only or g.provider == "dungeon") and not g.anywhere then
            local here, there = false, nil
            for _, pt in ipairs(g.points or {}) do
                if pt.cont == cont then here = true break end
                there = there or pt.cont
            end
            if not here and there then out[#out + 1] = { goal = g, cont = there } end
        end
    end
    return out
end

-- What the arrow says when nothing on your continent is left but the run's
-- steps are elsewhere: text, sub; nil when that isn't so.
function D:AwayHint(goals, cont, faction)
    local away = self:AwayGoals(goals, cont)
    if #away == 0 then return nil end
    local to = away[1].cont
    local run = D.RunRec()
    return string.format("%s: %d step%s in %s", (run and run.name) or "Dungeon run", #away,
            #away > 1 and "s" or "", D.CONTINENTS[to] or "another continent"),
        D.TravelHint(to, faction) or "Travel there: they show on its map."
end

-------------------------------------------------------------------------------
-- Route steps for a prepared run
-------------------------------------------------------------------------------

-- Can you pick this quest up now? (ns.quests:Available; true when it can't tell.)
function D.TakeNow(q, available)
    available = available or function(x) return ns.quests:Available(x) end
    local ok, yes = pcall(available, q)
    return not ok or yes ~= false
end

-- Pure: is there still something to do inside? A quest of the run that's in
-- your log and not finished, one to pick up first, or one that starts in
-- there. (0.35.440: "I have one quest that's complete, and I wanted to just
-- wrap that up ... what it actually shows is Enter Ragefire Chasm ... it
-- shouldn't be telling me to go into the instance." With only a finished
-- quest left, the run is its hand-in.)
--   complete(id) -> true when that quest in your log is finished
function D.WorkInside(run, complete)
    if #(run.pickups or {}) + #(run.leadIns or {}) + #(run.inside or {}) + #(run.followups or {}) + #(run.opens or {})
        + #(run.waits or {}) + #(run.unknown or {}) > 0 then return true end   -- (26.53.9: or one that opens after a quest you're on)
    for _, id in ipairs(run.ready or {}) do
        if not complete(id) then return true end
    end
    return false
end

-- (26.53.9) A dungeon with nothing left of its quests, ticked or set by hand: you want to go in anyway (friends, loot), so
-- its entrance is the step, as for one with no quest for you (0.35.929), until you've been. This character's, by run key:
-- nav.dungeonGo. One whose last quest you hand in while it's on your route isn't in it: that one is done.
ns:PerCharacter("nav.dungeonGo")
-- Pure: does ticking this run ask for its entrance alone?
function D.NothingLeft(run) return run ~= nil and not run.empty and (run.count or 0) == 0 end
function D.GoIn(key, on)
    local go = ns.db.nav.dungeonGo or {}
    ns.db.nav.dungeonGo = go
    go[key] = on and true or nil
end
function D.GoingIn(key) return key ~= nil and (ns.db.nav.dungeonGo or {})[key] == true end
-- (26.52.120) Pure: is a quest of a run in your log and not finished? finished: { [id] = true }.
function D.QuestsLeft(run, finished)
    for _, id in ipairs(run and run.ready or {}) do if not finished[id] then return true end end
    return false
end
-- (26.52.120) Pure: your runs once you've been in a dungeon and out of it a while. Every run of that dungeon used to go, the
-- wings you hadn't been in and other dungeons' runs too. Now only a run you were in with nothing of yours left goes.
-- rec: the saved record; key: the dungeon's; runOf(run key) -> the run now, or nil; done(run) -> you were in and it's over.
function D.AfterRun(rec, key, runOf, done)
    for _, k in ipairs(D.KeysOf(rec)) do
        local mine = (k == rec.key and rec) or (rec.also and rec.also[k]) or {}
        if mine.dungeon == key and done(runOf(k)) then rec = D.WithoutRun(rec, k); D.GoIn(k, false) end
    end
    return rec
end

-- (26.52.122: whose things lie in your bank or mail is QuestHeld.lua's.)
-- Where fetching a quest outside the dungeon stands now:
--   "go" it's a step; "had" in your log or done; "skipped" you skipped that step; "noplace" Flow has no spot for who gives
--   it; "cant" not to be had now, and why in a few words; "unread" the quest data doesn't answer yet
function D.FetchState(id)
    local q = quest(id)
    if not q then return "unread" end
    local Q = ns.quests
    if Q:InLog(id) or Q:IsCompleted(id) then return "had" end
    if not D.TakeNow(q) then
        local ok, code, arg = pcall(Q.WhyNot, Q, q)
        return "cant", ok and Q.WhyText(code, arg, UnitLevel("player"), function(other) return (quest(other) or {}).name end) or nil
    end
    if #starterPoints(q) == 0 then return "noplace" end
    if (ns.db.nav.hidden or {})["pickup:" .. id] then return "skipped" end
    return "go"
end
-- What of a run is still to be fetched outside, its own quests first, then those that open one of them:
-- { { id, name, giver, zone, state (D.FetchState's, without "had"), why } }
function D.ToFetch(run)
    local out = {}
    local function add(id, lead)
        local state, why = D.FetchState(id)
        -- (A later part of a lead-in waits for the part before it: that one is the one to fetch.)
        if state == "had" or (lead and state == "cant") then return end
        local i = D.QuestInfo(id)
        out[#out + 1] = { id = id, name = i.name, giver = i.giver, zone = i.zone, state = state, why = why }
    end
    for _, id in ipairs(run and run.pickups or {}) do add(id) end
    for _, st in ipairs(run and run.leadIns or {}) do add(st.id, true) end
    return out
end

-- What the entrance step says when everything outside is done, and with other runs on your route.
D.READY_LINE = "Everything for it is picked up: you're ready to go in."
function D.OthersLine(n)
    return string.format("%d other dungeon%s on your route: go in now, or get %s quests first. The route shows both.",
        n, n == 1 and " is" or "s are", n == 1 and "its" or "their")
end
-------------------------------------------------------------------------------
-- Before you cross: quests for dungeons over there, given here (26.52.39)
--
-- In Thunder Bluff, about to take the boat for Scarlet Monastery's Library, "Compendium of the Fallen" for that very
-- wing was ready to take from an NPC a few steps away, and nothing said so: the run wasn't on the route, and in a
-- city Flow brings in only your class's quests and those that lead into your zones. Coming back for it is a boat, a
-- flight and a boat. So while the route has a crossing, a quest you can take now for a dungeon at your level over
-- there is a step when its giver is close by (D.SEA_MAX of them at most), and further off it's named on the
-- crossing's card instead.
-------------------------------------------------------------------------------
D.SEA_NEAR, D.SEA_STAY = 1000, 1400   -- yards to the giver: a step from here, and until here
D.SEA_MAX = 3
-- Pure: runs: D:Runs(); o = { me, crossTo = { [cont] = true } (the crossings on your route), contOf(run) (its entrance's
-- continent), prepared(key) (its quests are steps already), giver(id) -> { cont, wx, wy } or nil, take(id) (you
-- can take it now), was = { [id] = true } (steps at the last look) }
-- -> the steps ({ id, name, run, d }, nearest first), the ones further off on this continent (the same)
function D.BeforeSea(runs, o)
    local near, far, seen = {}, {}, {}
    for _, run in ipairs(runs or {}) do
        local to = o.contOf(run)
        if to ~= nil and to ~= o.me.cont and o.crossTo[to] and not o.prepared(run.key) then
            for _, id in ipairs(run.pickups or {}) do
                local at = not seen[id] and o.take(id) and o.giver(id) or nil
                if at and at.wx and at.cont == o.me.cont then
                    seen[id] = true
                    local d = math.sqrt((at.wx - o.me.wx) ^ 2 + (at.wy - o.me.wy) ^ 2)
                    local list = d <= ((o.was and o.was[id]) and D.SEA_STAY or D.SEA_NEAR) and near or far
                    list[#list + 1] = { id = id, run = run.name, cont = to, d = d }
                end
            end
        end
    end
    local function byYards(a, b) if a.d ~= b.d then return a.d < b.d end return a.id < b.id end
    table.sort(near, byYards)
    while #near > D.SEA_MAX do far[#far + 1] = table.remove(near) end
    table.sort(far, byYards)
    return near, far
end
-- Pure: the line for the crossing's card, or nil. far: as above; info(id) -> D.QuestInfo's.
function D.SeaLine(far, info)
    if #(far or {}) == 0 then return nil end
    local out = {}
    for i = 1, math.min(#far, 2) do
        local q = info(far[i].id) or {}
        out[i] = string.format("%s (for %s)%s", tostring(q.name or ("quest " .. far[i].id)), tostring(far[i].run),
            q.giver and (" from " .. q.giver .. (q.zone and (", " .. q.zone) or "")) or "")
    end
    return "For dungeons over there, still to be had on this side: " .. table.concat(out, "; ")
        .. (#far > 2 and string.format("; and %d more", #far - 2) or "") .. "."
end
local sea = { at = -10, near = {}, far = {} }
-- The answer now, kept for a second (the pickups source asks for every quest it looks at).
function D:SeaPicks()
    local now = GetTime()
    if now - sea.at < 1 then return sea.near, sea.far end
    sea.at = now
    local N, C, Q = ns.nav, ns.crossings, ns.quests
    local me = N and N.PlayerPos and N:PlayerPos()
    local was, crossTo = {}, {}
    for _, s in ipairs(sea.near) do was[s.id] = true end
    sea.near, sea.far = {}, {}
    local hidden = ns.db.nav.hidden or {}
    for _, g in ipairs(C and C.On() and C.last or {}) do
        if g.toCont ~= nil and not hidden[g.key] then crossTo[g.toCont] = true end
    end
    local custom = ns.focus and ns.focus.Active and ns.focus.Active()
    if not (me and me.wx and next(crossTo)) or custom or self:RunOnly() or not N:Includes("newQuests")
        or (Q.FreeSlots and Q:FreeSlots() == 0) then return sea.near, sea.far end
    sea.near, sea.far = D.BeforeSea(self:Runs(), { me = me, crossTo = crossTo, was = was,
        contOf = function(run) local w = world(run.entrance) return w and w.cont end,
        prepared = function(key) return self:IsPrepared(key) end,
        take = function(id)
            local q = not hidden["pickup:" .. id] and not Q:InLog(id) and quest(id)
            -- (26.52.44: by the quest's own level, as this rule was made: D.Fit would let it bring quests of a dungeon you haven't
            -- picked that it never brought. Everything else about a dungeon quest's level is D.Fit's.)
            -- (26.53.9: nor one far below you: this is Flow's idea, not a dungeon you picked.)
            local lv, me2 = q and q.level or 0, UnitLevel("player")
            return q and lv <= me2 + D.LEVEL_ABOVE and lv >= me2 - D.FLOOR and D.TakeNow(q) or false
        end,
        giver = function(id) local q = quest(id) return q and world(starterPoints(q)[1]) or nil end })
    return sea.near, sea.far
end

ns:Register("navGoal", "dungeon", {
    collect = function()
        local keys = D:PreparedKeys()
        -- (26.53.236) Just loaded: no step of a run before its quests are worked out from all there is to read (RouteReady.lua).
        if not ns.routeReady.RunsRead() then keys = {} end
        local okS, before = pcall(D.SeaPicks, D)
        before = okS and before or {}
        if #keys == 0 and #before == 0 then return nil end
        local goals, taken = {}, {}
        -- A step to take a quest says its dungeon's levels and whether it's handed in back there, and isn't weighed as
        -- one above you (g.dungeonFit).
        local function dress(goal, id)
            local fit = D.Fit(id)
            goal.dungeonFit = fit and fit.ok or nil
            local okL, lines = pcall(D.PickupLines, id)
            for _, l in ipairs(okL and lines or {}) do goal.details[#goal.details + 1] = l end
            return goal
        end
        for _, s in ipairs(before) do
            local q = quest(s.id)
            local g = starterNPC(q)
            goals[#goals + 1] = dress({
                key = "pickup:" .. s.id, weight = 1.0, level = q.level, npcs = g and g.name and { g.name } or nil, kind = "accept", seaFor = s.run,
                points = starterPoints(q), title = q.name, text = "Accept: " .. (q.name or "quest") .. " (for " .. s.run .. ")",
                details = { string.format("Level %d quest from %s.", q.level or 0, g and g.name or "?"),
                            "It's for " .. s.run .. ", across the sea, and it's given on this side: take it before you cross." },
            }, s.id)
            taken[s.id] = true
        end
        -- (0.35.476: each run on your route, one after the other; a quest two
        -- of them count is picked up once.)
        local F = ns.focus
        local custom = F and F.Active and F.Active() or false
        local anyLine = custom and F.AnyDungeon and F.AnyDungeon() or false
        for _, key in ipairs(keys) do
        local run = D:Run(key)
        if run and D.OnRouteNow(custom, anyLine, anyLine and F.HasDungeon(key)) then
        local needed, hidden = {}, ns.db.nav.hidden or {}
        -- (One dungeon at a time, LeanLog.lua: a run that waits its turn has its own quests listed as waiting, and its entrance
        -- while any is missing. The ones you were on your way to stay.)
        local first = ns.leanLog.RunWaits(key)
        local lean = first and { ns.leanLog.RunWords(first), "run" } or nil
        local function pickup(id, why, optional, role, other)
            local q = quest(id)
            if not q or ns.quests:InLog(id) then return end
            -- (One you skipped stays listed as skipped, and isn't waited for: the entrance says it's left out.)
            local waited = not optional and not hidden["pickup:" .. id]
            if taken[id] then
                if waited then needed[#needed + 1] = "pickup:" .. id end
                return
            end
            -- Only what you can take now, the way the pickups source checks
            -- it: a later part waits until the part before it is turned in
            -- (the giver doesn't offer it yet), and quests not offered to you
            -- (an event's, another race's or class's) stay off the route.
            if not D.TakeNow(q) then return end
            local pts = starterPoints(q)
            local g = starterNPC(q)
            if #pts == 0 then return end   -- (Questie doesn't place its giver: said on the entrance step, D.ToFetch)
            goals[#goals + 1] = dress({
                key = "pickup:" .. id, weight = optional and 1.2 or 1.0, optional = optional or nil, level = q.level,
                npcs = g and g.name and { g.name } or nil, kind = "accept", points = pts,
                title = q.name, text = "Accept: " .. (q.name or "quest") .. " (" .. why .. ")",
                -- (26.52.63: which run it's for is "Why it's here", WhyHere.lua.)
                details = { string.format("Level %d quest from %s.", q.level or 0, g and g.name or "?"),
                            optional and "Optional: only if you pass by. Skipping it never blocks the run." or nil },
                forRun = { name = run.name, wing = run.wing, dungeon = run.dungeon, role = role, other = other },
            }, id)
            taken[id] = true
            if waited then needed[#needed + 1] = "pickup:" .. id end
        end
        for _, id in ipairs(run.pickups) do pickup(id, "for " .. run.name, nil, "own") end
        for _, st in ipairs(lean and {} or run.leadIns) do pickup(st.id, "unlocks " .. (st.unlocks or "a dungeon quest"), nil, "before", st.unlocks) end
        -- (26.52.39) A finished quest whose hand-in opens one of this run's: handed in before you go in.
        local soft, handIns = {}, {}
        local function inLogFirst(st)
            local key2 = st.id .. ":done"
            if st.inLog and not soft[key2] and not hidden[key2] then soft[key2] = true; needed[#needed + 1] = key2 end
        end
        for _, u in ipairs(run.opens or {}) do
            for _, st in ipairs(u.steps) do inLogFirst(st) end
            handIns[#handIns + 1] = u.name
        end
        -- (26.53.9) One that opens after a quest you're on: that quest's steps first, by its hand-in.
        local after = {}
        for _, u in ipairs(run.waits or {}) do
            for _, st in ipairs(u.steps) do inLogFirst(st) end
            after[#after + 1] = tostring(u.name or "one of its quests")
        end
        -- (And a longer lead-in you're in the middle of: its next part is there once this one is handed in.)
        for _, u in ipairs(not lean and run.unlocks or {}) do
            for _, st in ipairs(u.steps or {}) do inLogFirst(st) end
        end
        -- Breadcrumbs: picked up only on the way, never part of the chain.
        for _, b in ipairs(not lean and run.breadcrumbs or {}) do pickup(b.id, "leads to " .. (b.leadsTo or "a dungeon quest"), true, "crumb", b.leadsTo) end
        -- The entrance, after the pickups (optional breadcrumbs don't hold
        -- it back), so the whole trip shows; not while you're in there or
        -- just came out. (It used to appear only once every pickup was in
        -- your log: until then the route didn't say where the run went.)
        local been = ns.db.nav.dungeonIn
        -- A quest whose things lie in your bank for a hand-in across the sea is
        -- finished too (0.35.478). "It just told me to go into Ragefire Chasm
        -- so that I can turn in one quest ... The Power to Destroy." Its two
        -- books were in the bank (Flow Banker parks them: the hand-in is in the
        -- Undercity), so the game called the quest unfinished again, and the
        -- run looked like it had work inside. (26.52.122: by what the bank and the mail hold, QuestHeld.lua.)
        local finished = ns.questHeld.Finished()
        -- (0.35.929: a run with no quest for you, put on your route by hand, is the
        -- entrance alone: you're going for the fights and the loot.)
        -- (26.53.9: and one whose quests you've all done, set or ticked by hand: D.GoIn.)
        if D.GoingIn(run.key) and (run.count or 0) > 0 then D.GoIn(run.key, false) end   -- (it has a quest for you again)
        local bare = run.empty or D.GoingIn(run.key)
        local inside = bare or D.WorkInside(run, function(id) return finished[id] == true end)
        -- (26.52.120) Just came out, and a quest of your log isn't done in there: the step stays, to go back in for it, or on
        -- to the next wing. (Out as a ghost: you're on your way back already.)
        local just = been ~= nil and been.key == run.dungeon and not (been.left and D.QuestsLeft(run, finished) and not ns.dungeonLeft.Ghost())
        local fetch, unread = D.ToFetch(run), false
        for _, f in ipairs(fetch) do if f.state == "unread" then unread = true end end
        if run.entrance and inside and not currentDungeon() and not just and not unread then
            local details = { run.empty and D.EMPTY_STEP or (run.count or 0) == 0 and D.DONE_STEP
                or string.format("%d quest%s for this run.", run.count, run.count == 1 and "" or "s") }
            for _, l in ipairs(ns.dungeonFirst.FetchLines(fetch)) do details[#details + 1] = l .. "." end
            local unknown = D.UnknownLine(run, D.QuestInfo)
            if unknown then details[#details + 1] = unknown .. "." end
            if #handIns > 0 then details[#details + 1] = "Hand in what's finished first: it opens " .. table.concat(handIns, ", ") .. "." end
            if #after > 0 then details[#details + 1] = "First what you're on: it opens " .. table.concat(after, ", ") .. "." end
            if #needed == 0 and (run.count or 0) > 0 then details[#details + 1] = D.READY_LINE end
            if #keys > 1 then details[#details + 1] = D.OthersLine(#keys - 1) end

            for _, l in ipairs(ns.dungeonLeft.RouteLines(run.dungeon, run.wing)) do details[#details + 1] = l end
            goals[#goals + 1] = {
                key = "dungeon:" .. run.key, weight = 0.8, kind = "waypoint", points = { run.entrance },
                title = run.name, text = "Enter " .. run.name, deps = #needed > 0 and needed or nil, softDeps = next(soft) and soft or nil,
                lean = lean and #run.pickups + #run.leadIns > 0 and lean or nil,
                details = details, forRun = { name = run.name, wing = run.wing, dungeon = run.dungeon, role = "entrance" },
            }
        end
        end
        end
        return goals
    end,
})

-------------------------------------------------------------------------------
-- In a group: the run's quests your party is missing
-------------------------------------------------------------------------------

-- { { id, names = { who lacks it } } } for run quests in your log.
function D:PartyMissing(run)
    local out = {}
    if not (run and ns.party and ns.party:InGroup() and ns.partyHelp and ns.partyHelp.All) then return out end
    local all = ns.partyHelp.All() or {}
    for _, id in ipairs(run.ready) do
        local names = {}
        for name, prog in pairs(all) do
            if type(prog) == "table" and prog[id] == nil then names[#names + 1] = name end
        end
        if #names > 0 then out[#out + 1] = { id = id, names = names } end
    end
    return out
end

function D:ShareMissing(run)
    if not (ns.questShare and ns.questShare.Queue) then return end
    for _, m in ipairs(self:PartyMissing(run)) do ns.questShare.Queue(m.id, false) end
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------

local function ratioText(run)
    return run.worth and run.worth.ratio and string.format("%.1fx", run.worth.ratio) or "?"
end

-- Questie's flags for a quest (a number), or nil.
function D.QuestFlags(id)
    local q = quest(id)
    return q and tonumber(q.questFlags) or nil
end

-- Who gives quest id and where: { name, level, giver, zone, item }. The
-- giver is the NPC (or object) that starts it; item: it starts from an item.
function D.QuestInfo(id)
    local q = quest(id)
    if not q then return { name = "quest " .. tostring(id) } end
    local info = { name = q.name, level = q.level }
    local g = starterNPC(q)
    if g then
        info.giver = g.name
        local zone = g.zoneID
        if not zone and g.spawns then zone = next(g.spawns) end
        info.zone = zone and ns.quests:ZoneName(zone) or nil
    elseif q.Starts and q.Starts.Item and q.Starts.Item[1] then
        info.item = true
    elseif q.Starts and q.Starts.GameObject and q.Starts.GameObject[1] then
        local o = object(q.Starts.GameObject[1])
        local zone = o and (o.zoneID or next(o.spawns or {}))
        info.giver, info.zone = o and o.name or nil, zone and ns.quests:ZoneName(zone) or nil
    end
    return info
end

-- Pure: how a quest that starts inside says where it starts, or nil when
-- Flow can't tell (its row then keeps the plain form). info: D.QuestInfo's
-- for that quest. The item wording is Z-Flow's (its dungeon window's
-- "missable" lines): a quest that starts from a drop in here is the one a
-- run walks past, so the row says not to leave without it while the quest
-- can still be started -- D.State files a quest as inside only while it
-- is not in your log and not handed in, so the line never restates a
-- quest already picked up. (QuestInfo does not carry the item's name, so
-- the item is not named; Z-Flow names it when it has been read and falls
-- back to this same unnamed form when it hasn't.)
function D.InsideNote(info)
    if not info then return nil end
    if info.item then return "starts from an item dropped inside: don't leave without it" end
    if info.giver then return "from " .. info.giver .. ", inside" end
    return nil
end

-- Pure: a quest's place in its chain: "Step 2 of 3", or nil when it stands
-- alone. Walks back over preQuestSingle/preQuestGroup and forward over
-- nextQuestInChain, the way Questie files them. q: a Questie quest;
-- get(id) -> a Questie quest or nil. (The Dungeon Quests window's rows:
-- Z-Flow's DungeonStates.lua words it the same way.)
D.CHAIN_MAX = 30   -- the most quests the chain line walks either way
function D.ChainText(q, get)
    if type(q) ~= "table" or type(get) ~= "function" then return nil end
    local function firstOf(list) return type(list) == "table" and list[1] or nil end
    local seen = { [q.Id or 0] = true }
    local back, at = 0, q
    while back < D.CHAIN_MAX do
        local id = firstOf(at.preQuestSingle) or firstOf(at.preQuestGroup)
        if id == nil or seen[id] then break end
        seen[id] = true
        back = back + 1
        local p = get(id)
        if type(p) ~= "table" then break end
        at = p
    end
    local ahead = 0
    at = q
    while ahead < D.CHAIN_MAX do
        local id = at.nextQuestInChain
        if type(id) ~= "number" or id == 0 or seen[id] then break end
        seen[id] = true
        ahead = ahead + 1
        local p = get(id)
        if type(p) ~= "table" then break end
        at = p
    end
    local total = back + 1 + ahead
    if total < 2 then return nil end
    return string.format("Step %d of %d", back + 1, total)
end
-- A quest's chain place by id, or nil.
function D.ChainOf(id)
    local q = id and quest(id)
    if not q then return nil end
    return D.ChainText(q, quest)
end

-- One line per quest of the run, in the order you do them: the ones to pick
-- up (with who gives them and where), the ones to get first, then the
-- ones in your log and the ones that start inside. info(id) -> D.QuestInfo.
D.QUEST_LINES = 12
function D.QuestLines(run, info)
    local lines = {}
    local function add(prefix, id, inside)
        local i = info(id) or {}
        local who = ""
        if inside then
            local note = D.InsideNote(i)
            if note then who = " - " .. note end
        elseif i.giver then who = " - " .. i.giver .. (i.zone and (", " .. i.zone) or "")
        elseif i.item then who = " - starts from an item" end
        if run.gives and run.gives[id] then who = " - " .. run.gives[id] end   -- (26.52.39: over several wings)
        lines[#lines + 1] = string.format("%s %s%s%s", prefix, i.name or ("quest " .. tostring(id)),
            i.level and string.format(" (%d)", i.level) or "", who)
    end
    for _, st in ipairs(run.leadIns or {}) do add("Get first:", st.id) end
    for _, id in ipairs(run.pickups or {}) do add("Pick up:", id) end
    for _, id in ipairs(run.unknown or {}) do add("Flow doesn't know who gives it:", id) end
    local atHandIn = {}
    for _, u in ipairs(run.opens or {}) do atHandIn[u.id] = true; add("Opens at a hand-in:", u.id) end
    -- (26.53.9: the quest the lead-ins, or one you're on, are for: it was counted and never named.)
    for _, u in ipairs(run.unlocks or {}) do if not atHandIn[u.id] then add("Then pick up:", u.id) end end
    for _, b in ipairs(run.breadcrumbs or {}) do add("On the way:", b.id) end
    for _, id in ipairs(run.ready or {}) do add("In your log:", id) end
    for _, id in ipairs(run.inside or {}) do add("Starts inside:", id, true) end
    if #lines > D.QUEST_LINES then
        local more = #lines - D.QUEST_LINES
        for i = #lines, D.QUEST_LINES + 1, -1 do lines[i] = nil end
        lines[#lines + 1] = string.format("... and %d more.", more)
    end
    return lines
end

-------------------------------------------------------------------------------
-- /flow dungeons: the runs at your level as a checklist (0.35.255)
-------------------------------------------------------------------------------
-- "I want to know just the dungeons for my level, or the one I want to run;
-- collect those quests; then I know if I have all the quests before I start."
-- All of that was in the arrow's right-click menu only. /flow dungeons lists
-- each run with its quests and what you still have to pick up;
-- /flow dungeons <name> prepares that run (its pickups go on the route, then
-- the entrance); /flow dungeons off cancels it. Also in the diagnostics.

-- Pure: a run's quests at a glance ("5 quests: 2 in your log, 3 to get; 1
-- done"), so it's plain what you have done already and what's left.
-- 0.35.295: "Just say 3 of 5. If I hover: 3 quests completed, you're on 1,
-- you're missing 1, there's 5 total." Pure: the numbers.
--   done: handed in before; on: in your log; missing: still to pick up
--   outside; inside: start inside the dungeon; unknown: Flow doesn't know who gives them, so never "to pick up outside";
--   later: not on this trip; total: all of them.
-- (26.53.9: the dungeon's own quests, as Flow Dungeon Map counts them (DW.WholeCounts), so both say the same number. The
-- other quests that come before one of them were counted in with them, and its own quest wasn't: before.)
-- Every place that says a run's or a dungeon's numbers goes by this one.
function D.Counts(run)
    local done = run.done or 0
    local on = #(run.ready or {})
    local missing = #(run.pickups or {}) + #(run.unlocks or {})
    local inside = #(run.inside or {}) + #(run.followups or {})
    local unknown, later = #(run.unknown or {}), (run.next or 0) + #(run.toolong or {})
    local before, seen = 0, {}
    for _, u in ipairs(run.unlocks or {}) do
        for _, st in ipairs(u.steps or {}) do
            if not seen[st.id] then seen[st.id] = true; before = before + 1 end
        end
    end
    return { done = done, on = on, missing = missing, inside = inside, unknown = unknown, later = later, before = before,
             total = done + on + missing + inside + unknown + later }
end
-- Pure: "2 other quests come first."
function D.BeforeText(n) return n == 1 and "1 other quest comes first" or string.format("%d other quests come first", n) end
-- Pure: "3 of 5": done, out of all of them.
function D.CountText(run)
    local c = D.Counts(run)
    return string.format("%d of %d", c.done, c.total)
end
-- Pure: "1 more: Flow doesn't know who gives it (The Mad King)"; nil: none. info (optional): D.QuestInfo.
function D.UnknownLine(run, info)
    local ids, names = run.unknown or {}, {}
    if #ids == 0 then return nil end
    for _, id in ipairs(info and ids or {}) do names[#names + 1] = tostring((info(id) or {}).name) end
    return string.format("%d more: Flow doesn't know who gives %s%s", #ids, #ids == 1 and "it" or "them",
        #names > 0 and " (" .. table.concat(names, ", ") .. ")" or "")
end
-- Pure: the same in full, one short line each (a heading first). o (optional): { fetch = D.ToFetch's answer, info =
-- D.QuestInfo, all = Ctrl is held: every quest to fetch on a line of its own }
function D.CountLines(run, o)
    o = o or {}
    local c = D.Counts(run)
    local function q(n) return n == 1 and "1 quest" or (n .. " quests") end
    local out = { run.name or "Dungeon run" }
    out[#out + 1] = string.format("- %s completed", q(c.done))
    out[#out + 1] = string.format("- You're on %s", q(c.on))
    out[#out + 1] = string.format("- You're missing %s%s", q(c.missing), c.missing > 0 and " (to pick up outside)" or "")
    for _, l in ipairs(ns.dungeonFirst.FetchLines(o.fetch, o.all)) do out[#out + 1] = "- " .. l end
    if c.before > 0 then out[#out + 1] = "- " .. D.BeforeText(c.before) end
    if c.inside > 0 then out[#out + 1] = string.format("- %s inside the dungeon", c.inside == 1 and "1 starts" or (c.inside .. " start")) end
    if c.unknown > 0 then out[#out + 1] = "- " .. D.UnknownLine(run, o.info) end
    if c.later > 0 then out[#out + 1] = string.format("- %d not for this trip", c.later) end
    out[#out + 1] = string.format("- %s in all", q(c.total))
    return out
end

-- The same for a tooltip now: what to fetch before you go by name and place, all of it with Ctrl held.
function D.CountTip(run, ctrl)
    return D.CountLines(run, { fetch = D.ToFetch(run), info = D.QuestInfo, all = ctrl })
end

-- The dungeon route (0.35.257). "If I enter that mode, it's not clear I'm in
-- it: it keeps looking like standard questing. Show it like the party route:
-- a dungeon route you can leave or go back into." A line under the arrow
-- while a run is prepared; a click opens its few choices.
-- Pure: the line. name: the run; on: you're on the dungeon route (only its
-- steps); have: its quests in your log; total: its quests this run.
function D.ModeText(name, on, done, total)
    if not name then return nil end
    if not on then return string.format("%s prepared (your usual route)", name) end
    return string.format("Dungeon route: %s, %d of %d", name, done, total)
end
function D:ModeItems()
    local key = self:Prepared()
    local run = key and self:Run(key)
    local name = key and D.RunRec().name or "Dungeon run"
    local items = { { title = true, text = name } }
    local function grey(text) return { text = "|cff999999" .. text .. "|r", disabled = true } end
    if run then
        for i, line in ipairs(D.CountTip(run)) do
            if i > 1 then items[#items + 1] = grey(line) end
        end
        items[#items + 1] = grey(D.HaveLine(run))
        local ok, lines = pcall(D.QuestLines, run, D.QuestInfo)
        for _, l in ipairs(ok and lines or {}) do items[#items + 1] = grey(l) end
        items[#items + 1] = { sep = true }
    end
    if self:RunOnly() then
        items[#items + 1] = { text = "Leave the dungeon route (back to your usual route; the run is kept)",
            func = function() D:SetRunOnly(false); D:RefreshToggle() end }
    else
        items[#items + 1] = { text = "Back on the dungeon route (only this run's steps)",
            func = function() D:SetRunOnly(key); D:RefreshToggle() end }
    end
    if run then
        items[#items + 1] = { text = "Ask my group in chat who has its quests", func = function() D:AskParty(run) end }
    end
    items[#items + 1] = { text = "Get ready on the way: training, selling and repairs, your bank", checked = D:PrepOn(), stay = true,
        refresh = function(it) it.checked = D:PrepOn() end,
        func = function()
            ns.db.nav.dungeonPrep = not D:PrepOn()
            if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
        end }
    items[#items + 1] = { text = "Cancel this run", func = function() D:Cancel(); D:RefreshToggle() end }
    return items
end
-- Pure: does the run's line show under the arrow? (0.35.546: "I have a dungeon where it's just
-- part of my route, and so I don't think it should show". Only while you're on the dungeon
-- route, its steps alone; a run that's just part of your route is in the Flow menu's "Only the
-- dungeon run", and a custom route has its own line, Focus.lua.)
function D.ToggleShows(prepared, runOnly)
    return prepared and runOnly and true or false
end
function D:RefreshToggle()
    local arrow = _G.FlowNavArrow
    if not arrow then return end
    local key = self:Prepared()
    if not D.ToggleShows(key ~= nil, self:RunOnly()) then
        if self.toggle then self.toggle:Hide() end
        return
    end
    if not self.toggle then
        local t = CreateFrame("Button", nil, arrow)
        t:SetSize(260, 16)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetAllPoints()
        t:SetScript("OnClick", function() ns.menu:Open(D:ModeItems()) end)
        self.toggle = t
    end
    -- (Where it sits: with the arrow's other lines, by length. Nav.lua N.LayoutLines.)
    if self.toggle:GetNumPoints() == 0 then self.toggle:SetPoint("TOP", arrow, "BOTTOM", 0, -50) end
    local run = self:Run(key)
    local counts = run and D.Counts(run) or { done = 0, total = 0 }
    local have, total = counts.done, counts.total
    local on = self:RunOnly()
    local c = ns.theme.user
    self.toggle.text:SetText(string.format("|cff%s%s|r  |cff888888(click: change)|r", on and c.hex or "ffffff",
        D.ModeText(D.RunRec().name or "the run", on, have, total)))
    self.toggle:Show()
end
-- (0.35.796: timed in /flow perf; waits out fights.)
ns.perf.Every(2, "dungeon run toggle (every 2 s)", function() D.RefreshToggle(D) end, { calm = true, outside = "last" })

-- Ask your group in chat (0.35.260): "join parties and ask them if they
-- have those quests". Sharing through Flow only reaches members who run
-- Flow; this is one line of party chat anyone can read, sent when you click.
D.ASK_MAX = 250   -- the chat box takes 255 letters
-- Pure: the line. missing, have: quest names.
function D.AskText(name, missing, have, max)
    max = max or D.ASK_MAX
    local text
    if #missing > 0 then
        text = string.format("%s quests I still need: %s. Can anyone share them?", name, table.concat(missing, ", "))
    elseif #have > 0 then
        text = string.format("%s quests I can share: %s. Say if you need one.", name, table.concat(have, ", "))
    else
        return nil
    end
    if #text > max then text = text:sub(1, max - 3) .. "..." end
    return text
end
-- Pure: where it's said: your raid, your party, or nowhere (alone).
function D.AskChannel(inRaid, inGroup)
    if inRaid then return "RAID" end
    if inGroup then return "PARTY" end
    return nil
end
function D:AskParty(run)
    if not run then return false end
    local function names(ids)
        local out = {}
        for _, id in ipairs(ids or {}) do
            local i = D.QuestInfo(id)
            if i and i.name then out[#out + 1] = i.name end
        end
        return out
    end
    local need = names(run.pickups)
    for _, name in ipairs(names(run.unknown)) do need[#need + 1] = name end
    for _, st in ipairs(run.leadIns or {}) do
        local i = D.QuestInfo(st.id)
        if i and i.name then need[#need + 1] = i.name end
    end
    local text = D.AskText(run.name, need, names(run.ready))
    local channel = D.AskChannel(IsInRaid and IsInRaid(), IsInGroup and IsInGroup())
    if not text then ns:Print("nothing to ask about for " .. run.name) return false end
    if not channel then ns:Print("you're not in a group. The line would be: " .. text) return false end
    SendChatMessage(text, channel)
    return true
end

-- What the game offers for joining a dungeon group (for the diagnostics:
-- nothing is joined from here).
function D.QueueLines()
    local names = { "C_LFGList", "C_LFGInfo", "LFGListFrame", "PVEFrame", "LFDParentFrame", "LFGParentFrame",
                    "JoinLFG", "JoinSingleLFG", "SetLFGRoles", "GetLFGRoles", "GetNumRFDungeons", "GetLFDChoiceEnabledState",
                    "C_PartyInfo", "LFGBrowseFrame", "GroupFinderFrame" }
    local there = {}
    for _, n in ipairs(names) do if _G[n] ~= nil then there[#there + 1] = n end end
    local out = { "  the game's group finder, as this client has it: " .. (#there > 0 and table.concat(there, ", ") or "none of the ones Flow knows") }
    if GetLFGRoles then
        local ok, leader, tank, healer, dps = pcall(GetLFGRoles)
        if ok then
            out[#out + 1] = string.format("  your roles there: tank %s, healer %s, damage %s, leader %s",
                tostring(ns.api.Safe(tank)), tostring(ns.api.Safe(healer)), tostring(ns.api.Safe(dps)), tostring(ns.api.Safe(leader)))
        end
    end
    return out
end

-- Pure: "do I have them all?" for one run.
function D.HaveLine(run)
    local c = D.Counts(run)
    local have, get, inside = c.on, c.missing, c.inside
    local tail = inside > 0 and string.format(" %d more start%s inside.", inside, inside == 1 and "s" or "") or ""
    if c.unknown > 0 then tail = tail .. " " .. D.UnknownLine(run) .. "." end
    if get == 0 and have == 0 then return "Nothing to pick up outside." .. tail end
    if get == 0 then return string.format("You have all %d of its quests you can get outside: ready to go.%s", have, tail) end
    return string.format("You have %d of %d: %d still to pick up before you go in%s.%s", have, have + get, get,
        c.before > 0 and (" (" .. D.BeforeText(c.before) .. ")") or "", tail)
end
-- Pure: the run a typed name means (a part of its name, any case), or nil.
function D.Find(list, text)
    text = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return nil end
    for _, run in ipairs(list or {}) do
        if (run.name or ""):lower():find(text, 1, true) then return run end
    end
    return nil
end
D.DONE_STEP = "Your quests there are all done: it's on your route because you put it there."
-- A dungeon or wing with no quest for you (0.35.929).
D.EMPTY_TEXT = "no quests for you"
D.EMPTY_STEP = "None of its quests is for you now: it's on your route for its fights and its loot."
-- Pure: why a run has no quest for you, in short: "1 for later, 2 not for you (Alliance)".
function D.EmptyWhy(run)
    local parts = {}
    if (run.next or 0) > 0 then
        parts[#parts + 1] = run.next .. " for later (above you, or after another quest)"
    end
    local why = {}
    for w, n in pairs(run.skipped or {}) do why[#why + 1] = n .. " not for you (" .. tostring(w) .. ")" end
    table.sort(why)
    for _, w in ipairs(why) do parts[#parts + 1] = w end
    local long = #(run.toolong or {})
    if long > 0 then parts[#parts + 1] = long .. " behind a long chain of quests" end
    if #parts == 0 then return "Flow knows no quest in there" end
    return table.concat(parts, ", ")
end
-- Pure: a run in one line of the diagnostics: "Scarlet Monastery Library 34-38 (Tirisfal Glades, northeast of Brill)".
function D.RunLabel(run)
    local lv = D.RangeText(run.lo, run.hi)
    return tostring(run.name) .. (lv and (" " .. lv) or "") .. (run.where and (" (" .. run.where .. ")") or "")
end

-- Why each dungeon Questie names is in Flow's lists or not (0.35.929: "I just
-- don't see Scarlet Monastery in my list at all"; the diagnostics said 10 runs
-- and printed 6). One line each, A to Z.
function D.WhyLines()
    local out = {}
    if not dungeons then return out end
    local level = UnitLevel("player")
    local where = {}
    local function mark(list, what)
        for _, run in ipairs(list or {}) do
            local w = where[run.dungeon] or {}
            w[#w + 1] = string.format("%s: %s", tostring(run.wing or "listed"), what)
            where[run.dungeon] = w
        end
    end
    mark(D:Runs(), "at your level")
    mark(D.empty, "at your level, " .. D.EMPTY_TEXT)
    mark(D.finished, "finished")
    local okL, low = pcall(D.LowRuns, D)
    mark(okL and low or nil, "lower level")
    mark(D.lowEmpty, "lower level, " .. D.EMPTY_TEXT)
    mark(D.lowFinished, "lower level, finished")
    local keys = {}
    for key in pairs(dungeons) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return tostring(dungeons[a].name) < tostring(dungeons[b].name) end)
    for _, key in ipairs(keys) do
        local d = dungeons[key]
        local lo, hi, from = dungeonRange(d)
        local text
        if where[key] then text = table.concat(where[key], "; ")
        elseif not lo then text = "left out: Questie has no quests or boss levels for it, so no level to go by"
        else
            local band = D.Band(lo, hi, level)
            text = band == "high" and "left out: above you"
                or band == "low" and "left out: below you, and no run came of its quests"
                or "left out: at your level but no run came of it (" .. #d.ids .. " quests)"
        end
        out[#out + 1] = string.format("  %s [%s] %s, %d quests: %s", tostring(d.name), tostring(key),
            (D.RangeText(lo, hi) or "level ?") .. ((from and from ~= "game") and (" (" .. from .. ")") or ""), #d.ids, text)
    end
    return out
end

function D.Lines()
    if not D:Available() then return { "dungeon runs: Questie isn't loaded (Flow reads the dungeon quests from it)" } end
    local list = D:Runs()
    if not list then return { "dungeon runs: still reading Questie's dungeons; ask again in a moment" } end
    local empty = D.empty or {}
    local out = { string.format("dungeon runs at your level: %d with quests for you, %d without (/flow dungeons <name> prepares one, /flow dungeons off cancels)", #list, #empty) }
    local prepared = D:Prepared()
    -- (0.35.929: all of them; it stopped at 6, and so did the menu.)
    for _, run in ipairs(list) do
        out[#out + 1] = string.format("%s%s: %s", prepared == run.key and "* " or "", D.RunLabel(run), D.CountText(run))
        out[#out + 1] = "  " .. D.HaveLine(run)
        local ok, lines = pcall(D.QuestLines, run, D.QuestInfo)
        for _, l in ipairs(ok and lines or {}) do out[#out + 1] = "    " .. l end
    end
    for _, run in ipairs(empty) do
        out[#out + 1] = string.format("%s%s: %s: %s", prepared == run.key and "* " or "", D.RunLabel(run), D.EMPTY_TEXT, D.EmptyWhy(run))
    end
    for _, f in ipairs(D.finished or {}) do
        local later = D.Counts(f).later
        out[#out + 1] = string.format("%s%s: %s (%d quest%s done%s)", prepared == f.key and "* " or "", D.RunLabel(f),
            later > 0 and "nothing to do there now" or "all done", f.done, f.done == 1 and "" or "s",
            later > 0 and string.format(", %d for later", later) or "")
    end
    local okQ, q = pcall(D.QueueLines)
    for _, l in ipairs(okQ and q or {}) do out[#out + 1] = l end
    out[#out + 1] = string.format("why each dungeon is listed or not (you're level %d):", UnitLevel("player"))
    local okW, why = pcall(D.WhyLines)
    for _, l in ipairs(okW and why or { "  failed: " .. tostring(why) }) do out[#out + 1] = l end
    return out
end
ns.commands.dungeons = function(arg)
    arg = arg or ""
    if arg:lower() == "leave" or arg:lower() == "back" then
        if not D:Prepared() then ns:Print("no dungeon run prepared (/flow dungeons lists them)") return end
        D:SetRunOnly(arg:lower() == "back" and D:Prepared() or false)
        D:RefreshToggle()
        ns:Print(arg:lower() == "back" and "back on the dungeon route" or "your usual route again; the run is kept (/flow dungeons back)")
        return
    end
    if arg:lower() == "off" then
        D:Cancel()
        D:RefreshToggle()
        ns:Print("dungeon run cancelled: back to your usual route")
        return
    end
    if arg ~= "" then
        local run = D.Find(D:AtLevel(), arg)
        if not run then ns:Print("no dungeon run at your level called \"" .. arg .. "\" (/flow dungeons lists them)") return end
        D:SetRunOnly(run.key)
        D:RefreshToggle()
        ns:Print("you're on the dungeon route for " .. run.name .. ": its steps"
            .. (D:PrepOn() and ", your training, vendor and bank on the way" or "") .. ", then the entrance. " .. D.HaveLine(run)
            .. " (/flow dungeons leave: your usual route; /flow dungeons off: cancel)")
        return
    end
    for i, l in ipairs(D.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-------------------------------------------------------------------------------
-- The arrow menu's "Dungeons" section
-------------------------------------------------------------------------------

-- Grey menu lines in the theme's muted colour.
local function muted(text)
    local c = ns.theme and ns.theme.muted
    return c and c.hex and ("|cff" .. c.hex .. text .. "|r") or text
end

-- What a quest asks, as the quest data words it; and where its giver stands
-- (DungeonQuests.lua: the hover and the click of a quest's row).
function D.QuestText(id)
    local q = quest(id)
    local text = q and q.objectivesText
    if type(text) == "table" then text = table.concat(text, " ") end
    return type(text) == "string" and text ~= "" and text or nil
end
function D.GiverPoint(id)
    local q = quest(id)
    return q and starterPoints(q)[1] or nil
end

-- A dungeon on your route: one tick, and one entry for your custom route (26.53.7). "I don't think we should have the
-- 3rd mode, which is clear custom route and add this dungeon. That's just confusing. There is the add this dungeon to
-- my custom route, and if the user holds control, it clears the custom route and adds that dungeon only."
-- (History: two ticks and a third about long chains until 0.35.426, then one choice of three: Off my route, With my
-- questing, Clear custom route and add this dungeon. The third did what Ctrl + "Add this dungeon to my custom route"
-- does since 26.51.18, and the first two are a tick on and off. Its longer lead-in chains went to Ctrl + add.)
D.TICK_TEXT = "On my route, with my questing"
D.TICK_TIP = "Ticked: Flow plans this dungeon along with everything else: the quests you can pick up for it go on your route (and a short chain that opens one, up to 3 quests), and after them the entrance. Your other steps stay."
D.UNTICK_TIP = "Unticked: Flow doesn't plan it, and it leaves your custom route too. Its quests already in your log stay there."
-- (The add entry's words come from Nav.lua N.ADD_WORDS: "Do this dungeon first", beside a custom route "Add this dungeon to
-- my custom route", with Ctrl held "Only this dungeon".)
D.IN_TEXT = "In your custom route (click: take it out)"
-- (A run put first that wasn't ticked before is unticked again with it: Picks.lua, an entry's `ran`.)
function D.OutTip(key)
    local at = ns.picks.Has({ dungeon = key })
    local e = at and ns.picks.List()[at]
    for _, l in ipairs(ns.focus.Lines()) do if l.dungeon == key then e = l end end
    if e and e.ran then return "Click: it leaves your custom route, and it's unticked again, as it was before." end
    return "Click: it leaves your custom route, and stays ticked: on your route, with your questing."
end
-- (26.53.7: what the third choice did besides clearing.)
D.LONG_TIP = string.format("It also takes longer chains of other quests that open one of its own: up to %d quests, not %d.", D.LONG_STEPS, D.MAX_STEPS)
-- Pure: are a run's steps on the route now? On a custom route that has
-- dungeon lines, only the runs that are lines (0.35.496: two dungeons were
-- ticked, one was set as the whole custom route, and the route had both).
--   custom: a custom route is on; anyLine: it has a dungeon; hasLine: this one
function D.OnRouteNow(custom, anyLine, hasLine)
    if custom and anyLine then return hasLine == true end
    return true
end
-- Takes a run out of your custom route; with nothing left in it the order is your usual one again. -> it was in it
local function leaveCustom(run)
    local F = ns.focus
    if not (F and F.HasDungeon and F.HasDungeon(run.key)) then return false end
    F.RemoveDungeon(run.key)
    -- (It was all of it, and the custom route that waited is back: out of that one too.)
    if F.HasDungeon(run.key) then F.RemoveDungeon(run.key) end
    if F.State() == nil and ns.xpValue and F.Custom() then ns.xpValue:SetMode(ns.xpValue:Base()) end
    return true
end
-- Its tick clicked: mode "with" (on your route) or "off". Either way it's no longer a line of your custom route, and its
-- lead-in chains are the usual length.
-- more: another change follows at once, so the route is gathered after the last one only.
function D:SetRunMode(run, mode, more)
    self:SetLong(run.dungeon, false)
    leaveCustom(run)
    if mode == "off" then
        -- (/flow dungeons <name>, "only the dungeon run": it was for this one, never for the next still ticked.)
        if self:RunOnly() and self:Prepared() == run.key then ns.db.nav.dungeonOnly = nil end
        if self:IsPrepared(run.key) then self:Unprepare(run.key, more) end
    else
        ns.db.nav.dungeonOnly = nil
        if not self:IsPrepared(run.key) then self:Prepare(run.key, more)
        elseif not more and ns.nav and ns.nav.Ticked then ns.nav.Ticked("a dungeon run") end
    end
end

-- "Do this dungeon first" / "Add this dungeon to my custom route"; Ctrl held: "Only this dungeon" (Nav.lua N.CustomAddItem:
-- the words and the click of every such entry). One that's in already: a click takes it out, Ctrl + click still makes it
-- your whole route. The dungeon menus' entry, and the button in Flow Dungeon Map (DungeonWindow.lua), so both say and do
-- the same.
function D.CustomItem(run)
    local F, N = ns.focus, ns.nav
    local it = N.CustomAddItem({ kind = "dungeon", why = run.name, says = "Its quests, with what opens them, and its entrance.", ctrlSays = D.LONG_TIP,
        add = function(only)
            local long = D:LongLeadIns(run.dungeon)
            D:SetLong(run.dungeon, only)   -- (first: adding it ticks it, and that gathers its quests)
            local title = F.AddDungeon(run)
            if only and not long and F.Lines()[1] then F.Lines()[1].long = run.dungeon end   -- (the usual length again when it ends)
            if title and not only then ns:Print(N.AddedWords(title .. " (the dungeon run)")) end
            return title
        end })
    it.custom = true
    local words, add = it.refresh, it.func
    it.refresh = function(row)
        words(row)
        if F.HasDungeon(run.key) and not N.CtrlHeld() then
            row.text, row.tip = D.IN_TEXT, D.OutTip(run.key) .. " " .. N.CTRL_ONLY
        end
    end
    it.func = function()
        local res
        if F.HasDungeon(run.key) and not N.CtrlHeld() then
            D:SetLong(run.dungeon, false)
            res = leaveCustom(run)
        else
            res = add()
        end
        D.TicksChanged()
        return res
    end
    it.refresh(it)
    return it
end

-- A dungeon's own menu (0.35.383, rebuilt 0.35.426): one flat menu.
--   the dungeon's name in gold: point at it for the run's notes;
--   the level of its quests, how many are done, what the run is worth;
--   On my route, with my questing: a tick, stays open; Do this dungeon first, or Add this dungeon to my custom route (Ctrl: only it);
--   Straight to the entrance; your group's entries;
--   Quests: every quest Flow knows for the dungeon, one row each, with an
--     icon for what it is for you, and on hover what it asks and the next
--     thing to do to get it, or why you can't (DungeonQuests.lua);
--   (above it all, Menu.lua's "< All dungeons": D.Home).
-- Every entry says what it does when you point at it.
function D.RunItems(run)
    local DQ = ns.dungeonQuests
    local levels = DQ and DQ.Levels(run.list)
    local items = {
        -- (26.53.308: the gold key's tooltip, DungeonTip.lua, without its clicks.)
        { title = true, text = run.name, tipLines = ns.dungeonTip.Lines(run, false), ctrlTip = function(ctrl) return ns.dungeonTip.Lines(run, ctrl) end },
        { text = muted((levels and ("Quests level " .. levels .. "; ") or "") .. D.CountText(run) .. " done; about " .. ratioText(run) .. " your questing XP an hour"),
          disabled = true },
    }
    -- (0.35.929) Its level, where its door is, and, with nothing for you, why.
    local lv = D.RangeText(run.lo, run.hi)
    if run.empty then
        items[2] = { text = muted("Level " .. (lv or "?") .. "; " .. D.EMPTY_TEXT), disabled = true,
            tipLines = { "No quests for you", D.EmptyWhy(run) .. ".", "You can still put it on your route: its entrance is the step." } }
    elseif lv then
        items[2].text = muted("Level " .. lv .. "; ") .. items[2].text
    end
    if run.where then table.insert(items, 3, { text = muted("Entrance: " .. run.where), disabled = true }) end
    local function toggle() D:SetRunMode(run, D:IsPrepared(run.key) and "off" or "with") end
    local tick = { text = D.TICK_TEXT, onRoute = true, stay = true, tipLines = { D.TICK_TEXT, D.TICK_TIP, D.UNTICK_TIP },
        tick = toggle, func = toggle }
    tick.refresh = function(row) row.checked = D:IsPrepared(run.key) end
    tick.refresh(tick)
    items[#items + 1] = tick
    items[#items + 1] = D.CustomItem(run)
    items[#items + 1] = { text = "Straight to the entrance", disabled = not run.entrance,
        tip = "Sets your waypoint on the dungeon's entrance: the arrow goes there now, and back to your route when you arrive.",
        func = function() D:GoToEntrance(run.key) end }
    items[#items + 1] = { text = "Ask my group who has its quests",
        tip = "Says in party (or raid) chat which of this run's quests you're missing, so someone who has them can share.",
        func = function() D:AskParty(run) end }
    local missing = D:PartyMissing(run)
    if #missing > 0 then
        items[#items + 1] = { text = string.format("Share quests (%d)", #missing),
            tip = "Shares the run's quests in your log that someone in your group doesn't have.",
            func = function() D:ShareMissing(run) end }
    end
    -- Its quests, one row each.
    if DQ then
        local rows, list = DQ.Items(run)
        if #rows > 0 then
            items[#items + 1] = { title = true, text = "Quests", tipLines = { "Quests", DQ.Tally(list),
                "Point at one for what it asks and the next thing to do to get it. Click one you can go and get: your waypoint goes to its giver." } }
            for _, r in ipairs(rows) do items[#items + 1] = r end
        end
    end
    -- (0.35.481) The game's map of it, with its bosses: Flow Dungeon Map.
    if ns.dungeonMap then
        items[#items + 1] = { text = "Flow Dungeon Map: its map and bosses", map = true,
            tipLines = { "Flow Dungeon Map", "The game's own map of " .. tostring(run.name) .. ", each floor on a button, with the bosses the game places on it.",
                "/flow dungeonmap opens it for the dungeon you're in." },
            func = function() ns.dungeonMap:Show(run.name) end }
    end
    -- (0.35.814: "< All dungeons" was the last row here, at the foot of the Quests pop-out. It is the
    -- menu's first row now, and every pop-out's: Menu.lua's back rows, from D.Home.)
    return items
end
-- Where a dungeon's menu belongs: the Flow menu, its Dungeons section popped out ("< All dungeons").
function D.Home()
    return { name = "All dungeons", section = "Dungeons", build = function() return ns.menu:RouteItems() end }
end
local function runMenu(run)
    ns.menu:Open(D.RunItems(run), { home = D.Home(), again = function() return D.RunItems(run) end })
end
D._runMenu = runMenu   -- (tests)

-- The zone a run's entrance is in ("Ashenvale"), or nil. 0.35.495: "I don't
-- know exactly where the dungeons are ... picking the right dungeon for the
-- area they're going to be in is not exactly clear."
function D.ZoneOfRun(run)
    local map = run and run.entrance and run.entrance.map
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    local name = info and info.name
    if type(name) ~= "string" or name == "" or name == run.name then return nil end
    return name
end
-- Pure: a dungeon's row: "Blackfathom Deeps 22-30: 0 of 7 (Ashenvale)".
-- where: its entrance in words ("Tirisfal Glades, northeast of Brill", 0.35.929); levels: its range.
function D.RowText(name, where, levels, count, dim)
    dim = dim or function(x) return x end
    return string.format("%s%s: %s%s", tostring(name), levels and (" " .. dim(levels)) or "", tostring(count), where and dim(" (" .. where .. ")") or "")
end

-- Pure: where a level range came from, for a tooltip (0.35.957): nothing for the game's own.
function D.FromWords(from)
    if from == "guess" then return " (Flow's guess from its quests: the game hasn't listed it yet)" end
    if from == "learned" then return " (as the game listed it before)" end
    if from == "shared" then return " (as the game listed it for another player)" end
    return ""
end

-- (One of yours that waits its turn says after which: "Uldaman 41-51: 0 of 14, after Gnomeregan".)
local function rowText(run, where, levels)
    local after = D:IsPrepared(run.key) and ns.leanLog.After(run.key)
    return D.RowText(run.name, where, levels, (run.empty and D.EMPTY_TEXT or D.CountText(run)) .. (after and (", " .. after) or ""), muted)
end
-- One dungeon's row (the Dungeons list and Lower level dungeons).
local function runRow(run)
    local DQ = ns.dungeonQuests
    local levels = D.RangeText(run.lo, run.hi) or (DQ and DQ.Levels(run.list))
    local zone = D.ZoneOfRun(run)
    local where = run.where or zone
    local function tip(ctrl)
        local lines = run.empty and { run.name, "- " .. D.EmptyWhy(run) } or D.CountTip(run, ctrl)
        if not run.empty then lines[#lines + 1] = "- about " .. ratioText(run) .. " your questing XP per hour" end
        if levels then table.insert(lines, 2, "- level " .. levels .. D.FromWords(run.lo and run.levelsFrom)) end
        if where then table.insert(lines, 2, "- its entrance: " .. where) end
        local turn = D:IsPrepared(run.key) and ns.leanLog.RunTip(run.key)
        if turn then lines[#lines + 1] = "- " .. turn end
        local auto = ns.autoDungeons.RowTip(run)
        if auto then lines[#lines + 1] = auto return lines end
        lines[#lines + 1] = D:IsPrepared(run.key) and "On your route. Its menu: its quests, one by one, and how it's on your route."
            or (run.empty and "Its menu: its entrance and its map." or "Its menu: its quests, one by one, and its map.")
        return lines
    end
    local row = {
        ctrlTip = tip, zone = zone, empty = run.empty or nil, state = run.name, run = run.key,
        refresh = function(it)   -- (back here from its menu: its tick as it is now)
            it.checked, it.tipLines = D:IsPrepared(run.key), tip(false)
            ns.autoDungeons.Row(it, run, rowText(run, where, levels))   -- (dimmed while Auto picks the dungeon)
        end,
    }
    row.tick = function()   -- (its box, or Ctrl + click: Menu.Tick)
        if row.dim then return ns.autoDungeons.TakeOver(run) end
        D:SetRunMode(run, D:IsPrepared(run.key) and "off" or "with")
    end
    row.func = function()
        if row.dim then return ns.autoDungeons.TakeOver(run) end
        C_Timer.After(0.05, function() runMenu(run) end)
    end
    row.refresh(row)
    return row
end
D._runRow = runRow   -- (tests)

D.LOW_TITLE = "Lower level and finished dungeons"
-- Pure: the menu's one line when it has no dungeon to open. runs nil: still
-- reading; nLow, nDone: the lower level dungeons with a quest left, and the
-- finished ones.
function D.LowNote(reading, nLow, nDone)
    if reading then return "Reading Questie's dungeons..." end
    if nLow + nDone == 0 then return "No lower level or finished dungeon has quests for you" end
    if nLow == 0 then return "No lower level dungeon has a quest left for you" end
    return nil
end
-- The finished dungeons, the lower level ones first.
function D:Finished()
    local out = {}
    for _, run in ipairs(D.lowFinished or {}) do out[#out + 1] = run end
    for _, run in ipairs(D.finished or {}) do out[#out + 1] = run end
    return out
end
function D:LowItems()
    local list = self:LowRuns()
    local done = list and self:Finished() or {}
    local items = { { title = true, text = D.LOW_TITLE, tipLines = { D.LOW_TITLE,
        string.format("Dungeons whose quests are all more than %d levels below you, and every dungeon whose quests you've all done. Each still opens: its quests, its entrance, its map.", D.FLOOR),
        "A dungeon with one of its quests in your log is in the Dungeons list itself." } } }
    for _, run in ipairs(list or {}) do items[#items + 1] = runRow(run) end
    local note = D.LowNote(not list, #(list or {}), #done)
    if note then items[#items + 1] = { text = muted(note), disabled = true } end
    -- (0.35.929) Below you with no quest for you (another faction's, say): still listed, and they open.
    for _, run in ipairs(list and D.lowEmpty or {}) do items[#items + 1] = runRow(run) end
    if #done > 0 then
        items[#items + 1] = { title = true, text = "Finished", backText = "Finished dungeons", tipLines = { "Finished", "Every quest Flow knows for you there is handed in. Click one for its quests and its entrance." } }
        for _, run in ipairs(done) do items[#items + 1] = runRow(run) end
    end
    return items
end
local function lowMenu() ns.menu:Open(D:LowItems(), { home = D.Home(), again = function() return D:LowItems() end }) end
D._lowMenu = lowMenu   -- (tests)

-- (26.52.52) Pure: the ticked runs with every quest of yours done: they were in no list but "Finished", and still ticked.
function D.StaleRuns(keys, runOf)
    local out = {}
    for _, key in ipairs(keys or {}) do
        local run = runOf(key)
        if run and run.finished then out[#out + 1] = run end
    end
    return out
end
-- (26.52.81) "I just want to turn off the ones that I have the quest on": the other way round, those stay. The ticked runs sorted by whether one of
-- their quests is in your log. -> those with one, those without. Pure.
function D.ByLog(keys, runOf)
    local with, without = {}, {}
    for _, key in ipairs(keys or {}) do
        local run = runOf(key)
        if run then
            local into = #(run.ready or {}) > 0 and with or without
            into[#into + 1] = run
        end
    end
    return with, without
end
function D.Names(runs)
    local out = {}
    for _, run in ipairs(runs or {}) do out[#out + 1] = tostring(run.name) end
    return table.concat(out, ", ")
end
D.KEEP_TEXT = "Only those I have quests for"
-- Its row: greyed when there is none to untick. The menu stays, so you see which boxes went.
function D:KeepItem()
    local it = { text = D.KEEP_TEXT, keep = true, stay = true, func = function() D:KeepWithQuests() end }
    it.refresh = function(row)
        local with, without = D.ByLog(self:PreparedKeys(), function(key) return self:Run(key) end)
        row.disabled = #without == 0 or nil
        local lines = { D.KEEP_TEXT }
        if #without == 0 then
            lines[2] = #with == 0 and "No dungeon is ticked." or "Every ticked dungeon has a quest of yours in your log."
        else
            lines[2] = "Unticks: " .. D.Names(without) .. ". None of their quests is in your log."
            if #with > 0 then lines[3] = "Stays: " .. D.Names(with) .. "." end
            lines[#lines + 1] = "Nothing is lost: tick one again whenever you like."
        end
        row.tipLines = lines
    end
    it.refresh(it)
    return it
end
-- Takes the ticked runs with no quest of yours in the log off your route, in one change. -> how many
function D:KeepWithQuests()
    local _, without = D.ByLog(self:PreparedKeys(), function(key) return self:Run(key) end)
    for i, run in ipairs(without) do self:SetRunMode(run, "off", i < #without) end
    return #without
end

function D.StaleText(run, off) return tostring(run.name) .. (off and ": your quests there are all done" or ": ticked, but your quests there are all done") end

-- "Clear all 3 dungeon runs": greyed with none ticked (it stays, so a box ticked in this menu has its way back).
function D:ClearItem()
    local it = { clear = true, stay = true, tip = "Takes every dungeon off your route. One at a time: click its box.",
        func = function() D:Cancel() end }
    it.refresh = function(row)
        local n = #D:PreparedKeys()
        row.disabled = n == 0 or nil
        row.text = n > 1 and string.format("Clear all %d dungeon runs", n)
            or n == 1 and ("Clear the dungeon run (" .. tostring((D.RunRec() or {}).name or "the one on your route") .. ")") or "Clear the dungeon runs"
    end
    it.refresh(it)
    return it
end

function D:MenuItems()
    if not self:Available() then return {} end
    local items = { { sep = true }, { title = true, text = "Dungeons", backText = "All dungeons" } }
    local AD = ns.autoDungeons
    items[3] = ns.menu.AutoTick(AD.DUNGEONS)   -- (26.53.314: while Auto leads)
    -- (26.52.73) First what isn't a dungeon: the windows and the tick, then a rule. "It has a flow dungeon map, a flow
    -- dungeon quest way down at the bottom. I think those should be at the top with the suggest dungeons, and then the
    -- horizontal [rule] should be below them." (They stood after every dungeon from 0.35.495.)
    if ns.dungeonMap then
        items[#items + 1] = { text = "Flow Dungeon Map", map = true,
            tipLines = { "Flow Dungeon Map", "A dungeon's picture, its bosses and what they drop, and its quests: the one you're in, else the next one on your route. Every other dungeon is at the left." },
            func = function() ns.dungeonMap:Show() end }
    end
    if ns.dungeonWindow then
        items[#items + 1] = { text = "Flow Dungeon Quests", dungeonWindow = true,
            tipLines = { "Flow Dungeon Quests", "The quests' side of Flow Dungeon Map: what you have, what to pick up before you go, what starts inside, and what's for later. Its buttons put the entrance on your arrow and a run on your route." },
            func = function() ns.dungeonWindow:Show() end }
    end
    items[#items + 1] = self:KeyItem()
    items[#items + 1] = { rule = true }
    local list = self:Runs()
    local empty = list and D.empty or {}
    if not list then
        items[#items + 1] = { text = muted("Reading Questie's dungeons..."), disabled = true }
    elseif #list == 0 and #empty == 0 then
        items[#items + 1] = { text = muted("No dungeons at your level"), disabled = true }
    else
        -- (0.35.929: every one. It stopped at 6: "I just don't see Scarlet Monastery in my
        -- list at all", with 10 at their level. Then each dungeon and wing at your level
        -- with no quest for you, which used to vanish: it says so, and still opens.)
        local mind = AD.Picks() and AD.State().mind
        local grow = mind and mind.ahead and self:Run(mind.key)   -- (still above you, so it isn't in the list)
        if grow and grow.ahead then items[#items + 1] = runRow(grow) end
        for _, run in ipairs(list) do
            -- (a tick on every run that's on your route, several at once since 0.35.476; state: what the folded Dungeons
            -- row says; opens: an arrow, it opens the run's menu.)
            items[#items + 1] = runRow(run)
        end
        for _, run in ipairs(empty) do items[#items + 1] = runRow(run) end
        for _, run in ipairs(D.StaleRuns(self:PreparedKeys(), function(key) return self:Run(key) end)) do
            local row = runRow(run)
            row.stale = true
            row.refresh = function(it)
                it.checked = self:IsPrepared(run.key)
                it.text = muted(D.StaleText(run, not it.checked))
            end
            row.refresh(row)
            items[#items + 1] = row
        end
        for _, it in ipairs({ self:KeepItem(), self:ClearItem() }) do   -- (about your ticks: not while Auto picks)
            local now = it.refresh
            it.refresh = function(row) now(row); row.gone = AD.Picks() or nil end
            it.refresh(it)
            items[#items + 1] = it
        end
    end
    -- (0.35.492) The dungeons below your level, in a menu of their own.
    if list then
        items[#items + 1] = { text = D.LOW_TITLE, opens = true, low = true,
            tipLines = { D.LOW_TITLE, string.format("Dungeons whose quests are all more than %d levels below you, and dungeons you've finished, aren't in this list. Click: all of them, each with its quests, its entrance and its map.", D.FLOOR) },
            func = function() C_Timer.After(0.05, lowMenu) end }
    end
    return items
end

-------------------------------------------------------------------------------
-- The key badge: a run worth doing (or the one you prepared). It belongs with
-- the route, so it sits atop the quest list: above the top-left corner of
-- Questie's tracker, else of the Flow Tracker, else (neither showing) well
-- clear of the arrow. Its own key-shaped picture (tools/make-key-art.py).
-------------------------------------------------------------------------------

local statusCache, statusAt, statusKey = nil, 0, nil
do
    local function status()
        -- (Worked out at most every 2 s, and again at once when you prepare
        -- or cancel a run, so the badge and its click never lag behind.)
        local key = D:Prepared()
        if GetTime() - statusAt < 2 and key == statusKey then return statusCache end
        statusAt, statusKey = GetTime(), key
        statusCache = nil
        if not (D:Suggest() and D:Available()) or currentDungeon() then return nil end
        -- (On a custom route the key only shows for a run you added to it: Focus.lua.)
        local F = ns.focus
        if F and F.KeyShows and not F.KeyShows(true, F.Active(), key ~= nil and F.HasDungeon(key)) then return nil end
        if ns.autoDungeons.Asking() then return nil end   -- (the line under the Flow Tracker asks: nobody is asked twice)
        local run = D:KeyRun()
        if not run then return nil end
        local solo = not ns.party:InGroup()
        local T = ns.theme
        statusCache = {
            icon = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\DungeonKey",
            text = ratioText(run),
            color = solo and T.muted or T.good,
            run = run,   -- (its tooltip and its clicks: DungeonTip.lua, the same as the minimap button's)
        }
        return statusCache
    end
    D.KeyStatus = status
    function D.KeyAgain() statusAt = 0 end   -- (looked at again at once)
    D.KEY_FOOT = "To take the key away: the Flow menu, Dungeons, untick \"" .. D.KEY_TEXT .. "\"."

    local badge
    -- Where it hangs: the top of whichever quest list is showing.
    local function shown(f) return f and f:IsShown() and f:GetLeft() and f end
    local function place(b)
        local list = shown(_G.Questie_BaseFrame) or shown(_G.FlowTracker)
        local arrow = not list and shown(_G.FlowNavArrow)
        if not (list or arrow) then return false end
        b:ClearAllPoints()
        if list then b:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 0, 2)
        else b:SetPoint("RIGHT", arrow, "LEFT", -40, 0) end
        return true
    end
    local function build()
        local b = CreateFrame("Button", "FlowDungeonBadge", UIParent)
        b:SetSize(26, 26)
        b:SetFrameStrata("MEDIUM")
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.text = b:CreateFontString(nil, "OVERLAY")
        b.text:SetFont(STANDARD_TEXT_FONT, 11, "OUTLINE")
        b.text:SetPoint("LEFT", b, "RIGHT", 2, 0)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnEnter", function(self)
            if self.status then ns.dungeonTip.Over(self, self.status, "ANCHOR_TOP", D.KEY_FOOT) end
        end)
        b:SetScript("OnLeave", ns.dungeonTip.Leave)
        b:SetScript("OnClick", function(self, mouse)
            ns.dungeonTip.Click(self, mouse, self.status)
            statusAt = 0
        end)
        return b
    end

    D._badge = function(make) if make then badge = badge or build() end return badge end   -- (tests)
    ns.perf.SetOnUpdate(CreateFrame("Frame"), function()
        -- (26.53.32: a run worth doing next waits until you're out of this one.)
        local ok, st = true, nil
        if not ns.Paused() then ok, st = pcall(status) end
        if not (ok and st) then
            if badge then badge.status = nil; badge:Hide() end
            return
        end
        badge = badge or build()
        if not place(badge) then badge:Hide() return end
        local c = st.color
        badge.status = st
        badge.tex:SetTexture(st.icon)
        badge.text:SetText(st.text or "")
        badge.text:SetTextColor(c[1], c[2], c[3])
        badge:Show()
    end, 1)
end

-------------------------------------------------------------------------------
-- Events: XP rate, run times, staying current
-------------------------------------------------------------------------------

local lastXP, lastMax, lastLevel
local function onXP()
    local xp, max, level = UnitXP("player"), UnitXPMax("player"), UnitLevel("player")
    if lastXP and not ns.inside.Where() then
        local gained = (level > lastLevel) and ((lastMax - lastXP) + xp) or (xp - lastXP)
        if gained > 0 then
            local s = charData("xpSamples")
            s[#s + 1] = { t = time(), xp = gained }
            while #s > 200 do table.remove(s, 1) end
        end
    end
    lastXP, lastMax, lastLevel = xp, max, level
end

-- Run timing: entering -> leaving. A death walk (out and back in within 10
-- minutes) is the same run.
local function onZone()
    local here = currentDungeon()
    local inn = ns.db.nav.dungeonIn
    if here then
        if inn and inn.key == here and inn.left and time() - inn.left < 600 then
            inn.left = nil
        elseif not (inn and inn.key == here and not inn.left) then
            ns.db.nav.dungeonIn = { key = here, t = time() }
        end
        D.dirty = true
        return
    end
    if inn and inn.key and not inn.left then inn.left = time() end
end

local function finishRun()
    local inn = ns.db.nav.dungeonIn
    if not (inn and inn.key and inn.left and time() - inn.left >= 600) then return end
    if indexState == "building" then return end   -- (26.52.120: which runs have something left isn't known yet; the next zone asks again)
    local times = charData("dungeonTimes")
    local minutes = (inn.left - inn.t) / 60
    times[inn.key] = D.LearnTime(times[inn.key], minutes)
    -- (While a route mode is on its runs were the ones in force: yours waits as it is.)
    if ns.db.nav.dungeonRun and ns.routeMode.Ask("runs") == nil then
        local finished = ns.questHeld.Finished()
        ns.db.nav.dungeonRun = D.AfterRun(ns.db.nav.dungeonRun, inn.key, function(k) return D:Run(k) end, function(run)
            if not run then return true end
            return not D.QuestsLeft(run, finished) and ns.dungeonLeft.WasIn(run.dungeon, run.wing, inn.t)
        end)
        if not ns.db.nav.dungeonRun.key then ns.db.nav.dungeonOnly = nil end
    end
    ns.db.nav.dungeonIn = {}
    D.dirty = true
end

local function dirty() D.dirty = true end
ns:On("PLAYER_XP_UPDATE", onXP)
ns:On("PLAYER_ENTERING_WORLD", function()
    onXP()
    -- (With a run on your route it's the route's own business, and its entrance waits for it: RouteReady.lua.)
    ns.startUp.Queue("dungeon quests", "route", function() buildIndex(); finishRun(); onZone() end, D:Prepared() and 1.5 or 5)
end)
ns:On("ZONE_CHANGED_NEW_AREA", function() finishRun(); onZone() end)
ns:On("QUEST_LOG_UPDATE", dirty)
ns:On("QUEST_TURNED_IN", dirty)
ns:On("PLAYER_LEVEL_UP", dirty)
