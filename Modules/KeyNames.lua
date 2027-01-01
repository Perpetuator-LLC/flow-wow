-------------------------------------------------------------------------------
-- Flow - KeyNames.lua
-- What a key is called. The one place that puts a key into words (26.53.246).
--
-- "On my Flow Look on the Flow Top Bar it just says Button 5, and I think that's mouse button 5, so it'd be nice if it just said MB5,
-- as we do elsewhere." Nine files asked the game by themselves, and two showed a key as it's saved ("BUTTON5"). Flow's own buttons have
-- numbers too, so "Button 5" says the wrong thing.
--
--   ns.keyNames.Short("SHIFT-BUTTON5")   "S-MB5"                          on a button, a bar, in a line of text
--   ns.keyNames.Words("SHIFT-BUTTON5")   "Shift + mouse button 5"         within a sentence
--   ns.keyNames.Line("CTRL-BUTTON5")     "Ctrl + MB5"                     in a line of text, where what's held is the point (26.53.278)
--   ns.keyNames.Full("BUTTON5")          "Mouse button 5 (MB5)"           in a tooltip, once: the mouse's with its short name, a key's without
--   ns.keyNames.FullOf({ "Q", "F" }), ShortOf(keys)                       several: "Q / F"
-- No key: "". tools\lint.ps1 refuses the game's GetBindingText anywhere else.
-------------------------------------------------------------------------------

local _, ns = ...
local K = {}
ns.keyNames = K

local SHORT = {
    SPACE = "Spc", ESCAPE = "Esc", BACKSPACE = "Bksp", CAPSLOCK = "Caps", ENTER = "Ent", TAB = "Tab",
    PAGEUP = "PgUp", PAGEDOWN = "PgDn", INSERT = "Ins", DELETE = "Del", HOME = "Home", END = "End",
    UP = "Up", DOWN = "Dn", LEFT = "Lt", RIGHT = "Rt",
    MOUSEWHEELUP = "WhUp", MOUSEWHEELDOWN = "WhDn",
    NUMPADPLUS = "N+", NUMPADMINUS = "N-", NUMPADMULTIPLY = "N*", NUMPADDIVIDE = "N/", NUMPADDECIMAL = "N.",
}
local WHEEL = { MOUSEWHEELUP = "mouse wheel up", MOUSEWHEELDOWN = "mouse wheel down" }
local HELD = { ALT = { "A-", "Alt + " }, CTRL = { "C-", "Ctrl + " }, SHIFT = { "S-", "Shift + " }, META = { "M-", "Cmd + " } }

-- The game's own name of a key without Shift and the like, or nil.
local function gameName(base)
    if not GetBindingText then return nil end
    local ok, text = pcall(GetBindingText, base, "KEY_", true)
    return ok and type(text) == "string" and text ~= "" and text or nil
end
-- Pure: a binding taken apart. how: 1 short, 2 in words. -> what's held, as text; the key itself ("CTRL--" is Ctrl and the minus)
local function apart(key, how)
    local held, base = "", key
    while true do
        local m, rest = base:match("^(%u+)%-(.+)$")
        if not (m and HELD[m]) then return held, base end
        held, base = held .. HELD[m][how], rest
    end
end

-- say: what names a key (tests); else the game.
function K.Short(key, say)
    if type(key) ~= "string" or key == "" then return "" end
    local held, base = apart(key, 1)
    local mouse, pad = base:match("^BUTTON(%d+)$"), base:match("^NUMPAD(%d)$")
    local short = SHORT[base] or (mouse and "MB" .. mouse) or (pad and "N" .. pad)
    if not short then
        local text = (say or gameName)(base)
        short = (text and #text <= 3) and text or base
    end
    return held .. short
end
-- -> the words, and whether it's the mouse's
function K.Words(key)
    if type(key) ~= "string" or key == "" then return "", false end
    local held, base = apart(key, 2)
    local mouse = base:match("^BUTTON(%d+)$")
    if mouse then return held .. "mouse button " .. mouse, true end
    if WHEEL[base] then return held .. WHEEL[base], true end
    local name = #base > 1 and _G["KEY_" .. base] or nil          -- (the game's words: KEY_SPACE is "Spacebar", in your language)
    return held .. (type(name) == "string" and name ~= "" and name or base), false
end
function K.Line(key)
    if type(key) ~= "string" or key == "" then return "" end
    local held, base = apart(key, 2)
    return held .. K.Short(base)
end
function K.Full(key)
    local words, mouse = K.Words(key)
    if not mouse then return words end
    return words:sub(1, 1):upper() .. words:sub(2) .. " (" .. K.Short(key) .. ")"
end

local function each(keys, fn)
    local out = {}
    for _, key in ipairs(keys or {}) do out[#out + 1] = fn(key) end
    return table.concat(out, " / ")
end
function K.ShortOf(keys) return each(keys, function(key) return K.Short(key) end) end
function K.FullOf(keys) return each(keys, K.Full) end
