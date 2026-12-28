-------------------------------------------------------------------------------
-- Flow - PlateThreatBar.lua
-- (26.52.88) A threat bar under each enemy's health bar. Full always means: about to switch.
--
-- "What's hard to see is on a per mob basis which ones am I about to lose threat on, so that way I can switch to
-- those ... if I don't have aggro, when will I get it back? If I do have aggro, when am I going to lose it? ...
-- It's nice that it shows 100%. That means I have aggro. The downside is it's not showing me how close the next
-- guy is to pulling aggro." And: "when it hits full 100%, that's when the mob should switch targets."
--
--   tanking, it's on you ("hold")      how close the next one is to taking it: green, yellow from P.WARN, red from
--                                      P.HIGH, with their name
--   tanking, it isn't ("lost")         how close you are to getting it back: blue, in a red border
--   not tanking ("pull")               how close you are to pulling it: green, yellow, red
--   not tanking, it's on you ("onyou") how close the next one (the tank) is to taking it back: red, flashing
-- All four are the game's scaled share, 100 being the point where the mob turns.
--
-- In dungeons the game hides threat ("secret" values): they can be handed to a bar, never compared, added or
-- tested. So:
--   * the closest of the others: a bar for each of them, all in one place. The longest is the closest.
--   * the colour: a yellow bar that is empty under 75 and as long as the share from there on, over the green one,
--     and a red one from 90 over that. Each is two bars (feed): one a hair wide that is full from 75 up and covers
--     the first 75%, one that fills the rest. Any yellow is longer than any green and any red longer than any
--     yellow, so what shows is one bar in one colour, whoever's it is.
--   * is it on you or not? That is hidden too. The two answers are drawn as two layers in one place, and one of
--     them shows. Told by the first of B.WAYS this client allows; what each did is in the diagnostics (B.Lines).
-- With neither way open: two thin bars, yours above, the others' below.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local P = ns.plateThreat
local B = {}
P.bar = B

B.HEIGHT, B.FONT, B.DROP = 10, 9, 2       -- the bar, its words, the gap under the health bar
B.COLORS = {
    green  = { 0.16, 0.62, 0.22 },
    yellow = { 0.86, 0.68, 0.06 },
    red    = { 0.88, 0.10, 0.10 },
    blue   = { 0.20, 0.48, 0.95 },
    back   = { 0.05, 0.05, 0.06 },
    line   = { 0.00, 0.00, 0.00 },        -- the border when nothing is wrong
    alarm  = { 1.00, 0.12, 0.12 },        -- and when it is
    glow   = { 0.55, 0.00, 0.00 },        -- behind the bar, flashing
}
local FLAT = "Interface\\Buttons\\WHITE8X8"

-- The game's calls, each through one of Flow's own (the self-tests stand in for these, never for the game's: taint).
function B.Hidden(v) return issecretvalue ~= nil and issecretvalue(v) end
function B.Ask(who, unit) return pcall(UnitDetailedThreatSituation, who, unit) end
function B.AskState(unit)
    if not UnitThreatSituation then return false end
    return pcall(UnitThreatSituation, "player", unit)
end
local TARGET = setmetatable({}, { __index = function(t, unit) local v = unit .. "target"; t[unit] = v; return v end })
function B.AskTarget(unit) return pcall(UnitIsUnit, "player", TARGET[unit]) end
local function isSecret(v) return B.Hidden(v) end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- holds: it's on you; alone: nobody else is there to take it (then it's simply yours, tank or not).
function B.Mode(tank, holds, alone)
    if holds then return (tank or alone) and "hold" or "onyou" end
    return tank and "lost" or "pull"
end
-- Is this mode's bar about the others (true) or about you?
function B.OfOthers(mode) return mode == "hold" or mode == "onyou" end
function B.Band(pct)
    pct = pct or 0
    if pct >= P.HIGH then return "red" end
    if pct >= P.WARN then return "yellow" end
    return "green"
end
-- How a mode is drawn. -> "bands" (green, yellow, red by the share) or a colour; its border; flashing?
function B.Style(mode)
    if mode == "lost" then return "blue", "alarm", false end
    if mode == "onyou" then return "red", "alarm", true end
    return "bands", "line", false
end
-- How far the bar is filled. mine: your share; closest: the highest of the others' (nil: nobody's on its list).
function B.Fill(mode, mine, closest)
    local v = B.OfOthers(mode) and closest or not B.OfOthers(mode) and mine or 0
    return math.max(0, math.min(100, v))
end
-- The words in it: whose (left), the bar's own figure (right). pct nil: none, or the game hides it.
function B.Words(mode, pct, name)
    local num = type(pct) == "number" and string.format("%d%%", math.floor(pct + 0.5)) or ""
    if mode == "hold" then return pct and (name or "") or "yours", num end
    if mode == "onyou" then return (pct and name) and ("on you: " .. name) or "on you", num end
    return "", num
end
-- How "is it on you?" is told, best first:
--   read    the threat call says so in plain
--   state   UnitThreatSituation does (the game has a rule of its own for hiding that one)
--   alpha   it's hidden, and a frame's SetAlphaFromBoolean takes it: the game shows the right layer
--   curve   the same through C_CurveUtil.EvaluateColorValueFromBoolean
--   target  the mob's target is you
--   two     none of them: two thin bars
B.WAYS = { "read", "state", "alpha", "curve", "target", "two" }
function B.PickWay(read, state, alpha, curve, target)
    if read then return "read" end
    if state then return "state" end
    if alpha then return "alpha" end
    if curve then return "curve" end
    if target then return "target" end
    return "two"
end
-- What shows while the mode is hidden: which layers, and where ("whole", "top", "bottom" or nil: not at all).
function B.Layout(way, tank)
    if way == "alpha" or way == "curve" then return "whole", "whole" end
    if tank then return "top", "bottom" end
    return "whole", nil     -- (your own share says it for anyone not tanking: at 100 it's on you)
end
-- Who is asked about each mob besides you: a party and its pets. In a raid nobody: up to 39 calls a mob, ten times
-- a second, and as many bars; there the bar shows your own share, and nothing but "yours" while it's on you.
function B.Asks(raid) return not raid end

-------------------------------------------------------------------------------
-- What this client allows, tried once with plain values first
-------------------------------------------------------------------------------
B.can = {}      -- alpha, curve = nil (not tried), true, false (refused)
B.why = {}      -- what the try said
B.used = {}     -- way .. " " .. mode -> how many times drawn
B.scale = 1     -- what counts as "shown" to SetAlphaFromBoolean (its default is written as 255 in the game's papers)

-- v: what the call was given (a hidden yes / no; the samples hand plain ones).
local function refuse(what, err, v)
    B.can[what], B.why[what] = false, tostring(err)
    ns:Log("threat", "threat bars: " .. what .. " refused: " .. tostring(err))
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "threat bar", what,
        (isSecret(v) and "refused a hidden value: " or "refused: ") .. tostring(err)) end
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

-- What a plain yes and no give through one of the two calls. -> on, off (nil: the game doesn't say)
local function measured(f, set)
    set(true); local on = A.Safe(f:GetAlpha())
    set(false); local off = A.Safe(f:GetAlpha())
    return tonumber(on), tonumber(off)
end
-- Pure: did a plain yes show it and a plain no hide it?
function B.Works(on, off) return on ~= nil and off ~= nil and on > 0.9 and off < 0.1 end
function B.Calibrate()
    if B.probe then return end
    local f = CreateFrame("Frame", nil, UIParent)
    B.probe = f
    f:Hide()
    if not f.SetAlphaFromBoolean then
        B.can.alpha, B.why.alpha = false, "not on this game"
    else
        for _, scale in ipairs({ 1, 255 }) do
            local ok, on, off = pcall(measured, f, function(v) f:SetAlphaFromBoolean(v, scale, 0) end)
            if not ok then B.can.alpha, B.why.alpha = false, "a plain yes / no: " .. tostring(on) break end
            B.why.alpha = string.format("a plain yes gives %s, no gives %s (asked for %d)", tostring(on), tostring(off), scale)
            if B.Works(on, off) then B.can.alpha, B.scale = nil, scale break end
            B.can.alpha = false
        end
    end
    local eval = C_CurveUtil and C_CurveUtil.EvaluateColorValueFromBoolean
    if not eval then
        B.can.curve, B.why.curve = false, "not on this game"
    else
        local ok, on, off = pcall(measured, f, function(v) f:SetAlpha(eval(v, 1, 0)) end)
        B.can.curve = nil
        if not (ok and B.Works(on, off)) then B.can.curve = false end
        B.why.curve = ok and string.format("a plain yes gives %s, no gives %s", tostring(on), tostring(off)) or ("a plain yes / no: " .. tostring(on))
    end
end

-------------------------------------------------------------------------------
-- One mob: what the game says
-------------------------------------------------------------------------------
-- Is it on you? -> way, yes / no (nil when the game hides it: r.tanking is handed on)
local function tell(unit, tanking, status)
    if not isSecret(tanking) and tanking ~= nil then return "read", tanking and true or false end
    if not isSecret(status) and type(status) == "number" then return "read", status >= 2 end
    local okS, s = B.AskState(unit)
    if okS and not isSecret(s) and type(s) == "number" then return "state", s >= 2 end
    local secret = isSecret(tanking)
    local alpha, curve = secret and B.can.alpha ~= false, secret and B.can.curve ~= false
    local onMe
    if not (alpha or curve) then
        local ok, same = B.AskTarget(unit)
        if ok and not isSecret(same) then onMe = same end
    end
    local way = B.PickWay(false, false, alpha, curve, onMe ~= nil)
    if way == "target" then return way, onMe and true or false end
    return way, nil
end

-- One unit's share, as the bars take it: the scaled figure, else the other one. -> value, hidden?
local function share(scaled, raw)
    if isSecret(scaled) then return scaled, true end
    if scaled ~= nil then return tonumber(scaled), false end
    if isSecret(raw) then return raw, true end
    return tonumber(raw), false
end

-- r: a table used again and again: { mode, way, tanking, mine, mineHidden, vals, has, n, listed, closest, name,
-- plain, tank }. -> true, or false: nothing to show (nobody of yours is on its list).
function B.Read(r, unit, tank, units, raid)
    r.vals, r.has = r.vals or {}, r.has or {}
    r.tank, r.mode, r.way, r.closest, r.name, r.n, r.listed = tank, nil, nil, nil, nil, 0, 0
    local ok, tanking, status, scaled, raw = B.Ask("player", unit)
    if not ok then B.readError = tostring(tanking) return false end
    local mineListed = isSecret(status) or isSecret(tanking) or status ~= nil
    if not mineListed and not tank then return false end
    local alone = not raid and #units == 0
    local holds
    r.tanking = tanking
    if mineListed then
        r.way, holds = tell(unit, tanking, status)
        if holds == nil and alone then r.way, holds = "alone", true end
        if holds ~= nil then r.mode = B.Mode(tank, holds, alone) end
        r.mine, r.mineHidden = share(scaled, raw)
    else
        r.way, r.mine, r.mineHidden = "not listed", 0, false
    end
    local othersHidden = false
    if r.mode == nil or B.OfOthers(r.mode) then
        for i, u in ipairs(units) do
            local okO, oTanking, oStatus, oScaled, oRaw = B.Ask(u, unit)
            local on = okO and (isSecret(oStatus) or isSecret(oTanking) or oStatus ~= nil)
            r.has[i] = false
            if on then
                local v, hidden = share(oScaled, oRaw)
                r.listed = r.listed + 1
                if hidden then
                    r.vals[i], r.has[i], othersHidden = v, true, true
                elseif v then
                    r.vals[i], r.has[i] = v, true
                    if not r.closest or v > r.closest then r.closest, r.closestUnit = v, u end
                end
            end
        end
        r.n = #units
    end
    if not mineListed then
        -- (A tank who hasn't touched it yet, while it's after someone of theirs: 0 of the way there.)
        if r.listed == 0 then return false end
        r.mode, othersHidden = "lost", false
    end
    if r.closest and not othersHidden and r.closestUnit then r.name = A.Safe((UnitName(r.closestUnit))) end
    if r.mode == nil then r.plain = false
    elseif B.OfOthers(r.mode) then r.plain = not othersHidden
    else r.plain = not r.mineHidden end
    return true
end

-------------------------------------------------------------------------------
-- Drawing it
-------------------------------------------------------------------------------
local function color(tex, key, a) local c = B.COLORS[key]; tex:SetColorTexture(c[1], c[2], c[3], a or 1) end

local function plainBar(l, up)
    local b = CreateFrame("StatusBar", nil, l)
    b:SetStatusBarTexture(FLAT)
    b:SetFrameLevel(l:GetFrameLevel() + up)
    return b
end
-- An unseen bar filled to a share: its end is where that share is, with nothing measured (as Flow's combo points do).
local function markAt(l, at)
    local b = plainBar(l, 1)
    b:SetAllPoints(l)
    b:SetStatusBarColor(0, 0, 0, 0)
    b:SetMinMaxValues(0, 100)
    b:SetValue(at)
    return b:GetStatusBarTexture() or b
end
local function layer(f)
    local l = CreateFrame("Frame", nil, f)
    l:SetFrameLevel(f:GetFrameLevel() + 1)
    l.edge = l:CreateTexture(nil, "BACKGROUND", nil, -3)
    l.edge:SetPoint("TOPLEFT", -1, 1); l.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    l.back = l:CreateTexture(nil, "BACKGROUND", nil, -2)
    l.back:SetAllPoints(l)
    color(l.back, "back")
    l.glow = l:CreateTexture(nil, "BACKGROUND", nil, -1)
    l.glow:SetAllPoints(l)
    color(l.glow, "glow")
    l.glow:Hide()
    l.at = { [P.WARN] = markAt(l, P.WARN), [P.HIGH] = markAt(l, P.HIGH) }
    l.sets, l.most = {}, 0     -- (with gaps: the second of the others may be on a mob's list and the first never; so l.most, not #)
    l.top = CreateFrame("Frame", nil, l)
    l.top:SetAllPoints(l)
    l.top:SetFrameLevel(l:GetFrameLevel() + 5)
    l.num = l.top:CreateFontString(nil, "OVERLAY")
    l.num:SetFont(STANDARD_TEXT_FONT, B.FONT, "OUTLINE")
    l.num:SetPoint("RIGHT", l, "RIGHT", -2, 0)
    l.name = l.top:CreateFontString(nil, "OVERLAY")
    l.name:SetFont(STANDARD_TEXT_FONT, B.FONT, "OUTLINE")
    l.name:SetPoint("LEFT", l, "LEFT", 3, 0)
    l.name:SetPoint("RIGHT", l, "RIGHT", -30, 0)     -- (room for the figure; a long name is cut with "...")
    l.name:SetJustifyH("LEFT")
    l.name:SetWordWrap(false)
    return l
end
-- One share's bars on a layer: its own length in green (or the layer's one colour), and the yellow and red ones.
local function setAt(l, i)
    local s = l.sets[i]
    if s then return s end
    s = { base = plainBar(l, 1) }
    s.base:SetAllPoints(l)
    s.base:SetMinMaxValues(0, 100)
    l.sets[i] = s
    if i > l.most then l.most = i end
    return s
end
local function bandsOf(l, s)
    if s.bands then return s.bands end
    s.bands = {}
    for k, b in ipairs({ { P.WARN, "yellow" }, { P.HIGH, "red" } }) do
        local c, mark = B.COLORS[b[2]], l.at[b[1]]
        local first, rest = plainBar(l, 1 + k), plainBar(l, 1 + k)
        first:SetPoint("TOPLEFT", l, "TOPLEFT"); first:SetPoint("BOTTOMRIGHT", mark, "BOTTOMRIGHT")
        first:SetMinMaxValues(b[1] - P.EDGE, b[1])
        rest:SetPoint("TOPLEFT", mark, "TOPRIGHT"); rest:SetPoint("BOTTOMRIGHT", l, "BOTTOMRIGHT")
        rest:SetMinMaxValues(b[1], 100)
        first:SetStatusBarColor(c[1], c[2], c[3], 1); rest:SetStatusBarColor(c[1], c[2], c[3], 1)
        s.bands[#s.bands + 1] = first; s.bands[#s.bands + 1] = rest
    end
    return s.bands
end
local function hideSet(s)
    s.base:Hide()
    if s.bands then for _, b in ipairs(s.bands) do b:Hide() end end
end
-- The bars from the i-th on put away.
local function hideFrom(l, i)
    for k = i, l.most do if l.sets[k] then hideSet(l.sets[k]) end end
end
-- v may be hidden: it's only ever handed to SetValue. tone: "bands" or one colour. -> ok, why the game refused it
local function feed(l, i, v, tone)
    local s = setAt(l, i)
    local c = B.COLORS[tone == "bands" and "green" or tone]
    s.base:SetStatusBarColor(c[1], c[2], c[3], 1)
    local ok, err = B.Give(s.base.SetValue, v, s.base, v)
    if not ok then return false, err end
    s.base:Show()
    if tone == "bands" then
        for _, b in ipairs(bandsOf(l, s)) do
            ok, err = B.Give(b.SetValue, v, b, v)
            if not ok then return false, err end
            b:Show()
        end
    elseif s.bands then
        for _, b in ipairs(s.bands) do b:Hide() end
    end
    return true
end
local function feedOthers(l, r, tone)
    for i = 1, r.n do
        if r.has[i] then
            local ok, err = feed(l, i, r.vals[i], tone)
            if not ok then return false, err end
        elseif l.sets[i] then hideSet(l.sets[i]) end
    end
    hideFrom(l, r.n + 1)
    return true
end
local function feedMine(l, r, tone)
    hideFrom(l, 2)
    return feed(l, 1, r.mine or 0, tone)
end
local function flash(l, on)
    on = on and true or false
    if l.flashing == on then return end
    l.flashing = on
    l.glow:SetShown(on)
    if on then ns.pulse.Add(l.glow) else ns.pulse.Remove(l.glow) end
end
local function dress(l, mode)
    local tone, edge, blink = B.Style(mode)
    color(l.edge, edge)
    flash(l, blink)
    return tone
end
-- Where a layer stands: the whole bar, or a half of it (two thin bars).
local function stand(l, f, where)
    if where == nil then l:Hide() return end
    if l.where ~= where then
        l.where = where
        l:ClearAllPoints()
        if where == "bottom" then l:SetPoint("TOPLEFT", f, "LEFT", 0, -0.5) else l:SetPoint("TOPLEFT", f, "TOPLEFT") end
        if where == "top" then l:SetPoint("BOTTOMRIGHT", f, "RIGHT", 0, 0.5) else l:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT") end
        l.top:SetShown(where == "whole")   -- (no room for words in half a bar)
    end
    l:Show()
end

-- up: how far above its parent (set before its layers are made: theirs count from it).
function B.New(parent, up)
    local f = CreateFrame("Frame", nil, parent)
    f:SetFrameLevel((parent:GetFrameLevel() or 0) + (up or 1))
    f:SetHeight(B.HEIGHT)
    f.own, f.others = layer(f), layer(f)
    f.own:Hide(); f.others:Hide()
    return f
end
-- Put away (nothing left pulsing).
function B.Off(f)
    if not f then return end
    flash(f.own, false); flash(f.others, false)
    f:Hide()
end

-- (Only the game's own calls are tried here, never a function of Flow's: what fails is the game's answer, not a slip.)
local function byBoolean(f, yes)
    local ok, err = pcall(f.others.SetAlphaFromBoolean, f.others, yes, B.scale, 0)
    if ok then ok, err = pcall(f.own.SetAlphaFromBoolean, f.own, yes, 0, B.scale) end
    return ok, err
end
local function byCurve(f, yes)
    local eval = C_CurveUtil.EvaluateColorValueFromBoolean
    local ok, out = pcall(eval, yes, 1, 0)
    if ok then ok, out = pcall(f.others.SetAlpha, f.others, out) end
    if ok then ok, out = pcall(eval, yes, 0, 1) end
    if ok then ok, out = pcall(f.own.SetAlpha, f.own, out) end
    return ok, out
end
-- Which layer shows. -> the way it was done
local HIDDEN_WAYS = { "alpha", "curve" }
local function gate(f, r)
    if r.mode then
        local theirs = B.OfOthers(r.mode)
        f.others:SetAlpha(1); f.own:SetAlpha(1)
        stand(f.others, f, theirs and "whole" or nil)
        stand(f.own, f, (not theirs) and "whole" or nil)
        return r.way
    end
    local way = r.way
    for _, try in ipairs(HIDDEN_WAYS) do
        if way == try then
            local ok, err = (try == "alpha" and byBoolean or byCurve)(f, r.tanking)
            if ok then
                -- (Known only by a value that really is hidden: the samples hand plain ones.)
                if isSecret(r.tanking) then B.can[try] = true end
                break
            end
            refuse(try, err, r.tanking)
            way = (try == "alpha" and B.can.curve ~= false) and "curve" or "two"
        end
    end
    if way == "two" then f.others:SetAlpha(1); f.own:SetAlpha(1) end
    local own, theirs = B.Layout(way, r.tank)
    stand(f.own, f, own); stand(f.others, f, theirs)
    return way
end

-- Draws what B.Read found. -> the way it was told, or nil: this game won't fill a bar from a hidden number.
function B.Paint(f, r)
    if r.plain then
        f.others:Hide(); flash(f.others, false)
        local value = B.Fill(r.mode, r.mine, r.closest)
        local tone = dress(f.own, r.mode)
        if tone == "bands" then tone = B.Band(value) end
        f.own:SetAlpha(1)
        stand(f.own, f, "whole")
        feed(f.own, 1, value, tone)
        hideFrom(f.own, 2)
        local pct = value
        if B.OfOthers(r.mode) then pct = r.closest end
        local name, num = B.Words(r.mode, pct, r.name)
        f.own.name:SetText(name); f.own.num:SetText(num)
        f:Show()
        return r.way
    end
    if P.secretBars == false then return nil end
    local mineMode = r.tank and "lost" or "pull"
    local theirMode = r.mode and B.OfOthers(r.mode) and r.mode or (r.tank and "hold" or "onyou")
    local ownTone, theirTone = dress(f.own, mineMode), dress(f.others, theirMode)
    local ok, err = feedMine(f.own, r, ownTone)
    if ok then ok, err = feedOthers(f.others, r, theirTone) end
    if not ok then
        P.secretBars, P.secretBarsWhy = false, tostring(err)
        ns:Log("threat", "the game won't fill a bar from a hidden threat number: " .. tostring(err))
        if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "threat bar", "fill", "refused a hidden value: " .. tostring(err)) end
        B.Off(f)
        return nil
    end
    if isSecret(r.mine) or isSecret(r.tanking) then P.secretBars = true end
    -- The words: your own share is this layer's own figure, so it may be shown; who of the others is closest can't
    -- be told without comparing, so no name and no figure there.
    local okT, text = pcall(string.format, "%.0f%%", r.mine)
    f.own.num:SetText(okT and text or "")
    f.own.name:SetText("")
    local name = B.Words(theirMode, nil, nil)
    f.others.name:SetText((theirMode == "hold" and r.listed > 0) and "" or name)
    f.others.num:SetText("")
    local way = gate(f, r)
    f:Show()
    return way
end

-------------------------------------------------------------------------------
-- On a nameplate
-------------------------------------------------------------------------------
local work = {}
-- Right under the health bar and as wide; under the cast bar and its spell's name while it casts (PlateCombo.lua's rules).
function B.Place(f, plate, unit)
    local PC = ns.plateCombo
    local under, what, drop = PC.Hang(plate, unit)
    if f.under == under and f.drop == drop then return end
    f.under, f.drop, B.under = under, drop, what
    f:ClearAllPoints()
    if what == "plate" then
        f:SetSize(PC.WIDTH, B.HEIGHT)
        f:SetPoint("TOP", plate, "BOTTOM", 0, -B.DROP - drop)
    else
        f:SetPoint("TOPLEFT", under, "BOTTOMLEFT", 0, -B.DROP - drop)
        f:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", 0, -B.DROP - drop)
    end
end
-- -> true: drawn; false: nothing to show; nil: can't be drawn on this game (the badge then)
function B.Update(plate, unit, tank, units, raid)
    local f = plate.FlowThreatBar
    B.Calibrate()
    if not B.Read(work, unit, tank, units, raid) then B.Off(f) return false end
    if not f then
        f = B.New(plate, 10)
        plate.FlowThreatBar = f
    end
    local way = B.Paint(f, work)
    if not way then B.Off(f) return nil end
    B.Place(f, plate, unit)
    local did = way .. (work.plain and "" or ", numbers hidden") .. (work.mode and (": " .. work.mode) or "")
    B.used[did] = (B.used[did] or 0) + 1
    P.lastState, P.lastHidden = work.mode or "on you or not: hidden", not work.plain
    B.Sample(f, unit, tank, units, way)
    return true
end

-------------------------------------------------------------------------------
-- What the game answered, for the diagnostics: a few samples a fight, only what may be read
-------------------------------------------------------------------------------
B.SAMPLES, B.KEEP = 4, 16
B.samples, B.taken, B.seenKeys = {}, 0, {}
function B.FightStarts() B.taken = 0; wipe(B.seenKeys) end
-- Pure-ish: one answer in words. ok, v: from pcall
function B.Said(there, ok, v)
    if not there then return "no such call" end
    if not ok then return "error: " .. tostring(v):sub(1, 80) end
    if isSecret(v) then return "hidden" end
    return tostring(v)
end
local function threatWords(who, unit)
    local ok, tanking, status, scaled, raw = B.Ask(who, unit)
    if not ok then return "error" end
    return string.format("on it %s, status %s, scaled %s, raw %s", B.Said(true, true, tanking), B.Said(true, true, status), B.Said(true, true, scaled), B.Said(true, true, raw))
end
function B.Sample(f, unit, tank, units, way)
    if B.taken >= B.SAMPLES then return end
    -- (One of each kind: a mob that's after you, one that isn't, each way of telling.)
    local okI, onMe = B.AskTarget(unit)
    local key = way .. B.Said(true, okI, onMe)
    if B.seenKeys[key] then return end
    B.seenKeys[key], B.taken = true, B.taken + 1
    local S = C_Secrets
    local values, state = S and S.ShouldUnitThreatValuesBeSecret, S and S.ShouldUnitThreatStateBeSecret
    local out = { string.format("%s %s, %d other(s) asked, told by %s", date and date("%H:%M:%S") or "", tank and "tanking" or "not tanking", #units, way) }
    out[#out + 1] = "you: " .. threatWords("player", unit)
    out[#out + 1] = "UnitThreatSituation " .. B.Said(UnitThreatSituation, B.AskState(unit))
    out[#out + 1] = "UnitThreatLeadSituation " .. B.Said(UnitThreatLeadSituation, pcall(UnitThreatLeadSituation or type, "player", unit))
    out[#out + 1] = "its target is you: " .. B.Said(true, okI, onMe)
    out[#out + 1] = "the game says values are hidden: " .. B.Said(values, pcall(values or type, "player", unit)) .. ", state: " .. B.Said(state, pcall(state or type, "player", unit))
    if units[1] then out[#out + 1] = units[1] .. ": " .. threatWords(units[1], unit) end
    out[#out + 1] = string.format("layers: yours %s, theirs %s", B.Said(true, pcall(f.own.GetAlpha, f.own)), B.Said(true, pcall(f.others.GetAlpha, f.others)))
    B.samples[#B.samples + 1] = table.concat(out, "; ")
    if #B.samples > B.KEEP then table.remove(B.samples, 1) end
end

local function canWords(what)
    local c, why = B.can[what], B.why[what]
    local said = c == nil and "ready, not tried with a hidden value yet" or c and "takes a hidden value" or "can't be used"
    return said .. (why and " (" .. why .. ")" or "")
end
function B.Lines()
    pcall(B.Calibrate)
    local out = { string.format("  the bar: hung under %s; the calls: UnitThreatSituation %s, UnitThreatLeadSituation %s, C_Secrets %s",
        tostring(B.under or "nothing yet"), UnitThreatSituation and "there" or "missing", UnitThreatLeadSituation and "there" or "missing", C_Secrets and "there" or "missing") }
    out[#out + 1] = "  a layer shown by a hidden yes / no, SetAlphaFromBoolean: " .. canWords("alpha")
    out[#out + 1] = "  the same by EvaluateColorValueFromBoolean: " .. canWords("curve")
    local used = {}
    for k, n in pairs(B.used) do used[#used + 1] = k .. " x" .. n end
    table.sort(used)
    out[#out + 1] = "  how \"is it on you\" was told this session: " .. (#used > 0 and table.concat(used, "; ") or "no bar drawn yet")
    if B.readError then out[#out + 1] = "  the threat call failed: " .. B.readError end
    for _, s in ipairs(B.samples) do out[#out + 1] = "  sample " .. s end
    return out
end
