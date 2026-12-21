-------------------------------------------------------------------------------
-- Flow - Quests/WalkerLog.lua
-- When and where a quest giver who walks a road comes by, learned from what
-- you saw (26.51.26).
--
-- A level 36 druid in Desolace, waiting at the caravan's spawn for Bodyguard for
-- Hire: "They just came running through ... They did not respawn at the start
-- point. So what triggers the fresh spawn with quest offer? They were going the
-- other way, and then they just came back by, going the opposite way. It took a
-- little while ... And when he's going the other way, then I could accept the
-- quest."
--
-- 26.51.7's step had said the giver offers it "once they've walked back there
-- and reset (they disappear and come back)": a guess, never seen, and it had the
-- player wait for a despawn that didn't come. The diagnostics said what did
-- happen: the caravan passed the spawn heading west at 20:45, had nothing on
-- offer at 20:48, came back by heading the other way 14 minutes later, and Cork
-- gave the quest then, at 66.6, 37.4.
--
-- So, for any quest giver who walks a road (not this caravan alone), Flow keeps
-- what it saw and says only that:
--   * every contact with them (pointed at, targeted, a nameplate, a talk, the
--     quest taken from them) is kept, a bounded list per walking group
--     (ns.db.quests.walkLog, per character: the clock times are this realm's):
--     when, where, moving or standing (the game's speed for the unit), and how
--     many quests a talk showed;
--   * which way they were heading: two spots of one contact (followed while
--     targeted, or pointed at again), or two contacts a few minutes apart;
--   * from those: where they offer the quest (where it was offered or taken),
--     how long after passing one way they came back the other (or round the same
--     way), the quickest seen and how many times, and the way they were heading
--     when they offered it, against a talk going the other way that showed none;
--   * the step says what's known, plainly: "Cork Gizelton offers it at 66.6, 37.4,
--     heading south: seen once, last at 21:00." "Last seen passing near 60.4, 38.2
--     at 20:48 heading west; they came back the other way 14 min later last time."
--     When little is known: "Cork Gizelton walks a road; wait where they offered it
--     before (66.6, 37.4)." Never a despawn or a reset nobody saw;
--   * an escort that fails says why, when Flow can tell (someone with you died, its
--     time ran out, you died, none of them in sight), what attacked it, and that
--     the giver offers it again at the offer spot when they next come by.
-- The return time and heading are shared (W lines, share-facts.ps1); the clock
-- times aren't. Nothing here names a quest, an NPC or a zone.
-------------------------------------------------------------------------------

local _, ns = ...
local WL = {}
ns.walkerLog = WL

WL.KEEP = 40            -- contacts kept per walking group (the oldest go)
WL.GROUPS = 12          -- walking groups kept (the one seen longest ago goes)
WL.MERGE_SECS = 20      -- sightings of one NPC this close together are one contact (its first and last spot)
WL.MOVE_YARDS = 25      -- a contact's two spots this far apart: they were moving, that way
WL.TRACK_SECS = 300     -- two contacts this close in time ...
WL.STEP_YARDS = 50      -- ... and this far apart say which way they were heading
WL.NEAR_YARDS = 150     -- this near where they offer it is "there"
WL.PASS_GAP = 300       -- contacts there this close together are one pass
WL.MAX_GAP = 4 * 3600   -- a gap between passes longer than this says nothing about their time round
WL.LAST_KEEP = 3600     -- a contact this recent is "last seen"
WL.TALK_SECS = 60       -- a quest taken this soon after a talk was taken from that NPC
WL.DIED_SECS = 120      -- a death this soon before an escort failed is named as why
WL.TIME_SLACK = 10      -- an escort failed this near its time limit ran out of time

WL.last = {}            -- quest id -> { who, k } what the last gather learned (diagnostics)
WL.deaths = {}          -- friendly NPCs seen to die during an escort this session: { t, npc, name }
WL.lastTalk = nil       -- { npc, name, t, walks }: the last talk with a quest giver

local function clock(t) return date and date("%H:%M", t) or tostring(t) end
local function yards(a, b, toWorld)
    local WG = ns.whoGives
    if not (WG and WG.Yards) then return nil end
    return WG.Yards(a, b, toWorld)
end
local function side(to, from, toWorld)
    local GE = ns.giverEnds
    return GE and GE.Side and GE.Side(to, from, toWorld) or nil
end
local function mins(secs) return math.floor((secs or 0) / 60 + 0.5) end
local function times(n)
    if n == 1 then return "once" elseif n == 2 then return "twice" end
    return tostring(n) .. " times"
end
local function round(v) return math.floor(v * 10000 + 0.5) / 10000 end
local function spotOf(e, last)
    if last and e.x2 then return { map = e.map, x = e.x2, y = e.y2 } end
    return { map = e.map, x = e.x, y = e.y }
end

-------------------------------------------------------------------------------
-- The log
-------------------------------------------------------------------------------

function WL.Store()
    if not (ns.db and ns.db.quests) then return nil end
    ns.db.quests.walkLog = ns.db.quests.walkLog or {}
    return ns.db.quests.walkLog
end

-- Pure: the group an NPC's contacts are kept under: its walking group (GiverEnds' lowest NPC id of the
-- people who walk one path), else a group already keeping them, else the NPC itself.
function WL.GroupOf(store, npc, groups)
    local g = type(groups) == "table" and groups[npc] or nil
    if type(g) == "table" and g.gid then return g.gid end
    for gid, r in pairs(type(store) == "table" and store or {}) do
        if type(r) == "table" and type(r.npcs) == "table" and r.npcs[npc] then return gid end
    end
    return npc
end

-- Is NPC `npc` one Flow keeps contacts of (it walks a road, and was seen before)?
function WL.Knows(npc)
    local store = ns.db and ns.db.quests and ns.db.quests.walkLog
    if not (npc and type(store) == "table") then return false end
    for _, r in pairs(store) do
        if type(r) == "table" and type(r.npcs) == "table" and r.npcs[npc] then return true end
    end
    return false
end

-- Pure enough: one contact with NPC `npc` (of group `gid`) into `store`.
--   e: { k = "seen" | "talk" | "accept", map, x, y (0-1), mv (moving: true / false / nil), n (a talk's quests
--   on offer), q (the quest taken) }. A sighting of the same NPC within WL.MERGE_SECS of the last is the same
--   contact: its last spot and time move on (so a contact followed while targeted has two spots).
-- -> the contact kept, the group's record
function WL.Add(store, gid, npc, name, e, now)
    if type(store) ~= "table" or not gid or type(e) ~= "table" or not (e.map and e.x and e.y) or not now then return nil end
    local r = store[gid]
    if type(r) ~= "table" then r = { npcs = {}, e = {} } store[gid] = r end
    r.npcs, r.e = type(r.npcs) == "table" and r.npcs or {}, type(r.e) == "table" and r.e or {}
    if npc then r.npcs[npc] = (type(name) == "string" and name ~= "") and name or r.npcs[npc] or true end
    r.at = now
    local last = r.e[#r.e]
    if e.k == "seen" and type(last) == "table" and last.k == "seen" and last.npc == npc
        and now >= (last.t2 or last.t) and now - (last.t2 or last.t) <= WL.MERGE_SECS then
        last.t2, last.x2, last.y2 = now, round(e.x), round(e.y)
        if e.mv == true then last.mv = true elseif last.mv == nil then last.mv = e.mv end
        return last, r
    end
    local rec = { t = now, k = e.k or "seen", npc = npc, map = e.map, x = round(e.x), y = round(e.y), mv = e.mv, n = e.n, q = e.q }
    r.e[#r.e + 1] = rec
    while #r.e > WL.KEEP do table.remove(r.e, 1) end
    local n, oldest, oldKey = 0, nil, nil
    for k, v in pairs(store) do
        n = n + 1
        local at = type(v) == "table" and v.at or 0
        if k ~= gid and (not oldest or at < oldest) then oldest, oldKey = at, k end
    end
    if n > WL.GROUPS and oldKey then store[oldKey] = nil end
    return rec, r
end

-------------------------------------------------------------------------------
-- What the contacts say (pure: the contacts and the map's arithmetic passed in)
-------------------------------------------------------------------------------

-- Which way the group was heading at contact i ("north", "south", "east", "west"), or nil: its own two spots,
-- else where they were next (or had been) a few minutes later (before), far enough away to tell.
function WL.Way(list, i, toWorld)
    local e = type(list) == "table" and list[i] or nil
    if type(e) ~= "table" then return nil end
    local a = spotOf(e)
    if e.x2 then
        local b = spotOf(e, true)
        local d = yards(a, b, toWorld)
        if d and d >= WL.MOVE_YARDS then return side(b, a, toWorld) end
    end
    local nx = list[i + 1]
    if type(nx) == "table" and nx.t >= (e.t2 or e.t) and nx.t - (e.t2 or e.t) <= WL.TRACK_SECS then
        local from, to = spotOf(e, true), spotOf(nx)
        local d = yards(from, to, toWorld)
        if d and d >= WL.STEP_YARDS then return side(to, from, toWorld) end
    end
    local pv = list[i - 1]
    if type(pv) == "table" and e.t >= (pv.t2 or pv.t) and e.t - (pv.t2 or pv.t) <= WL.TRACK_SECS then
        local from = spotOf(pv, true)
        local d = yards(from, a, toWorld)
        if d and d >= WL.STEP_YARDS then return side(a, from, toWorld) end
    end
    return nil
end

-- Moving (true), standing (false) or not known (nil): the game's speed for them, else their own two spots.
function WL.Moving(e, toWorld)
    if type(e) ~= "table" then return nil end
    if e.mv ~= nil then return e.mv end
    if e.x2 then
        local d = yards(spotOf(e), spotOf(e, true), toWorld)
        if d and d >= WL.MOVE_YARDS then return true end
    end
    return nil
end

local function offers(e, quest, npc)
    if type(e) ~= "table" then return false end
    if e.k == "accept" then return quest == nil or e.q == nil or e.q == quest end
    return e.k == "talk" and (npc == nil or e.npc == npc) and (e.n or 0) > 0
end

-- Where quest `quest`'s giver `npc` offers it: the latest spot it was taken or offered at (yours), else one kept
-- from before (WG.OfferSpots' "yes", yours or shared). -> spot, how many times you saw it offered, when last
function WL.OfferSpot(list, yes, quest, npc)
    local spot, n, last = nil, 0, nil
    for _, e in ipairs(type(list) == "table" and list or {}) do
        if offers(e, quest, npc) then spot, n, last = spotOf(e), n + 1, e.t end
    end
    if spot then return spot, n, last end
    if type(yes) == "table" and type(yes[#yes]) == "table" and yes[#yes].map then return yes[#yes], 0, nil end
    return nil, 0, nil
end

-- The times the group came by `spot`: { { t, t2, way, offered } } in order, contacts within WL.PASS_GAP of
-- each other one pass.
function WL.Passes(list, spot, toWorld, quest, npc)
    local out, cur = {}, nil
    for i, e in ipairs(type(list) == "table" and list or {}) do
        local d = type(e) == "table" and yards(spot, spotOf(e), toWorld) or nil
        if d and d <= WL.NEAR_YARDS then
            local way = WL.Way(list, i, toWorld)
            if cur and e.t - cur.t2 <= WL.PASS_GAP then
                cur.t2 = math.max(cur.t2, e.t2 or e.t)
                cur.way = cur.way or way
            else
                cur = { t = e.t, t2 = e.t2 or e.t, way = way }
                out[#out + 1] = cur
            end
            if offers(e, quest, npc) then cur.offered = true end
        end
    end
    return out
end

-- How long after one pass the next came: back the other way, round the same way, or either (a way not known).
-- Each the quickest seen (a longer gap may hold a pass nobody saw), and how many such gaps.
-- -> { back = { secs, n }, lap = { secs, n }, again = { secs, n } } (each nil when none)
function WL.Times(passes)
    local back, lap, again = {}, {}, {}
    for i = 2, #(type(passes) == "table" and passes or {}) do
        local a, b = passes[i - 1], passes[i]
        local gap = b.t - a.t
        if gap > WL.PASS_GAP and gap <= WL.MAX_GAP then
            local into = (a.way and b.way) and (a.way ~= b.way and back or lap) or again
            into[#into + 1] = gap
        end
    end
    local function best(l)
        if #l == 0 then return nil end
        local m = l[1]
        for _, v in ipairs(l) do if v < m then m = v end end
        return { secs = m, n = #l }
    end
    return { back = best(back), lap = best(lap), again = best(again) }
end

-- The way they were heading when they offered the quest (every time it's known, the same), and a talk heading
-- another way that showed nothing on offer. -> { way, n, noWay, noT } or nil
function WL.OneWay(list, quest, npc, toWorld)
    local way, n, mixed, empties = nil, 0, false, {}
    for i, e in ipairs(type(list) == "table" and list or {}) do
        local offered = offers(e, quest, npc)
        local empty = type(e) == "table" and e.k == "talk" and (npc == nil or e.npc == npc) and (e.n or 0) == 0
        if offered or empty then
            local w = WL.Way(list, i, toWorld)
            if w and offered then
                if way and way ~= w then mixed = true end
                way, n = way or w, n + 1
            elseif w and empty then
                empties[#empties + 1] = { way = w, t = e.t }
            end
        end
    end
    if mixed or not way then return nil end
    local out = { way = way, n = n }
    for _, x in ipairs(empties) do
        if x.way ~= way then out.noWay, out.noT = x.way, x.t end
    end
    return out
end

-- Everything known about quest `quest`'s walking giver `npc`, from their group's record.
--   rec: the group's record ({ e = contacts }); yes: spots kept where it was offered (WG.OfferSpots).
-- -> { spot, offers, lastOffer, passes, back, lap, again, one, last = { t, map, x, y, way, mv, there }, n }
function WL.Learn(rec, quest, npc, yes, toWorld)
    local list = type(rec) == "table" and type(rec.e) == "table" and rec.e or {}
    local k = { n = #list }
    k.spot, k.offers, k.lastOffer = WL.OfferSpot(list, yes, quest, npc)
    if k.spot then
        k.passes = WL.Passes(list, k.spot, toWorld, quest, npc)
        local tm = WL.Times(k.passes)
        k.back, k.lap, k.again = tm.back, tm.lap, tm.again
    end
    k.one = WL.OneWay(list, quest, npc, toWorld)
    local e = list[#list]
    if type(e) == "table" then
        local s = spotOf(e, true)
        local d = k.spot and yards(k.spot, s, toWorld) or nil
        k.last = { t = e.t2 or e.t, map = s.map, x = s.x, y = s.y, way = WL.Way(list, #list, toWorld), mv = WL.Moving(e, toWorld),
            there = d ~= nil and d <= WL.NEAR_YARDS, k = e.k }
    end
    return k
end

-------------------------------------------------------------------------------
-- In words
-------------------------------------------------------------------------------

-- Pure: the time line's middle: "they came back the other way 14 min later last time", or nil.
--   shared: { back, way } that came with Flow (another player's), used when you've seen no time yourself.
function WL.TimeWords(k, shared)
    if type(k) ~= "table" then return nil end
    local function n(x) return x.n > 1 and string.format(" (the quickest of %d times seen)", x.n) or " last time" end
    if k.back then return string.format("they came back the other way %d min later%s", mins(k.back.secs), n(k.back)) end
    if k.lap then return string.format("heading the same way, they came round again %d min later%s", mins(k.lap.secs), n(k.lap)) end
    if k.again then return string.format("they came by again %d min later%s", mins(k.again.secs), n(k.again)) end
    local sb = type(shared) == "table" and tonumber(shared.back) or nil
    if sb and sb > 0 then return string.format("another Flow player saw them come back the other way %d min later", mins(sb)) end
    return nil
end

-- Pure: the step's lines about quest's walking giver `who`, from WL.Learn's `k`, at `now`. Only what was seen.
function WL.Say(who, k, now, shared)
    who = who or "The giver"
    local lines = {}
    if type(k) ~= "table" then return lines end
    local sp, one = k.spot, k.one
    local way = one and one.way or (type(shared) == "table" and type(shared.way) == "string" and shared.way ~= "" and shared.way) or nil
    local heading = way and (", heading " .. way) or ""
    if sp and (k.offers or 0) > 0 then
        lines[#lines + 1] = string.format("%s offers it at %.1f, %.1f%s: seen %s, last at %s.", who, sp.x * 100, sp.y * 100, heading,
            times(k.offers), clock(k.lastOffer))
    elseif sp then
        lines[#lines + 1] = string.format("%s walks a road; wait where they offered it before (%.1f, %.1f)%s.", who, sp.x * 100, sp.y * 100, heading)
    end
    if one and one.noWay then
        lines[#lines + 1] = string.format("Heading %s they had nothing on offer (%s): wait for them to come back heading %s.", one.noWay,
            clock(one.noT), one.way)
    end
    local seen
    local last = k.last
    if type(last) == "table" and last.t and now and now >= last.t and now - last.t <= WL.LAST_KEEP then
        local how = last.mv == true and "passing " or (last.mv == false and "standing " or "")
        local where = last.there and "there" or string.format("near %.1f, %.1f", (last.x or 0) * 100, (last.y or 0) * 100)
        seen = string.format("Last seen %s%s at %s%s", how, where, clock(last.t), last.way and (" heading " .. last.way) or "")
    end
    local tw = WL.TimeWords(k, shared)
    -- When to look for them: seen at the offer spot heading away from the way they offer it, and a time back known.
    local expect
    local lp = type(k.passes) == "table" and k.passes[#k.passes] or nil
    if seen and lp and way and lp.way and lp.way ~= way and k.back and last.t <= lp.t2 + 1 then
        local at = lp.t + k.back.secs
        if at > now then expect = at end
    end
    if seen and tw then
        lines[#lines + 1] = seen .. "; " .. tw .. (expect and (": look for them about " .. clock(expect)) or "") .. "."
    elseif seen then
        lines[#lines + 1] = seen .. "."
    elseif tw then
        lines[#lines + 1] = tw:sub(1, 1):upper() .. tw:sub(2) .. "."
    end
    return lines
end

-- What came with Flow for group `gid`: { back, way } or nil.
function WL.SharedOf(gid)
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared().walkers or nil
    return type(sh) == "table" and sh[gid] or nil
end

-- Kept as account facts for sharing (W lines): how long until they came back the other way, and the way they offer it.
function WL.Remember(facts, gid, k)
    if type(facts) ~= "table" or not gid or type(k) ~= "table" then return end
    local back = k.back and k.back.secs or nil
    local way = k.one and k.one.way or nil
    if not (back or way) then return end
    local r = facts[gid]
    if type(r) ~= "table" then r = {} facts[gid] = r end
    if back and (not r.back or back < r.back) then r.back = back end
    if way then r.way = way end
end

-- The lines for a walking giver's pickup step (WhoGives.lua's WG.Decorate).
--   npc, who: the giver; quest; yes: spots where it was offered (WG.OfferSpots); now: time();
--   opts: { store (the log), groups (GiverEnds' groups), toWorld, shared ({ back, way }), facts (W-line records) }.
-- -> lines, what was learned, the group's id
function WL.StepLines(npc, who, quest, yes, now, opts)
    opts = opts or {}
    local store = opts.store or WL.Store() or {}
    local gid = WL.GroupOf(store, npc, opts.groups or (ns.giverEnds and ns.giverEnds.groups))
    local k = WL.Learn(store[gid], quest, npc, yes, opts.toWorld)
    local shared = opts.shared or WL.SharedOf(gid)
    if quest then WL.last[quest] = { who = who, k = k, gid = gid } end
    WL.Remember(opts.facts or (ns.db and ns.db.facts and ns.db.facts.walkers), gid, k)
    return WL.Say(who, k, now, shared), k, gid
end

-------------------------------------------------------------------------------
-- An escort that failed
-------------------------------------------------------------------------------

-- Pure: why an escort failed, from what Flow saw.
--   r: { t (when it failed), ran (seconds since taken), timed (seconds the game allows), died = { name, t, ours }
--   (an NPC with you died), dead (when you died), insight (false: none of them in sight then; nil: not known) },
--   or nil when Flow didn't see it fail; foe: the strongest attacker kept ({ hi, name }, EscortFoes.lua).
function WL.FailWhy(r, foe)
    local attacked = type(foe) == "table" and tonumber(foe.hi) and string.format(" It was attacked by up to level %d%s.", foe.hi,
        (type(foe.name) == "string" and foe.name ~= "") and (" " .. foe.name) or "") or ""
    if type(r) ~= "table" or not r.t then
        return "Flow didn't see it fail (it happened before Flow watched for it), so it can't say why." .. attacked
    end
    local parts = {}
    if type(r.died) == "table" then
        parts[#parts + 1] = string.format("%s died (%s)%s", r.died.name or "someone with you", clock(r.died.t), r.died.ours and "" or " nearby")
    end
    if r.timed and r.ran and r.ran >= r.timed - WL.TIME_SLACK then
        parts[#parts + 1] = string.format("its time ran out (%s allowed)", ns.whoGives and ns.whoGives.Ago(r.timed) or (r.timed .. " s"))
    end
    if r.dead then parts[#parts + 1] = string.format("you had died (%s)", clock(r.dead)) end
    if r.insight == false then parts[#parts + 1] = "none of them was in sight: you may have been too far from them" end
    if #parts == 0 then
        return string.format("It failed at %s, and the game didn't say why: Flow saw nothing that tells (no death it could see, no time limit run out%s).",
            clock(r.t), r.insight == true and ", them in sight" or "") .. attacked
    end
    return string.format("Why it failed (%s): %s.", clock(r.t), table.concat(parts, "; ")) .. attacked
end

-- Pure: where to take it again, from WL.Learn's `k`, or nil.
function WL.AgainLine(who, k)
    if type(k) ~= "table" or not k.spot then return nil end
    local tw = WL.TimeWords(k)
    return string.format("%s offers it again at %.1f, %.1f when they next come by%s%s.", who or "Its giver", k.spot.x * 100, k.spot.y * 100,
        k.one and (" heading " .. k.one.way) or "", tw and (" (" .. tw .. ")") or "")
end

-- A failed quest's step told why it failed and where it's offered again (Goals.lua's failed step; changes `g`).
--   npc, who: its giver; escort: an escort quest; opts (tests): { fails, foe, store, groups, toWorld, own, sharedSpots, now, facts }.
function WL.DecorateFailed(g, quest, npc, who, escort, opts)
    if type(g) ~= "table" or not quest then return end
    opts = opts or {}
    local fails = opts.fails or (ns.db and ns.db.quests and ns.db.quests.escortFail) or {}
    local r = fails[quest]
    if not (escort or r) then return end
    local foe = opts.foe
    if foe == nil and ns.escortFoes and ns.escortFoes.Of then foe = ns.escortFoes.Of(quest) end
    g.details = g.details or {}
    table.insert(g.details, math.min(3, #g.details + 1), WL.FailWhy(r, foe))   -- (after "the game has marked it failed")
    if not npc then return end
    local WG = ns.whoGives
    local yes = WG and WG.OfferSpots and WG.OfferSpots(quest, opts.own, opts.sharedSpots) or {}
    local _, k = WL.StepLines(npc, who, quest, yes, opts.now or time(), opts)
    local again = WL.AgainLine(who, k)
    if again then
        g.details[#g.details + 1] = again
        if k.spot then g.points = { k.spot } end
    end
end

-------------------------------------------------------------------------------
-- Seen in the game
-------------------------------------------------------------------------------

local function npcOf(guid)
    return type(guid) == "string" and tonumber(guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)")) or nil
end

-- Pointed at, targeted or a nameplate of a walking giver (WhoGives.lua's sighting): you at `pos`.
function WL.Seen(npc, unit, pos, now)
    local store = WL.Store()
    if not (store and npc and type(pos) == "table" and pos.map) then return end
    local speed = GetUnitSpeed and unit and ns.api.Safe(GetUnitSpeed(unit)) or nil
    local mv
    if type(speed) == "number" then mv = speed > 0 end
    local name = unit and UnitName and ns.api.Safe(UnitName(unit)) or nil
    local gid = WL.GroupOf(store, npc, ns.giverEnds and ns.giverEnds.groups)
    WL.Add(store, gid, npc, name, { k = "seen", map = pos.map, x = pos.x, y = pos.y, mv = mv }, now)
end

-- A talk with quest giver `npc` (QuestData.lua's check): kept when they walk a road. n: quests on offer.
function WL.Talked(npc, name, n, pos, now, walks)
    WL.lastTalk = { npc = npc, name = name, t = now, walks = walks }
    if not (walks or WL.Knows(npc)) then return end
    local store = WL.Store()
    if not (store and type(pos) == "table" and pos.map) then return end
    local gid = WL.GroupOf(store, npc, ns.giverEnds and ns.giverEnds.groups)
    WL.Add(store, gid, npc, name, { k = "talk", map = pos.map, x = pos.x, y = pos.y, n = n or 0 }, now)
end

-- The quests in your log being escorted: ns.db.quests.escortRun ({ [quest] = { t = when taken, npc } }).
local function runs()
    if not (ns.db and ns.db.quests) then return {} end
    ns.db.quests.escortRun = ns.db.quests.escortRun or {}
    return ns.db.quests.escortRun
end

-- Friendly NPCs dying, watched only while an escort is in your log.
local logFrame
local function watchDeaths()
    local on = next(runs()) ~= nil
    if on and not logFrame and CreateFrame and ns.api.CombatLogAllowed and ns.api.CombatLogAllowed() then
        logFrame = CreateFrame("Frame")
        logFrame:SetScript("OnEvent", function()
            local okE, _, sub, _, _, _, _, _, guid, name, flags = pcall(CombatLogGetCurrentEventInfo)
            if not okE or sub ~= "UNIT_DIED" then return end
            guid, flags = ns.api.Safe(guid), ns.api.Safe(flags)
            local npc = npcOf(guid)
            if not npc or type(flags) ~= "number" or not bit or bit.band(flags, 0x10) == 0 then return end   -- (friendly ones only)
            WL.deaths[#WL.deaths + 1] = { t = time(), npc = npc, name = ns.api.Safe(name) }
            while #WL.deaths > 10 do table.remove(WL.deaths, 1) end
        end)
    end
    if logFrame then
        if on then pcall(logFrame.RegisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED")
        else pcall(logFrame.UnregisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED") end
    end
end

-- Pure: the death named as why an escort failed at `t`: one of the group's people first, else any friendly NPC.
function WL.DeathFor(deaths, members, t)
    local best
    for _, d in ipairs(type(deaths) == "table" and deaths or {}) do
        if d.t <= t + 2 and t - d.t <= WL.DIED_SECS then
            local ours = type(members) == "table" and members[d.npc] ~= nil
            if not best or (ours and not best.ours) or (ours == best.ours and d.t > best.t) then
                best = { name = d.name, t = d.t, ours = ours }
            end
        end
    end
    return best
end

-- Is anyone of the group in sight (targeted, pointed at, a nameplate)? true / false, or nil when friendly
-- nameplates are off and nobody's targeted (Flow can't tell); and one of them in sight lying dead ({ name, npc }).
-- (The combat log, which names every death, is off on clients like Forever: Compat.lua A.CombatLogAllowed.)
local function inSight(members)
    local units = { "target", "mouseover", "focus" }
    for i = 1, 40 do units[#units + 1] = "nameplate" .. i end
    local seen, dead = nil, nil
    for _, u in ipairs(units) do
        local npc = UnitGUID and npcOf(ns.api.Safe(UnitGUID(u)))
        if npc and members[npc] then
            seen = true
            if not dead and UnitIsDead and ns.api.Safe(UnitIsDead(u)) == true then dead = { name = ns.api.Safe(UnitName(u)), npc = npc } end
        end
    end
    if seen then return true, dead end
    local plates = GetCVar and ns.api.Safe(GetCVar("nameplateShowFriends"))
    if plates == "1" then return false end
    return nil
end

local function membersOf(npc)
    local out = {}
    if not npc then return out end
    out[npc] = true
    local store = WL.Store() or {}
    local gid = WL.GroupOf(store, npc, ns.giverEnds and ns.giverEnds.groups)
    for id in pairs(type(store[gid]) == "table" and store[gid].npcs or {}) do out[id] = true end
    for id, g in pairs(ns.giverEnds and ns.giverEnds.groups or {}) do if type(g) == "table" and g.gid == gid then out[id] = true end end
    return out
end

-- The escorts in your log looked at: a failed one gets its record (why), one gone is dropped.
local function checkRuns()
    local run = runs()
    if not next(run) or not (ns.quests and ns.quests.LogEntries) then return end
    local okL, log = pcall(ns.quests.LogEntries)
    if not okL or type(log) ~= "table" then return end
    local inLog = {}
    for _, q in ipairs(log) do if type(q) == "table" and q.id then inLog[q.id] = q end end
    local now = time()
    for id, rec in pairs(run) do
        local q = inLog[id]
        if not q then
            run[id] = nil
        elseif q.failed then
            run[id] = nil
            local members = membersOf(type(rec) == "table" and rec.npc or nil)
            local r = { t = now, ran = type(rec) == "table" and rec.t and (now - rec.t) or nil,
                timed = ns.escorts and ns.escorts.Timed and ns.escorts.Timed(id) or nil,
                died = WL.DeathFor(WL.deaths, members, now), dead = WL.youDied and now - WL.youDied <= WL.DIED_SECS and WL.youDied or nil }
            local okI, sight, lying = pcall(inSight, members)
            if okI then r.insight = sight end
            if okI and type(lying) == "table" and not r.died then r.died = { name = lying.name, t = now, ours = true } end
            local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
            if pos then r.map, r.x, r.y = pos.map, round(pos.x), round(pos.y) end
            ns.db.quests.escortFail = ns.db.quests.escortFail or {}
            ns.db.quests.escortFail[id] = r
            if ns.Log then ns:Log("quests", string.format("escort %d failed: %s", id, WL.FailWhy(r, nil))) end
        end
    end
    watchDeaths()
end
WL.CheckRuns = checkRuns

-- Escorts already in your log at login are watched too (their time taken not known).
local function scanLog()
    local Q = ns.quests
    if not (Q and Q.LogEntries and Q.IsEscortQuest and Q.QuestieGet) then return end
    local okL, log = pcall(Q.LogEntries)
    if not okL or type(log) ~= "table" then return end
    local run = runs()
    for _, q in ipairs(log) do
        if type(q) == "table" and q.id and not q.failed and not run[q.id] then
            local raw = Q:QuestieGet("GetQuest", q.id)
            if raw and Q.IsEscortQuest(raw) then
                local st = type(raw.Starts) == "table" and type(raw.Starts.NPC) == "table" and raw.Starts.NPC[1] or nil
                run[q.id] = { npc = st }
            end
        end
    end
    watchDeaths()
end

local function acceptedId(a, b)
    if tonumber(b) then return tonumber(b) end
    local n = tonumber(a)
    if n and n > 100 then return n end
    if n and GetQuestLogTitle then
        local ok, _, _, _, _, _, _, _, id = pcall(GetQuestLogTitle, n)
        return ok and tonumber(id) or nil
    end
    return nil
end

-- A quest taken: from a walking giver you just talked to, kept as where they offer it; an escort, watched.
local function accepted(a, b)
    local id = acceptedId(a, b)
    if not id then return end
    local now = time()
    local talk = WL.lastTalk
    local from = type(talk) == "table" and talk.t and now - talk.t <= WL.TALK_SECS and talk or nil
    if from and (from.walks or WL.Knows(from.npc)) then
        local store = WL.Store()
        local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
        if store and pos then
            local gid = WL.GroupOf(store, from.npc, ns.giverEnds and ns.giverEnds.groups)
            WL.Add(store, gid, from.npc, from.name, { k = "accept", map = pos.map, x = pos.x, y = pos.y, q = id }, now)
        end
    end
    local Q = ns.quests
    local raw = Q and Q.QuestieGet and Q:QuestieGet("GetQuest", id)
    if raw and Q.IsEscortQuest and Q.IsEscortQuest(raw) then
        local st = type(raw.Starts) == "table" and type(raw.Starts.NPC) == "table" and raw.Starts.NPC[1] or nil
        runs()[id] = { t = now, npc = st or (from and from.npc) }
        if ns.db.quests.escortFail then ns.db.quests.escortFail[id] = nil end
        watchDeaths()
    end
end

ns:On("QUEST_ACCEPTED", function(a, b) pcall(accepted, a, b) end)
ns:On("PLAYER_DEAD", function() WL.youDied = time() end)
local pending = false
ns:On("QUEST_LOG_UPDATE", function()
    if pending or not next(runs()) or not (C_Timer and C_Timer.After) then return end
    pending = true
    C_Timer.After(1, function() pending = false pcall(checkRuns) end)
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then C_Timer.After(6, function() pcall(scanLog) end) end
end)

-------------------------------------------------------------------------------
-- The diagnostics ("escorts and givers")
-------------------------------------------------------------------------------

local function contactWords(list, i, toWorld)
    local e = list[i]
    local what = e.k == "talk" and string.format("talk (%d on offer)", e.n or 0) or (e.k == "accept" and ("took " .. tostring(e.q)) or "seen")
    local mv = WL.Moving(e, toWorld)
    local way = WL.Way(list, i, toWorld)
    return string.format("%s %s %.1f, %.1f%s%s%s", clock(e.t), what, e.x * 100, e.y * 100,
        e.x2 and string.format(" to %.1f, %.1f at %s", e.x2 * 100, e.y2 * 100, clock(e.t2)) or "",
        mv == true and " moving" or (mv == false and " standing" or ""), way and (" heading " .. way) or "")
end

function WL.Lines()
    local out = {}
    for gid, r in pairs(ns.db and ns.db.quests and ns.db.quests.walkLog or {}) do
        if type(r) == "table" and type(r.e) == "table" then
            local who = {}
            for id, name in pairs(r.npcs or {}) do who[#who + 1] = string.format("%s %s", tostring(id), type(name) == "string" and name or "") end
            table.sort(who)
            local cs = {}
            for i = math.max(1, #r.e - 11), #r.e do cs[#cs + 1] = contactWords(r.e, i) end
            out[#out + 1] = string.format("  walking giver group %s (%s): %d contact(s) kept; the latest: %s", tostring(gid), table.concat(who, ", "),
                #r.e, #cs > 0 and table.concat(cs, "; ") or "none")
        end
    end
    for quest, l in pairs(WL.last) do
        local k = type(l) == "table" and l.k or {}
        local function t(x) return x and string.format("%d min (%dx)", mins(x.secs), x.n) or "not seen" end
        out[#out + 1] = string.format("  quest %s's walking giver %s: offered at %s%s; heading %s when offering%s; back the other way %s, round the same way %s, "
            .. "again (way not known) %s; %d pass(es) there; last seen %s", tostring(quest), tostring(l.who),
            k.spot and string.format("%.1f, %.1f", k.spot.x * 100, k.spot.y * 100) or "not known",
            k.spot and string.format(" (%d time(s) you saw)", k.offers or 0) or "", k.one and k.one.way or "not known",
            k.one and k.one.noWay and string.format(", nothing heading %s (%s)", k.one.noWay, clock(k.one.noT)) or "",
            t(k.back), t(k.lap), t(k.again), #(k.passes or {}),
            k.last and string.format("%s at %.1f, %.1f%s", clock(k.last.t), (k.last.x or 0) * 100, (k.last.y or 0) * 100,
                k.last.way and (" heading " .. k.last.way) or "") or "never")
    end
    for id, rec in pairs(ns.db and ns.db.quests and ns.db.quests.escortRun or {}) do
        out[#out + 1] = string.format("  escort %s being watched (giver npc %s, taken %s)", tostring(id), tostring(type(rec) == "table" and rec.npc),
            type(rec) == "table" and rec.t and clock(rec.t) or "before this login")
    end
    for id, r in pairs(ns.db and ns.db.quests and ns.db.quests.escortFail or {}) do
        out[#out + 1] = string.format("  escort %s failed: %s", tostring(id), WL.FailWhy(r, ns.escortFoes and ns.escortFoes.Of and ns.escortFoes.Of(id)))
    end
    if #out == 0 then out[1] = "  walking givers' contacts: none kept yet" end
    return out
end

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
end)
ns:PerCharacter("quests.walkLog")      -- (26.51.26: the clock times are this realm's, this character's)
ns:PerCharacter("quests.escortRun")
ns:PerCharacter("quests.escortFail")
