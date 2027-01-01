-- Flow Banker: what to put in the bank, and one button that does it.
--
-- "When I pass through major cities, mention to stop by the bank to deposit
-- things I won't need until later ... a mode to bank suggested items, like
-- Flow Banker. Just make sure it isn't stuff I need right now or soon for
-- crafting." (0.35.200)
--
-- What goes to the bank: things Flow keeps for you but that nothing on your
-- route uses now: profession materials, trade goods you told Flow never to
-- sell; and the spare stacks of anything you use up (one stack of food,
-- water, potions or bandages stays with you: B.Spare, 0.35.434). What never
-- goes: quest items, tools, recipes, your hearthstone and anything to
-- equip; and any material a crafting step on your route asks for (those you
-- need now or soon).
--
--   * At a bank: the Flow Banker window lists them; "Deposit" puts them in,
--     a stack at a time. Nothing moves until you click.
--   * On the route: "Bank: put N stacks away" when a banker is close to the
--     way you're going and there's enough to make it worth the step
--     (B.MIN_STACKS). Its own tick under Route includes.
--   * /flow banker: the list, in chat (also in the diagnostics).
--   * Away from a bank: the window's "In your bank" view lists what Flow saw
--     there last time it was open, and "Auction prices" what Flow last saw at
--     the auction house. A "Flow Banker" tab on your bags opens it (0.35.203).
--
--   * "Withdraw" (0.35.341, a grid since 26.53.76): your bank, with what comes
--     out green: what Flow would now sell (a material your skill has moved
--     past), what a quest or a step needs, what you chose to carry. What each
--     button moves and how the grids say it: BankMoves.lua.
--
-- Not built yet: fetching things back as a step before the crafting that
-- needs them (the profession plan already reads what's in your bank).

local _, ns = ...
local B = {}
ns.banker = B

B.MIN_STACKS = 4    -- a bank step on the route is worth it from this many stacks
B.ROWS = 14         -- lines in the window
B.NOTE_GAP = 8      -- between the words at the top and the first line under them
B.STEP = 0.25       -- seconds between two stacks going in

-- The rules that mark something Flow keeps for later (Disposition.lua).
B.LATER_RULES = { professionMaterial = true, neverSell = true }
-- Kinds that stay with you whatever the rule says.
local function stays(kind)
    kind = kind or ""
    return kind:find("^Quest") ~= nil or kind:find("^Consumable") ~= nil or kind:find("^Weapon") ~= nil
        or kind:find("^Armor") ~= nil or kind:find("^Container") ~= nil or kind:find("^Key") ~= nil
        -- (A recipe stays too: Flow only has you buy one when you can nearly
        -- learn it, and a banked one read as "not bought" (0.35.203).)
        or kind:find("^Recipe") ~= nil
end

-- Pure: bank this row of the inventory? row: D.InventoryRows' ({ id, name,
-- action, rule, kind, count, stacks }); needed: { [itemID] = true } for what
-- a step on your route uses. -> true / false, and why.
-- rules: your own choices, { [itemID] = "bank" | "carry" } (Flow sets the
-- default, you can change it: click an item in the window, 0.35.216).
-- waits: { [itemID] = quest title } for quest items whose quest's next step
-- is on another continent (QuestBags.lua, 0.35.344).
-- whys (0.35.813): { [itemID] = words } saying where that quest goes on (QG.WaitWhys). A third
-- answer, true, says it goes to the bank for a quest across the sea.
function B.Banks(row, needed, rules, waits, whys)
    if type(row) ~= "table" or row.action ~= "keep" then return false, "not something Flow keeps" end
    local mine = rules and row.id and rules[row.id]
    if mine == "carry" then return false, "you chose to carry it" end
    if mine == "bank" then return true, "you chose to bank it" end
    local need = needed and row.id and needed[row.id]
    if need then return false, type(need) == "string" and need or "a step on your route uses it" end
    -- (26.53.194) What the route has you carry stays with you, whatever kind of thing it is: eggs for a quest you're about to take
    -- were "for later, for Cooking", and to be banked beside who asks for them. (RouteKeep.lua: only as many as it takes.)
    if row.rule == "routeKeep" then return false, row.reason or "your route needs it" end
    -- Quest things (0.35.344). Nothing to do with it on this continent: the
    -- bank holds it as well as your bags. A leftover that waits for a quest
    -- you don't have: the same. What a quest in your log asks for stays with
    -- you, whatever kind of thing it is (Earthroot for Gathering the Cure
    -- was on its way to the bank the day before the hand-in).
    if waits and row.id and waits[row.id] then
        return true, (whys and whys[row.id]) or ("its quest (" .. tostring(waits[row.id]) .. ") continues on another continent"), true
    end
    -- (0.35.661) Done with, no vendor buys it: it's to destroy, not to store.
    if row.destroy then return false, "no use left: destroy it for the slot" end
    -- (0.35.430: not what repeatable hand-ins take, a Blood Shard: it's spent at the NPC, any time.)
    if row.rule == "leftover" and type(row.reason) == "string" and row.reason:find("as often as you like", 1, true) then
        return false, "it's spent at an NPC, any time: no use in the bank"
    end
    if row.rule == "leftover" then return true, "it waits for a quest you don't have yet" end
    if type(row.reason) == "string" and row.reason:find("for your quest", 1, true) then return false, "your quest needs it" end
    if stays(row.kind) then return false, "you carry it" end
    if B.LATER_RULES[row.rule or ""] then return true, "kept for later" end
    local kind = row.kind or ""
    if kind:find("^Trade Goods") then return true, "kept for later" end
    return false, "you carry it"
end

-- Spare stacks (0.35.434). "I only need one stack of wool bandages, even if
-- we're making a lot extra for leveling up first aid ... I've had three
-- stacks of heavy wool bandages and three stacks of wool bandages ... taking
-- up almost a row of my inventory just on these." Consumables never went to
-- the bank at all, however many stacks you carried.
--   * Of anything you use up (food, water, potions, bandages, scrolls) you
--     keep B.KEEP_STACKS stack with you, the fullest; the other stacks are
--     spare, and go to the bank with the rest.
--   * Of bandages you keep the best kind you carry; a lesser kind is all spare.
--   * Your own choice for an item (carry / bank, in the window) decides for
--     all of it, and what a step on your route uses stays.
B.KEEP_STACKS = 1
B.BANDAGES = "Consumable: Bandages"
B.SPARE_WHY = "spare: one stack stays with you"
B.LESSER_WHY = "spare: you carry a better bandage"
-- Pure: the best bandage among the rows: the one a vendor pays most for (a
-- better bandage is worth more). -> its item ID, or nil with none.
function B.BestBandage(rows)
    local best, price
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.action == "keep" and r.kind == B.BANDAGES and r.id then
            local p = r.sell or 0
            if not price or p > price then best, price = r.id, p end
        end
    end
    return best
end
-- Pure: how many stacks of a row are spare, and why.
-- away (26.53.190): { [itemID] = why }: XP food of which none has to stay with you (XpFood.lua XF.PutAway).
function B.Spare(row, needed, rules, bestBandage, away)
    if type(row) ~= "table" or row.action ~= "keep" or not row.id then return 0 end
    local kind = row.kind or ""
    if not kind:find("^Consumable") then return 0 end
    if rules and rules[row.id] then return 0 end           -- your own choice decides for all of it
    if needed and needed[row.id] then return 0 end         -- a step on your route uses it
    if row.rule == "routeKeep" then return 0 end
    local stacks = row.stacks or 1
    if kind == B.BANDAGES and bestBandage and row.id ~= bestBandage then return stacks, B.LESSER_WHY end
    if away and away[row.id] then return stacks, away[row.id] end
    local spare = math.max(0, stacks - B.KEEP_STACKS)
    return spare, spare > 0 and B.SPARE_WHY or nil
end
-- Pure: which of an item's bag slots to move, keeping the `keep` fullest.
--   slots: { { bag, slot, count } } -> the ones to move
function B.SpareSlots(slots, keep)
    local sorted = {}
    for _, s in ipairs(slots or {}) do sorted[#sorted + 1] = s end
    table.sort(sorted, function(a, b)
        if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) > (b.count or 0) end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
    local out = {}
    for i = (keep or 0) + 1, #sorted do out[#out + 1] = sorted[i] end
    return out
end

-- Pure: the rows to bank, biggest first. A row of spare stacks (B.Spare) is a
-- copy that counts only the spare ones: .spare, .keepStacks (how many stay).
-- (0.35.813) A quest thing put away for a quest across the sea is a copy that says so: .waitWhy
-- (the sentence) and .waitShort (for the line; shorts: QG.WaitWhys' second answer).
function B.Pick(rows, needed, rules, waits, whys, shorts)
    local out = {}
    local best, away = B.BestBandage(rows), ns.xpFood.PutAway(rows)
    local stay = {}   -- (the stacks of a thing your route keeps; what's over them goes by itself)
    for _, r in ipairs(rows or {}) do if r.id and r.rule == "routeKeep" then stay[r.id] = (stay[r.id] or 0) + (r.stacks or 1) end end
    for _, r in ipairs(rows or {}) do
        local banks, bankWhy, forQuest = B.Banks(r, needed, rules, waits, whys)
        if banks and stay[r.id] and not (rules and rules[r.id]) then
            local c = {}
            for k, v in pairs(r) do c[k] = v end
            c.spare, c.keepStacks = true, stay[r.id]
            r = c
        end
        if banks and forQuest then
            local c = {}
            for k, v in pairs(r) do c[k] = v end
            c.waitWhy, c.waitShort = bankWhy, (shorts and shorts[r.id]) or tostring(waits[r.id])
            out[#out + 1] = c
        elseif banks then out[#out + 1] = r
        else
            local n, why = B.Spare(r, needed, rules, best, away)
            if n > 0 then
                local c = {}
                for k, v in pairs(r) do c[k] = v end
                local each = (r.count or 1) / math.max(1, r.stacks or 1)
                c.spare, c.keepStacks, c.stacks = true, (r.stacks or 1) - n, n
                c.count = math.max(1, math.floor(each * n + 0.5))
                c.reason, c.noTrip = why, ns.xpFood.Counts(r.id) or nil
                out[#out + 1] = c
            end
        end
    end
    table.sort(out, function(a, b)
        if (a.stacks or 0) ~= (b.stacks or 0) then return (a.stacks or 0) > (b.stacks or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end
function B.Stacks(rows)
    local n = 0
    for _, r in ipairs(rows or {}) do n = n + (r.stacks or 1) end
    return n
end
-- Pure (26.53.190): those worth going to a bank for: spare XP food goes in when you're there, never makes the trip.
function B.TripStacks(rows)
    local n = 0
    for _, r in ipairs(rows or {}) do if not r.noTrip then n = n + (r.stacks or 1) end end
    return n
end

-- Pure: item IDs the steps ask for. goals: steps with .reagents, either
-- { [itemID] = count } or a list of { id = itemID }.
function B.NeededBy(goals)
    local out = {}
    for _, g in ipairs(goals or {}) do
        if type(g.reagents) == "table" then
            for k, v in pairs(g.reagents) do
                if type(k) == "number" and type(v) == "number" and k > 100 then out[k] = true
                elseif type(v) == "table" and v.id then out[v.id] = true end
            end
        end
        if g.useItem then out[g.useItem] = true end
        -- (What a step has you take out of the bank isn't put back.)
        for id in pairs(type(g.fetch) == "table" and g.fetch or {}) do out[id] = true end
    end
    return out
end

-- What a step on your route needs now (route, locked and hidden steps alike).
function B.Needed()
    local N = ns.nav
    if not N then return {} end
    local all = {}
    for _, list in ipairs({ N:Goals() or {}, N.blockedGoals or {}, N.hiddenGoals or {}, N.profGoals or {} }) do   -- (26.53.107: beside the route too)
        for _, g in ipairs(list) do all[#all + 1] = g end
    end
    local out = B.NeededBy(all)
    -- And what a quest Flow can lead you through here uses (0.35.348): the
    -- same list that takes a thing out of the bank keeps it out, so nothing
    -- is taken out and put back.
    for id in pairs(ns.questBags and ns.questBags.Needs() or {}) do out[id] = true end
    -- And what a step on your route has you take out of the bank (0.35.460):
    -- whatever else Flow thinks of it, it is never put away while a step asks
    -- for it. The route and the Banker must not pull opposite ways.
    for id in pairs(B.RouteFetch()) do out[id] = true end
    -- And what your profession plan takes out (0.35.660, B.ProfFetch), on the route or not.
    for id in pairs(B.ProfFetch()) do out[id] = true end
    -- And what a quest's step had you take out, while that quest is in your log (0.35.707, B.TakenOut).
    local okT, kept = pcall(B.TakenOut, all)
    for id in pairs(okT and kept or {}) do out[id] = true end
    -- And what you should read or use now (26.53.109, UseNow.lua): a book or a recipe you can learn.
    for id, e in pairs(ns.useNow.Now()) do out[id] = out[id] or e.why ~= "learn" or "you can learn what it teaches now" end
    return out
end

-- (0.35.707) "When I first got to Thunder Bluff, it told me to take out the logging rope and the Warsong
-- oil because I needed them for turn-ins. And now it just told me you need to go to the bank and put them
-- back in." The route's "take ... out of your bank" step (Nav/Goals.lua, <quest>:bank) goes the moment the
-- things are in your bags, and with it the only reason Flow had to keep them out: as trade goods they
-- were "kept for later", which is the bank. Now what a quest's step had you take out is remembered, with
-- its quest, and stays with you until that quest leaves your log (handed in or dropped).
-- Pure: remember what the steps take out. taken: { [itemID] = questID } (changed in place); goals: steps.
function B.NoteTaken(taken, goals)
    for _, g in ipairs(goals or {}) do
        local qid = type(g.key) == "string" and tonumber(g.key:match("^(%d+):bank$"))
        if qid and type(g.fetch) == "table" then
            for id in pairs(g.fetch) do if type(id) == "number" then taken[id] = qid end end
        end
    end
    return taken
end
-- Pure: what stays out: the remembered things whose quest is still in your log; the rest is forgotten.
-- inLog(questID) -> true / false / nil (nil: can't tell: kept).
function B.KeptOut(taken, inLog)
    local out = {}
    for id, qid in pairs(taken or {}) do
        local yes = inLog and inLog(qid)
        if yes == false then taken[id] = nil else out[id] = qid end
    end
    return out
end
local function questInLog(qid)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local ok, i = pcall(C_QuestLog.GetLogIndexForQuestID, qid)
        if ok then return (ns.api.Safe(i) or 0) > 0 end
    end
    return nil
end
function B.TakenOut(goals)
    if not ns.db.banker then return {} end
    ns.db.banker.takenFor = ns.db.banker.takenFor or {}
    B.NoteTaken(ns.db.banker.takenFor, goals)
    return B.KeptOut(ns.db.banker.takenFor, questInLog)
end
ns:PerCharacter("banker.takenFor")

-- (0.35.660) "Flow Banker is not showing me to take out items, but Flow Professions is saying to get 26
-- silk out of the bank, so can we have a professions area in there?" Flow Banker took out only what a
-- step on your route asked for, and the profession plan's "Get from your bank" step is on the route
-- only with Professions ticked under Route (and never on the main route: it has its own arrow). Now
-- the plan's own steps say what comes out, whatever the route shows.
-- Pure: { [itemID] = { n = how many, reason = words } } from the plan's steps (SP.lastStops).
-- (0.35.661) "It took silk out, but why? I don't have the recipe yet." Only what a craft you can make now
-- takes comes out: a step's materials wait in the bank while it's blocked (learn the recipe first, no
-- known forge...). A recipe kept in the bank (bankget:) is the thing you learn: it always comes.
function B.ProfFetchBy(stops)
    local out, usable = {}, {}
    for _, g in ipairs(stops or {}) do
        if not g.blockedBy and type(g.reagents) == "table" and not (type(g.key) == "string" and g.key:find("^bank:")) then
            for k, v in pairs(g.reagents) do
                if type(k) == "number" then usable[k] = true
                elseif type(v) == "table" and v.id then usable[v.id] = true end
            end
        end
    end
    for _, g in ipairs(stops or {}) do
        local prof = g.prof or (type(g.key) == "string" and g.key:match("^bank:(.+)$")) or "your professions"
        local always = type(g.key) == "string" and g.key:find("^bankget:") ~= nil
        for id, n in pairs(type(g.fetch) == "table" and g.fetch or {}) do
            if type(id) == "number" and (always or usable[id]) then
                local e = out[id]
                if e then e.n = e.n + (tonumber(n) or 1)
                else out[id] = { n = tonumber(n) or 1, reason = string.format("for your %s plan", prof) } end
            end
        end
    end
    return out
end
function B.ProfFetch()
    local SP = ns.skillPlan
    -- (26.53.107: as many as the one bank step says, which knows what your bags have room for.)
    return ns.craftBank.ForBanker(B.ProfFetchBy(SP and SP.lastStops or {}))
end

-- A check on Flow itself (0.35.460): steps on your route that take out of the
-- bank what Flow Banker holds there for a quest across the sea. Must be none.
--   goals: steps with .fetch; parked: ns.db.banker.parked; cont: yours
-- Pure. -> { "itemID: the step's words" }
function B.Conflicts(goals, parked, cont)
    local out = {}
    local QG = ns.questBags
    for _, g in ipairs(goals or {}) do
        for id in pairs(type(g.fetch) == "table" and g.fetch or {}) do
            if QG and QG.ParkedAway and QG.ParkedAway(parked, id, cont) then
                out[#out + 1] = tostring(id) .. ": " .. tostring(g.text or g.key)
            end
        end
    end
    table.sort(out)
    return out
end
function B.ConflictsNow()
    local N = ns.nav
    if not (N and N.Goals) then return {} end
    local all = {}
    for _, list in ipairs({ N:Goals() or {}, N.blockedGoals or {}, N.hiddenGoals or {} }) do
        for _, g in ipairs(list) do all[#all + 1] = g end
    end
    local pos = N.PlayerPos and N:PlayerPos()
    return B.Conflicts(all, ns.db.banker and ns.db.banker.parked, (pos and pos.cont) or (ns.questBags and ns.questBags.lastCont))
end

-- Pure: things Flow would both take out of the bank and put back in (there
-- must be none: "it tries to deposit the same things that it just withdrew").
-- take: the Take out rows; put: the rows to put away. -> { itemID }
function B.Thrash(take, put)
    local out, putting = {}, {}
    for _, r in ipairs(put or {}) do if r.id then putting[r.id] = true end end
    for _, r in ipairs(take or {}) do if r.id and putting[r.id] then out[#out + 1] = r.id end end
    table.sort(out)
    return out
end

-- Your own banking choices (saved for all your characters).
function B.Rules()
    ns.db.banker.rules = ns.db.banker.rules or {}
    return ns.db.banker.rules
end
-- Pure: the next choice for an item on a click. banks: it goes to the bank
-- now; mine: your choice so far (nil: Flow's). Left click flips it; a right
-- click (reset) goes back to Flow's own.
function B.NextRule(banks, mine, reset)
    if reset then return nil end
    if mine then return (mine == "bank") and "carry" or "bank" end
    return banks and "carry" or "bank"
end
-- Pure: every item Flow keeps, for the window: what goes to the bank first,
-- then what stays with you, each by name. -> { { id, name, count, bank,
-- why, mine } }
function B.PutCells(rows, needed, rules, waits, whys)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if type(r) == "table" and r.action == "keep" and r.id then
            local bank, why = B.Banks(r, needed, rules, waits, whys)
            out[#out + 1] = { id = r.id, name = r.name, count = r.count or 1, bank = bank and true or false, why = why,
                              mine = rules and rules[r.id] or nil,
                              -- (Why Flow keeps it at all, and by which rule: the tooltip says.)
                              reason = r.reason, rule = r.rule, sell = r.sell, quality = r.quality,
                              unbound = r.bound == false and (tostring(r.kind):find("^Weapon") or tostring(r.kind):find("^Armor")) and true or nil }
        end
    end
    table.sort(out, function(a, b)
        if a.bank ~= b.bank then return a.bank end
        return tostring(a.name) < tostring(b.name)
    end)
    return out
end

-- One move, not two (0.35.351). "It tries to deposit the same things that it
-- just withdrew ... make it so that it can't get into these situations."
-- Whatever Flow's reasons say, once it has moved a thing one way it doesn't
-- offer to move it back until you've changed continent (the one thing that
-- really changes what a quest thing is for) or reloaded. Your own choice for
-- a thing is never held back.
--   moved: { [itemID] = { dir = "in" | "out", cont } }   -> may it go `dir` now?
B.moved = {}
function B.Settled(moved, id, dir, cont)
    local m = moved and id and moved[id]
    if not m or m.dir == dir then return true end
    return m.cont ~= cont
end
local function contNow()
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if p and p.cont ~= nil then B.lastCont = p.cont end
    return B.lastCont or "?"
end
-- Pure: rows without the ones Flow just moved the other way (your own choices stay).
function B.Unmoved(rows, moved, dir, cont, rules)
    local out = {}
    for _, r in ipairs(rows or {}) do
        local mine = r.mine or (rules and r.id and rules[r.id] ~= nil)
        if mine or B.Settled(moved, r.id, dir, cont) then out[#out + 1] = r end
    end
    return out
end

-- The list right now: rows to bank.
function B.List()
    local D = ns.disposition
    if not (D and D.Inventory) then return {} end
    local ok, rows = pcall(D.Inventory, D)
    if not ok then return {} end
    local QG = ns.questBags
    local whys, shorts
    if QG and QG.WaitWhys then whys, shorts = QG.WaitWhys() end
    local list = B.Pick(rows, B.Needed(), B.Rules(), QG and QG.Waits() or nil, whys, shorts)
    return B.Unmoved(list, B.moved, "in", contNow(), B.Rules())
end

-------------------------------------------------------------------------------
-- Withdraw: what comes out of the bank (0.35.341)
-------------------------------------------------------------------------------
-- "It should also have a To sell, and that's the one the Flow Seller will
-- take care of ... Linen Cloth says sell, your First Aid is past it, but it
-- doesn't take it back out of my bank. The bank needs to show that it's
-- going to withdraw those and at the next vendor sell them."
B.LEAVES = { sell = "vendor", ah = "auction house", de = "disenchant", quest = "your quest", route = "your route", prof = "your professions",
    destroy = "to destroy", carry = "your choice" }

-- Pure: what steps on your route have you take out of the bank:
-- { [itemID] = the step's words }. goals: steps with .fetch = { [itemID] = n }.
-- (0.35.669) And how many: { [itemID] = n } as the second answer. "It had me get out the Craftsman's Writ:
-- Tranquil Mechanical Yeti, all 5 of them. I don't really understand why." The step said "take 1 out of
-- your bank", and the whole stack came out: the count was dropped here.
function B.FetchBy(goals)
    local out, counts = {}, {}
    for _, g in ipairs(goals or {}) do
        for id, n in pairs(type(g.fetch) == "table" and g.fetch or {}) do
            if tonumber(n) and n > 0 then counts[id] = (counts[id] or 0) + n end
            out[id] = out[id] or tostring(g.text or g.title or "a step on your route")
        end
    end
    return out, counts
end
function B.RouteFetch()
    local N = ns.nav
    if not (N and N.Goals) then return {}, {} end
    return B.FetchBy(ns.bankFetch.Now(N:Goals() or {}))   -- (26.53.137: a quest's things when the route is about to go there)
end
-- What comes out first and may fill your bags: a step, a quest, your professions, and what you chose yourself.
B.URGENT = { route = true, quest = true, prof = true, carry = true }
-- Pure: is anything in the take-out list needed now (a step, a quest), not just for sale?
function B.TakeUrgent(rows)
    for _, r in ipairs(rows or {}) do
        if B.URGENT[r.action or ""] then return true end
    end
    return false
end
-- (Never taken out by Flow: gear and quest items. Whether one is soulbound
-- can't be told while it lies in the bank.)
B.NOT_OUT = { [2] = true, [4] = true, [12] = true }

-- Pure: what's in your bags that leaves at a vendor or the auction house.
-- rows: D.Inventory's. -> { { id, name, count, action, reason } }, as sorted.
-- And, after those, what you keep by your own choice (0.35.345): "I was
-- clicking on the things in To sell and they disappeared, and now I can't get
-- them back." A thing you told Flow to keep, or once bought back, stays in
-- this list, marked "Kept", so the same click that took it out puts it back.
B.KEPT_RULES = { yourChoice = "your choice", neverSell = "you bought it back" }
function B.SellRows(rows)
    local out, kept = {}, {}
    for _, r in ipairs(rows or {}) do
        -- (0.35.662) Marked to destroy (by Flow, a leftover no vendor buys, or by you): listed, so a click can
        -- clear the mark. Flow destroys nothing.
        if type(r) == "table" and r.action == "keep" and r.destroy then
            out[#out + 1] = { id = r.id, name = r.name, count = r.count or 1, stacks = r.stacks or 1, action = "destroy", reason = r.reason,
                              mine = r.rule == "yourChoice" or nil, destroy = true, sell = r.sell, quality = r.quality }
        elseif type(r) == "table" and r.action ~= "quest" and r.action ~= "route" and r.action ~= "prof" and B.LEAVES[r.action or ""] then
            out[#out + 1] = { id = r.id, name = r.name, count = r.count or 1, stacks = r.stacks or 1, action = r.action, reason = r.reason,
                              mine = r.rule == "yourChoice" or nil, notWorn = r.listed, sell = r.sell, quality = r.quality }
        elseif type(r) == "table" and r.action == "keep" and B.KEPT_RULES[r.rule or ""] then
            kept[#kept + 1] = { id = r.id, name = r.name, count = r.count or 1, stacks = r.stacks or 1, action = "keep", kept = true,
                                reason = B.KEPT_RULES[r.rule], mine = r.rule == "yourChoice" or nil, bought = r.rule == "neverSell" or nil,
                                notWorn = r.listed, sell = r.sell, quality = r.quality }
        end
    end
    for _, r in ipairs(kept) do out[#out + 1] = r end
    return out
end

-- Pure: every sell, keep or destroy choice you've made, as rows (things you
-- carry or not), by name. mine: { [itemID] = "sell" | "keep" | "destroy" };
-- never: { [itemID] = true } (bought back).
function B.ChoiceRows(mine, never, name)
    local out, seen = {}, {}
    for id, what in pairs(mine or {}) do
        if type(id) == "number" and (what == "sell" or what == "keep") then
            seen[id] = true
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = 0, mine = true, listed = true,
                              kept = what == "keep" or nil, action = what == "keep" and "keep" or "sell",
                              reason = what == "keep" and "your choice" or "you chose to sell it" }
        elseif type(id) == "number" and what == "destroy" then   -- (26.53.76: it was listed only while you carried it)
            seen[id] = true
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = 0, mine = true, listed = true,
                              destroy = true, action = "destroy", reason = "you marked it" }
        elseif type(id) == "number" and (what == "list" or what == "wear") then   -- (26.52.76: SellNotWear.lua)
            seen[id] = true
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = 0, mine = true, listed = true,
                              kept = what == "wear" or nil, notWorn = what == "list" or nil, wear = what == "wear" or nil,
                              action = what == "wear" and "keep" or "ah",
                              reason = what == "wear" and "you chose to wear it" or "you chose to sell it, not wear it" }
        end
    end
    for id in pairs(never or {}) do
        if type(id) == "number" and not seen[id] then
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = 0, listed = true, kept = true, bought = true,
                              action = "keep", reason = "you bought it back" }
        end
    end
    table.sort(out, function(a, b)
        if (a.kept and 1 or 0) ~= (b.kept and 1 or 0) then return not a.kept end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

-- Pure: what's in your bank that Flow would sell now, by name.
--   items: { [itemID] = count }; decide(id) -> { action, reason, item = {
--   classID, name } } or nil (not loaded); rules: your choices ("bank": it
--   stays there; "carry": all of it comes out, 26.53.76).
--   quest(id) -> the title of a quest of yours that can use it here, or nil
--   (0.35.344): what you banked for a quest comes back out when the quest
--   can go on.
--   route(id) -> the words of a step on your route that has you take it out
--   ("Get from your bank: 5 Mild Spices"), or nil (0.35.353): the step's
--   things are in the same list, so Take out does the step.
--   prof(id) -> { n, reason } (0.35.660): what your profession plan takes out (B.ProfFetch), as many as it says.
function B.TakeOutRows(items, decide, rules, quest, route, prof)
    local out = {}
    for id, count in pairs(items or {}) do
        if type(id) == "number" and type(count) == "number" and count > 0 and not (rules and rules[id] == "bank") then
            local v = decide(id)
            local item = type(v) == "table" and v.item or nil
            local title = quest and quest(id) or nil
            local step, stepN
            if route then step, stepN = route(id) end
            local plan = prof and prof(id) or nil
            -- What a goal of yours (/flow goal, Goals.lua) holds stays in the bank: only the
            -- copies over it come out to be sold or let go. (The bank holds a goal's copies first.)
            local goal = ns.itemGoals and ns.itemGoals.Want and ns.itemGoals.Want(id) or 0
            local spare = math.max(0, count - goal)
            if rules and rules[id] == "carry" then
                out[#out + 1] = { id = id, name = (item and item.name) or ns.itemName.Say(id), count = count, action = "carry",
                                  reason = "you chose to carry it", mine = true, bank = true }
            elseif step then
                -- (0.35.669) As many as the step says (route(id)'s second answer), not the whole stack.
                local n = (tonumber(stepN) and stepN > 0) and math.min(count, stepN) or count
                out[#out + 1] = { id = id, name = (item and item.name) or ns.itemName.Say(id), count = n, take = n < count and n or nil,
                                  action = "route", reason = step, bank = true }
            elseif title then
                out[#out + 1] = { id = id, name = (item and item.name) or ns.itemName.Say(id), count = count, action = "quest", reason = title, bank = true }
            elseif plan then
                local n = math.min(count, math.max(1, plan.n or count))
                out[#out + 1] = { id = id, name = (item and item.name) or ns.itemName.Say(id), count = n, take = n, action = "prof", reason = plan.reason, bank = true }
            -- (0.35.656) Something bought to resell comes out whatever its kind: an Eggscilloscope
            -- Prototype (a quest item, which otherwise stays in the bank) sat there, unsold.
            -- (0.35.661) A leftover quest item Flow would sell or destroy comes out too: "it left all of those
            -- quest items in the bank that we don't need anymore" (Nugget Slug, Deepmoss Egg...). Quest items
            -- stayed in the bank whatever Flow thought of them.
            elseif item and v.destroy and v.rule == "leftover" and spare > 0 then
                out[#out + 1] = { id = id, name = item.name or ns.itemName.Say(id), count = spare, take = spare < count and spare or nil,
                                  action = "destroy", reason = v.reason, bank = true }
            elseif item and (v.action == "sell" or v.action == "ah") and (v.resale or v.listed or v.rule == "leftover" or not B.NOT_OUT[item.classID or 0])
                and spare > 0 then
                out[#out + 1] = { id = id, name = item.name or ns.itemName.Say(id), count = spare, take = spare < count and spare or nil,
                                  action = v.action, reason = v.reason, bank = true, mine = v.rule == "yourChoice" or nil, notWorn = v.listed }
            elseif item and v.action == "keep" and (v.rule == "professionMaterial" or v.bankOver) and type(v.keepCount) == "number"
                and (#(v.reasons or {}) <= 1 or (v.bankOver and ns.disposition.KeepTotal(v) ~= nil))
                and count > v.keepCount and not B.NOT_OUT[item.classID or 0] then
                -- More than your professions need (0.35.457, KeepAmount.lua): the
                -- bank keeps that many, the rest comes out to be sold.
                -- (26.52.11) The same for a rule that keeps a stack of the best (BagSweep.lua, v.bankOver): 62 Silk
                -- Bandages in the bank keep 20 there; 42 come out to be sold.
                local over = count - v.keepCount
                -- (26.52.15) Not taken out for a vendor that won't take it (D.InsteadOfVendor): the auction house
                -- when it can be posted, else it stays where it is.
                local act = v.bankOver and "sell" or "ah"
                if act == "sell" then
                    local how = ns.disposition.InsteadOfVendor and ns.disposition.InsteadOfVendor(item)
                    if how == "ah" then act = "ah" elseif how == "drop" then act = nil end
                end
                if act then
                    out[#out + 1] = { id = id, name = item.name or ns.itemName.Say(id), count = over, take = over, action = act, bank = true,
                                      reason = string.format("%s (%d kept, %s)", v.keepWords or "more than your professions need", v.keepCount, tostring(v.reason)) }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if tostring(a.name) ~= tostring(b.name) then return tostring(a.name) < tostring(b.name) end
        return a.id < b.id
    end)
    return out
end

-------------------------------------------------------------------------------
-- Room, and somewhere to sell it (0.35.467)
-------------------------------------------------------------------------------
-- "Flow's telling me to take four things out of the bank to sell them ... My
-- inventory is full, and it's still telling me to take out four things ...
-- It's also telling me to do it over here in the Crossroads ... and there's
-- not an auction here. In the Crossroads, the Uninspected Shipment toggles on
-- for some amount of time, and then it goes back to the auctioneer, but you
-- don't have both there at any given time."
-- With one bag slot free Flow made a step "Bank: take 4 thing(s) out to sell"
-- (nearly full bags made ANY bank step worth it, also one that only takes
-- things out), at the nearest bank, for things meant for an auction house.
--   * Room: what comes out to be sold leaves B.KEEP_FREE bag slots free, and
--     with no room there is nothing to take out and no step for it. What a
--     step or a quest needs out comes first and may fill your bags.
--   * Somewhere to sell it: what's for the auction house comes out only at a
--     bank with an auctioneer within B.AH_NEAR yards. At any other bank it
--     stays in, isn't listed and makes no step.
--   * Taking turns: a banker and an auctioneer Flow has met within
--     B.TURNS_YARDS of each other share a spot, one at a time (the
--     Crossroads' Uninspected Shipment). Neither can be counted on: a bank
--     step goes to a banker that's always there when you know one on this
--     continent, and such an auctioneer doesn't make its bank one "with an
--     auction house".
B.KEEP_FREE = 2
B.AH_NEAR = 500
B.TURNS_YARDS = 30

-- Pure: yards between two places with world coordinates (nil: can't tell).
local function apart(a, b)
    if not (a and b and a.wx and b.wx and a.cont == b.cont) then return nil end
    return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
end
-- Pure: does a place share its spot with one of `others` (another NPC)?
function B.TakesTurns(pt, others, yards)
    for _, o in ipairs(others or {}) do
        local d = apart(pt, o)
        if d and d <= (yards or B.TURNS_YARDS) and o.name ~= pt.name then return true end
    end
    return false
end
-- Pure: the bankers that are always there; all of them when you know no other.
--   -> list, how many were left out
function B.Steady(bankers, auctioneers, yards)
    local out = {}
    for _, b in ipairs(bankers or {}) do
        if not B.TakesTurns(b, auctioneers, yards) then out[#out + 1] = b end
    end
    if #out == 0 then return bankers or {}, 0 end
    return out, #(bankers or {}) - #out
end
-- Pure: is an auctioneer you can count on within `near` yards of a place?
function B.AuctionNear(pt, auctioneers, bankers, near, yards)
    for _, a in ipairs(auctioneers or {}) do
        local d = apart(pt, a)
        if d and d <= (near or B.AH_NEAR) and not B.TakesTurns(a, bankers, yards) then return true end
    end
    return false
end
-- Pure: the rows without what's for the auction house.
function B.NotForAuction(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do if r.action ~= "ah" then out[#out + 1] = r end end
    return out
end
-- (26.52.15) Pure: the rows someone buys: what's only marked to drop (a Sapphire of Aku'Mai) isn't a reason to send
-- you to the bank ("Bank: take 9 thing(s) out to sell" counted it). Flow Banker's list still shows it.
-- (26.53.76: nor what you chose to carry: it comes out when you're there.)
function B.Bought(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do if r.action ~= "destroy" and r.action ~= "carry" then out[#out + 1] = r end end
    return out
end
-- Pure: how many slots of things to sell may come out with `free` bag slots.
function B.Room(free, keep)
    if free == nil then return nil end
    return math.max(0, free - (keep or B.KEEP_FREE))
end
-- Pure: the bank slots that come out now. slots: { { bag, slot, itemID } };
-- urgent: { [itemID] = true } (a step or a quest needs it: first, and up to
-- your last free slot); the rest leaves `keep` slots free. free nil: all.
function B.FitOut(slots, urgent, free, keep)
    if free == nil then return slots or {} end
    local out, left = {}, free
    for _, s in ipairs(slots or {}) do
        if urgent and urgent[s[3]] and left > 0 then out[#out + 1] = s; left = left - 1 end
    end
    local room = math.max(0, left - (keep or B.KEEP_FREE))
    for _, s in ipairs(slots or {}) do
        if not (urgent and urgent[s[3]]) and room > 0 then out[#out + 1] = s; room = room - 1 end
    end
    return out
end
-- Pure: is a bank step worth it? stacks: to put away; out: what can come out
-- there to be sold (it fits). Nearly full bags make a stop worth it only for
-- what goes IN.
function B.WorthBank(stacks, out, free, min)
    stacks, out = stacks or 0, out or 0
    if stacks + out >= (min or B.MIN_STACKS) then return true end
    return stacks > 0 and free ~= nil and free <= 2
end

-- Bankers and auctioneers Flow knows on this continent, with where they stand.
local function known(kind, max)
    local S = ns.services
    if not (S and S.All) then return {} end
    local ok, list = pcall(S.All, S, kind, max or 20)
    return ok and type(list) == "table" and list or {}
end
-- Is there an auctioneer you can count on near where you stand?
function B.AuctionNearMe()
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if not (p and p.wx) then return false end
    return B.AuctionNear({ cont = p.cont, wx = p.wx, wy = p.wy }, known("auction"), known("bank"))
end

-- Pure: `left` of the rows go on; each of the others gets its reason in `whys` ({ [itemID] = words }). -> left
function B.HeldBack(rows, left, why, whys)
    local on = {}
    for _, r in ipairs(left) do on[r.id] = true end
    for _, r in ipairs(rows) do if not on[r.id] then whys[r.id] = why end end
    return left
end
B.stayWhy = {}

-- Right now (remembered a few seconds: it asks every rule about each thing in the bank).
local takeMemo = { at = -100, rows = {} }
local function takeOutReset() takeMemo.at = -100 end
B._TakeOutReset = takeOutReset   -- (tests)
function B.TakeOut(fresh)
    local now = GetTime()
    if not fresh and now - takeMemo.at < 10 then return takeMemo.rows end
    local D = ns.disposition
    local rows = {}
    if D and D.DecideId then
        local fetch, fetchN = B.RouteFetch()
        local okP, planned = pcall(B.ProfFetch)
        planned = okP and planned or {}
        rows = B.TakeOutRows(ns.db.bank and ns.db.bank.items, function(id)
            local ok, v = pcall(D.DecideId, D, id)
            return ok and v or nil
        end, B.Rules(), ns.questBags and ns.questBags.NeededHere or nil, function(id) return fetch[id], fetchN and fetchN[id] end,
            function(id) return planned[id] end)
    end
    -- (26.53.76) What would come out but is held back now, and why: Withdraw's grid says it on the thing.
    B.stayWhy = {}
    rows = B.HeldBack(rows, B.Unmoved(rows, B.moved, "out", contNow(), nil), "Flow just put it in", B.stayWhy)
    -- (26.53.137) A quest's things that wait: for the way there, or for good, as you skipped that step (BankFetch.lua).
    local coming = {}
    for _, r in ipairs(rows) do coming[r.id] = true end
    for id in pairs(ns.db.bank and ns.db.bank.items or {}) do
        if not coming[id] and not B.stayWhy[id] then B.stayWhy[id] = ns.questBags.StayWhy(id) end
    end
    -- (0.35.467: at a bank with no auction house near, what's for the auction
    -- house stays in. Away from a bank the whole list stands: the route picks
    -- a bank where it can be sold.)
    if B.AtBank() and not B.AuctionNearMe() then
        rows = B.HeldBack(rows, B.NotForAuction(rows), "it's for the auction house, and none is near this bank", B.stayWhy)
    end
    takeMemo.at, takeMemo.rows = now, rows
    return rows
end

-- Pure: how many of the bank's slots to take out with `free` bag slots left.
function B.TakeCount(slots, free)
    if free == nil then return slots or 0 end
    return math.max(0, math.min(slots or 0, free))
end

-------------------------------------------------------------------------------
-- Depositing (at an open bank)
-------------------------------------------------------------------------------
local bankOpen = false
local useItem = (C_Container and C_Container.UseContainerItem) or UseContainerItem

function B.AtBank() return bankOpen end

-- Auto-cleanup: after a deposit, the game's Clean Up on the bank, then on
-- your bags. The tick is in the window's header (on).
local function sortBank() return (C_Container and C_Container.SortBankBags) or _G.SortBankBags end
local function sortBags() return (C_Container and C_Container.SortBags) or _G.SortBags end
function B.AutoCleanup() return ns.db.banker.autoCleanup ~= false end
function B.CanCleanup() return sortBank() ~= nil or sortBags() ~= nil end
-- Pure: run it? moved: stacks just deposited.
function B.ShouldCleanup(moved, on, canSort, atBank, inCombat)
    return (moved or 0) > 0 and on ~= false and canSort and atBank and not inCombat
end
function B:Cleanup(moved)
    if not B.ShouldCleanup(moved, B.AutoCleanup(), B.CanCleanup(), B.AtBank(), InCombatLockdown()) then return false end
    local bank, bags = sortBank(), sortBags()
    local ok, err = true, nil
    if bank then ok, err = pcall(bank) end
    -- (The bags a moment later: the game does one tidy-up at a time.)
    if bags then C_Timer.After(1.5, function() if not InCombatLockdown() then pcall(bags) end end) end
    ns:Log("bank", ok and string.format("cleaned up after moving %d stack(s)", moved) or ("bank cleanup failed: " .. tostring(err)))
    return true
end

-- The bag slots of what's to put away: { { bag, slot, itemID, count } }. list: B.List's.
function B.PutSlots(list)
    -- (want[id]: true for all of it, or how many stacks stay with you: B.Spare.)
    local want = {}
    for _, r in ipairs(list or B.List()) do
        if r.id then want[r.id] = r.spare and (r.keepStacks or B.KEEP_STACKS) or true end
    end
    local slots, spare = {}, {}
    ns.disposition:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        if not (id and want[id]) then return end
        local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
        local count = info and ns.api.Safe(info.stackCount) or 1
        if want[id] == true then
            slots[#slots + 1] = { bag, slot, id, count }
        else
            spare[id] = spare[id] or {}
            table.insert(spare[id], { bag = bag, slot = slot, count = count })
        end
    end)
    for id, stacks in pairs(spare) do
        for _, s in ipairs(B.SpareSlots(stacks, want[id])) do slots[#slots + 1] = { s.bag, s.slot, id, s.count } end
    end
    return slots
end

-- Pure (0.35.813): the chat lines for the quest things that go in for a quest across the sea.
--   list: B.Pick's rows (.waitWhy on those). -> { "Flow Banker: <name> goes in: <why>." }
function B.WaitLines(list)
    local out = {}
    for _, r in ipairs(list or {}) do
        if r.waitWhy then out[#out + 1] = string.format("Flow Banker: %s goes in: %s.", tostring(r.name), tostring(r.waitWhy)) end
    end
    return out
end

-- Puts the listed items into the bank, one stack every B.STEP seconds, as many as it has room for.
-- Stops when the bank closes or a fight starts.
function B:Deposit(noClean)
    if not bankOpen or not useItem or InCombatLockdown() then return 0 end
    local plan = B.PutPlan()
    local slots = plan.slots
    local cont = contNow()
    B.order = nil   -- (the grid sorts itself again: what comes out first)
    for _, s in ipairs(slots) do B.moved[s[3]] = { dir = "in", cont = cont } end
    for i, s in ipairs(slots) do
        C_Timer.After((i - 1) * B.STEP, function()
            if bankOpen and not InCombatLockdown() then pcall(useItem, s[1], s[2]) end
        end)
    end
    if #slots > 0 then
        ns:Print(string.format("Flow Banker: putting %d stack(s) in the bank%s.", #slots,
            plan.green > #slots and string.format(" (%d more when it has room)", plan.green - #slots) or ""))
        -- (0.35.813) A quest thing says why, in chat, as it goes: "Flow Banker told me to put
        -- Stormheart's Still-beating Heart in the bank ... I'm really confused." Never a surprise.
        local okL, list = pcall(B.List)
        for _, l in ipairs(B.WaitLines(okL and list or {})) do ns:Print(l) end
        C_Timer.After(#slots * B.STEP + 0.5, function()
            B.FillSoon()
            if not noClean then B:Cleanup(#slots) end   -- (Move all tidies once, at the very end)
        end)
    elseif plan.green > 0 then
        ns:Print("Flow Banker: your bank is full, so nothing was put away.")
    end
    return #slots
end

-- What comes out first, and may take your last free slot (B.URGENT): { [itemID] = true }. rows: B.TakeOut's.
function B.UrgentOut(rows)
    local out = {}
    for _, r in ipairs(rows or B.TakeOut()) do
        if r.id and B.URGENT[r.action or ""] then out[r.id] = true end
    end
    return out
end
-- The bank slots that come out now: all of a thing, or as many as its row
-- says (row.take, 0.35.457: what's over the amount your professions need).
function B.BankSlotsOut(rows)
    local want = {}
    for _, r in ipairs(rows or B.TakeOut(true)) do want[r.id] = r.take or true end
    local SP = ns.skillPlan
    if not (SP and SP.BankSlotsWith) then return {} end
    local ok, slots = pcall(SP.BankSlotsWith, want)
    if not ok or type(slots) ~= "table" then return {} end
    if not ns.keepAmount then return slots end
    -- Whole slots, then the part of a stack that whole slots couldn't give
    -- (0.35.473: an entry with .split = how many to take from that slot).
    local whole, splits = ns.keepAmount.TakeSlots(slots, want)
    local out = {}
    for _, s in ipairs(whole) do out[#out + 1] = s end
    for _, s in ipairs(splits or {}) do out[#out + 1] = { s[1], s[2], s[3], s[4], split = s[4] } end
    return out
end

-- Part of a bank stack into your bags: `n` of it are picked up and set down in
-- an empty bag slot. (The game's own right-click moves a whole stack only.)
function B.SplitOut(bag, slot, n)
    local C = C_Container
    local split = (C and C.SplitContainerItem) or _G.SplitContainerItem
    local pick = (C and C.PickupContainerItem) or _G.PickupContainerItem
    if not (split and pick) then return false, "this client can't split a stack" end
    if CursorHasItem and CursorHasItem() then return false, "something is on your pointer" end
    local toBag, toSlot = ns.bagSlots.EmptySlot()
    if not toBag then return false, "no empty bag slot" end
    pcall(split, bag, slot, n)
    if not (CursorHasItem and CursorHasItem()) then return false, "the game didn't split it" end
    pcall(pick, toBag, toSlot)
    -- (Never leave a thing on the pointer: back where it came from.)
    if CursorHasItem and CursorHasItem() and ClearCursor then pcall(ClearCursor) return false, "it couldn't be set down" end
    return true, toBag, toSlot   -- (26.51.44: where it went: Flow Seller sells a part from there)
end

-- Takes out what's green on Withdraw, a stack every B.STEP seconds, as far as your bags have room.
function B:Withdraw(noClean)
    if not bankOpen or not useItem or InCombatLockdown() then return 0 end
    -- (0.35.467: what a step or a quest needs first; the rest leaves B.KEEP_FREE slots free.)
    local plan = B.TakePlan()
    local n = plan.n
    local cont = contNow()
    B.order = nil
    for i = 1, n do
        local s = plan.slots[i]
        if s[3] then B.moved[s[3]] = { dir = "out", cont = cont } end
        C_Timer.After((i - 1) * B.STEP, function()
            if not bankOpen or InCombatLockdown() then return end
            if s.split then
                local ok, done, why = pcall(B.SplitOut, s[1], s[2], s.split)
                if not (ok and done) then ns:Log("bank", string.format("couldn't take %d of item %s out of a stack: %s", s.split, tostring(s[3]), tostring(ok and why or done))) end
            else
                pcall(useItem, s[1], s[2])
            end
        end)
    end
    if n > 0 then
        ns:Print(string.format("Flow Banker: taking %d stack(s) out of the bank%s.", n,
            n < plan.green and string.format(" (%d more when your bags have room)", plan.green - n) or ""))
        ns:Log("bank", string.format("took %d of %d stack(s) out", n, plan.green))
        C_Timer.After(n * B.STEP + 0.8, function()
            takeMemo.at = -100
            if ns.disposition then ns.disposition:Invalidate() end
            B.FillSoon()
            if not noClean then B:Cleanup(n) end
        end)
    elseif plan.green > 0 then
        ns:Print(string.format("Flow Banker: no room in your bags for what comes out (it leaves %d slots free), so nothing was taken out.", B.KEEP_FREE))
    end
    return n
end

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local function build()
    local f = CreateFrame("Frame", "FlowBanker", UIParent)
    f:SetSize(330, 124 + B.ROWS * 15)   -- (0.35.221: 14 more, so two lines of words fit above the grid)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("LEFT", UIParent, "LEFT", 380, 60)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Banker", "Interface\\Icons\\INV_Misc_Bag_10")
    -- Auto-cleanup, as in the Flow Seller's header: after a deposit the game's
    -- own tidy-up runs on the bank and your bags (0.35.217).
    f.clean = CreateFrame("CheckButton", nil, f.head, "UICheckButtonTemplate")
    f.clean:SetSize(20, 20)
    f.clean:SetPoint("RIGHT", f.head, "RIGHT", -24, 0)
    f.clean.label = f.head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.clean.label:SetPoint("RIGHT", f.clean, "LEFT", 0, 0)
    f.clean.label:SetText("Auto-cleanup")
    f.clean:SetChecked(B.AutoCleanup())
    f.clean:SetScript("OnClick", function(self)
        ns.db.banker.autoCleanup = self:GetChecked() and true or false
        ns:Print("clean up the bank and your bags after items are moved " .. (B.AutoCleanup() and "on" or "off"))
    end)
    f.clean:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Auto-cleanup", 1, 1, 1)
        GameTooltip:AddLine(B.CanCleanup() and "After Deposit, Withdraw or Move all, once everything has moved, Flow tidies your bank and your bags with the game's own Clean Up (the broom)."
            or "This client has no Clean Up for the bank or bags, so there's nothing for Flow to run.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    f.clean:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:EnableMouse(true)
    -- Ctrl-drag moves it, like Flow's other windows; where you put it is kept.
    local p = ns.db.banker.point
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.banker end, "point"), true)
    tinsert(UISpecialFrames, "FlowBanker")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    -- The three views, as words under the title: the one showing is gold.
    f.tabs = {}
    for i, v in ipairs(B.VIEWS) do
        local tb = CreateFrame("Button", nil, f)
        tb.text = tb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tb.text:SetPoint("LEFT")
        tb.text:SetText(v.label)
        -- Each as wide as its words, one after the other (four fit since 0.35.341).
        tb:SetSize(math.max(30, (tb.text:GetStringWidth() or 60)), 16)
        if i == 1 then tb:SetPoint("TOPLEFT", 8, -27) else tb:SetPoint("LEFT", f.tabs[B.VIEWS[i - 1].key], "RIGHT", B.TAB_GAP, 0) end
        tb:SetScript("OnClick", function() B:Show(v.key) end)
        f.tabs[v.key] = tb
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) B:Scroll(delta) end)
    f.note:SetPoint("TOPLEFT", 10, -50)
    f.note:SetPoint("TOPRIGHT", -10, -50)
    f.note:SetJustifyH("LEFT")
    f.undo = ns.theme.PanelButton(f, "Undo", 54, 18)
    f.undo:SetPoint("TOPRIGHT", -10, -48)
    f.undo:SetScript("OnClick", function() B:UndoClick() end)
    ns.TipOnHover(f.undo, function() return B.said and ns.sellChoice.Tip(B.said) or {} end)
    f.undo:Hide()
    f.rows = {}
    for i = 1, B.ROWS do
        local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        -- Under the words above, however many lines they take (0.35.238: a
        -- two-line note ran into the first row), with B.NOTE_GAP between.
        local gap = -B.NOTE_GAP - (i - 1) * 15
        r:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, gap)
        r:SetPoint("TOPRIGHT", f.note, "BOTTOMRIGHT", 0, gap)
        r:SetJustifyH("LEFT")
        r:SetWordWrap(false)
        f.rows[i] = r
        -- A line of "Auction prices" opens that item's chart (Flow Prices, 0.35.301).
        local rb = CreateFrame("Button", nil, f)
        rb:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 1); rb:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, -1)
        rb.hl = rb:CreateTexture(nil, "HIGHLIGHT")
        rb.hl:SetAllPoints(); rb.hl:SetColorTexture(1, 1, 1, 0.08)
        rb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        rb:SetScript("OnClick", function(self, button) B:RowClick(self, button) end)
        ns.priceChart.AltClick(rb, function(self) return self.id end)   -- (26.52.68: the chart, and nothing switched)
        rb:SetScript("OnEnter", function(self)
            if not self.id then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            for n, l in ipairs(B.RowTip(B.view, self.row)) do
                if n == 1 then GameTooltip:AddLine(l, 1, 1, 1, true) else GameTooltip:AddLine(l, 0.7, 0.7, 0.7, true) end
            end
            local hint = (B.view == "choices" or B.view == "sum") and ns.priceChart.ClickHint(self)   -- (elsewhere any click opens it)
            if hint then GameTooltip:AddLine(hint, 0.7, 0.7, 0.7, true) end
            GameTooltip:Show()
        end)
        rb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rb:Hide()
        f.rowButtons = f.rowButtons or {}
        f.rowButtons[i] = rb
    end
    -- "Auction prices": a small search, by any part of the name (0.35.221).
    f.search = ns.ui.TextBox(f, { search = true, width = 120, height = 18, max = 30, onChange = function(_, text) B.SetFilter(text) end })
    f.search:SetPoint("BOTTOMRIGHT", -12, 10)
    f.search.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.search.label:SetPoint("RIGHT", f.search, "LEFT", -8, 0)
    f.search.label:SetText("Search:")
    -- The buttons at the bottom. Grey, each still says why when you point at it.
    f.buttons = {}
    local function button(text, w, click, tip)
        local b = ns.theme.PanelButton(f, text, w, 22)
        b:SetScript("OnClick", click)
        if b.SetMotionScriptsWhileDisabled then b:SetMotionScriptsWhileDisabled(true) end
        ns.TipOnHover(b, tip or function() return b.tip or { b:GetText() or "" } end)   -- (b.tip: B.DrawButton)
        f.buttons[#f.buttons + 1] = b
        return b
    end
    -- Deposit and Withdraw: every bank-or-carry choice you've made (also for things not there now), and back.
    f.all = button("Overrides", 96, function()
        B.allRules = not B.allRules
        B.offset = 0
        B:Fill()
    end, function() return B.AllTip(B.view, B.allRules) end)
    f.all:SetPoint("BOTTOMLEFT", 10, 8)
    -- On the right (0.35.269: in the middle it lay over the left one's end).
    f.go = button("Deposit", 112, function() B:GoClick() end)
    f.go:SetPoint("BOTTOMRIGHT", -10, 8)
    -- Summary, at a bank (26.53.76): one way, the other, or both, beside each other: 310 wide in all.
    f.both = button("Move all", 64, function() B:Both() end)
    f.both:SetPoint("BOTTOMRIGHT", -10, 8)
    f.take = button("Withdraw", 86, function() B:Withdraw() end)
    f.take:SetPoint("RIGHT", f.both, "LEFT", -4, 0)
    f.put = button("Deposit", 74, function() B:Deposit() end)
    f.put:SetPoint("RIGHT", f.take, "LEFT", -4, 0)
    -- (26.52.119) Summary: a bigger bag into one of the bank's bag slots (BankBags.lua), one a click.
    f.bag = button("Swap bag", 74, function() ns.bankBags.Click() end, function()
        local s = (B.swaps or {})[1]
        if not s then return { "Swap bag", "No bag to swap." } end
        local tip = ns.bankBags.Tip(s, ns.bankBags.Why(s))
        table.insert(tip, 1, ns.bankBags.Line(s))
        return tip
    end)
    f.bag:SetPoint("BOTTOMLEFT", 10, 8)
    -- Your sell and keep choices: all dropped at once.
    f.reset = button("Reset all", 76, function() B:ResetSell() end, function()
        return { "Reset all", "Drops every choice of yours to sell, keep or destroy a thing, so Flow decides again what's sold." }
    end)
    f.reset:SetPoint("BOTTOMRIGHT", -10, 8)
    f:Hide()
    return f
end

-- The window's views. "put": what to put away (the Deposit button). "bank":
-- what Flow saw in your bank when it was last open, readable anywhere.
-- "prices": what Flow last saw at the auction house.
B.TAB_GAP = 12
B.VIEWS = {
    -- (0.35.456: the window opens here: everything that will move, both ways, and Do both.)
    { key = "sum", label = "Summary" },
    -- (0.35.448: named for what happens at the bank: what goes in, what comes out. They were "To bank" and "To sell".)
    { key = "put", label = "Deposit" },
    { key = "out", label = "Withdraw" },   -- (26.53.76: a grid of your bank; it was the "sell" list)
    { key = "find", label = "Find" },   -- (0.35.449: one search over your bags and your bank)
    { key = "bank", label = "Bank" },
    { key = "prices", label = "Prices" },
}
-- Pages without a tab of their own: your sell and keep choices, from Flow Seller's Overrides (B:ShowOverrides).
B.PAGES = { choices = true }
B.GRIDS = { put = true, out = true, bank = true }
B.view, B.offset = "put", 0

-- Pure: "just now", "25 min ago", "3 h ago", "2 days ago".
function B.Ago(seconds)
    seconds = tonumber(seconds)
    if not seconds or seconds < 0 then return "some time ago" end
    if seconds < 90 then return "just now" end
    if seconds < 5400 then return math.floor(seconds / 60 + 0.5) .. " min ago" end
    if seconds < 129600 then return math.floor(seconds / 3600 + 0.5) .. " h ago" end
    return math.floor(seconds / 86400 + 0.5) .. " days ago"
end

local function nameOf(id)
    local ok, name = pcall(function() return ns.api.ItemInfo and ns.api.ItemInfo(id) end)
    if ok and type(name) == "string" and name ~= "" then return name end
    -- (Not loaded yet: ask the game for it, the next fill has the name.)
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nil
end

local function byName(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end
-- Pure: the bank's rows, by name. items: { [itemID] = count }; name(id) ->
-- its name or nil. -> { { id, name, count } }.
function B.BankRows(items, name)
    local out = {}
    for id, c in pairs(items or {}) do
        if type(id) == "number" and type(c) == "number" and c > 0 then
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = c }
        end
    end
    table.sort(out, byName)
    return out
end

-- Pure: the auction prices' rows, by name. prices: { [itemID] = { price, at } }.
function B.PriceRows(prices, name)
    local out = {}
    for id, e in pairs(prices or {}) do
        if type(id) == "number" and type(e) == "table" and tonumber(e.price) then
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), price = e.price, at = e.at }
        end
    end
    table.sort(out, byName)
    return out
end
-- (26.52.104) The same rows, kept between fills. With the 7,900 items a few scans know, every letter typed in the
-- search named, sorted and wrote out all of them again: a tenth of a second a letter (and the three slowest
-- self-tests at a reload). An item's name is asked for until the game has it, and the order made again only when a
-- name or an item came or went; prices and times are read again every time.
-- kept: the caller's table, {} at first. now: seconds. -> rows (as B.PriceRows), whether they were put in order again
B.NAME_AGAIN = 30   -- seconds before an item without a name is asked for again
function B.KeptPriceRows(kept, prices, name, now)
    prices = prices or {}
    local has, rows, fresh = kept.has or {}, kept.rows or {}, false
    kept.has, kept.rows, kept.asked = has, rows, kept.asked or {}
    local n = 0
    for id, e in pairs(prices) do
        if type(id) == "number" and type(e) == "table" and tonumber(e.price) then
            n = n + 1
            local r = has[id]
            if not r then
                r = { id = id, name = ns.itemName.Plain(id), unnamed = true }
                has[id], rows[#rows + 1], fresh = r, r, true
            end
            r.price, r.at = e.price, e.at
            if r.unnamed and now - (kept.asked[id] or -B.NAME_AGAIN) >= B.NAME_AGAIN then
                kept.asked[id] = now
                local got = name and name(id)
                if got then r.name, r.unnamed, kept.asked[id], fresh = got, nil, nil, true end
            end
        end
    end
    if n < #rows then   -- (some are gone)
        for i = #rows, 1, -1 do
            local id = rows[i].id
            local e = prices[id]
            if not (type(e) == "table" and tonumber(e.price)) then has[id] = nil; table.remove(rows, i) end
        end
    end
    if fresh then table.sort(rows, byName) end
    return rows, fresh
end
-- Pure: one price's line. Written for the lines you see, not for all of them.
function B.PriceLine(r, now, money)
    local name = r.unnamed and ns.itemName.Say(r.id) or r.name   -- (asked for here: the lines you see, never all of them)
    return string.format("%s  |cffffd100%s|r each  |cff999999(%s)|r", name, money(r.price), B.Ago(now - (r.at or 0)))
end

-- Pure: the lines for a window of `rows` lines over `n` things, starting
-- after `offset`: first and last index shown, and how many are below.
function B.Window(n, offset, rows)
    local maxOff = math.max(0, n - rows)
    offset = math.max(0, math.min(offset or 0, maxOff))
    local last = math.min(n, offset + rows)
    return offset + 1, last, n - last, offset
end

-- The search box's text changed: the list narrows to it.
function B.SetFilter(text)
    B.filter = text or ""
    B.offset = 0
    B:Fill()
end

-- Pure: the rows whose name holds `text` (any part, any case); no text: all.
function B.Filter(rows, text)
    text = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    if text == "" then return rows end
    local out = {}
    for _, r in ipairs(rows or {}) do
        if type(r.name) == "string" and r.name:lower():find(text, 1, true) then out[#out + 1] = r end
    end
    return out
end

-------------------------------------------------------------------------------
-- Find (0.35.449): one search over your bags and your bank
-------------------------------------------------------------------------------
-- "I really like the Flow Banker to have a search area, and as soon as the
-- user starts to type in it, it searches everything from bags to bank ... and
-- it just shows you if you have it, where it is."
-- The "Find" view: type any part of a name, and each thing you have is a
-- line saying how many are in your bags and how many in your bank (the bank
-- as Flow last saw it open). /flow find <text> says the same in chat. And
-- when you type in the game's own bag search, a small note under it says
-- what your bank holds by that name. Not the guild bank: Flow has never read
-- one.
-- Pure: the things whose name holds `text`. bags, bank: { [itemID] = count };
-- name(id) -> its name. -> { { id, name, bags, bank } } by name; no text: {}.
function B.FindRows(bags, bank, text, name)
    text = type(text) == "string" and text:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
    local out = {}
    if text == "" then return out end
    local seen = {}
    for _, src in ipairs({ bags or {}, bank or {} }) do
        for id in pairs(src) do
            if type(id) == "number" and not seen[id] then
                seen[id] = true
                local n = name and name(id) or nil
                if type(n) == "string" and n:lower():find(text, 1, true) then
                    out[#out + 1] = { id = id, name = n, bags = tonumber(bags and bags[id]) or 0, bank = tonumber(bank and bank[id]) or 0 }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end
-- Pure: one thing's line.
function B.FindLine(r)
    local parts = {}
    if (r.bags or 0) > 0 then parts[#parts + 1] = r.bags .. " in your bags" end
    if (r.bank or 0) > 0 then parts[#parts + 1] = r.bank .. " in your bank" end
    return string.format("%s  |cff999999%s|r", tostring(r.name), table.concat(parts, ", "))
end
-- What's in your bags now: { [itemID] = count }.
function B.BagCounts()
    local out = {}
    local D = ns.disposition
    if not (D and D.Inventory) then return out end
    local ok, rows = pcall(D.Inventory, D)
    for _, r in ipairs(ok and rows or {}) do
        if r.id then out[r.id] = (out[r.id] or 0) + (r.count or 1) end
    end
    return out
end
-- Looks now. -> rows, and whether Flow has ever seen inside your bank.
function B.Find(text)
    local bank = ns.db.bank or {}
    return B.FindRows(B.BagCounts(), bank.items, text, nameOf), bank.seenAt ~= nil
end
ns.commands.find = function(arg)
    local rows, seen = B.Find(arg)
    if (arg or "") == "" then ns:Print("/flow find <part of a name>: looks in your bags and your bank. Or the Find view of the Flow Banker.") return end
    ns:Print(string.format("\"%s\": %d thing(s) in your bags and your bank%s", tostring(arg), #rows, seen and "" or " (Flow hasn't seen inside your bank yet: open it once)"))
    for i, r in ipairs(rows) do
        if i > 20 then print(string.format("  ... and %d more", #rows - 20)) break end
        print("  " .. B.FindLine(r))
    end
end

-- The game's own bag search: a note under it with what your bank holds by that name.
B.BAG_FIND_MIN, B.BAG_FIND_MAX = 3, 5
-- Pure: the note's lines for a search (nil: nothing to say).
function B.BagFindLines(rows, max)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if (r.bank or 0) > 0 then
            if #out >= (max or B.BAG_FIND_MAX) then out[#out + 1] = "..." break end
            out[#out + 1] = string.format("%d x %s", r.bank, tostring(r.name))
        end
    end
    if #out == 0 then return nil end
    table.insert(out, 1, "In your bank:")
    return out
end
local bagNote
local function bagSearchChanged(box)
    local text = box and box.GetText and box:GetText() or ""
    local lines
    if type(text) == "string" and #text >= B.BAG_FIND_MIN and not (ns.db.banker and ns.db.banker.off) then
        local ok, rows = pcall(B.Find, text)
        lines = ok and B.BagFindLines(rows) or nil
    end
    if not lines then
        if bagNote then bagNote:Hide() end
        return
    end
    if not bagNote then
        bagNote = CreateFrame("Frame", "FlowBagFind", UIParent)
        bagNote:SetFrameStrata("DIALOG")
        bagNote:EnableMouse(false)
        bagNote.bg = bagNote:CreateTexture(nil, "BACKGROUND")
        bagNote.bg:SetAllPoints()
        bagNote.bg:SetColorTexture(0.05, 0.05, 0.08, 0.92)
        bagNote.text = bagNote:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bagNote.text:SetPoint("TOPLEFT", 6, -5)
        bagNote.text:SetJustifyH("LEFT")
    end
    bagNote.text:SetText(table.concat(lines, "\n"))
    bagNote:SetSize(math.max(120, bagNote.text:GetStringWidth() + 12), bagNote.text:GetStringHeight() + 10)
    bagNote:ClearAllPoints()
    bagNote:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
    bagNote:Show()
end
B._BagNote = function() return bagNote end   -- (tests)
B._BagSearchChanged = bagSearchChanged
ns:On("PLAYER_LOGIN", function()
    local box = _G.BagItemSearchBox
    if box and box.HookScript then
        box:HookScript("OnTextChanged", function(self) pcall(bagSearchChanged, self) end)
        box:HookScript("OnHide", function() if bagNote then bagNote:Hide() end end)
    end
end)

-- What a view shows now: the line above the list, and its lines (text; of the prices, their rows).
function B.ViewLines(view)
    local now = time()
    B.lineIds, B.lineRows = nil, nil   -- (lines to click: auction prices and Find (Flow Prices), your choices, Summary)
    if view == "bank" then
        local bank = ns.db.bank or {}
        local rows = B.BankRows(bank.items, nameOf)
        local out = {}
        for _, r in ipairs(rows) do out[#out + 1] = string.format("%d x %s", r.count, r.name) end
        if not bank.seenAt then
            return "Flow hasn't seen inside your bank yet. Open it once and Flow remembers what's there.", out
        end
        return string.format("%d thing(s) in your bank, as Flow saw it %s:", #rows, B.Ago(now - bank.seenAt)), out
    elseif view == "prices" then
        local AH = ns.auction
        local prices = {}
        if AH and AH.Prices then
            local ok, p = pcall(AH.Prices, AH)
            if ok and type(p) == "table" then prices = p end
        end
        B.priceKept = B.priceKept or {}
        local all = B.KeptPriceRows(B.priceKept, prices, nameOf, GetTime())
        local rows = B.Filter(all, B.filter)
        B.lineIds = {}
        for i, r in ipairs(rows) do B.lineIds[i] = r.id end
        -- (The rows themselves: B:Fill writes the ones on screen, B.PriceLine.)
        if #all == 0 then
            return "No auction prices yet: Flow reads them when you open the auction house.", rows
        end
        if #rows < #all then
            return string.format("%d of %d item(s) with \"%s\" in the name (the cheapest buyout Flow last saw):", #rows, #all, tostring(B.filter)), rows
        end
        return string.format("The cheapest buyout Flow last saw, for %d item(s). Search below.", #rows), rows
    elseif view == "find" then
        local rows, seen = B.Find(B.filter)
        local out = {}
        B.lineIds = {}   -- (26.52.68: a click on a line, Alt or not, opens its price chart)
        for i, r in ipairs(rows) do out[#out + 1] = B.FindLine(r); B.lineIds[i] = r.id end
        local text = type(B.filter) == "string" and B.filter or ""
        if text:gsub("%s", "") == "" then
            return "Type part of a name below: Flow looks in your bags and your bank and says where each thing is.", out
        end
        return string.format("%d thing(s) with \"%s\" in the name%s:", #rows, text,
            seen and "" or " (your bank isn't in it yet: open it once and Flow remembers what's there)"), out
    elseif view == "choices" then
        local okR, rows = pcall(ns.disposition.Inventory, ns.disposition)
        local mine = B.ChoiceRows(ns.db.sell and ns.db.sell.mine, ns.db.sell and ns.db.sell.never, nameOf)
        local lines, ids, lineRows = B.ChoiceLines(mine, B.SellRows(okR and rows or {}))
        B.lineIds, B.lineRows = ids, lineRows
        return "Flow Seller goes by this list. Click a line to flip it (sell or keep); right-click: Flow's own choice.", lines
    elseif view == "out" then
        local out = {}
        for _, r in ipairs(B.TakeOut()) do out[#out + 1] = B.ChoiceLine(r) end
        return #out > 0 and string.format("%d thing(s) come out of your bank:", #out) or "Nothing in your bank is wanted out.", out
    elseif view == "sum" then
        local put, take = B.List(), B.TakeOut()
        local okB, swaps = pcall(function() return ns.bankBags.Swaps() end)
        B.swaps = okB and swaps or {}
        local lines, ids, rows = B.SumLines(put, take, B.swaps)
        B.lineIds, B.lineRows = ids, rows
        B.sumPlans = B.AtBank() and { put = B.PutPlan(put), take = B.TakePlan(take) } or nil
        local first = B.sumPlans and B.FirstNow(B.sumPlans.put, B.sumPlans.take) or nil
        if B.sumPlans then B.sumPlans.first = first end
        return B.SumNote(B.Stacks(put), #take, B.AtBank(), first, #B.swaps), lines
    end
    local list = B.List()
    local out = {}
    for _, r in ipairs(list) do
        out[#out + 1] = string.format("%d x %s  |cff999999(%s)|r", r.count or 1, tostring(r.name), tostring(r.waitShort or r.reason or ""))
    end
    if #list == 0 then return "Nothing to put away: what's in your bags you carry or need soon.", out end
    return string.format("%d stack(s) Flow keeps for later and nothing on your route uses now:", B.Stacks(list)), out
end

-------------------------------------------------------------------------------
-- "In your bank", drawn as the bank looks: a grid of slots, read only
-------------------------------------------------------------------------------
-- "Flow Banker ... to look like it does when I'm at the actual bank, just
-- read-only" (0.35.215). Each slot in the bank's own order, with its icon
-- and count; empty slots stay empty squares. Hover a slot for the item.
-- Nothing can be moved from here: it's a picture of what Flow last saw.
-- (A bank Flow saw before 0.35.215 has no slot order kept: its things are
-- shown by name, without the empty slots, until you open the bank again.)
B.COLS, B.GRID_ROWS, B.CELL = 8, 6, 34

-- Pure: the grid's cells. layout: the bank slot by slot ({ id, count } or
-- false); without one, items ({ [id] = count }) by name. -> { { id, count }
-- or false }, and whether it's the bank's own order.
function B.Cells(layout, items, name)
    if type(layout) == "table" and #layout > 0 then
        local out = {}
        for i, s in ipairs(layout) do
            out[i] = (type(s) == "table" and s[1]) and { id = s[1], count = s[2] or 1 } or false
        end
        return out, true
    end
    local out = {}
    for _, r in ipairs(B.BankRows(items, name)) do out[#out + 1] = { id = r.id, count = r.count } end
    return out, false
end

-- Pure: which cells show. n cells, scrolled down `offset` rows.
--   -> first cell, the offset in range, rows below the last one shown
function B.GridWindow(n, offset, cols, rows)
    local total = math.ceil((n or 0) / cols)
    local maxOff = math.max(0, total - rows)
    offset = math.max(0, math.min(offset or 0, maxOff))
    return offset * cols + 1, offset, maxOff - offset
end

local function makeCell(f, i)
    local c = CreateFrame("Frame", nil, f)
    c:SetSize(B.CELL - 2, B.CELL - 2)
    local col, row = (i - 1) % B.COLS, math.floor((i - 1) / B.COLS)
    c:SetPoint("TOPLEFT", 14 + col * B.CELL, -82 - row * B.CELL)
    c.edge = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.edge:SetPoint("TOPLEFT", -1, 1); c.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    c.edge:SetColorTexture(0.3, 0.3, 0.33, 0.9)
    c.back = c:CreateTexture(nil, "BACKGROUND", nil, 2)
    c.back:SetAllPoints()
    c.back:SetColorTexture(0.08, 0.08, 0.1, 1)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetAllPoints()
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.count = c:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    c.count:SetPoint("BOTTOMRIGHT", -1, 1)
    c:EnableMouse(true)
    c:SetScript("OnEnter", function(self)
        if not self.id then return end
        ns.Tip(self, "ANCHOR_RIGHT")
        -- (This cell says what Flow does with the thing itself: the item's own
        -- Flow lines would say it a second and third time.)
        ns.tipQuiet = self.cell and self or nil
        if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) end
        GameTooltip:AddLine(" ")
        local cell = self.cell
        if cell then
            for _, l in ipairs(B.CellTip(cell)) do GameTooltip:AddLine(l.text, l.r, l.g, l.b, true) end
        else
            GameTooltip:AddLine("In your bank, as Flow last saw it. Go to a bank to take it out.", 0.6, 0.6, 0.6, true)
        end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", function(self) if ns.tipQuiet == self then ns.tipQuiet = nil end; GameTooltip:Hide() end)
    c:SetScript("OnHide", function(self) if ns.tipQuiet == self then ns.tipQuiet = nil end end)
    c:SetScript("OnMouseUp", function(self, button) B:CellClick(self, button) end)
    ns.priceChart.AltClick(c, B.CellChart)
    c:Hide()
    return c
end

-- Pure: every choice you've made, as cells (things you carry or not): to
-- the bank first, then by name. side "bank": as Withdraw says it.
function B.RuleCells(rules, name, side)
    local out = {}
    for id, rule in pairs(rules or {}) do
        if type(id) == "number" and (rule == "bank" or rule == "carry") then
            out[#out + 1] = { id = id, name = (name and name(id)) or ns.itemName.Say(id), count = 0, bank = rule == "bank", mine = rule,
                              side = side, out = side == "bank" and rule == "carry" or nil, row = side == "bank" and { action = rule } or nil,
                              why = rule == "bank" and "you chose to bank it" or "you chose to carry it" }
        end
    end
    table.sort(out, function(a, b)
        if a.bank ~= b.bank then return a.bank end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end

-- A cell of Deposit or Withdraw: green edge = its button moves it, grey and
-- dimmed = it stays where it is, gold = your own choice. (nil: a plain bank slot.)
function B.StyleCell(c, cell)
    if not cell then
        c.edge:SetColorTexture(0.3, 0.3, 0.33, 0.9)
        c.icon:SetDesaturated(false)
        c.icon:SetAlpha(1)
        return
    end
    local goes = B.Green(cell)
    if cell.mine then c.edge:SetColorTexture(1, 0.82, 0.1, 1)
    elseif goes then c.edge:SetColorTexture(0.2, 0.9, 0.3, 1)
    else c.edge:SetColorTexture(0.3, 0.3, 0.33, 0.9) end
    c.icon:SetDesaturated(not goes)
    c.icon:SetAlpha(goes and 1 or 0.6)
end
-- Pure: a cell's tooltip, three lines at most (0.35.347; it was five, under
-- three more of Flow's on the item itself): where it goes and why, why Flow
-- keeps it, and the clicks. -> { { text, r, g, b } }
function B.CellTip(cell)
    local out = {}
    if type(cell) ~= "table" then return out end
    if cell.side == "bank" then return B.OutTip(cell) end   -- (Withdraw's: BankMoves.lua)
    local why = cell.mine and "your choice" or tostring(cell.why or "Flow's choice")
    if cell.bank and cell.of then why = string.format("%d of %d, %s", cell.count, cell.of, why) end
    out[#out + 1] = { text = (cell.bank and "Goes to the bank: " or "Stays with you: ") .. why .. ".",
                      r = cell.bank and 0.2 or 0.8, g = cell.bank and 0.9 or 0.8, b = cell.bank and 0.3 or 0.8 }
    local short = ns.disposition.ShortReason(cell.reason)
    if short ~= "" then out[#out + 1] = { text = "Flow keeps it: " .. short .. ".", r = 1, g = 0.82, b = 0 } end
    local clicks = "Click: " .. (cell.bank and "keep it with you" or "put it in the bank") .. ". Right-click: Flow's choice."
    if cell.rule == "neverSell" or cell.rule == "yourChoice" then clicks = clicks .. " Alt-click: Flow may sell it again." end
    if cell.id and cell.unbound then clicks = clicks .. " Shift-click: sell it at the auction house, don't wear it."
    elseif cell.id and ((cell.sell or 0) > 0 or cell.quality == 0) then clicks = clicks .. " Shift-click: sell it." end
    out[#out + 1] = { text = clicks, r = 0.6, g = 0.6, b = 0.6 }
    return out
end
-- Pure: why Flow keeps the thing in a cell (the longer form; /flow banker).
function B.WhyLines(cell)
    local out = {}
    if cell and cell.reason and cell.reason ~= "" then out[#out + 1] = "Flow keeps it: " .. tostring(cell.reason) .. "." end
    if cell and cell.rule == "neverSell" then
        out[#out + 1] = "You bought it back from a vendor once, so Flow never sells it. Alt-click: let Flow sell it again."
    elseif cell and cell.rule == "yourChoice" then
        out[#out + 1] = "Alt-click: Flow's own choice again."
    end
    if cell and cell.id and cell.unbound then
        out[#out + 1] = "Shift-click: sell it at the auction house, don't wear it. Your choice: " .. B.UNDO .. "."
    elseif cell and cell.id and ((cell.sell or 0) > 0 or cell.quality == 0) then
        out[#out + 1] = "Shift-click: sell it at the next vendor. Your choice: " .. B.UNDO .. "."
    end
    return out
end
-- (26.52.68) Pure: the item whose price chart Alt + click on a cell opens. nil where Alt-click already means
-- "Flow may sell it again" (its tooltip says so): that click keeps its meaning.
function B.CellChart(c)
    local rule = c.cell and c.cell.rule
    if rule == "neverSell" or rule == "yourChoice" then return nil end
    return c.id
end
-- (26.53.106) A choice that lasts, made here: the words over the grid say it, with Undo beside them, until your next click
-- (SellChoice.lua). -> true when it changed
function B.Choose(cell, what, quiet)
    local line = ns.sellChoice.Make(cell.id, what, "Shift-click in Flow Banker", cell.name)
    if not line then return false end
    if not quiet then B.said = line end
    B:Fill()
    return true
end
function B:UndoClick()
    local line = B.said
    B.said = nil
    if line then ns.sellChoice.Undo(line) end
    B:Fill()
    return line ~= nil
end
-- A click on a cell of Deposit or Withdraw: bank it or carry it, one choice for both; right-click: Flow's own choice.
-- Alt-click on something you once bought back: Flow may sell it again.
function B:CellClick(c, button, alt, shift)
    local cell = c and c.cell
    if not cell then return false end
    if alt == nil then alt = ns.hands.Alt() end
    if shift == nil then shift = ns.hands.Shift() end
    if cell.side == "bank" and (alt or shift) then return false end   -- (selling is said of what you carry: Deposit, Flow Seller)
    B.KeepOrder()   -- (the cells stay where they are: a second click switches the same one back)
    B.said = nil    -- (what the last click said has been read)
    -- (26.52.76) Gear that isn't bound yet: to the auction house, and not worn (SellNotWear.lua).
    if shift and not alt and cell.unbound then
        return B.Choose(cell, "list", c.quiet)
    end
    -- Shift-click: sell it (your choice), when a vendor buys it.
    if shift and not alt then
        if not ((cell.sell or 0) > 0 or cell.quality == 0) then
            if not c.quiet then ns:Print(tostring(cell.name) .. ": vendors won't buy it, so there's nothing to choose.") end
            return false
        end
        return B.Choose(cell, "sell", c.quiet)
    end
    if alt then
        if (cell.rule ~= "neverSell" and cell.rule ~= "yourChoice") or not ns.disposition.Forget(cell.id, "Alt-click in Flow Banker") then return false end
        if not c.quiet then ns:Print(tostring(cell.name) .. ": Flow may sell it again (it goes by its usual rules now).") end   -- (quiet: the self-test)
        if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
        B:Fill()
        return true
    end
    B.Rules()[cell.id] = B.NextRule(cell.bank, cell.mine, button == "RightButton")
    takeOutReset()
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("banking choice") end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end   -- (the bank icons on your bags follow)
    B:Fill()
    return true
end

-- Fills (or hides) the grid. -> the line above it, when it shows.
function B:FillGrid(show)
    local f = B.frame
    B.gridShow = show
    if not f then return nil end
    f.cells = f.cells or {}
    if not show then
        for _, c in ipairs(f.cells) do c:Hide() end
        return nil
    end
    local bank = ns.db.bank or {}
    local cells, own
    if show == "put" then
        -- What Flow keeps in your bags: to the bank (green) or with you (grey).
        local D = ns.disposition
        local okR, rows = pcall(D.Inventory, D)
        local QG = ns.questBags
        local list = B.List()
        cells = B.allRules and B.RuleCells(B.Rules(), nameOf) or B.AgreePut(
            B.PutCells(okR and rows or {}, B.Needed(), B.Rules(), QG and QG.Waits() or nil, QG and QG.WaitWhys and (QG.WaitWhys()) or nil), list)
        B.plan = B.PutPlan(list)
    elseif show == "out" then
        -- What's in your bank: out to your bags (green) or stays there (grey).
        local take = B.TakeOut()
        cells = B.allRules and B.RuleCells(B.Rules(), nameOf, "bank") or B.OutCells(bank.items, take, B.stayWhy, B.Rules(), nameOf)
        B.plan = B.TakePlan(take)
    else
        cells, own = B.Cells(bank.layout, bank.items, nameOf)
    end
    local moves = show ~= "bank"   -- (Deposit or Withdraw: each cell has its choice)
    if moves then cells = B.SameOrder(cells, B.order) end
    B.cellsNow = moves and cells or nil
    -- (The marks of what comes out of the bank follow a click: read again.)
    if show ~= "put" and ns.bagIcons then ns.bagIcons.bankOut, ns.bagIcons.bankOutWhy = nil, nil end
    local first, offset, below = B.GridWindow(#cells, B.offset, B.COLS, B.GRID_ROWS)
    B.offset = offset
    local used = 0
    for _, s in ipairs(cells) do if s then used = used + 1 end end
    for i = 1, B.COLS * B.GRID_ROWS do
        local c = f.cells[i] or makeCell(f, i)
        f.cells[i] = c
        local s = cells[first + i - 1]
        if s == nil then
            c:Hide()
        else
            c.id = s and s.id or nil
            c.cell = moves and s or nil
            B.StyleCell(c, c.cell)
            -- Flow's marks on the cell, as on a bag or bank slot (0.35.477): what
            -- Flow does with it, the professions it's for, the spec arrows.
            if ns.bagIcons and ns.bagIcons.PaintId then
                pcall(ns.bagIcons.PaintId, c, s and s.id or nil, show ~= "put", show == "put" and s and s.bank or false)
            end
            if s then
                c.icon:SetTexture((ns.api.ItemIcon and ns.api.ItemIcon(s.id))
                    or (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(s.id))
                    or "Interface\\Icons\\INV_Misc_QuestionMark")
                c.icon:Show()
                c.count:SetText((s.count or 1) > 1 and s.count or "")
            else
                c.icon:Hide()
                c.count:SetText("")
            end
            c:Show()
        end
    end
    if moves and B.allRules then
        return string.format("Your own choices (%d), for Deposit and Withdraw alike. Click one to flip it, right-click to drop it.%s", #cells,
            (below > 0 or offset > 0) and " (scroll)" or "")
    end
    if show ~= "put" and not bank.seenAt then return "Flow hasn't seen inside your bank yet. Open it once and Flow remembers what's there." end
    if moves then
        return B.GridNote(show == "put" and "put" or "take", B.plan.green, B.plan.n, B.AtBank(), bank.seenAt and B.Ago(time() - bank.seenAt) or "never",
            below > 0 or offset > 0)
    end
    return string.format("Your bank as Flow saw it %s: %d slot(s) used%s.%s", B.Ago(time() - bank.seenAt), used,
        own and string.format(" of %d", #cells) or "", (below > 0 or offset > 0) and " Scroll for more." or "")
end

-- (26.53.182) The spec arrows on Deposit's cells once more, a few a frame: which spec each thing is for is worked out beside
-- the painting (KeepSets.lua, K.AskMarks) and came after them. -> its job, or nil: no such cells show
function B.GridAgain()
    local f = B.frame
    if not (f and f:IsShown() and f.cells and B.gridShow == "put") then return nil end
    return ns.perf.Spread("Flow Banker: the arrows again", function(breathe)
        for _, c in ipairs(f.cells) do
            breathe()
            if B.gridShow ~= "put" then return end
            if c:IsShown() and c.id then ns.bagIcons.PaintId(c, c.id, false, c.cell and c.cell.bank or false) end
        end
    end)
end

function B:Fill()
    local f = B.frame
    if not f then return end
    -- Your bank and what moves are grids of slots, not lists (FillGrid, above).
    local gridView = B.GRIDS[B.view]
    local note, lines
    if gridView then
        B.lineIds, B.lineRows = nil, nil
        note, lines = B:FillGrid(B.view), {}
    else
        note, lines = B.ViewLines(B.view)
        B:FillGrid(nil)
    end
    if B.said and not ns.sellChoice.Stands(B.said) then B.said = nil end   -- (changed elsewhere since)
    f.note:SetPoint("TOPRIGHT", B.said and -(f.undo:GetWidth() + 16) or -10, -50)
    f.undo:SetShown(B.said ~= nil)
    f.note:SetText(B.said and (ns.sellChoice.Words(B.said)) or note)
    local first, last, below = 1, 0, 0
    if not gridView then
        local offset
        first, last, below, offset = B.Window(#lines, B.offset, B.ROWS)
        B.offset = offset
    end
    for i = 1, B.ROWS do
        local at = first + i - 1
        local text = at <= last and lines[at] or ""
        if type(text) == "table" then text = B.PriceLine(text, time(), ns.auction.Money) end   -- (a price's row)
        if i == B.ROWS and below > 0 then
            text = string.format("|cff999999... and %d more (scroll)|r", below + 1)
        end
        f.rows[i]:SetText(text)
        local rb = f.rowButtons and f.rowButtons[i]
        if rb then
            rb.id = (B.lineIds and at <= last and not (i == B.ROWS and below > 0)) and B.lineIds[at] or nil
            rb.row = rb.id and B.lineRows and B.lineRows[at] or nil
            rb:SetShown(rb.id ~= nil)
        end
    end
    for key, tb in pairs(f.tabs) do
        if key == B.view then tb.text:SetTextColor(1, 0.82, 0) else tb.text:SetTextColor(0.6, 0.6, 0.6) end
    end
    -- The same on Deposit and Withdraw (0.35.456): "Overrides" lists only what
    -- you switched yourself, and the same button leads back.
    local moves = B.view == "put" or B.view == "out"
    f.all:SetShown(moves)
    f.all:SetText(B.AllTip(B.view, B.allRules)[1])
    f.reset:SetShown(B.view == "choices")
    f.reset:SetEnabled(B.ChoiceCount() > 0)
    f.search:SetShown(B.view == "prices" or B.view == "find")
    f.search.label:SetShown(B.view == "prices" or B.view == "find")
    f.go:SetShown(moves)
    if moves then B.DrawButton(f.go, B.view == "put" and "put" or "take", B.plan, B.AtBank()) end
    local swaps = B.view == "sum" and B.swaps or {}
    f.bag:SetShown(B.AtBank() and #swaps > 0)
    f.bag:SetText(swaps[1] and swaps[1].place.size == 0 and "Put bag in" or "Swap bag")
    f.bag:SetEnabled(swaps[1] ~= nil and ns.bankBags.Why(swaps[1]) == nil)
    local plans = B.AtBank() and B.view == "sum" and B.sumPlans or nil
    for _, way in ipairs({ "put", "take", "both" }) do
        f[way]:SetShown(plans ~= nil)
        if plans then B.DrawButton(f[way], way == "both" and "all" or way, plans[way] or plans, true) end
    end
    -- (26.53.76) What's under the mouse changed with the click: its tooltip says so at once.
    ns.TipAgain(f.rowButtons, f.cells, f.buttons)
end

-- Pure: the left button's words, then what a click does.
-- all: the view is showing your overrides now.
function B.AllTip(view, all)
    if all and view == "out" then return { "In my bank", "Back to everything in your bank." } end
    if all then return { "In my bags", "Back to the things in your bags now." } end
    return { "Overrides", "Lists only what you switched yourself (to the bank, or to stay with you), also things that aren't there now. The same list on Deposit and Withdraw." }
end

-------------------------------------------------------------------------------
-- Summary (0.35.456)
-------------------------------------------------------------------------------
-- "There's an overview or summary tab that starts, and that's where the Do
-- both button is, and then we just show a summary of what's going to move into
-- the bank and out of the bank, and then the user can hover over any item to
-- see why."
-- Pure: the view's lines. put: B.List's rows; take: B.TakeOut's; swaps: BB.Swaps' (26.52.119: bags for its bag slots).
--   -> lines, ids ({ [line] = itemID }, none for a heading), rows ({ [line] =
--      { dir = "in" | "out" | "bag", row } })
function B.SumLines(put, take, swaps)
    local lines, ids, rows = {}, {}, {}
    if #(swaps or {}) > 0 then
        lines[1] = string.format("|cffffd100Into a bag slot of the bank|r  |cff999999(%d)|r", #swaps)
        for _, s in ipairs(swaps) do
            lines[#lines + 1] = "   " .. ns.bankBags.Line(s)
            ids[#lines], rows[#lines] = s.id, { dir = "bag", row = s }
        end
    end
    local function add(dir, r)
        local count = (r.count or 1) > 0 and ((r.count or 1) .. " x ") or ""
        -- (0.35.813) A quest thing put away for a quest across the sea says which and where, on its line.
        local note = (dir == "in" and r.waitShort) and ("  |cff999999(" .. tostring(r.waitShort) .. ")|r") or ""
        lines[#lines + 1] = "   " .. count .. tostring(r.name) .. note
        ids[#lines], rows[#lines] = r.id, { dir = dir, row = r }
    end
    if #(put or {}) > 0 then
        lines[#lines + 1] = string.format("|cff33e64dInto the bank|r  |cff999999(%d)|r", #put)
        for _, r in ipairs(put) do add("in", r) end
    end
    if #(take or {}) > 0 then
        lines[#lines + 1] = string.format("|cff66ccffOut of the bank|r  |cff999999(%d)|r", #take)
        for _, r in ipairs(take) do add("out", r) end
    end
    return lines, ids, rows
end
-- Pure: the line above them. put: stacks going in; take: things coming out;
-- first: B.FirstMove's.
B.FIRST_WORDS = { put = "It puts away first.", take = "It takes out first: your bank is full.",
                  swap = "No room on either side: it swaps a thing for a thing." }
-- bags (26.52.119): how many go into its bag slots, which has its own button.
function B.SumNote(put, take, atBank, first, bags)
    put, take = put or 0, take or 0
    if put + take == 0 and (bags or 0) > 0 then
        return "Nothing else to move, but a bag you have is bigger than one in your bank." .. (atBank and "" or " At a bank, a click swaps it.")
    end
    if put + take == 0 then return "Nothing to move: what's in your bags you carry or need soon, and nothing in your bank is wanted out." end
    local what = string.format("%d stack(s) into your bank, %d thing(s) out", put, take)
    if not atBank then return "At a bank, Move all does all of this: " .. what .. ". Point at one to see why." end
    return "Move all does all of this: " .. what .. ". " .. (B.FIRST_WORDS[first or ""] or "") .. " Point at one to see why."
end

-- How many sell or keep choices (and buy-backs) you've made.
function B.ChoiceCount()
    local n = 0
    for _ in pairs(ns.db.sell and ns.db.sell.mine or {}) do n = n + 1 end
    for _ in pairs(ns.db.sell and ns.db.sell.never or {}) do n = n + 1 end
    return n
end
-- Reset all, on your choices: every sell or keep choice of yours is dropped,
-- and Flow decides what sells again. quiet: no chat line (the self-test).
function B:ResetSell(quiet)
    local n = ns.disposition.ResetChoices("Reset all in Seller overrides")
    takeOutReset()
    if not quiet then
        ns:Print(n > 0 and string.format("Flow Banker: %d sell or keep choice(s) of yours dropped. Flow decides what sells again.", n)
            or "Flow Banker: you had no sell or keep choices of your own.")
    end
    B:Fill()
    return n
end

-- Deposit all, Take all, Do both (0.35.448). "When we open the bank, it should
-- just say take all, deposit all, do both. And then it can just figure out
-- where the room is and start there ... it just pushes everything that it
-- needs to from one area to the other area and cycles the other ones through
-- too." The window had one button, which was Deposit or Take out by the view
-- you were on, and each needed room on the other side that the other would
-- have made.
-- Pure: which goes first. Putting things away frees your bags for what comes
-- out, so that's first, unless the bank is full and your bags have room.
--   bagsFree, bankFree: free slots (nil: not known); put, take: stacks to move
-- -> "put" | "take" | nil (nothing to move)
function B.FirstMove(bagsFree, bankFree, put, take)
    put, take = put or 0, take or 0
    if put <= 0 and take <= 0 then return nil end
    if take <= 0 then return "put" end
    if put <= 0 then return "take" end
    if bankFree ~= nil and bankFree <= 0 and (bagsFree or 0) > 0 then return "take" end
    -- (0.35.456: no room on either side: neither can start, so a thing is swapped for a thing.)
    if bankFree ~= nil and bankFree <= 0 and bagsFree ~= nil and bagsFree <= 0 then return "swap" end
    return "put"
end
-- No room in your bags or your bank: one thing to put away is picked up and
-- set down on one that's to come out, which changes their places. A pair every
-- B.STEP seconds, as many as there are pairs. -> pairs started
function B:Swap()
    local pick = (C_Container and C_Container.PickupContainerItem) or _G.PickupContainerItem
    if not bankOpen or not pick or InCombatLockdown() then return 0 end
    local put = B.PutSlots()
    local take = {}
    for _, s in ipairs(B.BankSlotsOut()) do if not s.split then take[#take + 1] = s end end   -- (whole stacks swap; part of one can't)
    local n = math.min(#put, #take)
    local cont = contNow()
    for i = 1, n do
        local a, b = put[i], take[i]
        B.moved[a[3]] = { dir = "in", cont = cont }
        if b[3] then B.moved[b[3]] = { dir = "out", cont = cont } end
        C_Timer.After((i - 1) * B.STEP, function()
            if not bankOpen or InCombatLockdown() or (CursorHasItem and CursorHasItem()) then return end
            pcall(pick, a[1], a[2])
            pcall(pick, b[1], b[2])
            -- (Never leave a thing on the pointer.)
            if CursorHasItem and CursorHasItem() and ClearCursor then pcall(ClearCursor) end
        end)
    end
    if n > 0 then
        ns:Print(string.format("Flow Banker: no room on either side, so swapping %d thing(s) with the bank.", n))
        ns:Log("bank", string.format("swapped %d pair(s): bags and bank both full", n))
    end
    return n
end
-- Free slots in your bank as Flow last saw it (nil: not seen), and when that was. ordinary = true (Flow Top Bar, as
-- ns.lootRoom.Free): only bags that take anything, so no herb bag in a bag slot and no reagent bank.
function B.BankFree(ordinary)
    local parts = ns.db.bank and ns.db.bank.parts
    if type(parts) ~= "table" or #parts == 0 then return nil end
    local free, only = 0, {}
    if ordinary then
        for _, b in ipairs(ns.db.bank.bags or {}) do only[b.bag] = (b.kind or 0) ~= 0 end
        if REAGENTBANK_CONTAINER then only[REAGENTBANK_CONTAINER] = true end
    end
    for _, p in ipairs(parts) do
        if not only[p.bag] then free = free + math.max(0, (p.slots or 0) - (p.used or 0)) end
    end
    return free, ns.db.bank.seenAt
end
-- How many stacks in your bank are to come out.
function B.TakeStacks() return B.TakePlan().n end
B.ROUNDS = 3   -- "Do both" goes round this often at most (one side's room is made by the other)
-- Do both: one way, then the other, and again while that made room for more.
-- Move all is over (0.35.489: "after a move items completes and all of the
-- deposits and withdrawals are done, it'd be nice to do a cleanup bank and
-- cleanup bags at the end"). The tidy-up used to run after the first half,
-- while the second half was still moving things by their slot. Now once, when
-- the last round is done. -> did it run
function B:BothDone()
    local n = B.bothMoved or 0
    B.bothMoved = 0
    return B:Cleanup(n)
end
-- Pure: another round? left: stacks still to move.
function B.AnotherRound(round, rounds, movedNow, left)
    return (round or 1) < (rounds or B.ROUNDS) and (movedNow or 0) > 0 and (left or 0) > 0
end
function B:Both(round)
    round = round or 1
    if round == 1 then B.bothMoved = 0 end
    if not bankOpen or InCombatLockdown() then return nil end
    local first = B.FirstNow(B.PutPlan(), B.TakePlan())
    if not first then
        if round == 1 then ns:Print("Flow Banker: nothing to put away or take out.") else self:BothDone() end
        return nil
    end
    if first == "swap" then
        local pairs_ = self:Swap() or 0
        C_Timer.After(pairs_ * B.STEP + 1.2, function()
            takeOutReset()
            if ns.disposition then ns.disposition:Invalidate() end
            B.WhenSure(function()
                if B.frame and B.frame:IsShown() then B:Fill() end
                B.bothMoved = (B.bothMoved or 0) + pairs_
                if bankOpen and not InCombatLockdown() and pairs_ > 0 and round < B.ROUNDS then self:Both(round + 1)
                else self:BothDone() end
            end)
        end)
        return first
    end
    local moved = (first == "put" and self:Deposit(true) or self:Withdraw(true)) or 0
    C_Timer.After(moved * B.STEP + 1.2, function() B.WhenSure(function()
        if not bankOpen or InCombatLockdown() then return end
        local second = (first == "put" and self:Withdraw(true) or self:Deposit(true)) or 0
        C_Timer.After(second * B.STEP + 1.2, function() B.WhenSure(function()
            B.bothMoved = (B.bothMoved or 0) + moved + second
            if bankOpen and B.AnotherRound(round, B.ROUNDS, moved + second, B.Stacks(B.List()) + B.TakeStacks()) then
                self:Both(round + 1)
            else
                self:BothDone()
            end
        end) end)
    end) end)
    return first
end

-- The button at the bottom right of Deposit and of Withdraw.
function B:GoClick()
    if B.view == "out" then return B:Withdraw() end
    return B:Deposit()
end

-- A click on a line of "Auction prices" or "Find": that item's price chart.
-- A click on a line of your choices: keep it instead; on one you chose to sell,
-- or a right-click: Flow's own choice again.
function B:RowClick(rb, button)
    if not (rb and rb.id) then return false end
    -- Summary: a line leads to the view where it can be changed.
    if B.view == "sum" and rb.row and rb.row.dir == "bag" then return ns.bankBags.Click(rb.row.row) end
    if B.view == "sum" then
        B:Show((rb.row and rb.row.dir) == "out" and "out" or "put")
        return true
    end
    if B.view == "choices" then
        local row = rb.row or {}
        local D = ns.disposition
        local reset = button == "RightButton"
        local want = B.NextSellChoice(row.kept, reset, row.destroy, row.mine, ns.hands.Shift(), row.notWorn, row.wear)
        -- (A thing no vendor buys can't be sold: back to Flow's own choice.)
        if want == "sell" and not row.listed and not ((row.sell or 0) > 0 or row.quality == 0) then want = nil end
        local changed = false
        local by = reset and "right-click in Seller overrides" or ns.hands.Shift() and "Shift-click in Seller overrides" or "a click in Seller overrides"
        if row.bought then changed = D.Forget(rb.id, by) end   -- (a buy-back is undone either way)
        changed = D.SetChoice(rb.id, want, by) or changed
        takeOutReset()
        B:Fill()
        return changed
    end
    if not ns.priceChart then return false end
    return ns.priceChart:Show(rb.id)
end
-- Pure: your choice after a click on one of those lines. mine: it's there by
-- your own choice. Left: keep it (a thing you chose to sell: undo that).
-- (0.35.662) destroy: it's marked to destroy; mine: by you; shift: Shift held. A click on a marked one
-- keeps it (Flow's mark) or takes your mark off; Shift-click on any other line marks it.
-- (26.52.76) notWorn: you chose to sell it, not wear it: a click wears it after all; wear: the other way round.
function B.NextSellChoice(kept, reset, destroy, mine, shift, notWorn, wear)
    if reset then return nil end
    if notWorn and mine and not shift then return "wear" end
    if wear and not shift then return "list" end
    if destroy then
        if mine then return nil end   -- (your own mark: off again; `mine and nil or` would always give "keep")
        return "keep"
    end
    if shift then return "destroy" end
    return kept and "sell" or "keep"
end
-- Pure: a line's tooltip.
function B.RowTip(view, row)
    -- Summary: where it goes, and why.
    if view == "sum" then
        local r = row and row.row or {}
        if row and row.dir == "bag" then return ns.bankBags.Tip(r, ns.bankBags.Why(r)) end
        if row and row.dir == "out" then
            return { "Comes out of your bank.", "Why: " .. (B.LEAVES[r.action or ""] or tostring(r.action or "Flow's choice")) .. ": " .. tostring(r.reason or "no reason given") .. ".",
                     "Click: Withdraw, where you can change it." }
        end
        local why = tostring(r.waitWhy or r.reason or "")
        return { "Goes into your bank.", "Why: " .. (why ~= "" and why or "Flow keeps it and nothing on your route uses it now") .. ".",
                 "Click: Deposit, where you can change it." }
    end
    if view ~= "choices" then return { "Click: its price over time (Flow Prices)" } end
    if row and row.destroy then
        return { row.mine and "Marked to destroy: by you." or "Marked to destroy: Flow's mark (nothing uses it, no vendor buys it).",
                 "Flow never destroys it. Its border turns yellow as your bags fill, red when they're full: then let it go.",
                 row.mine and "Click: take the mark off." or "Click: keep it after all." }
    end
    if row and row.wear then
        return { "Worn: your choice.", "Click: sell it at the auction house, don't wear it.", "Right-click: Flow's own choice." }
    end
    if row and row.mine and row.notWorn then
        return { "To the auction house, not worn: your choice.", "Click: wear it after all.", "Right-click: Flow's own choice." }
    end
    if row and row.kept then
        return { row.bought and "Kept: you bought it back once." or "Kept: your choice.", "Click: sell it after all.", "Right-click: Flow's own choice." }
    end
    if row and row.mine then
        return { "Sold: your choice.", "Click: keep it instead.", "Right-click: Flow's own choice." }
    end
    return { "Flow sells it.", "Click: keep it (it moves up to your choices).", "Shift-click: mark it to destroy when you need the room." }
end

function B:Scroll(delta)
    -- (The bank's grid moves a row of slots a notch; the lists three lines.)
    B.offset = math.max(0, (B.offset or 0) - (delta or 0) * (B.GRIDS[B.view] and 1 or 3))
    B:Fill()
end

-- Opens the window on a view ("put" when none is named).
function B:Show(view)
    B.frame = B.frame or build()
    local known = B.PAGES[view or ""]
    for _, v in ipairs(B.VIEWS) do if v.key == view then known = true end end
    B.view, B.offset = known and view or "sum", 0
    B.said = nil
    B.allRules, B.order = false, nil   -- (a view opens on its own list, sorted; Overrides is a click away)
    takeOutReset()   -- (0.35.465: a view opens on things as they are now, not as remembered a few seconds ago)
    B:Fill()
    B.frame:Show()
end
function B:Open() B:Show("put") end
-- Every sell or keep override of yours, also what you bought back and Flow no
-- longer sells, and what Flow sells from your bags (0.35.466: Flow Seller's button opens it).
function B:ShowOverrides() B:Show("choices") end
-- The tab on your bags: at a bank, what to put away; anywhere else, what's
-- in your bank. A second click closes it.
function B:Toggle()
    if B.frame and B.frame:IsShown() then B.frame:Hide() return end
    B:Show(bankOpen and "sum" or "bank")
end
function B._Frame() return B.frame end

ns:Register("gameButton", "bags", {
    order = 50,
    frames = { "ContainerFrameCombinedBags", "ContainerFrame1" },
    label = "Flow Banker",
    icon = "Interface\\Icons\\INV_Misc_Bag_10",
    tip = "What's in your bank (as Flow last saw it), what to put away at the next bank, and the auction prices Flow last saw.",
    isOpen = function() return B.frame and B.frame:IsShown() end,
    click = function() B:Toggle() end,
})

-- And on the bank's own window (0.35.270), beside the one on your bags.
ns:Register("gameButton", "bank", {
    order = 50,
    frames = { "BankFrame" },
    label = "Flow Banker",
    icon = "Interface\\Icons\\INV_Misc_Bag_10",
    tip = "What to put away here, what's in your bank, and the auction prices Flow last saw.",
    isOpen = function() return B.frame and B.frame:IsShown() end,
    click = function() B:Toggle() end,
})

-- (0.35.938) Once Flow has decided your bags and bank again, a few items each frame (D.WhenWarm,
-- Disposition.lua): opening the bank asked for both lists there and then, and they decided everything
-- in your bank in that one frame ("event BANKFRAME_OPENED: Banker.lua 50.6 ms" on 0.35.935). The window
-- comes up a few frames after the bank does. -> true when it looked straight away
function B.BankOpened()
    if ns.db.banker.off then return false end
    local function look()
        if not bankOpen or ns.db.banker.off then return end
        -- (Shown only when there's something to put away, or to take out and sell.)
        takeMemo.at = -100
        -- What your route's step or a quest needs out of the bank comes first:
        -- the window opens on it, Withdraw one click away (0.35.353).
        -- (0.35.456: on the Summary: both ways in one list, Do both one click away.)
        local take = B.TakeOut()
        if #take > 0 or #B.List() > 0 or #ns.bankBags.Swaps() > 0 then B:Show("sum") end
    end
    local D = ns.disposition
    if D and D.WhenWarm then return D.WhenWarm(look, true) end
    look()
    return true
end
ns:On("BANKFRAME_OPENED", function()
    bankOpen = true
    B.BankOpened()
    B.LookSoon()   -- (26.52.72: the route's bank step goes by what's in your bags now)
end)
-- (26.52.84) The window filled again once your things are decided, a few a frame: it was filled in the frame the
-- bank closed, and decided everything in your bags and bank there (120 ms). -> true when it was filled there and then
function B.FillSoon()
    return B.WhenSure(function() if B.frame and B.frame:IsShown() then B:Fill() end end)
end
ns:Register("nameDraw", "banker", function(ids)
    if not (B.frame and B.frame:IsShown()) then return end
    local asked = B.priceKept and B.priceKept.asked
    for id in pairs(asked and ids or {}) do asked[id] = nil end
    B.FillSoon()
end)
-- (26.53.74) fn() once your bags and bank are decided: at once when they are, else a few frames on, before what nobody
-- waits for. For whatever goes by both lists after something moved. -> true when it ran there and then
function B.WhenSure(fn)
    local D = ns.disposition
    if not (D and D.WhenWarm) then fn() return true end
    if D.WhenWarm(fn, true) then return true end
    D.Hurry()
    return false
end
ns:On("BANKFRAME_CLOSED", function()
    bankOpen = false
    -- (The list of what to put away closes with the bank; a look at what's in
    -- the bank or at prices stays.)
    if B.frame and B.frame:IsShown() then
        if B.view == "put" or B.view == "sum" or B.view == "out" then B.frame:Hide() else B.FillSoon() end   -- (your choices stay: they hold anywhere)
    end
    B.LookSoon()
end)
ns:OnLoad(function(saved) saved.banker = saved.banker or {} end)
-- (26.53.51) What a click on a line does goes by the page the window is on: a self-test starts on none, as a new session
-- does, and yours is back after it. (On Summary the test of a price line's click went to Deposit instead, 29 Dec.)
ns:Register("testAside", "Flow Banker's page", { of = function() return B end, none = { "view" } })

-------------------------------------------------------------------------------
-- Keeping in step with your bags and bank (0.35.465)
-------------------------------------------------------------------------------
-- "I'm sitting here doing the bandages with the bank open and Flow Banker,
-- and the values do not refresh ... me crafting bandages is changing my
-- inventory, and then my inventory was full, so I needed to move an item back
-- and it didn't update with that."
-- The window was filled when it opened, when you clicked in it and after
-- Flow's own moves: nothing told it that you had crafted, looted or moved a
-- thing by hand. Now any change to your bags, your bank or a profession's
-- skill is followed, B.SYNC_DELAY seconds later (the game sends a burst of
-- these for one move; one refresh answers them all):
--   * the bank is read again (a move inside a bank bag sends only the bags'
--     event, which the bank's reader didn't listen to);
--   * what Flow remembered for a few seconds is dropped (the take-out list,
--     where each quest stands, what's kept or sold);
--   * Flow Banker, Flow Crafting Plan and the marks on your bag and bank
--     slots are drawn again, if they're showing.
B.SYNC_DELAY = 0.4
B.SYNC_EVENTS = { "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED", "PLAYERREAGENTBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED",
                  "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }
-- Pure: is there anything showing that a change should redraw?
function B.SyncWanted(bankerShown, planShown, atBank)
    return (bankerShown or planShown or atBank) and true or false
end
B.syncs = 0
-- (26.53.74) What was forgotten here was decided again in the same frame, all of it, by the lists drawn next: up to 122
-- things (30 Dec). They're drawn once it's decided, and another change on the way is answered by the same drawing.
local drawing = false
local function drawAgain()
    drawing = false
    if ns.questBags and ns.questBags.Now then pcall(ns.questBags.Now, true) end
    if B.frame and B.frame:IsShown() then pcall(B.Fill, B) end
    local CP = ns.craftPlan
    if CP and CP._Frame and CP._Frame() and CP._Frame():IsShown() then pcall(CP.Fill, CP) end
end
function B.SyncNow()
    B.syncs = B.syncs + 1
    B.order = nil   -- (something moved: the grid sorts itself again)
    local SP = ns.skillPlan
    if bankOpen and SP and SP.ReadBank then pcall(SP.ReadBank) end
    takeOutReset()
    if ns.disposition and ns.disposition.Invalidate then pcall(ns.disposition.Invalidate, ns.disposition) end
    if not drawing then drawing = true; B.WhenSure(drawAgain) end
    if bankOpen then B.LookSoon() end   -- (26.52.72: put away: the step is done there and then)
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end
local syncTimer
function B.SyncSoon()
    local CP = ns.craftPlan
    local planShown = CP and CP._Frame and CP._Frame() and CP._Frame():IsShown()
    if not B.SyncWanted(B.frame and B.frame:IsShown(), planShown, bankOpen) then return false end
    if syncTimer then return true end   -- (one is on its way: it answers this change too)
    syncTimer = C_Timer.NewTimer(B.SYNC_DELAY, function()
        syncTimer = nil
        B.SyncNow()
    end)
    return true
end
for _, ev in ipairs(B.SYNC_EVENTS) do ns:On(ev, function() B.SyncSoon() end) end

-------------------------------------------------------------------------------
-- On the route: a bank step when one is on your way and it's worth it
-------------------------------------------------------------------------------
-- Pure: worth a step? stacks to put away; free: bag slots left (nil: unknown).
function B.WorthAStop(stacks, free, min)
    if (stacks or 0) >= (min or B.MIN_STACKS) then return true end
    return (stacks or 0) > 0 and free ~= nil and free <= 2
end

-- Pure: the step's words. bags (26.52.119): "swap a 12-slot bag in" (BB.StepWords), said with the rest, never a trip of its own.
function B.StepText(stacks, out, bags)
    if bags then return B.StepText(stacks, out) .. ", " .. bags end
    if (out or 0) <= 0 then return string.format("Bank: put %d stack(s) away", stacks or 0) end
    if (stacks or 0) <= 0 then return string.format("Bank: take %d thing(s) out to sell", out) end
    return string.format("Bank: put %d stack(s) away, take %d thing(s) out to sell", stacks, out)
end

-- Pure: why it's on the route, for its card (WhyHere.lua).
function B.Because(stacks, out, bags)
    local a = (stacks or 0) > 0 and string.format("your bags hold %d stack%s Flow keeps for later", stacks, stacks == 1 and "" or "s") or nil
    local b = (out or 0) > 0 and string.format("your bank holds %d thing%s to sell", out, out == 1 and "" or "s") or nil
    local s = a and b and (a .. ", and " .. b) or a or b or "you pass a bank"
    return s:sub(1, 1):upper() .. s:sub(2) .. "." .. (bags and " A bag you carry is bigger than one there." or "")
end

-- (0.35.796) What your bags say for the bank step: stacks to put away, slots
-- free, things to take out and sell. Asking every rule about every bag slot
-- was 40 ms in one frame, every time the route was gathered (every 30 s and
-- each quest event); now only after your bags, bank or skills changed
-- (B.SYNC_EVENTS), or B.BAG_LOOK_MAX seconds at most.
B.BAG_LOOK_MAX = 300
local bagLook = { at = -1000 }
-- Pure: look at the bags again? dirty: a change since the last look; calm:
-- standing, out of a fight (a change seen on the move waits till you stop:
-- the bank step is never urgent); since: seconds since the last look.
-- step (26.52.72): the last look puts a bank step on your route. Then a change is looked at on the move too:
-- "put 4 stacks away" was counted before you put them away, and stood until you happened to stand still as
-- the route was gathered, so it sent you back to a bank with nothing to do.
function B.BagLookDue(dirty, calm, since, max, step)
    if since >= (max or B.BAG_LOOK_MAX) then return true end
    return (dirty and (calm or step)) and true or false
end
local cache = { at = 0, goals = nil }
-- (0.35.930) The look itself in two later frames, never in the route's gathering: what Flow Banker
-- keeps (B.List) in one, what it takes out (B.TakeOut) in the next. Together they were up to 67 ms in
-- one frame ("gather: banker", x21 on 0.35.910), and the every-few-minutes look ran in a fight too.
-- Until it's done the bank step goes by the look before; then the route is gathered again.
-- Steps: a function of the next step (the tests run them in turn). -> true when a look began
B.LOOK_PERF = "Flow Banker: looking at your bags (a frame each part)"
B.lookCost = { cost = 0 }
function B.BagLookStart(after)
    if bagLook.busy then return false end
    bagLook.busy, bagLook.dirty = true, false   -- (a change while it looks marks it again)
    -- (Each part timed on the perf list's row of its own.)
    -- (26.53.66: each in a frame with room for it, Turns.lua.)
    -- (26.53.74: and each once all is decided: a bag change between the two had the second decide the whole bank.)
    after = after or function(fn)
        local part = ns.perf.Wrap(B.LOOK_PERF, fn)
        ns.turns.Next(function() B.WhenSure(part) end, B.lookCost)
    end
    after(function()
        local okS, stacks = pcall(function() return B.TripStacks(B.List()) end)
        local okF, free = pcall(function() return ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil end)
        free = okF and free or nil
        after(function()
            -- What to take out and sell counts towards a stop being worth it, as
            -- far as it fits (0.35.467) and, for the auction house, only at a
            -- bank that has one near.
            local okT, take = pcall(B.TakeOut)
            local was = B.LookSays(bagLook.stacks, bagLook.free, bagLook.take)
            bagLook.stacks, bagLook.free, bagLook.take = okS and stacks or bagLook.stacks or 0, free, okT and take or {}
            bagLook.at, bagLook.busy = GetTime(), false
            cache.at = -1000
            -- (0.35.936) Only when the look says something new: every look had the whole route gathered
            -- again (some 60 ms over its frames), and most looks find what the one before did.
            if B.LookSays(bagLook.stacks, bagLook.free, bagLook.take) ~= was and ns.nav and ns.nav.RequestCollect then
                pcall(ns.nav.RequestCollect, "Flow Banker looked at your bags")
            end
        end)
    end)
    return true
end
-- Pure: what a look found, in a word (the bank step is built from just these): "4 put away, 12 free,
-- 3 out, 1 of them for the auction house". nil stacks: no look yet.
function B.LookSays(stacks, free, take)
    if stacks == nil then return "no look yet" end
    local n = #(take or {})
    return string.format("%d put away, %s free, %d out, %d of them for the auction house", stacks, tostring(free), n, n - #B.NotForAuction(take))
end
-- (26.52.72) A look as soon as Flow has decided your bags and bank again: when the bank opens and closes, and
-- after each change while it's open. Opening it told Flow Banker the truth ("nothing to move") and the route nothing.
-- -> true when one is on its way
function B.LookSoon()
    if ns.db.banker.off then return false end
    if bagLook.waiting then return true end
    -- (0.35.936) Once Flow has decided your bags and bank again, a few items each frame
    -- (D.WhenWarm): the look's two parts decided all of them, up to 36 ms in a frame on 0.35.933.
    local D = ns.disposition
    if D and D.WhenWarm then
        bagLook.waiting = true
        D.WhenWarm(function()
            bagLook.waiting = false
            -- (A fight began meanwhile: marked changed, a later gathering asks again.)
            if ns.InFight and ns.InFight() then bagLook.dirty = true else B.BagLookStart() end
        end, true)
    else
        B.BagLookStart()
    end
    return true
end
function B.BagLook(now)
    local fight = ns.InFight and ns.InFight()
    local calm = not fight and (ns.going.Speed() or 0) == 0
    local step = B.WorthBank(bagLook.stacks, #(bagLook.take or {}), bagLook.free)
    if not fight and B.BagLookDue(bagLook.dirty, calm, now - bagLook.at, nil, step) then B.LookSoon() end
    return bagLook.stacks, bagLook.free, bagLook.take
end
for _, ev in ipairs(B.SYNC_EVENTS) do ns:On(ev, function() bagLook.dirty = true end) end
B._bagLook = bagLook   -- (tests)
ns:Register("navGoal", "banker", {
    collect = function()
        if ns.db.banker.off then return nil end
        local now = GetTime()
        if now - cache.at < 5 then return cache.goals end
        cache.at, cache.goals = now, nil
        local S = ns.services
        if not (S and S.All) or bankOpen then return nil end
        local stacks, free, take = B.BagLook(now)
        if stacks == nil then return nil end   -- (the first look is under way: the route asks again after it)
        take = B.Bought(take)
        local other = #B.NotForAuction(take)
        local forAuction = #take - other
        local room = B.Room(free)
        local function fits(n) return room and math.min(n, room) or n end
        local auctioneers = known("auction")
        local bankers, turns = B.Steady(known("bank", 12), auctioneers)
        if #bankers == 0 then return nil end
        local out, at = fits(other), bankers
        if not B.WorthBank(stacks, out, free) then
            -- Not worth it anywhere: is it at a bank with an auction house?
            local near = {}
            for _, b in ipairs(bankers) do
                if B.AuctionNear(b, auctioneers, bankers) then near[#near + 1] = b end
            end
            out, at = fits(other + forAuction), near
            if #near == 0 or not B.WorthBank(stacks, out, free) then return nil end
        end
        local points = {}
        for _, b in ipairs(at) do points[#points + 1] = { map = b.map, x = b.x, y = b.y, npc = b.name } end
        B.stepTurns = turns
        local okB, bags = pcall(function() return ns.bankBags.StepWords(ns.bankBags.Swaps()) end)
        bags = okB and bags or nil
        cache.goals = { {
            key = "bank", kind = "merchant", optional = true, weight = 1, points = points,
            errand = true, pressing = free ~= nil and free <= 2 or nil,   -- (26.53.194: never in front of what you came for, Nav/Errands.lua)
            title = "Flow Banker", text = B.StepText(stacks, out, bags), because = B.Because(stacks, out, bags),
            details = { "Things Flow keeps for later that nothing on your route uses now. At the banker, Flow Banker lists them: one click puts them in.",
                        out > 0 and "And things in your bank Flow would sell now (a material your skill has moved past): Withdraw takes them out, and the Flow Seller sells them at the next vendor." or nil,
                        "Only on the route while a bank is close to the way you're going." },
        } }
        return cache.goals
    end,
})
ns:Register("routeKind", "banker", { order = 62, default = true,
    label = "The bank (when you pass one with things to put away)", short = "bank",
    tip = "A step at a banker that's close to your way, when your bags hold a few stacks Flow keeps for later and nothing on your route needs now.",
    match = function(g) return g.provider == "banker" end })

-- /flow banker: the list (on|off: the window and the step).
function B.Lines()
    local list = B.List()
    local out = { string.format("Flow Banker: %d stack(s) to put away%s", B.Stacks(list), ns.db.banker.off and " (off)" or "") }
    -- The bank as the game reports it, container by container (which hold things).
    local parts = {}
    for _, part in ipairs((ns.db.bank and ns.db.bank.parts) or {}) do
        parts[#parts + 1] = string.format("%s: %d of %d", tostring(part.bag), part.used or 0, part.slots or 0)
    end
    if #parts > 0 then out[#out + 1] = "  bank containers (used of slots): " .. table.concat(parts, ", ") end
    for _, r in ipairs(list) do
        out[#out + 1] = string.format("%d x %s [%s] in %d slot(s): %s", r.count or 1, tostring(r.name), tostring(r.id), r.stacks or 1, tostring(r.reason))
    end
    local okT, take = pcall(B.TakeOut, true)
    out[#out + 1] = string.format("  in your bank, to take out and sell: %s", okT and tostring(#take) or ("failed: " .. tostring(take)))
    for _, r in ipairs(okT and take or {}) do
        out[#out + 1] = string.format("  %d x %s [%s]: %s (%s)", r.count or 1, tostring(r.name), tostring(r.id), tostring(r.action), tostring(r.reason))
    end
    local never = {}
    for id in pairs((ns.db.sell and ns.db.sell.never) or {}) do never[#never + 1] = tostring(id) end
    table.sort(never)
    local okP, put = pcall(B.List)
    local thrash = B.Thrash(okT and take or {}, okP and put or {})
    local parked, moved = {}, {}
    for id, pk in pairs(ns.db.banker.parked or {}) do parked[#parked + 1] = string.format("%s (%s, continent %s)", tostring(id), tostring(pk.title), tostring(pk.cont)) end
    for id, m in pairs(B.moved) do moved[#moved + 1] = tostring(id) .. " " .. tostring(m.dir) end
    table.sort(parked); table.sort(moved)
    out[#out + 1] = "  parked for a quest across the sea: " .. (#parked > 0 and table.concat(parked, ", ") or "none")
    out[#out + 1] = "  moved by Flow this session: " .. (#moved > 0 and table.concat(moved, ", ") or "none")
    out[#out + 1] = "  taken out and put back (must be none): " .. (#thrash > 0 and table.concat(thrash, ", ") or "none")
    local okC, conflicts = pcall(B.ConflictsNow)
    out[#out + 1] = "  a step takes out what's parked for a quest across the sea (must be none): "
        .. ((okC and #conflicts > 0) and table.concat(conflicts, "; ") or "none")
    out[#out + 1] = "  bought back once, never sold (Alt-click one on Deposit to undo): " .. (#never > 0 and table.concat(never, ", ") or "none")
    local mine = {}
    for id, what in pairs((ns.db.sell and ns.db.sell.mine) or {}) do mine[#mine + 1] = tostring(id) .. " " .. tostring(what) end
    table.sort(mine)
    out[#out + 1] = "  your own sell or keep choices: " .. (#mine > 0 and table.concat(mine, ", ") or "none")
    return out
end
ns.commands.banker = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        ns.db.banker.off = (arg == "off") or nil
        ns:Print("Flow Banker " .. arg)
        return
    end
    if arg == "show" then B:Open() return end
    if arg == "sell" then B:ShowOverrides() return end
    local page = ({ bank = "bank", prices = "prices", deposit = "put", withdraw = "out" })[arg]
    if page then B:Show(page) return end
    for i, l in ipairs(B.Lines()) do if i == 1 then ns:Print(l) else print("  " .. l) end end
    print("  /flow banker show (the window)   /flow banker bank (what's in your bank)   /flow banker deposit | withdraw | prices   /flow banker sell (what you chose to sell or keep)   /flow banker on|off")
end
ns:Register("help", "banker", { order = 58, title = "Flow Banker", lines = {
    "At a bank, Flow Banker lists what you won't need soon (materials kept for later that no step on your route uses) and deposits it at a click.",
    "Deposit is your bags, Withdraw is your bank. Each button moves the green ones and nothing else; click a thing to switch it, right-click for Flow's choice. It's one choice for both, so what you take out isn't put back.",
    "Summary lists what moves both ways, with a button for each way and one for all of it.",
    "Away from a bank, Bank shows what was there when you last opened it, and Prices what Flow last saw at the auction house. The Flow Banker tab on your bags opens it.",
    "To sell a thing or never sell it: Shift-click it on Deposit to sell it, click it in the Flow Seller to keep it. Every such choice is in Seller overrides (Flow menu, Windows): click a line to flip it, right-click for Flow's choice.",
    "/flow banker: the list. /flow banker show | deposit | withdraw | bank | prices | sell. /flow banker on|off.",
} })

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua). (0.35.600: no Setup: it opens Flow Settings too.)
ns:Register("menuWindow", "banker", { label = "Banker", title = "Flow Banker", order = 50,
    tip = ns.menu.WINDOW_TIPS.Banker, open = function() B:Toggle() end })
-- (0.35.759) Your sell and keep choices, from anywhere (the Flow Seller's bag tab is gone).
ns:Register("menuWindow", "selleroverrides", { label = "Seller overrides", order = 55,
    tip = ns.menu.WINDOW_TIPS.SellerOverrides, open = function() B:ShowOverrides() end })
