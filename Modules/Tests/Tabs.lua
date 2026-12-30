-- Self-tests for the row of tabs (UI/Tabs.lua, 26.52.125): what fits, what goes first, and the handlers of each tab.
local _, ns = ...

local function need(icon, number, name, stretch) return { icon = icon, number = number, name = name, stretch = stretch } end
local function sum(w, gap) local s = (#w - 1) * gap; for _, x in ipairs(w) do s = s + x end return s end

ns:Register("test", "tabs: with too little room the names go first, then the numbers, and the icons stay", function(t)
    local U = ns.ui
    local step = need(26, 26, 130, true)
    local list = { step, need(20, 45, 95), need(20, 45, 90), need(20, 45, 80) }
    local level, w = U.TabFit(list, 420, 2)
    t:ok(level == "name" and w[1] == 130 and w[2] == 95, "room for all: every name")
    level, w = U.TabFit(list, 266, 2)
    t:ok(level == "number" and w[2] == 45 and w[4] == 45, "the Flow Router's width with four: numbers")
    t:ok(w[1] > 26 + U.TAB_WORDS and sum(w, 2) <= 266, "and the step's words take what's left: " .. w[1])
    level, w = U.TabFit(list, 110, 2)
    t:ok(level == "icon" and w[1] == 26 and w[2] == 20, "less: the icons")
    local many = { step }
    for i = 2, 12 do many[i] = need(20, 45, 95) end
    for room = 60, 700, 20 do
        level, w = U.TabFit(many, room, 2)
        t:ok(#w == 12 and sum(w, 2) <= room and math.min(unpack(w)) >= 1, "twelve of them fit in " .. room .. " (" .. level .. ")")
    end
    t:eq(#select(2, U.TabFit({}, 100, 2)), 0, "none: nothing")
    local prof = { name = "Skinning", number = 232 }
    t:eq(U.TabWords(prof, "name"), "Skinning 232", "its name and number")
    t:eq(U.TabWords(prof, "number"), "232", "the number")
    t:eq(U.TabWords(prof, "icon"), "", "the icon alone")
    t:eq(U.TabWords({ name = "Skinning" }, "number"), "", "no number known: none made up")
    t:eq(U.TabWords({ name = "Buy", stretch = true }, "number", true), "Buy", "a stretched one: its name while there's room")
end)

ns:Register("test", "click: a row of tabs keeps one frame a tab, shows which is chosen, and passes on what the mouse does", function(t)
    local seen = {}
    local function on(what) return function(b, button) seen[#seen + 1] = what .. " " .. b.key .. (type(button) == "string" and " " .. button or "") end end
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(300, 20)
    local row = ns.ui.Tabs(host, { height = 16, below = 2, onEnter = on("in"), onLeave = on("out"), onClick = on("click") })
    row:SetPoint("TOPLEFT"); row:SetPoint("TOPRIGHT")
    row:Put({ { key = "a", name = "Alpha", number = 5 }, { key = "b", name = "Beta", dim = true } }, 300)
    local a, b = row.tabs.a, row.tabs.b
    t:ok(row.order[1] == a and row.order[2] == b and math.abs(a:GetHeight() - 16) < 0.5, "in order, one line tall")
    local _, right, _, below = a:GetHitRectInsets()
    t:ok(right == -ns.ui.TAB_GAP and below == -2, "their mouse areas reach the next tab and what's under the row")
    row:Choose("b", "a")
    t:ok(b.line:IsShown() and not a.line:IsShown(), "the chosen one has a line under it, also while another one shows")
    row:Put({ { key = "b", name = "Beta" } }, 300)
    t:ok(row.tabs.b == b and not a:IsShown() and b.line:IsShown(), "filled again: the same frame for the same tab, still chosen")
    for _, s in ipairs({ { "OnEnter" }, { "OnClick", "RightButton" }, { "OnLeave" } }) do t:ok(pcall(b:GetScript(s[1]), b, s[2]), s[1]) end
    t:eq(table.concat(seen, ", "), "in b, click b RightButton, out b", "each handler gets its tab")
    host:Hide()
end)
