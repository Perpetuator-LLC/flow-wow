-- The spec badge: one small icon per spec (Retribution / Holy / Protection,
-- role-coloured rim) with a mark right above each:
--   green arrow up   better than what that spec wears
--   red arrow down   worse
--   grey dash        about the same
--   yellow arrow up  better, but it waits: for your choice, a level, a weapon skill... (26.52.126, in your bags)
-- Your levelling spec is brighter. A druid who plays or keeps Balance has four (violet rim), a little smaller so they
-- take the room of three; for everyone else the fourth is never made. Used wherever Flow marks an item: bag
-- slots, quest reward choices, the vendor drawer...
--
--   local b = ns:SpecBadge(parent, size)      -- size: icon size in pixels (default 10)
--   b:SetPoint(...)
--   b:Set(diffs, states)                       -- { dps = n, heal = n, tank = n } (Flow score vs worn)
--                                              -- states: { [role] = "up" / "wait" / "same" } instead of the score's own mark
--   b:Hide()

local _, ns = ...

-- The one step that counts as better or worse (26.52.124: the tooltip, the keep rules and the set builder had copies).
-- Half a point: a change said as a whole number is "+1" from there, so words, colour and arrow always agree.
ns.UPGRADE_STEP = 0.5

-- "up", "down" or "same" for a score difference.
function ns.SpecTrend(diff)
    if not diff then return nil end
    if diff >= ns.UPGRADE_STEP then return "up" end
    if diff <= -ns.UPGRADE_STEP then return "down" end
    return "same"
end

-- Pure (26.52.124): a change in score, in the one place its words and colours come from: "+7" green, "-3" red, "0" yellow.
-- "I want the color of the number to represent, is this thing an upgrade compared to what I currently have equipped or not":
-- the number says better or worse, the icon beside it says the spec. decimals: how many (none: whole points).
function ns.ChangeText(diff, decimals)
    local trend = ns.SpecTrend(diff or 0)
    if trend == "same" then return "|cff" .. ns.theme.even.hex .. "0|r" end
    local n = math.abs(diff)
    n = decimals and string.format("%." .. decimals .. "f", n) or tostring(math.floor(n + 0.5))
    return "|cff" .. (trend == "up" and ns.theme.good.hex .. "+" or ns.theme.bad.hex .. "-") .. n .. "|r"
end

-- One look everywhere: the game's own green bag arrow (the "equip this"
-- arrow on bag slots) pointing up = better; the same arrow turned over and
-- red = worse; a short grey dash = about the same. Clients without that
-- arrow art fall back to a drawn chevron in the same colours.
local UP, DOWN, SAME = { 0.3, 1, 0.3 }, { 1, 0.3, 0.3 }, { 0.7, 0.7, 0.7 }

local function arrow(slot, size)
    local a = CreateFrame("Frame", nil, slot)
    a:SetPoint("BOTTOM", slot, "TOP", 0, 1)
    -- Always full strength: the spec icons below fade for the specs you're
    -- not levelling, but the better / worse arrow should never look faint.
    if a.SetIgnoreParentAlpha then a:SetIgnoreParentAlpha(true) end
    a.tex = a:CreateTexture(nil, "OVERLAY")
    a.tex:SetPoint("CENTER")
    a.atlas = a.tex.SetAtlas and pcall(a.tex.SetAtlas, a.tex, "bags-greenarrow")
        and (not a.tex.GetAtlas or a.tex:GetAtlas() ~= nil) or false
    a.l1 = a:CreateLine(nil, "OVERLAY"); a.l1:SetThickness(2)
    a.l2 = a:CreateLine(nil, "OVERLAY"); a.l2:SetThickness(2)
    a.bar = a:CreateTexture(nil, "OVERLAY")
    a.bar:SetPoint("CENTER")
    a.bar:SetColorTexture(SAME[1], SAME[2], SAME[3], 0.9)
    function a:Fit(px)
        local h = math.max(6, math.floor(px * 0.8))
        self:SetSize(px, h)
        self.tex:SetSize(h + 2, h + 2)
        self.bar:SetSize(math.max(4, px - 4), 2)
    end
    a:Fit(size)
    function a:Show3(trend)
        local same = trend == "same"
        self.bar:SetShown(same)
        local wait = trend == "wait"
        local up = trend == "up" or wait
        local c = wait and ns.theme.even or up and UP or DOWN
        if self.atlas then
            self.l1:Hide(); self.l2:Hide()
            self.tex:SetShown(not same)
            if same then return end
            -- Green as drawn for up; for down, greyed then tinted red and turned over.
            self.tex:SetDesaturated(wait or not up)
            if up and not wait then self.tex:SetVertexColor(1, 1, 1, 1) else self.tex:SetVertexColor(c[1], c[2], c[3], 1) end
            if self.tex.SetRotation then self.tex:SetRotation(up and 0 or math.pi) end
            return
        end
        self.tex:Hide()
        self.l1:SetShown(not same); self.l2:SetShown(not same)
        if same then return end
        local w, hh = self:GetWidth(), self:GetHeight()
        local tipY, baseY = up and hh or 0, up and 0 or hh
        self.l1:SetStartPoint("BOTTOMLEFT", self, 1, baseY); self.l1:SetEndPoint("BOTTOMLEFT", self, w / 2, tipY)
        self.l2:SetStartPoint("BOTTOMLEFT", self, w - 1, baseY); self.l2:SetEndPoint("BOTTOMLEFT", self, w / 2, tipY)
        self.l1:SetColorTexture(c[1], c[2], c[3], 1); self.l2:SetColorTexture(c[1], c[2], c[3], 1)
    end
    return a
end

local Badge = {}
local R = ns.roles

-- Pure: the size and the gap of n icons in the room of three of that size (three or fewer: as asked).
function ns.BadgeFit(size, n)
    if n <= 3 then return size, 2 end
    return math.floor((3 * size + 6 - (n - 1)) / n), 1
end
local function slotFor(f, role)
    local s = CreateFrame("Frame", nil, f)
    s.rim = s:CreateTexture(nil, "BACKGROUND")
    s.rim:SetAllPoints()
    local r, g, b = R.Rgb(role)
    s.rim:SetColorTexture(r, g, b, 1)
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 1, -1)
    s.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    local path = ns:RoleIconPath(role)
    if path then s.icon:SetTexture(path); s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else s.icon:Hide() end
    s.arrow = arrow(s, f.size)
    s:Hide()
    f.slots[role] = s
    return s
end
-- Places the icons for so many specs (again only when that changes).
local function layout(f, n)
    if f.laid == n then return end
    f.laid = n
    local px, gap = ns.BadgeFit(f.size, n)
    f:SetSize(n * px + (n - 1) * gap, f.size + math.max(6, math.floor(f.size * 0.8)) + 1)
    for i, role in ipairs(R.LIST) do
        local s = f.slots[role]
        if s then
            s:SetSize(px, px)
            s:ClearAllPoints()
            s:SetPoint("BOTTOMLEFT", (i - 1) * (px + gap), 0)
            s.arrow:Fit(px)
        end
    end
end

function Badge:Set(diffs, states)
    local main = ns:LevelingRole()
    local any, n = false, 3
    for _, role in ipairs(R.LIST) do
        local s = self.slots[role]
        local d = diffs and diffs[role]
        if d and R.Second(role) and not R.Shown(role) then d = nil end
        local trend = d and states and states[role] or ns.SpecTrend(d)
        if trend and not s then s = slotFor(self, role) end
        if s then s:SetShown(trend ~= nil) end
        if trend then
            any = true
            if R.Second(role) then n = 4 end
            s.arrow:Show3(trend)
            s:SetAlpha(role == main and 1 or 0.7)
        end
    end
    layout(self, n)
    self:SetShown(any)
end

function ns:SpecBadge(parent, size)
    size = size or 10
    local f = CreateFrame("Frame", nil, parent)
    f.size = size
    f:SetFrameLevel(parent:GetFrameLevel() + 6)
    f.slots = {}
    for _, role in ipairs(R.LIST) do if not R.Second(role) then slotFor(f, role) end end
    layout(f, 3)
    for k, v in pairs(Badge) do f[k] = v end
    f:Hide()
    return f
end
