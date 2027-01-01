-------------------------------------------------------------------------------
-- Flow - Nav/LookWords.lua
-- Many mobs, one macro (26.53.63): the words their names begin with go into Flow Look's macro for those that don't fit.
--
-- Eleven kinds of Bloodscalp drop the Bloody Bone Necklaces and a macro holds 255 characters, three whole names or so.
-- "/target Bloodscalp" is one line for all of them: the game's /target takes the beginning of a name (/targetexact doesn't).
--   Known   the player's own macro of 5 Dec., "/target Saltstone", "/cast Moonfire", "/tm 8": the combat log has the skull
--           on a Saltstone Gazer and on a Saltstone Crystalhide. The end of a name finds nothing (26.51.11, "shadowstalker").
--           Whether Flow's own line does it too is counted for "--- look" (L.WordLines).
--   A wrong one   "Bloodscalp" finds a Bloodscalp Tiger as well, and a macro can't ask a name. So the line stands after the
--           cast: that press only targets. Then Flow reads who it is, and the next press tags one that counts. One that
--           doesn't is said ("not one you need") and never tagged, and the word stays out of the macro for a while.
--   Not in a fight   nothing can be read and written again there, so the word is for before one ([nocombat]).
--   One in sight   by its nameplate goes first, by its whole name (E.NearFirst). While one that doesn't count is in sight
--           the word stays out.
-- Only for the names an eye on the Flow Tracker set: what you typed yourself is looked for as you typed it.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

L.WORD_MIN = 4          -- letters: a shorter beginning ("Old", "The") finds anybody
L.WORDS_MOST = 3        -- beginnings weighed for one macro
L.WORD_REST = 15        -- seconds a word stays out after it found one that doesn't count; twice as long each time
L.WORD_REST_MOST = 240

local function starts(name, word) return name:sub(1, #word):lower() == word:lower() end
L.StartsWith = starts

-- Pure: what several of these names begin with, whole words only: "Venture Co. Miner" and "Venture Co. Workboss" ->
-- "Venture Co.". list: { { name, eye } }: only an eye's, never someone to talk to. -> { { word, n = how many, at = the first } },
-- the one for most names first
function L.FirstWords(list)
    local groups, by = {}, {}
    for i, e in ipairs(list) do
        local first = e.eye and not e.friend and e.name:match("^%S+")
        if first then
            local g = by[first]
            if not g then
                g = { word = e.name, n = 0, at = i }
                by[first], groups[#groups + 1] = g, g
            end
            g.n = g.n + 1
            while not (e.name == g.word or starts(e.name, g.word .. " ")) do g.word = g.word:match("^(.*%S)%s+%S+$") or first end
        end
    end
    local out = {}
    for _, g in ipairs(groups) do if g.n > 1 and #g.word >= L.WORD_MIN then out[#out + 1] = g end end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.at < b.at
    end)
    while #out > L.WORDS_MOST do table.remove(out) end
    return out
end
-- The macro's line for one (after the cast: L.KeyBody).
function L.WordLine(word) return "/target [@target,nocombat,dead][@target,nocombat,noexists] " .. word end

-------------------------------------------------------------------------------
-- When a word stays out
-------------------------------------------------------------------------------
L.others = {}      -- [nameplate] = the name of one in sight you don't look for
L.wordRest = {}    -- [word] = { till, secs }
-- Pure: may this word be in the macro now?
function L.WordFree(word, others, rest, now)
    local r = rest[word]
    if r and now < r.till then return false end
    for _, name in pairs(others) do if starts(name, word) then return false end end
    return true
end
-- For L.KeyBody. Is one out now that would be in: L.wordsOut (looked at again as its reason goes).
function L.WordsNow(word)
    local free = L.WordFree(word, L.others, L.wordRest, GetTime())
    if not free then L.wordsOut = true end
    return free
end
-- A nameplate that isn't one of yours came or went. -> true: the macro would be another one
function L.NoteOther(unit, name)
    local was = L.others[unit]
    L.others[unit] = name
    if name then
        for _, w in ipairs(L.macroWords or {}) do if starts(name, w) then return true end end
        return false
    end
    return was ~= nil and L.wordsOut == true
end
-- Once a second (E.WalkTick): a word's rest is over.
function L.RestOver(now)
    local over = false
    for _, r in pairs(L.wordRest) do
        if not r.over and now >= r.till then r.over, over = true, true end
    end
    return over
end

-------------------------------------------------------------------------------
-- What a word found
-------------------------------------------------------------------------------
-- Pure: did this press find its target by a word? c: L.StartPress's record: words, whole (the macro's), combat, before,
-- bguid; name, guid: your target now. -> the word, or nil
function L.ByWord(c, name, guid)
    if c.combat or not name or #(c.words or {}) == 0 then return nil end
    if name == c.before and (guid == nil or guid == c.bguid) then return nil end
    for _, n in ipairs(c.whole or {}) do if n == name then return nil end end
    for _, w in ipairs(c.words) do if starts(name, w) then return w end end
    return nil
end
-- What the words found, over reloads: { [word] = { found, wrong, who = { [mob] = how often } } }.
L.KEEP_WORDS = 20
local function store(word)
    local d = ns.db and ns.db.look
    if not d then return nil end
    d.words = d.words or {}
    if not d.words[word] then
        local n = 0
        for _ in pairs(d.words) do n = n + 1 end
        if n >= L.KEEP_WORDS then d.words = {} end
        d.words[word] = { found = 0, wrong = 0, who = {} }
    end
    return d.words[word]
end
-- A press is read (a moment after it, and as it ends: once). names, exact: who's looked for.
function L.CheckWord(c, names, exact)
    if c.wordRead then return end
    local okN, name = pcall(UnitName, "target")
    name = okN and A.Safe(name) or nil
    local guid = L.GuidOf("target")
    local word = L.ByWord(c, name, guid)
    if not word then return end
    c.wordRead = true
    L.WordFound(c, word, name, guid, L.Match(name, names, exact) ~= nil)
end
function L.WordFound(c, word, name, guid, counts)
    c.byWord = word
    local s = store(word)
    if counts then
        L.wordRest[word] = nil
        if s then s.found = s.found + 1 end
        return
    end
    c.wrong = name
    local r = L.wordRest[word]
    local secs = math.min(L.WORD_REST_MOST, r and r.secs * 2 or L.WORD_REST)
    L.wordRest[word] = { till = GetTime() + secs, secs = secs }
    -- (Only a mob's name is kept: a player's could begin so too.)
    if s then
        s.wrong = s.wrong + 1
        if type(guid) == "string" and guid:find("^Creature") then s.who[name] = (s.who[name] or 0) + 1 end
    end
    L.Ask()
end

-- What the macro has now, for the tooltips (E.FindLine).
function L.InMacro() return { noRoom = L.macroDropped, words = L.macroWords, whole = L.macroWhole } end

-- The diagnostics.
function L.WordLines()
    local d = ns.db and ns.db.look or {}
    local out = { "  beginnings of names in the macro: " .. (#(L.macroWords or {}) > 0 and table.concat(L.macroWords, ", ") or "none")
        .. (L.wordsOut and "; one left out for now" or "") }
    local names = {}
    for w in pairs(d.words or {}) do names[#names + 1] = w end
    table.sort(names)
    for _, w in ipairs(names) do
        local s, who = d.words[w], {}
        for n, k in pairs(s.who) do who[#who + 1] = n .. " " .. k end
        table.sort(who)
        out[#out + 1] = string.format("    /target %s found one you look for %d time(s), another %d%s", w, s.found, s.wrong,
            #who > 0 and (": " .. table.concat(who, ", ")) or "")
    end
    if #names == 0 then out[#out + 1] = "    none has found anybody yet: not known whether Flow's own line does" end
    return out
end
