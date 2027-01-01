-- The spec badge: one small icon per spec (Retribution / Holy / Protection,
-- role-coloured rim) with a mark right above each:
--   green arrow up   better than what that spec wears
--   red arrow down   worse
--   grey dash        about the same
--   yellow arrow up  better, but it waits: for your choice, a level, a weapon skill... (26.52.126, in your bags)
-- Your levelling spec is brighter. Used wherever Flow marks an item: bag slots, quest reward choices, the vendor drawer...
-- (26.53.181) "Showing the 3 on each piece of gear was a lot, now 4 ... perhaps we just show the ones the user selects?":
-- only the specs ticked under "Keep set for" (K.CountRoles), side by side as the ticks stand. With one, no icon at all: the
-- arrow alone says it. Four are a little smaller, so they take the room of three. An icon is made when it's first needed.
--
--   local b = ns:SpecBadge(parent, size)      -- size: icon size in pixels (default 10)
--   b:SetPoint(...)
--   b:Set(diffs, states)                       -- { dps = n, heal = n, tank = n } (Flow score vs worn)
--                                              -- states: { [role] = "up" / "wait" / "same" } instead of the score's own mark;
--                                              -- false: not known yet, that spec shows nothing (26.53.182)
--   b:Hide()
--
-- And the one arrow (26.53.180), for where Flow says "that's an upgrade" once and not for each spec: the reward to take,
-- a loot roll, a row in a list. The spec it's for stands beside it, its icon; with one spec ticked there's nothing to tell
-- apart, and the arrow is plain. "One might be better for DPS, another better for tanking, and another for healing ... how
-- should we handle that?" Which spec it's for is K.BestGain's answer (KeepSets.lua), never decided here.
--   local a = ns:UpgradeArrow(parent, size)   -- size: the arrow's, in pixels (default 22)
--   a:SetPoint("TOPLEFT", ...)
--   a:Set(role, roles)                         -- nil: hidden; roles: the specs that count (none: yours now). -> true when it names a spec
--   ns.UpgradeMark(role)                       -- the same in a line of text
-- Where an item has the badge with an arrow over each spec (bags, bank, vendors, Flow Seller), that says it already.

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
local ART = "bags-greenarrow"
-- Puts the game's green arrow on a texture -> false when this client hasn't got it.
local function greenArrow(tex)
    return tex.SetAtlas and pcall(tex.SetAtlas, tex, ART) and (not tex.GetAtlas or tex:GetAtlas() ~= nil) or false
end

local function arrow(slot, size)
    local a = CreateFrame("Frame", nil, slot)
    a:SetPoint("BOTTOM", slot, "TOP", 0, 1)
    -- Always full strength: the spec icons below fade for the specs you're
    -- not levelling, but the better / worse arrow should never look faint.
    if a.SetIgnoreParentAlpha then a:SetIgnoreParentAlpha(true) end
    a.tex = a:CreateTexture(nil, "OVERLAY")
    a.tex:SetPoint("CENTER")
    a.atlas = greenArrow(a.tex)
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
-- A spec's small icon in a rim of its colour, and which spec it shows.
local function specIcon(parent)
    local s = CreateFrame("Frame", nil, parent)
    s.rim = s:CreateTexture(nil, "BACKGROUND")
    s.rim:SetAllPoints()
    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetPoint("TOPLEFT", 1, -1)
    s.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    return s
end
local function showSpec(s, role)
    local r, g, b = R.Rgb(role)
    s.rim:SetColorTexture(r, g, b, 1)
    local path = ns:RoleIconPath(role)
    if path then s.icon:SetTexture(path); s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    s.icon:SetShown(path ~= nil)
end
local function slotFor(f, role)
    local s = specIcon(f)
    showSpec(s, role)
    s.arrow = arrow(s, f.size)
    s:Hide()
    f.slots[role] = s
    return s
end
-- Places the icons of these specs, side by side (again only when they change). One alone is its arrow, in the icon's place.
local function layout(f, row)
    local same = #row == #f.laid
    for i, role in ipairs(row) do same = same and f.laid[i] == role end
    if same then return end
    wipe(f.laid)
    for _, s in pairs(f.slots) do s:Hide() end
    local n = #row
    local px, gap = ns.BadgeFit(f.size, n)
    if n == 1 then px = f.size + 4 end
    f:SetSize(n * px + (n - 1) * gap, n == 1 and px or f.size + math.max(6, math.floor(f.size * 0.8)) + 1)
    for i, role in ipairs(row) do
        f.laid[i] = role
        local s = f.slots[role] or slotFor(f, role)
        s:SetSize(px, px)
        s:ClearAllPoints()
        s:SetPoint("BOTTOMLEFT", (i - 1) * (px + gap), 0)
        s.rim:SetShown(n > 1)
        if n > 1 then showSpec(s, role) else s.icon:Hide() end
        s.arrow:Fit(px)
        s.arrow:ClearAllPoints()
        if n > 1 then s.arrow:SetPoint("BOTTOM", s, "TOP", 0, 1) else s.arrow:SetPoint("CENTER") end
    end
end

function Badge:Set(diffs, states)
    local counts = ns.keepSets.CountRoles()
    local any = false
    if diffs then layout(self, counts.row) end
    for _, role in ipairs(diffs and counts.row or self.laid) do
        local s = self.slots[role]
        local d = diffs and diffs[role]
        local trend = ns.SpecTrend(d)
        if trend and states and states[role] ~= nil then trend = states[role] end
        s:SetShown(trend and true or false)
        if trend then
            any = true
            s.arrow:Show3(trend)
            s:SetAlpha(role == counts.main and 1 or 0.7)
        end
    end
    self:SetShown(any)
end

function ns:SpecBadge(parent, size)
    size = size or 10
    local f = CreateFrame("Frame", nil, parent)
    f.size = size
    f:SetFrameLevel(parent:GetFrameLevel() + 6)
    f.slots, f.laid = {}, {}
    f:SetSize(size, size)
    for k, v in pairs(Badge) do f[k] = v end
    f:Hide()
    return f
end

-------------------------------------------------------------------------------
-- The one arrow.
-------------------------------------------------------------------------------

-- Pure: the spec an arrow has to name: none when only one counts, and none for no upgrade. roles: K.CountRoles', or one role
function ns.ArrowNames(role, roles)
    return role and type(roles) == "table" and #roles > 1 and role or nil
end
local Arrow = {}
function Arrow:Set(role, roles)
    self.role = role
    self.names = role and ns.ArrowNames(role, roles or ns.keepSets.CountRoles()) or nil
    if self.names and not self.spec then
        self.spec = specIcon(self)
        local px = math.floor(self.size * 0.6)
        self.spec:SetSize(px, px)
        self.spec:SetPoint("LEFT", self, "RIGHT", -3, 0)   -- (the arrow's picture has a little air round it)
    end
    if self.spec then
        if self.names then showSpec(self.spec, self.names) end
        self.spec:SetShown(self.names ~= nil)
    end
    self:SetShown(role ~= nil)
    return self.names ~= nil
end
function ns:UpgradeArrow(parent, size)
    local f = CreateFrame("Frame", nil, parent)
    f.size = size or 22
    f:SetSize(f.size, f.size)
    f:SetFrameLevel(parent:GetFrameLevel() + 7)
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetPoint("CENTER")
    f.tex:SetSize(f.size, f.size)
    if not greenArrow(f.tex) then f.tex:SetColorTexture(0.2, 1, 0.2, 0.9); f.tex:SetSize(10, 10) end
    for k, v in pairs(Arrow) do f[k] = v end
    f:Hide()
    return f
end
-- The arrow in a line of text, a space after it; "" for no role. roles: as Set's.
function ns.UpgradeMark(role, roles)
    if not role then return "" end
    local named = ns.ArrowNames(role, roles or ns.keepSets.CountRoles())
    return "|A:" .. ART .. ":13:13|a" .. (named and ns:RoleIcon(named, 12) or "") .. " "
end
