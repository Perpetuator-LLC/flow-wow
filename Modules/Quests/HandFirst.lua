-------------------------------------------------------------------------------
-- Flow - Quests/HandFirst.lua (26.53.166)
-- A quest's mob that isn't there until you hand something in: get the things, hand them in, then kill it.
--
-- "It just says kill Mokk the Savage for a Heart of Mokk, but it's not reading ahead where I need to bring the witch doctor
-- the gorilla fangs. So it should be tracking that." Mokk only comes when Witch Doctor Unbagwa calls him up, and he does
-- that for Gorilla Fangs, in a second quest you can hand in as often as you like. Flow keeps repeatable hand-ins off the
-- route (Repeatables.lua), so the step led to an empty cave.
--
-- How Flow tells (HF.LinksOf, from the quest data as it's read in the game, nothing of it kept here):
--   * the hand-in is repeatable, and the data files it under your quest (its childQuests);
--   * and your quest's mob (to kill, or the only one with what it asks for) has one single spot, right beside whoever
--     takes the hand-in: someone to talk to, or a thing to click.
-- One the data can't tell is registered:
--   ns:Register("handFirst", <your quest>, {
--       hand = 349,                 -- the quest it's handed in for
--       objective = 1, calls = "Mokk the Savage", mob = 1514,   -- only where the data doesn't tell
--       takes = { [2799] = 10 },    -- how many, as seen in the game (26.53.169)
--       about = { [2799] = 10 },    -- how many, where nobody has seen it: shown as "about"
--       waves = { mobs = { 1511 }, text = "..." },   -- (26.53.169) others that come before it: in sight, it's still to come
--       note = "...",               -- a line for the steps
--   })
--
-- What comes of it:
--   * its things are among what the quest needs first (ns.quests.SourceItems): steps to get them, out of the bank, at the
--     auction house, the sign and the tooltip's line on the mobs that drop them (NeedsFirst.lua's NF.ToFind). Your bags keep them while the objective is open (HF.Kept).
--   * "<quest>:hand:<hand-in>": the step at whoever takes them; the kill waits for it.
--   * called up (you handed in, or the mob is in sight alive): the kill is free, the steps before it are gone. Not seen for
--     HF.UP_SECS, or dead for HF.LOOT_SECS and the objective still open: they start again.
--   * how many it takes: the hand-in's own page once you've had it open, the game's words for that quest, the quest data's
--     words, and last what's registered.
-- Flow never hands them in for you.
--
-- (26.53.168) What happened is kept (quests.handStory, this character's, the last HF.STORY): the page's number, the hand-in and
-- what it took, the mob seen, dead, gone, the objective done, each with the route's first step then and HF.SETTLE seconds
-- later. In the diagnostics under "hand-in first".
-------------------------------------------------------------------------------

local _, ns = ...
local HF = {}
ns.handFirst = HF

HF.BESIDE = 0.6      -- the mob's spot and whoever calls it up: this near, in hundredths of the zone's map
HF.UP_SECS = 300     -- called up, or it or one that comes before it last seen, this long ago: gone again
HF.LOOT_SECS = 60    -- lying dead this long with the objective still open: someone else's
HF.NONE = {}
HF.STORY = 40        -- lines of what happened that are kept
HF.SETTLE = 4        -- what the route says after each, this many seconds later

HF.watch = {}        -- [mob's number] = { ["quest:objective"] = its link }: looked for while that is to do

HF.wasOpen = {}      -- ["quest:objective"] = it was still to do when last looked at

local safe = function(v) return ns.api.Safe(v) end

-- (From a combat log of 31 December 2026: gorillas at once, then Konda with more, then Mokk with more, 2 min 17 s after the
-- first in one run and 45 s in the next. All 10 fangs were gone.)
ns:Register("handFirst", 348, { hand = 349, takes = { [2799] = 10 },
    waves = { mobs = { 1511, 1516 }, text = "Enraged gorillas come first, then Konda, and Mokk last, after a minute or two." } })

-------------------------------------------------------------------------------
-- Pure: which hand-in calls up which mob
-------------------------------------------------------------------------------
-- The one spot of a mob: zone, x, y; nil when it has none, or more. spawns: the quest data's { [zone] = { { x, y }, ... } }
function HF.OneSpot(spawns)
    local zone, spot
    for z, list in pairs(type(spawns) == "table" and spawns or HF.NONE) do
        for _, p in pairs(type(list) == "table" and list or HF.NONE) do
            if spot then return nil end
            zone, spot = z, p
        end
    end
    local x, y = spot and tonumber(spot[1]), spot and tonumber(spot[2])
    if not (x and y) or x < 0 then return nil end   -- (-1, -1: inside a dungeon, no spot)
    return zone, x, y
end
function HF.Beside(mob, giver)
    local zone, x, y = HF.OneSpot(mob)
    for _, p in pairs(zone and type(giver) == "table" and type(giver[zone]) == "table" and giver[zone] or HF.NONE) do
        local gx, gy = tonumber(p[1]), tonumber(p[2])
        if gx and gy and math.abs(gx - x) <= HF.BESIDE and math.abs(gy - y) <= HF.BESIDE then return true end
    end
    return false
end

local function has(list, v)
    for _, x in pairs(type(list) == "table" and list or HF.NONE) do if x == v then return true end end
    return false
end
-- The mob an objective is about: the one to kill, or the only one that has what it asks for. -> its number, or nil
function HF.MobOf(od, get, child)
    if od.Type == "monster" then return od.Id end
    if od.Type ~= "item" then return nil end
    local item = get("GetItem", od.Id)
    local drops = item and item.npcDrops
    if type(drops) ~= "table" or #drops ~= 1 or #(item.objectDrops or HF.NONE) > 0 then return nil end
    if has(ns.quests.RewardsOf(item, od.Id), child) then return nil end   -- (the hand-in itself gives it)
    return drops[1]
end

-- raw: your quest as the data has it; o: { get(kind, id), friendly(npc), def (what's registered) }
-- -> { { parent, child, name, objective, mob, calls, item (what the mob has), who = { name, thing, spawns }, takes = { items }, known, about, waves, note } }
function HF.LinksOf(raw, o)
    local out, get = {}, o.get
    local def = o.def
    local children = {}
    for _, id in pairs(type(raw.childQuests) == "table" and raw.childQuests or HF.NONE) do children[#children + 1] = id end
    if def and not has(children, def.hand) then children[#children + 1] = def.hand end
    for _, id in ipairs(children) do
        local child = get("GetQuest", id)
        local mine = def and def.hand == id and def or nil
        if child and ns.repeatables.Is(child) then
            local givers = {}
            local starts = type(child.Starts) == "table" and child.Starts or HF.NONE
            for _, n in ipairs(starts.NPC or HF.NONE) do
                local npc = get("GetNPC", n)
                if npc and npc.name and o.friendly(npc) then givers[#givers + 1] = { name = npc.name, spawns = npc.spawns } end
            end
            for _, n in ipairs(starts.GameObject or HF.NONE) do
                local thing = get("GetObject", n)
                if thing and thing.name then givers[#givers + 1] = { name = thing.name, spawns = thing.spawns, thing = true } end
            end
            local function link(i, mob, calls, who)
                out[#out + 1] = { parent = raw.Id, child = id, name = child.name, objective = i, mob = mob, calls = calls, who = who,
                    item = raw.ObjectiveData and raw.ObjectiveData[i] and raw.ObjectiveData[i].Type == "item" and raw.ObjectiveData[i].Id or nil,
                    takes = ns.repeatables.Takes(child), words = ns.questGivers.Text(child), known = mine and mine.takes, about = mine and mine.about, waves = mine and mine.waves, note = mine and mine.note }
            end
            local before = #out
            for i, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or HF.NONE) do
                local mob = type(od) == "table" and HF.MobOf(od, get, id)
                local npc = mob and get("GetNPC", mob)
                for _, who in ipairs(npc and npc.name and givers or HF.NONE) do
                    if HF.Beside(npc.spawns, who.spawns) then link(i, mob, npc.name, who) break end
                end
            end
            if #out == before and mine and mine.calls and givers[1] then link(mine.objective or 1, mine.mob, mine.calls, givers[1]) end
        end
    end
    return out
end

-- Is it up? s: { at = handed in, seen = last in sight alive, dead = seen dead }
function HF.UpAt(s, now)
    if type(s) ~= "table" then return false end
    if s.dead then return now - s.dead < HF.LOOT_SECS end
    return now - HF.LastOf(s) < HF.UP_SECS
end
-- When it was called up, or it or one that comes before it was last seen.
function HF.LastOf(s) return math.max(s.at or 0, s.seen or 0, s.wave or 0) end

-- How many of an item the game's objectives for the hand-in ask for, or nil. objs: { { text, type, numRequired } }; only: it takes one thing
function HF.Asked(objs, name, only)
    for _, o in ipairs(type(objs) == "table" and objs or HF.NONE) do
        local n, text = tonumber(safe(o.numRequired)), safe(o.text)
        local named = type(text) == "string" and type(name) == "string" and text:lower():find(name:lower(), 1, true) ~= nil
        if n and n > 0 and (named or only and #objs == 1 and safe(o.type) == "item") then return n end
    end
    return nil
end

-- "10 Gorilla Fang", "about 10 Gorilla Fang", "Gorilla Fang". things: { { name, want, sure } }
function HF.Things(things)
    local out = {}
    for i, t in ipairs(things) do
        out[i] = (t.want and ((t.sure and "" or "about ") .. t.want .. " ") or "") .. t.name
    end
    return ns.quests.AndList(out)
end
-- "Witch Doctor Unbagwa: hand in 10 Gorilla Fang to call up Mokk the Savage"
-- calls: the mobs, in words (nil: the link's)
function HF.Text(link, things, calls)
    local who = link.who.name
    calls = calls or link.calls
    if #things == 0 then
        return link.who.thing and string.format("Click %s to call up %s", who, calls) or string.format("%s: have them call up %s", who, calls)
    end
    local text = string.format("%s: hand in %s to call up %s", who, HF.Things(things), calls)
    if #text <= ns.howTo.ROW_MAX then return text end
    return string.format("%s: hand in %d things to call up %s", who, #things, calls)
end

-------------------------------------------------------------------------------
-- From the game and the quest data
-------------------------------------------------------------------------------
-- (Their own functions: the tests stand in for them.)
function HF.Get(kind, id) return ns.quests:QuestieGet(kind, id) end
function HF.Objectives(id) return ns.stepTip.Objectives(id) end
function HF.Page() return ns.filledCrates.PageItems() end
local function friendly(npc) return ns.places.FriendlyTo(npc.friendlyToFaction, UnitFactionGroup("player")) end

-- The hand-ins that call up this quest's mobs. (Kept by the record itself: it doesn't change.)
local known = setmetatable({}, { __mode = "k" })
function HF.Links(raw)
    if type(raw) ~= "table" or not raw.Id then return HF.NONE end
    local def = ns:Get("handFirst", raw.Id)
    if not def and (type(raw.childQuests) ~= "table" or next(raw.childQuests) == nil) then return HF.NONE end
    local links = known[raw]
    if not links then
        local whole = true   -- (read before all of the quest data is in: asked again)
        links = HF.LinksOf(raw, { def = def, friendly = friendly, get = function(kind, id)
            local r = HF.Get(kind, id)
            if r == nil then whole = false end
            return r
        end })
        if whole then known[raw] = links end
    end
    return links
end

local function db(name)
    local q = ns.db.quests
    q[name] = q[name] or {}
    return q[name]
end
local function keyOf(link) return link.parent .. ":" .. link.objective end

-- Is the objective still to do? (Of a quest that isn't in your log: yes, it would be.)
function HF.Open(link)
    if not ns.quests:InLog(link.parent) then return true end
    local ok, objs = pcall(HF.Objectives, link.parent)
    local o = ok and type(objs) == "table" and objs[link.objective]
    return not (o and safe(o.finished) == true)
end
function HF.IsUp(link) return ns.quests:InLog(link.parent) and HF.UpAt(db("calledUp")[keyOf(link)], time()) end

local function items(raw, want)
    local out
    for _, link in ipairs(HF.Links(raw)) do
        -- (Taken already, which the game does for some: its own steps stand.)
        if want(link) and HF.Open(link) and not ns.quests:InLog(link.child) then
            for _, id in ipairs(link.takes) do
                out = out or {}
                if not has(out, id) then out[#out + 1] = id end
            end
        end
    end
    return out or HF.NONE
end
-- What's to be got for a hand-in now (not while the mob is up); and what your bags keep as long as the objective is open.
function HF.Items(raw) return items(raw, function(link) return not HF.IsUp(link) end) end
function HF.Kept(raw) return items(raw, function() return true end) end
-- What you've handed in for a mob that's up now. -> { [item] = true }
function HF.Paid(raw)
    local out
    for _, link in ipairs(HF.Links(raw)) do
        if HF.IsUp(link) then
            out = out or {}
            for _, id in ipairs(link.takes) do out[id] = true end
        end
    end
    return out or HF.NONE
end

-- How many of it the hand-in takes. -> number or nil, sure
function HF.Number(link, id)
    local page = db("handTakes")[link.child]
    if page and page[id] then return page[id], true end
    local item = HF.Get("GetItem", id)
    local name = item and item.name
    local n = HF.Asked(ns.writs.Objectives(link.child), name, #link.takes == 1)
    if n then return n, true end
    n = ns.needsFirst.Want(link.words, name)
    if n > 1 then return n, true end
    if link.known and link.known[id] then return link.known[id], true end
    return link.about and link.about[id] or nil, false
end
-- The same for a quest's item, where a hand-in takes it. -> number or nil, sure, link
function HF.Want(raw, id)
    for _, link in ipairs(HF.Links(raw)) do
        if has(link.takes, id) then
            local n, sure = HF.Number(link, id)
            return n, sure, link
        end
    end
    return nil
end

-- The links of your log: fn(link).
function HF.Each(fn)
    for id in pairs(ns.quests:LogIds() or HF.NONE) do
        for _, link in ipairs(HF.Links(HF.Get("GetQuest", id))) do fn(link) end
    end
end
-- Does a quest of your log need this hand-in now?
function HF.Uses(child)
    local yes = false
    HF.Each(function(link) yes = yes or link.child == child and HF.Open(link) end)
    return yes
end
-- An NPC's repeatable hand-ins (Repeatables.lua) without those a quest of yours has its own step for.
function HF.Others(groups)
    local out = {}
    for _, g in ipairs(groups or HF.NONE) do
        local quests = {}
        for _, q in ipairs(g.quests) do if not HF.Uses(q.id) then quests[#quests + 1] = q end end
        if #quests > 0 then g.quests = quests; out[#out + 1] = g end
    end
    return out
end

-------------------------------------------------------------------------------
-- The steps (Goals.lua, once a quest's are made and worded)
-------------------------------------------------------------------------------
local function addLines(goal, at, lines)
    goal.details = goal.details or {}
    for i, l in ipairs(lines) do table.insert(goal.details, math.min(at + i - 1, #goal.details + 1), l) end
end

-- goals[from..]: this quest's steps; points(spawn tables): their places
function HF.Apply(goals, from, quest, q, points)
    if q.complete then return end
    local first, kills = {}, {}   -- one hand-in may call up two (the Seal of the Earth: Blacklash and Hematus): one step for it
    local by = {}
    for i = from, #goals do by[goals[i].key] = goals[i] end
    for _, link in ipairs(HF.Links(quest)) do
        local o = (q.objectives or HF.NONE)[link.objective]
        local killKey = q.id .. ":" .. link.objective
        local kill = by[killKey] or by[q.id .. ":wp"]
        if kill and o and not o.finished then
            if link.mob and ns.quests:InLog(q.id) then
                HF.watch[link.mob] = HF.watch[link.mob] or {}
                HF.watch[link.mob][keyOf(link)] = link
                for _, m in ipairs(link.waves and link.waves.mobs or HF.NONE) do
                    HF.watch[m] = HF.watch[m] or {}
                    HF.watch[m][keyOf(link)] = link
                end
            end
            kill.deps = kill.deps or {}
            if ns.quests:InLog(link.child) then
                table.insert(kill.deps, link.child .. ":done")
                addLines(kill, 2, { string.format("%s comes when you hand in %s: that first.", link.calls, tostring(link.name)) })
            elseif HF.IsUp(link) then
                addLines(kill, 2, { string.format("%s has been called up: stay there.%s Not seen for %d minutes: Flow starts over.", link.calls,
                    link.waves and (" " .. link.waves.text) or "", HF.UP_SECS / 60) })
            else
                local all = kills[link.child]
                if not all then
                    all = { link = link, names = {} }
                    kills[link.child] = all
                    first[#first + 1] = all
                end
                all[#all + 1] = kill
                if not has(all.names, link.calls) then all.names[#all.names + 1] = link.calls end
            end
        end
    end
    for _, all in ipairs(first) do HF.Steps(goals, from, q, all, by, points) end
end

-- (26.53.169) What to know before you do it: "all three gorillas were hit by someone else first, and the fangs were gone."
-- things: HF.Things'; calls: the mobs, in words
function HF.Warning(link, things, calls)
    local one = #things == 1 and things[1].sure and things[1].want
    local uses = #things > 0 and (one and one > 1 and string.format("This uses up all %d. ", one) or "This uses up what you hand in. ") or ""
    return string.format("%s%sSomeone else near by after %s? Group up first.", uses, link.waves and (link.waves.text .. " ") or "", calls)
end
-- all: the steps one hand-in opens, { link (the hand-in), names = the mobs it calls up }
function HF.Steps(goals, from, q, all, by, points)
    local link, kill = all.link, all[1]
    local calls = ns.quests.AndList(all.names)
    local key = q.id .. ":hand:" .. link.child
    local things, lines, deps, lacking = {}, {}, {}, {}
    local unsure = false
    for _, id in ipairs(link.takes) do
        local item = HF.Get("GetItem", id)
        local want, sure = HF.Number(link, id)
        local name = item and item.name or ns.itemName.InStep(id)
        things[#things + 1] = { name = name, want = want, sure = sure }
        unsure = unsure or not sure
        local have, get = ns.needsFirst.Have(id), by[q.id .. ":item:" .. id]
        lines[#lines + 1] = want and string.format("You carry %d of %s%d %s.", have, sure and "" or "about ", want, name)
            or string.format("You carry %d %s.", have, name)
        if get then
            deps[#deps + 1] = get.key
            ns.needsFirst.after[get.key] = key
        end
        for i = from, #goals do
            if goals[i].fetch and goals[i].fetch[id] then deps[#deps + 1] = goals[i].key; get = goals[i] end
        end
        if not get and have < (sure and want or 1) then lacking[#lacking + 1] = name end
    end
    local text = HF.Text(link, things, calls)
    local pts = points({ link.who.spawns })
    local goal = {
        key = key, points = pts, npcs = { link.who.name }, thing = link.who.thing, title = kill.title, level = kill.level,
        kind = "talk", text = text, deps = deps, calls = calls,
        details = { "Quest: " .. tostring(kill.title or "?"),
            string.format("%s %s there until called up here. Next: %s.", calls, #all.names > 1 and "aren't" or "isn't", tostring(kill.text)) },
    }
    local d = goal.details
    for _, l in ipairs(lines) do d[#d + 1] = l end
    if unsure then d[#d + 1] = string.format("Flow isn't sure how many it takes: open the page at %s once and Flow goes by that.", link.who.name) end
    d[#d + 1] = HF.Warning(link, things, calls)
    d[#d + 1] = (#things > 0 and "You hand them in yourself: Flow never does. " or "") .. "Should the mob get away, it can be done again."
    if link.note then d[#d + 1] = link.note end
    if #pts == 0 then
        goal.blockedBy, goal.blockedShort = "Flow doesn't know where " .. link.who.name .. " is.", ns.nav.NO_SPOT
    elseif #lacking > 0 then
        goal.blockedBy = string.format("you need %s first, and the quest data doesn't say where that's found", ns.quests.AndList(lacking))
        goal.blockedShort = #lacking == 1 and "needs " .. lacking[1] or string.format("needs %d things first", #lacking)
    elseif kill.heldAt then
        -- (Too hard for now: nothing to call it up for.)
        goal.heldAt, goal.heldWhy, goal.heldWith, goal.heldTo = kill.heldAt, kill.heldWhy, kill.target, kill.heldTo
        goal.blockedBy = string.format("it calls up %s, and that waits: back on the route at level %d (or in a group)", calls, kill.heldAt)
        goal.blockedShort = kill.blockedShort
    end
    goals[#goals + 1] = goal
    ns.needsFirst.after[key] = kill.key
    for _, id in ipairs(link.takes) do
        local get = by[q.id .. ":item:" .. id]
        if get then addLines(get, 2, { string.format("For this: %s. Then: %s.", text, tostring(kill.text)) }) end
    end
    local line = string.format("Not there until called up. First: %s. If you see it there already, target it and go ahead.", text)
    for _, g in ipairs(all) do
        if not has(g.deps, key) then
            table.insert(g.deps, key)
            g.after = "it's called up"
            addLines(g, 2, { line })
        end
    end
end

-------------------------------------------------------------------------------
-- What happened, for the diagnostics
-------------------------------------------------------------------------------
function HF.Later(secs, fn) ns.perf.Later(secs, fn) end   -- (tests)
-- The route's first step and, where it's another, the arrow's.
function HF.RouteSays()
    local N = ns.nav
    local first, cur = N.plan and N.plan[1], N.current
    first, cur = first and first.goal, cur and cur.goal
    local text = first and tostring(first.text) or "nothing"
    if cur and first and cur.key ~= first.key then text = text .. " (the arrow: " .. tostring(cur.text) .. ")" end
    return text
end
-- then_(entry): what's known only once it has settled
function HF.Note(what, then_)
    local list = db("handStory")
    local last = list[#list]
    if last and last.what == what and time() - last.at < 60 then return last end   -- (the same again)
    local e = { at = time(), what = what, before = HF.RouteSays() }
    list[#list + 1] = e
    while #list > HF.STORY do table.remove(list, 1) end
    HF.Later(HF.SETTLE, function()
        if then_ then then_(e) end
        e.after = HF.RouteSays()
        ns:Log("quests", "hand-in first: " .. e.what .. (e.took and (", " .. e.took) or "") .. "; the route: " .. e.before .. (e.after ~= e.before and (" > " .. e.after) or ", as before"))
    end)
    return e
end

-------------------------------------------------------------------------------
-- The moment it changes
-------------------------------------------------------------------------------
function HF.Changed(why)
    ns:Log("quests", "hand-in first: " .. why)
    ns.nav.GotIt("hand-in first: " .. why)
    if ns.questMarks.Again then ns.questMarks.Again() end
end

-- Gone again, when nothing was seen of it: then the steps start over. (In sight all the time it sends no event: looked at first.)
local function recheck(link)
    local s = db("calledUp")[keyOf(link)]
    if not s then return end
    if not s.dead then HF.LookAround() end
    local left = s.dead and s.dead + HF.LOOT_SECS - time() or HF.LastOf(s) + HF.UP_SECS - time()
    if left > 0 then return HF.Wait(link, left) end
    db("calledUp")[keyOf(link)] = nil
    if ns.quests:InLog(link.parent) and HF.Open(link) then
        HF.Note(link.calls .. (s.dead and " died, and the objective is still open" or " not seen for a while") .. ": from the start again")
        HF.Changed(link.calls .. (s.dead and " is dead and your quest still wants it" or " hasn't been seen for a while") .. ", from the start again")
    end
end
local waiting = {}
function HF.Wait(link, secs)
    local key = keyOf(link)
    waiting[key] = (waiting[key] or 0) + 1
    local mine = waiting[key]
    ns.perf.Later(secs + 1, function() if waiting[key] == mine then recheck(link) end end)
end

-- What you carry of what it takes, as its page opens: what's gone after the hand-in is what it took.
function HF.Carried(link)
    HF.had = { child = link.child }
    for _, id in ipairs(link.takes) do HF.had[id] = ns.needsFirst.Have(id) end
end
-- -> "10 Gorilla Fang gone"; nobody has said how many: learned from that
function HF.Took(link, had)
    local out, page = {}, {}
    if not had or had.child ~= link.child then return nil end
    for _, id in ipairs(link.takes) do
        local n = (had[id] or 0) - ns.needsFirst.Have(id)
        local item = HF.Get("GetItem", id)
        if n > 0 then
            out[#out + 1] = string.format("%d %s gone", n, item and item.name or ns.itemName.Diag(id))
            if not (db("handTakes")[link.child] or HF.NONE)[id] then page[#page + 1] = { id = id, n = n } end
        end
    end
    if #page > 0 then HF.Learn(link.child, page, "by what the hand-in took") end
    return #out > 0 and table.concat(out, ", ") or "nothing gone from your bags"
end

-- You handed it in: the mob is on its way.
function HF.HandedIn(child)
    HF.Each(function(link)
        if link.child == child and HF.Open(link) then
            local had = HF.had
            HF.Note("handed in at " .. link.who.name, function(e) e.took = HF.Took(link, had) end)
            db("calledUp")[keyOf(link)] = { at = time() }
            HF.Wait(link, HF.UP_SECS)
            HF.Changed("you called up " .. link.calls)
        end
    end)
end

-- It's in sight, alive or dead.
function HF.Saw(link, dead)
    if not ns.quests:InLog(link.parent) then return end
    local all, key, now = db("calledUp"), keyOf(link), time()
    local up = HF.UpAt(all[key], now)
    if dead and up and not all[key].dead then HF.Note(link.calls .. " is dead") end
    if not HF.Open(link) then return end
    if dead then
        -- (Someone else's, before you called it up: nothing to you.)
        if not up or all[key].dead then return end
        all[key].dead = now
        HF.Wait(link, HF.LOOT_SECS)
        return
    end
    local s = up and all[key] or {}
    local again = s.dead ~= nil
    if again or not s.seen then HF.Note(link.calls .. " in sight, alive") end
    s.seen, s.dead = now, nil
    all[key] = s
    if not up or again then HF.Wait(link, HF.UP_SECS) end
    if not up then HF.Changed(link.calls .. " is there") end
end
-- (26.53.169) One that comes before it is in sight alive: the mob is still to come. Only once you've called it up.
function HF.SawWave(link, id, dead)
    local s = db("calledUp")[keyOf(link)]
    if dead or not s or s.dead or not HF.IsUp(link) then return end
    if not (s.waves and s.waves[id]) then
        s.waves = s.waves or {}
        s.waves[id] = true
        local npc = HF.Get("GetNPC", id)
        HF.Note((npc and npc.name or "npc " .. id) .. " in sight, before " .. link.calls)
    end
    s.wave = time()
end
function HF.Look(unit)
    if not next(HF.watch) then return end
    local id = ns.dropTip.NpcId(safe(UnitGUID(unit)))
    if unit == "target" then HF.onIt = id ~= nil and HF.watch[id] ~= nil end
    for _, link in pairs(id and HF.watch[id] or HF.NONE) do HF.SawId(link, id, safe(UnitIsDead(unit)) == true) end
end
function HF.SawId(link, id, dead)
    if id == link.mob then HF.Saw(link, dead) else HF.SawWave(link, id, dead) end
end
function HF.LookAround()
    HF.Look("target")
    for i = 1, 40 do HF.Look("nameplate" .. i) end
end

-- The hand-in's own page is open: how many it takes, known from now on.
-- how: where it's from, in words
function HF.Learn(child, page, how)
    local link
    HF.Each(function(l) if l.child == child then link = l end end)
    if not link then return false end
    local new, all = false, db("handTakes")
    for _, p in ipairs(page or HF.NONE) do
        for _, id in ipairs(link.takes) do
            local item = HF.Get("GetItem", id)
            if (p.id == id or item and item.name ~= nil and item.name == p.name) and (p.n or 0) > 0 and (all[child] or HF.NONE)[id] ~= p.n then
                all[child] = all[child] or {}
                all[child][id] = p.n
                new = true
                HF.Note(string.format("%s takes %d %s, %s", link.who.name, p.n, item and item.name or tostring(p.name), how or "by the page"))
            end
        end
    end
    if new then
        if ns.disposition then ns.disposition:Invalidate() end
        HF.Changed("how many " .. link.who.name .. " takes")
    end
    return new
end

ns:On("PLAYER_TARGET_CHANGED", function() pcall(HF.Look, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(HF.Look, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(HF.Look, unit) end)
ns:On("QUEST_TURNED_IN", function(id) id = safe(id); if type(id) == "number" then HF.HandedIn(id) end end)
-- The page of a hand-in is open. items: what it lists (nil: the last page, which lists none)
function HF.Opened(child, page)
    HF.Each(function(link)
        if link.child ~= child then return end
        HF.Carried(link)
        if page and #page == 0 and #link.takes > 0 then HF.Note("the page at " .. link.who.name .. " lists nothing it takes") end
    end)
    if page then HF.Learn(child, page) end
end
ns:On("QUEST_PROGRESS", function()
    local id = GetQuestID and safe(GetQuestID())
    if type(id) == "number" and id > 0 then HF.Opened(id, HF.Page() or {}) end
end)
ns:On("QUEST_COMPLETE", function()
    local id = GetQuestID and safe(GetQuestID())
    if type(id) == "number" and id > 0 then HF.Opened(id) end
end)
-- (It dies as your target: nothing else says so.)
ns:On("UNIT_HEALTH", function(unit)
    if HF.onIt and unit == "target" and safe(UnitIsDead("target")) == true then HF.onIt = false; pcall(HF.Look, "target") end
end)
-- The objective is done.
function HF.LookDone()
    for _, links in pairs(HF.watch) do
        for key, link in pairs(links) do
            if ns.quests:InLog(link.parent) then
                local open = HF.Open(link)
                if HF.wasOpen[key] and not open then HF.Note("the objective for " .. link.calls .. " is done") end
                HF.wasOpen[key] = open
            end
        end
    end
end
ns:On("QUEST_LOG_UPDATE", function() if next(HF.watch) then pcall(HF.LookDone) end end)
-- (The game had to fetch the hand-in's words: they may say how many.)
ns:On("QUEST_DATA_LOAD_RESULT", function(id, ok)
    id = safe(id)
    if type(id) ~= "number" or safe(ok) == false then return end
    for _, links in pairs(HF.watch) do
        for _, link in pairs(links) do
            if link.child == id then ns.perf.Soon("hand-in first: its words came", function() HF.Changed("the game's words for " .. tostring(link.name)) end) return end
        end
    end
end)
ns:On("QUEST_REMOVED", function(id)
    for _, links in pairs(HF.watch) do
        for key, link in pairs(links) do if link.parent == id then links[key] = nil end end
    end
end)
-- (What was up before a reload is waited out from here.)
ns:On("PLAYER_LOGIN", function()
    ns.perf.Later(10, function()
        HF.Each(function(link) if db("calledUp")[keyOf(link)] then recheck(link) end end)
    end)
end)

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.calledUp = saved.quests.calledUp or {}
    saved.quests.handTakes = saved.quests.handTakes or {}
    saved.quests.handStory = saved.quests.handStory or {}
end)
ns:PerCharacter("quests.calledUp")   -- (how many it takes is the same for everyone)
ns:PerCharacter("quests.handStory")
ns:Register("testAside", "hand-in first", { of = function() return ns.handFirst end, empty = { "watch", "wasOpen" } })
ns:Register("testAside", "hand-in first, called up", { of = function() return ns.db and ns.db.quests end, empty = { "calledUp", "handTakes", "handStory" } })

-- For the diagnostics.
function HF.Lines()
    local out = {}
    HF.Each(function(link)
        local takes = {}
        for _, id in ipairs(link.takes) do
            local n, sure = HF.Number(link, id)
            takes[#takes + 1] = string.format("%s %s%s (you carry %d)", n and tostring(n) or "?", ns.itemName.Diag(id), n and not sure and ", not sure" or "", ns.needsFirst.Have(id))
        end
        out[#out + 1] = string.format("  quest %d, objective %d: %s comes when you hand in quest %d at %s; takes %s; %s%s", link.parent, link.objective, link.calls,
            link.child, link.who.name, #takes > 0 and table.concat(takes, ", ") or "nothing", HF.Open(link) and "still to do" or "done", HF.IsUp(link) and ", called up now" or "")
    end)
    table.insert(out, 1, "mobs called up by a hand-in, for your quests: " .. #out)
    local story = db("handStory")
    if #story > 0 then out[#out + 1] = "what happened (the route's first step then > a moment later):" end
    for _, e in ipairs(story) do
        out[#out + 1] = string.format("  %s  %s%s | %s > %s", date("%d %b %H:%M:%S", e.at), e.what, e.took and (", " .. e.took) or "", tostring(e.before), tostring(e.after or "?"))
    end
    return out
end
