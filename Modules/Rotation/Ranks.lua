-------------------------------------------------------------------------------
-- Flow - Rotation/Ranks.lua
-- Which rank of a spell went off (0.35.727).
--
-- "My click casting seems to be casting lower level spells, not my current
-- level spells." Every Flow button (the key, the icons beside it, the buff
-- and heal keys) is given a spell by its name ("Regrowth"), never by a rank,
-- so which rank goes off is the game's choice. Which one it makes on Forever
-- isn't known, and guessing has cost us before (CLAUDE.md). So the game is
-- asked, two ways:
--   * what a spell's name stands for (the spell the name looks up) against
--     the highest rank in your spellbook, read after login and when you learn
--     a spell;
--   * every cast of yours: when a lower rank than the best you know goes off,
--     it's noted, with what you last clicked of Flow's.
-- Both go to Flow's problems list (the diagnostics show it every time) and
-- `/flow ranks` shows them in game.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
if not A then return end

local R = {}
ns.ranks = R

R.KEEP = 12          -- lower-rank casts kept for /flow ranks
R.CLICK_SECS = 1.5   -- a cast this soon after a Flow click is put down to the click
R.casts = {}         -- { { name, id, cast, top, from, at, flow, known } } newest last (flow: a press of Flow's; known: its place is found)
R.bestAt = {}        -- [name] = when its best rank last went off (time())
R.noted = {}         -- [name .. rank] = true: on the problems list this session (26.53.71)
R.names = {}         -- [name] = { id, n, top, topId }: what the name stands for, when lower than the top
R.from = nil         -- { what, set, at }: the last Flow button clicked

-- Pure: the rank number in a spell's sub text ("Rank 5" -> 5), or nil.
function R.RankOf(sub)
    if type(sub) ~= "string" then return nil end
    return tonumber(sub:match("(%d+)"))
end

-- Pure: the best rank of each spell from spellbook entries { name, id, sub }.
--   -> [name] = { id, n, ranks }
function R.BookFrom(entries)
    local book = {}
    for _, e in ipairs(entries or {}) do
        local n = R.RankOf(e.sub)
        if e.name and n then
            local b = book[e.name]
            if not b then book[e.name] = { id = e.id, n = n, ranks = 1 }
            else
                b.ranks = b.ranks + 1
                if n > b.n then b.id, b.n = e.id, n end
            end
        end
    end
    return book
end

-- Pure: did a lower rank go off than the best known? cast, top: rank numbers.
function R.Lower(cast, top)
    return type(cast) == "number" and type(top) == "number" and cast < top
end

-- Pure: the words for one.
function R.Words(name, cast, top, from)
    return string.format("%s went off at Rank %d; you know Rank %d%s", tostring(name), cast, top, from and (" (" .. from .. ")") or "")
end

local function subOf(id)
    if not id then return nil end
    local f = (C_Spell and C_Spell.GetSpellSubtext) or _G.GetSpellSubtext
    if not f then return nil end
    local ok, sub = pcall(f, id)
    if not ok then return nil end
    if A.Safe then sub = A.Safe(sub) end   -- (nil when the game hides it)
    return type(sub) == "string" and sub or nil
end

-- Your spellbook's entries { name, id, sub } (the player's own spells).
function R.Entries()
    local out = {}
    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookSpellBank) then return out end
    local bank = Enum.SpellBookSpellBank.Player
    for t = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local line = C_SpellBook.GetSpellBookSkillLineInfo(t)
        if line and not line.offSpecID then
            for i = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, i, bank)
                if ok and info and info.name and not info.isPassive then
                    local id = info.spellID or info.actionID
                    out[#out + 1] = { name = info.name, id = id, sub = info.subName ~= "" and info.subName or subOf(id) }
                end
            end
        end
    end
    return out
end

R.book = {}
-- Reads the spellbook again, and what each ranked spell's name stands for.
function R.Read()
    local entries = R.Entries()
    R.book = R.BookFrom(entries)
    R.ranked, R.names = 0, {}
    for name, b in pairs(R.book) do
        R.ranked = R.ranked + 1
        local _, _, _, id = A.SpellInfo(name)
        local n = R.RankOf(subOf(id))
        if id and n and R.Lower(n, b.n) then
            R.names[name] = { id = id, n = n, top = b.n, topId = b.id }
            if ns.problems and ns.problems.Note then
                pcall(ns.problems.Note, "spell rank", name, string.format("the name stands for Rank %d (spell %d); your best is Rank %d (spell %d)", n, id, b.n, b.id or 0))
            end
        end
    end
    R.entries = #entries
    if ns.oldRanks then ns.oldRanks.Dirty() end
    return R.book
end

-- (26.51.18) Pure: what a lower rank is put down to, in the problem's words. from: R.from's words, or nil.
-- Every press of Flow's four buttons tells R.Clicked (Audit.lua), so no "from" means the cast came from
-- outside Flow: a spell on your action bars, or a click binding, keeps the rank it was put there with
-- (0.35.742 said only "a click binding?", which a player with none set read as wrong).
-- (26.51.20) macro: the name of Flow's click-cast macro for the spell ("F Thorns"), to bind instead.
-- (26.53.67) binding: the click binding that holds that very rank, in words ("Alt + Left button").
function R.FromWords(from, macro, binding)
    if from then return " (a Flow press: " .. from .. ")" end
    if binding then
        return " (not a Flow press: " .. binding .. " in the game's Click Casting holds that rank; bind Flow's macro '"
            .. tostring(macro or "F ...") .. "' there instead: it casts your best rank)"
    end
    return " (not a Flow press: a spell on your action bars or a click binding keeps the rank it was put there with;"
        .. " drag the top rank from your spellbook onto it, or bind Flow's macro '" .. tostring(macro or "F ...")
        .. "' in Click Casting instead: it casts your best rank)"
end

-- (26.53.67) "Mark of the Wild ... (a Flow press: button 2's key, set to \"Ferocious Bite\")": any press of Flow's in the
-- second and a half before was blamed, whatever it was set to. The bite had gone off; the Mark was the player's own Alt + click
-- a second later. Pure: could a press set to this have cast it? set: a spell's name or number, or a macro's text.
-- -> true, false, or nil (what it was set to isn't known)
function R.Sets(set, name, id)
    if set == nil or set == "" then return nil end
    if tonumber(set) then return tonumber(set) == id end
    return tostring(set):lower():find(tostring(name):lower(), 1, true) ~= nil
end
-- Pure: which press of Flow's a cast is put down to, in words, or nil. from: R.from; binding: the click binding that holds
-- that very spell number (a press Flow can't tell about yields to it).
function R.Blame(from, name, id, now, binding)
    if not from or now - from.at > R.CLICK_SECS then return nil end
    local sets = R.Sets(from.set, name, id)
    if sets == false or (sets == nil and binding) then return nil end
    return from.what .. (sets and (", set to \"" .. tostring(from.set) .. "\"") or "")
end

-- A Flow button was clicked (ClickSlots.lua and others): what it was set to.
function R.Clicked(what, set)
    R.from = { what = what, set = set, at = GetTime() }
end

ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local id = spellID
    if A.Safe then id = A.Safe(spellID) end
    if type(id) ~= "number" then return end
    local name = A.SpellInfo(id)
    local b = name and R.book[name]
    if not b then return end
    if id == b.id then
        R.bestAt[name] = time()
        if ns.oldRanks then ns.oldRanks.BestWentOff(name) end
        return
    end
    local n = R.RankOf(subOf(id))
    if not R.Lower(n, b.n) then return end
    local CC, O = ns.clickCheck, ns.oldRanks
    local binding = CC and CC.HoldsNow and CC.HoldsNow(id) or nil
    local from = R.Blame(R.from, name, id, GetTime(), binding)
    if from then binding = nil end
    -- (26.53.71) Where it stands (a click, a bar slot, a macro of yours), when that's found: Flow Improvements shows it. One
    -- your own macro names is your choice: nothing is said about it.
    local place = not from and O and O.PlaceOf(name, id) or nil
    if place and place.kind == "macro" then return end
    local e = { name = name, id = id, flow = from and true or nil, known = place and true or nil, cast = n, top = b.n, from = from or binding and (binding .. " in Click Casting"), at = time() }
    R.casts[#R.casts + 1] = e
    while #R.casts > R.KEEP do table.remove(R.casts, 1) end
    ns:Log("cast", R.Words(name, n, b.n, e.from))
    if not from and not place and O then O.Dirty(); if ns.advisor and ns.advisor.Schedule then ns.advisor.Schedule() end end
    local key = name .. n
    if ns.problems and ns.problems.Note and not R.noted[key] then
        R.noted[key] = true
        pcall(ns.problems.Note, "spell rank", name, string.format("a lower rank went off: Rank %d, you know Rank %d%s", n, b.n, R.FromWords(from, CC and CC.NameFor and CC.NameFor(name) or nil, binding)))
    end
    -- (26.51.20) Not a Flow press: say once this session which of Flow's macros to bind instead ("Thorns went
    -- off at Rank 3 ... Bind 'F Thorns' in Click Casting instead"). ClickCheck.lua words it.
    if not from and ns.clickCheck and ns.clickCheck.TellRank then pcall(ns.clickCheck.TellRank, name, n, b.n, binding) end
end)

local function reread() C_Timer.After(1, function() pcall(R.Read) end) end
ns:On("PLAYER_LOGIN", reread)
ns:On("LEARNED_SPELL_IN_TAB", reread)
ns:On("SPELLS_CHANGED", function()
    if R.readAt and GetTime() - R.readAt < 10 then return end
    R.readAt = GetTime()
    reread()
end)

function R.Lines()
    local out = { string.format("Flow: spell ranks: %d spell(s) with ranks in your book (%d entries)", R.ranked or 0, R.entries or 0) }
    local any = false
    for name, v in pairs(R.names) do
        any = true
        out[#out + 1] = string.format("  %s: the name stands for Rank %d; your best is Rank %d", name, v.n, v.top)
    end
    if not any then out[#out + 1] = "  every name stands for your best rank (or the game doesn't say)" end
    if #R.casts == 0 then out[#out + 1] = "  no lower rank went off since login"
    else
        out[#out + 1] = "  lower ranks that went off:"
        for _, e in ipairs(R.casts) do out[#out + 1] = "    " .. date("%H:%M:%S", e.at) .. " " .. R.Words(e.name, e.cast, e.top, e.from) end
    end
    return out
end

ns:Register("help", "ranks", { order = 7, title = "Spell ranks", lines = {
    "/flow ranks - which rank of a spell Flow's buttons cast: what each name stands for, and lower ranks that went off",
    "/flow ranks fix - Flow Spell Ranks: your clicks and buttons that still cast an old rank, and what to do about each",
} })

ns.commands = ns.commands or {}
ns.commands.ranks = function(arg)
    pcall(R.Read)
    if tostring(arg or ""):lower() == "fix" and ns.oldRanks and ns.oldRanks.Open then ns.oldRanks.Open() return end
    for _, l in ipairs(R.Lines()) do print(l) end
end
