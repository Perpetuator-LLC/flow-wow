-- Flow - Tests/FriendPlates.lua: whether the game shows the nameplates of those you don't fight, and switching them (Modules/FriendPlates.lua,
-- 26.53.192). In a test F.stand is in the game's place: yours are neither read nor changed.
local _, ns = ...
local with = ns.tests.With
local F = ns.friendPlates

-- The settings of WoW: Forever, and of an older client: "0" or "1" each.
local function forever(players, people) F.stand = { [F.EACH.players] = players, [F.EACH.people] = people } end
local function older(both) F.stand = { [F.BOTH] = both } end

ns:Register("test", "friendly nameplates: asked and switched by whichever setting the client has (26.53.192)", function(t)
    t:ok(F.stand and next(F.stand) == nil and F.On("people") == nil, "a test starts without yours")
    t:ok(not F.Set("people", true) and next(F.stand) == nil, "a client with none of them: nothing is set")
    forever("0", "1")
    t:ok(F.On("players") == false and F.On("people") == true, "WoW: Forever: one each")
    t:ok(F.Set("people", false) and F.stand[F.EACH.people] == "0" and F.stand[F.EACH.players] == "0", "the people off")
    t:ok(F.Set("players", true) and F.stand[F.EACH.players] == "1" and F.On("people") == false, "the players on, the people as they were")
    t:eq(F.stand[F.BOTH], nil, "the old one is never made up")
    older("0")
    t:ok(F.On("players") == false and F.On("people") == false, "an older client: one for both")
    t:ok(F.Set("people", true) and F.stand[F.BOTH] == "1" and F.On("players"), "and set for both")
    forever("0", "0")
    with(F, "Put", function() end, function() t:ok(not F.Set("people", true), "the game won't: said so") end)
end)

ns:Register("test", "friendly nameplates: what's said while they're off, and with which key they come back (26.53.192)", function(t)
    local says = F.Words
    t:eq(says(true, true, "Shift-V"), nil, "both on: nothing to say")
    t:eq(says(nil, nil, "Shift-V"), nil, "not known: nothing")
    t:ok(says(false, true, "Shift-V"):find("Shift-V", 1, true), "players off: the key")
    t:ok(says(false, true, nil):find("options", 1, true), "no key: where else")
    t:ok(says(true, false, "Shift-V"):find("options", 1, true) and not says(true, false, "Shift-V"):find("Shift-V", 1, true), "the towns have no key")
    t:ok(says(nil, false, "Shift-V", true):find("Shift-V", 1, true), "one setting for both: the key has them all")
    forever("0", "0")
    t:ok(F.Off():find("Friendly players", 1, true) and F.Off():find("your towns", 1, true), "both")
    t:ok(not F.Off("people"):find("Friendly players", 1, true) and not F.Off("players"):find("your towns", 1, true), "or the one asked about")
end)

ns:Register("test", "friendly nameplates: on for a quest's NPCs to heal, off again after, and only what Flow switched (26.53.192)", function(t)
    local X, d, said = ns.actions, ns.db.actions, 0
    with(d, "friendPlatesByFlow", nil, function() with(X, "platesNo", nil, function() with(ns, "Print", function() said = said + 1 end, function()
        forever("0", "0")
        X.FriendPlates(true); X.FriendPlates(true)
        t:ok(F.On("people") and F.On("players") == false and said == 1, "the people's on, the players' left alone, said once")
        X.FriendPlates(false)
        t:ok(F.On("people") == false and d.friendPlatesByFlow == nil, "away from there: off again")
        forever("0", "1")
        X.FriendPlates(true); X.FriendPlates(false)
        t:ok(F.On("people") and d.friendPlatesByFlow == nil, "on by your own choice: they stay on")
        forever("0", "0")
        X.FriendPlates(true)
        F.Set("people", false)
        X.FriendPlates(true)
        t:ok(F.On("people") == false, "switched off by you while you're there: not on again")
        X.FriendPlates(false)
        -- (Noted by an older version, which asked for the setting WoW: Forever hasn't got: nothing was ever switched on.)
        forever("0", "1")
        d.friendPlatesByFlow = true
        X.FriendPlates(false)
        t:ok(F.On("people") and d.friendPlatesByFlow == nil, "an old note: yours stay as they are")
        older("1")
        d.friendPlatesByFlow = true
        X.FriendPlates(false)
        t:ok(F.On("people") == false, "on an older client that note was right")
        forever("0", "0")
        said = 0
        local asked = 0
        with(F, "Put", function() asked = asked + 1 end, function() X.FriendPlates(true); X.FriendPlates(true) end)
        t:ok(asked == 1 and said == 0 and d.friendPlatesByFlow == nil, "the game won't: asked once, nothing said")
    end) end) end)
end)

ns:Register("test", "friendly nameplates: the setup's row, Flow Look's tip and its diagnostics ask the people's (26.53.192)", function(t)
    local item = ns:Get("setupItem", "friendPlates")
    t:ok(not item.available(), "a client with none: no row")
    forever("1", "0")
    t:ok(item.available() and not item.isOn(), "the row is there, off")
    for _, label in ipairs(ns.setup:Unseen()) do t:ok(label ~= item.label, "and doesn't open the page by itself") end
    item.set(true)
    t:ok(item.isOn() and F.On("people"), "ticked: on")
    F.Set("people", false)
    local E = ns.lookEye
    local tip = table.concat(E.TipLines({ who = "Someone", friendly = true, platesOff = F.Off("people") }), "\n")
    t:ok(tip:find("The people of your towns have no nameplates now", 1, true) and not tip:find("Shift", 1, true), "where they're switched on, not the players' key")
    t:ok(table.concat(E.Lines(), "\n"):find("friendly players true, the people of a town false", 1, true), "each said in the diagnostics")
end)

ns:Register("test", "friendly nameplates: /flow quest plates turns on everybody's (26.53.192)", function(t)
    local job, enemies
    forever("0", "0")
    with(ns, "AfterCombat", function(_, fn) job = fn return true end, function() with(ns, "Print", function() end, function()
        t:runs("typed", ns.commands.quest, "plates")
    end) end)
    t:eq(type(job), "function", "in a fight it waits for its end")
    t:ok(F.On("people") == false and F.On("players") == false, "until then nothing is switched")
    with(ns.questMarks, "EnemyPlatesOn", function() enemies = true end, function() t:runs("the fight is over", job) end)
    t:ok(enemies and F.On("people") and F.On("players"), "then enemies, friendly players and the people of a town")
end)
