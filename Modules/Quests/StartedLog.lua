-------------------------------------------------------------------------------
-- Flow - Quests/StartedLog.lua
-- What happened in a quest that starts the moment you accept it: kept, so a failure can be explained (26.53.232).
--
-- "They ended up killing the guy. So I need to redo it, but I don't understand. There's only one cannon I could click. I
-- clicked it, and then nothing happened." Nothing Flow had kept could say whether the cannon fired, when the attackers
-- came or how many there were. So while such a quest runs, Flow looks round once a second and keeps, for the last
-- SL.KEEP tries of each quest:
--   * the attackers in waves: when each wave came, how many, their levels, and when they died, whoever killed them (several at
--     once is the thing's work: one cannon shot felled three, and the game names nobody as its source);
--   * the one you protect (DefendQuest.lua says who): when they died;
--   * each use of the quest's thing: when, how far off you stood, the cast the game reported for it, if any. Some things
--     report none: then the click on it, and what followed (your form ended, the game's red words);
--   * how it ended.
-- This game tells add-ons nothing of its combat log: all of it is read from nameplates, your target, what you point at, and
-- whom those attack; deaths from the game's own word of them, and from nameplates. So it's what Flow saw, and the words say so.
--
-- The waves and how soon the thing could be used again are facts of the quest, not of you: ns.db.facts.started, used for
-- the next try and shared as U lines (Facts.lua): numbers, and the names of a creature and a thing.
--
-- ns.db.nav.startedLog = { [quest] = { run, the one before } }, for this character.
-------------------------------------------------------------------------------

local _, ns = ...
local SL = {}
ns.startedLog = SL

SL.LOOK = 1        -- seconds between two looks, while such a quest runs
SL.KEEP = 2        -- tries kept of a quest
SL.QUESTS = 12     -- quests kept
SL.GAP = 15        -- seconds without a new attacker before the next one begins a wave
SL.FRESH = 4       -- seconds what was seen last still holds
SL.AFTER = 2       -- seconds after a click that what follows belongs to it
SL.HIT = 5         -- seconds after a use that a death is counted with it
SL.ONCE = 1        -- seconds between deaths that still fell together
SL.REACH = 15      -- yards: a click from further off did nothing
SL.USES = 10       -- uses kept of a try
SL.WAVES = 10      -- waves kept of a try
SL.WHO = 30        -- seconds since it began that whom you protect is looked for

local Safe = ns.api.Safe
local function yes(v) v = Safe(v) return v and true or false end

ns:PerCharacter("nav.startedLog")
local function store()
    local nav = ns.db and ns.db.nav
    if not nav then return {} end
    nav.startedLog = nav.startedLog or {}
    return nav.startedLog
end
SL.Store = store
SL.live = nil   -- the one that runs: { quest, run, t0, t, foes = { [guid] = { t, name, level, dead } }, names (theirs, for sure), things, on, free, onAt, hp, hpAt }
ns:Register("testAside", "a started quest's record", { of = function() return ns.db and ns.db.nav end, none = { "startedLog" } })
ns:Register("testAside", "a started quest that runs", { of = function() return SL end, none = { "live" } })

-------------------------------------------------------------------------------
-- A try, from its start to its end (pure but for the table it's in)
-------------------------------------------------------------------------------
-- o = { title, who (the one you protect), things = { the names of what's used }, at = time(), now = GetTime() }
function SL.Begin(id, o)
    local s = store()
    local run = { at = o.at or time(), title = o.title, who = o.who, thing = o.things and o.things[1] or nil, uses = {}, waves = {}, seen = 0, dead = 0 }
    s[id] = s[id] or {}
    table.insert(s[id], 1, run)
    while #s[id] > SL.KEEP do table.remove(s[id]) end
    local n, oldest, when = 0, nil, nil
    for quest, runs in pairs(s) do
        n = n + 1
        if quest ~= id and runs[1] and (not when or runs[1].at < when) then oldest, when = quest, runs[1].at end
    end
    if n > SL.QUESTS and oldest then s[oldest] = nil end
    SL.live = { quest = id, run = run, t0 = o.now or GetTime(), t = 0, foes = {}, names = {}, things = o.things or {}, on = 0, free = 0 }
    return SL.live
end

-- The waves, from the attackers seen: those whose like has come for somebody on your side. One that's only on you, or on
-- another player, may be any mob; it counts, from when it was first seen, once one of its name does.
function SL.Waves(live)
    local run, list = live.run, {}
    for _, o in pairs(live.foes) do if live.names[o.name or ""] then list[#list + 1] = o end end
    table.sort(list, function(a, b) return a.t < b.t end)
    local waves = {}
    for i, w in ipairs(live.before or {}) do waves[i] = w end   -- (from before a /reload)
    local old, last = #waves, nil
    for _, o in ipairs(list) do
        local w = waves[#waves]
        if not w or #waves == old or o.t - last > SL.GAP and #waves < SL.WAVES then
            w = { t = math.floor(o.t), n = 0, name = o.name }
            waves[#waves + 1] = w
        end
        w.n, last = w.n + 1, o.t
        if o.level and o.level > 0 then w.lo, w.hi = math.min(w.lo or o.level, o.level), math.max(w.hi or o.level, o.level) end
    end
    run.waves, run.seen, run.dead = waves, 0, live.deadBefore or 0
    for _, w in ipairs(waves) do run.seen = run.seen + w.n end
    local times, fell = {}, {}
    for _, o in ipairs(list) do if o.dead then run.dead = run.dead + 1; times[#times + 1] = o.dead end end
    table.sort(times)
    for i, f in ipairs(live.fellBefore or {}) do fell[i] = f end
    local at
    for _, d in ipairs(times) do
        if at and d - at <= SL.ONCE then fell[#fell].n = fell[#fell].n + 1
        else fell[#fell + 1] = { t = math.floor(d * 10 + 0.5) / 10, n = 1 } end
        at = d
    end
    run.fell = fell
end
-- One of them died. Right after a use of the thing, that's counted with the use too.
function SL.Died(live, guid, t)
    local o = live.foes[guid]
    if not o or o.dead then return false end
    o.dead = t
    local u = live.run.uses[#live.run.uses]
    if u and t - u.t <= SL.HIT then u.dead = (u.dead or 0) + 1 end
    SL.Waves(live)
    return true
end
-- One look. seen = { foes = { [guid] = { name, level, dead, on (attacks the one you protect), near (someone else of theirs),
-- ally (another player), you } }, dead (the one you protect is), hp (their health, 0 to 1, where the game says it), me (you're dead) }
function SL.Step(live, seen, t)
    local run, on, free, new = live.run, 0, 0, false
    for guid, f in pairs(seen.foes) do
        if (f.on or f.near) and not f.dead and f.name and not live.names[f.name] then live.names[f.name], new = true, true end
        if not live.foes[guid] and not f.dead and (f.on or f.near or f.you or f.ally) then
            live.foes[guid], new = { t = t, name = f.name, level = f.level }, true
        end
    end
    for guid, f in pairs(seen.foes) do
        if live.names[f.name or ""] then
            if f.dead then SL.Died(live, guid, t)
            elseif live.foes[guid] then
                if f.on then on = on + 1 end
                if f.on or f.near or f.ally then free = free + 1 end
            end
        end
    end
    if new then SL.Waves(live) end
    live.on, live.free, live.t = on, free, t
    if on > 0 then live.onAt = t end
    if seen.hp then live.hp, live.hpAt = seen.hp, t end
    if seen.dead and not run.lost then run.lost = math.floor(t) end
    if seen.me and not run.you then run.you = math.floor(t) end
end

-- The thing was used, or clicked. what = { cast = the spell's name, id = its number, yd = how far off you stood }
function SL.Use(live, t, what)
    local uses = live.run.uses
    local last = uses[#uses]
    -- (A click, and the cast that came of it, are one use.)
    if last and t - last.t <= SL.AFTER and not (last.cast and what.cast) then
        for k, v in pairs(what) do last[k] = last[k] or v end
        return last
    end
    if #uses >= SL.USES then return nil end
    local u = { t = math.floor(t * 10 + 0.5) / 10 }
    for k, v in pairs(what) do u[k] = v end
    uses[#uses + 1] = u
    return u
end
-- What followed a click on it: { form = true } (your form ended), { said = "..." } (the game's words).
function SL.Then(live, t, what)
    local uses = live.run.uses
    local last = uses[#uses]
    if not last or t - last.t > SL.AFTER then return false end
    for k, v in pairs(what) do last[k] = last[k] or v end
    return true
end
-- Is this the name of one of the things?
function SL.IsThing(live, name)
    if type(name) ~= "string" or name == "" then return false end
    for _, n in ipairs(live.things) do if n:lower() == name:lower() then return true end end
    return false
end

-- It's over. fin: "done", "failed", "left" (you dropped it), "late" (nothing ended it)
function SL.Over(fin, t)
    local live = SL.live
    if not live then return nil end
    local run = live.run
    SL.live = nil
    run.over, run.t = fin, math.floor(t or live.t)
    if fin == "failed" and not run.lost and live.onAt and run.t - live.onAt <= SL.FRESH then run.under = true end
    ns:Log("quests", string.format("quest %d, started at once: %s after %d s; %s", live.quest, fin, run.t, SL.RunWords(run)))
    local facts = ns.db and ns.db.facts
    if facts and not run.cut then
        facts.started = facts.started or {}
        SL.Learn(facts.started, live.quest, run)
    end
    return run
end

-------------------------------------------------------------------------------
-- Pure: what's learned of the quest itself
-------------------------------------------------------------------------------
local function least(a, b) if a and b then return math.min(a, b) end return a or b end
local function most(a, b) if a and b then return math.max(a, b) end return a or b end
-- Two of them as one: the most seen in each wave, the soonest it came.
--   { first = seconds to the first wave, n = { 3, 4 }, gaps = { 41 }, lo, hi, foe, thing, again = seconds between two uses }
function SL.Merge(into, e)
    into.first, into.again = least(into.first, e.first), least(into.again, e.again)
    into.lo, into.hi = least(into.lo, e.lo), most(into.hi, e.hi)
    into.foe, into.thing = into.foe or e.foe, into.thing or e.thing
    into.n, into.gaps = into.n or {}, into.gaps or {}
    for i, n in ipairs(e.n or {}) do into.n[i] = most(into.n[i], n) end
    for i, n in ipairs(e.gaps or {}) do into.gaps[i] = least(into.gaps[i], n) end
    return into
end
function SL.Learn(facts, quest, run)
    local e = { n = {}, gaps = {} }
    for i, w in ipairs(run.waves) do
        e.n[i] = w.n
        if i == 1 then e.first = w.t else e.gaps[i - 1] = w.t - run.waves[i - 1].t end
        e.lo, e.hi, e.foe = least(e.lo, w.lo), most(e.hi, w.hi), e.foe or w.name
    end
    -- (Only uses that did something: the game reported a cast, or several died of it. A click that did nothing says nothing of
    -- how soon it works again.)
    local last
    for _, u in ipairs(run.uses) do
        if u.cast or (u.dead or 0) > 1 then
            if last then e.again = least(e.again, math.max(1, math.floor(u.t - last + 0.5))) end
            last, e.thing = u.t, run.thing
        end
    end
    if #e.n == 0 and not e.again then return false end
    facts[quest] = SL.Merge(facts[quest] or {}, e)
    return true
end
-- What's known of a quest: yours and what came with Flow, or nil.
function SL.Seen(quest, own, shared)
    own = own or ns.db.facts and ns.db.facts.started or {}
    shared = shared or ns.facts.Shared().started or {}
    if not (own[quest] or shared[quest]) then return nil end
    return SL.Merge(SL.Merge({}, own[quest] or {}), shared[quest] or {})
end

-- Facts.lua: the shared file's into one table, and yours as lines: "U|quest|first|3,4|41|lo|hi|attacker|thing|again" (0: not known).
function SL.SharedInto(shared, data)
    for quest, e in pairs(type(data.started) == "table" and data.started or {}) do
        if type(quest) == "number" and type(e) == "table" then shared.started[quest] = SL.Merge(shared.started[quest] or {}, e) end
    end
end
function SL.ShareLines(facts)
    local out = {}
    local function word(s) return type(s) == "string" and not s:find("[|\"\\%c]") and #s <= 64 and s or "" end
    for quest, e in pairs(facts or {}) do
        if type(quest) == "number" and type(e) == "table" and (#(e.n or {}) > 0 or e.again) then
            out[#out + 1] = string.format("U|%d|%d|%s|%s|%d|%d|%s|%s|%d", quest, e.first or 0, table.concat(e.n or {}, ","), table.concat(e.gaps or {}, ","),
                e.lo or 0, e.hi or 0, word(e.foe), word(e.thing), e.again or 0)
        end
    end
    table.sort(out)
    return out
end

-------------------------------------------------------------------------------
-- Pure: in words
-------------------------------------------------------------------------------
local NUMBER = { "one", "two", "three", "four", "five", "six" }
local ORDER = { "first", "second", "third", "fourth", "fifth", "sixth" }
function SL.Nth(n) return (ORDER[n] or ("number " .. n)) .. " wave" end
-- "two waves, 3 then 4, level 41", or nil
function SL.WavesWords(e)
    local n = e and e.n or {}
    if #n == 0 then return nil end
    local level = e.hi and (", level " .. (e.lo and e.lo < e.hi and (e.lo .. " to ") or "") .. e.hi) or ""
    if #n == 1 then return "one wave of " .. n[1] .. level end
    return string.format("%s waves, %s%s", NUMBER[#n] or #n, table.concat(n, " then "), level)
end
-- "two waves, 3 then 4, level 41, the first after 34 seconds", or nil
function SL.SeenWords(e)
    local words = SL.WavesWords(e)
    if not words then return nil end
    return words .. (e.first and string.format(", %s after %d seconds", #e.n > 1 and "the first" or "it came", e.first) or "")
end
-- Why a try failed, or nil when Flow didn't see it. -> all of it, the short of it
function SL.FailWhy(run)
    if type(run) ~= "table" or run.over ~= "failed" then return nil end
    local waves = #(run.waves or {})
    local when = waves > 1 and (" in the " .. SL.Nth(waves)) or ""
    local what
    if run.lost and run.who then what = run.who .. " died" .. when
    elseif run.you then what = "you died" .. when
    elseif run.under and run.who then what = run.who .. " was under attack" .. when .. " when it failed" end
    if not what then return nil end
    local n, dead = run.seen or 0, run.dead or 0
    local rest = ""
    -- ("Flow saw": a death out of its sight isn't known to it.)
    if n == 1 then rest = dead == 0 and "; Flow didn't see its attacker die" or "; Flow saw its attacker die"
    elseif n > 1 then rest = string.format("; Flow saw %s of the %d attackers die", dead == 0 and "none" or dead == n and "all" or dead, n) end
    return what .. rest, what
end
-- Goals.lua: the step that says to take a failed quest again says why it failed. An escort's has words of its own
-- (WalkerLog.lua): these take the place of "Flow can't say".
function SL.DecorateFailed(g, quest)
    local runs = store()[quest]
    local long, short = SL.FailWhy(runs and runs[1])
    if not long then return false end
    g.details = g.details or {}
    local at = math.min(3, #g.details + 1)
    for i, l in ipairs(g.details) do
        if l:find("^Why it failed") then return false end
        if l:find("^Flow didn't see it fail") or l:find("^It failed at ") then at = i; table.remove(g.details, i) break end
    end
    table.insert(g.details, at, "Last try: " .. long .. ".")
    g.failWhy = { long = g.details[at], short = short }
    return true
end
ns:Register("stepNote", "why it failed", { rank = 22, now = function(g) return g.failed and g.failWhy and g.failWhy.long or nil end })

-- One try, for the log and the diagnostics.
function SL.RunWords(run)
    local out = {}
    if run.who then out[#out + 1] = "to keep alive: " .. run.who end
    for i, w in ipairs(run.waves or {}) do
        out[#out + 1] = string.format("wave %d at %d s: %d%s%s", i, w.t, w.n, w.name and (" " .. w.name) or "",
            w.hi and string.format(" (level %s%d)", w.lo and w.lo < w.hi and (w.lo .. "-") or "", w.hi) or "")
    end
    if #(run.waves or {}) == 0 then out[#out + 1] = "no attacker seen" end
    if (run.seen or 0) > 0 then out[#out + 1] = string.format("%d of %d attackers died", run.dead or 0, run.seen) end
    local fell = {}
    for i, f in ipairs(run.fell or {}) do fell[i] = string.format("%d at %.1f s", f.n, f.t) end
    if #fell > 0 then out[#out + 1] = "they fell: " .. table.concat(fell, ", ") end
    if run.unnamed then out[#out + 1] = string.format("%d deaths near you the game wouldn't name", run.unnamed) end
    for _, u in ipairs(run.uses or {}) do
        out[#out + 1] = string.format("%s at %.1f s%s: %s%s%s", tostring(run.thing or "its thing"), u.t, u.yd and string.format(", %d yd off", u.yd) or "",
            u.cast and string.format("cast %s (%s)", u.cast, tostring(u.id or "?")) or "clicked, no cast reported",
            (u.form and ", your form ended" or "") .. (u.dead and string.format(", %d died within %d s of it", u.dead, SL.HIT) or ""), u.said and (", the game said \"" .. u.said .. "\"") or "")
    end
    if run.thing and #(run.uses or {}) == 0 then out[#out + 1] = "no use of " .. run.thing .. " seen" end
    if run.lost then out[#out + 1] = string.format("%s died at %d s", run.who or "the one to keep alive", run.lost) end
    if run.under then out[#out + 1] = (run.who or "the one to keep alive") .. " was under attack as it failed" end
    if run.you then out[#out + 1] = string.format("you died at %d s", run.you) end
    if run.cut then out[#out + 1] = "a /reload in the middle of it: not all was seen" end
    return table.concat(out, "; ")
end
-- The diagnostics' "started quests".
function SL.Lines()
    local out, ids = {}, {}
    for id in pairs(store()) do ids[#ids + 1] = id end
    table.sort(ids)
    out[1] = #ids == 0 and "no quest that starts at once was taken since Flow keeps this" or "quests that started as you accepted them, the last tries:"
    for _, id in ipairs(ids) do
        for _, run in ipairs(store()[id]) do
            out[#out + 1] = string.format("  %s (%d), %s: %s; %s", tostring(run.title or "?"), id, date("%d %b %H:%M:%S", run.at),
                run.over and string.format("%s after %d s", run.over, run.t or 0) or "under way", SL.RunWords(run))
        end
    end
    local function known(list, whose)
        local all = {}
        for id in pairs(list or {}) do all[#all + 1] = id end
        table.sort(all)
        for _, id in ipairs(all) do
            local e = list[id]
            out[#out + 1] = string.format("  known of %d (%s): %s; %s", id, whose, SL.SeenWords(e) or "no waves",
                e.again and string.format("%s used again after %d s", e.thing or "its thing", e.again) or "how soon its thing can be used again: not known")
        end
    end
    known(ns.db.facts and ns.db.facts.started, "yours")
    known(ns.facts.Shared().started, "came with Flow")
    return out
end

-------------------------------------------------------------------------------
-- For the buttons and the step
-------------------------------------------------------------------------------
local function fresh(live, at) return at ~= nil and GetTime() - live.t0 - at <= SL.FRESH end
-- Attackers on the one you protect, now?
function SL.Attacked()
    local live = SL.live
    return live ~= nil and live.run.who ~= nil and fresh(live, live.onAt)
end
-- Was its thing used, and not long enough ago to be ready again? (How soon that is isn't known until a second use was seen:
-- until then, used is used. One cannon shot felled a whole wave on 1 January, and none was seen in the two waves after.)
function SL.Spent(id)
    local live = SL.live
    if not live or live.quest ~= id then return false end
    local last
    for _, u in ipairs(live.run.uses) do if not u.yd or u.yd <= SL.REACH then last = u end end
    if not last then return false end
    local seen = SL.Seen(id)
    return not (seen and seen.again) or GetTime() - live.t0 - last.t < seen.again
end
-- How many of them fight those on your side: more to hit with what hits several, though none is on you (FightTypes.lua).
function SL.Around()
    local live = SL.live
    return live and fresh(live, live.t) and live.free or 0
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- What's to be seen of the attackers and the one you protect.
local UNITS = { "target", "mouseover", "focus" }
function SL.Read(who)
    local out = { foes = {}, me = yes(UnitIsDeadOrGhost("player")) }
    local function guard(unit)
        out.dead = out.dead or yes(UnitIsDead(unit))
        local hp, max = Safe(UnitHealth(unit)), Safe(UnitHealthMax(unit))
        if type(hp) == "number" and type(max) == "number" and max > 0 then out.hp = hp / max end
    end
    local function look(unit)
        if not yes(UnitExists(unit)) then return end
        local name, guid = Safe(UnitName(unit)), Safe(UnitGUID(unit))
        if who and name == who then return guard(unit) end
        if type(guid) ~= "string" or out.foes[guid] or yes(UnitIsPlayer(unit)) or not yes(UnitCanAttack("player", unit)) then return end
        local f = { name = name, level = Safe(UnitLevel(unit)), dead = yes(UnitIsDead(unit)) }
        local at = unit .. "target"
        if yes(UnitExists(at)) then
            if who and Safe(UnitName(at)) == who then f.on = true; guard(at)
            elseif yes(UnitIsUnit(at, "player")) then f.you = true
            elseif yes(UnitIsFriend("player", at)) then
                if yes(UnitIsPlayer(at)) then f.ally = true else f.near = true end
            end
        end
        out.foes[guid] = f
    end
    for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then look(unit) end
    end
    for _, unit in ipairs(UNITS) do look(unit) end
    return out
end
-- How it stands in your quest log: "failed", "done", or nil (still on).
function SL.Stands(id)
    local C = C_QuestLog
    if C and C.IsFailed and yes(C.IsFailed(id)) then return "failed" end
    if C and C.IsComplete and yes(C.IsComplete(id)) then return "done" end
    return nil
end

local ticker
local function stop() if ticker then ticker:Cancel(); ticker = nil end end
-- One look, and what came of it.
function SL.Look()
    local live = SL.live
    if not live then return stop() end
    local t = GetTime() - live.t0
    if not live.run.who and t < SL.WHO then SL.Whom(live, ns.defendQuest.About(live.quest)) end
    SL.Step(live, SL.Read(live.run.who), t)
    local fin = SL.Stands(live.quest) or (t > ns.startedQuest.LEAD_SECS and "late") or nil
    if fin then
        SL.Over(fin, t)
        stop()
        -- (The step to take it again may be there already: now it can say why.)
        if fin == "failed" then ns.nav.GotIt("why a quest failed") end
    end
    ns.defendQuest.Changed(live.quest)
end
local function watch()
    if not ticker then ticker = ns.perf.NewTicker(SL.LOOK, SL.Look) end
end

-- Whom it has you protect, and with what (the quest log's words may come a moment after the quest). about: DefendQuest.lua's
function SL.Whom(live, about)
    if not about then return end
    live.run.who, live.things, live.run.thing = about.who, about.things, about.things[1]
end
-- It has started (StartedQuest.lua SQ.Took).
function SL.Start(id, title)
    if SL.live then SL.Over(SL.live.quest == id and "left" or "late") end
    SL.Whom(SL.Begin(id, { title = title }), ns.defendQuest.About(id))
    watch()
end
-- It left your log.
function SL.Gone(id, turnedIn)
    if SL.live and SL.live.quest == id then
        SL.Over(turnedIn and "done" or SL.Stands(id) or "left", GetTime() - SL.live.t0)
        stop()
        ns.defendQuest.Changed(id)
    end
end
ns:On("QUEST_REMOVED", function(id) SL.Gone(id) end)
ns:On("QUEST_TURNED_IN", function(id) SL.Gone(id, true) end)

-- A /reload in the middle of one: on with the same try. What came meanwhile wasn't seen, so nothing is learned from it.
function SL.Resume(now, clock)
    for id, runs in pairs(store()) do
        local run = runs[1]
        if run and not run.over then
            if not SL.live and ns.startedQuest.Running(id, now) then
                run.cut = true
                SL.live = { quest = id, run = run, t0 = clock - (now - run.at), t = now - run.at, last = 0, foes = {}, names = {}, things = { run.thing }, on = 0, free = 0,
                    before = run.waves, deadBefore = run.dead, fellBefore = run.fell }
                for _, w in ipairs(run.waves) do if w.name then SL.live.names[w.name] = true end end
            elseif not (SL.live and SL.live.run == run) then
                run.over, run.t = "late", run.t or 0
            end
        end
    end
    return SL.live
end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if (isLogin or isReload) and next(store()) then ns.perf.After(3, function() if SL.Resume(time(), GetTime()) then watch() end end) end
end)

-- Uses of its thing. Yards to the nearest of its spots, or nil.
local function yardsOff(live)
    local about = ns.defendQuest.About(live.quest)
    local me = about and about.points and ns.nav:PlayerPos()
    local d = me and ns.howTo.Apart({ me }, about.points)
    return d and math.floor(d + 0.5) or nil
end
-- You pressed a mouse button on the world, the game's own tooltip up: is it the thing?
function SL.Clicked(text, t)
    local live = SL.live
    if not live or not SL.IsThing(live, text) then return nil end
    return SL.Use(live, t or GetTime() - live.t0, { yd = yardsOff(live) })
end
-- Is this a spell of your own book? (What a thing in the world casts through you isn't.)
function SL.Yours(id)
    return id ~= nil and IsPlayerSpell ~= nil and yes(IsPlayerSpell(id))
end
-- A cast of yours: one at the thing, the game's own "Opening", or right after a click on it.
function SL.Casted(id, name, target, t)
    local live = SL.live
    if not (live and live.run.thing) then return nil end
    t = t or GetTime() - live.t0
    local last = live.run.uses[#live.run.uses]
    local clicked = last and not last.cast and t - last.t <= SL.AFTER and not SL.Yours(id)
    if not (clicked or SL.IsThing(live, target) or ns.howTo.OPENING[id or 0]) then return nil end
    return SL.Use(live, t, { cast = name or "?", id = id, yd = yardsOff(live) })
end
ns:On("GLOBAL_MOUSE_DOWN", function(button)
    if button ~= "RightButton" or not SL.live or not (GameTooltip and GameTooltip:IsShown()) then return end
    local line = _G.GameTooltipTextLeft1
    SL.Clicked(line and Safe(line:GetText()))
end)
ns:On("UNIT_SPELLCAST_SENT", function(unit, target, _, id)
    if SL.live and unit == "player" then
        id = Safe(id)
        SL.Casted(id, id and Safe((ns.api.SpellInfo(id))), Safe(target))
    end
end)
-- Deaths between two looks, whoever did it. The game's word of one (both events are in this client's own list of them) names
-- no killer; whether it always says who died isn't known yet, so what it wouldn't say is counted, and a nameplate that goes
-- is looked at as well.
function SL.Fell(guid, t)
    local live = SL.live
    guid = Safe(guid)
    if not live then return false end
    if type(guid) == "string" then return SL.Died(live, guid, t or GetTime() - live.t0) end
    live.run.unnamed = (live.run.unnamed or 0) + 1
    return false
end
-- Who that nameplate's is, if they're dead.
function SL.DeadPlate(unit)
    unit = Safe(unit)
    if type(unit) ~= "string" or not unit:find("^nameplate") or not yes(UnitIsDead(unit)) then return nil end
    return Safe(UnitGUID(unit))
end
function SL.PlateGone(unit, t)
    local guid = SL.live and SL.DeadPlate(unit)
    return guid and SL.Fell(guid, t) or false
end
ns:On("UNIT_DIED", function(guid) SL.Fell(guid) end)
ns:On("PARTY_KILL", function(_, guid) if Safe(guid) then SL.Fell(guid) end end)
ns:On("UNIT_HEALTH", function(unit) SL.PlateGone(unit) end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit) SL.PlateGone(unit) end)
ns:On("UPDATE_SHAPESHIFT_FORM", function()
    if SL.live and not ns.api.Form() then SL.Then(SL.live, GetTime() - SL.live.t0, { form = true }) end
end)
ns:On("UI_ERROR_MESSAGE", function(_, msg)
    msg = Safe(msg)
    if SL.live and type(msg) == "string" then SL.Then(SL.live, GetTime() - SL.live.t0, { said = msg:sub(1, 60) }) end
end)

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.started = saved.facts.started or {}
end)
