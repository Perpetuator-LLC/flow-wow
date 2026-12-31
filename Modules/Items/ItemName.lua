-------------------------------------------------------------------------------
-- Flow - Items/ItemName.lua
-- An item's name, for the whole of Flow (26.53.128).
--
-- "Flow is suggesting that I buy the Mageweave bandage. Manual? It shows item 16113 instead of the actual text."
--
-- The game gives an item's name a moment after it's first asked for. About seventy places wrote "item 16113" until then,
-- each for itself, and some of that was kept: a step, a pick, a line of a list. Flow had the name in its own guide all along.
--
--   ns.itemName.Of(id)          what the game says; else what Flow knows itself (its guides, the recipes players shared and
--                               yours, the auction house's reads, the quest data); else nil
--   ns.itemName.Say(id)         the same, and never nil: until the name comes "a recipe", "an item". The game is asked, and
--                               the windows that said it are drawn again when it answers (registry "nameDraw")
--   ns.itemName.Say(id, true)   the same behind a number: "12 item" reads better than "12 an item"
--   ns.itemName.InStep(id, n)   for a step's words: the steps are gathered again as well (n: behind a number)
--   ns.itemName.Late(name, id)  a name kept from before: made anew when it was a number or one of those words
--   ns.itemName.When(id, fn)    for a line in chat, which can't be drawn again: fn(name) now, or once it's there
--   ns.itemName.Diag(id)        for the diagnostics only: the name and the number
--
-- Never "item " .. id in anything a player reads (tools/lint.ps1 refuses it).
-------------------------------------------------------------------------------

local _, ns = ...
local IN = {}
ns.itemName = IN

IN.WAIT = 3         -- seconds a chat line waits for a name
IN.waiting = {}     -- [itemID] = { steps = a step says it, tell = { fn, ... } }

-- What it is, by the game's class number, which it knows at once: with "a" / "an", and behind a number.
IN.KIND = { [2] = { "a weapon", "weapon" }, [9] = { "a recipe", "recipe" } }
IN.ANY = { "an item", "item" }
local PLAIN = {}
for _, w in ipairs({ IN.KIND[2], IN.KIND[9], IN.ANY }) do PLAIN[w[1]] = true; PLAIN[w[2]] = true end

local function text(s) return type(s) == "string" and s ~= "" and s or nil end

-- The game's own name, or nil while it hasn't loaded the item.
function IN.Game(id)
    local A = ns.api
    local ok, name = pcall(function() return A and A.ItemInfo and (A.ItemInfo(id)) end)
    name = ok and text(name) or nil
    if name then return name end
    if C_Item and C_Item.GetItemNameByID then
        local okN, n = pcall(C_Item.GetItemNameByID, id)
        return okN and text(n) or nil
    end
end

-- Pure: the names recipes tell: { [itemID] = name }. lists: { { [profession] = { [recipe] = { item } } }, ... }
-- (A recipe is called what it makes, but for these.)
IN.NOT_ITEMS = { "^Smelt ", "^Transmute", "^Enchant " }
function IN.FromRecipes(lists)
    local out = {}
    for _, profs in ipairs(lists) do
        for _, recipes in pairs(profs) do
            for name, r in pairs(type(recipes) == "table" and (recipes.recipes or recipes) or {}) do
                if type(r) == "table" and type(r.item) == "number" and type(name) == "string" and not out[r.item] then
                    local other = false
                    for _, p in ipairs(IN.NOT_ITEMS) do other = other or name:find(p) ~= nil end
                    if not other then out[r.item] = name end
                end
            end
        end
    end
    return out
end
local fromRecipes
-- What Flow knows itself, or nil.
function IN.Known(id)
    local src = ns:Get("itemSource", id)
    if type(src) == "table" and text(src.name) then return src.name end
    if not fromRecipes then
        local lists = { ns.db and ns.db.crafting or {} }
        for _, data in ns:Each("sharedRecipes") do lists[#lists + 1] = data end
        fromRecipes = IN.FromRecipes(lists)
    end
    if fromRecipes[id] then return fromRecipes[id] end
    for _, house in pairs(ns.db and ns.db.ah and ns.db.ah.mkt or {}) do
        local e = type(house) == "table" and house[id]
        if type(e) == "table" and text(e.nm) and not IN.IsPlain(e.nm) then return e.nm end
    end
    local Q = ns.quests
    local ok, item = pcall(function() return Q and Q.QuestieGet and Q:QuestieGet("GetItem", id) end)
    return ok and type(item) == "table" and text(item.name) or nil
end
function IN.Forget() fromRecipes = nil end   -- (tests)

function IN.Of(id)
    id = tonumber(id)
    if not id then return nil end
    return IN.Game(id) or IN.Known(id)
end

-- Pure: is this no name, but what stood there while Flow waited for one (or the number older versions kept)?
function IN.IsPlain(name)
    return text(name) == nil or PLAIN[name] == true or name:find("^[Ii]tem %d+$") ~= nil
end
function IN.Plain(id, counted)
    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local ok, _, _, _, _, _, class = pcall(function() return get(tonumber(id)) end)
    return (IN.KIND[ok and class or 0] or IN.ANY)[counted and 2 or 1]
end

local function ask(id)
    local w = IN.waiting[id]
    if not w then
        w = {}
        IN.waiting[id] = w
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    return w
end
function IN.Say(id, counted)
    local name = IN.Of(id)
    if name then return name end
    if tonumber(id) then ask(tonumber(id)) end
    return IN.Plain(id, counted)
end
function IN.InStep(id, counted)
    local name = IN.Of(id)
    if name then return name end
    if tonumber(id) then ask(tonumber(id)).steps = true end
    return IN.Plain(id, counted)
end
function IN.Late(name, id, counted)
    if IN.IsPlain(name) then return IN.Say(id, counted) end
    return name
end
function IN.When(id, fn)
    local name = IN.Of(id)
    if name or not tonumber(id) then fn(name or IN.Plain(id)) return end
    local told = false
    local function tell()
        if told then return end
        told = true
        fn(IN.Of(id) or IN.Plain(id))
    end
    local w = ask(tonumber(id))
    w.tell = w.tell or {}
    w.tell[#w.tell + 1] = tell
    ns.perf.Later(IN.WAIT, tell)
end
function IN.Diag(id)
    local name = IN.Of(id)
    return name and string.format("%s [%s]", name, tostring(id)) or ("item " .. tostring(id))
end

-- Every window that says names, drawn again: ns:Register("nameDraw", key, fn); fn(ids), the items whose names came
-- ({ [itemID] = true }), does nothing while its window is closed. Names come many at once: one drawing for all of
-- them, IN.GATHER seconds after the first.
IN.GATHER = 0.3
IN.came = {}
function IN.Draw()
    local ids = IN.came
    local steps = IN.steps
    IN.came, IN.due, IN.steps = {}, nil, nil
    if next(ids) == nil then return end
    for key, fn in ns:Each("nameDraw") do
        local ok, err = pcall(fn, ids)
        if not ok then ns:Log("items", "drawing " .. tostring(key) .. " with a name that came: " .. tostring(err)) end
    end
    -- (After the lists the steps are made from: those keep their words for some seconds.)
    if steps and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("an item's name came") end
end
-- The game answered. ok false: it has no such item. -> was it waited for
function IN.Arrived(id, ok)
    local w = id and IN.waiting[id]
    if not w then return false end
    if ok == false then w.none = true; w.steps = nil   -- (kept, so it isn't asked again and again)
    else IN.waiting[id] = nil end
    for _, tell in ipairs(w.tell or {}) do tell() end
    w.tell = nil
    if ok == false then return true end
    IN.came[id] = true
    if not IN.due then IN.due = true; ns.perf.Later(IN.GATHER, IN.Draw) end
    IN.steps = IN.steps or w.steps
    return true
end
ns:On("GET_ITEM_INFO_RECEIVED", function(id, ok) IN.Arrived(id, ok) end)
ns:Register("testAside", "names waited for", { of = function() return IN end, empty = { "waiting", "came" }, none = { "due", "steps" } })
