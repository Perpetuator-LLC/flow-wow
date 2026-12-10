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
-- The faces are look-only: no mouse, nothing cast, nothing secure. Move
-- the row like Flow's other buttons: hold Ctrl and drag it.
--
-- (0.35.847) The one cooldown display. "Spells coming back" (ComingBack.lua,
-- a column that hung off button 1) showed the same waits a second time;
-- the player asked to keep only the one that stands by itself. What it had
-- that this row lacked comes here: a spell whose effect is on you (Prowl
-- while you're hidden, Evasion while its buff is up, a stance you stand in)
-- shows "on" with a green edge, first, instead of a timer (ComingBack.lua
-- CB.ActiveNow, every class by the spell's role); when it ends, its cooldown
-- is looked for at once. And it can be moved when nothing is cooling: hold
-- Ctrl out of a fight with the mouse over it or any Flow button (or turn on
-- set-up mode) and it shows greyed, as the buttons do, to drag.
-- "Cooldowns in a row" in Flow Settings (Easy keys) turns it off. On by
-- default since 0.35.847 (Spells coming back was), unless you had turned
-- either one off.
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
CD.PREVIEW_LINGER = 2.5   -- seconds it stays after the mouse leaves (as the buttons do: ButtonPreview PV.LINGER)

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

-- Pure (0.35.847): does the row show greyed, to be moved? o = { on, combat, setup (set-up mode),
-- ctrl (held), lit (the mouse is over a Flow button's handle: ns.MoveLit), over (the mouse is over the
-- row's place), since (seconds since it last was wanted; nil: never) }.
function CD.PreviewWanted(o)
    o = o or {}
    if not o.on or o.combat then return false end
    if o.setup then return true end
    if not o.ctrl then return false end
    if o.lit or o.over then return true end
    return o.since ~= nil and o.since < CD.PREVIEW_LINGER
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

-------------------------------------------------------------------------------
-- What is cooling
-------------------------------------------------------------------------------

local known = {}       -- every spell name in your spellbook, sorted
local seen = {}        -- [name] = { start, dur }: the last real read of its cooldown
local casts = {}       -- [name] = when you cast it (for spells first seen cooling in a fight)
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
    for name, at in pairs(casts) do
        if now - at > CD.PROBE_KEEP then
            casts[name] = nil
        elseif not timedSet[name] and now - at > CD.PROBE_AFTER then
            probes[#probes + 1] = { spell = name, at = at }
        end
    end
    table.sort(probes, function(a, b) return a.at < b.at end)
    return CD.Order(timed), probes
end

-------------------------------------------------------------------------------
-- The row
-------------------------------------------------------------------------------

local row, faces = nil, {}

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
    f:EnableMouse(false)
    f:Hide()
    return f
end

local function build()
    local f = CreateFrame("Frame", "FlowCooldowns", UIParent)
    f:SetSize(CD.SIZE, CD.SIZE)
    f:SetFrameStrata("MEDIUM")   -- (under the game's own windows, like Flow's icon)
    ns.RestorePlace(f, cfg(), 66, -160)   -- right of Flow's icon's home spot
    -- Put back with Flow's other buttons after login and when the screen or UI scale changes.
    if ns.Placed then ns.Placed(f, function() ns.RestorePlace(f, cfg(), 66, -160) end) end
    for i = 1, CD.MAX_FACES do
        faces[i] = buildFace(f)
        if i == 1 then faces[i]:SetPoint("LEFT", f, "LEFT", 0, 0)
        else faces[i]:SetPoint("LEFT", faces[i - 1], "RIGHT", CD.GAP, 0) end
    end
    if ns.MoveHandle then
        CD.handle = ns:MoveHandle(f, { name = "the cooldowns", save = function() return cfg() end })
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
    face.spell, face.how = spell, "on"
    face.timer:SetText("on")
    if face.cd then pcall(face.cd.SetCooldown, face.cd, 0, 0) end
end
-- (0.35.847) Greyed, for moving it while nothing is cooling.
local function paintPreview(face, spell)
    look(face, "preview")
    face.tex:SetTexture(spell and iconOf(spell) or "Interface\\Icons\\INV_Misc_QuestionMark")
    face.spell, face.how = spell, "preview"
    face.timer:SetText("")
    if face.cd then pcall(face.cd.SetCooldown, face.cd, 0, 0) end
end
local function paintFace(face, spell, now)
    look(face, "timer")
    face.tex:SetTexture(iconOf(spell))
    face.spell = spell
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
        return true
    end
    face.how = how
    return false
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
        id = ns.api.Safe and ns.api.Safe(id) or id
        if type(id) == "number" and GetSpellBaseCooldown then
            local ok, ms = pcall(GetSpellBaseCooldown, id)
            v = ok and CD.HasOwnCooldown(ns.api.Safe and ns.api.Safe(ms) or ms) or false
        end
        ownCD[spell] = v
    end
    return v
end
CD._HasCD = hasCD   -- (tests)

-- (0.35.847) Is the mouse over where the row stands (shown or not)?
local function overRow()
    if not (row and row.GetRect) then return false end
    local okR, l, b, w, h = pcall(row.GetRect, row)
    if not okR or not l then return false end
    local x, y = ns.CursorAt()
    local s = row:GetEffectiveScale()
    if not (x and s and s > 0) then return false end
    return ns.InsideRect(x / s, y / s, l, b, math.max(w or 0, CD.PREVIEW_FACES * CD.SIZE + (CD.PREVIEW_FACES - 1) * CD.GAP), h)
end

local wasOn = {}       -- [spell] = true: shown "on" at the last look
local wantedAt         -- when the greyed row was last wanted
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
        if not onNow[spell] and not seen[spell] then casts[spell] = now - CD.PROBE_AFTER - 0.01 end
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
    local PV = ns.buttonPreview
    local inFight = InCombatLockdown() and true or false
    local want = CD.PreviewWanted({ on = true, combat = inFight, setup = PV and PV.setup,
        ctrl = ns.MoveKeyDown and ns.MoveKeyDown(), lit = ns.MoveLit and ns.MoveLit(), over = overRow(),
        since = wantedAt and (now - wantedAt) or nil })
    local direct = want and (PV and PV.setup or (ns.MoveLit and ns.MoveLit()) or overRow())
    if direct then wantedAt = now end
    if not want then wantedAt = nil end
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
    if n == 0 then
        if row:IsShown() then row:Hide() end
    else
        row:SetWidth(n * CD.SIZE + (n - 1) * CD.GAP)
        if not row:IsShown() then
            row:Show()
            -- (Its Ctrl-drag handle comes with it, under the mouse now.)
            if CD.previewing and ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
        end
    end
end
CD.Refresh = tick
CD._Row = function() return row end   -- (tests)

-------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------

ns:OnLoad(function()
    rescanKnown()
    row = build()
    local driver = CreateFrame("Frame")
    local elapsed = 1
    ns.perf.SetOnUpdate(driver, function(_, dt)
        elapsed = elapsed + dt
        if elapsed < CD.TICK then return end
        elapsed = 0
        local ok, err = pcall(tick)
        if not ok then CD.lastError = tostring(err) end
    end)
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
    if type(name) == "string" and not seen[name] then casts[name] = GetTime() end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        window = "buttons", label = "Cooldowns in a row", frame = "FlowCooldowns",
        note = "(your long waits, counted down where you can see them)",
        tip = "A row of faces, one for each of your spells on its own cooldown -- Lay on Hands, your bubble, your "
            .. "interrupt -- soonest ready first, with the seconds left in the middle and the game's sweep over the "
            .. "picture. Flow finds them itself from the spells you know; there is no list to keep. In a fight the "
            .. "game hides cooldown times from add-ons, so the game's own frame draws those faces and counts them "
            .. "down, the way Flow's icon already does: the faces stay up. When nothing is cooling, nothing stands. "
            .. "A spell whose effect is on you (Prowl while you're hidden, Evasion while its buff is up) shows \"on\" with a green edge. "
            .. "Hold Ctrl with the mouse over it or any Flow button and it shows, greyed if nothing is cooling: drag it where you want it. Off: no row.",
        get = function() return CD.On() end,
        set = function(on)
            if on then cfg().enabled = true else cfg().enabled = false end
            rescanKnown()
            tick()
        end,
    })
end

function CD.Lines()
    local state = "off (Flow Settings, Easy keys)"
    if CD.On() then state = "on" end
    local out = { "cooldowns in a row: " .. state }
    out[#out + 1] = "  spells you know: " .. tostring(#known)
    out[#out + 1] = "  faces up now: " .. tostring(shownCount)
    if CD.previewing then out[#out + 1] = "  greyed now, to be moved (Ctrl held over a Flow button or the row, or set-up mode)" end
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
    if CD.lastError then out[#out + 1] = "  last error: " .. CD.lastError end
    return out
end
ns.commands.cooldowns = function()
    for i, l in ipairs(CD.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "cooldowns", { order = 47.5, title = "Cooldowns in a row", lines = {
    "/flow cooldowns: whether the row is on, how many of your spells it watches, and which faces are up now.",
    "On unless you turn it off in Flow Settings (Easy keys), or right-click a Flow button: More for the buttons. Hold Ctrl over a Flow button to drag it.",
} })
