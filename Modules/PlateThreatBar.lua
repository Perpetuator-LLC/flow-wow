-------------------------------------------------------------------------------
-- Flow - PlateThreatBar.lua
-- (26.52.88) A threat bar under each enemy's health bar.
-- (26.53.276) Two lengths on black, one in the other: "the background's black, and then gray is the amount of threat ... my threat is
-- cutting through the middle of that, and if I am catching them, you'll see I'm coming closer and closer to the edge of that gray bar."
--
--   the gray band        the other player's threat, as high as the bar: the one who has the mob, or, when that's you, whoever is behind you
--   the line through it  yours, about half as high (B.Inset), with the band over and under it. The only thing with a colour
--
-- Whoever has the mob is the full width; the other is as long as their share of that. So where the two ends meet, the mob turns.
--
--   "pull"   you're not tanking, the tank has it   gray: full. Yours: your share. Green, yellow from P.WARN, red from P.HIGH
--   "loose"  the same, somebody else has it        the same picture: it's on them, and turns on you at 100 in the same way
--   "onyou"  you're not tanking, it's on you       yours: full, red. Gray: the tank's share, or, the tank not on its list, the closest of the others
--   "hold"   you're tanking, it's on you           yours: full, green; yellow when somebody is at P.WARN. Gray: the closest of the others
--   "lost"   you're tanking, it's on another       gray: full. Yours: your share, red; dark red on to the end, so that one you never
--                                                  hit, whose line has no length, is seen in a big pull too
--
-- HIDDEN NUMBERS. In dungeons the game hides threat ("secret" values): a number can be handed to a bar, never compared, added or
-- tested. Nothing here needs to: the game's own scaled share is out of 100 for whoever has the mob, and the full width is always plain.
-- The closest of several is a band for each in one place, all the same gray: the longest is what shows.
-- (Until 26.53.276 the band was blue, as long as the tank's threat itself on one scale for every mob. That said on which mob the tank
-- had most; it's gone, because a full width that means "has it" and a length that means "how much" can't both be.)
--
-- WHO HAS IT is read with UnitThreatSituation, which this game leaves readable for you and your group (every sample
-- of five dungeons, December and 1 January). Should it be hidden: a tank is taken to hold, anyone else to be under the tank, and the
-- diagnostics count how often.
--
-- THE COLOUR by a hidden share comes from bars whose range is a hair wide: from 74.9 to 75 such a bar is empty or full, so it covers
-- your line in yellow just when the share is there. Nothing is compared.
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
B.LEAST = 3                                       -- pixels of the screen: one of gray, one of yours, one of gray
B.COLORS = {
    green  = { 0.15, 0.85, 0.25 },
    yellow = { 1.00, 0.92, 0.15 },
    red    = { 1.00, 0.10, 0.10 },
    gray   = { 0.55, 0.55, 0.57 },        -- the other's, and nothing else
    gone   = { 0.45, 0.00, 0.00 },        -- the rest of your line when you've lost it
}
B.TRACK = { 0, 0, 0 }                     -- behind both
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
function B.Band(pct)
    pct = pct or 0
    if pct >= P.HIGH then return "red" end
    if pct >= P.WARN then return "yellow" end
    return "green"
end
-- What your line's colour goes by: "mine" (your share), "theirs" (the closest of the others: yellow at the most, it's still yours), "red".
-- And is the rest of it dark red?
function B.Style(mode)
    if mode == "hold" then return "theirs", false end
    if mode == "lost" or mode == "onyou" then return "red", mode == "lost" end
    return "mine", false
end
-- The colour your line has now, for the number beside it; "plain": the game hides what it goes by, so only the line itself can show it.
function B.Key(r)
    local by = B.Style(r.mode)
    if by == "red" then return "red" end
    if by == "mine" then return B.Hidden(r.mine) and "plain" or B.Band(r.mine) end
    local key = "green"
    for i = 1, r.n do
        local v = r.vals[i]
        if B.Hidden(v) then if key == "green" then key = "plain" end
        elseif v >= P.WARN then key = "yellow" end
    end
    return key
end
-- How much of the band shows over your line, and under it. px: the band's height. -> both in pixels of the screen
function B.Inset(px) return math.max(1, math.floor(px / 4 + 0.5)) end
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
for _, m in ipairs(B.MODES) do B.seen[m] = { n = 0, hidden = 0, tank = 0, none = 0, mine = 0, theirs = 0 } end
B.stateHidden, B.stateRead = 0, 0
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
-- Their share of what turns it (100: it does; for who has it that's what they have). It may be hidden, or nil: not on its list.
local function figures(who, unit)
    local ok, err, _, scaled, raw = B.Ask(who, unit)
    if not ok then failed("UnitDetailedThreatSituation", err) return nil end
    if isSecret(scaled) or scaled ~= nil then return scaled end
    return raw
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

-- Puts one of the others in the band, if they're on its list.
local function theirs(r, who, unit)
    local v = figures(who, unit)
    if has(v) then r.n = r.n + 1; r.vals[r.n] = v end
end
-- r: a table used again and again; o: PlateTank.lua's K.now.
--   r.mode; r.mine: how long your line is (nil: you're not on its list); r.vals[1] to [r.n]: the gray ones. 100 is the full width, and
--   whoever has the mob has it, whatever the game says or hides. r.tankOn: the tank is on its list
-- -> true, or false: nothing to show (nobody of yours is on its list)
function B.Read(r, unit, o)
    r.vals = r.vals or {}
    r.mode, r.mine, r.n, r.tankOn = nil, nil, 0, false
    if not B.InFight(unit) then return false end
    local on, mine = B.State("player", unit)
    local alone = not o.raid and #o.units == 0
    local main = o.main
    if o.tank or alone then
        local who, any
        if not (on and mine ~= false) then
            who, any = holder(unit, o)
            if not (on or any) then return false end
        end
        if on and mine ~= false then
            r.mode, r.tankOn, r.mine = "hold", true, 100
            if o.raid then
                local ok, lead = B.AskLead(unit)
                if not ok and UnitThreatLeadSituation then failed("UnitThreatLeadSituation", lead) end
                if ok and not isSecret(lead) and lead ~= nil then r.n, r.vals[1] = 1, B.LeadShare(lead) end
            else
                for _, u in ipairs(o.units) do theirs(r, u, unit) end
            end
            return true
        end
        if not (who and isTank(who, o)) then
            r.mode, r.tankOn, r.n, r.vals[1] = "lost", on, 1, 100
            if on then r.mine = figures("player", unit) end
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
    r.tankOn = tOn
    if on and mine then
        r.mode, r.mine = "onyou", 100
        if tOn then theirs(r, main, unit) end
        if r.n == 0 then
            for _, u in ipairs(o.units) do if u ~= main then theirs(r, u, unit) end end
        end
        return true
    end
    if tOn and tHolds ~= false then r.mode = "pull"
    else
        if not (on or tOn) then
            if not o.count then who, any = holder(unit, o) end
            if not (who or any) then return false end
        end
        r.mode = "loose"
    end
    r.n, r.vals[1] = 1, 100
    if on then r.mine = figures("player", unit) end
    return true
end

-------------------------------------------------------------------------------
-- Drawing it
-------------------------------------------------------------------------------
-- A bar out of 100. up: how far over the frame; like: whose height says whether it's a thin one (nil: its own).
local function plainBar(f, up, like)
    local b = ns.ui.Bar(f, { area = "threat", like = like })
    b:SetFrameLevel(f:GetFrameLevel() + up)
    b:SetMinMaxValues(0, 100)
    b.on = false
    b:Hide()
    return b
end
local function put(b, on) if b.on ~= on then b.on = on; b:SetShown(on) end end
local function tint(b, c) if b.tone ~= c then b.tone = c; b:SetStatusBarColor(c[1], c[2], c[3], 1) end end
-- v may be hidden: it's only ever handed to SetValue. -> ok, why the game refused it
local function feed(b, v, c)
    local ok, err = B.Give(b.SetValue, v, b, v)
    if not ok then return false, err end
    tint(b, c)
    put(b, true)
    return true
end
-- One over your line, as long as it is, there or not: from the share `at` on.
local function over(f, up, at)
    local b = plainBar(f, up, f.mine)
    b:SetAllPoints(f.mine:GetStatusBarTexture() or f.mine)
    b:SetMinMaxValues(at - P.EDGE, at)
    return b
end
-- The i-th of the others: their band, and what makes your line yellow when they're close.
local function band(f, i)
    local b = f.gray[i]
    if not b then b = plainBar(f, 2, f); b:SetAllPoints(f); f.gray[i] = b end
    return b
end
local function near(f, i)
    local b = f.near[i]
    if not b then b = over(f, 5, P.WARN); f.near[i] = b end
    return b
end
local function hideFrom(list, i) for k = i, #list do put(list[k], false) end end

-- up: how far above its parent (set before its bars are made: theirs count from it). plain: without the edge round it
-- (Flow's own nameplates have their own line round the bars).
function B.New(parent, up, plain)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetHeight(B.HEIGHT)
    local c = B.TRACK
    if not plain then
        f.edge = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1)
        f.edge:SetColorTexture(c[1], c[2], c[3], 1)
    end
    f.track = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.track:SetAllPoints(f)
    f.track:SetColorTexture(c[1], c[2], c[3], 1)
    f.gone = plainBar(f, 3)                       -- (the rest of your line, when you've lost it)
    f.gone:SetValue(100)
    f.mine = plainBar(f, 4)
    f.gray, f.near = {}, {}
    f.warn, f.high = over(f, 5, P.WARN), over(f, 6, P.HIGH)
    band(f, 1)
    f.tall, f.k = false, false
    B.Shape(f, B.HEIGHT, ns.barParts.PixelsOf(f))
    return f
end
-- Your line in the middle of a band this high, in whole pixels. k: pixels a unit.
function B.Shape(f, tall, k)
    if f.tall == tall and f.k == k then return end
    f.tall, f.k = tall, k
    local px = math.max(B.LEAST, math.floor(tall * k + 0.5))
    local inset = B.Inset(px)
    for _, b in ipairs({ f.gone, f.mine }) do ns.barParts.Line(f, inset / k, (px - 2 * inset) / k, b) end
    ns.bars.High(f, tall)
end
-- Put away.
function B.Off(f)
    if not f or f.away then return end
    f.away = true
    f:Hide()
end

local function refused(f, err)
    P.secretBars, P.secretBarsWhy = false, tostring(err)
    ns:Log("threat", "the game won't fill a bar from a hidden threat number: " .. tostring(err))
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "threat bar", "fill", "refused a hidden value: " .. tostring(err)) end
    B.Off(f)
    return nil
end

-- Draws what B.Read found. target: it's your target (the bright one). -> its mode, or nil: this game won't fill a bar
-- from a hidden number.
function B.Paint(f, r, target)
    local hidden = isSecret(r.mine)
    for i = 1, r.n do hidden = hidden or isSecret(r.vals[i]) end
    r.hidden = hidden
    if hidden and P.secretBars == false then B.Off(f) return nil end
    local colors = target and B.COLORS or B.DIM
    local by, gone = B.Style(r.mode)
    local there = has(r.mine)
    local ok, err
    for i = 1, r.n do
        ok, err = feed(band(f, i), r.vals[i], colors.gray)
        if not ok then return refused(f, err) end
        if by == "theirs" then
            ok, err = feed(near(f, i), r.vals[i], colors.yellow)
            if not ok then return refused(f, err) end
        end
    end
    hideFrom(f.gray, r.n + 1)
    hideFrom(f.near, by == "theirs" and r.n + 1 or 1)
    if gone then tint(f.gone, colors.gone) end
    put(f.gone, gone)
    if there then
        ok, err = feed(f.mine, r.mine, by == "red" and colors.red or colors.green)
        if not ok then return refused(f, err) end
    else put(f.mine, false) end
    if there and by == "mine" then
        ok, err = feed(f.warn, r.mine, colors.yellow)
        if ok then ok, err = feed(f.high, r.mine, colors.red) end
        if not ok then return refused(f, err) end
    else put(f.warn, false); put(f.high, false) end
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
    local BP = ns.barParts
    local k = BP.PixelsOf(f)
    local height = math.max(B.LEAST / k, BP.Px(target and B.TARGET_HEIGHT or B.HEIGHT, k))
    B.Shape(f, height, k)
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
    if has(r.mine) then c.mine = c.mine + 1 end
    if r.n > 0 then c.theirs = c.theirs + 1 end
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
    local out = { string.format("%s %s, %s, the tank %s, %d other(s) asked", date and date("%H:%M:%S") or "", r.mode,
        o.tank and "tanking" or "not tanking", tostring(o.main or "not known"), #o.units) }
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
    local out = { string.format("  the bar: hung under %s; %s", tostring(B.under or "nothing yet"), sizeWords()) }
    out[#out + 1] = ns.plateTank.Line()
    local any = false
    for _, m in ipairs(B.MODES) do
        local c = B.seen[m]
        if c.n > 0 then
            any = true
            out[#out + 1] = string.format("  drawn \"%s\" x%d: numbers hidden %d; the tank on its list %d, not %d; your line in it %d, somebody's gray %d",
                m, c.n, c.hidden, c.tank, c.none, c.mine, c.theirs)
        end
    end
    if not any then out[#out + 1] = "  no bar drawn yet this session" end
    out[#out + 1] = string.format("  who has it (UnitThreatSituation %s): readable %d time(s), hidden %d", UnitThreatSituation and "there" or "missing", B.stateRead, B.stateHidden)
    for what, f in pairs(B.failed) do out[#out + 1] = string.format("  %s failed %d time(s): %s", what, f.n, f.why) end
    for _, s in ipairs(B.samples) do out[#out + 1] = "  sample " .. s end
    return out
end
