-------------------------------------------------------------------------------
-- Flow - Quests/WhoGives.lua
-- Who gives a quest, and who takes it back, said on the step (0.35.860).
--
-- A level 33 druid in Desolace: "It sent me to accept Bodyguard for Hire. Out
-- on the road there's a waypoint and a dot, but the step only says 'Accept:
-- Bodyguard for Hire'. It doesn't say who to talk to or where they are.
-- Questie's line points at the Gizelton Caravan, level 38: was that who I was
-- chasing? I found Rexxar and the caravan; neither offered me a quest." And
-- earlier, "Turn in: Sceptre of Light" looked like being sent back to where the
-- sceptre was found: it's handed in to someone else, somewhere else.
--
-- So, for every step of every quest, whatever made it:
--   * an Accept step names who gives it, first ('Cork Gizelton: accept "X"'), and a
--     hand-in names who takes it ('Azore Aldamort: turn in "X"'): the NPC, or
--     the object's name for an object (WG.Name, on each step as it's gathered;
--     0.35.944: the person first and the quest's name in quotes, it was "Accept: X
--     from Cork Gizelton");
--   * a giver the quest data says walks a path (its waypoints) is a step along
--     that path, drawn on the map as an area, and its step says so: "walks a
--     path", with where you last saw them (pointed at or targeted) and when,
--     or "it moves; look along the road" (WG.MovesLine);
--   * every talk with a giver of a quest on your route is kept: which window the
--     game showed (a gossip, a quest list, a quest) and how many quests were on
--     offer (WG.NoteTalk, from QuestData.lua's check). A giver who showed no
--     quests at all says so on the step, with why when it's known (0.35.867: see
--     "Where a giver gives their quest" below), and a quest the giver's list didn't
--     have is held with the reason in Flow Router, not dropped without a word
--     (WG.NotOfferedText).
-- Nothing here names a quest, an NPC or a zone: it reads the quest data and
-- what the game showed.
-------------------------------------------------------------------------------

local _, ns = ...
local WG = {}
ns.whoGives = WG

WG.SEEN_KEEP = 3600   -- seconds: a sighting older than this isn't "last seen"
WG.TALK_KEEP = 1800   -- seconds: a talk older than this says nothing now
WG.MAX_KEPT = 40      -- NPCs whose talks / sightings are kept
WG.watch = {}         -- npc id -> name: givers of quests on your route who walk a path (sightings kept)
WG.interest = {}      -- quest id -> true: escorts and moving givers seen by the last gather (diagnostics)
WG.offerAt = {}        -- (0.35.867) quest id -> "seen" | "start": where the last gather put a walking giver's step

-- A time of day, "14:05" (26.51.36: one for WhoGives, GiverEnds and WalkerLog, which each had a copy).
function WG.Clock(t) return date and date("%H:%M", t) or tostring(t) end
local clock = WG.Clock

-------------------------------------------------------------------------------
-- Names on the steps
-------------------------------------------------------------------------------

-- (0.35.944) The person first, the quest's name in quotes. A druid in Orgrimmar, at the step "Accept:
-- Chief Engineer Scooty from Sovik (for Gnomeregan) (D)": "I'm over here where it says to accept Chief
-- Engineer Scooty's quest, and I don't see him. Is he a patrol or something?" The quest is NAMED Chief
-- Engineer Scooty; the one to find is Sovik, who came last, after a name that reads as a person (and the
-- flight map's label, cut at 34 characters, dropped him: "Accept: Chief Engineer Scooty..."). So:
--   Sovik: accept "Chief Engineer Scooty" (for Gnomeregan) (D)
--   Azore Aldamort: turn in "Sceptre of Light"
--   Accept: "Chief Engineer Scooty"            (nobody known: still plainly a quest's name)
-- Whoever you walk to is the first word, so a row cut short anywhere still names them.
WG.VERB = { from = { "Accept: ", "accept" }, to = { "Turn in: ", "turn in" } }
local function quoted(name) return '"' .. name .. '"' end

-- Pure: the words for taking ("from") or handing in ("to") the quest `title`, with `who` when known.
function WG.Say(word, title, who)
    local v = WG.VERB[word]
    if not v or type(title) ~= "string" or title == "" then return nil end
    if type(who) == "string" and who ~= "" then return who .. ": " .. v[2] .. " " .. quoted(title) end
    return v[1] .. quoted(title)
end

-- Pure: a step's words ("Accept: X (escort)", "Bob: Turn in: X") with who gives or takes it first and
-- the quest's name in quotes; whatever stands before the verb (whose step it is) and after the name
-- (its tags) is kept. The same words back when they're said that way already.
-- (0.35.863: named already only by the whole phrase, never by the name alone: "A" is in "Accept", and
-- a giver may be named in the quest's title.)
function WG.Named(text, title, word, who)
    local v = WG.VERB[word]
    if type(text) ~= "string" or not v then return text end
    local known = type(who) == "string" and who ~= ""
    local lead = known and (who .. ": " .. v[2] .. " ") or nil
    if lead and text:find(lead, 1, true) then return text end
    local s, e = text:find(v[1], 1, true)
    if not s then
        -- No "Accept: " / "Turn in: " in it (a step worded its own way): the person first, the rest as it is.
        if not known or text:sub(1, #who + 2) == who .. ": " then return text end
        return who .. ": " .. text
    end
    local pre, rest = text:sub(1, s - 1), text:sub(e + 1)
    if rest == "" then return text end
    local name, tail
    if type(title) == "string" and title ~= "" then
        if rest:sub(1, #title + 2) == quoted(title) then name, tail = title, rest:sub(#title + 3)
        elseif rest:sub(1, #title) == title then name, tail = title, rest:sub(#title + 1) end
    end
    if not name and rest:sub(1, 1) == '"' then name, tail = rest:match('^"(.-)"(.*)$') end
    -- (No title on the step: the name runs up to its first tag.)
    if not name then name, tail = rest:match("^(.-)(%s%(.*)$") end
    if not name or name == "" then name, tail = rest, "" end
    return pre .. (lead or v[1]) .. quoted(name) .. tail
end

-- Pure: who a step's quest is taken from or handed to: the goal's own giver,
-- else its one NPC / object.
function WG.Who(g)
    if type(g) ~= "table" then return nil end
    if type(g.giver) == "string" and g.giver ~= "" then return g.giver end
    if type(g.npcs) == "table" and #g.npcs == 1 and type(g.npcs[1]) == "string" then return g.npcs[1] end
    return nil
end

-- An Accept step names its giver; a hand-in names who takes it. Changes the
-- goal in place (once: named steps are left as they are).
function WG.Name(g)
    if type(g) ~= "table" or type(g.text) ~= "string" or type(g.key) ~= "string" then return g end
    local word
    if g.key:find("^pickup:") then word = "from"
    elseif g.key:find(":done$") then word = "to" end
    if not word then return g end
    g.text = WG.Named(g.text, g.title, word, WG.Who(g))
    return g
end

-------------------------------------------------------------------------------
-- Givers who walk a path
-------------------------------------------------------------------------------

-- Pure: the quest data's waypoints of an NPC ({ [zone] = { path, ... }, each
-- path { {x, y}, ... }; a zone with one flat path too) as a spawn table
-- ({ [zone] = { {x, y}, ... } }) and how many points. nil when there's no path
-- (one point isn't a path).
function WG.PathSpawns(waypoints)
    if type(waypoints) ~= "table" then return nil, 0 end
    local out, n = {}, 0
    for zone, paths in pairs(waypoints) do
        if type(paths) == "table" then
            local list = {}
            local function add(c)
                if type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and c[1] >= 0 and c[2] >= 0 then
                    list[#list + 1] = c
                    n = n + 1
                end
            end
            for _, path in ipairs(paths) do
                if type(path) == "table" and type(path[1]) == "number" then add(path)   -- a flat path
                elseif type(path) == "table" then for _, c in ipairs(path) do add(c) end end
            end
            if #list > 0 then out[zone] = list end
        end
    end
    if n < 2 then return nil, n end
    return out, n
end

-- (0.35.870) Pure: one key for a path, the same for every NPC who walks it together (a caravan's
-- people share one path in the quest data): its zones, how many points, and the first point, rounded.
-- nil when there's no path.
function WG.PathKey(waypoints)
    local spots, n = WG.PathSpawns(waypoints)
    if not spots then return nil end
    local zones = {}
    for zone in pairs(spots) do zones[#zones + 1] = zone end
    table.sort(zones, function(a, b) return tostring(a) < tostring(b) end)
    local parts = { tostring(n) }
    for _, zone in ipairs(zones) do
        local c = spots[zone][1]
        parts[#parts + 1] = string.format("%s:%d:%d", tostring(zone), math.floor(c[1] * 10 + 0.5), math.floor(c[2] * 10 + 0.5))
    end
    return table.concat(parts, "/")
end

-- (0.35.870) Pure: who walks each path, from the quest source's list ({ { id, name, level, starter =
-- { id, name, spawns, waypoints } }, ... }, every level: a companion's quest may be above you).
-- -> { [path key] = { [npc id] = { name, spawns, quests = { { id, name, level }, ... } } } }
function WG.Companions(list)
    local out = {}
    for _, q in ipairs(list or {}) do
        local st = type(q) == "table" and q.starter or nil
        local key = type(st) == "table" and st.id and WG.PathKey(st.waypoints) or nil
        if key then
            out[key] = out[key] or {}
            local who = out[key][st.id]
            if not who then who = { name = st.name, spawns = st.spawns, quests = {} } out[key][st.id] = who end
            who.quests[#who.quests + 1] = { id = q.id, name = q.name, level = q.level }
        end
    end
    return out
end

-- (0.35.870) Pure: the line naming the others who walk a giver's path and give other quests, or nil.
-- "Flow's telling me to go talk to the same guy": at the Desolace caravan Rigger Gizelton gave the level 38
-- Gizelton Caravan where Cork Gizelton's Bodyguard for Hire was expected; both walk with the caravan.
--   st: the giver ({ id, name, waypoints }); quest: this quest's id; byKey: WG.Companions;
--   startOf(spawns) -> { map, x, y } or nil (where each of the others starts).
function WG.CompanionLine(st, quest, byKey, startOf)
    local key = type(st) == "table" and type(byKey) == "table" and WG.PathKey(st.waypoints) or nil
    local group = key and byKey[key]
    if not group then return nil end
    local ids = {}
    for id in pairs(group) do if id ~= st.id then ids[#ids + 1] = id end end
    if #ids == 0 then return nil end
    table.sort(ids)
    local parts = {}
    for _, id in ipairs(ids) do
        local who = group[id]
        local qs = {}
        for _, oq in ipairs(who.quests) do
            if oq.id ~= quest then qs[#qs + 1] = string.format("%s (level %d)", oq.name or "?", oq.level or 0) end
        end
        if #qs > 0 then
            local s = startOf and who.spawns and startOf(who.spawns) or nil
            parts[#parts + 1] = string.format("%s gives %s%s", who.name or "another", table.concat(qs, ", "),
                type(s) == "table" and s.x and string.format(" where their path starts (%.1f, %.1f)", s.x * 100, s.y * 100) or "")
        end
    end
    if #parts == 0 then return nil end
    return string.format("Not the only one on this path: %s. This quest is %s's: talk to them, and check the quest's name before you accept.",
        table.concat(parts, "; "), st.name or "the giver")
end

-- Pure: "4 min", "40 s", "2 h".
function WG.Ago(secs)
    secs = math.max(0, math.floor(secs or 0))
    if secs < 90 then return secs .. " s" end
    if secs < 5400 then return math.floor(secs / 60 + 0.5) .. " min" end
    return math.floor(secs / 3600 + 0.5) .. " h"
end

-- Pure: the step's line about a giver who walks a path.
--   seen: { sub, x, y, t } (x, y 0-1 on the map) or nil; now: time()
function WG.MovesLine(who, seen, now)
    who = who or "The giver"
    if type(seen) == "table" and seen.t and now - seen.t <= WG.SEEN_KEEP then
        local where = (type(seen.sub) == "string" and seen.sub ~= "") and seen.sub
            or string.format("%.0f, %.0f", (seen.x or 0) * 100, (seen.y or 0) * 100)
        return string.format("%s walks a path: last seen near %s, %s ago. It moves; look along the road (the map shows its path).",
            who, where, WG.Ago(now - seen.t))
    end
    return string.format("%s walks a path: it moves; look along the road (the map shows its path).", who)
end

-- (0.35.867) Pure: the step's line for a giver who walks a path, seen to offer the quest
-- at the step's spots (yours or another Flow player's). (26.51.26: with the spot, when little else is
-- known; WalkerLog.lua says more once it has seen them come by.)
function WG.SeenLine(who, spot)
    local at = type(spot) == "table" and spot.x and string.format(" (%.1f, %.1f)", spot.x * 100, spot.y * 100) or ""
    return string.format("%s walks a road; wait where they offered it before%s.", who or "The giver", at)
end

-- (0.35.867) Pure: the step's line for a giver who walks a path, whose step is where it starts.
--   start: where they start ({ map, x, y }); talk, away: your talk out on the path and how
--   far from the start it was (nil when there was none); escort: an escort's giver (0.35.868).
function WG.StartLine(who, start, talk, away, escort)
    who = who or "The giver"
    local where = type(start) == "table" and start.x and string.format(" (%.1f, %.1f)", start.x * 100, start.y * 100) or ""
    -- (26.51.26) 0.35.868 said an escort's giver offers it "once they've walked back there and reset (they disappear
    -- and come back)": never seen, and a player waited for a despawn that didn't come (the caravan came back by,
    -- heading the other way, and offered it then). Only what the quest data says, and that Flow is watching.
    local wait = escort and string.format("%s walks a road; the quest data starts them here%s. Wait for them here: Flow notes when they "
        .. "come by, which way they're heading, and where they offer it.", who, where)
        or string.format("They give it where their path starts%s: wait for them there.", where)
    if type(talk) == "table" and talk.t and away then
        return string.format("When you talked to %s at %s, out on their path %d yd from where it starts, the game showed no quests on offer. ",
            who, clock(talk.t), math.floor(away + 0.5)) .. wait
    end
    if escort then return wait end
    return string.format("%s walks a path, and out on it they've been found with no quests on offer: they give it where their path starts%s. "
        .. "Wait for them there.", who, where)
end

-- (0.35.868) Pure: where a giver who walks a path was last seen, or nil (none within WG.SEEN_KEEP).
function WG.LastSeenLine(seen, now)
    if type(seen) ~= "table" or not seen.t or not now or now - seen.t > WG.SEEN_KEEP then return nil end
    local where = (type(seen.sub) == "string" and seen.sub ~= "") and seen.sub
        or string.format("%.0f, %.0f", (seen.x or 0) * 100, (seen.y or 0) * 100)
    return string.format("Last seen near %s, %s ago.", where, WG.Ago(now - seen.t))
end

-- Pure: one more tag in a step's words: "X (escort)" -> "X (escort, walks a path)".
function WG.Tag(text, tag)
    if type(text) ~= "string" then return text end
    if text:find("%)$") then return text:sub(1, -2) .. ", " .. tag .. ")" end
    return text .. " (" .. tag .. ")"
end

-- A pickup step told who gives it and how (changes `g` in place):
--   * g.giver, so its words name them (WG.Name);
--   * an escort, or a quest you travel with someone on: g.escortQuest (Escorts.lua);
--   * a giver who walks a path: an escort's giver has the step where the path starts
--     (0.35.868); any other along the path (its spots, an area on the map), "walks a
--     path" in its words and where you last saw them;
--   * the last talk with them, when it showed no quests.
-- q: the quest source's entry ({ id, starter = { id, name, spawns, waypoints }, raw });
-- points(spawnTables) -> map points; seen, talk: the records, or nil; now: time().
-- (0.35.867) opts: { why = what the quest data says you lack (or nil), toWorld, own, shared
-- (tests: the facts and the map stand-in), companions (WG.Companions, 0.35.870), here (your spot), walkers and
-- sharedWalk (tests: GiverEnds' records, 26.51.7) }.
-- A giver who walks a path has the step where they were seen to offer it, else where their
-- path starts (an escort's, or once they had nothing out on it: WG.OfferPlace), else along it.
function WG.Decorate(g, q, points, seen, talk, now, opts)
    local st = type(q) == "table" and q.starter or nil
    if type(g) ~= "table" or type(st) ~= "table" then return g end
    opts = opts or {}
    g.giver = st.name
    local escort = ns.quests.IsEscortQuest and ns.quests.IsEscortQuest(q.raw)
    if escort then g.escortQuest = q.id end
    local path = WG.PathSpawns(st.waypoints)
    local starts = points and st.spawns and points({ st.spawns }) or nil
    local ctx = { why = opts.why }
    local said, quiet, tag
    local learned
    if path then
        local yes, no = WG.OfferSpots(q.id, opts.own, opts.shared)
        local kind, spots, away = WG.OfferPlace(starts, yes, no, talk, opts.toWorld, escort)
        g.details = g.details or {}
        -- (26.51.26) What Flow saw of them coming by: where they offer it, which way they were heading, how long
        -- until they came back (WalkerLog.lua). Only what was seen; nothing when nothing was.
        local wl = {}
        if ns.walkerLog and st.id then
            local okW, l, k = pcall(ns.walkerLog.StepLines, st.id, st.name, q.id, yes, now,
                { toWorld = opts.toWorld, store = opts.walkLog, shared = opts.walkShared, facts = opts.walkFacts })
            if okW and type(l) == "table" then wl, learned = l, k end
        end
        local function addLearned(at)
            for i = #wl, 1, -1 do table.insert(g.details, at, wl[i]) end
        end
        if kind == "seen" then
            g.points = spots
            g.offerAt = "seen"
            WG.offerAt[q.id] = "seen"
            quiet = true   -- an empty greeting out on the road says nothing more: they give it here
            g.text = WG.Tag(g.text, "where they offer it")
            if #wl > 0 then addLearned(1) else table.insert(g.details, 1, WG.SeenLine(st.name, spots and spots[#spots])) end
        elseif kind == "start" then
            g.points = spots
            g.offerAt = "start"
            WG.offerAt[q.id] = "start"
            tag = "where their path starts"   -- (26.51.7: "at the north end of their path" once its ends are known, below)
            -- Talked to at the start since, and still nothing: the reason is elsewhere (the talk line says it).
            local here = type(talk) == "table" and (talk.n or 0) == 0 and talk.map and WG.AwayYards(talk, spots, opts.toWorld)
            if not (here and here <= WG.START_YARDS) then said = WG.StartLine(st.name, spots[1], away and talk or nil, away, escort) end
            local moved = #wl == 0 and WG.LastSeenLine(seen, now) or nil
            if moved then table.insert(g.details, 1, moved) end
            addLearned(1)   -- (after the line why the step is here: `said`, put first below)
            -- (0.35.873) The path itself, in its order, for the arrow to lead along (WG.LeadFor).
            local okP, lp = pcall(ns.quests.SpreadPoints, { path }, WG.LEAD_POINTS, {})
            if okP and type(lp) == "table" and #lp >= 2 then g.leadPath = lp end
        else
            g.patrol, g.area = true, true
            local pts = points and points({ st.spawns, path }) or nil
            if pts and #pts > 0 then g.points = pts end
            g.text = WG.Tag(g.text, "walks a path")
            table.insert(g.details, 1, WG.MovesLine(st.name, seen, now))
            addLearned(2)
        end
        -- (0.35.870) Others who walk the same path and give other quests, named, so the right one is talked to.
        local other = WG.CompanionLine(st, q.id, opts.companions, function(sp)
            local pts = points and points({ sp }) or nil
            return pts and pts[1] or nil
        end)
        if other then g.details[#g.details + 1] = other end
        if st.id then WG.watch[st.id] = st.name or true end
    elseif type(talk) == "table" and talk.map then
        ctx.busy = WG.Busy(escort, false, talk, starts, opts.toWorld)
    end
    if not quiet then said = said or WG.TalkLine(st.name, talk, now, ctx) end
    if said then
        g.details = g.details or {}
        table.insert(g.details, 1, said)
    end
    -- (26.51.7) Which end of the path it's offered at, where the group was seen, when it's next there
    -- (GiverEnds.lua): first on its card. "If I need to run up there, it'd be great to know that now."
    local side
    if path and (g.offerAt == "start" or g.offerAt == "seen") and ns.giverEnds then
        -- (26.51.26) Once Flow has seen how long they take to come back by, that's said (WalkerLog.lua), not a guess from the ends.
        local timed = type(learned) == "table" and (learned.back or learned.lap or learned.again) ~= nil
        local okE, s = pcall(ns.giverEnds.Decorate, g, q, points, path, { companions = opts.companions, toWorld = opts.toWorld,
            here = opts.here, now = now, store = opts.walkers, shared = opts.sharedWalk, quietNext = timed,
            seenOf = opts.seenOf or function(id) if id == st.id and type(seen) == "table" then return seen end return WG.Seen(id) end,
            talkOf = opts.talkOf or function(id) if id == st.id and type(talk) == "table" then return talk end return WG.Talk(id) end })
        if okE then side = s end
    end
    if tag then g.text = WG.Tag(g.text, side and ("at the " .. side .. " end of their path") or tag) end
    if escort or path then WG.interest[q.id] = true end
    return g
end

-------------------------------------------------------------------------------
-- Along their path toward where it starts (0.35.873)
-------------------------------------------------------------------------------
-- "Walk the user along the path, because there is a possibility that they'll find them on the path, and
-- if they're not there, have them go to the spawn point." When a walking giver's path is on your way to
-- where it starts (no more than WG.LEAD_DETOUR of the straight line), the arrow joins it and leads along
-- it, WG.LEAD_AHEAD yards at a time, then on to the start. An escort's giver met on the road doesn't offer
-- it there as far as Flow has seen, but you see where they are; another giver may. (26.51.26: this said "they
-- reset at the start first", a guess; WalkerLog.lua learns where and when they do offer it.)
WG.LEAD_POINTS = 80     -- at most this many of the path's points kept, in order
WG.LEAD_NEAR = 80       -- yards: within this of the path you're on it; farther, the arrow joins it first
WG.LEAD_AHEAD = 60      -- yards ahead along the path the arrow points
WG.LEAD_DETOUR = 1.3    -- the way by the path may be this much longer than straight to the start

local function yd(a, b) return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2) end
-- Pure: where the arrow points on the way to `start` along `path` (world points { cont, wx, wy }, in the
-- path's order), you at `p`. -> point, "join" | "along", or nil (not on the way: straight to the start).
function WG.LeadPoint(p, path, start)
    if not (type(p) == "table" and p.wx and type(start) == "table" and start.wx and start.cont == p.cont and type(path) == "table") then return nil end
    local pts = {}
    for _, q in ipairs(path) do if type(q) == "table" and q.wx and q.cont == p.cont then pts[#pts + 1] = q end end
    if #pts < 2 then return nil end
    local direct = yd(p, start)
    if direct <= WG.START_YARDS * 2 then return nil end
    local s, sd, i, id
    for k, q in ipairs(pts) do
        local a, b = yd(q, start), yd(q, p)
        if not sd or a < sd then s, sd = k, a end
        if not id or b < id then i, id = k, b end
    end
    if i == s or sd > WG.START_YARDS * 2 then return nil end
    local dir = (s > i) and 1 or -1
    local along = 0
    for k = i, s - dir, dir do along = along + yd(pts[k], pts[k + dir]) end
    if id + along > WG.LEAD_DETOUR * direct then return nil end
    if id > WG.LEAD_NEAR then return pts[i], "join" end
    local acc = 0
    for k = i, s - dir, dir do
        acc = acc + yd(pts[k], pts[k + dir])
        if acc >= WG.LEAD_AHEAD then return pts[k + dir], "along" end
    end
    return nil
end

-- The arrow's lead for step `g` (its leadPath, put in world points once), you at `p`, its spot `pt`.
-- -> point, the words for the arrow's panel; or nil.
function WG.LeadFor(g, p, pt, toWorld)
    if type(g) ~= "table" or type(g.leadPath) ~= "table" then return nil end
    if not g.leadWorld then
        local w = {}
        toWorld = toWorld or function(map, x, y) return ns.nav:ToWorld(map, x, y) end
        for _, q in ipairs(g.leadPath) do
            local cont, wx, wy = toWorld(q.map, q.x, q.y)
            if cont and wx then w[#w + 1] = { cont = cont, wx = wx, wy = wy } end
        end
        g.leadWorld = w
    end
    local lead, how = WG.LeadPoint(p, g.leadWorld, pt)
    if not lead then return nil end
    local who = g.giver or "the giver"
    local words = (how == "join" and "To their path, then along it" or "Along their path") .. " toward where it starts: you may meet " .. who .. " on it."
    -- (26.51.26: it said "they give the quest only once back at the start", never seen.)
    if g.escortQuest then words = words .. " (Out on the road they may have nothing on offer: Flow notes where they offer it.)" end
    return lead, words
end

-- The NPC ID in a GUID ("Creature-0-...-11625-...", a vehicle's too), or nil (also WalkerLog's).
function WG.NpcIdOfGuid(guid)
    return type(guid) == "string" and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end
-- The NPC ID in a unit's GUID, or nil.
local function npcIdOf(unit)
    return WG.NpcIdOfGuid(UnitGUID and ns.api.Safe(UnitGUID(unit)))
end
WG.NpcIdOf = npcIdOf

-- Keeps at most WG.MAX_KEPT entries (the oldest go).
local function trim(list)
    local n, oldest, oldKey = 0, nil, nil
    for k, e in pairs(list) do
        n = n + 1
        if type(e) ~= "table" or not oldest or (e.t or 0) < oldest then oldest, oldKey = type(e) == "table" and e.t or 0, k end
    end
    if n > WG.MAX_KEPT and oldKey then list[oldKey] = nil end
end

-- Pure enough: a sighting of NPC `id` with you at `pos` ({ map, x, y }), in `sub`.
function WG.NoteSeen(id, pos, sub, now)
    if not (id and type(pos) == "table" and ns.db and ns.db.quests) then return end
    ns.db.quests.giverSeen = ns.db.quests.giverSeen or {}
    ns.db.quests.giverSeen[id] = { map = pos.map, x = pos.x, y = pos.y, sub = sub, t = now }
    trim(ns.db.quests.giverSeen)
end
function WG.Seen(id) return id and ns.db and ns.db.quests and ns.db.quests.giverSeen and ns.db.quests.giverSeen[id] or nil end

-- Pointed at or targeted: a giver Flow watches is where you are.
local function sighting(unit)
    local id = npcIdOf(unit)
    -- (26.51.26) A giver Flow keeps contacts of stays watched while their quest is in your log (an escort under way).
    if not (id and (WG.watch[id] or (ns.walkerLog and ns.walkerLog.Knows(id)))) then return end
    local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    local sub = GetSubZoneText and ns.api.Safe(GetSubZoneText()) or nil
    if pos then WG.NoteSeen(id, pos, sub, time()) end
    -- (26.51.26) Kept with when, where, moving or not: which way they head and when they come back by (WalkerLog.lua).
    if pos and ns.walkerLog then pcall(ns.walkerLog.Seen, id, unit, pos, time()) end
    -- (26.51.7) Which end of their path the group is at, and a new spawn of them (GiverEnds.lua).
    if pos and ns.giverEnds then ns.giverEnds.Sighted(id, pos, sub, UnitGUID and ns.api.Safe(UnitGUID(unit)) or nil, time()) end
    -- (0.35.872) A giver you waited for and moved on from is back: their step comes back now.
    for _, rec in pairs(ns.db.quests.giverAway or {}) do
        if type(rec) == "table" and rec.npc == id and ns.nav and ns.nav.RequestCollect then
            ns.nav.RequestCollect("a giver you waited for is back")
            break
        end
    end
end
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(sighting, "mouseover") end)
ns:On("PLAYER_TARGET_CHANGED", function() pcall(sighting, "target") end)
-- (0.35.872) And their nameplate, when the game shows friendly ones.
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(sighting, unit) end)

-------------------------------------------------------------------------------
-- Waiting where their path starts (0.35.872)
-------------------------------------------------------------------------------
-- "Have them go to the spawn point and just say wait until they spawn, or go do another quest. That's the
-- hard thing: should we go on to another one and come back?" Flow can't know when a caravan gets back, so:
-- at the step where a giver's path starts, you wait up to WG.WAIT_SECS (the step says until when); if they
-- haven't been seen (pointed at, targeted, a nameplate) or talked to by then, the step is held for
-- WG.AWAY_SECS and the route goes on to other steps. Seeing them again brings it straight back.
WG.WAIT_SECS = 120
WG.AWAY_SECS = 600
WG.arrive = {}   -- quest id -> when you came within WG.START_YARDS of its start (this session)

-- Pure but for its records: the step `g` of quest `q` (its giver `npc`), you at `pos` at `now`.
--   seen, talk: the giver's last sighting and talk records (or nil); store: giverAway; arrive: WG.arrive.
-- -> "held", text (moved on: hold it) | "waiting", text (you're there: a line for its card) | nil
function WG.AwayCheck(g, quest, npc, who, pos, now, seen, talk, store, arrive, toWorld)
    if type(g) ~= "table" or g.offerAt ~= "start" or type(g.points) ~= "table" or not g.points[1] then return nil end
    if type(store) ~= "table" or type(arrive) ~= "table" or not now then return nil end
    who = who or "The giver"
    local function since(rec, t) return type(rec) == "table" and rec.t and rec.t >= t end
    local rec = store[quest]
    if type(rec) == "table" then
        if since(seen, rec.t) or since(talk, rec.t) or now - (rec.t or 0) >= WG.AWAY_SECS then
            store[quest] = nil
        else
            return "held", string.format("%s wasn't where their path starts when you waited there (%s): back on the route at %s, "
                .. "or as soon as you see them", who, clock(rec.t), clock(rec.t + WG.AWAY_SECS))
        end
    end
    local d = type(pos) == "table" and WG.Yards(pos, g.points[1], toWorld) or nil
    if not d then return nil end
    if d > WG.START_YARDS * 2 then arrive[quest] = nil return nil end
    if d > WG.START_YARDS then return nil end
    arrive[quest] = arrive[quest] or now
    local came = arrive[quest]
    if since(seen, came) or since(talk, came) then return nil end
    if now - came >= WG.WAIT_SECS then
        store[quest] = { t = now, npc = npc }
        arrive[quest] = nil
        return "held", string.format("%s wasn't where their path starts when you waited there (%s): back on the route at %s, "
            .. "or as soon as you see them", who, clock(now), clock(now + WG.AWAY_SECS))
    end
    return "waiting", string.format("Waiting for %s here: if they don't come by %s, Flow goes on to other steps and brings this "
        .. "back in %d minutes (or as soon as you see them).", who, clock(came + WG.WAIT_SECS), math.floor(WG.AWAY_SECS / 60))
end

-- The same on a pickup step, from the saved records and where you are (Goals.lua). -> true when held.
function WG.Away(g, q, pos, now)
    local st = type(q) == "table" and q.starter or nil
    if not (st and ns.db and ns.db.quests) then return false end
    ns.db.quests.giverAway = ns.db.quests.giverAway or {}
    local kind, text = WG.AwayCheck(g, q.id, st.id, st.name, pos, now, WG.Seen(st.id), WG.Talk(st.id), ns.db.quests.giverAway, WG.arrive)
    if kind == "held" and not g.blockedBy then
        g.blockedBy, g.blockedShort = text, "not back yet"
        return true
    elseif kind == "waiting" then
        g.details = g.details or {}
        table.insert(g.details, 1, text)
    end
    return false
end

-------------------------------------------------------------------------------
-- Talks with givers
-------------------------------------------------------------------------------

WG.WINDOW = { GOSSIP_SHOW = "a gossip window", QUEST_GREETING = "a quest list", QUEST_DETAIL = "a quest",
    QUEST_PROGRESS = "a hand-in", QUEST_COMPLETE = "a hand-in" }

-- A talk with quest giver `id`: which window the game showed and the quests on
-- offer (`offered` from Q.OfferedNow: { [id or title] = true }, or nil when none
-- of their quests were on screen).
-- (0.35.867) pos: where you stood ({ map, x, y }, the giver within reach), and say: the
-- greeting's first words, so "showed no quests" can be told apart: out on their path,
-- away from where they stand, or right where the quest data puts them.
function WG.NoteTalk(id, name, event, offered, now, pos, say)
    if not (id and ns.db and ns.db.quests) then return end
    local ids, n = {}, 0
    for k in pairs(type(offered) == "table" and offered or {}) do
        if type(k) == "number" then ids[#ids + 1] = k; n = n + 1 end
    end
    if n == 0 then for k in pairs(type(offered) == "table" and offered or {}) do if type(k) == "string" then n = n + 1 end end end
    ns.db.quests.giverTalk = ns.db.quests.giverTalk or {}
    local e = { name = name, w = event, n = n, ids = ids, t = now }
    if type(pos) == "table" and pos.map and pos.x and pos.y then e.map, e.x, e.y = pos.map, pos.x, pos.y end
    if type(say) == "string" and say ~= "" then e.say = say:gsub("[\r\n]+", " "):sub(1, 120) end
    ns.db.quests.giverTalk[id] = e
    trim(ns.db.quests.giverTalk)
end

-------------------------------------------------------------------------------
-- Where a giver gives their quest (0.35.867)
--
-- The same druid found Cork Gizelton out on the caravan road: his greeting had
-- no quests at all (20:28), and Rigger Gizelton's neither (20:46). The quest data
-- asks nothing of you for Bodyguard for Hire (no race, no quest before it, level
-- 30), so it wasn't a prerequisite: 0.35.860 had made the step "anywhere along his
-- path", and out on the road he gives nothing. Where the quest data puts him (his
-- spawn, the start of his path) is where he gives it.
--
-- So, for any giver, from what the game showed:
--   * a giver who walks a path and showed no quests out on it (farther than
--     WG.START_YARDS from every spot where they start) has the step where they
--     start, and says so;
--   * where a giver offered the quest is kept (a fact, shared with /flow places
--     share), and once known the step is there;
--   * "they may be walking another player's escort" only with evidence: an escort's
--     giver who stands in one place (no path) found away from it;
--   * at the right spot with nothing on offer: the step names what you lack, or says
--     the game didn't say why and keeps it as a fact (shared), so the data gets put
--     right for everyone.
-------------------------------------------------------------------------------

WG.START_YARDS = 60   -- a talk this near a spot where the giver starts is "where they start"
WG.SPOT_KEEP = 4      -- spots kept per quest, of each kind (offered there / nothing there)

-- A map spot as a world spot, through the route's own conversion (also GiverEnds'). -> cont, wx, wy
function WG.MapToWorld(map, x, y)
    if ns.nav and ns.nav.ToWorld then return ns.nav:ToWorld(map, x, y) end
    return nil
end
local toWorldDefault = WG.MapToWorld

-- Pure: yards between two map spots ({ map, x, y }, 0-1), nil when they can't be compared.
-- toWorld(map, x, y) -> cont, wx, wy (Nav's N:ToWorld; tests pass their own).
function WG.Yards(a, b, toWorld)
    if type(a) ~= "table" or type(b) ~= "table" then return nil end
    toWorld = toWorld or toWorldDefault
    local ca, ax, ay = toWorld(a.map, a.x, a.y)
    local cb, bx, by = toWorld(b.map, b.x, b.y)
    if not (ax and ay and bx and by) or ca ~= cb then return nil end
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- Pure: yards from `spot` to the nearest of `starts`, nil when none compares.
function WG.AwayYards(spot, starts, toWorld)
    local best
    for _, p in ipairs(type(starts) == "table" and starts or {}) do
        local d = WG.Yards(spot, p, toWorld)
        if d and (not best or d < best) then best = d end
    end
    return best
end

-- Pure: a spot added to a list, unless one is already right there (within 0.02 of the
-- map); at most WG.SPOT_KEEP (the oldest goes). -> true when added.
function WG.AddSpot(list, spot)
    if type(list) ~= "table" or type(spot) ~= "table" or not (spot.map and spot.x and spot.y) then return false end
    for _, p in ipairs(list) do
        if p.map == spot.map and math.abs(p.x - spot.x) < 0.02 and math.abs(p.y - spot.y) < 0.02 then return false end
    end
    list[#list + 1] = { map = spot.map, x = math.floor(spot.x * 10000 + 0.5) / 10000, y = math.floor(spot.y * 10000 + 0.5) / 10000 }
    while #list > WG.SPOT_KEEP do table.remove(list, 1) end
    return true
end

-- Pure enough: where quest `quest`'s giver `npc` did (yes) or didn't offer it, into
-- `store` (ns.db.facts.givers: { [quest] = { n = npc, yes = { spots }, no = { spots } } }).
function WG.NoteOfferSpot(store, quest, npc, yes, spot)
    if type(store) ~= "table" or type(quest) ~= "number" then return false end
    local e = store[quest] or { n = npc, yes = {}, no = {} }
    store[quest] = e
    e.n = npc or e.n
    e.yes, e.no = e.yes or {}, e.no or {}
    return WG.AddSpot(yes and e.yes or e.no, spot)
end

-- Where a quest's giver offered it and where they didn't: yours, then what came with
-- Flow (Facts.lua F.Shared().givers). -> yes, no (lists of spots, maybe empty)
function WG.OfferSpots(quest, own, shared)
    own = own or (ns.db and ns.db.facts and ns.db.facts.givers) or {}
    shared = shared or (ns.facts and ns.facts.Shared and ns.facts.Shared().givers) or {}
    local yes, no = {}, {}
    for _, src in ipairs({ own, shared }) do
        local e = src[quest]
        if type(e) == "table" then
            for _, p in ipairs(e.yes or {}) do WG.AddSpot(yes, p) end
            for _, p in ipairs(e.no or {}) do WG.AddSpot(no, p) end
        end
    end
    return yes, no
end

-- Pure: where the step for a giver who walks a path goes, by what the game showed.
--   starts: the spots where they start (their spawns); yes / no: spots where they did /
--   didn't offer it (facts); talk: the last talk with them (giverTalk), or nil.
-- -> "seen", spots     where they were seen to offer it
--    "start", starts, away   where their path starts: an escort's giver always (0.35.868), any
--                            other once they had nothing out on their path (away: yards from the
--                            start of your empty talk, nil when there was none or a shared fact says so)
--    nil                along their path, as 0.35.860 (a giver who isn't an escort's, nothing known)
-- escort: the quest is one you go along with them on.
-- (0.35.868) The same druid, at the caravan road's south end: "the caravan had to walk to 45.4, 75.3,
-- then it disappeared and reappeared, and then had the quest. Sitting at that point is the secret."
-- An escort's path is the escort itself: its giver's step is where the path starts until Flow has seen
-- where they offer it. (26.51.26: "once they've walked back there and been reset" was a guess, and wrong
-- for the Desolace caravan: it came back by heading the other way and offered it then, no despawn.)
-- A giver who wanders and isn't an escort's still has the step along their path until the game shows otherwise.
function WG.OfferPlace(starts, yes, no, talk, toWorld, escort)
    if type(yes) == "table" and #yes > 0 then return "seen", yes end
    if type(starts) ~= "table" or #starts == 0 then return nil end
    local away
    if type(talk) == "table" and (talk.n or 0) == 0 and talk.map and (talk.w == "GOSSIP_SHOW" or talk.w == "QUEST_GREETING") then
        local d = WG.AwayYards(talk, starts, toWorld)
        if d and d > WG.START_YARDS then away = d end
    end
    if away or escort then return "start", starts, away end
    for _, p in ipairs(type(no) == "table" and no or {}) do
        local d = WG.AwayYards(p, starts, toWorld)
        if d and d > WG.START_YARDS then return "start", starts, nil end
    end
    return nil
end

-- Pure: is there evidence the giver is out walking someone else's escort? An escort's
-- giver who stands in one place (the quest data gives them no path) talked to, or seen,
-- away from where they stand.
function WG.Busy(escort, walks, spot, starts, toWorld)
    if not escort or walks then return false end
    local d = WG.AwayYards(spot, starts, toWorld)
    return d ~= nil and d > WG.START_YARDS
end

-- What a talk with a quest giver showed about each of their quests, kept as facts
-- (QuestData.lua's check, every talk). npc: the quest data's NPC ({ questStarts,
-- spawns, waypoints }); offered: Q.OfferedNow's answer; detail: the quest on screen
-- (a quest window), or nil; judge(questID) -> true for a quest they should be offering
-- you (not done or in your log, and the quest data asks nothing you lack), and its name.
-- Only givers who walk a path, and only a list on screen says "not here".
function WG.NoteOffers(npcId, npc, event, offered, detail, pos, judge)
    if not (type(npc) == "table" and type(pos) == "table" and pos.map and ns.db and ns.db.facts) then return 0 end
    if not WG.PathSpawns(npc.waypoints) then return 0 end
    ns.db.facts.givers = ns.db.facts.givers or {}
    local list = event == "GOSSIP_SHOW" or event == "QUEST_GREETING"
    local n = 0
    for _, qid in ipairs(npc.questStarts or {}) do
        local expected, name = false, nil
        if judge then expected, name = judge(qid) end
        local on = type(offered) == "table" and (offered[qid] or (name and offered[name]))
        local yes = on or (detail ~= nil and detail == qid)
        if yes then
            if WG.NoteOfferSpot(ns.db.facts.givers, qid, npcId, true, pos) then n = n + 1 end
        elseif list and expected then
            if WG.NoteOfferSpot(ns.db.facts.givers, qid, npcId, false, pos) then
                n = n + 1
                ns:Log("facts", string.format("%s had no quest %d on offer at %.1f, %.1f", tostring(npc.name), qid, pos.x * 100, pos.y * 100))
            end
        end
    end
    return n
end
function WG.Talk(id) return id and ns.db and ns.db.quests and ns.db.quests.giverTalk and ns.db.quests.giverTalk[id] or nil end

-- Pure: what the last talk with a pickup's giver says now, or nil. A talk that
-- showed no quests at all says why, from what's known (0.35.867):
--   ctx.why    what the quest data says you lack (Q.WhyText), named;
--   ctx.busy   evidence they're out on another player's escort (WG.Busy);
--   else       the game didn't say why, and Flow's data names nothing you lack.
-- (0.35.860 said "they may be walking another player's escort" for any escort's
-- giver, with nothing to show for it: Cork Gizelton was out on his path.)
function WG.TalkLine(who, talk, now, ctx)
    if type(talk) ~= "table" or not talk.t or now - talk.t > WG.TALK_KEEP then return nil end
    if (talk.n or 0) > 0 then return nil end
    ctx = type(ctx) == "table" and ctx or {}
    local line = string.format("When you talked to %s at %s, the game showed %s with no quests on offer", who or "the giver",
        clock(talk.t), WG.WINDOW[talk.w] or "a window")
    if ctx.why then return line .. ": " .. ctx.why .. "." end
    if ctx.busy then return line .. ", away from where they stand: they may be walking another player's escort. Wait where they stand: they come back." end
    return line .. ". The game didn't say why, and Flow's quest data names nothing you lack: talk to them again later."
end

-- Pure: why a quest its giver didn't offer is held. e: the not-offered record
-- ({ firstAt, hiddenAt, npc, escort, busy }); back: when Flow looks again; why: what
-- the quest data says you lack (Q.WhyText), or nil. "Another player's escort" only
-- with evidence (e.busy: WG.Busy when it was recorded).
function WG.NotOfferedText(who, e, back, why)
    who = (type(e) == "table" and e.npc) or who or "its giver"
    local at = type(e) == "table" and (e.hiddenAt or e.firstAt) or nil
    local line = string.format("Not offered when you talked to %s%s", who, at and (" at " .. clock(at)) or "")
    if type(why) == "string" and why ~= "" then line = line .. ": " .. why
    elseif type(e) == "table" and e.busy then line = line .. ", away from where they stand: they may be walking another player's escort"
    else line = line .. ": the game didn't say why" end
    return line .. (back and (". Flow looks again after " .. clock(back) .. ".") or ".")
end

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
end)
ns:PerCharacter("quests.giverTalk")
ns:PerCharacter("quests.giverSeen")
ns:PerCharacter("quests.giverAway")   -- (0.35.872: a giver you waited for at the start of their path)

-- (Every step gets its giver named as it's gathered: Nav.lua's gatherFrom.)
ns.quests.NameGiver = WG.Name
