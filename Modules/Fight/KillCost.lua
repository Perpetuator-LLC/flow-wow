-------------------------------------------------------------------------------
-- Flow - Fight/KillCost.lua
-- What each kind of mob costs you in time, and so how long a drop from it takes (26.52.92).
--
-- "Some mobs are lower level, so we kill them faster, but they have a lower drop rate. And so what we
-- really need to do is like figure out how many drops we're getting per second ... maybe certain types have
-- different skills, like healing, it slows the whole process down."
--
-- A kill's cost is two sums, kept for each kind of mob by its level (ns.db.killCost, this character's):
--   the fight    from its start to its end (and the cast you opened with, which is before it). Whatever the mob
--                does to draw it out is in here already: its heals, stuns and shields, its running away.
--   afterwards   until you're off again or pull the next: looting and skinning it, healing up, eating,
--                drinking, bandaging. Time on your feet with nothing going on counts for a few seconds only.
-- The walk to the next one belongs to the place, not to the mob, so it's a third sum, never in "a kill"; but
-- where mobs are sparse it decides, so a "fastest" must still be the fastest with it (K.Verdict).
--
-- What counts (K.Judge): on your own, out in the world, one kind of mob, all of them seen to die; several of a
-- kind share the time. Not a group, a player, a mob someone else hit first, a death (counted by itself), a
-- fight whose end Flow didn't see. How it knows a mob died, any of: your target lay dead, its experience line,
-- its corpse in your loot window. (The first alone missed two fights in three: the target was gone by then.)
--
-- The time a drop takes = a kill's time / the chance. The chance is the quest data's, moved toward your own
-- looting as that grows (K.Chance). Old sums fade as you level (K.AGE). Nothing here changes the route.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local K = {}
ns.killCost = K

K.AGE = 0.6          -- what a sum still counts for after each level you gain
K.SPAN = 3           -- levels after which it's dropped
K.KEEP = 30          -- kills a sum weighs at most: newer ones keep moving it
K.MAX_MOBS = 150     -- kinds of mob kept (the longest since goes first)
K.CAP = { stop = 6, act = 8, loot = 8, channel = 12, food = 32 }   -- seconds on your feet (or sitting) counted after each
K.LONG = 60          -- longer than this with nothing: you were away
K.LEAD = 8           -- a cast this long before the fight opened it
K.WALK_MAX = 60      -- a longer walk is travel, not the way to the next one
K.LOOT_WALK = 15     -- the walk to its corpse is the mob's, this long after the fight
K.PRIOR = 20         -- corpses the quest data's chance counts for
K.OWN_MIN = 5        -- your corpses before your looting alone gives a chance
K.REST_MIN = 5       -- kills with the time afterwards known before it's added (to every mob's: like with like)
K.WALK_MIN = 3       -- walks before one is said
K.WIN_MIN = 3        -- kills before a mob can be the fastest
K.REAL = 1.2         -- a difference worth saying
K.SPREAD = 0.4       -- how much one kill's time varies (its variance over its mean squared; 0.38 in 25 real fights)
K.GUESS = 0.15       -- the same, for a time guessed from mobs near its level

-------------------------------------------------------------------------------
-- Pure: the store. store[name] = { at = your level, t = when last, d = deaths, w, wn = walking and how often,
--   l = { [mob's level, 0 hidden] = { n = kills, f = fight seconds, rn = kills whose afterwards is known, r = its seconds } } }
-------------------------------------------------------------------------------

-- What a sum from `at` still counts for at your level now.
function K.Fade(at, my)
    local gap = math.abs((my or 0) - (at or my or 0))
    return gap > K.SPAN and 0 or K.AGE ^ gap
end
local function scale(row, k) for key, v in pairs(row) do row[key] = v * k end end
-- One more fight. o: { name, level, my = your level, t, kills, fight, rest (nil: not known), walk (nil), died }
function K.Add(store, o)
    local e = store[o.name]
    if not e then e = { l = {} }; store[o.name] = e end
    local k = K.Fade(e.at, o.my)
    if k < 1 then
        for lv, row in pairs(e.l) do if k == 0 then e.l[lv] = nil else scale(row, k) end end
        e.w, e.wn = e.w and e.w * k, e.wn and e.wn * k
    end
    e.at, e.t = o.my, o.t
    if o.died then e.d = (e.d or 0) + 1 return e end
    if o.walk then
        e.w, e.wn = (e.w or 0) + o.walk, (e.wn or 0) + 1
        if e.wn > K.KEEP then e.w, e.wn = e.w * K.KEEP / e.wn, K.KEEP end
    end
    if (o.kills or 0) > 0 then
        local lv = o.level or 0
        local row = e.l[lv] or { n = 0, f = 0, rn = 0, r = 0 }
        e.l[lv] = row
        row.n, row.f = row.n + o.kills, row.f + o.fight
        if o.rest then row.rn, row.r = row.rn + o.kills, row.r + o.rest end
        if row.n > K.KEEP then scale(row, K.KEEP / row.n) end
    end
    return e
end
-- The kinds not fought for longest go.
function K.Trim(store, max)
    local names = {}
    for name in pairs(store) do names[#names + 1] = name end
    if #names <= (max or K.MAX_MOBS) then return 0 end
    table.sort(names, function(a, b)
        local ta, tb = store[a].t or 0, store[b].t or 0
        if ta ~= tb then return ta < tb end
        return a < b
    end)
    for i = 1, #names - (max or K.MAX_MOBS) do store[names[i]] = nil end
    return #names - (max or K.MAX_MOBS)
end
-- A kind's sums at your level now, all its levels together. -> { n, fight, rn, rest, walk, wn, d, lo, hi } (a kill's
-- averages; nil where there are none), or nil
function K.Of(store, name, my)
    local e = store and store[name]
    if not e then return nil end
    local k, n, f, rn, r, lo, hi = K.Fade(e.at, my), 0, 0, 0, 0, nil, nil
    if k == 0 then return nil end
    for lv, row in pairs(e.l or {}) do
        n, f, rn, r = n + row.n * k, f + row.f * k, rn + row.rn * k, r + row.r * k
        if lv > 0 then lo, hi = math.min(lo or lv, lv), math.max(hi or lv, lv) end
    end
    local wn = (e.wn or 0) * k
    return { n = n, fight = n > 0 and f / n or nil, rn = rn, rest = rn > 0 and r / rn or nil,
        wn = wn, walk = wn > 0 and e.w * k / wn or nil, d = e.d, lo = lo, hi = hi }
end
-- The time afterwards of any kill of yours, or nil with too few known. -> seconds, kills
function K.Overall(store, my)
    local n, r = 0, 0
    for name in pairs(store or {}) do
        local s = K.Of(store, name, my)
        if s and s.rest then n, r = n + s.rn, r + s.rn * s.rest end
    end
    if n < K.REST_MIN then return nil, n end
    return r / n, n
end
-- The walk to any mob of yours, for one whose own isn't known yet (26.53.16). -> seconds, or nil with too few
function K.Walking(store, my)
    local n, w = 0, 0
    for name in pairs(store or {}) do
        local s = K.Of(store, name, my)
        if s and s.walk then n, w = n + s.wn, w + s.wn * s.walk end
    end
    return n >= K.REST_MIN and w / n or nil
end
-- The fights the profiler kept (Speed.lua), so there's something to go by at once: the fight alone.
-- Only into an empty store, and only fights that count there. -> kills taken
function K.Seed(store, fights)
    if next(store) then return 0 end
    local S, n = ns.fightSpeed, 0
    for _, f in ipairs(fights or {}) do
        local name = f.targetName or f.target
        if type(name) == "string" and type(f.level) == "number" and S.Counts(f, f.level) then
            K.Add(store, { name = name, level = f.targetLevel, my = f.level, t = f.t, kills = f.kills or 1, fight = f.duration })
            n = n + 1
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- Pure: the time after a fight
-------------------------------------------------------------------------------

-- A window opens as the fight ends and takes each thing you do. w: { from, at, moving, upTo, rest, walk, idle }
function K.Open(now, moving)
    return { from = now, at = now, moving = moving and true or false, upTo = now + K.CAP.stop, rest = 0, walk = 0, idle = 0 }
end
-- what: "move", "stop", "act" (a cast), "channel" (a bandage), "food" (eating, drinking), "loot", "other" (a herb,
-- a vein, a cast at the next enemy: not this mob's). Standing counts up to K.CAP after the last thing you did.
-- -> true while it goes on, false once you've been away
function K.Step(w, now, what)
    local dt = math.max(0, now - w.at)
    if w.moving then w.walk = w.walk + dt
    else
        local used = math.max(0, math.min(now, w.upTo) - w.at)
        w.rest, w.idle = w.rest + used, w.idle + dt - used
        if now - math.max(w.at, w.upTo) > K.LONG then w.away = true end
    end
    w.at = now
    if w.walk > K.WALK_MAX then w.away = true end   -- (off somewhere)
    if what == "loot" and not w.looted then
        w.looted = true
        if now - w.from <= K.LOOT_WALK then w.rest, w.walk = w.rest + w.walk, 0 end   -- (you walked to its corpse)
    end
    if what == "move" then w.moving = true
    elseif what == "stop" then
        if w.moving then w.moving, w.upTo = false, now + K.CAP.stop end
    elseif what == "other" then w.upTo = now
    elseif what and K.CAP[what] then w.upTo = math.max(w.upTo, now + K.CAP[what]) end
    return not w.away
end

-- What a fight's worth. f: { alone, town, died (you), player, tapped, seen = { [guid] = { name, level, dead } },
-- xp = { [name] = lines } }. -> why it's left out (nil: it counts), its mob's name, level, how many died
function K.Judge(f)
    if not f.alone then return "in a group" end
    if f.player then return "a player" end
    if f.town then return "in a town or an instance" end
    local name, level, seen, dead, kinds = nil, nil, 0, 0, 0
    local names = {}
    local function kind(n) if not names[n] then names[n] = true; kinds = kinds + 1; name = name or n end end
    for _, m in pairs(f.seen or {}) do
        kind(m.name)
        seen = seen + 1
        if m.dead then dead = dead + 1 end
        if m.level and (not level or m.level > level) then level = m.level end
    end
    for n, c in pairs(f.xp or {}) do kind(n); dead = math.max(dead, c) end
    if kinds == 0 then return "no mob seen" end
    if kinds > 1 then return "more than one kind" end
    if f.died then return "you died", name, level, 0 end
    if f.tapped then return "someone else's" end
    if dead == 0 then return "not seen to die" end
    if dead < seen then return "not all seen to die" end
    return nil, name, level, dead
end

-------------------------------------------------------------------------------
-- Pure: a kill, a chance, a drop
-------------------------------------------------------------------------------

-- A fight's length guessed for a mob `gap` levels above you, from the ones near that (S.ByGap's). -> seconds or nil
function K.Guess(gaps, gap)
    local n, sum, weight = 0, 0, 0
    for _, g in ipairs(gaps or {}) do
        local off = math.abs(g.gap - gap)
        if off <= K.SPAN then
            local by = g.n / (1 + off) ^ 2
            n, sum, weight = n + g.n, sum + g.secs * by, weight + by
        end
    end
    return n >= K.WIN_MIN and sum / weight or nil
end
-- One mob's kill. s: K.Of's or nil; guess: K.Guess's; overall: K.Overall's (nil: afterwards is left out of all).
-- -> { secs, n, about (guessed), alone (the fight only), walk } or nil
function K.Kill(s, guess, overall)
    local known = s and s.n > 0
    local fight = known and s.fight or guess
    if not fight then return nil end
    local rest = 0
    if overall then rest = (known and s.rest) and (s.rest * s.rn + overall * 2) / (s.rn + 2) or overall end   -- (one long meal isn't the mob)
    return { secs = fight + rest, n = known and s.n or 0, about = not known or nil, alone = not overall or nil,
        walk = s and (s.wn or 0) >= K.WALK_MIN and s.walk or nil }
end
-- The chance of a drop, 0 to 1: the quest data's counts as K.PRIOR corpses beside your own. rate: percent or nil;
-- tally: { looted, got } or nil. -> chance, how many corpses that's worth; nil when it isn't known
function K.Chance(rate, tally)
    local looted, got = tally and tally.looted or 0, tally and tally.got or 0
    if type(rate) == "number" and rate > 0 then
        local p = math.min(rate, 100) / 100
        return (p * K.PRIOR + got) / (K.PRIOR + looted), K.PRIOR + looted
    end
    if looted >= K.OWN_MIN and got > 0 then return got / looted, looted end
    return nil
end
-- How unsure a mob's time a drop is (the variance of its logarithm).
function K.Unsure(kill, chance, corpses)
    local p = math.min(0.95, math.max(chance, 0.5 / corpses))
    return (kill.about and K.GUESS or K.SPREAD / math.max(kill.n, 0.5)) + (1 - p) / (p * corpses)
end

-- The mobs that drop a thing, quickest first (the ones whose time isn't known after, best chance first).
-- droppers: { { name, min, max, rate } } (Goals.lua); o: tally(name), kill(m), each may be nil.
-- -> { { name, min, max, rate, tally, chance, kill, each, unsure } }
function K.Rank(droppers, o)
    local list, by = {}, {}
    for _, m in ipairs(droppers or {}) do
        local r = m.name and by[m.name]
        if r then   -- (one name, two entries in the data)
            if m.min then r.min, r.max = math.min(r.min or m.min, m.min), math.max(r.max or r.min or m.min, m.max or m.min) end
            if m.rate then r.rates, r.rn = (r.rates or 0) + m.rate, (r.rn or 0) + 1 end
        elseif m.name then
            r = { name = m.name, min = m.min, max = m.max, rates = m.rate, rn = m.rate and 1 or nil }
            by[m.name] = r; list[#list + 1] = r
        end
    end
    for _, r in ipairs(list) do
        r.rate, r.rates = r.rn and r.rates / r.rn or nil, nil
        r.tally = o and o.tally and o.tally(r.name) or nil
        local corpses
        r.chance, corpses = K.Chance(r.rate, r.tally)
        r.kill = o and o.kill and o.kill(r) or nil
        if r.kill and r.chance then r.each, r.unsure = r.kill.secs / r.chance, K.Unsure(r.kill, r.chance, corpses) end
    end
    table.sort(list, function(a, b)
        if (a.each ~= nil) ~= (b.each ~= nil) then return a.each ~= nil end
        if a.each and a.each ~= b.each then return a.each < b.each end
        local ca, cb = a.chance or -1, b.chance or -1
        if ca ~= cb then return ca > cb end
        if (a.min or 99) ~= (b.min or 99) then return (a.min or 99) < (b.min or 99) end
        return a.name < b.name
    end)
    return list
end
-- Which is the fastest? list: K.Rank's. "win": the first, by K.REAL or more and by more than chance would give (about
-- 5 times in 6), with the walks too where both are known; "same": no real difference; "few": too little to tell;
-- nil: nothing to compare. -> verdict, the second
function K.Verdict(list)
    local a, b = list[1], list[2]
    if not (a and b and a.each and b.each) then return nil end
    if a.kill.about and b.kill.about then return nil end   -- (neither fought)
    local gap = math.log(b.each / a.each)
    if a.kill.walk and b.kill.walk then
        gap = math.min(gap, math.log(((b.kill.secs + b.kill.walk) / b.chance) / ((a.kill.secs + a.kill.walk) / a.chance)))
    end
    local off = math.sqrt(a.unsure + b.unsure)
    -- (Every other known one must be told apart as well: a vaguer third could still be the quickest.)
    local clear = gap >= math.log(K.REAL) and gap >= off and not a.kill.about and a.kill.n >= K.WIN_MIN
    for i = 3, #list do
        local c = list[i]
        if c.each and math.log(c.each / a.each) < math.sqrt(a.unsure + c.unsure) then clear = false end
    end
    if clear then return "win", b end
    if gap < math.log(K.REAL) and off <= 0.25 then return "same", b end
    return "few", b
end

-------------------------------------------------------------------------------
-- Pure: words
-------------------------------------------------------------------------------
function K.Secs(s)
    if s < 20 then return string.format("%d s", math.max(1, math.floor(s + 0.5))) end
    if s < 90 then return string.format("%d s", math.floor(s / 5 + 0.5) * 5) end
    if s < 570 then return (string.format("%.1f min", math.floor(s / 30 + 0.5) / 2):gsub("%.0 min", " min")) end
    if s < 5400 then return string.format("%d min", math.floor(s / 60 + 0.5)) end
    return string.format("%.1f h", s / 3600)
end
function K.Many(name)
    if name:find("man$") then return (name:gsub("man$", "men")) end
    if name:find("[^aeiou]y$") then return (name:gsub("y$", "ies")) end
    if name:find("[sxz]$") or name:find("[cs]h$") then return name .. (name:find("s$") and "" or "es") end
    return name .. "s"
end
-- A dropper's time, for the end of its line: ", 14 s a kill, about 35 s each".
function K.Words(r)
    if not r.kill then return "" end
    return string.format(", %s%d s a kill%s%s", r.kill.about and "about " or "", math.max(1, math.floor(r.kill.secs + 0.5)),
        r.kill.about and " (guessed from its level)" or "", r.each and string.format(", about %s each", K.Secs(r.each)) or "")
end
-- What stands under the list: whether they can be told apart, and what's in the times. -> { lines }
function K.Under(list, verdict)
    local out, alone = {}, false
    for _, r in ipairs(list) do if r.kill and r.kill.alone then alone = true end end
    if verdict == "few" then out[1] = "  Which is fastest: too few kills to tell yet"
    elseif verdict == "same" then out[1] = "  No real difference in time between the first two" end
    if alone then out[#out + 1] = "  (the fights alone so far: healing up and looting are counted from now on)" end
    return out
end
-- The step's line, only when one mob is clearly the fastest: "7 to go: about 6 min from Highland Striders, about
-- 10 min from Highland Thrashers". left: how many are still to get.
function K.StepLine(list, left)
    if type(left) ~= "number" or left < 1 then return nil end
    local verdict, b = K.Verdict(list)
    if verdict ~= "win" then return nil end
    local a = list[1]
    local walk = a.kill.walk and b.kill.walk and true or false
    local function time(r) return K.Secs((r.kill.secs + (walk and r.kill.walk or 0)) / r.chance * left) end
    return string.format("%d to go: about %s from %s, about %s from %s%s", left, time(a), K.Many(a.name), time(b), K.Many(b.name),
        walk and "" or (a.kill.alone and " (fighting alone)" or " (without the walking)"))
end

-------------------------------------------------------------------------------
-- Following the game
-------------------------------------------------------------------------------
ns:PerCharacter("killCost")
ns:OnLoad(function(saved)
    saved.killCost = saved.killCost or {}
    pcall(K.Seed, saved.killCost, saved.profiler and saved.profiler.fights)
end)
local function db() ns.db.killCost = ns.db.killCost or {}; return ns.db.killCost end

K.said = { counted = 0, out = {}, by = {}, moves = 0, rested = 0 }   -- this session, for the diagnostics
local function count(t, key) t[key] = (t[key] or 0) + 1 end
local function yes(v) return A.Safe(v) and true or false end
local fight, last, window, aimAt   -- the fight on now, the one its loot may still settle, the time after it, a cast at an enemy

local function hostile(unit)
    return yes(UnitExists(unit)) and yes(UnitCanAttack("player", unit)) and not yes(UnitIsDead(unit))
end
-- One mob in the fight. Totems and critters aren't: a mob's own totem would make it two kinds.
local function see(f, unit, mine)
    local guid = A.Safe(UnitGUID(unit))
    if type(guid) ~= "string" then return end
    local m = f.seen[guid]
    local dead = yes(UnitIsDead(unit))
    if m then
        if dead and not m.dead then m.dead = true; count(K.said.by, "your target lay dead") end
        return
    end
    if dead then return end
    if yes(UnitIsPlayer(unit)) then
        if mine then f.player = true end
        return
    end
    local kind = UnitCreatureType and A.Safe(UnitCreatureType(unit))
    if kind == "Totem" or kind == "Critter" or not ns.dropTip.NpcId(guid) then return end
    local name, level = A.Safe(UnitName(unit)), A.Safe(UnitLevel(unit))
    if type(name) ~= "string" then return end
    f.seen[guid] = { name = name, level = type(level) == "number" and level > 0 and level or nil }
    if UnitIsTapDenied and yes(UnitIsTapDenied(unit)) then f.tapped = true end
end
-- Is this nameplate's mob fighting you or your pet? (hidden: no, your target is looked at anyway)
local function onYou(unit)
    if not (yes(UnitAffectingCombat(unit)) and yes(UnitCanAttack("player", unit)) and UnitThreatSituation) then return false end
    return A.Safe(UnitThreatSituation("player", unit)) ~= nil or (yes(UnitExists("pet")) and A.Safe(UnitThreatSituation("pet", unit)) ~= nil)
end
local function look(f)
    if yes(UnitExists("target")) and yes(UnitCanAttack("player", "target")) then
        local guid = A.Safe(UnitGUID("target"))
        -- (A mob only looked at isn't in the fight: it has to be fighting too, unless the game won't say.)
        if A.Safe(UnitAffectingCombat("target")) ~= false or (type(guid) == "string" and f.seen[guid]) then see(f, "target", true) end
    end
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    for _, plate in ipairs(C_NamePlate.GetNamePlates()) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit and onYou(unit) then see(f, unit, true) end
    end
end

-- The window's end: the fight goes into the store. walk: you pulled the next one (so the walk was to it).
local function settle(why)
    local w, f = window, last
    window, last = nil, nil
    if not f then return nil end
    local out, name, level, kills = K.Judge(f)
    if out and out ~= "you died" then count(K.said.out, out) return nil end
    local o = { name = name, level = level, my = f.my, t = f.t }
    if out then o.died = true; count(K.said.out, out)
    else
        o.kills, o.fight = kills, f.secs
        -- (Without the game's word on when you walk, standing and walking can't be told apart.)
        if w and K.said.moves > 0 and why ~= "logout" and why ~= "group" then o.rest = w.rest; K.said.rested = K.said.rested + 1 end
        K.said.counted = K.said.counted + 1
        if type(f.row) == "table" then f.row.kills = kills end   -- (the profiler's row: S.Counts)
    end
    local store = db()
    K.Add(store, o)
    K.Trim(store, K.MAX_MOBS)
    return w and why == "pull" and not w.away and w.walk or nil
end
local function step(what)
    if not window then return end
    local now = GetTime()
    if not K.Step(window, now, what) then settle("away") end
end
local function left(why) if window then K.Step(window, GetTime()); settle(why) end end

ns:Register("fightProbe", "killCost", {
    start = function(f)
        local now, walk = GetTime(), nil
        if window then K.Step(window, now); walk = settle("pull") end
        fight = { seen = {}, xp = {}, my = f.level, t = f.t, alone = not (IsInGroup and yes(IsInGroup())),
            town = yes(IsResting and IsResting()) or yes(IsInInstance and IsInInstance()),
            lead = aimAt and now - aimAt <= K.LEAD and now - aimAt or 0, walk = walk }
        aimAt = nil
        look(fight)
    end,
    tick = function(_, dt)
        if not fight then return end
        fight.dt = (fight.dt or 0) + (dt or 0)
        if fight.dt < 0.5 then return end   -- (twice a second is enough)
        fight.dt = 0
        look(fight)
    end,
    finish = function(f)
        local k = fight
        fight = nil
        if not k then return end
        look(k)
        if IsInGroup and yes(IsInGroup()) then k.alone = false end
        k.secs, k.row = f.duration + k.lead, f
        k.died = yes(UnitIsDeadOrGhost("player"))
        -- The walk to it is its own, however the fight went: a kind of its own is all it takes.
        local name, kinds = nil, 0
        for _, m in pairs(k.seen) do if m.name ~= name then name, kinds = m.name, kinds + 1 end end
        if k.walk and k.walk <= K.WALK_MAX and kinds == 1 and k.alone and not k.town then
            K.Add(db(), { name = name, my = k.my, t = k.t, walk = k.walk })
        end
        last = k
        if k.died or not k.alone then settle("over") return end
        local BI = ns.buffItems
        local speed = BI and BI.Speed and BI.Speed()
        window = K.Open(GetTime(), (speed or 0) > 0)
    end,
})

-- Its experience line, in the fight or a moment after.
ns:On("CHAT_MSG_COMBAT_XP_GAIN", function(msg)
    local f = fight or last
    local name = f and ns.repKill and ns.repKill.KillName and ns.repKill.KillName(A.Safe(msg))
    if name then f.xp[name] = (f.xp[name] or 0) + 1; count(K.said.by, "its experience line") end
end)
-- (DropLog.lua, as a loot window opens. corpses: { [guid] = items })
function K.Looted(corpses)
    local mob = false
    for guid in pairs(corpses or {}) do
        if ns.dropTip.NpcId(guid) then mob = true end
        local m = (last and last.seen[guid]) or (fight and fight.seen[guid])
        if m and not m.dead then m.dead = true; count(K.said.by, "its corpse, looted") end
    end
    step(mob and "loot" or "other")
end

ns:On("PLAYER_STARTED_MOVING", function() K.said.moves = K.said.moves + 1; aimAt = nil; step("move") end)
ns:On("PLAYER_STOPPED_MOVING", function() step("stop") end)
local MEAL = { Food = true, Drink = true, ["Food & Drink"] = true, Refreshment = true }
-- (Skinning isn't here: that's the mob's own.)
local NOT_ITS = { Herbalism = true, ["Herb Gathering"] = true, Mining = true, Fishing = true, Opening = true }
-- Pure: what a cast is to the time after a fight. heal: it heals you; enemy: a live one is your target;
-- started: it's beginning (it has a cast time, or it's a channel).
function K.CastKind(name, heal, enemy, started)
    if MEAL[name or ""] then return "food" end
    if NOT_ITS[name or ""] then return "other" end
    return started and enemy and not heal and "aim" or "act"
end
local function cast(id, started, channel)
    if fight then return end
    local okN, name = pcall(A.SpellInfo, id)
    name = okN and A.Safe(name) or nil
    local AF = ns.afterFight
    local heal = AF and AF.IsHeal and AF.IsHeal(name, ns.rotation and ns.rotation.Definition and ns.rotation:Definition()) or false
    local what = K.CastKind(name, heal, started and hostile("target"), started)
    if what == "aim" then
        local now = GetTime()
        if not aimAt or now - aimAt > K.LEAD then aimAt = now end
        what = "other"
    else
        aimAt = nil
        if channel and what == "act" then what = "channel" end
    end
    step(what)
end
ns:On("UNIT_SPELLCAST_START", function(unit, _, id) if unit == "player" then cast(id, true) end end)
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, id) if unit == "player" then cast(id, true, true) end end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
    if unit == "player" and window and not (aimAt and GetTime() - aimAt <= K.LEAD) then cast(id, false) end
end)

-- Off to something else: what was counted so far stands, the walk doesn't.
for _, ev in ipairs({ "MERCHANT_SHOW", "GOSSIP_SHOW", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "TAXIMAP_OPENED", "PLAYER_DEAD" }) do
    ns:On(ev, function() left("left") end)
end
ns:On("PLAYER_UPDATE_RESTING", function() if window and yes(IsResting and IsResting()) then left("left") end end)
ns:On("PLAYER_MOUNT_DISPLAY_CHANGED", function() if window and yes(IsMounted and IsMounted()) then left("left") end end)
ns:On("GROUP_ROSTER_UPDATE", function() if window and IsInGroup and yes(IsInGroup()) then left("group") end end)
ns:On("PLAYER_LEAVING_WORLD", function() left("logout") end)
ns:On("PLAYER_LOGOUT", function() left("logout") end)

-------------------------------------------------------------------------------
-- What it says now
-------------------------------------------------------------------------------

-- A function that gives each dropper its kill's time, for one list. Read once: your level, the whole of the store.
function K.Killer()
    local store, my = db(), A.Safe(UnitLevel("player"))
    if type(my) ~= "number" then return nil end
    local overall, gaps = K.Overall(store, my), nil
    return function(m)
        local s = K.Of(store, m.name, my)
        local guess
        if not (s and s.n > 0) and m.min and m.min > 0 then
            gaps = gaps or ns.fightSpeed.ByGap(ns.db.profiler and ns.db.profiler.fights, my)
            guess = K.Guess(gaps, math.floor((m.min + (m.max or m.min)) / 2 + 0.5) - my)
        end
        return K.Kill(s, guess, overall)
    end
end
-- (Tests stand in for these two.)
function K.Busy() return InCombatLockdown() and true or false end
-- The mobs a step's things drop from, ranked, or nil. A quest's step has its item and droppers (Goals.lua); a
-- profession's has item numbers, any of which will do, and names: your own looting is the only chance known there.
function K.ListFor(goal)
    if not goal then return nil end
    local droppers = goal.droppers
    if goal.farm then
        droppers = {}
        for _, name in ipairs(goal.npcs or {}) do droppers[#droppers + 1] = { name = name } end
    end
    local ids = goal.farm or (goal.item and { goal.item }) or {}
    if #ids == 0 or type(droppers) ~= "table" or #droppers == 0 then return nil end
    return K.Rank(droppers, { kill = K.Killer(), tally = function(name)
        local sum
        for _, id in ipairs(ids) do
            local t = ns.dropTip.Tally(id, { name })
            if t then sum = { looted = math.max(sum and sum.looted or 0, t.looted), got = (sum and sum.got or 0) + t.got } end
        end
        return sum
    end })
end
-- How many are still to get.
function K.Left(goal) return goal.left or (goal.farm and goal.need and goal.need - (goal.have or 0)) or nil end
ns:Register("stepNote", "killCost", { order = 16, lines = function(goal)
    local left = goal and K.Left(goal)
    if not left or K.Busy() then return nil end
    local list = K.ListFor(goal)
    local line = list and K.StepLine(list, left)
    return line and { line } or nil
end })

-- /flow speed and the diagnostics.
K.SHOW = 14
function K.Lines()
    local store, my = db(), A.Safe(UnitLevel("player")) or 0
    local out, names, seen = {}, {}, {}
    for name in pairs(store) do
        seen[name] = K.Of(store, name, my)
        if seen[name] then names[#names + 1] = name end
    end
    table.sort(names, function(a, b)
        if seen[a].n ~= seen[b].n then return seen[a].n > seen[b].n end
        return a < b
    end)
    local overall, rested = K.Overall(store, my)
    out[1] = string.format("What a kill costs you, by mob (older levels count for less): %d kind(s); afterwards (looting, healing up): %s", #names,
        overall and string.format("%d s a kill on average", math.floor(overall + 0.5))
            or string.format("too few known (%d of %d), so left out of the times below", math.floor(rested + 0.5), K.REST_MIN))
    for i = 1, math.min(K.SHOW, #names) do
        local s, e = seen[names[i]], ns.db.dropLog and ns.db.dropLog[names[i]]
        local lv = s.lo and (s.hi > s.lo and string.format(" (%d-%d)", s.lo, s.hi) or string.format(" (%d)", s.lo)) or ""
        local parts = {}
        if s.n > 0 then
            parts[1] = string.format("%d s fighting (%.1f kills)", math.floor(s.fight + 0.5), s.n)
            parts[2] = s.rest and string.format("%d s afterwards (%.1f)", math.floor(s.rest + 0.5), s.rn) or "afterwards not known yet"
        end
        if s.walk then parts[#parts + 1] = string.format("%d s walking to it (%.1f)", math.floor(s.walk + 0.5), s.wn) end
        if s.d then parts[#parts + 1] = string.format("killed you %d time(s)", s.d) end
        if e then parts[#parts + 1] = string.format("looted %d", e.n or 0) end
        out[#out + 1] = "  " .. names[i] .. lv .. ": " .. table.concat(parts, ", ")
    end
    if #names > K.SHOW then out[#out + 1] = string.format("  and %d more", #names - K.SHOW) end
    -- What you need now.
    local n = 0
    for _, g in ipairs(ns.nav and ns.nav.Goals and ns.nav:Goals() or {}) do
        local list = n < 8 and K.ListFor(g) or nil
        if list then
            n = n + 1
            local left = K.Left(g)
            out[#out + 1] = string.format("  for %s%s:", g.loot or A.ItemInfo(g.item) or g.target or ("item " .. g.item), left and string.format(" (%d to go)", left) or "")
            for _, l in ipairs(ns.dropTip.ListLines(list)) do out[#out + 1] = "  " .. l end
            local line = K.StepLine(list, left)
            if line then out[#out + 1] = "    on the step: " .. line end
        end
    end
    if n == 0 then out[#out + 1] = "  nothing on your route drops from mobs now" end
    local function tally(t)
        local p = {}
        for key, c in pairs(t) do p[#p + 1] = key .. " x" .. c end
        table.sort(p)
        return #p > 0 and table.concat(p, ", ") or "none"
    end
    out[#out + 1] = string.format("  this session: %d fight(s) counted, %d with the time afterwards; left out: %s; deaths told by: %s; the game said you started walking %d time(s)",
        K.said.counted, K.said.rested, tally(K.said.out), tally(K.said.by), K.said.moves)
    return out
end
