-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonPreview.lua
-- Hold Ctrl (since 0.35.750 any modifier): all your Flow buttons, as they are (0.35.577; real ones since 0.35.584).
-- Set-up mode (0.35.843): the same, kept up, each button with its number, key and jobs under it.
-- (0.35.858) Set-up mode is Flow Buttons' edit mode now (ButtonsView.lua, ns.buttonEdit): one switch,
-- the window open. PV.ShowAll is its part here; PV.SetSetup goes through ns.buttonEdit.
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
-- buttons (Ctrl + their key casts as always). Let go and a button with
-- nothing to do goes again after PV.LINGER seconds, its small icons with it
-- (PV.PressesUp: button 1's too, 0.35.858). Moving them is edit mode's now.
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
function PV.Typing() return ns.ui.Typing() ~= nil end

-- What button 1 shows while it would be hidden: what its key casts at the pull.
function PV.TargetStep()
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    local ok, spell = pcall(function() return def and def.pullLock and def.pullLock(nil, E) end)
    -- (0.35.983) A class without a pullLock, or whose rotation is off: the first of its fight order
    -- (FightOrder.lua), the spell the pull locks the key to. It showed nothing for the seven classes.
    if not (ok and spell) and ns.fightOrder and ns.fightOrder.Now then
        local okO, _, lock = pcall(ns.fightOrder.Now)
        ok, spell = okO, okO and lock or nil
    end
    if not (ok and spell) then return nil end
    -- (0.35.881) Not one that would take you out of a form your class has no list for (FormsNoList.lua).
    local FN = ns.formsNoList
    if FN and FN.LockOf then
        local okN, kept = pcall(FN.LockOf, spell)
        if okN and not kept then return nil end
    end
    return { spell = spell, kind = "damage", reason = "What your key casts at the pull (shown while you hold a modifier)", preview = true }
end

PV.active = false
PV.upFor = nil     -- seconds since you let go (nil: not let go, or the buttons aren't up)
-- (0.35.858) Are the small icons beside the buttons up because the buttons are (a modifier held, the
-- moment after you let go, or edit mode)? Every button asks this one: button 1's went the instant a
-- modifier was let go (Display.lua asked "is one held now?") while the others' lingered with their
-- buttons.
function PV.PressesUp() return PV.active == true end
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
    PV.upFor = nil
    -- (Their own ticks hide the ones with nothing to do: Cast.lua, Display.lua, BuffButton.lua.)
end
-- One look: down (a modifier held, or edit mode), dt seconds since the last. (Its own function, so a
-- self-test can step it without holding a key.)
function PV.Step(down, dt)
    if down then
        PV.upFor = nil
        if not PV.active then begin() end
    elseif PV.active then
        PV.upFor = (PV.upFor or 0) + (dt or 0)
        if not PV.Showing(false, PV.upFor) then finish() end
    end
end
function PV.AfterFight()
    local AF = ns.afterFight
    return AF ~= nil and AF.Up() or false
end
-- (0.35.983) Just set up (Flow Buttons' first-time guide): every button you picked shows, out of a fight,
-- until your first fight is over or PV.FRESH_SECS pass, whether or not anything is due on it.
PV.FRESH_SECS = 600
PV.freshUntil = nil
-- Pure: still fresh at now? until: PV.freshUntil.
function PV.FreshAt(untilAt, now) return untilAt ~= nil and now < untilAt end
function PV.Fresh() return PV.FreshAt(PV.freshUntil, GetTime()) end
function PV.SetFresh(on) PV.freshUntil = on and (GetTime() + PV.FRESH_SECS) or nil end
ns:On("PLAYER_REGEN_ENABLED", function() PV.freshUntil = nil end)
-- (26.53.49) The self-test that clicks through that guide left all your buttons up for the ten minutes after a run.
-- (26.53.193) And a test starts with the buttons not up for a modifier, a heal or a fight just over: on 1 Jan you had let go a second or two
-- before one that lets go itself, and its moment after was past your 2.5 s. Yours go on fading after it from where they were. In edit mode they're up.
ns:Register("testAside", "buttons up", {
    of = function() return PV end,
    none = { "freshUntil", "upFor" }, keep = { "active" },
    start = function() PV.active = PV.setup end,
})
local lookNow = ns.perf.SetOnUpdate(CreateFrame("Frame"), function(_, dt)
    if InCombatLockdown() then
        if PV.active then finish() end
        return
    end
    -- (0.35.750) Any modifier, not only Ctrl: "I'm using Shift to cast a heal and I don't know if I'm doing
    -- the right one because it doesn't show." (0.35.858: moving is edit mode's, ns.buttonEdit.)
    -- (0.35.877) And for a while after a fight, while you heal (AfterFight.lua: "keep them up for 5 to 10
    -- seconds after combat; each heal restarts that timer").
    PV.Step(PV.setup or PV.Fresh() or PV.AfterFight() or (PV.On() and PV.AnyHeld(IsControlKeyDown(), IsShiftKeyDown(), IsAltKeyDown(), PV.Typing())), dt)
end, function() return PV.active and 0 or 0.2 end)   -- (26.53.88: every frame only while they show; a key held is told of)
ns:On("MODIFIER_STATE_CHANGED", function() lookNow() end)
PV._Begin, PV._Finish = begin, finish   -- (tests)

-------------------------------------------------------------------------------
-- (0.35.843) Set-up mode: every button you have shows, out of a fight, with its number, its key and
-- its jobs under it ("one place to set up, on the buttons themselves"). Right-click any of them for
-- its menu (Buttons.lua J.MenuItems), click one for its tab. (0.35.858) It's edit mode: it opens with
-- Flow Buttons; closing that window ends it, and so does a fight.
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
-- Edit mode's part here (ns.buttonEdit calls it): every button up with its words, or (off) the empty
-- ones gone at once. Out of a fight only: the buttons can't be shown or hidden in one.
function PV.ShowAll(on)
    on = on and true or false
    if InCombatLockdown() then
        if not on then PV.setup = false; PV.Relabel() end
        return false
    end
    PV.setup = on
    if on then begin() end   -- (again after a count change: a new button 2 shows too)
    if not on and PV.active then finish() end   -- (0.35.858: closing edit mode hides the empty buttons at once)
    if on and ns.extraButtons and ns.extraButtons.Refresh then pcall(ns.extraButtons.Refresh) end   -- (buttons 3 and 4 up first,
    PV.Relabel()
    if ns.RefreshMoveHandles then pcall(ns.RefreshMoveHandles) end                         -- then their words and handles)
    return true
end
-- (Kept for old callers: the one switch is edit mode, ns.buttonEdit.)
function PV.SetSetup(on)
    local BE = ns.buttonEdit
    if not BE then return PV.ShowAll(on) end
    if on then return BE.Enter() end
    BE.Leave()
    return true
end
PV._Labels = function() return labels end   -- (tests)
ns:On("PLAYER_REGEN_DISABLED", function()
    if PV.setup then PV.setup = false; PV.Relabel() end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "general.windows", window = "buttons", part = "looks", short = "Hold Ctrl, Shift or Alt: show all buttons", label = "Hold Ctrl, Shift or Alt: show all your Flow buttons",
        note = "(even one with nothing to do now, showing what that key casts)",
        tip = "Out of a fight, while you hold Ctrl, Shift, Alt or Ctrl + Shift every Flow button shows, the press you'd cast ringed green on each (its spell on the big icon too with \"Show the modifier's spell on the big button\"), the real ones: the target button with what its key casts at the pull, "
            .. "the self button with its next buff. Let go and a button with nothing to do goes again a moment later, its small icons with it. To move them: right-click a button, Flow Edit Mode.",
        get = function() return PV.On() end,
        set = function(on) ns.db.buttonsPreview = on and true or false end }
end
