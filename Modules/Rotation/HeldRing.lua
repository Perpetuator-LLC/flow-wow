-- (0.35.864) The ring round the small icon a press would cast now, on every Flow button.
--
-- "Button 1 draws a green square around the small icon that pressing it would cast now ... every Flow
-- button should do the same, following the modifiers held." Button 1 had its own ring (Display.lua
-- drawSlot); buttons 2 to 4 had none, so holding Ctrl + Shift lit one button and left the rest. Now there
-- is one path for all of them:
--   HR.Mod()                  what's held now (Queue.lua's reading: one modifier, or Ctrl + Shift)
--   HR.State(slot, mod, adv)  a small icon's state: "held" (its press is down: green), "advised" (Flow says
--                             press it now: gold, pulsing; button 1's, in a fight) or nil
--   HR.Paint(frame, state)    draws it: a ring under the icon and its press name's colour
--   ns:Register("pressDeck", key, fn)  each button's small icons: fn() -> { { slot = "ctrl", frame = f }, ... }
-- MODIFIER_STATE_CHANGED repaints every deck at once (HR.Refresh); each button also paints its own when
-- its spells change. Nothing runs every frame.
--
-- Only textures change (a ring's colour and whether it shows, a font string's colour): never what a secure
-- button casts, so it works the same in a fight.
--
-- Also here: HR.BigMod, the "Show the modifier's spell on the big button" setting (off by default): whether
-- the big icon swaps to the held press's spell, or stays on the key's own and only the ring moves.

local _, ns = ...
local HR = {}
ns.heldRing = HR

HR.GREEN = { 0.4, 1, 0.4 }
HR.LABEL = { 0.85, 0.85, 0.85 }
HR.INSET = 3   -- (the ring stands this far out round the icon, as button 1's always did)

-- What's held now. Its own function, so a test can stand in for it (never for the game's own).
function HR.Mod()
    local Q = ns.queue
    if not (Q and Q.HeldMod) then return nil end
    return Q.HeldMod(IsControlKeyDown and IsControlKeyDown() or false, IsShiftKeyDown and IsShiftKeyDown() or false,
        IsAltKeyDown and IsAltKeyDown() or false)
end

-- Pure: a small icon's state. slot: its press ("shift", "ctrl", "alt", "more"); mod: what's held (HR.Mod);
-- advised: Flow says press it now. A held press wins: it's what your key casts this moment.
function HR.State(slot, mod, advised)
    if mod ~= nil and slot == mod then return "held" end
    if advised then return "advised" end
    return nil
end

-- (The setting: off by default. "Holding Shift makes the main button's icon swap ... confusing.")
function HR.BigOn()
    return ns.db ~= nil and ns.db.buttonsModSwap == true
end
-- Pure (but for the setting): the modifier the big icon follows: the one held with the setting on, else nil.
function HR.BigMod(mod, on)
    if on == nil then on = HR.BigOn() end
    return on and mod or nil
end
function HR.SetBig(on)
    ns.db.buttonsModSwap = on and true or false
    -- (Each button's big icon goes back to its key's own, or to the held press's, at once.)
    HR.Refresh()
    if ns.rotation and ns.rotation.Poke then pcall(ns.rotation.Poke) end
end

-- A ring for one small icon (once, when it's built: out of a fight).
function HR.Make(frame)
    if not frame or frame.ring then return frame and frame.ring end
    local r = frame:CreateTexture(nil, "BACKGROUND", nil, -2)
    r:SetPoint("TOPLEFT", -HR.INSET, HR.INSET); r:SetPoint("BOTTOMRIGHT", HR.INSET, -HR.INSET)
    r:SetColorTexture(HR.GREEN[1], HR.GREEN[2], HR.GREEN[3], 1)
    r:Hide()
    frame.ring = r
    return r
end

-- Draws a small icon's state (only when it changes). label: its press name (a font string), if it has one.
function HR.Paint(frame, state, label)
    if not frame then return end
    local ring = frame.ring or HR.Make(frame)
    label = label or frame.mod or frame.label
    if label and not label.SetTextColor then label = nil end
    if state == frame.ringState then return end
    frame.ringState = state
    local pulse = ns.pulse
    if state == "advised" then
        local c = pulse and pulse.COLOR or { 1, 0.82, 0.1 }
        ring:SetColorTexture(c[1], c[2], c[3], 1); ring:Show()
        if pulse then pulse.Add(ring) end
        if label then label:SetTextColor(c[1], c[2], c[3]) end
    elseif state == "held" then
        if pulse then pulse.Remove(ring) end
        ring:SetColorTexture(HR.GREEN[1], HR.GREEN[2], HR.GREEN[3], 1); ring:Show()
        if label then label:SetTextColor(HR.GREEN[1], HR.GREEN[2], HR.GREEN[3]) end
    else
        if pulse then pulse.Remove(ring) end
        ring:Hide()
        if label then label:SetTextColor(HR.LABEL[1], HR.LABEL[2], HR.LABEL[3]) end
    end
end

-- One deck's icons by what's held: a hidden icon is never ringed. entries: { { slot, frame, label }, ... }
function HR.PaintDeck(entries, mod)
    for _, e in ipairs(entries or {}) do
        local f = e.frame
        if f then
            local up = f.IsShown and f:IsShown() or false
            -- (0.35.992: the fight spell to press next has the sparks, FightMark.lua; 0.35.983 ringed it gold here.)
            HR.Paint(f, up and HR.State(e.slot, mod, f.advised) or nil, e.label)
        end
    end
end

-- Every button's small icons, as what's held is now (mod: given by a test, else read).
function HR.Refresh(mod)
    if mod == nil then mod = HR.Mod() end
    for key, fn in ns:Each("pressDeck") do
        local ok, entries = pcall(fn)
        if ok then
            local okP, err = pcall(HR.PaintDeck, entries, mod)
            if not okP then ns:Log("buttons", "ring on " .. tostring(key) .. ": " .. tostring(err)) end
        end
    end
    -- (Buttons 3 and 4's big icons, when the setting has them follow what's held.)
    local X = ns.extraButtons
    if X and X.PaintMods then pcall(X.PaintMods, mod) end
end

ns:On("MODIFIER_STATE_CHANGED", function() HR.Refresh() end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "general.windows", window = "buttons", part = "looks",
        label = "Show the modifier's spell on the big button",
        tip = "Ticked: while you hold Shift, Ctrl, Alt or Ctrl + Shift, each Flow button's big icon becomes what that press casts. "
            .. "Not ticked: the big icon stays on its key's own spell, and the small icon you'd cast is ringed green on every button.",
        get = function() return HR.BigOn() end,
        set = function(on) HR.SetBig(on) end }
end
