-------------------------------------------------------------------------------
-- Flow - Frames/IconTime.lua
-- (26.53.241) The time on a buff's or debuff's icon. "The buff times are overlapping on unit frames": the game's own numbers are as large on a
-- small icon as on a big one, so beside each other they read "3m39m3m".
--
-- Flow can't write these times: in a fight the game fills the icon and never says with what. But its cooldown takes a font by name, so the
-- letters are a part of the icon, AR.BASE high like all of it, and grow and shrink with it: what fits once fits at every size. They stand at
-- the lower edge, the count at the upper right. Nobody's time is ever measured.
--
-- What's written is the client's work too: a rule for numbers ("46", "3m", nothing from ten minutes on). It's tried on plain numbers first;
-- where it says anything else than Flow means, the game writes its own short words, in these letters.
--
--   ns.iconTime.Put(cd)                  once, as the icon is made
--   ns.iconTime.Show(cd, size, pixels)   as chosen; size: the icon's, pixels: how many of the screen's one unit is there
--   ns.iconTime.Choice(), .Set(key)      "short", "all" or "none"
-------------------------------------------------------------------------------

local _, ns = ...
local IT = {}
ns.iconTime = IT

IT.CHOICES = {
    { key = "short", label = "Under 10 min", tip = "The time left, once it's less than ten minutes. None on icons too small to read it on." },
    { key = "all", label = "All", tip = "The time left, however long. None on icons too small to read it on." },
    { key = "none", label = "None", tip = "Only the shade that turns round the icon." },
}
IT.LONG = 600            -- seconds: from here on it's no short one
IT.FONT = "FlowIconTimeFont"
IT.LETTERS, IT.LEAST = 11, 6     -- how high, on an icon 24 high; not less, however wide a client's letters are
IT.ROOM = 20             -- what there is for them across it
IT.WIDEST = "59m"
IT.READ = 8              -- of the screen's own pixels: lower letters can't be read, so there are none

function IT.Choice() return ns.style.Of(IT.CHOICES, ns.db and ns.db.bars and ns.db.bars.times).key end
function IT.Set(key) return ns.style.Set("times", key) end

-------------------------------------------------------------------------------
-- The rules (pure)
-------------------------------------------------------------------------------
-- The largest letters that fit. wide(size) -> how wide the widest time is in them (0 or nil: not known yet).
function IT.Size(wide)
    for size = IT.LETTERS, IT.LEAST + 1, -1 do
        if (wide(size) or 0) <= IT.ROOM then return size end
    end
    return IT.LEAST
end
-- Is there a number on an icon of this size? letters: how high on one 24 high.
function IT.Shows(choice, size, pixels, letters)
    return choice ~= "none" and letters * size / ns.auraArea.BASE * pixels >= IT.READ
end
-- What the client is told to write, as Flow Buffs writes it under an icon (B.Short). long: leave those out.
function IT.Rules(short)
    local out = {
        { threshold = 0, format = "%d", step = 1 },
        { threshold = 90, format = "%dm", components = { { div = 60, step = 1 } } },
    }
    if short then out[3] = { threshold = IT.LONG, format = "" }
    else out[3] = { threshold = 3600, format = "%dh", components = { { div = 3600, step = 1 } } } end
    return out
end
-- Does it write what Flow means? say(seconds) -> the words
function IT.Right(say, short)
    for _, s in ipairs({ 1, 46, 89, 180, 540, 2340, 7200 }) do
        local want = short and s >= IT.LONG and "" or ns.buffStrip.Short(s)
        if say(s) ~= want then return false, string.format("%d s: %s", s, tostring(say(s))) end
    end
    return true
end

-------------------------------------------------------------------------------
-- The client's
-------------------------------------------------------------------------------
local font, letters
local function ready()
    if letters then return letters end
    font = font or CreateFont(IT.FONT)
    local file = NumberFontNormalSmall and NumberFontNormalSmall:GetFont() or STANDARD_TEXT_FONT
    local host = CreateFrame("Frame", nil, UIParent)
    host:Hide()
    local ruler = host:CreateFontString(nil, "OVERLAY")
    letters = IT.Size(function(size)
        ruler:SetFont(file, size, "OUTLINE")
        ruler:SetText(IT.WIDEST)
        return tonumber(ns.api.Safe(ruler:GetStringWidth()))
    end)
    font:SetFont(file, letters, "OUTLINE")
    font:SetTextColor(1, 1, 1)
    return letters
end

IT.made, IT.why = {}, {}         -- "short", "all": the client's rule, or false; why not
function IT.Maker() return C_StringUtil and C_StringUtil.CreateNumericRuleFormatter end
function IT.Writer(choice)
    if choice == "none" then return nil end
    if IT.made[choice] == nil then
        local make = IT.Maker()
        local ok, rule = pcall(function()
            local r = make()
            r:SetBreakpoints(IT.Rules(choice == "short"))
            local right, said = IT.Right(function(s) return r:FormatNumber(s) end, choice == "short")
            if not right then error("it writes " .. said, 0) end
            return r
        end)
        IT.made[choice] = ok and rule or false
        if not ok then IT.why[choice] = make and tostring(rule) or "the client hasn't got one" end
    end
    return IT.made[choice] or nil
end
ns:Register("testAside", "times on icons", { of = function() return IT end, empty = { "made", "why" } })

IT.refused = 0
local function try(cd, method, ...)
    local fn = cd[method]
    local ok, err = false, "the client hasn't got " .. method
    if fn then ok, err = pcall(fn, cd, ...) end
    if ok then return err end
    IT.refused = IT.refused + 1
    IT.last = method .. ": " .. tostring(err)
end
function IT.Put(cd)
    ready()
    cd.noCooldownCount = true            -- (an add-on that writes times on every cooldown leaves this one alone)
    try(cd, "SetCountdownFont", IT.FONT)
    local text = try(cd, "GetCountdownFontString")
    if text then
        try(text, "ClearAllPoints")
        try(text, "SetPoint", "BOTTOM", cd, "BOTTOM", 0, 0)
    end
end
function IT.Show(cd, size, pixels)
    local choice = IT.Choice()
    local on = IT.Shows(choice, size, pixels, ready())
    try(cd, "SetHideCountdownNumbers", not on)
    if on and cd.SetCountdownFormatter then try(cd, "SetCountdownFormatter", IT.Writer(choice)) end
end

function IT.Line()
    local out = {}
    for _, d in ipairs(IT.CHOICES) do
        if IT.made[d.key] ~= nil then out[#out + 1] = d.key .. " " .. (IT.made[d.key] and "by Flow's rule" or "by the game's own words (" .. tostring(IT.why[d.key]) .. ")") end
    end
    return string.format("times on icons: %s; letters %s of %d; %s; calls refused %d%s", IT.Choice(), tostring(letters or "not made yet"), IT.LETTERS,
        #out > 0 and table.concat(out, ", ") or "none written yet", IT.refused, IT.last and " (the last: " .. IT.last .. ")" or "")
end
