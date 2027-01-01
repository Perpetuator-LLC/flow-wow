-- Click casting check: "I click a party member and nothing happens, right
-- click and nothing".
--
-- The game's own Click Casting (the Click Bindings button in the spellbook)
-- lets a mouse button on a unit frame cast a spell instead of targeting. Two
-- of its bindings are the game's defaults: "Target" on the left button and
-- "Open menu" on the right. Bind a spell to the plain left or right button
-- and that default loses its button; move the spell to Shift + click later
-- and the plain button is left with nothing at all: a click on a party frame
-- then does nothing, no error, no message.
--
-- Flow doesn't change the game's click bindings, but it can read them and say so:
--   /flow clicks        what each mouse button does on a unit frame
--   the diagnostics     the same, saved at every /reload
--   Flow Improvements   a line when the plain left or right click does nothing
--   /flow under         what is under the mouse right now (hover the frame that
--                       ignores your clicks first): a name starting with Flow
--                       would be ours, sitting on top of it
--
-- (26.53.71) When the game's list is whole. This file said for weeks that Forever hides which spells you bound: only "Target"
-- and "Open menu" were ever listed. That was read off the diagnostics, and those are written as you log out or reload. While
-- you play the list is whole (30 Dec, 00:16: the two clicks that held an old rank were found in it). The game keeps one
-- list a specialization and a bare one for none (its own click-bindings-cache.txt has both); as you leave it gives the bare
-- one. So CC.Now goes by the last whole list of the session, and the diagnostics say what each reading had (CC.ReadLines).

local _, ns = ...
local CC = {}
ns.clickCheck = CC

local BUTTON_NAME = { BUTTON1 = "Left button", BUTTON2 = "Right button", BUTTON3 = "Middle button",
                      BUTTON4 = "Mouse button 4", BUTTON5 = "Mouse button 5" }
-- The game names the buttons "LeftButton", "RightButton"... here (0.35.171
-- expected "BUTTON1" and so called a perfectly good left click dead).
local BUTTON_ID = { LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3",
                    Button4 = "BUTTON4", Button5 = "BUTTON5" }
-- Pure: either spelling -> "BUTTON1".
function CC.Button(name)
    if type(name) ~= "string" then return name end
    return BUTTON_ID[name] or name:upper()
end
-- (26.51.22) The buttons in the order they sit on the mouse: left, middle, right, then the side buttons.
-- "It shows left, right, and then middle ... The middle should be in between the left and right." The
-- game numbers them left 1, right 2, middle 3, so number order put the middle last. Every list of mouse
-- buttons (the click card, /flow clicks) sorts by this, so they can't drift apart.
CC.BUTTON_PLACE = { BUTTON1 = 1, BUTTON3 = 2, BUTTON2 = 3, BUTTON4 = 4, BUTTON5 = 5 }
-- Pure: where a button stands in that order. Any other the game reports (BUTTON6 and up) comes after, in
-- its number's order; one with no number at all after those.
function CC.ButtonPlace(name)
    local id = CC.Button(name)
    if CC.BUTTON_PLACE[id] then return CC.BUTTON_PLACE[id] end
    local n = type(id) == "string" and tonumber(id:match("^BUTTON(%d+)$"))
    return n or 1000
end
-- Pure: a before b, as they sit on the mouse (by name when two share a place).
function CC.ButtonBefore(a, b)
    local pa, pb = CC.ButtonPlace(a), CC.ButtonPlace(b)
    if pa ~= pb then return pa < pb end
    return tostring(a) < tostring(b)
end
-- Pure: a list of button names, sorted that way (a new list; the given one is left as it is).
function CC.SortButtons(list)
    local out = {}
    for i, v in ipairs(list or {}) do out[i] = v end
    table.sort(out, CC.ButtonBefore)
    return out
end
-- (The game's own numbers: Enum.ClickBindingType and Enum.ClickBindingInteraction.)
local TYPE = { SPELL = 1, MACRO = 2, INTERACTION = 3, PET = 4 }
local INTERACTION = { [1] = "Target", [2] = "Open menu" }

-------------------------------------------------------------------------------
-- Pure parts (the tests pass lists in)
-------------------------------------------------------------------------------

-- What one binding does, in words. spellName(id) -> name.
function CC.What(b, spellName)
    if b.type == TYPE.INTERACTION then return INTERACTION[b.actionID] or ("interaction " .. tostring(b.actionID)) end
    if b.type == TYPE.SPELL then return "casts " .. tostring(spellName and spellName(b.actionID) or b.actionID) end
    if b.type == TYPE.MACRO then
        -- (0.35.762) Which macro, and what it casts ("runs the macro F Healing Touch: Healing Touch").
        local m = ns.clickHint and ns.clickHint.MacroOf and ns.clickHint.MacroOf(b.actionID)
        if m then return "runs the macro " .. tostring(m.name) .. (m.spell and (": " .. m.spell) or "") end
        return "runs a macro"
    end
    if b.type == TYPE.PET then return "a pet action" end
    return "nothing"
end

-- The plain (no modifier) left and right buttons: what's wrong with them, as
-- a list of sentences; empty when clicking a unit frame works as usual.
-- bindings: { { type, actionID, button = "BUTTON1", modifiers = 0 }, ... }.
-- An empty list says nothing: a client may not list its defaults.
function CC.Problems(bindings)
    local out = {}
    if type(bindings) ~= "table" or #bindings == 0 then return out end
    local plain, anywhere = {}, {}
    for _, b in ipairs(bindings) do
        if (b.modifiers or 0) == 0 and b.button then plain[CC.Button(b.button)] = b end
        if b.type == TYPE.INTERACTION then anywhere[b.actionID] = b end
    end
    local function look(button, id, name)
        local p = plain[button]
        if p and p.type == TYPE.INTERACTION and p.actionID == id then return end
        local has = anywhere[id]
        if not p then
            out[#out + 1] = string.format("A plain %s on a unit frame does nothing: \"%s\" %s.",
                BUTTON_NAME[button]:lower(), name,
                has and "is on another button or needs a modifier" or "has no button at all")
        elseif not has then
            out[#out + 1] = string.format("\"%s\" has no button: your %s does something else on unit frames.",
                name, BUTTON_NAME[button]:lower())
        end
    end
    look("BUTTON1", 1, "Target")
    look("BUTTON2", 2, "Open menu")
    return out
end

CC.FIX = "Fix it in the game's Click Bindings (the button at the top of your spellbook): give \"Target\" the left "
    .. "button and \"Open menu\" the right button again, or press Reset to Default there."

-- (0.35.742) Which rank a click casts. "I'm just not getting my highest level skills casting when I do my
-- click casting. Is there a way for me to view the spell level in click binding? ... I'm dragging and
-- dropping the highest levels. It's not doing anything." The game's Click Bindings keep a spell by its
-- rank (its own spell number) and don't show which. Pure: the words after its name. cast, best: rank
-- numbers (nil: not known).
function CC.RankNote(cast, best)
    if type(cast) ~= "number" then return "" end
    if type(best) == "number" and cast < best then return string.format(" (Rank %d: you know Rank %d)", cast, best) end
    return string.format(" (Rank %d%s)", cast, type(best) == "number" and ", your best" or "")
end
-- Pure: the words when the game names no rank: the spell's number, and your best rank's when it differs.
function CC.IdNote(id, best, bestId)
    if not bestId then return id and string.format(" (spell %s)", tostring(id)) or "" end
    if id == bestId then return string.format(" (spell %s: your best rank%s)", tostring(id), best and (", Rank " .. best) or "") end
    return string.format(" (spell %s; your best, Rank %s, is spell %d)", tostring(id), tostring(best), bestId)
end
CC.RANK_FIX = "A click binding keeps the rank it was given. /flow ranks fix lists each, with a macro that casts the spell by name to put there "
    .. "instead: a name always casts your best rank."

-- Pure (26.51.22): the bindings for the report, the plain clicks first, then each set of keys; within
-- one, the buttons as they sit on the mouse (CC.ButtonBefore). A new list; the game's order breaks ties.
function CC.SortBindings(bindings)
    local out = {}
    for i, b in ipairs(bindings or {}) do out[i] = { b = b, i = i } end
    table.sort(out, function(x, y)
        local mx, my = tonumber(x.b.modifiers) or 0, tonumber(y.b.modifiers) or 0
        if mx ~= my then return mx < my end
        local px, py = CC.ButtonPlace(x.b.button), CC.ButtonPlace(y.b.button)
        if px ~= py then return px < py end
        return x.i < y.i
    end)
    for i, e in ipairs(out) do out[i] = e.b end
    return out
end

-- The report, as lines. modText(modifiers) -> "Shift + " (or ""); rankOf(spellID) -> rank number;
-- bestOf(name) -> the best rank you know (both optional).
function CC.Report(bindings, spellName, modText, rankOf, bestOf)
    local out = {}
    if bindings == nil then
        out[1] = "this client has no click casting for Flow to read."
        return out
    end
    if #bindings == 0 then
        out[1] = "no click bindings listed (the game's defaults: left button targets, right button opens the menu)."
        return out
    end
    local lower = {}
    for _, b in ipairs(CC.SortBindings(bindings)) do
        local id = CC.Button(b.button)
        local n = type(id) == "string" and id:match("^BUTTON(%d+)$")
        local press = string.format("%s%s", modText and modText(b.modifiers or 0) or "", BUTTON_NAME[id] or (n and ("Mouse button " .. n)) or tostring(b.button))
        local note = ""
        if b.type == TYPE.SPELL and rankOf then
            local cast = rankOf(b.actionID)
            local best, bestId
            if bestOf and spellName then best, bestId = bestOf(spellName(b.actionID)) end
            note = CC.RankNote(cast, best)
            if type(cast) == "number" and type(best) == "number" and cast < best then
                lower[#lower + 1] = string.format("%s casts %s Rank %d; you know Rank %d.", press, tostring(spellName(b.actionID)), cast, best)
            elseif cast == nil then
                -- (0.35.743) The game names no rank for the spell the binding holds ("it doesn't show the
                -- levels still"): its number against your best rank's says whether it's that one.
                note = CC.IdNote(b.actionID, best, bestId)
                if bestId and b.actionID ~= bestId then
                    lower[#lower + 1] = string.format("%s casts %s as spell %s, not your best rank's (Rank %s, spell %d): it may be a lower rank.",
                        press, tostring(spellName(b.actionID)), tostring(b.actionID), tostring(best), bestId)
                end
            end
        end
        out[#out + 1] = string.format("%s: %s%s", press, CC.What(b, spellName), note)
    end
    local problems = CC.Problems(bindings)
    for _, p in ipairs(problems) do out[#out + 1] = "!! " .. p end
    if #problems > 0 then out[#out + 1] = CC.FIX end
    for _, p in ipairs(lower) do out[#out + 1] = "!! " .. p end
    if #lower > 0 then out[#out + 1] = CC.RANK_FIX end
    return out
end

-------------------------------------------------------------------------------
-- Reading the game's
-------------------------------------------------------------------------------

-- The game's click bindings, or nil when this client has none to read.
function CC.Read()
    if not (C_ClickBindings and C_ClickBindings.GetProfileInfo) then return nil end
    local ok, list = pcall(C_ClickBindings.GetProfileInfo)
    if not ok or type(list) ~= "table" then return nil end
    local out = {}
    for _, b in ipairs(list) do
        out[#out + 1] = { type = b.type, actionID = b.actionID, button = b.button, modifiers = b.modifiers or 0 }
    end
    return out
end

-- (26.53.71) Pure: the keys held, in words ("Shift + Ctrl + "): the game keeps two bits a key, left and right. nil: others too.
function CC.ModWords(mods)
    mods = tonumber(mods) or 0
    local out, left = "", mods
    for _, k in ipairs({ { "Shift", 1 }, { "Ctrl", 4 }, { "Alt", 16 } }) do
        if math.floor(mods / k[2]) % 4 > 0 then
            out = out .. k[1] .. " + "
            left = left - (math.floor(mods / k[2]) % 4) * k[2]
        end
    end
    if left ~= 0 then return nil end
    return out
end
local function modText(mods)
    local own = CC.ModWords(mods)
    if own then return own end
    if C_ClickBindings and C_ClickBindings.GetStringFromModifiers then
        local ok, s = pcall(C_ClickBindings.GetStringFromModifiers, mods)
        if ok and type(s) == "string" and s ~= "" then return (s:gsub("%-+$", "")) .. " + " end
    end
    return "modifier " .. tostring(mods) .. " + "
end

-- (26.53.71) Pure: one binding's press, as you'd say it: "Alt + Left click", "Shift + Mouse button 4".
function CC.PressWords(b)
    local id = CC.Button(b.button)
    local name = BUTTON_NAME[id] or tostring(b.button)
    return modText(b.modifiers or 0) .. (name:gsub(" button$", " click"))
end

-- (26.53.71) Pure: how many of a list are the player's own: a spell, a macro or a pet's (not Target and Open menu).
function CC.Own(list)
    local n = 0
    for _, b in ipairs(list or {}) do if b.type ~= TYPE.INTERACTION then n = n + 1 end end
    return n
end
CC.READS = 12      -- readings kept
-- Pure: notes a reading, only when it differs from the last one. -> true when noted
function CC.NoteRead(reads, e)
    local last = reads[#reads]
    if last and last.own == e.own and last.all == e.all and last.spec == e.spec and last.leaving == e.leaving then
        last.n, last.last = (last.n or 1) + 1, e.at
        return false
    end
    reads[#reads + 1] = e
    while #reads > CC.READS do table.remove(reads, 1) end
    return true
end
local function saved() return ns.db and ns.db.clickMacros or {} end
local function specNow()
    local f = C_SpecializationInfo and C_SpecializationInfo.GetSpecialization or _G.GetSpecialization
    if not f then return nil end
    local ok, s = pcall(f)
    s = ok and ns.api.Safe(s) or nil
    return type(s) == "number" and s or nil
end
-- Reads the game's list, keeps it when it's whole, and notes what it had. why: at which moment, for the diagnostics.
function CC.Look(why)
    local list = CC.Read()
    if not list then return nil end
    local own, st = CC.Own(list), saved()
    st.reads = st.reads or {}
    CC.NoteRead(st.reads, { at = time(), why = why or "asked", own = own, all = #list, spec = specNow(), leaving = ns.loggingOut and true or nil })
    if own > 0 and not ns.loggingOut then
        CC.seen = { list = list, at = time() }
        CC.CheckKept(st, list, specNow())
        CC.FollowMacros(list)
    end
    return list
end
-- The bindings to go by. -> the list (nil: none to read), whole (false: only the game's defaults were ever seen, so a click
-- of yours may be missing from it)
function CC.Now(why)
    local list = CC.Look(why)
    if not list then return nil, false end
    if CC.Own(list) > 0 then return list, true end
    if CC.seen then
        if ns.loggingOut or not CC.closedAt or CC.closedAt < CC.seen.at then return CC.seen.list, true end
        CC.seen = nil   -- (the Click Casting window was closed since: you took them all away)
    end
    return list, CC.closedAt ~= nil and not ns.loggingOut
end

-- What came of the game's window (26.53.144): was anything saved, and is it still there after a reload? Nothing of the game's is
-- hooked for it: the saved list as the window opens is held against the one after it closed.
-- Pure: a list in one line: every click with what's on it; `loose` without which macro (its place moves as macros are made).
function CC.Sign(list, loose)
    local out = {}
    for _, b in ipairs(list or {}) do
        out[#out + 1] = string.format("%s %s:%s", CC.PressWords(b), tostring(b.type), loose and b.type == TYPE.MACRO and "" or tostring(b.actionID))
    end
    table.sort(out)
    return table.concat(out, ", ")
end
-- Pure: what came of it. o: { was, now = the two lists' signs, pending = changes the window hadn't saved as it closed, blocked = the
-- add-on the game blamed for refusing the Save }
function CC.SaveWords(o)
    if o.was ~= o.now then return "a change went through" end
    if o.blocked then return "its Save was refused (" .. tostring(o.blocked) .. " blamed)" end
    if o.pending then return "closed with changes that weren't saved" end
    return "closed with nothing changed"
end
-- The change saved last, looked for in the first whole list after the next reload.
CC.savedNow = false   -- (this session's own: nothing to look for yet)
function CC.CheckKept(st, list, spec)
    local s = st.saved
    if not s or s.kept ~= nil or CC.savedNow or s.spec ~= spec then return nil end
    s.kept, s.keptAt = s.sign == CC.Sign(list) or s.loose == CC.Sign(list, true), time()
    return s.kept
end

-- Which macro a click binding runs, over time (26.53.71). A binding holds a macro by its place in the list, and the list is
-- sorted by name: whether the game moves the binding along when a macro is made or deleted before it can't be read from its
-- interface code. So every whole reading is held against the last: the same macro at another place (it went along), or another
-- macro at the same place (it didn't, and your click runs the wrong one). Not when the Click Casting window was closed
-- between, or the macro is gone or renamed: then it was you.
-- Pure: was, now: { [press] = { index, name } }; exists(name) -> bool. -> followed, astray (lists of { press, from, to, was, is })
function CC.MacroMoves(was, now, exists)
    local followed, astray = {}, {}
    for press, a in pairs(was or {}) do
        local b = now[press]
        if b and a.name and b.name then
            local e = { press = press, from = a.name, to = b.name, was = a.index, is = b.index }
            if a.name == b.name then
                if a.index ~= b.index then followed[#followed + 1] = e end
            elseif a.index == b.index and exists(a.name) then astray[#astray + 1] = e end
        end
    end
    return followed, astray
end
local function macroName(index)
    if not GetMacroInfo then return nil end
    local ok, name = pcall(GetMacroInfo, index)
    return ok and type(name) == "string" and name ~= "" and name or nil
end
local function macroIndex(name)
    if not GetMacroIndexByName then return nil end
    local ok, i = pcall(GetMacroIndexByName, name)
    i = ok and tonumber(i) or 0
    return i > 0 and i or nil
end
-- Pure: the macros the bindings hold: { [press] = { index, name } }. nameAt(index) -> name
function CC.MacroHolds(list, nameAt)
    local out = {}
    for _, b in ipairs(list or {}) do
        if b.type == TYPE.MACRO then
            local name = nameAt(b.actionID)
            if name then out[CC.PressWords(b)] = { index = b.actionID, name = name } end
        end
    end
    return out
end
CC.MOVES = 8
CC.SETTLE = 2      -- seconds after a macro is made or deleted in which a click may still be on its way to it
function CC.Settling(at, now) return at ~= nil and now - at < CC.SETTLE end
function CC.FollowMacros(list)
    if CC.Settling(CC.macrosAt, GetTime()) then return end
    local st = saved()
    local now = CC.MacroHolds(list, macroName)
    if next(now) == nil and next(st.holds or {}) ~= nil and CC.closedAt == nil then return end   -- (the macros aren't loaded yet)
    if not (CC.closedAt and CC.closedAt >= (st.holdsAt or 0)) then
        local followed, astray = CC.MacroMoves(st.holds, now, function(n) return macroIndex(n) ~= nil end)
        st.moves = st.moves or { followed = 0, astray = 0, last = {} }
        for _, e in ipairs(followed) do
            st.moves.followed = st.moves.followed + 1
            table.insert(st.moves.last, string.format("%s: %s went along from %d to %d", e.press, e.from, e.was, e.is))
        end
        for _, e in ipairs(astray) do
            st.moves.astray = st.moves.astray + 1
            table.insert(st.moves.last, string.format("%s stayed at %d: ran %s, runs %s now", e.press, e.is, e.from, e.to))
            if ns.problems and ns.problems.Note then
                pcall(ns.problems.Note, "click macro", e.press, string.format("runs %s now, not %s: the macro list moved under it", e.to, e.from))
            end
            ns:Print(string.format("%s runs the macro '%s' now, not '%s': your macro list moved. Put '%s' on it again in Click Casting.", e.press, e.to, e.from, e.from))
        end
        while #st.moves.last > CC.MOVES do table.remove(st.moves.last, 1) end
    end
    st.holds, st.holdsAt = now, time()
end

-- The diagnostics: what each reading of the list had, and what became of the macros it holds.
function CC.ReadLines(st, stamp)
    st = st or saved()
    stamp = stamp or function(t) return date("%d %b %H:%M:%S", t) end
    local out = {}
    for _, r in ipairs(st.reads or {}) do
        out[#out + 1] = string.format("  %s%s: %d of your own, %d in all; specialization %s (%s%s)", stamp(r.at),
            (r.n or 1) > 1 and (" to " .. stamp(r.last) .. ", " .. r.n .. " times") or "", r.own or 0, r.all or 0, tostring(r.spec or "none"),
            tostring(r.why), r.leaving and ", as you left" or "")
    end
    if #out > 0 then table.insert(out, 1, "readings of the game's click bindings, where they changed:") end
    local w = st.window
    if w then
        out[#out + 1] = string.format("the game's Click Casting window, opened %s %s: %s; %s", stamp(w.at), tostring(w.way or "by hand"),
            w.by and ("marked by " .. w.by .. ", so its Save may be refused") or "clean, its Save is the game's own", w.save or "still open")
    end
    local s = st.saved
    if s then
        out[#out + 1] = string.format("the last change saved there, %s, opened %s: %s", stamp(s.at), tostring(s.way),
            s.kept == nil and "not looked for since (a /reload does it)" or s.kept and ("still there " .. stamp(s.keptAt)) or ("not the same any more " .. stamp(s.keptAt)))
    end
    local m = st.moves
    out[#out + 1] = string.format("macros on your clicks, after the macro list changed: %d went along with their macro, %d stayed at their place and run another",
        m and m.followed or 0, m and m.astray or 0)
    for _, l in ipairs(m and m.last or {}) do out[#out + 1] = "  " .. l end
    return out
end

-- (26.53.67) Pure: the click binding that holds this very spell number, in words ("Alt + Left button"), or nil.
function CC.Holds(bindings, id, words)
    for _, b in ipairs(CC.SortBindings(bindings)) do
        if b.type == TYPE.SPELL and b.actionID == id then
            local btn = CC.Button(b.button)
            return (words and words(b.modifiers or 0) or "") .. (BUTTON_NAME[btn] or tostring(b.button))
        end
    end
end
-- The same, of the game's bindings as they are now.
function CC.HoldsNow(id)
    local list = CC.Now("a lower rank went off")
    return list and CC.Holds(list, id, modText) or nil
end

local function spellName(id) return (ns.api.SpellInfo(id or 0)) end

-- The rank a spell number is ("Rank 2" -> 2), from the game's sub text.
local function rankOf(id)
    if not id then return nil end
    local sub
    if C_Spell and C_Spell.GetSpellSubtext then
        local ok, s = pcall(C_Spell.GetSpellSubtext, id)
        sub = ok and ns.api.Safe(s) or nil
    elseif GetSpellSubtext then
        local ok, s = pcall(GetSpellSubtext, id)
        sub = ok and ns.api.Safe(s) or nil
    end
    return type(sub) == "string" and tonumber(sub:match("(%d+)")) or nil
end
-- The best rank of it in your spellbook (Ranks.lua reads it).
local function bestOf(name)
    local b = ns.ranks and ns.ranks.book and name and ns.ranks.book[name]
    if not b then return nil end
    return b.n, b.id
end
CC._rankOf = rankOf   -- (tests)

-------------------------------------------------------------------------------
-- Macros for your click bindings: your best rank always (0.35.748; kept by themselves, 26.51.20)
-------------------------------------------------------------------------------
-- "We absolutely have to get this fixed ... I couldn't heal my teammates correctly because it kept
-- casting the lower one." A click binding keeps the rank it was given, and Flow doesn't change the game's
-- bindings. A macro that casts a spell by its name always casts your best rank, and keeps doing so as
-- you learn new ones. So Flow makes one for each of your heals and cures (per character: "F Healing
-- Touch", on whoever your mouse is over, else your target, else you), and you put them in the game's
-- Click Bindings in place of the spells, once.
--
-- (26.51.20) "can we have flow keep my click cast spells up-to-date and the latest at all times?" Now
-- Flow keeps them by itself ("Keep click-cast macros up to date", Flow Settings, In a group; on): out
-- of a fight, after login, when you learn a spell, and after a fight that was in the way. It makes the
-- ones you lack and fixes one whose words or icon changed; one that's already right is never written
-- again (a rewrite makes the game's macro window jump), and one you deleted stays deleted (/flow
-- clicks macros brings it back). Your heals and cures first, then the buffs you give others (the
-- class's group buffs, and any buff of its rotation that reaches another player), then your
-- resurrection. A character has few macros of its own (18 on classic clients): what doesn't fit is
-- named, best first. Each new one is told once in chat.
ns:PerCharacter("clickMacros")
ns:OnLoad(function(db) db.clickMacros = db.clickMacros or {} end)

CC.NAME_MAX = 16          -- letters the game keeps of a macro's name
CC.ROOM_FALLBACK = 18     -- a character's own macros on classic clients, when the game doesn't say
CC.DELAY = 3              -- seconds after the last spell change before Flow looks (they come in bursts)
CC.BUSY_AGAIN = 30        -- the macro window open: look again this much later
CC.ICON = "INV_Misc_QuestionMark"   -- only when the game names no icon for the spell
CC.KIND_WORDS = { heal = "heal", cure = "cure", buff = "buff", rez = "resurrection", any = "on your clicks" }
CC.REZ = { ["Rebirth"] = true }   -- brings back the dead, beside each class's own resurrection (ns.actions.RES_SPELLS)

-- Pure: a macro's name (the game takes 16 letters) and its words. kind "rez": only on the dead;
-- anything else on whoever your mouse is over (alive), else your target, else you.
function CC.MacroName(spell) return ("F " .. tostring(spell)):sub(1, CC.NAME_MAX) end
function CC.MacroBody(spell, kind)
    if kind == "rez" then return "#showtooltip " .. spell .. "\n/cast [@mouseover,help,dead][help,dead] " .. spell end
    -- (26.53.71) Any other spell you put on a click: Flow can't tell who it's for, so whoever you click, else as the spell would.
    if kind == "any" then return "#showtooltip " .. spell .. "\n/cast [@mouseover,exists][] " .. spell end
    return "#showtooltip " .. spell .. "\n/cast [@mouseover,help,nodead][help,nodead][@player] " .. spell
end
-- Pure: are two macro texts the same (the game may give back a line break more or less at the end)?
function CC.SameBody(a, b)
    local function norm(s) return (tostring(s or ""):gsub("\r", ""):gsub("%s+$", "")) end
    return norm(a) == norm(b)
end

local function spellOf(v) if type(v) == "table" then return v.spell or v[1] end return v end
local function listOf(t, field) return type(t) == "table" and type(t[field]) == "table" and t[field] or {} end

-- Pure: the spells to make macros for, most useful first, once each, only those you know:
--   heals (def.heals, def.hots), cures (def.dispels), buffs for others (def.groupBuffs, then each
--   kind = "buff" rule of def.priority and def.priorities that reaches another player:
--   opts.reaches(spell) == true; a self buff such as a form or an armor has no range), then
--   resurrections (def.rez, opts.rez).
-- -> list of spell names, and [spell] = "heal" | "cure" | "buff" | "rez"
function CC.MacroSpells(def, knows, opts)
    opts = opts or {}
    local out, kindOf = {}, {}
    local function add(spell, kind)
        if type(spell) == "string" and spell ~= "" and not kindOf[spell] and knows(spell) then
            kindOf[spell] = kind
            out[#out + 1] = spell
        end
    end
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(listOf(def, field)) do add(spellOf(v), "heal") end
    end
    for _, d in ipairs(listOf(def, "dispels")) do add(type(d) == "table" and d.spell or nil, "cure") end
    for _, b in ipairs(listOf(def, "groupBuffs")) do add(spellOf(b), "buff") end
    if type(opts.reaches) == "function" then
        local lists = { listOf(def, "priority") }
        local keys = {}
        for k in pairs(listOf(def, "priorities")) do keys[#keys + 1] = tostring(k) end
        table.sort(keys)
        for _, k in ipairs(keys) do lists[#lists + 1] = def.priorities[k] end
        for _, list in ipairs(lists) do
            for _, rule in ipairs(type(list) == "table" and list or {}) do
                local spell = type(rule) == "table" and rule.kind == "buff" and rule.spell
                if type(spell) == "string" and not kindOf[spell] and knows(spell) and opts.reaches(spell) == true then add(spell, "buff") end
            end
        end
    end
    for _, r in ipairs(listOf(def, "rez")) do add(spellOf(r), "rez") end
    for _, r in ipairs(type(opts.rez) == "table" and opts.rez or {}) do add(r, "rez") end
    return out, kindOf
end

-- Pure: each spell's macro name. Two cut to the same 16 letters: the later one ends in a number.
function CC.MacroNames(spells)
    local names, used = {}, {}
    for _, spell in ipairs(spells or {}) do
        local base = CC.MacroName(spell)
        local name, n = base, 2
        while used[name] do
            local tail = tostring(n)
            name = base:sub(1, CC.NAME_MAX - #tail) .. tail
            n = n + 1
        end
        used[name] = true
        names[spell] = name
    end
    return names
end

-- (26.53.71) A new macro never goes in front of one a click binding holds. The list is sorted by name and a binding holds a
-- place in it: "F Rebirth" made between "F Healing Touch" and "F Regrowth" could have left Shift + Right click on another spell.
CC.PREFIXES = { "F ", "Flow ", "zFlow " }
-- Pure: a name for the spell's macro that sorts after every one held. name: the usual one; held: { names }; taken(name) -> bool.
-- -> the name (the usual one when nothing is in the way), or nil when none does
function CC.SafeName(spell, name, held, taken)
    local function after(n)
        for _, h in ipairs(held or {}) do if n:lower() < h:lower() then return false end end
        return true
    end
    if after(name) then return name end
    for _, prefix in ipairs(CC.PREFIXES) do
        local base = (prefix .. tostring(spell)):sub(1, CC.NAME_MAX)
        local n, i = base, 2
        while taken and taken(n) and i < 10 do n = base:sub(1, CC.NAME_MAX - 1) .. i; i = i + 1 end
        if after(n) and not (taken and taken(n)) then return n end
    end
    return nil
end

-- Pure: free places among this character's own macros. perChar: how many it has; max: the game's
-- limit (nil: 18). -> room, max
function CC.Room(perChar, max)
    max = tonumber(max) or CC.ROOM_FALLBACK
    return math.max(0, max - (tonumber(perChar) or 0)), max
end

-- Pure: what to do with each macro, in the order of `spells` (so what doesn't fit is the least useful).
--   have(name) -> nil (no such macro) or { body, icon };  room: free places;
--   gone: [name] = true for ones Flow made before (one missing now was deleted by you: left alone);
--   iconOf(spell) -> the spell's icon (nil: not known);
--   named: [spell] = the name of its macro when it isn't the usual one, false when it can't be made now (CC.SafeName).
-- -> { make, edit, keep, full, gone, wait = lists of { name, spell, kind, body, icon, state = the list it's on }, all = every one
--      of them in the order of `spells` (Flow Click Casting's list), room = places left }
function CC.MacroPlan(spells, kindOf, have, room, gone, iconOf, named)
    local plan = { make = {}, edit = {}, keep = {}, full = {}, gone = {}, wait = {}, all = {} }
    local names = CC.MacroNames(spells)
    local function put(state, e)
        e.state = state
        table.insert(plan[state], e)
        table.insert(plan.all, e)
    end
    room = tonumber(room) or 0
    for _, spell in ipairs(spells or {}) do
        local kind = kindOf and kindOf[spell] or "heal"
        local own = named and named[spell]
        local e = { name = own or names[spell], spell = spell, kind = kind, body = CC.MacroBody(spell, kind),
                    icon = iconOf and iconOf(spell) or nil }
        local h = have(e.name)
        if h then
            -- Icons are compared only as numbers: a client that gives back a path never gets a rewrite for it.
            local iconSame = not (type(h.icon) == "number" and type(e.icon) == "number") or h.icon == e.icon
            put(CC.SameBody(h.body, e.body) and iconSame and "keep" or "edit", e)
        elseif gone and gone[e.name] then put("gone", e)
        elseif own == false then put("wait", e)
        elseif room > 0 then
            room = room - 1
            put("make", e)
        else put("full", e) end
    end
    plan.room = room
    return plan
end

-- The game's side, one table the tests stand in for (never the game's own functions).
function CC.GameIO()
    local io = {}
    function io.can() return (CreateMacro and EditMacro and GetMacroIndexByName and GetMacroInfo and GetNumMacros) and true or false end
    function io.find(name)
        local okI, idx = pcall(GetMacroIndexByName, name)
        idx = okI and tonumber(idx) or 0
        if idx <= 0 then return nil end
        local okM, _, icon, body = pcall(GetMacroInfo, idx)
        if not okM then return { idx = idx } end
        return { idx = idx, icon = icon, body = body }
    end
    function io.count()
        local ok, _, perChar = pcall(GetNumMacros)
        return ok and tonumber(perChar) or nil
    end
    function io.max() return tonumber(_G.MAX_CHARACTER_MACROS) end
    function io.create(name, icon, body)
        local ok, idx = pcall(CreateMacro, name, icon, body, true)
        return (ok and idx) and true or false
    end
    function io.edit(idx, name, icon, body) return (pcall(EditMacro, idx, name, icon, body)) end
    function io.delete(idx) return DeleteMacro and (pcall(DeleteMacro, idx)) or false end
    -- (26.53.71) The macros your clicks run now: { [press] = { index, name } }, as the game has them this moment.
    function io.holds() return CC.MacroHolds(CC.Read(), macroName) end
    -- The game's macro window open: Flow waits rather than change the list under your hands.
    function io.busy()
        local ok, shown = pcall(function() return _G.MacroFrame and _G.MacroFrame:IsShown() end)
        return ok and shown and true or false
    end
    function io.icon(spell)
        local _, icon = ns.api.SpellInfo(spell)
        return icon
    end
    -- Does the spell reach another player (it has a range)? nil: the game doesn't say.
    function io.reaches(spell)
        local f = (C_Spell and C_Spell.SpellHasRange) or _G.SpellHasRange
        if not f then return nil end
        local ok, r = pcall(f, spell)
        if not ok then return nil end
        if ns.api.Safe then r = ns.api.Safe(r) end
        if r == nil then return nil end
        return r == true or r == 1
    end
    return io
end

-- Flow's own combat check (the tests stand in for this, never for the game's).
function CC.InCombat() return InCombatLockdown() and true or false end
-- "Keep click-cast macros up to date" (Flow Settings, In a group): on unless turned off.
function CC.Auto() return not (ns.db and ns.db.clickMacrosAuto == false) end

local function classDef()
    local _, class = UnitClass("player")
    return ns:Get("rotation", class), class
end

-- Makes the macros you lack and brings the others up to date.
-- opts: { manual (/flow clicks macros: brings back ones you deleted, and runs with the macro window
-- open), dry (only says what it would do), asked (26.53.116, a press in Flow Click Casting: one the game refused is tried
-- again, and no macros at all means you deleted them, not that they're still loading), only ({ [spell] = true }: just these), io, store (this character's saved list), def, class,
-- knows, rez, extra ({ spell, ... }: spells on your clicks at an old rank, 26.53.71; each gets a macro too), want ({ [spell] =
-- true }: made even if you deleted its macro) }.  -> plan (nil when nothing was done), why (the reason, then)
function CC.Sync(opts)
    opts = opts or {}
    if not opts.dry and CC.InCombat() then CC.pending = true; return nil, "after this fight" end
    local io = opts.io or CC.GameIO()
    if not io.can() then return nil, "this client can't make macros" end
    if not opts.dry and not opts.manual and io.busy() then CC.pending = true; return nil, "once the macro window is closed" end
    local store = opts.store or (ns.db and ns.db.clickMacros) or {}
    store.made, store.names, store.extra = store.made or {}, store.names or {}, store.extra or {}
    local def, class = opts.def, opts.class
    if not def then def, class = classDef() end
    local E = ns.rotation
    local knows = opts.knows or function(s) return E and E.Knows and E:Knows(s) or false end
    local rez = opts.rez or (ns.actions and ns.actions.RES_SPELLS and ns.actions.RES_SPELLS[class or ""])
    local spells, kindOf = CC.MacroSpells(def, knows, { reaches = io.reaches, rez = rez })
    -- (What the class says a spell is for, whether you know it yet or not: a buff's macro stays a buff's.)
    local _, sort = CC.MacroSpells(def, function() return true end, { reaches = io.reaches, rez = rez })
    for _, spell in ipairs(opts.extra or (not opts.io and ns.oldRanks and ns.oldRanks.ClickSpells()) or {}) do
        if not kindOf[spell] and not store.extra[spell] then store.extra[spell] = CC.REZ[spell] and "rez" or "any" end
    end
    local more = {}
    for spell in pairs(store.extra) do if not kindOf[spell] then more[#more + 1] = spell end end
    table.sort(more)
    for _, spell in ipairs(more) do
        if knows(spell) or (ns.ranks and ns.ranks.book[spell]) then spells[#spells + 1] = spell; kindOf[spell] = sort[spell] or store.extra[spell] end
    end
    local perChar = io.count()
    -- Just logged in: none listed where Flow made some before means the game hasn't loaded them yet.
    if perChar == nil or (perChar == 0 and next(store.made) ~= nil and not opts.manual and not opts.dry and not opts.asked) then
        CC.pending = true
        return nil, "your macros aren't loaded yet"
    end
    local found = {}
    local function have(name) local h = io.find(name); found[name] = h; return h end
    local room, max = CC.Room(perChar, io.max())
    local gone
    if not opts.manual then
        gone = store.made
        if opts.want then
            gone = {}
            local usual = CC.MacroNames(spells)
            for n in pairs(store.made) do gone[n] = true end
            for spell in pairs(opts.want) do gone[store.names[spell] or usual[spell] or ""] = nil end
        end
    end
    -- What your clicks run: as they are now, and as last seen (the list may be the bare one at this moment).
    local before = io.holds and io.holds() or {}
    local held = {}
    for _, from in ipairs({ before, store.holds or {} }) do
        -- (The account's macros stand first, up to 120: a character's own never moves one.)
        for _, h in pairs(from) do if (h.index or 0) > (tonumber(_G.MAX_ACCOUNT_MACROS) or 120) then held[#held + 1] = h.name end end
    end
    local named, fresh = {}, {}
    for spell, usual in pairs(CC.MacroNames(spells)) do
        if have(usual) then named[spell] = usual
        elseif store.names[spell] and (have(store.names[spell]) or (gone and gone[store.names[spell]])) then named[spell] = store.names[spell]
        elseif not (gone and gone[usual]) and #held > 0 then
            local safe = not store.noNew and CC.SafeName(spell, usual, held, function(n) return fresh[n] or have(n) ~= nil end)
            named[spell] = safe or false
            if safe then fresh[safe] = true end
        end
    end
    local plan = CC.MacroPlan(spells, kindOf, have, room, gone, io.icon, named)
    plan.max, plan.failed = max, {}
    CC.written = CC.written or {}
    -- What Flow wrote this session, and what the game gave back right after: when the game keeps it a little
    -- differently, the same thing isn't written again at every look (one you changed since is).
    local function state(h) return h and (tostring(h.body) .. "|" .. tostring(h.icon)) or nil end
    local function keyOf(e) return e.body .. "|" .. tostring(e.icon) end
    -- (26.53.116) Its words are still what they were before Flow wrote: the game took nothing. That one isn't right, so Flow
    -- Click Casting goes on saying so, and only a press of yours tries it again. -> true when it's there and was taken
    local function wrote(e, was)
        local h = io.find(e.name)
        local refused = h ~= nil and was ~= nil and CC.SameBody(h.body, was.body) and not CC.SameBody(h.body, e.body)
        CC.written[e.name] = { want = keyOf(e), back = state(h), refused = refused or nil }
        return h ~= nil and not refused
    end
    for _, e in ipairs(plan.edit) do
        local w = CC.written[e.name]
        if w and w.want == keyOf(e) and w.back ~= nil and w.back == state(found[e.name]) then
            if w.refused then e.refused = true else e.odd = true end
        end
    end
    if opts.dry then return plan, nil end
    if opts.only then
        for _, list in ipairs({ plan.edit, plan.make }) do
            for i = #list, 1, -1 do if not opts.only[list[i].spell] then table.remove(list, i) end end
        end
    end
    -- Edits first: making one may move the others' places in the list.
    for _, e in ipairs(plan.edit) do
        local h = found[e.name]
        local skip = e.odd or (e.refused and not opts.asked)
        local taken = e.odd or (not skip and h and h.idx and io.edit(h.idx, e.name, e.icon or CC.ICON, e.body) and wrote(e, h))
        if not taken then table.insert(plan.failed, e) end
    end
    for i, e in ipairs(plan.make) do
        if io.create(e.name, e.icon or CC.ICON, e.body) and wrote(e) then
            store.made[e.name] = true
            store.names[e.spell] = e.name
            -- (26.53.71) And if a click runs another macro for it all the same, it's taken back at once.
            local _, astray = CC.MacroMoves(before, io.holds and io.holds() or {}, function() return true end)
            local mine = #astray > 0 and io.find(e.name)
            if mine and io.delete and io.delete(mine.idx) then
                store.made[e.name], store.names[e.spell], store.noNew = nil, nil, true
                for n = #plan.make, i, -1 do table.insert(plan.wait, 1, table.remove(plan.make, n)) end
                ns:Log("clicks", string.format("macro %s taken back: %s would have run %s, not %s", e.name, astray[1].press, astray[1].to, astray[1].from))
                break
            end
        else
            table.insert(plan.failed, e)
        end
    end
    for _, list in ipairs({ plan.keep, plan.edit }) do
        for _, e in ipairs(list) do store.made[e.name] = true end
    end
    CC.pending = nil
    if not opts.only then CC.last, CC.lastAt = plan, time() end   -- (one of them isn't what the diagnostics are to say)
    if #plan.make > 0 and not opts.io then CC.Look("after making a macro") end
    return plan, nil
end

CC.MACRO_HOW = "Open the game's Key Bindings, Click Casting, and put each \"F ...\" macro (the macro window's character tab, /macro) "
    .. "on the click it replaces, then Save there. They cast your best rank, on whoever your mouse is over. The Flow Click Casting tab on your spellbook opens it, with the macros beside it."

-- Pure: the one chat line about macros not told of before (told: [name] = true, and "full:"..name). -> text or nil
function CC.TellWords(plan, told)
    told = told or {}
    local new, full = {}, {}
    for _, e in ipairs(plan and plan.make or {}) do if not told[e.name] then new[#new + 1] = "'" .. e.name .. "'" end end
    for _, e in ipairs(plan and plan.full or {}) do if not told["full:" .. e.name] then full[#full + 1] = e.spell end end
    if #new == 0 and #full == 0 then return nil end
    local parts = {}
    if #new > 0 then
        parts[#parts + 1] = "Flow made " .. table.concat(new, ", ") .. ": put each on its click in Key Bindings > Click Casting, once;"
            .. " they always cast your best rank."
    end
    if #full > 0 then
        parts[#parts + 1] = "No room among your character's macros for " .. table.concat(full, ", ")
            .. " (delete one you don't use, then /flow clicks macros)."
    end
    return table.concat(parts, " ")
end
function CC.MarkTold(plan, told)
    for _, e in ipairs(plan and plan.make or {}) do told[e.name] = true end
    for _, e in ipairs(plan and plan.full or {}) do told["full:" .. e.name] = true end
end

-- By itself (the setting on): makes and updates them, and tells of new ones once.
-- opts as CC.Sync's, plus quiet (nothing printed). -> plan, why, text (what was said)
function CC.AutoSync(opts)
    opts = opts or {}
    if not CC.Auto() then return nil, "turned off" end
    local plan, why = CC.Sync(opts)
    local text
    if plan then
        local store = opts.store or (ns.db and ns.db.clickMacros) or {}
        store.told = store.told or {}
        text = CC.TellWords(plan, store.told)
        if text and not opts.quiet then ns:Print(text) end
        CC.MarkTold(plan, store.told)
    end
    return plan, why, text
end

-- Waits until spells stop changing for CC.DELAY seconds, then looks once.
CC.gen = 0
function CC.Schedule(secs)
    if not CC.Auto() or not (C_Timer and C_Timer.After) then return end
    CC.gen = CC.gen + 1
    local mine = CC.gen
    C_Timer.After(secs or CC.DELAY, function()
        if mine ~= CC.gen then return end
        local ok, plan, why = pcall(CC.AutoSync)
        if not ok then
            ns:Log("clicks", "click macros: " .. tostring(plan))
        elseif not plan and why == "once the macro window is closed" then
            CC.Schedule(CC.BUSY_AGAIN)
        end
    end)
end
ns:On("PLAYER_ENTERING_WORLD", function()
    if CC.started then return end
    CC.started = true
    CC.Schedule(5)   -- (the game lists your macros a moment after you come in)
end)
-- (26.53.71) The game's list is read when it may have changed: as you come in, with your specialization, as the Click Casting
-- window closes, when a macro is made or deleted, and as you leave (only to note what it had then).
local function changed(why)
    CC.Look(why)
    ns.clickCasting.Dirty()
    if ns.oldRanks then ns.oldRanks.Dirty() end
    if ns.advisor and ns.advisor.Schedule then ns.advisor.Schedule() end
end
CC.Changed = changed
ns:On("PLAYER_ENTERING_WORLD", function() ns.perf.After(4, function() changed("after coming in") end) end)
ns:On("PLAYER_SPECIALIZATION_CHANGED", function(unit)
    if unit == nil or unit == "player" then ns.perf.Soon("click bindings", function() changed("your specialization") end) end
end)
-- (A macro made or deleted: which macro each click runs is judged once that has settled, CC.FollowMacros. Several at once are one.)
ns:On("UPDATE_MACROS", function()
    if not CC.started then return end
    local first = not CC.Settling(CC.macrosAt, GetTime())
    CC.macrosAt = GetTime()
    if first then ns.perf.Later(CC.SETTLE + 0.5, function() changed("your macros changed") end) end
end)
ns:On("PLAYER_LOGOUT", function() pcall(CC.Look, "logout or reload") end)
-- A frame of Flow's inside the Click Casting window is shown and hidden with it: nothing of the game's is hooked.
function CC.Watch()
    local f = _G.ClickBindingFrame
    if CC.watch or type(f) ~= "table" or not f.IsShown then return CC.watch end
    local w = CreateFrame("Frame", nil, f)
    CC.watch = w
    w:SetScript("OnShow", function() CC.WindowOpened(f) end)
    w:SetScript("OnHide", function() CC.WindowClosed(f) end)
    return w
end
-- (26.53.144) It came up: how, and what was saved then. Flow's panel comes beside it.
function CC.WindowOpened(f)
    CC.open = { at = time(), way = ns.clickOpen.WayNow(), was = CC.Sign(CC.Read()) }
    saved().window = { at = CC.open.at, way = CC.open.way }
    ns.clickCasting.Opened()
    ns.perf.Later(0.2, function() CC.NoteWindow(f) end)
end
local function refused(addon, func)
    if CC.open and tostring(func):find("SetProfileByInfo", 1, true) then CC.open.blocked = tostring(addon) end
end
ns:On("ADDON_ACTION_BLOCKED", refused)
ns:On("ADDON_ACTION_FORBIDDEN", refused)
CC._Refused = refused   -- (tests)
-- It closed: what came of it. list: the game's list as it is now (a moment after).
function CC.WindowDone(list)
    local o, st = CC.open, saved()
    if not o then return nil end
    CC.open, o.now = nil, CC.Sign(list)
    local words = CC.SaveWords(o)
    if st.window then st.window.save = words end
    if o.was ~= o.now then
        CC.savedNow = true
        st.saved = { at = time(), way = o.way, sign = o.now, loose = CC.Sign(list, true), spec = specNow() }
    end
    return words
end
-- (26.53.116) Whose mark the game's window carries, if any: its Save hands its own list to a call the game keeps from add-ons.
-- Only looked at: the diagnostics have it, and Flow's panel says it before you change anything.
function CC.NoteWindow(f)
    if not issecurevariable then return end
    local ok, clean, by = pcall(issecurevariable, f, "dataProvider")
    local w = saved().window
    if not (ok and w) then return end
    w.by = not clean and tostring(by) or nil
    if w.by then ns.clickCasting.Repaint() end
end
-- The same of the macro window: with it open Flow writes no macro, and Flow Click Casting's button says so.
function CC.WatchMacros()
    local f = _G.MacroFrame
    if CC.macroWatch or type(f) ~= "table" or not f.IsShown then return end
    CC.macroWatch = CreateFrame("Frame", nil, f)
    CC.macroWatch:SetScript("OnShow", function() ns.clickCasting.Dirty() end)
    CC.macroWatch:SetScript("OnHide", function() ns.clickCasting.Dirty() end)
end
function CC.WindowClosed(f)
    CC.closedAt = time()
    local ok, pending = pcall(function() return f.pendingChanges end)
    if CC.open then CC.open.pending = ok and pending and true or nil end
    ns.clickCasting.Closed()
    ns.perf.Later(0.2, function()
        CC.WindowDone(CC.Read())
        changed("the Click Casting window closed")
        CC.Schedule()
    end)
end
ns:On("ADDON_LOADED", function() CC.Watch(); CC.WatchMacros() end)

ns:On("SPELLS_CHANGED", function() if CC.started then CC.Schedule() end end)
ns:On("LEARNED_SPELL_IN_TAB", function() if CC.started then CC.Schedule() end end)
ns:On("PLAYER_REGEN_ENABLED", function() if CC.pending then CC.Schedule() end end)

CC.MacroIndex = macroIndex

-- The name of the macro for a spell (the one Flow keeps, else the one it would make).
function CC.NameFor(spell)
    for _, field in ipairs({ "keep", "edit", "make", "full", "gone" }) do
        for _, e in ipairs(CC.last and CC.last[field] or {}) do if e.spell == spell then return e.name end end
    end
    return saved().names and saved().names[spell] or CC.MacroName(spell)
end
-- (26.53.71) Its macro, if it's there: name, index.
function CC.MacroFor(spell)
    local name = CC.NameFor(spell)
    return name, macroIndex(name)
end

-- Pure: what to say when a lower rank of a spell went off and it wasn't a Flow press (Ranks.lua).
-- made: the macro exists.
-- (26.53.67) binding: the click binding that holds that rank, when it's known which ("Alt + Left button").
function CC.RankWords(spell, cast, top, name, made, binding)
    name = name or CC.MacroName(spell)
    local head = string.format("%s went off at Rank %s (you know Rank %s).", tostring(spell), tostring(cast), tostring(top))
    local whose = binding and (" " .. binding .. " in Click Casting holds that rank.") or " From a click binding?"
    local where = " Flow Improvements, or /flow ranks fix, shows how."
    if made then
        return head .. whose .. " Bind '" .. name .. "' in Click Casting instead: it always casts your best rank." .. where
    end
    return head .. whose .. " /flow clicks macros makes '" .. name .. "'; bind that in Click Casting instead:"
        .. " it always casts your best rank." .. where
end
-- Said once a session for each spell. -> the words (nil: said already)
CC.rankTold = {}
function CC.TellRank(spell, cast, top, binding)
    if not spell or CC.rankTold[spell] then return nil end
    CC.rankTold[spell] = true
    local name = CC.NameFor(spell)
    local made = macroIndex(name) ~= nil
    local text = CC.RankWords(spell, cast, top, name, made, binding)
    ns:Print(text)
    return text
end

-- Pure: the diagnostics' lines about the macros. plan: CC.Sync's (nil: not looked at); auto: the
-- setting; setProfile: whether this client has C_ClickBindings.SetProfileByInfo (only reported).
function CC.MacroLines(plan, auto, setProfile)
    local out = {}
    out[1] = string.format("click macros, kept by Flow by itself: %s; C_ClickBindings.SetProfileByInfo %s (Flow doesn't call it)",
        auto and "on" or "off", setProfile and "is on this client" or "isn't on this client")
    if not plan then
        out[2] = "click macros: not looked at yet"
        return out
    end
    local failed = {}
    for _, e in ipairs(plan.failed or {}) do failed[e.name] = true end
    local each = {}
    for _, row in ipairs({ { "keep", "up to date" }, { "edit", "brought up to date" }, { "make", "made" } }) do
        for _, e in ipairs(plan[row[1]] or {}) do
            local state = failed[e.name] and "couldn't be written" or (e.odd and "the game keeps it differently") or row[2]
            each[#each + 1] = string.format("%s (%s) %s", e.name, CC.KIND_WORDS[e.kind] or e.kind, state)
        end
    end
    out[#out + 1] = string.format("click macros: %d kept; %s of %s character macro places left",
        #each, tostring(plan.room or "?"), tostring(plan.max or "?"))
    if #each > 0 then out[#out + 1] = "  " .. table.concat(each, ", ") end
    local function names(list, field)
        local t = {}
        for _, e in ipairs(list or {}) do t[#t + 1] = e[field] end
        return table.concat(t, ", ")
    end
    if #(plan.full or {}) > 0 then out[#out + 1] = "  no room for: " .. names(plan.full, "spell") end
    if #(plan.wait or {}) > 0 then out[#out + 1] = "  not made, it would move a macro one of your clicks runs: " .. names(plan.wait, "name") end
    if #(plan.gone or {}) > 0 then out[#out + 1] = "  deleted by you, left alone (/flow clicks macros brings them back): " .. names(plan.gone, "name") end
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "group", topic = "party", label = "Keep click-cast macros up to date",
        note = "(an \"F <spell>\" macro for each heal, cure and buff)",
        tip = "Out of a fight, Flow makes and keeps one character macro for each of your heals, cures, buffs for others and "
            .. "resurrection (\"F Thorns\"), casting it by name on whoever your mouse is over, so it always casts your best rank. "
            .. "Put each on its click in the game's Key Bindings > Click Casting, once. One you delete stays deleted.",
        synonyms = { "click casting", "click bindings", "macros", "best rank", "highest rank" },
        get = function() return CC.Auto() end,
        set = function(on)
            ns.db.clickMacrosAuto = on and true or false
            if on then CC.Schedule() end
        end }
end

ns.commands.clicks = function(arg)
    if tostring(arg or ""):lower():match("^macros?$") then
        local plan, why = CC.Sync({ manual = true })
        if not plan then ns:Print("Flow: no macros made: " .. tostring(why) .. ".") return end
        local bad = {}
        for _, e in ipairs(plan.failed) do bad[e] = true end
        local made, edited = 0, 0
        for _, e in ipairs(plan.make) do if not bad[e] then made = made + 1 end end
        for _, e in ipairs(plan.edit) do if not bad[e] then edited = edited + 1 end end
        ns:Print(string.format("Flow: click macros: %d made, %d brought up to date, %d already right%s.",
            made, edited, #plan.keep,
            #plan.failed > 0 and (", " .. #plan.failed .. " couldn't be written") or ""))
        for _, e in ipairs(plan.make) do print("  " .. e.name) end
        if #plan.full > 0 then
            local t = {}
            for _, e in ipairs(plan.full) do t[#t + 1] = e.spell end
            print("  No room among your character's macros for: " .. table.concat(t, ", ") .. " (delete one you don't use, and type this again).")
        end
        print("  " .. CC.MACRO_HOW)
        if ns.db and ns.db.clickMacros then
            ns.db.clickMacros.told = ns.db.clickMacros.told or {}
            CC.MarkTold(plan, ns.db.clickMacros.told)
        end
        return
    end
    ns:Print("clicks on unit frames (party, player, target):")
    local list = CC.Now("/flow clicks or the diagnostics")
    if ns.loggingOut and CC.seen then print(string.format("  (as last read in play, at %s: the game's list is bare as you leave)", date("%H:%M:%S", CC.seen.at))) end
    for _, line in ipairs(CC.Report(list, spellName, modText, rankOf, bestOf)) do print("  " .. line) end
    for _, line in ipairs(CC.ReadLines()) do print("  " .. line) end
    for _, line in ipairs(ns.clickOpen.Lines()) do print("  " .. line) end
    local okP, plan = pcall(CC.Sync, { dry = true })
    for _, line in ipairs(CC.MacroLines(okP and plan or CC.last, CC.Auto(),
        C_ClickBindings and C_ClickBindings.SetProfileByInfo ~= nil)) do print("  " .. line) end
    if ns.oldRanks then for _, line in ipairs(ns.oldRanks.Lines()) do print("  " .. line) end end
end

-- What's under the mouse right now, the frame that would get the click
-- first (a hand-made /fstack whose answer goes into the diagnostics). Hover
-- the thing that ignores your clicks, then type /flow under.
function CC.Under()
    local out = {}
    for _, f in ipairs(ns.UnderMouse()) do
        local ok, name = pcall(function()
            return (f.GetDebugName and f:GetDebugName()) or (f.GetName and f:GetName()) or "a frame with no name"
        end)
        out[#out + 1] = ok and tostring(name) or "a frame Flow may not look at"
    end
    return out
end

ns.commands.under = function()
    local names = CC.Under()
    local line = #names > 0 and table.concat(names, "  >  ") or "nothing that takes clicks (the game world)"
    ns:Print("under the mouse: " .. line)
    ns:Log("under", line)
end

-- Flow Improvements: only when a plain click is dead.
ns:Register("advisor", "clickBindings", {
    check = function()
        local problems = CC.Problems(CC.Read())
        if #problems == 0 then return {} end
        return { { importance = 85, text = problems[1] .. " " .. CC.FIX, improves = { "Group play" } } }
    end,
})

ns:Register("help", "clicks", { order = 49, title = "Clicks on unit frames", lines = {
    "/flow clicking: which of your clicks don't cast your best rank, and a button that opens the game's Click Casting. The tab on your spellbook opens both at once.",
    "/flow clicks: what each mouse button does on a party or player frame (the game's Click Bindings), and whether a plain click still targets.",
    "/flow clicks macros: make your click-cast macros now (\"F Thorns\": one per heal, cure, buff for others and resurrection, cast by name so always your best rank), and bring back any you deleted. Flow keeps them up to date by itself out of a fight (right-click Flow Click Casting's title bar: Keep click-cast macros up to date); drag each onto its click in Key Bindings > Click Casting, once.",
    "/flow under: what is under the mouse right now (hover a frame that ignores your clicks first).",
} })
