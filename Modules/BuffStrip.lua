-------------------------------------------------------------------------------
-- Flow - BuffStrip.lua
-- "Flow Buffs" (ported from Z-Flow's UI/BuffStrip.lua): the buffs on you with
-- the time left, under your player frame. No frame, no header: as a list, each
-- row is the buff's icon, its name, the time at its right, and a thin bar
-- under it that drains as the time runs down; as icons, the icon with the
-- time under it. A buff with no end stands faded with "on". In which order:
-- BuffOrder.lua. At most the number you chose, then "+N more".
--
-- (26.52.1) "It would be nice to RMB on the buff bar for its options, and I should be able to select how many
-- buffs I want etc, maybe even adjust width?" Right-click a buff: how many, a list or icons, icons per row, the
-- list's width, the icon size, which way it grows, debuffs (where, how big, how many), the order, Flow HUD, Flow Edit Mode. Its tab of Flow HUD
-- draws the same list (B.MenuRows). Plain frames, so every change
-- shows at once, in a fight too.
--
-- (26.52.107) "Collapse always-on buffs" (off at first): "aquatic form, find herbs, poised, these kinds of things that are just on,
-- to show as just regular icons underneath at the very bottom of the bar, and then the ones that have the actual timers
-- are above that". What's always on is what the game says has no time (row.always, A.AlwaysOn in Compat.lua), never a
-- list of names; one Flow can't tell about keeps its row, and so does a debuff. B.Arrange says what stands where.
--
-- (26.52.111) "They're left aligned, but they're also bottom aligned. I think we should do center, top to bottom in the
-- middle, but then keep it left aligned, or let the user pick all those things." A list row keeps 7 empty units under
-- its bar (the room to the next row), so with B.ALWAYS_GAP the icons had 11 over them and none under. That room is
-- their band now: "Icons up and down" says where in it they stand (the middle as it comes: as much above as under), and
-- "Icons across" where a line that isn't full stands in the bar's width (any line: the collapsed icons, icons in
-- rows, a list side by side). Neither moves the rows, and which way the bar fills stays "Grow".
-- What you see of the bar is strip.FlowBox (B.Box): its move handle and the alignment lines go by it.
--
-- (26.53.247) "I almost want my debuffs to appear to the right of my buffs, and I want them to be a bigger icon." Debuffs have a size and a look
-- of their own (o.dsize, o.dstyle), and may stand beside your buffs (o.side): level with the end that's fixed, growing the same way, neither
-- pushing the other. Which cells: B.DebuffOpts. At the edge of the screen they go to the other side (B.Swing, by Ties.lua's rule).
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
B.BESIDE = 8         -- the same, with the debuffs beside them
B.FADE = 0.15        -- seconds: one that comes is there
B.ALWAYS_GAP = 4     -- between the collapsed always-on icons and what's over them
B.TIGHT = 2          -- the least room over them, at the top of their band
B.MORE_H = 13        -- the "+N more" line
B.ON = "on"
B.HERE = "Your buffs show here"   -- the one row in edit mode with no buff on you, so it can be moved
B.HARM_HERE = "Your debuffs show here"   -- the same where they stand beside your buffs
B.MENU_HINT = "Right-click: Flow Buffs' options"

-- (26.52.1) The choices. A count of 0 is "all".
B.COUNTS = { 4, 8, 12, 16, 20, 32, 0 }
B.PER_ROW = { 4, 6, 8, 10, 12, 16 }
B.WIDTHS = { { 160, "Narrow" }, { 220, "Normal" }, { 300, "Wide" } }
B.SIZES = { 16, 20, 24, 32, 40 }
B.STYLES = { { "list", "List", "A list: each buff's icon, name, time left and a bar that drains." },
             { "icons", "Icons", "Icons in rows, the time left under each: Icons per row says how wide." } }
B.DEBUFF_MODES = { { "off", "Off", "None in Flow Buffs." }, { "with", "With your buffs", "Mixed in with your buffs, in their size, with a red edge." }, { "apart", "After them", "After your buffs: they move as your buffs come and go." },
                   { "right", "At the right", "Beside your buffs: neither moves the other. At the left where the screen ends." }, { "left", "At the left", "Beside your buffs: neither moves the other. At the right where the screen ends." } }
B.DEBUFF_SIZES = { 16, 20, 24, 30, 36, 48, 60 }
B.DEBUFF_STYLES = { { "list", "List", "Icon, name, time left and a bar." }, { "icons", "Icons", "Icons only, the time left under each." } }
B.DEBUFF_COUNTS = { 4, 8, 16, 0 }
B.DEFAULTS = { style = "list", count = B.MAX, perRow = 8, width = B.WIDTH, size = B.ROW,
               debuffs = "off", debuffCount = 8, debuffSize = 0, debuffStyle = "auto", order = "still", collapse = false, across = "auto", updown = "middle" }
-- (26.52.111) Where the icons stand. Across, "auto" (nothing picked) is the side the bar fills from: right when it grows left.
B.ACROSS = { { "left", "Left" }, { "center", "Center" }, { "right", "Right" } }
B.UPDOWN = { { "top", "Top" }, { "middle", "Middle" }, { "bottom", "Bottom" } }

local HUGE = math.huge
local function finite(v) return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE end

function B.Shown() return (ns.db and ns.db.screen and ns.db.screen.buffStrip == true) or false end
-- (26.53.207) What else goes by it: does it stand (on, and not fallen back to the game's), and does it list your debuffs?
function B.Stands() return B.Shown() and not ns.fallBack.IsDown("buffs") end
function B.ShowsDebuffs() return B.Stands() and B.Opt("debuffs") ~= "off" end
-- Either of them changed: your own frame's debuffs (Frames/Choices.lua) and the game's buffs and debuffs follow (Frames/Hide.lua).
function B.Told()
    ns.ties.Later()
    if ns.frameChoices.elsewhere == nil then ns.frameChoices.Changed("player") end     -- (a self-test leaves your frames be)
    ns.frameHide.Buffs()
end
-- An error that stays: the game's own buffs and debuffs are back.
ns:Register("fallBack", "buffs", { name = B.NAME, many = ns.fallBack.LONG, stands = function() return B.Shown() end,
    back = { { "the game's own buffs", function() B.Told() end, fight = true }, { "Flow's away", function() B.Stop() end, fight = true } } })
-- Weapon enchants: in the list once ticked, and from the start while the game's own buffs, which have them, are hidden (26.53.207).
B.MAIN, B.OFF = "Main hand weapon enchant", "Off hand weapon enchant"   -- (while the game doesn't say what it is)
B.MAIN_SLOT, B.OFF_SLOT = 16, 17
B.HAND = { [16] = "On your main hand weapon", [17] = "On your off hand weapon" }
B.NAME_AGAIN = 5     -- seconds between tries to read what's on a weapon, and how far its end may drift and still be the same one
function B.WeaponShown()
    local own = ns.db and ns.db.screen and ns.db.screen.buffStripWeapon
    if own ~= nil then return own == true end
    return B.Shown() and not ns.frameHide.still and ns.frameHide.On("buffs")
end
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
local RANGES = { count = { 0, 40 }, perRow = { 1, 40 }, width = { 100, 600 }, size = { 10, 64 }, debuffCount = { 0, 40 }, debuffSize = { 10, 64 } }
local WORDS = { style = { list = true, icons = true }, debuffs = { off = true, with = true, apart = true, right = true, left = true },
    debuffStyle = { list = true, icons = true }, order = { still = true, soonest = true, game = true },
    across = { auto = true, left = true, center = true, right = true }, updown = { top = true, middle = true, bottom = true } }
-- Pure: is v a value option `key` can take?
function B.Valid(key, v)
    local r = RANGES[key]
    if r then return finite(v) and v == math.floor(v) and v >= r[1] and v <= r[2] end
    if WORDS[key] then return WORDS[key][v] == true end
    if key == "collapse" then return type(v) == "boolean" end
    return false
end
function B.Opt(key)
    local l = ns.db and ns.db.screen and ns.db.screen.buffStripLook
    local v
    if type(l) == "table" then v = l[key] end
    if v ~= nil and B.Valid(key, v) then return v end
    -- (Until 26.53.247 it was a tick, "Sort by time left": who had it unticked keeps the game's order.)
    if key == "order" and type(l) == "table" and l.sortTime == false then return "game" end
    return B.DEFAULTS[key]
end
-- Changes one option and shows it at once. -> false for an option or value Flow doesn't know.
function B.SetOpt(key, v)
    if B.DEFAULTS[key] == nil or not B.Valid(key, v) then return false end
    ns.db.screen = ns.db.screen or {}
    if type(ns.db.screen.buffStripLook) ~= "table" then ns.db.screen.buffStripLook = {} end
    ns.db.screen.buffStripLook[key] = v
    if key == "debuffs" then B.swung = nil end      -- (where you put them is where they belong)
    B.Refresh()
    if key == "debuffs" then B.Told() end
    ns.ties.Later()
    ns.editPanes.Again("buffs")
    return true
end
-- Pure: which side a line that isn't full keeps to: picked, else the side the bar fills from.
function B.AcrossOf(picked, dir)
    if picked == "left" or picked == "center" or picked == "right" then return picked end
    return dir == "left" and "right" or "left"
end
function B.Across() return B.AcrossOf(B.Opt("across"), B.Grow()) end
-- How many buffs (and debuffs shown apart) at most: math.huge for "all".
local function cap(v) return (v == 0) and HUGE or v end
function B.Count() return cap(B.Opt("count")) end
function B.DebuffCount() return cap(B.Opt("debuffCount")) end
-- (26.53.247) Debuffs' own size and look: as you chose, else half as big again as your buffs', and icons only beside them.
function B.DebuffSize()
    local v = B.Opt("debuffSize")
    return v > 0 and v or math.floor(B.Opt("size") * 1.5 + 0.5)
end
function B.DebuffStyle()
    local v, mode = B.Opt("debuffStyle"), B.Opt("debuffs")
    if v ~= "auto" then return v end
    return (mode == "right" or mode == "left") and "icons" or B.Opt("style")
end
-- The side of your buffs they stand at now; nil: not beside them. (Flow Buffs hung at a frame's side goes to the other one whole.)
function B.Side()
    local side = B.Opt("debuffs")
    local other = ns.ties.OTHER[side]
    if not other then return nil end
    if not B.swung then return side end
    local tie = ns.ties.Held("buffs")
    return tie and ns.ties.OTHER[tie.side] and side or other
end
ns:Register("testAside", "Flow Buffs' debuffs", { of = function() return B end, none = { "swung" } })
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
-- way: O.WAYS (BuffOrder.lua); nil: the one you chose.
function B.Sort(rows, way) return ns.buffOrder.Sort(rows, way or B.Opt("order")) end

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
-- One cell's width and height and the gaps between cells. style "list" | "icons" | "plain"; size: the icon's; width: a list row's.
function B.Cell(style, size, width)
    if style == "icons" then return size, size + B.UNDER, B.ICON_GAP, 2 end
    if style == "plain" then return size, size, B.ICON_GAP, B.ICON_GAP end   -- (a collapsed always-on buff: no words)
    return width, size + B.BAR, B.SIDE_GAP, 0
end
-- How many cells stand side by side: a list growing up or down is one column; else `perRow`.
function B.Cols(style, dir, perRow)
    if style == "list" and (dir == "up" or dir == "down") then return 1 end
    return math.max(1, math.floor(tonumber(perRow) or 1))
end
-- Where n cells hang. o = { style, dir, perRow, size, width, from, across, room }: `from`, room already used along the
-- way it grows (the debuffs shown apart start after the buffs). Left fills right to left, the rest left to right;
-- up stacks the lines upward, the rest downward. across: where a line that isn't full stands in the width (room, else
-- one full line of its own); nil: from the side it fills from.
-- side, out: beside your buffs, that far out from the strip's own corner, filling away from them.
-- -> { point, cols, cellW, cellH, w, h, lineW, from, at = { { x, y }, ... } }: every cell hangs by `point` from the
-- strip's same corner at x, y; w and h cover the n cells (h without `from`); lineW is one full line.
function B.Layout(n, o)
    local dir = o.dir
    local cw, ch, gx, gy = B.Cell(o.style, o.size, o.width)
    local cols = B.Cols(o.style, dir, o.perRow)
    local hs = (o.side or dir) == "left" and -1 or 1
    local vs = (dir == "up") and 1 or -1
    local from, beyond = o.from or 0, o.out or 0
    local out = { point = (vs > 0 and "BOTTOM" or "TOP") .. (hs < 0 and "RIGHT" or "LEFT"),
        cols = cols, cellW = cw, cellH = ch, from = from, at = {},
        x = hs * beyond, y = vs * from, blank = B.Blank(o.style), style = o.style, size = o.size, width = o.width }   -- (x, y: where the first line starts)
    n = finite(n) and math.max(0, math.floor(n)) or 0
    local room = o.room or (cols * (cw + gx) - gx)
    for i = 1, n do
        local col, line = (i - 1) % cols, math.floor((i - 1) / cols)
        local shift = 0
        if o.across then
            local free = math.max(0, room - (math.min(cols, n - line * cols) * (cw + gx) - gx))
            shift = ns.AlignShift(o.across, free)
            if hs < 0 then shift = free - shift end   -- (counted from the right edge)
        end
        out.at[i] = { hs * (beyond + shift + col * (cw + gx)), vs * (from + line * (ch + gy)) }
    end
    local lines = math.ceil(n / cols)
    out.w = (n > 0) and (math.min(n, cols) * (cw + gx) - gx) or 0
    out.h = (lines > 0) and (lines * (ch + gy) - gy) or 0
    out.lineW = cols * (cw + gx) - gx
    return out
end
-- Pure: buffs in order -> those that keep a row, and the always-on ones that become icons, each in the order given.
-- Into the lists handed in (no new tables each read).
function B.Split(list, timed, always)
    for i = #timed, 1, -1 do timed[i] = nil end
    for i = #always, 1, -1 do always[i] = nil end
    for _, r in ipairs(list or {}) do
        local to = (r.always == true and not r.harm) and always or timed
        to[#to + 1] = r
    end
    return timed, always
end
-- Pure: where n collapsed icons stand: side by side from the bar's own corner, a new line when one is as wide as the bar
-- (lineW). o: B.Layout's; from: the room used above them. As B.Layout's answer.
function B.AlwaysLayout(n, o, lineW, from)
    local step = o.size + B.ICON_GAP
    local fits = math.max(1, math.floor((lineW + B.ICON_GAP) / step))
    return B.Layout(n, { style = "plain", dir = o.dir, perRow = fits, size = o.size, width = o.width, from = from, across = o.across, room = lineW })
end
-- Pure (26.52.111): the empty room at the bottom of a cell, under what's drawn (a list row's bar, an icon's time).
function B.Blank(style) return style == "list" and B.BAR + 1 or (style == "icons" and 1 or 0) end
-- Pure (26.52.111): how far over the bottom of their band the collapsed icons stand. slack: the band's room beyond them.
function B.BandShift(updown, slack)
    if updown == "top" then return math.max(0, slack - B.TIGHT) end
    return ns.AlignShift(updown, slack)
end
-- Pure (26.53.247): how the debuffs that aren't among your buffs are laid out. lineW: one line of your buffs; from: where they'd start after
-- them. Beside them they start level with what's drawn at the fixed end, whatever your buffs do. Of another size or look than your buffs, as
-- many stand on a line as your buffs are wide.
function B.DebuffOpts(o, lineW, from)
    local style, size, upright = o.dstyle or o.style, o.dsize or o.size, o.dir == "up" or o.dir == "down"
    local d = { style = style, dir = o.dir, perRow = o.perRow, size = size, width = o.width }
    if o.side then
        d.side, d.out = o.side, lineW + B.BESIDE
        d.from = o.dir == "up" and math.max(0, (o.collapse and 0 or B.Blank(o.style)) - B.Blank(style)) or 0
        if o.style == "list" and upright then d.perRow = 1 end      -- (one column, as your buffs are)
        return d
    end
    d.from, d.across = from, o.across
    if style ~= o.style or size ~= o.size then
        local cw, _, gx = B.Cell(style, size, o.width)
        d.perRow, d.room = math.max(1, math.floor((lineW + gx) / (cw + gx))), lineW
    end
    return d
end
-- Pure: the whole bar. nb buffs with a row, nd debuffs apart, na collapsed icons. The icons stand under the rest on the
-- screen whichever way the bar grows: growing up they come first, at its corner, and the rest over them; else they come last.
-- o.updown (26.52.111): where in their band they stand, from what's drawn over them to the bar's end; the rows and the
-- room taken are the same for all three. (Growing down with nothing over them there's no band: they stand at the top.)
-- -> { buffs, debuffs, always (B.Layout's answers), used = the room taken along the way it grows, under = the room under
--      the icons in their band }
function B.Arrange(nb, nd, na, o)
    local function part(n, from)
        return B.Layout(n, { style = o.style, dir = o.dir, perRow = o.perRow, size = o.size, width = o.width, from = from, across = o.across })
    end
    local lineW = part(0, 0).lineW
    local shift = na > 0 and B.BandShift(o.updown, B.Blank(o.style) + B.ALWAYS_GAP) or 0
    local out, at = { under = shift }, 0   -- (at: the room taken so far)
    local function took(lay, from) if lay.h > 0 then at = from + lay.h end return lay end
    local function after(gap) return at > 0 and at + gap or 0 end
    if o.dir == "up" then out.always = took(B.AlwaysLayout(na, o, lineW, shift), 0) end
    local from = after(B.ALWAYS_GAP)
    out.buffs = took(part(nb, from), from)
    from = after(nb > 0 and B.APART or B.ALWAYS_GAP)
    out.debuffs = B.Layout(nd, B.DebuffOpts(o, lineW, from))
    if not o.side then took(out.debuffs, from) end
    if not out.always then
        from = after(B.ALWAYS_GAP)
        if from == 0 then out.under = 0 end
        out.always = took(B.AlwaysLayout(na, o, lineW, from - out.under), from)
    end
    out.used = at
    return out
end
-- Pure (26.52.111): the box over all that shows of the bar. arr: B.Arrange's answer; o: its layout options; more: the
-- "+N more" line stands. The empty room under the last row isn't in it, the icons' own band is.
-- -> { l, r = from the strip's left edge, lo, hi = from its corner the way it grows, under = the empty room at its
--      bottom edge }; nil with nothing shown
function B.Box(arr, o, more)
    local w, up = arr.buffs.lineW, o.dir == "up"
    local box
    local function add(lay, lo, hi)
        if #lay.at == 0 then return end
        box = box or { l = math.huge, r = -math.huge, lo = math.huge, hi = -math.huge }
        for _, at in ipairs(lay.at) do
            local x = lay.point:find("RIGHT", 1, true) and w + at[1] - lay.cellW or at[1]
            box.l, box.r = math.min(box.l, x), math.max(box.r, x + lay.cellW)
        end
        box.lo, box.hi = math.min(box.lo, lo), math.max(box.hi, hi)
    end
    for _, lay in ipairs({ arr.buffs, arr.debuffs }) do
        add(lay, lay.from + (up and lay.blank or 0), lay.from + lay.h - (up and 0 or lay.blank))
    end
    local a = arr.always
    add(a, up and 0 or a.from, a.from + a.h + (up and 0 or arr.under))
    if not box then return nil end
    box.under = #a.at > 0 and arr.under or 0
    if not up and box.hi > a.from + a.h + arr.under then box.under = 0 end      -- (debuffs beside them reach further down)
    if more then
        box.hi = math.max(box.hi, arr.used + B.MORE_H)
        if not up then box.under = 0 end
    end
    return box
end
-- (26.53.211) How far it reaches out of the strip at its fullest, for what's locked to it or what it's locked to (Ties.lua): every row it may
-- show as you chose. "All" of them counts as B.MANY. -> left, right, up, down
B.MANY = 16
B.MANY_BESIDE = 8        -- ("all" of the debuffs beside your buffs)
-- The bar at its fullest. -> B.Arrange's answer
function B.Full(o)
    local mode = B.Opt("debuffs")
    local d = mode ~= "off" and math.min(B.DebuffCount(), B.DebuffCount() == HUGE and o.side and B.MANY_BESIDE or B.MANY) or 0
    local nb = math.min(B.Count(), B.MANY) + (mode == "with" and d or 0)
    return B.Arrange(nb, mode ~= "with" and d or 0, B.Opt("collapse") and B.Cols(o.style, o.dir, o.perRow) or 0, o)
end
function B.Room()
    local o = B.LayoutOpts()
    local arr = B.Full(o)
    local box = B.Box(arr, o, B.Count() < 40)
    local w, h = math.max(1, arr.buffs.lineW), math.max(1, arr.buffs.cellH)
    if not box then return 0, 0, 0, 0 end
    if o.dir == "up" then return -box.l, box.r - w, box.hi - h, -box.lo end
    return -box.l, box.r - w, -box.lo, box.hi - h
end
-- (26.53.247) Ties.lua asks, once it knows where the strip is going to be: do the debuffs beside your buffs go to the other side there?
-- d: its box, with all its room (T.Box). -> did that change
function B.Swing(f, d)
    local T, side = ns.ties, B.Opt("debuffs")
    local was, now = B.swung or false, false
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local l, r = B.Room()
    local left, right = d.l + l * k, d.r - r * k             -- (your buffs' own edges)
    if T.OTHER[side] then
        local o = B.LayoutOpts()
        local wide = (B.BESIDE + B.Full(o).debuffs.w) * k
        local atLeft, atRight = left - wide, (UIParent:GetWidth() or 0) - right - wide
        if side == "right" then now = T.Swings(atRight, atLeft, was) else now = T.Swings(atLeft, atRight, was) end
    end
    if now == was then return false end
    if T.Fight() then T.pending = true return false end
    B.swung = now or nil
    l, r = B.Room()
    d.l, d.r = left - l * k, right + r * k
    ns.fallBack.Run("buffs", B.Refresh)
    return true
end
-- The layout options as they stand.
function B.LayoutOpts()
    local own = B.Opt("debuffs") ~= "with" or nil        -- (among your buffs they look as those do)
    return { order = B.Opt("order"), collapse = B.Opt("collapse"), side = B.Side(), dstyle = own and B.DebuffStyle(), dsize = own and B.DebuffSize(),
        style = B.Opt("style"), dir = B.Grow(), perRow = B.Opt("perRow"), size = B.Opt("size"), width = B.Opt("width"),
        across = B.Across(), updown = B.Opt("updown") }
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
local timed, always = {}, {}   -- your buffs in two while the always-on ones are collapsed (B.Split)
local peaks = {}
local marks, dmarks, wmarks = ns.buffOrder.New(), ns.buffOrder.New(), ns.buffOrder.New()   -- which came first, and how long each lasts
local docked = false     -- put under the player frame (or where you left it)

-- What a row shows, for its tooltip (AuraTip.lua, 26.52.18: the game's own words for the buff, then where the
-- options are). The row edit mode puts up with no buff on you says only what it is.
function B.AuraOf(f)
    local r = f.row
    if not r or r.here then return { name = B.NAME, plain = true, hint = B.MENU_HINT } end
    if r.slot then   -- (a weapon enchant is no aura: the weapon's own tooltip says what's on it)
        return { unit = "player", slot = r.slot, name = r.name, at = r.at, view = B.NAME .. " (" .. B.Opt("style") .. ")", hint = B.MENU_HINT,
            says = { B.HAND[r.slot], r.count and string.format("%d charge%s", r.count, r.count == 1 and "" or "s") or nil } }
    end
    return { unit = "player", name = r.name, harm = r.harm, inst = r.inst, spell = r.spell, at = r.at,
        view = B.NAME .. " (" .. B.Opt("style") .. ")", hint = B.MENU_HINT }
end

-- The parts of one row. bar: a status bar for it, where the game fills the row (BuffsFight.lua); else a picture whose length Flow sets.
function B.Parts(f, bar)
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
    f.bar = bar or f:CreateTexture(nil, "ARTWORK")
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0)
    f.bar:SetPoint("BOTTOMLEFT", f.barBg, "BOTTOMLEFT", 0, 0)
    if bar then bar:SetPoint("RIGHT", f.barBg, "RIGHT", 0, 0) end
end
local function face(i)
    local f = faces[i]
    if f then return f end
    f = CreateFrame("Frame", nil, strip)
    B.Parts(f)
    -- (26.52.1) A buff takes the mouse: its tooltip, and the right-click for Flow Buffs' options.
    f:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then B.OpenMenu() end end)
    ns.auraTip.Attach(f, B.AuraOf, { clicks = true })
    faces[i] = f
    return f
end
-- (Tests) a buff's frame on screen.
function B.Face(i) return faces[i] end

-- (26.53.247) The time under an icon: its letters by the icon's size, and never wider than the icon and the gap beside it. The game writes some
-- of these itself (BuffsFight.lua), in words of its own.
function B.UnderLetters(size) return size >= 30 and 11 or math.max(6, math.min(10, math.floor(size / 2))) end
local function letters(f, size)
    f.under:SetWidth(size + B.ICON_GAP - 1)
    f.under:SetWordWrap(false)
    local file, _, flags = GameFontHighlightSmall:GetFont()
    if file then f.under:SetFont(file, B.UnderLetters(size), flags) end
end
-- A face's parts for the look: laid out again only when the look changed.
local function shape(f, style, size, width)
    local key = style .. ":" .. size .. ":" .. width
    if f.shapeKey == key then return end
    f.shapeKey = key
    f.icon:ClearAllPoints(); f.name:ClearAllPoints(); f.right:ClearAllPoints()
    f.under:ClearAllPoints(); f.barBg:ClearAllPoints()
    if style == "plain" then
        f:SetSize(size, size)
        f.icon:SetSize(size, size)
        f.icon:SetPoint("CENTER", f, "CENTER", 0, 0)
        f.name:Hide(); f.right:Hide(); f.under:Hide()
        f.barBg:Hide(); f.bar:Hide()
        return
    end
    if style == "icons" then
        f:SetSize(size, size + B.UNDER)
        f.icon:SetSize(size, size)
        f.icon:SetPoint("TOP", f, "TOP", 0, 0)
        f.under:SetPoint("TOP", f.icon, "BOTTOM", 0, -1)
        letters(f, size)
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

B.Shape = shape
function B.Scale() return ns.ClampScale(place().scale or 1) end

-- One that has just come fades in where it stands; what's there already never moves for it, and what goes is gone.
function B.FadeIn(f)
    local g = f.fadeIn
    if not g then
        g = f:CreateAnimationGroup()
        g.alpha = g:CreateAnimation("Alpha")
        g.alpha:SetFromAlpha(0)
        g.alpha:SetDuration(B.FADE)
        f.fadeIn = g
    end
    g:Stop()
    g.alpha:SetToAlpha(f:GetAlpha())
    g:Play()
end
-- One buff (r), or the edit mode row (r nil, which says `here`).
local function paint(f, r, style, size, width, now, here)
    f.row = r
    f.icon:SetTexture((r and r.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.edge:SetShown((r and r.harm) and true or false)
    local left = r and B.Left(r, now)
    if style == "plain" then f:SetAlpha(1) return end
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
        local full = r.full or peaks[r.key or r.name]   -- (full: a sample's own, RowPages.lua)
        full = (finite(full) and full > 0) and full or left
        local share = (full > 0) and math.max(0, math.min(1, left / full)) or 0
        local c = r.harm and { 0.85, 0.15, 0.15 } or ns.theme.user
        ns.bars.Fill(f.bar, c[1], c[2], c[3], 0.9, "buffs")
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
    ns.ties.Later()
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
    ns.ties.Later()
    ns.editPanes.Again("buffs")
    return true
end

-- The strip is one full line in size (one row of a list growing up or down), whatever it lists: the rows hang
-- from it, so its place doesn't change with how many buffs are on you. What you see of it is its box (B.FitBox).
local function fit(lay)
    local w, h = math.max(1, lay.lineW), math.max(1, lay.cellH)
    if strip.w == w and strip.h == h then return end
    strip.w, strip.h = w, h
    strip:SetSize(w, h)
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end

-- (26.52.111) The box over all that shows (B.Box), for its move handle and the alignment lines; the strip itself, and
-- so its saved place, stays as it is.
function B.FitBox(lay, o, more)
    local b, x = B.Box(lay, o, more), strip.FlowBox
    if not b or (x.l == b.l and x.r == b.r and x.lo == b.lo and x.hi == b.hi and x.dir == o.dir) then
        if b then strip.FlowPad.b = b.under end
        return b
    end
    x.l, x.r, x.lo, x.hi, x.dir = b.l, b.r, b.lo, b.hi, o.dir
    strip.FlowPad.b = b.under
    x:ClearAllPoints()
    x:SetSize(b.r - b.l, b.hi - b.lo)
    if o.dir == "up" then x:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", b.l, b.lo)
    else x:SetPoint("TOPLEFT", strip, "TOPLEFT", b.l, -b.lo) end
    return b
end

-- Where your debuffs start, for the game's own list of them in a fight (BuffsFight.lua): after everything else that's listed.
-- nb, na: your buffs with a row and the collapsed ones; more: the "+N more" line stands.
local function follow(nb, na, o, more)
    if ns.buffsFight.Fight() then return end
    local arr = B.Arrange(nb, 0, na, o)
    local used = arr.used + (more and B.MORE_H or 0)
    ns.buffsFight.Follow(strip, B.Layout(0, B.DebuffOpts(o, arr.buffs.lineW, used > 0 and used + B.APART or 0)), o)
end

-- (26.53.247) In Flow Edit Mode, with the debuffs beside your buffs: the room each of the two takes at its fullest, with its name. Pure: where.
-- -> { { name, box (as B.Box) }, { name, box } }
function B.Zones(arr, o)
    local none = B.Layout(0, o)
    return { { "Buffs", B.Box({ buffs = arr.buffs, debuffs = none, always = arr.always, under = arr.under, used = arr.used }, o) },
        { "Debuffs", B.Box({ buffs = B.Layout(0, o), debuffs = arr.debuffs, always = none, under = 0, used = 0 }, o) } }
end
local function zones(on, o)
    if not on then
        for _, z in ipairs(strip.zones or {}) do z:Hide(); z.name:Hide() end
        return
    end
    strip.zones = strip.zones or {}
    local up = o.dir == "up"
    for i, zone in ipairs(B.Zones(B.Full(o), o)) do
        local z, b = strip.zones[i], zone[2]
        if not z then
            z = strip:CreateTexture(nil, "BACKGROUND")
            z:SetColorTexture(1, 1, 1, 0.06)
            z.name = strip:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            strip.zones[i] = z
        end
        z.name:SetText(zone[1])
        z:ClearAllPoints(); z.name:ClearAllPoints()
        z:SetShown(b ~= nil); z.name:SetShown(b ~= nil)
        if b then
            z:SetSize(b.r - b.l, b.hi - b.lo)
            if up then
                z:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", b.l, b.lo)
                z.name:SetPoint("BOTTOMLEFT", z, "TOPLEFT", 1, 2)
            else
                z:SetPoint("TOPLEFT", strip, "TOPLEFT", b.l, -b.lo)
                z.name:SetPoint("TOPLEFT", z, "BOTTOMLEFT", 1, -2)
            end
        end
    end
end

B.NO_HARM = { { name = B.HARM_HERE, at = HUGE, harm = true, here = true } }
-- One read, one paint. Hidden when off or with nothing to list.
function B.Refresh()
    if not strip then return end
    if not B.Stands() then show(false); ns.buffsFight.See(false) return end
    local now = GetTime()
    local read = ns.api.Buffs and ns.api.Buffs("player", spare) or nil
    local old = rows
    rows = B.Latest(old, read, now)
    if read then spare = old end
    local mode, told, dfresh, wfresh = B.Opt("debuffs"), true, false, false
    if mode ~= "off" then
        local dread = ns.api.Debuffs and ns.api.Debuffs("player", dspare) or nil
        local dold = drows
        drows = B.Latest(dold, dread, now)
        if dread then dspare = dold end
        dfresh = dread ~= nil
        told = dread ~= nil or not ns.buffsFight.Ready()
    else
        drows = nil
    end
    -- (26.53.207: the game won't say, so it shows them itself, all of them.)
    ns.buffsFight.See(not told)
    local harm = told and drows or nil
    for i = #all, 1, -1 do all[i] = nil end
    for _, r in ipairs(rows or {}) do all[#all + 1] = r end
    if B.WeaponShown() then weapons, wfresh = B.Latest(weapons, B.WeaponRows(now), now) else weapons = nil end
    if weapons then
        for i = #mine, 1, -1 do mine[i] = nil end
        for _, r in ipairs(rows or {}) do mine[#mine + 1] = r end
        for _, r in ipairs(weapons) do mine[#mine + 1] = r; all[#all + 1] = r end
    end
    for _, r in ipairs(harm or {}) do all[#all + 1] = r end
    B.Peaks(peaks, all, now)
    -- (Only what the game has just told: rows kept from before know their places.)
    local O, order = ns.buffOrder, B.Opt("order")
    if read then O.Mark(marks, rows, peaks) end
    if dfresh then O.Mark(dmarks, drows, peaks) end
    if wfresh and weapons then O.Mark(wmarks, weapons, peaks) end
    local buffs, debuffs = weapons and mine or rows, nil
    local own = buffs and #buffs or 0
    if mode == "with" then buffs = all elseif mode ~= "off" then debuffs = harm end
    if buffs then B.Sort(buffs, order) end
    if debuffs then B.Sort(debuffs, order) end
    local icons
    if B.Opt("collapse") then buffs, icons = B.Split(buffs, timed, always) end
    local nb, nd = (buffs and #buffs or 0) + (icons and #icons or 0), debuffs and #debuffs or 0
    local editing = (ns.ButtonsEditing and ns.ButtonsEditing()) and true or false
    local o = B.LayoutOpts()
    if mode ~= "off" then
        local na = icons and #icons or 0
        local n, over = B.Cap(own)
        na = icons and math.max(0, n - (own - na)) or 0
        follow(n - na, na, o, over > 0)
    end
    if nb + nd == 0 and not editing then show(false) return end
    if editing and o.side and told and nd == 0 then debuffs = B.NO_HARM end
    zones(editing and o.side, o)
    local lay, more = B.Stand(strip, buffs, debuffs, icons, o, now)
    fit(lay.buffs)
    B.dir = o.dir
    B.FitBox(lay, o, more > 0)
    if not docked then B.Place() end
    show(true)
end

-- The rows put where they stand, on the strip or on a sample of it (RowPages.lua). host: a frame with faces, Face(i) -> the i-th row's
-- frame, more (the line "+2 more") and, for the strip, Changed(face): another buff may stand in it now. With nothing to list: the row for
-- Flow Edit Mode. -> B.Arrange's answer, how many didn't fit what you chose
function B.Stand(host, buffs, debuffs, icons, o, now)
    local nb, nd = (buffs and #buffs or 0) + (icons and #icons or 0), debuffs and #debuffs or 0
    local style, sz, width = o.style, o.size, o.width
    local shownB, moreB = B.Cap(nb)
    local shownD, moreD = 0, 0
    if debuffs then shownD, moreD = B.Cap(nd, B.DebuffCount()) end
    local empty = nb == 0 and (nd == 0 or debuffs[1].here)
    -- (Collapsed: "How many buffs" counts rows and icons together, the ones with a timer first.)
    local shownA = icons and math.max(0, shownB - #buffs) or 0
    shownB = shownB - shownA
    local skipB, skipD = ns.buffOrder.Skip(buffs and #buffs or 0, shownB, o.order), ns.buffOrder.Skip(nd, shownD, o.order)
    local lay = B.Arrange(empty and 1 or shownB, shownD, shownA, o)
    local function put(i, r, at, point, look, size)
        local f = host.Face(i)
        look, size = look or style, size or sz
        shape(f, look, size, width)
        paint(f, r, look, size, width, now, B.HERE)
        f:ClearAllPoints()
        f:SetPoint(point, host, point, at[1], at[2])
        f:Show()
        if r and r.new then r.new = nil; B.FadeIn(f) end
        if host.Changed then host.Changed(f) end   -- (you may be pointing at it, and another buff stands in it now)
    end
    local point = lay.buffs.point
    if empty then
        put(1, nil, lay.buffs.at[1], point)
    else
        for i = 1, shownB do put(i, buffs[skipB + i], lay.buffs.at[i], point) end
    end
    local n = empty and 1 or shownB
    for i = 1, shownD do put(n + i, debuffs[skipD + i], lay.debuffs.at[i], lay.debuffs.point, lay.debuffs.style, lay.debuffs.size) end
    n = n + shownD
    for i = 1, shownA do put(n + i, icons[i], lay.always.at[i], point, "plain") end
    n = n + shownA
    for i = n + 1, #host.faces do
        host.faces[i]:Hide()
        if host.Changed then host.Changed(host.faces[i]) end
    end
    local more = moreB + moreD
    if more > 0 then
        local hs = (point:find("RIGHT", 1, true)) and -1 or 1
        local vs = (point:find("BOTTOM", 1, true)) and 1 or -1
        host.more:ClearAllPoints()
        host.more:SetPoint(point, host, point, hs * 2, vs * (lay.used + 1))   -- (after all of it, the way it grows)
        host.more:SetText(B.MoreText(more))
        host.more:Show()
    else
        host.more:Hide()
    end
    return lay, more
end

-- The frame and its timer, made the first time the strip is on.
local function tick()
    ns.fallBack.Run("buffs", B.Refresh)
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
        strip.faces, strip.Face, strip.Changed = faces, face, ns.auraTip.Changed
        strip.FlowBox, strip.FlowPad = CreateFrame("Frame", nil, strip), {}
        strip.FlowBox:SetAllPoints(strip)   -- (until the first rows)
        strip.FlowRefit = function() if B.Grow() ~= B.dir then B.Refresh() end end
        strip:Hide()
        B.Place()
        if ns.Placed then ns.Placed(strip, B.Place) end
        if ns.MoveHandle then
            B.handle = ns:MoveHandle(strip, { name = "your buffs", save = place, edit = true, pane = "buffs",
                tie = { key = "buffs", name = B.NAME, room = B.Room, whole = true, swing = B.Swing, stands = B.Stands, placed = function() return place().point ~= nil end,
                    first = function() return ns.frameHide.On("units") end },      -- (else it's under the game's own player frame)
                menu = function() return B.OpenMenu() end,   -- (26.52.75: a right-click in Flow Edit Mode too)
                onDone = function() B.Refresh() end })   -- (0.35.1020: the default way it grows follows its half)
        end
        driver = CreateFrame("Frame")
    end
    ns.perf.SetOnUpdate(driver, tick, B.EVERY)
    ns.fallBack.Run("buffs", B.Refresh)
    B.Told()
end
function B.Stop()
    if not strip then return end
    ns.perf.SetOnUpdate(driver, nil)
    show(false)
    ns.buffsFight.See(false)
    B.Told()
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
-- Its right-click menu (26.52.1), the same rows on its tab of Flow HUD (RowPages.lua)
-------------------------------------------------------------------------------
-- One choice of a few (ns.menu.Radio).
local function radio(choice, text, isOn, set, tip) return ns.menu.Radio("buffs", choice, text, isOn, set, tip) end
local function optRadio(choice, key, value, text, tip)
    return function()
        return radio(choice, text, function() return B.Opt(key) == value end, function() B.SetOpt(key, value) end, tip)
    end
end
B.CHOICES = { count = "How many buffs", style = "Look", perRow = "Icons per row", width = "List width",
    size = "Icon size", grow = "Grow", across = "Icons across", updown = "Icons up and down", order = "Order", debuffs = "Debuffs", debuffSize = "Debuffs' size",
    debuffStyle = "Debuffs' look", debuffCount = "How many debuffs" }

-- The tick for the always-on ones: in the right-click menu, Flow Settings and Flow Edit Mode's options.
function B.CollapseRow()
    return { kind = "buffs", key = "collapse", text = "Collapse always-on buffs", stay = true,
        tip = "Buffs with no time to count (a form, Find Herbs, an aura) become plain icons side by side at the bottom, "
            .. "under the ones with a timer. Point at one for what it is. Debuffs keep their rows. Not checked in game yet.",
        checked = B.Opt("collapse"),
        refresh = function(it) it.checked = B.Opt("collapse") end,
        func = function() B.SetOpt("collapse", not B.Opt("collapse")) end }
end

-- (26.52.111) Where the icons stand: the two choices' rows, in the menu, Flow Settings and Flow Edit Mode's options.
B.ACROSS_TIP = "Where a line that isn't full stands in Flow Buffs' width: the collapsed always-on icons, or your buffs as icons. Which way it fills is Grow."
B.UPDOWN_TIP = "Collapsed always-on buffs: where they stand between the buffs with a timer and the end of the bar. Middle: as much room above them as under."
function B.AlignParts()
    local C, parts = B.CHOICES, {}
    parts[#parts + 1] = function() return { title = true, text = C.across } end
    for _, a in ipairs(B.ACROSS) do
        parts[#parts + 1] = function()
            return radio(C.across, a[2], function() return B.Across() == a[1] end, function() B.SetOpt("across", a[1]) end, B.ACROSS_TIP)
        end
    end
    parts[#parts + 1] = function() return { title = true, text = C.updown } end
    for _, u in ipairs(B.UPDOWN) do parts[#parts + 1] = optRadio(C.updown, "updown", u[1], u[2], B.UPDOWN_TIP) end
    return parts
end

-- For the diagnostics (with "--- aura tooltips"): what the game says is always on, and what has no end but no such
-- answer (it keeps its row).
function B.Lines()
    if not B.Shown() then return { "Flow Buffs: off" } end
    local fight = ns.buffsFight.Line()
    local n, on, unsure = 0, {}, {}
    for _, r in ipairs(rows or {}) do
        if r.always then on[#on + 1] = r.name
        elseif r.at == HUGE then unsure[#unsure + 1] = r.name
        else n = n + 1 end
    end
    local mode, side = B.Opt("debuffs"), B.Side()
    local harm = mode == "off" and "no debuffs" or mode == "with" and "debuffs among them" or string.format("debuffs %s%s, %s of %d", mode,
        side and side ~= mode and " (at the other side: no room)" or "", B.DebuffStyle(), B.DebuffSize())
    return { string.format("Flow Buffs: order %s, grows %s, %s; %s, icons %s and %s, collapse always-on buffs %s; %d with a timer; always on: %s; no end, but the game doesn't say it lasts for good: %s",
        B.Opt("order"), B.Grow(), harm, B.Opt("style"), B.Across(), B.Opt("updown"), B.Opt("collapse") and "ticked" or "not ticked", n,
        #on > 0 and table.concat(on, ", ") or "none", #unsure > 0 and table.concat(unsure, ", ") or "none"), fight }
end

-- The rows: each built on its own (ns.menu.SafeRows), so one that fails is left out and the menu still opens.
-- The first part (open in the menu) is the ticks and the ways to Flow HUD and Flow Edit Mode; each choice
-- after it pops out: the order, the debuffs, the size, the look and place (B.CARDS: the same four on the tab, each in a card). A row with
-- menuOnly isn't on the tab.
B.CARDS = { { key = "shows", title = B.NAME, col = 1 }, { key = "order", title = "Order", col = 1 }, { key = "debuffs", title = "Debuffs", col = 2 },
    { key = "size", title = "Size", col = 2 }, { key = "look", title = "Look and place", col = 1 } }
B.CARD_OF = { order = "order", debuffs = "debuffs", debuffSize = "debuffs", debuffStyle = "debuffs", debuffCount = "debuffs",
    count = "size", size = "size", width = "size", perRow = "size", style = "look", grow = "look", across = "look", updown = "look" }
-- The tab's lines (ns.editPanes.PaneRows), each told its card.
function B.Dealt(lines)
    for _, row in ipairs(lines) do
        row.card = "shows"
        for key, words in pairs(B.CHOICES) do
            if row.key == words then row.card, row.said = B.CARD_OF[key], key == "order" end
        end
    end
    return lines
end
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
        B.CollapseRow,
        function()
            return { kind = "buffs", key = "weapons", text = "Show weapon stones, oils and poisons", stay = true,
                tip = "What's on your weapons, with the time left and the charges. Not checked in game yet.",
                checked = B.WeaponShown(),
                refresh = function(it) it.checked = B.WeaponShown() end,
                func = function() B.SetWeapons(not B.WeaponShown()) end }
        end,
        function() return ns.frameHide.BuffRow("buffs") end,
        function() return ns.frameHide.BuffRow("debuffs") end,
        function() return ns.editPanes.MoveRow("buffs") end,
        function()
            return { kind = "buffs", key = "settings", text = "Open in Flow HUD", menuOnly = true,
                tip = "The same choices on one page, with a sample of how they look.",
                func = function() ns.settings:OpenFor("buffs") end }
        end,
    }
    local function choices(title, list, add)
        parts[#parts + 1] = function() return { title = true, text = title } end
        for _, v in ipairs(list) do parts[#parts + 1] = add(v) end
    end
    local function opts(key, list, tip)      -- list: { { value, words, tip } } or numbers
        choices(C[key], list, function(v)
            if type(v) ~= "table" then v = { v, tostring(v) } end
            return optRadio(C[key], key, v[1], v[2], v[3] or tip)
        end)
    end
    local function counts(list)
        local out = {}
        for i, c in ipairs(list) do out[i] = { c, B.CountText(c) } end
        return out
    end
    -- (As they are now, chosen or by themselves.)
    local function nows(key, list, now, tip)
        choices(C[key], list, function(v)
            if type(v) ~= "table" then v = { v, tostring(v) } end
            return function() return radio(C[key], v[2], function() return now() == v[1] end, function() B.SetOpt(key, v[1]) end, v[3] or tip) end
        end)
    end
    opts("order", ns.buffOrder.WAYS)
    opts("debuffs", B.DEBUFF_MODES)
    nows("debuffSize", B.DEBUFF_SIZES, B.DebuffSize, "How big their icons are. Until you choose, half as big again as your buffs'. Mixed in with your buffs they have your buffs' size.")
    nows("debuffStyle", B.DEBUFF_STYLES, B.DebuffStyle, "Until you choose: icons beside your buffs, else as your buffs.")
    opts("debuffCount", counts(B.DEBUFF_COUNTS), "How many debuffs at most, where they aren't mixed in with your buffs.")
    opts("count", counts(B.COUNTS))
    opts("size", B.SIZES)
    opts("width", B.WIDTHS, "How wide each row of the list is.")
    opts("perRow", B.PER_ROW, "How wide Flow Buffs is as icons (and as a list growing left or right).")
    opts("style", B.STYLES)
    for _, part in ipairs(ns.menu.GrowParts("buffs", C.grow, function() return place().grow end, B.SetGrow,
        "Up from the bottom half of your screen, down from the top half.", function() return strip and ns.GrowOf(nil, strip, "list") end)) do parts[#parts + 1] = part end
    for _, part in ipairs(B.AlignParts()) do parts[#parts + 1] = part end
    return ns.menu.SafeRows(parts, "buffs")
end
function B.OpenMenu()
    return ns.menu:Open(B.MenuRows(), { again = B.MenuRows })
end

ns:On("PLAYER_LOGIN", function()
    if B.Shown() then pcall(B.Start) end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs", window = "buttons", part = "buffs", editMode = true, frame = "FlowBuffStrip",
        label = "List my buffs and their time left",
        note = "(not checked in game yet)",
        tip = "A small list under your player frame: the buffs on you with the time left. "
            .. "Look only: the self button is what casts the one that's due. Right-click it for how many, icons or a list, "
            .. "the size, the order, debuffs. Move it in Flow Edit Mode. Not checked in game yet.",
        synonyms = { "buff", "buffs", "debuffs", "time left", "player frame", "strip", "list", "sort", "order" },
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

-- The Flow menu, Show (0.35.987: Modules/MenuWindows.lua; 26.53.297: ShowMenu.lua). The same saved switch as Flow Settings and /flow buffs.
ns:Register("menuWindow", "buffs", { label = "Buffs", title = "Flow Buffs", kind = "bar", part = "bars", order = 20, same = "List my buffs and their time left",
    tip = "Your buffs in a row of Flow's own, with the time left. Off unless you tick it.",
    get = function() return B.Shown() end, set = function(on) B.Set(on) end })
