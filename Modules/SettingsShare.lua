local _, ns = ...

-------------------------------------------------------------------------------
-- Settings share (Z-Flow port, ZFlow/UI/SettingsShare.lua): your Flow ticks as
-- one line of text to copy, and such a line pasted back, on this character or
-- another. DATA ONLY: the text is read piece by piece against a fixed format;
-- nothing in it is ever run.
--   /flow export settings   the line, in Flow Copy (Ctrl+C)
--   /flow import settings   a box to paste into; a preview, then Apply
-- What it holds: every on/off row Flow's own modules add to the settings page
-- (ns.settings:AddCheck), by its label. Not the cast key, key bindings, the
-- suggested WoW settings or window places.
--
-- Format, version 1: parts split by ";"
--   FLOW-SETTINGS:1              first part, exactly
--   <label>=<1|0>                one part a setting; the label with every
--                                character but letters, digits, ".", "_",
--                                "-" written %XX
--   END:<n>                      last part; n = settings parts between
-------------------------------------------------------------------------------

local SS = {}
ns.settingsShare = SS

SS.HEADER = "FLOW-SETTINGS:1"
SS.MAX_BYTES = 16384
SS.MAX_ITEMS = 600

function SS.Escape(text)
    return (tostring(text):gsub("[^%w%._%-]", function(ch) return string.format("%%%02X", ch:byte()) end))
end

function SS.Unescape(text)
    text = tostring(text)
    -- A % not followed by two hex digits: badly written.
    if text:gsub("%%%x%x", ""):find("%%") then return nil end
    return (text:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

-- Pure: items { { label, value = true|false }, ... } -> the line.
function SS.Encode(items)
    local parts = { SS.HEADER }
    for _, it in ipairs(items) do parts[#parts + 1] = SS.Escape(it.label) .. "=" .. (it.value and "1" or "0") end
    parts[#parts + 1] = "END:" .. #items
    return table.concat(parts, ";")
end

-- Pure: the line -> { items = { { label, value } }, skipped = { { part, why } } }, or nil and why.
function SS.Decode(text)
    if type(text) ~= "string" then return nil, "Nothing to read." end
    if #text > SS.MAX_BYTES then return nil, "The text is too long; nothing was read." end
    local parts = {}
    for part in (text .. ";"):gmatch("([^;]*);") do
        part = part:gsub("^%s+", ""):gsub("%s+$", "")
        if part ~= "" then parts[#parts + 1] = part end
        if #parts > SS.MAX_ITEMS then return nil, "The text has too many parts; nothing was read." end
    end
    if parts[1] ~= SS.HEADER then return nil, "This is not a Flow settings export (it starts with " .. SS.HEADER .. "); nothing was read." end
    local n = tonumber((parts[#parts] or ""):match("^END:(%d+)$"))
    if not n or n ~= #parts - 2 then return nil, "The text is cut short or changed; nothing was read." end
    local got, seen = { items = {}, skipped = {} }, {}
    for i = 2, #parts - 1 do
        local key, v = parts[i]:match("^([%w%._%-%%]+)=([01])$")
        local label = key and SS.Unescape(key)
        if not label then
            got.skipped[#got.skipped + 1] = { part = parts[i], why = "not written as name=1 or name=0" }
        elseif seen[label] then
            got.skipped[#got.skipped + 1] = { part = label, why = "given twice; the first is used" }
        else
            seen[label] = true
            got.items[#got.items + 1] = { label = label, value = v == "1" }
        end
    end
    return got
end

-- Pure: what would change. rows: { [label] = def with get/set }.
-- -> { changes = { { label, to, def } }, skipped = { { part, why } }, same = n }
function SS.Plan(rows, got)
    local plan = { changes = {}, skipped = {}, same = 0 }
    for _, s in ipairs(got.skipped or {}) do plan.skipped[#plan.skipped + 1] = s end
    for _, it in ipairs(got.items or {}) do
        local def = rows[it.label]
        if not def then
            plan.skipped[#plan.skipped + 1] = { part = it.label, why = "no Flow setting has this name" }
        else
            local ok, now = pcall(def.get)
            if ok and (now and true or false) == it.value then
                plan.same = plan.same + 1
            else
                plan.changes[#plan.changes + 1] = { label = it.label, to = it.value, def = def }
            end
        end
    end
    return plan
end

-- The rows that can be shared, by label.
function SS.Rows()
    local rows = {}
    for _, def in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(def) == "table" and type(def.label) == "string" and type(def.get) == "function" and type(def.set) == "function" then
            rows[def.label] = rows[def.label] or def
        end
    end
    return rows
end

function SS.Export()
    local items = {}
    for label, def in pairs(SS.Rows()) do
        local ok, v = pcall(def.get)
        if ok then items[#items + 1] = { label = label, value = v and true or false } end
    end
    table.sort(items, function(a, b) return a.label < b.label end)
    return SS.Encode(items), #items
end

function SS.PlanText(plan)
    return string.format("%d will change, %d skipped, %d already the same.", #plan.changes, #plan.skipped, plan.same)
end

-- Applies a plan. -> how many set, how many refused.
function SS.Apply(plan)
    local set, refused = 0, 0
    for _, c in ipairs(plan.changes) do
        if pcall(c.def.set, c.to) then set = set + 1 else refused = refused + 1 end
    end
    return set, refused
end

-------------------------------------------------------------------------------
-- The paste window
-------------------------------------------------------------------------------

local win
local function build()
    local f = CreateFrame("Frame", "FlowSettingsImport", UIParent)
    f:SetSize(460, 260)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Settings Import", "Interface\\Icons\\INV_Misc_Note_01")
    ns:MakeMovable(f, {}, true)
    tinsert(UISpecialFrames, "FlowSettingsImport")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)

    f.ask = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ask:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 6)); f.ask:SetPoint("TOPRIGHT", -12, -(ns.theme.TITLE_H + 6))
    f.ask:SetJustifyH("LEFT")
    f.ask:SetText("Paste a Flow settings export (Ctrl+V). You see what will change before anything is set.")

    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 12, -(ns.theme.TITLE_H + 26))
    f.scroll:SetPoint("BOTTOMRIGHT", -32, 70)
    f.edit = CreateFrame("EditBox", nil, f.scroll)
    f.edit:SetMultiLine(true)
    f.edit:SetAutoFocus(false)
    f.edit:SetFontObject(ChatFontNormal)
    f.edit:SetWidth(400)
    f.edit:SetMaxLetters(SS.MAX_BYTES + 1)
    f.scroll:SetScrollChild(f.edit)
    f.edit:SetScript("OnEscapePressed", function() f:Hide() end)

    f.preview = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.preview:SetPoint("BOTTOMLEFT", 12, 44); f.preview:SetPoint("BOTTOMRIGHT", -12, 44)
    f.preview:SetJustifyH("LEFT")

    f.apply = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.apply:SetSize(120, 22)
    f.apply:SetPoint("BOTTOMRIGHT", -12, 12)
    f.apply:SetText("Apply")
    f.apply:Disable()
    f.apply:SetScript("OnClick", function()
        if InCombatLockdown() then f.preview:SetText("Settings can't change in combat; nothing was imported.") return end
        if not f.plan then return end
        local set, refused = SS.Apply(f.plan)
        ns:Print(string.format("settings import: %d set%s.", set, refused > 0 and (", " .. refused .. " refused") or ""))
        f.plan = nil
        f:Hide()
    end)

    f.edit:SetScript("OnTextChanged", function(self)
        local got, why = SS.Decode(self:GetText())
        f.plan = nil
        f.apply:Disable()
        if not got then f.preview:SetText(self:GetText() == "" and "" or why) return end
        f.plan = SS.Plan(SS.Rows(), got)
        local text = SS.PlanText(f.plan)
        local first = f.plan.skipped[1]
        if first then text = text .. "  Skipped: " .. first.part .. " (" .. first.why .. ")" end
        f.preview:SetText(text)
        if #f.plan.changes > 0 then f.apply:Enable() end
    end)
    f:Hide()
    return f
end

function SS.ShowImport()
    win = win or build()
    win.plan = nil
    win.edit:SetText("")
    win.preview:SetText("")
    win:Show()
    win.edit:SetFocus()
end

local function wrap(word, fn)
    local before = ns.commands[word]
    ns.commands[word] = function(arg)
        if (arg or ""):lower():match("^%s*settings%s*$") then return fn() end
        if before then return before(arg) end
    end
end

-- (After Export.lua has set /flow export: the bare word keeps its work.)
ns:OnLoad(function()
    wrap("export", function()
        local text, n = SS.Export()
        ns.copyBox:Show(string.format("settings export (%d settings)", n), text)
    end)
    wrap("import", SS.ShowImport)
end)

ns:Register("help", "settingsShare", { order = 6, title = "Settings export and import", lines = {
    "/flow export settings - your Flow ticks as one line to copy",
    "/flow import settings - paste such a line; see the changes, then Apply",
} })
