-------------------------------------------------------------------------------
-- Flow - Nav/TrainStop.lua
-- Training as a step of the route: when it's done, and at which trainer (26.53.42).
--
-- "It says train artisan herbalism, which we should definitely do before we head out of Undercity. That should be on my
-- route ... So you pick the most appropriate spot." The trainer was 67 yd away and the route said "Zeppelin to Grom'gol":
-- with profession steps on the minimap only, training was split off with the herbs, though the Trainers tick was on.
--
--   which steps   the ones the routeKind "training" claims (Goals.lua): class, weapon skills, riding, a profession's next
--                 tier and its recipes. The kind alone decides (N.IsProfessionStop), so the Trainers tick puts them on
--                 the route and how profession steps show has no say.
--   when          * in the town you're in: before you leave it (Beside.lua, the camp you leave from: "train")
--                 * elsewhere, a profession that can still rise: when the route passes a trainer (TS.DETOUR yards at
--                   most): an optional step, so it pulls the route nowhere
--                 * a profession at its cap: a step like any other, as it always was
--                 One you can't pay for waits with its price (N.HoldForMoney).
--   which trainer the one the route goes to is named (TS.Name); the others are in the tooltip.
-------------------------------------------------------------------------------

local _, ns = ...
local TS = {}
ns.trainStop = TS

TS.DETOUR = 600   -- yards a trainer may be out of the route's way (there and back), for a profession that isn't stuck
TS.WALK = 300     -- yards: a town without walls is this far around you
TS.WENT = 100     -- yards nearer the way out than where you came into the town: you're leaving, and aren't turned round

local dist = ns.api.Dist

-- Is this one of the steps the Trainers tick is about?
function TS.Is(g) return ns.nav.StepKind(g) == "training" end
-- Pure: a step's key is training's (the class trainer's has rules of its own).
function TS.Key(key)
    return type(key) == "string" and (key:find("^train:") or key:find("^learn:") or key:find("^learnheld:") or key:find("^trainerlist:")) ~= nil
end

-- Pure: what holds for a step at a trainer.
--   g; rank, max: the profession's skill (nil: it isn't one's tier, or you don't have it); prof: it's a profession's
-- -> "stuck" (at its cap: it can't rise until you've trained), "passing" (when you pass a trainer), "step" (as any other)
function TS.When(g, prof, rank, max)
    if not prof then return g.optional and "passing" or "step" end
    if g.key:find("^train:") then
        if not rank then return g.optional and "passing" or "step" end   -- (one you haven't learned)
        if rank >= (max or 0) then return "stuck" end
    end
    return "passing"
end

-- From N:Collect, on the route's steps. picked(g): you put it first, or on your custom route yourself.
function TS.Mark(list, picked)
    local PF, needed = ns.profFocus, {}
    for _, g in ipairs(list) do for _, dep in ipairs(g.deps or {}) do needed[dep] = true end end
    local mode = PF.On()
    for _, g in ipairs(list) do
        if TS.Is(g) then
            -- (Goals are kept between gatherings: what the step came with is kept beside it.)
            if not g.asCame then g.asCame = { optional = g.optional, detour = g.detour } end
            g.optional, g.detour = g.asCame.optional, g.asCame.detour
            local prof = g.key ~= "train:class" and PF.ProfOf(g) or nil
            local rank, max
            if prof then rank, max = ns.api.Skill(prof) end
            local when = TS.When(g, prof, rank, max)
            -- (What another step waits for, what you picked, and professions mode: as any step.)
            if when == "passing" and not g.asCame.optional and (needed[g.key] or mode or picked and picked(g)) then when = "step" end
            g.trainWhen = when
            -- (Your class trainer, seen at this level with nothing left for you, is no reason to stay.)
            g.trains = not g.blockedBy and not (g.key == "train:class" and (g.cost or not ns.nav.TrainerHasSomething(ns.db.trainer, UnitLevel("player")))) or nil
            if when == "passing" then
                g.optional = true
                if prof then g.detour = TS.DETOUR end
            end
        end
    end
end

-------------------------------------------------------------------------------
-- The town
-------------------------------------------------------------------------------
local function cityOf(region) return region and ns.gates.Walled(region) and region or nil end
-- Are two spots in one town? A walled city is one all over; elsewhere it's TS.WALK yards.
function TS.Same(a, b)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return false end
    local ra, rb = ns.gates.Regions(a, b)
    ra, rb = cityOf(ra), cityOf(rb)
    if ra or rb then return ra == rb end
    return dist(a.wx, a.wy, b.wx, b.wy) <= TS.WALK
end
-- Does this step have a trainer in the town you're in?
function TS.InTown(g, p)
    for _, pt in ipairs(g.points or {}) do if TS.Same(p, pt) then return true end end
    return false
end
-- Before each plan: one that waits for a trainer you pass is a step like any other while you're in a trainer's town.
function TS.AtPlan(goals, p)
    if not (p and p.wx) then return end
    TS.NoteTown(p)
    for _, g in ipairs(goals) do
        if g.trainWhen == "passing" then
            g.inTown = g.trains and TS.InTown(g, p) or nil
            g.optional = not g.inTown or nil
        end
    end
end
-- Where you came into the walled city you're in (or were when you logged in).
function TS.NoteTown(p)
    local city = cityOf(p.map and ns.gates.Region(p.map))
    if not city then TS.town = nil
    elseif not (TS.town and TS.town.city == city) then TS.town = { city = city, cont = p.cont, wx = p.wx, wy = p.wy } end
end
-- Pure: are you walking out to `to` already? town: TS.town; me: you. (No walls: a trip under way is one.)
function TS.Leaving(town, me, to)
    if not (town and me and to and to.wx and town.cont == to.cont) then return true end
    return dist(town.wx, town.wy, to.wx, to.wy) - dist(me.wx, me.wy, to.wx, to.wy) >= TS.WENT
end

-------------------------------------------------------------------------------
-- The trainer's name
-------------------------------------------------------------------------------
local function townOf(name)
    local pt = ns.places:Points(name)[1]
    local N = ns.nav
    local zone = pt and pt.map and (N.ZoneOf(pt.map) or pt.map)
    local where = zone and N.ZoneNameOf(zone)
    return where and (name .. ", " .. where) or name
end
TS.OTHERS = 4   -- the other trainers the tooltip names
-- Pure: the tooltip's line. at: the trainer's words; others: the rest's
function TS.Line(at, others)
    local s = "At " .. at .. "."
    if #others == 0 then return s end
    local more = #others - TS.OTHERS
    return s .. " Others: " .. table.concat(others, "; ", 1, math.min(#others, TS.OTHERS)) .. (more > 0 and string.format("; and %d more", more) or "") .. "."
end
-- Says which trainer a step is at: in its words (`trainText (name)`; 26.53.204: or `name: trainAsk`, "Slagg: ask about Breakfast
-- Omelette") and its tooltip. names: those it could be, nearest first
function TS.Name(g, name)
    if not ((g.trainText or g.trainAsk) and name) or g.trainer == name then return end
    local function form(who) return g.trainAsk and who .. ": " or "(" .. who .. ")" end
    local was = g.trainer
    g.trainer = name
    -- (Other rules add to a step's words, "(High Level Area)": only the name changes.)
    local a, b
    if was and g.text then a, b = g.text:find(form(was), 1, true) end
    g.text = a and (g.text:sub(1, a - 1) .. form(name) .. g.text:sub(b + 1)) or g.trainAsk and form(name) .. g.trainAsk or (g.trainText .. " " .. form(name))
    local others = {}
    for _, n in ipairs(g.npcs or {}) do if n ~= name then others[#others + 1] = townOf(n) end end
    g.details = g.details or {}
    local at = #g.details + 1
    for i, l in ipairs(g.details) do if l == g.trainLine then at = i end end
    g.trainLine = TS.Line(townOf(name), others)
    g.details[at] = g.trainLine
end
-- After each plan: the trainer the route goes to, which needn't be the one nearest you now.
function TS.AfterPlan(plan)
    for _, s in ipairs(plan or {}) do
        if (s.goal.trainText or s.goal.trainAsk) and s.point and s.point.npc then TS.Name(s.goal, s.point.npc) end
    end
end

-- The diagnostics' words: which rule has it where it is.
function TS.Why(g)
    local how = "training, by the Trainers tick"
    if g.trainWhen == "stuck" then return how .. "; at its cap, so a step of its own" end
    if g.trainWhen == "passing" then
        return how .. (g.inTown and "; a trainer is in this town: before you leave it" or "; it waits until the route passes a trainer")
    end
    return how
end
