-------------------------------------------------------------------------------
-- Flow - Modules/Rotation/KeyStays.lua
-- Button 1 stays on the screen while there's something to fight (26.53.100).
--
-- "I clicked the auto attack to turn it off and it just disappeared." In Travel Form with an enemy targeted Flow had one
-- thing to suggest, Attack; once auto attack was on, nothing was left, and the button went with all that belongs to it: the
-- badge, and the badge's own button, so there was nothing to click a second time. No druid's matter: whenever no rule of a
-- class has an answer (no mana, no spell known yet, a form without a list, a key left empty at the pull) the same
-- happened. So: with an enemy targeted, auto attack on, or a fight going on, button 1 stays, whatever your class, form or
-- mount, and shows only what a press really does:
--
--   out of a fight   the spell the pull would put on the key; and the key is set to it, so the press casts it
--   a form with no spell list (Travel Form: FormsNoList.lua keeps the key empty there)
--                    the form's own picture, grey, and "Leave Travel Form to cast"
--   in a fight       what the key was given at the pull; given nothing: grey, and it says so
--
-- Hidden by your own choice it stays hidden (Reveal.lua, the rotation helper off): Display.lua asks here only after those.
-------------------------------------------------------------------------------

local _, ns = ...
local E, A = ns.rotation, ns.api
local KS = {}
ns.keyStays = KS

-- Pure: is there something to fight? o: { enemy, swinging, fight, away (dead, or on a flight) }
function KS.Wanted(o)
    return not o.away and (o.enemy or o.swinging or o.fight) and true or false
end

-- Pure: what button 1 shows with nothing suggested, and whether its key is set to it (true), or has it already or does
-- nothing (false). o: { fight, opener = the pull's spell, bare = the name of a form that keeps the key empty, start (the
-- game has Start Attack), startKey (it's on the key in this fight), attack = your Attack's name, formIcon, attackIcon }
function KS.Of(o)
    if o.fight and o.startKey then
        return { spell = o.attack, kind = "held", stays = true, reason = "Your key turns auto attack on, never off." }, false
    end
    if o.bare and (o.fight or not o.opener) then
        return { icon = o.formIcon, kind = "held", stays = true, label = "Leave " .. o.bare .. " to cast",
                 reason = "Your key does nothing in " .. o.bare .. ": your spells would take you out of it. Leave it and they're back." }, false
    end
    if o.fight then
        return { icon = o.attackIcon, kind = "held", stays = true, label = "No spell on your key",
                 reason = "Your key was given nothing at the pull, and it can't change until the fight is over." }, false
    end
    if o.opener then
        return { spell = o.opener, kind = "damage", unit = "target", stays = true, reason = "What your key opens the fight with." }, true
    end
    if o.start and o.attack then
        return { spell = o.attack, kind = "damage", stays = true, reason = "Your key turns auto attack on, never off." }, true
    end
    return { icon = o.attackIcon, kind = "held", stays = true, label = "No spell to cast yet",
             reason = "Flow knows no spell of yours to open a fight with." }, false
end

-- The key's lock in this fight, when it's empty of spells: "start" (the game's Start Attack), "none", or nil (it holds one).
function KS.Lock()
    local C = ns.cast
    if not C or C:Held() then return nil end
    if C:KeyCommand() == "STARTATTACK" then return "start" end
    return C.lastStep == nil and "none" or nil
end

local function yes(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and E.Yes(v, false) or false
end
function KS.Attack() return (E:Knows("Auto Attack") and "Auto Attack") or (E:Knows("Attack") and "Attack") or nil end
-- Now. step: what's suggested (nil: nothing). -> what to show instead, whether the key is to be set to it; nil: nothing to add.
function KS.Now(step, fight)
    local lock
    if fight then
        lock = KS.Lock()
        if not lock then return nil end   -- (the key holds a spell: that's shown, Display.lua ns.KeyView)
    elseif step then return nil end
    local enemy = ns.fightOrder.Enemy()
    if not KS.Wanted({ enemy = enemy, swinging = A.Swinging(), fight = fight, away = yes(UnitIsDeadOrGhost, "player") or yes(UnitOnTaxi, "player") }) then return nil end
    local PV = ns.buttonPreview
    local opener = not fight and PV.TargetStep() or nil
    local form, bare = ns.formsNoList.Now()
    local attack = KS.Attack()
    local _, attackIcon = A.SpellInfo(attack or "Attack")
    local formIcon
    if bare then formIcon = select(2, A.SpellInfo(form)) end
    return KS.Of({ fight = fight, opener = opener and opener.spell, bare = bare and form or nil, start = ns.cast.HasStartAttack(),
                   startKey = lock == "start", attack = attack, formIcon = formIcon or attackIcon, attackIcon = attackIcon })
end
