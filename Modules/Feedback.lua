-------------------------------------------------------------------------------
-- Flow - Feedback.lua
-- /flow feedback: write a problem, a suggestion or an idea; get ONE block of text to send.
--
-- Nothing is sent: an add-on can't, and Flow doesn't try. You pick what it is, type a few lines, press
-- "Make the text", and the Flow copy window opens with a block you can copy (Ctrl+C) and paste into a new
-- issue on Flow's GitHub page, or into a message to a friend.
--
-- In the block: what you typed (cut to FB.MAX_FIELD bytes), Flow's version, the game's build, your class and
-- level. Never: your character's name or realm (taken out wherever they appear, in what you typed too),
-- an email address, a file path on your computer, your account, your gold. For a problem, Flow's checks on
-- itself are added (ns.report), the same ones /flow report uses.
--
-- Adapted from Z-Flow's Feedback (the text rules); the window is Flow's own, with no client layer.
-------------------------------------------------------------------------------

local _, ns = ...
local FB = {}
ns.feedback = FB

FB.MAX_FIELD = 1500
FB.MAX_BYTES = 4000
FB.KINDS = {
    { key = "problem", label = "Something is wrong", head = "PROBLEM" },
    { key = "suggest", label = "I'd change something", head = "SUGGESTION" },
    { key = "idea",    label = "I have an idea", head = "IDEA" },
}

-------------------------------------------------------------------------------
-- Pure.
-------------------------------------------------------------------------------

-- What you typed, made safe to put in the block: no colour codes or links (a typed "|" can't change
-- anything), no email addresses, no drive paths, no control characters, cut at `max` bytes.
function FB.Clean(text, names, max)
    text = tostring(text or "")
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", "")
    text = text:gsub("|", "")
    text = text:gsub("[%w%._%%%+%-]+@[%w%-]+%.[%w%.%-]+", "(email)")
    text = text:gsub("%a:[\\/][^%s]*", "(path)")
    -- (0.35.898) and a Mac or Linux path ("/Users/you/...", "~/..."): a word that starts with a folder.
    -- A slash command ("/flow chat") has no second slash and stays.
    text = text:gsub("%S+", function(w) if w:find("^~?/[^/%s]+/") then return "(path)" end end)
    text = text:gsub("[%z\1-\8\11\12\14-\31\127]", "")
    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    text = text:gsub("[ \t]+\n", "\n"):gsub("\n\n\n+", "\n\n")
    text = text:gsub("^%s+", ""):gsub("%s+$", "")
    if ns.report and ns.report.Scrub then text = ns.report.Scrub(text, names) end
    max = max or FB.MAX_FIELD
    if #text > max then
        local cut = text:sub(1, max)
        -- (not in the middle of a UTF-8 character)
        while #cut > 0 and cut:byte(#cut) and cut:byte(#cut) >= 0x80 and cut:byte(#cut) < 0xC0 do cut = cut:sub(1, #cut - 1) end
        if #cut > 0 and cut:byte(#cut) >= 0xC0 then cut = cut:sub(1, #cut - 1) end
        text = cut .. " (cut)"
    end
    return text
end

local function kindOf(key)
    for _, k in ipairs(FB.KINDS) do if k.key == key then return k end end
    return FB.KINDS[1]
end

-- The block. kind: "problem" | "suggest" | "idea"; text: what was typed;
-- info: ns.report.Info()'s; names: what to take out; checks: ns.report.Checks()'s, for a problem only.
-- -> lines, or nil and why (nothing typed).
function FB.Build(kind, text, info, names, checks)
    local k = kindOf(kind)
    local body = FB.Clean(text, names)
    if body == "" then return nil, "write a few words first" end
    info = info or {}
    local out = {}
    local function add(s) out[#out + 1] = s end
    add("Flow feedback: " .. k.head)
    add(string.format("Flow %s, game build %s, %s level %s",
        tostring(info.version or "?"), tostring(info.build or "?"), tostring(info.class or "?"), tostring(info.level or "?")))
    add("")
    add(body)
    if k.key == "problem" and checks then
        local wrong = {}
        for _, c in ipairs(checks) do
            if c.error then wrong[#wrong + 1] = "  COULD NOT RUN  " .. tostring(c.title)
            elseif c.problems and #c.problems > 0 then
                wrong[#wrong + 1] = "  WRONG  " .. tostring(c.title)
                for _, p in ipairs(c.problems) do wrong[#wrong + 1] = "      " .. FB.Clean(p, names, 200) end
            end
        end
        add("")
        add("Flow's checks on itself: " .. (#wrong == 0 and "found nothing wrong" or "found something"))
        for _, l in ipairs(wrong) do add(l) end
    end
    add("")
    add("Nothing here was sent anywhere. " .. (ns.report and ns.report.WhereLine and ns.report.WhereLine() or "Paste it into a new issue on Flow's GitHub page."))
    local joined = table.concat(out, "\n")
    if #joined > FB.MAX_BYTES then
        joined = joined:sub(1, FB.MAX_BYTES) .. "\n(cut)"
        out = {}
        for l in (joined .. "\n"):gmatch("(.-)\n") do out[#out + 1] = l end
    end
    return out
end

-------------------------------------------------------------------------------
-- The window.
-------------------------------------------------------------------------------

local win
local function build()
    -- (0.35.898, review of pull request 61) A Flow window like the others: the theme's ground and title bar
    -- (which makes it a Flow window: Windows.lua sets its strata), named Flow Feedback.
    local f = CreateFrame("Frame", "FlowFeedbackFrame", UIParent)
    f:SetSize(460, 320)
    f:SetPoint("CENTER")
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.95)
    f:EnableMouse(true)
    ns:MakeMovable(f, {}, true)   -- Ctrl-drag moves it (not saved: it opens in the middle)
    tinsert(UISpecialFrames, "FlowFeedbackFrame")
    f.kind = "problem"

    f.head = ns.theme:TitleBar(f, "Flow Feedback", "Interface\\Icons\\INV_Letter_15")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)
    f.close = close

    f.kindBtns = {}
    local prev
    for _, k in ipairs(FB.KINDS) do
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(138, 22)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 12, -36) end
        b:SetText(k.label)
        b:SetScript("OnClick", function()
            f.kind = k.key
            for key, bb in pairs(f.kindBtns) do bb:SetEnabled(key ~= k.key) end
        end)
        f.kindBtns[k.key] = b
        prev = b
    end
    f.kindBtns.problem:SetEnabled(false)

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", 12, -64)
    hint:SetWidth(436); hint:SetJustifyH("LEFT")
    hint:SetText("What happened, and what you expected? Your character's name, emails and file paths are taken out. Nothing is sent.")

    local scroll = CreateFrame("ScrollFrame", "FlowFeedbackScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -96)
    scroll:SetPoint("BOTTOMRIGHT", -32, 64)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal or GameFontHighlight)
    edit:SetWidth(410)
    edit:SetMaxLetters(FB.MAX_FIELD)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(edit)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() edit:SetFocus() end)
    f.edit = edit

    -- (26.51.4) Where the text goes, said in the window itself: "drive people who have issues ... to file
    -- tickets at a place where we'll actually get them."
    local where = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    where:SetPoint("BOTTOMLEFT", 12, 44)
    where:SetWidth(436); where:SetJustifyH("LEFT")
    where:SetText("Then paste it into a new issue at " .. (ns.report and ns.report.PLACE or "Flow's GitHub page") .. ": that's where we read them.")
    f.where = where

    local make = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    make:SetSize(130, 24)
    make:SetPoint("BOTTOMLEFT", 12, 12)
    make:SetText("Make the text")
    make:SetScript("OnClick", function() FB.Make() end)
    f.make = make
    local clear = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clear:SetSize(80, 24)
    clear:SetPoint("LEFT", make, "RIGHT", 6, 0)
    clear:SetText("Clear")
    clear:SetScript("OnClick", function() edit:SetText(""); edit:ClearFocus() end)
    f.clear = clear
    return f
end

-- Builds the block from the window and shows it in the copy window. -> true, or false and why
function FB.Make()
    if not win then return false, "not open" end
    local R = ns.report
    local info = R and R.Info and R.Info() or {}
    local names = R and R.Names and R.Names() or {}
    local checks = win.kind == "problem" and R and R.Checks and R.Checks() or nil
    local lines, why = FB.Build(win.kind, win.edit:GetText(), info, names, checks)
    if not lines then ns:Print("Flow feedback: " .. why .. ".") return false, why end
    if ns.copyBox then ns.copyBox:Show("feedback", lines) end
    ns:Print("Flow feedback: the text is in the copy window. Ctrl+C copies it, then paste it into a new issue at "
        .. (ns.report and ns.report.PLACE or "Flow's GitHub page") .. ". Nothing was sent anywhere.")
    return true
end

function FB.Open()
    win = win or build()
    win:Show()
    win.edit:SetFocus()
end
-- The window, once opened (the click tests).
function FB.Window() return win end

ns.commands.feedback = function() FB.Open() end

ns:Register("help", "feedback", { order = 91, title = "Feedback", lines = {
    "/flow feedback: write a problem, a suggestion or an idea, and get one block of text to copy and send. Nothing is sent from the game; your character's name, emails and file paths are taken out.",
} })

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "feedback", { label = "Feedback", title = "Flow Feedback", order = 90,
    tip = "Flow Feedback: write a problem or an idea and get one block of text to send.", open = function() FB.Open() end })
