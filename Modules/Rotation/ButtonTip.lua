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
--
-- (26.53.302) The small icons beside the buttons say a press in the same way, on all four (BT.OverPress): "can we combine
-- them?", of Flow's words for Rip on Shift and the game's own tooltip for it. The spell's own, the press by its key's
-- name and who it goes on, why; with Ctrl, what a click does and how the press is found in a fight.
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
    if n and s.item and not s.spell and not s.label then
        local id = tonumber(tostring(s.item):match("(%d+)"))
        n = id and (BT.ItemName(s) or ns.itemName.Say(id)) or n   -- (never "item:123", while the game hasn't loaded it)
    end
    return n and tostring(n) or nil
end
-- Pure: why, without what the tooltip says already: the step's name, and who it goes on. own: its own tooltip is above.
function BT.Why(s, own)
    local why = type(s) == "table" and s.reason
    if type(why) ~= "string" or why == "" then return nil end
    local on = BT.On(s)
    if on ~= "" then
        for _, tail in ipairs(BT.ON_TAILS) do
            if #why > #tail and why:sub(-#tail) == tail then why = why:sub(1, -#tail - 1) break end
        end
    end
    if (on ~= "" or not own) and why == (BT.Name(s) or "") .. on then return nil end
    return why
end
BT.ON_TAILS = { ", on you", " (on your friendly target, else you)" }   -- (as CareKeys.lua and Queue.lua write them)

-- Pure: what a step does with its item, for under the item's own tooltip, which has its name already:
-- "Equip Test Ring (that slot is empty)" -> "Equip it (that slot is empty)", "Put on your weapon: Test Axe" ->
-- "Put on your weapon". nil: nothing the tooltip doesn't say ("Use Test Horn"), or a spell's step.
function BT.Does(s, name)
    local label = type(s) == "table" and (s.item or s.tipItem) and not s.spell and not s.countdown and s.label
    if type(label) ~= "string" or label == s.reason then return nil end
    local from, to = nil, nil
    if type(name) == "string" and name ~= "" then from, to = label:find(name, 1, true) end
    if not from then return label end
    local before, after = label:sub(1, from - 1), label:sub(to + 1)
    local head = before:match("^(.-):%s*$")
    if after == "" and not (head or before):match("%S%s+%S") then return nil end
    return (head or (before .. "it")) .. after
end
-- Pure: a press's line: "Ctrl + E: Rejuvenation on you". own: the step's own tooltip is above, so its name
-- isn't said again ("Ctrl + E: on you").
function BT.PressLine(head, s, own)
    local what = BT.Name(s) or "?"
    if own then what = BT.Does(s, BT.ItemName(s)) or "" end
    local rest = (what .. BT.On(s)):gsub("^%s+", "")
    return rest ~= "" and (head .. ": " .. rest) or head
end
-- Pure: a press by its key's name: "Shift + MB5". No key yet: whose it is, with b; else "Shift + key".
function BT.PressHead(mod, key, b)
    if not key or key == "" then key = b and ("button " .. b .. "'s key") or "key" end
    return BT.PressName(mod) .. " + " .. key
end
-- The item a step's tooltip is about: the one it uses, or tipItem (an equip step's, whose `item` must stay
-- empty: the press would use it).
function BT.ItemOf(s)
    if type(s) ~= "table" then return nil end
    return tonumber(tostring(s.tipItem or s.item or ""):match("(%d+)"))
end
function BT.ItemName(s)
    local id = BT.ItemOf(s)
    local ok, name = pcall(function() return id and ns.api.ItemInfo(id) end)
    return ok and name or nil
end
-- Draws a step's own tooltip (its spell's, else its item's) into tt. -> true when there is one: something to
-- part Flow's lines from, and the step's name said. Every Flow tooltip about a step asks here.
function BT.Own(tt, s)
    if not (tt and type(s) == "table") then return false end
    local A = ns.api
    local id = s.spell and A and A.SpellInfo and select(4, A.SpellInfo(s.spell))
    local item = BT.ItemOf(s)
    local ok
    if id and tt.SetSpellByID then ok = pcall(tt.SetSpellByID, tt, id)
    elseif item and tt.SetItemByID then ok = pcall(tt.SetItemByID, tt, item) end
    if not ok then return false end
    -- (Asked for isn't drawn: the game can leave it empty. A count it won't say: taken as drawn.)
    local n = tt.NumLines and tt:NumLines()
    n = n and A.Safe(n)
    return type(n) ~= "number" or n > 0
end

-- Pure: the rows. info: { step, presses = { shift, ctrl, alt, more }, key, notes = { text }, more = { text },
-- menu = text, locked = text, ownTip = the step's own tooltip is above }; full: holding Ctrl. -> { { text, r, g, b } | { rule = true } }
function BT.Rows(b, info, full)
    info = info or {}
    local rows = {}
    local function add(text, r, g, bl) rows[#rows + 1] = { text, r or 1, g or 1, bl or 1 } end
    local s = info.step
    rows[#rows + 1] = { rule = true }
    local full1 = info.keyFull or info.key          -- (the key's whole name here, once; short in the presses under it)
    add(string.format("Button %d%s", b, (full1 and full1 ~= "") and (" · " .. full1) or ""), 0.6, 0.6, 0.6)
    -- (0.35.736) A modifier held: what that press casts heads it (its own tooltip is above), and the
    -- key's own spell is named after it: "if I'm holding the modifier, it shows that modifier. If I
    -- let go, it goes back to the default button."
    local held = info.held
    if held and held.step then
        add(BT.PressLine(BT.PressHead(held.mod, info.key), held.step, info.ownTip), 0.4, 1, 0.4)
        local why = BT.Why(held.step, info.ownTip)
        if why then add(why, 1, 1, 1) end
        if held.takes then add(held.takes, 1, 0.82, 0) end
        if s then add("Let go: " .. (BT.Name(s) or "?") .. BT.On(s), 0.8, 0.8, 0.8) end
    elseif s then
        local does = info.ownTip and BT.Does(s, BT.ItemName(s))
        if not info.ownTip then add((BT.Name(s) or "?") .. BT.On(s), 1, 0.82, 0)
        elseif does then add(does, 1, 0.82, 0) end
        -- (Who it goes on isn't said above when the spell's own tooltip is: then the whole of why.)
        local why = info.ownTip and s.reason or BT.Why(s)
        if why then add(why, 1, 1, 1) end
        if info.takes then add(info.takes, 1, 0.82, 0) end   -- (26.53.296: off your mount, out of your form)
    else
        add("Nothing to press right now.", 0.8, 0.8, 0.8)
    end
    if info.locked then add(info.locked, 1, 0.6, 0.3) end
    for _, n in ipairs(info.notes or {}) do add(n, 0.5, 0.8, 1) end
    local hasPresses = false
    for _, p in ipairs(BT.PRESSES) do if info.presses and info.presses[p[1]] then hasPresses = true end end
    if not full then
        if hasPresses or #(info.more or {}) > 0 then add("Hold Ctrl for every press and more", 0.5, 0.5, 0.5) end
        return ns.itemTip.TidyRules(rows, info.ownTip)
    end
    if hasPresses then
        rows[#rows + 1] = { rule = true }
        for _, p in ipairs(BT.PRESSES) do
            local ps = info.presses[p[1]]
            if ps then
                add(string.format("%s: |cffffd200%s|r%s", BT.PressHead(p[1], info.key), BT.Name(ps) or "?", BT.On(ps)), 1, 1, 1)
                local why = BT.Why(ps)
                if why then add("    " .. why, 0.6, 0.6, 0.6) end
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
    return ns.itemTip.TidyRules(rows, info.ownTip)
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

-------------------------------------------------------------------------------
-- (26.53.302) A small icon: one press
-------------------------------------------------------------------------------
-- Pure: what a click on it does, or nil (only a picture). Who, when it isn't who the key's press goes on: over the icon the
-- mouse is over nobody. unit: what a click goes on (ns.ClickUnit).
function BT.ClickWords(s, click, unit)
    if not click then return nil end
    local who = ""
    if unit == "player" and (s.unit == "auto" or s.unit == "mouseover") then who = ", on you"
    elseif s.unit == "mouseover" then who = ", on your friendly target, else you" end
    return "Click: " .. (s.spell and "cast it" or (s.item and "use it" or "the same")) .. who .. "."
end
-- Pure: its rows. info: { step, mod, key (short), b, ownTip, takes, click = the click's words, big = the big icon shows a held
-- press, hinted = the "Hold Ctrl" line is there already }; full: holding Ctrl.
function BT.PressRows(info, full)
    local rows = { { rule = true } }
    local function add(text, r, g, bl) if text then rows[#rows + 1] = { text, r, g, bl } end end
    local s, own = info.step, info.ownTip
    local head = BT.PressHead(info.mod, info.key, info.b)
    if not own then add(BT.Name(s) or "?", 1, 0.82, 0) end
    local on = BT.On(s)
    add(own and BT.PressLine(head, s, true) or (on ~= "" and (head .. ":" .. on)) or head, 1, 0.82, 0)
    add(BT.Why(s, own), 1, 1, 1)
    add(info.takes, 1, 0.82, 0)
    add(info.twice and ns.shownOnce.Words(info.twice) or nil, 0.8, 0.8, 0.8)
    if full then
        add(info.click, 0.8, 0.8, 0.8)
        add("Hold " .. BT.PressName(info.mod) .. (info.big and ": the big icon shows it." or ": this icon is ringed green.") .. " In a fight it stays as it was at the pull.", 0.6, 0.6, 0.6)
    elseif not info.hinted then
        add(ns.itemTip.HINT, 0.5, 0.5, 0.5)
    end
    return ns.itemTip.TidyRules(rows, own)
end
-- Does the tooltip have this line already? (An item's own says "Hold Ctrl for details" itself.)
function BT.Says(tt, text)
    local name = tt.GetName and tt:GetName()
    for i = 1, name and ns.api.Safe(tt:NumLines()) or 0 do
        local fs = _G[name .. "TextLeft" .. i]
        if fs and ns.api.Safe(fs:GetText()) == text then return true end
    end
    return false
end
-- Fills tt for button b's press. click: a click on the icon does it too. full: nil reads Ctrl.
-- twice: the button whose key shows the same now (ShownOnce.lua).
function BT.FillPress(tt, b, mod, s, click, full, twice)
    if full == nil then full = ns.hands.Ctrl() end
    local own = BT.Own(tt, s)
    BT.Write(tt, BT.PressRows({ step = s, mod = mod, b = b, key = ns.buttons.KeyWord(b), ownTip = own, takes = ns.buffCycle.TakesOff(s), twice = twice,
        click = BT.ClickWords(s, click, ns.ClickUnit(s.unit)), big = ns.heldRing.BigOn(), hinted = BT.Says(tt, ns.itemTip.HINT) }, full))
end
-- The mouse over a small icon of button b: what the press casts, or its empty place. The icon's OnEnter calls it, and runs
-- again as Ctrl goes down or up. -> is there something on it?
function BT.OverPress(owner, b, mod, s, click, anchor)
    BT.owner, BT.b = nil, nil
    if not s then ns.emptyPress.PlaceTip(owner, mod, b) return false end
    ns.Tip(owner, anchor or "ANCHOR_BOTTOM")
    BT.FillPress(GameTooltip, b, mod, s, click, nil, owner.flowTwice)
    -- (0.35.784) What's written, before the game shows it: the self-tests tell Flow's part from the game's.
    BT.lastPress = {}
    for k = 1, ns.api.Safe(GameTooltip:NumLines()) or 0 do
        local fs = _G["GameTooltipTextLeft" .. k]
        BT.lastPress[k] = fs and ns.api.Safe(fs:GetText()) or ""
    end
    GameTooltip:Show()
    BT.owner = owner
    return true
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
    local BC = ns.buffCycle
    info.takes = BC.TakesOff(info.step)
    if info.held then info.held.takes = BC.TakesOff(info.held.step) end
    -- The spell's own tooltip first: it's what the button casts (or, a modifier held, what that press casts).
    info.ownTip = BT.Own(tt, info.held and info.held.step or info.step)
    BT.Write(tt, BT.Rows(b, info, full))
    BT.lastFull = full
    return true
end
function BT.Write(tt, rows)
    for _, r in ipairs(rows) do
        if r.rule then tt:AddLine(ns.itemTip.RULE) else tt:AddLine(r[1], r[2], r[3], r[4], true) end
    end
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
        if BT.b then pcall(BT.Show, owner, BT.b) else pcall(owner:GetScript("OnEnter"), owner) end
    end
end)
