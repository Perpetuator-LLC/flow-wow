-------------------------------------------------------------------------------
-- Flow - Nav/DungeonSpots.lua
-- Where a boss stands on Flow Dungeon Map's picture: numbered skulls, a circle round the one you point at (26.53.47).
--
-- A tank leading a group asked for it: point at the bosses of the list, top to bottom, and see on the picture where each
-- one is, so you know where to go first and how to work through the map.
--
--   * every boss of the floor shown is a small skull with its number in the list at the right. One you've beaten this run
--     is dimmed; your next quest's boss has an orange ring;
--   * pointing at a boss, one of its drops or a quest that needs it (DungeonPoint.lua) turns the picture to the boss's
--     floor and a circle pulses round the spot. One that can stand in several places has a circle at each;
--   * pointing at a skull lights its line in the list; a click keeps the circle on it;
--   * a spot that's only roughly known has a wide, faint circle and a "?" after its number, and the words say "about here".
--
-- The spots are BossSpotData.lua's (tools/flow-boss-spots.ps1 says where they're from and how they were checked). A boss
-- it has none for is said in words, as before: never a made-up spot. They fit the game's own pictures only
-- (DungeonArt.lua), so nothing is drawn on a plan of Flow's or where the game has no picture.
-- All plain frames of Flow's own: it works in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local DS = {}
ns.dungeonSpots = DS
local plain = ns.dungeons.Plain

DS.SKULL = 15          -- a skull's size on the picture (which is at most 600 x 400)
DS.APART = 20          -- two skulls stand at least this far apart: a number of two figures fits under each
DS.SURE, DS.ROUGH = 40, 84   -- the circle round a spot, and round a rough one: a rough spot is out by 60 at most here
DS.DISC = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
DS.RING = "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\ArrowRing"
DS.RING_AT = 0.8       -- the ring in that picture is this much of its width

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the spots of one boss. byNpc: a picture's part of BossSpotData; npcs: its creatures. Two of its creatures on one
-- spot are one. -> { { floor, x, y, rough } }
function DS.Of(byNpc, npcs)
    local out = {}
    for _, npc in ipairs(npcs or {}) do
        for _, s in ipairs(byNpc and byNpc[npc] or {}) do
            local seen
            for _, o in ipairs(out) do
                if o.floor == s[1] and math.abs(o.x - s[2]) < 0.015 and math.abs(o.y - s[3]) < 0.02 then seen = true end
            end
            if not seen then out[#out + 1] = { floor = s[1], x = s[2], y = s[3], rough = s[4] or nil } end
        end
    end
    return out
end

-- Pure: the floor to turn to for some spots: the one shown if any of them is there, else the first sure one's, else the
-- first's. nil: there are none.
function DS.Floor(spots, now)
    local sure
    for _, s in ipairs(spots or {}) do
        if s.floor == now then return now end
        if not s.rough then sure = sure or s.floor end
    end
    return sure or (spots and spots[1] and spots[1].floor) or nil
end

-- Pure: the skulls of one floor. bosses: the list's (DungeonBosses.lua DB.Build), n their place in it: the number shown.
-- beaten(entry) -> beaten this run? Bosses that can each stand in several places and share one (Scarlet Monastery's three
-- rares have the same six) are one skull there, "1-3": eighteen of them hid the Graveyard. -> { { entries, ns, ... } }
function DS.Marks(bosses, byNpc, floor, beaten)
    local out = {}
    local function shared(s, many)
        for _, m in ipairs(many > 1 and out or {}) do
            if m.many > 1 and math.abs(m.x - s.x) < 0.02 and math.abs(m.y - s.y) < 0.03 then return m end
        end
    end
    for n, b in ipairs(bosses or {}) do
        local npcs = b.boss and b.boss.npcs or {}
        local spots = DS.Of(byNpc, npcs)
        for _, s in ipairs(spots) do
            if s.floor == floor then
                local dead, m = beaten and beaten(b) or nil, shared(s, #spots)
                if m and m.ns[#m.ns] ~= n then
                    m.ns[#m.ns + 1], m.entries[#m.entries + 1] = n, b
                    for _, npc in ipairs(npcs) do m.npcs[#m.npcs + 1] = npc end
                    m.beaten = m.beaten and dead or nil   -- (dimmed once none of them is left)
                elseif not m then
                    m = { ns = { n }, entries = { b }, npcs = {}, x = s.x, y = s.y, rough = s.rough, many = #spots, beaten = dead }
                    for i, npc in ipairs(npcs) do m.npcs[i] = npc end
                    out[#out + 1] = m
                end
            end
        end
    end
    return out
end

-- Pure: the skulls moved apart where they'd lie over each other, and kept inside the picture. Each gets px, py: its
-- middle on a picture w by h. (Only the skull moves: the circle stays on the spot.)
function DS.Spread(marks, w, h, apart)
    apart = apart or DS.APART
    for _, m in ipairs(marks) do m.px, m.py = m.x * w, m.y * h end
    for _ = 1, 12 do
        local moved
        for i = 1, #marks do
            for j = i + 1, #marks do
                local a, b = marks[i], marks[j]
                local dx, dy = b.px - a.px, b.py - a.py
                local d = math.sqrt(dx * dx + dy * dy)
                if d < apart - 0.01 then
                    if d < 0.5 then dx, dy, d = 1, 0, 1 end   -- (on one spot: side by side, the lower number left)
                    local push = (apart - math.sqrt((b.px - a.px) ^ 2 + (b.py - a.py) ^ 2)) / 2
                    a.px, a.py = a.px - dx / d * push, a.py - dy / d * push
                    b.px, b.py = b.px + dx / d * push, b.py + dy / d * push
                    moved = true
                end
            end
        end
        local edge = apart / 2
        for _, m in ipairs(marks) do
            m.px, m.py = math.max(edge, math.min(w - edge, m.px)), math.max(edge, math.min(h - edge, m.py))
        end
        if not moved then break end
    end
    return marks
end

-- Pure: a skull's number: "3"; "3?" for a rough spot; "1-3" or "1,3" where several bosses share it.
function DS.Number(m)
    local first, last = m.ns[1], m.ns[#m.ns]
    local s = #m.ns == 1 and tostring(first) or (last - first == #m.ns - 1) and (first .. "-" .. last) or table.concat(m.ns, ",")
    return s .. (m.rough and "?" or "")
end

-- Pure: where a boss is, in words. on: its spots on the floor shown; away: how many are on another floor.
-- "the circle" | "about here" | "at one of the 3 circles"
function DS.Where(on, away)
    if #on == 0 then return nil end
    local sure
    for _, s in ipairs(on) do if not s.rough then sure = true end end
    local s
    if #on > 1 then s = sure and string.format("at one of the %d circles", #on) or string.format("about here, at one of the %d circles", #on)
    else s = sure and "the circle" or "about here" end
    return s .. ((away or 0) > 0 and ", or on another floor" or "")
end

-- Pure: what a skull's tooltip says under the boss's name.
function DS.TipLines(m)
    local out = {}
    if m.beaten then out[#out + 1] = "Beaten this run." end
    if m.many > 1 then out[#out + 1] = string.format(#m.ns > 1 and "Any of them can stand here: one of %d places." or "One of the %d places it can stand.", m.many) end
    if m.rough then out[#out + 1] = "About here: Flow isn't sure of the exact spot." end
    return out
end

-- Pure: the bosses beaten in a run of a dungeon that's still going. visits: DungeonLeft.lua's, the newest first; cur: the
-- one you're in; same(visit) -> is it still the same run? (Each wing is a visit of its own.)
-- -> { [creature] = true }, { [plain name] = true }
function DS.BeatenIn(visits, name, cur, same)
    local npcs, names = {}, {}
    for _, v in ipairs(visits or {}) do
        if plain(v.name) == plain(name) and (v == cur or same(v)) then
            for npc in pairs(v.npcs or {}) do npcs[npc] = true end
            for _, k in ipairs(v.kills or {}) do names[plain(k)] = true end
        end
    end
    return npcs, names
end

-------------------------------------------------------------------------------
-- On the window
-------------------------------------------------------------------------------

-- The floor of the game's own picture that's shown (0: one without floors), or nil: no picture of the game's.
function DS.Shown(f)
    if not (f and f.base and f.drawW) then return nil end
    return tonumber(tostring(f.shown):match("^art:(%d+)$")) or (f.shown == "art" and 0) or nil
end

-- The spots Flow has for a picture (by its folder's name), or nil.
function DS.On(base)
    local data = ns.BossSpotData
    return base and data and data.spots[tostring(base):lower()] or nil
end

-- The boss list of the dungeon shown, as it was drawn last.
local function listOf(f)
    local last = ns.dungeonBosses and ns.dungeonBosses.last
    return last and last.built and last.name == f.dungeon and last.built.bosses or {}
end

function DS.Beaten(name)
    local DL = ns.dungeonLeft
    local now = time()
    return DS.BeatenIn(ns.db.dungeonLeft and ns.db.dungeonLeft.visits, name, DL.VisitFor(name),
        function(v) return DL.Same(v, { name = v.name, wing = v.wing }, now) end)
end

-- What's pointed at -> its bosses with a spot: { { name, npcs, spots } }. A quest's are those that drop what it needs or
-- that it asks you to kill (DungeonFocus.lua); one done outside the dungeon has none.
function DS.For(f, what)
    local by, out = DS.On(f.base), {}
    if not (by and what) or what.outside then return out end
    if what.kind == "boss" then
        local spots = DS.Of(by, what.npcs)
        if #spots > 0 then out[1] = { name = what.name, npcs = what.npcs, spots = spots } end
    elseif what.kind == "quest" then
        local needs = what.id and ns.dungeonMap.NeedsOf(what.id) or {}
        for _, b in ipairs(listOf(f)) do
            if ns.dungeonFocus.Where(what.name, needs, { bosses = { b } }) then
                local spots = DS.Of(by, b.boss and b.boss.npcs)
                if #spots > 0 then out[#out + 1] = { name = b.name or "a boss", npcs = b.boss.npcs, spots = spots } end
            end
        end
    end
    return out
end

-- Pure: the floor to turn to for what's pointed at (DS.For's list), as DS.Floor.
function DS.FloorFor(found, now)
    local all = {}
    for _, b in ipairs(found) do for _, s in ipairs(b.spots) do all[#all + 1] = s end end
    return DS.Floor(all, now)
end

-- Pure: the words for it on a floor. "the circle"; for a quest "Herod, the circle; and Arcanist Doan, on another floor".
function DS.Say(found, floor, quest)
    local parts = {}
    for _, b in ipairs(found) do
        local on, away = {}, 0
        for _, s in ipairs(b.spots) do if s.floor == floor then on[#on + 1] = s else away = away + 1 end end
        local where = DS.Where(on, away) or "on another floor"
        parts[#parts + 1] = quest and (tostring(b.name) .. ", " .. where) or where
    end
    return #parts > 0 and table.concat(parts, "; ") or nil
end

local function tex(b, layer, file, r, g, bl, a, size)
    local t = b:CreateTexture(nil, layer)
    t:SetTexture(file)
    t:SetVertexColor(r, g, bl)
    t:SetAlpha(a)
    t:SetPoint("CENTER")
    if size then t:SetSize(size, size) end
    return t
end

local function skull(f, i)
    f.spotMarks = f.spotMarks or {}
    local b = f.spotMarks[i]
    if b then return b end
    b = CreateFrame("Button", nil, f.canvas)
    b:SetSize(DS.SKULL + 3, DS.SKULL + 3)
    b.back = tex(b, "BACKGROUND", DS.DISC, 0, 0, 0, 0.75, DS.SKULL + 4)
    local L = ns.dungeonFocus.LIT
    b.ring = tex(b, "BORDER", DS.RING, L[1], L[2], L[3], 1, (DS.SKULL + 8) / DS.RING_AT)
    b.icon = tex(b, "ARTWORK", "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", 1, 1, 1, 1, DS.SKULL)
    b.num = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.num:SetPoint("CENTER", b, "CENTER", 0, -9)
    b:SetScript("OnEnter", function(self)
        local m = self.mark
        ns.Tip(self, "ANCHOR_RIGHT")
        for i, e in ipairs(m.entries) do GameTooltip:AddLine(string.format("%d. %s", m.ns[i], e.name or "A boss Flow can't name yet")) end
        for _, l in ipairs(DS.TipLines(m)) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:AddLine("Click: keep a circle on it, and show its loot at the right.", 0.4, 0.8, 1, true)
        GameTooltip:Show()
        for _, p in ipairs(self.points) do ns.dungeonPoint.OnMark(p) end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); ns.dungeonPoint.OffMark() end)
    b:SetScript("OnClick", function(self)
        if f.tab ~= "bosses" then ns.dungeonMap:SetTab("bosses") end
        ns.dungeonPoint.Keep(ns.dungeonPoint.OfBoss({ boss = self.mark.entries[1] }))
        ns.dungeonPoint.OnMark(self.points[1])
    end)
    f.spotMarks[i] = b
    return b
end

-- A skull's look: dimmed when beaten, bigger and on top while it's the one pointed at.
local function dress(f, b)
    local m, lit = b.mark, false
    for _, npc in ipairs(m.npcs) do if f.spotLit and f.spotLit[npc] then lit = true end end
    b.lit = lit
    b.icon:SetDesaturated(m.beaten == true)
    b:SetAlpha(lit and 1 or m.beaten and 0.4 or m.rough and 0.8 or 1)
    b.icon:SetSize(lit and DS.SKULL + 4 or DS.SKULL, lit and DS.SKULL + 4 or DS.SKULL)
    b:SetFrameLevel(f.canvas:GetFrameLevel() + (lit and 7 or 4))
end

-- The skulls of the floor shown (drawn with the picture, and again when the list is: its order gives the numbers).
-- -> how many
function DS.Draw(f)
    for _, b in ipairs(f.spotMarks or {}) do b:Hide() end
    local by, floor = DS.On(f.base), DS.Shown(f)
    if not (by and floor) then return 0 end
    local npcs, names = DS.Beaten(f.dungeon)
    local marks = DS.Marks(listOf(f), by, floor, function(b) return ns.dungeonTracker.Beaten(b, npcs, names) end)
    DS.Spread(marks, f.drawW, f.drawH)
    local focus = ns.dungeonFocus.shown
    if focus and plain(focus.dungeon) ~= plain(f.dungeon) then focus = nil end
    for i, m in ipairs(marks) do
        local b = skull(f, i)
        b.mark, b.points = m, {}
        local mine = false   -- (your next quest's boss)
        for j, e in ipairs(m.entries) do
            local p = { kind = "boss", npc = e.boss.npcs[1], name = e.name }
            b.points[j] = p
            mine = mine or focus ~= nil and focus.where ~= nil and ns.dungeonFocus.Mine(p, focus)
        end
        b.num:SetText(DS.Number(m))
        b.ring:SetShown(mine and not m.beaten)
        b:ClearAllPoints()
        b:SetPoint("CENTER", f.canvas, "TOPLEFT", m.px, -m.py)
        dress(f, b)
        b:Show()
    end
    return #marks
end

-- (An error here must not keep the picture or the list from drawing.)
function DS.Redraw(f)
    local ok, n = pcall(DS.Draw, f)
    if not ok then ns:Log("dungeon", "boss spots: " .. tostring(n)) end
    return ok and n or 0
end

local function circle(f, i)
    f.spotRings = f.spotRings or {}
    local c = f.spotRings[i]
    if c then return c end
    c = CreateFrame("Frame", nil, f.canvas)
    c:EnableMouse(false)   -- (the skull under it can still be pointed at)
    local L = ns.dungeonPoint.LIT
    c.fill = tex(c, "BACKGROUND", DS.DISC, L[1], L[2], L[3], 0.25)
    c.dark = tex(c, "BORDER", DS.RING, 0, 0, 0, 1)
    c.ring = tex(c, "ARTWORK", DS.RING, L[1], L[2], L[3], 1)
    c.bright = tex(c, "OVERLAY", DS.RING, L[1], L[2], L[3], 1)
    c.pulse = c:CreateAnimationGroup()
    c.pulse:SetLooping("BOUNCE")
    local a = c.pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.6)
    f.spotRings[i] = c
    return c
end

-- The circles for what's pointed at (DS.For's list) on the floor shown, and its skulls lit. -> how many circles
function DS.Circle(f, found)
    DS.Hide(f)
    local floor, n = DS.Shown(f), 0
    if not floor or #found == 0 then return 0 end
    f.spotLit = {}
    for _, b in ipairs(found) do
        for _, npc in ipairs(b.npcs) do f.spotLit[npc] = true end
        for _, s in ipairs(b.spots) do
            if s.floor == floor then
                n = n + 1
                local c = circle(f, n)
                local size = s.rough and DS.ROUGH or DS.SURE
                c.spot = s
                c:SetSize(size, size)
                c.fill:SetSize(size, size)
                c.fill:SetAlpha(s.rough and 0.3 or 0.2)
                c.dark:SetSize((size + 5) / DS.RING_AT, (size + 5) / DS.RING_AT)
                c.dark:SetShown(not s.rough)
                c.ring:SetSize(size / DS.RING_AT, size / DS.RING_AT)
                c.ring:SetAlpha(s.rough and 0.5 or 1)
                c.bright:SetSize(size / DS.RING_AT, size / DS.RING_AT)
                c.bright:SetShown(not s.rough)
                c:SetFrameLevel(f.canvas:GetFrameLevel() + 6)
                c:ClearAllPoints()
                c:SetPoint("CENTER", f.canvas, "TOPLEFT", s.x * f.drawW, -s.y * f.drawH)
                c:Show()
                c.pulse:Play()
            end
        end
    end
    for _, b in ipairs(f.spotMarks or {}) do if b:IsShown() then dress(f, b) end end
    return n
end
function DS.Hide(f)
    f.spotLit = nil
    for _, c in ipairs(f.spotRings or {}) do c.pulse:Stop(); c:Hide() end
    for _, b in ipairs(f.spotMarks or {}) do if b:IsShown() then dress(f, b) end end
end

-- What a boss's line in the list says of its spot, for its tooltip (the floor needn't be the one shown).
function DS.BossTip(f, npcs)
    local spots = f and DS.Of(DS.On(f.base), npcs) or {}
    if #spots == 0 then return nil end
    local sure
    for _, s in ipairs(spots) do if not s.rough then sure = true end end
    if #spots > 1 then return string.format("It can stand in any of %d places: the circles on the picture.", #spots) end
    return sure and "The circle on the picture is where it stands." or "The wide circle on the picture is about where it stands: Flow isn't sure of the exact spot."
end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function DS.Lines()
    local data = ns.BossSpotData
    if not data then return { "  boss spots: none (BossSpotData.lua didn't load)" } end
    local pics, bosses, rough = 0, 0, 0
    for _, by in pairs(data.spots) do
        pics = pics + 1
        for _, list in pairs(by) do
            bosses = bosses + 1
            if list[1][4] then rough = rough + 1 end
        end
    end
    local out = { string.format("  boss spots (DungeonSpots.lua): %d bosses on the pictures of %d dungeons, %d of them roughly", bosses, pics, rough) }
    local f = ns.dungeonMap._Frame()
    if f and f.base then
        local n, lit = 0, 0
        for _, b in ipairs(f.spotMarks or {}) do if b:IsShown() then n = n + 1 end end
        for _, c in ipairs(f.spotRings or {}) do if c:IsShown() then lit = lit + 1 end end
        out[#out + 1] = string.format("    on the window: %s, %s (%s%s): %d skull(s), %d circle(s)", tostring(f.dungeon), tostring(f.shown), tostring(f.base),
            DS.On(f.base) and "" or ", no spots for this picture", n, lit)
    end
    return out
end
