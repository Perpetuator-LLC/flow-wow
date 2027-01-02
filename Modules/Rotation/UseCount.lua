-------------------------------------------------------------------------------
-- Flow - Rotation/UseCount.lua
-- (26.53.315) What Flow's buttons are used for, counted: how often each press cast something, and how often the same spells
-- were cast another way.
--
-- "I don't know if you can tell how much I use the keybinds to do the heals." Nothing could: the press audit counts whether
-- a press did what its picture said, and keeps its last ones only. So each cast of yours adds one to a number, and nothing
-- else is kept: no time, no target, no name of anybody. By week, per character, the last UC.KEEP weeks.
--
--   the press  a button and one of its five presses, when the cast came of a click on it;
--   the frame  the mouse was on a unit frame: click casting, or a key that casts at the mouse;
--   other      the rest: the game's own bars, a macro, Flow Look's key.
--
-- And one thing to settle by the game itself: with a friendly player targeted, does a heal on Alt go to them, as on the
-- other presses? (Alt is also the game's own self-cast key. Its buttons ask for that key only when they're told to, and
-- Flow's aren't.) Two numbers a kind: on them, on you.
-------------------------------------------------------------------------------

local _, ns = ...
local A, E = ns.api, ns.rotation
local UC = {}
ns.useCount = UC

UC.KEEP = 6          -- weeks
UC.WINDOW = 0.5      -- a cast sent this soon after a press is that press's
UC.TOP = 14          -- spells named in the diagnostics
UC.SLOTS = { "key", "shift", "ctrl", "alt", "more" }

-- Pure: the week a moment is in, from a Monday (the first day of 1970 was a Thursday).
function UC.Week(now) return math.floor((now - 345600) / 604800) end
-- Pure: the press a click was. b: the button; id: Audit.lua's name for the click ("LeftButton+alt", "icon:ctrl", button 1's own).
local B1 = { ctrl = "ctrl", heal = "shift", emerg = "alt", more = "more" }
function UC.SlotOf(b, id)
    id = tostring(id)
    return id:match("^icon:(.+)$") or (b == 1 and B1[id]) or ns.emptyPress.SlotOf(id) or id:match("%+(.+)$") or "key"
end
-- Pure: this week's numbers, made when there are none, and the old weeks dropped.
function UC.Of(saved, week)
    saved.weeks = saved.weeks or {}
    local w = saved.weeks[week]
    if not w then
        w = { press = {}, spells = {}, heals = {} }
        saved.weeks[week] = w
        for k in pairs(saved.weeks) do if k <= week - UC.KEEP then saved.weeks[k] = nil end end
    end
    return w
end
-- Pure: adds one cast. c: { press = "3:shift" or nil, frame = the mouse was on a unit frame, spell, heal = "alt:them" or nil }
function UC.Add(w, c)
    local way = c.press and "button" or (c.frame and "frame") or "other"
    if c.press then w.press[c.press] = (w.press[c.press] or 0) + 1 end
    if c.spell then
        local s = w.spells[c.spell] or {}
        s[way] = (s[way] or 0) + 1
        w.spells[c.spell] = s
    end
    if c.heal then w.heals[c.heal] = (w.heals[c.heal] or 0) + 1 end
end

-------------------------------------------------------------------------------
-- Counting
-------------------------------------------------------------------------------
local press          -- { b, slot, at, used }: the last press of one of Flow's buttons
local sent = {}      -- [the cast's id] = what Add takes: counted once it went off

-- One of Flow's buttons is being clicked (Audit.lua, before its cast). A key clicks twice, down and up: once it has cast, the
-- other half isn't a new press.
function UC.Pressed(b, id, now)
    now = now or GetTime()
    local slot = UC.SlotOf(b, id)
    if press and press.used and press.b == b and press.slot == slot and now - press.at <= UC.WINDOW then return end
    press = { b = b, slot = slot, at = now }
end
-- Is the mouse on a frame of somebody's? (ClickHint.lua knows one: the game's, Flow's or another add-on's,
-- never one of Flow's buttons.)
function UC.OnFrame()
    local ok, unit = pcall(ns.clickHint.UnitUnderMouse)
    return ok and unit ~= nil
end
local function isHeal(spell) return ns.afterFight.IsHeal(spell, E.Definition and E:Definition() or nil) end
-- Who a heal from a press went on, with a friendly player targeted ("alt:them", "rest:you"), or nil.
-- Pure: slot; on: the name the game sent it at; them, you: names.
function UC.HealOn(slot, on, them, you)
    if not (on and them and you) or them == you then return nil end
    local who = on == them and "them" or (on == you and "you") or nil
    return who and ((slot == "alt" and "alt:" or "rest:") .. who) or nil
end
local function friend()
    if not UnitExists("target") or not E.Yes(UnitIsPlayer("target"), false) or not E.Yes(UnitIsFriend("player", "target"), false) then return nil end
    return A.Safe((UnitName("target")))
end
function UC.Sent(on, guid, spell, now)
    if not (guid and spell) then return end
    local c = { spell = spell }
    if press and not press.used and now - press.at <= UC.WINDOW then
        press.used = true
        c.press = press.b .. ":" .. press.slot
        if isHeal(spell) then c.heal = UC.HealOn(press.slot, on, friend(), A.Safe((UnitName("player")))) end
    else
        c.frame = UC.OnFrame()
    end
    sent[guid] = c
end
function UC.Done(guid, now)
    local c = guid and sent[guid]
    if not c then return false end
    sent[guid] = nil
    UC.Add(UC.Of(ns.db.buttonUse, UC.Week(now)), c)
    return true
end

ns:OnLoad(function(saved) saved.buttonUse = saved.buttonUse or {} end)
ns:PerCharacter("buttonUse")
ns:Register("testAside", "button use", { of = function() return ns.db and ns.db.buttonUse end, empty = { "weeks" } })

ns:On("UNIT_SPELLCAST_SENT", function(unit, on, guid, spellID)
    if unit ~= "player" then return end
    pcall(UC.Sent, A.Safe(on), A.Safe(guid), (A.SpellInfo(A.Safe(spellID) or 0)), GetTime())
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, guid)
    if unit == "player" then pcall(UC.Done, A.Safe(guid), time()) end
end)
-- (What was sent and never went off.)
ns:On("PLAYER_REGEN_ENABLED", function() wipe(sent) end)
function UC._Forget() press = nil; wipe(sent) end   -- (tests)

-------------------------------------------------------------------------------
-- The diagnostics' "what the buttons are used for"
-------------------------------------------------------------------------------
-- Pure: all weeks added up. -> { press, spells, heals }, how many weeks
function UC.Sum(weeks)
    local out, n = { press = {}, spells = {}, heals = {} }, 0
    for _, w in pairs(weeks or {}) do
        n = n + 1
        for _, field in ipairs({ "press", "heals" }) do
            for k, v in pairs(w[field]) do out[field][k] = (out[field][k] or 0) + v end
        end
        for spell, s in pairs(w.spells) do
            local o = out.spells[spell] or { button = 0, frame = 0, other = 0 }
            for way, v in pairs(s) do o[way] = o[way] + v end
            out.spells[spell] = o
        end
    end
    return out, n
end
local WORD = { key = "key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
-- Pure: the lines. heal(spell): is it a heal?
function UC.LinesOf(weeks, heal)
    local sum, n = UC.Sum(weeks)
    if n == 0 then return { "no cast counted yet on this character" } end
    local out = { string.format("casts counted on this character over %d week(s), from this one and the %d before:", n, UC.KEEP - 1) }
    for b = 1, 4 do
        local parts = {}
        for _, slot in ipairs(UC.SLOTS) do parts[#parts + 1] = WORD[slot] .. " " .. (sum.press[b .. ":" .. slot] or 0) end
        out[#out + 1] = "  button " .. b .. ": " .. table.concat(parts, ", ")
    end
    local h, list = { button = 0, frame = 0, other = 0 }, {}
    for spell, s in pairs(sum.spells) do
        list[#list + 1] = { spell, s.button + s.frame + s.other, s }
        if heal(spell) then for way in pairs(h) do h[way] = h[way] + s[way] end end
    end
    out[#out + 1] = string.format("  heals: %d by Flow's buttons, %d with the mouse on a unit frame, %d another way (the game's bars, a macro)", h.button, h.frame, h.other)
    table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local parts = {}
    for i = 1, math.min(#list, UC.TOP) do
        local s = list[i][3]
        parts[i] = string.format("%s %d/%d/%d", list[i][1], s.button, s.frame, s.other)
    end
    out[#out + 1] = "  most cast (buttons/frames/another way): " .. table.concat(parts, ", ")
    local p = sum.heals
    out[#out + 1] = string.format("  heals from a press with a friendly player targeted: on Alt %d on them and %d on you, on the other presses %d and %d",
        p["alt:them"] or 0, p["alt:you"] or 0, p["rest:them"] or 0, p["rest:you"] or 0)
    return out
end
function UC.Lines() return UC.LinesOf(ns.db.buttonUse.weeks, isHeal) end
