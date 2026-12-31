-------------------------------------------------------------------------------
-- Flow - Items/FilledCrates.lua (26.53.119)
-- A crate you've filled: known in your bags, counted as ready to deliver, handed in.
--
-- "I am trying to go get rid of these waylaid crates. I have 2 of them filled, and I think it completes the quest."
-- Flow said "2 to deliver, 0 ready" and asked for 40 Mageweave Cloth: it counted only what an earlier hand-in had taught
-- it (ns.db.crates.handIn), and it had learned nothing, from the hand-in of 10 December (before it listened) or from the
-- two fills of 29 December (below).
--
-- What makes an item a filled crate of a family ("Waylaid Crate"), surest first (FC.Judge):
--   1. known: a hand-in took one like it and the quest's count went up (handIn), or one didn't count (notFor);
--   2. known: filling a crate made it (sealedOf: a crate went from your bags and it came);
--   3. inferred, from the item itself: its name ends with the family's noun ("Sealed Expert Crate"), it's soulbound (a crate
--      to fill isn't), no vendor buys it, it's no quest item and nothing to open, and its name says "Sealed", as the game's
--      own hand-in does ("A Sealed Crate"), or a tier crates come in ("Expert"). The next hand-in confirms or corrects it.
--
-- What filling makes: your bags before and after were set against each other inside ONE bag event, with exactly one new
-- thing in it. A crate that goes in one event and the filled one that comes in the next taught nothing, nor did a first
-- fill, which brings a Shipping Label as well. FC.Fill remembers the crate that went and takes what comes after it by name.
--
-- The hand-in is a repeatable quest of its own at the same NPC, one crate each time. Flow leaves repeatables to you
-- (AutoTurnIn.lua), but these spend only what your quest asks for: with auto turn-in on it presses through a page that takes
-- nothing but a filled crate, while a quest in your log still wants some. The game has nine quests of that name and the list
-- doesn't say which takes which: one is opened for you only when a hand-in or the game's own words for it told.
-------------------------------------------------------------------------------

local _, ns = ...
local FC = {}
ns.filledCrates = FC

FC.NEAR = 60          -- seconds a filled crate may come after the crate went (the game may load the new item first)
FC.BEFORE = 5         -- seconds it may come before
FC.SEALED = "sealed"  -- the game's word for a filled one
FC.HANDIN = "A Sealed Crate"   -- what the game calls the hand-in (read 10 December), until one of yours was learned
FC.FILLS = 8          -- crates that went, kept for the diagnostics

ns:OnLoad(function(saved)
    saved.crates = saved.crates or {}
    saved.crates.notFor = saved.crates.notFor or {}   -- [itemID] = name: handed in, and the quest didn't count it
    saved.crates.fills = saved.crates.fills or {}     -- { { t, crate, made, after } }: crates that went from your bags
end)

local function lower(s) return type(s) == "string" and s:lower() or "" end
local function safe(x) return ns.api.Safe(x) end
local function db() return ns.db and ns.db.crates or {} end

-------------------------------------------------------------------------------
-- Pure: is it one?
-------------------------------------------------------------------------------

-- A family's noun: "Waylaid Crate" -> "crate". And: does a name end with it?
function FC.Noun(family) return lower(family):match("(%a+)%s*$") end
function FC.Named(name, noun) return noun ~= nil and lower(name):match("(%a+)%s*$") == noun end

-- The tiers crates come in, from the names of those seen: { expert = true, journeyman = true }.
function FC.Tiers(info)
    local out = {}
    for _, i in pairs(info or {}) do
        local name = type(i) == "table" and i.name
        if type(name) == "string" and name:find(":", 1, true) then
            local tier = ns.crateValue.Tier(name)
            if tier then out[tier:lower()] = true end
        end
    end
    return out
end
-- The tier word in a name, or nil.
function FC.TierIn(name, tiers)
    for w in lower(name):gmatch("%a+") do if tiers and tiers[w] then return w end end
    return nil
end

-- Is this item a filled crate of `family`?
--   it: { id, name, bound, sell (vendor price), quest (a quest item), opens (loot inside) }
--   facts: ns.db.crates' { handIn, notFor, sealedOf, info } and tiers (FC.Tiers)
-- -> true / false, how ("handed", "filled", "looks", "not"), why in words; nil: nothing to do with it
function FC.Judge(it, family, facts)
    local noun = FC.Noun(family)
    if not (noun and it and it.id) or ns.crates.Kind(it.name) then return nil end
    local h = facts.handIn and facts.handIn[it.id]
    if h and (FC.Named(it.name, noun) or lower(h.name):find(noun, 1, true) or lower(h.title):find(noun, 1, true)) then
        return true, "handed", "known: one was handed in and the quest counted it"
    end
    if facts.notFor and facts.notFor[it.id] then return false, "not", "known: one was handed in and the quest didn't count it" end
    for crate, sealed in pairs(facts.sealedOf or {}) do
        local i = facts.info and facts.info[crate]
        if sealed == it.id and i and ns.crates.Family(i.name) == family then
            return true, "filled", "known: filling " .. tostring(i.name) .. " made it"
        end
    end
    if not FC.Named(it.name, noun) then return nil end
    if it.quest then return false, "not", "a quest item" end
    if it.opens then return false, "not", "something to open" end
    if it.bound ~= true then return false, "not", it.bound == nil and "the game doesn't say whether it's soulbound" or "not soulbound, and a filled one is" end
    if (it.sell or 0) > 0 then return false, "not", "a vendor buys it, and not a filled one" end
    local sealed, tier = lower(it.name):find("%f[%a]" .. FC.SEALED .. "%f[%A]") ~= nil, FC.TierIn(it.name, facts.tiers)
    if not (sealed or tier) then return false, "not", "its name says neither \"Sealed\" nor a crate's tier" end
    return true, "looks", "inferred from the item: soulbound, no vendor buys it, and its name; the next hand-in tells for sure"
end

-- "2 sealed crates", "Sealed Expert Crate": n of the ready ones, in words. list: FC.InBags' counted ones.
function FC.Words(list, n, family)
    local first, name, names, same = nil, nil, 0, true
    for _, e in ipairs(list or {}) do
        local w = lower(e.name):match("^(%a+)")
        if first and w ~= first then same = false end
        first = first or w
        if e.name ~= name then names = names + 1 end
        name = e.name
    end
    if n == 1 and names == 1 then return tostring(name) end
    return string.format("%d %s %s%s", n, same and first or "filled", FC.Noun(family) or "crate", n == 1 and "" or "s")
end

-- The delivery's words and tooltip lines. o: { title (the quest), list (counted), n, family, npc, called (the hand-in's name), auto }
-- -> text, lines
function FC.Step(o)
    local text = string.format("%shand in %s%s", o.title and (o.title .. ": ") or "", FC.Words(o.list, o.n, o.family), o.npc and (" to " .. o.npc) or "")
    local names, looks = {}, false
    for _, e in ipairs(o.list or {}) do
        names[#names + 1] = (e.count or 1) > 1 and (e.count .. " " .. e.name) or e.name
        looks = looks or e.how == "looks"
    end
    local lines = { "In your bags: " .. table.concat(names, ", ") .. ".",
        string.format("Each is a hand-in of its own there, \"%s\": it can be done again and again, one crate each time.", o.called or FC.HANDIN) }
    if o.auto then lines[#lines + 1] = "Open one there and Flow presses it through for you, until your quest has enough." end
    if looks then lines[#lines + 1] = "Flow goes by what the item is: your first hand-in shows whether it counts." end
    return text, lines
end

-- The bags' words. want: FC.Wants' entry (nil: no quest wants one); npc.
function FC.Reason(want, npc)
    if want then
        return string.format("Hand it in%s for %s: a filled crate, and it still wants %d", npc and (" to " .. npc) or "", tostring(want.title or "your quest"), want.left)
    end
    return "A filled crate: handing it in" .. (npc and (" to " .. npc) or "") .. " pays " .. ns.crateValue.FAVOR .. ", and nothing else takes it"
end

-------------------------------------------------------------------------------
-- Pure: what filling a crate made
-------------------------------------------------------------------------------

-- One look at your bags. st: { went, came } kept between looks; before, now: { [id] = count }; crates: { [id] = true } those
-- to fill; at: seconds; nameOf(id); tiers; plain(id): soulbound and no vendor buys it.
-- -> what it made, the crate, seconds between (nil: can't be told, or not yet); and the crate that went in this look
function FC.Fill(st, before, now, crates, at, nameOf, tiers, plain)
    st.came = st.came or {}
    local went, many, other = nil, false, false
    for id, n in pairs(before) do
        if (now[id] or 0) < n then
            if not crates[id] then other = true elseif went then many = true else went = id end
        end
    end
    if many then went, st.went = nil, nil   -- (two kinds at once: put away or sold)
    elseif went then st.went = { id = went, at = at } end
    for i = #st.came, 1, -1 do if at - st.came[i].at > FC.BEFORE then table.remove(st.came, i) end end
    local new = {}
    for id, n in pairs(now) do
        if n > (before[id] or 0) and not crates[id] then new[#new + 1] = id; st.came[#st.came + 1] = { id = id, at = at } end
    end
    local w = st.went
    if w and at - w.at > FC.NEAR then st.went, w = nil, nil end
    if not w then return nil, nil, nil, went end
    local crate = nameOf(w.id)
    local noun, tier = FC.Noun(ns.crates.Family(crate)), lower((ns.crateValue.Tier(crate)))
    local made
    for _, c in ipairs(st.came) do
        local name = nameOf(c.id)
        local t = FC.TierIn(name, tiers)
        if FC.Named(name, noun) and (t == nil or t == tier) then
            if made and made ~= c.id then return nil, nil, nil, went end
            made = c.id
        end
    end
    -- (Called something else: only the one new thing of the same moment, soulbound and worth nothing, with the materials gone.)
    if not made and went and other and #new == 1 and plain and plain(new[1]) then made = new[1] end
    if not made then return nil, nil, nil, went end
    st.went, st.came = nil, {}
    return made, w.id, at - w.at, went
end

-------------------------------------------------------------------------------
-- Pure: the hand-in
-------------------------------------------------------------------------------

-- May Flow press a hand-in's page through? items: what it takes ({ id, name, n }); counts(id) -> a filled crate of yours;
-- left: how many your quest still wants.
function FC.MayPress(items, counts, left)
    local n = 0
    for _, it in ipairs(items or {}) do
        if not counts(it.id) then return false end
        n = n + math.max(1, tonumber(it.n) or 1)
    end
    return n > 0 and n <= (left or 0)
end

-- The hand-in to open from an NPC's list. list: { { id, title, repeatable } }; ready: FC.InBags' counted ones; learned:
-- handIn; words(id) -> the game's own objective texts of a quest. -> its place in the list, or nil
function FC.FromList(list, ready, learned, words)
    for i, q in ipairs(list or {}) do
        if q.repeatable and type(q.id) == "number" then
            for _, e in ipairs(ready or {}) do
                local h = learned and learned[e.id]
                if h and h.q == q.id then return i end
                for _, t in ipairs(words(q.id) or {}) do
                    if type(t) == "string" and t:find(e.name, 1, true) then return i end
                end
            end
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Your bags
-------------------------------------------------------------------------------

local function facts()
    local c = db()
    return { handIn = c.handIn, notFor = c.notFor, sealedOf = c.sealedOf, info = c.info, tiers = FC.Tiers(c.info) }
end
FC.Facts = facts

-- The families there are: those you've carried, and the one the game has.
function FC.Families()
    local out, seen = { "Waylaid Crate" }, { ["Waylaid Crate"] = true }
    for f in pairs(db().families or {}) do if not seen[f] then seen[f] = true; out[#out + 1] = f end end
    return out
end

-- Could it be one at all, by number or name? (Cheap: asked of everything in your bags.)
local function maybe(id, name, noun, f)
    if FC.Named(name, noun) or f.handIn and f.handIn[id] then return true end
    for _, s in pairs(f.sealedOf or {}) do if s == id then return true end end
    return false
end

-- What the game says of an item in a slot.
function FC.Item(bag, slot, link)
    local info = bag and C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
    info = type(info) == "table" and info or {}
    local sell, class
    if ns.api.ItemInfo then
        local r = { pcall(ns.api.ItemInfo, link) }
        sell, class = tonumber(r[12]), tonumber(r[13])
    end
    return { id = tonumber(link:match("item:(%d+)")), name = link:match("%[(.-)%]"), bound = bag and ns.disposition:IsBound(bag, slot),
        count = tonumber(safe(info.stackCount)) or 1, opens = safe(info.hasLoot) == true, sell = sell, quest = class == 12 }
end

-- Everything in your bags that is a filled crate of `family` or may look like one: { { id, name, count, counted, how, why } }.
function FC.InBags(family)
    local D, out, by = ns.disposition, {}, {}
    if not (D and D.EachBagItem) then return out end
    local noun, f = FC.Noun(family), facts()
    D:EachBagItem(function(bag, slot, link)
        local id, name = tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")
        if not (id and maybe(id, name, noun, f)) then return end
        local it = FC.Item(bag, slot, link)
        local counted, how, why = FC.Judge(it, family, f)
        if counted == nil then return end
        local e = by[id]
        if e and e.counted == counted then e.count = e.count + it.count return end
        e = { id = id, name = name, count = it.count, counted = counted, how = how, why = why }
        by[id], out[#out + 1] = e, e
    end)
    return out
end

-- How many you carry ready to deliver, and which.
function FC.Ready(family)
    local n, list = 0, {}
    for _, e in ipairs(FC.InBags(family)) do
        if e.counted then n = n + e.count; list[#list + 1] = e end
    end
    return n, list
end

-------------------------------------------------------------------------------
-- What your quests want, from the quest log itself (the route may be a custom one without them)
-------------------------------------------------------------------------------

-- Pure: an objective of the log as a want, or nil. text: "1/3 Waylaid Crates delivered".
function FC.WantOf(text, families)
    if type(text) ~= "string" then return nil end
    local have, need = text:match("(%d+)%s*/%s*(%d+)")
    local fam = need and ns.crateSteps.FamiliesIn(text, families)[1]
    if not fam then return nil end
    return { family = fam, left = math.max(0, tonumber(need) - tonumber(have)) }
end

-- (Their own functions: the tests stand in for them.)
function FC.Objectives(id) return ns.stepTip.Objectives(id) end
function FC.Title(id)
    local ok, t = pcall(function() return C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id) end)
    return ok and safe(t) or nil
end

local wants, wantsAt
-- { { q, index, title, family, left } }: 0 left once it has them all. now: read afresh.
function FC.Wants(now)
    if wants and not now and GetTime() - wantsAt < 1 then return wants end
    local out, families = {}, FC.Families()
    for q in pairs(ns.quests:LogIds() or {}) do
        local ok, objs = pcall(FC.Objectives, q)
        for i, o in ipairs(ok and type(objs) == "table" and objs or {}) do
            local w = FC.WantOf(safe(o.text), families)
            if w then w.q, w.index, w.title = q, i, FC.Title(q); out[#out + 1] = w end
        end
    end
    table.sort(out, function(a, b) return a.q < b.q end)
    wants, wantsAt = out, GetTime()
    return out
end
-- The first that still wants some of a family, or nil.
function FC.WantFor(family, now)
    for _, w in ipairs(FC.Wants(now)) do if w.family == family and w.left > 0 then return w end end
    return nil
end
-- How many quest q still wants of a family (0: it has them, or it's done), or nil: not known.
function FC.LeftFor(q, family)
    for _, w in ipairs(FC.Wants(true)) do if w.q == q and w.family == family then return w.left end end
    if q and ns.quests:IsCompleted(q) then return 0 end
    return nil
end
-- Who takes them: noted by the route's step (CrateSteps.lua), for the bags' words.
local function npcOf(q)
    local who = ns.db.crateValue and ns.db.crateValue.who
    if not who then return nil end
    return q and who[q] or who.last
end
function FC.NoteNpc(q, name)
    local v = ns.db.crateValue
    if not (v and type(name) == "string") then return end
    v.who = v.who or {}
    if q then v.who[q] = name end
    v.who.last = name
end
-- In one word what the bags' reason hangs on: a change forgets the verdicts.
function FC.Stamp()
    local parts = {}
    for _, w in ipairs(FC.Wants(true)) do parts[#parts + 1] = w.q .. ":" .. w.left .. ":" .. tostring(npcOf(w.q)) end
    return table.concat(parts, ",")
end

-- Kept, before anything that puts away, sells or throws out (what's left over from a quest is 1.5, "vendors won't buy it" 2).
function FC.Check(i)
    if not (i and i.id and i.name) then return nil end
    for _, family in ipairs(FC.Families()) do
        if maybe(i.id, i.name, FC.Noun(family), db()) then
            local f = FC.Facts()
            local opens = i.bag and i.link and FC.Item(i.bag, i.slot, i.link).opens or false
            if FC.Judge({ id = i.id, name = i.name, bound = i.bound, sell = i.sellPrice, quest = i.classID == 12, opens = opens }, family, f) then
                local w = FC.WantFor(family)
                return { action = "keep", reason = FC.Reason(w, npcOf(w and w.q)) }
            end
        end
    end
    return nil
end
ns:Register("disposition", "filledCrate", { order = 1.25, check = function(i) return FC.Check(i) end })

-------------------------------------------------------------------------------
-- Learning what filling makes: every change of your bags
-------------------------------------------------------------------------------

local counts, names, crateIds, state = nil, {}, {}, {}
local function look()
    local out, plain = {}, {}
    ns.disposition:EachBagItem(function(bag, slot, link)
        local id, name = tonumber(link:match("item:(%d+)")), link:match("%[(.-)%]")
        if not id then return end
        if name and name ~= "" and names[id] ~= name then
            names[id] = name
            crateIds[id] = ns.crates.Kind(name) == "fill" or nil   -- (known from the moment it's in your bags)
        end
        out[id] = (out[id] or 0) + ns.disposition.CountAt(bag, slot)
        plain[id] = plain[id] or { bag, slot, link }
    end)
    return out, function(id)
        local p = plain[id]
        local it = p and FC.Item(p[1], p[2], p[3])
        return it ~= nil and it.bound == true and it.sell == 0 and not it.quest
    end
end
local function nameOf(id)
    if names[id] then return names[id] end
    local ok, n = pcall(ns.api.ItemInfo, id)
    return ok and safe(n) or ""
end

-- What a look at your bags taught: kept, and in the list of crates that went. at: GetTime()
function FC.Learn(made, crate, after, went)
    local c = db()
    local fills = c.fills
    if went and fills then
        fills[#fills + 1] = { t = time(), crate = nameOf(went) }
        while #fills > FC.FILLS do table.remove(fills, 1) end
    end
    if not (made and crate and c.sealedOf) then return end
    local f = fills and fills[#fills]
    if f and f.crate == nameOf(crate) then f.made, f.id, f.after = nameOf(made), made, after end
    if c.info and not c.info[crate] then c.info[crate] = { name = nameOf(crate) } end
    if c.sealedOf[crate] ~= made then
        c.sealedOf[crate] = made
        ns:Log("crates", string.format("learned: filling %s [%d] made %s [%d], %.1f s after it went", nameOf(crate), crate, nameOf(made), made, after))
    end
end
ns:On("BAG_UPDATE_DELAYED", function()
    if not (ns.disposition and ns.disposition.EachBagItem) then return end
    local now, plain = look()
    local before = counts
    counts = now
    if not before then return end
    FC.Learn(FC.Fill(state, before, now, crateIds, GetTime(), nameOf, FC.Tiers(db().info), plain))
end)

-------------------------------------------------------------------------------
-- Handing in (AutoTurnIn.lua asks)
-------------------------------------------------------------------------------

-- What the hand-in page on your screen takes: { { id, name, n } }.
function FC.PageItems()
    local out = {}
    local okN, n = pcall(GetNumQuestItems)
    for i = 1, okN and tonumber(safe(n)) or 0 do
        local okI, name, _, count = pcall(GetQuestItemInfo, "required", i)
        local okL, link = pcall(GetQuestItemLink, "required", i)
        local id = okL and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        out[#out + 1] = { id = id or 0, name = okI and safe(name) or nil, n = okI and tonumber(safe(count)) or 1 }
    end
    return out
end

-- (The log may be a moment behind a hand-in: one just given counts until its number moves.)
local given
function FC.LeftNow(w)
    if given and given.q == w.q and given.left == w.left and GetTime() - given.at < 5 then return w.left - given.n end
    return w.left
end
function FC.Given(id)
    local p = FC.page
    if not (p and p.id == id) then return end
    FC.page = nil
    if given and given.q == p.q and given.left == p.left and GetTime() - given.at < 5 then given.n, given.at = given.n + p.n, GetTime()
    else given = { q = p.q, left = p.left, n = p.n, at = GetTime() } end
end

-- The page of a repeatable hand-in: does it take only a filled crate your quest wants? id: the quest on it. items: what it
-- takes (nil: the reward page, which goes by the page before it).
function FC.Page(id, items)
    if not items then
        local p = FC.page
        return p ~= nil and p.id == id and GetTime() - p.at < 60
    end
    FC.page = nil
    for _, family in ipairs(FC.Families()) do
        local w = FC.WantFor(family, true)
        if w then
            local mine = {}
            for _, e in ipairs(select(2, FC.Ready(family))) do mine[e.id] = true end
            if FC.MayPress(items, function(i) return mine[i] end, FC.LeftNow(w)) then
                local n = 0
                for _, it in ipairs(items) do n = n + math.max(1, it.n or 1) end
                FC.page = { id = id, at = GetTime(), q = w.q, left = w.left, n = n }
                return true
            end
        end
    end
    return false
end

-- The game's words for a quest that isn't in your log. It may have to load them first: asked once.
FC.asked = {}
function FC.QuestWords(id)
    local out = {}
    local ok, objs = pcall(FC.Objectives, id)
    for _, o in ipairs(ok and type(objs) == "table" and objs or {}) do
        local t = safe(o.text)
        if type(t) == "string" and t ~= "" then out[#out + 1] = t end
    end
    if #out == 0 and FC.asked[id] == nil and C_QuestLog and C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, id) end
    FC.asked[id] = table.concat(out, "; ")
    return out
end

-- The hand-in Flow opens from an NPC's list, or nil. list: { { id, title, repeatable } }
function FC.Choose(list)
    for _, family in ipairs(FC.Families()) do
        local noun = FC.Noun(family)
        local w = FC.WantFor(family, true)
        if w and FC.LeftNow(w) > 0 then
            local n, ready = FC.Ready(family)
            if n > 0 then
                local i = FC.FromList(list, ready, db().handIn, function(id)
                    for _, q in ipairs(list) do if q.id == id and lower(q.title):find(noun, 1, true) then return FC.QuestWords(id) end end
                end)
                if i then return i end
            end
        end
    end
    return nil
end
-- Is quest id a hand-in of a filled crate you carry and a quest wants? (One you've already taken, or its first page.)
function FC.Takes(id) return type(id) == "number" and FC.Choose({ { id = id, title = FC.Title(id) or FC.HANDIN, repeatable = true } }) ~= nil end

-------------------------------------------------------------------------------
-- The diagnostics (Crates.lua's section)
-------------------------------------------------------------------------------

function FC.Lines()
    local out = {}
    for _, w in ipairs(FC.Wants(true)) do
        out[#out + 1] = string.format("  your log: %s [%d] wants %d more %s(s), to %s", tostring(w.title), w.q, w.left, w.family, tostring(npcOf(w.q) or "whoever takes them"))
    end
    local any
    for _, family in ipairs(FC.Families()) do
        for _, e in ipairs(FC.InBags(family)) do
            any = true
            out[#out + 1] = string.format("  may be a filled crate: %s [%d] x%d: %s, %s", tostring(e.name), e.id, e.count, e.counted and "counted" or "not counted", e.why)
            local ok, lines = pcall(function() return ns.gear:TooltipLines("item:" .. e.id) end)
            out[#out + 1] = "    its tooltip: " .. (ok and ns.crates.Words(lines) or "not read")
        end
    end
    if not any then out[#out + 1] = "  nothing in your bags may be a filled crate" end
    for _, f in ipairs(db().fills or {}) do
        out[#out + 1] = string.format("  %s went from your bags %s: %s", tostring(f.crate), date("%d %b %H:%M:%S", f.t),
            f.made and string.format("filled, it made %s [%d] %.1f s after", f.made, f.id or 0, f.after or 0) or "nothing like a filled crate came (sold, sent or put away?)")
    end
    for id, name in pairs(db().notFor or {}) do out[#out + 1] = string.format("  handed in, and not counted: %s [%d]", tostring(name), id) end
    for id, words in pairs(FC.asked) do out[#out + 1] = string.format("  the game's words for hand-in %d: %s", id, words ~= "" and words or "none") end
    return out
end
