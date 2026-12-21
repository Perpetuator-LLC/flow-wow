local _, ns = ...

-------------------------------------------------------------------------------
-- Settings share (Z-Flow port, ZFlow/UI/SettingsShare.lua): your Flow ticks as
-- text to copy, and such text pasted back, on this character or another. DATA
-- ONLY: the text is read piece by piece against a fixed format; nothing in it
-- is ever run.
--   /flow export settings   the text, in Flow Copy (Ctrl+C)
--   /flow import settings   Flow Settings Import: a box to paste into; every
--                           change listed (its label, "off -> on"), then Apply
-- What it holds: ONLY the on/off ticks Flow's parts add to the settings page
-- through ns.settings:AddCheck (S.extraChecks), counted when you export ("87
-- of Flow's ticks"). Not the ticks the settings page builds itself, sliders,
-- choices, the cast key, key bindings, the suggested WoW settings or where
-- windows are.
--
-- A tick's name in the text is its `id` when its row has one (a row may carry
-- a stable id = "..."), else its label without a trailing note such as
-- "(not checked in game yet)" or "(experimental)" (SS.Bare): a note reworded
-- or dropped later doesn't make the tick a stranger. A label reworded
-- otherwise is skipped, and the preview says so.
--
-- Format, version 1: parts split by ";"
--   # ...                        any words before the first part, on a line
--                                starting with #, are left out (the export
--                                says there what it holds)
--   FLOW-SETTINGS:1              first part, exactly
--   <name>=<1|0>                 one part a setting; the name with every
--                                character but letters, digits, ".", "_",
--                                "-" written %XX
--   END:<n>                      last part; n = settings parts between
-------------------------------------------------------------------------------

local SS = {}
ns.settingsShare = SS

SS.HEADER = "FLOW-SETTINGS:1"
SS.MAX_BYTES = 32768   -- (about 240 ticks come to some 15,000 bytes; the round-trip test fails if they outgrow this)
SS.MAX_ITEMS = 600
-- A trailing "(...)" on a label holding one of these is a note about the tick, not its name.
SS.NOTES = { "not checked", "experimental", "not tested", "untested" }

function SS.Escape(text)
    return (tostring(text):gsub("[^%w%._%-]", function(ch) return string.format("%%%02X", ch:byte()) end))
end

function SS.Unescape(text)
    text = tostring(text)
    -- A % not followed by two hex digits: badly written.
    if text:gsub("%%%x%x", ""):find("%%") then return nil end
    return (text:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

-- Pure: a label without its trailing notes: "Sell with my Flow key (experimental)" ->
-- "Sell with my Flow key". Any other "(...)" is part of the name and stays.
function SS.Bare(label)
    local text = tostring(label):gsub("%s+$", "")
    while true do
        local head, note = text:match("^(.-)%s*(%b())$")
        if not head or head == "" then break end
        local low, hit = note:lower(), false
        for _, w in ipairs(SS.NOTES) do
            if low:find(w, 1, true) then hit = true end
        end
        if not hit then break end
        text = head
    end
    return text
end

-- Pure: the name a row goes by in the text.
function SS.Key(def)
    if type(def.id) == "string" and def.id ~= "" then return def.id end
    return SS.Bare(def.label)
end

-- Pure: pasted words made safe to show (no colour, link or picture codes), and not too long.
function SS.Show(text)
    text = tostring(text):gsub("|", "||"):gsub("[%c]", " ")
    if #text > 80 then text = text:sub(1, 77) .. "..." end
    return text
end

-- Pure: what an export holds, for its first line and the import window.
function SS.Covers(n)
    return string.format("%d of Flow's ticks (on or off only: not sliders, choices, keys or where windows are)", n)
end

-- Pure: items { { label, value = true|false }, ... } -> the line.
function SS.Encode(items)
    local parts = { SS.HEADER }
    for _, it in ipairs(items) do parts[#parts + 1] = SS.Escape(it.label) .. "=" .. (it.value and "1" or "0") end
    parts[#parts + 1] = "END:" .. #items
    return table.concat(parts, ";")
end

-- Pure: the text -> { items = { { label, value } }, skipped = { { part, why } } }, or nil and why.
function SS.Decode(text)
    if type(text) ~= "string" then return nil, "Nothing to read." end
    if #text > SS.MAX_BYTES then return nil, "The text is too long; nothing was read." end
    -- The export's own first line ("# Flow settings: ...") is words for people.
    if text:find("^%s*#") then
        local at = text:find(SS.HEADER, 1, true)
        if at then text = text:sub(at) end
    end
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

-- Pure: the row a name in the text means: by its id or bare label, then by a label that
-- an id has since replaced (alias), each also with the name's own trailing note taken off.
function SS.Find(rows, alias, name)
    local bare = SS.Bare(name)
    return rows[name] or rows[bare] or (alias and (alias[name] or alias[bare])) or nil
end

-- Pure: what would change. rows: { [name] = def with get/set (and label) }; alias: see SS.Find.
-- -> { changes = { { label, from, to, def } }, skipped = { { part, why } }, same = n }
function SS.Plan(rows, got, alias)
    local plan = { changes = {}, skipped = {}, same = 0 }
    for _, s in ipairs(got.skipped or {}) do plan.skipped[#plan.skipped + 1] = s end
    local done = {}
    for _, it in ipairs(got.items or {}) do
        local def = SS.Find(rows, alias, it.label)
        if not def then
            plan.skipped[#plan.skipped + 1] = { part = it.label, why = "no Flow tick has this name" }
        elseif done[def] then
            plan.skipped[#plan.skipped + 1] = { part = it.label, why = "given twice; the first is used" }
        else
            done[def] = true
            local ok, now = pcall(def.get)
            now = now and true or false
            if not ok then
                plan.skipped[#plan.skipped + 1] = { part = it.label, why = "can't be read just now" }
            elseif now == it.value then
                plan.same = plan.same + 1
            else
                plan.changes[#plan.changes + 1] = { label = type(def.label) == "string" and def.label or it.label, from = now, to = it.value, def = def }
            end
        end
    end
    return plan
end

-- The rows that can be shared: by name, and (for a row with an id) by its bare label too.
function SS.Rows()
    local rows, alias = {}, {}
    for _, def in ipairs(ns.settings and ns.settings.extraChecks or {}) do
        if type(def) == "table" and type(def.label) == "string" and type(def.get) == "function" and type(def.set) == "function" then
            local key = SS.Key(def)
            rows[key] = rows[key] or def
            local bare = SS.Bare(def.label)
            if bare ~= key then alias[bare] = alias[bare] or def end
        end
    end
    return rows, alias
end

-- -> the line, how many ticks it holds.
function SS.Export()
    local items = {}
    for key, def in pairs((SS.Rows())) do
        local ok, v = pcall(def.get)
        if ok then items[#items + 1] = { label = key, value = v and true or false } end
    end
    table.sort(items, function(a, b) return a.label < b.label end)
    return SS.Encode(items), #items
end

-- What Flow Copy shows: a first line saying what the text holds, then the line.
function SS.ExportText()
    local line, n = SS.Export()
    return "# Flow settings: " .. SS.Covers(n) .. ". Copy all of it.\n" .. line, n
end

function SS.PlanText(plan)
    return string.format("%d will change, %d skipped, %d already the same.", #plan.changes, #plan.skipped, plan.same)
end

-- Pure: the preview, one line each: every change by its label with what it is and what it
-- becomes, every skipped name with why, then how many stay as they are.
function SS.PreviewLines(plan)
    local out = {}
    if #plan.changes > 0 then
        out[#out + 1] = string.format("Will change (%d):", #plan.changes)
        for _, c in ipairs(plan.changes) do
            out[#out + 1] = string.format("  %s: %s -> %s", SS.Show(c.label), c.from and "on" or "off", c.to and "on" or "off")
        end
    else
        out[#out + 1] = "Nothing would change."
    end
    if #plan.skipped > 0 then
        out[#out + 1] = string.format("Skipped, not set (%d):", #plan.skipped)
        for _, s in ipairs(plan.skipped) do
            out[#out + 1] = string.format("  %s (%s)", SS.Show(s.part), tostring(s.why))
        end
    end
    out[#out + 1] = string.format("Already the same: %d.", plan.same)
    return out
end

-- Applies a plan. -> how many set, how many refused.
function SS.Apply(plan)
    local set, refused = 0, 0
    for _, c in ipairs(plan.changes) do
        if pcall(c.def.set, c.to) then set = set + 1 else refused = refused + 1 end
    end
    return set, refused
end

-- (Its own function so a test can say "in a fight" without touching the game's.)
function SS.InFight() return (InCombatLockdown and InCombatLockdown()) and true or false end

-------------------------------------------------------------------------------
-- Flow Settings Import: the paste window
-------------------------------------------------------------------------------

local win

-- Reads `text` and shows what it would do. Apply can be pressed only after this has
-- shown the changes for the very text in the box (f.seen).
function SS.Preview(f, text)
    text = tostring(text or "")
    f.seen, f.plan = text, nil
    f.apply:Disable()
    local lines, status = {}, ""
    if text ~= "" then
        local got, why = SS.Decode(text)
        if got then
            local rows, alias = SS.Rows()
            f.plan = SS.Plan(rows, got, alias)
            lines, status = SS.PreviewLines(f.plan), SS.PlanText(f.plan)
        else
            status = why
        end
    end
    f.lines:SetText(table.concat(lines, "\n"))
    f.linesBox:SetHeight(math.max(1, f.lines:GetStringHeight() or 1))
    f.list:SetVerticalScroll(0)
    f.status:SetText(status)
    if f.plan and #f.plan.changes > 0 then f.apply:Enable() end
    return f.plan
end

-- The Apply button. Nothing is set without a preview, or when the box no longer holds the text the preview
-- was for. In a fight too (26.51.47): set now, and once more as it ends, for anything about Flow's buttons
-- or keys the game took only then.
function SS.ApplyClick(f)
    if not f.plan or f.edit:GetText() ~= f.seen then
        SS.Preview(f, f.edit:GetText())
        f.status:SetText("The text changed: look at what it would do, then press Apply.")
        return false
    end
    local plan = f.plan
    local set, refused = SS.Apply(plan)
    ns.afterCombat.Held("settingsImport", function() SS.Apply(plan) end, SS.InFight())
    ns:Print(string.format("settings import: %d set%s.", set, refused > 0 and (", " .. refused .. " refused") or ""))
    f.plan, f.seen = nil, nil
    f:Hide()
    return true
end

local function build()
    local f = CreateFrame("Frame", "FlowSettingsImport", UIParent)
    f:SetSize(520, 420)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")   -- (as Flow Copy, CopyBox.lua: its title bar makes it a Flow window)
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Settings Import", "Interface\\Icons\\INV_Misc_Note_01")
    ns:MakeMovable(f, {}, true)
    tinsert(UISpecialFrames, "FlowSettingsImport")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)

    local top = ns.theme.TITLE_H + 6
    f.ask = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.ask:SetPoint("TOPLEFT", 12, -top); f.ask:SetPoint("TOPRIGHT", -12, -top)
    f.ask:SetJustifyH("LEFT")
    f.ask:SetText("Paste a Flow settings export (Ctrl+V). It holds only Flow's on/off ticks, not sliders, choices, keys or where windows are. "
        .. "Every change is listed below before anything is set.")

    -- The box you paste into.
    f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.scroll:SetPoint("TOPLEFT", 12, -(top + 30))
    f.scroll:SetPoint("TOPRIGHT", -32, -(top + 30))
    f.scroll:SetHeight(60)
    f.edit = CreateFrame("EditBox", nil, f.scroll)
    f.edit:SetMultiLine(true)
    f.edit:SetAutoFocus(false)
    f.edit:SetFontObject(ChatFontNormal)
    f.edit:SetWidth(460)
    f.edit:SetMaxLetters(SS.MAX_BYTES + 1)
    f.scroll:SetScrollChild(f.edit)
    f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
    f.scroll:EnableMouse(true)
    f.scroll:SetScript("OnMouseDown", function() f.edit:SetFocus() end)

    -- What it would do: every change, every skipped name.
    f.list = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    f.list:SetPoint("TOPLEFT", f.scroll, "BOTTOMLEFT", 0, -10)
    f.list:SetPoint("BOTTOMRIGHT", -32, 60)
    f.linesBox = CreateFrame("Frame", nil, f.list)
    f.linesBox:SetSize(460, 1)
    f.lines = f.linesBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.lines:SetPoint("TOPLEFT"); f.lines:SetWidth(460)
    f.lines:SetJustifyH("LEFT"); f.lines:SetSpacing(2)
    f.list:SetScrollChild(f.linesBox)

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.status:SetPoint("BOTTOMLEFT", 12, 14); f.status:SetPoint("BOTTOMRIGHT", -140, 14)
    f.status:SetJustifyH("LEFT")

    f.apply = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    f.apply:SetSize(120, 22)
    f.apply:SetPoint("BOTTOMRIGHT", -12, 12)
    f.apply:SetText("Apply")
    f.apply:Disable()
    f.apply:SetScript("OnClick", function() SS.ApplyClick(f) end)

    -- (The game may tell us of a change a moment later: only a text the preview hasn't seen counts.)
    f.edit:SetScript("OnTextChanged", function(self)
        local text = self:GetText()
        if text ~= f.seen then SS.Preview(f, text) end
    end)
    f:Hide()
    return f
end

function SS.ShowImport()
    win = win or build()
    win.edit:SetText("")
    SS.Preview(win, "")
    win:Show()
    win.edit:SetFocus()
    return win
end
function SS.Frame() return win end   -- (tests)

local function wrap(word, fn, hint)
    local before = ns.commands[word]
    ns.commands[word] = function(arg)
        if (arg or ""):lower():match("^%s*settings%s*$") then return fn() end
        if before then return before(arg) end
        ns:Print(hint)
    end
end

-- (After Export.lua has set /flow export: the bare word keeps its work.)
ns:OnLoad(function()
    wrap("export", function()
        local text, n = SS.ExportText()
        ns.copyBox:Show(string.format("settings export (%d ticks)", n), text)
    end)
    wrap("import", SS.ShowImport, "/flow import settings - paste a Flow settings export; see the changes, then Apply")
end)

ns:Register("help", "settingsShare", { order = 6, title = "Settings export and import", lines = {
    "/flow export settings - your Flow ticks (on/off only) as text to copy",
    "/flow import settings - paste such text; see every change, then Apply",
} })
