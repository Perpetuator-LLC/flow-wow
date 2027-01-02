-------------------------------------------------------------------------------
-- Flow - Nav/ArrowSample.lua
-- (26.53.294) The arrow in Flow Edit Mode when there's no step to point at: a made-up one, so that it can be moved and sized at any time.
-- docs/proposals/HUD-GAPS.md.
--
-- It's the arrow's own frame (its place, its size, its look), with other words and a fixed way to point. Nothing else hears of it: no step is
-- made, N.current stays nil, and so do the route, the Flow Tracker, the maps, the records and the saved data. frame.sample says it stands.
-- The arrow's look (update() in Nav.lua) asks at each place where it would put the arrow away; with a step to show it's over at once.
-- In a dungeon Flow's panel stands in the arrow's place, always, with its own handle (InsideView.lua): no sample there, unless you've put that away.
-------------------------------------------------------------------------------

local _, ns = ...
local AS = { TEXT = "A made-up step", SUB = "120 yd", TURN = -0.6 }   -- (TURN: to the right and up, in radians)
ns.arrowSample = AS

-- Pure: may it stand? editing: Flow Edit Mode is on; arrow: the arrow's switch; panel: Flow's panel stands in its place (in a dungeon).
function AS.Wanted(editing, arrow, panel) return (editing and arrow and not panel) and true or false end

-- In a dungeon, with its panel there? (By its own rule: the panel may come a moment after the arrow's look.)
local function panel(nav)
    return ns.insideView.Wanted(ns.dungeonTracker.Inside() ~= nil, nav.enabled, nav.insidePanel, ns.reveal:Shown("arrow"))
end

local function draw(f)
    f.text:SetText(AS.TEXT)
    f.sub:SetText(AS.SUB)
    if f.prof then f.prof:Hide() end
    ns.nav.TravelOff(f)
    local a, c = f.arrow, ns.theme.route
    if a.SetCenterIcon then a:SetCenterIcon(nil) end
    if a.SetWave then a:SetWave(false) end
    a:SetArrived(false)
    a:SetVertexColor(c[1], c[2], c[3])
    a:SetRotation(AS.TURN)
    a:Show()
end

-- The arrow's look: what it has to show. choice: a step, a waypoint, who you follow, or nil. -> true: the made-up one stands
function AS.Look(f, choice)
    local nav = ns.db.nav
    f.sample = nil
    if choice or not ns.ButtonsEditing() or not AS.Wanted(true, nav.enabled, panel(nav)) then return false end
    draw(f)
    f.sample = true
    if not f:IsShown() then
        f:Show()
        ns.RefreshMoveHandles()        -- (a handle stands only where there's something to hold)
    end
    return true
end

-- Flow Edit Mode began or ended (EditFrames.lua). At once, not at the arrow's next look: in a dungeon there is none.
function AS.Sample(f)
    f = f or ns.nav.arrowFrame
    if not f then return end
    if ns.ButtonsEditing() then
        if not f:IsShown() then AS.Look(f) end
    elseif f.sample then
        f.sample = nil
        f:Hide()
    end
    ns.nav.Poke()
end
