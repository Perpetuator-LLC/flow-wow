-------------------------------------------------------------------------------
-- Flow - Nav/ZoneRewards.lua
-- What each zone's quests would give you to wear (26.53.197).
--
-- "Some of these will have better rewards, better for my class, my professions." The Zones list weighed XP, how close
-- things stand and herbs. Now it also says how many upgrades a zone's quests give: of the quests counted there
-- (WhereNext.lua: to take now, or later in a chain), which reward something better than what you wear or keep, for the
-- specs ticked under "Keep set for". The judge is the one at a hand-in (G:Compare, R.Best, K.CountRoles): one thing a
-- quest, as you can only take one of a choice, and one a slot for each spec, as you can only wear one. A recipe for a
-- profession you have, that you don't know, counts beside them.
--
-- Where the rewards come from. The game itself: asked for a quest (RequestLoadQuestByID) it has its rewards, in your log
-- or not. Checked on 1 January 2027 against the quests this client had fetched: the game knew rewards of Forever's own
-- quests the quest data add-on hasn't got (and new ones on old quests), while hardly anything worn was only in the add-on.
-- So the game is asked first, and the add-on (each item's questRewards) where the game gives no answer. None of it is in
-- this repo: what was read is kept with your character, so a reload asks nothing again.
--
-- When: once after a login, after the zones are known, and then only when you look (the Zones list, /flow where) and
-- something changed: your level, gear, sets, ticks or professions. A few quests and items at a time, out of fights, never
-- in a dungeon, under 2 ms of a frame. What isn't read yet is said so, never taken for "nothing there".
-------------------------------------------------------------------------------

local _, ns = ...
local W, G = ns.whereNext, ns.gear
local ZR = {}
ns.zoneRewards = ZR

ZR.JOB = "where next: what the zones' quests give you"
ZR.MS = 1.2           -- of a frame
ZR.QUESTS = 8         -- quests asked of the game at a time
ZR.ITEMS = 6          -- and items
ZR.WAIT = 4           -- seconds an answer may take
ZR.STEP = 0.2         -- seconds between two looks whether it's there
ZR.AGAIN = 600        -- seconds before what couldn't be read is tried again
ZR.SHOWN = 2          -- upgrades named without Ctrl
ZR.NOBODY = 900001    -- a quest nobody has: an answer about it isn't about the quest asked for
ZR.COUNTS = { take = true, after = true, level = true }   -- (W.Count's)

ns:OnLoad(function(saved) saved.zoneRewards = saved.zoneRewards or {} end)
ns:PerCharacter("zoneRewards")
-- { sig, got = { [quest] = { items, data = true when they're the add-on's } }, items = { [item] = false (nothing for you) or its record } }
local function store()
    local s = ns.db.zoneRewards
    s.got, s.items = s.got or {}, s.items or {}
    return s
end
ZR.failed, ZR.failedItem = {}, {}   -- [id] = why it couldn't be read, this session
ZR.ranAt = nil

-------------------------------------------------------------------------------
-- Pure: what a zone gives
-------------------------------------------------------------------------------

-- list: the zone's quests (W.Scan's { id, name, ... }); kindOf(q): W.Kind's answer
-- o = { got, items (as kept above), roles = K.CountRoles', after(id) -> how many quests come before it }
-- -> { rows = { { item, name, slot, role, gain, quest, kind, after } }, the spec you play first, then the biggest gain;
--      recipes = { { item, name, prof, quest, kind, after } }, looked = rewards looked at, unread = quests not read }
function ZR.Of(list, kindOf, o)
    local out = { rows = {}, recipes = {}, looked = 0, unread = 0 }
    local best, learn, places = {}, {}, {}
    for i, r in ipairs(o.roles) do places[r] = i end
    for _, q in ipairs(list or {}) do
        local kind = kindOf(q)
        if ZR.COUNTS[kind] then
            local ids = o.got[q.id]
            local choices, whole = {}, ids ~= nil
            for i, id in ipairs(ids or {}) do
                local it = o.items[id]
                if it == nil then whole = false else out.looked = out.looked + 1 end
                if it and it.prof then
                    if not learn[id] then
                        learn[id] = true
                        out.recipes[#out.recipes + 1] = { item = id, name = it.name, prof = it.prof, quest = q, kind = kind }
                    end
                elseif it then choices[i] = it end
            end
            if not whole then out.unread = out.unread + 1 end
            -- (One of a quest's rewards, and one for a spec's slot: the rest you couldn't have, or couldn't wear.)
            local i, role, gain = ns.questRewards.Best(choices, o.roles)
            if i then
                local it = choices[i]
                local key = role .. ":" .. tostring(it.key)
                if not best[key] or gain > best[key].gain then
                    best[key] = { item = ids[i], name = it.name, slot = it.slot, role = role, gain = gain, quest = q, kind = kind }
                end
            end
        end
    end
    for _, r in pairs(best) do out.rows[#out.rows + 1] = r end
    table.sort(out.rows, function(a, b)
        local fa, fb = places[a.role] == 1, places[b.role] == 1
        if fa ~= fb then return fa end
        if a.gain ~= b.gain then return a.gain > b.gain end
        if a.item ~= b.item then return a.item < b.item end
        return a.role < b.role
    end)
    for _, rows in ipairs({ out.rows, out.recipes }) do
        for _, r in ipairs(rows) do r.after = r.kind == "after" and o.after and o.after(r.quest.id) or 0 end
    end
    return out
end

local function count(n, one, many) return string.format("%d %s", n, n == 1 and one or many) end
-- Pure: the few words on a zone's row: "3 upgrades, 1 recipe"; nil with nothing to say.
function ZR.RowWords(u)
    local parts = {}
    if u and #u.rows > 0 then parts[1] = count(#u.rows, "upgrade", "upgrades") end
    if u and #u.recipes > 0 then parts[#parts + 1] = count(#u.recipes, "recipe", "recipes") end
    return #parts > 0 and table.concat(parts, ", ") or nil
end
-- Pure: "Forest Leather Pants (Cat, legs)", "Recipe: Lean Venison (Cooking)".
function ZR.Name(r)
    return string.format("%s (%s)", tostring(r.name), r.prof or (ns.keepSets.Short(r.role) .. ", " .. tostring(r.slot)))
end
-- Pure: when you can have its quest.
function ZR.When(r)
    if r.kind == "take" then return "to take now" end
    if r.kind == "level" then return "from a higher level" end
    if (r.after or 0) > 0 then return "after " .. count(r.after, "other quest", "other quests") end
    return "after something else first"
end
-- Pure: every upgrade, then every recipe.
local function all(u)
    local out = {}
    for _, r in ipairs(u.rows) do out[#out + 1] = r end
    for _, r in ipairs(u.recipes) do out[#out + 1] = r end
    return out
end
-- Pure: the best one or two in a line, and how many more there are: "Upgrades: X (Cat, legs) from <quest>, Y ..."; nil with none.
function ZR.Line(u)
    local rows = u and all(u) or {}
    if #rows == 0 then return nil, 0 end
    local parts = {}
    for i = 1, math.min(ZR.SHOWN, #rows) do parts[i] = ZR.Name(rows[i]) .. " from " .. tostring(rows[i].quest.name) end
    return (#u.rows > 0 and "Upgrades: " or "To learn: ") .. table.concat(parts, ", "), #rows - #parts
end
-- Pure: what isn't known; nil when all is.
function ZR.UnreadWords(u)
    if not u or u.unread == 0 then return nil end
    return count(u.unread, "quest's reward isn't", "quests' rewards aren't") .. " known yet"
end
-- Pure: a zone's lines for its tooltip. more: Ctrl is held.
function ZR.TipLines(u, more)
    local out = {}
    local line, left = ZR.Line(u)
    if line and more then
        local rows = {}
        for _, r in ipairs(all(u)) do
            rows[#rows + 1] = string.format("- %s%s: %s, %s", ZR.Name(r), r.gain and (" " .. ns.keepSets.Plus(r.gain)) or "", tostring(r.quest.name), ZR.When(r))
        end
        out[1] = #u.rows > 0 and "Upgrades, each from one quest:" or "To learn:"
        for _, l in ipairs(ns.tipRows.Cut(rows, ns.tipRows.LONG, "- and %d more")) do out[#out + 1] = l end
    elseif line then
        out[1] = line
        out[2] = (left > 0 and (ns.tipRows.More(left) .. ". ") or "") .. ns.tipRows.HINT
    end
    out[#out + 1] = ZR.UnreadWords(u)
    return out
end

-- Pure: is everything these zones' quests give known, or was it tried? Only then may upgrades settle which zone is
-- suggested: half an answer would have it change its mind as the rest arrives.
function ZR.Settled(list, kindOf, got, items, failed, failedItem)
    for _, z in ipairs(list or {}) do
        for _, q in ipairs(z.list or {}) do
            if ZR.COUNTS[kindOf(q)] then
                local ids = got[q.id]
                if not ids and not failed[q.id] then return false end
                for _, id in ipairs(ids or {}) do if items[id] == nil and not failedItem[id] then return false end end
            end
        end
    end
    return true
end

-------------------------------------------------------------------------------
-- What's asked of the game and the quest data add-on (the tests stand in for it)
-------------------------------------------------------------------------------
local E = {}
ZR.E = E
local function safe(v) return ns.api.Safe(v) end
local function numberOf(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, n = pcall(fn, ...)
    return ok and tonumber(safe(n)) or nil
end
local answered = {}   -- [quest] = true or false: the game's answer to being asked for it
ns:On("QUEST_DATA_LOAD_RESULT", function(id, ok)
    id = safe(id)
    if ZR.job and type(id) == "number" then answered[id] = safe(ok) ~= false end
end)
function E.now() return GetTime() end
function E.askQuest(id)
    answered[id] = nil
    if C_QuestLog and C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, id) end
end
-- -> true: the game has it; false: it refuses; nil: not yet
function E.hasQuest(id)
    if HaveQuestData then
        local ok, yes = pcall(HaveQuestData, id)
        if ok and safe(yes) == true then return true end
    end
    return answered[id]
end
-- Does the game answer about the quest asked for? (A client that leaves the number out would answer about the one you have open.)
function E.trusted()
    return (numberOf(GetNumQuestLogChoices, ZR.NOBODY) or 0) == 0 and (numberOf(GetNumQuestLogRewards, ZR.NOBODY) or 0) == 0
end
-- The items a quest gives: every one, then each of its choice. -> { items }, or nil: one of them has no number yet
function E.rewards(id)
    local out = {}
    for _, f in ipairs({ { GetNumQuestLogRewards, GetQuestLogRewardInfo }, { GetNumQuestLogChoices, GetQuestLogChoiceInfo } }) do
        for i = 1, numberOf(f[1], id) or 0 do
            local ok, _, _, _, _, _, item = pcall(f[2], i, id)
            item = ok and tonumber(safe(item)) or nil
            if not item then return nil end
            out[#out + 1] = item
        end
    end
    return out
end
-- What the quest data add-on says these quests give ({ [quest] = true }): each item says which quests reward it, so all
-- of them are gone through once, and only for what the game didn't answer. -> { [quest] = { items } }, or nil and why not
-- db: the add-on's items (the tests pass their own)
function E.fromData(want, breathe, db)
    db = db or _G.ItemDB
    if not (type(db) == "table" and db.GetAllIds and db.GetRaw) then return nil, "the quest data can't list its items" end
    local ok, ids = pcall(db.GetAllIds)
    if not ok or type(ids) ~= "table" then return nil, "the quest data can't list its items" end
    local out = {}
    for n, id in ipairs(ids) do
        local okR, quests = pcall(db.GetRaw, id, "questRewards")
        for _, q in ipairs(okR and type(quests) == "table" and quests or {}) do
            if want[q] then out[q] = out[q] or {}; table.insert(out[q], id) end
        end
        if n % 20 == 0 then breathe() end
    end
    return out
end
-- What kind of thing an item is, known without its data. -> "gear", "recipe" and its profession, "no" (neither, or never
-- yours to use), nil (the game doesn't know the item)
function E.kind(id)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not get then return nil end
    local ok, item, _, _, loc, _, class, sub = pcall(get, id)
    if not (ok and item) then return nil end
    if class == 9 then
        local prof = ns.disposition.RECIPE_PROF[sub or -1]
        if prof and ns.api.Skill(prof) then return "recipe", prof end
        return "no"
    end
    if (class ~= 2 and class ~= 4) or type(loc) ~= "string" or loc == "" then return "no" end
    local can, why = G:CanWear({ classID = class, subclassID = sub })
    return (can or why ~= "class") and "gear" or "no"
end
function E.askItem(id) G.AskItem(id) end
-- Is the whole item there, its tooltip too? (Stats in half a tooltip would make it look worse than it is.)
function E.hasItem(id)
    if ns.api.ItemInfo(id) == nil then return false end
    local _, whole = G:TooltipLines("item:" .. id)
    return whole and true or false
end
-- What it is to you: its record, or false when it's nothing for you.
function E.judge(id, kind, prof, breathe)
    local link = "item:" .. id
    local name = safe((ns.api.ItemInfo(id)))
    if kind == "recipe" then
        local what = ns.disposition.RecipeAdvice(prof, ns.api.Skill(prof), (G:TooltipLines(link)), _G.ITEM_SPELL_KNOWN)
        return (what == "learn" or what == "later") and { name = name, prof = prof } or false
    end
    local c = G:Compare(link, breathe)
    return ZR.Record(c, name, ns.keepSets.CountRoles())
end
-- Pure: what's kept of G:Compare's answer: false unless it's an upgrade for a spec that counts.
function ZR.Record(c, name, roles)
    if not (c and c.canUse and c.diffs and ns.keepSets.BestGain(c.diffs, roles)) then return false end
    local diffs = {}
    for _, r in ipairs(roles) do diffs[r] = c.diffs[r] and math.floor(c.diffs[r] * 10 + 0.5) / 10 end
    return { name = name, slot = G.SlotName(c.item), key = c.item.slots and c.item.slots[1], canUse = true, diffs = diffs }
end

-------------------------------------------------------------------------------
-- What an answer was worked out for
-------------------------------------------------------------------------------
-- Pure: an item in a link, without what changes by itself (your level): its number and its suffix.
function ZR.Worn(link)
    local id, rest = tostring(link or ""):match("item:(%d+)(:?[%-%d:]*)")
    if not id then return "0" end
    local suffix = rest:match("^:[^:]*:[^:]*:[^:]*:[^:]*:[^:]*:(%-?%d+)")
    return suffix and suffix ~= "0" and (id .. "/" .. suffix) or id
end
-- What decides whether something is an upgrade: what you wear or keep for each spec that counts, which those are, your
-- professions, and the version of Flow that judged it.
function ZR.Sig()
    local roles = ns.keepSets.CountRoles()
    local parts = { tostring(ns.Version()), tostring((GetBuildInfo())), table.concat(roles, ",") .. (roles.placed and "!" or "") }
    for _, role in ipairs(roles) do
        local worn = {}
        for slot = 1, 18 do worn[slot] = ZR.Worn(G:CompareLink(role, slot)) end
        parts[#parts + 1] = table.concat(worn, ".")
    end
    for _, prof in pairs(ns.disposition.RECIPE_PROF) do if ns.api.Skill(prof) then parts[#parts + 1] = prof end end
    return table.concat(parts, "|")
end

-------------------------------------------------------------------------------
-- The work
-------------------------------------------------------------------------------
local function nowKind(q) return q.kind end

-- How many quests come before one (Focus.lua's chain), each asked once. breathe: as P.Spread's
local function before(breathe)
    local src, seen = ns.quests:Source(), {}
    local function get(id)
        if seen[id] == nil then
            breathe()
            local ok, q = pcall(src.get, id)
            seen[id] = ok and q or false
        end
        return seen[id] or nil
    end
    return function(id)
        if not (src and src.get) then return 0 end
        return #ns.focus.Before(id, get, function(p) return ns.quests:IsCompleted(p) end)
    end
end
local function none() end
-- What each of the zones gives, from what's kept: nothing is asked of the game. -> { [zone's tally] = ZR.Of's }
-- kindOf: W.Recount has new ones it hasn't put on the quests yet; items: the job's, not kept yet
function ZR.Fill(list, kindOf, breathe, items)
    local s, out = store(), {}
    breathe = breathe or none
    local o = { got = s.got, items = items or s.items, roles = ns.keepSets.CountRoles(), after = before(breathe) }
    for _, z in ipairs(list or {}) do
        out[z] = ZR.Of(z.list, kindOf or nowKind, o)
        breathe()
    end
    return out
end
-- Put on the zones at once. What counts in a near tie (W.Suggest) only when every zone's is known.
function ZR.Put(list, ups)
    local s = store()
    local settled = ZR.Settled(list, nowKind, s.got, s.items, ZR.failed, ZR.failedItem)
    for _, z in ipairs(list or {}) do
        z.ups = ups[z]
        z.upgrades = settled and z.ups and #z.ups.rows or nil
    end
    return settled
end

-- A few at a time: each that's there is taken, the others are asked for, and given up after ZR.WAIT seconds.
--   try(id) -> true once it's dealt with; ask(id); lost(id)
local function few(ids, size, pause, breathe, try, ask, lost)
    local i = 1
    while ids[i] do
        local open = {}
        while ids[i] and #open < size do
            local id = ids[i]
            i = i + 1
            if not try(id) then ask(id); open[#open + 1] = id end
            breathe()
        end
        local till = E.now() + ZR.WAIT
        while #open > 0 and E.now() < till and pause(ZR.STEP) do
            for k = #open, 1, -1 do
                if try(open[k]) then table.remove(open, k) end
                breathe()
            end
        end
        for _, id in ipairs(open) do lost(id) end
    end
end

-- All of it. breathe: between two pieces; pause(secs): stand still that long (false: no time for it).
-- -> true: every zone's done; false: the zones were made anew meanwhile
function ZR.Work(list, breathe, pause)
    local s, sig = store(), ZR.Sig()
    local st = { quests = 0, game = 0, data = 0, items = 0, trusted = E.trusted() }
    ZR.stats = st
    -- (What's kept was judged against other gear: judged anew, and shown until the new answer is there.)
    local old = s.items
    local fresh = s.sig == sig and old or {}
    local view = setmetatable({}, { __index = function(_, id)
        local v = fresh[id]
        if v == nil then v = old[id] end
        return v
    end })
    -- (Put in place at the end: until then the last look's stand, or a near tie would be undecided meanwhile.)
    local failed, failedItem = {}, {}
    local function takeItems(ids)
        local todo, kinds, profs, seen = {}, {}, {}, {}
        for _, id in ipairs(ids) do
            if fresh[id] == nil and not seen[id] and not failedItem[id] then
                seen[id] = true
                kinds[id], profs[id] = E.kind(id)
                if kinds[id] == "no" then fresh[id] = false else todo[#todo + 1] = id end
                breathe()
            end
        end
        few(todo, ZR.ITEMS, pause, breathe, function(id)
            if not kinds[id] then kinds[id], profs[id] = E.kind(id) end
            if kinds[id] == "no" then fresh[id] = false return true end
            if not (kinds[id] and E.hasItem(id)) then return false end
            breathe()
            fresh[id] = E.judge(id, kinds[id], profs[id], breathe)
            st.items = st.items + 1
            return true
        end, E.askItem, function(id) failedItem[id] = "the game didn't send the item" end)
    end
    local function itemsOf(z)
        local out = {}
        for _, q in ipairs(z.list or {}) do
            for _, id in ipairs(ZR.COUNTS[q.kind] and s.got[q.id] or {}) do out[#out + 1] = id end
        end
        return out
    end
    for _, z in ipairs(list) do
        local ask = {}
        for _, q in ipairs(z.list or {}) do if ZR.COUNTS[q.kind] and not s.got[q.id] then ask[#ask + 1] = q.id end end
        few(ask, ZR.QUESTS, pause, breathe, function(id)
            if not st.trusted then failed[id] = "the game answers about another quest" return true end
            local has = E.hasQuest(id)
            if has == false then failed[id] = "the game doesn't give it" return true end
            local ids = has and E.rewards(id) or nil
            if not ids then return false end
            s.got[id] = ids
            st.game, st.some = st.game + 1, st.some or #ids > 0
            return true
        end, E.askQuest, function(id) failed[id] = "the game didn't answer" end)
        st.quests = st.quests + #ask
        takeItems(itemsOf(z))
        if W.zones ~= list then return false end
        -- (Filled in from the top: the zone with the most XP is read first.)
        z.ups = ZR.Fill({ z }, nil, breathe, view)[z]
    end
    -- The quest data add-on, where the game said nothing. (Not one reward in many quests: that's no answer either.)
    local want = {}
    for id in pairs(failed) do want[id] = true end
    if st.game >= 20 and not st.some then
        st.silent = true
        for _, z in ipairs(list) do
            for _, q in ipairs(z.list or {}) do if s.got[q.id] and #s.got[q.id] == 0 then want[q.id] = true end end
        end
    end
    if next(want) then
        local found, why = E.fromData(want, breathe)
        st.why = why
        for id, ids in pairs(found or {}) do
            ids.data = true
            s.got[id], failed[id] = ids, nil
            st.data = st.data + 1
        end
        if found then for _, z in ipairs(list) do takeItems(itemsOf(z)) end end
    end
    if W.zones ~= list then return false end
    -- (Only what these zones need is kept.)
    local got, items = {}, {}
    for _, z in ipairs(list) do
        for _, q in ipairs(z.list or {}) do
            got[q.id] = s.got[q.id]
            for _, id in ipairs(got[q.id] or {}) do items[id] = fresh[id] end
        end
    end
    if st.silent and st.data == 0 then got = {} end   -- (nothing learned: asked again another time)
    local ups = ZR.Fill(list, nil, breathe, items)
    s.got, s.items, s.sig = got, items, sig
    ZR.failed, ZR.failedItem = failed, failedItem
    ZR.Put(list, ups)
    return true
end

-- Is there something to work out?
function ZR.Due()
    if not (W.zones[1] and W.zones[1].take) or W.scanning then return false end
    local s = store()
    if s.sig == nil or s.sig ~= ZR.Sig() then return true end
    if not ZR.Settled(W.zones, nowKind, s.got, s.items, ZR.failed, ZR.failedItem) then return true end
    return (next(ZR.failed) or next(ZR.failedItem)) ~= nil and E.now() - (ZR.ranAt or 0) > ZR.AGAIN
end
-- Out of fights and dungeons; h.nap: seconds it stands still first.
local outside = ns.perf.OutOfFights(2)
local function later(_, go, h)
    local function look()
        if ns.inside.Where() then ns.perf.Later(15, look) else outside(0, go, h) end
    end
    local nap = h and h.nap
    if nap then h.nap = nil; ns.perf.Later(nap, look) else look() end
end
-- You look at the zones: what changed is worked out again. -> true: it began
function ZR.Look()
    if ZR.job or ns.inside.Where() or not ZR.Due() then return false end
    local job
    local list = W.zones
    job = ns.perf.Spread(ZR.JOB, function(breathe, _, wait)
        local function pause(secs) job.nap = secs; return wait() end
        while W.recounting do if not pause(1) then break end end
        if W.zones ~= list then return false end
        return ZR.Work(list, breathe, pause)
    end, function(ok, whole)
        ZR.job, ZR.ranAt = nil, E.now()
        ZR.stats = ZR.stats or {}
        ZR.stats.ms, ZR.stats.frames, ZR.stats.longest = job.spent, job.slices, job.longest
        wipe(answered)
        if ok and whole and W.zones == list then W.Suggest(list) end
    end, later)
    job.ms = ZR.MS
    ZR.job = job
    return true
end

-- Once a login, when the zones are there. (A kept answer that still holds: nothing to do.)
function ZR.First(tries)
    if ZR.begun then return end
    if not (W.zones[1] and W.zones[1].take) or W.scanning or W.recounting then
        if (tries or 0) < 30 then ns.perf.Later(5, function() ZR.First((tries or 0) + 1) end) end
        return
    end
    ZR.begun = true
    ZR.Look()
end
ns:On("PLAYER_ENTERING_WORLD", function()
    if not ZR.begun then ns.startUp.Queue("zone rewards", "advice", function() ZR.First() end, 30, { after = "where next" }) end
end)

-- A zone's row under the mouse: its tooltip follows Ctrl. (The row's own OnEnter fills it, from the row's tipLines, which
-- are made as they're asked for: N.ZoneMenuItems.)
function ZR.CtrlChanged()
    local row = GameTooltip:IsShown() and GameTooltip.GetOwner and GameTooltip:GetOwner() or nil
    if not (type(row) == "table" and type(row.item) == "table" and row.item.zoneRow) then return false end
    local fn = row:GetScript("OnEnter")
    if fn then fn(row) end
    return fn ~= nil
end
ns.nav.OnCtrl(ZR.CtrlChanged)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
-- Pure: "3 the game didn't answer, 1 ...", most first.
function ZR.Whys(failed)
    local n, list = {}, {}
    for _, why in pairs(failed) do n[why] = (n[why] or 0) + 1 end
    for why in pairs(n) do list[#list + 1] = why end
    table.sort(list, function(a, b) if n[a] ~= n[b] then return n[a] > n[b] end return a < b end)
    for i, why in ipairs(list) do list[i] = n[why] .. " " .. why end
    return table.concat(list, ", ")
end
function ZR.Lines()
    local s, st = store(), ZR.stats
    local quests, data, looked, good = 0, 0, 0, 0
    for _, ids in pairs(s.got) do quests = quests + 1; if ids.data then data = data + 1 end end
    for _, it in pairs(s.items) do looked = looked + 1; if it then good = good + 1 end end
    local out = { string.format("  what their quests give: %d quests known (%d from the quest data, the rest from the game), %d rewards looked at, %d of use to you%s%s",
        quests, data, looked, good, ZR.job and "; being read now" or "",
        #W.zones > 0 and not ZR.job and ZR.Due() and "; to be worked out again when you look" or "") }
    local whys, whyItems = ZR.Whys(ZR.failed), ZR.Whys(ZR.failedItem)
    if whys ~= "" then out[#out + 1] = "      quests not read: " .. whys end
    if whyItems ~= "" then out[#out + 1] = "      rewards not read: " .. whyItems end
    if st then
        out[#out + 1] = string.format("      last time: %d quests asked, %d answered by the game, %d by the quest data%s, %d rewards judged; %.1f ms in %d frames, the longest %.1f ms%s%s",
            st.quests or 0, st.game or 0, st.data or 0, st.why and (" (" .. st.why .. ")") or "", st.items or 0, st.ms or 0, st.frames or 0, st.longest or 0,
            st.trusted == false and "; the game answers about another quest than the one asked" or "", st.silent and "; the game named no reward at all" or "")
    end
    for i, z in ipairs(W.zones) do
        if i > W.SHOW then break end
        if z.ups then
            out[#out + 1] = string.format("    %s: %s; %d rewards looked at, %d quests not known", tostring(z.name), ZR.RowWords(z.ups) or "nothing for you", z.ups.looked, z.ups.unread)
            for _, r in ipairs(all(z.ups)) do
                out[#out + 1] = string.format("      %s%s: %s (%d), %s", ZR.Name(r), r.gain and (" " .. ns.keepSets.Plus(r.gain)) or "", tostring(r.quest.name), r.quest.id, ZR.When(r))
            end
        end
    end
    return out
end
