-------------------------------------------------------------------------------
-- Flow - UI/ChoiceLines.lua
-- (26.53.219) Lines of choices on a page: a name and the things to choose from beside each other, or a row of ticks. The pages of Flow HUD
-- (EditPanes.lua) are all made of them: "I really like the format of the nameplate config".
--
--   local lines = ns.ui.ChoiceLines(page, { width = 850, label = 90, again = fn })     again: run after a click, to draw the page anew
--   lines:Begin(); local y = lines:Draw(rows, 40); lines:End()                         y: down from the page's top; -> where the next thing goes
--   lines:Lines(rows)                                                                   how many lines they take
--
-- A row: { label, options = { { value, words, tip }, ... }, get = fn, set = fn(value), tip (for options without one), under (a step in) }
--     or { label (or none), ticks = { { label, tip (words or a function), get, set = fn(on), grey } } }
--     or { head = "words" }
-- key: what a self-test or another file finds it by. What doesn't fit on a line goes on the next. cols = 2 on a row of ticks: that many
-- under each other in columns, for ticks with long words (cut to their column, whole in the tooltip).
--
-- lines.radios, lines.ticks: what's drawn (the first `n` of each), every one with its row or tick as `def`, and a radio its option.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.CHOICE_ROW, U.CHOICE_LABEL = 20, 90

-- Pure: a row of these widths, each in its place: onto the next line where there's no room left. -> { { x, line } }, how many lines
function U.ChoiceFlow(widths, from, room)
    local out, x, line = {}, from, 1
    for i, w in ipairs(widths) do
        if x > from and x + w > room then x, line = from, line + 1 end
        out[i] = { x, line }
        x = x + w
    end
    return out, line
end
local function wide(s) return ns.plateSquare.Wide(s, 10) + 38 end

local CL = {}
-- A tick or a round one, used again for the next line.
local function part(L, radio)
    local pool = radio and L.radios or L.ticks
    pool.n = pool.n + 1
    local c = pool[pool.n]
    if not c then
        c = ns.ui.Check(L.page, { radio = radio, onClick = function(self)
            if radio then self.def.set(self.option[1]) else self.def.set(not self.def.get()) end
            L.again()
        end })
        pool[pool.n] = c
    end
    c:ClearAllPoints()
    c:Show()
    return c
end
local function words(L, text, x, y, font)
    local pool = font and L.heads or L.labels
    pool.n = pool.n + 1
    local l = pool[pool.n]
    if not l then
        l = L.page:CreateFontString(nil, "OVERLAY", font or "GameFontNormalSmall")
        l:SetJustifyH("LEFT")
        pool[pool.n] = l
    end
    l:ClearAllPoints()
    l:SetPoint("TOPLEFT", x, -y - 3)
    l:SetText(text)
    l:Show()
end
-- Where everything of a row goes. -> places, how many lines, their widths
local function flow(L, row)
    if row.head then return nil, 1 end
    local from, room, widths = row.ticks and (row.label and 11 + L.label or 11) or 14 + L.label, L.width - 8, {}
    for i, d in ipairs(row.ticks or row.options) do widths[i] = row.cols and math.floor((room - from) / row.cols) or wide(row.ticks and d.label or d[2]) end
    local at, lines = U.ChoiceFlow(widths, from, room)
    return at, lines, widths
end
function CL:Begin() for _, p in ipairs(self.pools) do p.n = 0 end end
function CL:End() for _, p in ipairs(self.pools) do for i = p.n + 1, #p do p[i]:Hide() end end end
function CL:Lines(rows)
    local n = 0
    for _, row in ipairs(rows) do n = n + select(2, flow(self, row)) end
    return n
end
function CL:Draw(rows, y)
    for _, row in ipairs(rows) do
        local at, lines, widths = flow(self, row)
        if row.head then words(self, row.head, 14, y, "GameFontNormal")
        elseif row.label then words(self, row.label, row.under and 24 or 14, y) end
        for i, d in ipairs(row.ticks or row.options or {}) do
            local c, tick = part(self, not row.ticks), row.ticks ~= nil
            c.def, c.option = tick and d or row, not tick and d or nil
            c:SetPoint("TOPLEFT", at[i][1], -(y + (at[i][2] - 1) * self.row) + (tick and 2 or 0))
            if tick then
                local tip = d.tip
                if type(tip) == "function" then tip = tip() end
                c:Put(d.label, widths[i], d.get() and true or false, { d.label, tip }, not d.grey)
            else c:Put(d[2], widths[i], row.get() == d[1], { d[2], d[3] or row.tip }) end
        end
        y = y + lines * self.row
    end
    return y
end
-- What's drawn of a row or tick by its key, the option with that value. (Tests, and anything that wants to click one.)
function CL:Find(key, value)
    for _, pool in ipairs({ self.radios, self.ticks }) do
        for i = 1, pool.n do
            local c = pool[i]
            if c.def.key == key and (value == nil or c.option and c.option[1] == value) then return c end
        end
    end
end
function U.ChoiceLines(page, o)
    local L = { page = page, width = o.width, label = o.label or U.CHOICE_LABEL, row = o.row or U.CHOICE_ROW, again = o.again,
        radios = { n = 0 }, ticks = { n = 0 }, labels = { n = 0 }, heads = { n = 0 } }
    L.pools = { L.radios, L.ticks, L.labels, L.heads }
    for k, fn in pairs(CL) do L[k] = fn end
    return L
end
