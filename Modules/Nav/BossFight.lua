-------------------------------------------------------------------------------
-- Flow - Nav/BossFight.lua
-- A small panel while you fight a dungeon boss: what that boss drops, upgrades for you first.
--
-- Ported from Z-Flow's UI/BossLoot.lua, cut to what Flow already has: the list is the one Flow Dungeon Map
-- shows (DungeonBosses.lua: BossLootData.lua's item numbers, from AllTheThings under the MIT licence,
-- THIRD_PARTY.md), so nothing new is shipped. Not tested in game, so it's off until you turn it on (Flow
-- Settings, Loot and selling).
--
-- Look only: it never rolls, passes, loots, targets or casts. It is one plain frame on UIParent that is
-- never anchored to a game frame and takes no clicks, and it is only shown or hidden by the encounter
-- events, so it does not touch the game's protected frames in a fight. It is hidden when the fight ends.
-------------------------------------------------------------------------------

local _, ns = ...
local DM = ns.dungeonMap
local DB = ns.dungeonBosses
if not (DM and DB) then return end
local F = {}
ns.bossFight = F

F.MAX_ROWS = 8
F.ROW_H = 16
F.WIDTH = 300

function F.On()
    return ns.db and ns.db.settings and ns.db.settings.bossFightLoot == true or false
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
function F.RowText(r, role)
    local name = r.loaded and r.name or "Loading..."
    local col = QUALITY[tonumber(r.quality) or 1] or "ffffff"
    local bits = { string.format("|cff%s%s|r", col, name) }
    local up = DB.UpText(r, role, nil, DB.ShortName)   -- (0.35.962: several specs ticked: "+12.0 Cat, +4.0 Restoration")
    if up ~= "" then bits[#bits + 1] = up end
    local note = DB.RowNote(r)
    if note ~= "" then bits[#bits + 1] = note end
    return table.concat(bits, "  ")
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

-- Shows the boss's drops. -> true if a panel is up
function F.Show(encounterId, encounterName)
    if not F.On() then return false end
    local dungeon = DM.Inside()
    if not dungeon then return false end
    local built = DB.Build(dungeon)
    local entry = F.Find(built, encounterId, encounterName)
    if not entry or #(entry.rows or {}) == 0 then return false end
    local title, lines, more = F.Lines(entry, built.role)
    local f = build()
    f.title:SetText(F.TITLE .. ": " .. title)
    for i = 1, math.max(#lines, #f.rows) do
        local fs = row(f, i)
        fs:SetText(lines[i] or "")
        fs:SetShown(lines[i] ~= nil)
    end
    local shown = #lines
    if more > 0 then
        shown = shown + 1
        local fs = row(f, shown)
        fs:SetText(string.format("|cffaaaaaa... and %d more (Flow Dungeon Map)|r", more))
        fs:Show()
    end
    f:SetHeight(ns.theme.TITLE_H + 10 + shown * F.ROW_H)
    f:Show()
    return true
end

function F.Hide() if frame then frame:Hide() end end
function F.Shown() return frame and frame:IsShown() or false end

ns:On("ENCOUNTER_START", function(id, name) pcall(F.Show, id, name) end)
ns:On("ENCOUNTER_END", function() pcall(F.Hide) end)
ns:On("PLAYER_ENTERING_WORLD", function() pcall(F.Hide) end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "gear.loot", label = "Show a boss's drops during its fight (not tested yet)",
        tip = "When you pull a dungeon boss Flow knows, a small panel lists what it drops, upgrades for you first, and goes away when the fight ends. "
            .. "Look only: it never rolls, passes, loots or targets anything. The list is the one on Flow Dungeon Map. Not tested in game yet, so it's off until you try it.",
        synonyms = { "boss loot", "encounter loot", "boss drops" },
        get = F.On,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.bossFightLoot = on and true or nil
            if not on then F.Hide() end
        end }
end
