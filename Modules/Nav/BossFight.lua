-------------------------------------------------------------------------------
-- Flow - Nav/BossFight.lua
-- A small panel while you fight a dungeon boss: what that boss drops, upgrades for you first.
--
-- With its second tick on, only what your class can use: your spec's first at full strength, what another of
-- your specs wants faded below it, nothing your class can never wear or wield.
--
-- Ported from Z-Flow's UI/BossLoot.lua, cut to what Flow already has: the list is the one Flow Dungeon Map
-- shows (DungeonBosses.lua: BossLootData.lua's item numbers, from AllTheThings under the MIT licence,
-- THIRD_PARTY.md), so nothing new is shipped. "Can the class use it" is Flow Gear's own (ns.gear:Compare:
-- armour and weapon type by class, via DB.ReadItem); a "Classes: ..." line on an item's tooltip is NOT read.
-- Not tested in game, so both are off until you turn them on (Flow Settings, Loot and selling).
--
-- Spec: Classic Era has no specs, so "your spec" is the role Flow plays you as (ns:LevelingRole()). Each
-- item is judged for that role against the class's other roles with the gear scores Flow already has.
--
-- When it shows: the ENCOUNTER_START / ENCOUNTER_END events, and, in case they don't fire for every Classic
-- Era dungeon boss, also a fallback: in combat inside a dungeon with a known boss as your target (or on a
-- boss unit frame), matched by its creature number (else its name). The fallback hides when you leave
-- combat, the boss dies or your target moves off it. A card the encounter event raised is only hidden by
-- the encounter end, a loading screen or the setting.
--
-- Look only: it never rolls, passes, loots, targets or casts. It is one plain frame on UIParent that is
-- never anchored to a game frame and takes no clicks, and it only reads unit names and ids (safe-read) and
-- shows or hides itself, so it does not touch the game's protected frames in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local DM = ns.dungeonMap
local DB = ns.dungeonBosses
if not (DM and DB) then return end
local A = ns.api
local F = {}
ns.bossFight = F

F.MAX_ROWS = 8
F.ROW_H = 16
F.WIDTH = 300
F.WIDTH_MINE = 340   -- (a faded row also names its spec)
F.FADE = 0.5    -- how strong the other specs' drops are drawn

function F.On()
    return ns.db and ns.db.settings and ns.db.settings.bossFightLoot == true or false
end
-- Only your class's gear, the other specs' faded (its own tick).
function F.Mine()
    return ns.db and ns.db.settings and ns.db.settings.bossFightMine == true or false
end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the boss of a built list (DB.Build) that an encounter is. By the encounter number first, else by
-- the name the game gave it (plain: "The" and punctuation don't count). -> the entry or nil
function F.Find(built, encounterId, encounterName)
    if not (built and built.bosses) then return nil end
    for _, b in ipairs(built.bosses) do
        if encounterId and b.boss and b.boss.e == encounterId then return b end
    end
    local want = DB.Plain(encounterName)
    if want ~= "" then
        for _, b in ipairs(built.bosses) do
            if b.name and DB.Plain(b.name) == want then return b end
        end
    end
    return nil
end

-- Pure: one drop's line: its name in its quality colour (or "Loading..."), the upgrade, and the note.
-- quality colours: DB's own table is local, so the common ones are here.
local QUALITY = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
-- tag (optional): the spec's name it is for, put after it (the faded ones: "Tank").
function F.RowText(r, role, tag)
    local name = r.loaded and r.name or "Loading..."
    local col = QUALITY[tonumber(r.quality) or 1] or "ffffff"
    local bits = { string.format("|cff%s%s|r", col, name) }
    local up = DB.UpText(r, role, nil, DB.ShortName)   -- (0.35.962: several specs ticked: "+12.0 Cat, +4.0 Restoration")
    if up ~= "" then bits[#bits + 1] = up end
    if tag and tag ~= "" then bits[#bits + 1] = "|cffaaaaaa(" .. tag .. ")|r" end
    local note = DB.RowNote(r)
    if note ~= "" then bits[#bits + 1] = note end
    return table.concat(bits, "  ")
end

local ROLES = { "dps", "tank", "heal" }

-- Pure: the roles of your class: the ones its class data names a spec for (nil: all three).
-- specs: class data's { dps = { name }, ... }
function F.RolesOf(specs)
    if type(specs) ~= "table" then return ROLES end
    local out = {}
    for _, role in ipairs(ROLES) do
        if specs[role] then out[#out + 1] = role end
    end
    return #out > 0 and out or ROLES
end

-- Pure: whose a drop is. -> "mine" (your spec's, or nothing says otherwise), "other" (your class can use it
-- but another of its specs gets clearly more from it: the Flow "better" step, ns.SpecTrend) or "no" (your
-- class never can: armour or weapon type). Not gear, or not loaded yet: "mine" (it can't be judged out).
-- mine: your role; roles: your class's roles (F.RolesOf). -> kind, the other role that wants it (for "other")
function F.Classify(row, mine, roles)
    if row.usable == false then return "no" end
    local d = row.roleDiffs
    local dm = type(d) == "table" and d[mine] or nil
    if not dm then return "mine" end
    local best, at = dm, nil
    for _, r in ipairs(roles or ROLES) do
        local v = d[r]
        if r ~= mine and v and v > best then best, at = v, r end
    end
    if at and ns.SpecTrend(best - dm) == "up" then return "other", at end
    return "mine"
end

-- Pure: what the panel says. -> title, the lines (at most max), how many were left out
function F.Lines(entry, role, max)
    max = max or F.MAX_ROWS
    if not entry then return nil, {}, 0 end
    local out = {}
    for i, r in ipairs(entry.rows or {}) do
        if i > max then break end
        out[#out + 1] = F.RowText(r, role)
    end
    local more = math.max(0, #(entry.rows or {}) - max)
    return entry.name or "Boss", out, more
end

-- (a weapon you must train for has no score of its own yet: the class card still shows the role's)
local function scored(r)
    if r.diffs or not r.roleDiffs then return r end
    return setmetatable({ diffs = r.roleDiffs }, { __index = r })
end

-- Pure: the card of your class's gear. -> title, items { { text, faded } } (your spec's first, then the others', at most max),
-- how many more there were, how many the class can't use (not shown). roleName(role) -> its words.
function F.Card(entry, mine, roles, max, roleName)
    max = max or F.MAX_ROWS
    if not entry then return nil, {}, 0, 0 end
    roleName = roleName or function(role) return role end
    local first, second, no = {}, {}, 0
    for _, r in ipairs(entry.rows or {}) do
        local kind, at = F.Classify(r, mine, roles)
        if kind == "mine" then
            first[#first + 1] = { text = F.RowText(scored(r), mine) }
        elseif kind == "other" then
            second[#second + 1] = { text = F.RowText(scored(r), at, roleName(at)), faded = true }
        else
            no = no + 1
        end
    end
    local out = {}
    for _, list in ipairs({ first, second }) do
        for _, it in ipairs(list) do
            if #out < max then out[#out + 1] = it end
        end
    end
    return entry.name or "Boss", out, #first + #second - #out, no
end

-- Pure: the boss of a built list that a creature number belongs to (the boss's `npcs`). -> the entry or nil
function F.FindByNpc(built, npc)
    if not (built and built.bosses and npc) then return nil end
    for _, b in ipairs(built.bosses) do
        for _, n in ipairs(b.boss and b.boss.npcs or {}) do
            if n == npc then return b end
        end
    end
    return nil
end

-- Pure: which boss, if any, a fight is with, from the units in front of you. units: { { npc, name, dead } }
-- (your target first, then the boss frames). -> the entry or nil. A dead one never counts: the card goes.
function F.FightWith(built, units, inCombat)
    if not inCombat then return nil end
    for _, u in ipairs(units or {}) do
        if not u.dead then
            local e = F.FindByNpc(built, u.npc) or F.Find(built, nil, u.name)
            if e then return e end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- The frame
-------------------------------------------------------------------------------
local frame
F.TITLE = "Flow Boss Drops"
local function build()
    if frame then return frame end
    -- (0.35.898, review of pull request 60) A Flow window like the others: the theme's ground and title bar
    -- (which makes it a Flow window, Windows.lua), named "Flow Boss Drops". Still look only: no clicks.
    local f = CreateFrame("Frame", "FlowBossFight", UIParent)
    f:SetSize(F.WIDTH, 40)
    f:SetPoint("RIGHT", UIParent, "RIGHT", -24, 60)
    f:EnableMouse(false)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.85)
    f.head = ns.theme:TitleBar(f, F.TITLE, "Interface\\Icons\\INV_Misc_Bag_10")
    f.title = f.head.text
    f.rows = {}
    f:Hide()
    frame = f
    return f
end

local function row(f, i)
    local fs = f.rows[i]
    if not fs then
        fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 8, -(ns.theme.TITLE_H + 4 + (i - 1) * F.ROW_H))
        fs:SetJustifyH("LEFT")
        f.rows[i] = fs
    end
    return fs
end

-- What is up now: by = "encounter" (the game's boss event) or "target" (the fallback); key = which boss;
-- built = the dungeon's list for the fallback to reuse while the fight lasts.
local state = { by = nil, key = nil, built = nil, dungeon = nil, tries = 0 }
F.state = state

-- Draws the card for a boss. -> true if it is up (nothing to show for your class: no card)
local function draw(entry, built)
    local title, items, more
    if F.Mine() then
        local d = ns:ClassData()
        title, items, more = F.Card(entry, ns:LevelingRole(), F.RolesOf(d and d.specs), F.MAX_ROWS,
            function(role) return ns:RoleName(role) end)
    else
        local lines
        title, lines, more = F.Lines(entry, built.role)
        items = {}
        for i, line in ipairs(lines) do items[i] = { text = line } end
    end
    if #items == 0 then return false end
    local f = build()
    f.title:SetText(F.TITLE .. ": " .. title)
    f:SetWidth(F.Mine() and F.WIDTH_MINE or F.WIDTH)
    for i = 1, math.max(#items, #f.rows) do
        local fs = row(f, i)
        local it = items[i]
        fs:SetText(it and it.text or "")
        fs:SetAlpha(it and it.faded and F.FADE or 1)   -- (the other specs' ones: half strength)
        fs:SetShown(it ~= nil)
    end
    local shown = #items
    if more > 0 then
        shown = shown + 1
        local fs = row(f, shown)
        fs:SetText(string.format("|cffaaaaaa... and %d more (Flow Dungeon Map)|r", more))
        fs:SetAlpha(1)
        fs:Show()
    end
    f:SetHeight(ns.theme.TITLE_H + 10 + shown * F.ROW_H)
    f:Show()
    return true
end

local function loading(entry)
    for _, r in ipairs(entry.rows or {}) do
        if not r.loaded then return true end
    end
    return false
end

function F.Hide()
    state.by, state.key, state.built, state.dungeon, state.tries = nil, nil, nil, nil, 0
    if frame then frame:Hide() end
end
function F.Shown() return frame and frame:IsShown() or false end

-- Puts a boss's card up. -> true if it is up. An item the game hasn't sent yet says "Loading..."; the card is
-- drawn again a couple of times (2 s apart) while that boss is still the one shown.
local function present(entry, built, by, key, again)
    if not entry or #(entry.rows or {}) == 0 then return false end
    if not draw(entry, built) then return false end
    if state.by ~= by or state.key ~= key then state.tries = 0 end
    local keep = state.tries
    state.by, state.key = by, key
    if loading(entry) and keep < 3 and C_Timer and C_Timer.After then
        state.tries = keep + 1
        C_Timer.After(2, function() if state.by == by and state.key == key then pcall(again) end end)
    end
    return true
end

-- The boss of an encounter event. -> true if a card is up
function F.Show(encounterId, encounterName)
    if not F.On() then return false end
    local dungeon = DM.Inside()
    if not dungeon then return false end
    local built = DB.Build(dungeon, F.Mine() and ns:LevelingRole() or nil)
    local entry = F.Find(built, encounterId, encounterName)
    return present(entry, built, "encounter", encounterId or encounterName, function() F.Show(encounterId, encounterName) end)
end

local UNITS = { "target", "boss1", "boss2", "boss3", "boss4", "boss5" }

-- The fallback, for a client that doesn't send the encounter events for every boss: in combat in a dungeon
-- with a known boss as your target or on a boss frame, the card is up; it goes when you leave combat, the
-- boss dies or the target is no longer a boss. A card an encounter event raised is left to its end event.
-- force: draw again even for the same boss (the items have arrived).
function F.Poll(force)
    if state.by == "encounter" then return end
    local function off() if state.by == "target" then F.Hide() end end
    if not F.On() then return off() end
    local combat = UnitAffectingCombat and A.Safe(UnitAffectingCombat("player")) == true
    local dungeon = combat and DM.Inside() or nil
    if not dungeon then return off() end
    if force or state.dungeon ~= dungeon or not state.built then
        state.built, state.dungeon = DB.Build(dungeon, F.Mine() and ns:LevelingRole() or nil), dungeon
    end
    local units = {}
    for _, u in ipairs(UNITS) do
        if UnitExists(u) then
            local name = A.Safe(UnitName(u))
            units[#units + 1] = { npc = DB.NpcOf(A.Safe(UnitGUID(u))), name = type(name) == "string" and name or nil,
                dead = A.Safe(UnitIsDead(u)) == true }
        end
    end
    local entry = F.FightWith(state.built, units, true)
    if not entry then return off() end
    if state.by == "target" and state.key == entry.name and not force then return end
    if not present(entry, state.built, "target", entry.name, function() F.Poll(true) end) then off() end
end

local function poll() pcall(F.Poll) end
ns:On("ENCOUNTER_START", function(id, name) pcall(F.Show, id, name) end)
ns:On("ENCOUNTER_END", function() pcall(F.Hide) end)
ns:On("PLAYER_ENTERING_WORLD", function() pcall(F.Hide) end)
ns:On("PLAYER_REGEN_DISABLED", poll)
ns:On("PLAYER_REGEN_ENABLED", poll)
ns:On("PLAYER_TARGET_CHANGED", poll)
ns:On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", poll)
-- (the boss dying: its health event, only while the fallback's card is up)
ns:On("UNIT_HEALTH", function(unit) if unit == "target" and state.by == "target" then poll() end end)

local TIP = "When you pull a dungeon boss Flow knows, a small panel lists what it drops, upgrades for you first, "
    .. "and goes away when the fight ends. A boss you target in a fight brings it up too. "
    .. "Look only: it never rolls, passes, loots or targets anything. The list is the one on Flow Dungeon Map. "
    .. "Not tested in game yet, so it's off until you try it."

F.MINE_LABEL = "Boss drops: only what your class can use, other specs faded (not tested yet)"
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "gear.loot", label = "Show a boss's drops during its fight (not tested yet)",
        tip = TIP,
        synonyms = { "boss loot", "encounter loot", "boss drops" },
        get = F.On,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.bossFightLoot = on and true or nil
            if not on then F.Hide() end
        end }
    ns.settings:AddCheck{ group = "loot", topic = "gear.loot", label = F.MINE_LABEL,
        tip = "For the boss drops panel: your spec's drops first, what only another spec of yours wants faded below, "
            .. "nothing your class can't wear or wield. Needs the panel on; without it this does nothing. Not tested in game yet.",
        synonyms = { "boss loot", "my spec", "usable", "class loot" },
        get = F.Mine,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.bossFightMine = on and true or nil
            F.Hide()
        end }
end
