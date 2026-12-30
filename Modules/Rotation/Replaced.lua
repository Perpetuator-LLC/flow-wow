-------------------------------------------------------------------------------
-- Flow - Rotation/Replaced.lua
-- A spell that takes another's place counts as having the one it replaced. (26.53.50)
--
-- "I already have Bear Form ... I just got Dire, so I'm not sure why it's telling me to get Bear Form."
-- Learning Dire Bear Form took Bear Form out of the spellbook, and everything that asked "do you know Bear
-- Form?" heard no: "Get Bear Form" was the first line of Flow Improvements, and a bear spell not learned yet
-- would have waited for it.
--
-- Two questions, two answers:
--   can you press it?        ns.rotation:Knows(spell): the spellbook, nothing else
--   do you have it already?  RP.Have()[spell]: this file. For what to train or fetch, and what waits for what
--
-- You have a spell when, in this order:
--   * it's in your spellbook;
--   * the game says a spell of yours is another form of it (its base spell);
--   * the game says a quest you've done teaches it (Flow's own list of class quests when the game says nothing);
--   * you know one named in its class-list line's replacedBy. Listed only where the game takes the old one
--     away, or the new one does all the old one did, so nobody would go and fetch the old one.
-- One not listed yet shows in the log as "left your spellbook as ... came" (NewSpell.lua).
--
-- What you chose for the old one on a button goes to the new one: RP.MoveChoices.
-------------------------------------------------------------------------------

local _, ns = ...
local RP = {}
ns.replaced = RP

-- Pure: a class list's pairs. -> { [old] = { new, ... } }
function RP.PairsOf(list)
    local out = {}
    for _, s in ipairs(list or {}) do
        if s.spell and type(s.replacedBy) == "table" then out[s.spell] = s.replacedBy end
    end
    return out
end
-- Pure: the spell you know in the old one's place (one that was replaced itself in its turn), or nil.
function RP.NowFor(old, known, pairsOf, depth)
    for _, new in ipairs(pairsOf[old] or {}) do
        if known[new] then return new end
        local later = (depth or 0) < 5 and RP.NowFor(new, known, pairsOf, (depth or 0) + 1) or nil
        if later then return later end
    end
    return nil
end
-- Pure: did a quest you've done teach this class-list spell? done(id) -> bool; teaches(id) -> { [spell] = true },
-- or nil when the game doesn't say. (A quest Flow only guessed from its level, ClassQuests.lua, needs the game's word.)
function RP.QuestGave(s, done, teaches)
    for _, id in ipairs(type(s.quest) == "table" and s.quest or {}) do
        if done(id) then
            local t = teaches(id)
            if t and t[s.spell] or (not t and not s.questFromData) then return true end
        end
    end
    return false
end
-- Pure: what you have. known: your spellbook; list: your class's spells; bases: { [spell] = true } the game's
-- base spells of yours; done, teaches: RP.QuestGave's (nil: quests not asked).
-- -> { [spell] = true }, { [old] = the one in its place }
function RP.With(known, list, bases, done, teaches)
    local have, past, pairsOf = {}, {}, RP.PairsOf(list)
    for name, v in pairs(known or {}) do if v then have[name] = true end end
    for name in pairs(bases or {}) do have[name] = true end
    for _, s in ipairs(list or {}) do
        if s.spell and not (known and known[s.spell]) then
            local now = RP.NowFor(s.spell, known or {}, pairsOf)
            if now then have[s.spell], past[s.spell] = true, now
            elseif done and not have[s.spell] and RP.QuestGave(s, done, teaches) then have[s.spell] = true end
        end
    end
    return have, past
end

-- Every class's pairs in one, for a question about a form (the names are one class's own). Built once: the lists don't change them.
local every
local function everyPair()
    if every then return every end
    every = {}
    for _, list in ns:Each("classSpells") do
        for old, news in pairs(RP.PairsOf(list)) do every[old] = news end
    end
    return every
end
-- Is this form the one meant, or the one that took its place? (Maul is Bear Form's: Dire Bear Form's too.)
function RP.FormIs(meant, form)
    if meant == form then return true end
    if meant == nil or form == nil then return false end
    return RP.NowFor(meant, { [form] = true }, everyPair()) == form
end
-- The spells this one took the place of. -> { old, ... }
function RP.Before(new)
    local out = {}
    for old in pairs(everyPair()) do
        if RP.NowFor(old, { [new] = true }, everyPair()) then out[#out + 1] = old end
    end
    table.sort(out)
    return out
end

-------------------------------------------------------------------------------
-- Yours
-------------------------------------------------------------------------------
-- The game's base spells of yours (NewSpell.lua NS.BaseName), read once for each spellbook (E:RefreshSpells makes a new table).
local bases, basesFor
local function basesOf(known)
    if basesFor == known then return bases end
    local out = {}
    for name in pairs(known) do
        local ok, base = pcall(function()
            local _, _, _, id = ns.api.SpellInfo(name)
            return id and ns.newSpell.BaseName(id) or nil
        end)
        if ok and type(base) == "string" and not known[base] then out[base] = true end
    end
    bases, basesFor = out, known
    return out
end
local function classList()
    local _, class = UnitClass("player")
    return ns:Get("classSpells", class or "") or {}
end
local function done(id) return ns.quests.IsCompleted and ns.quests:IsCompleted(id) and true or false end
local function teaches(id) return ns.classQuests.Teaches(id) end
-- What you have, for "what's left to train or fetch?". -> { [spell] = true }, { [old] = the one in its place }
function RP.Have()
    local known = ns.rotation:KnownSpells()
    return RP.With(known, classList(), basesOf(known), done, teaches)
end

-------------------------------------------------------------------------------
-- Your choices for the old one (Flow Buttons)
-------------------------------------------------------------------------------
local function isTable(v) return type(v) == "table" end
-- Pure: a press that cast the old spell casts the new one, and what you chose for the old form is the new form's,
-- where you've chosen nothing for that press there. The old form's go: it can't be taken any more. Done again it
-- changes nothing. store: ButtonPins.lua's { [b] = { [slot] = { ["<form>|<situation>"] = pin } } }; off: { [key] = true },
-- the situations that use Flow's choices (nil: none). -> how many choices changed
function RP.Move(store, off, old, new)
    local n = 0
    local from = "^" .. old:gsub("%p", "%%%0") .. "|"
    local rows = {}
    for _, row in pairs(isTable(store) and store or {}) do
        for _, conds in pairs(isTable(row) and row or {}) do if isTable(conds) then rows[#rows + 1] = conds end end
    end
    -- (One press per spell in a situation, as ButtonPins.lua keeps it.)
    local function used(key, spell)
        for _, conds in ipairs(rows) do if isTable(conds[key]) and conds[key].spell == spell then return true end end
        return false
    end
    for _, conds in ipairs(rows) do
        local keys = {}
        for key in pairs(conds) do keys[#keys + 1] = key end
        for _, key in ipairs(keys) do
            local pin = conds[key]
            if isTable(pin) and pin.spell == old then
                n = n + 1
                if used(key, new) then conds[key], pin = nil, nil else pin.spell = new end
            end
            if pin and type(key) == "string" and key:find(from) then
                local to = new .. key:sub(#old + 1)
                n = n + 1
                conds[key] = nil
                if conds[to] == nil and not (isTable(pin) and pin.spell and used(to, pin.spell)) then conds[to] = pin end
            end
        end
    end
    if isTable(off) then
        for _, key in ipairs({ old .. "|fight", old .. "|calm" }) do
            if off[key] then off[key], off[new .. key:sub(#old + 1)] = nil, true end
        end
    end
    return n
end
-- Pure: that, for every spell the game took out of your spellbook (one you still have keeps its choices).
function RP.MoveAll(store, off, known, pairsOf)
    local n = 0
    for old in pairs(pairsOf) do
        local new = not known[old] and RP.NowFor(old, known, pairsOf) or nil
        if new then n = n + RP.Move(store, off, old, new) end
    end
    return n
end
-- Yours, when your spells change (ButtonPins.lua). -> how many choices changed
function RP.MoveChoices(store)
    local sit = ns.db.buttonSit
    local n = RP.MoveAll(store, isTable(sit) and sit.off or nil, ns.rotation:KnownSpells(), RP.PairsOf(classList()))
    if n > 0 then ns:Log("buttons", string.format("%d choice(s) of yours went to the spell or form that took the old one's place", n)) end
    return n
end
