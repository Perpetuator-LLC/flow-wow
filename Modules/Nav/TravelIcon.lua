-- The arrow becomes the thing to press: a travel spell or your hearthstone.
--
-- "It tells me to hearth or travel via Teleport: Moonglade, and it would be
-- cool if we could show the Teleport: Moonglade icon in place of the arrow,
-- or a hearthstone, making it clear that is the action and the destination
-- is next; maybe keep the arrow, minimized and offset, if they really want
-- to walk. The user could skip them and go on to the next waypoint."
-- (0.35.223)
--
-- When your next step is a cast away (TravelSpells.lua: N.port) or clearly
-- quicker by hearthstone (Hearth.lua H:Saves), the spell's or the stone's
-- icon stands where the arrow was, and the arrow, half its size, moves to
-- its right and still points the way on foot. The words under it are the
-- arrow's own ("... cast Teleport: Moonglade", "Hearthstone (the Crossroads)
-- is about 4 min quicker").
--
-- Walking instead: Flow menu, Arrow, "Walk to this step" (a tick) drops the icon for
-- that step (the arrow is the arrow again); the same entry brings it back.
-- Since 0.35.224 your Flow key and a button on the Flow Tracker cast it too
-- (the end of this file).

local _, ns = ...
local N = ns.nav
if not N then return end

N.TRAVEL_ICON = 38 * N.ARROW_K   -- (the arrow's size: Nav.lua)
-- "Make the icon for the arrow not look like it is clickable: it looks like a
-- button (to cast) and it opens the arrow dialog" (0.35.302). A square icon
-- in a bright frame is what every action button looks like. So it's round
-- now, like a mark on a map, a little see-through, with a thin ring.
N.TRAVEL_ALPHA = 0.85
local DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
N.TRAVEL_ARROW_SCALE = 0.5
N.travelSkip = {}   -- [stop key] = true: you chose to walk to it (this session)

-- (0.35.726) "I think the arrow should change to a flight icon and not show the hearth during
-- that time." On a flight path you can't steer, cast or use your hearthstone, yet the arrow kept
-- offering the stone for the step after landing. On a flight the arrow's place is a flight icon
-- (a wind rider or a gryphon), the arrow beside it goes, and nothing is offered (not on the
-- arrow, the Flow key, the Flow Tracker or the Flow menu) until you land.
N.FLIGHT_ICONS = { Horde = "Interface\\Icons\\Ability_Mount_Wyvern_01", Alliance = "Interface\\Icons\\Ability_Mount_Gryphon_01" }
function N.FlightIcon(faction) return N.FLIGHT_ICONS[faction] or N.FLIGHT_ICONS.Horde end
function N.OnFlight()
    return ns.going.Flight() or false
end

-- Pure: what to show in the arrow's place. port: the travel spell that
-- reaches the step (nil: none); saving: seconds the hearthstone saves (nil:
-- not clearly quicker); bind: where it's set; skipped: you chose to walk;
-- flying: on a flight path (that comes before everything).
--   -> { kind = "spell" | "hearth" | "flight", spell, text } or nil
function N.TravelAction(port, saving, bind, skipped, flying)
    if flying then return { kind = "flight", text = "On a flight" } end
    if skipped then return nil end
    if port then return { kind = "spell", spell = port, text = "Cast " .. port } end
    if saving then
        return { kind = "hearth", saving = saving, text = "Use your hearthstone" .. (bind and (" (" .. bind .. ")") or "") }
    end
    return nil
end

local HEARTH_ICON = "Interface\\Icons\\INV_Misc_Rune_01"
local function iconOf(act)
    if act.kind == "spell" then
        local _, tex = ns.api.SpellInfo(act.spell)
        return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    if act.kind == "flight" then return N.FlightIcon(UnitFactionGroup and UnitFactionGroup("player")) end
    return (ns.api.ItemIcon and ns.api.ItemIcon(6948)) or HEARTH_ICON
end

-- (26.53.291) The walk it's weighed against is a search along your trails, and a far step's looks at thousands of points: 64 ms in
-- the arrow's own turn, right after a hearthstone landed with the next step 10,857 yards away (1 Jan). So it's looked for as the
-- arrow's own way is (N.LookForTrail): it begins at once, a short one is done as before, a longer one goes on in the next frames.
-- Until it's known, the step keeps the answer it had and a new one offers nothing. A walk found stands until you're
-- N.HEARTH_MOVED yards on, your trails change or N.HEARTH_OLD seconds are gone.
N.HEARTH_ROW = "arrow: the walk your hearthstone is weighed against"
N.HEARTH_MOVED, N.HEARTH_OLD = 40, 30
N.HEARTH_FAR = 500   -- yards from where it was answered: that answer says nothing here (you were carried)
local saves = { key = nil, at = 0 }
local function dropLook()
    if saves.job then saves.job.Stop() end
    saves.job = nil
end
-- What it saves, the walk known.
local function weigh(map, x, y)
    local ok, saving, bind = pcall(ns.hearth.Saves, ns.hearth, map, x, y, saves.walk)
    saves.saving, saves.bind = ok and saving or nil, ok and bind or nil
end
local clock = GetTime
function N._HearthClock(fn) dropLook(); saves = { at = 0 }; clock = fn or GetTime end   -- (tests: a clock of their own, and nothing of yours left)
local function hearthSaving(key, pt, yards)
    local now = clock()
    if saves.key == key and now - saves.at < 3 then return saves.saving, saves.bind end
    if saves.key ~= key then
        dropLook()
        saves = { key = key }
    end
    saves.at = now
    local H = ns.hearth
    local here = N:PlayerPos()
    -- (26.51.25) A step Flow has only world yards for (a cooking fire found before fires kept their map)
    -- is placed on its zone's map, so the hearthstone is weighed for it too.
    local map, x, y = pt and pt.map, pt and pt.x, pt and pt.y
    if pt and not map and pt.wx and N.SpotMap and here then map, x, y = N.SpotMap(pt.cont, pt.wx, pt.wy, here.map) end
    if not (H and H.Saves and map and x) then
        dropLook()
        saves.saving, saves.bind = nil, nil
        return nil
    end
    local function trails() return here and N.graphVersion[here.cont] or 0 end
    local gen, from = trails(), saves.from
    local moved = from and here and here.wx and from.cont == here.cont and ns.api.Dist(from.wx, from.wy, here.wx, here.wy) or math.huge
    if from and moved > N.HEARTH_FAR then saves.saving, saves.bind = nil, nil end
    if moved <= N.HEARTH_MOVED and from.gen == gen and from.map == map and from.x == x and from.y == y and now - from.at < N.HEARTH_OLD then
        dropLook()
        weigh(map, x, y)
        return saves.saving, saves.bind
    end
    if saves.job then return saves.saving, saves.bind end   -- (still being looked for)
    local mine = saves
    local function found(ok, walk)
        if saves ~= mine then return end
        mine.job = nil
        if trails() ~= gen then mine.at = 0 return end   -- (your trails changed under it: asked again at the arrow's next turn)
        mine.walk = ok and walk or yards
        mine.from = here and here.wx and { cont = here.cont, wx = here.wx, wy = here.wy, gen = gen, map = map, x = x, y = y, at = now } or nil
        weigh(map, x, y)
    end
    if not ns.planJob.On() then
        found(pcall(N.WalkYards, pt, yards))
    else
        local first = true
        local job = ns.perf.Spread(N.HEARTH_ROW, function(rest) return N.WalkYards(pt, yards, rest) end, found, function(_, go, h)
            if first then first = false; go() else ns.turns.Next(go, h) end
        end)
        if not job.over then mine.job = job end
    end
    return saves.saving, saves.bind
end
N._HearthSaving = hearthSaving   -- (tests)
-- (0.35.738) How far the walk really is: along the paths you've walked when they join you to the step,
-- never less than the straight line. "I'm being told to head back to Freewind Post ... I can just
-- hearth there, and I'm wondering why Flow's not telling me." The straight line to Freewind (562 yd)
-- made the hearthstone only 1 min 18 s quicker, under the 2 minutes it must save; the way up to the
-- Post winds round the mesa.
-- (26.51.25) And by the ways between maps (Gates.lua G.Walk), as the arrow and the walk-or-fly choice
-- count it: from Desolace to Thunder Bluff that's by Stonetalon and the Barrens, not over the mountains.
-- rest: called between the points looked at, for a search spread over frames (never inside a pcall)
function N.WalkYards(pt, yards, rest)
    local here = N.PlayerPos and N:PlayerPos()
    local spot
    if pt.wx and pt.cont then spot = { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map }
    elseif N.ToWorld then
        local cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y)
        if wx then spot = { cont = cont, wx = wx, wy = wy, map = pt.map } end
    end
    if not (here and spot) then return yards end
    return N.WalkBetween(here, spot, yards, rest)
end
-- The same between any two spots ({ cont, wx, wy, map }); yards: the straight line. (26.53.15, RoundTrip.lua)
function N.WalkBetween(a, b, yards, rest)
    local path = N.PathYards and N.PathYards(a, b, rest) or nil
    local G = ns.gates
    local gate = G and G.Walk and G.Walk(a, b) or nil
    return N.LongerWalk(N.LongerWalk(yards, path), gate)
end
-- Pure: the walk to use: the path's length when it's known and longer than the straight line.
function N.LongerWalk(straight, path)
    if type(path) == "number" and (type(straight) ~= "number" or path > straight) then return path end
    return straight
end
function N.HearthWalk() return saves.walk end   -- (the diagnostics)

local function build(frame)
    local t = CreateFrame("Frame", nil, frame)
    t:SetSize(N.TRAVEL_ICON, N.TRAVEL_ICON)
    t:SetPoint("CENTER")
    t:SetAlpha(N.TRAVEL_ALPHA)
    t.edge = t:CreateTexture(nil, "BACKGROUND")
    t.edge:SetTexture(DISC)
    t.edge:SetPoint("TOPLEFT", -1.5, 1.5); t.edge:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
    t.tex = t:CreateTexture(nil, "ARTWORK")
    t.tex:SetAllPoints()
    t.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- Cut round. (A client without masks keeps the square picture and drops
    -- the ring, which would stick out at its sides.)
    if t.CreateMaskTexture and t.tex.AddMaskTexture then
        local mask = t:CreateMaskTexture()
        mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(t.tex)
        t.tex:AddMaskTexture(mask)
        t.mask, t.round = mask, true
    else
        t.edge:Hide()
    end
    -- (No mouse of its own: a click goes to the arrow under it, as always.)
    t:EnableMouse(false)
    t:Hide()
    return t
end

-- The icon away, and the arrow in its own place and size again.
function N.TravelOff(frame)
    local arrow = frame.arrow
    if not (frame.travel and frame.travel:IsShown()) then return end
    frame.travel:Hide()
    N.ScaleArrow(arrow)
    arrow:SetAlpha(1)
    arrow:ClearAllPoints()
    arrow:SetPoint("CENTER")
end

-- Called at each arrow update with the step it leads to. frame: the arrow's.
function N.ShowTravel(frame, key, pt, yards)
    if not (frame and frame.arrow) then return nil end
    local flying = N.OnFlight()
    local saving, bind
    -- (26.53.291: nothing to weigh when its answer wouldn't be shown: in the air, walking by your own choice, a spell that gets you there.)
    if flying or N.port or N.travelSkip[key] then dropLook() else saving, bind = hearthSaving(key, pt, yards) end
    local act = N.TravelAction(N.port, saving, bind, N.travelSkip[key], flying)
    -- A crossing done by a cast (0.35.379, Crossings.lua): the step is the cast.
    local cast = not flying and ns.crossings and ns.crossings.CastOf and ns.crossings.CastOf(key)
    if cast and not N.travelSkip[key] then act = cast end
    N.travelAct, N.travelKey = act, key
    local arrow = frame.arrow
    if not act then
        N.TravelOff(frame)
        return nil
    end
    frame.travel = frame.travel or build(frame)
    local t = frame.travel
    t.tex:SetTexture(iconOf(act))
    local c = ns.theme.route or { 1, 0.82, 0.1 }
    t.edge:SetVertexColor(c[1], c[2], c[3], 0.9)
    -- (Also when the arrow itself was made anew: another arrow style.)
    if not t:IsShown() or t.arrow ~= arrow then
        t:Show()
        t.arrow = arrow
        -- The arrow steps aside, small: the way on foot, if you'd rather.
        N.ScaleArrow(arrow, N.TRAVEL_ARROW_SCALE)
        arrow:ClearAllPoints()
        arrow:SetPoint("LEFT", t, "RIGHT", 6, 0)
    end
    -- On a flight there's no way on foot to show: the arrow goes, back when you land.
    arrow:SetAlpha(act.kind == "flight" and 0 or 1)
    return act
end

-- You'd rather walk to this step (or want the icon back).
function N.SetTravelSkip(key, skip)
    if not key then return end
    N.travelSkip[key] = skip and true or nil
    saves.at = 0
end

-- The Flow menu's entry (under Arrow), only while there's something to skip
-- or to bring back.
-- (0.35.683) A tick with the same short words either way. "There's a button to disable the
-- Hearthstone, but it doesn't flip to enable, and the text runs off of the button": Flow Settings
-- shows this entry too, as a button it finds again by its words, and the words changed after a click
-- ("Walk there instead (hide "Use your hearthstone (Sun Rock Retreat)" for this step)" became "Show
-- ... again"), so the second click found nothing; and they were too long for the button.
N.WALK_LABEL = "Walk to this step (no teleport or hearthstone)"
N.travelText = {}   -- [stop key] = what the arrow offered ("Use your hearthstone (Sun Rock Retreat)")
function N.TravelMenuItems()
    local key = N.travelKey
    if not key then return {} end
    local skipped = N.travelSkip[key] == true
    local act = N.travelAct
    if act and act.kind == "flight" then return {} end   -- (nothing to walk instead of, on a flight)
    if not (skipped or act) then return {} end
    if act and act.text then N.travelText[key] = act.text end
    local what = N.travelText[key] or "the teleport or hearthstone"
    return { { text = N.WALK_LABEL, checked = skipped, stay = true,
        refresh = function(it) it.checked = N.travelSkip[key] == true end,
        tip = "Ticked: the arrow points the way on foot for this step instead of \"" .. what .. "\". Untick to bring it back. "
            .. "Flow still plans the route as if you'd travel that way.",
        func = function() N.SetTravelSkip(key, not N.travelSkip[key]) end } }
end

-------------------------------------------------------------------------------
-- On your Flow key and on the Flow Tracker (0.35.224)
-------------------------------------------------------------------------------
-- "Can we make the Flow target button become the spell in those cases of
-- hearth or teleport; could we even show it on the Flow Tracker, just like
-- quest item casting?" Out of a fight, with no enemy targeted and nothing
-- else for the key to do, the key casts the travel spell (or uses the
-- hearthstone) that the arrow shows. Both are ten-second casts: moving
-- stops them, so a slip of the finger costs nothing. The same press is a
-- button on that step's row of the Flow Tracker (QuestItems.lua).
-- "Walk to this step" (Flow menu, Arrow) takes it off both for that step.
-- "The Flow key casts your teleport or hearthstone" in Flow Settings
-- (Finding your way) turns both off.

function N.TravelKeyOn() return not (ns.db.actions and ns.db.actions.travel == false) end
function N.TravelOnTracker() return N.TravelKeyOn() and N.travelAct ~= nil and N.travelAct.kind ~= "flight" end

-- Pure: does the key take it now? act: N.travelAct; goalKey: the step the
-- key's context is about; travelKey: the step the travel step is for.
function N.TravelOnKey(act, goalKey, travelKey, enemy, inCombat, on, stones)
    if on == false or not act or inCombat or enemy or act.kind == "flight" then return false end
    if not goalKey or goalKey ~= travelKey then return false end
    if act.kind == "hearth" and (stones or 0) <= 0 then return false end
    return true
end

ns:Register("action", "travel:go", { order = 80, get = function(ctx)
    local act = N.travelAct
    local g = ctx and ctx.goal
    -- (Each answer unwrapped on its own: the game may hide either.)
    local Yes = ns.rotation.Yes
    local enemy = Yes(UnitExists("target"), false) and Yes(UnitCanAttack("player", "target"), false)
    local stones = ns.api.Count and ns.api.Count(6948) or 0
    if not N.TravelOnKey(act, g and g.key, N.travelKey, enemy, InCombatLockdown() and true or false, N.TravelKeyOn(), stones) then return nil end
    if act.kind == "spell" then
        local _, tex = ns.api.SpellInfo(act.spell)
        return { type = "spell", spell = act.spell, unit = "player", icon = tex, label = act.text,
                 reason = "Your next step is a cast away: " .. act.spell .. " takes you there. (Flow menu, Arrow: tick Walk to this step.)" }
    end
    return { type = "item", item = "item:6948", icon = ns.api.ItemIcon and ns.api.ItemIcon(6948) or nil, label = act.text,
             reason = "Your hearthstone is clearly the quicker way to your next step. (Flow menu, Arrow: tick Walk to this step.)" }
end })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "travel.flights", window = "buttons", part = "keys", label = "The Flow key casts your teleport or hearthstone",
        note = "(when it's the way to your next step)",
        tip = "When your next step is a cast away (Teleport: Moonglade) or clearly quicker by hearthstone, your Flow key casts it, out of a fight "
            .. "and with no enemy targeted, and the Flow Tracker shows a button for it on that step. Off: only the icon by the arrow.",
        get = function() return N.TravelKeyOn() end,
        set = function(on)
            ns.db.actions = ns.db.actions or {}
            ns.db.actions.travel = on and true or false
        end }
end
