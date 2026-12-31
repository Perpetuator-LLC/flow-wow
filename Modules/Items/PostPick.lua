-------------------------------------------------------------------------------
-- Flow - Items/PostPick.lua
-- Post what you pick, whatever Flow thinks of it (26.53.24).
--
-- "I've had a few of these items now that I've wanted to post on the auction house, and it's not very easy to use all
-- the flow infrastructure ... we should allow a user to just pick something from their bag and say, I want to post
-- this, even though we don't really think at the time that the user would want to do it."
-- Flow Auctions listed only what Flow's own rules had for the auction house: 53 Silk Cloth, kept for First Aid and
-- bought back once, could be posted only in the game's own window, without Flow's price.
--
-- With Flow Auctions open at an auction house:
--   * right-click it in your bags: the game's own way to put something up for sale there. Flow follows the game's call
--     (hooksecurefunc on its window's SetPostItem) and never stands in for a bag click;
--   * or drag it onto Flow Auctions, whatever view shows: the window says "Drop it here to post it" while you hold it.
-- It's the first row of the Sell page then, with Flow's price looked up now, and works as every row does. The row says
-- what Flow would have done with it, and posts all the same.
--
-- Only for now: the pick ends once it's posted, when you right-click its row, and when you leave the auction house.
-- Then Flow's own rules decide again. Nothing is saved: a pick is about this pile, on this visit. Until then nothing
-- else of Flow's touches it: the "postPick" rule comes before every other one (Disposition.lua).
-------------------------------------------------------------------------------
local _, ns = ...
local K = {}
ns.postPick = K
local D = ns.disposition

-- { [itemID] = { id, name, link, seq, n (how many are left to post; nil: all you carry), yours ({ [itemID] = { count, each }
-- }: what you typed in its row), was ({ action, reason }: Flow's own verdict) } }
K.list = {}
K.seq = 0
ns:Register("testAside", "postPick", { of = function() return K end, empty = { "list" }, keep = { "seq" } })

function K.Of(id) return id and K.list[id] or nil end

ns:Register("disposition", "postPick", { order = 0.3, check = function(i)
    if i.away or i.bound or not K.Of(i.id) then return nil end
    -- (The price as the rule for materials weighs it: past a thin cheapest. Never held for a look-up: you want it up.)
    local ah, at = D:AuctionQuote(i.link)
    local check
    for k, v in pairs(D.CheckOf(i.id, ah, i.sellPrice, i.name, at) or {}) do check = check or {}; check[k] = v end
    if check then check.hold = nil end
    return { action = "ah", ahCandidate = true, listed = true, check = check, reason = "you picked it to post at the auction house" }
end })

-------------------------------------------------------------------------------
-- Words
-------------------------------------------------------------------------------
-- Pure: what Flow would have done, in a few words. was: { action, reason }; -> text, or nil (it's for the auction house
-- by Flow's own rules too, or a vendor's: K.Words says which pays more)
function K.WasWords(was)
    local a = was and was.action
    local why = was and was.reason and was.reason ~= "" and (": " .. was.reason) or ""
    if a == "keep" then return "Flow would keep it" .. why end
    if a == "equip" then return "Flow would have you wear it" .. why end
    if a == "de" then return "Flow would disenchant it" .. why end
    return nil
end
-- Pure: what a vendor pays against it. net: what one sold leaves (P.Net); beats: worth posting by Flow's rule. -> text or nil
function K.VendorWords(vendor, net, beats, coin)
    if beats or (vendor or 0) <= 0 then return nil end
    return net < vendor and ("a vendor pays more: " .. coin(vendor)) or ("hardly more than a vendor's " .. coin(vendor))
end
-- A picked row's words, all of them (the row shows the first, cut at its edge; its tooltip each). -> { text }
function K.Words(row, coin)
    local P = ns.posting
    local out = {}
    out[1] = K.WasWords(row.pick and row.pick.was)
    if not row.noPrice then
        out[#out + 1] = K.VendorWords(row.vendor, P.Net(row.each, row.vendor, P.Cut(), P.DepShare(row.id)), P.Beats(row.each, row.vendor, 1, P.Cut(), P.DepShare(row.id)), coin)
    end
    return out
end
K.NO_PRICE = "no auction price seen: type yours"
K.HINT = "Right-click or drag anything in your bags here to post it too."
K.ENDS = "You picked it. Once it's posted, taken off, or you leave the auction house, Flow's own rules decide again."
K.OFF = "Right-click: take it off the list."

-------------------------------------------------------------------------------
-- Picking
-------------------------------------------------------------------------------
-- The bag slots that hold an item, the profession pouch's too: fn(bag, slot, link)
local function slotsOf(id, fn)
    D:EachBagItem(function(bag, slot, link) if tonumber(link:match("item:(%d+)")) == id then fn(bag, slot, link) end end, true)
end
-- Its verdicts again, and only its: the rest of your bags stay decided.
local function decideAgain(id)
    slotsOf(id, function(bag, slot, link) D:Redecide(bag, slot, link) end)
    if ns.bagIcons and ns.bagIcons.MarkDirty then ns.bagIcons.MarkDirty() end
end

K.DecideAgain = decideAgain   -- (your price for a thing typed or cleared: Posting.lua P.SetYours)

-- What the game says (the self-tests stand in for these four). The link of what's in a bag slot:
function K.LinkAt(bag, slot) return (C_Container and C_Container.GetContainerItemLink or GetContainerItemLink)(bag, slot) end
-- Its word on auctioning it. -> false when it can't be
function K.GameTakes(bag, slot)
    local CA = _G.C_AuctionHouse
    local info = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bag, slot)
    -- (Still locked from the drag: the game says no to anything then. The post itself asks again.)
    if not (CA and CA.IsSellItemValid and ItemLocation) or (info and ns.api.Safe(info.isLocked)) then return nil end
    local ok, valid = pcall(CA.IsSellItemValid, ItemLocation:CreateFromBagAndSlot(bag, slot), false)
    if ok then return valid end
    return nil
end
-- What's on the cursor: its bag and slot ("item" alone: an item, not out of your bags), or nil
function K.Held()
    if not GetCursorInfo or GetCursorInfo() ~= "item" then return nil end
    local ok, bag, slot = pcall(function() return C_Cursor.GetCursorItem():GetBagAndSlot() end)
    if ok and bag and slot then return "item", bag, slot end
    return "item"
end
function K.LetGo() ClearCursor() end

-- Why this can't be posted, or nil. bound, takes: as the game says (nil: it doesn't); class: the item's class
function K.CantWhy(bound, takes, class)
    if bound then return "it's soulbound, so it can't go on the auction house" end
    if takes == false then return class == 12 and "a quest item: the auction house doesn't take those" or "the auction house doesn't take it" end
    return nil
end

local function say(text) if ns.posting then ns.posting.Say(text) end end
local function show()
    ns.posting.offset = 0
    ns.auctionHub:Show("sell")
end

-- Puts what's in a bag slot at the top of the Sell page. -> true, or false and why
function K.Pick(bag, slot)
    local P, AH = ns.posting, ns.auction
    local link = K.LinkAt(bag, slot)
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id then return false end
    local name = link:match("%[(.-)%]") or ns.itemName.Say(id)
    local why = not P.AtHouse() and "open an auction house first" or nil
    if not why then
        local okC, class = pcall(function() return (select(6, (C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant)(id))) end)
        why = K.CantWhy(D:IsBound(bag, slot), K.GameTakes(bag, slot), okC and class or nil)
    end
    if why then
        show()
        say(string.format("|cffff7070%s: %s.|r", name, why))
        return false, why
    end
    local p = K.list[id]
    if not p then
        -- (What Flow thinks of it, before the pick: a stack it would keep, if any, else the one you picked.)
        local was
        slotsOf(id, function(b, s, l)
            local v = D:IsBound(b, s) ~= true and D:Decide(b, s, l)
            if v and (not was or (v.action == "keep" and was.action ~= "keep")) then was = { action = v.action, reason = D.ShortReason(v.reason) } end
        end)
        local y = P.Yours(id)
        p = { id = id, name = name, was = was, yours = { [id] = y and { count = y.count, each = y.each } or nil } }
        K.list[id] = p
        ns:Log("ah", string.format("picked to post: %s; Flow had it: %s, %s", name, tostring(was and was.action), tostring(was and was.reason)))
    end
    K.seq = K.seq + 1
    p.seq, p.link, p.n = K.seq, link, nil   -- (picked again: on top, and all of it)
    decideAgain(id)
    if AH and AH.LookNow and AH.CanLook() then AH.LookNow(id, name, "post") end   -- (yours: it goes on with the read paused, 26.53.36)
    show()
    say(string.format("%s: on your list, to post at the price beside it. Right-click the row to take it off.", name))
    return true
end

-- Off the list. quiet: nothing repainted or said (it was posted: Posting.lua does both). -> true when it was on it
function K.End(id, quiet)
    local p = K.Of(id)
    if not p then return false end
    K.list[id] = nil
    decideAgain(id)
    if not quiet then
        local H = ns.auctionHub
        if H and H.IsOpen() then H:Fill() end
        say(string.format("%s: off the list. Flow's own rules decide again.", p.name))
    end
    return true
end
-- The auction house took some of it (Posting.lua P.Record). rest: how many of what you asked for are still to go up
-- (Post 1 of 10: 9; a full post: 0, and the pick is done).
function K.Posted(id, rest)
    local p = K.Of(id)
    if not p then return false end
    if (rest or 0) <= 0 then return K.End(id, true) end
    p.n = rest
    if p.yours[id] then p.yours[id].count = nil end
    return true
end
-- You left: every pick ends.
function K.EndAll()
    local was = K.list
    K.list = {}
    for id in pairs(was) do decideAgain(id) end
end
ns:On("AUCTION_HOUSE_CLOSED", function() K.EndAll() end)

-------------------------------------------------------------------------------
-- The two ways in
-------------------------------------------------------------------------------
-- A right-click in your bags (or a drop on the game's own sell slot): the game's window is told what to sell. Only with
-- Flow Auctions open: without it, a right-click is the game's alone.
function K.FromGame(loc)
    local H = ns.auctionHub
    if not (H and H.IsOpen()) then return false end
    local ok, bag, slot = pcall(function() return loc:GetBagAndSlot() end)
    if not (ok and bag and slot) then return false end
    return K.Pick(bag, slot)
end
-- Follows a window's SetPostItem, once.
function K.Follow(game)
    if type(game) ~= "table" or type(game.SetPostItem) ~= "function" or K.followed == game then return false end
    K.followed = game
    hooksecurefunc(game, "SetPostItem", function(_, loc)
        if loc then ns.postSent.Placed() end
        K.FromGame(loc)
    end)
    return true
end
ns:On("AUCTION_HOUSE_SHOW", function() K.Follow(_G.AuctionHouseFrame) end)

-- The drop: over the whole of Flow Auctions while you hold an item, so it doesn't matter what's under it.
local over
function K.Drop()
    local held, bag, slot = K.Held()
    if not held then return false end
    K.LetGo()   -- (back to its slot; nothing moved)
    if over then over:Hide() end
    if bag and ((bag >= 0 and bag <= 4) or bag == D.PouchBag()) then return K.Pick(bag, slot) end
    show()
    say("|cffff7070That isn't in your bags: only what's in them can be posted.|r")
    return false
end
function K.Over(hub)
    if over or not hub then return over end
    over = CreateFrame("Button", nil, hub)
    over:SetAllPoints()
    over:SetFrameLevel(hub:GetFrameLevel() + 100)
    over.bg = over:CreateTexture(nil, "BACKGROUND")
    over.bg:SetAllPoints()
    ns.theme:PaintGround(over.bg, 0.8)
    over.text = over:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    over.text:SetPoint("CENTER")
    over.text:SetText("Drop it here to post it")
    over:RegisterForClicks("LeftButtonUp")
    over:SetScript("OnClick", K.Drop)
    over:SetScript("OnReceiveDrag", K.Drop)
    over:Hide()
    return over
end
-- Shown or hidden, by what the cursor holds.
function K.CursorChanged()
    local H, P = ns.auctionHub, ns.posting
    local on = H and H.IsOpen() and P and P.AtHouse() and K.Held() ~= nil or false
    if on then K.Over(H._Frame()) end
    if over then over:SetShown(on) end
    return on
end
ns:On("CURSOR_CHANGED", function() K.CursorChanged() end)
-- Flow Auctions came up: with an item in your hand already, or before the game had made its own window.
function K.Opened()
    K.Follow(_G.AuctionHouseFrame)
    K.CursorChanged()
end
