-------------------------------------------------------------------------------
-- Flow - Nav/DungeonPlan.lua
-- Flow Dungeon Map's own plan of a dungeon: its bosses in order and your quests inside (0.35.692).
--
-- "When we add the maps for all the dungeons, we also include the guides that show where to go and what
-- to do, and where the bosses are in the map." Inside Blackfathom Deeps (2026-12-03) Forever gave Flow
-- no map of the dungeon and no position ("map nil, position not given"): there's no picture to draw on.
-- What is known is where things stand inside: Questie's own spawns of each boss and of each thing your
-- quests need, in the dungeon's map coordinates (read at runtime: nothing of Questie's is copied). So
-- when the game has no picture, Flow Dungeon Map draws a plan of those:
--   * the bosses as skulls, numbered in the order you meet them (the boss list in BossLootData.lua is
--     kept in that order);
--   * what your quests need (the creatures, the things to loot or use) as gold marks, and the people
--     inside who give a quest as "!";
-- and under it, the guide: each boss in turn, and what you do for your quests here, in order of where
-- they stand along the way. Point at a mark for what it is.
--
-- It's a plan, not a picture: no walls, and the game doesn't say where you are in there, so there's no
-- "you" on it. Tips for each fight are the next part (written for each dungeon, in Flow's own words).
-------------------------------------------------------------------------------

local _, ns = ...
local DM = ns.dungeonMap
if not DM then return end
local D = ns.dungeons

DM.PLAN_SPOTS = 6       -- spots drawn for one thing your quests need (a crystal has many)
DM.PLAN_PAD = 24        -- pixels kept free round the plan's edge

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the spots of something in one of the dungeon's areas. spawns: Questie's { [areaID] = { { x, y } } }.
-- -> { { area, x, y } } (at most `max`)
function DM.SpotsIn(spawns, areas, max)
    local out = {}
    if type(spawns) ~= "table" or type(areas) ~= "table" then return out end
    local keys = {}
    for area in pairs(spawns) do if areas[area] then keys[#keys + 1] = area end end
    table.sort(keys)
    for _, area in ipairs(keys) do
        for _, s in ipairs(spawns[area] or {}) do
            if type(s) == "table" and type(s[1]) == "number" and type(s[2]) == "number" and s[1] >= 0 then
                out[#out + 1] = { area = area, x = s[1], y = s[2] }
                if max and #out >= max then return out end
            end
        end
    end
    return out
end

-- Pure: the plan's points. src:
--   areas: { [areaID] = true }; bosses: { npcID, ... } in order;
--   quests: { { id, name, needs = { { kind = "npc"|"object", id, what } }, giver = npcID or nil } };
--   spawns(kind, id) -> Questie's spawns; name(kind, id) -> its name.
-- -> points { { kind = "boss"|"need"|"giver", x, y, area, name, order, quest } }, the area drawn
-- (the one with the most points: a dungeon of several maps draws its biggest), and the bosses in order
-- ({ order, name, placed }).
function DM.PlanFrom(src)
    local points, bosses = {}, {}
    for i, npc in ipairs(src.bosses or {}) do
        local name = src.name("npc", npc) or ("Boss " .. i)
        local spot = DM.SpotsIn(src.spawns("npc", npc), src.areas, 1)[1]
        bosses[#bosses + 1] = { order = i, name = name, placed = spot ~= nil }
        if spot then points[#points + 1] = { kind = "boss", x = spot.x, y = spot.y, area = spot.area, name = name, order = i, npc = npc } end
    end
    for _, q in ipairs(src.quests or {}) do
        for _, need in ipairs(q.needs or {}) do
            for _, spot in ipairs(DM.SpotsIn(src.spawns(need.kind, need.id), src.areas, DM.PLAN_SPOTS)) do
                points[#points + 1] = { kind = "need", x = spot.x, y = spot.y, area = spot.area,
                    name = need.what or src.name(need.kind, need.id) or "?", quest = q.name, questId = q.id }
            end
        end
        if q.giver then
            local spot = DM.SpotsIn(src.spawns("npc", q.giver), src.areas, 1)[1]
            if spot then points[#points + 1] = { kind = "giver", x = spot.x, y = spot.y, area = spot.area,
                name = src.name("npc", q.giver) or "?", quest = q.name, questId = q.id } end
        end
    end
    local count = {}
    for _, p in ipairs(points) do count[p.area] = (count[p.area] or 0) + 1 end
    local area, best = nil, 0
    for a, n in pairs(count) do if n > best or (n == best and a < area) then area, best = a, n end end
    local drawn = {}
    for _, p in ipairs(points) do if p.area == area then drawn[#drawn + 1] = p end end
    return drawn, area, bosses
end

-- Pure: where the plan's points go on a canvas of w x h pixels, keeping the shape (the bounding box of
-- the points, padded). -> function(x, y) -> px, py
function DM.PlanLayout(points, w, h, pad)
    pad = pad or DM.PLAN_PAD
    local x0, y0, x1, y1
    for _, p in ipairs(points or {}) do
        x0, x1 = math.min(x0 or p.x, p.x), math.max(x1 or p.x, p.x)
        y0, y1 = math.min(y0 or p.y, p.y), math.max(y1 or p.y, p.y)
    end
    if not x0 then return function() return w / 2, h / 2 end end
    local spanX, spanY = math.max(x1 - x0, 1), math.max(y1 - y0, 1)
    local scale = math.min((w - 2 * pad) / spanX, (h - 2 * pad) / spanY)
    local offX = (w - spanX * scale) / 2
    local offY = (h - spanY * scale) / 2
    return function(x, y) return offX + (x - x0) * scale, offY + (y - y0) * scale end
end

-- Pure: the guide under the plan. bosses: PlanFrom's; points: its points; quests: src.quests.
-- -> lines
function DM.GuideLines(bosses, points, quests, journal)
    local out = {}
    if #(bosses or {}) > 0 then
        local names = {}
        for _, b in ipairs(bosses) do names[#names + 1] = string.format("%d %s%s", b.order, b.name, b.placed and "" or " (not placed)") end
        out[#out + 1] = "|cffffd200Bosses, in the order you meet them:|r " .. table.concat(names, ", ")
        -- (The game's Dungeon Journal, where it says something of a boss: its first sentence.)
        for _, b in ipairs(bosses) do
            local says = journal and journal[b.name]
            if says then out[#out + 1] = string.format("  %d. %s: %s", b.order, b.name, says) end
        end
    end
    local mine = {}
    for _, q in ipairs(quests or {}) do
        local what = {}
        for _, n in ipairs(q.needs or {}) do what[#what + 1] = n.what or "?" end
        local placed = false
        for _, p in ipairs(points or {}) do if p.quest == q.name then placed = true break end end
        local giver = q.giverName and (" (given inside, by " .. q.giverName .. ")") or ""
        mine[#mine + 1] = string.format("%s%s: %s%s", q.name, giver, #what > 0 and table.concat(what, ", ") or "see the quest",
            placed and "" or " (not placed)")
    end
    if #mine > 0 then
        out[#out + 1] = "|cffffd200Your quests here (gold marks; ! gives a quest):|r"
        for _, l in ipairs(mine) do out[#out + 1] = "  " .. l end
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading Questie and the boss list (at runtime)
-------------------------------------------------------------------------------

local function qdb() return ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB() end
local function ask(fn, id, field)
    if not (fn and id) then return nil end
    local ok, v = pcall(fn, id, field)
    return ok and v or nil
end

-- The bosses of a dungeon, in order: BossLootData's list for an instance in one of its areas.
-- -> { npcID, ... }, the instance's number (the game's Dungeon Journal's)
function DM.BossesOf(areas)
    local data = ns.BossLootData
    for _, inst in ipairs(data and data.instances or {}) do
        if inst.area and areas[inst.area] then
            -- (0.35.819) The list's order isn't the way through: the order you beat them in, once
            -- learned (DungeonBosses.lua), the list's for the rest.
            local DB = ns.dungeonBosses
            local list = {}
            if DB and DB.Ordered and DB.Store then
                for _, o in ipairs(DB.Ordered(inst, DB.Store().order[inst.id])) do list[#list + 1] = o.boss end
            else
                list = inst.bosses or {}
            end
            local out = {}
            for _, b in ipairs(list) do if b.npcs and b.npcs[1] then out[#out + 1] = b.npcs[1] end end
            return out, inst.id
        end
    end
    return {}
end

-- Pure: a journal description cut to its first sentence (at most `max` letters).
function DM.FirstSentence(text, max)
    if type(text) ~= "string" or text == "" then return nil end
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%s+", " ")
    local s = text:match("^(.-[%.!?])%s") or text
    max = max or 160
    if #s > max then s = s:sub(1, max - 3) .. "..." end
    return s
end

-- (0.35.692) What the game's own Dungeon Journal says of each boss: { [name] = text }, and how many it
-- gave. Fight tips in the game's words, not Flow's memory; whether WoW: Forever fills the journal for
-- these dungeons isn't known from outside the game, so the count goes to the diagnostics.
function DM.JournalOf(instanceID)
    local out, n = {}, 0
    if not (instanceID and EJ_GetEncounterInfoByIndex) then return out, nil end
    for i = 1, 20 do
        local ok, name, desc = pcall(EJ_GetEncounterInfoByIndex, i, instanceID)
        if not (ok and name) then break end
        name = ns.api.Safe(name)
        local text = DM.FirstSentence(ns.api.Safe(desc))
        if type(name) == "string" then
            n = n + 1
            if text then out[name] = text end
        end
    end
    return out, n
end

-- What one quest needs inside, from its objectives: { { kind, id, what } }.
local function needsOf(db, id)
    local obj = ask(db.QueryQuestSingle, id, "objectives")
    local out = {}
    if type(obj) ~= "table" then return out end
    for _, c in ipairs(obj[1] or {}) do out[#out + 1] = { kind = "npc", id = c[1], what = ask(db.QueryNPCSingle, c[1], "name") } end
    for _, o in ipairs(obj[2] or {}) do out[#out + 1] = { kind = "object", id = o[1], what = ask(db.QueryObjectSingle, o[1], "name") } end
    for _, it in ipairs(obj[3] or {}) do
        local what = ask(db.QueryItemSingle, it[1], "name")
        for _, n in ipairs(ask(db.QueryItemSingle, it[1], "npcDrops") or {}) do out[#out + 1] = { kind = "npc", id = n, what = what } end
        for _, o in ipairs(ask(db.QueryItemSingle, it[1], "objectDrops") or {}) do out[#out + 1] = { kind = "object", id = o, what = what } end
    end
    return out
end
-- (0.35.928) What a quest needs inside, for Flow Dungeon Map's "your next quest" (DungeonFocus.lua): {} without Questie.
function DM.NeedsOf(id)
    local db = qdb()
    if not (db and id) then return {} end
    local ok, out = pcall(needsOf, db, id)
    return ok and out or {}
end

-- The plan's source for a dungeon by name, or nil (no Questie, or its dungeon list not read yet).
function DM.PlanSource(name)
    local db = qdb()
    if not (db and D and D.AreasOf) then return nil end
    local areas, key = D.AreasOf(name)
    if not areas then return nil end
    local bossIds, instanceID = DM.BossesOf(areas)
    local journal, journalCount = DM.JournalOf(instanceID)
    local quests, seen = {}, {}
    for _, run in ipairs(D.RunsOf and D:RunsOf(key) or {}) do
        for _, list in ipairs({ run.ready or {}, run.pickups or {}, run.inside or {}, run.unknown or {} }) do
            for _, id in ipairs(list) do
                if not seen[id] then
                    seen[id] = true
                    local giver
                    local starts = ask(db.QueryQuestSingle, id, "startedBy")
                    local g = type(starts) == "table" and type(starts[1]) == "table" and starts[1][1] or nil
                    if g and #DM.SpotsIn(ask(db.QueryNPCSingle, g, "spawns"), areas, 1) > 0 then giver = g end
                    quests[#quests + 1] = { id = id, name = ask(db.QueryQuestSingle, id, "name") or ("quest " .. id),
                        needs = needsOf(db, id), giver = giver, giverName = giver and ask(db.QueryNPCSingle, giver, "name") or nil }
                end
            end
        end
    end
    return {
        areas = areas, bosses = bossIds, quests = quests, instance = instanceID, journal = journal, journalCount = journalCount,
        spawns = function(kind, id)
            return kind == "object" and ask(db.QueryObjectSingle, id, "spawns") or ask(db.QueryNPCSingle, id, "spawns")
        end,
        name = function(kind, id)
            return kind == "object" and ask(db.QueryObjectSingle, id, "name") or ask(db.QueryNPCSingle, id, "name")
        end,
    }
end

-------------------------------------------------------------------------------
-- Drawing it in Flow Dungeon Map
-------------------------------------------------------------------------------

local GIVER = "Interface\\GossipFrame\\AvailableQuestIcon"

local function mark(f, i)
    f.planMarks = f.planMarks or {}
    local b = f.planMarks[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.canvas)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.num = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.num:SetPoint("BOTTOM", b, "TOP", 0, -2)
    b:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.title or "?")
        if self.sub then GameTooltip:AddLine(self.sub, 1, 1, 1, true) end
        GameTooltip:Show()
        ns.dungeonPoint.OnMark(self.point)   -- (26.52.74: its row at the right lit)
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); ns.dungeonPoint.OffMark() end)
    f.planMarks[i] = b
    return b
end

-- Draws the plan on the map window's canvas. -> drawn?, the guide's lines
function DM.DrawPlan(f, name)
    for _, b in ipairs(f.planMarks or {}) do b:Hide() end
    local src = DM.PlanSource(name)
    if not src then return false, {} end
    local points, _, bosses = DM.PlanFrom(src)
    local guide = DM.GuideLines(bosses, points, src.quests, src.journal)
    local withText = 0
    for _ in pairs(src.journal or {}) do withText = withText + 1 end
    DM.planSeen = string.format("plan of %s: %d mark(s), %d boss(es); the game's Dungeon Journal (instance %s): %s", tostring(name), #points, #bosses,
        tostring(src.instance), src.journalCount and string.format("%d boss(es), %d with words", src.journalCount, withText) or "not readable")
    ns:Log("dmap", DM.planSeen)
    if #points == 0 then return false, guide end
    f.canvas:SetSize(DM.MAX_W, DM.MAX_H)
    local at = DM.PlanLayout(points, DM.MAX_W, DM.MAX_H)
    local gold = ns.theme and ns.theme.arrow or { 0.9, 0.62, 0 }
    for i, p in ipairs(points) do
        local b = mark(f, i)
        local x, y = at(p.x, p.y)
        b:ClearAllPoints()
        b:SetPoint("CENTER", f.canvas, "TOPLEFT", x, -y)
        b.num:SetText("")
        b.point = p   -- (0.35.928: your next quest's marks are lit, DungeonFocus.lua)
        b:SetAlpha(1)
        if p.kind == "boss" then
            b:SetSize(DM.PIN, DM.PIN)
            b.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
            b.icon:SetVertexColor(1, 1, 1)
            b.num:SetText(tostring(p.order))
            b.title, b.sub = string.format("%d. %s", p.order, p.name), "A boss: the number is the order you meet them in."
            b:SetFrameLevel(f.canvas:GetFrameLevel() + 3)
        elseif p.kind == "giver" then
            b:SetSize(18, 18)
            b.icon:SetTexture(GIVER)
            b.icon:SetVertexColor(1, 1, 1)
            b.title, b.sub = p.name, "Gives " .. tostring(p.quest) .. " here, inside."
            b:SetFrameLevel(f.canvas:GetFrameLevel() + 2)
        else
            b:SetSize(9, 9)
            b.icon:SetColorTexture(gold[1], gold[2], gold[3], 1)
            b.title, b.sub = p.name, "For " .. tostring(p.quest)
            b:SetFrameLevel(f.canvas:GetFrameLevel() + 1)
        end
        b:Show()
    end
    return true, guide
end

ns:Register("help", "dungeonplan", { order = 52, title = "Flow Dungeon Map's plan", lines = {
    "Where the game has no map of a dungeon (WoW: Forever gives add-ons none), Flow Dungeon Map draws a plan: the bosses as numbered skulls in the order you meet them, gold marks for what your quests need inside, ! for who gives a quest in there.",
    "Under it, the guide: the bosses in order and your quests here. /flow dungeonmap opens it (inside a dungeon: that one).",
} })
