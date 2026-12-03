-------------------------------------------------------------------------------
-- Flow - Items/MoneyMode.lua
-- Make money at the auction house: one switch, off until you turn it on (0.35.657).
--
-- "I went to the bank and expected this first pass of our step 1 to pull all
-- these items out of the bank. Are you expecting me to do this manually? ...
-- Do we need to have like an enable for that? Because this might confuse a lot
-- of people ... it's still pretty experimental. But if that's turned on, then
-- ... the money printer goes brr should happen automatically, right?"
--
-- Flow already knew what to sell and where (Disposition, Flow Banker, Flow
-- Auctions), but each part waited for its own window and its own click. With
-- the switch on, your Flow key does the selling errands, one press a move:
--   * at an open bank: Flow Banker's Move items (what's for the auction house
--     or a vendor comes out as your bags allow; what's kept goes in);
--   * at an open auction house: Flow Auctions' Post next (the dearest first,
--     at the price Flow would ask; things worth 5s or more a few at a time).
-- A press per auction is the game's rule (it takes a posting only from a
-- click or key of yours), so the key is that press. Off, nothing changes.
-------------------------------------------------------------------------------

local _, ns = ...
local MM = {}
ns.moneyMode = MM

function MM.On() return ns.db ~= nil and ns.db.ah ~= nil and ns.db.ah.money == true end
function MM.Set(on)
    ns.db.ah = ns.db.ah or {}
    ns.db.ah.money = on and true or nil
end

-- Pure: what the key does now. -> "bank" | "post" | nil
--   on: the switch; combat; atBank / atHouse: that window is open; out: stacks to move at the bank;
--   toPost: things to list
function MM.Next(on, combat, atBank, out, atHouse, toPost)
    if not on or combat then return nil end
    if atBank and (out or 0) > 0 then return "bank" end
    if atHouse and (toPost or 0) > 0 then return "post" end
    return nil
end

-- The buttons the key presses (secure "click": the press is yours, so the game takes it).
local buttons = {}
function MM.Button(kind)
    if buttons[kind] then return buttons[kind] end
    local b = CreateFrame("Button", "FlowMoney" .. kind, UIParent)
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
    b:SetAlpha(0)
    b:EnableMouse(false)
    b:SetScript("OnClick", function() MM.Press(kind) end)
    b:Show()
    buttons[kind] = b
    return b
end

function MM.Press(kind)
    if kind == "bank" then
        local B = ns.banker
        if B and B.Both then
            local ok, err = pcall(B.Both, B)
            ns:Log("money", "bank: Move items " .. (ok and tostring(err or "nothing") or ("failed: " .. tostring(err))))
        end
    elseif kind == "post" then
        local H = ns.auctionHub
        if H and H.PostNext then
            local ok, posted, why = pcall(H.PostNext, H)
            ns:Log("money", "post next: " .. (ok and (posted and "posted" or ("not posted: " .. tostring(why))) or ("failed: " .. tostring(posted))))
        end
    end
end

-- What's waiting at each.
function MM.BankOut()
    local B = ns.banker
    if not (B and B.TakeStacks and B.Stacks and B.List) then return 0 end
    local okT, take = pcall(B.TakeStacks)
    local okP, put = pcall(function() return B.Stacks(B.List()) end)
    return (okT and take or 0) + (okP and put or 0), okT and take or 0
end
function MM.ToPost()
    local P = ns.posting
    if not (P and P.List) then return 0, nil end
    local ok, list = pcall(P.List)
    list = ok and list or {}
    return #list, list[1]
end

ns:Register("action", "money:sell", { order = 2.4, get = function()
    local B, P = ns.banker, ns.posting
    local atBank = B and B.AtBank and B.AtBank() or false
    local atHouse = P and P.AtHouse and P.AtHouse() or false
    if not MM.On() or not (atBank or atHouse) then return nil end
    local out, take = 0, 0
    if atBank then out, take = MM.BankOut() end
    local n, first = 0, nil
    if atHouse then n, first = MM.ToPost() end
    local kind = MM.Next(true, InCombatLockdown(), atBank, out, atHouse, n)
    if kind == "bank" then
        return { type = "click", button = MM.Button("bank"), icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
                 label = take > 0 and string.format("Flow Banker: take out %d stack(s) to sell", take) or "Flow Banker: put away what's kept" }
    elseif kind == "post" and first then
        local icon = ns.api and ns.api.ItemIcon and first.id and ns.api.ItemIcon(first.id) or "Interface\\Icons\\INV_Misc_Coin_01"
        local coin = ns.Money or tostring
        return { type = "click", button = MM.Button("post"), icon = icon,
                 label = string.format("Post %d x %s at %s each", first.count or 1, tostring(first.name), coin(first.each or 0)) }
    end
    return nil
end })

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "loot", label = "Make money at the auction house (experimental)",
        tip = "Your Flow key does the selling errands: at the bank it takes out what's for the auction house, "
            .. "at the auction house it posts the next thing, one press an auction, at the price Flow would ask. "
            .. "Off: Flow Banker and Flow Auctions wait for your clicks, as before.",
        get = MM.On, set = MM.Set }
end

ns.commands.money = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then MM.Set(arg == "on") end
    ns:Print("making money at the auction house: " .. (MM.On() and "on (your Flow key takes out at the bank and posts at the auction house)" or "off")
        .. ". /flow money on | off")
end

function MM.Lines()
    local B, P = ns.banker, ns.posting
    local out = { string.format("Flow: make money at the auction house: %s", MM.On() and "on" or "off") }
    local all, take = MM.BankOut()
    local n, first = MM.ToPost()
    out[#out + 1] = string.format("  at the bank now: %s; stacks to move %d (%d to take out)", tostring(B and B.AtBank and B.AtBank() or false), all, take)
    out[#out + 1] = string.format("  at the auction house now: %s; things to post %d%s", tostring(P and P.AtHouse and P.AtHouse() or false), n,
        first and string.format(" (next: %d x %s)", first.count or 1, tostring(first.name)) or "")
    return out
end
