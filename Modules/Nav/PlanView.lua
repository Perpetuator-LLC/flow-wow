-------------------------------------------------------------------------------
-- Flow - Nav/PlanView.lua
-- Flow Plan's window (26.52.49): on the left what you want to do, on the right your route, stop by stop (26.53.121, PlanList.lua).
--
-- "Allow the user to state their intent clearly and easily": ticks, not sentences (nothing in the game can understand
-- those), each saying how many quests it covers. The plan is worked out again at every tick, so you see what it does.
--
-- V.Wishes and V.Lines are pure: what's ticked and the plan in, the lines of each list out. The window draws them.
-- FlowPlan.lua keeps the ticks and works the plan out; PlanStops.lua thinks.
-------------------------------------------------------------------------------

local _, ns = ...
local PS, FP, PR, PL, PM = ns.planStops, ns.flowPlan, ns.planRoute, ns.planList, ns.planMoves
local V = {}
ns.planView = V

V.WIDTH, V.LEFT_W = 790, 286
V.ROWS, V.ROW_H = 22, 18
V.TOP = 74            -- where the lists start
V.DETAILS_H = 62
V.offset = { left = 0, right = 0 }
V.open = {}           -- [a stop's key] = true: its quests are shown
V.openKind = {}       -- later, drop, skipped, waits
V.asPlan = nil        -- true: the stops your ticks make, instead of your route (while a plan runs: always)
V.HINT = "|cff888888Point at a line to read all of it here. Click a stop to see what's in it; drag it to another place in the list.|r"
V.GREY, V.GOLD = "|cff999999", "|cffffd200"

local function plural(n, one, many) return n .. " " .. (n == 1 and one or many) end

-------------------------------------------------------------------------------
-- What the lists say
-------------------------------------------------------------------------------

-- Pure: the left list. w: the ticks; o: { dungeons = FP.Dungeons() or nil, why = "none" | "reading", zones = FP.Zones(),
-- clean = FP.CleanWords(), quests = FP.Quests(), all (show every dungeon) }
-- -> { { head } | { text, right, on, radio, set = fn, tip } | { say } }
function V.Wishes(w, o)
    local out = {}
    local function add(l) out[#out + 1] = l end
    add({ head = "Quests" })
    add({ text = "Clean up my quest log", on = w.clean == true, set = function() FP.SetClean(not w.clean) end,
        tip = { "Clean up my quest log", "Hands in every finished quest and does every one you can do now, the shortest way round. It covers " .. tostring(o.clean) .. ".",
            "One that's a long way off for a single quest is left for later, and the plan says so." } })
    add({ text = "Level as fast as I can", on = w.fast == true, set = function() FP.SetFast(not w.fast) end,
        tip = { "Level as fast as I can", "Leaves out quests far under your level, and adds the zone worth the most XP at your level.",
            "Finished quests are handed in all the same." } })
    for _, q in ipairs(o.quests or {}) do
        add({ text = q.title, right = q.words, on = true, stale = q.done or nil, set = function() FP.SetQuest(q.id, false, q.title) end, quest = q.id,
            tip = { q.title, "A quest you added: " .. q.words .. ". Click: take it out." } })
    end
    add({ head = "New quests" })
    add({ text = "Only for this plan", radio = true, on = w.new ~= "any", set = function() FP.SetNew("plan") end,
        tip = { "Only for this plan", "The route picks up quests for the dungeons and zones you ticked, and no others." } })
    add({ text = "Anything on the way", radio = true, on = w.new == "any", set = function() FP.SetNew("any") end,
        tip = { "Anything on the way", "The route also picks up quests at your level at the stop you're on." } })
    add({ head = "Dungeons" })
    if not o.dungeons then
        add({ say = o.why == "reading" and "Reading the dungeons' quests..." or "Questie's quest data is needed for these." })
    else
        local hidden = 0
        for _, d in ipairs(o.dungeons) do
            if d.on or d.n > 0 or o.all then
                add({ text = d.name, right = d.words, on = d.on, stale = d.stale, run = d.key, set = function() FP.SetRun(d.key, not d.on, d.name, d.dungeon) end,
                    tip = { d.name, "Puts this run in the plan, with the quests to take for it and what has to be handed in first. For you there: " .. d.words .. ".",
                        d.lo and string.format("Level %s. Whether you'd find a group, the game doesn't say.", d.hi and d.hi ~= d.lo and (d.lo .. " to " .. d.hi) or tostring(d.lo)) or "Whether you'd find a group, the game doesn't say." } })
            else hidden = hidden + 1 end
        end
        if hidden > 0 or o.all then
            add({ text = o.all and "Fewer" or string.format("%d more with no quest for you", hidden), link = true, set = function() V.allDungeons = not V.allDungeons; V.Paint() end,
                tip = { o.all and "Fewer" or "More dungeons", "The dungeons at your level that have no quest for you." } })
        end
        if #o.dungeons == 0 then add({ say = "None at your level." }) end
    end
    add({ head = "Finish zones" })
    for _, z in ipairs(o.zones or {}) do
        add({ text = z.name, right = z.words, on = z.on, stale = z.stale, zone = z.zone, set = function() FP.SetZone(z.zone, not z.on, z.name) end,
            tip = { z.name, "Puts everything you can do there in the plan: " .. z.words .. "." .. (z.suggested and " Flow suggests it at your level." or ""),
                z.take == nil and "How many quests there are to pick up isn't known yet." or "Its new quests are picked up when the route gets there." } })
    end
    if #(o.zones or {}) == 0 then add({ say = "None known yet." }) end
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
                    zone = r.zone, quest = r.id, set = function() set(r) end,
                    tip = { r.name, words .. " " .. tostring(r.words) .. "." .. (r.where and (" Found by its " .. r.where .. ".") or ""), r.on and "Click: out of the plan." or "Click: into the plan." } })
            end
        end
        if (more or 0) > 0 then add({ say = more .. " more fit: type more letters." }) end
    end
    group("Dungeons", found.runs, found.more.runs, function(r) FP.SetRun(r.key, not r.on, r.name, r.dungeon) end, "A dungeon run. For you there:")
    group("Zones", found.zones, found.more.zones, function(r) FP.SetZone(r.zone, not r.on, r.name) end, "Everything you can do there:")
    group("Quests", found.quests, found.more.quests, function(r) FP.SetQuest(r.id, not r.on, r.name) end, "A quest:")
    -- (26.53.125) "I don't have a way to say, look, all I want to do is this one." (OnlyQuest.lua; with a few found: a line each)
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

-- Pure: the right list: the stops with their reasons, their quests when opened, and everything else's answer.
-- res: FP.result; o: { open, openKind, cur (the key of the stop the route is at), done = { { name, how } } (those behind you),
--   stale = FP.StaleLine's or nil }. A line of a stop has at = its place among the stops (that's what is dragged).
-- -> { { past } | { stop, i, text } | { why } | { row, stop } | { kind, n, text } | { rest } | { say } }
V.HOW = { done = "done", skip = "skipped", stuck = "nothing more to do there for now" }
function V.Lines(res, o)
    local out = {}
    local function add(l) out[#out + 1] = l end
    if not res then return { { say = "Working it out..." } } end
    local before = o.done and #o.done or 0
    for i, d in ipairs(o.done or {}) do
        add({ past = d, text = string.format("%d.  %s: %s", i, tostring(d.name), V.HOW[d.how] or "done"),
            tip = { tostring(d.name), "Behind you: " .. (V.HOW[d.how] or "done") .. ". What was left there is under Later." } })
    end
    if res.empty then return { { say = "Tick what you want to do, on the left: the stops show here." } } end
    if #res.stops == 0 and before == 0 then
        add({ say = res.quests == 0 and "Your quest log is empty: tick a dungeon or a zone." or "Nothing you ticked can be done right now. Each quest says why below." })
    end
    for i, s in ipairs(res.stops) do
        local words = PS.Words(s, { hearth = s.hearth })
        local here = o.cur ~= nil and s.key == o.cur
        add({ stop = s, i = i, at = i, cur = here or nil, text = string.format("%d.  %s%s|r  %s%s", i + before, V.GOLD, s.name, here and "|cff66dd66now:|r " or "", words),
            tip = { V.GOLD .. s.name .. "|r: " .. words, s.why, s.hearth and ("The inn at " .. tostring(s.hearth) .. " is the best home for your hearthstone among the steps ahead.") or nil } })
        add({ why = s.why, stop = s, at = i, up = i > 1 or nil, down = i < #res.stops or nil, tip = { V.GOLD .. s.name .. "|r: " .. words, s.why } })
        if o.open[s.key] then
            for _, row in ipairs(PS.Rows(s)) do
                add({ row = row, stop = s, at = i, text = row.words .. ": |cffffffff" .. tostring(row.title) .. "|r" .. (row.to and (V.GREY .. " to " .. row.to .. "|r") or "")
                    .. (row.purpose and (V.GREY .. ": " .. row.purpose .. "|r") or ""), right = row.level and tostring(row.level) or nil })
            end
            for _, j in ipairs(s.jobs) do
                if j.what == "run" then add({ say = "Then the run: " .. tostring(j.title) .. ".", stop = s }) end
                if j.what == "look" then add({ say = string.format("%d quests to pick up here at your level.", j.n or 0), stop = s }) end
            end
        end
    end
    for _, j in ipairs(res.after or {}) do
        local p = res.read and res.read.places[j.place]
        add({ say = string.format("After it: hand in %s, next time you're in %s.", tostring(j.title), p and p.name or "?") })
    end
    for _, n in ipairs(res.notes or {}) do add({ say = n, tip = { "About your plan", n } }) end
    if o.stale then add({ say = o.stale, tip = { "Ticked, but no longer of use", o.stale .. " Untick it on the left, if you like: nothing goes wrong if you don't." } }) end
    local by = { later = {}, drop = {} }
    for _, e in ipairs(res.rest or {}) do table.insert(by[e.kind], e) end
    for _, kind in ipairs({ "later", "drop" }) do
        local list = by[kind]
        if #list > 0 then
            add({ kind = kind, n = #list, text = (kind == "later" and "Later: " or "Could drop: ") .. plural(#list, "quest", "quests"),
                tip = { kind == "later" and "Later" or "Could drop", kind == "later" and "Quests that aren't in this plan, each with why. They stay in your quest log."
                    or "Flow Quest Log would let these go, each with why. Flow never drops one by itself: the Drop button asks you first." } })
            if o.openKind[kind] then
                for _, e in ipairs(list) do
                    add({ rest = e, text = "|cffffffff" .. tostring(e.title) .. "|r  " .. V.GREY .. e.why .. "|r", right = e.level and tostring(e.level) or nil,
                        tip = { "|cffffffff" .. tostring(e.title) .. "|r" .. (e.level and (V.GREY .. "  level " .. e.level .. "|r") or ""), e.why .. "." } })
                end
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame
function V._Frame() return frame end   -- (tests)

function V.ShowDetails(lines)
    if not frame then return end
    frame.details:SetText(type(lines) == "table" and table.concat(lines, "\n") or lines or V.HINT)
end

local CHECK, BOX = "Interface\\Buttons\\UI-CheckBox-Check", "Interface\\Buttons\\UI-CheckBox-Up"
local RADIO = "Interface\\Buttons\\UI-RadioButton"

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
    b:SetScript("OnEnter", function(self) V.Point(self.line) end)
    b:SetScript("OnLeave", function() V.ShowDetails() end)
    return b
end

-- What pointing at a line says, at the window's foot.
function V.Point(line)
    if not line then return end
    if line.row then
        local QR, row = ns.questReview, line.row
        V.ShowDetails({ "|cffffffff" .. tostring(row.title) .. "|r" .. (row.level and (V.GREY .. "  level " .. row.level .. "|r") or ""),
            row.words .. (row.to and (" to " .. row.to) or "") .. ", at stop " .. tostring(line.stop and line.stop.name) .. ".",
            V.GREY .. (QR and "Click: Flow Quest Line on it." or "") .. "|r" })
    elseif line.tip then
        local lines = {}
        for i = 1, 4 do if line.tip[i] then lines[#lines + 1] = i == 1 and ("|cffffffff" .. line.tip[i] .. "|r") or line.tip[i] end end
        V.ShowDetails(lines)
    else V.ShowDetails(line.say or line.head) end
end

-- A stop to another place in the list, by its arrows or dragged. (On your route it's the route that changes: PlanMoves.lua.)
function V.MoveStop(from, to)
    if V.Shows() == "route" then return V.Move((PL.Stops(PL.Plan(), PL.PlaceOf)), from, to) end
    local at, why = FP.Move(from, to)
    if not at then return end
    V.note = why
    V.Paint()
end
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

-- Your route, or the stops your ticks make: what the right list shows.
function V.Shows() return (FP.State().on == true or V.asPlan) and "plan" or "route" end

function V.Click(line, _, row)
    if not line then return end
    V.note = nil
    if line.set then
        if not line.link then V.asPlan = true; V.offset.right = 0 end   -- (a tick is about those stops: seen at once)
        line.set()
    elseif line.step or line.skipped or line.waits then
        local g = line.step and line.step.goal or line.skipped or line.waits
        ns.menu:Open(ns.stepMenu.Items(g, { owner = row, point = line.step and line.step.point, blocked = line.waits ~= nil or nil }))
        return
    elseif line.kind then V.openKind[line.kind] = not V.openKind[line.kind] or nil
    elseif line.row or line.rest then
        local id = line.row and line.row.quest or line.rest and line.rest.id
        if ns.questReview then ns.questReview.RowClick({ id = id }) end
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
    f.head = ns.theme:TitleBar(f, "Flow Plan", "Interface\\Icons\\INV_Misc_Map_01")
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
        tip = { "Find", "A part of a dungeon's, a zone's or a quest's name. Tick what you want in your plan." },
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
    f.flows = ns.theme.PanelButton(f, "Flow's order", 96, 18)
    f.flows:SetPoint("TOPRIGHT", -8, -51)
    f.flows:SetScript("OnClick", function()
        V.note = nil
        if V.Shows() == "route" then PM.FlowsOrder(); V.Paint("right") else FP.FlowsOrder() end
    end)
    f.flows:HookScript("OnEnter", function() V.ShowDetails(V.FLOWS) end)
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
                    if e and e.block then V.SkipClick(e) elseif e and e.stop then PR.Skip(e.stop) end
                end)
                b.skip:HookScript("OnEnter", function(self) V.ShowDetails(self:GetParent().line.block and V.SKIPS or V.SKIP) end)
                b.mark = ns.theme.PanelButton(b, "Done", 46, V.ROW_H - 1)
                b.mark:SetPoint("RIGHT", b.skip, "LEFT", -3, 0)
                b.mark:SetScript("OnClick", function() PR.Next("mark") end)
                b.mark:HookScript("OnEnter", function() V.ShowDetails(V.MARK) end)
                b.moves = {}
                for k, way in ipairs({ "Down", "Up" }) do
                    local a = CreateFrame("Button", nil, b)
                    a:SetSize(18, 18)
                    a:SetPoint("RIGHT", -(k - 1) * 18, 0)
                    a:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Up")
                    a:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Down")
                    a:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. way .. "Button-Highlight")
                    a:SetScript("OnClick", function(self)
                        local e = self:GetParent().line
                        if e and e.block then V.Move(e.blocks, e.block, way == "Up" and e.up or e.down)
                        elseif e and e.at then V.MoveStop(e.at, e.at + (way == "Up" and -1 or 1)) end
                    end)
                    a:SetScript("OnEnter", function() V.ShowDetails(V.MOVES[way]) end)
                    a:SetScript("OnLeave", function() V.ShowDetails() end)
                    b.moves[way] = a
                end
                b.back = ns.theme.PanelButton(b, "Bring back", 78, V.ROW_H - 1)
                b.back:SetPoint("RIGHT", 0, 0)
                b.back:SetScript("OnClick", function(self)
                    local e = self:GetParent().line
                    if e and e.skipped then PM.Back(e.skipped) elseif e and e.rest then FP.BringBack(e.rest.id) end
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
            if l and l.at and V.Shows() == "route" and PM.Fixed(l.stop) then return nil end   -- (a flight's own step goes where the route needs it)
            return l and l.at
        end,
        name = function(i)
            if V.Shows() == "route" then local s = PL.Stops(PL.Plan(), PL.PlaceOf)[i] return s and s.name or "?" end
            local s = FP.result and FP.result.stops[i] return s and s.name or "?"
        end,
        onMove = V.MoveStop,
        onScroll = function(way) V.offset.right = V.offset.right + way; V.Paint() end })
    f:Hide()   -- (before what closing it does: that isn't for a window just made)
    f:HookScript("OnHide", function()
        V.note, V.typed, V.asPlan = nil, nil, nil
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
    -- (A plan that runs has two buttons here: what to do with it, and Stop.)
    f.start = ns.theme.PanelButton(f, "Start this plan", 150, 22)
    f.start:SetPoint("BOTTOMRIGHT", -10, 8)
    f.start:SetScript("OnClick", function() V.StartClick() end)
    f.stop = ns.theme.PanelButton(f, "Stop", 60, 22)
    f.stop:SetPoint("RIGHT", f.start, "LEFT", -4, 0)
    f.stop:SetScript("OnClick", function() PR.Stop() end)
    f.foot:SetPoint("BOTTOMLEFT", 14, 14); f.foot:SetPoint("RIGHT", f.stop, "LEFT", -8, 0)
    f.foot:SetJustifyH("LEFT"); f.foot:SetWordWrap(false)
    V.lookNow = ns.perf.SetOnUpdate(f, function() V.Look4New() end, 0.5)
    return f
end
-- While it's open: drawn again when the route is another one, looked through again when your quests are. In a dungeon nothing.
function V.Look4New()
    if V.Shows() ~= "route" or ns.inside.Where() or frame.lists.right.flowDrag.from then return end   -- (nor under a stop you're dragging)
    local seen, sig = PL.Seen(), PL.Sig()
    if V.stale or sig ~= V.sig then V.stale, V.sig = nil, sig; PL.Look(V.Drawn) end
    if seen ~= V.seen then V.seen = seen; V.Drawn() end
end
function V.Drawn() V.Paint("right") end
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
    ns:On(ev, function() V.stale = true end)
end

local function paintRow(b, line)
    b.line = line
    if not line then b:Hide() return end
    b:Show()
    local tick = line.set ~= nil and not line.link
    b.bg:SetShown(line.head ~= nil or line.kind ~= nil or line.cur ~= nil or line.first ~= nil)
    b.box:SetShown(tick); b.check:SetShown(tick and line.on and not line.radio or false)
    local x = line.head and 6 or line.kind and 6 or 8
    if tick then
        b.box:ClearAllPoints(); b.box:SetPoint("LEFT", 6, 0)
        if line.radio then
            b.box:SetTexture(RADIO); b.box:SetSize(13, 13)
            b.box:SetTexCoord(line.on and 0.25 or 0, line.on and 0.5 or 0.25, 0, 1)
        else
            b.box:SetTexture(BOX); b.box:SetSize(16, 16); b.box:SetTexCoord(0, 1, 0, 1)
            b.check:SetTexture(CHECK)
        end
        x = 26
    elseif line.why then x = 26
    elseif line.row or line.step or (line.say and line.stop) then x = 40
    elseif line.rest or line.skipped or line.waits then x = 26 end
    local right = line.right
    b.right:SetText(right or "")
    local wide = right and right ~= "" and (b.right:GetStringWidth() + 10) or 4
    if b.drop then
        b.drop:SetShown(line.rest ~= nil and line.rest.kind == "drop")
        b.back:SetShown(line.skipped ~= nil or line.rest ~= nil and line.rest.skipped == true)
        if b.drop:IsShown() or b.back:IsShown() then wide = (b.drop:IsShown() and 52 or 78) + 6; b.right:SetText("") end
        b.skip:SetShown(line.i ~= nil or line.block ~= nil)
        b.mark:SetShown(line.cur ~= nil)
        if line.i then wide = line.cur and 101 or 52 end
        if line.block then wide = 90 end
        b.moves.Up:SetShown(line.up ~= nil)
        b.moves.Down:SetShown(line.down ~= nil)
        b.moves.Down:ClearAllPoints(); b.moves.Down:SetPoint("RIGHT", line.block and -49 or 0, 0)
        b.moves.Up:ClearAllPoints(); b.moves.Up:SetPoint("RIGHT", line.block and -67 or -18, 0)
        if line.why then wide = 42 end
    end
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", x, 0); b.text:SetPoint("RIGHT", -wide, 0)
    local text = line.text or line.why or line.say or line.head or ""
    if line.head or line.kind then text = V.GOLD .. text .. "|r"
    elseif line.why or line.say then text = V.GREY .. text .. "|r"
    elseif line.link then text = "|cff59b3ff" .. text .. "|r"
    elseif line.stale or line.past then text = V.GREY .. text .. "|r" end
    b.text:SetText(text)
end

-- What the right list says now.
function V.Right(dungeons, zones, quests)
    if V.Shows() == "route" then
        local out = PL.Lines(PL.Now(), { open = V.open, openKind = V.openKind, text = PL.StepText })
        out[#out + 1] = { text = "The stops your ticks on the left would make", link = true, set = function() V.asPlan = true; V.offset.right = 0 end,
            tip = { "The stops of your ticks", "Another order than your route's: nothing of it counts until you start it." } }
        return out
    end
    local look = V.Look()
    look.stale = FP.StaleLine(dungeons, zones, quests)
    local out = V.Lines(FP.failed and { stops = {}, notes = { FP.failed }, quests = 1 } or FP.result, look)
    if FP.State().on ~= true then
        table.insert(out, 1, { text = "Back to your route", link = true, set = function() V.asPlan = nil; V.offset.right = 0 end, tip = { "Back to your route", "These stops are only looked at: your route is as it was." } })
    end
    return out
end
-- side: only that list (nil: all of it)
function V.Paint(side)
    local f = frame
    if not (f and f:IsShown()) then return end
    local route = V.Shows() == "route"
    local lines = {}
    if side ~= "right" or not route then
        local dungeons, why = FP.Dungeons()
        local zones, quests = FP.Zones(), FP.Quests()
        local found = V.typed and ns.planFind.Find(V.typed, V.Paint)
        if found and found.wait and not V.asked then V.asked = true; C_Timer.After(1, function() V.asked = nil; V.Paint() end) end
        lines.left = found and V.Found(found) or V.Wishes(FP.Want(), { dungeons = dungeons, why = why, zones = zones, quests = quests, clean = FP.CleanWords(), all = V.allDungeons })
        lines.right = V.Right(dungeons, zones, quests)
    else lines.right = V.Right() end
    for name, list in pairs(lines) do
        local l = f.lists[name]
        l.lines = list
        V.offset[name] = math.max(0, math.min(V.offset[name], #list - V.ROWS))
        for i = 1, V.ROWS do paintRow(l.rows[i], list[i + V.offset[name]]) end
        l.more:SetText(#list > V.ROWS and string.format("%d-%d of %d: scroll for more", V.offset[name] + 1, math.min(#list, V.offset[name] + V.ROWS), #list) or "")
    end
    f.rightTitle:SetText(V.Heading())
    f.foot:SetText(V.Foot())
    local st = FP.State()
    local n = FP.result and #FP.result.stops or 0
    f.sub:SetText(V.Sub(n))
    if route then f.flows:SetShown(ns.picks.Any()) else f.flows:SetShown(st.order ~= nil) end
    f.undo:SetShown(route and PM.CanUndo() ~= nil)
    f.start:SetText(not st.on and "Start this plan" or st.paused and "Go on" or "Pause")
    f.start:SetEnabled(st.on == true or n > 0)
    f.start:SetShown(not route)
    f.stop:SetShown(st.on == true)
end
V.MOVES = { Up = { "Up", "Puts this stop before the one above it. You can drag a stop too." }, Down = { "Down", "Puts this stop after the one under it. You can drag a stop too." } }
V.FLOWS = { "Flow's order", "Puts the stops in the order with the shortest way round again." }
-- The line under "Your plan". n: how many stops.
function V.Sub(n)
    if V.note then return "|cffff9933" .. V.note .. "|r" end
    if V.Shows() == "route" then return V.GREY .. "Order: " .. PL.OrderWords() .. ".|r" end
    if FP.State().order then return V.GREY .. "In your own order, as far as what comes first lets it.|r" end
    return n > 1 and (V.GREY .. "Drag a stop, or use its arrows, to change the order.|r") or ""
end
V.SKIPS = { "Skip", "Leaves it off your route: until you bring it back, for 30 minutes or for 2 levels. It stands under Skipped steps." }
function V.SkipClick(line)
    local goals = {}
    for i, s in ipairs(line.blocks[line.block].steps) do goals[i] = s.goal end
    ns.menu:Open(PM.SkipItems(goals, line.step and "this step" or line.stop.name))
end
V.SKIP = { "Skip", "Leaves this stop out. Its quests go under Later, where you can put them back." }
V.MARK = { "Done", "You're done here: on to the next stop. What's left goes under Later." }
function V.Look()
    local st = FP.State()
    return { open = V.open, openKind = V.openKind, cur = st.on and not st.wait and st.cur and st.cur.key or nil, done = st.on and st.done or nil }
end
function V.Heading()
    if V.Shows() == "route" then
        local plan = PL.Plan()
        local _, n = PL.Stops(plan, PL.PlaceOf)
        return "Your route: " .. plural(n, "stop", "stops") .. ", " .. plural(#plan, "step", "steps")
    end
    local st = FP.State()
    local words = "The stops of your ticks"
    if st.on and st.cur then words = st.paused and "Your plan, paused" or PR.Title() end
    return words .. (FP.Busy() and FP.result and (V.GREY .. "  working it out...|r") or "")
end
function V.Foot()
    if V.Shows() == "route" then return "The Flow Router has the same steps, in the same order." end
    local st = FP.State()
    if st.on then
        if st.paused then return "Your usual route is back until you go on." end
        if not PR.On() then return "It waits: professions mode is on." end
        return "The route follows it. Your own zones and runs come back when it ends."
    end
    if st.finished and not (FP.result and #FP.result.stops > 0) then return "Your plan is done: " .. plural(st.finished.n or 0, "stop", "stops") .. "." end
    return "Start it and the route goes stop by stop. Your own zones and runs wait."
end
function V.StartClick()
    local st = FP.State()
    if not st.on then
        local ok, why = PR.Start()
        if not ok then ns:Print("Flow Plan: " .. tostring(why) .. ".") end
    elseif st.paused then PR.GoOn()
    else PR.Pause() end
    V.Paint()
end

function V.Show()
    frame = frame or build()
    if frame:IsShown() then ns.windows.Refilled(frame) else frame:Show() end
    if ns.whereNext and ns.whereNext.ByZone then pcall(ns.whereNext.ByZone) end   -- (the zones' counts, looked up when they're old)
    V.sig, V.seen, V.stale = nil, nil, nil
    if not ns.inside.Where() then FP.Soon(0) end
    V.Paint()
    return frame
end
function V.Toggle()
    if frame and frame:IsShown() then frame:Hide() else V.Show() end
end

FP.wants[#FP.wants + 1] = function() return frame ~= nil and frame:IsShown() end
FP.watchers[#FP.watchers + 1] = function() V.Paint() end

-------------------------------------------------------------------------------
-- Opening it
-------------------------------------------------------------------------------
V.TIP = "Flow Plan: your route as a few stops in order, each with why it comes there, and what isn't on it."
-- The Flow menu's section (Menu.lua).
function V.MenuItems()
    return { { text = "Flow Plan: your route, stop by stop...", tip = V.TIP, plan = true, func = function() V.Show() end } }
end
ns.commands = ns.commands or {}
ns.commands.plan = function(arg)
    arg = (arg or ""):lower()
    if arg == "why" then for _, l in ipairs(FP.Lines()) do print(l) end return end
    local on = FP.State().on
    if arg == "start" or arg == "go" then
        if FP.State().paused then PR.GoOn()
        elseif on then ns:Print("Flow Plan is on: " .. PR.Title() .. ".")
        elseif FP.result and #FP.result.stops > 0 then PR.Start()
        else V.Show(); ns:Print("Flow Plan: look at the stops first, then press Start this plan.") end
        return
    end
    local act = ({ skip = function() PR.Next("skip") end, done = function() PR.Next("mark") end, pause = PR.Pause, stop = PR.Stop })[arg]
    if act then
        if on then act() else ns:Print("Flow Plan isn't started: /flow plan opens it.") end
        return
    end
    V.Toggle()
end
ns:Register("help", "plan", { order = 8, title = "Flow Plan", lines = {
    "/flow plan - your route, stop by stop, with why each comes there and what isn't on it (the Flow menu, the Flow Router and Flow Quest Log open it too)",
    "/flow plan start - the route follows the plan, stop by stop; skip or done go on to the next stop, pause and go, stop",
    "/flow plan why - the plan in chat: each stop, its quests, and why every other quest is left out",
} })
ns:Register("menuWindow", "plan", { label = "Plan", title = "Flow Plan", order = 33, tip = V.TIP, open = function() V.Toggle() end })
