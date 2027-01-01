-------------------------------------------------------------------------------
-- Flow - Rotation/PetSend.lua
-- Your pet goes as you start to cast (0.35.983). Not checked in game yet.
--
-- "I also need to get my imp to where it starts attacking as soon as I start to
-- cast ... almost like a macro ... otherwise I cast and we have to wait for that
-- entire cast time, then it goes off, then my imp starts to cast, and I'm losing
-- a lot of DPS on that first hit."
--
-- What one press can do here. A press of a Flow key is one click of a secure
-- button, and that button casts one spell (type "spell": this client ignores
-- macro-type secure buttons). Flow can't send a pet itself: the game keeps that
-- for a key press of yours (calling it from an add-on is a blocked action, so
-- Flow never does). A key has one binding, so a second secure button on the same
-- key isn't possible either. What the game does have is its own macros: a key
-- may be bound to one (Flow Look's key already is: Nav/Look.lua), and a macro may
-- send the pet and cast a spell in the one press:
--     /petattack
--     /cast Shadow Bolt
-- So, with the setting on and a pet out, button 1's plain key is bound to a macro
-- of this character's ("Flow Pet") for the spell the key holds, instead of to a
-- click of Flow's button; the icon, the lock at the pull and every other press
-- are as they were. Only the key itself: Shift, Ctrl and Alt presses and the
-- other buttons click their buttons, and don't send the pet. The macro is
-- written out of a fight only (the game allows it only then), ahead of the pull:
-- at the pull the key takes it only if it's already for that spell.
--
-- Off by default: nobody has run it in the game. Whether this client's macros
-- know /petattack isn't known from here. So Flow also measures: each pull with a
-- pet out, how long after your first cast began the pet began (its own attack or
-- cast, or its first target), kept for the diagnostics ("pet") with the pet bar
-- as the game reads it. When the pet keeps starting only after your spell lands,
-- the advice list says so once, with this setting and the pet's own stance as
-- the two ways out.
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local A = ns.api
local PS = {}
ns.petSend = PS

PS.MACRO = "Flow Pet"
PS.ICON = "INV_Misc_QuestionMark"
PS.KEEP = 12       -- pulls kept
PS.LATE_OF = 5     -- the advice looks at this many of the latest
PS.LATE_MIN = 3    -- and speaks when this many were late
PS.SLACK = 0.3     -- seconds: the pet starting this long before your cast ends still counts as late

ns:PerCharacter("petSend")   -- (the pulls measured are this character's; the setting is shared)

local function store()
    if not ns.db then return { log = {} } end
    if type(ns.db.petSend) ~= "table" then ns.db.petSend = {} end
    if type(ns.db.petSend.log) ~= "table" then ns.db.petSend.log = {} end
    return ns.db.petSend
end
PS._Store = store   -- (tests)
function PS.On() return ns.db ~= nil and ns.db.petSendOn == true end

-- Pure: the macro's lines for a spell.
function PS.Body(spell)
    if type(spell) ~= "string" or spell == "" then return nil end
    return "/petattack\n/cast " .. spell
end
-- Pure: is this step one the pet should go with? A spell on your target that hurts it.
function PS.Fits(s)
    if type(s) ~= "table" or not s.spell or s.item then return false end
    if s.type and s.type ~= "spell" then return false end
    if s.kind == "heal" or s.kind == "buff" or s.kind == "emergency" then return false end
    if s.unit and s.unit ~= "target" then return false end
    return (s.kind == "damage" or s.target == true or s.fightOrder == true) and true or false
end
-- Pure: the key's command. on: the setting; pet: one is out; ready: the spell the macro is written for.
function PS.CommandFor(s, on, pet, ready)
    if not (on and pet and PS.Fits(s)) then return nil end
    if ready ~= s.spell then return nil end
    return "MACRO " .. PS.MACRO
end

function PS.HasPet()
    if not (UnitExists and UnitExists("pet")) then return false end
    local ok, dead = pcall(function() return A.Safe(UnitIsDead("pet")) end)
    return not (ok and dead == true)
end

-- Makes the macro or rewrites it for a spell. Out of a fight only. -> true while it's for that spell.
function PS.Ensure(spell)
    local body = PS.Body(spell)
    if not body then return false end
    if PS.ready == spell then return true end
    if InCombatLockdown() then return false end
    if not (CreateMacro and EditMacro and GetMacroIndexByName) then PS.error = "this client can't make macros"; return false end
    local okI, idx = pcall(GetMacroIndexByName, PS.MACRO)
    idx = okI and tonumber(idx) or 0
    local ok, err
    if idx > 0 then ok, err = pcall(EditMacro, idx, PS.MACRO, PS.ICON, body)
    else
        ok, err = pcall(CreateMacro, PS.MACRO, PS.ICON, body, true)
        if ok and not err then ok, err = false, "your character's macros are full" end
    end
    PS.ready = ok and spell or nil
    PS.error = (not ok) and tostring(err) or nil
    PS.written = (PS.written or 0) + (ok and 1 or 0)
    return ok and true or false
end

-- Cast.lua asks for the key's command for the step it holds. Never writes the macro (the pull asks too).
function PS.Command(s)
    return PS.CommandFor(s, PS.On(), PS.On() and PS.HasPet(), PS.ready)
end

-- Out of a fight: the macro kept ready for what the key holds now, else for what the pull would lock
-- it to; then the key's binding follows.
function PS.Prepare()
    if InCombatLockdown() or not PS.On() then return false end
    if not PS.HasPet() then return false end
    local C = ns.cast
    local s = C and C.lastStep
    local spell = PS.Fits(s) and s.spell or nil
    if not spell and ns.fightOrder and ns.fightOrder.Now then
        local ok, _, lock = pcall(ns.fightOrder.Now)
        spell = ok and lock or nil
    end
    if not spell then return false end
    local was = PS.ready
    local ok = PS.Ensure(spell)
    if C and C.RefreshKeyCommand and (was ~= PS.ready or PS.dirty) then
        PS.dirty = nil
        pcall(C.RefreshKeyCommand)
    end
    return ok
end

local ticker = CreateFrame("Frame")
local acc = 0
ns.perf.SetOnUpdate(ticker, function(_, dt)
    acc = acc + dt
    if acc < 0.5 then return end
    acc = 0
    if PS.On() then pcall(PS.Prepare) end
end, 0.1)
ns:On("PLAYER_TARGET_CHANGED", function() acc = 0.4 end)
ns:On("UNIT_PET", function(unit) if unit == "player" then PS.dirty = true; acc = 0.4 end end)

function PS.Set(on)
    ns.db.petSendOn = on and true or nil
    PS.dirty = true
    if not InCombatLockdown() then
        pcall(PS.Prepare)
        local C = ns.cast
        if C and C.RefreshKeyCommand then pcall(C.RefreshKeyCommand) end
    end
end

-------------------------------------------------------------------------------
-- How late the pet is (measured, whatever the setting)
-------------------------------------------------------------------------------
-- Pure: one pull. start: when your first cast began; land: when it went off; pet: when the pet began
-- (nil: it never did before the fight ended). -> { gap, cast, late }
function PS.Judge(start, land, pet)
    if not start then return nil end
    local cast = land and math.max(0, land - start) or nil
    local gap = pet and (pet - start) or nil
    local late
    if gap == nil then late = true
    elseif cast and cast >= 1 then late = gap >= cast - PS.SLACK
    else late = gap > 1.5 end   -- (an instant opener: later than a global cooldown)
    return { gap = gap, cast = cast, late = late and true or false }
end
-- Pure: "late" when the pet kept starting after your spell landed; "ok"; nil: too few pulls to say.
function PS.Verdict(log)
    local n, late = 0, 0
    for i = #(log or {}), 1, -1 do
        if n >= PS.LATE_OF then break end
        n = n + 1
        if log[i].late then late = late + 1 end
    end
    if n < PS.LATE_MIN then return nil, late, n end
    return (late >= PS.LATE_MIN) and "late" or "ok", late, n
end

local pull   -- { start, land, pet }
local function petBegan()
    if pull and pull.start and not pull.pet then pull.pet = GetTime() end
end
local function close()
    if not (pull and pull.start) then pull = nil return end
    local j = PS.Judge(pull.start, pull.land, pull.pet)
    pull = nil
    if not j then return end
    j.at = date("%H:%M:%S")
    j.sent = PS.sentThisPull and true or nil
    local log = store().log
    if type(log) ~= "table" then return end
    log[#log + 1] = j
    while #log > PS.KEEP do table.remove(log, 1) end
end
local function playerCast(landed)
    if not PS.HasPet() then return end
    if not pull then
        -- (A pull begins with your first cast at an enemy, out of a fight or in its first moments.)
        if landed or not (ns.fightOrder and ns.fightOrder.Enemy and ns.fightOrder.Enemy()) then return end
        pull = { start = GetTime() }
        local C = ns.cast
        PS.sentThisPull = C and C.KeyCommand and tostring(C:KeyCommand() or ""):find("^MACRO ") ~= nil
        local okT, has = pcall(function() return UnitExists("pettarget") end)
        if okT and has then pull.pet = pull.start end   -- (already on something)
    elseif landed and not pull.land then
        pull.land = GetTime()
    end
end
ns:On("UNIT_SPELLCAST_START", function(unit)
    if unit == "player" then playerCast(false) elseif unit == "pet" then petBegan() end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit)
    if unit == "player" then
        if not pull then playerCast(false) end   -- (an instant: no start event)
        playerCast(true)
    elseif unit == "pet" then petBegan() end
end)
ns:On("UNIT_TARGET", function(unit)
    if unit ~= "pet" then return end
    local ok, has = pcall(function() return UnitExists("pettarget") end)
    if ok and has then petBegan() end
end)
ns:On("PET_ATTACK_START", function() petBegan() end)
ns:On("PLAYER_REGEN_ENABLED", function() close() end)
-- (A cast that never became a fight: forgotten at the next target.)
ns:On("PLAYER_TARGET_CHANGED", function() if pull and not InCombatLockdown() then pull = nil end end)

-------------------------------------------------------------------------------
-- The advice list, the diagnostics, the setting
-------------------------------------------------------------------------------
PS.LABEL = "Send my pet as I press button 1's key (" .. (E.UNTESTED or "not checked in game yet") .. ")"

-- Pure: the advice, or nil. verdict: PS.Verdict; on: the setting.
function PS.Advice(verdict, late, n, on)
    if verdict ~= "late" or on then return nil end
    return { importance = 55,
        text = string.format("Your pet started after your first spell landed in %d of your last %d pulls. Flow can send it as you press button 1's key: tick \"%s\" (click here). "
            .. "Or set the pet to attack by itself on its own bar.", late, n, PS.LABEL),
        improves = { "DPS" },
        open = function() PS.Set(true); ns:Print("On: button 1's key sends your pet as it casts. It hasn't been checked in game yet: untick it in Flow HUD (/flow hud), Buttons, with Fight, if the key stops casting.") end,
        openLabel = "Turn it on" }
end
ns:Register("advisor", "petSend", {
    check = function()
        if not PS.HasPet() then return nil end
        local verdict, late, n = PS.Verdict(store().log)
        local a = PS.Advice(verdict, late, n, PS.On())
        return a and { a } or nil
    end,
})

function PS.Lines()
    local out = {}
    local C = ns.cast
    out[#out + 1] = string.format("send the pet with button 1's key: %s (not checked in game yet); pet out: %s", PS.On() and "on" or "off", tostring(PS.HasPet()))
    out[#out + 1] = string.format("  the macro \"%s\": written for %s, %d time(s) this session%s; the key's command now: %s", PS.MACRO, tostring(PS.ready or "nothing"),
        PS.written or 0, PS.error and ("; last error: " .. tostring(PS.error)) or "", tostring(C and C.KeyCommand and C:KeyCommand() or "none (it clicks Flow's button)"))
    local names = {}
    for _, n in ipairs({ "PetAttack", "CastPetAction", "GetPetActionInfo", "CreateMacro", "EditMacro", "SetOverrideBindingMacro", "SecureHandlerWrapScript" }) do
        names[#names + 1] = n .. " " .. (_G[n] and "yes" or "no")
    end
    out[#out + 1] = "  this client has: " .. table.concat(names, ", ")
    -- The pet's bar as the game reads it (names only: which slot is Attack, which stance is on).
    if GetPetActionInfo and PS.HasPet() then
        local parts = {}
        for i = 1, 10 do
            local ok, name, _, isToken, isActive, _, autoOn = pcall(GetPetActionInfo, i)
            name = ok and A.Safe(name) or nil
            if name then
                parts[#parts + 1] = string.format("%d %s%s%s", i, tostring(A.Safe(isToken) and _G[name] or name), A.Safe(isActive) and " (on)" or "", A.Safe(autoOn) and " (autocast)" or "")
            end
        end
        out[#out + 1] = "  pet bar: " .. (#parts > 0 and table.concat(parts, ", ") or "nothing read")
    end
    local log = store().log or {}
    local verdict, late, n = PS.Verdict(log)
    out[#out + 1] = string.format("  pulls measured: %d kept; of the last %d, the pet began after your spell landed in %d: %s", #log, n or 0, late or 0, tostring(verdict or "too few to say"))
    for i = math.max(1, #log - 5), #log do
        local j = log[i]
        out[#out + 1] = string.format("    %s your cast %s, the pet began %s%s%s", tostring(j.at), j.cast and string.format("%.1f s", j.cast) or "didn't land",
            j.gap and string.format("%.1f s after it started", j.gap) or "never", j.late and " (late)" or "", j.sent and " [key sent the pet]" or "")
    end
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "fight", short = "Send my pet as I press button 1's key", label = PS.LABEL,
        tip = "With a pet out, button 1's own key (not its Shift, Ctrl or Alt presses) runs a macro of the game's that sends your pet at your target and casts the key's spell in the one press, "
            .. "so the pet starts as your cast does. Flow keeps the macro (\"Flow Pet\", this character's) written for the key's spell. Nobody has tried it in the game yet: "
            .. "if the key stops casting with it on, untick it.",
        synonyms = { "pet", "imp", "petattack", "pet attack", "hunter", "warlock" },
        get = function() return PS.On() end,
        set = function(on) PS.Set(on) end }
end
