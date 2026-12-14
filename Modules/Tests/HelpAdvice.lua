-- Self-tests for the review fixes on pull requests 62 and 72: what /flow spec says in both cases
-- (ns.SpecLines), help lines the chat window would garble (ns.HelpGarbled), and Flow Improvements on or
-- off (Adv.Defaults, Adv.Enabled, its tick). Same harness as Modules/Tests.lua; ns.db.advisor.enabled is
-- put back, and only Flow's own functions are stood in for.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

ns:Register("test", "spec: /flow spec ends with the line about /flow talents, your own spec or the recommended one", function(t)
    local d = {
        leveling = { role = "dps", why = { "kills fastest", "little downtime" } },
        specs = { dps = { name = "Retribution" }, tank = { name = "Protection" }, heal = { name = "Holy" } },
    }
    local function has(lines, words)
        for _, l in ipairs(lines) do if l:find(words, 1, true) then return true end end
        return false
    end
    -- The recommended one.
    local rec = ns.SpecLines(d, "dps", "class", true)
    t:ok(rec[1]:find("recommended levelling spec", 1, true) ~= nil and rec[1]:find("Retribution", 1, true) ~= nil, "the recommended spec leads: " .. tostring(rec[1]))
    t:ok(has(rec, "  - kills fastest") and has(rec, "  - little downtime"), "with why")
    t:ok(rec[#rec]:find("Point by point: /flow talents", 1, true) ~= nil, "and the talents line last")
    -- Your own spec, another role.
    local own = ns.SpecLines(d, "tank", "chosen", true)
    t:ok(own[1]:find("your spec", 1, true) ~= nil and own[1]:find("Protection", 1, true) ~= nil and own[1]:find("your choice", 1, true) ~= nil,
        "your own spec leads: " .. tostring(own[1]))
    t:ok(has(own, "Fastest solo levelling would be Retribution (DPS)"), "the recommended one is a note")
    t:ok(not has(own, "kills fastest"), "without its reasons")
    t:ok(own[#own]:find("Point by point: /flow talents", 1, true) ~= nil, "and the talents line is there too (it had been dropped)")
    t:ok(ns.SpecLines(d, "heal", "talents", true)[1]:find("your talents", 1, true) ~= nil, "from your talents: it says so")
    -- No build for the class: the other talents line, in both cases.
    t:ok(ns.SpecLines(d, "dps", "class", false)[4]:find("no point-by-point build", 1, true) ~= nil, "no build: said, recommended")
    t:ok(ns.SpecLines(d, "tank", "talents", false)[3]:find("no point-by-point build", 1, true) ~= nil, "no build: said, your own")
    -- A role the class has no spec for is the recommended case; no class data says so.
    t:ok(ns.SpecLines(d, "other", "chosen", true)[1]:find("recommended", 1, true) ~= nil, "a role with no spec: the recommended one")
    t:eq(#ns.SpecLines(nil, "dps", "class", true), 1, "no class data: one line")
    for _, l in ipairs(own) do t:eq(ns.HelpGarbled(l), nil, "nothing the chat window garbles: " .. l) end
    for _, l in ipairs(rec) do t:eq(ns.HelpGarbled(l), nil, "nothing the chat window garbles: " .. l) end
    t:ok(type(ns.commands.spec) == "function", "/flow spec")
end)

ns:Register("test", "help: no line has a pipe the chat window reads as a code (dps|heal|tank)", function(t)
    local G = ns.HelpGarbled
    t:ok(G("/flow spec dps|heal|tank") ~= nil, "dps|heal|tank: |h and |t are codes")
    t:ok(G("/flow x on|off|reset") ~= nil, "on|off|reset: |r ends a colour")
    t:ok(G("/flow nav include all|none") ~= nil, "all|none: |n is a line break")
    t:ok(G("add <name> test|control <item>") ~= nil, "test|control: |c starts a colour")
    t:eq(G("/flow spec dps, heal, tank or auto"), nil, "commas and or: fine")
    t:eq(G("/flow gear on/off"), nil, "a slash: fine")
    t:eq(G("/flow x on|off"), nil, "a pipe before another letter is no code")
    t:eq(G("Hold |cffffd200Ctrl|r and drag"), nil, "a real colour and its end: fine")
    t:eq(G("|cff888888(a |cffffd200b|r c)|r"), nil, "one colour inside another: fine")
    t:eq(G("|TInterface\\Icons\\X:14:14|t a spell"), nil, "a picture: fine")
    t:eq(G("|cffffffff|Hitem:6948::::::::|h[Hearthstone]|h|r"), nil, "an item link: fine")
    t:eq(G("a || b"), nil, "a doubled pipe is a pipe")
    t:ok(G("|cffffd200Ctrl|r on|reset") ~= nil, "a colour doesn't hide a garbling pipe after it")
    t:eq(G(nil), nil, "nothing: nothing")
    -- Every help line Flow has, whichever file registered it.
    local topics, lines = 0, 0
    for key, topic in ns:Each("help") do
        topics = topics + 1
        t:eq(G(topic.title), nil, "the title of " .. tostring(key))
        for _, l in ipairs(topic.lines or {}) do
            lines = lines + 1
            local bad = G(l)
            t:ok(bad == nil, "help \"" .. tostring(key) .. "\": \"" .. tostring(bad) .. "\" would garble; write the choices with a comma, / or \"or\"")
        end
    end
    t:ok(topics > 5 and lines > 20, "the help was walked: " .. topics .. " topics, " .. lines .. " lines")
end)

ns:Register("test", "Flow Improvements: on unless you turned it off; off, nothing is said by itself and /flow advice still answers", function(t)
    local Adv = ns.advisor
    -- A save that never chose is on; a choice stays; pull request 72's one-time switch-off leaves no mark.
    local fresh = Adv.Defaults(nil)
    t:eq(fresh.enabled, true, "an empty save: on")
    t:ok(type(fresh.hidden) == "table", "with its hidden list")
    t:eq(Adv.Defaults({ enabled = false }).enabled, false, "turned off: stays off")
    t:eq(Adv.Defaults({ enabled = true }).enabled, true, "on: stays on")
    local old = Adv.Defaults({ enabled = false, offByDefault = true, hidden = { a = 1 } })
    t:ok(old.offByDefault == nil and old.hidden.a == 1, "the old mark is dropped, what you hid is kept")
    -- What's said: one made-up improvement, listened to through Flow's own print functions.
    local item = { text = "Flow test improvement " .. tostring(GetTime()), importance = 1 }
    local second = { text = item.text .. " (on)", importance = 1 }   -- (one not said yet, for the runs with it on)
    local heads, said = 0, 0
    local function run(on, auto, what)
        heads, said = 0, 0
        with(ns.db.advisor, "enabled", on, function()
        with(Adv, "Shown", function() return { what or item }, {} end, function()
        with(ns, "Print", function() heads = heads + 1 end, function()
        with(Adv, "Say", function() said = said + 1 end, function()
            Adv:Print(3, auto)
        end) end) end) end)
    end
    run(false, true)
    t:ok(heads == 0 and said == 0, "off: nothing said by itself (login, a level)")
    t:eq(Adv.SaidRecently(item.text), false, "and it isn't noted as said")
    run(false, false)
    t:ok(heads == 1 and said == 1, "off: /flow advice still prints the list")
    run(true, true, second)
    t:ok(heads == 1 and said == 1, "on: said by itself")
    run(true, true, second)
    t:ok(heads == 0 and said == 0, "and not twice in a row")
end)

ns:Register("test", "click: the Flow Improvements tick and /flow advice on, off are one switch", function(t)
    local Adv, S = ns.advisor, ns.settings
    local def
    for _, d in ipairs(S.extraChecks or {}) do
        if d.label == "Flow Improvements: the ! button and its list in chat" then def = d end
    end
    t:ok(def ~= nil, "the tick is in Flow Settings")
    if not def then return end
    t:ok(S.InWindow(def, "improvements"), "and in the ! button's own menu")
    local was = ns.db.advisor.enabled
    local ok, err = pcall(def.set, false)
    t:ok(ok, "unticking runs" .. (ok and "" or (": " .. tostring(err))))
    t:ok(def.get() == false and Adv.Enabled() == false and ns.db.advisor.enabled == false, "off")
    ok, err = pcall(def.set, true)
    t:ok(ok and def.get() == true and ns.db.advisor.enabled == true, "ticking it: on" .. (ok and "" or (": " .. tostring(err))))
    -- The command moves the tick, and the menu's row shows it.
    with(ns, "Print", function() end, function()
        t:ok(pcall(ns.commands.advice, "off"), "/flow advice off runs")
        t:eq(def.get(), false, "and the tick is off")
        local row
        for _, it in ipairs(S.WindowRows({ def }, "improvements", "Flow Improvements")) do if it.text == def.label then row = it end end
        t:ok(row and row.checked == false, "the menu's row is unticked")
        t:ok(row and pcall(row.func), "clicking the menu's row runs")
        t:eq(ns.db.advisor.enabled, true, "and turns it on")
        t:ok(pcall(ns.commands.advice, "off") and pcall(ns.commands.advice, "on"), "/flow advice on runs")
        t:eq(def.get(), true, "and the tick is on")
    end)
    ns.db.advisor.enabled = was
    pcall(Adv.Refresh, Adv)   -- (the button as it was)
end)
