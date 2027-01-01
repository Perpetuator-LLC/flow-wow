-------------------------------------------------------------------------------
-- Flow - Nav/BossFight.lua
-- A small panel while you fight a dungeon boss: what that boss drops, upgrades for you first.
--
-- With its second tick on, only what your class can use: your specs' first at full strength, what another of
-- your class's specs wants faded below it, nothing your class can never wear or wield.
--
-- Ported from Z-Flow's UI/BossLoot.lua, cut to what Flow already has: the list is the one Flow Dungeon Map
-- shows (DungeonBosses.lua: BossLootData.lua's item numbers, from AllTheThings under the MIT licence,
-- THIRD_PARTY.md), so nothing new is shipped. "Can the class use it" is Flow Gear's own (ns.gear:Compare:
-- armour and weapon type by class, via DB.ReadItem); a "Classes: ..." line on an item's tooltip is NOT read.
-- Not tested in game, so both are off until you turn them on (Flow Settings, Loot and selling).
--
-- "Your specs" are the ones ticked at the top of Flow Dungeon Map (DB.ViewRole), the spec you level as and those whose sets you keep
-- until you tick any: the same specs its upgrades are for, with or without the second tick.
--
-- When it shows: the game's ENCOUNTER_START / ENCOUNTER_END events, and, in case they don't come for every
-- dungeon boss, a boss you target in a fight inside a dungeon (or one on a boss unit frame), told by its creature
-- number (else its name). Off, out of a fight or outside a dungeon, each event is one look and nothing is read. Only
-- the boss in front of you has its drops read, once a boss (26.52.28: it was the whole dungeon's list, at the first
-- pull). What a target brought up goes as the fight ends, the boss dies or you target something else; what the
-- encounter event brought up goes with its end event, a loading screen, or your fight ending with no encounter
-- running any more (the end event didn't come).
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
F.AGAIN, F.TRIES = 2, 3   -- a drop the game hasn't sent yet: drawn again this often, this many times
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

-- Pure: the roles of your class: the ones its class data names a spec for (nil: all three).
-- specs: class data's { dps = { name }, ... }
function F.RolesOf(specs) return ns.roles.InDungeon(specs) end

-- Pure: whose a drop is. -> "mine" (for a spec of yours, or nothing says otherwise), "other" (your class can use it
-- but another of its specs gets clearly more from it: the Flow "better" step, ns.SpecTrend) or "no" (your
-- class never can: armour or weapon type). Not gear, or not loaded yet: "mine" (it can't be judged out).
-- mine: your role, or the set of them (DB.ViewRole); roles: your class's roles (F.RolesOf).
-- -> kind, the other role that wants it (for "other")
function F.Classify(row, mine, roles)
    if row.usable == false then return "no" end
    local d = row.roleDiffs
    if type(d) ~= "table" then return "mine" end
    local own, dm = {}, nil
    for _, r in ipairs(DB.RoleList(mine)) do
        own[r] = true
        if d[r] and (not dm or d[r] > dm) then dm = d[r] end
    end
    if not dm then return "mine" end
    local best, at = dm, nil
    for _, r in ipairs(roles or ns.roles.DUNGEON) do
        local v = d[r]
        if not own[r] and v and v > best then best, at = v, r end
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

-- (a weapon you must train for has no score of its own yet: with only your class's drops shown, the role's is said)
local function scored(r)
    if r.diffs or not r.roleDiffs then return r end
    return setmetatable({ diffs = r.roleDiffs }, { __index = r })
end

-- Pure: the panel with only your class's gear. mine: as F.Classify's. -> title, items { { text, faded } } (your spec's first, then the others', at most max),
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
-- (your target first, then the boss frames). -> the entry or nil. A dead one never counts: the panel goes.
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
    f:EnableMouse(false)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.85)
    f.head = ns.theme:TitleBar(f, F.TITLE, "Interface\\Icons\\INV_Misc_Bag_10")
    f.title = f.head.text
    f.rows = {}
    f:Hide()
    ns.notePlaces.Put("bossdrops", f)
    frame = f
    return f
end

ns.notePlaces.Add("bossdrops", { name = F.TITLE, says = "in a boss fight", w = F.WIDTH, at = { "RIGHT", -24, 60 }, tick = "Show a boss's drops during its fight",
    save = function()
        ns.db.screen = ns.db.screen or {}
        ns.db.screen.bossDrops = ns.db.screen.bossDrops or {}
        return ns.db.screen.bossDrops
    end })

local function row(f, i)
    local fs = f.rows[i]
    if not fs then
        fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", 8, -(ns.theme.TITLE_H + 4 + (i - 1) * F.ROW_H))
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        f.rows[i] = fs
    end
    return fs
end

-- What is up now: by = "encounter" (the game's boss event) or "target" (a boss you target); key = which boss;
-- tries = how often it was drawn again for drops the game hadn't sent.
local state = { by = nil, key = nil, tries = 0 }
F.state = state

-- Draws the panel for a boss. -> true if it is up (nothing to show for your class: no panel)
local function draw(entry, built)
    local title, items, more
    if F.Mine() then
        title, items, more = F.Card(entry, built.role, F.RolesOf(ns.roles.Specs()), F.MAX_ROWS,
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
    local width = F.Mine() and F.WIDTH_MINE or F.WIDTH
    f:SetWidth(width)
    for i = 1, math.max(#items, #f.rows) do
        local fs = row(f, i)
        local it = items[i]
        fs:SetWidth(width - 16)   -- (long words are cut at the panel's edge)
        fs:SetText(it and it.text or "")
        fs:SetAlpha(it and it.faded and F.FADE or 1)   -- (the other specs' ones: half strength)
        fs:SetShown(it ~= nil)
    end
    local shown = #items
    if more > 0 then
        shown = shown + 1
        local fs = row(f, shown)
        fs:SetWidth(width - 16)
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
    state.by, state.key, state.tries = nil, nil, 0
    if frame then frame:Hide() end
end
function F.Shown() return frame and frame:IsShown() or false end

-- Puts a boss's panel up. -> true if it is up. An item the game hasn't sent yet says "Loading..."; the panel is
-- drawn again a few times (F.AGAIN) while that boss is still the one shown.
local function present(entry, built, by, key, again)
    if not entry or #(entry.rows or {}) == 0 then return false end
    if not draw(entry, built) then return false end
    if state.by ~= by or state.key ~= key then state.tries = 0 end
    state.by, state.key = by, key
    if loading(entry) and state.tries < F.TRIES and C_Timer and C_Timer.After then
        state.tries = state.tries + 1
        C_Timer.After(F.AGAIN, function() if state.by == by and state.key == key then again() end end)
    end
    return true
end

-- The boss of an encounter event. -> true if the panel is up
function F.Show(encounterId, encounterName)
    if not F.On() then return false end
    local dungeon = DM.Inside()
    if not dungeon then return false end
    local built = DB.Build(dungeon, nil, function(boss, name)
        return F.Find({ bosses = { { boss = boss, name = name } } }, encounterId, encounterName) ~= nil
    end)
    local entry = F.Find(built, encounterId, encounterName)
    return present(entry, built, "encounter", encounterId or encounterName, function() F.Show(encounterId, encounterName) end)
end

-- What the game says now, each a function of Flow's own (a test stands in for these, never for the game's).
local fighting = false   -- (as the fight's own events say; UnitAffectingCombat for a reload in the middle of one)
function F.InFight() return fighting or (UnitAffectingCombat and A.Safe(UnitAffectingCombat("player")) == true) or false end
function F.Running() return IsEncounterInProgress and A.Safe(IsEncounterInProgress()) end   -- (nil: it doesn't say)
function F.TargetDead() return A.Safe(UnitIsDead("target")) == true end
local UNITS = { "target", "boss1", "boss2", "boss3", "boss4", "boss5" }
-- -> { { npc, name, dead } }, your target first; one the game hides has neither number nor name.
function F.Units()
    local units = {}
    for _, u in ipairs(UNITS) do
        if A.Safe(UnitExists(u)) then
            local name = A.Safe((UnitName(u)))
            units[#units + 1] = { npc = DB.NpcOf(A.Safe(UnitGUID(u))), name = type(name) == "string" and name or nil,
                dead = A.Safe(UnitIsDead(u)) == true }
        end
    end
    return units
end

-- The bosses' names of the dungeon you're in, looked up once a visit (no drops). fresh: look again.
local known = {}
local function bossesOf(dungeon, fresh)
    if fresh or known.dungeon ~= dungeon then known.dungeon, known.list = dungeon, DB.Names(dungeon) end
    return known.list
end
function F.Forget() known.dungeon, known.list = nil, nil end

-- A boss you target in a fight, for a client that doesn't send the encounter events for every boss. What an encounter
-- event brought up is left to its end. force: draw again even for the same boss (its items have arrived).
function F.Poll(force)
    if state.by == "encounter" then return end
    if not F.On() or not F.InFight() then
        if state.by then F.Hide() end
        return
    end
    local dungeon = DM.Inside()
    if not dungeon then
        if state.by then F.Hide() end
        return
    end
    local units = F.Units()
    local list = bossesOf(dungeon)
    if not list then
        -- (Flow didn't know which dungeon this is: meeting one of its bosses tells it, DB.SeeUnit.)
        for _, u in ipairs(units) do if DB.BossOf(u.npc) then list = bossesOf(dungeon, true) break end end
    end
    local hit = F.FightWith(list, units, true)
    if not hit then
        for _, u in ipairs(units) do
            if not u.dead and not u.npc and not u.name then return end   -- (hidden: what's up stays until the fight ends)
        end
        if state.by then F.Hide() end
        return
    end
    if state.by == "target" and state.key == hit.boss and not force then return end
    local built = DB.Build(dungeon, nil, function(boss) return boss == hit.boss end)
    local up = present(built and built.bosses[1], built, "target", hit.boss, function() F.Poll(true) end)
    if not up and state.by then F.Hide() end
end

-- Your fight is over. A target's panel goes with it. An encounter's stays while the encounter runs (you died or
-- slipped out of the fight, your group fights on) and goes when none does.
function F.FightOver()
    if state.by == "target" or (state.by == "encounter" and F.Running() == false) then F.Hide() end
end

-- (Each through ns:On's own guard, so an error is on Flow Problems and not swallowed.)
local function poll() F.Poll() end
ns:On("ENCOUNTER_START", function(id, name) F.Show(A.Safe(id), A.Safe(name)) end)
ns:On("ENCOUNTER_END", function() F.Hide() end)
ns:On("PLAYER_ENTERING_WORLD", function() F.Forget(); F.Hide() end)
ns:On("PLAYER_REGEN_DISABLED", function() fighting = true; F.Poll() end)
ns:On("PLAYER_REGEN_ENABLED", function() fighting = false; F.FightOver() end)
ns:On("PLAYER_TARGET_CHANGED", poll)
ns:On("INSTANCE_ENCOUNTER_ENGAGE_UNIT", poll)
-- (The boss dying: its health event, only while a target's panel is up, and only its death is looked at.)
ns:On("UNIT_HEALTH", function(unit)
    if state.by == "target" and unit == "target" and F.TargetDead() then F.Poll() end
end)

local TIP = "When you pull a dungeon boss Flow knows, a small panel lists what it drops, upgrades for you first, "
    .. "and goes away when the fight ends. A boss you target in a fight brings it up too. "
    .. "Look only: it never rolls, passes, loots or targets anything. The list is the one on Flow Dungeon Map. "
    .. "Not tested in game yet, so it's off until you try it."

F.MINE_LABEL = "Boss drops: only what your class can use, other specs faded (not tested yet)"   -- (a tick of its own, off)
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
        tip = "For the boss drops panel: drops for your specs first (the ones ticked at the top of Flow Dungeon Map), what only another "
            .. "spec of your class wants faded below, nothing your class can't wear or wield. Needs the panel on; without it this does nothing. Not tested in game yet.",
        synonyms = { "boss loot", "my spec", "usable", "class loot" },
        get = F.Mine,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.bossFightMine = on and true or nil
            F.Hide()
        end }
end
