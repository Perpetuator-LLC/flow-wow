-- The Lua side of tools\trail-levels.ps1: runs Flow's own Walks.lua and TrailLevels.lua on your saved walks, outside the game.
-- (luacheck.exe is a Lua: it reads this as its settings file.)
local _ENV = _G   -- luacheck: ignore
time, date = os.time, os.date   -- luacheck: ignore
local function env(k, def) local v = os.getenv("TL_" .. k); if v == nil or v == "" then return def end return v end
assert(loadfile(env("SAVED")))()
local ns = { Register = function() end, OnLoad = function() end, On = function() end }
for _, f in ipairs({ "Walks", "TrailLevels" }) do assert(loadfile(env("ROOT") .. "/Modules/Nav/" .. f .. ".lua"))("Flow", ns) end
local W, TL = ns.walks, ns.trailLevels
local cont = tonumber(env("CONT", "1"))
local nav = FlowDB.nav   -- luacheck: ignore
local texts, points = {}, 0
for i, t in ipairs(nav.walks[cont].tracks) do texts[i] = t.s; points = points + W.Count(t.s) end
local t0 = os.clock()
local ix = TL.Index(texts)
local t1 = os.clock()
-- How many spots there are where two ways or more go through each other, believed apart or not.
local all, judge = {}, TL.Judge
TL.Judge = function(a, b, x, y, over)
    local doubt, why = judge(a, b, x, y, over)
    if not over and TL.GoThrough(a, b, x, y) and not TL.Near(all, x, y) then all[#all + 1] = { x = x, y = y, r = TL.CROSS.r, na = #a, nb = #b } end
    return doubt, why
end
local list = TL.Find(ix)
print(string.format("continent %d: %d tracks, %d points; read in %.1f s, looked at in %.1f s", cont, #texts, points, t1 - t0, os.clock() - t1))
print(string.format("%d places where two ways go through each other and no walk went from one to the other; %d believed apart:", #all, #list))
local cx, cy = tonumber(env("CX", "0")), tonumber(env("CY", "0"))
local size = tonumber(env("SIZE", "1000000"))
local inside = 0
for _, c in ipairs(all) do if math.abs(c.x - cx) <= size / 2 and math.abs(c.y - cy) <= size / 2 then inside = inside + 1 end end
local shown = {}
for _, c in ipairs(list) do
    local here = math.abs(c.x - cx) <= size / 2 and math.abs(c.y - cy) <= size / 2
    if here then shown[#shown + 1] = c end
    print(string.format("  %s %.0f,%.0f  %s, %d%% sure: %s", here and "*" or " ", c.x, c.y, c.over and "over" or "cross", c.sure, c.why))
end
print(string.format("in the picture: %d of the %d places, %d of them believed apart", inside, #all, #shown))
-- The pictures: L ax ay bx by colour width; C x y r colour; P a new panel.
local f = assert(io.open(env("OUT"), "w"))
local function put(...) f:write(table.concat({ ... }, "\t"), "\n") end
local function panel(x, y, s, text) put("P", x, y, s, text) end
local cols = { "9CCBE3", "E3A7A7", "B5D3A0" }   -- (ns.theme.walkedOver)
local function mix(a, b, k)
    local o = ""
    for i = 1, 5, 2 do o = o .. string.format("%02X", math.floor(tonumber(a:sub(i, i + 1), 16) * (1 - k) + tonumber(b:sub(i, i + 1), 16) * k + 0.5)) end
    return o
end
local function walked(x, y, s, col, wide)
    for _, w in ipairs(ix.walks) do
        for i = 2, w.n do
            if math.abs(w.x[i] - x) < s / 2 + 20 and math.abs(w.y[i] - y) < s / 2 + 20 then put("L", w.x[i - 1], w.y[i - 1], w.x[i], w.y[i], col, wide) end
        end
    end
end
-- As the map draws it: the network, with the second ways in their colours.
local g = nav.graphs[cont]
local function look(w) local k = math.min(1, math.log(math.max(1, w)) / math.log(10)); return 1 + 4 * k, 0.22 + 0.78 * k end
local function asMap(x, y, s, paint)
    for a, l in pairs(g.adj) do
        for _, b in ipairs(l) do
            if a < b and not (paint and paint.hide[a * 8192 + b]) and math.abs(g.x[a] - x) < s / 2 + 60 and math.abs(g.y[a] - y) < s / 2 + 60 then
                local wide, alpha = look(math.min(g.w and g.w[a] or 1, g.w and g.w[b] or 1))
                put("L", g.x[a], g.y[a], g.x[b], g.y[b], "FFD23F" .. string.format("%02X", math.floor(alpha * 255)), wide)
            end
        end
    end
    for _, l in ipairs(paint and paint.lines or {}) do
        local wide, alpha = look(l[5])
        put("L", l[1], l[2], l[3], l[4], mix("FFD23F", cols[l[6]], l[7] / TL.SHADES) .. string.format("%02X", math.floor((l[7] > 0 and math.max(alpha, 0.55) or alpha) * 255)), l[7] > 0 and math.max(wide, 2) or wide)
    end
end
if env("SHEET") then
    for _, c in ipairs(list) do
        panel(c.x, c.y, size < 1000 and size or 240, string.format("%.0f,%.0f  %d/%d  %d%%", c.x, c.y, c.na, c.nb, c.sure))
        walked(c.x, c.y, 260, "A0906080", 1)
        for n, way in ipairs({ c.a, c.b }) do
            for _, l in ipairs(way) do
                local q = TL._pointsOf(l)
                for i = 1, #q - 3, 2 do put("L", q[i], q[i + 1], q[i + 2], q[i + 3], n == 1 and "FFD23FFF" or "4FC3F7FF", 2) end
            end
        end
        put("C", c.x, c.y, c.r, "FFFFFF50")
    end
else
    panel(cx, cy, size, "as you walked it")
    walked(cx, cy, size, "E0D0A070", 1.2)
    panel(cx, cy, size, "on the map until now")
    asMap(cx, cy, size)
    panel(cx, cy, size, "with the second ways in their colours")
    t0 = os.clock()
    local paint = TL.Paint(g, list)
    if paint then print(string.format("on the map: %d lines for the second ways, worked out in %.0f ms", #paint.lines, (os.clock() - t0) * 1000)) end
    asMap(cx, cy, size, paint)
end
f:close()
