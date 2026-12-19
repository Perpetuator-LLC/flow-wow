-- Tests: an item's sources, short and under Ctrl (0.35.997). "If I hold Control I want the whole thing blown out.
-- Stacks in their own line, every single mob that drops it shown, with a percentage drop rate next to each one."
local _, ns = ...

ns:Register("test", "tooltips: the short source line names the likeliest droppers with their chance", function(t)
    local IS = ns.itemSource
    local mobs = { { name = "Silithid Hive Drone", rate = 21 }, { name = "Silithid Searcher", rate = 34, rank = 1, min = 55, max = 57 },
        { name = "Silithid Invader", rate = 0.5 }, { name = "Silithid Swarmer" } }
    t:eq(IS.Text({ drops = 4, droppers = mobs, stack = 20 }), "Drops from 4 creatures: Silithid Searcher 34%, Silithid Hive Drone 21% ...",
        "best chance first, two named, no stack on it")
    t:eq(IS.Text({ drops = 1, droppers = { { name = "Boar" } } }), "Drops from 1 creature: Boar", "one, chance unknown: no percent")
    t:eq(IS.StackText(20), "Stacks of 20", "stack: its own line"); t:eq(IS.StackText(1), "Doesn't stack", "one")
    t:eq(IS.StackText(nil), nil, "not known")
    t:eq(IS.Pct(0.5), "0.5%", "a small chance keeps its tenth"); t:eq(IS.Pct(33.6), "34%", "rounded"); t:eq(IS.Pct(2), "2%", "whole")
end)

ns:Register("test", "tooltips: under Ctrl every dropper a line, with chance, rank and level, capped", function(t)
    local IS = ns.itemSource
    local mobs = { { name = "Silithid Hive Drone", rate = 21, min = 54, max = 54 }, { name = "Silithid Searcher", rate = 34, rank = 1, min = 55, max = 57 },
        { name = "Silithid Swarmer" } }
    local l = IS.ListLines({ droppers = mobs })
    t:eq(l[1], "  Dropped by:", "a heading")
    t:eq(l[2], "    Silithid Searcher 34% (elite, level 55-57)", "best first, rank and levels")
    t:eq(l[3], "    Silithid Hive Drone 21% (level 54)", "one level")
    t:eq(l[4], "    Silithid Swarmer", "nothing known: just the name, last")
    local many = {}
    for i = 1, IS.LIST_MAX + 4 do many[i] = { name = "Mob " .. i, rate = 100 - i } end
    l = IS.ListLines({ droppers = many })
    t:eq(#l, IS.LIST_MAX + 2, "capped: heading, the list, one more line")
    t:eq(l[#l], "    and 4 more", "and N more")
    l = IS.ListLines({ vendors = { { name = "A", zone = "Z" }, { name = "B" } }, objectNames = { "Copper Vein" } })
    t:eq(table.concat(l, "|"), "  Sold by:|    A (Z)|    B", "two vendors listed; one object already on the short line: none")
end)

ns:Register("test", "tooltips: the short view keeps the source line, Ctrl shows the stack and the list, and Ctrl redraws", function(t)
    local IT = ns.itemTip
    local lines = { { text = "Drops from 2 creatures: A 34% ..." }, { text = "Stacks of 20" }, { text = "  Dropped by:" }, { text = "    A 34%" } }
    local part = { key = "source", lines = lines, brief = ns.itemSource.BriefOf(lines) }
    local short = IT.Layout({ part }, false)
    t:ok(#short == 3 and short[2].text == lines[1].text and short[3].hint, "short: the one line and Hold Ctrl")
    local full = IT.Layout({ part }, true)
    t:eq(#full, 5, "Ctrl: every line")
    t:eq(full[3].text, "Stacks of 20", "the stack on its own line")
    if InCombatLockdown() then return end
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    local ok = pcall(GameTooltip.SetItemByID, GameTooltip, 2589)
    local okR, r = pcall(IT.Redraw)
    t:ok(not ok or (okR and r ~= nil), "Ctrl pressed over an item redraws it without an error")
    GameTooltip:Hide()
end)

-- 0.35.1034: whether this client's QuestieDB gives drop chances is read in game, a diagnostics line per item.
ns:Register("test", "tooltips: the diagnostics say how many droppers came with a drop chance", function(t)
    local IS = ns.itemSource
    t:eq(IS.RateLine(20476, { 1, 2, 3, 4 }, { { name = "A", rate = 34 }, { name = "B" }, { name = "C", rate = 0.5 } }),
        "item 20476: 4 droppers in the data, 3 named, 2 with a drop chance", "listed, named, with a chance")
    t:eq(IS.RateLine(1, nil, nil), "item 1: 0 droppers in the data, 0 named, 0 with a drop chance", "nothing: no error")
end)
