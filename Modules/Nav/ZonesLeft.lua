local _, ns = ...

-- What's left in the zones you ticked (26.52.81).
--
-- "They're all saying none at your level now ... It does say 20 left in Mulgore, 5 left in Stonetalon Mountains.
-- Ashenvale says none of my level, but I have 12 quests left there ... I just don't really want a bunch of junk on
-- here that we're not going to do." The number was every quest of the zone's that wasn't done, by race and class
-- alone. Asked one by one, of Mulgore's 20 seventeen were nothing to do there at level 37: seven for professions
-- the player hadn't, an event's, nine from level 48 on that are only filed under a level 1-10 zone. Of Ashenvale's
-- 12, three were real, all far below.
--
-- So each quest of a ticked zone is asked what it is to you now, a few a frame, after WhereNext's own count and as
-- often. The Zones list, its tooltips and the diagnostics say it in those words:
--   low    far below you: off your route unless you tick low-level quests
--   high   above your level: it comes by itself
--   after  another quest comes first (which one, and where it is)
--   take   you can take it now          found  no one gives it, but something you find starts it
--   need   it wants a profession, skill or reputation you haven't   } said in the tooltip,
--   hidden you skipped it              dungeon  for a dungeon you haven't ticked } not counted
--   never  not for you, now or later: L.WHY says why. Never counted, only in the diagnostics
local L = {}
ns.zonesLeft = L

L.CHUNK = 40      -- quests asked a frame
L.FILED = 5       -- a quest this far above the zone's own top level, and above you, is only filed there
L.OPENERS = 4     -- quests to do first that a tooltip names
L.NAMES = 3       -- quests of a kind the diagnostics name
L.by = {}         -- { [zone] = L.Sum's }
L.LEFT = { "after", "high", "take", "found", "low" }                     -- what "left" counts
L.WHY = { filed = "for a much higher level", nogiver = "no one gives it", parent = "a part of a quest you've done", rival = "its other side is yours",
    after = "it follows a quest you can't take", gone = "not in this game", offered = "an event's, or not offered now", race = "another race's or faction's",
    class = "another class's", exclusive = "you took another in its place", crumb = "it only leads to a quest you're on or past", outgrown = "you're past its top level",
    eligible = "another faction's, or ruled out by what you know" }

-- Pure: is a quest only filed under this zone? top: the zone's highest level (nil: not known).
function L.Filed(level, top, myLevel)
    return top ~= nil and (level or 0) > top + L.FILED and (level or 0) > (myLevel or 0) + L.FILED
end

-- Pure: one quest's kind, and for "after" its opener ({ id, name, level, zone, inLog }), for "never" the reason (a key
-- of L.WHY), for "need" what it wants. q: { id, level, raw, giver (someone gives it), item (an item starts it) };
-- top: the zone's highest level; o: WhereNext's lookups (W.AskNow), and level, floor, done(id), inLog(id),
-- why(raw, slack) -> code, what (Q:WhyNot's), opener(q, code, what) -> the quest to do first, or nil.
function L.Kind(q, top, o)
    if o.taken(q.id) then return nil end
    if L.Filed(q.level, top, o.level) then return "never", "filed" end
    if not (q.giver or q.item) then return "never", "nogiver" end
    local raw = type(q.raw) == "table" and q.raw or {}
    local parent = tonumber(raw.parentQuest) or 0
    if parent > 0 then
        if o.done(parent) then return "never", "parent" end
        if o.inLog(parent) then return nil end   -- (a part of one you're on: its own steps say what to do)
    end
    local code, what = o.why(q.raw, 0)
    if code == "high" then   -- (asked first of everything: is it for you at all?)
        local later, lw = o.why(q.raw, 100)
        if later and ns.whereNext.NEVER[later] or (later == "eligible" and not L.Needs(lw)) then return "never", later end
        return "high"
    end
    if code and ns.whereNext.NEVER[code] then return "never", code end
    if code == "eligible" then
        if L.Needs(what) then return "need", what end
        return "never", code
    end
    if o.hidden(q.id) then return "hidden" end
    if o.rival(q.id) then return "never", "rival" end
    if code then
        local first = o.opener(q, code, what)
        if first and first.never then return "never", "after" end
        return "after", first
    end
    if o.unpicked and o.unpicked(q.id) then return "dungeon" end
    local fits = o.fits and o.fits(q.id)
    if (q.level or 0) > o.ceiling and fits ~= true then return "high" end
    if (q.level or 0) < o.floor and fits ~= true then return "low" end
    local lead = o.leadIn and o.leadIn(q.id)
    if lead then return "after", o.opener(q, "lead", lead.by) end
    return q.giver and "take" or "found"
end
-- Pure: does the game's reason name something you could still get ("needs Alchemy 1")?
function L.Needs(what) return type(what) == "string" and what:find("^needs ") ~= nil end

-- Pure: a zone's sum. list: { { id, name, level, xp, kind, arg } }; floor: levels under it are far below you.
-- -> { total, [kind] = n, xp = { [kind] = sum }, lo/hi = { [kind] = level }, allLow (every one left is far below you),
--      openers = { { name, level, zone, inLog, n } } most first, why = { [reason] = n }, needs = { what... }, names }
function L.Sum(list, floor)
    local s = { total = 0, xp = {}, lo = {}, hi = {}, why = {}, names = {}, openers = {}, needs = {} }
    local left, byName, seen, lows = {}, {}, {}, 0
    for _, k in ipairs(L.LEFT) do left[k] = true; s[k] = 0 end
    for _, q in ipairs(list or {}) do
        local k = q.kind
        if k then
            s[k] = (s[k] or 0) + 1
            s.names[k] = s.names[k] or {}
            table.insert(s.names[k], tostring(q.name or q.id))
            if left[k] then
                s.total = s.total + 1
                if (q.level or 0) < floor then lows = lows + 1 end
                s.xp[k] = (s.xp[k] or 0) + (q.xp or 0)
                s.lo[k] = math.min(s.lo[k] or q.level, q.level)
                s.hi[k] = math.max(s.hi[k] or q.level, q.level)
            end
            if k == "never" then s.why[q.arg or "?"] = (s.why[q.arg or "?"] or 0) + 1 end
            if k == "need" and q.arg and not seen[q.arg] then seen[q.arg] = true; s.needs[#s.needs + 1] = q.arg end
            if k == "after" and type(q.arg) == "table" and q.arg.name then
                local e = byName[q.arg.name]
                if not e then
                    e = { name = q.arg.name, level = q.arg.level, zone = q.arg.zone, inLog = q.arg.inLog, n = 0 }
                    byName[e.name] = e
                    s.openers[#s.openers + 1] = e
                end
                e.n = e.n + 1
            end
        end
    end
    s.allLow = s.total > 0 and lows == s.total
    table.sort(s.openers, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    table.sort(s.needs)
    return s
end

-- Pure: a zone done for now, in a row's words: "done: 3 left, all far below you"; "done for now: 6 wait for another
-- quest, 2 above your level"; "done: nothing left for you here".
function L.Words(s)
    if s.total == 0 then return "done: nothing left for you here" end
    if s.allLow and s.after == 0 then return string.format("done: %d left, %sfar below you", s.total, s.total == 1 and "" or "all ") end
    local parts = {}
    local function say(n, one, many) if n > 0 then parts[#parts + 1] = n .. " " .. (n == 1 and one or many) end end
    say(s.after, "waits for another quest", "wait for another quest")
    say(s.high, "above your level", "above your level")
    say(s.take, "to pick up", "to pick up")
    say(s.found, "you find, not take from someone", "you find, not take from someone")
    if s.allLow then return "done: " .. parts[1] .. ", far below you" .. (s.low > 0 and string.format(", as %s %d more", s.low == 1 and "is" or "are", s.low) or "") end
    say(s.low, "far below you", "far below you")
    return "done for now: " .. table.concat(parts, ", ")
end

local function levels(s, k)
    local lo, hi = s.lo[k], s.hi[k]
    if not lo then return "" end
    return lo == hi and (" (level " .. lo .. ")") or string.format(" (levels %d-%d)", lo, hi)
end
-- Pure: is the XP worth it? each: what one pays you now; full: a quest at your level.
function L.Worth(each, full)
    if not (each and full and full > 0) then return "" end
    if each >= full * 0.6 then return "worth doing" end
    if each >= full * 0.3 then return "some XP, less than quests at your level" end
    return "little XP"
end
-- Pure: a zone's tooltip lines about what's left. full: what a quest at your level pays, about.
function L.TipLines(s, full)
    local out = {}
    local short = ns.whereNext.Short
    local function xp(k)
        local n, sum = s[k], s.xp[k] or 0
        if n == 0 or sum <= 0 then return "" end
        return string.format(": about %s XP in all, %s", short(sum), L.Worth(sum / n, full))
    end
    if s.after > 0 then
        out[#out + 1] = string.format("Waiting for another quest: %d%s%s", s.after, levels(s, "after"), xp("after"))
        for i, e in ipairs(s.openers) do
            if i > L.OPENERS then out[#out + 1] = string.format("- and %d more to do first", #s.openers - L.OPENERS) break end
            local where = e.inLog and "in your log" or table.concat({ e.zone or "", e.level and ("level " .. e.level) or "" }, (e.zone and e.level) and ", " or "")
            out[#out + 1] = string.format("- %d after \"%s\"%s", e.n, e.name, where ~= "" and (" (" .. where .. ")") or "")
        end
    end
    if s.high > 0 then out[#out + 1] = string.format("Above your level: %d%s. They come onto your route as you level.", s.high, levels(s, "high")) end
    if s.take > 0 then out[#out + 1] = string.format("To pick up now: %d%s", s.take, levels(s, "take")) end
    if s.found > 0 then out[#out + 1] = string.format("Started by something you find: %d%s", s.found, levels(s, "found")) end
    if s.low > 0 then
        out[#out + 1] = string.format("Far below you: %d%s%s. Off your route unless you tick low-level quests under Route.", s.low, levels(s, "low"), xp("low"))
    end
    local other = {}
    if (s.need or 0) > 0 then other[#other + 1] = string.format("%d you lack something for (%s)", s.need, table.concat(s.needs, ", ", 1, math.min(3, #s.needs)) .. (#s.needs > 3 and "..." or "")) end
    if (s.hidden or 0) > 0 then other[#other + 1] = s.hidden .. " you skipped" end
    if (s.dungeon or 0) > 0 then other[#other + 1] = s.dungeon .. " for a dungeon you haven't ticked" end
    if #other > 0 then out[#out + 1] = "Not counted: " .. table.concat(other, "; ") end
    return out
end
-- Pure: the split for the diagnostics: "left 3 of 12: low 3 (A, B, C); never 9: nogiver 1, parent 3 ..."
L.ALL = { "take", "after", "high", "found", "low", "need", "hidden", "dungeon" }
function L.SplitText(s)
    local parts, all = {}, s.total
    for _, k in ipairs(L.ALL) do
        local n = s[k] or 0
        if n > 0 then
            local names = s.names[k] or {}
            parts[#parts + 1] = string.format("%s %d (%s%s)", k, n, table.concat(names, ", ", 1, math.min(L.NAMES, #names)), #names > L.NAMES and ", ..." or "")
        end
    end
    for _, k in ipairs({ "need", "hidden", "dungeon", "never" }) do all = all + (s[k] or 0) end
    local why = {}
    for r, n in pairs(s.why) do why[#why + 1] = string.format("%d %s", n, L.WHY[r] or r) end
    table.sort(why)
    if #why > 0 then parts[#parts + 1] = string.format("not for you %d: %s", s.never, table.concat(why, "; ")) end
    return string.format("%d left of %d not done: %s", s.total, all, #parts > 0 and table.concat(parts, "; ") or "nothing")
end

-------------------------------------------------------------------------------
-- Asking the quest data.
-------------------------------------------------------------------------------

-- The quest to do first for one that waits, walked back to the part you can do now. memo: by quest.
local function openerOf(src, o, memo)
    local Q = ns.quests
    local function get(id) local ok, q = pcall(src.get, id) return ok and q or nil end
    return function(q, code, arg)
        local from = code == "needs" and q.id or arg
        if not from then return nil end
        if memo[from] ~= nil then return memo[from] or nil end
        local how, cur = Q.ChainStep(from, get, o.done, o.inLog, function(x) return Q.ForMe == nil or Q.ForMe(x.raw) end)
        if not cur or cur.id == q.id then how, cur = "", get(arg) end
        local e = false
        if cur then
            local never = o.why(cur.raw, 100)
            e = { id = cur.id, name = cur.name, level = cur.level, inLog = how == "inlog" or nil,
                  zone = cur.zoneId and Q:ZoneName(cur.zoneId) or nil, never = how ~= "inlog" and never and ns.whereNext.NEVER[never] or nil }
        end
        memo[from] = e
        return e or nil
    end
end

local function lookups(src)
    local W, Q = ns.whereNext, ns.quests
    local o = W.AskNow()
    o.level = UnitLevel("player") or 0
    o.floor = o.level - ns.nav.LOW_QUEST_BELOW
    o.done = function(id) return Q:IsCompleted(id) and true or false end
    o.inLog = function(id) return Q:InLog(id) and true or false end
    o.why = function(raw, slack) return Q:WhyNot(raw, slack) end
    o.opener = openerOf(src, o, {})
    return o
end

-- The ticked zones and what the quest data has for them: { { zone, top, ids } }.
local function jobs()
    local every, out = ns.whereNext.everyByUi or {}, {}
    local ZLv = ns.mapZoneLevels
    for zone in pairs(ns.nav.ZonesSel() or {}) do
        local e = every[zone]
        if e and e.ids then
            local _, hi = nil, nil
            if ZLv and ZLv.Levels then _, hi = ZLv.Levels(zone) end
            out[#out + 1] = { zone = zone, top = hi, ids = e.ids, list = {} }
        end
    end
    return out
end
-- A ticked zone not asked about yet?
function L.Missing()
    local every = ns.whereNext.everyByUi or {}
    for zone in pairs(ns.nav.ZonesSel() or {}) do
        if every[zone] and every[zone].ids and not L.by[zone] then return true end
    end
    return false
end

function L.Recount()
    if L.running then L.again = true return end
    local src = ns.quests and ns.quests.Source and ns.quests:Source()
    if not (src and src.get) then return end
    local list = jobs()
    if #list == 0 then L.by = {} return end
    L.running, L.again = true, false
    local X, o, ji, qi = ns.xpValue, nil, 1, 0
    local function step()
        if InCombatLockdown and InCombatLockdown() then ns.perf.Later(2, step) return end
        local ok, err = pcall(function()
            o = o or lookups(src)
            for _ = 1, L.CHUNK do
                qi = qi + 1
                while list[ji] and qi > #list[ji].ids do ji, qi = ji + 1, 1 end
                local job = list[ji]
                if not job then return end
                local id = job.ids[qi]
                local q = src.get(id)
                if q then
                    local e = { id = id, name = q.name, level = q.level or 0, raw = q.raw,
                        giver = q.starter ~= nil or q.objectStarter ~= nil, item = q.dropItem ~= nil }
                    e.kind, e.arg = L.Kind(e, job.top, o)
                    e.xp = e.kind and X.Worth(id, e.level, o.level) or 0
                    e.raw = nil
                    job.list[#job.list + 1] = e
                end
            end
        end)
        if ok and list[ji] then ns.perf.Later(0, step) return end
        L.running = false
        if not ok then ns:Log("route", "zones, what's left: " .. tostring(err)) return end
        local by = {}
        for _, job in ipairs(list) do by[job.zone] = L.Sum(job.list, o.floor) end
        L.by = by
        if L.again then L.Recount() end
    end
    ns.perf.Later(0, step)
end
