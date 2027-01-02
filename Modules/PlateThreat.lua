-- Your threat on each enemy's nameplate.
--
-- (26.52.88) What shows is a bar under the health bar (PlateThreatBar.lua, P.bar): the other player's threat as a gray band,
-- yours as a coloured line through it, as long as whoever has the mob has threat on it (who the tank is: PlateTank.lua). This file keeps when it shows, whether you're tanking, the settings and the diagnostics; and the small
-- badge at the side, which was all there was before and is a choice now (P.Badge). The rest of this heading is
-- about the badge.
--
-- "Show my threat percentage on each enemy's nameplate so I know if I'm
-- losing threat on one." (0.35.248)
--
-- In a fight, in a group (or with a pet out), every enemy nameplate whose
-- threat list you're on gets a small number at its right: your threat as a
-- share of whoever it is attacking (the game's own figure, the same one the
-- Flow Meters show for your target), on a badge whose colour warns you (P.Look,
-- 0.35.797), which way depending on whether you're tanking:
--   tanking (a bear, a role of Tank)   dark: it's on you, nobody close
--                                      yellow: someone is closing on your threat
--                                      red: about to lose it, or lost
--   anyone else                        dark: fine    yellow: above the tank, or from 75%
--                                      red: from 90% (about to pull), flashing when it's on you
-- While it's on you, the number beside yours is whoever is closest behind
-- ("100% · Beryl 85%"), in a party (in a raid that's too many to ask about).
--
-- The game may hide threat numbers from add-ons in a fight ("secret" values:
-- they can be shown, not compared). Then the number is handed to the text as
-- it is, white, with nobody behind, and the badge is coloured by status bars
-- the game fills itself (P.PaintHidden, 0.35.797).
-- /flow threat says which it is; /flow threat on|off.

local _, ns = ...
local A = ns.api
local P = {}
ns.plateThreat = P

ns:OnLoad(function(saved) saved.plateThreat = saved.plateThreat or {} end)
local function cfg() return ns.db.plateThreat end
function P.On() return cfg().off ~= true end

P.TICK = 0.5         -- seconds between looks while you're in a fight
P.GAP = 0.2          -- (26.52.88) at most this often on the game's own events: a pull of eight sends dozens a second
P.CHASERS_MAX = 9    -- ask who's behind you only in a group this small (four others, five pets)

-- Raised a little (0.35.273: "they overlap the level"), and for anyone not
-- tanking coloured by the share itself: "above 90% red, over 100% flashing
-- red, below that yellow, way below green."
P.RAISE = 12
-- (0.35.797) Two warnings, yellow then red: "If I'm DPS ... warn me that I'm about to pull aggro. But
-- if I'm a tank, then it should warn me when I'm about to lose aggro ... yellow, and then if I'm like
-- really critical ... red." P.WARN and P.HIGH are shares of the threat that turns the mob (the
-- game's scaled figure: 100 pulls it).
P.OVER, P.HIGH, P.WARN = 100, 90, 75
-- Pure: the band a share falls in.
function P.Band(pct)
    if type(pct) ~= "number" then return nil end
    if pct >= P.OVER then return "over" end
    if pct >= P.HIGH then return "high" end
    if pct >= P.WARN then return "mid" end
    return "calm"
end
-- Pure: the badge's warning. state: P.State's; pct: your share (nil: hidden); tank: you hold
-- them; behind: the share of whoever is closest behind you (tanking, while it's on you).
--   -> "none" | "yellow" | "red", flash?
--   tanking: red when it's off you or someone has passed you (status 2: they take it at 110%),
--            red when the one behind is at P.HIGH, yellow from P.WARN, else none
--   anyone else: red (flashing) when it's on you, red from P.HIGH (about to pull), yellow when you
--            have more threat than the tank (status 1) or from P.WARN, else none
function P.Look(state, pct, tank, behind)
    if state == "hidden" then return "none", false end
    if tank then
        if state == "lost" or state == "pulling" or state == "losing" then return "red", false end
        local b = type(behind) == "number" and behind or 0
        if b >= P.HIGH then return "red", false end
        if b >= P.WARN then return "yellow", false end
        return "none", false
    end
    if state == "danger" then return "red", true end
    local band = P.Band(pct)
    if band == "over" or band == "high" then return "red", false end
    if band == "mid" or state == "pulling" then return "yellow", false end
    return "none", false
end

P.COLORS = {
    over    = { 1.00, 0.15, 0.15 },
    high    = { 1.00, 0.25, 0.25 },
    mid     = { 1.00, 0.90, 0.20 },
    calm    = { 0.35, 1.00, 0.35 },
    safe    = { 0.35, 1.00, 0.35 },
    losing  = { 1.00, 0.55, 0.10 },
    pulling = { 1.00, 0.90, 0.20 },
    lost    = { 1.00, 0.25, 0.25 },
    danger  = { 1.00, 0.25, 0.25 },
    low     = { 0.75, 0.75, 0.75 },
    hidden  = { 1.00, 1.00, 1.00 },
}

-- Pure: where you stand on one enemy.
--   status: the game's 0 to 3 (3: it's on you; 2: on you, someone has more
--   threat; 1: not on you, you have more than who it's on; 0: not on you),
--   nil when the game hides it. tank: you're the one meant to hold it.
function P.State(status, tank)
    if status == nil then return "hidden" end
    if tank then
        if status >= 3 then return "safe" end
        if status == 2 then return "losing" end
        if status == 1 then return "pulling" end
        return "lost"
    end
    if status >= 2 then return "danger" end
    if status == 1 then return "pulling" end
    return "low"
end

-- Pure: the words. mine: your share (a number, or nil); behind: { name, pct }
-- of whoever is closest behind you while it's on you (or nil).
function P.Text(mine, behind)
    if mine == nil then return "" end
    local text = string.format("%d%%", math.floor(mine + 0.5))
    if behind and behind.pct then
        text = text .. string.format(" · %s %d%%", tostring(behind.name or "?"), math.floor(behind.pct + 0.5))
    end
    return text
end

-- Pure: the one closest behind, from { { name, pct } } (readable numbers only).
function P.Closest(others)
    local best
    for _, o in ipairs(others or {}) do
        if type(o.pct) == "number" and (not best or o.pct > best.pct) then best = o end
    end
    return best
end

-- Are you the one meant to hold them? (A role of Tank, or a bear.)
-- (26.52.88) Every tank class: E.UnitKind knew the role and Bear Form only, so a warrior or paladin who chose no
-- role was taken for a damage dealer. A warrior in Defensive Stance and a paladin with Righteous Fury up hold too.
-- Pure. kind: E.UnitKind's; form: the stance or form you're in; fury: Righteous Fury is up.
function P.Holds(kind, class, form, fury)
    if kind == "tank" then return true end
    if kind == "healer" then return false end
    if class == "WARRIOR" then return form == "Defensive Stance" end
    if class == "PALADIN" then return fury and true or false end
    return false
end
local function isFury(name) return name == "Righteous Fury" end
P.IsFury = isFury   -- (TankHeal.lua asks the same)
P.HOLD_SECS = 1      -- how long an answer is good for (a change of form asks again at once)
local holdAt, holdNow = nil, false
function P.Tanking()
    local E = ns.rotation
    if not (E and E.UnitKind) then return false end
    local now = GetTime()
    if holdAt and now - holdAt < P.HOLD_SECS and now >= holdAt then return holdNow end
    local _, class = UnitClass("player")
    class = A.Safe(class)
    local assigned = A.Safe(UnitGroupRolesAssigned and UnitGroupRolesAssigned("player")) or "NONE"
    local kind = E.UnitKind(class, assigned, A.Safe(UnitPowerType("player")))
    local form = class == "WARRIOR" and A.Form() or nil
    local fury = class == "PALADIN" and kind ~= "tank" and (A.Buff("player", isFury)) or false
    holdAt, holdNow = now, P.Holds(kind, class, form, fury)
    return holdNow
end
-- (26.53.276) A cat who turns bear in a fight: every bar turns round at once, not with the next look. The form's event may come before the
-- power says rage, so either is heard; a look is taken only when the answer has changed.
function P.FormChanged()
    holdAt = nil
    if P.Looking() and P.Tanking() ~= P.drawnAs then P.UpdateAll() end
end
ns:On("UPDATE_SHAPESHIFT_FORM", P.FormChanged)
ns:On("UNIT_DISPLAYPOWER", function(unit) if unit == "player" then P.FormChanged() end end)

-- Shown at all? In a group, or with a pet (alone, everything is on you).
function P.Wanted()
    if not P.On() or not UnitDetailedThreatSituation then return false end
    if cfg().always then return true end
    return ((IsInGroup and IsInGroup()) or UnitExists("pet")) and true or false
end

local function isSecret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- The others in your party and everyone's pets, for "who's behind you" (26.52.88: a hunter's pet growls too).
-- into: a list to fill again. In a raid: nobody (P.bar.Asks says why).
local OTHERS = { "party1", "party2", "party3", "party4", "pet", "partypet1", "partypet2", "partypet3", "partypet4" }
local function others(into)
    local out = into or {}
    wipe(out)
    if IsInRaid and IsInRaid() then return out end
    for _, u in ipairs(OTHERS) do
        if UnitExists(u) then out[#out + 1] = u end
    end
    return out
end
P.Others = others

-- Pure: the share shown (0.35.520: "the threat on nameplates still shows
-- 255%: we fixed the meter, fix the plates"). The same figure as Flow Meters
-- since 0.35.486 (Meters.lua M.ThreatPct): the game's scaled share, where 100
-- is the point the mob turns on you; 100 for whoever it's attacking, never
-- over 100. The plates still showed the other one, the share of the tank's
-- threat, which reads 255 for whoever the mob is on.
--   tanking: it's attacking this unit; scaled, raw: the game's two figures
function P.Share(tanking, scaled, raw)
    if tanking then return 100 end
    local v = tonumber(scaled) or tonumber(raw)
    if not v then return nil end
    return math.max(0, math.min(100, v))
end
-- Pure: the figure to hand on when the game hides them: the scaled one (a
-- hidden raw one would be the 255).
function P.HiddenPick(scaled, raw, hidden)
    if scaled ~= nil or hidden(scaled) then return scaled end
    return raw
end

-- One enemy: { text, state } or nil (you're not on its threat list).
function P.Read(unit, tank)
    local ok, tanking, status, scaled, rawPct = pcall(UnitDetailedThreatSituation, "player", unit)
    if not ok then return nil end
    local readable = not isSecret(scaled) and not isSecret(rawPct) and not isSecret(tanking)
    local pct
    if readable then pct = P.Share(A.Safe(tanking) == true, scaled, rawPct)
    else pct = P.HiddenPick(scaled, rawPct, isSecret) end
    local hiddenStatus = isSecret(status)
    if not hiddenStatus and status == nil then return nil end
    local st = (not hiddenStatus) and status or nil
    local mine = A.Safe(pct)
    if type(mine) ~= "number" then
        -- Hidden: the game writes it where it will; Flow can't say more.
        if pct == nil then return nil end
        local okF, text = pcall(string.format, "%.0f%%", pct)
        return { text = okF and text or pct, state = P.State(st, tank), hidden = true, secret = pct }
    end
    local behind
    if st and st >= 2 then
        local list = {}
        local units = others()
        if #units <= P.CHASERS_MAX then
            for _, u in ipairs(units) do
                local okO, oTanking, oStatus, oScaled, oRaw = pcall(UnitDetailedThreatSituation, u, unit)
                local oPct = P.Share(A.Safe(oTanking) == true, A.Safe(oScaled), A.Safe(oRaw))
                if okO and not isSecret(oStatus) and oStatus ~= nil then
                    list[#list + 1] = { name = A.Safe(UnitName(u)), pct = A.Safe(oPct) }
                end
            end
        end
        behind = P.Closest(list)
    end
    return { text = P.Text(mine, behind), state = P.State(st, tank), value = mine, behind = behind and behind.pct }
end

-------------------------------------------------------------------------------
-- On the nameplates
-------------------------------------------------------------------------------
local plates = {}   -- [unit] = true: the nameplates on screen

-------------------------------------------------------------------------------
-- (0.35.717) "Put a background that looks just like the level number on the default WoW game, but
-- behind our threat numbers, and then just have that thing change colour to represent if, like, you're
-- a tank, you're going to lose aggro, or if you're DPS, you're going to pull aggro." The number sits on
-- a small badge; the badge's colour is the warning, the number stays white to read on it.
--   tanking: none while it's on you, orange when you're losing it, yellow when it's nearly yours, red
--            when it's on someone else
--   anyone else: none well under, yellow from P.MID, orange from P.HIGH (about to pull), red (flashing)
--            when it's on you
-- The badge is the nameplate's own level picture when Flow finds one (P.LevelLook: the texture behind
-- the plate's level number, copied), else a small dark tooltip-style badge; the diagnostics say which.
-------------------------------------------------------------------------------
P.BADGE = {
    none    = { 0.05, 0.05, 0.06, 0.80 },   -- (the level number's own dark)
    yellow  = { 0.80, 0.68, 0.05, 0.90 },
    orange  = { 0.90, 0.42, 0.02, 0.92 },
    red     = { 0.85, 0.08, 0.08, 0.95 },
}
-- Pure: the badge's colour for a look (P.Look's key). -> one of P.BADGE's keys
function P.BadgeKey(key)
    if P.BADGE[key] then return key end   -- (0.35.797: P.Look says it directly)
    if key == "losing" or key == "high" then return "orange" end
    if key == "pulling" or key == "mid" then return "yellow" end
    if key == "lost" or key == "danger" or key == "over" then return "red" end
    return "none"   -- safe, calm, low, hidden
end
P.levelLook = nil   -- what was found on a plate: { texture | atlas, coords, from } (diagnostics)
-- Pure-ish: the picture behind the plate's level number, or nil. regionsOf(frame) -> its regions;
-- childrenOf(frame) -> its child frames; level: the unit's level as text.
function P.FindLevelLook(root, level, regionsOf, childrenOf)
    if not (root and level) then return nil end
    local function walk(f, depth)
        if not f or depth > 3 then return nil end
        local texts, texs = {}, {}
        for _, r in ipairs({ regionsOf(f) }) do
            local okT, kind = pcall(r.GetObjectType, r)
            if okT and kind == "FontString" then texts[#texts + 1] = r
            elseif okT and kind == "Texture" then texs[#texs + 1] = r end
        end
        for _, t in ipairs(texts) do
            local okX, s = pcall(t.GetText, t)
            -- (0.35.798: a plate's text can be secret, and comparing one is blocked and taints:
            -- taint.log, PlateThreat.lua:240. Unwrapped first: a secret is nil.)
            s = okX and ns.api.Safe(s) or nil
            if type(s) == "string" and (s == level or s == "??") then
                for _, tx in ipairs(texs) do
                    local okA, atlas = pcall(function() return tx.GetAtlas and tx:GetAtlas() end)
                    local okF, file = pcall(tx.GetTexture, tx)
                    if (okA and atlas) or (okF and file) then
                        local okC, a, b, c, d, e, g, h, i = pcall(tx.GetTexCoord, tx)
                        return { atlas = okA and atlas or nil, texture = (not (okA and atlas)) and file or nil,
                                 coords = okC and { a, b, c, d, e, g, h, i } or nil, from = f.GetName and f:GetName() or "a plate part" }
                    end
                end
            end
        end
        for _, child in ipairs({ childrenOf(f) }) do
            local got = walk(child, depth + 1)
            if got then return got end
        end
        return nil
    end
    return walk(root, 0)
end
local function levelLookFor(plate, unit)
    if P.levelLook ~= nil then return P.levelLook or nil end
    local level = UnitLevel and A.Safe(UnitLevel(unit))
    local ok, got = pcall(P.FindLevelLook, plate.UnitFrame or plate, level and tostring(level) or nil,
        function(f) return f:GetRegions() end, function(f) return f:GetChildren() end)
    if ok and got then P.levelLook = got
    elseif ok then P.levelLook = false end   -- (looked: none; the dark badge it is)
    return ok and got or nil
end

-- Beside the game's own plate, or past what stands at the right of Flow's (26.53.161: the quest signs).
function P.PlaceBadge(f, plate)
    local own = ns.plateOwn and ns.plateOwn.Of(plate) or false
    if f.beside == own then return end
    f.beside = own
    f:ClearAllPoints()
    if own then f:SetPoint("LEFT", ns.plateSlim.Edge(own, "far"), "RIGHT", 3, 0)
    else f:SetPoint("LEFT", plate, "RIGHT", 2, P.RAISE) end   -- (clear of the level beside the name)
end
local function labelFor(plate, unit)
    if plate.FlowThreat then P.PlaceBadge(plate.FlowThreat, plate) return plate.FlowThreat end
    local f = CreateFrame("Frame", nil, plate)
    f:SetSize(1, P.BADGE_HEIGHT)
    P.PlaceBadge(f, plate)
    f:SetFrameLevel(plate:GetFrameLevel() + 10)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints(f)
    local look = levelLookFor(plate, unit)
    if look and look.atlas and f.bg.SetAtlas then
        f.bg:SetAtlas(look.atlas)
    elseif look and look.texture then
        f.bg:SetTexture(look.texture)
        if look.coords and #look.coords == 8 then f.bg:SetTexCoord(unpack(look.coords)) end
    else
        f.bg:SetColorTexture(1, 1, 1, 1)   -- (tinted below)
        -- (0.35.800) "There's just a big blob in the background ... sometimes it shows a little line
        -- around it ... the line around it made it good." The colour reached past the line, and the
        -- colour bars (frames above it) hid the line. Now the colour sits inside the line (P.INSET),
        -- and the line is on a frame of its own over the bars, so it always shows.
        f.bg:ClearAllPoints()
        f.bg:SetPoint("TOPLEFT", P.INSET, -P.INSET); f.bg:SetPoint("BOTTOMRIGHT", -P.INSET, P.INSET)
        f.edge = CreateFrame("Frame", nil, f, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f.edge:SetAllPoints(f)
        f.edge:SetFrameLevel(f:GetFrameLevel() + P.EDGE_LEVEL)
        if f.edge.SetBackdrop then
            f.edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 })
            f.edge:SetBackdropBorderColor(0.6, 0.6, 0.6, 0.9)
        end
    end
    -- (0.35.797) The number on a frame of its own above the colour bars (P.PaintHidden), which are
    -- frames too and would otherwise cover it.
    f.top = CreateFrame("Frame", nil, f)
    f.top:SetAllPoints(f)
    f.top:SetFrameLevel(f:GetFrameLevel() + P.EDGE_LEVEL + 1)
    f.text = f.top:CreateFontString(nil, "OVERLAY")
    f.text:SetFont(STANDARD_TEXT_FONT, P.FONT_SIZE, "OUTLINE")
    f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    plate.FlowThreat = f
    return f
end
P._LabelFor = labelFor   -- (tests)
-- The badge's colour and width for its words.
function P.PaintBadge(f, key)
    local c = P.BADGE[P.BadgeKey(key)] or P.BADGE.none
    f.bg:SetVertexColor(c[1], c[2], c[3], c[4])
    f.text:SetTextColor(1, 1, 1)
    -- (0.35.729) The width of a hidden number is hidden too: arithmetic on it was blocked ("an attempt to
    -- perform arithmetic on a secret value was blocked because of taint from Flow", taint.log, every
    -- half second). Unwrapped first; when the game won't say, room for three digits.
    local w = ns.api.Safe(f.text:GetStringWidth())
    if type(w) ~= "number" then w = P.HIDDEN_WIDTH end
    f:SetWidth(math.max(P.MIN_WIDTH, w + P.PAD))
    if f.bars then for _, b in ipairs(f.bars) do b:Hide() end end
end
-- (0.35.797: "it's just a little too small. It only fits the number, not the percent sign.") A
-- hidden number's width can't be measured: room for "100%", a little larger all round.
-- (0.35.803) The game measured "100%" in the badge's font at 32.2 (the self-test): 30 was short of it.
P.HIDDEN_WIDTH, P.MIN_WIDTH, P.PAD, P.FONT_SIZE, P.BADGE_HEIGHT = 34, 22, 14, 11, 18
-- (0.35.800) The colour inside the border line; the line above the colour bars (one per level, at
-- most 11: a tank watching four others and a pet), the number above the line.
P.INSET, P.EDGE_LEVEL = 2, 15

-------------------------------------------------------------------------------
-- (0.35.797) Colour when the game hides the numbers. In a fight it hides where you stand ("last
-- number: hidden, hidden by the game"), so the badge stayed dark: a hidden number can be shown but
-- not compared. A status bar can be handed one, though (that's how the game's own health bars take
-- them), and a bar whose range is a hair wide is either empty or full: a bar from 89.9 to 90 is full
-- from 90% up. So the badge is a stack of such bars, each a colour, and the game fills the ones the
-- number reaches: the colour shows without Flow comparing anything.
--   anyone else: yellow full from P.WARN, red over it full from P.HIGH (your own share)
--   tanking: the badge red underneath, covered dark while the mob is on you (your share at 100);
--            over that, for each of the others in your party, yellow from P.WARN and red from P.HIGH
--            (their share: closing on you)
-- Whether the game takes a hidden number this way is learnt at the first try (P.secretBars, in the
-- diagnostics); if it doesn't, the badge stays dark as before.
-------------------------------------------------------------------------------
-- Pure: the bars, bottom first. others: how many others to watch (tanking). -> list of
-- { who = "you" | i, at = threshold, key = P.BADGE key or "cover" }; base: the badge underneath.
function P.HiddenBars(tank, others)
    if not tank then
        return { { who = "you", at = P.WARN, key = "yellow" }, { who = "you", at = P.HIGH, key = "red" } }, "none"
    end
    local list = { { who = "you", at = P.OVER, key = "cover" } }
    for i = 1, others or 0 do
        list[#list + 1] = { who = i, at = P.WARN, key = "yellow" }
        list[#list + 1] = { who = i, at = P.HIGH, key = "red" }
    end
    return list, "red"
end
P.COVER = { 0.05, 0.05, 0.06, 1 }   -- (opaque: no red through it)
P.EDGE = 0.1                         -- a bar's range: from at - EDGE to at
local function barAt(f, i)
    f.bars = f.bars or {}
    local b = f.bars[i]
    if not b then
        b = ns.ui.Bar(f, { area = "threat" })
        b:SetAllPoints(f.bg)
        b:SetFrameLevel(f:GetFrameLevel() + i)
        f.bars[i] = b
    end
    return b
end
P.secretBars = nil   -- nil: not tried yet; true: the game fills them; false: it refused (P.secretBarsWhy)
-- f: the badge; mine: your hidden share; values: others' hidden shares, by index (tanking).
function P.PaintHidden(f, mine, tank, values)
    local list, base = P.HiddenBars(tank, values and #values or 0)
    local function dark()
        local c = P.BADGE.none
        f.bg:SetVertexColor(c[1], c[2], c[3], c[4])
        if f.bars then for _, b in ipairs(f.bars) do b:Hide() end end
    end
    f.text:SetTextColor(1, 1, 1)
    f:SetWidth(math.max(P.MIN_WIDTH, P.HIDDEN_WIDTH + P.PAD))
    if P.secretBars == false then dark() return false end
    local c = P.BADGE[base] or P.BADGE.none
    f.bg:SetVertexColor(c[1], c[2], c[3], c[4])
    local used = 0
    for i, bar in ipairs(list) do
        local b = barAt(f, i)
        local col = bar.key == "cover" and P.COVER or P.BADGE[bar.key]
        b:SetStatusBarColor(col[1], col[2], col[3], col[4])
        b:SetMinMaxValues(bar.at - P.EDGE, bar.at)
        local v = bar.who == "you" and mine or values[bar.who]
        if v == nil then
            b:Hide()
        else
            local ok, err = pcall(b.SetValue, b, v)
            if not ok then
                P.secretBars, P.secretBarsWhy = false, tostring(err)
                ns:Log("threat", "the game won't fill a bar from a hidden threat number: " .. tostring(err))
                dark()
                return false
            end
            b:Show()
        end
        used = i
    end
    if f.bars then for i = used + 1, #f.bars do f.bars[i]:Hide() end end
    P.secretBars = true
    return true
end
-- The others' hidden shares of one enemy, for the tank's bars (a party at most: in a raid, too many).
function P.OthersHidden(unit)
    local out = {}
    for _, u in ipairs(others()) do
        local ok, _, _, scaled = pcall(UnitDetailedThreatSituation, u, unit)
        if ok and scaled ~= nil then out[#out + 1] = scaled end
    end
    return out
end

local function hide(unit)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
    if plate and plate.FlowThreat then plate.FlowThreat:Hide() end
    P.bar.Away(plate)
end

-- (26.52.88) The bar, unless you'd rather have the badge.
function P.Badge() return cfg().badge == true end

-- (26.53.28) An error of Flow's own while drawing: on the problems list as one, once each. Nothing is turned off for it.
function P.Failed(err)
    if P.lastError == tostring(err) then return end
    P.lastError = tostring(err)
    local PR = ns.problems
    if PR and not PR.Caught(P.lastError) then PR.Note("threat bar", "nameplate", P.lastError) end
end
-- The bar on one plate. -> as B.Update; nil too when it failed (the badge for this look, and the bar is tried again at the next)
-- group: who's asked and who the tank is (PlateTank.lua K.now); target: this plate is your target's.
function P.DrawBar(plate, unit, group, target)
    local ok, drawn = pcall(P.bar.Update, plate, unit, group, target)
    if ok then return drawn end
    P.Failed(drawn)
    P.bar.Away(plate)
    return nil
end

P.shown = 0
local function update(unit, wanted, tank, group, target)
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
    if not plate then return end
    local attack = wanted and ns.rotation.Yes(UnitCanAttack("player", unit), false)
    if not (attack and not P.Badge()) then
        P.bar.Away(plate)
    else
        local drawn = P.DrawBar(plate, unit, group, plate == target)
        if drawn ~= nil then
            if plate.FlowThreat then plate.FlowThreat:Hide() end
            if drawn then P.shown = P.shown + 1 end
            return
        end
        -- (This game won't fill a bar from a hidden number: the badge, whose number it does show.)
    end
    local r
    if attack then r = P.Read(unit, tank) end
    if not r then
        if plate.FlowThreat then plate.FlowThreat:Hide() end
        return
    end
    local f = labelFor(plate, unit)
    f.text:SetText(r.text)
    local key, flash = P.Look(r.state, r.value, tank, r.behind)
    if r.hidden then
        -- (0.35.797) Hidden by the game: the bars colour it (P.PaintHidden).
        P.PaintHidden(f, r.secret, tank, tank and P.OthersHidden(unit) or nil)
        flash = false
    else
        P.PaintBadge(f, key)   -- (0.35.717: the badge's colour says it; the number stays white)
    end
    if flash ~= f.flashing and ns.pulse then
        f.flashing = flash
        if flash then ns.pulse.Add(f) else ns.pulse.Remove(f); f:SetAlpha(1) end
    end
    f:Show()
    P.shown = P.shown + 1
    P.lastState, P.lastHidden = r.state, r.hidden and true or false
end

function P.UpdateAll()
    local wanted = P.Wanted()
    local tank = wanted and P.Tanking()
    local group, target
    if wanted and not P.Badge() then
        group = ns.plateTank.Look(tank, (IsInRaid and IsInRaid()) and true or false, GetTime())
        target = C_NamePlate and C_NamePlate.GetNamePlateForUnit("target") or nil
    end
    P.shown, P.drawnAs = 0, tank
    for unit in pairs(plates) do
        local ok, err = pcall(update, unit, wanted, tank, group, target)
        if not ok then P.Failed(err) end
    end
    if group then ns.plateTank.Done() end
end

local ticker
function P.Looking() return ticker ~= nil end       -- (is anything of it to be seen?)
local function stop()
    if ticker then ticker:Cancel(); ticker = nil end
    for unit in pairs(plates) do pcall(hide, unit) end
    P.shown = 0
end
-- (26.53.87) From the moment anyone of yours is on a mob's list, not only once you're in the fight yourself: the look
-- goes round for as long as you fight or a bar shows.
function P.Goes(fighting, shown) return (fighting or shown > 0) and true or false end   -- (pure)
local function round()
    P.UpdateAll()
    if not P.Goes(ns.InFight(), P.shown) then stop() end
end
local function go()
    if not ticker then ticker = ns.perf.NewTicker(P.TICK, round) end
end
-- (26.52.88) The game's own events, gathered: one look for all that came in P.GAP.
local waiting = false
local cost = { cost = 0 }
local function lookNow()
    waiting = false
    if not (ticker or P.Wanted()) then return end
    local was = ticker
    P.UpdateAll()
    if P.Goes(ns.InFight(), P.shown) then
        if not was then P.bar.FightStarts(); go() end
    elseif was then stop() end
end
P.LookNow = lookNow   -- (tests)
function P.Soon()
    if waiting or not (ticker or P.Wanted()) then return end
    waiting = true
    ns.perf.Later(P.GAP, lookNow, cost)
end
-- soon: not in this frame (the one a fight begins in has enough to do).
function P.Start(soon)
    if not P.Wanted() then return end
    if not ticker then P.bar.FightStarts() end
    go()
    if soon then P.Soon() else P.UpdateAll() end
end
ns:On("PLAYER_REGEN_DISABLED", function() P.Start(true) end)
-- (FirstUp.lua: loaded into a fight, nobody says one begins.)
ns:Register("firstUp", "threat bars", { order = 80, free = true, run = function(_, fight, last)
    if fight and ns.db then P.Start() end
    return fight or last
end })
ns:On("PLAYER_REGEN_ENABLED", P.Soon)   -- (the others may still be at it)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    plates[unit] = true
    pcall(hide, unit)   -- (nameplates are handed out again: nothing of the last mob's)
    P.Soon()
end)
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
    plates[unit] = nil
    pcall(hide, unit)
end)
ns:On("UNIT_THREAT_LIST_UPDATE", P.Soon)
ns:On("PLAYER_TARGET_CHANGED", function() if ticker then P.Soon() end end)   -- (which one is the bright one)
-- A cast bar comes and goes under the health bar: that mob's threat bar makes room at once.
local function castChanged(unit)
    if not (unit and plates[unit]) then return end
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit(unit)
    local f = plate and plate.FlowThreatBar
    if not (f and f:IsShown()) then return end
    local ok, err = pcall(P.bar.Place, f, plate, unit, plate == C_NamePlate.GetNamePlateForUnit("target"))
    if not ok then P.Failed(err) end
end
for _, ev in ipairs({ "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    ns:On(ev, castChanged)
end

-------------------------------------------------------------------------------
-- Settings, /flow threat, diagnostics
-------------------------------------------------------------------------------
function P.Set(on)
    cfg().off = (not on) or nil
    if not on then stop() elseif not ticker and ns.InFight() then P.Start() end      -- (ticked in a fight: at once)
    if ns.editPanes then ns.editPanes.Follow() end
end
-- (0.35.799) "It doesn't show the threat thing unless we're in a party ... a way to toggle it on
-- permanently in options." On your own too: every mob is yours (the badge reads 100% on red, the bar is your own green line);
-- with a pet out it already shows. Ticked mid-fight, it starts at once.
function P.Always() return cfg().always == true end
function P.SetAlways(on)
    cfg().always = on and true or nil
    if on and not ticker and P.Wanted() and ns.InFight and ns.InFight() then
        P.Start()
    elseif not on and ticker and not P.Wanted() then
        stop()
    end
end

function P.SetBadge(on)
    cfg().badge = on and true or nil
    if ticker then P.UpdateAll() end
end

-- (Also on the page Nameplates of Flow HUD: PlateThreatSample.lua.)
P.ALONE_TIP = "Alone, every mob you fight is yours and nobody can take it, so the bar is your own green line, growing with your threat. With a pet out it shows anyway."
P.BADGE_TIP = "The way it was before the bar: your own share as a number at the right of the nameplate, on a badge that turns yellow and red. "
    .. "It says 100% for as long as a mob is on you, so it can't show how close the next player is while the game hides the numbers."
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = "Your threat on enemy nameplates", editMode = true,
        note = "(in a group, in a fight)",
        tip = "A thin bar under each enemy's health bar, from the moment anyone in your group fights it.\n"
            .. "The gray band is the other player's threat: whoever has the enemy, or, when that's you, the closest behind you.\n"
            .. "The coloured line through it is yours. Both grow: whoever has the enemy sets the length, on one scale for every enemy; where both ends meet, it turns.\n"
            .. "So the safest to hit is the one with the most bare gray in front of your line; tanking, the shortest needs you next.\n"
            .. "Not tanking: green is fine, yellow is close (75%), red is about to turn on you (90%), or it has.\n"
            .. "Tanking: green is yours, yellow when somebody is close (75%), red when somebody else has it.\n"
            .. "To see each one: /flow hud nameplates. Enemy nameplates must be on (V).",
        get = function() return P.On() end,
        set = function(on) P.Set(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = "Show threat on your own too",
        note = "(not only in a group)",
        tip = P.ALONE_TIP .. " To see how the bar looks: /flow hud nameplates.",
        get = function() return P.Always() end,
        set = function(on) P.SetAlways(on) end,
    })
    ns.settings:AddCheck({
        group = "screen", topic = "combat.plates",
        label = "A small threat badge instead of the bar",
        note = "(at the nameplate's side)",
        tip = P.BADGE_TIP,
        get = function() return P.Badge() end,
        set = function(on) P.SetBadge(on) end,
    })
end

function P.Lines()
    local n = 0
    for _ in pairs(plates) do n = n + 1 end
    local out = { string.format("threat on nameplates: %s; wanted now: %s; you're %s; %d nameplate(s) in view, %d with a number",
        P.On() and "on" or "off", tostring(P.Wanted()) .. (P.Always() and " (on your own too)" or ""), P.Tanking() and "tanking" or "not tanking", n, P.shown) }
    out[#out + 1] = "  threat call: " .. (UnitDetailedThreatSituation and "there" or "missing")
        .. "; last number: " .. (P.lastState and (P.lastState .. (P.lastHidden and ", hidden by the game" or ", readable")) or "none yet")
    if P.lastError then out[#out + 1] = "  last error: " .. P.lastError end
    out[#out + 1] = "  shown as: " .. (P.Badge() and "the badge at the side (your choice)" or P.secretBars == false and "the badge while numbers are hidden (bars refused)" or "the bar")
    for _, l in ipairs(P.bar.Lines()) do out[#out + 1] = l end
    -- (0.35.717) What the badge behind the number copies.
    local L = P.levelLook
    if P.Badge() or L ~= nil then out[#out + 1] = "  the badge: " .. (L == nil and "not drawn yet"
        or L == false and "the plates' level number has no picture of its own found: Flow's dark badge"
        or string.format("the level number's own picture (%s, from %s)", tostring(L.atlas or L.texture), tostring(L.from))) end
    -- (0.35.797) Hidden numbers coloured by bars: does the game allow it?
    out[#out + 1] = "  colour while the game hides the numbers: " .. (P.secretBars == nil and "not tried yet (no hidden number this session)"
        or P.secretBars and "the bars fill"
        or ("refused, only a dark badge with the number: " .. tostring(P.secretBarsWhy)))
    return out
end
ns.commands.threat = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then P.Set(arg == "on") end
    local solo = arg:match("^solo%s+(o[nf]f?)$")
    if solo == "on" or solo == "off" then P.SetAlways(solo == "on") end
    if arg == "badge" or arg == "bar" then P.SetBadge(arg == "badge") end
    if arg == "config" or arg == "sample" then ns.editPanes.Toggle("plates") return end   -- (sample: its name until 26.53.163)
    for i, l in ipairs(P.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow threat on|off   /flow threat config (see each bar, and choose)   /flow threat bar|badge   /flow threat solo on|off (on your own too: " .. (P.Always() and "on" or "off") .. ")")
end
