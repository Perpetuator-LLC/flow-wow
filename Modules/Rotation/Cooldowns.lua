-------------------------------------------------------------------------------
-- Flow - Rotation/Cooldowns.lua
-- Your cooldowns, standing in a row: a face for each of your spells that
-- is on its own cooldown, soonest ready first, with the time left in the
-- middle of the picture and the game's dark sweep over it. Lay on Hands,
-- your bubble, your interrupt: cast one and its face stands here counting
-- down until you can use it again, instead of the wait living only on
-- your action bars. When nothing is cooling, nothing stands.
--
-- The design comes from Z-Flow (the fork), whose cooldown strip the owner
-- asked to have in Flow's own format: up to seven faces, soonest first,
-- the tracked set built by itself from every spell you know -- no list to
-- keep, nothing to tick. A spell joins the moment Flow can see it cooling
-- and leaves when it's ready. The global cooldown (the short spin after
-- every cast) never gets a face.
--
-- In a fight this game hides cooldown times from add-ons ("secret"
-- values: the reads answer as if nothing were cooling, which is why
-- Z-Flow's strip empties in a fight). Flow's buttons already solved that
-- for one icon (Display.lua): the game's own cooldown frame can still
-- draw the sweep, from the game's duration object, and count its own
-- numbers down. This row draws every face the same way, so the faces
-- stay up in a fight: where Flow can read the time it writes the seconds
-- itself; where it can't, the game counts. A cooldown that starts in a
-- fight on a spell Flow has never seen cooling is the one gap: Flow
-- notices the cast, and the face stands as soon as the game's sweep can
-- be drawn for it (a breath after the cast, so the global cooldown never
-- flashes a face), but its seconds are the game's, not Flow's, until
-- the fight ends and times can be read again.
--
-- The faces are look-only: nothing cast, nothing secure. Move the row like
-- Flow's other buttons: in edit mode (right-click a face or a button, Flow Edit Mode), drag it.
--
-- (0.35.847) The one cooldown display. "Spells coming back" (ComingBack.lua,
-- a column that hung off button 1) showed the same waits a second time;
-- the player asked to keep only the one that stands by itself. What it had
-- that this row lacked comes here: a spell whose effect is on you (Prowl
-- while you're hidden, Evasion while its buff is up, a stance you stand in)
-- shows "on" with a green edge, first, instead of a timer (ComingBack.lua
-- CB.ActiveNow, every class by the spell's role); when it ends, its cooldown
-- is looked for at once. And it can be moved when nothing is cooling: in
-- edit mode (0.35.858; it was Ctrl over a Flow button) it shows greyed, as
-- the buttons do, to drag.
-- "Cooldowns" in Flow Settings (Show) turns it off. On by
-- default since 0.35.847 (Spells coming back was), unless you had turned
-- either one off.
--
-- (0.35.935) "The cooldown thing never goes away. After the thing's off
-- cooldown, I don't want it to show anything anymore." Every cast of a spell
-- with a cooldown left a mark for the fight's gap above (a face tried from
-- the game's own sweep), and the mark outlived the cooldown: once the spell
-- was ready Flow's own read said "not cooling", the mark offered the face
-- again, and the game's frame drew its (empty) sweep without complaint, so
-- the face stood, with no number, until the next fight ended or 15 minutes
-- passed. Now a mark is only used in a fight (out of one Flow reads the
-- time, and a spell is cooling only if the read says so) and never longer
-- than the spell's own cooldown (CD.ProbeAlive). What stood and for how long
-- is kept for the diagnostics (CD.Lines), so one that overstays shows there.
-- And each face has a tooltip: the spell's own, and the time left. A face
-- takes the mouse's hover only, never its clicks.
--
-- (26.52.75) "When there's 2 or 3, the area shoots off to the left, even though the buttons fill to the right." The
-- row's frame was made as wide as its faces while it hung by its middle, and the first face sat in that middle: the
-- box spread both ways, the faces one. The frame stays one face in size now (its place is the first face's, as it
-- always was saved), and CD.box lies over exactly the faces that show, whichever way they grow. The move handle and
-- the alignment lines go by the box (ns.BoxOver, ns.BoxOf: MoveHandle.lua).
-- "If I right click on the cooldowns, it doesn't have the menu like the flow buffs do." It has: CD.MenuRows, the
-- same rows in Flow Edit Mode's pane and in Flow Settings. A face takes the right button and passes the others on
-- (ns.RightOnly).
--
-- (26.52.111) "Let the user pick": "Line up". The row stood with its first face on its place, always; Centered, its
-- middle is there, so it stays in the middle of what you put it under as cooldowns come and go. Left and right would
-- be what Grow already does, and there's no "up and down": the row is one line of faces of one size.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local CD = {}
ns.cooldowns = CD

CD.MAX_FACES = 7     -- the most faces standing at once (Z-Flow's cap)
CD.SIZE = 36         -- a face: the size of the biggest small icon beside Flow's icon
CD.GAP = 6           -- between faces (the small icons' gap)
CD.GCD = 1.6         -- a "cooldown" no longer than this is the global cooldown (ns.CooldownText's line)
CD.TICK = 0.2        -- seconds between looks
CD.PROBE_AFTER = 1.6 -- a cast in a fight is given this long before its face is tried (past the global cooldown)
CD.PROBE_KEEP = 900  -- a cast mark older than this (seconds) is forgotten
CD.PREVIEW_FACES = 3 -- greyed faces shown to drag it by while nothing is cooling
CD.PREVIEW_ALPHA = 0.5

local function cfg()
    ns.db.cooldowns = ns.db.cooldowns or {}
    return ns.db.cooldowns
end

-- Pure (0.35.847): on? enabled: this row's tick (nil: never set); comingBack: the old "Spells coming
-- back" tick (false: turned off). On unless one of them was turned off: the one display now, and
-- Spells coming back was on unless you said no.
function CD.OnOf(enabled, comingBack)
    if enabled ~= nil then return enabled == true end
    return comingBack ~= false
end
function CD.On() return ns.db ~= nil and CD.OnOf(cfg().enabled, ns.db.comingBack) end

-- Pure (0.35.847): the spells to show "on", by name. watched: { { spell, role } } (ComingBack.lua
-- CB.Watched); active: { [spell] = true } (on you now); hasCD(spell) -> it has a cooldown of its own
-- (real cooldowns only: a stance or a buff with none gets no face). -> sorted names.
function CD.OnSpells(watched, active, hasCD)
    local out = {}
    for _, w in ipairs(watched or {}) do
        if active and active[w.spell] and (not hasCD or hasCD(w.spell)) then out[#out + 1] = w.spell end
    end
    table.sort(out)
    return out
end

-- Pure: does the row's move/size handle need drawing again as the row comes up? In edit mode always: a real
-- cooldown brought the row up (not only the greyed preview), and the handle, made while it was hidden, stayed away,
-- so the wheel had nothing to land on.
function CD.EditHandleWanted(previewing, editing)
    return previewing == true or editing == true
end

-- Pure (0.35.847): does the row show greyed, to be moved? o = { on, combat, edit (edit mode: Flow Buttons
-- open) }. (0.35.858: in edit mode only; Ctrl over a Flow button brought it up when Ctrl moved the buttons.)
function CD.PreviewWanted(o)
    o = o or {}
    if not o.on or o.combat then return false end
    return o.edit == true
end

-- Pure: the seconds left on a cooldown the game let Flow read, or nil
-- when it isn't one worth a face: not cooling, already up, or only the
-- global cooldown.
function CD.Left(start, dur, now)
    if type(start) ~= "number" or type(dur) ~= "number" or type(now) ~= "number" then return nil end
    if start <= 0 or dur <= CD.GCD then return nil end
    local left = start + dur - now
    if left <= 0 then return nil end
    return left
end

-- Pure: soonest ready first; on a tie, by name, so the row never
-- shuffles between two looks at the same moment.
function CD.Order(rows)
    local out = {}
    for i, r in ipairs(rows or {}) do out[i] = r end
    table.sort(out, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return tostring(a.spell) < tostring(b.spell)
    end)
    return out
end

-- Pure (0.35.935): is a cast's mark still worth trying a face for? c = { at, base (the spell's own
-- cooldown in seconds, nil: unknown) }. Out of a fight: only for a moment (CD.PROBE_OUT: a fight may
-- begin before the next look); the game lets Flow read the time there, so a spell that's cooling has a
-- read face and one that isn't has none. In a fight: until its own cooldown would have run out.
CD.PROBE_OUT = 0.5
function CD.ProbeAlive(c, now, inFight)
    if type(c) ~= "table" or type(c.at) ~= "number" or type(now) ~= "number" then return false end
    local age = now - c.at
    if not inFight then return age <= CD.PROBE_OUT end
    if type(c.base) == "number" and c.base > 0 then return age < c.base end
    return age <= CD.PROBE_KEEP
end

-- Pure (0.35.935): seconds as a tooltip says them: "4 min 20 s", "45 s", "3.2 s".
function CD.Words(left)
    if type(left) ~= "number" or left <= 0 then return "now" end
    if left >= 60 then
        local m, sec = math.floor(left / 60), math.floor(left % 60)
        if sec == 0 then return string.format("%d min", m) end
        return string.format("%d min %d s", m, sec)
    end
    if left >= 10 then return string.format("%d s", math.floor(left + 0.5)) end
    return string.format("%.1f s", left)
end
-- Pure (0.35.935): what a face's tooltip says under the spell's own. kind: "timer", "on" or "preview";
-- left: seconds Flow read (nil: the game hides the time, a fight). -> one line
function CD.TipLine(kind, left)
    if kind == "on" then return "On you now. Its cooldown shows here when it ends." end
    if kind == "preview" then return "Flow Cooldowns: drag it where you want it. Nothing is cooling now." end
    if type(left) == "number" and left > 0 then return "Ready in " .. CD.Words(left) .. "." end
    return "Cooling down. In a fight the game hides the time from Flow: the number on the picture is the game's own."
end

-------------------------------------------------------------------------------
-- What is cooling
-------------------------------------------------------------------------------

local known = {}       -- every spell name in your spellbook, sorted
local seen = {}        -- [name] = { start, dur }: the last real read of its cooldown
local casts = {}       -- [name] = { at, base }: when you cast it, its own cooldown in seconds (for spells first seen cooling in a fight)
local mem = { seen = seen, held = {} }   -- (0.35.855: CD.Step's memory; held: [name] = when its start last moved)

local function rescanKnown()
    if not CD.On() then known = {}; return end   -- (off: no spellbook reads at all)
    local set = {}
    if A.KnownSpells then
        local ok, got = pcall(A.KnownSpells)
        if ok and type(got) == "table" then set = got end
    end
    known = {}
    for name in pairs(set) do known[#known + 1] = name end
    table.sort(known)
end

-- (0.35.855) A cooldown the game holds while the spell's effect lasts. "The Prowl cooldown icon still
-- shows after I enter Prowl; while I'm stealthed it keeps resetting to 10 seconds." Some spells start
-- their cooldown only when their effect ends (Prowl, Stealth, Shadowmeld...); while it's on you the game
-- reports a fresh cooldown at every look. Told from what the game says, for every spell alike, never a
-- list: a cooldown that starts again before the one before it has run out is held. It shows "on" while
-- it keeps moving, and the real countdown from the moment it stops (the effect ended then). The aura
-- itself isn't needed: on this client it can be hidden (ComingBack.lua CB.ActiveNow reads it, and Flow's
-- own record of the cast where it is hidden, for the spells whose start doesn't move).
CD.MOVE_EPS = 0.05   -- seconds a start must move by to count (two reads of one cooldown agree closer)
CD.HELD_KEEP = 0.6   -- seconds "on" stays after the start last moved (a look is every CD.TICK)
-- Pure: did the cooldown restart while the last one still ran? prev: { start, dur } read before.
function CD.Restarted(prev, start, dur)
    if type(prev) ~= "table" or type(prev.start) ~= "number" or type(prev.dur) ~= "number" then return false end
    if type(start) ~= "number" or type(dur) ~= "number" then return false end
    if math.abs(prev.dur - dur) > 0.5 then return false end
    return start > prev.start + CD.MOVE_EPS and start < prev.start + prev.dur
end
-- Pure: one read of one spell, with what Flow remembers of it. mem = { seen = { [name] = { start, dur } },
-- held = { [name] = when its start last moved } } (changed). start, dur: the game's read (nil: hidden, a
-- fight). -> "on" (held by its effect), seconds left (a real countdown), or nil (no face).
function CD.Step(mem, name, start, dur, now)
    local prev = mem.seen[name]
    local left = CD.Left(start, dur, now)
    if left then
        if CD.Restarted(prev, start, dur) then mem.held[name] = now end
        mem.seen[name] = { start = start, dur = dur }
    elseif prev then
        left = CD.Left(prev.start, prev.dur, now)
        if not left then mem.seen[name] = nil end
    end
    local at = mem.held[name]
    if at and now - at <= CD.HELD_KEEP and left then return "on" end
    if at and now - at > CD.HELD_KEEP then mem.held[name] = nil end
    return left
end

-- The rows for this look, in two kinds:
--   timed: { spell, left } -- Flow read the cooldown (just now, or at the
--     last moment the game let it: the remembered start and length carry
--     a face through a fight, and the game's frame draws its sweep).
--   probes: { spell, at } -- cast in a fight and never yet read cooling:
--     the paint tries the game's sweep for them and keeps the face only
--     if the game draws one.
local function scan(now)
    local timed, timedSet = {}, {}
    -- In a fight the game hides every cooldown's time, so reading the whole
    -- spellbook five times a second would read nothing: only what Flow last
    -- saw cooling is carried, from memory.
    local names = known
    if InCombatLockdown and InCombatLockdown() then
        names = {}
        for name in pairs(seen) do names[#names + 1] = name end
    end
    for _, name in ipairs(names) do
        local start, dur
        if names == known then start, dur = A.CooldownRaw(name) end
        -- (0.35.855: one held by its effect comes back "on": CD.Step.)
        local got = CD.Step(mem, name, start, dur, now)
        if got == "on" then
            timed[#timed + 1] = { spell = name, left = 0, held = true }
            timedSet[name] = true
        elseif got then
            timed[#timed + 1] = { spell = name, left = got }
            timedSet[name] = true
        end
    end
    local probes = {}
    local inFight = names ~= known
    for name, c in pairs(casts) do
        -- (0.35.935: CD.ProbeAlive. Out of a fight the read above is the answer; in one, never past its own cooldown.)
        if not CD.ProbeAlive(c, now, inFight) then
            casts[name] = nil
        elseif inFight and not timedSet[name] and now - c.at > CD.PROBE_AFTER then
            probes[#probes + 1] = { spell = name, at = c.at }
        end
    end
    table.sort(probes, function(a, b) return a.at < b.at end)
    return CD.Order(timed), probes
end

-------------------------------------------------------------------------------
-- The row
-------------------------------------------------------------------------------

local row, faces = nil, {}

-- (0.35.935) A face hears the mouse over it and lets clicks through; (26.52.75) but for the right button, which
-- opens the row's options. -> ns.RightOnly's word ("right", "later" in a fight, "all").
function CD.FaceMouse(f)
    CD.mouse = ns.RightOnly(f)
    return CD.mouse
end
CD.MENU_HINT = "Right-click: Flow Cooldowns' options"
-- A face's tooltip: the spell's own, then the time left (CD.TipLine). CD.lastTip: what it said (tests).
function CD.Tip(face)
    if not (face and (face.spell or face.kind == "preview")) then return false end
    if ns.Tip then ns.Tip(face, "ANCHOR_TOP") else GameTooltip:SetOwner(face, "ANCHOR_TOP") end
    local id = face.spell and select(4, A.SpellInfo(face.spell))
    id = id and A.Safe(id) or nil
    local drew = false
    if type(id) == "number" and GameTooltip.SetSpellByID then drew = pcall(GameTooltip.SetSpellByID, GameTooltip, id) end
    if not drew then GameTooltip:SetText(face.spell or "Flow Cooldowns", 1, 0.82, 0) end
    local left
    if face.kind == "timer" and face.spell then
        local ok, start, dur = pcall(A.CooldownRaw, face.spell)
        if ok then left = CD.Left(start, dur, GetTime()) end
    end
    local line = CD.TipLine(face.kind, left)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(line, 1, 0.82, 0, true)
    if not (face.IsMouseClickEnabled and not face:IsMouseClickEnabled()) then   -- (not while a fight keeps the button from it)
        GameTooltip:AddLine(CD.MENU_HINT, 0.6, 0.6, 0.6, true)
    end
    CD.lastTip = { spell = face.spell, line = line, left = left }
    GameTooltip:Show()
    return true
end

local function buildFace(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(CD.SIZE, CD.SIZE)
    f.back = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.back:SetPoint("TOPLEFT", -1, 1); f.back:SetPoint("BOTTOMRIGHT", 1, -1)
    f.back:SetColorTexture(0, 0, 0, 0.85)
    -- (0.35.847) The edge an "on" face wears: Flow's green.
    f.lit = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.lit:SetPoint("TOPLEFT", -2, 2); f.lit:SetPoint("BOTTOMRIGHT", 2, -2)
    local g = ns.theme and ns.theme.good or { 0.3, 0.85, 0.3 }
    f.lit:SetColorTexture(g[1], g[2], g[3], 1)
    f.lit:Hide()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints(); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.timer = f:CreateFontString(nil, "OVERLAY")
    f.timer:SetFont(STANDARD_TEXT_FONT, math.max(9, math.floor(CD.SIZE * 0.42)), "OUTLINE")
    f.timer:SetPoint("CENTER")
    f.timer:SetTextColor(1, 0.95, 0.7)
    ns.AddCooldown(f, f.timer)
    -- (0.35.935) "If I hover over a cooldown there's no tooltip." A left-click goes through to the world, as it
    -- did when the faces took no mouse at all.
    f:SetScript("OnEnter", function(self) CD.hover = self; pcall(CD.Tip, self) end)
    f:SetScript("OnLeave", function(self)
        if CD.hover == self then CD.hover = nil end
        GameTooltip:Hide()
    end)
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then CD.OpenMenu() end end)
    -- (0.35.938) After the scripts: on this client giving a frame an OnEnter turns its whole mouse on, clicks
    -- too (the self-test read a face as taking clicks; the world map's marks, which do this last, did not).
    CD.FaceMouse(f)
    f:Hide()
    return f
end

-- Flow Edit Mode's window, when it shows this row's options, says what the menu or the wheel just changed.
local function paneAgain()
    if ns.editPanes then ns.editPanes.Again("cooldowns") end   -- (the row is made before that file loads)
end
-- (0.35.1020) Which way the row grows: Flow Edit Mode's Flow Cooldowns, "Grow". nil: by the half of the
-- screen it's in (ns.GrowDefault "row").
-- (26.53.211) Where it is until you move it: right of Flow's icon; with Flow Unit Frames lower, and growing right, so that a full row is
-- under your target's frame and not over it, or over yours. -> x, y from the screen's middle, and whether that's so
function CD.First()
    if ns.unitFrames.Enabled() then return 66, -250, true end
    return 66, -160, false
end
-- (Flow Unit Frames switched on or off: to where that is now, unless you put it somewhere.)
function CD.Home()
    if not CD.frame or cfg().point ~= nil then return end
    ns.RestorePlace(CD.frame, cfg(), CD.First())
    CD.Layout()
end
-- (26.53.294) Back to it, whatever it's locked to; what hangs from the row goes along. (Its size: a choice of its own.)
function CD.Reset()
    cfg().point = nil
    ns.ties.Home("cooldowns")
    CD.Home()
    paneAgain()
end
-- By its place: what it is when you haven't chosen, and what the choice says in brackets (26.53.248).
function CD.ByPlace()
    if cfg().point == nil and select(3, CD.First()) and not ns.ties.Way(CD.frame, "row") then return "right" end
    return ns.GrowOf(nil, CD.frame, "row")
end
function CD.Grow() return ns.IsGrow(cfg().grow) and cfg().grow or CD.ByPlace() end
function CD.SetGrow(dir)
    if dir ~= nil and not ns.IsGrow(dir) then return false end
    cfg().grow = dir
    CD.Layout()
    paneAgain()
    return true
end
-- (26.52.75) The size, by the menu, the pane and Flow Settings: the wheel's own way (the first face stays put).
CD.SCALES = { 0.5, 0.75, 1, 1.25, 1.5, 2 }
function CD.Scale() return ns.ClampScale(cfg().scale or 1) end
function CD.SetScale(size)
    if type(size) ~= "number" or not (CD.handle and CD.handle.ScaleTo) then return false end
    return CD.handle:ScaleTo(size)
end
-- (26.52.111) "Line up": from its first face (nil, as it comes), or centered on its place.
function CD.Centered() return cfg().line == "center" end
function CD.SetCentered(on)
    cfg().line = on and "center" or nil
    CD.Layout()
    paneAgain()
    return true
end
-- Pure: where the first of n faces sits from the row's place.
function CD.FirstAt(dir, n, centered)
    if not centered then return 0, 0 end
    local _, _, x, y = ns.GrowChain(dir, 1)
    local back = ns.AlignShift("center", (n - 1) * (CD.SIZE + CD.GAP))
    return -x * back, -y * back
end
-- (26.52.75) The box over the first n faces: all you see of the row, and nothing more. -> the way it grows
local boxed
function CD.FitBox(n)
    if not CD.box then return nil end
    n = math.max(1, math.min(n or 1, CD.MAX_FACES))
    local key = n .. (CD.dir or "right")
    if boxed ~= key then
        boxed = key
        local x, y = CD.FirstAt(CD.dir, n, CD.Centered())
        faces[1]:ClearAllPoints()
        faces[1]:SetPoint("CENTER", CD.frame, "CENTER", x, y)
        ns.BoxOver(CD.box, faces[1], faces[n], CD.dir)
    end
    return CD.dir
end
-- (26.53.211) How far a full row reaches out of its first face, for what's locked to it (Ties.lua). -> left, right, up, down
function CD.Room()
    local dir = CD.Grow()
    local x, y = CD.FirstAt(dir, CD.MAX_FACES, CD.Centered())
    local _, _, sx, sy = ns.GrowChain(dir, (CD.MAX_FACES - 1) * (CD.SIZE + CD.GAP))
    return -math.min(x, x + sx), math.max(x, x + sx), math.max(y, y + sy), -math.min(y, y + sy)
end
-- Each face hangs from the one before, the chosen way; the first sits on the row's own spot, or before it (CD.FirstAt).
function CD.Layout()
    if not CD.frame then return end
    local dir = CD.Grow()
    CD.dir = dir
    local p, rp, x, y = ns.GrowChain(dir, CD.GAP)
    for i = 2, CD.MAX_FACES do
        local face = faces[i]
        if face then
            face:ClearAllPoints()
            face:SetPoint(p, faces[i - 1], rp, x, y)
        end
    end
    boxed = nil   -- (the first face and the box, whatever they were)
    CD.FitBox(CD.standing)
    ns.ties.Later()
end

local function build()
    local f = CreateFrame("Frame", "FlowCooldowns", UIParent)
    f:SetSize(CD.SIZE, CD.SIZE)   -- (one face, however many stand: its place is the first one's)
    f:SetFrameStrata("MEDIUM")   -- (under the game's own windows, like Flow's icon)
    ns.RestorePlace(f, cfg(), CD.First())
    -- Put back with Flow's other buttons after login and when the screen or UI scale changes.
    if ns.Placed then ns.Placed(f, function() ns.RestorePlace(f, cfg(), CD.First()); CD.Layout() end) end
    for i = 1, CD.MAX_FACES do faces[i] = buildFace(f) end
    CD.frame = f
    CD.box = CreateFrame("Frame", nil, f)
    f.FlowBox = CD.box
    f.FlowRefit = function() if CD.Grow() ~= CD.dir then CD.Layout() end end   -- (26.52.111: dragged to the other half)
    CD.Layout()
    if ns.MoveHandle then
        CD.handle = ns:MoveHandle(f, { name = "the cooldowns", save = function() return cfg() end, edit = true, pane = "cooldowns",   -- (0.35.858: moved in edit mode)
            tie = { key = "cooldowns", name = "Flow Cooldowns", room = CD.Room, whole = true, stands = CD.On, placed = function() return cfg().point ~= nil end },
            menu = function() return CD.OpenMenu() end,
            onDone = function() CD.Layout(); paneAgain() end })   -- (0.35.1020: moved to the other half, the way it grows by default follows)
    end
    f:Hide()
    return f
end

-- Draw one row's spell on one face. False when the game draws nothing
-- for it (a probe that turned out not to be cooling, or a remembered
-- cooldown the game says is over): the caller hides the face.
-- How a face looks: "timer" (counting down), "on" (its effect is on you), "preview" (greyed, to move).
local function look(face, kind)
    face.kind = kind
    face.tex:SetDesaturated(kind == "preview")
    face:SetAlpha(kind == "preview" and CD.PREVIEW_ALPHA or 1)
    face.lit:SetShown(kind == "on")
    if kind == "on" then face.timer:SetTextColor(1, 1, 1) else face.timer:SetTextColor(1, 0.95, 0.7) end
end
local function iconOf(spell)
    local _, tex = A.SpellInfo(spell)
    return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- (0.35.847) A spell whose effect is on you: its picture, the green edge, "on"; no sweep.
local function paintOn(face, spell)
    look(face, "on")
    face.tex:SetTexture(iconOf(spell))
    face.spell, face.how, face.left = spell, "on", nil
    face.timer:SetText("on")
    if face.cd then pcall(face.cd.SetCooldown, face.cd, 0, 0) end
end
-- (0.35.847) Greyed, for moving it while nothing is cooling.
local function paintPreview(face, spell)
    look(face, "preview")
    face.tex:SetTexture(spell and iconOf(spell) or "Interface\\Icons\\INV_Misc_QuestionMark")
    face.spell, face.how, face.left = spell, "preview", nil
    face.timer:SetText("")
    if face.cd then pcall(face.cd.SetCooldown, face.cd, 0, 0) end
end
local function paintFace(face, spell, now)
    look(face, "timer")
    face.tex:SetTexture(iconOf(spell))
    face.spell, face.left = spell, nil
    local ok, how, start, dur = pcall(ns.SetCooldownFrame, face.cd, { spell = spell })
    if not ok then return false end
    if ns.GameCounts(how) then
        face.timer:SetText("")   -- the game is counting: its number is the timer
        face.how = how
        return true
    end
    if how == "readable" then
        face.timer:SetText(ns.CooldownText(start, dur, now))
        face.how = how
        face.left = CD.Left(start, dur, now)
        return true
    end
    face.how = how
    return false
end

-- A face of its own and a made-up cooldown on it: the sample on the page Cooldowns of Flow HUD (RowPages.lua).
CD.NewFace = buildFace
function CD.PaintMade(face, icon, on, left)
    look(face, on and "on" or "timer")
    face.tex:SetTexture(icon)
    face.timer:SetText(on and "on" or ns.CooldownText(1, left, 1))
end

local shownCount = 0

-- (0.35.847) Has this spell a cooldown of its own (its base cooldown, or Flow has seen it cooling)?
local ownCD = {}
local function hasCD(spell)
    if seen[spell] then return true end
    local v = ownCD[spell]
    if v == nil then
        v = false
        local id = select(4, A.SpellInfo(spell))
        id = ns.api.Safe(id)
        if type(id) == "number" and GetSpellBaseCooldown then
            local ok, ms = pcall(GetSpellBaseCooldown, id)
            v = ok and CD.HasOwnCooldown(ns.api.Safe(ms)) or false
        end
        ownCD[spell] = v
    end
    return v
end
CD._HasCD = hasCD   -- (tests)

-- A spell's own cooldown in seconds, as the game's data has it (nil: unknown).
local function baseSecs(spell)
    local id = select(4, A.SpellInfo(spell))
    id = id and A.Safe(id) or nil
    if type(id) ~= "number" or not GetSpellBaseCooldown then return nil end
    local ok, ms = pcall(GetSpellBaseCooldown, id)
    ms = ok and A.Safe(ms) or nil
    return type(ms) == "number" and ms > 0 and ms / 1000 or nil
end

-- (0.35.935) What stood in the row and for how long, for the diagnostics: "it never goes away" can then be
-- read off (a face up longer than its cooldown, and how it was drawn). Pure: hist and up are changed.
--   up: { [spell] = { at, how, left } }; placedNow: { [spell] = { how, left } }; stamp: the clock's words.
-- (0.35.938) In two kinds, as the row has them: "on" (the spell's effect is on you: Prowl while you're
-- hidden; the game starts no cooldown till it ends, and for as long as that is the face says "on") and
-- timed (it counts down, and goes when the spell is ready). Each is a line of its own. The record was one
-- line a spell, with the time it had when the face first came up: Prowl "stood 13 s, 10 s left when it
-- came up, LONGER THAN ITS COOLDOWN" was 3 s hidden and then its 10 s, nothing overstayed. The mark is
-- for a timed face alone, against the time it had (read, or the spell's own cooldown in a fight), and a
-- cooldown that begins again (cast the moment it was ready) starts a new line.
--   up: { [spell] = { at, how, left, base } }; placedNow: { [spell] = { how, left, base } }; stamp: the clock's words.
CD.HISTORY = 14
CD.AGAIN = 2             -- seconds more than was left: the cooldown began again
CD.SHORT = 1             -- a timed face up less than this isn't worth a line (the first look at a spell held by its effect)
CD.history = {}          -- newest last
local upNow = {}
function CD.Phase(how) return how == "on" and "on" or "timed" end
function CD.Note(hist, up, placedNow, now, stamp)
    for spell, u in pairs(up) do
        local info = placedNow[spell]
        local ended = not info
        if info and CD.Phase(info.how) ~= CD.Phase(u.how) then ended = true end
        if info and not ended and type(info.left) == "number" and type(u.left) == "number"
            and info.left > u.left - (now - u.at) + CD.AGAIN then ended = true end
        if ended then
            local stood = now - u.at
            if CD.Phase(u.how) == "on" then
                hist[#hist + 1] = string.format("%s %s was on you %.0f s (its cooldown starts when it ends)", stamp or "", spell, stood)
            elseif stood >= CD.SHORT or not info then
                local due = type(u.left) == "number" and u.left or (type(u.base) == "number" and u.base) or nil
                local over = due ~= nil and stood > due + 2
                hist[#hist + 1] = string.format("%s %s stood %.0f s (%s%s)%s", stamp or "", spell, stood, tostring(u.how),
                    type(u.left) == "number" and string.format(", %.0f s left when it came up", u.left)
                        or (type(u.base) == "number" and string.format(", time not read, its cooldown is %.0f s", u.base)) or ", time not read",
                    over and " LONGER THAN ITS COOLDOWN" or "")
            end
            while #hist > CD.HISTORY do table.remove(hist, 1) end
            up[spell] = nil
        end
    end
    for spell, info in pairs(placedNow) do
        if not up[spell] then up[spell] = { at = now, how = info.how, left = info.left, base = info.base } end
    end
    return hist
end

local wasOn = {}       -- [spell] = true: shown "on" at the last look
CD.previewing = false

local function tick()
    if not row then return end
    if not (CD.On() and ns.SetCooldownFrame and ns.AddCooldown) then
        if row:IsShown() then row:Hide() end
        shownCount, CD.previewing = 0, false
        return
    end
    local now = GetTime()
    local timed, probes = scan(now)
    local n = 0
    local placed = {}
    local function offer(spell)
        if n >= CD.MAX_FACES then return true end   -- full: not a failure
        if placed[spell] then return true end
        local face = faces[n + 1]
        if paintFace(face, spell, now) then
            n = n + 1
            placed[spell] = true
            face:Show()
            return true
        end
        return false
    end
    -- On you now first ("on", no timer). One that just ended is looked for at once: its cooldown may
    -- start as it ends (Prowl), and in a fight only the game's sweep can say.
    local CB = ns.comingBack
    local onNow = {}
    if CB and CB.ActiveNow and CB.Watched then
        local okW, watched = pcall(CB.Watched)
        local okA, active = pcall(CB.ActiveNow)
        for _, spell in ipairs(CD.OnSpells(okW and watched or {}, okA and active or {}, hasCD)) do
            onNow[spell] = true
            if n < CD.MAX_FACES then
                paintOn(faces[n + 1], spell)
                faces[n + 1]:Show()
                n = n + 1
                placed[spell] = true
            end
        end
    end
    for spell in pairs(wasOn) do
        if not onNow[spell] and not seen[spell] then casts[spell] = { at = now - CD.PROBE_AFTER - 0.01, base = baseSecs(spell) } end
    end
    wasOn = onNow
    for _, r in ipairs(timed) do
        if r.held then
            -- (0.35.855) Held by its effect: "on", never the cooldown the game keeps starting again.
            onNow[r.spell] = true
            if not placed[r.spell] and n < CD.MAX_FACES then
                paintOn(faces[n + 1], r.spell)
                faces[n + 1]:Show()
                n = n + 1
                placed[r.spell] = true
            end
        else
            offer(r.spell)
        end
    end
    for _, p in ipairs(probes) do
        if n < CD.MAX_FACES then
            if not offer(p.spell) then casts[p.spell] = nil end   -- the game drew nothing: not cooling
        end
    end
    -- (0.35.847) Nothing cooling, and you're about to move it: greyed faces to grab.
    local inFight = InCombatLockdown() and true or false
    local want = CD.PreviewWanted({ on = true, combat = inFight, edit = ns.ButtonsEditing and ns.ButtonsEditing() })
    CD.previewing = want and n == 0
    if CD.previewing then
        local okW, watched = pcall(function() return CB and CB.Watched and CB.Watched() or {} end)
        local icons = {}
        for _, w in ipairs(okW and watched or {}) do
            if #icons < CD.PREVIEW_FACES and hasCD(w.spell) then icons[#icons + 1] = w.spell end
        end
        for i = 1, CD.PREVIEW_FACES do
            paintPreview(faces[i], icons[i])
            faces[i]:Show()
        end
        n = CD.PREVIEW_FACES
    end
    for i = n + 1, CD.MAX_FACES do
        faces[i]:Hide()
        faces[i].spell = nil
    end
    shownCount = CD.previewing and 0 or n
    -- (0.35.935) What stands now, for the history; and the tooltip of the face under the mouse keeps its time.
    local standing = {}
    if not CD.previewing then
        for i = 1, n do
            local f = faces[i]
            if f.spell then standing[f.spell] = { how = f.how, left = f.left, base = (upNow[f.spell] and upNow[f.spell].base) or baseSecs(f.spell) } end
        end
    end
    CD.Note(CD.history, upNow, standing, now, date("%H:%M:%S"))
    local hov = CD.hover
    if hov then
        if hov:IsShown() and (hov.spell or hov.kind == "preview") then
            pcall(CD.Tip, hov)
        else
            CD.hover = nil
            if GameTooltip:IsOwned(hov) then GameTooltip:Hide() end
        end
    end
    CD.standing = n
    if n == 0 then
        if row:IsShown() then row:Hide() end
    else
        CD.FitBox(n)
        if not row:IsShown() then
            row:Show()
            -- (Its drag handle comes with it: edit mode.)
            if CD.EditHandleWanted(CD.previewing, ns.ButtonsEditing and ns.ButtonsEditing()) and ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
        end
    end
end
CD.Refresh = tick
CD._Row = function() return row end   -- (tests)
CD._Faces = function() return faces end

-------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------

ns:OnLoad(function()
    rescanKnown()
    row = build()
    local driver = CreateFrame("Frame")
    ns.perf.SetOnUpdate(driver, function()
        local ok, err = pcall(tick)
        if not ok then CD.lastError = tostring(err) end
    -- (26.53.88: with nothing going on once a second, twice while times are running on it.)
    end, ns.calm.Gap(CD.TICK, function() return (CD.standing or 0) > 0 and 0.5 or nil end))
    tick()
end)

ns:On("SPELLS_CHANGED", rescanKnown)
ns:On("LEARNED_SPELL_IN_SKILL_LINE", rescanKnown)
ns:On("PLAYER_ENTERING_WORLD", function() rescanKnown(); tick() end)
ns:On("PLAYER_REGEN_ENABLED", function()   -- times can be read again: exact seconds come back
    casts = {}
    tick()
end)
-- (No look on SPELL_UPDATE_COOLDOWN: it fires several times a cast, and the
-- 0.2 s look already follows it.)

-- Pure: whether a spell's own cooldown (milliseconds, as the game gives it)
-- is longer than the global one, i.e. worth a face. Unknown: no.
function CD.HasOwnCooldown(baseMs)
    return type(baseMs) == "number" and baseMs > CD.GCD * 1000
end

-- A cast in a fight, of a spell with a cooldown of its own that Flow has
-- never seen cooling: remember it, so its face can be tried from the game's
-- own sweep (see the head note). A spell with no cooldown of its own (Holy
-- Light, a seal) is never marked: in a fight the game can't tell Flow it
-- isn't cooling, and it would stand as a blank face.
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not CD.On() then return end
    local id = ns.api.Safe(spellID)
    if type(id) ~= "number" then return end
    local base
    if GetSpellBaseCooldown then
        local ok, ms = pcall(GetSpellBaseCooldown, id)
        if ok then base = ns.api.Safe(ms) end
    end
    if not CD.HasOwnCooldown(base) then return end
    local name = ns.api.Safe(A.SpellInfo(id))
    if type(name) == "string" and not seen[name] then casts[name] = { at = GetTime(), base = base / 1000 } end
end)

-- The one switch (Flow Settings and the Flow menu's tick under Show, 0.35.987): saved, then shown at once.
function CD.SetOn(on)
    if on then cfg().enabled = true else cfg().enabled = false end
    rescanKnown()
    tick()
    paneAgain()
end

-------------------------------------------------------------------------------
-- (26.52.75) Its right-click menu; the same rows on its tab of Flow HUD (RowPages.lua)
-------------------------------------------------------------------------------
CD.NAME = "Flow Cooldowns"
CD.CHOICES = { grow = "Grow", line = "Line up", size = "Size" }
CD.LINE_TIP = "Centered: the icons spread both ways from the row's place, so its middle stays put as they come and go. Which way they follow each other is Grow."
function CD.MenuRows()
    local C = CD.CHOICES
    local parts = {
        function() return { title = true, text = CD.NAME } end,
        function()   -- (the same switch as "Cooldowns" in Flow Buttons and the Flow menu's Show)
            return { kind = "cooldowns", key = "shown", text = "Show the cooldown row", stay = true,
                tip = "Untick to hide it. To show it again: the Flow menu, Show, Cooldowns; or Flow Settings.",
                checked = CD.On(),
                refresh = function(it) it.checked = CD.On() end,
                func = function() CD.SetOn(not CD.On()) end }
        end,
        function() return ns.editPanes.MoveRow("cooldowns") end,
        function()
            return { kind = "cooldowns", key = "home", text = "Back to its first place", menuOnly = true, tip = "Right of button 1. Its size stays.", func = CD.Reset }
        end,
        function()
            return { kind = "cooldowns", key = "settings", text = "Open in Flow HUD", menuOnly = true,
                tip = "The same choices on one page, with a sample of how they look.",
                func = function() ns.settings:OpenFor("cooldowns") end }
        end,
    }
    for _, part in ipairs(ns.menu.GrowParts("cooldowns", C.grow, function() return cfg().grow end, CD.SetGrow,
        "Away from the nearer side of your screen: right from the left half, left from the right half.",
        function() return CD.frame and CD.ByPlace() end)) do parts[#parts + 1] = part end
    parts[#parts + 1] = function() return { title = true, text = C.line } end
    for _, l in ipairs({ { false, "From the first" }, { true, "Centered" } }) do
        parts[#parts + 1] = function()
            return ns.menu.Radio("cooldowns", C.line, l[2], function() return CD.Centered() == l[1] end, function() CD.SetCentered(l[1]) end, CD.LINE_TIP)
        end
    end
    parts[#parts + 1] = function() return { title = true, text = C.size } end
    for _, s in ipairs(CD.SCALES) do
        parts[#parts + 1] = function()
            return ns.menu.Radio("cooldowns", C.size, string.format("%d%%", s * 100), function() return math.abs(CD.Scale() - s) < 0.01 end,
                function() CD.SetScale(s) end, "The row stays where it is. In Flow Edit Mode, Ctrl + wheel over it gives the sizes between.")
        end
    end
    return ns.menu.SafeRows(parts, "cooldowns")
end
function CD.OpenMenu()
    return ns.menu:Open(CD.MenuRows(), { again = CD.MenuRows })
end
-- The Flow menu, Show (0.35.987: Modules/MenuWindows.lua; 26.53.297: ShowMenu.lua).
ns:Register("menuWindow", "cooldowns", { label = "Cooldowns", kind = "bar", part = "bars", order = 10, same = "Cooldowns",
    tip = "A row of faces for your spells on their own cooldown, soonest ready first. Untick: no row.",
    get = function() return CD.On() end, set = function(on) CD.SetOn(on) end })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        window = "buttons", part = "looks", short = "Your long cooldowns in a row", label = "Cooldowns", frame = "FlowCooldowns",
        note = "(your long waits, counted down where you can see them)",
        tip = "A row of faces, one for each of your spells on its own cooldown -- Lay on Hands, your bubble, your "
            .. "interrupt -- soonest ready first, with the seconds left in the middle and the game's sweep over the "
            .. "picture. Flow finds them itself from the spells you know; there is no list to keep. In a fight the "
            .. "game hides cooldown times from add-ons, so the game's own frame draws those faces and counts them "
            .. "down, the way Flow's icon already does: the faces stay up. When nothing is cooling, nothing stands. "
            .. "A spell whose effect is on you (Prowl while you're hidden, Evasion while its buff is up) shows \"on\" with a green edge. "
            .. "Point at a face for the spell's tooltip and the time left; right-click it for the row's options (left-clicks go through it). "
            .. "To move it: right-click a face or a Flow button, Flow Edit Mode: it shows, greyed if nothing is cooling; drag it where you want it. Off: no row.",
        get = function() return CD.On() end,
        set = function(on) CD.SetOn(on) end,
    })
end

-- (26.52.75) The box against the faces, for the diagnostics: how it grows, and whether the two agree on the screen.
function CD.BoxLine()
    local n = math.max(1, CD.standing or 0)
    local function rect(f) local l, b, w, h = f:GetRect(); return l and { l, b, l + w, b + h } or nil end
    local first, last, box = faces[1] and rect(faces[1]), faces[n] and rect(faces[n]), CD.box and rect(CD.box)
    local said = "can't be read"
    if first and last and box then
        local off = math.max(math.abs(math.min(first[1], last[1]) - box[1]), math.abs(math.min(first[2], last[2]) - box[2]),
            math.abs(math.max(first[3], last[3]) - box[3]), math.abs(math.max(first[4], last[4]) - box[4]))
        said = off < 0.5 and "over its faces" or string.format("OFF ITS FACES by %.1f", off)
    end
    return string.format("  grows %s (%s), %s, size %d%%, its box over %d: %s", tostring(CD.dir), ns.IsGrow(cfg().grow) and "chosen" or "by its place", CD.Centered() and "centered" or "from the first",
        math.floor(CD.Scale() * 100 + 0.5), n, said)
end
function CD.Lines()
    local state = "off (/flow hud cooldowns turns it on)"
    if CD.On() then state = "on" end
    local out = { "Flow Cooldowns: " .. state }
    out[#out + 1] = "  spells you know: " .. tostring(#known)
    out[#out + 1] = "  faces up now: " .. tostring(shownCount)
    if CD.previewing then out[#out + 1] = "  greyed now, to be moved (edit mode)" end
    for i = 1, shownCount do
        local face = faces[i]
        if face and face.spell then
            local how = face.how
            local words = "Flow reads the time"
            if how == "on" then words = "on you now"
            elseif ns.GameCounts(how) then words = "the game draws it (a fight)" end
            out[#out + 1] = "  " .. face.spell .. ": " .. words
        end
    end
    -- (0.35.935) Casts marked for a fight's gap, and what stood lately: a face that outstays its cooldown shows here.
    local marks = {}
    for name, c in pairs(casts) do marks[#marks + 1] = string.format("%s (%.0f s ago)", name, GetTime() - c.at) end
    table.sort(marks)
    out[#out + 1] = "  casts marked for a fight (a face tried from the game's sweep): " .. (#marks > 0 and table.concat(marks, ", ") or "none")
    -- (0.35.938: as the face itself says now, not as it was set: a script given later turned clicks back on.)
    out[#out + 1] = "  a face takes: " .. ns.MouseWords(faces[1]) .. " (asked: " .. tostring(CD.mouse) .. ")"
    out[#out + 1] = CD.BoxLine()
    out[#out + 1] = "  the game's own cooldown object for a hidden time: " .. ((C_Spell and C_Spell.GetSpellCooldownDuration) and "yes" or "no")
    if #CD.history > 0 then
        out[#out + 1] = "  stood lately (newest last):"
        for _, l in ipairs(CD.history) do out[#out + 1] = "    " .. l end
    else
        out[#out + 1] = "  stood lately: none this session"
    end
    if CD.lastError then out[#out + 1] = "  last error: " .. CD.lastError end
    return out
end
ns.commands.cooldowns = function()
    for i, l in ipairs(CD.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "cooldowns", { order = 47.5, title = "Flow Cooldowns", lines = {
    "/flow cooldowns: whether the row is on, how many of your spells it watches, and which faces are up now.",
    "On unless you turn it off: /flow hud cooldowns, or Flow Settings, Show. To move it: right-click a face or a Flow button, Flow Edit Mode.",
    "Right-click a face for its options: which way it grows, from the first icon or centered, its size, show or hide it.",
} })
