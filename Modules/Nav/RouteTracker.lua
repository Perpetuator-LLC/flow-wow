-- Flow Tracker: everything to do around you and your waypoint (objectives
-- with counts, turn-ins, quests to accept, trainers...; they drop off as you
-- finish them), or your next steps as on the map (right-click its title).
-- Click a step to open it (the quest, or the map at that step); right-click a
-- step for its menu (skip, route, order).
-- Changing the route itself is done on the world map (click a step there).
--
-- Open or fold it with its header. It and Questie's tracker are separate:
-- either, both or neither can be open (0.35.154; it used to fold one when the
-- other opened).

local _, ns = ...
local RT = {}
ns.routeTracker = RT

local ROWS = 10
local frame

local function questieTracker()
    if not QuestieLoader then return nil end
    local ok, t = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieTracker")
    if ok and t and type(t.Collapse) == "function" then return t end
end

local function db() return ns.db.tracker end
-- (0.35.586) Where "Nearby: Peacebloom x3" goes: above your top step (unless you turn it off) or under the steps.
-- (26.53.37) Only when you ticked it yourself: as it comes, it's under "On your way" with what else you do in passing.
function RT.NearbyAbove() return (ns.db and ns.db.tracker and ns.db.tracker.nearbyBelow == false) or false end
-- Pure: how far the steps move down for it. shown: the line is there; above: it goes above them.
-- (0.35.649: and a little room above it: "a little buffer or padding above the herbalism or professions thing ...
-- It just like is touching".)
RT.NEARBY_PAD = 4
function RT.NearbyTop(shown, above) return (shown and above) and (17 + RT.NEARBY_PAD) or 0 end
-- Pure: the room the zone's note takes under the steps, from its words' height: they can take two lines
-- (26.52.64: the second one hung out under the tracker).
RT.NOTE_ROOM = 15
function RT.NoteRoom(height) return math.max(RT.NOTE_ROOM, math.ceil(tonumber(height) or 0) + 3) end
-- (0.35.632) Pure: the words for the next profession step, or nil. choice: Nav's N.profChoice.
function RT.ProfLine(choice)
    local g = choice and choice.goal
    if not g then return nil end
    local c = ns.theme and ns.theme.profSide or { 0.71, 0.55, 1 }
    return string.format("|cff%02x%02x%02x%s, %d yd|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255),
        tostring(ns.craftFirst.Text(g) or "Profession step"), math.floor((choice.d or 0) + 0.5))
end

-- Questie's own tracker on or off (Flow Settings: "Show Questie's tracker").
-- Flips Questie's own setting the way its tracker toggle does: no reload,
-- your tracked quests kept, and Questie's options show the same. (Questie's
-- Disable() would reload and clear your tracked quests.) Hidden, the Flow
-- Tracker undocks to its own spot. nil: Questie isn't loaded.
function RT.QuestieTrackerShown()
    local p = Questie and Questie.db and Questie.db.profile
    if not p then return nil end
    return p.trackerEnabled ~= false
end
function RT.SetQuestieTracker(show)
    local p = Questie and Questie.db and Questie.db.profile
    local t = questieTracker()
    if not (p and t) then ns:Print("Questie isn't loaded.") return false end
    p.trackerEnabled = show and true or false
    if type(t.Update) == "function" then pcall(t.Update, t) end
    if show and not t.started then
        ns:Print("Questie's tracker comes back at your next /reload (it was off when the game started).")
    end
    RT:Refresh()
    if not show and RT.GameTrackerWanted() and RT._gameTracker() then
        ns:Print("With Questie's tracker off, WoW's own quest tracker comes back at your next /reload. To hide that too: "
            .. "untick \"Show WoW's quest tracker\" (right-click the Flow Tracker's title).")
    end
    return true
end

-- WoW's own quest tracker (the list of tracked quests under the minimap),
-- shown or hidden: "Show WoW's quest tracker" in Flow Settings and in this
-- tracker's menu (0.35.170). Questie hides it while Questie's own tracker is
-- on; with Questie's off (above) the game's comes back at the next /reload,
-- over the Flow Tracker, which is what this is for.
--   nil (never chosen) or true: Flow leaves it to the game.
--   false: Flow hides it, and again each time the game shows it. In a fight
--          Flow waits until the fight is over (the frame can be protected).
local function gameTracker()
    return _G.ObjectiveTrackerFrame or _G.QuestWatchFrame or _G.WatchFrame
end
RT._gameTracker, RT._questieTracker = gameTracker, questieTracker   -- (the menu asks these: the tests stand in for them)
function RT.GameTrackerWanted() return db().gameTracker ~= false end
-- (26.53.171) Hidden because you chose so, with the Flow Tracker in its place? When that can't be drawn, the game's shows again.
function RT.HidesGame() return db().gameTracker == false and not ns.fallBack.IsDown("tracker") end
ns:Register("fallBack", "tracker", {
    words = "The Flow Tracker had an error, so the game's quest tracker is back. /reload tries Flow's again.",
    stands = function() return db().gameTracker == false end,
    goesOn = true,   -- (drawn again at the next change: nothing is taken away)
    back = {
        { "the game's quest tracker in sight", function() local f = RT._gameTracker(); if f and f.SetAlpha then f:SetAlpha(1) end end, fight = true },
        { "the game's quest tracker", function() local f = RT._gameTracker(); if f then f:Show() end end },
    },
})

-- Pure: what to do with it now. want: your setting; shown: it's showing;
-- combat: a fight is on. "hide", "wait" (until the fight is over) or nil.
function RT.GameTrackerStep(want, shown, combat)
    if want ~= false or not shown then return nil end
    return combat and "wait" or "hide"
end

local gtHooked, gtAfterFight = {}, nil
-- Each time the game's own tracker comes up, a line for the log (the first
-- few a session) with everything that decides what Flow does about it, so a
-- report of "the WoW tracker keeps popping up" can be traced: your setting,
-- a fight or not, a dungeon or not, Questie's tracker, the frame's kind.
RT.gameShows = 0
function RT.GameTrackerLine(setting, combat, instance, questie, protected, name)
    return string.format("the game's quest tracker (%s) came up: your setting %s, %s, %s, Questie's tracker %s, %s", tostring(name or "?"),
        setting == false and "hide it" or "leave it to the game", combat and "in a fight" or "no fight",
        instance and ("in " .. tostring(instance)) or "not in an instance",
        questie == nil and "not loaded" or (questie and "on" or "off"), protected and "a protected frame" or "not protected")
end
function RT.NoteGameTracker(f)
    RT.gameShows = RT.gameShows + 1
    if RT.gameShows > 6 then return end
    local inside, kind = ns.inside.Where()
    ns:Log("tracker", RT.GameTrackerLine(db().gameTracker, InCombatLockdown() and true or false, inside and kind or nil,
        RT.QuestieTrackerShown(), f.IsProtected and f:IsProtected() and true or false, f.GetName and f:GetName()))
end
function RT.ApplyGameTracker(f)
    f = f or gameTracker()
    if not f then return nil end
    local step = RT.GameTrackerStep(not RT.HidesGame(), f:IsShown() and true or false, InCombatLockdown() and true or false)
    if step == "wait" then
        -- In a fight it can't be hidden (a protected frame), but it can be made
        -- see-through, which the game allows: "while I was running Ragefire
        -- Chasm it was showing me the WoW quest tracker periodically ... super
        -- annoying in a group" (0.35.217: it showed at every quest update in a
        -- fight and stayed until the fight was over).
        gtAfterFight = "hide"
        if f.SetAlpha then pcall(f.SetAlpha, f, 0) end
    elseif step == "hide" then
        f:Hide()
        if f.SetAlpha then pcall(f.SetAlpha, f, 1) end   -- (ready for when you want it back)
    end
    return step
end
-- Hidden stays hidden: each time the game shows it again, it's hidden again.
local function hookGameTracker(f)
    if not f or gtHooked[f] or not f.HookScript then return end
    gtHooked[f] = true
    f:HookScript("OnShow", function(self)
        pcall(RT.NoteGameTracker, self)
        RT.ApplyGameTracker(self)
    end)
end
function RT.SetGameTracker(show)
    db().gameTracker = show and true or false
    local f = gameTracker()
    if not f then ns:Print("Flow doesn't know this client's own quest tracker.") return false end
    hookGameTracker(f)
    if not show then
        RT.ApplyGameTracker(f)
    elseif InCombatLockdown() then
        gtAfterFight = "show"
    else
        if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
        f:Show()   -- back to the game (and to Questie, which hides it while its own tracker is on)
    end
    return true
end
ns:On("PLAYER_REGEN_ENABLED", function()
    local what = gtAfterFight
    gtAfterFight = nil
    local f = what and gameTracker()
    if not f then return end
    if what == "show" then
        if f.SetAlpha then pcall(f.SetAlpha, f, 1) end
        if db().gameTracker ~= false then f:Show() end
    else
        RT.ApplyGameTracker(f)
        if f.SetAlpha and not f:IsShown() then pcall(f.SetAlpha, f, 1) end
    end
end)
-- At login: hidden if that's your setting (now, and once more a little later
-- for a tracker the game builds late).
ns:On("PLAYER_ENTERING_WORLD", function()
    -- (Watched whatever your setting, for the log; hidden only if you chose that.)
    local function hide()
        local f = gameTracker()
        hookGameTracker(f)
        RT.ApplyGameTracker(f)
    end
    hide()
    ns.perf.After(3, hide)
end)

-- Open ("flow") or fold ("none") the Flow Tracker. Questie's tracker is left
-- as it is: each is opened and folded by its own header.
function RT:Open(which)
    db().open = (which == "flow") and "flow" or "none"
    self:Refresh()
end

-- "All steps in this area" (Steps on the map; off unless chosen): the
-- tracker lists every step around you and your waypoint, like the map; else
-- your next N steps. One setting for both (Nav.lua N:AreaMode).
function RT.Here() return ns.nav:AreaMode() end

-- Pure: the rows of the plan steps that are "here" (N.HereStops), each row once, by its first step.
--   fold: Areas.lua's AR.FoldOf(plan) (nil: a row per step)
function RT.HereRows(plan, here, fold)
    local out, seen = {}, {}
    for _, pi in ipairs(here or {}) do
        local lead = fold and fold.leadOf[pi] or pi
        if plan[lead] and not seen[lead] then seen[lead] = true; out[#out + 1] = lead end
    end
    table.sort(out)
    return out
end

-- Pure: which plan steps the Flow Tracker's rows show (each the first of its row), and how many rows
-- the route may take (the rest go to blocked steps).
--   fold: AR.FoldOf(plan) or nil; here: "everything here" is on; shown: Steps on the map (nil: all);
--   lead: how many plan steps the group your next step leads is (AR.Lead); hereStops: N.HereStops.
-- (0.35.431: the whole group your next step leads, however few steps you asked for. 0.35.861: in rows,
-- an area's kills being one.)
function RT.RowIndexes(plan, fold, here, shown, lead, hereStops)
    if here then return RT.HereRows(plan, hereStops, fold), ROWS end
    local rows = fold and fold.rows
    if not rows then
        rows = {}
        for i in ipairs(plan or {}) do rows[i] = { i = i } end
    end
    local leadRows = fold and ns.areas.RowsUpTo(fold, lead or 1) or lead or 1
    if leadRows < 1 then leadRows = 1 end
    local want = shown and math.max(shown, leadRows) or ROWS
    local idx = {}
    for r = 1, math.min(#rows, want) do idx[r] = rows[r].i end
    return idx, math.min(ROWS, math.max(shown or ROWS, leadRows))
end
-- Pure: what the rows are: the steps you walk to first, then what's done on the way to them (26.52.95, Spread.lua, and
-- RareDrops.lua's groups). (26.53.5) "So many eyeballs to click on ...": nine of ten rows were "On the way: Kill Bookie
-- Herod ...". RT.WAYS of those at most, and never one in a step's place: the rest are behind one row, "and 4 more on the
-- way", that opens them on a click (then the steps make room, all but the first).
--   idx, nRows: RT.RowIndexes'; groups: RareDrops.lua's; open: you clicked that row
-- -> { { i = plan index } | { goal = a group } | { more = n, goals } | { fewer = true } }, how many rows in all may be used
-- way = true on those under the heading "On your way" (26.53.37, OnYourWay.lua: the Flow Router lists the same).
RT.WAYS = ns.onYourWay.FEW
function RT.Rows(plan, idx, nRows, groups, open)
    local out, ways = {}, ns.onYourWay.List(plan, groups)
    local had = 0   -- (those that had a row already)
    for _, i in ipairs(idx) do
        if ns.onYourWay.Is(plan[i], i) then had = had + 1
        elseif #out < nRows then out[#out + 1] = { i = i } end
    end
    if #ways == 0 then return out, nRows end
    local spare, show = nRows - #out - had, #ways
    local function keep(n) for k = #out, n + 1, -1 do out[k] = nil end end
    if show > RT.WAYS or show > ROWS - #out then
        if open then show = math.min(show, ROWS - 2); keep(ROWS - show - 1)
        else keep(ROWS - 1); show = math.min(show, RT.WAYS, ROWS - #out - 1) end
        local rest = {}
        for k = show + 1, #ways do rest[#rest + 1] = ways[k].goal end
        for k = 1, show do ways[k].way = true; out[#out + 1] = ways[k] end
        if open then out[#out + 1] = { fewer = true, way = true, goals = rest }
        else out[#out + 1] = { more = #rest, way = true, all = show == 0, goals = rest } end
    else
        for k = 1, show do ways[k].way = true; out[#out + 1] = ways[k] end
    end
    return out, math.min(ROWS, #out + math.max(0, spare))
end
-- (26.53.59) The steps the tracker has for where you are, for Flow Look's Auto (LookAuto.lua): those round you and your
-- next step (N.IsHere), an area's kills all of them, and what's done on your way, also behind "and 4 more". Not one listed
-- for later, somewhere else. idx: RT.RowIndexes'; here: they're all "here" already; stay: { [step's key] = true }, those it has
-- already: they count until you're RT.AREA_GO yards off, so walking along the edge doesn't put them in and out -> { goals }
RT.AREA_GO = (ns.nav.HERE_YARDS or 150) + 50
local function isHere(plan, i, p, stay)
    local g = plan[i] and plan[i].goal
    return ns.nav.IsHere(plan, i, p, stay and g and stay[g.key] and RT.AREA_GO or nil)
end
function RT.AreaGoals(plan, idx, fold, here, p, stay)
    local out = {}
    for _, i in ipairs(idx) do
        if here or isHere(plan, i, p, stay) then
            for _, g in ipairs(fold and fold.members[i] or { plan[i].goal }) do out[#out + 1] = g end
        end
    end
    for _, w in ipairs(ns.onYourWay.List(plan)) do out[#out + 1] = w.goal end
    return out
end
-- The same as it is now, whether the tracker is open, folded or hidden.
function RT.AreaNow(plan, stay)
    local p, here, fold = ns.nav:PlayerPos(), RT.Here(), ns.areas and ns.areas.FoldOf(plan) or nil
    local at
    if here then
        at = {}
        for i in ipairs(plan) do if isHere(plan, i, p, stay) then at[#at + 1] = i end end
    end
    return RT.AreaGoals(plan, (RT.RowIndexes(plan, fold, here, ns.nav:StopsShown(), ns.areas and ns.areas.Lead(plan) or 1, at)), fold, here, p, stay)
end
-- The row for the rest of them: its words, its tooltip and its click (RT.ClickEntry).
RT.waysOpen = false
function RT.WayEntry(row)
    local e = { key = "ways", click = function() RT.waysOpen = not RT.waysOpen; GameTooltip:Hide(); RT:Refresh() end }
    local words, tip = ns.onYourWay.MoreWords(row.goals or {}, row.fewer == true, row.all)
    e.text, e.tip = "|cff888888" .. words .. "|r", tip
    return e
end
-- Pure: where each thing in the tracker's list stands, in pixels under its header.
--   top: the professions' line stands above the steps (RT.NearbyTop); steps: rows of steps you go to; ways: rows done in
--   passing; prof: the professions' line is there (under them, unless top)
--   -> { steps, head (nil: no heading), ways, prof, tail (what stands under it all) }
function RT.Places(top, steps, ways, prof)
    local out = { steps = 4 + top }
    local y = out.steps + steps * 17
    local under = prof and top == 0
    if ways > 0 or under then
        out.head = y + (steps > 0 and RT.HEAD_GAP or 0)
        y = out.head + ns.onYourWay.HEAD_H
    end
    out.ways = y
    y = y + ways * 17
    if under then out.prof = y; y = y + 17 elseif prof then out.prof = 4 + RT.NEARBY_PAD end
    out.tail = y
    return out
end
RT.HEAD_GAP = 3
-- (26.53.167) What's under that heading stands in the light panel it has in the Flow Router (UI/Drawer.lua), fainter and
-- without the line at its end: the tracker ends there, and it stays quiet over the world. Nothing folds here. places:
-- RT.Places', nil: none.
-- One that can't be drawn is left out: the rows stand without it.
function RT.PaintWay(body, places)
    local ok, err = pcall(function()
        if not (places and places.head) then
            if body.wayDrawer then body.wayDrawer:Hide() end
            return
        end
        body.wayDrawer = body.wayDrawer or ns.ui.Drawer(body, { left = 4, right = 3, faint = 0.6 })
        body.wayDrawer:Put(-places.head, ns.onYourWay.HEAD_H, -places.tail)
    end)
    if ok then return true end
    ns.problems.Note("data", "the Flow Tracker's panel of On your way", tostring(err))
    if body.wayDrawer then pcall(body.wayDrawer.Hide, body.wayDrawer); body.wayDrawer.flowLooks = nil end
    return false
end
-- A row's step lights up on the minimap and, when it's open, on the world map.
function RT.Light(row)
    local g = row.goal
    if ns.minimapPin and ns.minimapPin.SetHover then
        pcall(function() ns.minimapPin:SetHover(ns.onYourWay.Placed(g, (ns.nav:PlayerPos() or {}).map)) end)
    end
    if ns.mapOverlay and ns.mapOverlay.Hover then ns.mapOverlay.Hover(row.key, g) end
end
RT._Frame = function() return frame end   -- (tests)
function RT:SetHere(on) ns.nav:SetArea(on) end

-- The mouse has left the steps (and the grace has run out, HoverList.lua): the
-- minimap and the map go back to the step you're heading to.
function RT.HoverClear()
    if ns.minimapPin and ns.minimapPin.SetHover then pcall(ns.minimapPin.SetHover, ns.minimapPin, nil) end
    if ns.mapOverlay and ns.mapOverlay.Hover then ns.mapOverlay.Hover(nil) end
end

-- The tracker's own rows (its ticks follow: S.HOMES.tracker).
function RT.OwnRows()
    local items = {
        { text = "Open", checked = db().open == "flow",
          func = function() RT:Open(db().open == "flow" and "none" or "flow") end },
    }
    if RT._questieTracker() then
        items[#items + 1] = { text = "Docked under Questie's tracker", checked = db().dock ~= false,
            func = function() ns.commands.tracker(db().dock ~= false and "undock" or "dock") end }
        items[#items + 1] = { text = "Show Questie's tracker", checked = RT.QuestieTrackerShown() ~= false,
            func = function() RT.SetQuestieTracker(RT.QuestieTrackerShown() == false) end }
    end
    if RT._gameTracker() then
        items[#items + 1] = { text = "Show WoW's quest tracker", checked = RT.GameTrackerWanted(),
            func = function() RT.SetGameTracker(not RT.GameTrackerWanted()) end }
    end
    items[#items + 1] = { text = "Hide the Flow Tracker (/flow tracker on)", func = function() ns.commands.tracker("off") end }
    return items
end
-- Right-click on the title: the tracker's own options (0.35.609: every Flow setting about it), then the route's.
function RT.MenuItems()
    local okW, items = pcall(ns.settings.HomeRows, "tracker")
    if not okW then items = RT.OwnRows() end
    items[#items + 1] = { sep = true }
    for _, it in ipairs(ns.menu:RouteItems()) do items[#items + 1] = it end
    return items
end

local function build()
    local f = CreateFrame("Frame", "FlowTracker", UIParent)
    f:SetWidth(260)
    f:SetFrameStrata("MEDIUM")
    local p = db().point
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -230) end
    -- Always hang from the top-left corner, so collapsing shrinks it up into
    -- the header instead of towards its middle. (Older saves used other anchors.)
    -- (0.35.547: its top-left corner kept from the nearest edge or the middle, not the
    -- bottom-left corner: on a smaller screen it was pushed into the top-right corner.
    -- ScreenChange.lua.)
    local function pinTop()
        if f.docked then return end
        local point = ns.PinToScreen(f, "TOPLEFT")
        if not point then return end
        db().point = point
        if ns.screenChange then ns.screenChange.AfterDrag(f) end
    end
    f.pinTop = pinTop
    if ns.Placed then
        ns.Placed(f, function()
            local q = db().point
            if f.docked or not q then return end
            f:ClearAllPoints()
            f:SetPoint(q[1], UIParent, q[2], q[3], q[4])
        end)
    end
    if not p or p[1] ~= "TOPLEFT" then C_Timer.After(0, pinTop) end
    local o = ns.theme.arrow

    -- Header: Flow's title bar (Theme.lua), the same on every Flow panel.
    local h = ns.theme:TitleBar(f, nil, ns.theme.LOGO, "Button")   -- (0.35.827: Flow's logo; it was a map)
    -- Shown in place of the map icon while the route is being redone: the
    -- game's own loading spinner if this client has it, else a turning arrow.
    local okS, spinner = pcall(CreateFrame, "Frame", nil, h, "LoadingSpinnerTemplate")
    if okS and spinner then
        spinner:SetSize(20, 20); spinner:SetPoint("CENTER", h.icon)
        local anim = spinner.Anim or spinner.AnimFrame
        h.spin = { Show = function() spinner:Show(); if anim and anim.Play then anim:Play() end end,
                   Hide = function() spinner:Hide(); if anim and anim.Stop then anim:Stop() end end }
        spinner:Hide()
    else
        local t = h:CreateTexture(nil, "OVERLAY")
        t:SetSize(16, 16); t:SetPoint("CENTER", h.icon)
        t:SetTexture("Interface\\Minimap\\MinimapArrow")
        t:SetVertexColor(o[1], o[2], o[3], 1)
        local ag = t:CreateAnimationGroup(); ag:SetLooping("REPEAT")
        local r = ag:CreateAnimation("Rotation"); r:SetDegrees(-360); r:SetDuration(1)
        h.spin = { Show = function() t:Show(); ag:Play() end, Hide = function() ag:Stop(); t:Hide() end }
        t:Hide()
    end
    RT.TitleParts(h)
    -- Left-click: open or fold it. Right-click: its menu.
    h:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    h:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns.menu:Open(RT.MenuItems(), { fightOK = true }) return end
        RT:Open(db().open == "flow" and "none" or "flow")
    end)
    h:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Flow Tracker", 1, 1, 1)
        local lead = not RT.groupShown and RT.Leading() or nil
        if lead then GameTooltip:AddLine("Your route: " .. lead .. ". The bar under the tracker changes or stops it.", 1, 1, 1, true) end
        GameTooltip:AddLine("Click: open or fold it. Right-click: its menu. Ctrl-drag: move it.", 0.8, 0.8, 0.8, true)
        RT.AddFightNote(GameTooltip, "It moves only out of a fight.")
        local locked = ns.nav and ns.nav.blockedGoals and #ns.nav.blockedGoals or 0
        if locked > 0 then
            GameTooltip:AddLine(string.format("The lock: %d step%s held back for now (no money for it yet, no known place...). The Flow Router lists them with the reason.",
                locked, locked == 1 and " is" or "s are"), 1, 0.45, 0.45, true)
        end
        GameTooltip:Show()
    end)
    h:SetScript("OnLeave", function() GameTooltip:Hide() end)
    h:RegisterForDrag("LeftButton")  -- Ctrl-drag the header to move the tracker
    -- Ctrl-drag the header to move it. Docked under Questie's tracker, the
    -- drag undocks it; drop it just under Questie's tracker to dock again.
    local function undock()
        if f.docked then
            local l, tp = f:GetLeft(), f:GetTop()
            db().dock = false
            f.docked = false
            if l and tp then
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, tp)
            end
        end
    end
    h:SetScript("OnDragStart", function()
        if not (ns.MoveKeyDown() and ns.MovableNow(f)) then return end   -- (26.51.47: in a fight too; 0.35.608 kept it still)
        undock()
        f:StartMoving()
    end)
    local function dropped(was)
        f:StopMovingOrSizing()
        f.pinTop()
        local q = _G.Questie_BaseFrame
        if q and q:IsShown() and q:GetLeft() and f:GetLeft()
            and math.abs(f:GetLeft() - q:GetLeft()) < 40 and math.abs(f:GetTop() - q:GetBottom()) < 40 then
            db().dock = true
            if not was then ns:Print("Flow Tracker docked under Questie's tracker again.") end
            RT:Refresh()
        end
    end
    h:SetScript("OnDragStop", function() dropped() end)
    -- (26.53.293) Its handle in Flow Edit Mode drags the whole of it and then asks this: what it did wasn't kept, and a docked one went back.
    f:SetScript("OnDragStop", function()
        local was = f.docked
        undock()
        dropped(was)
    end)
    f:SetMovable(true); f:SetClampedToScreen(true)
    f.header = h

    f.body = CreateFrame("Frame", nil, f)
    f.body:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, 0)
    f.body:SetPoint("TOPRIGHT", h, "BOTTOMRIGHT", 0, 0)
    f.body.bg = f.body:CreateTexture(nil, "BACKGROUND"); f.body.bg:SetAllPoints()
    f.body.bg:SetColorTexture(0, 0, 0, 0.45)
    -- A faint rail down the left edge with a small down chevron at the end:
    -- the steps run top to bottom, 1 then 2 then 3.
    f.body.rail = f.body:CreateTexture(nil, "BORDER")
    f.body.rail:SetWidth(1)
    f.body.rail:SetPoint("TOPLEFT", 3, -6)
    f.body.rail:SetColorTexture(1, 1, 1, 0.14)
    f.body.chev = { f.body:CreateLine(nil, "BORDER"), f.body:CreateLine(nil, "BORDER") }
    for _, l in ipairs(f.body.chev) do l:SetThickness(1); l:SetColorTexture(1, 1, 1, 0.22) end
    f.rows = {}
    -- (0.35.857) Pointing down the steps: each row's mouse area covers the gap to the
    -- next, and the minimap and map go back to your step only once the mouse has
    -- left the rows for a moment (HoverList.lua): no flicker between rows.
    RT.hover = RT.hover or ns.hoverList.New("Flow Tracker", function() RT.HoverClear() end)
    local hover = RT.hover
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, f.body)
        r:SetHeight(16)
        r:SetPoint("TOPLEFT", 8, -4 - (i - 1) * 17)
        r:SetPoint("TOPRIGHT", -6, -4 - (i - 1) * 17)
        ns.hoverList.Cover(r, 17, 16)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.open = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.open:SetPoint("RIGHT", 0, 0)
        r.open:SetText("open")
        r.open:Hide()
        r.text:SetPoint("LEFT"); r.text:SetPoint("RIGHT", r.open, "LEFT", -4, 0)
        r.text:SetHeight(16); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
        r.hl = r:CreateTexture(nil, "HIGHLIGHT"); r.hl:SetAllPoints(); r.hl:SetColorTexture(1, 1, 1, 0.08)
        r:SetScript("OnClick", function(self, button)
            if self.entry then return RT.ClickEntry(self, button) end   -- (a group's row: DungeonTracker.lua)
            if not self.goal then return end
            RT.Light(self)
            local g = self.goal
            local left = self.way and button ~= "RightButton"   -- (26.53.95: under "On your way" a left click has the menu too)
            if left or button == "RightButton" then
                local SM = ns.stepMenu   -- (26.53.42: one list for every step's menu)
                local items = SM.Items(g, { owner = self, blocked = self.blocked ~= nil, left = left })
                -- (0.35.786) Flow Quest Line.
                local badge = ns.questLine and ns.questLine.Badge(g)
                if badge then
                    items[#items + 1] = { text = badge.kind == "dungeon" and "Its dungeon's quests" or ("Its quest line (" .. badge.text .. ")"),
                        func = function() ns.questLine.Open(badge, g) end }
                end
                for _, it in ipairs(ns.lookEye and ns.lookEye.MenuItems(g, self.members) or {}) do items[#items + 1] = it end   -- (26.52.93: a common mob too)
                for _, it in ipairs(ns.focus and ns.focus.MenuItems(g) or {}) do items[#items + 1] = it end
                SM.AddProf(items, g)
                if not left then
                    items[#items + 1] = { sep = true }
                    for _, it in ipairs(ns.menu:RouteItems()) do items[#items + 1] = it end
                end
                ns.menu:Open(items, { fightOK = true })
            elseif self.blocked then
                ns:Print((g.text or "that step") .. ": " .. (self.blocked.blockedBy or "blocked"))
            else
                ns.nav:OpenStop(g, self)
            end
        end)
        r:SetScript("OnEnter", function(self)
            if self.entry then
                ns.Tip(self, "ANCHOR_LEFT")
                for k, l in ipairs(self.entry.tip or {}) do
                    if k == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
                end
                if self.entry.click then self.open:Show(); ns.nav:ClickCursor(true) end
                GameTooltip:Show()
                return
            end
            if not self.goal then return end
            hover:Enter(self)
            RT.Light(self)
            ns.Tip(self, "ANCHOR_LEFT")
            -- Clickable rows say so: hand cursor and an "open" hint.
            if not self.blocked then self.open:Show(); ns.nav:ClickCursor(true) end
            ns.stepTip.Keep(self)
            ns.nav:FillTooltip(GameTooltip, self.goal, self.blocked
                and "Joins the route by itself once that's sorted. Right-click: menu."
                or self.way and ns.stepMenu.LEFT_WORDS or "Click: open it. Right-click: menu. (Change the route on the world map.)")
            if ns.nav.MoreHeld() then RT.AddFightNote(GameTooltip) end   -- (with the rest of what clicks do)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function(self)
            GameTooltip:Hide(); self.open:Hide(); ns.nav:ClickCursor(false)
            if not self.entry then hover:Leave(self) end   -- (its area stays lit until the mouse settles elsewhere: RT.HoverClear)
        end)
        f.rows[i] = r
    end
    -- (26.53.37) The heading over what's done in passing: OnYourWay.lua.
    f.way = f.body:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.way:SetJustifyH("LEFT"); f.way:SetHeight(ns.onYourWay.HEAD_H)
    f.way:SetText(ns.onYourWay.TITLE)
    f.way:Hide()
    -- Your professions' line there: the ore and herbs you can gather around you and your next
    -- step (Crafting/Nearby.lua), then what else this zone has. Not a step, just "while you're here".
    local nb = CreateFrame("Button", nil, f.body)
    nb:SetHeight(16)
    nb.text = nb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    nb.text:SetAllPoints(); nb.text:SetJustifyH("LEFT"); nb.text:SetWordWrap(false)
    ns.hoverList.Cover(nb, 17, 16)
    nb:RegisterForClicks("LeftButtonUp", "RightButtonUp")   -- (26.53.42: its step's menu, as the Flow Router's line)
    nb:SetScript("OnClick", function(self, button) ns.mapOverlay.ProfLineClick(self, button) end)
    function nb:Tip()
        ns.Tip(self, "ANCHOR_LEFT")
        local d = self.drop
        if d then
            GameTooltip:AddLine("Quest drop around here")
            GameTooltip:AddLine(string.format("%s, from %s, starts the quest %s. Kill them and loot it; their nameplates show a yellow !.",
                d.item, d.mob or "mobs here", d.quest or "?"), 1, 1, 1, true)
            if d.words then GameTooltip:AddLine("How likely: " .. d.words .. ".", 0.75, 0.75, 0.75, true) end
            GameTooltip:AddLine(" ")
        end
        -- (26.52.64) Where your professions send you now, as in the Flow Router (ProfTarget.lua).
        local T, stop = ns.mapOverlay.ProfPointed()
        if T then
            local o = ns.profTarget.About(T, stop, ns.mapOverlay.OffShownMap(T.point))
            o.click = ns.mapOverlay.ProfLineWords(T)
            ns.profTarget.Fill(GameTooltip, T, o)
            GameTooltip:AddLine(" ")
        end
        if #(self.counts or {}) > 0 then GameTooltip:AddLine("Your professions, while you're here") end
        for _, e in ipairs(self.counts or {}) do
            GameTooltip:AddDoubleLine(string.format("|T%s:14:14|t %s", ns.nearby.ICON[e.prof] or "", e.name),
                string.format("%d spot(s)%s", e.n, e.skillUp and ", raises your skill" or ""), 1, 1, 1, 0.8, 0.8, 0.8)
        end
        if #(self.counts or {}) > 0 then
            GameTooltip:AddLine("Where they spawn within " .. ns.nearby.RADIUS .. " yd of you and your next step: the rings on the minimap. Not a step of its own.", 0.8, 0.8, 0.8, true)
        end
        -- (26.53.37) And what else to look for in this zone.
        local first = true
        for _, k in ipairs(self.kinds or {}) do
            if not k.n then
                if first then GameTooltip:AddLine("Elsewhere in this zone"); first = false end
                GameTooltip:AddDoubleLine(string.format("|T%s:14:14|t %s", ns.onYourWay.Icon(k.prof), k.name),
                    k.need and "your route needs it" or k.up and "raises your skill" or " ", 1, 1, 1, 0.8, 0.8, 0.8)
            end
        end
        GameTooltip:Show()
    end
    -- (26.52.64) Pointing at it: the world map, when it's open, shows the place, as the Flow Router's line does.
    nb:SetScript("OnEnter", function(self)
        hover:Enter(self)
        ns.mapOverlay.HoverProf(self)
        self:Tip()
    end)
    nb:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        hover:Leave(self)
    end)
    nb:Hide()
    f.nearby = nb
    -- "Your picked zones are done: next, Desolace": it needs you, so it's said here too. (26.53.37: "Finishing Elwynn
    -- Forest first" was here as well. "I don't even know if we want that to be in the flow tracker. That's fine in
    -- the flow router": it's in the Flow Router's title.)
    f.zone = f.body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.zone:SetJustifyH("LEFT")
    f.zone:Hide()
    return f
end

-- Docked under Questie's tracker (default when Questie is there): one
-- column. Flow's header hangs from the bottom of Questie's tracker and its
-- list opens downward; only one of the two is open at a time (or neither).
-- Move Questie's tracker and Flow's follows; when Questie's opens, Flow's
-- header moves down with it.
-- /flow tracker undock puts it back where you dragged it.
local function questieFrame()
    if db().dock == false then return nil end
    local q = _G.Questie_BaseFrame
    if q and q:IsShown() and q:GetWidth() > 50 then return q end
end

local function layout(q)
    local docked = q ~= nil
    if frame.docked ~= docked then
        frame.docked = docked
        frame:ClearAllPoints()
        if not docked then
            local p = db().point
            if p then frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
            else frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -230) end
        end
    end
    if docked then
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", q, "BOTTOMLEFT", 0, -2)
        frame.dockedW = q:GetWidth()
        frame:SetWidth(math.max(220, math.min(360, q:GetWidth())))
    else
        frame:SetWidth(260)
    end
end

-- (26.53.81) A group that says by itself when it has something new (its `still`): the look twice a second, or every two, has
-- nothing to do then. It was about 600 looks in a 19-minute dungeon. Questie's tracker, which Flow's hangs from, may have
-- come, gone or changed its width: that still is.
function RT.Still(q)
    if not (RT.groupStill and frame and frame:IsShown() and RT.groupStill()) then return false end
    return (q ~= nil) == (frame.docked == true) and (q == nil or q:GetWidth() == frame.dockedW)
end

RT.ITEM_ROOM = 18   -- room at a row's right end for its quest item

-- The header's words: its title, and (a text of their own, at the right) the
-- locked steps as a lock and a number. "9 blocked" didn't fit beside "1 here,
-- 29 steps" and was cut to "9..." (0.35.186); as the title's tail the lock
-- was still the first thing cut, through its picture code, while the route
-- was being worked out: "|..." (0.35.189). The header's tooltip says what
-- the lock means.
--   count: "1 here, 29 steps"; busy: the route is being worked out; nBlocked: locked steps
-- -> title, locked ("" when nothing is locked)
-------------------------------------------------------------------------------
-- A group in place of the route (0.35.916): a `trackerGroup` registration whose
-- rows(max) returns rows (and the title's words) takes the tracker while it has
-- any; nil gives it back to the route. Inside a dungeon, DungeonTracker.lua's.
-- Its rows are plain buttons: a click calls the row's click(row, button), which
-- opens a Flow window, so they work in a fight.
-------------------------------------------------------------------------------
RT.groupFailed = {}
-- (0.35.928) A group's button: on the tracker's title bar (the group's `button`) and on a row (the row's
-- `button`). def = { icon, words (optional, beside the icon), tip = lines or function() -> lines,
-- click = function(button, mouseButton) }. A plain Flow button: it works in a fight.
function RT.MakeButton(parent, size)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(size, size)
    b.icon:SetPoint("LEFT")
    b.words = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.words:SetPoint("LEFT", b.icon, "RIGHT", 2, 0)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 0.82, 0.1, 0.25)
    b:SetScript("OnClick", function(self, mb)
        local def = self.def
        if not (def and def.click) then return end
        local ok, err = pcall(def.click, self, mb)
        if not ok then ns:Log("tracker", "a group's button: " .. tostring(err)) end
    end)
    b:SetScript("OnEnter", function(self)
        local def = self.def
        if not def then return end
        local lines = type(def.tip) == "function" and def.tip() or def.tip or {}
        ns.Tip(self, "ANCHOR_LEFT")
        for k, l in ipairs(lines) do
            if k == 1 then GameTooltip:AddLine(l, 1, 1, 1) else GameTooltip:AddLine(l, 0.85, 0.85, 0.85, true) end
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:Hide()
    return b
end
-- Shows a button for def (nil: hidden). -> shown?
function RT.SetButton(b, def)
    if not b then return false end
    b.def = def
    if not def then b:Hide() return false end
    b.icon:SetTexture(def.icon or "Interface\\Icons\\INV_Misc_Map_01")
    b.words:SetText(def.words or "")
    local size = b:GetHeight()
    b:SetWidth(size + ((def.words and def.words ~= "") and (2 + math.ceil(b.words:GetStringWidth() or 0)) or 0))
    b:Show()
    return true
end
-- The title bar's right end, from the edge: the +/- button, the locked count, one button, and the title up to there. h: the
-- bar, with its text (the tests make their own).
function RT.TitleParts(h)
    h.pm = h:CreateTexture(nil, "ARTWORK")
    h.pm:SetSize(16, 16); h.pm:SetPoint("RIGHT", -6, 0)
    -- The locked steps: a lock and their number, beside the +/- button, in a
    -- line of their own. (As the tail of the title they were the first thing
    -- cut off: "9 blocked" showed as "9...", and a cut through the lock's
    -- picture code as "|...".)
    h.locked = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    h.locked:SetPoint("RIGHT", h.pm, "LEFT", -4, 0)
    -- (0.35.928) A group's own button, before the lock: inside a dungeon, Flow Dungeon Map (DungeonTracker.lua).
    h.groupBtn = RT.MakeButton(h, 16)
    h.groupBtn:SetPoint("RIGHT", h.locked, "LEFT", -4, 0)
    -- (26.53.304) Flow Look's Auto, on or off (LookAuto.lua). In a dungeon the group's button is there instead.
    h.eye = RT.MakeButton(h, 16)
    h.eye:SetPoint("RIGHT", h.locked, "LEFT", -4, 0)
    -- The title ("Flow Tracker  3 here, 30 steps") stops short of them (RT.LayoutTitle):
    -- it's cut off with "..." rather than drawn over them.
    h.text:SetPoint("RIGHT", h.locked, "LEFT", -4, 0)
    h.text:SetJustifyH("LEFT")
    h.text:SetWordWrap(false)
end
-- Which button stands before the lock: the group's (button: its definition), else Flow Look's eye (its Auto),
-- never both, as they have the same place; and the title stops at it, or at the lock with neither. -> what the title stops at
function RT.LayoutTitle(h, button)
    local gb = RT.SetButton(h.groupBtn, button)
    local ok, eye = pcall(function() return ns.lookEye.LayoutAll(h.eye, not gb) end)
    if not ok then RT.SetButton(h.eye, nil) end
    local at = gb and h.groupBtn or ok and eye and h.eye or h.locked
    h.text:SetPoint("RIGHT", at, "LEFT", -4, 0)
    return at
end
-- -> rows, title, the group's key, its registration; or nil
function RT.Group(max)
    for key, def in ns:Each("trackerGroup") do
        if type(def) == "table" and def.rows then
            local ok, rows, title = pcall(def.rows, max)
            if not ok and not RT.groupFailed[key] then
                RT.groupFailed[key] = true
                ns:Log("tracker", "group " .. tostring(key) .. " failed: " .. tostring(rows))
            end
            if ok and type(rows) == "table" and #rows > 0 then return rows, title, key, def end
        end
    end
    return nil
end
function RT.ClickEntry(row, button)
    local e = row.entry
    if not (e and e.click) then return false end
    local ok, err = pcall(e.click, e, button)
    if not ok then ns:Log("tracker", "a group's row: " .. tostring(err)) end
    return ok
end
-- In a fight, a tooltip of something with a right-click menu says whether the menu waits (Menu.lua).
-- extra: more words for a fight (what else waits).
function RT.AddFightNote(tip, extra)
    local M = ns.menu
    if not (M and M.FightNote and M.InFight and M.InFight()) then return false end
    local note = M.FightNote(true, M.InFightOn and M.InFightOn())
    if note then tip:AddLine(note, 1, 0.6, 0.3, true) end
    if extra then tip:AddLine(extra, 1, 0.6, 0.3, true) end
    return true
end

RT.LOCK = "Interface\\Buttons\\LockButton-Locked-Up"
-- leading (26.53.204): what leads the route, in words (RT.Leading), nil for none of them. Its name stands where "Flow Tracker" does, in its
-- own colour: the bar that says it hangs under the last row, easily missed, and goes unseen when the tracker is folded.
-- (26.53.214) A custom route of what you picked has its name there too, in its orange: RT.Leading.
function RT.Leading()
    if ns.focus.State() == "lines" and not ns.focus.idle then return ns.theme:ModeText("custom", ns.focus.StateText()) end
    local lead = ns.routeMode.Lead()
    return lead and ns.routeMode.LeadText(lead) or nil
end
function RT.Title(count, busy, nBlocked, leading)
    return string.format("%s  |cff888888%s|r", leading or "Flow Tracker", busy and "updating route..." or tostring(count or "")),
        (nBlocked or 0) > 0 and string.format("|T%s:12:12|t|cffff7070%d|r", RT.LOCK, nBlocked) or ""
end
-- Back to where it was at first: under Questie's tracker, or at the right.
function RT.Home()
    db().point, db().dock = nil, nil
    if frame then frame.docked = nil; RT:Refresh() end
end
function RT:Refresh()
    if not frame then return end
    -- (New to Flow: it comes in a little after the arrow, Reveal.lua.)
    local enabled = ns.db.tracker.enabled ~= false and not (ns.reveal and not ns.reveal:Shown("tracker"))
    frame:SetShown(enabled)
    if not enabled then
        -- (The quest items laid over its rows go with it: QuestItems.lua.)
        if ns.questItems then pcall(ns.questItems.Layout, ns.questItems, frame.rows, false) end
        return
    end
    layout(questieFrame())
    local open = db().open == "flow"
    local plan = ns.nav and ns.nav.plan or {}
    local h = frame.header
    local nBlocked = ns.nav and ns.nav.blockedGoals and #ns.nav.blockedGoals or 0
    local busy = ns.nav and ns.nav.Busy and ns.nav.Busy()
    -- (0.35.861) Counted in rows: an area's kills are one row (Areas.lua, AR.FoldOf).
    local fold = ns.areas and ns.areas.FoldOf and ns.areas.FoldOf(plan)
    -- (26.53.5: and what drops rarely from everything around is one step, not on the plan: RareDrops.lua.)
    local nSteps = (fold and #fold.rows or #plan) + #ns.rareDrops.OnWay()
    local rareHere = ns.onYourWay.Groups()
    -- (0.35.916) A group in place of the route: inside a dungeon, its quests and bosses (DungeonTracker.lua).
    local group, groupTitle, _, groupDef = RT.Group(ROWS)
    RT.groupShown, RT.groupStill = group ~= nil, group and groupDef.still or nil
    -- (0.35.928) The route being redone is nothing to a group: its title stays ("in Razorfen Kraul", not
    -- "updating route...": the click test failed on that at a reload, while the route was worked out).
    if group then busy = false end

    local count = group and (groupTitle or "")
        or (RT.Here() and #plan > 0)
        and string.format("%d here, %d steps", #RT.HereRows(plan, ns.nav.HereStops(plan, ns.nav:PlayerPos()), fold) + #rareHere, nSteps)
        or (nSteps .. " steps")
    -- (0.35.1016) On a flight the route is planned from where you land (AloftPlan.lua): said so.
    local aloftWords = not group and ns.aloftPlan and ns.aloftPlan.Heading() or nil
    if aloftWords then count = aloftWords .. ": " .. count end
    local title, lockedText = RT.Title(count, busy, nBlocked, not group and RT.Leading() or nil)
    h.text:SetText(title)
    h.locked:SetText(lockedText)
    if busy ~= h.spinning then
        h.spinning = busy
        h.icon:SetShown(not busy)
        if busy then h.spin.Show() else h.spin.Hide() end
    end
    ns.ui.FoldSign(h.pm, not open)
    frame.body:SetShown(open)
    local shown, nWays = 0, 0
    if open and group then
        for i = 1, ROWS do
            local r, e = frame.rows[i], group[i]
            if e then
                r.entry, r.key, r.goal, r.blocked, r.members = e, e.key, nil, nil, nil
                r.text:SetText(e.text or "")
                if e.button and not r.btn then r.btn = RT.MakeButton(r, 14); r.btn:SetPoint("RIGHT", 0, 0) end
                RT.SetButton(r.btn, e.button)
                r:Show()
                shown = i
            else
                r.entry = nil
                r:Hide()
            end
        end
    elseif open then
        local labels = ns.nav:PlanLabels(plan)
        local blocked = ns.nav.blockedGoals or {}
        -- Which steps: everything to do here (the next step and the steps
        -- around you or it; they drop off as you finish them), or your next
        -- N as on the map, blocked ones after the route.
        local here = RT.Here()
        local idx, nRows = RT.RowIndexes(plan, fold, here, ns.nav:StopsShown(), ns.areas and ns.areas.Lead(plan) or 1,
            here and ns.nav.HereStops(plan, ns.nav:PlayerPos()) or nil)
        local rows
        rows, nRows = RT.Rows(plan, idx, nRows, rareHere, RT.waysOpen)
        -- The locked ones stand with the steps, over what's done on the way.
        local at = #rows + 1
        for k, row in ipairs(rows) do if row.way then at = k; nWays = #rows - k + 1 break end end
        for k = 1, here and 0 or math.min(#blocked, nRows - #rows) do table.insert(rows, at + k - 1, { blocked = blocked[k] }) end
        for i = 1, ROWS do
            local r = frame.rows[i]
            local row = rows[i]
            local pi = row and row.i or nil
            local s = pi and not row.way and plan[pi] or nil
            local bl = row and row.blocked or nil
            r.entry, r.way = nil, row and row.way or nil
            ns.ui.Say(r.open, r.way and "menu" or "open")
            RT.SetButton(r.btn, nil)
            if s then
                -- (row colour comes from FormatStop)
                r.key, r.goal, r.blocked = s.goal.key, s.goal, nil
                r.members = fold and fold.members[pi] or nil   -- (0.35.861: an area's kills, one row)
                r.text:SetText(ns.nav:FormatStop(pi, s.goal, labels[pi], r.members))
                r:Show()
                shown = i
            elseif row and row.goal then
                r.key, r.goal, r.blocked, r.members = row.goal.key, row.goal, nil, nil
                r.text:SetText(ns.onYourWay.Row(row.goal))
                r:Show()
                shown = i
            elseif bl then
                r.key, r.goal, r.blocked, r.members = bl.key, bl, bl, nil
                local text, why = ns.nav:FormatBlocked(bl)
                r.text:SetText(text .. "  " .. why)
                r:Show()
                shown = i
            elseif row then
                r.entry = RT.WayEntry(row)
                r.key, r.goal, r.blocked, r.members = r.entry.key, nil, nil, nil
                r.text:SetText(r.entry.text)
                r:Show()
                shown = i
            else
                r:Hide()
            end
        end
        -- (26.53.240) One filter of yours left next to nothing: which one, in the row after the last step.
        local cut = ns.routeChoices.Row()
        if cut and shown < ROWS and not ns.routeReady.EmptyText() then
            shown = shown + 1
            local r = frame.rows[shown]
            r.entry, r.way, r.key, r.goal, r.blocked, r.members = cut, nil, cut.key, nil, nil, nil
            r.text:SetText(cut.text)
            r:Show()
        end
        if shown == 0 then
            frame.rows[1].key, frame.rows[1].goal, frame.rows[1].blocked = nil, nil, nil
            local why = ns.profFocus and ns.profFocus.EmptyText() or ns.routeMode.Ask("empty")   -- (professions mode, Flow Planner: what it can't go on with)
            frame.rows[1].text:SetText("|cff888888" .. (ns.routeReady.EmptyText() or why or "Nothing on your route right now.") .. "|r")
            frame.rows[1]:Show()
            shown = 1
        end
    end
    -- The quest's own item at the right end of its row, clickable
    -- (QuestItems.lua): the row's text makes room for it.
    local items = {}
    if ns.questItems then
        local okI, res = pcall(ns.questItems.Layout, ns.questItems, frame.rows, open)
        if okI and type(res) == "table" then items = res end
    end
    -- (26.52.93) The eye that sets Flow Look to a named mob, left of the item's icon (LookEye.lua).
    local eyes = {}
    if ns.lookEye then
        local okE, res = pcall(ns.lookEye.Layout, frame.rows, open and not group, items)
        if okE and type(res) == "table" then eyes = res end
    end
    RT.LayoutTitle(h, groupDef and groupDef.button or nil)
    for i = 1, ROWS do
        local r = frame.rows[i]
        -- (A group row's button, 0.35.928: the text stops short of it, as of a quest's item.)
        local btn = r.btn and r.btn:IsShown() and (r.btn:GetWidth() + 4) or 0
        r.open:SetPoint("RIGHT", (items[i] and -(RT.ITEM_ROOM) or -btn) - (eyes[i] or 0), 0)
    end
    -- "Iron Deposit x3 +skill, Goldthorn": what to look for here for your professions (not part of the rail).
    local line, kinds, counts, drop
    if open and ns.nearby and not group then line, kinds, counts, drop = ns.onYourWay.Prof() end
    -- (0.35.632) On the minimap only, the next profession step leads the line: "It should still be at
    -- the top, just above my next step."
    local NV = ns.nav
    local profChoice = open and not group and NV and NV.ProfMode and NV.ProfMode() == "minimap" and NV.profChoice or nil
    local profText = RT.ProfLine(profChoice)
    if profText then line = line and (profText .. "  |cff888888-|r  " .. line) or profText end
    local nb = frame.nearby
    -- (0.35.586) Above your top step if you ticked that: "they're kind of like secondary objectives ... maybe they
    -- show above the top focused item." The steps move down a line for it. Else under "On your way" (26.53.37).
    local top = RT.NearbyTop(line ~= nil, RT.NearbyAbove())
    local nSteps_ = shown - nWays
    local P = RT.Places(top, nSteps_, nWays, line ~= nil)
    local function place(region, y)
        if region.placedAt == y then return end
        region.placedAt = y
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", 8, -y)
        region:SetPoint("TOPRIGHT", -6, -y)
    end
    for i = 1, shown do place(frame.rows[i], i <= nSteps_ and P.steps + (i - 1) * 17 or P.ways + (i - nSteps_ - 1) * 17) end
    if frame.rowTop ~= top then
        frame.rowTop = top
        frame.body.rail:ClearAllPoints()
        frame.body.rail:SetPoint("TOPLEFT", 3, -6 - top)
    end
    frame.way:SetShown(P.head ~= nil)
    if P.head then place(frame.way, P.head) end
    RT.PaintWay(frame.body, P)
    if line then
        nb.text:SetText(top > 0 and ("|cffd0b070Nearby:|r " .. line) or line)   -- (alone over the steps it says what it is)
        nb.counts, nb.drop, nb.kinds = counts, drop, kinds
        place(nb, P.prof)
        nb:Show()
    else
        nb:Hide()
    end
    local tail = P.tail
    local note = open and not group and ns.nav and ns.nav.zoneNoteDone and ns.nav.zoneNote
    if note then
        frame.zone:SetText(note)
        place(frame.zone, tail)
        frame.zone:Show()
        tail = tail + RT.NoteRoom(frame.zone:GetStringHeight())
    else
        frame.zone:Hide()
    end
    frame.body:SetHeight(tail + 4)
    -- The order rail: as long as the steps in order, chevron at the bottom (only with 2+ steps).
    local railLen = math.max(0, nSteps_ * 17 - 6)
    local rail = frame.body.rail
    rail:SetHeight(math.max(1, railLen))
    rail:SetShown(nSteps_ > 1)
    for k, l in ipairs(frame.body.chev) do
        l:SetStartPoint("TOPLEFT", frame.body, 3 + (k == 1 and -2.5 or 2.5), -6 - top - railLen + 3)
        l:SetEndPoint("TOPLEFT", frame.body, 3.5, -6 - top - railLen)
        l:SetShown(nSteps_ > 1)
    end
    frame:SetHeight(24 + (open and tail + 4 or 0))
end

ns:OnLoad(function(saved)
    saved.tracker = saved.tracker or {}
end)

ns:On("PLAYER_ENTERING_WORLD", function()
    -- (Questie's tracker is there a few seconds after the world: whether it's new to you is asked then.)
    ns.perf.After(4, function()
        if db().init and questieTracker() and not db().questieSeen then RT:Open("flow") end
        if questieTracker() then db().questieSeen = true end
    end)
    ns.startUp.Queue("Flow Tracker", "see", function()
        frame = frame or build()
        -- First run (or Questie added later): Flow open (Questie's left as it is).
        if not db().init then
            db().init = true
            RT:Open("flow")
        end
        -- 0.35.108: the tracker became "everything here", open by default:
        -- once, open it with that on (the menu changes either back).
        if not db().hereInit then
            db().hereInit = true
            RT:Open("flow")
        end
        RT:Refresh()
        -- Follow the route as it changes.
        local acc, lastVersion = 0, -1
        ns.perf.SetOnUpdate(frame, function(_, dt)
            acc = acc + dt
            if acc < ((ns.Lite and ns.Lite()) and 2 or 0.5) then return end   -- lite: every 2 s
            acc = 0
            if RT.Still(questieFrame()) then return end
            if ns.nav and ns.nav.planVersion ~= lastVersion then lastVersion = ns.nav.planVersion end
            RT:Refresh()
        end)
    end, 1)
end)

ns.commands.tracker = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.tracker.enabled = (arg == "on")
        RT:Refresh()
        ns:Print("Flow Tracker " .. arg)
    elseif arg == "dock" or arg == "undock" then
        db().dock = (arg == "dock")
        RT:Refresh()
        ns:Print(arg == "dock" and "Flow Tracker docked under Questie's tracker." or "Flow Tracker undocked (Ctrl-drag its header to move it).")
    elseif arg == "flow" or arg == "fold" then
        RT:Open(arg == "flow" and "flow" or "none")
    elseif arg == "here" or arg == "next" then
        RT:SetHere(arg == "here")
        ns:Print("steps on the map and in the Flow Tracker: " .. ns.nav:StopsShownLabel())
    else
        ns:Print("/flow tracker on, off, flow, fold, dock, undock, here or next")
    end
end

ns:Register("help", "tracker", { order = 42, title = "Flow Tracker", lines = {
    "Everything to do around you and your waypoint (or your next steps: right-click its title), docked under Questie's tracker. Either or both can be open.",
    "Click a step to open it (quest log or map); right-click a step or the title for a menu. Change the route on the world map.",
    "Ctrl-drag its header to move it (undocks); drop it under Questie's tracker to dock again. /flow tracker on, off, flow, fold, dock, undock, here or next",
} })

-- Timed for /flow perf.
RT._draw = ns.perf.Wrap("Flow Tracker", RT.Refresh)
RT.Refresh = function(self) ns.fallBack.Run("tracker", RT._draw, self) end

-- A Flow window you can switch off (its menu, /flow tracker off): the menus offer it back (Menu.lua).
ns:Register("window", "tracker", { name = "Flow Tracker", short = "Tracker", order = 20,
    hidden = function() return ns.db.tracker.enabled == false end,
    show = function() ns.commands.tracker("on") end,
    hide = function() ns.commands.tracker("off") end })

-- Flow Settings, "On your screen": the other quest trackers, shown or not
-- (the Flow Tracker lists your quests, so both can go).
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        label = "Show Questie's tracker",
        note = "(off: the Flow Tracker lists your quests)",
        tip = "Off turns off Questie's own quest tracker, the list Flow's tracker docks under, using Questie's own "
            .. "setting: your tracked quests are kept, and Questie's options show the same. On again: it "
            .. "comes back (after a /reload if it was off when the game started). Needs Questie.",
        get = function() return RT.QuestieTrackerShown() == true end,
        set = function(on) RT.SetQuestieTracker(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows",
        label = "Show WoW's quest tracker",
        note = "(the game's own list under the minimap)",
        tip = "Off hides the game's own quest tracker, and hides it again whenever the game brings it back (in a "
            .. "fight: as soon as the fight is over). Questie hides it by itself while Questie's tracker is on; "
            .. "with Questie's off, the game's shows again after a /reload, and this is how you hide that too. "
            .. "On (default): Flow leaves it to the game.",
        get = function() return RT.GameTrackerWanted() end,
        set = function(on) RT.SetGameTracker(on) end,
    })
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({ group = "route", topic = "travel.route", window = "tracker", label = "Nearby herbs and ore above your top step",   -- (not in edit mode: off moves it, it doesn't hide it)
        note = "(in the Flow Tracker)",
        tip = "The Flow Tracker's \"Nearby\" line (herbs, ore and quest drops near you and your next step) above your top step, "
            .. "where you see it with it: things to pick up on the way, not steps. Off (as it comes): under \"On your way\", with the rest of what you do in passing.",
        get = function() return RT.NearbyAbove() end,
        set = function(on)
            ns.db.tracker = ns.db.tracker or {}
            ns.db.tracker.nearbyBelow = not on
            if RT.Refresh then pcall(RT.Refresh, RT) end
        end })
end

-------------------------------------------------------------------------------
-- Bars that hang under the Flow Tracker (0.35.901)
--
-- The custom route bar ("Custom route: ... x back", Focus.lua) and the quicker-way
-- bar (BetterRoute.lua) each anchored themselves to the tracker's bottom, so with
-- both up the second was drawn over the first. Every bar that hangs under the
-- tracker registers here with its order (lower: nearer the tracker), and they are
-- laid one under another, again whenever one shows or hides or the tracker does.
--   RT.Hang(bar, order, away)  away(bar): where the bar goes while the tracker is
--                              hidden (none: it stays where it is, or hides with it).
-------------------------------------------------------------------------------
RT.BAR_GAP = 2      -- screen units between the tracker and a bar, and between bars
RT.hung = {}        -- { bar = frame, order = n, away = fn }, sorted by order

-- Pure: the shown bars, in order. -> list of entries
function RT.HungShown(list)
    local out = {}
    for _, e in ipairs(list) do if e.bar:IsShown() then out[#out + 1] = e end end
    return out
end

local stacking = false
function RT.StackBars()
    if stacking then return end   -- (anchoring a bar may show it: no second pass from its OnShow)
    stacking = true
    local ok, err = pcall(function()
        local t = _G.FlowTracker
        local up = t and t:IsShown()
        local prev = t
        for _, e in ipairs(RT.HungShown(RT.hung)) do
            if up then
                e.bar:ClearAllPoints()
                e.bar:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -RT.BAR_GAP)
                e.bar:SetPoint("TOPRIGHT", prev, "BOTTOMRIGHT", 0, -RT.BAR_GAP)
                prev = e.bar
            elseif e.away then
                e.away(e.bar)
            end
        end
    end)
    stacking = false
    if not ok then error(err, 0) end
end

local hookedTracker
local function restack() RT.StackBars() end
function RT.Hang(bar, order, away)
    local found
    for _, e in ipairs(RT.hung) do if e.bar == bar then found = e end end
    if not found then
        found = { bar = bar }
        RT.hung[#RT.hung + 1] = found
        bar:HookScript("OnShow", restack)
        bar:HookScript("OnHide", restack)
    end
    found.order, found.away = order or 50, away
    table.sort(RT.hung, function(a, b) return a.order < b.order end)
    local t = _G.FlowTracker
    if t and hookedTracker ~= t then
        hookedTracker = t
        t:HookScript("OnShow", restack)
        t:HookScript("OnHide", restack)
    end
    RT.StackBars()
end

-- (26.53.162) A self-test starts with none of them up, and yours are as they were after it. The tests of "Only this quest" left its
-- bar there, so a later one found the quicker way a bar too low, in some orders of the run only.
ns:Register("testAside", "bars under the Flow Tracker", {
    take = function()
        local up
        for _, e in ipairs(RT.hung) do
            if e.bar:IsShown() then up = up or {}; up[e.bar] = true; e.bar:Hide() end
        end
        return up
    end,
    back = function(up)
        for _, e in ipairs(RT.hung) do
            local want = up ~= nil and up[e.bar] == true
            if (e.bar:IsShown() and true or false) ~= want then e.bar:SetShown(want) end
        end
    end,
})

-- The Flow menu, Show (0.35.987: Modules/MenuWindows.lua; 26.53.297: ShowMenu.lua). The same switch as its own menu and /flow tracker.
ns:Register("menuWindow", "tracker", { label = "Tracker", title = "Flow Tracker", kind = "bar", part = "main", order = 20, same = "Show the Flow Tracker",
    tip = "The Flow Tracker: your next steps and quests. Untick to hide it; its own menu brings it back too.",
    get = function() return ns.db.tracker.enabled ~= false end,
    set = function(on) ns.commands.tracker(on and "on" or "off") end })
