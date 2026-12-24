-- Self-tests for Flow's own text box (Modules/UI/TextBox.lua, 26.52.32): the keys every box answers, Tab
-- through a form, and that the windows with boxes use it.
-- (The game lets only a box you can see take the keyboard, so the test forms are shown, but see-through.)

local _, ns = ...

local FOUR = { "n", "size", "lo", "hi" }

-- A see-through window with four boxes, made once: a, b, c and d.
local form, log
local function testForm()
    if not form then
        form = CreateFrame("Frame", nil, UIParent)
        form:SetSize(300, 40); form:SetPoint("CENTER"); form:SetAlpha(0)
        form.boxes = {}
        for i, key in ipairs({ "a", "b", "c", "d" }) do
            local b = ns.ui.TextBox(form, { width = 50,
                onCommit = function(_, text) log[#log + 1] = key .. " kept " .. text end,
                onLeave = function(_, kept) log[#log + 1] = key .. (kept and " left" or " left as it was") end })
            b:SetPoint("LEFT", (i - 1) * 60, 0)
            form.boxes[key] = b
        end
    end
    log = {}
    for _, b in pairs(form.boxes) do b:Show(); b:Enable(); ns.ui.Put(b, "") end
    form:Show()
    return form.boxes
end
local function done()
    for _, b in pairs(form.boxes) do b:ClearFocus() end
    form:Hide()
end
local function press(b, key) return pcall(b:GetScript(key), b) end

ns:Register("test", "textbox: the next box in a form, round and back, past the ones you can't type in", function(t)
    local U = ns.ui
    local list = { "a", "b", "c", "d" }
    local all = function() return true end
    t:eq(U.NextBox(list, "a", false, all), "b", "Tab: the next")
    t:eq(U.NextBox(list, "d", false, all), "a", "from the last: the first")
    t:eq(U.NextBox(list, "a", true, all), "d", "Shift+Tab from the first: the last")
    t:eq(U.NextBox(list, "c", true, all), "b", "Shift+Tab: the one before")
    local notB = function(x) return x ~= "b" end
    t:eq(U.NextBox(list, "a", false, notB), "c", "one you can't type in is skipped")
    t:eq(U.NextBox(list, "c", true, notB), "a", "and on the way back")
    t:eq(U.NextBox(list, "a", false, function(x) return x == "a" end), nil, "no other to go to: nowhere")
    t:eq(U.NextBox({ "a" }, "a", false, all), nil, "a box on its own: nowhere")
    t:eq(U.NextBox(list, "x", false, all), nil, "a box that isn't in the form: nowhere")
    t:eq(U.NextBox(nil, "a", false, all), nil, "no form: nowhere")
end)

ns:Register("test", "click: textbox: Tab, Shift+Tab, Enter and Escape in a form of four boxes", function(t)
    local U = ns.ui
    local b = testForm()
    if not b.a:IsVisible() then done() return end   -- (the whole interface is hidden: no box takes the keyboard)
    t:ok(not (b.a:HasFocus() or b.b:HasFocus() or b.c:HasFocus() or b.d:HasFocus()), "none takes the keyboard by itself")
    t:ok(not b.a:IsAutoFocus(), "nor when it's shown")
    b.a:SetFocus()
    t:ok(press(b.a, "OnTabPressed") and (IsShiftKeyDown() or b.b:HasFocus()), "the Tab key goes to the next box")
    b.a:SetFocus()
    b.a:SetText("12")
    log = {}
    t:eq(U.Tab(b.a), b.b, "Tab from the first goes to the second")
    t:ok(b.b:HasFocus() and not b.a:HasFocus(), "which has the keyboard now")
    t:eq(table.concat(log, ", "), "a kept 12, a left", "what you typed is kept as you leave")
    t:eq(U.Tab(b.b, true), b.a, "Shift+Tab goes back")
    t:eq(U.Tab(b.a, true), b.d, "and round to the last")
    b.b:Hide(); b.c:Disable()
    t:eq(U.Tab(b.d), b.a, "round to the first")
    t:eq(U.Tab(b.a), b.d, "a hidden box and one switched off are skipped")
    b.a:Hide()
    t:eq(U.Tab(b.d), nil, "no other box: Tab goes nowhere")
    t:ok(b.d:HasFocus(), "and the cursor stays")
    b.a:Show(); b.b:Show(); b.c:Enable()
    -- Escape and Enter.
    U.Put(b.c, "5")
    b.c:SetFocus()
    b.c:SetText("77")
    log = {}
    t:ok(press(b.c, "OnEscapePressed"), "Escape runs")
    t:ok(b.c:GetText() == "5" and not b.c:HasFocus(), "Escape puts back what was there and leaves the box: " .. tostring(b.c:GetText()))
    t:eq(table.concat(log, ", "), "c left as it was", "and nothing is kept")
    b.c:SetFocus()
    b.c:SetText("78")
    log = {}
    t:ok(press(b.c, "OnEnterPressed"), "Enter runs")
    t:ok(b.c:GetText() == "78" and not b.c:HasFocus(), "Enter keeps it and leaves the box")
    t:eq(log[1], "c kept 78", "kept")
    -- A value of Flow's put in while you're in the box is what Escape goes back to.
    b.c:SetFocus()
    U.Put(b.c, "9"); b.c:SetText("10")
    press(b.c, "OnEscapePressed")
    t:eq(b.c:GetText(), "9", "Escape goes back to the newest value Flow put there")
    -- Escape pressed while the box doesn't have the keyboard does nothing to its next use.
    press(b.c, "OnEscapePressed")
    b.c:SetFocus(); b.c:SetText("11")
    press(b.c, "OnEnterPressed")
    t:eq(b.c:GetText(), "11", "and an Escape from before never throws away what you type next")
    done()
end)

ns:Register("test", "click: textbox: a search box's Escape empties it, then leaves; numbers, letters, tooltip and order", function(t)
    local U = ns.ui
    if not U._testRow then
        U._testRow = CreateFrame("Frame", nil, UIParent)
        U._testRow:SetSize(200, 30); U._testRow:SetPoint("CENTER"); U._testRow:SetAlpha(0)
        local r = U._testRow
        r.find = U.TextBox(r, { search = true, width = 60, tip = { "Find", "Type a name." } })
        r.find:SetPoint("LEFT")
        r.one = U.TextBox(r, { form = r, numeric = true, max = 3, width = 40, justify = "RIGHT", tip = "A number." })
        r.one:SetPoint("LEFT", 70, 0)
        r.two = U.TextBox(r, { form = r, width = 40 })
        r.two:SetPoint("LEFT", 120, 0)
    end
    local r = U._testRow
    r:Show()
    t:eq(U.boxes[r.find], r, "a box's form is the outermost frame it's in")
    t:ok(r.one:IsNumeric() and r.one:GetMaxLetters() == 3, "numbers only, three at most")
    local left, right = r.one:GetTextInsets()
    t:ok(left >= U.BOX_PAD and right >= U.BOX_PAD, "the text kept off its edges")
    if r.find:IsVisible() then
        r.find:SetFocus(); r.find:SetText("ore")
        press(r.find, "OnEscapePressed")
        t:ok(r.find:GetText() == "" and r.find:HasFocus(), "Escape in a search box: emptied first")
        press(r.find, "OnEscapePressed")
        t:ok(not r.find:HasFocus(), "and left the second time")
    end
    t:ok(press(r.one, "OnEnter") and GameTooltip:GetOwner() == r.one and GameTooltipTextLeft1:GetText() == "A number.", "its tooltip")
    press(r.one, "OnLeave")
    t:ok(press(r.find, "OnEnter") and (GameTooltip:NumLines() or 0) >= 2, "a tooltip with a title")
    press(r.find, "OnLeave")
    U.TabOrder(r, { r.two, r.find, r.one })
    t:eq(U.NextBox(U.forms[r], r.two, false, function() return true end), r.find, "another order can be set")
    U.TabOrder(r, { r.find, r.one, r.two })
    r.find:ClearFocus()
    r:Hide()
end)

ns:Register("test", "click: Flow Price Ladder: Tab and Shift+Tab go through its four boxes, Escape puts back Flow's number", function(t)
    if InCombatLockdown() then return end
    local LD, U = ns.priceLadder, ns.ui
    local was = LD._Frame()
    was = was and was:IsShown() and was.row or nil
    LD.Open({ id = 999993, name = "Test Bloom", count = 200, have = 200, each = 99, seen = 100 })
    local f = LD._Frame()
    t:ok(f and f:IsShown(), "it opens")
    if not f then return end
    t:eq(#(U.forms[f] or {}), 4, "its four boxes are one form")
    if f.boxes.n:IsVisible() then
        f.boxes.n:SetFocus()
        for i = 1, 4 do
            local from, to = f.boxes[FOUR[i]], f.boxes[FOUR[i % 4 + 1]]
            t:ok(U.Tab(from) == to and to:HasFocus(), "Tab from " .. FOUR[i] .. " to " .. FOUR[i % 4 + 1])
        end
        for i = 4, 1, -1 do
            local from, to = f.boxes[FOUR[i % 4 + 1]], f.boxes[FOUR[i]]
            t:ok(U.Tab(from, true) == to, "Shift+Tab back to " .. FOUR[i])
        end
        f.boxes.size:SetFocus(); f.boxes.size:SetText("7")
        press(f.boxes.size, "OnEscapePressed")
        t:eq(f.boxes.size:GetText(), "20", "Escape: Flow's 20 again")
        for _, b in pairs(f.boxes) do b:ClearFocus() end
    end
    f:Hide()
    if was then LD.Open(was) end
end)

-------------------------------------------------------------------------------
-- 26.52.33: every box of Flow's on it.
-------------------------------------------------------------------------------
local with = ns.tests.With

ns:Register("test", "click: textbox: many lines: Escape keeps your words, a text to copy can't be changed", function(t)
    local U = ns.ui
    if not U._testArea then
        local w = CreateFrame("Frame", nil, UIParent)
        w:SetSize(200, 80); w:SetPoint("CENTER"); w:SetAlpha(0)
        w.scroll = CreateFrame("ScrollFrame", nil, w)
        w.scroll:SetPoint("TOPLEFT"); w.scroll:SetSize(180, 40)
        w.write = U.TextArea(w.scroll, { max = 200 })
        w.copy = U.TextArea(w, { readOnly = function() return w.lock end })
        w.copy:SetPoint("BOTTOMLEFT"); w.copy:SetSize(180, 30)
        U._testArea = w
    end
    local w = U._testArea
    w.lock = true
    w:Show()
    t:ok(w.write:IsMultiLine() and not w.write:IsAutoFocus() and w.write:GetMaxLetters() == 200, "many lines, never taking the keyboard by itself")
    t:ok(w.scroll:GetScrollChild() == w.write and math.abs(w.write:GetWidth() - w.scroll:GetWidth()) < 2, "as wide as its scroll frame")
    if w.write:IsVisible() then
        t:ok(pcall(w.scroll:GetScript("OnMouseDown"), w.scroll) and w.write:HasFocus(), "a click on the empty part puts the cursor in it")
        w.write:SetText("one\ntwo")
        press(w.write, "OnEscapePressed")
        t:ok(w.write:GetText() == "one\ntwo" and not w.write:HasFocus(), "Escape leaves it, your words still there")
        w.write:SetFocus()
        t:eq(U.Tab(w.write), w.copy, "Tab goes on to the next box")
    end
    U.Put(w.copy, "copy me")
    w.copy:SetText("copy meX")
    pcall(w.copy:GetScript("OnTextChanged"), w.copy, true)
    t:eq(w.copy:GetText(), "copy me", "to copy: what's typed is put back")
    w.lock = false
    w.copy:SetText("mine")
    pcall(w.copy:GetScript("OnTextChanged"), w.copy, true)
    t:eq(w.copy:GetText(), "mine", "to write in: it stays")
    w.write:ClearFocus(); w.copy:ClearFocus()
    w.write:SetText("")
    w:Hide()
end)

ns:Register("test", "click: Flow Look: Tab goes from the mob to the key and back, Escape puts the key back", function(t)
    if InCombatLockdown() then return end
    local L, U = ns.look, ns.ui
    local f = L.OpenAsk()
    t:ok(f and f:IsShown(), "it opens")
    if not f then return end
    t:eq(#(U.forms[f] or {}), 2, "the mob and the key are one form")
    if f.box:IsVisible() then
        t:ok(f.box:HasFocus(), "the cursor in the mob's box")
        t:eq(U.Tab(f.box), f.keyBox, "Tab: the key")
        t:eq(U.Tab(f.keyBox), f.box, "Tab again: the mob")
        t:eq(U.Tab(f.box, true), f.keyBox, "Shift+Tab: the key")
        local was = f.keyBox:GetText()
        f.keyBox:SetText("CTRL-F"); f.keyBox.bound = "CTRL-F"
        press(f.keyBox, "OnEscapePressed")
        t:ok(f.keyBox:GetText() == was and f.keyBox.bound == nil and f:IsShown(), "Escape in the key's box: the key from before, the window still open")
        f.box:SetFocus()
        press(f.box, "OnEscapePressed")
        t:ok(not f:IsShown(), "Escape in the mob's box closes the window")
    end
    f:Hide()
end)

ns:Register("test", "click: Flow Batch: Tab goes down the counts, Escape puts one back, Enter keeps it", function(t)
    local B, U = ns.craftBatch, ns.ui
    local f = B.Frame()
    local shown, picks = f:IsShown(), B.picks
    local rows = { { recipe = "Test Rod", count = 5, reagents = {} }, { recipe = "Test Ring", count = 3, reagents = {} } }
    local ok, err = pcall(with, B, "CurrentRows", function() return rows, "Testing", UIParent end, function()
        B.picks = { ["Test Rod"] = 2, ["Test Ring"] = "all" }
        f:Show()
        B:Refresh()
        local one, two = f.rows[1], f.rows[2]
        t:ok(one and two and one.count:GetText() == "2" and two.count:GetText() == "", "two rows with their counts")
        if not (one and one.count:IsVisible()) then return end
        one.count:SetFocus()
        one.count:SetText("4")
        t:eq(U.Tab(one.count), two.count, "Tab: the row below")
        t:eq(B.picks["Test Rod"], 4, "the count you typed is kept")
        two.count:SetText("1")
        press(two.count, "OnEscapePressed")
        t:ok(B.picks["Test Ring"] == "all" and two.count:GetText() == "", "Escape: as it was")
        two.count:SetFocus(); two.count:SetText("2")
        press(two.count, "OnEnterPressed")
        t:ok(B.picks["Test Ring"] == 2 and not two.count:HasFocus(), "Enter keeps it")
    end)
    t:ok(ok, "Flow Batch's rows work" .. (ok and "" or (": " .. tostring(err))))
    B.picks = picks
    f:Hide()
    if shown then B:Open() end
end)

-- Every box in a Flow window, however deep.
local function boxesIn(f, out, depth)
    if depth > 12 then return out end
    for _, c in ipairs({ f:GetChildren() }) do
        if c:GetObjectType() == "EditBox" then out[#out + 1] = c end
        boxesIn(c, out, depth + 1)
    end
    return out
end

ns:Register("test", "textbox: every box in a Flow window is Flow's own, and Tab goes round every form with more than one", function(t)
    if InCombatLockdown() then return end
    local U, W = ns.ui, ns.windows
    -- The windows with boxes: one not made yet is opened once and closed; one you have is left alone.
    local AC, P, LD, FB = ns.askClaude, ns.posting, ns.priceLadder, ns.feedback
    for _, w in ipairs({
        { LD._Frame, function() LD.Open({ id = 999993, name = "Test Bloom", count = 20, have = 20, each = 99, seen = 100 }) end },
        { function() return _G.FlowLookAsk end, function() ns.look.OpenAsk() end },
        { function() return AC.box end, function() AC:Open() end },
        { FB.Window, function() FB.Open() end },
        { ns.craftBatch._Frame, function() ns.craftBatch.Frame() end },
        { ns.planView._Frame, function() ns.planView.Show() end },
    }) do
        if not w[1]() then
            local ok, err = pcall(w[2])
            local f = w[1]()
            t:ok(ok and f ~= nil, "a window with a box opens" .. (ok and "" or (": " .. tostring(err))))
            if f then f:Hide() end
        end
    end
    if not (P._Frame and P._Frame()) then
        local putBack = ns.auctionHub.Keep()
        pcall(P.Open, P)
        putBack()
    end
    local n = 0
    for _, f in ipairs(W.list) do
        for _, b in ipairs(boxesIn(f, {}, 0)) do
            n = n + 1
            t:ok(U.boxes[b] ~= nil, "a box in " .. tostring(f:GetName() or "a Flow window") .. " is made by ns.ui (docs/UI.md)")
        end
    end
    t:ok(n >= 6, "it looked at them: " .. n)
    local all = function() return true end
    local forms = 0
    for form, list in pairs(U.forms) do
        if #list > 1 then
            forms = forms + 1
            local name = tostring(form.GetName and form:GetName() or "a form")
            for _, back in ipairs({ false, true }) do
                local seen, at, count = {}, list[1], 0
                while at and not seen[at] do seen[at] = true; count = count + 1; at = U.NextBox(list, at, back, all) end
                t:ok(at == list[1] and count == #list, name .. ": " .. (back and "Shift+Tab" or "Tab") .. " goes through all " .. #list .. " and round")
            end
            for _, b in ipairs(list) do t:ok(b:GetScript("OnTabPressed") ~= nil, name .. ": each box answers Tab") end
        end
    end
    t:ok(forms >= 4, "Flow Price Ladder, Flow Look, Flow Chat and Flow Auctions' rows among them: " .. forms)
    local r = P._Frame and P._Frame() and P._Frame().rows[1]
    if r then
        local list = U.forms[r]
        t:ok(list and #list == 4 and list[1] == r.gold and list[2] == r.silver and list[3] == r.copper and list[4] == r.count,
            "a Flow Auctions row keeps its own order: gold, silver, copper, how many")
    end
end)
