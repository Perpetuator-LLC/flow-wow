-------------------------------------------------------------------------------
-- Flow - Nav/LookFar.lua
-- Flow Look's key found one that's too far away (26.53.59): said on the screen, and a mark over its head.
--
-- "It'll sometimes target them, but they're too far away to cast. And so, one, it'd be nice to get a really good heads up.
-- That's what's happening. And then two, if we could like mark them, because sometimes they're above us. And so we see we
-- got a target, and we don't know where they are ... if target out of range mark, and then the user can pick the mark. And
-- I would just default to the orange circle."
--
--   Said   the mob's name and "too far", above the middle of the screen, with a sound: once for each mob, again only after
--          L.FAR_AGAIN seconds without a press at it. Never when the spell went off.
--   Mark   an add-on may not mark on Forever, a macro may (/tm: the star over people, LookKey.lua). The macro is written
--          ahead, out of a fight: with your target too far, or the only free one in sight by its nameplate, the press marks
--          it (L.MarkFor). Found by name alone, Flow learns how far it is only then: the next press marks it.
--          /tm with a mark it has already takes it off, so one with any mark, or whose mark the game hides, is never
--          marked, and each is asked for once (L.Asked). In a group the marks are the group's: none, unless you tick it.
--   Kept   whether the mob had the mark after it was asked for (L.MarkResult): nobody knows yet that Forever takes it. When
--          the game took none of three, Flow stops asking until a reload.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

local function db() return ns.db and ns.db.look end

L.FAR_AGAIN = 30     -- seconds without a press at a mob that's too far, before it's said again
L.FAR_SHOWN = 2.5    -- seconds the words stand
L.FAR_FADE = 0.5
L.MARK_AGAIN = 30    -- seconds before a mark that didn't come is asked for again
L.MARK_TRIES = 3     -- marks asked for and none there: no more this session
L.GAME_FAR = 5       -- seconds the game's own "Out of range." counts though it says the mob is in range

-------------------------------------------------------------------------------
-- Too far?
-------------------------------------------------------------------------------
-- The game says it's further than 28 yards: true; nil: nearer, or not said. Not in a fight (L.NearOf).
function L.Beyond(unit)
    if not (unit and CheckInteractDistance) or InCombatLockdown() then return nil end
    local ok, r = pcall(CheckInteractDistance, unit, 4)
    if not ok or A.Safe(r) then return nil end
    return (A.Safe(r) == false or type(r) == "nil") and true or nil   -- (hidden: neither)
end
-- Pure: a spell to throw, not your attack.
function L.IsSpell(spell) return spell ~= nil and spell ~= "" and spell ~= "Attack" and spell ~= "Auto Attack" end
-- How near a spell may be cast at the nearest (a charge, a shot): "not in range" may then mean too close.
function L.MinRange(spell)
    if not (L.IsSpell(spell) and C_Spell and C_Spell.GetSpellInfo) then return 0 end
    local ok, i = pcall(C_Spell.GetSpellInfo, spell)
    return ok and type(i) == "table" and tonumber(A.Safe(i.minRange)) or 0
end
-- Pure: the game's red words for too far, in any language (g: its own texts), or for too close.
function L.FarWord(msg, g)
    if type(msg) ~= "string" then return false end
    g = g or _G
    for _, k in ipairs({ "SPELL_FAILED_OUT_OF_RANGE", "ERR_OUT_OF_RANGE", "ERR_SPELL_OUT_OF_RANGE", "ERR_BADATTACKPOS" }) do
        if g[k] ~= nil and msg == g[k] then return true end
    end
    local low = msg:lower()
    return (low:find("out of range", 1, true) or low:find("too far away", 1, true)) ~= nil
end
function L.CloseWord(msg, g)
    if type(msg) ~= "string" then return false end
    return msg == (g or _G).SPELL_FAILED_TOO_CLOSE or msg:lower():find("too close", 1, true) ~= nil
end
-- Pure: did this press find one that's too far? f: L.PressFacts'.
function L.TooFar(f)
    if not (f.has and f.match) or f.dead or not f.enemy or f.taken then return false end
    if f.cast and not f.failed or (f.sinceCast and f.sinceCast < L.JUST_CAST) then return false end
    if f.near == 1 or L.CloseWord(f.err) then return false end
    -- (Nothing to throw: your attack. Beyond 28 yards; a few steps short in a fight isn't news.)
    if not L.IsSpell(f.spell) then return not f.fight and (f.beyond == true or (f.near == nil and L.FarWord(f.err))) end
    if L.FarWord(f.err) then return true end
    return f.range == false and not (f.fight and (f.minRange or 0) > 0)
end
-- Pure: is one in sight too far, as far as the game says? c: L.Candidates'; saidFar: { guid, at }: the last one the game
-- itself called out of range.
function L.IsFar(c, saidFar, now)
    if c.friend or c.dead or c.tapped or c.near == 1 then return false end
    if saidFar and c.guid ~= nil and c.guid == saidFar.guid and now - saidFar.at < L.GAME_FAR then return true end
    if c.inRange ~= nil then return c.inRange == false end
    return c.beyond == true
end

-------------------------------------------------------------------------------
-- The mark
-------------------------------------------------------------------------------
L.MARKS = { "yellow star", "orange circle", "purple diamond", "green triangle", "pale moon", "blue square", "red cross", "white skull" }
L.FAR_MARK = 2   -- the orange circle
function L.MarkIcon(n, size) return string.format("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_%d:%d|t", n, size or 14) end
function L.GuidOf(unit)
    local ok, g = pcall(UnitGUID, unit)
    return ok and A.Safe(g) or nil
end
-- A unit's raid mark: 1 to 8, nil: none, false: the game doesn't say.
function L.MarkOf(unit)
    if not (unit and GetRaidTargetIndex) then return false end
    local ok, m = pcall(GetRaidTargetIndex, unit)
    if not ok then return false end
    local v = tonumber(A.Safe(m))
    if v then return v > 0 and v or nil end
    if type(m) == "nil" then return nil end
    return false
end
-- The mark you chose (0: none). d: Flow Look's saved data.
function L.FarMark(d)
    d = d or db() or {}
    local n = tonumber(d.farMark) or L.FAR_MARK
    return (n == 0 or L.MARKS[n]) and n or L.FAR_MARK
end
function L.Grouped()
    local function yes(fn) return fn ~= nil and A.Safe(fn()) == true end
    return yes(IsInGroup) or yes(IsInRaid)
end
-- Is there a mark to put on now?
function L.MarksOn()
    local d = db() or {}
    return L.FarMark(d) > 0 and not L.markNever and (d.farGroup == true or not L.Grouped())
end
local function keyOf(c) return tostring(c.guid or c.name) end
-- Pure: was this one asked for already? a: what's kept of it ({ at, got, target }).
function L.WasAsked(a, c, now)
    if not a then return false end
    if a.got then return true end   -- (it had it: whoever took it off wants it off)
    if now - a.at >= L.MARK_AGAIN then return false end
    return a.target or not c.isTarget   -- (by its nameplate nothing came: once more as your target)
end
L.asked = {}
-- Pure: the one to mark with the next press, or nil: your own target while it's kept, else the only free one in sight (with
-- two, the name could find either). pick: L.PickMob's; o: { asked = { [guid] = ... }, saidFar, now }
function L.MarkFor(pick, cands, o)
    if not pick then return nil end
    local one, free = nil, 0
    for _, c in ipairs(cands) do
        if pick.how == "keep" then
            if c.isTarget then one, free = c, 1 end
        elseif not (c.isTarget or c.dead or c.tapped or c.friend) then
            one, free = c, free + 1
        end
    end
    if free ~= 1 or one.mark ~= nil or not L.IsFar(one, o.saidFar, o.now) or L.WasAsked(o.asked[keyOf(one)], one, o.now) then return nil end
    return one
end
-- For the macro as it's written now. fightBegins: the lines are for a fight. -> { unit, mark, guid, name, target } or nil
function L.MarkNow(pick, cands)
    if L.fightBegins or not L.MarksOn() then return nil end
    local c = L.MarkFor(pick, cands, { asked = L.asked, saidFar = L.saidFar, now = GetTime() })
    return c and { unit = c.unit, mark = L.FarMark(), guid = c.guid, name = c.name, target = c.isTarget or nil } or nil
end
-- Pure: what tells one from another (L.Watch writes the macro again when it changes).
function L.MarkKey(m) return m and (m.unit .. ":" .. keyOf(m) .. ":" .. m.mark) or nil end
-- The macro's line for it (L.KeyBody).
function L.MarkLine(m)
    return m.target and ("/tm [nocombat,harm]" .. m.mark) or string.format("/tm [@%s,nocombat,harm]%d", m.unit, m.mark)
end

-- A press began, and its macro has the mark's line: asked for once, so the lines are written again without it as the press
-- ends (a second /tm would take it off). c: L.StartPress's record.
function L.NoteAsk(c)
    local m = L.macroMark
    if not m or c.combat then return end
    L.macroMark = nil
    local n = 0
    for _ in pairs(L.asked) do n = n + 1 end
    if n > 50 then L.asked = {} end
    L.asked[keyOf(m)] = { at = GetTime(), target = m.target }
    c.mark, L.markAsk = m, { m = m, press = c }
    L.applyDue = true
    local log = L.MarkLog(m)
    if log then log.asked = log.asked + 1 end
    if C_Timer and C_Timer.After then
        local ask = L.markAsk
        C_Timer.After(1, function() if L.markAsk == ask then pcall(L.MarkResult, true) end end)
    end
end
-- What came of the marks, over reloads: { target = { asked, had, no }, plate = the same }.
function L.MarkLog(m)
    local d = db()
    if not d then return nil end
    d.marks = d.marks or {}
    local kind = m.target and "target" or "plate"
    d.marks[kind] = d.marks[kind] or { asked = 0, had = 0, no = 0 }
    return d.marks[kind]
end
-- Pure: a miss's line gets what came of its press's mark. e: L.AddMiss's; got: true, false, nil (not known yet).
function L.MissMark(e, got)
    if got == nil then e.marks = (e.marks or 0) + 1
    elseif got then e.marksHad = (e.marksHad or 0) + 1
    else e.marksNo = (e.marksNo or 0) + 1 end
end
-- Has it the mark now? last: a second after the press, the last look. -> true, false, nil (not known)
function L.MarkResult(last)
    local a = L.markAsk
    if not a then return nil end
    local m, now, hid = a.m, false, false
    for _, unit in ipairs({ "target", m.unit }) do
        local g = L.GuidOf(unit)
        if g ~= nil and g == m.guid then now = L.MarkOf(unit); hid = now == false; break end
    end
    -- (26.53.278) Only one that surely had none is asked for, and the game hides a mark it has: hidden now is there now.
    if now ~= m.mark and not hid and not last then return nil end
    L.markAsk = nil
    local got
    if now == m.mark or hid then got = true elseif now == nil then got = false end   -- (another mark, or it's out of sight: not known)
    a.press.markHad = got
    if got == nil then return nil end
    local log = L.MarkLog(m)
    if log then
        if got then log.had = log.had + 1 else log.no = log.no + 1 end
    end
    if a.press.miss then L.MissMark(a.press.miss, got) end
    if got then
        L.markWorked = true
        if L.asked[keyOf(m)] then L.asked[keyOf(m)].got = true end
    else
        L.markFails = (L.markFails or 0) + 1
        if L.markFails >= L.MARK_TRIES and not L.markWorked then L.markNever = true end
    end
    return got
end

-------------------------------------------------------------------------------
-- Said on the screen
-------------------------------------------------------------------------------
-- Pure: the line under the name. has: its mark now (1 to 8); coming: the next press puts this one on.
function L.FarWords(has, coming)
    if has then return "It has the " .. L.MARKS[has] .. " over its head." end
    if coming then return "Press again: the " .. L.MARKS[coming] .. " goes over its head." end
    return nil
end
-- Pure: say it? last: the last press at this one that was too far.
function L.SayFar(last, now) return not last or now - last >= L.FAR_AGAIN end
local band
local function paint(name, line)
    band.name:SetText(name .. ": too far")
    band.line:SetText(line or "")
    local w = math.max(band.name:GetStringWidth() or 0, line and band.line:GetStringWidth() or 0)
    band:SetSize(w + 80, line and 52 or 36)
end
-- Its own words, no window: nothing of the game's, the mouse goes through, and it may show in a fight.
function L.ShowFar(name, line)
    if not band then
        band = ns.errorBand.Make("FlowLookFar")
        band:SetPoint("CENTER", UIParent, "CENTER", 0, 130)
        for _, t in ipairs({ band.left, band.mid, band.right }) do t:SetAlpha(0.6) end
        band.name = band:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        band.name:SetPoint("TOP", 0, -6)
        band.line = band:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        band.line:SetPoint("TOP", band.name, "BOTTOM", 0, -3)
        ns.perf.SetOnUpdate(band, function(self, dt)
            self.left_ = self.left_ - dt
            if self.left_ <= 0 then self:Hide() else self:SetAlpha(math.min(1, self.left_ / L.FAR_FADE)) end
        end, 0.05)
    end
    paint(name, line)
    band.said, band.left_ = name, L.FAR_SHOWN
    band:SetAlpha(1)
    band:Show()
    L.FarSound()
    return band
end
function L.FarSound() pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175) end
L._far = function() return band end   -- (tests)
-- The one a press found too far: your target, or with none the one in sight that's too far to go for. f: L.PressFacts'.
-- -> { name, guid, unit, target }, or nil
function L.FarOne(f)
    if f.has and f.match and not f.dead then return L.TooFar(f) and { name = f.name, guid = f.guid, unit = "target", target = true } or nil end
    local w = L.watch
    if f.fight or not w or (f.cast and not f.failed) or (f.has and not f.match and f.enemy and not f.dead) then return nil end
    local far
    for _, c in ipairs((L.Candidates(w.names, w.exact, w.spell))) do
        if not (c.isTarget or c.dead or c.tapped or c.friend) then
            if not L.IsFar(c, nil, 0) then return nil end   -- (one in reach: it isn't that)
            far = far or c
        end
    end
    return far
end
L.farSaid = {}
-- A press is read (twice: a moment after it, and as it ends). -> true when it found one too far, said now or before.
function L.CheckFar(f)
    local one = L.FarOne(f)
    if not one then return false end
    local now, key = GetTime(), keyOf(one)
    -- (In range by its own word, "Out of range." all the same: at the edge the game's red words are right.)
    if one.target and one.guid and L.FarWord(f.err) and not f.fight then
        L.saidFar = { guid = one.guid, at = now }
        L.Ask()
    end
    local last = L.farSaid[key]
    if not last then
        for k, at in pairs(L.farSaid) do if now - at >= L.FAR_AGAIN then L.farSaid[k] = nil end end
    end
    L.farSaid[key] = now
    if not L.SayFar(last, now) then return true end
    local mark = L.macroMark
    L.farOne = one
    L.ShowFar(one.name, L.FarWords(L.MarkOf(one.unit) or nil, not f.fight and mark and keyOf(mark) == key and mark.mark or nil))
    return true
end
-- A mark came or went: whether ours did, and the words while they stand.
ns:On("RAID_TARGET_UPDATE", function()
    L.MarkResult()
    local one = L.farOne
    if not (one and band and band:IsShown() and band.said == one.name) then return end
    local has = one.guid ~= nil and L.GuidOf(one.unit) == one.guid and L.MarkOf(one.unit) or nil
    if has then paint(one.name, L.FarWords(has)) end
end)

-------------------------------------------------------------------------------
-- The setting, in Flow Look's menu and in Flow Settings; the diagnostics
-------------------------------------------------------------------------------
L.MARK_CHOICE = "Mark one that's too far away"
L.MARK_TIP = "When Flow Look's key finds a mob your tag spell can't reach, its next press puts this mark over its head, so you see where it "
    .. "stands; the same press, if you had it targeted or saw its nameplate. Never on one that has a mark. Out of a fight only. Not tested in the game yet."
function L.SetFarMark(n)
    local d = db()
    if not d then return end
    d.farMark = n ~= L.FAR_MARK and n or nil
    L.markNever, L.markFails = nil, nil   -- (you're trying it: Flow does too)
    L.Ask()
end
function L.MarkRows()
    local parts = { function() return { title = true, text = L.MARK_CHOICE } end }
    for n = 0, #L.MARKS do
        parts[#parts + 1] = function()
            local words = n == 0 and "None" or (L.MARKS[n]:sub(1, 1):upper() .. L.MARKS[n]:sub(2) .. " " .. L.MarkIcon(n))
            local it = ns.menu.Radio("look", L.MARK_CHOICE, words, function() return L.FarMark() == n end, function() L.SetFarMark(n) end, L.MARK_TIP)
            it.face = n > 0 and L.MarkIcon(n) or nil
            return it
        end
    end
    parts[#parts + 1] = function()
        local function on() return (db() or {}).farGroup == true end
        return { kind = "look", text = "In a group too", stay = true, checked = on(), refresh = function(it) it.checked = on() end,
            tip = "Off: in a group or a raid Flow Look puts no mark on a mob; those are the group's. A group shares its eight marks: a new one takes it off whoever had it.",
            func = function()
                local d = db()
                if d then d.farGroup = not d.farGroup or nil end
                L.Ask()
            end }
    end
    return ns.menu.SafeRows(parts, "look")
end
-- Pure: a kept miss's words about its marks ("": none was asked for).
function L.MissMarks(e)
    if (e.marks or 0) == 0 then return "; no mark asked for" end
    return string.format("; a mark asked for %d time(s): it had it after %d, not after %d", e.marks, e.marksHad or 0, e.marksNo or 0)
end
function L.FarLines()
    local d = db() or {}
    local n = L.FarMark(d)
    local out = { string.format("  one that's too far away gets: %s; in a group: %s%s", n > 0 and "the " .. L.MARKS[n] or "no mark", d.farGroup and "too" or "none",
        L.markNever and "; the game took none of " .. L.MARK_TRIES .. " this session: no longer asked for" or "") }
    for _, k in ipairs({ "target", "plate" }) do
        local g = (d.marks or {})[k]
        out[#out + 1] = string.format("    asked for on %s: %s", k == "target" and "your target" or "one in sight, by its nameplate",
            g and string.format("%d time(s); it had it after %d, not after %d, not known %d", g.asked, g.had, g.no, g.asked - g.had - g.no) or "never yet")
    end
    return out
end
