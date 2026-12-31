-------------------------------------------------------------------------------
-- Flow - Gear/TipLines.lua
-- What an item's tooltip says, for every rule that reads one (moved out of Analyzers.lua, 26.52.80).
--
-- "It looks like the apothecary gloves no longer show the herbalism icon. I thought we said that we were
-- going to show that, so that way we knew why it was keeping it in our bag." On 27 Dec at 14:21 the gloves
-- were kept for "an effect Flow can't score (Equip: Increased Herbalism +2.)", read from their own link, and
-- not for "+2 Herbalism", read from their item number: two tooltips of one thing, and the second had been
-- read before the game had all of it. A tooltip was kept for the whole session at its first read, whole or
-- not, so every rule that asked for it again got the half one until the next reload (then it was right).
--
-- Now a tooltip is kept only when it's whole:
--   * the game has the item's data, no line says "Retrieving item information", and gear says more than its
--     name. One that isn't is asked of the game, handed out as it is, and read again the next time;
--   * when the game sends the rest (the item's data, or a line of a tooltip read before: an "Equip:" line is a
--     spell's words, which come on their own), it's read again. If it says something else now, whatever was
--     worked out from the half one is forgotten: the verdicts on your bags, and every "tipReadAgain";
--   * gear is read a second time a few seconds after its first, whatever the game says or doesn't.
--
--   local lines, whole = ns.gear:TooltipLines(link)         -- { { left, right } }, false while it isn't whole
--   ns:Register("tipReadAgain", key, function(id) ... end)  -- forget what you kept from this item's tooltip
-------------------------------------------------------------------------------

local _, ns = ...
local G = ns.gear

G.TIP_WAIT = 0.3      -- seconds after the last one arrives before the verdicts are forgotten (a login sends many)
G.TIP_AGAIN = 5       -- times one tooltip is read again because the game sent more
G.TIP_CHECK = 8       -- seconds after gear is first read that it's read once more
G.TIP_EACH = 6        -- of those, this many at a time (26.53.85: it was 25, 10 ms in one frame, a pull's once)
G.TIP_NEXT = 2        -- seconds between two such lots

local kept = {}       -- [link] = its lines, whole
local seen = {}       -- [link] = { lines, whole, why, half = times it wasn't whole, again = times read again, id }
local byId = {}       -- [item ID] = { [link] = true }
local byData = {}     -- [the game's number for a tooltip it handed out] = link

-- Pure: is a tooltip whole? -> true, or false and why.
--   lines: { { left, right } }; loaded: the game has the item's data (nil: it can't say); gear: it's worn
function G.TipWhole(lines, loaded, gear, retrieving)
    if loaded == false then return false, "the game hadn't sent the item yet" end
    local n = 0
    for _, l in ipairs(lines or {}) do
        local text = l.left
        if type(text) == "string" and text ~= "" then
            if text:find(retrieving or "Retrieving item information", 1, true) then return false, "it said \"Retrieving item information\"" end
            n = n + 1
        end
    end
    if n == 0 then return false, "it was empty" end
    if gear and n < 2 then return false, "only its name" end
    return true
end
-- Pure: a tooltip's words, to tell whether it changed.
function G.TipWords(lines)
    local out = {}
    for _, l in ipairs(lines or {}) do out[#out + 1] = tostring(l.left) .. "\t" .. tostring(l.right) end
    return table.concat(out, "\n")
end

-- The one place that asks the game (the tests stand in for it).
-- -> lines, loaded (nil: not known), gear, the game's number for this tooltip
local scanner
function G.ReadTip(link)
    local lines, data = {}, nil
    if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
        data = C_TooltipInfo.GetHyperlink(link)
        for _, l in ipairs(data and data.lines or {}) do
            lines[#lines + 1] = { left = l.leftText or "", right = l.rightText or "" }
        end
    else
        if not scanner then
            scanner = CreateFrame("GameTooltip", "FlowScanTooltip", nil, "GameTooltipTemplate")
        end
        scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanner:ClearLines()
        scanner:SetHyperlink(link)
        for i = 1, scanner:NumLines() do
            local l = _G["FlowScanTooltipTextLeft" .. i]
            local r = _G["FlowScanTooltipTextRight" .. i]
            lines[#lines + 1] = { left = l and l:GetText() or "", right = r and r:GetText() or "" }
        end
    end
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local loaded, gear
    if id then
        local CI = C_Item
        if CI and CI.IsItemDataCachedByID then
            local ok, yes = pcall(CI.IsItemDataCachedByID, id)
            if ok and type(yes) == "boolean" then loaded = yes end
        end
        if loaded == nil then
            local ok, name = pcall((CI and CI.GetItemInfo) or GetItemInfo, id)
            if ok then loaded = name ~= nil end
        end
        local instant = (CI and CI.GetItemInfoInstant) or GetItemInfoInstant
        if instant then
            local ok, _, _, _, _, _, class = pcall(instant, id)
            gear = ok and (class == 2 or class == 4) or false
        end
    end
    return lines, loaded, gear, data and data.dataInstanceID or nil
end
-- Asks the game for an item's data.
function G.AskItem(id)
    if id and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- Gear read for the first time: once more later.
local queue, queued = {}, nil
local function checkSoon(secs)
    if queued then return end
    queued = true
    ns.perf.Later(secs or G.TIP_CHECK, G.TipDue)
end
-- Their time has come; in a fight they wait again. -> true: read
function G.TipDue()
    queued = nil
    if ns.InFight() then checkSoon() return false end
    G.TipCheck()
    return true
end
function G.TipCheck()
    local n = 0
    while #queue > 0 and n < G.TIP_EACH do
        n = n + 1
        G.TipAgain(table.remove(queue), "read once more")
    end
    if #queue > 0 then checkSoon(G.TIP_NEXT) end
    return n
end

local function read(link)
    local lines, loaded, gear, data = G.ReadTip(link)
    local whole, why = G.TipWhole(lines, loaded, gear, RETRIEVING_ITEM_INFO)
    local id = tonumber(tostring(link):match("item:(%d+)"))
    local s = seen[link]
    if not s then
        s = { half = 0, again = 0, id = id }; seen[link] = s
        if gear then queue[#queue + 1] = link; checkSoon() end
    end
    s.lines, s.whole = lines, whole
    if not whole then s.half, s.why = s.half + 1, why end
    if id then byId[id] = byId[id] or {}; byId[id][link] = true end
    if data then
        if s.data then byData[s.data] = nil end
        s.data = data
        byData[data] = link
    end
    kept[link] = whole and lines or nil
    if not whole and s.half == 1 then G.AskItem(id) end
    return lines, whole
end

-- Returns { {left = "...", right = "..."}, ... }, and whether that's the whole tooltip.
function G:TooltipLines(link)
    if kept[link] then return kept[link], true end
    if link == nil then return {}, false end
    return read(link)
end

local waiting
local function forgetSoon()
    if waiting then return end
    waiting = true
    C_Timer.After(G.TIP_WAIT, function()
        waiting = nil
        if ns.disposition then ns.disposition:Invalidate() end
        if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    end)
end
-- The game sent more of a tooltip read before: read again. -> true when it says something else now.
--   why: what had it read again, for the log
function G.TipAgain(link, why)
    local s = seen[link]
    if not s or s.again >= G.TIP_AGAIN then return false end
    s.again = s.again + 1
    local was, n = G.TipWords(s.lines), #(s.lines or {})
    local lines, whole = read(link)
    if G.TipWords(lines) == was then return false end
    s.late = why or "?"
    ns:Log("gear", string.format("the tooltip of %s came whole late (%s): %d line(s) read first, %d now%s", tostring(link), s.late, n, #lines, whole and "" or " (still not whole)"))
    for _, fn in ns:Each("tipReadAgain") do pcall(fn, s.id) end
    forgetSoon()
    return true
end
-- An item's data arrived: each tooltip of it that wasn't whole.
function G.ItemArrived(id)
    local n = 0
    for link in pairs(id and byId[id] or {}) do
        if not seen[link].whole and G.TipAgain(link, "item data") then n = n + 1 end
    end
    return n
end
ns:On("GET_ITEM_INFO_RECEIVED", function(id) G.ItemArrived(id) end)
-- (data: the number the game gave the tooltip it has more of; one Flow never read isn't in the list.)
function G.TipNews(data)
    local link = data and byData[data]
    if link then G.TipAgain(link, "the tooltip's own news") end
end
ns:On("TOOLTIP_DATA_UPDATE", function(data) G.TipNews(data) end)

-- What was read of a link's tooltip (for the diagnostics, the tests): { lines, whole, why, half, again } or nil.
function G.TipSeen(link) return seen[link] end
function G.TipForget(link)
    local s = seen[link]
    if not s then return end
    if s.data then byData[s.data] = nil end
    if s.id and byId[s.id] then byId[s.id][link] = nil end
    seen[link], kept[link] = nil, nil
end

-- Pure: one kept piece's line. s: G.TipSeen's; rule: what keeps it
function G.TipLine(link, rule, s)
    if not s then return string.format("  %s {%s}: its tooltip wasn't read", tostring(link), tostring(rule)) end
    local said = {}
    for _, l in ipairs(s.lines or {}) do
        local t = type(l.left) == "string" and l.left or ""
        -- (26.53.11: and what it asks of you: "Servomechanic Sledgehammer requires engineering" wasn't in a save.)
        if t:find("^Equip:") or t:find("^Use:") or t:find("^Chance on hit:") or t:find("^Requires ") then said[#said + 1] = t end
    end
    return string.format("  %s {%s}: %d line(s), %s%s%s; %s", tostring(link), tostring(rule), #(s.lines or {}),
        s.whole and "whole" or ("NOT whole: " .. tostring(s.why)),
        s.whole and s.half > 0 and string.format(" (not at first, %d time(s): %s)", s.half, tostring(s.why)) or "",
        s.late and string.format(", more came later (%s)", s.late) or "",
        #said > 0 and table.concat(said, " | ") or "no Equip, Use or Requires line")
end
-- The diagnostics: what was read of each kept piece of gear in your bags, by its link and by its item number.
function G.TipReport()
    local out, half, all = {}, 0, 0
    for _, s in pairs(seen) do
        all = all + 1
        if not s.whole then half = half + 1 end
    end
    out[1] = string.format("item tooltips read: %d, not whole now: %d. Kept gear in your bags:", all, half)
    local D = ns.disposition
    if not (D and D.EachBagItem) then return out end
    D:EachBagItem(function(bag, slot, link)
        local v = D:Decide(bag, slot, link)
        if not (v and v.action == "keep" and v.item and v.item.gear) then return end
        out[#out + 1] = G.TipLine(link, v.rule, seen[link])
        local num = "item:" .. tostring(v.item.id)
        if seen[num] and G.TipWords(seen[num].lines) ~= G.TipWords(seen[link] and seen[link].lines) then
            out[#out + 1] = "  by its number, read apart:" .. G.TipLine(num, v.rule, seen[num])
        end
    end)
    return out
end
