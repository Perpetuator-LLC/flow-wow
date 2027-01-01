-- Self-tests for 26.53.181: "Keep set for" is one list: what's ticked is kept, has an icon and is looked for; and its order,
-- dragged by you, says whose upgrade is picked first (K.Row, K.CountRoles, K.MoveTo in Gear/KeepSets.lua).
-- Nothing of the game's is stood in for: your class, your role and your ticks are Flow's own.
local _, ns = ...
local with = ns.tests.With
local K, G = ns.keepSets, ns.gear

local function as(class, role, keepSet, fn)
    local g, d = ns.db.gear, ns:Get("class", class)
    with(ns, "ClassData", function() return d end, function() with(ns, "LevelingRole", function() return role end, function()
        with(g, "keepSet", keepSet, function() with(g, "setRoles", {}, function() with(g, "mySets", {}, function() with(g, "specOrder", nil, function()
            with(g, "keepOffspec", true, function() with(G.sets, "Has", function() return false end, function() with(K, "autoBuild", false, fn) end) end)
        end) end) end) end)
    end) end)
    ns.roles.Forget()
end
local function list(t) return table.concat(t, " ") end

ns:Register("test", "ticks: what's ticked, what's kept and what's shown are one list, for every class", function(t)
    for class, d in ns:Each("class") do
        for role in pairs(d.specs) do
            as(class, role, {}, function()
                local n, counts = 0, K.CountRoles()
                for _, r in ipairs(K.Row()) do
                    t:ok(d.specs[r] ~= nil, class .. ": a tick only for a spec it has")
                    t:eq(ns.setOrder.At(counts.row, r) ~= nil, K.Keeps(r), class .. ", " .. role .. " played, " .. r .. ": ticked and counted alike")
                    if K.Keeps(r) then n = n + 1 end
                end
                t:eq(#counts.row, n, class .. ": and nothing else counts")
                t:eq(counts[1], role, class .. ": the one you play first")
            end)
        end
    end
    -- Nobody loses gear: what was kept without a tick of yours is ticked.
    as("DRUID", "dps", {}, function()
        t:ok(K.Keeps("heal") and K.Keeps("tank") and not K.Keeps("caster"), "a druid who never chose: three kept, as before, Balance not")
        t:eq(list(K.Row()), "dps heal tank caster", "four ticks to choose from")
    end)
    as("HUNTER", "dps", { tank = true }, function() t:ok(K.Keeps("tank") and list(K.Row()) == "dps tank", "a tick of yours stays, whatever the class") end)
end)

ns:Register("test", "ticks: your own order is kept, moved and given back", function(t)
    t:eq(list(K.RowOf({ "dps", "heal", "tank", "caster" }, function(r) return r ~= "heal" end, { "tank" })), "tank dps caster", "placed first, the others as they were")
    as("DRUID", "dps", { heal = false }, function()
        t:eq(list(K.CountRoles()) .. tostring(K.CountRoles().placed), "dps tanknil", "the usual order")
        t:ok(K.Move("tank", -1) and K.Move("tank", -1), "Bear to the left, twice")
        t:eq(list(K.Row()), "tank dps heal caster", "it stands first")
        local c = K.CountRoles()
        t:ok(list(c) == "tank dps" and c.placed and c.main == "dps", "and is looked at first; you still play Cat")
        t:ok(not K.Move("tank", -1), "no further")
        t:ok(K.OrderLines(c)[1]:find(K.Short("tank"), 1, true) ~= nil and K.OrderLines(c)[2]:find("usual", 1, true) ~= nil, "the tooltip says both, and the way back")
        K.UsualOrder()
        t:ok(K.Order() == nil and list(K.CountRoles()) == "dps tank", "the usual order again")
    end)
    t:eq(#K.OrderLines({ "dps" }), 0, "one spec: nothing to order")
end)

ns:Register("test", "click: the ticks on your bags are dragged, and a right-click has the same", function(t)
    -- (On a window of its own, not your bags: made once, and the row looks after it only here.)
    local path, bars = "FlowTestTickBags", K._Bars()
    if not _G[path] then
        local w = CreateFrame("Frame", path, UIParent)
        w:SetSize(300, 100); w:SetPoint("CENTER"); w:Hide()
    end
    with(K, "FRAMES", { path }, function() K:Attach() end)
    local bar = bars[path]
    t:ok(bar ~= nil, "the row is made")
    if not bar then return end
    as("DRUID", "dps", {}, function()
        K:Refresh()
        local tank = bar.ticks.tank
        t:ok(tank and tank:IsShown() and tank.place == 3, "a druid's ticks, Bear the third")
        local drag = bar.flowDrag
        t:eq(type(tank:GetScript("OnDragStart")), "function", "a tick can be dragged")
        drag.o.onMove(tank.place, 1)
        t:ok(tank.place == 1 and K.Order()[1] == "tank" and bar.ticks.dps.place == 2, "let go in front: it stands first")
        t:ok(tank.label:GetText():find("1", 1, true) ~= nil and not (bar.ticks.caster.label:GetText():find("4", 1, true)), "the ticked ones say their place")
        local items
        with(ns.menu, "Open", function(_, it) items = it end, function()
            t:runs("a right-click", tank:GetScript("OnClick"), tank, "RightButton")
        end)
        t:ok(items and tank:GetChecked() and K.Keeps("tank"), "opens the menu and leaves the tick alone")
        t:runs("The usual order", items[#items].func)
        t:ok(K.Order() == nil and tank.place == 3, "puts it back")
        t:runs("the tooltip", tank:GetScript("OnEnter"), tank)
        GameTooltip:Hide()
    end)
    bars[path] = nil
    bar:Hide()
    K:Refresh()
end)

ns:Register("test", "click: the badge has an icon for each ticked spec, and with one only an arrow", function(t)
    local b = ns:SpecBadge(UIParent, 10)
    local diffs = { dps = 3, heal = 2, tank = -1, caster = 4 }
    as("DRUID", "dps", { heal = false }, function()
        b:Set(diffs)
        t:ok(b.slots.dps:IsShown() and b.slots.tank:IsShown() and b.slots.heal == nil and b.slots.caster == nil, "Cat and Bear ticked: those two")
        t:near(b:GetWidth(), 22, 0.5, "side by side, no gap for the others")
        K.MoveTo(3, 1)
        b:Set(diffs)
        t:eq(list(b.laid), "tank dps", "in your order")
    end)
    as("DRUID", "dps", { heal = false, tank = false }, function()
        b:Set(diffs)
        t:ok(b.slots.dps.arrow.tex:IsShown() or b.slots.dps.arrow.l1:IsShown(), "one: the arrow")
        t:ok(not b.slots.dps.icon:IsShown() and not b.slots.dps.rim:IsShown() and not b.slots.tank:IsShown(), "and no icon")
    end)
    as("DRUID", "dps", {}, function()
        b:Set(diffs)
        t:ok(b.slots.dps.icon:IsShown() and b.slots.heal:IsShown(), "three again: their icons are back")
    end)
    b:Hide()
end)
