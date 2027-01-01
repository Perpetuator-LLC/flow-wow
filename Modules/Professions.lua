-- Your profession plan. Flow suggests one (from class data: for a paladin
-- Mining + Blacksmithing, for a druid Herbalism + Skinning, plus First Aid
-- and Cooking, Fishing optional), but you choose: from level 3 the advice
-- list offers "Choose your professions", and /flow setup has a row for it
-- (/flow professions too). The plan decides which trainers and skill-up steps
-- appear on the route, and a short reminder card (below) says what to learn
-- or train next, now and then.

local _, ns = ...
local P = {}
ns.professions = P
-- Flow Professions' icon: its title bar and its tab on the profession window (Modules/GameButtons.lua).
P.ICON = "Interface\\Icons\\Trade_Engineering"

local PRIMARY = { "Mining", "Herbalism", "Skinning", "Blacksmithing", "Engineering", "Alchemy",
                  "Leatherworking", "Tailoring", "Enchanting" }
local SECONDARY = { "First Aid", "Cooking", "Fishing" }
local IS_PRIMARY = {}
for _, n in ipairs(PRIMARY) do IS_PRIMARY[n] = true end

local function suggested()
    local d = ns:ClassData()
    return d and d.leveling and d.leveling.professions or {}
end

-- The plan in use: yours if you chose one, otherwise Flow's suggestion.
function ns:ProfessionPlan()
    local mine = ns.db.prof and ns.db.prof.plan
    if mine then return mine end
    return suggested()
end

-------------------------------------------------------------------------------
-- Picker
-------------------------------------------------------------------------------

local frame

-- (0.35.600) "There's also a lot of text just running off of the page and into other things" and
-- "maybe we just separate the gathering from the other professions ... on the gathering ones, maybe we
-- just have a table, and then there's a secondary option, which you already have sell, and the user can
-- just check keep for alchemy next to herbalism." Three parts, laid out on a grid that fits their words:
--   Gathering: each gathering profession and (0.35.1025) its one choice (ProfChoice.lua); before, "sell all"
--     and "keep for" the crafts that use it (more than
--     one if you like): Mining for Blacksmithing and Engineering, Herbalism for Alchemy, Skinning for
--     Leatherworking. Sell all and keep for leave each other out.
--   Crafting, and Secondary.
-- The suggestion above wraps, and the window grows to hold it.
P.W = 560   -- (0.35.1025: 540; room for a choice beside each profession)
P.LABEL_W, P.CHOICE_W = 120, 110
P.ROW = 22
local GATHER_ORDER = { "Mining", "Herbalism", "Skinning" }
local CRAFTS = { "Blacksmithing", "Engineering", "Alchemy", "Leatherworking", "Tailoring", "Enchanting" }

local function build()
    local f = CreateFrame("Frame", "FlowProfessions", UIParent)
    f:SetSize(P.W, 360)
    f:SetPoint("CENTER", 0, 60)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    tinsert(UISpecialFrames, "FlowProfessions")
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Professions", P.ICON)
    ns:MakeMovable(f, ns.db.prof, true)
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)   -- (our own: the game's handler can't close an add-on window in a fight)

    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.note:SetPoint("TOPLEFT", 14, -(ns.theme.TITLE_H + 8))
    f.note:SetWidth(P.W - 28)
    f.note:SetJustifyH("LEFT")
    f.note:SetWordWrap(true)

    -- Everything under the suggestion, in one holder that follows it down.
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", f.note, "BOTTOMLEFT", 0, -10)
    body:SetSize(P.W - 28, 10)
    f.body = body

    f.checks = {}
    local function heading(text, x, y)
        local h = body:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", x, y)
        h:SetText(text)
        return h
    end
    local function small(text, x, y)
        local s = body:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        s:SetPoint("TOPLEFT", x, y)
        s:SetText(text)
        return s
    end
    local function profCheck(name, x, y)
        local c = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
        c:SetSize(22, 22)
        c:SetPoint("TOPLEFT", x - 4, y)
        c.label = body:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
        c.label:SetWidth(P.LABEL_W)
        c.label:SetJustifyH("LEFT")
        c.label:SetWordWrap(false)
        c.name = name
        c:SetScript("OnClick", function(self)
            -- At most two primary professions.
            if self:GetChecked() and IS_PRIMARY[name] then
                local n = 0
                for _, o in ipairs(f.checks) do if o:GetChecked() and IS_PRIMARY[o.name] then n = n + 1 end end
                if n > 2 then
                    self:SetChecked(false)
                    f.status:SetText("|cffff9933Two primary professions at most (gathering and crafting together).|r")
                    return
                end
            end
            f.status:SetText("")
            -- (0.35.1025) Ticked into your plan while its choice is Not now: you mean to level it now.
            local PC = ns.profChoice
            if self:GetChecked() and PC and PC.Of(name) == PC.NOTNOW then
                PC.Set(name, PC.ASGO)
                P:FillChoices()
                f.status:SetText(PC.Effect(name))
            end
        end)
        f.checks[#f.checks + 1] = c
        return c
    end

    -- (0.35.1025) One choice per profession, on its row (ProfChoice.lua): Level it as I go, Level it
    -- fast (buy at the auction house), Not now (sell its materials). It replaced "sell all" and "keep for"
    -- beside the gathering professions, which could both be ticked, or neither.
    -- Left: Gathering, then Secondary; right: Crafting. Each row: the tick (in your plan), then the choice.
    local PC = ns.profChoice
    f.choices = {}
    local function choice(name, x, y)
        local b = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
        b:SetSize(P.CHOICE_W, 18)
        b:SetPoint("TOPLEFT", x + P.LABEL_W + 22, y - 2)
        b.prof = name
        b:SetScript("OnClick", function(self)
            if not PC then return end
            local items = PC.MenuItems(self.prof, function(prof)
                P:FillChoices()
                f.status:SetText(PC.Effect(prof))
            end)
            table.insert(items, 1, { title = true, text = self.prof })
            ns.menu:Open(items)
        end)
        b:SetScript("OnEnter", function(self)
            if not PC then return end
            ns.Tip(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.prof, 1, 0.82, 0)
            if ns.craftAim.Has(self.prof) then GameTooltip:AddLine(PC.AIM .. ": " .. ns.craftAim.Text(ns.craftAim.Get(self.prof), self.prof), 1, 0.82, 0) end
            GameTooltip:AddLine(PC.Effect(self.prof), 1, 1, 1, true)
            GameTooltip:AddLine("Click: change it.", 0.6, 0.6, 0.6)
            -- (26.53.11) "We're just not cooking. Like, what's going on there?": what waits for a recipe (BetterRecipe.lua).
            if PC.Of(self.prof) ~= PC.NOTNOW then
                for _, r in ipairs(ns.betterRecipe.HeldFor(self.prof)) do GameTooltip:AddLine(ns.betterRecipe.HeldText({ r }), 1, 0.82, 0.4, true) end
            end
            -- (0.35.1026) Fast: the plan, in order (ProfChoice.lua, PC.FastPlan).
            if PC.Of(self.prof) == PC.FAST then
                local okP, plan = pcall(PC.FastPlan, self.prof)
                local lines = okP and PC.FastLines(plan, nil, GetMoney and GetMoney() or nil) or {}
                local all = ns.hands.Ctrl()   -- (26.53.95: the plan's first line; every step of it with Ctrl)
                if #lines > 1 and not all then lines = { lines[1], "Hold Ctrl as you point: every step of it." } end
                for i, l in ipairs(lines) do
                    if i > 14 then GameTooltip:AddLine(string.format("... and %d more (/flow profchoice %s plan)", #lines - 14, self.prof:lower()), 0.6, 0.6, 0.6) break end
                    GameTooltip:AddLine(l, i == 1 and 1 or 0.85, i == 1 and 0.82 or 0.85, i == 1 and 0 or 0.85, true)
                end
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        f.choices[#f.choices + 1] = b
        return b
    end
    local XR = P.W / 2 - 4
    heading("Gathering", 4, 0)
    small("kept or sold", 4 + P.LABEL_W + 22, -2)
    for i, name in ipairs(GATHER_ORDER) do
        local y = -16 - (i - 1) * P.ROW
        profCheck(name, 4, y)
        choice(name, 4, y)
    end
    local yS = -16 - #GATHER_ORDER * P.ROW - 12
    heading("Secondary (any)", 4, yS)
    small("aim", 4 + P.LABEL_W + 22, yS - 2)
    for i, name in ipairs(SECONDARY) do
        profCheck(name, 4, yS - 16 - (i - 1) * P.ROW)
        choice(name, 4, yS - 16 - (i - 1) * P.ROW)
    end
    heading("Crafting", XR, 0)
    small("aim", XR + P.LABEL_W + 22, -2)
    for i, name in ipairs(CRAFTS) do
        profCheck(name, XR, -16 - (i - 1) * P.ROW)
        choice(name, XR, -16 - (i - 1) * P.ROW)
    end
    local leftH = -(yS - 16 - #SECONDARY * P.ROW)
    local rightH = 16 + #CRAFTS * P.ROW
    body:SetHeight(math.max(leftH, rightH) + 4)

    f.status = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.status:SetPoint("TOPLEFT", body, "BOTTOMLEFT", 0, -8)
    f.status:SetWidth(P.W - 28)
    f.status:SetJustifyH("LEFT")
    f.status:SetWordWrap(true)

    local function btn(text, w, x, fn)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(w, 22)
        b:SetPoint("BOTTOMLEFT", x, 12)
        b:SetText(text)
        b:SetScript("OnClick", fn)
        return b
    end
    btn("Flow suggests", 120, 12, function() P:Fill(suggested()) end)
    -- (0.35.458: Flow Crafting Plan: the order to work on them, and what you have for each step.)
    f.planButton = btn("Crafting plan", 120, 140, function() if ns.craftPlan then ns.craftPlan:Show() end end)
    btn("Save", 100, P.W - 112, function()
        local plan, want = {}, {}
        for _, s in ipairs(suggested()) do want[s.name] = s end
        for _, c in ipairs(f.checks) do
            if c:GetChecked() then
                plan[#plan + 1] = { name = c.name, optional = want[c.name] and want[c.name].optional or nil }
            end
        end
        ns.db.prof.plan = plan
        ns.db.prof.chosen = true
        if ns.nav then ns.nav.Ticked("your profession plan") end
        if ns.advisor then ns.advisor:Refresh() end
        ns:Print(#plan .. " profession(s) in your plan. The route will take you to their trainers.")
        f:Hide()
    end)
    f:Hide()
    return f
end

-- Pure: the window's height for a suggestion this tall (noteH) and a body this tall (bodyH).
function P.Height(noteH, bodyH)
    return math.ceil(ns.theme.TITLE_H + 8 + (noteH or 0) + 10 + (bodyH or 0) + 8 + 28 + 46)
end

-- Each profession's choice as saved, on its button (green: fast, grey: not now).
function P:FillChoices()
    local PC = ns.profChoice
    if not (frame and PC) then return end
    for _, b in ipairs(frame.choices or {}) do
        local words = PC.Short(b.prof)
        local color = PC.Of(b.prof) == PC.FAST and "|cff33e64d" or (words == "Not now" or words == "Sold") and "|cff999999" or nil
        b:SetText(color and (color .. words .. "|r") or words)
    end
end
P.FillKeeps = P.FillChoices   -- (its name before 0.35.1025)

function P:Fill(plan)
    local on = {}
    for _, p in ipairs(plan) do on[p.name] = true end
    for _, c in ipairs(frame.checks) do
        local have, _, unsure = ns.api.Skill(c.name)
        -- (26.53.95) A gathering profession that has no steps ("Not now", from before) shows so here, where you tick it back.
        -- (Not one with an aim: its button says "Not now", and unticked here, Save would take it out of your plan.)
        local PC = ns.profChoice
        c:SetChecked(on[c.name] and not (not ns.craftAim.Has(c.name) and PC.IsNotNow(c.name)) or false)
        -- (A profession you have whose skill the game doesn't report here: "(yours)", not "(0)".)
        c.label:SetText(c.name .. (unsure and " |cff888888(yours)|r" or (have and string.format(" |cff888888(%d)|r", have) or "")))
    end
    P:FillChoices()
end

P._Frame = function() return frame end   -- (the Flow button on the profession window; tests)

function P:Open()
    frame = frame or build()
    local names = {}
    for _, s in ipairs(suggested()) do names[#names + 1] = s.name .. (s.optional and " (optional)" or "") end
    local d = ns:ClassData()
    local why = d and d.leveling and d.leveling.professionsWhy
    frame.note:SetText("Flow suggests: " .. table.concat(names, ", ") .. "." .. (why and (" " .. why) or "")
        .. " Untick what you don't want; the route only takes you to trainers for what's ticked.")
    self:Fill(ns:ProfessionPlan())
    frame.status:SetText(ns.betterRecipe.SummaryNow() or "")
    -- (0.35.600: as tall as its words: the suggestion ran into the columns under it.)
    frame:SetHeight(P.Height(frame.note:GetStringHeight(), frame.body:GetHeight()))
    frame:Show()
end

ns:OnLoad(function(saved) saved.prof = saved.prof or {} end)
ns.settings:AddCheck{ group = "learn", topic = "professions", label = "Profession reminders", synonyms = { "trainer" },
    tip = "Now and then (after you log in, when you level up, when a skill reaches its cap, in a town with a trainer you need) a small card says what to learn or train next for your professions, and can point the arrow at the trainer. It closes by itself after 8 s. Also /flow prof remind.",
    get = function() return ns.db.prof.remind ~= false end, set = function(on) ns.db.prof.remind = on and true or false end }
ns:PerCharacter("prof")   -- your profession plan

-------------------------------------------------------------------------------
-- What a profession is for (0.35.447)
-------------------------------------------------------------------------------
-- "I thought this was mostly for leveling since I'm skinning and herbalism
-- for making money. So shouldn't we just be selling the leather, or is that
-- part of the plan to save it until later? ... If we're going to do alchemy
-- later, we should be saving the herbs ... maybe in the professions thing for
-- Flow we can have the user say plan to do this next."
--
-- Flow kept every material a profession of yours could use, so leather stayed
-- "for Skinning" and herbs "for Herbalism", whatever you gather them for. Two
-- choices, in the Flow Professions window, say what you mean:
--   * "sell" beside a gathering profession: you gather with it for gold. What
--     only it would use is no longer kept for it: the Flow Seller takes it to
--     the auction house or the vendor like any material you don't use.
--   * "Later": one crafting profession you mean to take up later. Its
--     materials are kept for it (and go to the bank with your other
--     materials), though Flow doesn't send you to its trainer yet.
-- So "Herbalism and Skinning for gold now, Alchemy later" is: sell ticked on
-- both, Later set to Alchemy: leather is sold, herbs are kept.
-- (0.35.600) "Later" was one profession, picked by clicking a button round a list; now it's "keep for"
-- beside each gathering profession, as many as you like (ns.db.prof.keepFor = { [craft] = true }), and
-- "sell" is "sell all": ticking it unticks its row's keeps.
P.GATHER = { Mining = true, Herbalism = true, Skinning = true }
P.CRAFTS_FOR = { Mining = { "Blacksmithing", "Engineering" }, Herbalism = { "Alchemy" }, Skinning = { "Leatherworking" } }

-- (0.35.1025) Sold, not kept: the profession's one choice is "Not now" (ProfChoice.lua), for a
-- crafting profession too: "I toggled off alchemy and checked sell all ... it's one choice."
function P.ForGold(name)
    local PC = ns.profChoice
    if PC and PC.Of and name then return PC.Of(name) == PC.NOTNOW end
    local g = ns.db and ns.db.prof and ns.db.prof.gold
    return g ~= nil and g[name] == true
end
function P.SetGold(name, on)
    if not (ns.db and ns.db.prof and P.GATHER[name]) then return false end
    local PC = ns.profChoice
    if PC and PC.Set then return PC.Set(name, on and PC.NOTNOW or PC.ASGO) end
    ns.db.prof.gold = ns.db.prof.gold or {}
    ns.db.prof.gold[name] = on and true or nil
    if on then
        local set = P.KeepForSet()
        for _, craft in ipairs(P.CRAFTS_FOR[name] or {}) do set[craft] = nil end
    end
    P.Changed()
    return true
end
-- The crafting professions you keep materials for: { [name] = true } (your old "Later" one moves in).
function P.KeepForSet()
    local pr = ns.db and ns.db.prof
    if not pr then return {} end
    pr.keepFor = pr.keepFor or {}
    if pr.later then pr.keepFor[pr.later] = true; pr.later = nil end
    return pr.keepFor
end
function P.KeptFor(name) return name ~= nil and P.KeepForSet()[name] == true end
function P.SetKeepFor(name, on)
    if not (ns.db and ns.db.prof and name) then return end
    local PC = ns.profChoice
    if PC and PC.Set then PC.Set(name, on and PC.ASGO or PC.NOTNOW) return end
    P.KeepForSet()[name] = on and true or nil
    P.Changed()
end
-- Pure: "Alchemy and Leatherworking", or nil.
function P.KeepForText(set)
    local list = {}
    for name, on in pairs(set or {}) do if on then list[#list + 1] = name end end
    if #list == 0 then return nil end
    table.sort(list)
    return ns.quests and ns.quests.AndList and ns.quests.AndList(list) or table.concat(list, ", ")
end
-- Pure: does a profession's use of a material keep it in your bags?
--   has: you have the profession; planned: it's in your plan; later: you keep materials for it
--   (keep for); gold: you gather with it to sell
function P.Keeps(has, planned, later, gold)
    if gold then return false end
    return (has or planned or later) and true or false
end
-- A choice changed: what's kept is worked out again.
function P.Changed()
    if ns.disposition and ns.disposition.Invalidate then pcall(ns.disposition.Invalidate, ns.disposition) end
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
    if ns.advisor and ns.advisor.Refresh then pcall(ns.advisor.Refresh, ns.advisor) end
end

-- /flow gather: what each gathering profession is for, and what you keep materials for.
--   /flow gather <profession> sell | keep     /flow gather for <profession> | none
ns.commands.gather = function(arg)
    local a = (arg or ""):lower()
    for name in pairs(P.GATHER) do
        if a:find(name:lower(), 1, true) then
            if a:find("sell", 1, true) then P.SetGold(name, true) elseif a:find("keep", 1, true) then P.SetGold(name, false) end
        end
    end
    -- (0.35.600) /flow gather for alchemy: keep materials for it (again: not); /flow gather for none.
    if a:find("^for") or a:find("^later") then
        local pick
        for _, list in pairs(P.CRAFTS_FOR) do
            for _, name in ipairs(list) do if a:find(name:lower(), 1, true) then pick = name end end
        end
        if pick then P.SetKeepFor(pick, not P.KeptFor(pick))
        elseif a:find("none", 1, true) then for name in pairs(P.KeepForSet()) do P.SetKeepFor(name, false) end end
    end
    local parts = {}
    for _, name in ipairs({ "Mining", "Herbalism", "Skinning" }) do
        if ns.api.Skill(name) then parts[#parts + 1] = (ns.profChoice.Effect(name):gsub("%.$", "")) end
    end
    local keep = P.KeepForText(P.KeepForSet())
    ns:Print((#parts > 0 and table.concat(parts, "; ") or "no gathering profession") .. ". Kept for professions you don't have: " .. (keep or "none")
        .. ". (/flow gather skinning sell | keep; /flow gather for alchemy | none; or the Flow Professions window)")
end

-- Offered quietly from level 3 (advice list), never as a pop-up.
ns:Register("advisor", "choosePro", {
    check = function()
        if ns.db.prof.chosen or UnitLevel("player") < 3 then return nil end
        -- Already learned two main professions in game: that's a choice made.
        local primaries = 0
        for _, pr in ipairs(ns.api.Professions()) do
            if IS_PRIMARY[pr.name] then primaries = primaries + 1 end
        end
        if primaries >= 2 then return nil end
        return { { importance = 45, text = "Choose your professions (Flow has a suggestion)",
                   improves = { "Professions" }, onClick = function() P:Open() end } }
    end,
})

ns:Register("setupItem", "professions", {
    order = 95, label = "Professions plan", why = "Which professions the route takes you to train.",
    now = function() return ns.db.prof.chosen and "chosen" or "Flow's suggestion" end,
    action = "Choose...", run = function() P:Open() end,
})

-------------------------------------------------------------------------------
-- Reminder card: what to do next for your professions, for a few seconds
--
--   [book]  Professions: Flow suggests Herbalism + Skinning
--           - Learn Herbalism: step 4 on your route (Komin Winterhoof, Thunder Bluff, 1240 yd)
--           - Learn Skinning: step 6 on your route (Mooranta, Thunder Bluff, 1260 yd)
--           Trainers are steps on your optimal route. To go to one next, click its ^ in the Flow Router.
--   [Add to my route]  [Choose others...]  [Not now]      stop reminding
--
-- The trainers are never a waypoint: they're steps the route plans in with
-- everything else (Goals.lua "errands"), however many there are. "Add to my
-- route" shows only when your route leaves professions out (the Professions
-- tick in the route menu is off), and turns it on.
--
-- Opens for 8 s (it waits while your mouse is on it) when there's something
-- to do: a while after you log in, when you level up, when what's needed
-- changes (you learned one, a skill reached its cap) and when you walk into
-- a town where a trainer you need stands. From level 5, once the Flow pieces
-- have all appeared (Reveal.lua). "Not now" waits for your next level;
-- "stop reminding" turns it off (/flow settings: Profession reminders).
-------------------------------------------------------------------------------

local SHOW = 8
-- Can the next tier be learned now? (26.51.44) The one rule the advisor and the route use, SP.Tier: the
-- trainer's own words when it has been read (seenOf: SP.TierSeen, Trainer.lua's TR.ReadTier), else the
-- classic numbers, and a book or a quest where the tier comes from one. The card had a rule of its own
-- (25 below the cap and a level), so it said "Train the next Cooking tier" at 200, where Artisan Cooking
-- comes from a quest at 225 and Flow Improvements said nothing. -> ready, the tier (nil: no next tier)
function P.TierReady(name, rank, max, level, seenOf)
    local SP = ns.skillPlan
    if not (SP and SP.Tier) then return false, nil end
    local seen = seenOf and seenOf(name, max) or nil
    local tier = SP.Tier(name, rank, max, level, seen)
    return tier ~= nil and tier.ready == true, tier
end

-- Pure: the card's line for a tier you can learn now: how, and what the trainer charges.
--   cost: copper (nil: not known); money(copper) -> text
function P.TierText(name, rank, max, tier, cost, money)
    local at = string.format("%d/%d", rank or 0, max or 0)
    if tier and tier.how == "book" then
        return string.format("Learn %s %s from its book (%s)", tostring(tier.name), name, at)
    elseif tier and tier.how == "quest" then
        return string.format("Learn %s %s from its quest (%s)", tostring(tier.name), name, at)
    end
    local price = (cost and cost > 0 and money) and (", " .. money(cost)) or ""
    return string.format("Train the next %s tier (%s%s)", name, at, price)
end

-- What to do next for the professions in a plan, primaries first, optional
-- ones last. skill(name) -> rank, max (nil: not learned).
--   seenOf(name, max) (optional): what that profession's trainer said the
--   next tier asks for (SkillPlan SP.TierSeen), which beats the classic rule.
--   costOf(name, max) (optional): what the trainer charges (SP.TierCost), for the line.
--   -> { { name, kind = "learn" | "train", optional, text } }
function P.NextSteps(plan, skill, level, seenOf, costOf, money)
    local steps = {}
    for i, p in ipairs(plan or {}) do
        local rank, max = skill(p.name)
        local step
        if not rank then
            step = { name = p.name, kind = "learn", text = "Learn " .. p.name }
        elseif max and max > 0 and max < 300 then
            local ready, tier = P.TierReady(p.name, rank, max, level, seenOf)
            if ready then
                local cost = tier.how == "trainer" and (tier.cost or (costOf and costOf(p.name, max))) or nil
                step = { name = p.name, kind = "train", how = tier.how, cost = cost,
                    text = P.TierText(p.name, rank, max, tier, cost, money or ns.Money) }
            end
        end
        if step then
            step.optional, step.order = p.optional, (p.optional and 200 or IS_PRIMARY[p.name] and 0 or 100) + i
            steps[#steps + 1] = step
        end
    end
    table.sort(steps, function(a, b) return a.order < b.order end)
    return steps
end
-- What a trainer charges for the tier after this cap (SP.TierCost: what it said, else any trainer for that tier).
function P.CostOf(name, max)
    local SP = ns.skillPlan
    if not (SP and SP.TierCost) then return nil end
    return SP.TierCost(name, max, ns.db and ns.db.prof and ns.db.prof.tierSeen)
end

-- What the reminder is about, to notice when it changes ("" = nothing to do).
function P.StepsKey(steps)
    local parts = {}
    for _, s in ipairs(steps) do
        if not s.optional then parts[#parts + 1] = s.kind .. ":" .. s.name end
    end
    return table.concat(parts, ",")
end

-- The nearest trainer for a profession on your continent: { name, map, x, y, yards }.
function P.NearestTrainer(profession)
    local nav = ns.nav
    local p = nav and nav:PlayerPos()
    if not p then return nil end
    local best
    for _, name in ipairs(ns.places:TrainersFor(profession)) do
        for _, pt in ipairs(ns.places:Points(name)) do
            local cont, wx, wy = nav:ToWorld(pt.map, pt.x, pt.y)
            if cont == p.cont and wx then
                local d = math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2)
                if not best or d < best.yards then best = { name = name, map = pt.map, x = pt.x, y = pt.y, yards = d } end
            end
        end
    end
    return best
end

local function mapName(map)
    local info = map and C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
    return info and info.name or "?"
end

-- Where a profession's trainer stands on your route:
--   "planned", n   step n of the route
--   "off"          your route leaves professions out (not ticked in the route menu)
--   "later"        on the route's list, not planned in yet (blocked or optional)
--   "unplaced"     Flow doesn't know where a trainer stands yet
-- nav: ns.nav (Includes, plan, Goals).
function P.RouteStatus(name, nav)
    if not nav:Includes("professions") then return "off" end
    local key = "train:" .. name
    for i, s in ipairs(nav.plan or {}) do
        if s.goal and s.goal.key == key then return "planned", i end
    end
    for _, g in ipairs(nav:Goals() or {}) do
        if g.key == key then return "later" end
    end
    return "unplaced"
end

local STATUS_TEXT = {
    off = "not on your route (it leaves trainers out)",
    later = "on your route, after the steps nearer you",
    unplaced = "Flow doesn't know where a trainer stands yet (talk to one once and it remembers)",
}

local remindCard

local function closeCard()
    if remindCard then remindCard:Hide() end
end

ns.notePlaces.Add("profreminder", { name = "Profession reminder", says = "what to learn or train next", w = 420, at = { "TOP", 0, -260 }, tick = "Profession reminders",
    save = function()
        ns.db.screen = ns.db.screen or {}
        ns.db.screen.profReminder = ns.db.screen.profReminder or {}
        return ns.db.screen.profReminder
    end })
local function buildCard()
    local f = CreateFrame("Frame", "FlowProfReminder", UIParent)
    f:SetSize(420, 118)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); ns.theme:PaintGround(f.bg, 0.95)
    f.head = ns.theme:TitleBar(f, "Flow Professions", "Interface\\Icons\\INV_Misc_Book_11")
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 12, -30)
    f.title:SetWidth(396); f.title:SetJustifyH("LEFT")
    f.body = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.body:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.body:SetWidth(396); f.body:SetJustifyH("LEFT"); f.body:SetJustifyV("TOP")
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.hint:SetPoint("TOPLEFT", f.body, "BOTTOMLEFT", 0, -6)
    f.hint:SetWidth(396); f.hint:SetJustifyH("LEFT")
    f.hint:SetText("Trainers are steps on your optimal route. To go to one next, click its ^ in the Flow Router.")
    local function button(text, w)
        local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        b:SetSize(w, 22); b:SetText(text)
        return b
    end
    f.add = button("Add to my route", 130)
    f.add:SetPoint("BOTTOMLEFT", 10, 10)
    f.choose = button("Choose others...", 120)
    f.later = button("Not now", 80)
    f.later:SetPoint("LEFT", f.choose, "RIGHT", 6, 0)
    f.stop = CreateFrame("Button", nil, f)
    f.stop:SetSize(90, 14)
    f.stop:SetPoint("BOTTOMRIGHT", -8, 14)
    f.stop.text = f.stop:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.stop.text:SetAllPoints(); f.stop.text:SetJustifyH("RIGHT")
    f.stop.text:SetText("stop reminding")
    f.timer = ns.ui.Bar(f)
    f.timer:SetPoint("BOTTOMLEFT"); f.timer:SetPoint("BOTTOMRIGHT"); f.timer:SetHeight(3)
    local o = ns.theme.arrow
    f.timer:SetStatusBarColor(o[1], o[2], o[3])
    f.timer:SetMinMaxValues(0, SHOW)

    -- Your route with trainers in it: professions on.
    f.add:SetScript("OnClick", function()
        ns.nav:SetKind("professions", true)
        ns:Print("route: professions on. Your trainers are steps on it now.")
        -- (Show where they landed once the route is planned again.)
        C_Timer.After(1.5, function() if f:IsShown() then P:ShowReminder() end end)
    end)
    f.choose:SetScript("OnClick", function() closeCard(); P:Open() end)
    f.later:SetScript("OnClick", function()
        ns.db.prof.snoozeLevel = UnitLevel("player")
        closeCard()
        ns:Print("professions: Flow reminds you again at your next level.")
    end)
    f.stop:SetScript("OnClick", function()
        ns.db.prof.remind = false
        closeCard()
        ns:Print("profession reminders off (/flow settings to turn them back on).")
    end)
    ns.perf.SetOnUpdate(f, function(self, dt)
        if self:IsMouseOver() then return end
        self.left = self.left - dt
        self.timer:SetValue(math.max(0, self.left))
        if self.left <= 0 then self:Hide() end
    end)
    f:Hide()
    ns.notePlaces.Put("profreminder", f)
    return f
end

function P:ShowReminder(steps)
    steps = steps or P.NextSteps(ns:ProfessionPlan(), ns.api.Skill, UnitLevel("player"), ns.skillPlan and ns.skillPlan.TierSeen, P.CostOf)
    if #steps == 0 then return false end
    remindCard = remindCard or buildCard()
    local f = remindCard
    local names = {}
    for _, p in ipairs(ns:ProfessionPlan()) do
        if IS_PRIMARY[p.name] then names[#names + 1] = p.name end
    end
    f.title:SetText((ns.db.prof.chosen and "Your plan: " or "Flow suggests: ")
        .. (#names > 0 and table.concat(names, " + ") or "no main professions"))
    local lines, anyOff = {}, false
    for i, s in ipairs(steps) do
        if i > 4 then break end
        local status, n = P.RouteStatus(s.name, ns.nav)
        if status == "off" then anyOff = true end
        local t = status ~= "unplaced" and P.NearestTrainer(s.name) or nil
        local where = t and string.format("%s, %s, %d yd", t.name, mapName(t.map), t.yards) or nil
        local text = status == "planned" and ("|cff66ff66stop " .. n .. " on your route|r") or STATUS_TEXT[status]
        lines[#lines + 1] = "- " .. s.text .. ": " .. text .. (where and (" (" .. where .. ")") or "")
    end
    f.body:SetText(table.concat(lines, "\n"))
    -- Only offered when the route leaves trainers out.
    f.add:SetShown(anyOff)
    f.choose:ClearAllPoints()
    if anyOff then f.choose:SetPoint("LEFT", f.add, "RIGHT", 6, 0) else f.choose:SetPoint("BOTTOMLEFT", 10, 10) end
    f.later:ClearAllPoints()
    f.later:SetPoint("LEFT", f.choose, "RIGHT", 6, 0)
    f:SetHeight(30 + (f.title:GetStringHeight() or 14) + 4 + (f.body:GetStringHeight() or 14)
        + 6 + (f.hint:GetStringHeight() or 12) + 44)
    f.left = SHOW
    f.timer:SetValue(SHOW)
    f:Show()
    return true
end

-- When the card pops up (0.35.294). "There's a pop-up having me pick my
-- professions when it's time to just train the next level: we shouldn't have
-- that. If they're trained in two already, leave it as those two. If the
-- recommendation changes, that's when it should pop." So:
--   * never for training a tier (that's on your route and in Flow
--     Improvements, where it belongs);
--   * for a main profession still to learn, while you have fewer than two;
--   * when what Flow suggests for your class changes.
-- Pure: the first step that's worth the card: a main profession to learn,
-- with fewer than two learned. primaries: how many main professions you have.
function P.PopStep(steps, primaries)
    if (primaries or 0) >= 2 then return nil end
    for _, s in ipairs(steps or {}) do
        if s.kind == "learn" and not s.optional and IS_PRIMARY[s.name] then return s end
    end
    return nil
end
-- Pure: what Flow suggests, as one word to compare ("Herbalism+Skinning").
function P.SuggestKey(plan)
    local names = {}
    for _, p in ipairs(plan or {}) do
        if IS_PRIMARY[p.name] then names[#names + 1] = p.name end
    end
    table.sort(names)
    return table.concat(names, "+")
end
-- Pure: did the suggestion change since it was last noted? (Never noted: no.)
function P.SuggestChanged(before, now)
    return before ~= nil and before ~= "" and now ~= "" and before ~= now
end
-- Should it open now? why: "login" | "level" | "change" | "town" | "suggest".
function P.ShouldRemind(why, steps, s)
    if s.remind == false or s.level < 5 or not s.revealed or s.inCombat then return false end
    if why == "suggest" then return true end                    -- what Flow suggests has changed
    if not P.PopStep(steps, s.primaries) then return false end  -- (a tier to train never pops it)
    if why == "town" then return true end                       -- a trainer you need is right here
    return not (s.snoozeLevel and s.level <= s.snoozeLevel)
end

local remindedOnce, townsSeen, waiting = false, {}, nil

local function remind(why)
    local level = UnitLevel("player")
    local steps = P.NextSteps(ns:ProfessionPlan(), ns.api.Skill, level, ns.skillPlan and ns.skillPlan.TierSeen, P.CostOf)
    local key = P.StepsKey(steps)
    local d = ns.db.prof
    if why == "change" and key == (d.lastKey or "") then return end
    if InCombatLockdown() then waiting = why return end
    -- How many main professions you have, and whether Flow's suggestion changed.
    local primaries = 0
    for _, name in ipairs(PRIMARY) do
        if ns.api.Skill(name) then primaries = primaries + 1 end
    end
    local suggestKey = P.SuggestKey(suggested())
    if P.SuggestChanged(d.suggestKey, suggestKey) then why = "suggest" end
    d.suggestKey = suggestKey
    local ok = P.ShouldRemind(why, steps, { remind = d.remind, level = level, snoozeLevel = d.snoozeLevel, primaries = primaries,
        revealed = not ns.reveal or ns.reveal:Shown("advice"), inCombat = false })
    if ok and why == "suggest" then
        -- The recommendation itself changed: the picker, so you can decide.
        d.lastKey = key
        ns:Print("Flow's suggested professions for your class have changed: " .. suggestKey:gsub("%+", " + ") .. ".")
        P:Open()
        return
    end
    local pop = P.PopStep(steps, primaries)
    if why == "town" then
        -- Only when a trainer for the profession to learn is on the map you just walked into.
        local t = ok and pop and P.NearestTrainer(pop.name)
        local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        ok = t ~= nil and t.map == here and not townsSeen[here]
        if ok then townsSeen[here] = true end
    end
    d.lastKey = key
    if ok then P:ShowReminder(steps) end
end

ns:On("PLAYER_ENTERING_WORLD", function()
    if remindedOnce then return end
    remindedOnce = true
    ns.perf.After(25, function() pcall(remind, "login") end)
end)
ns:On("PLAYER_LEVEL_UP", function() ns.perf.Later(3, function() pcall(remind, "level") end) end)
ns:On("SKILL_LINES_CHANGED", function()
    if P.skillTimer then return end
    P.skillTimer = C_Timer.NewTimer(2, function() P.skillTimer = nil; pcall(remind, "change") end)
end)
ns:On("ZONE_CHANGED_NEW_AREA", function() ns.perf.Later(3, function() pcall(remind, "town") end) end)
ns:On("PLAYER_REGEN_ENABLED", function()
    local why = waiting
    waiting = nil
    if why then ns.perf.Later(2, function() pcall(remind, why) end) end
end)

ns.commands.professions = function(arg)
    arg = (arg or ""):lower()
    if arg:find("^plan") then return ns.skillPlan:Explain() end
    if arg:find("^focus") and ns.profFocus then return ns.profFocus.Command(arg) end
    if arg:find("^remind") then
        if not P:ShowReminder() then ns:Print("professions: nothing to learn or train right now.") end
        return
    end
    P:Open()
end
ns.commands.prof = ns.commands.professions

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "professions", { label = "Professions", title = "Flow Professions", order = 30,
    tip = ns.menu.WINDOW_TIPS.Professions, open = function() ns.commands.professions("") end })

-- (0.35.1025) The plan without the professions you chose "Not now" for (ProfChoice.lua): no
-- trainer, skill-up or crafting steps for them until you choose again.
-- (26.52.3) In professions mode (ProfFocus.lua): the ones ticked there.
function ns:ActiveProfessionPlan()
    local PC, PF = ns.profChoice, ns.profFocus
    if PF and PF.On() then return PF.Plan() end
    local plan = ns:ProfessionPlan() or {}
    if not (PC and PC.Active) then return plan end
    return PC.Active(plan)
end
