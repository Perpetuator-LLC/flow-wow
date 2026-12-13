-------------------------------------------------------------------------------
-- Flow - MacroIcons.lua
-- A search box on the macro editor's icon window (ported from Z-Flow's
-- UI/MacroIcons.lua). Type a spell or item name (your spellbook, the items in
-- your bags) or part of an icon's file name; All, Spells and Items buttons
-- filter. The matches show in the window's own grid, so a click picks the icon
-- through the normal editor; an empty box shows every icon again. It never
-- makes or edits a macro.
--
-- The index is built on the first search after the window opens, and both it
-- and the search run a slice a frame, so typing stays smooth. The window is
-- the game's (Blizzard_MacroUI, loaded on demand); Flow only hooks it
-- (HookScript) and adds a plain edit box and three plain buttons. The hook
-- pattern (icon window, its data provider, a box under the grid) is that of
-- the add-on LargerMacroIconSelection, GPL-3: the pattern only, no code.
-------------------------------------------------------------------------------

local _, ns = ...
local MI = {}
ns.macroIcons = MI

MI.FILTERS = { { "all", "All" }, { "spells", "Spells" }, { "items", "Items" } }
MI.SLICE = 200   -- candidates looked at a frame
MI.CAP = 50      -- new matches shown a frame
MI.MACRO_UI = "Blizzard_MacroUI"
local KIND_OF = { spells = "spell", items = "item" }

function MI.On() return not (ns.db and ns.db.screen and ns.db.screen.macroIconSearch == false) end

-- Pure: the words typed, lower case, trimmed ("" for anything not a string).
function MI.Norm(s)
    if type(s) ~= "string" then return "" end
    return (s:lower():gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Pure: an icon path's file name, lower case, no folder and no extension; nil for a file number.
function MI.FileName(icon)
    if type(icon) ~= "string" or icon == "" then return nil end
    local last = icon:match("([^/\\]+)$")
    if not last or last == "" then return nil end
    last = last:gsub("%.[^.]*$", "")
    if last == "" then return nil end
    return last:lower()
end

local function iconOk(icon) return (type(icon) == "number" and icon > 0) or (type(icon) == "string" and icon ~= "") end

-- Pure: an empty index, and adding a name or a file to it (repeats left out).
function MI.NewIndex() return { rows = {}, files = {}, seen = {}, seenFile = {} } end
function MI.AddRow(index, name, kind, icon)
    if type(index) ~= "table" or type(name) ~= "string" or name == "" then return false end
    if (kind ~= "spell" and kind ~= "item") or not iconOk(icon) then return false end
    local key = kind .. "\0" .. name .. "\0" .. tostring(icon)
    if index.seen[key] then return false end
    index.seen[key] = true
    index.rows[#index.rows + 1] = { lname = name:lower(), kind = kind, icon = icon }
    return true
end
function MI.AddFile(index, icon)
    if type(index) ~= "table" then return false end
    local file = MI.FileName(icon)
    if file == nil or index.seenFile[icon] then return false end
    index.seenFile[icon] = true
    index.files[#index.files + 1] = { file = file, icon = icon }
    return true
end

-- Pure: a search over the index. File names only under All.
function MI.Matcher(query, filter, index)
    local kind = KIND_OF[filter]
    local rows = (type(index) == "table" and index.rows) or {}
    local files = (kind == nil and type(index) == "table" and index.files) or {}
    local words = {}
    for w in MI.Norm(query):gmatch("%S+") do words[#words + 1] = w end
    return { words = words, kind = kind, rows = rows, files = files, pos = 1, total = #rows + #files, out = {}, seen = {} }
end

local function hasAll(text, words)
    if type(text) ~= "string" then return false end
    for _, w in ipairs(words) do if not text:find(w, 1, true) then return false end end
    return true
end

-- Pure: one slice of the search. true once every candidate was looked at.
function MI.Step(job, cap, slice)
    if type(job) ~= "table" then return true end
    if #job.words == 0 then job.pos = job.total + 1; return true end
    local added, scanned = 0, 0
    while job.pos <= job.total and scanned < slice and added < cap do
        local text, icon
        if job.pos <= #job.rows then
            local r = job.rows[job.pos]
            if job.kind == nil or r.kind == job.kind then text, icon = r.lname, r.icon end
        else
            local f = job.files[job.pos - #job.rows]
            text, icon = f.file, f.icon
        end
        job.pos, scanned = job.pos + 1, scanned + 1
        if icon ~= nil and not job.seen[icon] and hasAll(text, job.words) then
            job.seen[icon] = true
            job.out[#job.out + 1] = icon
            added = added + 1
        end
    end
    return job.pos > job.total
end

-- Pure: the words under the box.
function MI.Hint(n, done)
    if not done then return "Searching..." end
    if n == 0 then return "No icon matches." end
    if n == 1 then return "1 match" end
    return n .. " matches"
end

-------------------------------------------------------------------------------
-- The reads: your spellbook and your bags, as { name, icon } rows.
-------------------------------------------------------------------------------
local function spellRows()
    local out = {}
    local book, bank = C_SpellBook, Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
    if book and book.GetNumSpellBookSkillLines and bank then
        for l = 1, book.GetNumSpellBookSkillLines() do
            local line = book.GetSpellBookSkillLineInfo(l)
            if line then
                for i = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                    local item = book.GetSpellBookItemInfo(i, bank)
                    if item then out[#out + 1] = { name = item.name, icon = item.iconID } end
                end
            end
        end
    elseif GetNumSpellTabs then
        for t = 1, GetNumSpellTabs() do
            local _, _, from, n = GetSpellTabInfo(t)
            for i = from + 1, from + n do
                out[#out + 1] = { name = GetSpellBookItemName(i, "spell"), icon = GetSpellBookItemTexture(i, "spell") }
            end
        end
    end
    return out
end

local function bagRows()
    local out = {}
    local slots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local idOf = (C_Container and C_Container.GetContainerItemID) or GetContainerItemID
    if not (slots and idOf) then return out end
    local nameOf = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    local iconOf = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    for bag = 0, 4 do
        for slot = 1, slots(bag) or 0 do
            local id = idOf(bag, slot)
            if id and nameOf and iconOf then out[#out + 1] = { name = nameOf(id), icon = iconOf(id) } end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local popup, edit, hint, buttons
local saved            -- the provider's own three calls while a list is shown over it
local index, job
local query, filter = "", "all"
local worker = CreateFrame("Frame")

local function provider()
    local p = popup and popup.iconDataProvider
    if type(p) == "table" then return p end
end
local function redraw()
    if popup.Update then pcall(popup.Update, popup)
    elseif popup.IconSelector and popup.IconSelector.UpdateSelections then pcall(popup.IconSelector.UpdateSelections, popup.IconSelector) end
end

-- Show only `list`'s icons in the grid; nil: the window's full list again.
local function showList(list)
    local p = provider()
    if not p then return end
    if saved and saved.p ~= p then saved = nil end
    if list == nil then
        if saved then
            rawset(p, "GetNumIcons", saved[1]); rawset(p, "GetIconByIndex", saved[2]); rawset(p, "GetIndexOfIcon", saved[3])
            saved = nil
        end
        redraw()
        return
    end
    if not saved then saved = { p = p, rawget(p, "GetNumIcons"), rawget(p, "GetIconByIndex"), rawget(p, "GetIndexOfIcon") } end
    local shown, at = {}, {}
    for i, icon in ipairs(list) do shown[i] = icon; if at[icon] == nil then at[icon] = i end end
    rawset(p, "GetNumIcons", function() return #shown end)
    rawset(p, "GetIconByIndex", function(_, i) return shown[i] end)
    rawset(p, "GetIndexOfIcon", function(_, icon) return at[icon] end)
    redraw()
end

-- The window's full icon list (its own calls, even while a list is shown).
local function allIcons()
    local p = provider()
    if not p then return {} end
    local num = saved and saved.p == p and saved[1] or p.GetNumIcons
    local get = saved and saved.p == p and saved[2] or p.GetIconByIndex
    local out = {}
    local ok, n = pcall(num, p)
    if not ok or type(n) ~= "number" then return out end
    for i = 1, n do
        local okI, icon = pcall(get, p, i)
        if okI then out[#out + 1] = icon end
    end
    return out
end

local function stop()
    ns.perf.SetOnUpdate(worker, nil)
    job = nil
end

local function buildIndex()
    index = MI.NewIndex()
    local ok, rows = pcall(spellRows)
    for _, r in ipairs(ok and rows or {}) do MI.AddRow(index, r.name, "spell", r.icon) end
    ok, rows = pcall(bagRows)
    for _, r in ipairs(ok and rows or {}) do MI.AddRow(index, r.name, "item", r.icon) end
    for _, icon in ipairs(allIcons()) do MI.AddFile(index, icon) end
end

local function tick()
    if query == "" or not popup then return stop() end
    if not index then buildIndex() return end   -- the reads take a frame of their own
    if not job then job = MI.Matcher(query, filter, index) end
    local done = MI.Step(job, MI.CAP, MI.SLICE)
    showList(job.out)
    if done then
        hint:SetText(MI.Hint(#job.out, true))
        stop()
    end
end

local function restart()
    stop()
    if query == "" then
        hint:SetText("")
        showList(nil)
        return
    end
    hint:SetText(MI.Hint(0, false))
    ns.perf.SetOnUpdate(worker, tick)
end

local function showBox(on)
    if not edit then return end
    local how = on and "Show" or "Hide"
    edit[how](edit); hint[how](hint)
    for _, b in ipairs(buttons) do b[how](b) end
end

local function attach()
    if popup or not MacroPopupFrame or not MacroPopupFrame.IconSelector then return end
    popup = MacroPopupFrame
    edit = CreateFrame("EditBox", "FlowMacroIconSearch", popup, "SearchBoxTemplate")
    edit:SetSize(180, 20)
    edit:SetPoint("TOPLEFT", popup, "BOTTOMLEFT", 16, -2)
    edit:SetAutoFocus(false)
    edit:HookScript("OnTextChanged", function(self)
        if not MI.On() then return end
        query = MI.Norm(self:GetText())
        restart()
    end)
    hint = edit:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -2)
    buttons = {}
    local prev = edit
    for _, f in ipairs(MI.FILTERS) do
        local b = CreateFrame("Button", nil, popup, "UIPanelButtonTemplate")
        b:SetSize(60, 20)
        b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        b:SetText(f[2])
        b:SetScript("OnClick", function()
            filter = f[1]
            if query ~= "" then restart() end
        end)
        buttons[#buttons + 1] = b
        prev = b
    end
    -- Opened: read again on the next search (new spells, new bags). Closed: empty box, full list.
    popup:HookScript("OnShow", function() stop(); index = nil; showBox(MI.On()) end)
    popup:HookScript("OnHide", function()
        stop()
        index, query = nil, ""
        edit:SetText("")
        hint:SetText("")
        showList(nil)
    end)
    showBox(MI.On())
end

ns:On("ADDON_LOADED", function(name) if name == MI.MACRO_UI then attach() end end)
ns:On("PLAYER_LOGIN", function()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if loaded and loaded(MI.MACRO_UI) then attach() end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Search box on the macro icon window",
        tip = "Adds a search box to the icon window of the macro editor: find an icon by spell or item name, or by its file name. It only filters the icons shown; a click still picks through the editor.",
        synonyms = { "icon", "macro", "search" },
        get = function() return MI.On() end,
        set = function(on)
            ns.db.screen = ns.db.screen or {}
            ns.db.screen.macroIconSearch = on and true or false
            if not on then stop(); query = ""; if edit then edit:SetText("") end; if popup then showList(nil) end end
            showBox(on)
        end,
    })
end
