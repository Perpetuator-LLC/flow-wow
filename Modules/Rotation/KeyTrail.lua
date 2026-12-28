-------------------------------------------------------------------------------
-- Flow - KeyTrail.lua
-- (26.52.116) A key of buttons 2 to 4, from the keyboard to the cast, for the diagnostics.
--   "The Ctrl+Shift for F is showing Mark of the Wild, but it's casting Thorns" (27 Dec 2026). The kept presses said
-- "key" and "Alt", and Mark of the Wild went on with no press kept at all. A press of buttons 3 and 4 is always the
-- click "LeftButton", named by what was held as the click ended, so three things looked the same: Ctrl + Shift let go
-- before F (the click of the key coming up), keys Flow has no press for (Ctrl + Alt, all three), and plain F. And a
-- press that never reached Flow's button left nothing. Now each of these is a line of its own, in the order it came:
--   the key going down, what was held, and what the game has that combination bound to;
--   the click that reached a button: its name, the key going down or coming up, what was held;
--   a cast of yours that came by none of Flow's four buttons.
-- One without the next says where it stopped. Kept for the session only; nothing here changes what a key does.
-- (26.53.23) That is what it showed on 28 Dec: CTRL-SHIFT-F down with both held, and the click with none. Each combination
-- clicks under a name of its own now (EmptyPress.lua), so the click's line says which it was, whatever is held by then.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api

local KT = {}
ns.keyTrail = KT

KT.KEEP = 80
KT.WINDOW = 0.5      -- a cast this soon after a press of one of Flow's buttons is that press's
KT.list = {}

function KT.Add(line, list)
    list = list or KT.list
    list[#list + 1] = line
    while #list > KT.KEEP do table.remove(list, 1) end
end
-- Pure: a key's binding name with what's held ("CTRL-SHIFT-F"), in the game's own order.
function KT.Combo(key, ctrl, shift, alt)
    return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") .. (shift and "SHIFT-" or "") .. tostring(key)
end
-- Pure: which button a key belongs to, whatever modifiers are in either. keys: { { b, "F" }, ... }
function KT.ButtonOf(key, keys)
    for _, e in ipairs(keys) do
        if e[2] and e[2] ~= "" and e[2]:match("[^-]+$") == key then return e[1] end
    end
    return nil
end
function KT.KeyLine(at, key, b, held, combo, bound)
    return string.format("%s %s went down (button %d's key); keys held: %s; the game has %s bound to %s", at, key, b, held, combo,
        (bound == nil or bound == "") and "nothing" or tostring(bound))
end
function KT.ClickLine(at, b, click, down, held)
    return string.format("%s   button %s clicked as %s, %s; keys held: %s", at, tostring(b), tostring(click),
        down == nil and "down or up not said" or (down and "going down" or "coming up"), held)
end
function KT.CastLine(at, spell, held)
    return string.format("%s   cast %s, by none of Flow's four buttons; keys held: %s", at, tostring(spell or "a spell the game doesn't name"), held)
end
-- Pure: did a cast come by one of Flow's buttons? pressed: when one was last clicked (nil: never).
function KT.ByFlow(pressed, now) return pressed ~= nil and now - pressed <= KT.WINDOW end

local function keys()
    local J, out = ns.buttons, {}
    for b = 2, J and J.Count and J.Count() or 0 do
        for n = 1, 2 do
            local k = J.KeyOf(b, n)
            if k and k ~= "" then out[#out + 1] = { b, k } end
        end
    end
    return out
end
local function at() return date("%H:%M:%S") end
-- A key went down (Cast.lua's listener, which passes every key on).
function KT.Key(key)
    local b = KT.ButtonOf(key, keys())
    if not b then return end
    local combo = KT.Combo(key, IsControlKeyDown(), IsShiftKeyDown(), IsAltKeyDown())
    KT.Add(KT.KeyLine(at(), key, b, ns.audit.HeldNow(), combo, GetBindingAction and GetBindingAction(combo, true)))
end
-- One of Flow's four buttons is being clicked (Audit.lua, before the cast) and was (after it).
function KT.Pressed() KT.pressed = GetTime() end
-- Pure: a click's name in words, with the name itself ("Ctrl + Shift (caremore)").
function KT.ClickWords(click)
    local EP = ns.emptyPress
    if click == EP.KEY or EP.SlotOf(click) then return ns.audit.PressName(click) .. " (" .. click .. ")" end
    return tostring(click)
end
function KT.Click(b, click, down) KT.Add(KT.ClickLine(at(), b, KT.ClickWords(click), down, ns.audit.HeldNow())) end
ns:Register("testAside", "key trail", { of = function() return KT end, empty = { "list" }, none = { "pressed" } })
ns:On("UNIT_SPELLCAST_SENT", function(unit, _, _, spellID)
    if unit ~= "player" or KT.ByFlow(KT.pressed, GetTime()) then return end
    KT.Add(KT.CastLine(at(), (A.SpellInfo(A.Safe(spellID) or 0)), ns.audit.HeldNow()))
end)

-- What the game has each press of buttons 2 to 4 bound to.
function KT.Bound()
    local out = {}
    if not (GetBindingAction and ns.extraButtons) then return out end
    for _, e in ipairs(keys()) do
        local parts = {}
        for _, k in ipairs(ns.extraButtons.KeysFor(e[2])) do
            local v = GetBindingAction(k, true)
            parts[#parts + 1] = k .. " " .. ((v == nil or v == "") and "nothing" or v)
        end
        out[#out + 1] = string.format("  button %d, bound: %s", e[1], table.concat(parts, ", "))
    end
    local rest = ns.emptyPress.rest
    out[#out + 1] = "  combinations with nothing on them, bound to nothing: " .. (#rest > 0 and table.concat(rest, ", ") or "none")
    return out
end
function KT.Lines()
    local out = KT.Bound()
    out[#out + 1] = string.format("  their keys from the keyboard to the cast, newest last (%d kept):", #KT.list)
    for _, l in ipairs(KT.list) do out[#out + 1] = "    " .. l end
    return out
end
