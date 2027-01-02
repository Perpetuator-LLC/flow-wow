-------------------------------------------------------------------------------
-- Flow - Quests/LeanLog.lua
-- A lean quest log: finish what you have before taking more, one dungeon at a time.
--
-- "I have too many quests, we are pegging it out. How do we keep it leaner? I feel like it is because of the dungeons
-- I started I have many going, perhaps we should prioritize finishing the ones we start so they are done and clear?"
-- 36 of 40 quests, three dungeons ticked, each with quests still to fetch, and the only rule was that a full log (no
-- slot left) stops new ones. Three rules now, all here; everything else asks:
--
--   1. Finish before starting. The log nearly full (LL.STOP slots free of 40, or fewer): no new quest is a step, and Flow
--      accepts none by itself. Hand-ins and the quests you have go on. Room again (LL.START free): they come back. The
--      gap between the two numbers keeps the route from turning as single quests come and go.
--      Still taken: the next part of a chain you're doing, a class quest, one you put on the route yourself, one for the
--      dungeon run that's next, one a quest in your log can't be finished without, one handed in to who gives it with
--      nothing to do, and one you were already walking to.
--   2. One dungeon at a time. Of the runs you ticked, one is next (LL.Next): only its quests, and those that open them,
--      are fetched. The others stay ticked and wait their turn; what you hold for them stays on the route. Next is the
--      one nearest to ready, and it stays next until it's done or you choose another: put it on your custom route (or
--      first), go in, or join a group for it. This holds with an empty log too.
--   3. What could be dropped (QuestReview.lua) is suggested from the same number of free slots, and a quest a party member
--      shares is left to you from it (QuestShare.lua). Never one the next run needs.
--
-- Auto, professions mode, a party's route and a custom route choose their quests themselves: rule 1 leaves
-- them alone, and rule 2 all but Auto (it goes by your ticked dungeons). In Auto rule 1 holds for the quests that are only there
-- for your Low-level quests tick (26.53.306, the mode's lowLast): they're the first to wait.
--
-- A quest that waits is a held step with its reason, like any other (N.blockedGoals): the Flow Router, Flow Quest Log's
-- Zones tab, "off the route" and the diagnostics say it from there.
-------------------------------------------------------------------------------

local _, ns = ...
local LL = {}
ns.leanLog = LL

LL.LOG = 40      -- the numbers below are for a log this size; another game version's (20) takes the same share
LL.STOP = 10     -- this many slots free or fewer: nearly full, no new quests
LL.START = 13    -- this many free: room again
LL.FULL = "your quest log is nearly full"

-------------------------------------------------------------------------------
-- Pure: the numbers
-------------------------------------------------------------------------------
-- Pure: for a log of `max` quests (nil: LL.LOG) -> free slots at which new quests stop, and at which they start again
function LL.Numbers(max)
    max = tonumber(max) or LL.LOG
    local stop = math.max(1, math.floor(max * LL.STOP / LL.LOG + 0.5))
    return stop, math.max(stop + 1, math.floor(max * LL.START / LL.LOG + 0.5))
end
-- Pure: is the log nearly full? free: its free slots (nil: not known, so no).
function LL.Nearly(free, max) return type(free) == "number" and free <= LL.Numbers(max) end
-- Pure: does rule 1 hold now, when it did (on) or didn't before?
function LL.Turn(on, free, max)
    if type(free) ~= "number" then return on and true or false end
    local stop, start = LL.Numbers(max)
    if free <= stop then return true end
    if free >= start then return false end
    return on and true or false
end

-------------------------------------------------------------------------------
-- Pure: which run is next
-------------------------------------------------------------------------------
-- Pure: how much of a run's quests you hold or have done, 0 to 1, in tenths (so one quest more or less isn't all that
-- decides). c: D.Counts' answer. What's for a later level isn't part of this run.
function LL.Share(c)
    local n = (c.total or 0) - (c.later or 0) - (c.unknown or 0)   -- (nor one Flow can't send you to)
    if n <= 0 then return 0 end
    return math.floor(((c.done or 0) + (c.on or 0)) / n * 10 + 0.5) / 10
end
-- Pure: how many levels you are outside a run's (0: it fits you).
function LL.Off(lo, hi, level)
    if not lo then return 50 end
    if level < lo then return lo - level end
    return math.max(0, level - (hi or lo))
end
-- Pure: does run a come before run b? { share, off, yards (nil: overseas or not known), name }
function LL.Before(a, b)
    if a.share ~= b.share then return a.share > b.share end
    if a.off ~= b.off then return a.off < b.off end
    local ya, yb = a.yards or math.huge, b.yards or math.huge
    if ya ~= yb then return ya < yb end
    return tostring(a.name) < tostring(b.name)
end
-- Pure: the run that's next. runs: { { key, share, off, yards, name } }; saved: the key that was; chosen: the key you
-- chose by what you did (nil: nothing) -> its entry, and how: "chosen" | "kept" | "ready" (nil: no run)
function LL.Pick(runs, saved, chosen)
    local best, was
    for _, r in ipairs(runs or {}) do
        if chosen ~= nil and r.key == chosen then return r, "chosen" end
        if r.key == saved then was = r end
        if not best or LL.Before(r, best) then best = r end
    end
    if was then return was, "kept" end
    return best, best and "ready" or nil
end
-- Pure: the run a name of the group finder's is for ("Scarlet Monastery - Graveyard"). runs: { { key, name, top (its
-- dungeon's name), wing } } -> its key, or nil
function LL.NamedRun(name, runs, norm)
    local n = norm(name)
    if not n then return nil end
    for _, r in ipairs(runs or {}) do if norm(r.name) == n then return r.key end end
    for _, r in ipairs(runs or {}) do
        local top, wing = norm(r.top), norm(r.wing)
        if top and (n == top or n:sub(1, #top + 1) == top .. " ") and (not wing or n == top or n:find(wing, 1, true)) then return r.key end
    end
    return nil
end

-------------------------------------------------------------------------------
-- What's kept: this character's
-------------------------------------------------------------------------------
-- quests.lean = { on, since (rule 1), next = { key, name, how, at }, keep = { [step's key] = "log" | "run" } }
ns:PerCharacter("quests.lean")
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.lean = saved.quests.lean or {}
end)
local function store()
    local q = ns.db.quests
    q.lean = q.lean or {}
    return q.lean
end

-- The quest log's free slots, and its size. (A self-test has room, whatever your log holds: LL.stand.)
LL.stand = nil   -- { free, max }
function LL.Slots()
    if LL.stand then return LL.stand[1], LL.stand[2] end
    return ns.quests:FreeSlots()
end

-- The quests to pick up (or a dungeon's entrance) you're on your way to: the first step, the one a flight, a crossing or a trip is for, and, before
-- the first plan, the one first when you logged out. A rule that starts to hold leaves them (the route keeps its promises).
-- -> { [key] = true }
function LL.Walking()
    local set, N = {}, ns.nav
    local function add(key) if type(key) == "string" and (key:find("^pickup:") or key:find("^dungeon:")) then set[key] = true end end
    local first = N.plan and N.plan[1] and N.plan[1].goal
    if first then
        add(first.key); add(first.before); add(first.flightFor); add(first.forStep)
    else
        local L = ns.loginPromise.login
        if L and L.rec then add(L.rec.key); add(L.rec.leads) end
    end
    add(type(N.trip) == "table" and N.trip.key)
    local ride, held = ns.crossings.ride, ns.db.nav.arrivedHold
    add(type(ride) == "table" and ride.forStep)
    add(type(held) == "table" and held.key)
    return set
end
local function keepWalking(why)
    local s = store()
    s.keep = s.keep or {}
    for key, w in pairs(s.keep) do if w == why then s.keep[key] = nil end end
    for key in pairs(LL.Walking()) do s.keep[key] = why end
end

-- Rule 1 as the log is now, with the change noted. -> does it hold (whatever the route is)
function LL.Look()
    local s = store()
    local free, max = LL.Slots()
    -- (An empty log is one that isn't read yet, just after a login: it says nothing.)
    if s.on and free and max and free >= max then return true end
    local on = LL.Turn(s.on, free, max)
    if on ~= (s.on == true) then
        s.on, s.since = on or nil, time()
        if on then keepWalking("log")
        else for key, w in pairs(s.keep or {}) do if w == "log" then s.keep[key] = nil end end end
        ns:Log("quests", on and string.format("quest log nearly full (%d of %d free): new quests wait", free, max)
            or string.format("room in the quest log again (%d of %d free): new quests are back", free, max))
    end
    return on
end
local function party() return ns.party:Following() or (ns.partyHelp and ns.partyHelp:Joined()) or false end
-- What chooses the route's quests in place of rule 1, in words, or nil.
function LL.Own()
    local mode = ns.routeMode.On()
    if mode then return tostring(mode.word) end
    if ns.profFocus.On() then return "professions mode" end
    if ns.focus.Active() then return "your custom route" end
    if party() then return "the party's route" end
    return nil
end
function LL.Holds() return LL.Look() and LL.Own() == nil end

-------------------------------------------------------------------------------
-- The run that's next
-------------------------------------------------------------------------------
-- Your group's dungeon, as the group finder calls it: the group you joined, or the one you listed.
LL.group = nil
local function finderName(info)
    if type(info) ~= "table" then return nil end
    local ids = type(info.activityIDs) == "table" and info.activityIDs or { info.activityID }
    if #ids ~= 1 then return nil end   -- (listed for several: not one yet)
    local e = ns.dungeonLevels.ReadActivity(ids[1])
    return e and e.name or nil
end
ns:On("LFG_LIST_JOINED_GROUP", function(result)
    if not (C_LFGList and C_LFGList.GetSearchResultInfo) then return end
    local ok, info = pcall(C_LFGList.GetSearchResultInfo, result)
    local okN, name = pcall(finderName, ok and info or nil)
    LL.group = okN and name or nil
    if LL.group then ns:Log("quests", "joined a group for " .. LL.group) end
end)
ns:On("GROUP_LEFT", function() LL.group = nil end)
function LL.GroupFor()
    if not ns.party:InGroup() then return nil end
    if LL.group then return LL.group end
    if not (C_LFGList and C_LFGList.GetActiveEntryInfo) then return nil end
    local ok, info = pcall(C_LFGList.GetActiveEntryInfo)
    local okN, name = pcall(finderName, ok and info or nil)
    return okN and name or nil
end

-- The runs on your route with something left to do, for LL.Pick. nil: the quest data is still being read.
function LL.Runs()
    local D, N = ns.dungeons, ns.nav
    if not D:Runs() then return nil end
    local out, finished, level = {}, ns.questHeld.Finished(), UnitLevel("player")
    local me = N:PlayerPos()
    for _, key in ipairs(D:PreparedKeys()) do
        local run = D:Run(key)
        -- (One without a quest for you is its entrance alone, and one with nothing left is done: neither is waited for.)
        if run and not run.empty and not D.GoingIn(key) and D.WorkInside(run, function(id) return finished[id] == true end) then
            local yards
            if run.entrance and me and me.wx then
                local ok, cont, wx, wy = pcall(N.ToWorld, N, run.entrance.map, run.entrance.x, run.entrance.y)
                if ok and wx and cont == me.cont then yards = math.sqrt((wx - me.wx) ^ 2 + (wy - me.wy) ^ 2) end
            end
            out[#out + 1] = { key = key, name = run.name, dungeon = run.dungeon, top = D.NameOf(run.dungeon) or run.name, wing = run.wing,
                share = LL.Share(D.Counts(run)), off = LL.Off(run.lo, run.hi, level), yards = yards }
        end
    end
    return out
end
-- The run you chose by what you did, and what that was: you're in it, your group is for it, or you put it on your custom
-- route (or first). saved: the one that's next now (it stays when it's one of several).
function LL.Chosen(runs, saved)
    local D = ns.dungeons
    local function of(is)
        local hit
        for _, r in ipairs(runs) do
            if is(r) then
                if r.key == saved then return r.key end
                if not hit or LL.Before(r, hit) then hit = r end
            end
        end
        return hit and hit.key or nil
    end
    local here = D.Current()
    local key = here ~= nil and of(function(r) return r.dungeon == here end)
    if key then return key, "you're in it" end
    local group = LL.GroupFor()
    key = group and LL.NamedRun(group, runs, ns.dungeonLevels.Norm)
    if key then return key, "your group is for it" end
    -- (A custom route you've left for your usual order chooses nothing.)
    local custom, PK = ns.focus.Active(), ns.picks
    key = of(function(r) return custom and ns.focus.HasDungeon(r.key) or PK.Has({ dungeon = r.key }) ~= nil or PK.At("dungeon:" .. r.key) ~= nil end)
    if key then return key, custom and "you put it on your custom route" or "you put it first" end
    if D:RunOnly() then
        key = of(function(r) return r.key == D:Prepared() end)
        if key then return key, "you're on its dungeon route" end
    end
    return nil
end
-- The run that's next: { key, name, how, at }, or nil (no run to do). Asked for every quest: worked out once a second, or
-- when your runs change.
LL.seen, LL.asking = nil, nil
function LL.Next()
    local D, s = ns.dungeons, store()
    local sig, now = table.concat(D:PreparedKeys(), ",") .. "|" .. tostring(D.gen), GetTime()
    local seen = LL.seen
    if seen and seen.sig == sig and now - seen.at < 1 and now >= seen.at then return s.next end
    if LL.asking then return s.next end   -- (asked while the runs are being looked at)
    LL.asking = true
    local ok, runs = pcall(LL.Runs)
    LL.asking = nil
    if not ok then ns:Log("quests", "lean log: the runs: " .. tostring(runs)); runs = nil end
    if not runs then return s.next end
    LL.seen = { sig = sig, at = now, runs = runs, waits = {}, keys = {} }
    local saved = s.next and s.next.key
    local chosen, why = LL.Chosen(runs, saved)
    local run, how = LL.Pick(runs, saved, chosen)
    if not run then s.next = nil
    elseif run.key ~= saved then
        s.next = { key = run.key, name = run.name, how = how == "chosen" and why or "it's the nearest to ready", at = time() }
        keepWalking("run")
        if #runs > 1 then ns:Log("quests", string.format("dungeon run that's next: %s (%s)", tostring(run.name), s.next.how)) end
    end
    for _, r in ipairs(runs) do
        if r.key ~= s.next.key then
            LL.seen.waits[r.key], LL.seen.any = true, true
            LL.seen.keys[#LL.seen.keys + 1] = r.key
        end
    end
    return s.next
end
-- What chooses the dungeons in place of rule 2, in words, or nil. (Auto goes by the ones you ticked, or by the one you said yes to while it manages dungeons: AutoDungeons.lua.)
function LL.OwnRuns()
    if ns.routeMode.Ask("runs") then return tostring(ns.routeMode.On().word) end
    if ns.focus.Active() then return "your custom route" end
    if party() then return "the party's route" end
    return nil
end
-- Does this run of yours wait its turn? -> the name of the one before it, or nil
function LL.RunWaits(key)
    local nxt = LL.Next()
    if not (nxt and LL.seen and LL.seen.waits[key]) or LL.OwnRuns() then return nil end
    return nxt.name
end
-- Is a quest for the run that's next: its own, or one that opens or leads to one of its own?
function LL.ForNext(id)
    local nxt = LL.Next()
    local run = nxt and ns.dungeons:Run(nxt.key)
    return run ~= nil and ns.dungeons.RoleIn(run, id) ~= nil
end
-- The run that's next, while others of yours wait for it; nil: none waits.
function LL.Others()
    local nxt = LL.Next()
    return nxt and LL.seen and LL.seen.any and not LL.OwnRuns() and nxt or nil
end
-- Is a quest for a run that waits? One of its own (a run's lists), or done in its dungeon.
function LL.ForWaiting(id)
    local D = ns.dungeons
    for _, key in ipairs(LL.seen and LL.seen.keys or {}) do
        local run = D:Run(key)
        if run and D.RoleIn(run, id) == "own" then return true end
    end
    return D.PickedOf(id, LL.seen and LL.seen.keys)
end

-------------------------------------------------------------------------------
-- The one answer: does a new quest wait?
-------------------------------------------------------------------------------
function LL.RunWords(name) return "waits: " .. tostring(name) .. " first" end
LL.LOG_WORDS = "waits: " .. LL.FULL
LL.LOW_WORDS = LL.LOG_WORDS .. ", and it's a low-level one"

-- Pure: a quest that asks nothing and is handed in to who gives it: it's in your log for a moment. raw: the quest data's.
function LL.AtOnce(raw, finisher)
    if type(raw) ~= "table" then return false end
    local starts, ends = raw.Starts and raw.Starts.NPC, finisher and finisher.NPC
    if not (starts and starts[1] and ends and ends[1]) then return false end
    if #(raw.ObjectiveData or {}) > 0 or raw.triggerEnd or type(raw.SpecialObjectives) == "table" and next(raw.SpecialObjectives) then return false end
    for _, a in ipairs(starts) do for _, b in ipairs(ends) do if a == b then return true end end end
    return false
end

-- Were you on your way to this step when a rule began? (It stays.)
function LL.Kept(key) return (store().keep or {})[key] ~= nil end

-- For a batch of quests: judge(id, raw, continues) -> the words and "log" | "run" when it waits, else nil. continues():
-- is it the next part of a chain you're doing (PickupRules' R.continues; nil: asked for when it matters).
-- nil: nothing waits now, so there's nothing to ask.
function LL.Judge()
    local full, first = LL.Holds(), LL.Others()
    local mode = not full and LL.Look() and ns.routeMode.On()
    local lows = mode and mode.lowLast
    if not (full or first or lows) then return nil end
    local keep, rules, D, nxt = store().keep or {}, nil, ns.dungeons, LL.Next()
    local nextRun = nxt and D:Run(nxt.key)   -- (once for all of them: hundreds of quests are asked about in one go)
    return function(id, raw, continues)
        local key = "pickup:" .. tostring(id)
        local forNext = nextRun and D.RoleIn(nextRun, id) ~= nil
        local name = first and not forNext and LL.ForWaiting(id) and first.name or nil
        local low = lows and not name and type(raw) == "table" and ns.routeMode.Ask("lowLast", id, raw.level)
        if not (full or name or low) then return nil end
        if keep[key] or ns.flowPlan.Wants(id) or ns.picks.At(key) then return nil end
        if ns.quests.handOver and ns.quests.handOver[id] then return nil end   -- (a quest in your log can't be finished without it: Goals.lua)
        if name then return LL.RunWords(name), "run" end
        if ns.nav.QuestKind(raw) == "class" or forNext then return nil end
        if type(raw) == "table" then
            if not continues then
                rules = rules or ns.quests.PickupRules() or {}
                continues = rules.continues and function() return rules.continues({ id = id, raw = raw }) end
            end
            if continues and continues() then return nil end
            if LL.AtOnce(raw, ns.quests.FinisherOf(raw)) then return nil end
        end
        return low and LL.LOW_WORDS or LL.LOG_WORDS, "log"
    end
end

-- The steps that wait leave the route, once it's known which would be on it (Nav.lua N:Collect, after your zones).
-- goal.lean: the words and the rule the step's source found already ({ words, code }; false: it doesn't wait).
-- picked: { [key] = true } what you put first. -> the steps that stay, those that wait
LL.last = nil    -- { held = { { title, words, code, key } }, at }
function LL.Hold(list, picked)
    local judge, keep = LL.Judge(), store().keep or {}
    local kept, held, note = {}, {}, {}
    for _, g in ipairs(list) do
        local lean = not keep[g.key] and g.lean
        if judge and lean == nil and not g.classQuest then
            local id = type(g.key) == "string" and tonumber(g.key:match("^pickup:(%d+)$"))
            local words, code = nil, nil
            if id then words, code = judge(id, ns.quests:QuestieGet("GetQuest", id)) end
            lean = words and { words, code }
        end
        if judge and lean and not g.classQuest and not (picked and picked[g.key]) then
            g.blockedBy, g.blockedShort, g.leanHeld = lean[1], lean[1], lean[2]
            held[#held + 1] = g
            note[#note + 1] = { key = g.key, title = g.title or g.text, words = lean[1], code = lean[2] }
        else
            kept[#kept + 1] = g
        end
    end
    LL.last = { held = note, at = time() }
    return kept, held
end

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------
-- Pure: the Flow Router's line. steps: how many steps the route has; first: how many hand-ins went forward (LogRoom.lua; nil: none).
function LL.Line(have, max, steps, first)
    if first then return string.format("%d of %d quests: handing in %d first to make room", have, max, first) end
    return string.format("Finishing what you have first: %d of %d quests%s", have, max,
        steps == 0 and ". None can be done now: drop some in Flow Quest Log, or take new ones yourself." or "")
end
-- The line while rule 1 holds, or nil.
function LL.RouterLine(steps)
    local first = ns.logRoom.First()
    if not (LL.Holds() or first) then return nil end
    local free, max = LL.Slots()
    return LL.Line(max - free, max, steps, first)
end
-- A waiting run in a list ("after Gnomeregan"), or nil.
function LL.After(key)
    local name = LL.RunWaits(key)
    return name and ("after " .. name) or nil
end
-- The tooltip's line for one of your runs, or nil (it's the only one).
function LL.RunTip(key)
    local name = LL.RunWaits(key)
    if name then
        return "It waits: " .. name .. " first. Its quests in your log stay on your route. Add it to your custom route, or go in, and it's next."
    end
    local nxt = LL.Next()
    if nxt and nxt.key == key and LL.Others() then return "It's next: Flow fetches its quests now, and your other dungeons wait." end
    return nil
end

-- (goal.leanHeld is "log" or "run" here, "full" from LogRoom.lua and "zone" from FinishZone.lua.)
-- Why Flow doesn't accept an offered quest, in words; nil: none of these rules. It's a step that waits; or, with "Accept
-- everything" ticked (all), any quest that would. id: nil when the NPC's list gives only its title.
function LL.Offer(id, title, all)
    for _, g in ipairs(ns.nav.blockedGoals or {}) do
        if g.leanHeld and ns.takeStep.Find({ g }, id, title) then return g.blockedBy end
    end
    local judge = all and LL.Judge() or nil
    if not judge then return nil end
    return (judge(id, id and ns.quests:QuestieGet("GetQuest", id) or nil))
end
-- The quest window's line (AcceptBar.lua): the quest left to you now, { title, words }.
LL.page = nil
function LL.PageLine()
    local p = LL.page
    if not p then return nil end
    local low = p.words == LL.LOW_WORDS
    if not low and p.words ~= LL.LOG_WORDS then return tostring(p.title or "This quest") .. " " .. p.words .. ". Flow leaves it to you: accept it if you want it now." end
    local free, max = LL.Slots()
    return string.format("Your quest log is nearly full (%d of %d): Flow leaves %s quests to you until there's room.", max - free, max, low and "low-level" or "new")
end
local function setPage(p)
    if LL.page == p then return end
    LL.page = p
    pcall(ns.acceptBar.Refresh)
end
function LL.Page(title, words) setPage({ title = title, words = words }) end
for _, ev in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED" }) do
    ns:On(ev, function() setPage(nil) end)   -- (before AutoTurnIn.lua looks at the new page: Flow.toc's order)
end

-------------------------------------------------------------------------------
-- For the diagnostics ("quest log")
-------------------------------------------------------------------------------
LL.SHOWN = 12   -- held quests named
function LL.Lines()
    local s, out = store(), {}
    local free, max = LL.Slots()
    local stop, start = LL.Numbers(max)
    local holds, own = LL.Look(), LL.Own()
    out[1] = string.format("  lean log: %d free of %d; new quests stop at %d free and come back at %d: %s%s", free, max, stop, start,
        holds and "they wait" or "they're taken", s.since and date(", since %m-%d %H:%M", s.since) or "")
    if holds and own then out[#out + 1] = "    not on this route: " .. own .. " chooses its own" .. ((ns.routeMode.On() or {}).lowLast and ", but those there only for the Low-level quests tick wait" or "") end
    local held = LL.last and LL.last.held or {}
    local names = {}
    for i = 1, math.min(#held, LL.SHOWN) do names[i] = string.format("%s [%s] (%s)", tostring(held[i].title), tostring(held[i].key), held[i].words) end
    out[#out + 1] = string.format("    held off the route: %d%s%s", #held, #held > 0 and ": " .. table.concat(names, "; ") or "", #held > LL.SHOWN and "; ..." or "")
    local keep = {}
    for key, why in pairs(s.keep or {}) do keep[#keep + 1] = key .. " (" .. why .. ")" end
    table.sort(keep)
    if #keep > 0 then out[#out + 1] = "    kept, you were on your way to it: " .. table.concat(keep, ", ") end
    local nxt = LL.Next()
    local seen = LL.seen
    if not seen then out[#out + 1] = "    dungeon runs: the quest data isn't read yet" return out end
    if not nxt then out[#out + 1] = "    dungeon runs: none with something left to do" return out end
    out[#out + 1] = string.format("    dungeon run that's next: %s (%s, since %s)%s", tostring(nxt.name), tostring(nxt.how), date("%m-%d %H:%M", nxt.at or 0),
        LL.OwnRuns() and ("; not on this route: " .. LL.OwnRuns() .. " chooses its own") or "")
    for _, r in ipairs(seen.runs) do
        out[#out + 1] = string.format("      %s: %d%% held or done, %s, %s%s", tostring(r.name), r.share * 100,
            r.off == 0 and "fits your level" or string.format("%d level(s) off", r.off), r.yards and string.format("%d yd", r.yards) or "not on this continent",
            seen.waits[r.key] and ": waits" or ": next")
    end
    return out
end

-- (A self-test has room in the log and no run that's next, whatever you're in the middle of.)
ns:Register("testAside", "lean log", { of = function() return LL end, none = { "seen", "page", "group", "last" }, keep = { "stand" },
    start = function(l) l.stand = { 30, 40 } end })
ns:Register("testAside", "lean log saved", { of = function() return ns.db and ns.db.quests end, empty = { "lean" } })
