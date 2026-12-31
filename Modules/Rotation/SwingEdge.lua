-------------------------------------------------------------------------------
-- Flow - Modules/Rotation/SwingEdge.lua
-- (0.35.1044) The swing timer on every press's face: a thin line along its top edge that fills until your
-- weapon's next swing, while you auto-attack in a fight.
--
-- "Then we have swing timers, and the cast bar the game shows on its own action bars while you're casting. I'd
-- love all those showing too." 0.35.992 gave every face the cast bar and left the swing out (one weapon, the same
-- line twenty times). The maintainer asked for it again on 14 Dec: one face, the same parts on every press. So it's
-- here, with a tick to turn it off ("Swing timer on every press", Your easy key).
--
-- Where the swing comes from: your own melee swings in the combat log (SWING_DAMAGE, SWING_MISSED), when this
-- client lets add-ons read it (A.CombatLogAllowed). Otherwise it's counted from when you started attacking, one
-- swing each weapon speed (UnitAttackSpeed): right on a dummy, off after a parry or a stun. The diagnostics say
-- which it used ("swing timer:" under fight order).
--
-- (26.53.100) Only while a swing can happen: in a fight, with an enemy in your weapon's reach (Reach.lua; not said: as if it
-- were). It ran from the moment auto attack was on, at any distance and before any fight, so it told of swings that never
-- came. The count starts as you come into reach, for that's when the first one lands; a step out and back keeps it, since
-- the next swing is due when it was, and one that came due meanwhile lands as you're back.
-------------------------------------------------------------------------------
local _, ns = ...
local SW = {}
ns.swingEdge = SW

local A = ns.api

SW.HEIGHT = 2
SW.EVERY = 0.05   -- seconds between redraws while swinging
SW.last, SW.from, SW.seen, SW.counted = nil, nil, 0, 0

function SW.On()
    local r = ns.db and ns.db.rotation
    return not (type(r) == "table" and r.swingEdge == false)
end

-- Pure: how far to the next swing, 0..1. last: the last swing's time; speed: seconds a swing; now; counted: the
-- swings are counted from the start, not seen (they go on every `speed` seconds). nil: none.
function SW.Progress(last, speed, now, counted)
    if type(last) ~= "number" or type(speed) ~= "number" or speed <= 0 or type(now) ~= "number" then return nil end
    local since = now - last
    if since < 0 then return nil end
    -- (Counted, not seen: the swings keep coming every `speed` seconds, so it's the part of this one.)
    if since > speed then
        if counted then since = since % speed else return 1 end
    end
    return math.max(0, math.min(1, since / speed))
end

-- Pure: can a swing come? o: { swinging (auto attack is on), fight, enemy, reach = true | false | nil (not said) }
function SW.Can(o) return o.swinging and o.fight and o.enemy and o.reach ~= false and true or false end
-- Pure: the last swing's time after a look. was, is: in reach the last time, and now.
function SW.Moved(last, was, is, now, speed, counted)
    if is and not was then return (last and speed and now - last < speed) and last or now end
    if was and not is and counted and last and speed then return last + math.floor((now - last) / speed) * speed end
    return last
end

-- Your main hand's speed (nil: hidden or unknown).
function SW.Speed()
    if not UnitAttackSpeed then return nil end
    local ok, mh = pcall(UnitAttackSpeed, "player")
    mh = ok and A.Safe(mh) or nil
    return type(mh) == "number" and mh > 0 and mh or nil
end

-- One face's line (made out of a fight: PressFace.lua's PF.Ensure).
local lines = {}
function SW.LineFor(parent)
    local l = lines[parent]
    if l or not parent then return l end
    l = ns.ui.Bar(parent, { area = "buttons" })
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    l:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    l:SetHeight(SW.HEIGHT)
    l:SetFrameLevel(parent:GetFrameLevel() + 6)
    l:SetStatusBarColor(0.85, 0.85, 0.9, 0.9)
    l:SetMinMaxValues(0, 1)
    l:Hide()
    lines[parent] = l
    parent.flowSwing = l
    return l
end
SW._lines = lines   -- (tests)

-- Draws every line. p: 0..1, or nil to hide them all.
function SW.Paint(p)
    for parent, l in pairs(lines) do
        if p and SW.On() and parent:IsShown() then
            l:SetValue(p)
            l:Show()
        else
            l:Hide()
        end
    end
end

-- The source of swings: the combat log where this client allows it.
local logFrame
local function listen()
    if logFrame or not (A and A.CombatLogAllowed and A.CombatLogAllowed()) then return end
    logFrame = CreateFrame("Frame")
    local me
    logFrame:SetScript("OnEvent", function()
        local okE, _, sub, _, src = pcall(CombatLogGetCurrentEventInfo)
        if not okE then return end
        if sub ~= "SWING_DAMAGE" and sub ~= "SWING_MISSED" then return end
        me = me or A.Safe(UnitGUID("player"))
        if A.Safe(src) ~= me or me == nil then return end
        SW.last, SW.from = GetTime(), "seen"
        SW.seen = SW.seen + 1
    end)
    pcall(logFrame.RegisterEvent, logFrame, "COMBAT_LOG_EVENT_UNFILTERED")
end
ns:On("PLAYER_LOGIN", function() pcall(listen) end)
-- Auto attack goes on: the first swing lands as you're in reach (SW.Look), then one each weapon speed.
function SW.Start()
    pcall(listen)
    SW.on = true
    if SW.from ~= "seen" or not SW.last or GetTime() - SW.last > 5 then
        SW.last, SW.from, SW.near = nil, "counted", false
        SW.counted = SW.counted + 1
    end
end
local function forget() SW.last, SW.near = nil, false; SW.Paint(nil) end
ns:On("PLAYER_ENTER_COMBAT", SW.Start)
ns:On("PLAYER_LEAVE_COMBAT", function() SW.on = false; forget() end)
ns:On("PLAYER_REGEN_ENABLED", forget)
ns:On("PLAYER_REGEN_DISABLED", function() if not SW.on and A.Swinging() then SW.Start() end end)   -- (on since before a reload)

-- One look. o: as SW.Can's. -> how far along the line is, or nil: none
function SW.Look(o, now, speed)
    local counted, is = SW.from == "counted", o.swinging and o.enemy and o.reach ~= false and true or false
    SW.last = SW.Moved(SW.last, SW.near, is, now, speed, counted)
    SW.near = is
    return SW.Can(o) and SW.Progress(SW.last, speed, now, counted) or nil
end
local look = {}
local ticker = CreateFrame("Frame")
ns.perf.SetOnUpdate(ticker, function()
    if not (SW.on and SW.On()) then return end
    look.swinging, look.fight, look.enemy = A.Swinging(), ns.InFight(), ns.fightOrder.Enemy()
    look.reach = nil
    if look.swinging and look.enemy then look.reach = ns.reach.Now() end
    SW.Paint(SW.Look(look, GetTime(), SW.Speed()))
end, function() return not SW.on and math.huge or ns.InFight() and SW.EVERY or 0.25 end)   -- (auto attack is off: nothing to draw)
ns:Register("testAside", "swing timer", { of = function() return SW end, keep = { "last", "from", "near", "on", "counted" } })

function SW.Lines()
    local n = 0
    for _ in pairs(lines) do n = n + 1 end
    local allowed = A and A.CombatLogAllowed and A.CombatLogAllowed() or false
    return { string.format("swing timer: %s on %d faces; source %s (combat log %s); swings seen %d, attacks started %d; speed %s",
        SW.On() and "on" or "off", n, tostring(SW.from or "none yet"), allowed and "readable" or "not readable",
        SW.seen, SW.counted, tostring(SW.Speed())), ns.reach.Line() }
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        window = "buttons", part = "fight", label = "Swing timer on every press",
        note = "(a thin line along the top of each, filling until your next swing)",
        tip = "In a fight, with your target in your weapon's reach and auto attack on, a thin line along the top of every Flow button and small icon fills until your next swing, so you can time a spell that waits for it. Untick: no line.",
        get = function() return SW.On() end,
        set = function(on)
            ns.db.rotation = ns.db.rotation or {}
            ns.db.rotation.swingEdge = on and true or false
            if not on then SW.Paint(nil) end
        end,
    })
end
