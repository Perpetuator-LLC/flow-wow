-------------------------------------------------------------------------------
-- Flow - PlateOwn.lua
-- (26.53.99) Flow's own nameplates on the real ones. (26.53.147) On for everyone who hasn't chosen; one switch goes back to
-- the game's: "Use these nameplates" (/flow threat config), the row in Flow Settings, or /flow plates off. How one looks:
-- PlateSlim.lua.
--
-- THE GAME'S PLATE ISN'T TAKEN AWAY. Its visible parts are made see-through (SetAlpha 0: its health bar, cast bar, name,
-- level, elite dragon and raid mark) and Flow's lines are drawn on the same nameplate. Nothing is hidden or given another
-- parent, nothing is written into the game's own tables, no function of the game's is hooked. Only what stands
-- beside the bars moves, outwards (O.Beside): an enemy's own buffs at the left, a spell that holds it (a stun, a sheep) at the
-- right. They'd lie on the level and the signs. So:
--   * the nameplate is still what you click: the game finds it by where its parts stand, seen or not;
--   * your debuffs on it, the quest marks and the soft target's icon are the game's (or Flow's) own, as before;
--   * the raid mark is drawn by Flow, with its signs. Where the game hides which one it is and won't let Flow hand it on,
--     the game's own mark shows instead, and Flow's signs make way for it (26.53.147, O.Mark);
--   * what a quest of yours wants of it stands with the signs too (26.53.153, QuestMarks.lua asks O.Of);
--   * the alpha of the parts is what's remembered, and put back as it was: when the nameplate goes, when the mob is one
--     Flow doesn't draw, and at once for all of them when you switch it off.
--
-- THE GAME HANDS ITS FRAMES ON (26.53.160; Blizzard_NamePlates.lua, OnNamePlateRemoved). When a nameplate goes, the game takes
-- `UnitFrame` off it and keeps that frame for the next one, whichever plate that is on. Its handler runs before Flow's, so by
-- then plate.UnitFrame is nil; and the next mob gets the very frame put away last, with each part as visible as it was left. So
-- what was touched is kept in the record and put back from there, never looked up again on the plate. One left see-through is
-- a mob without a health bar or a name: the parts come back first, each on its own, whatever else goes wrong.
-- Not `UnitFrame` itself: the game sets its alpha to 1 again at every change of the unit's flags (a fight begins), and
-- its debuffs would go with it.
--
-- THE NAME comes back by itself: the game colours it again when the mouse or your target moves on, and a colour brings its own
-- alpha. Each plate's event frame is registered after the game's (NAME_PLATE_UNIT_ADDED reaches the game first), so it
-- hears the same event later in the same frame and nothing shows. O.stats.back counts what was found visible all
-- the same.
--
-- NOTHING OF THE GAME'S IS MEASURED. On a nameplate it refuses that ("Can't measure restricted regions": GetPoint, and with it
-- GetWidth, GetRect and the rest). What Flow puts somewhere goes by what it knows itself: its own sizes, and the one point the
-- game gives the buffs (O.BUFFS_AT). Only a part's alpha and whether it's shown are read.
--
-- WHOSE (26.53.188; it was only what you may attack, and no players): everybody's the game lets an add-on touch, or only enemies if you
-- choose that (O.Whose, O.WHOSE). Each is one of four kinds (rec.kind), which PlateSlim.lua draws (S.Who):
--   mob      what you may attack and isn't a player: as it always was
--   foe      a player you may attack: health by class or red, the name in red; no raid mark, as the game shows none there
--   friend   a player you may not: health by class or green, numbers only as your target. By name alone if that's your setting of the game's
--   calm     the people of a town, pets and totems of your side: level and name alone, and a health bar once they're hurt
-- CALM NEEDS A CLEAR ANSWER (26.53.253). A mob that sneaks had only its name until the fight began. Whoever is hostile to you, whoever a quest of yours
-- wants killed, and whoever the game won't tell of is an enemy, whatever "can you attack it?" says at that moment; and it's asked again when you target it
-- and when what's on it changes. The other reading is that the game makes no nameplate for it: O.noBar keeps your last targets without one.
-- It can change while the nameplate is up (a duel, a mind control, PvP switched on): the game says so, and it's given back and drawn anew.
-- The game keeps: plates it won't let an add-on touch ("forbidden": friends in dungeons), those that are only a widget, your own, and things.
-- Who shows a nameplate at all is the game's setting, and Flow never changes it.
--
-- WORK: events only, each plate's own. A health event hands one number to one bar. The threat line and the points come
-- with the looks PlateThreat.lua and PlateCombo.lua take anyway.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S, Q = ns.plateSlim, ns.plateSquare
local B = ns.plateThreat.bar
local O = {}
ns.plateOwn = O

O.LABEL = "Flow's own slim nameplates"
local function cfg() return ns.db and ns.db.plateOwn or {} end
O.broken = nil          -- why they're off for this session, though ticked (errors of Flow's own, one after another: O.Slip)
-- (26.53.147) Yours, or Flow's until you say: on, unless another add-on draws nameplates (two sets would lie over each other).
O.OTHERS = { "Plater", "Platynator", "Kui_Nameplates", "TidyPlates", "TidyPlates_ThreatPlates", "NeatPlates", "BetterBlizzPlates", "ElvUI" }
function O.Loaded(addon)
    local is = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    return is and is(addon) and true or false
end
function O.Other()
    for _, addon in ipairs(O.OTHERS) do if O.Loaded(addon) then return addon end end
    return nil
end
local other                 -- (asked once: they don't come and go while you play)
function O.Chosen()
    local on = cfg().on
    if on ~= nil then return on end
    if other == nil then other = O.Other() or false end
    return not other
end
function O.AskAgain() other = nil end      -- (tests; and when the last add-on is in)
ns:On("PLAYER_LOGIN", O.AskAgain)
function O.On() return ns.db ~= nil and O.Chosen() and not O.broken end

local units = {}        -- [unit] = true: every nameplate on the screen
local mine = {}         -- [plate] = its record, while Flow draws it
local by = {}           -- [unit] = the same record
local kept = setmetatable({}, { __mode = "k" })     -- [plate] = its record, kept for the next mob
O._mine, O._units = mine, units   -- (tests)
function O.NewStats() return { drawn = 0, who = {}, left = {}, back = 0, nameBack = 0, casts = 0, castsHidden = 0, noSecs = 0, marks = 0, marksHidden = 0, marksLeft = 0, beside = 0, given = 0, gone = 0, dim = 0, slips = 0 } end
O.stats = O.NewStats()
O.FORBIDDEN = "the game keeps it to itself (forbidden)"
-- One more that stays the game's, and why.
local function stays(why) O.stats.left[why] = (O.stats.left[why] or 0) + 1 end
O.slipAt = {}            -- when each of the last slips was (O.Slip)
-- What was drawn and refused is what you met: a self-test starts with none of it, and leaves none (TestAside.lua).
ns:Register("testAside", "nameplate counts", {
    of = function() return O end, keep = { "stats", "stuck", "slipAt" }, start = function(t) t.stats, t.stuck, t.slipAt = t.NewStats(), nil, {} end,
})
ns:Register("testAside", "nameplate counts, drawing", {
    of = function() return S end, none = { "refused" }, keep = { "wrote" }, start = function(t) t.wrote = 0 end,
})
ns:Register("testAside", "nameplate counts, signs", {
    of = function() return Q end, none = { "refused" }, keep = { "stats" }, start = function(t) t.stats = t.NewStats() end,
})

-- Flow's own drawing on a nameplate, or nil: the game's shows.
function O.Of(plate) local r = plate and mine[plate]; return r and r.f or nil end
-- One thing done to one nameplate, or to all of them: an error costs that one alone (O.Slip).
local function run(rec, fn, ...)
    local ok, err = pcall(fn, rec, ...)
    if not ok then O.Slip(err, rec) end
end
O.Run = run
local function each(fn) for _, rec in pairs(mine) do run(rec, fn) end end

-------------------------------------------------------------------------------
-- The game's calls, each through one of Flow's own (the self-tests stand in for these, never for the game's: taint)
-------------------------------------------------------------------------------
function O.PlateOf(unit) return C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit) end
-- What Flow asks about a unit, before it draws it. Yes/no, or the game's word; what it hides reads as nil.
local facts = {}
function O.Facts(unit)
    local Yes = ns.rotation.Yes
    facts.attack, facts.player = Yes(UnitCanAttack("player", unit), nil), Yes(UnitIsPlayer(unit), true)        -- (attack: nil, the game won't say)
    facts.feels = tonumber(O.Feels(unit))
    facts.owned = not facts.player and Yes(UnitPlayerControlled(unit), false)
    facts.wanted = not facts.player and not facts.attack and ns.questMarks.Kills(unit)
    facts.widget = UnitNameplateShowsWidgetsOnly and Yes(UnitNameplateShowsWidgetsOnly(unit), false) or false
    facts.pet = facts.attack and facts.owned
    facts.me = not facts.attack and Yes(UnitIsUnit(unit, "player"), false)
    facts.thing = not facts.attack and UnitIsGameObject ~= nil and Yes(UnitIsGameObject(unit), false)
    return facts
end
-- Its class, for a player; healing on its way to it and what a shield takes (may be hidden); is it hurt (hidden: is it in a fight)?
function O.ClassOf(unit) local _, class = UnitClass(unit); return A.Safe(class) end
function O.Incoming(unit)
    return UnitGetIncomingHeals and UnitGetIncomingHeals(unit), UnitGetTotalAbsorbs and UnitGetTotalAbsorbs(unit)
end
function O.Hurt(unit)
    local cur, max = tonumber(A.Safe(UnitHealth(unit))), tonumber(A.Safe(UnitHealthMax(unit)))
    if cur and max then return cur > 0 and cur < max end
    return ns.rotation.Yes(UnitAffectingCombat(unit), false)
end
function O.Online(unit) return ns.rotation.Yes(UnitIsConnected(unit), true) end
function O.Feels(unit) return A.Safe(UnitReaction(unit, "player")) end
-- One of the game's own settings. Read, never written.
function O.Setting(cvar) return GetCVar and A.Safe(GetCVar(cvar)) or nil end
O.NAME_ONLY, O.REALM = "nameplateShowOnlyNameForFriendlyPlayerUnits", "nameplateShowFriendlyRealmName"
-- Its name as the game's nameplate has it: a player of another realm with that, a friend only if you set that.
function O.NameOf(unit, kind)
    if GetUnitName and (kind == "foe" or kind == "friend") then
        local ok, name = pcall(GetUnitName, unit, kind == "foe" or O.Setting(O.REALM) == "1")
        if ok and type(name) ~= "nil" then return name end
    end
    return (UnitName(unit))
end
-- The raid mark it wears: 1 to 8, or nil. May be hidden.
function O.MarkOf(unit) return GetRaidTargetIndex and (GetRaidTargetIndex(unit)) end
-- Its level as the game's own nameplates have it, and what kind it is.
local LevelOf = UnitEffectiveLevel or UnitLevel
function O.Kind(unit) return A.Safe((LevelOf(unit))), A.Safe((UnitClassification(unit))) end
function O.CastNow(unit) return ns.plateCombo.Casting(unit) end

-- Whose nameplates Flow draws: the one choice there is about it.
O.WHOSE = {
    { key = "all", label = "Everyone", tip = "Flow's look on every nameplate the game lets an add-on touch. Another player's health is in the colour of its class, or green and red: \"Health\" on the page Unit frames. A friend has no threat, no combo points and no colours for how hard it is. The people in a town are a level and a name, with a health bar once they're hurt." },
    { key = "enemies", label = "Enemies only", tip = "Only the enemies that aren't players, and every other nameplate is the game's own." },
}
function O.Everyone() return cfg().whose ~= "enemies" end
-- Pure: is it an enemy, though the game doesn't say that you can attack it? feels: 1 to 8, its reaction to you (3 and less: hostile); nil: hidden.
function O.Hostile(k)
    if k.attack or k.player or k.owned or k.me or k.thing then return false end
    if k.feels and k.feels <= 3 then return true end
    return (k.attack == nil or k.wanted) and (k.feels or 4) <= 4 or false
end
-- Pure: does Flow draw it? all: everybody's, else enemies' only. -> its kind, or false and whose it stays.
function O.Whose(k, all)
    if k.widget then return false, "only a widget" end
    local mob = k.attack and not k.player or O.Hostile(k)
    if not all and (not mob or k.pet) then return false, "not an enemy's, and you chose Enemies only" end
    if mob then return "mob" end
    if k.me then return false, "your own" end
    if k.thing then return false, "a thing's, nobody's" end
    if k.player then return (k.attack or k.attack == nil and (k.feels or 5) <= 3) and "foe" or "friend" end
    return "calm"
end

-------------------------------------------------------------------------------
-- The game's parts, see-through and back
-------------------------------------------------------------------------------
O.PARTS = { "HealthBarsContainer", "CastBarsContainer", "name", "LevelFrame", "PlayerLevelDiffFrame", "ClassificationFrame", "RaidTargetFrame",
    "selectionHighlight", "aggroHighlightBase", "aggroHighlightAdditive" }
-- May its alpha be set? Not for a part the game keeps to itself or protects.
function O.May(part)
    if type(part) ~= "table" or not part.SetAlpha then return false end
    if part.IsForbidden and part:IsForbidden() then return false end
    if part.IsProtected and part:IsProtected() then return false end
    return true
end
-- How visible each part was that's see-through now. Known by the part, not by the plate: a frame of the game's that comes back on
-- another nameplate before it was put right has what it had, never the 0 Flow left on it.
local hid = setmetatable({}, { __mode = "k" })
local holder = setmetatable({}, { __mode = "k" })   -- [the game's frame] = the record that made it see-through
O._hid = hid     -- (tests)
-- One part as it was. -> nil, or the error
local function show(part)
    local ok, err = pcall(part.SetAlpha, part, hid[part] or 1)
    if not ok then return tostring(err) end
    hid[part] = nil
end
-------------------------------------------------------------------------------
-- THE EXTRAS (26.53.249). "An extra must never take the whole down": keeping apart did, in 26.53.238. Only the drawing itself, the name and
-- the health, is what the game's nameplates come back for (O.Slip). Each of these fails alone: one error, and that one is off until a
-- /reload, is on the problems list by its name and said once, and Flow's nameplates stay.
--   off(rec)   takes away what there is of it      parts   what the game has in its place, which shows again
-------------------------------------------------------------------------------
O.EXTRAS = {
    room = { name = "Keeping nameplates apart", off = function(rec) ns.plateApart.LetGo(rec) end, back = function() ns.plateApart.Again() end },
    click = { name = "Clicking anywhere on a nameplate" },
    front = { name = "Which nameplate lies on top", off = function(rec) ns.plateFront.Back(rec) end },
    line = { name = "The line round nameplates", off = function(rec) rec.f.black:Hide() end },
    picture = { name = "Your target's picture on its nameplate", off = function(rec) if rec.f.picture then rec.f.picture:Hide() end end },
    signs = { name = "The signs beside nameplates", off = function(rec) rec.f.square:Hide() end, parts = { "LevelFrame", "PlayerLevelDiffFrame", "ClassificationFrame", "RaidTargetFrame" } },
    cast = { name = "Casts on nameplates", off = function(rec) S.CastOver(rec.f) end, parts = { "CastBarsContainer" } },
    heals = { name = "Healing on its way on nameplates", off = function(rec) S.Coming(rec.f) end },
}
local partOf = {}        -- [the game's part] = the extra that's in its place
local function without(d)
    for _, rec in pairs(mine) do
        if d.off then ns.fallBack.Try(d.key, d.off, rec) end
        for _, key in ipairs(d.parts or {}) do
            for i = #rec.parts, 1, -1 do
                if rec.parts[i] == rec.uf[key] then show(table.remove(rec.parts, i)) end
            end
        end
    end
end
for what, d in pairs(O.EXTRAS) do
    d.key = "nameplates, " .. what
    for _, part in ipairs(d.parts or {}) do partOf[part] = what end
    ns:Register("fallBack", d.key, {
        name = d.name,
        words = d.name .. " had an error, so that's off until a /reload" .. (d.parts and ", and the game's own shows" or "") .. ". Flow's nameplates stay.",
        back = { { "what it did on each nameplate", function() without(d) end, fight = true }, d.back and { "the game's setting", d.back, fight = true } or nil },
    })
end
function O.Down(what) return ns.fallBack.IsDown(O.EXTRAS[what].key) end
-- -> did it run without an error, and what fn says
function O.Extra(what, fn, ...) return ns.fallBack.Must(O.EXTRAS[what].key, fn, ...) end
-- Put away: whether it's off or not, and an error is only noted.
local function off(what, rec) ns.fallBack.Try(O.EXTRAS[what].key, O.EXTRAS[what].off, rec) end

-- rec.uf, rec.parts: the frame, and what was touched of it. -> true, or false and why nothing was done
function O.Clear(rec, uf)
    if type(uf) ~= "table" then return false, "it has no frame where Flow looks" end
    if uf.IsForbidden and uf:IsForbidden() then return false, "the game keeps it to itself" end
    for _, what in ipairs({ { "HealthBarsContainer", "health bar" }, { "name", "name" } }) do
        local part = uf[what[1]]
        if type(part) ~= "table" or not part.SetAlpha then return false, "its " .. what[2] .. " isn't where Flow looks" end
        if not O.May(part) then return false, "its " .. what[2] .. " is protected" end
    end
    local old = holder[uf]
    if old and old ~= rec then O.Give(old.plate) end        -- (the game has handed it on, and Flow wasn't told)
    rec.parts = rec.parts or {}
    wipe(rec.parts)
    rec.uf, rec.name, rec.theirs = uf, uf.name, false
    holder[uf] = rec
    local dim = false
    local player = rec.kind == "foe" or rec.kind == "friend"
    for _, key in ipairs(O.PARTS) do
        local part = not (partOf[key] and O.Down(partOf[key])) and uf[key] or nil
        -- (Who carries the flag is told there, in a battleground: on a player it stays, and is put beyond the signs.)
        if O.May(part) and not (player and key == "ClassificationFrame") then
            if hid[part] then dim = true else hid[part] = tonumber(A.Safe(part:GetAlpha())) or 1 end
            rec.parts[#rec.parts + 1] = part
            part:SetAlpha(0)
            if key == "RaidTargetFrame" then rec.mark, rec.markWas = part, hid[part] end
        end
    end
    if dim then O.stats.dim = O.stats.dim + 1 end
    return true
end
-- Every part as it was, each on its own, then the buffs. Never an error: -> nil, or the first one there was
function O.Restore(rec)
    local slip
    for _, part in ipairs(rec.parts or {}) do
        local err = show(part)
        slip = slip or err
    end
    if rec.parts then wipe(rec.parts) end
    if rec.uf and holder[rec.uf] == rec then holder[rec.uf] = nil end
    rec.uf, rec.name, rec.mark, rec.theirs = nil, nil, nil, false
    O.BesideBack(rec)
    return slip
end
-- Still see-through? What isn't is made so again, and counted.
function O.Keep(rec)
    for _, part in ipairs(rec.parts) do
        if A.Safe(part:GetAlpha()) ~= 0 and not (rec.theirs and part == rec.mark) then
            part:SetAlpha(0)
            local st = O.stats
            if part == rec.name then st.nameBack = st.nameBack + 1 else st.back = st.back + 1 end
        end
    end
end

-- The enemy's own buffs stand at the left of the game's health bar, where the level and the signs are: beyond those for as long
-- as Flow draws this one. They hang on one point, set once by the game's own layout (Blizzard_NamePlates.xml): it's replaced by
-- one on an edge of Flow's own (S.New's f.left, which follows the signs), and put back as the game has it. Nothing is measured.
-- (26.53.161) So do the two at the right, where the quest signs are now: what holds the enemy (a stun, a sheep), on f.far. The
-- game gives them their point again whenever it lays a plate out (UpdateControlAnchors), before Flow takes it.
O.BUFFS_AT = { "RIGHT", "ClassificationFrame", "LEFT", -5, 0 }
O.FLAG_AT = { "RIGHT", "RaidTargetFrame", "LEFT", 0, 0 }       -- (on a player: that sign, and the buffs hang on it as ever)
O.HELD_AT = { "LEFT", "HealthBarsContainer", "RIGHT", 5, 0 }
O.HELD = { "CrowdControlListFrame", "LossOfControlFrame" }
-- Why the game wouldn't have them moved (nil: it did). Then Flow's own make way: one row under the plate (S.Low).
O.stuck = nil
local function auras(rec)
    local uf = rec.uf
    return type(uf) == "table" and type(uf.AurasFrame) == "table" and uf.AurasFrame or nil
end
function O.Buffs(rec)
    local a = auras(rec)
    return a and a.BuffListFrame or nil
end
-- Those at the right. rec.held: the ones moved, and what they hung on.
local function hold(rec)
    local a, to = auras(rec), rec.uf[O.HELD_AT[2]]
    if not a or type(to) ~= "table" then return end
    for _, key in ipairs(O.HELD) do
        local list = a[key]
        if type(list) == "table" and not (rec.held and rec.held[list]) then
            if not O.May(list) then error("they're protected", 0) end
            list:SetPoint(O.HELD_AT[1], S.Edge(rec.f, "far"), O.HELD_AT[3], 3, 0)
            rec.held = rec.held or {}
            rec.held[list] = to
        end
    end
end
function O.Beside(rec)
    hold(rec)
    local list, was = O.Buffs(rec), O.BUFFS_AT
    if rec.kind == "foe" or rec.kind == "friend" then list, was = rec.uf.ClassificationFrame, O.FLAG_AT end
    if not list then return end                       -- (a client that shows none there)
    if not O.May(list) then error("they're protected", 0) end
    local to = rec.uf[was[2]]
    if type(to) ~= "table" then error("what they hang on isn't where Flow looks", 0) end
    list:SetPoint(was[1], S.Edge(rec.f, "left"), was[3], -3, 0)
    rec.beside, rec.besideTo, rec.besideAt = list, to, was
    O.stats.beside = O.stats.beside + 1
end
function O.BesideBack(rec)
    local list, to, was, held = rec.beside, rec.besideTo, rec.besideAt or O.BUFFS_AT, rec.held
    rec.beside, rec.besideTo, rec.besideAt, rec.held, rec.stuck = nil, nil, nil, nil, nil
    for it, on in pairs(held or {}) do
        local ok, err = pcall(it.SetPoint, it, O.HELD_AT[1], on, O.HELD_AT[3], O.HELD_AT[4], O.HELD_AT[5])
        if not ok then O.stuck = tostring(err) end
    end
    if not list then return end
    local ok, err = pcall(list.SetPoint, list, was[1], to, was[3], was[4], was[5])
    if not ok then O.stuck = tostring(err) end           -- (then no more are moved)
end
-- Where Flow's own stand on this one: at both sides, or under the plate when something of the game's stays there.
-- (rec.stuck: on this one alone. What can't be moved on a friend's says nothing of an enemy's.)
local function aside(rec) S.Low(rec.f, O.stuck ~= nil or rec.stuck or rec.theirs) end
local function beside(rec)
    if not O.stuck and not rec.beside then
        local ok, err = pcall(O.Beside, rec)
        if not ok then
            if rec.kind == "mob" then O.stuck = tostring(err) else rec.stuck, O.stats.stuck = true, tostring(err) end
        end
    end
    aside(rec)
end

-------------------------------------------------------------------------------
-- What one says
-------------------------------------------------------------------------------
local function wide()
    local ok, w = false, nil
    if C_NamePlate and C_NamePlate.GetNamePlateSize then ok, w = pcall(C_NamePlate.GetNamePlateSize) end
    w = ok and tonumber(A.Safe(w)) or nil
    if not w then return S.WIDTH, 0 end
    local opt = _G.NamePlateSetupOptions
    local inset = type(opt) == "table" and tonumber(A.Safe(opt.insetWidth)) or w * 0.06
    return math.max(40, w - 2 * inset), inset
end
O.Wide = wide

-- (26.53.243) QUESTIE'S ICON. It hangs its own at the left of a nameplate, over Flow's level and dragon. While it does (its switch is its own:
-- Flow HUD, Nameplates, has it too), those stand beyond it, on the nameplates that have one. Asked of Questie itself, never written.
-- Pure. x: where its icon's left edge is, from the nameplate's; size: how wide; inset: how far in Flow's bars begin. -> how far past the bars it
-- reaches, or 0: it isn't in the way
function O.PastBars(x, size, inset)
    x, size = tonumber(x), tonumber(size)
    if not (x and size) or x >= inset or inset - x - size >= O.ROOM_LEFT then return 0 end
    return math.ceil(inset - x)
end
O.ROOM_LEFT = 20                -- (so far out that the level and a sign have their place between it and the bars)
function O.Questies(unit)
    local p = ns.questieIcon and ns.questieIcon.Profile()
    if not (p and p.nameplateEnabled) then return nil end
    local ok, icon = pcall(function()
        return QuestieLoader:ImportModule("QuestieNameplate").GetIcon(A.Safe(UnitGUID(unit)))
    end)
    if not (ok and icon) then return nil end
    return p.nameplateX, 16 * (tonumber(p.nameplateScale) or 1)
end
local function questies(rec)
    if rec.kind ~= "mob" and rec.kind ~= "calm" then return nil end
    local x, size = O.Questies(rec.unit)
    local clear = x and O.PastBars(x, size, select(2, wide())) or 0
    return clear > 0 and clear or nil
end

-- A player's side, for its crest. Not beside the game's own sign for who carries the flag, which has those colours already.
-- -> "Horde", "Alliance" or nil: none, hidden, or you don't want it
function O.SideOf(unit) return UnitFactionGroup and A.Safe((UnitFactionGroup(unit))) or nil end
function O.Flagged(rec)
    local flag = rec.uf and rec.uf.ClassificationFrame
    return flag and ns.rotation.Yes(flag:IsShown(), false) or false
end
local function crest(rec)
    if not S.Crest() or O.Flagged(rec) then return nil end
    local side = O.SideOf(rec.unit)
    return (side == "Horde" or side == "Alliance") and side or nil
end
-- The game's name stands inside a tall health bar in some of its looks: then Flow's name does too, and its bars under it.
local function inside()
    local opt, C = _G.NamePlateSetupOptions, _G.NamePlateConstants
    local style = type(opt) == "table" and opt.unitNameAnchorStyle or nil
    return style ~= nil and type(C) == "table" and type(C.NAME_ANCHOR_STYLES) == "table" and style == C.NAME_ANCHOR_STYLES.InsideHealthBar
end

-- Its colour, by who it is. A player's class may come with its name, later than the plate.
local soft = setmetatable({}, { __mode = "k" })     -- [a colour] = the same, half way to white: a name's
local function softly(c)
    local s = soft[c]
    if not s then s = { 0.5 + c[1] / 2, 0.5 + c[2] / 2, 0.5 + c[3] / 2 }; soft[c] = s end
    return s
end
-- Pure: the colours of somebody who's no mob. class: a player's, with health by class (else nil); feels: the game's 1 to 8; away: not online;
-- bare: its name alone. -> its bar's, its name's (nil: white). The name says what no bar says: an enemy, somebody who isn't on your side
-- and leaves you alone, or, without a bar, the bar's own colour.
function O.Tones(kind, class, feels, away, bare)
    local tone = S.WhoTone(class, feels, kind == "foe")
    if away then tone = S.TAPPED end
    if kind == "foe" then return tone, softly(S.HOSTILE) end
    if bare then return tone, softly(tone) end
    return tone, kind == "friend" and (tonumber(feels) or 5) <= 4 and softly(S.NEUTRAL) or nil
end
local function color(rec)
    local f, unit, kind = rec.f, rec.unit, rec.kind
    if kind == "mob" then                                   -- (O.Feels, not the game's own call: a self-test's enemy stands on you, and you like yourself)
        S.Color(f, S.Tone(O.Feels(unit), ns.rotation.Yes(UnitIsTapDenied(unit), false)))
        return
    end
    local player = kind ~= "calm"
    local tone, tint = O.Tones(kind, player and ns.style.Colour() == "class" and O.ClassOf(unit) or nil, O.Feels(unit), player and not O.Online(unit), f.bare)
    S.Color(f, tone)
    S.Tint(f, tint)
end
local function name(rec)
    S.Name(rec.f, O.NameOf(rec.unit, rec.kind))
    if rec.kind ~= "mob" then color(rec) end
end
-- Its name alone: one of the town while nothing has hurt it, and a friend where that's your setting of the game's.
local function quiet(rec)
    if rec.kind ~= "calm" and not rec.only then return end
    if S.Bare(rec.f, rec.only or not O.Hurt(rec.unit)) then color(rec) end
end
-- At its left: level, sign and raid mark. Which mark it is may be hidden; then whether there is one is told by the game's own,
-- which is shown or not (see-through as it is).
-- -> the mark (nil: none), and whether the game has to draw it
function O.Mark(rec)
    local index = O.MarkOf(rec.unit)
    if not Q.Hidden(index) then
        index = tonumber(index)
        return index and index > 0 and index or nil, false
    end
    if not rec.mark then return nil, true end
    if not ns.rotation.Yes(rec.mark:IsShown(), false) then return nil, Q.refused ~= nil end
    return index, Q.refused ~= nil
end

local function theirs(rec, on)
    if not rec.mark or rec.theirs == on then return end
    rec.theirs = on
    rec.mark:SetAlpha(on and rec.markWas or 0)
end
local function signs(rec)
    local s, st = rec.square, O.stats
    s.level, s.class = O.Kind(rec.unit)
    s.mine = A.Safe((LevelOf("player")))
    local mob, index, left = rec.kind == "mob", nil, false
    s.friend = rec.f.ally
    if not mob then s.class = rec.kind ~= "calm" and crest(rec) or nil end
    s.clear = questies(rec)
    if rec.only then s.level = nil end
    if rec.kind ~= "foe" then index, left = O.Mark(rec) end
    local hid = Q.Hidden(index)
    local has = hid or index ~= nil
    s.mark = nil
    if has and not left then s.mark = index end
    if not S.Square(rec.f, s) then                          -- (refused just now: the game's own, and the room for it)
        s.mark, left = nil, true
        S.Square(rec.f, s)
    end
    theirs(rec, has and left or false)
    aside(rec)

    if not has then return end
    st.marks = st.marks + 1
    if hid then st.marksHidden = st.marksHidden + 1 end
    if left then st.marksLeft = st.marksLeft + 1 end
end
local function square(rec) O.Extra("signs", signs, rec) end
-- Somebody took the flag, or lost it: whether the game shows its sign for that is known once it has heard the same.
local function crests() each(function(rec) if rec.kind == "foe" or rec.kind == "friend" then square(rec) end end) end
local function sorted(rec)
    square(rec)
    if rec.kind ~= "mob" then ns.perf.Soon("nameplates: who carries the flag", crests) end
end
-- Your target's picture, again when the game has a new one.
local function picture(rec) if rec.f.target and S.PictureKind() ~= "none" then S.Picture(rec.f) end end
-- Health in numbers: at once when the last is O.EVERY old, else with the next look at those waiting (O.EVERY apart, and
-- only while one waits). So a text changes four times a second at most, however often the game says the health changed.
O.EVERY = 0.25
local waiting = {}
O._waiting = waiting   -- (tests)
local later = CreateFrame("Frame")
later:Hide()
function O.Tell(rec, now)
    rec.toldAt, waiting[rec] = now, nil
    if mine[rec.plate] ~= rec then return end
    S.Health(rec.f, rec.unit, UnitHealth(rec.unit), UnitHealthMax(rec.unit))
end
local function numbers(rec)
    if rec.f.what == "" then return end                     -- (none on this one)
    local now = GetTime()
    if now - (rec.toldAt or 0) >= O.EVERY then O.Tell(rec, now) return end
    waiting[rec] = true
    later:Show()
end
function O.TellWaiting(now)
    if next(waiting) == nil then later:Hide() return end
    for rec in pairs(waiting) do run(rec, O.Tell, now) end
end
local function health(rec)
    rec.f.health:SetValue((UnitHealth(rec.unit)))
    numbers(rec)
    if rec.kind ~= "mob" then quiet(rec) end
end
-- What's on its way to a friend: as the game's own nameplate of it has that.
local function coming(rec)
    if rec.f.ally and not rec.only then O.Extra("heals", S.Coming, rec.f, (UnitHealthMax(rec.unit)), O.Incoming(rec.unit)) end
end
local function most(rec) rec.f.health:SetMinMaxValues(0, (UnitHealthMax(rec.unit))); health(rec); coming(rec) end
local function target(rec)
    S.Target(rec.f, ns.rotation.Yes(UnitIsUnit(rec.unit, "target"), false))
    O.Extra("room", ns.plateApart.Fit, rec)
    O.Extra("front", ns.plateFront.Put, rec)
end

local function casts(rec)
    if rec.only then return end                             -- (the game shows none there either)
    if not S.CastNow(rec.f, rec.cast, rec.unit) then return end
    local st = O.stats
    st.casts = st.casts + 1
    if rec.cast.way ~= "own" then
        st.castsHidden = st.castsHidden + 1
        if rec.cast.noSecs then st.noSecs = st.noSecs + 1 end
    end
end

local function cast(rec) O.Extra("cast", casts, rec) end

-------------------------------------------------------------------------------
-- Taking one, giving it back
-------------------------------------------------------------------------------
local EVENTS = {
    UNIT_HEALTH = health, UNIT_MAXHEALTH = most, UNIT_NAME_UPDATE = name, UNIT_LEVEL = square, UNIT_CLASSIFICATION_CHANGED = sorted,
    UNIT_PORTRAIT_UPDATE = picture, UNIT_MODEL_CHANGED = picture,
    UNIT_FACTION = "again", UNIT_FLAGS = "again", UNIT_THREAT_LIST_UPDATE = false,
    UNIT_SPELLCAST_START = cast, UNIT_SPELLCAST_STOP = cast, UNIT_SPELLCAST_DELAYED = cast, UNIT_SPELLCAST_FAILED = cast,
    UNIT_SPELLCAST_INTERRUPTED = cast, UNIT_SPELLCAST_CHANNEL_START = cast, UNIT_SPELLCAST_CHANNEL_UPDATE = cast,
    UNIT_SPELLCAST_CHANNEL_STOP = cast, UNIT_SPELLCAST_INTERRUPTIBLE = cast, UNIT_SPELLCAST_NOT_INTERRUPTIBLE = cast,
}
local CALM = { UNIT_AURA = "again" }                         -- (somebody of the town only: does it still sneak?)
local OTHERS = { UNIT_CONNECTION = color, UNIT_HEAL_PREDICTION = coming, UNIT_ABSORB_AMOUNT_CHANGED = coming }      -- (not for a mob)
-- (Your target now, and only a name: asked once more whose it is.)
local function targeted(rec)
    target(rec)
    if rec.kind == "calm" and rec.f.target then O.Take(rec.unit) end
end
local ALL = { PLAYER_TARGET_CHANGED = targeted, UPDATE_MOUSEOVER_UNIT = false, RAID_TARGET_UPDATE = square }

-- Flow's own drawing put away, a step at a time: one that fails doesn't keep the others from being done.
local PUT_AWAY = {
    function(rec) rec.ev:UnregisterAllEvents() end,
    function(rec) off("room", rec) end,
    function(rec) off("front", rec) end,
    function(rec) off("cast", rec) end,
    function(rec) S.Threat(rec.f, nil) end,
    function(rec) S.Combo(rec.f, nil) end,
    function(rec) off("heals", rec) end,
    function(rec) rec.f.unit = nil; S.Marks(rec.f, nil, nil) end,
    function(rec) if rec.f.picture then S.Picture(rec.f) end end,
    function(rec) rec.f:Hide() end,
    function(rec) rec.f:ClearAllPoints() end,       -- (what it hung on goes to another nameplate)
}
-- Never an error: -> nil, or the first one there was. The game's parts first.
local function give(plate)
    local rec = mine[plate]
    if not rec then return end
    mine[plate], waiting[rec] = nil, nil
    if by[rec.unit] == rec then by[rec.unit] = nil end
    local st = O.stats
    st.given = st.given + 1
    if plate.UnitFrame ~= rec.uf then st.gone = st.gone + 1 end
    rec.wasUf = rec.uf
    local slip = O.Restore(rec)
    for _, step in ipairs(PUT_AWAY) do
        local ok, err = pcall(step, rec)
        if not ok then slip = slip or tostring(err) end
    end
    rec.wasUf = nil
    return slip
end
function O.Give(plate)
    local slip = give(plate)
    if slip then O.Slip(slip) end
end

-- An error of Flow's own. rec: the nameplate it was on (nil: none, or it's given back already): that one is the game's again until
-- its next mob. On the problems list each time. When it keeps happening, O.MANY of them within O.SOON seconds, all are off.
O.MANY, O.SOON = 3, 60
function O.Slip(err, rec)
    err = tostring(err)
    local st, now = O.stats, GetTime()
    st.slips, st.lastSlip = st.slips + 1, err
    if rec and mine[rec.plate] == rec then
        give(rec.plate)
        pcall(O.Told, rec.plate, rec.unit)
    end
    local PR = ns.problems
    if PR and not PR.Caught(err) then PR.Note("nameplates", "own", err) end
    if O.broken then return end
    ns:Log("plates", "a slip of Flow's own nameplates: " .. err)
    local at = O.slipAt
    at[#at + 1] = now
    while at[1] and now - at[1] > O.SOON do table.remove(at, 1) end
    if #at >= O.MANY then O.Failed(err) end
end
-- The game's plates are back at once, and Flow's stay off until the next /reload.
function O.Failed(err)
    O.broken = tostring(err)
    for plate, rec in pairs(mine) do
        give(plate)
        pcall(O.Told, plate, rec.unit)
    end
    wipe(by)
    for part in pairs(hid) do show(part) end         -- (whatever is still see-through, whosever it was)
    ns:Log("plates", "Flow's own nameplates are off until a reload: " .. O.broken)
    ns.plateApart.Safely()      -- (the game's setting for keeping them apart, as it was)
end

local function heard(rec, event)
    if mine[rec.plate] ~= rec then return end
    if rec.name then rec.name:SetAlpha(0) end        -- (the game has just coloured it again, or may have)
    local what = EVENTS[event]
    if what == nil then what = ALL[event] end
    if what == nil then what = OTHERS[event] or CALM[event] end
    if what == "again" then O.Take(rec.unit)
    elseif what then what(rec) end
end

-- Where it hangs: its health bar where the game's is. With the name over the bars lower by the cast bar, whether it casts
-- or not: so the name goes up to where the game has its own, and not into your debuffs over that.
local function hang(rec)
    local f = rec.f
    f:ClearAllPoints()
    rec.hung = (inside() and -(S.NAME + S.GAP) or 0) + (f.all and 0 or f.lay.castY)
    f:SetPoint("TOP", rec.uf.HealthBarsContainer, "TOP", 0, rec.hung)
end
local function record(plate)
    local rec = kept[plate]
    if rec then return rec end
    rec = { plate = plate, f = S.New(plate, 6, { extra = O.Extra }), ev = CreateFrame("Frame") }
    if rec.f.bar.SetIgnoreParentAlpha then rec.f.bar:SetIgnoreParentAlpha(true) end     -- (its layers would show through each other: B.Alpha)
    rec.cast, rec.square = S.NewCast(function() return rec.unit end), {}
    rec.f.hung = function() if mine[plate] == rec then hang(rec) end end
    rec.f.front = function() if mine[plate] == rec then O.Extra("front", ns.plateFront.Put, rec) end end
    rec.f.spread = function() if mine[plate] == rec then O.Extra("room", ns.plateApart.Fit, rec) end end
    rec.f.tell = function() if mine[plate] == rec then O.Tell(rec, GetTime()) end end
    rec.ev:SetScript("OnEvent", function(_, event) run(rec, heard, event) end)
    rec.f:Hide()
    kept[plate] = rec
    return rec
end

-- Pure: what kind of unit it is, for the diagnostics.
function O.KindWords(level, class)
    return (class == nil and "a kind the game hides" or class) .. ((tonumber(level) or 1) <= 0 and ", a skull for its level" or "")
end
-- rec is in `mine` already: whatever fails from here on, O.Slip gives it back.
local function draw(rec, uf)
    local plate, unit, kind = rec.plate, rec.unit, rec.kind
    local ok, why = O.Clear(rec, uf)
    if not ok then                                      -- (nothing was touched)
        mine[plate], by[unit] = nil, nil
        stays(why .. " (" .. O.KindWords(O.Kind(unit)) .. ")")
        return
    end
    O.stats.drawn, O.stats.who[kind] = O.stats.drawn + 1, (O.stats.who[kind] or 0) + 1
    local f = rec.f
    f.wide = wide()
    rec.only = kind == "friend" and O.Setting(O.NAME_ONLY) == "1"
    f.square:SetShown(not O.Down("signs"))
    S.Who(f, kind, rec.only)
    S.Place(f)
    hang(rec)

    S.CastOver(f)
    f.unit = unit
    name(rec); square(rec); most(rec); color(rec); target(rec)
    if f.target and not (f.picture and f.picture.shows) then S.Picture(f) end
    beside(rec)
    for event in pairs(EVENTS) do pcall(rec.ev.RegisterUnitEvent, rec.ev, event, unit) end
    for event in pairs(ALL) do rec.ev:RegisterEvent(event) end
    if kind ~= "mob" then for event in pairs(OTHERS) do pcall(rec.ev.RegisterUnitEvent, rec.ev, event, unit) end end
    if kind == "calm" then for event in pairs(CALM) do pcall(rec.ev.RegisterUnitEvent, rec.ev, event, unit) end end
    f:Show()
    if O.CastNow(unit) then cast(rec) end
    O.Told(plate, unit)
    O.Extra("room", ns.plateApart.Hold, rec)                              -- (last: it goes by what stands beside the bars)
end
-- Draws this unit's plate, or leaves it to the game. Again for one that's drawn: is it still one of Flow's, and its colour.
-- (It may be somebody else now: no mob, whose colour is all there is to it.)
local function anew(rec) square(rec); quiet(rec); color(rec) end
function O.Take(unit)
    local plate = O.PlateOf(unit)
    if not plate then return end
    if plate.IsForbidden and plate:IsForbidden() then stays(O.FORBIDDEN) return end
    local kind, whose = false, nil
    if O.On() then kind, whose = O.Whose(O.Facts(unit), O.Everyone()) end
    local rec, uf = mine[plate], plate.UnitFrame
    if not kind then
        if whose then stays(whose) end
        if rec then O.Give(plate); O.Told(plate, unit) end
        return
    end
    if rec and rec.unit == unit and rec.uf == uf and rec.kind == kind then run(rec, kind == "mob" and color or anew) return end
    if rec then O.Give(plate) end
    if by[unit] then O.Give(by[unit].plate) end         -- (it was on another nameplate, and Flow wasn't told it left)
    if not O.On() then return end                       -- (a slip too many just now)
    rec = record(plate)
    rec.unit, rec.kind = unit, kind
    mine[plate], by[unit] = rec, rec
    run(rec, draw, uf)
end
-- The threat line and the points go where they belong now.
function O.Told(plate, unit)
    if plate.FlowThreatBar then B.Off(plate.FlowThreatBar) end
    ns.questMarks.Unit(unit)
    ns.plateThreat.Soon()
    if ns.rotation.Yes(UnitIsUnit(unit, "target"), false) then ns.plateCombo.Again() end
end

local function safely(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then O.Slip(err) end
end
-- One look at what's still see-through, for all of them (after a new plate, and with each look at the threat).
function O.Check() each(O.Keep) end
local function check() safely(O.Check) end
ns.perf.SetOnUpdate(later, function() safely(O.TellWaiting, GetTime()) end, O.EVERY)
-- Your level went up: every level has another colour. (The game says the new one a moment after the event.)
local function squares() each(function(rec) square(rec); S.Notch(rec.f, rec.f.target) end) end
ns:On("PLAYER_LEVEL_UP", function() if next(mine) then ns.perf.Later(1, function() safely(squares) end) end end)
function O.Look(plate) local rec = mine[plate]; if rec then O.Keep(rec) end end      -- (PlateThreatBar.lua, with its look at this one)

ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    units[unit] = true
    if not O.On() then return end
    safely(O.Take, unit)
    safely(O.Came, unit)
    ns.perf.Soon("nameplates still see-through", check)
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
    units[unit] = nil
    local rec = by[unit]
    if rec then safely(O.Give, rec.plate) end
end)

-------------------------------------------------------------------------------
-- Your target has no health bar over it: why? (26.53.253) The last O.NO_BAR of them are kept with your settings, for the diagnostics.
-------------------------------------------------------------------------------
O.NO_BAR = 10
-- Pure: one in words. e: { at, name, plate (it has one), kind or why (whose Flow took it for, or why the game's shows), attack, feels, wanted, fight, came }
function O.NoBarWords(e)
    local function says(v) if v == nil then return "hidden" end return v and "yes" or "no" end
    return string.format("%s %s: %s; can you attack it: %s, its reaction to you: %s, a quest of yours wants it killed: %s, in a fight: %s%s", tostring(e.at), tostring(e.name),
        not e.plate and "the game gives it no nameplate" or e.kind and "Flow took it for " .. e.kind .. ", so its name alone" or "the game's own nameplate: " .. tostring(e.why),
        says(e.attack), e.feels and tostring(e.feels) or "hidden", says(e.wanted or false), says(e.fight or false), e.came and string.format("; a nameplate came %.0f s later", e.came) or "")
end
function O.Fights(unit) return ns.rotation.Yes(UnitAffectingCombat(unit), false) end
function O.Alive(unit) return ns.rotation.Yes(UnitExists(unit), false) and not ns.rotation.Yes(UnitIsDead(unit), false) end
local noBar, noBarAt        -- the last one, while it's your target, and when that was
function O.Targeted()
    noBar = nil
    if not O.On() or not O.Alive("target") then return end
    local plate = O.PlateOf("target")
    local rec = plate and mine[plate] or nil
    if plate and not rec then                               -- (one the game's is on: asked once more)
        for unit in pairs(units) do if not by[unit] and O.PlateOf(unit) == plate then O.Take(unit) end end
        rec = mine[plate]
    end
    if rec and not rec.f.has.bare then return end
    local k = O.Facts("target")
    if k.player or k.owned then return end                  -- (never a player's name)
    local kind, why = O.Whose(k, O.Everyone())
    if kind == "calm" and (k.feels or 0) >= 5 then return end        -- (somebody of the town: as it should be)
    local list = ns.db.plateOwn.noBar or {}
    ns.db.plateOwn.noBar = list
    noBar = { at = date and date("%d %b %H:%M:%S") or "?", name = A.Safe(O.NameOf("target")) or "a name the game hides", plate = plate and true or false, kind = rec and rec.kind or nil,
        why = not rec and why or nil, attack = k.attack, feels = k.feels, wanted = k.wanted or nil, fight = O.Fights("target") or nil }
    table.insert(list, 1, noBar)
    list[O.NO_BAR + 1] = nil
    noBarAt = GetTime()
end
ns:On("PLAYER_TARGET_CHANGED", function() safely(O.Targeted) end)
-- It has one now.
function O.Came(unit)
    if not noBar or noBar.came or noBar.plate or not ns.rotation.Yes(UnitIsUnit(unit, "target"), false) then return end
    noBar.came = GetTime() - noBarAt
end

-- (One the game won't even name to an add-on: only counted.)
ns:On("FORBIDDEN_NAME_PLATE_UNIT_ADDED", function() if O.On() then stays(O.FORBIDDEN) end end)
-- Somebody changed sides. One that's drawn hears that by itself; here are those that weren't, and everybody when it was you (PvP on).
ns:On("UNIT_FACTION", function(unit)
    if not O.On() then return end
    if unit == "player" then for u in pairs(units) do safely(O.Take, u) end
    elseif units[unit] and not by[unit] then safely(O.Take, unit) end
end)
-- Your setting of the game's: friends by name alone, or with their realm.
ns:On("CVAR_UPDATE", function(cvar)
    if (cvar == O.NAME_ONLY or cvar == O.REALM) and O.On() and O.Everyone() then O.All() end
end)
-- Health by class or green (UI/Style.lua), and the crest.
S.OnChange(function() each(function(rec) if rec.kind ~= "mob" then square(rec); color(rec) end end) end)

-- On or off for every nameplate on the screen, at once.
function O.All()
    for plate in pairs(mine) do safely(O.Give, plate) end
    if O.On() then for unit in pairs(units) do safely(O.Take, unit) end end
    ns.questMarks.Refresh()                  -- (on Flow's plate, or back over the game's)
    ns.plateThreat.Soon()
    ns.plateCombo.Again()
end
function O.Set(on)
    ns.db.plateOwn.on = on and true or false
    if on then O.broken, O.slipAt = nil, {} end
    O.All()
    ns.plateApart.Safely()
    for _, fn in ipairs(S.heard) do fn() end
end
-- key: one of O.WHOSE's.
function O.SetWhose(key)
    ns.db.plateOwn.whose = key == "enemies" and key or nil
    O.All()
    for _, fn in ipairs(S.heard) do fn() end
end
function O.WhoseTip(key)
    local d = S.Of(O.WHOSE, key)
    local off = key == "all" and ns.friendPlates.Off() or nil         -- (Everyone, while the game shows friends none: how to have them)
    return off and d.tip .. "\n" .. off or d.tip
end

-------------------------------------------------------------------------------
-- Settings, /flow plates, diagnostics
-------------------------------------------------------------------------------
O.TIP = "Each enemy as a few flat bars on its nameplate: name, health, threat, and your combo points on your target, with health and threat in numbers. While it casts, the spell has a bar over them, with the seconds left. "
    .. "At its left stands who it is: its level, in the game's colours for how hard it is for you, the game's dragon for an elite or its silver sign for a rare one, and its raid mark. At its right, what a quest of yours wants of it: kill, loot, talk or use, with your count, and Flow's (o) when it's for the step you're on. Your debuffs stay. Friends, other players and the people in a town have the same look with only what fits them, unless you choose Enemies only. With another nameplate add-on they stay off until you tick this.\nOff, the game's are back at once, with Flow's threat bar and combo points on them."
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = O.LABEL, editMode = true,
        note = "(off: the game's own)",
        tip = O.TIP .. "\nSizes and looks to try: /flow hud nameplates.",
        get = function() return O.Chosen() end,
        set = function(on) O.Set(on) end,
    })

end

function O.Lines()
    local n, st = 0, O.stats
    for _ in pairs(mine) do n = n + 1 end
    local out = { string.format("Flow's own nameplates: %s; sizes %s, combo points as %s, numbers: %s; %d on screen now, %d drawn this session", O.Chosen() and (O.broken and "on, but off until a reload" or cfg().on and "on, chosen" or "on, as Flow comes") or cfg().on == nil and "off, because of " .. tostring(O.Other()) or "off, chosen",
        (S.Mode() == "above" and "3 lines " .. S.Thin().label or "words: " .. S.Mode() .. ", " .. S.Letters().key) .. ", level " .. S.Level() .. ", gap " .. S.Gap(), S.Look(), S.Numbers() .. " as " .. S.Written(), n, st.drawn) }
    if O.broken then out[#out + 1] = "  why: " .. O.broken end
    local who, offs = st.who, ns.friendPlates.Off()
    out[#out + 1] = string.format("  whose: %s; enemies %d, enemy players %d, friendly players %d, townsfolk and pets %d%s%s", O.Everyone() and "everyone" or "enemies only", who.mob or 0, who.foe or 0, who.friend or 0, who.calm or 0,
        offs and ("; " .. offs) or "", st.stuck and ("; on one of them the signs stand under the plate: " .. st.stuck) or "")
    local left = {}
    for why, k in pairs(st.left) do left[#left + 1] = why .. " " .. k end
    table.sort(left)
    out[#out + 1] = "  left to the game: " .. (#left > 0 and table.concat(left, ", ") or "none yet")
    out[#out + 1] = string.format("  the game showed a part again before Flow looked: its name %d time(s), others %d", st.nameBack, st.back)
    out[#out + 1] = string.format("  given back %d, the game's frame gone from the plate by then %d; frames met still see-through %d; slips of Flow's %d%s", st.given, st.gone, st.dim, st.slips,
        st.lastSlip and (", the last: " .. st.lastSlip) or "")
    out[#out + 1] = string.format("  casts: %d, their times hidden %d, no seconds shown %d; hidden shares written as text: %d%s", st.casts, st.castsHidden, st.noSecs, S.wrote,
        S.refused and ("; the game refused one: " .. S.refused) or "")
    out[#out + 1] = string.format("  raid marks: %d, which one hidden %d, left to the game %d; enemies' own buffs put beyond the signs %d%s", st.marks, st.marksHidden, st.marksLeft, st.beside,
        O.stuck and ("; not any more, so the signs stand under the plate: " .. O.stuck) or "")
    local list = cfg().noBar or {}
    out[#out + 1] = "  your last targets without a health bar: " .. (#list == 0 and "none" or "")
    for _, e in ipairs(list) do out[#out + 1] = "    " .. O.NoBarWords(e) end
    for _, l in ipairs(ns.plateApart.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.castLine.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(Q.Lines()) do out[#out + 1] = l end
    out[#out + 1] = string.format("  a plate is %.0f wide; one unit is %.2f pixels here", wide(), S.PerUnit(A.Safe(UIParent:GetEffectiveScale()), GetPhysicalScreenSize and select(2, GetPhysicalScreenSize()) or nil))
    return out
end
ns.commands.plates = function(arg)
    arg = (arg or ""):lower()
    if arg == "config" or arg == "sample" then ns.editPanes.Toggle("plates") return end   -- (sample: its name until 26.53.163)
    local which = arg:match("^numbers%s+(%a+)$")
    if which then
        S.Choose("numbers", which == "target" and "mine" or which)
        ns:Print("Numbers on Flow's nameplates: " .. S.Of(S.NUMBERS, S.Numbers()).label)
        return
    end
    if arg == "on" or arg == "off" then
        O.Set(arg == "on")
        ns:Print("Flow's own nameplates: " .. arg .. (arg == "on" and " (/flow plates off brings the game's back)" or " (the game's are back; /flow plates on for Flow's)"))
        return
    end
    if arg == "everyone" or arg == "enemies" then
        O.SetWhose(arg == "enemies" and arg or "all")
        ns:Print("Flow's own nameplates: " .. (arg == "enemies" and "enemies only (everybody else's are the game's)" or "on everyone") .. (O.On() and "" or ". They're off now: /flow plates on"))
        return
    end
    for i, l in ipairs(O.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow plates on|off   /flow plates everyone|enemies (whose)   /flow plates config (the window to choose sizes and looks)   /flow plates numbers none, target or all")
end
