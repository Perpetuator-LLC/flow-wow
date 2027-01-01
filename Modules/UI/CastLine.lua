-------------------------------------------------------------------------------
-- Flow - UI/CastLine.lua
-- (26.53.156) A cast on any status bar: it grows in every frame, its seconds ten times a second, and nothing runs when nobody
-- casts. "It looks very choppy ... chunk versus like a nice smooth bar growing."
--
-- WHY IT WAS CHOPPY. The bar was moved in every frame already, but it was told the time itself: thousandths of a second since
-- the computer started. A status bar keeps that in a number that's only so long, so after a few days it goes up in steps: 64
-- thousandths from the sixth day, 128 from the twelfth. So a cast is told from its own start now, 0 to its length.
--
-- THREE WAYS, the first that works for a cast:
--   own     its times can be read: how long it has run, set in every frame its bar is seen.
--   game    the game hides its times (dungeons): the game's own timer for bars (SetTimerDuration) runs it. Whether an add-on may
--           hand it a hidden one is for the game to say: C.refused has what it said, for casts and for channels.
--   eased   it won't: the hidden start and end go to the bar as they are, which takes those, with the time itself, and the game's
--           own smoothing (ExponentialEaseOut) glides over the steps.
-- C.Lines says how many of each.
-------------------------------------------------------------------------------

local _, ns = ...
local C = {}
ns.castLine = C

C.AMBER, C.GREY = { 1.00, 0.70, 0.15 }, { 0.62, 0.62, 0.64 }     -- a cast you can interrupt, one you can't
C.DARK = 0.38            -- how much of its colour is behind a cast bar that shows it there
C.CHECK = 0.1            -- seconds between two looks at the seconds left
C.running = {}           -- [bar] = its cast
C.following = {}         -- [bar] = at: what C.Follow moves
C.refused = {}           -- [false or true (a channel)] = why the game's timer wouldn't
function C.NewStats() return { own = 0, game = 0, eased = 0 } end
C.stats = C.NewStats()
ns:Register("testAside", "cast lines", {
    of = function() return C end, keep = { "stats", "refused" }, start = function(t) t.stats, t.refused = t.NewStats(), {} end,
    empty = { "running", "following" },         -- (26.53.279) the casts under way are the player's: a test neither sees nor ends them
})
ns:Register("testAside", "cast lines go on", { take = function() end, back = function() C.Wake() end })

local function hidden(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
function C.Hidden(v) return hidden(v) end

-- The game's calls (the self-tests stand in for these).
function C.Duration(unit, channel)
    local get = channel and UnitChannelDuration or UnitCastingDuration
    return get(unit)
end
function C.Timer(bar, duration, channel)
    local way, ease = Enum.StatusBarTimerDirection, Enum.StatusBarInterpolation
    bar:SetTimerDuration(duration, ease and ease.Immediate, way and (channel and way.RemainingTime or way.ElapsedTime))
end
function C.Eased(bar, ms)
    local ease = Enum and Enum.StatusBarInterpolation
    bar:SetValue(ms, ease and ease.ExponentialEaseOut)
end

-- What `unit` casts now, into c: { unit, name, start, finish (thousandths of a second), channel, locked, craft (making something) }; name, start, finish and
-- locked may be hidden. -> casting?
local function said(c, unit, channel, ...)
    if select("#", ...) < 5 then return false end
    local spell, _, _, start, finish, craft, seventh, eighth = ...
    c.unit, c.name, c.start, c.finish, c.channel = unit, spell, start, finish, channel
    if channel then c.locked = seventh else c.locked = eighth end
    c.craft = craft
    return true
end
function C.Read(c, unit) return said(c, unit, false, UnitCastingInfo(unit)) or said(c, unit, true, UnitChannelInfo(unit)) end

-- How far along it is, in seconds, for a cast whose times can be read: up, or down for a channel. Pure.
function C.At(c, now)
    local at = c.channel and c.finish / 1000 - now or now - c.start / 1000
    return math.max(0, math.min((c.finish - c.start) / 1000, at))
end

-- How its seconds are written from now on: "%.1fs", or nil: the number alone.
function C.Form(c, form) c.form, c.tenth = form or nil, nil end
-- Its seconds in c.text, if it has one (c.form: how they're written).
local function seconds(c, now)
    local text = c.text
    if not text then return end
    if c.way == "own" then
        local tenth = math.floor(math.max(0, c.finish / 1000 - now) * 10 + 0.01)
        if c.tenth ~= tenth then c.tenth = tenth; text:SetFormattedText(c.form or "%.1f", tenth / 10) end
        return
    end
    if c.noSecs then return end
    local ok, left = pcall(function() return C.Duration(c.unit, c.channel):GetRemainingDuration() end)
    if ok and (hidden(left) or left ~= nil) then ok = pcall(text.SetFormattedText, text, c.form or "%.1f", left) else ok = false end
    if not ok then c.noSecs = true; text:SetText("") end
end

local every, look = CreateFrame("Frame"), CreateFrame("Frame")
every:Hide(); look:Hide()
C._every, C._look = every, look          -- (tests)
function C.Wake()
    local any, move = next(C.running) ~= nil, false
    for _, c in pairs(C.running) do if c.way ~= "game" then move = true break end end
    look:SetShown(any); every:SetShown(move or next(C.following) ~= nil)
end

-- Runs c on a bar, in the place of what ran there. c: as C.Read has it, and text (its seconds), over() -> is it over? (one whose
-- times are hidden has nothing else to end it), after(bar) -> called when it is.
function C.Run(bar, c)
    local now = GetTime()
    C.running[bar] = c
    c.tenth, c.noSecs = nil, nil
    if c.text then c.text:SetText("") end
    local channel = c.channel and true or false
    c.channel = channel
    if not (C.Hidden(c.start) or C.Hidden(c.finish)) and type(c.start) == "number" and type(c.finish) == "number" then
        c.way = "own"
        bar:SetMinMaxValues(0, math.max(0.001, (c.finish - c.start) / 1000))
        bar:SetValue(C.At(c, now))
    else
        local ok = false
        if not C.refused[channel] then
            local why
            ok, why = pcall(function() C.Timer(bar, C.Duration(c.unit, channel), channel) end)
            if not ok then C.refused[channel] = tostring(why) end
        end
        c.way = ok and "game" or "eased"
        -- (A channel whose times are hidden fills up, as a cast does: the difference can't be worked out.)
        if not ok then pcall(function() bar:SetMinMaxValues(c.start, c.finish); bar:SetValue(now * 1000) end) end
    end
    C.stats[c.way] = C.stats[c.way] + 1
    bar:Show()
    seconds(c, now)
    C.Wake()
end
function C.Stop(bar)
    local c = C.running[bar]
    if not c then return false end
    C.running[bar] = nil
    bar:Hide()
    if c.text then c.text:SetText("") end
    C.Wake()
    return true
end
function C.On(bar) return C.running[bar] ~= nil end

-- (26.53.158) Something longer than one cast (a batch), moved the same way: at(now) -> the value for the bar, and whether that was
-- the last of it. The bar's own lowest and highest stay, and it isn't shown or hidden here.
function C.Follow(bar, at) C.following[bar] = at; C.Wake() end
function C.Unfollow(bar)
    if C.following[bar] then C.following[bar] = nil; C.Wake() end
end

-- One step of one cast. An error in it ends that one, and the others run on; c.slip(err) is whose it is (nil: an error as any other).
local function one(bar, c, fn, now)
    local ok, res = pcall(fn, bar, c, now)
    if ok then return res end
    C.running[bar] = nil
    if not c.slip then error(res, 0) end
    c.slip(res)
    return true
end
local function grow(bar, c, now)
    if c.way == "own" then bar:SetValue(C.At(c, now)) else C.Eased(bar, now * 1000) end
end
-- -> was it the end of it?
local function look1(bar, c, now)
    if (c.over and c.over()) or (c.way == "own" and now >= c.finish / 1000 + 0.3) then
        C.Stop(bar)
        if c.after then c.after(bar) end
        return true
    end
    seconds(c, now)
end
-- Every frame: only the bars that are seen.
function C.Move(now)
    for bar, at in pairs(C.following) do
        if bar:IsVisible() then
            local value, last = at(now)
            bar:SetValue(value)
            if last then C.Unfollow(bar) end
        end
    end
    for bar, c in pairs(C.running) do
        if c.way ~= "game" and bar:IsVisible() then one(bar, c, grow, now) end
    end
end
-- (26.53.279: all that are over in one look. It ended one and left the rest to the next. From a list of its own: one that ends may begin another.)
local bars = {}
function C.Look(now)
    local n = 0
    for bar in pairs(C.running) do n = n + 1; bars[n] = bar end
    for i = 1, n do
        local bar = bars[i]
        bars[i] = nil
        local c = C.running[bar]
        if c then one(bar, c, look1, now) end
    end
end
ns.perf.SetOnUpdate(every, function() C.Move(GetTime()) end)
ns.perf.SetOnUpdate(look, function() C.Look(GetTime()) end, C.CHECK)

-- The colour of a cast: amber, or grey for one you can't interrupt; the game mixes it where it hides which. text: a text in the
-- same colour (nil: none, as for one that stands in the bar). bar.ground: what's behind its fill, if that's to be a dark shade of the same, so
-- that a cast that has only just begun is seen as one from afar. -> true: the text was given the game's own mix (C.Plain takes it off)
local amber, grey, under, over
local function dark(c) return c[1] * C.DARK, c[2] * C.DARK, c[3] * C.DARK end
function C.Color(bar, text, locked)
    if C.Hidden(locked) then
        local ok = pcall(function()
            amber = amber or CreateColor(C.AMBER[1], C.AMBER[2], C.AMBER[3], 1)
            grey = grey or CreateColor(C.GREY[1], C.GREY[2], C.GREY[3], 1)
            if text then text:SetTextColor(1, 1, 1); text:SetVertexColorFromBoolean(locked, grey, amber) end
            bar:GetStatusBarTexture():SetVertexColorFromBoolean(locked, grey, amber)
            if bar.ground then
                under, over = under or CreateColor(dark(C.GREY)), over or CreateColor(dark(C.AMBER))
                bar.ground:SetVertexColorFromBoolean(locked, under, over)
            end
        end)
        if ok then return true end
        locked = false
    end
    local c = locked and C.GREY or C.AMBER
    bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    if bar.ground then bar.ground:SetVertexColor(dark(c)) end
    if text then text:SetTextColor(c[1], c[2], c[3]) end
    return false
end
function C.Plain(text) text:SetVertexColor(1, 1, 1, 1); text:SetTextColor(1, 1, 1) end

function C.Lines()
    local st, r = C.stats, C.refused
    return { string.format("  cast bars: from their own start %d, by the game's timer %d, smoothed by the game %d%s%s", st.own, st.game, st.eased,
        r[false] and ("; the timer refused a cast: " .. r[false]) or "", r[true] and ("; and a channel: " .. r[true]) or "") }
end
