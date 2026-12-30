-- Self-tests for what the game has queued to cast next (SpellQueue.lua, SpellQueueLog.lua, 26.53.62).
-- Same harness as Modules/Tests.lua. The casts, the clock, the presses and the game's answers are the tests' own.

local _, ns = ...
local with = ns.tests.With
local A = ns.api

local HEAL, WAIT, BOLT, SHOUT = "Mend 265355", "Balm 265355", "Bolt 265355", "Shout 265355"
local IDS = { Fishing = 9265355, [HEAL] = 9265351, [WAIT] = 9265352, [BOLT] = 9265353, [SHOUT] = 9265354 }
local ERR = "Not yet 265355"

local faces
local function madeFaces()
    if not faces then
        local function face(spell, w)
            local f = CreateFrame("Frame", nil, UIParent)
            f:SetSize(w, w)
            f:SetPoint("CENTER")
            f.faceSpell = spell
            f:Hide()
            return f
        end
        faces = { ["1:key"] = face(BOLT, 50), ["2:key"] = face(HEAL, 50), ["3:shift"] = face(HEAL, 24), ["4:alt"] = face(WAIT, 24) }
    end
    return faces
end

-- Plays a stretch of a fight. o: { win = seconds, harm = { [spell] = true }, waits = { [spell] = true } (the game says it waits),
-- gcd = seconds an instant spell sets off, free = { [spell] = true } (off it) }; fn(g): g.at(now), g.cast(spell, secs), g.press(spell, down), ...
local function play(o, fn)
    local SQ, L, CE = ns.spellQueue, ns.spellQueueLog, ns.castEdge
    local g, now, bar = { SQ = SQ, L = L, waits = o.waits or {} }, 5000, nil
    local all = madeFaces()
    local n = 0
    local stand = {
        { A, "SpellInfo", function(s)
            for name, id in pairs(IDS) do if s == name or s == id then return name, id, 0, id end end
            return nil
        end },
        { A, "Harmful", function(s) return o.harm ~= nil and o.harm[s] == true end },
        { A, "Cooldown", function(s) return o.cd and o.cd[s] or 0 end },
        { CE, "Now", function() if bar then return bar.s * 1000, bar.e * 1000, bar.channel, bar.spell end end },
        { SQ, "On", function() return o.off ~= true end },
        { SQ, "Setting", function() if o.win == nil then return nil end return math.floor(o.win * 1000 + 0.5), 400 end },
        { SQ, "ReadGCD", function(spell, _, at)
            if o.free and o.free[spell] then return nil end
            if g.gcdAt then return g.gcdAt, g.gcdAt + (o.gcd or 1.5), "the game" end
            return at, at + (o.gcd or 1.5), "the game"
        end },
        { SQ, "DataGCD", function(id) for name in pairs(o.free or {}) do if IDS[name] == id then return 0 end end return 1500 end },
        { SQ, "IsCurrent", function(id) for name in pairs(g.waits) do if IDS[name] == id then return true end end return false end },
        { SQ, "TooSoon", function(msg) return msg == ERR end },
        { SQ, "Wake", function() end },
        { ns.clickSlots, "UseKeyDown", function() return o.keyUp ~= true end },
        { ns.pressFace, "Faces", function() return all end },
        { SQ, "FaceFor", function(list, during, spell) return g.faceFor(list, during, spell, function() return true end, all["1:key"]) end },
    }
    g.faceFor = SQ.FaceFor
    g.faces = all
    function g.at(t) now = 5000 + t; return now end
    -- (As the game tells it: the cast's event, then the cast bar.)
    function g.cast(spell, secs, channel)
        bar = { s = now, e = now + secs, spell = spell, channel = channel }
        n = n + 1
        g.guid, g.gcdAt = "g" .. n, now
        SQ.OnStart(channel and "channel" or "cast", g.guid, IDS[spell], now)
        SQ.Tick(now)
    end
    function g.done() local guid = g.guid; local b = bar; bar = nil; SQ.OnSucceeded(guid, IDS[b.spell], now) end
    function g.instant(spell) g.gcdAt = now; n = n + 1; SQ.OnSucceeded("i" .. n, IDS[spell], now); SQ.Tick(now) end
    function g.push(secs) bar.e = bar.e + secs; SQ.Cast(bar.s * 1000, bar.e * 1000); SQ.Tick(now) end
    -- (inside: what the game says while the click runs)
    function g.press(spell, inside, unit)
        local p0 = SQ.press
        SQ.OnPreClick({ GetName = function() return "Test265355" end }, "key", o.keyUp ~= true, now, function(_, name)
            return name == "type" and "spell" or name == "spell" and spell or name == "unit" and unit or nil
        end)
        if inside then inside(now) end
        SQ.OnPostClick()
        return SQ.press ~= p0 and SQ.press or nil
    end
    function g.refuse(spell, words, guid) SQ.Failed(spell, guid, now); if words then SQ.Said(words, now, false) end end
    function g.tick() return SQ.Tick(now) end
    -- What's on screen: "queued" | "early" | nil, the face, the name beside it.
    function g.shown()
        for id, f in pairs(all) do
            local m = SQ._marks[f]
            if m and m:IsShown() then return m.state, id, m.name:GetText() or "", m end
        end
        return nil
    end
    local function nest(i)
        local s = stand[i]
        if not s then return fn(g) end
        with(s[1], s[2], s[3], function() nest(i + 1) end)
    end
    local ok, err = pcall(nest, 1)
    SQ.OnPostClick()
    SQ.busy, SQ.press, SQ.before = nil, nil, nil
    SQ.Paint(now)
    if not ok then error(err, 0) end
end

ns:Register("test", "spell queue: which moments a press is kept in", function(t)
    local SQ = ns.spellQueue
    local cast = { kind = "cast", s = 10, e = 12.5, gs = 10, ge = 11.5 }
    local function say(b, now, win) local k, left = SQ.Reckon(b, now, win or 0.4); return k, left end
    t:eq(say(cast, 11), false, "in the middle of a cast: too early")
    local k, left = say(cast, 12.2)
    t:ok(k == true and math.abs(left - 0.3) < 0.001, "0.3 s before its end: kept")
    t:eq(say(cast, 12.0, 0.6), true, "a longer window: kept from further back")
    t:eq(say(cast, 12.6), nil, "after it: it goes at once")
    t:eq(say({ kind = "cast", s = 10, e = 11, gs = 10, ge = 11.5 }, 10.9), false, "a cast shorter than the global cooldown: that's what the press waits for")
    t:eq(say({ kind = "gcd", gs = 10, ge = 11.5 }, 10.5), false, "just after an instant spell: too early")
    t:eq(say({ kind = "gcd", gs = 10, ge = 11.5 }, 11.2), true, "the cooldown's last stretch: kept")
    t:eq(say(nil, 5), nil, "nothing runs: nothing to wait for")
    local ch = { kind = "channel", s = 10, e = 18, gs = 10, ge = 11.5 }
    t:eq(say(ch, 14), nil, "a channel: a press cuts it short, none is too early")
    t:eq(say(ch, 17.8), true, "but its last stretch: kept to its end")
    t:ok(not SQ.Open(ch, 11.3, 0.4) and SQ.Open(ch, 17.8, 0.4), "and the bar is blue only there")
    t:ok(SQ.Open(cast, 12.2, 0.4) and not SQ.Open(cast, 11, 0.4) and not SQ.Open(nil, 1, 0.4), "a cast's bar: blue at its end")
    t:eq(SQ.GapAt({ gs = 10, ge = 11.5 }, 10.9, 0.4), nil, "the global cooldown alone: nothing shows at first")
    t:near(SQ.GapAt({ gs = 10, ge = 11.5 }, 11.2, 0.4), 0.8, 0.001, "then its last stretch, as far along as it is")
    t:eq(SQ.GapAt({ kind = "gcd" }, 11, 0.4), nil, "not read: nothing")
end)

ns:Register("test", "spell queue: a heal pressed near the end of a cast shows by the cast bar until it goes off", function(t)
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(2.7)
        local p = g.press(WAIT)
        t:ok(p and p.est == "queued", "0.3 s before the end: kept")
        local how, id, name = g.shown()
        t:eq(how, "queued", "its icon shows")
        t:eq(id, "2:key", "on the button whose spell is being cast, a key's big icon before a small one")
        t:eq(name, "", "no name: it's on you")
        g.at(3.0); g.done()
        g.at(3.04)
        t:eq(g.shown(), "queued", "still there until its cast begins")
        g.cast(WAIT, 2)
        t:eq(g.shown(), nil, "then it's gone")
        local r = ns.db.spellQueue.by["400"]
        t:ok(r and r.rows[2] and r.rows[2].followed == 1 or r and r.rows[3] and r.rows[3].followed == 1, "and counted as cast")
        t:near(r.kept[1], 0.3, 0.002, "how long before the end it was pressed")
        t:near(r.after, 0.04, 0.002, "and how soon after the end it began")
    end)
end)

ns:Register("test", "spell queue: the same heal again counts once the first is done, not as its own end", function(t)
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(2.8)
        t:ok(g.press(HEAL), "the spell being cast, pressed again")
        g.at(3.0); g.done(); g.tick()
        t:eq(g.shown(), "queued", "the first one's end isn't the second one's start")
        g.at(3.05); g.cast(HEAL, 3)
        t:eq(g.shown(), nil, "its own start is")
        t:eq(ns.spellQueue.press, nil, "nothing waits any more")
    end)
end)

ns:Register("test", "spell queue: too early shows in grey for a moment, and the latest press counts", function(t)
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(1)
        t:eq(g.press(WAIT).est, "early", "2 s before the end")
        local how, _, _, m = g.shown()
        t:eq(how, "early", "in grey")
        t:ok(m ~= nil, "on the same face")
        g.at(1.3); g.tick()
        t:eq(g.shown(), "early", "for a moment")
        g.at(1.7); g.tick()
        t:eq(g.shown(), nil, "then it's gone")
        g.at(2.7); g.press(BOLT)
        g.at(2.8); g.press(WAIT)
        t:eq(g.shown(), "queued", "pressed in time")
        t:eq(ns.spellQueue.press.spell, WAIT, "the latest press takes the other's place")
        g.at(3); g.done()
        g.at(3.6); g.tick()
        t:eq(g.shown(), nil, "nothing came of it: gone")
        t:eq(ns.spellQueue.press, nil, "and over")
        local n = 0
        for _, row in pairs(ns.db.spellQueue.by["400"].rows) do n = n + (row.replaced or 0) + (row.nothing or 0) end
        t:eq(n, 3, "all three are in the record")
    end)
end)

ns:Register("test", "spell queue: a press the game refuses isn't queued", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4 }, function(g)
        -- Refused as too early while Flow thought it was in time: the game's word goes, and it's noted.
        g.at(0); g.cast(HEAL, 3)
        g.at(2.7)
        g.press(WAIT, function() g.refuse(WAIT, ERR) end)
        t:eq(g.shown(), "early", "\"not yet\": grey")
        t:ok(SQ.press.odd ~= nil, "Flow had it wrong: noted")
        -- Refused for something else: nothing shows, it isn't about the time.
        g.at(2.8)
        g.press(BOLT, function() g.refuse(BOLT, "Out of range 265355") end)
        t:eq(g.shown(), nil, "out of range: no icon, no grey")
        t:eq(SQ.press.odd, nil, "and nothing to note")
        -- The words alone, during the click.
        g.at(2.85)
        g.press(WAIT, function(now) SQ.Said("Not enough mana 265355", now, true) end)
        t:eq(g.shown(), nil, "no mana, said as you clicked: no icon")
        -- Words that have nothing to do with the press.
        g.at(2.9); g.press(BOLT); g.at(2.95); SQ.Said("You are too far away 265355", 5002.95, false)
        t:eq(g.shown(), "queued", "another message of the game's: still queued")
        SQ.Failed(HEAL, "other", 5002.95)
        t:eq(g.shown(), "queued", "another spell's failure: still queued")
    end)
end)

ns:Register("test", "spell queue: a late no goes to the press it's about", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(2.5); g.press(WAIT)
        g.at(2.65); g.press(WAIT)
        t:ok(SQ.before and SQ.before.est == "early" and SQ.press.est == "queued", "too early, then in time")
        g.at(2.7); SQ.Failed(WAIT, nil, 5002.7)
        t:eq(g.shown(), "queued", "the no is the first one's")
        t:ok(SQ.before.refused, "which is marked refused")
        g.at(3); g.done(); g.at(3.03); g.cast(WAIT, 2)
        local r = ns.db.spellQueue.by["400"]
        t:near(r.refused[1], 0.5, 0.002, "refused at 0.5 s")
        t:near(r.kept[1], 0.35, 0.002, "kept at 0.35 s")
    end)
end)

ns:Register("test", "spell queue: where the game says what waits, its word goes", function(t)
    local SQ, L = ns.spellQueue, ns.spellQueueLog
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(2.2); g.press(WAIT)
        t:eq(g.shown(), "early", "Flow reckons it's too early")
        g.waits[WAIT] = true
        g.at(2.25); g.tick()
        t:eq(g.shown(), "queued", "the game says it waits: shown as queued")
        t:ok(SQ.press.odd ~= nil, "and noted")
        g.waits[WAIT] = nil
        g.at(2.4); g.tick()
        t:eq(g.shown(), nil, "the game lets it go: gone")
        -- Its "no" counts only once it has shown that it says "yes".
        g.at(2.65); g.press(BOLT); g.at(2.85); g.tick()
        t:eq(g.shown(), "queued", "not proved on this client: Flow's own reckoning stands")
        with(L, "Tells", function() return true end, function() g.at(2.9); g.tick() end)
        t:eq(g.shown(), nil, "proved: nothing waits, nothing shows")
    end)
    t:ok(not SQ.Tells(2, 0) and SQ.Tells(3, 0), "three times is proof")
    t:ok(not SQ.Tells(5, 1) and SQ.Tells(20, 2), "with hardly a miss")
end)

ns:Register("test", "spell queue: an instant spell's global cooldown shows only at its end", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4, free = { [SHOUT] = true } }, function(g)
        g.at(0); g.instant(BOLT)
        g.at(0.5)
        t:eq(SQ.Gap(5000.5), nil, "a second to go: nothing on screen")
        g.press(HEAL)
        t:eq(g.shown(), "early", "a press now is too early")
        t:eq(select(2, g.shown()), "1:key", "beside the spell just cast")
        g.at(1.2)
        local p, spell = SQ.Gap(5001.2)
        t:near(p, 0.8, 0.001, "its last stretch: the bar shows")
        t:eq(spell, BOLT, "on the spell just cast")
        g.press(HEAL)
        t:eq(g.shown(), "queued", "and a press is kept")
        local busy = SQ.busy
        SQ.OnSucceeded("passive", IDS[WAIT], 5001.2)
        t:ok(SQ.busy == busy, "something of yours that went off by itself changes nothing")
        t:eq(g.press(SHOUT), nil, "a spell off the global cooldown goes at once: nothing to show")
        t:eq(g.shown(), "queued", "and what waits still does")
        g.at(1.52); g.press(HEAL); g.instant(HEAL)
        g.at(1.6)
        t:eq(g.shown(), nil, "gone off")
        g.at(4); t:eq(g.tick(), false, "all over: Flow stops looking")
        t:eq(SQ.busy, nil, "nothing runs")
    end)
end)

ns:Register("test", "spell queue: a channelled spell never makes a press too early", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 8, true)
        g.at(4)
        t:eq(g.press(WAIT), nil, "in its middle: the press cuts it, nothing waits")
        t:eq(g.shown(), nil, "no grey")
        g.at(7.7)
        t:ok(SQ.Blue(5007.7), "its last stretch: blue")
        g.press(WAIT)
        t:eq(g.shown(), "queued", "and kept")
        t:ok(not ns.spellQueueLog.Counts(SQ.press), "a channel says nothing about the window")
    end)
end)

ns:Register("test", "spell queue: fishing, the food before it and reeling in are left alone", function(t)
    local SQ, L = ns.spellQueue, ns.spellQueueLog
    local line = { kind = "channel", spell = SQ.LINE, s = 10, e = 30, gs = 10, ge = 11.5 }
    t:ok(not SQ.Open(line, 29.8, 0.4), "the line's last moment isn't blue: that press reels in")
    t:ok(SQ.Open({ kind = "channel", spell = BOLT, s = 10, e = 30 }, 29.8, 0.4), "another channel's is")
    play({ win = 0.4 }, function(g)
        local b = { GetName = function() return "Fish265355" end }
        local function click(kind, spell, down, now)
            SQ.OnPreClick(b, "key", down, now, function(_, name)
                return name == "type" and kind or name == "spell" and spell or name == "item" and "item:1" or nil
            end)
            SQ.OnPostClick()
        end
        click("spell", SQ.LINE, true, 5000)
        t:eq(next(L.down), nil, "the key that casts the line isn't watched as held")
        g.at(0.1); g.cast(SQ.LINE, 20, true)
        click("interact", nil, true, 5010); click("interact", nil, false, 5010.1)
        t:eq(SQ.press, nil, "reeling in: nothing queued")
        SQ.OnStopped(g.guid, 5010.2)
        click("item", nil, true, 5010.3)
        t:eq(SQ.press, nil, "eating the fish first: an item, nothing queued")
        t:eq(g.shown(), nil, "no icon, no grey")
        -- A spell's key whose press became something else while it was down.
        click("spell", HEAL, true, 5012)
        t:ok(next(L.down) ~= nil, "a spell's key is watched")
        click("interact", nil, false, 5012.2)
        t:eq(next(L.down), nil, "and let go whatever the press holds by then")
    end)
end)

ns:Register("test", "spell queue: a cast set back by a hit takes the queued spell with it", function(t)
    local SQ, L = ns.spellQueue, ns.spellQueueLog
    play({ win = 0.4 }, function(g)
        g.at(0); g.cast(HEAL, 3)
        g.at(2.7); g.press(WAIT)
        g.push(0.5)
        t:near(SQ.press.free, 5003.5, 0.001, "it waits for the new end")
        t:ok(not L.Counts(SQ.press), "and isn't counted: the end isn't where it was")
        g.at(3.3); g.tick()
        t:eq(g.shown(), "queued", "still there past the old end")
        SQ.OnStopped(g.guid, 5003.3)
        g.at(3.9); g.tick(); g.at(4.2); g.tick()
        t:eq(g.shown(), nil, "you moved, the cast stopped: it fell away")
    end)
end)

ns:Register("test", "spell queue: a queued heal says who it's for, unless that's you", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4, harm = { [BOLT] = true } }, function(g)
        local me = A.Safe((UnitName("player")))
        t:eq(SQ.Who(WAIT, "Ann265355"), "Ann265355", "someone else")
        t:eq(SQ.Who(WAIT, "Ann265355-Realm"), "Ann265355", "without the realm")
        if me then t:eq(SQ.Who(WAIT, me), nil, "you: no name") end
        t:eq(SQ.Who(WAIT, ""), nil, "nobody: no name")
        t:eq(SQ.Who(BOLT, "Boar265355"), nil, "an attack: no name")
        g.at(0); g.cast(HEAL, 3)
        g.at(2.7)
        g.press(WAIT, function(now) SQ.OnSent(nil, IDS[WAIT], "Ann265355", "w1", now) end)
        local how, _, name = g.shown()
        t:eq(how, "queued", "queued")
        t:eq(name, WAIT .. ": Ann265355", "its spell and the name")
        g.at(2.75); SQ.Failed(WAIT, "older", 5002.75)
        t:eq(g.shown(), "queued", "an answer about another cast (the game numbers them) isn't its own")
    end)
end)

ns:Register("test", "spell queue: a spell from your own bars shows when the game says so", function(t)
    local SQ = ns.spellQueue
    play({ win = 0.4 }, function(g)
        local bars = { [3] = 6603, [7] = IDS[HEAL], [12] = IDS[WAIT] }
        local function action(slot) if bars[slot] then return "spell", bars[slot] end end
        local function current(slot) return bars[slot] ~= nil end
        t:eq(SQ.OnBars(5000, 12, action, current), nil, "no cast on: not looked at")
        g.at(0); g.cast(HEAL, 3)
        g.at(2.8)
        g.waits[WAIT] = true
        local p = SQ.OnBars(5002.8, 12, action, current)
        t:ok(p and p.spell == WAIT, "the one that waits: not Attack, not the spell being cast")
        t:eq(g.shown(), "queued", "it shows")
        t:eq(SQ.OnBars(5002.8, 12, action, current), nil, "once")
        SQ.press = nil
        g.waits[WAIT] = nil
        SQ.OnSent(nil, IDS[WAIT], nil, "s1", 5001)
        t:ok(SQ.press and SQ.press.bar and SQ.press.est == "early", "sent from a bar, too early")
        t:eq(g.shown(), nil, "a press that isn't Flow's shows no grey")
    end)
end)

ns:Register("test", "spell queue: every press of the Flow buttons is read as the game reads it", function(t)
    local SQ = ns.spellQueue
    local attrs = { ["key"] = { type = "spell", spell = HEAL, unit = "" }, ["carealt"] = { type = "spell", spell = WAIT, unit = "party1" },
        ["heal"] = { type = "macro" }, ["LeftButton"] = { type = "item", item = "item:1" }, ["more"] = { type = "spell" } }
    local function get(_, name, button) return attrs[button] and attrs[button][name] end
    local s, u = SQ.ReadPress(nil, "key", get)
    t:ok(s == HEAL and u == nil, "the key, no unit of its own")
    s, u = SQ.ReadPress(nil, "carealt", get)
    t:ok(s == WAIT and u == "party1", "Alt, on someone")
    t:eq(SQ.ReadPress(nil, "heal", get), nil, "an empty press: nothing")
    t:eq(SQ.ReadPress(nil, "LeftButton", get), nil, "an item: the game queues none")
    t:eq(SQ.ReadPress(nil, "more", get), nil, "a spell press with no spell: nothing")
    t:ok(SQ.Acts(true, true) and not SQ.Acts(false, true), "cast on key down: the key coming up isn't a second press")
    t:ok(SQ.Acts(false, false) and not SQ.Acts(true, false), "cast on key up: the other way")
    t:ok(SQ.Acts(nil, true), "a client that doesn't say: the click counts")
    for _, name in ipairs({ "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }) do
        local has = false
        for _, b in ipairs(SQ.BUTTONS) do has = has or b == name end
        t:ok(has, name .. " is listened to")
    end
end)

ns:Register("test", "click: a press of a Flow button during a cast is seen, and its icon is made ahead", function(t)
    local SQ = ns.spellQueue
    local b = CreateFrame("Button", nil, UIParent)
    b:SetScript("PreClick", function() end)
    b:SetScript("PostClick", function() end)
    t:ok(SQ.Hook(b), "a button is hooked")
    t:ok(not SQ.Hook(b), "once")
    b:SetAttribute("type", "spell"); b:SetAttribute("spell", WAIT)
    play({ win = 0.4 }, function(g)
        local now = GetTime()
        SQ.busy = { kind = "cast", spell = HEAL, at = now - 2.8, s = now - 2.8, e = now + 0.2, gs = now - 2.8, ge = now - 1.3 }
        with(SQ, "ReadPress", function(f) return f:GetAttribute("spell") end, function()
            t:runs("the click", b:GetScript("PreClick"), b, "LeftButton", true)
            t:runs("and its end", b:GetScript("PostClick"), b, "LeftButton", true)
        end)
        t:ok(SQ.press and SQ.press.spell == WAIT, "the press is known")
        t:eq(g.shown(), "queued", "and shown")
        SQ.press = nil
        b:GetScript("PreClick")(b, "RightButton", true)
        t:eq(SQ.press, nil, "a right-click casts nothing")
    end)
    SQ._hooked[b] = nil
    b:Hide()
end)

ns:Register("test", "click: \"Show what's queued to cast next\" turns it all off", function(t)
    local SQ = ns.spellQueue
    local def
    for _, d in ipairs(ns.settings.extraChecks or {}) do if d.label == "Show what's queued to cast next" then def = d end end
    t:ok(def ~= nil, "it's in Flow Settings")
    if not def then return end
    t:eq(def.window, "buttons", "with the buttons' settings")
    local r = ns.db.rotation
    local was = r and r.spellQueue
    t:runs("unticked", def.set, false)
    t:ok(not SQ.On() and not def.get(), "off")
    SQ.busy = { kind = "gcd", spell = BOLT, at = 1, gs = 1, ge = 2.5 }
    t:ok(SQ.Gap(2.3) == nil and not SQ.Blue(2.3), "no blue bar")
    t:runs("ticked", def.set, true)
    t:ok(SQ.On() and def.get(), "on")
    ns.db.rotation.spellQueue = nil
    t:ok(SQ.On(), "and on until you say otherwise")
    SQ.busy = nil
    if ns.db.rotation then ns.db.rotation.spellQueue = was end
end)

ns:Register("test", "spell queue: the cast bar turns blue, on the faces that hold the spell", function(t)
    local CE = ns.castEdge
    if InCombatLockdown() then return end
    local all = madeFaces()
    local function yes() return true end
    CE.Draw(0.5, HEAL, false, all, yes, all["1:key"])
    local bar = CE._bars[all["2:key"]]
    t:ok(bar and bar:IsShown() and bar.blue == false, "casting: the bar, gold")
    CE.Draw(0.9, HEAL, true, all, yes, all["1:key"])
    t:eq(bar.blue, true, "a press now is kept: blue")
    t:ok(CE._bars[all["3:shift"]]:IsShown(), "a small icon with the same spell too")
    CE.Draw(nil)
    t:ok(not bar:IsShown(), "nothing on: no bar")
end)

ns:Register("test", "spell queue: which button the icon goes to", function(t)
    local SQ = ns.spellQueue
    local a, b, c, one = { faceSpell = HEAL }, { faceSpell = HEAL }, { faceSpell = WAIT }, { faceSpell = BOLT }
    local all = { ["1:key"] = one, ["2:shift"] = a, ["3:key"] = b, ["4:alt"] = c }
    local function yes() return true end
    t:eq(SQ.FaceFor(all, HEAL, WAIT, yes, one), b, "where the cast bar is, a big icon first")
    t:eq(SQ.FaceFor(all, HEAL, WAIT, function(f) return f ~= b end, one), a, "that one hidden: the small one")
    t:eq(SQ.FaceFor(all, "Hearthstone 265355", WAIT, yes, one), one, "a cast from your own bars: its cast bar is on button 1")
    t:eq(SQ.FaceFor(all, "Hearthstone 265355", WAIT, function(f) return f ~= one end, one), c, "button 1 hidden: the press's own icon")
    t:eq(SQ.FaceFor(all, HEAL, WAIT, function() return false end, one), nil, "nothing on screen: nowhere")
    t:ok(SQ.Size(22) == 12 and SQ.Size(50) == 21 and SQ.Size(200) == 24 and SQ.Size(nil) == 12, "its size follows the button's")
end)

ns:Register("test", "spell queue: the record says how long the window is", function(t)
    local L = ns.spellQueueLog
    local function soon(m) return m == ERR end
    t:eq(L.Outcome({ est = "early", refused = true }, soon), "refused", "too early")
    t:eq(L.Outcome({ est = "queued", refused = true, words = ERR }, soon), "refused", "the game's words for it")
    t:eq(L.Outcome({ est = "queued", refused = true, words = "x" }, soon), "other", "refused for something else")
    t:eq(L.Outcome({ how = "followed" }, soon), "followed", "it went off")
    t:eq(L.Outcome({ how = "another spell went" }, soon), "nothing", "another went")
    t:ok(not L.Counts({ left = 0.2, cd = true }) and not L.Counts({ left = 0.2, moved = true }) and L.Counts({ left = 0.2, kind = "cast" }), "what says nothing about the window is left out")
    local r = {}
    for i = 1, 8 do L.Add(r, { left = 0.05 * i, spell = WAIT, during = HEAL, t = 1, free = 2, told = 1.1, sent = 1, after = 0.02 }, "followed") end
    for i = 1, 6 do L.Add(r, { left = 0.38 + 0.05 * i }, "refused") end
    t:eq(r.n, 14, "all counted")
    t:eq(#r.kept, L.EDGE, "the longest five are kept")
    t:near(r.kept[1], 0.4, 0.001, "longest first")
    t:near(r.refused[1], 0.43, 0.001, "shortest refused first")
    local words, mid = L.Verdict(r.kept, r.refused)
    t:ok(words:find("between 0.35 and 0.48", 1, true) ~= nil, "in words: " .. words)
    t:near(mid, 0.415, 0.001, "about 0.4 s")
    t:ok(L.Verdict({}, {}):find("too few", 1, true) ~= nil, "nothing yet: said so")
    t:ok(L.Verdict({ 0.4, 0.38, 0.3 }, {}):find("at least 0.38", 1, true) ~= nil, "none refused: at least")
    t:ok(L.Verdict({ 1.2, 0.9, 0.8 }, { 0.3, 0.4, 0.5 }):find("no clear edge", 1, true) ~= nil, "they overlap: no number is made up")
    t:eq(r.yes, 8, "the game's own answer is counted")
    local text = table.concat(L.SetLines("400", r), "\n")
    t:ok(text:find("with 400 ms: 14 press", 1, true) ~= nil and text:find("too early", 1, true) ~= nil, "in the diagnostics")
    ns.db.spellQueue.by["400"] = r
    t:ok(L.Tells(), "eight times out of eight: the game says")
    t:runs("the whole section", L.Lines)
    -- Each setting apart, and only the last few.
    with(ns.spellQueue, "ms", 600, function() L.Keep({ left = 0.5, kind = "cast", est = "queued", how = "followed", spell = WAIT, t = 1, free = 1.5 }) end)
    t:ok(ns.db.spellQueue.by["600"].n == 1 and ns.db.spellQueue.by["400"].n == 14, "another setting has counts of its own")
end)

ns:Register("test", "spell queue: a key held down is watched", function(t)
    local L = ns.spellQueueLog
    local b = { GetName = function() return "Held265355" end }
    L.Key(b, "key", true, HEAL, 100)
    L.Went(HEAL); L.Went(WAIT)
    t:eq(L.Key(b, "key", false, HEAL, 100.4), nil, "a tap: nothing")
    L.Key(b, "key", true, HEAL, 200)
    L.Went(HEAL); L.Went(HEAL)
    L.Key(b, "key", true, HEAL, 201)
    local h = L.Key(b, "key", false, HEAL, 203.5)
    t:ok(h and h.secs == 3.5 and h.casts == 2 and h.downs == 2, "held 3.5 s: twice cast, the button pressed twice")
    t:eq(next(L.down), nil, "let go")
    L.Key(b, "key", true, HEAL, 210)
    L.Key(b, "key", true, HEAL, 225)
    t:eq(L.Key(b, "key", false, HEAL, 225.1), nil, "the first one's coming up was never told: two taps, not a hold of 15 s")
    L.Key(b, "key", nil, HEAL, 300)
    t:eq(next(L.down), nil, "a client that doesn't say down or up: nothing")
    t:ok(table.concat(L.Lines(), "\n"):find("held 3.5 s: " .. HEAL .. " went off 2 time", 1, true) ~= nil, "in the diagnostics")
end)

ns:Register("test", "click: \"Queue a spell this early\" sets the game's setting only when you pick a time", function(t)
    local SQ, L = ns.spellQueue, ns.spellQueueLog
    local item = ns:Get("setupItem", "spellQueue")
    t:ok(item and item.why:find("drawback", 1, true) ~= nil, "a suggested WoW setting that says its drawback")
    t:ok(item.suggested == nil and item.isOn == nil and item.default == nil, "\"Use Flow's suggestions\" and Apply leave it alone")
    with(SQ, "Setting", function() return nil end, function() t:ok(not item.available(), "a client without it: no row") end)
    local value, said = 400, nil
    with(SQ, "Setting", function() return value, 400 end, function()
        t:ok(item.available() and item.get() == 400 and item.now() == "0.4", "it says what it is now")
        t:eq(#item.choices(), 5, "five times to pick from")
        value = 350
        t:ok(#item.choices() == 6 and item.choices()[2][1] == "0.35", "one of your own is there too")
        with(ns, "Print", function(_, line) said = line end, function()
            local read = function() return value end
            t:eq(L.Choose(600, function(v) value = v end, read), 600, "taken")
            t:eq(said, nil, "nothing to say")
            t:eq(L.Choose(1000, function() value = 400 end, read), 400, "the game keeps it at 0.4")
            t:ok(said and said:find("400", 1, true) ~= nil, "said so")
            L.Choose(800, function() error("locked 265355") end, read)
        end)
        t:eq(ns.db.spellQueue.asked["1000"], "400", "what the game accepts is kept for the diagnostics")
        t:ok(ns.db.spellQueue.asked["800"]:find("error", 1, true) ~= nil, "an error too")
        -- The buttons of the row, as a click runs them.
        local picked
        with(ns, "AfterCombat", function(_, fn) fn() return false end, function()
            with(L, "Choose", function(ms) picked = ms end, function() t:runs("a click", item.set, 600) end)
        end)
        t:eq(picked, 600, "sets the one you clicked")
    end)
    local row = _G.FlowSettings and _G.FlowSettings.suggestChoices and _G.FlowSettings.suggestChoices[1]
    if row then
        local picked
        with(ns, "AfterCombat", function(_, fn) fn() return false end, function()
            with(L, "Choose", function(ms) picked = ms end, function()
                local btn = row.buttons[1]
                t:runs("its button on the page", btn:GetScript("OnClick"), btn)
                t:eq(picked, btn.value, "sets its own value")
            end)
        end)
    end
end)
