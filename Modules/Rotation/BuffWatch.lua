-------------------------------------------------------------------------------
-- Which buffs are missing, and why each isn't on a key (26.52.113), for the diagnostics.
--
-- "I'm not getting any of my flow buttons to show me to buff myself when my buffs fall off." Every few seconds out of a
-- fight this reads what's missing, apart from what the buttons offer:
--   yours     each buff your rotation keeps up that's off or about to run out
--   group     each of your buffs someone near you in your group lacks, with their name
--   items     food that makes you Well Fed, an elixir, scroll or other buff item, a stone for your weapon: what you carry
--             and don't have on (not in a city or an inn, where it would only run down)
-- (26.53.41) And the session's sums for each buff of yours: how long it was off out of a fight in the world, how much of
-- that it stood on a key you see, and why not for the rest. One that could be cast and stood on no key you see for
-- W.MISSED seconds is on the problems list by itself, so a third report of it can't be the first Flow knows of it.
-- It shows nothing (26.53.4: its row of small icons is gone, "I wanted all that folded and not a new separate thing":
-- the Buffs button's key goes through them, BuffCycle.lua). The diagnostics ("your buffs") say for each one since when
-- it's off and the ONE reason it isn't on a key.
--
-- For any class: a rotation says when a buff is missing apart from why a press must wait (E.KeepRule, Engine.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local E, A = ns.rotation, ns.api
local W = {}
ns.buffWatch = W

W.EVERY = 3        -- seconds between two looks (26.53.55: it was each second, 3 ms a time and 44 at worst, for these words alone)
W.PEOPLE = 5       -- group members read each second (a raid takes turns)
W.LOG = 12         -- changes kept for the diagnostics
W.MISSED = 60      -- seconds a buff that could be cast is on no key you see before it's a problem

-------------------------------------------------------------------------------
-- What's missing (pure: what's read is handed in)
-------------------------------------------------------------------------------
-- rows: BB.BuffRows' (spell, known, on, left, missing, held, ready).
function W.Yours(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.known and r.missing then
            out[#out + 1] = { id = "own:" .. r.spell, kind = "own", spell = r.spell, held = r.held, ready = r.ready,
                              left = r.on and r.left and r.left < 1e6 and r.left or nil }
        end
    end
    return out
end
-- list: the class's groupBuffs; lacks: { { rule, name } }; held: words why the key can't now (nil: it can).
-- One entry a spell, with who lacks it.
function W.Group(list, lacks, held)
    local out, bySpell = {}, {}
    for _, rule in ipairs(list or {}) do
        for _, l in ipairs(lacks or {}) do
            if l.rule == rule then
                local e = bySpell[rule.spell]
                if not e then
                    e = { id = "group:" .. rule.spell, kind = "group", spell = rule.spell, held = held, who = {}, ready = true }
                    bySpell[rule.spell] = e
                    out[#out + 1] = e
                end
                e.who[#e.who + 1] = l.name
            end
        end
    end
    return out
end
-- missing: BI.MissingOf's; foodLeft: seconds of Well Fed left (nil: off); moving; killing: a fight near.
function W.Items(missing, foodLeft, moving, killing)
    local out = {}
    for _, m in ipairs(missing or {}) do
        out[#out + 1] = { id = "item:" .. m.kind, kind = m.kind, item = "item:" .. m.it.id, name = m.it.name, more = m.more, ready = true,
                          left = m.kind == "food" and foodLeft or nil,
                          held = (m.kind == "food" and moving and "you eat standing still")
                              or (not killing and "it waits for a fight or a step with things to kill") or nil }
    end
    return out
end
function W.StepId(e) return e.item or ("spell:" .. tostring(e.spell)) end

-- The press that uses it: rows { [b] = { [slot] = step } }, id(step), up { [b] = on screen }. -> { b, slot, up } or nil.
-- A group member's buff only counts where the press is for someone else (a step with their unit).
function W.PressOf(e, rows, slots, id, up)
    local found
    for b, row in pairs(rows or {}) do
        for _, slot in ipairs(slots) do
            local s = row[slot]
            if s and id(s) == W.StepId(e) then
                local other = s.unit ~= nil and s.unit ~= "player"
                if e.item or (e.kind == "group") == other then
                    local p = { b = b, slot = slot, up = up and up[b] or false }
                    if slot == "key" then return p end
                    if not found or b < found.b then found = p end
                end
            end
        end
    end
    return found
end
W.MODS = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "C+S" }
function W.PressWord(p, key)
    if not (p and key) then return nil end
    return p.slot == "key" and key or (W.MODS[p.slot] .. " " .. key)
end

-- Why it isn't on a key: one reason, in the order they decide. nil: it is, on a button you can see.
-- o: { press = W.PressOf's, held, ready, onKey (what has that button's key), waits, quiet, one (an item: why another is offered) }
function W.KeyWhy(o)
    local p = o.press
    if p and p.slot == "key" then
        if p.up then return nil end
        -- (26.53.100) The button is hidden because the buff waits, not the other way round: a buff that isn't due still has its
        -- place on the key, and "that button isn't on screen" was said of one that waited until you stood still.
        if o.held then return o.held end
        if o.unread then return o.unread end
        if o.ready == false then return ns.buffCycle.CANT end
        return string.format("it's on button %d's key, and that button isn't on screen%s", p.b, o.quiet and " (you left it alone, so it went)" or "")
    end
    if o.held then return o.held end
    if o.ready == false then return ns.buffCycle.CANT end
    if o.off then return o.off end
    if o.one then return o.one end
    if o.waits then return o.waits end
    if p then return o.onKey and string.format("%s has button %d's key", o.onKey, p.b) or string.format("button %d's key is for something else", p.b) end
    if o.noJob then return "no button of yours has the Buffs job" end
    return "no button offers it now"
end

-- Kept between looks: since when each is off, the seconds each reason held it from a key, the last changes.
-- st: { [id] = { off, why, secs = { [why] = n } } }, log: list.
function W.Follow(st, log, entries, now, clock)
    local here = {}
    local function say(e, words) table.insert(log, string.format("%s %s: %s", clock or "", W.Title(e), words)) end
    for _, e in ipairs(entries) do
        here[e.id] = true
        local s = st[e.id]
        if not s then
            s = { off = now, secs = {}, e = e }
            st[e.id] = s
            say(e, e.left and "about to run out" or "off")
        end
        s.e = e
        if s.at and s.why then s.secs[s.why] = (s.secs[s.why] or 0) + (now - s.at) end
        s.at = now
        local why = e.why or false
        if s.why ~= why then
            say(e, why and ("not on a key: " .. why) or "on a key you see")
            s.why = why
        end
    end
    for id, s in pairs(st) do
        if not here[id] then say(s.e, string.format("on again after %d s", now - s.off)); st[id] = nil end
    end
    while #log > W.LOG do table.remove(log, 1) end
end

-- (26.53.41) Pure but for the store: the session's sums, own buffs only: totals[spell] = { off, key, why = { [words] = s } }.
-- secs: since the last look; world: not in a city or an inn (there a buff may wait).
function W.Count(totals, entries, secs, world)
    if not world or (secs or 0) <= 0 then return end
    for _, e in ipairs(entries or {}) do
        if e.kind == "own" then
            local r = totals[e.spell]
            if not r then r = { off = 0, key = 0, why = {} }; totals[e.spell] = r end
            r.off = r.off + secs
            if e.why then r.why[e.why] = (r.why[e.why] or 0) + secs else r.key = r.key + secs end
        end
    end
end
-- Pure: should it have been on a key you see, and isn't? Not while it waits for a reason of its own (e.held, no mana, a
-- cooldown), for its turn (e.turn: another buff of yours, food when you're hurt, a cure, a res is on the key, or a spell
-- you put there yourself), nor where your own set-up leaves it out (e.off, no button with Buffs).
function W.IsMissed(e, world)
    return world and e.kind == "own" and e.why ~= nil and not e.held and e.ready ~= false and not e.turn and not e.off and not e.noJob or false
end
-- Adds this look to each one's time; note(e, seconds) once for each time it goes off.
function W.Missed(st, entries, secs, world, note)
    for _, e in ipairs(entries or {}) do
        local s = st[e.id]
        if s and (secs or 0) > 0 and W.IsMissed(e, world) then
            s.missed = (s.missed or 0) + secs
            if s.missed >= W.MISSED and not s.noted then s.noted = true; note(e, s.missed) end
        end
    end
end
function W.MissedWords(e)
    return string.format("%s was off and could be cast for %d s out of a fight, on no key you see: %s", tostring(e.spell), W.MISSED, tostring(e.why))
end

function W.Title(e)
    if e.kind == "group" then return e.spell .. " for " .. W.Who(e.who) end
    if e.kind == "food" then return "Well Fed (" .. tostring(e.name) .. ")" end
    return tostring(e.spell or e.name)
end
function W.Who(who)
    local n = #(who or {})
    return n > 1 and string.format("%s +%d", who[1], n - 1) or tostring(who and who[1] or "someone")
end
-------------------------------------------------------------------------------
-- Reading it, every few seconds
-------------------------------------------------------------------------------
local function yes(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and A.Safe(v) and true or false
end
-- Your group: who lacks what, read a few people a second and remembered until their next turn.
W.people = {}   -- { [guid or name] = { name, lacks = { rule, ... }, at } }
local turn = 0
function W.ReadGroup(list, units, now, covered)
    local wants = E:GroupWants(list, units)
    local n, here = #units, {}
    for i = 1, math.min(n, W.PEOPLE) do
        turn = turn % n + 1
        local u = units[turn]
        local lacks = {}
        for _, rule in ipairs(list) do
            if wants[turn][rule] and not covered(u, rule, now) then lacks[#lacks + 1] = rule end
        end
        W.people[u.guid or u.name] = { lacks = lacks }
        if i == n then break end
    end
    local out = {}
    for _, u in ipairs(units) do
        local key = u.guid or u.name
        here[key] = true
        for _, rule in ipairs(W.people[key] and W.people[key].lacks or {}) do out[#out + 1] = { rule = rule, name = u.name } end
    end
    for key in pairs(W.people) do if not here[key] then W.people[key] = nil end end
    return out
end

-- rest (26.53.55): called between two pieces of it; the next one may have a frame of its own.
function W.Read(def, ctx, now, rest)
    rest = rest or function() end
    local out = {}
    local function add(list) for _, e in ipairs(list) do out[#out + 1] = e end end
    -- (The game won't show your buffs, so nothing can be called missing: what was read last stands.)
    if A.Buffs and A.Buffs("player", W.auras) == nil then return W.entries or out, "the game won't show your buffs just now" end
    if def then
        add(W.Yours(ns.buffButton.BuffRows(def, ctx)))
        rest()
        local list = def.groupBuffs
        if list and ns.db.rotation.groupBuffs ~= false and yes(IsInGroup) and not E.Resting() then
            local can = E.GroupCan(list)
            local held = E.GroupHeld(list, true, ctx, false, can)
            add(W.Group(list, W.ReadGroup(list, E.GroupUnits(), now, E.GroupCovered), held))
            rest()
        end
    end
    local BI = ns.buffItems
    if BI and BI.Missing and not E.Resting() then
        local X = ns.actions
        local okX, act = pcall(function() return X and X:Context() or nil end)   -- (it knows the step you are at)
        rest()
        local missing, left = BI.Missing()
        rest()
        add(W.Items(missing, left, BI.Moving(), BI.Killing(okX and act or ctx)))
    end
    return out
end

-- (26.53.41) Pure: does what's on the key come before your buffs by the plan's own order? c: its candidate (ButtonPlan.lua);
-- pass: why it's there. Then a missing buff only waits its turn.
function W.TurnOf(c, pass, before)
    if pass == "yours" then return true end   -- (you put it there)
    if not c then return false end
    if c.step.keepUp or c.from == "rez" or c.from == "cure" or c.holds == true then return true end
    if c.from == "rest" then return (c.score or 0) > 78 end
    return c.from == "route" and before[c.step.key or ""] == true
end
-- Why no button could offer your buffs at all, by your own settings, or nil.
function W.OffWhy()
    local r = ns.db and ns.db.rotation
    if r and r.enabled == false then return "the rotation helper is off (Flow Settings), so Flow offers no buffs" end
    return nil
end
local function frameOf(b) return _G[b == 1 and "FlowCastButton" or b == 2 and "FlowBuffButton" or ("FlowButton" .. b)] end
W.FrameOf = frameOf
-- Each entry's press, and why it isn't on a key.
function W.Reason(entries)
    local J, BP, BS = ns.buttons, ns.buttonPlan, ns.buttonsStay
    local rows, up, passes, byId = {}, {}, {}, {}
    if J and BP then
        local okP, plan, why, cands = pcall(BP.Explain, false)
        if not okP then plan = {} else passes, byId = why, cands end
        for b = 1, J.Count() do
            local f = frameOf(b)
            rows[b], up[b] = plan[b], f ~= nil and f:IsVisible() and true or false
        end
    end
    local one = ns.buffItems and ns.buffItems.suggestWhy
    local wait = ns.buffButton.ItemsWait()
    one = wait or one and ("one buff item at a time: " .. one) or nil
    local home = J and J.Where("buffs") or 0
    local off = W.OffWhy()
    local unread = home > 1 and ns.buffButton.Unread() or nil
    for _, e in ipairs(entries) do
        local step = { spell = e.spell, item = e.item, kind = "buff", unit = e.kind ~= "group" and "player" or nil }
        local p = BP and W.PressOf(e, rows, BP.SLOTS, BP.Id, up) or nil
        e.press, e.word = p, p and J and W.PressWord(p, J.KeyWord(p.b)) or nil
        local onKey = p and rows[p.b] and rows[p.b].key
        local okW, waits = pcall(function() return BP and BP.WaitsWhy(step) or nil end)
        local quiet = p and BS and BS.state[p.b] and BS.state[p.b].quiet or false
        e.off, e.noJob = off, J ~= nil and home == 0 or nil
        -- (Whose turn is it on the key it would take: its own press's button, else the first with Buffs?)
        local b = p and p.b or home
        local there = rows[b] and rows[b].key
        e.turn = not (p and p.slot == "key") and there ~= nil and W.TurnOf(byId[BP.Id(there)], passes[b] and passes[b].key, BP.BEFORE_BUFFS) or nil
        e.why = W.KeyWhy({ press = p, unread = e.kind == "own" and unread or nil, held = e.held, ready = e.ready, one = e.item and one or nil, waits = okW and waits or nil, quiet = quiet, off = off,
                           onKey = onKey and tostring(onKey.spell or onKey.label or onKey.item or "a step") or nil, noJob = e.noJob })
    end
    return entries
end

-- Why nothing is read now (nil: it is).
function W.PausedWhy(o)
    if o.combat then return "you're in a fight" end
    if o.dead then return "you're dead" end
    if o.taxi then return "you're on a flight" end
    return nil
end

W.entries, W.state, W.log, W.auras = {}, {}, {}, {}   -- (auras: the list read again each second, its rows reused)
-- (26.53.102: "4 s you're prowling" stood in a druid's sums, from a self-test's made-up look.)
ns:Register("testAside", "missing buffs", { of = function() return W end, none = { "lookedAt", "paused", "stale" }, empty = { "entries", "state", "log", "totals", "people" } })
W.totals = {}      -- (26.53.41: this session's sums, W.Count)
W.lookedAt = nil   -- when it last looked, a pause in between forgets it
-- Nothing read (a fight): what was off stays known, and the time until the next look counts for no reason.
function W.Pause()
    for _, s in pairs(W.state) do s.at = nil end
    W.lookedAt = nil
end
function W.Look(rest)
    rest = rest or function() end
    if not ns.db then return end
    local now = GetTime()
    W.paused = W.PausedWhy({ combat = InCombatLockdown() or yes(UnitAffectingCombat, "player"),
                             dead = yes(UnitIsDeadOrGhost, "player"), taxi = ns.going.Flight() or false })
    if W.paused then W.Pause(); return end
    local okD, def = pcall(E.Definition, E)
    local okC, ctx = pcall(E.Context, E)
    rest()
    local entries, stale = W.Read(okD and def or nil, okC and ctx or {}, now, rest)
    rest()
    W.stale = stale
    W.entries = W.Reason(entries)
    W.Follow(W.state, W.log, W.entries, now, date("%H:%M:%S"))
    -- (A look late by more than a few seconds, a loading screen, counts for no more than that.)
    local secs, world = W.lookedAt and math.min(now - W.lookedAt, 3 * W.EVERY) or 0, not E.Resting()
    W.lookedAt = now
    W.Count(W.totals, W.entries, secs, world)
    W.Missed(W.state, W.entries, secs, world, function(e)
        if ns.problems then ns.problems.Note("buffs", "a missing buff on no key", W.MissedWords(e)) end
    end)
end
local function looked(ok, err)
    if not ok and W.err ~= err then
        W.err = err
        if ns.problems then ns.problems.Note("lua", "BuffWatch.lua", tostring(err)) end
    end
end
W.MS = 1   -- (a piece a frame: the plan of the buttons is one of them)
local job
function W.Safely()
    -- (26.53.88: for the diagnostics alone, so in a dungeon only as often as a look still counts the time since the last)
    if ns.Paused() and W.lookedAt and GetTime() - W.lookedAt < 2.5 * W.EVERY then return end
    if not ns.planJob.On() then looked(pcall(W.Look)) return end
    if job then
        if not job.over then return end
        job = nil
    end
    job = ns.perf.Spread("your buffs: what's missing (diagnostics)", W.Look, looked, function(_, go)
        -- (A fight has begun: this look is left, the next is after it.)
        C_Timer.After(0, function() if InCombatLockdown() then job = nil else go() end end)
    end)
    job.ms = W.MS
end

-------------------------------------------------------------------------------
-- The diagnostics ("your buffs")
-------------------------------------------------------------------------------
-- The biggest three reasons of { [words] = seconds }, in words.
function W.WhyWords(secs)
    local parts, words = {}, {}
    for why, s in pairs(secs or {}) do if s >= 1 then parts[#parts + 1] = { why = why, secs = s } end end
    table.sort(parts, function(a, b) return a.secs > b.secs end)
    for i = 1, math.min(3, #parts) do words[i] = string.format("%d s %s", parts[i].secs, parts[i].why) end
    return table.concat(words, "; ")
end
-- (26.53.41) This session's sums for each buff of yours, the longest off first.
function W.TotalLines(totals)
    local rows = {}
    for spell, r in pairs(totals or {}) do rows[#rows + 1] = { spell = spell, r = r } end
    table.sort(rows, function(a, b) if a.r.off ~= b.r.off then return a.r.off > b.r.off end return a.spell < b.spell end)
    local out = { "    this session, out of a fight and not in a city or an inn:" .. (#rows == 0 and " no buff of yours was off" or "") }
    for _, x in ipairs(rows) do
        local why = W.WhyWords(x.r.why)
        out[#out + 1] = string.format("      %s: off %d s, %d s of them on a key you see%s", x.spell, x.r.off, x.r.key, why ~= "" and ("; else: " .. why) or "")
    end
    return out
end
function W.Lines(now)
    now = now or GetTime()
    local out = { string.format("  what's missing: %s%s", W.paused and ("not looked at: " .. W.paused) or string.format("%d, looked at every few seconds", #(W.entries or {})),
        W.stale and (" (" .. W.stale .. ")") or "") }
    if W.err then out[#out + 1] = "    failed: " .. tostring(W.err) end
    for _, e in ipairs(W.entries or {}) do
        local s = W.state[e.id]
        if s then
            local words = W.WhyWords(s.secs)
            out[#out + 1] = string.format("    %s: off %d s%s; %s%s", W.Title(e), now - s.off, e.word and (", " .. e.word) or "",
                s.why and ("not on a key: " .. s.why) or "on a key",
                words ~= "" and (" (so far: " .. words .. ")") or "")
        end
    end
    for _, l in ipairs(W.TotalLines(W.totals)) do out[#out + 1] = l end
    if #W.log > 0 then
        out[#out + 1] = "    last changes:"
        for _, l in ipairs(W.log) do out[#out + 1] = "      " .. l end
    end
    return out
end

-------------------------------------------------------------------------------
-- Running it
-------------------------------------------------------------------------------
ns:OnLoad(function() ns.perf.NewTicker(W.EVERY, W.Safely) end)
ns:On("PLAYER_REGEN_DISABLED", function() W.paused = "you're in a fight"; W.Pause() end)
ns:On("PLAYER_REGEN_ENABLED", W.Safely)
-- (The row of icons had two settings and a place: 26.52.113 to 26.53.1.)
ns:OnLoad(function()
    local screen = ns.db and ns.db.screen
    if screen then screen.missingBuffs, screen.missingItems, screen.missingBuffsPlace = nil, nil, nil end
end)
