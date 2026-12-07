-- Flow Quest Log opened on one quest (0.35.792).
--
-- "From the Flow view, when we click on a quest, I think the select in quest log should open up the Flow
-- Quest Log." The step card's quest link (Nav.lua, N.QuestLink) calls QR.Select(id): Flow Quest Log opens
-- with every quest, scrolled so that quest is in view, and its row lit in Flow's orange until you open
-- the log another way. (Its own file so Flow Quest Log's file stays its own: it only adds to it.)

local _, ns = ...
local QR = ns.questReview

-- Pure: where to scroll so row `index` of `count` sits near the top (two rows above it), for `shown` rows.
function QR.ScrollFor(index, count, shown)
    if not index then return 0 end
    return math.max(0, math.min(index - 3, (count or 0) - (shown or QR.ROWS)))
end

QR.picked = nil
-- Light the picked quest's row, wherever the list is scrolled.
function QR.MarkPicked()
    local f = QR._Frame()
    for _, b in ipairs(f and f.rows or {}) do
        if not b.flowPicked then
            b.flowPicked = b:CreateTexture(nil, "BACKGROUND")
            b.flowPicked:SetAllPoints()
            local c = ns.theme.arrow
            b.flowPicked:SetColorTexture(c[1], c[2], c[3], 0.28)
        end
        b.flowPicked:SetShown(QR.picked ~= nil and b:IsShown() and b.row ~= nil and b.row.id == QR.picked)
    end
end
-- Painting the rows lights the picked one too (scrolling repaints).
local paint = QR.Paint
function QR.Paint(...)
    paint(...)
    pcall(QR.MarkPicked)
end
-- Opened another way: nothing picked.
local show = QR.Show
function QR.Show(self, only, ...)
    QR.picked = nil
    return show(self, only, ...)
end

-- Open Flow Quest Log on quest `id`. -> the window
function QR.Select(id)
    local f = QR:Show()
    QR.picked = id
    -- (0.35.806) The rows the headers let through: a filter that hides this quest is cleared, so it's there.
    local function find(rows)
        for i, r in ipairs(rows) do if r.id == id then return i end end
    end
    local rows = f.shown or f.list or {}
    local index = find(rows)
    if not index and find(f.list or {}) and QR.filters then
        QR.filters.log = {}
        QR.Paint()
        rows = f.shown or f.list or {}
        index = find(rows)
    end
    QR.offset = QR.ScrollFor(index, #rows, QR.ROWS)
    QR.Paint()
    return f
end
