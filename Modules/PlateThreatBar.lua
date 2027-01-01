-------------------------------------------------------------------------------
-- Flow - PlateThreatBar.lua
-- (26.52.88) A threat bar under each enemy's health bar.
-- (26.53.87) Slim, no words, and it shows the tank's threat too: "I want to see how much threat the tank has on each
-- mob, so I know which one I can hit." One picture for every role, two bars on one track:
--
--   the blue bar behind   the tank's threat on this mob (yours, while you're the tank). Every mob's is drawn to one
--                         scale, so the longest blue is the mob the tank has most on.
--   the bar in front      yours; while you're the tank, the closest of the others'. It runs along the blue: where the
--                         blue ends the mob turns. Green, orange from P.WARN, red-orange from P.HIGH; from there on
--                         what's left of the track is tinted too, so a short blue warns as clearly as a long one.
--
--   "hold"   you're the tank, it's on you         blue: yours. In front: the closest of the others
--   "lost"   you're the tank, it's on another     red: theirs. In front, blue: yours, getting it back
--   "pull"   you're not, the tank has it          blue: the tank's. In front: yours
--   "loose"  you're not, the tank hasn't got it   blue: the tank's, an empty track when they haven't touched it. In
--                                                 front: yours, on the same scale; red-orange when you're past whoever
--                                                 has it
--   "onyou"  you're not, it's on you              red: yours, a red edge and a flashing track. In front, blue: the tank's
--
-- THE SCALE. In dungeons the game hides threat ("secret" values): a number can be handed to a bar, never compared,
-- added or tested. So "the most the tank has on any mob" can't be worked out, nor a scale fitted to it. The track's
-- end is a fixed amount by your level instead (B.Top): the game's own bar divides by it, hidden or not, and it's the
-- same for every mob. Its weakness: two mobs past it are both full, and at the pull all are short. "Full" reads as
-- "plenty there". (The other ways: the share of the holder's threat is 100 for every mob the tank holds, which says
-- nothing about how much; a curve needs untainted code to read a hidden number.)
-- The bar in front needs no scale: the game's scaled share (100 = the mob turns) fills a bar as long as the blue.
--
-- WHO HAS IT is read with UnitThreatSituation, which this game leaves readable for you and your group (every sample
-- of four dungeons, December). Should it be hidden: a tank is taken to hold, anyone else to be under the tank, and the
-- diagnostics count how often.
--
-- THE COLOUR of a hidden share comes from bars whose range is a hair wide: from 89.9 to 90 such a bar is empty or
-- full, so it covers the front bar in red-orange just when the share is there. Nothing is compared.
--
-- ROOM. The game keeps room for a cast bar under the health bar (18 of its units, 14 in the classic look); the bar,
-- its edge and the combo dots need 16, without the dots 8. So nothing grows. While a mob casts, the bar stands on the bottom edge inside
-- the health bar, and the cast bar is left alone. (Telling the game a plate's real size was looked at and left out:
-- docs/proposals/NAMEPLATES.md.)
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local B = {}
P.bar = B

B.HEIGHT, B.TARGET_HEIGHT, B.DROP = 4, 5, 2       -- the bar, on your target; the gap under the health bar
B.COLORS = {
    green  = { 0.20, 0.75, 0.25 },
    orange = { 1.00, 0.62, 0.05 },
    red    = { 1.00, 0.32, 0.05 },        -- (red-orange: close to turning)
    blue   = { 0.20, 0.48, 0.95 },
    taken  = { 0.85, 0.06, 0.10 },        -- (someone has it who shouldn't)
    track  = { 0.06, 0.06, 0.08 },
    warn   = { 0.42, 0.24, 0.02 },        -- the rest of the track from P.WARN
    alert  = { 0.52, 0.12, 0.02 },        -- and from P.HIGH
    line   = { 0.00, 0.00, 0.00 },        -- the edge when nothing is wrong
    alarm  = { 1.00, 0.12, 0.12 },        -- and when it is
    glow   = { 0.60, 0.00, 0.00 },        -- the track, flashing
}
B.DIMMED = 0.72                           -- other enemies' bars beside your target's
B.DIM = {}
for k, c in pairs(B.COLORS) do B.DIM[k] = { c[1] * B.DIMMED, c[2] * B.DIMMED, c[3] * B.DIMMED } end

-- The game's calls, each through one of Flow's own (the self-tests stand in for these, never for the game's: taint).
function B.Hidden(v) return issecretvalue ~= nil and issecretvalue(v) end
function B.Ask(who, unit) return pcall(UnitDetailedThreatSituation, who, unit) end
function B.AskState(who, unit)
    if not UnitThreatSituation then return false end
    return pcall(UnitThreatSituation, who, unit)
end
function B.AskLead(unit)
    if not UnitThreatLeadSituation then return false end
    return pcall(UnitThreatLeadSituation, "player", unit)
end
function B.InFight(unit) return ns.rotation.Yes(UnitAffectingCombat(unit), true) end
local function isSecret(v) return B.Hidden(v) end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- The threat that fills the track. Threat is about damage (read in fights: 119 for some 119 done), and what a tank
-- builds on a mob over its life goes with the mob's health, which goes with the square of the level. 1950 at 42,
-- 3950 at 60: some fifteen seconds of a bear's.
function B.Top(level)
    level = tonumber(level) or 60
    return math.max(100, math.floor(1.1 * level * level / 50 + 0.5) * 50)
end
function B.Band(pct)
    pct = pct or 0
    if pct >= P.HIGH then return "red" end
    if pct >= P.WARN then return "orange" end
    return "green"
end
-- What a mode looks like. -> the bar behind, the one in front ("bands": by the share), the edge, flashing?,
-- does the front one run along the one behind (else along the whole track)?
function B.Style(mode, past)
    if mode == "lost" then return "taken", "blue", "alarm", false, true end
    if mode == "onyou" then return "taken", "blue", "alarm", true, true end
    if mode == "loose" then return "blue", past and "red" or "green", "line", false, false end
    return "blue", "bands", "line", false, true
end
-- UnitThreatLeadSituation as a share, for a raid's tank (nobody else is asked there): 0 nobody near, 3 lost.
function B.LeadShare(lead)
    if lead == nil then return nil end
    return lead >= 3 and 100 or lead == 2 and P.HIGH or lead == 1 and P.WARN or 0
end
-- How see-through a bar of Flow's is on a plate the game draws at `alpha`. The game draws every plate but your target's
-- at 0.6, and layers that let each other through turn red into mud. One behind a wall is fainter still, and stays so.
B.PLATE_ALPHA = 0.6
function B.Alpha(alpha)
    if type(alpha) ~= "number" or alpha >= B.PLATE_ALPHA - 0.1 then return 1 end
    return math.max(0, alpha / B.PLATE_ALPHA)
end

-------------------------------------------------------------------------------
-- What the game said and refused, for the diagnostics
-------------------------------------------------------------------------------
B.MODES = { "hold", "lost", "pull", "loose", "onyou" }
B.seen = {}
for _, m in ipairs(B.MODES) do B.seen[m] = { n = 0, hidden = 0, tank = 0, none = 0, full = 0, empty = 0, front = 0 } end
B.stateHidden, B.stateRead, B.most, B.mostOf = 0, 0, 0, 0
B.failed = {}       -- a call of the game's -> { n, why }
local function failed(what, err)
    local f = B.failed[what]
    if f then f.n = f.n + 1 else B.failed[what] = { n = 1, why = tostring(err):sub(1, 120) } end
end

-- (26.53.28) The only way a number the game may hide reaches a bar. v: that number; the rest: what the call is
-- given. -> true, or false and why: refused, which is remembered and not tried again.
-- Refused is only this: the game's own call failed, and the value was hidden. Whatever else goes wrong is an error of
-- Flow's, raised as one. (28 Dec: a slip in the bars' own code was taken for "the game refuses a hidden value", and the
-- bars were off for the rest of the dungeon.)
function B.Give(call, v, ...)
    local ok, err = pcall(call, ...)
    if ok then return true end
    if isSecret(v) then return false, err end
    error(err, 2)
end

-------------------------------------------------------------------------------
-- One mob: what the game says
-------------------------------------------------------------------------------
-- Is `who` on this mob's list, and is it on them? -> on it?, holds it? (nil: hidden), the game's 0 to 3 (nil: hidden)
function B.State(who, unit)
    local ok, s = B.AskState(who, unit)
    if ok and not isSecret(s) then
        B.stateRead = B.stateRead + 1
        if type(s) ~= "number" then return false, false, nil end
        return true, s >= 2, s
    end
    if ok then B.stateHidden = B.stateHidden + 1 elseif UnitThreatSituation then failed("UnitThreatSituation", s) end
    local okD, tanking, status = B.Ask(who, unit)
    if not okD then failed("UnitDetailedThreatSituation", tanking) return false, false, nil end
    if isSecret(status) then
        if isSecret(tanking) or tanking == nil then return true, nil, nil end
        return true, tanking and true or false, nil
    end
    if type(status) ~= "number" then return false, false, nil end
    return true, status >= 2, status
end
-- Their figures on it. -> the share of what turns it (0 to 100 and over), the threat itself; either may be hidden or nil
local function figures(who, unit)
    local ok, _, _, scaled, raw, threat = B.Ask(who, unit)
    if not ok then failed("UnitDetailedThreatSituation", _) return nil, nil end
    if isSecret(scaled) or scaled ~= nil then return scaled, threat end
    return raw, threat
end
local function has(v) return isSecret(v) or v ~= nil end

-- Who of those asked has it, and is any of them on its list? Counted when who the tank is hangs on it (PlateTank.lua).
local function holder(unit, o)
    local who, any = nil, false
    for _, u in ipairs(o.units) do
        local on, holds = B.State(u, unit)
        if on then
            any = true
            if holds then
                who = who or u
                if o.count then o.holds[u] = (o.holds[u] or 0) + 1 end
            end
            if who and not o.count then break end
        end
    end
    return who, any
end
local function isTank(u, o)
    for _, t in ipairs(o.tanks) do if t == u then return true end end
    return false
end

-- r: a table used again and again; o: PlateTank.lua's K.now.
--   r.mode; r.back: the threat behind (nil: none, an empty track); r.whole: the bar behind is the whole track (someone
--   has it whom nobody asked about); r.n, r.has, r.vals: the bars in front; r.past; r.tankOn: the tank is on its list
-- -> true, or false: nothing to show (nobody of yours is on its list)
function B.Read(r, unit, o)
    r.vals, r.has = r.vals or {}, r.has or {}
    r.mode, r.back, r.whole, r.n, r.past, r.tankOn, r.top = nil, nil, false, 0, false, false, o.top
    if not B.InFight(unit) then return false end
    local on, mine, status = B.State("player", unit)
    local alone = not o.raid and #o.units == 0
    local main = o.main
    if o.tank or alone then
        local who, any
        if not (on and mine ~= false) then
            who, any = holder(unit, o)
            if not (on or any) then return false end
        end
        if on and mine ~= false then
            r.mode, r.tankOn = "hold", true
            local _
            _, r.back = figures("player", unit)
            if o.raid then
                local ok, lead = B.AskLead(unit)
                if not ok and UnitThreatLeadSituation then failed("UnitThreatLeadSituation", lead) end
                local v
                if ok and not isSecret(lead) then v = B.LeadShare(lead) end
                r.n, r.vals[1], r.has[1] = 1, v, v ~= nil
            else
                r.n = #o.units
                for i, u in ipairs(o.units) do
                    r.vals[i] = figures(u, unit)
                    r.has[i] = has(r.vals[i])
                end
            end
            return true
        end
        if not (who and isTank(who, o)) then
            r.mode, r.tankOn, r.n = "lost", on, 1
            if who then
                local _
                _, r.back = figures(who, unit)
            else r.whole = true end
            r.vals[1], r.has[1] = nil, false
            if on then r.vals[1] = figures("player", unit); r.has[1] = has(r.vals[1]) end
            return true
        end
        main = who               -- (the other tank has it: theirs to hold, and you stay under it like anyone)
    elseif #o.tanks > 1 then
        for _, t in ipairs(o.tanks) do
            local _, holds = B.State(t, unit)
            if holds then main = t break end
        end
    end
    local tOn, tHolds = false, false
    if main then tOn, tHolds = B.State(main, unit) end
    local who, any
    if o.count then who, any = holder(unit, o) end       -- (who has what tells who the tank is)
    r.tankOn, r.n = tOn, 1
    r.vals[1], r.has[1] = nil, false
    local _
    if on and mine then
        r.mode = "onyou"
        _, r.back = figures("player", unit)
        if tOn then r.vals[1] = figures(main, unit); r.has[1] = has(r.vals[1]) end
        return true
    end
    if tOn then _, r.back = figures(main, unit) end
    if tOn and tHolds ~= false then
        r.mode = "pull"
        if on then r.vals[1] = figures("player", unit); r.has[1] = has(r.vals[1]) end
        return true
    end
    if not (on or tOn) then
        if not o.count then who, any = holder(unit, o) end
        if not (who or any) then return false end
    end
    r.mode, r.past = "loose", status == 1
    if on then _, r.vals[1] = figures("player", unit); r.has[1] = has(r.vals[1]) end
    return true
end

-------------------------------------------------------------------------------
-- Drawing it
-------------------------------------------------------------------------------
local function plainBar(f, up, on)
    local b = ns.ui.Bar(f, { area = "threat", like = f })
    b:SetFrameLevel(f:GetFrameLevel() + up)
    b:SetAllPoints(on)
    b:Hide()
    return b
end
-- One share's bars: its own length; over that, as long as it, orange and red-orange that are there or not; and the same
-- two over the whole track, under everything. on: what 100 is as long as (the bar behind's own fill, or the track).
local function newSet(f, on)
    local s = { base = plainBar(f, 4, on), marks = {} }
    s.base:SetMinMaxValues(0, 100)
    s.top = 100
    local fill = s.base:GetStatusBarTexture() or s.base
    for i, m in ipairs({ { P.WARN, "warn", 1, f }, { P.HIGH, "alert", 2, f }, { P.WARN, "orange", 5, fill }, { P.HIGH, "red", 6, fill } }) do
        local b = plainBar(f, m[3], m[4])
        b:SetMinMaxValues(m[1] - P.EDGE, m[1])
        b.key = m[2]
        s.marks[i] = b
    end
    return s
end
local function setAt(f, i)
    if i > f.most then f.most = i end
    local s = f.sets[i]
    if not s then s = newSet(f, f.back:GetStatusBarTexture() or f.back); f.sets[i] = s end
    return s
end
local function hideMarks(s) if s.marked then s.marked = false; for _, b in ipairs(s.marks) do b:Hide() end end end
local function hideSet(s) if s and s.on then s.on = false; s.base:Hide(); hideMarks(s) end end
local function hideFrom(f, i) for k = i, f.most do hideSet(f.sets[k]) end end

local function tint(b, colors, key) local c = colors[key]; b:SetStatusBarColor(c[1], c[2], c[3], 1) end
-- v may be hidden: it's only ever handed to SetValue. -> ok, why the game refused it
local function feed(s, v, tone, top, colors)
    if s.top ~= top then s.top = top; s.base:SetMinMaxValues(0, top) end
    local ok, err = B.Give(s.base.SetValue, v, s.base, v)
    if not ok then return false, err end
    local bands = tone == "bands"
    if s.tone ~= tone or s.colors ~= colors then
        s.tone, s.colors = tone, colors
        tint(s.base, colors, bands and "green" or tone)
        if bands then for _, b in ipairs(s.marks) do tint(b, colors, b.key) end end
    end
    if bands then
        for _, b in ipairs(s.marks) do
            ok, err = B.Give(b.SetValue, v, b, v)
            if not ok then return false, err end
            if not s.marked then b:Show() end
        end
        s.marked = true
    else hideMarks(s) end
    if not s.on then s.on = true; s.base:Show() end
    return true
end

local function flash(f, on)
    if f.flashing == on then return end
    f.flashing = on
    f.glow:SetShown(on)
    if on then ns.pulse.Add(f.glow) else ns.pulse.Remove(f.glow) end
end

-- up: how far above its parent (set before its bars are made: theirs count from it). plain: without the edge round it
-- (Flow's own nameplates: "maybe no borders").
function B.New(parent, up, plain)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetHeight(B.HEIGHT)
    if not plain then
        f.edge = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    end
    f.track = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.track:SetAllPoints(f)
    f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.glow:SetAllPoints(f)
    f.glow:Hide()
    f.flashing = false
    f.back = plainBar(f, 3, f)
    f.sets, f.most = {}, 0         -- in front, along the bar behind (with gaps: some of the group on its list, some not)
    f.own = newSet(f, f)           -- in front, along the whole track
    setAt(f, 1)
    return f
end
-- Put away (nothing left pulsing).
function B.Off(f)
    if not f or f.away then return end
    f.away = true
    flash(f, false)
    f:Hide()
end

local function refused(f, err)
    P.secretBars, P.secretBarsWhy = false, tostring(err)
    ns:Log("threat", "the game won't fill a bar from a hidden threat number: " .. tostring(err))
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "threat bar", "fill", "refused a hidden value: " .. tostring(err)) end
    B.Off(f)
    return nil
end
local function paint(tex, c) tex:SetColorTexture(c[1], c[2], c[3], 1) end

-- Draws what B.Read found. target: it's your target (the bright one). -> its mode, or nil: this game won't fill a bar
-- from a hidden number.
function B.Paint(f, r, target)
    local hidden = isSecret(r.back)
    for i = 1, r.n do hidden = hidden or (r.has[i] and isSecret(r.vals[i])) end
    r.hidden = hidden
    if hidden and P.secretBars == false then B.Off(f) return nil end
    local colors = target and B.COLORS or B.DIM
    local behind, tone, edge, blink, along = B.Style(r.mode, r.past)
    if f.colors ~= colors or f.edgeKey ~= edge then
        f.edgeKey = edge
        if f.edge then paint(f.edge, B.COLORS[edge]) end
        paint(f.track, colors.track); paint(f.glow, colors.glow)
    end
    if f.colors ~= colors or f.behind ~= behind then f.behind = behind; tint(f.back, colors, behind) end
    f.colors = colors
    flash(f, blink)
    -- Behind.
    local ok, err
    local shown = r.whole or has(r.back)
    if shown then
        if f.top ~= r.top then f.top = r.top; f.back:SetMinMaxValues(0, r.top) end
        local v = r.back
        if r.whole then v = r.top end
        ok, err = B.Give(f.back.SetValue, v, f.back, v)
        if not ok then return refused(f, err) end
    end
    f.back:SetShown(shown)
    -- In front. (Along nothing, there's nothing to run along: yours on the whole track.)
    if along and shown then
        hideSet(f.own)
        for i = 1, r.n do
            if r.has[i] then
                ok, err = feed(setAt(f, i), r.vals[i], tone, 100, colors)
                if not ok then return refused(f, err) end
            else hideSet(f.sets[i]) end
        end
        hideFrom(f, r.n + 1)
    else
        hideFrom(f, 1)
        if r.n > 0 and r.has[1] then
            ok, err = feed(f.own, r.vals[1], tone, along and 100 or r.top, colors)
            if not ok then return refused(f, err) end
        else hideSet(f.own) end
    end
    if hidden then P.secretBars = true end
    if f.away ~= false then f.away = false; f:Show() end
    return r.mode
end

-------------------------------------------------------------------------------
-- On a nameplate
-------------------------------------------------------------------------------
local work = {}
-- Right under the health bar (the power bar where there's one) and as wide. While the mob casts: on the bottom edge
-- inside it, clear of the cast bar.
function B.Place(f, plate, unit, target)
    local PC = ns.plateCombo
    local under, what = PC.Health(plate)
    local casting = PC.Casting(unit)
    local height = target and B.TARGET_HEIGHT or B.HEIGHT
    if f.under == under and f.casting == casting and f.height == height then return end
    f.under, f.casting, f.height, B.under = under, casting, height, what
    f:ClearAllPoints()
    f:SetHeight(height)
    if what == "plate" then
        f:SetWidth(PC.WIDTH)
        f:SetPoint("TOP", plate, "BOTTOM", 0, -B.DROP)
    elseif casting then
        -- (Inside the health bar: over it, however high the game has put that.)
        local okL, level = pcall(under.GetFrameLevel, under)
        level = okL and tonumber(A.Safe(level)) or nil
        if level and level >= f:GetFrameLevel() then f:SetFrameLevel(level + 1) end
        f:SetPoint("BOTTOMLEFT", under, "BOTTOMLEFT", 0, 0)
        f:SetPoint("BOTTOMRIGHT", under, "BOTTOMRIGHT", 0, 0)
    else
        f:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -B.DROP)
        f:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", 0, -B.DROP)
    end
end
local function count(r)
    local c = B.seen[r.mode]
    c.n = c.n + 1
    if r.hidden then c.hidden = c.hidden + 1 end
    if r.tankOn then c.tank = c.tank + 1 else c.none = c.none + 1 end
    local front
    for i = 1, r.n do front = front or r.has[i] end
    if front then c.front = c.front + 1 end
    if not isSecret(r.back) and type(r.back) == "number" then
        if r.back >= r.top then c.full = c.full + 1 elseif r.back <= 0 then c.empty = c.empty + 1 end
        if r.back > B.most then B.most, B.mostOf = r.back, r.top end
    end
end
function B.OnOwn(own, plate, unit, o, target)
    local S = ns.plateSlim
    if plate.FlowThreatBar then B.Off(plate.FlowThreatBar) end
    ns.plateOwn.Look(plate)
    if not B.Read(work, unit, o) then S.Threat(own, nil) return false end
    local mode = B.Paint(own.bar, work, target)
    if not mode then S.Threat(own, nil) return nil end
    own.bar:SetAlpha(own.lit and 1 or B.Alpha(A.Safe(plate:GetAlpha())))          -- (lit: it casts, PlateFront.lua)
    S.Fit(own)
    S.Threat(own, work)
    count(work)
    P.lastState, P.lastHidden = mode, work.hidden
    B.Sample(work, unit, o)
    return true
end
-- Off this plate, whichever of the two it's drawn on.
function B.Away(plate)
    if not plate then return end
    if plate.FlowThreatBar then B.Off(plate.FlowThreatBar) end
    local own = ns.plateOwn and ns.plateOwn.Of(plate)
    if own then ns.plateSlim.Threat(own, nil) end
end
-- o: K.now; target: it's your target's. -> true: drawn; false: nothing to show; nil: can't be drawn on this game (the
-- badge then)
function B.Update(plate, unit, o, target)
    local own = ns.plateOwn and ns.plateOwn.Of(plate)
    if own then return B.OnOwn(own, plate, unit, o, target) end      -- (26.53.99: Flow's own nameplate has it as a line)
    local f = plate.FlowThreatBar
    if not B.Read(work, unit, o) then B.Off(f) return false end
    if not f then
        f = B.New(plate, 10)
        if f.SetIgnoreParentAlpha then f:SetIgnoreParentAlpha(true) end
        plate.FlowThreatBar = f
    end
    local mode = B.Paint(f, work, target)
    if not mode then return nil end
    f:SetAlpha(B.Alpha(A.Safe(plate:GetAlpha())))
    B.Place(f, plate, unit, target)
    count(work)
    P.lastState, P.lastHidden = mode, work.hidden
    B.Sample(work, unit, o)
    return true
end

-------------------------------------------------------------------------------
-- What the game answered, for the diagnostics: a few samples a fight, only what may be read
-------------------------------------------------------------------------------
B.SAMPLES, B.KEEP = 4, 16
B.samples, B.taken, B.sampled = {}, 0, {}
function B.FightStarts() B.taken = 0; wipe(B.sampled) end
-- Pure-ish: one answer in words. ok, v: from pcall
function B.Said(there, ok, v)
    if not there then return "no such call" end
    if not ok then return "error: " .. tostring(v):sub(1, 80) end
    if isSecret(v) then return "hidden" end
    return tostring(v)
end
local function threatWords(who, unit)
    local ok, tanking, status, scaled, raw, threat = B.Ask(who, unit)
    if not ok then return "error" end
    return string.format("state %s, on it %s, status %s, scaled %s, raw %s, threat %s", B.Said(UnitThreatSituation, B.AskState(who, unit)),
        B.Said(true, true, tanking), B.Said(true, true, status), B.Said(true, true, scaled), B.Said(true, true, raw), B.Said(true, true, threat))
end
-- One of each kind a fight.
function B.Sample(r, unit, o)
    if B.taken >= B.SAMPLES or B.sampled[r.mode] then return end
    B.sampled[r.mode], B.taken = true, B.taken + 1
    local out = { string.format("%s %s, %s, the tank %s, %d other(s) asked, full at %d", date and date("%H:%M:%S") or "", r.mode,
        o.tank and "tanking" or "not tanking", tostring(o.main or "not known"), #o.units, o.top) }
    out[#out + 1] = "you: " .. threatWords("player", unit)
    out[#out + 1] = "lead " .. B.Said(UnitThreatLeadSituation, B.AskLead(unit))
    if o.main and o.main ~= "player" then out[#out + 1] = "the tank: " .. threatWords(o.main, unit) end
    for _, u in ipairs(o.units) do
        if u ~= o.main then out[#out + 1] = u .. ": " .. threatWords(u, unit) break end
    end
    B.samples[#B.samples + 1] = table.concat(out, "; ")
    if #B.samples > B.KEEP then table.remove(B.samples, 1) end
end

-- What a plate's size is and which calls about it there are: only read.
local function sizeWords()
    local N = C_NamePlate
    local out = {}
    if N and N.GetNamePlateSize then
        local ok, w, h = pcall(N.GetNamePlateSize)
        out[1] = "the game's size for a plate: " .. B.Said(true, ok, w) .. " x " .. B.Said(true, ok, h)
    end
    local plate = N and N.GetNamePlateForUnit and N.GetNamePlateForUnit("target")
    out[#out + 1] = "SetNamePlateSize " .. (N and N.SetNamePlateSize and "there" or "missing")
        .. (plate and (", SetStackingBoundsFrame " .. (plate.SetStackingBoundsFrame and "there" or "missing")) or "") .. " (neither is used)"
    return table.concat(out, "; ")
end
function B.Lines()
    local out = { string.format("  the bar: hung under %s; full at %d threat; %s", tostring(B.under or "nothing yet"), ns.plateTank.now.top, sizeWords()) }
    out[#out + 1] = ns.plateTank.Line()
    local any = false
    for _, m in ipairs(B.MODES) do
        local c = B.seen[m]
        if c.n > 0 then
            any = true
            out[#out + 1] = string.format("  drawn \"%s\" x%d: numbers hidden %d; the tank on its list %d, not %d; a bar in front %d; of those readable, full %d, empty %d",
                m, c.n, c.hidden, c.tank, c.none, c.front, c.full, c.empty)
        end
    end
    if not any then out[#out + 1] = "  no bar drawn yet this session" end
    out[#out + 1] = string.format("  who has it (UnitThreatSituation %s): readable %d time(s), hidden %d", UnitThreatSituation and "there" or "missing", B.stateRead, B.stateHidden)
        .. (B.most > 0 and string.format("; most threat read %d, where %d is full", B.most, B.mostOf) or "")
    for what, f in pairs(B.failed) do out[#out + 1] = string.format("  %s failed %d time(s): %s", what, f.n, f.why) end
    for _, s in ipairs(B.samples) do out[#out + 1] = "  sample " .. s end
    return out
end
