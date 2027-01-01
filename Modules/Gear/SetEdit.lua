-------------------------------------------------------------------------------
-- Flow - Gear/SetEdit.lua
-- Editing a gear set from its icon on your bags (26.52.83).
--
-- "I also right-clicked on the gear set items so that I could adjust them, and I can't do anything."
-- The menu opened, but all it had was putting the set on, its picture and the icons' size. Now, from a
-- right-click on the icon (SetIcons.lua):
--   * Save what you wear into it (asks first). The slots it leaves alone stay left alone;
--   * Pieces: every slot with its piece. A slot can be left alone (a click on the set then doesn't touch it), or
--     take what you're wearing there now;
--   * Rename, Delete (asks first; Flow keeps a copy to bring back: SetCopies.lua).
--
-- Everything is the game's own (C_EquipmentSet). It has one way to change a set: save what you're wearing over
-- it, but for the slots told to be left alone. So one slot is changed by putting the whole set on, saving it and
-- putting your own gear back. If any piece of the set isn't there to put on, nothing is saved: the set would
-- have lost it. The game does none of this in a fight.
-------------------------------------------------------------------------------

local _, ns = ...
local SE = {}
ns.setEdit = SE

local CE = C_EquipmentSet
local equip = (C_Item and C_Item.EquipItemByName) or EquipItemByName
SE.SETTLE = 1.2      -- seconds for a set to go on
SE.STEP = 0.4        -- between two pieces
SE.NAME_MAX = 16     -- letters the game takes

-- Is Flow in the middle of swapping gear for a set? (One question, for whatever saves or follows your sets.)
function SE.Busy()
    local K, SB = ns.keepSets, ns.setBuild
    return (SE.busy or (K and K.topping) or (SB and SB.busy)) and true or false
end
-- Can a set be changed now? -> true, or false having said why
SE.FIGHT = "The game keeps gear sets as they are in a fight: try again after it."
function SE.InFight() return InCombatLockdown() and true or false end   -- (the tests stand in for it)
function SE.Can()
    if SE.InFight() then ns:Print(SE.FIGHT) return false end
    if SE.Busy() then ns:Print("Flow is still swapping your gear: try again in a moment.") return false end
    return true
end

-- The game's calls, in one place (the tests stand in for this).
function SE.Call(what, ...)
    local fn = CE and CE[what]
    if not fn then return false, "this game has no " .. tostring(what) end
    return pcall(fn, ...)
end
function SE.Equip(link, slot) if equip and link then return pcall(equip, link, slot) end return false end

-- Saves what you wear with fn, leaving `ignored` slots ({ [slot] = true }) alone. -> ok, error
local function saving(ignored, fn)
    -- (Slots flagged by an open Equipment Manager are for its own next save, not for this one.)
    if CE and CE.ClearIgnoredSlotsForSave then SE.Call("ClearIgnoredSlotsForSave") end
    local flagged = {}
    for slot in pairs(ignored or {}) do
        if not SE.Call("IgnoreSlotForSave", slot) then
            -- (Can't be left alone: saved, it would be a piece you never put in.)
            for _, s in ipairs(flagged) do SE.Call("UnignoreSlotForSave", s) end
            return false, "this game can't leave a slot alone"
        end
        flagged[#flagged + 1] = slot
    end
    local ok, err = fn()
    if CE and CE.ClearIgnoredSlotsForSave then SE.Call("ClearIgnoredSlotsForSave")
    else for _, s in ipairs(flagged) do SE.Call("UnignoreSlotForSave", s) end end
    return ok, err
end

-- What you wear over a set the game has. name, by: the set and what changes it ("Build sets"): what it was before is kept
-- to go back to (SetCopies.lua). For a set you chose to change yourself; what Flow changes goes through SE.SaveOver.
function SE.SaveInto(id, ignored, name, by)
    if name and ns.setCopies then ns.setCopies.KeepBefore(id, name, by, ignored) end
    return saving(ignored, function() return SE.Call("SaveEquipmentSet", id) end)
end
-- What you wear as a new set.
function SE.Create(name, icon, ignored)
    return saving(ignored, function() return SE.Call("CreateEquipmentSet", name, icon) end)
end
-- (26.53.1) What Flow itself saves over a set: only with every other piece of the set on you, so it's never another
-- spec's gear. changed: { [slot] = true } the slots that got something new. Something on you in a slot the set has nothing
-- for isn't put in: the set leaves that slot alone. -> ok, error, the pieces that aren't on
function SE.SaveOver(set, changed, by)
    local SX = ns.setChange
    local items, ignored, worn = SX.Items(set.id), (SX.Ignored(set.id)), SX.Worn()
    local off = SE.NotOn(items, ignored, worn, changed)
    if #off > 0 then return false, SX.Name(off[1]) .. ", a piece of it, isn't on you", off end
    return SE.SaveInto(set.id, SE.IgnoredAfter(ignored, {}, nil, SE.Strays(items, ignored, worn, changed)), set.name, by)
end

-- A set Flow has a recipe for (Fishing: only its pole) that you changed yourself: yours now, not built again (SR.FixSlots).
function SE.Yours(name)
    local key = ns.setRecipes and ns.setRecipes.KeyOf(name)
    if not key then return nil end
    ns.db.gear.slotFix = ns.db.gear.slotFix or {}
    ns.db.gear.slotFix[key] = 99
    return key
end

local function after()
    C_Timer.After(0.6, function()
        local G = ns.gear
        if G and G.sets then pcall(G.sets.Refresh, G.sets) end
        if ns.disposition then ns.disposition:Invalidate() end
        if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
        if ns.setIcons then ns.setIcons.Refresh() end
    end)
end

-- What you're wearing, saved into this set. -> true when the game was asked
function SE.SaveWorn(set)
    if not (set and set.id) or not SE.Can() then return false end
    local ignored = ns.setChange.Ignored(set.id)
    local ok, err = SE.SaveInto(set.id, ignored, set.name, "you saved your gear into it")
    ns:Log("gear", string.format("saved what's worn into the set '%s': %s", tostring(set.name), ok and "ok" or tostring(err)))
    local n = 0
    for _ in pairs(ignored) do n = n + 1 end
    ns:Print(ok and string.format("Your %s set is now what you're wearing%s.", set.name, n > 0 and string.format(" (%d slot%s left alone, as before)", n, n == 1 and "" or "s") or "")
        or string.format("Couldn't save your %s set: %s", tostring(set.name), tostring(err)))
    if ok then SE.Yours(set.name) end
    after()
    return ok and true or false
end

-------------------------------------------------------------------------------
-- One slot
-------------------------------------------------------------------------------
-- Pure: the set's pieces that aren't on you: may it be saved? A piece on the other hand or finger counts as on.
--   items { [slot] = id }, ignored, worn { [slot] = { id } }; but { [slot] = true }: slots that don't matter
--   -> { { slot, id } }
function SE.NotOn(items, ignored, worn, but)
    local out, left = {}, {}
    but = but or {}
    for s, w in pairs(worn or {}) do left[s] = w.id end
    local function wants(s) return items[s] and items[s] > 1 and not (ignored and ignored[s]) and not but[s] end
    for s in pairs(items or {}) do if wants(s) and left[s] == items[s] then left[s] = false end end
    for s in pairs(items or {}) do
        if wants(s) and left[s] ~= false then
            local tw = ns.setChange.TWIN[s]
            if tw and left[tw] == items[s] then left[tw] = nil else out[#out + 1] = { slot = s, id = items[s] } end
        end
    end
    table.sort(out, function(a, b) return a.slot < b.slot end)
    return out
end

-- Pure: slots you wear something in that the set has nothing for (it empties them): saved as you stand, they'd go in.
function SE.Strays(items, ignored, worn, but)
    local out = {}
    for s in pairs(worn or {}) do
        if not (items[s] or (ignored and ignored[s]) or (but and but[s])) then out[#out + 1] = s end
    end
    table.sort(out)
    return out
end
-- Pure: the slots that change together: both hands when a two-hander goes in or out, else the one.
function SE.Together(slot, how, twoNow, twoSet)
    if how == "worn" and (slot == 16 or slot == 17) and (twoNow or twoSet) then return { [16] = true, [17] = true } end
    return { [slot] = true }
end
-- Pure: what a change saves. how: "alone" (leave the slots as you wear them) or "worn" (take what you wear there)
--   -> the slots the set then leaves alone
function SE.IgnoredAfter(ignored, slots, how, strays)
    local out = {}
    for s in pairs(ignored or {}) do out[s] = true end
    for _, s in ipairs(strays or {}) do out[s] = true end
    for s in pairs(slots) do out[s] = how == "alone" or nil end
    return out
end

-- Changes one slot of a set. how: as above. done(ok, text)
function SE.SetSlot(set, slot, how, done)
    done = done or function(_, text) ns:Print(text) end
    if not (set and set.id) or not SE.Can() then return false end
    local SX = ns.setChange
    local items, ignored = SX.Items(set.id), (SX.Ignored(set.id))
    local before = SX.Worn()
    local word = (SX.SLOTS[slot] or "slot"):lower()
    local slots = SE.Together(slot, how, before[16] and SX.Two(before[16]), items[16] and SX.Two({ id = items[16], link = "item:" .. items[16] }))
    local function save()
        local worn = SX.Worn()
        local want = SE.IgnoredAfter(ignored, slots, how, SE.Strays(items, ignored, worn, slots))
        local off = SE.NotOn(items, ignored, worn, slots)
        if #off > 0 then
            return false, string.format("Flow left your %s set as it was: %s couldn't be put on (in your bank, or gone), and saving would have lost it from the set.", set.name, SX.Name({ id = off[1].id }))
        end
        local ok, err = SE.SaveInto(set.id, want, set.name, "you changed its " .. word)
        ns:Log("gear", string.format("set '%s', %s: %s -> %s", set.name, word, how, ok and "ok" or tostring(err)))
        if not ok then return false, string.format("Couldn't change your %s set: %s", set.name, tostring(err)) end
        SE.Yours(set.name)
        if how == "alone" then return true, string.format("Your %s set leaves your %s alone now: whatever you wear there stays on.", set.name, word) end
        local w = before[slot]
        return true, w and string.format("%s is in your %s set now.", SX.Name(w), set.name) or string.format("Your %s set has nothing for the %s now: putting it on empties that slot.", set.name, word)
    end
    -- All of it on already (but for this slot): saved as it is.
    if #SE.NotOn(items, ignored, before, slots) == 0 and #SE.Strays(items, ignored, before, slots) == 0 then
        local ok, text = save()
        after()
        done(ok, text)
        return ok
    end
    local mine = {}   -- (this change: a later one, or a test's end, calls off what's left of it)
    SE.busy = mine
    local ok, err = SE.Call("UseEquipmentSet", set.id)
    if not ok then
        SE.busy = nil
        done(false, string.format("Couldn't put your %s set on to change it: %s", set.name, tostring(err)))
        return false
    end
    C_Timer.After(SE.SETTLE, function()
        if SE.busy ~= mine then return end
        if SE.InFight() then
            SE.busy = nil
            return done(false, string.format("A fight started while Flow was changing your %s set: it's as it was, and you may be wearing it.", set.name))
        end
        -- (What you wore in that slot goes back on first: that's what's put in.)
        if how == "worn" then
            for _, s in ipairs({ 16, 17, slot ~= 16 and slot ~= 17 and slot or nil }) do
                if slots[s] and before[s] then SE.Equip(before[s].link, s) end
            end
        end
        C_Timer.After(how == "worn" and SE.STEP * 2 or 0, function()
            local okS, text
            if SE.InFight() then okS, text = false, string.format("A fight started while Flow was changing your %s set: it's as it was.", set.name)
            else okS, text = save() end
            C_Timer.After(SE.STEP, function() SE.PutBack(before, function() SE.busy = nil; after() end) end)
            done(okS, text)
        end)
    end)
    return true
end
-- Your own gear back on, piece by piece; then fn.
function SE.PutBack(before, fn)
    local links = {}
    for slot, w in pairs(before) do links[slot] = w.link end
    ns.setBuild.PutBack(links, function() C_Timer.After(ns.setBuild.CALM, fn) end)
end

-------------------------------------------------------------------------------
-- Its name
-------------------------------------------------------------------------------
-- Pure: may a set be called this? taken: the names in use. -> the name, or nil and why not
function SE.NameOK(text, old, taken)
    local name = tostring(text or ""):match("^%s*(.-)%s*$")
    if name == "" then return nil, "a set needs a name" end
    if #name > SE.NAME_MAX then return nil, "the game takes up to " .. SE.NAME_MAX .. " letters" end
    if name == old then return nil, "that's its name already" end
    for _, n in ipairs(taken or {}) do if n == name then return nil, "you have a set called " .. name .. " already" end end
    return name
end
-- What Flow keeps by a set's name goes with it: its place, its picture, its spec.
function SE.Carry(old, new)
    local g = ns.db.gear
    ns.setOrder.Renamed(old, new)
    if g.setBefore and g.setBefore[old] then g.setBefore[new], g.setBefore[old] = g.setBefore[old], nil end
    for _, key in ipairs({ "setIcon", "setDefault" }) do
        local list = g[key]
        if list and list[old] ~= nil and list[new] == nil then
            list[new] = list[old]
            if key == "setIcon" then list[old] = nil end   -- (a default is every character's, by the name)
        end
    end
    local K = ns.keepSets
    local role = K and K.RoleOfSet(old)
    if role and not K.RoleOfSet(new) then
        g.setRoles = g.setRoles or {}
        g.setRoles[role] = new
    end
end
function SE.Rename(set, text)
    if not (set and set.id) or not SE.Can() then return false end
    local name, why = SE.NameOK(text, set.name, ns.setOrder.Names())
    if not name then ns:Print("Not renamed: " .. why .. ".") return false end
    local okI, _, icon = SE.Call("GetEquipmentSetInfo", set.id)
    local ok, err = SE.Call("ModifyEquipmentSet", set.id, name, okI and icon or nil)
    ns:Log("gear", string.format("set '%s' renamed '%s': %s", tostring(set.name), name, ok and "ok" or tostring(err)))
    if not ok then ns:Print("Couldn't rename your " .. set.name .. " set: " .. tostring(err)) return false end
    SE.Carry(set.name, name)
    after()
    return true
end
-- (Only our own key in the game's popup table: replacing the table itself taints every popup in the game.)
StaticPopupDialogs["FLOW_SET_NAME"] = {
    text = "A new name for your %s set:", button1 = "Rename", button2 = CANCEL or "Cancel",
    hasEditBox = true, maxLetters = SE.NAME_MAX,
    OnShow = function(self, data)
        local box, set = self.editBox or self.EditBox, data or self.data
        if box and set then box:SetText(set.name or ""); box:HighlightText(); box:SetFocus() end
    end,
    OnAccept = function(self, data)
        local box = self.editBox or self.EditBox
        SE.Rename(data or self.data, box and box:GetText())
    end,
    EditBoxOnEnterPressed = function(self, data)
        local dialog = self:GetParent()
        if SE.Rename(data or dialog.data, self:GetText()) then dialog:Hide() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function SE.AskName(set)
    if not SE.Can() then return false end
    return StaticPopup_Show("FLOW_SET_NAME", set.name, nil, set) ~= nil
end

-- Deleted in the game; Flow's copy (brought up to date first) stays, and SetCopies.lua says how it comes back.
function SE.Delete(set)
    if not (set and set.id) or not SE.Can() then return false end
    if ns.setCopies then pcall(ns.setCopies.Look, false) end
    local ok, err = SE.Call("DeleteEquipmentSet", set.id)
    ns:Log("gear", string.format("set '%s' deleted from its menu: %s", tostring(set.name), ok and "ok" or tostring(err)))
    if not ok then ns:Print("Couldn't delete your " .. tostring(set.name) .. " set: " .. tostring(err)) end
    after()
    return ok and true or false
end

-------------------------------------------------------------------------------
-- The menus
-------------------------------------------------------------------------------
-- "Are you sure", as a menu of its own: what happens (a line each), yes, no.
local function ask(title, words, yes, fn)
    local items = { { title = true, text = title } }
    for _, w in ipairs(words) do items[#items + 1] = { text = w, disabled = true } end
    items[#items + 1] = { text = yes, func = fn, yes = true }
    items[#items + 1] = { text = "No, leave it", func = function() end }
    ns.menu:Open(items)
end
SE.Ask = ask

-- A set's pieces: every slot, what the set has for it, and a menu for each.
function SE.PieceItems(set)
    local SX = ns.setChange
    local items, ignored = SX.Items(set.id), (SX.Ignored(set.id))
    local out = { { title = true, text = tostring(set.name) .. ": pieces", backText = "Pieces" } }
    for _, slot in ipairs(SX.ORDER) do
        local id = items[slot]
        local word = SX.SLOTS[slot]
        local what = ignored[slot] and "|cff999999left alone|r"
            or id and string.format("|T%s:14:14|t %s", tostring(SX.Icon({ id = id }) or 134400), SX.Name({ id = id })) or "|cff999999empty|r"
        out[#out + 1] = { text = word .. ": " .. what, opens = true, pieceSlot = slot,
            func = function() ns.menu:Open(SE.SlotItems(set, slot), { again = function() return SE.SlotItems(set, slot) end }) end }
    end
    return out
end
function SE.SlotItems(set, slot)
    local SX = ns.setChange
    local id, ignored = SX.Items(set.id)[slot], (SX.Ignored(set.id))
    local word, now = SX.SLOTS[slot], SX.Worn()[slot]
    local fight = SE.InFight()
    local out = { { title = true, text = set.name .. ": " .. word:lower() } }
    if fight then out[#out + 1] = { text = SE.FIGHT, disabled = true } end
    if not ignored[slot] then
        out[#out + 1] = { text = id and "Take it out: leave this slot alone" or "Leave this slot alone", disabled = fight, slotHow = "alone",
            tip = "Putting the set on then doesn't touch this slot: whatever you wear there stays on. Flow puts the set on for a moment, saves it, and puts your own gear back.",
            func = function() SE.SetSlot(set, slot, "alone") end }
    end
    if ignored[slot] or (now and now.id) ~= id then
        out[#out + 1] = { text = now and "Put in what you're wearing: " .. SX.Name(now) or "Have the set empty this slot (you wear nothing there)", disabled = fight, slotHow = "worn",
            tip = "Only this slot changes. Flow puts the set on for a moment with it, saves it, and puts your own gear back.",
            func = function() SE.SetSlot(set, slot, "worn") end }
    else
        out[#out + 1] = { text = "|cff999999To put another piece in: wear it, then come back here|r", disabled = true }
    end
    return out
end

-- The game's own Equipment Manager: the character window, opened as a click on its button does.
function SE.OpenGame()
    if SE.InFight() then ns:Print("The character window can't be opened from here in a fight: use its key.") return false end
    if CharacterFrame and CharacterFrame:IsShown() then ns:Print("Your character window is open: Equipment Manager is one of its tabs.") return true end
    if ns.infoBar.CallGame("click", "CharacterMicroButton") then return true end
    ns:Print("Flow couldn't open it: press the key of your character window, then its Equipment Manager tab.")
    return false
end

-- The first part of an icon's menu: what you'd do with the set.
function SE.MenuItems(set)
    local fight, SO = SE.InFight(), ns.setOrder
    local names = SO.Shown()
    local at = SO.At(names, set.name)
    local out = {}
    if fight then out[#out + 1] = { text = SE.FIGHT, disabled = true } end
    out[#out + 1] = { text = "Pieces", opens = true, disabled = not set.id, tip = "Every slot of the set: leave one alone, or put in what you're wearing there.",
        func = function() ns.menu:Open(SE.PieceItems(set), { again = function() return SE.PieceItems(set) end }) end }
    out[#out + 1] = { text = "Save what you wear into your " .. tostring(set.name) .. " set", opens = true, disabled = fight or not set.id, func = function()
        local on = ns.keepSets.SetOn()
        ask("Save into " .. set.name, { on and on ~= set.name and string.format("You're wearing your %s set: %s then holds that gear.", on, set.name) or "It then holds what you're wearing now.",
            "What it had before stays in this menu: \"Back to how it was\"." }, "Yes, save it", function() SE.SaveWorn(set) end)
    end }
    for _, it in ipairs(ns.setCopies and ns.setCopies.BackItems(set, fight) or {}) do out[#out + 1] = it end
    local tip = "The order of the icons on your bags, and wherever Flow lists your sets. You can also drag an icon. The game's own Equipment Manager keeps its own order: it has no way to change it."
    local function step(text, by, can)
        out[#out + 1] = { text = text, stay = true, disabled = not can, tip = tip, by = by,
            refresh = function(it)
                local now = SO.Shown()
                local i = SO.At(now, set.name)
                it.disabled = not (i and now[i + by])
            end,
            func = function() SO.Move(set.name, by) end }
    end
    step("Move left", -1, at and names[at - 1] ~= nil)
    step("Move right", 1, at and names[at + 1] ~= nil)
    out[#out + 1] = { text = "Order by name", stay = true, disabled = SO.Saved() == nil, tip = tip,
        refresh = function(it) it.disabled = SO.Saved() == nil end, func = function() SO.ByName() end }
    out[#out + 1] = { text = "Rename", disabled = fight or not set.id, func = function() SE.AskName(set) end }
    out[#out + 1] = { text = "Delete", opens = true, disabled = fight or not set.id, func = function()
        ask("Delete " .. set.name, { "Its gear stays where it is.", "Flow keeps a copy: Deleted sets brings it back." }, "Yes, delete it", function() SE.Delete(set) end)
    end }
    out[#out + 1] = { text = "Open the game's Equipment Manager", tip = "Your character window; the Equipment Manager is one of its tabs.", func = function() SE.OpenGame() end }
    return out
end
-- What this client's equipment sets can do, for the diagnostics.
SE.CALLS = { "SaveEquipmentSet", "ModifyEquipmentSet", "DeleteEquipmentSet", "GetIgnoredSlots", "GetItemLocations", "IgnoreSlotForSave", "ClearIgnoredSlotsForSave" }
function SE.Lines()
    local has, not_ = {}, {}
    for _, k in ipairs(SE.CALLS) do table.insert(CE and CE[k] and has or not_, k) end
    return { "  editing: " .. (#has > 0 and table.concat(has, ", ") or "none") .. (#not_ > 0 and "; not on this client: " .. table.concat(not_, ", ") or ""),
        "  order: " .. (ns.setOrder.Saved() and table.concat(ns.setOrder.Saved(), ", ") or "by name") }
end
