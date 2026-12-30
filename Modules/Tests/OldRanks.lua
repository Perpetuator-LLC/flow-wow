-- Self-tests for what still casts an old rank (26.53.71): Modules/Rotation/OldRanks.lua, its card (OldRanksCard.lua), and
-- the reading of the game's click bindings (Modules/ClickCheck.lua). The game's side is passed in: no game function is
-- stood in for, no macro is made and no bar is touched.

local _, ns = ...

local with = ns.tests.With

-- A druid of level 42, as on 30 Dec: two buffs and Rebirth on clicks at an old rank, the heals on macros by name.
local NAMES = { [5234] = "Mark of the Wild", [8907] = "Mark of the Wild", [1075] = "Thorns", [8914] = "Thorns", [20739] = "Rebirth", [20742] = "Rebirth",
    [8903] = "Healing Touch", [5188] = "Healing Touch", [437138] = "Revive", [768] = "Cat Form" }
local RANKS = { [5234] = 4, [8907] = 5, [1075] = 3, [8914] = 4, [20739] = 2, [20742] = 3, [8903] = 7, [5188] = 4 }
local BOOK = { ["Mark of the Wild"] = { id = 8907, n = 5 }, Thorns = { id = 8914, n = 4 }, Rebirth = { id = 20742, n = 3 }, ["Healing Touch"] = { id = 8903, n = 7 } }
local function click(mods, button, kind, id) return { type = kind, actionID = id, button = button, modifiers = mods } end
local TARGET, MENU = click(0, "LeftButton", 3, 1), click(0, "RightButton", 3, 2)
local CLICKS = { TARGET, MENU, click(48, "LeftButton", 1, 5234), click(48, "RightButton", 1, 1075), click(3, "MiddleButton", 1, 20739),
    click(12, "MiddleButton", 1, 437138), click(12, "LeftButton", 2, 123) }
local function src(more)
    local s = { book = BOOK, nameOf = function(id) return NAMES[id] end, rankOf = function(id) return RANKS[id] end, iconOf = function(id) return id end,
        bindings = CLICKS, whole = true, press = ns.clickCheck.PressWords, slots = {}, macros = {}, heals = { ["Healing Touch"] = true },
        slotWords = function(slot) return "slot " .. slot end }
    for k, v in pairs(more or {}) do s[k] = v end
    return s
end
local function spells(list)
    local out = {}
    for _, e in ipairs(list) do out[#out + 1] = e.spell end
    return table.concat(out, ",")
end

-- What Flow keeps of the clicks and the list, put back after.
local function keep(fn)
    local CC, O, db = ns.clickCheck, ns.oldRanks, ns.db
    local was = { CC.seen, CC.closedAt, O.list, O.stamp, db.clickMacros, CC.InCombat, O.List, O.WindowOpen, CC.last, CC.written, CC.pending }
    db.clickMacros = {}
    CC.InCombat = function() return false end
    local open = O.IsOpen()
    local ok, err = pcall(fn, CC, O)
    CC.seen, CC.closedAt, O.list, O.stamp, db.clickMacros, CC.InCombat, O.List, O.WindowOpen = was[1], was[2], was[3], was[4], was[5], was[6], was[7], was[8]
    CC.last, CC.written, CC.pending = was[9], was[10], was[11]
    if O._Card() then O._Card():SetShown(open) end
    if not ok then error(err, 0) end
end

ns:Register("test", "old ranks: clicks, bars and macros that hold a lower rank are found, whatever the class", function(t)
    local O = ns.oldRanks
    local list = O.Find(src())
    t:eq(spells(list), "Mark of the Wild,Rebirth,Thorns", "the three clicks; Revive has no ranks, a macro by name is fine")
    t:eq(O.Words(list[1]), "Alt + Left click casts Mark of the Wild Rank 4: you know Rank 5", "said as you'd say it")
    t:eq(list[2].places[1].words, "Shift + Middle click", "Rebirth's click")
    list = O.Find(src({ slots = { [5] = 5188, [6] = 8903, [80] = 1075, [81] = 768 } }))
    t:eq(spells(list), "Healing Touch,Mark of the Wild,Rebirth,Thorns", "a heal comes first; the best rank and a spell with none aren't there")
    t:eq(#list[4].places, 2, "Thorns: a click and a slot, one row")
    t:ok(O.Words(list[4]):find("(and 1 more)", 1, true) ~= nil, "which says so")
    t:eq(spells(O.Find(src({ bindings = { TARGET, MENU }, slots = {} }))), "", "all put right: nothing left")
    t:eq(spells(O.Find(src({ book = {} }))), "", "a spellbook not read yet: nothing said")
end)

ns:Register("test", "old ranks: a rank the game hasn't said yet is asked for, a few times at most", function(t)
    keep(function(_, O)
        local list, unread = O.Find(src({ rankOf = function(id) return id ~= 5234 and RANKS[id] or nil end }))
        t:eq(spells(list), "Rebirth,Thorns", "a rank not known yet isn't guessed")
        t:ok(#unread == 1 and unread[1] == 5234, "it's the one to ask for")
        t:eq(#select(2, O.Find(src())), 0, "all known: none (Revive has no ranks)")
        local asked, n, again = O.asked, 0, nil
        O.asked = {}
        for _ = 1, O.ASKS + 2 do O.Ask(unread, function() n = n + 1 end, function(_, fn) again = fn end) end
        O.asked = asked
        t:eq(n, O.ASKS, "asked a few times, not for ever")
        O.list = list
        with(ns.advisor, "Schedule", function() end, function() again() end)
        t:eq(O.list, nil, "and the list is worked out again after")
    end)
end)

ns:Register("test", "old ranks: a macro that names a rank is said last; one that names the best too isn't", function(t)
    local O = ns.oldRanks
    local r = O.MacroRanks("#showtooltip\n/cast [@mouseover,help(x)] Healing Touch(Rank 4); Thorns\n/use 13\n/cast 1075\n/castsequence reset=5 Moonfire(Rank 1), Wrath")
    t:ok(#r == 3 and r[1].name == "Healing Touch" and r[1].n == 4, "a rank after its conditions: " .. tostring(r[1] and r[1].name))
    t:eq(r[2] and r[2].id, 1075, "a spell's number; not the trinket's slot")
    t:ok(r[3] and r[3].name == "Moonfire" and r[3].n == 1, "one in a sequence")
    t:eq(#O.MacroRanks("/cast Faerie Fire (Feral)"), 0, "words in brackets that aren't a rank")
    local list = O.Find(src({ macros = { { index = 123, name = "Small heal", body = "/cast healing touch(Rank 4)" } } }))
    t:eq(spells(list), "Mark of the Wild,Rebirth,Thorns,Healing Touch", "a heal, but likely meant: last")
    local e = list[4]
    t:ok(e.chosen and O.Words(e):find("Fine if you meant it", 1, true), "said less strongly: " .. O.Words(e))
    t:eq(e.places[1].press, "Ctrl + Left click", "and the click that runs it is known")
    t:eq(#O.Find(src({ bindings = {}, macros = { { index = 1, name = "Both", body = "/cast [mod] Healing Touch(Rank 4); Healing Touch(Rank 7)" } } })), 0, "a small one and the best: on purpose")
    t:eq(#O.Find(src({ bindings = {}, macros = { { index = 1, name = "F Thorns", body = ns.clickCheck.MacroBody("Thorns", "buff") } } })), 0, "Flow's own macros: never")
end)

ns:Register("test", "old ranks: a lower rank that went off counts only while the clicks can't be read", function(t)
    local O = ns.oldRanks
    local cast = { name = "Thorns", id = 1075, cast = 3, at = 100 }
    local bare = { bindings = { TARGET, MENU }, whole = false, casts = { cast } }
    local list = O.Find(src(bare))
    t:ok(spells(list) == "Thorns" and list[1].places[1].kind == "seen", "the list is bare: what went off is shown")
    t:ok(O.Words(list[1]):find("Thorns went off at Rank 3: you know Rank 4", 1, true), O.Words(list[1]))
    bare.bestAt = { Thorns = 101 }
    t:eq(#O.Find(src(bare)), 0, "the best rank went off since: gone")
    bare.bestAt, cast.known = nil, true
    t:eq(#O.Find(src(bare)), 0, "its place was found then: not this one's to say")
    with(O, "list", list, function()
        with(O, "Dirty", function() list = nil end, function()
            t:ok(not O.BestWentOff("Rebirth") and list, "another spell's best rank: the row stays")
            t:ok(O.BestWentOff("Thorns") and not list, "its own: looked at again")
        end)
    end)
    cast.known, cast.flow = nil, true
    t:eq(#O.Find(src(bare)), 0, "a press of Flow's")
    cast.flow, bare.whole = nil, true
    t:eq(#O.Find(src(bare)), 0, "the list is whole and holds none")
end)

ns:Register("test", "old ranks: Flow Improvements' rows, heals over buffs, hidden one by one; click test on the row", function(t)
    local O, Adv = ns.oldRanks, ns.advisor
    local put, opened
    local list = O.Find(src({ slots = { [5] = 5188 }, macros = { { index = 9, name = "Little Thorns", body = "/cast Thorns(Rank 1)" } } }))
    local rows = O.Advice(list, function(e) put = e.spell end, function() opened = true end)
    t:eq(#rows, 4, "a row a spell")
    t:ok(rows[1].importance > rows[2].importance and rows[2].importance == rows[4].importance, "the heal over the rest")
    t:ok(rows[1].text:find("|T8903:14|t ", 1, true) == 1, "with the spell's icon: " .. rows[1].text)
    t:eq(Adv.LinkOf(rows[1], function() end), "do", "a bar slot: put right at once")
    Adv.Open(rows[1])
    t:ok(put == "Healing Touch" and not opened, "a click puts the best rank there")
    t:eq(Adv.LinkTip(Adv.LinkOf(rows[1], function() end))[1], "put Rank 7 there", "and its tooltip says so")
    t:eq(Adv.LinkOf(rows[2], function() end), "open", "a click binding: the card")
    Adv.Open(rows[2])
    t:ok(opened, "a click opens it")
    t:ok(Adv.KeyOf(rows[2]) ~= Adv.KeyOf(rows[3]), "each is hidden by itself")
    t:ok(rows[4].tips[2] ~= nil, "two places: both in the tooltip")
    local only = O.Advice(O.Find(src({ bindings = {}, macros = { { index = 9, name = "Little Thorns", body = "/cast Thorns(Rank 1)" } } })))
    t:ok(only[1].importance < 15 and Adv.Urgency(only[1]) == "later", "a rank you wrote yourself: at the bottom, white")
    t:ok(ns:Get("advisor", "oldRanks") ~= nil and ns:Get("gameButton", "spellRanks") ~= nil, "registered")
end)

ns:Register("test", "old ranks: a bar slot gets the best rank only while it holds the old one, never in a fight", function(t)
    keep(function(CC, O)
        local e = O.Find(src({ bindings = {}, slots = { [5] = 1075, [80] = 1075 } }))[1]
        local got
        with(ns.advisor, "Schedule", function() end, function()
            local n = O.PutOnBars(e, { now = function(slot) return slot == 5 and 1075 or 768 end, put = function(id, slots) got = id .. ":" .. table.concat(slots, ",") end })
            t:ok(n == 1 and got == "8914:5", "Rank 4 on slot 5; slot 80 holds something else now: " .. tostring(got))
            got = nil
            CC.InCombat = function() return true end
            local held
            with(ns, "AfterCombat", function(key) held = key return true end, function()
                local m, words = O.PutOnBars(e, { now = function() return 1075 end, put = function() got = true end })
                t:ok(m == 0 and got == nil and held ~= nil and words:find("fight", 1, true), "in a fight nothing is touched, and it says so: " .. tostring(words))
            end)
        end)
        t:eq(O.SlotWords(80, function() return "Cat Form", 8 end), "Cat Form bar, slot 8", "a form's bar by its form")
        t:eq(O.SlotWords(146), "Action Bar 6, slot 2", "a bar past the old ones")
        t:eq(O.SlotWords(5, nil, ns.newSpell.SlotName), "Action Bar 1, slot 5", "the first bar")
    end)
end)

ns:Register("test", "click: Flow Spell Ranks: each row's button and icon, in and out of a fight", function(t)
    keep(function(CC, O)
        local macros, taken, made = { Thorns = 129 }, nil, nil
        local list = O.Find(src({ slots = { [5] = 5188 }, macros = { { index = 9, name = "Small", body = "/cast Healing Touch(Rank 1)" } } }))
        O.List = function() return list end
        O.WindowOpen = function() return true end
        with(CC, "MacroFor", function(spell) return "F " .. spell, macros[spell] end, function()
            O.Open()
            local card = O._Card()
            t:ok(card:IsShown(), "it opens")
            local rows = {}
            for _, r in ipairs(card.rows) do if r:IsShown() then rows[#rows + 1] = r end end
            t:eq(#rows, 5, "a row a place")
            t:ok(rows[1].row.kind == "bar" and rows[1].go:GetText() == "Put Rank 7", "the bar slot: " .. tostring(rows[1].go:GetText()))
            t:ok(rows[2].row.kind == "macro" and not rows[2].go:IsShown(), "your own macro: only said, nothing to press")
            t:eq(rows[4].go:GetText(), "Make macro", "Rebirth has no macro yet")
            t:eq(rows[5].go:GetText(), "Take macro", "Thorns has one")
            t:eq(card.top:GetText(), O.Head(true, true), "what to do there")
            local real, realMake = O.Take, O.Make
            with(O, "Take", function(row) return real(row, { pickup = function(i) taken = i end }) end, function()
            with(O, "Make", function(row) return realMake(row, function(o) made = next(o.want) return { make = { { spell = "Rebirth", name = "Flow Rebirth" } }, full = {}, wait = {} } end) end, function()
                t:runs("Take", rows[5].go:GetScript("OnClick"), rows[5].go)
                t:eq(taken, 129, "the button puts the macro on your cursor")
                t:ok(tostring(card.status:GetText()):find("Now click the Alt + Right click line", 1, true), "and says the next step: " .. tostring(card.status:GetText()))
                taken = nil
                t:runs("drag", rows[5].icon:GetScript("OnDragStart"), rows[5].icon)
                t:eq(taken, 129, "so does dragging the icon")
                taken = nil
                t:runs("icon", rows[5].icon:GetScript("OnClick"), rows[5].icon)
                t:eq(taken, 129, "and a click on it")
                t:runs("Make", rows[4].go:GetScript("OnClick"), rows[4].go)
                t:eq(made, "Rebirth", "Make macro makes that one")
                CC.InCombat = function() return true end
                taken, made = nil, nil
                rows[5].go:GetScript("OnClick")(rows[5].go); rows[4].go:GetScript("OnClick")(rows[4].go)
                t:ok(taken == nil and made == nil and tostring(card.status:GetText()):find("in a fight", 1, true), "in a fight: neither, and it says so")
                CC.InCombat = function() return false end
            end) end)
            with(O, "PutOnBars", function(e) made = e.spell return 1, "done" end, function() t:runs("Put", rows[1].go:GetScript("OnClick"), rows[1].go) end)
            t:eq(made, "Healing Touch", "Put Rank 7 puts it there")
            O.Paint()
            t:ok(card.status:GetText() == "done", "and what was said stays when the list is drawn again")
            t:runs("tooltip", rows[5].go:GetScript("OnEnter"), rows[5].go)
            rows[5].go:GetScript("OnLeave")(rows[5].go)
            list = {}
            O.Paint()
            t:ok(tostring(card.top:GetText()):find("Everything of yours casts your best rank", 1, true), "all done: said")
            t:runs("X", card.close:GetScript("OnClick"), card.close)
            t:ok(not card:IsShown(), "the X closes it")
        end)
    end)
end)

ns:Register("test", "old ranks: the card says how to open Click Casting and stands beside it", function(t)
    local O = ns.oldRanks
    t:ok(O.Head(true, false, "/clickcasting"):find("Options, Key Bindings, Click Casting, or type /clickcasting.", 1, true), "closed: the way there")
    t:ok(not O.Head(true, false, nil):find("type", 1, true), "no command on this client: none said")
    t:eq(O.Head(false, false), nil, "only bar slots: no line about clicks")
    local left, top = O.Beside({ { right = 460, top = 900 }, { right = 1260, top = 880 } }, 430, 2133)
    t:ok(left == 1268 and top == 900, "right of the last window open")
    t:eq(O.Beside({ { right = 1900, top = 900 } }, 430, 2133), nil, "no room there: it stays where it is")
end)

ns:Register("test", "clicks: the game's list is bare as you leave: the last whole one is gone by", function(t)
    keep(function(CC)
        local now, leaving = CLICKS, ns.loggingOut
        with(CC, "Read", function() return now end, function()
            local ok, err = pcall(function()
                ns.loggingOut = nil
                local list, whole = CC.Now("test")
                t:ok(list == CLICKS and whole == true, "in play: whole")
                now, ns.loggingOut = { TARGET, MENU }, true
                list, whole = CC.Now("test")
                t:ok(list == CLICKS and whole == true, "as you leave: what it was")
                ns.loggingOut = nil
                t:eq(CC.Now("test"), CLICKS, "bare for a moment in play: the same")
                CC.closedAt = CC.seen.at + 1
                list, whole = CC.Now("test")
                t:ok(list == now and whole == true, "the window was closed since: you took them away")
                CC.seen, CC.closedAt = nil, nil
                list, whole = CC.Now("test")
                t:ok(list == now and whole == false, "never seen whole: it may not be all")
            end)
            ns.loggingOut = leaving
            if not ok then error(err, 0) end
        end)
        local st = ns.db.clickMacros
        t:ok(#st.reads == 3 and st.reads[2].leaving and st.reads[1].own == 5, "each reading that differed is noted: " .. #st.reads)
        t:ok(table.concat(CC.ReadLines(st, tostring), "\n"):find("0 of your own, 2 in all", 1, true), "for the diagnostics")
    end)
    local CC = ns.clickCheck
    t:eq(CC.ModWords(3) .. CC.ModWords(12) .. CC.ModWords(48), "Shift + Ctrl + Alt + ", "the keys, in words")
    t:eq(CC.ModWords(1 + 16), "Shift + Alt + ", "one hand's")
    t:eq(CC.ModWords(64), nil, "a key Flow has no word for: the game's")
end)

ns:Register("test", "clicks: macros: a click that would run another macro after a change is noticed", function(t)
    local CC = ns.clickCheck
    local was = { A = { index = 123, name = "F Healing Touch" }, B = { index = 125, name = "F Regrowth" }, C = { index = 126, name = "F Rejuvenation" } }
    local function all() return true end
    local followed, astray = CC.MacroMoves(was, { A = was.A, B = { index = 126, name = "F Regrowth" }, C = { index = 126, name = "F Regrowth" } }, all)
    t:ok(#followed == 1 and followed[1].press == "B", "the same macro at another place: it went along")
    t:ok(#astray == 1 and astray[1].press == "C" and astray[1].to == "F Regrowth", "another macro at the same place: it didn't")
    followed, astray = CC.MacroMoves(was, { C = { index = 126, name = "My heal" } }, function() return false end)
    t:ok(#followed == 0 and #astray == 0, "the old name is gone: you renamed or deleted it")
    t:ok(CC.Settling(10, 11) and not CC.Settling(10, 10 + CC.SETTLE) and not CC.Settling(nil, 10), "judged only once a change has settled")
    local held = { "F Abolish Poison", "F Rejuvenation", "F Remove Curse" }
    t:eq(CC.SafeName("Rebirth", "F Rebirth", held), "Flow Rebirth", "a new one never goes in front of one on a click")
    t:eq(CC.SafeName("Thorns", "F Thorns", held), "F Thorns", "after them all already: its usual name")
    t:eq(CC.SafeName("Rebirth", "F Rebirth", { "Flow Thorns" }), "zFlow Rebirth", "past Flow's own too")
    t:eq(CC.SafeName("Rebirth", "F Rebirth", { "zzz" }), nil, "one of yours at the very end: none can be made")
end)

ns:Register("test", "clicks: macros: a spell on a click at an old rank gets a macro, placed after those on clicks", function(t)
    keep(function(CC)
        CC.written = {}
        local macros, order = {}, nil
        local function sorted()
            order = {}
            for name in pairs(macros) do order[#order + 1] = name end
            table.sort(order, function(a, b) return a:lower() < b:lower() end)
            for i, name in ipairs(order) do macros[name].idx = 120 + i end
        end
        for _, s in ipairs({ "Healing Touch", "Rejuvenation" }) do macros["F " .. s] = { icon = 1, body = CC.MacroBody(s) } end
        sorted()
        local stuck = { ["Shift + Left click"] = 122 }   -- (a game that leaves the binding at its place)
        local io = { can = function() return true end, busy = function() return false end, max = function() return 18 end, icon = function() return 1 end,
            reaches = function() end, find = function(name) return macros[name] end, count = function() return #order end,
            edit = function() return true end }
        function io.create(name, icon, body) macros[name] = { icon = icon, body = body }; sorted() return true end
        function io.delete(idx) macros[order[idx - 120]] = nil; sorted() return true end
        function io.holds() local out = {} for p, i in pairs(stuck) do out[p] = { index = i, name = order[i - 120] } end return out end
        local store = {}
        local function sync(more)
            local o = { io = io, store = store, def = { heals = { "Healing Touch", "Rejuvenation" } }, knows = function() return true end, rez = {}, extra = { "Rebirth" } }
            for k, v in pairs(more or {}) do o[k] = v end
            return CC.Sync(o)
        end
        local plan = sync()
        t:ok(#plan.make == 1 and macros["Flow Rebirth"] ~= nil, "made: " .. table.concat(order, ", "))
        t:ok(macros["Flow Rebirth"].body:find("help,dead", 1, true), "for the dead")
        t:eq(io.holds()["Shift + Left click"].name, "F Rejuvenation", "and the click still runs its own")
        t:eq(CC.NameFor("Rebirth"), "Flow Rebirth", "its name is known")
        plan = sync({ extra = {} })
        t:ok(#plan.make == 0 and #plan.keep == 3, "kept afterwards under that name")
        local early
        with(ns.ranks, "book", { ["Healing Touch"] = { id = 1, n = 7 } }, function() early = sync({ dry = true, store = {}, extra = { "Healing Touch" }, knows = function() return false end }) end)
        t:ok(#early.keep == 1 and early.keep[1].kind == "heal", "your class's own heal on a click keeps a heal's macro")
        macros["Flow Rebirth"] = nil; sorted()
        t:ok(#sync().gone == 1, "deleted by you: left alone")
        t:ok(#sync({ want = { Rebirth = true } }).make == 1, "Make macro brings it back")
        -- Should one land in front all the same, it's taken back.
        macros["Flow Rebirth"] = nil; sorted()
        store = {}
        with(CC, "SafeName", function(_, usual) return usual end, function() plan = sync() end)
        t:ok(macros["F Rebirth"] == nil and store.noNew and #plan.make == 0 and #plan.wait == 1, "one that moved a click's macro: taken back, and not tried again")
        t:eq(io.holds()["Shift + Left click"].name, "F Rejuvenation", "the click is as it was")
        t:ok(CC.MacroBody("Moonfire", "any"):find("[@mouseover,exists][] Moonfire", 1, true), "a spell Flow can't tell who for: whoever you click")
    end)
end)
