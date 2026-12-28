-- Self-tests for 26.52.124: an item's tooltip says what it changes for each spec, a green plus, a red minus or a yellow
-- 0 (ns.ChangeText, Gear/SpecBadge.lua; G.TipHead, Gear/Score.lua), never in a spec's colour.
local _, ns = ...
local with = ns.tests.With
local G, IT = ns.gear, ns.itemTip
local GOOD, BAD, EVEN = "|cff" .. ns.theme.good.hex, "|cff" .. ns.theme.bad.hex, "|cff" .. ns.theme.even.hex

ns:Register("test", "gear tooltip: a change is a green plus, a red minus or a yellow 0, as its arrow says", function(t)
    t:eq(ns.ChangeText(7.2), GOOD .. "+7|r", "better: green plus")
    t:eq(ns.ChangeText(-3.4), BAD .. "-3|r", "worse: red minus")
    t:eq(ns.ChangeText(0), EVEN .. "0|r", "the same: yellow 0")
    t:eq(ns.ChangeText(4.21, 1), GOOD .. "+4.2|r", "with a decimal")
    -- Just under, on and over the step: the words, the colour and the badge's arrow agree.
    for _, d in ipairs({ -1.5, -0.51, -0.5, -0.49, -0.1, 0, 0.1, 0.49, 0.5, 0.51, 1.5 }) do
        local trend, text = ns.SpecTrend(d), ns.ChangeText(d)
        local n = text:match("|cff%x%x%x%x%x%x([%+%-]?%d+)|r")
        t:ok((trend == "up" and n:find("^%+[1-9]")) or (trend == "down" and n:find("^%-[1-9]")) or (trend == "same" and n == "0"),
            d .. ": " .. trend .. " reads " .. tostring(n))
    end
    t:eq(ns.keepSets.MIN_DIFF, ns.UPGRADE_STEP, "what's kept goes by the same step")
end)

-- A tooltip for one item: worn, set: { [role] = the score of what it's held against } (nil: an empty slot).
local function tip(item, on)
    local rec = IT.Recorder({})
    with(G, "Describe", function(_, l) return { link = l, equipLoc = "INVTYPE_WAIST", slots = { 6 }, stats = {}, minLevel = 1, classID = 4, subclassID = 0 } end, function()
        with(G, "CanUse", function() return true end, function() with(G, "Score", function() return item.scores, {} end, function()
            with(G, "RoleDiff", function(_, _, role) local a = item.against[role] return item.scores[role] - (a and a[1] or 0), a and a[2] end, function()
                with(G, "WornLink", function(slot) return slot == 6 and on or nil end, function()
                    with(G.sets, "Has", function(_, role) return item.sets ~= nil and item.sets[role] == true end, function()
                        with(G.sets, "SetFor", function(_, role) return item.sets and item.sets[role] and "Bear" or nil end, function()
                            with(G.sets, "RolesContaining", function() return {} end, function()
                                with(G, "BeatsWorn", function() return true end, function() G.AddToTooltip(rec, "item:1") end)
                            end)
                        end)
                    end)
                end)
            end)
        end) end)
    end)
    return rec.lines
end
local function find(lines, words) for i, l in ipairs(lines) do if l.text:find(words, 1, true) then return l.text, i end end end

ns:Register("test", "gear tooltip: the change per spec first, the whole score with Ctrl, no number in a spec's colour", function(t)
    local d = ns:ClassData()
    if not (d and d.specs and d.specs.dps) then return end
    local was = ns.db.gear.enabled
    ns.db.gear.enabled = true
    local ok, err = pcall(function()
        local belt = { scores = { dps = 12, heal = 5, tank = 8 }, sets = { tank = true },
            against = { dps = { 5, "[Old Belt]" }, heal = { 8, "[Old Belt]" }, tank = { 8, "[Bear Belt]" } } }
        local lines = tip(belt)
        t:ok(lines[1].text:find("^vs your gear") and lines[1].text:find(GOOD .. "+7|r", 1, true), "the change comes first: " .. lines[1].text)
        if d.specs.heal then t:ok(lines[1].text:find(BAD .. "-3|r", 1, true), "worse for another spec: red") end
        if d.specs.tank then
            t:ok(lines[1].text:find(EVEN .. "0|r", 1, true), "the same as the set's piece: yellow")
            t:ok(find(lines, "vs Bear set [Bear Belt]") ~= nil, "a spec with a set is held against the set's piece")
        end
        t:ok(find(lines, "vs [Old Belt]") ~= nil, "one without, against what you wear")
        t:ok((find(lines, "Its score") or ""):find("|cffffffff12|r", 1, true) ~= nil, "the whole score is there, in white")
        local short = IT.GearBrief(lines)
        t:eq(#short, 2, "short: the change and what to do")
        for _, i in ipairs(short) do t:ok(not lines[i].text:find("Its score", 1, true) and not lines[i].text:find("^%s*vs %["), "the rest is under Ctrl") end
        -- Nothing in that slot: all of it is gain.
        lines = tip({ scores = { dps = 9, heal = 0, tank = 0 }, against = {} })
        t:ok(lines[1].text:find(GOOD .. "+9|r", 1, true) ~= nil, "an empty slot: the whole score, a green plus")
        t:ok(find(lines, "an empty slot") ~= nil, "and it says so")
        -- One you have on.
        lines = tip(belt, "item:1")
        t:ok(lines[1].text:find("^Score") and lines[1].text:find("|cffffffff12|r", 1, true) ~= nil, "worn: its score, in white: " .. lines[1].text)
        t:ok(not lines[1].text:find("+", 1, true), "and no change")
        local _, at = find(lines, "You're wearing this")
        t:ok(at ~= nil, "it says you have it on")
        local seen = false
        for _, i in ipairs(IT.GearBrief(lines)) do if i == at then seen = true end end
        t:ok(seen, "without Ctrl too")
        -- No number wears a spec's colour, in any of them.
        for _, ls in ipairs({ lines, tip(belt), tip({ scores = { dps = 1, heal = 9, tank = 3 }, against = {} }) }) do
            for _, l in ipairs(ls) do
                for _, hex in pairs(ns.ROLE_COLOR) do t:ok(not l.text:find("|cff" .. hex .. "[%+%-]?%d"), "no spec's colour on a number: " .. l.text) end
            end
        end
    end)
    ns.db.gear.enabled = was
    t:ok(ok, "ran" .. (ok and "" or (": " .. tostring(err))))
    local brief = IT.GearBrief({ { text = "vs your gear" }, { text = "  vs [Keeper's Belt]: 0" }, { text = "  |cffffd200Keep|r: better for Bear" } })
    t:ok(#brief == 2 and brief[2] == 3, "a Keeper's Belt isn't a \"Keep\"")
end)
