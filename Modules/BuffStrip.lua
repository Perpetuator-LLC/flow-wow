-------------------------------------------------------------------------------
-- Flow - BuffStrip.lua
-- "Your Buffs" (ported from Z-Flow's UI/BuffStrip.lua): the buffs on you with
-- the time left, in rows under your player frame. No frame, no header: each
-- row is the buff's icon, its name, the time at its right, and a thin bar
-- under it that drains as the time runs down. A buff with no end stands faded
-- with "on". One running out says "Runs out soon. Cast it."; a buff you cast
-- yourself that just ran out stays named for two minutes, "Cast it again."
--
-- Timed buffs first, soonest to run out first; then the ones with no end, by
-- name; then the ran-out ones. Shown only while it has something to say.
-- Drag any row to move the strip; the place is saved. Rows run down, up,
-- right or left (/flow buffs <way>).
--
-- Look only: plain frames, it casts nothing; it only reads your auras.
-------------------------------------------------------------------------------

local _, ns = ...
local B = {}
ns.buffStrip = B

B.EVERY = 1          -- seconds between reads
B.SOON = 60          -- "runs out soon" at this many seconds or fewer
B.KEEP = 120         -- a ran-out buff stays named this long
B.GAP = 4            -- between the player frame and the strip
B.WIDTH = 220
B.ROW, B.BAR = 20, 6 -- a row's height; a timed row's bar under it
B.DIRECTIONS = { "down", "up", "right", "left" }
B.SOON_TEXT = "Runs out soon. Cast it."
B.GONE_TEXT = "Cast it again."
B.ON = "on"

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function db()
    ns.db.screen = ns.db.screen or {}
    return ns.db.screen
end
function B.Shown() return not (ns.db and ns.db.screen and ns.db.screen.buffStrip == false) end
function B.Direction()
    local v = ns.db and ns.db.screen and ns.db.screen.buffStripDirection
    for _, d in ipairs(B.DIRECTIONS) do if v == d then return v end end
    return "down"
end

-- Pure: seconds -> "2 h" | "12 min" | "40 s"; nil when there's no time to show.
function B.Time(seconds)
    if not finite(seconds) or seconds < 0 then return nil end
    if seconds >= 3600 then return string.format("%d h", math.floor(seconds / 3600 + 0.5)) end
    if seconds >= 90 then return string.format("%d min", math.floor(seconds / 60 + 0.5)) end
    return string.format("%d s", math.floor(seconds + 0.5))
end

-- Pure: the rows. buffs: { [name] = seconds left, or math.huge / true for no end }.
-- gone: { [name] = true } for your own buffs that just ran out; order: their names in order.
-- peaks: { [name] = the longest time seen }, the bar's full length.
-- -> { { name, left, soon, gone, full } }
function B.Rows(buffs, gone, order, peaks)
    local out = {}
    if type(buffs) ~= "table" then return out end
    local timed, on = {}, {}
    for name, left in pairs(buffs) do
        if type(name) == "string" and left ~= nil and left ~= false then
            local secs = finite(left) and left or nil
            local row = { name = name, left = secs, soon = secs ~= nil and secs <= B.SOON }
            if secs and type(peaks) == "table" and finite(peaks[name]) and peaks[name] > 0 then row.full = peaks[name] end
            if secs then timed[#timed + 1] = row else on[#on + 1] = row end
        end
    end
    table.sort(timed, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return a.name < b.name
    end)
    table.sort(on, function(a, b) return a.name < b.name end)
    for _, r in ipairs(timed) do out[#out + 1] = r end
    for _, r in ipairs(on) do out[#out + 1] = r end
    if type(gone) == "table" and type(order) == "table" then
        for _, name in ipairs(order) do
            if gone[name] and buffs[name] == nil then out[#out + 1] = { name = name, gone = true } end
        end
    end
    return out
end

-- Pure: what the game would not say. read = { at = { [name] = the time it runs out, or math.huge }, mine = { [name] = true } }
-- from this pass; prev = the pass before; hidden = how many buffs the game gave no name for (in a fight it hides them).
-- While some are hidden, a buff seen before and not yet run out stays, so the rows do not vanish mid-fight.
-- A clean read (hidden = 0) is the truth and carries nothing.
function B.Carry(prev, read, hidden, now)
    if type(prev) ~= "table" or type(prev.at) ~= "table" or type(hidden) ~= "number" or hidden <= 0 then return read end
    for name, at in pairs(prev.at) do
        if read.at[name] == nil and (at == math.huge or (finite(now) and finite(at) and at > now)) then
            read.at[name] = at
            if type(prev.mine) == "table" and prev.mine[name] then read.mine[name] = true end
        end
    end
    return read
end
-- Pure: a row's height (its bar counted when it has one).
function B.RowHeight(r) return B.ROW + ((r.left ~= nil and not r.gone) and B.BAR or 0) end

-- Pure: under the player frame, left edges in line; above it when growing up.
-- rect: { l, r, b, t } in screen pixels. nil when it can't be read or there's no room.
function B.Dock(rect, screenW, screenH, height, direction)
    if type(rect) ~= "table" or not (finite(rect.l) and finite(rect.r) and finite(rect.b) and finite(rect.t)) then return nil end
    if not (finite(screenW) and finite(screenH) and finite(height)) then return nil end
    if rect.r <= rect.l or rect.t <= rect.b or B.WIDTH > screenW then return nil end
    local x = math.max(0, math.min(rect.l, screenW - B.WIDTH))
    if direction == "up" and rect.t + B.GAP + height <= screenH then
        return { "BOTTOMLEFT", "BOTTOMLEFT", x, rect.t + B.GAP }
    end
    local top = rect.b - B.GAP
    if top - height < 0 then return nil end
    return { "TOPLEFT", "BOTTOMLEFT", x, top }
end

-- Pure: the time tracking. Keeps the longest time each buff was seen with (the
-- bar's full length) and which of your own ran out: last seen with SOON seconds
-- or less and now gone. One you replaced or clicked off early is not named.
-- state: { seen = {}, gone = {}, peak = {}, order = {} }; mine: { [name] = true } for your own casts.
function B.Track(state, buffs, mine, now)
    for name, left in pairs(buffs) do
        if finite(left) and (state.peak[name] == nil or left > state.peak[name]) then state.peak[name] = left end
        if mine[name] then
            state.seen[name] = finite(left) and left or false
            state.gone[name] = nil
            local known = false
            for _, n in ipairs(state.order) do if n == name then known = true end end
            if not known then state.order[#state.order + 1] = name end
        end
    end
    for name, left in pairs(state.seen) do
        if buffs[name] == nil then
            if finite(left) and left <= B.SOON + B.EVERY then state.gone[name] = now end
            state.seen[name] = nil
        end
    end
    for name, at in pairs(state.gone) do
        if not finite(now) or now - at > B.KEEP then state.gone[name] = nil end
    end
    for name in pairs(state.peak) do
        if buffs[name] == nil and state.gone[name] == nil then state.peak[name] = nil end
    end
    local out = {}
    for name in pairs(state.gone) do out[name] = true end
    return out
end

-------------------------------------------------------------------------------
-- The game read: every helpful aura on you. nil when the game won't say.
-------------------------------------------------------------------------------
local lastRead = { at = {}, mine = {} }

local function readBuffs()
    local icons, now = {}, GetTime()
    local read = { at = {}, mine = {} }
    local hidden = 0
    for i = 1, 40 do
        local name, icon, expires, caster
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then return nil end
            if not a then break end
            name, icon, expires, caster = ns.api.Safe(a.name), ns.api.Safe(a.icon), ns.api.Safe(a.expirationTime), ns.api.Safe(a.sourceUnit)
        elseif UnitBuff then
            local n, ic, _, _, _, e, src = UnitBuff("player", i)
            if not n then break end
            name, icon, expires, caster = n, ic, e, src
        else
            return nil
        end
        if type(name) == "string" then
            if finite(expires) and expires > 0 then
                read.at[name] = expires
            elseif expires == nil and lastRead.at[name] then
                read.at[name] = lastRead.at[name]      -- the game hid the time: keep the one seen before
            else
                read.at[name] = math.huge
            end
            icons[name] = icon
            if caster == "player" or (caster == nil and lastRead.mine[name]) then read.mine[name] = true end
        else
            hidden = hidden + 1      -- in a fight the game hides what a buff is called
        end
    end
    read = B.Carry(lastRead, read, hidden, now)
    lastRead = read
    local buffs = {}
    for name, at in pairs(read.at) do
        buffs[name] = at == math.huge and math.huge or math.max(0, at - now)
    end
    return buffs, icons, read.mine
end

-------------------------------------------------------------------------------
-- The strip
-------------------------------------------------------------------------------
local strip
local rowsShown = {}
local state = { seen = {}, gone = {}, peak = {}, order = {} }
local iconOf = {}
local WARN, BAD, DIM = { 1, 0.82, 0.2 }, { 1, 0.35, 0.3 }, { 0.7, 0.7, 0.7 }

local function rowFrame(i)
    local f = rowsShown[i]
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
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.sub:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -1)
    f.barBg = f:CreateTexture(nil, "BACKGROUND")
    f.barBg:SetColorTexture(0, 0, 0, 0.5)
    f.barBg:SetPoint("TOPLEFT", f.icon, "BOTTOMRIGHT", 4, B.BAR - 1)
    f.barBg:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    f.barBg:SetHeight(B.BAR - 2)
    f.bar = f:CreateTexture(nil, "ARTWORK")
    f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT", 0, 0)
    f.bar:SetPoint("BOTTOMLEFT", f.barBg, "BOTTOMLEFT", 0, 0)
    f.bar:SetColorTexture(0.3, 0.65, 1, 0.9)
    rowsShown[i] = f
    return f
end

local function paintRow(f, r)
    f.icon:SetTexture(iconOf[r.name] or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.name:SetText(r.name)
    f.sub:Hide(); f.bar:Hide(); f.barBg:Hide()
    f:SetAlpha(1)
    f.icon:SetDesaturated(false)
    f:SetHeight(B.RowHeight(r))
    if r.gone then
        f.right:SetText(B.GONE_TEXT)
        f.right:SetTextColor(BAD[1], BAD[2], BAD[3])
        f.name:SetTextColor(DIM[1], DIM[2], DIM[3])
        f.icon:SetDesaturated(true)
        f:SetAlpha(0.75)
    elseif r.left ~= nil then
        f.right:SetText(B.Time(r.left) or B.ON)
        local c = r.soon and WARN or { 1, 1, 1 }
        f.right:SetTextColor(c[1], c[2], c[3])
        f.name:SetTextColor(c[1], c[2], c[3])
        if r.soon then f.sub:SetText(B.SOON_TEXT); f.sub:SetTextColor(WARN[1], WARN[2], WARN[3]); f.sub:Show() end
        local full = (finite(r.full) and r.full > 0) and r.full or r.left
        local share = (full > 0) and math.max(0, math.min(1, r.left / full)) or 0
        local w = math.max(1, (B.WIDTH - B.ROW - 2) * share)
        f.barBg:Show()
        f.bar:SetWidth(w)
        if r.soon then f.bar:SetColorTexture(WARN[1], WARN[2], WARN[3], 0.9) else f.bar:SetColorTexture(0.3, 0.65, 1, 0.9) end
        f.bar:Show()
    else
        f.right:SetText(B.ON)
        f.right:SetTextColor(DIM[1], DIM[2], DIM[3])
        f.name:SetTextColor(DIM[1], DIM[2], DIM[3])
        f:SetAlpha(0.6)
    end
end

local dragging = false

-- Saved by the corner the rows grow away from, so a change in how many buffs show never moves it.
local function savePlace()
    local l, t, b = strip:GetLeft(), strip:GetTop(), strip:GetBottom()
    if not (l and t and b) then return end
    local s = strip:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if B.Direction() == "up" then
        db().buffStripPoint = { "BOTTOMLEFT", "BOTTOMLEFT", l * s, b * s }
    elseif B.Direction() == "left" then
        db().buffStripPoint = { "TOPRIGHT", "BOTTOMLEFT", strip:GetRight() * s, t * s }
    else
        db().buffStripPoint = { "TOPLEFT", "BOTTOMLEFT", l * s, t * s }
    end
end

local function build()
    if strip then return end
    strip = CreateFrame("Frame", "FlowBuffStrip", UIParent)
    strip:SetSize(B.WIDTH, B.ROW)
    strip:SetFrameStrata("LOW")
    strip:SetClampedToScreen(true)
    strip:SetMovable(true)
    strip:EnableMouse(true)
    strip:RegisterForDrag("LeftButton")
    strip:SetScript("OnDragStart", function(self) dragging = true; self:StartMoving() end)
    strip:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        dragging = false
        self:SetUserPlaced(false)
        savePlace()
    end)
    local acc = B.EVERY
    ns.perf.SetOnUpdate(strip, function(_, dt)
        acc = acc + (dt or 0)
        if acc < B.EVERY then return end
        acc = 0
        B.Refresh()
    end)
end

local function place(height, dir)
    if dragging then return end   -- the mouse has it; re-anchoring now is what made it jump
    local p = db().buffStripPoint
    strip:ClearAllPoints()
    if type(p) == "table" and type(p[1]) == "string" and finite(p[3]) and finite(p[4]) then
        strip:SetPoint(p[1], UIParent, p[2] or p[1], p[3], p[4])
        return
    end
    local pf = PlayerFrame
    local rect
    if pf and pf.GetLeft and pf:GetLeft() then
        local s = pf:GetEffectiveScale() / UIParent:GetEffectiveScale()
        rect = { l = pf:GetLeft() * s, r = pf:GetRight() * s, b = pf:GetBottom() * s, t = pf:GetTop() * s }
    end
    local at = B.Dock(rect, UIParent:GetWidth(), UIParent:GetHeight(), height, dir)
    if at then
        strip:SetPoint(at[1], UIParent, at[2], at[3], at[4])
    else
        strip:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -120)
    end
end

-- One read, one paint. Hidden (rows and all) when off, dead, unread, or nothing to say.
function B.Refresh()
    if not strip then return end
    if not B.Shown() or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then
        strip:SetAlpha(0)
        for _, f in ipairs(rowsShown) do f:Hide() end
        strip:EnableMouse(false)
        return
    end
    local buffs, icons, mine = readBuffs()
    if not buffs then
        strip:SetAlpha(0); strip:EnableMouse(false)
        return
    end
    for name, tex in pairs(icons) do iconOf[name] = tex end
    local gone = B.Track(state, buffs, mine, GetTime())
    local rows = B.Rows(buffs, gone, state.order, state.peak)
    if #rows == 0 then
        strip:SetAlpha(0); strip:EnableMouse(false)
        for _, f in ipairs(rowsShown) do f:Hide() end
        return
    end
    local dir = B.Direction()
    local total, widest = 0, 0
    for _, r in ipairs(rows) do total = total + B.RowHeight(r); widest = math.max(widest, B.RowHeight(r)) end
    local sideways = dir == "right" or dir == "left"
    if sideways then strip:SetSize(B.WIDTH * #rows, widest) else strip:SetSize(B.WIDTH, total) end
    place(sideways and widest or total, dir)
    local y = 0
    for i, r in ipairs(rows) do
        local f = rowFrame(i)
        paintRow(f, r)
        f:ClearAllPoints()
        if dir == "up" then
            f:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, y)
            y = y + B.RowHeight(r)
        elseif dir == "right" then
            f:SetPoint("TOPLEFT", strip, "TOPLEFT", (i - 1) * B.WIDTH, 0)
        elseif dir == "left" then
            f:SetPoint("TOPRIGHT", strip, "TOPRIGHT", -(i - 1) * B.WIDTH, 0)
        else
            f:SetPoint("TOPLEFT", strip, "TOPLEFT", 0, -y)
            y = y + B.RowHeight(r)
        end
        f:Show()
    end
    for i = #rows + 1, #rowsShown do rowsShown[i]:Hide() end
    strip:SetAlpha(1)
    strip:EnableMouse(true)
end

ns:On("PLAYER_LOGIN", function()
    build()
    strip:Show()
    pcall(B.Refresh)
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "buffs", label = "Show your buffs and their time left", editMode = true, frame = "FlowBuffStrip",
        tip = "A small strip under your player frame lists the buffs on you with the time left, soonest to run out first, and names one of your own buffs that ran out so you can cast it again. Drag it to move it; /flow buffs down|up|right|left picks which way the rows run.",
        synonyms = { "buff", "buffs", "reminder", "time left", "player frame", "strip" },
        get = function() return B.Shown() end,
        set = function(on) db().buffStrip = on and true or false; B.Refresh() end,
    })
end

-- The tick in Flow Buttons (ButtonsView.lua) and the setting share this.
function B.Set(on)
    db().buffStrip = on and true or false
    B.Refresh()
end

ns.commands.buffs = function(arg)
    arg = (arg or ""):lower():match("^%s*(%S*)") or ""
    local d = db()
    if arg == "on" or arg == "off" then d.buffStrip = (arg == "on")
    elseif arg == "reset" then d.buffStripPoint = nil
    else
        for _, way in ipairs(B.DIRECTIONS) do
            if arg == way then d.buffStripDirection = way; d.buffStripPoint = nil end
        end
    end
    B.Refresh()
    ns:Print(string.format("your buffs: %s, rows run %s. /flow buffs on, off, reset, down, up, right, left",
        B.Shown() and "on" or "off", B.Direction()))
end
