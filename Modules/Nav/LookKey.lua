-------------------------------------------------------------------------------
-- Flow - Nav/LookKey.lua
-- What Flow Look's key does: the macro's lines for what's in sight, asking again as you move, and why a press cast
-- nothing (26.52.99).
--
-- "I saw another mob, so I ran towards it until I got really close to it, and then the flow look switched to it,
-- targeted it, but then when I was trying to keep hitting the hotkey, it would not cast the Faerie Fire."
-- No record was left of those presses, so what follows closes every way the key could end up doing nothing:
--   * the game lets Flow write a macro only out of a fight, and with every mob in sight taken or too far the macro was
--     just the press being counted. A fight that began then left the key dead until it ended. Now each state's lines
--     work in a fight too (L.KeyBody), and they're written once more as a fight begins, with what you have targeted then;
--   * nothing looked again while only the distance changed: running up to a free mob kept "none in range" on the key.
--     Now Flow looks four times a second while one of them is in sight (L.Watch);
--   * the spell was left out when it couldn't be cast at that moment, and "Faerie Fire (Feral)" was written in a way
--     the game reads as a rank;
--   * the macro was rewritten in the middle of its own press, as it changed your target (L.Ask waits for the press).
-- What a macro can't ask is "is it someone else's", nor "is it one I look for". Out of a fight Flow looks between presses.
-- In a fight the key cast on whatever live enemy you had targeted, until 26.53.282: see "Never on another one" below.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

local function db() return ns.db and ns.db.look end

-------------------------------------------------------------------------------
-- The spell
-------------------------------------------------------------------------------
-- Tag spells the game lets you cast only in some forms: another one goes with them in the macro for the rest, so
-- changing form in a fight never leaves the key with a spell that form can't cast.
L.FORMS_OF = { ["Faerie Fire (Feral)"] = { ["Bear Form"] = true, ["Dire Bear Form"] = true, ["Cat Form"] = true } }
-- Pure: the macro's words for "in one of those forms" ("form:1/3"), from the forms you have now (their numbers move as
-- you learn more). stances: A.StanceSpells(). nil: a spell of every form, or you have none of them.
function L.FormCond(spell, stances)
    local forms = L.FORMS_OF[spell]
    if not forms then return nil end
    local at = {}
    for _, s in ipairs(stances or {}) do if forms[s.name] then at[#at + 1] = tostring(s.index) end end
    return #at > 0 and ("form:" .. table.concat(at, "/")) or nil
end
-- Pure: what the macro casts for a tag spell. -> { spell, inForm, cond } (inForm: cast instead while cond holds) or nil
function L.TagInfo(spell, knows, stances)
    if type(spell) ~= "string" or spell == "" then return nil end
    local listed = false
    for _, s in ipairs(L.TAG) do if s == spell then listed = true end end
    if not (listed and knows) then return { spell = spell } end
    local formed, plain
    for _, s in ipairs(L.TAG) do
        if knows(s) then
            if L.FORMS_OF[s] then formed = formed or s else plain = plain or s end
        end
    end
    if not L.FORMS_OF[spell] then plain = spell end
    local cond = formed and L.FormCond(formed, stances)
    if cond and plain then return { spell = plain, inForm = formed, cond = cond } end
    return { spell = spell }
end
-- What the game says of a spell on a unit: true in range, false not, nil when it won't say or the spell can't go on it.
local function rawRange(spell, unit)
    if C_Spell and C_Spell.IsSpellInRange then return C_Spell.IsSpellInRange(spell, unit) end
    if IsSpellInRange then return IsSpellInRange(spell, unit) end
end
-- Pure: the game's answer (true, false, 1, 0; nil: none) as true, false or nil. (26.52.105) "No" was read as no answer: every
-- press the game refused with "Out of range." was kept as "range not known", so Flow never knew a mob was too far.
function L.RangeSays(r)
    if r == nil then return nil end
    return r == true or r == 1
end
function L.RangeOf(spell, unit)
    if not (spell and unit) then return nil end
    local ok, r = pcall(rawRange, spell, unit)
    if not ok then return nil end
    return L.RangeSays(A.Safe(r))
end
-- How near a mob is, as far as the game says: 1 (within about 10 yards), 2 (within 28), nil (further, or not said). Not in
-- a fight: the game may refuse the question there, and nothing can change then.
function L.NearOf(unit)
    if not unit or InCombatLockdown() then return nil end
    local H = ns.howNear
    return H.Within(unit, H.TEN) and 1 or H.Within(unit, H.TWENTY_EIGHT) and 2 or nil
end
local function knowsTag(s)
    local E = ns.rotation
    return E ~= nil and E.Knows ~= nil and E:Knows(s) == true
end
L.KnowsTag = knowsTag
local function usableTag(s)
    local E = ns.rotation
    local ok, can, noPower = pcall(A.Usable, s)
    return ok and (E and E.Yes and E.Yes(can, false) or can == true or noPower == true) or false
end
local function anyTag() return true end
local reachUnit
local function reachTag(s) return L.RangeOf(s, reachUnit) end
-- The spell for the key now, and how it was chosen: "tag" (the first you can cast), "pull" (your class's pull spell),
-- "later" (one you know but can't cast this moment: written all the same, the game says why), nil (none at all: your
-- attack). unit: the mob it's for (nil: none seen); a spell the game says can't go on it (Exorcism on a beast) is
-- passed over for one that can.
function L.TagNow(unit)
    reachUnit = unit
    local spell = L.PickTag(knowsTag, usableTag, unit and reachTag or nil)
    if spell then return spell, "tag" end
    local pull = L.PullSpell()
    if pull and usableTag(pull) then return pull, "pull" end
    spell = L.PickTag(knowsTag, anyTag)
    if spell then return spell, "later" end
    return pull, pull and "later" or nil
end

-------------------------------------------------------------------------------
-- The macro's lines
-------------------------------------------------------------------------------
-- Pure: the line that tags. only: "combat," (in a fight only) or "". info: L.TagInfo's, or nil: your attack instead,
-- so a class with nothing to throw still starts on the mob.
function L.CastLine(only, info)
    local spell = info and info.spell
    only = "@target," .. only
    if not spell or spell == "Attack" or spell == "Auto Attack" then return "/startattack [" .. only .. "harm,nodead]" end
    if info.inForm and info.cond then
        return "/cast [" .. only .. info.cond .. ",harm,nodead] " .. L.MacroSpell(info.inForm) .. "; [" .. only .. "harm,nodead] " .. L.MacroSpell(spell)
    end
    return "/cast [" .. only .. "harm,nodead] " .. L.MacroSpell(spell)
end

-------------------------------------------------------------------------------
-- Never on another one (26.53.282)
-------------------------------------------------------------------------------
-- "I had somebody targeted, a Syndicate Prowler, and I was trying to see if I could target the Kill Marez Cowl, and I hit my
-- hotkey and it just tagged them with Faerie Fire ... it should not cast unless it's the right target."
--   What happened   all five presses kept since December that began with another live enemy targeted, out of a fight, and found
--                   nobody went alike: the target was cleared, the spell went for the old one all the same, and
--                   "/targetlasttarget [noexists]" didn't give it back. With another player targeted the same lines worked. So
--                   something of a cleared enemy is still there for the rest of the macro: most likely the game's soft enemy,
--                   which goes with your target and which [harm] and [noexists] count when they name nobody.
--   @target         asks for your real target only, so every line after the clear has it. That it's enough isn't proved, so:
--   opts.wrong      you have another live enemy, out of a fight: the press that looks doesn't cast. The next one tags.
--   opts.fight      "stop"    a live enemy you have ends the macro before anything is cleared or cast. Nobody, or a corpse: the
--                             name is looked for, and who it finds gets the tag.
--                   "clear"   your target is let go of in a fight too, looked for by name, and given back when there's none.
--                   "none"    (no /stopmacro on this client) nothing is cast in a fight.
-- L.ClearSays reads each press: once one shows the clear to work, opts.wrong is never set and a fight's lines are "clear", but for
-- one your press has just tagged (pressing on would only go to another of its name). One cast on another: back to the safe ones.
L.TAGGED_SECS = 5   -- seconds after a cast of the key's in which a fight that begins is about the one it went to
function L.HasStop() return _G.SLASH_STOPMACRO1 ~= nil end
-- Pure: a fight's lines. works: d.clears (L.ClearSays); stop: L.HasStop(); tagged: your target just got the tag
function L.FightHow(works, stop, tagged)
    if works == true and not (tagged and stop) then return "clear" end
    return stop and "stop" or "none"
end
-- Did the key just cast on your target?
function L.JustTagged()
    local c = L.current
    if c and c.cast and not c.failed then return true end
    return L.lastCastAt ~= nil and GetTime() - L.lastCastAt < L.TAGGED_SECS
end
-- Pure: does a clear hold for the rest of the macro? c: a press out of a fight that began with another live enemy (c.another0):
-- lines, on/wrongCast, moved (your target changed in it); found: one looked for is your target now; has: you have one at all.
-- -> true, false, or nil (it doesn't say)
function L.ClearSays(c, found, has)
    if c.wrongCast then return false end
    if c.combat or not c.another0 or type(c.lines) ~= "string" then return nil end
    if not (c.lines:find("\n/cleartarget [nocombat]", 1, true) or c.lines:find("\n/cleartarget\n", 1, true)) then return nil end
    if found then return true end   -- (looked for only with no target: the clear held)
    if not c.lines:find("\n/targetlasttarget [@target,noexists]", 1, true) then return nil end
    if not has then return false end
    return c.moved and not c.byWord and true or nil   -- (let go of, and given back)
end
-- Pure: did the key's spell go to one nobody looked for? c: cast, castIn (seconds after the press: a macro casts at once; later it was
-- another key of yours), lines, on (whom the game said it was for), before, another0. after: your target's name now; isOne(name): looked for?
L.CAST_AT_ONCE = 0.1
function L.WrongCast(c, after, isOne)
    if not c.cast or c.failed or (c.castIn or 0) > L.CAST_AT_ONCE or not tostring(c.lines):find(c.cast, 1, true) then return false end
    if c.on then return not isOne(c.on) end
    return c.another0 == true and (after == nil or after == c.before)
end
-- The last presses, kept over reloads with their lines: who was targeted, whom the spell went to. Never another player's name.
L.KEEP_LAST = 20
function L.KeepPress(c)
    local d = db()
    if not d then return nil end
    d.last = d.last or {}
    local e = { at = date("%d %b %H:%M:%S"), fight = c.combat and true or false, only = c.only, before = c.beforeSafe, after = c.afterSafe, cast = c.cast, failed = c.failed,
        on = c.onSafe, wrong = c.wrongCast or nil, pick = c.pick, err = c.err, lines = tostring(c.lines or "none"):gsub("\n", " / ") }
    d.last[#d.last + 1] = e
    while #d.last > L.KEEP_LAST do table.remove(d.last, 1) end
    return e
end
function L.LastLines()
    local d = db() or {}
    local list = d.last or {}
    local out = { string.format("  a target let go of stays so for the rest of the macro: %s; casts on one not looked for: %d%s", d.clears == nil and "not known yet (so nothing is cast in a press that lets go of an enemy)"
        or d.clears and "yes" or "NO", d.wrongCasts or 0, d.wrongAt and (", last " .. d.wrongAt) or "") }
    out[#out + 1] = string.format("  the last presses, kept over reloads (%d), the newest first:", #list)
    for i = #list, 1, -1 do
        local e = list[i]
        out[#out + 1] = string.format("    %s%s %s: %s -> %s; cast %s%s%s%s; picked %s; %s", e.wrong and "WRONG ONE " or "", tostring(e.at), (e.only and "mark only, " or "") .. (e.fight and "in a fight" or "out of a fight"),
            tostring(e.before or "none"), tostring(e.after or "none"), tostring(e.cast or "nothing"), e.failed and " (refused)" or "", e.on and (" on " .. e.on) or "",
            e.err and ("; the game said \"" .. tostring(e.err) .. "\"") or "", tostring(e.pick), tostring(e.lines))
    end
    return out
end
-- A press is over: what it says of the clear, and whether the spell went to the wrong one. isOne: as L.WrongCast's
function L.ReadPress(c, after, isOne)
    local d = db()
    if not d then return end
    c.wrongCast = L.WrongCast(c, after, isOne) or nil
    local says = L.ClearSays(c, after ~= nil and isOne(after), after ~= nil)
    if c.wrongCast then
        d.wrongCasts, d.wrongAt = (d.wrongCasts or 0) + 1, date("%d %b %H:%M:%S")
        ns.problems.Note("look key", "Modules/Nav/LookKey.lua", "its spell went to one not looked for, " .. (c.combat and "in a fight" or "out of a fight"))
    end
    if says ~= nil and says ~= d.clears then
        d.clears = says
        L.Ask()   -- (other lines from now on)
    end
end
L.MOST_NAMES = 14   -- more never fit in 255 characters ("/target [noexists] X")
L.STAR = 1   -- the raid mark over someone you look for to talk to (a skull is for what you kill)
-- Pure: the names as one text: tells whether the macro was written for what you look for now.
function L.EntriesKey(entries)
    local out = {}
    for i, e in ipairs(entries or {}) do out[i] = (e.whole and "=" or "~") .. tostring(e.name) end
    table.sort(out)   -- (26.53.59: the nearest first changes as you walk, LookEye.lua)
    return table.concat(out, ",")
end
-- Pure: the macro for a pick (L.PickMob, L.PlateOff). entries: { { name, whole } } (L.MacroEntries); info: L.TagInfo's;
-- (26.52.106) An entry may be a person to talk to (friend): one found gets a star (/tm: a macro may mark, an add-on not),
-- asked with noharm, as someone neutral to you isn't "help"; never for one marked already (pick.marked), as a second /tm could
-- take it off. With people only, nothing is cast.
-- opts: exact (the client has /targetexact), show (#showtooltip first: the Flow Look window's macro), far (26.53.59, L.MarkNow's:
-- one that's too far, to mark). Its line goes in only where there's room left: it costs no name, no spell and nothing else.
-- With your own target too far the names aren't looked for, so they may be written shorter for it.
-- words (26.53.63): function(word) -> may it be in now (L.WordsNow; nil: none may, as in a fight): what several of the names
-- begin with, for those that don't fit, after the cast (LookWords.lua). An entry the eyes set has eye = true: only those.
-- only (26.53.278, LookOnly.lua): { mark }: the lines of the key that only marks: nothing that casts or attacks, its own click, and the
-- mark (nil: none this time) where the cast stood. star = false: no star over people this time.
-- wrong, fight (26.53.282): see "Never on another one".
-- -> body (nil: nobody to look for), names it can't find, fits, the mark's line is in, the words in it, the whole names in it.
--
--             out of a fight                                       in a fight, whatever it was written for
--   (keep with a free one closer is a plate or a look: closer, L.PickMob)
--   keep      the tag on your target, never cleared                a live enemy targeted: nothing, or ("clear")
--   look      your target cleared, the name found and tagged;      the name instead of it, and it again with
--             not found: your old target back                      none about. Nobody, or a corpse: the name
--   plate     the same, by the nameplate Flow picked               found and tagged.
--   none      nothing: all in sight are taken, dead or too far
-- look's own: careful: one in sight is someone else's: no tag in the press that finds one, the next one tags it if it's
-- free. first / try: the free one's nameplate, before the name (which could find the taken one) or after it (when it
-- found a corpse or nobody). Only where the name alone comes to nothing: whether the game takes a nameplate here isn't
-- checked on Forever, and if it doesn't, the name is looked for as ever. blind: you have a taken or dead one and Flow
-- sees no nameplates: looked for from there, or the key would wait until you let go of it.
function L.KeyBody(pick, entries, info, opts)
    opts = opts or {}
    local how = pick and pick.how or "look"
    local careful, leave = pick and pick.careful, pick and pick.leave
    local list, first, people = {}, false, 0
    for _, e in ipairs(entries or {}) do
        local name = L.CleanName(e.name)
        if name ~= "" then
            local at = #list + 1
            -- (The kind Flow picked goes first: the first name found is the one targeted, and when they don't all fit the
            -- last ones are left out.)
            if pick and not first and L.Match(pick.kind, { e.name }, e.whole) then at, first = 1, true end
            if e.friend then people = people + 1 end
            table.insert(list, at, { name = name, cmd = (e.whole and opts.exact) and "/targetexact " or "/target ",
                eye = e.eye and e.whole, friend = e.friend })
        end
    end
    if #list == 0 then return nil, {}, false, false, {}, {} end
    local hold = how == "none"
    -- What each name's line asks first. plate: only in a fight, when Flow knows of one the name shouldn't find.
    local plate = how == "plate" and pick.unit or how == "look" and pick.first or nil
    local fightOnly = hold or (how == "plate" and (careful or leave))
    -- (You have a taken one, and Flow sees no nameplates: looked for whoever you have.)
    local loose = leave and pick.blind
    local ask = loose and "" or fightOnly and "[@target,combat,noexists] " or "[@target,noexists] "
    local only = opts.only
    local casts = people < #list and not only
    local fight = casts and (opts.fight or "stop") or nil
    local clear = how == "keep" and pick.friend and (fight == "clear" and "/cleartarget [dead][combat]" or "/cleartarget [dead][combat,noharm]")
        or hold and (fight == "clear" and "/cleartarget [combat]" or "/cleartarget [combat,dead][combat,noharm]")
        or (how == "keep" or pick and pick.blind) and (fight == "clear" and "/cleartarget [combat][dead][noharm]" or "/cleartarget [dead][noharm]")
        or ((fight == "clear" or fight == "stop") and "/cleartarget" or "/cleartarget [nocombat][dead][noharm]")   -- ("stop": past it in a fight, there's no live enemy)
    local mark = people > 0 and not hold and not (pick and pick.marked) and not (how == "keep" and not pick.friend) and opts.star ~= false
    -- (fight "none": nothing in one; then a press that mayn't cast out of one either has no such line.)
    local later = hold or careful and how ~= "plate" or opts.wrong and how ~= "keep"
    local cast = casts and not (later and fight == "none") and L.CastLine(later and "combat," or fight == "none" and "nocombat," or "", info) or nil
    -- (The line that marks one too far; the key that only marks has its own from the start: it's shorter than any cast.)
    local far = only and only.mark and people < #list and L.MarkLine({ target = true, mark = only.mark }) or nil
    local put, words = list, nil   -- (the names' lines, in the order they're asked for; the beginnings after them)
    local function build(n, o)
        local lines = {}
        if o.show then lines[#lines + 1] = "#showtooltip" end
        if o.click then lines[#lines + 1] = only and L.ONLY_CLICK or L.CLICK_LINE end
        if cast and fight == "stop" then lines[#lines + 1] = "/stopmacro [combat,harm,nodead]" end
        lines[#lines + 1] = clear
        if plate then lines[#lines + 1] = "/target [nocombat] " .. tostring(plate) end
        if loose then
            -- (Looked for whoever you have: the last one found is the one you end up with, so the first choice goes last.)
            for i = n, 1, -1 do lines[#lines + 1] = put[i].cmd .. ask .. put[i].name end
        else
            for i = 1, n do lines[#lines + 1] = put[i].cmd .. ask .. put[i].name end
        end
        if pick and pick.try and o.try then lines[#lines + 1] = "/target [@target,nocombat,dead][@target,nocombat,noexists] " .. pick.try end
        if mark and o.mark then lines[#lines + 1] = "/tm [@target,nocombat,exists,noharm,nodead] " .. L.STAR end
        if far then lines[#lines + 1] = far end
        if cast then lines[#lines + 1] = cast end
        for _, w in ipairs(words or {}) do lines[#lines + 1] = L.WordLine(w.word) end
        if o.back then lines[#lines + 1] = hold and "/targetlasttarget [@target,combat,noexists]" or "/targetlasttarget [@target,noexists]" end
        return table.concat(lines, "\n")
    end
    -- Too long for a macro: the least needed goes first, the first name and the tag never.
    -- use: the beginnings to go in too. With one, a whole name it doesn't stand for is worth more than one it does: those
    -- go in after the first name. -> { body, n, o, put, words, whole = the names in it, out = names it can't find }
    local function fit(use)
        local o = { mark = true, show = opts.show and cast and info ~= nil and info.spell ~= nil, click = true, back = true, try = true }
        local function has(e)
            for _, w in ipairs(use or {}) do if e.eye and not e.friend and L.StartsWith(e.name, w.word) then return true end end
            return false
        end
        put, words = list, use
        if use then
            put = { list[1] }
            for _, word in ipairs({ false, true }) do
                for i = 2, #list do if has(list[i]) == word then put[#put + 1] = list[i] end end
            end
        end
        local n = math.min(#list, L.MOST_NAMES)
        local body = build(n, o)
        for _, part in ipairs({ "show", "back", "try", "mark" }) do   -- (26.53.282: your old target back is worth more than the icon)
            if #body > L.MACRO_MAX then o[part] = false; body = build(n, o) end
        end
        while #body > L.MACRO_MAX and n > 1 do
            n = n - 1
            body = build(n, o)
        end
        local into, whole, out = {}, {}, {}
        for i = 1, n do into[put[i]] = true end
        if use then   -- (asked for in the order they had: the first found is the one you get)
            put = {}
            for _, e in ipairs(list) do if into[e] then put[#put + 1] = e end end
            body = build(n, o)
        end
        for _, e in ipairs(list) do
            if into[e] then whole[#whole + 1] = e.name elseif not has(e) then out[#out + 1] = e.name end
        end
        if #body > L.MACRO_MAX then o.click = false; body = build(n, o) end
        return { body = body, n = n, o = o, put = put, words = use, whole = whole, out = out }
    end
    local best = fit()
    if #best.out > 0 and opts.words and not (hold or leave or careful) then
        local use
        for _, w in ipairs(L.FirstWords(list)) do
            if opts.words(w.word) then
                local now = {}
                for i, x in ipairs(use or {}) do now[i] = x end
                now[#now + 1] = w
                local one = fit(now)
                if one.o.click and #one.body <= L.MACRO_MAX and #one.out < #best.out then best, use = one, now end
            end
        end
    end
    local body, dropped, o = best.body, best.out, best.o
    put, words = best.put, best.words
    local said = {}
    for i, w in ipairs(words or {}) do said[i] = w.word end
    if opts.far and o.click and not only then
        far = L.MarkLine(opts.far)
        local more = build(best.n, o)
        if #more > L.MACRO_MAX then more = more:gsub("%] ", "]") end
        if #more > L.MACRO_MAX and how == "keep" then more = more:gsub("/targetexact ", "/target ") end
        if #more <= L.MACRO_MAX then return more, dropped, true, true, said, best.whole end
    end
    return body, dropped, #body <= L.MACRO_MAX, false, said, best.whole
end

-- Pure: which of these names the macro had no room for. dropped: L.KeyBody's. -> list
function L.NoRoom(names, dropped)
    local out = {}
    for _, n in ipairs(dropped or {}) do if L.Match(n, names, true) then out[#out + 1] = n end end
    return out
end

-------------------------------------------------------------------------------
-- Asking again
-------------------------------------------------------------------------------
-- The key's macro runs line by line, and the lines that change your target tell Flow of it at once: writing the macro
-- then would change it under the game's feet. A change asked for during a press is made a moment after it.
function L.Ask()
    if InCombatLockdown() then return false end
    if L.pressing then L.applyDue = true return false end
    return L.SafeApply()
end
function L.PressBegins()
    if L.pressing or not (C_Timer and C_Timer.After) then return end
    L.pressing = true
    C_Timer.After(0, function()
        L.pressing = nil
        if L.applyDue then L.applyDue = nil; L.Ask() end
    end)
end
-- Pure: would another pick write other lines? a, b: L.PickMob's.
function L.SamePick(a, b)
    if not (a and b) then return a == b end
    return a.how == b.how and a.unit == b.unit and a.kind == b.kind and (a.closer and true or false) == (b.closer and true or false)
        and (a.marked and true or false) == (b.marked and true or false) and (a.leave and true or false) == (b.leave and true or false)
        and (a.careful and true or false) == (b.careful and true or false) and (a.blind and true or false) == (b.blind and true or false)
end
L.WATCH_SECS = 0.25
L.RETRY_SECS = 2
local pool, poolPick = { spare = {} }, { skipped = {} }
-- One look at who's in sight, as Flow knows them from their nameplates and your target: nothing is made anew, and the
-- macro is written only when it would be another one. -> true when it asked for that
function L.Watch()
    if InCombatLockdown() then return false end
    local w = L.watch
    if not w then return false end
    local now = GetTime()
    -- The macro was changed somewhere else, or the game didn't take the last lines.
    if L.macrosChanged or (L.macroMissed and now - L.macroMissed >= L.RETRY_SECS) then
        L.macrosChanged, L.macroMissed = nil, nil
        L.Ask()
        return true
    end
    if next(L.plates) == nil and not w.target then return false end
    if L.tagDirty then
        L.tagDirty = nil
        local spell, how = L.TagNow(w.unit)
        if spell ~= w.tag or how ~= w.tagHow then L.Ask() return true end
    end
    local cands = L.Candidates(w.names, w.exact, w.spell, pool)
    local pick = L.PickMob(cands, false, poolPick, w.pick and w.pick.unit)
    -- (26.53.278: what the key that only marks would do, and whether the star may go in.)
    local same = w.only == nil or select(4, L.OnlyNow(cands, pick, w.names, w.exact)) == w.only
    if same and L.SamePick(pick, w.pick) and L.MarkKey(L.MarkNow(pick, cands)) == w.mark then return false end
    L.Ask()
    return true
end
ns:On("SPELL_UPDATE_USABLE", function() L.tagDirty = true end)
-- (A mark put on or taken off: whether the macro still puts one.)
ns:On("RAID_TARGET_UPDATE", function() if L.watch then L.Ask() end end)
ns:On("UPDATE_MACROS", function() L.macrosChanged = true end)
-- The last moment the game lets Flow write the macro: with whoever you have targeted as the fight begins.
function L.Pull()
    if InCombatLockdown() or not L.watch then return end
    L.fightBegins = true
    L.SafeApply()
    L.fightBegins = nil
end
ns:On("PLAYER_REGEN_DISABLED", function() L.Pull() end)

-------------------------------------------------------------------------------
-- Why a press cast nothing
-------------------------------------------------------------------------------
-- Pure. f: what was so at the press and just after it:
--   cast, failed (sent, but the game took it back), err (the game's words), fight, stale (the macro is still for other
--   names), has (a target), match (one of the names), enemy, dead, taken, range (nil: not known), cooldown (seconds),
--   power (false: not enough), spell, tagHow, inForm, new (this press found it), how, skipped (the pick's), sinceCast
--   (seconds since the key last cast something).
-- -> a short name for the reason, in words; nil when it cast, or nothing was to be cast.
L.JUST_CAST = 1.6   -- seconds: a press right after a cast waits for the game's own pause, and needs no reason
function L.WhyNot(f)
    if f.cast and not f.failed then return nil end
    if f.sinceCast and f.sinceCast < L.JUST_CAST then return nil end
    local on = f.has and f.match
    -- (26.53.282) In a fight the live enemy you have stays, and gets nothing (L.KeyBody, "stop").
    if f.held and f.has and f.enemy and not f.dead then
        if f.match then return "has", "you have it" end
        return "other", "not one you look for"
    end
    if f.fight and f.stale and not (on and f.enemy and not f.dead) then return "wait", "waiting for the fight to end" end
    if not on then
        local s = f.skipped or {}
        if not f.fight and f.how == "none" then
            if (s.range or 0) > 0 then return "range", "out of range" end
            if (s.tapped or 0) > 0 then return "taken", "someone else's" end
            if (s.dead or 0) > 0 then return "dead", "dead" end
        end
        if f.wrong then return "other", "not one you need" end   -- (found by the beginning of its name)
        return "nobody", "none in reach"
    end
    if f.dead then return "dead", "dead" end
    if not f.enemy then return nil end   -- (someone you came to talk to)
    if f.taken and not f.fight then return "taken", "someone else's" end
    if not f.spell then
        if L.TooFar(f) then return "range", "too far" end
        return "nospell", "no tag spell: it starts your attack"
    end
    -- (26.53.59) "Out of range." at the edge, though the game had said in range: its red words are right.
    if f.near == 1 and f.range == false or L.CloseWord(f.err) then return "close", "too close" end
    if f.range == false or L.FarWord(f.err) then return "range", "out of range" end
    if (f.cooldown or 0) > 0 then return "cooldown", string.format("not ready (%d s)", math.ceil(f.cooldown)) end
    if f.power == false then return "power", "not enough power" end
    if f.tagHow == "later" then
        return "form", f.inForm and "no tag spell in this form" or (f.spell .. " can't be cast now")
    end
    if f.err then return "game", f.err end
    if f.taken then return "taken", "someone else's" end
    if f.new then return "again", "press again" end
    return "unknown", "the game didn't say why"
end
-- The same for a press (L.StartPress's record), read now.
function L.PressFacts(c)
    local w = L.watch or {}
    local function ask(fn, ...)
        local ok, v = pcall(fn, ...)
        if ok then return A.Safe(v) end
    end
    local names, exact, fromStep = L.Names()
    local name = ask(UnitName, "target")
    local spell = w.spell
    local noPower
    if spell then
        local okU, _, np = pcall(A.Usable, spell)
        noPower = okU and np == true
    end
    local okC, cd = pcall(A.Cooldown, spell or "")
    local form = A.Form()
    return {
        cast = c.cast, failed = c.failed, err = c.err, fight = c.combat,
        stale = L.macroNames ~= L.EntriesKey((L.MacroEntries(names, exact, fromStep, (db() or {}).full))),
        has = name ~= nil, match = L.Match(name, names, exact) ~= nil, enemy = ask(UnitCanAttack, "player", "target") ~= false,
        dead = ask(UnitIsDead, "target") == true, taken = ask(UnitIsTapDenied, "target") == true,
        name = name, guid = L.GuidOf("target"), near = L.NearOf("target"), beyond = L.Beyond("target"), minRange = L.MinRange(spell),
        range = L.RangeOf(spell, "target"), cooldown = (okC and spell) and cd or 0, power = not noPower, spell = spell,
        tagHow = w.tagHow, inForm = form ~= nil, form = form, new = c.match ~= true, how = c.how, skipped = c.skipped,
        sinceCast = L.lastCastAt and c.t - L.lastCastAt or nil, wrong = c.wrong,
        held = c.combat and c.before ~= nil and name == c.before and type(c.lines) == "string" and c.lines:find("/stopmacro [combat,harm", 1, true) ~= nil or nil,
    }
end
-- -> the reason, in words, and what was read
function L.PressWhy(c)
    local ok, f = pcall(L.PressFacts, c)
    if not ok then return "unknown", "the game didn't say why", {} end
    local why, words = L.WhyNot(f)
    return why, words, f
end

-------------------------------------------------------------------------------
-- The presses that cast nothing, kept
-------------------------------------------------------------------------------
-- In this character's saved data (ns.db.look.misses; "look" is per character: Look.lua), so a report the next day
-- still has them. The same thing again is one line with a count. Never who your target was: only whether it was one
-- of the names you look for.
L.KEEP_MISSES = 12
-- Pure: a miss put into the list, newest last. -> the entry kept
function L.AddMiss(list, e)
    local sig = table.concat({ tostring(e.v), tostring(e.why), tostring(e.fight), tostring(e.form), tostring(e.state), tostring(e.range),
        tostring(e.pick), tostring(e.macro), tostring(e.spell), tostring(e.err) }, "|")
    for i, old in ipairs(list) do
        if old.sig == sig then
            old.n, old.last = (old.n or 1) + 1, e.at
            table.remove(list, i)
            list[#list + 1] = old
            return old
        end
    end
    e.sig, e.n = sig, 1
    list[#list + 1] = e
    while #list > L.KEEP_MISSES do table.remove(list, 1) end
    return e
end
-- Pure: your target in a word.
function L.StateWord(f)
    if not f.has then return "none" end
    local s = f.dead and "dead" or f.taken and "taken" or (f.enemy and "free" or "friendly")
    return f.match and s or (s .. ", not one looked for")
end
function L.MissLine(e)
    return string.format("  %s%s (v%s): %s; %s, %s; target %s; range %s; picked %s; spell %s; the game said %s%s; its lines: %s",
        tostring(e.at), (e.n or 1) > 1 and string.format(" to %s, %d times", tostring(e.last), e.n) or "", tostring(e.v), tostring(e.words or e.why),
        e.fight and "in a fight" or "out of a fight", tostring(e.form or "no form"), tostring(e.state),
        e.range == nil and "not known" or (e.range and "in" or "out"), tostring(e.pick), tostring(e.spell or "none"),
        e.err and ("\"" .. tostring(e.err) .. "\"") or "nothing", L.MissMarks(e), tostring(e.macro))
end
local function version()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(function() return meta and meta("Flow", "Version") end)
    return ok and v or "?"
end
-- A press is over: kept when it cast nothing and should have. -> the entry, or nil
function L.NoteMiss(c, why, words, f)
    local d = db()
    if not (d and why) or why == "has" then return nil end
    d.misses = d.misses or {}
    return L.AddMiss(d.misses, { at = date("%d %b %H:%M:%S"), v = version(), why = why, words = words, fight = c.combat and true or false,
        form = f.form, state = L.StateWord(f), range = f.range, pick = c.pick, macro = tostring(c.lines or "none"):gsub("\n", " / "),
        spell = f.spell, err = c.err })
end
function L.MissLines()
    local list = (db() or {}).misses or {}
    local out = { string.format("  presses that cast nothing, kept over reloads (%d): %s", #list, #list == 0 and "none" or "the newest first") }
    for i = #list, 1, -1 do out[#out + 1] = "  " .. L.MissLine(list[i]) end
    return out
end
