-- Self-tests for the info bar (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...));
-- only the pure parts are tested, and anything touched is put back.

local _, ns = ...

ns:Register("test", "info bar: chosen metrics read from a line of words", function(t)
    local IB = ns.infoBar
    t:eq(table.concat(IB.Parse(IB.DEFAULT), " "), "gold bags durability xp clock", "the first five")
    t:eq(table.concat(IB.Parse("FPS, latency fps nonsense"), " "), "fps latency", "order kept; repeats and unknown words dropped")
    t:eq(table.concat(IB.Parse("Experience zone"), " "), "xp location", "other names for an item")
    t:eq(#IB.Parse(nil), 0, "nothing saved: nothing parsed")
    t:eq(table.concat(IB.With({ "gold", "bags" }, "gold", true), " "), "bags gold", "added: at the end, once")
    t:eq(table.concat(IB.With({ "gold", "bags" }, "gold", false), " "), "bags", "removed")
    t:eq(#IB.With({}, "nonsense", true), 0, "an unknown item is never added")
    local hunter, mage = table.concat(IB.Available("HUNTER"), " "), table.concat(IB.Available("MAGE"), " ")
    t:ok(hunter:find("ammo") and not hunter:find("shards"), "a hunter gets ammo, not shards")
    t:ok(not mage:find("ammo") and not mage:find("shards"), "a mage gets neither")
end)

ns:Register("test", "info bar: on by default, off when another bar add-on is loaded", function(t)
    local IB = ns.infoBar
    t:ok(IB.DefaultOn(function() return false end), "no other bar add-on: on")
    t:ok(not IB.DefaultOn(function(name) return name == "Titan" end), "Titan Panel loaded: off")
    t:ok(not IB.DefaultOn(function(name) return name == "ElvUI" end), "ElvUI loaded: off")
    t:ok(IB.DefaultOn(function() error("x") end), "a check that errors: on, no error")
    t:ok(IB.DefaultOn(nil), "no way to check: on")
end)

ns:Register("test", "info bar: old settings migrate once", function(t)
    local IB = ns.infoBar
    local d = IB.Migrate({ infoBarLayout = "strip", infoBarPoint = { "TOP", "TOP", 5, -20 }, infoBarSize = { 320, 20 },
        infoBarMetrics = "gold xp" })
    t:eq(d.infoBarDock, "top", "the old strip: docked at the top")
    t:eq(d.infoBarPoint, nil, "its old spot dropped"); t:eq(d.infoBarSize, nil, "and its size")
    t:eq(d.infoBarMetrics, "gold xp clock", "the chosen items kept, the clock added")
    t:eq(IB.Migrate({ infoBarLayout = "box" }).infoBarDock, "free", "the old box: free-floating")
    t:eq(IB.Migrate({ infoBarDock = "bottom", infoBarMetrics = "gold" }).infoBarMetrics, "gold", "done once only")
end)

ns:Register("test", "info bar: layout never overlaps", function(t)
    local IB = ns.infoBar
    t:eq(IB.ItemWidth(30.2), IB.ICON + IB.GAP + 31, "icon, gap, text rounded up")
    local spots, seps, used = IB.Layout({ { w = 50, side = "left" }, { w = 40, side = "left" }, { w = 30, side = "right" } }, 400, 10)
    t:eq(spots[1], 10, "first left item at the padding")
    t:eq(spots[2], 10 + 50 + 20, "the next one after it, past a separator's room")
    t:eq(spots[3], 400 - 10 - 30, "the right item ends at the right edge")
    t:eq(seps[1], 70, "a separator halfway in the gap")
    t:eq(#seps, 2, "and one between the left and right groups")
    t:eq(used, 10 + 50 + 20 + 40 + 20 + 30 + 10, "the width the items need")
    spots = IB.Layout({ { w = 200, side = "left" }, { w = 200, side = "left" }, { w = 50, side = "right" } }, 400, 10)
    t:eq(spots[2], false, "a left item that would run into the right ones is dropped")
    t:eq(spots[3], 340, "the right one still shown")
    spots = IB.Layout({ { w = 10, side = "right" }, { w = 20, side = "right" } }, 100, 5)
    t:ok(spots[1] < spots[2], "right items keep the chosen order")
    t:eq(IB.Side("clock", nil), "right", "the clock sits right at first")
    t:eq(IB.Side("clock", { clock = "left" }), "left", "unless moved")
end)

ns:Register("test", "info bar: tiles and tip lines", function(t)
    local IB = ns.infoBar
    local tiles = IB.Tiles({ "bags", "xp", "hearth", "latency" }, {
        bags = { { free = 3, total = 16, family = 0 }, { free = 5, total = 10, family = 0 }, { free = 9, total = 9, family = 8 } },
        xp = { cur = 50, max = 200, rested = 0 },
        hearth = 0,
    })
    t:eq(tiles[1].text, "8", "free slots in ordinary bags only")
    t:eq(tiles[2].text, "25%", "experience as a share")
    t:eq(tiles[3].text, "Ready", "hearth ready")
    t:eq(tiles[4].text, IB.NOT_AVAILABLE, "an unread metric keeps its tile")
    t:ok(not tiles[4].available, "and is marked as not available")
    t:eq(IB.Detail("hearth", 125), "Hearthstone: 3 min", "minutes round up")
    t:eq(IB.Detail("latency", { home = 40, world = 55 }), "Latency: home 40 ms, world 55 ms", "both latencies in the tip")
    t:eq(IB.Detail("fps", nil), "Frame rate: not available", "unread: said so")
    local tip = IB.Tip({ "gold" }, { gold = 12345 })
    t:eq(tip[#tip], IB.CLICK, "the tip ends with the click line")
    t:eq(IB.Clamp("30", 8, 24, 12), 24, "font size clamped")
    t:eq(IB.Clamp("x", 8, 24, 12), 12, "not a number: the default")
    t:eq(IB.PushedY(-13, 24, true), -37, "docked at the top: the buffs move down by the bar's height")
    t:eq(IB.PushedY(-13, 24, false), -13, "not at the top: back where the game had them")
    t:eq(IB.Tiles({ "xp" }, { xp = { cur = 50, max = 200, rested = 100 } })[1].text, "25% |cff4fa0ff+50%|r", "rested shown after the share")
    t:eq(IB.Tiles({ "location" }, { location = { zone = "Elwynn Forest", x = 0.4123, y = 0.6 } })[1].text,
        "Elwynn Forest (41.2, 60.0)", "zone and coordinates")
    t:eq(IB.Coords(0, 0), nil, "no position (an instance): no coordinates")
    t:eq(IB.Tiles({ "hearth" }, { hearth = { left = 0, where = "Goldshire" } })[1].text, "Goldshire", "ready: where it takes you")
    t:eq(IB.Tiles({ "friends" }, { friends = { online = 2, total = 9 } })[1].text, "2/9", "friends online of all")
    t:eq(IB.Tiles({ "guild" }, { guild = false })[1].text, "No guild", "not in a guild: said so")
    local it = IB.ItemTip("gold", 30000, { goldStart = 10000 })
    t:eq(it[3], "This session: +2g", "gold tip: the session's change")
    t:eq(it[#it], IB.RIGHT_CLICK, "every item tip ends with the right-click line")
    t:eq(IB.ItemTip("bags", nil)[#IB.ItemTip("bags", nil) - 1], IB.CLICKS.bags, "bags: the click opens them")
    t:eq(IB.ItemTip("durability", { [16] = { cur = 10, max = 100 }, [1] = { cur = 90, max = 100 } })[3],
        "Most worn: Main hand", "durability tip: the most worn item")
end)
