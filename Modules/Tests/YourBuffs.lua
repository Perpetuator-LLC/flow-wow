-- Self-tests for the Your Buffs strip (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "your buffs: rows, times and the ran-out note", function(t)
    local B = ns.buffStrip
    t:eq(B.Time(7200), "2 h", "hours"); t:eq(B.Time(600), "10 min", "minutes"); t:eq(B.Time(45), "45 s", "seconds")
    t:eq(B.Time(nil), nil, "no time: none shown")
    local rows = B.Rows({ Fort = 1200, Aura = math.huge, Mark = 30 }, { Seal = true }, { "Seal" }, { Fort = 1800 })
    t:eq(rows[1].name, "Mark", "soonest to run out first"); t:ok(rows[1].soon, "and it runs out soon")
    t:eq(rows[2].full, 1800, "the bar's full length is the longest time seen")
    t:eq(rows[3].name, "Aura", "then the ones with no end"); t:eq(rows[3].left, nil, "with no time")
    t:ok(rows[4].gone and rows[4].name == "Seal", "then the one that ran out")
    local st = { seen = {}, gone = {}, peak = {}, order = {} }
    B.Track(st, { Seal = 30 }, { Seal = true }, 100)
    local gone = B.Track(st, {}, {}, 101)
    t:ok(gone.Seal, "your own buff seen near its end, then gone: named")
    st = { seen = {}, gone = {}, peak = {}, order = {} }
    B.Track(st, { Seal = 900 }, { Seal = true }, 100)
    gone = B.Track(st, {}, {}, 101)
    t:ok(not gone.Seal, "clicked off with time left: not nagged about")
    gone = B.Track({ seen = {}, gone = { Seal = 0 }, peak = {}, order = { "Seal" } }, {}, {}, 500)
    t:ok(not gone.Seal, "forgotten after two minutes")
    local at = B.Dock({ l = 20, r = 250, b = 600, t = 700 }, 1920, 1080, 50, "down")
    t:eq(at and at[4], 600 - B.GAP, "docked under the player frame")
    at = B.Dock({ l = 20, r = 250, b = 600, t = 700 }, 1920, 1080, 50, "up")
    t:eq(at and at[1], "BOTTOMLEFT", "growing up: above the frame")
    t:eq(B.Dock(nil, 1920, 1080, 50, "down"), nil, "no frame read: no dock")
end)

ns:Register("test", "your buffs: rows stay while the game hides buffs in a fight", function(t)
    local B = ns.buffStrip
    local prev = { at = { Fort = 1000, Seal = 150, Aura = math.huge, Old = 90 }, mine = { Seal = true } }
    local clean = B.Carry(prev, { at = { Mark = 400 }, mine = {} }, 0, 100)
    t:eq(clean.at.Fort, nil, "a clean read is the truth: nothing carried")
    local fight = B.Carry(prev, { at = { Mark = 400 }, mine = {} }, 2, 100)
    t:eq(fight.at.Fort, 1000, "hidden: a buff seen before stays")
    t:eq(fight.at.Aura, math.huge, "hidden: one with no timer stays")
    t:eq(fight.at.Old, nil, "hidden: one past its time is dropped")
    t:eq(fight.mine.Seal, true, "hidden: your own stays yours")
    t:eq(fight.at.Mark, 400, "what could be read is kept")
    t:eq(B.Carry(nil, { at = {}, mine = {} }, 3, 100).at.Fort, nil, "nothing seen before: nothing carried")
end)
