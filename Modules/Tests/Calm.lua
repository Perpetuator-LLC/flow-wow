-- Self-tests: what follows you around looks once a second while nothing goes on (Calm.lua, 26.53.88).
local _, ns = ...

-- Seconds of made-up frames for jobs with these paces. busy(now): what's going on. -> { times each ran }, frames any ran in
local function play(secs, every, busy)
    local CA = ns.calm
    local ran, since, frames = {}, {}, 0
    local wasBusy = CA.Busy
    local at = 1000
    CA.Busy = function() CA.at = at; return busy(at - 1000) end
    for i = 1, #every do ran[i], since[i] = 0, 0 end
    local ok, err = pcall(function()
        for _ = 1, secs * 50 do
            at = at + 0.02
            local any = false
            for i, gap in ipairs(every) do
                since[i] = since[i] + 0.02
                if since[i] >= gap() then ran[i], since[i], any = ran[i] + 1, 0, true end
            end
            if any then frames = frames + 1 end
        end
    end)
    CA.Busy = wasBusy
    if not ok then error(err, 0) end
    return ran, frames
end

ns:Register("test", "calm: a made-up ten seconds, with nothing going on and with an enemy targeted", function(t)
    local CA = ns.calm
    local every = { CA.Gap(0.1), CA.Gap(0.25), CA.Gap(function() return 0.25 end), CA.Gap(0.2, function() return 0.5 end) }
    local ran, frames = play(10, every, function() return false end)
    for i = 1, 3 do t:near(ran[i], 10, 1, "nothing going on: once a second, whatever its pace is") end
    t:ok(frames <= 11 + ran[4], "and the three in the same frame, so one plan of the buttons does for all (" .. frames .. ")")
    t:near(ran[4], 20, 2, "times running on the cooldown row: twice a second")
    ran = play(10, every, function() return true end)
    t:ok(ran[1] >= 80, "an enemy targeted or a fight: as often as ever (" .. ran[1] .. ")")
    t:ok(ran[2] >= 35, "each at its own pace (" .. ran[2] .. ")")
    -- Something happens at 5.5 s, half a second after a beat.
    local first
    play(6, { function()
        local gap = CA.Gap(0.25)()
        if not first and CA.at - 1000 >= 5.5 and gap == 0.25 then first = CA.at - 1000 end
        return gap
    end }, function(now) return now >= 5.5 end)
    t:near(first, 5.5, 0.05, "something happened: looked at in that very frame, not at the next beat")
end)

ns:Register("test", "calm: what counts as something going on", function(t)
    local CA = ns.calm
    local quiet = { now = 100, till = 99 }
    t:eq(CA.BusyAt(quiet), false, "no fight, no enemy, no cast, nothing lately")
    for _, what in ipairs({ "fight", "enemy", "casting", "setup" }) do
        t:eq(CA.BusyAt({ now = 100, till = 99, [what] = true }), true, what)
    end
    t:eq(CA.BusyAt({ now = 100, till = 100.5 }), true, "a moment after something happened")
    CA.till = 0
    CA.Stir()
    t:near(CA.till, GetTime() + CA.LINGER, 0.01, "it lingers")
    CA.Stir(CA.AFTER)
    CA.Stir()
    t:near(CA.till, GetTime() + CA.AFTER, 0.01, "a short one never cuts a longer one off")
    CA.till = 0
    t:eq(CA.Clicked({ WorldFrame }), false, "a click on the world is how you turn")
    t:eq(CA.till, 0, "so nothing stirs")
    t:eq(CA.Clicked({ UIParent }), true, "a click on a window may be a setting")
    t:ok(CA.till > GetTime(), "so the buttons look")
end)

ns:Register("test", "calm: the cast bar on the icons sleeps with nothing to draw, and a cast wakes it", function(t)
    local CE, SQ = ns.castEdge, ns.spellQueue
    local wasNow, wasTime, wasGap = CE.Now, CE.AWAKE, SQ.Gap
    CE.Now, SQ.Gap = function() return nil end, function() return nil end
    CE.AWAKE = -1
    local ok, err = pcall(function()
        CE.Wake()
        t:ok(CE.Awake(), "a cast begins: it looks each frame")
        CE.Look()
        t:ok(not CE.Awake(), "nothing cast and no cooldown: its frame is hidden, so nothing runs")
        SQ.busy = { kind = "gcd", gs = GetTime(), ge = GetTime() + 1.5 }
        CE.Wake()
        CE.Look()
        t:ok(CE.Awake(), "a global cooldown running: it stays, the last stretch turns blue")
        SQ.busy = nil
        CE.Now = function() return (GetTime() - 1) * 1000, (GetTime() + 1) * 1000, false, "Wrath" end
        CE.Look()
        t:ok(CE.Awake(), "a cast on: it stays")
    end)
    CE.Now, CE.AWAKE, SQ.Gap = wasNow, wasTime, wasGap
    CE.Draw(nil)
    CE.Wake()   -- (as it was, for a cast you're in the middle of)
    if not ok then error(err, 0) end
end)

ns:Register("test", "calm: the glint looks every frame only while it runs", function(t)
    local S = ns.sheen
    local wasOn, wasAt, wasGap = S.On, S.At, S.gap
    local ok, err = pcall(function()
        S.On = function() return false end
        S.Look()
        t:eq(S.gap, S.NONE, "switched off: a look now and then")
        S.On = wasOn
        S.At = function() return nil end
        S.Look()
        t:ok(S.gap >= S.BETWEEN, "between two trips: ten times a second at most")
    end)
    S.On, S.At, S.gap = wasOn, wasAt, wasGap
    if not ok then error(err, 0) end
end)

ns:Register("test", "calm: your form and your effects read once a frame are what the game says", function(t)
    local A = ns.api
    local want
    for _, s in ipairs(A.StanceSpells()) do if s.active then want = s.name break end end
    t:eq(A.Form(), want, "your form, as the list of forms has it")
    t:eq(A.Form(), want, "and asked again")
    local list = C_UnitAuras and A.Buffs("player")
    if not list then return end   -- (this client's older call, or the game hides them now)
    for _ = 1, 2 do
        for i, row in ipairs(list) do
            local how, name = A.AuraAt("player", i, "HELPFUL")
            t:eq(how, "on", "effect " .. i)
            t:eq(name, row.name, "by its name")
        end
        if #list < 40 then t:eq((A.AuraAt("player", #list + 1, "HELPFUL")), "over", "and no more") end
    end
    if list[1] then t:eq((A.Buff("player", list[1].name)), true, "found by its name") end
    t:eq((A.Buff("player", "No Such Blessing")), false, "one you haven't")
    local s1, d1 = A.CooldownRaw(ns.spellQueue.GCD_SPELL)
    local s2, d2 = A.CooldownRaw(ns.spellQueue.GCD_SPELL)
    t:eq(s1, s2, "a cooldown asked twice: the same start")
    t:eq(d1, d2, "and length")
end)
