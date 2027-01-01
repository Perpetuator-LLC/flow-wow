-------------------------------------------------------------------------------
-- Flow - Rotation/OldRanks.lua
-- What of yours still casts an old rank (26.53.71).
--
-- "If we can detect that it's bound to a lower level skill or spell, then we should identify it to show them in Flow
-- Improvements." The game keeps a spell by its rank where you put it: a click in Click Casting, a slot on a bar, a rank
-- written in a macro. Learn the next rank and each goes on casting the old one, with nothing to see.
--
-- One list, from one function (O.Find), of a spell each, with the places that hold it:
--   click   a click binding that holds the spell by its number (one on a macro counts by what the macro casts);
--   bar     an action bar slot, a form's bar too (not with "Upgrade spell ranks on your bars" off: then it's your choice);
--   macro   a macro of yours that names a rank or a spell's number. That's likely meant (a smaller heal, for mana): it is
--           said last, once, and hiding it is one click;
--   seen    a lower rank went off and no place was found for it (Ranks.lua): only while the game's list of clicks can't be read.
-- Flow's own buttons and macros cast by name, so none of them is ever here. A spell with no ranks isn't either.
--
-- Worked out when it's asked for after something it goes by changed (O.Dirty): your spells, bars, macros, clicks. No timer.
-- Flow Improvements shows a row a spell, heals first; a click on it does what can be done at once (a bar slot), and for a click of
-- yours opens the game's Click Casting, with Flow's panel beside it (26.53.144, Modules/ClickOpen.lua, ClickCasting.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local O = {}
ns.oldRanks = O

O.SLOTS = 180          -- every bar the client has: pages, the side bars, the forms' bars, bars 6 to 8
O.HEAL, O.OTHER, O.CHOSEN = 72, 52, 8   -- importance in Flow Improvements

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the ranks and spell numbers a macro asks for: { { name, n } or { id } }. Only /cast and its kin (a number after /use
-- is a bag or gear slot).
function O.MacroRanks(body)
    local out = {}
    for line in tostring(body or ""):gmatch("[^\r\n]+") do
        local cmd, rest = line:match("^%s*/(%a+)%s+(.+)$")
        cmd = cmd and cmd:lower()
        if cmd == "cast" or cmd == "use" or cmd == "castsequence" or cmd == "castrandom" then
            rest = rest:gsub("%b[]", " "):gsub("reset=%S+", " ")
            for part in rest:gmatch((cmd == "cast" or cmd == "use") and "[^;]+" or "[^;,]+") do
                part = part:gsub("^[%s!]+", ""):gsub("%s+$", "")
                local name, sub = part:match("^(.-)%s*%(([^()]*%d[^()]*)%)$")
                if name and name ~= "" then out[#out + 1] = { name = name, n = tonumber(sub:match("%d+")) }
                elseif cmd ~= "use" and part:match("^%d+$") then out[#out + 1] = { id = tonumber(part) } end
            end
        end
    end
    return out
end

-- Pure: a bar slot, in words. formBar(slot) -> the form whose bar it's on, and its place on it; slotName(slot) -> NS.SlotName.
function O.SlotWords(slot, formBar, slotName)
    local form, pos = nil, nil
    if formBar then form, pos = formBar(slot) end
    if form then return string.format("%s bar, slot %d", form, pos) end
    for i, first in ipairs({ 145, 157, 169 }) do
        if slot >= first and slot < first + 12 then return string.format("Action Bar %d, slot %d", i + 5, slot - first + 1) end
    end
    if slot >= 13 and slot <= 24 then return string.format("Action Bar 1, page 2, slot %d", slot - 12) end
    return slotName and slotName(slot) or ("slot " .. slot)
end

local PLACE = { click = 1, bar = 2, macro = 3, seen = 4 }

-- Pure: the list. src: {
--   book = Ranks.lua's best ranks ({ [name] = { id, n } }), nameOf(id), iconOf(id), rankOf(id) -> number or nil,
--   bindings = the click bindings (nil: none to read), whole = is that all of them, press(b) -> words,
--   macros = { { index, name, body } }, slots = { [slot] = spell ID } (nil: not looked at), slotWords(slot),
--   casts = Ranks.lua's lower ranks that went off, bestAt = [name] = when its best rank last did,
--   heals = { [name] = true } }
-- -> the list, and the spell numbers of other ranks whose rank the game hasn't said (yet). The list: { { spell, best, bestId, cast = the lowest rank found, icon, heal, chosen = only macros of yours, places = { { kind,
--      words, cast, id, slot, macro, press } } } }, heals first and what you likely meant last
function O.Find(src)
    local book, byName, list, lower, unread = src.book or {}, {}, {}, {}, {}
    for name in pairs(book) do lower[name:lower()] = name end
    local function add(name, cast, place)
        local b = name and book[name]
        if b and cast == nil and place.id and place.id ~= b.id then unread[#unread + 1] = place.id end
        if not b or type(cast) ~= "number" or type(b.n) ~= "number" or cast >= b.n then return end
        local e = byName[name]
        if not e then
            e = { spell = name, best = b.n, bestId = b.id, cast = cast, icon = src.iconOf and src.iconOf(b.id) or nil,
                  heal = src.heals and src.heals[name] or false, places = {} }
            byName[name], list[#list + 1] = e, e
        end
        place.cast = cast
        e.cast = math.min(e.cast, cast)
        e.places[#e.places + 1] = place
    end
    local onMacro = {}
    for _, b in ipairs(src.bindings or {}) do
        if b.type == 1 then
            add(src.nameOf(b.actionID), src.rankOf(b.actionID), { kind = "click", id = b.actionID, words = src.press(b), press = src.press(b) })
        elseif b.type == 2 then
            onMacro[b.actionID] = onMacro[b.actionID] or src.press(b)
        end
    end
    local slots = {}
    for slot in pairs(src.slots or {}) do slots[#slots + 1] = slot end
    table.sort(slots)
    for _, slot in ipairs(slots) do
        local id = src.slots[slot]
        add(src.nameOf(id), src.rankOf(id), { kind = "bar", id = id, slot = slot, words = src.slotWords and src.slotWords(slot) or ("slot " .. slot) })
    end
    for _, m in ipairs(src.macros or {}) do
        local has = {}
        for _, r in ipairs(O.MacroRanks(m.body)) do
            local name = r.id and src.nameOf(r.id) or r.name and lower[r.name:lower()]
            local n = r.id and src.rankOf(r.id) or r.n
            if name and n then
                local h = has[name] or { low = n, high = n, id = r.id }
                if n < h.low then h.low, h.id = n, r.id end
                h.high = math.max(h.high, n)
                has[name] = h
            end
        end
        for name, h in pairs(has) do
            -- (One that asks for the best rank too, a big heal and a small one, was written on purpose: left out.)
            if not (book[name] and h.high >= (book[name].n or 0)) then add(name, h.low, { kind = "macro", id = h.id, macro = m.name, press = onMacro[m.index],
                words = "your macro '" .. tostring(m.name) .. "'" .. (onMacro[m.index] and (" (" .. onMacro[m.index] .. ")") or "") }) end
        end
    end
    if not src.whole and src.slots then   -- (older ranks kept on your bars by choice: what went off may be one of those)
        for _, c in ipairs(src.casts or {}) do
            local e = byName[c.name]
            if not (c.flow or c.known or e) and (c.at or 0) >= ((src.bestAt or {})[c.name] or 0) then
                add(c.name, c.cast, { kind = "seen", id = c.id, words = "a click or a button of yours" })
            end
        end
    end
    for _, e in ipairs(list) do
        e.chosen = true
        for _, p in ipairs(e.places) do if p.kind ~= "macro" then e.chosen = false end end
        table.sort(e.places, function(a, b)
            if a.kind ~= b.kind then return PLACE[a.kind] < PLACE[b.kind] end
            if (a.slot or 0) ~= (b.slot or 0) then return (a.slot or 0) < (b.slot or 0) end
            return a.words < b.words
        end)
    end
    table.sort(list, function(a, b)
        if a.chosen ~= b.chosen then return b.chosen end
        if a.heal ~= b.heal then return a.heal end
        return a.spell < b.spell
    end)
    return list, unread
end

-- Pure: one spell's row. "Alt + Left click casts Mark of the Wild Rank 4: you know Rank 5"
function O.Words(e)
    local p = e.places[1]
    local more = #e.places > 1 and string.format(" (and %d more)", #e.places - 1) or ""
    if p.kind == "bar" then return string.format("%s has %s Rank %d%s: you know Rank %d", p.words, e.spell, p.cast, more, e.best) end
    if p.kind == "macro" then
        return string.format("Your macro '%s' asks for %s Rank %d%s: you know Rank %d. Fine if you meant it", p.macro, e.spell, p.cast, more, e.best)
    end
    if p.kind == "seen" then return string.format("%s went off at Rank %d%s: you know Rank %d", e.spell, p.cast, more, e.best) end
    return string.format("%s casts %s Rank %d%s: you know Rank %d", p.words, e.spell, p.cast, more, e.best)
end

-- Pure: what there is to put right of an entry: on a bar (Flow does it), on a click (in the game's Click Casting).
function O.Todo(e)
    local bar, click = false, false
    for _, p in ipairs(e.places) do
        if p.kind == "bar" then bar = true elseif p.kind ~= "macro" then click = true end
    end
    return bar, click
end

-- Pure: Flow Improvements' rows. put(entry), open(), arm(row, after, still): what a click does.
function O.Advice(list, put, open, arm)
    local out = {}
    for _, e in ipairs(list or {}) do
        local item = { importance = e.chosen and O.CHOSEN or e.heal and O.HEAL or O.OTHER,
            text = (e.icon and string.format("|T%s:14|t ", tostring(e.icon)) or "") .. O.Words(e),
            hideAs = e.spell .. " Rank " .. e.cast, improves = { e.heal and "Healing" or "Your spells" }, tips = {} }
        if #e.places > 1 then
            for _, p in ipairs(e.places) do item.tips[#item.tips + 1] = string.format("%s: Rank %d", p.words, p.cast) end
        end
        local bar, click = O.Todo(e)
        if click then   -- (and its bar slots at once, if it has some)
            item.onClick, item.openLabel = function() if bar then put(e) end open() end, "the game's Click Casting, to put it right"
            item.arm = arm and function(row, still) return arm(row, bar and function() put(e) end or nil, still) end or nil
        elseif bar then
            item.act, item.actLabel = function() put(e) end, string.format("put Rank %d there", e.best)
        else item.tips[#item.tips + 1] = "To change it, take the rank out of it in the macro window (/macro)." end
        out[#out + 1] = item
    end
    return out
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------

local function nameOf(id) return (ns.api.SpellInfo(id or 0)) end
local function iconOf(id) return (select(2, ns.api.SpellInfo(id or 0))) end

-- The form whose bar a slot is on, and its place there.
local function formBar(slot)
    local AP = ns.autopush
    if slot < 73 or slot > 120 or not (AP and AP.FormSlots) then return nil end
    for _, s in ipairs(ns.api.StanceSpells and ns.api.StanceSpells() or {}) do
        local first, last = AP.FormSlots(AP.BarOf(s.name))
        if first and slot >= first and slot <= last then return s.name, slot - first + 1 end
    end
end
O.slotWords = function(slot) return O.SlotWords(slot, formBar, ns.newSpell.SlotName) end

-- Your macros: { { index, name, body } }: the account's, then this character's.
function O.Macros()
    local out = {}
    if not (GetNumMacros and GetMacroInfo) then return out end
    local ok, all, own = pcall(GetNumMacros)
    if not ok then return out end
    local base = tonumber(_G.MAX_ACCOUNT_MACROS) or 120
    local function read(from, n)
        for i = from + 1, from + (tonumber(n) or 0) do
            local okM, name, _, body = pcall(GetMacroInfo, i)
            if okM and name then out[#out + 1] = { index = i, name = name, body = body } end
        end
    end
    read(0, all); read(base, own)
    return out
end

-- The spells on your bars: { [slot] = spell ID }; nil while you keep older ranks there on purpose (the setting).
function O.Slots(rest)
    if ns.db.spellbar.upgradeRanks == false or not GetActionInfo then return nil end
    local out = {}
    for slot = 1, O.SLOTS do
        if HasAction(slot) then
            local kind, id = GetActionInfo(slot)
            id = ns.api.Safe(id)
            if kind == "spell" and type(id) == "number" then out[slot] = id end
        end
        if rest and slot % 60 == 0 then rest() end
    end
    return out
end

local function heals()
    local _, class = UnitClass("player")
    local def, out = ns:Get("rotation", ns.api.Safe(class) or ""), {}
    local _, kind = ns.clickCheck.MacroSpells(def, function() return true end)
    for spell, k in pairs(kind) do if k == "heal" then out[spell] = true end end
    return out
end

O.stamp = 0
-- Something the list goes by changed: it's worked out again when it's next asked for.
function O.Dirty()
    O.stamp, O.list = O.stamp + 1, nil
    if O.Repaint then O.Repaint() end
end

-- Its best rank went off: a row that only says a lower one did is over.
function O.BestWentOff(spell)
    for _, e in ipairs(O.list or {}) do
        if e.spell == spell and e.places[1].kind == "seen" then O.Dirty() return true end
    end
end

-- The list as it is now. rest(): called between its parts (Flow Improvements spreads its look over frames).
function O.List(rest)
    if O.list then return O.list end
    local R, CC = ns.ranks, ns.clickCheck
    if not (R and R.entries and CC) then return {} end   -- (your spellbook hasn't been read yet)
    local stamp = O.stamp
    local bindings, whole = CC.Now("old ranks")
    if rest then rest() end
    local slots = O.Slots(rest)
    if rest then rest() end
    local macros = O.Macros()
    if rest then rest() end
    local list, unread = O.Find({ book = R.book, nameOf = nameOf, iconOf = iconOf, rankOf = CC._rankOf, bindings = bindings, whole = whole,
        press = CC.PressWords, macros = macros, slots = slots, slotWords = O.slotWords, casts = R.casts, bestAt = R.bestAt, heals = heals() })
    if stamp == O.stamp then O.list = list end
    if #unread > 0 then O.Ask(unread) end
    return list
end

-- A rank's words come with the spell's data, and the game loads those of a spell you don't have in your spellbook when it's asked
-- to: asked, and looked at again a moment later, a few times for each at most.
O.ASKS, O.asked = 3, {}
function O.Ask(ids, load, later)
    load = load or C_Spell and C_Spell.RequestLoadSpellData
    if not load then return false end
    local any = false
    for _, id in ipairs(ids) do
        if (O.asked[id] or 0) < O.ASKS then
            O.asked[id], any = (O.asked[id] or 0) + 1, true
            pcall(load, id)
        end
    end
    if any then
        (later or ns.perf.Later)(2, function()
            O.Dirty()
            if ns.advisor and ns.advisor.Schedule then ns.advisor.Schedule() end
        end)
    end
    return any
end

-- Where a spell number that went off stands, if it's on the list: its place, or nil.
function O.PlaceOf(spell, id)
    local ok, list = pcall(O.List)
    for _, e in ipairs(ok and list or {}) do
        if e.spell == spell then
            local n = ns.clickCheck._rankOf(id)
            for _, p in ipairs(e.places) do if p.kind ~= "seen" and (p.id == id or p.cast == n) then return p end end
        end
    end
end

-- The spells your clicks hold at an old rank: each gets a macro to put there instead (ClickCheck.lua CC.Sync).
function O.ClickSpells()
    local out = {}
    local ok, list = pcall(O.List)
    for _, e in ipairs(ok and list or {}) do
        for _, p in ipairs(e.places) do
            if p.kind == "click" or p.kind == "seen" then out[#out + 1] = e.spell break end
        end
    end
    return out
end

-- Puts the best rank on the bar slots that still hold an old one of it. opts (tests): { now(slot) -> spell ID, put(id, slots) }
-- -> how many, and what to say
function O.PutOnBars(e, opts)
    opts = opts or {}
    if ns.clickCheck.InCombat() then
        ns.AfterCombat("oldRanks:" .. e.spell, function() O.PutOnBars(e) end)
        return 0, "The game locks your bars in a fight: Rank " .. e.best .. " goes on as it ends."
    end
    local now = opts.now or function(slot)
        local kind, id = GetActionInfo(slot)
        return kind == "spell" and ns.api.Safe(id) or nil
    end
    local slots = {}
    for _, p in ipairs(e.places) do
        if p.kind == "bar" and now(p.slot) == p.id then slots[#slots + 1] = p.slot end   -- (not one you changed since)
    end
    if #slots > 0 then (opts.put or ns.newSpell.PutOn)(e.bestId, slots) end
    O.Dirty()
    if ns.advisor and ns.advisor.Schedule then ns.advisor.Schedule() end
    return #slots, #slots > 0 and string.format("%s Rank %d is on your bar now (%d slot%s).", e.spell, e.best, #slots, #slots == 1 and "" or "s")
        or (e.spell .. ": that slot holds something else now.")
end

ns:Register("advisor", "oldRanks", {
    check = function(rest)
        return O.Advice(O.List(rest), function(e) ns:Print((select(2, O.PutOnBars(e)))) end, function() ns.clickCasting.Open() end,
            function(row, after, still) return ns.clickOpen.Arm(row, { from = "from Flow Improvements", after = after, still = still }) end)
    end,
})

-- /flow ranks fix: your bars at once, and Flow Click Casting for a click. opts: O.PutOnBars' (tests). -> slots put right, clicks left
function O.Fix(opts)
    local list, n, clicks, mine = O.List(), 0, 0, 0
    for _, e in ipairs(list) do
        local bar, click = O.Todo(e)
        if bar then
            local did, words = O.PutOnBars(e, opts)
            n = n + did
            ns:Print(words)
        end
        if click then clicks = clicks + 1 elseif not bar then mine = mine + 1 end
    end
    if clicks > 0 then ns.clickCasting.Open()
    elseif #list == mine then
        ns:Print("no click or bar button of yours casts an old rank." .. (mine > 0 and " (A macro of yours asks for one: /flow clicks says which.)" or ""))
    end
    return n, clicks
end

ns:On("ACTIONBAR_SLOT_CHANGED", function() if O.list then O.Dirty() end end)

-- The diagnostics (in "--- clicks").
function O.Lines()
    local out = {}
    local ok, list = pcall(O.List)
    if not ok then return { "old ranks: " .. tostring(list) } end
    out[1] = #list == 0 and "old ranks: none found on your clicks, bars and macros" or string.format("old ranks: %d spell(s)", #list)
    for _, e in ipairs(list) do
        for _, p in ipairs(e.places) do
            out[#out + 1] = string.format("  %s Rank %d (you know %d): %s, %s%s", e.spell, p.cast, e.best, p.kind, p.words, e.chosen and "; likely meant" or "")
        end
    end
    return out
end
