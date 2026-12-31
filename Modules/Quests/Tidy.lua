-------------------------------------------------------------------------------
-- Flow - Quests/Tidy.lua
-- The tidy list: what to do about a full quest log and the quest things you hold (0.35.950).
--
-- "I have probably somewhere between 10 and 20 quest items again ... I don't know if I need to clear
-- those or go turn them in, but I'm getting lots of quests and lots of zones, and it's just getting very
-- messy ... do a full setup optimization between the items in my bank and my bags and my quests, and
-- just kind of figure out what I should do." (A level 35 druid, 29 quests in the log, a route of one step.)
--
-- What the saved data of that morning showed:
--   * The route was one step because a custom route (one dungeon run) was in force: 7 of 160 steps were
--     kept. Every other quest read "not on your route now (outside your zones?)".
--   * 13 quests had been taken from a dungeon group in 21 minutes (QuestShare.lua now chooses).
--   * Finished quests read unfinished: what they ask for lay in the bank.
--   * The "parked" list in the diagnostics named 12 item numbers; four of those items were owned.
--
-- So one list, for this character now, from what Flow Quest Log already works out (QuestReview.lua):
--   hand in   finished quests (and those whose things wait in your bank), who takes each and where
--   can't place   quests Flow has no step for, with what your quest log says
--   could drop    unfinished ones only, with the reason, and what dropping frees
--   quest things  every quest item you hold, in your bags and in your bank, with how many, and the
--                 quest each waits for
-- /flow tidy prints all four and opens Flow Quest Log on the first three (its Drop button asks first); in the
-- window itself those to drop are its "Worth dropping" tick (26.52.91, QuestHere.lua: it had a Tidy up button); the diagnostics carry the same lines ("--- tidy").
-- Flow never abandons a quest or destroys a thing by itself.
--
-- (26.52.13) "It shows that I have 5 quests. It says that are finished ... 4 you could drop. Why would I drop
-- quests that are complete?" One line of Flow Improvements held two lists of different quests, and the five
-- weren't forgotten: they are handed in across the sea and waited behind the zeppelin. Now a finished quest that
-- waits for a crossing says so here and on the crossing's step, and isn't in Flow Improvements; one with no way
-- onto your route is, with the reason (HandIns.lua); and the unfinished ones you could drop are a line of their
-- own, only while your quest log is nearly full.
-------------------------------------------------------------------------------

local _, ns = ...
local T = {}
ns.tidy = T

T.ORDER = { "handin", "stuck", "drop" }
T.HEAD = {
    handin = "Ready to hand in",
    stuck = "Flow can't place (your quest log says how)",
    drop = "Could drop (unfinished)",
}
T.NAMED = 4   -- quests named in a line of Flow Improvements

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the quest things you hold. quests: { { id, title, complete, items = { [itemID] = true } } }
-- (QuestBags.lua, QG.Quests); bags(id), bank(id) -> how many; nameOf(id) -> its name.
--   -> { { id, name, bags, bank, quest, title } }, by quest then name. A thing two quests ask for is
--      listed once, under the finished one first.
function T.Held(quests, bags, bank, nameOf)
    local out, at = {}, {}
    for _, q in ipairs(quests or {}) do
        for id in pairs(q.items or {}) do
            local inBags, inBank = tonumber(bags and bags(id)) or 0, tonumber(bank and bank(id)) or 0
            if inBags + inBank > 0 then
                local e = at[id]
                if not e then
                    e = { id = id, name = nameOf and nameOf(id) or ns.itemName.Say(id), bags = inBags, bank = inBank }
                    at[id] = e
                    out[#out + 1] = e
                end
                if not e.quest or (q.complete and not e.complete) then e.quest, e.title, e.complete = q.id, q.title, q.complete end
            end
        end
    end
    table.sort(out, function(a, b)
        if tostring(a.title) ~= tostring(b.title) then return tostring(a.title) < tostring(b.title) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- Pure: a quest's things, from T.Held's list: { [questID] = { entries } }.
function T.ByQuest(held)
    local by = {}
    for _, e in ipairs(held or {}) do
        if e.quest then
            by[e.quest] = by[e.quest] or {}
            table.insert(by[e.quest], e)
        end
    end
    return by
end

-- Pure: "6 x Cracked Sentry Core" for a count and a name.
local function label(n, name) return string.format("%d x %s", n, tostring(name)) end

-- Pure: the things of a quest that lie in your bank, in words: "6 x Cracked Sentry Core, 1 x Warsong Oil", or nil.
function T.BankWords(list)
    local parts = {}
    for _, e in ipairs(list or {}) do if (e.bank or 0) > 0 then parts[#parts + 1] = label(e.bank, e.name) end end
    return #parts > 0 and table.concat(parts, ", ") or nil
end

-- Pure: what dropping a quest frees. list: its things (T.ByQuest); bagSlots: the bag slots they hold.
function T.Frees(list, bagSlots)
    local inBank, inBags = 0, 0
    for _, e in ipairs(list or {}) do
        if (e.bank or 0) > 0 then inBank = inBank + 1 end
        if (e.bags or 0) > 0 then inBags = inBags + 1 end
    end
    local s = "frees a quest log slot"
    if inBank + inBags == 0 then return s end
    local parts = {}
    if inBags > 0 then parts[#parts + 1] = string.format("%d bag slot(s)", math.max(bagSlots or 0, inBags)) end
    if inBank > 0 then parts[#parts + 1] = string.format("%d kind(s) in your bank", inBank) end
    return s .. "; its things (" .. table.concat(parts, ", ") .. ") are then yours to destroy"
end

-- Pure: which part of the list a quest's row belongs in: "handin" | "drop" | "stuck" | nil (nothing to tidy).
-- r: Flow Quest Log's row (QR.Rows).
function T.Kind(r)
    if type(r) ~= "table" then return nil end
    if r.complete or r.parked or r.had then return "handin" end
    if r.word == "drop" then return "drop" end
    if not r.placed and not r.dungeon and not r.battleground then return "stuck" end
    return nil
end

-- Pure: the list. rows: QR.Rows'; held: T.Held's; ctx: { objectives(id) -> { "0/3 Mark of Honor" },
-- bagSlots = { [questID] = n }, aside (your custom route's words, when it's in force), asideN (the steps
-- it sets aside), free, max (quest log slots), leftovers ({ { name, count } }: quest things no quest wants) }
--   -> { handin = { entry }, stuck = ..., drop = ..., items = held, quests = n, ... }
--   entry = { id, title, level, text (one line), frees, row }
function T.Build(rows, held, ctx)
    ctx = ctx or {}
    local b = { handin = {}, stuck = {}, drop = {}, items = held or {}, quests = #(rows or {}),
                aside = ctx.aside, asideN = ctx.asideN, free = ctx.free, max = ctx.max, leftovers = ctx.leftovers or {} }
    local by = T.ByQuest(held)
    for _, r in ipairs(rows or {}) do
        local kind = T.Kind(r)
        if kind then
            local mine = by[r.id]
            local e = { id = r.id, title = r.title, level = r.level, row = r, short = r.short,
                        stand = r.stand, standWhy = r.standWhy, over = r.over }
            if kind == "handin" then
                local to = type(r.handTo) == "string" and (" to " .. r.handTo .. (r.handZone and (", " .. tostring(r.handZone)) or "")) or ""
                local bank = T.BankWords(mine)
                e.text = tostring(r.title) .. ": hand in" .. to
                    .. (to == "" and " (Flow has no place for its hand-in: your quest log says who)" or "")
                    .. (bank and (ctx.skipped and ctx.skipped(r.id) and ("; " .. bank .. " in your bank, and " .. ns.bankFetch.SKIPPED)
                        or "; first take " .. bank .. " out of your bank") or "")
                    .. ((r.modeWhy and not r.onRoute) and ("; " .. r.modeWhy) or (r.aside and not r.onRoute) and ("; " .. (r.aside == ns.focus.PROFS and r.aside or ns.routeMode.Ask("asideBy", r.aside) or "your custom route") .. " leaves it out")
                        or (r.standWhy and not r.onRoute and ("; " .. r.standWhy)) or "")
            elseif kind == "drop" then
                e.frees = T.Frees(mine, ctx.bagSlots and ctx.bagSlots[r.id])
                e.text = string.format("%s%s: %s. Dropping it %s.", tostring(r.title), r.level and string.format(" (%d)", r.level) or "",
                    tostring(r.why), e.frees)
            else
                local texts = ctx.objectives and ctx.objectives(r.id) or {}
                e.text = tostring(r.title) .. ": " .. (#texts > 0 and table.concat(texts, ", ") or "no objective Flow can read")
            end
            table.insert(b[kind], e)
        end
    end
    for _, k in ipairs(T.ORDER) do
        table.sort(b[k], function(x, y)
            if (x.level or 0) ~= (y.level or 0) then return (x.level or 0) < (y.level or 0) end
            return tostring(x.title) < tostring(y.title)
        end)
    end
    return b
end

-- Pure: what a quest's thing waits for, in a few words. row: its quest's row in Flow Quest Log (or nil).
function T.ItemWhat(e, row)
    if not e.quest then return "no quest in your log asks for it" end
    local kind = T.Kind(row)
    local what = (kind == "handin" and "ready to hand in") or (kind == "drop" and "a quest you could drop")
        or (kind == "stuck" and "Flow can't place its quest") or "in progress"
    return "for " .. tostring(e.title) .. " (" .. what .. ")"
end

-- (26.52.13) Pure: the finished quests that wait for a crossing: { { over = "Zeppelin to Undercity", titles } }.
function T.Over(b)
    local out, at = {}, {}
    for _, e in ipairs(b.handin or {}) do
        if e.over then
            local o = at[e.over]
            if not o then
                o = { over = e.over, titles = {} }
                at[e.over] = o
                out[#out + 1] = o
            end
            o.titles[#o.titles + 1] = tostring(e.title)
        end
    end
    return out
end
-- Pure: "Light's Justice (14 levels under you), The Book of Ur (10 levels under you) and 2 more".
function T.NamesWhy(list, max)
    local names = {}
    for _, e in ipairs(list or {}) do
        local why = e.short or e.standWhy
        names[#names + 1] = tostring(e.title) .. (why and (" (" .. why .. ")") or "")
    end
    return ns.handIns.Names(names, max or T.NAMED)
end

-- Pure: the first line: how it stands.
function T.Summary(b)
    local inBags, inBank = 0, 0
    for _, e in ipairs(b.items or {}) do
        if (e.bags or 0) > 0 then inBags = inBags + 1 end
        if (e.bank or 0) > 0 then inBank = inBank + 1 end
    end
    return string.format("%d quest(s) in your log%s: %d ready to hand in, %d unfinished you could drop, %d Flow can't place. Quest things held: %d kind(s) in your bags, %d in your bank.",
        b.quests or 0, b.free and string.format(" (%d of %s slots free)", b.free, tostring(b.max or "?")) or "",
        #b.handin, #b.drop, #b.stuck, inBags, inBank)
end

-- Pure: every line, for chat and the diagnostics.
function T.TextLines(b)
    local out = { T.Summary(b) }
    if b.aside == ns.focus.PROFS then
        out[#out + 1] = "  Professions mode is on: no quests on your route. Stop it (x stop, under the Flow Tracker) and they're back."
    elseif b.aside and ns.routeMode.Ask("asideBy", b.aside) then
        local who, how = ns.routeMode.Ask("asideBy", b.aside)
        out[#out + 1] = string.format("  The route follows %s%s. To have the rest back, %s (the bar under the Flow Tracker).", who,
            b.asideN and string.format(": %d other step(s) are set aside", b.asideN) or "", how)
    elseif b.aside then
        out[#out + 1] = string.format("  Your custom route (%s) is all your route shows%s. Clear it (the bar under the Flow Tracker, or /flow focus clear) and the rest is back.",
            tostring(b.aside), b.asideN and string.format(": %d other step(s) are set aside", b.asideN) or "")
    end
    local rowOf = {}
    for _, k in ipairs(T.ORDER) do
        if #b[k] > 0 then
            out[#out + 1] = string.format("  %s: %d", T.HEAD[k], #b[k])
            for _, e in ipairs(b[k]) do
                out[#out + 1] = "    " .. e.text
                rowOf[e.id] = e.row
            end
            if k == "handin" then
                for _, o in ipairs(T.Over(b)) do
                    out[#out + 1] = string.format("    %s: %s", o.over, ns.handIns.ThereWords(o.titles))
                end
            end
        end
    end
    if #(b.items or {}) > 0 then
        out[#out + 1] = string.format("  Quest things you hold: %d kind(s)", #b.items)
        for _, e in ipairs(b.items) do
            local where = {}
            if (e.bags or 0) > 0 then where[#where + 1] = e.bags .. " in your bags" end
            if (e.bank or 0) > 0 then where[#where + 1] = e.bank .. " in your bank" end
            out[#out + 1] = string.format("    %s (%s): %s", tostring(e.name), table.concat(where, ", "), T.ItemWhat(e, rowOf[e.quest]))
        end
    end
    if #(b.leftovers or {}) > 0 then
        local names = {}
        for _, l in ipairs(b.leftovers) do names[#names + 1] = label(l.count or 1, l.name) end
        out[#out + 1] = "  In your bags for no quest in your log (Flow Improvements says what each was for): " .. table.concat(names, ", ")
    end
    if #b.handin + #b.drop + #b.stuck + #(b.items or {}) == 0 then out[#out + 1] = "  Nothing to tidy." end
    return out
end

-- Pure: the quests Flow Quest Log shows for "Tidy up": { [questID] = true }, and how many.
function T.Only(b)
    local only, n = {}, 0
    for _, k in ipairs(T.ORDER) do
        for _, e in ipairs(b[k]) do
            if not only[e.id] then only[e.id] = true; n = n + 1 end
        end
    end
    return only, n
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function nameOf(id)
    local info = ns.api and ns.api.ItemInfo
    local ok, name = pcall(function() return info and info(id) end)
    return ok and type(name) == "string" and name or ns.itemName.Say(id)
end

-- The quest things you hold now (kept 3 s: the details panel asks for every row you point at).
local heldAt, heldNow = -100, nil
function T.HeldNow()
    local t = GetTime()
    if heldNow and t - heldAt < 3 then return heldNow end
    local QG = ns.questBags
    local quests = QG and QG.Quests and QG.Quests() or {}
    local bank = ns.db and ns.db.bank and ns.db.bank.items or {}
    heldAt, heldNow = t, T.Held(quests,
        function(id) return ns.api and ns.api.Count and ns.api.Count(id) or 0 end,
        function(id) return bank[id] or 0 end, nameOf)
    return heldNow
end

-- What your quest log says of a quest: its objectives' words.
function T.Objectives(id)
    local out = {}
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
        for _, o in ipairs(ok and type(objs) == "table" and objs or {}) do
            local text = ns.api.Safe(o.text)
            if type(text) == "string" and text ~= "" then out[#out + 1] = text end
        end
    end
    return out
end

-- rest (26.53.66): called between two quests, for a caller that works a few ms a frame (nil: in one go).
function T.Now(rest)
    local QR, QG, F, Q = ns.questReview, ns.questBags, ns.focus, ns.quests
    local call = rest and ns.perf.Try or pcall
    local okR, rows = call(QR.Rows, rest)
    if rest then rest() end
    local ctx = { objectives = T.Objectives, skipped = ns.bankFetch.Skipped, bagSlots = QG and QG.SlotsByQuest and QG.SlotsByQuest() or {} }
    if F and F.SetAside then
        local okA, all, words = pcall(F.SetAside)
        if okA and all then
            ctx.aside = words
            ctx.asideN = math.max(0, (F.of or #all) - (F.kept or 0))
        end
    end
    if Q and Q.FreeSlots then ctx.free, ctx.max = ns.leanLog.Slots() end
    if ns.leftovers and ns.leftovers.Now then
        local okL, left = call(ns.leftovers.Now, rest)
        ctx.leftovers = okL and left or {}
    end
    if rest then rest() end
    return T.Build(okR and rows or {}, T.HeldNow(), ctx)
end

function T.Lines()
    local ok, b = pcall(T.Now)
    if not ok then return { "tidy: " .. tostring(b) } end
    return T.TextLines(b)
end

-- Flow Quest Log's details line for a row: what of its quest you hold, and what dropping frees. nil: nothing.
function T.RowLine(r)
    if type(r) ~= "table" or not r.inLog then return nil end
    local mine = T.ByQuest(T.HeldNow())[r.id]
    local parts = {}
    for _, e in ipairs(mine or {}) do
        local where = {}
        if (e.bags or 0) > 0 then where[#where + 1] = e.bags .. " in your bags" end
        if (e.bank or 0) > 0 then where[#where + 1] = e.bank .. " in your bank" end
        parts[#parts + 1] = tostring(e.name) .. " (" .. table.concat(where, ", ") .. ")"
    end
    local s = #parts > 0 and ("You hold: " .. table.concat(parts, ", ") .. ".") or nil
    if r.word == "drop" then
        local QG = ns.questBags
        local slots = QG and QG.SlotsByQuest and QG.SlotsByQuest()[r.id] or nil
        s = (s and (s .. " ") or "") .. "Dropping it " .. T.Frees(mine, slots) .. "."
    end
    return s
end

-- Flow Quest Log on the quests to tidy. -> how many it shows
function T.Open()
    local QR = ns.questReview
    local ok, b = pcall(T.Now)
    if not (ok and QR and QR.Show) then return 0 end
    local only, n = T.Only(b)
    QR:Show(only, "log", T.WindowWords(b))
    return n
end
-- (26.52.13) Pure: the line over Flow Quest Log's Tidy up view.
function T.WindowWords(b)
    local over = {}
    for _, o in ipairs(T.Over(b)) do over[#over + 1] = string.format("%d after %s", #o.titles, o.over) end
    return string.format("Tidy up: %d finished to hand in%s, %d unfinished you could drop, %d Flow can't place. Point at one for what you hold of it. /flow tidy prints the whole list.",
        #b.handin, #over > 0 and (" (" .. table.concat(over, ", ") .. ")") or "", #b.drop, #b.stuck)
end

ns.commands = ns.commands or {}
ns.commands.tidy = function()
    for i, l in ipairs(T.Lines()) do if i == 1 then ns:Print("tidy: " .. l) else print(l) end end
    pcall(T.Open)   -- (26.51.47: Flow Quest Log opens in a fight too)
end
ns:Register("help", "tidy", { order = 9.5, title = "Tidy up your quests", lines = {
    "/flow tidy - what to do about a full quest log: the quests ready to hand in and who takes them, the ones Flow can't place, the ones you could drop and what that frees, and every quest thing you hold (bags and bank) with the quest it waits for. Opens Flow Quest Log on them. The ones to drop alone: its Worth dropping tick.",
} })

-- Flow Improvements: a finished quest with no way onto your route, with the reason; and, while your quest log is
-- nearly full, the unfinished ones you could drop: two lines, never one (26.52.13). One that waits for a crossing,
-- or that you left out yourself, needs nothing from you: no line. A click opens Flow Quest Log on the list.
function T.Advice(b)
    local lost, out = {}, {}
    for _, e in ipairs(b.handin) do if e.stand == "none" then lost[#lost + 1] = e end end
    if #lost > 0 then
        out[#out + 1] = { importance = 45, improves = { "Quest log" }, what = "tidy",
            text = string.format("%d finished quest%s with no way onto your route: %s.", #lost, #lost == 1 and "" or "s", T.NamesWhy(lost)),
            openLabel = "Flow Quest Log on them", onClick = function() T.Open() end }
    end
    if #b.drop > 0 and ns.questReview.LogFull(b.free, b.max) then
        out[#out + 1] = { importance = 35, improves = { "Quest log" }, what = "tidydrop",
            text = string.format("Your quest log is nearly full (%d free). %d unfinished quest%s you could drop: %s.", b.free, #b.drop,
                #b.drop == 1 and "" or "s", T.NamesWhy(b.drop)),
            openLabel = "Flow Quest Log on them", onClick = function() ns.questHere.ShowDrop() end }
    end
    return out
end
ns:Register("advisor", "tidy", {
    check = function(rest)
        local ok, b = (rest and ns.perf.Try or pcall)(T.Now, rest)
        return ok and T.Advice(b) or {}
    end,
})
