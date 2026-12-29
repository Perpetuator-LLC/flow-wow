-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonsStay.lua
-- (0.35.948) How long buttons 2 to 4 stay on screen out of a fight.
--
-- "My fourth button seems to always stay activated ... after a battle it would keep showing for a
-- little while, and if I start healing myself it keeps showing; that timer just keeps resetting until
-- I'm not doing anything. And some of the buttons we should be able to pick that they're going to stay
-- visible forever."
--
-- Three rules, each a number or a choice here, asked by the buttons' own show and hide (ExtraButton.lua
-- for buttons 3 and 4, BuffButton.lua for button 2), which only ever run out of a fight:
--
--   Going quiet. A button is up because something of its jobs is due (a buff that's off, food, a cure).
--     Shown for BS.QUIET_AFTER seconds and not pressed, it goes away: Mark of the Wild due in Orgrimmar
--     held button 4 up for the whole visit (the diagnostics of 13 Dec: "UP for 3 min 7 s"). It comes back
--     when something changes: a fight starts or ends, you leave a city or rest area, something else
--     becomes due, the same thing is done and due again, or you press the button. An enemy targeted
--     never goes quiet (that's a fight near, not a job waiting).
--     (26.53.41) Nor does a buff of yours that's off out in the world, or the quest's item while you stand where
--     it's used: BS.Keeps, the one place that says what never goes quiet. "The flow buttons still aren't suggesting
--     that I use the buffs when my buffs fall off": Mark of the Wild was off 22 minutes, 8 of them on the key of a
--     button that had gone quiet after its 30 seconds.
--   Staying after a press. Any press of a button (its key, a modifier, a click on a small icon) keeps it
--     AF.SECS seconds from that press, so it stays while you keep using it and goes when you stop. After
--     a fight, while every button is up, a press restarts that time for all of them (AfterFight.lua).
--   Always show: it stays up with what its key casts.
--
-- (26.52.57) Going quiet and Always show are two things (one is about something due that you leave alone, the
-- other about nothing being due), but a player has one question: when does this button show? So it's one
-- choice per button, on its tab in Flow Buttons (BS.CHOICES), from least to most on screen:
--   "Hide with nothing to do"      goes with nothing due, and quiet when what's due is left alone (as it comes;
--                                  never with a buff of yours off out in the world: BS.Keeps)
--   "Stay while something is due"  goes with nothing due, never quiet
--   "Always show"                  stays (what's due is still said quietly after a while)
-- It was two ticks for button 2, one each for 3 and 4, and one for going quiet on every button at once
-- (ns.db.buttonsQuiet): a button you haven't chosen for since still goes by that last one.
-------------------------------------------------------------------------------

local _, ns = ...
local BS = {}
ns.buttonsStay = BS

BS.QUIET_AFTER = 30   -- seconds a due thing is shown, unpressed, before its button goes quiet
BS.PRESSED_WORDS = "you pressed it (it stays a few seconds from each press)"

local function J() return ns.buttons end
local function AF() return ns.afterFight end

-------------------------------------------------------------------------------
-- Going quiet
-------------------------------------------------------------------------------
-- Pure: does a button go quiet? own: your choice for it (true / false; nil: never made); all: the tick there was
-- for every button until 26.52.57 (nil: as it comes, on).
function BS.QuietOf(own, all)
    if own ~= nil then return own == true end
    return all ~= false
end
-- Where button b's own choices are kept (button 2's with its own settings, 3 and 4 with their keys).
local function saved(b)
    if not (ns.db and b and b >= 2) then return nil end
    if b == 2 then ns.db.buffButton = ns.db.buffButton or {}; return ns.db.buffButton end
    return J() and J().Extra(b) or nil
end
function BS.QuietOn(b)
    local own = saved(b)
    return BS.QuietOf(own and own.quiet, ns.db and ns.db.buttonsQuiet)
end

-- One look at a button. st: its state, kept between looks { seen = { [id] = true }, since, quiet };
-- ids: what's due on it now (nil or empty: nothing); wake: something changed since the last look (a
-- fight, a rest area left); pressedAt: when it was last pressed (nil: never). -> quiet?
-- Pure but for st.
function BS.QuietStep(st, ids, now, wake, pressedAt)
    if not ids or #ids == 0 then
        st.seen, st.since, st.quiet = nil, nil, false
        return false
    end
    local have, new = {}, false
    for _, id in ipairs(ids) do
        have[id] = true
        if not (st.seen and st.seen[id]) then new = true end
    end
    st.seen = have
    if new or wake or not st.since then st.since, st.quiet = now, false end
    if pressedAt and pressedAt > st.since then st.since, st.quiet = pressedAt, false end
    if now - st.since >= BS.QUIET_AFTER then st.quiet = true end
    return st.quiet
end

-- (26.53.41) Pure: a due step that never goes quiet, and why, in words; nil: it may. The one place that decides it.
--   s.keepUp: a buff your rotation keeps up that's off or about to run out (any class's: E.KeepRule). Not in a city or
--   an inn (resting), where it would only run down.
--   s.here: a quest's item, and you stand where the step you're on uses it.
function BS.Keeps(s, resting)
    if type(s) ~= "table" then return nil end
    if s.keepUp and not resting then return "a buff of yours is off" end
    if s.here then return "you stand where that quest's item is used" end
    return nil
end
-- The first of a button's due steps that keeps it up: -> why, the step.
function BS.KeepsAny(steps, resting)
    for _, s in ipairs(steps or {}) do
        local why = BS.Keeps(s, resting)
        if why then return why, s end
    end
    return nil
end

BS.state = {}       -- [b] = st
BS.wakeAt = 0       -- when something last changed (a fight began or ended, you left a rest area)
BS.wakeWhy = nil
BS.pressedAt = {}   -- [b] = GetTime() of its last press out of a fight
BS.touchedAt = {}   -- (26.52.25) [b] = of its last press, in a fight or not: food doesn't come under your finger then (ButtonPlan.lua)
BS.quietCount = {}  -- [b] = times it went quiet this session (the diagnostics)

function BS.Wake(why, now)
    BS.wakeAt, BS.wakeWhy = now or GetTime(), why
end
-- Button b now: is what's due on it left alone long enough to go quiet? hostile: an enemy is targeted
-- (never quiet, and the wait starts again after). Set to stay while something is due: never. steps: the due steps
-- themselves: with one that never goes quiet (BS.Keeps) the button stays, and what's left after it is shown afresh.
function BS.Quiet(b, ids, now, hostile, steps)
    local st = BS.state[b]
    if not st then st = {}; BS.state[b] = st end
    st.keeps = not hostile and steps and BS.KeepsAny(steps, ns.rotation.Resting()) or nil
    if hostile or st.keeps or not BS.QuietOn(b) then
        st.seen, st.since, st.quiet = nil, nil, false
        return false
    end
    local wake = BS.wakeAt > (st.wakeSeen or 0)
    st.wakeSeen = BS.wakeAt
    local was = st.quiet
    local quiet = BS.QuietStep(st, ids, now, wake, BS.pressedAt[b])
    if quiet and not was then BS.quietCount[b] = (BS.quietCount[b] or 0) + 1 end
    return quiet
end
-- Pure: what "buttons up" says of a button gone quiet. why: what was due ("Mark of the Wild on Ctrl is due (buff)").
function BS.QuietWords(why)
    return string.format("gone quiet: %s, shown %d s and not pressed (back at a fight, on leaving a rest area, when something else is due, or when you press it)",
        tostring(why or "what was due"), BS.QUIET_AFTER)
end

ns:On("PLAYER_REGEN_DISABLED", function() BS.Wake("a fight began") end)
ns:On("PLAYER_REGEN_ENABLED", function() BS.Wake("a fight ended") end)
-- Pure: did you just leave a rest area (a city, an inn)? was / is: resting before and now.
function BS.LeftRest(was, is) return was == true and is == false end
BS.resting = nil
ns:On("PLAYER_UPDATE_RESTING", function()
    local E = ns.rotation
    local is = E and E.Resting and E.Resting() or false
    if BS.LeftRest(BS.resting, is) then BS.Wake("you left a rest area") end
    BS.resting = is
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    local E = ns.rotation
    BS.resting = E and E.Resting and E.Resting() or false
end)

-------------------------------------------------------------------------------
-- Staying after a press
-------------------------------------------------------------------------------
-- Pure: is a button still up for its last press? at: when (nil: never); secs: how long a press keeps it.
function BS.PressedUpAt(at, now, secs)
    return at ~= nil and now - at >= 0 and now - at < (secs or 0)
end
function BS.PressSecs()
    local a = AF()
    return a and a.SECS or 7
end
-- (The same switch as the buttons kept up after a fight: one setting for "stay while I use them".)
function BS.PressedUp(b, now)
    local a = AF()
    if a and a.On and not a.On() then return false end
    return BS.PressedUpAt(BS.pressedAt[b], now or GetTime(), BS.PressSecs())
end
-- A press of button b (2 to 4), out of a fight: it stays from now, and after a fight so do the others.
-- inCombat: in a fight nothing is shown or hidden, so nothing is noted.
function BS.Pressed(b, now, inCombat)
    if inCombat or not b or b < 2 then return false end
    now = now or GetTime()
    BS.pressedAt[b] = now
    local a = AF()
    if a and a.Pressed and a.On() then a.Pressed(now) end
    return true
end

-- Every press of the real buttons: their own clicks (a key is a click of the button) and their small icons.
BS.FRAMES = { FlowBuffButton = 2, FlowButton3 = 3, FlowButton4 = 4 }
local hooked = {}
local function hook(frame, b)
    if not (frame and frame.HookScript) or hooked[frame] then return end
    hooked[frame] = true
    pcall(frame.HookScript, frame, "PostClick", function(_, mouse)
        if mouse == "RightButton" then return end   -- (the menu)
        BS.touchedAt[b] = GetTime()
        BS.Pressed(b, GetTime(), InCombatLockdown() and true or false)
    end)
end
function BS.HookAll()
    for name, b in pairs(BS.FRAMES) do
        local btn = _G[name]
        hook(btn, b)
        for _, p in ipairs(btn and btn.presses or {}) do hook(p, b) end
    end
    -- Button 2's small icons (CareKeys.lua).
    local K = ns.careKeys
    local okD, deck = pcall(function() return K and K.DeckEntries and K.DeckEntries() end)
    for _, e in ipairs(okD and type(deck) == "table" and deck or {}) do
        if type(e) == "table" and e.frame and e.frame.IsObjectType and e.frame:IsObjectType("Button") then hook(e.frame, 2) end
    end
end
-- (Buttons 3 and 4 are built when you first have them: looked for again now and then, as the press audit does.)
if C_Timer and C_Timer.NewTicker and ns.perf and ns.perf.NewTicker then ns.perf.NewTicker(5, function() pcall(BS.HookAll) end) end

-------------------------------------------------------------------------------
-- Always show
-------------------------------------------------------------------------------
-- Pure: is button b set to always show? fill: button 2's choice (ns.db.buffButton.fillKey); extra: button
-- 3 or 4's saved table (ns.db.extraButtons[b]); nextBuff: button 2 is kept up with your next buff (BB.NextBuff:
-- its tick, while Buffs is one of its jobs).
-- (26.52.25) One answer to "does button 2 stay up": the menu read only fillKey and said "Hide" while the other
-- tick kept the button on screen.
function BS.AlwaysOf(b, fill, extra, nextBuff)
    if b == 2 then return fill == true or nextBuff == true end
    return type(extra) == "table" and extra.always == true
end
local function nextBuff()
    local BB = ns.buffButton
    return BB and BB.NextBuff and BB.NextBuff() or false
end
function BS.Always(b)
    if not (ns.db and b and b >= 2) then return false end
    local bb = ns.db.buffButton
    return BS.AlwaysOf(b, bb and bb.fillKey, b >= 3 and ns.db.extraButtons and ns.db.extraButtons[b] or nil, b == 2 and nextBuff())
end
-- What button b does with nothing due, in words (the diagnostics): your choice, and for button 2 which tick it is.
function BS.Words(b)
    if b == 2 and nextBuff() then return "always show (your next buff)" end
    if BS.Always(b) then return "always show" end
    local bb = ns.db and ns.db.buffButton
    return (BS.QuietOn(b) and "hides with nothing to do" or "stays while something is due")
        .. ((b == 2 and bb and bb.always == true) and " (\"always shows my next buff\" is ticked, but Buffs isn't its job)" or "")
end
-- Out of a fight only (the buttons can't be shown or hidden in one; their next look applies it).
function BS.SetAlways(b, on)
    if not (ns.db and b and b >= 2) then return false end   -- (26.51.47: saved in a fight too; the button shows or goes as the game lets it)
    on = on and true or false
    if b == 2 then
        ns.db.buffButton = ns.db.buffButton or {}
        ns.db.buffButton.fillKey = on or nil
        if not on then ns.db.buffButton.always = nil end   -- (26.52.25: Hide means hide: the next-buff tick goes too)
    else
        local e = J() and J().Extra(b)
        if not e then return false end
        e.always = on or nil
    end
    return true
end
-- The one choice (see the top). -> "hide", "due" or "always"
function BS.Show(b)
    if BS.Always(b) then return "always" end
    return BS.QuietOn(b) and "hide" or "due"
end
-- Always show leaves the other half as it was: picked, then picked away from, nothing else has changed.
function BS.SetShow(b, choice)
    if not BS.SetAlways(b, choice == "always") then return false end
    if choice ~= "always" then saved(b).quiet = choice == "hide" end
    return true
end
BS.CHOICES = {
    { key = "hide", text = "Hide with nothing to do",
      tip = "As it comes: this button is on screen while something of its jobs is due, for a few seconds after you press it, after a fight, and while you hold Shift, Ctrl or Alt. "
          .. "Out in the world a buff of yours that's off keeps it on screen until you cast it, and so does a quest's item where you use it. "
          .. "Anything else due that you leave alone for " .. BS.QUIET_AFTER .. " seconds (food, or a buff in a city or inn) doesn't hold it up; it comes back at a fight, when you leave a city or inn, "
          .. "when something else is due, or when you press its key. Its key still casts what it would show." },
    { key = "due", text = "Stay while something is due",
      tip = "It goes with nothing to do, but stays for as long as a buff, food or a cure is due, also when you leave it alone, and in a city or inn too." },
    { key = "always", text = "Always show",
      tip = "This button stays on screen out of a fight too, showing what its key casts when nothing is due." },
}
-- Why button b is kept on screen with nothing due (words for "buttons up"), or nil.
function BS.KeptWhy(b, now)
    if BS.PressedUp(b, now) then return BS.PRESSED_WORDS end
    if BS.Always(b) then return "set to always show (Flow Buttons)" end
    return nil
end

-------------------------------------------------------------------------------
-- The diagnostics ("buttons up") and the settings
-------------------------------------------------------------------------------
function BS.Lines(now)
    now = now or GetTime()
    local out = {}
    out[#out + 1] = string.format("  a due thing shown %d s and not pressed goes quiet, unless a button stays while something is due; never a buff of yours that's off out in the world, or a quest's item where it's used; a press keeps a button %d s; last wake: %s",
        BS.QUIET_AFTER, BS.PressSecs(),
        BS.wakeWhy and string.format("%s, %.0f s ago", BS.wakeWhy, now - BS.wakeAt) or "none this session")
    for b = 2, J() and J().Count() or 1 do
        local st = BS.state[b] or {}
        local due = {}
        for id in pairs(st.seen or {}) do due[#due + 1] = id end
        table.sort(due)
        out[#out + 1] = string.format("    button %d: %s; due and waiting: %s%s; gone quiet %d time(s); last pressed: %s", b,
            BS.Words(b),
            st.keeps and ("it stays: " .. st.keeps) or #due > 0 and table.concat(due, ", ") or "nothing",
            st.since and string.format(" for %.0f s%s", now - st.since, st.quiet and " (quiet)" or "") or "",
            BS.quietCount[b] or 0,
            BS.pressedAt[b] and string.format("%.0f s ago", now - BS.pressedAt[b]) or "not this session")
    end
    return out
end

-- (own: Flow Buttons has them as one choice on the button's tab; these are the same answer, for Flow Settings' search.)
if ns.settings and ns.settings.AddCheck then
    for b = 2, 4 do
        ns.settings:AddCheck{ group = "screen", topic = "general.windows", window = "buttons", part = "show", own = "when it shows, on the button's tab",
            label = string.format("Button %d always shows", b),
            note = "(off: it hides when there's nothing to do)",
            synonyms = { "hide", "always show", "stay", "goes away" },
            tip = "Off (as it comes): the button is on screen while something of its jobs is due, for a few seconds after you press it, and after a fight. "
                .. "On: it stays on screen out of a fight too, showing what its key casts. Also in Flow Buttons, on the button's tab. In a fight it's saved at once; the button shows or goes as the game lets it.",
            get = function() return BS.Always(b) end,
            set = function(on) BS.SetAlways(b, on) end }
        ns.settings:AddCheck{ group = "screen", topic = "general.windows", window = "buttons", part = "show", own = "when it shows, on the button's tab",
            label = string.format("Button %d stays while something is due", b),
            note = "(off: it goes when you leave it alone)",
            synonyms = { "nobody presses", "half a minute", "goes away", "hide", "quiet" },
            tip = "Off (as it comes): up for something that's due (food, a cure, a buff in a city or inn), the button goes away when it has been shown " .. BS.QUIET_AFTER .. " seconds and you haven't pressed it. "
                .. "Out in the world a buff of yours that's off keeps it up until you cast it, and so does a quest's item where you use it. "
                .. "It comes back at a fight, when you leave a city or inn, when something else is due, or when you press its key. "
                .. "On: it stays for as long as the thing is due. Also in Flow Buttons, on the button's tab.",
            get = function() return not BS.QuietOn(b) end,
            set = function(on) local own = saved(b); if own then own.quiet = not on end end }
    end
end
