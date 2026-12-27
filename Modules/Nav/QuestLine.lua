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
    local complete = {}
    for _, q in ipairs(Q and Q.LogEntries and Q.LogEntries() or {}) do
        if q.complete then complete[q.id] = true end
    end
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

local function rowTip(self)
    local r = self.row
    if not r then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(string.format("%d. %s%s", r.n, tostring(r.name), r.level and string.format(" (level %d)", r.level) or ""), 1, 1, 1)
    GameTooltip:AddLine(QL.WORDS[r.state] or "", 0.8, 0.8, 0.8)
    if r.giver then
        GameTooltip:AddLine("From " .. r.giver .. (r.zone and (", " .. r.zone) or ""), 0.8, 0.8, 0.8, true)
    end
    GameTooltip:AddLine("quest " .. tostring(r.id), 0.5, 0.5, 0.5)
    GameTooltip:Show()
end

local function build()
    local f = CreateFrame("Frame", "FlowQuestLine", UIParent)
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
        b:SetScript("OnEnter", rowTip)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        f.rows[i] = b
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) QL.Scroll(delta) end)
    f.add = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.add:SetSize(230, 22)
    f.add:SetPoint("BOTTOMLEFT", 10, 10)
    -- (26.51.18) "Add what's left to my custom route"; Ctrl held: "Set what's left as my custom route (clears it
    -- first)" (Nav.lua N.CustomAddLabel / N.CustomAdd, the words and the click of every such entry).
    function f.add.Words(ctrl)
        f.add:SetText(QL.AddLabel(ctrl))
        local fs = f.add:GetFontString()
        f.add:SetWidth(math.min(360, math.max(230, (fs and fs:GetStringWidth() or 0) + 24)))
    end
    f.add.Words(false)
    f.add:SetScript("OnClick", function() QL.AddClick() end)
    f.add:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine(QL.AddLabel(ns.nav.CtrlHeld()), 1, 1, 1)
        local lines = ns.focus.State() == "lines"
        GameTooltip:AddLine(ns.nav.CustomAddTip("Every quest of this line you haven't done." .. (lines and " Your next step stays as it is." or ""), lines), 0.8, 0.8, 0.8, true)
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
    f.list:ClearAllPoints()
    f.list:SetPoint("TOPLEFT", 0, -52 - h)
    f.list:SetPoint("TOPRIGHT", 0, -52 - h)
    f:SetHeight(96 + QL.ROWS * QL.ROW_H + h)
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
end
function QL.Scroll(delta)
    QL.offset = (QL.offset or 0) - (delta or 0)
    paint()
end

-- Opens Flow Quest Line on a quest's chain. key: the step it was opened from.
function QL:Show(qid, key)
    if not qid then return nil end
    frame = frame or build()
    local ids, at = QL.ChainOf(qid)
    frame.view = { quest = qid, key = key, ids = ids, at = at, rows = QL.Rows(ids) }
    QL.offset = math.max(0, at - math.floor(QL.ROWS / 2))
    paint()
    frame.add.Words(ns.nav.CtrlHeld())
    frame:Show()
    return frame
end
function QL:Hide() if frame then frame:Hide() end end
-- Pure: the button's words (Ctrl held or not).
QL.ADD_WHAT = "what's left"
function QL.AddLabel(ctrl) return ns.nav.CustomAddLabel(ctrl, QL.ADD_WHAT) end
-- ctrl: Ctrl was held (nil: read it now): your custom route is cleared first.
function QL.AddClick(ctrl)
    local v = frame and frame.view
    if not (v and ns.focus and ns.focus.AddLine) then return nil end
    if ctrl == nil then ctrl = ns.nav.CtrlHeld() end
    local title = ns.nav.CustomAdd(ctrl, function() return ns.focus.AddLine(v.key or ("pickup:" .. v.quest)) end, "Flow Quest Line")
    ns:Print(title and ns.nav.AddedWords(title) or "That quest line is on your custom route already.")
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
        b.text:SetText(badge.kind == "dungeon" and "|cffffd200D|r" or badge.text)
        b:SetWidth(math.max(18, (b.text:GetStringWidth() or 12) + 8))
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
