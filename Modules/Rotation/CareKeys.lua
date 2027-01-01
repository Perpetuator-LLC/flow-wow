-- The second key: heals and potions, with modifiers of their own.
--
-- "Perhaps we should have two target buttons, two key binds: one is heals and
-- pots, the other is attacks. If both had their hotkey with all their
-- modifiers we can fit quite a few things: ten different casts." (0.35.206)
--
-- Flow already has a second button with its own key: the self button
-- (BuffButton.lua, a contributor's: `/flow buffbutton on`, `/flow buffkey
-- <key>`). This file gives that key the same four modifiers Flow's key has,
-- for looking after yourself:
--
--   the key      out of a fight: your next buff, bandage or food, as before;
--                in a fight: your quickest heal, on you
--   SHIFT        your other heal (Healing Touch: the big, slow one)
--   CTRL         your heal over time (Rejuvenation)
--   ALT          your healthstone or healing potion
--   C+S          your best bandage; without one, your cure (Cure Poison...)
--
-- All set before the pull, like Flow's key: the game lets nothing change in
-- a fight. Little icons left of the self button show what each press casts.
-- Flow's own key is untouched (Shift + key still heals, Alt is still your
-- potion): the same heal on both keys does no harm, and nothing you're used
-- to moves. Freeing those two presses of Flow's key for attacks is the next
-- step, once this has been played.
--
-- "Heals and potions on the self button's key" (Flow Settings, Your easy
-- key) turns it off. /flow carekeys says what each press is set to.

local _, ns = ...
local A, E = ns.api, ns.rotation
local BB = ns.buffButton
if not (A and E and BB) then return end

local K = {}
ns.careKeys = K

K.SLOTS = { "shift", "ctrl", "alt", "more" }   -- (the order of the icons, as beside Flow's own: Shift nearest, 0.35.227)
K.MODS = { shift = { "SHIFT" }, ctrl = { "CTRL" }, alt = { "ALT" }, more = { "CTRL", "SHIFT" } }
K.LABEL = { shift = "SHIFT", ctrl = "CTRL", alt = "ALT", more = "C+S" }
K.NAME = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }
K.BUTTON = ns.emptyPress.SLOT   -- (26.53.23: buttons 3 and 4 have the same: EmptyPress.lua)
-- The icons' sizes, nearest the button first: the same as beside Flow's icon
-- ("make the self button look much like the target button and its additional
-- icons", 0.35.209).
K.SIZES = { 36, 30, 25, 22 }

local function cfg()
    ns.db.buffButton = ns.db.buffButton or {}
    return ns.db.buffButton
end
function K.Wanted() return cfg().care ~= false end
-- On: the self button is on, has a key, and this isn't switched off.
-- (0.35.587: and when you gave button 2 a theme, its presses are the plan's whatever the heal setting.)
local function themed() return ns.buttons ~= nil and ns.buttons.Planned ~= nil and ns.buttons.Planned(2) end   -- (0.35.603: or Best first)
function K.Active() return BB.On() and #BB.Keys() > 0 and (K.Wanted() or themed()) end

-- The heal and the potion have left Flow's own key (0.35.207: "yes, move
-- them"): Shift + Flow's key and Alt + Flow's key are attacks, and looking
-- after yourself is this key's. Only while this key is active; "Flow's key
-- keeps its heal and potion" in Flow Settings puts them back on both.
function K.Moved() return K.Active() and cfg().keepOnMain ~= true end

-- Pure: the key with a slot's modifiers, in the game's order.
--   K.KeyFor("E", "more") -> "CTRL-SHIFT-E"; a key that already uses one: nil.
function K.KeyFor(key, slot, modKey)
    modKey = modKey or (ns.cast and ns.cast.ModKey)
    if not modKey then return nil end
    for _, mod in ipairs(K.MODS[slot] or {}) do
        key = key and modKey(key, mod)
    end
    return key
end

-- Pure: what each press casts.
--   o.quick      your quickest heal (what Shift + Flow's key casts)
--   o.heals      your heals you know, in the class's order
--   o.hots       your heals over time you know
--   o.emergency  "item:123": healthstone or healing potion (nil: none)
--   o.bandage    "item:123": your best bandage (nil: none)
--   o.cures      your cures you know (Cure Poison, Remove Curse...)
-- -> { key, shift, ctrl, alt, more }: each a step or nil.
function K.Plan(o)
    o = o or {}
    -- (0.35.565: on a friendly target, else you; on hover, whoever your mouse is over: Buttons.lua J.HealUnit.)
    local healUnit = ns.buttons and ns.buttons.HealUnit(2) or "player"
    local function heal(spell, why) return spell and { spell = spell, kind = "heal", unit = healUnit, reason = why } or nil end
    local plan = { key = heal(o.quick, "Your quickest heal, on you") }
    local used = {}
    if o.quick then used[o.quick] = true end
    for _, hot in ipairs(o.hots or {}) do
        if not used[hot] then
            plan.ctrl = heal(hot, "Your heal over time, on you")
            used[hot] = true
            break
        end
    end
    for _, spell in ipairs(o.heals or {}) do
        if not used[spell] then
            plan.shift = heal(spell, "Your other heal, on you")
            used[spell] = true
            break
        end
    end
    if o.emergency then
        plan.alt = { item = o.emergency, kind = "emergency", reason = "Your healthstone or healing potion" }
    end
    if o.bandage then
        plan.more = { item = o.bandage, kind = "bandage", unit = "player", reason = "Your best bandage, on you" }
    elseif o.cures and o.cures[1] then
        plan.more = { spell = o.cures[1], kind = "dispel", unit = "player", reason = "Your cure, on you" }
    end
    -- (0.35.729) Every heal you know has a press. "Healing Touch just disappears from my bars. That's
    -- unacceptable": with Rejuvenation on the key (it's your only heal over time), Ctrl found no other
    -- heal over time and stayed empty, Shift took Regrowth, and Healing Touch had nowhere to go. A heal
    -- left over takes the first empty press, Shift and Ctrl first.
    local left = {}
    for _, list in ipairs({ o.heals or {}, o.hots or {} }) do
        for _, spell in ipairs(list) do
            if not used[spell] then left[#left + 1] = spell; used[spell] = true end
        end
    end
    for _, slot in ipairs({ "shift", "ctrl", "alt", "more" }) do
        if #left == 0 then break end
        if not plan[slot] then plan[slot] = heal(table.remove(left, 1), "Your other heal, on you") end
    end
    return plan
end

-- An item took the button, and the spell it pushed off isn't on any press:
-- that spell goes on the first press and the rest move one along; the last,
-- the least likely to be needed, drops off (0.35.394: "it should just move
-- down ... it may shift the smallest icon out, and that's okay"). Out of a
-- fight only: at the pull the presses are back as they always are, so Shift
-- is your other heal in every fight.
-- Pure: plan: { key, shift, ctrl, alt, more }; extra: the pushed-off step.
-- -> the plan to use, and whether it moved anything
function K.Shift(plan, extra)
    if not (type(plan) == "table" and type(extra) == "table" and extra.spell) then return plan, false end
    for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
        local s = plan[slot]
        if s and s.spell == extra.spell then return plan, false end     -- (a press casts it already)
    end
    local row = { { spell = extra.spell, unit = extra.unit or "player", kind = extra.kind or "buff",
                    reason = "What your self button showed before the item on it now", moved = true } }
    for _, slot in ipairs(K.SLOTS) do
        if plan[slot] then row[#row + 1] = plan[slot] end
    end
    local out = { key = plan.key }
    for i, slot in ipairs(K.SLOTS) do out[slot] = row[i] end
    return out, true
end

-- Nothing twice (0.35.519). "When the self button suggests a bandage, it
-- still leaves it on the very end, under the Ctrl + Shift press: it
-- shouldn't have it on there twice ... what I'd like to see is that all of
-- the ones that are my heals, like Regrowth and Healing Touch and
-- Rejuvenation, are all moving down, and then I can just use my modifier
-- keys." Out of a fight, when the button itself shows what one of its
-- presses casts: that press is given up, and the rest close up from the
-- front, your quickest heal first (out of a fight it isn't on the button),
-- then the others in their usual order.
-- Pure: are two steps the same thing to cast or use?
function K.Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return false end
    if a.item ~= nil and a.item == b.item then return true end
    return a.spell ~= nil and a.spell == b.spell
end
-- Pure: plan: { key, shift, ctrl, alt, more }; main: what the button shows.
-- -> the plan to use, and whether anything moved
function K.NoTwice(plan, main)
    if type(plan) ~= "table" or type(main) ~= "table" then return plan, false end
    local twice = false
    for _, slot in ipairs(K.SLOTS) do
        if K.Same(plan[slot], main) then twice = true end
    end
    if not twice then return plan, false end
    local row = {}
    local function add(s)
        if not s or K.Same(s, main) then return end
        for _, r in ipairs(row) do if K.Same(r, s) then return end end
        row[#row + 1] = s
    end
    add(plan.key)
    for _, slot in ipairs(K.SLOTS) do add(plan[slot]) end
    local out = { key = plan.key }
    for i, slot in ipairs(K.SLOTS) do out[slot] = row[i] end
    return out, true
end

-- Pure: a step as the secure button's attributes: kind, what, unit.
function K.Attributes(s)
    if not s then return nil end
    if s.item then return "item", s.item, s.unit, s.targetSlot end
    if s.spell then return "spell", s.spell, s.unit or "player" end
    return nil
end

local lastBandage   -- (a bandage on cooldown isn't offered as a step: keep the last one seen)
function K.Now(fight)
    -- (0.35.587) Button 2 with a theme: its key and presses are the one plan's (ButtonPlan.lua), nothing
    -- another button casts.
    local BP = ns.buttonPlan
    if BP and BP.Row and themed() then
        local ok, row = pcall(BP.Row, 2, fight)
        row = ok and row or {}
        return { key = row.key, shift = row.shift, ctrl = row.ctrl, alt = row.alt, more = row.more }
    end
    local def = E:Definition()
    local knows = function(spell) return E:Knows(spell) end
    local C, BI = ns.cast, ns.buffItems
    local heals, hots, cures = {}, {}, {}
    for _, spell in ipairs(def and def.heals or {}) do if knows(spell) then heals[#heals + 1] = spell end end
    for _, spell in ipairs(def and def.hots or {}) do if knows(spell) then hots[#hots + 1] = spell end end
    for _, rule in ipairs(def and def.dispels or {}) do
        if type(rule) == "table" and rule.spell and knows(rule.spell) then cures[#cures + 1] = rule.spell end
    end
    local quick = C and C.HealFor and C.HealFor(def, knows, function(spell) return select(3, A.SpellInfo(spell)) end) or heals[1]
    -- (0.35.729) No longer: "the instant one on the key for the fight" when big pulls cut cast heals off
    -- (0.35.590, Adapt.lua). It swapped the key and its presses at the pull, the moment you reach for
    -- them: "that change seems to keep happening, and it's at really bad times". The presses stay put.
    local emergency
    if BI and BI.EmergencyCarry then
        local ok, it = pcall(BI.EmergencyCarry)
        emergency = ok and it and it.id and ("item:" .. it.id) or nil
    end
    if BI and BI.BandageStep then
        local ok, step = pcall(BI.BandageStep, false)
        if ok and step and step.item then lastBandage = step.item end
    end
    if lastBandage then
        local id = tonumber(tostring(lastBandage):match("(%d+)"))
        if id and (A.Count and A.Count(id) or 0) <= 0 then lastBandage = nil end
    end
    local plan = K.Plan({ quick = quick, heals = heals, hots = hots, emergency = emergency, bandage = lastBandage, cures = cures })
    -- (Out of a fight, with an item on the button: room for what it pushed off.)
    if not fight and BB.displaced then
        local moved
        plan, moved = K.Shift(plan, BB.displaced)
        K.shifted = moved and BB.displaced.spell or nil
    else
        K.shifted = nil
    end
    -- (Out of a fight: what the button itself shows isn't on one of its presses too.)
    K.closedUp = nil
    if not fight and BB.Current then
        local main = BB.Current()
        local moved
        plan, moved = K.NoTwice(plan, main)
        K.closedUp = moved and (main.item or main.spell) or nil
    end
    return plan
end

-------------------------------------------------------------------------------
-- The secure side: attributes on the self button, bindings on its key
-------------------------------------------------------------------------------
local slotText, slotStep = {}, {}
local boundKey, boundSet, boundAll
local owner = ns.binds.Owner("button 2's presses", { state = function() return boundKey, boundSet, boundAll end,
    back = function(key, set, all) boundKey, boundSet, boundAll = key, set, all end, feature = "button 2" })
local icons = {}
K.plan = nil

local function button() return _G.FlowBuffButton end

local function clearSlot(btn, slot)
    for _, a in ipairs({ "type", "spell", "item", "unit", "macrotext", "target-slot" }) do btn:SetAttribute("*" .. a .. "-" .. K.BUTTON[slot], nil) end
end
-- (26.52.25) Pure: the attributes of one press, by name (K.BUTTON's): kind, what, unit from K.Attributes. Nothing on
-- it: a type that does nothing, never the key's own (EmptyPress.lua). noUnit: the word for "no unit" (nil: read).
-- onSlot: the slot of yours an item goes on (a stone on your weapon).
function K.SlotAttrs(name, kind, what, unit, noUnit, onSlot)
    local EP = ns.emptyPress
    if not kind then return { ["*type-" .. name] = EP.OFF, ["*macrotext-" .. name] = "" } end
    return { ["*type-" .. name] = kind, ["*" .. kind .. "-" .. name] = what, ["*unit-" .. name] = ns.SecureUnit(unit) or noUnit or EP.NoUnit(),
        ["*target-slot-" .. name] = onSlot }
end

local function keysText() return K.Active() and table.concat(BB.Keys(), "+") or nil end
-- all: every press, empty ones too (in a fight a change of form may fill one: FormFollow.lua).
local function bind(all)
    ns.binds.Clear(owner)
    boundAll = all
    local set = {}
    -- (Each of the button's keys, one or two, gets the same modifier presses.)
    for _, key in ipairs(K.Active() and BB.Keys() or {}) do
        for _, slot in ipairs(K.SLOTS) do
            local modKey = (all or slotText[slot]) and K.KeyFor(key, slot)
            if modKey then
                ns.binds.Click(owner, true, modKey, "FlowBuffButton", K.BUTTON[slot])
                set[#set + 1] = slot
            end
        end
    end
    boundKey, boundSet = keysText(), table.concat(set, ",")
    ns.emptyPress.BindRest()
end

local function texOf(s)
    if not s then return nil end
    if s.spell then return select(2, A.SpellInfo(s.spell)) end
    local id = tonumber(tostring(s.item):match("(%d+)"))
    return id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)))
end
local function nameOf(s)
    if not s then return "nothing" end
    if s.spell then return s.spell end
    local id = tonumber(tostring(s.item):match("(%d+)"))
    return (id and A.ItemInfo and A.ItemInfo(id)) or "your item"
end

-- Pure: where a press's column is, docked: the x of its right edge and of
-- its middle, from the button's left edge (both negative: out to the left).
-- The same steps as the icons beside Flow's own (Display.lua): 10 to the
-- first, 6 between, sizes K.SIZES.
-- (Those are for icons out to the left. Out to the right the same numbers,
-- the other way: K.ColumnEdge and K.ColumnCentre take the side, 0.35.324.)
function K.ColumnEdge(index, side) return side == "right" and -K.ColumnRight(index) or K.ColumnRight(index) end
function K.ColumnCentre(index, side) return side == "right" and -K.ColumnMiddle(index) or K.ColumnMiddle(index) end
function K.ColumnRight(index)
    local x = -10
    for i = 1, index - 1 do x = x - (K.SIZES[i] or K.SIZES[#K.SIZES]) - 6 end
    return x
end
function K.ColumnMiddle(index)
    return K.ColumnRight(index) - (K.SIZES[index] or K.SIZES[#K.SIZES]) / 2
end
-- Docked: SHIFT, CTRL, ALT and C+S written once, between the two rows, one
-- over each column, always all four (they name Flow's presses too).
K.NAME_FONT = 9
-- Pure: how far above the self button a name's middle is: half the gap between the rows.
function K.NameY(gap) return (tonumber(gap) or 0) / 2 end
local dockNames = {}
function K.DockNames(btn, show, side)
    for index, slot in ipairs(K.SLOTS) do
        local fs = dockNames[index]
        if show and not fs then
            fs = btn:CreateFontString(nil, "OVERLAY")
            fs:SetTextColor(0.85, 0.85, 0.85)
            dockNames[index] = fs
        end
        if fs then
            if show then
                -- One size for all four and the middle of the gap between the rows
                -- (0.35.414: each was sized by its icon and stood on the lower row, so
                -- SHIFT sat higher and bigger than C+S and none was in the middle).
                fs:SetFont(STANDARD_TEXT_FONT, K.NAME_FONT, "OUTLINE")
                fs:SetText(K.LABEL[slot])
                if fs.SetJustifyH then fs:SetJustifyH("CENTER") end
                if fs.SetJustifyV then fs:SetJustifyV("MIDDLE") end
                fs:ClearAllPoints()
                fs:SetPoint("CENTER", btn, side == "right" and "TOPRIGHT" or "TOPLEFT", K.ColumnCentre(index, side), K.NameY(BB.DOCK_GAP))
                fs:Show()
            else
                fs:Hide()
            end
        end
    end
end
K._dockNames = dockNames   -- (tests)

-- The little icons, left of the self button: what each modifier casts.
local function paint()
    local btn = button()
    if not btn then return end
    local n = 0
    local prevIcon
    local docked = (BB.Docked and BB.Docked()) and true or false
    local side = ns.SelfSide and ns.SelfSide() or "left"
    K.side = side
    local right = side == "right"
    local on = K.Active() and (not ns.ShowDeck or ns.ShowDeck())   -- (0.35.583: the buttons' toggle)
    K.DockNames(btn, docked and on, side)
    -- (26.52.115) Once a press has held something all four keep their place (EmptyPress.lua EP.Place).
    if next(slotStep) ~= nil then K.places = true end
    for index, slot in ipairs(K.SLOTS) do
        local ic = icons[slot]
        local s = on and slotStep[slot] or nil
        local place = on and K.places
        if (s or place) and not ic then
            -- (A button of the game's secure kind, so a click on the icon casts
            -- it: 0.35.227. Set here, which only runs out of a fight.)
            ic = CreateFrame("Button", nil, btn, "SecureActionButtonTemplate")
            ic:RegisterForClicks("AnyUp", "AnyDown")
            ic.hl = ic:CreateTexture(nil, "HIGHLIGHT")
            ic.hl:SetAllPoints()
            ic.hl:SetColorTexture(1, 1, 1, 0.25)
            ic.back = ic:CreateTexture(nil, "BACKGROUND", nil, -1)
            ic.back:SetPoint("TOPLEFT", -1, 1); ic.back:SetPoint("BOTTOMRIGHT", 1, -1)
            ic.back:SetColorTexture(0, 0, 0, 0.85)
            ic.tex = ic:CreateTexture(nil, "ARTWORK")
            ic.tex:SetAllPoints()
            ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            -- Its cooldown, in the middle (as on Flow's own small icons).
            ic.timer = ic:CreateFontString(nil, "OVERLAY")
            ic.timer:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
            ic.timer:SetPoint("CENTER")
            if ns.AddCooldown then ns.AddCooldown(ic, ic.timer) end
            ic.label = ic:CreateFontString(nil, "OVERLAY")
            ic.label:SetPoint("BOTTOM", ic, "TOP", 0, 2)
            ic.label:SetTextColor(0.85, 0.85, 0.85)
            ic:EnableMouse(true)
            ic:SetScript("OnEnter", function(self)
                if not self.step then ns.emptyPress.PlaceTip(self, self.slot, 2) return end
                ns.Tip(self, "ANCHOR_LEFT")
                GameTooltip:AddLine(K.NAME[self.slot] .. " + your buff key: " .. nameOf(self.step), 1, 0.82, 0)
                if self.step and self.step.reason then GameTooltip:AddLine(self.step.reason, 1, 1, 1, true) end
                GameTooltip:AddLine("Click the icon to cast it. Set before the pull; it can't change in a fight.", 0.6, 0.6, 0.6, true)
                GameTooltip:Show()
            end)
            ic:SetScript("OnLeave", function() GameTooltip:Hide() end)
            ic.slot = slot
            -- (0.35.864) Its ring: green while its press is held, as on every Flow button (HeldRing.lua).
            ns.heldRing.Make(ic)
            ns.emptyPress.MakePlace(ic)
            icons[slot] = ic
        end
        if ic then
            ic.step = s
            local kind, what, unit, onSlot = K.Attributes(s)
            unit = ns.ClickUnit(unit)   -- (0.35.875: "auto" and "mouseover" mean nobody to a click on the icon)
            local text = tostring(kind) .. ":" .. tostring(what) .. "@" .. tostring(unit) .. "#" .. tostring(onSlot)
            if text ~= ic.set then
                ic.set = text
                for _, a in ipairs({ "type", "spell", "item", "unit" }) do ic:SetAttribute(a, nil) end
                ic:SetAttribute("target-slot", onSlot)
                if kind then
                    ic:SetAttribute("type", kind)
                    ic:SetAttribute(kind, what)
                    ic:SetAttribute("unit", unit)
                end
            end
            ns.emptyPress.Place(ic, s == nil)
            if s or place then
                n = n + 1
                if s then ic.tex:SetTexture(texOf(s) or "Interface\\Icons\\INV_Misc_QuestionMark") end
                -- (Out to the left, nearest first and biggest, bottoms level: as Flow's icon has them.)
                ic:ClearAllPoints()
                if docked then
                    -- Docked under Flow's icon: each press keeps its own column,
                    -- under Flow's icon for the same modifier, whether or not the
                    -- others have anything on them (0.35.237: with no potion on
                    -- Alt the icons closed up, C+S stood under Flow's Alt, and
                    -- "ALT" was missing from the names). Hung from the top edge;
                    -- the names are written once for all four (K.DockNames).
                    local sz = K.SIZES[index] or K.SIZES[#K.SIZES]
                    ic:SetSize(sz, sz)
                    if right then ic:SetPoint("TOPLEFT", btn, "TOPRIGHT", K.ColumnEdge(index, side), 0)
                    else ic:SetPoint("TOPRIGHT", btn, "TOPLEFT", K.ColumnRight(index), 0) end
                    ic.label:Hide()
                else
                    -- (On its own: out to the left, nearest first and biggest, bottoms level.)
                    local sz = K.SIZES[n] or K.SIZES[#K.SIZES]
                    ic:SetSize(sz, sz)
                    ic.label:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(sz * 0.3)), "OUTLINE")
                    ic.label:SetText(K.LABEL[slot])
                    ic.label:Show()
                    if right then
                        if prevIcon then ic:SetPoint("BOTTOMLEFT", prevIcon, "BOTTOMRIGHT", 6, 0)
                        else ic:SetPoint("BOTTOMLEFT", btn, "BOTTOMRIGHT", 10, 0) end
                    elseif prevIcon then ic:SetPoint("BOTTOMRIGHT", prevIcon, "BOTTOMLEFT", -6, 0)
                    else ic:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", -10, 0) end
                end
                prevIcon = ic
                ic:Show()
            else
                ic:Hide()
            end
        end
    end
    -- (0.35.864) The press you'd cast now ringed green, as on every button (HeldRing.lua: one path).
    ns.heldRing.PaintDeck(K.DeckEntries(), ns.heldRing.Mod())
end
-- The self button's small icons, for the ring (HeldRing.lua).
function K.DeckEntries()
    local out = {}
    for _, slot in ipairs(K.SLOTS) do
        local ic = icons[slot]
        if ic then out[#out + 1] = { slot = slot, frame = ic, label = ic.label, b = 2 } end
    end
    return out
end
ns:Register("pressDeck", "self button", function() return K.DeckEntries() end)

-- Sets the four presses. Out of a fight (and in the last moment before one).
function K.Apply(fight)
    local btn = button()
    if InCombatLockdown() or not btn then return false end
    return K.Write(K.Active() and K.Now(fight) or {}, fight)
end
function K.Write(plan, fight)
    local btn = button()
    K.plan = plan
    local changed = false
    for _, slot in ipairs(K.SLOTS) do
        local kind, what, unit, onSlot = K.Attributes(plan[slot])
        local text = kind and (kind .. ":" .. tostring(what) .. "@" .. tostring(unit) .. (onSlot and ("#" .. onSlot) or "")) or nil
        if text ~= slotText[slot] then
            clearSlot(btn, slot)
            for a, v in pairs(K.SlotAttrs(K.BUTTON[slot], kind, what, unit, nil, onSlot)) do btn:SetAttribute(a, v) end
            if (slotText[slot] ~= nil) ~= (text ~= nil) then changed = true end
            slotText[slot] = text
        end
        slotStep[slot] = kind and plan[slot] or nil
    end
    local all = fight and ns.buttons and ns.buttons.Has(2, "fight") and true or false
    if changed or keysText() ~= boundKey or boundSet == nil or boundAll ~= all then bind(all) end
    -- (0.35.729) Every change of what the presses cast, and why, in the log: "if you can detect that or
    -- how we can start to monitor that, so that we know what's causing it".
    local now = K.Summary(plan)
    if now ~= K.lastSummary then
        if K.lastSummary then
            ns:Log("buttons", string.format("button 2's presses now %s (were %s)%s", now, K.lastSummary, K.WhyMoved(fight, K.shifted, K.closedUp)))
        end
        K.lastSummary = now
    end
    paint()
    return true
end

-- (26.52.115) Pure: what a press casts, read from the button. get(name) -> value; name: its click name (K.BUTTON's).
function K.CastOf(get, name)
    local kind = get("*type-" .. name)
    local what = (kind == "spell" or kind == "item") and get("*" .. kind .. "-" .. name) or nil
    if not what or what == "" then return nil end
    return { [kind] = what, unit = get("*unit-" .. name) }
end
-- What button 2 casts now, by press, or nil (no button).
function K.Casts()
    local btn = button()
    if not btn then return nil end
    local X = ns.extraButtons
    local function get(name) return btn:GetAttribute(name) end
    local out = { key = X.AttrStep(btn) }
    for _, slot in ipairs(K.SLOTS) do
        local cast = K.CastOf(get, K.BUTTON[slot])
        out[slot] = X.SameStep(slotStep[slot], cast) and slotStep[slot] or cast
    end
    return out
end
-- A change of form in a fight has changed what the presses cast (FormFollow.lua): the icons follow. Pictures only.
-- -> did anything change?
function K.Follow()
    local casts = K.Active() and K.Casts()
    if not casts then return false end
    local plan, moved = { key = casts.key }, false
    for _, slot in ipairs(K.SLOTS) do
        local s = casts[slot]
        plan[slot] = s
        if s ~= slotStep[slot] then
            moved = true
            if s then s.kind, s.reason = "damage", ns.extraButtons.FORM_WORDS end
            slotStep[slot] = s
            local ic = icons[slot]
            if ic then
                ic.step = s
                if s then ic.tex:SetTexture(texOf(s) or "Interface\\Icons\\INV_Misc_QuestionMark") end
                ns.emptyPress.Place(ic, s == nil)
            end
        end
    end
    if moved then
        K.plan = plan
        ns.heldRing.PaintDeck(K.DeckEntries(), ns.heldRing.Mod())
    end
    return moved
end
-- After the fight: what Flow remembers having written is stale, so all of it is written again.
function K.Forget()
    for _, slot in ipairs(K.SLOTS) do
        slotText[slot] = "?"
        if icons[slot] then icons[slot].set = "?" end
    end
end

-- Pure: what the key and each press cast, in a line.
function K.Summary(plan)
    local parts = {}
    for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
        local s = type(plan) == "table" and plan[slot] or nil
        parts[#parts + 1] = (slot == "key" and "key" or K.NAME[slot]) .. " " .. tostring(s and (s.spell or s.item) or "-")
    end
    return table.concat(parts, ", ")
end
-- Pure: why they moved, as far as Flow knows.
function K.WhyMoved(fight, shifted, closedUp)
    if shifted then return ": an item took the button, " .. tostring(shifted) .. " moved onto the first press" end
    if closedUp then return ": the button shows " .. tostring(closedUp) .. ", so its press closed up" end
    if fight then return ": the pull (the presses as they are in every fight)" end
    return ""
end

-- The button was moved to the other half of the screen (or docked to a
-- target button that was): its small icons and labels swap sides. Looked at
-- twice a second, out of a fight (its icons are the game's secure buttons).
do
    local watcher = CreateFrame("Frame")
    ns.perf.SetOnUpdate(watcher, function()
        if InCombatLockdown() or not button() or not ns.SelfSide or ns.firstUp.Holds() then return end
        local side = ns.SelfSide()
        if side == K.side then return end
        local BB2 = ns.buffButton
        if BB2 and BB2.Docked and BB2.Docked() and BB2.Place then pcall(BB2.Place) end
        pcall(K.Apply)
    end, 0.5)
end

-- Does one of this key's presses cast this item or spell? -> the slot
-- ("key", "shift", "ctrl", "alt", "more") or nil.
function K.SlotOf(what)
    if not (K.Active() and K.plan and what) then return nil end
    for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
        local s = K.plan[slot]
        if s and ((s.item and s.item == what) or (s.spell and s.spell == what)) then return slot end
    end
    return nil
end
function K.Holds(what) return K.SlotOf(what) ~= nil end
-- Pure: the press in a few letters ("E", "S-E", "C-E", "A-E", "CS-E"), or in words.
function K.PressText(slot, keyLabel, words)
    if words then return (slot == "key" and "" or (K.NAME[slot] .. " + ")) .. keyLabel end
    local short = { key = "", shift = "S-", ctrl = "C-", alt = "A-", more = "CS-" }
    return (short[slot] or "") .. keyLabel
end
-- How to press what Flow advises, when this key casts it (a heal advised
-- counts as the key itself: it heals you, if not with that very spell).
function K.PressFor(advice, words)
    if not (K.Active() and advice) then return nil end
    local slot = K.SlotOf(advice.item or advice.spell)
    if not slot and K.Moved() and (advice.kind == "heal" or advice.kind == "emergency") and advice.spell then slot = "key" end
    if not slot then return nil end
    local key = BB.Keys()[1]
    local label = (ns.cast and ns.cast.ShortKey and ns.cast.ShortKey(key, GetBindingText and function(k) return GetBindingText(k, "KEY_", true) end)) or key
    return K.PressText(slot, label, words) .. (words and "" or ":")
end
-- Flow wants a heal right now (in a fight): the self button lights up.
function K.HealWanted()
    if not K.Active() then return false end
    for _, s in ipairs({ E.current, E.advice }) do
        if s and (s.kind == "heal" or s.kind == "emergency") then return true end
    end
    return false
end

-- A modifier is held: what this key casts with it, for the self button's
-- icon (as Flow's icon shows its own). nil: none held, or nothing on it.
function K.HeldStep(mod)
    if not K.Active() then return nil end
    if mod == nil and ns.queue and ns.queue.HeldMod then
        mod = ns.queue.HeldMod(IsControlKeyDown(), IsShiftKeyDown(), IsAltKeyDown())
    end
    local s = mod and slotStep[mod]
    if not s then return nil end
    local out = {}
    for k, v in pairs(s) do out[k] = v end
    out.press = K.LABEL[mod] .. "+"
    out.mod = mod
    return out
end

-- The key's own spell for a fight (BuffButton asks at the pull): your
-- quickest heal, or nil (off, or no heal known: the self button's own way).
function K.FightKey()
    if not K.Active() then return nil end
    local ok, plan = pcall(K.Now, true)
    local s = ok and plan and plan.key
    return s and s.spell or nil
end

local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function()
    if not InCombatLockdown() and not ns.firstUp.Holds() then ns.fallBack.Try("button 2", K.Apply) end
end, ns.calm.Gap(0.5))
-- (FirstUp.lua) What each press casts, as plain values, and put back as at a pull: every press bound, empty ones too.
function K.Keep()
    local casts, out = K.Active() and K.Casts(), {}
    if not casts then return nil end
    for slot, s in pairs(casts) do out[slot] = ns.firstUp.Plain(s) end
    return out
end
ns:Register("firstUp", "button 2's presses", { order = 40, keep = K.Keep, run = function(k)
    if not button() then return false end
    if k and K.Active() then K.Write(k, true) end
    return true
end, paint = function()
    for _, ic in pairs(icons) do if ic.step then ic.tex:SetTexture(texOf(ic.step) or "Interface\\Icons\\INV_Misc_QuestionMark") end end
end })
-- (The pull: the presses as they always are in a fight, whatever was on the button.)
ns:On("PLAYER_REGEN_DISABLED", function() ns.fallBack.Try("button 2", K.Apply, true) end)

-------------------------------------------------------------------------------
-- Settings, /flow carekeys
-------------------------------------------------------------------------------
function K.Lines()
    local out = {}
    if not BB.On() then
        out[1] = "the second key is off: /flow buffbutton on, then /flow buffkey <key> (heals and potions go on its modifiers)"
        return out
    end
    if #BB.Keys() == 0 then
        out[1] = "the self button has no key yet: /flow buffkey <key> (heals and potions go on its modifiers)"
        return out
    end
    if not K.Wanted() then out[1] = "heals and potions on the buff key: off" return out end
    local plan = K.plan or {}
    out[1] = string.format("buff key %s in a fight: %s", table.concat(BB.Keys(), " / "), nameOf(plan.key))
    for _, slot in ipairs(K.SLOTS) do
        local modKey = K.KeyFor(BB.Keys()[1], slot)
        out[#out + 1] = string.format("  %s (%s): %s%s", K.NAME[slot], tostring(modKey), nameOf(plan[slot]),
            slotText[slot] and (" [set as " .. slotText[slot] .. "]") or "")
    end
    out[#out + 1] = BB.TakesMine and BB.TakesMine()
        and "  out of a fight: this key is yours (healing up, a cure for you, your buffs); Flow's key is your target's"
        or "  out of a fight: Flow's key heals you too (\"Flow's key keeps its heal and potion\" is ticked)"
    return out
end
ns.commands.carekeys = function()
    for i, l in ipairs(K.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "carekeys", { order = 31, title = "The second key: heals and potions", lines = {
    "Turn on the self button and give it a key (/flow buffbutton on, /flow buffkey <key>): in a fight that key is your quickest heal,",
    "Shift + it your heal over time, Ctrl + it your other heal, Alt + it your healthstone or potion, Ctrl + Shift + it your bandage.",
    "Out of a fight the two keys split the same way: the self button's key is for you (heal up, eat, drink, bandage, cure, buffs),",
    "Flow's key is for your target (attacks on an enemy; heals, buffs and cures on a friendly player you target).",
    "/flow carekeys: what each press is set to.",
} })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs",
        window = "buttons", part = "keys", label = "Flow's key keeps its heal and potion too",
        note = "(Shift and Alt + Flow's key)",
        tip = "With heals and potions on the self button's key, Shift + Flow's key and Alt + Flow's key become two more "
            .. "attacks (a druid's Entangling Roots and Nature's Grasp). Tick this to keep your heal on Shift and your "
            .. "potion on Alt of Flow's key as well.",
        get = function() return cfg().keepOnMain == true end,
        set = function(on) cfg().keepOnMain = on and true or nil end,
    })
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key", topic = "buffs",
        window = "buttons", part = "keys", label = "Heals and potions on the self button's key",
        note = "(needs the self button and its key)",
        tip = "In a fight the self button's key casts your quickest heal on you; Shift + it your heal over time, "
            .. "Ctrl + it your other heal, Alt + it your healthstone or healing potion, Ctrl + Shift + it your best "
            .. "bandage. Little icons left of the self button show each. Flow's own key is unchanged. /flow carekeys lists them.",
        get = function() return K.Wanted() end,
        set = function(on)
            cfg().care = on and true or false
            if ns.buttons then ns.buttons.Noted("care", on) end   -- (0.35.551: the heal job: Buttons.lua)
            if not InCombatLockdown() then pcall(K.Apply) end
        end,
    })
end

-- The icons' cooldown and can't-cast look (0.35.273), kept fresh a few times
-- a second. Only their pictures and texts change, which is allowed in a fight.
K.STATUS_EVERY = 0.25
function K.PaintStatus(now)
    if not ns.PaintStatus then return 0 end
    local n = 0
    for _, ic in pairs(icons) do
        if ic:IsShown() and ic.step and ic.tex then
            local ok = pcall(ns.PaintStatus, ic.tex, ic.timer, ic.step, now or GetTime(), ic.cd)
            if ok then n = n + 1 end
        end
    end
    return n
end
K._icons = icons   -- (tests)
ns.perf.SetOnUpdate(CreateFrame("Frame"), function() pcall(K.PaintStatus) end, ns.calm.Gap(K.STATUS_EVERY))
