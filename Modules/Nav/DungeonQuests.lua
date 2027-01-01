-------------------------------------------------------------------------------
-- Flow - Nav/DungeonQuests.lua
-- A dungeon's quests, one row each, in its menu (0.35.426).
--
-- "I'd like to be able to see each of the quests ... an icon next to each
-- one that's like check mark for complete ... an icon for ones that we don't
-- have, and icons for ones that we're on but are not complete ... it should
-- be very clear to me which quests I can get, which ones I can't, which ones
-- I don't have the prerequisites for, and it should be telling me what the
-- next step is to get that ... Maybe I even have to do the instance first
-- ... but I need to know why."
--
-- The dungeon's menu had its quests as lines of a tooltip, and only the ones
-- of this run: the ones you'd done, couldn't do or weren't ready for were
-- numbers ("2 more next run", "Not for you (1)"). Here every quest Flow knows
-- for the dungeon is a row:
--   icon   what it is for you (DQ.Kind): done, ready to hand in, in your log,
--          to pick up, to pick up after other quests, starts inside, later,
--          not for you
--   name and level
--   hover  what it asks, who gives it and where, and the next thing to do to
--          get it (or why you can't)
--   click  a quest you can go and get: your waypoint goes to its giver (or
--          to the giver of the first quest of its chain)
-- Also the level range of a dungeon's quests, for the Dungeons list.
--
-- Reading only: the states come from Dungeons.lua (D.State), which reads
-- Questie. Nothing here is on the route.
-------------------------------------------------------------------------------

local _, ns = ...
local DQ = {}
ns.dungeonQuests = DQ

-- The game's own pictures (the ready check's, and the quest marks NPCs wear).
DQ.ICONS = {
    done = "Interface\\RaidFrame\\ReadyCheck-Ready",
    complete = "Interface\\GossipFrame\\ActiveQuestIcon",
    on = "Interface\\GossipFrame\\IncompleteQuestIcon",
    get = "Interface\\GossipFrame\\AvailableQuestIcon",
    chain = "Interface\\GossipFrame\\AvailableQuestIcon",
    inside = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    unknown = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    later = "Interface\\RaidFrame\\ReadyCheck-Waiting",
    cant = "Interface\\RaidFrame\\ReadyCheck-NotReady",
}
-- The order of the rows, and each kind in a few words.
DQ.ORDER = { "complete", "on", "get", "chain", "inside", "unknown", "later", "cant", "done" }
DQ.WORDS = {
    done = "Done", complete = "In your log: ready to hand in", on = "In your log", get = "To pick up",
    chain = "To pick up, after other quests", inside = "Starts inside the dungeon", unknown = "Flow doesn't know who gives it",
    later = "Not yet", cant = "Not for you",
}

-- Pure: what a dungeon quest is for you.
--   e: { state, info, level, fits } as Dungeons.lua has it (D.State, D.Fit); complete: it's in your log and finished;
--   level: yours; above: how many levels over you still count for this run
function DQ.Kind(e, complete, level, above)
    local s = e and e.state
    if s == "done" then return "done" end
    if s == "ready" then return complete and "complete" or "on" end
    if s == "notforyou" then return "cant" end
    if s == "nextrun" or s == "toolong" then return "later" end
    if level and ns.dungeons.EntryHigh(e, level, above) then return "later" end
    if s == "unlock" then return "chain" end
    if s == "inside" or s == "followup" then return "inside" end
    if s == "pickup" then return "get" end
    if s == "unknown" then return "unknown" end
    return "later"
end

-- (26.52.74) Pure: who gives a quest, where each thing it needs is, and who takes it, in lines. "We just went here to do
-- [Vorrel's Revenge] ... I'm like supposed to get the wedding ring from Vorrel, and we saw him down here, but we don't
-- know how we actually get the ring": he gives the quest in the Graveyard, the ring is on Nancy Vishas in Alterac
-- Mountains, and Flow only said "It starts inside the dungeon". parts: D.QuestParts.
-- -> lines, and where it's done when none of it is in the dungeon ("Nancy Vishas, Alterac Mountains"; else nil)
function DQ.PartLines(parts)
    if not parts then return {}, nil end
    local DG, out = ns.dungeonWings, {}
    local function at(p)
        if p.inside then return p.wing and (", in " .. DG.Words({ p.wing })) or ", in here" end
        return p.zone and (", " .. p.zone) or ""
    end
    local function names(list)
        local said, seen, more = {}, {}, 0
        for _, p in ipairs(list) do
            local text = p.name .. (p.elite and " (elite)" or "") .. at(p)
            if not seen[text] then
                seen[text] = true
                if #said < 2 then said[#said + 1] = text else more = more + 1 end
            end
        end
        return table.concat(said, "; ") .. (more > 0 and string.format("; and %d more", more) or "")
    end
    if parts.giver then
        out[1] = (parts.giver.inside and "You take it in there, from " or "From ") .. parts.giver.name .. (parts.giver.inside and not parts.giver.wing and "" or at(parts.giver)) .. "."
    elseif parts.item then
        out[1] = "It starts from " .. parts.item .. (#(parts.drops or {}) > 0 and (": " .. names(parts.drops)) or "") .. "."
    end
    local outside, inside = {}, false
    for _, n in ipairs(parts.needs or {}) do
        local here, away = {}, {}
        for _, p in ipairs(n.from) do table.insert(p.inside and here or away, p) end
        local what = n.what and (n.what .. ": ") or ""
        if #here > 0 then
            inside = true
            out[#out + 1] = what .. names(here) .. "."
        elseif #away > 0 then
            for _, p in ipairs(away) do outside[#outside + 1] = p end
            out[#out + 1] = what .. "not in here: " .. names(away) .. "."
        end
    end
    if parts.ender then out[#out + 1] = "Then hand it in to " .. parts.ender.name .. at(parts.ender) .. "." end
    local first = not inside and outside[1] or nil
    return out, first and (first.name .. at(first)) or nil
end
-- A quest's, read from Questie once each time the runs are worked out. -> lines, elsewhere, parts
local read, readGen = {}, nil
function DQ.Parts(id)
    local gen = ns.dungeons.gen or 0
    if readGen ~= gen then read, readGen = {}, gen end
    if read[id] == nil then
        local ok, parts = pcall(ns.dungeons.QuestParts, id)
        if not ok then ns:Log("dungeon", "quest " .. tostring(id) .. "'s parts: " .. tostring(parts)) parts = nil end
        read[id] = parts or false
    end
    local lines, away = DQ.PartLines(read[id] or nil)
    return lines, away, read[id] or nil
end

-- Pure: the next thing to do for it, in a line or two.
--   who: { giver, zone, item } (D.QuestInfo of the quest); stepInfo(id) -> the same for a quest of its chain
--   lines, away: DQ.PartLines' (optional)
function DQ.Next(e, kind, who, stepInfo, level, lines, away)
    if lines and #lines > 0 and (kind == "on" or (kind == "inside" and e.state ~= "followup") or (away and kind ~= "done")) then
        local out = DQ.Next(e, kind, who, stepInfo, level)
        if kind == "on" then out = { away and "In your quest log: what it asks for is outside the dungeon." or "In your quest log: do it in here." }
        elseif kind == "inside" then out = { "It starts inside the dungeon: nothing to do before you go in." } end
        for _, l in ipairs(lines) do out[#out + 1] = l end
        return out
    end
    who = who or {}
    local from = who.giver and (who.giver .. (who.zone and (", " .. who.zone) or "")) or (who.item and "an item that starts it") or "its giver"
    if kind == "done" then return { "You've handed it in." } end
    if kind == "complete" then return { e.had and ns.questHeld.Line(e.had, e.id) or "Finished: hand it in." } end
    if kind == "on" then return { "In your quest log: its objectives are inside the dungeon." } end
    if kind == "get" then return { "Next: pick it up from " .. from .. "." } end
    if kind == "chain" then
        local out, n = {}, 0
        for _, st in ipairs(type(e.info) == "table" and e.info or {}) do
            n = n + 1
            local i = stepInfo and stepInfo(st.id) or {}
            local name = st.name or i.name or ("quest " .. tostring(st.id))
            if st.handIn then
                out[#out + 1] = string.format("%d. Hand in %s (finished, in your log).", n, name)
            elseif st.inLog then
                out[#out + 1] = string.format("%d. Finish %s (in your log).", n, name)
            else
                out[#out + 1] = string.format("%d. %s%s%s", n, name, st.level and string.format(" (%d)", st.level) or "",
                    i.giver and (": from " .. i.giver .. (i.zone and (", " .. i.zone) or "")) or "")
            end
        end
        table.insert(out, 1, string.format("It opens after %s:", n == 1 and "another quest" or (n .. " other quests")))
        out[#out + 1] = string.format("%d. Then pick it up from %s.", n + 1, from)
        return out
    end
    if kind == "inside" then
        if e.state == "followup" then return { "It opens during the run: after an earlier part, from someone at the entrance or inside." } end
        return { "It starts inside the dungeon (someone in there, or an item that drops there): nothing to do before you go in." }
    end
    if kind == "unknown" then return { "The quest data doesn't say who gives it, or where. Someone in your group may be able to share it." } end
    if kind == "cant" then return { "You can't take it: " .. tostring(e.info or "it isn't for you") .. "." } end
    -- later
    if e.state == "toolong" then
        return { "Left out: " .. tostring(e.info or "a long chain of other quests comes first") .. ".",
                 "\"Only this dungeon\" (its menu, with Ctrl held) takes chains twice as long." }
    end
    if e.state == "nextrun" then
        local why = tostring(e.info or "an earlier part comes first")
        if why == "after an earlier part" then
            return { "Not this run: an earlier part of this dungeon's own chain has to be done inside and handed in first." }
        end
        return { "Not yet: " .. why .. "." }
    end
    if e.fitWords then return { "Not yet: " .. e.fitWords .. "." } end   -- (26.52.43: the dungeon is above you)
    if level and (e.level or 0) > level then
        return { string.format("A level %d quest: too far above you for this run (you're %d).", e.level, level) }
    end
    return { "Not yet." }
end

-- Pure: the level range of a list of quests: "13-16", "15", or nil.
function DQ.Levels(list)
    local lo, hi
    for _, e in ipairs(list or {}) do
        local lv = tonumber(e.level)
        if lv and lv > 0 then
            if not lo or lv < lo then lo = lv end
            if not hi or lv > hi then hi = lv end
        end
    end
    if not lo then return nil end
    return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end

-- Pure: the rows' order: by kind (DQ.ORDER), then level, then name.
function DQ.Sort(rows)
    local rank = {}
    for i, k in ipairs(DQ.ORDER) do rank[k] = i end
    table.sort(rows, function(a, b)
        local ra, rb = rank[a.kind] or 99, rank[b.kind] or 99
        if ra ~= rb then return ra < rb end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return rows
end

-- Pure: how many of each kind: "2 done, 1 in your log, 3 to get, 1 not for you".
function DQ.Tally(rows)
    local n = {}
    for _, r in ipairs(rows or {}) do n[r.kind] = (n[r.kind] or 0) + 1 end
    local parts = {}
    local function add(count, words) if count > 0 then parts[#parts + 1] = count .. " " .. words end end
    add(n.done or 0, "done")
    add((n.on or 0) + (n.complete or 0), "in your log")
    add((n.get or 0) + (n.chain or 0), "to get")
    add(n.inside or 0, "inside")
    add(n.unknown or 0, "with a giver Flow doesn't know")
    add(n.later or 0, "not yet")
    add(n.cant or 0, "not for you")
    return table.concat(parts, ", ")
end

local function icon(kind)
    return "|T" .. (DQ.ICONS[kind] or DQ.ICONS.later) .. ":14:14:0:0|t "
end
DQ.Icon = icon


-- Pure: can this quest be shared with a group member? flags: the game's quest
-- flags as Questie has them; 8 is "sharable". nil: not known.
DQ.SHARE_FLAG = 8
function DQ.Shareable(flags)
    if type(flags) ~= "number" or not (bit and bit.band) then return nil end
    return bit.band(flags, DQ.SHARE_FLAG) ~= 0
end
-- Pure: the hover's line about sharing, for a quest of this kind. Only where
-- it changes what you do: one to pick up (someone can share it instead), one
-- you're on (you can share it). A quest after others can't be taken shared.
function DQ.ShareLine(kind, shareable)
    if shareable == nil then return nil end
    if kind == "get" then
        return shareable and "Shareable (so Questie says): a group member who has it can share it with you, so you needn't fetch it."
            or "Not shareable (so Questie says): you have to pick it up yourself."
    elseif kind == "on" or kind == "complete" then
        return shareable and "Shareable (so Questie says): you can share it with your group." or nil
    elseif kind == "chain" then
        return "The quests before it have to be done by you: it can't be taken shared without them."
    end
    return nil
end
DQ.SHARE_MARK = "  |cff66ccffshare|r"

-- A run's quests as rows: { { id, name, level, kind, lines = { the hover }, point = where to go for it } }.
function DQ.Rows(run)
    local D = ns.dungeons
    local level = UnitLevel("player")
    local fin, had = ns.questHeld.Finished()
    local rows = {}
    for _, e in ipairs(run and run.list or {}) do
        local kind = DQ.Kind(e, fin[e.id], level, D.LEVEL_ABOVE)
        e.had = had[e.id]
        local who = D.QuestInfo(e.id)
        local lines = { string.format("%s%s", tostring(e.name or who.name or ("quest " .. tostring(e.id))), e.level and string.format(" (level %d)", e.level) or ""),
                        DQ.WORDS[kind] or "" }
        local asks = D.QuestText and D.QuestText(e.id)
        if asks and asks ~= "" then lines[#lines + 1] = asks end
        local parts, away = DQ.Parts(e.id)
        for _, l in ipairs(DQ.Next(e, kind, who, D.QuestInfo, level, parts, away)) do lines[#lines + 1] = l end
        local gives = D.GivesLine(e.gives, e.others)
        if gives then lines[#lines + 1] = gives .. "." end   -- (26.52.39: a quest over several wings)
        -- Where to go for it: its giver, or the giver of the first quest of its chain you don't have.
        local goFor
        if kind == "get" then goFor = e.id
        elseif kind == "chain" then
            for _, st in ipairs(type(e.info) == "table" and e.info or {}) do
                if not st.inLog then goFor = st.id break end
            end
        end
        local point = goFor and D.GiverPoint and D.GiverPoint(goFor) or nil
        -- (0.35.495: "it would be really nice if it showed me what quests were shareable.")
        local share = DQ.Shareable(D.QuestFlags and D.QuestFlags(e.id))
        local shareLine = DQ.ShareLine(kind, share)
        if shareLine then lines[#lines + 1] = shareLine end
        if point then lines[#lines + 1] = "Click: your waypoint goes to who gives " .. (goFor == e.id and "it" or "the first of those") .. "." end
        rows[#rows + 1] = { id = e.id, name = e.name or who.name, level = e.level, kind = kind, lines = lines, point = point, goFor = goFor,
            share = (share == true and (kind == "get" or kind == "on" or kind == "complete")) or nil }
    end
    return DQ.Sort(rows)
end

-- The rows as entries of the dungeon's menu.
function DQ.Items(run)
    local items = {}
    local ok, rows = pcall(DQ.Rows, run)
    if not ok then
        ns:Log("quests", "dungeon quest list failed: " .. tostring(rows))
        return items, {}
    end
    for _, r in ipairs(rows) do
        local dim = (r.kind == "done" or r.kind == "cant" or r.kind == "later")
        local text = icon(r.kind) .. (dim and "|cff999999" or "") .. tostring(r.name or "?") .. (dim and "|r" or "")
            .. (r.level and ("  |cff888888" .. r.level .. "|r") or "") .. (r.share and DQ.SHARE_MARK or "")
        items[#items + 1] = { text = text, stay = true, tipLines = r.lines, quest = r.id, kind = r.kind, share = r.share,
            func = function()
                if r.point and ns.waypoint then
                    local who = ns.dungeons.QuestInfo(r.goFor)
                    ns.waypoint:Set(r.point.map, r.point.x, r.point.y, (who.giver or "Quest giver") .. ": " .. tostring(who.name or r.name))
                end
            end }
    end
    return items, rows
end

-- /flow dungeonquests: the quests of each dungeon at your level, with what each is for you.
function DQ.Lines()
    local D = ns.dungeons
    local out = { "Flow: dungeon quests (every quest Flow knows for each dungeon at your level):" }
    local runs = D and D:Available() and D:Runs()
    if not runs then out[#out + 1] = "  not read yet (or no Questie)"; return out end
    for _, run in ipairs(runs) do   -- (0.35.929: every one; it stopped at 6)
        local ok, rows = pcall(DQ.Rows, run)
        out[#out + 1] = string.format("  %s (quests level %s): %s", tostring(run.name), DQ.Levels(run.list) or "?", ok and DQ.Tally(rows) or ("failed: " .. tostring(rows)))
        for _, r in ipairs(ok and rows or {}) do
            out[#out + 1] = string.format("    [%s] %s (%s) [%s]%s flags %s: %s", r.kind, tostring(r.name), tostring(r.level), tostring(r.id), r.share and " shareable" or "",
                tostring(D.QuestFlags and D.QuestFlags(r.id)), tostring(r.lines[#r.lines - (r.point and 1 or 0)]))
        end
    end
    return out
end
ns.commands.dungeonquests = function() for _, l in ipairs(DQ.Lines()) do print(l) end end
