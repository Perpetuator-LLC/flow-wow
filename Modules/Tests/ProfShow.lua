-- Self-tests: the way profession steps show holds in every route mode (0.35.822).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- "I told Claude that I want the professions to be on the minimap only, and it's showing up ... like
-- it's the next thing I need to do. But it's in the custom map." 0.35.367 turned the profession split
-- off on every custom route, so "Pick Liferoot: Herbalism 190 -> 225" was step 1 of "Custom route: Hate
-- the Hatefury" in the Flow Router, the arrow, the banner and the Flow Tracker.

local _, ns = ...

local with = ns.tests.With

local HERB = { key = "skill:Herbalism:190", provider = "skillplan", text = "Pick Liferoot: Herbalism 190 -> 225" }
local ORE = { key = "skill:Mining:190", provider = "skillplan", text = "Mine Iron Deposit: Mining 190 -> 225" }
local TRAIN = { key = "train:Herbalism", provider = "errands", text = "Train Artisan Herbalism" }
local QUEST = { key = "6:1", provider = "questie", text = "[33] Hate the Hatefury" }
local TURNIN = { key = "6:done", provider = "questie", text = "[33] Turn in: Hate the Hatefury" }

-- Each route mode as Flow sees it at the split: a custom route's state and your picked step.
--   active: a custom route is the route; idle: it waits (your usual route shows); keys: its one-step lines
local MODES = {
    { name = "Shortest", active = false },
    { name = "Shortest", active = false },
    { name = "Custom route (quest lines)", active = true, keys = {} },
    { name = "Only the dungeon run", active = true, keys = {} },   -- (a dungeon line has no key of its own)
    { name = "a picked quest step", active = false, first = QUEST.key },
    { name = "Custom route, waiting", active = true, idle = true, keys = { [HERB.key] = true } },
}

local function split(mode, list)
    local N, F = ns.nav, ns.focus
    local out = {}
    with(F, "Active", function() return mode.active end, function()
        with(F, "idle", mode.idle, function()
            with(F, "LineKeys", function() return mode.keys or {} end, function()
                with(N, "selection", mode.first and { first = mode.first } or nil, function()
                    out.quest, out.prof = N.SplitProfessions(list, true, N.PickedKeep())
                end)
            end)
        end)
    end)
    return out.quest, out.prof
end
local function has(list, g)
    for _, x in ipairs(list or {}) do if x == g then return true end end
    return false
end

ns:Register("test", "professions: on the minimap only (or an arrow of their own) holds in every route mode, the Custom route too", function(t)
    local N = ns.nav
    for _, mode in ipairs(MODES) do
        local quest, prof = split(mode, { QUEST, HERB, TRAIN, TURNIN })
        t:ok(not has(quest, HERB) and has(prof, HERB), mode.name .. ": the herb step is off the main route (minimap, needle or small arrow)")
        t:ok(has(quest, TRAIN) and not has(prof, TRAIN), mode.name .. ": training stays on it, by the Trainers tick (26.53.42)")
        t:ok(has(quest, QUEST) and has(quest, TURNIN) and quest[1] == QUEST, mode.name .. ": the quest steps keep the main arrow")
    end
    -- What you picked yourself is the exception: it is your route.
    local quest = split({ name = "picked", active = true, keys = { [HERB.key] = true } }, { QUEST, HERB, ORE })
    t:ok(has(quest, HERB) and not has(quest, ORE), "a profession step that's a line of your custom route (Flow Improvements' First Aid, the dot) stays on the main arrow; the rest don't")
    quest = split({ name = "next", active = false, first = HERB.key }, { QUEST, HERB, ORE })
    t:ok(has(quest, HERB) and not has(quest, ORE), "the profession step you picked as next (its ^) stays on the main arrow")
    -- "On the route": the split is off, everything on the main arrow, in every mode.
    local q2, p2 = N.SplitProfessions({ QUEST, HERB }, false, N.PickedKeep())
    t:ok(#q2 == 2 and #p2 == 0, "on the route: profession steps on the main route")
    -- The four ways: only "On the route" keeps them on the main route.
    local cfg = ns.db.nav
    local arrow, side, mini, echo = cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho
    with(N, "Includes", function(_, kind) return kind == "professions" end, function()
        -- (0.35.975: the echo, a way of its own; a saved "beside" without it stays "beside".)
        for _, way in ipairs({ { "minimap", true, nil, true }, { "under", true, false, nil }, { "beside", true, true, nil }, { "route", false, false, nil },
            { "echo", true, false, nil, true }, { "minimap", true, nil, true, true }, { "route", false, false, nil, true } }) do
            cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho = way[2], way[3], way[4], way[5]
            t:eq(N.ProfMode(), way[1], way[1] .. ": the way read back")
            t:eq(N:ProfPointerOn(), way[2], way[1] .. (way[2] and ": profession steps split off the main route" or ": on the main route"))
        end
    end)
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.profArrowEcho = arrow, side, mini, echo
end)

ns:Register("test", "professions: a step you picked is read from the custom route's one-step lines and your ^", function(t)
    local N, F = ns.nav, ns.focus
    t:ok(N.PickedStepOf(HERB, HERB.key, nil), "your ^")
    t:ok(N.PickedStepOf(HERB, nil, { [HERB.key] = true }), "a line of your custom route")
    t:ok(not N.PickedStepOf(HERB, QUEST.key, { [TRAIN.key] = true }), "another step picked: not this one")
    t:ok(not N.PickedStepOf(HERB, nil, nil), "nothing picked")
    t:ok(not N.PickedStepOf({}, nil, nil) and not N.PickedStepOf(nil, HERB.key, nil), "a step with no key: never")
    local saved = ns.db.nav.focus
    ns.db.nav.focus = { { quest = 6 }, { key = HERB.key, title = "Herbalism" }, { dungeon = "sfk", title = "Shadowfang Keep" }, { key = QUEST.key, only = true } }
    local ok, keys = pcall(F.LineKeys)
    ns.db.nav.focus = saved
    t:ok(ok and keys[HERB.key] and keys[QUEST.key], "one-step lines are picked steps (the dot's too)")
    t:ok(ok and not keys["sfk"] and not keys[6], "a quest line or a dungeon run isn't a picked step")
end)

-- The radio under Professions > Profession steps, clicked on a custom route: it ticks Profession steps for
-- the custom route (its own ticks) and must still keep them off the main route.
ns:Register("test", "click: Professions > Profession steps > On the minimap only, on a custom route", function(t)
    local N, M, F = ns.nav, ns.menu, ns.focus
    local cfg = ns.db.nav
    local arrow, side, mini, focusKinds, kinds = cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.focusKinds, cfg.kinds
    local echo = cfg.profArrowEcho
    cfg.focusKinds = { professions = false }
    local okRun, err = pcall(function()
        with(N, "Collect", function() end, function()
            with(F, "Active", function() return true end, function()
                with(F, "kindsPaused", nil, function()
                    with(F, "Sets", function() return {}, {}, { "Hate the Hatefury" } end, function()
                        local ok, items = pcall(M.ProfessionItems)
                        t:ok(ok, "the Professions menu builds on a custom route")
                        local radio
                        for _, it in ipairs(ok and items or {}) do if it.profMode == "minimap" then radio = it end end
                        t:ok(radio ~= nil and radio.radio, "On the minimap only is a radio under Profession steps")
                        if not radio then return end
                        local okC, errC = pcall(radio.func)
                        t:ok(okC, "the click runs: " .. tostring(errC or ""))
                        if radio.refresh then radio.refresh(radio) end
                        t:ok(radio.checked, "and it shows chosen")
                        t:eq(N.ProfShow(), "minimap", "profession steps: on the minimap only")
                        t:ok(cfg.focusKinds.professions == true, "Profession steps ticked for the custom route (its own tick)")
                        t:ok(N:ProfPointerOn(), "so the split is on: off the main route")
                        with(N, "selection", nil, function()
                            local quest, prof = N.SplitProfessions({ QUEST, HERB }, N:ProfPointerOn(), N.PickedKeep())
                            t:ok(#quest == 1 and quest[1] == QUEST and prof[1] == HERB, "the herb step isn't step 1 of the custom route")
                        end)
                    end)
                end)
            end)
        end)
    end)
    cfg.profArrow, cfg.profArrowSide, cfg.profMinimap, cfg.focusKinds, cfg.kinds = arrow, side, mini, focusKinds, kinds
    cfg.profArrowEcho = echo
    if not okRun then error(err, 0) end
end)
