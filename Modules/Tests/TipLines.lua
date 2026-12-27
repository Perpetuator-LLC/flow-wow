-- Self-tests for 26.52.80: an item's tooltip is kept only once it's whole (Gear/TipLines.lua).
local _, ns = ...

local GLOVES = "|cff1eff00|Hitem:7349::::::::38:::::|h[Herbalist's Gloves]|h|r"
local told
ns:Register("tipReadAgain", "test:tip", function(id) told = id end)
local function tip(...)
    local out = {}
    for i = 1, select("#", ...) do out[i] = { left = (select(i, ...)), right = "" } end
    return out
end

ns:Register("test", "gear: a tooltip that isn't whole yet isn't kept", function(t)
    local G, With = ns.gear, ns.tests.With
    t:ok(G.TipWhole(tip("Gloves", "Hands"), true, true), "the item's there and it has lines: whole")
    t:ok(not G.TipWhole(tip("Gloves", "Hands"), false, true), "the game hasn't sent the item: not whole")
    t:ok(not G.TipWhole(tip("Gloves"), true, true), "gear with only its name: not whole")
    t:ok(G.TipWhole(tip("Maple Seed"), true, false), "a seed with only its name: whole")
    t:ok(not G.TipWhole({}, true, false), "nothing at all: not whole")
    t:ok(not G.TipWhole(tip("Retrieving item information", "x"), nil, false), "still being fetched: not whole")
    -- Read half, asked of the game, read again at the next call, kept once whole.
    local reads, asked, now, loaded = 0, 0, tip("Gloves"), false
    With(G, "ReadTip", function() reads = reads + 1; return now, loaded, true, nil end, function()
        With(G, "AskItem", function() asked = asked + 1 end, function()
            G.TipForget(GLOVES)
            local l, whole = G:TooltipLines(GLOVES)
            t:ok(#l == 1 and whole == false and asked == 1, "a half one is handed out, said so, and the item asked for")
            now, loaded = tip("Gloves", "Hands", "Equip: Increased Herbalism +2."), true
            l, whole = G:TooltipLines(GLOVES)
            t:ok(#l == 3 and whole == true and reads == 2 and asked == 1, "the next one asked is read again: whole")
            G:TooltipLines(GLOVES)
            t:eq(reads, 2, "and from then on it's kept")
            G.TipForget(GLOVES)
        end)
    end)
end)

ns:Register("test", "gear: what was worked out from a half tooltip is forgotten when the rest comes", function(t)
    local G, With = ns.gear, ns.tests.With
    local now, loaded = tip("Gloves"), false
    told = nil
    With(G, "ReadTip", function() return now, loaded, true, 991199 end, function()
        With(G, "AskItem", function() end, function()
            G.TipForget(GLOVES)
            G:TooltipLines(GLOVES)
            t:eq(G.ItemArrived(7349), 0, "news of the item with nothing new in it: nothing forgotten")
            t:eq(told, nil, "nobody told")
            now, loaded = tip("Gloves", "Hands"), true
            t:eq(G.ItemArrived(7349), 1, "the item came: read again")
            t:eq(told, 7349, "the rules that kept something from it are told")
            -- An "Equip:" line that comes after the item itself: the tooltip looked whole.
            told, now = nil, tip("Gloves", "Hands", "Equip: Increased Herbalism +2.")
            t:eq(#G:TooltipLines(GLOVES), 2, "kept, as it looked whole")
            G.TipNews(991199)
            t:ok(told == 7349 and #G:TooltipLines(GLOVES) == 3, "the tooltip's own news: read again, and told")
            local s = G.TipSeen(GLOVES)
            local line = G.TipLine("gloves", "professionGear", s)
            t:ok(line:find("3 line(s), whole", 1, true) and line:find("Increased Herbalism +2", 1, true) and line:find("not at first", 1, true),
                "the diagnostics say what was read and that it came late: " .. line)
            told = nil
            for _ = 1, G.TIP_AGAIN + 2 do now = tip("Gloves", "Hands", tostring(math.random())); G.TipAgain(GLOVES) end
            t:ok(s.again == G.TIP_AGAIN, "never read again without end")
            G.TipForget(GLOVES)
        end)
    end)
    t:ok(G.TipLine("x", "r", nil):find("wasn't read", 1, true) ~= nil, "one never read says so")
    local ok, lines = pcall(G.TipReport)
    t:ok(ok and type(lines) == "table" and lines[1]:find("item tooltips read", 1, true) ~= nil, "the report builds: " .. tostring(ok and lines[1] or lines))
end)

ns:Register("test", "bags: gloves with +2 Herbalism in a gear set show Herbalism, read from their own link", function(t)
    local G, With = ns.gear, ns.tests.With
    local asked
    With(G, "TooltipLines", function(_, link) asked = link; return tip("Gloves", "Hands", "Equip: Increased Herbalism +2."), true end, function()
        With(ns.api, "Skill", function() return 200, 225, true end, function()
            local def = ns:Get("disposition", "professionGear")
            local v = def.check({ id = 7349, link = GLOVES, name = "Herbalist's Gloves", gear = { canUse = true } })
            t:eq(asked, GLOVES, "the tooltip of the gloves themselves, not of their item number")
            t:ok(v and v.action == "keep" and v.icon == ns.bagPurpose.PROF_ICON.Herbalism, "kept for Herbalism")
            local p = ns.keepCorner.Pick({ action = "keep", whys = { { rule = "inSet", reason = "in your Restoration set" },
                { rule = "professionGear", reason = v and v.reason or "", icon = v and v.icon } } }, { { name = "Restoration", icon = "SET" } }, tostring)
            t:ok(p and p.kind == "tool" and p.icons[1] == ns.bagPurpose.PROF_ICON.Herbalism, "in a set too: the Herbalism picture, not the set's")
        end)
    end)
end)
