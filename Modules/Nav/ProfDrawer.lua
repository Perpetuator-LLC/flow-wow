-------------------------------------------------------------------------------
-- Flow - Nav/ProfDrawer.lua
-- Your gathering professions at the top of the Flow Router, and the drawer under them (26.52.108).
--
-- "I don't know if it should be like a drawer that pulls out ... okay, here's life root, and if I hover over herbalism,
-- it pulls it out, and then if I hover over life root, it shows me where all the life root is known to be, gold thorn
-- and fade leaf ... and then the same thing with like skinning. If I hover over skinning, it shows me all the areas
-- that have mobs that I can skin, and then if I go over one of those mobs, it shows me like what I get."
-- And of three layouts: "go with the drawer that opens down over the steps".
--
-- A line a gathering profession you have, under your waypoint's and above the route:
--     [icon] Herbalism 207: Liferoot, Goldthorn, Fadeleaf          85 yd  +
--   point at it    its places light on the map, as the professions' line always did; after PD.REST the drawer opens
--                  under the lines, over the steps, with every kind this zone has (Crafting/ZoneGather.lua)
--   point at a kind   only that kind's places, and its tooltip says what it needs, gives and is good for
--   click a kind      its places stay on the map a while (M.HOLD); click a line: the drawer stays open, and the steps
--                  move down under it; right-click a line: how profession steps show
-- With a drawer open, passing over another profession's line on the way into it changes nothing: only resting there does.
--
-- The profession step's own line (M.MakeProfRow) stays for a step; for a herb or a vein these lines take its place.
-------------------------------------------------------------------------------

local _, ns = ...
local PD = {}
ns.profDrawer = PD

PD.REST = 0.3      -- seconds the mouse rests on a line before its drawer opens
PD.CLOSE = 0.3     -- seconds after it has left the lines and the drawer
PD.MOST = 14       -- kinds the drawer lists
PD.LEAST = 3       -- however little room there is
PD.KEEP_ROWS = 3   -- steps still shown under a drawer that's kept open
PD.NAMES = 3       -- kinds a line names

local st = { open = nil, over = nil, gen = 0 }   -- the profession whose drawer the mouse opened; what it's over
PD._st = st
local rows, drawer = {}, nil

function PD.On() return ns.db.nav.profRows ~= false end
function PD.Set(on)
    ns.db.nav.profRows = on and true or false
    st.open, st.over, st.gen = nil, nil, st.gen + 1
    PD.Again()
end
local function pinned() return ns.db.nav.profPinned or nil end
-- The professions with a line now ({} when they're off).
function PD.Mine() return PD.On() and ns.zoneGather.Now() or {} end
local function mineOf(prof)
    for _, m in ipairs(PD.Mine()) do if m.prof == prof then return m end end
    return nil
end
function PD.Has(prof) return mineOf(prof) ~= nil end
-- The profession whose drawer shows: the one pointed at, else the one kept open.
function PD.Shown()
    local prof = st.open or pinned()
    return prof and PD.Has(prof) and prof or nil
end
function PD.Again()
    local M = ns.mapOverlay
    if _G.FlowMapRoute and M._updateList then
        local ok, err = pcall(M._updateList)
        if not ok then M.NoteError("the professions' drawer", err) end
    end
end

-------------------------------------------------------------------------------
-- Words (pure)
-------------------------------------------------------------------------------
local function own(m)   -- the kinds that are the profession's own, the ones that raise your skill first
    local up, rest = {}, {}
    for _, k in ipairs(m.kinds) do
        if not k.apart then
            if k.up ~= false then up[#up + 1] = k else rest[#rest + 1] = k end
        end
    end
    return up, rest
end
local function rankText(m) return m.unsure and m.prof or string.format("%s %d", m.prof, m.rank) end
-- The line: "Herbalism 207: Liferoot, Goldthorn, Fadeleaf", nearest first; and the yards to the nearest (nil: none).
function PD.RowWords(m)
    if m.note then return rankText(m) .. ": " .. m.note, nil end
    local up, rest = own(m)
    local list = #up > 0 and up or rest
    if #list == 0 then return rankText(m) .. ": " .. string.lower(m.kinds[1] and m.kinds[1].name or "nothing here"), m.kinds[1] and m.kinds[1].d end
    local near = {}
    for i, k in ipairs(list) do near[i] = k end
    table.sort(near, function(a, b)
        if (a.d or math.huge) ~= (b.d or math.huge) then return (a.d or math.huge) < (b.d or math.huge) end
        return a.name < b.name
    end)
    local names = {}
    for i = 1, math.min(PD.NAMES, #near) do names[i] = near[i].name end
    return rankText(m) .. ": " .. table.concat(names, ", ") .. (#near > PD.NAMES and string.format(" and %d more", #near - PD.NAMES) or ""), near[1].d
end
function PD.Capped(m) return not m.unsure and (m.max or 0) > 0 and m.rank >= m.max and m.rank < ns.skinLog.TOP end
-- The drawer's first line.
function PD.HeadWords(m)
    local n = 0
    for _, k in ipairs(m.kinds) do if not k.apart then n = n + 1 end end
    local s = m.unsure and m.prof or string.format("%s %d/%d", m.prof, m.rank, m.max)
    if #m.kinds == 0 then return s .. ": " .. (m.note or "nothing here") end
    s = s .. string.format(": %d kind%s in this zone", n, n == 1 and "" or "s")
    if m.note then s = s .. ", " .. m.note end
    if PD.Capped(m) then s = s .. " (your cap: train first)" end
    return s
end
-- A kind's line. -> its name, the words at its right
function PD.KindWords(k, capped)
    local T = ns.theme
    local name = k.name
    if k.apart or k.up == false then name = "|cff" .. T.muted.hex .. name .. "|r"
    elseif k.up and not capped then name = name .. " |cff" .. T.good.hex .. "+skill|r" end
    return name, k.right or (k.d and string.format("%d yd", math.floor(k.d + 0.5))) or ""
end
-- How many kinds fit. room: lines there's room for under the professions' own; keep: it's kept open, with steps under it
function PD.Fit(n, room, keep)
    local most = math.max(PD.LEAST, math.min(PD.MOST, (room or 0) - 1 - (keep and PD.KEEP_ROWS or 0)))
    if n <= most then return n, 0 end
    return most - 1, n - (most - 1)   -- (the last line says how many more)
end

-------------------------------------------------------------------------------
-- What the map shows
-------------------------------------------------------------------------------
local function icon(prof) return ns.disposition.PROF_ICON[prof] end
-- A kind's tooltip.
function PD.FillKind(tt, k, click)
    local T, M = ns.theme, ns.mapOverlay
    tt:AddLine(k.name, T.profSide[1], T.profSide[2], T.profSide[3])
    local lines = type(k.lines) == "function" and k.lines(k) or k.lines or {}
    for _, l in ipairs(lines) do
        local c = l[2]
        tt:AddLine(l[1], c and c[1] or 1, c and c[2] or 1, c and c[3] or 1, true)
    end
    if k.d then tt:AddLine(string.format("The nearest is %d yd away.", math.floor(k.d + 0.5)), 1, 1, 1, true) end
    if click and k.near then
        if M.OffShownMap(k.near) then
            tt:AddLine("That's not on the map you have open: right-click the map to zoom out and find it.", T.waypoint[1], T.waypoint[2], T.waypoint[3], true)
        end
        tt:AddLine("Click: keep it on the map a while.", T.muted[1], T.muted[2], T.muted[3], true)
    end
end
-- Its place on the map: a plan entry of its own ({ goal, point }), or nil with no place known.
function PD.KindStop(k)
    local at = k.near or (k.points and k.points[1])
    if not at then return nil end
    return { point = at, goal = { key = k.key, text = k.name, prof = k.prof, icon = icon(k.prof), nearby = at.spot, points = k.points, area = #k.points > 1 or nil,
        fill = not at.spot and function(tt) PD.FillKind(tt, k) end or nil } }
end
-- A whole profession's: every kind of its own (the beasts not tried only while there's nothing else).
function PD.ProfStop(m)
    local list, pts, near, d = {}, {}, nil, nil
    for _, k in ipairs(m.kinds) do if not k.apart then list[#list + 1] = k end end
    if #list == 0 then list = m.kinds end
    local seen = {}
    for _, k in ipairs(list) do
        if not seen[k.points] then
            seen[k.points] = true
            for _, p in ipairs(k.points) do
                pts[#pts + 1] = { cont = p.cont, wx = p.wx, wy = p.wy, map = p.map, spot = p.spot,
                    fill = not p.spot and function(tt) PD.FillKind(tt, k) end or nil }
            end
            if k.near and (not d or k.d < d) then near, d = k.near, k.d end
        end
    end
    pts = ns.zoneGather.Thin(pts)
    local at = near or pts[1]
    if not at then return nil end
    return { point = at, goal = { key = "gather:" .. m.prof, text = m.prof, prof = m.prof, icon = icon(m.prof), nearby = at.spot, points = pts, area = #pts > 1 or nil,
        fill = not at.spot and function(tt) PD.FillProf(tt, m) end or nil } }
end
-- A profession's tooltip where there's no one herb or vein to go to.
function PD.FillProf(tt, m, click)
    local T = ns.theme
    tt:AddLine(PD.HeadWords(m), T.profSide[1], T.profSide[2], T.profSide[3])
    for i, k in ipairs(m.kinds) do
        if i > PD.MOST then break end
        local name, right = PD.KindWords(k, PD.Capped(m))
        tt:AddLine(name .. (right ~= "" and (": " .. right) or ""), 1, 1, 1, true)
    end
    if click then tt:AddLine(click, T.muted[1], T.muted[2], T.muted[3], true) end
end
-- The herb or vein of this profession to go to: the one the arrow and the minimap's pointer go to when it's one of
-- these, else the nearest that still raises your skill. -> the target (ProfTarget.lua's), the near spots; nil: none
function PD.Target(prof)
    local PT, NB, N = ns.profTarget, ns.nearby, ns.nav
    if not NB.COLOR[prof] then return nil end
    local me, m = N:PlayerPos(), mineOf(prof)
    if not (me and m) then return nil end
    local mine = {}
    for _, s in ipairs(NB.Spots(me.map)) do if s.prof == prof then mine[#mine + 1] = s end end
    local list = NB.Near(mine, me, { [prof] = m.rank }, PT.YARDS, PT.MAP_SPOTS)
    if #list == 0 then return nil end
    local now = PT.Now()
    if now and now.kind == "node" and now.spot.prof == prof then return now, list end
    local T = PT.Pick("minimap", nil, list)
    T.pointer = false
    return T, list
end

local function lightRow(row)
    local M = ns.mapOverlay
    if row:Target() then M.HoverProf(row)
    else
        local m = mineOf(row.prof)
        M.HoverStop(m and PD.ProfStop(m) or nil)
    end
    row:Tip()
end
local function lightKind(line)
    local k = line.kind
    if not k then GameTooltip:Hide() return end
    ns.mapOverlay.HoverStop(PD.KindStop(k))
    ns.Tip(line, "ANCHOR_RIGHT")
    PD.FillKind(GameTooltip, k, true)
    GameTooltip:Show()
end

-------------------------------------------------------------------------------
-- Pointing and clicking
-------------------------------------------------------------------------------
local function after(secs, fn)
    local gen = st.gen
    ns.hoverList.After(secs, function() if st.gen == gen then fn() end end)
end
local function enter(region) st.over = region; st.gen = st.gen + 1 end
local function leave(region)
    if st.over ~= region then return end
    st.over, st.gen = nil, st.gen + 1
    if st.open then after(PD.CLOSE, function() st.open = nil; PD.Again() end) end
end
function PD.EnterRow(row)
    enter(row)
    ns.mapOverlay.hover:Enter(row)   -- (what's lit stays while the mouse passes over)
    local shown = PD.Shown()
    if shown == row.prof then
        lightRow(row)
        return
    end
    if not shown then lightRow(row) end
    after(PD.REST, function()
        st.open = row.prof
        if shown then lightRow(row) end
        PD.Again()
    end)
end
function PD.LeaveRow(row)
    GameTooltip:Hide()
    ns.mapOverlay.hover:Leave(row)
    leave(row)
end
function PD.EnterKind(line)
    enter(line)
    ns.mapOverlay.hover:Enter(line)
    lightKind(line)
end
PD.LeaveKind = PD.LeaveRow
-- A click on a profession's line: its drawer stays open, or closes again.
function PD.ClickRow(row, button)
    if button == "RightButton" then ns.nav.OpenProfMenu() return end
    st.gen = st.gen + 1
    if pinned() == row.prof then ns.db.nav.profPinned, st.open = nil, nil
    else ns.db.nav.profPinned, st.open = row.prof, nil end
    PD.Again()
    if GameTooltip:IsOwned(row) then row:Tip() end
end
function PD.ClickKind(line, button)
    if button == "RightButton" then ns.nav.OpenProfMenu() return end
    local stop = line.kind and PD.KindStop(line.kind)
    if stop then ns.mapOverlay.HoldProf(stop) end
end

-------------------------------------------------------------------------------
-- The frames
-------------------------------------------------------------------------------
local H = 18   -- (a line's pitch: M.ROW_H, read when they're built)
local function words(w, right)
    w.text = w:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.leg = w:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    w.leg:SetPoint("RIGHT", right, 0)
    w.leg:SetJustifyH("RIGHT")
    w.text:SetPoint("RIGHT", w.leg, "LEFT", -6, 0)
    w.text:SetJustifyH("LEFT"); w.text:SetWordWrap(false)
    w.hl = w:CreateTexture(nil, "HIGHLIGHT")
    w.hl:SetAllPoints()
    w.hl:SetColorTexture(1, 1, 1, 0.1)
end
local function makeRow(list)
    local w = CreateFrame("Button", nil, list)
    w:SetHeight(H - 2)
    w.bg = w:CreateTexture(nil, "BACKGROUND"); w.bg:SetAllPoints()
    w.icon = w:CreateTexture(nil, "ARTWORK")
    w.icon:SetSize(H - 6, H - 6); w.icon:SetPoint("LEFT", 2, 0)
    w.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    w.sign = w:CreateTexture(nil, "ARTWORK")   -- (+: point or click to open; -: it's kept open)
    w.sign:SetSize(12, 12); w.sign:SetPoint("RIGHT", -2, 0)
    words(w, -18)
    w.text:SetPoint("LEFT", w.icon, "RIGHT", 6, 0)
    ns.hoverList.Cover(w, H, H - 2)
    w:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    w:SetScript("OnEnter", PD.EnterRow)
    w:SetScript("OnLeave", PD.LeaveRow)
    w:SetScript("OnClick", PD.ClickRow)
    function w:Target() return PD.Target(self.prof) end
    function w:Tip()
        local click = (pinned() == self.prof and "Click: close the list. " or "Click: keep the list open. ") .. "Right-click: how profession steps show."
        local M, PT = ns.mapOverlay, ns.profTarget
        local T, stop = M.ProfPointed()
        ns.Tip(self, "ANCHOR_RIGHT")
        if T then
            local o = PT.About(T, stop, M.OffShownMap(T.point))
            o.click = click
            PT.Fill(GameTooltip, T, o)
        else
            local m = mineOf(self.prof)
            if m then PD.FillProf(GameTooltip, m, click) end
        end
        GameTooltip:Show()
    end
    return w
end
local function makeKind(d)
    local w = CreateFrame("Button", nil, d)
    w:SetHeight(H)   -- (they touch: no gap for the mouse)
    words(w, -8)
    w.text:SetPoint("LEFT", 12, 0)
    w:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    w:SetScript("OnEnter", PD.EnterKind)
    w:SetScript("OnLeave", PD.LeaveKind)
    w:SetScript("OnClick", PD.ClickKind)
    return w
end
local function makeDrawer(list)
    local d = CreateFrame("Frame", nil, list)
    d:Hide()
    d:SetFrameLevel(list:GetFrameLevel() + 20)   -- (over the steps' own lines and buttons)
    d:EnableMouse(true)                          -- (a click doesn't go through to the step under it)
    d.bg = d:CreateTexture(nil, "BACKGROUND"); d.bg:SetAllPoints()
    ns.theme:PaintGround(d.bg, 1)
    d.edge = d:CreateTexture(nil, "BORDER")
    d.edge:SetPoint("TOPLEFT"); d.edge:SetPoint("BOTTOMLEFT"); d.edge:SetWidth(3)
    d.foot = d:CreateTexture(nil, "BORDER")
    d.foot:SetPoint("BOTTOMLEFT"); d.foot:SetPoint("BOTTOMRIGHT"); d.foot:SetHeight(1)
    d.head = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    d.head:SetPoint("TOPLEFT", 10, -3); d.head:SetPoint("TOPRIGHT", -8, -3)
    d.head:SetJustifyH("LEFT"); d.head:SetWordWrap(false)
    d.lines = {}
    d:SetScript("OnEnter", function(self) enter(self) end)
    d:SetScript("OnLeave", function(self) leave(self) end)
    d:SetScript("OnHide", function() st.open, st.over, st.gen = nil, nil, st.gen + 1 end)   -- (the map closed, or the Router rolled up)
    return d
end
function PD._Frames() return rows, drawer end   -- (tests)

-- The lines, their words. -> how many there are
function PD.Fill(list)
    H = ns.mapOverlay.ROW_H
    local mine = PD.Mine()
    local c = ns.theme.profSide
    for i, m in ipairs(mine) do
        local w = rows[i] or makeRow(list)
        rows[i] = w
        w.prof = m.prof
        w.icon:SetTexture(icon(m.prof))
        w.bg:SetColorTexture(c[1], c[2], c[3], PD.Shown() == m.prof and 0.28 or 0.12)
        w.sign:SetTexture(pinned() == m.prof and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
        local text, d = PD.RowWords(m)
        w.text:SetText(text)
        w.leg:SetText(d and string.format("%d yd", math.floor(d + 0.5)) or "")
        w:Show()
    end
    for i = #mine + 1, #rows do rows[i]:Hide() end
    return #mine
end
-- The drawer's lines, for this much room (in lines). -> the height it takes from the steps (0: it lies over them)
function PD.FillDrawer(list, room)
    local prof = PD.Shown()
    local m = prof and mineOf(prof)
    if not m then
        if drawer and drawer:IsShown() then drawer:Hide() end
        return 0
    end
    drawer = drawer or makeDrawer(list)
    local d, c = drawer, ns.theme.profSide
    d.edge:SetColorTexture(c[1], c[2], c[3], 1)
    d.foot:SetColorTexture(c[1], c[2], c[3], 0.8)
    d.head:SetText(PD.HeadWords(m))
    local keep = prof == pinned()
    local n, more = PD.Fit(#m.kinds, room, keep)
    local total = n + (more > 0 and 1 or 0)
    for i = 1, total do
        local w = d.lines[i] or makeKind(d)
        d.lines[i] = w
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", 0, -i * H); w:SetPoint("TOPRIGHT", 0, -i * H)
        w.kind = i <= n and m.kinds[i] or nil
        if w.kind then
            local name, right = PD.KindWords(w.kind, PD.Capped(m))
            w.text:SetText(name); w.leg:SetText(right)
        else
            w.text:SetText(string.format("|cff%sand %d more|r", ns.theme.muted.hex, more)); w.leg:SetText("")
        end
        w:Show()
    end
    for i = total + 1, #d.lines do d.lines[i].kind = nil; d.lines[i]:Hide() end
    local tall = (total + 1) * H + 4
    d:SetHeight(tall)
    d:Show()
    return keep and tall or 0
end
-- Everything in its place. head: M.HeadLayout's
function PD.Place(head)
    for i, y in ipairs(head.gather or {}) do
        local w = rows[i]
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", 8, y); w:SetPoint("TOPRIGHT", -8, y)
    end
    if drawer and drawer:IsShown() and head.drawer then
        drawer:ClearAllPoints()
        drawer:SetPoint("TOPLEFT", 8, head.drawer); drawer:SetPoint("TOPRIGHT", -8, head.drawer)
    end
end
function PD.HideAll()
    for _, w in ipairs(rows) do w:Hide() end
    if drawer then drawer:Hide() end
end

ns:OnLoad(function()
    ns.settings:AddCheck{ group = "route", topic = "travel.map", window = "map", label = "Your professions at the top of the Flow Router",
        note = "(a line each; point at one for what this zone has)",
        tip = "A line for each gathering profession you have: Herbalism, Mining, Skinning and Fishing. Point at one: the map shows its places, and a list opens with every kind this zone has. Point at a kind for where it is and what it's good for; click it to keep it on the map a while. Click the line to keep its list open. Off: one line, for the nearest herb or ore.",
        get = PD.On, set = PD.Set }
end)
