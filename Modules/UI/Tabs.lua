-------------------------------------------------------------------------------
-- Flow - UI/Tabs.lua
-- (26.52.125) A row of tabs, one line tall, each an icon, a number and a name: your professions at the top of the
-- Flow Router ("all 4 are up there kind of like tabs ... with the icons").
--
--   local row = ns.ui.Tabs(parent, { height = 16, below = 2, right = 18, tint = fn() -> colour,
--                                    onEnter = fn(tab), onLeave = fn(tab), onClick = fn(tab, button) })
--   row:SetPoint(...); row:Put({ { key = "Fishing", icon = texture, name = "Fishing", number = 123 }, ... }, width)
--   row:Choose("Fishing", hovered)
--
-- A tab's own: key (its frame stays the same one for a key: row.tabs[key]), icon, name, number, mark (a letter in
-- gold after the icon), dim (grey: nothing there now), stretch (its name takes the room the others leave, cut with "...").
--
-- The house rules, built in (docs/UI.md):
--   * they always fit: with too little room the names go first, then the numbers; the icons stay;
--   * the chosen one has a gold line under it and gold words, never a colour alone;
--   * their mouse areas touch, sideways and down to what's under the row (`below`), so nothing flickers between them.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.TAB_GAP = 2       -- between two tabs
U.TAB_PAD = 4       -- at each end of one
U.TAB_WORDS = 48    -- the least room worth putting a stretched name in

local LEVELS = { "name", "number", "icon" }

-- Pure: how wide each tab is in this much room.
-- needs: { { icon = w, number = w, name = w, stretch = bool }, ... }: its width with the icon alone, with its number, with all.
-- -> what the tabs show ("name", "number" or "icon"), { widths }; a stretched one wider than its icon shows its name too
function U.TabFit(needs, room, gap)
    local n, widths = #needs, {}
    if n == 0 then return "name", widths end
    local free = room - (n - 1) * (gap or U.TAB_GAP)
    local function least(t) return math.min(t.name, t.icon + U.TAB_WORDS) end
    for _, level in ipairs(LEVELS) do
        local sum = 0
        for i, t in ipairs(needs) do
            widths[i] = not t.stretch and t[level] or level == "icon" and t.icon or least(t)
            sum = sum + widths[i]
        end
        if sum <= free then
            for i, t in ipairs(needs) do
                if t.stretch then
                    local w = math.min(t.name, widths[i] + free - sum)
                    if w < least(t) then w = t.icon end
                    sum = sum + w - widths[i]
                    widths[i] = w
                end
            end
            return level, widths
        end
    end
    for i = 1, n do widths[i] = math.max(1, math.floor(free / n)) end   -- (not even the icons: narrower ones)
    return "icon", widths
end

-- Pure: a tab's words at that level.
function U.TabWords(t, level, wide)
    if t.stretch then return wide and t.name or "" end
    if level == "name" then return t.number and (t.name .. " " .. t.number) or t.name end
    return level == "number" and t.number and tostring(t.number) or ""
end

local function wide(fs) return math.ceil((fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()) or 0) end

local function makeTab(row, key, opts)
    local h = row.tall
    local b = CreateFrame("Button", nil, row)
    b.key, b.inRow = key, true
    b:SetHeight(h)
    b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
    b.hl = b:CreateTexture(nil, "HIGHLIGHT"); b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.12)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("LEFT", U.TAB_PAD, 0)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.mark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.mark:SetPoint("LEFT", b.icon, "RIGHT", 2, 0)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("RIGHT", -U.TAB_PAD + 1, 0)
    b.text:SetJustifyH("LEFT"); b.text:SetWordWrap(false)
    b.line = b:CreateTexture(nil, "OVERLAY")
    b.line:SetPoint("BOTTOMLEFT"); b.line:SetPoint("BOTTOMRIGHT"); b.line:SetHeight(2)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    b.line:Hide()
    b:SetHitRectInsets(0, -U.TAB_GAP, 0, -(opts.below or 0))
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    for script, fn in pairs({ OnEnter = opts.onEnter, OnLeave = opts.onLeave, OnClick = opts.onClick }) do b:SetScript(script, fn) end
    return b
end

function U.Tabs(parent, opts)
    opts = opts or {}
    local row = CreateFrame("Frame", nil, parent)
    row.tall = opts.height or 18
    row:SetHeight(row.tall)
    row.tabs, row.order, row.inRow = {}, {}, true
    row.probe = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (measures words, never seen)
    row.probe:Hide()
    local function measure(words) row.probe:SetText(words); return wide(row.probe) end

    -- list: the tabs, left to right; width: the row's. The tabs that aren't in it are hidden.
    function row:Put(list, width)
        -- (26.53.72) The same tabs in the same room: nothing to measure or place again.
        local same = { tostring(width) }
        for i, t in ipairs(list) do
            same[i + 1] = table.concat({ t.key, tostring(t.icon), tostring(t.name), tostring(t.number), tostring(t.mark), tostring(t.dim), tostring(t.stretch) }, "\1")
        end
        if not U.New(self, "tabs", table.concat(same, "\2")) then
            for _, t in ipairs(list) do self.tabs[t.key].item = t end
            self:Choose(self.chosen, self.lit)
            return
        end
        local pic = self.tall - 4
        local needs = {}
        for i, t in ipairs(list) do
            local bare = U.TAB_PAD * 2 + pic + (t.mark and measure(t.mark) + 2 or 0)
            local function with(words) return words ~= "" and bare + 5 + measure(words) or bare end
            needs[i] = { icon = bare, number = with(U.TabWords(t, "number")), name = with(U.TabWords(t, "name", true)), stretch = t.stretch }
        end
        local level, widths = U.TabFit(needs, width - (opts.right or 0), U.TAB_GAP)
        self.level = level
        for _, b in pairs(self.tabs) do b.item = nil end
        self.order = {}
        local x = 0
        for i, t in ipairs(list) do
            local b = self.tabs[t.key] or makeTab(self, t.key, opts)
            self.tabs[t.key], self.order[i] = b, b
            b.item = t
            b:ClearAllPoints()
            b:SetPoint("LEFT", x, 0)
            b:SetWidth(widths[i])
            x = x + widths[i] + U.TAB_GAP
            local size = math.max(1, math.min(pic, widths[i] - 2))
            b.icon:SetSize(size, size)
            b.icon:SetTexture(t.icon)
            b.icon:SetDesaturated(t.dim and true or false)
            b.icon:SetAlpha(t.dim and 0.5 or 1)
            b.mark:SetText(t.mark or "")
            b.text:SetPoint("LEFT", t.mark and b.mark or b.icon, "RIGHT", 3, 0)
            b.text:SetText(U.TabWords(t, level, widths[i] > needs[i].icon))
            b:Show()
        end
        for _, b in pairs(self.tabs) do if not b.item then b:Hide() end end
        self:Choose(self.chosen, self.lit)
        return level
    end

    -- chosen: the key of the one that's kept (a gold line under it); lit: the one whose contents show now, when it's another
    function row:Choose(chosen, lit)
        self.chosen, self.lit = chosen, lit
        local c = opts.tint and opts.tint() or ns.theme.muted
        for key, b in pairs(self.tabs) do
          local on = key == chosen
          if U.New(b, "look", on, key == (lit or chosen), b.item and b.item.dim and true or false, c[1], c[2], c[3]) then
            b.bg:SetColorTexture(c[1], c[2], c[3], (key == (lit or chosen)) and 0.38 or on and 0.26 or 0.14)
            b.line:SetShown(on)
            if on then b.text:SetTextColor(1, 0.82, 0)
            elseif b.item and b.item.dim then b.text:SetTextColor(0.55, 0.55, 0.55)
            else b.text:SetTextColor(1, 1, 1) end
          end
        end
    end
    return row
end
