-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPreview.lua
-- Hold Ctrl (since 0.35.750 any modifier): all your Flow buttons, as they are (0.35.577; real ones since 0.35.584).
-- Set-up mode (0.35.843): the same, kept up, each button with its number, key and jobs under it.
--
-- "It'd be nice if there was a way to pull up the Flow easy buttons ...
-- holds Control ... drag and drop wherever." Then (0.35.584): "Control is
-- actually a modifier, and so the user will be using that to cast. And so
-- showing this like movement mode where everything's kind of mock is not
-- ideal ... show them actual ... with the real spells that they can cast
-- right now ... if they let go, after a few seconds it just fades away, maybe
-- 2 or 3 seconds."
--
-- Out of a fight, while you hold Ctrl, every Flow button shows, even one
-- hidden because it has nothing to do now: the target button with what its
-- key casts at the pull, the self button with its next buff. They're the real
-- buttons (Ctrl + their key casts as always; Ctrl + drag moves them). Let go
-- and a button with nothing to do goes again after PV.LINGER seconds.
-- Flow Settings, Easy keys turns it off.
-------------------------------------------------------------------------------

local _, ns = ...
local PV = {}
ns.buttonPreview = PV

PV.LINGER = 2.5   -- seconds the buttons stay after you let go of Ctrl

function PV.On() return not (ns.db and ns.db.buttonsPreview == false) end

-- Pure: are the buttons shown? down: Ctrl is held; upFor: seconds since you let go (nil: not let go).
function PV.Showing(down, upFor)
    if down then return true end
    return upFor ~= nil and upFor < PV.LINGER
end

-- Pure (0.35.750): are any of the modifiers held, and you're not typing (Shift for a capital letter in
-- chat doesn't bring the buttons up)?
function PV.AnyHeld(ctrl, shift, alt, typing)
    if typing then return false end
    return (ctrl or shift or alt) and true or false
end
-- Is a text box taking your keys (chat, a search box)?
function PV.Typing()
    local f = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    return f ~= nil
end

-- What button 1 shows while it would be hidden: what its key casts at the pull.
function PV.TargetStep()
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    local ok, spell = pcall(function() return def and def.pullLock and def.pullLock(nil, E) end)
    if not (ok and spell) then return nil end
    return { spell = spell, kind = "damage", reason = "What your key casts at the pull (shown while you hold a modifier)", preview = true }
end

PV.active = false
local upFor
local function begin()
    PV.active = true
    -- The secure buttons hidden with nothing to do: shown (out of a fight only), and their move handles.
    local J = ns.buttons
    local count = J and J.Count() or 1
    local main = _G.FlowCastButton
    if main and not main:IsShown() then main:Show() end
    local selfBtn = _G.FlowBuffButton
    if count >= 2 and selfBtn and not selfBtn:IsShown() and ns.buffButton and ns.buffButton.On and ns.buffButton.On() then selfBtn:Show() end
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end
end
local function finish()
    PV.active = false
    upFor = nil
    -- (Their own ticks hide the ones with nothing to do: Cast.lua, Display.lua, BuffButton.lua.)
end
local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function(_, dt)
    if InCombatLockdown() then
        if PV.active then finish() end
        return
    end
    -- (0.35.750) Any modifier, not only Ctrl: "I'm using Shift to cast a heal and I don't know if I'm doing
    -- the right one because it doesn't show." Moving stays Ctrl's (the handles show only with Ctrl).
    local down = PV.setup or (PV.On() and PV.AnyHeld(IsControlKeyDown(), IsShiftKeyDown(), IsAltKeyDown(), PV.Typing()))
    if down then
        upFor = nil
        if not PV.active then begin() end
    elseif PV.active then
        upFor = (upFor or 0) + dt
        if not PV.Showing(false, upFor) then finish() end
    end
end)
PV._Begin, PV._Finish = begin, finish   -- (tests)

-------------------------------------------------------------------------------
-- (0.35.843) Set-up mode: every button you have shows, out of a fight, with its number, its key and
-- its jobs under it ("one place to set up, on the buttons themselves"). Right-click any of them for
-- its menu (Buttons.lua J.MenuItems). The menu's "Set them up" turns it on and off; a fight ends it.
-------------------------------------------------------------------------------
PV.setup = false
PV.FRAMES = { "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }
local labels = {}
-- Pure: the words under a button in set-up mode. -> title, jobs line
function PV.LabelOf(title, jobs, only)
    return tostring(title), tostring(jobs) .. (only and " (only these)" or "")
end
local function label(b)
    local btn = _G[PV.FRAMES[b] or ""]
    if not btn then return nil end
    local l = labels[b]
    if not l then
        l = CreateFrame("Frame", nil, UIParent)
        l:SetSize(160, 30)
        l.title = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        l.title:SetPoint("TOP", l, "TOP", 0, 0)
        l.jobs = l:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l.jobs:SetPoint("TOP", l.title, "BOTTOM", 0, -1)
        l.jobs:SetWidth(160)
        labels[b] = l
    end
    l:ClearAllPoints()
    l:SetPoint("TOP", btn, "BOTTOM", 0, -4)
    l:SetFrameStrata("HIGH")
    return l
end
-- Writes each button's words (and hides the ones of buttons you don't have).
function PV.Relabel()
    local J = ns.buttons
    local count = J and J.Count() or 1
    for b = 1, #PV.FRAMES do
        local want = PV.setup and J ~= nil and b <= count and not InCombatLockdown()
        local l = want and label(b) or labels[b]
        if l then
            if want then
                local t, j = PV.LabelOf(J.Title(b), J.JobWords(b), J.Only(b))
                l.title:SetText(t)
                l.jobs:SetText(j)
                l:Show()
            else
                l:Hide()
            end
        end
    end
end
-- On or off (out of a fight only: the buttons can't be shown in one).
function PV.SetSetup(on)
    on = on and true or false
    if on and InCombatLockdown() then return false end
    PV.setup = on
    if on and not PV.active then begin() end
    if not on and PV.active then upFor = 0 end   -- (they go a moment later, as after a held key)
    PV.Relabel()
    if on and not (ns.tests and ns.tests.running) then ns:Print("Set-up: every button shows with its jobs. Right-click one to change it; right-click, Set them up again when you're done.") end
    return true
end
PV._Labels = function() return labels end   -- (tests)
ns:On("PLAYER_REGEN_DISABLED", function()
    if PV.setup then PV.setup = false; PV.Relabel() end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "general.windows", window = "buttons", label = "Hold Ctrl, Shift or Alt: show all your Flow buttons",
        note = "(even one with nothing to do now, showing what that key casts; Ctrl + drag moves it)",
        tip = "Out of a fight, while you hold Ctrl, Shift, Alt or Ctrl + Shift every Flow button shows, each with what that press casts, the real ones: the target button with what its key casts at the pull, "
            .. "the self button with its next buff. Ctrl + drag moves a button, Ctrl + wheel sizes it. Let go and a button with nothing to do goes again a moment later.",
        get = function() return PV.On() end,
        set = function(on) ns.db.buttonsPreview = on and true or false end }
end
