-------------------------------------------------------------------------------
-- Flow - Quests/DefendQuest.lua
-- A quest where you keep someone alive through waves of attackers: its step says so, in order (26.53.232).
--
-- "I think adding some instruction in there, a little clearer about what I need to do, or where I need to go, would help."
-- The step said "Use the cannon (Defend Shakes O'Breen)", the arrow stayed at the cannon while seven naga went for him, and
-- he was dead 102 seconds after the quest was taken.
--
-- Whom you protect is read from the quest's own words ("Protect ... from", "Defend ..."), and what you use and where from
-- the quest data's instruction (HowTo.lua), both as the game runs: nothing here is about one certain quest. Then:
--   * the step: "Keep Shakes O'Breen alive: use the cannon as the attackers come, and kill any that get through";
--   * the arrow: at the thing until it's used, and at the one you protect while attackers are on them (StartedLog.lua sees both);
--   * its row in the Flow Tracker: their health where the game says it, and which wave it is, from the second on;
--   * the quest's page, before you accept: the same, how far the thing is and which way, and the waves seen before.
-- English words only: in another language, or with no such words, the step stays as it was. Escorts have their own.
-------------------------------------------------------------------------------

local _, ns = ...
local DQ = {}
ns.defendQuest = DQ

DQ.ROW_MAX = 96     -- letters a row may have (as HowTo.lua's)
DQ.LATCH = 10       -- seconds the arrow stays on the one you protect after the last attacker was on them
DQ.ASK = 5          -- seconds before a quest that has nobody to protect is looked at again
DQ.BESIDE = 8       -- yards: this near, there's no way there to say

local function lowerFirst(s) return s:sub(1, 1):lower() .. s:sub(2) end

-------------------------------------------------------------------------------
-- Pure: whom you protect
-------------------------------------------------------------------------------
local VERBS = { protect = true, defend = true }
local PRONOUN = { him = true, her = true, them = true, it = true, me = true, us = true }
local ENDS = { " from ", " while ", " until ", " against ", " during ", " as ", " at ", " in ", " on ", " and ", " for ", " when ", " so ", " by ",
               " near ", " if ", " to ", " with ", ", ", ": ", " %(" }
-- texts: the quest's; people: the names of those who give it or take it and who its instructions are about
-- -> the name, and whether it's one of those people; or nil
function DQ.Whom(texts, people)
    for _, text in ipairs(texts or {}) do
        for s in tostring(text):gmatch("[^%.!%?\n|]+") do
            s = s:gsub("^[^%a]+", ""):gsub("^[Tt]hen ", ""):gsub("^[Aa]nd ", ""):gsub("[%s:]*%d+%s*/%s*%d+%s*$", ""):gsub("%s+$", "")
            local verb, rest = s:match("^(%a+)%s+(.+)$")
            if verb and VERBS[verb:lower()] then
                local first = #rest + 1
                for _, e in ipairs(ENDS) do first = math.min(first, rest:find(e) or first) end
                rest = rest:sub(1, first - 1)
                for _, n in ipairs(people or {}) do if rest:find(n, 1, true) then return n, true end end
                if PRONOUN[rest:lower()] then
                    if #(people or {}) == 1 then return people[1], true end
                elseif #rest >= 3 and #rest <= 40 then return rest, false end
            end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------
-- a = { who, person, lead = "Use the cannon" (nil: nothing to use) }; on: attackers are on them now -> the row
function DQ.Row(a, on)
    local head = (a.person and "Keep " or "Protect ") .. a.who .. (a.person and " alive: " or ": ")
    local ways
    if on then ways = { "kill what's attacking now", "kill the attackers" }
    elseif a.lead then
        local lead = lowerFirst(a.lead)
        ways = { lead .. " as the attackers come, and kill any that get through", lead .. " as they come, and kill any that get through",
                 lead .. ", and kill any that get through", lead }
    else ways = { "kill the attackers as they come" } end
    for _, w in ipairs(ways) do if #head + #w <= DQ.ROW_MAX then return head .. w end end
    return head:sub(1, -3)
end
-- The quest's page, before you accept. far = { yards, side } to the thing (either may be nil); seen: StartedLog.lua's words
function DQ.PageWords(a, far, seen)
    local out = a.person and ("You keep " .. a.who .. " alive: ") or ("You protect " .. a.who .. ": ")
    if a.lead then
        out = out .. lowerFirst(a.lead)
        if far and far.yards and far.yards > DQ.BESIDE then
            out = out .. string.format(", %d yd%s from here. Go straight there once you accept.", far.yards, far.side and (" " .. far.side) or "")
        elseif far and far.yards then out = out .. ", right here."
        else out = out .. " as the attackers come." end
    else out = out .. "kill the attackers as they come." end
    return out .. (seen and (" Seen before: " .. seen .. ".") or "")
end

-------------------------------------------------------------------------------
-- A quest's data, read once
-------------------------------------------------------------------------------
DQ.known = {}   -- [quest] = About's answer
DQ.none = {}    -- [quest] = when it had none: asked again after DQ.ASK seconds (the log has words the data may not)
ns:Register("testAside", "quests where you protect someone", { of = function() return DQ end, none = { "was", "said" }, empty = { "known", "none" } })

-- raw: the data's record; get(kind, id): another one's; points(tables): map spots; words: your quest log's lines, or nil
-- -> { who, person, spots = { where they stand }, lead, things = { names }, points = { where it's used } }, or nil
function DQ.Read(raw, get, points, words)
    local texts = ns.startsNow.Texts(raw, words)
    if ns.startsNow.Of({ raw = raw, page = words }) ~= "event" then return nil end
    local people, spawns, listed = {}, {}, {}
    local function person(id)
        local npc = id and get("GetNPC", id)
        if npc and npc.name and not listed[npc.name] then
            listed[npc.name] = true
            people[#people + 1] = npc.name
            spawns[npc.name] = npc.spawns
        end
    end
    for _, id in ipairs(type(raw.Starts) == "table" and raw.Starts.NPC or {}) do person(id) end
    for _, id in ipairs(ns.quests.FinisherOf(raw).NPC or {}) do person(id) end
    local H = ns.howTo
    local parts = H.Read(raw)
    for _, p in ipairs(parts) do if p.kind == "monster" then for _, id in ipairs(p.ids) do person(id) end end end
    local who, known = DQ.Whom(texts, people)
    if not who then return nil end
    local a = { who = who, person = known, things = {}, points = {}, spots = known and spawns[who] and points({ spawns[who] }) or {} }
    local tools = {}
    local function tool(id)
        local item = id and id ~= 0 and get("GetItem", id)
        if item and item.name then tools[#tools + 1] = { id = id, name = item.name } end
    end
    for _, id in ipairs(ns.quests.SourceItems(raw)) do tool(id) end
    tool(tonumber(raw.sourceItemId))
    local ICON = ns.questGivers.ICON
    for _, p in ipairs(parts) do
        local lead, _, doing = H.Lead(p, tools, function(n) return listed[n] end)
        if doing and lead and p.icon ~= ICON.slay and p.icon ~= ICON.talk and not a.lead then
            a.lead, a.at = lead, p.at
            for i, n in ipairs(p.names) do a.things[i] = n end
            if #p.spawns > 0 then a.points = points(p.spawns) end
        end
    end
    return a
end
function DQ.About(id)
    if DQ.known[id] then return DQ.known[id] end
    local now = GetTime()
    if DQ.none[id] and now - DQ.none[id] < DQ.ASK then return nil end
    local Q = ns.quests
    local raw = Q:QuestieGet("GetQuest", id)
    if not raw then return nil end   -- (the quest data isn't there yet: asked again)
    local words = {}
    for i, o in ipairs(Q.Objectives(id) or {}) do words[i] = ns.api.Safe(o.text) end
    local ok, a = pcall(DQ.Read, raw, function(kind, n) return Q:QuestieGet(kind, n) end, function(tables) return (Q.SpreadPoints(tables, 20, {})) end, words)
    if not ok then ns:Log("quests", "whom quest " .. id .. " has you protect: " .. tostring(a)) end
    a = ok and a or nil
    DQ.known[id], DQ.none[id] = a, not a and now or nil
    return a
end

-------------------------------------------------------------------------------
-- Its step
-------------------------------------------------------------------------------
-- Attackers on the one you protect, or a moment ago? (The arrow doesn't swing with each of them.)
function DQ.On(id)
    local live = ns.startedLog.live
    return live ~= nil and live.quest == id and live.onAt ~= nil and live.t - live.onAt <= DQ.LATCH
end

-- Goals.lua, for one of your own quests, after HowTo.lua and StartedQuest.lua. env: HowTo.lua's.
function DQ.Apply(goals, from, quest, q, env)
    if q.complete then return end
    local words = {}
    for i, o in ipairs(q.objectives or {}) do words[i] = o.text end
    local a = DQ.Read(quest, env.get, env.points, words)
    if not a then return end
    for i = from, #goals do
        local g = goals[i]
        local own = tostring(g.key):match("^" .. q.id .. ":(%w+)$")
        local obj = own and q.objectives[tonumber(own) or 0]
        -- (With more than one objective, only the line that's about them: the rest are work of their own.)
        if obj and (#q.objectives == 1 or obj.type == "event" or DQ.Whom({ obj.text }, { a.who })) or own == "wp" and #(q.objectives or {}) <= 1 then
            local used = g.how and g.how.done or ns.startedLog.Spent(q.id)
            local on = DQ.On(q.id)
            local now = { who = a.who, person = a.person, lead = not used and a.lead or nil }
            g.text, g.guard = DQ.Row(now, on), q.id
            if (on or used) and #a.spots > 0 then g.points, g.known, g.area, g.roams = a.spots, nil, nil, nil end
            g.details = g.details or {}
            local seen = ns.startedLog.Seen(q.id)
            local add = { "It starts the moment you accept it." .. (obj and obj.text and obj.text ~= "" and (" Your quest log: " .. obj.text .. ".") or "") }
            local waves = ns.startedLog.SeenWords(seen)
            if waves then add[#add + 1] = "Seen before: " .. waves .. "." end
            if a.lead then
                add[#add + 1] = (a.things[1] or a.lead) .. ": use it once attackers are there, not before. " .. (seen and seen.again
                    and string.format("It was used again after %d seconds.", seen.again) or "It may work only once: Flow doesn't know yet how soon it can be used again.")
            end
            for _, l in ipairs(add) do g.details[#g.details + 1] = l end
        end
    end
end

-- Their health and the wave, for its row; nil with nothing to say.
function DQ.LiveWords(id)
    local live = ns.startedLog.live
    if not live or live.quest ~= id then return nil end
    local out = {}
    if live.hp and live.t - live.hpAt <= ns.startedLog.FRESH then out[1] = string.format("%d%% health", math.max(5, math.floor(live.hp * 20 + 0.5) * 5)) end
    if #live.run.waves > 1 then out[#out + 1] = ns.startedLog.Nth(#live.run.waves) end
    return #out > 0 and table.concat(out, ", ") or nil
end
-- What a step's row ends with (Nav.lua N:FormatStop), or nil.
function DQ.Tail(goal)
    if goal.guard then return DQ.LiveWords(goal.guard) end
    return goal.failed and goal.failWhy and goal.failWhy.short or nil
end
-- After each look (StartedLog.lua): the arrow's place is another, or the row says something else.
function DQ.Changed(id)
    local now = (DQ.On(id) and "attacked" or "not attacked") .. (ns.startedLog.Spent(id) and ", its thing used" or "")
    if now ~= (DQ.was or "not attacked") then
        DQ.was = now
        ns.calm.Stir()   -- (the buttons too: an attack on someone else is no event of yours)
        ns.nav.GotIt("the one you protect: " .. now)
    end
    local words = DQ.LiveWords(id)
    if words ~= DQ.said then
        DQ.said = words
        if ns.routeTracker then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
    end
end

-------------------------------------------------------------------------------
-- The quest's page, before you accept (StartsNow.lua SN.PageLine)
-------------------------------------------------------------------------------
function DQ.PageLine(id)
    local a = id and DQ.About(id)
    if not a then return nil end
    local far
    local me = #a.points > 0 and ns.nav:PlayerPos()
    if me then
        local near, yards
        for _, pt in ipairs(a.points) do
            local d = ns.howTo.Apart({ me }, { pt })
            if d and (not yards or d < yards) then near, yards = pt, d end
        end
        if near then far = { yards = math.floor(yards + 0.5), side = ns.giverEnds.Side(near, me) } end
    end
    return DQ.PageWords(a, far, ns.startedLog.SeenWords(ns.startedLog.Seen(id)))
end
