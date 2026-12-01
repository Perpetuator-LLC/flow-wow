-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPreview.lua
-- Hold Ctrl: every Flow button, fully lit, to see and move (0.35.577).
--
-- "It'd be nice if there was a way to pull up the Flow easy buttons ...
-- hitting the modifier could just show them for a quick second, kind of fade
-- it out really faint, and then if the user holds Control and goes and clicks
-- on them ... drag and drop wherever. And we want to show all the elements ...
-- with some mock data while they're moving them, so that they can see what
-- it's going to look like in different situations when everything's fully
-- lit up."
--
-- Out of a fight, holding Ctrl (Flow's move key) a moment: over each of your
-- Flow buttons a faint picture of it with every press lit (the key and Shift,
-- Ctrl, Alt, Ctrl + Shift beside it), filled with the spells Flow's plan
-- would put there now (ButtonPlan.lua). A button hidden because it has
-- nothing to do (the self button) shows too, so its move handle comes up
-- (MoveHandle.lua: Ctrl + drag moves it, Ctrl + wheel sizes it). Let go and
-- the pictures fade. Only pictures: nothing here is a secure button, nothing
-- is cast. Flow Settings, Easy keys turns it off.
-------------------------------------------------------------------------------

local _, ns = ...
local PV = {}
ns.buttonPreview = PV

PV.HOLD = 0.3        -- seconds Ctrl is held before the pictures come up fully
PV.FAINT = 0.25      -- a quick press of Ctrl: just a faint flash ("show them for a quick second ... really faint")
PV.SHOWN = 0.6       -- their strength while you hold Ctrl
PV.FADE = 1.2        -- seconds they take to fade once you let go
PV.SIZES = { 36, 30, 25, 22 }
PV.MODS = { "SHIFT", "CTRL", "ALT", "C+S" }
-- (0.35.580: button 1 by its picture, FlowRotationIcon: the secure FlowCastButton under it isn't always
-- shown, and the preview left the target button out.)
PV.FRAMES = { [1] = "FlowRotationIcon", [2] = "FlowBuffButton", [3] = "FlowButton3", [4] = "FlowButton4" }

function PV.On() return not (ns.db and ns.db.buttonsPreview == false) end

-- Pure: how strong the pictures are. held: seconds Ctrl has been down (nil: up);
-- since: seconds since it went up after showing (nil: they weren't shown).
function PV.Alpha(held, since)
    if held then
        if held < PV.HOLD then return PV.FAINT end
        return PV.SHOWN
    end
    if since and since < PV.FADE then return (PV.peak or PV.SHOWN) * (1 - since / PV.FADE) end
    return 0
end

-- Pure: the themes the plan is drawn with for each button (the target and self buttons as
-- they are today: attacks, and heals; buttons 3 and 4 their own).
function PV.Themes(count, themeOf)
    local out = {}
    for b = 1, count do
        out[#out + 1] = { b = b, theme = (b == 1 and "attack") or (b == 2 and "heal") or themeOf(b) }
    end
    return out
end

-------------------------------------------------------------------------------
-- The pictures
-------------------------------------------------------------------------------
local ghosts = {}
local function iconOf(s)
    if not s then return nil end
    if s.icon then return s.icon end
    if s.spell then
        if C_Spell and C_Spell.GetSpellTexture then
            local ok, t = pcall(C_Spell.GetSpellTexture, s.spell)
            if ok and t then return t end
        end
        if GetSpellTexture then
            local ok, t = pcall(GetSpellTexture, s.spell)
            if ok and t then return t end
        end
    end
    local id = s.item and tonumber(tostring(s.item):match("(%d+)"))
    return id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))) or nil
end
local function ghostFor(b)
    local g = ghosts[b]
    if g then return g end
    g = CreateFrame("Frame", nil, UIParent)
    g:SetFrameStrata("HIGH")
    g:EnableMouse(false)
    g.edge = g:CreateTexture(nil, "BACKGROUND")
    g.edge:SetPoint("TOPLEFT", -3, 3); g.edge:SetPoint("BOTTOMRIGHT", 3, -3)
    g.edge:SetColorTexture(1, 0.82, 0.25, 0.9)
    g.icon = g:CreateTexture(nil, "ARTWORK")
    g.icon:SetAllPoints()
    g.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    g.name = g:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    g.name:SetPoint("TOP", g, "BOTTOM", 0, -3)
    g.deck = {}
    for i, sz in ipairs(PV.SIZES) do
        local d = CreateFrame("Frame", nil, g)
        d:SetSize(sz, sz)
        d.tex = d:CreateTexture(nil, "ARTWORK")
        d.tex:SetAllPoints()
        d.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        d.mod = d:CreateFontString(nil, "OVERLAY")
        d.mod:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(sz * 0.3)), "OUTLINE")
        d.mod:SetPoint("BOTTOM", d, "TOP", 0, 1)
        d.mod:SetText(PV.MODS[i])
        g.deck[i] = d
    end
    g:Hide()
    ghosts[b] = g
    return g
end
-- Lays one out over its button, filled with a plan row.
local function fill(b, btn, row)
    local g = ghostFor(b)
    g:ClearAllPoints()
    g:SetAllPoints(btn)
    g:SetScale(1)
    local BP = ns.buttonPlan
    local list = BP and BP.List(row) or {}
    g.icon:SetTexture(iconOf(list[1]) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local J = ns.buttons
    g.name:SetText(string.format("%s%s", J and J.ButtonName and (J.ButtonName(b):gsub("^%l", string.upper)) or ("Button " .. b),
        b == 1 and "  (Ctrl + drag: move it; Ctrl + wheel: its size)" or ""))
    local side = ns.ButtonSide and ns.ButtonSide(btn) or "left"
    local prev
    for i, d in ipairs(g.deck) do
        d.tex:SetTexture(iconOf(list[i + 1]) or "Interface\\Icons\\INV_Misc_QuestionMark")
        d.tex:SetDesaturated(list[i + 1] == nil)
        d:ClearAllPoints()
        if side == "right" then
            if prev then d:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 6, 0) else d:SetPoint("BOTTOMLEFT", g, "BOTTOMRIGHT", 10, 0) end
        else
            if prev then d:SetPoint("BOTTOMRIGHT", prev, "BOTTOMLEFT", -6, 0) else d:SetPoint("BOTTOMRIGHT", g, "BOTTOMLEFT", -10, 0) end
        end
        prev = d
    end
end

-- The plan for every button, as it would be now (for the pictures only).
function PV.Plan()
    local J, BP = ns.buttons, ns.buttonPlan
    if not (J and BP) then return {} end
    local ok, cands = pcall(BP.Candidates, false)
    if not ok then return {} end
    return BP.Allocate(cands, PV.Themes(J.Count(), J.Theme), {})
end

-------------------------------------------------------------------------------
-- Holding Ctrl
-------------------------------------------------------------------------------
PV.active = false
local held, since, plan
local function setAlpha(a)
    for _, g in pairs(ghosts) do
        g:SetAlpha(a)
        if a <= 0 then g:Hide() end
    end
end
local planAt = -10
local function begin()
    PV.active = true
    -- (The plan once every 2 s at most: Ctrl goes down often.)
    if not plan or GetTime() - planAt > 2 then plan, planAt = PV.Plan(), GetTime() end
    local J = ns.buttons
    local count = J and J.Count() or 1
    -- The self button, hidden with nothing to do: shown, so it can be moved (its tick leaves it while this lasts).
    local selfBtn = _G.FlowBuffButton
    if count >= 2 and selfBtn and not selfBtn:IsShown() and ns.buffButton and ns.buffButton.On and ns.buffButton.On() and not InCombatLockdown() then
        selfBtn:Show()
        if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end   -- (its handle, for Ctrl + drag)
    end
    for b = 1, math.min(count, 4) do
        local btn = _G[PV.FRAMES[b]]
        if btn and btn:IsShown() then
            local ok = pcall(fill, b, btn, plan[b])
            if ok then ghosts[b]:Show() end
        end
    end
end
local function finish()
    PV.active = false
    for _, g in pairs(ghosts) do g:Hide() end
    -- (The self button, if shown for this: its own tick hides it again when it has nothing to do.)
end
local driver = CreateFrame("Frame")
driver:SetScript("OnUpdate", function(_, dt)
    local down = PV.On() and ns.MoveKeyDown and ns.MoveKeyDown() and not InCombatLockdown()
    if down then
        held = (held or 0) + dt
        since = nil
        if not PV.active then begin() end
    elseif held then
        PV.peak = PV.Alpha(held, nil)   -- (fades from where it was: faint after a quick press)
        held = nil
        since = PV.active and 0 or nil
    elseif since then
        since = since + dt
    end
    if InCombatLockdown() and (PV.active or since) then finish(); since = nil; return end
    local a = PV.Alpha(held, since)
    if PV.active then
        setAlpha(a)
        if a <= 0 then finish(); since = nil end
    end
end)
PV._Begin, PV._Finish = begin, finish   -- (tests)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", label = "Hold Ctrl: see all your Flow buttons to move them",
        note = "(every press lit, with the spells Flow would put there)",
        tip = "Out of a fight, hold Ctrl a moment: a picture of every Flow button with its key and Shift, Ctrl, Alt and Ctrl + Shift lit, "
            .. "even a button that's hidden with nothing to do. Ctrl + drag moves a button, Ctrl + wheel sizes it. Let go and they fade.",
        get = function() return PV.On() end,
        set = function(on) ns.db.buttonsPreview = on and true or false end }
end
