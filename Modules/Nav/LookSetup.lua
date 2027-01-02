-------------------------------------------------------------------------------
-- Flow - Nav/LookSetup.lua
-- The Flow Look window (26.51.11): the mob, the spell and the key, and a real macro with the key on it, set up
-- in steps that each say done or not.
--
-- "It would not target and cast automatically ... I had to go and target, and then as soon as I clicked target,
-- hitting that F12 button ... automatically then did cast ... getting the first tag on these mobs that rarely
-- spawn are very important, and so I want this thing to work flawlessly like that." (Shadowstalkers, Desolace,
-- 20 Dec.) The diagnostics told why: "shadowstalker" was typed, the mob is "Hatefury Shadowstalker", and the
-- macro's /target shadowstalker targeted nothing in 21 presses with one in view. Flow matches a part of a name;
-- the game's /target doesn't find it by that part. So:
--   * the whole name Flow sees (a nameplate, the minimap's mark, your target) goes into the macro (L.Learn,
--     L.MacroEntries), for every way Flow Look runs;
--   * the window sets up the macro the player asked for: "#showtooltip", the target by its whole name, "/cast
--     [harm,nodead] <spell>". Since 26.52.99 its lines are the key's own (L.KeyBody, LookKey.lua), written between
--     fights for what's in sight and good in a fight too: one text for every state tagged someone else's mob;
--   * the key is laid over the game's own key bindings while Flow Look looks for something, and is yours again when it
--     doesn't (26.52.103): "can I have a keybind on the action bar, and then flow look will take over when it's active, and
--     then when it's not active, it'll go back". From 26.51.11 it was written into the game's bindings, which lost what the
--     key did before; one put there is taken off again, once (L.GiveBack).
-- A macro can't tell a mob someone else tagged: Flow says so (a line and a sound) when your target is one.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end

L.MACRO_MAX = 255     -- the most characters a macro holds
L.FULL_MAX = 4        -- whole names kept for one part of a name
L.EYE_OPEN = "Interface\\Icons\\INV_Misc_Eye_01"
L.EYE_SHUT = "Interface\\Icons\\Spell_Nature_Sleep"
L.READY = "Interface\\RaidFrame\\ReadyCheck-Ready"
L.NOT_READY = "Interface\\RaidFrame\\ReadyCheck-NotReady"
L.CLICK_LINE = "/click FlowLookButton"   -- (the press is counted on Flow Look's button)

local function db() return ns.db and ns.db.look end

-------------------------------------------------------------------------------
-- Pure: the macro's lines
-------------------------------------------------------------------------------
-- A name as a macro line can hold it: no line breaks, and none of the characters that start or split a
-- macro's conditions ([ ] ;), trimmed. "" when nothing is left.
function L.CleanName(name)
    local s = tostring(name or ""):gsub("[%c%[%];]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    return s
end
-- A spell as /cast reads it: a name that ends in brackets ("Faerie Fire (Feral)") gets "()" after it, or the
-- game reads the bracket as a rank and casts nothing.
function L.MacroSpell(spell)
    local s = L.CleanName(spell)
    if s:find("%)$") then s = s .. "()" end
    return s
end
-- Pure: are two macro texts the same (the game may give back a line break more or less at the end)?
function L.SameBody(a, b)
    local function norm(s) return (tostring(s or ""):gsub("\r", ""):gsub("%s+$", "")) end
    return norm(a) == norm(b)
end
-- Pure: did Flow write this macro (its press line is in it)?
function L.IsOurs(body)
    return type(body) == "string" and body:find(L.CLICK_LINE, 1, true) ~= nil
end

-------------------------------------------------------------------------------
-- Pure: a part of a name, and the whole names seen for it
-------------------------------------------------------------------------------
-- full: { [part, lower case] = { whole names } }; part: what was typed; seen: the whole name Flow saw.
-- -> true when it's new. Never the same as the part (that one needs nothing), at most L.FULL_MAX each.
function L.LearnFull(full, part, seen)
    if type(full) ~= "table" or type(part) ~= "string" or type(seen) ~= "string" or part == "" or seen == "" then return false end
    if seen:lower() == part:lower() or not seen:lower():find(part:lower(), 1, true) then return false end
    local key = part:lower()
    local list = full[key] or {}
    for _, n in ipairs(list) do if n == seen then return false end end
    list[#list + 1] = seen
    while #list > L.FULL_MAX do table.remove(list, 1) end
    full[key] = list
    return true
end
-- The macro's mobs: names (what Flow Look watches), exact (whole names only, or which: L.Match's), fromStep (the step's mob, a
-- whole name), full (the whole names seen). -> entries { { name, whole } }, parts not seen yet { name }
function L.MacroEntries(names, exact, fromStep, full)
    local out, unseen, have = {}, {}, {}
    local function add(name, whole)
        local k = name:lower()
        if have[k] then return end
        have[k] = true
        out[#out + 1] = { name = name, whole = whole }
    end
    for _, n in ipairs(names or {}) do
        if type(n) == "string" and n ~= "" then
            local all = exact
            if type(exact) == "table" then all = exact[n:lower()] end
            if all or fromStep then add(n, true)
            else
                local seen = type(full) == "table" and full[n:lower()] or nil
                if seen and #seen > 0 then
                    for i = #seen, 1, -1 do add(seen[i], true) end   -- (the latest seen first)
                else
                    add(n, false)
                    unseen[#unseen + 1] = n
                end
            end
        end
    end
    return out, unseen
end

-------------------------------------------------------------------------------
-- Pure: the two steps, done or what to do
-------------------------------------------------------------------------------
-- want: the lines Flow would write (nil: nothing to look for); have: the macro's lines now (nil: no macro of
-- that name); perChar: it's this character's (false: the account's); combat: in a fight.
-- -> { done, text, button (nil: nothing to click) }
function L.MacroStep(want, have, perChar, combat)
    local whose = perChar == false and "the account's" or "this character's"
    if not want then return { done = false, text = "Pick a mob first." } end
    if have == nil then
        return { done = false, text = string.format("No macro named \"%s\" yet: Make it adds one (this character's).", L.MACRO), button = "Make it", disabled = combat }
    end
    if L.SameBody(have, want) then
        return { done = true, text = string.format("Macro \"%s\" (%s) has these lines.", L.MACRO, whose) }
    end
    if L.IsOurs(have) then
        return { done = false, text = string.format("Macro \"%s\" (%s) has older lines: Update sets these.", L.MACRO, whose), button = "Update", disabled = combat }
    end
    return { done = false, text = string.format("A macro named \"%s\" (%s) has other lines: Overwrite replaces them with these.", L.MACRO, whose),
        button = "Overwrite", disabled = combat }
end
-- key: the key ("" or nil: none); action: what the game's bindings have on it (GetBindingAction), under Flow's; actionWords:
-- that in words; owner: Flow's own button that has the key; host: that button's job is Flow Look's key. -> { done, text }
function L.KeyStep(key, action, actionWords, owner, host)
    if type(key) ~= "string" or key == "" then return { done = false, text = "Click the Key box, then press the key or mouse button you want." } end
    local k = L.KeyWords(key)
    if host then return { done = true, text = string.format("%s is Flow's %s, which has Flow Look's key as its job.", k, tostring(owner)) } end
    if owner then return { done = false, text = string.format("%s is Flow's %s: pick another key.", k, owner) } end
    if action == "MACRO " .. L.MACRO then return { done = true, text = string.format("%s runs the macro, always: you put it there in the game's key bindings.", k) } end
    if type(action) ~= "string" or action == "" then return { done = true, text = string.format("%s is Flow Look's while it looks for something.", k) } end
    return { done = true, text = string.format("%s is Flow Look's while it looks for something. The rest of the time: %s.", k, actionWords or action) }
end
-- Pure: what setting the key up needs. o: { body (the lines wanted, nil: nobody to look for), have (the macro's, nil: none),
-- owner (another Flow button has the key), made (the macro was just written) } -> { macro (write it), ok, why }
function L.KeyDo(o)
    if o.owner then return { why = "owner" } end
    local same = o.made or (o.have ~= nil and (o.body == nil or L.SameBody(o.have, o.body)))
    if not same and o.have ~= nil and not L.IsOurs(o.have) then return { why = "macro" } end   -- (yours, of that name: Overwrite asks)
    return { macro = not same and o.body ~= nil, ok = true }
end
-- Pure: a binding's action in words ("MACRO X" -> the macro "X"; "SPELL X" -> X).
function L.ActionWords(action, names)
    if type(action) ~= "string" or action == "" then return "nothing" end
    local m = action:match("^MACRO (.+)$")
    if m then return "the macro \"" .. m .. "\"" end
    local sp = action:match("^SPELL (.+)$")
    if sp then return sp end
    local named = type(names) == "table" and names[action] or nil
    return type(named) == "string" and named or action
end
-- A binding's action in the game's own words for it now ("TOGGLEBACKPACK" -> "Toggle Backpack").
function L.ActionNow(action)
    if type(action) ~= "string" or action == "" then return "nothing" end
    return L.ActionWords(action, { [action] = _G["BINDING_NAME_" .. action] })
end
-- Pure: say "someone else's" for a target? isMatch: it's one Flow Look looks for; tapped, dead: the game's
-- word; guid, lastGuid: this target and the last one warned about. -> true to warn (once a mob).
function L.TagWarn(isMatch, tapped, dead, guid, lastGuid)
    if not isMatch or dead or not tapped then return false end
    return guid == nil or guid ~= lastGuid
end
-- Flow Top Bar's words, the key short. v: { looking, who = { names }, key (as it's bound), tail (L.KeyTail's) } -> text (nil: not read, "n/a")
function L.BarText(v)
    if type(v) ~= "table" or type(v.looking) ~= "boolean" then return nil end
    if not v.looking then return "Off" end
    local who = v.who or {}
    local s = tostring(who[1] or "?") .. (#who > 1 and (" +" .. (#who - 1)) or "")
    if type(v.key) == "string" and v.key ~= "" then s = s .. " · " .. ns.keyNames.Short(v.key) .. (v.tail and (" " .. v.tail) or "") end
    return s
end

-------------------------------------------------------------------------------
-- The game's side: what it has now
-------------------------------------------------------------------------------
function L.SetupOn() local d = db(); return d ~= nil and d.macro == true end
-- Does this client have /targetexact? (The game's own list of its slash words; read, never changed.)
function L.HasTargetExact()
    local list = _G.SecureCmdList
    if type(list) == "table" and list.TARGET_EXACT ~= nil then return true end
    return type(_G.SLASH_TARGET_EXACT1) == "string"
end
-- A whole name seen for a part of one: kept (per character) for the macro; between fights, the macro is
-- written again with it.
function L.Learn(part, seen)
    local d = db()
    if not d or type(part) ~= "string" then return false end
    d.full = d.full or {}
    local new = L.LearnFull(d.full, part, seen)
    if new then
        ns:Log("look", "whole name for " .. part .. ": " .. tostring(seen))
        L.Ask()
    end
    return new
end
-- The spell: the one you picked, else the tag spell Flow picks now (tag).
function L.SpellFor(d, tag)
    d = d or db() or {}
    if type(d.spell) == "string" and d.spell ~= "" then return d.spell end
    return tag
end
-- The spell Flow would pick now, as the key does.
function L.AutoSpell()
    return (L.TagNow(L.watch and L.watch.unit))
end
-- The macro for what it would look for, with none in sight yet (the window's lines; the key's own follow what's in
-- sight: L.Apply). -> body, info { entries, unseen, dropped, fits, spell }
function L.SetupWant(names, exact, fromStep, tag, spellChoice)
    local d = db() or {}
    local entries, unseen = L.MacroEntries(names, exact, fromStep, d.full)
    if #entries == 0 then return nil, { entries = entries, unseen = unseen, dropped = {} } end
    local yours = type(spellChoice) == "string" and spellChoice ~= ""
    local spell = yours and spellChoice or tag
    local info = (not yours and spell) and L.TagInfo(spell, L.KnowsTag, A.StanceSpells()) or (spell and { spell = spell } or nil)
    local body, dropped, fits = L.KeyBody({ how = "look" }, entries, info, { exact = L.HasTargetExact(), show = true })
    return body, { entries = entries, unseen = unseen, dropped = dropped, fits = fits, spell = spell }
end
-- Is the macro (its lines now: have) the one the key wrote last, for these mobs and this spell? (Its lines follow what's
-- in sight, so they needn't be the window's word for word.)
function L.IsKept(have, entries, spell)
    return have ~= nil and L.macroBody ~= nil and L.macroNames == L.EntriesKey(entries) and L.macroSpell == spell
        and (L.SameBody(have, L.macroBody) or L.macroOdd == L.macroBody)
end
-- The macro named L.MACRO (or name) now. -> index (0: none), its lines (nil: none), this character's (true) or the account's
function L.MacroNow(name)
    if not GetMacroIndexByName then return 0, nil, nil end
    local okI, idx = pcall(GetMacroIndexByName, name or L.MACRO)
    idx = okI and tonumber(idx) or 0
    if idx <= 0 then return 0, nil, nil end
    local okM, _, _, body = pcall(GetMacroInfo, idx)
    local perChar = idx > (tonumber(_G.MAX_ACCOUNT_MACROS) or 120)
    return idx, okM and body or nil, perChar
end
-- What the game's key bindings have on a key (never Flow's override over it).
function L.KeyAction(key)
    if type(key) ~= "string" or key == "" or not GetBindingAction then return nil end
    local ok, a = pcall(GetBindingAction, key)
    return ok and A.Safe(a) or nil
end
-- For the press lines: "up to date" | "out of date" | "missing" (set up), or nil (not set up).
function L.MacroWord()
    if not L.SetupOn() then return nil end
    local _, have = L.MacroNow()
    if not have then return "missing" end
    local names, exact, fromStep = L.Names()
    local entries = L.MacroEntries(names, exact, fromStep, (db() or {}).full)
    if #entries == 0 then return "up to date" end
    return L.IsKept(have, entries, L.macroSpell) and "up to date" or "out of date"
end

-------------------------------------------------------------------------------
-- The two actions (out of a fight only)
-------------------------------------------------------------------------------
-- Writes the macro (L.EnsureMacro, made again even when Flow thinks it's there). -> ok, error
function L.WriteMacro(body)
    if InCombatLockdown() then return false, "in a fight" end
    if not body then return false, "nothing to look for" end
    L.macroBody = nil
    local ok = L.EnsureMacro(body)
    return ok, L.macroError
end
-- (26.52.103) A key an older version put on the macro in the game's own key bindings comes off there, once for each character:
-- it's laid over them now, and only while Flow Look looks for something. What it did before that isn't known any more: the
-- line in the chat says so. Out of a fight. -> the key given back, or nil
function L.GiveBack()
    local d = db()
    if not d or d.lent or InCombatLockdown() then return nil end
    local old = d.boundKey or (d.macro and d.key) or nil
    if type(old) == "string" and L.KeyAction(old) == "MACRO " .. L.MACRO and SetBinding then
        local ok = pcall(SetBinding, old)
        if not ok then return nil end   -- (asked again at the next login)
        if SaveBindings then pcall(SaveBindings, (GetCurrentBindingSet and GetCurrentBindingSet()) or 2) end
    else old = nil end
    d.boundKey, d.lent = nil, true
    if old then
        ns:Print("Flow Look: " .. L.KeyWords(old) .. " is its key only while it looks for something now. The rest of the time it's yours: "
            .. "put what you like on it in the game's key bindings.")
    end
    return old
end
-- (A while after login: the game's key bindings are read by then.)
ns:On("PLAYER_ENTERING_WORLD", function()
    if C_Timer and C_Timer.After then C_Timer.After(5, function() ns.AfterCombat("look:giveback", function() L.GiveBack() end) end) end
end)
-- The Flow button that has a key, in words, and whether its job is Flow Look's key.
function L.KeyOwner(key)
    local J = ns.buttons
    local b = key and J and J.KeyOwner and J.KeyOwner(key)
    if not b then return nil, false end
    return J.ButtonName(b), b == L.Host()
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local win
-- The form as typed now (not saved yet): names, exact, key, spell (nil: Flow picks).
function L.Form(f)
    f = f or win
    if not f then return nil end
    return { names = L.Parse(f.box:GetText()), exact = f.exact:GetChecked() and true or nil,
             key = f.key, spell = f.spell }
end
-- What the form would look for (26.53.304: and Auto's beside it), and the lines. -> body, info, names, fromStep
local function formWant(form)
    local spec = L.StepWatched() and L.StepNow() or nil
    local all, whole = ns.lookEye.WithAuto(form.names, form.exact)
    local names, exact, fromStep = L.Watching({ names = all, exact = whole }, spec and spec.name)
    local body, info = L.SetupWant(names, exact, fromStep, L.AutoSpell(), form.spell)
    return body, info, names, fromStep
end
-- Puts what it looks for in the box, and keeps it (f.was): what differs from it later is typed by you. Not Auto's (LookAuto.lua):
-- they'd be yours once saved. keep: the same as were put there: what you're typing stays.
function L.FillNames(f, d, keep)
    local names, exact = ns.lookEye.Box(d)
    if keep and f.was and table.concat(names, ", ") == table.concat(f.was, ", ") then return false end
    f.was = {}
    for i, n in ipairs(names) do f.was[i] = n end
    ns.ui.Put(f.box, table.concat(f.was, ", "))
    f.exact:SetChecked(exact == true)
    return true
end
-- Saves the form (what Flow Look looks for, its key and spell), and sets the button and the macro.
function L.SaveForm(f)
    local d = db()
    local form = L.Form(f)
    if not (d and form) then return end
    -- (26.52.102) The names an eye on the Flow Tracker set stay the eye's; the ones you typed or picked are yours (LookEye.lua).
    local eye = ns.lookEye
    if eye then eye.TakeNames(form.names, form.exact, (f or win).was) else d.names, d.exact = form.names, form.exact end
    (f or win).was = form.names
    d.key, d.spell = form.key, form.spell
    d.shown = true
    if #d.names > 0 then
        if eye then eye.Remember(d, { names = form.names }) else d.history = L.AddHistory(d.history, table.concat(d.names, ", ")) end
        if L._Vignettes then pcall(L._Vignettes) end
        pcall(L.ScanPlates)
    end
    L.SafeApply()
end
-- The macro's lines now (as `body` when they're the key's own for the same mobs and spell, or the game only keeps them
-- a little differently), and whose it is. info: L.SetupWant's.
local function macroFor(body, info)
    local _, have, perChar = L.MacroNow()
    if body and info and L.IsKept(have, info.entries, info.spell) then have = body end
    if have and L.macroOdd ~= nil and L.macroOdd == body then have = body end
    return have, perChar
end
local function paintStep(row, step)
    row.icon:SetTexture(step.done and L.READY or L.NOT_READY)
    row.text:SetText(step.text)
    if step.button then
        row.btn:SetText(step.button)
        row.btn:Show()
        if step.disabled then row.btn:Disable() else row.btn:Enable() end
    else
        row.btn:Hide()
    end
    row.step = step
end
-- Paints the window from the form: what the macro gets, and each step done or not.
function L.RefreshSetup(f)
    f = f or win
    if not (f and f:IsShown()) then return end
    local form = L.Form(f)
    local body, info, names, fromStep = formWant(form)
    local combat = InCombatLockdown() and true or false
    local kept = L.IsKept(select(2, L.MacroNow()), info.entries or {}, info.spell)
    local left = kept and L.macroDropped or info.dropped or {}
    -- The mob line: the whole names going into the macro, the parts not seen yet, the step's mob.
    local parts, autos, isAuto = {}, {}, {}
    for _, n in ipairs(ns.lookEye.Union(ns.lookEye.Autos())) do isAuto[n:lower()] = L.Match(n, form.names, true) == nil or nil end
    for _, e in ipairs(info.entries or {}) do
        local to = isAuto[e.name:lower()] and autos or parts
        to[#to + 1] = e.name
    end
    local mob
    if #parts + #autos == 0 then mob = ns.lookEye.AutoOn() and "Auto has nobody here now. Type a name or Pick one for more." or "Nothing to look for: type a name or Pick one."
    else
        mob = (#parts > 0 and "In the macro: " .. L.Few(parts, 6) .. (fromStep and " (your step's mob)" or "") .. (#autos > 0 and ". " or "") or "")
            .. (#autos > 0 and "Auto: " .. L.Few(autos, 4) or "")
        if #(info.unseen or {}) > 0 then
            mob = mob .. ". Not seen yet: " .. table.concat(info.unseen, ", ") .. " (a part of a name: Flow puts in the whole name once it sees one, between fights)"
        end
        -- (The key's own lines leave out others than these when one of them is in sight: L.KeyBody.)
        if #left > 0 then mob = mob .. ". Too long for one macro: left out " .. L.Few(left, 4) .. ", until one is in sight" end
    end
    f.mobNote:SetText(mob)
    f.auto:Put(ns.lookEye.AUTO_WORDS, 200, ns.lookEye.AutoOn(), { ns.lookEye.AUTO_WORDS, ns.lookEye.AUTO_TIP .. " They're never in the box above: Pick... lists them." })
    f.spellBtn:SetText(form.spell or ("Flow picks (now: " .. tostring(L.AutoSpell() or "none") .. ")"))
    local have, perChar = macroFor(body, info)
    paintStep(f.step1, L.MacroStep(body, have, perChar, combat))
    local action = L.KeyAction(form.key)
    local owner, host = L.KeyOwner(form.key)
    paintStep(f.step2, L.KeyStep(form.key, action, L.ActionNow(action), owner, host))
    f.keyBtn:SetText(form.key and ns.keyNames.Full(form.key) or "Click, then press a key")
    -- (26.53.278) What each press does, the one that only marks too, or what has that key.
    local people = #(info.entries or {}) > 0
    for _, e in ipairs(info.entries or {}) do people = people and L.IsPerson(e.name) end
    f.presses:SetText(table.concat(L.KeyLinesNow({ key = form.key }, people), "\n"))
    f.want = body
    f.lines:SetText(body and body:gsub("\n", "  |  ") or "")
    if combat then f.combat:SetText("In a fight: the game lets Flow change a macro or a key only after it.") else f.combat:SetText("") end
    return names
end
-- The menu of mobs to pick from: your step's, your target, the whole names seen, the ones looked for before.
function L.MobRows(f)
    f = f or win
    local rows = { { title = true, text = "Look for" } }
    local function pick(name, whole)
        return function()
            f.box:SetText(name)
            f.exact:SetChecked(whole and true or false)
            L.RefreshSetup(f)
        end
    end
    local spec = L.StepNow and L.StepNow() or nil
    if spec and spec.name then rows[#rows + 1] = { text = "Your step's: " .. spec.name, func = pick(spec.name, true) } end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    local okC, can = pcall(UnitCanAttack, "player", "target")
    if tname and okC and A.Safe(can) then rows[#rows + 1] = { text = "Your target: " .. tname, func = pick(tname, true) } end
    local d = db() or {}
    local shown = 0
    for _, list in pairs(d.full or {}) do
        for _, n in ipairs(list) do
            if shown < 8 then shown = shown + 1; rows[#rows + 1] = { text = "Seen: " .. n, func = pick(n, true) } end
        end
    end
    local hist = d.history or {}
    for i = #hist, math.max(1, #hist - 4), -1 do rows[#rows + 1] = { text = "Before: " .. hist[i], func = pick(hist[i], false) } end
    if #rows == 1 then rows[#rows + 1] = { text = "Nothing to pick yet: type a name", disabled = true } end
    for _, it in ipairs(ns.lookEye.ListRows(d)) do rows[#rows + 1] = it end
    return rows
end
-- The menu of spells: Flow's pick, or a tag spell you know (your pull spell among them).
function L.SpellRows(f)
    f = f or win
    local rows = { { title = true, text = "Cast" } }
    local function choose(spell) return function() f.spell = spell; L.RefreshSetup(f) end end
    rows[#rows + 1] = { text = "Flow picks (now: " .. tostring(L.AutoSpell() or "none") .. ")", checked = f.spell == nil, func = choose(nil) }
    local E = ns.rotation
    local seen = {}
    for _, s in ipairs(L.TAG or {}) do
        if E and E.Knows and E:Knows(s) and not seen[s] then
            seen[s] = true
            rows[#rows + 1] = { text = s, checked = f.spell == s, func = choose(s) }
        end
    end
    local auto = L.AutoSpell()
    if auto and not seen[auto] then rows[#rows + 1] = { text = auto, checked = f.spell == auto, func = choose(auto) } end
    if f.spell and not seen[f.spell] and f.spell ~= auto then rows[#rows + 1] = { text = f.spell, checked = true, func = choose(f.spell) } end
    return rows
end
local function say(text) ns:Print("Flow Look: " .. text) end
-- The steps' buttons.
function L.DoStep1(f)
    f = f or win
    L.SaveForm(f)
    local d = db()
    local body = formWant(L.Form(f))
    if not body then say("pick a mob first."); return false end
    if d then d.macro = true end
    local ok, err = L.WriteMacro(body)
    if ok then say("its macro \"" .. L.MACRO .. "\" (this character's) has its lines.")
    else say("couldn't make its macro (" .. tostring(err) .. ").") end
    if ok then L.PutKey(f, { made = true }) end   -- (26.52.97: its key too)
    L.SafeApply()
    L.RefreshSetup(f)
    return ok
end
-- Sets the key up, as far as L.KeyDo says; the caller lays it over the game's (L.SafeApply). opts: { made, form (no window:
-- L.SetKey) }. -> L.KeyDo's
function L.PutKey(f, opts)
    opts = opts or {}
    local form = opts.form or L.Form(f)
    if not (form and form.key) then return { why = "none" } end
    local body, info = formWant(form)
    local plan = L.KeyDo({ body = body, have = (macroFor(body, info)), owner = (L.KeyOwner(form.key)), made = opts.made })
    if not plan.ok then return plan end
    local d = db()
    if d then d.macro = true end
    L.GiveBack()
    if plan.macro then
        local err
        plan.ok, err = L.WriteMacro(body)
        if not plan.ok then say("couldn't make its macro (" .. tostring(err) .. ").") return plan end
    end
    local action = L.KeyAction(form.key)
    say(L.KeyStep(form.key, action, L.ActionNow(action)).text)
    return plan
end
-- A key pressed in the Key box: kept, and set up at once (in a fight: as the fight ends). nil: no key.
-- fight: the tests say it (nil: the game's word).
L.KEY_JOB = "look:key"
function L.TakeKey(f, key, fight)
    f = f or win
    f.key = key
    L.SaveForm(f)
    ns.AfterCombat(L.KEY_JOB, function()
        local d = db()
        if not d or d.key ~= key then return end
        L.GiveBack()
        if key then L.PutKey(f) else say("no key now.") end
        L.SafeApply()
        L.RefreshSetup(f)
    end, fight)
    L.RefreshSetup(f)
end
-- (26.52.100) /flow look key: as the window does it. In a fight: as the fight ends.
function L.SetKey(key, fight)
    local d = db()
    if not d then return end
    d.key = key
    if win and win:IsShown() then win.key = key end
    ns.AfterCombat(L.KEY_JOB, function()
        local dd = db()
        if not dd or dd.key ~= key then return end
        if L.SetupOn() then L.GiveBack(); L.PutKey(nil, { form = { names = dd.names or {}, exact = dd.exact, key = key, spell = dd.spell } }) end
        L.SafeApply()
        if win and win:IsShown() then L.RefreshSetup(win) end
    end, fight)
end

local function build()
    if win then return win end
    local f = CreateFrame("Frame", "FlowLookAsk", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(400, 444)
    f:SetPoint("CENTER", 0, 80)
    f:SetMovable(true); f:EnableMouse(true); f:SetClampedToScreen(true)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.05, 0.05, 0.07, 0.95)
    end
    if ns.theme and ns.theme.TitleBar then ns.theme:TitleBar(f, "Flow Look", L.EYE_OPEN)
    elseif ns.windows and ns.windows.Register then ns.windows.Register(f) end
    local function label(text, x, y, font)
        local s = f:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
        s:SetPoint("TOPLEFT", x, y)
        s:SetJustifyH("LEFT")
        s:SetText(text)
        return s
    end
    local function refresh() L.RefreshSetup(f) end
    -- The mob.
    label("Mob (a name, or part of one; commas for more):", 12, -34)
    -- (Enter is Look and Escape is Close, not the house rule: the window opens with the cursor here, to type a name
    -- and press one key.)
    local box = ns.ui.TextBox(f, { width = 280,
        onChange = function(_, _, user) if user then f.histFrom, f.histAt = nil, nil end; refresh() end,
        onEnter = function() f.lookBtn:Click() end,
        onEscape = function() f:Hide() end })
    box:SetPoint("TOPLEFT", 18, -50)
    f.box = box
    local pickBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    pickBtn:SetSize(80, 22); pickBtn:SetPoint("LEFT", box, "RIGHT", 8, 0); pickBtn:SetText("Pick...")
    pickBtn:SetScript("OnClick", function() if ns.menu and ns.menu.Open then ns.menu:Open(L.MobRows(f)) end end)
    f.pickBtn = pickBtn
    local exact = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    exact:SetSize(22, 22); exact:SetPoint("TOPLEFT", 10, -72)
    local exactText = exact:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    exactText:SetPoint("LEFT", exact, "RIGHT", 2, 0)
    exactText:SetText("Exact name only")
    exact:SetScript("OnClick", refresh)
    f.exact = exact
    -- (26.53.304) The same switch as the eye on the Flow Tracker's title bar; done at once, as the key is.
    f.auto = ns.ui.Check(f, { onClick = function() ns.lookEye.ToggleAuto(); refresh() end })
    f.auto:SetPoint("TOPLEFT", 190, -72)
    f.mobNote = label("", 14, -96, "GameFontDisableSmall")
    f.mobNote:SetWidth(372); f.mobNote:SetWordWrap(true)
    -- The spell.
    label("Spell:", 12, -134)
    local spellBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    spellBtn:SetSize(250, 22); spellBtn:SetPoint("TOPLEFT", 60, -129)
    spellBtn:SetScript("OnClick", function() if ns.menu and ns.menu.Open then ns.menu:Open(L.SpellRows(f)) end end)
    f.spellBtn = spellBtn
    -- The key (26.52.97): "I want to do a mouse button, and I don't know exactly what I need to type for that to work. Just
    -- click it, and then it's telling me press escape to cancel or click a key to bind."
    label("Key:", 12, -162)
    local keyBtn = ns.theme.PanelButton(f, "", 250, 22)
    keyBtn:SetPoint("TOPLEFT", 60, -157)
    keyBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    keyBtn:SetScript("OnClick", function(_, mb)
        if mb == "RightButton" then L.TakeKey(f, nil) else L.AskKey(f) end
    end)
    ns.TipOnHover(keyBtn, { "Flow Look's key", "Click, then press the key or mouse button you want, with Ctrl, Shift or Alt if you like. "
        .. "It's Flow Look's while it looks for something, over whatever the key does otherwise. The rest of the time it does what it always did.",
        "Right-click: no key." })
    f.keyBtn = keyBtn
    -- Over the window while it waits for the key.
    local cap = CreateFrame("Button", nil, f)
    cap:SetAllPoints(f)
    cap:SetFrameLevel(f:GetFrameLevel() + 40)
    cap.bg = cap:CreateTexture(nil, "BACKGROUND")
    cap.bg:SetAllPoints()
    cap.bg:SetColorTexture(0, 0, 0, 0.88)
    cap.text = cap:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    cap.text:SetPoint("CENTER", 0, 14); cap.text:SetWidth(360)
    cap.text:SetText("Press a key or a mouse button for Flow Look")
    cap.more = cap:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cap.more:SetPoint("TOP", cap.text, "BOTTOM", 0, -10); cap.more:SetWidth(360)
    cap.more:SetText("Escape: cancel. Hold Ctrl, Shift or Alt for those with it.\nA mouse button, or the wheel: with the mouse over this window.")
    cap:EnableMouseWheel(true)
    local function took(key)
        key = key and L.KeyFrom(key, ns.hands.Ctrl(), ns.hands.Shift(), ns.hands.Alt())
        if not key then return end
        cap:Hide()
        if key ~= "" then L.TakeKey(f, key) end   -- ("": Escape)
    end
    ns.ui.CatchKeys(cap, { whileShown = true, onKey = took })
    cap:SetScript("OnMouseDown", function(_, mb) took(L.MouseKey(mb)) end)
    cap:SetScript("OnMouseWheel", function(_, way) took(way > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN") end)
    cap:Hide()
    f.cap = cap
    -- Up and Down bring back names you looked for (0.35.748), as before.
    box:SetScript("OnKeyDown", function(self, key)
        if key ~= "UP" and key ~= "DOWN" then return end
        local d = db() or {}
        if f.histFrom == nil then f.histFrom, f.histAt = self:GetText(), nil end
        local text, at = L.History(d.history, f.histFrom, f.histAt, key == "UP" and -1 or 1)
        if text then f.histAt = at; self:SetText(text); self:SetCursorPosition(#text) end
    end)
    -- The steps.
    label("Set up (one press then targets it and casts):", 12, -192, "GameFontNormalSmall")
    local function stepRow(y, n, onClick)
        local row = {}
        row.icon = f:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(16, 16); row.icon:SetPoint("TOPLEFT", 12, y)
        local num = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        num:SetPoint("LEFT", row.icon, "RIGHT", 4, 0); num:SetText(n .. ".")
        row.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        row.text:SetPoint("TOPLEFT", 46, y - 1); row.text:SetWidth(250); row.text:SetJustifyH("LEFT"); row.text:SetWordWrap(true)
        row.btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        row.btn:SetSize(86, 22); row.btn:SetPoint("TOPRIGHT", -12, y + 3)
        row.btn:SetScript("OnClick", onClick)
        return row
    end
    f.step1 = stepRow(-212, 1, function() L.DoStep1(f) end)
    f.step2 = stepRow(-250, 2)
    f.presses = label("", 14, -286)
    f.presses:SetWidth(372); f.presses:SetWordWrap(true)
    f.lines = label("", 14, -324, "GameFontDisableSmall")
    f.lines:SetWidth(372); f.lines:SetWordWrap(true)
    f.note = label("Its macro is this character's. Its key is lent: your own again when it looks for nothing. Flow changes its lines "
        .. "between fights when the mob or the spell changes. A macro can't tell a mob someone else tagged: Flow says so "
        .. "(a line and a sound) when your target is one. With another enemy targeted and none of these in reach, the "
        .. "spell goes on your target.", 14, -356, "GameFontDisableSmall")
    f.note:SetWidth(372); f.note:SetWordWrap(true)
    f.combat = label("", 14, -420, "GameFontRedSmall")
    local ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    ok:SetSize(90, 22); ok:SetPoint("BOTTOMRIGHT", -12, 10); ok:SetText("Look")
    ok:SetScript("OnClick", function()
        L.SaveForm(f)
        local d = db() or {}
        if #(d.names or {}) > 0 then
            say("looking for " .. L.Few(d.names, 6) .. (ns.lookEye.Exact(d) and " (exact)" or "") .. (d.key and (": " .. L.KeyWords(d.key) .. " presses it") or "") .. ".")
        end
        f:Hide()
    end)
    f.lookBtn = ok
    local close = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    close:SetSize(90, 22); close:SetPoint("RIGHT", ok, "LEFT", -6, 0); close:SetText("Close")
    close:SetScript("OnClick", function() f:Hide() end)
    f.closeBtn = close
    f:SetScript("OnHide", function(self) self.histFrom, self.histAt = nil, nil; cap:Hide() end)
    f:Hide()
    win = f
    return f
end
-- Waits for the key (the cursor leaves the mob's box: it would type the key instead).
function L.AskKey(f)
    f = f or win
    f.box:ClearFocus()
    f.cap:Show()
end
-- Opens the Flow Look window, filled with what it looks for now. keyFirst: it waits for a key to be pressed.
function L.OpenAsk(keyFirst)
    local f = build()
    local d = db() or {}
    L.FillNames(f, d)
    f.key = (type(d.key) == "string" and d.key ~= "") and d.key or nil
    f.cap:Hide()
    f.spell = (type(d.spell) == "string" and d.spell ~= "") and d.spell or nil
    f:Show()
    L.RefreshSetup(f)
    if keyFirst then L.AskKey(f) else f.box:SetFocus() end
    return f
end
-- (26.52.93) What it looks for was set elsewhere (the Flow Tracker's eye): the open window shows it.
function L.RefillNames()
    if not (win and win:IsShown()) then return false end
    L.FillNames(win, db() or {}, true)
    L.RefreshSetup(win)
    return true
end
-- Kept in step: a macro or a binding changed, a fight began or ended.
for _, ev in ipairs({ "UPDATE_MACROS", "UPDATE_BINDINGS", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    ns:On(ev, function() if win and win:IsShown() then pcall(L.RefreshSetup, win) end end)
end

-------------------------------------------------------------------------------
-- Someone else's: said when your target is one Flow Look looks for and another player tagged it
-------------------------------------------------------------------------------
L.lastWarnGuid = nil
function L.CheckTagged()
    local names, exact = L.Names()
    if #names == 0 then return false end
    local okN, tname = pcall(UnitName, "target")
    tname = okN and A.Safe(tname) or nil
    local okT, tapped = pcall(UnitIsTapDenied, "target")
    local okD, dead = pcall(UnitIsDead, "target")
    local okG, guid = pcall(UnitGUID, "target")
    guid = okG and A.Safe(guid) or nil
    if not L.TagWarn(L.Match(tname, names, exact) ~= nil, okT and A.Safe(tapped) == true, okD and A.Safe(dead) == true, guid, L.lastWarnGuid) then return false end
    L.lastWarnGuid = guid
    L.seen.taggedTargets = (L.seen.taggedTargets or 0) + 1
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_FAILED) or 847)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, "Flow Look: this " .. tostring(tname) .. " is someone else's (already tagged).", 1, 0.3, 0.3) end
    return true
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(L.CheckTagged) end)
ns:On("UNIT_FLAGS", function(unit) if unit == "target" then pcall(L.CheckTagged) end end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
-- Pure: whose the key is now, for the diagnostics.
function L.KeyHow(looking, rests)
    return not looking and "yours (nothing to look for)" or rests and "yours (set before you came in here, none in sight)" or "Flow Look's"
end
function L.SetupLines()
    local d = db() or {}
    local _, have, perChar = L.MacroNow()
    local key = d.key
    local out = { string.format("  set up in the Flow Look window: %s; its macro: %s%s; spell %s; key %s: %s; under it in the game's bindings: %s",
        L.SetupOn() and "yes" or "no", have and "there" or "none", have and (perChar and " (this character's)" or " (the account's)") or "",
        tostring(d.spell or "Flow picks"), tostring(key or "none"), L.KeyHow(#(L.Names()) > 0, L.keyRests), L.ActionNow(L.KeyAction(key))) }
    out[#out + 1] = string.format("  what it looks for was set: %s; you are: %s; an older version's key given back: %s; the button with \"Out in the world\": %s",
        d.begun == nil and "-" or (d.begun == "" and "outside" or "in instance " .. d.begun), L.Place() == "" and "outside" or "in instance " .. L.Place(), d.lent and "looked at" or "not yet", L.WorldWords())
    out[#out + 1] = string.format("  /targetexact on this client: %s; the macro now: %s; someone else's targets warned about: %d%s",
        L.HasTargetExact() and "yes" or "no", tostring(L.MacroWord() or "not set up"), L.seen.taggedTargets or 0,
        (L.macroBack and ("; the game kept its lines as: " .. L.macroBack:gsub("\n", " | ")) or ""))
    local parts = {}
    for k, list in pairs(d.full or {}) do parts[#parts + 1] = k .. " = " .. table.concat(list, " / ") end
    table.sort(parts)
    out[#out + 1] = "  whole names seen for a part typed: " .. (#parts > 0 and table.concat(parts, "; ") or "none")
    return out
end

-------------------------------------------------------------------------------
-- Flow Top Bar: Look (right-click the bar to add it)
-------------------------------------------------------------------------------
-- What the item shows. -> { looking, who = { names, whole where seen }, key, macro }
function L.BarState()
    local d = db() or {}
    local names, exact, fromStep = L.Names()
    local who = {}
    if #names > 0 then
        local entries = L.MacroEntries(names, exact, fromStep, d.full)
        for _, e in ipairs(entries) do who[#who + 1] = e.name end
    end
    return { looking = #names > 0, who = who, key = L.AnyKey(), noRoom = L.macroDropped, macro = L.MacroWord(), step = fromStep, taken = L.KeyNote(),
        tail = #names > 0 and L.KeyTail() or nil, presses = L.KeyLinesNow() }
end
ns:Register("infoBarItem", "look", { name = "Flow Look", short = "Look", icon = L.EYE_OPEN, order = 68, alias = { "flowlook" },
    timed = true,
    read = function() return L.BarState() end,
    value = function(v) return L.BarText(v) end,
    iconOf = function(v) return (type(v) == "table" and v.looking) and L.EYE_OPEN or L.EYE_SHUT end,
    detail = function(v)
        if type(v) ~= "table" or not v.looking then return "Flow Look: not looking for anything" end
        return "Flow Look: looking for " .. L.Few(v.who, 8) .. (v.step and " (your step's mob)" or "")
    end,
    extra = function(v)
        if type(v) ~= "table" then return {} end
        local out = {}
        out[#out + 1] = (type(v.key) == "string" and v.key ~= "") and ("Key: " .. ns.keyNames.Full(v.key)) or "No key yet"
        for _, l in ipairs(v.presses or {}) do out[#out + 1] = l end
        if v.taken then out[#out + 1] = v.taken end
        if v.macro then out[#out + 1] = "Its macro: " .. v.macro end
        if #(v.noRoom or {}) > 0 then out[#out + 1] = "No room in the macro now for " .. L.Few(v.noRoom, 4) .. ": it goes in once one is in sight, out of a fight." end
        return out
    end,
    click = function() L.OpenAsk() end,
    clickTip = "Click: the Flow Look window (the mob, the spell, its key and macro). Right-click: its options",
    menu = {
        function() return { text = "Set up Flow Look...", func = function() L.OpenAsk() end } end,
        function()
            local d = db() or {}
            if #(d.names or {}) == 0 then return nil end
            return { text = "Stop looking", func = function() ns.commands.look("stop") end }
        end,
        function()
            return ns.lookEye.AutoRow()
        end,
    } })
