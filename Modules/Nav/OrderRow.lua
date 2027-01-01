-- The three ways to go in the Flow Router: Auto, Shortest and your custom route, one of them marked (26.53.271; they were made and
-- painted in MapOverlay.lua, with the rest of the list).
--
-- "I set a custom route and moved the thing up to the custom route, and I expected it to show you're on a custom route. It still has
-- Auto selected ... Now I just clicked it, and then the check mark for Auto went away."
--
-- So every change of what leads paints them at once, by OR.Paint: it's called where the change is made (Picks.lua, Focus.lua,
-- RouteMode.lua, ProfFocus.lua, XpValue.lua), not with the list, which is filled a few rows a frame. It changes only what differs.

local _, ns = ...
local OR = { rows = {} }
ns.orderRow = OR

OR.TICK = "Interface\\Buttons\\UI-CheckBox-Check"
-- (each: the order, where it starts, its width, its words, its tooltip; Auto's own are FocusMode.lua's)
local SORTS = {
    { "auto", 5, 64 },
    { "distance", 67, 84, "Shortest", "Shortest path: the nearest steps first, in the zones you ticked. Quests 3 or more levels above you wait. Change the order yourself and it's a Custom route." },
}

-- The three on a panel, at y under its top; redraw(): after a click. -> the list of them: { mode, label, SetChecked, GetChecked, ... }
function OR.Make(f, y, customX, redraw)
    local row = {}
    for _, sdef in ipairs(SORTS) do
        local mode = sdef[1]
        -- (The game turns a tick over by itself at a click: painted after it, whatever came of the click.)
        local rb = ns.ui.Check(f, { onClick = function(self) ns.routeMode.Choose(mode); self.on = nil; OR.Paint(); redraw() end })
        rb:SetPoint("TOPLEFT", sdef[2], y + 1)
        rb:Put(ns.theme:ModeText(mode, sdef[4] or ns.focusMode.NAME), sdef[3], false)
        rb.mode = mode
        ns.TipOnHover(rb, function()
            local lead = ns.routeMode.Lead()
            return { "|cffffffff" .. (sdef[5] or ns.focusMode.TIP) .. "|r",
                lead and ns.routeMode.Order() ~= mode and "|cffffd200Click: " .. lead.words .. " ends, and your route goes by this.|r" or nil }
        end)
        row[#row + 1] = rb
    end
    -- (26.53.256) The third is a button with words: "Build a custom route" opens Flow Planner on the route you have, "Edit custom
    -- route" once there's one. It's the one way in (there was a radio that did nothing until you had one, and "Plan" over it).
    -- While you're on one it has the tick the other two have, in its orange.
    local cb = ns.theme.PanelButton(f, "", 130, 20)
    cb:SetPoint("TOPLEFT", customX, y); cb:SetPoint("TOPRIGHT", -8, y)
    cb.mode, cb.label = "custom", cb:GetFontString()
    cb.tick = cb:CreateTexture(nil, "OVERLAY")
    cb.tick:SetSize(18, 18)
    cb.tick:SetPoint("RIGHT", cb.label, "LEFT", 1, 0)
    cb.tick:SetTexture(OR.TICK)
    cb.tick:SetDesaturated(true)
    cb.tick:Hide()
    function cb:SetChecked(on)
        local c = ns.theme:ModeColor("custom")
        self.tick:SetVertexColor(c[1], c[2], c[3])
        self.tick:SetShown(on and true or false)
    end
    function cb:GetChecked() return self.tick:IsShown() end
    cb:SetScript("OnClick", function() GameTooltip:Hide(); ns.planView.Entry().func(); redraw() end)
    ns.TipOnHover(cb, function() local e = ns.planView.Entry() return { e.text, e.tip } end)
    row[#row + 1] = cb
    OR.rows[#OR.rows + 1] = row
    return row
end

-- Is a party's shared route what leads? (Its own order is lit then, and the title says whose it is.)
function OR.Following() return (ns.party and ns.party:Following()) or (ns.partyHelp and ns.partyHelp:Joined()) or false end
-- Which of the three is marked: "auto", "distance", "custom"; nil: none of them leads (professions mode).
function OR.Lit() if OR.Following() then return ns.xpValue:Mode() end return ns.routeMode.Order() end

local function paint()
    if not OR.rows[1] then return end
    local lit, words = OR.Lit(), ns.theme:ModeText("custom", ns.planView.Entry().text)
    for _, row in ipairs(OR.rows) do
        for _, b in ipairs(row) do
            local on = lit == b.mode
            if b.on ~= on then b.on = on; b:SetChecked(on) end
            if b.mode == "custom" and b.said ~= words then b.said = words; b:SetText(words) end
        end
    end
end
-- What leads may have changed: the three, and Flow Planner's line and "Back to ..." while it's open.
function OR.Paint()
    local ok, err = pcall(paint)
    if not ok then ns:Log("nav", "the three orders: " .. tostring(err)) end
    if ns.planView and ns.planView.Head then ns.planView.Head() end
end
