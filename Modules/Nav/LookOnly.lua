-------------------------------------------------------------------------------
-- Flow - Nav/LookOnly.lua
-- Ctrl with Flow Look's key: target and mark, never cast. And who it looks for is a person (26.53.278).
--
-- "If I'm stealthed and I hit it, it casts Faerie Fire and breaks my stealth ... by default it should tag, but if I hold
-- Ctrl, then it's mark only. So it won't break my stealth. It'll target them and mark them, so I can go find them and walk
-- up to them and hit them from behind without ever breaking stealth."
--
--   Its own macro   "Flow Look mark", beside "Flow Look": the same lines without the one that casts, and /tm in its place.
--                   Not [nomod:ctrl] in the one macro: the game chooses a key's binding as it goes down, but reads [mod] when
--                   the macro runs, and on this client a press whose Ctrl was let go quickly ran as one without (28 Dec,
--                   EmptyPress.lua). That press would have cast. Here there is nothing to cast, and the tagging macro keeps
--                   all its 255 letters.
--   Its key         Flow Look's own key with Ctrl; Shift when the key has Ctrl in it, then Alt (L.OnlyMod). Laid over the
--                   game's while Flow Look looks for something, as the key itself. Something else on it, yours, another
--                   add-on's or a Flow button's: left alone, and the window says so. A key that is one of Flow's buttons has
--                   none: that button's Ctrl press is its own.
--   The mark        the one you chose for a mob that's too far (none chosen: the orange circle), in a group too, as you ask for
--                   it yourself; in a raid only the leader and the assistants may. A second /tm with the same mark takes it
--                   off, so the line is in only when the one it would hit surely has none: yours, read a moment ago, or one
--                   found by a name not marked lately. In doubt the press only targets and the next one marks.
--   Your target     a live one is always kept, in range or not, a closer one or not.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

local function db() return ns.db and ns.db.look end

L.ONLY_MACRO = "Flow Look mark"
L.ONLY_BUTTON = "mark"   -- (the click that tells Flow's button which of the two macros ran; it does nothing)
L.ONLY_CLICK = L.CLICK_LINE .. " " .. L.ONLY_BUTTON
L.TM_WAIT = 2          -- seconds after a press with a mark's line before your target is asked for again: the game's answer takes a moment
L.MARK_KEPT = 300      -- seconds a name counts as marked once it was: out of sight, nobody can say whether it still is

-------------------------------------------------------------------------------
-- Which key
-------------------------------------------------------------------------------
local MODS = { { "CTRL", "ctrl-", "Ctrl" }, { "SHIFT", "shift-", "Shift" }, { "ALT", "alt-", "Alt" } }
-- Pure: the modifier for a key: the first of Ctrl, Shift, Alt it hasn't in it. nil: it has all three.
function L.OnlyMod(key)
    local has = ns.emptyPress.PrefixOf(key)
    for _, m in ipairs(MODS) do if not has:find(m[2], 1, true) then return m[1] end end
    return nil
end
-- Pure: a key with one more modifier, as the game writes it ("SHIFT-F", "CTRL" -> "CTRL-SHIFT-F").
function L.WithMod(key, mod)
    local has = ns.emptyPress.PrefixOf(key)
    local base, out = key:sub(#has + 1), ""
    for _, m in ipairs({ "ALT-", "CTRL-", "SHIFT-" }) do
        if m == mod .. "-" or has:find(m:lower(), 1, true) then out = out .. m end
    end
    return out .. base
end
-- Pure: is exactly what this key needs held? key: "CTRL-BUTTON5"; hands: ns.hands.
function L.ModsHeld(key, hands)
    local has = ns.emptyPress.PrefixOf(key)
    for _, m in ipairs(MODS) do
        if (has:find(m[2], 1, true) ~= nil) ~= (hands[m[3]]() == true) then return false end
    end
    return true
end
-- Pure: one of Flow Look's own, or nothing?
function L.OnlyOurs(action)
    return type(action) ~= "string" or action == "" or action == "MACRO " .. L.MACRO or action == "MACRO " .. L.ONLY_MACRO
        or action:find("^CLICK FlowLookButton") ~= nil or action:find("^CLICK FlowEmptyPress") ~= nil
end
-- Pure: what has the combination already, in words, or nil (free). o: { own, bare (the game's bindings on it and on the key
-- alone), now, nowBare (the same with what add-ons laid over them), owner (a Flow button's name) }. A client that answers
-- with what the key alone does has nothing on the combination.
function L.OnlyTaken(o)
    if o.owner then return "Flow's " .. o.owner end
    if not L.OnlyOurs(o.own) and o.own ~= o.bare then return L.ActionNow(o.own) end
    if not L.OnlyOurs(o.now) and o.now ~= o.nowBare and o.now ~= o.bare then return L.ActionNow(o.now) end
    return nil
end
-- What the game does with a key now, add-ons' bindings counted.
function L.NowAction(key)
    if not GetBindingAction then return nil end
    local ok, a = pcall(GetBindingAction, key, true)
    return ok and A.Safe(a) or nil
end
-- The mark-only key. d: the saved data, or the window's form ({ key }). -> { base (Flow Look's key), key, mod, taken (what has it,
-- in words) }; key nil: Ctrl, Shift and Alt are all in the key. nil: Flow Look has no key of its own.
function L.OnlyFor(d)
    local base = L.KeyNow(d)
    if not base or L.KeyOwner(base) then return nil end
    local mod = L.OnlyMod(base)
    if not mod then return { base = base } end
    local key = L.WithMod(base, mod)
    return { base = base, key = key, mod = mod, taken = L.OnlyTaken({ owner = (L.KeyOwner(key)), own = L.KeyAction(key), bare = L.KeyAction(base),
        now = L.NowAction(key), nowBare = L.NowAction(base) }) }
end

-------------------------------------------------------------------------------
-- The mark
-------------------------------------------------------------------------------
-- May you put a mark on a mob? Alone and in a group: yes; in a raid the leader and the assistants.
function L.MayMark()
    local function yes(fn) return fn ~= nil and A.Safe(fn("player")) == true end
    if not (IsInRaid and A.Safe(IsInRaid()) == true) then return true end
    return yes(UnitIsGroupLeader) or yes(UnitIsGroupAssistant)
end
-- Which one (nil: you may not).
function L.OnlyMarkIs()
    if not L.MayMark() then return nil end
    local n = L.FarMark()
    return n > 0 and n or L.FAR_MARK
end
-- Has it a mark? The game hides which one once there is one ("hidden" is a yes; none is said plainly).
function L.HasMark(unit) return GetRaidTargetIndex ~= nil and L.MarkOf(unit) ~= nil end

L.markedAt = {}   -- { [name, lower case] = when a press of yours marked one of that name }
-- Pure: was one of these marked lately, for all Flow knows? only(name): the names that count (nil: all).
function L.MarkedLately(markedAt, names, exact, now, only)
    for name, at in pairs(markedAt) do
        if now - at < L.MARK_KEPT and (not only or only(name)) and L.Match(name, names, exact) then return true end
    end
    return false
end
-- Pure: the mark for the next Ctrl press, or nil (this one only targets). pick: L.OnlyPick's; o: { mark (nil: you may not),
-- tmAt (the last press with a mark's line), now, lately (L.MarkedLately) }
function L.OnlyMark(pick, cands, o)
    if not (o.mark and pick) or pick.how == "none" then return nil end
    if pick.how == "keep" then
        for _, c in ipairs(cands) do
            if c.isTarget then
                return not c.friend and c.mark == nil and not (o.tmAt and o.now - o.tmAt < L.TM_WAIT) and o.mark or nil
            end
        end
        return nil
    end
    -- (Found by name: it could be any of them. One that's someone else's in sight, or one with a mark: the press after.)
    if pick.careful or o.lately then return nil end
    for _, c in ipairs(cands) do
        if not (c.isTarget or c.dead or c.tapped or c.friend) and c.mark ~= nil then return nil end
    end
    return o.mark
end
-- Pure: may the star over people go in? It's taken off by a second one in the same way.
function L.StarOK(pick, o)
    if pick and pick.how == "keep" and pick.friend then return not (o.tmAt and o.now - o.tmAt < L.TM_WAIT) end
    return not o.lately
end

-------------------------------------------------------------------------------
-- The pick and the macro
-------------------------------------------------------------------------------
local pool = { spare = {} }
-- Whom the Ctrl press goes for: as the tagging press, but range counts for nothing (nothing is cast), and your own live
-- target is never given up for a closer one. cands: L.Candidates'. -> L.PickMob's pick, the same candidates as it saw them
function L.OnlyPick(cands, other, into, prev)
    for i, c in ipairs(cands) do
        local o = pool.spare[i] or {}
        pool.spare[i], pool[i] = o, o
        o.unit, o.name, o.isTarget, o.friend, o.marked, o.dead, o.tapped = c.unit, c.name, c.isTarget, c.friend, c.marked, c.dead, c.tapped
        o.near, o.mark, o.guid = c.near, c.mark, c.guid
    end
    for i = #pool, #cands + 1, -1 do pool[i] = nil end
    pool.blind, pool.stay = cands.blind, true
    return L.PickMob(pool, other, into, prev), pool
end
local function isPerson(name) return L.IsPerson(name) end
-- What the next press of either key may mark, read now. -> the Ctrl press's pick, its mark, may the star go in, and all of it as
-- one text (L.Watch writes the macros again when it changes)
local into = { skipped = {} }
function L.OnlyNow(cands, pick, names, exact, other)
    local now = GetTime()
    for _, c in ipairs(cands) do if c.dead and c.name then L.markedAt[c.name:lower()] = nil end end   -- (the next one of it has none)
    local only, seen = L.OnlyPick(cands, other, into, L.onlyPrev)
    local mark = L.OnlyMark(only, seen, { mark = L.OnlyMarkIs(), tmAt = L.tmAt, now = now, lately = L.MarkedLately(L.markedAt, names, exact, now) })
    local star = L.StarOK(pick, { tmAt = L.tmAt, now = now, lately = L.MarkedLately(L.markedAt, names, exact, now, isPerson) })
    return only, mark, star, table.concat({ only.how, tostring(only.unit), tostring(only.kind), tostring(mark), tostring(star),
        tostring(only.careful), tostring(only.leave) }, ":")
end
-- Makes the second macro or rewrites it, out of a fight. -> true while it has these lines
function L.EnsureOnly(body)
    if InCombatLockdown() then return L.onlyOk == true end
    if not (CreateMacro and EditMacro and GetMacroIndexByName) then L.onlyOk, L.onlyError = false, "this client can't make macros" return false end
    local idx, have = L.MacroNow(L.ONLY_MACRO)
    if have and L.SameBody(have, body) then L.onlyOk, L.onlyBody, L.onlyError = true, body, nil return true end
    local ok, err
    if idx > 0 then ok, err = pcall(EditMacro, idx, L.ONLY_MACRO, "INV_Misc_QuestionMark", body)
    else
        ok, err = pcall(CreateMacro, L.ONLY_MACRO, "INV_Misc_QuestionMark", body, true)
        if ok and not err then ok, err = false, "your character's macros are full" end
    end
    local was = L.onlyError
    L.onlyOk, L.onlyError = ok and true or false, (not ok) and tostring(err) or nil
    L.onlyBody = ok and body or nil
    if L.onlyError and L.onlyError ~= was then ns:Log("look", "the macro \"" .. L.ONLY_MACRO .. "\": " .. L.onlyError) end
    return L.onlyOk
end
-- As the tagging macro is written (L.Apply): the Ctrl press's too, and which of them its key runs:
--   "mark"   its own macro;  "same"   people only: "Flow Look" itself casts nothing;  "still"   no room for a second macro: a click
--   that does nothing, or the game would take the key alone, and cast;  nil   no such key, or it's taken.
-- o: { names, exact, entries, only, mark (L.OnlyNow's), star, words }
function L.ApplyOnly(o)
    local people = true
    for _, e in ipairs(o.entries) do people = people and e.friend == true end
    L.peopleOnly = people
    local key = L.OnlyFor()
    if not (key and key.key) or key.taken then L.onlyUse = nil
    elseif people then L.onlyUse = "same"
    else
        local body = L.KeyBody(L.PlateOff(o.only, L.PlatesOn()), o.entries, nil, { exact = L.HasTargetExact(), only = { mark = o.mark }, star = o.star, words = o.words })
        L.onlyUse = body and L.EnsureOnly(body) and "mark" or "still"
        L.onlyPrev = o.only.unit
    end
    return L.onlyUse
end
-- Nothing to look for.
function L.NoOnly() L.onlyUse, L.peopleOnly, L.onlyPrev = nil, nil, nil end

-------------------------------------------------------------------------------
-- A press
-------------------------------------------------------------------------------
-- A press begins. c: L.StartPress's record. With a mark's line in its macro the lines are written again without it as it ends.
function L.NoteTm(c)
    c.tm = not c.combat and type(c.lines) == "string" and c.lines:find("/tm ", 1, true) ~= nil or nil
    if c.tm then L.tmAt, L.applyDue = GetTime(), true end
end
-- The press found this one: it has its mark now, for all Flow can say once it's out of sight.
function L.NoteMarked(c, name)
    if c and name and (c.tm or c.mark) then L.markedAt[name:lower()] = GetTime() end
end
-- Pure: the button's words after a Ctrl press that found one. marked: it has a mark; asked: this press asked for one; may: L.MayMark
function L.OnlyGot(name, marked, asked, may)
    if marked then return "Got " .. name .. ": marked" end
    if not may or asked then return "Got " .. name end
    return "Got " .. name .. ": press again to mark it"
end
-- The Ctrl presses over reloads: { asked, had, no }. Read as the press ends. live: your target is a live one looked for, a mob
function L.NoteOnly(c, live)
    local d = db()
    if not (d and c.only) then return end
    d.only = d.only or { presses = 0, asked = 0, had = 0, no = 0 }
    local g = d.only
    g.presses = g.presses + 1
    if c.cast then g.cast = (g.cast or 0) + 1 end   -- (never: nothing in its macro casts)
    if not (c.tm and live) then return end
    g.asked = g.asked + 1
    c.markHad = L.HasMark("target")
    if c.markHad then g.had = g.had + 1 else g.no = g.no + 1 end
end

-------------------------------------------------------------------------------
-- Said where you look: Flow Top Bar, the button, the tooltips, the window
-------------------------------------------------------------------------------
-- Pure: the words after the key. o: { held, may (L.MayMark), hidden (you're in stealth) } -> "(mark only)", "(target only)",
-- "(breaks stealth)", or nil
function L.TailWords(o)
    if o.held then return o.may and "(mark only)" or "(target only)" end
    return o.hidden and "(breaks stealth)" or nil
end
-- Now. nil while the two presses are the same (people), or there's only one.
function L.KeyTail()
    if L.onlyUse ~= "mark" or L.keyRests then return nil, false end
    local o = L.OnlyFor()
    if not (o and o.key) or o.taken then return nil, false end
    local held = L.ModsHeld(o.key, ns.hands)
    return L.TailWords({ held = held, may = L.MayMark(), hidden = ns.buffButton ~= nil and ns.buffButton.Stealthed() }), held
end
-- Pure: what each press does, a line each. o: L.OnlyFor's (nil: no key of its own); people: only people are looked for; full: the
-- second macro couldn't be made; may: L.MayMark.
function L.KeyLines(o, people, full, may)
    if not o then return {} end
    local say = ns.keyNames.Line
    if people then return { say(o.base) .. ": target and mark them. Nothing is cast." } end
    local out = { say(o.base) .. ": target and tag it, with a mark if it's too far." }
    if not o.key then out[2] = "Ctrl, Shift and Alt are all in its key, so there's none that only marks."
    elseif o.taken then out[2] = string.format("%s is %s, so Flow Look leaves it alone: no key only marks.", say(o.key), o.taken)
    elseif full then out[2] = say(o.key) .. " would only mark, but needs a second macro and this character's are full. It does nothing now."
    elseif may == false then out[2] = say(o.key) .. ": only target it, for when you're in stealth. (In a raid only the leader and assistants mark.)"
    else out[2] = say(o.key) .. ": only target and mark it, for when you're in stealth." end
    return out
end
-- d: the window's form (nil: as it is now).
function L.KeyLinesNow(d, people)
    if people == nil then people = L.peopleOnly end
    return L.KeyLines(L.OnlyFor(d), people, L.onlyUse == "still", L.MayMark())
end
-- Ctrl went down or up, you hid or showed yourself, or what it looks for changed: the bar's item, the button and its key say so.
-- btn: Flow Look's button. again: its line was just written. -> did anything change?
function L.ShowOnly(btn, again)
    local tail, held = L.KeyTail()
    if tail == L.tail and not again then return false end
    local changed = tail ~= L.tail
    L.tail = tail
    if changed then
        L.PaintKey(btn)
        ns.infoBar.Again("look")
    end
    if btn and btn.text then
        if held then
            L.heldLine = "Mark " .. L.Who((L.Names()))
            btn.text:SetText(L.heldLine)
        elseif L.heldLine then
            if btn.text:GetText() == L.heldLine then btn.text:SetText(btn.line or "") end   -- (what a press said stays)
            L.heldLine = nil
        end
    end
    return changed
end

-------------------------------------------------------------------------------
-- People
-------------------------------------------------------------------------------
-- "I want to find that NPC ... I hit my key, it targets them." Someone an eye set (accept, hand in, train, buy, talk: LookEye.lua) is
-- known as a person. A name you typed is one once the game says you can't attack its owner: until then the macro may hold a spell,
-- whose [harm] leaves them alone. Without this such a target was let go of and found again at every press, and never marked.
L.people = {}   -- { [name, lower case] = true }, this session
function L.IsPerson(name)
    if type(name) ~= "string" then return false end
    local eye = ns.lookEye
    if eye and eye.IsFriend(name) then return true end
    return L.people[name:lower()] == true and not (eye and eye.IsMob(name))
end
-- Pure: what one seen says of its name. can: may you attack it (nil: the game doesn't say); player: it's someone's character
-- -> true (a person), false (a mob), nil (nothing)
function L.PersonSays(can, player)
    if can == nil or player then return nil end
    return not can
end
-- One of the names is in sight. -> true when it was news
function L.NotePerson(unit, name)
    local okC, can = pcall(UnitCanAttack, "player", unit)
    local okP, player = pcall(UnitIsPlayer, unit)
    local says = L.PersonSays(okC and A.Safe(can), not okP or A.Safe(player) ~= false)
    if says == nil then return false end
    local low = name:lower()
    if (L.people[low] or false) == says then return false end
    L.people[low] = says or nil
    return true
end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function L.OnlyLines()
    local d = db() or {}
    local o = L.OnlyFor()
    local out = { string.format("  the key that only marks: %s; it runs: %s%s; you may mark: %s", not o and "none (no key of its own)" or not o.key and "none (all three in the key)"
        or o.key .. (o.taken and (", taken by " .. o.taken) or ""), tostring(L.onlyUse or "nothing"), L.onlyError and (" (" .. L.onlyError .. ")") or "", tostring(L.MayMark())) }
    if L.onlyBody then out[#out + 1] = "    its lines: " .. L.onlyBody:gsub("\n", " | ") end
    local g = d.only
    out[#out + 1] = g and string.format("    presses %d; a mark asked for %d time(s): it had one after %d, not after %d; a spell went with %d", g.presses, g.asked, g.had, g.no, g.cast or 0)
        or "    never pressed yet"
    local who = {}
    for name in pairs(L.people) do who[#who + 1] = name end
    table.sort(who)
    out[#out + 1] = "    names of yours the game says are people: " .. (#who > 0 and table.concat(who, ", ") or "none")
    return out
end
