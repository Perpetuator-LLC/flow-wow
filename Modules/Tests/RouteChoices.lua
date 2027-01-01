-- Self-tests for what you chose for the route, and when, and the filter that left next to nothing of it (Nav/RouteChoices.lua, 26.53.240).

local _, ns = ...
local with = ns.tests.With
local RC = ns.routeChoices

local function choices(o)
    local s = { kinds = { ["new quests"] = true, ["current quests"] = true, training = true, bank = true }, zones = { [45] = true }, runs = {}, choice = { order = "distance", custom = "" } }
    for k, v in pairs(o or {}) do s[k] = v end
    return s
end
local function name(z) return z == 45 and "Arathi Highlands" or z == 33 and "Stranglethorn Vale" or "?" end
local function words(now, was) return table.concat(RC.Words(was or choices(), now, name), " / ") end

ns:Register("test", "route choices: a tick, a zone, a run and a mode are each said in words", function(t)
    t:eq(words(choices()), "", "nothing changed: nothing said")
    t:eq(words(choices({ kinds = { ["new quests"] = false, ["current quests"] = true, training = true, bank = true } })), "Route includes unticked: new quests", "a kind")
    t:eq(words(choices({ kinds = {} })), "Route includes unticked: bank, current quests and 2 more", "all of them at once")
    t:eq(words(choices({ zones = { [33] = true } })), "zone ticked: Stranglethorn Vale / zone unticked: Arathi Highlands", "the zones")
    t:eq(words(choices({ zones = {} })), "zone unticked: Arathi Highlands", "no zone left")
    t:eq(words(choices({ runs = { ["gnomeregan:"] = "Gnomeregan" } })), "dungeon run ticked: Gnomeregan", "a run ticked")
    t:eq(words(choices(), choices({ runs = { ["gnomeregan:"] = "Gnomeregan" } })), "dungeon run unticked: Gnomeregan", "and taken off")
    t:eq(words(choices({ choice = { order = "distance", custom = "", mode = "auto" } })), "you turned Auto on", "a mode")
    t:eq(words(choices({ choice = { order = "xphour", custom = "" } })), "you chose another order (xphour)", "the order")
end)

ns:Register("test", "route choices: a change of first step names what you chose in the seconds before it", function(t)
    local RW, now = ns.routeWatch, choices()
    with(RW, "recordInTests", true, function() with(RC, "Now", function() return now end, function() with(RC, "list", {}, function() with(RC, "was", nil, function()
        RC.Mark()
        t:eq(#RC.list, 0, "the first look: nothing to compare with")
        now = choices({ kinds = {} })
        RC.Mark()
        RC.Mark()
        t:eq(#RC.list, 1, "a change is noted once")
        local at = RC.list[1].t
        t:ok((RC.Before(at + 5) or ""):find("Route includes unticked: bank, current quests and 2 more", 1, true) ~= nil, "named 5 s later")
        t:ok((RC.Before(at + 5) or ""):find("^%d+:%d+:%d+ ") ~= nil, "with its time to the second: " .. tostring(RC.Before(at + 5)))
        t:eq(RC.Before(at + RC.JUST + 1), nil, "not long after")
        t:ok((RW.MoreLine({ chose = "12:39:52 zone unticked: X" }) or ""):find("just before: 12:39:52 zone unticked: X", 1, true) ~= nil, "on the change's own line")
        for i = 1, RC.KEEP + 5 do now = choices({ zones = { [i] = true } }); RC.Mark() end
        t:ok(#RC.list <= RC.KEEP, "a short list")
        t:ok(table.concat(RC.Lines(), "\n"):find("what was chosen for the route this session", 1, true) ~= nil, "in the diagnostics")
    end) end) end) end)
    with(RC, "Now", function() error("made up") end, function() with(RW, "recordInTests", true, function() with(ns.problems, "Note", function() end, function()
        t:runs("an error of its own stops no click", RC.Mark)
    end) end) end)
end)

ns:Register("test", "route choices: a look at the choices as they are", function(t)
    local N, nav = ns.nav, ns.db.nav
    with(nav, "dungeonRun", { key = "a:", name = "Alpha", also = { ["b:"] = { name = "Beta" } } }, function() with(nav, "zonesOn", { [45] = true }, function()
        local was = RC.Now()
        t:ok(was.runs["a:"] == "Alpha" and was.runs["b:"] == "Beta" and was.zones[45] == true, "your runs and zones")
        with(N, "YourTick", function() return false end, function() with(nav, "dungeonRun", nil, function()
            local line = table.concat(RC.Words(was, RC.Now(), name), " / ")
            t:ok(line:find("Route includes unticked:", 1, true) ~= nil and line:find("dungeon run unticked: Alpha, Beta", 1, true) ~= nil, line)
        end) end)
    end) end)
end)

local function off(n, stage, into)
    into = into or {}
    for i = 1, n do into[stage .. i] = { stage = stage, goal = { key = stage .. i } } end
    return into
end
ns:Register("test", "route choices: the filter that left next to nothing is named, in one line", function(t)
    local J = RC.Judge
    local c = J(1, off(36, "kinds"))
    t:eq(c and c.words, "36 steps are off: their kinds are unticked", "1 January: one step left of 37")
    t:eq((J(0, off(20, "zones")) or {}).stage, "zones", "no zone ticked")
    t:eq((J(1, off(20, "run")) or {}).stage, "run", "only the dungeon run")
    t:eq(J(3, off(36, "kinds")), nil, "three steps: a route")
    t:eq(J(1, off(4, "kinds")), nil, "few were cut: a short route, no more")
    t:eq(J(1, off(36, "custom")), nil, "a custom route says its name already")
    t:eq(J(1, off(40, "custom", off(12, "kinds"))), nil, "it's the custom route's doing")
    t:eq((J(1, off(12, "kinds", off(30, "zones"))) or {}).stage, "zones", "of two, the one that took more")
end)

ns:Register("test", "click: the line that names the filter stands on the Flow Tracker and opens its ticks", function(t)
    local M, opened = ns.menu, nil
    with(RC, "cut", RC.Judge(1, off(36, "kinds")), function()
        local row = RC.Row()
        t:ok(row and row.text:find("36 steps are off", 1, true) ~= nil and row.tip[2] ~= nil, "the row and its tooltip")
        t:eq(RC.Line(), "36 steps are off: their kinds are unticked", "the map's title has it too")
        for stage, f in pairs(RC.FILTERS) do
            if f.open then
                with(RC, "cut", { stage = stage, n = 20, left = 0, words = "x" }, function() with(M, "Open", function(_, items) opened = items end, function()
                    opened = nil
                    t:ok(ns.routeTracker.ClickEntry({ entry = RC.Row() }, "LeftButton"), stage .. ": the click")
                    t:ok(type(opened) == "table" and #opened > 0, stage .. ": opens its menu")
                end) end)
            end
        end
    end)
    with(RC, "cut", nil, function() t:ok(RC.Row() == nil and RC.Line() == nil, "nothing cut: no line") end)
end)
