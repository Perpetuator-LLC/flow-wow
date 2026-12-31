-- Self-tests: a place whose service changes (a bank that's sometimes an auctioneer) and "Not here: use
-- another" (Modules/Nav/ServiceSwap.lua, 0.35.1012). Every saved or session change is put back.
local _, ns = ...

local CROSS = {
    { name = "Uninspected Shipment", map = 1413, x = 0.4996, y = 0.2942, roles = { bank = true } },
    { name = "Auctioneer Quickcoin", map = 1413, x = 0.4992, y = 0.2946, roles = { auction = true } },
    { name = "Karus", map = 1454, x = 0.4944, y = 0.6945, roles = { bank = true } },
    { name = "Auctioneer Thathung", map = 1454, x = 0.5569, y = 0.6278, roles = { auction = true } },
}

ns:Register("test", "places: a spot seen as a bank and an auction house is a sometimes bank", function(t)
    local SW = ns.serviceSwap
    local m = SW.Mixed(CROSS)
    t:ok(m["Uninspected Shipment"] ~= nil, "the Crossroads bank shares its spot with the auctioneer")
    t:eq(m["Uninspected Shipment"] and m["Uninspected Shipment"].partner, "Auctioneer Quickcoin", "its partner is the auctioneer")
    t:eq(m["Karus"], nil, "Orgrimmar's bank, 60 yd from an auctioneer, is a bank")
    local both = SW.Mixed({ { name = "Swapper", map = 1, x = 0.5, y = 0.5, roles = { bank = true, auction = true } } })
    t:eq(both.Swapper and both.Swapper.partner, "Swapper", "one NPC seen as both is one too")
end)

ns:Register("test", "places: a sometimes bank counts only when a bank opened there lately", function(t)
    local SW = ns.serviceSwap
    local m = SW.Mixed(CROSS)
    local ok, why = SW.Usable("Uninspected Shipment", "bank", 1000, m, {}, {})
    t:eq(ok, false, "never opened this session: the planner skips it")
    t:ok(type(why) == "string" and why:find("Auctioneer Quickcoin", 1, true) ~= nil, "and says why")
    t:eq((SW.Usable("Uninspected Shipment", "bank", 1000, m, {}, { ["Uninspected Shipment"] = 900 })), true, "opened 100 s ago: used")
    t:eq((SW.Usable("Uninspected Shipment", "bank", 9000, m, {}, { ["Uninspected Shipment"] = 900 })), false, "opened over 30 minutes ago: skipped again")
    t:eq((SW.Usable("Karus", "bank", 1000, m, {}, {})), true, "a real bank is always used")
    t:eq((SW.Usable("Karus", "bank", 1000, m, { Karus = { bank = true } }, {})), false, "unless marked not here this session")
    t:eq((SW.Usable("Karus", "auction", 1000, m, { Karus = { bank = true } }, {})), true, "only for that service")
end)

ns:Register("test", "places: a schedule is named only when the times say so", function(t)
    local SW = ns.serviceSwap
    local base = time({ year = 2026, month = 12, day = 13, hour = 0 })
    local function at(h) return base + h * 3600 end
    t:eq(SW.ScheduleHint({ { t = at(1), s = "bank" }, { t = at(2), s = "auction" } }), nil, "too few sightings: nothing")
    local apart = { { t = at(1), s = "bank" }, { t = at(2), s = "bank" }, { t = at(3), s = "bank" },
                    { t = at(13), s = "auction" }, { t = at(14), s = "auction" }, { t = at(15), s = "auction" } }
    t:ok(SW.ScheduleHint(apart) ~= nil, "bank and auctioneer at different hours: said")
    apart[#apart + 1] = { t = at(2) + 600, s = "auction" }
    t:eq(SW.ScheduleHint(apart), nil, "both seen in one hour: no schedule")
    local log = {}
    t:eq(SW.Note(log, "k", "bank", "A", 100), true, "a sighting is kept")
    t:eq(SW.Note(log, "k", "bank", "A", 120), false, "the same visit isn't kept twice")
    t:eq(#log.k, 1, "one entry")
end)

ns:Register("test", "places: the bank step goes to the next real bank", function(t)
    local SW = ns.serviceSwap
    local saved = {}
    for _, p in ipairs({ CROSS[1], CROSS[2] }) do
        local name = "FlowTest " .. p.name
        saved[name] = ns.db.places[name] or false
        ns.db.places[name] = { map = p.map, x = p.x, y = p.y, roles = p.roles, kind = p.roles.bank and "bank" or "auction" }
    end
    saved["FlowTest Real Bank"] = ns.db.places["FlowTest Real Bank"] or false
    ns.db.places["FlowTest Real Bank"] = { map = 1454, x = 0.49, y = 0.69, roles = { bank = true }, kind = "bank" }
    SW.Invalidate()
    local ok, err = pcall(function()
        local _, names = ns.skillPlan.BankerPoints()
        local has = {}
        for _, n in ipairs(names or {}) do has[n] = true end
        t:eq(has["FlowTest Uninspected Shipment"], nil, "the sometimes bank isn't planned")
        t:eq(has["FlowTest Real Bank"], true, "a real bank is")
        t:eq(SW.MovedLine("Crossroads", "Thunder Bluff", 2200.4), "The Crossroads' banker is an auctioneer now: next bank Thunder Bluff, 2200 yd", "the line at the spot")
    end)
    for name, v in pairs(saved) do ns.db.places[name] = v or nil end
    SW.Invalidate()
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: Not here: use another re-plans a bank step", function(t)
    local SW = ns.serviceSwap
    local name = "FlowTest Away Bank"
    local had, oldPrint, oldCollect = ns.db.places[name], ns.Print, ns.nav.RequestCollect
    local hadAway = SW.away[name]
    ns.db.places[name] = { map = 1454, x = 0.49, y = 0.69, roles = { bank = true }, kind = "bank" }
    SW.Invalidate()
    local said, collected = {}, 0
    ns.Print = function(_, msg) said[#said + 1] = tostring(msg) end
    ns.nav.RequestCollect = function() collected = collected + 1 end
    local ok, err = pcall(function()
        local g = { key = "9999:bank", fetch = { [1] = 1 }, npcs = { name }, points = { { map = 1454, x = 0.49, y = 0.69 } } }
        local items = { { text = "Open it" }, ns.nav.SkipItem(g), { sep = true } }
        items[2].text = "Whatever it's called"   -- (26.53.112: found by its mark, not its words)
        ns.nav.AddNotHere(items, g)
        t:eq(items[3] and items[3].text, "Not here: use another", "it sits right after Skip this step")
        local whole = ns.stepMenu.Items(g)
        for i, it in ipairs(whole) do if it.skip then t:eq(whole[i + 1] and whole[i + 1].text, "Not here: use another", "in the step's whole menu too") end end
        t:eq(#ns.nav.AddNotHere({ ns.nav.SkipItem({ key = "1234:5" }) }, { key = "1234:5" }), 1, "not on a quest step")
        local okC = pcall(items[3].func)
        t:ok(okC, "clicking it doesn't error")
        t:eq(ns.places.CanUse(name, "bank"), false, "the bank is marked not here")
        t:eq(ns.places.CanUse(name, "auction"), true, "only for the bank")
        t:ok(collected > 0, "the route is planned again")
        t:ok(said[1] and said[1]:find("isn't here", 1, true) ~= nil, "and it says so")
    end)
    ns.Print, ns.nav.RequestCollect = oldPrint, oldCollect
    ns.db.places[name] = had
    SW.away[name] = hadAway
    SW.Invalidate()
    if not ok then error(err, 0) end
end)
