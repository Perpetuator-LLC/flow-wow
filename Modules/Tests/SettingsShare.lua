-- Self-tests for settings export and import (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "settings share: the line reads back, bad text is refused, the preview counts changes", function(t)
    local SS = ns.settingsShare
    local line = SS.Encode({ { label = "Your leader is far away", value = true }, { label = "Quiet", value = false } })
    t:ok(not line:find("|", 1, true), "no | in the line")
    local got = SS.Decode(line)
    t:ok(got ~= nil, "reads back")
    t:eq(got.items[1].label, "Your leader is far away", "label round-trips")
    t:eq(got.items[2].value, false, "off stays off")
    t:eq(SS.Decode("hello"), nil, "not an export: nothing read")
    t:eq(SS.Decode(SS.HEADER .. ";a=1;END:2"), nil, "wrong END count: nothing read")
    local bad = SS.Decode(SS.HEADER .. ";a=2;b=1;b=0;END:3")
    t:eq(#bad.items, 1, "only the good part kept")
    t:eq(#bad.skipped, 2, "bad value and repeat skipped")
    t:eq(SS.Unescape("a%2"), nil, "broken escape refused")
    local v = false
    local rows = { A = { get = function() return v end, set = function(x) v = x end }, B = { get = function() return true end, set = function() end } }
    local plan = SS.Plan(rows, { items = { { label = "A", value = true }, { label = "B", value = true }, { label = "C", value = true } }, skipped = {} })
    t:eq(SS.PlanText(plan), "1 will change, 1 skipped, 1 already the same.", "the preview")
    SS.Apply(plan)
    t:eq(v, true, "applied through the row's own set")
end)
