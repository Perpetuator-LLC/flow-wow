local _, ns = ...

-- The copy window: text you can select and copy out of the game. The game's
-- chat box can't be selected, so a test failure or a web address Flow prints
-- can't be copied from there. This window opens with all of it selected and
-- the keyboard in it: Ctrl+C copies, then paste it anywhere (a web address
-- into your browser). The line under the text says how that stands.
--   /flow copy          what Flow said in chat lately (the last 300 lines)
--   /flow test          Copy and View on Flow Self-Tests, at the end of a run
--   the Copy button     on the Flow Chat window (/claude): the conversation

local C = {}
ns.copyBox = C

local MAX_LINES = 300
C.lines = {}   -- what Flow printed lately, as plain text, oldest first

-- Text without the game's colour and link codes: what you'd want to paste.
-- An item or quest link keeps its name ("[Linen Cloth]"); icons go.
function C.Plain(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    s = s:gsub("||", "|")
    return s
end

-- Web addresses in some text (http://..., https://..., www....), in order.
function C.Links(s)
    local out = {}
    for url in tostring(s or ""):gmatch("https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+") do
        out[#out + 1] = (url:gsub("[%.,;:!%?%)]+$", ""))   -- (not the full stop after it)
    end
    for url in tostring(s or ""):gmatch("%f[%w]www%.[%w%-%._~:/%?#@!%$&'%*%+,;=%%]+") do
        url = url:gsub("[%.,;:!%?%)]+$", "")
        local dup = false
        for _, u in ipairs(out) do if u:find(url, 1, true) then dup = true end end
        if not dup then out[#out + 1] = url end
    end
    return out
end

-- Keeps one line Flow printed (ns:Print sends everything here).
function C.Add(msg)
    local l = C.lines
    l[#l + 1] = date("%H:%M:%S") .. "  " .. C.Plain(msg)
    while #l > MAX_LINES do table.remove(l, 1) end
end

-- Everything Flow prints to chat is kept for /flow copy too.
local basePrint = ns.Print
function ns:Print(msg)
    pcall(C.Add, msg)
    if ns.devMode and ns.devMode.Saw then pcall(ns.devMode.Saw, msg) end   -- (0.35.1041: chat at login nobody asked for)
    return basePrint(self, msg)
end

-------------------------------------------------------------------------------
-- The line under the text (26.53.120)
-------------------------------------------------------------------------------
-- "I'm not even trusting it that it has focus, so that the Control-C would copy ... some kind of confirmation." An add-on
-- can't put text on the clipboard itself: the game keeps CopyToClipboard for its own windows, and a call from an add-on
-- would only raise its "blocked" message (Forever's own API documentation marks it restricted, the wiki "only from secure
-- code"; looked up on 31 December 2026). Nor can it read what's there. What it can do: select the text, take the keyboard
-- for it, and see Ctrl+C pressed in the box. So the line says how it stands, and "Copied" only once that was seen.
C.MOVED = 4       -- the mouse moved this far with the button down: part of the text was picked by hand
-- Keys that move the cursor: nothing is selected after one (with Shift, a part).
C.MOVES = { LEFT = true, RIGHT = true, UP = true, DOWN = true, HOME = true, END = true, PAGEUP = true, PAGEDOWN = true }
function C.KeyName() return IsMacClient and IsMacClient() and "Cmd+C" or "Ctrl+C" end

-- Pure: how many lines some text has.
function C.LineCount(text)
    text = (tostring(text or ""):gsub("\n+$", ""))
    return text == "" and 0 or select(2, text:gsub("\n", "")) + 1
end
-- Pure: the line, and its kind ("good" | "ready" | "lost" | "plain").
-- s: { sel = "all" | "part" | "link" | nil (nothing is selected), keys (the box has the keyboard), done = what was copied (as
--      sel) or nil, lines, old = why the text is out of date or nil, view (opened to read) }; key: "Ctrl+C"
function C.Say(s, key)
    if s.old then return s.old, "lost" end
    if s.done == "all" then return string.format("Copied: %d line%s", s.lines, s.lines == 1 and "" or "s"), "good" end
    if s.done == "part" then return "Copied: the part you selected", "good" end
    if s.done == "link" then return "Copied: the web address", "good" end
    if s.view then return "To copy it: click the text, then press " .. key .. ".", "plain" end
    if not s.keys then return "The keyboard has left the text. Click it, then press " .. key .. ".", "lost" end
    if s.sel == "all" then return "Selected. Press " .. key .. ".", "ready" end
    if s.sel == "part" then return "A part is selected. Press " .. key .. ".", "ready" end
    if s.sel == "link" then return "The web address is selected. Press " .. key .. ".", "ready" end
    return "Nothing is selected. Click the text, then press " .. key .. ".", "lost"
end

local box
C.testing = nil   -- (a self-test runs: the window is the tests' own, below)
local function colour(kind)
    local T = ns.theme
    if kind == "good" then return T.good elseif kind == "lost" then return T.arrow elseif kind == "ready" then return { 1, 1, 1 } end
    return T.muted
end
-- Writes the line, from how things are now.
function C.Paint()
    local s = box.state
    s.keys = box.edit:HasFocus() and true or false
    local words, kind = C.Say(s, C.KeyName())
    local c = colour(kind)
    box.hint:SetText(words)
    box.hint:SetTextColor(c[1], c[2], c[3])
end
-- What is selected now. All of it once more after all of it was copied: still copied.
local function selected(what)
    local s = box.state
    if what and not (what == "all" and s.done == "all") then s.done = nil end
    if what then s.view = nil end
    s.sel = what
    C.Paint()
end
-- All of it selected, and the keyboard in the box: a click on the text, the button, and how it opens.
function C.SelectAll()
    if not (box and box.text) then return end
    box.edit:SetFocus()
    box.edit:HighlightText()
    selected("all")
end
-- A key pressed in the box: the game copies by itself, Flow only sees it.
function C.Key(key)
    local s = box.state
    if not box.edit:HasFocus() then return end
    if ns.hands.Command() and not ns.hands.Alt() then
        if key == "C" and s.sel then s.done = s.sel; C.Paint() elseif key == "A" then selected("all") end
    elseif C.MOVES[key] then
        selected(ns.hands.Shift() and "part" or nil)
    end
end
-- The mouse in the text: a click selects it all, dragging picks a part of it.
local function mouseAt() local x, y = GetCursorPosition(); return x or 0, y or 0 end
function C.MouseDown()
    box.downX, box.downY = mouseAt()
end
function C.MouseUp(x, y)
    if not x then x, y = mouseAt() end
    local fromX, fromY = box.downX or x, box.downY or y
    box.downX, box.downY = nil, nil
    if math.abs(x - fromX) > C.MOVED or math.abs(y - fromY) > C.MOVED then selected("part") else C.SelectAll() end
end

local function build()
    local name = C.testing and "FlowCopyBoxTest" or "FlowCopyBox"
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(600, 380)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")   -- (toplevel: its title bar makes it a Flow window, 0.35.920)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Copy", "Interface\\Icons\\INV_Misc_Note_01")
    ns:MakeMovable(f, {}, true)   -- Ctrl-drag moves it (not saved: it opens in the middle)
    tinsert(UISpecialFrames, name)   -- Esc closes it
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.state = { lines = 0 }

    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 8))
    f.scroll:SetPoint("BOTTOMRIGHT", -32, 40)
    -- Read-only: typing puts the text back (you can still select and copy). Escape closes the window: it opens with the
    -- cursor in the text.
    f.edit = ns.ui.TextArea(f.scroll, { readOnly = true, onEscape = function() f:Hide() end,
        onFocus = function() if f == box then C.Paint() end end, onPutBack = function() selected("all") end })
    f.edit:SetScript("OnKeyDown", function(_, key) C.Key(key) end)
    f.edit:HookScript("OnMouseDown", function() C.MouseDown() end)
    f.edit:HookScript("OnMouseUp", function() C.MouseUp() end)
    f.scroll:HookScript("OnMouseDown", function() C.SelectAll() end)   -- (the empty room under a short text)

    f.all = ns.theme.PanelButton(f, "Select all", 90)
    f.all:SetPoint("BOTTOMRIGHT", -12, 9)
    f.all:SetScript("OnClick", function() C.SelectAll() end)
    ns.TipOnHover(f.all, function() return { "Select all", "Then " .. C.KeyName() .. " copies it." } end)
    -- The web addresses in the text: each click selects the next one, ready to copy.
    f.linkBtn = ns.theme.PanelButton(f, "", 170)
    f.linkBtn:SetPoint("RIGHT", f.all, "LEFT", -6, 0)
    f.linkBtn:SetScript("OnClick", function() C:NextLink() end)
    ns.TipOnHover(f.linkBtn, { "Web addresses", "Each click selects the next one in the text, to paste into your browser." })

    f.line = CreateFrame("Frame", nil, f)
    f.line:SetHeight(22)
    f.line:SetPoint("BOTTOMLEFT", 12, 9)
    f.line:EnableMouse(true)
    f.hint = f.line:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.hint:SetAllPoints()
    f.hint:SetJustifyH("LEFT")
    f.hint:SetWordWrap(false)
    ns.TipOnHover(f.line, function()
        return { "Copying", box.state.done and "Flow saw you press " .. C.KeyName() .. " with the text selected. It can't look at your clipboard."
            or "The game copies when you press " .. C.KeyName() .. " here. An add-on isn't allowed to." }
    end)
    f:Hide()
    return f
end

-- Shows `lines` (a list, or one string) under `title`, all selected and ready for Ctrl+C.
-- opts: view = true: to read (nothing selected, the keyboard left alone); about = whose text it is (C.Old).
function C:Show(title, lines, opts)
    box = box or build()
    opts = type(opts) == "table" and opts or {}   -- (a caller may pass on a second answer of what made its lines)
    local text = type(lines) == "table" and table.concat(lines, "\n") or tostring(lines or "")
    text = C.Plain(text)
    box.text, box.about = text, opts.about
    box.links, box.linkAt = C.Links(text), 0
    box.state = { lines = C.LineCount(text), view = opts.view or nil }
    box.head.text:SetText(title and ("Flow Copy: " .. title) or "Flow Copy")   -- (every view is "Flow <Name>")
    box.linkBtn:SetText(string.format("Select a web address (%d)", #box.links))
    box.linkBtn:SetShown(#box.links > 0)
    box.line:SetPoint("BOTTOMRIGHT", #box.links > 0 and box.linkBtn or box.all, "BOTTOMLEFT", -8, 0)
    box:Show()
    ns.ui.Put(box.edit, text)
    box.edit:SetCursorPosition(0)
    box.scroll:SetVerticalScroll(0)
    if opts.view then
        box.edit:HighlightText(0, 0)
        box.edit:ClearFocus()
        C.Paint()
    else
        C.SelectAll()
    end
    return box
end
-- To read: the same window with nothing selected.
function C:View(title, lines, opts)
    return self:Show(title, lines, { view = true, about = type(opts) == "table" and opts.about or nil })
end
-- What the window shows isn't the newest any more: it says so. about: whose text (Show's), words: why
function C.Old(about, words)
    if not (box and box:IsShown() and box.about == about) then return false end
    box.state.old = words
    C.Paint()
    return true
end

-- Selects the next web address in the box (after the last one picked).
function C:NextLink()
    if not (box and box.links and #box.links > 0) then return end
    box.linkAt = box.linkAt % #box.links + 1
    local s, e = box.text:find(box.links[box.linkAt], 1, true)
    if not s then return end
    box.edit:SetFocus()
    box.edit:SetCursorPosition(e)
    box.edit:HighlightText(s - 1, e)
    selected("link")
    box.linkBtn:SetText(string.format("Web address %d of %d", box.linkAt, #box.links))
end

function C:Hide() if box then box:Hide() end end
function C.Frame() return box end   -- (tests)

-- Self-tests have a window of their own: yours may be up with the last run's results as the next one starts, and a dozen tests
-- fill this one. The keyboard is yours again after each, if it was in the text.
local tests, mine = nil, {}
ns:Register("testAside", "Flow Copy", {
    take = function()
        if C.testing then return nil end   -- (a test that runs another)
        mine.box, mine.keys = box, box and box:IsShown() and box.edit:HasFocus() or false
        box, C.testing = tests, true
        return mine
    end,
    back = function(was)
        if not was then return end
        tests = box
        if tests and tests:IsShown() then tests:Hide() end
        box, C.testing = was.box, nil
        if was.keys and not box.edit:HasFocus() then
            box.edit:SetFocus()
            if box.state.sel == "all" then box.edit:HighlightText() end
        end
    end,
})

ns.commands.copy = function()
    if #C.lines == 0 then ns:Print("nothing to copy yet: Flow hasn't said anything in chat since the last /reload") return end
    C:Show(string.format("what Flow said lately (%d lines)", #C.lines), C.lines)
end
