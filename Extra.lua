-- Extra quest info: where the turn-in is (dungeon / cave / indoor) and quest chains.
local _, ns = ...

local DUNGEON = Enum and Enum.UIMapType and Enum.UIMapType.Dungeon or 4
local MICRO = Enum and Enum.UIMapType and Enum.UIMapType.Micro or 5

---------------------------------------------------------------------------
-- Turn-in place
---------------------------------------------------------------------------
local instanceCache = {}
local function IsInstance(mapID)
    if instanceCache[mapID] ~= nil then return instanceCache[mapID] end
    local yes = false
    if EJ_GetInstanceForMap then
        local ok, id = pcall(EJ_GetInstanceForMap, mapID)
        yes = ok and type(id) == "number" and id > 0 or false
    end
    -- Fallback: you are inside an instance and this is (part of) its map.
    if not yes and IsInInstance then
        local inInstance, kind = IsInInstance()
        if inInstance and (kind == "party" or kind == "raid") then
            local pmap = C_Map.GetBestMapForUnit("player")
            local cur = pmap
            for _ = 1, 4 do
                if not cur then break end
                if cur == mapID then yes = true break end
                local info = C_Map.GetMapInfo(cur)
                cur = info and info.parentMapID
            end
            if yes then instanceCache[mapID] = true end
            return yes -- not cached when false: depends on where you are
        end
    end
    instanceCache[mapID] = yes
    return yes
end

-- Returns kind ("dungeon" | "cave" | nil), placeName
function ns:GetPlace(map, x, y)
    if not map then return nil end
    local info = C_Map.GetMapInfo(map)
    if info and info.mapType == DUNGEON then
        return IsInstance(map) and "dungeon" or "cave", info.name
    end
    if x and y and C_Map.GetMapInfoAtPosition then
        local ok, child = pcall(C_Map.GetMapInfoAtPosition, map, x, y)
        if ok and child and child.mapID and child.mapID ~= map then
            if child.mapType == DUNGEON then
                return IsInstance(child.mapID) and "dungeon" or "cave", child.name
            elseif child.mapType == MICRO then
                return "cave", child.name
            end
        end
    end
    return nil
end

---------------------------------------------------------------------------
-- Quest chains: one quest leads to another. Game API only:
--  1. the game's quest lines (C_QuestLine), when it has one for the quest;
--  2. Forever Dungeon Journal's chain data, when that addon is installed;
--  3. links learned while playing: you turn a quest in and the same NPC
--     offers / gives you the next one. Kept in ReadyQuestsDB.chainLinks
--     (account-wide), so every character benefits.
---------------------------------------------------------------------------
local chainCache = {}

local function FromQuestLine(questID, mapID)
    if not (C_QuestLine and C_QuestLine.GetQuestLineInfo and C_QuestLine.GetQuestLineQuests) then return nil end
    local ok, info = pcall(C_QuestLine.GetQuestLineInfo, questID, mapID)
    if not (ok and type(info) == "table" and info.questLineID) then return nil end
    local ok2, quests = pcall(C_QuestLine.GetQuestLineQuests, info.questLineID)
    if not (ok2 and type(quests) == "table" and #quests > 1) then return nil end
    for i, id in ipairs(quests) do
        if id == questID then
            return { name = info.questLineName, pos = i, total = #quests, nextID = quests[i + 1], source = "questline" }
        end
    end
end

-- Forever Dungeon Journal (optional): its curated "required to unlock"
-- chains, FDJ.QUEST_PREREQ_CHAINS[finalQuest] = { step, step, ... }.
-- Steps of one choice (step.choice) count as one step, as FDJ shows them.
local fdjIndex -- questID -> { chain, index }
local function StepNumber(chain, index)
    local n, last = 0, nil
    for i = 1, math.min(index, #chain) do
        local c = type(chain[i]) == "table" and chain[i].choice or nil
        if c == nil or c ~= last then n = n + 1 end
        last = c
    end
    return n
end

local function FDJIndex()
    if fdjIndex then return fdjIndex end
    local FDJ = _G.ForeverDungeonJournal_NS
    local chains = FDJ and FDJ.QUEST_PREREQ_CHAINS
    if type(chains) ~= "table" then return nil end
    fdjIndex = {}
    for finalID, steps in pairs(chains) do
        if type(steps) == "table" and #steps > 0 then
            local full = {}
            for _, st in ipairs(steps) do
                if type(st) == "table" and st.id then full[#full + 1] = st end
            end
            if #full > 0 and full[#full].id ~= finalID then full[#full + 1] = { id = finalID } end
            for i, st in ipairs(full) do
                local cur = fdjIndex[st.id]
                -- a quest in several chains: keep the longest one
                if not cur or #full > #cur.chain then fdjIndex[st.id] = { chain = full, index = i } end
            end
        end
    end
    return fdjIndex
end

local function FromFDJ(questID)
    local idx = FDJIndex()
    local e = idx and idx[questID]
    if not e then return nil end
    local chain, i = e.chain, e.index
    local total = StepNumber(chain, #chain)
    if total < 2 then return nil end
    local pos = StepNumber(chain, i)
    -- next step: first quest after this one's choice group
    local nextStep
    local myChoice = chain[i].choice
    for k = i + 1, #chain do
        if myChoice == nil or chain[k].choice ~= myChoice then nextStep = chain[k]; break end
    end
    return { pos = pos, total = total, nextID = nextStep and nextStep.id, nextName = nextStep and nextStep.name,
        prevID = i > 1 and chain[i - 1].id or nil, source = "fdj" }
end

-- Learned links: chainLinks[prev] = { [next] = true, ... }
local prevOf -- next -> prev, rebuilt from chainLinks
local function Links()
    local db = _G.ReadyQuestsDB
    if not db then return nil end
    db.chainLinks = db.chainLinks or {}
    if not prevOf then
        prevOf = {}
        for prev, nexts in pairs(db.chainLinks) do
            for nxt in pairs(nexts) do prevOf[nxt] = prevOf[nxt] or prev end
        end
    end
    return db.chainLinks
end

local function Learn(prev, nxt)
    local links = Links()
    if not (links and prev and nxt and prev ~= nxt) then return end
    if links[prev] and links[prev][nxt] then return end
    links[prev] = links[prev] or {}
    links[prev][nxt] = true
    prevOf[nxt] = prevOf[nxt] or prev
    wipe(chainCache)
    if ns.Refresh then ns.Refresh() end
end

local function OnlyNext(links, id)
    local t = links[id]
    if not t then return nil, false end
    local only, n = nil, 0
    for nxt in pairs(t) do only, n = nxt, n + 1 end
    return n == 1 and only or nil, true
end

local function FromLearned(questID)
    local links = Links()
    if not links then return nil end
    local before, cur, seen = 0, questID, { [questID] = true }
    while before < 40 do
        local p = prevOf[cur]
        if not p or seen[p] then break end
        seen[p] = true
        before = before + 1
        cur = p
    end
    local nextID, hasNext = OnlyNext(links, questID)
    if before == 0 and not hasNext then return nil end
    local after, id = hasNext and 1 or 0, nextID
    while id and after < 40 and not seen[id] do
        seen[id] = true
        local n, more = OnlyNext(links, id)
        if not more then break end
        after = after + 1
        id = n
    end
    return {
        pos = before + 1, total = before + 1 + after, nextID = nextID,
        nextName = nextID and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(nextID) or nil,
        prevID = prevOf[questID], source = "learned",
    }
end

-- Returns { pos, total, nextID, nextName, name, source } or false
function ns:GetChain(questID, mapID)
    local c = chainCache[questID]
    if c ~= nil then return c end
    c = FromQuestLine(questID, mapID) or FromFDJ(questID) or FromLearned(questID) or false
    if c and c.nextID and not c.nextName and C_QuestLog.GetTitleForQuestID then
        c.nextName = C_QuestLog.GetTitleForQuestID(c.nextID)
    end
    chainCache[questID] = c
    return c
end

-- Learning: remember the last turn-in and who took it; a quest offered or
-- accepted from that same NPC right after is the next step.
local LINK_WINDOW = 30
local lastTurnIn -- { id, npc, t }
local dialogNpc

local function NpcGUID()
    return UnitGUID and UnitGUID("npc") or nil
end

local function FromSameGiver(npc)
    if not lastTurnIn or GetTime() - lastTurnIn.t > LINK_WINDOW then return false end
    if lastTurnIn.npc and npc then return lastTurnIn.npc == npc end
    -- no NPC on either side (auto-accepted follow-up): only right after
    return GetTime() - lastTurnIn.t < 3
end

local learner = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_COMPLETE", "QUEST_TURNED_IN", "QUEST_DETAIL", "QUEST_ACCEPTED" }) do
    pcall(learner.RegisterEvent, learner, e)
end
learner:SetScript("OnEvent", function(_, event, a, b)
    if event == "QUEST_COMPLETE" then
        dialogNpc = NpcGUID()
    elseif event == "QUEST_TURNED_IN" then
        lastTurnIn = { id = a, npc = NpcGUID() or dialogNpc, t = GetTime() }
    elseif event == "QUEST_DETAIL" then
        local id = GetQuestID and GetQuestID()
        if id and id > 0 and lastTurnIn and FromSameGiver(NpcGUID()) then Learn(lastTurnIn.id, id) end
    elseif event == "QUEST_ACCEPTED" then
        local id = b or a -- classic: (logIndex, questID); modern: (questID)
        if type(id) == "number" and lastTurnIn and FromSameGiver(NpcGUID()) then Learn(lastTurnIn.id, id) end
    end
end)

---------------------------------------------------------------------------
-- Quest type (dungeon / raid / group ...), from the game's quest tags
---------------------------------------------------------------------------
local QT = Enum and Enum.QuestTag or {}
local KIND = {
    [QT.Dungeon or 81] = "dungeon", [QT.Heroic or 85] = "dungeon",
    [QT.Raid or 62] = "raid", [QT.Raid10 or 88] = "raid", [QT.Raid25 or 89] = "raid",
    [QT.Group or 1] = "group", [QT.PvP or 41] = "pvp",
}
local typeCache = {}

-- Returns kind ("dungeon" | "raid" | "group" | "pvp" | nil), tagName
function ns:GetQuestType(questID)
    local c = typeCache[questID]
    if c then return c[1], c[2] end
    local tagID, tagName
    if C_QuestLog.GetQuestTagInfo then
        local ok, info = pcall(C_QuestLog.GetQuestTagInfo, questID)
        if ok and type(info) == "table" then tagID, tagName = info.tagID, info.tagName end
    elseif GetQuestTagInfo then
        local ok, id, name = pcall(GetQuestTagInfo, questID)
        if ok then tagID, tagName = id, name end
    end
    local kind = tagID and KIND[tagID] or nil
    typeCache[questID] = { kind, tagName }
    return kind, tagName
end

function ns:ResetPlaceCache()
    wipe(instanceCache)
end

---------------------------------------------------------------------------
-- Dungeon quests: is the turn-in inside or outside the dungeon?
-- Forever Dungeon Journal knows the turn-in NPC of dungeon quests (the game's
-- map often points at the entrance even when the NPC is inside). Without it,
-- the map at the turn-in spot decides.
---------------------------------------------------------------------------
local fdjIndex
local function FDJIndex()
    if fdjIndex ~= nil then return fdjIndex or nil end
    local FDJ = _G.ForeverDungeonJournal_NS
    if not (type(FDJ) == "table" and type(FDJ.DB) == "table") then
        fdjIndex = false
        return nil
    end
    fdjIndex = {}
    for name, dungeon in pairs(FDJ.DB) do
        if type(dungeon) == "table" and type(dungeon.quests) == "table" then
            for _, q in ipairs(dungeon.quests) do
                if type(q) == "table" and q.id and type(q.turnin) == "string" then
                    fdjIndex[q.id] = { turnin = q.turnin, dungeon = name, src = q }
                end
            end
        end
    end
    if type(FDJ.QUEST_PREREQ_DETAILS) == "table" then
        for id, d in pairs(FDJ.QUEST_PREREQ_DETAILS) do
            if type(d) == "table" and type(d.turnin) == "string" and not fdjIndex[id] then
                fdjIndex[id] = { turnin = d.turnin, src = d }
            end
        end
    end
    return fdjIndex
end

---------------------------------------------------------------------------
-- Names of the game's things in the game's language. The Dungeon Journal's
-- data is English ("Razorfen Downs"): the dungeon's name comes from the game
-- by its instance ID (GetRealZoneText), an item's by its ID; the Journal's
-- sentences go through the Journal's own translation. Else as it is.
---------------------------------------------------------------------------
local dungeonNames = {}
function ns.DungeonName(name)
    if type(name) ~= "string" or name == "" then return name end
    if dungeonNames[name] then return dungeonNames[name] end
    local FDJ = _G.ForeverDungeonJournal_NS
    local out
    local ids = type(FDJ) == "table" and type(FDJ.INSTANCE_ID_TO_DUNGEON) == "table" and FDJ.INSTANCE_ID_TO_DUNGEON
    if ids and GetRealZoneText then
        for id, n in pairs(ids) do
            if n == name then
                local ok, z = pcall(GetRealZoneText, id)
                if ok and type(z) == "string" and z ~= "" then out = z end
                break
            end
        end
    end
    if not out and type(FDJ) == "table" and type(FDJ.LocalizeDungeonName) == "function" then
        local ok, z = pcall(FDJ.LocalizeDungeonName, name)
        if ok and type(z) == "string" and z ~= "" then out = z end
    end
    out = out or name
    dungeonNames[name] = out
    return out
end

function ns.ItemName(id, fallback)
    local n = tonumber(id) and ((C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(tonumber(id)))
        or (GetItemInfo and GetItemInfo(tonumber(id))))
    if type(n) == "string" and n ~= "" then return n end
    return fallback
end

function ns.JournalText(text)
    local FDJ = _G.ForeverDungeonJournal_NS
    if type(text) == "string" and type(FDJ) == "table" and type(FDJ.LocalizeFreeText) == "function" then
        local ok, t = pcall(FDJ.LocalizeFreeText, text)
        if ok and type(t) == "string" and t ~= "" then return t end
    end
    return text
end

---------------------------------------------------------------------------
-- Where the objectives of a dungeon quest are: inside the instance or in the
-- area before its portal (Uldaman: Solution to Doom's tablet, Power Stones).
-- The game does not say it (inside an instance it gives no map; outside, its
-- map for every Uldaman quest is Badlands). Only Forever Dungeon Journal
-- (optional) has it: a sentence per objective item. Nothing is guessed: a
-- sentence counts only when it says so ("outside the instance", "before the
-- instance portal", "inside ...") or names a boss the Journal lists for that
-- dungeon (bosses are inside). Returns place ("inside" | "outside" | "both" |
-- nil), lines { {item, sentence}, ... }, journalLoaded.
---------------------------------------------------------------------------
local function Bosses(dungeon)
    local FDJ = _G.ForeverDungeonJournal_NS
    local d = FDJ and type(FDJ.DB) == "table" and dungeon and FDJ.DB[dungeon]
    local out = {}
    for _, b in ipairs(type(d) == "table" and type(d.bosses) == "table" and d.bosses or {}) do
        if type(b) == "table" then
            if type(b.name) == "string" then out[#out + 1] = b.name:lower() end
            for _, a in ipairs(type(b.aliases) == "table" and b.aliases or {}) do
                if type(a) == "string" then out[#out + 1] = a:lower() end
            end
        end
    end
    return out
end

local function SentencePlace(text, dungeon, bosses)
    local t = text:lower()
    if t:find("mostly", 1, true) or t:find("partly", 1, true) then return nil end
    local out = t:find("outside the instance", 1, true) or t:find("before the instance portal", 1, true)
        or t:find("before the portal", 1, true)
    local ins = t:find("inside the instance", 1, true) or (dungeon and t:find("inside " .. dungeon:lower(), 1, true))
    if not ins then
        for _, b in ipairs(bosses) do
            if t:find(b, 1, true) then ins = true; break end
        end
    end
    if out and ins then return nil end
    return out and "outside" or (ins and "inside") or nil
end

function ns:ObjectivePlace(questID)
    local idx = FDJIndex()
    if not idx then return nil, nil, false end
    local e = idx[questID]
    local src = e and e.src
    if type(src) ~= "table" then return nil, nil, true end
    local items = {}
    if type(src.requiredItem) == "table" then items[1] = src.requiredItem end
    for _, it in ipairs(type(src.requiredItems) == "table" and src.requiredItems or {}) do items[#items + 1] = it end
    if #items == 0 then return nil, nil, true end
    local bosses = Bosses(e.dungeon)
    local lines, inside, outside, unknown = {}, false, false, false
    for _, it in ipairs(items) do
        -- requiredItem = {id, name, 1, count, where}; requiredItems entries = {id, name, 1, where}
        local name = it[2]
        local where = (type(it[5]) == "string" and it[5]) or (type(it[4]) == "string" and it[4]) or nil
        if type(where) == "string" and where ~= "" then
            lines[#lines + 1] = { tostring(name or "?"), where, it[1] }
            local p = SentencePlace(where, e.dungeon, bosses)
            if p == "inside" then inside = true elseif p == "outside" then outside = true else unknown = true end
        else
            unknown = true
        end
    end
    local place
    if not unknown then place = (inside and outside) and "both" or (inside and "inside") or (outside and "outside") or nil end
    return place, lines, true
end

local function TextInside(turnin, dungeon)
    local FDJ = _G.ForeverDungeonJournal_NS
    if FDJ and FDJ.TurnInInsideDungeon then
        local ok, inside = pcall(FDJ.TurnInInsideDungeon, turnin, dungeon)
        if ok then return inside and true or false end
    end
    local t = turnin:lower()
    if t:find("outside", 1, true) then return false end
    return t:find("inside", 1, true) ~= nil
end

-- Returns side, turn-in text (from Forever Dungeon Journal) or nil, turn-in side.
-- side = where you go now: a dungeon quest still in progress is done inside
-- the dungeon ("inside") even when it is turned in outside (e.g. Mythology of
-- the Titans: book in Scarlet Monastery, turn-in in Ironforge). Once ready,
-- side = where the turn-in is.
-- Dungeon / raid quest: the game's tag, or listed by Forever Dungeon Journal
-- (optional) for a dungeon (old quests often have no tag).
function ns:IsDungeonQuest(questID)
    local kind = ns:GetQuestType(questID)
    if kind == "dungeon" or kind == "raid" then return true end
    local idx = FDJIndex()
    local e = idx and idx[questID]
    return (e and e.dungeon) and true or false
end

function ns:GetTurnInSide(q)
    local isDungeonQuest = q.qtype == "dungeon" or q.qtype == "raid"
    local idx = FDJIndex()
    local e = idx and idx[q.id]
    local turn
    -- side (the row's tag) only once the quest is ready: then you go turn it in.
    -- In progress the row shows where to DO it (5th value: the dungeon the
    -- Dungeon Journal lists it for); the turn-in stays in the tooltip.
    -- Returns side, turn-in text, turn-in side, listed for a dungeon, dungeon name.
    if e and (e.dungeon or isDungeonQuest) then
        turn = TextInside(e.turnin, e.dungeon) and "inside" or "outside"
        if not q.ready then return nil, e.turnin, turn, true, e.dungeon end
        return turn, e.turnin, turn, false, e.dungeon
    end
    if isDungeonQuest and not q.ready then return nil, nil, nil, true end
    if isDungeonQuest and q.ready and q.map then
        turn = q.place == "dungeon" and "inside" or "outside"
        return turn, nil, turn
    end
    return nil
end

---------------------------------------------------------------------------
-- Flight points not discovered yet, per zone. Game API only:
-- C_TaxiMap.GetTaxiNodesForMap(zone) -> nodes with isUndiscovered / atlas.
-- Only your faction's and neutral ones. Cached per zone; cleared when a
-- flight master is opened or a flight path is learned.
---------------------------------------------------------------------------
local taxiCache = {}

function ns:ClearTaxiCache() wipe(taxiCache) end

local function TaxiFactionOK(f)
    local E = Enum and Enum.FlightPathFaction
    if f == nil or not E then return true end
    if f == E.Neutral then return true end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    return mine ~= nil and f == E[mine]
end

local function TaxiUndiscovered(info)
    if info.isUndiscovered ~= nil then return info.isUndiscovered == true end
    local a = type(info.atlasName) == "string" and info.atlasName:lower() or ""
    return a:find("undiscovered", 1, true) ~= nil
end

-- List of { id, name, map, x, y } or nil.
function ns:UndiscoveredTaxi(zone)
    if not (zone and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return nil end
    local c = taxiCache[zone]
    if c ~= nil then return c or nil end
    local list = {}
    local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, zone)
    if ok and type(nodes) == "table" then
        for _, info in ipairs(nodes) do
            if type(info) == "table" and TaxiUndiscovered(info) and TaxiFactionOK(info.faction) then
                local x, y
                local pos = info.position
                if type(pos) == "table" then
                    if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
                end
                list[#list + 1] = { id = info.nodeID, name = info.name, map = zone, x = x, y = y }
            end
        end
        table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
    end
    taxiCache[zone] = #list > 0 and list or false
    return taxiCache[zone] or nil
end

do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "TAXIMAP_OPENED", "TAXI_NODE_STATUS_CHANGED", "PLAYER_ENTERING_WORLD" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local mine = { TAXIMAP_OPENED = true, TAXI_NODE_STATUS_CHANGED = true, PLAYER_ENTERING_WORLD = true }
    f:SetScript("OnEvent", function(_, event)
        if not mine[event] then return end
        wipe(taxiCache)
        if ns.Refresh then ns.Refresh() end
    end)
end
