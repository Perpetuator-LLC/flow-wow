-------------------------------------------------------------------------------
-- Flow - Nav/DungeonBosses.lua
-- Flow Dungeon Map's boss list: each boss of the dungeon, in the order you meet them, and what it drops
-- (0.35.819).
--
-- "What will it take for us to add the bosses to Flow Dungeon Map, and then show the loot tables for each
-- of those bosses?" Since the map shows the game's own picture (0.35.793) it showed no boss at all: the plan
-- (DungeonPlan.lua) listed them only where there was no picture. And the game says nothing of where a boss
-- stands: inside a dungeon it gives no position (0 of 17229 looks) and add-ons get no combat log on this
-- client. So the bosses are a list beside the picture, not marks on it:
--   * which bosses, and what each drops: BossLootData.lua (item numbers only);
--   * each item's name, icon and tooltip from the game, as it runs (one the game hasn't sent yet says
--     "Loading..." and is filled in when it arrives);
--   * what fits you: the spec marks of your bags (better or worse than what each spec wears), "Quest" for
--     something a quest of yours needs, and how many you carry;
--   * drops the list doesn't have that a boss dropped for you (the loot window says), marked so;
--   * a boss's name: what the game showed when you targeted or pointed at it, else the game's Dungeon
--     Journal, else Questie when it's there;
--   * the order: the order you beat them, learned each run (your target dying, or the corpse you loot).
--     Until then it's the loot list's order, which isn't the way through (The Deadmines lists Cookie after
--     VanCleef, and three rares from outside first).
-- Learned names, orders and drops are game facts, kept for the account (ns.db.dungeonBosses); the run
-- you're in is your character's (ns.db.bossRun).
-------------------------------------------------------------------------------

local _, ns = ...
local DM = ns.dungeonMap
if not DM then return end
local A = ns.api
local DB = {}
ns.dungeonBosses = DB

DB.ROW_H = 18
DB.ICON = 16
DB.RUN_GAP = 3 * 3600    -- back inside after longer than this: a new run
DB.REDRAW = 0.3          -- seconds to wait for more items to arrive before drawing again
DB.MAX_DROPS = 30        -- drops seen kept per boss

ns:OnLoad(function(saved)
    saved.dungeonBosses = saved.dungeonBosses or {}
    saved.bossRun = saved.bossRun or {}
end)
ns:PerCharacter("bossRun")   -- the run you're in is yours; what was learned of the bosses is the account's

local function store()
    local s = ns.db.dungeonBosses
    if type(s) ~= "table" then s = {}; ns.db.dungeonBosses = s end
    s.names, s.order, s.inst, s.drops = s.names or {}, s.order or {}, s.inst or {}, s.drops or {}
    return s
end
DB.Store = store
local function runNow() ns.db.bossRun = ns.db.bossRun or {}; return ns.db.bossRun end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local function plain(s)
    return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%a%d]", ""))
end
DB.Plain = plain

-- Pure: a creature's number from its GUID ("Creature-0-1-2-3-4887-0000ABCD" -> 4887), nil for players,
-- pets and anything else.
function DB.NpcOf(guid)
    if type(guid) ~= "string" then return nil end
    local kind, npc = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(npc)
end

-- Pure: every boss creature in the data -> { inst = instance, boss = its entry, i = its place in the list }.
function DB.Index(data)
    local out = {}
    for _, inst in ipairs(data and data.instances or {}) do
        for i, b in ipairs(inst.bosses or {}) do
            for _, npc in ipairs(b.npcs or {}) do
                if not out[npc] then out[npc] = { inst = inst, boss = b, i = i } end
            end
        end
    end
    return out
end

-- Pure: an instance of the data by its number.
function DB.InstanceById(data, id)
    for _, inst in ipairs(data and data.instances or {}) do
        if inst.id == id then return inst end
    end
    return nil
end

-- Pure: which instance of the data a dungeon's name is. src (each may be missing):
--   learned: { [plain dungeon name] = instance id } (where you met one of its bosses);
--   areas: { [areaID] = true } (Questie's areas of the dungeon);
--   journalName(id) -> the game's Dungeon Journal's name for an instance.
-- -> instance, how it was found ("met", "areas", "journal") or nil
function DB.InstanceFor(data, name, src)
    if not (data and name) then return nil end
    src = src or {}
    local id = src.learned and src.learned[plain(name)]
    local inst = id and DB.InstanceById(data, id)
    if inst then return inst, "met" end
    if type(src.areas) == "table" then
        for _, i in ipairs(data.instances or {}) do
            if i.area and src.areas[i.area] then return i, "areas" end
        end
    end
    if src.journalName then
        local want = plain(name)
        for _, i in ipairs(data.instances or {}) do
            local ok, jn = pcall(src.journalName, i.id)
            if ok and type(jn) == "string" and plain(jn) == want then return i, "journal" end
        end
    end
    return nil
end

-- Pure: a boss's name and where it came from. boss: the data's entry; src: learned = { [npc] = name },
-- journal(e) -> name, questie(npc) -> name (each may be missing).
-- -> name or nil, "game" | "journal" | "questie" | nil
function DB.NameOf(boss, src)
    src = src or {}
    for _, npc in ipairs(boss and boss.npcs or {}) do
        local n = src.learned and src.learned[npc]
        if type(n) == "string" and n ~= "" then return n, "game" end
    end
    if boss and boss.e and src.journal then
        local ok, n = pcall(src.journal, boss.e)
        if ok and type(n) == "string" and n ~= "" then return n, "journal" end
    end
    if src.questie then
        for _, npc in ipairs(boss and boss.npcs or {}) do
            local ok, n = pcall(src.questie, npc)
            if ok and type(n) == "string" and n ~= "" then return n, "questie" end
        end
    end
    return nil
end

-- Pure: a run, the one going on or a new one. A new one when it's another dungeon or you were last
-- inside more than RUN_GAP ago.
function DB.RunFor(cur, name, now)
    if type(cur) == "table" and cur.name == name and type(cur.at) == "number" and now - cur.at <= DB.RUN_GAP then
        return cur, false
    end
    return { name = name, kills = {}, at = now }, true
end

-- Pure: a boss beaten in a run. order: { [npc] = { s = sum of places, n = runs } } for its instance.
-- The boss's place is how many bosses this run has beaten with it. -> true if it was new this run
function DB.Beat(run, order, npc, now)
    if not (run and npc) then return false end
    run.kills = run.kills or {}
    for _, k in ipairs(run.kills) do if k == npc then return false end end
    run.kills[#run.kills + 1] = npc
    run.at = now or run.at
    local o = order[npc] or { s = 0, n = 0 }
    o.s, o.n = o.s + #run.kills, o.n + 1
    order[npc] = o
    return true
end

-- Pure: a boss's learned place (the mean of its places), or nil.
local function placeOf(order, boss)
    local best
    for _, npc in ipairs(boss.npcs or {}) do
        local o = order and order[npc]
        if o and (o.n or 0) > 0 then
            local p = o.s / o.n
            if not best or p < best then best = p end
        end
    end
    return best
end

-- Pure: the bosses in the order to show. Those whose place you've learned first, by it; then the rest in
-- the data's order. -> { { boss, i = the data's place, place = learned or nil } }
function DB.Ordered(inst, order)
    local met, rest = {}, {}
    for i, b in ipairs(inst and inst.bosses or {}) do
        local p = placeOf(order, b)
        if p then met[#met + 1] = { boss = b, i = i, place = p } else rest[#rest + 1] = { boss = b, i = i } end
    end
    table.sort(met, function(a, b) if a.place ~= b.place then return a.place < b.place end return a.i < b.i end)
    for _, r in ipairs(rest) do met[#met + 1] = r end
    return met
end

-- Pure: one drop as a row. info: { name, quality } from the game (name nil: not sent yet); cmp: the gear
-- comparison (ns.gear:Compare) or nil; quest: Flow's quest item entry ({ quest, inLog }) or nil; have: how
-- many you carry; role: the spec you level as; seen: dropped for you, off this boss.
function DB.LootRow(id, info, cmp, quest, have, role, seen)
    info = info or {}
    local row = { id = id, name = info.name, quality = info.quality, loaded = info.name ~= nil, seen = seen }
    if cmp and cmp.canUse and cmp.diffs then
        row.diffs = cmp.diffs
        local gain = cmp.diffs[role or "dps"]
        if gain and ns.SpecTrend(gain) == "up" then row.gain = gain end
    end
    if quest and quest.quest then row.quest, row.inLog = quest.quest, quest.inLog end
    if (tonumber(have) or 0) > 0 then row.have = tonumber(have) end
    return row
end

-- Pure: the drops in the order to show: upgrades for you (the biggest first), then what a quest of yours
-- needs, then the rest as listed.
function DB.SortLoot(rows)
    for i, r in ipairs(rows) do r.n = i end
    local function rank(r) return r.gain and 0 or (r.quest and r.inLog) and 1 or r.quest and 2 or 3 end
    table.sort(rows, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        if ra == 0 and a.gain ~= b.gain then return a.gain > b.gain end
        return a.n < b.n
    end)
    return rows
end

-- Pure: the words at a row's right: "Quest", "2 in bags", "dropped for you".
function DB.RowNote(r)
    local bits = {}
    if r.quest then bits[#bits + 1] = r.inLog and "|cffffd200Quest|r" or "|cffbbaa66Quest later|r" end
    if r.have then bits[#bits + 1] = string.format("|cffaaaaaa%d in bags|r", r.have) end
    if r.seen and r.notListed then bits[#bits + 1] = "|cff88ccffdropped for you|r" end
    return table.concat(bits, "  ")
end

-- Pure: what Flow adds to an item's tooltip. roleLabel: your levelling spec's name.
function DB.TipLines(r, roleLabel)
    local out = {}
    if r.gain then out[#out + 1] = string.format("Flow: better than what you wear, +%.1f for %s", r.gain, roleLabel or "your spec") end
    if r.quest then out[#out + 1] = r.inLog and ("Flow: for your quest " .. r.quest) or ("Flow: for " .. r.quest .. ", a quest you can take soon") end
    if r.have then out[#out + 1] = string.format("Flow: you carry %d", r.have) end
    if r.seen then out[#out + 1] = string.format("Flow: this boss has dropped it for you %d time%s", r.seen, r.seen == 1 and "" or "s") end
    if r.notListed then out[#out + 1] = "Flow: not in Flow's loot list for this boss: the game dropped it anyway" end
    return out
end

-------------------------------------------------------------------------------
-- What the game says
-------------------------------------------------------------------------------
local index
local function bossIndex()
    index = index or DB.Index(ns.BossLootData)
    return index
end

-- The game's Dungeon Journal: a boss's name, an instance's name (nil where this client has none).
function DB.JournalBoss(e)
    if not (e and EJ_GetEncounterInfo) then return nil end
    local ok, name = pcall(EJ_GetEncounterInfo, e)
    name = ok and A.Safe(name) or nil
    return type(name) == "string" and name ~= "" and name or nil
end
function DB.JournalInstance(id)
    if not (id and EJ_GetInstanceInfo) then return nil end
    local ok, name = pcall(EJ_GetInstanceInfo, id)
    name = ok and A.Safe(name) or nil
    return type(name) == "string" and name ~= "" and name or nil
end
local function questieName(npc)
    local db = ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB()
    if not (db and db.QueryNPCSingle) then return nil end
    local ok, n = pcall(db.QueryNPCSingle, npc, "name")
    return ok and n or nil
end
DB.QuestieName = questieName

-- The data's instance for a dungeon by name.
function DB.InstanceOf(name)
    local areas
    if ns.dungeons and ns.dungeons.AreasOf then
        local ok, a = pcall(ns.dungeons.AreasOf, name)
        areas = ok and a or nil
    end
    return DB.InstanceFor(ns.BossLootData, name, { learned = store().inst, areas = areas, journalName = DB.JournalInstance })
end

-- A unit inside the dungeon you're in: its name if it's a boss, and whether you beat it.
function DB.SeeUnit(unit)
    local dungeon = DM.Inside()
    if not dungeon or not UnitExists(unit) then return nil end
    local npc = DB.NpcOf(A.Safe(UnitGUID(unit)))
    local hit = npc and bossIndex()[npc]
    if not hit then return nil end
    local s = store()
    local name = A.Safe(UnitName(unit))
    if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then s.names[npc] = name end
    s.inst[plain(dungeon)] = hit.inst.id   -- (by its plain name: "The Deadmines" and "Deadmines" are one)
    if A.Safe(UnitIsDead(unit)) == true then DB.Beaten(dungeon, hit.inst.id, npc) end
    return npc
end

-- A boss beaten in the dungeon you're in.
function DB.Beaten(dungeon, instID, npc)
    local s = store()
    local cur, new = DB.RunFor(runNow().cur, dungeon, time())
    runNow().cur = cur
    if new then ns:Log("dungeon", "bosses: a new run of " .. tostring(dungeon)) end
    s.order[instID] = s.order[instID] or {}
    if DB.Beat(cur, s.order[instID], npc, time()) then
        ns:Log("dungeon", string.format("bosses: %s beaten, number %d this run of %s", tostring(s.names[npc] or npc), #cur.kills, tostring(dungeon)))
        DB.Changed()
    end
end

-- The loot window: a boss's corpse is a beaten boss, and what it dropped is kept.
function DB.OnLoot()
    if not (DM.Inside() and GetLootSourceInfo and GetNumLootItems) then return end
    local s = store()
    local n = A.Safe(GetNumLootItems()) or 0
    local seenNpc = {}
    for slot = 1, n do
        local okS, guid = pcall(GetLootSourceInfo, slot)
        local npc = okS and DB.NpcOf(A.Safe(guid)) or nil
        local hit = npc and bossIndex()[npc]
        if hit then
            if not seenNpc[npc] then
                seenNpc[npc] = { guid = A.Safe(guid) }
                DB.Beaten(DM.Inside(), hit.inst.id, npc)
            end
            local link = GetLootSlotLink and A.Safe(GetLootSlotLink(slot))
            local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
            if id then seenNpc[npc][id] = true end
        end
    end
    -- (Each corpse counted once a session: opening its loot again isn't another drop.)
    DB.looted = DB.looted or {}
    for npc, got in pairs(seenNpc) do
        if got.guid and not DB.looted[got.guid] then
            DB.looted[got.guid] = true
            local d = s.drops[npc] or {}
            local kinds = 0
            for _ in pairs(d) do kinds = kinds + 1 end
            for id in pairs(got) do
                if id ~= "guid" and (d[id] or kinds < DB.MAX_DROPS) then
                    if not d[id] then kinds = kinds + 1 end
                    d[id] = (d[id] or 0) + 1
                end
            end
            s.drops[npc] = d
        end
    end
end

local watch   -- the boss you have targeted, if any
ns:On("PLAYER_TARGET_CHANGED", function()
    local ok, npc = pcall(DB.SeeUnit, "target")
    watch = ok and npc or nil
end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(DB.SeeUnit, "mouseover") end)
ns:On("UNIT_HEALTH", function(unit) if watch and unit == "target" then pcall(DB.SeeUnit, "target") end end)
ns:On("PLAYER_REGEN_ENABLED", function() if watch then pcall(DB.SeeUnit, "target") end end)
ns:On("LOOT_OPENED", function() pcall(DB.OnLoot) end)

-------------------------------------------------------------------------------
-- The list beside the picture
-------------------------------------------------------------------------------
local QUALITY = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }

-- One drop of the list, read from the game now.
function DB.ReadItem(id, boss, role, quests)
    local name, link, quality = A.ItemInfo(id)
    name, link, quality = A.Safe(name), A.Safe(link), A.Safe(quality)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local cmp
    if link and ns.gear and ns.gear.Compare then
        local ok, c = pcall(ns.gear.Compare, ns.gear, link)
        cmp = ok and c or nil
    end
    local seen
    for _, npc in ipairs(boss.npcs or {}) do
        local d = store().drops[npc]
        if d and d[id] then seen = (seen or 0) + d[id] end
    end
    local row = DB.LootRow(id, { name = name, quality = quality }, cmp, quests and quests[id], A.Count and A.Count(id) or 0, role, seen)
    row.link = link
    return row
end

-- Everything the list shows for a dungeon. -> { inst, how, bosses = { { name, source, place, i, rows } },
--   items, loading, names = { game, journal, questie, none } } or nil (Flow has no boss list for it)
function DB.Build(name)
    local inst, how = DB.InstanceOf(name)
    if not inst then return nil end
    local s = store()
    local role = ns.LevelingRole and ns:LevelingRole() or "dps"
    local quests
    if ns.quests and ns.quests.QuestItems then
        local ok, q = pcall(ns.quests.QuestItems, ns.quests)
        quests = ok and q or nil
    end
    local out = { inst = inst, how = how, bosses = {}, items = 0, loading = 0, names = { game = 0, journal = 0, questie = 0, none = 0 } }
    for _, o in ipairs(DB.Ordered(inst, s.order[inst.id])) do
        local b = o.boss
        local bname, source = DB.NameOf(b, { learned = s.names, journal = DB.JournalBoss, questie = questieName })
        out.names[source or "none"] = out.names[source or "none"] + 1
        local rows, listed = {}, {}
        for _, id in ipairs(b.items or {}) do
            if not listed[id] then
                listed[id] = true
                rows[#rows + 1] = DB.ReadItem(id, b, role, quests)
            end
        end
        -- (What the game dropped off this boss that the list doesn't have.)
        for _, npc in ipairs(b.npcs or {}) do
            for id in pairs(s.drops[npc] or {}) do
                if not listed[id] then
                    listed[id] = true
                    local r = DB.ReadItem(id, b, role, quests)
                    r.notListed = true
                    rows[#rows + 1] = r
                end
            end
        end
        DB.SortLoot(rows)
        for _, r in ipairs(rows) do
            out.items = out.items + 1
            if not r.loaded then out.loading = out.loading + 1 end
        end
        out.bosses[#out.bosses + 1] = { name = bname, source = source, place = o.place, i = o.i, rows = rows }
    end
    return out
end

-- Pure: the list's lines, top to bottom: { kind = "head"|"boss"|"item"|"none", text, ... }.
function DB.Lines(built, dungeon)
    local out = {}
    if not built then
        out[#out + 1] = { kind = "none", text = string.format("Flow has no list of %s's bosses.", tostring(dungeon or "this dungeon")) }
        return out
    end
    local met = 0
    for _, b in ipairs(built.bosses) do if b.place then met = met + 1 end end
    out[#out + 1] = { kind = "head", text = met == 0 and "Bosses, as the loot list has them (Flow learns the order as you beat them):"
        or string.format("Bosses, in the order you beat them (%d of %d learned):", met, #built.bosses) }
    for n, b in ipairs(built.bosses) do
        if met > 0 and n == met + 1 then out[#out + 1] = { kind = "head", text = "Not beaten yet:" } end
        out[#out + 1] = { kind = "boss", text = string.format("%d. %s", n, b.name or "A boss Flow can't name yet"), boss = b }
        if #b.rows == 0 then out[#out + 1] = { kind = "none", text = "  drops nothing Flow knows of" } end
        for _, r in ipairs(b.rows) do out[#out + 1] = { kind = "item", row = r } end
    end
    return out
end

local function roleLabel()
    local role = ns.LevelingRole and ns:LevelingRole() or "dps"
    return ns.RoleName and ns:RoleName(role) or role
end

local function line(f, i)
    f.bossRows = f.bossRows or {}
    local r = f.bossRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f.bossList)
    r:SetHeight(DB.ROW_H)
    r:SetPoint("TOPLEFT", 0, -(i - 1) * DB.ROW_H)
    r:SetPoint("RIGHT", f.bossList, "RIGHT", 0, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(DB.ICON, DB.ICON)
    r.icon:SetPoint("LEFT", 2, 0)
    r.note = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.note:SetPoint("RIGHT", -2, 0)
    r.note:SetJustifyH("RIGHT")
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
    r.text:SetPoint("RIGHT", r.note, "LEFT", -4, 0)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    r.badge = ns.SpecBadge and ns:SpecBadge(r, 8) or nil
    if r.badge then r.badge:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 3, 0) end
    r:SetScript("OnEnter", function(self) DB.Tip(self) end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self)
        -- (Shift-click: the item's link in the chat box, the way the game's own lists do it.)
        if self.item and self.item.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.item.link)
        end
    end)
    f.bossRows[i] = r
    return r
end

-- A row's tooltip: the game's own for an item, with Flow's lines under it.
function DB.Tip(row)
    local tip = ns.Tip(row, "ANCHOR_RIGHT")
    if row.item then
        local ok = pcall(tip.SetHyperlink, tip, row.item.link or ("item:" .. row.item.id))
        if not ok then tip:AddLine("item " .. tostring(row.item.id)) end
        for _, l in ipairs(DB.TipLines(row.item, roleLabel())) do tip:AddLine(l, 0.4, 0.8, 1, true) end
    elseif row.boss then
        local b = row.boss
        tip:AddLine(b.name or "A boss Flow can't name yet")
        if b.place then tip:AddLine("You've beaten it, on average as boss number " .. string.format("%.1f", b.place) .. " of a run.", 1, 1, 1, true)
        else tip:AddLine("Not beaten yet: Flow learns where it comes in a run when you beat it.", 1, 1, 1, true) end
        if b.source == "questie" then tip:AddLine("Its name is from Questie; the game will say it when you meet it.", 0.7, 0.7, 0.7, true) end
        if not b.name then tip:AddLine("Target it once and Flow learns its name.", 0.7, 0.7, 0.7, true) end
    else
        tip:AddLine(row.text:GetText() or "")
    end
    tip:Show()
    return tip
end

-- Draws the list for a dungeon at the window's right. -> the lines drawn
function DB.Draw(f, name)
    if not (f and f.bossList) then return {} end
    local okB, built = pcall(DB.Build, name)
    if not okB then
        ns:Log("dungeon", "bosses: couldn't list " .. tostring(name) .. ": " .. tostring(built))
        built = nil
    end
    DB.last = { name = name, built = built }
    local lines = DB.Lines(built, name)
    for i, l in ipairs(lines) do
        local r = line(f, i)
        r.item, r.boss = nil, nil
        r.icon:SetTexCoord(0, 1, 0, 1)
        r.note:SetText("")
        if r.badge then r.badge:Hide() end
        if l.kind == "item" then
            local it = l.row
            r.item = it
            r.icon:SetTexture(A.ItemIcon(it.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.icon:Show()
            local hex = QUALITY[it.quality or 1] or "ffffff"
            r.text:SetText(it.loaded and ("|cff" .. hex .. it.name .. "|r") or "|cff888888Loading...|r")
            r.note:SetText(DB.RowNote(it))
            if r.badge and it.diffs then r.badge:Set(it.diffs) end
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 4 + ((r.badge and r.badge:IsShown()) and 32 or 0), 0)
        elseif l.kind == "boss" then
            r.boss = l.boss
            r.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
            r.icon:Show()
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
            r.text:SetText("|cffffd200" .. l.text .. "|r")
        else
            r.icon:Hide()
            r.text:SetPoint("LEFT", r, "LEFT", 2, 0)
            r.text:SetText("|cffaaaaaa" .. l.text .. "|r")
        end
        r:Show()
    end
    for i = #lines + 1, #(f.bossRows or {}) do f.bossRows[i]:Hide() end
    f.bossList:SetHeight(math.max(1, #lines * DB.ROW_H))
    f.bossDungeon = name
    DB.waiting = built and built.loading > 0 or false
    return lines
end

-- Something changed (an item arrived, a boss was beaten): the list drawn again, once, a moment later.
local pending = false
function DB.Changed()
    if pending or not (C_Timer and C_Timer.After) then return end
    local f = DM._Frame and DM._Frame()
    if not (f and f:IsShown() and f.bossDungeon) then return end
    pending = true
    C_Timer.After(DB.REDRAW, function()
        pending = false
        local fr = DM._Frame and DM._Frame()
        if fr and fr:IsShown() and fr.bossDungeon then pcall(DB.Draw, fr, fr.bossDungeon) end
    end)
end
ns:On("GET_ITEM_INFO_RECEIVED", function() if DB.waiting then DB.Changed() end end)

-- Flow Dungeon Map's window calls this when it draws a dungeon (DungeonMap.lua).
function DM.DrawBosses(f, name) return DB.Draw(f, name) end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function DM.BossLines()
    local data = ns.BossLootData
    local out = {}
    local insts, bosses, items, withE = 0, 0, 0, 0
    for _, inst in ipairs(data and data.instances or {}) do
        insts = insts + 1
        for _, b in ipairs(inst.bosses or {}) do
            bosses = bosses + 1
            items = items + #(b.items or {})
            if b.e then withE = withE + 1 end
        end
    end
    -- (Whether this client's Dungeon Journal knows these bosses at all: asked of each one it could.)
    local journal = 0
    if EJ_GetEncounterInfo then
        for _, inst in ipairs(data and data.instances or {}) do
            for _, b in ipairs(inst.bosses or {}) do if DB.JournalBoss(b.e) then journal = journal + 1 end end
        end
    end
    local s = store()
    local names, drops, ordered = 0, 0, 0
    for _ in pairs(s.names) do names = names + 1 end
    for _ in pairs(s.drops) do drops = drops + 1 end
    for _ in pairs(s.order) do ordered = ordered + 1 end
    out[#out + 1] = string.format("  bosses and loot (DungeonBosses.lua): %d dungeons and raids, %d bosses, %d drops listed; the game's Dungeon Journal named %s",
        insts, bosses, items, EJ_GetEncounterInfo and string.format("%d of the %d it could", journal, withE) or "none (no journal on this client)")
    local met = {}
    for n, id in pairs(s.inst) do met[#met + 1] = n .. " " .. tostring(id) end
    table.sort(met)
    out[#out + 1] = string.format("  learned in game: %d boss name(s), the order in %d dungeon(s), drops off %d boss(es); dungeons matched where you met a boss: %s",
        names, ordered, drops, #met > 0 and table.concat(met, ", ") or "-")
    local cur = runNow().cur
    if cur and cur.name then
        out[#out + 1] = string.format("  your run: %s, %d boss(es) beaten, last %s", cur.name, #(cur.kills or {}), date("%d %b %H:%M", cur.at or 0))
    end
    local last = DB.last
    if last then
        local b = last.built
        out[#out + 1] = b and string.format("  last listed: %s (instance %d, found by %s): %d bosses (names: game %d, journal %d, Questie %d, none %d), %d drops, %d still loading",
                tostring(last.name), b.inst.id, tostring(b.how), #b.bosses, b.names.game, b.names.journal, b.names.questie, b.names.none, b.items, b.loading)
            or string.format("  last listed: %s: Flow has no boss list for it", tostring(last.name))
    end
    return out
end

ns:Register("help", "dungeonbosses", { order = 53, title = "Flow Dungeon Map's bosses and loot", lines = {
    "Right of the map: the dungeon's bosses, each with what it drops. The spec marks say better or worse than what each spec wears; Quest, that a quest of yours needs it; and how many you carry.",
    "The game doesn't say where bosses stand, so they're listed, not on the picture. The order is the one you beat them in, learned each run; until then, the loot list's.",
    "Point at a drop for the game's tooltip; shift-click it to link it in chat.",
} })
