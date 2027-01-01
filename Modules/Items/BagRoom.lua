-------------------------------------------------------------------------------
-- Flow - Items/BagRoom.lua
-- Room in your bags before you need it (0.35.639).
--
-- "I had a bunch of clams in my bag. It should have told me to open those,
-- because then getting the clam meat out would open up a lot of spaces ...
-- and it really sucks if you do that after you don't have any [room] ...
-- food and a drink ... too low level for my character ... these waylaid
-- crates ... fish scales ... feathers ... these things can probably just be
-- safely destroyed for running out of bag room for gear."
--
--   * Things to open (clams, crates, boxes: the game says they hold loot, or
--     their words say "Right Click to Open"): your Flow key opens them when
--     it has nothing else to press, one a press, while there's a slot free
--     for what comes out; Flow Improvements lists them. Early, while there's
--     room: a dozen clams are a dozen slots, their meat is one stack.
--     (26.52.79) Not a locked one, and not one a press did nothing to:
--     LockedBox.lua.
--   * Bags nearly full (BR.TIGHT free or fewer): the stacks that cost least to
--     throw away, of what Flow would part with anyway (to sell or for the
--     auction house: outgrown food and drink, other classes' reagents, junk),
--     cheapest first. (26.53.82) "It's like every item that's under 10 silver.
--     But then ... sometimes they stack in lots of 20, and so it's like 2
--     gold." So by the whole stack in its slot, BR.MAX_WORTH at most. One list
--     (BR.list) for all that says so: an amber x in the bags, its tooltip, the
--     line in Flow Improvements and /flow bagroom.
--     Flow never destroys anything by itself here.
-- /flow bagroom: what Flow sees.
-------------------------------------------------------------------------------

local _, ns = ...
local BR = {}
ns.bagRoom = BR

BR.TIGHT = 4          -- free slots or fewer: name what to drop
BR.SHOW = 3           -- stacks named
BR.MAX_WORTH = 1000   -- copper (10 silver) a stack: worth more is never offered to drop
BR.WAIT = 0.5         -- seconds from the end of a fight, or a change of one verdict, to the list
BR.MS = 2             -- ms a frame at most
BR.PERF = "bags: what costs least to drop"

function BR.On() return not (ns.db and ns.db.sell and ns.db.sell.openOnKey == false) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: is a bag slot something to open? info: the game's slot info ({ hasLoot, isLocked });
-- lines: its tooltip lines ({ left }; nil: not read); word: the game's "Locked".
-- (26.52.79: isLocked is the SLOT being busy, its item on the move; the lock on a box is in its words. An
-- Iron Lockbox says it holds loot like a clam, so the key was set to open it.)
function BR.Openable(info, lines, word)
    if ns.lockedBox and ns.lockedBox.Lock(lines, word) then return false end
    if type(info) == "table" then
        if info.isLocked then return false end
        if info.hasLoot == true then return true end
    end
    for _, l in ipairs(lines or {}) do
        local text = type(l.left) == "string" and l.left or ""
        for _, w in ipairs(ns.disposition and ns.disposition.OPEN_WORDS or { "Right Click to Open" }) do
            if text:find(w, 1, true) then return true end
        end
    end
    return false
end

-- Pure: the openable things, one row per kind, most first. slots: { { id, name, count, open } }
-- -> { { id, name, count } }
function BR.Opens(slots)
    local by, out = {}, {}
    for _, s in ipairs(slots or {}) do
        if s.open and s.id then
            local e = by[s.id]
            if not e then e = { id = s.id, name = s.name, count = 0 }; by[s.id] = e; out[#out + 1] = e end
            e.count = e.count + (s.count or 1)
        end
    end
    table.sort(out, function(a, b) if a.count ~= b.count then return a.count > b.count end return a.id < b.id end)
    return out
end

-- Pure: why a stack is never one to drop, or nil. it: BR.LeastWorth's; kept: { [id] = true } (yours to keep, or bought back)
function BR.Stays(it, kept)
    if not it.id then return "not known" end
    if it.destroy then return nil end   -- (it has the red X already, by your choice or as nothing uses it)
    if it.action ~= "sell" and it.action ~= "ah" then return "Flow keeps it" end
    if it.listed then return "yours to sell at the auction house" end   -- (26.52.76)
    if it.quest then return "a quest item" end
    if kept and kept[it.id] then return "you keep it" end
    if it.set then return "in a gear set" end
    if it.upgrade then return "an upgrade" end
    if it.spare then return "part of the stack is kept" end
    return nil
end
-- Pure: the stacks that cost least to throw away, of what Flow would part with anyway. items: { { id, name, count, action,
-- destroy (the red X), worth (copper, the whole stack; nil: not known, so not cheap either), bag, slot, listed, quest, set,
-- upgrade, spare } }; n: how many (nil: all); max: copper. -> what has the red X, then the cheapest first
function BR.LeastWorth(items, kept, n, max)
    local out = {}
    for _, it in ipairs(items or {}) do
        if not BR.Stays(it, kept) and (it.destroy or (it.worth or 0) > 0 and it.worth <= (max or BR.MAX_WORTH)) then out[#out + 1] = it end
    end
    table.sort(out, function(a, b)
        if (a.destroy or false) ~= (b.destroy or false) then return a.destroy or false end
        if (a.worth or 0) ~= (b.worth or 0) then return (a.worth or 0) < (b.worth or 0) end
        if a.id ~= b.id then return a.id < b.id end
        if (a.bag or 0) ~= (b.bag or 0) then return (a.bag or 0) < (b.bag or 0) end
        return (a.slot or 0) < (b.slot or 0)
    end)
    for i = #out, (n or #out) + 1, -1 do out[i] = nil end
    return out
end

-- What a stack brings at the better of the two: a vendor, or the auction house after its cut. r: as D.Inventory's rows, for
-- one slot, with class (the item's); o: { cut, copper, row (P.RowOf), gaveUp (P.GaveUp) }. -> copper, or nil: not known
--   * marked for the auction house: what Flow Auctions would ask for it, or what it usually goes for where that's lower
--     (BagWorth.lua's one answer). The cheapest listing alone was too high by the cut, and by all of it where one
--     hopeful seller asks a gold for a bone.
--   * for a vendor: a vendor's price, or the listing's where that's more. Not for a grey thing or one that kept coming back
--     unsold (nobody buys those there), nor a soulbound one.
--   * a green or better that may still trade, or a recipe, with no price seen: not known, whatever a vendor pays.
function BR.Worth(r, o)
    local P = ns.posting
    if r.action == "ah" then
        local v, ah = ns.bagWorth.Brings(r, o.cut, o.copper, o.row)
        return v and v > 0 and (ah or P.CantList(r, o.copper)) and v or nil
    end
    local vendor = math.max(0, tonumber(r.sell) or 0) * (r.count or 1)
    local sure = vendor > 0 and vendor or nil
    if r.bound or r.quality == 0 then return sure end
    if not tonumber(r.ah) then
        if (r.quality or 1) >= 2 or r.class == 9 then return nil end
        return sure
    end
    local each = P.BasisOf(r.ah, r.check) or r.ah
    local ah = math.min(each, P.UsualOf(r, o.cut) or each) * (1 - o.cut) * (r.count or 1)
    if ah > vendor and not (o.gaveUp or P.GaveUp)(r.id) then return ah end
    return sure
end

-- Pure: the words on a marked thing's tooltip. e: its entry in the list.
function BR.TipText(e, money)
    return string.format("Worth %s%s: %s if you need the room", (money or ns.Money)(e.worth), (e.count or 1) > 1 and " in all" or "",
        e.first and "drop this first" or "it can go")
end
-- Pure: the line in Flow Improvements, or nil. list: BR.LeastWorth's; free: slots
function BR.Line(list, free, money)
    if #list == 0 then return nil end
    local names = {}
    for i = 1, math.min(BR.SHOW, #list) do
        local it = list[i]
        names[i] = string.format("%s%s (%s)", (it.count or 1) > 1 and (it.count .. " x ") or "", it.name, (it.worth or 0) > 0 and (money or ns.Money)(it.worth) or "worth nothing")
    end
    return string.format("Bags nearly full (%d free): worth least, to drop when something better needs the room: %s", free, table.concat(names, ", "))
end

-------------------------------------------------------------------------------
-- Reading your bags
-------------------------------------------------------------------------------
local openCache = {}   -- [itemID] = true/false, from the tooltip when the game says nothing about loot
ns:Register("tipReadAgain", "bagRoom", function(id) if id then openCache[id] = nil end end)
local function slotInfo(bag, slot)
    local get = C_Container and C_Container.GetContainerItemInfo
    if not get then return nil end
    local ok, info = pcall(get, bag, slot)
    return ok and type(info) == "table" and info or nil
end

-- Every bag slot: { id, name, count, open, locked (LockedBox.lua's lock), link, bag, slot }
function BR.Slots()
    local out = {}
    local D, G, LB = ns.disposition, ns.gear, ns.lockedBox
    if not (D and D.EachBagItem) then return out end
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        local info = slotInfo(bag, slot)
        local open, locked
        if info and info.hasLoot ~= nil then
            -- (The slot's own words, read each time: once a rogue has opened its lock they change, its number doesn't.)
            local lines = info.hasLoot == true and LB and LB.Lines(bag, slot, link) or nil
            open = BR.Openable(info, lines, LOCKED)
            locked = lines and LB.Lock(lines, LOCKED) or nil
        elseif id then
            if openCache[id] == nil then
                local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines("item:" .. id) end)
                openCache[id] = BR.Openable(nil, ok and lines or nil, LOCKED)
            end
            open = openCache[id] and not (info and info.isLocked)
        end
        if id and LB and LB.dud[id] then open = false end   -- (a press on it did nothing)
        out[#out + 1] = { id = id, name = link:match("%[(.-)%]") or "?", count = info and info.stackCount or 1, open = open, locked = locked,
                          link = link, bag = bag, slot = slot }
    end)
    return out
end

local function free() return ns.export and ns.export.BagsFree and ns.export.BagsFree() or nil end

-- How many lie in a bag slot, or nil when the game won't say: then it's no known worth either.
function BR.CountAt(bag, slot)
    local info = slotInfo(bag, slot)
    return info and tonumber(ns.api.Safe(info.stackCount)) or nil
end

-- One bag slot by its verdict: an item for BR.LeastWorth, or nil (it stays). o: BR.Worth's
function BR.Read(bag, slot, link, v, o)
    local D, i = ns.disposition, v.item
    if not (i and i.id) or not (v.destroy or v.action == "sell" or v.action == "ah") then return nil end
    local P, G = ns.posting, ns.gear
    local count = BR.CountAt(bag, slot)
    local sell = D.VendorPays(i.id, i.sellPrice) or 0
    local yours = v.action == "ah" and P.Yours(i.id) or nil
    local it = { bag = bag, slot = slot, id = i.id, name = i.name or link:match("%[(.-)%]") or "?", count = count, action = v.action, destroy = v.destroy or nil,
                 -- (Yours to sell there: chosen, picked, priced by you, bought to resell, an experiment's.)
                 listed = v.listed or v.resale or v.rule == "experiment" or (yours and yours.each) and true or nil,
                 quest = i.classID == 12 or nil, spare = v.spare }
    if i.gear then
        it.set = G and G.sets and #G.sets:RolesContaining(link) > 0 or nil
        for _, d in pairs(i.bound and i.gear.canUse and i.gear.diffs or {}) do
            if type(d) == "number" and d >= ns.UPGRADE_STEP then it.upgrade = true end
        end
    end
    if BR.Stays(it, o.kept) then return nil end
    if not count then return v.destroy and it or nil end
    if sell * count <= BR.MAX_WORTH then   -- (a vendor's price alone is over it: nothing more to ask)
        local r = { id = i.id, name = i.name, link = link, count = count, action = v.action, rule = v.rule, reason = v.reason, check = v.check,
                    elsewhere = v.elsewhere, bound = i.bound, quality = i.quality, class = i.classID, kind = D.KindOf(link), sell = sell }
        r.ah, r.ahAt = D:AuctionQuote(link)
        it.worth = BR.Worth(r, o)
    else it.worth = sell * count end
    return it
end

-- The list, by the verdicts kept: nothing is decided for it. breathe: called between slots by who builds it over frames.
-- -> BR.LeastWorth's list, and how many slots have no verdict yet
function BR.Judge(breathe)
    local D, P, LR = ns.disposition, ns.posting, ns.lootRoom
    local o = { cut = P.Cut(), copper = P.AllowCopper(), kept = LR.Kept() }
    local items, unsure = {}, 0
    D:EachBagItem(function(bag, slot, link)
        if breathe then breathe() end
        local v = D:Cached(bag, slot, link)
        if not v then unsure = unsure + 1 return end
        local it = BR.Read(bag, slot, link, v, o)
        -- (Out of a herb bag it would make room for herbs only.)
        if it and not select(2, LR.FreeIn(bag)) then items[#items + 1] = it end
    end)
    local list = BR.LeastWorth(items, o.kept)
    if list[1] and not list[1].destroy then list[1].first = true end   -- (one obvious answer; with a red X in the bags, that's it)
    return list, unsure
end

-------------------------------------------------------------------------------
-- Following your bags (26.53.82): once all verdicts are in after a change, and only with BR.TIGHT free slots or fewer.
-- No ticker, nothing while there's room, never in a fight (after it instead).
-------------------------------------------------------------------------------
BR.list, BR.marks = {}, {}   -- the stacks in order; the same by "bag:slot"
local job, owed, waiting = nil, false, false
ns:Register("testAside", "bags to drop", { of = function() return BR end, empty = { "list", "marks" } })

local function sameList(a, b)
    if #a ~= #b then return false end
    for i, x in ipairs(a) do
        local y = b[i]
        if x.bag ~= y.bag or x.slot ~= y.slot or x.id ~= y.id or x.count ~= y.count or x.worth ~= y.worth then return false end
    end
    return true
end
-- The list is this from now on. -> whether it changed (the marks on open bags follow)
function BR.Take(list)
    if sameList(BR.list, list) then return false end
    BR.list, BR.marks = list, {}
    for _, it in ipairs(list) do BR.marks[it.bag .. ":" .. it.slot] = it end
    if ns.bagIcons then ns.bagIcons.SlotsAgain() end
    return true
end
-- Looks whether there's anything to say, and works it out. later: for the tests.
-- -> "room", "fight", "wait" (verdicts still to come: it's called again after them) or the job
function BR.Weigh(later)
    if job and not job.over then job.Stop() end
    job, owed = nil, false
    local f = free()
    if not f or f > BR.TIGHT then BR.Take({}) return "room" end
    if ns.InFight() then owed = true return "fight" end
    if not ns.disposition.Warmed() then return "wait" end
    job = ns.perf.Spread(BR.PERF, BR.Judge, function(ok, list)
        if ok then BR.Take(list) else ns:Log("bags", "what to drop: " .. tostring(list)) end
    end, later)
    job.ms = BR.MS
    return job
end
local function testing() return ns.tests and ns.tests.running end
-- One verdict changed, or a fight ended: several within BR.WAIT seconds are one look.
function BR.Soon()
    if waiting or testing() then return end
    waiting = true
    ns.perf.After(BR.WAIT, function() waiting = false; BR.Weigh() end)
end
ns.disposition.Follow(function() if not testing() then BR.Weigh() end end)
ns:On("PLAYER_REGEN_DISABLED", function() if job and not job.over then job.Stop(); owed = true end end)
ns:On("PLAYER_REGEN_ENABLED", function() if owed then BR.Soon() end end)

-- What the list says of the stack in a bag slot, or nil. (It may have moved since: the same thing and as many of it, and the
-- bags still nearly full. What has the red X isn't marked a second time.)
function BR.MarkAt(bag, slot, id)
    local it = bag and slot and BR.marks[bag .. ":" .. slot]
    if not it or it.destroy or it.id ~= id or it.count ~= BR.CountAt(bag, slot) then return nil end
    local f = ns.bagBorder.FreeNow()
    return f and f <= BR.TIGHT and it or nil
end

-- The mark: an amber x, small, of the same letters as the red X that says "destroy it". The one to drop first is a big X in an
-- amber box. Told apart from the red one by more than colour: that one is a big X alone, in the corner itself.
BR.COLOR = { 1, 0.72, 0.1 }
-- Pure: where it sits. letters: the auction house's mark is the letters AH (wider). BoE letters come from the right: under the coin.
function BR.MarkSpot(v, letters)
    if v.boe then return -1, -11 end
    return v.action == "ah" and letters and 19 or 13, 3
end
ns:Register("bagMark", "drop", { group = "drop", order = 10,
    build = function(m)
        local f = CreateFrame("Frame", nil, m)
        f:SetSize(12, 13)
        f:SetFrameLevel(m:GetFrameLevel() + 2)
        f.edge, f.back = f:CreateTexture(nil, "ARTWORK", nil, 1), f:CreateTexture(nil, "ARTWORK", nil, 2)
        f.edge:SetAllPoints()
        f.back:SetPoint("TOPLEFT", 1, -1); f.back:SetPoint("BOTTOMRIGHT", -1, 1)
        local c = BR.COLOR
        f.edge:SetColorTexture(c[1], c[2], c[3], 1)
        f.back:SetColorTexture(0, 0, 0, 0.9)
        f.text = f:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        f.text:SetPoint("CENTER")
        f.text:SetTextColor(c[1], c[2], c[3])
        return f
    end,
    wants = function(ctx)
        if not ctx.slot or ctx.v.destroy or ctx.focus or (ctx.v.action ~= "sell" and ctx.v.action ~= "ah") then return false end
        ctx.drop = BR.MarkAt(ctx.bag, ctx.slot, ctx.id)
        return ctx.drop ~= nil
    end,
    paint = function(f, ctx)
        local first = ctx.drop.first == true
        f.edge:SetShown(first)
        f.back:SetShown(first)
        f.text:SetText(first and "X" or "x")
        local x, y = BR.MarkSpot(ctx.v, ns.bagIcons.ahPicture ~= true)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", f:GetParent(), "TOPLEFT", x, y)
    end })

-- Its line on the tooltip: of the stack under the mouse, not of another stack of the same thing.
function BR.Tip(tooltip, _, id)
    if not (ns.db.bags and ns.db.bags.enabled) or not next(BR.marks) then return end
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    local m = type(owner) == "table" and ns.MayRead(owner) and owner.flowMarks or nil
    local it = m and BR.MarkAt(m.bag, m.slot, id)
    if it and m.marks.drop and m.marks.drop:IsShown() then tooltip:AddLine(BR.TipText(it), BR.COLOR[1], BR.COLOR[2], BR.COLOR[3], true) end
end
ns:Register("itemTipPart", "dropFirst", { order = 11, quiet = true, write = BR.Tip })

-------------------------------------------------------------------------------
-- The Flow key opens them
-------------------------------------------------------------------------------
-- (26.53.89: kept until something in your bags moves, BR.KEEP s at most: a thing whose words the game hadn't yet. It was
-- read again every 2 s with nothing changed, up to 9 ms a time.)
BR.KEEP = 15
local cache, cacheAt = nil, -1000
function BR.OpensNow()
    if cache and GetTime() - cacheAt < BR.KEEP then return cache end
    cache, cacheAt = BR.Opens(BR.Slots()), GetTime()
    return cache
end
function BR.Forget() cacheAt = -1000 end
for _, ev in ipairs({ "BAG_UPDATE_DELAYED", "LOOT_CLOSED", "ITEM_LOCK_CHANGED" }) do ns:On(ev, BR.Forget) end

ns:Register("action", "bag:open", { order = 2.5, get = function(ctx)
    if not BR.On() or ctx.fishing or UnitIsDeadOrGhost("player") then return nil end
    local f = free()
    if f and f < 1 then return nil end   -- (no room for what comes out: Flow Improvements says so)
    local first = BR.OpensNow()[1]
    if not first then return nil end
    local icon = ns.api and ns.api.ItemIcon and ns.api.ItemIcon(first.id)
    return { type = "item", item = "item:" .. first.id, icon = icon,
             before = function() if ns.lockedBox then ns.lockedBox.Pressed(first.id, first.name) end end,
             label = string.format("Open %s%s", first.name, first.count > 1 and (" (" .. first.count .. ")") or "") }
end })

-------------------------------------------------------------------------------
-- Flow Improvements
-------------------------------------------------------------------------------
ns:Register("advisor", "bagRoom", {
    check = function()
        local out = {}
        local f = free()
        local opens = BR.OpensNow()
        if #opens > 0 then
            local names = {}
            for _, o in ipairs(opens) do names[#names + 1] = string.format("%d x %s", o.count, o.name) end
            out[#out + 1] = { importance = (f and f <= BR.TIGHT) and 80 or 60,
                text = string.format("Open %s while there's room for what's inside%s", table.concat(names, ", "),
                    (f and f < 1) and ": free a slot first" or " (your Flow key opens them)"),
                improves = { "Bags" } }
        end
        -- (26.52.79) A locked box: what it needs, once and low; yours to open: a little higher.
        local D, said = ns.disposition, {}
        for _, s in ipairs(BR.Slots()) do
            if s.locked and s.id and not said[s.id] and D and D.Decide then
                said[s.id] = true
                local okV, v = pcall(D.Decide, D, s.bag, s.slot, s.link)
                if okV and type(v) == "table" and v.rule == "lockedBox" and v.action == "keep" then
                    out[#out + 1] = { importance = v.mine and 50 or 15, text = s.name .. " is " .. v.reason, improves = { "Bags" },
                        hideAs = "locked box " .. s.id }
                end
            end
        end
        local line = f and f <= BR.TIGHT and BR.Line(BR.list, f, ns.auction and ns.auction.Money or nil)
        if line then out[#out + 1] = { importance = 75, text = line, improves = { "Bags" } } end
        return out
    end,
})

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "bags", window = "buttons", part = "keys", label = "The Flow key opens clams, crates and boxes in your bags",
        tip = "Out of a fight with nothing else to press, your Flow key opens what you carry that holds loot, one a press, "
            .. "while a slot is free for what comes out. Early is better: a dozen clams take a dozen slots, their meat one stack.",
        get = BR.On, set = function(on) ns.db.sell = ns.db.sell or {}; if on then ns.db.sell.openOnKey = nil else ns.db.sell.openOnKey = false end end }
end

function BR.Lines()
    local out = { string.format("Flow: bag room: %s free; the key opens things: %s", tostring(free()), tostring(BR.On())) }
    local opens = BR.Opens(BR.Slots())
    local parts = {}
    for _, o in ipairs(opens) do parts[#parts + 1] = string.format("%d x %s [%d]", o.count, o.name, o.id) end
    out[#out + 1] = "  to open: " .. (#parts > 0 and table.concat(parts, ", ") or "nothing")
    parts = {}
    for _, s in ipairs(BR.Slots()) do
        if s.locked then
            parts[#parts + 1] = string.format("%s [%s]: \"%s\" -> %s", s.name, tostring(s.id), tostring(s.locked.text), (ns.lockedBox.Say(s.locked)))
        end
    end
    for id in pairs(ns.lockedBox and ns.lockedBox.dud or {}) do parts[#parts + 1] = "a press did nothing on [" .. id .. "]" end
    out[#out + 1] = string.format("  locked (the game's word \"%s\"): %s", tostring(LOCKED), #parts > 0 and table.concat(parts, "; ") or "nothing")
    -- (As it would be with BR.TIGHT free or fewer, whatever room there is now: what gets the x, and what each is worth.)
    local list, unsure = BR.Judge()
    parts = {}
    for _, it in ipairs(list) do
        parts[#parts + 1] = string.format("%s x%s (%s, %s)", it.name, tostring(it.count or "?"), it.worth and (math.floor(it.worth + 0.5) .. "c") or "?",
            it.destroy and "red X" or tostring(it.action))
    end
    out[#out + 1] = string.format("  to drop first with %d free or fewer (%s a stack at most): %s%s; marked now: %d", BR.TIGHT, ns.Money(BR.MAX_WORTH),
        #parts > 0 and table.concat(parts, ", ") or "nothing", unsure > 0 and string.format(" (%d slots with no verdict yet)", unsure) or "", #BR.list)
    return out
end
ns.commands.bagroom = function()
    for i, l in ipairs(BR.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
