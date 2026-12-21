-- Self-tests for the bugs the duplication audit found (docs/proposals/DRY-AUDIT.md, "Bugs the audit found on
-- the way"), fixed in 26.51.42 and after. Same harness as Modules/Tests.lua. Everything stood in for is Flow's
-- own (ns.api.Safe, ns.problems, ns.Placed ...), never the game's: a "hidden" value is a table that the stood-in
-- Safe turns into nil, the way the game's issecretvalue does for a secret.

local _, ns = ...

local with = ns.tests.With

-- A stand-in for a value the game hides, and a Safe that hides it.
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local function hidingSafe(v) if v == SECRET then return nil end return v end

-------------------------------------------------------------------------------
-- 26.51.42: hidden values never tested (bugs 1, 2, 3)
-------------------------------------------------------------------------------

ns:Register("test", "secrets: a crate's and the quests-ahead reader give nil for a hidden value, not the value", function(t)
    with(ns.api, "Safe", hidingSafe, function()
        t:eq(ns.crateValue.Safe(SECRET), nil, "crate value: hidden -> nil (it gave the hidden value back)")
        t:eq(ns.projection.Safe(SECRET), nil, "quests ahead: hidden -> nil")
        t:eq(ns.crateValue.Safe(7), 7, "a plain number comes through")
        t:eq(ns.crateValue.Safe(false), false, "a plain false stays false")
        t:eq(ns.projection.Safe("x"), "x", "a plain string comes through")
    end)
end)

ns:Register("test", "secrets: the buttons' yes is no for a hidden value, and never tests it", function(t)
    local yes = ns.buttonPlan and ns.buttonPlan.Yes
    t:ok(type(yes) == "function", "ButtonPlan's yes is there")
    if not yes then return end
    with(ns.api, "Safe", hidingSafe, function()
        t:eq(yes(SECRET), false, "hidden: no (it fell through to `v and true`, which is yes)")
        t:eq(yes(true), true, "a plain yes")
        t:eq(yes(false), false, "a plain no")
        t:eq(yes(nil), false, "nothing: no")
    end)
end)

ns:Register("test", "secrets: an item's cooldown is unwrapped before any sum", function(t)
    local get = function() return SECRET, SECRET end
    with(ns.api, "Safe", hidingSafe, function()
        local s, d, rs, rd = ns.ItemCooldown(6948, get)
        t:eq(s, 0, "hidden start -> 0")
        t:eq(d, 0, "hidden duration -> 0")
        t:ok(rs == SECRET and rd == SECRET, "the game's own two values come too, for the sweep")
        t:eq(ns.CooldownText(s, d, 100), "", "no timer for a hidden cooldown")
        local s2, d2 = ns.ItemCooldown(6948, function() return 90, 30 end)
        t:eq(s2, 90, "a plain start")
        t:eq(d2, 30, "a plain duration")
        t:eq(ns.CooldownText(s2, d2, 100), "20", "and its timer")
        local s3, d3 = ns.ItemCooldown(6948, function() error("no such item") end)
        t:ok(s3 == 0 and d3 == 0, "a reader that fails: no cooldown")
        local s4 = ns.ItemCooldown(nil, get)
        t:eq(s4, 0, "no item: no cooldown")
    end)
end)

-------------------------------------------------------------------------------
-- 26.51.43: every window is put back after a screen change (bug 8)
-------------------------------------------------------------------------------

ns:Register("test", "windows: a place kept under a name of its own reads back, so it can be put back", function(t)
    local store = { panelPoint = { "TOP", "TOP", 1, 2 } }
    local save = ns.PointIn(function() return store end, "panelPoint")
    t:eq(save.point and save.point[3], 1, "reads the window's own saved place")
    save.point = { "LEFT", "LEFT", 5, 6 }
    t:eq(store.panelPoint[1], "LEFT", "writes it under its own name")
    t:eq(save.point[4], 6, "and reads the new one back")
    t:eq(save.other, nil, "only .point")
    local gone = ns.PointIn(function() return nil end, "point")
    t:eq(gone.point, nil, "no saved table yet: nothing, no error")
    gone.point = { "TOP" }   -- (no table to write to: dropped, no error)
    local plain = ns.PointIn(store, "panelPoint")
    t:eq(plain.point[1], "LEFT", "a table works as well as a function")
    t:ok(ns.ReadsBack(save), "it reads back")
    t:ok(ns.ReadsBack({}), "a plain table reads back")
    local old = setmetatable({}, { __newindex = function() end })
    local ok, why = ns.ReadsBack(old)
    t:ok(not ok and why and why:find("only be written") ~= nil, "the old write-only proxy is caught: " .. tostring(why))
end)

-- One frame, made once (a frame can't be thrown away): MakeMovable is run on it with ns.Placed and the
-- problems list stood in, so nothing is added to the real put-back list.
local probe
local function probeFrame()
    probe = probe or CreateFrame("Frame", nil, UIParent)
    probe:Hide()
    probe:SetSize(10, 10)
    probe:ClearAllPoints()
    probe:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    return probe
end

ns:Register("test", "windows: MakeMovable puts a window back from its own name, and notes one it can't", function(t)
    local f = probeFrame()
    local restores, noted = {}, {}
    local fakeProblems = { Note = function(kind, where, text) noted[#noted + 1] = { kind = kind, where = where, text = text } end }
    with(ns, "Placed", function(frame, restore) restores[frame] = restore end, function()
        with(ns, "problems", fakeProblems, function()
            local store = { myPoint = { "BOTTOMLEFT", "BOTTOMLEFT", 30, 40 } }
            ns:MakeMovable(f, ns.PointIn(function() return store end, "myPoint"), true)
            t:eq(#noted, 0, "a save that reads back: nothing noted")
            t:ok(restores[f] ~= nil, "it asked to be put back after a screen change")
            f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            pcall(restores[f])
            local a, _, b, x, y = f:GetPoint()
            t:ok(a == "BOTTOMLEFT" and b == "BOTTOMLEFT" and x == 30 and y == 40,
                "put back where it was kept: " .. tostring(a) .. " " .. tostring(x) .. "," .. tostring(y))
            -- A drag (as the mouse would end one): the new place is kept under the window's own name.
            f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 11, -12)
            local stop = f:GetScript("OnDragStop")
            local okDrag = pcall(stop, f)
            t:ok(okDrag, "the end of a drag runs")
            t:ok(store.myPoint[1] == "TOPLEFT" and store.myPoint[3] == 11, "the drag's place is kept under its own name")
            t:eq(#noted, 0, "and nothing noted")
            -- The old write-only proxy: noted on the problems list, as a screen problem.
            ns:MakeMovable(f, setmetatable({}, { __newindex = function() end }), true)
            t:ok(#noted >= 1 and noted[1].kind == "screen" and noted[1].text:find("can't be put back") ~= nil,
                "a window that can't be put back goes on the problems list")
        end)
    end)
    f:ClearAllPoints()
    f:SetScript("OnDragStart", nil); f:SetScript("OnDragStop", nil)
end)
