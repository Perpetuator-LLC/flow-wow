-------------------------------------------------------------------------------
-- Flow - Nav/StepMenu.lua
-- The right-click menu of a step or a quest, the same wherever it shows (26.53.42, 26.53.214).
--
-- "None of these let me just say, take me to the trainer ... when I right click on it, I would expect it to be there.
-- That should work for whether I'm doing skinning, fishing, whatever." A profession step's right-click opened only how
-- profession steps show, and the entries of any other step were written out in five places.
--
--   SM.Items(g, o)     what the menu of any step begins with, in this order:
--                        Open it                 (a quest in your log, with Ctrl held: Open in WoW's quest log)
--                        Only this quest         (a step with no quest: Only go here)
--                        Do this first           (you have a custom route: Add to my custom route; on it already: Take it off)
--                        Do its quest line first (Add its quest line to my custom route)
--                        Show on the map, Open in Flow Quest Log, Point the arrow here, Skip this step (its ways in a pull-out)
--                      With Ctrl held the two that add are "only this" too (Nav.lua N.ADD_WORDS). "If you don't have any custom
--                      route, then that menu option should say do this first ... Pick what you think users are going to use most."
--   SM.ForQuest(row)   the same for a quest in a list (Flow Quest Log), whether it has a step now or not.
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
SM.MAP = "Show on the map"
SM.GOLD = "A plan for the gold (Flow Auctions)"
SM.OTHERS = "My other professions"
SM.MINE = "My professions"
SM.LEFT_WORDS = "Click: only this, do it first, and more. Right-click: the same, and open it."

local function pointItem(g, point)
    return { text = SM.POINT, func = function() ns.mapOverlay.PointHere(g, point) end }
end

-------------------------------------------------------------------------------
-- The two entries that open a window of the game's. Flow never calls it (that would taint the map): the secure button of
-- MapOpen.lua is laid over the row while the mouse is on it, and passes your click to the game's own button. Where it can't
-- be (a fight), the click does what it always did: the quest or the place is marked, and Flow says which key opens the window.
-------------------------------------------------------------------------------
local hooked = setmetatable({}, { __mode = "k" })
local function over(row)
    row.menuRow = true   -- (it keeps its own look and tooltip under that button)
    if not hooked[row] then
        hooked[row] = true
        row:HookScript("OnHide", function(self) if ns.mapOpen.ArmedOn(self) then ns.mapOpen.Disarm(true) end end)
    end
end
-- "Open it". open: what a click does; id: its quest, in your log or not; title: its name
function SM.OpenItem(open, id, title)
    local N, O = ns.nav, ns.mapOpen
    local quest = id and ns.quests:InLog(id) and { key = id .. ":", title = title } or nil
    if not quest then return { text = "Open it", func = open } end
    local it = { ctrlWords = true }
    function it.refresh(row, ctrl)
        if ctrl == nil then ctrl = N.CtrlHeld() end
        row.text = ctrl and N.QUEST_GAME or "Open it"
        row.tip = ctrl and "WoW's own quest log, on this quest's full text." or "With Ctrl: in WoW's quest log."
    end
    it.refresh(it)
    function it.func() if N.CtrlHeld() then N.QuestInGame(quest) else open() end end
    function it.arm(row)
        if not N.CtrlHeld() then if O.ArmedOn(row) then O.Disarm(true) end return false end
        over(row)
        return O.Arm(row, "log", function() N:OpenInGame(quest) end, function(got) if got == "text" then ns.menu:Close() end end, id)
    end
    return it
end
-- "Show on the map". mark: marks it there; map: the map its place is on
function SM.MapItem(mark, map)
    return { text = SM.MAP,
        func = function()
            mark()
            if not (WorldMapFrame and WorldMapFrame:IsShown()) then ns:Print("press M: Flow marks it on your map.") end
        end,
        arm = function(row)
            over(row)
            return ns.mapOpen.Arm(row, "map", nil, function() ns.menu:Close(); mark() end, nil, map)
        end }
end

-- o: owner (the frame clicked), point (the spot shown, else the step's nearest), blocked (it waits: can't be picked),
--    left (a left click: without "Open it"); for a quest's row in a list: title, open, mark, add (what a click on "Do this first"
--    adds), after (OnlyQuest.lua OQ.Item), inList (it's Flow Quest Log's own: no entry to open that), noStep (it has none now)
function SM.Items(g, o)
    o = o or {}
    local N, id = ns.nav, ns.takeStep.About(g)
    local items = { { title = true, text = o.title or ns.craftFirst.Text(g) or "This step" } }
    local function add(it) if it then items[#items + 1] = it end end
    if not o.left then add(SM.OpenItem(o.open or function() N:OpenStop(g, o.owner) end, id, g.title)) end
    add(ns.eliteDeaths.MenuItem(g.key))   -- (26.53.299: it waits because you died there: the one click that takes it back)
    -- (26.53.125) That quest and nothing else (OnlyQuest.lua), one that waits too: the click says for what.
    add(ns.onlyQuest.StepItem(g, o.after))
    -- (A step across the sea can't be walked to, but its zeppelin or boat can: Crossings.lua.)
    add(N.CustomStepItem(g, o.blocked and not (ns.crossings and ns.crossings.CanLead(g)) or false, o.add))
    add(ns.focus.AddLineItem(g))
    if o.mark or g.points and g.points[1] then add(SM.MapItem(o.mark or function() ns.mapOverlay:Focus(g.key, 20) end, N.GoalMap(g))) end
    if id and not o.inList then add({ text = N.QUEST_LINK, func = function() ns.questReview.Select(id) end }) end
    if not o.noStep then
        add(pointItem(g, o.point))
        add(N.SkipItem(g))   -- (26.53.112: until cleared, for 30 minutes, for 2 levels, in its pull-out)
    end
    -- (26.53.53) One that waits for gold: what to do for it.
    if g.unpayable then add({ text = SM.GOLD, tip = "Flow Auctions' Gold view: what to list, what's still up, and what makes you the most gold an hour.", func = function() ns.goldPlan.Show() end }) end
    if N.AddNotHere and not o.noStep then N.AddNotHere(items, g) end   -- (0.35.1012: "Not here: use another", Nav/ServiceSwap.lua)
    return items
end
-- The same for a quest in a list. o: as SM.Items', with title
function SM.ForQuest(id, o)
    local g = ns.whyHere.StepOf(id)
    o.noStep = g == nil
    o.mark = o.mark or function() ns.perf.Later(0.2, function() pcall(ns.questPlaces.Show, id) end) end   -- (once the map is up)
    if not g then
        g = { key = (ns.quests:InLog(id) and id .. ":done" or "pickup:" .. id), title = o.title }
    end
    o.add = function(only)
        local title = ns.focus.AddQuest(id, o.title)
        if not only then ns:Print(title and ns.nav.AddedWords(title) or tostring(o.title) .. " is on your custom route already.") end
        return title
    end
    return SM.Items(g, o)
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
