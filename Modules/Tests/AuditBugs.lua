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
