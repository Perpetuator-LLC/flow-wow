-- On the profession window: how many to make to reach the skill that's right
-- for you, and a "Make N" button that crafts exactly that many. When the
-- skill gets there, Flow says so (stop crafting) and names your next step.
-- It shows the step the faint profession arrow points to, where each
-- material comes from (bags, bank, smelting), and a fold-out list of the
-- upgrades you could make once you have their materials.
--
-- The button crafts through the game's own crafting call (DoTradeSkill /
-- C_TradeSkillUI.CraftRecipe) from your click. It doesn't touch the game's
-- quantity box, so no Blizzard frame is tainted.

local _, ns = ...
local A = ns.api
local H = {}
ns.craftHint = H

local GOLD = "|cffffd100"
local WIDTH = 340
local GOAL_WIDTH = 260
local panel   -- under the window: what you can do (make now, cheapest, upgrades)
local goal    -- right of the window: the plan's goal (make N x, its materials, Make)
H.upgradesOpen = false   -- the upgrades fold-out is open
local made = {}        -- recipe -> crafted since Flow suggested the count

-- Which profession window is open (name), and its frame.
local function openProfession()
    local frame = (ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame)
        or (TradeSkillFrame and TradeSkillFrame:IsShown() and TradeSkillFrame)
    if not frame then return nil end
    -- (26.51.45) Recipes.lua's one reader: the base profession it fell back to read First Aid's window as Cooking.
    local prof = ns.recipes and ns.recipes.OpenName and ns.recipes.OpenName() or nil
    return prof, frame
end
H.OpenProfession = openProfession   -- (Flow Batch)

-- The plan's craft steps for a profession (from the skill planner).
function H.CraftStops(prof)
    local out = {}
    for _, g in ipairs(ns.skillPlan and ns.skillPlan.lastStops or {}) do
        if g.recipe and g.prof == prof and not g.blockedBy then out[#out + 1] = g end
    end
    return out
end

-- Which of this window's steps to show: the one the faint profession arrow
-- points to, else the first one on the profession route, else the main
-- route, else the first. `choice`: { goal }; `profPlan`, `plan`: { { goal } }.
function H.Pick(stops, choice, profPlan, plan)
    local byKey = {}
    for _, g in ipairs(stops) do if g.key then byKey[g.key] = g end end
    local cg = choice and choice.goal
    if cg and cg.key and byKey[cg.key] then return byKey[cg.key] end
    for _, list in ipairs({ profPlan or {}, plan or {} }) do
        for _, st in ipairs(list) do
            local k = st.goal and st.goal.key
            if k and byKey[k] then return byKey[k] end
        end
    end
    return stops[1]
end

-- Where each material for `left` more of a step comes from, one line each,
-- how many you can make right now from your bags, and what holds back the rest
-- (for H.NowWords: { id, name, can = how many it makes, take = SP.Stock's answer }).
-- bagsOf / bankOf(id) -> count (tests); defaults: your bags and bank.
function H.MaterialLines(g, left, bagsOf, bankOf)
    local SP = ns.skillPlan
    local reagents = g.reagents
    if not reagents then
        local known = ns.recipes and ns.recipes:Known(g.prof)
        reagents = known and known[g.recipe] and known[g.recipe].reagents
    end
    if not (SP and reagents and next(reagents)) then return {}, left end
    bagsOf, bankOf = bagsOf or ns.shopAhead.Bags, bankOf or ns.shopAhead.Bank   -- (26.53.194: not what a step of the route hands in)
    local function smeltOf(id)
        local s = ns:Get("itemSource", id)
        return s and s.smelt
    end
    local name = H._itemName
    local ids = {}
    for id in pairs(reagents) do ids[#ids + 1] = id end
    table.sort(ids)
    local st, lines, now, holds = SP.Stock(bagsOf, bankOf, smeltOf), {}, left, {}
    for _, id in ipairs(ids) do
        local q = reagents[id]
        local r = st:Take(id, q * left)
        lines[#lines + 1] = SP.SourceLine(name(id), r, r.from and name(r.from))
        local can = math.floor((bagsOf(id) or 0) / q)
        now = math.min(now, can)
        if can < left then holds[#holds + 1] = { id = id, name = name(id), can = can, take = r } end
    end
    return lines, math.max(0, now), holds
end

-- (26.53.90) "It says make 7, and then the button said make 4": why the button makes fewer than the plan, in one
-- short sentence, by the material you run out of first. Pure. now: how many the button makes; holds: H.MaterialLines'
-- third answer; sold(id): does a vendor sell it? nil when there's nothing to explain (all of them, or none: the
-- line then says "Get the materials below first").
--   "4 now; 3 more Tangy Clam Meat are in your bank."
function H.NowWords(now, left, holds, sold)
    if now <= 0 or now >= left or not (holds and holds[1]) then return nil end
    local first = holds[1]
    for _, h in ipairs(holds) do if h.can < first.can then first = h end end
    local r, parts = first.take, {}
    if r.bank > 0 then
        parts[1] = string.format("%d more %s %s in your bank", r.bank, first.name, r.bank == 1 and "is" or "are")
    end
    if r.smelt > 0 then parts[#parts + 1] = string.format("smelt %d more %s", r.smelt, first.name) end
    if r.short > 0 then
        local what = #parts > 0 and tostring(r.short) or string.format("%d more %s", r.short, first.name)
        parts[#parts + 1] = (sold and sold(first.id)) and ("buy " .. what .. " from a vendor") or (what .. " still to get")
    end
    if #parts == 0 then return nil end
    return string.format("%d now; %s%s.", now, table.concat(parts, ", "), #holds > 1 and " (all below)" or "")
end
local function soldByVendor(id)
    local S = ns.craftShort
    return (S and S.WhereNow and S.WhereNow(id)) ~= nil
end

-- The upgrades fold-out's lines: what each one still needs.
function H.UpgradeLines(list)
    local out = {}
    for _, u in ipairs(list or {}) do
        local what = u.unread and "open this window again so Flow can read all its materials"
            or ("needs " .. table.concat(u.missing or {}, ", "))
        out[#out + 1] = string.format("%s%s (%s): %s", ns.UpgradeMark(u.role), u.link or u.recipe, u.tag or "", what)
    end
    return out
end

local function itemName(id)
    local s = ns:Get("itemSource", id)
    return (s and s.name) or (A.ItemInfo and A.ItemInfo(id)) or ns.itemName.Say(id, true)
end
H._itemName = itemName

-- What one upgrade takes, for its hover text: { { text, enough } }, one per
-- material. bagsOf / bankOf(id) -> count (tests); defaults: your bags and bank.
function H.UpgradeMats(u, bagsOf, bankOf)
    local SP = ns.skillPlan
    bagsOf = bagsOf or A.Count
    bankOf = bankOf or (SP and SP.BankCount) or function() return 0 end
    local ids, out = {}, {}
    for id in pairs(u.reagents or {}) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local need, bags, bank = u.reagents[id], bagsOf(id) or 0, bankOf(id) or 0
        local text = string.format("%d x %s: you have %d", need, itemName(id), bags)
        if bank > 0 then text = text .. string.format(" (+%d in the bank)", bank) end
        out[#out + 1] = { text = text, enough = bags + bank >= need }
    end
    return out
end

-- Shows a recipe in the open profession window, as if you'd clicked it in
-- the list. It only selects: nothing is made.
function H.Select(recipe)
    local newWindow = ProfessionsFrame and ProfessionsFrame:IsShown()
    if not newWindow and GetNumTradeSkills and GetTradeSkillInfo then
        for i = 1, GetNumTradeSkills() do
            if GetTradeSkillInfo(i) == recipe then
                if TradeSkillFrame_SetSelection then
                    TradeSkillFrame_SetSelection(i)
                    if TradeSkillFrame_Update then TradeSkillFrame_Update() end
                    return true
                elseif SelectTradeSkill then
                    SelectTradeSkill(i)
                    return true
                end
            end
        end
    end
    local T = C_TradeSkillUI
    if T and T.GetAllRecipeIDs and T.GetRecipeInfo and T.OpenRecipe then
        for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
            local info = T.GetRecipeInfo(id)
            if info and info.name == recipe then
                -- Asking the game to open the recipe does nothing while its
                -- window is already up here, so pick it in the window's own
                -- list first, the way a click on that list does.
                -- (Not by firing the list's own "recipe selected" event from
                -- here: every Blizzard listener would then run tainted by Flow,
                -- the way "Flow has been blocked from an action" starts.)
                local page = ProfessionsFrame and ProfessionsFrame.CraftingPage
                if page and page.SelectRecipe and pcall(page.SelectRecipe, page, info) then return true end
                T.OpenRecipe(id)
                return true
            end
        end
    end
    return false
end

-- The cheapest recipes for a skill point, as panel rows: at most `max`,
-- each { recipe, reagents, tag, line, note } (hover and click like an
-- upgrade row). list: SP.CheapSkillUps(...).
local DIFF_WORD = { optimal = "|cffff8040orange|r", medium = "|cffffff00yellow|r", easy = "|cff40c040green|r" }
function H.CheapRows(list, max)
    local money = ns.Money
    local out = {}
    for i, c in ipairs(list or {}) do
        if i > (max or 3) then break end
        local tag = c.unpriced and "some material prices unknown"
            or ("about " .. money(math.ceil(c.perPoint)) .. " a skill point")
        out[#out + 1] = { recipe = c.recipe, reagents = c.reagents, tag = tag,
            line = string.format("%d. %s (%s): %s", i, c.recipe, DIFF_WORD[c.diff] or c.diff or "?", tag),
            note = "Cost: auction prices Flow has seen, else vendor prices. Orange always gives a point, yellow most times, green now and then." }
    end
    return out
end

-- What you can make right now for skill, as panel rows: at most `max`,
-- each { recipe, reagents, tag, line, note }. list: SP.MakeNowSkillUps(...).
function H.MakeNowRows(list, max)
    local out = {}
    for i, c in ipairs(list or {}) do
        if i > (max or 3) then break end
        local tag
        if c.diff == "optimal" then
            tag = string.format("make %d, %d sure skill point%s", c.count, c.count, c.count == 1 and "" or "s")
        else
            local pts = math.max(math.floor(c.points + 1e-9), 0)
            tag = string.format("make %d, maybe %d skill point%s (not every time)", c.count, pts, pts == 1 and "" or "s")
        end
        out[#out + 1] = { recipe = c.recipe, reagents = c.reagents, tag = tag,
            line = string.format("%d. %s (%s): %s", i, c.recipe, DIFF_WORD[c.diff] or c.diff or "?", tag),
            note = "From what's in your bags now. Orange gives a point every time. Yellow gives one about half"
                .. " the time and green now and then, so a few can give none. Recipes turn green, then grey, as you climb." }
    end
    return out
end

function H.ToggleUpgrades()
    H.upgradesOpen = not H.upgradesOpen
    if panel and panel:IsShown() then H:Refresh() end
end

-- The first route step that isn't this one: "then go here".
function H.NextStop(exceptKey)
    for _, s in ipairs(ns.nav and ns.nav.plan or {}) do
        if s.goal.key ~= exceptKey and not (s.goal.key or ""):find("^craft:") then
            return ns.craftFirst.Text(s.goal)
        end
    end
end

-- Crafts n of a recipe by name, through the game's own call. info: what the run is for (CraftCap.lua CC.Begin), so that it
-- stops at your training cap.
function H.Craft(recipe, n, info)
    if InCombatLockdown() then return false end
    if info then ns.fallBack.Try("craft cap", ns.craftCap.Begin, recipe, n, info) end   -- (an error there never keeps the craft from you)
    local found = H.Send(recipe, n)
    if info then ns.fallBack.Try("craft cap", ns.craftCap.Sent, found) end
    return found
end
function H.Send(recipe, n)
    ns.craftForm.Sent(recipe)
    -- The new-style window still has the old calls, but they make nothing
    -- there: only use them for the old-style window.
    local newWindow = ProfessionsFrame and ProfessionsFrame:IsShown()
    if not newWindow and GetNumTradeSkills and GetTradeSkillInfo and DoTradeSkill then
        for i = 1, GetNumTradeSkills() do
            if GetTradeSkillInfo(i) == recipe then DoTradeSkill(i, n) return true end
        end
    end
    local T = C_TradeSkillUI
    if T and T.GetAllRecipeIDs and T.GetRecipeInfo and T.CraftRecipe then
        for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
            local info = T.GetRecipeInfo(id)
            if info and info.name == recipe then T.CraftRecipe(id, n) return true end
        end
    end
    return false
end

local function remaining(g)
    return math.max(0, (g.makeCount or 0) - (made[g.recipe] or 0))
end
-- The most one press makes of a step for skill: none past its limit (CraftCap.lua). -> how many, and the words when that's fewer
function H.Most(g, n, prof)
    local CC = ns.craftCap
    if not CC.Purpose({ goal = g }) then return n end
    local rank, cap, unsure = A.Skill(prof)
    if not rank or unsure then return n end
    local limit = CC.Limit(cap, g.target, ns.craftAim.Get(prof))
    local most = CC.Fit(n, rank, limit, CC.CanStop())
    return most, most > 0 and most < n and string.format("%d at a time, so none is made past %d.", most, limit) or nil
end
-- (26.53.107) "make 3 x Goblin Deviled Clams", its button dead, the clams in the bank: what comes first is said instead.
-- Pure but for the names. holds: H.MaterialLines' third answer. town: the bank's
function H.FirstWords(g, left, holds, town)
    local rows = {}
    for _, h in ipairs(holds or {}) do
        rows[#rows + 1] = { id = h.id, bank = h.take.bank, short = h.take.short + h.take.smelt }
    end
    if #rows == 0 then return nil end
    return ns.craftFirst.FirstWords(g, { rows = rows, want = left }, town, itemName)
end

-- Hover text sits beside its box, never over it: over it, it hid the Make
-- button and the rows you were pointing at. The goal box's goes to its right.
local function tipBeside(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", panel, "TOPRIGHT", 4, 0)
    ns.TipOwn(GameTooltip, owner)
end
local function tipUnderGoal(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", goal, "TOPRIGHT", 4, 0)
    ns.TipOwn(GameTooltip, owner)
end

local function tooltip(owner, g)
    tipUnderGoal(owner)
    GameTooltip:AddLine(string.format("Make %s%d|r x %s", GOLD, remaining(g), g.recipe), 1, 1, 1)
    for _, d in ipairs(g.details or {}) do GameTooltip:AddLine(d, 0.8, 0.8, 0.8, true) end
    local nextStop = H.NextStop(g.key)
    if nextStop then GameTooltip:AddLine("Then: " .. nextStop, 0.6, 0.9, 1, true) end
    GameTooltip:Show()
end

-- The legendary item colour (|cffff8000): the goal box's border.
H.GOAL_BORDER = { 1, 0.5, 0 }

-- ", then Smoked Bear Meat": what the levelling guides make after this step
-- (the planner's `nextRecipe`), so the goal shows it's one leg of the climb.
function H.ThenText(g)
    return (g and g.nextRecipe) and (", then " .. g.nextRecipe) or ""
end

local function box(name, width, border)
    local f = CreateFrame("Frame", name, UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    f:SetSize(width, 52)
    f:SetFrameStrata("HIGH")
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        f:SetBackdropColor(0.06, 0.05, 0.08, 0.92)
        local r = border or ns.theme.route
        f:SetBackdropBorderColor(r[1], r[2], r[3], 1)
    end
    return f
end

local function build()
    panel = box("FlowCraftHint", WIDTH)
    -- The goal lives in its own box under the window's right side, apart from the
    -- lists of what you can do (owner: "keep the goal separate from the
    -- ability"). Its parts stay reachable as panel.text / sub / mats / btn.
    goal = box("FlowCraftGoal", GOAL_WIDTH, H.GOAL_BORDER)
    panel.goalBox = goal
    panel.text = goal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.text:SetPoint("TOPLEFT", 8, -7); panel.text:SetPoint("RIGHT", goal, "RIGHT", -96, 0)
    panel.text:SetJustifyH("LEFT")
    panel.sub = goal:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.sub:SetPoint("TOPLEFT", panel.text, "BOTTOMLEFT", 0, -3); panel.sub:SetPoint("RIGHT", goal, "RIGHT", -96, 0)
    panel.sub:SetJustifyH("LEFT")
    -- Where each material comes from (bags, bank, smelting).
    panel.mats = goal:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.mats:SetPoint("TOPLEFT", panel.sub, "BOTTOMLEFT", 0, -4)
    panel.mats:SetWidth(GOAL_WIDTH - 16)
    panel.mats:SetJustifyH("LEFT")
    local m = ns.theme.muted or { 0.75, 0.75, 0.75 }
    panel.mats:SetTextColor(m[1], m[2], m[3])
    -- The upgrades you lack materials for: folded away unless you open it.
    panel.upBtn = CreateFrame("Button", nil, panel)
    panel.upBtn:SetSize(WIDTH - 16, 14)
    panel.upBtn.label = panel.upBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.upBtn.label:SetPoint("LEFT")
    panel.upBtn:SetScript("OnClick", function() H.ToggleUpgrades() end)
    panel.upRows = {}   -- one row per upgrade: hover for its materials, click to show it
    panel.cheapHdr = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.cheapHdr:SetText("Cheapest to buy materials for (per skill point)")
    panel.cheapHdr:Hide()
    panel.nowHdr = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.nowHdr:SetText("Make now from your bags")
    panel.nowHdr:Hide()
    panel.btn = CreateFrame("Button", nil, goal, "UIPanelButtonTemplate")
    goal.btn = panel.btn   -- (the action key presses it: Rotation/Actions.lua)
    panel.btn:SetSize(84, 24); panel.btn:SetPoint("TOPRIGHT", -6, -6)
    panel.btn:SetScript("OnClick", function(self)
        local g, n = panel.goal, panel.makeNow or 0
        if not g then return end
        if n <= 0 then
            ns:Print("You don't have the materials in your bags to make " .. g.recipe .. " yet.")
        elseif ns.craftForm.Stops(self, g.recipe, panel.prof) then
            return   -- (26.53.90: in a form that forbids it; Flow said what to do)
        elseif not H.Craft(g.recipe, n, { by = "Make", goal = g, prof = panel.prof }) then
            ns:Print("Couldn't find " .. g.recipe .. " in this profession window.")
        end
    end)
    -- (26.53.196) At the training cap: the way to the next rank (CraftCap.lua CC.Way). With nothing to make it stands where Make does.
    panel.goBtn = ns.theme.PanelButton(goal, ns.craftCap.GO, 88, 24)
    panel.goBtn:SetScript("OnClick", function()
        if panel.way then ns.craftCap.Take(panel.way.prof); H:Refresh() end
    end)
    ns.TipOnHover(panel.goBtn, function() return panel.way and ns.craftCap.WayTip(panel.way) or {} end)
    if panel.goBtn.SetMotionScriptsWhileDisabled then panel.goBtn:SetMotionScriptsWhileDisabled(true) end
    panel.goBtn:Hide()
    -- (0.35.720) What you aim for: keep pace, use what you carry, push to the cap (CraftAim.lua).
    panel.aimBtn = CreateFrame("Button", nil, goal)
    panel.aimBtn:SetSize(GOAL_WIDTH - 16, 14)
    panel.aimBtn.label = panel.aimBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    panel.aimBtn.label:SetPoint("LEFT")
    panel.aimBtn.label:SetJustifyH("LEFT")
    local aimHl = panel.aimBtn:CreateTexture(nil, "HIGHLIGHT")
    aimHl:SetAllPoints()
    aimHl:SetColorTexture(1, 1, 1, 0.08)
    panel.aimBtn:SetScript("OnClick", function()
        local CA = ns.craftAim
        if not (CA and panel.prof and ns.menu and ns.menu.Open) then return end
        ns.menu:Open(CA.MenuItems(panel.prof, function() pcall(H.Refresh, H) end))
    end)
    panel.aimBtn:SetScript("OnEnter", function(self)
        local CA = ns.craftAim
        if not (CA and panel.prof) then return end
        tipUnderGoal(self)
        GameTooltip:AddLine("What Flow aims for in " .. panel.prof, 1, 1, 1)
        for _, key in ipairs(CA.List(panel.prof) or {}) do
            local on = key == CA.Get(panel.prof)
            if key ~= CA.NOT.key then GameTooltip:AddLine((on and "> " or "") .. CA.Text(key, panel.prof) .. ": " .. CA.Tip(panel.prof, key), on and 0.6 or 0.8, on and 0.9 or 0.8, on and 1 or 0.8, true) end
        end
        GameTooltip:Show()
    end)
    panel.aimBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.aimBtn:Hide()
    panel:EnableMouse(true)
    goal:EnableMouse(true)
    -- (26.53.185) With nothing to make, the button says why it's off.
    local function tip(self)
        if panel.goal then tooltip(self, panel.goal)
        elseif panel.off then
            tipUnderGoal(self)
            GameTooltip:AddLine(panel.text:GetText() or "", 1, 1, 1, true)
            GameTooltip:AddLine(panel.off, 0.8, 0.8, 0.8, true)
            GameTooltip:Show()
        end
    end
    if panel.btn.SetMotionScriptsWhileDisabled then panel.btn:SetMotionScriptsWhileDisabled(true) end
    goal:SetScript("OnEnter", tip)
    goal:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.btn:SetScript("OnEnter", tip)
    panel.btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (26.53.90) In a form that forbids crafting, the click takes you out of it first (CraftForm.lua).
    ns.craftForm.Cover(panel.btn, function()
        local g, n = panel.goal, panel.makeNow or 0
        return g and n > 0 and { recipe = g.recipe, n = n, prof = panel.prof } or nil
    end, function() if goal:IsShown() then H:Refresh() end end)
    panel:Hide()
    goal:Hide()
end

-- The panel, built once (tests use it too).
function H.Panel()
    if not panel then build() end
    return panel
end

local function upgradeTip(row)
    local u = row.u
    if not u then return end
    tipBeside(row)
    GameTooltip:AddLine(string.format("%s (%s)", u.link or u.recipe, u.tag or ""), 1, 1, 1)
    local mats = H.UpgradeMats(u)
    if #mats > 0 then GameTooltip:AddLine("Materials for one:", 1, 0.82, 0) end
    for _, m in ipairs(mats) do
        if m.enough then GameTooltip:AddLine(m.text, 0.25, 1, 0.25, true)
        else GameTooltip:AddLine(m.text, 1, 0.35, 0.35, true) end
    end
    if u.unread then
        GameTooltip:AddLine("Flow couldn't read all its materials yet. Close and open this window.", 0.8, 0.8, 0.8, true)
    end
    if u.note then GameTooltip:AddLine(u.note, 0.8, 0.8, 0.8, true) end
    GameTooltip:AddLine("Click to show it in the profession window.", 0.6, 0.9, 1, true)
    local hint = ns.priceChart.ClickHint(row)
    if hint then GameTooltip:AddLine(hint, 0.6, 0.9, 1, true) end
    GameTooltip:Show()
end

-- The i-th upgrade row, made when first needed.
local function upRow(i)
    local row = panel.upRows[i]
    if row then return row end
    row = CreateFrame("Button", nil, panel)
    row:SetWidth(WIDTH - 24)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.label:SetPoint("TOPLEFT")
    row.label:SetWidth(WIDTH - 24)
    row.label:SetJustifyH("LEFT")
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row:SetScript("OnEnter", upgradeTip)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row:SetScript("OnClick", function(self)
        if self.u and not H.Select(self.u.recipe) then
            ns:Print("Couldn't find " .. self.u.recipe .. " in this profession window.")
        end
    end)
    ns.priceChart.AltClick(row, function(self) return self.u and self.u.link end)   -- (26.52.68)
    panel.upRows[i] = row
    return row
end

H._UpRow = function(i) return upRow(i) end   -- (tests)

-- Sizes the goal box to its text and material lines.
local function layoutGoal(matLines)
    panel.mats:SetText(table.concat(matLines, "\n"))
    local h = 7 + panel.text:GetStringHeight() + 3 + panel.sub:GetStringHeight() + 4
    if #matLines > 0 then h = h + panel.mats:GetStringHeight() + 4 end
    if panel.goBtn:IsShown() then
        panel.goBtn:ClearAllPoints()
        if panel.btn:IsShown() then
            panel.goBtn:SetPoint("TOPLEFT", goal, "TOPLEFT", 8, -h)
            h = h + 28
        else
            panel.goBtn:SetPoint("TOPRIGHT", -6, -6)
            h = math.max(h, 36)
        end
    end
    if panel.aimBtn and panel.aimBtn:IsShown() then
        panel.aimBtn:ClearAllPoints()
        panel.aimBtn:SetPoint("TOPLEFT", goal, "TOPLEFT", 8, -(h + 2))
        h = h + 18
    end
    goal:SetHeight(math.max(36, h + 6))
end

-- Lays out the lists under the window and sizes that panel; false when
-- there is nothing to list (the panel then stays hidden).
-- ups: the upgrades behind upLines, same order.
-- nowRows: what your bags make for skill (H.MakeNowRows), shown first;
-- cheap: the cheapest recipes to buy materials for (H.CheapRows), next.
local function layout(upLines, ups, cheap, nowRows)
    local h = 6
    panel.upBtn:ClearAllPoints()
    local shown = 0
    local function place(u, line)
        shown = shown + 1
        local row = upRow(shown)
        row.u = u
        row.label:SetText(line)
        local rh = math.max(10, row.label:GetStringHeight())
        row:SetHeight(rh)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -h)
        row:Show()
        h = h + rh + 2
    end
    local function section(hdr, rows)
        if rows and #rows > 0 then
            hdr:ClearAllPoints()
            hdr:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -h)
            hdr:Show()
            h = h + 14
            for _, c in ipairs(rows) do place(c, c.line) end
            h = h + 2
        else
            hdr:Hide()
        end
    end
    section(panel.nowHdr, nowRows)
    section(panel.cheapHdr, cheap)
    if #upLines > 0 then
        panel.upBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -h)
        panel.upBtn.label:SetText(string.format("%s Upgrades you lack materials for (%d)",
            H.upgradesOpen and "[-]" or "[+]", #upLines))
        panel.upBtn:Show()
        h = h + 16
        if H.upgradesOpen then
            for i, line in ipairs(upLines) do place(ups and ups[i], line) end
            h = h + 2
        end
    else
        panel.upBtn:Hide()
    end
    for i = shown + 1, #panel.upRows do panel.upRows[i]:Hide() end
    panel:SetHeight(h + 4)
    return (#upLines + #cheap + #nowRows) > 0
end

local function hideAll()
    if panel then panel:Hide() end
    if goal then goal:Hide() end
end

local function anyShown()
    return (panel and panel:IsShown()) or (goal and goal:IsShown())
end

-- A new plan (after your bags change) already counts from what's left: start over.
local lastStops
local function onPlan()
    local stops = ns.skillPlan and ns.skillPlan.lastStops
    if stops ~= lastStops then lastStops = stops; wipe(made) end
end

function H:Refresh()
    onPlan()
    local prof, frame = H.OpenProfession()
    local stops = prof and H.CraftStops(prof) or {}
    local N = ns.nav or {}
    local g = H.Pick(stops, N.profChoice, N.profPlan, N.plan)
    local ups = prof and ns.skillPlan and ns.skillPlan.lastUpgrades and ns.skillPlan.lastUpgrades[prof] or nil
    local upLines = H.UpgradeLines(ups)
    -- (26.53.196) At the cap, whichever profession it is: one that gathers has nothing else in this box.
    local way = frame and prof and ns.craftCap.Way(prof) or nil
    -- Planned for the skill, but you hold nothing to make it from yet. (26.53.284: at the cap it gives no point. The plan is made anew a
    -- moment after the last one, and till then a dead "Make 0" stood beside "Take me there".)
    local waiting = not g and not way and prof and ns.skillPlan and ns.skillPlan.lastWaiting
        and ns.skillPlan.lastWaiting[prof] and ns.skillPlan.lastWaiting[prof][1] or nil
    local SPm = ns.skillPlan
    local known = prof and ns.recipes and ns.recipes:Known(prof) or nil
    -- (26.53.185: both lists are for points: none of it at your training cap, and no more than it takes to get there.)
    local rankNow, capNow, unsure = A.Skill(prof or "")
    if unsure then rankNow = nil end
    local function forSkill(rows) return ns.craftCap.ForSkill(rows, rankNow, capNow) end
    local cheap = (known and SPm and SPm.CheapSkillUps) and H.CheapRows(forSkill(SPm.CheapSkillUps(known)), 3) or {}
    local nowRows = (known and SPm and SPm.MakeNowSkillUps) and H.MakeNowRows(forSkill(SPm.MakeNowSkillUps(known, nil, ns.betterRecipe.Skipper(prof))), 3) or {}
    -- (0.35.720) Past your level's skill (no plan step left, or its target reached): the box stays and
    -- says what more crafting gives, by the aim you picked (CraftAim.lua).
    local rank0 = prof and A.Skill(prof)
    local reachedStep = g and not g.extra and rank0 and g.target and rank0 >= g.target
    local past = (prof and not waiting and (not g or reachedStep) and ns.craftAim)
        and select(2, pcall(ns.craftAim.View, prof, known, itemName)) or nil
    if type(past) ~= "table" then past = nil end
    if way and not (g or waiting or past) then past = ns.craftCap.Box(way, rankNow, capNow) end
    if not (frame and (g or waiting or past or #upLines > 0 or #cheap > 0 or #nowRows > 0)) then
        hideAll()
        return
    end
    if not panel then build() end
    panel.goal = g
    panel.prof = prof
    panel.way = way
    panel.makeNow, panel.off = 0, nil
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 0, -2)
    goal:ClearAllPoints()
    goal:SetPoint("TOPRIGHT", frame, "BOTTOMRIGHT", 0, -2)
    local rank = A.Skill(prof) or (g and g.rank)
    local matLines = {}
    if waiting then
        panel.text:SetText(string.format("Flow: next for skill, make %s%d|r x %s", GOLD, waiting.makeCount, waiting.recipe))
        panel.sub:SetText(string.format("%s %d -> %d%s. %s", prof, waiting.rank or rank or 0,
            waiting.stepTo or waiting.target or 0, H.ThenText(waiting),
            waiting.unlearned and "Learn the recipe, then get the materials below."
                or "Get the materials below first."))
        matLines = H.MaterialLines(waiting, waiting.makeCount)
        panel.btn:SetText("Make 0")
        panel.btn:Disable()
    elseif past then
        panel.text:SetText(past.title)
        panel.sub:SetText(past.sub or "")
        matLines = past.lines or {}
        local n, few = past.count or 0, nil
        if past.recipe then n, few = H.Most({ past = true }, n, prof) end
        if few then panel.sub:SetText((past.sub or "") .. " " .. few) end
        panel.goal = past.recipe and { recipe = past.recipe, makeCount = n + (made[past.recipe] or 0), details = past.lines, past = true } or nil
        panel.makeNow = n
        panel.btn:SetText("Make " .. n)
        panel.btn:SetEnabled(n > 0)
        panel.off = past.off or past.sub
    elseif not g then
        panel.text:SetText("Flow: nothing to make here for your skill right now.")
        local nextStop = H.NextStop()
        panel.sub:SetText(nextStop and ("Next: " .. nextStop) or "")
        panel.btn:SetText("Make 0")
        panel.btn:Disable()
    elseif not g.extra and rank and g.target and rank >= g.target then
        panel.text:SetText(string.format("|cff40ff40Done:|r %s is %d, right for your level.", prof, rank))
        local nextStop = H.NextStop(g.key)
        panel.sub:SetText(nextStop and ("Next: " .. nextStop) or "Nothing more to make for now.")
        panel.btn:Disable()
    else
        local left = remaining(g)
        local now, holds
        matLines, now, holds = H.MaterialLines(g, left)
        local why = H.NowWords(now, left, holds, soldByVendor)
        if now > 0 then
            local few
            now, few = H.Most(g, now, prof)
            why = few or why
        end
        panel.makeNow = now
        panel.text:SetText(string.format("Flow: make %s%d|r x %s", GOLD, left, g.recipe))
        panel.sub:SetText((g.extra == "upgrade" and "An upgrade for you, not needed for the skill (hover for more).")
            or (g.extra == "smelt" and string.format("Bars for your %s plan.", g.serves or "profession"))
            or (g.nextRecipe and string.format("%s %d -> %d%s.", prof, rank or 0, g.stepTo or g.target or 0, H.ThenText(g)))
            or string.format(why and "%s %d -> %d." or "%s %d -> %d. More would be wasted (hover for why).", prof, rank or 0, g.target or 0))
        if why then panel.sub:SetText(panel.sub:GetText() .. " " .. why) end
        if now < left and now == 0 then
            panel.text:SetText("Flow: " .. (H.FirstWords(g, left, holds, ns.craftBank.town) or string.format("get the materials for %s first", g.recipe)))
        end
        panel.btn:SetText("Make " .. now)
        panel.btn:SetEnabled(now > 0)
    end
    -- (26.53.185) The next tier can be learned already: said before the materials go into points that stop at the cap.
    if way and not (past and not past.recipe) then table.insert(matLines, 1, GOLD .. "Next: " .. way.words .. ".|r") end
    panel.btn:SetShown(not (way and past and not past.recipe))
    panel.goBtn:SetShown(way ~= nil and way.ready)
    if way then
        local leads = ns.craftCap.Leads(way)
        panel.goBtn:SetText(leads and ns.craftCap.ON or ns.craftCap.GO)
        panel.goBtn:SetEnabled(not (leads or way.no))
    end
    local doing = waiting or past and past.recipe and { past = true } or not past and g or nil
    if doing and (doing == waiting or ns.craftCap.Purpose({ goal = doing })) then
        local soon = ns.craftCap.SoonWords(prof, doing.target)
        if soon then table.insert(matLines, 1, GOLD .. soon .. "|r") end
    end
    -- (26.53.90) What to do after a click that took you out of a form, or couldn't.
    local said = panel.goal and ns.craftForm.Said(panel.goal.recipe)
    if said then panel.sub:SetText(said) end
    -- The goal box only with a goal (or one waiting for materials): without
    -- one it said "nothing to make here" with a dead "Make 0", right beside
    -- a list of what you can make now (review of pull request 18).
    local hasGoal = (g or waiting or past) and true or false
    -- (0.35.720) What you aim for, on a profession Flow plans: its button under the goal's words.
    local guide = prof and ns:Get("profGuide", prof)
    panel.aimBtn:SetShown(hasGoal and ns.craftAim ~= nil and guide ~= nil and guide.kind == "craft")
    if panel.aimBtn:IsShown() then
        panel.aimBtn.label:SetText("Aim: " .. ns.craftAim.State(ns.craftAim.Get(prof)) .. "  |cff888888(click to change)|r")
    end
    if hasGoal then layoutGoal(matLines); goal:Show() else goal:Hide() end
    -- A window too narrow for both boxes side by side (the old profession
    -- window): the lists go under the goal box instead of over it.
    if hasGoal and (frame:GetWidth() or 0) < WIDTH + GOAL_WIDTH + 4 then
        panel:ClearAllPoints()
        panel:SetPoint("TOPRIGHT", goal, "BOTTOMRIGHT", 0, -2)
    end
    if layout(upLines, ups, cheap, nowRows) then panel:Show() else panel:Hide() end
    ns.craftForm.Look(panel.btn)
end

-- (The skill reached its target or its cap while you craft: CraftCap.lua says stop, and what's next.)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not name then return end
    for _, g in ipairs(ns.skillPlan and ns.skillPlan.lastStops or {}) do
        if g.recipe == name then made[name] = (made[name] or 0) + 1; ns.craftCap.Crafting() end
    end
    if anyShown() then H:Refresh() end
end)


ns:On("SKILL_LINES_CHANGED", function() if anyShown() then H:Refresh() end end)
for _, ev in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE" }) do
    ns:On(ev, function() ns.perf.Later(0.4, function() pcall(H.Refresh, H) end) end)
end
ns:On("TRADE_SKILL_CLOSE", hideAll)

-- The skill planner calls this when it has planned again. Without it the
-- panel kept asking for an upgrade you'd already made until something else
-- (equipping it) happened to redraw the panel.
function H.PlanChanged()
    if anyShown() then pcall(H.Refresh, H) end
end
