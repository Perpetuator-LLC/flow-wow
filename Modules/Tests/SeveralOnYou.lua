-- Self-tests for "several on you": how long a piece of advice stays on the icon (Engine.lua E:Overwhelmed, 26.53.34).
-- Same harness as Modules/Tests.lua. The spells, casts and time are the tests' own, never the game's.

local _, ns = ...
local with = ns.tests.With
local A = ns.api

local A1, B1 = "First 987654534", "Second 987654534"
local function yes() return true end
local function rule(spell, more)
    local r = { spell = spell, shift = true, reason = spell, when = yes }   -- (shift: the game isn't asked whether it's usable)
    for k, v in pairs(more or {}) do r[k] = v end
    return r
end

-- A fight, looked at ten times a second. def: a rotation. at(sec, cast, ctx): called before each look, to cast something
-- (cast(spell) goes the way the game's own event does) or change the fight. Returns shown(from, to): the one spell shown
-- in that stretch, or every one of them in order; and the log's lines.
local function fight(def, secs, at, o)
    local E = ns.rotation
    o = o or {}
    local looks, logs = {}, {}
    local ctx = { inCombat = true, hostile = true, attackers = 4, fightType = "aoe", engine = E, casting = nil }
    local clean = { inCombat = false, attackers = 0, engine = E }
    with(E, "Knows", o.knows or yes, function()
    with(E, "Ready", o.knows or yes, function()
    with(E, "spent", E.spent, function()
    with(E, "overwhelmedSaid", nil, function()
    with(A, "SpellInfo", function(s) return s, nil, 0, s end, function()
    with(A, "IsCurrent", function(s) return o.queued == s end, function()
    with(ns.castEdge, "Now", function() if o.channel then return 0, 1, true, o.channel end end, function()
    with(ns, "Log", function(_, _, line) logs[#logs + 1] = line end, function()
        E:Overwhelmed(clean, def)
        for i = 0, secs * 10 do
            local now = 5000 + i / 10
            if at then at(i / 10, function(spell) E.OnOwnCast("player", nil, spell) end, ctx) end
            local s = not o.away and E:Overwhelmed(ctx, def, now) or nil
            looks[i] = s and s.spell or "none"
        end
        E:Overwhelmed(clean, def)
    end) end) end) end) end) end) end) end)
    local function shown(from, to)
        local out, last = {}, nil
        for i = math.floor(from * 10 + 0.5), math.floor(to * 10 + 0.5) do
            if looks[i] ~= last then last = looks[i]; out[#out + 1] = last end
        end
        return table.concat(out, ", ")
    end
    return shown, table.concat(logs, "\n")
end
local function every(secs, spell)
    return function(at, cast)
        if at > 0 and math.floor(at * 10 + 0.5) % math.floor(secs * 10 + 0.5) == 0 then cast(spell) end
    end
end
local TWO = { overwhelmed = { rule(A1), rule(B1) } }

ns:Register("test", "several on you: a spell you keep casting stays, one you don't steps aside after 3 s for 12 s", function(t)
    local shown, log = fight(TWO, 20, every(1.5, A1))
    t:eq(shown(0, 20), A1, "cast every 1.5 s: shown past 3 s and past 12 s")
    t:ok(not log:find("not cast", 1, true), "and the log doesn't say it wasn't cast")
    shown, log = fight(TWO, 16)
    t:eq(shown(0, 3), A1, "never cast: shown 3 s")
    t:eq(shown(3.2, 6), B1, "then the next has its turn")
    t:eq(shown(6.4, 15), "none", "both step aside, so the usual advice goes on")
    t:eq(shown(15.3, 16), A1, "back after 12 s")
    t:ok(log:find(A1 .. " shown 3 s and not cast, moving on", 1, true) ~= nil, "said in the log")
    shown = fight(TWO, 6, every(1.5, "Something else 987654534"))
    t:eq(shown(3.2, 6), B1, "casting something else isn't casting it")
    shown = fight(TWO, 6, function(at, cast) if at == 1 then cast(A1) end end)
    t:eq(shown(0, 3.8), A1, "cast once: 3 s more from there")
    t:eq(shown(4.2, 6), B1, "and then the next, as you stopped casting it")
end)

ns:Register("test", "several on you: a bear casting Swipe stays on Swipe, and a warrior's, mage's or anyone's list goes the same way", function(t)
    local druid = ns:Get("rotation", "DRUID")
    local bear = { Swipe = true, Maul = true }
    local function knows(_, s) return bear[s] == true end
    with(A, "Form", function() return "Dire Bear Form" end, function()
        with(ns.rotation, "hurt", 0, function()
            local shown = fight(druid, 16, every(1.5, "Swipe"), { knows = knows })
            t:eq(shown(0, 16), "Swipe", "the druid's own list, Swipe every 1.5 s")
            shown = fight(druid, 6, nil, { knows = knows })
            t:eq(shown(3.2, 6), "none", "not cast: it steps aside")
        end)
    end)
    -- Rules as another class would write them: asked for whether they're usable, no rule.shift.
    for _, spell in ipairs({ "Cleave", "Arcane Explosion", "Consecration" }) do
        local list = { overwhelmed = { { spell = spell, reason = spell }, { spell = B1, reason = B1 } } }
        t:eq((fight(list, 16, every(2, spell)))(0, 16), spell, spell .. " every 2 s: it stays")
        t:eq((fight(list, 6))(3.2, 6), B1, spell .. " not cast: the next one")
    end
end)

ns:Register("test", "several on you: only the time a piece of advice was shown counts", function(t)
    -- The first in the list comes due while the second has been up for 2 s, and is cast at 6 s.
    local due = false
    local list = { overwhelmed = { rule(A1, { when = function() return due end }), rule(B1) } }
    local shown = fight(list, 9, function(at, cast)
        due = at >= 2 and at < 6
        if at == 4 then cast(A1) end
    end)
    t:eq(shown(0, 1.9), B1, "the second is up")
    t:eq(shown(2, 5.9), A1, "the first is due and goes before it")
    t:eq(shown(6, 6.8), B1, "the second again: it has had 2 s, not 6")
    t:eq(shown(7.3, 9), "none", "and steps aside after its third")
    -- Nothing of this on the icon for a while (stunned, say): that isn't time shown.
    local o = {}
    shown = fight(TWO, 9, function(at) o.away = at >= 2 and at < 6 end, o)
    t:eq(shown(6, 6.8), A1, "off the icon for 4 s: still its turn")
    t:eq(shown(7.3, 9), B1, "3 s shown in all: the next")
end)

ns:Register("test", "several on you: casting a spell that stepped aside brings it back", function(t)
    local shown = fight(TWO, 9, function(at, cast) if at == 5 then cast(A1) end end)
    t:eq(shown(3.2, 4.9), B1, "it has stepped aside")
    t:eq(shown(5, 7.8), A1, "you cast it: it's back at once, for 3 s")
    t:eq(shown(8.2, 9), B1, "and not cast again: the next")
end)

ns:Register("test", "several on you: a spell waiting for your swing, or still being cast, isn't \"not cast\"", function(t)
    -- Maul's kind: pressed at 1 s, off at the swing at 5 s.
    local o = {}
    local shown, log = fight(TWO, 8, function(at, cast)
        o.queued = at >= 1 and at < 5 and A1 or nil
        if at == 5 then cast(A1) end
    end, o)
    t:eq(shown(0, 7.8), A1, "queued for a slow swing: it stays, and its patience starts at the swing")
    t:ok(not log:find("not cast", 1, true), "and nothing says it wasn't cast")
    -- A heal of 3.5 s, begun after 2 s on the icon.
    shown, log = fight(TWO, 8, function(at, cast, ctx)
        ctx.casting = at >= 2 and at < 5.5 and A1 or nil
        if at == 5.5 then cast(A1) end
    end)
    t:eq(shown(0, 8), A1, "a long cast: it doesn't run out during its own cast")
    t:ok(not log:find("not cast", 1, true), "nor does the log say so")
    -- A channel counts as cast when it begins, and goes on for 8 s.
    o = {}
    shown = fight(TWO, 10, function(at, cast)
        o.channel = at >= 1 and at < 9 and A1 or nil
        if at == 1 then cast(A1) end
    end, o)
    t:eq(shown(0, 10), A1, "a channel: not while it runs")
    -- Another spell being cast is no reason to wait.
    shown = fight(TWO, 6, function(_, _, ctx) ctx.casting = "Something else 987654534" end)
    t:eq(shown(3.2, 6), B1, "casting something else all the while: the next")
end)

ns:Register("test", "several on you: a spell that should leave something and doesn't still steps aside, however often it's cast", function(t)
    -- (Demoralizing Roar with your target out of its reach; a heal over time the game hides.)
    for what, def in pairs({
        ["a debuff"] = { spell = "Demoralizing Roar" }, ["a heal over time"] = { spell = A1, hots = { A1 } },
        ["a heal that lingers"] = { spell = A1, lingers = { [A1] = 21 } }, ["a buff"] = { spell = A1, kind = "buff" },
    }) do
        def.overwhelmed = { rule(def.spell, { kind = def.kind }), rule(B1) }
        local shown, log = fight(def, 14, every(1.5, def.spell))
        t:eq(shown(0, 4.4), def.spell, what .. ": 3 s more from its first cast")
        t:eq(shown(4.7, 7), B1, what .. ": then the next, though you go on casting it")
        t:ok(log:find("cast, and still missing", 1, true) ~= nil and not log:find(def.spell .. " shown", 1, true), what .. ": the log says it was cast")
    end
    -- It landed (its rule no longer asks), and is missing again later: a new start.
    local missing = true
    local list = { overwhelmed = { rule("Demoralizing Roar", { when = function() return missing end }), rule(B1) } }
    local shown = fight(list, 12, function(at, cast)
        if at == 2 or at == 9 then cast("Demoralizing Roar") end
        missing = at < 2 or at >= 7
    end)
    t:eq(shown(7, 11.9), "Demoralizing Roar", "it had landed: asked for again, a cast counts again")
end)
