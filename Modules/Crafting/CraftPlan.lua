-- Flow Crafting Plan (0.35.458): your crafting professions in the order to
-- work on them, each as steps from your skill to where it should be at your
-- level, with what each step takes and whether what you've saved covers it.
--
-- "Can we have that drive a grouping of: well, you hit this benchmark, you
-- have these items, so now we can go do cooking from level X to level Y
-- because you now have these items from these things that you've been saving.
-- And then we clear what's in the bank. So like a planned order of execution."
--
-- The steps are the skill plan's own (SP._simulate: the guide's path from your
-- skill to the target, recipe by recipe). This file sets what you have (bags
-- and bank) against them, in order, so nothing is counted twice, and sorts the
-- professions: one whose next step you can make now comes first.
-- What the steps and the rest of the guide don't need is sold as you go
-- (Items/KeepAmount.lua); that is the "clear what's in the bank" part.

local _, ns = ...
local CP = {}
ns.craftPlan = CP

CP.ROWS = 18

-- Pure: a guide's steps as stages, with your stock set against them in order.
--   order: steps in the order they're used; crafts[step] = how many;
--   spans[step] = { from, to } skill; stock: { [itemID] = count } (used up
--   here); known(recipe) -> you know it; held(recipe item) -> you own it (26.53.135), learned or not
-- -> { { recipe, from, to, crafts, can, known, held, mats = { { id, need, have, short } } } }
function CP.Stages(order, crafts, spans, stock, known, held)
    local out = {}
    for _, s in ipairs(order or {}) do
        local n = math.ceil((crafts and crafts[s]) or 0)
        local span = spans and spans[s] or {}
        local st = { recipe = s.recipe, from = span[1], to = span[2], crafts = n, can = n, mats = {},
                     known = (not known) or known(s.recipe) or false, learn = s.learn, recipeItem = s.recipeItem }
        if not st.known and s.recipeItem and held and held(s.recipeItem) then st.held = true end
        local ids = {}
        for id in pairs(s.mats or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local q = s.mats[id]
            local need = n * q
            local have = math.min(need, stock[id] or 0)
            stock[id] = (stock[id] or 0) - have
            st.can = math.min(st.can, q > 0 and math.floor(have / q) or n)
            st.mats[#st.mats + 1] = { id = id, need = need, have = have, short = need - have }
        end
        if n > 0 then out[#out + 1] = st end
    end
    return out
end

-- Pure: where a stage stands: "learn" (you don't know the recipe), "ready"
-- (all of it can be made), "part" (some of it), "short" (none of it).
function CP.Status(st)
    if not st.known then return "learn" end
    if st.can >= st.crafts then return "ready" end
    if st.can > 0 then return "part" end
    return "short"
end

-- Pure: the professions in the order to work on them: one whose next step
-- can be made now, then one that can be made in part, then the rest; by name.
--   plans: { { prof, rank, target, stages, note } }
CP.RANK = { ready = 1, part = 2, short = 3, learn = 4 }
function CP.Order(plans)
    local function key(p)
        local first = p.stages and p.stages[1]
        return first and CP.RANK[CP.Status(first)] or 5
    end
    table.sort(plans, function(a, b)
        local ka, kb = key(a), key(b)
        if ka ~= kb then return ka < kb end
        return tostring(a.prof) < tostring(b.prof)
    end)
    return plans
end

-- Pure: one stage as a line. name(itemID) -> its name.
function CP.StageLine(st, name, hint)
    local function mats(short)
        local parts = {}
        for _, m in ipairs(st.mats) do
            local n = short and m.short or m.need
            if n > 0 then parts[#parts + 1] = string.format("%d %s", n, tostring(name and name(m.id) or ns.itemName.InStep(m.id, true))) end
        end
        return table.concat(parts, ", ")
    end
    local span = (st.from and st.to) and string.format("%d to %d: ", st.from, st.to) or ""
    local what = string.format("%s%d x %s", span, st.crafts, tostring(st.recipe))
    local status = CP.Status(st)
    if status == "learn" then
        return string.format("   |cff999999Learn first:|r %s%s%s", what,
            st.learn and string.format(" (from skill %d)", st.learn) or "",
            hint and (": " .. hint) or "")
    elseif status == "ready" then
        return string.format("   |cff33e64dReady:|r %s (%s)", what, mats(false))
    elseif status == "part" then
        return string.format("   |cffffd100%d ready:|r %s; still short %s", st.can, what, mats(true))
    end
    return string.format("   |cffff9933Short:|r %s; needs %s", what, mats(true))
end

-- Pure: every line of the plan, and how many professions have a step ready.
function CP.Lines(plans, name)
    local out, ready = {}, 0
    for i, p in ipairs(plans or {}) do
        local head = string.format("|cffffd100%d. %s|r", i, tostring(p.prof))
        if p.note then
            out[#out + 1] = head .. "  |cff999999" .. p.note .. "|r"
        else
            out[#out + 1] = string.format("%s  %d to %d", head, p.rank or 0, p.target or 0)
            for _, st in ipairs(p.stages or {}) do
                -- Where a recipe you don't know comes from, when a trainer showed it (RecipeSources.lua).
                local hint = st.held and "you have the recipe"
                    or (not st.known) and ns.recipeSources and ns.recipeSources.LearnHint(p.prof, st.recipe) or nil
                out[#out + 1] = CP.StageLine(st, name, hint)
            end
            local first = p.stages and p.stages[1]
            if first and (CP.Status(first) == "ready" or CP.Status(first) == "part") then ready = ready + 1 end
        end
    end
    return out, ready
end

-- Pure: the line above them.
function CP.Note(n, ready)
    if (n or 0) == 0 then return "No crafting profession with a levelling guide yet." end
    local first = (ready or 0) > 0 and string.format("%d of them can be worked on now with what you've saved (bags and bank).", ready)
        or "None can be worked on yet with what you've saved."
    return first .. " In order, top first. What these steps and the rest of each guide don't need is sold as you go."
end

-- Do you own a recipe's item: in your bags, your bank, your mailbox or on its way by mail? ("flow still seems to tell me to
-- get the manual", 31 Dec: it lay in the bags, waiting for First Aid 210.)
function CP.HoldsRecipe(id)
    local h = ns.buyLog.Held(id, ns.itemName.Known(id))
    return h.bags + h.bank + h.mail + h.coming > 0
end

-- Your plans now.
function CP.Plans()
    local SP, A = ns.skillPlan, ns.api
    local plans = {}
    if not (SP and SP._simulate and A and A.Professions) then return plans end
    local level = UnitLevel and UnitLevel("player") or 1
    for _, p in ipairs(A.Professions() or {}) do
        local g = ns:Get("profGuide", p.name)
        local crafted = false
        for _, s in ipairs(g and g.steps or {}) do if s.mats and next(s.mats) then crafted = true end end
        if crafted then
            if p.unsure or not p.rank then
                plans[#plans + 1] = { prof = p.name, note = "the game isn't reporting your skill right now" }
            else
                local target = SP.Pace(p.name, level) or p.rank
                if (p.max or 0) > 0 then target = math.min(target, p.max) end
                if p.rank >= target then
                    plans[#plans + 1] = { prof = p.name, note = string.format("%d: where it should be at level %d", p.rank, level) }
                else
                    -- What you have: bags and bank, for every material of the guide.
                    local stock = {}
                    for _, s in ipairs(g.steps) do
                        for id in pairs(s.mats or {}) do
                            if stock[id] == nil then stock[id] = ns.shopAhead.Bags(id) + ns.shopAhead.Bank(id) end   -- (not what a step of the route hands in)
                        end
                    end
                    local have = {}
                    for id, n in pairs(stock) do have[id] = n end
                    local ok, crafts, order, _, spans = pcall(SP._simulate, p.name, g.steps, p.rank, target, have)
                    if ok and type(order) == "table" then
                        local known = ns.recipes and ns.recipes:Known(p.name) or nil
                        plans[#plans + 1] = { prof = p.name, rank = p.rank, target = target,
                            stages = CP.Stages(order, crafts, spans, stock, known and function(r) return known[r] ~= nil end or nil, CP.HoldsRecipe) }
                    end
                end
            end
        end
    end
    return CP.Order(plans)
end

-- (26.53.128: "Buy 1 item 16113 at the auction house": it asked the game alone, while Flow's own guide has the name.)
local function itemName(id) return ns.itemName.InStep(id, true) end

-------------------------------------------------------------------------------
-- What to buy for the next steps (0.35.474)
-------------------------------------------------------------------------------
-- "If we are building a plan ... we know that we need this many Peacebloom for
-- these meals because they're going to be the cheapest resources, and we can
-- get these things off of the auction house ... and try to help the user put
-- together the optimal flow through not just the quest but also with these
-- professions."
-- The plan above says what each step is short of. This adds what that would
-- cost at the auction house, across all your professions at once, and puts
-- the purchase on your route when it's cheap:
--   * the next step of each profession (the first you know the recipe for)
--     is looked at; what it's short of is added up per material, so a thing
--     two professions want is bought once, for both;
--   * the price is the one Flow last saw at an auction house (none seen: it's
--     listed, with no price, and not bought);
--   * what fits in CP.BUY_SHARE of your gold, cheapest first, becomes a step
--     "Buy 12 Strider Meat at the auction house (about 9s)". The Buy view of
--     Flow Auctions then has a button for it. The rest stays on the list with
--     why it isn't bought ("more than a fifth of your gold").
-- The skill plan's own steps (kill for it, buy from a vendor) stay as they
-- are: buying is offered beside them, and what you buy they no longer ask for.
CP.BUY_SHARE = 0.2
CP.FAST_SHARE = 0.9   -- (0.35.1026: a profession on "Level it fast")

-- Pure: what the next step of each profession is short of, per material.
--   plans: CP.Plans's; price(itemID) -> copper each or nil
--   -> { { id, need, price, cost, profs = { name } } }, cheapest first (no price last)
--   whole(prof) (0.35.1026, optional): true for a profession on "Level it fast" (ProfChoice.lua): every
--   stage of its path is bought for, not only the next, and a recipe sold as an item is bought too.
function CP.Shopping(plans, price, whole)
    local by, out = {}, {}
    local function want(id, n, prof, recipe, learn)
        local row = by[id]
        if not row then
            row = { id = id, need = 0, profs = {} }
            by[id] = row
            out[#out + 1] = row
        end
        row.need = row.need + n
        row.recipe, row.learn = row.recipe or recipe, row.learn or learn
        local seen = false
        for _, x in ipairs(row.profs) do if x == prof then seen = true end end
        if not seen then row.profs[#row.profs + 1] = prof end
    end
    for _, p in ipairs(plans or {}) do
        local stages = {}
        if whole and whole(p.prof) then
            stages = p.stages or {}
        else
            for _, s in ipairs(p.stages or {}) do
                if s.known then stages[1] = s break end   -- (a recipe you don't know yet can't be made: its materials can wait)
            end
        end
        for _, st in ipairs(stages) do
            if not st.known and st.recipeItem and not st.held then want(st.recipeItem, 1, p.prof, st.recipe, st.learn) end
            for _, m in ipairs(st.mats or {}) do
                if (m.short or 0) > 0 then want(m.id, m.short, p.prof) end
            end
        end
    end
    for _, row in ipairs(out) do
        local each = price and price(row.id) or nil
        if type(each) == "number" and each > 0 then
            row.price, row.cost = each, math.ceil(each * row.need)
        end
    end
    table.sort(out, function(a, b)
        if (a.cost ~= nil) ~= (b.cost ~= nil) then return a.cost ~= nil end
        if a.cost and b.cost and a.cost ~= b.cost then return a.cost < b.cost end
        return a.id < b.id
    end)
    return out
end

-- Pure: is the vendor's price as good as the auction house's? (No auction
-- price seen: yes, the vendor's is the one Flow knows.)
function CP.VendorBeats(vendorEach, auctionEach)
    if type(vendorEach) ~= "number" or vendorEach <= 0 then return false end
    return type(auctionEach) ~= "number" or vendorEach <= auctionEach
end


-- Pure: which of them to buy with `money` copper: cheapest first while it
-- fits in `share` of it. Sets row.buy = true, or row.why (why not).
function CP.Budget(rows, money, share)
    local left = math.floor((money or 0) * (share or CP.BUY_SHARE))
    local total = 0
    for _, row in ipairs(rows or {}) do
        row.buy, row.why = nil, nil
        if row.vendor and CP.VendorBeats(row.vendor, row.price) then
            -- (0.35.482) "I thought I could buy those at a vendor": no trip to the
            -- auction house for what a vendor sells for the same or less.
            row.why = "a vendor sells it for less"
        elseif not row.cost then
            row.why = "no price seen at an auction house yet"
        elseif row.cost <= left then
            row.buy = true
            left = left - row.cost
            total = total + row.cost
        else
            row.why = (share or CP.BUY_SHARE) >= 0.5 and "more than you have together with the rest"
                or "more than a fifth of your gold together with the rest"
        end
    end
    return rows, total
end

-- Pure: the list's lines.
function CP.ShopLines(rows, name, money)
    money = money or ns.Money
    local out, ids = {}, {}
    if #(rows or {}) == 0 then return out, ids end
    out[#out + 1] = "|cff66ccffTo buy for the next steps|r  |cff999999(auction house, at the price Flow last saw)|r"
    for _, r in ipairs(rows) do
        local what = string.format("%d %s", r.need, tostring(name and name(r.id) or ns.itemName.InStep(r.id, true)))
        local forWhom = table.concat(r.profs or {}, ", ")
        if r.buy then
            out[#out + 1] = string.format("   |cff33e64dOn your route:|r %s for %s, about %s", what, forWhom, money(r.cost))
        elseif r.cost then
            out[#out + 1] = string.format("   |cffff9933Not yet:|r %s for %s, about %s (%s)", what, forWhom, money(r.cost), tostring(r.why))
        else
            out[#out + 1] = string.format("   |cff999999No price:|r %s for %s (%s)", what, forWhom, tostring(r.why))
        end
        ids[#out] = r.id
    end
    return out, ids
end

-- Your shopping list now.
function CP.ShoppingNow(plans)
    local PC = ns.profChoice
    local rows = CP.Shopping(plans or CP.Plans(), ns.buyWays.Prices(), PC and PC.IsFast)
    -- What a vendor sells it for (Guides.lua's item sources).
    for _, row in ipairs(rows) do
        local src = ns:Get("itemSource", row.id)
        if type(src) == "table" and src.vendor and type(src.price) == "number" then row.vendor = src.price end
    end
    -- (0.35.1026) A profession on "Level it fast": you mean to spend, so most of your gold, not a fifth.
    -- Each buy is still a step with its price: the route waits until you can pay it.
    return CP.Budget(rows, GetMoney and GetMoney() or 0, (PC and PC.AnyFast()) and CP.FAST_SHARE or CP.BUY_SHARE)
end

-- Pure: the steps. rows: the shopping list's to buy; optional: only when it's on your way.
function CP.BuyGoals(rows, points, nameOf, money, optional)
    local goals = {}
    for _, r in ipairs(rows or {}) do
        local name = nameOf(r.id)
        local function words(n, cost) return string.format("Buy %d %s at the auction house (about %s)", n, name, money(cost or 0)) end
        local g = {
            key = "craftbuy:" .. r.id, item = r.id, kind = "buy", optional = optional,
            weight = 1.2, points = points, cost = r.cost, profs = r.profs,
            -- (26.52.30) What it buys (BuySteps.lua): Flow Auctions lists it by this. (need: your bags and bank are off it already.)
            buys = { item = r.id, name = name, need = r.need, price = r.price, from = "ah", bank = "counted", same = "craft", words = words,
                     profs = r.profs or {}, learn = r.learn },
            -- (26.52.4) What you buy for the plan is kept for it (Items/RouteKeep.lua).
            keeps = { id = r.id, count = r.need, reason = "bought for your crafting plan (" .. table.concat(r.profs or {}, " and ") .. ")" },
            title = "Flow Crafting Plan",
            because = string.format("Your crafting plan for %s is short of it.", table.concat(r.profs or {}, " and ")),
            text = words(r.need, r.cost),
            details = { string.format("For %s: the next step of your crafting plan is short of it.", table.concat(r.profs or {}, " and ")),
                        string.format("About %s each when Flow last looked. The price there changes, so look before you buy.", money(math.floor(r.price or 0))),
                        "Only on the route when an auction house is roughly on your way. If Flow also has you loot or buy it elsewhere, either will do." },
        }

        goals[#goals + 1] = g
    end
    return goals
end
-- Pure: do your bags hold another number of something these steps buy than when they were made?
function CP.BagsMoved(goals, countOf)
    for _, g in ipairs(goals or {}) do if g.bagsAt and countOf(g.item) ~= g.bagsAt then return true end end
    return false
end
local function bagCount(id) return ns.api.Count and ns.api.Count(id) or 0 end

-- The auctioneers on this continent, nearest first, without one whose place a banker takes now and then (Banker.lua).
-- everywhere (26.53.198): on the other continents too.
function CP.HousePoints(everywhere)
    local S, B = ns.services, ns.banker
    if not (S and S.All) then return {} end
    local okA, auctioneers = pcall(S.All, S, "auction", everywhere and 60 or 20, everywhere)
    local okB, bankers = pcall(S.All, S, "bank", everywhere and 60 or 20, everywhere)
    local points = {}
    for _, a in ipairs(okA and auctioneers or {}) do
        if not (B and B.TakesTurns and B.TakesTurns(a, okB and bankers or {})) then
            points[#points + 1] = { map = a.map, x = a.x, y = a.y, npc = a.name }
        end
    end
    return points
end

-- On the route: a step at an auction house for each thing to buy. (Weighed against a vendor in Nav/BuyWays.lua.)
-- (CP.buys: the last answer, a new table each time, so a self-test's is dropped after it: the testAside below.)
CP.buys = { at = -100, goals = nil }
ns:Register("testAside", "what the plan buys", { of = function() return CP end, keep = { "buys" } })
ns:Register("navGoal", "craftbuy", {
    collect = function()
        local now = GetTime()
        -- (26.52.30) Not once your bags hold more (or less) of what they buy: "Buy 5" stayed up to 10 s after you had them.
        if now - CP.buys.at < 10 and not CP.BagsMoved(CP.buys.goals, bagCount) then return CP.buys.goals end
        local buys = { at = now, goals = nil }
        CP.buys = buys
        if not ns.auction then return nil end
        local okR, rows = pcall(CP.ShoppingNow)
        if not okR then return nil end
        local buy = {}
        -- (0.35.1025) Only for a profession you chose "Level it fast" for (ProfChoice.lua).
        local PC = ns.profChoice
        for _, r in ipairs(rows) do if r.buy and (not PC or PC.AnyFast(r.profs)) then buy[#buy + 1] = r end end
        if #buy == 0 then return nil end
        local points = CP.HousePoints()
        if #points == 0 then return nil end
        local money = ns.auction.Money or ns.Money
        -- (In professions mode, ProfFocus.lua, buying is part of the plan: not only when it's on the way.)
        local goals = CP.BuyGoals(buy, points, itemName, money, not (ns.profFocus and ns.profFocus.On()) or nil)
        for _, g in ipairs(goals) do g.bagsAt = bagCount(g.item) end
        buys.goals = goals
        return goals
    end,
})

-------------------------------------------------------------------------------
-- The window
-------------------------------------------------------------------------------
local frame
local function build()
    local f = CreateFrame("Frame", "FlowCraftingPlan", UIParent)
    f:SetSize(460, 96 + CP.ROWS * 15)
    f:SetFrameStrata("DIALOG")
    f:SetPoint("CENTER", 0, 40)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.05, 0.05, 0.08, 0.94)
    f.head = ns.theme:TitleBar(f, "Flow Crafting Plan", "Interface\\Icons\\INV_Misc_Note_01")
    f:EnableMouse(true)
    ns.db.prof = ns.db.prof or {}
    local p = ns.db.prof.planPoint
    if p then f:ClearAllPoints(); f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) end
    ns:MakeMovable(f, ns.PointIn(function() return ns.db.prof end, "planPoint"), true)
    tinsert(UISpecialFrames, "FlowCraftingPlan")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -30)
    f.note:SetPoint("TOPRIGHT", -10, -30)
    f.note:SetJustifyH("LEFT")
    f.rows, f.hits = {}, {}
    for i = 1, CP.ROWS do
        local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -8 - (i - 1) * 15)
        r:SetPoint("TOPRIGHT", f.note, "BOTTOMRIGHT", 0, -8 - (i - 1) * 15)
        r:SetJustifyH("LEFT")
        r:SetWordWrap(false)
        f.rows[i] = r
        -- (26.52.68) A line of the shopping list is one item: point at it for its tooltip, click (Alt or not) for its price chart.
        local hit = CreateFrame("Button", nil, f)
        hit:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 1); hit:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, -1)
        hit.hl = hit:CreateTexture(nil, "HIGHLIGHT")
        hit.hl:SetAllPoints(); hit.hl:SetColorTexture(1, 1, 1, 0.08)
        hit:SetScript("OnClick", function(self) if self.id then ns.priceChart:Show(self.id) end end)
        hit:SetScript("OnEnter", function(self)
            if not self.id then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            if GameTooltip.SetItemByID then GameTooltip:SetItemByID(self.id) end
            GameTooltip:AddLine("Click: its price over time (Flow Prices)", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
        ns.priceChart.AltClick(hit, function(self) return self.id end)
        hit:Hide()
        f.hits[i] = hit
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) CP:Scroll(delta) end)
    f:Hide()
    return f
end

CP.offset = 0
function CP:Fill()
    if not frame then return end
    local ok, plans = pcall(CP.Plans)
    if not ok then plans = {} end
    local lines, ready = CP.Lines(plans, itemName)
    -- What the next steps are short of, and what that costs (0.35.474).
    local okS, shop = pcall(CP.ShoppingNow, plans)
    local buy, buyIds = CP.ShopLines(okS and shop or {}, itemName, ns.auction and ns.auction.Money or nil)
    local before = #lines   -- (the shopping list's lines come after these)
    for _, l in ipairs(buy) do lines[#lines + 1] = l end
    frame.note:SetText(CP.Note(#plans, ready))
    local maxOff = math.max(0, #lines - CP.ROWS)
    CP.offset = math.max(0, math.min(CP.offset or 0, maxOff))
    for i = 1, CP.ROWS do
        local text = lines[CP.offset + i] or ""
        local id = buyIds[CP.offset + i - before]
        if i == CP.ROWS and CP.offset + i < #lines then
            text, id = string.format("|cff999999... and %d more (scroll)|r", #lines - CP.offset - i + 1), nil
        end
        frame.rows[i]:SetText(text)
        frame.hits[i].id = id
        frame.hits[i]:SetShown(id ~= nil)
    end
end
function CP:Scroll(delta)
    CP.offset = math.max(0, (CP.offset or 0) - (delta or 0) * 3)
    CP:Fill()
end
function CP:Show()
    frame = frame or build()
    CP.offset = 0
    CP:Fill()
    frame:Show()
end
function CP:Toggle()
    if frame and frame:IsShown() then frame:Hide() return end
    CP:Show()
end
CP._Frame = function() return frame end
ns:Register("nameDraw", "crafting plan", function()
    CP.buys = { at = -100, goals = nil }   -- (its steps are made anew with the name)
    if frame and frame:IsShown() then CP:Fill() end
end)

-- /flow craftplan: the window; "/flow craftplan print": the lines in chat.
ns.commands.craftplan = function(arg)
    if (arg or ""):lower():find("print", 1, true) then
        local plans = CP.Plans()
        local lines, ready = CP.Lines(plans, itemName)
        ns:Print("Flow Crafting Plan: " .. CP.Note(#plans, ready))
        for _, l in ipairs(lines) do print("  " .. l) end
        local okS, shop = pcall(CP.ShoppingNow, plans)
        for _, l in ipairs((CP.ShopLines(okS and shop or {}, itemName, ns.auction and ns.auction.Money or nil))) do print("  " .. l) end
        return
    end
    CP:Toggle()
end

ns:Register("help", "craftplan", { order = 46, title = "Crafting plan", lines = {
    "/flow craftplan: Flow Crafting Plan: your crafting professions in the order to work on them, with what each step takes and whether what you've saved covers it.",
} })
