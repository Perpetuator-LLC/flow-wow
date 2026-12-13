-- Self-tests for the words of a step that sends you to a person (Quests/WhoGives.lua WG.Named / WG.Say,
-- 0.35.944): the person first, the quest's name in quotes.
-- "I'm over here where it says to accept Chief Engineer Scooty's quest, and I don't see him. Is he a
-- patrol or something?" The step was "Accept: Chief Engineer Scooty from Sovik (for Gnomeregan) (D)":
-- the quest is named Chief Engineer Scooty, the one to find is Sovik.
-- Same harness as Modules/Tests.lua. Pure: nothing saved is changed.

local _, ns = ...

ns:Register("test", "givers: a pickup starts with who gives it, the quest's name in quotes", function(t)
    local WG = ns.whoGives
    -- The report: a quest named like a person, a dungeon's pickup with its tags.
    local g = WG.Name({ key = "pickup:2842", title = "Chief Engineer Scooty", npcs = { "Sovik" },
        text = "Accept: Chief Engineer Scooty (for Gnomeregan)" })
    t:eq(g.text, 'Sovik: accept "Chief Engineer Scooty" (for Gnomeregan)', "the giver first, the quest's name in quotes, its tags kept")
    t:eq(g.key, "pickup:2842", "its key is as it was")
    WG.Name(g)
    t:eq(g.text, 'Sovik: accept "Chief Engineer Scooty" (for Gnomeregan)', "said once, however often it's gathered")
    -- "(D)" goes on after (Dungeons.lua D.Tag), at the end as before.
    local D = ns.dungeons
    if D and D.Tag then
        D.Tag({ g }, function() return "Gnomeregan" end)
        t:eq(g.text, 'Sovik: accept "Chief Engineer Scooty" (for Gnomeregan) (D)', "the dungeon's mark still ends it")
        WG.Name(g)
        t:eq(g.text, 'Sovik: accept "Chief Engineer Scooty" (for Gnomeregan) (D)', "and gathering again leaves it")
    end
    -- A tag added after it's named (WG.Tag) lands at the end, not in the name.
    t:eq(WG.Tag('Cork Tester: accept "Test Bodyguard"', "walks a path"), 'Cork Tester: accept "Test Bodyguard" (walks a path)', "a tag goes after the name")
    t:eq(WG.Say("from", "Chief Engineer Scooty", "Sovik"), 'Sovik: accept "Chief Engineer Scooty"', "the same words for any step that builds its own")
end)

ns:Register("test", "givers: a hand-in starts with who takes it", function(t)
    local WG = ns.whoGives
    local done = WG.Name({ key = "2842:done", title = "Chief Engineer Scooty", npcs = { "Scooty" }, text = "Turn in: Chief Engineer Scooty" })
    t:eq(done.text, 'Scooty: turn in "Chief Engineer Scooty"', "who takes it first, though the quest carries their name")
    local tagged = WG.Name({ key = "821:done", title = "Chen's Empty Keg", npcs = { "Brewmaster Drohn" }, text = "Turn in: Chen's Empty Keg (frees 3 bag slots)" })
    t:eq(tagged.text, 'Brewmaster Drohn: turn in "Chen\'s Empty Keg" (frees 3 bag slots)', "its tags after the name")
    local bob = WG.Name({ key = "help:9:done", title = "Wolves", text = "Bob: Turn in: Wolves", npcs = { "Grull" } })
    t:eq(bob.text, 'Bob: Grull: turn in "Wolves"', "whose step it is stays in front")
    t:ok(bob.text:sub(1, 5) == "Bob: ", "so what reads the member's name off the front still can")
    t:eq(WG.Say("to", "Wolves", "Grull"), 'Grull: turn in "Wolves"', "WG.Say for a hand-in")
    -- Not a pickup or a hand-in: left alone.
    local kill = WG.Name({ key = "9:1", title = "Wolves", text = "Wolves: 0 -> 5 Wolf slain", npcs = { "Wolf" } })
    t:eq(kill.text, "Wolves: 0 -> 5 Wolf slain", "an objective's step is as it was")
    local wp = WG.Name({ key = "9:wp", title = "A Forever Quest", text = "Turn in: A Forever Quest" })
    t:eq(wp.text, "Turn in: A Forever Quest", "a step at the game's own marker too")
end)

ns:Register("test", "givers: with nobody known the quest's name is still plainly a name", function(t)
    local WG = ns.whoGives
    local g = WG.Name({ key = "pickup:2842", title = "Chief Engineer Scooty", text = "Accept: Chief Engineer Scooty (for Gnomeregan)" })
    t:eq(g.text, 'Accept: "Chief Engineer Scooty" (for Gnomeregan)', "no giver: the name in quotes, nobody made up")
    WG.Name(g)
    t:eq(g.text, 'Accept: "Chief Engineer Scooty" (for Gnomeregan)', "quoted once")
    -- The giver learned later: the same step, now with them first.
    g.npcs = { "Sovik" }
    WG.Name(g)
    t:eq(g.text, 'Sovik: accept "Chief Engineer Scooty" (for Gnomeregan)', "known later: named, not quoted twice")
    local done = WG.Name({ key = "5:done", title = "Wolves", text = "Turn in: Wolves" })
    t:eq(done.text, 'Turn in: "Wolves"', "a hand-in with nobody known")
    -- No title on the step: the name runs up to its first tag.
    local bare = WG.Name({ key = "pickup:7", text = "Accept: Heeding the Call (Bear Form)", npcs = { "Turak Runetotem" } })
    t:eq(bare.text, 'Turak Runetotem: accept "Heeding the Call" (Bear Form)', "no title given: up to the tag")
    local plain = WG.Name({ key = "pickup:7", text = "Accept: quest" })
    t:eq(plain.text, 'Accept: "quest"', "nothing known at all: still reads")
    -- Worded its own way (no "Accept: " in it): the person first, the rest untouched.
    t:eq(WG.Named("Pick it up", "X", "from", "Sovik"), "Sovik: Pick it up", "another wording: the person first")
    t:eq(WG.Named("Sovik: Pick it up", "X", "from", "Sovik"), "Sovik: Pick it up", "once")
    t:eq(WG.Named("Pick it up", "X", "from", nil), "Pick it up", "and nobody known: as it was")
    t:eq(WG.Named(nil, "X", "from", "Sovik"), nil, "no words: nothing")
    t:eq(WG.Say("from", "Wolves", nil), 'Accept: "Wolves"', "WG.Say with nobody")
    t:eq(WG.Say("from", nil, "Sovik"), nil, "WG.Say with no quest: nothing")
    -- A profession's quest step says it the same way (SkillPlan.lua).
    local SP = ns.skillPlan
    t:eq(SP.QuestWords("Nat Pagle, Angler Extreme", "Nat Pagle", "Artisan Fishing"), 'Nat Pagle: accept "Nat Pagle, Angler Extreme" (Artisan Fishing)',
        "a profession's quest: its giver first")
    t:eq(SP.QuestWords(nil, nil, "Smoking Heart plans"), "Accept: the quest (Smoking Heart plans)", "nothing known: still reads")
    t:eq(SP.QuestWords(nil, "Sovik", "Smoking Heart plans"), "Sovik: accept their quest (Smoking Heart plans)", "only the giver known: them first")
end)

ns:Register("test", "givers: a step cut short still names who to walk to", function(t)
    local WG, TM = ns.whoGives, ns.taxiMark
    local was = "Accept: Chief Engineer Scooty from Sovik (for Gnomeregan) (D)"
    local now = WG.Named("Accept: Chief Engineer Scooty (for Gnomeregan) (D)", "Chief Engineer Scooty", "from", "Sovik")
    -- Any cut from the end keeps the first word: the person.
    for _, n in ipairs({ 12, 20, 34, 40 }) do
        t:ok(now:sub(1, n):find("Sovik", 1, true) == 1, "cut to " .. n .. " characters: Sovik is still there")
    end
    t:ok(not was:sub(1, 34):find("Sovik", 1, true), "(the old words lost him at 34)")
    -- The label under the flight map's ring (TaxiMark.lua, TM.LABEL_MAX characters).
    if TM and TM.Label then
        local label = TM.Label(now)
        t:ok(label:find("Flow: Sovik: accept ", 1, true) == 1, "the flight map's label names him: " .. tostring(label))
        t:ok(not TM.Label(was):find("Sovik", 1, true), "(it didn't before)")
        local long = TM.Label(WG.Named("Turn in: The Platinum Discs", "The Platinum Discs", "to", "High Explorer Magellas"))
        t:ok(long:find("High Explorer Magellas", 1, true) ~= nil, "a long name too: " .. tostring(long))
    end
    -- A row of Flow Tracker and Flow Router: the game cuts its end, and the words start with the person.
    local row = ns.nav:FormatStop(1, { key = "pickup:2842", kind = "accept", text = now }, "1")
    local a, b = row:find("Sovik: accept", 1, true), row:find("Chief Engineer Scooty", 1, true)
    t:ok(a and b and a < b, "in a row the person comes before the quest's name")
end)
