-------------------------------------------------------------------------------
-- Flow - Rotation/EmptyPress.lua
-- (26.52.25) A press with nothing on it does nothing.
--
-- "I pressed Alt + F for Mark of the Wild and it ate my fish." The game's secure button looks a press up by
-- its modifier first ("alt-type1", then "*type1", "alt-type*", "*type*") and, finding nothing, falls back to
-- the button's plain "type" and "item": the key's own. Flow cleared an empty press to nil, so Shift, Ctrl, Alt
-- or Ctrl + Shift with nothing on it cast (or ate) whatever the key had. One place says what an empty press
-- holds instead, for all four buttons:
--   type "macro" with no text, which the game runs as nothing: what Flow's right-click has held since 0.35.564
--     (a right-click on a button never casts), so it's known to stop the fallback on this client;
--   for every modifier and every mouse button, not only the presses Flow fills (EP.Rest);
--   a filled press with no unit of its own says so ("" is the game's own word for "none"), or it would take
--     the key's unit. Asked of the game first, on a button of Flow's that casts nothing (EP.Look).
-- A key that itself has a modifier (Shift + F as button 4's key) clicks its button under a name of its own
-- (EP.KEY), or it would be read as the button's Shift press: the key's step is set under both names.
--
-- (26.53.23) Every key combination has a click of its own, on all four buttons. "The Ctrl+Shift for F is showing Mark of
-- the Wild, but it's casting Thorns": F, Shift + F and the rest were all bound to one click of buttons 3 and 4 ("LeftButton"),
-- and the button asked which modifiers were held as that click ran. On 28 Dec the key went down with Ctrl and Shift held
-- and both clicks came with none: read as plain F. The game picks the binding as the key goes down, so a click with a name
-- of its own (EP.SLOT, EP.KEY) says which combination it was, however soon the keys are let go. What a combination casts is
-- written twice: under its click's name, and by the modifier held ("shift-type1") for the mouse and for your own bindings
-- and macros that click a button.
-------------------------------------------------------------------------------

local _, ns = ...
local EP = {}
ns.emptyPress = EP

EP.OFF = "macro"        -- the type of an empty press (its text is "")
EP.KEY = "flowkey"      -- the click of a button's own key (26.53.23: every key's; until then only one with a modifier in it)
-- The click of each modifier with a button's key, on buttons 2 to 4 (button 1's are Cast.lua's SLOT_BUTTON). Button 2's
-- names since 0.35.227: a macro of yours may click them, so they stay as they are.
EP.SLOT = { shift = "careshift", ctrl = "carectrl", alt = "carealt", more = "caremore" }
-- Every modifier the game can put before an attribute's name, as it spells them.
EP.PREFIXES = { "shift-", "ctrl-", "alt-", "ctrl-shift-", "alt-shift-", "alt-ctrl-", "alt-ctrl-shift-" }

-- Pure: the modifiers a key has in it, as an attribute's prefix ("CTRL-SHIFT-F" -> "ctrl-shift-"; "F" -> "").
function EP.PrefixOf(key)
    local out, rest = "", tostring(key or "")
    for _, mod in ipairs({ "ALT-", "CTRL-", "SHIFT-" }) do
        if #rest > #mod and rest:sub(1, #mod) == mod then out, rest = out .. mod:lower(), rest:sub(#mod + 1) end
    end
    return out
end
-- The click name a button's own key is bound as, whatever the key.
function EP.ClickFor() return EP.KEY end
-- Pure: the modifier a click's name stands for ("carealt" -> "alt"), or nil (the key itself, or the mouse).
function EP.SlotOf(click)
    for slot, name in pairs(EP.SLOT) do if name == click then return slot end end
    return nil
end

-- Pure: is a press's type "nothing"? (nil, "", or the empty macro: Flow puts no other macro on a button.)
function EP.Empty(kind) return kind == nil or kind == false or kind == "" or kind == EP.OFF end

-- Pure: the attributes that make every press Flow hasn't filled do nothing, whichever mouse button. skip:
-- { [prefix] = true }: left as the key's (button 1's own key has that modifier in it).
function EP.Rest(skip)
    local out = {}
    for _, p in ipairs(EP.PREFIXES) do
        local off = not (skip and skip[p])
        out[p .. "type*"] = off and EP.OFF or false
        out[p .. "macrotext*"] = off and "" or false
    end
    return out
end
-- Writes them (out of a fight only: attributes of a secure button).
function EP.Quiet(btn, skip)
    if not btn or InCombatLockdown() then return false end
    for name, v in pairs(EP.Rest(skip)) do btn:SetAttribute(name, v or nil) end
    return true
end

-------------------------------------------------------------------------------
-- (26.53.23) A combination Flow has no press for
-------------------------------------------------------------------------------
-- Ctrl + Alt + F, or Shift + Q with nothing on button 1's Shift, is bound to nothing, and the game then takes the key alone.
-- The button used to see the modifier still held and do nothing; now the key's click has a name of its own, it would cast
-- the key's spell. So each such combination clicks a button of Flow's that does nothing. Only one nobody has anything on:
-- your own bindings are never taken (yours in the game's list, or another add-on's), and a key that is a game command at the
-- moment (Interact, Start Attack, a macro) is left as it was.
EP.NOTHING = "FlowEmptyPress"
EP.COMBOS = { "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "ALT-CTRL-", "ALT-CTRL-SHIFT-" }
-- Pure: the combinations to give to nothing. keys: Flow's keys; now(k): what the game does with k, Flow's and other add-ons'
-- bindings counted; own(k): what your own bindings have on it. -> { "ALT-CTRL-F", ... }
function EP.RestKeys(keys, now, own)
    local out, mine = {}, "CLICK " .. EP.NOTHING .. ":LeftButton"
    for _, key in ipairs(keys or {}) do
        local click = EP.PrefixOf(key) == "" and now(key) or nil
        if click and click:find("^CLICK Flow%w+:" .. EP.KEY .. "$") then
            for _, mods in ipairs(EP.COMBOS) do
                local on = now(mods .. key)
                -- (The key's own answer: a client that says what the combination falls back to.)
                if on == nil or on == "" or on == click or (on == mine and (own(mods .. key) or "") == "") then out[#out + 1] = mods .. key end
            end
        end
    end
    return out
end
EP.rest = {}
local nothing, restLater   -- (nothing: the button they click)
local restKeys = ns.binds.Owner("nothing on them", { state = function() return EP.rest end, back = function(was) EP.rest = was end })
function EP.FlowKeys()
    local J, out = ns.buttons, {}
    for b = 1, J and J.Count and J.Count() or 0 do
        for n = 1, 2 do
            local k = J.KeyOf(b, n)
            if k and k ~= "" then out[#out + 1] = k end
        end
    end
    return out
end
-- Looks again and binds what changed. Called after each of Flow's own bindings, and when the game says any changed.
-- Not a priority binding: any other on the same combination wins.
function EP.BindRest()
    if not (GetBindingAction and SetOverrideBindingClick and ns.db) then return false end
    if InCombatLockdown() then restLater = true return false end
    restLater = nil
    local keys = EP.RestKeys(EP.FlowKeys(), function(k) return GetBindingAction(k, true) end, function(k) return GetBindingAction(k) end)
    if table.concat(keys, " ") == table.concat(EP.rest, " ") then return false end
    if not nothing then
        nothing = CreateFrame("Button", EP.NOTHING, UIParent)
        nothing:Hide()
    end
    EP.rest = keys   -- (before the bindings: the game may tell of each as it's made)
    ns.binds.Clear(restKeys)
    for _, k in ipairs(keys) do ns.binds.Click(restKeys, false, k, EP.NOTHING, "LeftButton") end
    return true
end
ns:On("UPDATE_BINDINGS", function() EP.BindRest() end)
ns:On("PLAYER_REGEN_ENABLED", function() if restLater then EP.BindRest() end end)

-------------------------------------------------------------------------------
-- (26.52.115) What an empty press looks like: its place stays, faint, with its name
-------------------------------------------------------------------------------
-- "The C+S button and the Ctrl+Shift for my E disappeared." A small icon with nothing on it was hidden, and its name
-- with it: the row changed at the pull (Revive can't be cast in a fight), and there was nothing to ring while the
-- modifiers were held. Now it's a faint square under the same name, on all four buttons; pressing it does nothing.
-- Pictures only: fine in a fight.
EP.PLACE_ALPHA = 0.35
-- Makes the square (once, when the icon is built).
function EP.MakePlace(frame)
    if frame.flowHole then return frame.flowHole end
    local hole = frame:CreateTexture(nil, "BACKGROUND")
    hole:SetAllPoints()
    hole:SetColorTexture(0.55, 0.55, 0.55, EP.PLACE_ALPHA)
    hole:Hide()
    frame.flowHole = hole
    return hole
end
-- (26.53.315) Two reasons for a faint one: nothing on the press (EP.Place), or its spell stands on a key now (EP.Twice,
-- ShownOnce.lua).
local function draw(frame)
    local empty = (frame.flowNone or frame.flowTwice) and true or false
    if frame.flowEmpty == empty then return end
    frame.flowEmpty = empty
    EP.MakePlace(frame):SetShown(empty)
    if frame.tex then frame.tex:SetShown(not empty) end
    if frame.back then frame.back:SetAlpha(empty and EP.PLACE_ALPHA or 1) end
    if empty then
        if frame.timer then frame.timer:SetText("") end
        if frame.cd then pcall(frame.cd.SetCooldown, frame.cd, 0, 0) end
        -- (Its bar goes; what the press stands for stays noted while it only waits behind a key.)
        local id = frame.faceId
        if ns.PaintPower then pcall(ns.PaintPower, frame, nil) end
        if not frame.flowNone then frame.faceId = id end
    end
end
-- Draws a small icon as an empty place, or as a press with something on it again.
function EP.Place(frame, empty)
    frame.flowNone = empty and true or false
    draw(frame)
end
-- on: the button whose key shows this press's spell now (nil: none does).
function EP.Twice(frame, on)
    frame.flowTwice = on or nil
    draw(frame)
end
-- Pure: an empty place's words. held: "Ctrl + Shift"; b: the button; spell: what the press is kept for (nil: nothing).
function EP.PlaceWords(held, b, spell)
    return string.format("%s + button %d's key: nothing on it now", held, b),
        spell and ("It's kept for " .. spell .. ", which you can't use at the moment. Pressing it does nothing.") or "Pressing it does nothing."
end
EP.HELD = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
function EP.PlaceTip(owner, slot, b)
    ns.Tip(owner, "ANCHOR_BOTTOM")
    local head, line = EP.PlaceWords(EP.HELD[slot] or "?", b, ns.buttonPlan and ns.buttonPlan.PlaceFor(b, slot) or nil)
    GameTooltip:AddLine(head, 1, 0.82, 0)
    GameTooltip:AddLine(line, 1, 1, 1, true)
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- What this client does (asked of the game's own reader, on a button that casts nothing)
-------------------------------------------------------------------------------
-- -> { falls = an unset press reads the key's own; off = the empty macro stops it; noUnit = "" stops it }, or
--    nil (the game's reader isn't there to ask).
function EP.Look()
    if EP.seen then return EP.seen end
    local get = SecureButton_GetModifiedAttribute
    if type(get) ~= "function" then return nil end
    local ok, seen = pcall(function()
        local f = CreateFrame("Button")
        f:Hide()
        f:SetAttribute("type", "item")
        f:SetAttribute("unit", "player")
        f:SetAttribute("shift-type1", EP.OFF)
        f:SetAttribute("shift-unit1", "")
        return { falls = get(f, "type", "LeftButton", "alt-", "1") == "item",
            off = get(f, "type", "LeftButton", "shift-", "1") == EP.OFF,
            noUnit = get(f, "unit", "LeftButton", "shift-", "1") == nil }
    end)
    if not ok then EP.failed = tostring(seen) return nil end
    EP.seen = seen
    return seen
end
-- The unit written on a filled press that has none of its own: "" where the game reads it as none, else nil (as before).
function EP.NoUnit()
    local seen = EP.Look()
    return seen and seen.noUnit and "" or nil
end
function EP.Line()
    local seen = EP.Look()
    if not seen then return "  empty presses: the game's own reader couldn't be asked" .. (EP.failed and (": " .. EP.failed) or "") end
    return string.format("  empty presses on this client: one left unset reads the key's own: %s; Flow's empty press stops that: %s; \"no unit\" stops the key's unit: %s",
        seen.falls and "yes" or "no", seen.off and "yes" or "NO", seen.noUnit and "yes" or "no")
end
