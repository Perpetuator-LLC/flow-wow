-- Self-tests for 26.52.1: a button's words stay inside it (Modules/TextFit.lua), and Flow Buttons' View picker is
-- sized to its words, clear of "View" (Modules/ButtonsSituations.lua, V.PlacePick).
-- "the situation select button text goes past the boundaries of the button"
-- Only Flow's own functions are stood in for (ns.menu.Open, ns.problems.Note), and put back.

local _, ns = ...

local LONG = "Travel Form, out of a fight (now)"

ns:Register("test", "textfit: words fit a button as they are, a step smaller, else cut; boxes that run into each other", function(t)
    local F, V = ns.textFit, ns.buttonsView
    local s, cut = F.Plan(80, 100)
    t:ok(s == 1 and not cut, "they fit: as they are")
    s, cut = F.Plan(105, 100)
    t:ok(s == 0.92 and not cut, "a step smaller fits: " .. tostring(s))
    s, cut = F.Plan(115, 100)
    t:ok(s == 0.85 and not cut, "two steps smaller fits: " .. tostring(s))
    s, cut = F.Plan(260, 158)
    t:ok(s == 0.85 and cut, "neither: the smallest step, cut with \"...\"")
    s, cut = F.Plan(nil, 100)
    t:ok(s == 1 and not cut, "words not measured: left as they are")
    s, cut = F.Plan(50, 0)
    t:ok(s == 1 and not cut, "a button not sized yet: left as it is")
    -- Side by side on one row.
    local label = { l = 0, r = 40, b = 0, t = 12 }
    t:eq(F.Overlap(label, { l = 36, r = 200, b = -4, t = 16 }), 4, "\"View\" 4 px into the picker")
    t:eq(F.Overlap(label, { l = 48, r = 200, b = -4, t = 16 }), 0, "8 px apart: none")
    t:eq(F.Overlap(label, { l = 0, r = 200, b = 20, t = 40 }), 0, "another row: none")
    t:eq(F.Overlap(label, nil), 0, "nothing to measure: none")
    -- A label as wide as its window covers only its words.
    local box = { l = 0, r = 400, b = 0, t = 12 }
    t:eq(F.WordsBox(box, 50, "LEFT").r, 50, "left: its words from the left")
    t:eq(F.WordsBox(box, 50, "RIGHT").l, 350, "right: from the right")
    t:eq(F.WordsBox(box, 50, "CENTER").l, 175, "centred: the middle")
    t:eq(F.WordsBox(box, 900, "LEFT").r, 400, "never wider than the label")
    t:ok(F.WordsBox(box, nil, "LEFT") == box, "not measured: the whole label")
    -- Flow Buttons' View picker: as wide as its words, within the room it has.
    t:eq(V.PickWidth(260, 400), 260 + V.PICK_PAD, "the words and room around them")
    t:eq(V.PickWidth(500, 300), 300, "never wider than the room")
    t:eq(V.PickWidth(20, 300), V.PICK_MIN, "never narrower than its narrowest")
    t:eq(V.PickWidth(nil, nil), V.PICK_MIN, "not measured: its narrowest")
    t:ok(F.Lines()[1]:find("Button words", 1, true) ~= nil, "a diagnostics line")
end)

ns:Register("test", "textfit: a Flow button's long words are drawn smaller or cut, and whole on hover", function(t)
    local F = ns.textFit
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetSize(10, 10)
    holder:SetPoint("CENTER")
    holder:SetAlpha(0)
    local ok, err = pcall(function()
        local b = ns.theme.PanelButton(holder, "OK", 80, 20)
        t:ok(b.flowFitWatched, "the shared maker watches its buttons")
        local s, cut = F.Fit(b)
        t:ok(s == 1 and not cut, "short words: as they are")
        b:SetText(LONG)
        t:ok(b.flowFit.scale == 1 and not b.flowFit.cut, "new words: whole again at once (code sizing a button to them measures them whole)")
        s, cut = F.Fit(b)
        t:ok(cut, "words far too long for 80 px: cut (" .. tostring(s) .. ")")
        t:eq(b.flowFit.full, LONG, "and the whole words kept")
        local fs = b:GetFontString()
        t:ok(fs:GetWidth() <= 80 - 2 * F.PAD + 0.5, "inside the button: " .. tostring(math.floor(fs:GetWidth())))
        -- A tip given after it was made (as ns.TipOnHover does) still gets the whole words.
        ns.TipOnHover(b, { "Its own tip" })
        local okE = pcall(b:GetScript("OnEnter"), b)
        local n = GameTooltip:NumLines() or 0
        local last = _G["GameTooltipTextLeft" .. n]
        t:ok(okE and GameTooltip:GetOwner() == b and n >= 2 and last and last:GetText() == LONG, "hover: its own tip, then the whole words")
        pcall(b:GetScript("OnLeave"), b)
        b:SetSize(400, 20)
        s, cut = F.Fit(b)
        t:ok(s == 1 and not cut, "a wider button: as they are")
        b:SetText("")
        s, cut = F.Fit(b)
        t:ok(s == 1 and not cut, "no words: nothing to fit")
    end)
    if GameTooltip:GetOwner() and GameTooltip:GetOwner():GetParent() == holder then GameTooltip:Hide() end
    holder:Hide()
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: Flow Buttons' View picker fits its words, clear of \"View\", and still opens and picks", function(t)
    if InCombatLockdown() then t:ok(true, "(in a fight: skipped)") return end
    local V, BE, M, F, S, PR = ns.buttonsView, ns.buttonEdit, ns.menu, ns.textFit, ns.situations, ns.problems
    local wasOpen = BE.active
    local sit, allOn, oldOpen, oldNote = V.sit, V.allOn, M.Open, PR and PR.Note
    local notes, got = {}, {}
    local ok, err = pcall(function()
        V.sit, V.allOn = nil, false
        if PR then PR.Note = function(kind, where, text) notes[#notes + 1] = tostring(kind) .. " " .. tostring(where) .. ": " .. tostring(text) end end
        M.Open = function(_, items) got.items = items; return true end
        local f = V:Open(1)
        local s = f and f.sitStrip
        t:ok(s ~= nil, "Flow Buttons opens with the View picker")
        if not s then return end
        -- The words that ran out of the picker in the report, on any class.
        local realName = S.Name
        S.Name = function() return LONG end
        local okD, eD = pcall(V.Fill, V)
        S.Name = realName
        t:ok(okD, "drawn with long words: " .. tostring(eD))
        F.Fit(s.pick)
        t:ok(s.pick:GetWidth() > V.PICK_MIN, "the picker grows for long words: " .. math.floor(s.pick:GetWidth()))
        local lr, pl = s.label:GetRight(), s.pick:GetLeft()
        t:ok(lr and pl and pl - lr >= V.PICK_GAP - 1, "\"View\" stands clear of it: " .. tostring(pl and lr and math.floor(pl - lr)) .. " px")
        t:ok(s.pick:GetRight() <= f:GetRight() + 0.5, "inside the window's right edge")
        t:ok(s.label:GetLeft() >= f:GetLeft() + V.EDGE + 60, "and right of \"Presses\"")
        local found = F.Check(s.pick, "a test")
        t:ok(found.past == 0, "its words inside it")
        t:ok(found.into == 0, "no label runs into it")
        t:eq(#notes, 0, "nothing for Flow Problems: " .. tostring(notes[1]))
        -- A label run into a button is noted.
        local fake = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        fake:SetPoint("LEFT", s.pick, "LEFT", 4, 0)
        fake:SetText("Overlap")
        found = F.Check(s.pick, "a test")
        fake:SetText(""); fake:Hide()
        t:ok(found.into >= 1 and notes[1] and notes[1]:find("^overlap a test") ~= nil, "a label over the picker goes on Flow Problems: " .. tostring(notes[1]))
        -- Still opens and picks.
        V:Fill()
        local okC, e = pcall(s.pick:GetScript("OnClick"), s.pick, "LeftButton")
        t:ok(okC and got.items, "a click opens the list of situations: " .. tostring(e))
        local now, other = S.Now(), nil
        for _, key in ipairs(S.Keys()) do if key ~= now then other = key break end end
        local row
        for _, it in ipairs(got.items or {}) do
            if it.radio and other and it.text:find(S.Name(other), 1, true) == 1 then row = it end
        end
        t:ok(row ~= nil, "listed: " .. tostring(other and S.Name(other)))
        if row then
            pcall(row.func)
            t:ok(V.sit == other and s.pick:GetText():find(S.Name(other), 1, true) ~= nil, "picking it names it on the picker")
            t:ok(s.label:GetRight() <= s.pick:GetLeft() + 0.5, "still clear of \"View\"")
        end
    end)
    M.Open = oldOpen
    if PR then PR.Note = oldNote end
    V.sit = sit
    pcall(V.SetAll, allOn)
    if V.SitForget then V.SitForget() end
    if not wasOpen and BE.active then BE.Leave() elseif V.Fill then pcall(V.Fill, V) end
    t:ok(ok, "ran: " .. tostring(err))
end)
