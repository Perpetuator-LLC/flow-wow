-------------------------------------------------------------------------------
-- Flow - Rotation/AfterFight.lua
-- (0.35.877) Your buttons stay up for a while after a fight, and for as long as you go on healing.
--
-- "After a fight the buttons disappear, even while I'm casting heals on myself. Keep them up for 5 to
-- 10 seconds after combat. Each heal (or bandage) restarts that timer, counting from when the heal
-- lands, so I can heal several times in a row."
--
-- Out of a fight a button with nothing due goes away (ExtraButton.lua X.Wanted, BuffButton.lua, Cast.lua).
-- Where the game hides your health, Flow can't tell you're hurt, so the heal button went the moment the
-- fight ended. Now, when a fight ends every button you have stays up for AF.SECS seconds, its small icons
-- too, the same way they're up while you hold a modifier (ButtonPreview.lua: PV.Step is told the buttons
-- are wanted). A heal of yours (your class's heals, any spell whose role is a heal, a bandage, a healing
-- potion) keeps them up while you cast it and starts the AF.SECS again when it lands (a cast: when it
-- finishes; a bandage: when its channel ends; one cut short: then). A heal cast at any other time brings
-- nothing up: only one after a fight, while they're still up. The usual short fade (PV.LINGER) follows.
--
-- "Keep the buttons up after a fight while you heal" (Easy keys; Flow Buttons, Heal's options)
-- turns it off. Nothing secure is touched here: ButtonPreview shows the buttons, out of a fight only.
-------------------------------------------------------------------------------

local _, ns = ...
local AF = {}
ns.afterFight = AF

AF.SECS = 7        -- after the fight, and after each heal lands (then PV.LINGER's fade: about 10 s in all)
AF.MAX_CAST = 15   -- a cast or channel counts as going on at most this long (a stop the game never sent)
AF.untilT = nil    -- game time they stay up till (nil: not after a fight)
AF.castFrom = nil  -- when the heal being cast now began (nil: none)
AF.channel = false -- that heal is a channel (a bandage): it lands when it ends, not when it starts
AF.Now = function() return GetTime() end   -- (a self-test steps Flow's own clock, never the game's)

function AF.On() return not (ns.db and ns.db.buttonsAfterFight == false) end

-- Pure: are the buttons up at now? untilT: till when; castFrom: a heal being cast since (nil: none).
function AF.UpAt(untilT, castFrom, now)
    if castFrom and now - castFrom < AF.MAX_CAST then return true end
    return untilT ~= nil and now < untilT
end
-- Are they up now (the setting on, out of a fight)?
function AF.Up()
    if not AF.On() or InCombatLockdown() then return false end
    return AF.UpAt(AF.untilT, AF.castFrom, AF.Now())
end

-- The fight ended: up for AF.SECS.
function AF.FightEnded(now)
    now = now or AF.Now()
    AF.untilT, AF.castFrom, AF.channel = now + AF.SECS, nil, false
end
-- A heal began: up while it's cast, if they're up now.
function AF.Began(now, channel)
    now = now or AF.Now()
    if not AF.UpAt(AF.untilT, AF.castFrom, now) then return false end
    AF.castFrom, AF.channel = now, channel and true or false
    return true
end
-- A heal landed (or was cut short): AF.SECS again from now, if they're up.
function AF.Landed(now)
    now = now or AF.Now()
    local up = AF.UpAt(AF.untilT, AF.castFrom, now)
    AF.castFrom, AF.channel = nil, false
    if up then AF.untilT = now + AF.SECS end
    return up
end

-- (0.35.948) A press of buttons 2 to 4 while they're up after a fight (any heal, cure, buff, food or drink,
-- whether or not it lands): AF.SECS again from now, so they stay while you keep using them. It was only a
-- heal that landed. (A press at any other time keeps just that button: ButtonsStay.lua.)
function AF.Pressed(now)
    now = now or AF.Now()
    if not AF.UpAt(AF.untilT, AF.castFrom, now) then return false end
    AF.untilT = math.max(AF.untilT or 0, now + AF.SECS)
    return true
end

-- Pure: is this spell a heal for the timer? spell: its name; def: your class's (heals, hots); role:
-- ns.spellRoles' word for it. A bandage is First Aid's channel (or the bandage's own name); a potion's
-- spell is "Healing Potion" and its like.
function AF.IsHeal(spell, def, role)
    if type(spell) ~= "string" then return false end
    if role == "heal" then return true end
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do
            if (type(v) == "table" and (v.spell or v[1]) or v) == spell then return true end
        end
    end
    if spell == "First Aid" or spell:find("Bandage", 1, true) or spell:find("Healing Potion", 1, true) then return true end
    return false
end
local function healOf(spellID)
    local A, E = ns.api, ns.rotation
    local okN, name = pcall(function() return A and A.SpellInfo and A.SpellInfo(spellID) end)
    name = okN and name or nil
    if type(name) ~= "string" then return nil end
    local def = E and E.Definition and E:Definition()
    local role = ns.spellRoles and ns.spellRoles.Of and ns.spellRoles.Of(name) or nil
    return AF.IsHeal(name, def, role) and name or nil
end

ns:On("PLAYER_REGEN_ENABLED", function() if AF.On() then AF.FightEnded() end end)
ns:On("PLAYER_REGEN_DISABLED", function() AF.untilT, AF.castFrom, AF.channel = nil, nil, false end)
local function mine(unit) return unit == "player" end
ns:On("UNIT_SPELLCAST_START", function(unit, _, id)
    if mine(unit) and AF.untilT and healOf(id) then AF.Began() end
end)
ns:On("UNIT_SPELLCAST_CHANNEL_START", function(unit, _, id)
    if mine(unit) and AF.untilT and healOf(id) then AF.Began(nil, true) end
end)
-- (A channel's "succeeded" comes as it starts: it lands at its end.)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
    if mine(unit) and AF.untilT and not AF.channel and healOf(id) then AF.Landed() end
end)
ns:On("UNIT_SPELLCAST_CHANNEL_STOP", function(unit)
    if mine(unit) and AF.castFrom and AF.channel then AF.Landed() end
end)
for _, ev in ipairs({ "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
    ns:On(ev, function(unit) if mine(unit) and AF.castFrom and not AF.channel then AF.Landed() end end)
end

-- /flow buttons and the diagnostics.
function AF.Line()
    local now = AF.Now()
    return string.format("buttons after a fight: %s, %d s after it, after each heal lands and after each press of buttons 2 to 4; up now: %s%s",
        AF.On() and "kept up" or "off", AF.SECS, tostring(AF.Up()),
        AF.untilT and string.format(" (till %.0f s from now%s)", AF.untilT - now, AF.castFrom and ", a heal being cast" or "") or "")
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "heal", short = "Buttons stay after a fight while you heal",
        label = "Keep the buttons up after a fight while you heal",
        tip = "When a fight ends, every Flow button stays up for a few seconds, with its small icons, even one with nothing to do. "
            .. "Each heal or bandage you cast keeps them up, and they stay a few seconds more from when it lands, so you can heal several times in a row. "
            .. "So does each press of buttons 2 to 4 (a cure, a buff, food, a drink); and a button you press at any other time stays as long.",
        get = function() return AF.On() end,
        set = function(on)
            ns.db.buttonsAfterFight = on and true or false
            if not on then AF.untilT, AF.castFrom = nil, nil end
        end }
end
