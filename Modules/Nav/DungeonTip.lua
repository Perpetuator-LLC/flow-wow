-------------------------------------------------------------------------------
-- Flow - Nav/DungeonTip.lua (26.53.308)
-- A dungeon run's tooltip, and what a click does: the same on the gold key above the Flow Tracker and on the Dungeons
-- button on the minimap.
--
-- "It looks like there's no real title to it. And it just says click to prepare this run. So I think that should be at the
-- top, a big bold title ... what are we looking at? ... in that title, it should say what dungeon is it going to focus on,
-- and have some horizontal rules and break it up." It was one white block of up to twenty lines, a line for each quest,
-- and what the click does stood last, in gray.
--
--   the dungeon and its levels, big; why it's shown, or that it's on your route
--   ------ what the clicks do
--   ------ what it takes: the time, a group
--   ------ its quests, by what you do and where; each with its level and its giver while Ctrl is held
--
-- DT.Rows makes it, without a frame: { { text, r, g, b } | { rule = true } }. DT.Over shows it, DT.Click does the clicks,
-- and DT.Lines gives it to a menu as lines. What is shown (st): { run, clicks = false: without what a click does }, { inside = a dungeon's name } or { why = lines }.
-------------------------------------------------------------------------------

local _, ns = ...
local DT = {}
ns.dungeonTip = DT

DT.PLACES = 5    -- places named in one line
DT.NAMED = 2     -- this many quests or fewer are named, more are told by place
DT.MOST = 40     -- quests with Ctrl held (Blackrock Depths has more than fit on a screen)

local GOLD, WHITE, GREY, ORANGE = { 1, 0.82, 0 }, { 1, 1, 1 }, { 0.6, 0.6, 0.6 }, { 1, 0.6, 0.3 }

-------------------------------------------------------------------------------
-- The words
-------------------------------------------------------------------------------

local function five(minutes) return math.floor((minutes or 0) / 5 + 0.5) * 5 end
-- Pure: "45 min", "1 h", "1 h 45 min", to five minutes.
function DT.Time(minutes)
    local m = five(minutes)
    local h, rest = math.floor(m / 60), m % 60
    if h == 0 then return rest .. " min" end
    return h .. " h" .. (rest > 0 and (" " .. rest .. " min") or "")
end
-- Pure: "About 1 h 45 min: 1 h for its quests and the way there, 45 min inside." The parts add up to the whole.
function DT.TimeLine(run)
    if not (run.worth and run.worth.minutes and run.gatherMinutes) then return nil end
    local out, inside = five(run.gatherMinutes), math.max(5, five(run.worth.minutes - run.gatherMinutes))
    if out == 0 then return "About " .. DT.Time(inside) .. " inside." end
    local quests = #run.pickups + #run.leadIns > 0
    return string.format("About %s: %s for %sthe way there, %s inside.", DT.Time(out + inside), DT.Time(out),
        quests and "its quests and " or "", DT.Time(inside))
end

-- Pure: why it's shown. o: { onRoute, waits = it's ticked and a custom route without it is on }. -> words, colour
function DT.Why(run, o)
    local D = ns.dungeons
    local ratio = run.worth and run.worth.ratio
    local xp = ratio and string.format("about %.1fx your questing XP", ratio)
    if o.onRoute then
        if o.waits then return "Ticked, but it waits: your custom route is on", ORANGE end
        return "On the route" .. (xp and (": " .. xp) or ""), ns.theme.good
    end
    if run.empty then return "No quests for you there", GREY end
    if run.finished then return "Your quests there are all done", GREY end
    if not xp then return "Flow can't say yet what it's worth", GREY end
    if ratio >= D.THRESHOLD and D.Fresh(run) >= D.MIN_QUESTS then return "Worth doing now: " .. xp, ns.theme.good end
    return (xp:gsub("^a", "A")), WHITE
end

-- Pure: its quests by what you do for them. info(id) -> D.QuestInfo's.
-- -> { { key, one, many (the heading for one quest, for several), quests = { { id, name, level, giver, zone, item, note } } } }
function DT.Groups(run, info)
    local groups = {}
    local function group(key, one, many)
        local g = { key = key, one = one, many = many or one, quests = {} }
        groups[#groups + 1] = g
        return function(id, note, inside)
            local i = info(id) or {}
            g.quests[#g.quests + 1] = { id = id, name = i.name or ("quest " .. tostring(id)), level = i.level, giver = i.giver, zone = i.zone,
                item = i.item, inside = inside, note = run.gives and run.gives[id] or note }
        end
    end
    local first = group("first", "Get this first", "Get these first")
    for _, st in ipairs(run.leadIns or {}) do first(st.id) end
    local pick = group("pick", "Pick up")
    for _, id in ipairs(run.pickups or {}) do pick(id) end
    local hand, mine = {}, {}
    for _, u in ipairs(run.opens or {}) do hand[u.id] = true end
    for _, u in ipairs(run.waits or {}) do mine[u.id] = true end
    -- (What opens by quests in your log stands apart from what the ones to get first open.)
    local yours, after = group("yours", "Opens after one you're on"), group("after", "Then pick up")
    for _, u in ipairs(run.unlocks or {}) do
        if hand[u.id] or mine[u.id] then yours(u.id, hand[u.id] and "when you hand that one in" or nil) else after(u.id) end
    end
    local log = group("log", "In your log")
    for _, id in ipairs(run.ready or {}) do log(id) end
    local inside = group("inside", "Starts inside", "Start inside")
    for _, id in ipairs(run.inside or {}) do inside(id, ns.dungeons.InsideNote(info(id)), true) end
    for _, id in ipairs(run.followups or {}) do inside(id, "it opens during the run", true) end
    local unknown = group("unknown", "Flow doesn't know who gives it", "Flow doesn't know who gives them")
    for _, id in ipairs(run.unknown or {}) do unknown(id) end
    local way = group("way", "On the way, if you like")
    for _, b in ipairs(run.breadcrumbs or {}) do way(b.id, b.leadsTo and ("leads to " .. b.leadsTo) or nil) end
    local out = {}
    for _, g in ipairs(groups) do if #g.quests > 0 then out[#out + 1] = g end end
    return out
end

local function placeOf(q) return q.zone or (q.item and "from an item") or "place not known" end
-- Pure: where a list of quests is: "Tanaris (3), Dustwallow Marsh, Mulgore", the most first.
function DT.Places(quests, max)
    local n, list = {}, {}
    for _, q in ipairs(quests) do
        local at = placeOf(q)
        if not n[at] then list[#list + 1] = { at = at, last = not q.zone }; n[at] = 0 end
        n[at] = n[at] + 1
    end
    table.sort(list, function(a, b)
        if a.last ~= b.last then return b.last end
        if n[a.at] ~= n[b.at] then return n[a.at] > n[b.at] end
        return a.at < b.at
    end)
    max = max or DT.PLACES
    local out = {}
    for i, p in ipairs(list) do
        if i > max then
            local left = #list - max
            return table.concat(out, ", ") .. string.format(" and %d more place%s", left, left == 1 and "" or "s")
        end
        out[i] = p.at .. (n[p.at] > 1 and string.format(" (%d)", n[p.at]) or "")
    end
    return table.concat(out, ", ")
end

local function heading(g)
    return "|cffffd200" .. (#g.quests == 1 and g.one or string.format("%s (%d)", g.many, #g.quests)) .. ":|r "
end
-- Pure: a group in one line: its quests by name when they're few, else where they are. opens: how many more the first ones open.
function DT.Short(g, opens)
    local text
    if #g.quests <= DT.NAMED then
        local names = {}
        for i, q in ipairs(g.quests) do
            local away = g.key == "first" or g.key == "pick" or g.key == "after"
            names[i] = q.name .. (away and (" (" .. placeOf(q) .. ")") or "")
        end
        text = table.concat(names, ", ")
    elseif g.key == "first" or g.key == "pick" or g.key == "after" then text = DT.Places(g.quests)
    end
    if not text then return (heading(g):gsub(":|r $", "|r")) end
    if g.key == "first" and opens > 0 then
        text = text .. string.format("; %s open%s %d more", #g.quests == 1 and "it" or "they", #g.quests == 1 and "s" or "", opens)
    end
    return heading(g) .. text
end
-- Pure: one quest with Ctrl held: "[44] Screecher Spirits - Yeh'kinya, Tanaris". tag(level) -> "[44]" in the game's colour.
function DT.Quest(q, tag)
    local lv = q.level and tag(q.level) or ""
    local who = {}
    if q.note then who[1] = q.note end
    if not q.inside and not (q.note and q.note:find("^from ")) then
        if q.giver then table.insert(who, 1, q.giver .. (q.zone and (", " .. q.zone) or ""))
        elseif q.item then table.insert(who, 1, "starts from an item") end
    end
    return "  " .. (lv ~= "" and (lv .. " ") or "") .. q.name .. (#who > 0 and (" |cff" .. ns.theme.muted.hex .. "- " .. table.concat(who, "; ") .. "|r") or "")
end

-- Pure: what isn't for this trip: "Not for you: 1 for another class, 2 for another race or faction".
function DT.NotNow(run)
    local out, parts = {}, {}
    for why, n in pairs(run.skipped or {}) do parts[#parts + 1] = n .. " " .. tostring(why) end
    table.sort(parts)
    if #parts > 0 then out[1] = "Not for you: " .. table.concat(parts, ", ") end
    parts = {}
    if (run.next or 0) > 0 then parts[1] = run.next .. " for a later run" end
    local long = {}
    for _, q in ipairs(run.toolong or {}) do long[#long + 1] = tostring(q.name or "?") end
    if #long > 0 then parts[#parts + 1] = string.format("%d behind a long chain of quests (%s)", #long, table.concat(long, ", ")) end
    if #parts > 0 then out[#out + 1] = "Not on this trip: " .. table.concat(parts, ", ") end
    return out
end

-- Pure: why the minimap's button has no run to show. o: { questie, reading, runs = D:Runs() }. -> lines
function DT.WhyNone(o)
    local D = ns.dungeons
    if not o.questie then return { "Flow reads the dungeons' quests from Questie, and Questie isn't loaded." } end
    if o.reading then return { "Flow is still reading the dungeons' quests. Look again in a moment." } end
    local most, best
    for _, run in ipairs(o.runs or {}) do
        local n, ratio = D.Fresh(run), run.worth and run.worth.ratio
        if not most or n > D.Fresh(most) then most = run end
        if n >= D.MIN_QUESTS and ratio and (not best or ratio > best.worth.ratio) then best = run end
    end
    if not most then return { "No dungeon at your level has a quest for you now." } end
    if best then
        return { string.format("None is enough better than questing. The best is %s: about %.1fx your questing XP. From %gx on, Flow shows it here.",
            best.name, best.worth.ratio, D.THRESHOLD) }
    end
    local n = D.Fresh(most)
    if n >= D.MIN_QUESTS then return { "Flow can't say yet what a run is worth beside your questing." } end
    if n < 1 then return { "The quests you have left in dungeons are far below your level." } end
    return { string.format("Too few quests: %s has the most for you, %d. From %d on, Flow looks at whether it's worth it.", most.name, n, D.MIN_QUESTS) }
end

DT.PUT = "Click: put this run on my route"
DT.TAKE = "Click: take this run off my route"
DT.MAP = "Ctrl + click: its map (Flow Dungeon Map)"
DT.OTHER = "Right-click: the map of another dungeon"

-------------------------------------------------------------------------------
-- The tooltip
-------------------------------------------------------------------------------

-- Pure: its rows.
--   st: what's shown (see the head of this file); o: { ctrl, onRoute, waits, turn = which run it waits for, alone = you're in no
--   group, info(id), tag(level), clicks = false: none (a menu's), foot = a last line with Ctrl }
function DT.Rows(st, o)
    local D, rows, run = ns.dungeons, {}, st.run
    local function add(text, c) if text then rows[#rows + 1] = { text, c[1], c[2], c[3] } end end
    local function rule() rows[#rows + 1] = { rule = true } end
    if run then
        local levels = D.RangeText(run.lo, run.hi)
        add(tostring(run.name) .. (levels and (" " .. levels) or ""), GOLD)
        add(DT.Why(run, o))
    elseif st.inside then
        add(st.inside, GOLD)
        add("You're in it now", ns.theme.good)
    else
        add("Dungeons", GOLD)
        add("No run worth doing now", WHITE)
    end
    if o.clicks ~= false then
        rule()
        add(run and (o.onRoute and DT.TAKE or DT.PUT) or st.inside and "Click: its map (Flow Dungeon Map)" or "Click: open Flow Dungeon Map", WHITE)
        if run then add(DT.MAP, WHITE) end
        add((run or st.inside) and DT.OTHER or "Right-click: pick a dungeon, for its map", WHITE)
    end
    rule()
    for _, l in ipairs(st.why or {}) do add(l, WHITE) end
    if run then
        add(DT.TimeLine(run), WHITE)
        if o.alone then add("It takes a group, and you're alone now.", ORANGE) end
        if o.ctrl then
            add(run.where and ("Its entrance: " .. run.where .. "."), WHITE)
            add(o.turn and (o.turn:gsub("^%l", string.upper)), WHITE)
            if run.estimatedRate then add("The XP is Flow's guess: after 15 minutes of questing it goes by yours.", GREY) end
        end
        rule()
        local c = D.Counts(run)
        if c.total > 0 then add(string.format("Its quests: %d of %d done", c.done, c.total), GOLD) end
        local groups, opens, shown, left = DT.Groups(run, o.info), 0, 0, 0
        local hasFirst = groups[1] and groups[1].key == "first"
        for _, g in ipairs(groups) do if g.key == "after" then opens = #g.quests end end
        for _, g in ipairs(groups) do
            if o.ctrl then
                if shown < DT.MOST then add((heading(g):gsub(" $", "")), WHITE) end
                for _, q in ipairs(g.quests) do
                    if shown < DT.MOST then shown = shown + 1; add(DT.Quest(q, o.tag), WHITE) else left = left + 1 end
                end
            elseif g.key ~= "way" and not (g.key == "after" and hasFirst) then
                add(DT.Short(g, opens), WHITE)
            end
        end
        if left > 0 then add(ns.tipRows.More(left) .. " in Flow Dungeon Map", GREY) end
        if o.ctrl then for _, l in ipairs(DT.NotNow(run)) do add(l, GREY) end end
    end
    if o.ctrl then
        if o.foot then rule(); add(o.foot, GREY) end
    elseif run or o.foot then add(ns.itemTip.HINT, GREY) end
    return ns.itemTip.TidyRules(rows)
end

-- How things are now, for what's shown. -> DT.Rows' o
function DT.Now(st, clicks, foot)
    local D, run = ns.dungeons, st.run
    local on = run and D:IsPrepared(run.key) or false
    return { ctrl = ns.hands.Ctrl(), onRoute = on, waits = on and ns.focus.Active() and not ns.focus.HasDungeon(run.key) or false,
        turn = on and ns.leanLog.RunTip(run.key) or nil, alone = not ns.party:InGroup(), info = D.QuestInfo,
        tag = function(level) return ns.questLevels.For(level, "") end, clicks = clicks, foot = foot }
end

-- What the minimap's button is about: the dungeon you're in, the run on your route, the one worth doing, or why there's none.
function DT.State()
    local D, inside = ns.dungeons, (ns.dungeonMap.Inside())
    if inside then return { inside = inside } end
    local questie = D:Available() and true or false
    local runs = questie and D:Runs() or nil
    local run = runs and D:KeyRun() or nil
    if run then return { run = run } end
    return { why = runs and ns.autoDungeons.WhyNone() or DT.WhyNone({ questie = questie, reading = not runs, runs = runs }) }
end

-- The same as a menu's lines (the first gold, the rest white unless they have a colour of their own).
function DT.Lines(run, ctrl)
    local st, out = { run = run }, {}
    local o = DT.Now(st, false)
    o.ctrl = ctrl
    for i, r in ipairs(DT.Rows(st, o)) do
        if r.rule then out[i] = ns.itemTip.RULE
        elseif i == 1 then out[i] = r[1]
        else
            local c = string.format("|cff%02x%02x%02x", math.floor(r[2] * 255), math.floor(r[3] * 255), math.floor(r[4] * 255))
            out[i] = c .. r[1]:gsub("|r", "|r" .. c) .. "|r"
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- On a button
-------------------------------------------------------------------------------

local over   -- { owner, st, anchor, foot }: the tooltip on screen
-- The mouse is over `owner`: its tooltip about st, which follows Ctrl and a click while the mouse stays.
function DT.Over(owner, st, anchor, foot)
    over = { owner = owner, st = st, anchor = anchor, foot = foot }
    ns.Tip(owner, anchor)
    ns.buttonTip.Write(GameTooltip, DT.Rows(st, DT.Now(st, st.clicks, foot)))
    GameTooltip:Show()
    ns.stepTip.Keep(owner, DT.Again)
end
function DT.Again()
    if over and GameTooltip:IsShown() and GameTooltip:IsOwned(over.owner) then DT.Over(over.owner, over.st, over.anchor, over.foot) end
end
function DT.Leave()
    over = nil
    GameTooltip:Hide()
end

-- A click on it, for what its tooltip says: also when another run has become the best one since. st: with no tooltip up.
-- -> what was done: "put", "taken", "map" or "list"
function DT.Click(owner, mouse, st)
    if over and over.owner == owner then st = over.st end
    local D, DM, run = ns.dungeons, ns.dungeonMap, st and st.run
    if mouse == "RightButton" then DM:OpenPicker() return "list" end
    if not run or ns.hands.Ctrl() then DM:Show(run and run.name) return "map" end
    local on = D:IsPrepared(run.key)
    D:SetRunMode(run, on and "off" or "with")
    DT.Again()
    return on and "taken" or "put"
end
