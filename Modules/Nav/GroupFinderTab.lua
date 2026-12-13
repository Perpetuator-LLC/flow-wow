local _, ns = ...

-- A Dungeons tab on the game's group finder: one more side tab under the game's own, with the dungeon
-- key on it. Click opens Flow Dungeon Map, right-click picks a dungeon (the same as the Dungeons button).
-- On by default; Flow Settings has the tick. Nothing in the group finder is clicked or changed from here.
local GT = {}
ns.groupFinderTab = GT

GT.FRAMES = { "LFGParentFrame", "PVEFrame", "GroupFinderFrame" }
GT.SIZE = 32
GT.GAP = 6

function GT.On()
    local nav = ns.db and ns.db.nav
    return not (nav and nav.lfgDungeonTab == false)
end
function GT.SetOn(on)
    local nav = ns.db and ns.db.nav
    if nav then nav.lfgDungeonTab = on and true or false end
    GT.Refresh()
end

-- Pure: of the given boxes {left, right, bottom}, the lowest one that sits on the frame's right edge
-- (its left within `slack` of the frame's right, outside or overlapping). nil if none.
function GT.LowestSideTab(frameRight, boxes, slack)
    slack = slack or 24
    local best
    for _, b in ipairs(boxes) do
        if b.left and b.bottom and b.left >= frameRight - slack and b.left <= frameRight + slack then
            if not best or b.bottom < best.bottom then best = b end
        end
    end
    return best
end

-- The group finder's frame, as this client names it.
function GT.Frame()
    for _, n in ipairs(GT.FRAMES) do
        local f = _G[n]
        if type(f) == "table" and f.GetObjectType then return f end
    end
end

function GT.Make(parent)
    if GT.tab then return GT.tab end
    local b = CreateFrame("Button", "FlowGroupFinderDungeonTab", parent)
    b:SetSize(GT.SIZE, GT.SIZE)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\SpellBook\\SpellBook-SkillLineTab")
    bg:SetSize(64, 64)
    bg:SetPoint("TOPLEFT", -3, 11)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture((ns.mapButton and ns.mapButton.DUNGEON_ICON) or "Interface\\AddOns\\Flow\\Modules\\Nav\\Art\\DungeonKey")
    icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function(_, mouse)
        local DM = ns.dungeonMap
        if not DM then return end
        if mouse == "RightButton" then pcall(DM.OpenPicker, DM) else pcall(DM.Show, DM) end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Flow Dungeons", 1, 0.82, 0)
        GameTooltip:AddLine("Click: the map of the dungeon you're in, or of your next run", 0.9, 0.9, 0.9, true)
        GameTooltip:AddLine("Right-click: pick a dungeon", 0.9, 0.9, 0.9, true)
        GameTooltip:AddLine("(Flow Settings: \"Dungeons tab on the group finder\")", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    GT.tab = b
    return b
end

-- Under the game's lowest side tab; if none is found, beside the frame's top right.
function GT.Place(f, b)
    local right = f:GetRight()
    local boxes = {}
    if right then
        for _, c in ipairs({ f:GetChildren() }) do
            if c ~= b and c.IsShown and c:IsShown() and c.GetLeft then
                local w = c:GetWidth() or 0
                if w > 20 and w < 70 then
                    boxes[#boxes + 1] = { frame = c, left = c:GetLeft(), bottom = c:GetBottom() }
                end
            end
        end
    end
    b:ClearAllPoints()
    local low = right and GT.LowestSideTab(right, boxes)
    if low then b:SetPoint("TOPLEFT", low.frame, "BOTTOMLEFT", 0, -GT.GAP)
    else b:SetPoint("TOPLEFT", f, "TOPRIGHT", 0, -60) end
end

function GT.Refresh()
    local f = GT.Frame()
    if not f then return end
    if not GT.On() then if GT.tab then GT.tab:Hide() end return end
    local b = GT.Make(f)
    pcall(GT.Place, f, b)
    b:Show()
end

function GT.Lines()
    local f = GT.Frame()
    return { string.format("Dungeons tab on the group finder: %s; frame %s; tab %s", GT.On() and "on" or "off",
        f and (f:GetName() or "unnamed") or "not found", GT.tab and (GT.tab:IsShown() and "shown" or "made, hidden") or "not made") }
end

ns:OnLoad(function()
    local hooked = false
    local function hook()
        if hooked then return true end
        local f = GT.Frame()
        if not f then return false end
        hooked = true
        f:HookScript("OnShow", function() C_Timer.After(0, function() pcall(GT.Refresh) end) end)
        if f:IsShown() then pcall(GT.Refresh) end
        return true
    end
    if not hook() then
        -- (the group finder may load on demand)
        local w = CreateFrame("Frame")
        w:RegisterEvent("ADDON_LOADED")
        w:SetScript("OnEvent", function(self) if hook() then self:UnregisterAllEvents() end end)
    end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.map", label = "Dungeons tab on the group finder",
        note = "(a side tab under the game's own: click for Flow Dungeon Map)",
        tip = "One more side tab on the game's group finder window, with the dungeon key: click for the dungeon map, right-click to pick a dungeon.",
        get = function() return GT.On() end,
        set = function(on) GT.SetOn(on) end }
end
