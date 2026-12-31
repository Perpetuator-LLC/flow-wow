-------------------------------------------------------------------------------
-- Flow - Quests/QuestSearch.lua
-- The box at the top of Flow Quest Log (26.53.117).
--
-- "It would be nice if our Flow Quest Log did that too ... if the user starts to type in there, it just automatically
-- clears all the filters and searches for any matches across everything. And then maybe there's a check mark to apply
-- filters ... most of the time when the user searches, they don't want filters."
--
-- Two letters or more: your quests that fit, then every other quest Flow knows of that does, best first, each saying
-- where it matched when that isn't its name (QuestFind.lua finds them). This zone, Worth dropping, the headers' picks,
-- the view and the folded headings are set aside, not changed: nothing here writes to them, so with the box empty the
-- list is what it was. "With my filters" keeps them on; it's off each time, and only there while you search.
--
-- The other quests' rows are the Zones view's own (ZQ.Row): the same words, the same reasons. They're worked out over
-- frames after the list is up, and kept until the quests change.
-------------------------------------------------------------------------------

local _, ns = ...
local QR = ns.questReview
local QS = {}
ns.questSearch = QS

QS.text = ""             -- what's in the box
QS.withFilters = false   -- "With my filters" is ticked
QS.found = nil           -- QF.Search's answer to it (nil: to look again)
QS.rows = {}             -- [quest] = its row: another's, not yours
QS.BOX_X, QS.BOX_W, QS.MAX = 290, 340, 40
local context, job

-- Is there something to look for?
function QS.On() return ns.questFind.Typed(QS.text) ~= nil end
-- While you search, both kinds are listed, each with its own view's words: yours as in Your quests, the others as in Zones.
function QS.As(r) return QS.On() and (r.inLog and "log" or "zones") or nil end
function QS.Found()
    QS.found = QS.found or ns.questFind.Search(QS.text)
    return QS.found
end

-- Pure: what "With my filters" keeps on, in words, or nil (nothing is set).
function QS.FilterWords(view)
    local out = {}
    if QR.only then out[#out + 1] = "only the quests it opened on" end
    if QR.hereOn then out[#out + 1] = "This zone" end
    if QR.dropOn then out[#out + 1] = "Worth dropping" end
    if view == "zones" and not QR.hereOn and not QR.AllOn(QR.zoneState) then out[#out + 1] = "the zones you picked" end
    local heads = ns.questHere.FilterWords(QR.filters[view])
    if heads ~= "none" and not QR.dropOn then out[#out + 1] = heads end
    return #out > 0 and table.concat(out, "; ") or nil
end

-- Pure: the hits as rows, in their order. hits: QF's; rowOf(id) -> a row or nil (left out); passes(row): the filters.
function QS.Rows(hits, rowOf, passes, typed)
    local out = {}
    for _, h in ipairs(hits or {}) do
        local r = rowOf(h.id, h)
        if r and (not passes or passes(r)) then
            r.found = ns.questFind.Where(h, typed)
            out[#out + 1] = r
        end
    end
    return out
end
-- Pure: the list: yours, then the others under a line of their own. -> lines, rows
function QS.Lines(mine, others, more)
    local lines, rows = {}, {}
    for _, r in ipairs(mine) do rows[#rows + 1] = r; lines[#lines + 1] = { row = r } end
    if #others > 0 then
        local say = string.format("Not in your log: %d%s", #others, more > 0 and string.format(" of %d. Type more to narrow it down", #others + more) or "")
        lines[#lines + 1] = { group = { key = "find", say = say, tip = "Quests of the quest data that fit what you typed, best first. Each says whether you can take it, and why not." }, depth = 1 }
        for _, r in ipairs(others) do rows[#rows + 1] = r; lines[#lines + 1] = { row = r } end
    end
    return lines, rows
end
-- Pure: the line over the list. o: { typed, mine, others, more, wait, none, filters }
function QS.Words(o)
    local s
    if o.mine + o.others == 0 then
        s = string.format("%s \"%s\".", o.wait and "Nothing yet with" or "No quest with", o.typed)
        if o.filters then s = s .. " Your filters may hide some: untick With my filters." end
    else
        s = string.format("\"%s\": %d of your quests, %d other%s.", o.typed, o.mine, o.others + o.more, o.others + o.more == 1 and "" or "s")
    end
    if o.wait then s = s .. " |cff888888Still reading the quest data...|r" end
    if o.none then s = s .. " |cff888888Without Questie's quest data only your own quests are searched.|r" end
    return s
end

-------------------------------------------------------------------------------
-- The list
-------------------------------------------------------------------------------
-- Another quest's row: worked out already, or a light one meanwhile (its name, and where it matched).
local function otherRow(id, h) return QS.rows[id] or { id = id, title = h.name, why = "", light = true } end
-- Works out the rows of the others that aren't yet, over frames, and paints when they're in.
function QS.Fill(others)
    local need = {}
    for _, h in ipairs(others or {}) do if not QS.rows[h.id] then need[#need + 1] = h.id end end
    if job then job.Stop(); job = nil end
    if #need == 0 then return end
    job = ns.perf.Spread("the quest search: its rows", function(breathe)
        local ZQ, src = ns.zoneQuests, ns.quests:Source()
        if not src then return end
        context = context or ZQ.Context({})   -- (none of them is in your log: no need of your quests' facts)
        for _, id in ipairs(need) do
            local ok, r = pcall(ZQ.Row, { id = id }, context, src)
            QS.rows[id] = ok and r or { id = id, title = QR.QuestName(id) or ("quest " .. id), word = "open", why = "Flow knows nothing of it" }
            breathe()
        end
    end, function(ok, err)
        job = nil
        if not ok then ns:Log("quests", "quest search rows: " .. tostring(err)) end
        if QS.On() then QR.Paint() end
    end, QS.later)
end
function QS.Rush() if job then job.Rush() end end   -- (tests)

-- What Flow Quest Log lists while you search. f: the window (f.mine: your quests' rows). -> lines, rows
function QS.List(f, view, my)
    local QH, found = ns.questHere, QS.Found()
    local byId, passes, zone = {}, nil, nil
    local base = f.mine or {}
    if QS.withFilters then
        local here = QH.Now()
        local picks = QR.filters.log.zone
        if view == "zones" then picks = QR.zoneState end
        base = QH.Keep(base, { only = QR.only, drop = QR.dropOn, hereOn = QR.hereOn, here = here, picks = picks })
        passes = function(r) return not r.light and QR.Passes(r, view, my, QS.As(r)) end
        zone = function(r)
            if not passes(r) or QR.only then return false end
            if QR.hereOn then return not here or r.zone == here.key end
            return QR.AllOn(picks) or picks.set[r.zone] == true
        end
    end
    for _, r in ipairs(base) do byId[r.id] = r end
    local mine = QS.Rows(found.mine, function(id) return byId[id] end, passes, found.typed)
    local others = QS.Rows(found.others, otherRow, zone, found.typed)
    QS.last = { typed = found.typed, mine = #mine, others = #others, more = QS.withFilters and 0 or found.more or 0, wait = found.wait, none = found.none,
        filters = QS.withFilters }
    return QS.Lines(mine, others, QS.last.more)
end

-- More quests are read, or yours changed: looked for again.
function QS.Again()
    QS.found = nil
    if not QS.On() then return end
    QR.Paint()
    QS.Fill(QS.Found().others)
end
-- The quests changed (QR.Refresh): the others' reasons may have too.
function QS.Stale() QS.found, QS.rows, context = nil, {}, nil end

-- The box's text changed. quiet: the window is painted by whoever empties it.
function QS.Typed(text, quiet)
    text = tostring(text or "")
    if text == QS.text then return end
    local was = QS.On()
    QS.text, QS.found = text, nil
    if not QS.On() then QS.withFilters = false end
    if QS.On() or was then QR.offset = 0 end
    if QS.On() then
        ns.questFind.Use("log", QS.Again)
        QR.Paint()
        QS.Fill(QS.Found().others)
    elseif was then
        if job then job.Stop(); job = nil end
        if not quiet then QR.Refresh() end
    end
end
-- Something else puts words in it (or none).
function QS.Put(text, quiet)
    local f = QR._Frame()
    if quiet then QS.Typed(text or "", true) end   -- (first: the box says its change by itself)
    if f and f.find then ns.ui.Put(f.find, text or "") end
    QS.Typed(text or "")
end
function QS.Clear(quiet) if QS.text ~= "" then QS.Put("", quiet) end end
function QS.SetFilters(on) QS.withFilters = on and true or false; QR.offset = 0; QR.Paint() end
-- A header's value picked while you search: then that's what you want to see.
function QS.FilterPicked() if QS.On() then QS.withFilters = true end end
-- The window closed.
function QS.Closed()
    QS.Clear(true)
    QS.Stale()
    if job then job.Stop(); job = nil end
    ns.questFind.Leave("log")
end

-------------------------------------------------------------------------------
-- Drawn
-------------------------------------------------------------------------------
QS.TIP = "Type two letters or more of anything in a quest: its name, objectives, text, items, people, mobs or zone. Your quests come first, then every other quest Flow knows of. Your filters are set aside meanwhile, and are back when the box is empty (Escape empties it)."
QS.FILTER_TIP = "Ticked: only the matches your filters let through. Unticked: everything that matches."
local function says(b, title, words)
    b:HookScript("OnEnter", function() QR.ShowDetails({ "|cffffffff" .. title .. "|r", words }) end)
    b:HookScript("OnLeave", function() QR.ShowDetails(QR.DETAILS_HINT) end)
end
function QS.Build(f)
    f.findLabel = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.findLabel:SetPoint("TOPRIGHT", f, "TOPLEFT", QS.BOX_X - 8, -34)
    f.findLabel:SetText("Find:")
    f.find = ns.ui.TextBox(f, { search = true, width = QS.BOX_W, max = QS.MAX, onChange = function(_, text) QS.Typed(text) end })
    f.find:SetPoint("TOPLEFT", QS.BOX_X, -30)
    says(f.find, "Find", QS.TIP)
    f.filtered = ns.ui.Check(f, { onClick = function() QS.SetFilters(not QS.withFilters) end })
    f.filtered:SetPoint("TOPLEFT", 8, ns.questHere.TICK_Y)
    says(f.filtered, "With my filters", QS.FILTER_TIP)
    f.filtered:Hide()
    f:HookScript("OnHide", QS.Closed)
end
-- The top of the window: the ticks' row and the link under the sum. (QuestHere.lua paints both when you don't search.)
-- -> the words for the line over the list, or nil
function QS.PaintTop(f, view)
    local on = QS.On()
    f.here:SetShown(not on); f.drops:SetShown(not on)
    local words = on and QS.FilterWords(view)
    f.filtered:SetShown(words ~= nil and words ~= false)
    if not on then return nil end
    if words then f.filtered:Put("With my filters (" .. words .. ")", QR.WIDTH - 40, QS.withFilters) end
    f.elsewhere.text:SetText("Clear the search")
    f.elsewhere:SetWidth(math.max(20, f.elsewhere.text:GetStringWidth() + 2))
    f.elsewhere:Show()
    f.note:Hide()
    return QS.Words(QS.last)
end

-- For the diagnostics (under "quest log"): how much was found, never what was typed.
function QS.DumpLine()
    local QF, l = ns.questFind, QS.last
    return string.format("  search: %s; last: %s; quest data: %s, %d quest(s) held", QS.On() and "on" or "off",
        l and string.format("%d letter(s), %d of yours, %d other(s) of %d%s", #l.typed, l.mine, l.others, l.others + l.more, l.filters and ", with the filters" or "") or "none this session",
        QF.reading and "being read" or (QF.names and "read") or "not read", QF.names and #QF.names or 0)
end

-- /flow findquest <words> (/flow find is Flow Banker's: the things you carry.)
ns.commands = ns.commands or {}
ns.commands.findquest = function(arg)
    local f = QR:Show()
    arg = strtrim(arg or "")
    QS.Put(arg)
    if arg == "" then f.find:SetFocus() end
end
