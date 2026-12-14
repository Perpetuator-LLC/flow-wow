-- Self-tests for a dungeon's levels from the game (0.35.957: Nav/DungeonLevels.lua). Same harness as
-- Modules/Tests.lua; nothing of the game's is stood in for (the readers take the function to ask as an
-- argument), and the saved table they touch is put back.
--
-- "Our dungeon levels don't align with what the game shows": Flow's were the levels of each dungeon's quests.

local _, ns = ...

ns:Register("test", "dungeon levels: the game's numbers, names matched, and the order of the four answers", function(t)
    local DL = ns.dungeonLevels
    t:eq(DL.Norm("The Scarlet Monastery - |cffffffffGraveyard|r"), "scarlet monastery graveyard", "a name to compare")
    t:eq(DL.Norm("Ahn'Qiraj"), DL.Norm("ahn qiraj"), "punctuation doesn't matter")
    t:eq(DL.Norm(""), nil, "nothing: no name")
    -- The game's two pairs.
    local lo, hi = DL.Range(13, 18, 0, 0, "limits")
    t:ok(lo == 13 and hi == 18, "its limits")
    lo, hi = DL.Range(10, 60, 13, 18, "suggestion")
    t:ok(lo == 13 and hi == 18, "its suggestion when that's what is asked for")
    lo, hi = DL.Range(10, 60, 13, 18, "limits")
    t:ok(lo == 10 and hi == 60, "its limits when both are there")
    lo, hi = DL.Range(0, 0, 13, 18, "limits")
    t:ok(lo == 13 and hi == 18, "the other pair when the first is empty")
    lo, hi = DL.Range(24, 0, 0, 0)
    t:ok(lo == 24 and hi == nil, "no top given: none")
    t:eq(DL.Range(0, 0, nil, nil), nil, "nothing given: nothing")
    t:eq(DL.Range(500, 600), nil, "not a level: nothing")
    -- Matching.
    local flow = {
        { key = 796, name = "Scarlet Monastery", wings = { { name = "Graveyard" }, { name = "Library" } } },
        { key = 1583, name = "Blackrock Spire", wings = { { name = "Lower", title = "Lower Blackrock Spire" }, { name = "Upper", title = "Upper Blackrock Spire" } } },
        { key = 2017, name = "Stratholme", wings = { { name = "Live" }, { name = "Undead" } } },
        { key = 2437, name = "Ragefire Chasm", names = { "Der Flammenschlund" } },
        { key = 719, name = "Blackfathom Deeps" },
    }
    local game = {
        { name = "Ragefire Chasm", lo = 13, hi = 18, src = "finder" },
        { name = "Ragefire Chasm", lo = 8, hi = 60, src = "list" },
        { name = "Scarlet Monastery - Graveyard", lo = 26, hi = 36, src = "finder" },
        { name = "Scarlet Monastery - Library", lo = 29, hi = 39, src = "finder" },
        { name = "Scarlet Monastery - Armory", lo = 32, hi = 42, src = "finder" },
        { name = "Lower Blackrock Spire", lo = 55, hi = 60, src = "finder" },
        { name = "Stratholme - Main Gate", lo = 58, hi = 60, src = "finder" },
        { name = "Blackfathom Deeps (Heroic)", lo = 60, hi = 60, src = "finder" },
        { name = "Warsong Gulch", lo = 10, hi = 60, src = "finder" },
        { name = "Nameless", src = "finder" },
    }
    local by, un = DL.Match(game, flow)
    t:ok(by[2437] and by[2437].lo == 13 and by[2437].hi == 18 and by[2437].src == "finder", "the group finder's entry before the older list's")
    t:ok(by[796] and by[796].wings.Graveyard and by[796].wings.Graveyard.lo == 26 and by[796].wings.Library.hi == 39, "a wing by its name after the dungeon's")
    t:ok(by[796].parts.armory and by[796].parts.armory.lo == 32, "a part that's no wing of Flow's is kept as a part")
    t:ok(by[796].lo == 26 and by[796].hi == 42 and by[796].union, "a dungeon listed only in parts: all of them together")
    t:ok(by[1583] and by[1583].wings.Lower and by[1583].wings.Lower.lo == 55, "a wing by its own title")
    t:ok(by[2017] and by[2017].wings.Live and by[2017].wings.Live.lo == 58, "a wing the game calls otherwise")
    t:ok(by[719] == nil, "another difficulty isn't the dungeon's levels")
    t:ok(#un == 1 and un[1].name == "Warsong Gulch", "what matches no dungeon is listed apart")
    local by2 = DL.Match({ { name = "Der Flammenschlund", lo = 13, hi = 18, src = "finder" } }, flow)
    t:ok(by2[2437] and by2[2437].lo == 13, "matched by the game's own name for the area too")
    -- The order of the answers.
    local l, h, from = DL.Resolve({ lo = 13, hi = 18 }, { lo = 14, hi = 19 }, { lo = 15, hi = 20 }, 1, 60)
    t:ok(l == 13 and h == 18 and from == "game", "the game first")
    l, h, from = DL.Resolve(nil, { lo = 14, hi = 19 }, { lo = 15, hi = 20 }, 1, 60)
    t:ok(l == 14 and h == 19 and from == "learned", "then what it listed before")
    l, h, from = DL.Resolve(nil, nil, { lo = 15, hi = 20 }, 1, 60)
    t:ok(l == 15 and h == 20 and from == "shared", "then another player's")
    l, h, from = DL.Resolve(nil, nil, nil, 1, 60)
    t:ok(l == 1 and h == 60 and from == "guess", "then Flow's guess, said to be one")
    t:eq(DL.Resolve(nil, nil, nil, nil, nil), nil, "nothing known: nothing")
    l, h = DL.Resolve({ lo = 24 }, nil, nil, 20, 30)
    t:ok(l == 24 and h == 30, "no top from the game: the guess's")
    l, h = DL.Resolve({ lo = 40 }, nil, nil, 20, 30)
    t:ok(l == 40 and h == 40, "never a top under the game's bottom")
    t:eq(DL.Differs(13, 18, 1, 60), true, "a difference")
    t:eq(DL.Differs(13, 18, 13, 18), false, "none")
    t:eq(DL.Differs(13, 18, nil, nil), nil, "nothing to compare with")
    -- Kept, shared, read back.
    local store = {}
    t:eq(DL.Learn(store, by), 8, "what the game said is kept: the dungeons and their wings")
    t:ok(store["796:Graveyard"] and store["796:Graveyard"].lo == 26 and store["2437"].hi == 18, "under the area's number and the wing")
    t:eq(DL.Learn(store, by), 0, "the same again: nothing new")
    local lines = DL.ShareLines(store)
    local joined = "\n" .. table.concat(lines, "\n") .. "\n"
    t:ok(joined:find("\nD|2437||13|18\n", 1, true) and joined:find("\nD|796|Graveyard|26|36\n", 1, true), "the lines to share: " .. tostring(lines[1]))
    t:eq(#DL.ShareLines({ ["12:bad|wing"] = { lo = 5, hi = 6 }, ["x"] = { lo = 5 }, ["13"] = { lo = 0 } }), 0, "nothing that isn't a dungeon's levels is shared")
    local into = DL.SharedInto({}, { dungeonLevels = { ["796:Graveyard"] = { lo = 26, hi = 36 }, ["5"] = { lo = "x" } } })
    t:ok(into.dungeonLevels["796:Graveyard"].hi == 36 and into.dungeonLevels["5"] == nil, "a shared list read back, the bad left out")
    -- A difference in words.
    local text = DL.ProblemText({ { name = "Blackrock Depths", lo = 52, hi = 60, guess = { lo = 1, hi = 60 }, differs = true },
        { name = "Ragefire Chasm", lo = 13, hi = 18, guess = { lo = 13, hi = 18 } } })
    t:ok(text and text:find("1 dungeon", 1, true) and text:find("Blackrock Depths 52-60 (Flow's guess 1-60)", 1, true), "a difference is said: " .. tostring(text))
    t:eq(DL.ProblemText({ { name = "Ragefire Chasm", lo = 13, hi = 18, guess = { lo = 13, hi = 18 } } }), nil, "none: nothing said")
    t:ok(DL.MatchProblem(40, 0, 12) ~= nil and DL.MatchProblem(40, 3, 12) == nil and DL.MatchProblem(0, 0, 12) == nil, "names that don't line up at all are a problem of their own")
end)

ns:Register("test", "dungeon levels: the game's tables are read without calling the game, and every reader gets one answer", function(t)
    local DL, D = ns.dungeonLevels, ns.dungeons
    -- The readers, handed a function to ask.
    local wasFields = DL.fields
    local e = DL.ReadActivity(7, function(id) return { fullName = "Test Deeps", minLevel = 20 + id, maxLevel = 30 + id } end)
    t:ok(e and e.name == "Test Deeps" and e.lo == 27 and e.hi == 37 and e.src == "finder", "a group finder activity")
    t:eq(DL.ReadActivity(7, function() return nil end), nil, "no such activity: nothing")
    t:eq(DL.ReadActivity(7, function() error("no") end), nil, "the game refusing: nothing, no error")
    DL.fields = wasFields
    e = DL.ReadListed(3, function() return "Test Keep", 1, 0, 15, 25, 20, 17, 23 end)
    t:ok(e and e.name == "Test Keep" and e.lo == 15 and e.hi == 25 and e.src == "list", "an entry of the older list")
    t:eq(DL.ReadListed(3, function() return nil end), nil, "no such entry: nothing")
    t:ok(DL.Has("C_Timer.After") and not DL.Has("FlowNoSuchThing.Here") and not DL.Has("FlowNoSuchGlobal"), "what the client has is told by name")
    -- One answer, whoever asks: a dungeon no client has, with levels kept for it.
    local store = ns.db.facts.dungeonLevels
    local wasA, wasB = store["987654953"], store["987654953:North"]
    store["987654953"], store["987654953:North"] = { lo = 41, hi = 47 }, { lo = 44, hi = 47 }
    local lo, hi, from = DL.Of(987654953, nil, 1, 60)
    local wl, wh, wf = DL.Of(987654953, "North", 30, 31)
    local dl, dh, df = D.Levels(987654953, nil, 1, 60)
    local nl, _, nf = D.Levels(987654954, nil, 22, 30)
    store["987654953"], store["987654953:North"] = wasA, wasB
    t:ok(lo == 41 and hi == 47 and from == "learned", "what the game listed before comes before Flow's guess")
    t:ok(wl == 44 and wh == 47 and wf == "learned", "a wing has its own")
    t:ok(dl == 41 and dh == 47 and df == "learned", "Dungeons.lua's D.Levels gives the same")
    t:ok(nl == 22 and nf == "guess", "nothing known: Flow's guess, said to be one")
    t:eq(D.FromWords("game"), "", "the game's own levels need no word")
    t:ok(D.FromWords("guess"):find("guess", 1, true) ~= nil and D.FromWords("learned") ~= "" and D.FromWords("shared") ~= "", "the others say where they're from")
    local DW = ns.dungeonWindow
    if DW and DW.RangeText then
        t:eq(DW.RangeText({ minQ = 1, maxQ = 60, lo = 52, hi = 60 }), "52-60", "Flow Dungeon Quests' list shows the dungeon's levels, not its quests'")
    end
    -- The lists as they are now.
    local okL, lines = pcall(DL.Lines)
    t:ok(okL and type(lines) == "table" and #lines >= 3, "the diagnostics section is made" .. (okL and "" or (": " .. tostring(lines))))
    local okR, rows = pcall(DL.Rows)
    t:ok(okR and type(rows) == "table", "every dungeon with each answer")
    for _, r in ipairs(okR and rows or {}) do
        if r.game and r.game.lo and not r.wing then
            t:ok(r.from == "game" and r.lo == r.game.lo, "the game's levels are the ones used: " .. tostring(r.name))
        end
    end
    local cat = D.Catalog and D:Catalog()
    for _, c in ipairs(cat or {}) do
        local l2, h2 = D.Levels(c.key)
        t:ok(c.lo == l2 and c.hi == h2, "the list and D.Levels agree: " .. tostring(c.name))
    end
    for _, run in ipairs(D:AtLevel() or {}) do
        if not run.wing and run.levelsFrom and run.levelsFrom ~= "guess" then
            local l3, h3 = D.Levels(run.dungeon)
            t:ok(run.lo == l3 and run.hi == h3, "a run's row and D.Levels agree: " .. tostring(run.name))
        end
    end
end)

-- (0.35.959) A zone's level range is the game's own when this client gives one (MapZoneLevels.lua ZL.Levels).
ns:Register("test", "zone levels: the game's range when it gives one, else the list's", function(t)
    local ZL = ns.mapZoneLevels
    local lo, hi, from = ZL.Levels(1436, false)
    t:ok(lo == 10 and hi == 20 and from == "list", "no answer from the game: the list's (Westfall 10-20)")
    lo, hi, from = ZL.Levels(1436, function() return 12, 22 end)
    t:ok(lo == 12 and hi == 22 and from == "game", "the game's own comes first")
    lo, _, from = ZL.Levels(1436, function() return 0, 0 end)
    t:ok(lo == 10 and from == "list", "an empty answer: the list's")
    lo, _, from = ZL.Levels(1436, function() error("no") end)
    t:ok(lo == 10 and from == "list", "the game refusing: the list's, no error")
    t:eq(ZL.Levels(1453, function() return 1, 60 end), nil, "a city has no range")
    lo, _, from = ZL.Levels(987654958, function() return 30, 40 end)
    t:ok(lo == 30 and from == "game", "a zone the list doesn't have: the game's")
    t:eq(ZL.Levels(987654958, false), nil, "and nothing without it")
    t:eq(ZL.Card(1436, "Westfall", 15, function() return 12, 22 end).level, "Level 12-22", "the card shows it")
    local diffs, answered = ZL.LevelDiffs(function(id) if id == 1436 then return 12, 22 end return nil end)
    t:ok(answered == 1 and #diffs == 1 and diffs[1].name == "Westfall" and diffs[1].listLo == 10, "a difference is found")
    local lines = ZL.LevelLines(function(id) if id == 1436 then return 12, 22 end return nil end)
    t:ok(lines[2] and lines[2]:find("DIFFERS Westfall", 1, true) and lines[2]:find("the game 12-22, the list 10-20", 1, true), "and said in the diagnostics: " .. tostring(lines[2]))
    local okL, now = pcall(ZL.LevelLines)
    t:ok(okL and type(now) == "table" and #now >= 1, "the section as the game is now")
end)
