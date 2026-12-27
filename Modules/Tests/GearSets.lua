-- Self-tests for 26.52.83: what a gear set's icon would put on, the sets' order, and editing them
-- (Gear/SetChange.lua, SetOrder.lua, SetEdit.lua, SetIcons.lua).
local _, ns = ...
local with = ns.tests.With
local SX, SO, SE, SI = ns.setChange, ns.setOrder, ns.setEdit, ns.setIcons

local function p(id) return { id = id, link = "L" .. id } end
local function inBag(id, bag, slot) return { id = id, link = "L" .. id, bag = bag, slot = slot } end
-- A list as one line: "1 on 101@0:3 for 100 up; 17 off 200"
local function say(rows)
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = r.slot .. " " .. r.state .. (r.id and " " .. r.id or "") .. (r.bag and "@" .. r.bag .. ":" .. r.bagSlot or "")
            .. (r.off and " for " .. r.off.id or "") .. (r.up and " up" or "")
    end
    return table.concat(out, "; ")
end
local function change(d) return say(SX.Change(d)) end
-- The test runs even when it fails, and what it changed goes back.
local function keeping(t, fn)
    local g = ns.db.gear
    local was = {}
    for _, k in ipairs({ "setOrder", "setIcon", "setDefault", "setRoles" }) do
        was[k] = g[k]
        if type(g[k]) == "table" then local c = {}; for a, b in pairs(g[k]) do c[a] = b end; g[k] = c end
    end
    local ok, err = pcall(fn)
    for _, k in ipairs({ "setOrder", "setIcon", "setDefault", "setRoles" }) do g[k] = was[k] end
    SI.Leave()
    pcall(SI.Refresh)
    t:ok(ok, "ran whole: " .. tostring(err))
end

ns:Register("test", "gear sets: what a click changes, only the pieces not on yet, each from its own bag slot", function(t)
    t:eq(change({ set = { [1] = 101, [5] = 105 }, worn = { [1] = p(100), [5] = p(105) }, bags = { inBag(101, 0, 3) } }),
        "1 on 101@0:3 for 100", "the helm goes on; the chest is on already")
    t:eq(change({ set = { [5] = 105 }, worn = { [5] = p(105), [1] = p(100) }, bags = {} }), "", "all of it on: nothing")
    t:eq(change({ set = { [5] = 105 }, worn = {}, bags = { inBag(105, 1, 1), inBag(105, 2, 2) } }), "5 on 105@1:1", "two of the same: one of them")
    t:eq(change({ set = { [5] = 105 }, worn = {}, bags = { inBag(105, 1, 1), inBag(105, 2, 2) }, at = { [5] = { bag = 2, slot = 2 } } }),
        "5 on 105@2:2", "and the one the game says")
    t:eq(change({ set = { [5] = 105 }, worn = {}, bags = { inBag(105, 1, 1), inBag(9, 2, 2) }, at = { [5] = { bag = 2, slot = 2 } } }),
        "5 on 105@1:1", "a place that holds something else isn't believed")
    t:eq(change({ set = { [1] = 101, [2] = 102 }, worn = { [1] = p(100) }, bags = {}, bank = function(id) return id == 101 and 1 or 0 end }),
        "1 bank 101; 2 missing 102", "one in the bank, one gone")
    t:eq(change({ set = { [1] = 101, [2] = 102 }, ignored = { [1] = true }, empties = { [4] = true }, worn = { [1] = p(100), [4] = p(104) }, bags = { inBag(101, 0, 1), inBag(102, 0, 2) } }),
        "2 on 102@0:2; 4 off for 104", "a slot left alone isn't touched, one the set empties is")
    t:eq(change({ on = true, set = { [1] = 101 }, empties = { [4] = true }, worn = { [4] = p(104) }, bags = { inBag(101, 0, 1) } }), "", "the game says it's all on: nothing")
end)

ns:Register("test", "gear sets: rings that swap fingers, a two-hander and the off hand", function(t)
    t:eq(change({ set = { [11] = 1002, [12] = 1001 }, worn = { [11] = p(1001), [12] = p(1002) }, bags = {} }), "", "the same two rings the other way round: nothing goes on")
    t:eq(change({ set = { [11] = 1001, [12] = 1003 }, worn = { [11] = p(1002), [12] = p(1001) }, bags = { inBag(1003, 0, 1) } }), "12 on 1003@0:1 for 1002", "one ring moves over, the new one is for the other")
    t:eq(change({ set = { [11] = 1001, [12] = 1001 }, worn = { [11] = p(1001) }, bags = { inBag(1001, 0, 1) } }), "12 on 1001@0:1", "two of the same: the second from the bag")
    local two = function(x) return x.id == 500 end
    t:eq(change({ set = { [16] = 500 }, worn = { [16] = p(400), [17] = p(401) }, bags = { inBag(500, 0, 1) }, two = two }), "16 on 500@0:1 for 400; 17 off for 401", "a staff takes the shield off too")
    t:eq(change({ set = { [16] = 400, [17] = 401 }, worn = { [16] = p(500) }, bags = { inBag(400, 0, 1), inBag(401, 0, 2) }, two = two }), "16 on 400@0:1 for 500; 17 on 401@0:2", "and back")
    t:eq(change({ set = { [17] = 401 }, worn = { [16] = p(500) }, bags = { inBag(401, 0, 2) }, two = two }), "17 on 401@0:2 for 500", "a shield alone: the staff comes off for it")
end)

ns:Register("test", "gear sets: a better piece goes on after the set's, and it's said", function(t)
    local got
    local d = { set = { [1] = 101, [5] = 105 }, worn = { [1] = p(100), [5] = p(104) }, bags = { inBag(101, 0, 1), inBag(105, 0, 2), inBag(109, 0, 3) },
        ups = function(used, loose)
            got = { used["0:1"], used["0:2"], used["0:3"], #loose, loose[1] and loose[1].slot }
            return { { id = 109, link = "L109", bag = 0, bagSlot = 3, slot = 5 } }
        end }
    t:eq(change(d), "1 on 101@0:1 for 100; 5 on 109@0:3 for 104 up", "the better chest, in place of the set's")
    t:ok(got[1] and got[2] and not got[3] and got[4] == 2, "it's told what the set uses and what it takes off")
    d.ups = function() return { { id = 100, link = "L100", wornSlot = 1, slot = 1 } } end
    t:eq(change(d), "5 on 105@0:2 for 104", "what you wear is better than the set's: it stays, so nothing for that slot")
    -- One that's gone, with something better in the bags: only what goes on.
    t:eq(change({ set = { [1] = 7 }, worn = {}, bags = { inBag(8, 0, 1) }, ups = function() return { { id = 8, link = "L8", bag = 0, bagSlot = 1, slot = 1 } } end }), "1 on 8@0:1 up", "for a missing piece")
    -- The spec's own judgment: never a slot the set leaves alone.
    local K = ns.keepSets
    t:eq(K.SlotFor({ 11, 12 }, 12, {}), 12, "the weaker ring")
    t:eq(K.SlotFor({ 11, 12 }, 12, { [12] = true }), 11, "that finger is left alone: the other")
    t:eq(K.SlotFor({ 5 }, nil, { [5] = true }), nil, "the only slot is left alone: nothing better goes there")
    t:ok(pcall(K.Wants, "heal", { skip = function() return false end, worn = {} }), "your own bags are looked through")
end)

ns:Register("test", "gear sets: the lines and the lights come from the same list", function(t)
    local rows = SX.Change({ set = { [1] = 101, [2] = 102, [3] = 103 }, empties = { [4] = true }, worn = { [1] = p(100), [4] = p(104) },
        bags = { inBag(101, 0, 3) }, bank = function(id) return id == 102 and 1 or 0 end })
    local slots, n = SX.Slots(rows)
    t:ok(n == 1 and slots["0:3"], "lit: the helm's slot only")
    local lines = SX.Lines(rows, function(x) return "N" .. x.id end, function(x) return "I" .. x.id end)
    t:eq(#lines, #rows, "a line each")
    t:ok(lines[1]:find("|TI101:14:14|t N101", 1, true) and lines[1]:find("N100", 1, true), "its picture, its name, what it's for: " .. lines[1])
    t:ok(lines[2]:find("in your bank", 1, true), "in the bank: " .. lines[2])
    t:ok(lines[3]:find("not in your bags or bank", 1, true), "gone: " .. lines[3])
    t:ok(lines[4]:find("N104", 1, true) and lines[4]:find("comes off", 1, true), "comes off: " .. lines[4])
    local up = SX.Lines({ { slot = 5, state = "on", id = 1, up = true } }, function() return "X" end, function() return 1 end)[1]
    t:ok(up:find("better than the set's", 1, true) and up:find("chest: empty now", 1, true), "an upgrade into an empty slot: " .. up)
    -- The tooltip.
    local tip = SI.Tip({ name = "Bear", worn = false, items = 4, wearing = 1 }, false, lines)
    t:ok(tip[4] == "It puts on:" and tip[5] == lines[1] and #tip == 9, "the tooltip lists them")
    t:ok(SI.Tip({ name = "Bear", worn = true }, false, {})[4]:find("Nothing would change", 1, true), "nothing to change: said")
    -- The game's packed places.
    t:eq(SX.Unpack(-1), "missing", "missing"); t:eq(SX.Unpack(0), "empty", "empty"); t:eq(SX.Unpack(1), "ignored", "left alone")
    local at = SX.Unpack(0x100000 + 0x200000 + 2 * 256 + 7)
    t:ok(type(at) == "table" and at.bag == 2 and at.slot == 7, "bag 2, slot 7")
    t:eq(SX.Unpack(0x100000 + 16).worn, 16, "worn"); t:ok(SX.Unpack(0x400000 + 40).bank, "bank")
    t:eq(SX.Unpack(nil), nil, "nothing said")
    t:eq(SX.Name({ link = "|cff1eff00|Hitem:1::::|h[Cap]|h|r" }), "|cff1eff00Cap|r", "a name in its colour")
end)

ns:Register("test", "bags: several slots light up, the rest goes darker, and an item lit before comes back", function(t)
    local B = ns.bagIcons
    t:eq(B.Highlight({}), 0, "nothing goes on: nothing lit or dimmed")
    local ok, n = pcall(B.Highlight, { ["0:1"] = true, ["0:2"] = true })
    t:ok(ok and type(n) == "number" and n <= 2, "two slots at most: " .. tostring(n))
    t:ok(pcall(B.HighlightBack), "and it ends")
    local asked = {}
    with(B, "Highlight", function(x) asked[#asked + 1] = x or "none" end, function() B.HighlightBack() end)
    t:eq(asked[1], "none", "nothing was lit before")
end)

ns:Register("test", "gear sets: your order, new ones last, gone ones out, a renamed one in its place", function(t)
    local function sorted(names, order)
        local l = {}
        for i, n in ipairs(names) do l[i] = { name = n, id = i } end
        SO.Sort(l, order)
        for i, s in ipairs(l) do l[i] = s.name end
        return table.concat(l, ",")
    end
    t:eq(sorted({ "Resto", "Cat", "Bear" }), "Bear,Cat,Resto", "nothing placed: by name")
    t:eq(sorted({ "Bear", "Cat", "Resto" }, { "Resto", "Bear", "Cat" }), "Resto,Bear,Cat", "your order")
    t:eq(sorted({ "Zul", "Bear", "Alt", "Resto" }, { "Resto", "Gone", "Bear" }), "Resto,Bear,Alt,Zul", "new ones last, by name; a deleted one isn't there")
    t:eq(table.concat(SO.Moved({ "a", "b", "c" }, 3, 1), ","), "c,a,b", "moved to the front")
    t:eq(SO.Moved({ "a", "b" }, 1, 0), nil, "past the end: no move")
    keeping(t, function()
        with(SI, "Ids", function() return {} end, function()
            local names = { "Bear", "Cat", "Resto" }
            with(SO, "Names", function() return SO.Sort({ unpack(names) }, SO.Saved()) end, function()
                ns.db.gear.setOrder = nil
                t:ok(SO.Move("Resto", -1) and table.concat(SO.Names(), ",") == "Bear,Resto,Cat", "one to the left")
                t:ok(SO.MoveTo(1, 3) and table.concat(SO.Names(), ",") == "Resto,Cat,Bear", "the first to the end")
                t:ok(not SO.Move("Bear", 1), "the last can't go further")
                SO.Renamed("Cat", "Kitty"); names[2] = "Kitty"
                t:eq(table.concat(SO.Names(), ","), "Resto,Kitty,Bear", "renamed: its place is kept")
                SO.ByName()
                t:ok(ns.db.gear.setOrder == nil and SO.Names()[1] == "Bear", "by name again")
            end)
        end)
    end)
end)

-- Sets that aren't yours, for the icons.
local FAKE = { [1] = "Bear", [2] = "Cat", [3] = "Resto" }
local function fakeSets()
    local out = {}
    for id, name in pairs(FAKE) do out[#out + 1] = { id = 900000 + id, name = name, icon = 134400, items = 3, wearing = 1 } end
    return SO.Sort(out, SO.Saved()), 0
end
-- A row of icons with those sets, off the bags. fn(bar)
local function withIcons(t, fn)
    keeping(t, function()
        ns.db.gear.setOrder = nil
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(300, 300); holder:SetPoint("CENTER")
        local bar = SI._MakeBar(holder)
        with(SI, "Has", function() return true end, function() with(ns.db.gear, "setIcons", true, function() with(SI, "Sets", fakeSets, function()
            with(SO, "Names", function() local l = fakeSets(); for i, s in ipairs(l) do l[i] = s.name end return l end, function()
                with(SI._Bars(), "test", bar, function()
                    local ok, err = pcall(function() SI.Refresh(); fn(bar) end)
                    holder:Hide(); bar:Hide()
                    if not ok then error(err, 0) end
                end)
            end)
        end) end) end)
    end)
end

ns:Register("test", "click: the mouse on a gear set icon lights up its pieces and lists them; away or clicked, it stops", function(t)
    withIcons(t, function(bar)
        local B = ns.bagIcons
        local b = bar.icons[1]
        t:ok(b and b.set.name == "Bear" and bar.icons[3].set.name == "Resto", "three icons, in order from the left")
        local lit = {}
        with(SX, "Read", function() return { set = { [1] = 101 }, worn = { [1] = p(100) }, bags = { inBag(101, 0, 3) } } end, function()
        with(B, "Highlight", function(x) lit[#lit + 1] = x or "none" return 0 end, function()
        with(B, "HighlightBack", function() lit[#lit + 1] = "back" end, function()
        with(SI, "Use", function() return false end, function()
            b:GetScript("OnEnter")(b)
            t:ok(type(lit[1]) == "table" and lit[1]["0:3"], "over it: the piece's slot is lit")
            t:ok(SI.on == b, "and Flow knows it's there")
            SI.Again()
            t:ok(type(lit[2]) == "table", "your bags changed under the mouse: read again")
            b:GetScript("OnClick")(b, "LeftButton")
            t:eq(lit[#lit], "back", "clicked: the lights go out")
            SI.Again()
            t:eq(lit[#lit], "back", "and stay out while the set goes on")
            b:GetScript("OnLeave")(b)
            t:ok(SI.on == nil and lit[#lit] == "back", "away: over")
            b:GetScript("OnEnter")(b)
            t:ok(type(lit[#lit]) == "table", "back on it: lit again")
            b:Hide()
            SI.Leave()
            t:ok(SI.on == nil, "hidden with the bags: over")
        end) end) end) end)
    end)
end)

ns:Register("test", "click: a gear set icon dragged to another place moves there, with a mark on the way", function(t)
    withIcons(t, function(bar)
        local U = ns.ui
        local order = function() return bar.icons[1].set.name .. "," .. bar.icons[2].set.name .. "," .. bar.icons[3].set.name end
        local b = bar.icons[1]
        t:eq(type(b:GetScript("OnDragStart")), "function", "an icon can be dragged")
        t:ok(bar.flowDrag.o.across and bar.flowDrag.o.still, "across, and the game's bag window stays where it is")
        -- Where it lands goes by the middle of each icon: places as if laid out left to right.
        local spans = { { item = 1, top = -0, bottom = -26 }, { item = 2, top = -29, bottom = -55 }, { item = 3, top = -58, bottom = -84 } }
        t:eq(U.DropAt(spans, -80, 1), 3, "the first past the middle of the last: third")
        t:eq(U.DropAt(spans, -5, 3), 1, "the last before the middle of the first: first")
        with(U, "DragLook", function() return 3, 90 end, function()
            b:GetScript("OnDragStart")(b)
            t:eq(bar.flowDrag.from, 1, "it's on its way")
            t:ok(SI.on == nil, "no tooltip over it meanwhile")
            b:GetScript("OnDragStop")(b)
        end)
        t:eq(order(), "Cat,Resto,Bear", "it stands third")
        t:eq(table.concat(ns.db.gear.setOrder, ","), "Cat,Resto,Bear", "and that's kept")
        with(U, "DragLook", function() return nil end, function()
            b:GetScript("OnDragStart")(b); b:GetScript("OnDragStop")(b)
        end)
        t:eq(order(), "Cat,Resto,Bear", "let go away from the icons: nothing moves")
    end)
end)

local function row(items, start)
    for _, it in ipairs(items) do if it.text and tostring(it.text):find(start, 1, true) == 1 then return it end end
end

ns:Register("test", "click: a gear set icon's right-click menu has the set's own things first, and each opens or does something", function(t)
    withIcons(t, function(bar)
        with(SE, "InFight", function() return false end, function()
        with(ns.menu, "InFight", function() return false end, function()
            local b = bar.icons[2]
            b:GetScript("OnClick")(b, "RightButton")
            local shown = ns.menu.shown
            t:eq(shown[1].text, "Cat", "the real menu opens, on that set")
            for _, want in ipairs({ "Put it on", "Pieces", "Save what you wear into this set", "Move left", "Move right", "Order by name", "Rename", "Delete", "Open the game's Equipment Manager" }) do
                t:ok(row(shown, want) and not row(shown, want).section, "on the menu itself, not folded away: " .. want)
            end
            for _, want in ipairs({ "Picture", "Icon size" }) do t:ok(row(shown, want) and row(shown, want).section, "in a pop-out: " .. want) end
            -- Order: the menu stays open.
            t:ok(row(shown, "Order by name").disabled, "in order already: nothing to do")
            ns.menu.Click(row(shown, "Move left"))
            t:eq(bar.icons[1].set.name, "Cat", "Move left: Cat is first")
            t:ok(row(ns.menu.shown, "Move left").disabled and not row(ns.menu.shown, "Order by name").disabled, "and the rows follow")
            ns.menu.Click(row(ns.menu.shown, "Order by name"))
            t:eq(bar.icons[1].set.name, "Bear", "Order by name")
            -- Pieces, one slot, and back.
            with(SX, "Items", function() return { [1] = 101, [16] = 116 } end, function()
            with(SX, "Ignored", function() return { [2] = true }, true end, function()
            with(SX, "Worn", function() return { [2] = p(202), [16] = p(116) } end, function()
                ns.menu.Click(row(ns.menu.shown, "Pieces"))
                t:ok(row(ns.menu.items, "Head: ") and row(ns.menu.items, "Neck: ").text:find("left alone", 1, true) and row(ns.menu.items, "Legs: ").text:find("empty", 1, true), "every slot with what the set has")
                local did
                with(SE, "SetSlot", function(_, slot, how) did = slot .. how end, function()
                    ns.menu.Click(row(ns.menu.items, "Neck: "))
                    ns.menu.Click(row(ns.menu.items, "Put in what you're wearing"))
                    t:eq(did, "2worn", "a slot left alone: put in what you wear")
                    ns.menu:Open(SE.SlotItems(b.set, 1))
                    ns.menu.Click(row(ns.menu.items, "Take it out"))
                    t:eq(did, "1alone", "a piece: take it out")
                    t:ok(row(ns.menu.items, "Have the set empty this slot"), "nothing worn there: the set can empty it")
                end)
            end) end) end)
            -- Save, delete: asked first.
            for _, case in ipairs({ { "Save what you wear", "SaveWorn" }, { "Delete", "Delete" } }) do
                local n = 0
                with(SE, case[2], function() n = n + 1 end, function()
                    b:GetScript("OnClick")(b, "RightButton")
                    ns.menu.Click(row(ns.menu.items, case[1]))
                    t:eq(n, 0, case[1] .. ": asked first")
                    t:ok(row(ns.menu.items, "No, leave it"), case[1] .. ": with a way out")
                    ns.menu.Click(row(ns.menu.items, "Yes"))
                    t:eq(n, 1, case[1] .. ": then done")
                end)
            end
            local named
            with(SE, "AskName", function(s) named = s.name end, function()
                b:GetScript("OnClick")(b, "RightButton"); ns.menu.Click(row(ns.menu.items, "Rename"))
            end)
            t:eq(named, "Cat", "Rename asks for the name")
            local opened = 0
            with(ns.infoBar, "CallGame", function() opened = opened + 1 return true end, function()
                if not (CharacterFrame and CharacterFrame:IsShown()) then
                    b:GetScript("OnClick")(b, "RightButton"); ns.menu.Click(row(ns.menu.items, "Open the game's"))
                    t:eq(opened, 1, "the game's window is asked for")
                end
            end)
            ns.menu:Close()
        end) end)
        -- In a fight.
        with(SE, "InFight", function() return true end, function()
            local items = SE.MenuItems(bar.icons[2].set)
            t:ok(row(items, SE.FIGHT) and row(items, "Rename").disabled and row(items, "Delete").disabled and row(items, "Save what").disabled, "in a fight: it says so, and those rows wait")
            t:ok(not row(items, "Move left").disabled, "the order is Flow's own: any time")
            with(ns, "Print", function() end, function()
                t:eq(SE.SaveWorn({ id = 1, name = "x" }), false, "nothing is asked of the game")
                t:eq(SE.Delete({ id = 1, name = "x" }), false, "nor deleted")
            end)
        end)
    end)
end)

ns:Register("test", "gear sets: saving into one keeps the slots it leaves alone; one slot changes only with every piece on", function(t)
    local calls, said = {}, nil
    local worn = { [1] = p(101), [2] = p(202), [5] = p(105) }
    local function run(items, ignored, slot, how)
        calls, said = {}, nil
        with(SE, "InFight", function() return false end, function() with(SE, "Busy", function() return false end, function()
        with(SE, "Call", function(what, a) calls[#calls + 1] = what .. (a and ":" .. a or "") return true end, function()
        with(SX, "Items", function() return items end, function() with(SX, "Ignored", function() return ignored, true end, function()
        with(SX, "Worn", function() return worn end, function() with(SX, "Two", function() return false end, function()
            if slot then SE.SetSlot({ id = 7, name = "Cat" }, slot, how, function(_, text) said = text end)
            else with(ns, "Print", function(_, s) said = s end, function() SE.SaveWorn({ id = 7, name = "Cat" }) end) end
        end) end) end) end) end) end) end)
        SE.busy = nil
        return table.concat(calls, " ")
    end
    local all = run({ [1] = 101 }, { [2] = true })
    t:ok(all:find("IgnoreSlotForSave:2", 1, true) and all:find("SaveEquipmentSet:7", 1, true) and all:find("IgnoreSlotForSave:2", 1, true) < all:find("SaveEquipmentSet", 1, true), "Save what you wear: slot 2 stays left alone: " .. all)
    t:ok(tostring(said):find("1 slot left alone", 1, true), "and it's said")
    all = run({ [1] = 101, [2] = 202, [5] = 105 }, {}, 5, "alone")
    t:ok(all:find("IgnoreSlotForSave:5", 1, true) and not all:find("UseEquipmentSet", 1, true) and all:find("SaveEquipmentSet:7", 1, true), "all of it on: saved without swapping: " .. all)
    all = run({ [1] = 101, [5] = 105 }, { [2] = true }, 2, "worn")
    t:ok(not all:find("IgnoreSlotForSave:2", 1, true) and all:find("SaveEquipmentSet:7", 1, true), "a slot left alone takes what you wear")
    all = run({ [1] = 999, [2] = 202, [5] = 105 }, {}, 5, "alone")
    t:ok(all:find("UseEquipmentSet:7", 1, true) and not all:find("SaveEquipmentSet", 1, true), "not all on: the set goes on first, nothing saved yet")
    -- The parts.
    t:eq(#SE.NotOn({ [11] = 21, [12] = 22 }, {}, { [11] = p(22), [12] = p(21) }), 0, "rings the other way round are on")
    t:eq(#SE.NotOn({ [11] = 21, [12] = 21 }, {}, { [11] = p(21) }), 1, "one ring of two of the same isn't both")
    t:eq(SE.NotOn({ [1] = 9 }, {}, { [1] = p(8) })[1].id, 9, "the one that isn't on is named")
    t:eq(#SE.NotOn({ [1] = 9 }, {}, {}, { [1] = true }), 0, "but not the slot being changed")
    t:eq(SE.Strays({ [1] = 9 }, { [2] = true }, { [1] = p(9), [2] = p(3), [4] = p(4) })[1], 4, "a shirt the set has nothing for isn't saved into it")
    local both = SE.Together(16, "worn", true, false)
    t:ok(both[16] and both[17] and not SE.Together(16, "worn", false, false)[17], "a two-hander: both hands together")
    local want = SE.IgnoredAfter({ [2] = true }, { [5] = true }, "alone", { 4 })
    t:ok(want[2] and want[5] and want[4], "left alone after it: 2, 4 and 5")
end)

ns:Register("test", "gear sets: a new name, checked, and what Flow keeps by the old one goes with it", function(t)
    t:eq(SE.NameOK("  Tank  ", "Bear", { "Bear", "Cat" }), "Tank", "spaces round it are dropped")
    t:eq(SE.NameOK("", "Bear", {}), nil, "no name"); t:eq(SE.NameOK("Bear", "Bear", {}), nil, "the same")
    t:eq(SE.NameOK("Cat", "Bear", { "Bear", "Cat" }), nil, "one you have"); t:eq(SE.NameOK(string.rep("x", 17), "Bear", {}), nil, "too long for the game")
    keeping(t, function()
        local g = ns.db.gear
        g.setOrder = { "Cat", "Bear" }
        g.setIcon = { Bear = "mine" }; g.setDefault = { Bear = "def" }
        g.setRoles = { tank = "Bear" }
        with(ns.gear.sets, "GameSet", function() return nil end, function() SE.Carry("Bear", "Tanky") end)
        t:ok(g.setOrder[2] == "Tanky" and g.setIcon.Tanky == "mine" and g.setIcon.Bear == nil, "its place and its picture")
        t:ok(g.setDefault.Tanky == "def" and g.setDefault.Bear == "def", "the default for its name, for both")
        t:eq(g.setRoles.tank, "Tanky", "and its spec")
    end)
    -- A Fishing set you changed isn't built again as Flow would have it.
    with(ns.db.gear, "slotFix", { fishing = 1 }, function()
        t:ok(SE.Yours("Fishing") == "fishing" and ns.db.gear.slotFix.fishing >= 2, "your Fishing set stays as you made it")
        t:eq(SE.Yours("No such set"), nil, "any other set was always yours")
    end)
    -- Renamed in the game itself: seen by the game's number for it.
    local SC = ns.setCopies
    local r = SC.Renames({ Bear = { id = 3 }, Cat = { id = 4 }, Old = { id = 5, gone = 1 } }, { { id = 3, name = "Tanky" }, { id = 4, name = "Cat" }, { id = 5, name = "New" } })
    t:ok(#r == 1 and r[1].old == "Bear" and r[1].new == "Tanky", "only the one with another name; a deleted one's number isn't its own any more")
end)
