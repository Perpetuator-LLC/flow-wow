-------------------------------------------------------------------------------
-- Flow - Quests/RepGood.lua
-- What the reputation on Flow Top Bar is good for (ns.repGood, 26.53.199).
--
-- "Is there certain things I should be farming reputation for ... I'm currently still on the Gelkis clan centaur ... I
-- don't know that I get a lot of benefit out of it." The strip said how far along it was, and nothing of why you'd care.
-- Its tooltip, the same over the strip and over the Reputation item (InfoBar.lua), says in four lines at most:
--
--   Friendly: 1,390 to Honored
--   In your log: Ongeku +1,000. 3 more to take, most in Desolace.      which quests raise it; one that costs a lot is named
--   At Honored: 2 things you could use                                 what its vendors sell for a standing
--   Hold Ctrl for details                                              the lists
--
-- The quests come from the quest data (Questie) while you play: which quests touch this faction (RG.Index, read once for the
-- faction you show), then only those few are asked what they are to you now (WhereNext.lua W.Kind). All of it only when the
-- tooltip is asked for, over frames, kept until your log, level or standing changes; nothing in a fight or a dungeon.
--
-- The vendors come from the game: a thing that needs a standing says so in the vendor's own tooltip, in one of two ways:
--   "Requires Argent Dawn - Honored"        the item's own need: the faction is named (the game's ITEM_REQ_REPUTATION)
--   "Requires Honored with this faction."   the vendor's condition: seen on Forever at the vendors who take Merchant's
--                                           Favor. Whose faction is in the vendor's own tooltip.
-- Each is kept for its faction, for all your characters (ns.db.facts.repSells), no more than RG.ITEMS a faction and
-- RG.FACTIONS of them. Flow has no list of rewards of its own, and the quest data doesn't say who sells for which faction:
-- until a vendor has shown something the tooltip says none has been seen, not that there is one.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local RG = {}
ns.repGood = RG

RG.A_LOT = 500        -- a quest in your log that costs this much is named
RG.IN_LOG = 2         -- quests of your log named without Ctrl
RG.LIST = 5           -- lines of each list with Ctrl
RG.ITEMS, RG.FACTIONS, RG.VENDORS = 60, 30, 4   -- kept of what vendors sell
RG.IDS = 3000         -- the game's faction numbers looked through for a vendor's faction
RG.AGAIN = 5          -- seconds before things the game hadn't sent yet are asked about again
RG.TOP = 8            -- the highest standing
RG.PERF, RG.SHOP_PERF = "reputation: what it's good for", "reputation: what a vendor asks"

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.repSells = saved.facts.repSells or {}
end)
local function store() return ns.db and ns.db.facts and ns.db.facts.repSells or {} end

-------------------------------------------------------------------------------
-- Words (pure)
-------------------------------------------------------------------------------

-- "1,390"
function RG.Num(n)
    local s = tostring(math.floor(math.abs(n) + 0.5))
    while true do
        local more, k = s:gsub("^(%d+)(%d%d%d)", "%1,%2")
        s = more
        if k == 0 then break end
    end
    return (n < 0 and "-" or "") .. s
end
-- The line about the standing. v: the bar's reading { label, reaction, min, max, value }; labelOf(n) -> the game's word.
function RG.Standing(v, labelOf)
    if type(v) ~= "table" or type(v.label) ~= "string" then return nil end
    local nextWord = v.reaction and v.reaction < RG.TOP and labelOf and labelOf(v.reaction + 1)
    if v.reaction and v.reaction >= RG.TOP then return v.label .. ": the highest standing" end
    if not (nextWord and v.max and v.value) then return nil end
    return string.format("%s: %s to %s", v.label, RG.Num(math.max(0, v.max - v.value)), nextWord)
end
local function signed(n) return (n >= 0 and "+" or "-") .. RG.Num(math.abs(n)) end
-- The line about quests. q: RG.Quests' answer -> words or nil
function RG.QuestWords(q)
    if not q then return nil end
    local s = {}
    if #q.log > 0 then
        local names = {}
        for i = 1, math.min(RG.IN_LOG, #q.log) do names[i] = q.log[i].name .. " " .. signed(q.log[i].rep) end
        s[1] = "In your log: " .. table.concat(names, ", ") .. (#q.log > RG.IN_LOG and string.format(" and %d more", #q.log - RG.IN_LOG) or "") .. "."
    end
    for _, e in ipairs(q.cost) do
        if -e.rep >= RG.A_LOT then s[#s + 1] = string.format("%s costs you %s.", e.name, RG.Num(-e.rep)) break end
    end
    if #q.take > 0 then
        local where = q.zone and ((#q.take == 1 or q.only) and ", in " or ", most in ") .. q.zone or ""
        s[#s + 1] = (#q.log > 0 and string.format("%d more to take", #q.take) or string.format("%d quest%s to take", #q.take, #q.take == 1 and "" or "s")) .. where .. "."
    end
    return #s > 0 and table.concat(s, " ") or nil
end
-- The line about its vendors. s: RG.Shop's answer; labelOf -> words or nil (still being asked)
RG.UNSEEN = "Sold for a standing: nothing seen yet"
function RG.ShopWords(s, labelOf)
    if not s then return nil end
    if s.seen == 0 then return RG.UNSEEN end
    local function things(n) return string.format("%d thing%s", n, n == 1 and "" or "s") end
    local at = s.at and tostring(labelOf(s.at) or "a higher standing")
    if at and s.now > 0 then return string.format("You could use: %s now, %d more at %s", things(s.now), s.n, at) end
    if at then return string.format("At %s: %s you could use", at, things(s.n)) end
    if s.now > 0 then return string.format("For sale to you now: %s you could use", things(s.now)) end
    if s.pending > 0 then return nil end
    return "Sold for a standing: nothing you could use"
end
function RG.Name(id) return ns.itemName.Say(id) end   -- (asked as it's drawn: the game may have sent it since)
local function itemLine(e, labelOf)
    return string.format("  %s: %s%s%s", tostring(labelOf(e.s) or "?"), RG.Name(e.id), e.p and (", " .. ns.Money(e.p)) or "", e.why and (" (" .. e.why .. ")") or "")
end
-- The whole section under the heading. info: { quests, shop } or nil (not worked out yet); full: Ctrl. -> lines
function RG.Lines(v, info, labelOf, full)
    local out = {}
    local function add(l) if l then out[#out + 1] = l end end
    local width = v.max and v.min and v.max - v.min or 0
    add(RG.Standing(v, labelOf) or v.label)
    local q, s = info and info.quests, info and info.shop
    if not full then
        add(RG.QuestWords(q))
        add(RG.ShopWords(s, labelOf))
        out[#out + 1] = ns.tipRows.HINT
        return out
    end
    if width > 0 and v.value then
        add(string.format("%s of %s (%d%%). Each mark on the strip: 10%%", RG.Num(v.value - v.min), RG.Num(width), math.floor((v.value - v.min) / width * 100)))
    end
    local function list(head, rows, say)
        if #rows == 0 then return end
        add(head)
        local lines = {}
        for i, e in ipairs(rows) do lines[i] = say(e) end
        for _, l in ipairs((ns.tipRows.Cut(lines, RG.LIST, "  and %d more"))) do add(l) end
    end
    if q then
        local function row(e) return string.format("  %s %s", e.name, signed(e.rep)) end
        list("In your log:", q.log, row)
        list("In your log, costs you this reputation:", q.cost, row)
        list("To take now, near your level:", q.take, function(e)
            return string.format("  %s (%d) %s%s", e.name, e.level or 0, signed(e.rep), e.zone and (", " .. e.zone) or "")
        end)
    end
    if s then
        if s.seen == 0 then add(RG.UNSEEN .. ". Flow reads it when you open a vendor.")
        else
            list("You could use:", s.use, function(e) return itemLine(e, labelOf) end)
            if #s.rest > 0 then list("Also sold for a standing:", s.rest, function(e) return itemLine(e, labelOf) end) end
            add(s.who and ("Sold by " .. s.who) or nil)
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The quests that touch it
-------------------------------------------------------------------------------

-- Pure: what a quest's reward does to one faction: the quest data's { { faction, amount } } -> a number (a loss below 0), or nil
function RG.RepOf(pairs_, fid)
    local sum
    for _, r in ipairs(type(pairs_) == "table" and pairs_ or {}) do
        if type(r) == "table" and tonumber(r[1]) == fid and tonumber(r[2]) then sum = (sum or 0) + tonumber(r[2]) end
    end
    return sum ~= 0 and sum or nil
end
-- Pure: the quests sorted out. list: { { id, name, level, zone, rep, kind } }, kind: "log", W.Kind's answers, "low" or "done".
-- A quest that costs this reputation never counts as one that gives it. -> { log, cost, take, zone (most of take), only, left = { [kind] = names } }
function RG.Quests(list)
    local out = { log = {}, cost = {}, take = {}, left = {} }
    local zones = {}
    for _, e in ipairs(list) do
        if e.kind == "log" then
            table.insert(e.rep > 0 and out.log or out.cost, e)
        elseif e.rep > 0 and e.kind == "take" then
            out.take[#out.take + 1] = e
            if e.zone then zones[e.zone] = (zones[e.zone] or 0) + 1 end
        else
            local why = e.rep < 0 and "costs it" or e.kind
            out.left[why] = out.left[why] or {}
            table.insert(out.left[why], tostring(e.name))
        end
    end
    local function most(a, b)
        if math.abs(a.rep) ~= math.abs(b.rep) then return math.abs(a.rep) > math.abs(b.rep) end
        return a.id < b.id
    end
    for _, k in ipairs({ "log", "cost", "take" }) do table.sort(out[k], most) end
    for z, n in pairs(zones) do
        if not out.zone or n > zones[out.zone] or (n == zones[out.zone] and z < out.zone) then out.zone = z end
    end
    out.only = out.zone and zones[out.zone] == #out.take or nil
    return out
end

-- Every quest that touches a faction: { [quest] = amount }. Read once for the faction shown (the quest data doesn't change).
RG.index = {}   -- { fid, by = { [id] = amount }, n }
function RG.Index(src, fid, breathe)
    if RG.index.fid == fid then return RG.index.by end
    local by, n = {}, 0
    local ids = src.allIds()
    for _, id in ipairs(ids) do
        local rewards
        if src.rep then rewards = src.rep(id)
        else
            local q = src.get(id)
            rewards = q and q.raw and q.raw.reputationReward
        end
        local rep = RG.RepOf(rewards, fid)
        if rep then by[id] = rep; n = n + 1 end
        breathe()
    end
    if #ids > 0 then RG.index = { fid = fid, by = by, n = n } end   -- (none: the quest data isn't ready yet)
    return by
end
-- What each is to you now. -> RG.Quests' answer, or nil (no quest data)
function RG.Look(fid, breathe)
    local Q, W = ns.quests, ns.whereNext
    local src = Q:Source()
    if not (fid and src and src.allIds and src.get) then return nil end
    local by = RG.Index(src, fid, breathe)
    local o, level = W.AskNow(), UnitLevel("player") or 0
    breathe()
    local list = {}
    for id, rep in pairs(by) do
        local q = src.get(id)
        if q then
            local kind
            if Q:InLog(id) then kind = "log"
            elseif Q:IsCompleted(id) then kind = "done"
            else
                kind = W.Kind({ id = id, raw = q.raw, level = q.level, giver = (q.starter or q.objectStarter) and true or false }, o) or "done"
                if kind == "take" and (q.level or 0) < level - ns.nav.LOW_QUEST_BELOW then kind = "low" end
            end
            list[#list + 1] = { id = id, name = q.name or ("quest " .. id), level = q.level, rep = rep, kind = kind,
                zone = q.zoneId and Q:ZoneName(q.zoneId) or nil }
        end
        breathe()
    end
    return RG.Quests(list)
end

-------------------------------------------------------------------------------
-- What vendors sell for a standing
-------------------------------------------------------------------------------

local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")) end
-- Pure: the standing a thing needs, from its tooltip's lines ({ left } or text). words: { [the game's word] = its number };
-- fmt: the game's "Requires %s - %s"; head: its "Requires ". -> standing, the faction named (nil: the vendor's own), the line; or nil
function RG.Need(lines, words, fmt, head)
    local pat = "^" .. fmt:gsub("%%%d%$s", "%%s"):gsub("[%(%)%.%-%+%[%]%?%*%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
    for _, l in ipairs(lines or {}) do
        local t = type(l) == "table" and l.left or l
        if type(t) == "string" and t ~= "" then
            t = plain(t)
            local faction, word = t:match(pat)
            if faction and words[word] then return words[word], faction, t end
            if head ~= "" and t:sub(1, #head) == head then
                local rest = t:sub(#head + 1)
                for w, n in pairs(words) do
                    if rest:sub(1, #w) == w and not rest:sub(#w + 1, #w + 1):find("[%a\128-\255]") then
                        local who = rest:sub(#w + 1):match("^ with (.-)%.?$")
                        return n, who and who ~= "this faction" and who or nil, t
                    end
                end
            end
        end
    end
    return nil
end
-- Pure: a thing kept for its faction. all: the store; who: { id, name, map, x, y }; price: copper each, or nil -> true when new or changed
function RG.Note(all, faction, itemId, standing, price, who, now)
    local f = all[faction]
    if not f then
        f = { items = {}, who = {} }
        all[faction] = f
    end
    f.at = now
    local o = f.items[itemId]
    f.items[itemId] = { s = standing, p = price, t = now }
    if who and who.id then f.who[who.id] = { name = who.name, map = who.map, t = now } end
    return o == nil or o.s ~= standing or o.p ~= price
end
-- Pure: no more than `max` of a list of records, the longest unseen let go first. timeOf(record)
function RG.Trim(list, max, timeOf)
    local keys = {}
    for k in pairs(list) do keys[#keys + 1] = k end
    if #keys <= max then return 0 end
    table.sort(keys, function(a, b)
        local ta, tb = timeOf(list[a]) or 0, timeOf(list[b]) or 0
        if ta ~= tb then return ta > tb end
        return tostring(a) < tostring(b)
    end)
    for i = max + 1, #keys do list[keys[i]] = nil end
    return #keys - max
end
function RG.Tidy(all)
    local function t(r) return r.t end
    for _, f in pairs(all) do RG.Trim(f.items, RG.ITEMS, t); RG.Trim(f.who, RG.VENDORS, t) end
    RG.Trim(all, RG.FACTIONS, function(f) return f.at end)
end

-- The game's side (the tests stand in for each).
function RG.Label(n)
    local w = _G["FACTION_STANDING_LABEL" .. tostring(n)]
    return type(w) == "string" and w or nil
end
function RG.Words()
    local out = {}
    for n = 1, RG.TOP do
        for _, name in ipairs({ "FACTION_STANDING_LABEL" .. n, "FACTION_STANDING_LABEL" .. n .. "_FEMALE" }) do
            if type(_G[name]) == "string" then out[_G[name]] = n end
        end
    end
    return out
end
function RG.Format() return ITEM_REQ_REPUTATION or "Requires %s - %s", (ITEM_REQ_SKILL or "Requires %s"):match("^(.-)%%s") or "Requires " end
local function tipLines(getter, arg)
    local get = C_TooltipInfo and C_TooltipInfo[getter]
    if not get then return nil end
    local ok, data = pcall(get, arg)
    if not (ok and type(data) == "table" and type(data.lines) == "table") then return nil end
    local out = {}
    for _, l in ipairs(data.lines) do out[#out + 1] = { left = A.Safe(l.leftText) or "" } end
    return out
end
function RG.ShopLines(i) return tipLines("GetMerchantItem", i) end
function RG.NpcLines() return tipLines("GetUnit", "npc") end
function RG.FactionName(id)
    local ok, d = pcall(function() return C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(id) end)
    if ok and type(d) == "table" then return A.Safe(d.name) end
    if ok and GetFactionInfoByID then
        local okN, name = pcall(GetFactionInfoByID, id)
        return okN and A.Safe(name) or nil
    end
end
-- Pure: the faction a creature's tooltip names: a line under its name that is a faction's. isFaction(text) -> bool
function RG.FactionOf(lines, isFaction)
    for i = 2, #(lines or {}) do
        local t = plain(lines[i].left or "")
        if t ~= "" and isFaction(t) then return t end
    end
    return nil
end
-- RG.names: { [a faction's name] = true }, every one the game has: read once, and only at a vendor who says "this faction"
local function allNames(breathe)
    if RG.names then return RG.names end
    local out = {}
    for id = 1, RG.IDS do
        local n = RG.FactionName(id)
        if type(n) == "string" and n ~= "" then out[n] = true end
        breathe()
    end
    RG.names = out
    return out
end

-- The vendor whose window is open, read over frames; still(): is it the same one? (another's things are never kept as its). -> how many things need a standing, how many the game hadn't sent
function RG.ReadShop(breathe, who, npc, still)
    local words, fmt, head = RG.Words(), RG.Format()
    local said, n, half, new = {}, 0, 0, 0
    local mine   -- the vendor's own faction: false when nothing says it
    local function own()
        if mine == nil then
            local all = allNames(breathe)
            mine = RG.FactionOf(npc, function(t) return all[t] end) or false
        end
        return mine or nil
    end
    for i = 1, A.MerchantCount() do
        if still and not still() then break end
        local it = A.MerchantItem(i)
        local lines = it and RG.ShopLines(i)
        if lines then
            if not ns.gear.TipWhole(lines, nil, false, RETRIEVING_ITEM_INFO) then half = half + 1 end
            local s, faction, line = RG.Need(lines, words, fmt, head)
            if s then
                n = n + 1
                said[line] = (said[line] or 0) + 1
                faction = faction or own()
                local price = it.price > 0 and math.ceil(it.price / math.max(it.stack, 1)) or nil
                if faction and RG.Note(store(), faction, it.id, s, price, who, time()) then new = new + 1 end
            end
        end
        breathe()
    end
    if n > 0 then RG.Tidy(store()); RG.Changed() end
    RG.lastShop = { name = who.name, n = n, half = half, new = new, said = said, faction = mine }
    return n, half
end
function RG.ShopOpened(again)
    if ns.InFight() or ns.Paused() or ns.tests.running then return false end
    local guid, name = A.Safe(UnitGUID("npc")), A.Safe(UnitName("npc"))
    if type(name) ~= "string" or A.MerchantCount() == 0 then return false end
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    local who = { id = ns.places and ns.places.NpcIdOf and ns.places.NpcIdOf(guid), name = name, map = p and p.map }
    local npc = RG.NpcLines()
    local function still() return A.Safe(UnitGUID("npc")) == guid and A.MerchantCount() > 0 end
    ns.perf.Spread(RG.SHOP_PERF, function(breathe) return RG.ReadShop(breathe, who, npc, still) end, function(ok, _, half)
        -- (Something the game hadn't sent: once more, if it's still the same vendor.)
        if ok and half > 0 and not again then
            ns.perf.Later(1.5, function() if guid and still() then RG.ShopOpened(true) end end)
        end
    end, ns.perf.OutOfFights(2))
    return true
end
ns:On("MERCHANT_SHOW", function() ns.perf.Later(0.6, function() RG.ShopOpened() end) end)

-- Could you use it? Judged as a zone's quest rewards are (Nav/ZoneRewards.lua E): an upgrade for a spec you keep a set for,
-- or a recipe of your profession you don't know. -> true, why / false, why / nil (the game hasn't sent it yet)
function RG.Use(id, breathe)
    local E = ns.zoneRewards.E
    local kind, prof = E.kind(id)
    if not kind or kind == "no" or A.Count(id) > 0 then return false end
    if not E.hasItem(id) then E.askItem(id) return nil end
    if kind == "recipe" then
        -- (Its tooltip read fresh: what's kept of one doesn't hear that you learned it.)
        local what, need = ns.disposition.RecipeAdvice(prof, A.Skill(prof), (ns.gear.ReadTip("item:" .. id)), _G.ITEM_SPELL_KNOWN)
        if what ~= "learn" and what ~= "later" then return false end
        return true, prof .. (what == "later" and " " .. need or "")
    end
    local r = E.judge(id, kind, prof, breathe)
    if not r then return false end
    local role, gain = ns.keepSets.BestGain(r.diffs, ns.keepSets.CountRoles())
    if not role then return false end
    local why, from = ns.keepSets.Plus(gain) .. " for " .. tostring(ns:RoleName(role)), tonumber((select(5, A.ItemInfo(id)))) or 0
    if from > (UnitLevel("player") or 0) then return false, why .. ", from level " .. from end
    return true, why
end
-- What's known to be sold for a faction's standing, to you. rec: its record in the store or nil; use(id) -> RG.Use's.
-- -> { seen, use, rest, pending, now (how many you can buy already), at (the next
-- standing with something for you), n (how many there), who }
function RG.Shop(rec, mine, use, breathe)
    local s = { seen = 0, use = {}, rest = {}, pending = 0, now = 0, n = 0 }
    local ids = {}   -- (a list of its own: a vendor read meanwhile adds to the record)
    for id in pairs(rec and rec.items or {}) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        local e = rec.items[id] or {}
        s.seen = s.seen + 1
        local good, why = use(id, breathe)
        if good == nil then s.pending = s.pending + 1 end
        table.insert(good and s.use or s.rest, { id = id, s = e.s or 0, p = e.p, why = why })
        if breathe then breathe() end
    end
    local function near(a, b) if a.s ~= b.s then return a.s < b.s end return a.id < b.id end
    table.sort(s.use, near); table.sort(s.rest, near)
    for _, e in ipairs(s.use) do
        if mine and e.s <= mine then s.now = s.now + 1
        elseif not s.at or e.s == s.at then s.at, s.n = e.s, s.n + 1 end
    end
    local last
    for _, w in pairs(rec and rec.who or {}) do if not last or (w.t or 0) > (last.t or 0) then last = w end end
    if last then
        local ok, map = pcall(function() return last.map and C_Map.GetMapInfo(last.map) end)
        local zone = ok and type(map) == "table" and A.Safe(map.name)
        s.who = last.name .. (zone and (" in " .. zone) or "")
    end
    return s
end

-------------------------------------------------------------------------------
-- Asked by the tooltip
-------------------------------------------------------------------------------

local gen = 0
function RG.Changed() gen = gen + 1 end
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "SKILL_LINES_CHANGED" }) do
    ns:On(ev, RG.Changed)
end
-- Pure: what an answer stands for; another, and it's worked out again.
function RG.Stamp(v, g, roles) return table.concat({ tostring(v.id), v.name, tostring(v.value), tostring(g), tostring(roles) }, " ") end
-- Pure: work it out now? info: the last answer; busy: under way, a fight, a dungeon -> bool
function RG.Due(info, stamp, now, busy)
    if busy then return false end
    return not info or info.stamp ~= stamp or (info.shop.pending > 0 and now - info.t > RG.AGAIN)
end

-- v: the bar's reading of the faction you watch. -> what's known now ({ quests, shop }, of this faction) or nil; what has
-- changed since is worked out over frames, and `done` runs when it's there.
function RG.Ask(v, done)
    if type(v) ~= "table" or not v.name then return nil end
    local stamp = RG.Stamp(v, gen, ns.roles.gen)
    local info = RG.info and RG.info.name == v.name and RG.info or nil
    if RG.Due(info, stamp, GetTime(), RG.job or ns.InFight() or ns.Paused() or ns.tests.running) then
        RG.job = ns.perf.Spread(RG.PERF, function(breathe)
            local rec = store()[v.name]
            return { name = v.name, id = v.id, stamp = stamp, quests = RG.Look(v.id, breathe),
                shop = RG.Shop(rec, v.reaction, RG.Use, breathe) }
        end, function(ok, got)
            RG.job = nil
            if not ok then return end
            got.t = GetTime()
            RG.info = got
            if done then done() end
        end, ns.perf.OutOfFights(2))
        RG.job.hand = true   -- (you're looking at it)
    end
    return info
end
-- The tooltip's lines under the faction's name.
function RG.TipLines(v, full, done) return RG.Lines(v, RG.Ask(v, done), RG.Label, full) end

-------------------------------------------------------------------------------
-- The diagnostics ("--- reputation"): only what has been worked out; nothing is begun for them.
-------------------------------------------------------------------------------
RG.LEFT = { done = "done", after = "after another quest", level = "above your level", low = "far below you", dungeon = "a dungeon you haven't picked",
    hidden = "skipped", found = "found, not given", ["not"] = "not for you", ["costs it"] = "cost it" }
function RG.Report(v, info, index, all, shop)
    local out = {}
    if type(v) ~= "table" then out[1] = v == false and "no faction shown" or "the faction shown can't be read"
    else out[1] = string.format("shown: %s (faction %s), standing %s, %s of %s to %s", tostring(v.name), tostring(v.id), tostring(v.reaction), tostring(v.value), tostring(v.min), tostring(v.max)) end
    if not info then out[#out + 1] = "its tooltip hasn't been asked for this session"
    else
        out[#out + 1] = string.format("worked out for %s (faction %s); %s", info.name, tostring(info.id),
            index.fid == info.id and index.n and (index.n .. " quest(s) in the quest data touch it") or "no quest data for it")
        local q = info.quests
        local function some(list, say)
            local t = {}
            for i = 1, math.min(6, #list) do t[i] = say(list[i]) end
            return table.concat(t, ", ") .. (#list > 6 and ", ..." or "")
        end
        for _, k in ipairs(q and { "log", "cost", "take" } or {}) do
            out[#out + 1] = string.format("  %s %d: %s", k, #q[k], some(q[k], function(e) return string.format("%s [%d] %d", e.name, e.id, e.rep) end))
        end
        local kinds = {}
        for k in pairs(q and q.left or {}) do kinds[#kinds + 1] = k end
        table.sort(kinds)
        for _, k in ipairs(kinds) do out[#out + 1] = string.format("  not counted, %s: %d (%s)", RG.LEFT[k] or k, #q.left[k], some(q.left[k], tostring)) end
        local s = info.shop
        out[#out + 1] = string.format("  sold for a standing: %d seen, %d of use, %d not sent by the game yet", s.seen, #s.use, s.pending)
    end
    local list = {}
    for name in pairs(all) do list[#list + 1] = name end
    table.sort(list)
    out[#out + 1] = string.format("learned from vendors: %d faction(s)", #list)
    for _, name in ipairs(list) do
        local ids, who = {}, {}
        for id, e in pairs(all[name].items) do ids[#ids + 1] = string.format("%d at %d", id, e.s) end
        for _, w in pairs(all[name].who) do who[#who + 1] = tostring(w.name) end
        table.sort(ids); table.sort(who)
        out[#out + 1] = string.format("  %s: %d thing(s) (%s) from %s", name, #ids, table.concat(ids, ", ", 1, math.min(8, #ids)), table.concat(who, ", "))
    end
    if shop then
        out[#out + 1] = string.format("last vendor read: %s, %d thing(s) need a standing, %d new, %d not whole; its own faction %s", tostring(shop.name), shop.n, shop.new, shop.half,
            shop.faction == nil and "not asked for" or tostring(shop.faction or "not in its tooltip, so nothing kept"))
        for line, n in pairs(shop.said) do out[#out + 1] = string.format("  %dx \"%s\"", n, line) end
    else out[#out + 1] = "no vendor read this session" end
    return out
end
function RG.DiagLines() return RG.Report(ns.infoBar.WatchedFaction(), RG.info, RG.index, store(), RG.lastShop) end
