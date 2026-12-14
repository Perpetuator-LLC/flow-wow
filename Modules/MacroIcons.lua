-------------------------------------------------------------------------------
-- Flow - MacroIcons.lua
-- A search box on the macro editor's icon window (ported from Z-Flow's
-- UI/MacroIcons.lua). Type a spell or item name (the spells you know, the
-- items in your bags); All, Spells and Items buttons filter. The matches show
-- in the window's own grid, so a click picks the icon through the normal
-- editor; an empty box shows every icon again. It never makes or edits a macro.
-- (Where this client's icon list is file paths, part of a file's name finds
-- an icon too, under All. Modern clients hand out file numbers: there, names
-- only. Flow carries no table of icon names.)
--
-- OFF unless ticked, and not checked in game yet. With it off nothing of the
-- game's is touched: no box, no hook, no frame. On, the window (the game's,
-- Blizzard_MacroUI, loaded on demand) gets a small bar of Flow's own under it
-- (above it when there's no room under), and two hooks (HookScript: shown,
-- hidden) that do nothing while the tick is off.
--
-- How the matches get into the grid (MI.Way): the grid is handed a list of
-- Flow's (its own SetSelectionsDataProvider), and handed the window's list
-- back for an empty box. Only where the grid has no such call, the icon
-- list's three calls are stood in for (rawset) and the grid asked to draw
-- again (UpdateSelections), and put back exactly as they were found. The
-- window's own Update is never called: on modern clients it also resets the
-- macro's name box and the chosen icon. Every part is looked for before it is
-- used; one that's missing is noted once (ns.problems) and nothing is done.
-- MI.Audit asks the game whether those parts still read as its own after a
-- search and notes it when not, so the first run in game says.
--
-- The names are read once a session, a slice a frame, at the first search;
-- a search waits MI.WAIT after the last key, runs a slice a frame and draws
-- once, at its end. The pattern (icon window, its data provider, a box by the
-- grid) is that of the add-on LargerMacroIconSelection, GPL-3: the pattern
-- only, no code.
-------------------------------------------------------------------------------

local _, ns = ...
local MI = {}
ns.macroIcons = MI

MI.FILTERS = { { "all", "All" }, { "spells", "Spells" }, { "items", "Items" } }
MI.SLICE = 200   -- names read, or candidates looked at, a frame
MI.WAIT = 0.2    -- seconds after the last key before a search starts
MI.MACRO_UI = "Blizzard_MacroUI"
MI.METHODS = { "GetNumIcons", "GetIconByIndex", "GetIndexOfIcon" }
MI.BAR_W, MI.BAR_H = 330, 44
local KIND_OF = { spells = "spell", items = "item" }

function MI.On() return (ns.db and ns.db.screen and ns.db.screen.macroIconSearch == true) or false end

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

-- Pure: one slice of reading the names. b: { index, todo = { { kind, key } }, pos }; look(kind, key) -> name, icon.
-- true once every one was read.
function MI.BuildStep(b, slice, look)
    local stop = math.min(#b.todo, b.pos + slice - 1)
    for i = b.pos, stop do
        local e = b.todo[i]
        local ok, name, icon = pcall(look, e[1], e[2])
        if ok then MI.AddRow(b.index, name, e[1], icon) end
    end
    b.pos = stop + 1
    return b.pos > #b.todo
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
function MI.Step(job, slice)
    if type(job) ~= "table" then return true end
    if #job.words == 0 then job.pos = job.total + 1; return true end
    local scanned = 0
    while job.pos <= job.total and scanned < slice do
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

-- Pure: has the typing paused long enough for the search to start?
function MI.Due(typedAt, now)
    if type(typedAt) ~= "number" or type(now) ~= "number" then return false end
    return now - typedAt >= MI.WAIT - 1e-6   -- (0.35.987: 10.2 - 10 is 0.1999..., so a hair of room)
end

-- Pure: how a list can be put in the grid on this client. sel: the window's icon grid; p: its icon list.
-- "selector": the grid takes a list of ours. "provider": the icon list's calls are stood in for and the
-- grid asked to draw again. nil: neither can be done safely, so nothing is.
function MI.Way(sel, p)
    if type(sel) ~= "table" or type(p) ~= "table" then return nil end
    if type(p.GetNumIcons) ~= "function" or type(p.GetIconByIndex) ~= "function" then return nil end
    if type(sel.SetSelectionsDataProvider) == "function" then return "selector" end
    if type(p.GetIndexOfIcon) == "function" and type(sel.UpdateSelections) == "function" then return "provider" end
    return nil
end

-- Pure: the bar goes under the window, or above it when its bottom edge leaves no room.
function MI.BarSide(bottom, need)
    if type(bottom) == "number" and type(need) == "number" and bottom < need then return "above" end
    return "below"
end

-- Pure: what the game said about its own parts. checks: { { what, secure } } -> nil when all are still the
-- game's own, else the words for the problem list (no names in it).
function MI.AuditText(checks)
    local bad = {}
    for _, c in ipairs(checks or {}) do
        if c[2] == false then bad[#bad + 1] = c[1] end
    end
    if #bad == 0 then return nil end
    return "with the search on, these no longer read as the game's own: " .. table.concat(bad, ", ")
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local popup, box, worker
local index, build     -- the names, read once a session (build: the reading, while it goes)
local job
local query, filter, typedAt = "", "all", 0
local listed = false   -- a list of Flow's is in the grid
local saved            -- the icon list's own three calls, while Flow's stand in for them ("provider" way)
local noted, audited = {}, {}

function MI.Filter() return filter end
function MI.Attached() return popup ~= nil end

-- Once a session each: a part that's missing, or one that stopped being the game's own.
local function note(text)
    if noted[text] then return end
    noted[text] = true
    if ns.problems and ns.problems.Note then pcall(ns.problems.Note, "macroicons", "macro icon window", text) end
end

local function provider()
    local p = popup and popup.iconDataProvider
    if type(p) == "table" then return p end
end

-- Asks the game whether the window's parts still read as its own (as the "taint:" self-tests ask).
function MI.Audit()
    if not popup or not issecurevariable then return nil end
    local checks = {}
    local function ask(what, ...)
        local ok, secure = pcall(issecurevariable, ...)
        checks[#checks + 1] = { what, (not ok) or (secure and true or false) }
    end
    ask("the icon window", "MacroPopupFrame")
    ask("its icon list", popup, "iconDataProvider")
    ask("its icon grid", popup, "IconSelector")
    local p = provider()
    if p then
        for i, m in ipairs(MI.METHODS) do ask("icon list call " .. i, p, m) end
    end
    MI.lastAudit = MI.AuditText(checks) or "ok"
    if MI.lastAudit ~= "ok" then note(MI.lastAudit) end
    return MI.lastAudit
end
local function auditOnce(when)
    if audited[when] then return end
    audited[when] = true
    pcall(MI.Audit)
end

-- Show only `list`'s icons in the grid; nil: the window's full list again. Never the window's own Update.
local function showList(list)
    if not popup then return false end
    local p, sel = provider(), popup.IconSelector
    local way = MI.Way(sel, p)
    if not way then
        listed, saved = false, nil
        if list then note("no safe way to draw the icon grid again here: the search shows nothing") end
        return false
    end
    if way == "selector" then
        local ok
        if list then
            ok = pcall(sel.SetSelectionsDataProvider, sel, function(i) return list[i] end, function() return #list end)
        else
            ok = pcall(sel.SetSelectionsDataProvider, sel, function(i) return p:GetIconByIndex(i) end, function() return p:GetNumIcons() end)
        end
        if not ok then note("the icon grid would not take a list") end
        listed = ok and list ~= nil
        return ok
    end
    if saved and saved.p ~= p then saved = nil end
    if list then
        if not saved then
            saved = { p = p }
            for _, m in ipairs(MI.METHODS) do saved[m] = rawget(p, m) end
        end
        local at = {}
        for i, icon in ipairs(list) do if at[icon] == nil then at[icon] = i end end
        rawset(p, "GetNumIcons", function() return #list end)
        rawset(p, "GetIconByIndex", function(_, i) return list[i] end)
        rawset(p, "GetIndexOfIcon", function(_, icon) return at[icon] end)
    elseif saved then
        -- As found: its own function where it had one, nothing where it came from the list's kind (then that shows again).
        for _, m in ipairs(MI.METHODS) do rawset(p, m, saved[m]) end
        saved = nil
    end
    listed = list ~= nil
    local ok = pcall(sel.UpdateSelections, sel)
    if not ok then note("the icon grid would not draw again") end
    return ok
end

local function stop()
    if worker then ns.perf.SetOnUpdate(worker, nil) end
    job = nil
end

-- The names to read: the spells you know (Compat's reader) and what's in your bags (Disposition's walk).
local function gather()
    local todo = {}
    local okS, known = pcall(ns.api.KnownSpells)
    if okS and type(known) == "table" then
        for name in pairs(known) do todo[#todo + 1] = { "spell", name } end
    end
    local D = ns.disposition
    if D and D.EachBagItem then
        pcall(D.EachBagItem, D, function(_, _, link) todo[#todo + 1] = { "item", link } end)
    end
    return todo
end
local function look(kind, key)
    local safe = ns.api.Safe
    if kind == "spell" then
        local name, icon = ns.api.SpellInfo(key)
        return safe(name) or key, safe(icon)
    end
    local name, icon
    if ns.api.ItemInfo then name = safe((ns.api.ItemInfo(key))) end
    if ns.api.ItemIcon then icon = safe((ns.api.ItemIcon(key))) end
    if type(name) ~= "string" and type(key) == "string" then name = key:match("%[(.-)%]") end
    return name, icon
end
-- The window's own icons, a slice: kept only where they are file paths. true when done.
local function fileStep(b)
    local p = provider()
    if listed or not p or type(p.GetNumIcons) ~= "function" or type(p.GetIconByIndex) ~= "function" then return true end
    local okN, n = pcall(p.GetNumIcons, p)
    if not okN or type(n) ~= "number" then return true end
    local last = math.min(n, b.fi + MI.SLICE - 1)
    for i = b.fi, last do
        local ok, icon = pcall(p.GetIconByIndex, p, i)
        if ok then MI.AddFile(b.index, icon) end
    end
    b.fi = last + 1
    -- (A first slice with no path in it: this client hands out file numbers. Nothing to read.)
    return b.fi > n or #b.index.files == 0
end

local function tick()
    if not (popup and box and MI.On() and query ~= "") then return stop() end
    if not MI.Due(typedAt, GetTime()) then return end
    if not index then
        build = build or { index = MI.NewIndex(), todo = gather(), pos = 1, fi = 1 }
        if build.pos <= #build.todo then MI.BuildStep(build, MI.SLICE, look) return end
        if not fileStep(build) then return end
        index, build = build.index, nil
        return
    end
    job = job or MI.Matcher(query, filter, index)
    if not MI.Step(job, MI.SLICE) then return end
    local out = job.out
    stop()
    showList(out)   -- once, at the end
    box.hint:SetText(MI.Hint(#out, true))
end

local function restart()
    stop()
    if not (popup and box) then return end
    if query == "" then
        box.hint:SetText("")
        if listed or saved then
            showList(nil)
            auditOnce("search")
        end
        return
    end
    typedAt = GetTime()
    box.hint:SetText(MI.Hint(0, false))
    ns.perf.SetOnUpdate(worker, tick)
end

-- The chosen filter's button looks pressed in.
function MI.PaintFilter(b)
    for _, btn in ipairs(b.buttons) do
        btn.chosen = (btn.filter == filter)
        if btn.chosen then btn:LockHighlight() else btn:UnlockHighlight() end
    end
end
-- A click on All, Spells or Items (b: the bar it's on).
function MI.SetFilter(key, b)
    if KIND_OF[key] == nil and key ~= "all" then return false end
    filter = key
    if b then MI.PaintFilter(b) end
    if b ~= nil and b == box and query ~= "" then restart() end
    return true
end
-- A key in the box.
function MI.Typed(text)
    if not MI.On() then return end
    local q = MI.Norm(text)
    if q == query then return end
    query = q
    restart()
end

-- The bar: a search box, its line of words and the three buttons, on a frame of Flow's own that hangs on
-- `parent`. nil when this client has no search box to make.
function MI.BuildBox(parent)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(MI.BAR_W, MI.BAR_H)
    holder:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 0, 0)
    holder.bg = holder:CreateTexture(nil, "BACKGROUND")
    holder.bg:SetAllPoints()
    pcall(ns.theme.PaintGround, ns.theme, holder.bg, 0.9)
    local ok, edit = pcall(CreateFrame, "EditBox", nil, holder, "SearchBoxTemplate")
    if not ok or not edit then holder:Hide() return nil end
    local b = { holder = holder, edit = edit, buttons = {} }
    edit:SetSize(140, 20)
    edit:SetPoint("TOPLEFT", holder, "TOPLEFT", 14, -4)
    edit:SetAutoFocus(false)
    b.hint = holder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.hint:SetPoint("TOPLEFT", edit, "BOTTOMLEFT", 0, -3)
    local prev = edit
    for _, f in ipairs(MI.FILTERS) do
        local btn = CreateFrame("Button", nil, holder, "UIPanelButtonTemplate")
        btn:SetSize(54, 20)
        btn:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        btn:SetText(f[2])
        btn.filter = f[1]
        btn:SetScript("OnClick", function() MI.SetFilter(f[1], b) end)
        b.buttons[#b.buttons + 1] = btn
        prev = btn
    end
    MI.PaintFilter(b)
    return b
end

-- The window came up (after its own OnShow): an empty box, and the bar where it fits.
local function opened()
    stop()
    query, listed, saved = "", false, nil
    box.edit:SetText("")
    box.hint:SetText("")
    box.holder:ClearAllPoints()
    if MI.BarSide(ns.api.Safe(popup:GetBottom()), MI.BAR_H) == "above" then
        box.holder:SetPoint("BOTTOMLEFT", popup, "TOPLEFT", 0, 0)
    else
        box.holder:SetPoint("TOPLEFT", popup, "BOTTOMLEFT", 0, 0)
    end
    if MI.Way(popup.IconSelector, provider()) then
        box.holder:Show()
    else
        note("the icon window's list or grid is not as expected here: no search box")
        box.holder:Hide()
    end
    auditOnce("attach")
end
-- The window went away: the full list again, an empty box.
local function closed()
    stop()
    if listed or saved then showList(nil) end
    query, listed = "", false
    box.edit:SetText("")
    box.hint:SetText("")
end

-- Puts the bar on the icon window. Only with the tick on; false and why otherwise.
function MI.Attach()
    if not MI.On() then return false, "off" end
    if popup then
        if popup:IsShown() then pcall(opened) end
        return true
    end
    local pf = _G.MacroPopupFrame
    if pf == nil then return false, "not loaded" end   -- (the macro window hasn't been opened yet)
    if type(pf) ~= "table" or type(pf.IconSelector) ~= "table" or type(pf.HookScript) ~= "function" then
        note("the icon window has no icon grid here: no search box")
        return false, "missing"
    end
    local b = MI.BuildBox(pf)
    if not b then
        note("this client has no search box to make: no search box")
        return false, "missing"
    end
    popup, box = pf, b
    worker = CreateFrame("Frame")
    b.edit:HookScript("OnTextChanged", function(self) MI.Typed(self:GetText()) end)
    -- (Both do nothing while the tick is off.)
    pf:HookScript("OnShow", function() if MI.On() then pcall(opened) end end)
    pf:HookScript("OnHide", function() if MI.On() then pcall(closed) end end)
    if pf:IsShown() then pcall(opened) end
    return true
end
-- The tick went off: the window's own list again, the bar away. (The two hooks stay, doing nothing.)
function MI.Detach()
    if not popup then return false end
    stop()
    if listed or saved then showList(nil) end
    query, listed = "", false
    box.edit:SetText("")
    box.hint:SetText("")
    box.holder:Hide()
    return true
end
function MI.Set(on)
    ns.db.screen = ns.db.screen or {}
    ns.db.screen.macroIconSearch = on and true or false
    if on then MI.Attach() else MI.Detach() end
end

ns:On("ADDON_LOADED", function(name) if name == MI.MACRO_UI and MI.On() then pcall(MI.Attach) end end)
ns:On("PLAYER_LOGIN", function() if MI.On() then pcall(MI.Attach) end end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "screen", topic = "general.windows", label = "Search box on the macro icon window",
        note = "(not checked in game yet)",
        tip = "Adds a search box to the icon window of the macro editor: find an icon by the name of a spell you know or an item in your bags. "
            .. "It only filters the icons shown; a click still picks through the editor. Not checked in game yet: if the icon window acts up, untick it.",
        synonyms = { "icon", "macro", "search" },
        get = function() return MI.On() end,
        set = function(on) MI.Set(on) end,
    })
end
