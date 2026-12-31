-------------------------------------------------------------------------------
-- Flow - UI/Bar.lua
-- (26.53.93) One style for every bar of Flow's: "it would be really nice if the user could ... pick the style that they
-- like. And then it shows up everywhere ... the health bar, the threat bar, on the unit frames, all those bars, casting
-- bars, everything should be the same style."
--
--   local b = ns.ui.Bar(parent, { name = "FlowThing", area = "threat" })   a status bar in the style you picked
--   ns.bars.Follow(bar, area)       a status bar made elsewhere follows it too
--   ns.bars.Fill(texture, r, g, b, a, area)   a plain texture used as a bar (one whose length Flow sets), in that colour
--   ns.bars.Set("shaded")           every one of them changes at once
--
-- A style is a registration: ns:Register("barStyle", "flat", { label, texture, tip }). Another is one more.
-- `area` says which part of Flow a bar belongs to. Nothing on screen asks for a style by area ("just start with it real
-- simple"): the code reads ns.db.bars.areas[area] first, so a choice for one part would be one more row in a menu.
-- The game's own frames are never restyled (taint).
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui
local BS = {}
ns.bars = BS

BS.CHOICE = "Bar style"
BS.TIP = "How every bar of Flow's looks: health, power, casts, threat, meters and the rest. It changes at once, everywhere. The game's own bars stay as they are."
BS.DEFAULT = "flat"     -- (most of Flow's bars were flat already)

ns:Register("barStyle", "flat", { label = "Flat", texture = "Interface\\Buttons\\WHITE8X8", tip = "One plain colour." })
ns:Register("barStyle", "shaded", { label = "Shaded", texture = "Interface\\TargetingFrame\\UI-StatusBar", tip = "Lighter in the middle, darker at the edges, like the game's own bars." })

ns:OnLoad(function(saved)
    saved.bars = saved.bars or {}
    if saved.bars.style or saved.bars.areas then BS.Repaint() end   -- (the bars made before your choice was read)
end)
local function saved() return ns.db and ns.db.bars or nil end

-- Pure: the style kept in `s` for an area: the area's own, else the one for all, else Flow's; one that's gone is as none.
function BS.Pick(s, area)
    local own = s and s.areas and area and s.areas[area]
    if own and ns:Get("barStyle", own) then return own end
    if s and s.style and ns:Get("barStyle", s.style) then return s.style end
    return BS.DEFAULT
end
function BS.Style(area) return BS.Pick(saved(), area) end
function BS.Texture(area) return ns:Get("barStyle", BS.Style(area)).texture end

-- Every bar that follows it -> its area, or true. (Weak: a bar nobody has any more isn't kept for this.)
local bars = setmetatable({}, { __mode = "k" })
local fills = setmetatable({}, { __mode = "k" })
BS._bars, BS._fills = bars, fills   -- (tests)

-- (The game keeps a bar's own texture region and its colour when it's given another picture: what's laid over the fill
-- stays on it, and a hidden colour needn't be read back.)
local function dress(bar, area) bar:SetStatusBarTexture(BS.Texture(area ~= true and area or nil)) end
function BS.Follow(bar, area)
    bars[bar] = area or true
    dress(bar, area)
    return bar
end
function U.Bar(parent, opts)
    return BS.Follow(CreateFrame("StatusBar", opts and opts.name or nil, parent), opts and opts.area)
end

function BS.Fill(tex, r, g, b, a, area)
    if not fills[tex] then
        fills[tex] = area or true
        tex:SetTexture(BS.Texture(area))
    end
    tex:SetVertexColor(r, g, b, a or 1)
end

BS.heard = {}
-- fn(): called after a change (a window whose own buttons say which one it is).
function BS.OnChange(fn) BS.heard[#BS.heard + 1] = fn end

function BS.Repaint()
    for bar, area in pairs(bars) do dress(bar, area) end
    for tex, area in pairs(fills) do tex:SetTexture(BS.Texture(area ~= true and area or nil)) end
    for _, fn in ipairs(BS.heard) do
        local ok, err = pcall(fn)
        if not ok then ns:Log("bars", "after a change of style: " .. tostring(err)) end
    end
end
-- -> true when it's a style there is.
function BS.Set(style)
    local s = saved()
    if not (s and ns:Get("barStyle", style)) then return false end
    s.style = style ~= BS.DEFAULT and style or nil
    BS.Repaint()
    return true
end

-- The choice as menu rows: Flow Settings, the unit frames' menu and Flow Edit Mode's options draw these.
function BS.Rows()
    local rows = {}
    for key, def in ns:Each("barStyle") do
        rows[#rows + 1] = ns.menu.Radio("barstyle", BS.CHOICE, def.label, function() return BS.Style() == key end,
            function() BS.Set(key) end, def.tip .. " " .. BS.TIP)
    end
    return rows
end
ns:Register("settingsSection", "bars", { group = "screen", topic = "general.windows", title = "Bars", build = BS.Rows })

function BS.Lines()
    local n, m = 0, 0
    for _ in pairs(bars) do n = n + 1 end
    for _ in pairs(fills) do m = m + 1 end
    return { string.format("bar style: %s; %d bars and %d plain ones follow it", BS.Style(), n, m) }
end
