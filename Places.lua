-- Where a quest is done / turned in when the GAME gives no spot for it.
--
-- The game's own answer always comes first and is never overridden: the quest's
-- pin, the game's map for it, and (dungeon quests) a log header that is the name
-- of a dungeon (ns:WhereToDo). Only when all of them are silent is the optional
-- QuestieDB asked (user 2026-12-27: Alas, Andorhal under "Unknown location"),
-- and only by ID: the quest's unfinished objectives -> the creature, object or
-- item source -> the zones it is in. Never from the quest text (it often names
-- the turn-in place) nor from a log header that is a zone (only a category).
-- Zone names come from the game (its language). No answer -> unknown, not guessed.
local _, ns = ...
local P = {}
ns.Places = P

local MAX_SOURCES = 60      -- an item dropped by more creatures than this is from "everywhere"
local MAX_NAMES = 3         -- more places than this: "several places", without a list

local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, ...)
    if ok and not (issecretvalue and issecretvalue(v)) then return v end
end

---------------------------------------------------------------------------
-- QuestieDB: zones
---------------------------------------------------------------------------
-- its area tables are kept as text: "[25] = 46, -- ..."
local function Pairs(t, into)
    if type(t) == "table" then
        for k, v in pairs(t) do into[k] = v end
    elseif type(t) == "string" then
        for k, v in t:gmatch("%[(%d+)%]%s*=%s*(%d+)") do into[tonumber(k)] = tonumber(v) end
    end
end

local Z  -- { sub, map, dungeon, alias, alts, inst } (false: not available)
local function Zones()
    if Z ~= nil then return Z or nil end
    Z = false
    local lib = ns.QuestDB and ns.QuestDB()
    local db = lib and lib.Support and Call(lib.Support.Get, "ZoneDB")
    local p = type(db) == "table" and db.private
    if type(p) ~= "table" or type(p.dungeons) ~= "table" then return nil end
    local t = { sub = {}, map = {}, dungeon = p.dungeons, alias = {}, alts = {}, inst = db.instanceIdToAreaId or {} }
    Pairs(p.subZoneToParentZone, t.sub); Pairs(p.subZoneToParentZoneOverride, t.sub)
    Pairs(p.areaIdToUiMapId, t.map); Pairs(p.areaIdToUiMapIdOverride, t.map)
    for id, d in pairs(p.dungeons) do
        for _, a in ipairs(type(d[2]) == "table" and d[2] or {}) do
            t.alias[a] = id
            t.alts[id] = t.alts[id] or {}
            table.insert(t.alts[id], a)
        end
    end
    Z = t
    return t
end

-- a sub-zone or dungeon wing -> its zone / dungeon (10000-10999: QuestieDB's own
-- ids for wings, not the game's)
local function Norm(z, id)
    for _ = 1, 5 do
        local up = z.alias[id]
        if not up and (not z.dungeon[id] or (id >= 10000 and id < 11000)) then up = z.sub[id] end
        if not up or up == id then break end
        id = up
    end
    return id
end

-- the zone's names in the game's language: the one to show first
local function Names(z, id)
    local t = {}
    local function add(n) if type(n) == "string" and n ~= "" then t[#t + 1] = n end end
    if not z.dungeon[id] and z.map[id] then
        local info = Call(C_Map.GetMapInfo, z.map[id])
        add(info and info.name)
    end
    add(Call(C_Map.GetAreaInfo, id))
    for _, a in ipairs(z.alts[id] or {}) do if a < 10000 then add(Call(C_Map.GetAreaInfo, a)) end end
    return t
end

---------------------------------------------------------------------------
-- QuestieDB: where a creature / object / item is -> set of zones, or nil
---------------------------------------------------------------------------
local function Spawns(lib, z, kind, id, set)
    local e = lib[kind]
    local s = e and Call(e.Get, id, "spawns")
    local any = false
    if type(s) == "table" then
        for area in pairs(s) do
            if type(area) == "number" and area > 0 then set[Norm(z, area)] = true; any = true end
        end
    end
    if not any then
        local area = e and Call(e.Get, id, "zoneID")
        if type(area) == "number" and area > 0 then set[Norm(z, area)] = true end
    end
end

local function ItemZones(lib, z, id, set, depth)
    local I = lib.Item
    if not I then return true end
    for _, src in ipairs({ { "npcDrops", "Npc" }, { "vendors", "Npc" }, { "objectDrops", "Object" } }) do
        local list = Call(I.Get, id, src[1])
        if type(list) == "table" then
            if #list > MAX_SOURCES then return false end
            for _, e in ipairs(list) do Spawns(lib, z, src[2], e, set) end
        end
    end
    local boxes = depth < 2 and Call(I.Get, id, "itemDrops")
    if type(boxes) == "table" then
        for _, b in ipairs(boxes) do if not ItemZones(lib, z, b, set, depth + 1) then return false end end
    end
    return true
end

local function OrNil(set) return next(set) and set or nil end

-- a quest's objectives: { { kind, name = function, zones = set | nil }, ... } (kept per quest)
local quests = {}
local function Objectives(lib, z, id)
    if quests[id] then return quests[id] end
    local o = Call(lib.Quest.Get, id, "objectives")
    local list = {}
    if type(o) == "table" then
        for _, k in ipairs({ { 1, "monster", "Npc" }, { 2, "object", "Object" } }) do
            for _, e in ipairs(type(o[k[1]]) == "table" and o[k[1]] or {}) do
                local set = {}
                Spawns(lib, z, k[3], e[1], set)
                list[#list + 1] = { kind = k[2], id = e[1], db = k[3], zones = OrNil(set) }
            end
        end
        for _, e in ipairs(type(o[3]) == "table" and o[3] or {}) do
            local set = {}
            local ok = ItemZones(lib, z, e[1], set, 0)
            list[#list + 1] = { kind = "item", id = e[1], zones = ok and OrNil(set) or nil }
        end
        for _, e in ipairs(type(o[5]) == "table" and o[5] or {}) do -- one credit for several creatures
            local set = {}
            for _, npc in ipairs(type(e[1]) == "table" and e[1] or {}) do Spawns(lib, z, "Npc", npc, set) end
            list[#list + 1] = { kind = "monster", zones = OrNil(set) }
        end
    end
    local trig = Call(lib.Quest.Get, id, "triggerEnd")  -- a place to reach
    if type(trig) == "table" and type(trig[2]) == "table" then
        local set = {}
        for area in pairs(trig[2]) do if type(area) == "number" and area > 0 then set[Norm(z, area)] = true end end
        list[#list + 1] = { kind = "event", zones = OrNil(set) }
    end
    quests[id] = list
    return list
end

local function ObjName(lib, e)
    if e.kind == "item" then return Call(C_Item and C_Item.GetItemNameByID, e.id) end
    return e.db and Call(lib[e.db].Get, e.id, "name")
end

-- Is this objective already done? The game's line that names it, or the n-th
-- line of its kind when both sides have as many. Not sure -> not done.
local function Finished(lib, e, list, lines)
    if not lines or #lines == 0 then return false end
    local name = ObjName(lib, e)
    if type(name) == "string" and name ~= "" then
        for _, l in ipairs(lines) do
            if l.text and l.text:find(name, 1, true) then return l.finished end
        end
    end
    local mine, n, theirs = 0, 0, {}
    for _, x in ipairs(list) do
        if x.kind == e.kind then n = n + 1; if x == e then mine = n end end
    end
    for _, l in ipairs(lines) do if l.type == e.kind then theirs[#theirs + 1] = l end end
    if #theirs == n and theirs[mine] then return theirs[mine].finished end
    return false
end

local function Lines(id)
    local list = Call(C_QuestLog.GetQuestObjectives, id)
    return type(list) == "table" and list or {}
end

---------------------------------------------------------------------------
-- The answer: { zones = { id... }, name =, map = zone uiMapID (open world only),
-- several = true (more than one place), names = { ... } } or nil (not known)
---------------------------------------------------------------------------
local function Answer(z, ids, header, all)
    -- the log header agrees with one of the possible places: that one
    if not all and #ids > 1 then
        for _, id in ipairs(ids) do
            for _, n in ipairs(Names(z, id)) do if n == header then ids = { id }; break end end
            if #ids == 1 then break end
        end
    end
    local a = { zones = ids, names = {} }
    for _, id in ipairs(ids) do
        local names = Names(z, id)
        local show = names[1]
        for _, n in ipairs(names) do if n == header then show = n end end -- the name the log uses
        if not show then return nil end
        a.names[#a.names + 1] = show
    end
    table.sort(a.names)
    a.several = #ids > 1
    a.name = #ids <= MAX_NAMES and table.concat(a.names, ", ") or nil
    if #ids == 1 and not z.dungeon[ids[1]] then a.map = z.map[ids[1]] end
    a.dungeon = #ids == 1 and z.dungeon[ids[1]] ~= nil
    return a
end

local function Keys(set)
    local t = {}
    for id in pairs(set) do t[#t + 1] = id end
    table.sort(t)
    return t
end

local function Turnin(lib, z, id)
    local f = Call(lib.Quest.Get, id, "finishedBy")
    local set = {}
    if type(f) == "table" then
        for _, n in ipairs(type(f[1]) == "table" and f[1] or {}) do Spawns(lib, z, "Npc", n, set) end
        for _, n in ipairs(type(f[2]) == "table" and f[2] or {}) do Spawns(lib, z, "Object", n, set) end
    end
    return set
end

local function Find(id, header, ready)
    local lib, z = ns.QuestDB and ns.QuestDB(), Zones()
    if not (lib and z and lib.Quest and lib.Quest.Get and Call(lib.Quest.Exists, id)) then return nil end
    local lines = Lines(id)
    if ready then -- where it is turned in (never shown as the place of a quest in progress)
        local ids = Keys(Turnin(lib, z, id))
        return #ids > 0 and Answer(z, ids, header) or nil
    end
    local list, common, union = Objectives(lib, z, id), nil, {}
    for _, e in ipairs(list) do
        if e.zones and not Finished(lib, e, list, lines) then
            if not common then
                common = {}
                for k in pairs(e.zones) do common[k] = true end
            else
                for k in pairs(common) do if not e.zones[k] then common[k] = nil end end
            end
            -- places you must go to (an objective found in one place only)
            local k = next(e.zones)
            if next(e.zones, k) == nil then union[k] = true end
        end
    end
    if not common then return nil end
    if next(common) then return Answer(z, Keys(common), header) end
    -- the objectives are in different places
    local ids = Keys(union)
    if #ids == 0 then return nil end
    local a = Answer(z, ids, header, true)
    if a then a.several = true end
    return a
end

-- kept until the quest changes (an objective done, ready)
local cache = {}
function P:Where(id, header, ready)
    local key = { ready and "R" or "P", tostring(header) }
    for _, l in ipairs(Lines(id)) do key[#key + 1] = (l.finished and "1" or "0") .. (l.text and l.text ~= "" and "t" or "") end
    key = table.concat(key, "|")
    local c = cache[id]
    if c and c.key == key then return c.a or nil end
    local ok, a = pcall(Find, id, header, ready)
    cache[id] = { key = key, a = ok and a or false }
    return ok and a or nil
end

-- Is the quest done in the instance you are in? true / false, nil: not known.
function P:InInstance(id, header, name)
    local a = P:Where(id, header, false)
    if not a then return nil end
    local z = Zones()
    local iid = GetInstanceInfo and select(8, GetInstanceInfo())
    local area = type(iid) == "number" and z.inst[iid]
    area = area and Norm(z, area)
    for _, k in ipairs(a.zones) do
        if k == area then return true end
        for _, n in ipairs(Names(z, k)) do if n == name then return true end end
    end
    return false
end
