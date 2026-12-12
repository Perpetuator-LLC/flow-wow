-------------------------------------------------------------------------------
-- Flow - Nav/BossNotes.lua
-- A short note under each boss on Flow Dungeon Map (0.35.874): what it does and what to watch for, in at most
-- three sentences, and ways to pass it on.
--
-- "The super-critical information: weakness, strategy, what to watch out for ... that should be all you need
-- to know to kill it." The notes are Flow's own words (Modules/Nav/BossNotesData.lua), written short and
-- kept generic where a mechanic isn't certain; nothing is copied from a guide or another add-on. Each is
-- registered by the boss's creature number with the name it was written for: a note whose name doesn't
-- match what the game (or the journal, or Questie) calls that boss isn't shown, so a wrong number can never
-- put one boss's note on another (the diagnostics count them).
--
-- A player can fix a note: right-click > Edit. Their words are kept for the account (ns.db.bossNotes,
-- shared by every character) and shown instead, marked as theirs; "Flow's words" puts the original back.
-- Passing it on:
--   * Copy: the note in a box with its words selected, so Ctrl+C copies it;
--   * Party / Raid: said in your group's chat, only when you click (never by itself), split into lines
--     the chat takes (255 letters each). Alone it's greyed out.
-------------------------------------------------------------------------------

local _, ns = ...
local BN = {}
ns.bossNotes = BN

BN.CHAT_MAX = 250       -- the chat box takes 255 letters a line
BN.BOX_H = 112          -- the copy / edit box at the bottom of the boss list

ns:OnLoad(function(saved)
    saved.bossNotes = saved.bossNotes or {}
end)
-- (Not per character: a fix to a note is a fact about the boss, good for every character on the account.)

local function store()
    local s = ns.db.bossNotes
    if type(s) ~= "table" then s = {}; ns.db.bossNotes = s end
    s.edits = s.edits or {}
    return s
end
BN.Store = store

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
local function plain(s)
    return (tostring(s or ""):lower():gsub("^the ", ""):gsub("[^%a%d]", ""))
end

-- Pure: a boss's note. boss: the loot data's entry ({ npcs = { ... } }); name: what Flow calls the boss
-- (nil: not known); notes(npc) -> { name, text } (Flow's, from the registry); edits: { [npc] = text }.
-- -> text or nil, "yours" | "flow" | nil, why there's none ("mismatch": Flow's note is for another name)
function BN.NoteOf(boss, name, notes, edits)
    if not boss then return nil end
    for _, npc in ipairs(boss.npcs or {}) do
        local e = edits and edits[npc]
        if type(e) == "string" and e ~= "" then return e, "yours" end
    end
    for _, npc in ipairs(boss.npcs or {}) do
        local n = notes and notes(npc)
        if type(n) == "table" and type(n.text) == "string" then
            if name and n.name and plain(name) ~= plain(n.name) then return nil, nil, "mismatch" end
            return n.text, "flow"
        end
    end
    return nil
end

-- Pure: where a note is said: your raid, your party, or nowhere (alone: the button is greyed out).
function BN.Channel(inRaid, inGroup)
    if inRaid then return "RAID" end
    if inGroup then return "PARTY" end
    return nil
end

-- Pure: a note as chat lines, each at most max letters, split between sentences where it can, else between
-- words. A "|" would start one of the game's codes (and can drop the line): it becomes "/".
function BN.ChatLines(text, max)
    max = max or BN.CHAT_MAX
    text = tostring(text or ""):gsub("|", "/"):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    local out = {}
    if text == "" then return out end
    -- Sentences first: "Burn it. Then run." -> "Burn it.", "Then run." (only a stop before a space ends
    -- one, so "1.5" stays whole; the pieces join again with the one space they had.)
    local parts, rest = {}, text
    while true do
        local a, b = rest:find("[%.!?] ")
        if not a then break end
        parts[#parts + 1] = rest:sub(1, a)
        rest = rest:sub(b + 1)
    end
    if rest ~= "" then parts[#parts + 1] = rest end
    local cur = ""
    local function push()
        if cur ~= "" then out[#out + 1] = cur end
        cur = ""
    end
    local function add(piece)
        if cur == "" then cur = piece elseif #cur + 1 + #piece <= max then cur = cur .. " " .. piece
        else push(); cur = piece end
    end
    for _, s in ipairs(parts) do
        if #s <= max then add(s)
        else
            -- (One sentence longer than a line: by words, and a word longer than a line is cut.)
            for w in s:gmatch("%S+") do
                while #w > max do push(); out[#out + 1] = w:sub(1, max); w = w:sub(max + 1) end
                if w ~= "" then add(w) end
            end
        end
    end
    push()
    return out
end

-- Pure: the right-click menu of a boss. b: { name, note, source }; can: { send = channel or nil };
-- act: { copy(), send(), edit(), reset() }. Built entry by entry: a failing one can't stop the menu.
function BN.MenuItems(b, can, act)
    b, can, act = b or {}, can or {}, act or {}
    local name = b.name or "This boss"
    local items = { { title = true, text = name } }
    local function add(it) items[#items + 1] = it end
    if b.note then
        add({ text = "Copy the note (Ctrl+C)", func = act.copy,
              tipLines = { "Copy the note", "Opens it in a box with the words selected: press Ctrl+C, then paste it anywhere." } })
        add({ text = can.send and ("Say it in " .. (can.send == "RAID" and "raid" or "party") .. " chat") or "Say it in party chat (you're not in a group)",
              func = act.send, disabled = not can.send,
              tipLines = { "Say the note in your group's chat", "Only when you click: Flow never says it by itself." } })
        add({ text = "Edit the note", func = act.edit,
              tipLines = { "Edit the note", "Fix it in your own words. Kept for every character on this account; Flow's own words come back with \"Flow's words\"." } })
    else
        add({ text = "Write a note for " .. name, func = act.edit,
              tipLines = { "Write a note", "Flow has no note for this boss: your own is kept for every character on this account." } })
    end
    if b.source == "yours" then
        add({ text = "Flow's words again", func = act.reset, tipLines = { "Flow's words again", "Forget your edit and show Flow's own note (if it has one)." } })
    end
    return items
end

-------------------------------------------------------------------------------
-- What's kept
-------------------------------------------------------------------------------
-- Flow's note for a creature (the registry: BossNotesData.lua).
function BN.Flow(npc) return ns:Get("bossNote", npc) end

-- The note for a boss as the list shows it. -> text, source, why
function BN.For(boss, name)
    return BN.NoteOf(boss, name, BN.Flow, store().edits)
end

-- The creature an edit is kept under: the boss's first.
local function keyOf(boss) return boss and boss.npcs and boss.npcs[1] end

-- An edit saved (an empty one forgets it).
function BN.Save(boss, text)
    local key = keyOf(boss)
    if not key then return false end
    text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local edits = store().edits
    for _, npc in ipairs(boss.npcs or {}) do edits[npc] = nil end
    if text ~= "" then
        local flow = BN.Flow(key)
        -- (The same words as Flow's are no edit.)
        if not (flow and flow.text == text) then edits[key] = text end
    end
    return true
end

function BN.Reset(boss) return BN.Save(boss, "") end

-- Your group's chat, now.
function BN.ChannelNow()
    return BN.Channel(IsInRaid and IsInRaid() or false, IsInGroup and IsInGroup() or false)
end

-- Flow's one way of saying something in chat (tests stand in for this, never for the game's own).
function BN.SendChat(msg, channel)
    SendChatMessage(msg, channel)
end

-- A boss's note said in your group's chat: "Ghamoo-ra: ..." in as many lines as it takes.
-- -> how many lines were said (0: alone, or nothing to say)
function BN.Send(name, text, channel)
    channel = channel or BN.ChannelNow()
    if not (channel and text and text ~= "") then return 0 end
    local lines = BN.ChatLines((name and (name .. ": ") or "") .. text)
    for _, l in ipairs(lines) do BN.SendChat(l, channel) end
    ns:Log("dungeon", string.format("boss note: %s said in %s chat (%d line%s)", tostring(name), channel, #lines, #lines == 1 and "" or "s"))
    return #lines
end

-------------------------------------------------------------------------------
-- The copy / edit box (at the bottom of Flow Dungeon Map's boss list)
-------------------------------------------------------------------------------
local function button(parent, text, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 80, 20)
    b:SetText(text)
    return b
end

local function buildBox(f)
    local box = CreateFrame("Frame", nil, f)
    box:SetFrameLevel(f:GetFrameLevel() + 20)
    box:SetPoint("BOTTOMLEFT", f.bossScroll, "BOTTOMLEFT", 0, 0)
    box:SetPoint("BOTTOMRIGHT", f.bossScroll, "BOTTOMRIGHT", 26, 0)
    box:SetHeight(BN.BOX_H)
    box:EnableMouse(true)
    box.bg = box:CreateTexture(nil, "BACKGROUND")
    box.bg:SetAllPoints()
    box.bg:SetColorTexture(0.03, 0.03, 0.05, 0.97)
    box.rule = box:CreateTexture(nil, "BORDER")
    box.rule:SetPoint("TOPLEFT"); box.rule:SetPoint("TOPRIGHT")
    box.rule:SetHeight(1)
    local c = ns.theme.arrow
    box.rule:SetColorTexture(c[1], c[2], c[3], 0.8)
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    box.title:SetPoint("TOPLEFT", 6, -5)
    box.title:SetPoint("TOPRIGHT", -6, -5)
    box.title:SetJustifyH("LEFT")
    box.edit = CreateFrame("EditBox", nil, box)
    box.edit:SetMultiLine(true)
    box.edit:SetAutoFocus(false)
    box.edit:SetFontObject("GameFontHighlightSmall")
    box.edit:SetPoint("TOPLEFT", 6, -20)
    box.edit:SetPoint("BOTTOMRIGHT", -6, 28)
    box.edit:SetMaxLetters(600)
    box.edit.bg = box.edit:CreateTexture(nil, "BACKGROUND")
    box.edit.bg:SetPoint("TOPLEFT", -3, 3); box.edit.bg:SetPoint("BOTTOMRIGHT", 3, -3)
    box.edit.bg:SetColorTexture(0.12, 0.12, 0.14, 1)
    box.edit:SetScript("OnEscapePressed", function() box:Hide() end)
    -- (Copying: the words stay as they are, whatever is typed, and stay selected.)
    box.edit:SetScript("OnTextChanged", function(self, user)
        if user and box.mode == "copy" and self:GetText() ~= box.text then
            self:SetText(box.text or "")
            self:HighlightText()
        end
    end)
    box.save = button(box, "Save", 70)
    box.save:SetPoint("BOTTOMLEFT", 6, 5)
    box.save:SetScript("OnClick", function() BN.SaveBox(box) end)
    box.reset = button(box, "Flow's words", 96)
    box.reset:SetPoint("LEFT", box.save, "RIGHT", 6, 0)
    box.reset:SetScript("OnClick", function()
        if box.boss then BN.Reset(box.boss) end
        box:Hide()
        if ns.dungeonBosses and ns.dungeonBosses.Changed then ns.dungeonBosses.Changed(true) end
    end)
    box.close = button(box, "Close", 70)
    box.close:SetPoint("BOTTOMRIGHT", -6, 5)
    box.close:SetScript("OnClick", function() box:Hide() end)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    box.hint:SetPoint("LEFT", box.save, "LEFT", 0, 0)
    box.hint:SetPoint("RIGHT", box.close, "LEFT", -6, 0)
    box.hint:SetJustifyH("LEFT")
    box:SetScript("OnHide", function() box.edit:ClearFocus() end)
    box:Hide()
    return box
end

function BN.Box(f)
    if not f then return nil end
    f.noteBox = f.noteBox or buildBox(f)
    return f.noteBox
end

-- The note in the box, selected, for Ctrl+C.
function BN.OpenCopy(f, b)
    local box = BN.Box(f)
    if not (box and b and b.note) then return nil end
    box.mode, box.boss, box.text = "copy", b.boss, b.note
    box.title:SetText((b.name or "Boss") .. ": press Ctrl+C to copy the note")
    box.edit:SetText(b.note)
    box.save:Hide(); box.reset:Hide()
    box.hint:SetText("Esc closes")
    box.hint:Show()
    box:Show()
    box.edit:SetFocus()
    box.edit:HighlightText()
    return box
end

-- The note in the box to change (or a new one to write).
function BN.OpenEdit(f, b)
    local box = BN.Box(f)
    if not (box and b and b.boss) then return nil end
    box.mode, box.boss, box.text = "edit", b.boss, b.note or ""
    box.title:SetText((b.name or "Boss") .. ": your note (kept for every character on this account)")
    box.edit:SetText(b.note or "")
    box.save:Show()
    box.reset:SetShown(b.source == "yours")
    box.hint:Hide()
    box:Show()
    box.edit:SetFocus()
    return box
end

function BN.SaveBox(box)
    if not (box and box.boss) then return false end
    BN.Save(box.boss, box.edit:GetText())
    box:Hide()
    if ns.dungeonBosses and ns.dungeonBosses.Changed then ns.dungeonBosses.Changed(true) end
    return true
end

-- The right-click menu for a boss of the list.
function BN.OpenMenu(f, b)
    if not (ns.menu and ns.menu.Open and b) then return false end
    local items = BN.MenuItems(b, { send = BN.ChannelNow() }, {
        copy = function() BN.OpenCopy(f, b) end,
        send = function() BN.Send(b.name, b.note) end,
        edit = function() BN.OpenEdit(f, b) end,
        reset = function()
            BN.Reset(b.boss)
            if ns.dungeonBosses and ns.dungeonBosses.Changed then ns.dungeonBosses.Changed(true) end
        end,
    })
    return ns.menu:Open(items, { fightOK = true }) ~= false
end

-- For the diagnostics: how many notes Flow has, how many you changed, and how many didn't match their boss.
function BN.Counts()
    local flow, edits = 0, 0
    for _ in ns:Each("bossNote") do flow = flow + 1 end
    for _ in pairs(store().edits) do edits = edits + 1 end
    return flow, edits
end
