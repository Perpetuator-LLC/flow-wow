-------------------------------------------------------------------------------
-- Flow - Numbers.lua
-- (26.53.101) One way to write a big number, for all of Flow's health and threat numbers: "3 numbers always, and then 1
-- letter". 100, 999, 1.25K, 12.3K, 123K, 1.25M: at most three digits, always rounded down (never more than there is, and
-- never 0 for something that's still alive).
--
-- NU.Short writes a number Flow can read. One the game hides ("secret") can't be compared or divided by an add-on, but the
-- game will shorten it itself (AbbreviateNumbers, told where to put the letter) and a text takes the result. NU.Health
-- and NU.Percent put either kind in a text. Where the game won't, the text is empty: nothing rather than something wrong.
-------------------------------------------------------------------------------

local _, ns = ...
local NU = {}
ns.numbers = NU

NU.UNITS = { { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }

-- Pure. nil for what isn't a number.
function NU.Short(n)
    n = tonumber(n)
    if not n or n ~= n or n == math.huge or n == -math.huge then return nil end
    if n < 0 then return "-" .. NU.Short(-n) end
    if n > 0 and n < 1 then return "1" end
    n = math.floor(n)
    for _, u in ipairs(NU.UNITS) do
        local one = u[1]
        if n >= one then
            local parts = n >= one * 100 and 1 or n >= one * 10 and 10 or 100     -- tenths, hundredths of the letter
            local t = math.floor(n * parts / one)
            local whole, rest = math.floor(t / parts), t % parts
            if rest == 0 then return whole .. u[2] end                            -- (a round one: "2K", no ".00")
            if parts == 100 and rest % 10 == 0 then rest, parts = rest / 10, 10 end
            return string.format(parts == 100 and "%d.%02d%s" or "%d.%d%s", whole, rest, u[2])
        end
    end
    return string.format("%d", n)
end
-- Pure: how much of the whole, 0 to 100, rounded down; 1 while anything is left. nil when it can't be said.
function NU.Share(cur, max)
    if type(cur) ~= "number" or type(max) ~= "number" or max <= 0 then return nil end
    if cur <= 0 then return 0 end
    return math.max(1, math.min(100, math.floor(cur * 100 / max)))
end

-------------------------------------------------------------------------------
-- Hidden ones: the game's own calls (the self-tests stand in for these four)
-------------------------------------------------------------------------------
function NU.Hidden(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
function NU.Game(n, opts) return AbbreviateNumbers(n, opts) end
function NU.GameConfig(data) return CreateAbbreviateConfig(data) end
function NU.GamePercent(unit, curve) return UnitHealthPercent(unit, true, curve) end
function NU.GamePower(unit, curve) return UnitPowerPercent(unit, nil, true, curve) end       -- (mana, rage or energy, whichever it has)

-- What the game is told: from each number up, how it's cut, and the letter. Largest first.
function NU.Points()
    local out = {}
    for _, u in ipairs(NU.UNITS) do
        for _, p in ipairs({ { 100, 1 }, { 10, 10 }, { 1, 100 } }) do
            out[#out + 1] = { breakpoint = u[1] * p[1], abbreviation = u[2], significandDivisor = u[1] / p[2], fractionDivisor = p[2], abbreviationIsGlobal = false }
        end
    end
    return out
end

NU.stats = { written = 0, refused = 0 }
local how, opts          -- how: nil, not tried; false, it won't; else in words
-- Is what the game writes right? Tried on numbers anyone may see.
local TRY = { 999, 1254, 12345, 123456, 1254000 }
local function right(o)
    for _, n in ipairs(TRY) do if NU.Game(n, o) ~= NU.Short(n) then return false end end
    return true
end
function NU.Forget() how, opts = nil, nil end      -- (tests)
-- (What was written and refused is what you met: a self-test starts with none of it, and leaves none.)
ns:Register("testAside", "hidden numbers", {
    of = function() return NU end, none = { "why" }, keep = { "stats" }, start = function(t) t.stats = { written = 0, refused = 0 } end,
})
local function ready()
    if how ~= nil then return how end
    how = false
    local data = NU.Points()
    local ok, config = pcall(NU.GameConfig, data)
    if ok and config then
        opts = { config = config }
        local fine, same = pcall(right, opts)
        if fine and same then how = "Flow's three digits" return how end
    end
    opts = { breakpointData = data }
    local fine, same = pcall(right, opts)
    if fine and same then how = "Flow's three digits, told each time" return how end
    opts = nil
    fine, same = pcall(NU.Game, 1254, nil)
    if fine and type(same) == "string" then how = "the game's own way, \"" .. same .. "\" for 1254" end
    return how
end

local function refused(err) NU.stats.refused = NU.stats.refused + 1; NU.why = tostring(err) return false end

-- "1.24K/2.01K" in a text. between: what stands between the two; max nil: only what's left. -> written?
function NU.Health(text, cur, max, between)
    if NU.Hidden(cur) or NU.Hidden(max) then
        if not ready() then text:SetText("") return false end
        local ok, err = pcall(function()
            local a = NU.Hidden(cur) and NU.Game(cur, opts) or NU.Short(cur)
            if max == nil then text:SetText(a) return end
            local b = NU.Hidden(max) and NU.Game(max, opts) or NU.Short(max)
            text:SetFormattedText("%s" .. (between or "/") .. "%s", a, b)
        end)
        if not ok then text:SetText("") return refused(err) end
        NU.stats.written = NU.stats.written + 1
        return true
    end
    local a, b = NU.Short(cur), NU.Short(max)
    if not a or (max ~= nil and not b) then text:SetText("") return false end
    text:SetText(b and a .. (between or "/") .. b or a)
    return true
end

-- The unit's health in percent in a text. -> written?
local curve
local function shares()
    if curve ~= nil then return curve or nil end
    curve = false
    local CU = _G.C_CurveUtil
    if not (CU and CU.CreateCurve) then return nil end
    local ok, made = pcall(function()
        local cv = CU.CreateCurve()
        if cv.SetType and Enum and Enum.LuaCurveType then cv:SetType(Enum.LuaCurveType.Linear) end
        -- 1% while anything is left; the hair over it keeps 57% from being cut to 56.
        for _, p in ipairs({ { 0, 0 }, { 0.00001, 1.0001 }, { 0.01, 1.0001 }, { 1, 100.0001 } }) do cv:AddPoint(p[1], p[2]) end
        return cv
    end)
    if ok and made then curve = made end
    return curve or nil
end
-- (26.53.275) A text of its power in sight while it has any left, and out of it with the last of it: how much there is of it, and whether it can
-- have any, is hidden, so the game says how strong it is. -> did it?
local any
function NU.WhileAny(text, unit)
    if any == nil then
        any = false
        local CU = _G.C_CurveUtil
        local ok, made = pcall(function()
            local cv = CU.CreateCurve()
            if cv.SetType and Enum and Enum.LuaCurveType then cv:SetType(Enum.LuaCurveType.Linear) end
            for _, p in ipairs({ { 0, 0 }, { 0.00001, 1 }, { 1, 1 } }) do cv:AddPoint(p[1], p[2]) end
            return cv
        end)
        if ok and made then any = made end
    end
    if not any then return false end
    local ok, err = pcall(function() text:SetAlpha(NU.GamePower(unit, any)) end)
    if not ok then text:SetAlpha(1) return refused(err) end
    return true
end
-- power: of its power, not its health.
function NU.Percent(text, unit, cur, max, power)
    if NU.Hidden(cur) or NU.Hidden(max) then
        local cv = shares()
        if not cv then text:SetText("") return false end
        local ok, err = pcall(function() text:SetFormattedText("%d%%", (power and NU.GamePower or NU.GamePercent)(unit, cv)) end)
        if not ok then text:SetText("") return refused(err) end
        NU.stats.written = NU.stats.written + 1
        return true
    end
    local p = NU.Share(cur, max)
    if not p then text:SetText("") return false end
    text:SetFormattedText("%d%%", p)
    return true
end

-- (26.53.156) "820 (23%)" in one text, with the total (26.53.223) "820/3.5K (23%)"; without the percent where the game gives none for a
-- health it hides. -> written?
function NU.Both(text, unit, cur, max, total, power)
    if NU.Hidden(cur) or NU.Hidden(max) then
        local cv = ready() and shares()
        if cv then
            local share = power and NU.GamePower or NU.GamePercent
            local ok, err = pcall(function()
                local function short(v) if NU.Hidden(v) then return NU.Game(v, opts) end return NU.Short(v) end
                if total then text:SetFormattedText("%s/%s (%d%%)", short(cur), short(max), share(unit, cv))
                else text:SetFormattedText("%s (%d%%)", short(cur), share(unit, cv)) end
            end)
            if ok then NU.stats.written = NU.stats.written + 1 return true end
            NU.why = tostring(err)
        end
        NU.NoPercent()
        return NU.Health(text, cur, total and max or nil)
    end
    local a, p = NU.Short(cur), NU.Share(cur, max)
    if not a then text:SetText("") return false end
    if total and p then a = a .. "/" .. NU.Short(max) end
    text:SetText(p and string.format("%s (%d%%)", a, p) or a)
    return true
end
function NU.NoPercent() NU.stats.noPercent = (NU.stats.noPercent or 0) + 1 end

function NU.Lines()
    local st = NU.stats
    return { string.format("hidden health written: %d time(s), refused %d, the amount in the place of a percent the game wouldn't give %d%s; shortened by: %s", st.written, st.refused, st.noPercent or 0, NU.why and (" (" .. NU.why .. ")") or "",
        how == nil and "not needed yet" or how or "nothing, the game won't") }
end
