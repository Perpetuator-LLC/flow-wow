-------------------------------------------------------------------------------
-- Flow - Quests/DropLog.lua
-- What each kind of mob has dropped for you, counted (0.35.646).
--
-- "I have been out here and killed a tremendous amount of these things, and
-- none of them are dropping it ... the only thing that says I can get it from
-- is Saltspittle Warriors. Is that right?" Flow takes where a quest's things
-- drop from Questie, and couldn't say whether that held: it never counted.
-- Now every corpse you loot is counted by its name, with the quest items that
-- came off it:
--   ns.db.dropLog[mob name] = { n = corpses looted, items = { [itemID] = how many } }
-- A step to get something says what your own looting found ("You've looted
-- 87 Saltspittle Warriors: none dropped Page 6 (they dropped 9 other quest
-- items)"), and after many with none, that Questie may have it wrong. The
-- diagnostics list the mobs and what came off them, so a report is facts.
--
-- And everything else they drop: "I don't know if it should show drop rates of different items for each of
-- these mobs, but only when control's pressed type of thing." MobTip.lua shows it. In the same entry:
--   a     corpses looted whole, alone: in a group others may have looted it, or the game gave you a share,
--         so those count for quest items only, as before
--   l     { [itemID] = how many of those had it }, at most DL.MAX_ITEMS; junk: had something grey;
--         gear: had armor or a weapon (hundreds of different ones: one number)
--   s, k  the same for its skin: corpses skinned (or picked, mined), and what they gave
--   t     { [itemID] = { corpses, how many } }: a quest's item counted only while you needed it (26.52.92).
--         `n` has every corpse, also from before you took the quest, when it couldn't drop: its share came out low.
--   g     the profession that gathers from it, no: emptied corpses with nothing to skin (SkinLog.lua)
-- A corpse is read once, as soon as its loot is there (LOOT_READY, before auto-loot or Flow's junk filter
-- takes it) and by its GUID, so opening the window again adds nothing.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local DL = {}
ns.dropLog = DL

DL.MAX_MOBS = 400     -- mobs kept (the fewest looted go first)
DL.DOUBT = 40         -- looted this many of its droppers with none: say Questie may be wrong
DL.MAX_ITEMS = 14     -- different items kept a mob (the rarest go first)
DL.ENOUGH = 10        -- corpses before a share is said
DL.SHOWN = 5          -- items named on the tooltip

local function log() ns.db.dropLog = ns.db.dropLog or {}; return ns.db.dropLog end

-- Pure: notes one looted corpse. store: the log; mob: its name; items: { [itemID] = count }.
function DL.Note(store, mob, items)
    if type(mob) ~= "string" or mob == "" then return nil end
    local e = store[mob]
    if not e then e = { n = 0, items = {} }; store[mob] = e end
    e.n = e.n + 1
    for id, c in pairs(items or {}) do e.items[id] = (e.items[id] or 0) + c end
    return e
end

-- Pure: one corpse looted while you needed these of it, before it's counted above. needed: { itemID }; items:
-- { [itemID] = count }. What was counted before this was kept starts it off, where it had dropped at all.
function DL.NoteTry(e, needed, items)
    for _, id in ipairs(needed or {}) do
        e.t = e.t or {}
        local had = e.items and e.items[id] or 0
        local t = e.t[id] or { had > 0 and e.n or 0, had }
        e.t[id] = t
        t[1], t[2] = t[1] + 1, t[2] + (items and items[id] or 0)
    end
end

-- Pure: keeps the store small: the mobs looted least go first.
function DL.Trim(store, max)
    local names = {}
    for name in pairs(store) do names[#names + 1] = name end
    if #names <= max then return 0 end
    local function size(e) return math.max(e.n or 0, e.s or 0) end
    table.sort(names, function(a, b) return size(store[a]) < size(store[b]) end)
    local gone = 0
    for i = 1, #names - max do store[names[i]] = nil; gone = gone + 1 end
    return gone
end

-- Pure: one item more seen in a list kept small: the rarest others go.
local function seenOne(list, id, max)
    list[id] = (list[id] or 0) + 1
    local n, least, at = 0, nil, nil
    for i, c in pairs(list) do
        n = n + 1
        if i ~= id and (not least or c < least or (c == least and i < at)) then least, at = c, i end
    end
    if n > (max or DL.MAX_ITEMS) and at then list[at] = nil end
end
-- Pure: everything on one corpse you looted alone. e: its entry; items: { [itemID] = { q = quality, c = class } }.
function DL.NoteAll(e, items)
    e.a, e.l = (e.a or 0) + 1, e.l or {}
    local junk, gear = false, false
    for id, it in pairs(items or {}) do
        if it.q == 0 then junk = true
        elseif it.c == 2 or it.c == 4 then gear = true
        elseif it.c ~= 12 then seenOne(e.l, id) end   -- (a quest's own items only drop while you're on it: no share of theirs)
    end
    if junk then e.junk = (e.junk or 0) + 1 end
    if gear then e.gear = (e.gear or 0) + 1 end
end
-- Pure: what skinning one gave.
function DL.NoteSkin(e, prof, items)
    e.s, e.k, e.g, e.no = (e.s or 0) + 1, e.k or {}, prof, nil
    for id in pairs(items or {}) do seenOne(e.k, id) end
end

-- Pure: a share in words.
function DL.Share(n, of)
    local p = n / of * 100
    return p < 1 and "under 1%" or string.format("%d%%", math.floor(p + 0.5))
end
-- Pure: the items of a list, best first: one you're collecting, then what they bring in a corpse (the price
-- times how often), then the commonest. o: name(id) -> text or nil; value(id) -> copper or nil; wanted(id, name).
-- -> "Raptor Flesh 22% (you need it), Wool Cloth 41%, and 3 more"
function DL.Best(list, of, o)
    local rows, more = {}, 0
    for id, n in pairs(list or {}) do
        local name = o.name(id)
        if name then
            rows[#rows + 1] = { id = id, n = n, name = name, wanted = o.wanted and o.wanted(id, name) or false, worth = (o.value and o.value(id) or 0) * n }
        else more = more + 1 end   -- (the game hasn't sent its name yet: the next look has it)
    end
    table.sort(rows, function(a, b)
        if a.wanted ~= b.wanted then return a.wanted end
        if a.worth ~= b.worth then return a.worth > b.worth end
        if a.n ~= b.n then return a.n > b.n end
        return a.id < b.id
    end)
    local out = {}
    for i, r in ipairs(rows) do
        if i > DL.SHOWN then more = more + 1
        else out[#out + 1] = r.name .. " " .. DL.Share(r.n, of) .. (r.wanted and " (you need it)" or "") end
    end
    if more > 0 then out[#out + 1] = (#out > 0 and "and " or "") .. more .. " more" end
    return out
end
DL.DONE = { Skinning = "Skinned", Herbalism = "Picked", Mining = "Mined", Engineering = "Salvaged" }
-- Pure: the tooltip's lines for one mob's entry. -> { text }
function DL.TipLines(e, o)
    local out = {}
    if not e then return out end
    local n = e.a or 0
    if n >= DL.ENOUGH then
        local parts = DL.Best(e.l, n, o)
        if e.gear then parts[#parts + 1] = "armor or weapons " .. DL.Share(e.gear, n) end
        if e.junk then parts[#parts + 1] = "grey junk " .. DL.Share(e.junk, n) end
        out[#out + 1] = string.format("Dropped for you (%d looted): %s", n, #parts > 0 and table.concat(parts, ", ") or "nothing but coins and quest items")
    elseif n > 0 then
        out[#out + 1] = string.format("Dropped for you: too few to say yet (%d looted)", n)
    elseif (e.n or 0) > 0 then
        out[#out + 1] = "Dropped for you: nothing counted yet (Flow counts the corpses you loot alone)"
    end
    local s = e.s or 0
    if s >= DL.ENOUGH then
        local parts = DL.Best(e.k, s, o)
        out[#out + 1] = string.format("%s by you (%d): %s", DL.DONE[e.g] or "Gathered", s, #parts > 0 and table.concat(parts, ", ") or "nothing kept")
    elseif s > 0 then
        out[#out + 1] = string.format("%s by you: too few to say yet (%d)", DL.DONE[e.g] or "Gathered", s)
    end
    return out
end

-- Pure: what your looting says of an item from its droppers. -> { looted, got, others } or nil (none looted)
-- whole: it isn't a quest's own item (DL.Counts), so only the corpses read whole can say.
function DL.Tally(store, itemID, droppers, whole)
    local looted, got, others, names = 0, 0, 0, {}
    for _, mob in ipairs(droppers or {}) do
        local e = store[mob]
        if e and whole and not names[mob] then
            names[mob] = true
            local kept = 0
            for _ in pairs(e.l or {}) do kept = kept + 1 end
            local had = e.l and e.l[itemID]
            -- (A full list may have let it go: such a mob can't say "none".)
            if had or kept < DL.MAX_ITEMS then looted, got = looted + (e.a or 0), got + (had or 0) end
        elseif e and not names[mob] then
            names[mob] = true
            local try = e.t and e.t[itemID]   -- (only the corpses that could have had it)
            looted = looted + (try and try[1] or e.n or 0)
            for id, c in pairs(e.items or {}) do
                if id == itemID then got = got + (try and try[2] or c) else others = others + c end
            end
        end
    end
    if looted == 0 then return nil end
    return { looted = looted, got = got, others = others }
end

-- Pure: the words. t: DL.Tally's; who: the droppers' words; name: the item's.
function DL.Words(t, who, name, doubt)
    if not t then return nil end
    if t.got > 0 then
        return string.format("Your looting: %d of %d %s dropped %s (about 1 in %d).", t.got, t.looted, who, name, math.max(1, math.floor(t.looted / t.got + 0.5)))
    end
    local line = string.format("Your looting: %d %s, none dropped %s%s.", t.looted, who, name,
        t.others > 0 and string.format(" (they dropped %d other quest item%s)", t.others, t.others == 1 and "" or "s") or "")
    if t.looted >= (doubt or DL.DOUBT) then
        line = line .. " Questie may have where it drops wrong: look at the auction house, or ask in chat."
    end
    return line
end

-- The line for a step's details, or nil. droppers: the names Questie gave.
function DL.Line(itemID, droppers)
    local t = DL.Tally(log(), itemID, droppers, not DL.Counts(itemID))
    if not t then return nil end
    local name = (ns.api and ns.api.ItemInfo and ns.api.ItemInfo(itemID)) or ns.itemName.InStep(itemID)
    local who = #droppers == 1 and (droppers[1] .. "s") or "of them"
    return DL.Words(t, who, name)
end

-------------------------------------------------------------------------------
-- Looting
-------------------------------------------------------------------------------
local done = {}   -- corpses counted this session (their GUIDs)
function DL.ClassOf(id)
    if not (id and C_Item and C_Item.GetItemInfoInstant) then return nil end
    local ok, _, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, id)
    return ok and classID or nil
end
local function questItem(id) return DL.ClassOf(id) == 12 end
DL.Counts = questItem   -- (26.52.77: anything else is only in the log for corpses read whole: DL.Tally's whole)
-- Pure: what's in the loot window, by the corpse it came from. slots: { { id, count, q, c, from = { GUIDs } } }.
-- -> { [guid] = { [itemID] = { n, q, c } } }
function DL.ByCorpse(slots)
    local out = {}
    for _, s in ipairs(slots or {}) do
        for _, guid in ipairs(s.from or {}) do
            local items = out[guid] or {}
            out[guid] = items
            if s.id then
                local it = items[s.id] or { n = 0, q = s.q, c = s.c }
                it.n = it.n + (#s.from == 1 and s.count or 1)
                items[s.id] = it
            end
        end
    end
    return out
end
-- Pure: one loot window into the log. o: at (now), nameOf(guid) -> the dead mob's name or nil, skinning(guid, at)
-- -> profession or nil (this is its skin), alone (nobody else could have looted), done / skins (the GUIDs counted
-- before), needs(mob) -> { itemID } you still need of it (may be nil). -> corpses counted, skins counted
function DL.Take(store, corpses, o)
    local n, s = 0, 0
    for guid, items in pairs(corpses) do
        local prof = o.skinning(guid, o.at)
        local mob = not (prof and o.skins[guid]) and (prof or not o.done[guid]) and o.nameOf(guid) or nil
        if mob and prof then
            o.skins[guid], o.done[guid] = true, true   -- (its skin's window opened again isn't its loot)
            store[mob] = store[mob] or { n = 0, items = {} }
            DL.NoteSkin(store[mob], prof, items)
            s = s + 1
        elseif mob then
            o.done[guid] = true
            local quest = {}
            for id, it in pairs(items) do if it.c == 12 then quest[id] = it.n end end
            if o.needs then
                store[mob] = store[mob] or { n = 0, items = {} }
                DL.NoteTry(store[mob], o.needs(mob), quest)
            end
            local e = DL.Note(store, mob, quest)
            if e and o.alone then DL.NoteAll(e, items) end
            n = n + 1
        end
    end
    return n, s
end

-- The quest items on your route this mob drops, still needed.
local function needs(mob)
    local out = {}
    for _, g in ipairs(ns.dropTip.StepsFor(ns.nav and ns.nav.Goals and ns.rareDrops.With(ns.nav:Goals(), ns.nav.alongGoals), mob)) do
        if questItem(g.item) then out[#out + 1] = g.item end
    end
    return out
end
local skins = {}   -- corpses whose skin is counted this session
-- (A corpse out of sight in an area loot: its name from others of its number.)
local byNpc = {}
local function nameOf(guid)
    local id = ns.dropTip.NpcId(guid)
    if not id then return nil end   -- (a chest, a herb, a fishing bobber)
    for _, unit in ipairs(ns.skinLog.UNITS) do
        if A.Safe(UnitGUID(unit)) == guid then
            local name = A.Safe(UnitName(unit))
            if not A.Safe(UnitIsDead(unit)) or type(name) ~= "string" then return nil end   -- (alive: a pocket picked)
            byNpc[id] = name
            return name
        end
    end
    return byNpc[id]
end
function DL.OnLoot(event)
    local slots, target = {}, nil
    if A.Safe(UnitExists("target")) and A.Safe(UnitIsDead("target")) then target = A.Safe(UnitGUID("target")) end
    local count = A.Safe(GetNumLootItems()) or 0
    if count == 0 and event == "LOOT_READY" then return end   -- (not there yet)
    for slot = 1, count do
        local link = GetLootSlotLink and A.Safe(GetLootSlotLink(slot))
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        local _, _, num, _, quality = GetLootSlotInfo(slot)
        local from = {}
        if GetLootSourceInfo then
            local src = { pcall(GetLootSourceInfo, slot) }   -- (ok, then a GUID and how many of each corpse)
            for i = 2, src[1] and #src or 0, 2 do
                local guid = A.Safe(src[i])
                if type(guid) == "string" then from[#from + 1] = guid end
            end
        elseif type(target) == "string" then from[1] = target end
        slots[slot] = { id = id, count = tonumber(A.Safe(num)) or 1, q = tonumber(A.Safe(quality)), c = DL.ClassOf(id), from = from }
    end
    local corpses = DL.ByCorpse(slots)
    if count == 0 and type(target) == "string" then corpses[target] = {} end   -- (opened on nothing)
    if not next(corpses) then return end
    if ns.killCost then pcall(ns.killCost.Looted, corpses) end   -- (KillCost.lua: that mob died, and looting it is its time)
    DL.Take(log(), corpses, { at = GetTime(), nameOf = nameOf, skinning = ns.skinLog.Skinning, done = done, skins = skins, needs = needs,
        alone = not (IsInGroup and IsInGroup()) })
    if math.random(20) == 1 then DL.Trim(log(), DL.MAX_MOBS) end
end
ns:On("LOOT_READY", function() DL.OnLoot("LOOT_READY") end)
ns:On("LOOT_OPENED", function() DL.OnLoot("LOOT_OPENED") end)
ns:OnLoad(function(saved) saved.dropLog = saved.dropLog or {} end)

function DL.Lines()
    local store = log()
    local names = {}
    for name in pairs(store) do names[#names + 1] = name end
    table.sort(names, function(a, b) return (store[a].n or 0) > (store[b].n or 0) end)
    local out = { string.format("Flow: what mobs dropped for you (quest items): %d kind(s) of mob looted", #names) }
    for i = 1, math.min(12, #names) do
        local e = store[names[i]]
        local parts = {}
        for id, c in pairs(e.items or {}) do
            local name = (ns.api and ns.api.ItemInfo and ns.api.ItemInfo(id)) or tostring(id)
            parts[#parts + 1] = string.format("%s x%d", name, c)
        end
        table.sort(parts)
        out[#out + 1] = string.format("  %s: looted %d; %s", names[i], e.n or 0, #parts > 0 and table.concat(parts, ", ") or "no quest items")
    end
    -- (Everything else they dropped, as the tooltip says it, and how much is kept.)
    local kept, whole, skinned = 0, 0, 0
    for _, e in pairs(store) do
        for _, list in ipairs({ e.items or {}, e.l or {}, e.k or {} }) do for _ in pairs(list) do kept = kept + 1 end end
        whole, skinned = whole + (e.a or 0), skinned + (e.s or 0)
    end
    out[#out + 1] = string.format("  all loot: %d corpse(s) looted alone, %d skinned; %d of at most %d mobs kept, %d counts in all", whole, skinned, #names, DL.MAX_MOBS, kept)
    table.sort(names, function(a, b) return (store[a].a or 0) + (store[a].s or 0) > (store[b].a or 0) + (store[b].s or 0) end)
    for i = 1, math.min(8, #names) do
        local e = store[names[i]]
        if (e.a or 0) + (e.s or 0) == 0 then break end
        for _, l in ipairs(DL.TipLines(e, { name = function(id) return A.ItemInfo(id) or ns.itemName.Diag(id) end })) do out[#out + 1] = "    " .. names[i] .. ": " .. l end
    end
    return out
end
