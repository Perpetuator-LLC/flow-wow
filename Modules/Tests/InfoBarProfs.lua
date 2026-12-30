-- Self-tests for the professions on Flow Top Bar (Modules/InfoBarProfs.lua). The game's skills, its windows and what you
-- wear are stood in for by Flow's own functions; the bar's saved choices are put back by the bar's sandbox.

local _, ns = ...

local with = ns.tests.With

-- As the game's slots gave them on 30 Dec, a crafting one put in: one at its cap, one as high as it goes with gear on.
local function mine()
    return { { name = "Herbalism", rank = 221, max = 300, primary = true, line = 182, mod = 0 }, { name = "Skinning", rank = 300, max = 300, primary = true, line = 393, mod = 10 },
        { name = "First Aid", rank = 225, max = 225, line = 129, mod = 0 }, { name = "Fishing", rank = 123, max = 150, line = 356, mod = 8 },
        { name = "Cooking", rank = 140, max = 225, line = 185 } }
end
-- fn(d, st): the bar up with only the professions on it. st.list: what the game says (change it, then fire an event);
-- st.game: what was asked of the game; st.opens: does it open a window; st.open: the profession whose window is open.
local function bar(fn)
    local PB, IB, prof = ns.profBar, ns.infoBar, ns.db.prof
    local kept, last, behind = prof.barOff, PB.last, PB.behind
    prof.barOff, PB.last, PB.behind = nil, nil, nil
    local st = { list = mine(), game = {}, opens = true, worn = {} }
    local ok, err = pcall(ns.tests.BarSandbox, function(d, calls)
        with(ns.api, "ProfessionSlots", function() return st.list end, function()
        with(PB, "Worn", function() return st.worn end, function()
        with(PB, "Next", function() return st.next end, function()
        with(ns.fishSkill, "On", function() return { parts = st.fish or {} } end, function()
        with(ns.nav, "CtrlHeld", function() return st.ctrl == true end, function()
        with(PB, "IsOpen", function(p) return st.open == p end, function()
        with(PB, "Game", function(what, line)
            st.game[#st.game + 1] = what .. (line and (" " .. line) or "")
            if what == "close" then st.open = nil return true end
            for _, p in ipairs(st.list) do if p.line == line and st.opens then st.open = p.name end end
            return st.opens
        end, function()
            d.infoBar, d.infoBarMetrics = true, "professions"
            IB.Refresh()
            fn(d, st, calls)
        end) end) end) end) end) end) end)
    end)
    pcall(ns.menu.Close, ns.menu)
    prof.barOff, PB.last, PB.behind = kept, last, behind
    pcall(IB.Refresh)
    if not ok then error(err, 0) end
end
local function tiles()
    local out = {}
    for _, b in ipairs(ns.infoBar.Buttons()) do if b.id == "professions" and b:IsShown() then out[#out + 1] = b end end
    return out
end
local function names()
    local out = {}
    for i, b in ipairs(tiles()) do out[i] = b.part end
    return table.concat(out, ", ")
end
local function tile(name) for _, b in ipairs(tiles()) do if b.part == name then return b end end end
local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function fire(ev) ns.infoBar.Frame():GetScript("OnEvent")(ns.infoBar.Frame(), ev, "player") end
local function has(lines, words) return table.concat(lines, "\n"):find(words, 1, true) ~= nil end

ns:Register("test", "bar professions: the main ones first, then First Aid, Cooking and Fishing; plain numbers only", function(t)
    local PB = ns.profBar
    local list = PB.Sort(mine())
    local order = {}
    for i, p in ipairs(list) do order[i] = p.name end
    t:eq(table.concat(order, ", "), "Herbalism, Skinning, First Aid, Cooking, Fishing", "the order")
    t:eq(PB.Find(list, "Fishing").mod, 8, "the game's own number for the bonus")
    t:ok(PB.Find(list, "Herbalism").mod == nil and PB.Find(list, "Cooking").mod == nil, "0, or none given: no bonus")
    local odd = PB.Sort({ { name = "Swords", rank = 100, max = 200, other = true }, { name = "Mining", rank = 0, max = 0, unsure = true } })
    t:ok(#odd == 1 and odd[1].unsure and odd[1].rank == nil, "a weapon isn't one; a level the game doesn't say isn't 0")
    t:eq((PB.Words(odd[1])), nil, "and has no words, so the bar says n/a")
    t:eq(#PB.Sort({}), 0, "none: nothing")
end)

ns:Register("test", "bar professions: the level says whether it can rise, its bonus stands beside it", function(t)
    local PB, T = ns.profBar, ns.theme
    local function p(rank, max, mod) return { name = "Fishing", rank = rank, max = max, mod = mod } end
    local s, a = PB.Words(p(187, 225, 8))
    t:ok(s == "187" and plain(a) == "+8" and a:find(T.good.hex, 1, true), "187 +8, the bonus green")
    s, a = PB.Words(p(187, 225))
    t:ok(s == "187" and a == nil, "no bonus: the level alone")
    s = PB.Words(p(150, 150))
    t:ok(plain(s) == "150" and s:find(T.arrow.hex, 1, true), "at the cap of its rank: Flow's orange")
    s, a = PB.Words(p(300, 300, 5))
    t:ok(plain(s) == "300" and s:find(T.muted.hex, 1, true) and plain(a) == "+5", "as high as it goes: quiet, its bonus still there")
    t:eq(plain(select(2, PB.Words(p(100, 150, -5)))), "-5", "one that takes away says so")
    t:eq(PB.State(p(149, 150)), "open", "a point under the cap: nothing to train yet")
end)

ns:Register("test", "bar professions: the tooltip's lines: what gives it, the next rank, the rest under Ctrl", function(t)
    local PB = ns.profBar
    local fish = { name = "Fishing", rank = 123, max = 150, mod = 33 }
    local gives = { { name = "Well Fed", amount = 8, left = 600 }, { name = "Fishing Pole", amount = 5 }, { name = "Lucky Hat", amount = 15 } }
    t:eq(PB.Detail(fish), "123 of 150, +33 on you now", "the level, its cap, the bonus")
    local l = PB.Lines(fish, { gives = gives, next = "Expert Fishing asks for level 20." })
    t:eq(l[1], "From: Well Fed +8, Fishing Pole +5 and 1 more", "two of them")
    t:ok(l[2] == "Ctrl: more" and #l == 2, "and that there's more")
    l = PB.Lines(fish, { gives = gives, next = "Expert Fishing asks for level 20.", ctrl = true })
    t:eq(l[1], "From: Well Fed +8 (10 min left), Fishing Pole +5, Lucky Hat +15", "Ctrl: all, with the time left")
    t:ok(has(l, "+5 from something Flow can't name") and has(l, "Next rank: Expert Fishing asks for level 20."), "what isn't accounted for, and the next rank")
    l = PB.Lines({ name = "Cooking", rank = 150, max = 150 }, { next = "Buy the book, Orgrimmar." })
    t:ok(l[1] == "At its cap: train the next rank." and l[2] == "Buy the book, Orgrimmar.", "at the cap: said without Ctrl, and where")
    l = PB.Lines({ name = "Cooking", rank = 300, max = 300 }, {})
    t:eq(table.concat(l, "|"), "As high as it goes.", "at the top: only that")
    t:ok(has(PB.Lines({ name = "Fishing", rank = 9, max = 75 }, { gives = { gives[1] }, ctrl = true }), "The game itself counts +0"), "Flow reads one the game doesn't count: said")
end)

ns:Register("test", "bar professions: what gear raises a profession is read from its words", function(t)
    local PB = ns.profBar
    t:eq(PB.Raises("Equip: Increased Herbalism +2.", "Herbalism"), 2, "gloves")
    t:eq(PB.Raises("Enchanted: Skinning +5", "Skinning"), 5, "an enchant")
    t:eq(PB.Raises("Equip: Increased First Aid +3.", "First Aid"), 3, "a name of two words")
    t:eq(PB.Raises("Equip: Increased Fishing +20.", "Fishing"), 20, "a pole")
    t:eq(PB.Raises("Equip: Increased Fishing +20.", "Mining"), nil, "another profession's")
    t:eq(PB.Raises("Requires Skinning (100)", "Skinning"), nil, "what it asks for isn't what it gives")
    t:eq(PB.Raises(nil, "Mining"), nil, "nothing hidden trips it")
    local g = PB.Gives("Skinning", { { name = "Knife", lines = { "Knife", "Equip: Increased Skinning +10." } }, { name = "Hat", lines = { "Hat", "+4 Stamina" } } })
    t:ok(#g == 1 and g[1].name == "Knife" and g[1].amount == 10, "only what raises it, by name")
end)

ns:Register("test", "bar professions: how the next rank is learned: the skill plan's own step, and where", function(t)
    local PB, SP = ns.profBar, ns.skillPlan
    local p = { name = "Herbalism", rank = 225, max = 225 }
    local tier = { name = "Artisan", ready = false, skill = 200, level = 999 }
    with(SP, "Tier", function() return tier end, function()
        t:eq(PB.Next(p), "Artisan Herbalism asks for level 999.", "too low a level: what it asks for")
        tier = { name = "Artisan", ready = true, skill = 200, level = 1 }
        with(SP, "TierGoal", function() return { text = "Train Artisan Herbalism (Someone)", anywhere = true, cost = 50000 } end, function()
            t:eq(PB.Next(p), "Train Artisan Herbalism (Someone), " .. ns.Money(50000) .. ".", "its step's words and price")
        end)
        with(SP, "TierGoal", function() return nil end, function() t:ok(PB.Next(p):find("a quest you've taken", 1, true), "its quest is in your log") end)
        tier = nil
        t:eq(PB.Next(p), nil, "no higher rank: nothing")
    end)
    local function world(pt) return pt.cont, pt.x, pt.y end
    local pts = { { map = 1, cont = 1, x = 0, y = 500 }, { map = 2, cont = 1, x = 0, y = 40 }, { map = 3, cont = 0, x = 0, y = 1 } }
    t:eq(PB.Where(pts, { cont = 1, wx = 0, wy = 0 }, world, function(m) return "Zone " .. m end), ", Zone 2, 40 yd", "the nearest")
    t:eq(PB.Where({ pts[3] }, { cont = 1, wx = 0, wy = 0 }, world, function(m) return "Zone " .. m end), ", Zone 3", "over the sea: the zone alone")
    t:eq(PB.Where({}, nil, world, function() end), "", "not known: nothing made up")
end)

ns:Register("test", "bar professions: one item, a tile each; they follow a skill-up, your gear and your buffs", function(t)
    local IB = ns.infoBar
    t:eq(IB.Id("profs"), "professions", "its other names")
    bar(function(_, st)
        t:eq(names(), "Herbalism, Skinning, First Aid, Cooking, Fishing", "a tile each")
        t:eq(plain(tile("Fishing").text:GetText()) .. " " .. plain(tile("Fishing").aside:GetText()), "123 +8", "the level and the bonus")
        t:ok(not tile("Herbalism").aside:IsShown(), "no bonus: nothing beside it")
        t:ok(not IB.Ticking(), "no timer")
        st.list[4].mod = 0; fire("PLAYER_EQUIPMENT_CHANGED")
        t:ok(not tile("Fishing").aside:IsShown(), "the pole off: its bonus goes")
        st.list[4].mod = 25; fire("UNIT_AURA")
        t:eq(plain(tile("Fishing").aside:GetText()), "+25", "a buff: there")
        st.list[1].rank = 222; fire("SKILL_LINES_CHANGED")
        t:eq(plain(tile("Herbalism").text:GetText()), "222", "a skill-up")
        table.remove(st.list, 2); fire("SKILL_LINES_CHANGED")
        t:eq(names(), "Herbalism, First Aid, Cooking, Fishing", "one unlearned goes")
        for i = #st.list, 1, -1 do st.list[i] = nil end
        with(ns.api, "Professions", function() return {} end, function()
            fire("SKILL_LINES_CHANGED")
            t:eq(names(), "", "a character with none: nothing on the bar")
        end)
    end)
end)

ns:Register("test", "bar professions: tiles that don't fit are left out, as any item of the bar", function(t)
    local IB = ns.infoBar
    local list = IB.Tiles({ "professions" }, { professions = ns.profBar.Sort(mine()) }, nil, {})
    local specs = {}
    for i, x in ipairs(list) do specs[i] = { w = 50, side = x.side } end
    local spots = IB.Layout(specs, 200)
    t:ok(spots[1] and spots[#specs] == false, "the first stay, the last goes")
    local says = IB.SaysAll(list).professions
    t:ok(not IB.TextsChanged({ professions = says }, list, { "professions" }), "the same: the bar isn't laid out again")
    t:ok(IB.TextsChanged({ professions = says }, {}, { "professions" }), "all gone: it is")
end)

for _, name in ipairs(ns.api.PROFESSION_NAMES) do
    ns:Register("test", "click: " .. name .. " on Flow Top Bar opens its own window, and closes it", function(t)
        bar(function(_, st)
            st.list = { { name = name, rank = 50, max = 75, line = 777 }, { name = name == "Fishing" and "Cooking" or "Fishing", rank = 9, max = 75, line = 888 } }
            fire("SKILL_LINES_CHANGED")
            local b = tile(name)
            t:ok(b ~= nil, "it has a tile")
            if not b then return end
            local click = b:GetScript("OnClick")
            with(ns.profBar, "Click", function(p) st.clicked = p end, function() click(b, "LeftButton") end)
            t:eq(st.clicked, name, "the click is that profession's")
            t:eq(ns.profBar.Click(name, false), "opened", "it opens")
            t:eq(st.open, name, "that one's window")
            t:eq(ns.profBar.Click(name, false), "closed", "again: it closes")
            t:eq(table.concat(st.game, ", "), "open 777, close", "by the game's own number for it, and only that")
            local opened
            with(ns.infoBar, "OpenItemMenu", function(id) opened = id end, function() click(b, "RightButton") end)
            t:ok(opened == "professions" and #st.game == 2, "a right-click: the item's options")
        end)
    end)
end

ns:Register("test", "click: a profession the game won't open goes to Flow Professions; none opens in a fight", function(t)
    local PB, P = ns.profBar, ns.professions
    bar(function(_, st, calls)
        local shown, opens = false, 0
        local own = { IsShown = function() return shown end, Hide = function() shown = false end }
        st.opens = false
        with(P, "_Frame", function() return own end, function() with(P, "Open", function() shown, opens = true, opens + 1 end, function()
            t:eq(PB.Click("Herbalism", false), "flow", "Flow Professions instead")
            t:ok(shown and PB.last.did == "flow", "it's up, and the diagnostics know")
            t:eq(PB.Click("Herbalism", false), "closed", "again: it closes")
            t:ok(not shown and opens == 1, "closed, not opened a second time")
            local n = #st.game
            t:eq(PB.Click("Herbalism", true), "fight", "not in a fight")
            t:ok(#st.game == n and not shown and calls.said[#calls.said]:find("in a fight", 1, true), "nothing is touched, and it says so")
        end) end)
        st.opens = true
        PB.Click("Skinning", false)
        t:eq(PB.Click("Fishing", false), "opened", "another one's window is open: this one's instead")
        t:eq(st.open, "Fishing", "and it's this one's")
    end)
end)

ns:Register("test", "click: the professions' options: one can be left out, for this character; the last stays", function(t)
    local IB, PB = ns.infoBar, ns.profBar
    local function row(name) for _, r in ipairs(IB.ItemRows("professions")) do if r.kind == "prof" and r.prof == name then return r end end end
    bar(function(_, st)
        local r = row("Fishing")
        t:ok(r and r.checked, "a tick for each you have")
        t:eq(row("Mining"), nil, "none for one you haven't")
        if not r then return end
        r.func(); r:refresh()
        t:ok(not r.checked and names() == "Herbalism, Skinning, First Aid, Cooking", "unticked: off the bar")
        r.func()
        t:ok(names():find("Fishing", 1, true) and ns.db.prof.barOff == nil, "ticked: back, and nothing kept")
        st.list = { mine()[4] }
        fire("SKILL_LINES_CHANGED")
        t:eq(PB.SetShown("Fishing", false), false, "the only one: it stays")
        t:eq(names(), "Fishing", "on the bar")
        ns.db.prof.barOff = { Fishing = true }
        IB.Refresh()
        t:eq(names(), "Fishing", "all left out (one unlearned since): shown anyway")
    end)
end)

ns:Register("test", "bar professions: pointing at one: its name, level, what gives it and what a click does", function(t)
    local IB, PB = ns.infoBar, ns.profBar
    bar(function(_, st)
        st.fish = { { name = "Well Fed", amount = 8, left = 60 } }
        local c = { part = "Fishing" }
        PB.Hover(c)
        local tip = IB.ItemTip("professions", PB.Read(), c)
        t:ok(tip[1] == "Fishing" and tip[2] == "123 of 150, +8 on you now" and tip[3] == "From: Well Fed +8", "Fishing: " .. table.concat(tip, " | "))
        t:ok(tip[#tip]:find("Click: open this profession", 1, true), "the click last")
        st.worn = { { name = "Knife", lines = { "Equip: Increased Skinning +10." } } }
        c.part = "Skinning"; PB.Hover(c)
        t:ok(has(IB.ItemTip("professions", PB.Read(), c), "From: Knife +10"), "what you wear, by name")
        st.next = "Buy the book."; c.part = "First Aid"; PB.Hover(c)
        t:ok(has(IB.ItemTip("professions", PB.Read(), c), "Buy the book."), "at the cap: how the next rank is learned")
        local n = PB.behind or 0
        st.list[4].mod = 12
        PB.Hover({ part = "Fishing" })
        t:ok((PB.behind or 0) == n + 1 and plain(tile("Fishing").aside:GetText()) == "+12", "no event told: read again when pointed at, and counted")
        local b = tile("Fishing")
        t:runs("pointing at the tile", b:GetScript("OnEnter"), b)
        t:runs("and away", b:GetScript("OnLeave"), b)
    end)
end)

ns:Register("test", "bar professions: the diagnostics say what each reads", function(t)
    bar(function(_, st)
        st.fish = { { name = "Well Fed", amount = 8, left = 60 } }
        local l = table.concat(ns.profBar.Diag(), "\n")
        t:ok(l:find("Fishing: 123 of 150, the game's modifier 8, read by Flow Well Fed +8", 1, true), "the level, the cap, the game's number and Flow's")
        t:ok(l:find("Herbalism: 221 of 300, the game's modifier none, read by Flow nothing", 1, true), "none is said as none")
        t:ok(l:find("none opened from the bar", 1, true), "nothing opened yet")
        ns.profBar.Click("Cooking", false)
        t:ok(has(ns.profBar.Diag(), "last opened from the bar: Cooking (line 185): opened"), "what a click did")
        t:ok(has(ns.infoBar.Lines(), "professions: on the bar true"), "in the top bar's section")
    end)
end)
