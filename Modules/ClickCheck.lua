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
-- Flow can't (and shouldn't) change the game's click bindings, but it can
-- read them and say so:
--   /flow clicks        what each mouse button does on a unit frame
--   the diagnostics     the same, saved at every /reload
--   Flow Improvements   a line when the plain left or right click does nothing
--   /flow under         what is under the mouse right now (hover the frame that
--                       ignores your clicks first): a name starting with Flow
--                       would be ours, sitting on top of it

local _, ns = ...
local CC = {}
ns.clickCheck = CC

local BUTTON_NAME = { BUTTON1 = "Left button", BUTTON2 = "Right button", BUTTON3 = "Middle button",
                      BUTTON4 = "Button 4", BUTTON5 = "Button 5" }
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
CC.RANK_FIX ="A click binding keeps the rank it was given. In Click Bindings drag the top rank from your spellbook onto it "
    .. "(the spellbook's Rank line says which is which). If it won't take, make a macro that casts the spell by name, "
    .. "/cast [@mouseover] Healing Touch, and bind the macro there instead: a name always casts your best rank."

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
        local press = string.format("%s%s", modText and modText(b.modifiers or 0) or "", BUTTON_NAME[id] or (n and ("Button " .. n)) or tostring(b.button))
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

local function modText(mods)
    if mods == 0 then return "" end
    if C_ClickBindings and C_ClickBindings.GetStringFromModifiers then
        local ok, s = pcall(C_ClickBindings.GetStringFromModifiers, mods)
        if ok and type(s) == "string" and s ~= "" then return (s:gsub("%-+$", "")) .. " + " end
    end
    return "modifier " .. tostring(mods) .. " + "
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
    local list = CC.Read()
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
-- casting the lower one." A click binding keeps the rank it was given, and on Forever the game's list
-- doesn't even show Flow which spells you bound (only Target and Open menu): Flow can neither read nor
-- change them. A macro that casts a spell by its name always casts your best rank, and keeps doing so as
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
CC.KIND_WORDS = { heal = "heal", cure = "cure", buff = "buff", rez = "resurrection" }

-- Pure: a macro's name (the game takes 16 letters) and its words. kind "rez": only on the dead;
-- anything else on whoever your mouse is over (alive), else your target, else you.
function CC.MacroName(spell) return ("F " .. tostring(spell)):sub(1, CC.NAME_MAX) end
function CC.MacroBody(spell, kind)
    if kind == "rez" then return "#showtooltip " .. spell .. "\n/cast [@mouseover,help,dead][help,dead] " .. spell end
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

-- Pure: free places among this character's own macros. perChar: how many it has; max: the game's
-- limit (nil: 18). -> room, max
function CC.Room(perChar, max)
    max = tonumber(max) or CC.ROOM_FALLBACK
    return math.max(0, max - (tonumber(perChar) or 0)), max
end

-- Pure: what to do with each macro, in the order of `spells` (so what doesn't fit is the least useful).
--   have(name) -> nil (no such macro) or { body, icon };  room: free places;
--   gone: [name] = true for ones Flow made before (one missing now was deleted by you: left alone);
--   iconOf(spell) -> the spell's icon (nil: not known).
-- -> { make, edit, keep, full, gone = lists of { name, spell, kind, body, icon }, room = places left }
function CC.MacroPlan(spells, kindOf, have, room, gone, iconOf)
    local plan = { make = {}, edit = {}, keep = {}, full = {}, gone = {} }
    local names = CC.MacroNames(spells)
    room = tonumber(room) or 0
    for _, spell in ipairs(spells or {}) do
        local kind = kindOf and kindOf[spell] or "heal"
        local e = { name = names[spell], spell = spell, kind = kind, body = CC.MacroBody(spell, kind),
                    icon = iconOf and iconOf(spell) or nil }
        local h = have(e.name)
        if h then
            -- Icons are compared only as numbers: a client that gives back a path never gets a rewrite for it.
            local iconSame = not (type(h.icon) == "number" and type(e.icon) == "number") or h.icon == e.icon
            if CC.SameBody(h.body, e.body) and iconSame then table.insert(plan.keep, e) else table.insert(plan.edit, e) end
        elseif gone and gone[e.name] then table.insert(plan.gone, e)
        elseif room > 0 then
            room = room - 1
            table.insert(plan.make, e)
        else table.insert(plan.full, e) end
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
-- open), dry (only says what it would do), io, store (this character's saved list), def, class,
-- knows, rez }.  -> plan (nil when nothing was done), why (the reason, then)
function CC.Sync(opts)
    opts = opts or {}
    if not opts.dry and CC.InCombat() then CC.pending = true; return nil, "after this fight" end
    local io = opts.io or CC.GameIO()
    if not io.can() then return nil, "this client can't make macros" end
    if not opts.dry and not opts.manual and io.busy() then CC.pending = true; return nil, "once the macro window is closed" end
    local store = opts.store or (ns.db and ns.db.clickMacros) or {}
    store.made = store.made or {}
    local def, class = opts.def, opts.class
    if not def then def, class = classDef() end
    local E = ns.rotation
    local knows = opts.knows or function(s) return E and E.Knows and E:Knows(s) or false end
    local rez = opts.rez or (ns.actions and ns.actions.RES_SPELLS and ns.actions.RES_SPELLS[class or ""])
    local spells, kindOf = CC.MacroSpells(def, knows, { reaches = io.reaches, rez = rez })
    local perChar = io.count()
    -- Just logged in: none listed where Flow made some before means the game hasn't loaded them yet.
    if perChar == nil or (perChar == 0 and next(store.made) ~= nil and not opts.manual and not opts.dry) then
        CC.pending = true
        return nil, "your macros aren't loaded yet"
    end
    local found = {}
    local function have(name) local h = io.find(name); found[name] = h; return h end
    local room, max = CC.Room(perChar, io.max())
    local plan = CC.MacroPlan(spells, kindOf, have, room, (not opts.manual) and store.made or nil, io.icon)
    plan.max, plan.failed = max, {}
    if opts.dry then return plan, nil end
    CC.written = CC.written or {}
    -- What Flow wrote this session, and what the game gave back right after: when the game keeps it a little
    -- differently, the same thing isn't written again at every look (one you changed since is).
    local function state(h) return h and (tostring(h.body) .. "|" .. tostring(h.icon)) or nil end
    local function wrote(e, key) CC.written[e.name] = { want = key, back = state(io.find(e.name)) } end
    -- Edits first: making one may move the others' places in the list.
    for _, e in ipairs(plan.edit) do
        local key = e.body .. "|" .. tostring(e.icon)
        local h, w = found[e.name], CC.written[e.name]
        if w and w.want == key and w.back ~= nil and w.back == state(h) then
            e.odd = true
        elseif h and h.idx and io.edit(h.idx, e.name, e.icon or CC.ICON, e.body) then
            wrote(e, key)
        else
            table.insert(plan.failed, e)
        end
    end
    for _, e in ipairs(plan.make) do
        if io.create(e.name, e.icon or CC.ICON, e.body) then
            wrote(e, e.body .. "|" .. tostring(e.icon))
            store.made[e.name] = true
        else
            table.insert(plan.failed, e)
        end
    end
    for _, list in ipairs({ plan.keep, plan.edit }) do
        for _, e in ipairs(list) do store.made[e.name] = true end
    end
    CC.pending = nil
    CC.last, CC.lastAt = plan, time()
    return plan, nil
end

CC.MACRO_HOW = "Open the game's Key Bindings, Click Casting, and drag each \"F ...\" macro (the macro window's character tab, /macro) "
    .. "onto the click it replaces. They cast your best rank, on whoever your mouse is over."

-- Pure: the one chat line about macros not told of before (told: [name] = true, and "full:"..name). -> text or nil
function CC.TellWords(plan, told)
    told = told or {}
    local new, full = {}, {}
    for _, e in ipairs(plan and plan.make or {}) do if not told[e.name] then new[#new + 1] = "'" .. e.name .. "'" end end
    for _, e in ipairs(plan and plan.full or {}) do if not told["full:" .. e.name] then full[#full + 1] = e.spell end end
    if #new == 0 and #full == 0 then return nil end
    local parts = {}
    if #new > 0 then
        parts[#parts + 1] = "Flow made " .. table.concat(new, ", ") .. ": drag each onto its click in Key Bindings > Click Casting, once;"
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
ns:On("SPELLS_CHANGED", function() if CC.started then CC.Schedule() end end)
ns:On("LEARNED_SPELL_IN_TAB", function() if CC.started then CC.Schedule() end end)
ns:On("PLAYER_REGEN_ENABLED", function() if CC.pending then CC.Schedule() end end)

-- The name of the macro for a spell (the one Flow keeps, else the one it would make).
function CC.NameFor(spell)
    for _, field in ipairs({ "keep", "edit", "make", "full", "gone" }) do
        for _, e in ipairs(CC.last and CC.last[field] or {}) do if e.spell == spell then return e.name end end
    end
    return CC.MacroName(spell)
end

-- Pure: what to say when a lower rank of a spell went off and it wasn't a Flow press (Ranks.lua).
-- made: the macro exists.
-- (26.53.67) binding: the click binding that holds that rank, when it's known which ("Alt + Left button").
function CC.RankWords(spell, cast, top, name, made, binding)
    name = name or CC.MacroName(spell)
    local head = string.format("%s went off at Rank %s (you know Rank %s).", tostring(spell), tostring(cast), tostring(top))
    local whose = binding and (" " .. binding .. " in Click Casting holds that rank.") or " From a click binding?"
    if made then
        return head .. whose .. " Bind '" .. name .. "' in Click Casting instead: it always casts your best rank."
    end
    return head .. whose .. " /flow clicks macros makes '" .. name .. "'; bind that in Click Casting instead:"
        .. " it always casts your best rank."
end
-- Said once a session for each spell. -> the words (nil: said already)
CC.rankTold = {}
function CC.TellRank(spell, cast, top, binding)
    if not spell or CC.rankTold[spell] then return nil end
    CC.rankTold[spell] = true
    local name = CC.NameFor(spell)
    local made = false
    if GetMacroIndexByName then
        local ok, idx = pcall(GetMacroIndexByName, name)
        made = ok and (tonumber(idx) or 0) > 0
    end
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
    if #(plan.gone or {}) > 0 then out[#out + 1] = "  deleted by you, left alone (/flow clicks macros brings them back): " .. names(plan.gone, "name") end
    return out
end

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "group", topic = "party", label = "Keep click-cast macros up to date",
        note = "(an \"F <spell>\" macro for each heal, cure and buff)",
        tip = "Out of a fight, Flow makes and keeps one character macro for each of your heals, cures, buffs for others and "
            .. "resurrection (\"F Thorns\"), casting it by name on whoever your mouse is over, so it always casts your best rank. "
            .. "Drag each onto its click in the game's Key Bindings > Click Casting, once. One you delete stays deleted.",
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
    for _, line in ipairs(CC.Report(CC.Read(), spellName, modText, rankOf, bestOf)) do print("  " .. line) end
    local okP, plan = pcall(CC.Sync, { dry = true })
    for _, line in ipairs(CC.MacroLines(okP and plan or CC.last, CC.Auto(),
        C_ClickBindings and C_ClickBindings.SetProfileByInfo ~= nil)) do print("  " .. line) end
    print("  Click bindings cast a lower rank? Bind Flow's \"F ...\" macros there instead (/flow clicks macros makes them now).")
end

-- What's under the mouse right now, the frame that would get the click
-- first (a hand-made /fstack whose answer goes into the diagnostics). Hover
-- the thing that ignores your clicks, then type /flow under.
function CC.Under()
    local frames = {}
    if GetMouseFoci then
        local ok, foci = pcall(GetMouseFoci)
        if ok and type(foci) == "table" then for _, f in ipairs(foci) do frames[#frames + 1] = f end end
    elseif GetMouseFocus then
        local ok, f = pcall(GetMouseFocus)
        if ok and f then frames[1] = f end
    end
    local out = {}
    for _, f in ipairs(frames) do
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
    "/flow clicks: what each mouse button does on a party or player frame (the game's Click Bindings), and whether a plain click still targets.",
    "/flow clicks macros: make your click-cast macros now (\"F Thorns\": one per heal, cure, buff for others and resurrection, cast by name so always your best rank), and bring back any you deleted. Flow keeps them up to date by itself out of a fight (Flow Settings, In a group: Keep click-cast macros up to date); drag each onto its click in Key Bindings > Click Casting, once.",
    "/flow under: what is under the mouse right now (hover a frame that ignores your clicks first).",
} })
