-------------------------------------------------------------------------------
-- Flow - UI/Style.lua
-- (Flow Unit Frames, stage a) What all of Flow's bars have in common, chosen once: "we're using the same kind of code and the
-- same kind of bars, and everything can be styled together in one setting across all of these". Nameplates, unit frames and, where
-- it fits, the rest ask here; what only one of them has (its size, its picture) stays with it.
--
--   the bars' picture   UI/Bar.lua (ns.bars), as before
--   the gap             PlateSlim.lua (S.Gap): chosen for nameplates first, the unit frames share it
--   the line round them ns.style.Line(): BP.LINES; the unit frames' (26.53.237). Nameplates have their own (S.Line)
--   the font            ns.style.Font() -> a file for SetFont
--   health's colour     ns.style.Colour(): "class" (players by class, creatures by how they feel about you) or "green"
--   (an amount: each page's "Health as", BP.MIXES in UI/BarParts.lua)
--
-- ns.style.CHOICES is the list a window draws: { key, label, options() = { { key, words, tip }, ... }, get(), set(key) }.
-- Another font is one more registration: ns:Register("barFont", "key", { label, file = fn() -> path, tip }).
-- ns.style.OnChange(fn): called after any of them changed.
-------------------------------------------------------------------------------

local _, ns = ...
local ST = {}
ns.style = ST

-- (The game's own files only: each is on every client, and one a client hasn't got falls back to the first.)
ns:Register("barFont", "game", { order = 1, label = "The game's", file = function() return STANDARD_TEXT_FONT end, tip = "The letters the game itself writes names in." })
ns:Register("barFont", "narrow", { order = 2, label = "Narrow", file = function() return "Fonts\\ARIALN.TTF" end, tip = "Narrower letters: more of a long name fits." })
ns:Register("barFont", "round", { order = 3, label = "Hand-drawn", file = function() return "Fonts\\SKURRI.TTF" end, tip = "The letters of the game's damage numbers of old." })

ST.COLOURS = {
    { key = "class", label = "By class", tip = "Players in their class's colour. Creatures by how they feel about you: red, yellow or green." },
    { key = "green", label = "Green", tip = "Players too: your side green, enemies red, and yellow for what leaves you alone." },
}


local function cfg() return ns.db and ns.db.bars or nil end
-- Pure: one of a list by its key, else the first.
function ST.Of(list, key)
    for _, d in ipairs(list) do if d.key == key then return d end end
    return list[1]
end
function ST.FontKey()
    local key = cfg() and cfg().font
    return key and ns:Get("barFont", key) and key or "game"
end
function ST.Font() return ns:Get("barFont", ST.FontKey()).file() end
function ST.Line() local own = cfg() and cfg().line return own and ST.Of(ns.barParts.LINES, own).key or "1" end
function ST.Colour() return ST.Of(ST.COLOURS, cfg() and cfg().colour).key end
-- (Until 26.53.223 "Amounts" was a choice here; "Health as" is now, on the nameplates' and the frames' pages. Whoever chose only what's left
-- keeps that, until they choose there.)
function ST.LeftOnly() return (cfg() and cfg().amount) == "left" end

-- A font on a text, never none: one the client can't read leaves the text without letters, so then it's the game's.
function ST.Letters(text, size, flags)
    local ok = text:SetFont(ST.Font(), size, flags or "OUTLINE")
    if ok == false then text:SetFont(STANDARD_TEXT_FONT, size, flags or "OUTLINE") end
end

ST.heard = {}
function ST.OnChange(fn) ST.heard[#ST.heard + 1] = fn end
function ST.Changed()
    for _, fn in ipairs(ST.heard) do
        local ok, err = pcall(fn)
        if not ok then ns:Log("bars", "after a change of style: " .. tostring(err)) end
    end
end
-- what: "font", "colour", "line" or "times" (on icons: Frames/IconTime.lua). Flow's own first choice is saved as none.
local FIRST = { font = "game", colour = "class", line = "1", times = "short" }
function ST.Set(what, key)
    local s = cfg()
    if not (s and FIRST[what]) then return false end
    s[what] = key ~= FIRST[what] and key or nil
    ST.Changed()
    return true
end

local function listed(list)
    return function()
        local out = {}
        for i, d in ipairs(list) do out[i] = { d.key, d.label, d.tip } end
        return out
    end
end
local function fonts()
    local defs, out = {}, {}
    for key, def in ns:Each("barFont") do defs[#defs + 1] = { key, def.label, def.tip, def.order or 50 } end
    table.sort(defs, function(a, b) return a[4] < b[4] end)
    for i, d in ipairs(defs) do out[i] = { d[1], d[2], d[3] } end
    return out
end
ST.CHOICES = {
    { key = "style", label = "Bars", get = function() return ns.bars.Style() end, set = function(k) ns.bars.Set(k) end,
      options = function()
          local out = {}
          for k, def in ns:Each("barStyle") do out[#out + 1] = { k, def.label, def.tip .. " " .. ns.bars.TIP } end
          return out
      end },
    { key = "gap", label = "Gap", get = function() return ns.plateSlim.Gap() end, set = function(k) ns.plateSlim.Choose("gap", k) end,
      options = function() return listed(ns.plateSlim.GAPS)() end },
    { key = "line", label = "Line round bars", get = ST.Line, set = function(k) ST.Set("line", k) end, options = function() return listed(ns.barParts.LINES)() end },
    { key = "font", label = "Letters", get = ST.FontKey, set = function(k) ST.Set("font", k) end, options = fonts },
    { key = "colour", label = "Health", get = ST.Colour, set = function(k) ST.Set("colour", k) end, options = listed(ST.COLOURS) },
    { key = "times", label = "Times on icons", get = function() return ns.iconTime.Choice() end, set = function(k) ST.Set("times", k) end, options = function() return listed(ns.iconTime.CHOICES)() end },
}
ns:Register("testAside", "bar style", { of = function() return ns.db.bars end, none = { "font", "colour", "amount", "line", "times" } })
