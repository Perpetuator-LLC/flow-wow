-- Self-tests for a quest's text beside Flow Quest Log (Quests/QuestText.lua, 26.52.26). Same harness as
-- Modules/Tests.lua. The game's calls are QT.env's functions, so the tests hand in their own and never touch the game's.

local _, ns = ...

local with = ns.tests.With

-- A client with these quests in the log. quests: { [id] = { title, level, header, objectives, complete, desc, obj, rewards } }.
-- opts.byIndex == false: the text only comes for the selected quest; opts.asks: Questie's words by id.
local function client(quests, opts)
    opts = opts or {}
    local env = { sel = opts.sel or 0, selects = {}, fetched = {}, texts = 0 }
    function env.entry(id) return quests[id] end
    function env.index(id) return quests[id] and id or nil end
    function env.text(index)
        env.texts = env.texts + 1
        local q = quests[index or env.sel]
        if opts.error then return false, "it broke" end
        if index and opts.byIndex == false then return true, "", "" end
        return true, q and q.desc or "", q and q.obj or ""
    end
    function env.canSelect() return opts.noSelect ~= true end
    function env.selected() return env.sel end
    function env.select(id) env.sel = id; env.selects[#env.selects + 1] = id end
    function env.fetch(id) env.fetched[#env.fetched + 1] = id end
    function env.done(id) return opts.done ~= nil and opts.done[id] == true end
    function env.name(id) return opts.names and opts.names[id] or nil end
    function env.asks(id) return opts.asks and opts.asks[id] or nil end
    function env.rewards(id)
        return quests[id] and quests[id].rewards or { choices = {}, items = {}, spells = {}, missing = 0 }
    end
    return env
end
local function find(blocks, kind, text)
    for i, b in ipairs(blocks) do
        if (not kind or b.kind == kind) and b.text:find(text, 1, true) then return b, i end
    end
end
-- Runs fn with Flow Quest Log unfiltered and flat and Flow Quest Text closed; yours as you left them after.
local function aside(t, fn)
    ns.tests.QuestLogAside(function()
        local QR = ns.questReview
        QR.filters, QR.sortBy = { log = {}, zones = {} }, { log = "what", zones = "what" }
        local ok, err = pcall(fn)
        t:ok(ok, "ran: " .. tostring(err or ""))
    end)(t)
end

ns:Register("test", "quest text: read by its place in the log; selected only when that gives nothing, and your selection put back", function(t)
    local QT = ns.questText
    local quests = { [11] = { title = "A", desc = "Long ago...", obj = "Kill 5." }, [12] = { title = "B", desc = "", obj = "" } }
    local env = client(quests, { sel = 7 })
    local r = QT.Read(11, env, true)
    t:ok(r.desc == "Long ago..." and r.obj == "Kill 5.", "both texts")
    t:eq(#env.selects, 0, "nothing selected: its place in the log is enough")
    r = QT.Read(99, env, true)
    t:ok(r.way == nil and r.why:find("no place", 1, true) ~= nil and env.texts == 1, "not in the log: not asked, and it says so")
    -- A client that only gives the selected quest's text.
    env = client(quests, { sel = 7, byIndex = false })
    r = QT.Read(11, env, false)
    t:ok(r.way == nil and #env.selects == 0, "while it only updates, nothing is selected")
    r = QT.Read(11, env, true)
    t:eq(r.desc, "Long ago...", "just opened: read as the selected quest")
    t:eq(table.concat(env.selects, ","), "11,7", "selected, then your own quest again")
    env = client(quests, { sel = 11, byIndex = false })
    QT.Read(11, env, true)
    t:eq(#env.selects, 0, "selected by you already: left alone")
    -- None, and why.
    env = client(quests, { sel = 7 })
    r = QT.Read(12, env, true)
    t:ok(r.way == nil and r.why:find("no words", 1, true) ~= nil and env.sel == 7, "no text: " .. tostring(r.why))
    r = QT.Read(11, client(quests, { error = true, noSelect = true }), true)
    t:ok(r.way == nil and r.why:find("it broke", 1, true) ~= nil, "an error is the reason: " .. tostring(r.why))
end)

ns:Register("test", "quest text: updating never selects again, and keeps the words it has", function(t)
    local QT = ns.questText
    local quests = { [11] = { title = "A", desc = "Long ago...", obj = "Kill 5." }, [12] = { title = "B", desc = "", obj = "" } }
    local opts = { sel = 7, byIndex = false }
    local env = client(quests, opts)
    QT.Forget()
    t:eq(QT.View(11, env).desc, "Long ago...", "opened")
    t:eq(#env.selects, 2, "selected once and put back")
    for _ = 1, 5 do QT.View(11, env) end
    t:eq(#env.selects, 2, "five updates: not selected again")
    t:eq(QT.View(11, env).desc, "Long ago...", "and the text is still there")
    env = client(quests, { sel = 7 })
    for _ = 1, 3 do QT.View(12, env) end
    t:eq(#env.fetched, 1, "a quest without text is asked of the game once")
    QT.Forget()
end)

ns:Register("test", "quest text: the title, what to do with its progress, the whole text and the rewards", function(t)
    local QT = ns.questText
    local env = client({ [11] = { title = "The Den", level = 36, header = "Stonetalon", desc = "Listen well.\n\nGo.", obj = "Bring 5 keys.",
        objectives = { { text = "2/5 Key", finished = false }, { text = "1/1 Lock", finished = true } },
        rewards = { choices = { { name = "Cloak", n = 1, quality = 2, link = "item:1" }, { name = "Boots", n = 1 } },
            items = { { name = "Potion", n = 5 } }, spells = {}, money = 1250, xp = 1350, missing = 0 } } },
        { asks = { [50] = "Questie's words." }, names = { [50] = "Far Off", [51] = "Old One" }, done = { [51] = true } })
    QT.Forget()
    local b = QT.Blocks(QT.View(11, env))
    t:ok(b[1].kind == "title" and b[1].text == "The Den", "its title first")
    t:ok(find(b, "small", "Level 36, Stonetalon"), "its level and where the log has it")
    local _, at = find(b, "text", "Bring 5 keys.")
    local todo, at2 = find(b, "obj", "2 -> 5 Key")
    local _, at3 = find(b, "text", "Listen well.\n\nGo.")
    t:ok(at and at2 and at3 and at < at2 and at2 < at3, "what to do, its progress, then the whole description")
    local done = find(b, "obj", "1 -> 1 Lock")
    t:ok(done and done.done and done.text:find("|cff", 1, true) == 1 and todo and not todo.done, "a finished part is green")
    t:ok(find(b, "small", "Choose one:") and find(b, "item", "Cloak") and find(b, "item", "Boots"), "the rewards to choose from")
    t:ok(find(b, "small", "And you get:") and find(b, "item", "Potion x5") and find(b, "text", "1350 XP"), "and those you get")
    t:eq(find(b, "item", "Cloak").link, "item:1", "each with its item, for the tooltip")
    -- Ready to hand in; no text; no rewards.
    b = QT.Blocks({ inLog = true, title = "X", complete = true, desc = "D" })
    t:ok(find(b, "obj", "Ready to hand in.") and not find(b, "head", "Rewards") and not find(b, "head", "What to do"), "finished, nothing else known: only what there is")
    b = QT.Blocks({ inLog = true, title = "X" })
    t:ok(find(b, "small", "gave no text"), "no text: it says so")
    -- Not in your log: Questie's words when it's there, and never the reason twice.
    b = QT.Blocks(QT.View(50, env))
    t:ok(b[1].text == "Far Off" and find(b, "text", "Questie's words.") and find(b, "small", "once you have the quest"), "not yours yet: what it asks, and when the text comes")
    b = QT.Blocks(QT.View(51, env))
    t:ok(find(b, "small", "You've done this quest") and not find(b, "head", "What it asks"), "done, and nothing from Questie: one line")
    QT.Forget()
end)

ns:Register("test", "quest text: it stands on the side with room, clear of Flow Quest Line when it can", function(t)
    local QT = ns.questText
    local w = QT.WIDTH
    local side, room = QT.SideFor(700, 1450, 2133, w, nil)
    t:ok(side == "right" and room, "room both sides: the right")
    t:eq(QT.SideFor(1300, 2050, 2133, w, nil), "left", "the log at the right edge: the left")
    t:eq(QT.SideFor(700, 1450, 2133, w, "left"), "left", "it stays where it is while it fits")
    t:eq(QT.SideFor(100, 850, 2133, w, "left"), "right", "and moves over when it doesn't")
    t:eq(QT.SideFor(700, 1450, 2133, w, "right", { l = 1460, r = 1840 }), "left", "Flow Quest Line on the right: the left")
    t:eq(QT.SideFor(700, 1450, 2133, w, "right", { l = 900, r = 1280 }), "right", "Flow Quest Line over the log: no matter")
    t:eq(QT.SideFor(100, 850, 2133, w, "right", { l = 860, r = 1240 }), "right", "no room on the left: the right even so")
    side, room = QT.SideFor(200, 950, 1200, w, nil)
    t:ok(side == "right" and not room, "room on neither: the wider side, and the log is held in")
    t:eq(QT.WidthFor(2133, 750), QT.WIDTH, "a wide screen: its full width")
    t:eq(QT.WidthFor(1024, 750), 1024 - 750 - 2 * QT.SPACE, "a narrow one: what's left beside the log")
    t:eq(QT.WidthFor(800, 750), QT.MIN_WIDTH, "never narrower than it can be read")
end)

ns:Register("test", "click: Flow Quest Log's tests start without Flow Quest Text however you left it, and leave it so (26.52.48)", function(t)
    local QR, QT, db = ns.questReview, ns.questText, ns.db.questReview
    local env = client({ [987001] = { title = "First", desc = "The first story." }, [987002] = { title = "Second", desc = "The second story." } })
    aside(t, function() with(QT, "env", env, function() with(QR, "Rows", function() return {} end, function()
        for _, up in ipairs({ true, false }) do   -- (the log on the screen, or closed)
            for _, open in ipairs({ true, false }) do
                local as = (open and "left open" or "left closed") .. (up and ", the log up" or ", the log closed") .. ": "
                QR:Show()
                if open then QR.ShowText(987001) else QR.CloseText() end
                QR._Frame():SetShown(up)
                aside(t, function()
                    QR:Show()
                    t:ok(not QT.IsOpen() and not QT.Kept(), as .. "a test starts without it")
                    QR.ShowText(987002)
                end)
                t:eq(QT.Kept(), open, as .. "your choice after a test")
                t:eq(QR._Frame():IsShown(), up, as .. "and the log")
                QR:Show()
                t:eq(QT.IsOpen(), open, as .. "Flow Quest Log opens as you left it")
                if open then t:ok(QT.id == 987001 and db.text == true, as .. "on the quest you were reading") end
            end
        end
        local ran, err = pcall(ns.tests.QuestLogAside(function() QR.ShowText(987002); error("boom", 0) end), t)
        t:ok(not ran and err == "boom" and not QT.Kept(), "a test that fails says so, and yours is put back all the same")
    end) end) end)
end)

ns:Register("test", "click: Text on a quest's row opens its text, follows the row clicked, and closes; the step card's link opens it", function(t)
    local QR, QT, QL = ns.questReview, ns.questText, ns.questLine
    local quests = { [987001] = { title = "First", level = 30, desc = "The first story.", obj = "Do it.", objectives = { { text = "0/3 Thing" } } },
        [987002] = { title = "Second", level = 31, desc = "The second story." } }
    local env = client(quests, { names = { [987001] = "First" } })
    local lines = {}
    local function said(s) return find(QT._Panel().blocks, nil, s) ~= nil end
    aside(t, function() with(QT, "env", env, function() with(QL, "Show", function(_, id) lines[#lines + 1] = id end, function()
        local f = QR:Show()
        t:ok(not QT.IsOpen(), "Flow Quest Log opens without it until you ask")
        f.list = { { id = 987001, title = "First", word = "now", why = "on your route", level = 30, inLog = true },
                   { id = 987002, title = "Second", word = "later", why = "far off", level = 31, inLog = true },
                   { id = 987003, title = "Third", word = "later", why = "to pick up", level = 32 } }
        QR.offset = 0
        QR.Paint()
        local one, two, three = f.rows[1], f.rows[2], f.rows[3]
        t:ok(one.textLink and one.textLink:IsVisible() and one.textLink.text:GetText() == "Text", "each row has a Text link")
        t:ok(one.textLink:GetRight() <= one.mapCol:GetLeft() + 0.5 and one.lv:GetRight() <= one.textLink:GetLeft() + 0.5, "between the level and Map, over neither")
        one.textLink:GetScript("OnEnter")(one.textLink)
        t:ok((f.details:GetText() or ""):find("Read this quest", 1, true) ~= nil, "pointing at it says what it does")
        one.textLink:GetScript("OnClick")(one.textLink)
        t:ok(QT.IsOpen() and QT.id == 987001 and said("The first story."), "clicked: the quest's text")
        t:eq(#lines, 0, "and no Flow Quest Line")
        t:ok(one.textLink.on and not two.textLink.on, "its link is lit")
        t:ok(QT.Kept(), "kept open for next time")
        -- A row's click: that quest, here. (26.53.134: Flow Quest Line opened too, a window more.)
        two:GetScript("OnClick")(two)
        t:ok(#lines == 0 or (QL._Frame() and QL._Frame():IsShown()), "a row clicked: no window more")
        t:ok(QT.id == 987002 and said("The second story.") and not said("The first story."), "and the text follows")
        t:ok(two.textLink.on and not one.textLink.on, "and the lit link")
        three:GetScript("OnClick")(three)
        t:ok(said("Third") and said("once you have the quest"), "one you don't have: its name, and when the text comes")
        -- Its progress moves; then it leaves the log.
        one.textLink:GetScript("OnClick")(one.textLink)
        t:ok(said("0 -> 3 Thing"), "its progress")
        quests[987001].objectives[1].text = "2/3 Thing"
        QT.Paint()
        t:ok(said("2 -> 3 Thing"), "follows as you get on with it")
        local drawn = QT._Panel().blocks
        QT.Paint()
        t:ok(QT._Panel().blocks == drawn, "nothing new: not drawn again")
        quests[987001] = nil
        QT.Paint()
        t:ok(said("First") and not said("The first story.") and said("once you have the quest"), "dropped: no old text left standing")
        -- Closed by its X, and by the link of the quest shown.
        QT._Panel().close:GetScript("OnClick")(QT._Panel().close)
        t:ok(not QT.IsOpen() and not QT.Kept() and not one.textLink.on, "its X closes it, and it stays closed")
        one:GetScript("OnClick")(one)
        t:ok(QT.IsOpen() and QT.id == 987001, "a row clicked while it's closed: opened on that quest")
        two.textLink:GetScript("OnClick")(two.textLink)
        two.textLink:GetScript("OnClick")(two.textLink)
        t:ok(not QT.IsOpen(), "Text again on the quest shown closes it")
        -- The step card's link.
        f:Hide()
        QR.Select(987002)
        t:ok(f:IsShown() and QT.IsOpen() and QT.id == 987002 and said("The second story."), "opened on a quest: its text at once")
        quests[987002] = nil
        QT.Paint()
        t:ok(said("Second"), "handed in or dropped, it still has its name")
        quests[987002] = { title = "Second", level = 31, desc = "The second story." }
        QT.Paint()
        f:Hide()
        t:ok(not QT._Panel():IsVisible(), "it closes with Flow Quest Log")
        QR:Show()
        t:ok(QT._Panel():IsVisible() and said("The second story."), "and comes back with it")
    end) end) end)
end)

ns:Register("test", "click: a quest's text fits its panel, very long or none, on the screen beside the log", function(t)
    local QR, QT, W = ns.questReview, ns.questText, ns.windows
    local long = ("Listen well, for the road is long and the night is dark. "):rep(120) .. ("x"):rep(400)
    local env = client({ [987001] = { title = ("A Very Long Title Indeed "):rep(6), level = 30, desc = long, obj = long:sub(1, 600),
        objectives = { { text = "0/3 " .. ("Thing "):rep(30) } },
        rewards = { choices = {}, spells = {}, missing = 0, xp = 10, items = { { name = ("Blade "):rep(30), n = 1, quality = 3, link = "item:6948" } } } },
        [987002] = { title = "Short" } })
    aside(t, function() with(QT, "env", env, function()
        local f = QR:Show()
        QR.ShowText(987001)
        local p = QT._Panel()
        -- (Measured by each part's own place in the list: the game settles a scrolled list on the screen a frame later.)
        local w, last, n = p.body:GetWidth(), 0, 0
        t:ok(w > 50 and w <= p:GetWidth() - QT.SIDE - QT.BAR + 0.5, "the words' width leaves room for the scroll bar")
        for _, fs in ipairs(p.texts) do
            if fs:IsShown() then
                n = n + 1
                local wide = fs.GetWrappedWidth and fs:GetWrappedWidth() or 0
                local _, _, _, x, y = fs:GetPoint(1)
                t:ok(x == 0 and fs:GetWidth() <= w + 0.5 and wide <= w + 1, string.format("text %d inside the panel (%.0f of %.0f)", n, wide, w))
                t:ok(-y >= last - 0.5, "under the one before")
                last = -y + fs:GetStringHeight()
            end
        end
        local item = p.items[1]
        t:ok(item and item:IsShown() and item:GetWidth() <= w + 0.5 and item.text:GetNumPoints() == 2, "a long item name is cut at the panel's edge")
        t:ok(p.body:GetHeight() > p.scroll:GetHeight(), "too long for the panel: it scrolls")
        t:ok(p.body:GetHeight() >= last - 0.5, "all the way to its last line")
        item:GetScript("OnEnter")(item)
        t:ok(GameTooltip:IsShown(), "pointing at a reward shows its tooltip")
        item:GetScript("OnLeave")(item)
        ns.tests.AltClicks(t, "a reward", item, 6948)
        -- Beside the log, part of its window, and on the screen.
        t:ok(p:GetLeft() >= f:GetRight() or p:GetRight() <= f:GetLeft(), "beside the log, not over it")
        t:ok(p:GetLeft() >= -1 and p:GetRight() <= UIParent:GetWidth() + 1, "on the screen")
        t:near(p:GetHeight(), f:GetHeight(), 1, "as tall as the log")
        t:eq(W.WindowOf(p), f, "it moves and stacks with the log")
        -- Scrolled down, then another quest: from its top.
        p.scroll:SetVerticalScroll(50)
        QR.ShowText(987002)
        t:eq(p.scroll:GetVerticalScroll(), 0, "another quest starts at its top")
        t:ok(p.body:GetHeight() < p.scroll:GetHeight() and find(p.blocks, "small", "gave no text"), "no text: a short line, nothing to scroll")
        t:ok(not item:IsShown(), "and the last quest's rewards are gone")
        QT.id = nil
        QT.Paint()
        t:ok(p.blocks[1].text == QT.HINT, "no quest picked: how to pick one")
    end) end)
end)

ns:Register("test", "quest text: your own quests read without errors, your selected quest left as it was, and none of the words in the diagnostics", function(t)
    local QT = ns.questText
    local E = QT.env
    local log = ns.quests.Log and ns.quests.Log() or {}
    local was = E.canSelect() and E.selected() or nil
    local q = log[1]
    if q then
        local ok, r = pcall(QT.Read, q.id, E, false)
        t:ok(ok and type(r) == "table" and (r.way or r.why), "a quest of yours: " .. tostring(ok and (r.way or r.why) or r))
        local okR, w = pcall(E.rewards, q.id)
        t:ok(okR and type(w) == "table" and w.items ~= nil, "its rewards: " .. (okR and "read" or tostring(w)))
    end
    if E.canSelect() then t:eq(E.selected(), was, "your quest log's selection is as it was") end
    with(QT, "reads", { { id = 5, at = "1", way = "by its place in the log", desc = 640, obj = 30, inLog = true, choices = 2, items = 1, spells = 0 },
        { id = 6, at = "2", why = "not in your log", desc = 0, obj = 0, inLog = false, asks = 44 },
        { id = 7, at = "3", why = "the game gave no words", desc = 0, obj = 0, inLog = true } }, function()
        local s = table.concat(QT.Lines(), "\n")
        t:ok(s:find("description 640 characters", 1, true) ~= nil and s:find("by its place in the log", 1, true) ~= nil, "which call gave it, and how long it was")
        t:ok(s:find("no text (the game gave no words)", 1, true) ~= nil and s:find("Questie's words, 44", 1, true) ~= nil, "and why there was none")
    end)
end)
