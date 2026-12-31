-------------------------------------------------------------------------------
-- Flow - Nav/StepMenu.lua
-- A step's right-click menu, the same wherever the step shows (26.53.42).
--
-- "None of these let me just say, take me to the trainer ... when I right click on it, I would expect it to be there.
-- That should work for whether I'm doing skinning, fishing, whatever." A profession step's right-click opened only how
-- profession steps show, and the entries of any other step were written out in five places.
--
--   SM.Items(g, o)     what any step's menu begins with: Open it, Add to my custom route (Ctrl: Set as ...), Only this
--                      quest (a quest's step), Point the arrow here, Skip this step (its ways in a pull-out). The world map's marks and areas, the Flow
--                      Router's and Flow Tracker's rows and the arrow add their own after it.
--   SM.AddProf(items)  a profession's step also has that profession's ticks (ProfChoice.lua PC.MenuItems: Focus on it,
--                      level it or keep what you gather), then one entry for your other professions and one for how
--                      profession steps show.
--   SM.Prof(what)      both, for what the professions' own line, tabs, drawer, small arrow and marks show. A herb, vein,
--                      beast or fishing spot isn't a step: only the arrow can be pointed there.
--
-- (26.53.95) A left click under "On your way" opens the same menu (left = true) without "Open it", so your custom route
-- comes first: "I would much prefer that over the open the step. The user could right-click and say open it."
-------------------------------------------------------------------------------

local _, ns = ...
local SM = {}
ns.stepMenu = SM

SM.POINT = "Point the arrow here (your waypoint)"
SM.GOLD = "A plan for the gold (Flow Auctions)"
SM.OTHERS = "My other professions"
SM.MINE = "My professions"
SM.LEFT_WORDS = "Click: add it to your custom route, and more. Right-click: the same, and open it."

local function pointItem(g, point)
    return { text = SM.POINT, func = function() ns.mapOverlay.PointHere(g, point) end }
end
-- o: owner (the frame clicked), point (the spot shown, else the step's nearest), blocked (it waits: can't be picked),
--    left (a left click: without "Open it")
function SM.Items(g, o)
    o = o or {}
    local N = ns.nav
    local items = {
        { title = true, text = ns.craftFirst.Text(g) or "This step" },
        { text = "Open it", func = function() N:OpenStop(g, o.owner) end },
        -- (A step across the sea can't be walked to, but its zeppelin or boat can: Crossings.lua.)
        -- (26.51.18) "Add to my custom route"; Ctrl held: "Set as my custom route (clears it first)".
        N.CustomStepItem(g, o.blocked and not (ns.crossings and ns.crossings.CanLead(g)) or false),
        pointItem(g, o.point),
        N.SkipItem(g),   -- (26.53.112: until cleared, for 30 minutes, for 2 levels, in its pull-out)
    }
    -- (26.53.125) A quest's step: that quest and nothing else (OnlyQuest.lua), one that waits too: the click says for what.
    local only = ns.onlyQuest.Item(ns.focus.QuestOf(g.key))
    if only then table.insert(items, 4, only) end
    -- (26.53.53) One that waits for gold: what to do for it.
    if g.unpayable then items[#items + 1] = { text = SM.GOLD, tip = "Flow Auctions' Gold view: what to list, what's still up, and what makes you the most gold an hour.", func = function() ns.goldPlan.Show() end } end
    if N.AddNotHere then N.AddNotHere(items, g) end   -- (0.35.1012: "Not here: use another", Nav/ServiceSwap.lua)
    if o.left then table.remove(items, 2) end
    return items
end
-- (0.35.786) Its quest line to your custom route, under the step's own entry (the Flow Router's and Flow Tracker's rows).
function SM.AddLine(items, g)
    local line = ns.focus and ns.focus.AddLineItem and ns.focus.AddLineItem(g)
    if not line then return end
    local at = #items + 1
    for i, it in ipairs(items) do if it.customAdd then at = i + 1 break end end   -- (by its mark, not its words)
    table.insert(items, at, line)
end

-- Pure: which profession a step is for, by its key ("train:Herbalism", "skill:Mining:190", "craft:Cooking:Roast"), or nil.
function SM.ProfOf(g)
    if not g then return nil end
    local prof = g.nearby and g.nearby.prof or ns.profFocus.ProfOf(g) or tostring(g.key or ""):match("^%a+:([^:]+)")
    for _, name in ipairs(ns.api.PROFESSION_NAMES) do if name == prof then return prof end end
    return nil
end
-- A profession's training Flow knows of and you can do, when it isn't the step clicked: "take me to the trainer".
local function trainerItem(prof, g)
    for _, x in ipairs(ns.nav:Goals() or {}) do
        if x ~= g and not x.blockedBy and x.points and x.points[1] and ns.trainStop.Key(x.key) and SM.ProfOf(x) == prof then
            return { text = "Point the arrow at the trainer", indent = true, tip = x.text, func = function() ns.mapOverlay.PointHere(x) end }
        end
    end
end
function SM.AddProf(items, g, prof)
    prof = prof or SM.ProfOf(g)
    if not prof and not (g and ns.nav.IsProfessionStop(g)) then return items end
    if prof then
        if not (#items == 1 and items[1].text == prof) then   -- (a tab with no step: its title says it)
            items[#items + 1] = { rule = true }
            items[#items + 1] = { text = prof, disabled = true, caption = true }
        end
        local rows = ns.profChoice.MenuItems(prof)
        items[#items + 1] = rows[1]
        items[#items + 1] = trainerItem(prof, g)
        for i = 2, #rows do items[#items + 1] = rows[i] end
    end
    local rest = ns.nav.ProfMenuItems(prof)
    for i = 2, #rest do items[#items + 1] = rest[i] end   -- (without its title: they're entries of this menu)
    return items
end

-- The menu for something your professions show. what: nil (no one thing: how profession steps show), or
--   goal (a step, or a herb's or beast's mark), point (its spot), prof (a profession's tab), owner, left (SM.Items)
function SM.Prof(what)
    local g = what and what.goal
    local prof = what and what.prof or SM.ProfOf(g)
    if not (g or prof) then return ns.nav.ProfMenuItems() end
    local items
    if g and not (g.nearby or g.fill) then
        items = SM.Items(g, what)
    else
        items = { { title = true, text = ns.craftFirst.Text(g) or prof } }
        if g then items[2] = pointItem(g, what.point) end
    end
    return SM.AddProf(items, g, prof)
end
-- What the professions' line shows now (the Flow Router's, the Flow Tracker's, the small arrow): your next profession
-- step, else the herb or vein it names.
function SM.Now(owner)
    local choice = ns.nav.profChoice
    if choice and choice.goal then return { goal = choice.goal, point = choice.point, owner = owner } end
    local T = ns.profTarget.Now()
    return T and { goal = T.goal, point = T.point, owner = owner } or nil
end
-- A profession's tab: its first step on the professions' route, else the nearest of what it gathers here.
function SM.Tab(prof, owner)
    for _, s in ipairs(ns.nav.profPlan or {}) do
        if s.goal and SM.ProfOf(s.goal) == prof then return { goal = s.goal, point = s.point, prof = prof, owner = owner } end
    end
    local T = ns.profDrawer.Target(prof)
    return { goal = T and T.goal, point = T and T.point, prof = prof, owner = owner }
end
