-------------------------------------------------------------------------------
-- Flow - Problems.lua
-- What went wrong, kept and counted, so it's found without anyone having to
-- say (0.35.549).
--
-- "Are you learning things that are causing the problem so that we can
-- capture it in the future without me having to tell you? ... capturing the
-- errors in the log data and making sure that it's anonymized and we're not
-- getting any private data?"
--
-- One list (FlowDB.diag.problems): each problem once, with how many times it
-- happened, the first and last time and the Flow version. What feeds it:
--   lua error   a Lua error in one of Flow's files (Diag.lua's error hook)
--               or one that ended work spread over frames (P.Job; "background" when it wasn't in a file of Flow's)
--   blocked     the game blocked a protected action, Flow blamed or another (Diag.lua); numbered frames one row
--   screen      a Flow frame off the screen, or one the game kept its own copy
--               of; the screen changing size between sessions (ScreenChange.lua)
-- The diagnostics list it ("--- problems"), `/flow problems` shows it, and
-- with sharing on (Share.lua) it goes with the rest, scrubbed: P.Safe keeps
-- only the parts that can't name anyone.
-------------------------------------------------------------------------------

local _, ns = ...
local P = {}
ns.problems = P

P.MAX = 60       -- problems kept (the oldest seen goes first)
P.TEXT = 160     -- letters of a problem's words kept

-- (26.53.49) What a self-test's made-up steps and bags set off isn't your problem: a test of "off the route" put a step in
-- your list that was never yours (29 Dec). While one runs, `yours` is your list and what's noted goes to `theirs`; a test
-- that stands its own list in gets it there, as ever. A Lua error or a blocked action is real whatever ran, and kept.
-- (26.53.221) But not an error the test made itself: one raised in a test's own file ("lua error, Modules/Tests/ProfNear.lua:214",
-- 1 Jan; were it a slip of the test's, the test fails and says so), or anything while it breaks something on purpose (FB.OnPurpose).
P.REAL = { ["lua error"] = true, blocked = true }
local yours, theirs = nil, {}
-- (26.53.233) Nor what happens while Flow is loaded half of one version and half of another (HalfLoad.lua): kept apart, this session only.
P.half = {}
function P.Theirs(kind, where)
    if not P.REAL[kind] then return true end
    return kind == "lua error" and (P.onPurpose or tostring(where):find("^Modules/Tests[/.]") ~= nil) or false
end
-- kind, where: what's to be noted (nil: only to read)
local function list(kind, where)
    if not (ns.db and ns.db.diag) then return nil end
    ns.db.diag.problems = ns.db.diag.problems or {}
    local l = ns.db.diag.problems
    if kind and ns.halfLoad.On() then return P.half end
    if kind and l == yours and P.Theirs(kind, where) then return theirs end
    return l
end
ns:Register("testAside", "problems", {
    take = function() local was = yours; yours = list(); return was end,
    back = function(was) yours, P.onPurpose = was, nil; wipe(theirs) end,
})

-- (26.53.29) Frames of one family blocked together are one problem: StanceButton1 to StanceButton10 were ten rows, the
-- action bar's buttons and their containers dozens more, and they pushed everything else off the list.
-- Pure: "StanceButton3:SetShown()" -> "StanceButton#:SetShown()", { 3 }; nil for a name with no number.
function P.Family(where)
    local frame, call = tostring(where or ""):match("^([%w_]+)(:.*)$")
    if not (frame and frame:find("%d")) then return nil end
    local nums = {}
    local family = frame:gsub("%d+", function(n) nums[#nums + 1] = tonumber(n); return "#" end)
    return family .. call, nums
end
-- Pure: the family's name with the numbers seen: "StanceButton1 to 10:SetShown()".
function P.FamilyName(family, lo, hi)
    local i = 0
    return (family:gsub("#", function()
        i = i + 1
        return lo[i] == hi[i] and tostring(lo[i]) or lo[i] .. " to " .. hi[i]
    end))
end
-- Puts one more frame's numbers into the entry of its family.
local function widen(e, family, lo, hi)
    e.family, e.lo, e.hi = family, e.lo or {}, e.hi or {}
    for i in ipairs(lo) do
        e.lo[i] = math.min(e.lo[i] or lo[i], lo[i])
        e.hi[i] = math.max(e.hi[i] or hi[i], hi[i])
    end
    e.where = P.FamilyName(family, e.lo, e.hi)
end
-- Rows kept from before, one for each frame: folded into one each.
function P.Fold(l)
    local seen, i = {}, 1
    while i <= #l do
        local e = l[i]
        local family, nums = e.family, nil
        if e.kind == "blocked" and not family then family, nums = P.Family(e.where) end
        if e.kind == "blocked" and family then
            local key = family .. "\n" .. tostring(e.text)
            local first = seen[key]
            if nums then widen(e, family, nums, nums) end
            if first then
                widen(first, family, e.lo, e.hi)
                first.count = (first.count or 1) + (e.count or 1)
                first.first = math.min(first.first or e.first or 0, e.first or first.first or 0)
                if (e.last or 0) > (first.last or 0) then first.last, first.version = e.last, e.version end
                table.remove(l, i)
            else
                seen[key] = e
                i = i + 1
            end
        else
            i = i + 1
        end
    end
end

-- Notes a problem. kind: "lua error", "blocked", "screen"; where: a file and
-- line, a function, a frame; text: what happened. -> the entry
function P.Note(kind, where, text, now)
    kind, where, text = tostring(kind or "?"), tostring(where or "?"), tostring(text or "")
    local l = list(kind, where)
    if not l then return nil end
    now = now or time()
    local family, nums
    if kind == "blocked" then family, nums = P.Family(where) end
    for _, e in ipairs(l) do
        if e.kind == kind and e.text == text and (family and e.family == family or e.where == where) then
            if family then widen(e, family, nums, nums) end
            e.count, e.last = (e.count or 1) + 1, now
            e.version = ns.Version and ns.Version() or e.version
            return e
        end
    end
    local e = { kind = kind, where = where, text = text, count = 1, first = now, last = now, version = ns.Version and ns.Version() or "?" }
    if family then widen(e, family, nums, nums) end
    l[#l + 1] = e
    if #l > P.MAX then
        table.sort(l, function(a, b) return (a.last or 0) > (b.last or 0) end)
        while #l > P.MAX do table.remove(l) end
    end
    return e
end

-------------------------------------------------------------------------------
-- Keeping it about the game: what a problem may carry
-------------------------------------------------------------------------------
-- The Lua error messages that say only what the code did ("attempt to index a
-- nil value", "bad argument #1 to 'SetPoint'"). Anything else (Flow's own
-- error() calls, which may quote a value) is left out: its place in the file
-- says enough to find it.
P.LUA_MESSAGES = {
    "^attempt to ", "^bad argument ", "^stack overflow", "^table index is ", "^invalid ",
    "^wrong number of arguments", "^calling '.-' on bad self", "^C stack overflow", "^Usage: ",
    "^attempt to compare ", "^.- expected near ", "^unfinished ", "^'.-' expected",
}
-- Pure: a Lua error -> where (the file under Flow's folder, and the line), what (safe words).
function P.LuaParts(err)
    local s = tostring(err or "")
    local file, line, msg = s:match("AddOns[/\\]Flow[/\\](.-%.lua):(%d+): (.*)")
    if not file then file, line, msg = s:match("Flow[/\\](.-%.lua):(%d+): (.*)") end
    if not file then return nil, nil end
    msg = (msg or ""):match("^[^\n]*")
    local keep
    for _, pat in ipairs(P.LUA_MESSAGES) do if msg:find(pat) then keep = true break end end
    return file:gsub("\\", "/") .. ":" .. line, keep and msg or "(the message is left out: it may quote a value)"
end

-- (0.35.787) A Lua error that Flow's own pcall caught: on the list too. Only the game's error handler fed
-- it (Diag.lua), so an error the arrow's ticker caught ten times a second froze the arrow ("arrow is not
-- refreshing", 0.35.785) and the list said nothing. -> the entry, or nil (not in a Flow file)
function P.Caught(err)
    local where, what = P.LuaParts(err)
    if not where then return nil end
    local e = P.Note("lua error", where, what)
    -- (0.35.938: with who called it, when P.Handler saw the error as it happened.)
    if e and P.lastChain and P.lastChainFor == tostring(err) then e.chain = P.lastChain end
    return e
end

-- (26.53.159) Work spread over frames (Perf.lua P.Spread and the runners like it) that ended in an error, or passed something over
-- for one. Lua hands such an error to whoever goes on with the work, never to the game's error handler, so it was a line in the log
-- at most. name: the job's; co: where it ran, for its callers (nil: not said). -> the entry
function P.Job(name, err, co)
    local e = P.Caught(err)
    if not e then return P.Note("background", tostring(name), P.Safe(err, P.Names())) end
    if co and debugstack and not e.chain then
        local ok, s = pcall(debugstack, co, 0, 30, 0)
        e.chain = ok and P.Chain(s, (P.LuaParts(err) or ""):match("([%w_]+%.lua:%d+)$")) or nil
    end
    return e
end

-- (0.35.938) Who called it. "Modules/Nav/Nav.lua:32: attempt to perform arithmetic on local 'bx'" named a
-- small helper with 58 callers, and nothing said which one had passed it a place with no spot. A Lua
-- error now keeps the lines of Flow's files it was called through, the nearest first.
P.CHAIN = 6      -- callers kept
-- Pure: a debugstack text -> "Nav.lua:5724 < Nav.lua:7012 < ..." (file names and line numbers of Flow's
-- own files only: nothing of a value, a name or a folder), or nil. skip: a "File.lua:line" to leave out
-- (the line of the error itself, which the problem already says).
function P.Chain(stack, skip)
    if type(stack) ~= "string" then return nil end
    local all, from = {}, nil
    for line in stack:gmatch("[^\n]+") do
        local file, n
        if line:find("Flow[/\\]") then file, n = line:match("([%w_]+)%.lua\"?%]?:(%d+)") end
        if file and file ~= "Problems" and file ~= "Perf" then   -- (0.35.955: nor the timing's own lines)
            local at = file .. ".lua:" .. n
            if at == skip then from = from or (#all + 1) elseif at ~= all[#all] then all[#all + 1] = at end
        end
    end
    -- (From the erroring line on: what stands above it in the text is the error handler itself.)
    local out = {}
    for i = from or 1, #all do
        out[#out + 1] = all[i]
        if #out >= P.CHAIN then break end
    end
    return #out > 0 and table.concat(out, " < ") or nil
end
-- The chain of the error being handled now (call it from an error handler, where the stack still stands).
function P.ChainNow(err)
    if not debugstack then return nil end
    local ok, s = pcall(debugstack, 1, 30, 0)
    if not ok then return nil end
    local where = P.LuaParts(err)
    local skip = where and where:match("([%w_]+%.lua:%d+)$") or nil
    return P.Chain(s, skip)
end
-- An xpcall handler: keeps the chain for P.Caught, and hands the error on as it is.
-- (0.35.955) The first one to see an error keeps its chain: a timed function inside another raises it again
-- (Perf.lua P.Wrap), and the outer one's handler would see only the stack from there up.
function P.Handler(err)
    local s, now = tostring(err), GetTime and GetTime() or 0
    if not (P.lastChainFor == s and P.lastChainAt == now and P.lastChain) then
        P.lastChain, P.lastChainFor, P.lastChainAt = P.ChainNow(err), s, now
    end
    return err
end
-- (0.35.955) The chain for an error being recorded now: the one kept where it happened (this frame), else the
-- stack as it stands here.
function P.ChainFor(s)
    if P.lastChain and P.lastChainFor == s and P.lastChainAt == (GetTime and GetTime() or 0) then return P.lastChain end
    return P.ChainNow(s)
end
-- (0.35.955) What the game's error handler does with an error of Flow's (Diag.lua): on the list, with its callers.
function P.FromHandler(s)
    local where, what = P.LuaParts(s)
    if not where then return nil end
    local e = P.Note("lua error", where, what)
    local chain = e and P.ChainFor(s)
    if chain then e.chain = chain end
    return e
end
-- fn run as pcall would, with its callers kept when it errors. -> ok, err or fn's results
function P.Call(fn)
    return xpcall(fn, P.Handler)
end

-- Pure: words with nothing in them that could name a player or a PC. names:
-- words to take out (your character's name, your realm). -> the safe words
function P.Safe(text, names)
    local s = tostring(text or "")
    s = s:gsub("[\r\n]+", " ")
    -- A link: its words only for an item, spell or quest; a player's is taken out.
    s = s:gsub("|Hplayer[^|]*|h(.-)|h", "a player")
    s = s:gsub("|HBNplayer[^|]*|h(.-)|h", "a player")
    s = s:gsub("|H[^|]*|h(.-)|h", "%1")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
    -- A unit's ID (it names the player or creature it belongs to).
    s = s:gsub("%a+%-%d+%-%x+[%-%x]*", "(an ID)")
    -- A folder on your PC (C:\Users\you\...): only what's under the game's AddOns folder.
    s = s:gsub("%a:[/\\][^%s]-([/\\]AddOns[/\\])", "%1")
    s = s:gsub("%a:[/\\][^%s]*", "(a folder)")
    for _, n in ipairs(names or {}) do
        if type(n) == "string" and #n >= 2 then
            local pat = n:gsub("%p", "%%%0")
            s = s:gsub(pat, "(you)")
            s = s:gsub(pat:lower(), "(you)")
        end
    end
    s = s:gsub("%^", " ")   -- (the shared records' field mark)
    if #s > P.TEXT then s = s:sub(1, P.TEXT - 3) .. "..." end
    return s
end
-- Your character's name and realm: the words P.Safe takes out.
function P.Names()
    local out = {}
    local n = UnitName and UnitName("player")
    if n then out[#out + 1] = n end
    local r = GetRealmName and GetRealmName()
    if r and r ~= "" then out[#out + 1] = r; out[#out + 1] = (r:gsub("%s", "")) end
    return out
end

-------------------------------------------------------------------------------

-- Pure: the lines. -> text lines, newest first
function P.LinesOf(l)
    local sorted = {}
    for _, e in ipairs(l or {}) do sorted[#sorted + 1] = e end
    table.sort(sorted, function(a, b) return (a.last or 0) > (b.last or 0) end)
    local out = {}
    for _, e in ipairs(sorted) do
        out[#out + 1] = string.format("  %s x%d  %s: %s  (v%s, last %s)", e.kind, e.count or 1, e.where, e.text, tostring(e.version),
            date("%d %b %H:%M", e.last or 0))
        if e.chain then out[#out + 1] = "      called through: " .. tostring(e.chain) end
        if e.slow then out[#out + 1] = "      its slowest part, the last time: " .. tostring(e.slow) end
        if e.clean then out[#out + 1] = "      " .. tostring(e.clean) end   -- (26.53.143: Perf.lua P.CleanWords)
        if e.felt then out[#out + 1] = string.format("      %d such run%s, all while you played", e.felt, e.felt == 1 and "" or "s") end
        -- (26.53.127: until then a self-test's run and one behind a loading screen counted too.)
        if e.kind == "perf" and not e.felt and tostring(e.text):find("a hitch you can see", 1, true) then
            out[#out + 1] = "      noted before 26.53.127, which counted self-tests, loading and leaving too: maybe none you felt"
        end
    end
    return out
end
function P.Lines()
    local l = list() or {}
    local out = { string.format("Flow problems: %d kept (Lua errors, blocked actions, screen)", #l) }
    for _, line in ipairs(P.LinesOf(l)) do out[#out + 1] = line end
    if #P.half > 0 then
        out[#out + 1] = string.format("  %d more this session, not kept: %s", #P.half, tostring(ns.halfLoad.Line()))
        for _, line in ipairs(P.LinesOf(P.half)) do out[#out + 1] = "  " .. line end
    end
    if ns.barTaint then for _, line in ipairs(ns.barTaint.Lines()) do out[#out + 1] = line end end   -- (26.53.67: BarTaint.lua)
    if ns.helpTips then for _, line in ipairs(ns.helpTips.Lines()) do out[#out + 1] = line end end   -- (26.53.79: HelpTips.lua)
    return out
end

-- (0.35.556) The blocked-action self-test's made-up entry (0.35.549 kept it): not a problem.
ns:OnLoad(function(saved)
    local l = saved.diag and saved.diag.problems
    if not l then return end
    for i = #l, 1, -1 do
        if l[i].kind == "blocked" and l[i].where == "TestProtectedFunction()" then table.remove(l, i) end
    end
    P.Fold(l)
end)

ns.commands.problems = function(arg)
    if (arg or ""):lower():match("^%s*clear") then
        local l = list()
        if l then wipe(l) end
        ns:Print("problems cleared.")
        return
    end
    for i, l in ipairs(P.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow problems clear: start the list afresh")
end
