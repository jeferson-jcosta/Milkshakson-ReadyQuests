-- Abandon a quest -> a list of its items in your bags, each with "Delete".
-- When the game asks to abandon (C_QuestLog.SetAbandonQuest, from our menu or
-- the game's own), we note the quest: its objectives, description and usable
-- item, while it is still in the log. Once it is abandoned
-- (C_QuestLog.AbandonQuest), ONLY the bag items that belong to it are listed
-- (no item found = no window):
--   * items the game ties to the quest (GetContainerItemQuestInfo questID),
--   * its usable item (GetQuestLogSpecialItemInfo),
--   * quest items whose name is in its objectives ("Wolf Pelt: 3/8") or
--     description (GetQuestLogQuestText).
-- Items another quest of the log still names are never listed.
-- Apart, a button on the game's bags ("Clean useless quest items") lists the
-- quest items no quest in your log uses (quest starters left out).
-- Deleting is always your click, twice (Delete -> Sure?), one stack at a time.
-- Options db.abandonItems, db.bagButton (on).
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
    local function pack(...) return { n = select("#", ...), ... } end
    local r = pack(pcall(f, ...))          -- every result (the item class is the 6th)
    if r[1] then return (unpack or table.unpack)(r, 2, r.n) end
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

-- the quest's description and objectives text (the game gives them for the
-- selected quest: it is selected for a moment, then the old one is selected again)
local function QuestText(id, out)
    local get, sel = C_QuestLog.GetSelectedQuest, C_QuestLog.SetSelectedQuest
    if not (sel and GetQuestLogQuestText) then return out end
    local old = Call(get)
    if old ~= id then Call(sel, id) end
    local desc, obj = Call(GetQuestLogQuestText)
    if old and old ~= id then Call(sel, old) end
    if type(desc) == "string" and desc ~= "" then out[#out + 1] = desc end
    if type(obj) == "string" and obj ~= "" then out[#out + 1] = obj end
    return out
end

local function Snapshot(id)
    if not id or id == 0 then return nil end
    return { id = id, title = Call(C_QuestLog.GetTitleForQuestID, id) or Call(C_QuestLog.GetTitleForLogIndex, LogIndex(id)),
        texts = QuestText(id, ObjectiveTexts(id)), special = SpecialItem(id) }
end

-- Does a quest text name this item? The whole name, or one of its own words
-- (4+ letters: "Gema do Primeiro Khan" is named by "...as gemas dos Khans").
-- Loose on purpose: a quest that may use an item keeps it off the delete lists.
local STOP = { para = true, with = true, from = true, that = true, this = true, your = true, sua = true,
    seu = true, como = true }
local function Words(name)
    local out = {}
    for w in name:lower():gmatch("[^%s%p]+") do
        if #w >= 4 and not STOP[w] then out[#out + 1] = w end
    end
    return out
end
local function Mentions(texts, name)
    if not name or name == "" then return false end
    local words = Words(name)
    for _, t in ipairs(texts) do
        if t:find(name, 1, true) then return true end
        local low = t:lower()
        for _, w in ipairs(words) do if low:find(w, 1, true) then return true end end
    end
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
            for _, t in ipairs(QuestText(info.questID, ObjectiveTexts(info.questID))) do texts[#texts + 1] = t end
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
                -- the name from the bag's own link (always there; the item cache may not be)
                local link = type(info.hyperlink) == "string" and info.hyperlink:match("%[(.-)%]") or nil
                out[#out + 1] = { bag = bag, slot = slot, id = info.itemID, count = info.stackCount or 1,
                    quality = info.quality, icon = info.iconFileID, locked = info.isLocked,
                    name = (link ~= "" and link) or info.itemName,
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
            local name = s.name or ItemName(s.id)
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
    local clean = shown.mode == "clean"
    frame.title:SetText(clean and L.QI_CLEAN_TITLE or L.QI_TITLE)
    frame.quest:SetText(clean and L.QI_CLEAN_INFO or L.QI_ABANDONED:format(shown.title or "?"))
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
    -- abandoned: that quest's items; clean: quest items no quest in the log uses
    for _, e in ipairs(clean and shown.orphan or shown.mine) do Item(e) end
    if i == 0 then Head(clean and L.QI_CLEAN_NONE or L.QI_NONE) end
    for j = i + 1, #rows do rows[j]:Hide(); rows[j].e = nil end
    content:SetHeight(math.max(-y, 1))
end

-- mode "abandon" (p = the abandoned quest: only its items; nothing found =
-- no window) or "clean" (the bag button: quest items no quest in the log uses)
function Q:Show(p, mode)
    local mine, orphan = Q:Find(p)
    if mode ~= "clean" and #mine == 0 then return false end
    if not frame then Build() end
    shown = { mode = mode or "abandon", title = p and p.title, mine = mine, orphan = orphan }
    Draw()
    frame:Show()
    frame:Raise()
    return true
end

function Q:Clean()
    if InCombatLockdown and InCombatLockdown() then return end
    if frame and frame:IsShown() and shown and shown.mode == "clean" then frame:Hide(); return end
    Q:Show(nil, "clean")
end

-- a button on the game's bags: "Clean useless quest items" (option bagButton, on)
local bagBtn
local function BagButton()
    if bagBtn then return end
    bagBtn = CreateFrame("Button", "ReadyQuestsCleanQuestItems", UIParent)
    bagBtn:SetSize(22, 22)
    bagBtn:SetFrameStrata("HIGH")
    bagBtn:SetNormalTexture("Interface\\GossipFrame\\AvailableQuestIcon")
    bagBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    bagBtn:SetScript("OnClick", function() Q:Clean() end)
    bagBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(L.QI_CLEAN_TITLE, 1, 0.82, 0)
        GameTooltip:AddLine(L.QI_CLEAN_TIP, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    bagBtn:SetScript("OnLeave", GameTooltip_Hide)
    bagBtn:Hide()
end

-- follows the first open bag window (combined backpack or the backpack)
local function SyncBagButton()
    local db = _G.ReadyQuestsDB
    if db and db.bagButton == false then if bagBtn then bagBtn:Hide() end; return end
    local host
    for _, n in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
        local f = _G[n]
        if f and f.IsShown and f:IsShown() then host = f; break end
    end
    if not host then if bagBtn then bagBtn:Hide() end; return end
    BagButton()
    bagBtn:ClearAllPoints()
    bagBtn:SetPoint("BOTTOMRIGHT", host, "TOPRIGHT", -4, 2)
    bagBtn:Show()
end
Q.SyncBagButton = SyncBagButton

local hookedBags = {}
local function HookBags()
    for _, n in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1" }) do
        local f = _G[n]
        if f and f.HookScript and not hookedBags[n] then
            hookedBags[n] = true
            f:HookScript("OnShow", SyncBagButton)
            f:HookScript("OnHide", SyncBagButton)
        end
    end
end
local bagEv = CreateFrame("Frame")
pcall(bagEv.RegisterEvent, bagEv, "PLAYER_LOGIN")
bagEv:SetScript("OnEvent", function() HookBags(); SyncBagButton() end)

-- The quest the game is about to abandon: C_QuestLog (modern) or the old
-- global API (GetAbandonQuestName / the quest log selection).
local function AbandonID()
    local id = Call(C_QuestLog.GetAbandonQuest)
    if id and id ~= 0 then return id end
    id = Call(C_QuestLog.GetSelectedQuest)
    if id and id ~= 0 then return id end
    local idx = Call(GetQuestLogSelection)
    local info = idx and Call(C_QuestLog.GetInfo, idx)
    return type(info) == "table" and info.questID or nil
end

-- Light copy of every quest in the log (title, objectives, usable item), kept
-- up to date, so an abandon seen only by its event (QUEST_REMOVED without a
-- turn-in) still knows what the quest was.
local cache, turnedIn, handled = {}, {}, {}

-- the game asks to abandon: note the quest while it is still in the log
local function OnSetAbandon()
    if not On() then return end
    pending = Snapshot(AbandonID())
end

local function ShowLater(p)
    if not p or handled[p.id] then return end
    handled[p.id] = true
    C_Timer.After(5, function() handled[p.id] = nil end)    -- (hook and event both see one abandon)
    C_Timer.After(0.5, function()
        if InCombatLockdown and InCombatLockdown() then return end
        local found = Q:Show(p, "abandon")
        local db = _G.ReadyQuestsDB
        if db then db.qiLast = { id = p.id, title = p.title, texts = p.texts, special = p.special, shown = found } end
    end)
end

-- abandoned: list its items (after the bags and the log settle)
local function OnAbandon()
    local p = pending
    pending = nil
    if not (p and On()) then return end
    ShowLater(p)
end

if hooksecurefunc then
    if C_QuestLog then
        if C_QuestLog.SetAbandonQuest then hooksecurefunc(C_QuestLog, "SetAbandonQuest", OnSetAbandon) end
        if C_QuestLog.AbandonQuest then hooksecurefunc(C_QuestLog, "AbandonQuest", OnAbandon) end
    end
    -- the old global API (a quest log that still uses it)
    if type(_G.SetAbandonQuest) == "function" then hooksecurefunc("SetAbandonQuest", OnSetAbandon) end
    if type(_G.AbandonQuest) == "function" then hooksecurefunc("AbandonQuest", OnAbandon) end
end
Q.OnSetAbandon, Q.OnAbandon = OnSetAbandon, OnAbandon

local function Cache()
    local n = Call(C_QuestLog.GetNumQuestLogEntries) or 0
    local seen = {}
    for i = 1, n do
        local info = Call(C_QuestLog.GetInfo, i)
        if type(info) == "table" and not info.isHeader and info.questID then
            seen[info.questID] = true
            cache[info.questID] = { id = info.questID, title = info.title, texts = ObjectiveTexts(info.questID),
                special = SpecialItem(info.questID) }
        end
    end
    for id in pairs(cache) do if not seen[id] then cache[id] = nil end end
end

local qev, cacheDue = CreateFrame("Frame"), false
for _, e in ipairs({ "PLAYER_LOGIN", "QUEST_ACCEPTED", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do
    pcall(qev.RegisterEvent, qev, e)
end
qev:SetScript("OnEvent", function(_, event, a)
    if event == "QUEST_TURNED_IN" then
        if a then turnedIn[a] = true end
    elseif event == "QUEST_REMOVED" then
        -- removed without a turn-in = abandoned (or failed): its items, if the hook missed it
        local p = a and cache[a]
        if p and On() and not handled[a] then
            C_Timer.After(0.3, function()
                if turnedIn[a] or handled[a] then return end
                ShowLater(p)
            end)
        end
        return
    end
    if not cacheDue then
        cacheDue = true
        C_Timer.After(1, function() cacheDue = false; Cache() end)  -- coalesced
    end
end)
Q.Cache = Cache

-- /rq debug items: what the game says about each quest item in the bags,
-- the quests of the log, and the last abandon (also in ReadyQuestsDB.lastDebug)
function Q:Debug()
    local ids, special, texts = LogUse()
    print(("log: %d quests, %d texts, %d usable items"):format((function() local n = 0 for _ in pairs(ids) do n = n + 1 end return n end)(), #texts, (function() local n = 0 for _ in pairs(special) do n = n + 1 end return n end)()))
    local mine, orphan = Q:Find(nil)
    local isOrphan = {}
    for _, e in ipairs(orphan) do isOrphan[e.id] = true end
    for _, s in ipairs(Bags()) do
        local qi = s.quest
        local cls = ItemClass(s.id)
        if qi.isQuestItem or qi.questID or cls == QUEST_CLASS then
            local name = s.name or ItemName(s.id) or "?"
            local by
            for _, t in ipairs(texts) do
                if Mentions({ t }, name) then by = t:sub(1, 50); break end
            end
            print(("#%d %s | class=%s questItem=%s questID=%s active=%s | special=%s | text=%s | clean=%s"):format(
                s.id, name, tostring(cls), tostring(qi.isQuestItem), tostring(qi.questID), tostring(qi.isActive),
                tostring(special[s.id] or false), tostring(by), tostring(isOrphan[s.id] or false)))
        end
    end
    local last = _G.ReadyQuestsDB and _G.ReadyQuestsDB.qiLast
    if last then
        print(("last abandon: #%s %s special=%s shown=%s"):format(tostring(last.id), tostring(last.title), tostring(last.special), tostring(last.shown)))
        for _, t in ipairs(last.texts or {}) do print("   " .. t:sub(1, 120)) end
    else
        print("last abandon: none seen")
    end
end

---------------------------------------------------------------------------
-- Usable bag item of a quest that has no quest-log usable item
-- (e.g. "Meet at the Grave": drink the Videre Elixir). The game gives no
-- button for it; we offer one when a bag item with a "Use:" effect
--   * is tied to the quest by the game (GetContainerItemQuestInfo questID), or
--   * is named, whole name, in the quest's objectives or description.
-- Pressing it is always your click (secure item button), like the game's own.
---------------------------------------------------------------------------
local qtexts = {}          -- questID -> its texts (they do not change; read once)
local usable               -- bag snapshot: { {id, name, count, icon, link, questID} } of items with a use effect

local function HasUse(id)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    return Call(f, id) ~= nil
end

local function UsableBag()
    if usable then return usable end
    usable = {}
    local byId = {}
    for _, s in ipairs(Bags()) do
        local e = byId[s.id]
        if e then
            e.count = e.count + (s.count or 1)
            if s.quest.questID and not e.questID then e.questID = s.quest.questID end
        elseif HasUse(s.id) then
            e = { id = s.id, name = s.name or ItemName(s.id), count = s.count or 1, icon = s.icon,
                questID = s.quest.questID }
            byId[s.id] = e
            usable[#usable + 1] = e
        end
    end
    return usable
end

local function TextsOf(id)
    local t = qtexts[id]
    if not t then
        t = QuestText(id, {})
        qtexts[id] = t
    end
    local out = {}
    for _, x in ipairs(ObjectiveTexts(id)) do out[#out + 1] = x:lower() end
    for _, x in ipairs(t) do out[#out + 1] = x:lower() end
    return out
end

-- { link, icon, charges, itemID } or nil
function Q:UseItem(id)
    if not id then return nil end
    local bag = UsableBag()
    if #bag == 0 then return nil end
    local texts
    for _, e in ipairs(bag) do
        local hit = e.questID == id
        if not hit and e.name and e.name ~= "" then
            texts = texts or TextsOf(id)
            local n = e.name:lower()
            for _, t in ipairs(texts) do
                if t:find(n, 1, true) then hit = true; break end
            end
        end
        if hit then
            return { link = "item:" .. e.id, icon = e.icon, charges = e.count, itemID = e.id, bag = true }
        end
    end
end

local bev, bagDue = CreateFrame("Frame"), false
for _, e in ipairs({ "BAG_UPDATE_DELAYED", "QUEST_REMOVED" }) do pcall(bev.RegisterEvent, bev, e) end
bev:SetScript("OnEvent", function(_, event, a)
    if event == "QUEST_REMOVED" then
        if a then qtexts[a] = nil end
        return
    end
    if bagDue then return end
    bagDue = true
    C_Timer.After(0.5, function()             -- coalesced: a looted stack fires many updates
        bagDue = false
        local old = usable
        usable = nil
        local sig, was = {}, {}
        for _, e in ipairs(UsableBag()) do sig[#sig + 1] = e.id .. "x" .. e.count end
        for _, e in ipairs(old or {}) do was[#was + 1] = e.id .. "x" .. e.count end
        -- refresh only when an item with a use effect came, went or was used
        if old and table.concat(sig, ",") ~= table.concat(was, ",") and ns.RequestRefresh then ns.RequestRefresh(false) end
    end)
end)
