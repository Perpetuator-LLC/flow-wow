-------------------------------------------------------------------------------
-- Flow - Nav/PlanView.lua
-- Flow Planner's window (26.52.49): on the left what you want to do, on the right your route, stop by stop (26.53.121, PlanList.lua).
--
-- "Allow the user to state their intent clearly and easily": ticks, not sentences (nothing in the game can understand
-- those), each saying how much it covers. A tick is the route's own (FlowPlan.lua, 26.53.132), so the right side shows what it does.
--
-- V.Wishes and PL.Lines are pure: what's ticked and the route in, the lines of each list out. The window draws them.
-------------------------------------------------------------------------------

local _, ns = ...
local FP, PL, PM = ns.flowPlan, ns.planList, ns.planMoves
local V = {}
ns.planView = V
local frame

V.WIDTH, V.LEFT_W = 790, 286
V.ROWS, V.ROW_H = 22, 18
V.TOP = 74            -- where the lists start
V.DETAILS_H = 62
V.offset = { left = 0, right = 0 }
V.open = {}           -- [a stop's key] = true: its quests are shown
V.openKind = {}       -- later, drop, skipped, waits
V.HINT = "|cff888888Point at a line to read all of it here. Click a stop to see what's in it; drag it to another place in the list.|r"
V.GREY, V.GOLD = "|cff999999", "|cffffd200"

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-------------------------------------------------------------------------------
-- What the lists say
-------------------------------------------------------------------------------

-- Pure: the left list. o: FP.Choices' answer; o.all: every dungeon at your level.
-- -> { { head } | { text, right, on, set = fn, tip } | { text, link, set, tip } | { say } }
function V.Wishes(o)
    local out = {}
    local function add(l) out[#out + 1] = l end
    if o.leads then add({ say = o.leads, tip = { "What decides your route now", o.leads } }) end
    if o.offer then
        local names = table.concat(o.offer, ", ")
        add({ head = "From your earlier plan" })
        add({ say = names, tip = { "From your earlier plan", names .. ". You ticked these before a tick here changed your route, and never started that plan." } })
        add({ text = "Tick them on your route", link = true, set = FP.TakeOffer, tip = { "Tick them on your route", names .. ". Undo takes them back." } })
        add({ text = "Forget them", link = true, set = FP.ForgetOffer, tip = { "Forget them", "Your route stays as it is." } })
    end
    if o.lines then
        add({ head = "Your custom route" })
        for i, title in ipairs(o.lines) do
            add({ text = title, on = true, line = i, set = function() FP.RemoveLine(i) end, tip = { title, "A line of your custom route. Click: take it out." } })
        end
    end
    add({ head = "Quests" })
    if o.focus then
        add({ text = ns.focusMode.ROW, on = o.focus.checked, focus = true, set = FP.ToggleFocus, tip = o.focus.tipLines })
    end
    for _, k in ipairs(o.kinds) do
        add({ text = k.name, on = k.on, kindOf = k.key, set = function() FP.SetKind(k.key, not k.on, k.name) end, tip = { k.name, k.tip } })
    end
    for _, q in ipairs(o.quests) do
        add({ text = q.title, right = q.words, on = true, set = function() FP.SetQuest(q.id, false, q.title) end, quest = q.id,
            tip = { q.title, (q.line and "Its quest line, which you added. " or "A quest you added: " .. q.words .. ". ") .. "It's on your route wherever it is, until it's done. Click: take it out." } })
    end
    add({ head = "Dungeons" })
    if not o.dungeons then
        add({ say = o.why == "reading" and "Reading the dungeons' quests..." or "Questie's quest data is needed for these." })
    else
        local hidden = 0
        for _, d in ipairs(o.dungeons) do
            if d.on or d.n > 0 or o.all then
                add({ text = d.name, right = d.words, on = d.on, stale = d.stale, run = d.key, set = function() FP.SetRun(d.key, not d.on, d.name) end,
                    tip = { d.name, "Puts this run on your route: the quests to take for it, what has to be handed in first, then its entrance. For you there: " .. d.words .. ".",
                        d.lo and string.format("Level %s. Whether you'd find a group, the game doesn't say.", d.hi and d.hi ~= d.lo and (d.lo .. " to " .. d.hi) or tostring(d.lo)) or "Whether you'd find a group, the game doesn't say." } })
            else hidden = hidden + 1 end
        end
        if hidden > 0 or o.all then
            add({ text = o.all and "Fewer" or string.format("%d more with no quest for you", hidden), link = true, set = function() V.allDungeons = not V.allDungeons end,
                tip = { o.all and "Fewer" or "More dungeons", "The dungeons at your level that have no quest for you." } })
        end
        if #o.dungeons == 0 then add({ say = "None at your level." }) end
    end
    add({ head = o.zoneHead or o.zonesFirst and "Zones: new quests from the ticked ones" or "Zones: only the ticked ones" })
    local does = o.zonesFirst and "Ticked: its new quests are on your route, once what you started is done. Not ticked: none are, but the quests you started there count."
        or "Ticked: its quests are on your route. Not ticked: they aren't."
    for _, z in ipairs(o.zones) do
        add({ text = z.name, right = z.words, on = z.on, stale = z.stale, zone = z.zone, set = function() FP.SetZone(z.zone, not z.on, z.name) end,
            tip = { z.name, z.names, (o.zoneTip and o.zoneTip(z.zone) or does) .. (z.suggested and " Flow suggests it at your level." or "") .. (z.take == nil and " How many quests there are to pick up isn't known yet." or "") } })
    end
    if #o.zones == 0 then add({ say = "None known yet." }) end
    return out
end

V.ONLY_MOST = 3   -- quests found with a line of "Only this quest" each
-- Pure: the left list while you search. found: PlanFind.lua's F.Find.
function V.Found(found)
    local out = {}
    local function add(l) out[#out + 1] = l end
    if found.short then return { { say = "Type two letters or more: a dungeon, a zone, or anything in a quest." } } end
    local function group(head, rows, more, set, words)
        if #rows == 0 then return end
        add({ head = head })
        for _, r in ipairs(rows) do
            if r.no then add({ say = r.name .. ": " .. r.no, tip = { r.name, "Can't be added: " .. r.no .. "." .. (r.where and (" Found by its " .. r.where .. ".") or "") } })
            else
                -- (26.53.121: a quest found by something else than its name says by what)
                add({ text = r.name .. (r.where and ("  |cff999999" .. r.where .. "|r") or ""), right = r.words, on = r.on, stale = r.stale, run = r.key,
                    zone = r.zone, quest = r.id, name = r.name, set = function() set(r) end,
                    tip = { r.name, words .. " " .. tostring(r.words) .. "." .. (r.where and (" Found by its " .. r.where .. ".") or ""),
                        (r.on and "Click: off your route." or "Click: onto your route.") .. (r.id and " Right-click: only this quest, and more." or "") } })
            end
        end
        if (more or 0) > 0 then add({ say = more .. " more fit: type more letters." }) end
    end
    group("Dungeons", found.runs, found.more.runs, function(r) FP.SetRun(r.key, not r.on, r.name) end, "A dungeon run. For you there:")
    group("Zones", found.zones, found.more.zones, function(r) FP.SetZone(r.zone, not r.on, r.name) end, "Everything you can do there:")
    group("Quests", found.quests, found.more.quests, function(r) FP.SetQuest(r.id, not r.on, r.name) end, "A quest:")
    -- (26.53.125) "I don't have a way to say, look, all I want to do is this one." (OnlyQuest.lua; with a few found: a line each;
    -- a found quest's right-click has the same menu as anywhere.)
    if #found.quests <= V.ONLY_MOST then
        for _, r in ipairs(found.quests) do
            local it = ns.onlyQuest.Item(r.id, r.name, function() V.Paint() end)
            if it then
                add({ text = it.text .. ": " .. r.name, link = true, only = r.id, set = it.func, tip = { it.text, it.tip } })
                local said = ns.onlyQuest.Said(r.id)
                if said then add({ say = said, tip = { r.name, said } }) end
            end
        end
    end
    if #out == 0 and not found.wait then add({ say = "Nothing found." }) end
    if found.wait then add({ say = "Still reading the quest data..." }) end
    if found.none then add({ say = "Without Questie's quest data only your own quests are found." }) end
    add({ text = "Back to the whole list", link = true, set = function() V.ClearFind() end, tip = { "Back to the whole list", "Empties the box. So does Escape in it." } })
    return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
function V._Frame() return frame end   -- (tests)

function V.ShowDetails(lines)
    if not frame then return end
    frame.details:SetText(type(lines) == "table" and table.concat(lines, "\n") or lines or V.HINT)
end

local CHECK, BOX = "Interface\\Buttons\\UI-CheckBox-Check", "Interface\\Buttons\\UI-CheckBox-Up"

-- One row of either list. It draws whatever line it's given.
local function makeRow(parent, side)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(V.ROW_H - 1)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.side = side
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    local bar = ns.theme.BAR
    b.bg:SetColorTexture(bar[1], bar[2], bar[3], bar[4])
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
    b.box = b:CreateTexture(nil, "ARTWORK"); b.box:SetSize(16, 16)
    b.check = b:CreateTexture(nil, "OVERLAY"); b.check:SetSize(16, 16); b.check:SetPoint("CENTER", b.box)
    b.right = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.right:SetPoint("RIGHT", -4, 0); b.right:SetJustifyH("RIGHT")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
    b:SetScript("OnClick", function(self, button) V.Click(self.line, button, self) end)
    b.lit = ns.mapOverlay.RowLight(b)
    b:SetScript("OnEnter", function(self)
        V.hover:Enter(self)
        V.Point(self.line)
        V.OnMap(self.line)
    end)
    b:SetScript("OnLeave", function(self)
        V.ShowDetails()
        V.hover:Leave(self)
    end)
    return b
end

-- (26.53.256) What a line is about, shown on the world map and the minimap as the Flow Router shows a row's step (MapOverlay.lua
-- M.PointAt): a stop's steps together, one step alone, a quest's steps or its places. "It's not showing anything on the map when the
-- map's open ... if we showed the actual steps and areas on the map as the user hovered over them."
-- Pure: -> the steps, or nil and a quest; nothing: the line is about no place.
function V.Places(line)
    if not line then return nil end
    if line.step then return { line.step.goal } end
    if line.skipped or line.waits then return { line.skipped or line.waits } end
    if line.stop then
        local out = {}
        for i, s in ipairs(line.stop.steps) do out[i] = s.goal end
        return out
    end
    if line.rest then return nil, line.rest.id end
    return nil, line.quest or line.only
end
local shownSig   -- what's shown for the line under the mouse
function V.OnMap(line)
    local M = ns.mapOverlay
    local goals, quest = V.Places(line)
    local sig = quest and "quest:" .. quest or nil
    if goals then
        local keys = {}
        for i, g in ipairs(goals) do keys[i] = tostring(g.key) end
        sig = table.concat(keys, " ")
    end
    if sig == shownSig then return end
    if shownSig then V.OffMap() end
    shownSig = sig
    if goals then M.PointAtSteps(goals) elseif quest then M.PointAtQuest(quest) end
end
function V.OffMap()
    if not shownSig then return end
    if shownSig:find("^quest:") then ns.questPlaces.Clear() end
    shownSig = nil
    ns.mapOverlay.HoverClear()
end
V.hover = ns.hoverList.New("Flow Planner", V.OffMap)
-- The step pointed at on the map: its row, and its stop's.
function V.LightPin(key)
    if not (frame and frame:IsShown()) then return end
    for _, b in ipairs(frame.lists.right.rows) do
        local line, on = b.line, false
        if key and line and not line.why and b:IsShown() then
            for _, g in ipairs(V.Places(line) or {}) do if g.key == key then on = true end end
        end
        b.lit:SetShown(on or (line ~= nil and V.IsNew(line)))
    end
end
-- (26.53.265) What was just put on your route, from anywhere: the list scrolls to it once the plan has it, and it's lit for a moment.
V.GLOW, V.NEWS_SECS = 3, 8   -- seconds: lit for; looked for that long (a quest's place may still be read)
function V.IsNew(line)
    local g = V.glow
    return g ~= nil and not line.why and (line.stop ~= nil and line.stop.key == g.stop and (line.step == nil or g.keys[line.step.goal.key] == true))
end
-- Pure but for the entry's quests: the line its first step is on -> its number, the stop, its steps' keys; nil: not on the route (yet).
function V.LineOf(lines, entry)
    local goals, stops = {}, {}
    for _, l in ipairs(lines) do
        if l.stop and l.text and not l.step then for _, s in ipairs(l.stop.steps) do goals[#goals + 1] = s.goal end end
    end
    local keys = ns.picks.StepsOf(entry, goals)
    if not next(keys) then return nil end
    for i, l in ipairs(lines) do
        for _, s in ipairs(l.stop and not l.why and l.stop.steps or {}) do
            if keys[s.goal.key] and not stops[1] then stops[1] = { i, l.stop } end
        end
    end
    return stops[1][1], stops[1][2], keys
end
local function news(lines)
    local n = ns.picks.news
    if not n or n == V.told then return end
    if GetTime() - n.at > V.NEWS_SECS then V.told = n return end
    local i, stop, keys = V.LineOf(lines, n.entry)
    if not i then return end
    V.told = n
    V.glow = { stop = stop.key, keys = keys }
    local off = V.offset.right
    if i <= off or i + 1 > off + V.ROWS then V.offset.right = i - math.floor(V.ROWS / 2) end
    local mine = V.glow
    ns.perf.Later(V.GLOW, function() if V.glow == mine then V.glow = nil; V.LightPin(ns.mapOverlay.pinKey) end end)
end
ns.mapOverlay.onPin[#ns.mapOverlay.onPin + 1] = V.LightPin

-- What pointing at a line says, at the window's foot.
function V.Point(line)
    if not line then return end
    if line.tip then
        local lines = {}
        for i = 1, 4 do if line.tip[i] then lines[#lines + 1] = i == 1 and ("|cffffffff" .. line.tip[i] .. "|r") or line.tip[i] end end
        V.ShowDetails(lines)
    else V.ShowDetails(line.say or line.head) end
end

-- A stop or a step to another place in the list, by its arrows or dragged: the route changes (PlanMoves.lua).
function V.Move(blocks, from, to)
    V.note = select(2, PM.Move(blocks, from, to))
    V.Paint("right")
end
function V.ClearFind()
    if frame and frame.find then ns.ui.Put(frame.find, "") end
    V.typed = nil
    V.offset.left = 0
    V.Paint()
end

function V.Click(line, button, row)
    if not line then return end
    V.note = nil
    if button == "RightButton" and line.quest then   -- (26.53.214: a found quest has the menu of any quest)
        ns.menu:Open(ns.stepMenu.ForQuest(line.quest, { title = line.name, owner = row, open = function() ns.questReview.RowClick({ id = line.quest }) end, after = function() V.Paint() end }))
        return
    end
    if line.set then
        line.set()
    elseif line.step or line.skipped or line.waits then
        local g = line.step and line.step.goal or line.skipped or line.waits
        ns.menu:Open(ns.stepMenu.Items(g, { owner = row, point = line.step and line.step.point, blocked = line.waits ~= nil or nil }))
        return
    elseif line.kind then V.openKind[line.kind] = not V.openKind[line.kind] or nil
    elseif line.rest then
        ns.questReview.RowClick({ id = line.rest.id })
        return
    elseif line.stop then V.open[line.stop.key] = not V.open[line.stop.key] or nil
    else return end
    V.Paint()
end

local function build()
    local f = CreateFrame("Frame", "FlowPlan", UIParent)
    f:SetSize(V.WIDTH, V.TOP + V.ROWS * V.ROW_H + V.DETAILS_H + 48)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Planner", "Interface\\Icons\\INV_Misc_Map_01")
    local p = FP.State().point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(FP.State, "point"), true)
    tinsert(UISpecialFrames, "FlowPlan")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's can't close it in a fight)
    f.close = close
    f.leftTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.leftTitle:SetPoint("TOPLEFT", 12, -32); f.leftTitle:SetText("What do you want to do?")
    f.findLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.findLabel:SetPoint("TOPLEFT", 14, -54); f.findLabel:SetText("Find:")
    f.find = ns.ui.TextBox(f, { search = true, width = V.LEFT_W - 50, max = 40,
        tip = { "Find", "A part of a dungeon's, a zone's or a quest's name. Tick what you want on your route." },
        onChange = function(_, text)
            text = text ~= "" and text or nil
            if text == V.typed then return end
            V.typed, V.offset.left = text, 0
            V.Paint()
        end })
    f.find:SetPoint("TOPLEFT", 54, -50)
    f.rightTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.rightTitle:SetPoint("TOPLEFT", V.LEFT_W + 22, -32); f.rightTitle:SetPoint("RIGHT", -12, 0)
    f.rightTitle:SetJustifyH("LEFT"); f.rightTitle:SetWordWrap(false)
    f.flows = ns.theme.PanelButton(f, "Back to Shortest", 140, 18)
    f.flows:SetPoint("TOPRIGHT", -8, -51)
    f.flows:SetScript("OnClick", function()
        V.note = nil
        if V.Waits() then ns.routeMode.Choose("custom") else PM.Usual() end
        V.Paint()
    end)
    f.flows:HookScript("OnEnter", function()
        local waits = V.Waits()
        V.ShowDetails({ "|cffffffff" .. (waits and V.USE or V.BackText()) .. "|r", waits and V.USE_TIP or V.BACK_TIP })
    end)
    f.flows:HookScript("OnLeave", function() V.ShowDetails() end)
    f.undo = ns.theme.PanelButton(f, "Undo", 52, 18)
    f.undo:SetPoint("RIGHT", f.flows, "LEFT", -4, 0)
    f.undo:SetScript("OnClick", function() V.note = nil; PM.Undo(); V.Paint() end)
    f.undo:HookScript("OnEnter", function() V.ShowDetails({ "|cffffffffUndo|r", "Takes back the last change you made here: " .. tostring(PM.CanUndo() or "none") .. "." }) end)
    f.undo:HookScript("OnLeave", function() V.ShowDetails() end)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sub:SetPoint("TOPLEFT", V.LEFT_W + 22, -54); f.sub:SetPoint("RIGHT", f.undo, "LEFT", -6, 0)
    f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
    -- The two lists, each with its own wheel.
    f.lists = {}
    for _, side in ipairs({ "left", "right" }) do
        local l = CreateFrame("Frame", nil, f)
        if side == "left" then l:SetPoint("TOPLEFT", 8, -V.TOP); l:SetWidth(V.LEFT_W)
        else l:SetPoint("TOPLEFT", V.LEFT_W + 18, -V.TOP); l:SetPoint("RIGHT", f, "RIGHT", -8, 0) end
        l:SetHeight(V.ROWS * V.ROW_H)
        l.rows = {}
        for i = 1, V.ROWS do
            local b = makeRow(l, side)
            b:SetPoint("TOPLEFT", 0, -(i - 1) * V.ROW_H); b:SetPoint("TOPRIGHT", 0, -(i - 1) * V.ROW_H)
            ns.hoverList.Cover(b, V.ROW_H, V.ROW_H - 1)
            if side == "right" then
                b.drop = ns.theme.PanelButton(b, "Drop", 52, V.ROW_H - 1)
                b.drop:SetPoint("RIGHT", 0, 0)
                b.drop:SetScript("OnClick", function(self)
                    local e = self:GetParent().line
                    if e and e.rest then ns.questReview.AskDrop(e.rest.row) end
                end)
                b.skip = ns.theme.PanelButton(b, "Skip", 46, V.ROW_H - 1)
                b.skip:SetPoint("RIGHT", 0, 0)
                b.skip:SetScript("OnClick", function(self)
                    local e = self:GetParent().line
                    if e and e.block then V.SkipClick(e) end
                end)
                b.skip:HookScript("OnEnter", function() V.ShowDetails(V.SKIPS) end)
                b.moves = {}
                for k, way in ipairs({ "Down", "Up" }) do
                    local a = CreateFrame("Button", nil, b)
                    a:SetSize(18, 18)
                    a:SetPoint("RIGHT", -49 - (k - 1) * 18, 0)
                    a:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Up")
                    a:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Down")
                    a:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Highlight")
                    a:SetScript("OnClick", function(self)
                        local e = self:GetParent().line
                        if e and e.block then V.Move(e.blocks, e.block, way == "Up" and e.up or e.down) end
                    end)
                    a:SetScript("OnEnter", function() V.ShowDetails(V.MOVES[way]) end)
                    a:SetScript("OnLeave", function() V.ShowDetails() end)
                    b.moves[way] = a
                end
                b.back = ns.theme.PanelButton(b, "Bring back", 78, V.ROW_H - 1)
                b.back:SetPoint("RIGHT", 0, 0)
                b.back:SetScript("OnClick", function(self)
                    local e = self:GetParent().line
                    if e and e.skipped then PM.Back(e.skipped); V.Paint("right") end
                end)
            end
            l.rows[i] = b
        end
        l:EnableMouseWheel(true)
        l:SetScript("OnMouseWheel", function(_, delta) V.offset[side] = V.offset[side] - (delta or 0) * 2; V.Paint() end)
        l.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        l.more:SetPoint("TOPRIGHT", l, "BOTTOMRIGHT", -2, -1)
        f.lists[side] = l
    end
    ns.ui.DragRows(f.lists.right, { rows = f.lists.right.rows,
        item = function(row)
            local l = row.line
            if l and l.at and PM.Fixed(l.stop) then return nil end   -- (a flight's own step goes where the route needs it)
            return l and l.at
        end,
        name = function(i)
            local s = PL.Stops(PL.Plan(), PL.PlaceOf)[i]
            return s and s.name or "?"
        end,
        onMove = function(from, to) V.Move((PL.Stops(PL.Plan(), PL.PlaceOf)), from, to) end,
        onScroll = function(way) V.offset.right = V.offset.right + way; V.Paint() end })
    f:Hide()   -- (before what closing it does: that isn't for a window just made)
    f:HookScript("OnHide", function()
        V.note, V.typed, V.glow = nil, nil, nil
        V.hover.row, V.hover.waiting = nil, nil
        V.OffMap()
        ns.ui.Put(f.find, "")
        ns.planFind.Forget()
        PM.Forget()
    end)
    local d = CreateFrame("Frame", nil, f)
    d:SetPoint("BOTTOMLEFT", 8, 36); d:SetPoint("BOTTOMRIGHT", -8, 36)
    d:SetHeight(V.DETAILS_H - 6)
    d.bg = d:CreateTexture(nil, "BACKGROUND"); d.bg:SetAllPoints(); d.bg:SetColorTexture(1, 1, 1, 0.05)
    f.details = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.details:SetPoint("TOPLEFT", 6, -5); f.details:SetPoint("BOTTOMRIGHT", -6, 3)
    f.details:SetJustifyH("LEFT"); f.details:SetJustifyV("TOP")
    f.details:SetText(V.HINT)
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.foot:SetPoint("BOTTOMLEFT", 14, 14); f.foot:SetPoint("RIGHT", -12, 0)
    f.foot:SetJustifyH("LEFT"); f.foot:SetWordWrap(false)
    V.lookNow = ns.perf.SetOnUpdate(f, function() V.Look4New() end, 0.5)
    return f
end
-- While it's open: drawn again when the route is another one, looked through again when your quests are. In a dungeon nothing.
function V.Look4New()
    if ns.inside.Where() or frame.lists.right.flowDrag.from then return end   -- (nor under a stop you're dragging)
    local seen, sig = PL.Seen(), PL.Sig()
    if V.stale or sig ~= V.sig then V.stale, V.sig = nil, sig; PL.Look(V.Drawn) end
    if seen ~= V.seen or (V.reading and ns.dungeons:Runs()) then V.seen = seen; V.Paint() end
end
function V.Drawn() V.Paint() end   -- (your quest log's own answers: the zones on the left go by them too)
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
    ns:On(ev, function() V.stale = true end)
end

local function paintRow(b, line)
    b.line = line
    if not line then b:Hide() return end
    b:Show()
    local tick = line.set ~= nil and not line.link
    b.bg:SetShown(line.head ~= nil or line.kind ~= nil or line.first ~= nil)
    b.box:SetShown(tick); b.check:SetShown(tick and line.on or false)
    local x = line.head and 6 or line.kind and 6 or 8
    if tick then
        b.box:ClearAllPoints(); b.box:SetPoint("LEFT", 6, 0)
        b.box:SetTexture(BOX); b.check:SetTexture(CHECK)
        x = 26
    elseif line.why then x = 26
    elseif line.step then x = 40
    elseif line.rest or line.skipped or line.waits then x = 26 end
    local right = line.right
    b.right:SetText(right or "")
    local wide = right and right ~= "" and (b.right:GetStringWidth() + 10) or 4
    if b.drop then
        b.drop:SetShown(line.rest ~= nil and line.rest.kind == "drop")
        b.back:SetShown(line.skipped ~= nil)
        if b.drop:IsShown() or b.back:IsShown() then wide = (b.drop:IsShown() and 52 or 78) + 6; b.right:SetText("") end
        b.skip:SetShown(line.block ~= nil)
        if line.block then wide = 90 end
        b.moves.Up:SetShown(line.up ~= nil)
        b.moves.Down:SetShown(line.down ~= nil)
    end
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", x, 0); b.text:SetPoint("RIGHT", -wide, 0)
    local text = line.text or line.why or line.say or line.head or ""
    if line.head or line.kind then text = V.GOLD .. text .. "|r"
    elseif line.why or line.say then text = V.GREY .. text .. "|r"
    elseif line.link then text = "|cff59b3ff" .. text .. "|r"
    elseif line.stale then text = V.GREY .. text .. "|r" end
    b.text:SetText(text)
end

-- side: only that list (nil: both)
function V.Paint(side)
    local f = frame
    if not (f and f:IsShown()) then return end
    local lines = { right = PL.Lines(PL.Now(), { open = V.open, openKind = V.openKind, text = PL.StepText }) }
    if side ~= "right" then
        local found = V.typed and ns.planFind.Find(V.typed, V.Paint)
        if found and found.wait and not V.asked then V.asked = true; C_Timer.After(1, function() V.asked = nil; V.Paint() end) end
        if found then lines.left = V.Found(found)
        else
            local o = FP.Choices()
            o.all = V.allDungeons
            V.reading = o.why == "reading" or nil
            lines.left = V.Wishes(o)
        end
    end
    news(lines.right)
    for name, list in pairs(lines) do
        local l = f.lists[name]
        l.lines = list
        V.offset[name] = math.max(0, math.min(V.offset[name], #list - V.ROWS))
        for i = 1, V.ROWS do paintRow(l.rows[i], list[i + V.offset[name]]) end
        l.more:SetText(#list > V.ROWS and string.format("%d-%d of %d: scroll for more", V.offset[name] + 1, math.min(#list, V.offset[name] + V.ROWS), #list) or "")
    end
    -- (Another line under the mouse now: scrolled, or the route changed.)
    local at = V.hover.row
    if at then V.OnMap(at:IsShown() and at.line or nil) end
    V.LightPin(ns.mapOverlay.pinKey)
    local plan = PL.Plan()
    local _, n = PL.Stops(plan, PL.PlaceOf)
    f.rightTitle:SetText("Your route: " .. plural(n, "stop", "stops") .. ", " .. plural(#plan, "step", "steps"))
    f.foot:SetText(PL.extra.startedWords or "The Flow Router has the same steps, in the same order.")
    V.Head()
end
-- Whose route it is, and the way back or there: also at once when that changes anywhere else (OrderRow.lua).
function V.Head()
    local f = frame
    if not (f and f:IsShown()) then return end
    local waits = V.Waits()
    f.sub:SetText(V.note and ("|cffff9933" .. V.note .. "|r") or V.Status())
    f.flows:SetText(waits and V.USE or V.BackText())
    f.flows:SetShown(waits or ns.focus.State() ~= nil)
    f.undo:SetShown(PM.CanUndo() ~= nil)
end
-- (26.53.271) A custom route of yours waits while something else leads: the button makes it lead again.
function V.Waits() return ns.focus.State() == nil and ns.routeMode.Order() ~= "custom" and ns.routeMode.CustomWaits() end
V.USE = "Use my custom route"
V.USE_TIP = "The custom route you made leads again, as you left it. What leads now ends."
V.MOVES = { Up = { "Up", "Puts it before the one above it. You can drag a stop too." }, Down = { "Down", "Puts it after the one under it. You can drag a stop too." } }
-- The line over the list: whose route this is. (26.53.265) "The first thing you change makes it your custom route": said here, once it is.
function V.Status()
    local state = ns.focus.State()
    if (state == "first" or state == "lines" and not ns.focus.idle) and not PM.Refuses() and ns.routeMode.Order() == "custom" then
        return ns.theme:ModeText("custom", ns.focus.StateText())
    end
    return V.GREY .. "Order: " .. PL.OrderWords() .. "." .. (V.Waits() and " Your custom route waits." or "") .. "|r"
end
function V.BackText() return ns.onlyQuest.On() and ns.onlyQuest.BACK or "Back to " .. tostring(ns.routeMode.BackTo() or ns.nav.OrderName()) end
V.BACK_TIP = "The route you had before you changed it: what you moved is where Flow puts it, what you added is out again, and what you skipped here is back. Undo takes this back."
V.SKIPS = { "Skip", "Leaves it off your route: until you bring it back, for 30 minutes or for 2 levels. It stands under Skipped steps." }
function V.SkipClick(line)
    local goals = {}
    for i, s in ipairs(line.blocks[line.block].steps) do goals[i] = s.goal end
    ns.menu:Open(PM.SkipItems(goals, line.step and "this step" or line.stop.name))
end

function V.Open() return frame ~= nil and frame:IsShown() and true or false end
function V.Show()
    frame = frame or build()
    if not frame:IsShown() then V.told = ns.picks.news end   -- (what's put on your route while it's open is news)
    if frame:IsShown() then ns.windows.Refilled(frame) else frame:Show() end
    if ns.whereNext and ns.whereNext.ByZone then pcall(ns.whereNext.ByZone) end   -- (the zones' counts, looked up when they're old)
    V.sig, V.seen, V.stale = nil, nil, nil
    V.Paint()
    return frame
end
function V.Toggle()
    if frame and frame:IsShown() then frame:Hide() else V.Show() end
end

-------------------------------------------------------------------------------
-- Opening it
-------------------------------------------------------------------------------
V.TIP = "Flow Planner: your route as a few stops in order, each with why it comes there, and what isn't on it. Change it there (tick, move, skip) and it's your custom route."
-- (26.53.256) The one way in, by the three ways to go: the button in the Flow Router and the row in the Flow menu. Opening it changes
-- nothing. -> { text, tip, func, on }
-- "It should be very clear and just say Build a custom route. When the user clicks it, it just starts with their current route."
local function open() V.Show() end
function V.Entry()
    local RM = ns.routeMode
    if RM.Order() == "custom" then
        return { text = "Edit custom route", on = true, tip = ns.focus.StateText() .. ". Click: change it in Flow Planner.", func = open }
    end
    -- (26.53.271: it read "Back to custom route" and opened the window too. "I think it should just say Edit custom route, right?")
    if RM.CustomWaits() then
        local lead = RM.Lead()
        return { text = "Edit custom route", func = open, tip = V.Waits()
            and ("It waits while " .. (lead and lead.words or ns.nav.OrderName()) .. " leads. Click: Flow Planner opens, and \"" .. V.USE .. "\" there makes it lead again.")
            or "Click: change it in Flow Planner." }
    end
    return { text = "Build a custom route", func = open, tip = "Opens Flow Planner on the route you're on: move, skip, take out or add what you like. Nothing changes until you do. "
        .. "\"Do this first\" and \"Only this quest\" in any step's or quest's right-click menu make one too." }
end
ns.commands = ns.commands or {}
V.GONE = { start = true, go = true, pause = true, stop = true, skip = true, done = true }   -- (until 26.53.132)
ns.commands.plan = function(arg)
    arg = (arg or ""):lower()
    if arg == "why" then for _, l in ipairs(FP.Lines()) do print(l) end return end
    if V.GONE[arg] then
        ns:Print("Flow Planner is your route itself: there's nothing to start, pause or stop any more. Tick, move and skip there, and the route follows.")
        V.Show()
        return
    end
    V.Toggle()
end
ns.commands.planner = ns.commands.plan
ns:Register("help", "plan", { order = 8, title = "Flow Planner", lines = {
    "/flow planner (or /flow plan) - build a custom route: it opens on the route you're on, stop by stop; move, skip, tick and add there (\"Build a custom route\" in the Flow Router and the Flow menu, and Flow Quest Log's button open it too)",
    "/flow planner why - the same in chat: each stop and why it comes there, and what isn't on the route",
} })
ns:Register("menuWindow", "plan", { label = "Planner", title = "Flow Planner", order = 33, tip = V.TIP, open = function() V.Toggle() end })
