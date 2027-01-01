-------------------------------------------------------------------------------
-- Flow - UI/NameTone.lua
-- (26.53.260) The colour of a name says whose side somebody is on: hostile red, neutral yellow, friendly green, a player who isn't
-- flagged blue, just as the game colours names. One source for nameplates and unit frames (ns.nameTone, NT).
--
-- The game's own word first: UnitSelectionColor, which this client answers for every unit, in a fight too (its API notes list nothing of
-- it as hidden). If it can't be had, or is hidden, Flow works it out from its reaction to you, who may attack whom and the PvP flag.
-- What the game gives is strong (pure blue can't be read on a dark ground), so a name has it half way to white.
--
--   NT.For(unit, class)   -> the colour { r, g, b }, always the same table for the same colour, or nil: white. class: a player's, for "Class"
--   NT.Choice()           what you chose: NT.CHOICES ("Name's colour"; saved with the bars' style, UI/Style.lua)
-- Ask again at UNIT_FACTION and UNIT_FLAGS of that unit, and for everybody at your own UNIT_FACTION.
-------------------------------------------------------------------------------

local _, ns = ...
local NT = {}
ns.nameTone = NT
local function safe(v) return ns.api.Safe(v) end         -- (Compat.lua loads later)

NT.CHOICES = {
    { key = "game", label = "As the game's", tip = "Whose side they're on: red for an enemy, yellow for neutral, green for friendly, blue for a player who isn't flagged for PvP." },
    { key = "class", label = "Class", tip = "Players in their class's colour, everybody else as the game's." },
    { key = "white", label = "White", tip = "Every name white." },
}
function NT.Choice() return ns.style.Of(NT.CHOICES, ns.db and ns.db.bars and ns.db.bars.names).key end

NT.RED, NT.YELLOW, NT.GREEN, NT.BLUE, NT.GREY = { 1, 0, 0 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 0, 1 }, { 0.5, 0.5, 0.5 }
-- Half way to white. The same table each time, so that whoever draws can tell that nothing changed.
local soft = {}
function NT.Soft(r, g, b)
    local key = math.floor(r * 20 + 0.5) * 441 + math.floor(g * 20 + 0.5) * 21 + math.floor(b * 20 + 0.5)
    local c = soft[key]
    if not c then c = { 0.5 + r / 2, 0.5 + g / 2, 0.5 + b / 2 }; soft[key] = c end
    return c
end

-- Pure: the same by Flow's own rule. k: { player, feels (1 to 8), attack (you can attack it), attacks (it can attack you), pvp, angry (it fights you) }
function NT.Guess(k)
    if k.player then
        if k.attack then return k.attacks == false and NT.YELLOW or NT.RED end
        return k.pvp and NT.GREEN or NT.BLUE
    end
    local feels = k.feels or k.attack and 2 or 4
    if feels >= 5 then return NT.GREEN end
    return (feels <= 3 or k.angry) and NT.RED or NT.YELLOW
end

-- The game's calls, by themselves (a test stands in for these two).
function NT.Game(unit)
    if not UnitSelectionColor then return nil end
    local ok, r, g, b = pcall(UnitSelectionColor, unit)
    if not ok then return nil end
    return safe(r), safe(g), safe(b)
end
local function yes(v) return ns.rotation.Yes(v, nil) end
function NT.Facts(unit)
    local player = yes(UnitIsPlayer(unit)) or false
    local k = { player = player, feels = tonumber(safe(UnitReaction(unit, "player"))), attack = yes(UnitCanAttack("player", unit)), tapped = not player and yes(UnitIsTapDenied(unit)) or false }
    if player then
        k.attacks, k.pvp = yes(UnitCanAttack(unit, "player")), yes(UnitIsPVP(unit)) or false
        local mine, its = safe((UnitFactionGroup("player"))), safe((UnitFactionGroup(unit)))
        k.ours = mine ~= nil and mine == its
    elseif (k.feels or 0) == 4 and UnitThreatSituation then k.angry = safe(UnitThreatSituation("player", unit)) ~= nil end
    return k
end

-- What the game said, by the kind of somebody, for the diagnostics.
NT.seen, NT.guessed = {}, 0
-- Pure: what kind, in words.
function NT.Kind(k)
    if not k.player then return k.tapped and "somebody else's mob" or "creature, reaction " .. tostring(k.feels or "hidden") .. (k.angry and ", fights you" or "") end
    return (k.ours and "player of your side" or "player of the other side") .. (k.pvp and ", flagged" or ", not flagged") .. (k.attack and ", you can attack" or "")
end
local function note(k, r, g, b)
    local kind = NT.Kind(k)
    local was = NT.seen[kind]
    local said = string.format("%.2f %.2f %.2f", r, g, b)
    if not was then NT.seen[kind] = { said = said, n = 1 } return end
    was.n = was.n + 1
    if was.said ~= said then was.said, was.other = said, was.said end
end
-- Whose side, as a colour for a name.
function NT.Side(unit)
    local k = NT.Facts(unit)
    local r, g, b = NT.Game(unit)
    if r and g and b then note(k, r, g, b)
    else
        NT.guessed = NT.guessed + 1
        local c = NT.Guess(k)
        r, g, b = c[1], c[2], c[3]
    end
    -- (As the game's own nameplates: somebody else's is grey, and a neutral one that fights you red.)
    if k.tapped then r, g, b = NT.GREY[1], NT.GREY[2], NT.GREY[3] elseif k.angry then r, g, b = 1, 0, 0 end
    return NT.Soft(r, g, b)
end
function NT.For(unit, class)
    local choice = NT.Choice()
    if choice == "white" then return nil end
    return choice == "class" and ns.plateSlim.ClassTone(class) or NT.Side(unit)
end
-- The same for a sample. k: as NT.Guess has it, and class.
function NT.Sample(k)
    local choice = NT.Choice()
    if choice == "white" then return nil end
    local own = choice == "class" and k.player and ns.plateSlim.ClassTone(k.class)
    if own then return own end
    local c = NT.Guess(k)
    return NT.Soft(c[1], c[2], c[3])
end

function NT.Lines()
    local out, kinds = {}, {}
    for kind in pairs(NT.seen) do kinds[#kinds + 1] = kind end
    table.sort(kinds)
    out[1] = string.format("  names' colours: %s; what the game gave (red green blue)%s; worked out by Flow: %d", NT.Choice(), #kinds == 0 and ": nothing yet" or "", NT.guessed)
    for _, kind in ipairs(kinds) do
        local s = NT.seen[kind]
        out[#out + 1] = string.format("    %s: %s, %d time(s)%s", kind, s.said, s.n, s.other and (", before that " .. s.other) or "")
    end
    return out
end
ns:Register("testAside", "names' colours seen", { of = function() return NT end, keep = { "seen", "guessed" }, start = function(t) t.seen, t.guessed = {}, 0 end })
