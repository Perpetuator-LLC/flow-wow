-- Self-tests for Flow Top Bar (Modules/InfoBar.lua). Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)). The saved choices are swapped for an empty set while a test runs and
-- put back after, and nothing here ever calls the function that moves the game's frames: it is
-- stood in for (IB.ApplyPush), and the decision it makes is tested as a pure function.

local _, ns = ...

local with = ns.tests.With

-- fn(d, calls) runs on empty saved choices (d), with the push stood in for (calls.push counts it)
-- and Flow's chat lines kept (calls.said). After: the player's own choices and bar, as they were.
local function sandbox(fn)
    local IB = ns.infoBar
    local had = ns.db.screen
    local calls = { push = 0, said = {}, fade = {}, fold = {} }
    ns.db.screen = {}
    local ok, err = pcall(with, IB, "ApplyPush", function() calls.push = calls.push + 1 end, function() with(IB, "FadeGame", function(on) calls.fade[#calls.fade + 1] = on end, function() with(IB, "FoldGame", function(on) calls.fold[#calls.fold + 1] = on end, function()
        with(ns, "Print", function(_, msg) calls.said[#calls.said + 1] = tostring(msg) end, function()
            calls.pop, calls.moved, calls.addonFade = {}, {}, {}
            local keep = { IB.PopFadeGame, IB.PopMove, IB.FadeAddonButtons }
            IB.PopFadeGame = function(on) calls.pop[#calls.pop + 1] = on end
            IB.PopMove = function(open) calls.moved[#calls.moved + 1] = open; return true end
            IB.FadeAddonButtons = function(on) calls.addonFade[#calls.addonFade + 1] = on end
            local okF, errF = pcall(fn, ns.db.screen, calls)
            pcall(IB.ToggleMinimap, false)
            IB.PopFadeGame, IB.PopMove, IB.FadeAddonButtons = keep[1], keep[2], keep[3]
            ns.db.screen = had
            pcall(IB.Refresh)
            if not okF then error(errF, 0) end
        end)
    end) end) end)
    ns.db.screen = had
    if not ok then error(err, 0) end
end
ns.tests.BarSandbox = sandbox   -- (InfoBarProfs.lua, beside this one)

-- Two items no class can pick (so no menu or list shows them): one whose every function fails,
-- one that works. Registered once, at file level.
ns:Register("infoBarItem", "flowtestbroken", { name = "Broken (test)", order = 9001, class = "FLOWTEST",
    read = function() error("read") end, value = function() error("value") end,
    detail = function() error("detail") end, extra = function() error("extra") end })
ns:Register("infoBarItem", "flowtestgood", { name = "Good (test)", order = 9002, class = "FLOWTEST", side = "right",
    alias = { "flowtestalias" },
    value = function(v) if type(v) == "number" then return v .. "!" end end })
-- (26.51.5) One with its own options: a row that fails, one that works.
ns:Register("infoBarItem", "flowtestmenu", { name = "Menu (test)", order = 9003, class = "FLOWTEST",
    value = function() return nil end,   -- (every item has a name and a value: the registry test checks it)
    menu = { function() error("row") end, function() return { kind = "own", text = "Own option" } end } })

ns:Register("test", "info bar: chosen items read from a line of words", function(t)
    local IB = ns.infoBar
    t:eq(table.concat(IB.Parse(IB.DEFAULT), " "), "gold bags durability xp clock", "the first five")
    t:eq(table.concat(IB.Parse("FPS, latency fps nonsense"), " "), "fps latency", "order kept; repeats and unknown words dropped")
    t:eq(table.concat(IB.Parse("Experience zone ping"), " "), "xp location latency", "other names for an item")
    t:eq(IB.Id("flowtestalias"), "flowtestgood", "an item's own other names, from the registry")
    t:eq(#IB.Parse(nil), 0, "nothing saved: nothing parsed")
    t:eq(table.concat(IB.With({ "gold", "bags" }, "gold", true), " "), "bags gold", "added: at the end, once")
    t:eq(table.concat(IB.With({ "gold", "bags" }, "gold", false), " "), "bags", "removed")
    t:eq(#IB.With({}, "nonsense", true), 0, "an unknown item is never added")
    local hunter, mage = " " .. table.concat(IB.Available("HUNTER"), " ") .. " ", " " .. table.concat(IB.Available("MAGE"), " ") .. " "
    t:ok(hunter:find(" ammo ", 1, true) and not hunter:find(" shards ", 1, true), "a hunter gets ammo, not shards")
    t:ok(not mage:find(" ammo ", 1, true) and not mage:find(" shards ", 1, true), "a mage gets neither")
    t:ok(not mage:find("flowtest", 1, true), "and nobody is offered the tests' items")
end)

ns:Register("test", "info bar: the items are a registry; one that fails is skipped, the rest show", function(t)
    local IB = ns.infoBar
    local last, seen = nil, {}
    for _, it in ipairs(IB.Items()) do
        local o = tonumber(it.def.order) or 1000
        t:ok(last == nil or o >= last, it.id .. " comes in its order")
        t:ok(not seen[it.id], it.id .. " is there once")
        t:ok(type(it.def.name) == "string" and type(it.def.value) == "function", it.id .. " has a name and a value")
        last, seen[it.id] = o, true
    end
    t:ok(seen.gold and seen.clock and seen.flowtestgood, "Flow's own and another file's are all there")
    local ok, tiles = pcall(IB.Tiles, { "gold", "flowtestbroken", "nonsense", "flowtestgood" }, { gold = 12345, flowtestgood = 3 })
    t:ok(ok, "an item whose functions fail doesn't stop the bar")
    tiles = ok and tiles or {}
    t:eq(#tiles, 3, "a word that is no item has no tile")
    t:ok(tiles[1] and tiles[1].available and tiles[1].text == ns.Money(12345), "the one before it shows")
    t:ok(tiles[2] and not tiles[2].available and tiles[2].text == IB.NOT_AVAILABLE, "the failing one says n/a")
    t:ok(tiles[3] and tiles[3].text == "3!" and tiles[3].side == "right", "the one after it shows, on its own side")
    t:eq(IB.Detail("flowtestbroken", 1), "Broken (test): not available", "its tip says so")
    local okTip, tip = pcall(IB.ItemTip, "flowtestbroken", 1, {})
    t:ok(okTip and tip[#tip] == IB.CLICK, "and its tip still opens")
    t:eq(IB.Detail("flowtestgood", 1), "Good (test): not available", "an item with no detail of its own")
    local rows = IB._RowsFrom({ function() error("x") end, function() return { text = "a" } end })
    t:ok(#rows == 1 and rows[1].text == "a", "a menu row that fails is left out; the menu has the rest")
end)

ns:Register("test", "info bar: off unless you turn it on, and off means nothing at all", function(t)
    local IB = ns.infoBar
    sandbox(function(d, calls)
        t:ok(not IB.Shown(), "nothing saved: off")
        local ok = pcall(IB.Refresh)
        t:ok(ok and not IB.Ticking(), "off: no timer")
        local f = IB.Frame()
        t:ok(f == nil or not f:IsShown(), "off: no bar on screen")
        t:ok(pcall(ns.commands.infobar, ""), "/flow infobar says how it stands")
        t:eq(next(d), nil, "and none of it saved anything")
        t:ok(#calls.said == 1 and calls.said[1]:find(IB.NAME, 1, true), "named Flow Top Bar")
        d.infoBar = false
        t:ok(not IB.Shown(), "turned off: off")
        d.infoBar = true
        t:ok(IB.Shown(), "turned on: on")
    end)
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
    t:eq(IB.Side("gold", nil), "left", "the others left")
    t:eq(IB.Clamp("30", 8, 24, 12), 24, "font size clamped")
    t:eq(IB.Clamp("x", 8, 24, 12), 12, "not a number: the default")
end)

ns:Register("test", "info bar: what each item says, and n/a for what the game won't say", function(t)
    local IB = ns.infoBar
    local function text(id, v) return IB.Tiles({ id }, { [id] = v })[1].text end
    t:eq(text("bags", 8), "8", "free bag slots")
    t:eq(text("durability", { pct = 0.109, slot = 16 }), "10%", "the most worn item, as a share")
    t:eq(text("xp", { cur = 50, max = 200, rested = 0 }), "25%", "experience as a share")
    t:eq(text("xp", { cur = 50, max = 200 }), "25%", "rested unknown: the share alone")
    t:eq(text("xp", { cur = 50, max = 200, rested = 100 }), "25% " .. IB.RestedColour() .. "+50%|r", "rested shown after the share, in the theme's blue")
    t:eq(text("hearth", 0), "Ready", "hearth ready")
    t:eq(text("hearth", { left = 0, where = "Goldshire" }), "Goldshire", "ready: where it takes you")
    -- (26.51.24) The player's own bar no longer decides these: with the Coordinates item on it, the location
    -- leaves them to that item, and with the minimap in the bar a magnifier goes before the zone.
    with(IB, "MinimapMode", function() return "off" end, function()
        with(IB, "IsChosen", function(id) return id ~= "coords" end, function()
            t:eq(text("location", { zone = "Elwynn Forest", x = 0.4123, y = 0.6 }), "Elwynn Forest (41.2, 60.0)", "zone and coordinates")
        end)
        with(IB, "IsChosen", function(id) return id == "coords" end, function()
            t:eq(text("location", { zone = "Elwynn Forest", x = 0.4123, y = 0.6 }), "Elwynn Forest", "the Coordinates item on the bar: the zone alone")
        end)
    end)
    t:eq(text("location", { zone = "Elwynn Forest" }), "Elwynn Forest", "no position: the zone alone")
    t:eq(IB.Coords(0, 0), nil, "no position (an instance): no coordinates")
    t:eq(text("friends", { online = 2, total = 9 }), "2/9", "friends online of all")
    t:eq(text("guild", false), "No guild", "not in a guild: said so")
    t:eq(text("rep", false), "None", "no faction watched: said so")
    t:eq(text("rep", { name = "Orgrimmar", min = 0, max = 3000, value = 1500 }), "Orgrimmar 50%", "the watched faction")
    t:eq(text("latency", 55), "55 ms", "latency")
    t:ok(tostring(text("clock", { server = { hour = 7, minute = 5 }, mode = "server" })):find("^07:05 "), "the clock")
    t:eq(IB.Detail("hearth", 125), "Hearthstone: 3 min", "minutes round up")
    t:eq(IB.Detail("fps", nil), "Frame rate: not available", "unread: said so")
    t:eq(IB.Detail("clock", { localTime = { hour = 7, minute = 5 }, mode = "local" }), "Local time (L): 07:05", "whose clock it is")
    -- Unknown (nil: what a hidden value becomes) and the wrong kind of value: n/a, never an error or a zero.
    local all = {}
    for _, it in ipairs(IB.Items()) do all[#all + 1] = it.id end
    for _, bad in ipairs({ "nil", "word", "empty", "halves" }) do
        local values = {}
        for _, id in ipairs(all) do
            if bad == "word" then values[id] = "x"
            elseif bad == "empty" then values[id] = {}
            elseif bad == "halves" then values[id] = { cur = 5, online = 1, hour = 3, name = "x", min = 0, zone = "", pct = "x" } end
        end
        local ok, tiles = pcall(IB.Tiles, all, values)
        t:ok(ok, "values of the kind '" .. bad .. "' are no error")
        for _, tile in ipairs(ok and tiles or {}) do
            t:ok(tile.text == IB.NOT_AVAILABLE and not tile.available, tile.id .. " says n/a for '" .. bad .. "'")
            t:ok(pcall(IB.ItemTip, tile.id, values[tile.id], { goldStart = "x" }), tile.id .. "'s tip opens for '" .. bad .. "'")
        end
    end
    local it = IB.ItemTip("gold", 30000, { goldStart = 10000 })
    t:eq(it[1], "Gold", "the tip's title"); t:eq(it[3], "This session: +2g", "gold tip: the session's change")
    t:eq(it[#it], ns:Get("infoBarItem", "gold").clickTip, "every item tip ends with the click line")
    t:eq(#IB.ItemTip("gold", 30000, {}), 3, "no first read yet: no session line")
    -- (26.51.5) The tip lists every worn item, worst first, from Flow's own reader (stood in for: not your gear).
    local R = ns.repair
    with(R, "Slots", function() return { { slot = 16, pct = 0.1 }, { slot = 8, pct = 0.85 } } end, function()
        with(R, "CostGuess", function() return nil end, function()
            local tip = IB.ItemTip("durability", { pct = 0.1, slot = 16 })
            t:eq(tip[3], "Main hand: 10%", "durability tip: the most worn item first")
            t:eq(tip[4], "Feet: 85%", "then the next")
        end)
    end)
    t:eq(IB.ItemTip("xp", { cur = 50, max = 200, rested = 0 })[3], "To next level: 150", "experience tip: what's left")
end)

ns:Register("test", "info bar: the bar is laid out again only when an item says something new", function(t)
    local IB = ns.infoBar
    t:ok(not IB.TextsChanged({ gold = "1g", clock = "07:05" }, { { id = "clock", text = "07:05" } }), "the same words: nothing to do")
    t:ok(IB.TextsChanged({ gold = "1g", clock = "07:05" }, { { id = "clock", text = "07:06" } }), "a new minute: laid out again")
    t:ok(IB.TextsChanged({}, { { id = "fps", text = "60 fps" } }), "an item not on the bar yet")
    t:ok(not IB.TextsChanged({ gold = "1g" }, {}), "nothing read: nothing to do")
    t:ok(IB.AskDue(nil, 100, 15), "the guild list: asked the first time")
    t:ok(not IB.AskDue(95, 100, 1), "never more often than every " .. IB.SLOW .. " s, whatever an item asks for")
    t:ok(IB.AskDue(100 - IB.SLOW, 100, nil), "and again when that long has passed")
    t:ok(not IB.AskDue(80, 100, 60), "an item may ask for longer")
end)

ns:Register("test", "info bar: the game's frames are only moved with the push ticked, and never one you moved", function(t)
    local IB = ns.infoBar
    t:ok(not IB.PushWanted(nil, true, "top") and not IB.PushWanted(false, true, "top"), "the tick off: not wanted")
    t:ok(not IB.PushWanted(true, false, "top"), "the bar hidden: not wanted")
    t:ok(not IB.PushWanted(true, true, "bottom") and not IB.PushWanted(true, true, "free"), "not docked at the top: not wanted")
    t:ok(IB.PushWanted(true, true, "top"), "ticked, shown, at the top: wanted")
    t:eq(IB.PushedY(-13, 24, true), -37, "down by the bar's height")
    t:eq(IB.PushedY(-13, 24, false), -13, "or where it was")
    local home = { point = "TOPRIGHT", ui = true, x = -10, y = -13 }
    t:eq(IB.PushStep(false, nil, home, 24), "leave", "push off: no frame is recorded or moved")
    local act, y = IB.PushStep(true, nil, home, 24)
    t:ok(act == "move" and y == -37, "push on: a frame on its own place at the top moves down")
    t:eq(IB.PushStep(true, nil, { point = "BOTTOMLEFT", ui = true, x = 0, y = 50 }, 24), "leave", "one that isn't at the top: left")
    t:eq(IB.PushStep(true, nil, { point = "TOPRIGHT", ui = false, x = -10, y = -13 }, 24), "leave", "one anchored to something else: left")
    t:eq(IB.PushStep(true, nil, nil, 24), "leave", "one with several anchors: left")
    t:eq(IB.PushStep(true, nil, { point = "TOPRIGHT", ui = true, y = -13 }, 24), "leave", "a place the game won't say: left")
    local was = { "TOPRIGHT", "TOPRIGHT", -10, -13, setY = -37 }
    t:eq(IB.PushStep(true, was, { point = "TOPRIGHT", ui = true, x = -10, y = -37 }, 24), "leave", "already down: nothing to do")
    act, y = IB.PushStep(true, was, home, 24)
    t:ok(act == "move" and y == -37, "the game put it back: down again")
    act, y = IB.PushStep(true, was, { point = "TOPRIGHT", ui = true, x = -10, y = -37 }, 30)
    t:ok(act == "move" and y == -43, "a taller bar: further down, from where the game had it")
    t:eq(IB.PushStep(true, was, { point = "TOPRIGHT", ui = true, x = -200, y = -300 }, 24), "forget", "you moved it: left where you put it")
    t:eq(IB.PushStep(true, was, { point = "CENTER", ui = true, x = 0, y = 0 }, 24), "forget", "anchored anew: left")
    act, y = IB.PushStep(false, was, { point = "TOPRIGHT", ui = true, x = -10, y = -37 }, 24)
    t:ok(act == "restore" and y == -13, "push off: back where the game had it")
    t:eq(IB.PushStep(false, was, { point = "TOPRIGHT", ui = true, x = -200, y = -300 }, 24), "forget", "push off, and you moved it since: not snapped back")
    t:eq(IB.PushStep(false, was, nil, 24), "forget", "push off, and it has other anchors now: not touched")
    for _, name in ipairs(IB.PUSHED) do
        t:ok(not name:find("Questie", 1, true), name .. " is one of the game's own frames")
    end
end)

local function check(label)
    for _, def in ipairs(ns.settings.extraChecks or {}) do
        if def.label == label then return def end
    end
end

ns:Register("test", "click: Flow Top Bar's ticks in Flow Settings", function(t)
    local IB = ns.infoBar
    local S = ns.settings
    local n = 0
    for _, def in ipairs(S.extraChecks or {}) do
        if type(def.label) == "string" and def.label:find(IB.NAME, 1, true) == 1 then n = n + 1 end
    end
    t:eq(n, 3, "three ticks named for it (on, at the bottom, the push): the rest is in the bar's own menu")
    local bar, push = check(IB.LABEL), check(IB.PUSH_LABEL)
    t:ok(bar ~= nil and push ~= nil, "the bar, and moving the game's frames")
    if not (bar and push) then return end
    for _, def in ipairs({ bar, push }) do
        t:eq(def.group, "screen", def.label .. ": under On your screen")
        t:ok(S.PlaceKnown(def.topic), def.label .. ": filed under a subject")
        t:ok(tostring(def.note):find("not checked in game yet", 1, true), def.label .. ": says nobody has checked it in game")
        t:ok(def.label:find("Flow Top Bar", 1, true), def.label .. ": named Flow Top Bar")
    end
    sandbox(function(d, calls)
        t:ok(not bar.get() and not push.get(), "both off at first")
        t:ok(pcall(bar.set, true), "ticking the bar is no error")
        local f = IB.Frame()
        t:ok(bar.get() and d.infoBar == true and f ~= nil and f:IsShown(), "ticked: the bar is on screen")
        t:ok(IB.Ticking(), "with the clock on it, the one-second timer runs")
        t:ok(f ~= nil and f:GetFrameStrata() == "BACKGROUND", "behind everything, on purpose")
        t:ok(pcall(bar.set, false), "unticking it is no error")
        t:ok(not bar.get() and d.infoBar == false and f ~= nil and not f:IsShown(), "unticked: gone")
        t:ok(not IB.Ticking(), "and its timer with it")
        local before = calls.push
        t:ok(pcall(push.set, true), "ticking the push is no error")
        t:ok(push.get() and d.infoBarPushOn == true and calls.push == before + 1, "ticked: saved, and the frames are looked at once")
        t:ok(pcall(push.set, false), "unticking the push is no error")
        t:ok(not push.get() and d.infoBarPushOn == nil and calls.push == before + 2, "unticked: saved, and what was moved is put back")
    end)
end)

ns:Register("test", "click: an item of Flow Top Bar opens its options; a right-click on the bar opens the bar's", function(t)
    local IB = ns.infoBar
    sandbox(function(d, calls)
        d.infoBar, d.infoBarMetrics = true, "xp clock"
        t:ok(pcall(IB.Refresh), "the bar comes up")
        local f = IB.Frame()
        local btn
        for _, b in ipairs(IB.Buttons()) do
            if b.id == "xp" then btn = b end
        end
        t:ok(f ~= nil and btn ~= nil, "with an Experience item on it")
        if not (f and btn) then return end
        for _, button in ipairs({ "LeftButton", "RightButton" }) do
            local got
            with(IB, "OpenItemMenu", function(id) got = id; return true end, function()
                t:ok(pcall(btn:GetScript("OnClick"), btn, button), button .. " on the item is no error")
            end)
            t:eq(got, "xp", button .. ": that item's options")
        end
        t:ok(pcall(btn:GetScript("OnEnter"), btn), "pointing at it is no error")
        t:ok(pcall(btn:GetScript("OnLeave"), btn), "nor leaving it")
        local opened = 0
        with(IB, "OpenBarMenu", function() opened = opened + 1; return true end, function()
            t:ok(pcall(f:GetScript("OnMouseUp"), f, "RightButton"), "a right-click on the bar is no error")
            t:eq(opened, 1, "it opens the bar's menu")
            t:ok(pcall(f:GetScript("OnMouseUp"), f, "LeftButton"), "a left click on the bar is no error")
            t:eq(opened, 1, "and opens nothing")
        end)
        d.infoBarMetrics = "gold"
        t:ok(pcall(IB.Refresh) and not IB.Ticking(), "no timed item chosen: no timer")
        d.infoBarMetrics = "gold guild"
        t:ok(pcall(IB.Refresh) and IB.Ticking(), "the guild item chosen: the timer that asks for the list")
    end)
end)

ns:Register("test", "click: every kind of row in Flow Top Bar's menus does what it says", function(t)
    local IB = ns.infoBar
    local function row(rows, kind, key, value)
        for _, r in ipairs(rows) do
            if r.kind == kind and (key == nil or r[key] == value) then return r end
        end
    end
    local function click(r, what)
        t:ok(r ~= nil, what .. ": the row is there")
        if not r then return false end
        local ok, err = pcall(r.func)
        t:ok(ok, what .. ": no error (" .. tostring(err) .. ")")
        if r.refresh then t:ok(pcall(r.refresh, r), what .. ": its tick is brought up to date") end
        return ok
    end
    sandbox(function(d, calls)
        d.infoBar = true
        t:ok(pcall(IB.Refresh), "the bar comes up")
        local ok, rows = pcall(IB.BarRows)
        t:ok(ok and type(rows) == "table" and #rows > 0, "the bar's menu builds")
        if not ok then return end
        t:ok(rows[1].title and tostring(rows[1].text):find("Flow Top Bar", 1, true), "its title names Flow Top Bar")

        local fps = row(rows, "item", "id", "fps")
        t:ok(fps ~= nil and fps.checked == false, "Frame rate isn't chosen at first")
        click(fps, "an item's tick")
        t:ok(IB.IsChosen("fps") and fps.checked == true, "ticked: on the bar")
        click(fps, "an item's tick, again")
        t:ok(not IB.IsChosen("fps") and fps.checked == false, "unticked: off it")

        click(row(rows, "labels"), "Show labels")
        t:eq(d.infoBarLabels, true, "labels on")
        click(row(rows, "clockmode", "mode", "local"), "Clock: Local time")
        t:eq(d.infoBarClock, "local", "the clock in local time")
        click(row(rows, "lock"), "Lock the free bar")
        t:eq(d.infoBarLocked, true, "locked")

        local docks = 0
        for _, r in ipairs(rows) do if r.kind == "dock" then docks = docks + 1; t:ok(r.radio, "a place is one of a few, not a tick") end end
        t:eq(docks, 3, "top, bottom or free: one choice of three")
        for _, where in ipairs({ "bottom", "free", "top" }) do
            click(row(rows, "dock", "dock", where), "Position " .. where)
            t:eq(IB.Dock(), where, "the bar is " .. where)
            local on = 0
            for _, r in ipairs(rows) do
                if r.kind == "dock" then r.refresh(r); if r.checked then on = on + 1 end end
            end
            t:eq(on, 1, "and only that one is marked")
        end

        local before = calls.push
        click(row(rows, "push"), "Move the game's frames down")
        t:ok(d.infoBarPushOn == true and calls.push == before + 1, "the push is on, through the one function that moves frames")
        click(row(rows, "push"), "Move the game's frames down, again")
        t:eq(d.infoBarPushOn, nil, "and off again")

        local opened = false
        with(ns.settings, "OpenFor", function(_, w) opened = (w == "infobar") end, function()
            click(row(rows, "settings"), "Flow Settings")
        end)
        t:ok(opened, "Flow Settings opens")

        click(row(rows, "hide"), "Hide Flow Top Bar")
        local f = IB.Frame()
        t:ok(not IB.Shown() and f ~= nil and not f:IsShown(), "hidden")
        t:ok(#calls.said > 0 and calls.said[#calls.said]:find("/flow infobar on", 1, true), "and it says how to bring it back")

        d.infoBar = true
        t:ok(pcall(IB.Refresh), "the bar comes up again")
        local okI, irows = pcall(IB.ItemRows, "gold")
        t:ok(okI and type(irows) == "table" and irows[1] and irows[1].title and irows[1].text == "Gold", "an item's menu builds, under its name")
        if not okI then return end
        t:ok(row(irows, "dock") ~= nil and row(irows, "item") ~= nil, "with the bar's own rows after it")
        d.infoBarLabels = nil   -- (0.35.987: "Show labels" was ticked above, so this tick started on and the click turned it off)
        irows = IB.ItemRows("gold")   -- (built again: its ticks read the state when built)
        t:eq(row(irows, "label").checked, false, "this item's label starts off")
        click(row(irows, "label"), "Show label")
        t:eq(type(d.infoBarLabel) == "table" and d.infoBarLabel.gold, true, "this item's label on")
        click(row(irows, "side"), "On the right side")
        t:eq(type(d.infoBarSide) == "table" and d.infoBarSide.gold, "right", "this item on the right")
        t:eq(IB.Side("gold", d.infoBarSide), "right", "and the bar reads it so")
        click(row(irows, "remove"), "Remove from the bar")
        t:ok(not IB.IsChosen("gold"), "off the bar")
        t:ok(IB.IsChosen("clock"), "the others stay")
    end)
end)

ns:Register("test", "click: /flow infobar on, off and its other words", function(t)
    local IB = ns.infoBar
    sandbox(function(d, calls)
        t:ok(pcall(ns.commands.infobar, "on"), "/flow infobar on is no error")
        local f = IB.Frame()
        t:ok(IB.Shown() and f ~= nil and f:IsShown(), "on: the bar is on screen")
        t:ok(pcall(ns.commands.infobar, "bottom") and IB.Dock() == "bottom", "bottom")
        t:ok(pcall(ns.commands.infobar, "free") and IB.Dock() == "free", "free")
        t:ok(pcall(ns.commands.infobar, "reset") and IB.Dock() == "top" and d.infoBarPoint == nil, "reset: back at the top")
        t:ok(pcall(ns.commands.infobar, "add fps") and IB.IsChosen("fps"), "add an item")
        t:ok(pcall(ns.commands.infobar, "remove fps") and not IB.IsChosen("fps"), "remove it")
        t:ok(pcall(ns.commands.infobar, "show gold clock") and d.infoBarMetrics == "gold clock", "show: just these")
        calls.said = {}
        t:ok(pcall(ns.commands.infobar, "add nonsense") and d.infoBarMetrics == "gold clock", "an unknown item changes nothing")
        t:ok(calls.said[1] ~= nil and calls.said[1]:find("no item called", 1, true), "and says so")
        t:ok(pcall(ns.commands.infobar, "font 99") and d.infoBarFont == 24, "the text's size, clamped")
        t:ok(pcall(ns.commands.infobar, "labels") and d.infoBarLabels == true, "labels")
        t:ok(pcall(ns.commands.infobar, "lock") and d.infoBarLocked == true, "lock")
        local before = calls.push
        t:ok(pcall(ns.commands.infobar, "push on") and d.infoBarPushOn == true and calls.push > before, "push on")
        t:ok(pcall(ns.commands.infobar, "push off") and d.infoBarPushOn == nil, "push off")
        t:ok(pcall(ns.commands.infobar, "off"), "/flow infobar off is no error")
        t:ok(not IB.Shown() and f ~= nil and not f:IsShown() and not IB.Ticking(), "off: gone, and its timer with it")
    end)
end)

ns:Register("test", "info bar: at the bottom it sits above the action bars", function(t)
    local IB = ns.infoBar
    local mini = { left = 1740, right = 1920, bottom = 880, top = 1080 }
    t:eq(IB.BottomY({ { left = 0, right = 1024, bottom = 0, top = 53 }, { left = 0, right = 500, bottom = 53, top = 95 } }), 53,
        "above the main bar (a bar standing on it isn't at the bottom of the screen)")
    t:eq(IB.BottomY({ { left = 0, right = 1024, bottom = 0, top = 53 }, { left = 0, right = 500, bottom = 4, top = 90 } }), 90,
        "above the highest bar at the bottom")
    t:eq(IB.BottomY({}), 0, "none: on the screen's edge")
    local covering = IB.Covering({ { name = "FlowInfoBar", left = 0, right = 1920, bottom = 1056, top = 1080 },
        { name = "FlowUnitFrame_player", left = 100, right = 300, bottom = 400, top = 444 } }, mini)
    t:ok(#covering == 1 and covering[1] == "FlowInfoBar", "the Flow frame lying over the minimap is named, the other isn't")
    t:eq(#IB.Covering({}, nil), 0, "no minimap: nothing")
end)

ns:Register("test", "click: Flow Top Bar at the bottom of the screen (Flow Settings)", function(t)
    local IB = ns.infoBar
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == IB.BOTTOM_LABEL then def = d end end
    t:ok(def ~= nil and def.group == "screen", "the tick is under On your screen")
    if not def then return end
    sandbox(function(d, calls)
        t:ok(not def.get(), "off at first: at the top")
        t:ok(pcall(IB.SetShown, true), "the bar on")
        t:ok(pcall(def.set, true) and IB.Dock() == "bottom" and d.infoBarDock == "bottom", "ticked: at the bottom")
        local _, w, y = IB.Placed()
        t:ok(w == nil and type(y) == "number" and y >= 0, "full width, above the action bars")
        t:ok(pcall(def.set, false) and IB.Dock() == "top", "unticked: at the top")
        local l, w2 = IB.Placed()
        t:ok(l == 0 and w2 == nil, "at the top: all the way across")
        local f = IB.Frame()
        t:ok(f and math.abs(f:GetWidth() - UIParent:GetWidth()) < 1, "as wide as the screen")
        t:eq(IB.MinimapMode(), "game", "the minimap where the game puts it at first")
        local rows, mm = IB.BarRows(), {}
        for _, r in ipairs(rows) do if r.kind == "minimap" then mm[r.mode] = r end end
        t:ok(mm.game and mm.game.checked and mm.popup and not mm.popup.checked and mm.under == nil, "the bar menu: where the game puts it (ticked) or in the bar; no under")
        t:ok(pcall(ns.commands.infobar, "minimap popup") and IB.MinimapMode() == "popup", "/flow infobar minimap popup")
        t:ok(mm.game and pcall(mm.game.func) and IB.MinimapMode() == "game" and d.infoBarMinimap == "game", "where the game puts it")
        t:ok(not IB.SetMinimap("under") and IB.MinimapMode() == "game", "under the bar is no longer a choice")
        t:ok(pcall(IB.Fit), "fitting again is no error")
    end)
end)

ns:Register("test", "info bar: XP and reputation strips read the xp and rep items; the game's bars fade only while they stand in", function(t)
    local IB = ns.infoBar
    local p = IB.ProgressParts({ cur = 250, max = 1000, rested = 500 }, { name = "Stormwind", min = 3000, max = 9000, value = 6000 })
    t:near(p.xp, 0.25, 0.001, "xp: a quarter")
    t:near(p.rested, 0.75, 0.001, "rested reaches 500 further")
    t:near(p.rep, 0.5, 0.001, "rep: half way through its standing")
    p = IB.ProgressParts({ cur = 900, max = 1000, rested = 5000 }, false)
    t:eq(p.rested, 1, "rested never past the end of the level")
    t:ok(p.rep == nil, "no faction watched: no rep strip")
    p = IB.ProgressParts(nil, nil)
    t:ok(p.xp == nil and p.rep == nil, "nothing known (top level, hidden): no strips, no made-up zero")
    t:ok(IB.FadeWanted(true, true, true), "fade: tick, bar and strips")
    t:ok(not IB.FadeWanted(true, false, true) and not IB.FadeWanted(true, true, false) and not IB.FadeWanted(nil, true, true),
        "never while the bar or its strips are off, nor unticked")
    -- 26.51.12: the XP or reputation item on the bar stands in as well as the strips.
    t:ok(IB.FadeWanted(true, true, false, true, false), "strips off, the XP item on: faded")
    t:ok(IB.FadeWanted(true, true, false, false, true), "strips off, the reputation item on: faded")
    t:ok(not IB.FadeWanted(true, true, false, false, false), "nothing standing in: left alone")
    t:ok(not IB.FadeWanted(true, false, false, true, true) and not IB.FadeWanted(false, true, true, true, true),
        "items on but the bar off, or unticked: left alone")
end)

ns:Register("test", "info bar: the strips' marks: 20 on XP (every 5%), 10 on reputation", function(t)
    local IB = ns.infoBar
    local m = IB.SegmentMarks(IB.XP_SEGMENTS)
    t:eq(#m, 19, "XP: 19 marks between 20 parts")
    t:near(m[1], 0.05, 0.0001, "the first at 5%")
    t:near(m[10], 0.5, 0.0001, "the tenth half way")
    t:near(m[19], 0.95, 0.0001, "the last at 95%")
    local r = IB.SegmentMarks(IB.REP_SEGMENTS)
    t:eq(#r, 9, "reputation: 9 marks between 10 parts")
    t:near(r[3], 0.3, 0.0001, "every 10%")
    t:eq(#IB.SegmentMarks(1), 0, "one part: no marks")
    t:eq(#IB.SegmentMarks(nil), 0, "nothing asked: no marks")
end)

ns:Register("test", "click: the XP and reputation items' Hide the game's XP and reputation bars, the strips off; the marks drawn", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    sandbox(function(d, calls)
        d.infoBar, d.infoBarMetrics, d.infoBarProgress = true, "xp rep clock", false
        t:ok(pcall(IB.Refresh), "the bar with the XP and reputation items, the strips off")
        t:ok(calls.fade[#calls.fade] == false, "unticked: the game's bars left alone")
        local function own(id)
            local rows = IB.ItemRows(id)
            -- (its own rows come first, right under its name; the bar's general tick follows further down)
            for i = 2, #rows do
                if rows[i].kind == "hidebars" then return rows[i], i end
                if rows[i].kind == "label" then return nil end
            end
        end
        local x, rr = own("xp"), own("rep")
        t:ok(x ~= nil and x.text == IB.HIDE_BARS_LABEL, "the XP item's own menu has the tick")
        t:ok(rr ~= nil and rr.text == IB.HIDE_BARS_LABEL, "and the reputation item's")
        if not (x and rr) then return end
        t:ok(not x.checked and pcall(x.func) and IB.HideBarsOn() and calls.fade[#calls.fade] == true,
            "ticked from the XP item: faded with the strips off")
        rr = own("rep")
        t:ok(rr.checked, "the reputation item's tick reads it on")
        t:ok(pcall(IB.SetItem, "xp", false) and calls.fade[#calls.fade] == true, "the XP item taken off: the reputation item still stands in")
        t:ok(pcall(IB.SetItem, "rep", false) and calls.fade[#calls.fade] == false, "both off, the strips off: the game's bars come back")
        t:ok(pcall(IB.SetItem, "rep", true) and calls.fade[#calls.fade] == true, "the reputation item back: faded again")
        rr = own("rep")
        t:ok(pcall(rr.func) and not IB.HideBarsOn() and calls.fade[#calls.fade] == false, "unticked from the reputation item: back")
        -- The marks: drawn with the strips, one set a strip.
        t:ok(pcall(IB.SetProgress, true), "the strips on")
        local f = IB.Frame()
        local p = f and f.prog
        t:ok(p and p.xpMarks and #p.xpMarks == IB.XP_SEGMENTS - 1 and p.repMarks and #p.repMarks == IB.REP_SEGMENTS - 1,
            "a mark every 5% on XP, every 10% on reputation")
        if p and p.xp:IsShown() and (p:GetWidth() or 0) > 0 then
            t:ok(p.xpMarks[1][1]:IsShown(), "the XP marks show")
        end
        t:ok(p and pcall(p:GetScript("OnEnter"), p) and pcall(p:GetScript("OnLeave"), p), "the strips' tooltip, with the marks' line")
    end)
end)

-- 26.51.15: "The experience section on the top bar does not have an icon, even though it has space for it."
ns:Register("test", "info bar: every item has a picture, the XP item's one the game has", function(t)
    local IB = ns.infoBar
    local has = function(known) return function(p) return known[p] end end
    t:eq(IB.PickIcon({ "A", "B" }, has({ A = false, B = true })), "B", "the first the game has")
    t:eq(IB.PickIcon({ "A", "B" }, has({ A = false })), "B", "else the first it can't tell about")
    t:eq(IB.PickIcon({ "A", "B" }, nil), "A", "a game that can't tell: the first")
    t:eq(IB.PickIcon({ "A", "B" }, has({ A = false, B = false })), IB.NO_ICON, "none it has: the question mark, not an empty slot")
    t:eq(IB.PickIcon(nil, nil), IB.NO_ICON, "no path: the question mark")
    t:eq(IB.PickIcon("", nil), IB.NO_ICON, "an empty path: the question mark")
    t:eq(IB.PickIcon(12345, has({})), 12345, "a file number is taken as it is")
    local bare = 0
    for id, def in ns:Each("infoBarItem") do
        local pic = IB.IconOf(def.icon)
        local okPic = (type(pic) == "string" and pic ~= "") or type(pic) == "number"
        if not okPic then bare = bare + 1; t:ok(false, "no picture: " .. tostring(id)) end
        if type(pic) == "string" then
            t:ok(not pic:find("^Interface[^\\]") and not pic:find("Icons[^\\]"), "a doubled backslash in " .. tostring(id) .. "'s path")
        end
    end
    t:eq(bare, 0, "every item has a picture")
    local tiles = IB.Tiles({ "xp" }, {}, nil, {})
    t:ok(tiles[1] and type(tiles[1].icon) == "string" and tiles[1].icon ~= "", "the XP tile has a picture")
    t:ok(not tostring(tiles[1] and tiles[1].icon):find("Star_01"), "not the star this client hasn't")
    if IB.GameHasIcon(IB.NO_ICON) then   -- (a game that can say which pictures it has)
        t:ok(IB.GameHasIcon(tiles[1] and tiles[1].icon) == true, "the game has the XP tile's picture: " .. tostring(tiles[1] and tiles[1].icon))
    end
end)

-- 26.51.15: "They could be a little bigger ... Maybe 2 pixels, and then it'd be nice to see the same kind of
-- separation on the reputation bar. ... It would just be nice if both the experience and the reputation were
-- in that kind of yellow heading."
ns:Register("test", "info bar: the strips' tooltip: Experience and the faction, each under its own heading", function(t)
    local IB = ns.infoBar
    t:eq(IB.STRIP, 5, "the strips are 5 px (3 until 26.51.15)")
    local xv = { cur = 250, max = 1000, rested = 0 }
    local rv = { name = "Stormwind", label = "Friendly", reaction = 5, min = 3000, max = 9000, value = 6000 }
    local s
    with(ns.repGood, "Label", function(n) return n == 6 and "Honored" or nil end, function() s = IB.ProgressSections(xv, rv) end)
    t:eq(#s, 2, "both strips: two sections")
    t:eq(s[1] and s[1][1], "Experience", "XP's heading first")
    t:eq(s[1] and s[1][2], "250 / 1000 (25%)", "then its numbers")
    t:eq(s[2] and s[2][1], "Reputation: Stormwind", "the faction's heading")
    t:eq(s[2] and s[2][2], "Friendly: 3,000 to Honored", "how far the next standing is (RepGood.lua has the rest)")
    t:ok(s[1] and s[1][#s[1]]:find("5%%"), "XP says what one of its marks is worth")
    s = IB.ProgressSections(xv, false)
    t:ok(#s == 1 and s[1][1] == "Experience", "no faction watched: XP alone")
    s = IB.ProgressSections(nil, rv)
    t:ok(#s == 1 and s[1][1] == "Reputation: Stormwind", "top level: the faction alone")
    t:eq(#IB.ProgressSections(nil, nil), 0, "nothing known: nothing")
end)

ns:Register("test", "click: hovering the strips: one tooltip, two gold headings; 5 px strips, marks on both", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    sandbox(function(d)
        d.infoBar, d.infoBarMetrics = true, "gold clock"
        t:ok(pcall(IB.Refresh) and pcall(IB.SetProgress, true), "the bar and its strips on")
        local f = IB.Frame()
        local p = f and f.prog
        t:ok(p ~= nil, "the strips are built")
        if not p then return end
        t:ok(p.rep.track ~= nil and p.rested.track ~= nil, "a track under each strip, for its marks to read on")
        t:ok(p.repMarks[1] and p.repMarks[1][1] and p.repMarks[1][1]:GetParent() == p.rep, "the reputation marks are on its strip")
        for _, sp in ipairs({ { p.xp, p.xpMarks, "XP" }, { p.rep, p.repMarks, "reputation" } }) do
            if sp[1]:IsShown() then
                t:near(sp[1]:GetHeight(), IB.STRIP, 0.01, sp[3] .. ": 5 px")
                if (p:GetWidth() or 0) > 0 then t:ok(sp[2][1][1]:IsShown(), sp[3] .. ": its marks show") end
            end
        end
        -- The hover itself, as the game calls it.
        t:ok(pcall(p:GetScript("OnEnter"), p), "hovering the strips is no error")
        pcall(p:GetScript("OnLeave"), p)
        -- And with both known, read back from the tooltip.
        local function golds(xv, rv)
            local tt = ns.Tip(p, "ANCHOR_BOTTOM")
            local n = IB.ProgressTip(tt, xv, rv)
            tt:Show()
            local heads = {}
            for _, l in ipairs(ns.TipReadLines(tt)) do
                if l.g and math.abs(l.r - 1) < 0.02 and math.abs(l.g - 0.82) < 0.02 and math.abs(l.b - 0.25) < 0.02 then
                    heads[#heads + 1] = l.left
                end
            end
            tt:Hide()
            return n, heads
        end
        local n, heads = golds({ cur = 250, max = 1000, rested = 100 }, { name = "Stormwind", min = 0, max = 3000, value = 1500 })
        t:eq(n, 2, "two sections")
        t:eq(#heads, 2, "two gold headings")
        t:ok(heads[1] == "Experience" and heads[2] == "Reputation: Stormwind", "Experience, then the faction: " .. table.concat(heads, " / "))
        n, heads = golds({ cur = 250, max = 1000 }, false)
        t:ok(n == 1 and #heads == 1 and heads[1] == "Experience", "no faction watched: one heading")
    end)
end)

ns:Register("test", "click: Flow Top Bar's XP strips and Hide the game's XP and reputation bars", function(t)
    local IB = ns.infoBar
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == IB.HIDE_BARS_LABEL then def = d end end
    t:ok(def ~= nil and def.group == "screen", "the tick is under On your screen")
    if not def then return end
    sandbox(function(d, calls)
        t:ok(not def.get(), "off at first")
        d.infoBarMetrics = "gold clock"   -- (no XP or reputation item: the strips alone stand in here)
        t:ok(pcall(IB.SetShown, true), "the bar on")
        local f = IB.Frame()
        t:ok(IB.ProgressOn(), "the strips are on with the bar")
        t:ok(calls.fade[#calls.fade] == false, "the game's bars are left alone")
        t:ok(pcall(def.set, true) and d.infoBarHideBars == true and calls.fade[#calls.fade] == true, "ticked: faded")
        local rows = IB.BarRows()
        local prog
        for _, r in ipairs(rows) do if r.kind == "progress" then prog = r end end
        t:ok(prog ~= nil and prog.checked, "the bar's menu has the strips, ticked")
        t:ok(prog and pcall(prog.func), "clicking it is no error")
        t:ok(not IB.ProgressOn() and calls.fade[#calls.fade] == false, "strips off: the game's bars come back")
        t:ok(not (f and f.prog and f.prog:IsShown()), "and the strips are gone")
        t:ok(pcall(IB.SetProgress, true) and IB.ProgressOn() and calls.fade[#calls.fade] == true, "strips on again: faded again")
        t:ok(pcall(IB.SetShown, false) and calls.fade[#calls.fade] == false, "the bar off: the game's bars come back")
        t:ok(pcall(def.set, false) and d.infoBarHideBars == nil, "unticked")
    end)
end)

ns:Register("test", "fade: the game's frames are see-through and back exactly as they were", function(t)
    local F = ns.fade
    t:eq(F.Step(true, false), "fade", "asked, untouched: fade")
    t:eq(F.Step(false, true), "restore", "no longer asked: put back")
    t:ok(F.Step(true, true) == nil and F.Step(false, false) == nil, "else leave it")
    t:ok(F.Wanted({ a = { names = { "X" }, on = false }, b = { names = { "X" }, on = true } }, "X"), "one asker is enough")
    t:ok(not F.Wanted({ a = { names = { "X" }, on = false } }, "X"), "none: not wanted")
    if InCombatLockdown() then return end
    local fr = _G.FlowTestFadeFrame or CreateFrame("Frame", "FlowTestFadeFrame", UIParent)
    fr:SetAlpha(0.7)
    fr:EnableMouse(true)
    F.Set("flowtest", { "FlowTestFadeFrame" }, true)
    t:near(fr:GetAlpha(), 0, 0.01, "faded")
    t:ok(not fr:IsMouseEnabled(), "not clickable")
    F.Set("flowtest", { "FlowTestFadeFrame" }, false)
    t:near(fr:GetAlpha(), 0.7, 0.01, "its own alpha back")
    t:ok(fr:IsMouseEnabled(), "clickable again")
    local left = false
    for _, n in ipairs(F.Changed()) do if n == "FlowTestFadeFrame" then left = true end end
    t:ok(not left, "nothing of it remembered")
    fr:Hide()
end)

-- 26.52.24: on a real one, made here: the game's item buttons have a SetAlpha of their own (its bag buttons are such).
ns:Register("test", "fade: one of the game's item buttons fades whole", function(t)
    if InCombatLockdown() then return end
    local b = _G.FlowTestFadeItem
    if not b then
        local ok, made = pcall(CreateFrame, "ItemButton", "FlowTestFadeItem", UIParent)
        if not ok or type(made) ~= "table" then return end   -- (a client without that kind of frame)
        b = made
    end
    local F = ns.fade
    F.Set("flowtest", { "FlowTestFadeItem" }, true)
    t:near(b:GetAlpha(), 0, 0.01, "the button itself is see-through, not only its picture")
    t:ok(not b:IsMouseEnabled(), "and not clickable")
    F.Set("flowtest", { "FlowTestFadeItem" }, false)
    t:near(b:GetAlpha(), 1, 0.01, "back")
    t:ok(b:IsMouseEnabled(), "and clickable")
    b:Hide()
end)

ns:Register("test", "info bar: the diagnostics say how each frame it faded stands", function(t)
    local IB, F = ns.infoBar, ns.fade
    local lines
    with(F, "Changed", function() return { "BagsBar", "PlayerFrame" } end, function()
        with(F, "Say", function(name) return name .. ": said" end, function() lines = IB.Lines() end)
    end)
    local bags, player = 0, 0
    for _, l in ipairs(lines or {}) do
        if l == "  BagsBar: said" then bags = bags + 1 end
        if l == "  PlayerFrame: said" then player = player + 1 end
    end
    t:eq(bags, 1, "the bag bar: a line of its own")
    t:eq(player, 1, "a unit frame: once, with the unit frames' lines")
end)

ns:Register("test", "click: Flow Top Bar's bag item opens every bag; Fold the game's bag buttons into one", function(t)
    local IB = ns.infoBar
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == IB.FOLD_LABEL then def = d end end
    t:ok(def ~= nil and def.group == "screen", "the tick is under On your screen")
    if not def then return end
    local tip = IB.ItemTip("bags", 12)
    t:ok(tip[#tip]:find("open or close all your bags", 1, true), "the bag item's tip says what a click does")
    local tipXP = IB.ItemTip("xp", { cur = 1, max = 2 }, {})
    t:eq(tipXP[#tipXP], IB.CLICK, "one with no click of its own still says: options")
    sandbox(function(d, calls)
        d.infoBarMetrics = "gold clock"
        t:ok(pcall(IB.SetShown, true), "the bar on, without the bag item")
        t:ok(not def.get() and calls.fold[#calls.fold] == false, "off at first: the game's buttons left alone")
        t:ok(pcall(def.set, true) and d.infoBarFoldBags == true, "ticked")
        t:ok(IB.IsChosen("bags"), "the bag item is put on the bar to fold into")
        t:ok(calls.fold[#calls.fold] == true, "and the game's bag buttons fold")
        local opened = 0
        with(IB, "OpenBags", function() opened = opened + 1 end, function()
            local f
            for _, b in ipairs(IB.Buttons()) do if b.id == "bags" and b:IsShown() then f = b end end
            t:ok(f ~= nil, "the bag item has a button on the bar")
            if f then
                t:ok(pcall(f:GetScript("OnClick"), f, "LeftButton"), "a click is no error")
                t:eq(opened, 1, "a click opens the bags")
                t:ok(pcall(f:GetScript("OnClick"), f, "RightButton"), "a right-click is no error")
                t:eq(opened, 1, "a right-click gives its options, not the bags")
                pcall(ns.menu.Close, ns.menu)
            end
            t:eq(IB.ClickItem("xp", "LeftButton"), "menu", "an item with no click of its own: its options")
            pcall(ns.menu.Close, ns.menu)
        end)
        t:ok(pcall(IB.SetItem, "bags", false) and calls.fold[#calls.fold] == false, "the bag item off the bar: the game's buttons back")
        t:ok(pcall(IB.SetItem, "bags", true) and calls.fold[#calls.fold] == true, "on again: folded again")
        t:ok(pcall(def.set, false) and d.infoBarFoldBags == nil and calls.fold[#calls.fold] == false, "unticked: back")
    end)
end)

ns:Register("test", "info bar: mail, calendar and add-on buttons read and say what they are", function(t)
    local IB = ns.infoBar
    t:ok(IB.Text("mail", true):find("New", 1, true), "new mail says New")
    t:eq(IB.Text("mail", false), "None", "none says None")
    t:eq(IB.Text("calendar", { day = 13, month = 12, invites = 0 }), "Dec 13", "the date")
    t:ok(IB.Text("calendar", { day = 13, month = 12, invites = 2 }):find("(2)", 1, true), "invitations waiting")
    -- (26.51.3: "it shows like hundreds of questy frame, and then it has numbers after it") Launchers only.
    t:ok(not IB.IsLauncher("QuestieFrame123", true, true), "a Questie map pin is not a button")
    t:ok(not IB.IsLauncher("HandyNotesPin", true, true) and not IB.IsLauncher("GatherMateNode", true, true), "nor another add-on's pin")
    t:ok(not IB.IsLauncher("GameTimeFrame", true, true) and not IB.IsLauncher("MiniMapTracking", true, true), "nor the game's own")
    t:ok(not IB.IsLauncher("FlowMinimapButton", true, true), "nor Flow's")
    t:ok(not IB.IsLauncher("LibDBIcon10_Questie", true, true), "a LibDBIcon button is read from LibDBIcon, by its add-on's name")
    t:ok(not IB.IsLauncher("AtlasButton", false, true) and not IB.IsLauncher("AtlasButton", true, false), "no click or no icon: not a button")
    t:ok(not IB.IsLauncher(nil, true, true), "a frame without a name: not one a player knows")
    t:ok(IB.IsLauncher("AtlasButton", true, true), "a named button with a click and an icon is")
    t:eq(IB.ButtonLabel("LibDBIcon10_Questie"), "Questie", "a LibDBIcon button by its add-on's name")
    t:eq(IB.ButtonLabel("AtlasMinimapButton"), "Atlas", "a button by its add-on's name")
    t:eq(IB.Text("addons", 0), "None", "none found: said so")
    t:ok(IB.PopFade("popup", true, false) and not IB.PopFade("popup", true, true) and not IB.PopFade("game", true, false),
        "the minimap is faded only in the bar, and not while popped out")
end)

ns:Register("test", "click: Minimap in the bar: the location item pops it out and back; pin; the add-on buttons' menu", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    sandbox(function(d, calls)
        t:ok(pcall(IB.SetShown, true), "the bar on")
        t:ok(IB.SetMinimap("popup") and IB.MinimapMode() == "popup", "Minimap: in the bar")
        t:ok(IB.IsChosen("location") and IB.IsChosen("mail") and IB.IsChosen("addons"), "location, mail and add-on buttons come with it")
        t:ok(calls.pop[#calls.pop] == true, "the minimap is faded")
        local loc
        for _, b in ipairs(IB.Buttons()) do if b.id == "location" and b:IsShown() then loc = b end end
        t:ok(loc ~= nil, "the location item is on the bar")
        if not loc then return end
        t:ok(loc.text:GetText():find("UI-Searchbox-Icon", 1, true), "with a magnifier")
        t:ok(pcall(loc:GetScript("OnClick"), loc, "LeftButton") and IB.Popped(), "a click pops the minimap out")
        t:ok(calls.moved[#calls.moved] == true and calls.pop[#calls.pop] == false, "moved under it, not faded")
        t:ok(pcall(loc:GetScript("OnClick"), loc, "LeftButton") and not IB.Popped(), "again: closed")
        t:ok(calls.pop[#calls.pop] == true, "faded again")
        local rows, pin = IB.ItemRows("location"), nil
        for _, r in ipairs(rows) do if r.kind == "pin" then pin = r end end
        t:ok(pin ~= nil, "the location item's menu can pin it")
        t:ok(pin and pcall(pin.func) and IB.PinnedOn() and IB.Popped(), "pinned: open")
        t:ok(pin and pcall(pin.func) and not IB.PinnedOn() and not IB.Popped(), "unpinned: closed")
        t:ok(pcall(loc:GetScript("OnClick"), loc, "RightButton") and not IB.Popped(), "a right-click is its options, not the minimap")
        pcall(ns.menu.Close, ns.menu)
        local okA, arows = pcall(IB.AddonRows)
        t:ok(okA and type(arows) == "table" and #arows >= 3, "the add-on buttons' menu builds")
        local hide
        for _, r in ipairs(okA and arows or {}) do if r.kind == "hideAddonButtons" then hide = r end end
        t:ok(hide and not hide.checked and pcall(hide.func) and IB.HideAddonButtonsOn() and calls.addonFade[#calls.addonFade] == true,
            "Hide them on the minimap: faded")
        t:ok(hide and pcall(hide.func) and not IB.HideAddonButtonsOn() and calls.addonFade[#calls.addonFade] == false, "unticked: back")
        t:ok(pcall(IB.OpenAddonMenu), "the menu opens")
        pcall(ns.menu.Close, ns.menu)
        t:ok(IB.SetMinimap("game") and calls.pop[#calls.pop] == false, "another choice: the minimap is whole again")
    end)
end)

ns:Register("test", "click: the coordinates item puts them in the chat box, Shift-click in Flow Copy; once, which map add-ons show them too", function(t)
    local IB = ns.infoBar
    local v = { zone = "Elwynn Forest", x = 0.452, y = 0.631 }
    t:eq(IB.CoordsLine(v), "Elwynn Forest (" .. IB.Coords(0.452, 0.631) .. ")", "zone and coordinates")
    t:eq(IB.CoordsLine({ zone = "Somewhere" }), nil, "no position: nothing to share")
    t:eq(table.concat(IB.MapCoordAddons({ "Mapster", "Leatrix_Maps", "TomTom" }, function(n) return n ~= "Mapster" end), " "),
        "Leatrix_Maps TomTom", "only the loaded ones")
    sandbox(function(d, calls)
        local chat, copy = {}, {}
        with(IB, "ToChat", function(s) chat[#chat + 1] = s; return true end, function()
            with(IB, "ToCopy", function(s) copy[#copy + 1] = s; return true end, function()
                with(IB, "CoordsHint", function() calls.hint = (calls.hint or 0) + 1 end, function()
                    t:ok(pcall(IB.SetShown, true) and pcall(IB.SetItem, "coords", true), "the coordinates item on the bar")
                    t:eq(calls.hint, 1, "and the hint about the map is given")
                end)
                local defs = ns:Get("infoBarItem", "coords")
                with(defs, "read", function() return v end, function()
                    t:ok(pcall(IB.ShareCoords, false) and chat[1] == IB.CoordsLine(v), "a click: in the chat box")
                    t:ok(pcall(IB.ShareCoords, true) and copy[1] == IB.CoordsLine(v), "Shift-click: in Flow Copy")
                    t:eq(IB.ClickItem("coords", "LeftButton"), "click", "the item's click is its own")
                end)
                t:eq(IB.Text("location", v), "Elwynn Forest", "with the coordinates item on, the location shows just the zone")
            end)
        end)
        d.infoBarCoordsHinted = true
        calls.said = {}
        t:eq(IB.CoordsHint(), nil, "the hint is given once")
    end)
end)

ns:Register("test", "info bar: the diagnostics say which of the game's frames and functions Forever has", function(t)
    local IB = ns.infoBar
    t:eq(IB.Presence({ "A", "B" }, function(n) return n == "A" end), "A yes, B no", "each name with yes or no")
    t:eq(IB.Presence({}, function() return true end), "", "none: nothing")
    local ok, lines = pcall(IB.Lines)
    t:ok(ok and type(lines) == "table" and #lines >= 7, "the lines build")
    local all = ok and table.concat(lines, "\n") or ""
    t:ok(all:find("bag buttons: ", 1, true) and all:find("functions: ", 1, true) and all:find("GLOBAL_MOUSE_DOWN", 1, true),
        "bag buttons, functions and the mouse event are told")
    t:ok(all:find("unit frames: ", 1, true), "and Flow Unit Frames' choices")
end)

ns:Register("test", "info bar: the clock shows server time, local time or both, each marked S or L", function(t)
    local IB = ns.infoBar
    local v = { server = { hour = 18, minute = 5 }, localTime = { hour = 19, minute = 7 } }
    v.mode = "server"; t:eq(IB.ClockText(v), "18:05 S", "server: marked S")
    v.mode = "local"; t:eq(IB.ClockText(v), "19:07 L", "local: marked L")
    v.mode = "both"; t:eq(IB.ClockText(v), "18:05 S  19:07 L", "both, each marked")
    t:eq(IB.ClockText({ localTime = { hour = 1, minute = 2 }, mode = "both" }), "01:02 L", "both, the game won't say its time: local alone")
    t:eq(IB.ClockText({ localTime = { hour = 1, minute = 2 }, mode = "server" }), nil, "server time unknown: n/a, never a made-up time")
    t:eq(IB.NextClockMode("server"), "local", "a click: server to local")
    t:eq(IB.NextClockMode("local"), "both", "local to both")
    t:eq(IB.NextClockMode("both"), "server", "both back to server")
    t:eq(IB.NextClockMode("nonsense"), "server", "anything else: server")
    local tip = IB.ItemTip("clock", v)
    local all = table.concat(tip, "\n")
    t:ok(all:find("Server time (S): 18:05", 1, true) and all:find("Local time (L): 19:07", 1, true), "the tip names whose time is which")
    t:ok(all:find("Click: server time", 1, true), "and what a click does")
end)

ns:Register("test", "click: a click on Flow Top Bar's clock goes server, local, both; the old tick carries over", function(t)
    local IB = ns.infoBar
    sandbox(function(d)
        d.infoBarClockLocal = true
        t:eq(IB.ClockMode(), "local", "the old \"Clock: local time\" tick reads as local")
        d.infoBarClockLocal = nil
        d.infoBarMetrics = "gold clock"
        t:ok(pcall(IB.SetShown, true), "the bar on")
        t:eq(IB.ClockMode(), "server", "server time at first")
        local f
        for _, b in ipairs(IB.Buttons()) do if b.id == "clock" and b:IsShown() then f = b end end
        t:ok(f ~= nil, "the clock is on the bar")
        if not f then return end
        -- (The letter is in the quiet colour: read the words without the colour codes.)
        local function plain(b) return (tostring(b.text:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
        t:ok(plain(f):find(" S", 1, true), "marked S: " .. plain(f))
        t:ok(pcall(f:GetScript("OnClick"), f, "LeftButton") and IB.ClockMode() == "local" and d.infoBarClock == "local", "a click: local, saved")
        for _, b in ipairs(IB.Buttons()) do if b.id == "clock" and b:IsShown() then f = b end end
        t:ok(plain(f):find(" L", 1, true), "marked L: " .. plain(f))
        t:ok(pcall(f:GetScript("OnClick"), f, "LeftButton") and IB.ClockMode() == "both", "again: both")
        t:ok(pcall(f:GetScript("OnClick"), f, "LeftButton") and IB.ClockMode() == "server", "again: server")
        t:ok(pcall(f:GetScript("OnClick"), f, "RightButton") and IB.ClockMode() == "server", "a right-click is its options, not the next time")
        pcall(ns.menu.Close, ns.menu)
        local rows, modes = IB.BarRows(), {}
        for _, r in ipairs(rows) do if r.kind == "clockmode" then modes[r.mode] = r end end
        t:ok(modes.server and modes["local"] and modes.both and modes.server.checked, "the bar's menu has all three, server ticked")
        t:ok(modes.both and pcall(modes.both.func) and IB.ClockMode() == "both", "Both from the menu")
        local okL, lines = pcall(IB.Lines)
        t:ok(okL and table.concat(lines, "\n"):find("clock: mode both", 1, true), "the diagnostics tell the clock")
    end)
end)

-- 26.51.3: "the reputation one just says NA, even though I am tracking a reputation". Newer clients give the
-- watched faction as a table (C_Reputation.GetWatchedFactionData); the bar read only the classic function.
ns:Register("test", "info bar: the watched faction read from C_Reputation's table as from the classic function", function(t)
    local IB = ns.infoBar
    local label = function(n) return n == 5 and "Friendly" or nil end
    local v = IB.RepFromData({ name = "Darnassus", reaction = 5, currentReactionThreshold = 3000,
        nextReactionThreshold = 9000, currentStanding = 4500 }, label)
    t:ok(type(v) == "table" and v.name == "Darnassus" and v.label == "Friendly", "name and standing")
    t:eq(IB.Text("rep", v), "Darnassus 25%", "the share of this standing, as the classic reading")
    t:eq(IB.RepFromData(nil, label), false, "nothing watched: None, not n/a")
    t:eq(IB.RepFromData({}, label), false, "a table without a name: nothing watched")
    t:eq(IB.RepFromData("odd", label), nil, "an answer it can't read: unknown")
    local ok, w = pcall(IB.WatchedFaction)
    t:ok(ok and (w == nil or w == false or type(w) == "table"), "this client's own answer reads")
    t:eq(IB.RawText({ b = 1, a = "x" }), "{a=x b=1}", "a raw answer for the diagnostics, its fields in order")
    local okL, line = pcall(IB.RepLine)
    t:ok(okL and line:find("^rep: ") and line:find("on the bar", 1, true), "the diagnostics' rep line")
end)

ns:Register("test", "click: the minimap buttons' menu: each add-on by name and icon, a row clicks its own button", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    local clicked = {}
    local frame = { GetScript = function(_, s) if s == "OnClick" then return function(_, b) clicked[#clicked + 1] = b end end end }
    with(IB, "AddonButtons", function() return { { name = "AtlasButton", label = "Atlas", icon = "Interface\\Icons\\INV_Misc_Map_01", frame = frame } } end, function()
        local rows = IB.AddonRows()
        local r
        for _, x in ipairs(rows) do if x.kind == "addonButton" then r = x end end
        t:ok(r and r.text:find("Atlas", 1, true) and r.text:find("|T", 1, true), "by name, with its icon")
        t:ok(r and r.tip:find("Opens Atlas's own button", 1, true), "says what a click does")
        t:ok(r and pcall(r.func) and clicked[1] == "LeftButton", "a click on the row clicks that button")
    end)
    with(IB, "AddonButtons", function() return {} end, function()
        local none
        for _, x in ipairs(IB.AddonRows()) do if x.text and x.text:find("None of your", 1, true) then none = x end end
        t:ok(none ~= nil, "none found: the menu says so")
    end)
end)

ns:Register("test", "click: Flow Top Bar's calendar and guild items open the game's own windows; nothing tainted", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    local function secure(name)
        if _G[name] == nil or not issecurevariable then return true end
        return issecurevariable(name) and true or false
    end
    t:ok(secure("ToggleCalendar") and secure("ToggleGuildFrame") and secure("GameTimeFrame") and secure("GuildMicroButton"),
        "Flow assigns none of the game's calendar or guild functions and buttons")
    sandbox(function(_, calls)
        local asked = {}
        with(IB, "CallGame", function(kind, name) asked[#asked + 1] = kind .. " " .. name; return name ~= "GameTimeFrame" end, function()
            t:eq(IB.OpenGameWindow("calendar", false), "ToggleCalendar", "the calendar: its minimap button first, then its toggle")
            t:eq(table.concat(asked, ", "), "click GameTimeFrame, func ToggleCalendar", "in that order")
            asked = {}
            t:eq(IB.OpenGameWindow("guild", false), "ToggleGuildFrame", "the guild window: the game's own toggle")
            t:eq(IB.OpenGameWindow("guild", true), nil, "never in a fight")
            t:ok(calls.said[#calls.said]:find("in a fight", 1, true), "and says so")
            asked = {}
            t:ok(pcall(IB.ClickItem, "calendar", "LeftButton") and asked[1] == "click GameTimeFrame", "a click on the calendar item opens it")
            asked = {}
            t:ok(pcall(IB.ClickItem, "guild", "LeftButton") and asked[1] == "func ToggleGuildFrame", "a click on the guild item opens it")
        end)
        with(IB, "CallGame", function() return false end, function()
            t:eq(IB.OpenGameWindow("guild", false), nil, "none of them here: nothing opened")
            t:ok(calls.said[#calls.said]:find("no guild window", 1, true), "and says so")
        end)
        pcall(ns.menu.Close, ns.menu)
    end)
    t:ok(secure("ToggleCalendar") and secure("ToggleGuildFrame") and secure("GameTimeFrame"), "still the game's own after the clicks")
end)

-- 26.51.5: "each of those little sections has further options".
ns:Register("test", "info bar: an item's own options come first in its menu, then its place, then the bar's", function(t)
    local IB = ns.infoBar
    local rows = IB.ItemRows("flowtestmenu")
    t:ok(rows[1] and rows[1].title and rows[1].text == "Menu (test)", "under the item's name")
    t:ok(rows[2] and rows[2].kind == "own", "its own option first; the one that failed is left out")
    local kinds = {}
    for _, r in ipairs(rows) do if r.kind then kinds[r.kind] = true end end
    t:ok(kinds.label and kinds.remove and kinds.dock and kinds.clockmode, "then its label and place, then the bar's own options")
    local function has(id, kind)
        for _, r in ipairs(IB.ItemRows(id)) do if r.kind == kind then return true end end
        return false
    end
    t:ok(has("bags", "bagSlots") and has("bags", "fold"), "the bags: bag slots and the game's bag bar")
    t:ok(has("hearth", "hearthNone") or has("hearth", "hearthPick"), "the hearthstone: which to use")
    t:ok(has("durability", "warnAt"), "durability: when to warn")
end)

ns:Register("test", "info bar: the bag slots strip: the backpack, four slots, the profession pouch, the keyring; a click puts a bag on or opens it", function(t)
    local IB = ns.infoBar
    t:eq(table.concat(IB.StripBags(5, -1), " "), "0 1 2 3 4 5 -1", "with a pouch and a keyring")
    t:eq(table.concat(IB.StripBags(nil, -2), " "), "0 1 2 3 4 -2", "a game with no pouch")
    t:eq(#IB.StripBags(5, nil), 6, "the keyring not shown")
    t:eq(#IB.StripBags(nil, nil), 5, "neither")
    t:eq(IB.SlotClick(2, true), "put", "a bag on the cursor goes into the slot")
    t:eq(IB.SlotClick(2, false), "open", "else the bag opens")
    t:eq(IB.SlotClick(0, true), "open", "the backpack can't be swapped")
    t:ok(type(IB.BagInvSlot(1)) == "number", "a bag slot's equipment slot")
    local icon, lines = IB.SlotLook(0)
    t:ok(icon and lines and lines[1] == "Backpack", "the backpack says what it is")
end)

-- 26.52.75: "it should show the profession pouch too. And maybe even the key ring".
ns:Register("test", "info bar: the pouch's and the keyring's numbers are the game's own; only bags that come off are swapped", function(t)
    local IB = ns.infoBar
    t:eq(IB.KeyringBag(-1, { Keyring = -3 }), -1, "the keyring: the game's own constant")
    t:eq(IB.KeyringBag(nil, { Keyring = -3 }), -3, "else its list of bags")
    t:eq(IB.KeyringBag(nil, {}), nil, "a list with no keyring: this game has none")
    t:eq(IB.KeyringBag(nil, nil), -2, "no list at all: classic's number")
    t:eq(IB.PouchBag(false, { ReagentBag = 5 }, 4), nil, "no pouch slot in this game: none")
    t:eq(IB.PouchBag(true, { ReagentBag = 7 }, 4), 7, "the game's number")
    t:eq(IB.PouchBag(true, nil, 4), 5, "else the slot after the bags")
    t:ok(IB.Swappable(1, 5) and IB.Swappable(4, nil) and IB.Swappable(5, 5), "the four bags and the pouch come off")
    t:ok(not IB.Swappable(0, 5) and not IB.Swappable(5, nil) and not IB.Swappable(-1, 5) and not IB.Swappable(nil, 5), "nothing else does")
    t:ok(IB.KeyringHere({ toggle = true }), "a keyring: a game with ToggleKeyRing")
    t:ok(IB.KeyringHere({ bag = -1, open = true, button = true }), "or a keyring button and ToggleBag")
    t:ok(not IB.KeyringHere({ bag = -1, open = true, button = true, should = false }), "not where the game says it shows none")
    t:ok(not IB.KeyringHere({ open = true, button = true }), "nor without its number")
    with(IB, "POUCH", 5, function()
        t:eq(IB.SlotClick(5, true), "put", "a profession bag on the cursor goes into the pouch slot")
        t:eq(IB.SlotClick(5, false), "open", "else the pouch opens")
        t:eq(IB.SlotClick(IB.KEYRING, true), "open", "the keyring only opens")
        with(IB, "BagInvSlot", function() return nil end, function()
            t:ok(IB.BagCall("pick", 5) == false and IB.BagCall("put", 5) == false, "its slot not known: no guess, nothing moved")
            local icon, lines = IB.SlotLook(5)
            t:ok(icon == IB.EMPTY_BAG and lines and lines[1] == "Empty profession pouch slot", "empty: it says what it is")
        end)
        t:ok(IB.BagInvSlot(5) ~= 24, "never counted on from the four bags' numbers")
    end)
    t:eq(IB.BagInvSlot(0), nil, "the backpack has no slot to take it from")
end)

ns:Register("test", "info bar: the keyring opens by the first way that works, and says so in words when none does", function(t)
    local IB = ns.infoBar
    local had = IB.keyringLast
    sandbox(function(_, calls)
        local up, ran = false, {}
        local function flips(name) return function(arg) ran[#ran + 1] = name .. tostring(arg or ""); up = not up end end
        local function still(name) return function() ran[#ran + 1] = name end end
        local function try(ways, on, asked)
            ran, up = {}, false
            local n = #calls.said
            local way
            with(IB, "KeyringWays", function() return ways end, function()
                with(IB, "KeyringUp", asked or function() return up end, function()
                    with(IB, "KeyringOn", function() return on end, function() way = IB.OpenKeyring() end)
                end)
            end)
            return way, table.concat(ran, ","), calls.said[n + 1]
        end
        local way, did, said = try({ { "A", flips("A") }, { "B", flips("B"), -1 } }, true)
        t:ok(way == "A" and did == "A" and not said, "the first worked: the second isn't called, nothing is said")
        way, did = try({ { "A", nil }, { "B", flips("B"), -1 } }, true)
        t:ok(way == "B" and did == "B-1", "not in this game: the next one, with the keyring's number")
        t:ok(IB.keyringLast.tried[1]:find("not in this game", 1, true) and IB.keyringLast.tried[2]:find("up after", 1, true), "both on record")
        way = try({ { "A", function() error("no") end }, { "B", flips("B"), -1 } }, true)
        t:eq(way, "B", "one that errors: the next one")
        way, did, said = try({ { "A", still("A") }, { "B", still("B"), -1 } }, false)
        t:ok(way == nil and did == "A,B" and said and said:find("had a key", 1, true), "no key yet: it says why")
        way, _, said = try({ { "A", still("A") } }, true)
        t:ok(way == nil and said and said:find("didn't open", 1, true), "ran and nothing showed: it says so")
        way, _, said = try({ { "A", nil } }, nil)
        t:ok(way == nil and said and said:find("no way to open", 1, true), "no way in: it says so")
        way, did, said = try({ { "A", still("A") }, { "B", still("B") } }, nil, function() return nil end)
        t:ok(way == "A" and did == "A" and not said, "the game can't be asked: one call, never two (the second would close it)")
        t:ok(IB.KeyringLine():find("last tried at", 1, true) ~= nil, "the diagnostics say what was tried")
    end)
    IB.keyringLast = had
end)

ns:Register("test", "click: the bag item's Show the keyring and Open the keyring; the pouch and the keyring on the strip", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    local function secure(name)
        if _G[name] == nil or not issecurevariable then return true end
        return issecurevariable(name) and true or false
    end
    local function row(kind)
        for _, r in ipairs(IB.ItemRows("bags")) do if r.kind == kind then return r end end
        return nil
    end
    local function slot(bag)
        local strip = IB.BagSlotStrip()
        for _, b in ipairs(strip and strip.buttons or {}) do if b:IsShown() and b.bag == bag then return b end end
        return nil
    end
    sandbox(function(d)
        local done = {}
        with(IB, "BagCall", function(kind, bag) done[#done + 1] = kind .. " " .. tostring(bag); return true end, function()
        with(IB, "POUCH", 5, function() with(IB, "KEYRING", -1, function()
            with(IB, "HasKeyring", function() return false end, function()
                t:ok(row("keyring") == nil and row("openKeyring") == nil, "a game with no keyring: no rows for it")
            end)
            with(IB, "HasKeyring", function() return true end, function()
                d.infoBar, d.infoBarMetrics = true, "bags clock"
                t:ok(pcall(IB.Refresh), "the bar with the bag item")
                local r = row("keyring")
                t:ok(r and not r.checked and pcall(r.func) and IB.BagSlotsOn() and IB.KeyringShown(), "Show the keyring: the strip comes up with it")
                local pouch, keys = slot(5), slot(-1)
                t:ok(pouch and keys, "the pouch and the keyring are on the strip")
                if pouch and keys then
                    t:ok(pcall(pouch:GetScript("OnClick"), pouch, "LeftButton") and done[#done] == "open 5", "a click opens the pouch")
                    t:ok(pcall(pouch:GetScript("OnReceiveDrag"), pouch) and done[#done] == "put 5", "a profession bag dropped on it goes on")
                    t:ok(pcall(pouch:GetScript("OnDragStart"), pouch) and done[#done] == "pick 5", "dragged off: onto the cursor")
                    t:ok(pcall(keys:GetScript("OnClick"), keys, "LeftButton") and done[#done] == "open -1", "a click opens the keyring")
                    local n = #done
                    t:ok(pcall(keys:GetScript("OnDragStart"), keys) and pcall(keys:GetScript("OnReceiveDrag"), keys) and #done == n, "the keyring can't be dragged off")
                    for _, b in ipairs({ pouch, keys }) do
                        t:ok(pcall(b:GetScript("OnEnter"), b) and pcall(b:GetScript("OnLeave"), b), "its tooltip")
                    end
                    -- A pouch put on or taken off: the strip is drawn again with what the game shows then.
                    local empty, worn = IB.EMPTY_BAG, "Interface\\Icons\\INV_Misc_Bag_10"
                    local look = worn
                    with(IB, "SlotLook", function() return look, { "x" } end, function()
                        local drew = {}
                        with(pouch.icon or pouch, "SetTexture", function(_, tex) drew[#drew + 1] = tex end, function()
                            IB.DrawBagSlots()
                            look = empty
                            IB.DrawBagSlots()
                        end)
                        t:ok(drew[1] == worn and drew[#drew] == empty, "put on, taken off: drawn as it is")
                    end)
                end
                r = row("keyring")
                t:ok(r and r.checked and pcall(r.func) and not IB.KeyringShown() and slot(-1) == nil and slot(5) ~= nil, "unticked: the keyring goes, the rest stays")
                t:ok(d.infoBarKeyring == false, "and it's remembered")
                local opened = 0
                with(IB, "OpenKeyring", function() opened = opened + 1 return "ToggleBag" end, function()
                    local o = row("openKeyring")
                    t:ok(o and pcall(o.func) and opened == 1, "Open the keyring opens it, on the strip or not")
                    t:eq(IB.OpenBags(true), "ToggleBag", "Shift-click on the item goes the same way")
                    t:eq(opened, 2, "through the one function")
                end)
            end)
        end) end)
        end)
    end)
    t:ok(secure("ToggleBag") and secure("IsBagOpen") and secure("KeyRingButton") and secure("CharacterReagentBag0Slot") and secure("PutItemInBag"),
        "the game's own functions and buttons are untouched")
end)

ns:Register("test", "click: the bag item's Show bag slots and Hide the game's bag bar; swaps only out of a fight; nothing tainted", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    local function secure(name)
        if _G[name] == nil or not issecurevariable then return true end
        return issecurevariable(name) and true or false
    end
    sandbox(function(d, calls)
        local done = {}
        with(IB, "BagCall", function(kind, bag) done[#done + 1] = kind .. " " .. tostring(bag); return true end, function()
            with(ns.bagSlots, "OnCursor", function() return nil end, function()
                t:eq(IB.BagAction("put", 2, true), nil, "no swap in a fight")
                t:ok(calls.said[#calls.said]:find("after the fight", 1, true), "and says so")
            end)
            t:eq(IB.BagAction("open", 2, true), "open", "a bag still opens in one")
            t:eq(IB.BagAction("pick", 3, false), "pick", "out of a fight: the bag onto the cursor")
            done = {}
            d.infoBar, d.infoBarMetrics = true, "bags clock"
            t:ok(pcall(IB.Refresh), "the bar with the bag item")
            local row
            for _, r in ipairs(IB.ItemRows("bags")) do if r.kind == "bagSlots" then row = r end end
            t:ok(row and not row.checked and pcall(row.func) and IB.BagSlotsOn(), "Show bag slots: on")
            local strip = IB.BagSlotStrip()
            t:ok(strip and strip:IsShown(), "the strip is up")
            local b1
            for _, b in ipairs(strip and strip.buttons or {}) do if b:IsShown() and b.bag == 1 then b1 = b end end
            t:ok(b1 ~= nil, "with bag slot 1")
            if b1 then
                t:ok(pcall(b1:GetScript("OnClick"), b1, "LeftButton") and done[#done] == "open 1", "a click opens that bag")
                t:ok(pcall(b1:GetScript("OnReceiveDrag"), b1) and done[#done] == "put 1", "a bag dropped on it goes on")
                t:ok(pcall(b1:GetScript("OnDragStart"), b1) and done[#done] == "pick 1", "dragged off: onto the cursor")
                t:ok(pcall(b1:GetScript("OnEnter"), b1) and pcall(b1:GetScript("OnLeave"), b1), "its tooltip")
            end
            t:ok(row and pcall(row.func) and not IB.BagSlotsOn() and not strip:IsShown(), "off: the strip goes")
            local fold
            for _, r in ipairs(IB.ItemRows("bags")) do if r.kind == "fold" then fold = r end end
            t:ok(fold and pcall(fold.func) and IB.FoldOn() and calls.fold[#calls.fold] == true, "Hide the game's bag bar: faded")
            t:ok(fold and pcall(fold.func) and not IB.FoldOn() and calls.fold[#calls.fold] == false, "off: back")
        end)
    end)
    t:ok(secure("PutItemInBag") and secure("PickupBagFromSlot") and secure("ToggleBag") and secure("MainMenuBarBackpackButton")
        and secure("CharacterBag0Slot") and secure("BagsBar"), "the game's bag functions and buttons are still its own")
end)

ns:Register("test", "info bar: the hearth item's icon is a secure button of its own, set out of a fight only", function(t)
    local IB = ns.infoBar
    t:eq(IB.HearthPick({ "item:6948", "spell:556" }, "spell:556"), "spell:556", "the one you chose")
    t:eq(IB.HearthPick({ "item:6948" }, "spell:556"), "item:6948", "chosen but not yours: the first you have")
    t:eq(IB.HearthPick({}, "item:6948"), nil, "none: nothing")
    local a = IB.HearthAttrs("item:6948")
    t:ok(a and a.type1 == "item" and a.item == "item:6948" and a.type == nil, "the left button uses the item, never a macro")
    t:eq(IB.HearthAttrs("item:6948", true).item, "Hearthstone", "by name when Flow found it by name")
    t:eq(IB.HearthAttrs("spell:556").type1, "spell", "a hearth spell is cast")
    t:eq(IB.PlaceHearth(true), "later", "never moved in a fight")
end)

ns:Register("test", "click: the hearth item's icon: its button sits over it; a right-click gives the options", function(t)
    local IB = ns.infoBar
    if InCombatLockdown() then return end
    sandbox(function(d)
        d.infoBar, d.infoBarMetrics = true, "hearth clock"
        t:ok(pcall(IB.Refresh), "the bar with the hearth item")
        local placed = IB.PlaceHearth(false)
        local hb = IB.HearthButton()
        if IB.HearthChoice() then
            t:ok(placed == true and hb and hb:IsShown(), "you carry one: the button is over its icon")
            t:ok(hb and hb:IsProtected(), "a secure button (only it may use an item)")
            t:ok(hb and hb:GetAttribute("type1") ~= nil and hb:GetAttribute("type") == nil, "its left button only")
            local opened
            with(IB, "OpenItemMenu", function(id) opened = id end, function()
                t:ok(hb and pcall(hb:GetScript("PostClick"), hb, "RightButton", false), "a right-click is no error")
            end)
            t:eq(opened, "hearth", "it opens the item's options")
            t:ok(hb and pcall(hb:GetScript("OnEnter"), hb) and pcall(hb:GetScript("OnLeave"), hb), "its tooltip")
        else
            t:ok(placed == false and not (hb and hb:IsShown()), "none in your bags: no button")
        end
        local row
        for _, r in ipairs(IB.ItemRows("hearth")) do if r.kind == "hearthPick" or r.kind == "hearthNone" then row = r end end
        t:ok(row ~= nil, "its options say which it uses")
        if row and row.kind == "hearthPick" then t:ok(pcall(row.func) and d.infoBarHearth == row.key, "a choice is kept") end
        d.infoBar = false
        pcall(IB.Refresh)
        t:ok(not (hb and hb:IsShown()), "the bar off: the button goes")
    end)
end)

ns:Register("test", "info bar: durability lists every worn item worst first, a repair estimate and when Flow warns", function(t)
    local IB, R = ns.infoBar, ns.repair
    local gear = { [1] = { 50, 100 }, [5] = { 19, 100 }, [16] = { 60, 60 }, [7] = { 0, 0 } }
    local read = function(s) local g = gear[s]; if g then return g[1], g[2] end end
    local slots = R.Slots(read)
    t:eq(#slots, 3, "only items with durability")
    t:ok(slots[1].slot == 5 and slots[2].slot == 1 and slots[3].slot == 16, "worst first")
    t:eq(R.Missing(read), 131, "the points missing")
    t:eq(R.Rate(2620, 131), 20, "what a repairer asked, per point")
    t:eq(R.Rate(0, 131), nil, "nothing asked: nothing learned")
    t:eq(R.Estimate(20, 10), 200, "the estimate now")
    t:eq(R.Estimate(nil, 10), nil, "no repairer seen yet: none")
    local lines = IB.DurabilityLines(slots, 2620, 0.2)
    t:eq(lines[1], "Chest: 19%", "the worst first, by slot name")
    t:ok(table.concat(lines, "\n"):find("Repair: about", 1, true), "the estimate")
    t:eq(lines[#lines], "Flow warns under 20%", "when Flow warns")
    lines = IB.DurabilityLines(slots, nil, nil)
    t:ok(table.concat(lines, "\n"):find("shown at a repairer", 1, true) and lines[#lines] == "Flow doesn't warn",
        "no repairer seen: said where; warning off: said so")
end)

ns:Register("test", "click: the durability item's Warn under and Don't warn", function(t)
    local IB, R = ns.infoBar, ns.repair
    if not (ns.db and ns.db.sell) then return end
    local at, warn = ns.db.sell.repairAt, ns.db.sell.repairWarn
    local ok, err = pcall(function()
        local rows = {}
        for _, r in ipairs(IB.ItemRows("durability")) do if r.kind == "warnAt" then rows[#rows + 1] = r end end
        t:eq(#rows, #R.WARN_AT + 1, "a choice a share, and Don't warn")
        local thirty
        for _, r in ipairs(rows) do if r.share == 0.3 then thirty = r end end
        t:ok(thirty and pcall(thirty.func) and math.abs(R.Threshold() - 0.3) < 0.001 and R:On(), "Warn under 30%")
        t:ok(pcall(rows[#rows].func) and not R:On(), "Don't warn")
    end)
    ns.db.sell.repairAt, ns.db.sell.repairWarn = at, warn
    pcall(R.SetWarn, warn ~= false)
    ns.db.sell.repairAt, ns.db.sell.repairWarn = at, warn
    if not ok then error(err, 0) end
end)

ns:Register("test", "click: Flow Top Bar's friends item opens the friends list and names who is online; nothing tainted", function(t)
    local IB = ns.infoBar
    t:eq(IB.FriendLine("Ann", 35, "Druid", "Ashenvale"), "Ann (35 Druid), Ashenvale", "name, level, class, where")
    t:eq(IB.FriendLine("Bo"), "Bo", "just a name")
    t:eq(IB.FriendLine(nil), nil, "no name: no line")
    t:ok(pcall(IB.OnlineFriends), "this client's list reads")
    if InCombatLockdown() then return end
    sandbox(function()
        local asked = {}
        with(IB, "CallGame", function(kind, name) asked[#asked + 1] = kind .. " " .. name; return true end, function()
            t:eq(IB.OpenGameWindow("friends", false), "ToggleFriendsFrame", "the game's own toggle")
            asked = {}
            t:ok(pcall(IB.ClickItem, "friends", "LeftButton") and asked[1] == "func ToggleFriendsFrame", "a click on the item opens it")
        end)
        pcall(ns.menu.Close, ns.menu)
    end)
    t:ok(not issecurevariable or _G.ToggleFriendsFrame == nil or issecurevariable("ToggleFriendsFrame"), "still the game's own")
end)
