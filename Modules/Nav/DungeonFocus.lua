-------------------------------------------------------------------------------
-- Flow - Nav/DungeonFocus.lua (0.35.928)
-- Flow Dungeon Map, one press away inside a dungeon, opened on the quest you need next.
--
-- "I'd like a faster path to the dungeon map, so that when I'm in these dungeons we can
-- quickly get to the quest we need." (A tank: it has to work mid-fight.)
--
--   * A map button on the Flow Tracker's title bar and on its dungeon line (DungeonTracker.lua,
--     RouteTracker.lua RT.MakeButton), and a key: "Flow Dungeon Map" under Flow in the game's Key
--     Bindings, and on the Flow Key Bindings panel (/flow bind, BindMode.lua's `bindKey`). Each opens
--     Flow Dungeon Map, or closes it when it's open.
--   * The map opens on your next quest here: the first in your quest log done in this dungeon that
--     isn't finished. A bar across the top of the map says it ("Next: Blueleaf Tubers  3/6 Blueleaf
--     Tuber - drops from Agathelos the Raging (boss 2)"); its marks on Flow's plan are lit and the
--     others dimmed; the boss where it's done is lit in the boss list at the right (and ringed on the
--     plan), when Flow knows it: the boss that drops what it needs (the boss list's quest drops) or
--     that it asks you to kill (Questie's objectives). (26.53.47) On the game's own picture that boss's skull has an
--     orange ring, and a quest you picked has its circle at once (DungeonSpots.lua).
--   * A quest picked elsewhere (its Boss button in Flow Dungeon Quests, Shift-click on its line in the
--     Flow Tracker) opens the map on that one instead.
--
-- Everything here is Flow's own plain frames: no secure frame, no Blizzard panel, so it works in a
-- fight without taint. The key is a CLICK binding on Flow's own (plain) button, FlowDungeonMapKey.
-------------------------------------------------------------------------------

local _, ns = ...
local DF = {}
ns.dungeonFocus = DF

DF.KEY_BUTTON = "FlowDungeonMapKey"
DF.BINDING = "CLICK FlowDungeonMapKey:LeftButton"
DF.ICON = "Interface\\Icons\\INV_Misc_Map_01"
DF.LIT = { 1, 0.45, 0.1 }    -- your next quest's marks and boss

local plain = ns.dungeons.Plain

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the quest you need next in a dungeon: the first of your log done there that isn't finished, in your
-- log's order (the Flow Tracker's dungeon group lists them the same way). log: ns.quests.Log's; dungeonOf(id).
function DF.Next(name, log, dungeonOf)
    local DT = ns.dungeonTracker
    for _, q in ipairs(log or {}) do
        if DT.Belongs(q, name, dungeonOf) and DT.State(q) == "todo" then return q end
    end
    return nil
end

-- Pure: where a quest is done in a dungeon, if Flow knows: the boss that drops what it needs (a drop of the
-- boss list marked for this quest) or one it asks you to kill (its objectives' creatures). title: the
-- quest's; needs: { { kind = "npc"|"object", id } }; built: DB.Build's boss list.
-- -> { name, order (in the list), why = "drops"|"kill", item, npcs } or nil
function DF.Where(title, needs, built)
    local want = {}
    for _, n in ipairs(needs or {}) do if n.kind == "npc" and n.id then want[n.id] = true end end
    local kill
    for i, b in ipairs(built and built.bosses or {}) do
        local npcs = b.boss and b.boss.npcs or {}
        for _, r in ipairs(b.rows or {}) do
            if title and r.quest == title then return { name = b.name, order = i, why = "drops", item = r.name, npcs = npcs } end
        end
        if not kill then
            for _, npc in ipairs(npcs) do
                if want[npc] then kill = { name = b.name, order = i, why = "kill", npcs = npcs } break end
            end
        end
    end
    return kill
end

-- Pure: what the map shows for a quest. q: an entry of your log, or { id, title } of a quest not in it.
function DF.Make(name, q, where, inLog)
    local DT = ns.dungeonTracker
    return { dungeon = name, id = q.id, title = tostring(q.title or ("quest " .. tostring(q.id))),
        left = inLog and DT.Left(q) or {}, state = inLog and DT.State(q) or nil, inLog = inLog and true or false, where = where }
end

-- Pure: the words across the top of the map. lit: how many of its marks are on Flow's plan.
function DF.Banner(focus, lit)
    if not focus then return nil end
    local s = "|cffff9040Next:|r |cffffd200" .. focus.title .. "|r"
    if #focus.left > 0 then s = s .. "  " .. table.concat(focus.left, ", ")
    elseif focus.state == "done" then s = s .. "  |cff66ff66done: hand it in|r"
    elseif focus.state == "failed" then s = s .. "  |cffff6060failed|r"
    elseif not focus.inLog then s = s .. "  |cff888888(not in your quest log)|r" end
    local w = focus.where
    if w then
        s = s .. string.format("  |cff888888-|r  %s |cffff9040%s|r%s", w.why == "drops" and "drops from" or "kill",
            tostring(w.name or ("boss " .. tostring(w.order))), w.order and string.format(" (boss %d)", w.order) or "")
    elseif (lit or 0) > 0 then
        s = s .. "  |cff888888- the lit marks|r"
    end
    return s
end

-- Pure: is a mark of Flow's plan (DungeonPlan.lua's point) part of the quest shown?
function DF.Mine(point, focus)
    if not (point and focus) then return false end
    if point.kind == "boss" then
        for _, npc in ipairs(focus.where and focus.where.npcs or {}) do if point.npc == npc then return true end end
        return focus.where ~= nil and focus.where.name ~= nil and plain(point.name) == plain(focus.where.name)
    end
    return (point.questId ~= nil and point.questId == focus.id) or (point.quest ~= nil and point.quest == focus.title)
end

-------------------------------------------------------------------------------
-- In the game
-------------------------------------------------------------------------------

DF.asked = nil   -- a quest picked to show: { dungeon, id, title }

local function log()
    local ok, l = pcall(ns.quests and ns.quests.Log or function() return {} end)
    return ok and type(l) == "table" and l or {}
end

-- The quest the map shows for a dungeon: the one picked, else your next. -> DF.Make's, or nil
function DF.FocusFor(name)
    if not name then return nil end
    local list = ns.dungeonLeft.Log(name, log())   -- (26.52.120: read for the wing you're in, and for what's in your bank)
    local q, inLog
    local a = DF.asked
    if a and plain(a.dungeon) == plain(name) then
        for _, e in ipairs(list) do if e.id == a.id then q, inLog = e, true end end
        if not q and a.id then q, inLog = { id = a.id, title = a.title }, false end
    end
    if not q then
        q = DF.Next(name, list, ns.dungeons and ns.dungeons.DoneIn)
        inLog = q ~= nil
    end
    if not q then return nil end
    local DB, DM = ns.dungeonBosses, ns.dungeonMap
    local built = DB and DB.last and DB.last.name == name and DB.last.built or nil
    local needs = DM and DM.NeedsOf and DM.NeedsOf(q.id) or {}
    local focus = DF.Make(name, q, DF.Where(q.title, needs, built), inLog)
    focus.needs = needs
    return focus
end

-- The quest the map is on, picked as it draws a dungeon (DungeonMap.lua, before the boss list). -> the focus
function DF.Pick(name)
    local ok, focus = pcall(DF.FocusFor, name)
    if not ok then ns:Log("dungeon", "focus: " .. tostring(focus)) focus = nil end
    DF.shown = focus
    return focus
end
ns.dungeonMap.PickFocus = DF.Pick

-- The bar across the top of the map.
local function bar(f)
    if f.focusBar then return f.focusBar end
    local b = CreateFrame("Button", nil, f)
    b:SetHeight(18)
    b:SetPoint("TOPLEFT", f.canvas, "TOPLEFT", 0, 0)
    b:SetPoint("TOPRIGHT", f.canvas, "TOPRIGHT", 0, 0)
    b:SetFrameLevel(f.canvas:GetFrameLevel() + 10)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, 0.75)
    b.edge = b:CreateTexture(nil, "BORDER")
    b.edge:SetPoint("BOTTOMLEFT"); b.edge:SetPoint("BOTTOMRIGHT"); b.edge:SetHeight(1)
    b.edge:SetColorTexture(DF.LIT[1], DF.LIT[2], DF.LIT[3], 0.8)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("LEFT", 6, 0); b.text:SetPoint("RIGHT", -6, 0)
    b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        local fo = self.focus
        if not fo then return end
        ns.Tip(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(fo.title, 1, 1, 1)
        for _, l in ipairs(fo.left) do GameTooltip:AddLine("- " .. l, 0.85, 0.85, 0.85) end
        local w = fo.where
        if w then
            GameTooltip:AddLine(w.why == "drops" and string.format("%s drops %s.", tostring(w.name), tostring(w.item or "what it needs"))
                or string.format("It asks you to kill %s.", tostring(w.name)), 1, 0.6, 0.3, true)
        else
            GameTooltip:AddLine("Flow doesn't know which boss: what it needs is lit on the plan where Flow knows the spot.", 0.7, 0.7, 0.7, true)
        end
        GameTooltip:AddLine(fo.inLog and "Your next quest in here (the first in your log not done)." or "The quest you picked.", 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine("Click: Flow Dungeon Quests.", 0.4, 0.8, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
        local DW = ns.dungeonWindow
        if DW and DW.Show and self.focus then pcall(DW.Show, DW, (tostring(self.focus.dungeon):gsub("^[Tt]he ", ""))) end
    end)
    f.focusBar = b
    return b
end

-- Lights the quest shown on Flow Dungeon Map (DungeonMap.lua calls it after each draw). -> the focus, marks lit
function DF.Draw(f, name)
    local focus = DF.shown
    if not (focus and plain(focus.dungeon) == plain(name)) then focus = DF.Pick(name) end
    DF.LightBosses(f, true)   -- (first: the boss that drops it, read from the list just drawn)
    local gold = ns.theme and ns.theme.arrow or { 0.9, 0.62, 0 }
    local L = DF.LIT
    -- Flow's plan: its marks lit, the rest dimmed.
    local lit = 0
    for _, m in ipairs(f.planMarks or {}) do
        local p = m.point
        if m.ring then m.ring:Hide() end
        if m:IsShown() and p then
            local mine = DF.Mine(p, focus)
            if mine then
                lit = lit + 1
                if not m.ring then
                    m.ring = m:CreateTexture(nil, "BACKGROUND")
                    m.ring:SetPoint("TOPLEFT", -4, 4); m.ring:SetPoint("BOTTOMRIGHT", 4, -4)
                end
                m.ring:SetColorTexture(L[1], L[2], L[3], 0.55)
                m.ring:Show()
                m:SetAlpha(1)
                m:SetFrameLevel(f.canvas:GetFrameLevel() + 5)
                if p.kind == "need" then m:SetSize(13, 13); m.icon:SetColorTexture(L[1], L[2], L[3], 1) end
            elseif focus and p.kind ~= "boss" then
                m:SetAlpha(0.4)
                if p.kind == "need" then m.icon:SetColorTexture(gold[1], gold[2], gold[3], 1) end
            else
                m:SetAlpha(1)
            end
        end
    end
    DF.lit = lit
    local b = bar(f)
    b.focus = focus
    local words = DF.Banner(focus, lit)
    b.text:SetText(words or "")
    b:SetShown(words ~= nil)
    return focus, lit
end
ns.dungeonMap.DrawFocus = DF.Draw

-- The boss list at the right: the quest's boss lit (and brought into view when scroll), the drop it needs lit.
-- DungeonBosses.lua draws the list again as items arrive: it calls this after each draw (the boss that drops
-- it may only be known once its drops have loaded). -> the boss's line, or nil
function DF.LightBosses(f, scroll)
    local focus = DF.shown
    if not (f and focus) or plain(f.bossDungeon or focus.dungeon) ~= plain(focus.dungeon) then return nil end
    local DB = ns.dungeonBosses
    local built = DB and DB.last and DB.last.built
    if built then focus.where = DF.Where(focus.title, focus.needs, built) or focus.where end
    local L, target = DF.LIT, nil
    for _, r in ipairs(f.bossRows or {}) do
        if r:IsShown() then
            if r.lineKind == "boss" and r.boss and focus.where and r.boss.name ~= nil and plain(r.boss.name) == plain(focus.where.name) then
                r.bg:SetColorTexture(L[1], L[2], L[3], 0.28); r.bg:Show()
                target = target or r
            elseif r.lineKind == "item" and r.item and r.item.quest == focus.title then
                r.bg:SetColorTexture(L[1], L[2], L[3], 0.18); r.bg:Show()
            end
        end
    end
    if scroll then DF.ScrollTo(f, target) end
    if f.focusBar and f.focusBar:IsShown() then f.focusBar.text:SetText(DF.Banner(focus, DF.lit) or "") end
    return target
end
ns.dungeonMap.LightBosses = DF.LightBosses

-- The boss list scrolled so the lit boss shows (after the list has been laid out).
function DF.ScrollTo(f, row)
    if not (row and f.bossScroll) then return end
    local y = 0
    for _, r in ipairs(f.bossRows or {}) do
        if r == row or not r:IsShown() then break end
        y = y + (r:GetHeight() or 0)
    end
    local function go()
        local range = f.bossScroll.GetVerticalScrollRange and f.bossScroll:GetVerticalScrollRange() or 0
        f.bossScroll:SetVerticalScroll(math.max(0, math.min(y - 4, range)))
    end
    pcall(go)
    if C_Timer and C_Timer.After then C_Timer.After(0, function() pcall(go) end) end
end

-- Flow Dungeon Map on a dungeon (nil: the one you're in, else your next run), on a quest of it (nil: your next).
function DF.Show(name, questId, title)
    DF.asked = questId and { dungeon = name, id = questId, title = title } or nil
    local DM = ns.dungeonMap
    if not (DM and DM.Show) then return false end
    local ok, err = pcall(DM.Show, DM, name)
    if not ok then ns:Log("dungeon", "Flow Dungeon Map: " .. tostring(err)) end
    -- (26.53.47: a quest you picked: the circle round its boss, where Flow has the spot.)
    local f = questId and DM._Frame()
    if ok and f and f:IsShown() then
        local what = { kind = "quest", id = questId, name = title or "This quest", wings = {} }
        if #ns.dungeonSpots.For(f, what) > 0 then ns.dungeonPoint.Keep(what) end
    end
    return ok
end

-- The button and the key: open it on your next quest, or close it. -> true when it opened
function DF.Toggle()
    local DM = ns.dungeonMap
    local f = DM and DM._Frame and DM._Frame()
    if f and f:IsShown() then f:Hide() return false end
    DF.Show(nil)
    return true
end

-- The key's words for a tooltip.
function DF.KeyLine()
    local key = GetBindingKey and GetBindingKey(DF.BINDING)
    if key then return "Your key: " .. ((GetBindingText and GetBindingText(key, "KEY_", true)) or key) .. "." end
    return "No key for it yet: set one with Flow Key Bindings (/flow bind) or the game's Key Bindings, under Flow."
end

-- The Flow Tracker's buttons (RouteTracker.lua RT.MakeButton): on its title bar and on the dungeon's line.
local function tip()
    local f = ns.dungeonMap and ns.dungeonMap._Frame and ns.dungeonMap._Frame()
    return { "Flow Dungeon Map",
        (f and f:IsShown()) and "Click: close it." or "Click: open it on your next quest in here: its objective lit, and the boss where it's done when Flow knows.",
        DF.KeyLine(), "Works in a fight." }
end
DF.BUTTON = { icon = DF.ICON, tip = tip, click = function() DF.Toggle() end }
DF.ROW_BUTTON = { icon = DF.ICON, words = "Map", tip = tip, click = function() DF.Toggle() end }

-- The key: a CLICK binding on Flow's own plain button (no secure template: nothing it does is protected).
local keyButton = CreateFrame("Button", DF.KEY_BUTTON, UIParent)
keyButton:SetSize(1, 1)
keyButton:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
keyButton:EnableMouse(false)
keyButton:SetScript("OnClick", function() DF.Toggle() end)
_G["BINDING_NAME_" .. DF.BINDING] = "Flow Dungeon Map (open or close)"
ns:Register("bindKey", "dungeonMap", { order = 10, cmd = DF.BINDING, label = "Flow Dungeon Map",
    tip = "Opens Flow Dungeon Map on your next quest in the dungeon you're in, or closes it. Works in a fight." })

ns:Register("help", "dungeonfocus", { order = 42, title = "Flow Dungeon Map in a dungeon", lines = {
    "Inside a dungeon: the map button on the Flow Tracker (or your key: Flow Key Bindings, /flow bind) opens Flow Dungeon Map on your next quest there, "
        .. "its marks and its boss lit; again closes it. Works in a fight. Boss on a quest of Flow Dungeon Quests shows that one.",
} })
