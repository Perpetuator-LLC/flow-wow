-------------------------------------------------------------------------------
-- Flow - ClickOpen.lua
-- One click of yours on something of Flow's opens the game's own Click Casting window (26.53.144).
--
-- "I'd like the flow click casting to open the wow click casting setup, that is where my macros etc are."
--
-- The window's Save hands its list to C_ClickBindings.SetProfileByInfo, which the game keeps from add-ons. Opened by a call of
-- Flow's, that list would carry Flow's mark and the Save be refused. So Flow never calls it. What the game's own source
-- (1.60.1, its interface code) shows instead:
--   * the window is opened by two things only: typing /clickcasting, and a button on Options, Key Bindings. No key does it.
--   * add-ons may open Options at a page (Settings.OpenToCategory, a documented call; Flow Settings uses it): the game itself
--     then builds that page's rows, in the same moment.
--   * a secure button passes your press on to another button (type "click"), as Flow's "Show on map" does (Nav/MapOpen.lua).
-- So: a secure button of Flow's lies over Flow's tab while the mouse is on it. You press; Options opens at Key Bindings, the
-- press goes on to the game's own "Click Casting" button there, and that closes Options and opens the window. One press.
--
-- Before the press is passed on, Flow looks whether anything on that way carries an add-on's mark (G.Marked). One that does:
-- the press stops there, and Flow says to type /clickcasting. What the window itself carries once it's open is looked at too
-- (ClickCheck.lua CC.NoteWindow), and said beside it before you change anything.
-- In a fight the game lets no add-on open Options: the button isn't there, and Flow's panel says why.
-------------------------------------------------------------------------------

local _, ns = ...
local O = {}
ns.clickOpen = O

-------------------------------------------------------------------------------
-- The game's side (one table, so a self-test hands in its own)
-------------------------------------------------------------------------------

local G = {}
O.G = G
function G.Fight() return ns.clickCheck.InCombat() end
function G.Shown() return ns.clickCasting.WindowOpen() end
function G.Close() return _G.ClickBindingFrame and _G.ClickBindingFrame.CloseButton or nil end
-- Is there a way at all on this client: the page, and the game's row for the button on it.
function G.Can()
    local S = _G.Settings
    return type(S) == "table" and S.OpenToCategory and S.KEYBINDINGS_CATEGORY_ID and type(S.ClickCastInitializer) == "table"
        and type(S.ClickCastInitializer.data) == "table" and _G.SettingsPanel and issecurevariable and true or false
end
function G.Page() return ns.settings.GameOpen(_G.Settings.KEYBINDINGS_CATEGORY_ID) end
-- The row on that page with the game's "Click Casting" button, when it's drawn and can be pressed.
function G.Row()
    local ok, found = pcall(function()
        local want = _G.Settings.ClickCastInitializer.data
        local list = _G.SettingsPanel.Container.SettingsList.ScrollBox.ScrollTarget
        for _, r in ipairs({ list:GetChildren() }) do
            local d = r.data
            if type(d) == "table" and (d == want or (d.buttonClick ~= nil and d.buttonClick == want.buttonClick))
                and r.Button and r.Button:IsVisible() and r.Button:IsEnabled() then return r end
        end
    end)
    return ok and found or nil
end
-- The first thing on the way that an add-on has marked: what, whose mark (nil: none). row: G.Row's, once it's there. The game sets the
-- row's `data` just before the button's click and its `tooltipFunc` right after: both clean means the click was set by the game.
function G.Marked(row)
    local S, P, W = _G.Settings, _G.SettingsPanel, _G.ClickBindingFrame
    local look = { { _G, "ToggleClickBindingFrame" }, { _G, "SettingsPanel" }, { P, "Close" }, { P, "modified" }, { S, "ClickCastInitializer" },
        { S.ClickCastInitializer, "data" }, { S.ClickCastInitializer.data, "buttonClick" } }
    if type(W) == "table" then look[#look + 1] = { W, "Refresh" } end
    if row then
        look[#look + 1] = { row, "data" }
        look[#look + 1] = { row, "Button" }
        look[#look + 1] = { row.Button, "tooltipFunc" }
    end
    for _, e in ipairs(look) do
        local ok, clean, by = pcall(issecurevariable, e[1], e[2])
        if ok and not clean then return e[2], tostring(by or "an add-on") end
    end
end

-------------------------------------------------------------------------------
-- What a press does
-------------------------------------------------------------------------------

-- Where this press goes: a button of the game's (nil: nowhere), and how: "close" (the window is open: its own X, which asks about
-- changes you haven't saved), "open", or why not: "fight", "marked" (its second word: by whom), "none" (no such way on this
-- client), "row" (the page is open, the button isn't there to press). It opens the page on the way.
function O.Aim(g)
    g = g or G
    if g.Fight() then return nil, "fight" end
    if g.Shown() then return g.Close(), "close" end
    if O.marked then return nil, "marked", O.marked.by end
    if not g.Can() then return nil, "none" end
    local what, by = g.Marked()
    if not by then
        if not g.Page() then return nil, "none" end
        local row = g.Row()
        if not row then return nil, "row" end
        what, by = g.Marked(row)
        if not by then return row.Button, "open" end
    end
    O.marked = { what = what, by = by }   -- (a mark stays until a reload)
    return nil, "marked", by
end

-- Can a press open it now? -> true, or false and why (as O.Aim's).
function O.Ready(g)
    g = g or G
    if g.Fight() then return false, "fight" end
    if O.marked then return false, "marked", O.marked.by end
    if not g.Can() then return false, "none" end
    return true
end

-- Pure: the way there by hand. cmd: its typed command, when this client has one.
function O.ByHand(cmd)
    if type(cmd) == "string" and cmd:find("^/") then return "type " .. cmd end
    return "Escape, Options, Key Bindings, Click Casting"
end
-- Pure: why Flow didn't open it, and what to do instead. how, by: O.Aim's.
function O.WhyNot(how, by, cmd)
    if how == "fight" then return "The game lets no add-on open this in a fight. After it, Flow can." end
    if how == "row" then return "Press the game's \"Click Casting\" button on this page." end
    if how == "marked" then
        return "To open Click Casting, " .. O.ByHand(cmd) .. ". Flow doesn't: " .. tostring(by) .. " has touched the game's way to it, and the Save there could be refused."
    end
    return "To open Click Casting: " .. O.ByHand(cmd) .. "."
end

-- How the window that's open now was opened: a press passed on a moment ago, or your own hand.
O.FRESH = 3   -- seconds
function O.WayNow(now)
    local p = O.passed
    if p and (now or GetTime()) - p.at <= O.FRESH then return p.from end
    return "by hand"
end

-------------------------------------------------------------------------------
-- The secure button over Flow's own
-------------------------------------------------------------------------------

local over
local hooked = setmetatable({}, { __mode = "k" })
-- (The press itself closes what the link is on, the spellbook most often: that mustn't take the button away under it.)
local function inPress() return over ~= nil and over.pressAt == GetTime() end

function O.Disarm()
    if not (over and over:IsShown()) or inPress() or G.Fight() then return end
    over:Hide()
    over.link, over.opts = nil, nil
end
function O.ArmedOn(link) return over ~= nil and over:IsShown() and over.link == link end

-- The link answers as if the mouse were on it: its own tooltip, and lit.
local function ask(link, script)
    local fn = link and link.GetScript and link:GetScript(script)
    if fn then pcall(fn, link) end
    if script == "OnEnter" and link and link.LockHighlight then link:LockHighlight()
    elseif script == "OnLeave" and link and link.UnlockHighlight then link:UnlockHighlight() end
end

-- Flow's part before the game's: where this press goes.
function O.Pre(b)
    if G.Fight() then return end
    b.pressAt = GetTime()
    b:SetAttribute("clickbutton", nil)
    local opts = b.opts or {}
    if opts.still and not opts.still() then b.how, b.by = "other", nil return end
    local target, how, by = O.Aim()
    b.how, b.by = how, by
    if target then
        if how == "open" then O.passed = { at = GetTime(), from = opts.from or "by Flow" } end
        b:SetAttribute("clickbutton", target)
    end
end
-- And after it: what came of it.
function O.Post(b)
    local link, opts, how, by = b.link, b.opts or {}, b.how, b.by
    b.pressAt, b.how, b.by = nil, nil, nil
    if not G.Fight() then b:SetAttribute("clickbutton", nil) end
    ask(link, "OnLeave")
    O.Disarm()
    if how == nil then return end
    if how == "other" then ask(link, "OnClick") return end
    O.last = { how = how, by = by, from = opts.from, at = time(), opened = G.Shown() }
    if how == "row" then ns:Print(O.WhyNot(how))
    elseif how == "open" then
        if not O.last.opened then ns:Print(O.WhyNot("none", nil, _G.SLASH_CLICKCASTING1)) end
    elseif how ~= "close" then ns.clickCasting.Open() end   -- (Flow's panel by itself, which says why)
    if opts.after then pcall(opts.after, how) end
end

local function build()
    local b = CreateFrame("Button", "FlowClickOpener", UIParent, "SecureActionButtonTemplate")
    b:SetFrameStrata("TOOLTIP")
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "click")
    b:Hide()
    b:SetScript("OnEnter", function(self) ask(self.link, "OnEnter") end)
    b:SetScript("OnLeave", function(self)
        if inPress() then return end
        ask(self.link, "OnLeave")
        O.Disarm()
    end)
    b:SetScript("PreClick", O.Pre)
    b:SetScript("PostClick", O.Post)
    return b
end
function O._Over() return over end   -- (tests)

-- The mouse came onto something of Flow's that opens it: the secure button is laid over it. link: that button or row; opts: {
--   from = how it's said in the diagnostics ("by Flow's tab"), after(how) = done after the press, still() = does a press on it still
--   mean this (a list's row may show something else by then) }
-- Where a press couldn't open it, it isn't armed: the press is the link's own, which opens Flow's panel, and that says why. -> armed
function O.Arm(link, opts)
    if G.Fight() or not (link and link.IsVisible and link:IsVisible()) then return false end
    if O.ArmedOn(link) then return true end
    if G.Shown() then
        if not (ns.clickCasting.IsOpen() and G.Close()) then return false end   -- (Flow's panel was closed: a press brings it back)
    elseif not O.Ready() then return false end
    local s = link:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local x, y, w, h = ns.mapOpen.Rect(link:GetLeft(), link:GetBottom(), link:GetWidth(), link:GetHeight(), s)
    if not x then return false end
    over = over or build()
    over:ClearAllPoints()
    over:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x, y)
    over:SetSize(w, h)
    over.link, over.opts, over.pressAt = link, opts or {}, nil
    if not hooked[link] then
        hooked[link] = true
        link:HookScript("OnHide", function(self) if O.ArmedOn(self) then O.Disarm() end end)
    end
    over:Show()
    return true
end
-- (It can't be hidden or moved once the fight is on.)
ns:On("PLAYER_REGEN_DISABLED", function()
    if over and over:IsShown() and not InCombatLockdown() then over:Hide(); over.link, over.opts = nil, nil end
end)

-- The diagnostics (in "--- clicks").
function O.Lines(g)
    local can, why, by = O.Ready(g)
    local out = { "Flow's way to the game's Click Casting: " .. (can and "its own button in Options, Key Bindings" or
        why == "marked" and string.format("not used, %s is marked by %s", tostring(O.marked.what), tostring(by)) or why == "fight" and "not in a fight" or "none on this client") }
    local l = O.last
    if l then
        out[2] = string.format("  last press, %s %s: %s", date("%H:%M:%S", l.at), tostring(l.from or "by Flow"), l.how == "open" and (l.opened and "it opened" or "passed on, but it didn't open")
            or l.how == "close" and "passed to its X" or l.how == "row" and "the page opened, its button wasn't there" or l.how == "marked" and "stopped, marked by " .. tostring(l.by) or "not passed on: " .. l.how)
    end
    return out
end
