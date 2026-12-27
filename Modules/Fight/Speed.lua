-------------------------------------------------------------------------------
-- Flow - Fight/Speed.lua
-- How fast you kill each mob, by its name and by how many levels it is above you (0.35.756).
--
-- "The northern part has enemies that are a little more appropriately my level for these quests ...
-- you're going to miss half of your hits. It's going to take you twice as long to kill them ... a huge
-- hit on your quest velocity. And so we should set quest velocity as a metric for optimizing the
-- route." Phase 1 of that plan: measure, before the route changes anything. Every fight now keeps its
-- mob's level (a probe, Profiler.lua's kind) beside the name, length and kill it already kept; from the
-- fights against one mob at a time that you killed, near your level now:
--   * time per kill for each mob ("Sparkleshell Tortoise (30): 14 s a kill, 6 fights");
--   * time per kill by how many levels above or below you the mob was ("+2: 24 s, 11 fights").
-- `/flow speed` and the diagnostics ("speed") show both. Phases 2-4 (mob levels on the map, picking the
-- easiest patch for a step, ordering steps by minutes) build on these numbers.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S = {}
ns.fightSpeed = S

S.SPAN = 3        -- fights when you were within this many levels of now
S.MIN_SECS = 2    -- shorter: a kill you didn't fight for (a one-shot, a mob already nearly dead)
S.SHOW = 12       -- mobs listed

-- The mob's level and name as the fight starts (the first hostile target it has).
ns:Register("fightProbe", "speedLevel", {
    tick = function(f)
        if f.targetLevel then return end
        if not (UnitExists("target") and UnitCanAttack("player", "target")) then return end
        local level = A.Safe(UnitLevel("target"))
        if type(level) == "number" and level > 0 then
            f.targetLevel = level
            local name = A.Safe(UnitName("target"))
            if type(name) == "string" then f.targetName = name end
        end
    end,
})

-- Pure: does a fight count? One mob, killed, long enough, its level known, you within SPAN of `level`.
-- (26.52.92) f.kills: how many of its kind were seen to die, by any sign (KillCost.lua): `killed`, your target lying
-- dead as the fight ended, missed two in three.
function S.Counts(f, level)
    if type(f) ~= "table" or not (f.killed or f.kills) or not f.targetLevel then return false end
    if (f.maxAttackers or 1) > 1 then return false end
    if type(f.duration) ~= "number" or f.duration < S.MIN_SECS then return false end
    return math.abs((f.level or level or 0) - (level or 0)) <= S.SPAN
end
local function secsOf(f) return f.duration / math.max(1, f.kills or 1) end
local function nameOf(f)
    local n = f.targetName or f.target
    return type(n) == "string" and n or nil
end
-- Pure: time per kill for each mob. -> { { name, level, gap, n, secs } } most fought first.
function S.ByMob(fights, level)
    local by, out = {}, {}
    for _, f in ipairs(fights or {}) do
        local name = nameOf(f)
        if name and S.Counts(f, level) then
            local r = by[name]
            if not r then r = { name = name, n = 0, total = 0 }; by[name] = r; out[#out + 1] = r end
            r.n, r.total = r.n + 1, r.total + secsOf(f)
            r.level, r.gap = f.targetLevel, f.targetLevel - (f.level or level or 0)
        end
    end
    for _, r in ipairs(out) do r.secs = r.total / r.n; r.total = nil end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name < b.name end)
    return out
end
-- Pure: time per kill by how many levels the mob was above you (negative: below). -> { { gap, n, secs } } by gap.
function S.ByGap(fights, level)
    local by, out = {}, {}
    for _, f in ipairs(fights or {}) do
        if S.Counts(f, level) then
            local gap = f.targetLevel - (f.level or level or 0)
            local r = by[gap]
            if not r then r = { gap = gap, n = 0, total = 0 }; by[gap] = r; out[#out + 1] = r end
            r.n, r.total = r.n + 1, r.total + secsOf(f)
        end
    end
    for _, r in ipairs(out) do r.secs = r.total / r.n; r.total = nil end
    table.sort(out, function(a, b) return a.gap < b.gap end)
    return out
end
-- Pure: a gap in words ("+2", "-1", "your level").
function S.GapText(gap)
    if gap == 0 then return "your level" end
    return string.format("%+d", gap)
end

function S.Lines()
    local fights = ns.db and ns.db.profiler and ns.db.profiler.fights or {}
    local level = UnitLevel("player")
    local mobs, gaps = S.ByMob(fights, level), S.ByGap(fights, level)
    local withLevel = 0
    for _, f in ipairs(fights) do if f.targetLevel then withLevel = withLevel + 1 end end
    local out = { string.format("Flow: how fast you kill, from your fights near level %d (one mob, killed): %d of %d fights have the mob's level",
        level, withLevel, #fights) }
    if #gaps == 0 then
        out[#out + 1] = "  nothing to tell yet: each fight from now on keeps its mob's level"
    else
        local parts = {}
        for _, g in ipairs(gaps) do parts[#parts + 1] = string.format("%s: %d s (%d)", S.GapText(g.gap), math.floor(g.secs + 0.5), g.n) end
        out[#out + 1] = "  by the mob's level against yours: " .. table.concat(parts, ", ")
    end
    for i = 1, math.min(S.SHOW, #mobs) do
        local m = mobs[i]
        out[#out + 1] = string.format("  %s (%d, %s): %d s a kill, %d fight%s", m.name, m.level, S.GapText(m.gap),
            math.floor(m.secs + 0.5), m.n, m.n == 1 and "" or "s")
    end
    if #mobs > S.SHOW then out[#out + 1] = string.format("  and %d more", #mobs - S.SHOW) end
    if ns.killCost then for _, l in ipairs(ns.killCost.Lines()) do out[#out + 1] = l end end   -- (26.52.92)
    return out
end
ns.commands.speed = function()
    for i, l in ipairs(S.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "speed", { order = 61, title = "How fast you kill", lines = {
    "/flow speed: your time per kill for each mob near your level, and by how many levels it was above you.",
    "Then what each kind costs you with the looting and healing up after it, and how long a drop you need now takes from each mob.",
} })
