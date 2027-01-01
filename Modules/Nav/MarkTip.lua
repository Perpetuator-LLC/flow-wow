-------------------------------------------------------------------------------
-- Flow - Nav/MarkTip.lua (0.35.856)
-- What every mark Flow draws says when you point at it, on the minimap and on
-- the world map: the step's own words, its number on the route and how far,
-- why it's there, and every other step at the same spot.
--
-- "I like the little waypoint mark on the minimap. Hovering over it only shows
-- 'Map pin', which tells me nothing." That mark is the game's own: Flow hands
-- the game your next step as its map pin (GamePin.lua) so it draws its marker,
-- with the up and down arrows, and the game's tooltip for it is only its name.
-- Now, whenever the game shows its "Map Pin" tooltip for the pin Flow put on
-- your step, Flow's lines follow under it; for a pin you set yourself, it says
-- it's yours. Flow's own marks (its minimap ring and arrow, the profession
-- pins and herb rings, the world map's step points, areas and waypoint) go
-- through the same builder.
--
-- One builder, not one per mark: MK.Fill is the Flow Tracker's and Flow
-- Router's step tooltip (N:FillTooltip) with a line above it ("Step 3, 240 yd
-- (held: you got here)") and "Also here:" under it. Ctrl shows the details as
-- it does on any step, and lifts the cap on "Also here". Without Ctrl it's the
-- step's overview (StepTip.lua), the other steps at the spot in it.
-------------------------------------------------------------------------------

local _, ns = ...
local MK = {}
ns.markTip = MK

MK.CAP = 4            -- other steps at one spot listed before "and N more" (Ctrl: all of them)
MK.SAME_YARDS = 30    -- steps this close to the mark are at the same spot
MK.PIN_WORDS = MAP_PIN or "Map Pin"   -- (the game's own name for its map pin, as its tooltip shows it)

-- Why the route put a step first (N:Options, RouteWatch's RW.forced.by), in words.
MK.BY_WORDS = {
    ["you picked it"] = "you picked it",
    urgent = "urgent",
    started = "first: it has started",
    frozen = "held: you're at it",
    arrived = "held: you got here",
    hearthstone = "held: you used your hearthstone for it",
    flight = "held: you flew for it",
    trip = "held: you travelled for it",
    settling = "held while the route settles",
}

-- Pure: why a step is where it is, as short words. ctx: { forcedBy, optional, profession ("minimap" or
-- another mode), hidden, blocked } -> { words }
function MK.Why(ctx)
    local out = {}
    ctx = ctx or {}
    if ctx.forcedBy then out[#out + 1] = MK.BY_WORDS[ctx.forcedBy] or ("held: " .. tostring(ctx.forcedBy)) end
    if ctx.optional then out[#out + 1] = "optional" end
    if ctx.profession == "minimap" then out[#out + 1] = "profession step, on the minimap only"
    elseif ctx.profession then out[#out + 1] = "profession step, beside the route" end
    if ctx.hidden then out[#out + 1] = ctx.hiddenUntil and ("you skipped it for a while: " .. ctx.hiddenUntil) or "you skipped it" end
    return out
end

-- Pure: the line above a mark's tooltip: "Step 3, 240 yd  (held: you got here; optional)", or nil.
function MK.Head(n, yards, why)
    local parts = {}
    if n then parts[#parts + 1] = "Step " .. tostring(n) end
    if yards then parts[#parts + 1] = string.format("%d yd", math.floor(yards + 0.5)) end
    local s = table.concat(parts, ", ")
    if why and #why > 0 then s = (s ~= "" and (s .. "  ") or "") .. "(" .. table.concat(why, "; ") .. ")" end
    return s ~= "" and s or nil
end

-- A step's number on the route and how far, "Step 1, 515 yd" (nil: neither known), and what it's made from.
-- opts: { spot, yards }. -> text, its place in the plan, its row's number, yards, spot
function MK.Place(goal, opts)
    local N = ns.nav
    local n, s = MK.OnRoute(goal, N.plan)
    local spot = opts and opts.spot or (s and s.point) or (N.Spot and N:Spot(goal)) or nil
    local yards = opts and opts.yards or MK.Yards(spot)
    -- (0.35.861: "Step n" by rows, the number the Flow Tracker and the map show: Areas.lua, AR.FoldOf.)
    local fold = n and ns.areas and ns.areas.FoldOf and ns.areas.FoldOf(N.plan)
    local row = fold and fold.rowOf[n] or n
    return MK.Head(row, yards), n, row, yards, spot
end

-- Pure: where a step stands on the route. -> its number and its plan entry, or nil.
function MK.OnRoute(goal, plan)
    if not goal then return nil end
    for i, s in ipairs(plan or {}) do
        if s.goal == goal or (s.goal and goal.key and s.goal.key == goal.key) then return i, s end
    end
    return nil
end

-- Pure: the route's steps at (about) a spot. spot: { cont, wx, wy }; except: a step key to leave out.
-- -> { { goal, n } } in route order
function MK.StepsAt(plan, spot, yards, except)
    local out = {}
    if not (spot and spot.wx and spot.wy) then return out end
    local r2 = (yards or MK.SAME_YARDS) ^ 2
    for i, s in ipairs(plan or {}) do
        local pt, g = s.point, s.goal
        if g and g.key ~= except and pt and pt.wx and pt.wy and pt.cont == spot.cont
            and (pt.wx - spot.wx) ^ 2 + (pt.wy - spot.wy) ^ 2 <= r2 then
            out[#out + 1] = { goal = g, n = i }
        end
    end
    return out
end

-- Pure: one of the other steps at the spot. words(text): how its counts are written (nil: as they are).
function MK.AlsoText(e, words)
    local text = tostring(e.goal.text or e.goal.title or "?")
    return string.format("Step %d: %s", e.n, words and words(text) or text)
end
-- Pure: the lines for the other steps at the spot. all: Ctrl held (as many as a tooltip has room for, TipRows.lua).
-- -> { lines } (empty with none), and true when some were left out
function MK.AlsoLines(list, cap, all)
    if not list or #list == 0 then return {}, false end
    local out = { "Also here:" }
    local shown = math.min(#list, all and ns.tipRows.LONG - 2 or cap or MK.CAP)
    for i = 1, shown do
        local e = list[i]
        out[#out + 1] = "  " .. MK.AlsoText(e)
    end
    if #list > shown then out[#out + 1] = string.format("  and %d more", #list - shown) end
    return out, not all and #list > shown
end

local dist = ns.api.Dist
-- Yards from you to a spot, or nil (not known, or another continent).
function MK.Yards(spot)
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    if not (p and p.wx and spot and spot.wx and spot.cont == p.cont) then return nil end
    return dist(p.wx, p.wy, spot.wx, spot.wy)
end

-- What Flow knows about why this step is there now (for MK.Why).
function MK.Context(goal, n)
    local N, RW = ns.nav, ns.routeWatch
    local ctx = { optional = goal.optional and true or nil }
    local forced = RW and RW.forced
    if n == 1 and forced and forced.key == goal.key then ctx.forcedBy = forced.by end
    local pc = N and N.profChoice
    if pc and pc.goal and (pc.goal == goal or pc.goal.key == goal.key) and n == nil then
        ctx.profession = (N.ProfShow and N.ProfShow()) or "route"
    end
    local hidden = ns.db and ns.db.nav and ns.db.nav.hidden
    if hidden and goal.key and hidden[goal.key] then
        ctx.hidden = true
        ctx.hiddenUntil = N and N.HiddenUntilText and N.HiddenUntilText(hidden[goal.key]) or nil   -- (0.35.871)
    end
    return ctx
end

local function headText(...)
    local parts = {}
    for i = 1, select("#", ...) do
        local s = select(i, ...)
        if s and s ~= "" then parts[#parts + 1] = s end
    end
    return #parts > 0 and table.concat(parts, "  ") or nil
end

-- A step's mark: the step tooltip (N:FillTooltip) with its number, distance and why above it and the
-- other steps at the same spot under it. opts: { spot, yards, footer, head (a label of the mark's own,
-- first on the top line) }. tt: GameTooltip, or a stand-in with AddLine (tests).
function MK.Fill(tt, goal, opts)
    opts = opts or {}
    local N = ns.nav
    if not (goal and N and N.FillTooltip) then return false end
    if goal.key == "user:wp" then return MK.Own(tt, nil, opts) end
    if goal.fill then goal.fill(tt) return true end   -- (26.52.108: a place of a profession's, ProfDrawer.lua: not a step)
    if goal.nearby then return MK.Node(tt, goal.nearby, opts) end
    local _, n, at1, yards, spot = MK.Place(goal, opts)
    local head = MK.Head(at1, yards, MK.Why(MK.Context(goal, n)))
    local muted = ns.theme and ns.theme.muted and ns.theme.muted.hex or "BBBBBB"
    head = headText(opts.head, head and ("|cff" .. muted .. head .. "|r"))
    local at = MK.StepsAt(N.plan, spot, MK.SAME_YARDS, goal.key)
    -- (0.35.861) Not the other steps of its own row (an area's kills, Areas.lua): its tooltip lists them.
    local row = ns.areas and ns.areas.MembersOf and ns.areas.MembersOf(N.plan, goal)
    if row then
        local mine, kept = {}, {}
        for _, g in ipairs(row) do mine[g] = true end
        for _, e in ipairs(at) do if not mine[e.goal] then kept[#kept + 1] = e end end
        at = kept
    end
    -- (By rows, as its own number above.)
    local rowOf = ns.areas.FoldOf(N.plan).rowOf
    for _, e in ipairs(at) do e.n = rowOf[e.n] or e.n end
    if not N.MoreHeld() then
        local lines = {}
        for i, e in ipairs(at) do lines[i] = MK.AlsoText(e, ns.stepTip.Count) end
        ns.stepTip.Overview(tt, goal, { label = opts.head, spot = spot, yards = yards, also = lines, footer = opts.footer })
        return true
    end
    local also = MK.AlsoLines(at, MK.CAP, true)
    N:FillTooltip(tt, goal, #also == 0 and opts.footer or nil, head)
    if #also > 0 then
        tt:AddLine(" ")
        for i, l in ipairs(also) do
            if i == 1 then tt:AddLine(l, 1, 0.82, 0.25) else tt:AddLine(l, 0.85, 0.85, 0.85, true) end
        end
        if opts.footer then
            tt:AddLine(" ")
            for _, hint in ipairs(N.FooterLines(opts.footer)) do tt:AddLine(hint, 0.55, 0.55, 0.55, true) end
        end
    end
    return true
end

-- Your own waypoint: says it's yours. wp: { note } (nil: read it); opts: { yards, footer }.
function MK.OwnLines(note, yards)
    local c = ns.theme and ns.theme.waypoint or { 0.4, 1, 0.4 }
    local out = { { "Your waypoint" .. (note and note ~= "" and (": " .. note) or ""), c[1], c[2], c[3] } }
    out[#out + 1] = { "You set it yourself: not a step on the route. The arrow points here in green until you get there; then it's back to the route.", 1, 1, 1, true }
    if yards then out[#out + 1] = { string.format("%d yd", math.floor(yards + 0.5)), 0.8, 0.8, 0.8 } end
    return out
end
function MK.Own(tt, wp, opts)
    opts = opts or {}
    wp = wp or (ns.waypoint and ns.waypoint:Get())
    local yards = opts.yards
    if not yards and wp and wp.map and ns.nav and ns.nav.ToWorld then
        local cont, wx, wy = ns.nav:ToWorld(wp.map, wp.x, wp.y)
        if cont then yards = MK.Yards({ cont = cont, wx = wx, wy = wy }) end
    end
    for _, l in ipairs(MK.OwnLines(wp and wp.note, yards)) do tt:AddLine(l[1], l[2], l[3], l[4], l[5]) end
    if opts.footer then tt:AddLine(opts.footer, 0.8, 0.8, 0.8, true) end
    return true
end

-------------------------------------------------------------------------------
-- Herbs and ore (Crafting/Nearby.lua): the minimap's rings, and its profession pin on "On the minimap only".
-------------------------------------------------------------------------------
MK.VERBS = { Herbalism = "Pick", Mining = "Mine", Skinning = "Skin" }
-- Pure: what you do there: "Pick Liferoot".
function MK.GatherWords(spot)
    if not spot then return "?" end
    return (MK.VERBS[spot.prof] or "Gather") .. " " .. tostring(spot.name or "?")
end
-- A goal for a herb or vein the minimap points at (no step of its own): MK.Fill reads it as a node.
function MK.NodeGoal(spot)
    return { key = "nearby:" .. tostring(spot.name), text = MK.GatherWords(spot), nearby = spot }
end

-- Pure: a herb or vein's lines. o: { rank (your skill, nil: not known), d (yards), look ("ring"|"far"),
-- seen (yards the game shows one that's up), merged, mode (N.ProfShow), step (the profession step's
-- text, when this is what it's for), learned } -> { { text, r, g, b, wrap } }
function MK.NodeLines(spot, o)
    o = o or {}
    local out = {}
    local function add(text, r, g, b, wrap) out[#out + 1] = { text, r, g, b, wrap } end
    local c = ns.nearby and ns.nearby.COLOR and ns.nearby.COLOR[spot.prof] or { 1, 0.82, 0.25 }
    add(MK.GatherWords(spot), c[1], c[2], c[3])
    local skill, rank = tonumber(spot.skill) or 1, tonumber(o.rank)
    local up = rank and rank < skill + 100
    local words = string.format("%s %s%s", tostring(spot.prof or "?"), rank and tostring(rank) or "", rank and (" (needs " .. skill .. ")") or (" " .. skill))
    if rank then words = words .. (up and string.format(": still raises your skill, until about %d", skill + 100) or ": no longer raises your skill") end
    add(words, 1, 1, 1, true)
    if o.step then add("For your profession step: " .. tostring(o.step), 1, 0.82, 0.25, true) end
    add(o.mode == "minimap" and "Not a step on the route: on the minimap only, while you pass."
        or "Not a step on the route: near you, while you pass.", 0.6, 0.8, 1, true)
    if o.d then
        if o.look == "far" then
            add(string.format("About %d yd: too far for the minimap to show whether one is up. Nearer than %d yd the ring opens: the game's yellow dot inside it means it's there.", o.d, o.seen or 100), 0.7, 0.7, 0.7, true)
        else
            add(string.format("About %d yd. A yellow dot inside the ring: it's there. None: someone took it, or it hasn't come back yet.", o.d), 0.7, 0.7, 0.7, true)
        end
    end
    if o.learned or spot.learned then add("You've gathered one here before.", 0.6, 0.8, 1) end
    if (o.merged or 0) > 0 then add(string.format("And %d more spot(s) right by it.", o.merged), 0.7, 0.7, 0.7) end
    return out
end
-- opts: { d, look, seen, merged, yards }
function MK.Node(tt, spot, opts)
    opts = opts or {}
    local N = ns.nav
    local rank = ns.api and ns.api.Skill and ns.api.Skill(spot.prof) or nil
    local pc = N and N.profChoice
    local step = pc and pc.goal and not pc.goal.nearby and ns.craftFirst.Text(pc.goal) or nil
    local d = opts.d or (opts.yards and math.floor(opts.yards)) or (spot.wx and MK.Yards(spot)) or nil
    for _, l in ipairs(MK.NodeLines(spot, { rank = rank, d = d and math.floor(d) or nil, look = opts.look, seen = opts.seen,
        merged = opts.merged, mode = N and N.ProfShow and N.ProfShow() or nil, step = step })) do
        tt:AddLine(l[1], l[2], l[3], l[4], l[5])
    end
    return true
end

-------------------------------------------------------------------------------
-- The game's own tooltips for marks Flow put there: its map pin (on your step, or yours), and the flight
-- master Flow rings on the flight map (TaxiMark.lua). Flow only adds lines after the game's.
-------------------------------------------------------------------------------

-- Pure: does a tooltip line (several names can share one, a line each) say the game's pin words?
function MK.HasPinWords(text, words)
    -- (A line the game hides from add-ons is a secret: unwrapped first, never indexed;
    -- it was, from the GameTooltip hook, and the taint log blamed Flow, 0.35.859.)
    text = ns.api.Safe(text)
    if type(text) ~= "string" then return false end
    local want = tostring(words or MK.PIN_WORDS):lower()
    for line in (text .. "\n"):gmatch("(.-)\n") do
        line = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        line = line:gsub("^%s+", ""):gsub("%s+$", "")
        if line:lower() == want then return true end
    end
    return false
end

-- What the game's pin stands on: "step", goal, point (Flow's pin on your step), "own", waypoint, or nil.
function MK.PinIs()
    local GP, N = ns.gamePin, ns.nav
    local pin = GP and GP.Pin and GP.Pin()
    if not pin then return nil end
    if GP.IsOurs(pin.map, pin.x, pin.y) then
        local cur = N and N.current
        if cur and cur.goal and not cur.waypoint then return "step", cur.goal, cur.point end
        return nil
    end
    return "own", (ns.waypoint and ns.waypoint:Get()) or pin
end

-- The texts of a tooltip's left lines (nil where one can't be read).
function MK.TipTexts(tt)
    local out, name = {}, tt and tt.GetName and tt:GetName()
    local n = tt and tt.NumLines and tt:NumLines() or 0
    for i = 1, n do
        local fs = name and _G[name .. "TextLeft" .. i]
        local ok, text = pcall(function() return fs and fs:GetText() end)
        -- (A secret text is left out: Flow may not read it, and putting it back on Ctrl would spread it.)
        if ok then text = ns.api.Safe(text) end
        out[i] = ok and type(text) == "string" and text or nil
    end
    return out, n
end

-- Flow's lines for the game's pin tooltip. -> "step", "own" or nil (added nothing)
function MK.AddPinLines(tt)
    local what, a, b = MK.PinIs()
    if what == "step" then
        tt:AddLine(" ")
        local accent = ns.theme and ns.theme.arrow and ns.theme.arrow.hex or "E69F00"
        MK.Fill(tt, a, { spot = b, head = "|cff" .. accent .. "Flow|r" })
    elseif what == "own" then
        tt:AddLine(" ")
        MK.Own(tt, a)
    end
    if what then ns.fallBack.Try("tipWidth", ns.tipWidth.Room, tt, (MK.TipTexts(tt))) end   -- (with Ctrl: UI/TipWidth.lua)
    return what
end

-- Marks lying over the game's own frames: owner -> function(tt) that adds Flow's lines (TaxiMark.lua).
MK.overlays = MK.overlays or {}
function MK.Overlay(key, fn) MK.overlays[key] = fn end

-- Pure: the lines under the game's tooltip for the flight master Flow rings on the flight map.
-- goal: your next step; yd: yards from where you land to it (0: the step is this flight); n: its number.
function MK.TaxiLines(goal, yd, n)
    local text = tostring(goal and (goal.text or goal.title) or "your next step")
    local out = { "Flow: fly here for " .. (n and ("step " .. n) or "your next step") }
    out[#out + 1] = text
    if yd and yd > 0 then out[#out + 1] = string.format("It lands you about %d yd from it.", math.floor(yd + 0.5)) end
    return out
end
MK.Overlay("taxi", function(tt, owner)
    local TM = ns.taxiMark
    local ring = TM and TM._Ring and TM._Ring()
    if not (owner and ring and ring.goal and ring.target == owner and ring:IsShown()) then return false end
    local accent = ns.theme and ns.theme.arrow or { 0.9, 0.62, 0 }
    tt:AddLine(" ")
    for i, l in ipairs(MK.TaxiLines(ring.goal, ring.yd, MK.OnRoute(ring.goal, ns.nav and ns.nav.plan))) do
        if i == 1 then tt:AddLine(l, accent[1], accent[2], accent[3]) else tt:AddLine(l, 1, 1, 1, true) end
    end
    return true
end)

local added = {}   -- [tooltip] = true once Flow's lines are in (cleared with the tooltip)
-- The step the lines Flow added to the game's own tooltip are about, while it's up (AreaTip.lua: not said twice).
function MK.ToldStep(tt)
    if not added[tt or GameTooltip] then return nil end
    local what, goal = MK.PinIs()
    return what == "step" and goal or nil
end
-- The game's tooltip just showed (or was refilled): Flow's lines, once, if it's one of Flow's marks.
function MK.OnGameTip(tt)
    if added[tt] then return nil end
    local ok, owner = pcall(tt.GetOwner, tt)
    owner = ok and owner or nil
    for key, fn in pairs(MK.overlays) do
        local okF, did = pcall(fn, tt, owner)
        if okF and did then
            added[tt] = true
            tt:Show()
            return key
        end
    end
    local texts = MK.TipTexts(tt)
    local isPin = false
    for _, text in pairs(texts) do if MK.HasPinWords(text) then isPin = true break end end
    if not isPin then return nil end
    added[tt] = true
    MK.gameTip = { owner = owner, texts = texts }
    local what = MK.AddPinLines(tt)
    if what then
        tt:Show()
        MK.pinTips = (MK.pinTips or 0) + 1
        if not MK.logged then
            MK.logged = true
            ns:Log("nav", string.format("map pin tooltip: Flow's lines added (%s; owner %s)", what,
                tostring(owner and owner.GetName and owner:GetName() or "unnamed")))
        end
    end
    return what
end

-- Ctrl down or up over the game's pin: its tooltip again, the game's lines first, with or without the details.
function MK.CtrlChanged(tt)
    tt = tt or GameTooltip
    local g = MK.gameTip
    if not (g and added[tt] and tt:IsShown()) then return false end
    local ok, owner = pcall(tt.GetOwner, tt)
    if not (ok and owner == g.owner) then return false end
    tt:ClearLines()
    added[tt] = true   -- (ClearLines let it go)
    for _, text in ipairs(g.texts) do tt:AddLine(text, 1, 1, 1) end
    MK.AddPinLines(tt)
    tt:Show()
    return true
end

local hooked = false
function MK.Hook(tt)
    tt = tt or GameTooltip
    if hooked or not (tt and tt.HookScript) then return false end
    hooked = true
    -- (Each on its own: a script this client's tooltip doesn't have mustn't stop the others.)
    pcall(tt.HookScript, tt, "OnShow", function(self) pcall(MK.OnGameTip, self) end)
    -- (The game may fill its minimap tooltip again while it's up: Flow's lines go back in on the next frame.)
    pcall(tt.HookScript, tt, "OnTooltipCleared", function(self)
        if not added[self] then return end
        added[self] = nil
        if C_Timer and C_Timer.After then
            C_Timer.After(0, function() if self:IsShown() then pcall(MK.OnGameTip, self) end end)
        end
    end)
    pcall(tt.HookScript, tt, "OnHide", function(self) added[self] = nil end)
    return true
end
MK.Hook()

ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key == "LCTRL" or key == "RCTRL" then pcall(MK.CtrlChanged) end
end)

-- For tests: forget that lines were added to `tt`.
function MK._Forget(tt) added[tt] = nil end
