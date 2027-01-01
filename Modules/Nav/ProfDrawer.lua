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
-- (26.52.125) One row of tabs, not a line each: "it would be nice if we could fit all those on one bar. Having 4 bars for
-- those, rough ... all 4 are up there kind of like tabs ... the user hovers or clicks to pin, click again to close".
--     [icon]! Buy 18 Hot Spices   [icon] 207   [icon] 232   [icon] 123              -
-- Your profession step first, then a tab a gathering profession you have (UI/Tabs.lua: names while there's room, then
-- numbers, always the icons; grey: nothing in this zone), under your waypoint's line and above the route:
--   point at one   its places light on the map; once the mouse has come to rest there (PD.REST) the drawer opens under the
--                  row, over the steps, with every kind this zone has (Crafting/ZoneGather.lua), or the step's what, where
--                  and why. From tab to tab after that: at once. On its way down or up through a tab: nothing changes
--   point at a kind   only that kind's places, and its tooltip says what it needs, gives and is good for
--   click a kind   its places stay on the map a while (M.HOLD)
--   click a tab    its drawer stays open and the steps move down under it; again: closed. Another one pointed at then
--                  lies over it, and it comes back after. Right-click: its menu (StepMenu.lua)
--   the - at the right end closes whatever is open
--
-- With the setting off, the one line of before (M.MakeProfRow) stands there instead.
-------------------------------------------------------------------------------

local _, ns = ...
local PD = {}
ns.profDrawer = PD

PD.REST = 0.3      -- seconds the mouse rests on a tab before its drawer opens
PD.LOOK = 0.1      -- ... and over the last of them it has moved less than
PD.STILL = 8       -- this many screen units: a slow way across the row isn't a rest
PD.AIM = 0.2       -- on another tab on the way down into the open drawer: this long before it's that one's
PD.CLOSE = 0.3     -- seconds after it has left the row and the drawer
PD.MOST = 14       -- kinds the drawer lists
PD.LEAST = 3       -- however little room there is
PD.KEEP_ROWS = 3   -- steps still shown under a drawer that's kept open
PD.NAMES = 3       -- kinds the drawer's first line names
PD.STEP = "step"   -- the profession step's tab

-- open: the tab whose drawer the mouse opened; over: what it's on; last: what it left a moment ago; warm: a drawer has
-- opened on this visit, so the next tab's comes at once; about: the tab whose places the map lights
local st = { open = nil, over = nil, gen = 0 }
PD._st = st
local row, drawer = nil, nil

function PD.On() return ns.db.nav.profRows ~= false end
function PD.Set(on)
    ns.db.nav.profRows = on and true or false
    PD.Forget()
    PD.Again()
end
function PD.Forget() st.open, st.over, st.last, st.warm, st.gen = nil, nil, nil, nil, st.gen + 1 end
local function pinned() return ns.db.nav.profPinned or nil end
-- The professions with a tab now ({} when they're off).
-- (26.53.196) After those that gather: one at its training cap whose next rank can be learned now (CraftCap.lua CC.Ready).
function PD.Mine()
    if not PD.On() then return {} end
    local here, more = ns.zoneGather.Now(), ns.craftCap.Ready()
    if #more == 0 then return here end
    local out = {}
    for _, m in ipairs(here) do out[#out + 1] = m end
    for _, m in ipairs(more) do out[#out + 1] = m end
    return out
end
-- How a profession at its cap goes on, or nil (CC.Way).
function PD.Train(m)
    if not PD.Capped(m) or ns.tests and ns.tests.running and not ns.craftCap.testing then return nil end
    return ns.craftCap.Way(m.prof)
end
-- Its place, as a plan entry; nil: none known, or it's done where you stand (a book in your bags).
function PD.TrainStop(w)
    return w and w.goal and w.spot and { goal = w.goal, point = w.spot } or nil
end
local function mineOf(prof)
    for _, m in ipairs(PD.Mine()) do if m.prof == prof then return m end end
    return nil
end
-- The profession step with a tab (ProfTarget.lua's target), or nil: none, or they're steps of the route. Your next one also
-- while the minimap's pointer goes to a herb nearer by: the tab doesn't come and go with every herb you pass.
function PD.StepTarget()
    if not PD.On() then return nil end
    local PT = ns.profTarget
    local T = PT.Pick(ns.nav.ProfShow(), ns.nav.profChoice, {})
    if T and T.pointer then
        local now = PT.Now()
        T.pointer = now ~= nil and now.kind == "step"
    end
    return T
end
function PD.Has(key)
    if key == PD.STEP then return PD.StepTarget() ~= nil end
    return mineOf(key) ~= nil
end
-- Do the tabs say this target already? (Then the one line of before stays away.)
function PD.Covers(T) return PD.On() and (T.kind ~= "node" or PD.Has(T.spot.prof)) end
-- The tab whose drawer shows: the one pointed at, else the one kept open.
function PD.Shown()
    local key = st.open or pinned()
    return key and PD.Has(key) and key or nil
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
function PD.Capped(m) return not m.unsure and (m.max or 0) > 0 and m.rank >= m.max and m.rank < ns.skinLog.TOP end
local function rankText(m)
    if m.unsure then return m.prof end
    return string.format("%s %d/%d", m.prof, m.rank, m.max or 0) .. (m.about and m.about.on and string.format(" (+%d on you)", m.about.on) or "") .. (PD.Capped(m) and " (your cap: train first)" or "")
end
-- The drawer's first line: "Herbalism 207/225: Liferoot, Goldthorn, Fadeleaf", nearest first; and the yards to the
-- nearest (nil: none).
function PD.RowWords(m)
    if m.train then return rankText(m), nil end   -- (what to train stands under it)
    if m.note then return rankText(m) .. ": " .. (m.about and m.about.brief or m.note), nil end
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
-- A profession in a few words, for a tooltip.
function PD.HeadWords(m)
    local n = 0
    for _, k in ipairs(m.kinds) do if not k.apart then n = n + 1 end end
    local s = rankText(m)
    if #m.kinds == 0 then return s .. ": " .. (m.note or "nothing here") end
    s = s .. string.format(": %d kind%s in this zone", n, n == 1 and "" or "s")
    return m.note and (s .. ", " .. m.note) or s
end
-- A kind's line. -> its name, the words at its right
function PD.KindWords(k, capped)
    local T = ns.theme
    local name = k.name
    if k.first then   -- (white: a place to fish your step doesn't go to)
        if k.goesThere ~= false then name = "|cff" .. T.good.hex .. name .. "|r" end
    elseif k.apart or k.up == false then name = "|cff" .. T.muted.hex .. name .. "|r"
    elseif k.up and not capped then name = name .. " |cff" .. T.good.hex .. "+skill|r" end
    return name, k.right or (k.d and string.format("%d yd", math.floor(k.d + 0.5))) or ""
end
-- How many kinds fit. room: lines there's room for under the tabs; keep: it's kept open, with steps under it
function PD.Fit(n, room, keep)
    local most = math.max(PD.LEAST, math.min(PD.MOST, (room or 0) - 1 - (keep and PD.KEEP_ROWS or 0)))
    if n <= most then return n, 0 end
    return most - 1, n - (most - 1)   -- (the last line says how many more)
end

-- The tabs, as UI/Tabs.lua takes them: your profession step, then each profession.
function PD.Tabs()
    local out = {}
    local T = PD.StepTarget()
    if T then
        out[1] = { key = PD.STEP, icon = ns.mapOverlay.ProfStepIcon(T.goal), mark = "!", stretch = true,
                   name = ns.craftFirst.Text(T.goal) or "Your next profession step" }
    end
    for _, m in ipairs(PD.Mine()) do
        out[#out + 1] = { key = m.prof, icon = ns.disposition.PROF_ICON[m.prof], name = m.prof, number = not m.unsure and m.rank or nil,
                          dim = #m.kinds == 0 and not m.more and not m.train }
    end
    return out
end
-- Pure: from where the mouse was a moment ago to where it is: along the row, or down or up through it?
function PD.Along(dx, dy) return math.abs(dy) <= math.max(3, math.abs(dx) * 0.35) end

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
    if click and k.pick then
        tt:AddLine(k.picked and "Click: back to Flow's own choice." or "Click: make this your Fishing step.", T.muted[1], T.muted[2], T.muted[3], true)
    elseif click and k.near then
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
function PD.FillProf(tt, m)
    local T = ns.theme
    tt:AddLine(PD.HeadWords(m), T.profSide[1], T.profSide[2], T.profSide[3])
    for i, k in ipairs(m.kinds) do
        if i > PD.MOST then break end
        local name, right = PD.KindWords(k, PD.Capped(m))
        tt:AddLine(name .. (right ~= "" and (": " .. right) or ""), 1, 1, 1, true)
    end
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

-- (26.53.61) Why there's no place to show, for the line on the map: of a kind here, what its profession says of all its
-- places (the zoneGather's nowhere); with no kind here, why there's none.
function PD.Nowhere(m)
    local def = ns:Get("zoneGather", m.prof) or {}
    if #m.kinds > 0 then return def.nowhere end
    return m.note or def.none
end
-- A tab's places, lit on the map. (The row is what's pointed at, whichever tab: its Target() and Tip() are that one's.)
local function light(key)
    local M = ns.mapOverlay
    row.about = key
    if row:Target() then M.HoverProf(row) return end
    local m = mineOf(key)
    M.HoverStop(m and (m.train and PD.TrainStop(PD.Train(m)) or PD.ProfStop(m)) or nil, m and m.prof, m and PD.Nowhere(m))
end
local function lightKind(line)
    local k = line.kind
    if line.train then
        local stop = PD.TrainStop(line.train)
        if stop then ns.mapOverlay.HoverStop(stop, line.train.prof) end
        ns.Tip(line, "ANCHOR_RIGHT")
        for i, l in ipairs(ns.craftCap.WayTip(line.train)) do GameTooltip:AddLine(l, 1, 1, i == 1 and 1 or 0.8, true) end
        GameTooltip:Show()
        return
    end
    if line.step or line.rest then
        if line.step then light(PD.STEP); PD.TipOfCustom(line) return end
        ns.Tip(line, "ANCHOR_RIGHT")
        PD.FillRest(GameTooltip, line.rest)
        GameTooltip:Show()
        return
    end
    if not k then GameTooltip:Hide() return end
    PD.kindTip = line
    ns.mapOverlay.HoverStop(PD.KindStop(k), k.name, (ns:Get("zoneGather", k.prof) or {}).nowhere)
    PD.TipOfKind(line)
end
function PD.TipOfKind(line)
    ns.Tip(line, "ANCHOR_RIGHT")
    PD.FillKind(GameTooltip, line.kind, true)
    GameTooltip:Show()
end
-- (26.53.91) "It'd be really nice if ... you click on buy the recipe, and ... add to my custom route, and if I hold control,
-- it says set as custom route": the drawer's line for a step (26.53.95: in place of "Open this step", which is on its
-- right-click). Its words, its click and its tooltip are every such entry's (Nav.lua N.CustomLink).
function PD.TipOfCustom(line)
    local it = ns.nav.CustomLink(line.step.goal)
    ns.Tip(line, "ANCHOR_RIGHT")
    GameTooltip:AddLine(it.text, 1, 1, 1)
    GameTooltip:AddLine(it.tip, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
end
function PD.CustomWords(line, ctrl)
    local it = ns.nav.CustomLink(line.step.goal, ctrl)
    ns.ui.Say(line.text, string.format("|cff%s%s|r", it.disabled and ns.theme.muted.hex or "ffd200", it.text))
end
-- (26.53.61) Ctrl down or up over a kind or a tab: its tooltip again, with the rest or without.
function PD.CtrlChanged()
    local line = PD.kindTip
    if line and line.kind and line:IsVisible() and GameTooltip:IsOwned(line) then PD.TipOfKind(line) return true end
    if row and row.about ~= PD.STEP and row:IsVisible() and GameTooltip:IsOwned(row) then row:Tip() return true end
    return false
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if key == "LCTRL" or key == "RCTRL" then pcall(PD.CtrlChanged) end
end)

-------------------------------------------------------------------------------
-- Pointing and clicking
-------------------------------------------------------------------------------
local function after(secs, fn)
    local gen = st.gen
    ns.hoverList.After(secs, function() if st.gen == gen then fn() end end)
end
local function enter(region)
    st.from = st.over or st.last
    st.over, st.last, st.gen = region, nil, st.gen + 1
end
local function leave(region)
    if st.over ~= region then return end
    st.over, st.last, st.gen = nil, region, st.gen + 1
    after(PD.CLOSE, function()
        st.last, st.warm = nil, nil
        if st.open then st.open = nil; PD.Again() end
    end)
end
-- Where the mouse was a moment ago, while it's on the row: twenty times a second, the last two kept.
function PD.Track(elapsed)
    if not (st.over and st.over.inRow) then return end
    st.acc = (st.acc or 0) + (elapsed or 0)
    if st.acc < 0.05 then return end
    st.acc, st.wasX, st.wasY = 0, st.atX, st.atY
    st.atX, st.atY = ns.CursorAt()
end
local function along()
    if not st.wasX then return true end
    local x, y = ns.CursorAt()
    return PD.Along(x - st.wasX, y - st.wasY)
end
local function show(tab)
    st.open, st.warm = tab.key, true
    PD.Again()
    light(tab.key)
    row:Tip()
end
-- Shows a tab's drawer once the mouse has been on it for so long and has come to rest.
local function settle(tab, secs)
    after(math.max(0, secs - PD.LOOK), function()
        local x, y = ns.CursorAt()
        after(PD.LOOK, function()
            local nx, ny = ns.CursorAt()
            if math.abs(nx - x) + math.abs(ny - y) > PD.STILL then settle(tab, PD.LOOK) else show(tab) end
        end)
    end)
end
function PD.EnterTab(tab)
    enter(tab)
    ns.mapOverlay.hover:Enter(tab)   -- (what's lit stays while the mouse passes over)
    local shown, beside = PD.Shown(), st.from and st.from.inRow
    if not beside then st.acc, st.wasX, st.wasY, st.atX, st.atY = 0, nil, nil, nil, nil end
    if not shown or shown == tab.key then light(tab.key) end
    if shown == tab.key and st.warm then st.open = tab.key; row:Tip()
    elseif beside and st.warm and along() then show(tab)
    else settle(tab, beside and st.warm and PD.AIM or PD.REST) end
end
function PD.LeaveTab(tab)
    GameTooltip:Hide()
    ns.mapOverlay.hover:Leave(tab)
    leave(tab)
end
function PD.EnterKind(line)
    enter(line)
    ns.mapOverlay.hover:Enter(line)
    lightKind(line)
end
PD.LeaveKind = PD.LeaveTab
-- A click on a tab: its drawer stays open, or closes again.
function PD.ClickTab(tab, button)
    if button == "RightButton" then
        local T = tab.key == PD.STEP and PD.StepTarget() or nil
        ns.nav.OpenProfMenu(T and { goal = T.goal, point = T.point, owner = tab } or tab.key ~= PD.STEP and ns.stepMenu.Tab(tab.key, tab) or nil)
        return
    end
    if pinned() == tab.key and PD.Shown() == tab.key then PD.Collapse() return end
    st.gen = st.gen + 1
    ns.db.nav.profPinned = tab.key
    show(tab)
end
-- Whatever is open, closed: the - at the row's right end.
function PD.Collapse()
    ns.db.nav.profPinned, st.tall = nil, nil
    st.open, st.warm, st.gen = nil, nil, st.gen + 1
    GameTooltip:Hide()
    PD.Again()
end
function PD.ClickKind(line, button)
    if line.train and button ~= "RightButton" then
        if not line.train.no and not ns.craftCap.Leads(line.train) then GameTooltip:Hide(); ns.craftCap.Take(line.train.prof); PD.Again() end
        return
    end
    if button == "RightButton" then
        local at = line.step or line.kind and PD.KindStop(line.kind)
        ns.nav.OpenProfMenu(at and { goal = at.goal, point = at.point, prof = line.kind and line.kind.prof, owner = line }
            or line.kind and { prof = line.kind.prof } or line.train and ns.stepMenu.Tab(line.train.prof, line) or nil)
        return
    end
    if line.step then
        local it = ns.nav.CustomLink(line.step.goal)
        if not it.disabled then GameTooltip:Hide(); it.func(); PD.Again() end
        return
    end
    if line.rest then return end
    if line.kind and line.kind.pick then GameTooltip:Hide(); line.kind.pick(); PD.Again() return end   -- (a place to fish)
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
    local w = ns.ui.Tabs(list, { height = H - 2, below = 2, right = 18, tint = function() return ns.theme.profSide end,
                                 onEnter = PD.EnterTab, onLeave = PD.LeaveTab, onClick = PD.ClickTab })
    ns.hoverList.Cover(w, H, H - 2)
    w:EnableMouse(true)   -- (between the tabs and past them is still on the row)
    w:SetScript("OnEnter", enter)
    w:SetScript("OnLeave", leave)
    ns.perf.SetOnUpdate(w, function(_, elapsed) PD.Track(elapsed) end)
    -- The - at its end closes what's open; there only while something is.
    local x = CreateFrame("Button", nil, w)
    x.inRow = true
    x:SetSize(14, 14); x:SetPoint("RIGHT", -1, 0)
    x:SetHitRectInsets(-2, -1, -1, -3)
    x.icon = x:CreateTexture(nil, "ARTWORK"); x.icon:SetAllPoints()
    x.icon:SetTexture("Interface\\Buttons\\UI-MinusButton-Up")
    x.hl = x:CreateTexture(nil, "HIGHLIGHT"); x.hl:SetAllPoints(); x.hl:SetColorTexture(1, 1, 1, 0.2)
    ns.TipOnHover(x, { "Close the list" })
    x:HookScript("OnEnter", enter)
    x:HookScript("OnLeave", leave)
    x:SetScript("OnClick", PD.Collapse)
    x:Hide()
    w.close = x
    function w:Target()
        if self.about == PD.STEP then return PD.StepTarget() end
        return PD.Target(self.about)
    end
    function w:Tip()
        local key = self.about
        if key == PD.STEP then GameTooltip:Hide() return end   -- (its drawer says it all)
        local click = (pinned() == key and "Click: close the list. " or "Click: keep the list open. ") .. "Right-click: menu."
        local M, PT = ns.mapOverlay, ns.profTarget
        local T, stop = M.ProfPointed()
        ns.Tip(self, "ANCHOR_RIGHT")
        if T then
            local o = PT.About(T, stop, M.OffShownMap(T.point))
            o.click = click
            PT.Fill(GameTooltip, T, o)
        else
            local m, c, g = mineOf(key), ns.theme.profSide, ns.theme.muted
            if m then GameTooltip:AddLine(PD.HeadWords(m), c[1], c[2], c[3], true) end
            for _, l in ipairs(m and m.about and m.about.tip and m.about.tip(ns.nav.CtrlHeld()) or {}) do
                local k = l[2]
                GameTooltip:AddLine(l[1], k and k[1] or 1, k and k[2] or 1, k and k[3] or 1, true)
            end
            GameTooltip:AddLine(click, g[1], g[2], g[3], true)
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
    d.leg = d:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    d.leg:SetPoint("TOPRIGHT", -8, -3)
    d.head:SetPoint("TOPLEFT", 10, -3); d.head:SetPoint("TOPRIGHT", d.leg, "TOPLEFT", -6, 0)
    d.head:SetJustifyH("LEFT"); d.head:SetWordWrap(false)
    d.body = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (a step's what, where and why)
    d.body:SetPoint("TOPLEFT", 12, -H)
    d.body:SetJustifyH("LEFT"); d.body:SetJustifyV("TOP")
    d.lines = {}
    d:SetScript("OnEnter", function(self)
        enter(self)
        if PD.Shown() == PD.STEP then ns.mapOverlay.hover:Enter(self); light(PD.STEP) end   -- (the step's place, all over its words)
    end)
    d:SetScript("OnLeave", function(self)
        ns.mapOverlay.hover:Leave(self)
        leave(self)
    end)
    d:SetScript("OnHide", PD.Forget)   -- (the map closed, or the Router rolled up)
    return d
end
function PD._Frames() return row, drawer end   -- (tests)

-- The tabs. -> is there a row of them
function PD.Fill(list)
    H = ns.mapOverlay.ROW_H
    local tabs = PD.Tabs()
    if #tabs == 0 then
        if row then row:Hide() end
        return false
    end
    row = row or makeRow(list)
    row:Put(tabs, list:GetWidth() - 16)
    local shown = PD.Shown()
    row:Choose(PD.Has(pinned()) and pinned() or nil, shown)
    row.close:SetShown(shown ~= nil)
    row:Show()
    return true
end

-- A step's words, for the drawer and for a tooltip.
local function aboutStep(T, click)
    local PT, M = ns.profTarget, ns.mapOverlay
    local o = PT.About(T, nil, M.OffShownMap(T.point))
    o.click = click
    return o
end
function PD.FillStep(tt, T, click) ns.profTarget.Fill(tt, T, aboutStep(T, click)) end
function PD.StepWords(T)
    local lines = ns.profTarget.Lines(T, aboutStep(T, "Click the tab: " .. (pinned() == PD.STEP and "close this. " or "keep this open. ") .. "Right-click: menu."))
    local out = {}
    for i = 2, #lines do
        local c = lines[i][2]
        out[#out + 1] = c and string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), lines[i][1]) or lines[i][1]
    end
    return lines[1][1], table.concat(out, "\n")
end
-- The kinds there was no room for.
function PD.FillRest(tt, rest)
    local T = ns.theme
    tt:AddLine("Also in this zone", T.profSide[1], T.profSide[2], T.profSide[3])
    for _, k in ipairs(rest) do
        local name, right = PD.KindWords(k)
        tt:AddLine(name .. (right ~= "" and (": " .. right) or ""), 1, 1, 1, true)
    end
end

-- The drawer's i-th line, `top` under its own top.
local function lineAt(d, i, top, text, right)
    local w = d.lines[i] or makeKind(d)
    d.lines[i] = w
    w.kind, w.rest, w.step, w.train = nil, nil, nil, nil
    ns.ui.Across(w, -top, 0)
    ns.ui.Say(w.text, text); ns.ui.Say(w.leg, right or "")
    w:Show()
    return w
end
-- A profession's contents, a step's. -> how many lines, how tall
local function fillKinds(d, m, list, room, keep)
    local head, far = PD.RowWords(m)
    ns.ui.Say(d.head, head)
    ns.ui.Say(d.leg, far and string.format("%d yd", math.floor(far + 0.5)) or "")
    -- (26.53.196) At its cap: what to train, who from and where, and the line that takes you there; then what's here.
    local way, used, down = PD.Train(m), 0, 0
    if way then
        d.body:SetWidth(list:GetWidth() - 16 - 20)
        d.body:SetHeight(0)
        d.body:SetText("Next: " .. way.words .. ".")
        down = (d.body:GetStringHeight() or 0) + 4
        d.body:Show()
        if way.ready then
            used = 1
            local leads = ns.craftCap.Leads(way)
            lineAt(d, 1, H + down, string.format("|cff%s%s|r", (leads or way.no) and ns.theme.muted.hex or "ffd200", leads and ns.craftCap.ON or ns.craftCap.GO)).train = way
        end
    else d.body:Hide() end
    local n, more = PD.Fit(#m.kinds, room - used - math.ceil(down / H), keep)
    for i = 1, n do lineAt(d, used + i, down + (used + i) * H, PD.KindWords(m.kinds[i], PD.Capped(m))).kind = m.kinds[i] end
    n = n + used
    if more > 0 then
        local w = lineAt(d, n + 1, down + (n + 1) * H, string.format("|cff%sand %d more|r", ns.theme.muted.hex, more))
        w.rest = {}
        for i = n - used + 1, #m.kinds do w.rest[#w.rest + 1] = m.kinds[i] end
        n = n + 1
    end
    return n, down + (n + 1) * H + 4
end
local function fillStep(d, T, list, room, keep)
    local head, body = PD.StepWords(T)
    ns.ui.Say(d.head, head)
    ns.ui.Say(d.leg, T.kind == "here" and "here" or T.d and string.format("%d yd", math.floor(T.d + 0.5)) or "")
    d.body:SetWidth(list:GetWidth() - 16 - 20)
    d.body:SetHeight(0)
    d.body:SetText(body)
    -- (Too little room: the words are cut with "...", and stand whole in the line's tooltip.)
    local tall = math.min(d.body:GetStringHeight() or 0, math.max(PD.LEAST, room - 3 - (keep and PD.KEEP_ROWS or 0)) * H)
    d.body:SetHeight(tall)
    d.body:Show()
    local w = lineAt(d, 1, H + tall + 4, "")
    w.step = T
    PD.CustomWords(w)
    return 1, H * 2 + tall + 8
end
-- The drawer's contents, for this much room (in lines). -> the height it takes from the steps (0: it lies over them).
-- One pointed at lies over the one that's kept open, at least as tall, so no step moves meanwhile.
function PD.FillDrawer(list, room)
    local key = PD.Shown()
    local T = key == PD.STEP and PD.StepTarget() or nil
    local m = key and mineOf(key)
    if not (T or m) then
        st.tall = nil
        if drawer and drawer:IsShown() then drawer:Hide() end
        return 0
    end
    drawer = drawer or makeDrawer(list)
    local d, c = drawer, ns.theme.profSide
    d.edge:SetColorTexture(c[1], c[2], c[3], 1)
    d.foot:SetColorTexture(c[1], c[2], c[3], 0.8)
    local keep = key == pinned()
    local n, tall
    if T then n, tall = fillStep(d, T, list, room, keep) else n, tall = fillKinds(d, m, list, room, keep) end
    for i = n + 1, #d.lines do local w = d.lines[i]; w.kind, w.rest, w.step, w.train = nil, nil, nil, nil; w:Hide() end
    if keep then st.tall = tall
    elseif not PD.Has(pinned()) then st.tall = nil end
    d:SetHeight(math.max(tall, st.tall or 0))
    d:Show()
    return st.tall or 0
end
-- Everything in its place. head: M.HeadLayout's
function PD.Place(head)
    local function put(w, y) if w and y then ns.ui.Across(w, y) end end
    put(row, head.tabs)
    put(drawer, head.drawer)
end
function PD.HideAll()
    if row then row:Hide() end
    if drawer then drawer:Hide() end
end

-- Its words follow Ctrl while the drawer is open, wherever the mouse is.
ns.nav.OnCtrl(function(ctrl)
    local w = drawer and drawer:IsShown() and drawer.lines[1]
    if not (w and w.step and w:IsShown()) then return end
    PD.CustomWords(w, ctrl)
    if GameTooltip:IsOwned(w) then PD.TipOfCustom(w) end
end)

ns:OnLoad(function()
    ns.settings:AddCheck{ group = "route", topic = "travel.map", window = "map", label = "Your professions at the top of the Flow Router",
        note = "(a tab each; point at one for what this zone has)",
        tip = "One row of tabs: your profession step, then each gathering profession you have (Herbalism, Mining, Skinning, Fishing). Rest on one: the map shows its places, and a list opens with every kind this zone has. Point at a kind for where it is and what it's good for; click it to keep it on the map a while. Click the tab to keep its list open, click it again to close it. Off: one line, for your profession step or the nearest herb or ore.",
        get = PD.On, set = PD.Set }
end)
