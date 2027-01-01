-- Self-tests for 26.53.180: the one arrow says which spec it's for (ns:UpgradeArrow, Gear/SpecBadge.lua): plain for the spec
-- you play, another kept spec's icon beside it, on a quest's rewards, a loot roll, what you can make and Flow Improvements.
local _, ns = ...
local with = ns.tests.With
local function as(role, fn) with(ns, "LevelingRole", function() return role end, fn) end

local holder   -- (made once: a test may not make a new frame every run)
local function host()
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(240, 50); holder:Hide()
        holder.Icon = holder:CreateTexture(nil, "ARTWORK")
        holder.Icon:SetSize(39, 39); holder.Icon:SetPoint("LEFT")
        holder.one = ns:UpgradeArrow(holder, 22)
        holder.one:SetPoint("TOPLEFT", -4, 4)
        holder.roll = CreateFrame("Frame", nil, UIParent)
        holder.roll:SetSize(240, 50); holder.roll:Hide()
        holder.roll.IconFrame = CreateFrame("Button", nil, holder.roll)
        holder.roll.IconFrame:SetSize(36, 36); holder.roll.IconFrame:SetPoint("LEFT", 6, 0)
    end
    return holder
end

ns:Register("test", "upgrade arrow: plain for the spec you play, another spec's icon beside it", function(t)
    t:eq(ns.ArrowNames("dps", "dps"), nil, "yours: nothing to name")
    t:eq(ns.ArrowNames("tank", "dps"), "tank", "another: that one")
    t:eq(ns.ArrowNames(nil, "dps"), nil, "no upgrade: nothing")
    local a = host().one
    for _, main in ipairs(ns.roles.LIST) do
        as(main, function()
            for _, role in ipairs(ns.roles.LIST) do
                local named = a:Set(role)
                t:ok(a:IsShown() and named == (role ~= main), main .. " played, for " .. role .. ": the arrow, and the icon only for another")
                t:eq(a.spec ~= nil and a.spec:IsShown() or false, role ~= main, main .. ", " .. role .. ": seen so")
            end
            t:ok(a:Set(nil) == false and not a:IsShown(), main .. ": no upgrade, no arrow")
        end)
    end
    t:near(a.spec:GetWidth(), 13, 0.5, "the icon: smaller than the arrow, still to be told apart")
    t:ok(not a:IsMouseEnabled(), "it takes no clicks")
    local plain, other = ns.UpgradeMark("dps", "dps"), ns.UpgradeMark("tank", "dps")
    t:ok(plain:find("|A:", 1, true) == 1 and not plain:find("|T", 1, true), "in a line: the arrow alone for yours")
    t:eq(other, plain:sub(1, -2) .. ns:RoleIcon("tank", 12) .. " ", "and the spec's icon after it for another")
    t:eq(ns.UpgradeMark(nil, "dps"), "", "no spec: nothing")
end)

ns:Register("test", "click: a quest's reward and a loot roll name the other spec by its icon", function(t)
    local h, Q, L = host(), ns.questRewards, ns.rollHint
    local function choice(dps, tank, price) return { canUse = true, diffs = { dps = dps, heal = 0, tank = tank }, item = { sellPrice = price or 1 } } end
    as("dps", function()
        local kept = { "dps", "tank" }
        local m = Q.Paint(h, Q.Decide({ choice(3, 9), choice(0, 0) }, kept, 2), 1)
        t:ok(m.best:IsShown() and not m.best.names and m.specs:IsShown(), "better for yours and for Bear: yours, so the plain arrow")
        m = Q.Paint(h, Q.Decide({ choice(0, 4), choice(0, 0) }, kept, 2), 1)
        t:ok(m.best:IsShown() and m.best.names == "tank" and m.best.spec:IsShown() and not m.coin:IsShown(), "only for Bear: Bear's icon beside it")
        m = Q.Paint(h, Q.Decide({ choice(0, 4), choice(0, 0) }, kept, 2), 2)
        t:ok(not m.best:IsShown() and not m.coin:IsShown(), "the other reward: neither")
        m = Q.Paint(h, Q.Decide({ choice(0, 4, 9), choice(0, 0) }, { "dps" }, 2), 1)
        t:ok(not m.best:IsShown() and m.coin:IsShown(), "Bear not kept: the coin, as before")

        local cmp = choice(0, 4)
        local v = L.Verdict(cmp, kept)
        t:eq(v.role, "tank", "the roll's verdict knows the spec")
        local o = L.Paint(h.roll, v, "need", cmp)
        t:ok(o.arrow:IsShown() and o.arrow.names == "tank" and o.gain:GetText() ~= "+4.0", "a roll for Bear: its icon where the figure was")
        t:ok(v.text:find("+4.0 for ", 1, true) ~= nil, "which the line over the window says: " .. v.text)
        cmp = choice(2, 4)
        o = L.Paint(h.roll, L.Verdict(cmp, kept), "need", cmp)
        t:ok(not o.arrow.names and o.gain:GetText() == "+2.0", "for yours: plain, with the figure as before")
        o = L.Paint(h.roll, L.Verdict(choice(-1, 0), kept), "sell", cmp)
        t:ok(not o.arrow:IsShown() and o.gain:GetText() ~= "+2.0", "no upgrade: no arrow")
    end)
end)

ns:Register("test", "upgrade arrow: what you can make and Flow Improvements have the same one", function(t)
    as("dps", function()
        local lines = ns.craftHint.UpgradeLines({ { recipe = "Belt", role = "tank", tag = "+3 Tank", missing = { "2 Hides" } }, { recipe = "Cap", role = "dps", tag = "+1 DPS", missing = {} },
            { recipe = "Old", tag = "+1 DPS", missing = {} } })
        t:eq(lines[1], ns.UpgradeMark("tank") .. "Belt (+3 Tank): needs 2 Hides", "one for Bear")
        t:eq(lines[2]:sub(1, #ns.UpgradeMark("dps")), ns.UpgradeMark("dps"), "one for you")
        t:ok(lines[3]:sub(1, 3) == "Old", "spec not known: no arrow")
        local A = ns.advisor
        t:eq(A.ItemText({ text = "Equip X", arrow = "dps" }), ns.UpgradeMark("dps") .. "Equip X", "Flow Improvements: before the words")
        t:eq(A.ItemText({ text = "Train 2 spells" }), "Train 2 spells", "other advice as it was")
        t:eq(A.KeyOf({ source = "gear", text = "Equip X", arrow = "dps" }), A.KeyOf({ source = "gear", text = "Equip X" }), "what you hid stays hidden")
    end)
    for _, row in ipairs(ns.sellNotWear.Rows()) do t:runs("a row of yours", ns.sellNotWear.RowText, row) end
end)
