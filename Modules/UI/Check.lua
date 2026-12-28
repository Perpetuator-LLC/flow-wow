-------------------------------------------------------------------------------
-- Flow - UI/Check.lua
-- (26.52.57) A tick, or one of a few choices, with its words: Flow Buttons and Flow Edit Mode's options.
--
--   local c = ns.ui.Check(parent, { onClick = fn(c), radio = true })
--   c:SetPoint(...); c:Put("Swing timer on every press", 260, on, { "Swing timer", "What it does." }, enabled)
--
-- The house rules, built in (docs/UI.md):
--   * a click on the words is a click on the box;
--   * the words keep to the width they're given: cut with "..." when they're longer, and whole in the tooltip;
--   * a choice (radio) is round, a tick square: never told apart by colour alone;
--   * with no words ("") it's the box alone, and only the box is clicked: a row that does something else (26.53.7);
--   * one that can't be changed now is grey, box and words, and its tooltip still says why.
-- A setting has its own: ns.settings:AddCheck.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.CHECK = 22        -- the box
U.CHECK_GAP = 2     -- between the box and its words
local RADIO = "Interface\\Buttons\\UI-RadioButton"

-- Pure: a tooltip's lines for a tick: its whole words first (they may be cut on the row), then what it does.
-- tip: a sentence, a list of lines (the first is its title), or nil.
function U.CheckTip(words, tip)
    if type(tip) == "table" then return tip end
    return { words, tip }
end

local function pic(c, set, get, left, right)
    c[set](c, RADIO)
    local t = c[get](c)
    if t and t.SetTexCoord then t:SetTexCoord(left, right, 0, 1) end
end

function U.Check(parent, opts)
    opts = opts or {}
    local c
    if opts.radio then
        c = CreateFrame("CheckButton", nil, parent)
        c:SetSize(16, 16)
        pic(c, "SetNormalTexture", "GetNormalTexture", 0, 0.25)
        pic(c, "SetCheckedTexture", "GetCheckedTexture", 0.25, 0.5)
        pic(c, "SetHighlightTexture", "GetHighlightTexture", 0.5, 0.75)
    else
        c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        c:SetSize(U.CHECK, U.CHECK)
    end
    c.radio = opts.radio and true or false
    c.label = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    c.label:SetPoint("LEFT", c, "RIGHT", U.CHECK_GAP + (opts.radio and 3 or 0), 0)
    c.label:SetJustifyH("LEFT")
    c.label:SetWordWrap(false)
    c:SetScript("OnClick", function(self) if opts.onClick then opts.onClick(self) end end)
    ns.TipOnHover(c, function() return c.lines or {} end)
    -- words, width: the row's, box and all; on: ticked; tip: see U.CheckTip; enabled: false when it can't be changed.
    function c:Put(words, width, on, tip, enabled)
        local room = math.max(20, (width or 200) - self:GetWidth() - U.CHECK_GAP - 6)
        self.label:SetText(words)
        self.label:SetWidth(room)
        self:SetHitRectInsets(0, words == "" and 0 or -room, 0, 0)
        self:SetChecked(on and true or false)
        self:SetEnabled(enabled ~= false)
        local k = enabled ~= false and 1 or 0.5
        self.label:SetTextColor(k, k, k)
        if self.SetMotionScriptsWhileDisabled then self:SetMotionScriptsWhileDisabled(true) end
        self.lines = U.CheckTip(words, tip)
    end
    return c
end
