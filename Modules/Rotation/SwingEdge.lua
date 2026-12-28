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
    l = CreateFrame("StatusBar", nil, parent)
    l:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    l:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    l:SetHeight(SW.HEIGHT)
    l:SetFrameLevel(parent:GetFrameLevel() + 6)
    l:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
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
-- Started attacking: the first swing lands at once, then one each weapon speed.
ns:On("PLAYER_ENTER_COMBAT", function()
    pcall(listen)
    if SW.from ~= "seen" or not SW.last or GetTime() - SW.last > 5 then
        SW.last, SW.from = GetTime(), "counted"
        SW.counted = SW.counted + 1
    end
end)
ns:On("PLAYER_LEAVE_COMBAT", function() SW.last = nil; SW.Paint(nil) end)
ns:On("PLAYER_REGEN_ENABLED", function() SW.last = nil; SW.Paint(nil) end)

local ticker = CreateFrame("Frame")
ns.perf.SetOnUpdate(ticker, function()
    if not SW.last then return end
    local okS, swinging = pcall(function() return A.Swinging() end)
    if not (okS and swinging) then SW.Paint(nil) return end
    SW.Paint(SW.Progress(SW.last, SW.Speed(), GetTime(), SW.from == "counted"))
end, function() return SW.last and SW.EVERY or math.huge end)   -- (you aren't swinging: nothing to draw)

function SW.Lines()
    local n = 0
    for _ in pairs(lines) do n = n + 1 end
    local allowed = A and A.CombatLogAllowed and A.CombatLogAllowed() or false
    return { string.format("swing timer: %s on %d faces; source %s (combat log %s); swings seen %d, attacks started %d; speed %s",
        SW.On() and "on" or "off", n, tostring(SW.from or "none yet"), allowed and "readable" or "not readable",
        SW.seen, SW.counted, tostring(SW.Speed())) }
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "combat",
        window = "buttons", part = "fight", label = "Swing timer on every press",
        note = "(a thin line along the top of each, filling until your next swing)",
        tip = "While you auto-attack in a fight, a thin line along the top of every Flow button and small icon fills until your weapon's next swing, so you can time a spell that waits for it. Untick: no line.",
        get = function() return SW.On() end,
        set = function(on)
            ns.db.rotation = ns.db.rotation or {}
            ns.db.rotation.swingEdge = on and true or false
            if not on then SW.Paint(nil) end
        end,
    })
end
