-- Flow Quest Text (26.52.26): what a quest says, beside Flow Quest Log.
--
-- The player wants to read a quest without going through the game's own quest log. This is a panel on the
-- side of Flow Quest Log: the quest's title and level, what to do with its progress, the giver's whole
-- text, and its rewards. "Text" on a row opens it (and closes it again); the step card's link to Flow
-- Quest Log (QR.Select) opens it on that quest; while it's open it follows the row you click. It stays
-- as you left it, open or closed.
--
-- Read from Blizzard's own code for this client (1.60.1): GetQuestLogQuestText takes a quest's place in
-- the log, and the reward calls take the quest's number, so nothing is selected in the player's quest log
-- to read them. Only if the text comes back empty that way is the quest selected, read, and the player's
-- own selection put back, once each time a quest is opened here (never as it updates).
--
-- It's part of Flow Quest Log's window (its child), so it moves, stacks and closes with it. It stands on
-- the side with room; with room on neither, the log is kept far enough from the edge for both.
--
-- A quest you don't have (the Zones view) has no text in the game: what Questie says it asks is shown,
-- read as you look and never kept.

local _, ns = ...
local QR = ns.questReview
local QT = {}
ns.questText = QT

QT.WIDTH = 330        -- the panel's width, where the screen has room
QT.MIN_WIDTH = 230    -- and on a narrow screen
QT.SPACE = 4          -- between the log and the panel
QT.SIDE = 10          -- room left of the words
QT.BAR = 28           -- room right of them, for the scroll bar
QT.ITEM_H = 20
QT.LINK_WORDS = "Text"
QT.HINT = "Click a quest, or Text on its row, to read it here."
QT.GAPS = { title = 0, small = 3, head = 12, text = 4, obj = 3, item = 3, link = 6 }   -- above each kind of block
QT.FONTS = { title = "GameFontNormalLarge", small = "GameFontDisableSmall", head = "GameFontNormal",
    text = "GameFontHighlight", obj = "GameFontHighlight", item = "GameFontHighlightSmall", link = "GameFontNormal" }

QT.id = nil           -- the quest shown
QT.name = nil         -- its title from the row it was opened from (for one not in your log)
QT.level = nil
QT.reads = {}         -- what the last reads gave, for the diagnostics (lengths, never the words)

-------------------------------------------------------------------------------
-- The game's calls (the tests hand in their own set)
-------------------------------------------------------------------------------
-- Calls fn protected; hidden values come back as nil. -> ok, up to seven values (or the error)
local function ask(fn, ...)
    if type(fn) ~= "function" then return false, "not on this client" end
    local r = { pcall(fn, ...) }
    for i = 2, 8 do r[i] = ns.api.Safe(r[i]) end
    return r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8]
end
local function words(s) return type(s) == "string" and s:find("%S") ~= nil and s or nil end

QT.env = {}
local E = QT.env
-- The quest's entry in your log ({ title, level, header, objectives, complete, failed }), or nil.
function E.entry(id)
    local Q = ns.quests
    local ok, log = pcall(Q and Q.Log or function() return {} end)
    for _, q in ipairs(ok and type(log) == "table" and log or {}) do if q.id == id then return q end end
end
function E.index(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = ask(C_QuestLog.GetLogIndexForQuestID, id)
        return ok and tonumber(i) or nil
    end
    local ok, i = ask(GetQuestLogIndexByID, id)
    return ok and tonumber(i) and i > 0 and i or nil
end
-- index nil: the quest selected in the log. -> ok, description, objectives text
function E.text(index)
    if index then return ask(GetQuestLogQuestText, index) end
    return ask(GetQuestLogQuestText)
end
function E.canSelect() return C_QuestLog ~= nil and C_QuestLog.SetSelectedQuest ~= nil and C_QuestLog.GetSelectedQuest ~= nil end
function E.selected() return select(2, ask(C_QuestLog.GetSelectedQuest)) end
function E.select(id) return ask(C_QuestLog.SetSelectedQuest, id) end
-- Asks the game to fetch a quest it hasn't got yet (QUEST_DATA_LOAD_RESULT says when).
function E.fetch(id) if C_QuestLog and C_QuestLog.RequestLoadQuestByID then ask(C_QuestLog.RequestLoadQuestByID, id) end end
function E.done(id) return QR.IsDone(id) end
function E.name(id) return QR.QuestName(id) end
-- (26.52.63) Why the quest's step is on your route, or nil when it has none (Nav/WhyHere.lua).
function E.why(id)
    local step = ns.whyHere.StepOf(id)
    local reasons, f = {}, nil
    if step then reasons, f = ns.whyHere.Of(step) end
    return #reasons > 0 and ns.whyHere.Text(reasons, f) or nil
end
-- (26.53.134) The route's step for an objective (its number), the hand-in ("done") or the pickup; its quest line; and
-- "Only this quest" (QuestSteps.lua, OnlyQuest.lua).
function E.step(id, which) return ns.questSteps.Of(id, which) end
function E.line(id) return ns.questSteps.Line(id) end
function E.only(id, title) return ns.onlyQuest.Item(id, title, function() QT.Soon() end), ns.onlyQuest.Said(id) end
-- What Questie says it asks, or nil (read as it's shown; never kept).
function E.asks(id) return ns.dungeons and ns.dungeons.QuestText and ns.dungeons.QuestText(id) or nil end

-- { choices = { item }, items = { item }, spells = { item }, money, xp, missing (names the game hasn't sent yet) }
-- item: { name, icon, n, quality, usable, link }
function E.rewards(id)
    local out = { choices = {}, items = {}, spells = {}, missing = 0 }
    if C_QuestLog and C_QuestLog.ShouldShowQuestRewards then
        local ok, yes = ask(C_QuestLog.ShouldShowQuestRewards, id)
        if ok and yes == false then return out end
    end
    local function list(into, count, info)
        local okN, n = ask(count, id)
        for i = 1, okN and tonumber(n) or 0 do
            local ok, name, icon, num, quality, usable, item = ask(info, i, id)
            if ok and words(name) then
                into[#into + 1] = { name = name, icon = icon, n = tonumber(num) or 1, quality = tonumber(quality), usable = usable,
                    link = tonumber(item) and ("item:" .. item) or nil }
            else
                out.missing = out.missing + 1
            end
        end
    end
    list(out.choices, GetNumQuestLogChoices, GetQuestLogChoiceInfo)
    list(out.items, GetNumQuestLogRewards, GetQuestLogRewardInfo)
    local QI = C_QuestInfoSystem
    if QI and QI.GetQuestRewardSpells and QI.GetQuestRewardSpellInfo then
        local ok, ids = ask(QI.GetQuestRewardSpells, id)
        for _, spell in ipairs(ok and type(ids) == "table" and ids or {}) do
            local okI, info = ask(QI.GetQuestRewardSpellInfo, id, spell)
            local name = okI and type(info) == "table" and words(ns.api.Safe(info.name)) or nil
            if name then out.spells[#out.spells + 1] = { name = name, icon = ns.api.Safe(info.texture), n = 1, link = "spell:" .. tostring(spell) } end
        end
    end
    local okM, money = ask(GetQuestLogRewardMoney, id)
    out.money = okM and tonumber(money) or nil
    local okX, xp = ask(GetQuestLogRewardXP, id)
    out.xp = okX and tonumber(xp) or nil
    return out
end

-------------------------------------------------------------------------------
-- Reading a quest
-------------------------------------------------------------------------------
-- The game's text for a quest. maySelect: the quest was only just opened here, so it may be selected to
-- read it if its place in the log gives nothing.
-- -> { desc, obj, way (which call gave it), why (when none did) }
function QT.Read(id, env, maySelect)
    local index = env.index(id)
    if not index then return { why = "it has no place in your quest log" } end
    local ok, desc, obj = env.text(index)
    if ok and (words(desc) or words(obj)) then return { desc = words(desc), obj = words(obj), way = "by its place in the log" } end
    local why = ok and "the game gave no words" or ("GetQuestLogQuestText: " .. tostring(desc))
    if maySelect and env.canSelect() then
        local was = env.selected()
        if was ~= id then env.select(id) end
        ok, desc, obj = env.text(nil)
        if was ~= nil and was ~= id then env.select(was) end
        if ok and (words(desc) or words(obj)) then
            return { desc = words(desc), obj = words(obj), way = "as the selected quest (yours put back)", why = why }
        end
        why = why .. ", nor as the selected quest"
    end
    return { why = why }
end

local kept = {}   -- the words of the quest shown: { id, desc, obj, way }; a later look that gives none keeps them
-- Everything the panel says of a quest: QT.Blocks' v.
function QT.View(id, env)
    env = env or QT.env
    local e = env.entry(id)
    local v = { id = id, inLog = e ~= nil, route = env.why and env.why(id) or nil }
    v.line = env.line and env.line(id) or nil
    if not e then
        v.title, v.level = env.name(id) or QT.name, QT.level
        v.done, v.asks = env.done(id) and true or false, words(env.asks(id))
        v.why = "not in your log"
        if not v.done then
            v.pickup = env.step and env.step(id, "pickup") or nil
            if env.only then v.only, v.onlySaid = env.only(id, v.title) end
        end
        return v
    end
    v.title, v.level, v.header = e.title, e.level, e.header
    v.complete, v.failed, v.objectives = e.complete and true or false, e.failed and true or false, e.objectives
    if env.only then v.only, v.onlySaid = env.only(id, v.title) end
    v.had, v.hadAll = ns.questHeld.Of(e)   -- (26.52.122)
    if env.step then
        v.steps = {}
        if v.complete then v.handIn = env.step(id, "done")
        else for i, o in ipairs(v.objectives or {}) do if ns.api.Safe(o.finished) ~= true then v.steps[i] = env.step(id, ns.questSteps.Which(i, v.had[i])) end end end
    end
    local fresh = kept.id ~= id
    if fresh then kept = { id = id } end
    local r = QT.Read(id, env, fresh)
    if r.way then
        kept.desc, kept.obj, kept.way = r.desc, r.obj, r.way
    elseif fresh then
        env.fetch(id)
    end
    v.desc, v.obj, v.way, v.why = kept.desc, kept.obj, kept.way, r.why
    v.rewards = env.rewards(id)
    v.back = ns.bankFetch.MenuItem(id)
    return v
end
function QT.Forget() kept = {} end   -- (opened anew: the text may be looked for every way again)

-- Pure: the panel's blocks from top to bottom: { { kind, text, icon, link, quality, usable } }. kind: QT.FONTS'.
function QT.Blocks(v)
    local out, th = {}, ns.theme
    local function add(kind, text, extra)
        local b = extra or {}
        b.kind, b.text = kind, text
        out[#out + 1] = b
    end
    add("title", tostring(v.title or "This quest"))
    local sub = {}
    if v.level then sub[#sub + 1] = "Level " .. tostring(v.level) end
    if v.header then sub[#sub + 1] = tostring(v.header) end
    if #sub > 0 then add("small", table.concat(sub, ", ")) end
    -- (26.53.134) What an objective is on the route, after its words; a click shows it on the map.
    local QP = ns.questSteps
    local function tied(text, step, done)
        if not step then return add("obj", text, { done = done }) end
        add("obj", string.format("%s  |cff%s%s|r", text, step.map and QP.LINK or "999999", step.words), { done = done, step = step, tip = step.tip })
    end
    if v.only then add("link", v.only.text, { click = v.only.func, tip = { v.only.text, v.only.tip } }) end
    if v.onlySaid then add("text", th:ModeText("custom", v.onlySaid)) end
    if v.route then add("head", "Why it's on your route"); add("text", v.route) end
    -- The line it's part of: a click on another of its quests shows that one here.
    local function line()
        local l = v.line
        if not l then return end
        add("head", string.format("Quest line: %d of %d", l.at, l.n))
        if l.before > 0 then add("small", l.before .. " before these") end
        for _, r in ipairs(l.rows) do
            local text = string.format("%d. %s", r.n, tostring(r.name))
            local say = ns.questLine.WORDS[r.state] or ""
            text = r.on and ("|cff" .. th.arrow.hex .. text .. "|r") or r.state == "done" and ("|cff999999" .. text .. "|r") or text
            add("obj", text .. "  |cff999999" .. say .. "|r", { quest = not r.on and r.id or nil, name = r.name, tip = not r.on and { tostring(r.name), "Click: read this one here." } or nil })
        end
        if l.after > 0 then add("small", l.after .. " after these") end
        add("link", QP.WHOLE, { whole = v.id, tip = { "Flow Quest Line", "The whole line, who gives each quest and where, and a button that puts what's left on your custom route." } })
    end
    if not v.inLog then
        if v.asks then add("head", "What it asks"); add("text", v.asks) end
        if v.pickup then tied("- Pick it up", v.pickup) end
        add("small", v.done and "You've done this quest. The game keeps the text only of quests in your log."
            or "Its text shows here once you have the quest.")
        line()
        return out
    end
    if v.complete then tied("|cff" .. th.good.hex .. "Ready to hand in.|r", v.handIn, true)
    elseif v.hadAll then add("text", "|cff" .. th.good.hex .. ns.questHeld.Line(v.hadAll, v.id) .. "|r")
        -- (26.53.137: you skipped taking it out; one click asks for it again, BankFetch.lua.)
        if v.back then add("link", v.back.text, { click = v.back.func, tip = { v.back.text, v.back.tip } }) end
    elseif v.failed then add("text", "|cff" .. th.arrow.hex .. "Failed: drop it and take it again.|r") end
    local lines = {}
    for i, o in ipairs(v.objectives or {}) do
        local had = v.had and v.had[i]
        local text = words(ns.api.Safe(o.text))
        if text then lines[#lines + 1] = { text = "- " .. ns.ProgressText(text) .. (had and (" (" .. ns.questHeld.WORDS[had] .. ")") or ""),
            done = had ~= nil or ns.api.Safe(o.finished) == true, step = v.steps and v.steps[i] or nil } end
    end
    if v.obj or #lines > 0 then add("head", "What to do") end
    if v.obj then add("text", v.obj) end
    for _, l in ipairs(lines) do tied(l.done and ("|cff" .. th.good.hex .. l.text .. "|r") or l.text, l.step, l.done) end
    line()
    if v.desc then add("head", "Description"); add("text", v.desc)
    elseif not v.obj then add("small", "The game gave no text for this quest.") end
    -- The rewards.
    local r = v.rewards
    if not r then return out end
    local function items(list)
        for _, i in ipairs(list) do
            add("item", i.name .. ((i.n or 1) > 1 and (" x" .. i.n) or ""), { icon = i.icon, link = i.link, quality = i.quality, usable = i.usable })
        end
    end
    local sum = {}
    if (r.money or 0) > 0 then sum[#sum + 1] = ns.MoneyIcons(r.money, 12) end
    if (r.xp or 0) > 0 then sum[#sum + 1] = string.format("%d XP", r.xp) end
    local given = #r.items + #r.spells
    if #r.choices + given + #sum == 0 then return out end
    add("head", "Rewards")
    if #r.choices > 0 then
        add("small", #r.choices > 1 and "Choose one:" or "You get:")
        items(r.choices)
    end
    if given > 0 then
        if #r.choices ~= 1 then add("small", #r.choices > 1 and "And you get:" or "You get:") end
        items(r.items); items(r.spells)
    end
    if #sum > 0 then add("text", table.concat(sum, "   ")) end
    return out
end

-------------------------------------------------------------------------------
-- Where it stands
-------------------------------------------------------------------------------
-- Pure: the panel's width: QT.WIDTH, less on a screen too narrow for the log and it side by side.
function QT.WidthFor(screenW, logW)
    local room = (screenW or 0) - (logW or 0) - 2 * QT.SPACE
    return math.max(QT.MIN_WIDTH, math.min(QT.WIDTH, room))
end
-- Pure: which side of the log it goes on. l, r: the log's edges; w: the panel's width; now: the side it's on
-- (kept while it fits); other: { l, r } of a window standing at its height (Flow Quest Line), kept clear
-- when the other side does. -> "right" | "left", and whether there's room there
function QT.SideFor(l, r, screenW, w, now, other)
    local need = w + QT.SPACE
    local fits = { right = screenW - r >= need, left = l >= need }
    local function clear(side)
        if not other then return true end
        local a = side == "right" and r or l - need
        return other.r <= a or other.l >= a + need
    end
    local first = now or "right"
    local second = first == "right" and "left" or "right"
    for _, s in ipairs({ first, second }) do if fits[s] and clear(s) then return s, true end end
    for _, s in ipairs({ first, second }) do if fits[s] then return s, true end end
    return (screenW - r >= l) and "right" or "left", false
end

local panel
function QT._Panel() return panel end   -- (tests)
function QT.IsOpen() return panel ~= nil and panel:IsShown() end
function QT.Kept() return ns.db ~= nil and ns.db.questReview ~= nil and ns.db.questReview.text == true end
local function keep(on) if ns.db and ns.db.questReview then ns.db.questReview.text = on and true or false end end

-- Flow Quest Line's edges, when it's up at the panel's height.
local function lineSpan(log)
    local f = ns.questLine and ns.questLine._Frame and ns.questLine._Frame()
    if not (f and f:IsShown()) then return nil end
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    local lt, lb = log:GetTop(), log:GetBottom()
    if not (l and r and t and b and lt and lb) or b >= lt or t <= lb then return nil end
    return { l = l, r = r }
end
function QT.Place()
    local log = QR._Frame()
    if not (panel and log and panel:IsShown()) then return end
    local l, r, screenW = log:GetLeft(), log:GetRight(), UIParent:GetWidth()
    if not (l and r and screenW) then return end
    local w = QT.WidthFor(screenW, log:GetWidth())
    local side, room = QT.SideFor(l, r, screenW, w, panel.side, lineSpan(log))
    panel.side, panel.room = side, room
    panel:ClearAllPoints()
    if side == "right" then
        panel:SetPoint("TOPLEFT", log, "TOPRIGHT", QT.SPACE, 0)
        panel:SetPoint("BOTTOMLEFT", log, "BOTTOMRIGHT", QT.SPACE, 0)
    else
        panel:SetPoint("TOPRIGHT", log, "TOPLEFT", -QT.SPACE, 0)
        panel:SetPoint("BOTTOMRIGHT", log, "BOTTOMLEFT", -QT.SPACE, 0)
    end
    if panel:GetWidth() ~= w then panel:SetWidth(w) end
    -- The log is kept on the screen (ns:MakeMovable); while the panel is up, the two together are.
    local out = w + QT.SPACE
    log:SetClampRectInsets(side == "left" and -out or 0, side == "right" and out or 0, 0, 0)
end

-------------------------------------------------------------------------------
-- The panel
-------------------------------------------------------------------------------
local function itemEnter(self)
    if not self.link then return end
    ns.Tip(self, "ANCHOR_RIGHT")
    if not pcall(GameTooltip.SetHyperlink, GameTooltip, self.link) then GameTooltip:SetText(self.text:GetText() or "") end
    GameTooltip:Show()
end

local function build(log)
    local p = CreateFrame("Frame", "FlowQuestText", log)
    p:SetWidth(QT.WIDTH)
    p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints()
    ns.theme:PaintGround(p.bg, 0.94)
    p.head = ns.theme:TitleBar(p, "Flow Quest Text", "Interface\\Icons\\INV_Misc_Book_08")
    p.close = CreateFrame("Button", nil, p, "UIPanelCloseButton")
    p.close:SetPoint("TOPRIGHT", 2, 2)
    p.close:SetScript("OnClick", function() QR.CloseText() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    -- Dragged, it moves the log it hangs on.
    p:EnableMouse(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", function() local fn = log:GetScript("OnDragStart"); if fn then fn(log) end end)
    p:SetScript("OnDragStop", function() local fn = log:GetScript("OnDragStop"); if fn then fn(log) end; QT.Place() end)
    log:HookScript("OnDragStop", function() QT.Place() end)
    p.scroll = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
    p.scroll.scrollBarHideable = true   -- (the game's own switch: no bar when it all fits)
    p.scroll:SetPoint("TOPLEFT", QT.SIDE, -(ns.theme.TITLE_H + 8))
    p.scroll:SetPoint("BOTTOMRIGHT", -QT.BAR, 10)
    p.body = CreateFrame("Frame", nil, p.scroll)
    p.body:SetSize(QT.WIDTH - QT.SIDE - QT.BAR, 1)
    p.scroll:SetScrollChild(p.body)
    p.texts, p.items, p.hits = {}, {}, {}
    -- (The route changed: which step an objective is may have. A string compared, twice a second, while it's on screen.)
    ns.perf.SetOnUpdate(p, function()
        local sig = ns.questSteps.Sig()
        if p.routeSig ~= sig then p.routeSig = sig; QT.Soon() end
    end, 0.5)
    p:SetScript("OnHide", function() ns.mapOpen.Disarm(true) end)
    p:SetScript("OnSizeChanged", function(self, w)
        if self.laidFor and math.abs((w or 0) - self.laidFor) > 0.5 then QT.Layout() end   -- (a narrower screen: wrapped again)
    end)
    p:Hide()
    return p
end

local function textAt(p, n)
    local fs = p.texts[n]
    if not fs then
        fs = p.body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetWordWrap(true)
        if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end   -- (one very long word is broken, not run past the edge)
        p.texts[n] = fs
    end
    return fs
end
local function itemAt(p, n)
    local b = p.items[n]
    if not b then
        b = CreateFrame("Button", nil, p.body)
        b:SetHeight(QT.ITEM_H)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(QT.ITEM_H - 2, QT.ITEM_H - 2); b.icon:SetPoint("LEFT")
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints(); b.hl:SetColorTexture(1, 1, 1, 0.08)
        b.text = b:CreateFontString(nil, "OVERLAY", QT.FONTS.item)
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 6, 0); b.text:SetPoint("RIGHT")
        b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
        b:SetScript("OnEnter", itemEnter)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        ns.priceChart.AltClick(b, function(self) return self.link end)   -- (26.52.68)
        p.items[n] = b
    end
    return b
end

-- (26.53.134) A line you can click: a button over its words, in the panel's own words' place.
local function hitEnter(self)
    local b = self.block
    if not b then return end
    if b.tip and b.tip[1] then
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(tostring(b.tip[1]), 1, 1, 1, true)
        for i = 2, #b.tip do GameTooltip:AddLine(tostring(b.tip[i]), 0.8, 0.8, 0.8, true) end
        GameTooltip:Show()
    end
    ns.questSteps.Arm(self, b.step)
end
local function hitClick(self)
    local b = self.block
    if not b then return end
    if b.click then b.click(); QT.Paint()
    elseif b.quest then QR.ShowText(b.quest, { title = b.name })
    elseif b.whole then ns.questLine:Show(b.whole)
    elseif b.step then ns.questSteps.Click(b.step) end
end
local function hitAt(p, n)
    local h = p.hits[n]
    if not h then
        h = CreateFrame("Button", nil, p.body)
        h.hl = h:CreateTexture(nil, "HIGHLIGHT"); h.hl:SetAllPoints(); h.hl:SetColorTexture(1, 1, 1, 0.08)
        h:SetScript("OnEnter", hitEnter)
        h:SetScript("OnLeave", function() GameTooltip:Hide() end)
        h:SetScript("OnClick", hitClick)
        p.hits[n] = h
    end
    return h
end

-- Lays panel.blocks out, one under the other. Each text's width is set before its height is asked for.
function QT.Layout()
    local p = panel
    if not (p and p.blocks) then return end
    p.laidFor = p:GetWidth()
    local w = math.max(50, p.laidFor - QT.SIDE - QT.BAR)
    p.body:SetWidth(w)
    local y, nText, nItem, nHit = 0, 0, 0, 0
    for i, b in ipairs(p.blocks) do
        y = y + (i > 1 and QT.GAPS[b.kind] or 0)
        if b.kind == "item" then
            nItem = nItem + 1
            local row = itemAt(p, nItem)
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, -y); row:SetWidth(w)
            row.link = b.link
            row.icon:SetTexture(b.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            row.icon:SetVertexColor(1, b.usable == false and 0.3 or 1, b.usable == false and 0.3 or 1)   -- (red: not for you, as the game shows it)
            row.text:SetText(b.text)
            local r, g, bl, known = ns.QualityColor(b.quality, _G.ITEM_QUALITY_COLORS)
            if known == 0 then r, g, bl = 1, 1, 1 end
            row.text:SetTextColor(r, g, bl)
            row:Show()
            y = y + QT.ITEM_H
        else
            nText = nText + 1
            local fs = textAt(p, nText)
            fs:SetFontObject(_G[QT.FONTS[b.kind]] or GameFontHighlight)
            fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")   -- (after the font: it may bring its own)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", 0, -y)
            fs:SetWidth(w)
            fs:SetText(b.kind == "link" and ("|cff" .. ns.questSteps.LINK .. b.text .. "|r") or b.text)
            fs:Show()
            local high = math.ceil(fs:GetStringHeight() or 0)
            if b.click or b.quest or b.whole or b.step then
                nHit = nHit + 1
                local h = hitAt(p, nHit)
                h.block = b
                h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y); h:SetSize(w, math.max(1, high))
                h:Show()
            end
            y = y + high
        end
    end
    for i = nHit + 1, #p.hits do p.hits[i].block = nil; p.hits[i]:Hide() end
    for i = nText + 1, #p.texts do p.texts[i]:SetText(""); p.texts[i]:Hide() end
    for i = nItem + 1, #p.items do p.items[i].link = nil; p.items[i]:Hide() end
    p.body:SetHeight(math.max(1, y))
    if p.scroll.UpdateScrollChildRect then p.scroll:UpdateScrollChildRect() end   -- (how far it scrolls, at once)
end

-- Notes a read for the diagnostics, when it says something new.
local function noteRead(v)
    local r = v.rewards
    local e = { id = v.id, at = date and date("%H:%M:%S") or "?", way = v.way, why = v.why, desc = v.desc and #v.desc or 0, obj = v.obj and #v.obj or 0,
        asks = v.asks and #v.asks or nil, inLog = v.inLog, choices = r and #r.choices, items = r and #r.items, spells = r and #r.spells,
        money = r and r.money, xp = r and r.xp, missing = r and r.missing }
    local last = QT.reads[#QT.reads]
    if last then
        local same = true
        for _, k in ipairs({ "id", "way", "why", "desc", "obj", "asks", "inLog", "choices", "items", "spells", "money", "xp", "missing" }) do
            if last[k] ~= e[k] then same = false end
        end
        if same then return end
    end
    QT.reads[#QT.reads + 1] = e
    if #QT.reads > 8 then table.remove(QT.reads, 1) end
end

-- Reads the quest shown and draws it, if anything about it changed (so a tooltip or your place in a long
-- text isn't lost each time the quest log updates).
function QT.Paint()
    local p = panel
    if not (p and p:IsShown()) then return end
    local v = QT.id and QT.View(QT.id) or nil
    if v then
        QT.waiting = (v.rewards and v.rewards.missing or 0) > 0 or (v.inLog and not v.way)
        noteRead(v)
        if v.inLog then QT.name, QT.level = v.title, v.level end   -- (still named once it leaves the log)
    end
    local blocks = v and QT.Blocks(v) or { { kind = "small", text = QT.HINT } }
    local sig = {}
    for i, b in ipairs(blocks) do
        sig[i] = b.kind .. b.text .. tostring(b.icon) .. tostring(b.link) .. tostring(b.quality) .. tostring(b.usable) .. (b.tip and table.concat(b.tip, "|") or "")
    end
    sig = table.concat(sig, "\n")
    if p.sig ~= sig then
        p.sig, p.blocks = sig, blocks
        QT.Layout()
    end
    if p.shownId ~= QT.id then
        p.shownId = QT.id
        p.scroll:SetVerticalScroll(0)
    end
end

-- Lights the Text link of the quest shown.
function QT.MarkLinks()
    local log = QR._Frame()
    for _, b in ipairs(log and log.rows or {}) do
        local link = b.textLink
        if link then
            link.on = QT.IsOpen() and b.row ~= nil and b.row.id == QT.id
            local c = link.on and ns.theme.arrow or QR.LINK
            link.text:SetTextColor(c[1], c[2], c[3])
        end
    end
end

function QT.Open()
    local log = QR._Frame()
    if not log then return nil end
    panel = panel or build(log)
    panel:Show()
    QT.Place()
    QT.Paint()
    QT.MarkLinks()
    if ns.textFit then ns.textFit.SweepSoon(panel) end   -- (its buttons' words, as in every Flow window)
    return panel
end

-------------------------------------------------------------------------------
-- Flow Quest Log's side of it
-------------------------------------------------------------------------------
-- Shows quest `id`'s text beside Flow Quest Log. row: the row it was asked from (its title and level, for a
-- quest that isn't in your log).
function QR.ShowText(id, row)
    if QT.id ~= id or not QT.IsOpen() then QT.Forget() end
    if row or QT.id ~= id then QT.name, QT.level = row and row.title, row and row.level end
    QT.id = id
    keep(true)
    return QT.Open()
end
function QR.CloseText()
    keep(false)
    if panel then panel:Hide() end
    local log = QR._Frame()
    if log then log:SetClampRectInsets(0, 0, 0, 0) end
    QT.MarkLinks()
end

-- A row's Text link: opens the quest's text; on the quest shown, closes it.
function QR.TextClick(row)
    if not row then return end
    if QT.IsOpen() and QT.id == row.id then return QR.CloseText() end
    return QR.ShowText(row.id, row)
end
function QR.TextLink(parent)
    local b = CreateFrame("Button", nil, parent)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT")
    b.text:SetText(QT.LINK_WORDS)
    b.text:SetTextColor(QR.LINK[1], QR.LINK[2], QR.LINK[3])
    b:SetSize(math.max(20, b.text:GetStringWidth() + 2), 14)
    b:SetScript("OnEnter", function(self)
        self.text:SetTextColor(1, 1, 1)
        QR.ShowDetails(self.on and "Click: close this quest's text."
            or "Read this quest beside the list: what the giver says, what to do and what you get.")
    end)
    b:SetScript("OnLeave", function() QT.MarkLinks() end)
    b:SetScript("OnClick", function(self) QR.TextClick(self:GetParent().row) end)
    return b
end

-- (26.53.134) A click on a quest in Flow Quest Log shows all of it in one place, here: its steps, its quest line, its text. It
-- opened Flow Quest Line too, a window more for the same quest. That one follows only while it's up already; asked for with no
-- log open (Flow Planner's rows), it's the one that opens.
local click = QR.RowClick
function QR.RowClick(row, ...)
    local log, QL = QR._Frame(), ns.questLine._Frame()
    if not (row and log and log:IsShown()) then return click(row, ...) end
    if QL and QL:IsShown() then click(row, ...) end
    QR.ShowText(row.id, row)
end
local paint = QR.Paint
function QR.Paint(...)
    paint(...)
    pcall(QT.MarkLinks)
end
-- (An error in the panel never keeps Flow Quest Log, or the step card's link, from opening it.)
local function safely(fn, ...)
    local ok, err = pcall(fn, ...)
    if ok then return end
    ns:Log("quests", "quest text: " .. tostring(err))
    if ns.problems and ns.problems.Caught then pcall(ns.problems.Caught, err) end
end
-- Flow Quest Log opened: its text panel as you left it.
local show = QR.Show
function QR.Show(self, ...)
    local f = show(self, ...)
    if QT.Kept() then safely(QT.Open) end
    return f
end
-- Opened on one quest (the step card's link): on its text too.
local pick = QR.Select
function QR.Select(id, ...)
    local f = pick(id, ...)
    safely(QR.ShowText, id)
    return f
end

-- A quest's progress, or one taken, handed in or dropped: read again, once for a burst of events.
local soon
function QT.Soon()
    if soon or not (panel and panel:IsVisible()) then return end
    soon = true
    C_Timer.After(0.2, function() soon = nil; QT.Paint() end)
end
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do
    ns:On(event, QT.Soon)
end
-- What the game had to fetch first: the quest itself, or a reward's name.
ns:On("QUEST_DATA_LOAD_RESULT", function(id) if QT.waiting and id == QT.id then QT.Soon() end end)
ns:On("GET_ITEM_INFO_RECEIVED", function() if QT.waiting then QT.Soon() end end)
-- (After Flow has put its windows back: ScreenChange.lua.)
local function screenChanged() C_Timer.After(1, function() pcall(QT.Place) end) end
ns:On("DISPLAY_SIZE_CHANGED", screenChanged)
ns:On("UI_SCALE_CHANGED", screenChanged)

-------------------------------------------------------------------------------
-- For the diagnostics ("quest text"): which call gave the text and how long it was; never the words.
-------------------------------------------------------------------------------
function QT.Lines()
    local function has(v) return v ~= nil and "yes" or "no" end

    local out = { string.format("Flow Quest Text: %s; %s", QT.Kept() and "kept open" or "closed",
        panel and string.format("on the log's %s%s, %d wide, text %d high in %d", tostring(panel.side or "?"), panel.room == false and " (no room: the log is held in)" or "",
            panel:GetWidth() or 0, panel.body:GetHeight() or 0, panel.scroll:GetHeight() or 0) or "not opened this session") }
    out[#out + 1] = string.format("  the client has: GetQuestLogQuestText %s, GetLogIndexForQuestID %s, SetSelectedQuest %s, GetQuestLogRewardInfo %s, GetQuestLogChoiceInfo %s, reward spells %s",
        has(GetQuestLogQuestText), has(C_QuestLog and C_QuestLog.GetLogIndexForQuestID), has(C_QuestLog and C_QuestLog.SetSelectedQuest),
        has(GetQuestLogRewardInfo), has(GetQuestLogChoiceInfo), has(C_QuestInfoSystem and C_QuestInfoSystem.GetQuestRewardSpells))
    for _, e in ipairs(QT.reads) do
        if e.inLog then
            out[#out + 1] = string.format("  %s [%s] %s%s: description %d characters, objectives text %d; rewards: %d to choose from, %d given, %d spells, money %s, XP %s%s",
                e.at, tostring(e.id), e.way and ("read " .. e.way) or "no text", e.why and (" (" .. e.why .. ")") or "", e.desc, e.obj,
                e.choices or 0, e.items or 0, e.spells or 0, tostring(e.money), tostring(e.xp),
                (e.missing or 0) > 0 and string.format("; %d without a name yet", e.missing) or "")
        else
            out[#out + 1] = string.format("  %s [%s] not in your log: %s", e.at, tostring(e.id),
                e.asks and string.format("Questie's words, %d characters", e.asks) or "nothing from Questie either")
        end
    end
    if #QT.reads == 0 then out[#out + 1] = "  no quest read this session" end
    out[#out + 1] = ns.questTip.DumpLine()   -- (26.53.140: pointing at the game's own quest lists)
    return out
end
