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
-------------------------------------------------------------------------------

local _, ns = ...
local EP = {}
ns.emptyPress = EP

EP.OFF = "macro"        -- the type of an empty press (its text is "")
EP.KEY = "flowkey"      -- the click of a key that has a modifier in it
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
-- Pure: the click name a button's own key is bound as.
function EP.ClickFor(key) return EP.PrefixOf(key) ~= "" and EP.KEY or "LeftButton" end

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
