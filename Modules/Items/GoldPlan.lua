-------------------------------------------------------------------------------
-- Flow - Items/GoldPlan.lua
-- Flow Auctions' Gold view: a plan for gold, and what makes you the most an hour (26.53.53).
--
-- "I just need to be able to see this. I was hoping to be able to see it while I'm out, so I know what I can work on, see
-- a plan for this thing." The comparison (GoldHour.lua) stood at the top of the Market view, seen only at an auction
-- house. It has a view of its own now, which opens anywhere: /flow gold, the Flow menu (Gold), "Learn riding"'s
-- right-click and its row in Flow Improvements.
--
-- Its top is a plan, in order: what you're saving for (when there's something), sold auctions waiting in your mail, what to
-- list and what that should bring, your auctions still up, then the best farm you can do alone, where it is, how sure that
-- is and how long the rest would take there. Then GoldHour.lua's three lists, then mobs worth a try (MobDrops.lua).
-- A click on a farm, a mob or a herb sets your waypoint there, as every "point the arrow here".
--
-- What you save for is a registry, so another thing can join riding (Mounts.lua):
--   ns:Register("goldGoal", key, { order = 10, check = function() return { what = "Learn riding", need = copper,
--       level = 40, from = "whose price it is, a sentence" } or nil end })
--
-- Light: your bags are gone through some rows a frame (P.Spread), the lists a few milliseconds a frame (G.Start), both only
-- while the view is open. Nothing runs while it's closed.
-------------------------------------------------------------------------------
local _, ns = ...
local A = ns.api
local GP = {}
ns.goldPlan = GP

GP.STALE = 3600        -- a mailbox opened this long after the auctions were read has had their gold in it
GP.SETTLE = 0.5        -- seconds after your bags change before they're gone through again
GP.ROWS = 8            -- lines the plan has room for
GP.TRIES = 4           -- mobs worth a try shown

-------------------------------------------------------------------------------
-- Pure: what the plan is made of
-------------------------------------------------------------------------------
-- Your auctions, from the last read of them. list: ns.db.owned.list ({ id, q, price, status, left, aid }); at: when; posts:
-- ns.db.postLog.list; cut: the house's share; mailAt: when you last opened a mailbox.
-- An auction's price is for one of them while it's up and for all of it once it's sold (read on Forever, 28 Dec: 34 auctions
-- against their posts); its own post's price is used when there is one.
-- -> up = { n, total, ended }, sold = { n, total }: what each brings after the cut
function GP.Auctions(list, at, posts, now, cut, mailAt)
    local by, up, sold = {}, { n = 0, total = 0, ended = 0 }, { n = 0, total = 0 }
    for _, p in ipairs(posts or {}) do if p.aid then by[p.aid] = p end end
    local emptied = mailAt and at and mailAt >= at + GP.STALE
    for _, e in ipairs(list or {}) do
        local p = e.aid and by[e.aid] or nil
        if not (p and p.out) then   -- (its letter was read: that gold is in your bags, or the thing is)
            local q = e.q or 1
            if e.status == "sold" then
                if not emptied then sold.n, sold.total = sold.n + 1, sold.total + (p and p.each and p.each * q or e.price or 0) * (1 - cut) end
            elseif e.left and at and at + e.left <= now then up.ended = up.ended + 1
            else up.n, up.total = up.n + 1, up.total + (p and p.each or e.price or 0) * q * (1 - cut) end
        end
    end
    if emptied then up.ended = 0 end
    return up, sold
end
-- What to list. list: P.List's rows. -> { n, total (after the cut), rows (the dearest stack first) }
-- (26.53.60: all you have of each, by P.WorthOf: the auction house's part of what stands by your gold on Flow Top Bar.)
function GP.ToList(list, cut)
    local out = { n = 0, total = 0, rows = {} }
    for _, r in ipairs(list or {}) do
        out.n = out.n + 1
        local v = ns.posting.WorthOf(r, cut, r.usual)
        out.total = out.total + (v or 0)
        out.rows[#out.rows + 1] = { name = r.name, count = r.have or r.count or 1, v = v }
    end
    table.sort(out.rows, function(a, b) if (a.v or 0) ~= (b.v or 0) then return (a.v or 0) > (b.v or 0) end return tostring(a.name) < tostring(b.name) end)
    return out
end
-- The farm to do. d: G.Job's; outdoors(zone) -> true, false (a dungeon) or nil (not known). A measured one that sells before a
-- slow one before a hint; a dungeon needs others, so it's never the plan. -> { kind, row }, the better one left out ({ kind, row }, a dungeon)
function GP.Farm(d, outdoors)
    local best, rank, inside
    for _, kind in ipairs({ "zones", "mobs", "runs" }) do
        for _, row in ipairs(d and d[kind] or {}) do
            if row.perHour > 0 then
                if row.zone and outdoors(row.zone) == false then
                    if not inside or row.perHour > inside.row.perHour then inside = { kind = kind, row = row } end
                else
                    local r = row.hint and 1 or (kind == "mobs" and row.slow) and 2 or 3
                    if not best or r > rank or (r == rank and row.perHour > best.row.perHour) then best, rank = { kind = kind, row = row }, r end
                end
            end
        end
    end
    if inside and best and inside.row.perHour <= best.row.perHour then inside = nil end
    return best, inside
end

-------------------------------------------------------------------------------
-- Pure: words
-------------------------------------------------------------------------------
function GP.Hours(h)
    if h * 60 < 55 then return string.format("%d min", math.max(5, math.ceil(h * 12) * 5)) end
    if h > 100 then return "over 100 h" end
    return string.format(h < 9.95 and "%.1f h" or "%.0f h", h)
end
local function many(n, one) return string.format("%d %s%s", n, one, n == 1 and "" or "s") end
function GP.FarmWords(f)
    local r = f.row
    if f.kind == "mobs" then return string.format("Kill and %s %s%s", r.skin and "skin" or "loot", r.name, r.place and (" in " .. r.place) or "") end
    if f.kind == "runs" then return string.format("Gather %s in %s", ns.goldHour.RUNS[r.source]:lower(), r.zone) end
    return "Fight and gather in " .. r.zone
end
function GP.Sure(f)
    local r = f.row
    if f.kind == "mobs" then return ns.goldHour.Behind(r) .. (r.slow and ", sells slowly" or "") end
    return string.format("%s%.1f h", r.hint and "only " or "over ", r.secs / 3600)
end

-- The plan. o: { goal ({ what, need, level, from } or nil), have, level (yours), cut, atHouse, ago (words: how old the read of your
--   auctions is), post (GP.ToList's; nil: still looking), up, sold (GP.Auctions'), farm, inside (GP.Farm's), worked (the lists
--   are in), try (MobDrops' first row or nil), farmTip = { lines } }; coin.
-- -> { { left, right, title, tip = fn, does = "sell" | "mail" | "house" | "farm" | "try" | nil } }
function GP.Plan(o, coin)
    local out, no = {}, 0
    local function add(left, right, tip, does, plain)
        if not plain then no = no + 1; left = string.format("%d. %s", no, left) end
        out[#out + 1] = { left = left, right = right or "", title = left, tip = tip and function() return tip end or nil, does = does }
    end
    local g, have = o.goal, o.have or 0
    local short = g and math.max(0, g.need - have) or nil
    if not g then add("|cffffd100For more gold|r", "you have " .. coin(have), nil, nil, true)
    else
        local early = g.level and o.level and o.level < g.level
        add(short > 0 and string.format("|cffffd100%s: %s to go|r", g.what, coin(short)) or string.format("|cffffd100%s: you have the gold|r", g.what),
            string.format("%s of %s", coin(have), coin(g.need)), { g.from, early and string.format("At level %d.", g.level) or nil }, nil, true)
        out[1].title = g.what
    end
    if g and short == 0 then return out end
    local coming = 0
    local sold, up, post = o.sold, o.up, o.post
    if sold and sold.n > 0 then
        coming = coming + sold.total
        add(string.format("Empty your mailbox: %s sold", many(sold.n, "auction")), "about " .. coin(sold.total),
            { "They had sold when Flow last read your auctions (" .. (o.ago or "earlier") .. "). The gold comes by mail an hour after a sale." }, "mail")
    end
    if not post then add("Looking through your bags...", "", nil, nil, true)
    elseif post.n > 0 then
        coming = coming + post.total
        local tip = { "At the price Flow would ask, after the auction house's cut. A listing isn't a sale." }
        for i = 1, math.min(6, #post.rows) do
            local r = post.rows[i]
            tip[#tip + 1] = string.format("%d x %s: %s", r.count, tostring(r.name), r.v and coin(r.v) or "no price seen yet")
        end
        if #post.rows > 6 then tip[#tip + 1] = string.format("and %d more", #post.rows - 6) end
        add(string.format("List %s from your bags%s", many(post.n, "thing"), o.atHouse and "" or " at an auction house"), "about " .. coin(post.total), tip, o.atHouse and "sell" or "house")
    end
    if up and up.n > 0 then
        coming = coming + up.total
        add(string.format("Still up: %s", many(up.n, "auction")), coin(up.total) .. " if all sell", { string.format("As Flow last read them, %s, after the cut.", o.ago or "earlier"),
            o.neutral and string.format("%d of them at the neutral auction house, which lists only its own.", o.neutral) or "The gold comes by mail.",
            up.ended > 0 and string.format("%s more ended since: sold, or back in your mail.", many(up.ended, "auction")) or nil }, nil, true)
    elseif up and up.ended > 0 then
        add(string.format("Look in your mailbox: %s ended", many(up.ended, "auction")), "sold, or back", { "Their time ran out since Flow last read them (" .. (o.ago or "earlier") .. ")." }, "mail")
    end
    local f = o.farm
    if not o.worked then add("Working out the best farm...", "", nil, nil, true)
    elseif f then
        add(GP.FarmWords(f), string.format("%s an hour, %s", coin(f.row.perHour), GP.Sure(f)), o.farmTip or {}, "farm")
    else
        add("No farm measured yet: loot 10 of a kind, or half an hour in a zone", "", { "Flow counts what you loot, skin and gather, and how long it takes you. Then the best of it stands here." }, nil, true)
        if o.try then add("Or try " .. o.try.left, o.try.right, nil, "try") end
    end
    if short and o.worked and post then
        local rest = short - coming
        local say
        if f then
            local all, left = GP.Hours(short / f.row.perHour), rest > 0 and GP.Hours(rest / f.row.perHour) or nil
            if coming <= 0 then say = string.format("Then you have it after about %s of that", all)
            elseif not left then say = string.format("If the rest sells you have it without farming; if nothing does, about %s of that", all)
            else say = string.format("Then you have it after about %s of that if the rest sells, %s if nothing does", left, all) end
            if f.row.hint then say = say .. " (a guess: too little measured)" end
        elseif coming > 0 then say = rest > 0 and string.format("If all of it sells, %s is left to find", coin(rest)) or "If all of it sells, you have it" end
        if say then add(say .. ".", "", nil, nil, true) end
    end
    return out
end
-- The line under the plan: whose prices, and how old. at: the last whole read (nil: none).
function GP.PriceWords(atHouse, at, now, any, ago)
    if not (at or any) then return "No auction prices yet: open an auction house once and Flow reads them." end
    local old = at and ("from " .. ago(now - at)) or "as Flow last saw them"
    if atHouse then return "Prices are listings here after the cut, not sales. The last whole read is " .. old .. "." end
    return "You're not at an auction house: prices are its listings " .. old .. ", after the cut, not sales."
end

-------------------------------------------------------------------------------
-- Now, for you
-------------------------------------------------------------------------------
-- Is a zone of this name outdoors? The game's own zones of both continents, once a session. nil: it won't say.
local zones
function GP.MapOf(name)
    if not zones then
        zones = {}
        local kids = C_Map and C_Map.GetMapChildrenInfo
        for _, top in ipairs({ 947, 946 }) do
            local ok, list = false, nil
            if kids and next(zones) == nil then ok, list = pcall(kids, top, 3, true) end
            for _, z in ipairs(ok and type(list) == "table" and list or {}) do if z.name then zones[z.name] = zones[z.name] or z.mapID end end
        end
    end
    return zones[name]
end
function GP.Outdoors(name)
    local map = GP.MapOf(name)
    if map then return true end
    if next(zones) ~= nil then return false end
end

function GP.Goal()
    local best
    for key, g in ns:Each("goldGoal") do
        local ok, goal = pcall(g.check)
        if ok and goal and (goal.need or 0) > 0 and (not best or (g.order or 50) < best.order) then
            goal.key, goal.order = key, g.order or 50
            best = goal
        end
    end
    return best
end

-- list: P.List's (nil: still being made); d: G.Job's d (nil: still working).
function GP.State(list, d, now)
    local P, AH, G, MD = ns.posting, ns.auction, ns.goldHour, ns.mobDrops
    local coin, cut = ns.Money, P.Cut()
    local ow, mail = ns.db.owned or {}, ns.db.ledger and ns.db.ledger.mailbox
    local o = { goal = GP.Goal(), have = ns.mounts.Have(), level = A.Safe(UnitLevel("player")), cut = cut, atHouse = P.AtHouse() and true or false,
                ago = ow.at and AH.Ago(now - ow.at) or nil, worked = d ~= nil, post = list and GP.ToList(list, cut) or nil }
    -- (26.53.73: at both houses, each with its own cut.)
    o.up, o.sold = { n = 0, total = 0, ended = 0 }, { n = 0, total = 0 }
    for _, h in ipairs(ns.ownedAuctions.Houses(now)) do
        local up, sold = GP.Auctions(h.list, h.at, ns.db.postLog and ns.db.postLog.list, now, h.cut, mail and mail.at)
        for k, v in pairs(up) do o.up[k] = o.up[k] + v end
        for k, v in pairs(sold) do o.sold[k] = o.sold[k] + v end
        if h.house == "Neutral" and up.n > 0 then o.neutral = up.n end
    end
    o.farm, o.inside = GP.Farm(d, GP.Outdoors)
    local function name(id) return A.ItemInfo and (A.ItemInfo(id)) or ns.itemName.Say(id) end
    if o.farm then
        local tips = { zones = G.ZoneTip, mobs = G.MobTip, runs = G.RunTip }
        o.farmTip = tips[o.farm.kind](o.farm.row, coin, name)
        if o.inside then
            table.insert(o.farmTip, string.format("%s brought you %s an hour%s, but it's a dungeon: that takes a group.", o.inside.row.zone, coin(o.inside.row.perHour), o.inside.row.hint and " (a hint)" or ""))
        end
    end
    local try = d and d.drops and d.drops[1]
    if try then
        local l, r = MD.Cells(try, coin, name)
        o.try = { left = l, right = r, row = try }
    end
    return o
end

-------------------------------------------------------------------------------
-- Clicks
-------------------------------------------------------------------------------
local function areaMap(area) return ns.quests:UiMapForArea(area) end
-- The mob that pays best of those living in a zone.
function GP.MobIn(map)
    for _, m in ipairs(map and ns.goldHour.Now() and ns.goldHour.Now().mobs or {}) do if m.map == map then return m end end
end
-- What a click on such a line does, in words, or nil.
function GP.Can(kind, row)
    if kind == "mobs" and row.map then return string.format("the arrow points at %s%s.", row.name, row.place and (" in " .. row.place) or "") end
    if kind == "drops" then return string.format("the arrow points at %s%s.", row.mobs[1].name, row.place and (" in " .. row.place) or "") end
    if kind == "nodes" and row.where and row.where[1] then return string.format("the arrow points at one of its places in %s.", row.where[1].name or "its best zone") end
    if kind == "zones" then
        local m = GP.MobIn(GP.MapOf(row.zone))
        if m then return string.format("the arrow points at %s, what pays you best there.", m.name) end
    end
end
-- -> true when the arrow points somewhere
function GP.Go(kind, row)
    local MD = ns.mobDrops
    if kind == "zones" then kind, row = "mobs", GP.MobIn(GP.MapOf(row.zone)) end
    if not row then return false end
    if kind == "mobs" then return MD.GoTo(row.name) end
    if kind == "drops" then
        local list = {}
        for _, m in ipairs(row.mobs) do for _, p in ipairs(m.spots[row.map] or {}) do list[#list + 1] = p end end
        return MD.GoTo(row.mobs[1].name, row.map, list)
    end
    if kind == "nodes" and row.where and row.where[1] then
        local map, list = row.where[1].map, {}
        for _, s in ipairs(ns.gatherSpots.Points({ row.name }, map)) do list[#list + 1] = { s.x, s.y } end
        if ns.quests.QuestieDB() then
            for _, id in ipairs(row.objects or {}) do
                local o = ns.quests:QuestieGet("GetObject", id)
                for _, p in ipairs(type(o) == "table" and MD.Spots(o, areaMap)[map] or {}) do list[#list + 1] = p end
            end
        end
        return MD.GoTo(row.name, map, list)
    end
    return false
end
-- A line of the plan or the lists clicked.
function GP.Click(line)
    if line.kind then return GP.Go(line.kind, line.row) end
    if line.does == "sell" then ns.auctionHub:Show("sell")
    elseif line.does == "mail" then ns.services:GoTo("mail")
    elseif line.does == "house" then ns.services:GoTo("auction")
    elseif line.does == "farm" or line.does == "try" then return GP.Go(line.goKind, line.goRow) end
    return true
end
local DOES = { sell = "the Sell view, with a button for each.", mail = "the arrow points at the nearest mailbox.", house = "the arrow points at the nearest auctioneer." }
-- The plan's lines with what each click does.
function GP.Lined(o, coin)
    local out = GP.Plan(o, coin)
    for _, l in ipairs(out) do
        if l.does == "farm" then l.goKind, l.goRow = o.farm.kind, o.farm.row
        elseif l.does == "try" then l.goKind, l.goRow = "drops", o.try.row end
        l.click = l.goKind and GP.Can(l.goKind, l.goRow) or DOES[l.does]
        if not l.tip and l.click then l.tip = function() return {} end end
    end
    return out
end

-------------------------------------------------------------------------------
-- The page, made inside Flow Auctions' window (AuctionHub.lua)
-------------------------------------------------------------------------------
local PLAN_LINE = 16
local function build(parent)
    local G = ns.goldHour
    local f = CreateFrame("Frame", "FlowGold", parent)
    local y = 8
    local w = ns.auctionHub.WIDTH
    f:SetWidth(w)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.94)
    f:EnableMouse(true)
    f.plan = {}
    for i = 1, GP.ROWS do
        local r = G.LineOf(f, w - 20, false, GP.Click)
        r:SetPoint("TOPLEFT", 10, -(y + (i - 1) * PLAN_LINE))
        f.plan[i] = r
    end
    y = y + GP.ROWS * PLAN_LINE + 2
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("TOPLEFT", 10, -y); f.note:SetPoint("TOPRIGHT", -10, -y)
    f.note:SetJustifyH("LEFT"); f.note:SetWordWrap(false)
    y = y + 22
    G.Build(f, y, GP.Click)
    y = y + G.H + 8
    f.tryHead = G.LineOf(f, w - 20, true)
    f.tryHead:SetPoint("TOPLEFT", 10, -y)
    G.SetLine(f.tryHead, { left = "Worth a try: mobs whose drops sell", right = "", title = "Mobs whose drops sell", tip = function() return {
        "Things that sell at your auction house, dear enough that one from every ten kills would come near what you make now, and the mobs that drop them. You can fight them alone, and you haven't looted enough of them for a count.",
        "Flow never says how often until your own corpses do: then the mob stands in the list above, with its gold an hour.",
        "Only things Flow follows there are looked at: what you've carried or posted, and what you watch (/flow ah watch <item>).",
    } end })
    y = y + G.LINE + 1
    f.tries = {}
    for i = 1, GP.TRIES do
        local r = G.LineOf(f, w - 20, false, GP.Click)
        r:SetPoint("TOPLEFT", 10, -(y + (i - 1) * G.LINE))
        f.tries[i] = r
    end
    f:SetHeight(y + GP.TRIES * G.LINE + 8)
    f:SetScript("OnHide", function() GP.Rest() end)
    f:Hide()
    return f
end
function GP.Page(parent)
    if not GP.frame and parent then GP.frame = build(parent) end
    return GP.frame
end
function GP._Frame() return GP.frame end
local function shown() return GP.frame ~= nil and GP.frame:IsShown() and ns.auctionHub.IsOpen() end
GP.IsOpen = shown

-- Pure: the lines under "Worth a try". d: G.Job's (nil: working); quests: Questie is here.
function GP.TryLines(d, quests, coin, name)
    if not d then return { { left = "Working it out...", right = "" } } end
    local out = {}
    for i = 1, math.min(GP.TRIES, #(d.drops or {})) do
        local r = d.drops[i]
        local left, right = ns.mobDrops.Cells(r, coin, name)
        out[i] = { left = left, right = right, title = left, tip = function() return ns.mobDrops.Tip(r, coin, name) end, kind = "drops", row = r }
    end
    if #out == 0 then
        out[1] = { left = quests and "Nothing you haven't tried would come near what you make now, of what Flow follows at the auction house."
            or "Which mobs drop what is read from Questie, and it isn't here.", right = "" }
    end
    return out
end
function GP.Paint()
    local f = GP.frame
    if not f then return end
    local G, coin, now = ns.goldHour, ns.Money, time()
    local function name(id) return A.ItemInfo and (A.ItemInfo(id)) or ns.itemName.Say(id) end
    local d = G.Now()
    G.Paint(f, GP.Can)   -- (first: it fills in where a mob lives once that's known)
    local lines = GP.Lined(GP.State(GP.list, d, now), coin)
    for i, r in ipairs(f.plan) do G.SetLine(r, lines[i]) end
    f.note:SetText(GP.PriceWords(ns.posting.AtHouse(), ns.db.ah and ns.db.ah.lastFull, now, next(ns.auction.LatestPrices()) ~= nil, ns.auction.Ago))
    local tries = GP.TryLines(d, ns.quests.QuestieDB() ~= nil, coin, name)
    for i, r in ipairs(f.tries) do
        local l = tries[i]
        if l and l.row then l.click = GP.Can(l.kind, l.row) end
        G.SetLine(r, l)
    end
end

-- Your bags gone through again, some rows a frame, while the view is open.
local going, again
function GP.Look()
    if going then again = true return end
    local D, P = ns.disposition, ns.posting
    if not D.Warmed() then
        -- (26.53.143) A wait of its own, so closing the view ends it (GP.Rest). It was only a mark: closed while your
        -- bags were still being decided, just after a load, the view opened again went on waiting for it, and the self-test that
        -- opens it then found nobody looking ("open: a part a frame", "nor your bags gone through").
        local wait = { Stop = function() end }
        going = wait
        D.WhenWarm(function() if going == wait then going = nil; if shown() then GP.Look() end end end)
        return
    end
    local h = P.Spread(function(list, skipped, unpriced)
        going = nil
        GP.list = list
        if again then again = nil; if shown() then GP.Look() end end
        if not shown() then return end
        GP.Paint()
        -- (The bar's Post button names what comes first of this same list.)
        if P.AtHouse() then P.With(list, skipped, unpriced, ns.auctionHub.PaintNext) end
    end)
    if not h.over then going = h end
end
-- Closed, or another view: what was still being worked out stops there.
function GP.Rest()
    ns.goldHour.Stop()
    if going then going.Stop(); going = nil end
    again = nil
end
function GP.Fill()
    if not GP.frame then return end
    ns.goldHour.Start(function()
        if not shown() then return end
        GP.Paint()
    end)
    GP.Look()
    GP.Paint()
end
-- (A mob's places by its name came: one search of the quest data, over frames, that waits while this is closed.)
function GP.Repaint() if shown() then GP.Paint() end end
ns:Register("nameDraw", "gold an hour", GP.Repaint)
local due
ns:On("BAG_UPDATE_DELAYED", function()
    if due or not shown() then return end
    due = true
    ns.perf.After(GP.SETTLE, function() due = nil; if shown() then GP.Look() end end)
end)
ns:On("PLAYER_MONEY", function() if shown() then GP.Paint() end end)

-------------------------------------------------------------------------------
-- Ways in, and the diagnostics
-------------------------------------------------------------------------------
function GP.Show() ns.auctionHub:Show("gold") end
ns.commands.gold = function() GP.Show() end
ns:Register("menuWindow", "gold", {
    label = "Gold", title = "Flow Auctions", order = 45, open = function() GP.Show() end,
    tip = "Flow Auctions, Gold: a plan for more gold, from anywhere. What to list, what's still up, what makes you the most an hour and where, and mobs worth a try.",
})

-- d: G.Lines' own, worked out just before; list: what to post, from the section before it (MoneyMode.lua).
function GP.Lines(d, list)
    local o = GP.State(list, d or { zones = {}, mobs = {}, runs = {}, nodes = {} }, time())
    local coin = ns.Money
    local out = { string.format("Flow: gold plan (Flow Auctions, Gold; /flow gold): saving for %s; farm chosen from %d", o.goal and o.goal.key or "nothing", d and #d.zones + #d.mobs + #d.runs or 0) }
    for _, l in ipairs(GP.Lined(o, coin)) do
        out[#out + 1] = "  " .. (string.format("%s | %s%s", l.left, l.right, l.click and (" | click: " .. l.click) or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    end
    if o.inside then out[#out + 1] = string.format("  left out, a dungeon: %s, %s an hour", o.inside.row.zone, coin(o.inside.row.perHour)) end
    out[#out + 1] = "  " .. GP.PriceWords(o.atHouse, ns.db.ah and ns.db.ah.lastFull, time(), next(ns.auction.LatestPrices()) ~= nil, ns.auction.Ago)
    return out
end
