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
    -- (0.35.583) Two pairs: "a pair of 2 ... one easy button on top of the other ... and then the
    -- other pair can go off to the right." Button 3 where you put it (Ctrl-drag), button 4 under it.
    if layout == "pairs" then
        if b == 3 then
            btn:SetScale(ns.ClampScale and ns.ClampScale(J().Extra(3).scale or 1) or 1)
            ns.RestorePlace(btn, J().Extra(3), 220, -160)
            return true
        elseif b == 4 and btns[3] then
            -- (0.35.602: a size of its own, "so you could have the top one be a little smaller than the bottom one".)
            btn:SetScale(X.DockScale(4, btns[3]:GetScale()))
            btn:SetPoint("TOP", btns[3], "BOTTOM", 0, -((ns.buffButton and ns.buffButton.DOCK_GAP) or 17))
            return true
        end
    end
    -- (0.35.602: a column or beside: each its own size, edge to edge; a row keeps the target button's.)
    btn:SetScale(layout == "row" and (main:GetScale() or 1) or X.DockScale(b, main:GetScale()))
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
-- (0.35.602) A docked button's own size (button 4 under button 3 in Two pairs, a column, beside): the
-- one you gave it with Ctrl + wheel, else the size of what it hangs from. Kept apart from its free
-- size (Extra(b).scale).
function X.DockScale(b, fallback)
    local e = J().Extra(b)
    local s = e and tonumber(e.dockScale)
    if s then return ns.ClampScale and ns.ClampScale(s) or s end
    return fallback or 1
end
-- Pure: a wheel notch on a docked button: the size it takes, and who sizes it ("own": its own size;
-- "main": the target button's, for a row; nil: it moves on its own, the usual resize).
function X.DockWheel(b, layout, delta, now)
    if X.Movable(b, layout) or layout == "free" then return nil end
    if layout == "row" then return nil, "main" end
    local step = ns.SCALE_STEP or 0.1
    local new = (now or 1) + ((delta or 0) > 0 and step or -step)
    return ns.ClampScale and ns.ClampScale(new) or new, "own"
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
-- What each job gives button b now: { [job] = { steps } }, in the job's own order.
-- (0.35.567: every job a button can do, not just the group's: the ones about you
-- come from the self button's own reading, BuffButton.lua BB.JobSteps.)
local function jobSteps(b, ctx, def)
    local Jm = J()
    local out = {}
    local function add(job, s) if s then out[job] = out[job] or {}; table.insert(out[job], s) end end
    local function mine(job) return Jm.Has(b, job) end
    local BB = ns.buffButton
    local self = (mine("buffs") or mine("rest") or mine("cures")) and BB and BB.JobSteps and select(2, pcall(BB.JobSteps)) or nil
    if type(self) ~= "table" then self = {} end
    if mine("heal") then add("heal", X.HealStep(b)) end
    if mine("cures") then add("cures", self.cure) end
    if mine("rest") then add("rest", self.recover); add("rest", self.camp) end
    if mine("buffs") then
        add("buffs", self.buffs)
        for _, s in ipairs(type(self.buffsMore) == "table" and self.buffsMore or {}) do add("buffs", s) end   -- (0.35.956: every buff that's off)
        add("buffs", self.items)
    end
    if mine("buffs") and ctx and def then
        asking = true
        local okF, f = pcall(E.FriendTarget, E, ctx, def)
        local okG, g = pcall(E.GroupBuff, E, ctx, def)
        asking = nil
        add("buffs", okF and f or nil)
        add("buffs", okG and g or nil)
    end
    return out
end
-- Pure: button b's steps in Flow's order of jobs, each once (the same spell or item
-- on the same unit). byJob: { [job] = { steps } }; jobs: { { key } } in order.
-- (0.35.567: "all 3 of the buttons should have the extension of the other 4 or 5 things
-- that come off of it with the modifiers": the key casts the first, Shift, Ctrl, Alt and
-- Ctrl + Shift the next ones.)
function X.Order(byJob, jobs)
    local out, seen = {}, {}
    for _, j in ipairs(jobs or {}) do
        for _, s in ipairs(byJob[j.key] or {}) do
            local id = tostring(s.spell or s.item) .. "@" .. tostring(s.unit)
            if (s.spell or s.item) and not seen[id] then seen[id] = true; out[#out + 1] = s end
        end
    end
    return out
end
-- (0.35.846) The order a button's steps go in: what the plan's scores say (ButtonPlan.lua: food 88
-- before a buff 75), not the menu's order of jobs, which puts Buffs above Rest. Eating comes first.
X.STEP_ORDER = { { key = "fight" }, { key = "heal" }, { key = "cures" }, { key = "rest" }, { key = "buffs" }, { key = "world" } }
-- The steps for button b now (the first is the key's; nil: nothing).
function X.Steps(b, ctx, def)
    local list = X.Order(jobSteps(b, ctx, def), X.STEP_ORDER)
    return #list > 0 and list or nil
end

-- Buffing your group, when it's a third button's job: the target button no longer asks.
do
    local gb, ft = E.GroupBuff, E.FriendTarget
    function E:GroupBuff(...)
        if not asking and J() and J().Count() > 1 and not J().Has(1, "buffs") then return nil end
        return gb(self, ...)
    end
    function E:FriendTarget(...)
        if not asking and J() and J().Count() > 1 and not J().Has(1, "buffs") then return nil end
        return ft(self, ...)
    end
end

-------------------------------------------------------------------------------
-- The buttons
-------------------------------------------------------------------------------
-- The presses (0.35.567), as the target and self buttons have them: what each casts is
-- the next of the button's steps after the key's.
X.PRESSES = {
    { mod = "shift",      name = "Shift",        bind = "SHIFT-",      slot = "shift" },
    { mod = "ctrl",       name = "Ctrl",         bind = "CTRL-",       slot = "ctrl" },
    { mod = "alt",        name = "Alt",          bind = "ALT-",        slot = "alt" },
    { mod = "ctrl-shift", name = "Ctrl + Shift", bind = "CTRL-SHIFT-", slot = "more" },
}
-- Pure: the secure attributes for steps (the key's first, then each press's), every name
-- set (false: cleared). unitOf(s) -> the unit to write for a spell.
-- (26.52.25) An empty press holds a type that does nothing, and a filled one with no unit says so: cleared, the
-- game took the key's own ("I pressed Alt + F and it ate my fish": EmptyPress.lua). noUnit: that word for "no
-- unit" (nil: read).
-- (26.53.23) Each step is there twice: under the name its key combination clicks as (EP.KEY, EP.SLOT), which is what the
-- keys go by, and by the modifier held ("shift-type1"), for the mouse and for your own bindings and macros.
function X.Attrs(list, unitOf, noUnit)
    local EP, SP = ns.emptyPress, ns.stepPress
    if noUnit == nil then noUnit = EP.NoUnit() or false end
    local out = {}
    -- (26.52.54: what each kind of step sets is StepPress.lua's, the same for every button. Until then a lure used here
    -- had no slot to go on: the game waited for you to click your pole, and nothing went on it.)
    local function put(prefix, suffix, s, none)
        local a = SP.Attrs(s, s and s.spell and unitOf(s) or nil)
        for _, n in ipairs(SP.NAMES) do out[prefix .. n .. suffix] = a[n] end
        out[prefix .. "macrotext" .. suffix] = false
        if not a.type then
            out[prefix .. "type" .. suffix], out[prefix .. "macrotext" .. suffix] = EP.OFF, ""
        elseif not a.unit then
            out[prefix .. "unit" .. suffix] = none
        end
    end
    put("", "", list and list[1], false)
    put("*", "-" .. EP.KEY, list and list[1], false)
    for i, p in ipairs(X.PRESSES) do
        put(p.mod .. "-", "1", list and list[i + 1], noUnit)
        put("*", "-" .. EP.SLOT[p.slot], list and list[i + 1], noUnit)
    end
    return out
end
-- Pure: the keys a button's key brings: itself and its presses (a key that already
-- has a modifier brings only itself).
function X.KeysFor(key)
    if not key or key == "" then return {} end
    if key:find("^SHIFT%-") or key:find("^CTRL%-") or key:find("^ALT%-") then return { key } end
    local out = { key }
    for _, p in ipairs(X.PRESSES) do out[#out + 1] = p.bind .. key end
    return out
end
-- (26.53.23) Pure: the click name each of those is bound as. The game picks the binding as the key goes down, so the name
-- says which combination it was even when the modifiers are let go before the click runs. -> { { "F", "flowkey" }, ... }
function X.ClicksFor(key)
    local EP, out = ns.emptyPress, {}
    for i, k in ipairs(X.KeysFor(key)) do out[i] = { k, i == 1 and EP.ClickFor(key) or EP.SLOT[X.PRESSES[i - 1].slot] } end
    return out
end
local function unitOf(s) return ns.SecureUnit(s.unit or "player") end
-- (0.35.875) Pure: the secure attributes of a small icon's own button, for a click on it: what its press
-- casts, on the unit a click means (ns.ClickUnit: a heal on a friendly target, else you; the mouse is on the
-- icon, so never "whoever it's over"). Every name set (false: cleared). autoSelf: the game's setting (nil: read).
function X.PressAttrs(s, autoSelf)
    local out = { type = false, spell = false, item = false, unit = false, ["target-slot"] = false }
    if not s then return out end
    if s.spell then
        out.type, out.spell = "spell", s.spell
        out.unit = ns.ClickUnit(s.unit or "player", autoSelf) or false
    elseif s.item then
        out.type, out.item, out["target-slot"] = "item", s.item, s.targetSlot or false
        if s.unit then out.unit = ns.ClickUnit(s.unit, autoSelf) or false end
    end
    return out
end
local function setAction(b, list)
    local btn = btns[b]
    if InCombatLockdown() or not btn then return end
    local parts = {}
    -- (Every slot, holes too: a plan can leave the key empty and fill a press.)
    for i = 1, 1 + #X.PRESSES do
        parts[#parts + 1] = ns.stepPress.Text(list and list[i])
    end
    local text = table.concat(parts, "|")
    if text == btn.flowText then return end
    btn.flowText, btn.flowKeyText = text, parts[1]
    for name, v in pairs(X.Attrs(list, unitOf)) do btn:SetAttribute(name, v or nil) end
    -- (26.52.54) Reeling in, sitting down: its key is the game's own command for it, as buttons 1 and 2 have it.
    local cmd = ns.stepPress.Command(list and list[1])
    if cmd ~= btn.flowCommand then
        btn.flowCommand = cmd
        ns:Log("buttons", string.format("button %d's key: %s", b, cmd and (cmd .. " (" .. ns.stepPress.Words(list[1]) .. ")") or "a click on the button again"))
        X.BindKeys()
    end
    for i, p in ipairs(btn.presses or {}) do
        for name, v in pairs(X.PressAttrs(list and list[i + 1])) do p:SetAttribute(name, v or nil) end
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
local function stepIcon(s)
    if not s then return nil end
    if s.icon then return s.icon end
    if s.spell then return spellIcon(s.spell) end
    local id = s.item and tonumber(tostring(s.item):match("(%d+)"))
    return id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))) or nil
end
X.PRESS_SIZE, X.PRESS_GAP = 12, 1   -- (0.35.567's row under the button: no longer used, kept for old callers)
-- (0.35.583) The small icons as the target button has them: "each of my buttons still does not have the
-- 5 icons with it ... that is very important". Getting smaller away from the button, on the side away
-- from the middle of the screen, each with its press above it.
X.DECK, X.DECK_GAP, X.DECK_FIRST = { 36, 30, 25, 22 }, 6, 10
X.LABELS = { "SHIFT", "CTRL", "ALT", "C+S" }
-- Pure: how a button's small icons sit. A pair (buttons 3 and 4 one over the other, "Two pairs" or
-- "Column"): the top one's icons bottom-aligned with its press names under them, in the gap; the
-- bottom one's top-aligned, no names (the pair shares them). -> "top", "bottom" or "alone".
function X.DeckMode(b, layout, count)
    if (layout == "pairs" or layout == "column") and (count or 0) >= 4 then
        if b == 3 then return "top" end
        if b == 4 then return "bottom" end
    end
    return "alone"
end
-- Pure: can button b be dragged on its own in this layout? (Free: every one; Two pairs: button 3,
-- which takes button 4 along.)
function X.Movable(b, layout)
    return layout == "free" or (layout == "pairs" and b == 3)
end
-- Pure: the step a button's attributes cast (get(name) reads one, nil when unset) -> { spell } / { item } / nil.
function X.AttrStepOf(get)
    local ty = get("type")
    if ty == "spell" and get("spell") then return { spell = get("spell") } end
    if ty == "item" and get("item") then return { item = get("item") } end
    return nil
end
function X.AttrStep(btn)
    if not (btn and btn.GetAttribute) then return nil end
    return X.AttrStepOf(function(n)
        local v = btn:GetAttribute(n)
        if v == "" or v == false then return nil end
        return v
    end)
end
-- (26.52.115) Pure: what Shift, Ctrl, Alt or Ctrl + Shift with the key casts (i: 1 to 4), read the same way.
function X.PressStepOf(get, i)
    local mod = X.PRESSES[i].mod
    local s = X.AttrStepOf(function(n) return get(mod .. "-" .. n .. "1") end)
    if s then s.unit = get(mod .. "-unit1") end
    return s
end
-- Pure: list with every press that isn't what the button casts replaced by what it does. get(name) reads an attribute
-- (nil when unset); host: its key is Flow Look's (left alone); set: the text the key was set to (X.KeyAgrees).
-- -> the list, and the slots that differed ({ 1 = the key, 2 = Shift, ... })
X.FORM_WORDS = "Your form's spell for this press"
function X.Truth(list, get, host, set)
    local out, off = {}, {}
    for i = 1, 1 + #X.PRESSES do
        local s = list and list[i]
        local cast
        if i == 1 then cast = X.AttrStepOf(get) else cast = X.PressStepOf(get, i - 1) end
        local same
        -- (A press told to follow Flow's pick may hold a step that's no spell and no item: nothing on the button names it.)
        if i == 1 then same = host or X.KeyAgrees(s, cast, set) else same = X.SameStep(s, cast) or (s ~= nil and cast == nil and not ns.stepPress.Plain(s)) end
        if same then out[i] = s
        else
            off[#off + 1] = i
            if cast then cast.kind = "damage" end
            out[i] = cast
        end
    end
    return out, off
end
local function reader(btn)
    return function(n)
        local v = btn:GetAttribute(n)
        if v == "" or v == false then return nil end
        return v
    end
end
-- What a button casts now, by press ({ key = step, shift = step, ... }), or nil (no such button).
function X.Casts(b)
    local btn = btns[b]
    if not btn then return nil end
    local list = X.Truth(btn.flowSteps, reader(btn), X.LooksKey(b), btn.flowKeyText)
    return { key = list[1], shift = list[2], ctrl = list[3], alt = list[4], more = list[5] }
end
-- Pure: do two steps name the same spell or item (nil and nil agree)?
function X.SameStep(a, b)
    if a == nil or b == nil then return a == nil and b == nil end
    return tostring(a.spell or a.item) == tostring(b.spell or b.item)
end
-- (26.52.54) Pure: does the key do what its icon would show? s: the step; cast: X.AttrStep's; set: the text the key was
-- set to (SP.Text): a step that's no spell and no item has nothing to read off the button but that.
function X.KeyAgrees(s, cast, set)
    if s ~= nil and not ns.stepPress.Plain(s) then return set == ns.stepPress.Text(s) end
    return X.SameStep(s, cast)
end
-- The small icons' pictures: what each press casts, or its empty place (EmptyPress.lua). A button none of whose
-- presses has held anything has no places (one that only has your route's step on its key), and one that has keeps
-- all four until its jobs change (X.Refresh). (A small icon is one of the game's secure buttons: shown or hidden
-- out of a fight only; in one the picture changes.)
local function paintDeck(b, btn, list)
    local on = not ns.ShowDeck or ns.ShowDeck()   -- (a button whose only job is Flow Look's key has none of the plan's: BP.Buttons)
    for i = 1, #X.PRESSES do
        if list and list[i + 1] then btn.flowPlaces = true end
    end
    local places = btn.flowPlaces and not J().LookAlone(J().JobsOf(b))
    local calm = not InCombatLockdown()
    for i, p in ipairs(btn.presses or {}) do
        local ps = list and list[i + 1]
        if ps then p.tex:SetTexture(stepIcon(ps) or "Interface\\Icons\\INV_Misc_QuestionMark") end
        ns.emptyPress.Place(p, ps == nil)
        if calm then p:SetShown((on and (ps ~= nil or places)) and true or false) end
    end
end
local function show(b, list)
    local btn = btns[b]
    -- (0.35.989) It shows what it casts: when the plan and the button's attributes differ (a change refused in a
    -- fight, a key held at the pull), the attribute wins and the problem "press" is noted.
    -- (26.52.115) Each small icon too, not only the key; and it's written again at the next look.
    local wanted, off = list
    list, off = X.Truth(list, reader(btn), X.LooksKey(b), btn.flowKeyText)
    for _, i in ipairs(off) do
        btn.flowText = nil
        if ns.problems and ns.problems.Note then
            local cast = list[i]
            pcall(ns.problems.Note, "press", "button " .. tostring(b), string.format("%s would have shown %s and casts %s: it shows what it casts",
                X.PRESS_NAME[i], ns.stepPress.Words(wanted and wanted[i]), tostring(cast and (cast.spell or cast.item))))
        end
    end
    local s = list[1]
    btn.flowStep, btn.flowSteps = s, list
    -- (0.35.584: a modifier held: that press's picture, so the redraw doesn't undo it. 0.35.864: only
    -- with "Show the modifier's spell on the big button" ticked; else the key's own, its press ringed.)
    local HR = ns.heldRing
    local mod = HR.Mod()
    btn.isHost = X.LooksKey(b)   -- (The target job: set first, PaintButtonMod reads it)
    X.PaintButtonMod(btn, HR.BigMod(mod), true)
    btn.icon:SetDesaturated(s == nil)
    btn:SetAlpha((s and not s.idle) and 1 or 0.55)
    -- The target button wears Flow Look's picture (dim with nothing to look for), whatever its other jobs press on Shift and the rest.
    if btn.isHost and not btn.heldStep and ns.look and ns.look.HasName then
        local has = ns.look.HasName()
        btn.icon:SetDesaturated(not has)
        btn:SetAlpha(has and 1 or 0.55)
    end
    local k = J().KeyOf(b, 1)
    btn.keyText:SetText(ns.keyNames.Short(k))
    -- (0.35.583) What Shift, Ctrl, Alt and Ctrl + Shift with its key cast: the small icons beside it,
    -- laid out for its side of the screen and its place in a pair (again only when either changes).
    local side = ns.ButtonSide and ns.ButtonSide(btn) or "left"
    local mode = X.DeckMode(b, J().Layout(), J().Count())
    local sig = side .. ":" .. mode
    if btn.deckSig ~= sig then
        btn.deckSig = sig
        X.PlaceDeck(btn, side, mode)
    end
    X.PaintWords(btn, s, side, mode)
    paintDeck(b, btn, list)
    -- (0.35.864) The press you'd cast now ringed green, as on button 1 (HeldRing.lua: one path for all).
    HR.PaintDeck(X.DeckEntries(btn), mod)
end
-- (26.52.115) A change of form in a fight has changed what the button casts (FormFollow.lua: the game's own handler
-- did it): its icons follow, read from the button. Pictures only. -> did anything change?
function X.Follow(b)
    local btn = btns[b]
    if not (btn and shown[b]) then return false end
    local list, off = X.Truth(btn.flowSteps, reader(btn), X.LooksKey(b), btn.flowKeyText)
    if #off == 0 then return false end
    for _, i in ipairs(off) do if list[i] then list[i].reason = X.FORM_WORDS end end
    btn.flowStep, btn.flowSteps = list[1], list
    local HR = ns.heldRing
    local mod = HR.Mod()
    X.PaintButtonMod(btn, HR.BigMod(mod), true)
    btn:SetAlpha(list[1] and 1 or 0.55)
    paintDeck(b, btn, list)
    HR.PaintDeck(X.DeckEntries(btn), mod)
    return true
end
-- After the fight: what Flow remembers having written is stale, so all of it is written again.
function X.Forget()
    for _, btn in pairs(btns) do btn.flowText = nil end
end
-- (26.52.54) A step out in the world says what a press does, as on buttons 1 and 2: casting and reeling in have the
-- same picture. One line, under the button (over it for the top one of a pair, whose presses' names are under it).
-- (26.53.4) And a buff or a cure for somebody else says for whom.
function X.StepWords(s)
    if type(s) == "table" and s.target and s.unit and s.unit ~= "player" and s.kind ~= "heal" then return tostring(s.target) end
    if type(s) ~= "table" or not (s.kind == "action" or not ns.stepPress.Plain(s)) then return "" end
    return tostring(s.label or s.spell or "")
end
function X.PaintWords(btn, s, side, mode)
    local fs = btn and btn.words
    if not fs then return end
    local text = btn.isHost and "" or X.StepWords(s)
    fs:SetText(text)
    fs:SetShown(text ~= "")
    if text == "" then return end
    local edge, justify = ns.TextAway(side == "right" and "right" or "left")
    fs:ClearAllPoints()
    if mode == "top" then fs:SetPoint("BOTTOM" .. edge, btn, "TOP" .. edge, 0, 3)
    else fs:SetPoint("TOP" .. edge, btn, "BOTTOM" .. edge, 0, -3) end
    fs:SetJustifyH(justify)
end
-- Pure: which edge "SHIFT +" keeps in line with the key: the one nearest the button.
function X.ModTagPoint(side) return side == "right" and "RIGHT" or "LEFT" end
-- (The job "Flow Look's key") The button 3 or 4 whose key is Flow Look's (the job ticked, and a key of its
-- own: Buttons.lua J.LookHost, the one place that decides), or nil.
function X.Host()
    local Jb = J()
    local h = Jb and Jb.LookHost and Jb.LookHost() or nil
    return (h and shown[h]) and h or nil
end
-- (26.53.4) Out of a fight the host's key is lent to what's due now (a buff that's off, food: ButtonPlan.lua BP.Lend), and
-- is Flow Look's again the moment nothing is, or a fight begins. Button b's key now, is it Flow Look's? (Not while lent.)
function X.LooksKey(b) return b == X.Host() and not btns[b].flowLent end
-- For Flow Look, which binds the host's keys: does it cast the button's own step now? (Nav/Look.lua L.BindKeys)
function X.LentKey(b) return b ~= nil and btns[b] ~= nil and btns[b].flowLent == true end
-- Notes it, and has Flow Look bind the key the other way. (Out of a fight, and at the pull before it's locked.)
function X.Lend(btn, on)
    on = on and true or nil
    if btn.flowLent == on or InCombatLockdown() then return false end
    btn.flowLent = on
    return true
end
-- After a press the key stays the button's a moment longer, casting nothing: letting go of it must not run Flow Look's
-- macro (the last buff cast, and your target changed).
X.LET_GO = 0.6
function X.StillPressed(btn, b, now)
    local at = ns.buttonsStay and ns.buttonsStay.pressedAt[b]
    return btn.flowLent and at ~= nil and now - at < X.LET_GO or false
end
-- Pure: the host button's steps: its key casts nothing (the key runs Flow Look's macro). The plan already
-- keeps off that press, in a fight and out of one (ButtonPlan.lua BP.Buttons: keyHeld), so its other jobs
-- are on Shift, Ctrl, Alt and Ctrl + Shift as on any button; this makes sure of it whatever built the list.
-- -> the list (nil when nothing is left)
function X.HostSteps(list)
    if not list then return nil end
    list[1] = nil
    return next(list) ~= nil and list or nil
end
-- The name of button b's frame (Flow Look keeps a host's key on it while it has nothing to look for).
function X.FrameName(b)
    local btn = btns[b]
    return btn and btn.GetName and btn:GetName() or nil
end
-- Lays out a button's small icons (side: "left" or "right", the way they run; mode: X.DeckMode).
function X.PlaceDeck(btn, side, mode)
    -- (0.35.584) Its key beside it, toward the middle of the screen (the other side from its small
    -- icons): "they're supposed to be on the left of the icon if they're on the right of the screen".
    if btn.keyText then
        btn.keyText:ClearAllPoints()
        if side == "right" then btn.keyText:SetPoint("RIGHT", btn, "LEFT", -6, 0)
        else btn.keyText:SetPoint("LEFT", btn, "RIGHT", 6, 0) end
    end
    -- (0.35.699) "SHIFT +" over the key lines up with the key on the button's side: "they overrun the
    -- buttons when they're on the right side ... they should be right aligned with the left side of
    -- the button." Left of the button it ends where the key ends; right of it, it starts where the key does.
    if btn.modTag and btn.keyText then
        local point = X.ModTagPoint(side)
        btn.modTag:ClearAllPoints()
        btn.modTag:SetPoint("BOTTOM" .. point, btn.keyText, "TOP" .. point, 0, 2)
        if btn.modTag.SetJustifyH then btn.modTag:SetJustifyH(point) end
    end
    local prev
    for i, p in ipairs(btn.presses or {}) do
        p:ClearAllPoints()
        local v = (mode == "bottom") and "TOP" or "BOTTOM"
        if side == "right" then
            if prev then p:SetPoint(v .. "LEFT", prev, v .. "RIGHT", X.DECK_GAP, 0) else p:SetPoint(v .. "LEFT", btn, v .. "RIGHT", X.DECK_FIRST, 0) end
        else
            if prev then p:SetPoint(v .. "RIGHT", prev, v .. "LEFT", -X.DECK_GAP, 0) else p:SetPoint(v .. "RIGHT", btn, v .. "LEFT", -X.DECK_FIRST, 0) end
        end
        prev = p
        if p.mod then
            p.mod:ClearAllPoints()
            -- (0.35.584: the top of a pair: centred in the gap between the two rows, as the target and
            -- self buttons' names are, not hanging under its icons.)
            local gap = (ns.buffButton and ns.buffButton.DOCK_GAP) or 17
            if mode == "top" then p.mod:SetPoint("CENTER", p, "BOTTOM", 0, -gap / 2) else p.mod:SetPoint("BOTTOM", p, "TOP", 0, 1) end
            p.mod:SetShown(mode ~= "bottom")
        end
        if i > #X.DECK then break end
    end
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
    ns.emptyPress.Quiet(btn)   -- (26.52.25: a modifier with nothing on it does nothing, never the key's own)
    btn:HookScript("OnClick", function(_, mouse, down)
        if mouse == "RightButton" and not down then J().OpenMenu(b) end   -- (26.51.47: in a fight too)
    end)
    local e = ns.ICON_EDGE or 3
    btn.edge = btn:CreateTexture(nil, "BACKGROUND")
    btn.edge:SetPoint("TOPLEFT", -e, e); btn.edge:SetPoint("BOTTOMRIGHT", e, -e)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetAllPoints()
    btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    -- (0.35.688) As button 2 has them: "on buttons 3 and 4 we don't have the nice sparkle walking
    -- around it; it doesn't show the modifier when pressed ... just at least be consistent." The
    -- game's cooldown sweep (its bright edge runs round the button after a cast), and "SHIFT +"
    -- above the key while a modifier is held.
    btn.sweep = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    btn.sweep:SetAllPoints()
    if btn.sweep.SetHideCountdownNumbers then btn.sweep:SetHideCountdownNumbers(true) end
    -- (0.35.935) The time left, over the sweep (X.PaintHeld).
    btn.timerHost = CreateFrame("Frame", nil, btn)
    btn.timerHost:SetAllPoints()
    btn.timerHost:SetFrameLevel(btn.sweep:GetFrameLevel() + 2)
    btn.timer = btn.timerHost:CreateFontString(nil, "OVERLAY")
    btn.timer:SetFont(STANDARD_TEXT_FONT, math.floor(X.SIZE * 0.36), "OUTLINE")
    btn.timer:SetPoint("CENTER")
    btn.timer:SetTextColor(1, 0.95, 0.7)
    btn.words = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    btn.words:SetWidth(200)
    if btn.words.SetWordWrap then btn.words:SetWordWrap(false) end
    btn.words:Hide()
    -- (26.52.54) A step's own work before the press (the pole: remember your weapons; a ring into its slot), as on
    -- buttons 1 and 2: the step of the press held, else the key's.
    btn:HookScript("PreClick", function(_, mouse)
        if mouse == "RightButton" or InCombatLockdown() then return end
        local s = ns.audit.StepFor(mouse, ns.heldRing.Mod(), btn.flowSteps, btn.flowStep)
        if s and s.before then pcall(s.before) end
    end)
    btn.keyText = btn:CreateFontString(nil, "OVERLAY")
    btn.keyText:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    btn.keyText:SetPoint("BOTTOM", btn, "TOP", 0, 2)
    btn.modTag = btn:CreateFontString(nil, "OVERLAY")
    btn.modTag:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    btn.modTag:SetPoint("BOTTOMLEFT", btn.keyText, "TOPLEFT", 0, 2)
    btn.modTag:SetTextColor(0.4, 1, 0.4)
    btn.modTag:Hide()
    -- (0.35.583) The presses' icons as the target button has them (Shift, Ctrl, Alt, Ctrl + Shift),
    -- placed by X.PlaceDeck.
    btn.presses = {}
    for i = 1, #X.PRESSES do
        local sz = X.DECK[i] or 22
        -- (0.35.875) A button of the game's secure kind, so a click on the icon casts what its press casts,
        -- as button 1's and button 2's small icons do: "every button and small press should be click-castable".
        -- They were pictures: a click on button 3's Regrowth did nothing. Set with the button (X.PressAttrs),
        -- out of a fight and at the pull; a right-click casts nothing.
        local p = CreateFrame("Button", "FlowButton" .. b .. "Press" .. i, btn, "SecureActionButtonTemplate")
        p:RegisterForClicks("AnyUp", "AnyDown")
        p:SetAttribute("*type2", "macro")
        p:SetAttribute("*macrotext2", "")
        p.hl = p:CreateTexture(nil, "HIGHLIGHT")
        p.hl:SetAllPoints()
        p.hl:SetColorTexture(1, 1, 1, 0.25)
        p:HookScript("PreClick", function(_, mouse)
            local s = mouse ~= "RightButton" and btn.flowSteps and btn.flowSteps[i + 1]
            if s and s.before and not InCombatLockdown() then pcall(s.before) end
        end)
        p:HookScript("PostClick", function(self, mouse)
            if mouse ~= "RightButton" and ns.ranks then ns.ranks.Clicked("a click on a small icon beside button " .. b, self:GetAttribute("spell")) end
        end)
        p:SetSize(sz, sz)
        p:SetPoint("BOTTOMRIGHT", btn, "BOTTOMLEFT", -X.DECK_FIRST, 0)
        p.tex = p:CreateTexture(nil, "ARTWORK")
        p.tex:SetAllPoints()
        p.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        -- (0.35.935) Its cooldown: the game's sweep and the time left (X.PaintPresses).
        if ns.AddCooldown then
            p.timer = p:CreateFontString(nil, "OVERLAY")
            p.timer:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(sz * 0.42)), "OUTLINE")
            p.timer:SetPoint("CENTER")
            p.timer:SetTextColor(1, 0.95, 0.7)
            ns.AddCooldown(p, p.timer)
        end
        p.mod = p:CreateFontString(nil, "OVERLAY")
        p.mod:SetFont(STANDARD_TEXT_FONT, math.max(8, math.floor(sz * 0.3)), "OUTLINE")
        p.mod:SetPoint("BOTTOM", p, "TOP", 0, 1)
        p.mod:SetText(X.LABELS[i])
        p.mod:SetTextColor(ns.heldRing.LABEL[1], ns.heldRing.LABEL[2], ns.heldRing.LABEL[3])
        -- (0.35.864) Its ring: green while its press is held, as button 1's small icons have.
        p.slot = X.PRESS_SLOT[i]
        ns.heldRing.Make(p)
        ns.emptyPress.MakePlace(p)
        -- (0.35.736) Hover: what that press casts, as button 1's small icons say it ("if I hover over
        -- the other ones, I don't get the tooltip").
        p.press = i
        p:EnableMouse(true)
        p:SetScript("OnEnter", function(self)
            local s = btn.flowSteps and btn.flowSteps[self.press + 1]
            if s then X.PressTip(self, s, self.press, b) else ns.emptyPress.PlaceTip(self, self.slot, b) end
        end)
        p:SetScript("OnLeave", function() GameTooltip:Hide() end)
        p:Hide()
        btn.presses[i] = p
    end
    -- (0.35.617) The same tooltip as every Flow button (ButtonTip.lua): its spell first, then why.
    btn:SetScript("OnEnter", function(self) ns.buttonTip.Show(self, b) end)
    btn:SetScript("OnLeave", function(self) ns.buttonTip.Hide(self) end)
    if ns.buttonTip then
        ns.buttonTip.Register(b, function()
            local steps = btn.flowSteps or {}
            local more = {}
            more[#more + 1] = "Its jobs: " .. J().JobWords(b) .. (J().Only(b) and " (only these)" or "")
            if btn.isHost and ns.look and ns.look.HostView then
                local _, line = ns.look.HostView()
                more[#more + 1] = line
                more[#more + 1] = "The key only: a mouse click on the button does nothing. Shift, Ctrl, Alt and Ctrl + Shift cast its other jobs."
                local L = ns.look
                local note = L.JobNote and L.JobNote(true, L.macroError, L.macroOk)
                if note then more[#more + 1] = note end
            end
            if J().Has(b, "heal") then
                more[#more + 1] = J().Hover(b) and "Its heals go on whoever your mouse is over." or "Its heals go on a friendly player you target, else you."
            end
            -- (0.35.694) A button that buffs your group: each person's buffs, so "it isn't buffing them"
            -- can be told from "they have a stronger one".
            if J().Has(b, "buffs") and E.GroupShort then
                local okS, lines = pcall(E.GroupShort, E, E.Definition and E:Definition())
                if okS and #lines > 0 then
                    more[#more + 1] = "Your group's buffs:"
                    for _, l in ipairs(lines) do more[#more + 1] = "  " .. l end
                end
            end
            local k = J().KeyOf(b, 1)
            return { step = btn.flowStep, presses = { shift = steps[2], ctrl = steps[3], alt = steps[4], more = steps[5] },
                     key = k and ns.keyNames.Short(k) or nil, keyFull = ns.keyNames.Full(k), more = more,
                     notes = not k and { "No key yet: Flow Settings, Your easy key." } or nil,
                     menu = "Right-click: its jobs, and its set-up." }
        end)
    end
    btn:Hide()
    btns[b] = btn
    if ns.MoveHandle then
        btn.handle = ns:MoveHandle(btn, { name = "button " .. b, save = function() return J().Extra(b) end, pane = "buttons", paneAt = b, tip = function(tt) ns.buttonTip.Fill(tt, b, true) end,
            edit = true, menu = function() J().OpenMenu(b) end,   -- (0.35.858: edit mode)
            fixed = function() return not X.Movable(b, J().Layout()) end,
            quiet = function() return not X.Movable(b, J().Layout()) end,
            -- (0.35.583: in Two pairs, button 4 is dragged with button 3; else with the target button.)
            dragVia = function()
                local l = J().Layout()
                if X.Movable(b, l) then return nil end
                if l == "pairs" and b == 4 and btns[3] then return btns[3].handle end
                return ns.cast and ns.cast.handle
            end,
            -- (0.35.602) A docked one keeps its place by what it hangs from: the wheel sizes it there
            -- (the usual resize pinned it to the screen, off its dock), or, in a row, sizes the row.
            wheel = function(delta)
                local l = J().Layout()
                local new, who = X.DockWheel(b, l, delta, btn:GetScale())
                if who == "main" then
                    local h = ns.cast and ns.cast.handle
                    if h then h:ScaleBy(delta) end
                    return true
                end
                if who ~= "own" then return false end
                J().Extra(b).dockScale = new
                X.Place(b)
                if b == 3 and btns[4] then X.Place(4) end   -- (button 4 hangs from button 3)
                return true
            end,
            -- In Two pairs the note goes under the pair's bottom button.
            noteUnder = function()
                if b == 3 and J().Layout() == "pairs" and btns[4] and btns[4]:IsShown() then return btns[4] end
                return nil
            end })
    end
    if ns.Placed then ns.Placed(btn, function() X.Place(b) end) end
    return btn
end

-------------------------------------------------------------------------------
-- Keys
-------------------------------------------------------------------------------
-- (After a self-test that changed their keys or how many there are: shown, placed and bound again for your settings.)
local owner = ns.binds.Owner("buttons 3 and 4", { state = function() return shown[3] == true, shown[4] == true end, remake = function() X.Refresh() end, feature = "buttons 3 and 4" })
-- (26.53.171) As button 1's (Cast.lua): their keys are yours again.
ns:Register("fallBack", "buttons 3 and 4", {
    words = "Flow's buttons 3 and 4 had an error, so their keys do what they did before Flow. /reload tries Flow's again.",
    many = ns.fallBack.LONG,
    back = { { "your own keys", function() ns.binds.LetGo("buttons 3 and 4") end } },
})
local pending
-- (26.52.54) Pure but for the buttons given: no key of theirs is a game command any more. -> did one have one?
function X.ForgetCommands(list)
    local was = false
    for _, btn in pairs(list or {}) do if btn.flowCommand then btn.flowCommand, btn.flowText, was = nil, nil, true end end   -- (flowText: set anew after the fight)
    return was
end
-- (Each key's bindings; X.ApplyKeys: Flow Look's too, after a change of keys or of which button is its.)
function X.BindKeys()
    if InCombatLockdown() then pending = true return false end
    pending = nil
    ns.binds.Clear(owner)
    local host = X.Host()
    for b, btn in pairs(btns) do
        if shown[b] then
            for n = 1, 2 do
                -- (0.35.567: and its presses: Shift, Ctrl, Alt, Ctrl + Shift with the key.)
                local key = J().KeyOf(b, n)
                for _, e in ipairs(X.ClicksFor(key)) do
                    local k = e[1]
                    -- (The target job) The target button's own key runs Flow Look's macro (Look binds it);
                    -- only its presses stay a click on this button.
                    -- (26.53.23: each combination a click of its own, as button 2's: EmptyPress.lua EP.SLOT.)
                    -- (26.52.54: and a step the game does by a key, reeling in, is that key's own command.)
                    if not (b == host and k == key) then
                        ns.stepPress.Bind(owner, k, k == key and btn.flowCommand or nil, btn:GetName(), e[2])
                    end
                end
            end
        end
    end
    ns.emptyPress.BindRest()
    return true
end
function X.ApplyKeys()
    if not X.BindKeys() then return end
    -- Flow Look binds the target button's keys: after any change of them or of which button it is.
    if ns.look and ns.look.SafeApply then ns.look.SafeApply() end
end

-- (26.53.49) Pure: is a button you have on screen once it's set up again? is: it showed (nil: it wasn't one of yours until
-- now); last: what was decided at the last look (nil: never looked at). As it was, and the next look, a quarter second on,
-- decides anew: each used to come up, so one with nothing due flashed at every loading screen and change of the buttons.
function X.ShownAfter(is, last, unlocked, previewing)
    if is == nil then is = last end
    return X.Wanted(is ~= false, unlocked, previewing)
end
-- Builds, shows or hides each button for the count (out of a fight).
function X.Refresh()
    if not (J() and ns.db) then return end
    if InCombatLockdown() then pending = true return end
    local count = J().Count()
    if ns.careKeys then ns.careKeys.places = nil end   -- (as flowPlaces below, for button 2)
    local unlocked = not (ns.db.rotation and ns.db.rotation.locked)
    local previewing = ns.buttonPreview and ns.buttonPreview.active or false
    for b = J().FIRST_EXTRA, J().MAX do
        local on = b <= count
        if on and not btns[b] then build(b) end
        local btn = btns[b]
        if btn then
            local is, up = nil, X.up[b]
            if shown[b] then is = btn:IsShown() and true or false end
            shown[b] = on
            btn.flowPlaces = nil   -- (26.52.115: its jobs may have changed)
            btn:SetShown(on and X.ShownAfter(is, up and up.shown, unlocked, previewing))
            if on then
                local c = edgeColour(b)
                btn.edge:SetColorTexture(c[1] or 0.4, c[2] or 0.8, c[3] or 0.4, 0.9)
            end
        end
    end
    X.PlaceAll()
    X.ApplyKeys()
end

-- (0.35.592) "the easy buttons 3 and 4 never seem to auto-hide": the plan always fills them with
-- something to keep ready (your heals, attacks, cures, Rebirth), so they were always up. Now, like the
-- target and self buttons, they go away out of a fight when none of their presses is due: shown for a
-- buff, food, a bandage or a group buff that's wanted, a friend to bring back (your target, dead),
-- or with an enemy targeted (a fight near: its attacks and heals). At the pull each comes back with its
-- fight presses. Kept up while Flow's buttons are unlocked to move, or Ctrl shows them.
X.STANDBY = { damage = true, heal = true, utility = true, emergency = true, rez = true, dispel = true }
-- Pure: is any press of list (1..5, may have gaps) something to do now? hostile: an enemy targeted;
-- deadFriend: your target is a friend to bring back.
-- (0.35.935) "Button 4 is still showing even after there's nothing left." Two things: a spell or item
-- you gave a press yourself (Flow Buttons: s.pinned) counted as something to do, so a button holding one
-- never went away; it's a press to have, like the fillers. And nothing said which press kept a button
-- up: X.DueWhy names it (the log and the diagnostics' "buttons up").
X.PRESS_NAME = { "its key", "Shift", "Ctrl", "Alt", "Ctrl + Shift" }
-- Pure: why the button shows out of a fight: words, or nil (nothing due).
-- (0.35.948) Food, a bandage or a drink (s.rest, marked by the plan) is due too: they're items of kind
-- "heal", which read as a heal kept ready, so a button with the Rest job never came up for them ("it's
-- not suggesting food"). Second result: every due press's id ("spell:Mark of the Wild"), for the rule
-- that lets a due thing go quiet (ButtonsStay.lua); nil with an enemy targeted (that isn't a job waiting).
-- (26.53.296) s.away: Flow Look's, with none of those it looks for near (Nav/LookWorld.lua): its key has it, and it keeps nothing up.
function X.DueWhy(list, hostile, deadFriend)
    if not list then return nil end
    if hostile then return next(list) ~= nil and "an enemy is targeted (a fight is near)" or nil end
    local first, ids, urgent, due = nil, {}, false, {}
    for i = 1, 5 do   -- key, Shift, Ctrl, Alt, Ctrl + Shift
        local s = list[i]
        if s and (s.spell or s.item or ns.stepPress.Id(s)) and not (s.idle or s.standby or s.faded or s.pinned or s.away) then
            local what = string.format("%s on %s", tostring(s.spell or s.label or s.item), X.PRESS_NAME[i])
            local why
            if s.kind == "rez" then
                if deadFriend then why = what .. ": a dead friend is targeted" end
            elseif s.kind == "dispel" then
                -- (0.35.737) A poison or curse on you: the button with its cure shows, so you can press
                -- it ("I had poison on me, and then I got out of combat and all of my buttons disappeared").
                if s.onYou then why = what .. ": it cures what's on you" end
            elseif s.rest then
                why = what .. " is due (rest)"
            elseif s.kind == "action" then
                why = what .. ": out in the world"
            elseif not X.STANDBY[s.kind or ""] then
                why = what .. " is due (" .. tostring(s.kind or "no kind") .. ")"
            end
            if why then
                first = first or why
                urgent = urgent or s.urgent == true
                due[#due + 1] = s
                ids[#ids + 1] = ns.stepPress.Id(s) or s.spell and ("spell:" .. s.spell) or ("item:" .. (tostring(s.item):match("(%d+)") or tostring(s.item)))
            end
        end
    end
    if not first then return nil end
    return first, not urgent and ids or nil, due   -- (26.52.54: your line is out: that never goes quiet)
end
function X.Due(list, hostile, deadFriend) return X.DueWhy(list, hostile, deadFriend) ~= nil end

-- (0.35.935) Why each of buttons 2-4 is on screen or not, since when, and its last changes: read by the
-- diagnostics ("buttons up"), so "it never disappears" has the game's own answer.
X.UP_KEEP = 6
X.GUARD = "the one you protect is under attack"
X.up = {}   -- [b] = { shown, why, since (GetTime), log = { "17:02:11 up: ..." } }
-- Pure but for the table it keeps: note button b's state; true when it changed.
function X.NoteUp(b, shown, why, now, stamp)
    shown = shown and true or false
    why = tostring(why or (shown and "?" or "nothing due"))
    local u = X.up[b]
    if not u then u = { log = {} }; X.up[b] = u end
    if u.shown == shown and u.why == why then return false end
    u.shown, u.why, u.since = shown, why, now
    u.log[#u.log + 1] = string.format("%s %s: %s", stamp or "", shown and "up" or "hidden", why)
    while #u.log > X.UP_KEEP do table.remove(u.log, 1) end
    return true
end
function X.UpLines(now)
    now = now or GetTime()
    local out = { "Flow buttons up (why each is on screen out of a fight; a spell you gave a press never keeps one up):" }
    for b = 2, J() and J().Count() or 1 do
        local u = X.up[b]
        if not u then
            out[#out + 1] = string.format("  button %d: not looked at yet this session", b)
        else
            out[#out + 1] = string.format("  button %d: %s for %s: %s", b, u.shown and "UP" or "hidden", ns.cooldowns and ns.cooldowns.Words(now - (u.since or now)) or "?", u.why)
            for i = #u.log - 1, 1, -1 do out[#out + 1] = "    before: " .. u.log[i] end
        end
    end
    local okW, where = pcall(ns.look.NearLine)   -- (26.53.296)
    if okW and where then out[#out + 1] = "  Flow Look: " .. where end
    out[#out + 1] = "  buttons unlocked to move: " .. tostring(not (ns.db and ns.db.rotation and ns.db.rotation.locked))
        .. "; shown for edit mode now: " .. tostring(ns.buttonPreview and ns.buttonPreview.active or false)
    -- (0.35.948: going quiet, staying after a press, always show.)
    local BS = ns.buttonsStay
    local okL, lines = pcall(function() return BS and BS.Lines and BS.Lines(now) end)
    for _, l in ipairs(okL and lines or {}) do out[#out + 1] = l end
    return out
end
-- Pure: the host button's reason to be up. near: why a press of Flow Look's key can be of use here, in words
-- (Nav/LookNear.lua L.Near), or nil: it can't, or there's nothing to look for; why, quiet: what its jobs say
-- (X.DueWhy, ButtonsStay.lua). -> why, quiet
-- (26.53.296: it was up for any name to look for. "Why does button 4 stay active all the time?": the mob was 1,296 yd away.)
function X.HostWhy(near, why, quiet)
    if near and (not why or quiet) then return near, false end
    return why, quiet
end
-- Pure: why it's hidden, and that Flow Look's key is no reason either just now. away: Nav/LookNear.lua L.AwayWords.
function X.AwayWords(words, away) return away and (words .. "; " .. away) or words end
-- The button's show or hide out of a fight (pure: due, unlocked, previewing -> shown?).
function X.Wanted(due, unlocked, previewing) return (due or unlocked or previewing) and true or false end
local function deadFriendTarget()
    local yes = E.Yes
    return UnitExists("target") and yes(UnitIsDead("target"), false) and yes(UnitIsFriend("player", "target"), false) or false
end

-- Out of a fight: what each shows and casts, four times a second.
-- (0.35.805) Its own row in /flow perf, by part (the plan, the presses set, the pictures): its
-- OnUpdate row was Flow's biggest out of a fight.
X.PERF = "buttons 3 and 4 (4/s)"
local mark = ns.perf.Marker(X.PERF)
local function refresh()
    mark()
    local def = E.Definition and E:Definition()
    local ctx = E.lastCtx
    -- (0.35.576) One plan for buttons 3 and 4: each one's theme, nothing twice, nothing the
    -- target and self buttons cast (ButtonPlan.lua). Without it: each button's own jobs, as before.
    local BP = ns.buttonPlan
    local okP, plan = false, nil
    if BP then okP, plan = pcall(BP.Extras, false) end
    mark("the plan")
    -- (26.53.232) Or attackers on the one a quest has you protect: you're in no fight and target nobody, and the buttons were
    -- gone just then (StartedLog.lua).
    local guard = ns.startedLog.Attacked()
    local hostile = ctx and ctx.hostile == true or guard
    local deadFriend = deadFriendTarget()
    local unlocked = not (ns.db and ns.db.rotation and ns.db.rotation.locked)
    local previewing = ns.buttonPreview and ns.buttonPreview.active or false
    local host = X.Host()
    local handed = false   -- (the host's key changed hands)
    for b, btn in pairs(btns) do
        if shown[b] then   -- (0.35.592: a hidden one too, so it comes back when something is due)
            local list
            if okP and plan then
                list = BP.List(plan[b])
                if not next(list) then list = nil end
            else
                local ok, l = pcall(X.Steps, b, ctx, def)
                list = ok and l or nil
            end
            local isHost = (b == host)
            -- (The key is Flow Look's: it casts nothing of the plan's, unless it's lent: X.LooksKey.)
            local lent = isHost and okP and plan ~= nil and list ~= nil and list[1] ~= nil
            if isHost and not lent then list = X.HostSteps(list) end
            handed = X.Lend(btn, lent or (isHost and X.StillPressed(btn, b, GetTime()))) or handed
            setAction(b, list)
            mark("presses")
            show(b, list)
            X.Glow(b, okP and BP ~= nil and list ~= nil and list[1] ~= nil and BP.CycleStep(b) == list[1])
            mark("pictures")
            local why, ids, due = X.DueWhy(list, hostile, deadFriend)
            if why and guard and not (ctx and ctx.hostile) then why = X.GUARD end
            -- (0.35.948) A due thing shown and not pressed for a while goes quiet; a press keeps the button a
            -- few seconds; "Always show" keeps it for good, with its key's spell (ButtonsStay.lua).
            local BS = ns.buttonsStay
            local quiet, kept = false, nil
            if BS then
                local okQ, q = pcall(BS.Quiet, b, (why and not hostile) and ids or nil, GetTime(), hostile, due)
                quiet = okQ and q == true
                local okK, k = pcall(BS.KeptWhy, b, GetTime())
                kept = okK and k or nil
            end
            -- (The host button is up while one Flow Look looks for is in sight or near, as the small button is: that
            -- isn't a due job, so it never goes quiet, nor when another job of the button has: its key is the way to
            -- target the mob. With nothing to look for, or none near, it follows the button's own rules: hidden, or
            -- "Always show" keeps it with Flow Look's picture. Its key is the same either way.)
            local near, nearWhy
            if isHost then near, nearWhy = ns.look.Near() end
            why, quiet = X.HostWhy(near and nearWhy or nil, why, quiet)
            local want = X.Wanted(why ~= nil and not quiet, unlocked, previewing or kept ~= nil)
            -- (0.35.935: which press, or what else, keeps it up.)
            local words = (why and not quiet and why) or (unlocked and "the buttons are unlocked to move") or (previewing and "edit mode shows every button")
                or kept or (quiet and BS.QuietWords(why)) or ns.buffButton.NothingWords(b)
            -- (Words that stay the same as you walk: the log has a line for each change. The yards: X.UpLines.)
            if not want then words = X.AwayWords(words, (isHost or (list and list[1] and list[1].away)) and ns.look.AwayWords() or nil) end
            if X.NoteUp(b, want, words, GetTime(), date("%H:%M:%S")) or want ~= btn:IsShown() then
                ns:Log("buttons", string.format("button %d %s: %s", b, want and "shown" or "hidden", words))
            end
            if want ~= btn:IsShown() then btn:SetShown(want) end
        end
    end
    if handed and ns.look and ns.look.SafeApply then ns.look.SafeApply() end
    pcall(ns.buffCycle.Look)
end
-- (26.53.4) A button's edge on the beat while the buff cycle is on its key ("the little thing that flashes like it'll
-- tell me to heal myself"); else its own colour.
function X.Glow(b, on)
    local btn = btns[b]
    ns.buffCycle.Glow(btn.edge, on, function()
        local c = edgeColour(b)
        btn.edge:SetColorTexture(c[1] or 0.4, c[2] or 0.8, c[3] or 0.4, 0.9)
    end)
end
refresh = ns.perf.Wrap(X.PERF, refresh)
local ticker = CreateFrame("Frame")
local gap = ns.calm.Gap(X.TICK)
ns.perf.SetOnUpdate(ticker, function()
    X.pokeNow = nil
    if InCombatLockdown() or not J() or ns.firstUp.Holds() then return end
    ns.fallBack.Run("buttons 3 and 4", refresh)
end, function() return X.pokeNow and 0 or gap() end)

-- (26.52.54) Your line went out or came in: buttons 2 to 4 look again at the next frame, as button 1 does (E.Poke).
-- A press in the quarter second between would cast again and lose the line.
-- (26.52.55) So too when a fight ends, you target something else or a corpse is emptied: looting and skinning are theirs
-- now, and the press right after a kill was for the step before. Out of a fight only: in one their keys can't change.
X.POKE_ON = { "PLAYER_REGEN_ENABLED", "PLAYER_TARGET_CHANGED", "LOOT_CLOSED" }
function X.Poke()
    if InCombatLockdown() then return end
    X.pokeNow = true
    if ns.buffButton then ns.buffButton.pokeNow = true end
    if ns.buttonPlan then ns.buttonPlan.Invalidate() end
end
for _, event in ipairs({ "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
    ns:On(event, function(unit) if unit == "player" then X.Poke() end end)
end
for _, event in ipairs(X.POKE_ON) do ns:On(event, function() X.Poke() end) end

-- (0.35.584) Holding a modifier: the big icon becomes what that press casts, as on the target and
-- self buttons ("when I hold the modifiers, I do not see the icon updating"). Only the picture
-- changes, so it works in a fight too. Pure: the list index for a held modifier (nil: none).
X.HELD_INDEX = { shift = 2, ctrl = 3, alt = 4, more = 5 }
function X.HeldIndex(mod) return mod and X.HELD_INDEX[mod] or nil end
-- Pure: the words above the key while a modifier is held ("SHIFT +"), or nil.
X.HELD_LABEL = { shift = "SHIFT", ctrl = "CTRL", alt = "ALT", more = "C+S" }
function X.HeldText(mod) return mod and X.HELD_LABEL[mod] and (X.HELD_LABEL[mod] .. " +") or nil end
-- Pure: the press's name in a tooltip ("CTRL + SHIFT" for the fifth).
X.PRESS_WORDS = { "SHIFT", "CTRL", "ALT", "CTRL + SHIFT" }
function X.PressWords(i) return X.PRESS_WORDS[i] end
-- A small icon's tooltip: the spell's (or item's) own, the press that casts it, and why. Written into tt.
function X.FillPress(tt, s, i, b)
    local BT = ns.buttonTip
    local own = BT.Own(tt, s)
    if own then tt:AddLine(" ") end
    local held = X.PressWords(i) or "?"
    tt:AddLine(BT.PressLine(string.format("%s + button %d's key", held, b or 0), s, own), 1, 0.82, 0)
    if s.reason then tt:AddLine(s.reason, 1, 1, 1, true) end
    tt:AddLine("Click: cast it" .. ((s.kind == "heal") and " (on a friendly player you target, else you)." or "."), 1, 0.65, 0)
    tt:AddLine("Hold " .. held .. ": the big icon shows it. In a fight it's set at the pull.", 0.7, 0.7, 0.7, true)
end
function X.PressTip(owner, s, i, b)
    if not (owner and s) then return false end
    ns.Tip(owner, "ANCHOR_BOTTOM")
    X.FillPress(GameTooltip, s, i, b)
    -- (0.35.784) What Flow wrote, before the game shows it (the self-test tells Flow's part from the game's).
    X.lastTip = {}
    for k = 1, (GameTooltip.NumLines and GameTooltip:NumLines() or 0) do
        local fs = _G["GameTooltipTextLeft" .. k]
        X.lastTip[#X.lastTip + 1] = fs and fs:GetText() or ""
    end
    GameTooltip:Show()
    return true
end
-- Pure: the modifier to name above the key: the one held, if that press casts something.
function X.HeldTagMod(mod, step) return (mod and step) and mod or nil end
-- (0.35.688) The held modifier above the key, and the cooldown sweep of what the press casts now.
function X.PaintHeld(btn, mod, step)
    if not btn then return end
    local text = ns.HeldTagShown() and X.HeldText(mod) or nil   -- (0.35.838: hidden with the press names)
    if btn.modTag then
        btn.modTag:SetText(text or "")
        btn.modTag:SetShown(text ~= nil)
    end
    if btn.sweep then
        -- (0.35.935) And the time left in the middle, as buttons 1 and 2 have it: "I cast Tranquility and it
        -- doesn't show the cooldown timer". There was only the sweep. Flow's number where it can read the
        -- time; in a fight the game's own (ns.SetCooldownFrame turns its numbers on).
        local txt = ""
        if step and (step.spell or step.item) and ns.SetCooldownFrame then
            local ok, how, start, dur = pcall(ns.SetCooldownFrame, btn.sweep, step)
            if ok and not ns.GameCounts(how) then txt = ns.CooldownText(start, dur, GetTime()) end
        else
            pcall(btn.sweep.SetCooldown, btn.sweep, 0, 0)
        end
        if btn.timer then btn.timer:SetText(txt) end
    end
    -- (0.35.992) The key's own face as the small icons have it: the bar of what it's waiting for (mana, rage,
    -- energy) and greyed while it can't be cast. "Button 2's key itself does not show it, and I don't think
    -- button 3 or 4 show it, though their modifier buttons do." (Not the target button's key: Flow Look's picture.)
    if step and (step.spell or step.item) and not (btn.isHost and not btn.heldStep) then
        if ns.PaintPower then pcall(ns.PaintPower, btn, step) end
        if ns.StepStatus and ns.StatusLook and btn.icon then
            local okS, txt, tv = pcall(ns.StepStatus, step, GetTime())
            if okS then
                local grey, r, g, b = ns.StatusLook((btn.timer and btn.timer:GetText()) or txt or "", tv)
                btn.icon:SetDesaturated(grey)
                btn.icon:SetVertexColor(r, g, b)
            end
        end
    elseif ns.PaintPower then
        pcall(ns.PaintPower, btn, nil)
        if step and not btn.isHost and btn.icon then btn.icon:SetVertexColor(1, 1, 1) end   -- (reeling in: not the last spell's red)
    end
end
-- (0.35.935) The small icons' cooldowns: the game's sweep and the time left on each, greyed while it
-- can't be cast, as button 1's and button 2's small icons (ns.PaintStatus). They were bare pictures.
-- Only pictures change (a texture, a font string, a cooldown frame of Flow's own): fine in a fight.
function X.PaintPresses(btn, now)
    if not (btn and ns.PaintStatus) then return 0 end
    local n = 0
    for i, p in ipairs(btn.presses or {}) do
        local s = btn.flowSteps and btn.flowSteps[i + 1]
        if s and p.cd and p:IsShown() then
            if pcall(ns.PaintStatus, p.tex, p.timer, s, now or GetTime(), p.cd) then n = n + 1 end
        end
    end
    return n
end
-- (0.35.864) Which press is held, on buttons 3 and 4: the big icon (only with "Show the modifier's spell
-- on the big button" ticked: HeldRing.lua HR.BigMod) and "CTRL +" over the key. Painted when a modifier
-- goes down or up (MODIFIER_STATE_CHANGED: HR.Refresh calls X.PaintMods) and when a button's spells change
-- (show); it was polled 20 times a second. Only pictures change, so it works in a fight too.
local heldWas = {}
-- Pure: a press's slot name for press i (1: Shift ... 4: Ctrl + Shift), as Queue.lua's Q.ORDER has them.
X.PRESS_SLOT = { "shift", "ctrl", "alt", "more" }
-- A button's small icons, for the ring (HeldRing.lua HR.PaintDeck).
function X.DeckEntries(btn)
    local out = {}
    for i, p in ipairs(btn and btn.presses or {}) do out[#out + 1] = { slot = X.PRESS_SLOT[i], frame = p, label = p.mod } end
    return out
end
-- Button btn's big icon and tag for big (the held modifier the big icon follows, nil: the key's own).
-- force: paint even when the press is the same (its spells just changed).
function X.PaintButtonMod(btn, big, force)
    if not btn then return end
    local i = X.HeldIndex(big)
    local s = i and btn.flowSteps and btn.flowSteps[i] or nil
    btn.heldStep, btn.heldTag = s, X.HeldTagMod(big, s)
    local key = s and tostring(s.spell or s.item) or false
    if heldWas[btn] == key and not force then return end
    heldWas[btn] = key
    -- (0.35.989) The key's own picture is what show() painted from the key's attribute: a held key showed its
    -- spell greyed (0.35.876), in full colour once a modifier was let go, and pressing it cast nothing.
    local pic = s or btn.flowStep
    -- (The target job) The target button's own key is Flow Look's: its picture when no press is held.
    if btn.isHost and not s and ns.look and ns.look.HostView then
        btn.icon:SetTexture((ns.look.HostView()))
        X.PaintHeld(btn, btn.heldTag, nil)
        return
    end
    if force then
        btn.icon:SetTexture(stepIcon(pic) or "Interface\\Icons\\INV_Misc_QuestionMark")
    elseif pic then
        btn.icon:SetTexture(stepIcon(pic) or "Interface\\Icons\\INV_Misc_QuestionMark")
        btn.icon:SetDesaturated(false)
    end
    -- (0.35.736) "CTRL +" only when that press casts something: the two redraws agree.
    X.PaintHeld(btn, btn.heldTag, pic)
end
-- Every shown button, as what's held is now (mod: given, else read).
function X.PaintMods(mod)
    if mod == nil then mod = ns.heldRing.Mod() end
    local big = ns.heldRing.BigMod(mod)
    for b, btn in pairs(btns) do
        if shown[b] then X.PaintButtonMod(btn, big) end
    end
end
ns:Register("pressDeck", "buttons 3 and 4", function()
    local out = {}
    for b, btn in pairs(btns) do
        if shown[b] then for _, e in ipairs(X.DeckEntries(btn)) do e.b = b; out[#out + 1] = e end end
    end
    return out
end)
-- (In a fight the four-a-second redraw stops: the sweep of what the press casts now is kept up here.)
local heldDriver = CreateFrame("Frame")
ns.perf.SetOnUpdate(heldDriver, function()
    local now = GetTime()
    for b, btn in pairs(btns) do
        if shown[b] and btn:IsShown() then
            X.PaintHeld(btn, btn.heldTag, btn.heldStep or btn.flowStep)
            X.PaintPresses(btn, now)
        end
    end
end, ns.calm.Gap(0.25))

-- Pure: what a button keeps at the pull: its heals (they still matter in a fight), in order;
-- buffs, food and cures wait for the end of it.
function X.FightSteps(list)
    local out = {}
    for _, s in ipairs(list or {}) do if s.kind == "heal" then out[#out + 1] = s end end
    return #out > 0 and out or nil
end
-- The pull: the heals stay (on whoever your mouse is over, or a friend you target, else you).
function X.Pull()
    if not J() then return end
    -- (26.52.54) First of all each key is a click on its button again: it can't be once the fight has begun.
    if X.ForgetCommands(btns) then X.BindKeys() end
    -- (0.35.576) The plan's fight steps: attacks, heals, your potion, Rebirth, each on its press.
    local BP = ns.buttonPlan
    local okP, plan = false, nil
    if BP then okP, plan = pcall(BP.Extras, true) end
    -- (26.53.4) The host's key back to Flow Look, last of all that can change: bound below, once the button is set.
    local handed = false
    for b, btn in pairs(btns) do
        if shown[b] then
            handed = X.Lend(btn, false) or handed
            X.Glow(b, false)
            local list
            if okP and plan then
                list = BP.List(plan[b])
                -- (0.35.838) Its key: not a spell that drops your form or stealth unless your health is
                -- critical (FormSpells.lua FS.FightKey); its presses stay as they are.
                local FS = ns.formSpells
                if list[1] and list[1].spell and FS and FS.FightKey then
                    -- (0.35.989) Held: no picture of a spell the key won't cast (0.35.876 showed it greyed).
                    list[1] = (FS.FightKey(list[1], b))
                end
                if not next(list) then list = nil end
            else
                list = { J().Has(b, "heal") and X.HealStep(b) or nil }
                list = X.FightSteps(X.Order({ x = list }, { { key = "x" } }))
            end
            -- (The host's key is Flow Look's in a fight as out of one: the same list either way.)
            if b == X.Host() then list = X.HostSteps(list) end
            setAction(b, list)
            show(b, list)
            -- (0.35.592) Hidden out of the fight with nothing due: back for the fight (the last moment
            -- the game lets a secure button show).
            if list and next(list) and not btn:IsShown() then btn:Show() end
        end
    end
    if handed and ns.look and ns.look.Pull then ns.look.Pull() end
end
ns:On("PLAYER_REGEN_DISABLED", function() ns.fallBack.Must("buttons 3 and 4", X.Pull) end)
ns:On("PLAYER_REGEN_ENABLED", function() if pending then X.Refresh() end end)
ns:On("PLAYER_ENTERING_WORLD", function() if not ns.firstUp.Holds() then pcall(X.Refresh) end end)
-- (FirstUp.lua) Buttons 3 and 4 and what each press casts: { ["3"] = { ["1"] = step (the key), ["2"] = Shift's ... } }.
-- (Text for the numbers: a list with holes doesn't come back from the saved file as it was.)
function X.Keep()
    local out = {}
    for b, btn in pairs(btns) do
        if shown[b] then
            local list = X.Truth(btn.flowSteps, reader(btn), X.LooksKey(b), btn.flowKeyText)
            local row = {}
            for i = 1, 1 + #X.PRESSES do row[tostring(i)] = ns.firstUp.Plain(list[i]) end
            out[tostring(b)] = row
        end
    end
    return out
end
function X.Restore(k)
    for b, btn in pairs(btns) do
        local row = shown[b] and k[tostring(b)]
        if row then
            local list = {}
            for i = 1, 1 + #X.PRESSES do list[i] = row[tostring(i)] end
            if b == X.Host() then list[1] = nil end
            btn.flowText = nil
            setAction(b, list)
            show(b, list)
            if next(list) and not btn:IsShown() then btn:Show() end
        end
    end
end
ns:Register("firstUp", "buttons 3 and 4", { order = 50, keep = X.Keep, run = function(k)
    X.Refresh()
    if k then X.Restore(k) end
    return not pending
end, live = X.Refresh, paint = function()
    for b, btn in pairs(btns) do if shown[b] and btn.flowSteps then show(b, btn.flowSteps) end end
end })

X._Buttons = function() return btns end   -- (tests)
X._Asking = function(on) asking = on end    -- (tests)
