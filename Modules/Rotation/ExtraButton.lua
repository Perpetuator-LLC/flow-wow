-------------------------------------------------------------------------------
-- Flow - Rotation/ExtraButton.lua
-- Buttons 3 and 4 (0.35.555): FlowButton3, FlowButton4.
--
-- "I want to try 3 now ... I'm not sure how we're going to fit a 3rd one in
-- there." A third (and fourth) button, set in Flow Buttons (ButtonsView.lua),
-- that does the jobs given to it (Buttons.lua): buffing your group (a friend
-- you target first, then whoever in your party lacks one) and healing your
-- group: your heal on whoever your mouse is over ("can we have a cast on hover
-- mode? can toggle it?"), or with hover off on a friend you target.
--
-- Like the other two it can't change what it casts in a fight: out of a fight
-- it shows and sets the next thing to do; at the pull it keeps your heal (for
-- the heal job) or nothing (buffs wait for the end of the fight). Where it sits
-- is Flow Buttons' layout: a row under the target button, a column, beside it,
-- or free (Ctrl-drag).
-------------------------------------------------------------------------------

local _, ns = ...
local E = ns.rotation
if not (E and E.Choose) then return end

local X = {}
ns.extraButtons = X

X.SIZE = 52
X.GAP = 8          -- between buttons side by side
X.TICK = 0.25

local function J() return ns.buttons end
local btns, shown = {}, {}
local asking   -- (this module asking for group buffs: the target button's own ask gets none)

-------------------------------------------------------------------------------
-- Where: pure helpers
-------------------------------------------------------------------------------
-- Pure: the row under the target button, left to right. selfIn: the self button
-- is docked in it; side: where the target button's small icons go (the self
-- button keeps to that side, its own icons outside).
function X.RowOrder(count, selfIn, side)
    local order = {}
    if selfIn and side ~= "right" then order[#order + 1] = "self" end
    for b = J().FIRST_EXTRA, count do order[#order + 1] = b end
    if selfIn and side == "right" then order[#order + 1] = "self" end
    return order
end
-- Pure: a member's middle across from the target button's middle.
function X.RowX(order, member, size, gap)
    local n = #order
    local w = n * size + (n - 1) * gap
    for i, m in ipairs(order) do
        if m == member then return -w / 2 + size / 2 + (i - 1) * (size + gap) end
    end
    return 0
end
local function deckSide()
    return (ns.ButtonSide and E.icon and ns.ButtonSide(E.icon)) or "left"
end
local function selfDocked()
    local BB = ns.buffButton
    return BB ~= nil and BB.On() and BB.Docked() and true or false
end
-- The self button's place across in the row (BuffButton.lua BB.Place asks).
function X.SelfX()
    if not J() or J().Layout() ~= "row" or J().Count() < J().FIRST_EXTRA or not selfDocked() then return 0 end
    return X.RowX(X.RowOrder(J().Count(), true, deckSide()), "self", X.SIZE, X.GAP)
end

-- Puts button b where the layout says (out of a fight).
function X.Place(b)
    local btn = btns[b]
    local main = _G.FlowCastButton
    if not btn or InCombatLockdown() then return false end
    local layout = J().Layout()
    btn:ClearAllPoints()
    -- (0.35.560: which layout placed it, in the log: "where did button 3 go?")
    if btn.flowLaid ~= layout then
        btn.flowLaid = layout
        ns:Log("buttons", string.format("button %d placed: %s%s", b, layout, main and "" or " (no target button yet: where it was left)"))
    end
    if layout == "free" or not main then
        btn:SetScale(ns.ClampScale and ns.ClampScale(J().Extra(b).scale or 1) or 1)
        ns.RestorePlace(btn, J().Extra(b), (b - 2) * 64, -230)
        return true
    end
    btn:SetScale(main:GetScale() or 1)
    if layout == "row" then
        local x = X.RowX(X.RowOrder(J().Count(), selfDocked(), deckSide()), b, X.SIZE, X.GAP)
        btn:SetPoint("TOP", main, "BOTTOM", x, -((ns.buffButton and ns.buffButton.DOCK_GAP) or 17))
    elseif layout == "column" then
        local above = (b == J().FIRST_EXTRA) and ((selfDocked() and _G.FlowBuffButton) or main) or btns[b - 1] or main
        btn:SetPoint("TOP", above, "BOTTOM", 0, -((ns.buffButton and ns.buffButton.DOCK_GAP) or 17))
    else   -- beside: away from the target button's small icons
        local nextTo = (b == J().FIRST_EXTRA) and main or btns[b - 1] or main
        if deckSide() == "right" then btn:SetPoint("RIGHT", nextTo, "LEFT", -X.GAP, 0)
        else btn:SetPoint("LEFT", nextTo, "RIGHT", X.GAP, 0) end
    end
    return true
end
function X.PlaceAll()
    if InCombatLockdown() then return end
    if ns.buffButton and ns.buffButton.Place then pcall(ns.buffButton.Place) end
    for b in pairs(btns) do pcall(X.Place, b) end
end

-------------------------------------------------------------------------------
-- What: the jobs on button b
-------------------------------------------------------------------------------
-- Your heal, on whoever your mouse is over (or a friend you target).
function X.HealStep(b)
    local C = ns.cast
    local spell = C and ((C.AnyHeal and C:AnyHeal()) or (C.HealSpell and C:HealSpell()))
    if not spell then return nil end
    local unit = J().HealUnit(b)
    return { spell = spell, kind = "heal", unit = unit, idle = true,
        reason = unit == "mouseover" and "Your heal on whoever your mouse is over (a party frame or the person)" or "Your heal on a friendly player you target, else you" }
end
-- Pure enough: the step for button b now (nil: nothing).
function X.Pick(b, ctx, def)
    local Jm = J()
    local s
    if Jm.Where("group") == b and ctx and def then
        asking = true
        local okF, f = pcall(E.FriendTarget, E, ctx, def)
        local okG, g = pcall(E.GroupBuff, E, ctx, def)
        asking = nil
        s = (okF and f) or (okG and g) or nil
    end
    if not s and Jm.Where("healOthers") == b then s = X.HealStep(b) end
    return s
end

-- Buffing your group, when it's a third button's job: the target button no longer asks.
do
    local gb, ft = E.GroupBuff, E.FriendTarget
    function E:GroupBuff(...)
        if not asking and J() and J().Where("group") >= J().FIRST_EXTRA then return nil end
        return gb(self, ...)
    end
    function E:FriendTarget(...)
        if not asking and J() and J().Where("group") >= J().FIRST_EXTRA then return nil end
        return ft(self, ...)
    end
end

-------------------------------------------------------------------------------
-- The buttons
-------------------------------------------------------------------------------
local function setAction(b, s)
    local btn = btns[b]
    if InCombatLockdown() or not btn then return end
    local text = s and (tostring(s.spell) .. "@" .. tostring(s.unit)) or ""
    if text == btn.flowText then return end
    btn.flowText = text
    for _, a in ipairs({ "type", "spell", "unit" }) do btn:SetAttribute(a, nil) end
    if s and s.spell then
        btn:SetAttribute("type", "spell")
        btn:SetAttribute("spell", s.spell)
        btn:SetAttribute("unit", ns.SecureUnit(s.unit or "player"))
    end
end
local function spellIcon(spell)
    if not spell then return nil end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, spell)
        if ok and t then return t end
    end
    if GetSpellTexture then
        local ok, t = pcall(GetSpellTexture, spell)
        if ok and t then return t end
    end
    return nil
end
local function show(b, s)
    local btn = btns[b]
    btn.flowStep = s
    btn.icon:SetTexture(spellIcon(s and s.spell) or "Interface\\Icons\\INV_Misc_QuestionMark")
    btn.icon:SetDesaturated(s == nil)
    btn:SetAlpha((s and not s.idle) and 1 or 0.55)
    local k = J().KeyOf(b, 1)
    btn.keyText:SetText(k and ns.cast and ns.cast.ShortKey and ns.cast.ShortKey(k) or (k or ""))
end

-- Button b's colour: by its first job (the group's green, a heal's blue).
local function edgeColour(b)
    local T = ns.theme
    if J().Where("group") == b then return T.good end
    return T.user
end

local function build(b)
    local btn = CreateFrame("Button", "FlowButton" .. b, UIParent, "SecureActionButtonTemplate")
    btn:SetSize(X.SIZE, X.SIZE)
    btn:SetFrameStrata("MEDIUM")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    -- (0.35.564) Right-click never casts: it opens the buttons' menu (Buttons.lua).
    btn:SetAttribute("*type2", "macro")
    btn:SetAttribute("*macrotext2", "")
    btn:HookScript("OnClick", function(_, mouse, down)
        if mouse == "RightButton" and not down and not InCombatLockdown() then J().OpenMenu() end
    end)
    local e = ns.ICON_EDGE or 3
    btn.edge = btn:CreateTexture(nil, "BACKGROUND")
    btn.edge:SetPoint("TOPLEFT", -e, e); btn.edge:SetPoint("BOTTOMRIGHT", e, -e)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
    btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.keyText = btn:CreateFontString(nil, "OVERLAY")
    btn.keyText:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    btn.keyText:SetPoint("BOTTOM", btn, "TOP", 0, 2)
    btn:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine((J().ButtonName(b):gsub("^%l", string.upper)), 1, 0.82, 0)
        local jobs = {}
        for _, j in ipairs(J().Jobs()) do if J().Where(j.key) == b then jobs[#jobs + 1] = j.def.name end end
        GameTooltip:AddLine(#jobs > 0 and table.concat(jobs, ", ") or "No jobs: give it some in Flow Buttons (/flow jobs).", 1, 1, 1, true)
        local s = self.flowStep
        if s then GameTooltip:AddLine(tostring(s.spell) .. (s.target and (" on " .. s.target) or "") .. (s.reason and (": " .. s.reason) or ""), 0.8, 0.8, 0.8, true) end
        if J().Where("healOthers") == b then
            GameTooltip:AddLine(J().Hover(b) and "Hover: the heal goes on whoever your mouse is over." or "Hover off: the heal goes on a friendly player you target, else you.", 0.6, 0.8, 1, true)
        end
        GameTooltip:AddLine("Keys, jobs and where it sits: Flow Buttons (/flow jobs).", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btn:Hide()
    btns[b] = btn
    if ns.MoveHandle then
        btn.handle = ns:MoveHandle(btn, { name = "button " .. b, save = function() return J().Extra(b) end,
            fixed = function() return J().Layout() ~= "free" end,
            quiet = function() return J().Layout() ~= "free" end,
            dragVia = function() if J().Layout() ~= "free" then return ns.cast and ns.cast.handle end end })
    end
    if ns.Placed then ns.Placed(btn, function() X.Place(b) end) end
    return btn
end

-------------------------------------------------------------------------------
-- Keys
-------------------------------------------------------------------------------
local owner = CreateFrame("Frame")
local pending
function X.ApplyKeys()
    if InCombatLockdown() then pending = true return end
    pending = nil
    ClearOverrideBindings(owner)
    for b, btn in pairs(btns) do
        if shown[b] then
            for n = 1, 2 do
                local k = J().KeyOf(b, n)
                if k then SetOverrideBindingClick(owner, true, k, btn:GetName(), "LeftButton") end
            end
        end
    end
end

-- Builds, shows or hides each button for the count (out of a fight).
function X.Refresh()
    if not (J() and ns.db) then return end
    if InCombatLockdown() then pending = true return end
    local count = J().Count()
    for b = J().FIRST_EXTRA, J().MAX do
        local on = b <= count
        if on and not btns[b] then build(b) end
        local btn = btns[b]
        if btn then
            shown[b] = on
            btn:SetShown(on)
            if on then
                local c = edgeColour(b)
                btn.edge:SetColorTexture(c[1] or 0.4, c[2] or 0.8, c[3] or 0.4, 0.9)
            end
        end
    end
    X.PlaceAll()
    X.ApplyKeys()
end

-- Out of a fight: what each shows and casts, four times a second.
local ticker = CreateFrame("Frame")
local since = 0
ticker:SetScript("OnUpdate", function(_, dt)
    since = since + dt
    if since < X.TICK then return end
    since = 0
    if InCombatLockdown() or not J() then return end
    local def = E.Definition and E:Definition()
    local ctx = E.lastCtx
    for b, btn in pairs(btns) do
        if shown[b] and btn:IsShown() then
            local ok, s = pcall(X.Pick, b, ctx, def)
            s = ok and s or nil
            setAction(b, s)
            show(b, s)
        end
    end
end)

-- The pull: the heal stays (on whoever your mouse is over); buffs wait for the end of the fight.
ns:On("PLAYER_REGEN_DISABLED", function()
    if not J() then return end
    for b in pairs(btns) do
        if shown[b] then
            local s = (J().Where("healOthers") == b) and X.HealStep(b) or nil
            setAction(b, s)
            show(b, s)
        end
    end
end)
ns:On("PLAYER_REGEN_ENABLED", function() if pending then X.Refresh() end end)
ns:On("PLAYER_ENTERING_WORLD", function() C_Timer.After(0.5, function() pcall(X.Refresh) end) end)

X._Buttons = function() return btns end   -- (tests)
X._Asking = function(on) asking = on end    -- (tests)
