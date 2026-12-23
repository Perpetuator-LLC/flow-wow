-------------------------------------------------------------------------------
-- Flow - BuffStrip.lua
-- "Flow Buffs" (ported from Z-Flow's UI/BuffStrip.lua): the buffs on you with
-- the time left, in rows under your player frame. No frame, no header: each
-- row is the buff's icon, its name, the time at its right, and a thin bar
-- under it that drains as the time runs down. A buff with no end stands faded
-- with "on". Timed buffs first, soonest to run out first; then the ones with
-- no end, by name. At most B.MAX rows, then "+N more".
--
-- Look only, and only a list: which buff is due and casting it is the self
-- button's work (Rotation/BuffButton.lua, BB.Soonest), so nothing here says
-- "cast it". Plain frames that take no mouse (a strip under the player frame
-- must not eat clicks on the world); it is moved in Flow Edit Mode by its
-- handle (ns:MoveHandle, opts.edit), as the cooldown row is.
--
-- Off unless ticked (not checked in game yet): off, no frame is made and no
-- timer runs.
--
-- The read is ns.api.Buffs (Compat.lua). When the game won't say (in a fight
-- it hides what buffs are called), the rows of the last good read stay and
-- keep counting down, and one whose time is up leaves: nothing is made up.
--
-- Weapon enchants (stones, oils, poisons, imbues) are not auras: they get a row
-- each from GetWeaponEnchantInfo, with the charges beside the name.
-------------------------------------------------------------------------------

local _, ns = ...
local B = {}
ns.buffStrip = B

B.EVERY = 1          -- seconds between reads
B.MAX = 7            -- rows shown; the rest are counted in one line under them
B.GAP = 4            -- between the player frame and the strip
B.WIDTH = 220
B.ROW, B.BAR = 20, 6 -- a row's height; a timed row's bar under it
B.ON = "on"
B.HERE = "Your buffs show here"   -- the one row in edit mode with no buff on you, so it can be moved

local HUGE = math.huge
local function finite(v) return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE end

function B.Shown() return (ns.db and ns.db.screen and ns.db.screen.buffStrip == true) or false end
-- Weapon enchants: in the list once ticked (not checked in game yet).
B.MAIN, B.OFF = "Main hand weapon enchant", "Off hand weapon enchant"
B.MAIN_SLOT, B.OFF_SLOT = 16, 17
function B.WeaponShown() return (ns.db and ns.db.screen and ns.db.screen.buffStripWeapon == true) or false end

-- Pure: GetWeaponEnchantInfo's returns (hasMain, mainMs, mainCharges, mainId, hasOff, offMs, offCharges)
-- -> { { name, left (seconds), count (charges, or nil), slot } }, main hand first.
-- A hand with no enchant, or an unreadable time, is left out.
function B.WeaponTiles(hasMain, mainMs, mainCharges, _, hasOff, offMs, offCharges)
    local out = {}
    local function add(has, ms, charges, name, slot)
        if not has or not finite(ms) or ms < 0 then return end
        out[#out + 1] = { name = name, left = ms / 1000, slot = slot,
            count = (finite(charges) and charges > 0) and math.floor(charges) or nil }
    end
    add(hasMain, mainMs, mainCharges, B.MAIN, B.MAIN_SLOT)
    add(hasOff, offMs, offCharges, B.OFF, B.OFF_SLOT)
    return out
end

-- Where the move handle keeps its place and size ({ point, scale }).
local function place()
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.buffStripPlace = ns.db.screen.buffStripPlace or {}
    return ns.db.screen.buffStripPlace
end

-- Pure: seconds -> "2 h" | "12 min" | "40 s"; nil when there's no time to show.
function B.Time(seconds)
    if not finite(seconds) or seconds < 0 then return nil end
    if seconds >= 3600 then return string.format("%d h", math.floor(seconds / 3600 + 0.5)) end
    if seconds >= 90 then return string.format("%d min", math.floor(seconds / 60 + 0.5)) end
    return string.format("%d s", math.floor(seconds + 0.5))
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
        present[r.name] = true
        local left = B.Left(r, now)
        if left and (peaks[r.name] == nil or left > peaks[r.name]) then peaks[r.name] = left end
    end
    for name in pairs(peaks) do
        if not present[name] then peaks[name] = nil end
    end
    return peaks
end

-- Pure: how many of n rows are shown, and how many are only counted.
function B.Cap(n)
    n = finite(n) and math.max(0, math.floor(n)) or 0
    local shown = math.min(n, B.MAX)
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
-- own units. nil when it can't be read or there's no room (the caller has a spot of its own then).
function B.Dock(rect, screenW, screenH)
    if type(rect) ~= "table" or not (finite(rect.l) and finite(rect.r) and finite(rect.b) and finite(rect.t)) then return nil end
    if not (finite(screenW) and finite(screenH)) then return nil end
    if rect.r <= rect.l or rect.t <= rect.b or B.WIDTH > screenW then return nil end
    local x = math.max(0, math.min(rect.l, screenW - B.WIDTH))
    local top = rect.b - B.GAP
    if top - B.ROW < 0 or top > screenH then return nil end
    return { "TOPLEFT", "BOTTOMLEFT", x, top }
end

-------------------------------------------------------------------------------
-- The strip
-------------------------------------------------------------------------------
local strip, driver
local faces = {}
local rows, spare        -- the buffs last read, and the list the next read fills
local view = {}          -- what is painted: those buffs and the weapon enchants
local peaks = {}
local docked = false     -- put under the player frame (or where you left it)

local function rowFrame(i)
    local f = faces[i]
    if f then return f end
    f = CreateFrame("Frame", nil, strip)
    f:SetSize(B.WIDTH, B.ROW)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(B.ROW - 2, B.ROW - 2)
    f.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -1)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.name:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 4, -1)
    f.name:SetPoint("RIGHT", f, "RIGHT", -60, 0)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)
    f.right = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.right:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -1)
    f.right:SetJustifyH("RIGHT")
    f.barBg = f:CreateTexture(nil, "BACKGROUND")
    f.barBg:SetColorTexture(0, 0, 0, 0.5)
    f.barBg:SetPoint("TOPLEFT", f.icon, "BOTTOMRIGHT", 4, B.BAR - 1)
    f.barBg:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    f.barBg:SetHeight(B.BAR - 2)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0)
    f.bar:SetPoint("BOTTOMLEFT", f.barBg, "BOTTOMLEFT", 0, 0)
    local c = ns.theme.user
    f.bar:SetColorTexture(c[1], c[2], c[3], 0.9)
    faces[i] = f
    return f
end

-- One row. left: seconds, or nil for a buff with no end (and the edit mode row), which says `note`. -> its height
local function paintRow(f, name, icon, left, full, note)
    f.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.name:SetText(name)
    if left then
        f.name:SetFontObject("GameFontHighlightSmall")
        f.right:SetFontObject("GameFontHighlightSmall")
        f.right:SetText(B.Time(left) or B.ON)
        full = (finite(full) and full > 0) and full or left
        local share = (full > 0) and math.max(0, math.min(1, left / full)) or 0
        f.bar:SetWidth(math.max(1, (B.WIDTH - B.ROW - 2) * share))
        f.barBg:Show(); f.bar:Show()
        f:SetAlpha(1)
        f:SetHeight(B.ROW + B.BAR)
        return B.ROW + B.BAR
    end
    f.name:SetFontObject("GameFontDisableSmall")
    f.right:SetFontObject("GameFontDisableSmall")
    f.right:SetText(note or "")
    f.barBg:Hide(); f.bar:Hide()
    f:SetAlpha(0.8)
    f:SetHeight(B.ROW)
    return B.ROW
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
        at = B.Dock({ l = l * p, r = r * p, b = b * p, t = t * p }, UIParent:GetWidth() * u, UIParent:GetHeight() * u)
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

-- (0.35.1020) Which way the list grows: Flow Edit Mode's Flow Buffs, "Grow". nil: by the half of the screen
-- it's in (ns.GrowDefault "list": up from the bottom half, down from the top). Left or right: side by side.
B.SIDE_GAP = 6
function B.Grow() return ns.GrowOf(place().grow, strip, "list") end
function B.SetGrow(dir)
    if dir ~= nil and not ns.IsGrow(dir) then return false end
    place().grow = dir
    B.Refresh()
    return true
end
-- Pure: where row i hangs (its point on the strip, the strip's point, x, y), at `at` along the way it grows
-- (the height of the rows before it for up and down; for left and right, i - 1 rows of `width`).
function B.RowAt(dir, i, at, width)
    if dir == "up" then return "BOTTOMLEFT", "BOTTOMLEFT", 0, at end
    if dir == "right" then return "TOPLEFT", "TOPLEFT", (i - 1) * (width + B.SIDE_GAP), 0 end
    if dir == "left" then return "TOPRIGHT", "TOPRIGHT", -(i - 1) * (width + B.SIDE_GAP), 0 end
    return "TOPLEFT", "TOPLEFT", 0, -at
end

-- The weapon enchants on you now, added to `into` as rows like a buff's, under the weapon's own icon.
local function addWeapons(into, now)
    if not (B.WeaponShown() and GetWeaponEnchantInfo) then return end
    local ok, a, b, c, d, e, f, g = pcall(GetWeaponEnchantInfo)
    if not ok then return end
    local S = ns.api.Safe
    for _, tile in ipairs(B.WeaponTiles(S(a), S(b), S(c), S(d), S(e), S(f), S(g))) do
        local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", tile.slot)
        into[#into + 1] = { name = tile.name, at = now + tile.left, icon = icon,
            label = tile.count and string.format("%s (%d)", tile.name, tile.count) or nil }
    end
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
    for i = #view, 1, -1 do view[i] = nil end
    for i, r in ipairs(rows or {}) do view[i] = r end
    addWeapons(view, now)
    B.Sort(view)
    B.Peaks(peaks, view, now)
    local n = #view
    local editing = (ns.ButtonsEditing and ns.ButtonsEditing()) and true or false
    if n == 0 and not editing then show(false) return end
    if not docked then B.Place() end
    local shown, more = B.Cap(n)
    local dir = B.Grow()
    local y = 0
    for i = 1, shown do
        local r, f = view[i], rowFrame(i)
        local h = paintRow(f, r.label or r.name, r.icon, B.Left(r, now), peaks[r.name], B.ON)
        f:ClearAllPoints()
        local p, rp, x, yy = B.RowAt(dir, i, y, B.WIDTH)
        f:SetPoint(p, strip, rp, x, yy)
        f:Show()
        y = y + h
    end
    if n == 0 then
        local f = rowFrame(1)
        y = paintRow(f, B.HERE, nil, nil, nil)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, 0)
        f:Show()
        shown = 1
    end
    for i = shown + 1, #faces do faces[i]:Hide() end
    if more > 0 then
        strip.more:ClearAllPoints()
        if dir == "up" then strip.more:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", B.ROW + 2, y + 1)
        elseif dir == "down" then strip.more:SetPoint("TOPLEFT", strip, "TOPLEFT", B.ROW + 2, -y - 1)
        else strip.more:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", B.ROW + 2, -1) end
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
end
function B.Start()
    if not strip then
        strip = CreateFrame("Frame", "FlowBuffStrip", UIParent)
        -- (One row's size, whatever it lists: the rows hang under it, so its place and its handle
        -- don't change with how many buffs are on you.)
        strip:SetSize(B.WIDTH, B.ROW)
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

ns:On("PLAYER_LOGIN", function()
    if B.Shown() then pcall(B.Start) end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", editMode = true, frame = "FlowBuffStrip",
        label = "List my buffs and their time left",
        note = "(not checked in game yet)",
        tip = "A small list under your player frame: the buffs on you with the time left, soonest to run out first. "
            .. "Look only: the self button is what casts the one that's due. Move it in Flow Edit Mode. Not checked in game yet.",
        synonyms = { "buff", "buffs", "time left", "player frame", "strip", "list" },
        get = function() return B.Shown() end,
        set = function(on) B.Set(on) end,
    })
end

-- A stone put on or worn off shows at once, not at the next read.
ns:On("UNIT_INVENTORY_CHANGED", function(unit)
    if unit == "player" and B.WeaponShown() then pcall(B.Refresh) end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons",
        label = "Show weapon enchants in that list (stones, oils, poisons)",
        note = "(not checked in game yet)",
        tip = "Sharpening and weighting stones, oils, poisons and weapon imbues are not buffs the game lists, so they get their own rows in the buff list: the time left, and the charges when there are some. Not checked in game yet.",
        synonyms = { "whetstone", "sharpening stone", "weightstone", "poison", "oil", "imbue", "weapon buff", "weapon enchant" },
        get = function() return B.WeaponShown() end,
        set = function(on)
            ns.db.screen = ns.db.screen or {}
            ns.db.screen.buffStripWeapon = on and true or false
            B.Refresh()
        end,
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
    ns:Print(string.format("your buffs list: %s. /flow buffs on, off, reset (move it in Flow Edit Mode)", B.Shown() and "on" or "off"))
end

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua). The same saved switch as Flow Settings and /flow buffs.
ns:Register("menuWindow", "buffs", { label = "Buffs", title = "Flow Buffs", kind = "bar", order = 40,
    tip = "Your buffs in a row of Flow's own, with the time left. Off unless you tick it.",
    get = function() return B.Shown() end, set = function(on) B.Set(on) end })
