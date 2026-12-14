-------------------------------------------------------------------------------
-- Flow - Rotation/FightMark.lua
-- The ring on the fight spell to press next (0.35.983).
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
-- Flow Settings, Easy keys; a button's right-click menu, More for the buttons.
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
local FM = {}
ns.fightMark = FM

FM.TICK = 0.2
FM.HOSTS = { "FlowRotationIcon", "FlowBuffButton", "FlowButton3", "FlowButton4" }   -- (buttons 1 to 4's big icons)
FM.OUT = 4       -- pixels the edge stands out round a big icon
FM.THICK = 3
FM.SLOTS = { "key", "shift", "ctrl", "alt", "more" }

function FM.On() return not (ns.db and ns.db.buttonsFightMark == false) end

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

local fightPlan   -- (the plan as the pull set it: nothing changes it in a fight)
-- The fight buttons' presses now. -> { { b, slot, spell } }
function FM.Cells(inCombat)
    local out = {}
    local BP, J = ns.buttonPlan, ns.buttons
    if not (BP and J and J.Count and J.Has) then return out end
    local plan
    if inCombat then
        if not fightPlan then
            local ok, p = pcall(BP.Plan, true)
            fightPlan = ok and p or {}
        end
        plan = fightPlan
    else
        local ok, p = pcall(BP.Plan, false)
        plan = ok and p or {}
    end
    for b = 1, J.Count() do
        if b == 1 or J.Has(b, "fight") then
            local row = plan[b] or {}
            local own = b == 1 and FM.ButtonOne() or nil
            for _, slot in ipairs(FM.SLOTS) do
                local spell
                if own then spell = own[slot] else spell = row[slot] and row[slot].spell end
                if type(spell) == "string" then out[#out + 1] = { b = b, slot = slot, spell = spell } end
            end
        end
    end
    return out
end

-- The edge round a big icon. Made once, out of a fight; Flow's own frame, pinned over the button.
local big = {}
function FM.Big(b)
    if big[b] then return big[b] end
    if InCombatLockdown() then return nil end
    local host = _G[FM.HOSTS[b] or ""]
    if not host then return nil end
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetPoint("TOPLEFT", host, "TOPLEFT", -FM.OUT, FM.OUT)
    f:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", FM.OUT, -FM.OUT)
    f:SetFrameStrata("MEDIUM")
    f:EnableMouse(false)
    local c = ns.pulse and ns.pulse.COLOR or { 1, 0.5, 0 }
    local function edge(p1, p2, w, h)
        local t = f:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], 1)
        t:SetPoint(p1); t:SetPoint(p2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
    end
    edge("TOPLEFT", "TOPRIGHT", nil, FM.THICK)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, FM.THICK)
    edge("TOPLEFT", "BOTTOMLEFT", FM.THICK, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", FM.THICK, nil)
    f:Hide()
    f.host = host
    big[b] = f
    return f
end
FM._Big = function() return big end   -- (tests)

-- Draws it: cell (nil: no ring). Only when it changes, but for a big icon that went away.
local shownKey
function FM.Paint(cell)
    local key = cell and (cell.b .. ":" .. cell.slot) or false
    local changed = key ~= shownKey
    shownKey = key
    FM.shown = cell
    for b = 1, #FM.HOSTS do
        local f = big[b] or (cell and cell.b == b and cell.slot == "key" and FM.Big(b)) or nil
        if f then
            local on = cell ~= nil and cell.b == b and cell.slot == "key" and f.host:IsVisible() and true or false
            if on ~= f:IsShown() then
                f:SetShown(on)
                if ns.pulse then if on then ns.pulse.Add(f) else ns.pulse.Remove(f) end end
            end
        end
    end
    if not changed then return end
    local HR = ns.heldRing
    for name, fn in ns:Each("pressDeck") do
        local ok, entries = pcall(fn)
        if ok and type(entries) == "table" then
            for _, e in ipairs(entries) do
                if e.frame then e.frame.fightNext = (cell ~= nil and e.b == cell.b and e.slot == cell.slot) or nil end
            end
            if HR and HR.PaintDeck then
                local okP, err = pcall(HR.PaintDeck, entries, HR.Mod())
                if not okP then ns:Log("buttons", "fight ring on " .. tostring(name) .. ": " .. tostring(err)) end
            end
        end
    end
end

-- Is there anything to ring for? In a fight, or with an enemy you could attack targeted.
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
    return FM.Pick(FM.Cells(inCombat), FO.Index(), FO.Due, pick)
end

local driver = CreateFrame("Frame")
local acc = 0
ns.perf.SetOnUpdate(driver, function(_, dt)
    acc = acc + dt
    if acc < FM.TICK then return end
    acc = 0
    local ok, cell = pcall(FM.Now)
    if not ok then
        if cell ~= FM.lastError then FM.lastError = cell; ns:Log("buttons", "fight ring: " .. tostring(cell)) end
        cell = nil
    end
    pcall(FM.Paint, cell)
end)
ns:On("PLAYER_REGEN_ENABLED", function() fightPlan = nil end)
ns:On("PLAYER_REGEN_DISABLED", function() fightPlan = nil end)

function FM.Lines()
    local c = FM.shown
    return { string.format("the ring on the fight spell to press next: %s; now on: %s", FM.On() and "on" or "off",
        c and string.format("button %d %s (%s)", c.b, c.slot, tostring(c.spell)) or "nothing")
        .. (FM.lastError and ("; last error: " .. tostring(FM.lastError)) or "") }
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "combat.rotation", window = "buttons",
        label = "Ring the fight spell to press next",
        tip = "In a fight, or with an enemy targeted, the first of your fight spells that could be cast now is ringed in orange on its button: "
            .. "a dot still on your target steps aside, a spell on cooldown waits. Needs \"Fight spells in priority order across your Fight buttons\".",
        synonyms = { "ring", "next spell", "priority", "dots", "highlight" },
        get = function() return FM.On() end,
        set = function(on)
            ns.db.buttonsFightMark = on and true or false
            if not on then pcall(FM.Paint, nil) end
        end }
end
