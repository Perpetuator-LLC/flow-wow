-------------------------------------------------------------------------------
-- Flow - Rotation/TankHeal.lua
-- (26.53.30) You tank and your group has a healer: your heals are theirs to cast, your key's advice stays on tanking.
--
-- Razorfen Downs, 28 Dec 2026, a druid in Dire Bear Form with a druid healer in the group: 13 seconds of one fight Flow
-- said "Regrowth", 26 looks of 26. Casting it ends the form with the enemies on you. "When you're in Bear Form and your
-- group has a healer, should Flow stop suggesting self-heals?" "Yes, fix it."
--
-- In a fight, while you hold the enemies and a healer of your group is alive, online and near, Flow doesn't suggest a heal
-- of yours that costs you the tanking: one that takes you out of your form, or one with a cast time (every hit pushes it
-- back, and you do nothing to the enemies meanwhile). What's instant and leaves you as you are is suggested as before: a
-- paladin's Word of Glory, your healthstone or potion. Your heals stay on their buttons and keys: this is only what Flow
-- names as the next thing to press.
--
-- One answer for every class: the engine puts the healer in its look at the fight (ctx.healer, E:Context) and every place
-- that suggests a heal goes by it. A class that tanks only in a form says which in its rotation (tankForms).
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api

local TH = {}
ns.tankHeal = TH

-- Pure: do you hold the enemies? o: { kind (E.UnitKind's), class, forms (the rotation's tankForms: { [form] = true }, nil:
-- you tank in any), form (the one you're in), fury (Righteous Fury is up), assigned (your role in the group), role (the one
-- Flow plays you as) }. Flow's own role counts only where the group gave you none: a tank by talents who joined to deal
-- damage isn't holding anything.
function TH.Tank(o)
    if o.kind == "healer" then return false end
    if o.forms then return o.forms[o.form or ""] == true end
    if ns.plateThreat.Holds(o.kind, o.class, o.form, o.fury) then return true end
    return (o.assigned or "NONE") == "NONE" and o.role == "tank"
end

-- Pure: the healer who has you, or nil. units: E.GroupUnits' (alive, online and near already). Only someone whose role in
-- the group is healer (E.UnitKind): a druid, priest, shaman or paladin without a role may be there to deal damage.
function TH.Covers(tank, units)
    if not tank then return nil end
    for _, u in ipairs(units or {}) do if u.kind == "healer" then return u end end
    return nil
end

-- Pure: does this heal cost you the tanking? drops: it ends your form; castMs: its cast time (nil or 0: instant).
function TH.Costs(drops, castMs) return drops == true or (tonumber(castMs) or 0) > 0 end

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------
TH.SECS = 0.5     -- how long an answer is good for (the group and your form are read ten times a second otherwise)
TH.now = nil      -- { at, healer, costs = { [spell] = bool }, def, kept }
TH.said = nil     -- this fight: a heal was held back (once in the log)
TH.last = nil     -- the last one held back, in words (diagnostics)
function TH.Forget() TH.now = nil end

function TH.Me(def)
    local E = ns.rotation
    local _, class = UnitClass("player")
    class = A.Safe(class)
    local assigned = A.Safe(UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")) or "NONE"
    return { class = class, assigned = assigned, kind = E.UnitKind(class, assigned, A.Safe(UnitPowerType("player"))),
             forms = def.tankForms, form = A.Form(), role = ns.LevelingRole and ns:LevelingRole() or nil,
             fury = class == "PALADIN" and (A.Buff("player", ns.plateThreat.IsFury)) and true or false }
end
-- The healer who has you while you tank, or nil. (In a fight or not: E:Context asks only in one.)
function TH.Healer(def)
    if type(def) ~= "table" or not def.heals or #def.heals == 0 then return nil end
    local now, n = GetTime(), TH.now
    if n and n.of == def and now >= n.at and now - n.at < TH.SECS then return n.healer end
    n = { at = now, of = def, costs = {} }
    TH.now = n
    local ok, tank = pcall(function() return TH.Tank(TH.Me(def)) end)
    if ok and tank then n.healer = TH.Covers(true, ns.rotation.GroupUnits()) end
    return n.healer
end

-- Does this heal cost you the tanking now? shift: its rule says it leaves the form. An emergency heal of your own (Lay on
-- Hands, Frenzied Regeneration: the emergencyHeal registry) never does.
function TH.Holds(spell, shift)
    if type(spell) ~= "string" or ns:Get("emergencyHeal", spell) then return false end
    if shift then return true end
    local costs = TH.now and TH.now.costs or {}
    if costs[spell] == nil then
        local FS = ns.formSpells
        local okD, drops = pcall(FS.Drops, { spell = spell, kind = "heal" })
        local okC, _, _, ms = pcall(A.SpellInfo, spell)
        costs[spell] = TH.Costs(okD and drops, okC and A.Safe(ms) or nil)
    end
    return costs[spell]
end
-- Is this suggestion a heal that isn't to be made? (early and not a heal: War Stomp, so that your cast heal isn't cut off.)
function TH.IsHeld(s)
    if type(s) ~= "table" or not s.spell then return false end
    if s.kind == "heal" or s.kind == "emergency" then return TH.Holds(s.spell, s.shift) end
    return s.early == true
end

-- Your rotation with only the heals that keep you tanking, for the engine's heal steps.
function TH.Kept(def)
    local n = TH.now
    if n and n.of == def and n.kept then return n.kept end
    local out = { heals = {}, hots = {}, lingers = {} }
    for _, field in ipairs({ "heals", "hots" }) do
        for _, spell in ipairs(def[field] or {}) do
            if not TH.Holds(spell) then out[field][#out[field] + 1] = spell end
        end
    end
    for spell, secs in pairs(def.lingers or {}) do if not TH.Holds(spell) then out.lingers[spell] = secs end end
    setmetatable(out, { __index = def })
    if n and n.of == def then n.kept = out end
    return out
end

-- Pure: who has you, in words, never a name.
function TH.Who(u)
    return string.format("a healer of your group is near (%s, by their role in the group)", tostring(u and u.class or "class hidden"):lower())
end
-- A heal was held back: once a fight in the log, for a look at it afterwards.
function TH.Note(ctx, spell)
    if TH.said then return end
    local E = ns.rotation
    local form = A.Form()
    TH.said = true
    TH.last = string.format("%s, %s at Flow's estimate %.0f", tostring(spell), date("%H:%M:%S"), E.hurt or 0)
    ns:Log("heal", string.format("held back %s: you're tanking%s and %s; hurt %.0f%s", tostring(spell), form and (" in " .. form) or "",
        TH.Who(ctx and ctx.healer), E.hurt or 0, (ctx and ctx.lowHealth) and ", the low-health warning is on" or ""))
end

-- At the pull (Cast.lua): the suggestion the key is locked by. One to heal up "before you pull" isn't kept on it for a
-- fight you tank with a healer there. A class with a pullLock leaves heals out itself; another gets its first attack.
function TH.AtPull(s)
    if type(s) ~= "table" or (s.kind ~= "heal" and s.kind ~= "emergency") then return s end
    local E = ns.rotation
    local def = E:Definition()
    if not (TH.Healer(def) and TH.IsHeld(s)) then return s end
    if def.pullLock then return nil end
    for _, spell in ipairs(ns.queue.Attacks(def)) do
        if E:Knows(spell) then return { spell = spell, kind = "damage" } end
    end
    return nil
end

-- For the diagnostics (/flow rot why): are your heals held back, and why or why not? nil: your class has none.
-- Pure: tank (you hold them), healer (TH.Covers'), units (E.GroupUnits'), last (TH.last).
function TH.Words(tank, healer, units, last)
    local out
    if not tank then out = "suggested as usual (you're not tanking)"
    elseif healer then out = "in a fight Flow doesn't suggest one that ends your form or has a cast time: you're tanking and " .. TH.Who(healer)
    else
        local seen = {}
        for _, u in ipairs(units or {}) do seen[#seen + 1] = string.format("%s %s", tostring(u.class or "class hidden"):lower(), tostring(u.kind)) end
        out = "suggested as usual: you're tanking, but nobody near, alive and online has the healer role"
            .. (#seen > 0 and (" (Flow sees: " .. table.concat(seen, ", ") .. ")") or "")
    end
    return "Heals on yourself: " .. out .. (last and ("; last held back: " .. last) or "")
end
function TH.Why(def)
    if type(def) ~= "table" or not def.heals or #def.heals == 0 then return nil end
    local ok, tank = pcall(function() return TH.Tank(TH.Me(def)) end)
    tank = ok and tank or false
    local units = tank and ns.rotation.GroupUnits() or {}
    return TH.Words(tank, TH.Covers(tank, units), units, TH.last)
end

ns:On("UPDATE_SHAPESHIFT_FORM", TH.Forget)
ns:On("GROUP_ROSTER_UPDATE", TH.Forget)
ns:On("PLAYER_REGEN_DISABLED", function() TH.now, TH.said = nil, nil end)

-- (A self-test starts with nothing read and nothing said, and yours is back after it: TestAside.lua.)
ns:Register("testAside", "tank heal", { of = function() return TH end, none = { "now", "said", "last" } })
