-- Flow core: shared namespace, saved variables, and a tiny event bus
-- that modules hook into. Add new features as files in Modules\ and list
-- them in Flow.toc.

local ADDON_NAME, ns = ...

ns.name = ADDON_NAME
ns.modules = {}
-- (0.35.771) How long loading takes, for the diagnostics' "loading" line: this is the first file run;
-- Modules/LoadEnd.lua (the last in Flow.toc) marks the end of the files, ADDON_LOADED the end of the
-- game reading the saved data, and the first PLAYER_ENTERING_WORLD the world.
-- (26.52.104: t and time, to tell how long the game itself took between two sessions: ReloadTime.lua.)
ns.loadClock = { start = debugprofilestop and debugprofilestop() or nil, t = (GetTimePreciseSec or GetTime)(), time = time() }

-------------------------------------------------------------------------------
-- Registries: the extension points. New classes, specs, fight types, metrics,
-- advisors, gear considerations and fight probes are added by registering
-- them from their own files; existing code never needs editing.
-- See docs/ARCHITECTURE.md for every kind and its shape.
-------------------------------------------------------------------------------

local registries = {}

local function registry(kind)
    local r = registries[kind]
    if not r then
        r = { list = {}, byKey = {} }
        registries[kind] = r
    end
    return r
end

-- ns:Register("advisor", "trainer", def). Keys are unique per kind.
function ns:Register(kind, key, value)
    local r = registry(kind)
    if r.byKey[key] ~= nil then
        error(string.format("Flow: %s '%s' registered twice", kind, tostring(key)), 2)
    end
    r.byKey[key] = value
    r.list[#r.list + 1] = { key = key, value = value }
    return value
end

function ns:Get(kind, key)
    return registry(kind).byKey[key]
end

-- for key, value in ns:Each("metric") do ... end  (registration order)
function ns:Each(kind)
    local list, i = registry(kind).list, 0
    return function()
        i = i + 1
        local e = list[i]
        if e then return e.key, e.value end
    end
end

local frame = CreateFrame("Frame")
local handlers = {}
-- (0.35.801) Where each handler was registered (a debugstack line), so /flow perf
-- can time each one under its file and line (Perf.lua P.Event).
local onWhere = setmetatable({}, { __mode = "k" })

-- ns:On("EVENT_NAME", function(...) end)
function ns:On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        -- pcall: not every client flavor has every event.
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(handlers[event], fn)
    if debugstack then onWhere[fn] = debugstack(2, 1, 0) end
end

local current
local function runOne(fn, ...)
    -- ({V}) Protected with the callers kept (Perf.lua P.Guard), and on Flow's problems list: an error in an
    -- event's handler was printed here and nowhere else, so the diagnostics never had it.
    local guard = ns.perf and ns.perf.Guard
    local ok, err
    if guard then ok, err = guard(fn, ...) else ok, err = pcall(fn, ...) end
    if not ok then
        ns.HandlerError(current, err)
        if ns.problems and ns.problems.Caught and not (ns.tests and ns.tests.running) then pcall(ns.problems.Caught, err) end
    end
end
frame:SetScript("OnEvent", function(_, event, ...)
    -- (0.35.772) Logging out or reloading: nothing may load more saved data now (the price history, Auction.lua).
    if event == "PLAYER_LOGOUT" then ns.loggingOut = true end
    local prev = current
    current = event
    local list, perf = handlers[event] or {}, ns.perf
    if perf and perf.deep and perf.Event and event ~= "PLAYER_LOGOUT" then
        -- (A fault in the timing itself turns the timing off, not the handlers.)
        local ok, err = pcall(perf.Event, event, list, runOne, onWhere, ...)
        if not ok then
            perf.deep = false
            ns.HandlerError("timing " .. event .. ", now off", err)
        end
    elseif event == "PLAYER_LOGOUT" and ns.reloadTime then
        ns.reloadTime.Leave(list, runOne, onWhere)   -- (26.52.104: the same, each timed)
    else
        for _, fn in ipairs(list) do runOne(fn, ...) end
    end
    current = prev
    -- After every module's own logout work: this character's data goes back
    -- to FlowCharDB before the game writes the saved variables.
    if event == "PLAYER_LOGOUT" and ns.db and ns.charDb then
        local ok, err = pcall(ns.StoreCharacterData, ns, ns.db, ns.charDb)
        if not ok then print("|cffff5555Flow error|r (saving character data): " .. tostring(err)) end
    end
    if event == "PLAYER_LOGOUT" and ns.reloadTime then pcall(ns.reloadTime.Left) end
end)
frame:RegisterEvent("PLAYER_LOGOUT")

function ns:Print(msg)
    print("|cff66ccffFlow|r: " .. tostring(msg))
end

-- (0.35.1008) Developer mode: "a lot of messages coming out in chat ... useful for me and Z while we're
-- building the mod, but not for other people. Have that off by default." One switch (Flow Settings, More;
-- /flow dev on|off, Modules/DevMode.lua): on by itself only on a developer install ("## X-Flow-Dev: 1" in
-- Flow.toc, which tools\package.ps1 takes out of releases), off on a release. The player's choice wins.
function ns.DevInstall()
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    if not meta then return false end
    local ok, v = pcall(meta, "Flow", "X-Flow-Dev")
    return ok and v == "1"
end
-- Pure: developer mode from the saved choice (nil = not chosen yet) and whether this is a developer install.
function ns.DevFrom(choice, install)
    if choice ~= nil then return choice and true or false end
    return install and true or false
end
function ns.Dev()
    local d = ns.db and ns.db.dev
    return ns.DevFrom(d and d.on, ns.DevInstall())
end
-- A chat line only for people building Flow (progress, things learned, errors the problems list keeps anyway).
function ns:Debug(msg)
    -- (0.35.1041) Also while a typed /flow command runs: then the line answers what was typed.
    if ns.Dev() or (ns.inCommand or 0) > 0 then return ns:Print(msg) end
    return false
end
-- An error in an event handler: always on Flow's problems list (runOne); in chat only in developer mode.
function ns.HandlerError(where, err)
    if not ns.Dev() then return false end
    print("|cffff5555Flow error|r (" .. tostring(where) .. "): " .. tostring(err))
    return true
end

-------------------------------------------------------------------------------
-- Per-character data. FlowDB is shared by every character on the account
-- (settings, learned trails, NPC places). Anything about one character (its
-- fights, class trainer, recipes, hidden steps...) is declared per character
-- by the module that owns it, next to its ns:OnLoad:
--   ns:PerCharacter("trainer")                 a whole section of ns.db
--   ns:PerCharacter("quests.notOffered")       one field of a section
--   ns:PerCharacter(path, { adopt = fn })      plus what to keep from before
-- It's saved in FlowCharDB (SavedVariablesPerCharacter, so the game keeps one
-- per character) and sits at its usual place in ns.db while you play, so the
-- module's code doesn't change. At logout it goes back to FlowCharDB.
--
-- Data saved before this split was shared by every character. It's parked
-- in FlowDB.legacyShared, and the first time each character logs in it takes
-- what adopt(old, ctx) returns (a copy; nil = start fresh, the default).
-- ctx = { class, level, name }. later = true: adopt runs at PLAYER_LOGIN
-- instead, as adopt(old, ctx, current), for checks that need the game ready
-- (which professions you have); returning false there means "can't tell
-- yet", and it's tried again at the next login.
--
-- (26.53.155) A section and a field inside it may both be declared, in either
-- order. The field keeps a place of its own in FlowCharDB: taken out of its
-- section before that is stored, put back after it. One still found inside its
-- stored section is the character's own, and stays. ("crafting" was stored with
-- "crafting.aim" in it, and nothing was written over it at the next load: the
-- aim chosen for a profession was gone after every /reload.)
-------------------------------------------------------------------------------

local function getPath(t, path)
    for part in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return nil end
        t = t[part]
    end
    return t
end
local function setPath(t, path, value)
    local parts = {}
    for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
    for i = 1, #parts - 1 do
        if type(t[parts[i]]) ~= "table" then
            if value == nil then return end
            t[parts[i]] = {}
        end
        t = t[parts[i]]
    end
    t[parts[#parts]] = value
end
local function deepCopy(v)
    if type(v) ~= "table" then return v end
    local c = {}
    for k, x in pairs(v) do c[k] = deepCopy(x) end
    return c
end
ns.DeepCopy = deepCopy

function ns:PerCharacter(path, def)
    return self:Register("charData", path, def or {})
end

-- What's declared, as { path, def }: a section before its fields, or its fields first (inner). And by path, as a set.
local function declared(self, inner)
    local byDepth, deepest, out, set = {}, 0, {}, {}
    for path, def in self:Each("charData") do
        set[path] = true
        local _, dots = path:gsub("%.", "")
        byDepth[dots] = byDepth[dots] or {}
        table.insert(byDepth[dots], { path, def })
        deepest = math.max(deepest, dots)
    end
    for i = 0, deepest do
        for _, x in ipairs(byDepth[inner and deepest - i or i] or {}) do out[#out + 1] = x end
    end
    return out, set
end
-- Is this a field of a section that's declared as well?
local function inDeclared(path, set)
    repeat
        path = path:match("^(.+)%.")
        if path and set[path] then return true end
    until not path
    return false
end

local function context()
    local _, class = UnitClass("player")
    return { class = class, level = UnitLevel("player"), name = UnitName("player") }
end

local function adoptOne(path, def, old, ctx, current)
    if old == nil or not def.adopt then return nil end
    local ok, keep
    if def.later then ok, keep = pcall(def.adopt, deepCopy(old), ctx, current)
    else ok, keep = pcall(def.adopt, deepCopy(old), ctx) end
    if not ok then
        print("|cffff5555Flow|r: couldn't sort old data (" .. path .. "): " .. tostring(keep))
        return nil
    end
    return keep
end

-- At load: park pre-split shared data once, let this character adopt its
-- share, then put this character's data where the modules look for it.
-- (Tables passed in, so the tests can run it on their own.)
function ns:SplitCharacterData(account, char, ctx)
    account.charSplit = account.charSplit or {}
    account.legacyShared = account.legacyShared or {}
    char.data = char.data or {}
    char.adopted = char.adopted or {}
    local legacy, store = account.legacyShared, char.data
    local paths, set = declared(self)
    local parked = {}
    for _, x in ipairs(paths) do
        local path = x[1]
        if not account.charSplit[path] then
            legacy[path] = getPath(account, path)
            account.charSplit[path] = true
            parked[#parked + 1] = path
        end
    end
    -- (Out of the shared data once all are parked: a section would take its fields with it.)
    for _, path in ipairs(parked) do setPath(account, path, nil) end
    for _, x in ipairs(paths) do
        local path, def = x[1], x[2]
        if not char.adopted[path] and not def.later then
            if store[path] == nil then store[path] = adoptOne(path, def, legacy[path], ctx) end
            char.adopted[path] = true
        end
        -- Its section, back just now, may have brought it along.
        if store[path] == nil and inDeclared(path, set) then store[path] = getPath(account, path) end
        setPath(account, path, store[path])
    end
end

-- At login: adoption that needs the game ready, merged into the live value.
function ns:AdoptLaterCharacterData(account, char, ctx)
    local legacy = account.legacyShared or {}
    local paths = declared(self)
    for _, x in ipairs(paths) do
        local path, def = x[1], x[2]
        if def.later and not char.adopted[path] then
            local keep = adoptOne(path, def, legacy[path], ctx, getPath(account, path))
            -- false = the game isn't ready to tell yet: try again next login.
            if keep ~= false then
                if keep ~= nil then
                    -- (What the character has of its own inside it stays.)
                    local own = {}
                    for _, y in ipairs(paths) do
                        if y[1]:sub(1, #path + 1) == path .. "." then own[y[1]] = getPath(account, y[1]) end
                    end
                    setPath(account, path, keep)
                    for inside, v in pairs(own) do setPath(account, inside, v) end
                end
                char.adopted[path] = true
            end
        end
    end
end

-- At logout: this character's data back to FlowCharDB, out of FlowDB.
function ns:StoreCharacterData(account, char)
    char.data = char.data or {}
    for _, x in ipairs(declared(self, true)) do
        local path = x[1]
        char.data[path] = getPath(account, path)
        setPath(account, path, nil)
    end
end
ns._getPath, ns._setPath = getPath, setPath   -- (tests)

-- ns:OnLoad(fn): run fn once saved variables (ns.db) are available.
local loaders = {}
function ns:OnLoad(fn)
    table.insert(loaders, fn)
end

ns:On("ADDON_LOADED", function(name)
    if name ~= ADDON_NAME then return end
    if ns.loadClock and debugprofilestop then ns.loadClock.saved = debugprofilestop() end   -- (0.35.771)
    ns.freshInstall = (FlowDB == nil)   -- first time with Flow (Reveal.lua: a gentle start)
    FlowDB = FlowDB or {}
    FlowCharDB = FlowCharDB or {}
    ns.db, ns.charDb = FlowDB, FlowCharDB
    local splitOk, splitErr = pcall(ns.SplitCharacterData, ns, FlowDB, FlowCharDB, context())
    if not splitOk then print("|cffff5555Flow load error|r (character data): " .. tostring(splitErr)) end
    for _, fn in ipairs(loaders) do
        local ok, err = ns.problems.Call(function() return fn(ns.db) end)
        if not ok then
            print("|cffff5555Flow load error|r: " .. tostring(err))
            pcall(ns.problems.Caught, err)
        end
    end
    if ns.loadClock and debugprofilestop then ns.loadClock.setup = debugprofilestop() end
end)

ns:On("PLAYER_LOGIN", function()
    if not (ns.db and ns.charDb) then return end
    ns:AdoptLaterCharacterData(ns.db, ns.charDb, context())
end)

-- Tooltips where WoW shows its own: the spot you set in Edit Mode or the
-- interface options (bottom right by default, or at the cursor), not beside
-- whatever you hovered. Setting: "Tooltips where WoW shows them" (on); off,
-- each one opens next to what you hover (`anchor`, e.g. "ANCHOR_RIGHT").
function ns.TipsAtGameSpot() return not (ns.db and ns.db.settings and ns.db.settings.tipsBeside) end

-- Room for the words (0.35.261). Flow's longer explanations are wrapped
-- lines, and the game wraps those to a narrow box: a column of short ragged
-- lines. A tooltip Flow opens is given a width that sentences fit in; the
-- width goes back to the game's own when it closes (it's the game's tooltip).
ns.TIP_WIDTH = 340
local widened = {}
function ns.WidenTip(tooltip)
    if not (tooltip and tooltip.SetMinimumWidth) then return false end
    if not widened[tooltip] and tooltip.HookScript then
        widened[tooltip] = true
        tooltip:HookScript("OnHide", function(self) if self.SetMinimumWidth then self:SetMinimumWidth(0) end end)
    end
    tooltip:SetMinimumWidth(ns.TIP_WIDTH)
    return true
end
-- Never wider than this (0.35.814). "The tooltip for Blueleaf Tubers shot off the screen": a
-- dungeon quest's tooltip in the Flow menu was one line across the whole screen and past both
-- edges. A tooltip is as wide as its widest line that isn't wrapped, and the menu added its
-- tipLines unwrapped, one of them the quest's whole description. Every line Flow adds now goes
-- through ns.TipLine / ns.TipLines (wrapped at ns.TIP_WIDTH), and a tooltip Flow opened that
-- still comes out wider than this is wrapped again as it shows (ns.FitTip), whoever added the line.
ns.TIP_MAX_W = 520

-- One line of a Flow tooltip, wrapped: long words break into lines at ns.TIP_WIDTH.
function ns.TipLine(tooltip, text, r, g, b)
    tooltip = tooltip or GameTooltip
    tooltip:AddLine(tostring(text or ""), r or 1, g or 1, b or 1, true)
end
-- A heading in gold, then lines under it in white, then `tip` (a sentence or two): all wrapped.
function ns.TipLines(tooltip, lines, tip)
    tooltip = tooltip or GameTooltip
    for n, line in ipairs(lines or {}) do
        if n == 1 then ns.TipLine(tooltip, line, 1, 0.82, 0.25) else ns.TipLine(tooltip, line) end
    end
    if tip then ns.TipLine(tooltip, tip) end
end

-- Pure: which side of what you hovered a tooltip `need` wide goes, when it opens beside it: the
-- side asked for when it fits, else the other side when that fits, else the roomier one.
-- left, right: the owner's edges; screenW: the screen's width (all in the screen's units).
function ns.TipSide(left, right, screenW, need, want)
    want = (want == "ANCHOR_LEFT") and "ANCHOR_LEFT" or "ANCHOR_RIGHT"
    if not (left and right and screenW) then return want end
    need = need or ns.TIP_WIDTH
    local roomR, roomL = screenW - right, left
    if (want == "ANCHOR_RIGHT" and roomR >= need) or (want == "ANCHOR_LEFT" and roomL >= need) then return want end
    if roomR >= need then return "ANCHOR_RIGHT" end
    if roomL >= need then return "ANCHOR_LEFT" end
    return roomR >= roomL and "ANCHOR_RIGHT" or "ANCHOR_LEFT"
end
local function besideSide(owner, want)
    if not (owner and owner.GetLeft and UIParent) then return want end
    local l, r = owner:GetLeft(), owner:GetRight()
    if not (l and r) then return want end
    local s = (owner:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    return ns.TipSide(l * s, r * s, UIParent:GetWidth(), ns.TIP_WIDTH + 24, want)
end

-- Pure: is a tooltip this wide too wide?
function ns.TipTooWide(width, maxW)
    return type(width) == "number" and width > (maxW or ns.TIP_MAX_W)
end
-- A tooltip's lines as { left, right, colours }: fontAt(side, i) gives the line's font string
-- (the game's, by the tooltip's name, unless a test passes its own).
function ns.TipReadLines(tooltip, fontAt)
    local name = tooltip.GetName and tooltip:GetName()
    fontAt = fontAt or function(side, i) return name and _G[name .. "Text" .. side .. i] end
    local out = {}
    for i = 1, (tooltip:NumLines() or 0) do
        local L, R = fontAt("Left", i), fontAt("Right", i)
        local line = { left = L and L:GetText() or " " }
        if L and L.GetTextColor then line.r, line.g, line.b = L:GetTextColor() end
        local rt = R and R:IsShown() and R:GetText()
        if rt and rt ~= "" then
            line.right = rt
            if R.GetTextColor then line.rr, line.rg, line.rb = R:GetTextColor() end
        end
        out[#out + 1] = line
    end
    return out
end
-- A Flow tooltip wider than ns.TIP_MAX_W: its lines again, wrapped. (Not one that shows an item, a
-- spell or a unit: those are the game's lines, with pictures and money a copy would lose.) -> true
-- when it did.
function ns.FitTip(tooltip, fontAt)
    if not (tooltip and tooltip.GetWidth and ns.TipTooWide(tooltip:GetWidth())) then return false end
    for _, get in ipairs({ "GetItem", "GetSpell", "GetUnit" }) do
        if tooltip[get] then
            -- (What the game says may be hidden from add-ons: any doubt, and it's left as it is.)
            local ok, has = pcall(function() local a, b = tooltip[get](tooltip); return (a or b) and true or false end)
            if not ok or has then return false end
        end
    end
    local lines = ns.TipReadLines(tooltip, fontAt)
    tooltip:ClearLines()
    for _, l in ipairs(lines) do
        if l.right then
            tooltip:AddDoubleLine(l.left, l.right, l.r or 1, l.g or 1, l.b or 1, l.rr or 1, l.rg or 1, l.rb or 1)
        else
            tooltip:AddLine(l.left, l.r or 1, l.g or 1, l.b or 1, true)
        end
    end
    tooltip:Show()
    return true
end

-- A tooltip Flow opened for `owner`: kept on the screen, and wrapped again if it's too wide when it
-- shows. (Every Flow tooltip goes through ns.Tip; one that calls SetOwner itself calls this after.)
local owned, fitHooked, fitting = {}, {}, false
function ns.TipOwn(tooltip, owner)
    if not tooltip then return end
    owned[tooltip] = owner
    if tooltip.IsClampedToScreen and not tooltip:IsClampedToScreen() then pcall(tooltip.SetClampedToScreen, tooltip, true) end
    if fitHooked[tooltip] or not tooltip.HookScript then return end
    fitHooked[tooltip] = true
    tooltip:HookScript("OnShow", function(self)
        if fitting or owned[self] == nil then return end
        local okO, now = pcall(self.GetOwner, self)
        if not (okO and now == owned[self]) then owned[self] = nil; return end   -- (someone else's tooltip now)
        fitting = true
        local ok, err = pcall(ns.FitTip, self)
        fitting = false
        if not ok then ns:Log("tip", "fit: " .. tostring(err)) end
    end)
    tooltip:HookScript("OnHide", function(self) owned[self] = nil end)
end

-- The unit a unit tooltip is about ("mouseover", "target", ...), or nil: one the game hides is nil.
-- 26.51.35: one for the five tooltip lines (quest marks, drops, held items, reputation, group) that
-- each had a copy.
function ns.TipUnit(tt)
    if not tt.GetUnit then return nil end
    local ok, _, unit = pcall(tt.GetUnit, tt)
    unit = ok and ns.api.Safe(unit) or nil
    return type(unit) == "string" and unit or nil
end

-- Hovering `region` shows `lines` (a list, or a function giving one) above it: the first gold, the rest white,
-- each wrapped. 26.51.38: one for Flow Buttons and its situations page, which each had a copy.
function ns.TipOnHover(region, lines)
    region:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_TOP")
        for i, l in ipairs(type(lines) == "function" and lines() or lines) do
            -- (26.53.173: { left, right }: a double line.)
            if type(l) == "table" then GameTooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1)
            else GameTooltip:AddLine(l, 1, i == 1 and 0.82 or 1, i == 1 and 0 or 1, true) end
        end
        GameTooltip:Show()
    end)
    region:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- (26.53.76) A tooltip says how things are when the mouse arrives. "If I change the selection, the tooltip doesn't
-- update ... I have to move the mouse off and back on." A list that was just filled again calls this with its rows (lists
-- of regions, or single ones): when the tooltip on screen belongs to one of them, it's written again for the one under
-- the mouse now, also when another row moved there. Each row's own OnLeave and OnEnter do it. -> the row it's for; false
-- when there's none any more (the tooltip goes); nil when the tooltip on screen isn't theirs (it's left alone).
function ns.TipAgain(...)
    local owner = GameTooltip:IsShown() and GameTooltip:GetOwner() or nil
    if not owner then return nil end
    local ours, under = false, nil
    local function look(f)
        if f == owner then ours = true end
        if (under == nil or f == owner) and f:IsVisible() and f:IsMouseOver() then under = f end
    end
    for i = 1, select("#", ...) do
        local part = select(i, ...)
        if part and part.GetObjectType then look(part)
        else for _, f in ipairs(part or {}) do look(f) end end
    end
    if not ours then return nil end
    under = under or (owner:IsVisible() and owner) or nil
    local leave = owner:GetScript("OnLeave")
    if leave then leave(owner) end
    GameTooltip:Hide()   -- (a row with nothing to say now puts no tooltip in its place)
    local enter = under and under:GetScript("OnEnter")
    if enter then enter(under) end
    return under or false
end

-- A frame that hears the mouse over it (for its tooltip) and lets every click through to what's under it. ->
-- "hover", or "all" on a client without the split (a click then stops at it, as on any icon). Called after the
-- frame's OnEnter is set: on Forever that turns its whole mouse on. 26.52.18: one for Flow Cooldowns' faces and
-- the auras of Flow Unit Frames.
function ns.HoverOnly(f)
    f:EnableMouse(true)
    if not (f.SetMouseClickEnabled and f.SetMouseMotionEnabled) then return "all" end
    f:SetMouseClickEnabled(false)
    f:SetMouseMotionEnabled(true)
    return "hover"
end

-- (26.52.75) A frame that hears the mouse over it and takes the right button alone, for its menu; the left button
-- and the others go through to what's under it. The game refuses that in a fight: then it hears the hover only, and
-- takes the right button when the fight ends. -> "right"; "later" (a fight); "all" on a client that can't pass a
-- button on (then every click stops at it, as on any icon). Called after the frame's scripts are set, as HoverOnly.
-- fight: stands in for the game's lockdown (tests).
ns.PASSED_BUTTONS = { "LeftButton", "MiddleButton", "Button4", "Button5" }
local rightLater = {}
function ns.RightOnly(f, fight)
    if not f.SetPassThroughButtons then
        f:EnableMouse(true)
        return "all"
    end
    if fight == nil then fight = InCombatLockdown() and true or false end
    if fight then
        rightLater[f] = true
        ns.HoverOnly(f)
        return "later"
    end
    rightLater[f] = nil
    f:EnableMouse(true)
    if f.SetMouseClickEnabled then f:SetMouseClickEnabled(true) end   -- (hover only until now, when a fight held it)
    f:SetPassThroughButtons(unpack(ns.PASSED_BUTTONS))
    return "right"
end
function ns.RightAfterFight()
    for f in pairs(rightLater) do pcall(ns.RightOnly, f, false) end
end
ns:On("PLAYER_REGEN_ENABLED", function() ns.RightAfterFight() end)
-- What a frame does with the mouse, as the frame itself says it (the diagnostics).
function ns.MouseWords(f)
    if not (f and f.IsMouseClickEnabled) then return "hover and clicks (this client can't split them)" end
    if not f:IsMouseClickEnabled() then return "the mouse's hover only (clicks pass through)" end
    if f.ShouldButtonPassThrough then
        local ok, left = pcall(f.ShouldButtonPassThrough, f, "LeftButton")
        local okR, right = pcall(f.ShouldButtonPassThrough, f, "RightButton")
        if ok and okR and left and not right then return "the hover and the right button (a left-click passes through)" end
    end
    return "hover AND EVERY CLICK"
end

function ns.Tip(owner, anchor, tooltip)
    tooltip = tooltip or GameTooltip
    pcall(ns.WidenTip, tooltip)
    if ns.TipsAtGameSpot() and GameTooltip_SetDefaultAnchor then
        GameTooltip_SetDefaultAnchor(tooltip, owner)
    else
        -- Beside it: on the side with room for the words (0.35.814).
        if anchor == nil or anchor == "ANCHOR_RIGHT" or anchor == "ANCHOR_LEFT" then
            local ok, side = pcall(besideSide, owner, anchor)
            if ok and side then anchor = side end
        end
        tooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    end
    -- Something on a windowed world map: just above or below the map, not over it (Nav/MapTips.lua).
    if ns.mapTips then pcall(ns.mapTips.Place, tooltip, owner) end
    pcall(ns.TipOwn, tooltip, owner)
    return tooltip
end

-- Put a Flow card (the step card, the arrow's drawer) where WoW puts its
-- tooltips. False when there's no fixed spot (tooltips at the cursor) or the
-- setting is off: the caller places it its own way.
function ns.PlaceAtTipSpot(frame, owner)
    if not (ns.TipsAtGameSpot() and GameTooltip_SetDefaultAnchor and GameTooltip) then return false end
    local ok = pcall(GameTooltip_SetDefaultAnchor, GameTooltip, owner or UIParent)
    local point, rel, relPoint, x, y
    if ok and GameTooltip:GetNumPoints() > 0 then point, rel, relPoint, x, y = GameTooltip:GetPoint(1) end
    GameTooltip:Hide()
    if not (point and rel) then return false end
    frame:ClearAllPoints()
    frame:SetPoint(point, rel, relPoint, x, y)
    return true
end

-- The key you hold to move any Flow element: Ctrl, as in Questie (0.35.138;
-- it was Shift, which now shows what Shift + your key casts). Every move
-- asks this one function, so it's one place to change.
ns.MOVE_KEY = "Ctrl"
function ns.MoveKeyDown() return ns.hands.Ctrl() end

-- (26.53.77) What's under the mouse can be a frame the game lets no add-on ask anything ("Attempt to access forbidden object
-- from code tainted by an AddOn", three times in Flow's own click watch, Windows.lua): the first thing to ask any frame Flow
-- didn't make is whether it may be asked. These three are the one way there; none of them ever errors.
local function readable(f) return not (f.IsForbidden and f:IsForbidden()) end
-- May Flow ask this frame anything? (nil: no.)
function ns.MayRead(f)
    if type(f) ~= "table" then return false end
    local ok, yes = pcall(readable, f)
    return ok and yes == true
end
-- The frame it's part of; nil at the top, and where Flow may not look.
function ns.ParentOf(f)
    if not ns.MayRead(f) or not f.GetParent then return nil end
    local ok, up = pcall(f.GetParent, f)
    return ok and up or nil
end
-- The frames under the mouse, the one on top first (the game's own answer; one of them may be unreadable).
function ns.UnderMouse()
    if GetMouseFoci then
        local ok, foci = pcall(GetMouseFoci)
        if ok and type(foci) == "table" then return foci end
    elseif GetMouseFocus then
        local ok, one = pcall(GetMouseFocus)
        if ok and one then return { one } end
    end
    return {}
end

-- (0.35.621) The mouse cursor Flow sets, always put back. "I'm right clicking, and it's actually showing
-- the like movement icon with the arrow going left, right, and up, down ... it's kind of glitchy." A
-- Flow frame set the move cursor (or the hand) when the mouse came over it and put it back when the mouse
-- left; but a frame hidden under the mouse (a move handle when Ctrl goes up) is never told the mouse
-- left, so the cursor stayed, through right-click turning too. Now: the frame that set it is kept, and
-- the cursor goes back the moment the mouse isn't over that frame (or it's hidden), whatever happened.
local cursorOwner
function ns.SetFlowCursor(owner, cursor)
    if not SetCursor then return end
    cursorOwner = ns.MayRead(owner) and owner or nil   -- (it's asked where it is ten times a second)
    pcall(SetCursor, cursor)
end
function ns.ResetFlowCursor(owner)
    if owner and cursorOwner and owner ~= cursorOwner then return end
    cursorOwner = nil
    if ResetCursor then pcall(ResetCursor) end
end
-- Pure: put the cursor back? owner: the frame that set it (nil: none); shown, over: it's on screen and
-- the mouse is over it.
function ns.CursorStale(owner, shown, over)
    return owner ~= nil and not (shown and over)
end
do
    local watch, acc = CreateFrame("Frame"), 0
    watch:SetScript("OnUpdate", function(_, dt)
        acc = acc + dt
        if acc < 0.1 or not cursorOwner then return end
        acc = 0
        local o = cursorOwner
        local shown = o.IsVisible and o:IsVisible() or false
        local over = shown and o.IsMouseOver and o:IsMouseOver() or false
        if ns.CursorStale(o, shown, over) then
            ns.ResetFlowCursor(o)
            -- (Hidden under the mouse: the case that used to leave it behind. Noted once, counted.)
            if not shown and ns.problems and ns.problems.Note then
                pcall(ns.problems.Note, "cursor", "a Flow frame", "the mouse cursor it set was left behind when it was hidden: put back")
            end
        end
    end)
end

-- ns:MakeMovable(frame, save, clickable): every Flow element moves the same
-- way: hold Ctrl and drag. Position is stored in save.point. Frames that
-- aren't clickable only take the mouse while Ctrl is held, so they never
-- block clicks in a fight.
local passive = {}

-- (26.51.43) A save table for a window that keeps its place under a name of its own (ns.db.deaths.point,
-- ns.db.prof.planPoint ...): -> a table whose .point reads and writes `where()[key]`. `where` is a
-- function (the saved table may be made later, or swapped at a reload) or a table. Ten windows passed
-- MakeMovable a proxy that could only be written to: the put-back after a screen change read nil from it,
-- so they stayed wherever the change left them.
function ns.PointIn(where, key)
    local function tbl() if type(where) == "function" then return where() end return where end
    return setmetatable({}, {
        __index = function(_, k)
            if k ~= "point" then return nil end
            local t = tbl()
            return t and t[key]
        end,
        __newindex = function(_, k, v)
            if k ~= "point" then return end
            local t = tbl()
            if t then t[key] = v end
        end,
    })
end
-- Can a save table give back the point written to it? -> true, or false and why. A table with a
-- __newindex and no __index (the old proxy) can't. Pure: the problems list is told by MakeMovable.
function ns.ReadsBack(save)
    if type(save) ~= "table" then return false, "no save table" end
    local mt = getmetatable(save)
    if mt and mt.__newindex and not mt.__index then return false, "its save table can only be written" end
    return true
end
local function noteCantPutBack(frame, why)
    if not (ns.problems and ns.problems.Note) then return end
    local name = frame and frame.GetName and frame:GetName() or "a Flow window"
    pcall(ns.problems.Note, "screen", name, "can't be put back after a screen change: " .. tostring(why))
end

function ns:MakeMovable(frame, save, clickable)
    local reads, why = ns.ReadsBack(save)
    if not reads then noteCantPutBack(frame, why) end
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        if ns.MoveKeyDown() and ns.MovableNow(self) then self:StartMoving() end   -- (26.51.47: in a fight too, but a secure frame; 0.35.608 kept every one still)
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local a, _, b, x, y = self:GetPoint()
        save.point = { a, b, x, y }
        if save.point == nil then noteCantPutBack(self, "its place was saved but reads back empty") end
        if ns.screenChange then ns.screenChange.AfterDrag(self) end   -- (0.35.547: the game keeps no copy of its own)
    end)
    -- (0.35.547: put back after login and when the screen changes: ScreenChange.lua.)
    if ns.Placed then
        ns.Placed(frame, function()
            local p = save.point
            if p then frame:ClearAllPoints(); frame:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
        end)
    end
    if not clickable then
        frame:EnableMouse(false)
        passive[#passive + 1] = frame
    end
end

do
    local watcher, heldWas = CreateFrame("Frame"), false
    watcher:SetScript("OnUpdate", function()
        local held = ns.MoveKeyDown() and not InCombatLockdown()   -- (0.35.608: nothing takes the mouse to move in a fight)
        if held == heldWas then return end
        heldWas = held
        for _, f in ipairs(passive) do f:EnableMouse(held) end
    end)
end

-- /flow api: what this game client lets addons do. Useful because Forever is
-- a new client and its restrictions aren't documented yet.
local function apiReport(arg)
    ns.db.api = ns.db.api or {}
    local a, b = (arg or ""):match("^(%S*)%s*(%S*)")
    if a == "combatlog" and (b == "on" or b == "off" or b == "auto") then
        if b == "auto" then ns.db.api.combatLog = nil else ns.db.api.combatLog = (b == "on") end
        ns:Print("combat log use set to " .. b .. ". /reload to apply.")
        return
    end
    local function has(v) return v ~= nil and "yes" or "no" end
    local Safe = ns.api and ns.api.Safe or function(v) return v end
    local function shown(v)
        if v == nil then return "nil" end
        if Safe(v) == nil then return "HIDDEN (secret)" end
        return tostring(v)
    end
    ns:Print("client check:")
    print("  build: " .. tostring((select(1, GetBuildInfo()))) .. " interface " .. tostring((select(4, GetBuildInfo()))))
    print("  secret values: " .. has(issecretvalue))
    print("  combat log function: " .. has(CombatLogGetCurrentEventInfo)
        .. ", Flow uses it: " .. tostring(ns.api and ns.api.CombatLogAllowed()))
    print("  damage meter API: " .. has(C_DamageMeter))
    -- Health is hidden from add-ons here; these say whether anything else
    -- could tell Flow how hurt you are (for the after-fight heal).
    if C_DamageMeter then
        local names = {}
        for k in pairs(C_DamageMeter) do names[#names + 1] = tostring(k) end
        table.sort(names)
        print("    damage meter functions: " .. table.concat(names, ", "))
    end
    local okBar, bar = pcall(function()
        local hb = PlayerFrame and (PlayerFrame.healthbar or (PlayerFrame.PlayerFrameContent and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain
            and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer
            and PlayerFrame.PlayerFrameContent.PlayerFrameContentMain.HealthBarsContainer.HealthBar))
        return hb and hb:GetValue()
    end)
    local okPct, pct = pcall(function() return UnitHealthPercent and UnitHealthPercent("player") end)
    print("  health bar value: " .. (okBar and shown(bar) or "error") .. ", UnitHealthPercent: " .. has(UnitHealthPercent)
        .. (UnitHealthPercent and (" = " .. (okPct and shown(pct) or "error")) or ""))
    local low = ns.api and ns.api.LowHealthWarning and ns.api.LowHealthWarning()
    print("  low-health warning: " .. (low == nil and "not readable" or tostring(low))
        .. ", stunned etc: " .. tostring(ns.api and ns.api.LossOfControl and ns.api.LossOfControl() or "no")
        .. ", auto attack on: " .. tostring(ns.api and ns.api.Swinging and ns.api.Swinging()))
    print("  C_Spell: " .. has(C_Spell) .. ", C_SpellBook: " .. has(C_SpellBook) .. ", C_Container: " .. has(C_Container)
        .. ", falling (IsFalling, for drops): " .. has(IsFalling))
    -- (26.51.46) What shape the player's map position comes in: the route's reader (Nav.lua N:PlayerPos) calls
    -- its GetXY, while the dungeon map, gathering spots, sharing and the top bar read .x and .y. Both work on a
    -- vector; a plain table would break the first. Said here so it's known, not guessed (DRY audit, bug 14).
    if ns.api and ns.api.PosShape then
        local shape = ns.api.PosShape(ns.api.PlayerMapPos and ns.api.PlayerMapPos() or nil)
        print("  player map position: " .. shape)
        if shape == "a plain table (no GetXY)" and ns.problems and ns.problems.Note then
            pcall(ns.problems.Note, "api", "player position", "the game gives the player's map position as a plain table: Nav.lua's GetXY would fail")
        end
    end
    -- Anything this client says about height (is the next step above or below
    -- you?): the names in the game's map and navigation tables that sound like it.
    do
        local found = {}
        for _, name in ipairs({ "C_Minimap", "C_Navigation", "C_SuperTrack", "C_QuestLog", "C_Map", "C_TaskQuest" }) do
            local tbl = _G[name]
            if type(tbl) == "table" then
                for k in pairs(tbl) do
                    local word = type(k) == "string" and k:lower() or ""
                    if word:find("height") or word:find("floor") or word:find("vertical") or word:find("elevat")
                        or word:find("above") or word:find("below") or word:find("navigation") or word:find("supertrack") then
                        found[#found + 1] = name .. "." .. k
                    end
                end
            end
        end
        table.sort(found)
        print("  about height or floors (names only): " .. (#found > 0 and table.concat(found, ", "):sub(1, 600) or "nothing by those names"))
    end
    -- The game's own marker in the world for a tracked spot (C_Navigation):
    -- if this client has it, where it sits on screen tells above from below
    -- (0.35.303: "can we have an elevation arrow?"). Names and what they
    -- answer now, nothing set or changed.
    do
        local nav = _G.C_Navigation
        if type(nav) ~= "table" then
            print("  world marker (C_Navigation): no")
        else
            local names = {}
            for k in pairs(nav) do if type(k) == "string" then names[#names + 1] = k end end
            table.sort(names)
            print("  world marker (C_Navigation): " .. table.concat(names, ", "):sub(1, 300))
            local okF, f = pcall(function() return nav.GetFrame and nav.GetFrame() end)
            local okD, d = pcall(function() return nav.GetDistance and nav.GetDistance() end)
            local okV, v = pcall(function() return nav.HasValidScreenPosition and nav.HasValidScreenPosition() end)
            local where = "none"
            if okF and f and f.GetCenter then
                local okC, x, y = pcall(f.GetCenter, f)
                where = okC and x and string.format("%.0f, %.0f (screen %.0f high)", x, y, UIParent:GetHeight() or 0) or "hidden from add-ons"
            end
            local tracking = _G.C_SuperTrack and C_SuperTrack.IsSuperTrackingAnything and select(2, pcall(C_SuperTrack.IsSuperTrackingAnything))
            print(string.format("    tracking anything: %s; its frame: %s at %s; distance: %s; on screen: %s",
                tostring(tracking), okF and f and "yes" or "no", where, okD and tostring(d) or "error", okV and tostring(v) or "error"))
            print("    a spot of your own can be tracked: C_Map.SetUserWaypoint " .. has(C_Map and C_Map.SetUserWaypoint)
                .. ", C_SuperTrack.SetSuperTrackedUserWaypoint " .. has(_G.C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint))
        end
    end
    print("  quest waypoints: " .. has(C_QuestLog and C_QuestLog.GetNextWaypoint)
        .. ", equipment manager: " .. has(C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs))
    print("  your health: " .. shown(UnitHealth("player")) .. ", facing: " .. shown(GetPlayerFacing and GetPlayerFacing()))
    -- Heights: does this client give addons a height (z)? Needed for up/down hints.
    local okP, y, x, z = pcall(UnitPosition, "player")
    print("  position: " .. (okP and (shown(y) .. ", " .. shown(x) .. ", height " .. shown(z)) or "not available")
        .. ", indoors: " .. tostring(IsIndoors and IsIndoors()))
    if UnitExists("target") then print("  target health: " .. shown(UnitHealth("target"))) end
    print("  /flow api combatlog on|off|auto")
end

-- /flow slash command; modules can add subcommands to ns.commands.
ns.commands = { api = apiReport }
SLASH_FLOW1 = "/flow"
SlashCmdList.FLOW = function(input)
    local cmd, rest = (input or ""):match("^(%S*)%s*(.-)$")
    cmd = cmd:lower()
    local fn = ns.commands[cmd]
    if fn then
        -- (0.35.1041) A line said while a typed command runs is an answer, not chatter (DevMode.lua counts the rest).
        ns.inCommand = (ns.inCommand or 0) + 1
        local ok, err = pcall(fn, rest)
        ns.inCommand = ns.inCommand - 1
        if not ok then error(err, 0) end
    elseif ns.commands.help then
        ns.commands.help()
    else
        ns:Print("commands:")
        for name in pairs(ns.commands) do
            print("  /flow " .. name)
        end
    end
end
