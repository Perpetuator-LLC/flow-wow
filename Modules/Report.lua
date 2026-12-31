-- /flow report (0.35.461): a problem report you can copy out of the game.
--
-- "How do we allow everyone to upload this data so that we can really make
-- this product robust?" An add-on can't send anything anywhere, and Flow
-- sends nothing: this builds a short text and shows it in the copy window.
-- You read it, add what you saw, and paste it into a new issue on Flow's
-- GitHub page if you choose to. What's in it:
--   * Flow's version, the game's build, your class, level and faction;
--   * Flow's checks on itself (the "selfCheck" registry): rules that must
--     always hold for your character as it stands, such as "no step takes out
--     of the bank what Flow Banker is holding there";
--   * the self-tests that failed, when they've run this session (/flow test).
-- What's never in it: your character's name, your realm, your account, your
-- gold, chat. A name that slips into a line is replaced (R.Scrub).
--
-- A new check: ns:Register("selfCheck", "key", { title = "what must hold",
--   check = function() return { "what is wrong, if anything", ... } end })

local _, ns = ...
local R = {}
ns.report = R

-- Where a player files a problem or an idea: GitHub's issue forms (one for a bug, one for an idea), the one
-- place reports are read (26.51.4: it was /issues/new, a blank page with no form). R.PLACE is the same place
-- said shortly, for a line in chat or a window.
R.ISSUES = "https://github.com/Perpetuator-LLC/flow-wow/issues/new/choose"
R.PLACE = "github.com/Perpetuator-LLC/flow-wow/issues"

-- Pure: the one line that says where to file it. what: what to paste ("it" when nil).
function R.WhereLine(what)
    return "Paste " .. (what or "it") .. " into a new issue on GitHub: " .. R.ISSUES .. " (a form for a bug, one for an idea)."
end

-- Every check, run now. -> { { key, title, problems = { text }, error = text or nil } }
function R.Checks()
    local out = {}
    for key, def in ns:Each("selfCheck") do
        local row = { key = key, title = tostring(def.title or key), problems = {} }
        local ok, list = pcall(def.check)
        if not ok then
            row.error = tostring(list)
        elseif type(list) == "table" then
            for _, p in ipairs(list) do row.problems[#row.problems + 1] = tostring(p) end
        end
        out[#out + 1] = row
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end

-- Pure: a line without the names that say who you are. names: { "Sooth", "Tao" }.
function R.Scrub(text, names)
    text = tostring(text or "")
    for _, n in ipairs(names or {}) do
        if type(n) == "string" and #n >= 3 then
            local at = text:find(n, 1, true)
            while at do
                text = text:sub(1, at - 1) .. "(name)" .. text:sub(at + #n)
                at = text:find(n, at + 6, true)
            end
        end
    end
    return text
end

-- Pure: the report's lines.
--   info: { version, build, class, level, faction }
--   checks: R.Checks's; tests: { passed, failed, out = { lines } } or nil (not run)
--   names: what to scrub
function R.Lines(info, checks, tests, names)
    local out = {}
    local function add(s) out[#out + 1] = R.Scrub(s, names) end
    add("Flow report")
    add(string.format("Flow %s, game build %s, %s level %s, %s", tostring(info.version or "?"), tostring(info.build or "?"),
        tostring(info.class or "?"), tostring(info.level or "?"), tostring(info.faction or "?")))
    add("")
    add("What I saw (write it here before you send this):")
    add("")
    add("")
    local wrong = 0
    add("Flow's checks on itself:")
    for _, c in ipairs(checks or {}) do
        if c.error then
            wrong = wrong + 1
            add("  COULD NOT RUN  " .. c.title .. ": " .. c.error)
        elseif #c.problems > 0 then
            wrong = wrong + 1
            add("  WRONG  " .. c.title)
            for _, p in ipairs(c.problems) do add("      " .. p) end
        else
            add("  ok     " .. c.title)
        end
    end
    if #(checks or {}) == 0 then add("  (none registered)") end
    add("")
    if tests then
        add(string.format("Self-tests this session: %d passed, %d failed%s", tests.passed or 0, tests.failed or 0,
            tests.at and " (the run that ended " .. tests.at .. ")" or ""))
        for _, l in ipairs(tests.out or {}) do add("  " .. tostring(l)) end
    else
        add("Self-tests: not run this session (type /flow test, then /flow report again, for a fuller report)")
    end
    add("")
    add("Nothing here was sent anywhere. To send it: " .. R.WhereLine("this, with what you saw,"))
    return out, wrong
end

function R.Info()
    local build, interface = "?", "?"
    if GetBuildInfo then
        local v, _, _, i = GetBuildInfo()
        build, interface = tostring(v), tostring(i)
    end
    local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("Flow", "Version"))
        or (GetAddOnMetadata and GetAddOnMetadata("Flow", "Version")) or "?"
    local _, class = UnitClass("player")
    return { version = version, build = build .. " (" .. interface .. ")", class = class, level = UnitLevel("player"),
             faction = UnitFactionGroup and UnitFactionGroup("player") or "?" }
end

-- Your character's name and realm: taken out of every line.
function R.Names()
    local out = {}
    local name, realm = UnitName("player")
    if type(name) == "string" then out[#out + 1] = name end
    realm = realm or (GetRealmName and GetRealmName())
    if type(realm) == "string" then out[#out + 1] = realm end
    return out
end

function R:Show()
    local run = ns.lastTestRun
    local lines, wrong = R.Lines(R.Info(), R.Checks(), run and { passed = run.passed, failed = run.failed, out = run.out, at = run.at } or nil, R.Names())
    if ns.copyBox then ns.copyBox:Show("report", lines) end
    ns:Print(string.format("Flow report: %s. It's in the copy window: Ctrl+C copies it, then paste it into a new issue at %s. Nothing was sent anywhere.",
        wrong > 0 and (wrong .. " of Flow's checks on itself found something") or "Flow's checks on itself found nothing wrong", R.PLACE))
    return lines, wrong
end

ns.commands.report = function() R:Show() end

ns:Register("help", "report", { order = 90, title = "Report a problem", lines = {
    "/flow report: a short report you can copy out of the game (Flow's version, your class and level, Flow's checks on itself, failed self-tests). Nothing is sent: paste it into a new issue at " .. R.PLACE .. ", where problems are read.",
    "/flow feedback: a few lines of your own (something wrong, a change, an idea) become the text to paste there.",
} })

-------------------------------------------------------------------------------
-- The first checks: the route and Flow Banker must not pull opposite ways.
-------------------------------------------------------------------------------
ns:Register("selfCheck", "banker.parkedFetch", {
    title = "no step takes out of the bank what Flow Banker holds for a quest across the sea",
    check = function()
        local B = ns.banker
        return B and B.ConflictsNow and B.ConflictsNow() or {}
    end,
})
ns:Register("selfCheck", "banker.thrash", {
    title = "nothing is both taken out of the bank and put away",
    check = function()
        local B = ns.banker
        if not (B and B.Thrash) then return {} end
        local out = {}
        for _, id in ipairs(B.Thrash(B.TakeOut(true), B.List())) do out[#out + 1] = "item " .. tostring(id) end
        return out
    end,
})
