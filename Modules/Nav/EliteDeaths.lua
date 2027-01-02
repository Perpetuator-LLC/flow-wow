-------------------------------------------------------------------------------
-- Flow - Nav/EliteDeaths.lua
-- A step you died at to an elite: when it waits, what you're told, and how it comes back (26.53.299; until then a part of
-- EliteAreas.lua, 26.52.127, by which any death held the whole quest until the next level, without a word).
--
-- "It's having me go all over the place ... Why is it not having me finish everything in Arathi?" Level 43, alone in Stromgarde,
-- Call to Arms at 3 of 15 and 2 of 10. A second ogre joined a fight and they died, once, to level 39 elites: four levels above
-- them, where Flow itself calls elites fine alone. They came straight back and went on killing them, and Flow had taken
-- the quest off the route and led to another, 266 yards off.
--
--   * One death isn't a verdict. Where you're high enough for the mobs (ns.quests.ELITE_SOLO_ABOVE above them) it takes
--     ED.TWICE deaths there at the same level within ED.SITTING seconds. Below that level, or with a mob whose level the
--     game doesn't say, one holds it. Two objectives of a quest in the same place are one place (ED.NEAR).
--   * Going back is your answer: fighting its mobs there while it waits (ED.Watch), the quest's count going up (ED.Begin), putting it
--     first, or "Keep it on my route". Then it's on the route again, the whole quest, and another death at
--     that level doesn't take it off. It's the death's hold that ends; that a place is too hard at your level is another rule.
--   * It's said once in chat, with the way back in the line, and its reason stands wherever Flow lists what waits.
--
-- ns.db.nav.eliteDeaths = { [step] = { name, mob (its level), me (yours), at, n (deaths there at that level), top (the
--   highest level among its mobs), cont, wx, wy, count (what the quest had counted then), told, kept } }, for this character.
--   One from before 26.53.299 has the first four only, and is judged by the same rule.
-------------------------------------------------------------------------------

local _, ns = ...
local ED = {}
ns.eliteDeaths = ED

ED.TWICE = 2             -- deaths that hold a step you're high enough for
ED.SITTING = 4 * 3600    -- seconds: a play session or so
ED.NEAR = 200            -- yards: the same place
ED.AFTER = 10            -- seconds after a death in which the count still goes up for that fight
ED.MOST = 40             -- deaths kept

ED.KEEP = "Keep it on my route"
ED.LINK = "addon:Flow:keepstep:"

ns:PerCharacter("nav.eliteDeaths")
ns:Register("testAside", "elite deaths", { of = function() return ns.db and ns.db.nav end, none = { "eliteDeaths" } })

local dist = ns.api.Dist
local max = math.max
local NONE = {}
local function store() return ns.db.nav.eliteDeaths or NONE end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- What a step stands for here: its whole quest ("679:"), or the step itself.
function ED.Whose(key) key = tostring(key); return key:match("^(%d+:)") or key end
-- The highest level among a step's mobs, by the one you died to and what Flow knows of the place; nil: not known.
function ED.Top(mob, goal)
    mob = tonumber(mob)
    if mob and mob < 0 then return nil end   -- (the game shows a skull: far above you)
    local top = mob or 0
    if top == 0 then
        for _, m in ipairs(goal and goal.droppers or NONE) do top = max(top, tonumber(m.max) or 0) end
    end
    local v = goal and goal.amongElites
    top = max(top, v and v.top or 0)
    return top > 0 and top or nil
end
-- How many deaths hold it, at this level.
function ED.Needs(d, level)
    local top = d.top or ED.Top(d.mob)
    return (top and level >= top + ns.quests.ELITE_SOLO_ABOVE) and ED.TWICE or 1
end
-- Does this death hold its step now?
function ED.Holds(d, level)
    return d ~= nil and not d.kept and level <= (tonumber(d.me) or 0) and (d.n or 1) >= ED.Needs(d, level)
end
local function samePlace(a, b)
    return not (a.wx and b.wx) or (a.cont == b.cont and dist(a.wx, a.wy, b.wx, b.wy) <= ED.NEAR)
end
-- Keeps a death. e = { name, mob, me, at, top, cont, wx, wy, count }; deaths: the saved ones. -> e
function ED.Note(deaths, key, e)
    local whose, before = ED.Whose(key), nil
    for k, d in pairs(deaths) do
        if ED.Whose(k) == whose and d.me == e.me then
            e.kept = e.kept or d.kept   -- (you've answered for the whole quest at this level)
            e.told = e.told or d.told
            if (k == key or samePlace(d, e)) and (not before or (d.at or 0) > (before.at or 0)) then before = d end
        end
    end
    e.n = 1 + (before and e.at - (before.at or 0) <= ED.SITTING and (before.n or 1) or 0)
    deaths[key] = e
    return e
end
function ED.Times(d)
    local n = d.n or 1
    return n == 1 and "" or n == 2 and " twice" or string.format(" %d times", n)
end
-- "you died here twice to Boulderfist Shaman (39, elite)"
function ED.Words(d) return string.format("you died here%s to %s", ED.Times(d), ns.eliteAreas.Killer(d)) end
-- The line in chat. name: the quest's; at: the level it's back at; cap: the highest there is; link: the one that keeps it;
-- where: the window that lists it
function ED.Line(name, d, at, cap, link, where)
    return string.format("%s waits until %s: you died there%s to %s. %s, or right-click it in %s.", name,
        cap and at > cap and "you're in a group" or "level " .. at, ED.Times(d), tostring(d.name), link, where)
end
-- Is this fight your answer? g: the held step; f = { npc, name, elite } your target; yards: from you to the step's nearest spot
function ED.Answers(g, d, f, yards)
    if not yards or yards > ED.NEAR then return false end
    if f.name and f.name == d.name then return true end
    for _, id in ipairs(g.mobIds or NONE) do if id == f.npc then return true end end
    for _, name in ipairs(g.npcs or NONE) do if name == f.name then return true end end
    -- (A step with no mob of its own, or a mob the game doesn't name: any elite there.)
    return f.elite and (not g.mobIds or not (f.npc or f.name)) or false
end

-------------------------------------------------------------------------------
-- From the game (the tests stand in for these)
-------------------------------------------------------------------------------
function ED.Level() return UnitLevel("player") or 0 end
function ED.Dead() return ns.api.Safe(UnitIsDeadOrGhost("player")) == true end
-- Only alone, and with "Hold hard and elite quests while solo" on, does anything wait.
function ED.Alone() return ns.quests.HoldHard() and not ns.eliteAreas.InGroup() end
-- All a quest has counted so far, or nil.
function ED.Count(key)
    local id = tonumber(ED.Whose(key):match("^(%d+):"))
    local ok, list = pcall(ns.quests.Objectives, id or 0)
    local n
    for _, o in ipairs(id and ok and list or NONE) do
        local have = tonumber(ns.api.Safe(o.numFulfilled))
        if have then n = (n or 0) + have end
    end
    return n
end
-- What you're fighting: { npc, name, elite }, or nil.
function ED.Fight()
    if not ns.InFight() or ED.Dead() or not UnitExists("target") then return nil end
    local S = ns.api.Safe
    if S(UnitIsDead("target")) or not S(UnitCanAttack("player", "target")) or S(UnitAffectingCombat("target")) == false then return nil end
    return { npc = ns.whoGives.NpcIdOf("target"), name = S(UnitName("target")), elite = ED.Elite(S(UnitClassification("target"))) }
end
function ED.Elite(class) return class == "elite" or class == "rareelite" or class == "worldboss" end

-------------------------------------------------------------------------------
-- The hold, and its end
-------------------------------------------------------------------------------
-- The death that keeps this step, or its quest, off the route now -> it, its step's key; or nil
function ED.Waits(key)
    local deaths = store()
    if not (key and next(deaths)) or not ED.Alone() then return nil end
    local whose, level, best, at = ED.Whose(key), ED.Level(), nil, nil
    for k, d in pairs(deaths) do
        if ED.Whose(k) == whose and ED.Holds(d, level) and (not best or (d.at or 0) > (best.at or 0)) then best, at = d, k end
    end
    return best, at
end
-- You've answered: it's on the route again, the whole quest, at this level. -> true when something was held
function ED.Lift(key, why)
    local whose, level, was = ED.Whose(key), ED.Level(), false
    for k, d in pairs(store()) do
        if ED.Whose(k) == whose and level <= (tonumber(d.me) or 0) and not d.kept then
            was = was or ED.Holds(d, level)
            d.kept = true
        end
    end
    if not was then return false end
    ns:Log("nav", string.format("a step you died at is back (%s): %s", tostring(key), why))
    -- (Auto may have left its zone for it.)
    for _, g in ipairs(ns.nav.allSteps or NONE) do
        if ED.Whose(g.key) == whose then ns.focusMode.Reopen(ns.nav.GoalZone(g)) end
    end
    return true
end
-- As the steps are gathered (EliteAreas.lua), before they're looked at. o = { level, alone, picked = { [step] = true } yours }
-- -> { [ED.Whose] = true }: where a death, or the place itself, holds nothing, for you've said so
function ED.Begin(o)
    local kept, yours, deaths = {}, nil, store()
    if not next(deaths) then return kept end
    for key, d in pairs(deaths) do
        if ED.Holds(d, o.level) then
            local n = ED.Count(key)
            if not yours then yours = {}; for k in pairs(o.picked) do yours[ED.Whose(k)] = true end end
            if not o.alone or ED.Dead() or time() - (d.at or 0) <= ED.AFTER or not d.count then
                d.count = n   -- (what a group did says nothing of you alone; nor does the last kill of that fight)
            elseif n and n > d.count then ED.Lift(key, "its count went up")
            end
            if o.alone and yours[ED.Whose(key)] then ED.Lift(key, "you put it on your route") end
        end
    end
    for key, d in pairs(deaths) do
        if d.kept and o.level <= (tonumber(d.me) or 0) then kept[ED.Whose(key)] = true end
    end
    return kept
end
-- Once a second: you're back at it, and fighting.
function ED.Watch()
    if not next(store()) then return false end
    local f = ED.Fight()
    if not f then return false end
    local me = ns.nav:PlayerPos()
    for _, g in ipairs(ns.nav.blockedGoals or NONE) do
        if g.heldWhy == "died" then
            local d, key = ED.Waits(g.key)
            if d and time() - (d.at or 0) > ED.AFTER and ED.Answers(g, d, f, ns.eliteAreas.YardsTo(g, me)) then
                return ED.TakeBack(key, "you're back there, fighting", "you're back at it")
            end
        end
    end
    return false
end
ns.perf.Every(1, "back where you died (1/s)", ED.Watch, { outside = true })

-- The name of what waits: its quest's, or the step's.
local function nameOf(key, goal)
    if goal then return tostring(goal.title or goal.text or key) end
    for _, list in ipairs({ ns.nav.blockedGoals or NONE, ns.nav.allSteps or NONE }) do
        for _, g in ipairs(list) do if g.key == key then return nameOf(key, g) end end
    end
    return "That step"
end
-- Back on the route, said in a line. why: for the log; words: for you, or nil. -> true when it was held
function ED.TakeBack(key, why, words)
    local name = nameOf(key)
    if not ED.Lift(key, why) then return false end
    ns:Print(name .. " is on your route again" .. (words and ": " .. words or "") .. ".")
    ns.nav.RequestCollect("a step you died at is back")
    return true
end
-- Said once, as the step goes off the route. goal: the held step; d: its death
function ED.Tell(goal, d, cap)
    if d.told then return false end
    local whose = ED.Whose(goal.key)
    for k, e in pairs(store()) do if ED.Whose(k) == whose and e.me == d.me then e.told = true end end
    d.told = true
    ns:Print(ED.Line(nameOf(goal.key, goal), d, goal.heldAt, cap, "|cff71d5ff|H" .. ED.LINK .. goal.key .. "|h[" .. ED.KEEP .. "]|h|r",
        whose ~= goal.key and "Flow Quest Log" or "the Flow Router"))
    return true
end
function ED.Clicked(link)
    if type(link) ~= "string" or link:sub(1, #ED.LINK) ~= ED.LINK then return false end
    local key = link:sub(#ED.LINK + 1)
    if not ED.TakeBack(key, "you clicked its link") then ns:Print("Nothing holds that step for a death now.") end
    return true
end
ns:On("PLAYER_LOGIN", function()
    if hooksecurefunc then pcall(hooksecurefunc, "SetItemRef", function(link) pcall(ED.Clicked, ns.api.Safe(link)) end) end
end)
-- Its entry in the menu of a step or a quest (StepMenu.lua), or nil.
function ED.MenuItem(key)
    local d, at = ED.Waits(key)
    if not d then return nil end
    return { text = ED.KEEP, keepStep = true, tip = string.format("It waits because y%s. Click: it's back, and stays at this level.", ED.Words(d):sub(2)),
        func = function() ED.TakeBack(at, "from its menu") end }
end

-- You died (Engine.lua). enemy: { name, level, class }: what you were fighting. -> the step's key, or nil
function ED.Died(enemy, level)
    if not (enemy and ED.Elite(enemy.class)) then return nil end
    if select(2, ns.inside.Where()) ~= "none" then return nil end
    local N, EA = ns.nav, ns.eliteAreas
    local p = N:PlayerPos()
    local steps, goals = {}, {}
    for i, s in ipairs(N.plan or NONE) do
        if i > 10 then break end
        steps[i] = { key = s.goal.key, yards = EA.YardsTo(s.goal, p), among = s.goal.amongElites ~= nil }
        goals[s.goal.key] = goals[s.goal.key] or s.goal
    end
    local key = EA.DiedAt(steps)
    if not key then return nil end
    ns.db.nav.eliteDeaths = ns.db.nav.eliteDeaths or {}
    local d = ED.Note(ns.db.nav.eliteDeaths, key, { name = enemy.name or "an elite", mob = enemy.level, me = level, at = time(),
        top = ED.Top(enemy.level, goals[key]), cont = p.cont, wx = p.wx, wy = p.wy, count = ED.Count(key) })
    EA.Trim(ns.db.nav.eliteDeaths, ED.MOST)
    ns:Log("nav", string.format("died to an elite at a step: %s to %s, level %s, %d time(s), %d hold(s) it", key, tostring(enemy.name), tostring(level),
        d.n, ED.Needs(d, level)))
    N.RequestCollect("you died to an elite at a step")
    return key
end

-- For "--- elite areas".
function ED.Lines()
    local out, level = {}, ED.Level()
    for key, d in pairs(store()) do
        out[#out + 1] = string.format("  died at %s to %s at level %s, %s: %d time(s), its mobs up to %s, %s", key, ns.eliteAreas.Killer(d), tostring(d.me),
            date and d.at and date("%m-%d %H:%M", d.at) or "?", d.n or 1, tostring(d.top or d.mob or "?"),
            d.kept and "kept by you" or level > (tonumber(d.me) or 0) and "you're above it now"
                or ED.Holds(d, level) and (ED.Alone() and "it waits" or "it waits when you're alone") or "one more would hold it")
    end
    table.sort(out)
    return out
end
