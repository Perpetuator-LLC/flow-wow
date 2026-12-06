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
    for _, b in ipairs(bindings) do
        local press = string.format("%s%s", modText and modText(b.modifiers or 0) or "", BUTTON_NAME[CC.Button(b.button)] or tostring(b.button))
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
-- Macros for your click bindings: your best rank always (0.35.748)
-------------------------------------------------------------------------------
-- "We absolutely have to get this fixed ... I couldn't heal my teammates correctly because it kept
-- casting the lower one." A click binding keeps the rank it was given, and on Forever the game's list
-- doesn't even show Flow which spells you bound (only Target and Open menu): Flow can neither read nor
-- change them. A macro that casts a spell by its name always casts your best rank, and keeps doing so as
-- you learn new ones. So Flow makes one for each of your heals and cures (per character: "F Healing
-- Touch", on whoever your mouse is over, else your target, else you), and you put them in the game's
-- Click Bindings in place of the spells, once.
-- Pure: a macro's name (the game takes 16 letters) and its words.
function CC.MacroName(spell) return ("F " .. tostring(spell)):sub(1, 16) end
function CC.MacroBody(spell)
    return "#showtooltip " .. spell .. "\n/cast [@mouseover,help,nodead][help,nodead][@player] " .. spell
end
-- Pure: the spells to make them for: your class's heals, heals over time and cures that you know, once each.
function CC.MacroSpells(def, knows)
    local out, seen = {}, {}
    local function add(spell)
        if type(spell) == "string" and not seen[spell] and knows(spell) then seen[spell] = true; out[#out + 1] = spell end
    end
    for _, field in ipairs({ "heals", "hots" }) do
        for _, v in ipairs(type(def) == "table" and type(def[field]) == "table" and def[field] or {}) do add(type(v) == "table" and (v.spell or v[1]) or v) end
    end
    for _, d in ipairs(type(def) == "table" and type(def.dispels) == "table" and def.dispels or {}) do add(type(d) == "table" and d.spell or nil) end
    return out
end
-- Makes (or brings up to date) the macros. -> made, updated, failed (lists of names), why (or nil)
function CC.MakeMacros()
    if InCombatLockdown() then return {}, {}, {}, "after this fight" end
    if not (CreateMacro and EditMacro and GetMacroIndexByName) then return {}, {}, {}, "this client can't make macros" end
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    local made, updated, failed = {}, {}, {}
    for _, spell in ipairs(CC.MacroSpells(def, function(s) return E and E.Knows and E:Knows(s) or false end)) do
        local name, body = CC.MacroName(spell), CC.MacroBody(spell)
        local okI, idx = pcall(GetMacroIndexByName, name)
        idx = okI and tonumber(idx) or 0
        if idx > 0 then
            if pcall(EditMacro, idx, name, "INV_Misc_QuestionMark", body) then updated[#updated + 1] = name else failed[#failed + 1] = name end
        else
            local okC, newIdx = pcall(CreateMacro, name, "INV_Misc_QuestionMark", body, true)
            if okC and newIdx then made[#made + 1] = name else failed[#failed + 1] = name end
        end
    end
    return made, updated, failed, nil
end
CC.MACRO_HOW = "Open the game's Key Bindings, Click Casting, and drag each \"F ...\" macro (the macro window's character tab, /macro) "
    .. "onto the click it replaces. They cast your best rank, on whoever your mouse is over."

ns.commands.clicks = function(arg)
    if tostring(arg or ""):lower():match("^macros?$") then
        local made, updated, failed, why = CC.MakeMacros()
        if why then ns:Print("Flow: no macros made: " .. why .. ".") return end
        ns:Print(string.format("Flow: click macros: %d made, %d brought up to date%s.", #made, #updated,
            #failed > 0 and (", " .. #failed .. " couldn't be made (your character's macros full?): " .. table.concat(failed, ", ")) or ""))
        for _, n in ipairs(made) do print("  " .. n) end
        print("  " .. CC.MACRO_HOW)
        return
    end
    ns:Print("clicks on unit frames (party, player, target):")
    for _, line in ipairs(CC.Report(CC.Read(), spellName, modText, rankOf, bestOf)) do print("  " .. line) end
    print("  Click bindings cast a lower rank? /flow clicks macros makes macros that always cast your best rank.")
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
    "/flow under: what is under the mouse right now (hover a frame that ignores your clicks first).",
} })
