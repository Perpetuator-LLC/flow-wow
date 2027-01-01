-------------------------------------------------------------------------------
-- Flow - UI/ChoiceLines.lua
-- (26.53.219) Lines of choices on a page: a name and the things to choose from beside each other, or a row of ticks. The pages of Flow HUD
-- (EditPanes.lua) are all made of them: "I really like the format of the nameplate config".
--
--   local lines = ns.ui.ChoiceLines(page, { width = 850, label = 90, again = fn })     again: run after a click, to draw the page anew
--   lines:Begin(); local y = lines:Draw(rows, 40); lines:End()                         y: down from the page's top; -> where the next thing goes
--   lines:Lines(rows)                                                                   how many lines they take
--   lines:Cards(rows, cards, 40)                                                        the same rows in cards, each with a small heading, in two
--                                                                                       columns (26.53.239). -> where the next thing goes
--   lines:CardsHigh(rows, cards)                                                        how high that is
--   cards = { { key, title, col (1 or 2) }, ... }: a row goes to the card named in its `card`, in the order of the rows; a card without any isn't
--   there. Its column is fixed, so nothing jumps to the other side when a choice brings more lines. said: the heading says its label already.
--
-- A row: { label, options = { { value, words, tip }, ... }, get = fn, set = fn(value), tip (for options without one), under (a step in) }
--     or { label (or none), ticks = { { label, tip (words or a function), get, set = fn(on), grey } } }
--     or { label, drop = def }: a dropdown, for many to pick from by eye (ns.ui.Drop, UI/Drop.lua); up = true: its list opens upward
--     or { head = "words" }
-- key: what a self-test or another file finds it by. What doesn't fit on a line goes on the next. cols = 2 on a row of ticks: that many
-- under each other in columns, for ticks with long words (cut to their column, whole in the tooltip).
--
-- lines.radios, lines.ticks, lines.drops: what's drawn (the first `n` of each), every one with its row or tick as `def`, and a radio its option.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.CHOICE_ROW, U.CHOICE_LABEL = 20, 90
-- Cards: from the page's edge and between two; inside one at the left, over and under; its heading's line; the labels' room; what a round choice
-- and a tick take besides their words.
U.CARD = { edge = 12, gap = 8, pad = 8, top = 5, foot = 5, head = 18, label = 84, round = 28, tick = 34 }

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
local function wide(L, s, tick) return ns.plateSquare.Wide(s, 10) + (L.card and (tick and U.CARD.tick or U.CARD.round) or 38) end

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
local function dropped(L, row, x, y)
    local pool = L.drops
    pool.n = pool.n + 1
    local d = pool[pool.n]
    if not d then d = U.Drop(L.page); pool[pool.n] = d end
    d.def = row
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", x, -y)
    d:Put(row.drop, U.DROP_W, row.up)
    d:Show()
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
    if not font and L.card then l:SetTextColor(unpack(ns.theme.muted, 1, 3)) end          -- (quieter than the heading over them)
    l:Show()
end
-- Where everything of a row goes. -> places, how many lines, their widths
local function flow(L, row)
    if row.head then return nil, 1 end
    local c = L.card
    local left, label = c and c.x + U.CARD.pad or 14, c and U.CARD.label or L.label
    local named = row.label and not (c and row.said)
    local from, room, widths = left + (row.ticks and (named and label - 3 or -3) or label), c and c.x + c.w - 4 or L.width - 8, {}
    if row.drop then return { { from, 1 } }, 1, { U.DROP_W } end
    for i, d in ipairs(row.ticks or row.options) do widths[i] = row.cols and math.floor((room - from) / row.cols) or wide(L, row.ticks and d.label or d[2], row.ticks ~= nil) end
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
-- The cards there are now, each with its rows, its place and its height. -> them, how high the higher column is
local function dealt(L, rows, cards)
    local K, out, foot = U.CARD, {}, { 0, 0 }
    local w = math.floor((L.width - 2 * K.edge - K.gap) / 2)
    for _, card in ipairs(cards) do
        local own = {}
        for _, row in ipairs(rows) do if row.card == card.key then own[#own + 1] = row end end
        if #own > 0 then
            local col = card.col or 1
            local d = { title = card.title, rows = own, x = K.edge + (col - 1) * (w + K.gap), y = foot[col], w = w }
            L.card = d
            d.h = K.top + K.head + L:Lines(own) * L.row + K.foot
            L.card = nil
            foot[col] = d.y + d.h + K.gap
            out[#out + 1] = d
        end
    end
    return out, math.max(0, math.max(foot[1], foot[2]) - K.gap)
end
function CL:CardsHigh(rows, cards) return (select(2, dealt(self, rows, cards))) end
function CL:Cards(rows, cards, y)
    local K, pool = U.CARD, self.grounds
    local list, high = dealt(self, rows, cards)
    for _, d in ipairs(list) do
        pool.n = pool.n + 1
        local g = pool[pool.n]
        if not g then
            g = self.page:CreateTexture(nil, "BACKGROUND")
            pool[pool.n] = g
        end
        local c = ns.theme.CARD
        g:SetColorTexture(c[1], c[2], c[3], c[4])
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", d.x, -(y + d.y))
        g:SetSize(d.w, d.h)
        g:Show()
        g.title = d.title
        words(self, d.title, d.x + K.pad, y + d.y + K.top - 3, "GameFontNormal")
        self.card = d
        self:Draw(d.rows, y + d.y + K.top + K.head)
        self.card = nil
    end
    return y + high
end
function CL:Draw(rows, y)
    local card = self.card
    local left = card and card.x + U.CARD.pad or 14
    for _, row in ipairs(rows) do
        local at, lines, widths = flow(self, row)
        if row.head then words(self, row.head, left, y, "GameFontNormal")
        elseif row.label and not (card and row.said) then words(self, row.label, left + (row.under and 10 or 0), y) end
        if row.drop then dropped(self, row, at[1][1], y + 1) end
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
    for _, pool in ipairs({ self.radios, self.ticks, self.drops }) do
        for i = 1, pool.n do
            local c = pool[i]
            if c.def.key == key and (value == nil or c.option and c.option[1] == value) then return c end
        end
    end
end
function U.ChoiceLines(page, o)
    local L = { page = page, width = o.width, label = o.label or U.CHOICE_LABEL, row = o.row or U.CHOICE_ROW, again = o.again,
        radios = { n = 0 }, ticks = { n = 0 }, drops = { n = 0 }, labels = { n = 0 }, heads = { n = 0 }, grounds = { n = 0 } }
    L.pools = { L.radios, L.ticks, L.drops, L.labels, L.heads, L.grounds }
    for k, fn in pairs(CL) do L[k] = fn end
    return L
end
