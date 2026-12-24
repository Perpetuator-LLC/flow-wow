-- Self-tests for Flow's tick with its words (Modules/UI/Check.lua, docs/UI.md).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)).

local _, ns = ...

ns:Register("test", "click: ui: a tick or a choice keeps its words to its width, tells them whole on hover, and greys when locked", function(t)
    local U = ns.ui
    t:eq(U.CheckTip("Short", "What it does")[1], "Short", "a sentence as its tip: the words are the title")
    t:eq(U.CheckTip("Short", { "The whole words", "What it does" })[1], "The whole words", "lines of its own: as they are")
    local parent = CreateFrame("Frame", nil, UIParent)
    parent:SetSize(300, 40); parent:SetPoint("CENTER")
    for _, radio in ipairs({ false, true }) do
        local kind = radio and "a choice" or "a tick"
        local clicks = 0
        local c = U.Check(parent, { radio = radio, onClick = function() clicks = clicks + 1 end })
        c:SetPoint("TOPLEFT", 0, 0)
        c:Put("Words a good deal longer than the room there is for them on this row", 160, true, "What it does")
        t:ok(c:GetChecked(), kind .. ": ticked as told")
        t:ok(c:GetWidth() + U.CHECK_GAP + c.label:GetWidth() <= 160, kind .. ": box and words within the width given")
        t:eq(c.lines[1], "Words a good deal longer than the room there is for them on this row", kind .. ": the whole words in its tooltip")
        local ok, err = pcall(c:GetScript("OnClick"), c, "LeftButton")
        t:ok(ok and clicks == 1, kind .. ": a click runs it " .. tostring(err or ""))
        c:Put("Locked", 160, false, "Why", false)
        t:ok(not c:GetChecked() and not c:IsEnabled(), kind .. ": one that can't be changed is off to clicks")
        c:Put("Free", 160, false, "What it does")
        t:ok(c:IsEnabled(), kind .. ": and back")
    end
    parent:Hide()
end)
