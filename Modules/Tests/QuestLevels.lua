-- Self-tests: the game's own quest levels beside the quest data's (0.35.848). Same harness as
-- Modules/Tests.lua; everything they stand in for is Flow's own, and put back.
--
-- "One of the three is level 35, three above me": the quest data said 33 for both quests Flow grouped
-- there. The export now carries the game's level for each quest in your log, and route-check sets the
-- two side by side, so a report like that is answered by the game, not by memory.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "export: each quest in your log says the game's own level for it", function(t)
    local X = ns.export
    local log = { { id = 987654701, title = "A Test Sceptre", level = 35, objectives = { { text = "0/1 Sceptre", finished = false } } },
                  { id = 987654702, title = "A Test Without A Level", objectives = {} } }
    local lines
    with(ns.quests, "LogEntries", function() return log end, function()
        local ok, l = pcall(X.Lines)
        lines = ok and l or nil
    end)
    t:ok(type(lines) == "table", "the export builds")
    local got = {}
    for _, l in ipairs(lines or {}) do
        local rec = X.Parse(l)
        if rec and rec.kind == "quest" then got[tonumber(rec.id)] = rec end
    end
    t:eq(got[987654701] and got[987654701].glevel, "35", "the game's level, as glevel")
    t:ok(got[987654702] and got[987654702].glevel == nil, "none known: the field left out")
    t:eq(got[987654701] and got[987654701].title, "A Test Sceptre", "the title still comes last")
end)
