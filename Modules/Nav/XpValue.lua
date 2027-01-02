-- What the route goes by: Auto (FocusMode.lua), Shortest path, or your own Custom route.
-- The planner minimises sum(distance x weight). In Auto this scales each quest
-- step's weight by how much it's worth to you right now (until 26.53.228 that was an order of its own, Most XP):
--   more XP              -> lighter (worth walking further for)
--   quest above you      -> heavier (slower kills, more deaths): 3+ levels up
--                           costs a lot, so level-appropriate quests come first
--   quest about to grey  -> a little lighter (do it before its XP drops)
-- Same steps, same shortest-path planner: it just stops treating a level-10
-- quest at level 7 the same as a level-6 one next door. Shortest keeps that one part: quests 3+ levels above you wait.
-- Every quest step's tooltip gets an XP line.

local _, ns = ...
local X = {}
ns.xpValue = X

-- Rough full quest XP by quest level (classic-style curve): only the last
-- fallback. It fits a full quest at each level, but many quests pay half or a
-- quarter of that (level 33: 2,815 here; Magram Alliance pays 660), so a real
-- number is used wherever there is one: the game's for quests in your log,
-- Questie's for the rest (X.Worth).
function X.Estimate(level)
    level = math.max(1, level or 1)
    if level <= 10 then return 80 + 55 * level end
    return 630 + 95 * (level - 10)
end

-- Share of XP you still get, by how far below you the quest is. Forever's
-- cut, not classic's: 80%, 60%, then half from 8 below on, grey or not
-- (Questie's Forever numbers; Flow's quest journal agrees: Mura Runetotem
-- 1050 -> 525, Journey to Tarren Mill 1350 -> 675). Classic went on to 40%,
-- 20% and 10%.
local DECAY = { [6] = 0.8, [7] = 0.6 }
X.FLOOR_SHARE = 0.5
function X.Share(questLevel, myLevel)
    local below = myLevel - questLevel
    if below <= 5 then return 1 end
    return DECAY[below] or X.FLOOR_SHARE
end

local function logXP(questID)
    if not GetQuestLogRewardXP then return nil end
    local ok, xp = pcall(GetQuestLogRewardXP, questID)
    if ok and type(xp) == "number" and xp > 0 then return xp end
end

-- Questie's table of what every quest pays at full XP ({ [id] = { level, xp } },
-- QuestieDB's Forever data), read where Questie keeps it; never copied here
-- (CLAUDE.md, "Data rules"). Not Questie's own GetQuestLogRewardXP: that reads
-- your buffs (40 aura reads a quest, and auras read from Flow's code can
-- error) and rounds to 25s and 50s, which the game doesn't (it paid 675, not 700).
local questieTable
local function questieDB()
    if questieTable then return questieTable end
    local db
    if QuestieLoader and QuestieLoader.ImportModule then
        local ok, m = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestXP")
        if ok and type(m) == "table" and type(m.db) == "table" then db = m.db end
    end
    local lib = rawget(_G, "LibQuestieDB")
    if not db and type(lib) == "table" and type(lib.Support) == "table" and lib.Support.Get then
        local ok, m = pcall(lib.Support.Get, "QuestXP")
        if ok and type(m) == "table" and type(m.db) == "table" then db = m.db end
    end
    questieTable = db   -- (not found: asked again next time; Questie may load later)
    return db
end

-- Questie's quest level and full XP for a quest; nil when Questie isn't
-- installed or doesn't know it (some of Forever's own quests).
function X.QuestieBase(id)
    local db = id and questieDB()
    local row = db and db[id]
    if type(row) ~= "table" then return nil end
    local level, xp = tonumber(row[1]), tonumber(row[2])
    if level and xp and level > 0 and xp > 0 then return level, xp end
end

-- What quest `id` (level `questLevel`) pays you at `myLevel`: xp, exact.
-- The game's number while it's in your log (inLog), else Questie's with your
-- share, else the curve with your share (exact = false: "about").
function X.Worth(id, questLevel, myLevel, inLog)
    local xp = inLog and id and logXP(id) or nil
    if xp then return xp, true end
    local qLevel, base = X.QuestieBase(id)
    if base then return math.floor(base * X.Share(qLevel, myLevel) + 0.5), true end
    if not questLevel then return nil, false end
    return math.floor(X.Estimate(questLevel) * X.Share(questLevel, myLevel) + 0.5), false
end

local function questOf(goal)
    local k = goal.key
    local id = k:match("^pickup:(%d+)$") or k:match("^(%d+):done$") or k:match("^(%d+):%d+$")
    return id and tonumber(id), k:find("^pickup:") ~= nil
end

-------------------------------------------------------------------------------
-- What the route optimises for: a registry, so the route can aim at anything
-- (the XP Auto weighs, shortest walk, or one day "fishing only", "first to 300 Mining").
-- The planner itself never changes: it minimises sum(distance x weight) over
-- the steps it's given. An objective only (1) scales each step's weight and
-- (2) optionally says which steps count at all.
--
--   ns:Register("routeObjective", "<key>", {
--       label = "Shortest", tip = "shown on hover",
--       color = { r, g, b },                    -- optional route colour
--       weigh = function(goal, ctx) return m end,   -- optional: weight x m
--                                                -- (< 1 = worth a longer walk)
--       keep  = function(goal, ctx) return bool end, -- optional: route only these
--       everyday = true, name = "Shortest path",   -- nothing out of the ordinary: under the arrow only while you point there (RouteMode.lua)
--       led = true,                             -- only while a route mode asks for it (its `objective`): never your saved order
--   })
--   ctx = { level = your level, ref = typical quest XP at your level }
-- Goals already carry what an objective needs: key, kind, prof (gathering /
-- fishing steps), xp, level, levelsAbove, share, optional, milestone...
-- Pick one with /flow nav sort <key> (or the Flow Router's radios for the
-- built-in ones). Example, not built in:
--   ns:Register("routeObjective", "fishing", { label = "Fishing only",
--       keep = function(g) return ns.actions.GoalProf(g) == "Fishing" or g.kind == "merchant" end })
-------------------------------------------------------------------------------

-- How much heavier a quest 3 or more levels above you is, in any order of Flow's: it waits. nil: it isn't one.
X.ABOVE = 3
function X.TooHigh(above)
    above = above or 0
    return above >= X.ABOVE and 1 + 0.4 * (above - 2) or nil
end
ns:Register("routeObjective", "auto", {
    label = "Auto", led = true,
    tip = "Quests weighed by XP and level: more XP is worth a longer walk; quests 3 or more levels above you wait.",
    weigh = function(g, ctx)
        if not g.xp then return nil end
        local m = math.sqrt(ctx.ref / math.max(g.xp, 1))
        m = math.max(0.6, math.min(1.6, m))
        local above = g.levelsAbove or 0
        local high = X.TooHigh(above)
        -- 3+ levels up always waits: its extra XP never makes it lighter than
        -- a quest at your level. (At level 1 a level-4 quest has over twice
        -- the XP, and that alone used to put it first.)
        if high then m = math.max(m, 1) * high
        elseif above == 2 then m = m * 1.15 end
        if above <= -3 and g.share == 1 then m = m * 0.9 end   -- do it before its XP drops
        return m
    end,
})
ns:Register("routeObjective", "distance", {
    label = "Shortest", name = "Shortest path", everyday = true, tip = "Shortest path: nearest steps first. Quests 3 or more levels above you wait.",
    weigh = function(g) return X.TooHigh(g.levelsAbove) end,   -- (26.53.228: from Most XP, so nobody who had that is sent to them)
})

-- Route states (map list, arrow right-click, /flow auto, /flow nav distance|custom|sort):
--   "auto"    Auto leads (FocusMode.lua, a route mode with objective = "auto"). Never saved as the order.
--   any other routeObjective key ("distance" by default, ...): optimised
--   "custom"  Custom route (orange): you changed the route by hand (26.52.101: "The most XP should be the path that
--             optimizes the XP. And when I click these up arrows, it's just leaving it as most XP but then
--             rearranging the order. That's not the most XP order. It's a custom route"). F.State (Focus.lua)
--             says which kind: "first" (you put something at the top, the rest is there, Picks.lua) or "lines"
--             (only what you picked). Either way the rest is planned with your last objective ("base"), and
--             it's that order again when nothing of yours is left, or you pick an objective.
-- ns.db.nav.sorter is "custom" only for the second kind ("selected" is its older name, in old saves); what you put
-- first leaves it as it was, so there's nothing to put back.
-- The objective a new character starts with: the shortest path (0.35.170;
-- it was Most XP). Your own choice, once made, is kept.
X.DEFAULT = "distance"
-- An order you can have saved: registered, and not one only a mode asks for.
local function known(m)
    local def = m and ns:Get("routeObjective", m)
    return def and not def.led or false
end
function X:Mode()
    local m = ns.db.nav.sorter or X.DEFAULT
    if ns.focus.State() then return "custom" end
    local mode = ns.routeMode.On()
    if mode and mode.objective then return mode.objective end
    m = m == "selected" and "custom" or m
    -- (26.52.51: while a route mode is on, your custom route waits: its steps go in your last order.)
    -- (26.53.271: nor is it one with nothing left in it, until the steps are gathered again and your order is put back.)
    if m == "custom" then return (mode or #ns.focus.Lines() == 0) and self:Base() or m end
    return known(m) and m or X.DEFAULT
end
function X:IsCustom() return self:Mode() == "custom" end
function X:Base()
    local b = ns.db.nav.baseSorter
    return known(b) and b or X.DEFAULT
end
-- The objective in effect now (key, definition).
function X:Objective()
    -- With low-level quests on the route (the old Completionist): every quest counts the same, so XP doesn't reorder it.
    if ns.nav and ns.nav.Includes and ns.nav:Includes("lowQuests") then return "distance", ns:Get("routeObjective", "distance") end
    local m = self:Mode()
    if m == "custom" then   -- planned with the mode's that leads, else your last objective
        local mode = ns.routeMode.On()
        m = mode and mode.objective or self:Base()
    end
    return m, ns:Get("routeObjective", m)
end
function X:SetMode(m)
    if m == "custom" or m == "selected" then
        -- Custom route starts by picking a step; the radio alone can't.
        if not self:IsCustom() then
            ns:Print("Custom route: right-click a quest or a step. \"Do this first\" puts it at the top and the rest of your route stays after it (a click on its ^ in the Flow Router does too). \"Only this quest\" makes it your whole route, until it's done.")
        end
        return
    end
    if m == "xp" then ns:Print(X.GONE) return end
    if ns:Get("routeObjective", m) and not known(m) then ns.routeMode.Choose(m) return end   -- (Auto: a mode, so it's started)
    if not known(m) then ns:Print("no route objective called '" .. tostring(m) .. "'") return end
    if ns.onlyQuest.On() then ns.onlyQuest.Stop("other") end   -- (an order is another whole route: yours from before it goes by it)
    -- (26.52.101) In a route mode what you put first is undone and the mode plans by this order; your custom route,
    -- which waits, stays.
    local waits = ns.db.nav.sorter == "custom" and ns.routeMode.On() ~= nil and ns.picks.Any()
    if waits then ns.db.nav.baseSorter = m else ns.db.nav.sorter, ns.db.nav.baseSorter = m, m end
    ns.nav:ClearSelection()   -- (and the three orders are marked anew)
    ns.nav.Ticked("what the route is for")
end

-------------------------------------------------------------------------------
-- Most XP is gone as an order of its own (26.53.228): Auto weighs quests that way. Who had it has Shortest, and hears once
-- where the rest of it went. Auto is never turned on for them: it would take their zones over.
-------------------------------------------------------------------------------
X.GONE = "Most XP is part of Auto now, so your route goes by Shortest. Quests 3 or more levels above you still wait. For the most XP turn on Auto: the Flow menu, Order, or /flow auto on."
-- Pure: saved: ns.db as it's loaded. What was "xp" in it is the default. -> did anything change?
function X.Carry(saved)
    local nav, had = saved.nav, false
    for _, t in ipairs({ nav, type(nav.only) == "table" and nav.only or nil }) do   -- (nav.only: the order behind "Only this quest")
        for _, k in ipairs({ "sorter", "baseSorter" }) do
            if t[k] == "xp" then t[k], had = X.DEFAULT, true end
        end
    end
    if had then nav.mostXpGone = true end
    return had
end
-- Said once, to the first character without Auto: with it on, nothing changed.
function X.SayGone()
    local nav = ns.db.nav
    if not nav.mostXpGone or ns.focusMode.State().on then return false end
    nav.mostXpGone = nil
    ns:Print(X.GONE)
    return true
end
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    X.Carry(saved)
end)
ns:On("PLAYER_LOGIN", function() C_Timer.After(8, X.SayGone) end)   -- (after the game's own lines at a login)

-- Adds XP to quest steps (tooltips), then lets the objective weigh and pick
-- steps. Returns the steps to route (all of them unless it has `keep`).
function X:Apply(goals)
    local me = UnitLevel("player")
    local ref = X.Estimate(me)
    for _, g in ipairs(goals) do
        local id, isPickup = questOf(g)
        if id and g.level then
            local share = X.Share(g.level, me)
            local xp, real = X.Worth(id, g.level, me, not isPickup)
            local above = g.level - me
            local note
            -- (26.52.43) Taking a quest for a dungeon at your level: done in there with a group, so it isn't one above you.
            if g.dungeonFit then above = math.min(above, 0) end
            if above >= 3 then note = string.format("%d levels above you: slower and riskier", above)
            elseif above == 2 then note = "2 levels above you"
            elseif share < 1 then note = string.format("%d%% XP: going grey", share * 100)
            elseif me - g.level >= 3 then note = "full XP for now; it starts to drop at level " .. (g.level + 6)
            else note = "full XP" end
            g.details = g.details or {}
            table.insert(g.details, string.format("XP: %s%d (%s)", real and "" or "about ", xp, note))
            g.xp, g.levelsAbove, g.share = xp, above, share
        end
    end
    local _, obj = self:Objective()
    if not obj then return goals end
    local ctx = { level = me, ref = ref }
    local out = goals
    if obj.keep then
        out = {}
        for _, g in ipairs(goals) do
            local ok, keep = pcall(obj.keep, g, ctx)
            if ok and keep then out[#out + 1] = g end
        end
    end
    if obj.weigh then
        for _, g in ipairs(out) do
            local ok, m = pcall(obj.weigh, g, ctx)
            if ok and type(m) == "number" and m > 0 then g.weight = (g.weight or 1) * m end
        end
    end
    return out
end

-- /flow nav sort <key>: pick any registered objective; no key lists them.
function X:List()
    local out = {}
    for key, o in ns:Each("routeObjective") do out[#out + 1] = { key = key, label = o.label or key } end
    return out
end
