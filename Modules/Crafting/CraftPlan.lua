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
--   here); known(recipe) -> you know it
-- -> { { recipe, from, to, crafts, can, known, mats = { { id, need, have, short } } } }
function CP.Stages(order, crafts, spans, stock, known)
    local out = {}
    for _, s in ipairs(order or {}) do
        local n = math.ceil((crafts and crafts[s]) or 0)
        local span = spans and spans[s] or {}
        local st = { recipe = s.recipe, from = span[1], to = span[2], crafts = n, can = n, mats = {},
                     known = (not known) or known(s.recipe) or false, learn = s.learn }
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
function CP.StageLine(st, name)
    local function mats(short)
        local parts = {}
        for _, m in ipairs(st.mats) do
            local n = short and m.short or m.need
            if n > 0 then parts[#parts + 1] = string.format("%d %s", n, tostring(name and name(m.id) or ("item " .. m.id))) end
        end
        return table.concat(parts, ", ")
    end
    local span = (st.from and st.to) and string.format("%d to %d: ", st.from, st.to) or ""
    local what = string.format("%s%d x %s", span, st.crafts, tostring(st.recipe))
    local status = CP.Status(st)
    if status == "learn" then
        return string.format("   |cff999999Learn first:|r %s%s", what, st.learn and string.format(" (from skill %d)", st.learn) or "")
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
            for _, st in ipairs(p.stages or {}) do out[#out + 1] = CP.StageLine(st, name) end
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
                            if stock[id] == nil then stock[id] = (A.Count(id) or 0) + (SP.BankCount and SP.BankCount(id) or 0) end
                        end
                    end
                    local have = {}
                    for id, n in pairs(stock) do have[id] = n end
                    local ok, crafts, order, _, spans = pcall(SP._simulate, p.name, g.steps, p.rank, target, have)
                    if ok and type(order) == "table" then
                        local known = ns.recipes and ns.recipes:Known(p.name) or nil
                        plans[#plans + 1] = { prof = p.name, rank = p.rank, target = target,
                            stages = CP.Stages(order, crafts, spans, stock, known and function(r) return known[r] ~= nil end or nil) }
                    end
                end
            end
        end
    end
    return CP.Order(plans)
end

local function itemName(id)
    local ok, name = pcall(function() return ns.api.ItemInfo and ns.api.ItemInfo(id) end)
    return ok and type(name) == "string" and name or ("item " .. id)
end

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
    ns:MakeMovable(f, setmetatable({}, { __newindex = function(_, key, v)
        if key == "point" then ns.db.prof.planPoint = v end end }), true)
    tinsert(UISpecialFrames, "FlowCraftingPlan")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 10, -30)
    f.note:SetPoint("TOPRIGHT", -10, -30)
    f.note:SetJustifyH("LEFT")
    f.rows = {}
    for i = 1, CP.ROWS do
        local r = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -8 - (i - 1) * 15)
        r:SetPoint("TOPRIGHT", f.note, "BOTTOMRIGHT", 0, -8 - (i - 1) * 15)
        r:SetJustifyH("LEFT")
        r:SetWordWrap(false)
        f.rows[i] = r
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
    frame.note:SetText(CP.Note(#plans, ready))
    local maxOff = math.max(0, #lines - CP.ROWS)
    CP.offset = math.max(0, math.min(CP.offset or 0, maxOff))
    for i = 1, CP.ROWS do
        local text = lines[CP.offset + i] or ""
        if i == CP.ROWS and CP.offset + i < #lines then text = string.format("|cff999999... and %d more (scroll)|r", #lines - CP.offset - i + 1) end
        frame.rows[i]:SetText(text)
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

-- /flow craftplan: the window; "/flow craftplan print": the lines in chat.
ns.commands.craftplan = function(arg)
    if (arg or ""):lower():find("print", 1, true) then
        local plans = CP.Plans()
        local lines, ready = CP.Lines(plans, itemName)
        ns:Print("Flow Crafting Plan: " .. CP.Note(#plans, ready))
        for _, l in ipairs(lines) do print("  " .. l) end
        return
    end
    CP:Toggle()
end

ns:Register("help", "craftplan", { order = 46, title = "Crafting plan", lines = {
    "/flow craftplan: Flow Crafting Plan: your crafting professions in the order to work on them, with what each step takes and whether what you've saved covers it.",
} })
