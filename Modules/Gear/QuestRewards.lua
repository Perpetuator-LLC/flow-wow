-- Marks on quest reward choices so you can pick at a glance:
--   spec badge (bottom of the icon) = one icon per spec with an arrow above:
--     up = better than what that spec wears, down = worse, flat = about the
--     same (Gear/SpecBadge.lua, the same marks as in your bags)
--   gold coin (top left) = nothing is an upgrade for a spec that counts, the
--     one you're levelling or another whose set you keep: take this one to sell (highest vendor price, whether you can
--     wear it or not). Until 0.35.322 it needed nothing to be an upgrade for
--     ANY spec: "The Disruption Ends" offered a Binding Girdle (better only
--     for healing) and a mail Cinch Belt (more gold), and neither mark showed.
--     The spec marks still show the girdle's healing arrow.
--   big green arrow (top left) = the best pick for you: the biggest upgrade
--     for the spec you're levelling, else (26.52.123) the biggest for another
--     spec whose set you keep: "I noticed that I had a bear upgrade, but it
--     didn't take that item. It's just suggested to ... pick the item that would
--     sell ... for the most. ... I think we should consider it an upgrade if it's an upgrade
--     to any one of my sets." Which specs count is K.CountRoles
--     (Gear/KeepSets.lua): a healing girdle still isn't one for a player who
--     keeps no healing set. Why it was picked is on the reward's tooltip and in
--     the chat line at the turn-in, with what's better for your other sets.
--     The arrow has the icon of the spec it's for beside it (ns:UpgradeArrow
--     in SpecBadge.lua). (26.53.181) With the ticks under your bags put in
--     your own order, the first spec in it that has an upgrade here. Shown when you're offered the quest and when you turn it in.

local _, ns = ...
local G = ns.gear
local R = {}
ns.questRewards = R

-- Pure: the biggest upgrade for one spec among the choices you can use, and its gain; nil when none is one.
local function bestFor(choices, role)
    local best, gain
    for i, c in pairs(choices) do
        local d = c.canUse and c.diffs and c.diffs[role]
        if d and ns.SpecTrend(d) == "up" and (not gain or d > gain or (d == gain and i < best)) then best, gain = i, d end
    end
    return best, gain
end
local function listOf(roles) return type(roles) == "table" and roles or { roles } end
-- Pure: the choice to take (choices[i] = G:Compare result): the biggest upgrade for the first of `roles` (the spec
-- you level as), else the biggest for any of the others; in your own order (roles.placed), the first that has one. roles: K.CountRoles', or one role.
--   -> its number, the spec it's for, the gain (nil when none is an upgrade for any of them)
function R.Best(choices, roles)
    local pick, who, gain
    for n, role in ipairs(listOf(roles)) do
        local i, d = bestFor(choices, role)
        if i and (n == 1 or roles.placed) then return i, role, d end
        if i and (not gain or d > gain) then pick, who, gain = i, role, d end
    end
    return pick, who, gain
end
-- Pure: what's better for your other sets than the choice picked: { { index, role, gain } }, one a spec.
function R.Others(choices, roles, pick)
    local out = {}
    if not pick then return out end
    for _, role in ipairs(listOf(roles)) do
        local i, d = bestFor(choices, role)
        if i and i ~= pick then out[#out + 1] = { index = i, role = role, gain = d } end
    end
    return out
end

local function rewardButton(i)
    local frame = QuestInfoRewardsFrame
    if frame and frame.RewardButtons then
        for _, b in ipairs(frame.RewardButtons) do
            if b.type == "choice" and b:GetID() == i and b:IsShown() then return b end
        end
        return nil
    end
    -- Older layouts.
    return _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
end

-- Per button: the shared spec badge (Gear/SpecBadge.lua) at the bottom of the
-- item icon, and a gold coin at its top left for "take this one to sell".
local function marksFor(button)
    if button.flowMarks then return button.flowMarks end
    local anchor = button.Icon or _G[(button:GetName() or "") .. "IconTexture"] or button
    local m = {}
    m.specs = ns:SpecBadge(button, 10)
    m.specs:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", 1, 1)
    m.coin = button:CreateTexture(nil, "OVERLAY", nil, 7)
    m.coin:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    m.coin:SetSize(14, 14)
    m.coin:SetPoint("TOPLEFT", anchor, "TOPLEFT", -2, 2)
    m.coin:Hide()
    m.best = ns:UpgradeArrow(button, 22)
    m.best:SetPoint("TOPLEFT", anchor, "TOPLEFT", -4, 4)
    button.flowMarks = m
    return m
end
-- A choice's marks. p: R.Decide's answer; i: which choice
function R.Paint(button, p, i)
    local m, c = marksFor(button), p.choices[i]
    -- (One spec: the big arrow says all there is to say.)
    if c and c.canUse and not (i == p.pick and #p.roles == 1) then m.specs:Set(c.diffs) else m.specs:Hide() end
    m.coin:SetShown(i == p.sell)
    m.best:Set(i == p.pick and p.role or nil, p.roles)
    return m
end

-- Clear marks from every reward button: buttons get reused between quests,
-- sometimes for fixed (non-choice) rewards.
local function hideAll()
    local buttons = {}
    local frame = QuestInfoRewardsFrame
    for _, b in ipairs(frame and frame.RewardButtons or {}) do buttons[#buttons + 1] = b end
    for i = 1, 10 do
        local b = _G["QuestInfoRewardsFrameQuestInfoItem" .. i] or _G["QuestInfoItem" .. i]
        if b then buttons[#buttons + 1] = b end
    end
    for _, b in ipairs(buttons) do
        if b.flowMarks then b.flowMarks.specs:Hide(); b.flowMarks.coin:Hide(); b.flowMarks.best:Hide() end
    end
end

-- Pure: the choice to take to sell: the highest vendor price, when none is
-- an upgrade for any of `roles` (as R.Best's). nil when one is.
--   choices[i] = G:Compare result ({ canUse, diffs, item = { sellPrice } })
function R.SellChoice(choices, roles)
    if R.Best(choices, roles) then return nil end
    local sell, price
    for i, c in pairs(choices) do
        local p = c.item and c.item.sellPrice or 0
        if not price or p > price or (p == price and i < sell) then sell, price = i, p end
    end
    return sell
end

-- Pure: everything decided about a quest's choices. n: how many there are; one is no choice, so it gets no arrow or coin.
--   -> { n, choices, roles, pick, role, gain, others, sell }
function R.Decide(choices, roles, n)
    local p = { n = n, choices = choices, roles = roles, others = {} }
    if n < 2 then return p end
    p.pick, p.role, p.gain = R.Best(choices, roles)
    p.others = R.Others(choices, roles, p.pick)
    p.sell = R.SellChoice(choices, roles)
    return p
end

local function K() return ns.keepSets end
-- Pure: "best for Bear: +6 (you put Bear first)": which, and why.
local function bestText(p) return string.format("best for %s: %s%s", K().Short(p.role), K().Plus(p.gain), K().PickWhy(p.role, p.roles)) end
-- Pure: "no upgrade for your sets: this one sells for the most, 1.2g". which: "this one", or its name
local function sellText(p, which)
    local c = p.choices[p.sell]
    local price = c and c.item and c.item.sellPrice or 0
    return string.format("%s: %s sells for the most%s", K().NoneText(p.roles), which, price > 0 and ", " .. ns.Money(price) or "")
end
-- Pure: "Better for Bear: +7": the one that goes before is named on the pick.
local function otherText(o) return string.format("Better for %s: %s", K().Short(o.role), K().Plus(o.gain)) end
local function capital(s) return (s:gsub("^%l", string.upper)) end
-- Pure: what a choice's tooltip says of it (26.53.181: "we make it clear which and why we picked it"): the pick and why, and
-- what's better for another set you keep; that it's the better one for such a set; or that it's the one to sell.
-- name(i): a choice's name. -> lines
function R.TipLines(p, i, name)
    local out = {}
    if i == p.pick then
        out[1] = capital(bestText(p))
        for _, o in ipairs(p.others) do out[#out + 1] = otherText(o) .. ", " .. tostring(name(o.index)) end
    elseif i == p.sell then
        out[1] = capital(sellText(p, "this one"))
    else
        for _, o in ipairs(p.others) do
            if o.index == i then out[#out + 1] = string.format("%s (Flow's pick is the one for %s)", otherText(o), K().Short(p.role)) end
        end
    end
    return out
end
-- Pure: the chat line at the turn-in, when the choice is left to you. p: R.Decide's, or nil (gear scores off, or the
-- rewards aren't loaded).
function R.ChatLine(title, p, name)
    local line = "pick your reward for " .. tostring(title)
    if p and p.pick then
        line = line .. string.format(": %s (the green arrow), %s", tostring(name(p.pick)), bestText(p))
        for _, o in ipairs(p.others) do line = line .. ". " .. otherText(o) .. ", " .. tostring(name(o.index)) end
    elseif p and p.sell then
        line = line .. ": " .. sellText(p, tostring(name(p.sell)) .. " (the coin)")
    end
    return line
end
-- Pure: the choices for the diagnostics: each one's name and what it changes for every spec that counts, what was
-- picked and why.
function R.LogText(p, name)
    local bits = {}
    for i = 1, p.n do
        local c = p.choices[i]
        local d = {}
        for _, role in ipairs(p.roles) do d[#d + 1] = string.format("%s %+.1f", role, c and c.diffs and c.diffs[role] or 0) end
        bits[i] = string.format("%d %s (%s)", i, tostring(name(i) or "?"), not c and "not gear, or not loaded"
            or not c.canUse and "can't use it" or table.concat(d, ", "))
    end
    local why = p.pick and string.format("arrow on %d for %s %+.1f%s", p.pick, p.role, p.gain, p.role ~= p.roles[1] and " (none for " .. p.roles[1] .. ")" or "")
        or p.sell and string.format("no upgrade for a spec that counts: coin on %d", p.sell) or "no arrow or coin"
    for _, o in ipairs(p.others) do why = why .. string.format("; %d is better for %s %+.1f", o.index, o.role, o.gain) end
    return string.format("specs that count: %s%s; %s; %s", table.concat(p.roles, ", "), p.roles.placed and " (your order)" or "", table.concat(bits, "; "), why)
end

-- The choices on the quest window now: each compared (diffs per spec), and what Flow makes of them.
--   -> R.Decide's answer, whether some weren't loaded yet
local function look(n)
    local choices, missing = {}, false
    for i = 1, n do
        local link = GetQuestItemLink("choice", i)
        local c = link and G:Compare(link)
        if link and not c then missing = true end
        if c then choices[i] = c end
    end
    return R.Decide(choices, ns.keepSets.CountRoles(), n), missing
end
local function linkOf(i) return (GetQuestItemLink("choice", i)) end
local function nameOf(i) local link = linkOf(i) return link and link:match("%[(.-)%]") end

-- The chat line for the reward page that's open (AutoTurnIn.lua). A reward the game hasn't sent yet is waited for, half
-- a second, once.
function R.SayPick(title, again)
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    local p, missing
    if ns.db.gear.enabled and n > 0 then p, missing = look(n) end
    if missing and not again then
        C_Timer.After(0.5, function() pcall(R.SayPick, title, true) end)
        return
    end
    ns:Print(R.ChatLine(title, p, linkOf))
end

local retried = false
local lastLogged
local function update(why)
    if not ns.db.gear.enabled then return end
    hideAll()
    -- Only the NPC quest dialog: the quest log reuses the same reward
    -- buttons but the choice APIs below don't describe it.
    if not (QuestFrame and QuestFrame:IsShown()) then return end
    local n = GetNumQuestChoices and GetNumQuestChoices() or 0
    R.now = nil
    if n < 1 then return end
    local p, missing = look(n)
    R.now = p
    local marked = 0
    for i in pairs(p.choices) do
        local b = rewardButton(i)
        if b then
            R.Paint(b, p, i)
            marked = marked + 1
        end
    end
    -- (for the diagnostics: which reward was marked, and whether its button was found)
    local line = string.format("%s: %d choice(s), marked %d; %s", tostring(why), n, marked, R.LogText(p, nameOf))
    if line ~= lastLogged then lastLogged = line; ns:Log("rewards", line) end
    -- Item info may not be loaded the first time; try once more shortly.
    if missing and not retried then
        retried = true
        ns.perf.Later(0.5, function() pcall(update, why) end)
    end
end
local function schedule(why)
    retried = false
    ns.perf.Later(0, function() pcall(update, why) end)
end

R.Again = schedule   -- (your ticks changed beside an open page)

ns:On("QUEST_COMPLETE", function() schedule("turn in") end)
ns:On("QUEST_DETAIL", function() schedule("offered") end)
-- Why, on the choice's own tooltip.
ns:Register("itemTipPart", "reward", { order = 15, write = function(tooltip, link, id)
    local p = R.now
    if not (p and id and QuestFrame and QuestFrame:IsShown()) then return end
    for i = 1, p.n do
        if tonumber(tostring(linkOf(i) or ""):match("item:(%d+)")) == id then
            for _, l in ipairs(R.TipLines(p, i, nameOf)) do tooltip:AddLine(l, 0.4, 1, 0.4, true) end
            return
        end
    end
end, brief = function(lines)
    local all = {}
    for i = 1, #lines do all[i] = i end
    return all
end })
if QuestInfo_Display then hooksecurefunc("QuestInfo_Display", function() schedule("shown") end) end
