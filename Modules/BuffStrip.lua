-------------------------------------------------------------------------------
-- Flow - BuffStrip.lua
-- "Flow Buffs" (ported from Z-Flow's UI/BuffStrip.lua): the buffs on you with
-- the time left, under your player frame. No frame, no header: as a list, each
-- row is the buff's icon, its name, the time at its right, and a thin bar
-- under it that drains as the time runs down; as icons, the icon with the
-- time under it. A buff with no end stands faded with "on". Timed buffs first,
-- soonest to run out first; then the ones with no end, by name. At most the
-- number you chose, then "+N more".
--
-- (26.52.1) "It would be nice to RMB on the buff bar for its options, and I should be able to select how many
-- buffs I want etc, maybe even adjust width?" Right-click a buff: how many, a list or icons, icons per row, the
-- list's width, the icon size, which way it grows, debuffs (off, with your buffs, or apart after them, and how
-- many), sort by time left, Flow Settings at Flow Buffs' part, Flow Edit Mode. The same rows stand in Flow
-- Settings (registry kind settingsSection): one setting, shown in both places. Plain frames, so every change
-- shows at once, in a fight too.
--
-- Look only, and only a list: which buff is due and casting it is the self
-- button's work (Rotation/BuffButton.lua, BB.Soonest), so nothing here says
-- "cast it". The strip itself takes no mouse (it must not eat clicks on the
-- world); each buff's row does, for its tooltip and the right-click. It is
-- moved in Flow Edit Mode by its handle (ns:MoveHandle, opts.edit), as the
-- cooldown row is.
--
-- Off unless ticked (not checked in game yet): off, no frame is made and no
-- timer runs.
--
-- The read is ns.api.Buffs / ns.api.Debuffs (Compat.lua). When the game won't say (in a fight
-- it hides what auras are called), the rows of the last good read stay and
-- keep counting down, and one whose time is up leaves: nothing is made up.
--
-- Weapon enchants (stones, oils, poisons, imbues) are not auras: with their own tick on (off as it comes) they get a
-- row each from GetWeaponEnchantInfo, the charges beside the name. Its name is read off the weapon's own tooltip ("Instant
-- Poison (28 min) (40 Charges)"), once for each one put on; pointing at it shows the weapon (26.52.28).
-------------------------------------------------------------------------------

local _, ns = ...
local B = {}
ns.buffStrip = B

B.NAME = "Flow Buffs"
B.EVERY = 1          -- seconds between reads
B.MAX = 8            -- rows shown until you choose; the rest are counted in one line under them
B.GAP = 4            -- between the player frame and the strip
B.WIDTH = 220        -- a list row's width until you choose
B.ROW, B.BAR = 20, 6 -- the icon's size until you choose; a list row's bar under it
B.UNDER = 12         -- icons: the line under each icon that says its time
B.ICON_GAP = 3       -- icons: between two side by side
B.SIDE_GAP = 6       -- a list growing left or right: between two rows side by side
B.APART = 8          -- between your buffs and the debuffs shown apart
B.ON = "on"
B.HERE = "Your buffs show here"   -- the one row in edit mode with no buff on you, so it can be moved
B.MENU_HINT = "Right-click: Flow Buffs' options"

-- (26.52.1) The choices. A count of 0 is "all".
B.COUNTS = { 4, 8, 12, 16, 20, 32, 0 }
B.PER_ROW = { 4, 6, 8, 10, 12, 16 }
B.WIDTHS = { { 160, "Narrow" }, { 220, "Normal" }, { 300, "Wide" } }
B.SIZES = { 16, 20, 24, 32, 40 }
B.STYLES = { { "list", "List", "A list: each buff's icon, name, time left and a bar that drains." },
             { "icons", "Icons", "Icons in rows, the time left under each: Icons per row says how wide." } }
B.DEBUFF_MODES = { { "off", "Off" }, { "with", "With your buffs" }, { "apart", "Apart, after them" } }
B.DEBUFF_COUNTS = { 4, 8, 16, 0 }
B.DEFAULTS = { style = "list", count = B.MAX, perRow = 8, width = B.WIDTH, size = B.ROW,
               debuffs = "off", debuffCount = 8, sortTime = true }

local HUGE = math.huge
local function finite(v) return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE end

function B.Shown() return (ns.db and ns.db.screen and ns.db.screen.buffStrip == true) or false end
-- Weapon enchants: in the list once ticked (not checked in game yet).
B.MAIN, B.OFF = "Main hand weapon enchant", "Off hand weapon enchant"   -- (while the game doesn't say what it is)
B.MAIN_SLOT, B.OFF_SLOT = 16, 17
B.HAND = { [16] = "On your main hand weapon", [17] = "On your off hand weapon" }
B.NAME_AGAIN = 5     -- seconds between tries to read what's on a weapon, and how far its end may drift and still be the same one
function B.WeaponShown() return (ns.db and ns.db.screen and ns.db.screen.buffStripWeapon == true) or false end
function B.SetWeapons(on)
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.buffStripWeapon = on and true or false
    B.Refresh()
end

-- Pure: GetWeaponEnchantInfo's returns (hasMain, mainMs, mainCharges, mainId, hasOff, offMs, offCharges, offId)
-- -> { { name, left (seconds), count (charges, or nil), slot, id } }, main hand first.
-- A hand with no enchant, or an unreadable time, is left out.
function B.WeaponTiles(hasMain, mainMs, mainCharges, mainId, hasOff, offMs, offCharges, offId)
    local out = {}
    local function add(has, ms, charges, name, slot, id)
        if not has or not finite(ms) or ms < 0 then return end
        out[#out + 1] = { name = name, left = ms / 1000, slot = slot, id = id,
            count = (finite(charges) and charges > 0) and math.floor(charges) or nil }
    end
    add(hasMain, mainMs, mainCharges, B.MAIN, B.MAIN_SLOT, mainId)
    add(hasOff, offMs, offCharges, B.OFF, B.OFF_SLOT, offId)
    return out
end

-- Pure: what's on a weapon, from its tooltip's lines: the one line that ends with a time left, "Sharpened +2 (28 min)"
-- or "Instant Poison (28 min) (40 Charges)". Told by its shape (a number and one word in brackets), so it reads in any
-- language; "Use: ... (5 Min Cooldown)" and "(14.4 damage per second)" aren't it. -> its name, or nil
function B.EnchantText(lines)
    for _, l in ipairs(lines or {}) do
        local name, timed = l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), false
        while true do
            local before = name:match("^(.-)%s*%(%d+%s*[^%d%s%(%)/%.,%%][^%s%(%)]*%)%s*$")
            if not before then break end
            name, timed = before, true
        end
        if timed and name ~= "" and not name:find(":", 1, true) then return name end
    end
    return nil
end
-- The weapon's tooltip, line by line ({} when the game doesn't say).
function B.WeaponLines(slot)
    if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem and ns.boons) then return {} end
    local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
    return ok and ns.boons.TipText(data) or {}
end
-- What's on the weapon in this slot, read once for each one put on; one that couldn't be read is tried again B.NAME_AGAIN
-- seconds later, not at every read. -> its name, or nil
local named = {}
function B.WeaponName(tile, now)
    local at, k = now + tile.left, named[tile.slot]
    if not (k and k.id == tile.id and math.abs(k.at - at) < B.NAME_AGAIN) then
        k = { id = tile.id, at = at }
        named[tile.slot] = k
    end
    if not k.name and (not k.tried or now - k.tried >= B.NAME_AGAIN) then
        k.tried = now
        k.name = B.EnchantText(B.WeaponLines(tile.slot))
    end
    return k.name
end
-- The game's answer, { what GetWeaponEnchantInfo gives }: nil when it won't say (a value hidden in a fight).
function B.WeaponInfo()
    if not GetWeaponEnchantInfo then return {} end
    local ok, a, b, c, d, e, f, g, h = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    local got = { a, b, c, d, e, f, g, h }
    for i = 1, 8 do
        if issecretvalue and issecretvalue(got[i]) then return nil end
    end
    return got
end
-- The weapon enchants on you now as rows like a buff's, under the weapon's own icon; nil when the game won't say.
-- key: what its bar's full length is kept by (two hands may carry the same poison).
function B.WeaponRows(now)
    local got = B.WeaponInfo()
    if not got then return nil end
    local out = {}
    for _, tile in ipairs(B.WeaponTiles(unpack(got, 1, 8))) do
        local name = B.WeaponName(tile, now)
        if name and tile.slot == B.OFF_SLOT then name = name .. ", off hand" end
        name = name or tile.name
        out[#out + 1] = { name = name, at = now + tile.left, slot = tile.slot, count = tile.count,
            key = "weapon" .. tile.slot .. ":" .. tostring(tile.id),
            icon = GetInventoryItemTexture and ns.api.Safe(GetInventoryItemTexture("player", tile.slot)) or nil,
            label = tile.count and string.format("%s (%d)", name, tile.count) or nil }
    end
    return out
end

-- Where the move handle keeps its place and size ({ point, scale, grow }).
local function place()
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.buffStripPlace = ns.db.screen.buffStripPlace or {}
    return ns.db.screen.buffStripPlace
end

-------------------------------------------------------------------------------
-- The options (26.52.1): ns.db.screen.buffStripLook, shared by your characters as the strip's
-- place and its tick are. A value that isn't one Flow can use reads as the default.
-------------------------------------------------------------------------------
local RANGES = { count = { 0, 40 }, perRow = { 1, 40 }, width = { 100, 600 }, size = { 10, 64 }, debuffCount = { 0, 40 } }
local WORDS = { style = { list = true, icons = true }, debuffs = { off = true, with = true, apart = true } }
-- Pure: is v a value option `key` can take?
function B.Valid(key, v)
    local r = RANGES[key]
    if r then return finite(v) and v == math.floor(v) and v >= r[1] and v <= r[2] end
    if WORDS[key] then return WORDS[key][v] == true end
    if key == "sortTime" then return type(v) == "boolean" end
    return false
end
function B.Opt(key)
    local l = ns.db and ns.db.screen and ns.db.screen.buffStripLook
    local v
    if type(l) == "table" then v = l[key] end
    if v ~= nil and B.Valid(key, v) then return v end
    return B.DEFAULTS[key]
end
-- Changes one option and shows it at once. -> false for an option or value Flow doesn't know.
function B.SetOpt(key, v)
    if B.DEFAULTS[key] == nil or not B.Valid(key, v) then return false end
    ns.db.screen = ns.db.screen or {}
    if type(ns.db.screen.buffStripLook) ~= "table" then ns.db.screen.buffStripLook = {} end
    ns.db.screen.buffStripLook[key] = v
    B.Refresh()
    return true
end
-- How many buffs (and debuffs shown apart) at most: math.huge for "all".
local function cap(v) return (v == 0) and HUGE or v end
function B.Count() return cap(B.Opt("count")) end
function B.DebuffCount() return cap(B.Opt("debuffCount")) end
-- Pure: a count's words in the menu.
function B.CountText(c) return (c == 0) and "All" or tostring(c) end

-- Pure: seconds -> "2 h" | "12 min" | "40 s"; nil when there's no time to show.
function B.Time(seconds)
    if not finite(seconds) or seconds < 0 then return nil end
    if seconds >= 3600 then return string.format("%d h", math.floor(seconds / 3600 + 0.5)) end
    if seconds >= 90 then return string.format("%d min", math.floor(seconds / 60 + 0.5)) end
    return string.format("%d s", math.floor(seconds + 0.5))
end
-- Pure: the same, short enough to stand under an icon: "2h" | "12m" | "40".
function B.Short(seconds)
    if not finite(seconds) or seconds < 0 then return nil end
    if seconds >= 3600 then return string.format("%dh", math.floor(seconds / 3600 + 0.5)) end
    if seconds >= 90 then return string.format("%dm", math.floor(seconds / 60 + 0.5)) end
    return string.format("%d", math.floor(seconds + 0.5))
end

-- Pure: the rows in order, in place. rows: { { name, at } }, `at` the time it runs out (math.huge: no end).
-- Soonest to run out first; the ones with no end last, by name.
local function byEnd(a, b)
    if a.at ~= b.at then return a.at < b.at end
    return a.name < b.name
end
function B.Sort(rows)
    table.sort(rows, byEnd)
    return rows
end

-- Pure: seconds left of a row at `now`; nil for one with no end.
function B.Left(row, now)
    if not finite(row.at) or not finite(now) then return nil end
    return math.max(0, row.at - now)
end

-- Pure: the longest time each buff was seen with (the bar's full length), kept in `peaks` by name;
-- a buff no longer on you is forgotten.
local present = {}
function B.Peaks(peaks, rows, now)
    for k in pairs(present) do present[k] = nil end
    for _, r in ipairs(rows) do
        local key = r.key or r.name   -- (a weapon enchant has a key of its own)
        present[key] = true
        local left = B.Left(r, now)
        if left and (peaks[key] == nil or left > peaks[key]) then peaks[key] = left end
    end
    for name in pairs(peaks) do
        if not present[name] then peaks[name] = nil end
    end
    return peaks
end

-- Pure: how many of n rows are shown, and how many are only counted. most: the cap (math.huge: all);
-- nil: the one you chose.
function B.Cap(n, most)
    n = finite(n) and math.max(0, math.floor(n)) or 0
    if most == nil then most = B.Count() end
    local shown = math.min(n, most)
    return shown, n - shown
end
function B.MoreText(more) return string.format("+%d more", more) end

-- Pure: the rows to show after a read. read: the list the game gave, or nil when it wouldn't say.
-- A read is the truth. With none, the rows from before stay (they count down by themselves, each
-- holding the time it ends), but for the ones whose time is up. -> rows, true when they are a fresh read
function B.Latest(last, read, now)
    if type(read) == "table" then return read, true end
    if type(last) ~= "table" then return nil, false end
    for i = #last, 1, -1 do
        local at = last[i].at
        if finite(at) and finite(now) and at <= now then table.remove(last, i) end
    end
    return last, false
end

-- Pure: under the player frame, left edges in line. rect: { l, r, b, t } and the screen, in the strip's
-- own units; width, rowH: the strip's (nil: the defaults). nil when it can't be read or there's no room
-- (the caller has a spot of its own then).
function B.Dock(rect, screenW, screenH, width, rowH)
    width, rowH = width or B.WIDTH, rowH or B.ROW
    if type(rect) ~= "table" or not (finite(rect.l) and finite(rect.r) and finite(rect.b) and finite(rect.t)) then return nil end
    if not (finite(screenW) and finite(screenH)) then return nil end
    if rect.r <= rect.l or rect.t <= rect.b or width > screenW then return nil end
    local x = math.max(0, math.min(rect.l, screenW - width))
    local top = rect.b - B.GAP
    if top - rowH < 0 or top > screenH then return nil end
    return { "TOPLEFT", "BOTTOMLEFT", x, top }
end

-------------------------------------------------------------------------------
-- The layout (26.52.1): pure, numbers in, numbers out.
-------------------------------------------------------------------------------
-- One cell's width and height and the gaps between cells. style "list" | "icons"; size: the icon's; width: a list row's.
function B.Cell(style, size, width)
    if style == "icons" then return size, size + B.UNDER, B.ICON_GAP, 2 end
    return width, size + B.BAR, B.SIDE_GAP, 0
end
-- How many cells stand side by side: a list growing up or down is one column; else `perRow`.
function B.Cols(style, dir, perRow)
    if style ~= "icons" and (dir == "up" or dir == "down") then return 1 end
    return math.max(1, math.floor(tonumber(perRow) or 1))
end
-- Where n cells hang. o = { style, dir, perRow, size, width, from }: `from`, room already used along the way
-- it grows (the debuffs shown apart start after the buffs). Left fills right to left, the rest left to right;
-- up stacks the lines upward, the rest downward.
-- -> { point, cols, cellW, cellH, w, h, lineW, at = { { x, y }, ... } }: every cell hangs by `point` from the
-- strip's same corner at x, y; w and h cover the n cells (h without `from`); lineW is one full line.
function B.Layout(n, o)
    local dir = o.dir
    local cw, ch, gx, gy = B.Cell(o.style, o.size, o.width)
    local cols = B.Cols(o.style, dir, o.perRow)
    local hs = (dir == "left") and -1 or 1
    local vs = (dir == "up") and 1 or -1
    local from = o.from or 0
    local out = { point = (vs > 0 and "BOTTOM" or "TOP") .. (hs < 0 and "RIGHT" or "LEFT"),
        cols = cols, cellW = cw, cellH = ch, at = {} }
    n = finite(n) and math.max(0, math.floor(n)) or 0
    for i = 1, n do
        local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
        out.at[i] = { hs * col * (cw + gx), vs * (from + line * (ch + gy)) }
    end
    local lines = math.ceil(n / cols)
    out.w = (n > 0) and (math.min(n, cols) * (cw + gx) - gx) or 0
    out.h = (lines > 0) and (lines * (ch + gy) - gy) or 0
    out.lineW = cols * (cw + gx) - gx
    return out
end
-- The layout options as they stand.
function B.LayoutOpts()
    return { style = B.Opt("style"), dir = B.Grow(), perRow = B.Opt("perRow"), size = B.Opt("size"), width = B.Opt("width") }
end

-------------------------------------------------------------------------------
-- The strip
-------------------------------------------------------------------------------
local strip, driver
local faces = {}
local rows, spare        -- the buffs shown, and the list the next read fills
local drows, dspare      -- the same for debuffs (only read while they're shown)
local all = {}           -- buffs and debuffs together: their bars' full lengths, and "with your buffs"
local weapons            -- the weapon enchants shown (nil while they aren't ticked)
local mine = {}          -- your buffs and those after them (only filled while they're ticked)
local peaks = {}
local docked = false     -- put under the player frame (or where you left it)

-- What a row shows, for its tooltip (AuraTip.lua, 26.52.18: the game's own words for the buff, then where the
-- options are). The row edit mode puts up with no buff on you says only what it is.
function B.AuraOf(f)
    local r = f.row
    if not r then return { name = B.NAME, plain = true, hint = B.MENU_HINT } end
    if r.slot then   -- (a weapon enchant is no aura: the weapon's own tooltip says what's on it)
        return { unit = "player", slot = r.slot, name = r.name, at = r.at, view = B.NAME .. " (" .. B.Opt("style") .. ")", hint = B.MENU_HINT,
            says = { B.HAND[r.slot], r.count and string.format("%d charge%s", r.count, r.count == 1 and "" or "s") or nil } }
    end
    return { unit = "player", name = r.name, harm = r.harm, inst = r.inst, spell = r.spell, at = r.at,
        view = B.NAME .. " (" .. B.Opt("style") .. ")", hint = B.MENU_HINT }
end

local function face(i)
    local f = faces[i]
    if f then return f end
    f = CreateFrame("Frame", nil, strip)
    f.edge = f:CreateTexture(nil, "BACKGROUND")   -- (a debuff's red edge)
    f.edge:SetColorTexture(0.85, 0.1, 0.1, 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.edge:SetPoint("TOPLEFT", f.icon, "TOPLEFT", -1, 1)
    f.edge:SetPoint("BOTTOMRIGHT", f.icon, "BOTTOMRIGHT", 1, -1)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.right = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.right:SetJustifyH("RIGHT")
    f.under = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.under:SetJustifyH("CENTER")
    f.barBg = f:CreateTexture(nil, "BACKGROUND")
    f.barBg:SetColorTexture(0, 0, 0, 0.5)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0)
    f.bar:SetPoint("BOTTOMLEFT", f.barBg, "BOTTOMLEFT", 0, 0)
    -- (26.52.1) A buff takes the mouse: its tooltip, and the right-click for Flow Buffs' options.
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then B.OpenMenu() end end)
    ns.auraTip.Attach(f, B.AuraOf, { clicks = true })
    faces[i] = f
    return f
end
-- (Tests) a buff's frame on screen.
function B.Face(i) return faces[i] end

-- A face's parts for the look: laid out again only when the look changed.
local function shape(f, style, size, width)
    local key = style .. ":" .. size .. ":" .. width
    if f.shapeKey == key then return end
    f.shapeKey = key
    f.icon:ClearAllPoints(); f.name:ClearAllPoints(); f.right:ClearAllPoints()
    f.under:ClearAllPoints(); f.barBg:ClearAllPoints()
    if style == "icons" then
        f:SetSize(size, size + B.UNDER)
        f.icon:SetSize(size, size)
        f.icon:SetPoint("TOP", f, "TOP", 0, 0)
        f.under:SetPoint("TOP", f.icon, "BOTTOM", 0, -1)
        f.name:Hide(); f.right:Hide(); f.under:Show()
        f.barBg:Hide(); f.bar:Hide()
        return
    end
    f:SetSize(width, size + B.BAR)
    f.icon:SetSize(size - 2, size - 2)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -1)
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 4, -1)
    f.name:SetPoint("RIGHT", f, "RIGHT", -60, 0)
    f.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -1)
    f.barBg:SetPoint("TOPLEFT", f.icon, "BOTTOMRIGHT", 4, B.BAR - 1)
    f.barBg:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    f.barBg:SetHeight(B.BAR - 2)
    f.name:Show(); f.right:Show(); f.under:Hide()
end

-- One buff (r), or the edit mode row (r nil, which says `here`).
local function paint(f, r, style, size, width, now, here)
    f.row = r
    f.icon:SetTexture((r and r.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.edge:SetShown((r and r.harm) and true or false)
    local left = r and B.Left(r, now)
    if style == "icons" then
        f.under:SetText(left and B.Short(left) or (r and "" or "Buffs"))
        f:SetAlpha((left or not r) and 1 or 0.8)
        return
    end
    f.name:SetText(r and (r.label or r.name) or here)
    if left then
        f.name:SetFontObject("GameFontHighlightSmall")
        f.right:SetFontObject("GameFontHighlightSmall")
        f.right:SetText(B.Time(left) or B.ON)
        local full = peaks[r.key or r.name]
        full = (finite(full) and full > 0) and full or left
        local share = (full > 0) and math.max(0, math.min(1, left / full)) or 0
        local c = r.harm and { 0.85, 0.15, 0.15 } or ns.theme.user
        f.bar:SetColorTexture(c[1], c[2], c[3], 0.9)
        f.bar:SetWidth(math.max(1, (width - size - 2) * share))
        f.barBg:Show(); f.bar:Show()
        f:SetAlpha(1)
        return
    end
    f.name:SetFontObject("GameFontDisableSmall")
    f.right:SetFontObject("GameFontDisableSmall")
    f.right:SetText(r and B.ON or "")
    f.barBg:Hide(); f.bar:Hide()
    f:SetAlpha(0.8)
end

-- Where you left it; until then under the player frame, and a plain spot while that can't be read.
function B.Place()
    if not strip then return end
    local s = place()
    if s.point then
        ns.RestorePlace(strip, s, 0, 0)
        docked = true
        return
    end
    strip:SetScale(ns.ClampScale(s.scale or 1))
    local at
    local ok = pcall(function()
        local pf = PlayerFrame
        local k = strip:GetEffectiveScale()
        if not (pf and k and k > 0) then return end
        local l, r, b, t = ns.api.Safe(pf:GetLeft()), ns.api.Safe(pf:GetRight()), ns.api.Safe(pf:GetBottom()), ns.api.Safe(pf:GetTop())
        if not (l and r and b and t) then return end
        local p, u = pf:GetEffectiveScale() / k, UIParent:GetEffectiveScale() / k
        at = B.Dock({ l = l * p, r = r * p, b = b * p, t = t * p }, UIParent:GetWidth() * u, UIParent:GetHeight() * u,
            strip:GetWidth(), strip:GetHeight())
    end)
    strip:ClearAllPoints()
    if ok and at then
        strip:SetPoint(at[1], UIParent, at[2], at[3], at[4])
        docked = true
    else
        strip:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -120)
    end
end

local function show(on)
    if strip:IsShown() == on then return end
    strip:SetShown(on)
    -- (Its handle is made while it's hidden: it comes and goes with the strip in edit mode.)
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end

-- (0.35.1020) Which way the list grows: Flow Edit Mode's Flow Buffs, "Grow", and (26.52.1) its right-click menu.
-- nil: by the half of the screen it's in (ns.GrowDefault "list": up from the bottom half, down from the top).
-- Left or right: side by side.
function B.Grow() return ns.GrowOf(place().grow, strip, "list") end
function B.SetGrow(dir)
    if dir ~= nil and not ns.IsGrow(dir) then return false end
    place().grow = dir
    B.Refresh()
    return true
end

-- The strip is one full line in size (one row of a list growing up or down), whatever it lists: the rows hang
-- from it, so its place and its handle don't change with how many buffs are on you.
local function fit(lay)
    local w, h = math.max(1, lay.lineW), math.max(1, lay.cellH)
    if strip.w == w and strip.h == h then return end
    strip.w, strip.h = w, h
    strip:SetSize(w, h)
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end

-- One read, one paint. Hidden when off or with nothing to list.
function B.Refresh()
    if not strip then return end
    if not B.Shown() then show(false) return end
    local now = GetTime()
    local read = ns.api.Buffs and ns.api.Buffs("player", spare) or nil
    local old = rows
    rows = B.Latest(old, read, now)
    if read then spare = old end
    local mode = B.Opt("debuffs")
    if mode ~= "off" then
        local dread = ns.api.Debuffs and ns.api.Debuffs("player", dspare) or nil
        local dold = drows
        drows = B.Latest(dold, dread, now)
        if dread then dspare = dold end
    else
        drows = nil
    end
    for i = #all, 1, -1 do all[i] = nil end
    for _, r in ipairs(rows or {}) do all[#all + 1] = r end
    weapons = B.WeaponShown() and B.Latest(weapons, B.WeaponRows(now), now) or nil
    if weapons then
        for i = #mine, 1, -1 do mine[i] = nil end
        for _, r in ipairs(rows or {}) do mine[#mine + 1] = r end
        for _, r in ipairs(weapons) do mine[#mine + 1] = r; all[#all + 1] = r end
    end
    for _, r in ipairs(drows or {}) do all[#all + 1] = r end
    B.Peaks(peaks, all, now)
    local buffs, debuffs = weapons and mine or rows, nil
    if mode == "with" then buffs = all elseif mode == "apart" then debuffs = drows end
    if B.Opt("sortTime") then
        if buffs then B.Sort(buffs) end
        if debuffs then B.Sort(debuffs) end
    end
    local nb, nd = buffs and #buffs or 0, debuffs and #debuffs or 0
    local editing = (ns.ButtonsEditing and ns.ButtonsEditing()) and true or false
    if nb + nd == 0 and not editing then show(false) return end
    local o = B.LayoutOpts()
    local style, sz, width = o.style, o.size, o.width
    local shownB, moreB = B.Cap(nb)
    local shownD, moreD = 0, 0
    if debuffs then shownD, moreD = B.Cap(nd, B.DebuffCount()) end
    local empty = nb + nd == 0
    local lay = B.Layout(empty and 1 or shownB, o)
    fit(lay)
    if not docked then B.Place() end
    local function put(i, r, at, point)
        local f = face(i)
        shape(f, style, sz, width)
        paint(f, r, style, sz, width, now, B.HERE)
        f:ClearAllPoints()
        f:SetPoint(point, strip, point, at[1], at[2])
        f:Show()
        ns.auraTip.Changed(f)   -- (you may be pointing at it, and another buff stands in it now)
    end
    if empty then
        put(1, nil, lay.at[1], lay.point)
    else
        for i = 1, shownB do put(i, buffs[i], lay.at[i], lay.point) end
    end
    local used = lay.h   -- (room taken along the way it grows: "+N more" goes after it)
    local n = empty and 1 or shownB
    if shownD > 0 then
        o.from = (shownB > 0) and (lay.h + B.APART) or 0
        local dl = B.Layout(shownD, o)
        for i = 1, shownD do put(n + i, debuffs[i], dl.at[i], dl.point) end
        n = n + shownD
        used = o.from + dl.h
    end
    for i = n + 1, #faces do
        faces[i]:Hide()
        ns.auraTip.Changed(faces[i])
    end
    local more = moreB + moreD
    if more > 0 then
        local hs = (lay.point:find("RIGHT", 1, true)) and -1 or 1
        local vs = (lay.point:find("BOTTOM", 1, true)) and 1 or -1
        strip.more:ClearAllPoints()
        strip.more:SetPoint(lay.point, strip, lay.point, hs * 2, vs * (used + 1))
        strip.more:SetText(B.MoreText(more))
        strip.more:Show()
    else
        strip.more:Hide()
    end
    show(true)
end

-- The frame and its timer, made the first time the strip is on.
local function tick(_, dt)
    driver.acc = (driver.acc or 0) + (dt or 0)
    if driver.acc < B.EVERY then return end
    driver.acc = 0
    B.Refresh()
    -- (26.52.18) The mouse on a row that wasn't told: the diagnostics say what lies over it.
    if not (ns.ButtonsEditing and ns.ButtonsEditing()) then pcall(ns.auraTip.Covered, faces) end
end
function B.Start()
    if not strip then
        strip = CreateFrame("Frame", "FlowBuffStrip", UIParent)
        local lay = B.Layout(1, B.LayoutOpts())
        strip.w, strip.h = math.max(1, lay.lineW), math.max(1, lay.cellH)
        strip:SetSize(strip.w, strip.h)
        strip:SetFrameStrata("LOW")
        strip.more = strip:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        strip:Hide()
        B.Place()
        if ns.Placed then ns.Placed(strip, B.Place) end
        if ns.MoveHandle then
            B.handle = ns:MoveHandle(strip, { name = "your buffs", save = place, edit = true, pane = "buffs",
                onDone = function() B.Refresh() end })   -- (0.35.1020: the default way it grows follows its half)
        end
        driver = CreateFrame("Frame")
    end
    ns.perf.SetOnUpdate(driver, tick)
    B.Refresh()
end
function B.Stop()
    if not strip then return end
    ns.perf.SetOnUpdate(driver, nil)
    show(false)
end
-- Is its timer's frame there (for the tests: off means nothing was made)?
function B.Built() return strip ~= nil end

-- The tick in Flow Settings and /flow buffs share this.
function B.Set(on)
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.buffStrip = on and true or false
    if on then B.Start() else B.Stop() end
end

-------------------------------------------------------------------------------
-- Its right-click menu (26.52.1), the same rows in Flow Settings at Flow Buffs' part
-------------------------------------------------------------------------------
-- Flow Edit Mode, with Flow Buffs' options in its window.
function B.EditMode()
    local E = ns.buttonEdit
    if not E then return false end
    if not E.active then E.Enter() end
    if ns.editPanes and ns.editPanes.Select then pcall(ns.editPanes.Select, "buffs") end
    return true
end

-- One choice of a few: a radio row that stays open. `choice` names the group: Flow Settings draws the group
-- as one row of buttons (Settings.lua, drawSection).
local function radio(choice, text, isOn, set, tip)
    return { kind = "buffs", choice = choice, text = text, radio = true, stay = true, tip = tip,
        checked = isOn() and true or false,
        refresh = function(it) it.checked = isOn() and true or false end,
        func = set }
end
local function optRadio(choice, key, value, text, tip)
    return function()
        return radio(choice, text, function() return B.Opt(key) == value end, function() B.SetOpt(key, value) end, tip)
    end
end
B.CHOICES = { count = "How many buffs", style = "Look", perRow = "Icons per row", width = "List width",
    size = "Icon size", grow = "Grow", debuffs = "Debuffs", debuffCount = "How many debuffs" }

-- The rows: each built on its own (ns.menu.SafeRows), so one that fails is left out and the menu still opens.
-- The first part (open in the menu) is the sort and the ways to Flow Settings and Flow Edit Mode; each choice
-- after it pops out. A row with menuOnly isn't drawn in Flow Settings.
function B.MenuRows()
    local C = B.CHOICES
    local parts = {
        function() return { title = true, text = B.NAME } end,
        function()   -- (the same switch as "List my buffs and their time left" and /flow buffs)
            return { kind = "buffs", key = "shown", text = "Show Flow Buffs", stay = true,
                tip = "Untick to hide it. To show it again: Flow Settings, or /flow buffs on.",
                checked = B.Shown(),
                refresh = function(it) it.checked = B.Shown() end,
                func = function() B.Set(not B.Shown()) end }
        end,
        function()
            return { kind = "buffs", key = "sortTime", text = "Sort by time left", stay = true,
                tip = "Soonest to run out first, the ones with no end last. Untick for the order the game gives.",
                checked = B.Opt("sortTime") and true or false,
                refresh = function(it) it.checked = B.Opt("sortTime") and true or false end,
                func = function() B.SetOpt("sortTime", not B.Opt("sortTime")) end }
        end,
        function()
            return { kind = "buffs", key = "weapons", text = "Show weapon stones, oils and poisons", stay = true,
                tip = "What's on your weapons, with the time left and the charges. Not checked in game yet.",
                checked = B.WeaponShown(),
                refresh = function(it) it.checked = B.WeaponShown() end,
                func = function() B.SetWeapons(not B.WeaponShown()) end }
        end,
        function()
            return { kind = "buffs", key = "edit", text = "Move in Flow Edit Mode", menuOnly = true,
                tip = "Drag Flow Buffs where you want it; Ctrl + wheel sizes it.", func = B.EditMode }
        end,
        function()
            return { kind = "buffs", key = "settings", text = "Open Flow Settings for Flow Buffs", menuOnly = true,
                tip = "Flow Settings, On their windows: Flow Buffs. The same options as this menu.",
                func = function() ns.settings:OpenFor("buffs") end }
        end,
        function() return { title = true, text = C.count } end,
    }
    for _, c in ipairs(B.COUNTS) do parts[#parts + 1] = optRadio(C.count, "count", c, B.CountText(c)) end
    parts[#parts + 1] = function() return { title = true, text = C.style } end
    for _, s in ipairs(B.STYLES) do parts[#parts + 1] = optRadio(C.style, "style", s[1], s[2], s[3]) end
    parts[#parts + 1] = function() return { title = true, text = C.perRow } end
    for _, c in ipairs(B.PER_ROW) do
        parts[#parts + 1] = optRadio(C.perRow, "perRow", c, tostring(c), "How wide Flow Buffs is as icons (and as a list growing left or right).")
    end
    parts[#parts + 1] = function() return { title = true, text = C.width } end
    for _, w in ipairs(B.WIDTHS) do parts[#parts + 1] = optRadio(C.width, "width", w[1], w[2], "How wide each row of the list is.") end
    parts[#parts + 1] = function() return { title = true, text = C.size } end
    for _, s in ipairs(B.SIZES) do parts[#parts + 1] = optRadio(C.size, "size", s, tostring(s)) end
    parts[#parts + 1] = function() return { title = true, text = C.grow } end
    for _, d in ipairs(ns.GROWS or {}) do
        parts[#parts + 1] = function()
            return radio(C.grow, d:sub(1, 1):upper() .. d:sub(2), function() return place().grow == d end, function() B.SetGrow(d) end,
                "The same as Flow Edit Mode's Grow.")
        end
    end
    parts[#parts + 1] = function()
        return radio(C.grow, "By its place", function() return not ns.IsGrow(place().grow) end, function() B.SetGrow(nil) end,
            "Up from the bottom half of your screen, down from the top half.")
    end
    parts[#parts + 1] = function() return { title = true, text = C.debuffs } end
    for _, m in ipairs(B.DEBUFF_MODES) do
        parts[#parts + 1] = optRadio(C.debuffs, "debuffs", m[1], m[2], "Debuffs on you, with a red edge: mixed in with your buffs, or apart after them.")
    end
    parts[#parts + 1] = function() return { title = true, text = C.debuffCount } end
    for _, c in ipairs(B.DEBUFF_COUNTS) do
        parts[#parts + 1] = optRadio(C.debuffCount, "debuffCount", c, B.CountText(c), "With debuffs apart: how many at most.")
    end
    return ns.menu.SafeRows(parts, "buffs")
end
function B.OpenMenu()
    return ns.menu:Open(B.MenuRows(), { again = B.MenuRows })
end

-- In Flow Settings: Flow Buffs' own part (On their windows), the same rows but those only for the menu.
ns:Register("settingsSection", "buffs", { group = "screen", topic = "buffs", home = "buffs", title = B.NAME,
    build = function() return B.MenuRows() end })

ns:On("PLAYER_LOGIN", function()
    if B.Shown() then pcall(B.Start) end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", part = "buffs", editMode = true, frame = "FlowBuffStrip",
        label = "List my buffs and their time left",
        note = "(not checked in game yet)",
        tip = "A small list under your player frame: the buffs on you with the time left, soonest to run out first. "
            .. "Look only: the self button is what casts the one that's due. Right-click it for how many, icons or a list, "
            .. "the size, debuffs. Move it in Flow Edit Mode. Not checked in game yet.",
        synonyms = { "buff", "buffs", "debuffs", "time left", "player frame", "strip", "list" },
        get = function() return B.Shown() end,
        set = function(on) B.Set(on) end,
    })
end

-- A stone put on or worn off shows at once, not at the next read.
ns:On("UNIT_INVENTORY_CHANGED", function(unit)
    if unit == "player" and B.WeaponShown() then B.Refresh() end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", part = "buffs", short = "Show weapon enchants in that list",
        label = "Show weapon enchants in that list (stones, oils, poisons)",
        note = "(not checked in game yet)",
        tip = "Sharpening and weighting stones, oils, poisons and weapon imbues are not buffs the game lists, "
            .. "so they get their own rows in the buff list: what's on the weapon, the time left, and the charges when there are some. "
            .. "Point at one for the weapon's own tooltip. Not checked in game yet.",
        synonyms = { "whetstone", "sharpening stone", "weightstone", "poison", "oil", "imbue", "weapon buff", "weapon enchant" },
        get = function() return B.WeaponShown() end,
        set = B.SetWeapons,
    })
end

ns.commands.buffs = function(arg)
    arg = (arg or ""):lower():match("^%s*(%S*)") or ""
    if arg == "on" or arg == "off" then
        B.Set(arg == "on")
    elseif arg == "reset" then
        local s = ns.db.screen and ns.db.screen.buffStripPlace
        if s then s.point, s.scale = nil, nil end
        docked = false
        B.Place()
        B.Refresh()
    end
    ns:Print(string.format("your buffs list: %s. /flow buffs on, off, reset (move it in Flow Edit Mode; right-click it for its options)", B.Shown() and "on" or "off"))
end

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua). The same saved switch as Flow Settings and /flow buffs.
ns:Register("menuWindow", "buffs", { label = "Buffs", title = "Flow Buffs", kind = "bar", order = 40,
    tip = "Your buffs in a row of Flow's own, with the time left. Off unless you tick it.",
    get = function() return B.Shown() end, set = function(on) B.Set(on) end })
