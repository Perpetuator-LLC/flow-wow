-- Self-tests for tooltips that fit (Modules/TipRows.lua, 26.53.2) and what a mob drops on its tooltip (Quests/DropTip.lua).
-- "this tooltip is too much": a Bloodscalp Axe Thrower's had a line for each of fifteen pages of one book.
-- Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local DT, TR = ns.dropTip, ns.tipRows

-- The picture's mob: its pages, their chapters and chances.
local MOB, NPC = "Bloodscalp Axe Thrower", 694
local PAGES = { { 1, "I", 0.9 }, { 4, "I", 1.0 }, { 6, "I", 1.0 }, { 8, "I", 1.0 }, { 10, "II", 1.0 }, { 11, "II", 0.9 }, { 14, "II", 0.9 }, { 16, "II", 0.9 },
    { 18, "III", 0.9 }, { 20, "III", 0.9 }, { 21, "III", 0.9 }, { 24, "III", 1.0 }, { 25, "IV", 1.0 }, { 26, "IV", 0.9 }, { 27, "IV", 0.9 } }
local names, rates = {}, {}
local function step(key, item, name, title, rate, more)
    names[item], rates[item] = name, rate
    local g = { key = key, item = item, target = name, title = title, npcs = { MOB, "Bloodscalp Warrior" }, text = title .. ": Get " .. name }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function pages()
    local out = {}
    for i, p in ipairs(PAGES) do
        out[i] = step("99" .. #p[2] .. ":" .. i, 990100 + p[1], "Green Hills of Stranglethorn - Page " .. p[1], "Chapter " .. p[2], p[3])
    end
    return out
end
local function rate(item) return rates[item] end
local function name(item) return names[item] end
local function rows(steps, full, o) return (DT.Rows(DT.StepsFor(steps, MOB), rate, NPC, full, nil, name, nil, o)) end

ns:Register("test", "tip rows: a list that's too long is cut, what's first keeps the room", function(t)
    local many = {}
    for i = 1, 20 do many[i] = "row " .. i end
    local cut, left = TR.Cut(many, 15)
    t:ok(#cut == 15 and cut[14] == "row 14" and cut[15] == "and 6 more" and left == 6, "15 lines, the last says how many more")
    t:eq(#TR.Cut({ "a", "b" }, 15), 2, "a short one stays")
    t:eq(#TR.Cut(nil, 15), 0, "none")
    t:eq(TR.Cut(many, 15, "%d left", function(s) return { s } end)[15][1], "6 left", "a caller's own rows and words")
    t:eq(table.concat(TR.Short({ "a", "b" }), "|"), "a|b|Hold Ctrl for details", "two and the hint")
    t:eq(table.concat(TR.Short({ "a", "b", "c", "d", "e", "f" }), "|"), "a|b|and 4 more. Hold Ctrl for details", "six: still three lines")
    t:eq(#TR.Short({}), 0, "nothing: no hint either")
    -- Every size fits, and what's left out is counted.
    for n = 0, 20 do
        for under = 0, 20, 4 do
            for _, gap in ipairs({ false, " " }) do
                local blocks, lines = {}, {}
                for i = 1, under do lines[i] = "  under " .. i end
                for i = 1, n do blocks[i] = { head = "head " .. i, lines = lines } end
                local out, out2 = TR.Blocks(blocks, 15, gap or nil)
                local heads = 0
                for _, r in ipairs(out) do if r:find("^head") then heads = heads + 1 end end
                if #out > 15 or heads + out2 ~= n or heads < math.min(n, 4) or (out2 > 0 and out[#out] ~= TR.More(out2)) then
                    t:ok(false, string.format("%d things with %d lines each: %d lines, %d named, %d left out", n, under, #out, heads, out2))
                    return
                end
            end
        end
    end
    t:ok(true, "any number of things fits in 15 lines, the first four always named")
end)

ns:Register("test", "drop tip: fifteen pages of one book are one line, with Ctrl which pages", function(t)
    local l = rows(pages(), false)
    t:eq(table.concat(l, "|"), "Flow: Green Hills pages: 15 you need, about 1 in 8 kills drops one|Hold Ctrl for details", "the picture's mob, in two lines")
    l = rows(pages(), true)
    t:eq(l[2], "  Pages 1, 4, 6, 8, 10, 11, 14, 16, 18, 20, 21, 24, 25, 26, 27: about 1% each", "Ctrl: which pages, how often")
    t:eq(l[3], "  For Chapter I, Chapter II, Chapter III, Chapter IV", "and which quests")
    t:eq(#l, 3, "nothing more when the route wants none of them next")
    local droppers = {}
    for i = 1, 12 do droppers[i] = { name = "Troll " .. i, min = 30 + i, max = 30 + i, rate = 1 } end
    local steps = pages()
    steps[6].droppers = droppers
    l = rows(steps, true, { next = { [steps[6].key] = true } })
    t:eq(l[4], "  Green Hills of Stranglethorn - Page 11, your next step:", "the page the next step wants, by name")
    t:ok(l[5] and l[5]:find("Dropped by", 1, true) and #l <= TR.LONG, "with who drops it, " .. #l .. " lines in all")
end)

ns:Register("test", "drop tip: one thing keeps its line, two quests are two, more than fit are counted", function(t)
    local one = step("5:1", 990201, "Bloodscalp Tusk", "Trollbane", 35, { text = "Trollbane: 3 -> 25 Bloodscalp Tusk" })
    t:eq(table.concat(rows({ one }), "|"), "Flow: Bloodscalp Tusk (Trollbane, 3 -> 25): 35% from it|Hold Ctrl for details", "one thing: as before")
    t:ok(table.concat(rows({ one }, true), "|"):find("Also from: " .. MOB, 1, true), "and its details with Ctrl")
    local two = step("6:1", 990202, "Shrunken Head", "Headhunting", 12)
    local l = rows({ two, one })
    t:ok(#l == 3 and l[1]:find("Bloodscalp Tusk", 1, true) and l[2]:find("Shrunken Head (Headhunting): 12% from it", 1, true), "two quests: the best chance first")
    l = rows({ two, one }, false, { next = { ["6:1"] = true } })
    t:ok(l[1]:find("Shrunken Head", 1, true), "what the route wants next goes before it")
    local same = step("5:2", 990203, "Troll Necklace", "Trollbane", 20)
    l = rows({ one, same })
    t:eq(l[1], "Flow: Trollbane: 2 things you need, about 1 in 2 kills drops one", "one quest's two things: one line")
    l = rows({ one, same }, true)
    t:ok(l[2] == "  Bloodscalp Tusk (3 -> 25): 35%" and l[3] == "  Troll Necklace: 20%", "Ctrl: each with its chance")
    local line = rows({ one, two }, false, { chain = function() return 5 end })
    t:ok(#line == 2 and line[1]:find("Headhunting and 1 more quest: 2 things you need", 1, true), "two quests of one line: one too (" .. line[1] .. ")")
    -- More than fit.
    local many = pages()
    for i = 1, 5 do many[#many + 1] = step(i + 20 .. ":1", 990210 + i, "Thing" .. string.char(64 + i), "Quest " .. string.char(64 + i), 20 + i) end
    l = rows(many)
    t:ok(#l == TR.SHORT and l[1]:find("ThingE", 1, true) and l[#l] == "and 4 more. Hold Ctrl for details", "six things: three lines (" .. table.concat(l, " / ") .. ")")
    for i = 6, 26 do many[#many + 1] = step(i + 20 .. ":1", 990210 + i, "Thing" .. string.char(64 + i), "Quest " .. string.char(64 + i), i) end
    l = rows(many, true)
    t:ok(#l == TR.LONG and l[#l]:find("^and %d+ more$"), "Ctrl: 15 lines at most (" .. #l .. ", " .. tostring(l[#l]) .. ")")
end)

ns:Register("test", "drop tip: what names share, and the chance of any of them", function(t)
    local function fam(n) local a, b = DT.Family(n); return tostring(a) .. "|" .. tostring(b) end
    t:eq(fam("Green Hills of Stranglethorn - Page 14"), "Green Hills of Stranglethorn - Page #|14", "a number")
    t:eq(fam("Tower Key (Left Half)"), "Tower Key|Left Half", "an ending in brackets")
    t:eq(fam("Torn Map - North"), "Torn Map|North", "an ending after a dash")
    t:eq(fam("Tablet of Will IV"), "Tablet of Will|IV", "a Roman number")
    t:eq(fam("Bloodscalp Tusk"), "nil|nil", "neither")
    t:eq((DT.FamilyName("Relic Fragment #")), "Relic Fragments", "its short name")
    t:eq((DT.FamilyName("Page # of the Tome")), "Page of the Tome", "a number in the middle")
    t:near(DT.AnyOf({ 50, 50 }), 75, 0.01, "two halves: three in four")
    local r, some = DT.AnyOf({ 10, false })
    t:ok(math.abs(r - 10) < 0.01 and some, "one not known: at least the other's")
    t:eq(DT.AnyOf({ false }), nil, "none known")
    t:eq(DT.Odds(nil), "chance not known", "and it says so")
    t:eq(DT.Odds(75), "about 75% of kills drop one", "likely")
    t:eq(DT.Odds(100), "every kill drops one", "always")
    t:eq(DT.Odds(10, true), "at least 1 in 10 kills drops one", "some not known")
end)

ns:Register("test", "drop tip: what you have enough of isn't listed, wherever it lies", function(t)
    t:ok(not DT.Enough({ left = 5 }, { bank = 4 }, 5, 10), "4 of 5 in the bank: not yet")
    t:ok(DT.Enough({ left = 5 }, { bank = 2, mail = 2, coming = 1 }, 5, 10), "bank, mail and a purchase on its way: enough")
    t:ok(DT.Enough({ left = 5 }, { bags = 10 }, 5, 10), "in your bags before the route noticed")
    t:ok(DT.Enough({ left = 1 }, { mail = 1 }), "a step that says no count")
    t:ok(not DT.Enough({ left = 2 }, { bags = 3 }), "nor how many you had: your bags alone don't say")
    t:ok(DT.Enough({}, { bags = 1 }), "a thing it needs first: one is enough")
    t:ok(not DT.Enough({ helping = "Bob" }, { bags = 9, bank = 9 }), "a friend's quest: yours don't count")
    local steps = pages()
    local l = rows(steps, true, { enough = function(g) return g.item ~= steps[2].item and g.item ~= steps[3].item end })
    t:ok(l[1]:find("Green Hills pages: 2 you need, about 1 in 50 kills drops one", 1, true) and l[2]:find("Pages 4, 6: about 1% each", 1, true), "two pages left (" .. l[1] .. ")")
    t:eq(#rows(steps, true, { enough = function() return true end }), 0, "all of them: no line")
end)

ns:Register("test", "drop tip: the mob's whole tooltip, a rare quest drop only with Ctrl", function(t)
    local QM = ns.questMarks
    local starts = QM._dropStarts
    local key = MOB:lower()
    local before = starts[key]
    starts[key] = { { item = "Pendant of Myzrael", quest = "Crystal in the Mountains", worth = false, words = "a rare drop from 287 kinds of mob in 15 zones" } }
    local steps = pages()
    local short, long
    local ok, err = pcall(with, ns.db.quests, "enabled", true, function()
        local groups = DT.Groups(DT.StepsFor(steps, MOB), { name = name, rate = rate })
        local function tip(full)
            local blocks = DT.Blocks(groups, full)
            for _, b in ipairs(QM.TipBlocks(MOB, full)) do blocks[#blocks + 1] = b end
            return DT.Lay(blocks, full)
        end
        short, long = tip(false), tip(true)
    end)
    -- The same from your route's steps, with everything Flow asks of them.
    local routed, enough, chain
    local okR, errR = pcall(with, ns.nav, "Goals", function() return steps end, function()
        enough, chain = DT._enough(steps[1]), DT._chain(steps[1])
        routed = DT.RowsFor(MOB, NPC, false)
        t:runs("with Ctrl it's worked out too", DT.RowsFor, MOB, NPC, true)
    end)
    starts[key] = before
    t:ok(okR and enough == false and #routed >= 2 and #routed <= TR.SHORT and routed[1]:find("Green Hills pages: 15 you need", 1, true),
        "from the route's own steps: " .. tostring(okR and routed[1] or errR) .. " (enough: " .. tostring(enough) .. ", line: " .. tostring(chain) .. ")")
    t:ok(ok, "it's written: " .. tostring(err))
    if not ok then return end
    t:ok(#short == 2 and short[2] == TR.HINT, "without Ctrl: the pages and the hint")
    local last = long[#long]
    t:ok(#long == 4 and type(last) == "table" and last[1]:find("Can drop Pendant of Myzrael (starts Crystal in the Mountains), rarely: a rare drop", 1, true) == 1, "with Ctrl: the pendant, last")
end)

ns:Register("test", "tip rows: a camp's row, areas over each other and an item's list fit too", function(t)
    local members = {}
    for q = 1, 9 do
        for i = 1, 4 do
            local more = {}
            for k = 1, 40 do more[k] = "- Mob " .. k end
            members[#members + 1] = { key = q .. ":" .. i, title = "Quest " .. q, kind = "kill", target = "Kind " .. i, text = "Kind " .. i .. " 0/5", details = { "a", "b" }, moreMobs = more }
        end
    end
    local function last(l) local r = l[#l]; return r and tostring(r[1] or r.text) end
    for _, more in ipairs({ false, true }) do
        local l = ns.areas.FoldLines(members, more)
        local named = 0
        for _, r in ipairs(l) do if type(r) == "table" and tostring(r[1]):find("^Quest %d$") then named = named + 1 end end
        t:ok(#l <= TR.TALL + 4 and named >= (more and 6 or 9), string.format("nine quests in one camp%s: %d lines, %d named", more and ", Ctrl" or "", #l, named))
    end
    local list = {}
    for i = 1, 20 do list[i] = { goal = { key = "a" .. i, title = "Area " .. i, text = "Area " .. i, kind = "use", details = { "one", "two", "three" } }, role = "later", n = i } end
    local l = ns.areaTip.Lines(list, { more = true })
    t:ok(#l <= TR.TALL and last(l):find("^and %d+ more$"), "twenty areas, Ctrl: " .. #l .. " lines, " .. last(l))
    local lines = {}
    for i = 1, 80 do lines[i] = { text = "line " .. i } end
    local full = ns.itemTip.Layout({ { key = "x", lines = lines } }, true)
    t:ok(#full == TR.TALL + 1 and last(full) == "  and 51 more", "an item's list of 80: " .. #full .. " lines, " .. last(full))
    local many = {}
    for i = 1, 40 do many[i] = { name = "N" .. i } end
    t:eq(#ns.itemSource.ListLines({ droppers = many, vendors = many }), ns.itemSource.LIST_MAX + 2 + ns.itemSource.LIST_ALSO + 2, "who drops it whole, who sells it shorter")
end)
