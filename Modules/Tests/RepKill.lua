-- Self-tests for reputation a kill (0.35.841, Modules/Quests/RepKill.lua).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); nothing saved is touched: every
-- record goes into a table of the test's own, and only Flow's own functions are stood in for.
--
-- "It would be really nice if we showed how much rep a user's going to get for killing mobs, so they
-- know whether the higher-level and lower-level ones give the same amount of rep. That can be a Ctrl
-- tooltip, the second tooltip."

local _, ns = ...

local SCOUT, RUNNER, MAULER = 987654610, 987654611, 987654612
local GELKIS, MAGRAM = "Gelkis Clan Centaur", "Magram Clan Centaur"

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end
local function kill(guidN, npcId, name) return { guid = "Creature-0-1-1-1-" .. npcId .. "-" .. guidN, npcId = npcId, name = name } end
-- Patterns as a client without the globals has them (the fallbacks), and with the game's own.
local fallback = function() return nil end
local game = function(name)
    return ({ FACTION_STANDING_INCREASED = "Reputation with %s increased by %d.",
        FACTION_STANDING_DECREASED = "Reputation with %s decreased by %d.",
        FACTION_STANDING_INCREASED_ACH_BONUS = "Reputation with %s increased by %d. (+%.1f bonus)" })[name]
end

ns:Register("test", "rep a kill: the game's message read and tied to the creature just killed", function(t)
    local RK = ns.repKill
    local pats = RK.Patterns(game)
    local up = RK.Parse("Reputation with Gelkis Clan Centaur increased by 5.", pats)
    t:eq(up and up.faction, GELKIS, "the faction")
    t:eq(up and up.amount, 5, "the amount")
    local down = RK.Parse("Reputation with Magram Clan Centaur decreased by 25.", pats)
    t:eq(down and down.amount, -25, "a loss is below 0")
    local bonus = RK.Parse("Reputation with Gelkis Clan Centaur increased by 6. (+1.0 bonus)", pats)
    t:eq(bonus and bonus.amount, 6, "with a bonus: the amount")
    t:eq(bonus and bonus.bonus, 1, "and the bonus the game names")
    t:eq(RK.Parse("Your Gelkis Clan Centaur reputation has increased by 5.", RK.Patterns(fallback)).amount, 5, "the newer wording, from the fallbacks")
    t:eq(RK.Parse("You gain 120 experience.", pats), nil, "not a reputation message")
    -- A format with its own places ("%2$d"): the arguments still read right.
    local p2, caps = RK.Pattern("%2$d reputation with %1$s.")
    t:ok(p2 ~= nil and caps[1] == 2 and caps[2] == 1, "places of their own: " .. tostring(p2))
    local r2 = RK.Parse("7 reputation with Timbermaw Hold.", { { pat = p2, caps = caps, kinds = { "s", "n" }, sign = 1 } })
    t:eq(r2 and r2.faction, "Timbermaw Hold", "the faction from its place")
    t:eq(r2 and r2.amount, 7, "the amount from its place")
    -- The kill: its experience line names it.
    t:eq(RK.KillName("Magram Scout dies, you gain 120 experience.", { RK.KillPattern("%s dies, you gain %d experience.") }), "Magram Scout", "the creature an XP line names")
    t:eq(RK.KillName("You gain 120 experience.", { RK.KillPattern("%s dies, you gain %d experience.") }), nil, "an XP line with no kill")
    -- Tied to the creature: the kill seen, then the changes.
    local state, rec = RK.NewState(), {}
    RK.SeeKill(state, rec, kill(1, SCOUT, "Magram Scout"), 100)
    t:eq(RK.OnChange(state, rec, up, 100.2, false, false), SCOUT, "the change goes to the creature just killed")
    t:eq(rec[SCOUT].f[GELKIS].lo, 5, "kept per creature and faction")
    t:eq(rec[SCOUT].name, "Magram Scout", "with its name")
    t:eq(rec[SCOUT].k, 1, "one kill")
    local again, why = RK.OnChange(state, rec, up, 100.3, false, false)
    t:eq(again, nil, "a kill gives a faction once: " .. tostring(why))
    t:eq(rec[SCOUT].f[GELKIS].n, 1, "not counted twice")
    t:eq((RK.OnChange(state, rec, up, 100.3, true, false)), nil, "a quest handed in: not the kill's")
    t:eq((RK.OnChange(RK.NewState(), rec, up, 100, false, false)), nil, "no kill: nothing learned")
    t:eq((RK.OnChange(state, rec, up, 110, false, false)), nil, "a kill too long before: nothing learned")
    local later = RK.NewState()
    RK.SeeKill(later, rec, kill(2, RUNNER, "Magram Outrunner"), 101)
    t:eq((RK.OnChange(later, rec, up, 100.9, false, false)), nil, "a kill after the message isn't its creature")
    -- The same creature seen twice (its XP line and its reputation): one kill.
    RK.SeeKill(state, rec, kill(1, SCOUT, "Magram Scout"), 100.1)
    t:eq(rec[SCOUT].k, 1, "a creature counted once")
    -- A bonus the message names is taken off: the base is kept.
    local b = {}
    RK.Note(b, SCOUT, bonus, false)
    t:eq(b[SCOUT].f[GELKIS].lo, 5, "the named bonus taken off")
    t:ok(not b[SCOUT].f[GELKIS].b, "so it's a base amount")
    -- A bonus it doesn't name (Diplomacy): marked, and a base one later replaces it.
    local c = {}
    RK.Note(c, SCOUT, { faction = GELKIS, amount = 6 }, true)
    t:eq(c[SCOUT].f[GELKIS].b, true, "seen with a reputation bonus")
    RK.Note(c, SCOUT, { faction = GELKIS, amount = 5 }, false)
    t:eq(c[SCOUT].f[GELKIS].lo, 5, "a base amount wins")
    t:ok(not c[SCOUT].f[GELKIS].b, "and isn't marked")
    t:eq(RK.Note(c, SCOUT, { faction = GELKIS, amount = 7 }, true), false, "a bonus one doesn't change a base one")
end)

ns:Register("test", "rep a kill: the opposing faction's loss is kept with the gain", function(t)
    local RK = ns.repKill
    local state, rec = RK.NewState(), {}
    RK.SeeKill(state, rec, kill(1, SCOUT, "Magram Scout"), 50)
    RK.OnChange(state, rec, { faction = GELKIS, amount = 5 }, 50.1, false, false)
    t:eq(RK.OnChange(state, rec, { faction = MAGRAM, amount = -25 }, 50.2, false, false), SCOUT, "the loss goes to the same kill")
    t:eq(rec[SCOUT].f[MAGRAM].lo, -25, "the loss kept")
    t:eq(RK.Amounts(RK.Merge(rec[SCOUT])), "+5 Gelkis Clan Centaur, -25 Magram Clan Centaur", "what it gives, then what it costs")
    RK.Note(rec, SCOUT, { faction = GELKIS, amount = 6 }, false)
    t:eq(RK.Amounts(RK.Merge(rec[SCOUT])), "+5-6 Gelkis Clan Centaur, -25 Magram Clan Centaur", "a range when it varied")
end)

ns:Register("test", "rep a kill: a creature that gives nothing", function(t)
    local RK = ns.repKill
    local state, rec = RK.NewState(), {}
    RK.SeeKill(state, rec, kill(1, MAULER, "Magram Mauler"), 10)
    RK.SeeKill(state, rec, kill(2, MAULER, "Magram Mauler"), 20)
    local r = RK.Merge(rec[MAULER])
    t:eq(r and r.none, true, "kills seen, no change: none")
    t:eq(r and r.k, 2, "two kills")
    local step = { rep = true, mobIds = { MAULER } }
    t:eq(RK.UnitLines({ step }, r)[1], "Flow: no reputation from it (2 kills seen)", "its tooltip says so on a reputation step")
    t:eq(RK.UnitLines({ { mobIds = { MAULER } } }, r), nil, "and nothing on another step")
    t:eq(#ns.facts.ShareLines({ rep = rec }), 0, "two kills: not shared yet (a capped standing gives none for a while)")
    RK.SeeKill(state, rec, kill(3, MAULER, "Magram Mauler"), 30)
    t:eq(ns.facts.ShareLines({ rep = rec })[1], "N|" .. MAULER .. "|3|Magram Mauler", "three: shared")
    -- Once any change is known for it, it isn't "none".
    t:eq(RK.Merge(rec[MAULER], { f = { [GELKIS] = { lo = 5, hi = 5 } } }).none, false, "a shared change beats none")
end)

ns:Register("test", "rep a kill: the step's tooltip with Ctrl and without, and the creature's own", function(t)
    local RK = ns.repKill
    local known = {
        [SCOUT] = { name = "Magram Scout", f = { [GELKIS] = { lo = 5, hi = 5 }, [MAGRAM] = { lo = -25, hi = -25 } }, k = 4 },
        [RUNNER] = { name = "Magram Outrunner", f = { [GELKIS] = { lo = 5, hi = 5 }, [MAGRAM] = { lo = -25, hi = -25 } }, k = 2 },
    }
    local of = function(id) return known[id] and RK.Merge(known[id]) or nil end
    local standing = function(f) if f == GELKIS then return { reaction = 4, value = 1200, top = 3000 } end end
    local label = function(n) return ({ [4] = "Neutral", [5] = "Friendly" })[n] end
    local step = { rep = true, mobIds = { SCOUT, RUNNER, MAULER }, droppers = {
        { id = SCOUT, name = "Magram Scout", min = 31, max = 32 }, { id = RUNNER, name = "Magram Outrunner", min = 33, max = 34 },
        { id = MAULER, name = "Magram Mauler", min = 36, max = 37 } } }
    local lines, hidden = RK.StepLines(step, of, standing, label, false)
    t:eq(lines, nil, "without Ctrl: nothing on the step")
    t:eq(hidden, true, "but there's more with Ctrl (the hint)")
    local full = table.concat(RK.StepLines(step, of, standing, label, true) or {}, "\n")
    t:ok(full:find("Magram Scout (31-32): +5 Gelkis Clan Centaur, -25 Magram Clan Centaur", 1, true) ~= nil, "each kind: its levels, gain and loss\n" .. full)
    t:ok(full:find("Magram Mauler (36-37): not seen yet", 1, true) ~= nil, "a kind not seen yet says so")
    t:ok(full:find("Every kind seen gives the same", 1, true) ~= nil, "the same for every level: said")
    t:ok(full:find("About 360 more kills to Friendly with Gelkis Clan Centaur (+5 a kill).", 1, true) ~= nil, "kills to the next standing, from yours")
    t:ok(not full:find("Magram Clan Centaur (", 1, true), "no 'more kills' for a faction a kill lowers")
    -- Different amounts: not "the same".
    known[RUNNER].f[GELKIS] = { lo = 10, hi = 10 }
    full = table.concat(RK.StepLines(step, of, standing, label, true) or {}, "\n")
    t:ok(not full:find("gives the same", 1, true), "different amounts: not the same")
    t:ok(full:find("About 180 more kills", 1, true) ~= nil, "counted at the best a kill")
    -- Nothing known yet.
    local blank = function() return nil end
    t:eq((RK.StepLines(step, blank, standing, label, true) or {})[1], RK.UNKNOWN, "a reputation step with nothing known: kill one to learn it")
    t:eq((RK.StepLines({ mobIds = { MAULER } }, blank, standing, label, true)), nil, "another step with nothing known: nothing")
    t:eq((RK.StepLines({ rep = true }, blank, standing, label, true)), nil, "no creatures: nothing")
    -- The creature's own tooltip.
    local own = RK.UnitLines({ step }, of(SCOUT), standing, label, false)
    t:eq(own and own[1], "Flow: a kill gives +5 Gelkis Clan Centaur, -25 Magram Clan Centaur", "its tooltip says what a kill gives")
    t:eq(own and #own, 1, "one line without Ctrl")
    local ctrl = RK.UnitLines({ step }, of(SCOUT), standing, label, true)
    t:ok(ctrl and ctrl[2] and ctrl[2]:find("more kills to Friendly", 1, true) ~= nil, "Ctrl: kills to the next standing")
    t:eq(RK.UnitLines({ step }, nil, standing, label, false)[1], "Flow: " .. RK.UNKNOWN, "not seen yet, on a reputation step")
    t:eq(RK.UnitLines({}, of(SCOUT)), nil, "not on your route: nothing")
    t:eq(#RK.StepsFor({ step, { mobIds = { 1 } } }, SCOUT), 1, "the route's steps it counts for")
    t:eq(#RK.StepsFor({ { droppers = { { id = SCOUT } } } }, SCOUT), 1, "by its droppers' numbers too")
    -- At the top already: no "more kills".
    t:eq(RK.ToNext(GELKIS, 5, { reaction = 8, value = 0, top = 1000 }, label), nil, "Exalted: nothing further")
    t:eq(RK.ToNext(GELKIS, 5, nil, label), nil, "standing not known: no line")
    -- Through the step's card: the note's hint, and its lines with Ctrl.
    with(RK, "Of", of, function()
        local notes, more = ns.nav.StepNotes(step, false)
        t:eq(more, true, "the card: hidden without Ctrl, so the hint shows")
        t:ok(not table.concat(notes, "\n"):find("Reputation a kill", 1, true), "the card: no lines without Ctrl")
        notes = ns.nav.StepNotes(step, true)
        t:ok(table.concat(notes, "\n"):find("Reputation a kill", 1, true) ~= nil, "the card: the lines with Ctrl")
    end)
end)

ns:Register("test", "rep a kill: shared and back (the lines, the merge, Flow Hub's records)", function(t)
    local RK, F = ns.repKill, ns.facts
    local rec = {
        [SCOUT] = { name = "Magram Scout", k = 4, f = { [GELKIS] = { lo = 5, hi = 5, n = 4 }, [MAGRAM] = { lo = -25, hi = -25, n = 4 } } },
        [RUNNER] = { name = "Magram Outrunner", k = 1, f = { [GELKIS] = { lo = 6, hi = 6, n = 1, b = true } } },
        [MAULER] = { name = "Bad|Name", k = 5, f = {} },
    }
    local lines = F.ShareLines({ rep = rec })
    local text = table.concat(lines, "\n")
    t:ok(text:find("R|" .. SCOUT .. "|Gelkis Clan Centaur|5|5|0|Magram Scout", 1, true) ~= nil, "a gain\n" .. text)
    t:ok(text:find("R|" .. SCOUT .. "|Magram Clan Centaur|-25|-25|0|Magram Scout", 1, true) ~= nil, "a loss")
    t:ok(text:find("R|" .. RUNNER .. "|Gelkis Clan Centaur|6|6|1|Magram Outrunner", 1, true) ~= nil, "one seen with a bonus is marked")
    t:ok(not text:find("Bad|Name", 1, true), "a name that would break the line isn't shared")
    -- As tools\share-facts.ps1 writes them back (Learned\Facts.lua's shape).
    local data = { rep = {}, none = {} }
    for _, l in ipairs(lines) do
        local npc, faction, lo, hi, b, name = l:match("^R|(%d+)|([^|]+)|(%-?%d+)|(%-?%d+)|([01])|(.*)$")
        if npc then
            npc = tonumber(npc)
            data.rep[npc] = data.rep[npc] or { name = name ~= "" and name or nil, f = {} }
            data.rep[npc].f[faction] = { lo = tonumber(lo), hi = tonumber(hi), b = b == "1" or nil }
        end
    end
    local shared = F.SharedRep({}, data)
    local r = RK.Merge(nil, shared.rep[SCOUT], shared.none[SCOUT])
    t:eq(r and RK.Amounts(r), "+5 Gelkis Clan Centaur, -25 Magram Clan Centaur", "back the same, for every player")
    t:eq(r and r.name, "Magram Scout", "with its name")
    local rb = RK.Merge(nil, shared.rep[RUNNER])
    t:eq(rb and rb.f[GELKIS].b, true, "the bonus mark comes back")
    -- Yours and the shared one together: a base amount wins over a bonus one.
    local mine = { f = { [GELKIS] = { lo = 5, hi = 5 } }, k = 1 }
    local both = RK.Merge(mine, shared.rep[RUNNER])
    t:eq(both.f[GELKIS].lo, 5, "your base amount over the shared bonus one")
    t:ok(not both.f[GELKIS].b, "and it isn't marked")
    -- Flow Hub's records.
    local recs = ns.share.FactRecords(lines)
    t:eq(#recs, #lines, "a record a line")
    t:ok(table.concat(recs, "\n"):find("repkill", 1, true) ~= nil, "typed repkill")
end)

ns:Register("test", "rep a kill: a reputation objective's step is marked, its creatures carry their numbers", function(t)
    local Q = ns.quests
    t:eq(Q.RepObjective({ { type = "reputation", finished = false } }), true, "the game's type")
    t:eq(Q.RepObjective({ { type = "reputation", finished = true } }), false, "done: not any more")
    t:eq(Q.RepObjective({ { type = "monster" } }, "Slay Magram centaur to increase your reputation with the Gelkis Clan"), true, "the quest data's words")
    t:eq(Q.RepObjective({ { type = "monster" } }, "Slay wolves"), false, "another objective: no")
    local groups = { { icon = ns.questGivers.ICON.slay, entries = { { kind = "monster", ref = SCOUT, name = "Magram Scout", spawns = {} } } } }
    local c = Q.Crowd(groups, function() return { minLevel = 31, maxLevel = 32 } end)
    t:eq(c.mobs[1] and c.mobs[1].id, SCOUT, "each kind carries its NPC number, for its reputation")
end)

-- 0.35.842: other parts of Flow (the rival-faction quests) read a kill's reputation through ns.facts.RepOfKill.
ns:Register("test", "rep a kill: ns.facts.RepOfKill gives each faction's signed amount a kill", function(t)
    local RK, F = ns.repKill, ns.facts
    local known = {
        [SCOUT] = { name = "Magram Scout", k = 3, f = { [GELKIS] = { lo = 5, hi = 6 }, [MAGRAM] = { lo = -25, hi = -25 } } },
        [MAULER] = { name = "Magram Mauler", k = 4, f = {} },
    }
    local of = function(id) return known[id] and RK.Merge(known[id]) or nil end
    local r = F.RepOfKill(SCOUT, of)
    t:eq(r and r[GELKIS], 6, "a gain, the middle of what was seen (5-6)")
    t:eq(r and r[MAGRAM], -25, "a loss below 0")
    local none = F.RepOfKill(MAULER, of)
    t:ok(type(none) == "table" and next(none) == nil, "known to give none: an empty table")
    t:eq(F.RepOfKill(RUNNER, of), nil, "never seen: nil")
    t:ok(pcall(F.RepOfKill, RUNNER), "with Flow's own records: doesn't fail")
end)
