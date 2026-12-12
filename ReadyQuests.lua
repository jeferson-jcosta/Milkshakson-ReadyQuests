-- ReadyQuests: lists quests in your log that are ready to turn in,
-- grouped by turn-in location ("On this map" first), with distance and
-- optional Shortest Path Forever / TomTom integration.

local ADDON, ns = ...
local L = ns.L
local PREFIX = "|cff33ff99[ReadyQuests]|r "

-- Messages also go to Milkshakson-Phone's "Milkshakson-Addons" chat when it is
-- installed (optional): Phone replaces the game's chat, so print() is not seen.
local function ToPhone(text)
    if ns.capturing or type(MilkshaksonPhone_AddonMessage) ~= "function" then return end
    pcall(MilkshaksonPhone_AddonMessage, "ReadyQuests", text)
end
local function Say(text)
    print(PREFIX .. text)
    ToPhone(text)
end
local function Out(text)
    print(text)
    ToPhone(text)
end
ns.Say = Say
local ROW_H, HEADER_H, OBJ_H, WIDTH = 18, 18, 14, 300
local TOP_BASE = 48 -- header + tab bar
local SEARCH_H = 20
local TOP = TOP_BASE -- + search box when shown (set in Refresh)
local OWNER = "ReadyQuests"

local db
local defaults = { shown = true, locked = false, lockSize = false, autoHide = true, point = nil, locale = nil,
    width = WIDTH, maxHeight = 400, fitHeight = true, showRewards = true, showPlace = true, showChain = true, showKind = true, showDistance = false, showTaxi = true, upgradeSource = "auto", goldMin = 0,
    tab = "ready", collapsed = {}, showObjectives = true, autoSwitch = true,
    hideQuestie = true, hideBlizzard = true, hideQuestMaster = true, hideEllesmere = true, partners = true, partnersWhisper = true, collapsedWindow = false, avoidFDJ = true, travelTimes = true, completist = true }
local MIN_W, MIN_H, MAX_W, MAX_H = 220, 70, 800, 1200

---------------------------------------------------------------------------
-- Map helpers
---------------------------------------------------------------------------
local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
local CONTINENT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2

-- Normalize a uiMapID to its zone-level map (micro/dungeon maps -> parent zone).
local zoneCache = {}
local function ZoneOf(mapID)
    if not mapID then return nil end
    if zoneCache[mapID] ~= nil then return zoneCache[mapID] or nil end
    local id, info = mapID, C_Map.GetMapInfo(mapID)
    while info and info.mapType and info.mapType > ZONE and info.parentMapID and info.parentMapID > 0 do
        id = info.parentMapID
        info = C_Map.GetMapInfo(id)
    end
    zoneCache[mapID] = id or false
    return id
end

local function MapName(mapID)
    local info = mapID and C_Map.GetMapInfo(mapID)
    return info and info.name
end

local function WorldPos(mapID, x, y)
    if not (mapID and x and y) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if ok and continent and pos then return continent, pos.x, pos.y end
end

-- The zone a POI really sits in. A zone map can also list a neighbouring
-- zone's POI (The Barrens lists Theramore's turn-ins, in Dustwallow Marsh), so
-- ask the continent map which zone is at that spot and move the POI there.
local function OwnerZone(mapID, x, y)
    local info = C_Map.GetMapInfo(mapID)
    if not (info and info.mapType == ZONE and C_Map.GetMapInfoAtPosition and C_Map.GetMapPosFromWorldPos) then
        return mapID, x, y
    end
    local cont = info.parentMapID
    local cinfo = cont and C_Map.GetMapInfo(cont)
    while cinfo and cinfo.mapType and cinfo.mapType > CONTINENT and cinfo.parentMapID and cinfo.parentMapID > 0 do
        cont = cinfo.parentMapID
        cinfo = C_Map.GetMapInfo(cont)
    end
    if not (cinfo and cinfo.mapType == CONTINENT) then return mapID, x, y end
    local ok, instance, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not (ok and instance and world) then return mapID, x, y end
    local ok2, _, cpos = pcall(C_Map.GetMapPosFromWorldPos, instance, world, cont)
    if not (ok2 and cpos) then return mapID, x, y end
    local ok3, at = pcall(C_Map.GetMapInfoAtPosition, cont, cpos.x, cpos.y)
    if not (ok3 and at and at.mapID) then return mapID, x, y end
    local owner = ZoneOf(at.mapID)
    local oinfo = owner and C_Map.GetMapInfo(owner)
    if not owner or owner == mapID or not (oinfo and oinfo.mapType == ZONE) then return mapID, x, y end
    local ok4, _, opos = pcall(C_Map.GetMapPosFromWorldPos, instance, world, owner)
    if not (ok4 and opos) then return mapID, x, y end
    local ox, oy = opos.x, opos.y
    if not (ox and oy and ox >= 0 and ox <= 1 and oy >= 0 and oy <= 1) then return mapID, x, y end
    return owner, ox, oy
end

local function PlayerPos()
    local map = C_Map.GetBestMapForUnit("player")
    if not map then return nil end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not (ok and pos) then return map end
    local x, y = pos:GetXY()
    return map, x, y
end

-- All zone and dungeon/cave maps of the world, collected once per loading screen.
local DUNGEON_T = Enum and Enum.UIMapType and Enum.UIMapType.Dungeon or 4
local allMaps
local function AllMaps()
    if allMaps then return allMaps end
    local map = C_Map.GetBestMapForUnit("player")
    local root, info = map, map and C_Map.GetMapInfo(map)
    while info and info.parentMapID and info.parentMapID > 0 do
        root = info.parentMapID
        info = C_Map.GetMapInfo(root)
    end
    -- Inside some instances the parent chain stops at the instance itself.
    if (not info or (info.mapType or 0) > CONTINENT) and C_Map.GetFallbackWorldMapID then
        root = C_Map.GetFallbackWorldMapID()
    end
    local list, seen = {}, {}
    local ok, children = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
    if ok and children then
        -- zones first, then dungeons / caves
        for pass = 1, 2 do
            for _, child in ipairs(children) do
                local want = (pass == 1 and child.mapType == ZONE) or (pass == 2 and child.mapType == DUNGEON_T)
                if want and not seen[child.mapID] then
                    seen[child.mapID] = true
                    list[#list + 1] = child.mapID
                end
            end
        end
    end
    if #list > 0 then allMaps = list end
    return list
end

---------------------------------------------------------------------------
-- Optional integrations
---------------------------------------------------------------------------
local function SPF()
    local api = ShortestPathForever and ShortestPathForever.API
    if type(api) == "table" and (api.version == 1 or api.version == 2) then return api end
end

-- Shortest Path travel times. One route search can take 10-350 ms (seen in
-- game 2026-11-28: 87% of ReadyQuests' time), so they never run inside a
-- refresh: TravelSeconds returns the last known time and queues the quest; a
-- worker runs one search every 0.4 s and refreshes once the queue is empty.
-- A quest is searched again only after you moved ETA_MOVE yards (or it moved),
-- and at most every ETA_MIN_AGE seconds.
local eta = { cache = {}, queue = {}, queued = {}, running = false, MOVE = 80, MIN_AGE = 20, GAP = 0.4 }
function eta.Run()
    local job = table.remove(eta.queue, 1)
    if not job then
        eta.running = false
        if ns.RequestRefresh then ns.RequestRefresh(false) end
        return
    end
    eta.queued[job.id] = nil
    local api = SPF()
    if api and api.Estimate then
        local t0 = debugprofilestop and debugprofilestop()
        local ok, sec = pcall(api.Estimate, job.pmap, job.px, job.py, job.qmap, job.qx, job.qy)
        if t0 and ns.perf then
            local ms, P = debugprofilestop() - t0, ns.perf.spf
            P.n, P.ms = P.n + 1, P.ms + ms
            if ms > P.max then P.max = ms end
        end
        eta.cache[job.id] = { t = GetTime(), s = ok and type(sec) == "number" and sec or nil,
            qkey = job.qkey, pc = job.pc, pwx = job.pwx, pwy = job.pwy }
    end
    C_Timer.After(eta.GAP, eta.Run)
end

local function TravelSeconds(q, pmap, px, py)
    if db and db.travelTimes == false then return nil end
    local api = SPF()
    if not (api and api.Estimate and q.map and pmap and px) then return nil end
    local id = q.id
    local c = eta.cache[id]
    local qkey = ("%s:%.3f:%.3f"):format(tostring(q.map), q.x or -1, q.y or -1)
    if c and c.qkey ~= qkey then c = nil end -- the quest's spot changed (e.g. now ready)
    local pc, pwx, pwy = WorldPos(pmap, px, py)
    local fresh = c and (GetTime() - c.t < eta.MIN_AGE or (pc and c.pc == pc and c.pwx
        and math.sqrt((pwx - c.pwx) ^ 2 + (pwy - c.pwy) ^ 2) < eta.MOVE))
    if not fresh and not eta.queued[id] then
        eta.queued[id] = true
        eta.queue[#eta.queue + 1] = { id = id, pmap = pmap, px = px, py = py, qmap = q.map, qx = q.x, qy = q.y,
            qkey = qkey, pc = pc, pwx = pwx, pwy = pwy }
        if not eta.running then
            eta.running = true
            C_Timer.After(eta.GAP, eta.Run)
        end
    end
    return c and c.s or nil
end

local function FormatTime(s)
    if not s then return nil end
    s = math.floor(s + 0.5)
    if s >= 60 then return ("%dm%02ds"):format(math.floor(s / 60), s % 60) end
    return ("%ds"):format(s)
end

local function FormatDist(d)
    if not d then return "" end
    if d >= 1000 then return ("%.1fk yd"):format(d / 1000) end
    return ("%d yd"):format(math.floor(d + 0.5))
end

---------------------------------------------------------------------------
-- Collect ready quests + turn-in locations
---------------------------------------------------------------------------
local poiCache, poiDirty = {}, true
-- Quests no full scan could place (questID -> ready state at that scan): not
-- searched in every map again until the quest set, the zone or its state changes.
local poiMissing, poiWantFull = {}, true
local poiFullAt = -math.huge
local POI_FULL_GAP = 10 -- seconds between two scans of every map

-- Performance counters (/rq debug perf).
local clock = debugprofilestop or function() return GetTime() * 1000 end
local perf = { since = GetTime(), events = {}, refresh = { n = 0, ms = 0, max = 0 },
    quick = { n = 0, ms = 0, max = 0, maps = 0 }, full = { n = 0, ms = 0, max = 0, maps = 0 }, spf = { n = 0, ms = 0, max = 0 }, skipped = 0 }
ns.perf = perf
local function Measure(t, ms, maps)
    t.n, t.ms = t.n + 1, t.ms + ms
    if ms > t.max then t.max = ms end
    if maps then t.maps = t.maps + maps end
end
local function ResetPerf()
    perf.since, perf.skipped = GetTime(), 0
    wipe(perf.events)
    if ns.rewardPerf then local R = ns.rewardPerf; R.n, R.ms, R.max, R.loading = 0, 0, 0, 0 end
    for _, k in ipairs({ "refresh", "quick", "full", "spf" }) do
        local t = perf[k]
        t.n, t.ms, t.max = 0, 0, 0
        if t.maps then t.maps = 0 end
    end
end

local function IsReady(id)
    local ready = C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(id)
    if ready == nil then ready = C_QuestLog.IsComplete(id) end
    return ready and not (C_QuestLog.IsFailed and C_QuestLog.IsFailed(id))
end

-- questID -> { map, x, y } of the quest's POI (turn-in for ready quests,
-- objective area otherwise). Quick scan (every quest log change): the
-- player's map, its zone and the maps the known POIs were listed on. Only
-- quests still unplaced after that make it look at every zone and then the
-- dungeon/cave maps, at most once every POI_FULL_GAP seconds, and a quest
-- that is on no map is not searched again until something changes.
local RequestRefresh
local fullPending = false
local function RebuildPOIs()
    local t0 = clock()
    local wanted, unplaced = {}, 0
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID and info.questID > 0 then
            wanted[info.questID] = IsReady(info.questID) and true or false
        end
    end
    for id in pairs(poiCache) do if wanted[id] == nil then poiCache[id] = nil end end
    for id in pairs(poiMissing) do if wanted[id] == nil then poiMissing[id] = nil end end

    local pmap = C_Map.GetBestMapForUnit("player")
    local maps, seen = {}, {}
    local function add(m) if m and not seen[m] then seen[m] = true; maps[#maps + 1] = m end end
    add(pmap)
    add(ZoneOf(pmap))
    for _, p in pairs(poiCache) do add(p.listedOn) end
    for id in pairs(wanted) do add(ns.QuestMap(id)) end -- each quest's own map (the game's)

    local found = {}
    local function scan(m)
        local ok, list = pcall(C_QuestLog.GetQuestsOnMap, m)
        if not (ok and list) then return end
        for _, poi in ipairs(list) do
            local id = poi.questID
            if id and wanted[id] ~= nil and not found[id] and poi.x and poi.y then
                local p = poiCache[id]
                if not (p and p.listedOn == m and p.rx == poi.x and p.ry == poi.y and p.ready == wanted[id]) then
                    local om, ox, oy = OwnerZone(m, poi.x, poi.y)
                    p = { map = om, x = ox, y = oy, listedOn = m, rx = poi.x, ry = poi.y, ready = wanted[id] }
                    poiCache[id] = p
                end
                found[id] = true
                poiMissing[id] = nil
            end
        end
    end
    for _, m in ipairs(maps) do scan(m) end
    -- A known POI whose map was scanned but no longer lists it has moved.
    for id, p in pairs(poiCache) do
        if not found[id] and (seen[p.listedOn] or p.ready ~= wanted[id]) then poiCache[id] = nil end
    end
    local need = {}
    for id, ready in pairs(wanted) do
        if not found[id] and not poiCache[id] then
            if poiWantFull or poiMissing[id] == nil or poiMissing[id] ~= ready then
                need[id] = true
                unplaced = unplaced + 1
            end
        end
    end
    Measure(perf.quick, clock() - t0, #maps)

    if unplaced > 0 then
        local wait = poiFullAt + POI_FULL_GAP - GetTime()
        if wait > 0 then
            if not fullPending then
                fullPending = true
                C_Timer.After(wait + 0.1, function() if RequestRefresh then RequestRefresh(true) end fullPending = false end)
            end
        else
            local t1, n = clock(), 0
            poiFullAt = GetTime()
            for _, m in ipairs(AllMaps()) do
                if unplaced <= 0 then break end
                if not seen[m] then
                    seen[m] = true
                    n = n + 1
                    local before = {}
                    for id in pairs(need) do before[id] = true end
                    scan(m)
                    for id in pairs(before) do
                        if found[id] then need[id] = nil; unplaced = unplaced - 1 end
                    end
                end
            end
            for id in pairs(need) do poiMissing[id] = wanted[id] end
            poiWantFull = false
            Measure(perf.full, clock() - t1, n)
        end
    end
    poiDirty = false
end

-- The game's own map for a quest, ignoring the route: GetQuestUiMapID(questID,
-- true) (Forever takes ignoreWaypoints; Shortest Path Forever relies on it). The
-- map the game opens for the quest: where its objectives are, or where you turn
-- it in once complete. nil: the game gives none.
function ns.QuestMap(id)
    local f = rawget(_G, "GetQuestUiMapID")
    if type(f) ~= "function" then return nil end
    local ok, m = pcall(f, id, true)
    if not ok or (issecretvalue and issecretvalue(m)) or type(m) ~= "number" or m <= 0 then return nil end
    return m
end

-- Where the quest is: only its own POI on the map. C_QuestLog.GetNextWaypoint
-- is NOT the quest's place: it is the next step of the route. The pin gives the
-- spot only; the zone comes from ns.QuestMap (the Uldaman pins sit on Loch
-- Modan's map, under the border, while the game's map for them is Badlands).
local function QuestLocation(id)
    local p = poiCache[id]
    if p then return p.map, p.x, p.y end
end

-- The quest's usable item (the one the game's tracker shows a button for).
local function QuestUseItem(id, ready)
    if not GetQuestLogSpecialItemInfo then return nil end
    local idx = (C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(id))
        or (GetQuestLogIndexByID and GetQuestLogIndexByID(id))
    if not idx or idx <= 0 then return nil end
    local ok, link, icon, charges, showWhenComplete = pcall(GetQuestLogSpecialItemInfo, idx)
    if not (ok and link) then return nil end
    if ready and not showWhenComplete then return nil end
    local itemID = tonumber(tostring(link):match("item:(%d+)"))
    return { link = link, icon = icon, charges = charges, itemID = itemID, logIndex = idx }
end

local function Objectives(id)
    local ok, list = pcall(C_QuestLog.GetQuestObjectives, id)
    if not (ok and type(list) == "table") then return nil end
    local out = {}
    for _, o in ipairs(list) do
        local text = o.text
        if (not text or text == "") and o.type == "progressbar" and GetQuestProgressBarPercent then
            local pct = GetQuestProgressBarPercent(id)
            text = pct and ("%d%%"):format(pct) or nil
        end
        if text and text ~= "" then
            out[#out + 1] = { text = text, finished = o.finished and true or false }
        end
    end
    return out
end

ns.TABS = { "ready", "progress", "zone", "all", "class", "prof" }

-- Inside a dungeon the game gives no player position, so distances are
-- unknown there. Quests that belong to the instance you are in count as
-- "here" (distance 0) instead of dropping to the end of the list.
local function EJInstance(mapID)
    if not (mapID and EJ_GetInstanceForMap) then return nil end
    local ok, id = pcall(EJ_GetInstanceForMap, mapID)
    return ok and type(id) == "number" and id > 0 and id or nil
end

local function CurrentInstance(pmap)
    if not IsInInstance then return nil end
    local inInstance, kind = IsInInstance()
    if not inInstance or kind == "pvp" or kind == "arena" then return nil end
    local name = GetInstanceInfo and GetInstanceInfo()
    return { name = name, ej = EJInstance(pmap), map = pmap }
end

local function InCurrentInstance(inst, q, zname)
    if not inst then return false end
    -- Ready and turned in outside the dungeon (Forever Dungeon Journal): not here,
    -- even if the quest log files it under the dungeon's name.
    if q.ready and q.turnSide == "outside" then return false end
    if q.map and q.map == inst.map then return true end
    if q.qmap and q.qmap == inst.map then return true end
    if inst.ej and q.map and EJInstance(q.map) == inst.ej then return true end
    if inst.ej and q.qmap and EJInstance(q.qmap) == inst.ej then return true end
    local n = inst.name
    if not (n ~= nil and (q.placeName == n or q.header == n or zname == n)) then return false end
    -- Filed under the dungeon's name, but the game's map for it is elsewhere and it
    -- is not a dungeon quest: not here (Replacement Phial under "Uldaman", its map
    -- Arathi Highlands). Dungeon quests (game tag / Dungeon Journal) stay.
    if q.qmap and not (q.qtype == "dungeon" or q.qtype == "raid" or q.objInside or q.side) then return false end
    return true
end

-- Every quest in the log, with location, distance and extras.
local lastOutside -- last known position outside an instance: { map, x, y }

-- Class / profession quests: the game files them in the quest log under your
-- class name (e.g. "Mage") or a profession name (e.g. "Alchemy").
local function KindNames()
    local t = {}
    local cname, cfile
    if UnitClass then cname, cfile = UnitClass("player") end
    if cname then t[cname] = { kind = "class", name = cname, file = cfile } end
    if GetProfessions and GetProfessionInfo then
        -- empty slots come as nil (no 2nd profession...): ipairs would stop there and miss fishing / cooking
        local list = { GetProfessions() }
        for k = 1, 6 do
            local idx = list[k]
            if idx then
                local ok, name, icon = pcall(GetProfessionInfo, idx)
                if ok and name then t[name] = { kind = "profession", name = name, icon = icon } end
            end
        end
    end
    return t
end

local function CollectQuests()
    if poiDirty then RebuildPOIs() end

    local pmap, px, py = PlayerPos()
    local pzone = ZoneOf(pmap)
    local pzoneName = MapName(pzone)
    local inst = CurrentInstance(pmap)
    ns.currentInstanceName = inst and inst.name or nil
    -- Inside a dungeon there is no player position: measure from where you
    -- were before going in (the entrance), so the order does not change.
    if px and not inst then
        lastOutside = { pmap, px, py }
    elseif inst and not WorldPos(pmap, px, py) and lastOutside then
        pmap, px, py = lastOutside[1], lastOutside[2], lastOutside[3]
    end
    local pc, pwx, pwy = WorldPos(pmap, px, py)

    local list, header = {}, nil
    local kinds = KindNames()
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then
                header = info.title
            elseif not info.isHidden and info.questID and info.questID > 0 then
                local id = info.questID
                local q = { id = id, title = info.title, level = info.level, header = header }
                q.ready = IsReady(id) and true or false
                q.failed = C_QuestLog.IsFailed and C_QuestLog.IsFailed(id) or false
                q.map, q.x, q.y = QuestLocation(id)
                -- Zone: the game's map for the quest first (never the route), then its POI's.
                q.qmap = ns.QuestMap(id)
                q.zone = ZoneOf(q.qmap) or ZoneOf(q.map)

                -- Distance: world coordinates to the POI, else the client's own estimate.
                local qc, qwx, qwy = WorldPos(q.map, q.x, q.y)
                if pc and qc and pc == qc then
                    q.dist = math.sqrt((qwx - pwx) ^ 2 + (qwy - pwy) ^ 2)
                elseif C_QuestLog.GetDistanceSqToQuest then
                    local d = C_QuestLog.GetDistanceSqToQuest(id)
                    if d and d > 0 then q.dist = math.sqrt(d) end
                end
                q.wc, q.wx, q.wy = qc, qwx, qwy

                local zname = MapName(q.zone)
                -- "This zone" only when the game places the quest here (its map or its pin);
                -- the log header is only the quest's category (Pearl Diving: header Badlands,
                -- map Stranglethorn), so it never makes a quest "here".
                q.here = (pzone and q.zone == pzone) or false
                q.group = q.here and "\0here" or (zname or header or L.UNKNOWN_ZONE)
                -- In progress without a pin: the game has no spot for the objectives, and its
                -- map for the quest (and its log header) can be the giver's / turn-in's
                -- (debug where 2026-12-11: Gosmologia, header + map Ironforge, no POI, oozes
                -- elsewhere) -> "Unknown location", no distance (it would be to that map).
                q.noSpot = (not q.ready and not q.map and q.qmap) and true or false
                if q.noSpot then
                    q.here, q.group, q.dist = false, L.UNKNOWN_ZONE, nil
                end
                q.eta = TravelSeconds(q, pmap, px, py)
                q.rewards = ns:GetRewards(id)
                q.place, q.placeName = ns:GetPlace(q.map, q.x, q.y)
                q.chain = ns:GetChain(id, q.map or pmap)
                q.qtype, q.qtypeName = ns:GetQuestType(id)
                q.kind = header and kinds[header] or nil
                q.side, q.sideText, q.turnSide, q.objInside, q.dungeon = ns:GetTurnInSide(q)
                -- In progress: where to do it. The dungeon it is for (Dungeon Journal), else
                -- the log header of a quest the game tags as a dungeon quest (Maraudon...).
                if not q.ready then
                    q.doIn = ns.DungeonName(q.dungeon) or ((q.qtype == "dungeon" or q.qtype == "raid") and not q.kind and header) or nil
                    -- inside / outside the instance: only from Forever Dungeon Journal (the game does not say)
                    if q.doIn then q.objPlace, q.objLines, q.fdj = ns:ObjectivePlace(id) end
                end
                -- Ready, turned in outside the dungeon (Forever Dungeon Journal), but the
                -- game points at the dungeon or gives no spot (Mythology of the Titans:
                -- book from Scarlet Monastery, turn-in in Ironforge): group it by the
                -- turn-in place, without a distance to the wrong spot.
                if q.ready and q.turnSide == "outside" and (q.place == "dungeon" or not q.map or (inst and q.here)) then
                    local where = q.sideText and q.sideText:match(",%s*([^,]+)$")
                    where = where and ns.JournalText(strtrim(where)) or nil -- (the Journal is English; the game's zone name is not)
                    if where == "" then where = nil end
                    q.dist, q.eta, q.turnInElsewhere = nil, nil, true
                    q.here = (where ~= nil and where == pzoneName) or false
                    q.group = q.here and "\0here" or where or zname or header or L.UNKNOWN_ZONE
                end
                -- Dungeon/raid quest still in progress (quest tag from the game):
                -- its objectives are in the dungeon, which is the quest log
                -- header the game files it under (Uldaman, Scarlet Monastery).
                if not q.ready and (q.qtype == "dungeon" or q.qtype == "raid") and header and not q.here then
                    q.group = header
                end
                if InCurrentInstance(inst, q, zname) then
                    q.dist, q.here, q.group, q.inInstance = 0, true, "\0here", true
                elseif inst and q.here then
                    -- inside a dungeon, only its own quests are "here"
                    q.here = false
                    q.group = (not q.ready and (q.qtype == "dungeon" or q.qtype == "raid") and header) or zname or header or L.UNKNOWN_ZONE
                end
                if not q.ready then q.objectives = Objectives(id) end
                q.useItem = QuestUseItem(id, q.ready)
                list[#list + 1] = q
            end
        end
    end
    return list, pmap, px, py, pzone
end

local function byDist(a, b)
    if a.eta and b.eta and a.eta ~= b.eta then return a.eta < b.eta end
    if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
    local ra, rb = a.eta or a.dist, b.eta or b.dist
    if (ra ~= nil) ~= (rb ~= nil) then return ra ~= nil end
    return a.title < b.title
end

-- Search: words typed in the search box, all must appear in the quest's
-- title, objectives or zone/header (case-insensitive).
local searchText = ""
local function Matches(q)
    if searchText == "" then return true end
    local hay = { q.title or "", q.header or "", type(q.group) == "string" and q.group or "" }
    for _, o in ipairs(q.objectives or {}) do hay[#hay + 1] = o.text or "" end
    hay = table.concat(hay, "\n"):lower()
    for word in searchText:gmatch("%S+") do
        if not hay:find(word, 1, true) then return false end
    end
    return true
end

local function InTab(q, tab)
    if not Matches(q) then return false end
    if tab == "ready" then return q.ready end
    if tab == "progress" then return not q.ready end
    if tab == "zone" then return q.here end
    -- class / profession quests: filed by the game under your class or a profession name
    if tab == "class" then return q.kind ~= nil and q.kind.kind == "class" end
    if tab == "prof" then return q.kind ~= nil and q.kind.kind == "profession" end
    return true
end

-- Groups the quests of one tab. Returns groups, count, pmap, px, py, counts (per tab).
local function GetQuests(tab)
    local list, pmap, px, py, pzone = CollectQuests()
    local counts = { ready = 0, progress = 0, zone = 0, all = 0, class = 0, prof = 0, raw = #list }
    for _, q in ipairs(list) do
        for _, t in ipairs(ns.TABS) do
            if InTab(q, t) then counts[t] = counts[t] + 1 end
        end
    end

    local groups, byName, n = {}, {}, 0
    for _, q in ipairs(list) do
        if InTab(q, tab) then
            n = n + 1
            local key, title, here
            if tab == "prof" then
                key, title, here = q.kind.name, q.kind.name, false
            elseif tab == "zone" or tab == "class" then
                key = q.ready and "\1ready" or "\2progress"
                title = q.ready and L.GROUP_READY or L.GROUP_PROGRESS
                here = q.ready
            else
                key, here = q.group, q.here
                title = q.here and L.ON_THIS_MAP:format(ns.currentInstanceName or MapName(pzone) or "?") or q.group
            end
            local g = byName[key]
            if not g then
                g = { key = key, here = here, title = title, quests = {} }
                -- Zone map of the group, for the undiscovered flight point icon.
                if tab ~= "zone" and tab ~= "class" and tab ~= "prof" then
                    if q.here then
                        g.zone = (not ns.currentInstanceName) and pzone or nil
                    elseif q.zone and MapName(q.zone) == key then
                        g.zone = q.zone
                    end
                end
                byName[key] = g
                groups[#groups + 1] = g
            end
            g.quests[#g.quests + 1] = q
            if q.eta and (not g.bestEta or q.eta < g.bestEta) then g.bestEta = q.eta end
            if q.dist and (not g.bestDist or q.dist < g.bestDist) then g.bestDist = q.dist end
        end
    end

    for _, g in ipairs(groups) do table.sort(g.quests, byDist) end
    if tab == "zone" or tab == "class" or tab == "prof" then
        table.sort(groups, function(a, b) return a.key < b.key end)
        -- (groups here are Ready / In progress: the zone's Quest Completist badge goes on the first one)
        if tab == "zone" and groups[1] and not ns.currentInstanceName then groups[1].qcZone = pzone end
    else
        -- Nearest first: travel time (Shortest Path) when both groups have it,
        -- else straight-line distance; the current map only wins ties/unknowns.
        table.sort(groups, function(a, b)
            if a.bestEta and b.bestEta and a.bestEta ~= b.bestEta then return a.bestEta < b.bestEta end
            if a.bestDist and b.bestDist and a.bestDist ~= b.bestDist then return a.bestDist < b.bestDist end
            if a.here ~= b.here then return a.here end
            local ra, rb = a.bestEta or a.bestDist, b.bestEta or b.bestDist
            if (ra ~= nil) ~= (rb ~= nil) then return ra ~= nil end
            return a.title < b.title
        end)
    end
    return groups, n, pmap, px, py, counts, list
end

local function GetReadyQuests() return GetQuests("ready") end

---------------------------------------------------------------------------
-- Navigation
---------------------------------------------------------------------------
local function OpenOnMap(q)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        C_SuperTrack.SetSuperTrackedQuestID(q.id)
    end
    if QuestMapFrame_OpenToQuestDetails and not InCombatLockdown() then
        QuestMapFrame_OpenToQuestDetails(q.id)
    end
end

local function NavigateTo(q)
    if not q.map then
        Say((q.ready and L.NO_COORDS or L.NO_COORDS_OBJ))
        OpenOnMap(q)
        return
    end
    local title = q.ready and L.STOP_ONE:format(q.title) or L.STOP_OBJ:format(q.title)
    local api = SPF()
    if api and api.NavigateRoute then
        local ok, started = pcall(api.NavigateRoute, OWNER, { {
            map = q.map, x = q.x, y = q.y, title = title,
            kind = q.ready and "turnin" or "objective",
            handins = q.ready and { q.id } or nil,
        } })
        if ok and started then return end
        Say(L.ROUTE_FAILED)
    elseif TomTom and TomTom.AddWaypoint then
        TomTom:AddWaypoint(q.map, q.x, q.y, { title = q.title, questID = q.id, from = OWNER, crazy = true })
        return
    end
    -- Blizzard fallback: super-track the quest (arrow points to its POI).
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then
        C_SuperTrack.SetSuperTrackedQuestID(q.id)
    end
end

local function IsWatched(id)
    if C_QuestLog.GetQuestWatchType then return C_QuestLog.GetQuestWatchType(id) ~= nil end
    if IsQuestWatched and GetQuestLogIndexByID then
        local i = GetQuestLogIndexByID(id)
        return i and i > 0 and IsQuestWatched(i) or false
    end
    return false
end

local function SetWatched(id, on)
    if on then
        if C_QuestLog.AddQuestWatch then pcall(C_QuestLog.AddQuestWatch, id) end
    else
        if C_QuestLog.RemoveQuestWatch then pcall(C_QuestLog.RemoveQuestWatch, id) end
    end
end

-- Sharing: the game decides if a quest can be shared (IsPushableQuest).
local function CanShare(q)
    if not QuestLogPushQuest then return false, L.SHARE_NO_API end
    if not (IsInGroup and IsInGroup()) then return false, L.SHARE_NO_GROUP end
    if C_QuestLog.IsPushableQuest then
        local ok, yes = pcall(C_QuestLog.IsPushableQuest, q.id)
        if ok and not yes then return false, L.SHARE_NOT_SHAREABLE end
    end
    return true
end

local function ShareQuest(q)
    if C_QuestLog.SetSelectedQuest then
        C_QuestLog.SetSelectedQuest(q.id)
    elseif SelectQuestLogEntry and GetQuestLogIndexByID then
        SelectQuestLogEntry(GetQuestLogIndexByID(q.id))
    end
    local ok = pcall(QuestLogPushQuest)
    if ok then Say(L.SHARE_SENT:format(q.title or "?")) end
end

local function AbandonQuest(q)
    if not (C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and StaticPopup_Show) then
        OpenOnMap(q)
        return
    end
    C_QuestLog.SetSelectedQuest(q.id)
    C_QuestLog.SetAbandonQuest()
    StaticPopup_Show("ABANDON_QUEST", q.title)
end

-- Ask for help: post the quest (link + what is still missing) in party/raid
-- or in a chat channel you have joined. Sent from the menu click, which is a
-- hardware event, as the game requires for public channels.
local HELP_COOLDOWN = 30
local lastHelp = {}

local function HelpMessage(q)
    local link = GetQuestLink and GetQuestLink(q.id) or ("[" .. (q.title or "?") .. "]")
    local missing = {}
    for _, o in ipairs(Objectives(q.id) or {}) do
        if not o.finished then missing[#missing + 1] = o.text end
    end
    local msg = L.HELP_MSG:format(link)
    if #missing > 0 then
        msg = msg .. " - " .. table.concat(missing, ", ")
    end
    if #msg > 255 then msg = msg:sub(1, 252) .. "..." end
    return msg
end

local function JoinedChannels()
    local out = {}
    if not GetChannelList then return out end
    local list = { GetChannelList() }
    -- id, name, disabled triples (older clients: id, name pairs)
    local stride = (type(list[3]) == "boolean") and 3 or 2
    for i = 1, #list, stride do
        local id, name, disabled = list[i], list[i + 1], stride == 3 and list[i + 2]
        if type(id) == "number" and type(name) == "string" and not disabled
            and name:lower() ~= (ns.PARTNER_CHANNEL or ""):lower() then
            out[#out + 1] = { id = id, name = name }
        end
    end
    return out
end

-- LFM: you are in a group and want more players for this quest.
local function GroupSize()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local max = (IsInRaid and IsInRaid()) and 40 or 5
    return math.max(n, 1), max
end

local function LFMMessage(q)
    local link = GetQuestLink and GetQuestLink(q.id) or ("[" .. (q.title or "?") .. "]")
    local n, max = GroupSize()
    local msg = L.LFM_MSG:format(link, n, max)
    if #msg > 255 then msg = msg:sub(1, 252) .. "..." end
    return msg
end

local function AskForHelp(q, chatType, channel, lfm)
    local key = (lfm and "lfm:" or "") .. chatType .. (channel or "")
    local now = GetTime()
    if lastHelp[key] and now - lastHelp[key] < HELP_COOLDOWN then
        Say(L.HELP_WAIT:format(math.ceil(HELP_COOLDOWN - (now - lastHelp[key]))))
        return
    end
    lastHelp[key] = now
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(lfm and LFMMessage(q) or HelpMessage(q), chatType, nil, channel)
end

local function HelpMenu(root, q)
    local sub = root:CreateButton(L.MENU_HELP)
    if IsInGroup and IsInGroup() then
        local kind = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
        sub:CreateButton(kind == "RAID" and L.MENU_HELP_RAID or L.MENU_HELP_PARTY,
            function() AskForHelp(q, kind) end)
    end
    for _, c in ipairs(JoinedChannels()) do
        sub:CreateButton(("%d. %s"):format(c.id, c.name), function() AskForHelp(q, "CHANNEL", c.id) end)
    end
    sub:CreateButton(L.MENU_HELP_SAY, function() AskForHelp(q, "SAY") end)

    -- In a group that still has room: look for more players
    if IsInGroup and IsInGroup() then
        local n, max = GroupSize()
        if n < max then
            local lfm = root:CreateButton(L.MENU_LFM:format(n, max))
            for _, c in ipairs(JoinedChannels()) do
                lfm:CreateButton(("%d. %s"):format(c.id, c.name), function() AskForHelp(q, "CHANNEL", c.id, true) end)
            end
            lfm:CreateButton(L.MENU_HELP_SAY, function() AskForHelp(q, "SAY", nil, true) end)
        end
    end
end

local function QuestMenu(owner, q)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        OpenOnMap(q)
        return
    end
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(q.title)
        root:CreateButton(L.MENU_ROUTE, function() NavigateTo(q) end)
        root:CreateButton(L.MENU_MAP, function() OpenOnMap(q) end)
        if IsWatched(q.id) then
            root:CreateButton(L.MENU_UNTRACK, function() SetWatched(q.id, false) end)
        else
            root:CreateButton(L.MENU_TRACK, function() SetWatched(q.id, true) end)
        end
        -- Always listed; greyed out (with the reason) when it cannot be shared now.
        local canShare, why = CanShare(q)
        local share = root:CreateButton(canShare and L.MENU_SHARE or ("|cff808080" .. L.MENU_SHARE .. " (" .. why .. ")|r"),
            function() if canShare then ShareQuest(q) end end)
        if not canShare and share and share.SetEnabled then pcall(share.SetEnabled, share, false) end
        if not q.ready then HelpMenu(root, q) end
        local canAbandon = not C_QuestLog.CanAbandonQuest or C_QuestLog.CanAbandonQuest(q.id)
        if canAbandon then
            root:CreateButton("|cffff4040" .. L.MENU_ABANDON .. "|r", function() AbandonQuest(q) end)
        end
    end)
end

-- One journey through every known turn-in, nearest-neighbour order,
-- quests turned in at the same spot merged into one stop.
local function RouteAll(onlyHere)
    local api = SPF()
    if not (api and api.NavigateRoute) then
        Say(L.NEED_SPF)
        return
    end
    local groups, _, pmap, px, py = GetReadyQuests()
    local pc, cx, cy = WorldPos(pmap, px, py)

    local stops = {}
    for _, g in ipairs(groups) do
        if not onlyHere or g.here then
            for _, q in ipairs(g.quests) do
                if q.map and q.wc then
                    local merged
                    for _, s in ipairs(stops) do
                        if s.wc == q.wc and (s.wx - q.wx) ^ 2 + (s.wy - q.wy) ^ 2 < 15 * 15 then
                            merged = s
                        end
                    end
                    if merged then
                        merged.handins[#merged.handins + 1] = q.id
                        merged.names[#merged.names + 1] = q.title
                    else
                        stops[#stops + 1] = { map = q.map, x = q.x, y = q.y, wc = q.wc, wx = q.wx, wy = q.wy,
                            handins = { q.id }, names = { q.title } }
                    end
                end
            end
        end
    end
    if #stops == 0 then
        Say(L.ROUTE_NONE)
        return
    end

    -- Nearest neighbour; stops on another continent go last, in group order.
    local ordered, left = {}, stops
    while #left > 0 and #ordered < 64 do
        local bi, bd
        for i, s in ipairs(left) do
            local d = (pc and s.wc == pc) and ((s.wx - cx) ^ 2 + (s.wy - cy) ^ 2) or math.huge
            if not bd or d < bd then bi, bd = i, d end
        end
        local s = table.remove(left, bi)
        ordered[#ordered + 1] = s
        if s.wc ~= pc then pc = s.wc end
        cx, cy = s.wx, s.wy
    end

    local route = {}
    for _, s in ipairs(ordered) do
        route[#route + 1] = {
            map = s.map, x = s.x, y = s.y, kind = "turnin", handins = s.handins,
            title = #s.names == 1 and L.STOP_ONE:format(s.names[1]) or L.STOP_MANY:format(#s.names),
            tooltip = table.concat(s.names, "\n"),
        }
    end
    local ok, started = pcall(api.NavigateRoute, OWNER, route)
    if ok and started then
        Say(L.ROUTE_STARTED:format(#route))
    else
        Say(L.ROUTE_FAILED)
    end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local frame = CreateFrame("Frame", "ReadyQuestsFrame", UIParent, "BackdropTemplate")
frame:SetSize(WIDTH, 40)
frame:SetPoint("RIGHT", UIParent, "RIGHT", -260, 120)
frame:SetClampedToScreen(true)
frame:SetMovable(true)
if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(frame) end
frame:EnableMouse(true)
frame:RegisterForDrag("LeftButton")
frame:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
frame:SetBackdropColor(0, 0, 0, 0.75)
frame:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)
if ns.Theme then ns.Theme:Skin(frame, "window", 0, 0.75) end   -- keeps its transparency, no crest
frame:Hide()

frame:SetScript("OnDragStart", function(self)
    if not db.locked and not (ns.UseButtonsLocked and ns.UseButtonsLocked()) then self:StartMoving() end
end)
local dock = { active = false, userMoved = false }

local function HomePoint()
    frame:ClearAllPoints()
    if db and db.point then
        frame:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
    else
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -260, 120)
    end
end

-- Keep the window pinned by its top-left corner, so a height change (resize,
-- list growing or shrinking) never moves the top of the window.
local function PinTopLeft()
    local s = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not (left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    if db then db.point = { "TOPLEFT", "BOTTOMLEFT", left, top } end
end
ns.PinTopLeft = PinTopLeft

frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    PinTopLeft()
    if ns.SyncUseButtons then ns.SyncUseButtons() end
    if dock.active then dock.active, dock.userMoved = false, true end
end)

-- ForeverDungeonJournal's run tracker (bosses, timer) opens in the same corner.
-- While it is shown and covers this window, sit right below it; go back home
-- when it closes. Dragging this window turns it off until the tracker closes.
local function Rect(f)
    local l, b, w, h = f:GetRect()
    if not l then return nil end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, b * k, (l + w) * k, (b + h) * k
end

local function Overlaps(a, b)
    local al, ab, ar, at = Rect(a)
    local bl, bb, br, bt = Rect(b)
    if not (al and bl) then return false end
    return al < br and ar > bl and ab < bt and at > bb
end

local fdjHooked = false
local function UpdateDock()
    if not db then return end
    local fdj = _G.ForeverDungeonJournalRunTracker
    if fdj and not fdjHooked then
        fdjHooked = true
        fdj:HookScript("OnShow", function() C_Timer.After(0, UpdateDock) end)
        fdj:HookScript("OnHide", function() C_Timer.After(0, UpdateDock) end)
        fdj:HookScript("OnSizeChanged", function() C_Timer.After(0, UpdateDock) end)
    end
    local open = db.avoidFDJ and fdj and fdj:IsShown() and frame:IsShown()
    if not open then
        dock.userMoved = false
        if dock.active then
            dock.active = false
            HomePoint()
        end
        return
    end
    if dock.userMoved then return end
    if not dock.active then
        HomePoint()
        if not Overlaps(frame, fdj) then return end
        dock.active = true
    end
    local l, b, r = Rect(fdj)
    if not l then return end
    local myR = select(3, Rect(frame)) or r
    frame:ClearAllPoints()
    frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", myR, b - 4)
end
ns.UpdateDock = function() UpdateDock() end

-- Title line: every item of it (collapse, title, search, gear, close) is centered
-- on the same line, TITLE_Y below the top edge.
local TITLE_Y = -13
local header = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
if ns.Theme then ns.Theme:Skin(header, "title") end
header:SetPoint("LEFT", frame, "TOPLEFT", 24, TITLE_Y)

-- Collapse / expand button (like Questie's tracker): keeps only the title bar.
local Refresh
local collapseBtn = CreateFrame("Button", nil, frame)
collapseBtn:SetSize(14, 14)
collapseBtn:SetPoint("CENTER", frame, "TOPLEFT", 14, TITLE_Y)
local function UpdateCollapseButton()
    local tex = db and db.collapsedWindow and "Interface\\Buttons\\UI-PlusButton-" or "Interface\\Buttons\\UI-MinusButton-"
    collapseBtn:SetNormalTexture(tex .. "Up")
    collapseBtn:SetPushedTexture(tex .. "Down")
    collapseBtn:SetHighlightTexture("Interface\\Buttons\\UI-PlusButton-Hilight", "ADD")
end
local function ToggleCollapsed()
    db.collapsedWindow = not db.collapsedWindow
    Refresh()
end
ns.ToggleCollapsed = function() ToggleCollapsed() end
collapseBtn:SetScript("OnClick", ToggleCollapsed)
collapseBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(db.collapsedWindow and L.EXPAND or L.COLLAPSE)
    GameTooltip:Show()
end)
collapseBtn:SetScript("OnLeave", GameTooltip_Hide)

local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
close:SetSize(20, 20)
-- (the close button's art sits a little high in its frame: 1 px lower)
close:SetPoint("CENTER", frame, "TOPRIGHT", -10, TITLE_Y - 1)
close:SetScript("OnClick", function()
    db.shown = false
    frame:Hide()
    Say(L.HIDDEN)
end)

-- "Route" button (only with Shortest Path Forever)
local routeBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
routeBtn:SetSize(56, 18)
routeBtn:SetPoint("RIGHT", close, "LEFT", -2, 0)
routeBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
routeBtn:SetScript("OnClick", function(_, button) RouteAll(button == "RightButton") end)
routeBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.ROUTE_BTN)
    GameTooltip:AddLine(L.ROUTE_TIP, 1, 1, 1, true)
    GameTooltip:AddLine(L.ROUTE_TIP_RIGHT, 0.5, 0.8, 1, true)
    GameTooltip:Show()
end)
routeBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Share button (inside a dungeon, in a group) -----------------------------
-- Left-click: this dungeon's quests. Right-click: every quest that can be
-- shared. One quest per second, so the server takes them all.
local SHARE_GAP = 1
local shareQueue, sharing = {}, false

local function ShareNext()
    local q = table.remove(shareQueue, 1)
    if not q then sharing = false; return end
    if CanShare(q) then ShareQuest(q) end
    C_Timer.After(SHARE_GAP, ShareNext)
end

local function ShareableQuests(dungeonOnly)
    local out = {}
    for _, q in ipairs((CollectQuests())) do
        if CanShare(q) and (not dungeonOnly or q.inInstance) then out[#out + 1] = q end
    end
    return out
end

local function ShareMany(dungeonOnly)
    local list = ShareableQuests(dungeonOnly)
    if #list == 0 then Say(L.SHARE_NONE); return end
    for _, q in ipairs(list) do shareQueue[#shareQueue + 1] = q end
    if not sharing then sharing = true; ShareNext() end
end

local function InDungeonGroup()
    if not (IsInInstance and IsInGroup and IsInGroup()) then return false end
    local inInst, kind = IsInInstance()
    return inInst and (kind == "party" or kind == "raid" or kind == "scenario") or false
end

local shareBtn = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
shareBtn:SetSize(64, 18)
shareBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
shareBtn:SetScript("OnClick", function(_, button) ShareMany(button ~= "RightButton") end)
shareBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.SHARE_BTN)
    GameTooltip:AddLine(L.SHARE_TIP:format(#ShareableQuests(true)), 1, 1, 1, true)
    GameTooltip:AddLine(L.SHARE_TIP_RIGHT:format(#ShareableQuests(false)), 0.5, 0.8, 1, true)
    GameTooltip:Show()
end)
shareBtn:SetScript("OnLeave", GameTooltip_Hide)
shareBtn:Hide()

-- Tab bar ------------------------------------------------------------------
-- Icon of the class / profession tabs: your class (game atlas, else the class
-- circles texture) and your first profession's icon.
ns.TAB_ICON = {
    ready = "Interface\\GossipFrame\\ActiveQuestIcon",          -- yellow ?: turn in
    progress = "Interface\\GossipFrame\\IncompleteQuestIcon",   -- grey ?: in progress
    zone = "Interface\\Icons\\INV_Misc_Map_01",                 -- map: this zone
    all = "Interface\\Icons\\INV_Misc_Book_09",                 -- book: the quest log
}
function ns.TabIcon(b)
    local fixed = ns.TAB_ICON[b.key]
    if fixed then
        if not rawget(b, "iconSet") then b.icon:SetTexture(fixed); b.iconSet = true end
        return
    end
    if b.key == "class" then
        local file = UnitClass and select(2, UnitClass("player"))
        if type(file) == "string" and b.icon.SetAtlas and pcall(b.icon.SetAtlas, b.icon, "classicon-" .. file:lower()) then return end
        local c = type(file) == "string" and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file]
        b.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        if c then b.icon:SetTexCoord(c[1], c[2], c[3], c[4]) end
    else
        local icon
        if GetProfessions and GetProfessionInfo then
            local list = { GetProfessions() }
            for k = 1, 6 do
                local idx = list[k]
                if idx then
                    local ok, _, ic = pcall(GetProfessionInfo, idx)
                    if ok and ic then icon = ic; break end
                end
            end
        end
        b.icon:SetTexture(icon or "Interface\\Icons\\Trade_BlackSmithing")
        pcall(b.icon.SetTexCoord, b.icon, 0.08, 0.92, 0.08, 0.92)
    end
end

local tabs = {}
local TAB_LABEL = { ready = "TAB_READY", progress = "TAB_PROGRESS", zone = "TAB_ZONE", all = "TAB_ALL", class = "TAB_CLASS", prof = "TAB_PROF" }
local TAB_TIP = { ready = "TAB_READY_TIP", progress = "TAB_PROGRESS_TIP", zone = "TAB_ZONE_TIP", all = "TAB_ALL_TIP", class = "TAB_CLASS_TIP", prof = "TAB_PROF_TIP" }
local tabBar = CreateFrame("Frame", nil, frame)
tabBar:SetPoint("TOPLEFT", 6, -25)
tabBar:SetPoint("TOPRIGHT", -6, -25)
tabBar:SetHeight(18)

local function SelectTab(key)
    db.tab = key
    Refresh()
end

for i, key in ipairs(ns.TABS) do
    local b = CreateFrame("Button", nil, tabBar)
    b.key = key
    b:SetHeight(18)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    b.line:SetHeight(2)
    b.line:SetColorTexture(1, 0.82, 0, 1)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b.text:SetWordWrap(false)
    do
        -- icon tabs: the name is in the tooltip
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("LEFT", 3, 0)
        b.text:ClearAllPoints()
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 2, 0)
        b.text:SetPoint("RIGHT", -2, 0)
    end
    b:SetScript("OnClick", function(self) SelectTab(self.key) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L[TAB_LABEL[self.key]])
        GameTooltip:AddLine(L[TAB_TIP[self.key]], 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    tabs[i] = b
end
-- Tab widths follow their labels, so counts like "28/40" are never cut off.
local function LayoutTabs()
    local w = tabBar:GetWidth()
    if not w or w <= 0 then return end
    local need, sum = {}, 0
    for i, b in ipairs(tabs) do
        local tw = b.text.GetUnboundedStringWidth and b.text:GetUnboundedStringWidth() or b.text:GetStringWidth()
        need[i] = (tonumber(tw) or 40) + 10 + (rawget(b, "icon") and 16 or 0)
        sum = sum + need[i]
    end
    local free = w - 3 * 2
    local extra = (free - sum) / #tabs
    local x = 0
    for i, b in ipairs(tabs) do
        local bw = math.max(20, need[i] + extra)
        if sum > free then bw = free * need[i] / sum end
        b:SetWidth(bw)
        b:ClearAllPoints()
        b:SetPoint("LEFT", x, 0)
        x = x + bw + 2
    end
end
tabBar:SetScript("OnSizeChanged", LayoutTabs)

local function MaxQuests()
    local max = C_QuestLog.GetMaxNumQuestsCanAccept and C_QuestLog.GetMaxNumQuestsCanAccept()
        or (C_QuestLog.GetMaxNumQuests and C_QuestLog.GetMaxNumQuests()) or _G.MAX_QUESTS
    if issecretvalue and issecretvalue(max) then return nil end
    max = tonumber(max)
    return max and max > 0 and max or nil
end

local function UpdateTabs(counts)
    for _, b in ipairs(tabs) do
        local n = counts[b.key] or 0
        local active = db.tab == b.key
        local count = n > 0 and (" |cffffffff%d|r"):format(n) or ""
        if b.key == "all" then
            local max = MaxQuests()
            if max then count = (" |cffffffff%d/%d|r"):format(n, max) end
        end
        ns.TabIcon(b)
        b.text:SetText((count:gsub("^ ", "")))
        b.icon:SetAlpha(active and 1 or 0.7)
        b.text:SetFontObject(active and GameFontHighlightSmall or GameFontNormalSmall)
        b.bg:SetColorTexture(1, 1, 1, active and 0.12 or 0.04)
        b.line:SetShown(active)
        if not active then b.text:SetTextColor(0.75, 0.75, 0.75) end
    end
    LayoutTabs()
end

local empty = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
empty:SetPoint("TOPLEFT", 10, -(TOP + 4))

-- Search box (below the tabs) ----------------------------------------------
local okSearch, search = pcall(CreateFrame, "EditBox", "ReadyQuestsSearchBox", frame, "SearchBoxTemplate")
if not okSearch or not search then
    search = CreateFrame("EditBox", "ReadyQuestsSearchBox", frame, "InputBoxTemplate")
end
search:SetHeight(18)
search:SetPoint("TOPLEFT", 12, -(TOP_BASE + 1))
search:SetPoint("TOPRIGHT", -10, -(TOP_BASE + 1))
search:SetAutoFocus(false)
search:SetMaxLetters(60)
if type(search.Instructions) == "table" and search.Instructions.SetText then search.Instructions:SetText(L.SEARCH_HINT) end
search:HookScript("OnTextChanged", function(self)
    local t = strtrim((self:GetText() or ""):lower())
    if t ~= searchText then
        searchText = t
        if ns.Refresh then ns.Refresh() end
    end
end)
-- Hidden until opened with the magnifier button; closes when cleared.
local searchOpen = false
local function SetSearchOpen(open)
    searchOpen = open and true or false
    if not searchOpen then
        searchText = ""
        if search:GetText() ~= "" then search:SetText("") end
        search:ClearFocus()
    end
    if ns.Refresh then ns.Refresh() end
    if searchOpen then search:SetFocus() end
end
search:SetScript("OnEscapePressed", function() SetSearchOpen(false) end)
search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
search:HookScript("OnEditFocusLost", function(self)
    if strtrim(self:GetText() or "") == "" and searchOpen then SetSearchOpen(false) end
end)

local searchBtn = CreateFrame("Button", "ReadyQuestsSearchButton", frame)
searchBtn:SetSize(14, 14)
local sicon = searchBtn:CreateTexture(nil, "ARTWORK")
-- the magnifier is drawn high in its texture: 2 px lower so it lines up with the gear
sicon:SetPoint("TOPLEFT", 0, -2)
sicon:SetPoint("BOTTOMRIGHT", 0, -2)
sicon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
searchBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
searchBtn:SetScript("OnClick", function() SetSearchOpen(not searchOpen) end)
searchBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.SEARCH_HINT)
    GameTooltip:AddLine(L.SEARCH_TIP, 1, 1, 1, true)
    GameTooltip:Show()
end)
searchBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Options button (gear), next to the search button
if ns.Completist then ns.Completist:Title(frame, searchBtn) end -- Quest Completist (optional): left of the search
local configBtn = CreateFrame("Button", "ReadyQuestsConfigButton", frame)
configBtn:SetSize(14, 14)
local cicon = configBtn:CreateTexture(nil, "ARTWORK")
cicon:SetAllPoints()
cicon:SetTexture("Interface\\Buttons\\UI-OptionsButton")
configBtn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
configBtn:SetScript("OnClick", function() if ns.OpenOptions then ns:OpenOptions() end end)
configBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L.CONFIG_BTN)
    GameTooltip:Show()
end)
configBtn:SetScript("OnLeave", GameTooltip_Hide)

-- Theme switch (faction crest), between the search and the gear
local themeBtn = ns.Theme and ns.Theme:Switch(frame)
if themeBtn then themeBtn:SetSize(14, 14); frame.themeBtn = themeBtn end

-- Scrollable list area (mouse wheel) -------------------------------------
local scroll = CreateFrame("ScrollFrame", nil, frame)
scroll:SetPoint("TOPLEFT", 6, -TOP)
scroll:SetPoint("BOTTOMRIGHT", -6, 8)
scroll:EnableMouseWheel(true)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(WIDTH - 12, 1)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(self, w) content:SetWidth(w) end)

local function ClampScroll()
    local maxScroll = math.max(0, content:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.min(math.max(scroll:GetVerticalScroll(), 0), maxScroll))
end
scroll:SetScript("OnMouseWheel", function(self, delta)
    if ns.UseButtonsLocked and ns.UseButtonsLocked() then return end
    self:SetVerticalScroll(self:GetVerticalScroll() - delta * ROW_H * 2)
    ClampScroll()
    if ns.SyncUseButtons then ns.SyncUseButtons() end
end)

-- Resize grip (bottom-right) ----------------------------------------------
local sizing = false
frame:SetResizable(true)
if frame.SetResizeBounds then
    frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
elseif frame.SetMinResize then
    frame:SetMinResize(MIN_W, MIN_H)
    frame:SetMaxResize(MAX_W, MAX_H)
end
local grip = CreateFrame("Button", nil, frame)
grip:SetSize(14, 14)
grip:SetPoint("BOTTOMRIGHT", -3, 3)
grip:SetFrameLevel(frame:GetFrameLevel() + 10)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

---------------------------------------------------------------------------
-- Rows (pooled; used for group headers and quests)
---------------------------------------------------------------------------
local rows = {}

---------------------------------------------------------------------------
-- Reward indicators
---------------------------------------------------------------------------
local ICON_GOLD = "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12|t"
local ICON_UP = "|TInterface\\Buttons\\UI-MicroStream-Green:12:12|t"
local COIN_G = "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t"
local COIN_S = "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t"
local COIN_C = "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t"
-- money as in the bags: coin icons, never "1g 2s 3c"
local function Money(c)
    c = math.floor(math.abs(tonumber(c) or 0) + 0.5)
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or g) .. COIN_G end
    if g > 0 or s > 0 then t[#t + 1] = s .. COIN_S end
    t[#t + 1] = cp .. COIN_C
    return table.concat(t, " ")
end
local ICON_CHAIN = "|TInterface\\AddOns\\Milkshakson-ReadyQuests\\Media\\Chain:13:13|t"

local function Icon(tex) return tex and ("|T%s:13:13|t"):format(tex) or "" end

local function LevelsUp(xpState, xp)
    if not xpState or xpState.atMax or not xp or xp <= 0 then return 0 end
    return math.floor((xpState.cur + xp) / xpState.max)
end

local function RewardTags(q, xpState)
    local t = {}
    if db.showPlace and q.side == "inside" then
        t[#t + 1] = "|cffff8040" .. L.TAG_INSIDE .. "|r"
    elseif db.showPlace and q.side == "outside" then
        t[#t + 1] = "|cff80c8ff" .. L.TAG_OUTSIDE .. "|r"
    elseif db.showPlace and not q.ready and q.doIn then
        local where = (q.objPlace == "inside" and L.TAG_DO_INSIDE) or (q.objPlace == "outside" and L.TAG_DO_OUTSIDE)
            or (q.objPlace == "both" and L.TAG_DO_BOTH) or L.TAG_DO_IN
        t[#t + 1] = "|cffff8040" .. where:format(q.doIn) .. "|r"
    elseif db.showPlace and q.place == "dungeon" then
        t[#t + 1] = "|cffff8040" .. L.TAG_DUNGEON .. "|r"
    end
    if db.showPlace and q.place == "cave" and not q.side then t[#t + 1] = "|cffc8a060" .. L.TAG_CAVE .. "|r" end
    if db.showPlace and q.qtype then
        local name = q.qtypeName or (q.qtype == "raid" and L.QTYPE_RAID) or (q.qtype == "dungeon" and L.QTYPE_DUNGEON) or q.qtype
        t[#t + 1] = "|cffa335ee[" .. name .. "]|r"
    end
    if db.showKind and q.kind then
        local k = q.kind
        if k.kind == "class" and k.file and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[k.file] then
            local c = CLASS_ICON_TCOORDS[k.file]
            t[#t + 1] = ("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:13:13:0:0:256:256:%d:%d:%d:%d|t")
                :format(math.floor(c[1] * 256 + 0.5), math.floor(c[2] * 256 + 0.5), math.floor(c[3] * 256 + 0.5), math.floor(c[4] * 256 + 0.5))
        elseif k.kind == "profession" and k.icon then
            t[#t + 1] = ("|T%s:13:13|t"):format(k.icon)
        else
            t[#t + 1] = "|cff80c0ff[" .. k.name .. "]|r"
        end
    end
    if db.showChain and q.chain then
        local c = q.chain
        local known = c.source ~= "learned"
        t[#t + 1] = ICON_CHAIN .. "|cffffcc00" .. (known and ("%d/%d"):format(c.pos, c.total) or tostring(c.pos)) .. "|r"
    end
    local r = q.rewards
    if not r or not db.showRewards then return table.concat(t, " ") end
    if LevelsUp(xpState, r.xp) > 0 then t[#t + 1] = "|cff00ff00" .. L.TAG_LEVEL .. "|r" end
    if r.xp > 0 and xpState and not xpState.atMax then t[#t + 1] = "|cff9999ff" .. L.TAG_XP .. "|r" end
    if r.money > 0 then t[#t + 1] = ICON_GOLD end
    return table.concat(t, " ")
end

local function AddItemLines(list, label)
    if #list == 0 then return end
    GameTooltip:AddLine(label, 1, 0.82, 0)
    for _, it in ipairs(list) do
        local text = Icon(it.texture) .. " " .. (it.link or it.name or "...")
        if it.count and it.count > 1 then text = text .. " x" .. it.count end
        if it.upgrade then
            text = text .. " " .. ICON_UP .. "|cff00ff00" .. L.REW_UPGRADE .. "|r"
            if it.upgradeDetail == "empty" then
                text = text .. " |cff999999(" .. L.REW_EMPTY_SLOT .. ")|r"
            elseif it.upgradeDetail then
                text = text .. " |cff999999(" .. it.upgradeDetail .. ")|r"
            end
        elseif it.worth then
            text = text .. " " .. ICON_GOLD .. "|cffffd100" .. L.REW_WORTH:format(Money(it.value)) .. "|r"
        elseif it.usable == false then
            text = text .. " |cffff4040" .. L.REW_UNUSABLE .. "|r"
        end
        GameTooltip:AddLine(text, 1, 1, 1)
    end
end

local function AddRewardTooltip(q)
    local r = q.rewards
    if not r then return end
    local xpState = ns:XPState()
    local any = r.xp > 0 or r.money > 0 or #r.items > 0 or #r.choices > 0 or #r.currencies > 0
    if not any then return end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.REW_HEADER, 1, 0.82, 0)
    if r.xp > 0 and xpState and not xpState.atMax then
        local pct = math.floor(r.xp / xpState.max * 100 + 0.5)
        GameTooltip:AddLine(L.REW_XP:format(BreakUpLargeNumbers and BreakUpLargeNumbers(r.xp) or r.xp, pct), 0.6, 0.6, 1)
        if LevelsUp(xpState, r.xp) > 0 then
            GameTooltip:AddLine(L.REW_LEVELUP:format(xpState.level + 1), 0, 1, 0)
        end
    end
    if r.money > 0 then
        GameTooltip:AddLine(L.REW_MONEY:format(Money(r.money)), 1, 1, 1)
    end
    AddItemLines(r.items, L.REW_ITEMS)
    AddItemLines(r.choices, L.REW_CHOICE)
    for _, c in ipairs(r.currencies) do
        GameTooltip:AddLine(Icon(c.texture) .. " " .. (c.name or "?") .. (c.count and (" x" .. c.count) or ""), 1, 1, 1)
    end
end

local MAX_ICONS, ICON_SIZE = 4, 15

local function ItemButton_OnEnter(self)
    local it = self.item
    if not it then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if it.link then
        GameTooltip:SetHyperlink(it.link) -- Pawn, GearQuest etc. add their lines here
    else
        GameTooltip:SetText(it.name or "...")
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(self.isChoice and L.ITEM_CHOICE or L.ITEM_REWARD, 1, 0.82, 0)
    if it.upgrade then
        local why = it.upgradeDetail == "empty" and L.REW_EMPTY_SLOT or it.upgradeDetail
        GameTooltip:AddLine(L.REW_UPGRADE .. (why and (" (" .. why .. ")") or ""), 0, 1, 0)
    elseif it.worth then
        GameTooltip:AddLine(L.REW_WORTH:format(Money(it.value)), 1, 0.82, 0)
    elseif it.usable == false then
        GameTooltip:AddLine(L.REW_UNUSABLE, 1, 0.25, 0.25)
    end
    if (it.value or 0) > 0 then
        local v = L.REW_VENDOR:format(Money(it.vendorValue or 0))
        if it.ahValue then v = v .. "  " .. L.REW_AH:format(Money(it.ahValue)) end
        GameTooltip:AddLine(v, 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine(L.HINT_ITEM, 0.5, 0.8, 1)
    GameTooltip:Show()
    -- Side-by-side comparison with what you wear (Shift, or "always compare" setting).
    local compare = (IsModifiedClick and IsModifiedClick("COMPAREITEMS"))
        or (GetCVarBool and GetCVarBool("alwaysCompareItems"))
    if it.link and compare and GameTooltip_ShowCompareItem then
        pcall(GameTooltip_ShowCompareItem, GameTooltip)
    end
end

local function ItemButton_OnClick(self)
    local it = self.item
    if not (it and it.link) then return end
    if IsShiftKeyDown() then
        local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
        if insert then insert(it.link) end
    elseif IsControlKeyDown() and DressUpItemLink then
        DressUpItemLink(it.link)
    end
end

local function CreateItemButtons(row)
    row.items = {}
    for i = 1, MAX_ICONS do
        local b = CreateFrame("Button", nil, row)
        b:SetSize(ICON_SIZE, ICON_SIZE)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.up = b:CreateTexture(nil, "OVERLAY")
        b.up:SetSize(10, 10)
        b.up:SetPoint("BOTTOMRIGHT", 3, -2)
        b.up:SetTexture("Interface\\Buttons\\UI-MicroStream-Green")
        b.gold = b:CreateTexture(nil, "OVERLAY")
        b.gold:SetSize(10, 10)
        b.gold:SetPoint("BOTTOMRIGHT", 3, -2)
        b.gold:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.25)
        b:SetScript("OnEnter", ItemButton_OnEnter)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
            if ShoppingTooltip1 then ShoppingTooltip1:Hide() end
            if ShoppingTooltip2 then ShoppingTooltip2:Hide() end
        end)
        b:SetScript("OnClick", ItemButton_OnClick)
        b:Hide()
        row.items[i] = b
    end
end

-- Lays out reward icons right-to-left, left of the text tags. Returns the leftmost anchor.
local function SetItemButtons(row, q)
    local list = {}
    local r = q and db.showRewards and q.rewards
    if r then
        for _, it in ipairs(r.items) do list[#list + 1] = { it, false } end
        for _, it in ipairs(r.choices) do list[#list + 1] = { it, true } end
        -- Upgrades first so they are never cut off.
        table.sort(list, function(a, b)
            if (a[1].upgrade == true) ~= (b[1].upgrade == true) then return a[1].upgrade == true end
            if (a[1].worth == true) ~= (b[1].worth == true) then return a[1].worth == true end
            return false
        end)
    end
    local anchor = row.tags
    for i, b in ipairs(row.items) do
        local entry = list[i]
        if entry then
            local it, isChoice = entry[1], entry[2]
            b.item, b.isChoice = it, isChoice
            b.icon:SetTexture(it.texture or 134400)
            b.icon:SetDesaturated(it.usable == false)
            if it.usable == false then b.icon:SetVertexColor(1, 0.3, 0.3) else b.icon:SetVertexColor(1, 1, 1) end
            b.up:SetShown(it.upgrade == true)
            b.gold:SetShown(it.upgrade ~= true and it.worth == true)
            b:ClearAllPoints()
            b:SetPoint("RIGHT", anchor, "LEFT", anchor == row.tags and -4 or -2, 0)
            b:Show()
            anchor = b
        else
            b.item = nil
            b:Hide()
        end
    end
    return anchor
end

local function Row_OnEnter(self)
    local q = self.quest
    if not q then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local link = GetQuestLink(q.id)
    if not (link and pcall(GameTooltip.SetHyperlink, GameTooltip, link)) then
        GameTooltip:SetText(q.title)
    end
    GameTooltip:AddLine(" ")
    local where = MapName(q.zone) or q.header or L.UNKNOWN_ZONE
    if q.ready then
        GameTooltip:AddLine(L.TURNIN_AT:format(where), 1, 1, 1)
    elseif rawget(q, "noSpot") then
        -- the game marks no spot for it: say so, and what its map for the quest is
        GameTooltip:AddLine(L.NO_SPOT, 1, 1, 1, true)
        GameTooltip:AddLine(L.GAME_MAP:format(where), 0.7, 0.7, 0.7, true)
    else
        GameTooltip:AddLine(L.OBJECTIVE_AT:format(where), 1, 1, 1)
    end
    if q.map and q.x then
        GameTooltip:AddLine(("%.1f, %.1f"):format(q.x * 100, q.y * 100), 0.7, 0.7, 0.7)
    end
    local wp = C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(q.id)
    if wp and wp ~= "" then GameTooltip:AddLine(wp, 1, 0.82, 0, true) end
    if q.dist then GameTooltip:AddLine(L.DISTANCE:format(math.floor(q.dist + 0.5)), 0.8, 0.8, 0.8) end
    if q.eta then GameTooltip:AddLine(L.TRAVEL:format(FormatTime(q.eta)), 0.8, 0.8, 0.8) end
    -- (no "objectives inside the dungeon" line: neither the game nor the Dungeon
    -- Journal says where the objectives are; Solution to Doom's tablet is not placed)
    if not q.ready and q.doIn then
        -- where to do it: the Journal's own sentences (verbatim), or the missing dependency
        if q.objLines and #q.objLines > 0 then
            for _, l in ipairs(q.objLines) do GameTooltip:AddLine(ns.ItemName(l[3], l[1]) .. ": " .. ns.JournalText(l[2]), 1, 0.55, 0.25, true) end
            GameTooltip:AddLine(L.SRC_FDJ, 0.6, 0.6, 0.6)
        elseif not q.fdj then
            GameTooltip:AddLine(L.NEED_FDJ, 0.6, 0.6, 0.6, true)
        end
    end
    if q.side or q.turnSide then
        local turn = q.turnSide or q.side
        if turn then
            local line = turn == "inside" and L.SIDE_INSIDE or L.SIDE_OUTSIDE
            GameTooltip:AddLine(line, turn == "inside" and 1 or 0.5, turn == "inside" and 0.55 or 0.8, turn == "inside" and 0.25 or 1)
        end
        if q.sideText then GameTooltip:AddLine(ns.JournalText(q.sideText), 0.8, 0.8, 0.8, true) end
    elseif q.place and q.ready then
        local txt = q.place == "dungeon" and L.PLACE_DUNGEON or L.PLACE_CAVE
        GameTooltip:AddLine(txt:format(q.placeName or "?"), 1, 0.55, 0.25)
    end
    if q.qtype then
        GameTooltip:AddLine(L.QTYPE_LINE:format(q.qtypeName or q.qtype), 0.75, 0.45, 1)
    end
    if q.kind then
        GameTooltip:AddLine((q.kind.kind == "class" and L.KIND_CLASS or L.KIND_PROF):format(q.kind.name), 0.5, 0.75, 1)
    end
    if q.chain then
        local c = q.chain
        local pos = c.source ~= "learned" and L.CHAIN_POS:format(c.pos, c.total) or L.CHAIN_STEP:format(c.pos)
        GameTooltip:AddLine(pos .. (c.name and (" - " .. c.name) or ""), 1, 0.8, 0)
        if c.prevID and C_QuestLog.GetTitleForQuestID then
            local pt = C_QuestLog.GetTitleForQuestID(c.prevID)
            if pt then GameTooltip:AddLine(L.CHAIN_PREV:format(pt), 0.8, 0.8, 0.8, true) end
        end
        if q.chain.nextID then
            GameTooltip:AddLine(L.CHAIN_NEXT:format(q.chain.nextName or ("#" .. q.chain.nextID)), 1, 1, 1, true)
        elseif q.chain.source ~= "learned" then
            GameTooltip:AddLine(L.CHAIN_LAST, 0.7, 0.7, 0.7)
        end
    end
    if db.showRewards then AddRewardTooltip(q) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.HINT_CLICK_MAP, 0.5, 0.8, 1)
    GameTooltip:AddLine(L.HINT_RIGHT, 0.5, 0.8, 1)
    GameTooltip:AddLine(L.HINT_SHIFT, 0.5, 0.8, 1)
    GameTooltip:Show()
end

local function Row_OnClick(self, button)
    if self.groupKey then
        db.collapsed[self.groupKey] = not db.collapsed[self.groupKey] or nil
        Refresh()
        return
    end
    local q = self.quest
    if not q then return end
    if IsShiftKeyDown() then
        local link = GetQuestLink(q.id)
        local insert = (ChatFrameUtil and ChatFrameUtil.InsertLink) or ChatEdit_InsertLink
        if link and insert then insert(link) end
    elseif button == "RightButton" then
        QuestMenu(self, q)
    else
        OpenOnMap(q)
    end
end

local function GetRow(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, content)
    row:SetHeight(ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(14, 14)
    row.icon:SetPoint("LEFT", 2, 0)

    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.text:SetJustifyH("LEFT")
    row.text:SetWordWrap(false)

    row.dist = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.dist:SetPoint("RIGHT", -2, 0)
    row.dist:SetJustifyH("RIGHT")

    row.tags = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.tags:SetPoint("RIGHT", row.dist, "LEFT", -4, 0)
    row.tags:SetJustifyH("RIGHT")
    CreateItemButtons(row)

    row.hl = row:CreateTexture(nil, "HIGHLIGHT")
    row.hl:SetAllPoints()
    row.hl:SetColorTexture(1, 1, 1, 0.08)

    row:SetScript("OnEnter", Row_OnEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:SetScript("OnClick", Row_OnClick)
    rows[i] = row
    return row
end

---------------------------------------------------------------------------
-- Undiscovered flight point icon on zone headers (grey gryphon / wyvern)
---------------------------------------------------------------------------
local TAXI_ICON = { Alliance = "Interface\\Icons\\Ability_Mount_Gryphon_01", Horde = "Interface\\Icons\\Ability_Mount_Wyvern_01" }

local function NavigatePoint(map, x, y, title)
    if not (map and x and y) then return end
    local api = SPF()
    if api and api.NavigateRoute then
        local ok, started = pcall(api.NavigateRoute, OWNER, { { map = map, x = x, y = y, title = title } })
        if ok and started then return end
    end
    if TomTom and TomTom.AddWaypoint then
        TomTom:AddWaypoint(map, x, y, { title = title, from = OWNER, crazy = true })
        return
    end
    if C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end
end

local function NearestTaxi(nodes)
    local pmap, px, py = PlayerPos()
    local pc, pwx, pwy = WorldPos(pmap, px, py)
    local best, bestD
    for _, n in ipairs(nodes) do
        local c, wx, wy = WorldPos(n.map, n.x, n.y)
        local d = (pc and c and pc == c) and math.sqrt((wx - pwx) ^ 2 + (wy - pwy) ^ 2) or nil
        n.dist = d
        if d and (not bestD or d < bestD) then best, bestD = n, d end
    end
    return best or nodes[1]
end

local function Taxi_OnEnter(self)
    local nodes = self.nodes or {}
    NearestTaxi(nodes)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(L.TAXI_TITLE)
    for _, n in ipairs(nodes) do
        GameTooltip:AddDoubleLine(n.name or "?", n.dist and L.DISTANCE:format(math.floor(n.dist + 0.5)) or "", 1, 1, 1, 0.7, 0.7, 0.7)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.TAXI_HINT, 0.5, 0.8, 1)
    GameTooltip:Show()
end

local function Taxi_OnClick(self)
    local n = self.nodes and NearestTaxi(self.nodes)
    if n then NavigatePoint(n.map, n.x, n.y, L.TAXI_WAYPOINT:format(n.name or "?")) end
end

local function SetTaxiButton(row, nodes)
    local b = rawget(row, "taxi")
    if not nodes then
        if b then b:Hide(); b.nodes = nil end
        return
    end
    if not b then
        b = CreateFrame("Button", nil, row)
        b:SetSize(13, 13)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b:SetScript("OnEnter", Taxi_OnEnter)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", Taxi_OnClick)
        row.taxi = b
    end
    b.tex:SetTexture(TAXI_ICON[UnitFactionGroup and UnitFactionGroup("player") or ""] or TAXI_ICON.Alliance)
    b.tex:SetDesaturated(true)
    b.tex:SetVertexColor(0.85, 0.85, 0.85)
    b:ClearAllPoints()
    b:SetPoint("RIGHT", row.dist, "LEFT", -3, 0)
    b.nodes = nodes
    b:Show()
end

local function SetupHeaderRow(row, g, y, collapsed)
    row.quest = nil
    row.groupKey = db.tab .. ":" .. g.key
    row:EnableMouse(true)
    row:SetHeight(HEADER_H)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row.icon:Hide()
    row.tags:SetText("")
    SetItemButtons(row, nil)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", 2, -2)
    row.text:SetPoint("RIGHT", -60, -2)
    row.text:SetFontObject(GameFontNormalSmall)
    row.text:SetTextColor(1, 1, 1)
    local sign = collapsed and "|cff999999[+]|r " or "|cff999999[-]|r "
    if g.here then
        row.text:SetText(sign .. "|cff66ff66" .. g.title .. "|r")
    else
        row.text:SetText(sign .. "|cffffd100" .. g.title .. "|r")
    end
    row.dist:ClearAllPoints()
    row.dist:SetPoint("RIGHT", -2, 0)
    row.dist:SetText(("(%d)"):format(#g.quests))
    row.tags:ClearAllPoints()
    row.tags:SetPoint("RIGHT", row.dist, "LEFT", -4, 0)
    SetTaxiButton(row, db.showTaxi and g.zone and ns.UndiscoveredTaxi and ns:UndiscoveredTaxi(g.zone) or nil)
    if ns.Completist then -- Quest Completist (optional): the zone's done / total
        local taxi = rawget(row, "taxi")
        ns.Completist:Header(row, g.zone or g.qcZone, (taxi and taxi:IsShown()) and taxi or row.dist)
    end
    row:Show()
end

local function SetupObjectiveRow(row, o, y)
    row.quest, row.groupKey = nil, nil
    SetTaxiButton(row, nil)
    if ns.Completist then ns.Completist:Hide(row) end
    row:EnableMouse(false)
    row:SetHeight(OBJ_H)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    row.icon:Hide()
    row.tags:SetText("")
    row.dist:SetText("")
    SetItemButtons(row, nil)
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", 30, 0)
    row.text:SetPoint("RIGHT", -4, 0)
    row.text:SetFontObject(GameFontHighlightSmall)
    if o.finished then
        row.text:SetText("|cff00c000- " .. o.text .. "|r")
    else
        row.text:SetText("|cffc8c8c8- " .. o.text .. "|r")
    end
    row:Show()
end

-- The game's own quest difficulty colour (red / orange / yellow / green /
-- grey), as in the quest log: per quest when the client has it, else by level.
local function QuestColor(q)
    local c
    if C_PlayerInfo and C_PlayerInfo.GetContentDifficultyQuestForPlayer and GetDifficultyColor then
        local ok, d = pcall(C_PlayerInfo.GetContentDifficultyQuestForPlayer, q.id)
        if ok and d ~= nil then
            local ok2, col = pcall(GetDifficultyColor, d)
            if ok2 then c = col end
        end
    end
    if not c and GetQuestDifficultyColor and q.level and q.level > 0 then
        local ok, col = pcall(GetQuestDifficultyColor, q.level)
        if ok then c = col end
    end
    if type(c) == "table" and c.r and c.g and c.b then return c end
end

local function SetupQuestRow(row, q, y)
    row.quest, row.groupKey = q, nil
    SetTaxiButton(row, nil)
    if ns.Completist then ns.Completist:Hide(row) end
    row:EnableMouse(true)
    row:SetHeight(ROW_H)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y)
    row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
    if q.ready then
        row.icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
        row.icon:SetDesaturated(false)
    else
        row.icon:SetTexture("Interface\\GossipFrame\\IncompleteQuestIcon")
        row.icon:SetDesaturated(false)
    end
    row.icon:ClearAllPoints()
    row.icon:SetPoint("LEFT", 10, 0)
    row.icon:Show()
    row.text:ClearAllPoints()
    row.text:SetPoint("LEFT", row.icon, "RIGHT", 4, 0)
    row.text:SetPoint("RIGHT", row.tags, "LEFT", -4, 0) -- re-anchored below once icons are placed
    row.text:SetFontObject(GameFontHighlightSmall)
    local lvl = q.level and q.level > 0 and ("[%d] "):format(q.level) or ""
    local text = lvl .. q.title
    if q.failed then
        text = "|cffff4040" .. text .. "|r"
    else
        local c = QuestColor(q)
        if c then text = ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5)) .. text .. "|r" end
    end
    row.text:SetText(text)
    local right = ""
    if db.showDistance then
        right = q.inInstance and "" or FormatDist(q.dist)
        if q.eta then right = (right ~= "" and (right .. " · ") or "") .. FormatTime(q.eta) end
    end
    row.dist:ClearAllPoints()
    row.dist:SetPoint("RIGHT", row, "RIGHT", q.useItem and -(ROW_H + 4) or -2, 0)
    row.dist:SetText(right)
    row.tags:ClearAllPoints()
    row.tags:SetPoint("RIGHT", row.dist, "LEFT", right ~= "" and -4 or 0, 0)
    row.tags:SetText(RewardTags(q, ns:XPState()))
    local left = SetItemButtons(row, q)
    if left ~= row.tags then
        row.text:SetPoint("RIGHT", left, "LEFT", -4, 0)
    end
    row:Show()
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
-- Other quest trackers hidden while this window is shown: frame name -> the
-- option(s) that hide it. Frames of optional addons are looked up by name
-- every time (some are created late), nothing is required.
local TRACKERS = {
    { "Questie_BaseFrame", "hideQuestie" },
    { "ObjectiveTrackerFrame", "hideBlizzard" },
    { "QuestWatchFrame", "hideBlizzard" },
    { "QuestMasterTrackerFrame", "hideQuestMaster" },
    { "EUI_CustomQuestTracker", "hideEllesmere" },
    -- EllesmereUI's panel behind the game's tracker (its own frame on UIParent)
    { "EllesmereUIQTBackground", "hideEllesmere", "hideBlizzard" },
}
local GAME_TRACKER = { Questie_BaseFrame = true, ObjectiveTrackerFrame = true, QuestWatchFrame = true }
local trackerOf = {} -- frame -> its TRACKERS entry
local hiddenByUs, wasShown = {}, {}
local hooked = {}
local function ShouldHide(f)
    if not (db and frame:IsShown()) then return false end
    local t = trackerOf[f]
    if not t then return false end
    return (db[t[2]] or (t[3] and db[t[3]])) and true or false
end

-- Forever's quest tracker can show itself during combat, when Hide() is not
-- allowed on it. Alpha is never restricted, so it is made invisible right
-- away and really hidden as soon as combat ends (same approach as Questie).
local function CanToggle(f)
    return not InCombatLockdown() or not (f.IsProtected and f:IsProtected())
end

-- The game's own tracker is only made invisible (alpha), never Hide()/Show():
-- hiding a Blizzard frame from an addon runs the game's code with the addon's
-- taint, and the game can then block one of its own actions and blame this
-- addon ("only available to the Blizzard UI").
-- (one local table: the main chunk is at Lua's 200-locals limit)
local gameTracker = { names = { ObjectiveTrackerFrame = true, QuestWatchFrame = true }, guarded = {}, setting = false }
function gameTracker.Is(f) return trackerOf[f] and gameTracker.names[trackerOf[f][1]] or false end

-- The game fades / re-shows its tracker by itself (combat, quest updates):
-- while we hide it, any alpha it sets goes back to 0 (a secure post-hook).
function gameTracker.Guard(f)
    local G = gameTracker
    if G.guarded[f] or not hooksecurefunc then return end
    G.guarded[f] = true
    pcall(hooksecurefunc, f, "SetAlpha", function(self, a)
        if G.setting or not hiddenByUs[self] or (tonumber(a) or 0) <= 0 then return end
        G.setting = true
        self:SetAlpha(0)
        G.setting = false
    end)
end

local function Suppress(f)
    if not hiddenByUs[f] then wasShown[f] = f:IsShown() end
    hiddenByUs[f] = true
    gameTracker.setting = true
    f:SetAlpha(0)
    gameTracker.setting = false
    if gameTracker.Is(f) then gameTracker.Guard(f) return end
    if CanToggle(f) and f:IsShown() then f:Hide() end
end

local function Release(f)
    if not hiddenByUs[f] then return end
    if not CanToggle(f) then return end -- retried on PLAYER_REGEN_ENABLED
    hiddenByUs[f] = nil
    f:SetAlpha(1)
    local shown = wasShown[f]
    wasShown[f] = nil
    if gameTracker.Is(f) then return end -- only its alpha was changed
    -- QuestMaster's / EllesmereUI's frames that were hidden when we took over
    -- stay as their addon left them.
    if not GAME_TRACKER[trackerOf[f][1]] and not shown then return end
    -- Questie keeps the game's tracker hidden itself when its own tracker is on.
    local questieOwns = f ~= _G.Questie_BaseFrame and Questie and Questie.db and Questie.db.profile
        and Questie.db.profile.trackerEnabled
    if not questieOwns then f:Show() end
end

local function ApplyTrackerHiding()
    if not db then return end
    for _, t in ipairs(TRACKERS) do
        local f = _G[t[1]]
        if f then
            trackerOf[f] = t
            if not hooked[f] then
                hooked[f] = true
                f:HookScript("OnShow", function(self)
                    if ShouldHide(self) then Suppress(self) end
                end)
            end
            if ShouldHide(f) then Suppress(f) else Release(f) end
        end
    end
end
ns.ApplyTrackerHiding = function() ApplyTrackerHiding() end

local prevReady -- questID -> ready, from the previous refresh

local function QuestsForTab()
    local groups, total, _, _, _, counts, list = GetQuests(db.tab)
    -- A quest that was already in the log just became ready: jump to the Ready tab.
    local now, newlyReady = {}, false
    for _, q in ipairs(list) do
        now[q.id] = q.ready
        if q.ready and prevReady and prevReady[q.id] == false then newlyReady = true end
    end
    prevReady = now
    if newlyReady and db.autoSwitch and db.tab ~= "ready" then
        db.tab = "ready"
        groups, total, _, _, _, counts = GetQuests("ready")
    end
    return groups, total, counts
end

---------------------------------------------------------------------------
-- "Use item" buttons. They must be secure buttons, which cannot be created,
-- moved, shown or hidden in combat. So they are parented to UIParent and
-- placed over their rows (never anchored to them, which would lock the whole
-- window in combat). In combat the list keeps its layout while buttons are
-- shown (a change is applied when combat ends), scrolling and dragging wait,
-- and a button whose row is not where it was only goes transparent.
---------------------------------------------------------------------------
local useButtons, usedButtons = {}, 0
local layoutSig, pendingRefresh

local function UseButton_OnEnter(self)
    if not self.link then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
    GameTooltip:Show()
end

local function GetUseButton(i)
    local b = useButtons[i]
    if b then return b end
    b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
    b:SetSize(ROW_H - 2, ROW_H - 2)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type", "item")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", 1, -1)
    if CreateFrame and pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate") then
        b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        b.cd:SetAllPoints()
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.25)
    b:SetScript("OnEnter", UseButton_OnEnter)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    useButtons[i] = b
    return b
end

local function RowInView(row)
    if not (row:IsVisible() and scroll:IsVisible()) then return false end
    local top, bottom = row:GetTop(), row:GetBottom()
    local stop, sbottom = scroll:GetTop(), scroll:GetBottom()
    return top and bottom and stop and sbottom and bottom >= sbottom - 1 and top <= stop + 1
end

local function PlaceUseButton(b, row)
    local s = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local right, mid = row:GetRight(), select(2, row:GetCenter())
    if not (right and mid) then return false end
    b:ClearAllPoints()
    b:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", (right - 3) * s, mid * s)
    b:SetFrameStrata(frame:GetFrameStrata())
    b:SetFrameLevel(frame:GetFrameLevel() + 20)
    b.x, b.y = right, mid
    return true
end

-- Cooldown, charges, and visibility. Safe in combat (alpha only).
local function UpdateUseButtons()
    local combat = InCombatLockdown()
    for i = 1, usedButtons do
        local b = useButtons[i]
        local row = b.row
        local ok = row and type(row.quest) == "table" and row.quest.id == b.questID and RowInView(row)
        if ok and combat then
            local right, mid = row:GetRight(), select(2, row:GetCenter())
            ok = right == b.x and mid == b.y
        end
        if combat then
            b:SetAlpha(ok and 1 or 0)
        else
            b:SetShown(ok and true or false)
            b:SetAlpha(1)
        end
        if ok and b.logIndex then
            if b.cd and GetQuestLogSpecialItemCooldown then
                local start, dur, enable = GetQuestLogSpecialItemCooldown(b.logIndex)
                if start and dur and dur > 0 and enable ~= 0 then b.cd:SetCooldown(start, dur) else b.cd:Clear() end
            end
        end
    end
end

local function SyncUseButtons()
    if InCombatLockdown() then UpdateUseButtons(); return end
    local n = 0
    for _, row in ipairs(rows) do
        local q = row:IsShown() and row.quest
        if type(q) == "table" and q.useItem and RowInView(row) then
            n = n + 1
            local b = GetUseButton(n)
            local it = q.useItem
            b:SetAttribute("item", it.itemID and ("item:" .. it.itemID) or it.link)
            b.icon:SetTexture(it.icon)
            b.count:SetText(it.charges and it.charges > 1 and it.charges or "")
            b.link, b.logIndex, b.questID, b.row = it.link, it.logIndex, q.id, row
            if PlaceUseButton(b, row) then b:Show() else b:Hide() end
        end
    end
    for i = n + 1, #useButtons do
        local b = useButtons[i]
        b:Hide()
        b.row, b.questID = nil, nil
    end
    usedButtons = n
    UpdateUseButtons()
end
ns.SyncUseButtons = SyncUseButtons

local function UseButtonsLocked()
    return usedButtons > 0 and InCombatLockdown()
end
ns.UseButtonsLocked = UseButtonsLocked
for _, ev in ipairs({ "OnShow", "OnHide", "OnSizeChanged" }) do
    frame:HookScript(ev, function() SyncUseButtons() end)
end
scroll:HookScript("OnVerticalScroll", function() SyncUseButtons() end)

local function LayoutSignature(groups)
    local t = { db.tab, tostring(db.collapsedWindow) }
    for _, g in ipairs(groups) do
        t[#t + 1] = g.key .. (db.collapsed[db.tab .. ":" .. g.key] and "-" or "+")
        for _, q in ipairs(g.quests) do
            t[#t + 1] = q.id .. ":" .. (q.objectives and #q.objectives or 0)
        end
    end
    return table.concat(t, ",")
end

local RefreshNow
function Refresh()
    if not db then return end
    local t0 = clock()
    RefreshNow()
    Measure(perf.refresh, clock() - t0)
end
function RefreshNow()
    if not db.shown then
        -- window turned off: no quest scan at all
        frame:Hide()
        ApplyTrackerHiding()
        UpdateDock()
        SyncUseButtons()
        return
    end
    if not tContains(ns.TABS, db.tab) then db.tab = "ready" end
    local newTop = TOP_BASE + ((searchOpen and not db.collapsedWindow) and SEARCH_H or 0)
    if newTop ~= TOP then
        TOP = newTop
        scroll:SetPoint("TOPLEFT", 6, -TOP)
        empty:SetPoint("TOPLEFT", 10, -(TOP + 4))
    end
    local groups, total, counts = QuestsForTab()
    local sig = LayoutSignature(groups)
    if UseButtonsLocked() and sig ~= layoutSig then
        pendingRefresh = true -- the buttons cannot follow now; redo after combat
        UpdateUseButtons()
        return
    end
    layoutSig = sig

    local text
    if db.tab == "ready" then
        local totalXP = 0
        for _, g in ipairs(groups) do
            for _, q in ipairs(g.quests) do totalXP = totalXP + (q.rewards and q.rewards.xp or 0) end
        end
        local lv = LevelsUp(ns:XPState(), totalXP)
        text = L.HEADER:format(total) .. (lv > 0 and ("  |cff00ff00" .. L.HEADER_LEVELS:format(lv) .. "|r") or "")
    elseif db.tab == "progress" then
        text = L.HEADER_PROGRESS:format(total)
    elseif db.tab == "zone" then
        text = L.HEADER_ZONE:format(ns.currentInstanceName or MapName(ZoneOf(C_Map.GetBestMapForUnit("player"))) or "?", total)
    elseif db.tab == "class" then
        text = L.HEADER_CLASS:format((UnitClass and UnitClass("player")) or "?", total)
    elseif db.tab == "prof" then
        text = L.HEADER_PROF:format(total)
    else
        local max = MaxQuests()
        text = max and L.HEADER_ALL_MAX:format(total, max) or L.HEADER_ALL:format(total)
    end
    header:SetText(text)
    UpdateTabs(counts)
    empty:SetText(searchText ~= "" and L.SEARCH_EMPTY or L["EMPTY_" .. db.tab:upper()])
    empty:SetShown(total == 0)
    routeBtn:SetText(L.ROUTE_BTN)
    routeBtn:SetShown(db.tab == "ready" and total > 0 and SPF() ~= nil)
    shareBtn:SetText(L.SHARE_BTN)
    local fs = shareBtn:GetFontString()
    local w = fs and fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
    if type(w) == "number" then shareBtn:SetWidth(math.max(56, w + 20)) end
    shareBtn:ClearAllPoints()
    shareBtn:SetPoint("RIGHT", routeBtn:IsShown() and routeBtn or close, "LEFT", -2, 0)
    shareBtn:SetShown(InDungeonGroup())
    -- Small icons centered on the title line (as the close button).
    configBtn:ClearAllPoints()
    configBtn:SetPoint("RIGHT", (shareBtn:IsShown() and shareBtn) or (routeBtn:IsShown() and routeBtn) or close, "LEFT", -4, 1)
    searchBtn:ClearAllPoints()
    if themeBtn then
        themeBtn:ClearAllPoints()
        themeBtn:SetPoint("RIGHT", configBtn, "LEFT", -4, 0)
        searchBtn:SetPoint("RIGHT", themeBtn, "LEFT", -4, 0)
    else
        searchBtn:SetPoint("RIGHT", configBtn, "LEFT", -4, 0)
    end
    if ns.Completist then ns.Completist:Update() end

    local i, y = 0, 0
    for _, g in ipairs(groups) do
        local key = db.tab .. ":" .. g.key
        local collapsed = db.collapsed[key] and true or false
        i = i + 1
        SetupHeaderRow(GetRow(i), g, y, collapsed)
        y = y - HEADER_H
        if not collapsed then
            for _, q in ipairs(g.quests) do
                i = i + 1
                SetupQuestRow(GetRow(i), q, y)
                y = y - ROW_H
                if db.showObjectives and q.objectives then
                    for _, o in ipairs(q.objectives) do
                        i = i + 1
                        SetupObjectiveRow(GetRow(i), o, y)
                        y = y - OBJ_H
                    end
                end
            end
        end
    end
    for j = i + 1, #rows do
        rows[j]:Hide()
        rows[j].quest, rows[j].groupKey = nil, nil
    end

    content:SetHeight(math.max(-y, 1))
    local collapsed = db.collapsedWindow
    UpdateCollapseButton()
    tabBar:SetShown(not collapsed)
    scroll:SetShown(not collapsed)
    search:SetShown(searchOpen and not collapsed)
    searchBtn:SetShown(not collapsed)
    configBtn:SetShown(true)
    sicon:SetVertexColor(1, searchText ~= "" and 0.82 or 1, searchText ~= "" and 0 or 1) -- yellow while filtering
    if collapsed then empty:Hide() end
    grip:SetShown(not db.lockSize and not collapsed)
    if not sizing then
        frame:SetWidth(db.width)
        if collapsed then
            frame:SetHeight(26)
        else
            local wanted = total == 0 and (TOP + ROW_H + 8) or (TOP - y + 8)
            if db.fitHeight then
                frame:SetHeight(math.max(MIN_H, math.min(wanted, db.maxHeight)))
            else
                frame:SetHeight(math.max(MIN_H, db.maxHeight)) -- the height you set
            end
        end
    end
    ClampScroll()

    local visible = db.shown and not (db.autoHide and (counts.raw or counts.all) == 0)
    frame:SetShown(visible)
    ApplyTrackerHiding()
    UpdateDock()
    -- older saved positions (or the default) anchor by the middle: re-pin once
    if visible and not dock.active and not (db.point and db.point[1] == "TOPLEFT") then PinTopLeft() end
    SyncUseButtons()
end

ns.Refresh = function() Refresh() end
ns.GetSetting = function(k) return db and db[k] end

grip:SetScript("OnMouseDown", function(_, button)
    if button ~= "LeftButton" or db.lockSize then return end
    sizing = true
    frame:StartSizing("BOTTOMRIGHT")
end)
grip:SetScript("OnMouseUp", function()
    if not sizing then return end
    frame:StopMovingOrSizing()
    sizing = false
    db.width = math.floor(frame:GetWidth() + 0.5)
    db.maxHeight = math.floor(frame:GetHeight() + 0.5)
    db.fitHeight = false -- keep the height you dragged to
    PinTopLeft()
    Refresh()
end)

local pending = false
ns.OnRewardsChanged = function() if RequestRefresh then RequestRefresh() end end
ns.RequestRefresh = function(...) return RequestRefresh(...) end
function RequestRefresh(rescan, full)
    if rescan then poiDirty = true end
    if full then poiWantFull = true end
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Refresh()
    end)
end

-- Distances change as you move: refresh every 2s while visible, only when
-- the player moved (standing still, nothing changes).
local lastTickPos, lastTickAt = nil, 0
C_Timer.NewTicker(2, function()
    if not frame:IsShown() then return end
    local m, x, y = PlayerPos()
    local key = tostring(m) .. ":" .. (x and ("%.4f:%.4f"):format(x, y) or "-")
    if key == lastTickPos and GetTime() - lastTickAt < 20 then
        perf.skipped = perf.skipped + 1
        UpdateDock() -- cheap; the dock target can move or close
        return
    end
    lastTickPos, lastTickAt = key, GetTime()
    Refresh()
end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
for _, e in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE",
    "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "QUEST_POI_UPDATE",
    "QUEST_WATCH_UPDATE", "UNIT_QUEST_LOG_CHANGED", "ZONE_CHANGED_NEW_AREA",
    "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
}) do
    events:RegisterEvent(e)
end

events:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_REGEN_ENABLED" then
        ApplyTrackerHiding()
        if pendingRefresh then pendingRefresh = false; Refresh() else SyncUseButtons() end
        return
    end
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then
            if db and (arg1 == "Questie" or arg1 == "Blizzard_ObjectiveTracker") then
                C_Timer.After(1, ApplyTrackerHiding)
            end
            return
        end
        ReadyQuestsDB = ReadyQuestsDB or {}
        db = ReadyQuestsDB
        db.zoneQuests = nil -- data from a removed zone-progress experiment
        -- "locked" used to lock the size too: keep that for existing settings
        if db.lockSize == nil and db.locked ~= nil then db.lockSize = db.locked end
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = type(v) == "table" and {} or v end
        end
        ns:ApplyLocale(db.locale)
        if ns.Theme then ns.Theme:Init(db); ns.Theme:Apply() end
        if ns.BuildOptions and not ns.optionsCategory then ns:BuildOptions(db) end
        HomePoint()
        return
    end
    if event == "UNIT_QUEST_LOG_CHANGED" and arg1 ~= "player" then return end
    perf.events[event] = (perf.events[event] or 0) + 1
    if event == "PLAYER_ENTERING_WORLD" then allMaps = nil; ns:ResetPlaceCache() end
    if event == "PLAYER_LEVEL_UP" then ns:InvalidateRewards() end
    if event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
        RequestRefresh(false) -- rewards / header only, POIs do not move
    else
        -- quest set or place changed: unplaced quests may be searched everywhere again
        local full = event == "QUEST_ACCEPTED" or event == "QUEST_REMOVED" or event == "QUEST_TURNED_IN"
            or event == "ZONE_CHANGED_NEW_AREA" or event == "PLAYER_ENTERING_WORLD"
        RequestRefresh(true, full)
    end
end)

---------------------------------------------------------------------------
-- Commands
---------------------------------------------------------------------------
local function Toggle()
    db.shown = not db.shown
    if db.shown and db.autoHide then
        local counts = select(6, GetQuests("all"))
        if counts.all == 0 then Say(L.NONE_NOW) end
    end
    Refresh()
end

SLASH_READYQUESTS1 = "/rq"
SLASH_READYQUESTS2 = "/readyquests"
SLASH_READYQUESTS3 = "/entregar"
SLASH_READYQUESTS4 = "/mrq"
-- Copy window: the chat can't be copied, so debug output also opens here
-- (Ctrl+A, Ctrl+C) and is saved in ReadyQuestsDB.lastDebug.
local copyFrame
local function ShowCopy(text)
    if not copyFrame then
        local f = CreateFrame("Frame", "ReadyQuestsCopyFrame", UIParent, "BackdropTemplate")
        f:SetSize(620, 360)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        if f.SetBackdrop then
            f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 } })
            f:SetBackdropColor(0, 0, 0, 0.92)
        end
        if ns.Theme then ns.Theme:Skin(f, "window", 160) end
        f:EnableMouse(true)
        f:SetMovable(true)
        if MilkshaksonUI and MilkshaksonUI.Fit then MilkshaksonUI:Fit(f) end
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        local t = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("TOPLEFT", 10, -8)
        t:SetText(L.COPY_TITLE)
        local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", 0, 0)
        local sf = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 10, -28)
        sf:SetPoint("BOTTOMRIGHT", -30, 10)
        local eb = CreateFrame("EditBox", nil, sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
        eb:SetWidth(570)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        sf:SetScrollChild(eb)
        f.edit = eb
        tinsert(UISpecialFrames, "ReadyQuestsCopyFrame")
        copyFrame = f
    end
    copyFrame.edit:SetText(text)
    copyFrame:Show()
    copyFrame.edit:SetFocus()
    copyFrame.edit:HighlightText()
end

local RunSlash
SlashCmdList.READYQUESTS = function(msg)
    msg = strtrim((msg or ""):lower())
    if msg:match("^debug") then
        local lines, orig = {}, print
        print = function(...)
            local t = { ... }
            for i = 1, select("#", ...) do t[i] = tostring(t[i]) end
            lines[#lines + 1] = (table.concat(t, " "):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
            orig(...)
        end
        ns.capturing = true
        local ok, err = pcall(RunSlash, msg)
        ns.capturing = false
        print = orig
        if not ok then geterrorhandler()(err) end
        local text = table.concat(lines, "\n")
        if db then db.lastDebug = { cmd = msg, at = date and date("%Y-%m-%d %H:%M:%S") or "", text = text } end
        ShowCopy(text)
        return
    end
    RunSlash(msg)
end

RunSlash = function(msg)
    if msg == "lock" then
        db.locked = not db.locked
        Say((db.locked and L.LOCKED or L.UNLOCKED))
        Refresh()
    elseif msg == "lock size" or msg == "locksize" then
        db.lockSize = not db.lockSize
        Say((db.lockSize and L.SIZE_LOCKED or L.SIZE_UNLOCKED))
        Refresh()
    elseif msg == "min" or msg == "collapse" or msg == "recolher" then
        ToggleCollapsed()
    elseif msg == "auto" then
        db.autoHide = not db.autoHide
        Say(L.AUTOHIDE:format(db.autoHide and L.ON or L.OFF))
        Refresh()
    elseif msg == "reset" then
        db.point = nil
        db.width, db.maxHeight, db.fitHeight = WIDTH, 400, true
        dock.active, dock.userMoved = false, false
        HomePoint()
        UpdateDock()
        Say(L.RESET)
    elseif msg:match("^tab") then
        local arg = strtrim(msg:sub(4))
        local alias = { ready = "ready", prontas = "ready", progress = "progress", active = "progress",
            andamento = "progress", zone = "zone", zona = "zone", all = "all", todas = "all",
            class = "class", classe = "class", prof = "prof", profession = "prof", profissao = "prof" }
        local key = alias[arg]
        if key then
            db.tab = key
            db.shown = true
            Refresh()
        else
            Say(L.HELP_TAB)
        end
    elseif msg == "share" then
        ShareMany(true)
    elseif msg == "share all" then
        ShareMany(false)
    elseif msg == "route" then
        RouteAll(false)
    elseif msg == "route here" then
        RouteAll(true)
    elseif msg == "list" then
        local groups, total = GetReadyQuests()
        Say(L.LIST_HEADER:format(total))
        for _, g in ipairs(groups) do
            Out("|cffffd100" .. g.title .. "|r")
            for _, q in ipairs(g.quests) do
                local extra = FormatDist(q.dist)
                Out("  - " .. q.title .. (extra ~= "" and (" |cff999999(" .. extra .. ")|r") or ""))
            end
        end
    elseif msg:match("^lang") then
        local arg = strtrim(msg:sub(5))
        local available = table.concat(ns:AvailableLocales(), ", ")
        local function Name(c) return ns.Locales[c]._name end
        if arg == "" then
            Say(L.HELP3:format(available))
        elseif arg == "auto" then
            db.locale = nil
            local c = ns:ApplyLocale(nil)
            Say(L.LANG_AUTO:format(Name(c), c))
        else
            local code
            for c in pairs(ns.Locales) do
                if c:lower() == arg then code = c end
            end
            if code then
                db.locale = code
                ns:ApplyLocale(code)
                Say(L.LANG_SET:format(Name(code), code))
            else
                Say(L.LANG_UNKNOWN:format(arg, available))
            end
        end
        Refresh()
    elseif msg == "debug taxi" then
        -- what the game reports for flight points in your zone and in the zones of your quests
        local zones, seen = {}, {}
        local function Add(z) if z and not seen[z] then seen[z] = true; zones[#zones + 1] = z end end
        Add(ZoneOf(C_Map.GetBestMapForUnit("player")))
        for _, q in ipairs(CollectQuests()) do Add(q.zone) end
        print(("C_TaxiMap=%s GetTaxiNodesForMap=%s faction=%s"):format(tostring(C_TaxiMap ~= nil),
            tostring(C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap ~= nil), tostring(UnitFactionGroup("player"))))
        for _, z in ipairs(zones) do
            local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, z)
            local n = ok and type(nodes) == "table" and #nodes or -1
            print(("  zone %d %s: %d nodes"):format(z, tostring(MapName(z)), n))
            if ok and type(nodes) == "table" then
                for _, i in ipairs(nodes) do
                    print(("    #%s %s | undiscovered=%s | atlas=%s | faction=%s | state=%s"):format(tostring(i.nodeID), tostring(i.name),
                        tostring(i.isUndiscovered), tostring(i.atlasName), tostring(i.faction), tostring(i.state)))
                end
            end
            local u = ns:UndiscoveredTaxi(z)
            print(("    -> icon: %s"):format(u and (#u .. " undiscovered") or "none"))
        end
    elseif msg == "debug items" then
        if ns.QuestItems then ns.QuestItems:Debug() end   -- quest items in the bags (QuestItems.lua)
    elseif msg == "debug where" then
        -- where each quest is, per API: the game's map for it (with / without the
        -- route), its POI, the route's next step, and what ReadyQuests decided
        local pmap = C_Map.GetBestMapForUnit("player")
        print(("player map %s %s, zone %s %s"):format(tostring(pmap), tostring(MapName(pmap)), tostring(ZoneOf(pmap)), tostring(MapName(ZoneOf(pmap)))))
        local function M(m) return m and (tostring(m) .. " " .. tostring(MapName(m))) or "-" end
        local list = CollectQuests()
        local byId = {}
        for _, q in ipairs(list) do byId[q.id] = q end
        local header
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and info.isHeader then
                header = info.title
            elseif info and info.questID and info.questID > 0 then
                local id = info.questID
                local f = rawget(_G, "GetQuestUiMapID")
                local m1 = f and select(2, pcall(f, id, true))
                local m2 = f and select(2, pcall(f, id, false))
                local wm = C_QuestLog.GetNextWaypoint and select(2, pcall(C_QuestLog.GetNextWaypoint, id))
                local p = poiCache[id]
                local q = byId[id]
                print(("#%d %s | log header=%s | ready=%s | GetQuestUiMapID(true)=%s (false)=%s | POI=%s | waypoint=%s | -> zone=%s here=%s group=%s"):format(
                    id, tostring(info.title), tostring(header), tostring(IsReady(id) and true or false),
                    M(type(m1) == "number" and m1 > 0 and m1 or nil), M(type(m2) == "number" and m2 > 0 and m2 or nil),
                    p and (M(p.map) .. (" %.2f,%.2f"):format(p.x or 0, p.y or 0)) or "-", M(type(wm) == "number" and wm or nil),
                    q and M(q.zone) or "-", q and tostring(q.here) or "-", q and tostring(q.group):gsub("%z", "") or "-"))
            end
        end
    elseif msg == "debug kind" then
        -- what the game says about each quest's type (for class/profession detection)
        local header
        for i = 1, C_QuestLog.GetNumQuestLogEntries() do
            local info = C_QuestLog.GetInfo(i)
            if info and info.isHeader then
                header = info.title
            elseif info and info.questID and info.questID > 0 then
                local id = info.questID
                local tag = C_QuestLog.GetQuestTagInfo and select(2, pcall(C_QuestLog.GetQuestTagInfo, id))
                local cls = C_QuestInfoSystem and C_QuestInfoSystem.GetQuestClassification
                    and select(2, pcall(C_QuestInfoSystem.GetQuestClassification, id))
                local sort = info.questSortID or info.sortID
                print(("  #%d %s | header=%s | tag=%s/%s type=%s | class=%s | sort=%s | freq=%s"):format(id, tostring(info.title),
                    tostring(header), type(tag) == "table" and tostring(tag.tagID) or "-", type(tag) == "table" and tostring(tag.tagName) or "-",
                    type(tag) == "table" and tostring(tag.worldQuestType) or "-", tostring(cls), tostring(sort), tostring(info.frequency)))
            end
        end
    elseif msg == "debug perf" then
        local secs = math.max(1, GetTime() - perf.since)
        Say(("ReadyQuests %s, last %d s, map %s"):format(
            tostring(C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"),
            secs, tostring(C_Map.GetBestMapForUnit("player"))))
        local ev = {}
        for e, n in pairs(perf.events) do ev[#ev + 1] = { e, n } end
        table.sort(ev, function(a, b) return a[2] > b[2] end)
        for _, e in ipairs(ev) do Say(("  event %s: %d (%.1f/min)"):format(e[1], e[2], e[2] * 60 / secs)) end
        local function line(name, t)
            Say(("  %s: %d x, total %.1f ms, avg %.2f ms, max %.1f ms%s"):format(name, t.n, t.ms,
                t.n > 0 and t.ms / t.n or 0, t.max, t.maps and (", maps " .. t.maps) or ""))
        end
        line("refresh", perf.refresh)
        line("POI quick", perf.quick)
        line("POI full", perf.full)
        line("Shortest Path routes", perf.spf)
        if ns.rewardPerf then
            line("rewards read", ns.rewardPerf)
            Say(("  rewards still loading after a read: %d"):format(ns.rewardPerf.loading))
        end
        local cached, missing = 0, 0
        for _ in pairs(poiCache) do cached = cached + 1 end
        for _ in pairs(poiMissing) do missing = missing + 1 end
        Say(("  idle ticks skipped %d, POIs %d, quests on no map %d, all maps %d"):format(
            perf.skipped, cached, missing, #(allMaps or {})))
        ResetPerf()
    elseif msg == "debug partners" then
        for _, l in ipairs(ns.PartnersDebug and ns:PartnersDebug() or {}) do Say(l) end
    elseif msg == "partners" then
        db.partners = not db.partners
        if ns.PartnersToggled then ns:PartnersToggled() end
        Say((db.partners and L.PARTNERS_ON or L.PARTNERS_OFF))
    elseif msg == "debug" then
        local pmap = C_Map.GetBestMapForUnit("player")
        local pinfo = pmap and C_Map.GetMapInfo(pmap)
        local inInst, instType = IsInInstance()
        Say(("player map %s (%s, type %s), instance: %s %s, EJ: %s"):format(
            tostring(pmap), pinfo and pinfo.name or "?", pinfo and tostring(pinfo.mapType) or "?",
            tostring(inInst), tostring(instType), tostring(EJ_GetInstanceForMap ~= nil)))
        Say(("options: shown=%s autoHide=%s locked=%s rewards=%s place=%s chain=%s locale=%s"):format(
            tostring(db.shown), tostring(db.autoHide), tostring(db.locked) .. "/size " .. tostring(db.lockSize), tostring(db.showRewards),
            tostring(db.showPlace), tostring(db.showChain), tostring(db.locale)))
        for _, t in ipairs(TRACKERS) do
            local name = t[1]
            local f = _G[name]
            if f then
                Say(("%s: shown=%s alpha=%.1f protected=%s hiddenByUs=%s"):format(name,
                    tostring(f:IsShown()), f:GetAlpha() or -1, tostring(f.IsProtected and f:IsProtected()),
                    tostring(hiddenByUs[f] or false)))
            end
        end
        Say(("hideQuestie=%s hideBlizzard=%s hideQuestMaster=%s hideEllesmere=%s maxQuests=%s"):format(tostring(db.hideQuestie),
            tostring(db.hideBlizzard), tostring(db.hideQuestMaster), tostring(db.hideEllesmere), tostring(MaxQuests())))
        local pm = C_Map.GetBestMapForUnit("player")
        local iname, itype, _, _, _, _, _, iid = GetInstanceInfo()
        Say(("instance: name=%s type=%s id=%s | EJ(playerMap)=%s | zoneOf=%s %s"):format(
            tostring(iname), tostring(itype), tostring(iid), tostring(EJInstance(pm)),
            tostring(ZoneOf(pm)), tostring(MapName(ZoneOf(pm)))))
        local groups = GetQuests("all")
        for _, g in ipairs(groups) do
            for _, q in ipairs(g.quests) do
                print(("  [%s] #%d %s | header=%s | map=%s %s (listed on %s) EJ=%s | place=%s | here=%s inst=%s | dist=%s | chain=%s"):format(
                    g.title, q.id, q.title, tostring(q.header), tostring(q.map), tostring(MapName(q.map)), tostring(poiCache[q.id] and poiCache[q.id].listedOn),
                    tostring(EJInstance(q.map)), tostring(q.placeName), tostring(q.here), tostring(q.inInstance),
                    q.dist and ("%.0f"):format(q.dist) or "nil",
                    q.chain and (q.chain.pos .. "/" .. q.chain.total .. " " .. tostring(q.chain.source)) or "-"))
            end
        end
        groups = GetReadyQuests()
        for _, g in ipairs(groups) do
            for _, q in ipairs(g.quests) do
                local mi = q.map and C_Map.GetMapInfo(q.map)
                local child
                if q.map and q.x and C_Map.GetMapInfoAtPosition then
                    local ok, c = pcall(C_Map.GetMapInfoAtPosition, q.map, q.x, q.y)
                    child = ok and c or nil
                end
                print(("  #%d %s | map %s %s (type %s) @ %s,%s | at-pos: %s (type %s) | place=%s | qtype=%s/%s | chain=%s"):format(
                    q.id, q.title, tostring(q.map), mi and mi.name or "-", mi and tostring(mi.mapType) or "-",
                    q.x and ("%.2f"):format(q.x) or "-", q.y and ("%.2f"):format(q.y) or "-",
                    child and child.name or "-", child and tostring(child.mapType) or "-",
                    tostring(q.place), tostring(q.qtype), tostring(q.qtypeName),
                    q.chain and (q.chain.pos .. "/" .. q.chain.total) or "-"))
            end
        end
    elseif msg == "config" or msg == "options" or msg == "opcoes" then
        ns:OpenOptions()
    elseif msg == "help" then
        Say(L.HELP1)
        Say(L.HELP2)
        Say(L.HELP4)
        Say(L.HELP_TAB)
        Say(L.HELP_SHARE)
        Say(L.HELP_PARTNERS)
        Say(L.HELP_MIN)
        Say(L.HELP_CONFIG)
        Say(L.HELP3:format(table.concat(ns:AvailableLocales(), ", ")))
    else
        Toggle()
    end
end

function ReadyQuests_OnAddonCompartmentClick(_, button)
    if button == "RightButton" then ns:OpenOptions() else Toggle() end
end
