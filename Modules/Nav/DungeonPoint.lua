-------------------------------------------------------------------------------
-- Flow - Nav/DungeonPoint.lua (26.52.74)
-- Pointing at a boss, one of its drops or a quest in Flow Dungeon Map shows where it is, as well as Flow really knows.
--
-- "I love how I can see all of the different mobs. I wish it would show me where they were on the map. And then, I can't
-- really see them on the map if I hover on them or anything like that."
--
--   * the picture turns to the floor it's on, its frame lit, and a line across its bottom says where it is;
--   * (26.53.47) a circle pulses round the spot, for the bosses Flow has one for (DungeonSpots.lua);
--   * a mark of it on the picture (the game's journal or Flow's plan, where either has one) is lit;
--   * pointing away goes back; a click keeps it, a second click lets it go;
--   * pointing at a mark lights its row at the right.
--
-- Never a spot Flow doesn't have: inside a dungeon this game and Questie know the dungeon, not the place (the numbers are
-- at the top of DungeonWings.lua). For a boss without one in BossSpotData.lua, "somewhere on this floor" is the honest most.
-------------------------------------------------------------------------------

local _, ns = ...
local DP = {}
ns.dungeonPoint = DP
local plain = ns.dungeons.Plain

DP.LIT = { 1, 0.55, 0.15 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- What a row is about: { kind = "boss"|"quest"|"wing", name, npcs = { ids }, wings = { names }, id, outside, giver }, or nil.
function DP.OfBoss(row)
    if not row then return nil end
    if row.wing then return { kind = "wing", name = row.wing, wings = { row.wing } } end
    local b = row.at or row.boss
    if not b then return nil end
    return { kind = "boss", name = b.name or "This boss", npcs = b.boss and b.boss.npcs or {}, wings = b.wing and { b.wing } or {} }
end
function DP.OfQuest(r)
    if not r then return nil end
    local wings = {}
    for w in tostring(r.wing or ""):gmatch("[^,]+") do wings[#wings + 1] = w:match("^%s*(.-)%s*$") end
    return { kind = "quest", name = r.name or "This quest", id = r.id, wings = wings, outside = r.elsewhere, giver = r.giver }
end

-- The words across the bottom of the picture. o: { floor = the floor it's on (nil: not known), floors = how many the
-- picture has (0: no picture), lit = marks of it that are lit, spot = where on it, in words (DungeonSpots.lua DS.Say) }.
function DP.Say(what, o)
    local name, wings = "|cffffd200" .. tostring(what.name) .. "|r", ns.dungeonWings.Words(what.wings)
    local where
    if what.kind == "wing" then
        where = name .. (o.floor and ": this floor." or ": Flow doesn't know which floor it is.")
    elseif what.outside then
        where = name .. ": " .. (wings and ("it starts in " .. wings) or "it starts in here") .. (what.giver and (" (" .. what.giver .. ")") or "")
            .. " and is done outside: " .. what.outside .. "."
    elseif o.spot then
        where = name .. ": " .. o.spot .. (what.kind == "boss" and wings and (", in " .. wings) or "") .. "."
    elseif (o.lit or 0) > 0 then
        where = name .. ": the lit mark."
    elseif wings then
        where = name .. ": in " .. wings .. ((#what.wings > 1 or (o.floors or 0) == 0) and "."
            or o.floor and ", somewhere on this floor." or ". Flow doesn't know which floor that is.")
    elseif (o.floors or 0) == 1 then
        where = name .. ": somewhere on this picture."
    elseif (o.floors or 0) > 1 then
        where = name .. ": Flow doesn't know which floor."
    else
        where = name .. ": somewhere in here."
    end
    if (o.lit or 0) == 0 and not o.spot and what.kind == "boss" and (o.floors or 0) > 0 then where = where .. " |cff999999The game doesn't give the spot.|r" end
    return where
end

-- Is this mark (DungeonPlan.lua's point, or a skull of the game's journal { kind = "boss", name }) what the row is about?
function DP.Same(what, point)
    if not (what and point) then return false end
    if what.kind == "quest" then
        return point.kind ~= "boss" and ((point.questId ~= nil and point.questId == what.id) or (point.quest ~= nil and point.quest == what.name))
    end
    if what.kind ~= "boss" or point.kind ~= "boss" then return false end
    for _, n in ipairs(what.npcs or {}) do if n == point.npc then return true end end
    return point.name ~= nil and plain(point.name) == plain(what.name)
end

-------------------------------------------------------------------------------
-- On the window
-------------------------------------------------------------------------------
local function win()
    local f = ns.dungeonMap._Frame()
    return f and f:IsShown() and f or nil
end

local function ring(b)
    if not b.hot then
        b.hot = b:CreateTexture(nil, "BACKGROUND")
        b.hot:SetPoint("TOPLEFT", -5, 5); b.hot:SetPoint("BOTTOMRIGHT", 5, -5)
        b.hot:SetColorTexture(DP.LIT[1], DP.LIT[2], DP.LIT[3], 0.7)
    end
    return b.hot
end
local function glow(row)
    if not row.hot then
        row.hot = row:CreateTexture(nil, "BORDER")
        row.hot:SetAllPoints()
        row.hot:SetColorTexture(DP.LIT[1], DP.LIT[2], DP.LIT[3], 0.3)
    end
    return row.hot
end

-- The lit frame round the picture and the line across its bottom.
local function parts(f)
    if f.pointBar then return f.pointBar end
    local b = CreateFrame("Frame", nil, f.mid)
    b:SetAllPoints(f.canvas)
    b:SetFrameLevel(f.canvas:GetFrameLevel() + 9)
    b:EnableMouse(false)
    b.edges = {}
    for i, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if i < 3 then t:SetHeight(2) else t:SetWidth(2) end
        t:SetColorTexture(DP.LIT[1], DP.LIT[2], DP.LIT[3], 0.9)
        b.edges[i] = t
    end
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetPoint("BOTTOMLEFT"); b.back:SetPoint("BOTTOMRIGHT")
    b.back:SetHeight(20)
    b.back:SetColorTexture(0, 0, 0, 0.8)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("BOTTOMLEFT", 6, 5); b.text:SetPoint("BOTTOMRIGHT", -6, 5)
    b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
    b:Hide()
    f.pointBar = b
    return b
end

-- Shows one thing on the picture. -> the floor it turned to (nil: not known), the words
function DP.Show(what)
    local f = win()
    if not (f and what) then return nil end
    local DM, DG, DS = ns.dungeonMap, ns.dungeonWings, ns.dungeonSpots
    local now = tonumber(tostring(f.kept or ""):match("^art:(%d+)$"))
    -- (26.53.47: the floor its spot is on, before the floor its wing is.)
    local found = DS.For(f, what)
    local spot = DS.FloorFor(found, now)
    local floor = spot or DG.FloorFor(f.key, what.wings, now)
    if floor and floor > 0 then DM.Turn("art:" .. floor) else DM.TurnBack() end
    if floor and DS.Shown(f) ~= floor then   -- (no such floor in the picture found)
        if f.shown ~= "art:" .. floor then floor = nil end
        spot = nil
    end
    DS.Circle(f, spot and found or {})
    local lit = 0
    for _, m in ipairs(f.planMarks or {}) do
        local on = m:IsShown() and DP.Same(what, m.point)
        if on then lit = lit + 1 end
        if on or m.hot then ring(m):SetShown(on) end
    end
    for _, m in ipairs(f.pins or {}) do
        local on = m:IsShown() and DP.Same(what, { kind = "boss", name = m.boss })
        if on then lit = lit + 1 end
        if on or m.hot then ring(m):SetShown(on) end
    end
    local b = parts(f)
    local words = DP.Say(what, { floor = floor, floors = f.drawW and f.nFloors or 0, lit = lit,
        spot = spot and DS.Say(found, spot, what.kind == "quest") or nil })
    b.text:SetText(words)
    for _, e in ipairs(b.edges) do e:SetShown(floor ~= nil and floor > 0 and f.nFloors > 1) end
    b:Show()
    return floor, words
end

-- Nothing pointed at: what was clicked last stays, else the picture as it was.
function DP.Back()
    local f = win()
    if not f then return end
    if DP.kept then DP.Show(DP.kept) return end
    ns.dungeonMap.TurnBack()
    for _, list in ipairs({ f.planMarks or {}, f.pins or {} }) do
        for _, m in ipairs(list) do if m.hot then m.hot:Hide() end end
    end
    if f.pointBar then f.pointBar:Hide() end
    ns.dungeonSpots.Hide(f)
end
local hover = ns.hoverList.New("Flow Dungeon Map", DP.Back)
DP.hover = hover
function DP.Enter(row, what)
    if not what then return end
    hover:Enter(row)
    DP.Show(what)
end
function DP.Leave(row) hover:Leave(row) end

-- A click on a row: its floor stays. The same one again: let go.
function DP.Keep(what)
    if not what then return end
    -- (A wing's heading: the dungeon opened on that wing, its quests first too.)
    if what.kind == "wing" then
        local f = win()
        local floor = f and ns.dungeonWings.FloorFor(f.key, what.wings)
        if floor then ns.dungeonMap:ShowMap(f.dungeon, "art:" .. floor) end
        return
    end
    local k = DP.kept
    if k and k.kind == what.kind and k.name == what.name and k.id == what.id then DP.kept = nil else DP.kept = what end
    DP.Show(what)
end

-- Another dungeon or floor drawn: nothing kept.
function DP.Clear(f)
    DP.kept = nil
    if f.pointBar then f.pointBar:Hide() end
    ns.dungeonSpots.Hide(f)
end

-- A mark pointed at: its rows lit, and the boss's brought into view. -> how many rows
function DP.OnMark(point)
    local f = win()
    if not f then return 0 end
    local n, first = 0, nil
    for _, r in ipairs(f.bossRows or {}) do
        if r:IsShown() and r.lineKind == "boss" and DP.Same(DP.OfBoss(r), point) then glow(r):Show(); n, first = n + 1, first or r end
    end
    for _, r in ipairs(f.rows or {}) do
        if r:IsShown() and r.row and DP.Same(DP.OfQuest(r.row), point) then glow(r):Show(); n = n + 1 end
    end
    if first and f.tab == "bosses" then ns.dungeonFocus.ScrollTo(f, first) end
    return n
end
function DP.OffMark()
    local f = ns.dungeonMap._Frame()
    for _, list in ipairs(f and { f.bossRows or {}, f.rows or {} } or {}) do
        for _, r in ipairs(list) do if r.hot then r.hot:Hide() end end
    end
end

-- The boss list brought to the wing shown, unless the quest the map is on has lit a boss of that wing already.
function DP.ScrollToWing(f)
    if not f.wing then return nil end
    local focus = ns.dungeonFocus.shown
    local lit = focus and focus.where and focus.where.name
    for _, r in ipairs(f.bossRows or {}) do
        if lit and r:IsShown() and r.lineKind == "boss" and r.boss.name == lit and r.boss.wing == f.wing then return nil end
    end
    for _, r in ipairs(f.bossRows or {}) do
        if r:IsShown() and r.wing == f.wing then ns.dungeonFocus.ScrollTo(f, r) return r end
    end
    return nil
end
