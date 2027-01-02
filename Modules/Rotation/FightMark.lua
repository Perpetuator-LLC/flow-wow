-------------------------------------------------------------------------------
-- Flow - Rotation/FightMark.lua
-- The sparks on the fight spell to press next (0.35.983 a ring; 0.35.992 the sparks, the one mark that
-- means "press this now, it will cast": see FM.Paint).
--
-- "It's not exactly clear to me what my highest priority is ... I have lots of
-- dots."
--
-- In a fight no press can change what it casts, so your fight spells sit where
-- the pull put them, best first (FightOrder.lua). What changes is which of them
-- is worth pressing: a dot that's still on your target steps aside, a spell on
-- its cooldown or that you can't pay for waits. So, with an enemy targeted or in
-- a fight, the first of the order that could be pressed now is ringed in Flow's
-- "press this" orange, pulsing with the rest (Pulse.lua): on a small icon the
-- same ring Flow's advice has (HeldRing.lua), on a button's big icon an edge
-- round it. One ring at a time, across every button with Fight.
--
-- Where your class has a rotation in use, the ring is on what it picks (so the
-- ring and the advice never point two ways); while it advises something that
-- isn't a fight spell (a heal), there's no ring. Without one, the ring goes by
-- FO.Due alone.
--
-- Only pictures change: textures of Flow's own, and frames of Flow's own pinned
-- over the buttons (as Sheen.lua's), made out of a fight. Nothing a secure
-- button casts, shows or binds is touched, so it's the same in a fight.
-- Flow HUD, Buttons, Fight's options.
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local FM = {}
ns.fightMark = FM

FM.TICK = 0.2
FM.HOSTS = { "FlowRotationIcon", "FlowBuffButton", "FlowButton3", "FlowButton4" }   -- (buttons 1 to 4's big icons)
FM.SLOTS = { "key", "shift", "ctrl", "alt", "more" }

function FM.On()
    if ns.db and ns.db.buttonsFightMark == false then return false end
    return not (ns.fuse and ns.fuse.On and not ns.fuse.On())   -- (0.35.992: the sparks' own switch is this one's too)
end

-- Pure: the press to ring. cells: { { b, slot, spell } }, the fight buttons' presses now;
-- index: { [spell] = place in the order }; due(spell) -> could be pressed now;
-- pick: the spell your rotation picks now (nil: it picks nothing; false: it isn't in use).
--   -> the cell, or nil
function FM.Pick(cells, index, due, pick)
    if pick then
        if not (index and index[pick]) then return nil end   -- (it advises something else: a heal, a buff)
        for _, c in ipairs(cells or {}) do if c.spell == pick then return c end end
        return nil
    end
    local best, bestAt
    for _, c in ipairs(cells or {}) do
        local at = c.spell and index and index[c.spell]
        if at and (not bestAt or at < bestAt) and due and due(c.spell) then best, bestAt = c, at end
    end
    return best
end

-- Button 1's presses as its secure button holds them now (a change of form in a fight writes them
-- there): the truth in any form. Read only.
local B1 = { shift = "heal", ctrl = "ctrl", alt = "emerg", more = "more" }
function FM.ButtonOne()
    local btn = _G.FlowCastButton
    local out = {}
    if not (btn and btn.GetAttribute) then return out end
    if btn:GetAttribute("type") == "spell" then out.key = btn:GetAttribute("spell") end
    for slot, name in pairs(B1) do
        if btn:GetAttribute("*type-" .. name) == "spell" then out[slot] = btn:GetAttribute("*spell-" .. name) end
    end
    return out
end

-- The fight buttons' presses now. -> { { b, slot, spell } }
-- (26.52.115: in a fight, what buttons 2 to 4 are set to, as button 1's are read. It was the pull's plan, so after a
-- change of form the sparks ran on the press the spell had in the form before.)
function FM.Cells(inCombat)
    local out = {}
    local BP, J = ns.buttonPlan, ns.buttons
    if not (BP and J and J.Count and J.Has) then return out end
    local plan = {}
    if not inCombat then
        local ok, p = pcall(BP.Plan, false)
        plan = ok and p or {}
    end
    for b = 1, J.Count() do
        if b == 1 or J.Has(b, "fight") then
            local row = plan[b] or (inCombat and b > 1 and ns.formFollow.Casts(b)) or {}
            local own = b == 1 and FM.ButtonOne() or nil
            for _, slot in ipairs(FM.SLOTS) do
                local spell
                if own then spell = own[slot] else spell = row[slot] and row[slot].spell end
                -- (26.53.315: a press whose spell a key shows has no picture to run round: ShownOnce.lua.)
                if type(spell) == "string" and not ns.shownOnce.Is(b, slot) then out[#out + 1] = { b = b, slot = slot, spell = spell } end
            end
        end
    end
    return out
end

-- (0.35.992) One mark, the sparks (Fuse.lua), on the one press to use next: "the things going around the
-- outside of the button: there are 2 ... keep the sparkly one, and only show it when it's castable ... make
-- it indicate something." 0.35.983 drew an orange edge round a big icon and a gold ring round a small one;
-- the sparks ran on buttons 1 and 2 for "ready", and a glint (Sheen.lua) ran for nothing. Now the sparks
-- mean one thing, on whichever picture holds the spell: press this now, it will cast.
-- Every face a spell can sit on: { ["2:key"] = frame, ["1:shift"] = frame, ... } (the big icons, then every
-- button's small icons from the "pressDeck" registry). Kept a second: the decks build a list each time.
local faces, facesAt = nil, -1
function FM.Faces(now)
    now = now or GetTime()
    if faces and now - facesAt < 1 then return faces end
    local out = {}
    for b, name in ipairs(FM.HOSTS) do
        local host = _G[name]
        if host then out[b .. ":key"] = host end
    end
    for _, fn in ns:Each("pressDeck") do
        local ok, entries = pcall(fn)
        for _, e in ipairs(ok and type(entries) == "table" and entries or {}) do
            if e.frame and e.b and e.slot then out[e.b .. ":" .. e.slot] = e.frame end
        end
    end
    faces, facesAt = out, now
    return out
end
-- Pure: the face the sparks run on. cell: the press to use next (nil: none); visible(frame). -> frame or nil
function FM.FaceFor(cell, all, visible)
    if not cell then return nil end
    local f = all and all[tostring(cell.b) .. ":" .. tostring(cell.slot)] or nil
    if f and (not visible or visible(f)) then return f end
    return nil
end
local function isVisible(f) return f.IsVisible and f:IsVisible() and true or false end
-- Draws it: cell (nil: no sparks anywhere).
function FM.Paint(cell)
    FM.shown = cell
    local F = ns.fuse
    if not (F and ns.PaintFuse) then return end
    local all = FM.Faces()
    local want = FM.FaceFor(cell, all, isVisible)
    local calm = not InCombatLockdown()
    for _, f in pairs(all) do
        -- (Made ahead, out of a fight: a secure button's sparks can't be made in one.)
        if calm and F.Ensure and not f.fuse then pcall(F.Ensure, f) end
        -- (26.53.32: the faces with no sparks, all but one, have nothing to put away.)
        if f == want or (f.fuse and f.fuse:IsShown()) then pcall(ns.PaintFuse, f, f == want, true) end
    end
    FM.face = want
end

-- Is there anything to mark? In a fight, or with an enemy you could attack targeted.
function FM.Wanted(inCombat, enemy) return (inCombat or enemy) and true or false end

function FM.Now()
    local FO = ns.fightOrder
    if not (FM.On() and FO and FO.On and FO.On()) then return nil end
    local inCombat = InCombatLockdown() and true or false
    if not FM.Wanted(inCombat, FO.Enemy()) then return nil end
    local pick = false
    if E.Definition and E:Definition() then
        local s = E.current
        pick = type(s) == "table" and s.spell or nil
        if pick == nil and type(s) == "table" then return nil end   -- (it advises an item or an action)
    end
    local cell = FM.Pick(FM.Cells(inCombat), FO.Index(), FO.Due, pick)
    -- (26.53.315) What Flow advises in a fight and button 1's key can't do, where it isn't a fight spell (a heal): on the press
    -- that has it. It was a second picture of it in button 1's corner.
    if not cell and inCombat and FM.Advised(pick) then cell = ns.shownOnce.CellOf(pick) end
    -- (0.35.992) Only when pressing it will cast: your rotation's pick too waits for its cooldown and its cost.
    if cell and not FM.WillCast(cell.spell, FO.Due) then return nil end
    return cell
end
-- Is this spell advice that button 1's key can't follow in this fight? (E.advice, Display.lua)
function FM.Advised(spell) return spell ~= nil and E.advice ~= nil and E.advice.spell == spell end
-- (26.53.315) Does a button of Flow's have this spell, and get the sparks when it can be cast? Then the corner of button 1
-- needn't show it again (Cast.lua).
function FM.Has(spell)
    local FO = ns.fightOrder
    return FM.On() and FO ~= nil and FO.On() and ns.shownOnce.CellOf(spell) ~= nil
end
-- Pure: will a press of it cast now? due(spell): known, usable, off cooldown, its dot not still on (FO.Due).
function FM.WillCast(spell, due)
    if type(spell) ~= "string" then return false end
    if not due then return true end
    local ok, d = pcall(due, spell)
    return ok and d and true or false
end

local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function()
    local ok, cell = pcall(FM.Now)
    if not ok then
        if cell ~= FM.lastError then FM.lastError = cell; ns:Log("buttons", "fight ring: " .. tostring(cell)) end
        cell = nil
    end
    pcall(FM.Paint, cell)
end, ns.calm.Gap(FM.TICK))

function FM.Lines()
    local c = FM.shown
    return { string.format("the sparks on the fight spell to press next: %s; now on: %s", FM.On() and "on" or "off",
        c and string.format("button %d %s (%s)", c.b, c.slot, tostring(c.spell)) or "nothing")
        .. (FM.lastError and ("; last error: " .. tostring(FM.lastError)) or "") }
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons", part = "fight",
        label = "Sparks on the fight spell to press next",
        tip = "In a fight, or with an enemy targeted, sparks run round the one fight spell to press now, on its button or its small icon: "
            .. "the first of your order that will cast (a dot still on your target steps aside, a spell on cooldown or not paid for waits). The only mark that means \"press this now\". Needs \"Fight spells in priority order across your Fight buttons\".",
        synonyms = { "ring", "next spell", "priority", "dots", "highlight" },
        get = function() return FM.On() end,
        set = function(on)
            ns.db.buttonsFightMark = on and true or false
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.fuse = on and true or false
            if not on then pcall(FM.Paint, nil) end
        end }
end
