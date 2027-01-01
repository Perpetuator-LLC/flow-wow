-------------------------------------------------------------------------------
-- Flow - UI/Bar.lua
-- (26.53.93) One style for every bar of Flow's: "it would be really nice if the user could ... pick the style that they
-- like. And then it shows up everywhere ... the health bar, the threat bar, on the unit frames, all those bars, casting
-- bars, everything should be the same style."
--
--   local b = ns.ui.Bar(parent, { name = "FlowThing", area = "threat" })   a status bar in the style you picked
--   ns.bars.Follow(bar, area)       a status bar made elsewhere follows it too
--   ns.bars.Fill(texture, r, g, b, a, area, like)   a plain texture used as a bar (one whose length Flow sets), in that colour
--   ns.bars.Set("shaded")           every one of them changes at once; ns.bars.SetArea("frames", "soft"): that part's own (nil: as the rest)
--   ns.bars.Try("soft", area, root) shows it on the bars inside of `root` and saves nothing; ns.bars.Try(nil) puts them back
--
-- A style is a registration: ns:Register("barStyle", "flat", { order, label, texture, thin, tip }). Flow's own are in BarFills.lua, which says
-- how to add one. What you pick them with is BS.Choices() (the pages' rows) on ns.ui.Drop.
--
-- THIN BARS (26.53.252). Shadows along the edges leave no colour on a bar of three pixels, so one of up to BS.THIN pixels gets the style's `thin`
-- picture. A bar knows its height by itself. A plain texture, or a bar that lies on another region, is as high as `like`. Where the game won't
-- say a height (nameplates), BP.Line (BarParts.lua), which sets it, tells us: BS.High.
--
-- `area` says which part of Flow a bar belongs to: "plates" (Flow's nameplates) and "frames" (Flow Unit Frames) can have a style of their own.
-- The code reads ns.db.bars.areas[area] first for any other too. The game's own frames are never restyled (taint).
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui
local BS = {}
ns.bars = BS

BS.CHOICE = "Bar style"
BS.TIP = "How every bar of Flow's is filled: health, power, casts, threat, meters and the rest. It changes at once, everywhere. The game's own bars stay as they are."
BS.THIN_TIP = "Very thin bars get a version made for them, so their colour stays clear."
BS.DEFAULT = "flat"     -- (most of Flow's bars were flat already)
BS.THIN = 6             -- pixels of the screen: a bar as high as this or less is a thin one
local PARENT = { threat = "plates" }     -- (the threat line is part of a nameplate)

ns:Register("barStyle", "flat", { order = 1, label = "Flat", texture = "Interface\\Buttons\\WHITE8X8", tip = "One plain colour." })
ns:Register("barStyle", "shaded", { order = 9, label = "Shaded", texture = "Interface\\TargetingFrame\\UI-StatusBar", tip = "Lighter in the middle, darker at the edges, like the game's own bars." })

ns:OnLoad(function(saved)
    saved.bars = saved.bars or {}
    if saved.bars.style or saved.bars.areas then BS.Repaint() end   -- (the bars made before your choice was read)
end)
local function saved() return ns.db and ns.db.bars or nil end

-- The styles in their order: { { key, def }, ... }.
function BS.List()
    local out = {}
    for key, def in ns:Each("barStyle") do out[#out + 1] = { key = key, def = def } end
    table.sort(out, function(a, b)
        local x, y = a.def.order or 50, b.def.order or 50
        if x ~= y then return x < y end
        return a.key < b.key
    end)
    return out
end

-- Pure: the style kept in `s` for an area: the area's own, else the one for all, else Flow's; one that's gone is as none.
function BS.Own(s, area)
    local key = s and s.areas and area and s.areas[area]
    return key and ns:Get("barStyle", key) and key or nil
end
function BS.Pick(s, area)
    local own = BS.Own(s, area) or BS.Own(s, PARENT[area])
    if own then return own end
    if s and s.style and ns:Get("barStyle", s.style) then return s.style end
    return BS.DEFAULT
end
function BS.Style(area) return BS.Pick(saved(), area) end

-------------------------------------------------------------------------------
-- A style's picture
-------------------------------------------------------------------------------
-- Can the game load this file? One it can't would be a green or an empty bar. Asked once a file, of a texture nobody sees. The game's answers
-- are believed only when it says yes to a file that's surely there: one of Flow's own that has been in use all along.
BS.SURE = "Interface\\AddOns\\Flow\\Modules\\UI\\Art\\Disc64"
local probe
local function answers(file)
    probe = probe or CreateFrame("Frame", nil, UIParent):CreateTexture()
    local said = probe:SetTexture(file)
    return said ~= false and probe:GetTexture() ~= nil, said, probe:GetTexture()
end
BS.Asks = answers       -- (tests stand in for it)
local loads = {}
BS._loads = loads       -- (tests)
function BS.Loads(file)
    if loads[file] == nil then
        local ok, yes = pcall(BS.Asks, file)
        if ok and not yes then
            local okS, sure = pcall(BS.Asks, BS.SURE)
            if not (okS and sure) then yes = true end
        end
        loads[file] = not ok or yes
    end
    return loads[file]
end
-- The picture of a style, for a thin bar or any other; the flat one where its own can't be loaded, and that's said once.
function BS.File(key, thin)
    local flat, def = ns:Get("barStyle", BS.DEFAULT).texture, ns:Get("barStyle", key)
    if not def then return flat end
    local file = thin and def.thin or def.texture
    if file == flat or thin and def.thin == "flat" then return flat end
    local first = loads[file] == nil
    if BS.Loads(file) then return file end
    if first then ns.problems.Note("bar style", file:match("[^\\]+$") or key, "the game can't load this picture: the bars are flat instead") end
    return flat
end
function BS.Texture(area, thin) return BS.File(BS.Style(area), thin) end

-------------------------------------------------------------------------------
-- The bars that follow it
-------------------------------------------------------------------------------
-- Every one of them -> its area, or true. (Weak: a bar nobody has any more isn't kept for this.)
local weak = { __mode = "k" }
local bars, fills = setmetatable({}, weak), setmetatable({}, weak)
BS._bars, BS._fills = bars, fills   -- (tests)
-- A region's height as it was last told; whether that's thin; the region another one is as high as.
local high, slim, like = setmetatable({}, weak), setmetatable({}, weak), setmetatable({}, weak)
function BS.IsThin(region) return slim[like[region] or region] == true end

local trying      -- { s = what's saved as it would be, on = { [region] = true } }: BS.Try
-- (The game keeps a bar's own texture region and its colour when it's given another picture: what's laid over the fill
-- stays on it, and a hidden colour needn't be read back.)
local function dress(region)
    local area = bars[region] or fills[region]
    if not area then return end
    if area == true then area = nil end
    local key = trying and trying.on[region] and BS.Pick(trying.s, area) or BS.Style(area)
    local file = BS.File(key, BS.IsThin(region))
    if bars[region] then region:SetStatusBarTexture(file) else region:SetTexture(file) end
end

local function told(region, units)
    units = ns.api.Safe(units)
    if type(units) ~= "number" or units <= 0 then return end
    high[region] = units
    local ok, k = pcall(ns.barParts.PixelsOf, region)
    local thin = units * (ok and k or 1) < BS.THIN + 0.5 or nil
    if thin == slim[region] then return end
    slim[region] = thin
    if not like[region] then dress(region) end
    for other, as in pairs(like) do if as == region then dress(other) end end
end
BS._told = told         -- (tests break it)
-- region is `units` high now. Cheap when that changes nothing, so whoever sets a height may always say so. An error in it is noted, and from then
-- on no bar is a thin one: a nameplate or a frame that's being laid out goes on as if nothing were.
function BS.High(region, units)
    if BS.noThin then return end
    local ok, err = pcall(BS._told, region, units)
    if ok then return end
    BS.noThin = true
    ns.problems.Note("bar style", "thin bars", "off until the next reload: " .. tostring(err))
end
-- The same heights are another number of pixels now.
local function again() for region, units in pairs(high) do BS.High(region, units) end end
ns:On("UI_SCALE_CHANGED", again)
ns:On("DISPLAY_SIZE_CHANGED", again)
local function sized(self, _, h)
    if not bars[self] then return end
    h = ns.api.Safe(h)
    if h ~= high[self] then BS.High(self, h) end
end
-- as: the region it's as high as, when it's not for the bar itself to say.
function BS.Follow(bar, area, as)
    bars[bar], like[bar] = area or true, as
    if not as then bar:HookScript("OnSizeChanged", function(self, w, h) pcall(sized, self, w, h) end) end
    dress(bar)
    return bar
end
-- opts: name, area; like: see BS.Follow; given = true: it's the game's from here on, so Flow does nothing with it after this.
function U.Bar(parent, opts)
    local b = CreateFrame("StatusBar", opts and opts.name or nil, parent)
    if opts and opts.given then b:SetStatusBarTexture(BS.Texture(opts.area)) return b end
    return BS.Follow(b, opts and opts.area, opts and opts.like)
end

function BS.Fill(tex, r, g, b, a, area, as)
    if not fills[tex] then
        fills[tex], like[tex] = area or true, as
        dress(tex)
    end
    tex:SetVertexColor(r, g, b, a or 1)
end

BS.heard = {}
-- fn(): called after a change (a window whose own buttons say which one it is).
function BS.OnChange(fn) BS.heard[#BS.heard + 1] = fn end

function BS.Repaint()
    trying = nil
    for bar in pairs(bars) do dress(bar) end
    for tex in pairs(fills) do dress(tex) end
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
-- One part's own; nil: as the rest.
function BS.SetArea(area, style)
    local s = saved()
    if not s or style ~= nil and not ns:Get("barStyle", style) then return false end
    local areas = {}
    for k, v in pairs(s.areas or {}) do areas[k] = v end
    areas[area] = style
    s.areas = next(areas) and areas or nil
    BS.Repaint()
    return true
end

-- Pure: what's saved, as it would be with this pick. style nil with an area: as the rest.
function BS.With(s, style, area)
    local out = { style = s and s.style, areas = {} }
    for k, v in pairs(s and s.areas or {}) do out.areas[k] = v end
    if area then out.areas[area] = style else out.style = style end
    return out
end
local function inside(region, root)
    for _ = 1, 14 do
        if region == nil then return false end
        if region == root then return true end
        region = region:GetParent()
    end
    return false
end
-- Shows a style on the bars inside of `root` only (the samples of the page you're on), till BS.Try(nil) or a pick. style nil and an area: that
-- part as the rest. Nothing is saved. -> how many bars show it
function BS.Try(style, area, root)
    local was, n = trying, 0
    trying = nil
    if was then for region in pairs(was.on) do dress(region) end end
    if not root or style == nil and not area then return 0 end
    trying = { s = BS.With(saved(), style, area), on = {} }
    for _, list in ipairs({ bars, fills }) do
        for region in pairs(list) do
            local ok, is = pcall(inside, region, root)
            if ok and is then trying.on[region] = true; n = n + 1; dress(region) end
        end
    end
    return n
end

-------------------------------------------------------------------------------
-- Picking one: a dropdown of them all, each row the fill itself
-------------------------------------------------------------------------------
BS.GREEN = { 0.16, 0.74, 0.27 }
BS.REST = "As the rest"
-- { key, label, tip, area }: the one for all, and the two parts that can have their own.
BS.PARTS = {
    { key = "style", label = "Bars", tip = BS.TIP },
    { key = "stylePlates", label = "Nameplates", area = "plates", tip = "The bars of Flow's nameplates: a fill of their own, or as the rest." },
    { key = "styleFrames", label = "Unit frames", area = "frames", tip = "The bars of Flow Unit Frames: a fill of their own, or as the rest." },
}
-- A strip in that fill, in green (Menu.lua's rows and ns.ui.Drop draw one).
function BS.Show(tex, key)
    tex:SetTexture(BS.File(key))
    tex:SetVertexColor(BS.GREEN[1], BS.GREEN[2], BS.GREEN[3], 1)
end
-- What's picked for a part: a style's key, or nil (as the rest).
function BS.Now(part) if part.area then return BS.Own(saved(), part.area) end return BS.Style() end
function BS.Put(part, key) if part.area then return BS.SetArea(part.area, key) end return BS.Set(key) end
-- root: fn -> the window whose samples show the one that's pointed at (none: nothing is tried).
function BS.Items(part, root)
    local out, now = {}, BS.Now(part)
    local function row(key, words, shown)
        out[#out + 1] = { text = words, style = key or "rest", radio = true, checked = now == key,
            swatch = function(tex) BS.Show(tex, shown) end,
            try = root and function(on) if on then BS.Try(key, part.area, root()) else BS.Try(nil) end end or nil,
            func = function() BS.Put(part, key) end }
    end
    if part.area then row(nil, BS.REST, BS.Style()) end
    for _, d in ipairs(BS.List()) do row(d.key, d.def.label, d.key) end
    return out
end
-- One part's dropdown, for ns.ui.Drop.
function BS.Drop(part, root)
    return {
        words = function() local key = BS.Now(part); return key and ns:Get("barStyle", key).label or BS.REST end,
        swatch = function(tex) BS.Show(tex, BS.Style(part.area)) end,
        tip = function()
            return { part.area and part.label or BS.CHOICE, ns:Get("barStyle", BS.Style(part.area)).tip, part.tip .. " " .. BS.THIN_TIP }
        end,
        items = function() return BS.Items(part, root) end,
    }
end
-- The pages' rows (ns.ui.ChoiceLines), the same three on the nameplates' page and the unit frames'. up: the list opens upward.
function BS.Choices(root, up)
    local out = {}
    for i, part in ipairs(BS.PARTS) do out[i] = { key = part.key, label = part.label, drop = BS.Drop(part, root), up = up, under = part.area ~= nil } end
    return out
end
-- On Flow's page in the game's Options: the one for all. There's no sample there, so nothing is tried.
function BS.Rows() return { { text = BS.CHOICE, drop = BS.Drop(BS.PARTS[1]), tip = BS.TIP } } end
ns:Register("settingsSection", "bars", { group = "screen", topic = "general.windows", title = "Bars", build = BS.Rows })

function BS.Lines()
    local n, m, thin = 0, 0, 0
    for r in pairs(bars) do n = n + 1; if BS.IsThin(r) then thin = thin + 1 end end
    for r in pairs(fills) do m = m + 1; if BS.IsThin(r) then thin = thin + 1 end end
    local out = { string.format("bar style: %s (nameplates %s, unit frames %s); %d bars and %d plain ones follow it, %d of them thin",
        BS.Style(), BS.Now(BS.PARTS[2]) or "as the rest", BS.Now(BS.PARTS[3]) or "as the rest", n, m, thin) }
    -- (What the game says of a file that's there, one of these, and one that isn't: whether BS.Loads can be believed.)
    for _, file in ipairs({ BS.SURE, (ns:Get("barStyle", "soft") or {}).texture, BS.SURE .. "Gone" }) do
        local ok, yes, said, got = pcall(answers, file)
        out[#out + 1] = string.format("  %s: %s (SetTexture %s, GetTexture %s)", tostring(file):match("[^\\]+$") or "?",
            ok and (yes and "loads" or "doesn't load") or "error", tostring(said), tostring(got))
    end
    return out
end
