-------------------------------------------------------------------------------
-- Flow - Quests/QuestHeld.lua (26.52.122)
-- A quest's thing in your bank or your mail is a thing you have.
--
-- Compendium of the Fallen was picked up, Flow Banker put the book in the bank for its hand-in across the sea, and the
-- game, which counts only your bags, called the quest 0/1 again. Flow's lists repeated that, and the player went back
-- into the dungeon to look for a book they had. The route knew (Goals.lua, 0.35.398); each list that asked the quest
-- log alone didn't. So whether a quest is finished is asked here: ns.questHeld.Finished() for a list of quests,
-- QH.Of(quest) for one, objective by objective. Never the log's "complete" alone where a list says what's left.
--
-- It counts what's there (the bank as last seen, the mailbox as last read), not what Flow Banker means to keep: a quest
-- with one thing in the bank and another still to get isn't finished.
-------------------------------------------------------------------------------

local _, ns = ...
local QH = {}
ns.questHeld = QH

QH.MAIL_DAYS = 30   -- a mailbox read longer ago says nothing: a letter is gone by then

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: where what an objective still lacks is. bank, mail: how many are there; need, have: the objective's counts.
-- -> "bank" | "mail" | "both" (each has some) | nil (not enough)
function QH.Where(bank, mail, need, have)
    bank, mail = tonumber(bank) or 0, tonumber(mail) or 0
    local enough = ns.questBags.Banked
    if enough(bank, need, have) then return "bank" end
    if enough(mail, need, have) then return "mail" end
    return enough(bank + mail, need, have) and "both" or nil
end

QH.WORDS = { bank = "in your bank", mail = "in your mail", both = "in your bank and your mail" }
QH.FROM = { bank = "your bank", mail = "your mail", both = "your bank and your mail" }

-- Pure: a quest of your log. itemOf(i) -> the item its objective i collects, or nil; bankOf(id), mailOf(id) -> counts.
-- -> { [objective] = where }, and where all that's left of it is (nil: something is still to do, or it's finished anyway)
function QH.Read(q, itemOf, bankOf, mailOf)
    local by, at, all = {}, nil, true
    if type(q) ~= "table" or q.complete or q.failed then return by, nil end
    for i, o in ipairs(q.objectives or {}) do
        if not o.finished then
            local id = itemOf(i)
            local have, need = ns.quests.Counts(o)
            local where = id and QH.Where(bankOf(id), mailOf(id), need, have) or nil
            by[i] = where
            if not where then all = false
            else at = (at == nil or at == where) and where or "both" end
        end
    end
    return by, all and at or nil
end

-- What to do with it, in words. at: QH.Read's second; quest: its number (26.53.137: one whose step you skipped isn't asked for)
function QH.Line(at, quest)
    if at ~= "mail" and ns.bankFetch.Skipped(quest) then return "You have what it asks for, " .. QH.WORDS[at] .. ": " .. ns.bankFetch.SKIPPED .. "." end
    return "You have what it asks for, " .. QH.WORDS[at] .. ": take it out before you hand it in."
end

-------------------------------------------------------------------------------
-- From the game and Flow's own record of your bank and mail
-------------------------------------------------------------------------------

function QH.InBank(id) return ns.skillPlan.BankCount(id) end
function QH.InMail(id)
    local box = ns.db and ns.db.ledger and ns.db.ledger.mailbox
    if not (box and time() - (tonumber(box.at) or 0) < QH.MAIL_DAYS * 86400) then return 0 end
    return ns.buyLog.MailCount(id)
end

local items = {}   -- [quest] = { [objective] = item }: the quest data's, the same all session
function QH.Items(quest)
    if not items[quest] then
        local ok, raw = pcall(function() return ns.quests:QuestieGet("GetQuest", quest) end)
        if not (ok and type(raw) == "table") then return {} end   -- (not read yet: asked again)
        local list = {}
        for i, od in ipairs(raw.ObjectiveData or {}) do if od.Type == "item" then list[i] = od.Id end end
        items[quest] = list
    end
    return items[quest]
end

-- A quest of your log (ns.quests.Log's entry) -> QH.Read's two.
function QH.Of(q)
    if type(q) ~= "table" or q.complete or q.failed or not q.id then return {}, nil end
    local list = QH.Items(q.id)
    if next(list) == nil then return {}, nil end
    return QH.Read(q, function(i) return list[i] end, QH.InBank, QH.InMail)
end

local function log()
    local ok, l = pcall(ns.quests.Log)
    return ok and type(l) == "table" and l or {}
end
-- Which quests of your log are finished: the game says so, or all that's left is in your bank or mail.
-- -> { [id] = true }, { [id] = where } (those of the second kind)
function QH.Finished(list)
    local out, held = {}, {}
    for _, q in ipairs(list or log()) do
        if q.complete then out[q.id] = true
        else
            local _, at = QH.Of(q)
            if at then out[q.id], held[q.id] = true, at end
        end
    end
    return out, held
end
-- One quest's, by its number: where its things are, or nil.
function QH.At(id)
    if not id then return nil end
    for _, q in ipairs(log()) do if q.id == id then return (select(2, QH.Of(q))) end end
    return nil
end
