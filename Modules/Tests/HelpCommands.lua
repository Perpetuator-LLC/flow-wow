-- Self-tests for /flow help's text (0.35.953, Help.lua). An index of every command against the
-- help found none it names that doesn't exist, 46 a player may want that it never named, and two
-- lines that had gone stale. These keep the first true and check the new "More commands" topic.

local _, ns = ...

ns:Register("test", "help: every /flow command a help line names exists", function(t)
    local seen, unknown = 0, {}
    for _, topic in ns:Each("help") do
        for _, line in ipairs(topic.lines or {}) do
            for word in tostring(line):gmatch("/flow ([a-z][a-z0-9]*)") do
                seen = seen + 1
                if not ns.commands[word] then unknown[#unknown + 1] = word end
            end
        end
    end
    t:ok(seen > 50, "the help names commands at all (" .. seen .. ")")
    t:eq(table.concat(unknown, " "), "", "no help line names a command that doesn't exist")
end)

ns:Register("test", "help: More commands lists the ones no other topic had", function(t)
    local more = ns:Get("help", "more")
    t:ok(more and more.title == "More commands", "the topic is registered")
    local text = table.concat((more and more.lines) or {}, " ")
    for _, word in ipairs({ "jobs", "zones", "accept", "turnin", "dungeons", "find", "market", "threat", "feedback" }) do
        t:ok(text:find("/flow " .. word, 1, true) ~= nil, "/flow " .. word .. " is named")
        t:ok(ns.commands[word] ~= nil, "/flow " .. word .. " exists")
    end
end)
