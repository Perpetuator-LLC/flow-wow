-------------------------------------------------------------------------------
-- Flow - Quests/StartedQuest.lua
-- A quest that starts the moment you accept it: it leads the route, and its step says what to do (26.53.200).
--
-- Triage, 1 January: accepted beside the doctor, and two seconds later the route went to another quest 53 yards off. The
-- patients were dying meanwhile, and the step said only "15 Patients Saved!". It failed, and "abandon it and take it
-- again" came fifth, with the doctor still in sight.
--
--   SQ.First       from N:Options: the step of a quest that has begun goes first, until it's done or failed. Which quests
--                  begin at once is StartsNow.lua's one answer. Before a trip, an order you made and what you put first
--                  earlier; not before a step you put first since, nor one you skipped. For SQ.LEAD_SECS at most: an
--                  escort can be lost without the game marking the quest failed, and that mustn't lead for ever.
--   SQ.Mark        failed a short while ago and its giver near: that step is urgent (goal.urgentYards), and so is taking it
--                  again once you've abandoned it. Later only right beside them (26.53.201: logged in 18 yards from the doctor
--                  the next morning). Else it has its usual place. Flow abandons nothing.
--                  In professions mode for another profession it's off the route, as the mode's other quests are.
--   SQ.UseWords    what to use on whom, where the quest log's own words tell neither: "Use Triage Bandage on the soldiers,
--                  critically injured first". The order only where the quest's text gives one. For any quest done with a
--                  thing it gives you, one that starts at once or not.
--
-- ns.db.nav.started = { taken = { [quest] = { t, over } }, failed = { [quest] = when } }, for this character.
-------------------------------------------------------------------------------

local _, ns = ...
local SQ = {}
ns.startedQuest = SQ

SQ.BY = "started"        -- N:Options' word for it (RouteWatch.lua, MarkTip.lua, Beside.lua, RoundTrip.lua)
SQ.LEAD_SECS = 1800      -- seconds since you took it that it may lead
SQ.AGAIN_SECS = 900      -- seconds since it failed that taking it again is urgent
SQ.AGAIN_YARDS = 150     -- and how near its giver has to be
SQ.BESIDE_YARDS = 40     -- how near when it failed longer ago
SQ.ROW_MAX = 72          -- letters the line may have, without the quest's name

ns:PerCharacter("nav.started")
local function state()
    local nav = ns.db and ns.db.nav
    if not nav then return { taken = {}, failed = {} } end
    local s = nav.started or {}
    s.taken, s.failed = s.taken or {}, s.failed or {}
    nav.started = s
    return s
end
SQ.State = state
ns:Register("testAside", "a quest that has started", { of = function() return ns.db and ns.db.nav end, none = { "started" } })

-------------------------------------------------------------------------------
-- It leads
-------------------------------------------------------------------------------
-- What you put first, by name: what was there as you took the quest doesn't go before it, what came since does.
local function nameOf(entry) return tostring(entry.key or entry.quest or entry.dungeon) end

-- A quest was taken. kind: StartsNow's answer. -> true when it has begun
function SQ.Took(id, kind, now)
    local s = state()
    s.failed[id], s.taken[id] = nil, nil
    if not kind then return false end
    local over = {}
    for _, e in ipairs(ns.picks.List()) do over[nameOf(e)] = true end
    s.taken[id] = { t = now or time(), over = over }
    ns:Log("nav", string.format("quest %d has started: its step leads until it's done or failed", id))
    return true
end
ns:On("QUEST_ACCEPTED", function(a, b)
    local id = tonumber(b) or tonumber(a)   -- (questLogIndex, questID) on older clients, (questID) on newer
    if not id then return end
    local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and ns.api.Safe(C_QuestLog.GetTitleForQuestID(id)) or nil
    -- (What happens in it is kept: StartedLog.lua.)
    if SQ.Took(id, (ns.startsNow.Kind(id, title))) then ns.startedLog.Start(id, title) end
end)
-- It left your log. dropped: not handed in; a failed one is to be taken again now, however long ago it failed.
function SQ.Gone(id, dropped, now)
    local s = state()
    s.taken[id] = nil
    if s.failed[id] then s.failed[id] = dropped and (now or time()) or nil end
end
for _, ev in ipairs({ "QUEST_REMOVED", "QUEST_TURNED_IN" }) do
    ns:On(ev, function(id) if id then SQ.Gone(id, ev == "QUEST_REMOVED") end end)
end

-- Did it begin a short while ago? (Its steps aren't held for your level or for elites, and no cut takes them.)
function SQ.Running(id, now)
    local e = id and state().taken[id]
    return e ~= nil and (now or time()) - (e.t or 0) <= SQ.LEAD_SECS
end
-- The quest of a step that is its work: not its hand-in, nor the one to take it again.
function SQ.QuestOf(key)
    key = tostring(key or "")
    if key:find(":done$") or key:find(":failed$") then return nil end
    return tonumber(key:match("^(%d+):"))
end

-- Pure: the step that leads, or nil. goals: the route's; taken: state().taken; o = { now, lead (the step first now: of two
-- it stays), me, hidden, top (what you put first, the entry that leads) }
function SQ.Pick(goals, taken, o)
    if not next(taken) then return nil end
    local byKey, best, bestT, bestD = nil, nil, nil, nil
    for _, g in ipairs(goals) do
        local id = SQ.QuestOf(g.key)
        local e = id and taken[id]
        if e and o.now - (e.t or 0) <= SQ.LEAD_SECS and not g.blockedBy and not (o.hidden and o.hidden[g.key])
            and not (o.top and not (e.over and e.over[nameOf(o.top)])) then
            if not byKey then byKey = {}; for _, x in ipairs(goals) do byKey[x.key] = x end end
            local waits = false
            for _, dep in ipairs(g.deps or {}) do
                local d = byKey[dep]
                -- (A flight to it is the way there, not something that comes before it: FlightStep.lua.)
                if d and not (g.softDeps and g.softDeps[dep]) and d.flightFor ~= g.key then waits = true end
            end
            if not waits then
                local d = g.key == o.lead and -1 or math.huge
                for _, pt in ipairs(d ~= -1 and o.me and g.points or {}) do
                    if pt.wx and pt.cont == o.me.cont then d = math.min(d, ns.api.Dist(o.me.wx, o.me.wy, pt.wx, pt.wy)) end
                end
                if not best or e.t > bestT or e.t == bestT and d < bestD then best, bestT, bestD = g.key, e.t, d end
            end
        end
    end
    return best
end
-- From N:Options. top: the entry that leads what you put first, or nil.
function SQ.First(goals, top, me)
    local N = ns.nav
    return SQ.Pick(goals, state().taken, { now = time(), top = top, me = me, hidden = ns.db.nav.hidden,
        lead = N.plan and N.plan[1] and N.plan[1].goal and N.plan[1].goal.key or nil })
end
function SQ.Leads()
    local f = ns.routeWatch and ns.routeWatch.forced
    return f ~= nil and f.by == SQ.BY
end

-------------------------------------------------------------------------------
-- It failed, and who gives it is near
-------------------------------------------------------------------------------
-- As the steps are gathered (Nav.lua N:Collect): the one to take it again is urgent for a while.
function SQ.Mark(steps, now)
    now = now or time()
    local failed, there = state().failed, {}
    for _, g in ipairs(steps) do
        local key = tostring(g.key or "")
        local id = g.failed and tonumber(key:match("^(%d+):failed$"))
        if id then failed[id] = failed[id] or now; there[id] = true end
        id = id or tonumber(key:match("^pickup:(%d+)$"))
        if id and failed[id] and now - failed[id] <= SQ.AGAIN_SECS then
            g.urgentYards, g.again = SQ.AGAIN_YARDS, true
        elseif g.failed and there[id] then
            g.urgentYards, g.again = SQ.BESIDE_YARDS, nil
        elseif g.again then
            g.urgentYards, g.again = nil, nil
        end
    end
    -- (Long over, whether it was taken again or not.)
    for id, t in pairs(failed) do if not there[id] and now - t > 7 * 86400 then failed[id] = nil end end
end
-- The steps no cut takes off: a quest's that has begun, and one to take again right now. { [key] = 1 }, or nil
function SQ.Asked(steps)
    local taken, keys = state().taken, nil
    local PF = ns.profFocus
    for _, g in ipairs(steps) do
        local id = next(taken) and SQ.QuestOf(g.key)
        local again = g.again and g.failed and (not PF.On() or PF.Teaches(ns.focus.QuestOf(g.key)))
        if id and SQ.Running(id) or again then keys = keys or {}; keys[g.key] = 1 end
    end
    return keys
end

-- Yards from you to the nearest of a step's spots, or nil.
local function yardsTo(g)
    local me, best = ns.nav:PlayerPos(), nil
    for _, pt in ipairs(me and me.wx and g.points or {}) do
        if pt.wx and pt.cont == me.cont then
            local d = ns.api.Dist(me.wx, me.wy, pt.wx, pt.wy)
            if not best or d < best then best = d end
        end
    end
    return best
end
-- Why it comes first, without Ctrl (StepTip.lua).
function SQ.Now(g)
    if g.again or g.failed and g.urgentYards then
        local d = yardsTo(g)
        if not d or d > g.urgentYards then return nil end
        local who = g.npcs and g.npcs[1] or "whoever gives it"
        return g.failed and ("First, since you're still near " .. who .. ".") or ("It failed: take it again while you're near " .. who .. ".")
    end
    if SQ.Leads() and ns.routeWatch.forced.key == g.key then return "It started when you accepted it, so it comes first." end
    return nil
end
ns:Register("stepNote", "started", { rank = 25, now = SQ.Now })

-------------------------------------------------------------------------------
-- Pure: what to use on whom
-------------------------------------------------------------------------------
local function plural(w)
    if w:find("man$") then return (w:gsub("man$", "men")) end
    if w:find("[^aeiou]y$") then return (w:gsub("y$", "ies")) end
    if w:find("s$") or w:find("x$") or w:find("ch$") or w:find("sh$") then return w .. "es" end
    if w:find("l[fv]e?$") then return (w:gsub("fe?$", "ves")) end
    return w .. "s"
end
-- What all of them are, and what tells them apart: { "Injured Soldier", "Badly Injured Soldier" } -> "soldiers",
-- { "injured", "badly injured" }, "Soldier". nil when their names don't end the same.
function SQ.Kind(names)
    if #names < 2 then return nil end
    local noun, which = nil, {}
    for i, n in ipairs(names) do
        local rest, last = n:match("^(.-)%s*(%a+)$")
        if not last or noun and last ~= noun then return nil end
        noun, which[i] = last, rest:lower()
    end
    return plural(noun:lower()), which, noun
end

-- The order the quest's own text gives, or nil: each of them is named there, and where the first one is, it says that
-- there is an order. English words only; in another language there is no order, only who.
local CUES = { "fastest", "%f[%a]first%f[%A]", "followed by", "priority" }
function SQ.Order(text, names)
    if type(text) ~= "string" or #names < 2 then return nil end
    local s, byLength, at = text:lower(), {}, {}
    for _, n in ipairs(names) do byLength[#byLength + 1] = n end
    -- (The longest first, and taken out: "Injured Soldier" is in "Critically Injured Soldier" too.)
    table.sort(byLength, function(a, b) return #a > #b end)
    local left = s
    for _, n in ipairs(byLength) do
        local low, from = n:lower(), 1
        while true do
            local a, b = left:find(low, from, true)
            if not a then break end
            at[n] = at[n] or a
            left = left:sub(1, a - 1) .. ("#"):rep(#low) .. left:sub(b + 1)
            from = b + 1
        end
        if not at[n] then return nil end
    end
    local out = {}
    for i, n in ipairs(names) do out[i] = n end
    table.sort(out, function(a, b) return at[a] < at[b] end)
    local first = at[out[1]]
    local from = 1
    for i = first, 1, -1 do if s:sub(i, i):find("[%.!%?\n]") then from = i + 1 break end end
    local sentence = s:sub(from, (s:find("[%.!%?\n]", first) or #s + 1) - 1)
    for _, cue in ipairs(CUES) do if sentence:find(cue) then return out end end
    return nil
end

local function names(text, what)
    return what ~= nil and what ~= "" and tostring(text or ""):lower():find(what:lower(), 1, true) ~= nil
end
-- item: its name; who: { names }; words: the objective as the quest log has it; text: the quest's own text
-- -> the line (nil: the log's words name the item or them already ("Kodos tamed"), or it's too long), the order, or nil
function SQ.UseWords(item, who, words, text)
    if not item or #who == 0 then return nil end
    local order = SQ.Order(text, who)
    if names(words, item) then return nil, order end
    for _, n in ipairs(who) do if names(words, n) then return nil, order end end
    local kind, which, noun = SQ.Kind(who)
    if noun and names(words, noun) then return nil, order end
    local line = "Use " .. item .. " on " .. (kind and ("the " .. kind) or ns.quests.OrList(who))
    if order then
        local first = order[1]
        for i, n in ipairs(who) do if kind and n == first and which[i] ~= "" then first = which[i] end end
        line = line .. ", " .. first .. " first"
    end
    return #line <= SQ.ROW_MAX and line or nil, order
end

-- Goals.lua, for one of your own quests: its steps' words. goal.useOn = { item = name, who = { names }, words, have, need }
function SQ.Apply(goals, from, quest)
    local text
    for i = from, #goals do
        local g = goals[i]
        local u = g.useOn
        if u then
            text = text or table.concat(ns.startsNow.Texts(quest), "\n")
            local line, order = SQ.UseWords(u.item, u.who, u.words, text)
            g.details = g.details or {}
            if order then g.details[#g.details + 1] = "In this order: " .. table.concat(order, ", then ") .. "." end
            -- (HowTo.lua had the data's own instruction for it: that's the line.)
            if line and not (g.how and not g.how.done) then
                local count = (u.need or 0) > 1 and (" " .. ns.ProgressText(string.format("%d/%d", u.have or 0, u.need))) or ""
                g.text = (g.title and (g.title .. ": ") or "") .. line .. count
                -- What it asks in all ("save 15 before 6 of them die"): the quest's first lines.
                local says = text:match("^%s*([^\n]+)")
                if says and says ~= u.words then g.details[#g.details + 1] = "The quest: " .. says end
            end
        end
    end
end
