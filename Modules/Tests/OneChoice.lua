-- Self-tests for the one-line NPC window pick (Items/OneChoice.lua, and the one decision it shares
-- with the shop's helper, Items/VendorTalk.lua VT.Decide). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)). Values are passed in: no game function is stood in for.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

local bank = { id = 1, name = "I would like to check my deposit box.", icon = 132050 }
local trainer = { id = 2, name = "I seek training.", type = "trainer" }
local flight = { id = 3, name = "Show me where I can fly.", type = "taxi" }
local auction = { id = 4, name = "I would like to browse the auctions.", icon = 528409 }
local inn = { id = 5, name = "Make this inn your home.", icon = 132052 }
local shop = { id = 6, name = "I would like to buy from you.", icon = 132060 }
local chat = { id = 7, name = "Tell me about the Barrens.", icon = 132053 }

ns:Register("test", "talk: an NPC with one line (bank, trainer, flight, auction) has it picked, nothing else is", function(t)
    local OC = ns.oneChoice
    t:eq(OC.Pick({ bank }, 0, false, true), bank, "a banker with one line: picked")
    t:eq(OC.Pick({ trainer }, 0, false, true), trainer, "a trainer, by its older type name")
    t:eq(select(2, OC.Pick({ flight }, 0, false, true)), "flight", "a flight master: said what kind")
    t:eq(OC.Pick({ auction }, 0, false, true), auction, "an auctioneer")
    t:eq(OC.Pick({ bank, trainer }, 0, false, true), nil, "two lines: yours to choose")
    t:eq(OC.Pick({ inn }, 0, false, true), nil, "an inn is never picked: it makes it your home")
    t:eq(OC.Pick({ shop }, 0, false, true), nil, "a shop is the vendor helper's, not this one's")
    t:eq(OC.Pick({ chat }, 0, false, true), nil, "plain talk is left alone")
    t:eq(OC.Pick({ bank }, 1, false, true), nil, "a quest here comes first")
    t:eq(OC.Pick({ bank }, 0, true, true), nil, "Ctrl or Shift held")
    t:eq(OC.Pick({ bank }, 0, false, false), nil, "off")
    t:eq(OC.Pick({}, 0, false, true), nil, "no lines"); t:eq(OC.Pick(nil, nil, false, true), nil, "nothing read: nothing, no error")
    t:eq(OC.Kind("nonsense"), nil, "not a line: no kind")
    t:eq(OC.Kind(bank), "bank", "the kinds are the shop helper's (VT.IsOther)")
    t:eq(OC.Kind({ type = "battlemaster" }), nil, "a kind the shop helper knows but this one doesn't pick")
end)

ns:Register("test", "talk: a lone line whose words could cost or undo something is never picked, whatever its icon", function(t)
    local OC = ns.oneChoice
    local pick, why = OC.Pick({ { id = 8, name = "Unlearn my talents.", icon = 132058 } }, 0, false, true)
    t:ok(pick == nil and tostring(why):find("unlearn", 1, true) ~= nil, "\"Unlearn my talents\" with the trainer's icon: refused, and says why")
    t:eq(OC.Pick({ { id = 9, name = "I wish to RESET my talents.", type = "trainer" } }, 0, false, true), nil, "reset, in any case")
    t:eq(OC.Pick({ { id = 10, name = "Forget this profession.", type = "trainer" } }, 0, false, true), nil, "forget")
    t:eq(OC.Pick({ { id = 11, name = "Bind me here.", icon = 132050 } }, 0, false, true), nil, "bind")
    t:eq(OC.Pick({ { id = 12, name = "Make this my home.", icon = 132057 } }, 0, false, true), nil, "home")
    t:eq(OC.Risky(bank), nil, "a banker's own line has none of those words")
    t:eq(OC.Risky(nil), nil, "nothing read: no error")
end)

ns:Register("test", "talk: one decision for a greeting: the shop first, then the only line, never twice in a moment", function(t)
    local VT, OC = ns.vendorTalk, ns.oneChoice
    local pick, who = VT.Decide({ shop }, 0, false, true, true, OC.Pick, 100, nil)
    t:ok(pick == shop and who == "shop", "a shop's line is the shop helper's")
    local kind
    pick, who, _, kind = VT.Decide({ bank }, 0, false, true, true, OC.Pick, 100, nil)
    t:ok(pick == bank and who == "one" and kind == "bank", "no shop, one banker line: picked, kind said")
    pick, who = VT.Decide({ bank }, 0, false, true, false, OC.Pick, 100, nil)
    t:ok(pick == nil and who == nil, "the only-line tick off: the window is left as it always was")
    pick = VT.Decide({ bank }, 0, true, true, true, OC.Pick, 100, nil)
    t:eq(pick, nil, "Ctrl or Shift held stops both")
    pick = VT.Decide({ bank }, 1, false, true, true, OC.Pick, 100, nil)
    t:eq(pick, nil, "a quest here stops both")
    pick, _, _, kind = VT.Decide({ bank }, 0, false, true, true, OC.Pick, 100.5, 100)
    t:ok(pick == nil and tostring(kind):find("again", 1, true) ~= nil, "the window opened again within the gap: not picked twice")
    pick = VT.Decide({ bank }, 0, false, true, true, OC.Pick, 103, 100)
    t:eq(pick, bank, "after the gap: picked")
    pick, who = VT.Decide({ shop }, 0, false, true, true, OC.Pick, 100.5, 100)
    t:ok(pick == shop and who == "shop", "the shop opens as before, gap or not")
    pick = VT.Decide({ bank }, 0, false, true, true, nil, 100, nil)
    t:eq(pick, nil, "the other helper's file not there: nothing, no error")
    t:eq(VT.TooSoon(10.5, 10), true, "within the gap"); t:eq(VT.TooSoon(13, 10), false, "after it"); t:eq(VT.TooSoon(10, nil), false, "never picked yet")
    with(OC, "last", nil, function()
        t:ok(OC.Note(bank, "bank"):find("picked the only line (bank)", 1, true) ~= nil, "what it picked is kept for /flow onechoice")
        t:ok(OC.Note(nil, "more than one line"):find("left alone", 1, true) ~= nil, "and why it left a window alone")
    end)
end)

ns:Register("test", "click: the only-line tick and /flow onechoice on|off turn it on and off; off unless you turn it on", function(t)
    local OC = ns.oneChoice
    ns.db.sell = ns.db.sell or {}
    local keep, keepLast = ns.db.sell.oneChoice, OC.last
    local row
    for _, def in ipairs(ns.settings.extraChecks) do
        if type(def) == "table" and type(def.label) == "string" and def.label:find("Pick the only line", 1, true) then row = def end
    end
    t:ok(row ~= nil, "the tick is on the settings page")
    if row then
        t:ok(row.label:find("(not checked in game yet)", 1, true) ~= nil, "and says it isn't checked in game yet")
        t:eq(row.group, "loot", "beside the shop's tick, by use"); t:eq(row.topic, "bags", "and by subject")
        ns.db.sell.oneChoice = nil
        t:eq(row.get(), false, "never set: off")
        t:ok(pcall(row.set, true), "ticking it doesn't error")
        t:eq(OC.On(), true, "ticked: on")
        t:ok(pcall(row.set, false), "unticking it doesn't error")
        t:eq(OC.On(), false, "unticked: off")
    end
    t:ok(pcall(ns.commands.onechoice, "on"), "/flow onechoice on doesn't error")
    t:eq(ns.db.sell.oneChoice, true, "and turns it on")
    t:ok(pcall(ns.commands.onechoice, "off"), "/flow onechoice off doesn't error")
    t:eq(ns.db.sell.oneChoice, false, "and off")
    t:ok(pcall(ns.commands.onechoice, ""), "/flow onechoice alone says where it stands")
    t:eq(ns.db.sell.oneChoice, false, "and changes nothing")
    ns.db.sell.oneChoice, OC.last = keep, keepLast
end)
