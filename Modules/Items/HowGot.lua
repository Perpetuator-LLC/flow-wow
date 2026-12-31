-------------------------------------------------------------------------------
-- Flow - Items/HowGot.lua
-- How you got each item, in its tooltip (26.53.94).
--
-- "Some people had sent it to me, and some of them I got from the auction house returned to me from failed auctions ...
-- can we show in the tooltip how I received the item."
--
--   "Sent by Bagz, 2 days ago"    "Came back from the auction house unsold, today (sent by Bagz)"    "Quest reward: Raptor Mastery"
--
-- It shows by itself for what a player wonders about before selling: what a person sent, what the auction house gave back,
-- and gear that binds when equipped. For all else only while Ctrl is held. What isn't proven has no line: never a guess.
--
-- Gear goes by the copy: the game has an ID for each (its GUID, C_Item.GetItemGUID), and the tooltip says which one it shows,
-- so two of the same boots each have their own line. What stacks goes by the kind, since stacks are split and merged: "20 sent
-- by Bagz, 12 looted". Once some of a mixed lot is used nobody can say of which: then only the last that came is told.
--
-- What proves it:
--   * mail: a letter had it at one reading of the mailbox (Ledger.lua's own, no reading is added), not at the next, and your bags
--     have it since (G.FromLetters: letters before and after, bags before and after). However many were taken at once.
--   * loot: the loot window had it, and the game said you got it. Whose corpse: only if it was your target or under the mouse.
--   * a quest, a vendor, a trade: it was offered there, that went through, and your bags hold more of it (G.expect).
--   * made: the game says "You create".
-- An event only makes a note of it. The note is put to its copy a moment later, or once you're out of the fight and the
-- dungeon (G.Settle), or when you point at it.
--
-- Names of other players stay in this character's own saved data (ns.db.howGot): nothing here is shared (Share.lua) or put
-- in the log or the problems list, and the diagnostics have counts only.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local G = {}
ns.howGot = G

G.WAIT = 1.5             -- seconds after something came before it's looked for in your bags
G.TRIES = 3              -- looks for what was bought, traded or handed out before it's given up
G.LATE = 10              -- a note this old when it's settled: some of it may be used already
G.KEEP = 7 * 86400       -- what you no longer have is dropped after this long (an auction can bring it back)
G.MAX = 300              -- copies kept, and as many kinds of what stacks
G.NOTES = 120            -- notes waiting, at most
G.LOTS = 5               -- ways one kind came that are kept apart
G.LOOTED = 10            -- seconds after its window closed that a loot line is still that window's

ns:OnLoad(function(saved) saved.howGot = saved.howGot or {} end)
ns:PerCharacter("howGot")
local function store()
    ns.db.howGot = ns.db.howGot or {}
    local s = ns.db.howGot
    s.copies, s.stacks, s.notes = s.copies or {}, s.stacks or {}, s.notes or {}
    return s
end
local function testing() return ns.tests and ns.tests.running end
function G.On() return not (ns.db and ns.db.settings and ns.db.settings.howGot == false) end

-------------------------------------------------------------------------------
-- Pure: words. An origin: { how, who, what, at (when it came to you), paid (copper each), first = { how, who, what, at } }
--   how: "sent" (a person's letter), "npc" (a letter nobody can answer), "mail" (its sender wasn't said), "returned" (your own
--   letter came back), "unsold", "cancelled", "won", "loot" (what: FarmLog.lua's source), "roll", "box", "quest", "vendor",
--   "trade", "made"
-------------------------------------------------------------------------------
G.LOOT = {   -- [source] = { in a line of its own, as a part of one }
    kills = { "Looted", "looted" }, skinning = { "Skinned", "skinned" }, herbs = { "Picked", "picked" }, mining = { "Mined", "mined" },
    fishing = { "Fished up", "fished up" }, salvage = { "Salvaged", "salvaged" }, chests = { "Found in a chest or the like", "found in a chest or the like" },
}
local function from(o, word) return o.who and word .. " by " .. o.who or word end
-- "sent by Bagz"
function G.Part(o)
    local h = o.how
    if h == "sent" or h == "npc" then return from(o, "sent") end
    if h == "mail" then return "came by mail" end
    if h == "returned" then return o.who and "your letter to " .. o.who .. " come back" or "your letter come back" end
    if h == "unsold" then return "back from the auction house unsold" end
    if h == "cancelled" then return "taken off the auction house by you" end
    if h == "won" then return "bought at the auction house" end
    if h == "quest" then return o.what and "from the quest " .. o.what or "a quest reward" end
    if h == "vendor" then return o.who and "bought from " .. o.who or "bought from a vendor" end
    if h == "trade" then return from(o, "traded") end
    if h == "made" then return "made by you" end
    if h == "roll" then return "won on a loot roll" end
    if h == "box" then return "out of a box or bag you opened" end
    local w = G.LOOT[o.what] or G.LOOT.kills
    return o.who and o.what ~= "chests" and w[2] .. " from " .. o.who or w[2]
end
-- "Sent by Bagz", with the price. many: it's one of a stack, so the price is each.
function G.Head(o, coin, many)
    local h = o.how
    local text
    if h == "returned" then text = o.who and "Your letter to " .. o.who .. " came back" or "Your letter came back"
    elseif h == "unsold" then text = "Came back from the auction house unsold"
    elseif h == "cancelled" then text = "You took it off the auction house"
    elseif h == "quest" then text = o.what and "Quest reward: " .. o.what or "Quest reward"
    elseif h == "made" then text = "You made it"
    else text = G.Part(o):gsub("^%l", string.upper) end
    if (o.paid or 0) > 0 then
        text = text .. (h == "won" and " for " or ", you paid ") .. coin(o.paid) .. (many and " each" or "")
    end
    return text
end
-- Midday of the day it was: two of them tell days apart whatever the hour, and when the clocks change.
local function noon(t)
    local d = date("*t", t)
    return time({ year = d.year, month = d.month, day = d.day, hour = 12, min = 0, sec = 0 })
end
function G.Ago(at, now)
    if not at then return nil end
    local days = math.floor((noon(now) - noon(at)) / 86400 + 0.5)
    if days <= 0 then return "today" end
    if days == 1 then return "yesterday" end
    return days .. " days ago"
end
-- "Sent by Bagz, 2 days ago"
function G.Line(o, now, coin, many)
    local ago = G.Ago(o.at, now)
    return G.Head(o, coin, many) .. (ago and ", " .. ago or "") .. (o.first and " (" .. (o.first.how == "sent" and "" or "first ") .. G.Part(o.first) .. ")" or "")
end
-- Two are the same story? (Not by when, nor by whose corpse for what stacks.)
function G.Key(o, stack)
    if stack and o.how == "loot" then return "loot|" .. tostring(o.what) end
    return o.how .. "|" .. tostring(o.who) .. "|" .. tostring(o.what)
end
-- Something you'd want to know unasked: from a person, or back from the auction house. (A letter nobody can answer is hardly ever one
-- with a thing in it; should the game call a friend's that, it is still said.)
G.TOLD = { sent = true, npc = true, unsold = true, cancelled = true }
function G.Told(o) return G.TOLD[o.how] or (o.first and G.TOLD[o.first.how]) or false end

-- A copy's lines. -> { lines }, does its first show by itself?
function G.CopyLines(rec, now, coin, boe)
    if rec.either then
        local parts, told = {}, boe
        for i, o in ipairs(rec.either) do parts[i], told = G.Part(o), told or G.Told(o) end
        local text = table.concat(parts, ", or ")
        local ago = G.Ago(rec.at, now)
        return { text:gsub("^%l", string.upper) .. (ago and ", " .. ago or "") .. " (alike, and they came together)" }, told and true or false
    end
    return { G.Line(rec.o, now, coin) }, boe or G.Told(rec.o)
end
-- What stacks: rec = { lots = { origin + n, the last that came last }, cut }; held: how many you have, bags and bank.
function G.StackLines(rec, held, now, coin)
    local lots, sum, told = rec.lots, 0, false
    if #lots == 0 or held <= 0 then return {}, false end
    for _, o in ipairs(lots) do sum, told = sum + o.n, told or G.Told(o) end
    local last = lots[#lots]
    if #lots == 1 then
        local line = G.Line(last, now, coin, last.n > 1)
        local low = line:gsub("^%u", string.lower)
        if held > sum then line = rec.cut and "The last that came: " .. low or string.format("%d of %d: %s", last.n, held, low) end
        return { line }, told
    end
    if rec.cut or sum > held then return { "The last that came: " .. G.Line(last, now, coin, last.n > 1):gsub("^%u", string.lower) }, G.Told(last) end
    local parts, lines = {}, {}
    for i = #lots, 1, -1 do
        local o = lots[i]
        parts[#parts + 1] = o.n .. " " .. G.Part(o)
        lines[#lines + 1] = string.format("  %d: %s", o.n, G.Line(o, now, coin, o.n > 1))
    end
    if held > sum then parts[#parts + 1] = (held - sum) .. " not known" end
    table.insert(lines, 1, table.concat(parts, ", "))
    return lines, told
end

-------------------------------------------------------------------------------
-- Pure: which copy is whose
-------------------------------------------------------------------------------
-- One kind of gear. rows: { { name, n, o } } what came; copies: { [guid] = name } what's new in your bags.
-- -> { [guid] = { o } or { either = { o, ... }, at } }. More copies than came: one of them has another story, so none is said.
function G.Match(rows, copies)
    local out, byName, whole = {}, {}, false
    for guid, name in pairs(copies) do
        byName[name] = byName[name] or { rows = {}, guids = {} }
        table.insert(byName[name].guids, guid)
    end
    -- ("Bandit Boots of the Bear" and "... of the Eagle" are one item to the game. Where a name isn't said whole, all together.)
    for _, r in ipairs(rows) do if not (r.name and byName[r.name]) then whole = true end end
    local groups = byName
    if whole then
        groups = { { rows = rows, guids = {} } }
        for guid in pairs(copies) do table.insert(groups[1].guids, guid) end
    else
        for _, r in ipairs(rows) do table.insert(byName[r.name].rows, r) end
    end
    for _, g in pairs(groups) do
        local came, kinds, seen, last = 0, {}, {}, nil
        for _, r in ipairs(g.rows) do
            came = came + (r.n or 1)
            local k = G.Key(r.o)
            if not seen[k] then seen[k] = true; kinds[#kinds + 1] = r.o end
            if not last or (r.o.at or 0) >= (last.at or 0) then last = r.o end
        end
        if came > 0 and #g.guids <= came then
            for _, guid in ipairs(g.guids) do
                out[guid] = #kinds == 1 and { o = last } or { either = kinds, at = last.at }
            end
        end
    end
    return out
end

-- What stacks: rec ({ lots, cut }) with these new ones, `held` in all now. late: some may have been used since they came.
-- What you had before them is what you have less them; none: the old lots are gone, but an auction that came back is still
-- the thing somebody once sent.
function G.AddLots(rec, new, held, late)
    local came, sum = 0, 0
    for _, o in ipairs(new) do came = came + o.n end
    for _, o in ipairs(rec.lots) do sum = sum + o.n end
    local before = held - came
    local old = rec.lots
    if #old > 0 and before <= 0 and (rec.gone or not late) then
        local first = #old == 1 and (old[1].first or old[1]) or nil
        for _, o in ipairs(new) do
            if first and (o.how == "unsold" or o.how == "cancelled") then o.first = { how = first.how, who = first.who, what = first.what, at = first.at } end
        end
        rec.lots, rec.cut = {}, nil
    elseif sum > before then
        if #old == 1 then old[1].n = math.max(1, before) end
        if #old > 1 or late then rec.cut = true end
    end
    rec.gone = nil
    for _, o in ipairs(new) do
        local k, was = G.Key(o, true), nil
        for i, l in ipairs(rec.lots) do if G.Key(l, true) == k then was = i break end end
        if was then
            local l = table.remove(rec.lots, was)
            o.n, o.first = o.n + l.n, o.first or l.first
            if l.who ~= o.who then o.who = nil end
            if l.paid ~= o.paid then o.paid = nil end
        end
        rec.lots[#rec.lots + 1] = o
    end
    while #rec.lots > G.LOTS do table.remove(rec.lots, 1) end
    return rec
end

-------------------------------------------------------------------------------
-- Pure: letters
-------------------------------------------------------------------------------
-- What the auction house writes over its letters, by the game's own words. -> "unsold", "cancelled", "won", "house" or nil
function G.HouseLetter(subject, words)
    local back = ns.ledger.ReturnOf(subject, words.expired, words.cancelled)
    if back then return back == "expired" and "unsold" or "cancelled" end
    if type(subject) ~= "string" then return nil end
    for _, k in ipairs({ { "won", words.won or "Auction won: %s" }, { "house", words.sold or "Auction successful: %s" }, { "house", words.outbid or "Outbid on %s" } }) do
        if subject:find(ns.farmLog.Pattern(k[2])) then return k[1] end
    end
    return nil
end
-- How something in this letter (Ledger.lua's: { sender, subject, cod, returned, reply, house, bid, items }) will have come to you.
function G.LetterOrigin(l, words)
    local HOUSE = { expired = "unsold", cancelled = "cancelled", buyer = "won", seller = "house" }
    local house = HOUSE[l.house] or G.HouseLetter(l.subject, words)
    if house then return { how = house == "house" and "mail" or house } end
    local who = type(l.sender) == "string" and l.sender ~= "" and l.sender or nil
    if l.returned then return { how = "returned", who = who } end
    if not who then return { how = "mail" } end
    return { how = l.reply == false and "npc" or "sent", who = who }
end
-- Every thing in these letters: { { id, name, n, o, key, bare } }
function G.Rows(letters, words)
    local out = {}
    for _, l in ipairs(letters or {}) do
        local o = G.LetterOrigin(l, words)
        local total = 0
        for _, it in ipairs(l.items or {}) do total = total + (it.count or 1) end
        local cost = o.how == "won" and l.bid or (l.cod or 0) > 0 and l.cod or nil
        -- (Paid for the whole letter: said only where it holds one kind.)
        local paid = cost and #l.items == 1 and math.floor(cost / math.max(1, total) + 0.5) or nil
        for _, it in ipairs(l.items or {}) do
            if it.id then
                local bare = table.concat({ tostring(l.subject), tostring(it.name), it.id, it.count or 1, tostring(l.cod) }, "|")
                out[#out + 1] = { id = it.id, name = it.name, n = it.count or 1, bare = bare, key = tostring(o.who) .. "|" .. o.how .. "|" .. bare,
                    o = { how = o.how, who = o.who, paid = paid } }
            end
        end
    end
    return out
end
-- The things that were there and aren't now.
function G.Gone(before, after)
    local there, out = {}, {}
    for _, r in ipairs(after) do there[r.key] = (there[r.key] or 0) + 1 end
    for _, r in ipairs(before) do
        if (there[r.key] or 0) > 0 then there[r.key] = there[r.key] - 1 else out[#out + 1] = r end
    end
    -- (A sender's name can come later than the letter: the same letter, now with its name.)
    local named = {}
    for _, r in ipairs(after) do
        if (there[r.key] or 0) > 0 then there[r.key] = there[r.key] - 1; named[r.bare] = (named[r.bare] or 0) + 1 end
    end
    for i = #out, 1, -1 do
        local r = out[i]
        if r.o.how == "mail" and (named[r.bare] or 0) > 0 then named[r.bare] = named[r.bare] - 1; table.remove(out, i) end
    end
    return out
end
-- What came out of the mailbox. before, after: G.Rows' (after nil: it was shut before it could be read again, so any of them
-- may be out); bagsBefore, bagsAfter: { [id] = { n = how many, copies = { [guid] = name } (gear only) } }.
-- -> { { id, n, o } or { id, guid, rec } }, { the rows gone whose things aren't in your bags (yet) }
function G.FromLetters(before, after, bagsBefore, bagsAfter)
    local out, waiting, byId, ids = {}, {}, {}, {}
    for _, r in ipairs(after and G.Gone(before, after) or before) do
        if not byId[r.id] then byId[r.id] = {}; ids[#ids + 1] = r.id end
        table.insert(byId[r.id], r)
    end
    for _, id in ipairs(ids) do
        local rows, was, is = byId[id], bagsBefore[id] or { n = 0 }, bagsAfter[id] or { n = 0 }
        local gain, sum, same = is.n - was.n, 0, true
        for _, r in ipairs(rows) do
            sum = sum + r.n
            if G.Key(r.o) ~= G.Key(rows[1].o) then same = false end
        end
        if gain <= 0 then
            for _, r in ipairs(rows) do waiting[#waiting + 1] = r end
        elseif is.copies then
            local new = {}
            for guid, name in pairs(is.copies) do if not (was.copies and was.copies[guid]) then new[guid] = name end end
            for guid, rec in pairs(G.Match(rows, new)) do out[#out + 1] = { id = id, guid = guid, rec = rec } end
        elseif gain >= sum then
            for _, r in ipairs(rows) do out[#out + 1] = { id = id, n = r.n, o = r.o } end
        elseif same then
            out[#out + 1] = { id = id, n = gain, o = rows[1].o }
        end   -- (else some were taken, and which can't be told)
    end
    return out, waiting
end

-------------------------------------------------------------------------------
-- What the game says (each one a test's own to stand in for)
-------------------------------------------------------------------------------
-- Does each of them lie alone (gear, bags, recipes)? nil: not known yet.
local single = {}
function G.Single(id)
    if single[id] ~= nil then return single[id] end
    local max
    if C_Item and C_Item.GetItemMaxStackSizeByID then
        local ok, n = pcall(C_Item.GetItemMaxStackSizeByID, id)
        max = ok and tonumber(A.Safe(n)) or nil
    end
    if not max and A.ItemInfo then
        local ok, n = pcall(function() return (select(8, A.ItemInfo(id))) end)
        max = ok and tonumber(A.Safe(n)) or nil
    end
    if max and max > 0 then single[id] = max == 1 end
    return single[id]
end
function G.InBags(id) return A.Count(id) end
-- In your bags, worn and in the bank.
function G.Held(id)
    local ok, bags, bank = pcall(ns.haveCount.Counts, id)
    return ok and (bags or 0) + (bank or 0) or G.InBags(id)
end
local function guidAt(loc)
    if not (C_Item and C_Item.GetItemGUID) then return nil end
    local ok, guid = pcall(C_Item.GetItemGUID, loc)
    guid = ok and A.Safe(guid) or nil
    return type(guid) == "string" and guid or nil
end
-- The copies you carry or wear of the kinds want(id) is true for: { [id] = { [guid] = name } }. Some hundred slots are asked for
-- their number; only the wanted ones for more.
function G.Scan(want)
    local out = {}
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemID and ItemLocation) then return out end
    local function take(id, guid, link)
        if not guid then return end
        out[id] = out[id] or {}
        link = A.Safe(link)
        out[id][guid] = type(link) == "string" and link:match("%[(.-)%]") or "?"
    end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, tonumber(A.Safe(C.GetContainerNumSlots(bag))) or 0 do
            local id = A.Safe(C.GetContainerItemID(bag, slot))
            if id and want(id) then take(id, guidAt(ItemLocation:CreateFromBagAndSlot(bag, slot)), C.GetContainerItemLink and C.GetContainerItemLink(bag, slot)) end
        end
    end
    for slot = 1, 19 do
        local id = GetInventoryItemID and A.Safe(GetInventoryItemID("player", slot))
        if id and want(id) and ItemLocation.CreateFromEquipmentSlot then
            take(id, guidAt(ItemLocation:CreateFromEquipmentSlot(slot)), GetInventoryItemLink and GetInventoryItemLink("player", slot))
        end
    end
    return out
end
-- Which copy a tooltip shows. nil: none of yours (a link, a vendor's goods).
function G.GuidOf(tt)
    tt = tt and tt.flowReal or tt
    local get = tt and (tt.GetPrimaryTooltipData or tt.GetTooltipData)
    if get then
        local ok, data = pcall(get, tt)
        local guid = ok and type(data) == "table" and A.Safe(data.guid) or nil
        if type(guid) == "string" and guid:find("^Item%-") then return guid end
    end
    local owner = tt and tt.GetOwner and tt:GetOwner()
    if owner and owner.GetBagID and owner.GetID and ItemLocation then
        local ok, bag, slot = pcall(function() return A.Safe(owner:GetBagID()), A.Safe(owner:GetID()) end)
        if ok and type(bag) == "number" and type(slot) == "number" and bag >= 0 and slot > 0 then return guidAt(ItemLocation:CreateFromBagAndSlot(bag, slot)) end
    end
    return nil
end
-- Gear that binds when equipped, and hasn't yet.
function G.Boe(id, guid)
    local get = (C_Item and C_Item.GetItemInfoInstant) or _G.GetItemInfoInstant
    local okC, class = pcall(function() return (select(6, get(id))) end)
    class = okC and A.Safe(class) or nil
    if class ~= 2 and class ~= 4 then return false end
    local ok, bind = pcall(function() return (select(14, A.ItemInfo(id))) end)
    if not ok or tonumber(A.Safe(bind)) ~= 2 then return false end
    if guid and C_Item and C_Item.GetItemLocation and C_Item.IsBound then
        local okB, bound = pcall(function() return C_Item.IsBound(C_Item.GetItemLocation(guid)) end)
        if okB and A.Safe(bound) == true then return false end
    end
    return true
end

-------------------------------------------------------------------------------
-- Notes, and putting them to what you hold
-------------------------------------------------------------------------------
G.seen = nil             -- [guid] = true: copies that were there before anything was noted (nil: not looked yet)
G.proven, G.open = 0, 0   -- this session: how many were told, how many couldn't be

-- No fight, no dungeon: only there is anything looked up.
function G.Free() return not InCombatLockdown() and not (ns.inside.Where()) end
local waiting = false
local function soon(secs)
    if waiting or testing() then return end
    waiting = true
    ns.perf.Later(secs or G.WAIT, function()
        waiting = false
        if next(G.expect) then G.Check() end
        if G.Free() then G.Settle() end
    end)
end
G.Soon = soon

-- n of an item came this way. o: how, who, what, paid.
function G.Note(id, n, o, name, now)
    local notes = store().notes
    o.at = now or time()
    for _, e in ipairs(notes) do
        if e.id == id and e.name == name and G.Key(e.o, G.Single(id) == false) == G.Key(o, G.Single(id) == false) and e.o.paid == o.paid then
            if e.o.who ~= o.who then e.o.who = nil end
            e.n, e.o.at = e.n + n, o.at
            soon()
            return
        end
    end
    notes[#notes + 1] = { id = id, n = n, o = o, name = name, t = o.at }
    while #notes > G.NOTES do table.remove(notes, 1) end
    soon()
end

local function plain(o, n) return { how = o.how, who = o.who, what = o.what, at = o.at, paid = o.paid, first = o.first, n = n } end

-- A copy's story is known: kept, with what it was before the auction house had it. here: copies of its kind you carry.
function G.Keep(id, guid, rec, name, here)
    local s = store()
    local o = rec.o
    if o then o = plain(o); rec = { o = o } end
    if o and (o.how == "unsold" or o.how == "cancelled") then
        local was = s.copies[guid]
        if not was then
            -- (The game may give it a new ID on the way: then the one of this name that left, if all that left tell the same.)
            local left, same, carried = {}, true, 0
            for _ in pairs(here or {}) do carried = carried + 1 end
            for g, r in pairs(s.copies) do
                if r.id == id and r.name == name and not (here and here[g]) then left[#left + 1] = g end
            end
            for _, g in ipairs(left) do
                local a, b = s.copies[left[1]].o, s.copies[g].o
                if not (a and b) or G.Key(a.first or a) ~= G.Key(b.first or b) then same = false end
            end
            if #left > 0 and same and G.Held(id) <= carried then
                was = s.copies[left[1]]
                s.copies[left[1]] = nil
            end
        end
        local first = was and was.o and (was.o.first or was.o)
        if first and not (first.how == "unsold" or first.how == "cancelled") then o.first = plain(first) end
    end
    rec.id, rec.name = id, name
    s.copies[guid] = rec
    G.proven = G.proven + 1
end
local function addStack(id, new, late)
    local s = store()
    s.stacks[id] = G.AddLots(s.stacks[id] or { lots = {} }, new, G.Held(id), late)
    G.proven = G.proven + #new
end

-- The notes put to what you hold. only: this item alone (you point at it).
function G.Settle(only, now)
    local s = store()
    if #s.notes == 0 then return end
    now = now or time()
    local byId, keep, gear = {}, {}, false
    for _, e in ipairs(s.notes) do
        if only and e.id ~= only then keep[#keep + 1] = e
        else
            byId[e.id] = byId[e.id] or {}
            table.insert(byId[e.id], e)
        end
    end
    if only and not byId[only] then return end
    s.notes = keep
    for id, list in pairs(byId) do
        if G.Single(id) == false then
            local new, late = {}, false
            for _, e in ipairs(list) do
                new[#new + 1] = plain(e.o, e.n)
                late = late or now - e.t > G.LATE
            end
            addStack(id, new, late)
            byId[id] = nil
        else gear = true end
    end
    if not gear then return end
    local here = G.Scan(function(id) return byId[id] ~= nil end)
    for id, list in pairs(byId) do
        local new, any = {}, false
        for guid, name in pairs(here[id] or {}) do
            if not s.copies[guid] and not (G.seen and G.seen[guid]) then new[guid], any = name, true end
        end
        if any then
            local told = 0
            for guid, rec in pairs(G.Match(list, new)) do G.Keep(id, guid, rec, new[guid], here[id]); told = told + 1 end
            if told == 0 then G.open = G.open + 1 end
            if G.seen then for guid in pairs(new) do G.seen[guid] = true end end
        else
            -- (Not in your bags yet: looked for again until G.LATE is over; after that it's gone.)
            for _, e in ipairs(list) do if now - e.t <= G.LATE then s.notes[#s.notes + 1] = e; soon() end end
        end
    end
end

-- What was offered and may come: { [id] = { o, before (in your bags then), n (nil: as many as came), tries } }
G.expect = {}
function G.Expect(id, o, n, before)
    if G.expect[id] then   -- (bought twice in a row, stack by stack: all counted from before the first, once no more is bought)
        G.expect[id].at, G.expect[id].tries = GetTime(), 0
        return
    end
    G.expect[id] = { o = o, n = n, before = before or G.InBags(id), tries = 0 }
    soon()
end
function G.Check()
    local again = false
    for id, e in pairs(G.expect) do
        local gain = G.InBags(id) - e.before
        if e.at and GetTime() - e.at < G.WAIT * 0.9 then again = true
        elseif gain > 0 then
            G.expect[id] = nil
            G.Note(id, e.n and math.min(e.n, gain) or gain, e.o)
        else
            e.tries = e.tries + 1
            if e.tries >= G.TRIES then G.expect[id] = nil else again = true end
        end
    end
    if again then soon() end
end

-- What you no longer have is marked, and dropped G.KEEP later; past G.MAX the ones gone first, then the oldest. breathe: P.Spread's.
function G.Tidy(now, breathe)
    local s = store()
    now = now or time()
    -- (Counted first, over as many frames as it takes; then all of it in one go, for something may be added in between.)
    local ids, copyOf, held = {}, {}, {}
    for _, r in pairs(s.copies) do ids[r.id], copyOf[r.id] = true, true end
    for id in pairs(s.stacks) do ids[id] = true end
    for id in pairs(ids) do
        held[id] = G.Held(id)
        if breathe then breathe() end
    end
    local function have(id) return held[id] or 1 end   -- (came in between: yours)
    local here = G.Scan(function(id) return copyOf[id] ~= nil end)
    local function age(map, away)
        local list, n = {}, 0
        for k, r in pairs(map) do
            if away(k, r) then r.gone = r.gone or now else r.gone = nil end
            if r.gone and now - r.gone > G.KEEP then map[k] = nil
            else
                n = n + 1
                list[n] = { k = k, gone = r.gone and 1 or 0, at = r.at or r.o and r.o.at or r.lots and r.lots[#r.lots] and r.lots[#r.lots].at or 0 }
            end
        end
        if n > G.MAX then
            table.sort(list, function(a, b) if a.gone ~= b.gone then return a.gone > b.gone end return a.at < b.at end)
            for i = 1, n - G.MAX do map[list[i].k] = nil end
        end
    end
    local carried = {}
    for id, list in pairs(here) do carried[id] = 0; for _ in pairs(list) do carried[id] = carried[id] + 1 end end
    -- (Not carried, and none of its kind is anywhere else: in the bank it would count.)
    age(s.copies, function(guid, r) return not (here[r.id] and here[r.id][guid]) and have(r.id) <= (carried[r.id] or 0) end)
    age(s.stacks, function(id) return have(id) <= 0 end)
end

-------------------------------------------------------------------------------
-- The mailbox (Ledger.lua reads it; nothing here asks the game for a letter)
-------------------------------------------------------------------------------
G.visit = nil   -- the visit's last reading: { rows, bags = { [id] = { n, copies } } }
local function words()
    return { expired = _G.AUCTION_EXPIRED_MAIL_SUBJECT, cancelled = _G.AUCTION_REMOVED_MAIL_SUBJECT, won = _G.AUCTION_WON_MAIL_SUBJECT,
        sold = _G.AUCTION_SOLD_MAIL_SUBJECT, outbid = _G.AUCTION_OUTBID_MAIL_SUBJECT }
end
local function bagsOf(...)
    local out, gear = {}, false
    for _, rows in ipairs({ ... }) do
        for _, r in ipairs(rows) do
            if not out[r.id] then
                local alone = G.Single(r.id) ~= false
                out[r.id] = { n = G.InBags(r.id), copies = alone and {} or nil }
                gear = gear or alone
            end
        end
    end
    if gear then
        for id, list in pairs(G.Scan(function(id) return out[id] ~= nil and out[id].copies ~= nil end)) do out[id].copies = list end
    end
    return out
end
function G.FromMail(rows, now)
    local base = G.visit
    local bags = bagsOf(base.rows, rows or {})
    local got, wait = G.FromLetters(base.rows, rows, base.bags, bags)
    local stacks = {}
    for _, e in ipairs(got) do
        if e.guid then
            for _, o in ipairs(e.rec.either or { e.rec.o }) do o.at = now end
            e.rec.at = now
            G.Keep(e.id, e.guid, e.rec, bags[e.id].copies[e.guid], bags[e.id].copies)
            if G.seen then G.seen[e.guid] = true end
        else
            stacks[e.id] = stacks[e.id] or {}
            local o = plain(e.o, e.n)
            o.at = now
            table.insert(stacks[e.id], o)
        end
    end
    for id, new in pairs(stacks) do addStack(id, new) end
    return bags, wait
end
-- The mailbox was read, by Flow's own reading of it.
function G.MailRead(letters, now)
    local rows = G.Rows(letters, words())
    if not G.visit then G.visit = { rows = rows, bags = bagsOf(rows) } return end
    local bags, wait = G.FromMail(rows, now or time())
    -- (A letter gone whose thing isn't in the bags yet: once more at the next reading. A letter you deleted ends there.)
    for _, r in ipairs(wait) do
        if not r.waited then r.waited = true; rows[#rows + 1] = r else G.open = G.open + 1 end
    end
    G.visit = { rows = rows, bags = bags }
end
-- Shut, perhaps before the last things taken could be read.
function G.MailShut(now)
    if not G.visit then return end
    if #G.visit.rows > 0 then G.FromMail(nil, now or time()) end
    G.visit = nil
end
ns:Register("mailRead", "howGot", function(letters) if not testing() then G.MailRead(letters) end end)
ns:On("MAIL_CLOSED", function()
    if G.visit then ns.perf.Later(0.6, function() if not testing() then G.MailShut() end end) end
end)

-------------------------------------------------------------------------------
-- Loot, and what you make
-------------------------------------------------------------------------------
local win = nil              -- the loot window: { items = { [id] = source GUID or true }, names = { [GUID] = name }, open, shut }
local rolled, unsaid = {}, nil   -- [id] = when you won it; the last loot line nothing explained
local function unitOf(unit, names)
    if not (UnitExists and A.Safe(UnitExists(unit))) then return end
    local guid, name = A.Safe(UnitGUID(unit)), A.Safe(UnitName(unit))
    if type(guid) == "string" and type(name) == "string" then names[guid] = name end
end
function G.OnLootOpened()
    win = { items = {}, names = {}, open = true }
    for slot = 1, GetNumLootItems and tonumber(A.Safe(GetNumLootItems())) or 0 do
        local link = GetLootSlotLink and A.Safe(GetLootSlotLink(slot))
        local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then
            local ok, guid = pcall(GetLootSourceInfo, slot)
            win.items[id] = ok and A.Safe(guid) or true
        end
    end
    unitOf("target", win.names)
    unitOf("mouseover", win.names)
end
ns:On("LOOT_OPENED", function() pcall(G.OnLootOpened) end)
ns:On("LOOT_CLOSED", function() if win then win.open, win.shut = false, GetTime() end end)

-- Pure: a chat line about something you got. formats: { { kind, format } }. -> kind, id, how many, its name
local patterns = {}
function G.Said(msg, formats)
    if type(msg) ~= "string" or not msg:find("|Hitem:", 1, true) then return nil end
    for _, f in ipairs(formats) do
        local p = f[2] and (patterns[f[2]] or ns.farmLog.Pattern(f[2]))
        if p then
            patterns[f[2]] = p
            local link, n = msg:match(p)
            local id = link and tonumber(link:match("item:(%d+)"))
            if id then return f[1], id, tonumber(n) or 1, link:match("%[(.-)%]") end
        end
    end
    return nil
end
local FORMATS
local function formats()
    FORMATS = FORMATS or { { "loot", _G.LOOT_ITEM_SELF_MULTIPLE }, { "loot", _G.LOOT_ITEM_SELF }, { "loot", _G.LOOT_ITEM_PUSHED_SELF_MULTIPLE }, { "loot", _G.LOOT_ITEM_PUSHED_SELF },
        { "made", _G.LOOT_ITEM_CREATED_SELF_MULTIPLE }, { "made", _G.LOOT_ITEM_CREATED_SELF }, { "won", _G.LOOT_ROLL_YOU_WON } }
    return FORMATS
end
-- What a loot line came of. w: the loot window; last: FarmLog.lua's; now: GetTime(). -> an origin, or nil: not known
function G.LootOrigin(w, last, id, won, now)
    if won and now - won <= 60 then return { how = "roll" } end
    local guid = w and w.items[id]
    if not guid or not (w.open or now - (w.shut or 0) <= G.LOOTED) then return nil end
    if last.kind == "item" then return { how = "box" } end
    local s = ns:Get("itemSource", id)
    local source = ns.farmLog.Source(last.kind, type(s) == "table" and s.gather or nil, last.again, last.cast, ns.farmLog.ItemIs(id))
    if not source then return nil end
    return { how = "loot", what = source ~= "other" and source or nil, who = w.names[guid] }
end
function G.OnLootLine(msg)
    local kind, id, n, name = G.Said(A.Safe(msg), formats())
    if not kind then return end
    local now = GetTime()
    if kind == "made" then G.Note(id, n, { how = "made" }, name) return end
    if kind == "won" then
        -- (Which of the two lines comes first isn't known: either way round.)
        if unsaid and unsaid.id == id and now - unsaid.at <= 5 then G.Note(id, unsaid.n, { how = "roll" }, name); unsaid = nil
        else rolled[id] = now end
        return
    end
    if G.visit or G.expect[id] or G.offered and G.offered.before[id] then return end   -- (a letter's, a vendor's, a quest's or a trade's: counted there)
    local o = G.LootOrigin(win, ns.farmLog.last, id, rolled[id], now)
    rolled[id] = nil
    if o then G.Note(id, n, o, name) else unsaid = { id = id, n = n, at = now } end
end
ns:On("CHAT_MSG_LOOT", function(msg) if not testing() then pcall(G.OnLootLine, msg) end end)

-------------------------------------------------------------------------------
-- A quest's reward, a vendor, a trade
-------------------------------------------------------------------------------
local function idOf(link) link = A.Safe(link) return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil end
G.offered = nil   -- the reward page: { title, before = { [id] = in your bags then } }
function G.OnReward()
    local title = GetTitleText and A.Safe(GetTitleText())
    local o = { title = type(title) == "string" and title ~= "" and title or nil, before = {} }
    for kind, count in pairs({ reward = GetNumQuestRewards, choice = GetNumQuestChoices }) do
        for i = 1, tonumber(A.Safe(count())) or 0 do
            local id = idOf(GetQuestItemLink(kind, i))
            if id then o.before[id] = G.InBags(id) end
        end
    end
    G.offered = o
end
function G.TurnedIn()
    local o = G.offered
    G.offered = nil
    for id, before in pairs(o and o.before or {}) do
        G.expect[id] = nil
        G.Expect(id, { how = "quest", what = o.title }, nil, before)
    end
end
ns:On("QUEST_COMPLETE", function() if not testing() then pcall(G.OnReward) end end)
ns:On("QUEST_TURNED_IN", function() if G.offered and not testing() then G.TurnedIn() end end)
-- (Closed without handing in: the page is gone, and what you loot next is loot. The hand-in's own event comes a moment after.)
ns:On("QUEST_FINISHED", function()
    local o = G.offered
    if o and not testing() then ns.perf.Later(3, function() if G.offered == o then G.offered = nil end end) end
end)

local function npc()
    local name = UnitName and A.Safe(UnitName("npc"))
    return type(name) == "string" and name ~= "" and name or nil
end
function G.OnBuy(index)
    local it = A.MerchantItem(index)
    if it then G.Expect(it.id, { how = "vendor", who = npc() }) end
end
if hooksecurefunc and type(_G.BuyMerchantItem) == "function" then
    -- (After the game's own call, whoever makes it: nothing of the game's is changed.)
    pcall(hooksecurefunc, "BuyMerchantItem", function(index) if not testing() then pcall(G.OnBuy, index) end end)
end

local trade = nil   -- what the other one offers, once somebody accepted: { who, items = { [id] = { n, before } } }
function G.OnTradeAccept(mine, theirs)
    local t = { who = npc(), items = {} }
    for i = 1, 6 do   -- (the seventh is only to be enchanted: it goes back)
        local id = idOf(GetTradeTargetItemLink(i))
        if id then
            local ok, _, _, n = pcall(GetTradeTargetItemInfo, i)
            local was = trade and trade.items[id]
            local e = t.items[id] or { n = 0, before = was and was.before or G.InBags(id) }
            e.n = e.n + (ok and tonumber(A.Safe(n)) or 1)
            t.items[id] = e
        end
    end
    -- (As it goes through the window may be empty already: what was accepted stands.)
    if next(t.items) or not (mine == 1 and theirs == 1) then trade = t end
end
-- (Closed: done or called off. Your bags say which.)
function G.TradeShut()
    local t = trade
    trade = nil
    for id, e in pairs(t and t.items or {}) do G.Expect(id, { how = "trade", who = t.who }, e.n, e.before) end
end
ns:On("TRADE_SHOW", function() trade = nil end)
ns:On("TRADE_ACCEPT_UPDATE", function(mine, theirs) if not testing() then pcall(G.OnTradeAccept, A.Safe(mine), A.Safe(theirs)) end end)
ns:On("TRADE_CLOSED", function() if trade and not testing() then G.TradeShut() end end)

-------------------------------------------------------------------------------
-- When
-------------------------------------------------------------------------------
-- (Out of the fight, or of the dungeon: what was noted there.)
ns:On("PLAYER_REGEN_ENABLED", function()
    local s = ns.db and ns.db.howGot
    if s and s.notes and #s.notes > 0 and not waiting then soon(3) end
end)
ns:On("PLAYER_ENTERING_WORLD", function()
    win, trade, G.visit, G.offered = nil, nil, nil, nil
    if G.begun then soon(5) return end
    G.begun = true
    -- What you carry already has no story: what comes later is told from it. Then what's gone is dropped.
    ns.startUp.Queue("how you got your items", "rest", function()
        ns.perf.Spread("how you got your items", function(breathe)
            if G.Free() then G.Settle() end
            local waits = {}
            for _, e in ipairs(store().notes) do waits[e.id] = true end
            local was = {}
            for _, list in pairs(G.Scan(function(id) breathe() return G.Single(id) ~= false and not waits[id] end)) do
                for guid in pairs(list) do was[guid] = true end
            end
            G.seen = was
            G.Tidy(nil, breathe)
        end)
    end, 8)
end)

-------------------------------------------------------------------------------
-- The tooltip (a part of ItemTip.lua's)
-------------------------------------------------------------------------------
G.tips = { copy = 0, none = 0 }
local told = false
-- -> lines, does the first show by itself?
function G.LinesFor(id, guid, now)
    local s = store()
    if #s.notes > 0 and not s.copies[guid] and not InCombatLockdown() then G.Settle(id) end
    local coin = ns.auction and ns.auction.Icons or ns.Money
    local rec = s.copies[guid]
    if rec and rec.id == id then return G.CopyLines(rec, now or time(), coin, G.Boe(id, guid)) end
    local st = s.stacks[id]
    if st then return G.StackLines(st, G.Held(id), now or time(), coin) end
    return {}, false
end
ns:Register("itemTipPart", "howGot", { order = 12, write = function(tt, _, id)
    told = false
    if not (id and G.On()) then return end
    local guid = G.GuidOf(tt)
    if not guid then G.tips.none = G.tips.none + 1 return end
    G.tips.copy = G.tips.copy + 1
    local lines, by = G.LinesFor(id, guid)
    told = by
    for _, l in ipairs(lines) do tt:AddLine(l, 0.75, 0.8, 1, true) end
end, brief = function() return told and { 1 } or {} end })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "loot", topic = "gear",
        label = "How you got an item, on item tooltips",
        note = "(sent by whom, back from the auction house, looted, bought)",
        tip = "A line on the tooltip of an item of yours: who sent it, that it came back from the auction house, the quest or vendor it's from, or whom you looted. "
            .. "By itself for what a person sent, what the auction house gave back and gear that binds when equipped; for everything else while you hold Ctrl. "
            .. "Only what came since Flow 26.53.94, and only on this computer: the names are never shared.",
        get = function() return G.On() end,
        set = function(on)
            ns.db.settings = ns.db.settings or {}
            ns.db.settings.howGot = on and true or false
        end,
    })
end

-- For the diagnostics: counts and kinds, never a name.
function G.Lines()
    local s = store()
    local function sum(each)
        local by, list, n = {}, {}, 0
        each(function(o) by[o.how] = (by[o.how] or 0) + 1 end)
        for how, c in pairs(by) do n = n + c; list[#list + 1] = how .. " " .. c end
        table.sort(list)
        return n, #list > 0 and " (" .. table.concat(list, ", ") .. ")" or ""
    end
    local either, gone = 0, 0
    local n, kinds = sum(function(add)
        for _, r in pairs(s.copies) do
            if r.gone then gone = gone + 1 end
            if r.o then add(r.o) else either = either + 1 end
        end
    end)
    local m, lots = sum(function(add) for _, r in pairs(s.stacks) do for _, o in ipairs(r.lots) do add(o) end end end)
    return {
        string.format("how you got your items: %d copies known%s, %d one of two ways, %d of them no longer yours; %d ways of things that stack%s; %d noted and not put to an item yet",
            n + either, kinds, either, gone, m, lots, #s.notes),
        string.format("  this session: %d told, %d couldn't be; item tooltips: %d said which copy they show, %d didn't (a link, a vendor's goods; if all of them, the game doesn't say)",
            G.proven, G.open, G.tips.copy, G.tips.none),
    }
end
