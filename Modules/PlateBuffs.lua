-------------------------------------------------------------------------------
-- Flow - PlateBuffs.lua
-- (26.53.283) The buffs you've put on other players, on their nameplates: "I don't want to see that for a bunch of people around me. It might be better if
-- we just showed it when it's about to expire." At the right of the bars, one icon with the time left: the buff of yours that runs out first.
--
-- WHEN is the rule the key goes by too (E.DueAt, Rotation/Engine.lua): the sign comes the moment the key would cast it again. Only what Flow gives
-- others for your class (def.groupBuffs), so a heal over time is never "running out".
--
--   due      only then; the game's own list there is out of sight (alpha, with its other parts: PlateOwn.lua, O.Clear)
--   always   the game's own list, moved to the right. By the game's code it has only what you or your pet cast on them, two at most, and nothing on pets
--   off      neither
--
-- WHAT THE GAME HIDES. In a fight it may keep somebody's buffs to itself. Then Flow goes by what it read before, or by what you cast on them (E.buffMemory); with
-- neither there's no sign, and the diagnostics count it.
--
-- WORK. A nameplate is read once as it comes. After that only one with a buff of yours, at most once a second, and anybody in the moments after you cast one: a busy
-- town is one comparison for each event. One clock, a look a second, runs only while somebody on the screen has a buff of yours.
-- An error in here is the extra "buffs" (O.EXTRAS): this alone goes off, and the game's list is back where it was.
-------------------------------------------------------------------------------

local _, ns = ...
local A, E = ns.api, ns.rotation
local O, S, Q = ns.plateOwn, ns.plateSlim, ns.plateSquare
local PB = {}
ns.plateBuffs = PB

PB.LABEL = "Your buffs on others"
PB.CHOICES = {
    { key = "due", label = "Running out", tip = "A buff of yours on somebody of your side, at the right of the nameplate with the time left. It comes when your Buffs key would cast it again: with a tenth of its time left, half a minute to two minutes." },
    { key = "always", label = "Always", tip = "The game's own icons at the right: what you've put on them, all the time. No icon means they need it." },
    { key = "off", label = "Off", tip = "No buffs on your side's nameplates." },
}
function PB.Mode() return S.Of(PB.CHOICES, ns.db and ns.db.plateOwn and ns.db.plateOwn.buffs).key end
function PB.Set(key)
    ns.db.plateOwn.buffs = S.Of(PB.CHOICES, key).key
    O.All()
    for _, fn in ipairs(S.heard) do fn() end
end
function PB.Hides() return PB.Mode() ~= "always" end

PB.EVERY = 1               -- seconds between two looks
PB.AFTER = 3               -- seconds after a cast of yours in which anybody may have got it
PB.LEAST, PB.MOST, PB.APART = 14, 18, 2     -- the icon's height, and its distance from what stands before it
PB.ICON = 25               -- how high the game's icons are, where it doesn't say
function PB.NewStats() return { read = 0, hidden = 0, memory = 0, unknown = 0, shown = 0, looks = 0, right = 0 } end
PB.stats, PB.castAt = PB.NewStats(), -math.huge
PB.watch, PB.dirty = {}, {}          -- the nameplates with a buff of yours; those to be read again
PB.taken = 0
-- (A test starts with nobody having a buff of yours. PB.stand: { [unit] = { hidden = bool, has = { [name] = when it ends } } }; nil: the game's.)
ns:Register("testAside", "nameplates, your buffs", {
    of = function() return PB end, keep = { "stats", "castAt", "stand" }, empty = { "watch", "dirty" },
    start = function(t) t.stats, t.castAt, t.stand = t.NewStats(), -math.huge, {} end,
})
-- (One that drew everybody anew has had yours read as nobody's.)
ns:Register("testAside", "nameplates, your buffs again", { take = function() return PB.taken end, back = function(was) if PB.taken ~= was then PB.Again() end end })

-------------------------------------------------------------------------------
-- What they have of yours
-------------------------------------------------------------------------------
-- The game's word. out: { [name] = when it ends } (0: never), filled again. -> out, and whether it kept something to itself
function PB.Mine(unit, out)
    wipe(out)
    if PB.stand then
        local s = PB.stand[unit] or {}
        for name, ends in pairs(s.has or {}) do out[name] = ends end
        return out, s.hidden or false
    end
    for i = 1, 40 do
        local how, name, ends = A.AuraAt(unit, i, "HELPFUL|PLAYER")
        if how == "over" then return out, false end
        if how == "refused" or name == nil then return out, true end
        out[name] = ends or false                            -- (false: there, its end hidden)
    end
    return out, false
end
-- Pure: the buffs of yours with an end. spots: AC.Gives'; own, hid: PB.Mine's; memory: { [spell] = when you cast it on them } or nil; before: what was
-- known of the same person. -> { { spell, ends, lasts, due } } or nil, and how it's known: "read", "memory" or "unknown" (hidden, and nothing to go by)
function PB.Known(spots, own, hid, memory, before, now)
    local out, how
    for _, spot in ipairs(spots) do
        local best, covered
        for _, rule in ipairs(spot.rules) do
            local ends
            for _, name in ipairs(rule.aura or { rule.spell }) do
                if own[name] ~= nil then covered = own[name] ~= false; ends = own[name] or nil end
            end
            if not ends and (hid or covered == false) and memory and memory[rule.spell] then
                ends = memory[rule.spell] + E.Lasts(rule)
                how = "memory"
            end
            if ends and ends > now and not (best and best.ends >= ends) then
                best = { spell = rule.spell, ends = ends, lasts = E.Lasts(rule), due = E.DueAt(rule) }
            end
        end
        if not best and (hid or covered == false) then
            for _, b in ipairs(before or {}) do
                for _, rule in ipairs(spot.rules) do if b.spell == rule.spell and b.ends > now then best, how = b, "memory" end end
            end
        end
        if not best and covered == false then how = how or "unknown" end
        if best then out = out or {}; out[#out + 1] = best end
    end
    return out, how or hid and "unknown" or "read"
end
-- Pure: the one to show now: of those that are due the first to run out. -> it, or nil; and whether any still runs
function PB.Pick(known, now)
    local pick, runs
    for _, b in ipairs(known or {}) do
        local left = b.ends - now
        if left > 0 then
            runs = true
            if left <= b.due and not (pick and pick.ends <= b.ends) then pick = b end
        end
    end
    return pick, runs or false
end

-------------------------------------------------------------------------------
-- The icon
-------------------------------------------------------------------------------
-- Pure: how high, and how far its foot is under the health bar's top. L: S.Lay's: from the name's line to the bar's foot, if that's high enough.
function PB.Size(L, k)
    local foot = L.health + L.edge
    local all = L.above + foot
    local size = Q.Whole(math.max(PB.LEAST, math.min(PB.MOST, all)), k)
    return size, size > all and foot + (size - all) / 2 or foot
end
function PB.Stand(f, past)
    local b, AR = f.gives, ns.auraArea
    local size, foot = PB.Size(f.lay, f.k)
    local x = past > 0 and past + PB.APART or S.PAST + f.lay.edge
    local scale = size / AR.BASE
    b:SetScale(scale)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", f, "TOPRIGHT", (x - f.inset) / scale, -foot / scale)
    if b.cd then ns.iconTime.Show(b.cd, size, f.k) end
    return x + size
end
local function stand(f, past)
    if not f.extra then return PB.Stand(f, past) end
    local ok, at = f.extra("buffs", PB.Stand, f, past)
    return ok and at or past
end
-- What a drawing shows at its right. b: one of PB.Known's, or nil: nothing
function PB.Sign(f, b)
    local icon = f.gives
    if not b then
        if icon and icon:IsShown() then icon:Hide(); S.Beyond(f, nil) end
        return
    end
    if not icon then
        icon = CreateFrame("Frame", nil, f)
        f.gives = icon
        ns.auraArea.Parts(icon)
        -- (Without the shade that turns: on a buff with a tenth left it would cover the whole icon.)
        if icon.cd then
            for _, what in ipairs({ "SetDrawSwipe", "SetDrawEdge", "SetDrawBling" }) do if icon.cd[what] then icon.cd[what](icon.cd, false) end end
        end
    end
    icon.tex:SetTexture(select(2, A.SpellInfo(b.spell)) or b.icon or ns.auraArea.QUESTION)
    if icon.cd then icon.cd:SetCooldown(b.ends - b.lasts, b.lasts) end
    icon:Show()
    S.Beyond(f, stand)
end

-------------------------------------------------------------------------------
-- On the real ones
-------------------------------------------------------------------------------
local clock = CreateFrame("Frame")
clock:Hide()
PB._clock = clock
local function wake() clock:SetShown(next(PB.watch) ~= nil or next(PB.dirty) ~= nil) end

local own = {}
function PB.Read(rec, now)
    local st = PB.stats
    PB.dirty[rec] = nil
    local guid = A.Safe(UnitGUID(rec.unit))
    local _, hid = PB.Mine(rec.unit, own)
    local how
    rec.known, how = PB.Known(ns.frameActs.Gives(), own, hid, guid and E.buffMemory[guid], guid and rec.knownOf == guid and rec.known or nil, now)
    rec.knownOf, rec.hidden = guid, hid
    st.read = st.read + 1
    if hid then st.hidden = st.hidden + 1 end
    if how ~= "read" then st[how] = st[how] + 1 end
    PB.watch[rec] = rec.known and true or nil
end
function PB.Look(rec, now)
    local b, runs = PB.Pick(rec.known, now)
    if not runs then rec.known, PB.watch[rec] = nil, nil end
    local ends = b and b.ends or nil
    if rec.signOf == (b and b.spell) and rec.signEnds == ends then return end
    if b and rec.signOf ~= b.spell then PB.stats.shown = PB.stats.shown + 1 end
    rec.signOf, rec.signEnds = b and b.spell, ends
    PB.Sign(rec.f, b)
end
local function anew(rec, now) PB.Read(rec, now); PB.Look(rec, now) end

-- The game's own list at the right, and back. (It has one point, by its right end: with two it would be pulled long.)
local function right(rec)
    local list, to = O.Buffs(rec), rec.uf[O.BUFFS_AT[2]]
    if not list or type(to) ~= "table" or not O.May(list) then return end
    rec.listed = { list, to }
    list:ClearAllPoints()
    list:SetPoint("LEFT", S.Edge(rec.f, "far"), "RIGHT", 3, 0)
    PB.stats.right = PB.stats.right + 1
end
local function left(rec)
    local at, to = rec.listed, O.BUFFS_AT
    if not at then return end
    rec.listed = nil
    at[1]:ClearAllPoints()
    at[1]:SetPoint(to[1], at[2], to[3], to[4], to[5])
end
-- What the game shows a friend is held by (a stun) stands at the right as well: how much further out, for two of its icons.
function PB.Room(rec)
    if rec.kind ~= "friend" or PB.Hides() or O.Down("buffs") then return 0 end
    local list = O.Buffs(rec)
    return list and 2 * ((tonumber(A.Safe(list.fixedHeight)) or PB.ICON) + 4) or 0
end

-- A friend's nameplate is Flow's now (PlateOwn.lua), or not any more.
function PB.Take(rec)
    local mode = PB.Mode()
    PB.taken = PB.taken + 1
    if rec.only or mode == "off" then return end
    if mode == "always" then right(rec) return end
    anew(rec, GetTime())
    pcall(rec.ev.RegisterUnitEvent, rec.ev, "UNIT_AURA", rec.unit)
    wake()
end
function PB.Away(rec)
    PB.watch[rec], PB.dirty[rec] = nil, nil
    rec.known, rec.knownOf, rec.hidden, rec.signOf, rec.signEnds = nil, nil, nil, nil, nil
    wake()
    left(rec)
    PB.Sign(rec.f, nil)
end

-- Every one to be read again, and with `all` every one that runs looked at.
local function look(all)
    local now = GetTime()
    PB.stats.looks = PB.stats.looks + 1
    for rec in pairs(PB.dirty) do anew(rec, now) end
    if all then for rec in pairs(PB.watch) do PB.Look(rec, now) end end
    wake()
end
local function soon() O.Extra("buffs", look) end
function PB.Now() O.Extra("buffs", look, true) end
ns.perf.SetOnUpdate(clock, PB.Now, PB.EVERY)
-- Something on them changed: of interest where a buff of yours is (or was hidden), and just after you cast one. At once where a sign is shown or may
-- have to go; the rest waits for the clock. (What the game hides in a fight it goes on hiding till the end of it.)
function PB.Heard(rec)
    local cast = GetTime() - PB.castAt < PB.AFTER
    if not (cast or rec.known or rec.hidden) then return end
    if rec.hidden and not cast and InCombatLockdown() then return end
    PB.dirty[rec] = true
    if cast or rec.signOf then ns.perf.Soon("nameplates: your buffs on others", soon) else wake() end
end
-- pass: a test for each; nil: all of them
local function again(pass)
    if PB.Mode() ~= "due" or O.Down("buffs") then return end
    local any
    for _, rec in pairs(O._mine) do
        if rec.kind == "friend" and not rec.only and (not pass or pass(rec)) then PB.dirty[rec], any = true, true end
    end
    if any then ns.perf.Soon("nameplates: your buffs on others", soon) end
end
PB.Again = again
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, id)
    if unit ~= "player" or PB.Mode() ~= "due" then return end
    local name = A.SpellInfo(A.Safe(id) or 0)
    if not name then return end
    for _, spot in ipairs(ns.frameActs.Gives()) do
        for _, rule in ipairs(spot.rules) do
            if rule.spell == name then
                PB.castAt = GetTime()
                -- (Where the game hides it, nothing else tells: by then what you cast is remembered.)
                again(function(rec) return rec.hidden or rec.known ~= nil end)
                return
            end
        end
    end
end)
ns:On("PLAYER_REGEN_ENABLED", function() again(function(rec) return rec.hidden end) end)
ns:On("SPELLS_CHANGED", function()
    ns.perf.Soon("nameplates: your spells", function() ns.frameActs.Forget(); again() end)
end)

-- A sample: { spell, icon, left, lasts } or nil.
function PB.Sample(f, row)
    if not row or PB.Mode() == "off" then PB.Sign(f, nil) return end
    PB.Sign(f, { spell = row.spell, icon = row.icon, ends = GetTime() + row.left, lasts = row.lasts })
end

function PB.Lines()
    local st, gives, n = PB.stats, {}, 0
    for _, spot in ipairs(ns.frameActs.Gives()) do
        for _, rule in ipairs(spot.rules) do gives[#gives + 1] = string.format("%s from %d s", rule.spell, E.DueAt(rule)) end
    end
    for _ in pairs(PB.watch) do n = n + 1 end
    return {
        string.format("  your buffs on others: %s; yours to give, and when they're due: %s; the game's own list for friends: %s (1: buffs)", PB.Mode(), #gives > 0 and table.concat(gives, ", ") or "none",
            tostring(O.Setting("nameplateFriendlyPlayerAuraDisplay"))),
        string.format("    friends read %d time(s), hidden by the game %d: then by what was read or cast before %d, nothing known %d; signs shown %d; running on %d now; looks %d; the game's list put at the right %d",
            st.read, st.hidden, st.memory, st.unknown, st.shown, n, st.looks, st.right),
    }
end
