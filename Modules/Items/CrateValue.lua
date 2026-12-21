-------------------------------------------------------------------------------
-- Flow - Items/CrateValue.lua (26.51.10)
-- A Waylaid Crate: sell it empty, or fill it and hand it in? In numbers.
--
-- "We have these waylaid crates that keep coming in. It seems like we're selling all the items that can go into
-- those. Should we be turning those in?" (docs/TRADING.md, "Research: gold on Forever (2026-12)"). A crate you
-- haven't filled is tradeable and sells by what its Favor would cost a buyer another way: Journeyman Herbs (10
-- Bruiseweed fill it) sold for 36s empty on the player's house, Flowering Expert Herbs (20 Purple Lotus) for 1c.
-- A hand-in pays Merchant's Favor and a little silver, and Favor never turns back into gold (it isn't tradeable,
-- and what it buys binds on pickup). So a crate is worth filling only for Favor you will spend, or for a quest
-- that wants crates delivered (You're Hired!), and then the cheapest crates go first.
--
-- For each crate in your bags (Crates.lua's CR.Now, through CV.Apply):
--   sale  = what it leaves sold empty (Flow Auctions' one rule, P.Check: the price Flow would ask, less the cut);
--   fill  = its cheapest bundle, valued at what those materials fetch (the auction house after the cut, or a
--           vendor's price when more): what you give up by putting them in;
--   pay   = what a hand-in of it pays, learned from the game (below): Favor and silver; unknown until then;
--   cost  = sale + fill - silver: what filling it costs you; a Favor's price = cost / Favor.
-- Then: the cheapest crates by cost for each quest that wants some ("quest"), the cheapest by a Favor's price
-- until the Favor you want is covered ("favor"), and the rest sold empty when that pays ("sell"), looked up first
-- when no price is known ("lookup"), else kept ("keep": worth nothing empty). A setting keeps the old way, filling
-- any crate you have spare materials for ("spare").
--
-- The Favor you want is worked out, never asked (CV.Want): the recipes a Merchant's Favor vendor sells for your
-- professions, up to the next tier above your skill cap (CV.TIER_AHEAD), that you don't know, less the Favor
-- you hold. The vendors' lists are learned when you open one (MERCHANT_SHOW: what costs Merchant's Favor, and the
-- recipe's "Requires" lines); none seen yet means none wanted, and the diagnostics say so.
--
-- What Flow learns from the game, never written in by hand: a crate's list (its own tooltip, Crates.lua), the
-- Sealed crate a crate becomes when filled (the bags before and after: ns.db.crates.sealedOf), what a hand-in of
-- that Sealed crate paid (the quest window's reward: ns.db.crates.pay), the Favor vendors' lists
-- (ns.db.crates.shop), and the Favor you hold and your standing with the supply faction (read each time).
-------------------------------------------------------------------------------

local _, ns = ...
local CV = {}
ns.crateValue = CV

CV.FAVOR = "Merchant's Favor"   -- the currency's name, as the game writes it
-- The supply factions crates are handed in to (the game's names; Horde, Alliance).
CV.FACTIONS = { "Durotar Supply and Logistics", "Azeroth Commerce Authority" }
-- How far above your skill cap a Favor recipe still counts as wanted: within the next tier (75 points a tier),
-- short of its own cap (a recipe at 300 with your cap at 225 is two steps off: the next tier, then its last point).
CV.TIER_AHEAD = 75

ns:OnLoad(function(saved)
    saved.crates = saved.crates or {}
    local c = saved.crates
    c.pay = c.pay or {}           -- [sealed item id] = { favor, money, name, q, n, at }: what a hand-in paid (game facts)
    c.sealedOf = c.sealedOf or {} -- [crate id] = sealed item id: what filling it made
    c.info = c.info or {}         -- [crate id] = { name, quality }: crates seen, for "like one you handed in"
    c.shop = c.shop or {}         -- [item id] = { name, cost, prof, skill, standing, vendor, at }: sold for Favor
    saved.crateValue = saved.crateValue or {}
    saved.crateValue.need = saved.crateValue.need or {}   -- [family:lower()] = { n, title }: crates quests want
end)
ns:PerCharacter("crateValue")   -- the quests in your log are your character's

local function money(c) return (ns.auction and ns.auction.Money or ns.Money)(math.floor((c or 0) + 0.5)) end
local function lower(s) return type(s) == "string" and s:lower() or "" end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------

-- Pure: a crate's tier and kind from its name: "Waylaid Crate: Earthly Expert Herbs" -> "Expert", "Herbs".
function CV.Tier(name)
    local rest = type(name) == "string" and (name:match(":%s*(.+)$") or name) or ""
    local words = {}
    for w in rest:gmatch("%S+") do words[#words + 1] = w end
    return words[#words - 1], words[#words]
end

-- Pure: the cheapest bundle by what its materials fetch. valueOf(name) -> copper each (nil: unknown).
-- -> { bundle, cost, each } or nil (no bundle's materials have a value)
function CV.FillCost(bundles, valueOf)
    local best
    for _, b in ipairs(bundles or {}) do
        local each = valueOf(b.name)
        if type(each) == "number" then
            local cost = each * (b.n or 1)
            if not best or cost < best.cost then best = { bundle = b, cost = cost, each = each } end
        end
    end
    return best
end

-- Pure: what a hand-in of a crate pays, from what was learned. -> { favor, money, how, like } or nil
--   learned: { pay = { [sealed] = {...} }, sealedOf = { [crate] = sealed }, info = { [crate] = { name, quality } } }
-- Its own Sealed crate's pay first; else the pay of a crate of the same tier, quality and kind ("like"), else
-- the same tier and quality.
function CV.PayOf(id, name, quality, learned)
    if type(learned) ~= "table" then return nil end
    local pay, sealedOf, info = learned.pay or {}, learned.sealedOf or {}, learned.info or {}
    local own = id and sealedOf[id] and pay[sealedOf[id]]
    if own and tonumber(own.favor) then return { favor = own.favor, money = own.money or 0, how = "learned" } end
    local tier, kind = CV.Tier(name)
    if not tier then return nil end
    local near
    for cid, sid in pairs(sealedOf) do
        local p, i = pay[sid], info[cid]
        if cid ~= id and p and tonumber(p.favor) and i then
            local t, k = CV.Tier(i.name)
            if t == tier and i.quality == quality then
                if k == kind then return { favor = p.favor, money = p.money or 0, how = "like", like = i.name } end
                near = near or { favor = p.favor, money = p.money or 0, how = "like", like = i.name }
            end
        end
    end
    return near
end

-- Pure: the plan for the crates in your bags.
--   crates: { { id, name, quality, count, family, bundles, sale = copper (nil: no price), fill = CV.FillCost's,
--     pay = CV.PayOf's } }
--   opts: { need = { [family:lower()] = { n, title } }, want = Favor wanted, spare = the collector setting }
-- -> { [id] = { act, sale, fill, pay, cost, per, title, rank } }
function CV.Plan(crates, opts)
    opts = opts or {}
    local out = {}
    local list = {}
    for _, e in ipairs(crates or {}) do
        local p = { sale = e.sale, fill = e.fill, pay = e.pay, count = math.max(1, tonumber(e.count) or 1), family = e.family }
        if e.fill then
            p.cost = math.max(0, (e.sale or 0) + e.fill.cost - ((e.pay and e.pay.money) or 0))
            if e.pay and tonumber(e.pay.favor) and e.pay.favor > 0 then p.per = p.cost / e.pay.favor end
        end
        out[e.id] = p
        list[#list + 1] = { id = e.id, p = p }
    end
    if opts.spare then
        for _, it in ipairs(list) do it.p.act = "spare" end
        return out
    end
    -- Quests first: the cheapest crates by what filling one costs, a crate with no bundle valued last.
    table.sort(list, function(a, b)
        local ca, cb = a.p.cost or math.huge, b.p.cost or math.huge
        if ca ~= cb then return ca < cb end
        return (a.id or 0) < (b.id or 0)
    end)
    local need = {}
    for fam, n in pairs(opts.need or {}) do
        need[fam] = { n = tonumber(type(n) == "table" and n.n or n) or 0, title = type(n) == "table" and n.title or nil }
    end
    for _, it in ipairs(list) do
        local q = need[lower(it.p.family)]
        if q and q.n > 0 then
            it.p.act, it.p.title = "quest", q.title
            q.n = q.n - it.p.count
        end
    end
    -- Then Favor: the cheapest Favor first, until what you want is covered.
    local want = tonumber(opts.want) or 0
    local byFavor = {}
    for _, it in ipairs(list) do if not it.p.act and it.p.per then byFavor[#byFavor + 1] = it end end
    table.sort(byFavor, function(a, b)
        if a.p.per ~= b.p.per then return a.p.per < b.p.per end
        return (a.id or 0) < (b.id or 0)
    end)
    for rank, it in ipairs(byFavor) do
        it.p.rank = rank
        if want > 0 then
            it.p.act = "favor"
            want = want - it.p.pay.favor * it.p.count
        end
    end
    for _, it in ipairs(list) do
        local p = it.p
        if not p.act then
            if p.sale == nil then p.act = "lookup"
            elseif p.sale > 0 then p.act = "sell"
            else p.act = "keep" end
        end
    end
    return out
end

-- Pure: the bundle's words: "10 Bruiseweed (2.8s)".
local function fillWords(fill, m)
    if not fill then return nil end
    return string.format("%d %s (%s)", fill.bundle.n or 1, tostring(fill.bundle.name), m(fill.cost))
end
-- Pure: what a hand-in pays, in words: "10 Merchant's Favor and 5s".
local function payWords(pay, m)
    if not (pay and tonumber(pay.favor)) then return nil end
    local s = string.format("%d %s", pay.favor, CV.FAVOR)
    if (pay.money or 0) > 0 then s = s .. " and " .. m(pay.money) end
    if pay.how == "like" and pay.like then s = s .. string.format(" (as your %s paid)", pay.like) end
    return s
end

-- Pure: the reason, in numbers. p: CV.Plan's entry; ctx: { listed = the cheapest listing, wantWhy = why the
-- Favor wanted is what it is }; money(copper) -> text.
function CV.Reason(p, ctx, m)
    m = m or money
    ctx = ctx or {}
    local sale = p.sale and p.sale > 0 and string.format("sells for about %s empty at the auction house (%s listed, after the house's cut)",
        m(p.sale), m(ctx.listed or 0)) or nil
    local fill, pay = fillWords(p.fill, m), payWords(p.pay, m)
    local turnIn
    if fill and pay then
        turnIn = string.format("filling it with %s and handing it in pays %s: about %s a Favor", fill, pay, m(p.per or 0))
    elseif fill then
        turnIn = string.format("filling it with %s; what a hand-in of it pays isn't known yet (Flow learns it at your first hand-in of one like it)", fill)
    else
        turnIn = "no price is known for anything that fills it"
    end
    if p.act == "quest" then
        return string.format("Fill it for %s: one of your cheapest crates for it. It %s; %s",
            tostring(p.title or "your quest"), sale or "fetches nothing empty", turnIn)
    elseif p.act == "favor" then
        return string.format("Fill it and hand it in: you want %s more %s (%s). This crate's Favor is the cheapest of yours: %s",
            tostring(ctx.want or "some"), CV.FAVOR, tostring(ctx.wantWhy or "for recipes"), turnIn)
    elseif p.act == "spare" then
        return "Fill it with spare materials and hand it in: your setting fills Waylaid Crates whatever their Favor costs. " .. turnIn
    elseif p.act == "sell" then
        return string.format("It %s. %s%s, and you don't need %s now (%s)", sale, turnIn:sub(1, 1):upper(), turnIn:sub(2),
            CV.FAVOR, tostring(ctx.wantWhy or "nothing to buy with it"))
    elseif p.act == "lookup" then
        return "No auction price known for it empty yet: Flow looks it up at the auction house before it's posted. " ..
            turnIn:sub(1, 1):upper() .. turnIn:sub(2)
    end
    return string.format("Worth nothing empty here (%s listed). %s%s: kept for when you want %s",
        m(ctx.listed or 0), turnIn:sub(1, 1):upper(), turnIn:sub(2), CV.FAVOR)
end

-- Pure: a recipe's needs from its tooltip lines ({ left }): "Requires Cooking (180)", "Requires Friendly with X".
-- -> prof, skill, standing (text) (each nil when not said)
function CV.Requires(lines)
    local prof, skill, standing
    for _, l in ipairs(lines or {}) do
        local t = type(l) == "table" and l.left or l
        if type(t) == "string" then
            local p, s = t:match("^Requires ([%a' ]-) %((%d+)%)%s*$")
            if p and not prof then prof, skill = p, tonumber(s) end
            local st = t:match("^Requires (%a+ with .+)$")
            if st and not standing then standing = st end
        end
    end
    return prof, skill, standing
end

-- Pure: the Favor recipes you'd want. shop: ns.db.crates.shop; skillOf(prof) -> rank, max (nil: you don't have it);
-- known(id, entry) -> true when you know it. -> { list = { { id, name, cost, prof, skill, standing } }, total }
function CV.WantedRecipes(shop, skillOf, known)
    local list, total = {}, 0
    for id, e in pairs(shop or {}) do
        if type(e) == "table" and e.prof and tonumber(e.cost) then
            local _, max = skillOf(e.prof)
            if max and (tonumber(e.skill) or 0) < max + CV.TIER_AHEAD and not known(id, e) then
                list[#list + 1] = { id = id, name = e.name, cost = e.cost, prof = e.prof, skill = e.skill, standing = e.standing }
                total = total + e.cost
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) < (b.skill or 0) end
        return tostring(a.name) < tostring(b.name)
    end)
    return { list = list, total = total }
end

-- Pure: the Favor you want and why, in words. rec: CV.WantedRecipes'; held: Favor you hold (nil: not read);
-- shopSeen: a Favor vendor's list has been read. -> want, why
function CV.Want(rec, held, shopSeen)
    if not shopSeen then return 0, "no Merchant's Favor vendor's list seen yet: open one and Flow reads it" end
    if #rec.list == 0 then return 0, "nothing for your professions you don't already know" end
    local names = {}
    for i, r in ipairs(rec.list) do
        if i <= 4 then names[#names + 1] = string.format("%s %d", tostring(r.name), r.cost) end
    end
    if #rec.list > 4 then names[#names + 1] = string.format("%d more", #rec.list - 4) end
    local want = math.max(0, rec.total - (tonumber(held) or 0))
    local of = table.concat(names, ", ")
    if held == nil then return want, of .. "; the Favor you hold isn't read, so counted as none" end
    if want == 0 then return 0, string.format("the %d you hold covers %s", held, of) end
    return want, string.format("%s, less the %d you hold", of, held)
end

-- Pure: what filling a crate made, from the bags before and after ({ [id] = count }). crateIds: { [id] = true }
-- for the crates to fill. -> sealed id, crate id (nil when it can't be told: no crate went, or not exactly one
-- new thing came)
function CV.SealedFrom(before, after, crateIds)
    local went
    for id in pairs(crateIds or {}) do
        if (after[id] or 0) < (before[id] or 0) then
            if went then return nil end
            went = id
        end
    end
    if not went then return nil end
    local came
    for id, n in pairs(after) do
        if n > (before[id] or 0) and not (crateIds or {})[id] then
            if came then return nil end
            came = id
        end
    end
    return came, went
end

-------------------------------------------------------------------------------
-- The game
-------------------------------------------------------------------------------

-- (26.51.42) A value the game may hide, or nil when it does. Not `Safe(x) or x`: that handed the hidden
-- value straight back, and the next test of it errors on Forever.
local function safe(x)
    local S = ns.api and ns.api.Safe
    if S then return S(x) end
    return x
end
CV.Safe = safe

-- The Favor you hold. -> amount, where it came from; or nil, why not
function CV.FavorHeld()
    local C = C_CurrencyInfo
    local id = ns.db.crates and ns.db.crates.favorId
    if id and C and C.GetCurrencyInfo then
        local ok, d = pcall(C.GetCurrencyInfo, id)
        if ok and type(d) == "table" and tonumber(safe(d.quantity)) then return tonumber(safe(d.quantity)), "currency " .. id end
    end
    if C and C.GetCurrencyListSize and C.GetCurrencyListInfo then
        local okN, n = pcall(C.GetCurrencyListSize)
        for i = 1, (okN and tonumber(safe(n))) or 0 do
            local ok, d = pcall(C.GetCurrencyListInfo, i)
            if ok and type(d) == "table" and safe(d.name) == CV.FAVOR then
                if C.GetCurrencyListLink then
                    local okL, link = pcall(C.GetCurrencyListLink, i)
                    local cid = okL and type(link) == "string" and tonumber(link:match("currency:(%d+)"))
                    if cid then ns.db.crates.favorId = cid end
                end
                return tonumber(safe(d.quantity)) or 0, "the currency list"
            end
        end
        return nil, "the game's currency list has no " .. CV.FAVOR .. " (none earned yet, or its heading is folded)"
    end
    if GetCurrencyListSize and GetCurrencyListInfo then
        for i = 1, tonumber(safe(GetCurrencyListSize())) or 0 do
            local ok, name, _, _, _, _, count = pcall(GetCurrencyListInfo, i)
            if ok and safe(name) == CV.FAVOR then return tonumber(safe(count)) or 0, "the currency list (classic)" end
        end
        return nil, "the game's currency list has no " .. CV.FAVOR
    end
    return nil, "this client has no currency list Flow can read"
end

-- Your standing with the supply faction. -> { name, label, value, top } or nil, why not
function CV.Standing()
    local RK = ns.repKill
    if not (RK and RK.Standing) then return nil, "Flow's reputation reader isn't loaded" end
    for _, name in ipairs(CV.FACTIONS) do
        local ok, s = pcall(RK.Standing, name)
        if ok and type(s) == "table" then
            return { name = name, label = RK.Label and RK.Label(s.reaction) or tostring(s.reaction), value = s.value, top = s.top }
        end
    end
    return nil, "neither supply faction is in your reputation list (not met yet, or its heading is folded)"
end

-- What a material fetches each: the auction house after the cut, or a vendor's price when more. -> copper or nil
function CV.ValueOf(name)
    local CS = ns.crateSteps
    local id = CS and CS.Stock and select(3, CS.Stock(name))
    if not id then return nil end
    local P = ns.posting
    local cut = (P and P.Cut and P.Cut()) or 0.05
    local ah = ns.auction and ns.auction.Price and ns.auction:Price(id)
    local get = ns.api and ns.api.ItemInfo
    local vendor = 0
    if get then
        local ok, r = pcall(function() return select(11, get(id)) end)
        vendor = ok and tonumber(r) or 0
    end
    local net = type(ah) == "number" and ah > 0 and ah * (1 - cut) or nil
    if not net and vendor <= 0 then return nil end
    return math.max(net or 0, vendor)
end

-- What a crate leaves sold empty (Flow Auctions' rule), and the cheapest listing. -> net (0: doesn't pay;
-- nil: no price), listed
function CV.SaleOf(id, link)
    local D, P = ns.disposition, ns.posting
    local listed = D and D.AuctionPrice and link and D:AuctionPrice(link)
    if not (type(listed) == "number" and listed > 0) then return nil, nil end
    local c = P and P.Check and P.Check(id, listed, 0)
    -- (A price Flow can't ask, a copper where coppers aren't taken: worth nothing to post.)
    if not c then return 0, listed end
    return c.pays and c.net or 0, listed
end

-- Do you know a recipe? From your profession windows (ns.db.crafting) or the item's tooltip ("Already known").
function CV.Known(id, e)
    local teaches = type(e.name) == "string" and (e.name:match("^[^:]+:%s*(.+)$") or e.name)
    local craft = ns.db.crafting and ns.db.crafting[e.prof]
    if teaches and type(craft) == "table" and type(craft.recipes) == "table" and craft.recipes[teaches] then return true end
    local G = ns.gear
    local word = _G.ITEM_SPELL_KNOWN or "Already known"
    local ok, lines = pcall(function() return G and G.TooltipLines and G:TooltipLines("item:" .. id) end)
    for _, l in ipairs(ok and type(lines) == "table" and lines or {}) do
        if l.left == word then return true end
    end
    return false
end

-- The Favor you want, with the reads behind it (cached 5 s).
local wantCache, wantAt = nil, -10
function CV.Wanted()
    if wantCache and GetTime() - wantAt < 5 then return wantCache end
    local shop = ns.db.crates and ns.db.crates.shop or {}
    local rec = CV.WantedRecipes(shop, function(prof)
        local api = ns.api
        if not (api and api.Skill) then return nil end
        local rank, max, unsure = api.Skill(prof)
        if unsure then return rank, nil end
        return rank, max
    end, CV.Known)
    local held, heldWhy = CV.FavorHeld()
    local want, why = CV.Want(rec, held, next(shop) ~= nil)
    wantCache = { want = want, why = why, rec = rec, held = held, heldWhy = heldWhy }
    wantAt = GetTime()
    return wantCache
end

-- The collector setting: fill any crate you have spare materials for (the old way).
function CV.Spare() return ns.db.crates and ns.db.crates.fillSpare == true end

-- The crates quests want (CrateSteps.lua sets these at each plan; kept per character for the next login).
function CV.SetQuestNeed(family, n, title)
    local need = ns.db.crateValue and ns.db.crateValue.need
    if not need then return false end
    local key = lower(family)
    local old = need[key]
    n = math.max(0, tonumber(n) or 0)
    if n == 0 then
        need[key] = nil
        return old ~= nil
    end
    if old and old.n == n and old.title == title then return false end
    need[key] = { n = n, title = title }
    return true
end
-- Families no quest wants any more (the quest done or dropped) let go. seen: { [family:lower()] = true }
function CV.KeepOnly(seen)
    local need = ns.db.crateValue and ns.db.crateValue.need
    local changed = false
    for k in pairs(need or {}) do
        if not seen[k] then need[k] = nil; changed = true end
    end
    return changed
end
-- The crates of a quest's family CrateSteps should plan for: the ones the plan keeps for the quest, when it
-- kept enough; else all (no prices known yet: the old way).
function CV.QuestCrates(mine, need)
    local out = {}
    for _, e in ipairs(mine or {}) do if e.value and e.value.act == "quest" then out[#out + 1] = e end end
    local n = 0
    for _, e in ipairs(out) do n = n + math.max(1, tonumber(e.count) or 1) end
    if n >= (tonumber(need) or 0) and #out > 0 then return out end
    return mine
end

-- Crates.lua's CR.Now: each crate to fill gets its value (e.value: CV.Plan's entry, e.reason: its words).
CV.last = {}
function CV.Apply(entries)
    local learned = ns.db.crates or {}
    local crates = {}
    for _, e in ipairs(entries or {}) do
        if e.kind == "fill" then
            local get = ns.api and ns.api.ItemInfo
            local quality
            if get then
                local ok, q = pcall(function() return select(3, get(e.id)) end)
                quality = ok and q or nil
            end
            e.quality = quality
            if learned.info then learned.info[e.id] = { name = e.name, quality = quality } end
            e.sale, e.listed = CV.SaleOf(e.id, e.link or ("item:" .. e.id))
            e.fill = CV.FillCost(e.bundles, CV.ValueOf)
            e.pay = CV.PayOf(e.id, e.name, quality, learned)
            crates[#crates + 1] = e
        end
    end
    local w = CV.Wanted()
    local plan = CV.Plan(crates, { need = ns.db.crateValue and ns.db.crateValue.need or {}, want = w.want, spare = CV.Spare() })
    for _, e in ipairs(crates) do
        e.value = plan[e.id]
        if e.value then e.reason = CV.Reason(e.value, { listed = e.listed, want = w.want, wantWhy = w.why }) end
    end
    CV.last = crates
    return crates
end

-- The crate entry for an item id (from Crates.lua's cached read).
function CV.EntryFor(id)
    local CR = ns.crates
    for _, e in ipairs(CR and CR.Cached and CR.Cached() or {}) do
        if e.id == id and e.kind == "fill" then return e end
    end
    return nil
end

-- Pure: the bag verdict for a crate's plan entry and words.
function CV.Verdict(p, reason)
    if type(p) ~= "table" then return nil end
    if p.act == "sell" or p.act == "lookup" then return { action = "ah", ahCandidate = true, reason = reason } end
    return { action = "keep", reason = reason }
end

-- Before "vendors won't buy it" (BagPurpose's library books are 1.9, the unsellable rule 2): a crate to fill.
ns:Register("disposition", "waylaidCrate", { order = 1.95, check = function(i)
    local CR = ns.crates
    if not (CR and CR.Kind and CR.Kind(i.name) == "fill") then return nil end
    local e = CV.EntryFor(i.id)
    if not (e and e.value) then return nil end
    return CV.Verdict(e.value, e.reason)
end })

-------------------------------------------------------------------------------
-- Learning from the game
-------------------------------------------------------------------------------

-- The Favor vendors' lists: what a vendor sells for Merchant's Favor, and what each recipe asks.
function CV.ReadShop()
    if not (GetMerchantNumItems and GetMerchantItemCostInfo and GetMerchantItemCostItem) then return 0 end
    local shop = ns.db.crates and ns.db.crates.shop
    if not shop then return 0 end
    local vendor = UnitName and UnitName("npc") or nil
    local n = 0
    for i = 1, tonumber(safe(GetMerchantNumItems())) or 0 do
        local okC, costs = pcall(GetMerchantItemCostInfo, i)
        for j = 1, (okC and tonumber(costs)) or 0 do
            local ok, _, value, link, currencyName = pcall(GetMerchantItemCostItem, i, j)
            if ok and currencyName == CV.FAVOR and tonumber(value) then
                if type(link) == "string" then
                    local cid = tonumber(link:match("currency:(%d+)"))
                    if cid then ns.db.crates.favorId = cid end
                end
                local okL, itemLink = pcall(GetMerchantItemLink, i)
                local id = okL and type(itemLink) == "string" and tonumber(itemLink:match("item:(%d+)"))
                if id then
                    local lines
                    if C_TooltipInfo and C_TooltipInfo.GetMerchantItem then
                        local okT, data = pcall(C_TooltipInfo.GetMerchantItem, i)
                        if okT and type(data) == "table" and type(data.lines) == "table" then
                            lines = {}
                            for _, l in ipairs(data.lines) do lines[#lines + 1] = { left = l.leftText } end
                        end
                    end
                    if not lines and ns.gear and ns.gear.TooltipLines then
                        local okG, g = pcall(ns.gear.TooltipLines, ns.gear, itemLink)
                        lines = okG and g or nil
                    end
                    local prof, skill, standing = CV.Requires(lines)
                    shop[id] = { name = itemLink:match("%[(.-)%]"), cost = tonumber(value), prof = prof, skill = skill,
                        standing = standing, vendor = vendor, at = time() }
                    n = n + 1
                end
            end
        end
    end
    if n > 0 then
        wantAt = -10
        ns:Log("crates", string.format("read %d thing(s) sold for %s at %s", n, CV.FAVOR, tostring(vendor)))
    end
    return n
end
ns:On("MERCHANT_SHOW", function() C_Timer.After(0.4, function() pcall(CV.ReadShop) end) end)

-- What a hand-in pays: the quest window's required items (QUEST_PROGRESS) and its rewards (QUEST_COMPLETE),
-- kept for each item it took once the quest is handed in.
local took, reward
ns:On("QUEST_PROGRESS", function()
    took = {}
    local okN, n = pcall(GetNumQuestItems)
    for i = 1, (okN and tonumber(n)) or 0 do
        local okI, name = pcall(GetQuestItemInfo, "required", i)
        local okL, link = pcall(GetQuestItemLink, "required", i)
        local id = okL and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id then took[#took + 1] = { id = id, name = okI and name or nil } end
    end
end)

-- The quest window's reward currencies. -> { { name, amount } }
function CV.RewardCurrencies()
    local out = {}
    local okN, n = pcall(GetNumRewardCurrencies)
    for i = 1, (okN and tonumber(n)) or 0 do
        local name, amount
        if C_QuestOffer and C_QuestOffer.GetQuestRewardCurrencyInfo then
            local ok, t = pcall(C_QuestOffer.GetQuestRewardCurrencyInfo, "reward", i)
            if ok and type(t) == "table" then name, amount = t.name, t.totalRewardAmount or t.baseRewardAmount end
        end
        if not name and GetQuestCurrencyInfo then
            local ok, nm, _, amt = pcall(GetQuestCurrencyInfo, "reward", i)
            if ok then name, amount = nm, amt end
        end
        if name then out[#out + 1] = { name = name, amount = tonumber(amount) } end
    end
    return out
end

ns:On("QUEST_COMPLETE", function()
    local favor
    for _, c in ipairs(CV.RewardCurrencies()) do
        if c.name == CV.FAVOR then favor = c.amount end
    end
    local okM, m = pcall(GetRewardMoney)
    reward = (favor and took and #took > 0) and { favor = favor, money = okM and tonumber(m) or 0, took = took, at = GetTime() } or nil
    if favor then ns:Log("crates", string.format("hand-in offers %d %s and %s", favor, CV.FAVOR, money(okM and m or 0))) end
end)

ns:On("QUEST_TURNED_IN", function(questID)
    local r = reward
    reward = nil
    if not (r and GetTime() - r.at < 300) then return end
    local pay = ns.db.crates and ns.db.crates.pay
    if not pay then return end
    for _, it in ipairs(r.took) do
        local old = pay[it.id]
        pay[it.id] = { favor = r.favor, money = r.money, name = it.name, q = questID, n = ((old and old.n) or 0) + 1, at = time() }
        ns:Log("crates", string.format("learned: handing in %s [%d] pays %d %s and %s", tostring(it.name), it.id, r.favor, CV.FAVOR, money(r.money)))
    end
    wantAt = -10
    if ns.crates and ns.crates.Forget then ns.crates.Forget() end
end)

-- What filling a crate makes: the bags before and after.
local counts
local function bagCounts()
    local D = ns.disposition
    local out = {}
    if not (D and D.EachBagItem) then return out end
    D:EachBagItem(function(bag, slot, link)
        local id = tonumber(link:match("item:(%d+)"))
        local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
        if id then out[id] = (out[id] or 0) + ((type(info) == "table" and tonumber(safe(info.stackCount))) or 1) end
    end)
    return out
end
ns:On("BAG_UPDATE_DELAYED", function()
    local CR, D = ns.crates, ns.disposition
    if not (CR and CR.Kind and D and D.EachBagItem) then return end
    local now = bagCounts()
    local before = counts
    counts = now
    if not before then return end
    local ids = {}
    D:EachBagItem(function(_, _, link)
        if CR.Kind(link:match("%[(.-)%]")) == "fill" then ids[tonumber(link:match("item:(%d+)"))] = true end
    end)
    for id in pairs(ns.db.crates and ns.db.crates.info or {}) do ids[id] = true end
    local sealed, crate = CV.SealedFrom(before, now, ids)
    if sealed and crate and before[crate] and ns.db.crates.sealedOf then
        if ns.db.crates.sealedOf[crate] ~= sealed then
            ns.db.crates.sealedOf[crate] = sealed
            ns:Log("crates", string.format("learned: filling [%d] made [%d]", crate, sealed))
        end
    end
end)

-------------------------------------------------------------------------------
-- The setting, and the diagnostics
-------------------------------------------------------------------------------

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", topic = "bags", label = "Fill every Waylaid Crate you have spare materials for",
        tip = "Off (Flow's way): a crate is filled only for a quest that wants crates, or for Merchant's Favor you'd spend "
            .. "on recipes for your professions, and the cheapest crates go first; the rest are sold empty at the auction house "
            .. "when they fetch something. On: any crate is filled when you carry its materials spare, whatever its Favor costs.",
        get = CV.Spare, set = function(on) ns.db.crates = ns.db.crates or {}; ns.db.crates.fillSpare = on and true or nil
            if ns.crates and ns.crates.Forget then ns.crates.Forget() end
            if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end end }
end

function CV.Lines()
    local out = {}
    local held, heldWhy = CV.FavorHeld()
    out[#out + 1] = held and string.format("  %s held: %d (from %s)", CV.FAVOR, held, heldWhy)
        or string.format("  %s held: not read (%s)", CV.FAVOR, tostring(heldWhy))
    local s, sWhy = CV.Standing()
    out[#out + 1] = s and string.format("  supply faction: %s, %s %s/%s", s.name, tostring(s.label), tostring(s.value), tostring(s.top))
        or ("  supply faction: not read (" .. tostring(sWhy) .. ")")
    local w = CV.Wanted()
    out[#out + 1] = string.format("  %s wanted: %d (%s)", CV.FAVOR, w.want, w.why)
    for _, r in ipairs(w.rec.list) do
        out[#out + 1] = string.format("    %s [%d]: %d, %s %s%s", tostring(r.name), r.id, r.cost, tostring(r.prof), tostring(r.skill),
            r.standing and (", " .. r.standing) or "")
    end
    local need = ns.db.crateValue and ns.db.crateValue.need or {}
    for fam, q in pairs(need) do out[#out + 1] = string.format("  crates a quest wants: %d %s (%s)", q.n, fam, tostring(q.title)) end
    out[#out + 1] = "  fill every crate with spare materials (setting): " .. tostring(CV.Spare())
    local c = ns.db.crates or {}
    local nShop = 0
    for _ in pairs(c.shop or {}) do nShop = nShop + 1 end
    out[#out + 1] = string.format("  sold for %s, read from vendors: %d thing(s)", CV.FAVOR, nShop)
    for sid, p in pairs(c.pay or {}) do
        out[#out + 1] = string.format("  a hand-in of %s [%d] paid %s %s and %s (%d time(s))", tostring(p.name), sid, tostring(p.favor), CV.FAVOR, money(p.money), p.n or 1)
    end
    for cid, sid in pairs(c.sealedOf or {}) do
        local i = c.info and c.info[cid]
        out[#out + 1] = string.format("  filling %s [%d] made [%d]", tostring(i and i.name), cid, sid)
    end
    if not next(c.pay or {}) then out[#out + 1] = "  what a hand-in pays: not learned yet (learned at your next hand-in at the supply camp)" end
    for _, e in ipairs(CV.last or {}) do
        local p = e.value or {}
        out[#out + 1] = string.format("  %s [%d] %s: sale %s, listed %s, fill %s, pays %s, cost %s, a Favor %s: %s", tostring(e.name), e.id,
            tostring(p.act), p.sale and money(p.sale) or "?", e.listed and money(e.listed) or "?",
            e.fill and string.format("%d %s %s", e.fill.bundle.n, e.fill.bundle.name, money(e.fill.cost)) or "?",
            e.pay and string.format("%s Favor %s (%s)", tostring(e.pay.favor), money(e.pay.money), e.pay.how) or "?",
            p.cost and money(p.cost) or "?", p.per and money(p.per) or "?", tostring(e.reason))
    end
    return out
end
