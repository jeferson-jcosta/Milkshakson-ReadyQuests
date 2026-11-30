-- Optional integration with the Quest Completist addon (detected at runtime,
-- nothing required): a button on the title line opens it on your zone, and
-- every zone header shows that zone's "done / total" from Completist's own
-- data and filters (the game has no such count; Completist has a quest database).
-- Its globals used here: qcAreaIDToCategoryID (map ID -> its category),
-- qcGetZoneCompletionStats(category), qcCategoryName(category),
-- qcUpdateQuestList(category, 1), SlashCmdList.QUESTCOMPLETIST (= /qc).
local _, ns = ...
local L = ns.L
local C = {}
ns.Completist = C

local ICON = "Interface\\GossipFrame\\AvailableQuestIcon"
local CACHE = 5 -- seconds a zone's count is reused (Completist walks its whole zone list)
local cache = {}

function C:Loaded()
    return type(_G.qcAreaIDToCategoryID) == "table" and type(_G.qcGetZoneCompletionStats) == "function"
        and type(SlashCmdList) == "table" and type(SlashCmdList.QUESTCOMPLETIST) == "function"
end

function C:On()
    local db = _G.ReadyQuestsDB
    return type(db) == "table" and db.completist ~= false and C:Loaded()
end

-- Completist's category of a map (the map, else the zone it sits in).
function C:Category(mapID)
    local t = _G.qcAreaIDToCategoryID
    local id, n = mapID, 0
    while id and n < 3 do
        if t[id] then return t[id] end
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(id)
        id = info and info.parentMapID
        n = n + 1
    end
end

-- done, total, name of a map's zone (nil when Completist does not know it).
function C:Stats(mapID)
    if not (mapID and C:On()) then return end
    local cat = C:Category(mapID)
    if not cat then return end
    local now = GetTime()
    local c = cache[cat]
    if not c or now - c.t > CACHE then
        local ok, done, total = pcall(_G.qcGetZoneCompletionStats, cat)
        if not ok or type(done) ~= "number" or type(total) ~= "number" then return end
        local name
        if type(_G.qcCategoryName) == "function" then
            local ok2, nm = pcall(_G.qcCategoryName, cat)
            if ok2 and type(nm) == "string" and nm ~= "" then name = nm end
        end
        c = { t = now, done = done, total = total, name = name }
        cache[cat] = c
    end
    return c.done, c.total, c.name, cat
end

-- Opens Quest Completist (as /qc), on that map's zone when it knows it.
function C:Open(mapID)
    if not C:Loaded() then return false end
    local ok = pcall(SlashCmdList.QUESTCOMPLETIST, "")
    local cat = mapID and C:Category(mapID)
    if ok and cat and type(_G.qcUpdateQuestList) == "function" then pcall(_G.qcUpdateQuestList, cat, 1) end
    wipe(cache) -- (counts may change while it is open)
    return ok
end

local function Tip(self, mapID)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.QC_TITLE)
    local done, total, name = C:Stats(mapID)
    if done then
        GameTooltip:AddLine(L.QC_ZONE:format(name or "?", done, total), 1, 1, 1, true)
    end
    GameTooltip:AddLine(L.QC_CLICK, 0.5, 0.8, 1, true)
    GameTooltip:Show()
end

local function PlayerZone()
    return C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
end

-- Title line: a quest icon left of the search button.
function C:Title(frame, anchor)
    local b = CreateFrame("Button", "ReadyQuestsCompletistButton", frame)
    b:SetSize(14, 14)
    b:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexture(ICON)
    b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    b:SetScript("OnClick", function() C:Open(PlayerZone()) end)
    b:SetScript("OnEnter", function(self) Tip(self, PlayerZone()) end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    C.titleBtn = b
    return b
end

function C:Update()
    if C.titleBtn then C.titleBtn:SetShown(C:On() and true or false) end
end

-- A zone header: "done/total" of the zone with a quest icon, left of the
-- header's right column (taxi icon / count). Click opens Completist there.
function C:Header(row, mapID, rightOf)
    local done, total = C:Stats(mapID)
    local b = rawget(row, "qc")
    if not done or total <= 0 then
        if b then b:Hide() end
        return
    end
    if not b then
        b = CreateFrame("Button", nil, row)
        b:SetHeight(13)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(11, 11)
        b.icon:SetPoint("LEFT", 0, 0)
        b.icon:SetTexture(ICON)
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 2, 0)
        b:SetScript("OnClick", function(self) C:Open(self.map) end)
        b:SetScript("OnEnter", function(self) Tip(self, self.map) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        row.qc = b
    end
    b.map = mapID
    local col = done >= total and "|cff40ff40" or "|cffd0d0d0"
    b.text:SetText(col .. done .. "/" .. total .. "|r")
    local w = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth()
    b:SetWidth(13 + (type(w) == "number" and w or 30))
    b:ClearAllPoints()
    b:SetPoint("RIGHT", rightOf, "LEFT", -6, 0)
    b:Show()
end

function C:Hide(row)
    local b = rawget(row, "qc")
    if b then b:Hide() end
end
