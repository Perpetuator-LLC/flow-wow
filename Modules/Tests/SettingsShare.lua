-- Self-tests for settings export and import (ported from Z-Flow). Same harness as Modules/Tests.lua (ns:Register("test", ...)).
-- The clicks run on rows of the tests' own (their own get/set), never on a real setting; anything touched is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- Rows of the test's own: A off, B on, C (with a note on its label) off.
local function standIn()
    local v = { A = false, B = true, C = false }
    local function row(k, label, id)
        return { label = label, id = id, get = function() return v[k] end, set = function(x) v[k] = x end }
    end
    local rows = { ["Test tick A"] = row("A", "Test tick A"), ["Test tick B"] = row("B", "Test tick B"),
                   ["Test tick C"] = row("C", "Test tick C (not checked in game yet)") }
    return rows, v
end

ns:Register("test", "settings share: the line reads back, bad text is refused, the preview counts changes", function(t)
    local SS = ns.settingsShare
    local line = SS.Encode({ { label = "Your leader is far away", value = true }, { label = "Quiet", value = false } })
    t:ok(not line:find("|", 1, true), "no | in the line")
    local got = SS.Decode(line)
    t:ok(got ~= nil, "reads back")
    t:eq(got.items[1].label, "Your leader is far away", "label round-trips")
    t:eq(got.items[2].value, false, "off stays off")
    t:eq(SS.Decode("hello"), nil, "not an export: nothing read")
    t:eq(SS.Decode(SS.HEADER .. ";a=1;END:2"), nil, "wrong END count: nothing read")
    local bad = SS.Decode(SS.HEADER .. ";a=2;b=1;b=0;END:3")
    t:eq(#bad.items, 1, "only the good part kept")
    t:eq(#bad.skipped, 2, "bad value and repeat skipped")
    t:eq(SS.Unescape("a%2"), nil, "broken escape refused")
    local noted = SS.Decode("# Flow settings: 2 of Flow's ticks. Copy all of it.\n" .. line)
    t:ok(noted ~= nil and #noted.items == 2, "the export's own first line of words is left out")
    t:eq(SS.Decode("# just words"), nil, "words alone: nothing read")
    local v = false
    local rows = { A = { get = function() return v end, set = function(x) v = x end }, B = { get = function() return true end, set = function() end } }
    local plan = SS.Plan(rows, { items = { { label = "A", value = true }, { label = "B", value = true }, { label = "C", value = true } }, skipped = {} })
    t:eq(SS.PlanText(plan), "1 will change, 1 skipped, 1 already the same.", "the preview")
    SS.Apply(plan)
    t:eq(v, true, "applied through the row's own set")
end)

ns:Register("test", "settings share: the preview names every change (off -> on) and every skipped name; a reworded note still matches", function(t)
    local SS = ns.settingsShare
    t:eq(SS.Bare("Sell with my Flow key (experimental)"), "Sell with my Flow key", "a trailing note isn't part of the name")
    t:eq(SS.Bare("A Copy button (not checked in game yet)"), "A Copy button", "nor this one")
    t:eq(SS.Bare("Short item tooltips (hold Ctrl for everything)"), "Short item tooltips (hold Ctrl for everything)", "other brackets are the name")
    t:eq(SS.Key({ label = "Words (experimental)", id = "loot.words" }), "loot.words", "a row's id, when it has one, is its name")
    t:eq(SS.Key({ label = "Words (experimental)" }), "Words", "else its bare label")
    local rows, v = standIn()
    local got = { items = { { label = "Test tick A", value = true }, { label = "Test tick B", value = false },
                            { label = "Test tick C (experimental)", value = false },
                            { label = "Gone |cffff0000tick", value = true }, { label = "Gone too", value = false } },
                  skipped = { { part = "x=2", why = "not written as name=1 or name=0" } } }
    local plan = SS.Plan(rows, got)
    t:eq(#plan.changes, 2, "two would change"); t:eq(plan.same, 1, "the one with another note on its label is found, and is the same")
    t:eq(#plan.skipped, 3, "the badly written part and both unknown names")
    local text = table.concat(SS.PreviewLines(plan), "\n")
    t:ok(text:find("Test tick A: off -> on", 1, true) ~= nil, "a change by its label: off -> on")
    t:ok(text:find("Test tick B: on -> off", 1, true) ~= nil, "and on -> off")
    t:ok(text:find("Gone too (no Flow tick has this name)", 1, true) ~= nil, "every skipped name, not only the first")
    t:ok(text:find("Gone ||cffff0000tick", 1, true) ~= nil, "pasted words can't colour or link the preview")
    t:ok(text:find("x=2", 1, true) ~= nil, "the badly written part too")
    t:ok(text:find("Already the same: 1.", 1, true) ~= nil, "and how many stay")
    t:eq(v.A, false, "a preview sets nothing")
    -- A row that has since been given an id is still found by the label an older export wrote.
    local idRow = { label = "Old words", id = "x.old", get = function() return false end, set = function() end }
    local p2 = SS.Plan({ ["x.old"] = idRow }, { items = { { label = "Old words", value = true } }, skipped = {} }, { ["Old words"] = idRow })
    t:eq(#p2.changes, 1, "found by its old label")
    t:ok(SS.Covers(12):find("12 of Flow's ticks", 1, true) ~= nil and SS.Covers(12):find("not sliders", 1, true) ~= nil, "what an export holds is said plainly")
end)

ns:Register("test", "settings share: your own export read back would change nothing", function(t)
    local SS = ns.settingsShare
    local text, n = SS.ExportText()
    t:ok(text:find("^# Flow settings: " .. n .. " of Flow's ticks") ~= nil, "the first line says what it holds")
    t:ok(#text <= SS.MAX_BYTES, "and it is short enough to read back")
    local got, why = SS.Decode(text)
    t:ok(got ~= nil, "reads back" .. (why and (": " .. why) or ""))
    if not got then return end
    t:eq(#got.items, n, "every tick in it")
    local rows, alias = SS.Rows()
    local plan = SS.Plan(rows, got, alias)
    t:eq(#plan.changes, 0, "nothing would change" .. (plan.changes[1] and (": " .. tostring(plan.changes[1].label)) or ""))
    t:eq(#plan.skipped, 0, "nothing skipped" .. (plan.skipped[1] and (": " .. tostring(plan.skipped[1].part)) or ""))
    t:eq(plan.same, n, "all the same")
end)

ns:Register("test", "click: Flow Settings Import's Apply sets what the preview listed, not before a preview, not in a fight", function(t)
    local SS = ns.settingsShare
    local rows, v = standIn()
    local line = SS.Encode({ { label = "Test tick A", value = true }, { label = "Test tick B", value = true }, { label = "Nobody", value = true } })
    local was = SS.Frame() and SS.Frame():IsShown()
    with(SS, "Rows", function() return rows, {} end, function() with(SS, "InFight", function() return false end, function()
        local f = SS.ShowImport()
        t:ok(f:IsShown(), "the window opens")
        t:eq(f.head.text:GetText(), "Flow Settings Import", "named Flow Settings Import")
        t:ok(not f.apply:IsEnabled(), "nothing pasted: Apply can't be pressed")
        local click = f.apply:GetScript("OnClick")
        t:ok(pcall(click, f.apply), "pressing it anyway doesn't error")
        t:eq(v.A, false, "and sets nothing")
        -- Text in the box that no preview was shown for: a press shows the preview, sets nothing.
        f.edit:SetText(line)
        f.seen, f.plan = nil, nil
        t:ok(pcall(click, f.apply), "a press before the preview doesn't error")
        t:eq(v.A, false, "and sets nothing")
        t:ok(f:IsShown(), "the window stays")
        t:ok((f.lines:GetText() or ""):find("Test tick A: off -> on", 1, true) ~= nil, "it shows what would change")
        t:ok((f.lines:GetText() or ""):find("Nobody", 1, true) ~= nil, "and what is skipped")
        t:ok(f.apply:IsEnabled(), "now Apply can be pressed")
        with(SS, "InFight", function() return true end, function()
            t:ok(pcall(click, f.apply), "a press in a fight doesn't error")
            t:eq(v.A, false, "and sets nothing")
            t:ok((f.status:GetText() or ""):find("combat", 1, true) ~= nil, "it says why")
        end)
        t:ok(pcall(click, f.apply), "the press out of a fight doesn't error")
        t:eq(v.A, true, "the listed change is set, through the row's own set")
        t:eq(v.B, true, "what was the same stays")
        t:ok(not f:IsShown(), "and the window closes")
        -- A line that changes nothing leaves Apply off.
        SS.Preview(f, SS.Encode({ { label = "Test tick B", value = true } }))
        t:ok(not f.apply:IsEnabled(), "nothing would change: Apply can't be pressed")
        f.edit:SetText("")
        SS.Preview(f, "")
    end)
    end)
    local f = SS.Frame()
    if f and not was then f:Hide() end
end)

ns:Register("test", "click: /flow export settings opens Flow Copy with the text, /flow import settings opens Flow Settings Import", function(t)
    local SS, C = ns.settingsShare, ns.copyBox
    local copyWas = C.Frame() and C.Frame():IsShown()
    local importWas = SS.Frame() and SS.Frame():IsShown()
    t:ok(pcall(ns.commands.export, "settings"), "/flow export settings doesn't error")
    local box = C.Frame()
    t:ok(box and box:IsShown(), "Flow Copy opens")
    t:ok(box and (box.text or ""):find(SS.HEADER, 1, true) ~= nil, "with the export in it")
    t:ok(box and (box.text or ""):find("of Flow's ticks", 1, true) ~= nil, "and what it holds")
    if box and not copyWas then box:Hide() end
    t:ok(pcall(ns.commands.import, "settings"), "/flow import settings doesn't error")
    local f = SS.Frame()
    t:ok(f and f:IsShown(), "Flow Settings Import opens")
    t:ok(f and not f.apply:IsEnabled(), "with nothing to apply yet")
    if f and not importWas then f:Hide() end
    t:ok(pcall(ns.commands.import, ""), "/flow import alone only says how")
end)
