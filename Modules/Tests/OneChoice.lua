-- Self-tests for the one-line NPC window pick (Items/OneChoice.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)). Pure functions only: no game function is stood in for.

local _, ns = ...

ns:Register("test", "talk: an NPC with one line (bank, trainer, flight, auction) has it picked, nothing else is", function(t)
    local OC = ns.oneChoice
    local bank = { id = 1, name = "I would like to check my deposit box.", icon = 132050 }
    local trainer = { id = 2, name = "I seek training.", type = "trainer" }
    local flight = { id = 3, name = "Show me where I can fly.", type = "taxi" }
    local auction = { id = 4, name = "I would like to browse the auctions.", icon = 528409 }
    local inn = { id = 5, name = "Make this inn your home.", icon = 132052 }
    local shop = { id = 6, name = "I would like to buy from you.", icon = 132060 }
    local chat = { id = 7, name = "Tell me about the Barrens.", icon = 132053 }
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
    t:eq(OC.TooSoon(10.5, 10), true, "opened again within the gap: not picked twice")
    t:eq(OC.TooSoon(13, 10), false, "after the gap: picked")
    t:eq(OC.TooSoon(10, nil), false, "never picked yet")
    local keep = ns.db and ns.db.oneChoice
    if ns.db then
        ns.db.oneChoice = nil; t:eq(OC.On(), true, "on unless you turn it off")
        ns.db.oneChoice = false; t:eq(OC.On(), false, "off when you untick it")
        ns.db.oneChoice = keep
    end
end)
