-- Self-tests for the Flow Buffs list (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- anything touched is put back.

local _, ns = ...

local with = ns.tests.With

ns:Register("test", "your buffs: rows in order, times, the cap and the dock", function(t)
    local B = ns.buffStrip
    t:eq(B.Time(7200), "2 h", "hours"); t:eq(B.Time(600), "10 min", "minutes"); t:eq(B.Time(45), "45 s", "seconds")
    t:eq(B.Time(nil), nil, "no time: none shown")
    local rows = B.Sort({ { name = "Fort", at = 1300 }, { name = "Thorns", at = math.huge }, { name = "Mark", at = 130 },
                          { name = "Aura", at = math.huge } })
    t:eq(rows[1].name, "Mark", "soonest to run out first"); t:eq(rows[2].name, "Fort", "then the next")
    t:eq(rows[3].name, "Aura", "then the ones with no end, by name"); t:eq(rows[4].name, "Thorns", "the last of them")
    t:eq(B.Left(rows[1], 100), 30, "seconds left, from the time it ends")
    t:eq(B.Left(rows[3], 100), nil, "no end: no time")
    local peaks = B.Peaks({ Gone = 50 }, rows, 100)
    t:eq(peaks.Fort, 1200, "the bar's full length is the longest time seen")
    B.Peaks(peaks, rows, 400)
    t:eq(peaks.Fort, 1200, "and stays as the time runs down")
    t:eq(peaks.Gone, nil, "a buff no longer on you is forgotten")
    local shown, more = B.Cap(3)
    t:ok(shown == 3 and more == 0, "a few buffs: all listed")
    shown, more = B.Cap(B.MAX + 4)
    t:ok(shown == B.MAX and more == 4, "many: " .. B.MAX .. " rows, the rest counted")
    t:eq(B.MoreText(4), "+4 more", "and said in one line")
    shown, more = B.Cap(nil)
    t:ok(shown == 0 and more == 0, "nothing read: nothing listed")
    local at = B.Dock({ l = 20, r = 250, b = 600, t = 700 }, 1920, 1080)
    t:eq(at and at[4], 600 - B.GAP, "docked under the player frame")
    t:eq(at and at[3], 20, "left edges in line")
    t:eq(B.Dock({ l = 20, r = 250, b = 10, t = 100 }, 1920, 1080), nil, "no room under it: no dock")
    t:eq(B.Dock(nil, 1920, 1080), nil, "no frame read: no dock")
end)

-- (The contributor's "rows stay while the game hides buffs in a fight", now by the one reader: ns.api.Buffs
-- answers nil when any name or time is hidden, and the rows from before stay.)
ns:Register("test", "your buffs: rows stay while the game hides buffs in a fight", function(t)
    local B = ns.buffStrip
    local last = { { name = "Old", at = 90 }, { name = "Seal", at = 150 }, { name = "Fort", at = 1000 }, { name = "Aura", at = math.huge } }
    local read = { { name = "Mark", at = 400 } }
    local rows, fresh = B.Latest(last, read, 100)
    t:ok(rows == read and fresh == true, "a clean read is the truth: nothing carried")
    rows, fresh = B.Latest(last, nil, 100)
    t:ok(rows == last and fresh == false, "hidden: the rows seen before stay")
    t:eq(#rows, 3, "but for the one past its time")
    t:eq(rows[1].name, "Seal", "a buff seen before stays"); t:eq(B.Left(rows[1], 100), 50, "and its time counts down by itself")
    t:eq(rows[3].at, math.huge, "one with no timer stays")
    rows = B.Latest(nil, nil, 100)
    t:eq(rows, nil, "nothing seen before: nothing carried")
    t:ok(type(ns.api.Buffs) == "function", "the read is Compat's, beside ns.api.Buff")
    local ok, list = pcall(ns.api.Buffs, "player")
    t:ok(ok and (list == nil or type(list) == "table"), "it answers a list, or nil when the game won't say")
    if ok and type(list) == "table" and list[1] then
        t:ok(type(list[1].name) == "string" and type(list[1].at) == "number", "a row has its name and the time it ends")
    end
end)

ns:Register("test", "click: the Flow Buffs tick and /flow buffs on, off", function(t)
    local B = ns.buffStrip
    ns.db.screen = ns.db.screen or {}
    local was, wasPlace = ns.db.screen.buffStrip, ns.db.screen.buffStripPlace
    local def
    for _, d in ipairs(ns.settings.extraChecks) do
        if type(d) == "table" and d.frame == "FlowBuffStrip" then def = d end
    end
    t:ok(def ~= nil, "the tick is in Flow Settings")
    if def then
        t:eq(ns.settings.PlaceOf(def, "use"), "key", "with the self button's ticks")
        t:ok(tostring(def.note):find("not checked in game yet", 1, true) ~= nil, "and says it isn't checked in game yet")
        ns.db.screen.buffStrip = nil
        t:eq(def.get(), false, "off as it comes")
        local ok, err = pcall(def.set, true)
        t:ok(ok, "ticking it works" .. (ok and "" or (": " .. tostring(err))))
        t:ok(def.get() == true and B.Built(), "on: the list is made")
        local f = _G.FlowBuffStrip
        t:ok(f ~= nil and not f:IsMouseEnabled(), "it takes no mouse: clicks go through to the world")
        ok, err = pcall(def.set, false)
        t:ok(ok, "unticking it works" .. (ok and "" or (": " .. tostring(err))))
        t:ok(def.get() == false and f ~= nil and not f:IsShown(), "off: nothing shown")
    end
    with(ns, "Print", function() end, function()
        local ok, err = pcall(ns.commands.buffs, "on")
        t:ok(ok and B.Shown(), "/flow buffs on" .. (ok and "" or (": " .. tostring(err))))
        ok, err = pcall(ns.commands.buffs, "off")
        t:ok(ok and not B.Shown(), "/flow buffs off" .. (ok and "" or (": " .. tostring(err))))
        ok, err = pcall(ns.commands.buffs, "")
        t:ok(ok and not B.Shown(), "/flow buffs alone only says how it stands" .. (ok and "" or (": " .. tostring(err))))
    end)
    ns.db.screen.buffStripPlace = wasPlace
    if was == true then pcall(B.Set, true) end
    ns.db.screen.buffStrip = was
end)

ns:Register("test", "click: weapon enchants in the buff list: off until ticked, main hand first", function(t)
    local B = ns.buffStrip
    local tiles = B.WeaponTiles(true, 90000, 40, 1, false, 0, 0)
    t:ok(#tiles == 1 and tiles[1].left == 90 and tiles[1].count == 40 and tiles[1].slot == B.MAIN_SLOT, "main hand only")
    tiles = B.WeaponTiles(true, 1000, 0, 1, true, 2000, 0)
    t:ok(#tiles == 2 and tiles[1].slot == B.MAIN_SLOT and tiles[2].slot == B.OFF_SLOT and tiles[1].count == nil, "both hands, no charges")
    t:eq(#B.WeaponTiles(nil, nil, nil, nil, true, nil, 0), 0, "an unreadable time is left out")

    ns.db.screen = ns.db.screen or {}
    local was = ns.db.screen.buffStripWeapon
    local def
    for _, d in ipairs(ns.settings.extraChecks) do
        if d.label == "Show weapon enchants in that list (stones, oils, poisons)" then def = d end
    end
    t:ok(def and def.get and def.set, "the tick is in Flow Settings")
    if def and def.get and def.set then
        ns.db.screen.buffStripWeapon = nil
        t:eq(def.get(), false, "off as it comes")
        t:ok(pcall(def.set, true) and def.get() == true, "a click ticks it")
        t:ok(pcall(def.set, false) and def.get() == false, "a click unticks it")
    end
    ns.db.screen.buffStripWeapon = was
end)
