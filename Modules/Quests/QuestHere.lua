-------------------------------------------------------------------------------
-- Flow - Quests/QuestHere.lua
-- The ticks at the top of Flow Quest Log: "This zone" and "Worth dropping" (26.52.91), and "By zone" between them in Your quests
-- (26.53.152: the headings on or off, one choice with the Quest header's sorts: QuestGroups.lua).
--
-- "It would be really nice if there was a checkbox to just filter to see the ones that need to be dropped. And
-- then ... I'm over in Arathi Highlands, and I just want to see those ... when it first opens, it just defaults
-- to the zone you're in. And then you can just like single click to set all zones."
--
-- This zone: ticked each time the window is opened, and it follows you into the next zone. It's the Zone
-- header's own filter, never a second one. That filter is one of three: this zone (QR.hereOn), some zones you
-- picked in the header (QR.filters.log.zone; QR.zoneState in the Zones view), or all. Picking zones unticks it,
-- and "Show all" in the header is the same as unticking.
--   A quest counts for a zone when one of its steps is there, it's handed in there, or the dungeon it's for has
--   its entrance there (GR.Zones). One Flow can't place counts where it was taken, as in the Zone header.
--   What's left out is always said: "12 here, 18 elsewhere: show all", a click away. Nothing here (a city): every
--   quest is shown, and the tick says why.
--   In the Zones view "all" is your questing zones and this one, not every quest there is: thousands of them,
--   sorted again at every quest taken, for a list nobody could read.
--
-- Worth dropping: the What header's "Could drop", from every zone, by the one verdict (QR.Verdict; Focus's "could
-- drop" is in it). Ticking it puts the zones and the What header aside, unticking it brings them back.
-- It took the place of the Tidy up button; /flow tidy still has the whole list.
--
-- A link that opens the log on certain quests always shows them: This zone is off for that opening (QR:Show's
-- only; QR.Select, when the quest isn't here).
--
-- Deciding is apart from drawing: QH.In, QH.Keep, QH.HereWords and the words take values and give an answer.
-------------------------------------------------------------------------------

local _, ns = ...
local QR = ns.questReview
local QH = {}
ns.questHere = QH

QR.hereOn = false        -- "This zone" is ticked
QR.dropOn = false        -- "Worth dropping" is ticked
QR.dropWas = nil         -- what it put aside: { hereOn, logZone, zoneState, logWord, zonesWord, only, onlyWords }
QH.OPENS_HERE = true     -- the window opens on the zone you're in (the tests of other things turn it off)
QH.NAMED = 40            -- quests named in the diagnostics
QH.TICK_Y, QH.HERE_W, QH.ZONE_W, QH.DROP_W = -53, 500, 110, 220

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the zones a row is in: { [key] = { name, hand, entrance } } (GR.Zones); a row without them: its Zone column's.
function QH.ZonesOf(r)
    if r.zones and next(r.zones) then return r.zones end
    return { [r.zone or "?"] = { name = r.zoneName } }
end
-- Pure: is it in this zone? key: a zone's map, or "d:" and a dungeon's name.
function QH.In(r, key) return QH.ZonesOf(r)[key] ~= nil end

-- Pure: the rows the ticks and the Zone header leave. o: { only, drop, hereOn, here = { key, name } (nil: Flow can't
-- tell), picks (the Zone header's state, QR.PickValue's) }
-- -> the rows, and { n (here), away (elsewhere), why ("none": nothing here, "where": which zone isn't known; every row
-- then), of (how many the headers choose from) }
function QH.Keep(rows, o)
    local base, kept = {}, {}
    for _, r in ipairs(rows or {}) do
        if (not o.only or o.only[r.id]) and (not o.drop or r.word == "drop") then base[#base + 1] = r end
    end
    if o.hereOn then
        if not o.here then return base, { why = "where", of = #base } end
        for _, r in ipairs(base) do if QH.In(r, o.here.key) then kept[#kept + 1] = r end end
        if #kept == 0 then return base, { why = "none", of = #base } end
        return kept, { n = #kept, away = #base - #kept, of = #kept }
    end
    if QR.AllOn(o.picks) then return base, { of = #base } end
    for _, r in ipairs(base) do
        for key in pairs(QH.ZonesOf(r)) do
            if o.picks.set[key] then kept[#kept + 1] = r break end
        end
    end
    return kept, { of = #base }
end

-- Pure: how many of the rows could be dropped.
function QH.Drops(rows)
    local n = 0
    for _, r in ipairs(rows or {}) do if r.word == "drop" then n = n + 1 end end
    return n
end

-- Pure: why a quest whose next step is somewhere else is listed for this zone, or nil.
function QH.HereWords(r, key)
    local z = r.zones and r.zones[key]
    if not z or r.zone == key then return nil end
    if z.entrance then return "its dungeon is here" end
    return z.hand and "handed in here" or "a step here too"
end

local function many(n, one, more) return string.format("%d %s", n, n == 1 and one or more) end
-- Pure: the tick's words. o: { name, on, why, view, picked, drop }
function QH.TickWords(o)
    local s = "This zone (" .. (o.name or "not known") .. ")"
    local zones = o.view == "zones" and not o.drop
    if o.on and o.why then
        return s .. (o.why == "none" and ": no quests here, " or ": ") .. (zones and "showing your questing zones" or "showing all")
    end
    if zones and not o.on then
        return s .. ". Now: " .. (o.picked and "the zones you picked" or "all your questing zones")
    end
    return s
end
-- Pure: the link beside what's hidden: "12 here, 18 elsewhere: show all". nil: nothing is elsewhere.
function QH.LinkWords(split)
    if not (split and split.n and (split.away or 0) > 0) then return nil end
    return string.format("%d here, %d elsewhere: show all", split.n, split.away)
end
-- Pure: "Worth dropping (3)".
function QH.DropWords(n) return n > 0 and string.format("Worth dropping (%d)", n) or "Worth dropping: none" end
-- Pure: the line over the list while it's ticked.
function QH.DropLine(n, of)
    return string.format("Worth dropping: %d of your %s, in every zone. Drop asks first, and Flow never drops one by itself.", n, many(of, "quest", "quests"))
end

QH.HERE_TIP = "Ticked: only the quests of the zone you're in, and it follows you into the next. A quest counts when one of its steps is here, it's handed in here, or its dungeon's entrance is here; one Flow can't place counts where you took it. "
QH.HERE_ALL = { log = "Unticked: your quests in every zone. The Zone header picks others.",
    zones = "Unticked: every quest of your questing zones and this one (every quest in the game would be thousands). The Zone header picks others." }
QH.ZONE_TIP = "Ticked: your quests under their continents and zones. Unticked: one list, in the order your route goes to them. The Quest header has other orders."
QH.DROP_TIP = "Only the quests Flow would drop, whatever zone they're in: each says why, and has its Drop button, which asks first. Untick it: the list is as it was."
QH.DROP_NONE = "None of your quests is one Flow would drop now."

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- Where you are: { key, name }: a zone's map, or "d:" and the dungeon you're in. nil: Flow can't tell.
function QH.Now()
    local ok, h = pcall(ns.questGroups.Here)
    local at = ok and h and h.zone
    if type(at) ~= "string" then return nil end
    local dungeon, zone = at:match("^d:(.+)$"), tonumber(at:match("^z:(%d+)$"))
    if dungeon then return { key = at, name = dungeon } end
    return zone and { key = zone, name = ns.zoneQuests.NameOf(zone) } or nil
end

-- The Zones view's "all": your questing zones and the one you're in. -> { [zone] = true }, how many
function QH.Mine()
    local N, out, n = ns.nav, {}, 0
    for zone in pairs(N and N.SelectedZones and N.SelectedZones() or {}) do out[zone] = true end
    local here = QH.Now()
    if here and type(here.key) == "number" then out[here.key] = true end
    for _ in pairs(out) do n = n + 1 end
    return out, n
end
-- The Zones view's zones now -> { [zone] = true }, and why it isn't this one alone though it's ticked ("none", "where").
function QH.Zones()
    if not QR.hereOn then
        if QR.AllOn(QR.zoneState) then return (QH.Mine()) end
        return QR.zoneState.set
    end
    local here, ZQ = QH.Now(), ns.zoneQuests
    if not here then return (QH.Mine()), "where" end
    if type(here.key) ~= "number" or (ZQ.index and not ZQ.index[here.key]) then return (QH.Mine()), "none" end
    return { [here.key] = true }
end

-------------------------------------------------------------------------------
-- The ticks, pressed
-------------------------------------------------------------------------------
-- This zone on or off: either way the zones picked in the header are gone. On, it's all your quests there again (not
-- only those a link opened the log on).
function QH.SetHere(on)
    QR.hereOn = on and true or false
    QH.auto = false   -- (your own choice: no tab changes it)
    QR.filters.log.zone, QR.zoneState = nil, nil
    if on then QR.only, QR.onlyWords = nil, nil end
    QR.offset = 0
    pcall(QR.Refresh)
end
-- By zone on or off: off, the order your route goes.
function QH.SetByZone(on) QR.SetSort("log", on and "place" or "route") end
-- A zone picked in the header, or its Show all: This zone unticks.
function QH.Picked() QR.hereOn = false end

-- Puts back what Worth dropping put aside. word: the view whose What header was just picked in, which keeps that pick.
function QH.EndDrop(word)
    local was = QR.dropWas
    QR.dropOn, QR.dropWas = false, nil
    if not was then return end
    QR.hereOn, QR.zoneState, QR.only, QR.onlyWords = was.hereOn, was.zoneState, was.only, was.onlyWords
    QR.filters.log.zone = was.logZone
    if word ~= "log" then QR.filters.log.word = was.logWord end
    if word ~= "zones" then QR.filters.zones.word = was.zonesWord end
end
function QH.SetDrop(on)
    if on and not QR.dropOn then
        local log, zones = QR.filters.log, QR.filters.zones
        QR.dropWas = { hereOn = QR.hereOn, logZone = log.zone, zoneState = QR.zoneState, logWord = log.word, zonesWord = zones.word,
            only = QR.only, onlyWords = QR.onlyWords }
        QR.dropOn, QR.hereOn, QR.zoneState, QR.only, QR.onlyWords = true, false, nil, nil, nil
        log.zone = nil
        log.word, zones.word = { all = false, set = { drop = true } }, { all = false, set = { drop = true } }
    elseif not on and QR.dropOn then
        QH.EndDrop()
    end
    QR.offset = 0
    pcall(QR.Refresh)
end

-- The window opens (QR:Show): on the zone you're in; on certain quests, with nothing over them.
function QH.Opened(only)
    if QR.dropOn then QH.EndDrop() end
    QR.hereOn = only == nil and QH.OPENS_HERE
    QH.auto = only == nil
    QR.filters.log.zone, QR.zoneState = nil, nil
end
-- (26.53.150) Your quests have the zone you're working in at the top: This zone isn't ticked over them until you tick it. The
-- Zones view starts on the zone you're in, as it did.
QH.auto = false
function QH.Viewed(view)
    if QH.auto then QR.hereOn = view == "zones" and QH.OPENS_HERE end
end
-- Flow Quest Log on the quests to drop, and on all of them.
function QH.ShowDrop()
    local f = QR:Show()
    QH.SetDrop(true)
    return f
end
function QH.ShowAll()
    local f = QR:Show()
    QH.SetHere(false)
    return f
end

-- You're in another zone: the open window follows.
function QH.Follow()
    local f = QR._Frame()
    if not (f and f:IsShown()) then return end
    local here = QH.Now()
    if (here and here.key) == f.hereKey then return end
    if QR.hereOn then QR.offset = 0 end
    if QR.hereOn or QR.view == "log" then QR.Refresh() else QR.Paint() end
end
for _, event in ipairs({ "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
    ns:On(event, function()
        local f = QR._Frame()
        if f and f:IsShown() then ns.perf.Later(0.5, function() pcall(QH.Follow) end) end
    end)
end

-------------------------------------------------------------------------------
-- Drawn
-------------------------------------------------------------------------------
-- What each says goes in the panel at the window's foot, as everything here does.
local function says(b, lines)
    b:SetScript("OnEnter", function(self) QR.ShowDetails(lines(self)) end)
    b:SetScript("OnLeave", function() QR.ShowDetails(QR.DETAILS_HINT) end)
end
function QH.Build(f)
    f.here = ns.ui.Check(f, { onClick = function() QH.SetHere(not QR.hereOn) end })
    f.here:SetPoint("TOPLEFT", 8, QH.TICK_Y)
    says(f.here, function(self) return { "|cffffffff" .. tostring(self.label:GetText()) .. "|r", QH.HERE_TIP .. (QH.HERE_ALL[QR.view] or QH.HERE_ALL.log) } end)
    f.byZone = ns.ui.Check(f, { onClick = function() QH.SetByZone(not ns.questGroups.ByZone()) end })
    f.byZone:SetPoint("TOPLEFT", 8 + QH.HERE_W - QH.ZONE_W, QH.TICK_Y)
    says(f.byZone, function() return { "|cffffffffBy zone|r", QH.ZONE_TIP } end)
    f.drops = ns.ui.Check(f, { onClick = function() QH.SetDrop(not QR.dropOn) end })
    f.drops:SetPoint("TOPLEFT", 8 + QH.HERE_W + 4, QH.TICK_Y)
    says(f.drops, function(self) return { "|cffffffff" .. tostring(self.label:GetText()) .. "|r", (f.dropN or 0) > 0 and QH.DROP_TIP or QH.DROP_NONE } end)
    -- "12 here, 18 elsewhere: show all", and beside it how many the headers leave out.
    local b = CreateFrame("Button", nil, f)
    b:SetPoint("TOPLEFT", 10, -98)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT")
    b.text:SetTextColor(QR.LINK[1], QR.LINK[2], QR.LINK[3])
    b:SetSize(20, 12)
    b:SetScript("OnClick", function() if ns.questSearch.On() then ns.questSearch.Clear() else QH.SetHere(false) end end)
    says(b, function() return ns.questSearch.On() and { "|cffffffffClear the search|r", "Empties the box: the list is as it was, filters and all." } or { "|cffffffff" .. tostring(b.text:GetText()) .. "|r", QH.HERE_ALL[QR.dropOn and "log" or QR.view] or QH.HERE_ALL.log } end)
    b:HookScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    b:HookScript("OnLeave", function(self) self.text:SetTextColor(QR.LINK[1], QR.LINK[2], QR.LINK[3]) end)
    f.elsewhere = b
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetJustifyH("LEFT"); f.note:SetWordWrap(false)
end

-- The ticks, the link and the note. split: QH.Keep's; shown: how many rows are on the list, folded ones too.
function QH.Paint(f, split, shown)
    local here, view, of = QH.Now(), QR.view, split.of or #(f.list or {})
    local zones = view == "zones" and not QR.dropOn
    local why = split.why
    if zones and QR.hereOn then why = select(2, QH.Zones()) end
    f.hereKey = here and here.key
    f.here:Put(QH.TickWords({ name = here and here.name, on = QR.hereOn, why = why, view = view,
        picked = not QR.AllOn(QR.zoneState), drop = QR.dropOn }), view == "log" and QH.HERE_W - QH.ZONE_W - 4 or QH.HERE_W, QR.hereOn)
    f.byZone:SetShown(view == "log")
    f.byZone:Put("By zone", QH.ZONE_W, ns.questGroups.ByZone(), nil, not ns.questSearch.On())
    local n = f.dropN or 0
    f.drops:Put(QH.DropWords(n), QH.DROP_W, QR.dropOn, nil, n > 0)
    local link = QH.LinkWords(split)
    if zones and QR.hereOn and not why and select(2, QH.Mine()) > 1 then link = "Only this zone: show all your questing zones" end
    f.elsewhere.text:SetText(link or "")
    f.elsewhere:SetWidth(math.max(20, f.elsewhere.text:GetStringWidth() + 2))
    f.elsewhere:SetShown(link ~= nil)
    -- (In the Zones view the zones' own lines say it.)
    f.note:SetText((not zones and shown < of) and string.format("Showing %d of %d (the headers choose).", shown, of) or "")
    f.note:ClearAllPoints()
    if link then f.note:SetPoint("LEFT", f.elsewhere, "RIGHT", 12, 0) else f.note:SetPoint("TOPLEFT", 10, -98) end
    f.note:SetShown(QR.only == nil or QR.dropOn)
    QH.last = { view = view, hereOn = QR.hereOn, name = here and here.name, why = why, n = split.n, away = split.away, dropOn = QR.dropOn, shown = shown, of = of }
end

-------------------------------------------------------------------------------
-- For the diagnostics ("quest log")
-------------------------------------------------------------------------------
-- Pure: the headers' picks in words: "What: Do now; Lv: Above your level", or "none".
function QH.FilterWords(filters)
    local out = {}
    for _, col in ipairs(QR.COLS) do
        local st = filters and filters[col]
        if not QR.AllOn(st) then
            local names = {}
            for v in pairs(st.set) do
                names[#names + 1] = (col == "word" and QR.WordText(v)) or (col == "level" and QR.BANDS[v]) or (col == "badge" and QR.LINES[v])
                    or (col == "log" and QR.LOGS[v]) or (type(v) == "number" and ns.zoneQuests.NameOf(v)) or tostring(v)
            end
            table.sort(names)
            out[#out + 1] = QR.HEADS[col] .. ": " .. table.concat(names, ", ")
        end
    end
    return #out > 0 and table.concat(out, "; ") or "none"
end
function QH.Lines()
    local f, out, l = QR._Frame(), {}, QH.last
    if l then
        out[1] = string.format("Flow Quest Log: %s, on %s; This zone %s (%s%s); Worth dropping %s; sorted by %s; headers: %s; they hide %d of %d row(s)",
            f and f:IsShown() and "open" or "closed (as last seen)", l.view == "zones" and "Zones" or "Your quests", l.hereOn and "on" or "off",
            tostring(l.name or "not known"), (l.why and ", " .. (l.why == "none" and "nothing here: all shown" or "not known: all shown"))
                or (l.n and string.format(", %d here, %d elsewhere", l.n, l.away or 0)) or "",
            l.dropOn and "on" or "off", tostring(QR.sortBy[l.view]), QH.FilterWords(QR.filters[l.view]), l.of - l.shown, l.of)
    else
        out[1] = "Flow Quest Log: not opened this session"
    end
    if QR.only then
        local n = 0
        for _ in pairs(QR.only) do n = n + 1 end
        out[#out + 1] = string.format("  opened on %d certain quest(s)", n)
    end
    out[#out + 1] = ns.questSearch.DumpLine()
    -- What it would open on now: which quests count for this zone, and through what.
    local ok, rows = pcall(QR.Rows)
    if not ok then out[#out + 1] = "  its rows failed: " .. tostring(rows) return out end
    local here = QH.Now()
    local names, drops = {}, {}
    for _, r in ipairs(rows) do
        if here and QH.In(r, here.key) then names[#names + 1] = tostring(r.title) .. (QH.HereWords(r, here.key) and (" (" .. QH.HereWords(r, here.key) .. ")") or "") end
        if r.word == "drop" then drops[#drops + 1] = tostring(r.title) end
    end
    out[#out + 1] = string.format("  now: %s, %d of %d quest(s) here%s", here and here.name or "the zone isn't known", #names, #rows,
        #names > 0 and (": " .. ns.handIns.Names(names, QH.NAMED)) or "")
    out[#out + 1] = string.format("  worth dropping: %d%s", #drops, #drops > 0 and (": " .. ns.handIns.Names(drops, QH.NAMED)) or "")
    local okL, lean = pcall(ns.leanLog.Lines)
    for _, line in ipairs(okL and lean or { "  lean log failed: " .. tostring(lean) }) do out[#out + 1] = line end
    local okR, room = pcall(ns.logRoom.Lines)
    for _, line in ipairs(okR and room or { "  log room failed: " .. tostring(room) }) do out[#out + 1] = line end
    return out
end
