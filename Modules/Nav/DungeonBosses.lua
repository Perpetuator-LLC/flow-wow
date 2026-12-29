-------------------------------------------------------------------------------
-- Flow - Nav/DungeonBosses.lua
-- Flow Dungeon Map's boss list: each boss of the dungeon, in the order you meet them, and what it drops
-- (0.35.819).
--
-- "What will it take for us to add the bosses to Flow Dungeon Map, and then show the loot tables for each
-- of those bosses?" Since the map shows the game's own picture (0.35.793) it showed no boss at all: the plan
-- (DungeonPlan.lua) listed them only where there was no picture. And the game says nothing of where a boss
-- stands: inside a dungeon it gives no position (0 of 17229 looks) and add-ons get no combat log on this
-- client. So the bosses are a list beside the picture (since 26.53.47 their spots are marked on it too, from other data: DungeonSpots.lua):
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
--
-- (0.35.874) "Organise the gear like tables ... is it an upgrade for Feral Cat, Feral Bear, Restoration ...
-- drop chances ... boss notes." Each boss is a small table now: its name, Flow's note under it
-- (BossNotes.lua: copy it, say it in party or raid chat, right-click to edit), then its drops indented
-- under a header, in columns: the item, its slot or type, how often it dropped (opt-in, below) and how
-- much better it is for the specs ticked at the top ("For: ..."; a tick box for each of your class's specs since
-- 0.35.962, any number ticked and one at least, a drop counting when it's better for any of them, the column
-- saying for which; starting at the spec you level as and those whose sets you keep; kept per character in ns.db.bossView.roles). "Upgrades only" hides
-- the rest. Drop chances: the game doesn't give them and Flow ships none, so they're learned from the
-- corpses you loot (ns.db.dungeonBosses.loots, per boss): "-" with none, "2 of 5" until DB.DROP_MIN
-- looted, then a share. Off by default and marked not tested (Flow Settings, Loot and selling).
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
DB.DROP_MIN = 10         -- corpses looted before a drop shows as a share ("40%") and not a count ("2 of 5")
DB.INDENT = 16           -- the drops' indent under their boss
DB.COL_SLOT, DB.COL_DROP, DB.COL_UP = 96, 44, 60   -- the columns' widths at the right of a drop
DB.COL_UP_SEVERAL = 124   -- ... with more than one spec ticked: a number each

ns:OnLoad(function(saved)
    saved.dungeonBosses = saved.dungeonBosses or {}
    saved.bossRun = saved.bossRun or {}
    saved.bossView = saved.bossView or {}
end)
ns:PerCharacter("bossRun")   -- the run you're in is yours; what was learned of the bosses is the account's
ns:PerCharacter("bossView")  -- the spec the drops are judged for, and "Upgrades only": this character's

local function store()
    local s = ns.db.dungeonBosses
    if type(s) ~= "table" then s = {}; ns.db.dungeonBosses = s end
    s.names, s.order, s.inst, s.drops = s.names or {}, s.order or {}, s.inst or {}, s.drops or {}
    s.loots = s.loots or {}
    return s
end
local function view() ns.db.bossView = ns.db.bossView or {}; return ns.db.bossView end
DB.View = view
DB.Store = store
local function runNow() ns.db.bossRun = ns.db.bossRun or {}; return ns.db.bossRun end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

local plain = ns.dungeons.Plain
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
-- many you carry; role: the spec the drops are judged for ("any": the best of them); seen: dropped for
-- you, off this boss. info.slot: its slot or type (DB.SlotText).
function DB.LootRow(id, info, cmp, quest, have, role, seen)
    info = info or {}
    local row = { id = id, name = info.name, quality = info.quality, loaded = info.name ~= nil, seen = seen, slot = info.slot }
    if cmp and cmp.canUse and cmp.diffs then
        row.diffs = cmp.diffs
        row.gain, row.gainRole = DB.GainFor(cmp.diffs, role or "dps")
        row.gains = DB.Gains(cmp.diffs, role or "dps")   -- (0.35.962) every spec judged for that it's better for
    end
    -- (For Flow Boss Drops: whether your class can ever use it, and its score for every role. A weapon
    -- you only need to train for is usable. Nil usable = not gear, or not loaded yet: not judged.)
    if cmp then
        row.usable = cmp.canUse == true or cmp.needsTraining == true
        row.roleDiffs = cmp.diffs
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
function DB.TipLines(r, roleLabel, nameOf)
    local out = {}
    if r.gains and #r.gains > 1 then
        -- (0.35.962) Better for more than one of the specs ticked: each with its own number.
        out[#out + 1] = "Flow: better than what you wear, " .. DB.GainWords(r.gains, nameOf or function(role) return ns.RoleName and ns:RoleName(role) or role end, true)
    elseif r.gain then
        local who = roleLabel
        if r.gainRole and (nameOf or ns.RoleName) and type(roleLabel) ~= "string" then
            who = nameOf and nameOf(r.gainRole) or ns:RoleName(r.gainRole)
        end
        out[#out + 1] = string.format("Flow: better than what you wear, +%.1f for %s", r.gain, who or "your spec")
    end
    if r.quest then out[#out + 1] = r.inLog and ("Flow: for your quest " .. r.quest) or ("Flow: for " .. r.quest .. ", a quest you can take soon") end
    if r.have then out[#out + 1] = string.format("Flow: you carry %d", r.have) end
    if r.seen then out[#out + 1] = string.format("Flow: this boss has dropped it for you %d time%s", r.seen, r.seen == 1 and "" or "s") end
    if r.notListed then out[#out + 1] = "Flow: not in Flow's loot list for this boss: the game dropped it anyway" end
    if r.dropWords then out[#out + 1] = "Flow: " .. r.dropWords end
    return out
end

-- Pure: how much better an item is for a role (a score difference that counts as better, else nil), and
-- for which role. role "any": the best of the three.
-- (0.35.962) role may be a set of the specs ticked ({ dps = true, heal = true }): the best of those, so a
-- drop is an upgrade when it's one for any ticked spec.
DB.ROLES = { "dps", "tank", "heal" }
function DB.RoleList(role)
    if type(role) == "table" then
        local out = {}
        for _, r in ipairs(DB.ROLES) do if role[r] then out[#out + 1] = r end end
        return out
    end
    if role == "any" then return { "dps", "tank", "heal" } end
    return { role }
end
-- Pure: every spec judged for that an item is better for, the biggest gain first: { { role, gain } }.
function DB.Gains(diffs, role)
    local out = {}
    if type(diffs) ~= "table" then return out end
    for i, r in ipairs(DB.RoleList(role)) do
        local d = diffs[r]
        if d and ns.SpecTrend(d) == "up" then out[#out + 1] = { role = r, gain = d, n = i } end
    end
    table.sort(out, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.n < b.n end)
    return out
end
-- Pure: "+12.0 Feral (Cat), +4.0 Restoration" (long: "+12.0 for Feral (Cat), ..."). nameOf(role) -> its name.
function DB.GainWords(gains, nameOf, long)
    local bits = {}
    for _, g in ipairs(gains or {}) do
        bits[#bits + 1] = string.format(long and "+%.1f for %s" or "+%.1f %s", g.gain, tostring(nameOf and nameOf(g.role) or g.role))
    end
    return table.concat(bits, ", ")
end
function DB.GainFor(diffs, role)
    if type(diffs) ~= "table" then return nil end
    if type(role) == "table" then
        local list = DB.RoleList(role)
        if #list == 1 then role = list[1] else
            local g = DB.Gains(diffs, role)[1]
            if g then return g.gain, g.role end
            return nil
        end
    end
    if role == "any" then
        local best, at
        for _, r in ipairs({ "dps", "tank", "heal" }) do
            local d = diffs[r]
            if d and ns.SpecTrend(d) == "up" and (not best or d > best) then best, at = d, r end
        end
        return best, at
    end
    local d = diffs[role]
    if d and ns.SpecTrend(d) == "up" then return d, role end
    return nil
end

-- Pure: the upgrade column's words (ns.ChangeText): "+4.2" (green) better, "-1.3" (red) worse, "0" (yellow) about the same,
-- "" for what isn't gear for you. role "any": the best spec's, with its icon (icon(role) -> text).
function DB.UpText(row, role, icon, nameOf)
    local d = row and row.diffs
    if not d then return "" end
    local val, at
    -- (0.35.962) More than one spec ticked: every one it's better for, each with its icon (or its name:
    -- "+12.0 Cat, +4.0 Restoration"); better for none of them, the nearest, as for "any".
    local several = false
    if type(role) == "table" then
        local list = DB.RoleList(role)
        if #list == 1 then role = list[1] else several = true end
    end
    if several then
        local gains = row.gains or DB.Gains(d, role)
        if #gains > 0 then
            local bits = {}
            for _, g in ipairs(gains) do
                bits[#bits + 1] = (icon and ((icon(g.role) or "") .. " ") or "") .. ns.ChangeText(g.gain, 1)
                    .. ((nameOf and not icon) and (" " .. tostring(nameOf(g.role))) or "")
            end
            return table.concat(bits, (nameOf and not icon) and ", " or " ")
        end
        for _, r in ipairs(DB.RoleList(role)) do
            if d[r] and (not val or d[r] > val) then val, at = d[r], r end
        end
        role = "any"
    elseif role == "any" then
        val, at = row.gain, row.gainRole
        if not val then
            for _, r in ipairs({ "dps", "tank", "heal" }) do
                if d[r] and (not val or d[r] > val) then val, at = d[r], r end
            end
        end
    else
        val, at = d[role], role
    end
    if not val then return "" end
    local text = ns.ChangeText(val, 1)
    if role == "any" and at and icon then text = (icon(at) or "") .. " " .. text end
    return text
end

-- Pure: the drop column. drops: times it dropped off the corpses you looted; loots: how many you looted.
-- -> the words, and a sentence for the tooltip (nil with none). Never a share made up from too few.
function DB.DropText(drops, loots, min)
    min = min or DB.DROP_MIN
    loots, drops = tonumber(loots) or 0, tonumber(drops) or 0
    if loots <= 0 then return "-", nil end
    local said = string.format("dropped %d of the %d time%s you looted this boss", drops, loots, loots == 1 and "" or "s")
    if loots < min then return string.format("%d of %d", drops, loots), said end
    local pct = drops * 100 / loots
    if drops > 0 and pct < 1 then return "<1%", said end
    return string.format("%d%%", math.floor(pct + 0.5)), said
end

-- Pure: an item's slot or type for its column, from what the game says of it: armour by its kind and slot
-- ("Leather Hands"), a weapon by its kind ("Two-Handed Maces"), gear else by its slot ("Finger"), the rest
-- by its type ("Recipe", "Quest"). slotName(equipLoc) -> the game's word for the slot.
local ARMOUR = { Cloth = true, Leather = true, Mail = true, Plate = true }
function DB.SlotText(equipLoc, itemType, subType, classID, slotName)
    local slot = equipLoc and equipLoc ~= "" and slotName and slotName(equipLoc) or nil
    if classID == 2 and subType and subType ~= "" then return subType end
    if slot then
        if classID == 4 and subType and ARMOUR[subType] then return subType .. " " .. slot end
        return slot
    end
    if classID == 9 then return itemType end          -- (a recipe: "Recipe", whatever the profession)
    if subType and subType ~= "" and subType ~= "Junk" and subType ~= "Other" then return subType end
    return itemType
end

-- Pure: the specs to judge the drops for: your class's, one per role (damage, tank, healer), then any of
-- them. specs: class data's { dps = { name }, ... } (nil: the plain roles); label(role) -> its name.
function DB.Specs(specs, label)
    local out = {}
    for _, role in ipairs({ "dps", "tank", "heal" }) do
        local s = specs and specs[role]
        if s or not specs then out[#out + 1] = { role = role, name = s and s.name or (label and label(role)) or role } end
    end
    out[#out + 1] = { role = "any", name = "Any of your specs" }
    return out
end

-- The spec picked at the top (else the ones that count, K.CountRoles).
-- (0.35.962) "Should allow the user to check boxes for each spec in case they play more than 1": the specs
-- ticked are a set ({ dps = true, heal = true }, ns.db.bossView.roles, this character's), never empty.
-- Pure: the set from what's saved. v: { roles = set, role = the one picked before 0.35.962 ("any": all) };
-- have: the roles this class has a spec for ({ dps = true, ... }; nil: all three); leveling: the role Flow
-- plays you as, ticked when nothing is; or (26.52.123) the specs that count, those whose sets you keep (K.CountRoles).
function DB.RolesFrom(v, have, leveling)
    v = v or {}
    local set, n = {}, 0
    local function tick(r) if (not have or have[r]) and not set[r] then set[r] = true; n = n + 1 end end
    if type(v.roles) == "table" then for _, r in ipairs(DB.ROLES) do if v.roles[r] then set[r] = true; n = n + 1 end end end
    if n == 0 then
        if v.role == "any" then for _, r in ipairs(DB.ROLES) do tick(r) end
        elseif v.role == "dps" or v.role == "tank" or v.role == "heal" then tick(v.role) end
    end
    if n == 0 then for _, r in ipairs(type(leveling) == "table" and leveling or { leveling or "dps" }) do set[r] = true end end
    return set
end
-- Pure: a tick flipped. The last one stays: at least one spec is judged for. -> the new set, changed?
function DB.Ticked(set, role)
    local out, n = {}, 0
    for _, r in ipairs(DB.ROLES) do if set and set[r] then out[r] = true; n = n + 1 end end
    if out[role] then
        if n <= 1 then return out, false end
        out[role] = nil
    else
        out[role] = true
    end
    return out, true
end
local function classRoles()
    local d = ns.ClassData and ns:ClassData()
    if not (d and d.specs) then return nil end
    local have = {}
    for _, r in ipairs(DB.ROLES) do if d.specs[r] then have[r] = true end end
    return next(have) and have or nil
end
function DB.ViewRoles()
    return DB.RolesFrom(view(), classRoles(), ns.keepSets.CountRoles())
end
-- The spec picked at the top: its role when one is ticked, the set when several are (DB.GainFor, DB.UpText
-- and DB.Build take either).
function DB.ViewRole()
    local set = DB.ViewRoles()
    local list = DB.RoleList(set)
    if #list == 1 then return list[1] end
    return set
end
function DB.ViewName(role)
    role = role or DB.ViewRole()
    if role == "any" then return "any of your specs" end
    if type(role) == "table" then
        local list, names = DB.RoleList(role), {}
        local have = classRoles()
        local all = 0
        for _, r in ipairs(DB.ROLES) do if not have or have[r] then all = all + 1 end end
        if #list > 1 and #list >= all then return "all your specs" end
        for _, r in ipairs(list) do names[#names + 1] = ns.RoleName and ns:RoleName(r) or r end
        return table.concat(names, ", ")
    end
    return ns.RoleName and ns:RoleName(role) or role
end
-- Pure: a spec's name in short, for a line with several: "Feral (Cat)" -> "Cat". nameOf: stands in (tests).
function DB.ShortName(role, nameOf)
    local name = nameOf and nameOf(role) or (ns.RoleName and ns:RoleName(role)) or role
    name = tostring(name)
    return name:match("%(([^)]+)%)") or name
end
-- The one spec's name for a tooltip's "for ...", or nil when several are ticked (the line names each).
function DB.TipName()
    local role = DB.ViewRole()
    if type(role) == "table" then return nil end
    return DB.ViewName(role)
end
function DB.DropsOn()
    return ns.db and ns.db.settings and ns.db.settings.bossDropChance == true or false
end

-------------------------------------------------------------------------------
-- What the game says
-------------------------------------------------------------------------------
local index
local function bossIndex()
    index = index or DB.Index(ns.BossLootData)
    return index
end
-- The boss a creature number is, in any dungeon: its entry in the data, or nil.
function DB.BossOf(npc)
    local hit = npc and bossIndex()[npc]
    return hit and hit.boss or nil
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
        -- (26.52.74: a wing by its own name, "Scarlet Monastery Library": its dungeon's.)
        if not areas and ns.dungeonWings then
            local okW, base = pcall(ns.dungeonWings.Split, name)
            if okW and base and base ~= name then return DB.InstanceOf(base) end
        end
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
    ns.dungeonLeft.Killed(npc)   -- (26.52.120: this visit's own list, whatever this run's has already)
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
            -- (0.35.874) Each corpse looted counts, for the drop chances: what it dropped over how often.
            s.loots[npc] = (s.loots[npc] or 0) + 1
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
local function slotName(loc) local s = _G[loc]; return type(s) == "string" and s ~= "" and s or nil end

function DB.ReadItem(id, boss, role, quests)
    local name, link, quality, _, _, itemType, subType, _, equipLoc, _, _, classID = A.ItemInfo(id)
    name, link, quality = A.Safe(name), A.Safe(link), A.Safe(quality)
    if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local cmp
    if link and ns.gear and ns.gear.Compare then
        local ok, c = pcall(ns.gear.Compare, ns.gear, link)
        cmp = ok and c or nil
    end
    local seen, looted = nil, 0
    for _, npc in ipairs(boss.npcs or {}) do
        local d = store().drops[npc]
        if d and d[id] then seen = (seen or 0) + d[id] end
        looted = looted + (store().loots[npc] or 0)
    end
    local slot = name and DB.SlotText(A.Safe(equipLoc), A.Safe(itemType), A.Safe(subType), A.Safe(classID), slotName) or nil
    local row = DB.LootRow(id, { name = name, quality = quality, slot = slot }, cmp, quests and quests[id], A.Count and A.Count(id) or 0, role, seen)
    row.link = link
    row.drop, row.dropWords = DB.DropText(seen, looted)
    if not DB.DropsOn() then row.dropWords = nil end
    return row
end

-- One boss of the list, its drops read from the game now. o: DB.Ordered's; quests: the items your quests need.
local function readBoss(o, bname, source, role, quests)
    local b, s = o.boss, store()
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
    local entry = { name = bname, source = source, place = o.place, i = o.i, rows = rows, boss = b }
    if ns.bossNotes then
        local okN, text, nsrc, why = pcall(ns.bossNotes.For, b, bname)
        if okN then entry.note, entry.noteSource, entry.noteWhy = text, nsrc, why end
    end
    return entry
end
local function nameNow(b) return DB.NameOf(b, { learned = store().names, journal = DB.JournalBoss, questie = questieName }) end

-- A dungeon's bosses and their names only, no drops read: { bosses = { { name, boss } } }, or nil (no boss list for it).
function DB.Names(name)
    local inst = DB.InstanceOf(name)
    if not inst then return nil end
    local out = { bosses = {} }
    for _, b in ipairs(inst.bosses or {}) do out.bosses[#out.bosses + 1] = { name = nameNow(b), boss = b } end
    return out
end

-- Everything the list shows for a dungeon. role: the spec the drops are judged for (default: the one picked
-- at the top). -> { inst, how, role, bosses = { { name, source, place, i, rows, boss, note, noteSource,
--   noteWhy } }, items, loading, names = { game, journal, questie, none } } or nil (no boss list for it)
-- want(boss, name) (26.52.28, optional): only the bosses it says yes to are in it, so Flow Boss Drops reads one boss's
-- drops as a fight starts and not the whole dungeon's.
function DB.Build(name, role, want)
    local inst, how = DB.InstanceOf(name)
    if not inst then return nil end
    role = role or DB.ViewRole()
    local quests
    if ns.quests and ns.quests.QuestItems then
        local ok, q = pcall(ns.quests.QuestItems, ns.quests)
        quests = ok and q or nil
    end
    local out = { inst = inst, how = how, role = role, bosses = {}, items = 0, loading = 0, names = { game = 0, journal = 0, questie = 0, none = 0 } }
    for _, o in ipairs(DB.Ordered(inst, store().order[inst.id])) do
        local bname, source = nameNow(o.boss)
        if not want or want(o.boss, bname) then
            out.names[source or "none"] = out.names[source or "none"] + 1
            local entry = readBoss(o, bname, source, role, quests)
            for _, r in ipairs(entry.rows) do
                out.items = out.items + 1
                if not r.loaded then out.loading = out.loading + 1 end
            end
            out.bosses[#out.bosses + 1] = entry
        end
    end
    local okW, err = pcall(DB.ByWing, out, name)
    if not okW then ns:Log("dungeon", "bosses by wing: " .. tostring(err)) end
    return out
end
-- (26.52.74) A dungeon in wings: each boss's wing (entry.wing), the bosses wing by wing in the wings' own order, those of
-- no wing Flow knows last. built.wings: the wings' names. wingOf(npcs), names: stand in (tests).
function DB.ByWing(built, name, wingOf, names)
    if not wingOf then
        local DG = ns.dungeonWings
        local base, key = DG.Split(name)
        local list = base and ns.dungeons.WingNames(key)
        if not list then return built end
        names = {}
        for i, w in ipairs(list) do names[i] = w.name end
        wingOf = function(npcs) return DG.WingOfAny(key, npcs) end
    end
    local at, rank = {}, {}
    for i, w in ipairs(names) do at[w] = i end
    for i, b in ipairs(built.bosses) do
        b.wing = wingOf(b.boss and b.boss.npcs)
        rank[b] = (at[b.wing or ""] or 99) * 1000 + i
    end
    table.sort(built.bosses, function(a, b) return rank[a] < rank[b] end)
    built.wings = names
    return built
end

-- Pure: the list's lines, top to bottom: { kind = "head"|"boss"|"note"|"cols"|"item"|"none", text, ... }.
-- opts (optional): upOnly = only the drops better for the spec; spec = its name (for "nothing better for").
-- Each boss: its name, its note, then a header and its drops (indented under it).
function DB.Lines(built, dungeon, opts)
    opts = opts or {}
    local out = {}
    if not built then
        out[#out + 1] = { kind = "none", text = string.format("Flow has no list of %s's bosses.", tostring(dungeon or "this dungeon")) }
        return out
    end
    local met = 0
    for _, b in ipairs(built.bosses) do if b.place then met = met + 1 end end
    out[#out + 1] = { kind = "head", text = built.wings and string.format("Bosses, wing by wing (you've beaten %d of %d):", met, #built.bosses)
        or met == 0 and "Bosses, as the loot list has them (Flow learns the order as you beat them):"
        or string.format("Bosses, in the order you beat them (%d of %d learned):", met, #built.bosses) }
    for n, b in ipairs(built.bosses) do
        local before = n > 1 and built.bosses[n - 1].wing
        if built.wings then
            if n == 1 or b.wing ~= before then out[#out + 1] = { kind = "wing", text = b.wing or "Wing not known", wing = b.wing } end
        elseif met > 0 and n == met + 1 then out[#out + 1] = { kind = "head", text = "Not beaten yet:" } end
        out[#out + 1] = { kind = "boss", text = string.format("%d. %s", n, b.name or "A boss Flow can't name yet"), boss = b }
        if b.note then out[#out + 1] = { kind = "note", text = b.note, boss = b, yours = b.noteSource == "yours" } end
        local shown = {}
        for _, r in ipairs(b.rows) do
            if not opts.upOnly or r.gain then shown[#shown + 1] = r end
        end
        if #b.rows == 0 then out[#out + 1] = { kind = "none", text = "drops nothing Flow knows of" }
        elseif #shown == 0 then out[#out + 1] = { kind = "none", text = "nothing better for " .. tostring(opts.spec or "your spec"), hidden = #b.rows }
        else
            out[#out + 1] = { kind = "cols" }
            for _, r in ipairs(shown) do out[#out + 1] = { kind = "item", row = r } end
        end
    end
    return out
end

-- Pure: each kind of line's height (a note's and a heading's follow their words, measured when drawn).
DB.LINE_H = { boss = 22, cols = 14, item = 18, none = 16, head = 18, note = 16, wing = 22 }

local function roleLabel() return DB.ViewName() end
local function tipName() return DB.TipName() end

local function roleIcon(role) return ns.RoleIcon and ns:RoleIcon(role, 12) or role end

-- A column's words in a line.
local function col(r, w, justify)
    local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetWidth(w)
    fs:SetJustifyH(justify)
    fs:SetWordWrap(false)
    return fs
end

local function smallButton(r, text, w)
    local b = CreateFrame("Button", nil, r, "UIPanelButtonTemplate")
    b:SetSize(w, 18)
    b:SetText(text)
    if b.GetFontString and b:GetFontString() then b:GetFontString():SetFontObject("GameFontNormalSmall") end
    b:Hide()
    return b
end

local function line(f, i)
    f.bossRows = f.bossRows or {}
    local r = f.bossRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f.bossList)
    r:SetHeight(DB.ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:Hide()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(DB.ICON, DB.ICON)
    r.up = col(r, DB.COL_UP, "RIGHT")
    r.up:SetPoint("RIGHT", -2, 0)
    r.drop = col(r, DB.COL_DROP, "RIGHT")
    r.drop:SetPoint("RIGHT", r.up, "LEFT", -4, 0)
    r.slot = col(r, DB.COL_SLOT, "LEFT")
    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.text:SetJustifyH("LEFT")
    -- (The boss's buttons: its note copied, or said in your group's chat.)
    r.send = smallButton(r, "Party", 48)
    r.send:SetPoint("RIGHT", -2, 0)
    r.copy = smallButton(r, "Copy", 46)
    r.copy:SetPoint("RIGHT", r.send, "LEFT", -4, 0)
    r.copy:SetScript("OnClick", function(self) DB.CopyNote(self:GetParent()) end)
    r.send:SetScript("OnClick", function(self) DB.SendNote(self:GetParent()) end)
    r.copy:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        ns.TipLines(GameTooltip, { "Copy the note", "Opens it in a box with the words selected: press Ctrl+C." })
        GameTooltip:Show()
    end)
    r.send:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        local ch = ns.bossNotes and ns.bossNotes.ChannelNow()
        ns.TipLines(GameTooltip, ch and { "Say the note in " .. (ch == "RAID" and "raid" or "party") .. " chat", "Only when you click: Flow never says it by itself." }
            or { "Say the note in party chat", "You're not in a group: join a party or raid to say it." })
        GameTooltip:Show()
    end)
    r.copy:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r.send:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (26.52.74: pointing at a boss or one of its drops turns the picture to its floor; a click keeps it there.)
    r:SetScript("OnEnter", function(self) DB.Tip(self); ns.dungeonPoint.Enter(self, ns.dungeonPoint.OfBoss(self)) end)
    r:SetScript("OnLeave", function(self) GameTooltip:Hide(); ns.dungeonPoint.Leave(self) end)
    r:SetScript("OnClick", function(self, button)
        if button ~= "RightButton" and not self.isNote and not (IsModifiedClick and IsModifiedClick("CHATLINK")) then
            ns.dungeonPoint.Keep(ns.dungeonPoint.OfBoss(self))
        end
        -- (Right-click a boss or its note: copy, say, edit. Left-click a note: copy it.)
        if self.boss and ns.bossNotes and (button == "RightButton" or self.isNote) then
            if button == "RightButton" then ns.bossNotes.OpenMenu(f, self.boss) else DB.CopyNote(self) end
            return
        end
        -- (Shift-click: the item's link in the chat box, the way the game's own lists do it.)
        if self.item and self.item.link and IsModifiedClick and IsModifiedClick("CHATLINK") and ChatEdit_InsertLink then
            ChatEdit_InsertLink(self.item.link)
        end
    end)
    ns.priceChart.AltClick(r, function(self) return self.item and self.item.id end)   -- (26.52.68)
    f.bossRows[i] = r
    return r
end

-- The note of a line's boss, copied or said.
function DB.CopyNote(r)
    local f = DM._Frame and DM._Frame()
    if not (r and r.boss and r.boss.note and ns.bossNotes and f) then return nil end
    return ns.bossNotes.OpenCopy(f, r.boss)
end
function DB.SendNote(r)
    if not (r and r.boss and r.boss.note and ns.bossNotes) then return 0 end
    return ns.bossNotes.Send(r.boss.name, r.boss.note)
end

-- A line's tooltip: the game's own for an item, with Flow's lines under it.
function DB.Tip(row)
    local tip = ns.Tip(row, "ANCHOR_RIGHT")
    if row.item then
        local ok = pcall(tip.SetHyperlink, tip, row.item.link or ("item:" .. row.item.id))
        if not ok then tip:AddLine("item " .. tostring(row.item.id)) end
        for _, l in ipairs(DB.TipLines(row.item, tipName())) do tip:AddLine(l, 0.4, 0.8, 1, true) end
    elseif row.isNote and row.boss then
        tip:AddLine(row.boss.name or "Boss")
        ns.TipLine(tip, row.boss.noteSource == "yours" and "Your own note (kept for every character on this account)."
            or "Flow's own short summary, written for Flow: what to know to beat it.", 0.7, 0.7, 0.7)
        ns.TipLine(tip, "Click: copy it. Right-click: say it in your group's chat, or edit it.", 0.4, 0.8, 1)
    elseif row.wing then
        tip:AddLine(row.wing)
        tip:AddLine("Click: its floor on the picture.", 0.4, 0.8, 1, true)
    elseif row.boss then
        local b = row.boss
        tip:AddLine(b.name or "A boss Flow can't name yet")
        local spot = ns.dungeonSpots.BossTip(DM._Frame(), b.boss and b.boss.npcs)
        if b.wing then tip:AddLine("In " .. ns.dungeonWings.Words({ b.wing }) .. "." .. (spot and "" or " Flow knows the wing, not the spot."), 1, 1, 1, true) end
        if spot then tip:AddLine(spot, 1, 1, 1, true) end
        if b.place then tip:AddLine("You've beaten it, on average as boss number " .. string.format("%.1f", b.place) .. " of a run.", 1, 1, 1, true)
        else tip:AddLine("Not beaten yet: Flow learns where it comes in a run when you beat it.", 1, 1, 1, true) end
        if b.source == "questie" then tip:AddLine("Its name is from Questie; the game will say it when you meet it.", 0.7, 0.7, 0.7, true) end
        if not b.name then tip:AddLine("Target it once and Flow learns its name.", 0.7, 0.7, 0.7, true) end
        tip:AddLine(b.note and "Right-click: copy, say or edit its note." or "Right-click: write a note for it.", 0.4, 0.8, 1, true)
    elseif row.isCols then
        local words = { "The drops", "Slot: where it's worn, or what it is." }
        if DB.DropsOn() then words[#words + 1] = "Drop: how often it dropped off the corpses of this boss you looted (\"2 of 5\" until Flow has seen enough)." end
        words[#words + 1] = "Upgrade: how much better than what you wear, for " .. roleLabel() .. " (tick the specs you play at the top)."
        ns.TipLines(tip, words)
    else
        tip:AddLine(row.text:GetText() or "")
    end
    tip:Show()
    return tip
end

local function anchorText(r, left, wrap, width)
    r.text:ClearAllPoints()
    r.text:SetWordWrap(wrap)
    if wrap then
        r.text:SetPoint("TOPLEFT", r, "TOPLEFT", left, -2)
        r.text:SetWidth(width - left - 4)
    else
        r.text:SetWidth(0)
        r.text:SetPoint("LEFT", r, "LEFT", left, 0)
    end
end

-- Draws the list for a dungeon at the window's right. -> the lines drawn
function DB.Draw(f, name)
    if not (f and f.bossList) then return {} end
    pcall(DB.Controls, f)
    local role = DB.ViewRole()
    local okB, built = pcall(DB.Build, name, role)
    local several = type(role) == "table"   -- (0.35.962: a wider Upgrade column, a number a spec)
    if not okB then
        ns:Log("dungeon", "bosses: couldn't list " .. tostring(name) .. ": " .. tostring(built))
        built = nil
    end
    DB.last = { name = name, built = built }
    local lines = DB.Lines(built, name, { upOnly = view().upOnly, spec = DB.ViewName(role) })
    local width = f.bossList:GetWidth()
    local drops = DB.DropsOn()
    local channel = ns.bossNotes and ns.bossNotes.ChannelNow()
    local good = ns.theme.good
    local y, at = 0, nil
    for i, l in ipairs(lines) do
        local r = line(f, i)
        r.item, r.boss, r.isNote, r.isCols, r.wing = nil, nil, nil, nil, nil
        if l.kind == "boss" then at = l.boss elseif l.kind == "wing" or l.kind == "head" then at = nil end
        r.at = at   -- (the boss a line belongs to: its drops too)
        r.icon:SetTexCoord(0, 1, 0, 1)
        r.icon:Hide(); r.bg:Hide()
        r.slot:SetText(""); r.drop:SetText(""); r.up:SetText("")
        r.copy:Hide(); r.send:Hide()
        local h = DB.LINE_H[l.kind] or DB.ROW_H
        if l.kind == "item" then
            local it = l.row
            r.item = it
            r.icon:ClearAllPoints()
            r.icon:SetPoint("LEFT", DB.INDENT, 0)
            r.icon:SetTexture(A.ItemIcon(it.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.icon:Show()
            anchorText(r, DB.INDENT + DB.ICON + 4, false)
            r.slot:ClearAllPoints()
            r.slot:SetPoint("RIGHT", drops and r.drop or r.up, "LEFT", -6, 0)
            r.text:SetPoint("RIGHT", r.slot, "LEFT", -4, 0)
            local hex = QUALITY[it.quality or 1] or "ffffff"
            local note = DB.RowNote(it)
            r.text:SetText((it.loaded and ("|cff" .. hex .. it.name .. "|r") or "|cff888888Loading...|r") .. (note ~= "" and ("  " .. note) or ""))
            r.slot:SetText(it.slot and ("|cffbbbbbb" .. it.slot .. "|r") or "")
            if drops then r.drop:SetText("|cffcccccc" .. tostring(it.drop or "-") .. "|r") end
            r.up:SetWidth(several and DB.COL_UP_SEVERAL or DB.COL_UP)
            r.up:SetText(DB.UpText(it, role, roleIcon))
            -- (An upgrade for the spec picked: the line lit faintly green.)
            if it.gain then r.bg:SetColorTexture(good[1], good[2], good[3], 0.10); r.bg:Show() end
        elseif l.kind == "boss" then
            r.boss = l.boss
            r.icon:ClearAllPoints()
            r.icon:SetPoint("LEFT", 2, 0)
            r.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
            r.icon:Show()
            anchorText(r, DB.ICON + 6, false)
            r.text:SetText("|cffffd200" .. l.text .. "|r")
            if l.boss.note then
                r.copy:Show(); r.send:Show()
                r.send:SetText(channel == "RAID" and "Raid" or "Party")
                if channel then r.send:Enable() else r.send:Disable() end
                r.text:SetPoint("RIGHT", r.copy, "LEFT", -4, 0)
            else
                r.text:SetPoint("RIGHT", r, "RIGHT", -2, 0)
            end
            r.bg:SetColorTexture(1, 1, 1, 0.04); r.bg:Show()
        elseif l.kind == "note" then
            r.boss, r.isNote = l.boss, true
            anchorText(r, DB.INDENT, true, width)
            r.text:SetText("|cffd9cfb0" .. l.text .. "|r" .. (l.yours and "  |cff888888(your words)|r" or ""))
            h = math.max(h, math.ceil((r.text:GetStringHeight() or 12) + 6))
        elseif l.kind == "cols" then
            r.isCols = true
            r.up:SetWidth(several and DB.COL_UP_SEVERAL or DB.COL_UP)
            anchorText(r, DB.INDENT + DB.ICON + 4, false)
            r.slot:ClearAllPoints()
            r.slot:SetPoint("RIGHT", drops and r.drop or r.up, "LEFT", -6, 0)
            r.text:SetPoint("RIGHT", r.slot, "LEFT", -4, 0)
            r.text:SetText("|cff888888Item|r")
            r.slot:SetText("|cff888888Slot|r")
            if drops then r.drop:SetText("|cff888888Drop|r") end
            r.up:SetText("|cff888888Upgrade|r")
        elseif l.kind == "wing" then
            r.wing = l.wing
            anchorText(r, 4, false)
            r.text:SetPoint("RIGHT", r, "RIGHT", -2, 0)
            r.text:SetText("|cffff9040" .. l.text .. "|r")
            r.bg:SetColorTexture(1, 0.55, 0.15, l.wing ~= nil and l.wing == f.wing and 0.22 or 0.08); r.bg:Show()
        elseif l.kind == "head" then
            anchorText(r, 2, true, width)
            r.text:SetText("|cffaaaaaa" .. l.text .. "|r")
            h = math.max(h, math.ceil((r.text:GetStringHeight() or 12) + 6))
        else
            anchorText(r, DB.INDENT, false)
            r.text:SetPoint("RIGHT", r, "RIGHT", -2, 0)
            r.text:SetText("|cffaaaaaa" .. tostring(l.text) .. "|r")
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", f.bossList, "TOPLEFT", 0, -y)
        r:SetPoint("RIGHT", f.bossList, "RIGHT", 0, 0)
        r:SetHeight(h)
        r.lineKind = l.kind
        y = y + h
        r:Show()
    end
    for i = #lines + 1, #(f.bossRows or {}) do f.bossRows[i]:Hide() end
    f.bossList:SetHeight(math.max(1, y))
    f.bossDungeon = name
    DB.waiting = built and built.loading > 0 or false
    -- (0.35.928) The quest Flow Dungeon Map is on: its boss and drop lit again (DungeonFocus.lua).
    if DM.LightBosses then pcall(DM.LightBosses, f, false) end
    -- (26.53.47) The skulls on the picture have this list's numbers.
    ns.dungeonSpots.Redraw(f)
    return lines
end

-------------------------------------------------------------------------------
-- The bar over the list: which spec the drops are judged for, and "Upgrades only"
-------------------------------------------------------------------------------
-- Pure: the "For:" menu (0.35.962: a tick box a spec, any number ticked, one at least). specs: DB.Specs;
-- current: the set ticked (or one role); toggle(role) is called by a click and the menu stays open;
-- ticked(role) -> is it ticked now (a row asked again after a click).
DB.SPEC_TIP = "Tick every spec you play. A drop counts as an upgrade when it's better than what you wear for any ticked spec, and the Upgrade column says for which. One always stays ticked."
function DB.SpecItems(specs, current, toggle, ticked)
    local items = { { title = true, text = "Judge the drops for", tipLines = { "Judge the drops for", DB.SPEC_TIP } } }
    local set = type(current) == "table" and current or { [tostring(current)] = true }
    if current == "any" then set = { dps = true, tank = true, heal = true } end
    for _, s in ipairs(specs or {}) do
        if s.role ~= "any" then
            local it = { text = s.name, checked = set[s.role] == true, stay = true, role = s.role,
                tipLines = { s.name, DB.SPEC_TIP }, func = function() toggle(s.role) end }
            if ticked then it.refresh = function(row) row.checked = ticked(s.role) == true end end
            items[#items + 1] = it
        end
    end
    return items
end

-- Judge for this one spec only.
function DB.Pick(role)
    local v = view()
    if role == "any" then v.roles = { dps = true, tank = true, heal = true } else v.roles = { [role] = true } end
    v.role = nil
    DB.Redraw()
end
-- A spec's tick flipped (the last one stays). -> did it change
function DB.Toggle(role)
    local v = view()
    local set, changed = DB.Ticked(DB.ViewRoles(), role)
    v.roles, v.role = set, nil
    if changed then DB.Redraw() end
    return changed
end
function DB.SetUpOnly(on)
    view().upOnly = on and true or nil
    DB.Redraw()
end

function DB.Controls(f)
    if f.bossSpec then
        f.bossSpec:SetText("For: " .. DB.ViewName())
        f.bossUpOnly:SetChecked(view().upOnly == true)
        return
    end
    local spec = CreateFrame("Button", nil, f.mid, "UIPanelButtonTemplate")
    spec:SetSize(220, 20)
    spec:SetPoint("BOTTOMLEFT", f.bossScroll, "TOPLEFT", 0, 4)
    spec:SetScript("OnClick", function()
        if not (ns.menu and ns.menu.Open) then return end
        local d = ns.ClassData and ns:ClassData()
        ns.menu:Open(DB.SpecItems(DB.Specs(d and d.specs, function(r) return ns.ROLE_LABEL[r] end), DB.ViewRoles(), DB.Toggle,
            function(r) return DB.ViewRoles()[r] end), { fightOK = true })
    end)
    spec:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        ns.TipLines(GameTooltip, { "Which specs the drops are judged for", "Starts as the spec you level as and those whose sets you keep. Tick every spec you play: the Upgrade column, the green lines and \"Upgrades only\" count a drop that's better for any of them." })
        GameTooltip:Show()
    end)
    spec:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.bossSpec = spec
    local up = CreateFrame("CheckButton", nil, f.mid, "UICheckButtonTemplate")
    up:SetSize(22, 22)
    up:SetPoint("LEFT", spec, "RIGHT", 10, 0)
    up.label = up:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    up.label:SetPoint("LEFT", up, "RIGHT", 2, 0)
    up.label:SetText("Upgrades only")
    up:SetScript("OnClick", function(self) DB.SetUpOnly(self:GetChecked() and true or false) end)
    up:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        ns.TipLines(GameTooltip, { "Upgrades only", "Only the drops better than what you wear for a spec ticked. Bosses and their notes stay." })
        GameTooltip:Show()
    end)
    up:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.bossUpOnly = up
    spec:SetText("For: " .. DB.ViewName())
    up:SetChecked(view().upOnly == true)
end

-- The list drawn again now (a click), if it's shown.
function DB.Redraw()
    local f = DM._Frame and DM._Frame()
    if f and f:IsShown() and f.bossDungeon then
        local ok, err = pcall(DB.Draw, f, f.bossDungeon)
        if not ok then ns:Log("dungeon", "bosses: " .. tostring(err)) end
        return ok
    end
    return false
end

-- Something changed (an item arrived, a boss was beaten): the list drawn again, once, a moment later.
-- now: at once (a note saved, a click).
local pending = false
function DB.Changed(now)
    if now then return DB.Redraw() end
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
-- (Joining or leaving a group: the Party / Raid buttons lit or greyed.)
ns:On("GROUP_ROSTER_UPDATE", function() DB.Changed() end)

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
        if b then
            -- (0.35.874) The notes: how many bosses had one, and any of Flow's filed under the wrong name.
            local notes, yours, wrong = 0, 0, {}
            for _, x in ipairs(b.bosses) do
                if x.note then notes = notes + 1 end
                if x.noteSource == "yours" then yours = yours + 1 end
                if x.noteWhy == "mismatch" then wrong[#wrong + 1] = tostring(x.name) .. " (" .. tostring(x.boss and x.boss.npcs and x.boss.npcs[1]) .. ")" end
            end
            out[#out + 1] = string.format("  notes: %d of %d bosses (%d your own); judged for %s; upgrades only %s; drop chances %s",
                notes, #b.bosses, yours, DB.ViewName(b.role), view().upOnly and "on" or "off", DB.DropsOn() and "on" or "off")
            if #wrong > 0 then out[#out + 1] = "  TO FIX: Flow's note filed under another boss's name, not shown: " .. table.concat(wrong, ", ") end
        end
    end
    local looted, kinds = 0, 0
    for _, n in pairs(s.loots) do looted = looted + n; kinds = kinds + 1 end
    local flowNotes, edits = 0, 0
    if ns.bossNotes then flowNotes, edits = ns.bossNotes.Counts() end
    out[#out + 1] = string.format("  boss notes: %d of Flow's, %d edited by you; corpses looted for drop chances: %d of %d boss(es)", flowNotes, edits, looted, kinds)
    return out
end

ns:Register("help", "dungeonbosses", { order = 53, title = "Flow Dungeon Map's bosses and loot", lines = {
    "Right of the map: the dungeon's bosses, each with Flow's short note on how to beat it and a table of what it drops: the item, its slot, and how much better it is than what you wear.",
    "\"For:\" at the top ticks the specs the drops are judged for (any number of your class's); \"Upgrades only\" hides what's better for none of them.",
    "Click a note to copy it (Ctrl+C), or press Party / Raid beside the boss to say it in your group's chat. Right-click a boss or its note to edit the note: your words are kept for the account.",
    "Drop chances (Flow Settings, Loot and selling; not tested yet) are learned from the corpses you loot: a count until Flow has seen enough, then a share.",
    "The skulls on the picture have the list's numbers. Point at a boss or one of its drops: a circle shows where it stands (a wide one: about there). Click to keep it. One you've beaten this run is dimmed.",
    "The order is the one you beat them in, learned each run; until then, the loot list's.",
    "Point at a drop for the game's tooltip; shift-click it to link it in chat.",
} })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "gear.loot", label = "Drop chances on Flow Dungeon Map (not tested yet)",
        tip = "A Drop column in each boss's table: how often each item dropped off the corpses of that boss you looted. A count (\"2 of 5\") until Flow has seen "
            .. DB.DROP_MIN .. ", then a share. Learned only from what you loot: never a made-up number. Not tested in game yet, so it's off until you try it.",
        synonyms = { "drop rate", "loot table", "boss loot" },
        get = DB.DropsOn,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.bossDropChance = on and true or nil
            DB.Changed(true)
        end }
end
