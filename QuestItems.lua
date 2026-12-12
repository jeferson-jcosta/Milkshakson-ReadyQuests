-- Abandon a quest -> a list of its items in your bags, each with "Delete".
-- When the game asks to abandon (C_QuestLog.SetAbandonQuest, from our menu or
-- the game's own), we note the quest: its objectives' text and its usable
-- item, while it is still in the log. Once it is abandoned
-- (C_QuestLog.AbandonQuest), the bag items that belong to it are listed:
--   * items the game ties to the quest (GetContainerItemQuestInfo questID),
--   * its usable item (GetQuestLogSpecialItemInfo),
--   * quest items whose name is in one of its objectives ("Wolf Pelt: 3/8").
-- And, apart, quest items no quest in your log uses any more (checked again
-- in the log, quest starters left out). Deleting is always your click, twice
-- (Delete -> Sure?), one item at a time. Option db.abandonItems (on).
local _, ns = ...
local L = ns.L
local Q = {}
ns.QuestItems = Q

local W, H, TOP, ROW = 340, 320, 30, 30
local QUEST_CLASS = 12
local QCOL = { [0] = "9d9d9d", [1] = "ffffff", [2] = "1eff00", [3] = "0070dd", [4] = "a335ee" }

local pending                  -- the quest the game asked to abandon
local frame, content, rows = nil, nil, {}
local shown                    -- { title, mine = {...}, orphan = {...} }

local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(f, ...)
    if ok then return a, b, c, d end
end

local function On()
    local db = _G.ReadyQuestsDB
    return not db or db.abandonItems ~= false
end

local function ItemClass(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local _, _, _, _, _, classID = Call(f, id)
    return classID
end

local function ItemName(id)
    return (ns.ItemName and ns.ItemName(id)) or Call(C_Item and C_Item.GetItemNameByID, id) or Call(GetItemInfo, id)
end

local function LogIndex(id)
    return Call(C_QuestLog.GetLogIndexForQuestID, id) or Call(GetQuestLogIndexByID, id)
end

-- the quest's usable item (an item ID)
local function SpecialItem(id)
    local idx = LogIndex(id)
    local link = idx and Call(GetQuestLogSpecialItemInfo, idx)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

local function ObjectiveTexts(id)
    local out = {}
    for _, o in ipairs(Call(C_QuestLog.GetQuestObjectives, id) or {}) do
        if type(o) == "table" and type(o.text) == "string" and o.text ~= "" then out[#out + 1] = o.text end
    end
    return out
end

local function Snapshot(id)
    if not id or id == 0 then return nil end
    return { id = id, title = Call(C_QuestLog.GetTitleForQuestID, id) or Call(C_QuestLog.GetTitleForLogIndex, LogIndex(id)),
        texts = ObjectiveTexts(id), special = SpecialItem(id) }
end

local function Mentions(texts, name)
    if not name or name == "" then return false end
    for _, t in ipairs(texts) do if t:find(name, 1, true) then return true end end
    return false
end

-- what the quests still in your log use: their IDs, usable items, objective text
-- (skip = the abandoned quest, in case the log still lists it)
local function LogUse(skip)
    local ids, special, texts = {}, {}, {}
    local n = Call(C_QuestLog.GetNumQuestLogEntries) or 0
    for i = 1, n do
        local info = Call(C_QuestLog.GetInfo, i)
        if type(info) == "table" and not info.isHeader and info.questID and info.questID ~= skip then
            ids[info.questID] = true
            local s = SpecialItem(info.questID)
            if s then special[s] = true end
            for _, t in ipairs(ObjectiveTexts(info.questID)) do texts[#texts + 1] = t end
        end
    end
    return ids, special, texts
end

local function BagLast()
    return (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + ((NUM_REAGENTBAG_SLOTS or 0) > 0 and 1 or 0)
end

-- every stack in the bags: { bag, slot, id, count, quality, icon, quest = questInfo }
local function Bags()
    local C, out = C_Container, {}
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return out end
    for bag = 0, BagLast() do
        for slot = 1, tonumber(Call(C.GetContainerNumSlots, bag)) or 0 do
            local info = Call(C.GetContainerItemInfo, bag, slot)
            if type(info) == "table" and info.itemID then
                out[#out + 1] = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1,
                    quality = info.quality, icon = info.iconFileID, locked = info.isLocked,
                    quest = Call(C.GetContainerItemQuestInfo, bag, slot) or {} }
            end
        end
    end
    return out
end

-- the items of the abandoned quest p, and quest items nothing in the log uses
function Q:Find(p)
    local mine, orphan, seen = {}, {}, {}
    local ids, special, texts = LogUse(p and p.id)
    for _, s in ipairs(Bags()) do
        if not seen[s.id] then
            local qi = s.quest
            local isQuest = qi.isQuestItem or ItemClass(s.id) == QUEST_CLASS
            local name = ItemName(s.id)
            local e = { id = s.id, name = name, icon = s.icon, quality = s.quality }
            local ofIt = p and ((qi.questID and qi.questID == p.id) or s.id == p.special
                or (isQuest and Mentions(p.texts or {}, name)))
            -- another quest of the log still uses it
            local other = special[s.id] or Mentions(texts, name)
                or (qi.questID and qi.questID ~= (p and p.id) and ids[qi.questID])
            if ofIt and not other then
                seen[s.id] = true; mine[#mine + 1] = e
            elseif isQuest and not other and not qi.questID then -- (quest starters are never listed here)
                seen[s.id] = true; orphan[#orphan + 1] = e
            end
        end
    end
    return mine, orphan
end

local function Count(id)
    return Call(C_Item and C_Item.GetItemCount, id) or Call(GetItemCount, id) or 0
end

-- delete one stack of the item (a click of yours); false when it can't
function Q:Delete(id)
    if Call(GetCursorInfo) then ns.Say(L.QI_CURSOR); return false end
    for _, s in ipairs(Bags()) do
        if s.id == id and not s.locked then
            if (s.quality or 1) >= 3 then ns.Say(L.QI_RARE); return false end  -- the game asks you to type DELETE
            C_Container.PickupContainerItem(s.bag, s.slot)
            local what, cid = GetCursorInfo()
            if what == "item" and cid == id then
                DeleteCursorItem()
                return true
            end
            ClearCursor()
            return false
        end
    end
    return false
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local Draw
local function Row_OnEnter(self)
    if not self.e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetItemByID(self.e.id)
    GameTooltip:Show()
end

local function Del_OnClick(btn)
    local row = btn.row
    local e = row.e
    if not e then return end
    if not btn.sure then
        btn.sure = true
        btn:SetText("|cffff4040" .. L.QI_SURE .. "|r")
        C_Timer.After(4, function()
            if btn.sure and row.e == e then btn.sure = false; btn:SetText(L.QI_DELETE) end
        end)
        return
    end
    btn.sure = false
    btn:SetText(L.QI_DELETE)
    if Q:Delete(e.id) then C_Timer.After(0.3, function() Draw() end) end
end

local function GetRow(i)
    if rows[i] then return rows[i] end
    local row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(22, 22)
    row.icon:SetPoint("LEFT", 6, 0)
    row.del = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
    row.del:SetSize(84, 22)
    row.del:SetPoint("RIGHT", -4, 0)
    row.del:SetText(L.QI_DELETE)
    row.del.row = row
    row.del:SetScript("OnClick", Del_OnClick)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.text:SetPoint("LEFT", 34, 0)
    row.text:SetPoint("RIGHT", row.del, "LEFT", -6, 0)
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)
    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = row
    return row
end

local function Place(row, y, h)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row:SetHeight(h)
    row:Show()
end

local function Build()
    frame = CreateFrame("Frame", "ReadyQuestsAbandonItems", UIParent, "BackdropTemplate")
    frame:SetSize(W, H)
    frame:SetPoint("CENTER", 0, 80)
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    if frame.SetBackdrop then
        frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        frame:SetBackdropColor(0, 0, 0, 0.92)
    end
    if ns.Theme then ns.Theme:Skin(frame, "window", 160) end
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
    tinsert(UISpecialFrames, "ReadyQuestsAbandonItems")
    frame:Hide()

    local band = frame:CreateTexture(nil, "BORDER")
    band:SetPoint("TOPLEFT", 4, -4)
    band:SetPoint("TOPRIGHT", -4, -4)
    band:SetHeight(TOP - 4)
    if ns.Theme then ns.Theme:Skin(band, "accent", 0.22) end
    local brand = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    brand:SetPoint("LEFT", band, "LEFT", 8, 0)
    brand:SetText("Milkshakson -")
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("LEFT", brand, "RIGHT", 4, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    if ns.Theme then ns.Theme:Skin(title, "title") end
    frame.title = title
    local close = CreateFrame("Button", "ReadyQuestsAbandonItemsClose", frame, "UIPanelCloseButton")
    close:SetSize(22, 22)
    close:ClearAllPoints()
    close:SetPoint("RIGHT", band, "RIGHT", -2, 0)
    local gear = CreateFrame("Button", "ReadyQuestsAbandonItemsGear", frame)
    gear:SetSize(18, 18)
    gear:SetPoint("RIGHT", close, "LEFT", -4, 0)
    gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    gear:SetScript("OnClick", function() if ns.OpenOptions then ns:OpenOptions() end end)
    local right = gear
    if ns.Theme and ns.Theme.Switch then
        local theme = ns.Theme:Switch(frame)
        frame.theme = theme
        theme:SetSize(18, 18)
        theme:SetPoint("RIGHT", gear, "LEFT", -4, 0)
        right = theme
    end
    title:SetPoint("RIGHT", right, "LEFT", -6, 0)

    frame.quest = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    frame.quest:SetPoint("TOPLEFT", 12, -(TOP + 6))
    frame.quest:SetPoint("RIGHT", -12, 0)
    frame.quest:SetJustifyH("LEFT")
    frame.quest:SetWordWrap(true)

    local scroll = CreateFrame("ScrollFrame", nil, frame)
    scroll:SetPoint("TOPLEFT", 6, -(TOP + 30))
    scroll:SetPoint("BOTTOMRIGHT", -6, 30)
    scroll:EnableMouseWheel(true)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(W - 12, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.min(math.max(self:GetVerticalScroll() - delta * ROW, 0), max))
    end)
    frame.note = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.note:SetPoint("BOTTOMLEFT", 12, 10)
    frame.note:SetPoint("RIGHT", -12, 0)
    frame.note:SetJustifyH("LEFT")
end

function Draw()
    if not (frame and shown) then return end
    frame.title:SetText(L.QI_TITLE)
    frame.quest:SetText(L.QI_ABANDONED:format(shown.title or "?"))
    frame.note:SetText(L.QI_NOTE)
    local i, y = 0, 0
    local function Head(text)
        i = i + 1
        local row = GetRow(i)
        row.e = nil
        row.icon:Hide(); row.del:Hide()
        row.text:SetText("|cffffd100" .. text .. "|r")
        row:EnableMouse(false)
        Place(row, y, 22); y = y - 22
    end
    local function Item(e)
        local n = Count(e.id)
        if n <= 0 then return end
        i = i + 1
        local row = GetRow(i)
        row.e = e
        row.icon:SetTexture(e.icon); row.icon:Show()
        row.del:Show(); row.del.sure = false; row.del:SetText(L.QI_DELETE)
        row.text:SetText("|cff" .. (QCOL[e.quality or 1] or "ffffff") .. (e.name or ("#" .. e.id)) .. "|r  |cffaaaaaax" .. n .. "|r")
        row:EnableMouse(true)
        Place(row, y, ROW); y = y - ROW
    end
    local first = i
    if #shown.mine > 0 then Head(L.QI_SEC_QUEST); for _, e in ipairs(shown.mine) do Item(e) end end
    if i == first + 1 then i = first; y = 0 end           -- the header alone: all deleted
    local mid, midY = i, y
    if #shown.orphan > 0 then Head(L.QI_SEC_ORPHAN); for _, e in ipairs(shown.orphan) do Item(e) end end
    if i == mid + 1 then i = mid; y = midY end
    if i == 0 then
        Head(L.QI_NONE)
    end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].e = nil end
    content:SetHeight(math.max(-y, 1))
end

function Q:Show(p)
    local mine, orphan = Q:Find(p)
    if #mine + #orphan == 0 then return false end
    if not frame then Build() end
    shown = { title = p and p.title, mine = mine, orphan = orphan }
    Draw()
    frame:Show()
    frame:Raise()
    return true
end

-- the game asks to abandon: note the quest while it is still in the log
local function OnSetAbandon()
    if not On() then return end
    local id = Call(C_QuestLog.GetAbandonQuest) or Call(C_QuestLog.GetSelectedQuest)
    pending = Snapshot(id)
end

-- abandoned: list its items (after the bags and the log settle)
local function OnAbandon()
    local p = pending
    pending = nil
    if not (p and On()) then return end
    C_Timer.After(0.5, function()
        if InCombatLockdown and InCombatLockdown() then return end
        Q:Show(p)
    end)
end

if hooksecurefunc and C_QuestLog then
    if C_QuestLog.SetAbandonQuest then hooksecurefunc(C_QuestLog, "SetAbandonQuest", OnSetAbandon) end
    if C_QuestLog.AbandonQuest then hooksecurefunc(C_QuestLog, "AbandonQuest", OnAbandon) end
end
Q.OnSetAbandon, Q.OnAbandon = OnSetAbandon, OnAbandon
