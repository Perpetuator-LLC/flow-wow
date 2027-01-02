-------------------------------------------------------------------------------
-- Flow - Nav/AutoDungeons.lua (26.53.314)
-- Auto picks the dungeon too, and asks before it goes.
--
-- "Maybe we just have the auto mode where it's like flow will take care of everything. And then under each like zones,
-- dungeons, we have a toggle that says let auto manage, and then it just kind of shows it all disabled. The user can go
-- through and click on one of them, and if they do, it unchecks that."
--
-- In the Dungeons menu while Auto leads, as for the zones: "Auto manages dungeons" or "Only the dungeons you tick".
-- While Auto manages them:
--   1. One dungeon is in mind (AD.Pick): the run worth the most now (D:Best's rule), else the one at your level with the
--      most to gain, else one up to D.AHEAD levels above you. It stays until it's done, refused or outgrown; with nothing
--      taken for it yet, one worth going to now comes before it.
--   2. Its quests are taken where you are anyway: in the zone being worked, where you're finishing up, or in a city you're
--      in for something else. Never a trip for one, at most AD.ROOM of them in your log, and none while it's nearly full.
--      The ones that open a quest of it come first. Each says what it's for.
--   3. When it's worth going (at your level, D.MIN_QUESTS, D.THRESHOLD) it asks, in a line under the Flow Tracker: "Take
--      me there" or "Not now". Not in a fight, not in an instance, not in a group that's on something else. Nothing of a
--      run is on your route without a yes: it takes a group and an hour.
--   4. Yes: the run is on the route as by a click (D:Prepare), and every step of it comes before all others until it's
--      over: a promise like a pick. Then Auto goes back to its zone.
--   5. Not now: that dungeon waits until you're two levels up, and no other is asked about before your next level. A
--      right-click on its row in the menu takes that back.
--
-- Runs you ticked yourself count as they always did, and mean you choose. With Auto off nothing here runs.
--
-- ns.db.focusMode.dungeons = { manage (true, false; nil: you haven't said, and then Auto manages them unless a run is ticked),
--   mind = { key, dungeon, name, lo, ahead, at, why, ids = { [quest] = "own" | "before" } },
--   took = { [quest] = true } for the one in mind, no = { [dungeon] = { level (until), name } },
--   quiet (no question before this level), asked = { key, name, at, level },
--   run = { key, dungeon, name, at, had (you had ticked it before), back (the zone left), out (when you came out of it) } }
-------------------------------------------------------------------------------

local _, ns = ...
local AD = {}
ns.autoDungeons = AD
local FM = ns.focusMode

AD.ROOM = 5          -- quests in your log for a run to come
AD.AGAIN = 2         -- levels "Not now" holds
AD.ALONE = 600       -- seconds out of the dungeon and in no group before a run with something left is over
AD.MANAGES, AD.YOURS = FM.NAME .. " manages dungeons", "Only the dungeons you tick"
AD.YES, AD.NO = "Take me there", "Not now"

local function S()
    local s = FM.State()
    s.dungeons = s.dungeons or {}
    return s.dungeons
end
AD.State = S
local function yours() local s = FM.State(); s.n = (s.n or 0) + 1 end   -- (a choice of yours: LoginPromise.lua, RouteWatch.lua)
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-------------------------------------------------------------------------------
-- Who picks
-------------------------------------------------------------------------------
-- Flow, as far as you've said: your own ticks are the other choice until you choose.
function AD.Wants()
    local d = S()
    if d.manage ~= nil then return d.manage end
    return #ns.dungeons.KeysOf(ns.db.nav.dungeonRun) == 0
end
-- Does Auto lead, and pick the dungeon?
function AD.On() return FM.On() and AD.Wants() end
-- The run you said yes to (while it's still on your route), or nil.
function AD.Going()
    local r = S().run
    if not (r and AD.On()) then return nil end
    for _, key in ipairs(ns.dungeons.KeysOf(ns.db.nav.dungeonRun)) do if key == r.key then return r end end
    return nil
end
-- RouteMode's `runs`: nil while you choose (yours count), else the accepted one, or none.
local NONE = {}
function AD.Rec()
    if not AD.On() then return nil end
    return AD.Going() or NONE
end

-------------------------------------------------------------------------------
-- Which dungeon
-------------------------------------------------------------------------------
-- Pure: is a run worth going to now?
function AD.Worth(run)
    local D, ratio = ns.dungeons, run.worth and run.worth.ratio
    return D.Fresh(run) >= D.MIN_QUESTS and ratio ~= nil and ratio >= D.THRESHOLD
end
-- Pure: the run to have in mind. runs: those at your level; ahead: those you grow into (D:Ahead).
-- o = { level, keep = the key of the one in mind, took = how many quests it has of it, no = { [dungeon] = { level } } }
-- -> the run, "worth" | "best" | "ahead"; or nil
function AD.Pick(runs, ahead, o)
    local D = ns.dungeons
    local function can(run)
        local no = (o.no or NONE)[run.dungeon]
        return not D.RAIDS[run.dungeon] and not (no and o.level < no.level) and D.Fresh(run) >= 1
    end
    local function ratio(run) return run.worth and run.worth.ratio or 0 end
    local function better(a, b)   -- (the key last, so it's the same every time)
        if ratio(a) ~= ratio(b) then return ratio(a) > ratio(b) end
        return tostring(a.key) < tostring(b.key)
    end
    local worth, best, keep, grow
    for _, run in ipairs(runs or NONE) do
        if can(run) and D.Band(run.lo, run.hi, o.level) == "now" then
            if run.key == o.keep then keep = run end
            if AD.Worth(run) and (not worth or better(run, worth)) then worth = run end
            if D.Fresh(run) >= D.MIN_QUESTS and (not best or better(run, best)) then best = run end
        end
    end
    if keep and (AD.Worth(keep) or (o.took or 0) > 0) then return keep, AD.Worth(keep) and "worth" or "best" end
    local kept = keep and "best"
    for _, run in ipairs(ahead or NONE) do
        if can(run) then
            if run.key == o.keep then keep, kept = run, "ahead" end
            if D.Fresh(run) >= D.MIN_QUESTS and (not grow or (run.lo or 99) < (grow.lo or 99)
                or run.lo == grow.lo and (D.Fresh(run) > D.Fresh(grow) or D.Fresh(run) == D.Fresh(grow) and tostring(run.key) < tostring(grow.key))) then grow = run end
        end
    end
    if kept == "ahead" and (o.took or 0) > 0 then return keep, "ahead" end
    if worth then return worth, "worth" end
    if kept == "best" then return keep, "best" end
    if best then return best, "best" end
    if keep then return keep, kept end
    return grow, grow and "ahead" or nil
end
-- Pure: the quests Auto may have for a run: its own, and the ones that open one of them. twins(id) -> its other numbers
function AD.Ids(run, twins)
    local ids = {}
    for _, u in ipairs(run.unlocks or NONE) do
        for _, st in ipairs(u.steps or NONE) do if st.inLog then ids[st.id] = "before" end end
    end
    for _, st in ipairs(run.leadIns or NONE) do ids[st.id] = "before" end
    for _, list in ipairs({ run.ready or NONE, run.pickups or NONE }) do
        for _, id in ipairs(list) do
            ids[id] = "own"
            for _, twin in ipairs(twins(id)) do ids[twin] = "own" end
        end
    end
    return ids
end
-- Why it's the one, in words.
function AD.Why(run, how)
    local ratio, n = run.worth and run.worth.ratio, plural(ns.dungeons.Fresh(run), "quest", "quests")
    if how == "ahead" then return string.format("%s for you, from level %s", n, tostring((run.lo or 0) - ns.dungeons.LEVEL_ABOVE)) end
    return n .. (ratio and string.format(", about %.1fx your questing XP", ratio) or "")
end
local function inLog(id) return ns.quests:InLog(id) end
-- How many quests are in your log for it, and how many more there's room for.
function AD.Count()
    local d, n = S(), 0
    for id, role in pairs(d.mind and d.mind.ids or NONE) do
        if (role == "own" or d.took and d.took[id]) and inLog(id) then n = n + 1 end
    end
    return n
end
function AD.Room() return ns.leanLog.Look() and 0 or math.max(0, AD.ROOM - AD.Count()) end

-- The one in mind, looked at again when the runs, your level or a refusal changed (every 2 s from FM.Tick, outside only).
-- -> true when it's another one
function AD.Look()
    local D, d, level = ns.dungeons, S(), FM.Level()
    local runs = D:Runs()
    if not runs then return false end
    local sig = table.concat({ tostring(D.gen), tostring(D.aheadGen), level, d.n or 0 }, "|")
    if AD.seen == sig then return false end
    for top, no in pairs(d.no or NONE) do if level >= no.level then d.no[top] = nil end end
    local o = { level = level, keep = d.mind and d.mind.key, took = d.mind and AD.Count() or 0, no = d.no }
    local run, how = AD.Pick(runs, D.ahead, o)
    if how == nil or d.mind and d.mind.ahead then   -- (the ones you grow into are only read when nothing at your level will do, or one of them is in mind)
        local ahead = D:Ahead()
        if not ahead then return false end   -- (being read: asked again)
        run, how = AD.Pick(runs, ahead, o)
    end
    AD.seen = table.concat({ tostring(D.gen), tostring(D.aheadGen), level, d.n or 0 }, "|")
    local was = d.mind
    if not run then
        d.mind, d.took = nil, nil
        if was then FM.Note(tostring(was.name) .. " isn't in mind any more: nothing there for you now, and no other dungeon has enough") end
        return was ~= nil
    end
    local new = not was or was.key ~= run.key
    if new then d.took = nil end
    d.mind = { key = run.key, dungeon = run.dungeon, name = run.name, lo = run.lo, ahead = how == "ahead" or nil,
        at = new and time() or was.at, why = AD.Why(run, how), worth = how == "worth" or nil, ids = AD.Ids(run, D.TwinsOf) }
    if new then FM.Note(string.format("dungeon in mind: %s (%s)", tostring(run.name), d.mind.why)) end
    return new
end

-------------------------------------------------------------------------------
-- Its quests
-------------------------------------------------------------------------------
-- What a quest is to the dungeon in mind: "own", "before" (it opens one), or nil. (Nil too once you said yes: then it's a run's.)
function AD.Role(id)
    local mind = S().mind
    local role = mind and mind.ids and mind.ids[id]
    return role and AD.On() and not AD.Going() and role or nil
end
-- Would it be taken where you are?
function AD.Takes(id)
    return AD.Role(id) ~= nil and ns.nav:Includes("newQuests") and (AD.Room() > 0 or ns.leanLog.Kept("pickup:" .. id))
end
-- Why one of them isn't taken now, in words.
function AD.NotNow(id)
    local mind = S().mind
    local about = string.format("it's for %s", tostring(mind and mind.name))
    if not AD.Role(id) or AD.Takes(id) then return nil end
    if not ns.nav:Includes("newQuests") then return about .. ", and New quests are off your route" end
    if ns.leanLog.Look() then return about .. ", and your quest log is nearly full" end
    return string.format("%s, and %s has %s for it already", about, FM.NAME, plural(AD.Count(), "quest", "quests"))
end
-- D:Unpicked for everybody but the choice of a zone: a quest for the dungeon in mind isn't one for a dungeon nobody picked.
function AD.Unpicked(id)
    local role = AD.Role(id)
    if role and (inLog(id) or AD.Takes(id)) then return nil end
    local un = ns.dungeons:Unpicked(id)
    if un and role then un.words = AD.NotNow(id) or un.words end
    return un
end
-- FM.Filter: no more of them than there's room for, the ones that open another first, then those that were on the route.
AD.on = {}
function AD.Cut(list, how, aside)
    local come, d = {}, S()
    for _, g in ipairs(list) do
        local id = how[g.key] == "come" and tonumber(tostring(g.key):match("^pickup:(%d+)$"))
        if id then come[#come + 1] = { g = g, id = id, first = (d.mind.ids or NONE)[id] == "before", was = AD.on[g.key] == true } end
    end
    AD.on = {}
    if #come == 0 then return end
    table.sort(come, function(a, b)
        if a.first ~= b.first then return a.first end
        if a.was ~= b.was then return a.was end
        return a.id < b.id
    end)
    local room, here = AD.Room(), FM.Here()
    for i, c in ipairs(come) do
        if i <= room or ns.leanLog.Kept(c.g.key) then   -- (kept: you were on your way to it when the log got full)
            AD.on[c.g.key] = true
            c.g.comeFor = tostring(d.mind.name)
            c.g.comeHere = here ~= nil and ns.nav.GoalZone(c.g) == here or nil
            ns.nav.TagRule(c.g, "for " .. c.g.comeFor)
        else
            how[c.g.key] = nil
            aside[c.id] = aside[c.id] or { why = "come" }
        end
    end
end
ns:On("QUEST_ACCEPTED", function(a, b)
    local id = b or a
    if not AD.Role(id) then return end
    local d = S()
    d.took = d.took or {}
    d.took[id] = true
end)

-------------------------------------------------------------------------------
-- The question
-------------------------------------------------------------------------------
-- Is it the moment to ask? -> the run, or nil
function AD.ToAsk()
    local d, D, PT = S(), ns.dungeons, ns.party
    local mind = d.mind
    if not (mind and mind.worth and AD.On()) or AD.Going() or FM.Inside() or not FM.Leads() then return nil end
    if (d.no or NONE)[mind.dungeon] or d.quiet and FM.Level() < d.quiet then return nil end
    local run = D:Run(mind.key)
    if not (run and AD.Worth(run)) or run.ahead then return nil end
    if PT:InGroup() then   -- (one that's for this very dungeon may be asked)
        local group = ns.leanLog.GroupFor()
        local top = { { key = run.key, name = run.name, top = D.NameOf(run.dungeon) or run.name, wing = run.wing } }
        if not (group and ns.leanLog.NamedRun(group, top, ns.dungeonLevels.Norm)) then return nil end
    end
    return run
end
-- Pure: the question in words.
function AD.Words(run)
    return string.format("%s is worth doing now: %s, about %.1f times your questing XP.", tostring(run.name),
        plural(ns.dungeons.Fresh(run), "quest", "quests"), run.worth.ratio)
end
function AD.NoTip(run)
    return { AD.NO, string.format("%s waits until you're level %d, and %s asks about no other dungeon before level %d.", tostring(run.name),
        FM.Level() + AD.AGAIN, FM.NAME, FM.Level() + 1), "To take that back: the Flow menu, Dungeons, right-click " .. tostring(run.name) .. "." }
end

local bar
function AD.Bar()
    local tracker = _G.FlowTracker
    if bar or not tracker then return bar end
    local BR, c, o = ns.betterRoute, ns.theme.BAR, ns.theme:ModeColor("auto")
    bar = CreateFrame("Frame", "FlowAutoDungeonBar", tracker)
    bar:SetSize(300, 44)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    bar.bg:SetColorTexture(c[1], c[2], c[3], c[4])
    bar.edge = bar:CreateTexture(nil, "BORDER")
    bar.edge:SetPoint("TOPLEFT"); bar.edge:SetPoint("BOTTOMLEFT"); bar.edge:SetWidth(3)
    bar.edge:SetColorTexture(o[1], o[2], o[3], 1)
    bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bar.text:SetPoint("TOPLEFT", BR.LEFT, -BR.PAD)
    bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(true)
    bar.yes = ns.theme.PanelButton(bar, AD.YES, 96, BR.BUTTON_H)
    bar.yes:SetPoint("BOTTOMLEFT", BR.LEFT, BR.PAD)
    bar.yes:SetScript("OnClick", function() if bar.run then AD.Yes(bar.run) end end)
    bar.no = ns.theme.PanelButton(bar, AD.NO, 72, BR.BUTTON_H)
    bar.no:SetPoint("LEFT", bar.yes, "RIGHT", 4, 0)
    bar.no:SetScript("OnClick", function() if bar.run then AD.Refuse(bar.run) end end)
    ns.TipOnHover(bar.yes, { AD.YES, "Its quests and its entrance go first on your route, as by a click on the dungeon key. It takes a group.",
        "Afterwards " .. FM.NAME .. " goes back to your zone. To stop: Skip, in " .. FM.NAME .. "'s own menu." })
    ns.TipOnHover(bar.no, function() return bar.run and AD.NoTip(bar.run) or { AD.NO } end)
    bar:EnableMouse(true)
    -- (The dungeon key's tooltip, without its clicks: the two buttons are these.)
    bar:SetScript("OnEnter", function(self) if self.run then ns.dungeonTip.Over(self, { run = self.run, clicks = false }, "ANCHOR_LEFT") end end)
    bar:SetScript("OnLeave", ns.dungeonTip.Leave)
    bar:SetScript("OnSizeChanged", function(self, w)
        if w and math.abs(w - (self.fitW or 0)) > 0.5 then BR.Fit(self, w) end
    end)
    bar:Hide()
    AD.bar = bar
    ns.routeTracker.Hang(bar, 8.5)   -- (right under the line that says what Auto does)
    return bar
end
-- Is the question on your screen? (The dungeon key stays away then: nobody is asked twice.)
function AD.Asking() return bar ~= nil and bar:IsVisible() and true or false end
-- Every 2 s, and after each answer. A question doesn't come up in a fight; one that's up stays till it's over.
function AD.Paint(fight)
    local run = FM.State().on == true and AD.ToAsk() or nil
    if not run then
        if bar and bar:IsShown() then bar:Hide(); bar.run = nil end
        return
    end
    if fight == nil then fight = ns.InFight() end
    if fight and not (bar and bar:IsShown()) then return end
    local f = AD.Bar()
    if not f then return end
    f.run = run
    local words = AD.Words(run)
    if f.said ~= words then
        f.said = words
        f.text:SetText(words)
        ns.betterRoute.Fit(f, f:GetWidth())
    end
    if not f:IsShown() then f:Show() end
    local d = S()
    if f:IsVisible() and not (d.asked and d.asked.key == run.key and d.asked.level == FM.Level()) then
        d.asked = { key = run.key, name = run.name, at = time(), level = FM.Level() }
        FM.Note("asked about " .. tostring(run.name) .. " (" .. AD.Why(run, "worth") .. ")")
    end
end

-------------------------------------------------------------------------------
-- The answers, and what you click yourself
-------------------------------------------------------------------------------
-- "Take me there": as a click on the dungeon key (D:Prepare tells the mode, AD.SetRun).
function AD.Yes(run)
    ns.dungeons:SetRunMode(run, "with")
    ns.dungeons.KeyAgain()
    ns.routeMode.Update()
end
-- "Not now".
function AD.Refuse(run, quiet)
    local d, level = S(), FM.Level()
    d.no = d.no or {}
    d.no[run.dungeon] = { level = level + AD.AGAIN, name = run.name }
    d.quiet, d.n = level + 1, (d.n or 0) + 1
    FM.Note(string.format("not now: %s, until level %d", tostring(run.name), level + AD.AGAIN))
    yours()
    if AD.Going() and S().run.key == run.key then AD.Over("you skipped it") end
    AD.Look()
    if not quiet then AD.Again("not now") end
end
-- That taken back.
function AD.Undo(dungeon)
    local d = S()
    local no = d.no and d.no[dungeon]
    if not no then return false end
    d.no[dungeon], d.quiet, d.n = nil, nil, (d.n or 0) + 1
    FM.Note("\"Not now\" taken back: " .. tostring(no.name))
    if AD.Count() == 0 then d.mind, d.took = nil, nil end   -- (all of them are weighed again, this one too)
    yours()
    AD.Look()
    AD.Again("\"Not now\" taken back")
    return true
end
-- The steps are asked for again, and the line, the menus and the map say how it is now.
function AD.Again(why)
    ns.dungeons.KeyAgain()
    ns.nav.Ticked("Auto, dungeons: " .. why)
    ns.dungeons.TicksChanged()
    ns.routeMode.Update()
end

-- RouteMode's `setRun`: a run put on your route or taken off it while Auto is on, wherever you clicked. (Before D:Prepare writes it
-- down, and after D:Unprepare did.) The one in mind is a yes; any other is one you chose, so you choose from here on.
function AD.SetRun(key, on)
    local d = S()
    if not AD.On() then
        if d.manage == nil then d.manage = false end
        return
    end
    if on then
        local m = d.mind
        if not (m and m.key == key) then return AD.LetMe() end
        local had, first = false, (FM.State().zones or NONE)[1]
        for _, k in ipairs(ns.dungeons.KeysOf(ns.db.nav.dungeonRun)) do had = had or k == key end
        d.manage = true
        d.run = { key = key, dungeon = m.dungeon, name = m.name, at = time(), had = had or nil, back = first and first.name }
        if d.no then d.no[m.dungeon] = nil end
        FM.Note("you said yes: " .. tostring(m.name) .. " first")
        yours()
        -- (A crossing is made from the steps the last gathering left, as in FM.Changed.)
        C_Timer.After(3, function() ns.nav.RequestCollect("Auto: the way to the dungeon") end)
    elseif d.run and d.run.key == key then
        local r = d.run
        d.run = nil
        AD.Refuse({ key = r.key, dungeon = r.dungeon, name = r.name }, true)
    elseif d.manage == nil then d.manage = false end
end
-- "Let Auto manage dungeons" taken off: only the dungeons you tick. An accepted run is one of them.
function AD.LetMe()
    local d = S()
    if d.manage == false then return end
    d.manage, d.run = false, nil
    FM.Note("you pick the dungeons")
    yours()
end
-- The same tick put on. Your own ticks wait as they are.
function AD.LetFlow()
    local d = S()
    if AD.Wants() then return end
    d.manage, d.n = true, (d.n or 0) + 1
    FM.Note(AD.MANAGES)
    yours()
    AD.seen = nil
    AD.Look()
    AD.Again(AD.MANAGES)
end
-- A click on a dimmed row: yours from here on, with that one on your route.
function AD.TakeOver(run)
    AD.LetMe()
    ns.dungeons:SetRunMode(run, "with")
    ns.routeMode.Update()
end

-------------------------------------------------------------------------------
-- The run you said yes to
-------------------------------------------------------------------------------
-- Pure: is it over? run: as it's known now (nil: not known); o = { out (when you came out of it, nil: you haven't been), now, alone,
-- ghost, left (one of its quests in your log isn't finished) } -> why, in words, or nil
function AD.IsOver(run, o)
    if not run or o.ghost then return nil end
    if o.out and not o.left then return "done" end
    if o.out and o.alone and o.now - o.out >= AD.ALONE then return "left" end
    if ns.dungeons.NothingLeft(run) and not run.empty then return "done" end
    if run.low and not o.out then return "outgrown" end
    return nil
end
AD.OVER = { done = "%s is done", left = "%s is over, with a quest left there", outgrown = "%s is below your level now" }
-- It ends: off your route, and back to the zone.
function AD.Over(why)
    local d, D = S(), ns.dungeons
    local r = d.run
    if not r then return end
    d.run, d.n = nil, (d.n or 0) + 1
    if d.mind then d.mind.worth = nil end   -- (until it's looked at again: no question about the one just over)
    if not (r.had and why ~= "done") then ns.db.nav.dungeonRun = D.WithoutRun(ns.db.nav.dungeonRun, r.key) end
    D.GoIn(r.key, false)
    if not (ns.db.nav.dungeonRun or NONE).key then ns.db.nav.dungeonOnly = nil end
    if why == "left" then   -- (not asked about again at once: you've just been)
        d.quiet = FM.Level() + 1
    end
    local words = AD.OVER[why] and string.format(AD.OVER[why], tostring(r.name)) or tostring(r.name) .. ": " .. why
    FM.Note(words .. "; back to " .. FM.Names())
    ns:Print(string.format("%s: %s. Back to %s.", FM.NAME, words, FM.Names()))
    D.dirty, AD.seen, AD.holds = true, nil, nil
end
-- Every 2 s, outside, while Auto leads (FM.Tick).
function AD.Tick()
    if not AD.On() then return end
    local d, D = S(), ns.dungeons
    local r = AD.Going()
    if not r then
        if d.run then d.run = nil; AD.seen = nil end   -- (its tick is gone: cleared with the others)
        if AD.Look() then ns.nav.RequestCollect("Auto: a dungeon in mind") end
        return
    end
    local inn = ns.db.nav.dungeonIn
    if inn and inn.key == r.dungeon and inn.left and inn.left >= r.at then
        local run = D:Run(r.key)
        if run and r.out ~= inn.left and ns.dungeonLeft.WasIn(run.dungeon, run.wing, r.at) then
            r.out, AD.outAt, D.dirty = inn.left, GetTime(), true
        end
    end
    -- (What you took and handed in there counts: the runs as read since you came out.)
    if not D:Runs() or D.Indexing() or AD.outAt and (D:RunsFrom() or 0) < AD.outAt then return end
    local run = D:Run(r.key)
    local why = AD.IsOver(run, { out = r.out, now = time(), alone = not ns.party:InGroup(), ghost = ns.dungeonLeft.Ghost(),
        left = r.out and D.QuestsLeft(run, ns.questHeld.Finished()) })
    if why then AD.Over(why); AD.Again("the run is over") end
end

-- Pure: the one order of an accepted run: every step of it before every other (FM.Area).
--   goals: the route's steps; key: the run's; ids = { [quest] = true }; questOf(key); near(goal): right beside you;
--   away(goal) -> the continent it's on, when that's another than yours
-- -> { [key] = true } the run's, { [key] = true } what waits, how many of the run's; nil: nothing of it can be done
function AD.Split(goals, key, ids, questOf, near, away)
    local here, rest, byKey, side, conts, n = {}, {}, {}, false, {}, 0
    for _, g in ipairs(goals or NONE) do
        byKey[g.key] = g
        if not g.optional and (g.key == "dungeon:" .. key or ids[questOf(g.key) or 0]) then here[g.key] = true end
    end
    -- What one of them waits for, and the legs of the way to one, go with it.
    local again = true
    while again do
        again = false
        for _, g in ipairs(goals or NONE) do
            local to = g.before or g.forStep
            if to and here[to] and not here[g.key] then here[g.key] = true; again = true end
            for _, dep in ipairs(here[g.key] and g.deps or NONE) do
                if byKey[dep] and not here[dep] then here[dep] = true; again = true end
            end
        end
    end
    for k in pairs(here) do
        local cont = away(byKey[k])
        if cont == nil then side = side or #(byKey[k].points or NONE) > 0 else conts[cont] = true end
    end
    for _, g in ipairs(goals or NONE) do
        if g.toCont ~= nil and conts[g.toCont] and not side then here[g.key] = true end
        if here[g.key] then n = n + 1
        elseif g.toCont ~= nil then rest[g.key] = true
        elseif #(g.points or NONE) > 0 and not (g.optional or g.milestone or g.anywhere or near(g)) then rest[g.key] = true end
    end
    if n == 0 then return nil end
    return here, rest, n
end
-- FM.Area's answer while a run you said yes to has something to do, or nil.
function AD.Area(goals, me, near)
    AD.holds = nil
    local r = AD.Going()
    local run = r and ns.dungeons:Run(r.key)
    if not run then return nil end
    local ids = ns.dungeons.RunIds(run)
    for id in pairs(AD.Ids(run, ns.dungeons.TwinsOf)) do ids[id] = true end
    local here, away, n = AD.Split(goals, r.key, ids, ns.focus.QuestOf, near, function(g) return me and ns.nav.AwayCont(g, me.cont) or nil end)
    if not here then return nil end
    AD.holds = { steps = here, n = n }
    return { here = here, away = next(away) and away or nil, words = "after " .. tostring(r.name) }
end
-- Is a step one of its? (A crossing leaves none of them behind: WholeWay.lua.)
function AD.Holds(g) return AD.holds ~= nil and AD.holds.steps[g.key] == true end

-------------------------------------------------------------------------------
-- The dungeon key, and the Dungeons button on the minimap
-------------------------------------------------------------------------------
-- The run they show while Auto manages them: the one accepted, or the one in mind when it's worth going and you didn't say no.
function AD.KeyRun()
    local d, r = S(), AD.Going()
    if r then return ns.dungeons:Run(r.key) end
    local mind = d.mind
    if not (mind and mind.worth) or (d.no or NONE)[mind.dungeon] then return nil end
    return ns.dungeons:Run(mind.key)
end
-- Why they show none, or nil (DungeonTip.lua says it then).
function AD.WhyNone()
    if not AD.On() then return nil end
    local out, d = {}, S()
    if d.mind then out[1] = string.format("%s has %s in mind: %s.", FM.NAME, tostring(d.mind.name), tostring(d.mind.why)) end
    for _, no in pairs(d.no or NONE) do out[#out + 1] = string.format("You said \"%s\" to %s: until level %d.", AD.NO, tostring(no.name), no.level) end
    table.sort(out)
    return out[1] and out or nil
end

-------------------------------------------------------------------------------
-- The Dungeons menu
-------------------------------------------------------------------------------
function AD.Menus() return select(2, ns.routeMode.On()) == "focus" or FM.Choosing() end   -- (Auto's choices are the ones that count)
function AD.Picks() return AD.Menus() and AD.Wants() end
-- "Let Auto manage dungeons", the tick at the top of the list (Menu.AutoTick, Menu.AutoDim), as the zones have (FM.ZONES).
AD.DUNGEONS = { what = "dungeons",
    shows = AD.Menus, on = AD.Wants,
    set = function(on)
        if on then AD.LetFlow() else AD.LetMe() AD.Again("you pick") end
    end,
    now = function(key)
        local mind = S().mind
        return mind ~= nil and mind.key == key or ns.dungeons:IsPrepared(key)
    end,
    tip = function()
        local out = { "Let " .. FM.NAME .. " manage dungeons",
            "Ticked: " .. FM.NAME .. " has one dungeon in mind, the one worth most at your level. It takes the quests it comes past, and asks you before it goes. Your ticks are kept.",
            "Not ticked: the quests and entrances of the dungeons you tick are on your route. None ticked: no dungeon.",
            FM.NAME .. " itself is on either way." }
        if AD.On() and S().mind then out[5] = "In mind now, " .. tostring(S().mind.name) .. ": " .. tostring(S().mind.why) .. "." end
        return out
    end }
-- A dungeon's row while Auto manages them: dimmed but for the one in mind, and a click makes it yours. it: D's row; words: its own text
function AD.Row(it, run, words)
    local flow = AD.Picks()
    local d = S()
    local no, mind = (d.no or NONE)[run.dungeon], d.mind and d.mind.key == run.key
    it.dim = ns.menu.AutoDim(AD.DUNGEONS, run.key)
    it.stay, it.opens = it.dim, not it.dim or nil
    it.right = flow and no and function() AD.Undo(run.dungeon) end or nil
    it.text = words
    if not flow then return end
    if no then it.text = words .. ": not now, until level " .. no.level
    elseif mind then it.text = words .. "  |cff" .. ns.theme:ModeColor("auto").hex .. (AD.Going() and "on the way" or "in mind") .. "|r" end
end
-- What a click on that row does, for its tooltip, or nil: as without Auto.
function AD.RowTip(run)
    if not AD.Picks() or ns.dungeons:IsPrepared(run.key) then return nil end
    local d = S()
    local no = (d.no or NONE)[run.dungeon]
    if no then return string.format("You said \"%s\": until level %d. Right-click: take that back. Click: only the dungeons you tick, with this one ticked.", AD.NO, no.level) end
    if d.mind and d.mind.key == run.key then return string.format("%s has it in mind: %s. Its box: go there now.", FM.NAME, tostring(d.mind.why)) end
    return AD.MANAGES .. " now. Click: only the dungeons you tick, with this one ticked."
end

-------------------------------------------------------------------------------
-- Auto's own words, and the diagnostics
-------------------------------------------------------------------------------
-- Its line in Auto's menu and tip, or nil.
function AD.Line()
    local d = S()
    local r = AD.Going()
    if r then return tostring(r.name) .. " first: you said yes" end
    if not (AD.On() and d.mind) then return nil end
    return string.format("Dungeon in mind: %s (%d in your log)", tostring(d.mind.name), AD.Count())
end
function AD.Lines()
    local d, out = S(), {}
    local function add(...) out[#out + 1] = "  " .. string.format(...) end
    local own = ns.dungeons.KeysOf(ns.db.nav.dungeonRun)
    add("dungeons: %s%s; %d ticked by you", AD.Wants() and AD.MANAGES or AD.YOURS, d.manage == nil and " (you haven't said)" or "", #own)
    if not AD.Wants() then return out end
    if d.mind then
        add("  in mind since %s: %s [%s], %s%s", date("%m-%d %H:%M", d.mind.at), tostring(d.mind.name), tostring(d.mind.key), tostring(d.mind.why),
            d.mind.worth and ", worth going now" or d.mind.ahead and ", still above you" or ", not worth a trip yet")
        local names = {}
        for id in pairs(d.took or NONE) do names[#names + 1] = string.format("%s [%d]%s", tostring(ns.questReview.QuestName(id) or id), id, inLog(id) and "" or " (gone)") end
        table.sort(names)
        local open = 0
        for id in pairs(d.mind.ids or NONE) do if not inLog(id) then open = open + 1 end end
        add("  taken for it: %s; %d in your log, room for %d more; %d it may still take", names[1] and table.concat(names, ", ") or "none", AD.Count(), AD.Room(), open)
    else add("  none in mind: %s", ns.dungeons:Runs() and "nothing at your level, or up to " .. ns.dungeons.AHEAD .. " above, has enough for you" or "still reading") end
    if d.asked then add("  asked last %s, level %s: %s", date("%m-%d %H:%M", d.asked.at), tostring(d.asked.level), tostring(d.asked.name)) else add("  not asked yet") end
    for _, no in pairs(d.no or NONE) do add("  not now: %s, until level %s", tostring(no.name), tostring(no.level)) end
    if d.quiet and FM.Level() < d.quiet then add("  no question before level %d", d.quiet) end
    if d.run then
        add("  you said yes %s: %s%s%s", date("%m-%d %H:%M", d.run.at), tostring(d.run.name), d.run.out and ", came out " .. date("%m-%d %H:%M", d.run.out) or ", not been in yet",
            AD.holds and string.format("; %d step(s) of it first", AD.holds.n) or "; no step of it now")
    end
    return out
end
