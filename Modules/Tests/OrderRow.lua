-- Self-tests for what leads the route, named where the order is (Nav/RouteMode.lua RM.Lead, RM.Choose; 26.53.195).
-- Professions mode was on and the Flow Router had an order lit; a click on the other orders did nothing you could see.
-- (26.53.228) The three are Auto, Shortest and Custom route; Auto's own tests are in FocusMode.lua.

local _, ns = ...
local with = ns.tests.With

local MINE = { { name = "Cooking", rank = 225, max = 225 }, { name = "Fishing", rank = 130, max = 225 }, { name = "First Aid", rank = 225, max = 225 } }

-- Professions mode on for `names`, in saved data of its own: nothing is gathered or printed, and your order is put back.
local function led(names, fn)
    local PF, nav, pr, N = ns.profFocus, ns.db.nav, ns.db.prof, ns.nav
    local saved = { focus = pr.focus, sorter = nav.sorter, base = nav.baseSorter, lines = nav.focus, pick = N.selection, key = nav.selectedKey }
    local said = {}
    pr.focus, PF.testing, nav.focus = nil, true, nil
    nav.sorter, nav.baseSorter = "distance", "distance"
    local ok, err = pcall(function()
        with(ns.api, "Professions", function() return MINE end, function()
            with(ns.api, "Skill", function(name) for _, p in ipairs(MINE) do if p.name == name then return p.rank, p.max end end end, function()
                with(N, "RequestCollect", function() end, function()
                    with(N, "Ticked", function() end, function()
                        with(ns.professions, "Changed", function() end, function()
                            with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function()
                                PF.Start(names)
                                fn(ns.routeMode, PF, said)
                            end)
                        end)
                    end)
                end)
            end)
        end)
    end)
    pr.focus, PF.testing = saved.focus, nil
    nav.sorter, nav.baseSorter, nav.focus, N.selection, nav.selectedKey = saved.sorter, saved.base, saved.lines, saved.pick, saved.key
    ns.theme:UpdateRoute()
    pcall(PF.UpdateBar); pcall(PF.UpdateArrowLine)
    if not ok then error(err, 0) end
end
local function orders()
    local out = {}
    for _, it in ipairs(ns.menu.OrderItems()) do
        for _, words in ipairs({ "Professions mode: Cooking", "Shortest path", "custom route" }) do
            if it.radio and not it.minor and tostring(it.text):find(words, 1, true) then out[words] = out[words] or it end
        end
        if it.focusMode then out.Auto = out.Auto or it end
    end
    return out
end

ns:Register("test", "route order: what leads the route is named in one way everywhere", function(t)
    led({ "Cooking" }, function(RM, PF)
        local lead = RM.Lead()
        t:ok(lead and lead.words == "Professions mode: Cooking" and lead.hex == ns.theme.profPointer.hex, "professions mode, in its colour")
        t:eq(ns.planList.OrderWords(), "Professions mode: Cooking", "Flow Planner's line")
        t:ok(PF.BarText(2):find("^Professions mode: Cooking") ~= nil, "the Flow Tracker's bar")
        t:eq(PF.Tip()[1], "Professions mode: Cooking", "its tooltip")
        PF.Start("all")
        t:eq(PF.Title(), "Professions mode: Cooking, First Aid + 1 more", "several: the first two")
        PF.Stop()
        t:eq(RM.Lead(), nil, "off: your own order leads")
    end)
    -- Any route mode, by what it already answers.
    local RM, ended = ns.routeMode, 0
    with(RM, "On", function() return { word = "Test", title = function() return "Test: one" end, stop = function() ended = ended + 1 end }, "test" end, function()
        local lead = RM.Lead()
        t:ok(lead.words == "Test: one" and lead.key == "test", "a route mode: its title")
        lead.stop(true)
        t:eq(ended, 1, "and its own way to end")
    end)
    for key, def in ns:Each("routeMode") do t:eq(type(def.stop), "function", key .. ": says how it ends") end
end)

ns:Register("test", "click: route order: in the Flow menu the mode is ticked, and an order ends it and goes there", function(t)
    led({ "Cooking" }, function(_, PF, said)
        local o = orders()
        t:ok(o["Professions mode: Cooking"] and o["Professions mode: Cooking"].checked, "the mode is the one ticked")
        t:ok(o["Shortest path"] and not o["Shortest path"].checked and o.Auto and not o.Auto.checked, "no order is")
        t:ok(o["custom route"] and tostring(o["custom route"].text):find("Build a custom route", 1, true) and not o["custom route"].checked, "no custom route waits: one can be built")
        t:ok(tostring(o["Shortest path"].tip):find("Professions mode: Cooking ends", 1, true) ~= nil, "pointing at one says what a click does")
        t:runs("a click on Shortest path", o["Shortest path"].func)
        t:ok(not PF.On() and ns.xpValue:Mode() == "distance", "the mode is off and the route goes by it")
        t:eq(said[#said], "Professions mode: Cooking ended. Your route goes by Shortest now.", "said in one line")
        o = orders()
        t:ok(o["Shortest path"].checked and not o["Professions mode: Cooking"], "ticked now, and the mode's row is gone")
    end)
end)

ns:Register("test", "click: route order: the Flow Router's three are unlit while a mode leads, and each ends it", function(t)
    local f = _G.FlowMapRoute
    if not (f and f.sorts) then t:ok(true, "(Flow Router not built yet)") return end
    local shown = f:IsShown()
    local by = {}
    for _, b in ipairs(f.sorts) do by[b.mode] = b end
    led({ "Cooking" }, function(RM, PF)
        local M = ns.mapOverlay
        M._updateList()
        if f:IsShown() then
            for mode, b in pairs(by) do t:ok(not b:GetChecked(), mode .. ": not lit") end
            t:ok(f.lead:IsShown() and tostring(f.lead:GetText()):find("Professions mode: Cooking", 1, true) ~= nil, "the mode's name stands there")
            t:ok(not tostring(f.title:GetText()):find("Professions mode", 1, true) or f.title:GetText() == PF.EmptyText(), "once, not again in the line under it")
            t:ok((by.custom:GetText() or ""):find("Build a custom route", 1, true) ~= nil, "no custom route waits: one can be built")
        end
        with(M, "Redraw", function() end, function()
            t:runs("a click on Shortest", by.distance:GetScript("OnClick"), by.distance)
            t:ok(not PF.On() and ns.xpValue:Mode() == "distance", "the mode is off, and that's the order")
            -- A custom route that waited is back with its button.
            PF.Start({ "Cooking" })
            ns.db.nav.sorter, ns.db.nav.focus = "custom", { { key = "test:step", title = "A test" } }
            t:ok(RM.CustomWaits(), "one waits")
            M._updateList()
            if f:IsShown() then t:ok((by.custom:GetText() or ""):find("Edit custom route", 1, true) ~= nil and not by.custom:GetChecked(), "the button edits it, and isn't marked") end
            local opened = 0
            with(ns.planView, "Show", function() opened = opened + 1 end, function() t:runs("a click on it", by.custom:GetScript("OnClick"), by.custom) end)
            t:ok(opened == 1 and PF.On(), "Flow Planner opens, and nothing ends by that")
            RM.Choose("custom")
            t:ok(not PF.On() and ns.xpValue:Mode() == "custom" and #ns.db.nav.focus == 1, "the mode is off and your lines lead")
        end)
    end)
    pcall(ns.mapOverlay._updateList)
    if not shown then f:Hide() end
end)

ns:Register("test", "route order: the mode's line has room of its own over the title", function(t)
    local M = ns.mapOverlay
    local without, with_ = M.HeadLayout(13, true, false, true, 0, { rows = 2 }), M.HeadLayout(13, true, false, true, 0, { rows = 2 }, true)
    for _, part in ipairs({ "wp", "way", "tabs", "ways", "foot", "rows" }) do t:eq(with_[part], without[part] - M.LEAD_H, part .. ": moved down by it") end
end)
