-------------------------------------------------------------------------------
-- Flow - Nav/QuestLine.lua
-- Flow Quest Line: a quest's whole chain, and the badge that opens it (0.35.786).
--
-- "It has these quests for me over in Arathi Highlands that I don't really
-- understand why ... Are they part of a chain or something? Like, how do we
-- identify that? We have that one area that's telling us that's part of a
-- dungeon. Can we also tell what part of a chain it is? ... can we have the D
-- in the router somewhere, and then the user can click on that, and then it'll
-- show the dungeon thing with all the quests for it? And then can we have a
-- similar one for just like a quest chain that just pops out?"
--
-- In the Flow Router each quest step gets a small badge at the right:
--   D      a quest filed under a dungeon: a click opens that dungeon's menu,
--          every quest Flow knows for it, one row each (DungeonQuests.lua);
--   2/10   a quest that's part of a chain: where it stands in it. A click
--          opens Flow Quest Line: the chain in order, each quest with what it
--          is for you (done, in your log, ready to hand in, still to take),
--          its level, who gives it and where, and a button that adds what's
--          left of it to your custom route (Focus.lua).
-- A quest on its own (no quest before or after it) has no badge: To Steal
-- From Thieves is one of those, so "can I drop it?" reads off the row.
--
-- The chain is the quest data's own (Questie: the quests that must be done
-- first, and the one it leads to), read through Flow's quest source. Reading
-- only: nothing here changes the route but the button.
-------------------------------------------------------------------------------

local _, ns = ...
local QL = {}
ns.questLine = QL

QL.MAX = 30          -- quests followed each way, at most
QL.ROWS = 14         -- rows the window shows (more scroll with the wheel)
QL.ROW_H = 18

-- The game's own pictures, as the dungeon list has them.
QL.ICONS = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    complete = "Interface\\GossipFrame\\ActiveQuestIcon",
    on = "Interface\\GossipFrame\\IncompleteQuestIcon",
    todo = "Interface\\GossipFrame\\AvailableQuestIcon",
}
QL.WORDS = { done = "Done", complete = "In your log: ready to hand in", on = "In your log", todo = "Still to take" }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function list(v) return type(v) == "table" and v or {} end

-- Pure: the quests that come before `id`, one chosen at each step back. Where
-- a quest has several, the one that leads to it (its next quest is this one),
-- else the first that must be done. get(id) -> { raw = { preQuestSingle,
-- preQuestGroup, nextQuestInChain } } or nil.
function QL.Back(id, get)
    local out, seen, cur = {}, { [id] = true }, id
    for _ = 1, QL.MAX do
        local q = get(cur)
        local raw = q and q.raw or {}
        local cands = {}
        for _, p in ipairs(list(raw.preQuestSingle)) do cands[#cands + 1] = p end
        for _, p in ipairs(list(raw.preQuestGroup)) do cands[#cands + 1] = p end
        local pick
        for _, p in ipairs(cands) do
            local pq = not seen[p] and get(p)
            if pq and tonumber(pq.raw and pq.raw.nextQuestInChain) == cur then pick = p break end
        end
        if not pick then
            for _, p in ipairs(cands) do if not seen[p] and get(p) then pick = p break end end
        end
        if not pick then break end
        seen[pick] = true
        table.insert(out, 1, pick)
        cur = pick
    end
    return out
end

-- Pure: the quests the quest data chains after `id`, in order.
function QL.Forward(id, get)
    local out, seen, cur = {}, { [id] = true }, get(id)
    for _ = 1, QL.MAX do
        local nextId = cur and cur.raw and tonumber(cur.raw.nextQuestInChain)
        if not nextId or nextId == 0 or seen[nextId] then break end
        cur = get(nextId)
        if not cur then break end
        seen[nextId] = true
        out[#out + 1] = nextId
    end
    return out
end

-- Pure: the whole chain `id` is in, first to last, and where `id` stands (1-based).
function QL.Chain(id, get)
    if type(id) ~= "number" or not get then return { id }, 1 end
    local ids = QL.Back(id, get)
    local at = #ids + 1
    ids[at] = id
    for _, n in ipairs(QL.Forward(id, get)) do ids[#ids + 1] = n end
    return ids, at
end

-- Pure: the badge for a step. qid: its quest; dungeon: the dungeon it's filed under (or nil);
-- chain, at: from QL.Chain. -> { kind = "dungeon" | "line", text } or nil
function QL.BadgeOf(qid, dungeon, chain, at)
    if not qid then return nil end
    if dungeon then return { kind = "dungeon", text = "D", dungeon = dungeon } end
    if type(chain) == "table" and #chain > 1 then
        return { kind = "line", text = string.format("%d/%d", at or 1, #chain) }
    end
    return nil
end

-- Pure: what a quest of the chain is for you. done(id), inLog[id], complete[id].
function QL.State(id, done, inLog, complete)
    if inLog and inLog[id] then return (complete and complete[id]) and "complete" or "on" end
    if done and done(id) then return "done" end
    return "todo"
end

-- Pure: how many of the chain are left (not done), and the first still to take.
function QL.Left(rows)
    local n, first = 0, nil
    for _, r in ipairs(rows or {}) do
        if r.state ~= "done" then
            n = n + 1
            if r.state == "todo" and not first then first = r end
        end
    end
    return n, first
end

-------------------------------------------------------------------------------
-- (26.53.9) The details of the part picked, and what to do now
-- "It shows pick up before you go, and I want more detail about it. Where do I go? ... look at the chain and get some more
-- info on where to go and the details of it." A click on a quest in Flow Dungeon Map opens this window on it; under the
-- summary: what it asks, who gives it and takes it, and the part to do now with the way there. A click on a part of the
-- line shows that part's.
-------------------------------------------------------------------------------
-- Pure: which quest to do now for the one at `at`: itself when it's in your log, else the first part before it that isn't
-- done. first: the quest known to come first (Flow Dungeon Map's, which also knows the quests beside the line), or nil.
function QL.NowOf(rows, at, first)
    local mine = rows and rows[at]
    if not mine or mine.state == "done" then return nil end
    if mine.state ~= "todo" then return mine.id end
    if first then return first end
    for i = 1, at do if rows[i].state ~= "done" then return rows[i].id end end
    return mine.id
end
local function person(p) return p and p.name and (p.name .. (p.zone and (", " .. p.zone) or "")) or nil end
-- Pure: a part's own lines. r: its row; asks: the quest's text; parts: D.QuestParts' (or nil)
function QL.PartLines(r, asks, parts)
    local out = {}
    if asks then out[#out + 1] = asks end
    local giver = person(parts and parts.giver) or (r.giver and person({ name = r.giver, zone = r.zone }))
    if r.state == "todo" and giver then out[#out + 1] = "From " .. giver .. "." end
    local ender = person(parts and parts.ender)
    if ender and r.state ~= "done" then out[#out + 1] = "Hand it in to " .. ender .. "." end
    return out
end
-- Pure: the line that says what to do now. o: { name, state, step (its step's words on your route), giver, way }
function QL.NowLine(o)
    local what
    if o.step then what = o.step
    elseif o.state == "complete" then what = "hand in " .. o.name
    elseif o.state == "on" then what = "finish " .. o.name .. ", in your log"
    else what = "pick up " .. o.name .. (o.giver and (" from " .. o.giver) or "") end
    return "|cffffd200Now:|r " .. what .. "." .. (o.way and ("\n" .. o.way) or "")
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------

local function source()
    local Q = ns.quests
    local src = Q and Q.Source and Q:Source()
    return src and src.get or nil
end
local cache = {}   -- [questID] = { ids, at }: chains don't change while you play
function QL.ChainOf(qid)
    local c = cache[qid]
    if c then return c.ids, c.at end
    local get = source()
    if not get then return { qid }, 1 end
    local memo = {}
    local function cached(id)
        local v = memo[id]
        if v == nil then
            local ok, q = pcall(get, id)
            v = (ok and q) or false
            memo[id] = v
        end
        return v or nil
    end
    local ids, at = QL.Chain(qid, cached)
    cache[qid] = { ids = ids, at = at }
    return ids, at
end

local function questOf(key) return ns.focus and ns.focus.QuestOf and ns.focus.QuestOf(key) or nil end

-- The badge for a step (a Flow Router row), or nil.
function QL.Badge(goal)
    if type(goal) ~= "table" then return nil end
    local qid = questOf(goal.key)
    if not qid then return nil end
    local D = ns.dungeons
    local dungeon = D and D.TopOfGoal and D.TopOfGoal(goal) or nil
    local ok, ids, at = pcall(QL.ChainOf, qid)
    if not ok then ids, at = nil, nil end
    local b = QL.BadgeOf(qid, dungeon, ids, at)
    if b then b.quest = qid end
    return b
end

-- What each quest of a chain is for you, with its level and giver.
function QL.Rows(ids)
    local get = source()
    local Q = ns.quests
    local inLog = Q and Q.LogIds and Q:LogIds() or {}
    local complete = ns.questHeld.Finished()   -- (26.52.122: one whose things are in your bank or mail too)
    local function done(id) return Q and Q.IsCompleted and Q:IsCompleted(id) and true or false end
    local rows = {}
    for i, id in ipairs(ids or {}) do
        local ok, q = pcall(function() return get and get(id) end)
        q = ok and q or nil
        local giver = q and q.starter and q.starter.name
        local zone = q and q.starter and q.starter.zoneId and Q and Q.ZoneName and Q:ZoneName(q.starter.zoneId) or nil
        rows[#rows + 1] = { n = i, id = id, name = q and q.name or ("quest " .. id), level = q and q.level,
            state = QL.State(id, done, inLog, complete), giver = giver, zone = zone }
    end
    return rows
end

-------------------------------------------------------------------------------
-- Flow Quest Line (the window)
-------------------------------------------------------------------------------
local frame

-- The way to a point, in words: "about 850 yd, 1 min 20 s", or the continent it's on and how to cross. nil: not known.
function QL.Way(pt, text)
    local N = ns.nav
    local p = pt and N:PlayerPos()
    if not (p and p.wx) then return nil end
    local cont, wx, wy = pt.cont, pt.wx, pt.wy
    if not wx and pt.map then cont, wx, wy = N:ToWorld(pt.map, pt.x, pt.y) end
    if not (cont and wx and wy) then return nil end
    local at = { cont = cont, wx = wx, wy = wy, map = pt.map, x = pt.x, y = pt.y }
    if cont ~= p.cont then return (N.AwayWords({ points = { at }, text = text })) end
    local yd = math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2)
    local ok, travel = pcall(N.TravelText, p, at, yd)
    return string.format("About %d yd from you%s", yd, ok and travel or "")
end
-- What to do now for the part shown: { id, line, point (for a waypoint, or nil), note }, or nil when it's done.
function QL.NowFor(v)
    local D = ns.dungeons
    local id = QL.NowOf(v.rows, v.at, v.quest == v.from and v.first or nil)
    if not id then return nil end
    local r
    for _, x in ipairs(v.rows) do if x.id == id then r = x end end
    r = r or QL.Rows({ id })[1]
    local step = ns.whyHere.StepOf(id, v.key)
    local pt = step and ns.nav:Spot(step) or nil
    if not pt and r.state == "todo" then pt = D.GiverPoint(id) end
    local ok, way = pcall(QL.Way, pt, r.name)
    return { id = id, point = pt and pt.map and pt.x and pt.y and pt or nil, note = (step and (step.text or step.title)) or ((r.giver or "Quest giver") .. ": " .. r.name),
        line = QL.NowLine({ name = r.name, state = r.state, step = step and (step.text or step.title), giver = r.giver and person({ name = r.giver, zone = r.zone }),
            way = ok and way or nil }) }
end
-- Everything under the summary: { lines }, and QL.NowFor's. The quest it was opened on may bring its own lines
-- (Flow Dungeon Map's: what it is for you, and why not).
function QL.DetailsOf(v)
    local D, mine = ns.dungeons, v.rows[v.at]
    if not mine then return {}, nil end
    local lines
    if v.lines and v.quest == v.from then lines = { unpack(v.lines) }
    else
        local _, _, parts = ns.dungeonQuests.Parts(mine.id)
        lines = QL.PartLines(mine, D.QuestText(mine.id), parts)
    end
    local now = not v.cant and QL.NowFor(v) or nil
    if now then lines[#lines + 1] = now.line end
    local only = ns.onlyQuest.Said(mine.id)
    if only then table.insert(lines, 1, ns.theme:ModeText("custom", only)) end
    return lines, now
end

local function rowTip(self)
    local r = self.row
    if not r then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(string.format("%d. %s%s", r.n, tostring(r.name), r.level and string.format(" (level %d)", r.level) or ""), 1, 1, 1)
    GameTooltip:AddLine(QL.WORDS[r.state] or "", 0.8, 0.8, 0.8)
    local more = ns.nav.MoreHeld()
    for _, l in ipairs(ns.questTip.Lines(r.id, { more = more })) do GameTooltip:AddLine(l, 1, 1, 1, true) end   -- (26.53.140)
    ns.stepTip.Keep(self)
    if more then GameTooltip:AddLine("quest " .. tostring(r.id), 0.5, 0.5, 0.5) end
    GameTooltip:AddLine("Click: what this part asks, and where to go for it.", 0.4, 0.87, 0.4, true)
    GameTooltip:Show()
end

-- (26.53.256) A quest of the line pointed at: its step or its places on the map, as from any other list.
function QL.OnMap(row)
    if not (row and row.id) then QL.OffMap() return end
    QL.OffMap()
    QL.lit = row.id
    ns.mapOverlay.PointAtQuest(row.id)
end
function QL.OffMap()
    if not QL.lit then return end
    QL.lit = nil
    ns.questPlaces.Clear()
    ns.mapOverlay.HoverClear()
end
QL.hover = ns.hoverList.New("Flow Quest Line", QL.OffMap)

local function build()
    local f = CreateFrame("Frame", "FlowQuestLine", UIParent)
    f:SetScript("OnHide", QL.OffMap)
    f:SetSize(380, 96 + QL.ROWS * QL.ROW_H)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Quest Line", "Interface\\Icons\\INV_Misc_Book_09")
    f:EnableMouse(true)
    ns.db.questLine = ns.db.questLine or {}
    local p = ns.db.questLine.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.questLine end, "point"), true)
    tinsert(UISpecialFrames, "FlowQuestLine")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", 10, -32)
    f.sum:SetPoint("TOPRIGHT", -10, -32)
    f.sum:SetJustifyH("LEFT")
    -- (26.52.63) Why the quest's step is on the route (WhyHere.lua): the rows start under it, the window as tall as it needs.
    f.why = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.why:SetPoint("TOPLEFT", 10, -50)
    f.why:SetPoint("TOPRIGHT", -10, -50)
    f.why:SetJustifyH("LEFT")
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (26.53.9: the part's details, QL.DetailsOf)
    f.more:SetJustifyH("LEFT")
    f.more:SetSpacing(2)
    f.list = CreateFrame("Frame", nil, f)
    f.list:SetHeight(1)
    f.rows = {}
    for i = 1, QL.ROWS do
        local b = CreateFrame("Button", nil, f)
        b:SetHeight(QL.ROW_H - 1)
        b:SetPoint("TOPLEFT", f.list, "TOPLEFT", 8, -(i - 1) * QL.ROW_H)
        b:SetPoint("TOPRIGHT", f.list, "TOPRIGHT", -8, -(i - 1) * QL.ROW_H)
        ns.hoverList.Cover(b, QL.ROW_H, QL.ROW_H - 1)   -- (no gap between rows to point at: HoverList.lua)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
        b.sel = b:CreateTexture(nil, "BACKGROUND"); b.sel:SetAllPoints(); b.sel:SetColorTexture(1, 0.82, 0, 0.16)
        b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetSize(14, 14); b.icon:SetPoint("LEFT", 2, 0)
        b.lv = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.lv:SetPoint("RIGHT", -2, 0); b.lv:SetJustifyH("RIGHT")
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0); b.text:SetPoint("RIGHT", b.lv, "LEFT", -6, 0)
        b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
        b:SetScript("OnEnter", function(self)
            rowTip(self)
            QL.hover:Enter(self)
            QL.OnMap(self.row)
        end)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(self, button)
            if not self.row then return end
            if button == "RightButton" then QL.RowMenu(self.row, self) else QL.Pick(self.row.n) end
        end)
        b:SetScript("OnLeave", function(self)
            GameTooltip:Hide()
            QL.hover:Leave(self)
        end)
        b:Hide()
        f.rows[i] = b
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) QL.Scroll(delta) end)
    f.add = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.add:SetSize(230, 22)
    f.add:SetPoint("BOTTOMLEFT", 10, 10)
    -- "Do this quest line first", or "Add this quest line to my custom route"; Ctrl held: "Only this quest line" (Nav.lua
    -- N.CustomAddLabel / N.CustomAdd, the words and the click of every such entry).
    function f.add.Words(ctrl)
        f.add:SetText(QL.AddLabel(ctrl))
        local fs = f.add:GetFontString()
        f.add:SetWidth(math.min(360, math.max(230, (fs and fs:GetStringWidth() or 0) + 24)))
    end
    f.add.Words(false)
    -- (26.53.9) Your waypoint on the part to do now.
    f.go = ns.theme.PanelButton(f, QL.GO_TEXT, 160, 22)
    f.go:SetPoint("BOTTOMLEFT", 10, 36)
    if f.go.SetMotionScriptsWhileDisabled then f.go:SetMotionScriptsWhileDisabled(true) end
    f.go:SetScript("OnClick", function() QL.GoClick() end)
    ns.TipOnHover(f.go, function()
        local now = f.view and f.view.now
        return { QL.GO_TEXT, now and now.point and ("Your arrow points at it: " .. now.note .. ".") or QL.NO_GO }
    end)
    -- (26.53.125) The quest shown and nothing else on your route (OnlyQuest.lua); on already: back.
    f.only = ns.theme.PanelButton(f, ns.onlyQuest.WORDS, 180, 22)
    f.only:SetPoint("LEFT", f.go, "RIGHT", 6, 0)
    f.only:SetScript("OnClick", function() QL.OnlyClick() end)
    ns.TipOnHover(f.only, function()
        local it = ns.onlyQuest.Item(f.view and f.view.quest)
        return it and { it.text, it.tip } or { ns.onlyQuest.WORDS }
    end)
    f.add:SetScript("OnClick", function() QL.AddClick() end)
    f.add:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        local ctrl = ns.nav.CtrlHeld()
        GameTooltip:AddLine(QL.AddLabel(ctrl), 1, 1, 1)
        GameTooltip:AddLine(ns.nav.CustomAddTip("Every quest of this line you haven't done.", true, ctrl), 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.add:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns.nav.OnCtrl(function(ctrl)
        if not f:IsShown() then return end
        f.add.Words(ctrl)
        if GameTooltip:GetOwner() == f.add then f.add:GetScript("OnEnter")(f.add) end
    end)
    f:Hide()
    return f
end

QL.offset = 0
local function paint()
    local f = frame
    if not (f and f.view) then return end
    local v = f.view
    local left, first = QL.Left(v.rows)
    local mine = v.rows[v.at]
    f.sum:SetText(string.format("%s: part %d of %d. %d left%s.", tostring(mine and mine.name or "This quest"), v.at, #v.rows, left,
        first and (", next to take: " .. tostring(first.name)) or ""))
    local step = ns.whyHere.StepOf(v.quest, v.key)
    local why = step and ns.whyHere.For(step, true) or nil
    f.why:SetText(why and table.concat(why, "\n") or "")
    local h = why and math.ceil(f.why:GetStringHeight() or 0) + 8 or 0
    local lines, now = v.details, v.now
    if not lines then
        lines, now = QL.DetailsOf(v)
        v.details, v.now = lines, now
    end
    f.more:ClearAllPoints()
    f.more:SetPoint("TOPLEFT", 10, -50 - h)
    f.more:SetPoint("TOPRIGHT", -10, -50 - h)
    f.more:SetText(table.concat(lines, "\n"))
    if #lines > 0 then h = h + math.ceil(f.more:GetStringHeight() or 0) + 8 end
    f.go:SetEnabled(now ~= nil and now.point ~= nil)
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", 0, -52 - h)
    f.list:SetPoint("TOPRIGHT", 0, -52 - h)
    f:SetHeight(96 + 26 + math.max(QL.FEWEST, math.min(QL.ROWS, #v.rows)) * QL.ROW_H + h)   -- (a short line: no empty room under it)
    QL.offset = math.max(0, math.min(QL.offset, #v.rows - QL.ROWS))
    for i = 1, QL.ROWS do
        local b, r = f.rows[i], v.rows[i + QL.offset]
        if r then
            b.row = r
            b.icon:SetTexture(QL.ICONS[r.state] or QL.ICONS.todo)
            local dim = r.state == "done"
            b.text:SetText((dim and "|cff999999" or "") .. string.format("%d. %s", r.n, tostring(r.name)) .. (dim and "|r" or ""))
            b.lv:SetText(r.level and tostring(r.level) or "")
            b.sel:SetShown(r.n == v.at)
            b:Show()
        else
            b.row = nil
            b:Hide()
        end
    end
    f.add:SetEnabled(left > 0)
    f.only:SetText(ns.onlyQuest.Is(v.quest) and ns.onlyQuest.BACK or ns.onlyQuest.WORDS)
    f.only:SetEnabled(mine ~= nil and mine.state ~= "done")
end
function QL.Scroll(delta)
    QL.offset = (QL.offset or 0) - (delta or 0)
    paint()
end

QL.FEWEST = 3
QL.GO_TEXT = "Waypoint to that"
QL.NO_GO = "Flow has no place to point at for this part now."
-- A part of the line clicked: its details.
function QL.Pick(n)
    local v = frame and frame.view
    local r = v and v.rows[n]
    if not r then return nil end
    v.quest, v.at, v.details, v.now = r.id, n, nil, nil
    v.cant = r.id == v.from and v.fromCant or nil
    paint()
    return r.id
end
function QL.GoClick()
    local now = frame and frame.view and frame.view.now
    if not (now and now.point) then return false end
    ns.waypoint:Set(now.point.map, now.point.x, now.point.y, now.note)
    return true
end

-- (26.53.214) A part's right-click: the menu of any quest. (One that's done has nothing to go for.)
function QL.RowMenu(r, owner)
    if r.state == "done" then return QL.Pick(r.n) end
    ns.menu:Open(ns.stepMenu.ForQuest(r.id, { title = tostring(r.name), owner = owner, open = function() QL.Pick(r.n) end, after = function() QL.Again() end }))
end
-- "Only this quest", for the part shown: the window says at once where to go first.
function QL.OnlyClick()
    local v = frame and frame.view
    if not v then return false end
    ns.onlyQuest.Toggle(v.quest, v.rows[v.at] and v.rows[v.at].name, function() QL.Again() end)
    QL.Again()
    return true
end
-- What it says is worked out again (your route changed).
function QL.Again()
    if not (frame and frame.view and frame:IsShown()) then return end
    frame.view.details, frame.view.now = nil, nil
    paint()
end

-- Opens Flow Quest Line on a quest's chain. key: the step it was opened from. o (optional, Flow Dungeon Map's): { lines =
-- the quest's details, first = the quest that comes first, cant = it isn't for you }.
function QL:Show(qid, key, o)
    if not qid then return nil end
    frame = frame or build()
    local ids, at = QL.ChainOf(qid)
    frame.view = { quest = qid, key = key, ids = ids, at = at, rows = QL.Rows(ids),
        from = qid, lines = o and o.lines, first = o and o.first, cant = o and o.cant, fromCant = o and o.cant }
    QL.offset = math.max(0, at - math.floor(QL.ROWS / 2))
    paint()
    frame.add.Words(ns.nav.CtrlHeld())
    frame:Show()
    return frame
end
-- Is it open on this quest?
function QL.IsOn(qid) return frame ~= nil and frame:IsShown() and frame.view ~= nil and frame.view.from == qid end
function QL:Hide() if frame then frame:Hide() end end
-- Pure: the button's words (Ctrl held or not).
function QL.AddLabel(ctrl) return ns.nav.CustomAddLabel(ctrl, "chain") end
-- ctrl: Ctrl was held (nil: read it now): it's your whole route.
function QL.AddClick(ctrl)
    local v = frame and frame.view
    if not (v and ns.focus and ns.focus.AddLine) then return nil end
    if ctrl == nil then ctrl = ns.nav.CtrlHeld() end
    local title = ns.nav.CustomAdd(ctrl, function() return ns.focus.AddLine(v.key or ("pickup:" .. v.quest)) end, "Flow Quest Line")
    if not ctrl then ns:Print(title and ns.nav.AddedWords(title) or "That quest line is on your custom route already.") end
    frame.add.Words(ns.nav.CtrlHeld())   -- (there is a custom route now: the button says "Add ..." from here)
    QL.Again()
    return title
end

-- A badge clicked: the dungeon's menu, or the quest line.
function QL.Open(badge, goal)
    if not badge then return end
    if badge.kind == "dungeon" then
        local D = ns.dungeons
        local runs = D and D.RunsOf and D:RunsOf(badge.dungeon) or {}
        if runs[1] and D.RunItems then
            ns.menu:Open(D.RunItems(runs[1]), { home = D.Home and D.Home() or nil })
        else
            -- (No run worked out for it: its quest line still says where it stands.)
            QL:Show(badge.quest, goal and goal.key)
        end
    else
        QL:Show(badge.quest, goal and goal.key)
    end
end

-- The badge's button on a Flow Router row (MapOverlay.lua makes one per row).
function QL.MakeBadge(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(28, 14)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetAllPoints(); b.text:SetJustifyH("CENTER")
    b:SetScript("OnClick", function(self) QL.Open(self.badge, self.goal) end)
    b:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(1, 1, 1, 0.22)
        local bd = self.badge
        if not bd then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        if bd.kind == "dungeon" then
            GameTooltip:AddLine("A dungeon's quest", 1, 1, 1)
            GameTooltip:AddLine("Click: the dungeon's quests, one row each, with what each is for you.", 0.8, 0.8, 0.8, true)
        else
            GameTooltip:AddLine("Quest " .. (bd.text:gsub("/", " of ")) .. " in its quest line", 1, 1, 1)
            GameTooltip:AddLine("Click: Flow Quest Line, the whole chain in order, with what each quest is for you.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0.08); GameTooltip:Hide() end)
    b:Hide()
    return b
end
-- Sets a row's badge for its step (nil: hidden). -> the badge shown, or nil
function QL.SetBadge(b, goal)
    if not b then return nil end
    local ok, badge = pcall(QL.Badge, goal)
    badge = ok and badge or nil
    b.badge, b.goal = badge, goal
    if badge then
        if ns.ui.Say(b.text, badge.kind == "dungeon" and "|cffffd200D|r" or badge.text) then
            b:SetWidth(math.max(18, (b.text:GetStringWidth() or 12) + 8))
        end
        b:Show()
    else
        b:Hide()
    end
    return badge
end

ns:OnLoad(function(saved) saved.questLine = saved.questLine or {} end)

ns.commands = ns.commands or {}
ns.commands.questline = function(arg)
    local id = tonumber(arg or "")
    if not id then ns:Print("/flow questline <quest number>: Flow Quest Line for that quest's chain") return end
    QL:Show(id)
end
ns:Register("help", "questline", { order = 8, title = "Quest lines", lines = {
    "/flow questline <quest number> - Flow Quest Line: the whole chain a quest is in, and what each is for you (the 2/10 badge in the Flow Router opens it too)",
} })

function QL._Frame() return frame end   -- (tests)
