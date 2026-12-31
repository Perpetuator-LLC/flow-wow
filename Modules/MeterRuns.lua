-- Flow Meters, a whole run (0.35.937): what each group member did over one stay in a dungeon or raid.
--
-- "Are we able to make it so that the total damage done and total healing done can show as on a per
-- instance, like per dungeon run basis? Because I just want to see if people are participating
-- throughout the whole dungeon ... Maybe they have a high DPS, but they're not participating in a lot
-- of fights. That's a problem."
--
-- Where the numbers come from: the same place as the meters' "This fight" (Meters.lua M.ReadDamage:
-- the game's own count of the current fight; this client gives add-ons no combat log). While you are
-- inside an instance Flow reads that count once a second in a fight and once more after it, and adds
-- the fight to the run. So a run's totals are the sum of its fights by construction (R.Sums and
-- R.LogSums say the same; a self-test checks it), and whatever the game's count does with pets, the
-- run does too.
--
-- A run (R.Same): one stay in an instance. Walking back in after a death, a /reload, a logout or a
-- step outside is the same run when it is the same instance and difficulty and you were last inside
-- less than R.GAP (30 minutes) ago. Another instance, a longer gap, an instance reset you are told of,
-- or leaving the group while outside starts a new one. The last R.KEPT (5) runs are kept, per character.
--
-- A fight: your own time in combat inside the instance, as the meters' "This fight" is. A fight nobody
-- did anything in isn't counted; one whose numbers the game hid from add-ons the whole time is counted
-- apart (run.hidden) and nobody is judged by it.
--
-- Taking part: a member took part in a fight when the game counted damage, healing, an interrupt or a dispel
-- for them in it. "14/17": 14 of the 17 fights fought while they were in the group. Time active: the
-- seconds in which their damage, healing or interrupts grew, each gap credited up to R.ACTIVE_GAP
-- (5 s), against the combat time of those fights. Where the numbers were hidden during a fight and
-- readable only after it, the whole fight counts as active for those who took part (run.coarse says
-- how many fights were timed that way).

local _, ns = ...
local A = ns.api
local R = {}
ns.meterRuns = R

R.GAP = 30 * 60       -- seconds away from an instance after which walking back in is a new run
R.KEPT = 5            -- runs kept
R.LOG_KEPT = 60       -- fights of a run kept one by one (older ones are folded into run.old)
R.MEMBERS_MAX = 60    -- members of a run kept (a raid with stand-ins)
R.ACTIVE_GAP = 5      -- seconds of doing nothing still counted as active
R.LIVE_MIN = 2        -- readable reads during a fight needed to time who was active in it
R.LOW = 0.6           -- a member in fewer than this share of the fights is marked
R.SAMPLE = 1          -- seconds between reads in a fight
R.RUN_KIND = { party = true, raid = true, scenario = true }

ns:OnLoad(function(saved)
    saved.meterRuns = saved.meterRuns or {}
    saved.meterRuns.list = saved.meterRuns.list or {}
end)
ns:PerCharacter("meterRuns")   -- your runs are your character's
local function db() return ns.db.meterRuns end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- A name as the run keys it: without the realm ("Thrall-Stormrage" and "Thrall" are one member).
function R.Key(name)
    if type(name) ~= "string" or name == "" then return nil end
    return name:match("^([^%-]+)") or name
end

-- "9m 12s", "45s", "1h 03m".
function R.Clock(secs)
    secs = math.max(0, math.floor((tonumber(secs) or 0) + 0.5))
    if secs >= 3600 then return string.format("%dh %02dm", math.floor(secs / 3600), math.floor(secs % 3600 / 60)) end
    if secs >= 60 then return string.format("%dm %02ds", math.floor(secs / 60), secs % 60) end
    return secs .. "s"
end

-- Is walking into instance `id` at `diff` at `now` still this run?
function R.Same(run, id, diff, now, gap)
    if type(run) ~= "table" or run.ended then return false end
    if run.id ~= id or (run.diff or 0) ~= (diff or 0) then return false end
    return (now - (run.seen or run.start or 0)) < (gap or R.GAP)
end

-- (26.53.56) Has it anything to show? A run with no fight counted (you looked in, or the game hid every fight's numbers)
-- was listed as "Scarlet Monastery, 27 Dec 22:38, 0 fights", and two of them read the same.
function R.Empty(run) return (run.fights or 0) == 0 end
-- Drops the runs with nothing to show but `but` (the one you're in), and the oldest past `kept` of the others.
function R.Tidy(list, but, kept)
    local real = 0
    for n = #list, 1, -1 do
        if list[n] ~= but then
            if not R.Empty(list[n]) then real = real + 1 end
            if R.Empty(list[n]) or real > (kept or R.KEPT) - ((but and not R.Empty(but)) and 1 or 0) then table.remove(list, n) end
        end
    end
end

-- You are inside instance `id`: the run it belongs to (the latest one when R.Same, else a new one;
-- R.Tidy says which others stay). -> run, true when it is new
function R.Enter(list, id, diff, name, now, kept)
    local last = list[#list]
    if R.Same(last, id, diff, now) then
        last.seen = now
        if name and name ~= "" then last.name = name end
        return last, false
    end
    local run = { id = id, diff = diff or 0, name = name or "?", start = now, seen = now,
                  fights = 0, secs = 0, members = {}, log = {} }
    list[#list + 1] = run
    R.Tidy(list, run, kept)
    return run, true
end

function R.NewFight(start)
    return { start = start, members = {}, live = 0 }
end

-- What counts as doing something: damage, healing, interrupts (not damage taken or dying).
function R.Acts(m)
    return (m.d or 0) + (m.h or 0) + (m.i or 0)
end
-- Did they take part? Dispels count too (26.53.83: p, read once a fight is over, so they add no seconds of being active).
function R.Took(m) return R.Acts(m) + (m.p or 0) > 0 end

-- Is this read still the fight before? (Right at a pull the game's count can still show the last
-- fight for a moment: taking it would put that fight's totals into the new one.)
function R.Stale(read, prev)
    if type(read) ~= "table" or type(prev) ~= "table" or not next(prev) then return false end
    local n = 0
    for name, e in pairs(read) do
        local p = prev[name]
        if not p or (p.d or 0) ~= (e.d or 0) or (p.h or 0) ~= (e.h or 0) then return false end
        n = n + 1
    end
    return n > 0
end

-- One read of the game's count into a fight. read: { [name] = { d, h, t, i, x, class, me } }, or nil
-- when the game hid it. live: read during the fight (not the one after it). The game's amounts only
-- grow within a fight, so the biggest seen is kept.
function R.Sample(fight, read, now, live)
    if type(read) ~= "table" then fight.hidden = true; return false end
    if live then fight.live = (fight.live or 0) + 1 end
    for name, e in pairs(read) do
        local m = fight.members[name]
        if not m then
            m = { d = 0, h = 0, t = 0, i = 0, x = 0, active = 0 }
            fight.members[name] = m
        end
        local before = R.Acts(m)
        for _, f in ipairs({ "d", "h", "t", "i", "x", "p" }) do
            local v = tonumber(e[f])
            if v and v > (m[f] or 0) then m[f] = v end
        end
        m.class = e.class or m.class
        m.me = e.me or m.me
        if R.Acts(m) > before then
            m.active = m.active + math.max(0, math.min(now - (m.last or fight.start), R.ACTIVE_GAP))
            m.last = now
        end
    end
    return true
end

-- The run's record of one member, made when first seen (nil past R.MEMBERS_MAX).
function R.Member(run, name, who)
    local m = run.members[name]
    if m then
        if who and who.class and not m.class then m.class = who.class end
        return m
    end
    local n = 0
    for _ in pairs(run.members) do n = n + 1 end
    if n >= R.MEMBERS_MAX then return nil end
    m = { d = 0, h = 0, t = 0, i = 0, x = 0, fights = 0, present = 0, active = 0, time = 0,
          class = who and who.class or nil, me = who and who.me or nil, out = who and who.out or nil }
    run.members[name] = m
    return m
end

-- A finished fight goes into the run. roster: who is in the group now, { [name] = { class, me } }.
-- stop: when it ended (the fight's clock); at: the time of day, for the list of fights.
-- -> "added", "hidden" (the game showed nothing of it) or "empty" (nobody did anything)
function R.Close(run, fight, roster, stop, at)
    local secs = math.max(0, (stop or fight.stop or fight.start) - fight.start)
    local any, acted = false, 0
    for _, m in pairs(fight.members) do
        any = true
        if R.Took(m) then acted = acted + 1 end
    end
    if not any and fight.hidden then
        run.hidden = (run.hidden or 0) + 1
        return "hidden"
    end
    if acted == 0 then return "empty" end
    local coarse = (fight.live or 0) < R.LIVE_MIN
    run.fights = (run.fights or 0) + 1
    run.secs = (run.secs or 0) + secs
    if coarse then run.coarse = (run.coarse or 0) + 1 end
    local names, count = {}, 0
    for name, who in pairs(roster or {}) do names[name] = who; count = count + 1 end
    if count > 1 then run.grouped = true end
    -- (Someone the game counted who isn't in the group now: they left during it, or the game lists
    -- them under another name. Kept, and marked.)
    for name, m in pairs(fight.members) do
        if not names[name] then names[name] = { class = m.class, me = m.me, out = true } end
    end
    local D, H, I = 0, 0, 0
    for name, who in pairs(names) do
        local mr = R.Member(run, name, who)
        if mr then
            mr.present = mr.present + 1
            mr.time = mr.time + secs
            local m = fight.members[name]
            if m then
                mr.d, mr.h, mr.t, mr.i, mr.x = mr.d + m.d, mr.h + m.h, mr.t + m.t, mr.i + m.i, mr.x + m.x
                if m.p then mr.p = (mr.p or 0) + m.p end   -- (none in a run saved before 26.53.83)
                D, H, I = D + m.d, H + m.h, I + m.i
                if R.Took(m) then
                    mr.fights = mr.fights + 1
                    mr.active = mr.active + (coarse and secs or math.min(secs, m.active or 0))
                end
            end
        end
    end
    local log = run.log
    log[#log + 1] = { t = at, s = secs, n = acted, d = D, h = H, i = I }
    while #log > R.LOG_KEPT do
        local o = table.remove(log, 1)
        local old = run.old or { f = 0, s = 0, d = 0, h = 0, i = 0 }
        old.f, old.s, old.d, old.h, old.i = old.f + 1, old.s + o.s, old.d + o.d, old.h + o.h, old.i + o.i
        run.old = old
    end
    return "added"
end

-- The run's damage, healing and interrupts, counted from its members...
function R.Sums(run)
    local d, h, i = 0, 0, 0
    for _, m in pairs(run.members or {}) do d, h, i = d + m.d, h + m.h, i + m.i end
    return d, h, i
end
-- ... and from its fights: the two must agree. -> damage, healing, interrupts, fights, seconds
function R.LogSums(run)
    local o = run.old or {}
    local d, h, i, f, s = o.d or 0, o.h or 0, o.i or 0, o.f or 0, o.s or 0
    for _, e in ipairs(run.log or {}) do d, h, i, f, s = d + e.d, h + e.h, i + e.i, f + 1, s + e.s end
    return d, h, i, f, s
end

-- Which of a member's counts each meter shows.
R.FIELD = { dps = "d", damage = "d", hps = "h", healing = "h", taken = "t", interrupts = "i", dispels = "p", deaths = "x" }
R.RATE = { dps = true, hps = true }
-- A meter's list for a run, the shape of M.ReadDamage's, best first. Totals; for DPS and HPS the
-- total over the combat time of the fights fought while that member was in the group.
function R.Rows(run, key)
    local f = R.FIELD[key]
    local out = {}
    if not (run and f) then return out end
    for name, m in pairs(run.members or {}) do
        local v = m[f] or 0
        if R.RATE[key] then v = (m.time or 0) > 0 and v / m.time or 0 end
        if v > 0 then out[#out + 1] = { name = name, value = v, raw = v, bar = v, class = m.class, me = m.me == true } end
    end
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value > b.value end
        return a.name < b.name
    end)
    return out
end
-- The group's figure for that meter: the sum, or for a rate the sum over the run's combat time.
function R.GroupValue(run, key)
    local f = R.FIELD[key]
    if not (run and f) then return 0 end
    local sum = 0
    for _, m in pairs(run.members or {}) do sum = sum + (m[f] or 0) end
    if R.RATE[key] then return (run.secs or 0) > 0 and sum / run.secs or 0 end
    return sum
end

-- Pure: a member's share of the fights, and of the combat time, 0 to 1.
function R.Share(m)
    local fights = (m.present or 0) > 0 and (m.fights or 0) / m.present or 0
    local active = (m.time or 0) > 0 and math.min(1, (m.active or 0) / m.time) or 0
    return fights, active
end
-- "14 of 17 fights, active 6m 02s of 9m 12s"
function R.PartText(m)
    return string.format("%d of %d fight%s, active %s of %s", m.fights or 0, m.present or 0, (m.present or 0) == 1 and "" or "s",
        R.Clock(m.active), R.Clock(m.time))
end
-- ", 3 dispels" after a member's other counts; "" for a run saved before Flow kept them (none is not known to be none).
function R.DispelText(run, m)
    if not (run and run.p) and (m.p or 0) == 0 then return "" end
    return string.format(", %d dispel%s", m.p or 0, m.p == 1 and "" or "s")
end
-- The "Taking part" list: who was in the fewest of the fights first, so they stand out.
-- { name, value (share of fights), text "14/17  66%" (fights, share of combat time active), low, class, me }
function R.PartRows(run)
    local out = {}
    for name, m in pairs(run and run.members or {}) do
        if (m.present or 0) > 0 then
            local share, active = R.Share(m)
            out[#out + 1] = { name = name, value = share, raw = share, bar = share, barMax = 1, active = active,
                text = string.format("%d/%d  %d%%", m.fights or 0, m.present, math.floor(active * 100 + 0.5)),
                low = share < R.LOW, class = m.class, me = m.me == true }
        end
    end
    table.sort(out, function(a, b)
        if a.value ~= b.value then return a.value < b.value end
        if a.active ~= b.active then return a.active < b.active end
        return a.name < b.name
    end)
    return out
end

-- "Deadmines: 17 fights, 9m 12s in combat"
function R.Title(run)
    if not run then return "no run yet" end
    local s = string.format("%s: %d fight%s, %s in combat", run.name or "?", run.fights or 0, (run.fights or 0) == 1 and "" or "s", R.Clock(run.secs))
    if (run.hidden or 0) > 0 then s = s .. string.format(" (%d more the game hid)", run.hidden) end
    return s
end

-- Did this system message say an instance was reset? fmt: the game's "%s has been reset."
function R.SaysReset(msg, fmt)
    if type(msg) ~= "string" or type(fmt) ~= "string" then return false end
    local tail = fmt:match("%%s(.+)$")
    if not tail or #tail < 4 then return false end
    return msg:sub(-#tail) == tail
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
R.READS = { d = "DamageDone", h = "HealingDone", t = "DamageTaken", i = "Interrupts", x = "Deaths", p = "Dispels" }
R.AFTER = { p = true }   -- read only once a fight is over: nothing more to do while you fight

-- The game's count of this fight: { [name] = { d, h, t, i, x, p, class, me } }; nil when it shows
-- nothing readable (hidden numbers or names). Second value: something was hidden. live: a read during the fight.
function R.Read(live)
    local M = ns.meters
    if not (M and M.ReadDamage) then return nil, false end
    local out, hidden, got = {}, false, false
    for f, kind in pairs(R.READS) do
        local ok, list
        if not (live and R.AFTER[f]) then ok, list = pcall(M.ReadDamage, { kind = kind, field = "totalAmount" }, "fight") end
        if ok and type(list) == "table" then
            got = true
            for _, e in ipairs(list) do
                local name = R.Key(A.Safe(e.name))
                if name and type(e.value) == "number" then
                    local m = out[name]
                    if not m then m = { class = e.class, me = e.me or nil }; out[name] = m end
                    m[f] = e.value
                    if e.me then m.me = true end
                else
                    hidden = true
                end
            end
        end
    end
    if not got or (hidden and not next(out)) then return nil, hidden end
    return out, hidden
end

-- Who is in the group now (no pets): { [name] = { class, me } }.
function R.Roster()
    local M = ns.meters
    local out = {}
    for _, unit in ipairs(M and M._GroupUnits and M._GroupUnits() or { "player" }) do
        if not unit:find("pet", 1, true) then
            local name = R.Key(A.Safe(UnitName(unit)))
            if name then
                local _, class = UnitClass(unit)
                out[name] = { class = A.Safe(class), me = unit == "player" or nil }
            end
        end
    end
    return out
end

-- Where you are: inside an instance that is a run? -> inside, map id, difficulty, name
function R.Where()
    local inside, kind = ns.inside.Where()
    if not (inside and R.RUN_KIND[kind]) then return false end
    local name, diff, id = ns.inside.Info()
    return true, id or name or "?", tonumber(diff) or 0, name or "?"
end

local function clock() return (time and time()) or 0 end
local function now() return (GetTime and GetTime()) or 0 end
local function grouped()
    return ((IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())) and true or false
end

R.cur = nil      -- the run you are inside now
R.fight = nil    -- the fight going on in it
R.prev = nil     -- the last fight's final read (R.Stale)

function R.List()
    local d = db()
    d.list = d.list or {}
    return d.list
end
function R.Latest() local l = R.List(); return l[#l] end
-- The run the meters show: the one picked in the menu while it is kept, else the one you're in, else the latest with a fight.
function R.Shown()
    if R.shown then
        for _, run in ipairs(R.List()) do if run == R.shown then return run end end
        R.shown = nil
    end
    if R.cur then return R.cur end
    local list = R.List()
    for n = #list, 1, -1 do if not R.Empty(list[n]) then return list[n] end end
    return list[#list]
end
function R.Show(run) R.shown = run; if ns.meters then pcall(ns.meters.Update) end end

-- The latest run is over: walking back in starts another.
function R.End(why)
    local run = R.Latest()
    if not run or run.ended then return false end
    run.ended = true
    if R.cur == run then R.cur = nil end
    ns:Log("meters", string.format("run over (%s): %s", why or "?", R.Title(run)))
    return true
end

-- Looks where you are. groupToo: also end the run when you are outside and no longer in its group
-- (not asked right after a loading screen, when the game hasn't said who is in the group yet).
function R.Check(groupToo)
    local inside, id, diff, name = R.Where()
    if inside then
        local run, new = R.Enter(R.List(), id, diff, name, clock())
        if R.cur ~= run then
            R.cur = run
            if new and ns.meters.Counts("dispels") then run.p = true end   -- (this run counts dispels from its first fight)
            ns:Log("meters", string.format("%s: %s", new and "a new run" or "the same run again", R.Title(run)))
        end
        return run
    end
    if R.cur then
        R.cur.seen = clock()
        R.cur = nil
    end
    R.fight = nil
    local last = R.Latest()
    if groupToo and last and not last.ended and last.grouped and not grouped() then R.End("you left the group") end
    R.Tidy(R.List())   -- (looked in and nothing fought: walking back in begins it anew)
    return nil
end

-- A fight ends: one last read, then it goes into the run.
function R.Finish(fight, read)
    if R.fight == fight then R.fight = nil end
    local run = R.cur
    if not (run and fight) or fight.done then return end
    fight.done = true
    if read then
        local r = R.Read()
        R.Sample(fight, r, fight.stop or now(), false)
        if r then R.prev = r end
    end
    local how = R.Close(run, fight, R.Roster(), fight.stop or now(), clock())
    run.seen = clock()
    if how == "added" then
        R.Tidy(R.List(), run)
        local e = run.log[#run.log]
        ns:Log("meters", string.format("run fight %d: %s, %d took part, damage %d, healing %d, interrupts %d", run.fights, R.Clock(e.s), e.n, e.d, e.h, e.i))
    end
    if ns.meters then pcall(ns.meters.Update) end
end

ns:On("PLAYER_REGEN_DISABLED", function()
    if not R.cur then return end
    if R.fight then R.Finish(R.fight, false) end   -- (its last read never came: the game's count is the new fight's now)
    R.fight = R.NewFight(now())
end)
ns:On("PLAYER_REGEN_ENABLED", function()
    local fight = R.fight
    if not fight then return end
    fight.stop = now()
    local r = R.Read()
    if not R.Stale(r, R.prev) then
        R.Sample(fight, r, fight.stop, false)
        if r then R.prev = r end   -- (kept now: the read a moment later may never come)
    end
    -- (A moment later the game has the whole fight: the meters' own log line waits the same.)
    if C_Timer then
        C_Timer.After(1.5, function()
            if R.fight ~= fight then return end
            R.Finish(fight, not (InCombatLockdown and InCombatLockdown()))
        end)
    else
        R.Finish(fight, false)
    end
end)

local acc, seenAcc = 0, 0
local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function(_, dt)
    if not R.cur then return end
    acc, seenAcc = acc + dt, seenAcc + dt
    if seenAcc >= 30 then seenAcc = 0; R.cur.seen = clock() end
    if acc < R.SAMPLE then return end
    acc = 0
    local fight = R.fight
    if not fight or fight.stop then return end
    local ok, r = pcall(R.Read, true)
    if ok and not R.Stale(r, R.prev) then R.Sample(fight, r, now(), true) end
end)

local enteredAt = 0
ns:On("PLAYER_ENTERING_WORLD", function()
    enteredAt = now()
    pcall(R.Check, false)
    if C_Timer then C_Timer.After(15, function() pcall(R.Check, true) end) end
end)
ns:On("ZONE_CHANGED_NEW_AREA", function() pcall(R.Check, false) end)
ns:On("GROUP_ROSTER_UPDATE", function() pcall(R.Check, now() - enteredAt > 15) end)
ns:On("CHAT_MSG_SYSTEM", function(msg)
    if R.cur then return end   -- (a reset happens from outside)
    if R.SaysReset(A.Safe(msg), _G.INSTANCE_RESET_SUCCESS) then R.End("the instance was reset") end
end)

-------------------------------------------------------------------------------
-- The diagnostics, /flow meters runs, the menu
-------------------------------------------------------------------------------
function R.MemberLine(name, m)
    return string.format("%s%s (%s)%s: %s; damage %d, healing %d, interrupts %d, taken %d, deaths %d%s",
        m.me and "*" or "", name, tostring(m.class or "?"), m.out and " (not in the group at the time)" or "", R.PartText(m),
        m.d or 0, m.h or 0, m.i or 0, m.t or 0, m.x or 0, m.p and string.format(", dispels %d", m.p) or "")
end
function R.Lines()
    local list = R.List()
    local inside, _, _, name = R.Where()
    local out = { string.format("meter runs: %d kept (of %d; the same instance within %d min is one run); now: %s%s", #list, R.KEPT, R.GAP / 60,
        inside and ("inside " .. tostring(name)) or "not in an instance", R.fight and ", a fight going on" or "") }
    for n = #list, 1, -1 do
        local run = list[n]
        out[#out + 1] = string.format("  run %d%s: %s; started %s, last inside %s%s%s", n, run == R.cur and " (this one)" or "", R.Title(run),
            date and date("%m-%d %H:%M", run.start or 0) or "?", date and date("%H:%M", run.seen or 0) or "?",
            run.ended and ", over" or "", (run.coarse or 0) > 0 and string.format("; %d fight(s) timed whole (numbers hidden during them)", run.coarse) or "")
        if n >= #list - 1 then   -- (members of the two latest)
            local names = {}
            for who in pairs(run.members or {}) do names[#names + 1] = who end
            table.sort(names)
            for _, who in ipairs(names) do out[#out + 1] = "    " .. R.MemberLine(who, run.members[who]) end
            local d, h, i = R.Sums(run)
            local ld, lh, li, lf = R.LogSums(run)
            out[#out + 1] = string.format("    sums: members %d / %d / %d (damage / healing / interrupts), fights %d / %d / %d over %d fights: %s",
                d, h, i, ld, lh, li, lf, (d == ld and h == lh and i == li and lf == (run.fights or 0)) and "they agree" or "THEY DIFFER")
        end
    end
    return out
end

-- The menu's lines for the kept runs (Meters.lua M.ContextItems): which one the meters show.
function R.MenuItems()
    local items, list, said = {}, {}, {}
    for _, run in ipairs(R.List()) do
        if not R.Empty(run) then
            -- (Two begun in one minute, after a reset: the second is "(2)".)
            local name, at = run.name or "?", date and date("%d %b %H:%M", run.start or 0) or "?"
            local n = (said[name .. at] or 0) + 1
            said[name .. at] = n
            list[#list + 1] = { run = run, text = string.format("%s%s, %s, %d fight%s", name, n > 1 and (" (" .. n .. ")") or "", at, run.fights, run.fights == 1 and "" or "s") }
        end
    end
    if #list == 0 then return items end
    items[#items + 1] = { title = true, text = "Runs |cff999999(which one \"This run\" shows)|r" }
    for n = #list, 1, -1 do
        local run = list[n].run
        items[#items + 1] = { radio = true, stay = true, run = run, text = list[n].text,
            checked = R.Shown() == run, refresh = function(it) it.checked = R.Shown() == run end,
            func = function() R.Show(run); if ns.meters then ns.meters.SetSpan("run") end end }
    end
    items[#items + 1] = { text = "Start a new run now", tip = "Ends the latest run: the next fight in an instance begins a new one.",
        func = function() R.End("you asked"); pcall(R.Check, false); if ns.meters then pcall(ns.meters.Update) end end }
    return items
end
