-- The areas of your steps on the world map ("the cloud"): the ground where a step's mobs or things are, with every
-- spot known for them and a patrol's path. One switch of its own (26.52.109).
--
-- "I need the ability to hover over these different waypoints or steps and show the cloud ... I want that on by
-- default ... and now I'm doing a quest, and all it shows is the dot of the next step and not the cloud of where I need
-- to go and all the things I need to do."
--
-- Until then the areas went with a look: "Clean trail on the world map" (MapTrail.lua) drew none, and that look was made
-- the default (0.35.882), so they were gone for everyone. Two players want two things here: PLEASE DON'T FLIP THE DEFAULT.
-- It's on. Who likes the bare map unticks "Quest areas"; it stays unticked, updates and all.
--   With the clean trail: the step you're on and the one you point at, so the map stays clean.
--   With dots and labels: the later steps' too, faint, as before.
--   Off as it comes for one case: Z-Flow is among your add-ons and the clean trail, which is its look, is on. (As Flow Top Bar
--   stays off beside another bar.) That map has no areas, and whoever has it chose it.

local _, ns = ...
local MA = {}
ns.mapAreas = MA

-- (26.53.37: the game's words for it. "Another option that shows like areas for the quests ... it's like quest objectives
-- is the default one for the game.")
MA.NAME = "Quest areas"
MA.LABEL = "World map: quest areas"
MA.TIP = "Point at a step, in the Flow Router, on the Flow Tracker or on the map, and the region where its mobs or things are lights up, "
    .. "with a dot at every spot known for them. The step you're on shows its own all the time. Off: only the steps' points."
MA.BARE_MAP_ADDON = "ZFlow"

-- Pure: on as it comes?
function MA.Default(bareMapAddon, cleanTrail) return not (bareMapAddon and cleanTrail) end

-- Is it among your add-ons (loaded or not: the two can't both run)? Asked once: the list doesn't change in a session.
local installed
function MA.Installed()
    if installed == nil then
        installed = false
        local exists = C_AddOns and C_AddOns.DoesAddOnExist
        if exists then
            local ok, r = pcall(exists, MA.BARE_MAP_ADDON)
            installed = ok and ns.api.Safe(r) == true
        end
    end
    return installed
end

function MA.On()
    local v = ns.db.nav.mapAreas
    if v == nil then return MA.Default(MA.Installed(), ns.mapTrail ~= nil and ns.mapTrail.On()) end
    return v
end
function MA.SetOn(on)
    ns.db.nav.mapAreas = on and true or false
    if ns.mapOverlay then ns.mapOverlay.LookChanged() end
end

-- Pure: whose areas are drawn, how solid, in what order (the last is on top).
-- o: plan; on: the switch; clean: the clean trail; pointed: the key of the step pointed at; soloAt: its place in the plan
--   when it's shown alone; also: { [key] = true }, the steps shown with it (a stop of Flow Planner: M.PointAtSteps); none: a map with no areas (your waypoint alone, a continent's marks);
--   visible(i): within the steps the map shows; follows(s): done where you stand; members(goal): the steps on its row
--   (several quests' mobs in one area: Areas.lua), or nil.
-- -> { { i, level (MapOverlay's AREA_LEVELS), all (every place, not only the one the route goes to), spots } }
function MA.Plan(o)
    local out = {}
    if not o.on or o.none then return out end
    local plan = o.plan or {}
    local function row(goal)
        local set = {}
        for _, g in ipairs(goal and o.members and o.members(goal) or {}) do if g.key ~= nil then set[g.key] = true end end
        return set
    end
    local at
    for i, s in ipairs(plan) do if o.pointed ~= nil and s.goal.key == o.pointed then at = i end end
    local lit, next_ = row(at and plan[at].goal), row(plan[1] and plan[1].goal)
    for key in pairs(at and o.also or {}) do lit[key] = true end
    local function add(i)
        local s, key = plan[i], plan[i].goal.key
        if o.follows and o.follows(s) then return end
        if i == at or lit[key] then out[#out + 1] = { i = i, level = "lit", all = true, spots = true } return end
        if o.soloAt or not o.visible(i) then return end
        if i == 1 or next_[key] then
            out[#out + 1] = { i = i, level = o.pointed and "dim" or "plain", all = true, spots = true }
        elseif not o.clean then
            out[#out + 1] = { i = i, level = o.pointed and "dim" or "faint" }
        end
    end
    local function each(want)
        for i = #plan, 1, -1 do if i ~= at and (lit[plan[i].goal.key] == true) == want then add(i) end end
    end
    each(false); each(true)
    if at then add(at) end
    return out
end

-- Under the route's tick in the Flow button's right-click menu on the world map (MapButton.lua).
ns:Register("mapLayer", "areas", { order = 11.5, under = "route", label = MA.NAME, same = MA.LABEL, tip = MA.TIP, get = MA.On, set = MA.SetOn })

ns:OnLoad(function()
    if not (ns.settings and ns.settings.AddCheck) then return end
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = MA.LABEL, tip = MA.TIP, get = MA.On, set = MA.SetOn }
end)
