-------------------------------------------------------------------------------
-- Flow - Tests/LookOnly.lua
-- Ctrl with Flow Look's key only targets and marks (26.53.278, Nav/LookOnly.lua): its macro played line by line on the field of
-- mobs of Tests/LookKey.lua, its key, what's said while Ctrl is down; and people: known as such, an eye for every errand.
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local field = ns.tests.lookField
local function nop() end
-- Keeps these fields of ns.look over fn.
local function kept(fields, fn)
    local L, was = ns.look, {}
    for i, k in ipairs(fields) do was[i] = L[k] end
    local ok, err = pcall(fn)
    for i, k in ipairs(fields) do L[k] = was[i] end
    if not ok then error(err, 0) end
end

local COWL, FF = "Marez Cowl", { spell = "Faerie Fire" }
local function named(...)
    local out = {}
    for i, n in ipairs({ ... }) do out[i] = { name = n, whole = true } end
    return out
end
local function only(pick, entries, mark, o)
    local opts = { exact = true, only = { mark = mark } }
    for k, v in pairs(o or {}) do opts[k] = v end
    return ns.look.KeyBody(pick, entries, nil, opts)
end

ns:Register("test", "look only: the lines of the key that only marks, and nothing in them that could break stealth", function(t)
    local L = ns.look
    t:eq((only({ how = "look" }, named(COWL), 2)), "/click FlowLookButton mark\n/cleartarget [nocombat][dead][noharm]\n/targetexact [@target,noexists] Marez Cowl\n"
        .. "/tm [@target,nocombat,harm]2\n/targetlasttarget [@target,noexists]", "one mob, none in sight")
    t:eq((only({ how = "keep" }, named(COWL), 2)), "/click FlowLookButton mark\n/cleartarget [dead][noharm]\n/targetexact [@target,noexists] Marez Cowl\n"
        .. "/tm [@target,nocombat,harm]2\n/targetlasttarget [@target,noexists]", "it's your target: kept")
    t:ok(not (only({ how = "keep" }, named(COWL), nil)):find("/tm", 1, true), "it has its mark: no second /tm, which would take it off")
    t:eq((L.KeyBody({ how = "look" }, named(COWL), FF, { exact = true, show = true })), "#showtooltip\n/click FlowLookButton\n/stopmacro [combat,harm,nodead]\n/cleartarget\n"
        .. "/targetexact [@target,noexists] Marez Cowl\n/cast [@target,harm,nodead] Faerie Fire\n/targetlasttarget [@target,noexists]", "the tagging key's")
    -- Every state, one name and many: no cast, no attack, no pet, and as many names as the tagging one has room for.
    local many = {}
    for i = 1, 12 do many[i] = { name = "Very Long Mob Name Number " .. i, whole = true } end
    local formed = { spell = "Faerie Fire", inForm = "Faerie Fire (Feral)", cond = "form:1/3" }
    for _, how in ipairs({ "look", "keep", "none", "plate" }) do
        for n = how == "look" and 0 or 5, 7, how == "look" and 1 or 2 do
            local pick = { how = how, unit = "nameplate12", careful = n % 2 == 1, leave = n % 4 > 1, try = n > 3 and "nameplate12" or nil }
            for _, list in ipairs({ named(COWL), many }) do
                local body, out, fits = only(pick, list, 2)
                t:ok(fits and #body <= L.MACRO_MAX, how .. ": " .. #body .. " letters")
                for _, bad in ipairs({ "/cast", "attack", "/pet", "#showtooltip", "/use", "/cancelform", "/say" }) do t:ok(not body:find(bad, 1, true), how .. ": no " .. bad) end
                t:ok(L.IsOurs(body), how .. ": the press is counted")
                for _, info in ipairs({ FF, formed }) do
                    local _, lost = L.KeyBody(pick, list, info, { exact = true })
                    t:ok(#out <= #lost, string.format("%s: no more names left out (%d) than the tagging key's (%d)", how, #out, #lost))
                end
            end
        end
    end
end)

ns:Register("test", "look only: played on a field: targeted and marked near and far, once, never let go, nothing cast", function(t)
    local L, press, mob = ns.look, field.press, field.mob
    local CREEPER = named("Plains Creeper")
    -- One Ctrl press with the field as it is: the same steps as L.Apply.
    local function go(w, o)
        o = o or {}
        local cands = {}
        for _, m in ipairs(w.mobs) do
            local isTarget = m == w.target
            local mark = m.mark
            if mark and o.hides then mark = false end   -- (as the game does on Forever)
            if m.name == "Plains Creeper" and (isTarget or m.plate) then
                cands[#cands + 1] = { unit = isTarget and "target" or m.plate, name = m.name, isTarget = isTarget, dead = m.dead == true, tapped = m.taken == true,
                    inRange = m.at <= 30, near = m.at <= 10 and 1 or m.at <= 28 and 2 or nil, mark = mark }
            end
        end
        local pick, seen = L.OnlyPick(cands)
        local mark = L.OnlyMark(pick, seen, { mark = 2, now = 100, lately = o.lately })
        local cast = press(w, (only(L.PlateOff(pick, o.plates), CREEPER, mark)))
        t:eq(cast, nil, "nothing is ever cast")
        return pick
    end
    for _, plates in ipairs({ false, true }) do
        for _, at in ipairs({ 5, 25, 60 }) do
            for _, plate in ipairs({ "nameplate3", false }) do
                local one = mob(at, { plate = plate or nil })
                local w = { mobs = { one } }
                go(w, { plates = plates })
                local how = at .. " yards, " .. (plate and "in sight" or "by its name alone")
                t:ok(w.target == one and one.mark == 2, how .. ": targeted and marked with one press")
                go(w, { plates = plates, hides = true })
                t:ok(w.target == one and one.mark == 2, how .. ": pressed again, still yours and still marked")
            end
        end
    end
    -- Your own target is never given up for a closer one.
    local far, near = mob(60), mob(5, { plate = "nameplate4" })
    local w = { mobs = { far, near }, target = far }
    go(w)
    t:ok(w.target == far and far.mark == 2 and not near.mark, "the one you have, not the closer one")
    -- Two in sight, one marked already: which one the name finds isn't known, so that press only targets; the next one marks.
    local a, b = mob(20, { plate = "nameplate1", mark = 2 }), mob(12, { plate = "nameplate2" })
    w = { mobs = { a, b } }
    go(w)
    t:ok(w.target == b and not b.mark and a.mark == 2, "targeted only")
    go(w)
    t:ok(b.mark == 2, "then marked")
    -- Marked, then out of sight: found by name again, its mark stays.
    local gone = mob(50, { mark = 2 })
    w = { mobs = { gone } }
    go(w, { lately = true })
    t:ok(w.target == gone and gone.mark == 2, "one marked a while ago keeps its mark")
    -- Someone else's, the only one in sight: as the tagging key, left alone.
    local taken = mob(12, { plate = "nameplate1", taken = true })
    w = { mobs = { taken } }
    go(w)
    t:ok(not w.target and not taken.mark, "someone else's: neither")
    -- In a fight it targets, no more.
    local free = mob(20, { plate = "nameplate1" })
    w = { mobs = { free }, fight = true }
    go(w)
    t:ok(w.target == free and not free.mark, "in a fight: targeted, the game's own rule keeps the mark for after")
end)

ns:Register("test", "look only: the mark is asked for only when it surely has none", function(t)
    local L = ns.look
    local function mark(pick, cands, o)
        local x = { mark = 2, now = 100 }
        for k, v in pairs(o or {}) do x[k] = v end
        return L.OnlyMark(pick, cands, x)
    end
    local function mine(m, friend) return { { unit = "target", isTarget = true, mark = m, friend = friend } } end
    local keep, look = { how = "keep" }, { how = "look" }
    t:eq(mark(keep, mine(nil)), 2, "your target has none")
    t:eq(mark(keep, mine(8)), nil, "it has one")
    t:eq(mark(keep, mine(false)), nil, "the game hides which: it has one")
    t:eq(mark(keep, mine(nil, true)), nil, "a person has the star")
    t:eq(mark(keep, mine(nil), { tmAt = 99 }), nil, "asked for a moment ago: the answer is on its way")
    t:eq(mark(keep, mine(nil), { tmAt = 90 }), 2, "it never came: again")
    t:eq(L.OnlyMark(keep, mine(nil), { now = 100 }), nil, "you may not mark (a raid): only targeted")
    t:eq(mark(look, {}), 2, "nobody in sight: whoever the name finds")
    t:eq(mark(look, {}, { lately = true }), nil, "one of that name was marked lately")
    t:eq(mark({ how = "look", careful = true }, {}), nil, "the name could find someone else's")
    t:eq(mark({ how = "none" }, {}), nil, "nobody to go for")
    local at = { ["marez cowl"] = 50 }
    t:ok(L.MarkedLately(at, { COWL }, true, 60) and not L.MarkedLately(at, { "Hogger" }, true, 60), "by its name")
    t:ok(L.MarkedLately(at, { "marez" }, false, 60) and not L.MarkedLately(at, { "marez" }, true, 60), "a part of it, as you typed it")
    t:ok(not L.MarkedLately(at, { COWL }, true, 50 + L.MARK_KEPT), "not for ever")
    t:ok(not L.MarkedLately(at, { COWL }, true, 60, function() return false end), "only those asked about")
    t:ok(L.StarOK(look, {}) and not L.StarOK(look, { lately = true }) and not L.StarOK({ how = "keep", friend = true }, { tmAt = 99, now = 100 }), "the star over people the same way")
    -- A dead one's name is free again, and what changes is told to L.Watch.
    withAll({ { L, "markedAt", { ["marez cowl"] = GetTime() } }, { L, "FarMark", function() return 0 end }, { L, "MayMark", function() return true end }, { L, "tmAt", false }, { L, "onlyPrev", false } }, function()
        local _, m, _, sig = L.OnlyNow({}, look, { COWL }, true)
        t:eq(m, nil, "marked lately")
        local _, m2, _, sig2 = L.OnlyNow({ { name = COWL, unit = "nameplate1", dead = true } }, look, { COWL }, true)
        t:eq(m2, nil, "a corpse in sight: nobody to go for")
        local _, m3, _, sig3 = L.OnlyNow({}, look, { COWL }, true)
        t:eq(m3, L.FAR_MARK, "the next one of it: marked, with the orange circle though you chose none for far ones")
        t:ok(sig ~= sig2 and sig ~= sig3, "each is another macro")
    end)
end)

ns:Register("test", "look only: which key, and never one that's taken", function(t)
    local L = ns.look
    t:eq(L.OnlyMod("BUTTON5"), "CTRL", "Ctrl")
    t:eq(L.OnlyMod("CTRL-BUTTON5"), "SHIFT", "a key with Ctrl in it: Shift")
    t:eq(L.OnlyMod("CTRL-SHIFT-F"), "ALT", "with both: Alt")
    t:eq(L.OnlyMod("ALT-CTRL-SHIFT-F"), nil, "with all three: none")
    t:eq(L.WithMod("BUTTON5", "CTRL"), "CTRL-BUTTON5", "as the game writes it")
    t:eq(L.WithMod("SHIFT-F", "CTRL"), "CTRL-SHIFT-F", "in its order")
    t:eq(L.WithMod("CTRL-SHIFT-F", "ALT"), "ALT-CTRL-SHIFT-F", "all three")
    t:eq(L.WithMod("CTRL--", "SHIFT"), "CTRL-SHIFT--", "the minus key")
    t:eq(ns.keyNames.Line("CTRL-BUTTON5"), "Ctrl + MB5", "in words")
    t:eq(ns.keyNames.Line(nil), "", "no key")
    local function taken(o) return L.OnlyTaken(o) end
    t:eq(taken({ own = "", bare = "ACTIONBUTTON3", now = "", nowBare = "MACRO Flow Look" }), nil, "free")
    t:eq(taken({ own = "ACTIONBUTTON3", bare = "ACTIONBUTTON3" }), nil, "a client that answers with the key alone's: free")
    t:eq(taken({ own = "SPELL Moonfire", bare = "" }), "Moonfire", "yours")
    t:eq(taken({ owner = "button 2" }), "Flow's button 2", "a button of Flow's")
    t:eq(taken({ own = "", bare = "", now = "CLICK SomeAddon:LeftButton", nowBare = "" }), "CLICK SomeAddon:LeftButton", "another add-on's")
    t:eq(taken({ own = "", now = "MACRO Flow Look mark", nowBare = "MACRO Flow Look" }), nil, "Flow Look's own")
    -- Bound with the key, gone with it.
    local bound, on, owner, clears = {}, {}, nil, 0
    local b = { keyText = { SetText = nop }, GetName = function() return "FlowLookButton" end }
    local game = { clear = function() bound = {}; clears = clears + 1 end, macro = function(_, k) bound[k] = "tag" end, click = function(_, k) bound[k] = "click" end, only = function(_, k, use) bound[k] = use end }
    local d = { names = { COWL }, key = "BUTTON5" }
    withAll({ { ns.db, "look", d }, { L, "KeyAction", function(k) return on[k] or "" end }, { L, "NowAction", function() return "" end }, { L, "KeyOwner", function(k) return k == owner and "button 2" or nil, false end },
        { L, "keyRests", false }, { L, "onlyUse", "mark" } }, function()
        L.BindKeys(b, nil, true, true, game)
        t:ok(bound.BUTTON5 == "tag" and bound["CTRL-BUTTON5"] == "mark", "both")
        t:ok(not L.BindKeys(b, nil, true, true, game), "once")
        L.onlyUse = "still"
        t:ok(L.BindKeys(b, nil, true, true, game) and bound["CTRL-BUTTON5"] == "still", "no room for its macro: it does nothing, never the tag")
        L.onlyUse = "mark"
        on["CTRL-BUTTON5"] = "JUMP"
        L.BindKeys(b, nil, true, true, game)
        t:ok(bound.BUTTON5 == "tag" and bound["CTRL-BUTTON5"] == nil, "yours: left alone")
        on = {}
        L.keyRests = true
        L.BindKeys(b, nil, true, true, game)
        t:ok(next(bound) == nil, "the key is yours in a dungeon: this one too")
        L.keyRests = false
        d.key = "CTRL-F"
        L.BindKeys(b, nil, true, true, game)
        t:ok(bound["CTRL-F"] == "tag" and bound["CTRL-SHIFT-F"] == "mark", "a key with Ctrl in it: Shift")
        L.BindKeys(b, nil, false, true, game)
        t:ok(next(bound) == nil, "nothing to look for: neither")
        d.key, owner = "BUTTON5", "BUTTON5"
        t:eq(L.OnlyFor(), nil, "a key that is one of Flow's buttons: its Ctrl press is the button's own")
        owner = "CTRL-BUTTON5"
        t:eq(L.OnlyFor().taken, "Flow's button 2", "said whose it is")
    end)
end)

ns:Register("test", "look only: what's said while Ctrl is down, and in stealth", function(t)
    local L = ns.look
    t:eq(L.TailWords({ held = true, may = true, hidden = true }), "(mark only)", "held")
    t:eq(L.TailWords({ held = true }), "(target only)", "held, where you may not mark")
    t:eq(L.TailWords({ hidden = true, may = true }), "(breaks stealth)", "in stealth, nothing held: what the key does then")
    t:eq(L.TailWords({ may = true }), nil, "else nothing")
    t:eq(L.BarText({ looking = true, who = { COWL }, key = "BUTTON5", tail = "(mark only)" }), "Marez Cowl · MB5 (mark only)", "on Flow Top Bar")
    t:eq(L.BarText({ looking = true, who = { COWL, "B" }, key = "BUTTON5" }), "Marez Cowl +1 · MB5", "let go: as it was")
    local hands, hidden, again = {}, false, 0
    local text, key = "Tag Marez Cowl: Faerie Fire", nil
    local b = { line = text, keyLive = true, text = { SetText = function(_, s) text = s end, GetText = function() return text end }, keyText = { SetText = function(_, s) key = s end } }
    withAll({ { ns.db, "look", { names = { COWL }, key = "BUTTON5" } }, { ns.hands, "stand", hands }, { ns.buffButton, "Stealthed", function() return hidden end },
        { ns.infoBar, "Again", function(id) if id == "look" then again = again + 1 end end }, { L, "KeyAction", function() return "" end }, { L, "NowAction", function() return "" end },
        { L, "KeyOwner", function() return nil, false end }, { L, "MayMark", function() return true end }, { L, "onlyUse", "mark" }, { L, "keyRests", false } }, function()
        kept({ "tail", "heldLine" }, function()
            L.tail, L.heldLine = nil, nil
            t:ok(not L.ShowOnly(b) and again == 0, "nothing held: nothing painted")
            hands.ctrl = true
            t:ok(L.ShowOnly(b), "Ctrl down")
            t:ok(key == "MB5 (mark only)" and text == "Mark Marez Cowl" and again == 1, "the button, its key and the bar: " .. tostring(key) .. ", " .. text)
            t:ok(not L.ShowOnly(b) and again == 1, "painted once")
            t:eq(L.BarState().tail, "(mark only)", "what the bar reads")
            hands.ctrl = nil
            L.ShowOnly(b)
            t:ok(key == "MB5" and text == b.line and again == 2, "let go: as it was")
            hands.ctrl = true; L.ShowOnly(b)
            text = "Got Marez Cowl: marked"   -- (what the press said)
            hands.ctrl = nil; L.ShowOnly(b)
            t:eq(text, "Got Marez Cowl: marked", "what the press came to stays")
            hands.ctrl, hands.shift = true, true
            t:eq((L.KeyTail()), nil, "Ctrl and Shift: another key")
            hands.ctrl, hands.shift, hidden = nil, nil, true
            t:eq((L.KeyTail()), "(breaks stealth)", "hidden")
            L.onlyUse = "same"
            t:eq((L.KeyTail()), nil, "someone to talk to: nothing to warn of")
            hands.ctrl = true
            t:eq((L.KeyTail()), nil, "nor two ways to press it")
            L.onlyUse, ns.db.look.key = "mark", "CTRL-F"
            t:eq((L.KeyTail()), "(breaks stealth)", "Ctrl is in the key: that's the key itself")
            hands.shift = true
            t:eq((L.KeyTail()), "(mark only)", "with Shift: the one that only marks")
            L.onlyUse = nil
            t:eq((L.KeyTail()), nil, "looking for nothing")
        end)
    end)
end)

ns:Register("test", "look only: a line for each press in the tooltips, and in the window", function(t)
    local L = ns.look
    local o = { base = "BUTTON5", key = "CTRL-BUTTON5" }
    local l = L.KeyLines(o, false, false, true)
    t:eq(l[1], "MB5: target and tag it, with a mark if it's too far.", "the key")
    t:eq(l[2], "Ctrl + MB5: only target and mark it, for when you're in stealth.", "with Ctrl")
    t:eq(#l, 2, "a line each")
    l = L.KeyLines(o, true)
    t:ok(#l == 1 and l[1] == "MB5: target and mark them. Nothing is cast.", "people: one press, no word of a tag")
    t:ok(L.KeyLines({ base = "BUTTON5", key = "CTRL-BUTTON5", taken = "Jump" })[2]:find("Ctrl + MB5 is Jump", 1, true), "taken: by what")
    t:ok(L.KeyLines({ base = "ALT-CTRL-SHIFT-F" })[2]:find("all in its key", 1, true), "no modifier left")
    t:ok(L.KeyLines(o, false, true)[2]:find("macros are full", 1, true) or L.KeyLines(o, false, true)[2]:find("are full", 1, true), "no room for its macro")
    t:ok(L.KeyLines(o, false, false, false)[2]:find("only target it", 1, true), "a raid: no mark")
    t:eq(#L.KeyLines(nil), 0, "no key of its own")
    local rows = L.TipRows({ COWL }, "MB5", "target", false, L.KeyLines(o, false, false, true))
    t:ok(rows[1] == "Flow Look · MB5" and rows[2]:find("^MB5: ") and rows[3]:find("^Ctrl %+ MB5: ") and rows[4] == "Hold Ctrl for more" and #rows == 4, "the button's tooltip")
    -- Flow Top Bar's.
    local said = table.concat(ns:Get("infoBarItem", "look").extra({ looking = true, who = { COWL }, key = "BUTTON5", presses = L.KeyLines(o, false, false, true) }), "\n")
    t:ok(said:find("Ctrl + MB5: only target and mark it", 1, true), "Flow Top Bar's too")
end)

ns:Register("test", "click: look only: the window says what each press does, and what has the other key", function(t)
    local L = ns.look
    if InCombatLockdown() then return end
    local action, f = "", nil
    withAll({ { ns.db, "look", { names = { COWL }, exact = true, key = "BUTTON5", spell = "Faerie Fire" } }, { L, "KeyAction", function(k) return k == "CTRL-BUTTON5" and action or "" end },
        { L, "NowAction", function() return "" end }, { L, "KeyOwner", function() return nil, false end }, { L, "GiveBack", nop }, { L, "SafeApply", function() return true end },
        { L, "ScanPlates", function() return 0 end }, { L, "_Vignettes", nop }, { ns, "Print", nop }, { L, "WriteMacro", function() return true end }, { L, "onlyUse", false }, { L, "MayMark", function() return true end } }, function()
        local ok, err = pcall(function()
            f = L.OpenAsk()
            t:ok(f.presses:GetText():find("Ctrl + MB5: only target and mark it", 1, true), "said: " .. tostring(f.presses:GetText()))
            action = "JUMP"
            L.TakeKey(f, "BUTTON5", false)
            t:ok(f.presses:GetText():find("Ctrl + MB5 is ", 1, true), "taken by something else: said, not taken")
            t:ok(f.presses:GetBottom() == nil or f.presses:GetBottom() >= f.lines:GetTop() - 1, "two lines have their room")
        end)
        if f then f:Hide() end
        t:ok(ok, "it ran: " .. tostring(err))
    end)
end)

ns:Register("test", "look only: the macros and the key as they're set, a mob and then a person", function(t)
    local L = ns.look
    if InCombatLockdown() or ns.firstUp.loading or ns.firstUp.Holds() then return end
    local d = { names = { COWL }, exact = true, key = "BUTTON5" }
    local tagging, marking, fits
    withAll({ { ns.db, "look", d }, { L, "EnsureMacro", function(body) tagging, L.macroBody = body, body; return true end }, { L, "EnsureOnly", function(body) marking = body; return fits ~= false end },
        { L, "BindKeys", nop }, { L, "Candidates", function() return {}, false end }, { L, "KeyAction", function() return "" end }, { L, "NowAction", function() return "" end },
        { L, "KeyOwner", function() return nil, false end }, { L, "Host", nop }, { L, "TagNow", function() return "Faerie Fire", "tag" end }, { L, "MayMark", function() return true end },
        { L, "people", {} }, { L, "markedAt", {} }, { L, "HasTargetExact", function() return true end } }, function()
        kept({ "onlyUse", "peopleOnly", "onlyPrev", "tail", "heldLine", "macroBody", "macroMark", "macroNames", "macroSpell", "macroDropped", "macroWords", "macroWhole", "watch", "lastPick", "watched", "keyRests", "tmAt", "wordsOut" }, function()
            L.tmAt = nil
            L.Apply()
            t:ok(tagging:find("/cast", 1, true) and marking and not marking:find("/cast", 1, true) and marking:find("/tm [@target,nocombat,harm]2", 1, true), "a mob: one that tags, one that only marks")
            t:eq(L.onlyUse, "mark", "Ctrl runs the second")
            t:ok(L.watch.only ~= nil, "and it's looked at again as you move")
            fits = false
            L.Apply()
            t:eq(L.onlyUse, "still", "no room for it: Ctrl does nothing")
            fits = nil
            L.people["marez cowl"] = true
            marking = nil
            L.Apply()
            t:ok(L.onlyUse == "same" and marking == nil, "a person: one macro does for both")
            t:ok(not tagging:find("/cast", 1, true) and tagging:find("/tm [@target,nocombat,exists,noharm,nodead] 1", 1, true), "the star, nothing cast")
            d.key = nil
            L.people = {}
            with(L, "KeyNow", nop, L.Apply)
            t:eq(L.onlyUse, nil, "no key: no second macro")
            d.names = {}
            L.Apply()
            t:ok(L.onlyUse == nil and L.tail == nil, "nothing to look for")
        end)
    end)
    L.SafeApply()
end)

ns:Register("test", "look only: what a press is kept as, and its words", function(t)
    local L = ns.look
    kept({ "tmAt", "applyDue", "markedAt" }, function()
        L.tmAt, L.applyDue, L.markedAt = nil, nil, {}
        local c = { combat = true, lines = "/tm [@target,nocombat,harm]2" }
        L.NoteTm(c)
        t:ok(not c.tm and not L.tmAt, "in a fight the line does nothing")
        c = { only = true, lines = "/tm [@target,nocombat,harm]2" }
        L.NoteTm(c)
        t:ok(c.tm and L.tmAt and L.applyDue, "asked for: the lines are written again without it")
        L.NoteMarked(c, COWL)
        t:ok(L.markedAt["marez cowl"], "and that name counts as marked")
        L.NoteMarked({ only = true }, "Hogger")
        t:ok(not L.markedAt.hogger, "a press that asked for none marks nobody")
        withAll({ { ns.db, "look", {} }, { L, "HasMark", function() return true end } }, function()
            L.NoteOnly(c, true)
            L.NoteOnly({ only = true }, true)
            L.NoteOnly({}, true)
            local g = ns.db.look.only
            t:ok(g.presses == 2 and g.asked == 1 and g.had == 1 and g.no == 0 and not g.cast, "counted over reloads")
            t:ok(table.concat(L.OnlyLines(), "\n"):find("a mark asked for 1 time(s): it had one after 1, not after 0; a spell went with 0", 1, true), "in the diagnostics")
        end)
    end)
    t:eq(L.OnlyGot(COWL, true, true, true), "Got Marez Cowl: marked", "marked")
    t:eq(L.OnlyGot(COWL, false, false, true), "Got Marez Cowl: press again to mark it", "only targeted")
    t:eq(L.OnlyGot(COWL, false, false, false), "Got Marez Cowl", "where you may not")
end)

ns:Register("test", "look only: a hidden mark is a mark", function(t)
    local L = ns.look
    local m
    withAll({ { L, "MarkOf", function() return m end } }, function()
        if not GetRaidTargetIndex then return end
        t:ok(not L.HasMark("target"), "none")
        m = false
        t:ok(L.HasMark("target"), "the game won't say which: it has one")
        m = 1
        t:ok(L.HasMark("target"), "the star")
    end)
end)

ns:Register("test", "look people: known by an eye, or by the game for a name you typed", function(t)
    local L = ns.look
    t:ok(L.PersonSays(false, false) == true and L.PersonSays(true, false) == false, "can't be attacked: a person")
    t:ok(L.PersonSays(nil, false) == nil and L.PersonSays(false, true) == nil, "hidden, or someone's character: says nothing")
    local giver, mobName = "Privateer Bloads", "Plains Creeper"
    withAll({ { L, "people", { [giver:lower()] = true, [mobName:lower()] = true } }, { L, "StepWatched", function() return false end },
        { ns.db, "look", { names = { giver, mobName }, track = { wrote = giver .. ", " .. mobName, list = { { key = "9:1", names = { mobName } } } } } } }, function()
        t:ok(L.IsPerson(giver), "typed, and the game says so")
        t:ok(not L.IsPerson(mobName), "never one an eye looks for to kill, whatever it is this moment")
        t:ok(not L.IsPerson("Hogger") and not L.IsPerson(nil), "nor anyone else")
    end)
    withAll({ { L, "people", { ["marez cowl"] = true } }, { L, "StepWatched", function() return true end }, { L, "StepNow", function() return { name = COWL } end }, { ns.db, "look", { names = {} } } }, function()
        t:ok(not L.IsPerson(COWL), "nor the mob your step names")
    end)
    -- Pressed again and again with a name you typed: kept, its star stays.
    local press = field.press
    local who = { name = giver, at = 10, friendly = true }
    local w = { mobs = { who } }
    local entry = { { name = giver, whole = true } }
    local cast = press(w, (L.KeyBody({ how = "look" }, entry, FF, { exact = true })))
    t:ok(w.target == who and not cast, "the first press, not known yet: found, nothing cast on them")
    entry[1].friend = true
    for i = 1, 3 do
        local pick = L.PickMob({ { unit = "target", name = giver, isTarget = true, friend = true, marked = who.mark and true or nil } })
        press(w, (L.KeyBody(pick, entry, FF, { exact = true })))
        t:ok(w.target == who and who.mark == L.STAR, "press " .. i + 1 .. ": still them, with the star")
    end
    t:ok(not (L.KeyBody({ how = "look" }, entry, FF, { exact = true, star = false })):find("/tm", 1, true), "marked before and out of sight: no second star")
end)

ns:Register("test", "look eye: every step that ends at a person has one, until the route has no such step", function(t)
    local E = ns.lookEye
    local near = function(names) local out = {} for i = #names, 1, -1 do out[#out + 1] = names[i] end return out end
    for _, kind in ipairs({ "merchant", "vendor", "proftrainer", "classtrainer", "accept", "turnin", "talk", "flight" }) do
        local s = E.Spec({ key = "buy:2320", kind = kind, npcs = { "Gigget Zipcoil" } })
        t:ok(s and s.friendly and s.names[1] == "Gigget Zipcoil" and not s.common, kind .. ": targeted and marked, nothing cast")
    end
    local s = E.Spec({ key = "buy:2320", kind = "merchant", npcs = { "A", "B", "C", "D", "E" } }, { near = near })
    t:eq(E.Join(s.names), "E, D, C", "many sell it: the nearest three")
    t:eq(E.Join(E.Spec({ key = "learn:x", kind = "proftrainer", npcs = { "A", "B" }, trainer = "B" }).names), "B", "the trainer the step picked")
    t:eq(E.Spec({ key = "buy:2320", kind = "merchant" }), nil, "no one named: no eye")
    t:eq(E.Spec({ key = "mail:1", kind = "mail", npcs = { "Mailbox" } }), nil, "a mailbox is nobody")
    t:eq(E.Spec({ key = "buy:1", kind = "merchant", npcs = { "A" }, blockedBy = "4 silver" }), nil, "not to be done yet")
    -- It ends with the step.
    local on
    local g = { onRoute = function() return on end, inLog = function() return false end, completed = function() return false end, has = function() return false end }
    t:eq(E.Ended(s.step, g), nil, "no route yet: nothing to say")
    on = true
    t:eq(E.Ended(s.step, g), nil, "still to buy")
    on = false
    t:eq(E.Ended(s.step, g), "gone", "bought, or not on the route any more")
    t:eq(#E.QuestItems({ s }, { s }), 0, "no quest: no row for its mobs")
    -- "Kill Marez Cowl (elite)": that name and no other.
    s = E.Spec({ key = "673:1", kind = "kill", droppers = { { id = 2783, name = COWL, rank = 1, spots = 3 } } }, { need = 1 })
    t:ok(#s.names == 1 and s.names[1] == COWL and not s.friendly, "the eye of a kill step gives exactly its mob")
end)
