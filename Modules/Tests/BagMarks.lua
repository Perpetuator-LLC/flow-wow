-- Self-tests: Flow's marks on your bag slots (Modules/Items/BagIcons.lua).
local _, ns = ...

-- 0.35.848: "OnUpdate BagIcons.lua" took 60 ms now and then (x13 on 0.35.845): every loot rebuilt
-- Flow Banker's two lists with every bag shut, painting nothing.
ns:Register("test", "bags: a change with every bag shut waits until a bag or the bank shows", function(t)
    local B = ns.bagIcons
    t:eq(B.TickWork(true, false, false, false, 0.5), "later", "changed, nothing showing: wait, no work")
    t:eq(B.TickWork(true, false, true, false, 0.5), "all", "changed, a bag of its own showing: all")
    t:eq(B.TickWork(true, true, true, false, 0.5), "all", "changed, the backpack showing: all")
    t:eq(B.TickWork(true, false, true, true, 0.5), "all", "changed, the bank showing: all")
    t:eq(B.TickWork(false, true, true, false, 0.05), "slots", "the backpack open: now and then its slots again, not Flow Banker's list (0.35.906: that was the 60 ms)")
    t:eq(B.TickWork(true, true, true, false, 0.05), "all", "a change wins over the now-and-then: all")
    t:eq(B.TickWork(false, true, true, false, 0.5), nil, "the backpack open, nothing changed: nothing most times")
    t:eq(B.TickWork(false, false, true, true, 0.5), "bank", "the bank open: its slots gone over")
    t:eq(B.TickWork(false, false, false, false, 0.05), nil, "nothing changed, nothing showing: nothing")
    t:ok(type(B.AnyBagShown()) == "boolean", "whether a bag shows is read without an error")
    t:ok(ns.perf.stats[B.PERF] ~= nil, "the work is timed as its own row, with parts")
end)
