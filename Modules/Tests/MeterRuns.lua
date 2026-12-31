-- Self-tests for Flow Meters' whole run (0.35.937, Modules/MeterRuns.lua): one stay in a dungeon or raid,
-- its fights added up, and who took part in how many of them.
-- "Maybe they have a high DPS, but they're not participating in a lot of fights. That's a problem."
-- Same harness as Modules/Tests.lua. The pure parts work on tables made here; nothing saved is touched
-- but the meters' "counting" choice, which is put back.

local _, ns = ...

ns:Register("test", "meter runs: a run begins, goes on after a step outside, and ends", function(t)
    local R = ns.meterRuns
    local list = {}
    local a, new = R.Enter(list, 36, 1, "Deadmines", 1000)
    t:ok(new and #list == 1 and a.name == "Deadmines", "walking in begins a run")
    a.fights = 1
    local b, new2 = R.Enter(list, 36, 1, "Deadmines", 1000 + 600)
    t:ok(b == a and not new2, "back in 10 minutes later (a death, a reload, a step outside): the same run")
    t:eq(a.seen, 1600, "and it was last seen then")
    t:ok(R.Same(a, 36, 1, 1600 + R.GAP - 1), "just under the gap: still the same")
    t:ok(not R.Same(a, 36, 1, 1600 + R.GAP), "the gap or longer away: not the same")
    t:ok(not R.Same(a, 36, 2, 1700), "another difficulty: not the same")
    t:ok(not R.Same(a, 48, 1, 1700), "another instance: not the same")
    local c, new3 = R.Enter(list, 48, 1, "Blackfathom Deeps", 1700)
    t:ok(new3 and c ~= a and #list == 2, "another instance: a new run, the old one kept")
    c.fights = 1
    local d, new4 = R.Enter(list, 36, 1, "Deadmines", 1800)
    t:ok(new4 and d ~= a, "back to the first after another: a new run (only the latest goes on)")
    d.ended = true
    local e, new5 = R.Enter(list, 36, 1, "Deadmines", 1810)
    t:ok(new5 and e ~= d, "a run that was ended (a reset, leaving the group) doesn't go on")
    -- The size bound.
    for i = 1, R.KEPT + 4 do
        local run = R.Enter(list, 1000 + i, 1, "Run " .. i, 5000 + i)
        run.fights = 1
        R.Tidy(list, run)   -- (as when its first fight goes in)
    end
    t:eq(#list, R.KEPT, "only the last few runs are kept")
    t:eq(list[#list].name, "Run " .. (R.KEPT + 4), "the newest last")
    t:ok(R.SaysReset("Deadmines has been reset.", "%s has been reset."), "the game's reset message is known")
    t:ok(not R.SaysReset("You have been reset.", nil) and not R.SaysReset("Welcome!", "%s has been reset."), "other messages aren't")
    t:eq(R.Key("Thrall-Stormrage"), "Thrall", "a name is kept without its realm")
    t:eq(R.Key(nil), nil, "a hidden name: none")
    t:eq(R.Clock(552), "9m 12s", "time in words")
end)

ns:Register("test", "meter runs: one with no fights isn't kept or listed, and two begun in one minute are told apart", function(t)
    local R = ns.meterRuns
    local list = {}
    for i = 1, R.KEPT do R.Enter(list, i, 1, "Run " .. i, 1000 * i).fights = 2 end
    local empty = R.Enter(list, 77, 1, "Looked in", 90000)
    t:eq(#list, R.KEPT + 1, "looking in drops none of the runs you fought in")
    t:ok(R.Enter(list, 77, 1, "Looked in", 90060) == empty, "it's the one you're in for as long as you are")
    R.Enter(list, 78, 1, "Another", 90100)
    for _, run in ipairs(list) do t:ok(run ~= empty, "the next one takes its place") end
    R.Tidy(list)
    t:eq(#list, R.KEPT, "outside: only those with fights")
    -- The menu, on runs of our own. (An old save has empty ones.)
    local at = 1700000000
    local function run(name, start, fights) return { id = 1, diff = 1, name = name, start = start, seen = start, fights = fights, secs = 0, members = {}, log = {} } end
    local rows, latest, bare
    ns.tests.With(R, "shown", nil, function() ns.tests.With(R, "cur", nil, function()
        local mine = { run("Old Mill", at, 3), run("Old Mill", at, 0), run("Old Mill", at + 1, 3), run("Old Mill", at + 1, 0) }
        ns.tests.With(R, "List", function() return mine end, function() rows, latest = R.MenuItems(), R.Shown() end)
        t:ok(latest == mine[3], "shown by itself: the latest with a fight")
        ns.tests.With(R, "List", function() return { mine[2] } end, function() bare = R.MenuItems() end)
    end) end)
    local said = {}
    for _, it in ipairs(rows) do if it.run then said[#said + 1] = it.text end end
    t:eq(#said, 2, "the two with fights")
    t:ok(said[1]:find("^Old Mill %(2%), .*, 3 fights$") ~= nil, "the later one: " .. tostring(said[1]))
    t:ok(said[2] and said[2]:find("^Old Mill, .*, 3 fights$") ~= nil, "the first: " .. tostring(said[2]))
    t:eq(#bare, 0, "only empty ones: no heading over nothing")
end)

-- A fight of `secs` seconds with a read each second: acts = { [name] = { d per second, h per second, from, to } }.
local function fight(R, start, secs, acts)
    local f = R.NewFight(start)
    for s = 1, secs do
        local read = {}
        for name, a in pairs(acts) do
            local from, to = a[3] or 1, a[4] or secs
            local n = math.max(0, math.min(s, to) - from + 1)
            read[name] = { d = (a[1] or 0) * n, h = (a[2] or 0) * n, t = 0, i = (a[5] and s >= a[5]) and 1 or 0, x = 0 }
        end
        R.Sample(f, read, start + s, true)
    end
    return f
end

ns:Register("test", "meter runs: a run's totals are the sum of its fights; taking part is counted per member", function(t)
    local R = ns.meterRuns
    local run = R.Enter({}, 36, 1, "Deadmines", 1000)
    local roster = { Tank = { class = "WARRIOR" }, Healer = { class = "PRIEST" }, Burst = { class = "MAGE" }, Me = { class = "DRUID", me = true } }
    -- Ten fights of 20 s. Tank, Healer and Me are in all; Burst hits hard, in three of them.
    for n = 1, 10 do
        local acts = { Tank = { 50, 0 }, Healer = { 0, 40 }, Me = { 80, 0, 1, 20, n == 2 and 5 or nil } }
        if n <= 3 then acts.Burst = { 400, 0, 1, 10 } end
        t:eq(R.Close(run, fight(R, 100 * n, 20, acts), roster, 100 * n + 20, 2000 + n), "added", "fight " .. n .. " goes in")
    end
    t:eq(run.fights, 10, "ten fights")
    t:eq(run.secs, 200, "200 s in combat")
    local d, h, i = R.Sums(run)
    local ld, lh, li, lf, ls = R.LogSums(run)
    t:ok(d == ld and h == lh and i == li, "members' totals and the fights' totals are the same")
    t:ok(lf == 10 and ls == 200, "and so are the fights and their time")
    t:eq(d, 10 * 20 * 50 + 10 * 20 * 80 + 3 * 10 * 400, "the damage is every fight's damage")
    t:eq(run.members.Me.i, 1, "an interrupt is counted")
    local b, me = run.members.Burst, run.members.Me
    t:ok(b.fights == 3 and b.present == 10, "the one who joined three fights: 3 of 10")
    t:ok(me.fights == 10 and me.present == 10, "you: 10 of 10")
    t:near(b.active, 30, 0.5, "active while their numbers grew: 10 s in each of three fights")
    t:near(me.active, 200, 0.5, "active the whole time")
    t:ok(R.PartText(b):find("^3 of 10 fights, active 30s of 3m 20s"), "in words: " .. R.PartText(b))
    -- High damage per second in a fight, few fights: they stand out.
    local rows = R.PartRows(run)
    t:eq(rows[1].name, "Burst", "who took part least is first")
    t:ok(rows[1].low and rows[1].text == "3/10  15%", "marked, with fights and share of time active: " .. tostring(rows[1].text))
    t:ok(not rows[#rows].low, "someone in every fight isn't marked")
    local dmg = R.Rows(run, "damage")
    t:eq(dmg[1].name, "Me", "total damage: you did the most over the run")
    t:eq(dmg[1].value, 16000, "your total")
    t:eq(R.GroupValue(run, "damage"), d, "the group's row is the sum")
    t:near(R.GroupValue(run, "dps"), d / 200, 0.01, "the run's rate: over its time in combat")
    t:eq(R.Rows(run, "healing")[1].name, "Healer", "healing is a list of its own")
    t:eq(#R.Rows(run, "interrupts"), 1, "interrupts: only who made one")
    -- Someone who joins late is judged by the fights fought while they were there.
    roster.Late = { class = "ROGUE" }
    R.Close(run, fight(R, 2000, 20, { Tank = { 50, 0 }, Late = { 90, 0 } }), roster, 2020, 2100)
    t:ok(run.members.Late.fights == 1 and run.members.Late.present == 1, "a late joiner: 1 of 1")
    t:eq(run.members.Healer.present, 11, "the others: one more fight they were there for")
    t:eq(run.members.Healer.fights, 10, "which the healer did nothing in")
end)

ns:Register("test", "meter runs: hidden numbers, empty fights, a stale read, the size bounds", function(t)
    local R = ns.meterRuns
    local run = R.Enter({}, 36, 1, "Deadmines", 1000)
    local roster = { Me = { class = "DRUID", me = true }, Tank = { class = "WARRIOR" } }
    -- A fight the game hid all through: counted apart, nobody judged by it.
    local f = R.NewFight(10)
    R.Sample(f, nil, 11, true); R.Sample(f, nil, 30, false)
    t:eq(R.Close(run, f, roster, 30, 1), "hidden", "a fight with nothing readable")
    t:ok(run.hidden == 1 and run.fights == 0 and next(run.members) == nil, "is counted apart")
    t:ok(R.Title(run):find("1 more the game hid", 1, true), "and said: " .. R.Title(run))
    -- A fight nobody did anything in isn't a fight.
    f = R.NewFight(40)
    R.Sample(f, { Me = { d = 0, h = 0, t = 30, i = 0, x = 0 } }, 41, true)
    t:eq(R.Close(run, f, roster, 45, 2), "empty", "only damage taken: not counted")
    t:eq(run.fights, 0, "no fight added")
    -- Hidden during the fight, readable after it: the whole fight counts as active.
    f = R.NewFight(100)
    R.Sample(f, nil, 101, true)
    R.Sample(f, { Me = { d = 900, h = 0, t = 0, i = 0, x = 0 } }, 130, false)
    t:eq(R.Close(run, f, roster, 130, 3), "added", "read after the fight")
    t:ok(run.coarse == 1 and run.members.Me.active == 30, "timed by the whole fight, and counted as such")
    t:ok(run.members.Tank.present == 1 and run.members.Tank.fights == 0, "who was there and did nothing: 0 of 1")
    -- The game's count still showing the fight before isn't taken for the new one.
    local prev = { Me = { d = 900, h = 0 }, Tank = { d = 10, h = 0 } }
    t:ok(R.Stale({ Me = { d = 900, h = 0 }, Tank = { d = 10, h = 0 } }, prev), "the same numbers as the last fight: stale")
    t:ok(not R.Stale({ Me = { d = 40, h = 0 } }, prev), "new numbers: this fight")
    t:ok(not R.Stale({ Me = { d = 900, h = 0 } }, nil) and not R.Stale({}, prev), "nothing to compare: not stale")
    -- The biggest amount seen is kept (a later, smaller read doesn't take any away).
    f = R.NewFight(200)
    R.Sample(f, { Me = { d = 500, h = 0, t = 0, i = 0, x = 0 } }, 201, true)
    R.Sample(f, { Me = { d = 200, h = 0, t = 0, i = 0, x = 0 } }, 202, true)
    t:eq(f.members.Me.d, 500, "amounts only grow within a fight")
    -- Someone the game counted who isn't in the group any more is kept, and marked.
    f = R.NewFight(300)
    R.Sample(f, { Gone = { d = 70, h = 0, t = 0, i = 0, x = 0 } }, 301, true); R.Sample(f, { Gone = { d = 90, h = 0, t = 0, i = 0, x = 0 } }, 302, true)
    R.Close(run, f, roster, 310, 4)
    t:ok(run.members.Gone and run.members.Gone.out and run.members.Gone.d == 90, "counted, marked as not in the group")
    -- Bounds: the fights kept one by one, and the members.
    local big = R.Enter({}, 1, 1, "Long", 1)
    for n = 1, R.LOG_KEPT + 15 do
        local g = R.NewFight(n * 10)
        R.Sample(g, { Me = { d = n, h = 1, t = 0, i = 0, x = 0 } }, n * 10 + 1, true)
        R.Close(big, g, { Me = { me = true } }, n * 10 + 5, n)
    end
    t:eq(#big.log, R.LOG_KEPT, "the list of fights is bounded")
    t:eq(big.fights, R.LOG_KEPT + 15, "the count of fights isn't")
    local d, h = R.Sums(big)
    local ld, lh, _, lf = R.LogSums(big)
    t:ok(d == ld and h == lh and lf == big.fights, "the totals still agree once older fights are folded together")
    local crowd = R.Enter({}, 2, 1, "Crowd", 1)
    local g, who = R.NewFight(0), {}
    for n = 1, R.MEMBERS_MAX + 10 do who["P" .. n] = { d = 5, h = 0, t = 0, i = 0, x = 0 } end
    R.Sample(g, who, 1, true); R.Sample(g, who, 2, true)
    R.Close(crowd, g, {}, 10, 1)
    local count = 0
    for _ in pairs(crowd.members) do count = count + 1 end
    t:eq(count, R.MEMBERS_MAX, "the members of a run are bounded")
    local cd = R.Sums(crowd)
    t:eq(cd, (R.LogSums(crowd)), "and the fights' total counts only those kept")
    t:ok(pcall(R.Lines) and type(R.Lines()[1]) == "string", "the diagnostics lines are made")
    t:ok(pcall(R.Read) and pcall(R.Roster) and pcall(R.Where), "reading the game's count, the group and the place runs")
end)

ns:Register("test", "click: Flow Meters' Fight / All / Run switch, and the run's lists", function(t)
    local M, R = ns.meters, ns.meterRuns
    local c = ns.db.meters
    local was = { span = c.span, always = c.always, off = c.off }
    local shownWas, curWas = R.shown, R.cur
    t:ok(M.StripShown("run", false) and M.StripShown("fight", true), "the switch shows inside an instance, or while a run is shown")
    t:ok(not M.StripShown("fight", false) and not M.StripShown("all", false), "and not otherwise: nothing changes outside an instance")
    t:eq(M.SpanKey("run"), "run", "this run is a choice of its own")
    -- A run of our own to show (never saved: R.shown is only for this session, and R.Shown wants it kept).
    local run = R.Enter({}, 36, 1, "Deadmines", 1000)
    for n = 1, 4 do
        local f = R.NewFight(n * 100)
        local read = { Me = { d = 100 * n, h = 0, t = 0, i = 0, x = 0, me = true }, Tank = { d = 50, h = 0, t = 0, i = 0, x = 0 } }
        if n == 1 then read.Burst = { d = 5000, h = 0, t = 0, i = 0, x = 0 } end
        R.Sample(f, read, n * 100 + 1, true); R.Sample(f, read, n * 100 + 2, true)
        R.Close(run, f, { Me = { me = true, class = "DRUID" }, Tank = { class = "WARRIOR" }, Burst = { class = "MAGE" } }, n * 100 + 20, n)
    end
    local list = R.List()
    list[#list + 1] = run
    R.shown, R.cur = run, run   -- (as if inside it: the switch stays up on Fight and All too)
    local ok, err = pcall(function()
        c.always, c.off = true, nil
        M.SetSpan("run")
        local f = M._Frame()
        t:ok(f ~= nil and f:IsShown() and f.strip ~= nil and f.strip:IsShown(), "the switch is above the meters")
        t:eq(#f.strip.buttons, 3, "Fight, All and Run")
        -- (0.35.993) Taking part: off at first, no list of its own; on, "(1/4)" after the names.
        local partWas = c.takingPart
        c.takingPart = nil
        pcall(M.Update)
        t:ok(f.part == nil, "Taking part is off at first: no column, nothing after the names")
        local partItem
        for _, it in ipairs(M.ContextItems()) do if it.part then partItem = it end end
        t:ok(partItem ~= nil and not partItem.checked, "the right-click has Taking part, unticked")
        t:ok(partItem ~= nil and pcall(partItem.func) and M.PartOn(), "a click on it turns it on")
        t:ok(f.part ~= nil and f.part:IsShown(), "the run's lists show it")
        local burst
        for _, r in ipairs(f.part.rows) do
            local txt = r.said   -- (as Flow wrote it: the font string itself may hand back a hidden value)
            if type(txt) == "string" and txt:find("^Burst") then burst = txt end
        end
        t:eq(burst, "Burst (1/4)", "in the name: in 1 of the 4 fights")
        for n = #M.Meters() + 1, #f.lists do t:ok(not f.lists[n]:IsShown(), "no extra list shown") end
        t:ok(f.part.headHit:IsMouseEnabled(), "its heading has a tooltip")
        local okTip = pcall(f.part.headHit:GetScript("OnEnter"), f.part.headHit)
        t:ok(okTip and GameTooltip:IsShown(), "which opens")
        pcall(f.part.headHit:GetScript("OnLeave"), f.part.headHit)
        t:ok(pcall(partItem.func) and not M.PartOn() and f.part == nil, "a second click turns it off")
        c.takingPart = partWas
        t:eq(M.state.span, "run", "the lists count the run")
        -- A click on each, the way a click would.
        for _, b in ipairs(f.strip.buttons) do
            local okC = pcall(b:GetScript("OnClick"), b, "LeftButton")
            t:ok(okC and M.SpanKey(c.span) == b.span, "a click on " .. b.label:GetText() .. " picks it")
            t:ok(b.on, "and it's the one lit")
            t:ok(pcall(b:GetScript("OnEnter"), b) and pcall(b:GetScript("OnLeave"), b), "its tooltip opens")
        end
        t:ok(M.SpanKey(c.span) == "run", "Run was the last")
        local okF = pcall(f.strip.buttons[1]:GetScript("OnClick"), f.strip.buttons[1], "LeftButton")
        local partGone = true
        for _, l in ipairs(f.lists) do if l.key == "part" and l:IsShown() then partGone = false end end
        t:ok(okF and partGone, "Fight: the Taking part list goes")
        -- The menu has the same choice, and the kept runs.
        local seen, runItem = 0, nil
        for _, it in ipairs(M.ContextItems()) do
            if it.span then seen = seen + 1 end
            if it.span == "run" then t:ok(pcall(it.func) and M.SpanKey(c.span) == "run", "the menu's This run picks it") end
            if it.run == run then runItem = it end
        end
        t:eq(seen, 3, "the menu's Counting has all three")
        t:ok(runItem ~= nil and pcall(runItem.func) and R.Shown() == run, "the menu lists the kept runs; a click shows one")
        M.SetSpan("run")
        t:ok(pcall(f:GetScript("OnEnter"), f) and pcall(f:GetScript("OnLeave"), f), "the meters' tooltip says the run")
    end)
    t:ok(ok, "the run view draws: " .. tostring(err))
    for n = #list, 1, -1 do if list[n] == run then table.remove(list, n) end end
    R.shown, R.cur = shownWas, curWas
    c.span, c.always, c.off = was.span, was.always, was.off
    pcall(M.Update)
end)

-- 26.53.83: "a section for decurses and poison cleanses and whatever else ... just to see if the people in the raid
-- are actually taking care of the decurses, depoisons".
-- A game's meter of our own (stood in for ns.meters.Game): two people's dispels, spell by spell. hidden: as in a fight.
local function dispelGame(hidden)
    local cast = { A = { { spellID = 1152, totalAmount = 5 }, { spellID = 4987, totalAmount = 2 } }, B = { { spellID = 2782, totalAmount = 9 } } }
    return { GetCombatSessionFromType = function(_, kind)
                if kind ~= 6 then return { combatSources = {}, totalAmount = 0 } end
                return { totalAmount = 16, combatSources = {
                    { name = "Paladin", sourceGUID = "A", totalAmount = not hidden and 7 or nil, classFilename = "PALADIN", isLocalPlayer = false },
                    { name = "Druid", sourceGUID = "B", totalAmount = not hidden and 9 or nil, classFilename = "DRUID", isLocalPlayer = true } } }
            end,
            GetCombatSessionSourceFromType = function(_, _, guid) return { combatSpells = cast[guid] } end },
        { DamageDone = 0, Interrupts = 5, Dispels = 6 }
end
local function standIn(fn, hidden, kinds)
    local M, With = ns.meters, ns.tests.With
    local game, all = dispelGame(hidden)
    With(M, "Game", function() return game, kinds or all end, function()
        With(M, "SessionType", function() return 1 end, function()
            With(ns.api, "SpellInfo", function(id) return ({ [1152] = "Purify", [4987] = "Cleanse", [2782] = "Remove Curse" })[id] end, fn)
        end)
    end)
end

ns:Register("test", "meters: dispels are counted a person, with what, and a client without them says so", function(t)
    local M = ns.meters
    local mode = M.MODES.dispels
    t:eq(mode.kind, "Dispels", "the game's own count of them")
    t:eq(mode.empty, "no dispels yet", "nobody yet: said so")
    t:eq(table.concat(M.MetersOf(nil, nil), ","), "threat,dps", "nobody's meters change by themselves")
    t:eq(table.concat(M.MetersOf({ "deaths", "dispels", "interrupts" }), ","), "interrupts,dispels,deaths", "ticked: beside Interrupts and Deaths")
    standIn(function()
        t:ok(M.Counts("dispels"), "this client counts them")
        local list, _, readable = M.ReadDamage(mode, "fight")
        t:ok(list and #list == 2 and readable, "two people")
        if not (list and list[2]) then return end
        local rows = M.DamageRows(M.Sort(list), 3, 16, nil)
        t:ok(rows[1].group and rows[1].value == 16 and rows[2].name == "Druid" and rows[2].value == 9 and rows[3].name == "Paladin", "the group, then who did the most")
        t:eq(M.SpellsText(M.ReadSpells(mode, list[1], "fight")), "Purify 5, Cleanse 2", "with what, the most first")
        t:eq(M.SpellsText({ { name = "Purify", n = 5 }, { name = "Cleanse", n = 2 }, { name = "Purge", n = 1 } }, 1), "Purify 5, and 3 more", "a long list is cut")
        ns.tests.With(ns.db.meters, "span", nil, function()
            t:eq(table.concat(M.DispelLines(), "; "), "Druid: Remove Curse 9; Paladin: Purify 5, Cleanse 2", "the tooltip's lines")
        end)
        ns.tests.With(ns.db.meters, "span", "run", function() t:eq(#M.DispelLines(), 0, "a run: its own lines have the numbers") end)
    end)
    standIn(function()
        local list, _, readable = M.ReadDamage(mode, "fight")
        t:ok(list and #list == 2 and not readable, "hidden in a fight: the people, no numbers")
        ns.tests.With(ns.db.meters, "span", nil, function()
            local lines = M.DispelLines()
            t:ok(#lines == 1 and lines[1]:find("after the fight", 1, true), "and the tooltip says when")
        end)
    end, true)
    standIn(function()
        t:ok(not M.Counts("dispels"), "a client that doesn't count them")
        local list, _, _, why = M.ReadDamage(mode, "fight")
        t:ok(list == nil and type(why) == "string", "no list, but a reason: " .. tostring(why))
        t:eq(#M.DispelLines(), 0, "and nothing in the tooltip")
    end, false, { DamageDone = 0 })
end)

ns:Register("test", "meter runs: dispels add up over a run, and a run saved before them still reads", function(t)
    local R = ns.meterRuns
    local run = R.Enter({}, 36, 1, "Deadmines", 1000)
    run.p = true   -- (as R.Check does on a client that counts them)
    local roster = { Priest = { class = "PRIEST" }, Tank = { class = "WARRIOR" } }
    for n = 1, 2 do
        local f = R.NewFight(n * 100)
        R.Sample(f, { Tank = { d = 50, h = 0, t = 0, i = 0, x = 0 } }, n * 100 + 1, true)
        R.Sample(f, { Tank = { d = 90, h = 0, t = 0, i = 0, x = 0 }, Priest = { p = 2 } }, n * 100 + 9, false)
        t:eq(R.Close(run, f, roster, n * 100 + 10, n), "added", "fight " .. n)
    end
    local priest = run.members.Priest
    t:eq(priest.p, 4, "two in each of two fights")
    t:eq(priest.fights, 2, "someone who only took curses off took part")
    local rows = R.Rows(run, "dispels")
    t:ok(#rows == 1 and rows[1].name == "Priest" and R.GroupValue(run, "dispels") == 4, "the run's list, and the group's")
    t:eq(R.DispelText(run, priest), ", 4 dispels", "after their other counts")
    t:eq(R.DispelText(run, run.members.Tank), ", 0 dispels", "none is said too")
    t:ok(R.MemberLine("Priest", priest):find("dispels 4", 1, true) ~= nil, "in the diagnostics")
    -- Saved before: no p anywhere.
    local old = { id = 1, name = "Old", fights = 1, secs = 10, log = {}, members = { Tank = { d = 5, h = 0, t = 0, i = 1, x = 0, fights = 1, present = 1, active = 5, time = 10 } } }
    t:eq(#R.Rows(old, "dispels"), 0, "an old run: no rows")
    t:eq(R.GroupValue(old, "dispels"), 0, "and no error")
    t:eq(R.DispelText(old, old.members.Tank), "", "it doesn't claim there were none")
    t:ok(pcall(R.MemberLine, "Tank", old.members.Tank), "its line is made")
    -- During a fight they aren't asked for: only once it's over.
    local asked = {}
    ns.tests.With(ns.meters, "ReadDamage", function(mode) asked[mode.kind] = (asked[mode.kind] or 0) + 1; return {} end, function()
        R.Read(true)
        t:ok(asked.Interrupts == 1 and asked.Dispels == nil, "in a fight: no more reading than before")
        R.Read()
        t:eq(asked.Dispels, 1, "after it: once")
    end)
end)

ns:Register("test", "click: the meters' menu has Dispels, findable by curses and poisons, and a click puts it up", function(t)
    local M, c = ns.meters, ns.db.meters
    local function item() for _, it in ipairs(M.ContextItems()) do if it.meter == "dispels" then return it end end end
    ns.tests.With(c, "meters", { "threat", "dps" }, function() ns.tests.With(c, "always", true, function() ns.tests.With(c, "off", nil, function() ns.tests.With(c, "span", nil, function()
        local it = item()
        t:ok(it ~= nil and not it.checked, "in the menu, unticked")
        if not it then return end
        t:ok(it.text:find("curses, poisons, diseases, magic", 1, true) ~= nil and type(it.tip) == "string", "it names what a dispel is")
        t:runs("a click on it", it.func)
        it.refresh(it)
        t:ok(M.Has("dispels") and it.checked, "ticked")
        standIn(function()
            t:runs("the meters draw", M.Update)
            local f, l = M._Frame(), nil
            for _, x in ipairs(f and f.lists or {}) do if x.key == "dispels" and x:IsShown() then l = x end end
            t:ok(l ~= nil and l.rows[2] ~= nil and l.rows[2].said == "Druid", "its own list, who did the most first")
            if f then
                t:runs("pointing at the meters", f:GetScript("OnEnter"), f)
                t:runs("and away", f:GetScript("OnLeave"), f)
            end
        end)
        t:runs("a second click", it.func)
        t:ok(not M.Has("dispels") and table.concat(M.Meters(), ",") == "threat,dps", "off again, the others as they were")
    end) end) end) end)
    pcall(M.Update)
end)
