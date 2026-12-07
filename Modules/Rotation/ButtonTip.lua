-------------------------------------------------------------------------------
-- Flow - Rotation/ButtonTip.lua
-- One tooltip for every Flow button (0.35.617).
--
-- "It's a little strange that each of the buttons seems to show a different
-- tooltip ... I don't really know that we need this concept of self and target
-- and casting ... just stick with button 1, button 2, button 3, button 4 ...
-- the spell ... should be the prominent thing ... and then they should have
-- some detailed information about why Flow chose that ... if they hold control
-- ... the user can also hover over all of the things that are being suggested
-- and understand what they are. And if they're in combat, then that tooltip
-- can also work."
--
-- Each button says what it casts (BT.Register(b, fn) -> { step, presses, key,
-- notes, more, menu }); BT.Fill lays it out the same way for all four:
--   the spell's own tooltip, then "Button 1 · Q", why Flow chose it, what the
--   fight holds it to; and "Hold Ctrl for every press and more".
--   Holding Ctrl (or over its move handle): what Shift, Ctrl, Alt and
--   Ctrl + Shift cast and why, what's coming up, and how the presses work.
-- Pressing or letting go of Ctrl over a button redraws it. All of it reads
-- what the buttons already worked out: nothing is chosen again here.
-------------------------------------------------------------------------------

local _, ns = ...
local BT = {}
ns.buttonTip = BT

BT.PRESSES = { { "shift", "Shift" }, { "ctrl", "Ctrl" }, { "alt", "Alt" }, { "more", "Ctrl + Shift" } }
local providers = {}
function BT.Register(b, fn) providers[b] = fn end

-- Pure: who a step goes on, in words ("" for your target's attacks).
function BT.On(s)
    if type(s) ~= "table" or not s.spell then return "" end
    if s.target then return " on " .. s.target end
    if s.unit == "player" then return " on you" end
    if s.unit == "mouseover" then return " on whoever your mouse is over" end
    if s.unit == "auto" then return " on your friendly target, else you" end
    if s.unit == "target" and s.kind and s.kind ~= "damage" then return " on your target" end
    return ""
end
-- Pure: a step's name.
function BT.Name(s)
    if type(s) ~= "table" then return nil end
    local n = s.spell or s.label or s.item
    if n and s.item and not s.spell and not s.label and ns.api and ns.api.ItemInfo then
        local ok, name = pcall(ns.api.ItemInfo, tonumber(tostring(s.item):match("(%d+)")) or s.item)
        if ok and name then n = name end
    end
    return n and tostring(n) or nil
end

-- Pure: the rows. info: { step, presses = { shift, ctrl, alt, more }, key, notes = { text }, more = { text },
-- menu = text, locked = text }; full: holding Ctrl. -> { { text, r, g, b } | { rule = true } }
function BT.Rows(b, info, full)
    info = info or {}
    local rows = {}
    local function add(text, r, g, bl) rows[#rows + 1] = { text, r or 1, g or 1, bl or 1 } end
    local s = info.step
    rows[#rows + 1] = { rule = true }
    add(string.format("Button %d%s", b, (info.key and info.key ~= "") and (" · " .. info.key) or ""), 0.6, 0.6, 0.6)
    -- (0.35.736) A modifier held: what that press casts heads it (its own tooltip is above), and the
    -- key's own spell is named after it: "if I'm holding the modifier, it shows that modifier. If I
    -- let go, it goes back to the default button."
    local held = info.held
    if held and held.step then
        local key = (info.key and info.key ~= "") and info.key or "key"
        add(string.format("%s + %s: %s%s", BT.PressName(held.mod), key, BT.Name(held.step) or "?", BT.On(held.step)), 0.4, 1, 0.4)
        if held.step.reason then add(held.step.reason, 1, 1, 1) end
        if s then add("Let go: " .. (BT.Name(s) or "?") .. BT.On(s), 0.8, 0.8, 0.8) end
    elseif s then
        if not info.ownTip then add(BT.Name(s) .. BT.On(s), 1, 0.82, 0) end
        if s.reason then add(s.reason, 1, 1, 1) end
    else
        add("Nothing to press right now.", 0.8, 0.8, 0.8)
    end
    if info.locked then add(info.locked, 1, 0.6, 0.3) end
    for _, n in ipairs(info.notes or {}) do add(n, 0.5, 0.8, 1) end
    local hasPresses = false
    for _, p in ipairs(BT.PRESSES) do if info.presses and info.presses[p[1]] then hasPresses = true end end
    if not full then
        if hasPresses or #(info.more or {}) > 0 then add("Hold Ctrl for every press and more", 0.5, 0.5, 0.5) end
        return rows
    end
    if hasPresses then
        rows[#rows + 1] = { rule = true }
        for _, p in ipairs(BT.PRESSES) do
            local ps = info.presses[p[1]]
            if ps then
                local key = (info.key and info.key ~= "") and (p[2] .. " + " .. info.key) or (p[2] .. " + key")
                add(string.format("%s: |cffffd200%s|r%s", key, BT.Name(ps) or "?", BT.On(ps)), 1, 1, 1)
                if ps.reason then add("    " .. ps.reason, 0.6, 0.6, 0.6) end
            end
        end
    end
    if #(info.more or {}) > 0 then
        rows[#rows + 1] = { rule = true }
        for _, m in ipairs(info.more) do add(m, 0.8, 0.8, 0.8) end
    end
    rows[#rows + 1] = { rule = true }
    add("Hold Shift, Ctrl, Alt or Ctrl + Shift and the icon shows what that press casts. In a fight every press "
        .. "is set at the pull and stays for the fight, so you can learn where each one is.", 0.6, 0.6, 0.6)
    if info.menu then add(info.menu, 0.6, 0.6, 0.6) end
    return rows
end

-- Pure: a press's name ("Ctrl", "Ctrl + Shift").
function BT.PressName(mod)
    for _, p in ipairs(BT.PRESSES) do if p[1] == mod then return p[2] end end
    return tostring(mod)
end
-- Pure: the press held over a button, as info.held ({ mod, step }), or nil (none held, or it casts nothing).
function BT.Held(info, mod)
    local s = mod and type(info) == "table" and info.presses and info.presses[mod]
    return s and { mod = mod, step = s } or nil
end
-- What's held now (Queue.lua's reading: one modifier, or Ctrl + Shift together). Its own function so a
-- test can stand in for it.
function BT.HeldNow()
    local Q = ns.queue
    if not (Q and Q.HeldMod) then return nil end
    return Q.HeldMod(IsControlKeyDown and IsControlKeyDown() or false, IsShiftKeyDown and IsShiftKeyDown() or false,
        IsAltKeyDown and IsAltKeyDown() or false)
end
-- Fills a tooltip for button b (full: every press; nil: by Ctrl).
function BT.Fill(tt, b, full)
    local fn = providers[b]
    local okI, info = pcall(function() return fn and fn() end)
    info = okI and info or {}
    if full == nil then full = IsControlKeyDown and IsControlKeyDown() or false end
    info.held = BT.Held(info, BT.HeldNow())
    -- The spell's own tooltip first: it's what the button casts (or, a modifier held, what that press casts).
    local s = info.held and info.held.step or info.step
    local A = ns.api
    local id = s and s.spell and A and A.SpellInfo and select(4, A.SpellInfo(s.spell))
    local item = s and s.item and tonumber(tostring(s.item):match("(%d+)"))
    if id and tt.SetSpellByID then tt:SetSpellByID(id); info.ownTip = true
    elseif item and tt.SetItemByID then tt:SetItemByID(item); info.ownTip = true end
    local rule = ns.itemTip and ns.itemTip.RULE or " "
    for _, r in ipairs(BT.Rows(b, info, full)) do
        if r.rule then tt:AddLine(rule) else tt:AddLine(r[1], r[2], r[3], r[4], true) end
    end
    BT.lastFull = full
    return true
end

-- A Flow button's OnEnter: its tooltip.
function BT.Show(owner, b, anchor)
    ns.Tip(owner, anchor or "ANCHOR_RIGHT")
    pcall(BT.Fill, GameTooltip, b)
    -- (0.35.784) Lines Flow put in, before the game shows it: the self-test tells Flow's part from the game's.
    BT.lastLines = GameTooltip.NumLines and GameTooltip:NumLines() or nil
    GameTooltip:Show()
    BT.owner, BT.b = owner, b
end
function BT.Hide(owner)
    if BT.owner == owner then BT.owner, BT.b = nil, nil end
    GameTooltip:Hide()
end
-- A modifier pressed or let go over a button: drawn again (Ctrl: short or full; any of them: the press
-- that heads it).
BT.MOD_KEYS = { LCTRL = true, RCTRL = true, LSHIFT = true, RSHIFT = true, LALT = true, RALT = true }
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if not BT.MOD_KEYS[key] then return end
    local owner = BT.owner
    if owner and GameTooltip:IsShown() and GameTooltip:GetOwner() == owner then
        pcall(BT.Show, owner, BT.b)
    end
end)
