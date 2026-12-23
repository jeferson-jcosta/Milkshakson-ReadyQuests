-- LFG menu of a quest (right click > LFG): post the quest (link + what is
-- still missing) in the group, in a chat channel you have joined, in General
-- and Local Defense at once, or say it; look for more players; open the game's
-- Group Finder with the text to copy; or list yourself in the Group Finder
-- (Quests & Zones) with the quest. Every action comes from your own click (a
-- hardware event, as the game requires for public channels and listings);
-- nothing is ever sent by itself.
--
-- The quest name goes in the game client's language (the quest link); on a
-- client that is not English, the English name is added for players of other
-- languages: it comes from the optional QuestieDB (its base, untranslated
-- name), only when that addon is loaded. Without it, only the client's name.
local _, ns = ...
local LFG = {}
ns.LFG = LFG

local function L() return ns.L end
local function Say(t) if ns.Say then ns.Say(t) else print(t) end end

local COOLDOWN = 30
local QUESTS_CATEGORY = 116      -- the Group Finder's "Quests & Zones" (Blizzard_LFGVanilla_Listing.lua)
local last = {}

---------------------------------------------------------------------------
-- The English quest name (optional QuestieDB)
---------------------------------------------------------------------------
local qdb
local function QuestDB()
    if qdb ~= nil then return qdb or nil end
    qdb = false
    local get = rawget(_G, "GetLibQuestieDB")
    if type(get) == "function" then
        for _, contract in ipairs({ 7, 6, 5 }) do
            local ok, lib = pcall(get, contract, "Milkshakson-ReadyQuests")
            if ok and type(lib) == "table" then qdb = lib; break end
        end
    end
    if not qdb and type(rawget(_G, "LibQuestieDB")) == "table" then qdb = rawget(_G, "LibQuestieDB") end
    return qdb or nil
end

local function IsEnglishClient()
    local loc = GetLocale and GetLocale() or "enUS"
    return loc == "enUS" or loc == "enGB"
end

-- The quest's English name, or nil (English client, no QuestieDB, unknown quest,
-- or the same name as the client's)
function LFG.EnglishName(id, localName)
    if IsEnglishClient() then return nil end
    local lib = QuestDB()
    local Q = lib and lib.Quest
    if not (Q and type(Q.GetRaw) == "function") then return nil end
    local ok, name = pcall(Q.GetRaw, id, "name")
    if not ok or type(name) ~= "string" or name == "" then return nil end
    if localName and name:lower() == localName:lower() then return nil end
    return name
end

---------------------------------------------------------------------------
-- Messages
---------------------------------------------------------------------------
local function Title(q)
    local t = q.title
    if (not t or t == "") and C_QuestLog and C_QuestLog.GetTitleForQuestID then t = C_QuestLog.GetTitleForQuestID(q.id) end
    return t or "?"
end

-- link (or [Title] when plain) + " / [English name]" when there is one
local function QuestText(q, plain)
    local title = Title(q)
    local s = (not plain and GetQuestLink and GetQuestLink(q.id)) or ("[" .. title .. "]")
    local en = LFG.EnglishName(q.id, title)
    if en then s = s .. " / [" .. en .. "]" end
    return s
end

local function Cut(msg)
    if #msg > 255 then msg = msg:sub(1, 252) .. "..." end
    return msg
end

function LFG.HelpMessage(q, plain)
    local msg = L().HELP_MSG:format(QuestText(q, plain))
    local missing = {}
    for _, o in ipairs((ns.Objectives and ns.Objectives(q.id)) or {}) do
        if not o.finished then missing[#missing + 1] = o.text end
    end
    if #missing > 0 then msg = msg .. " - " .. table.concat(missing, ", ") end
    return Cut(msg)
end

local function GroupSize()
    local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
    local max = (IsInRaid and IsInRaid()) and 40 or 5
    return math.max(n, 1), max
end

function LFG.LFMMessage(q)
    local n, max = GroupSize()
    return Cut(L().LFM_MSG:format(QuestText(q), n, max))
end

---------------------------------------------------------------------------
-- Channels
---------------------------------------------------------------------------
-- General and Local Defense by name (the client's language)
local GENERAL = { general = true, geral = true, allgemein = true, ["général"] = true, generale = true }
local DEFENSE = { localdefense = true, defesalocal = true, defensalocal = true, lokaleverteidigung = true, ["défenselocale"] = true }

function LFG.Joined()
    local out = {}
    if not GetChannelList then return out end
    local list = { GetChannelList() }
    -- id, name, disabled triples (older clients: id, name pairs)
    local stride = (type(list[3]) == "boolean") and 3 or 2
    for i = 1, #list, stride do
        local id, name, disabled = list[i], list[i + 1], stride == 3 and list[i + 2]
        if type(id) == "number" and type(name) == "string" and not disabled
            and name:lower() ~= (ns.PARTNER_CHANNEL or ""):lower() then
            local key = ((name:match("^(.-) %- ") or name):lower():gsub("%s", ""))
            out[#out + 1] = { id = id, name = name, general = GENERAL[key], defense = DEFENSE[key] }
        end
    end
    return out
end

local function Send(msg, chatType, channel)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    return pcall(send, msg, chatType, nil, channel)
end

local function Cooling(key)
    local now = GetTime()
    if last[key] and now - last[key] < COOLDOWN then
        Say(L().HELP_WAIT:format(math.ceil(COOLDOWN - (now - last[key]))))
        return true
    end
    last[key] = now
    return false
end

function LFG:Ask(q, chatType, channel, lfm)
    if Cooling((lfm and "lfm:" or "") .. chatType .. (channel or "")) then return end
    Send(lfm and LFG.LFMMessage(q) or LFG.HelpMessage(q), chatType, channel)
end

-- General and Local Defense with one click
function LFG:AskGeneralDefense(q, lfm)
    if Cooling((lfm and "lfm:" or "") .. "gendef") then return end
    local msg = lfm and LFG.LFMMessage(q) or LFG.HelpMessage(q)
    local sent = 0
    for _, c in ipairs(LFG.Joined()) do
        if c.general or c.defense then
            if Send(msg, "CHANNEL", c.id) then sent = sent + 1 end
        end
    end
    if sent == 0 then Say(L().LFG_NO_GENDEF) end
end

---------------------------------------------------------------------------
-- The game's Group Finder
---------------------------------------------------------------------------
local function Log(t)
    if type(ReadyQuestsDB) == "table" then t.t = time and time() or 0; ReadyQuestsDB.lastLFG = t end
end

-- Opens the Group Finder on its listing tab, and the text to copy into its details
function LFG:OpenFinder(q)
    if InCombatLockdown and InCombatLockdown() then Say(L().LFG_COMBAT) return end
    if not rawget(_G, "LFGVanilla_ToggleFrame") and GroupFinderVanillaStyle_LoadUI then pcall(GroupFinderVanillaStyle_LoadUI) end
    local toggle = rawget(_G, "LFGVanilla_ToggleFrame")
    local frame = rawget(_G, "LFGParentFrame")
    if toggle then
        if not (frame and frame:IsShown()) then pcall(toggle, 1) end   -- 1 = the listing tab
    else
        Say(L().LFG_NO_FINDER)
    end
    if ns.ShowCopy then ns.ShowCopy(LFG.HelpMessage(q, true), L().LFG_COPY_TITLE) end
end

-- Lists you (or your group) in the Group Finder, Quests & Zones, with this
-- quest: the game's own listing call, from your click. Every zone of the
-- category is ticked, as the game's Create Listing does.
function LFG:List(q)
    if InCombatLockdown and InCombatLockdown() then Say(L().LFG_COMBAT) return end
    local api = C_LFGList
    if not (api and api.CreateListing and api.GetAvailableActivities) then
        Log({ step = "api", CreateListing = tostring(api and api.CreateListing ~= nil), GetAvailableActivities = tostring(api and api.GetAvailableActivities ~= nil) })
        Say(L().LFG_NO_FINDER) return
    end
    local ok, acts = pcall(api.GetAvailableActivities, QUESTS_CATEGORY)
    if not ok or type(acts) ~= "table" or #acts == 0 then
        Log({ step = "activities", ok = ok, n = type(acts) == "table" and #acts or -1 })
        Say(L().LFG_NO_FINDER) return
    end
    local active = api.HasActiveEntryInfo and api.HasActiveEntryInfo()
    local fn = (active and api.UpdateListing) or api.CreateListing
    -- 1st: with the quest. In game (2026-12-23) the server answered false to it:
    -- the game's own Create Listing never sends a questID. 2nd, in the same
    -- click: exactly what the game's own listing sends (zones only); the quest
    -- text then goes in the details by hand (copy window).
    local ok2, res = pcall(fn, { activityIDs = acts, questID = q.id, newPlayerFriendly = false })
    local withQuest = ok2 and res ~= false
    local ok3, res3
    if not withQuest then ok3, res3 = pcall(fn, { activityIDs = acts, newPlayerFriendly = false }) end
    local plain = not withQuest and ok3 and res3 ~= false
    Log({ step = active and "update" or "create", ok = ok2, res = tostring(res), ok2 = tostring(ok3), res2 = tostring(res3),
        n = #acts, quest = q.id, active = api.HasActiveEntryInfo and tostring(api.HasActiveEntryInfo()) or "?" })
    if withQuest then
        Say(L().LFG_LISTED:format(QuestText(q)))
    elseif plain then
        Say(L().LFG_LISTED_ZONES)
        if ns.ShowCopy then ns.ShowCopy(LFG.HelpMessage(q, true), L().LFG_COPY_TITLE) end
    else
        Say(L().LFG_REFUSED)
    end
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------
function LFG:Menu(root, q)
    local Lx = L()
    local sub = root:CreateButton(Lx.MENU_HELP)
    if IsInGroup and IsInGroup() then
        local kind = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
        sub:CreateButton(kind == "RAID" and Lx.MENU_HELP_RAID or Lx.MENU_HELP_PARTY, function() LFG:Ask(q, kind) end)
    end
    local chans = LFG.Joined()
    local gd = false
    for _, c in ipairs(chans) do if c.general or c.defense then gd = true end end
    if gd then sub:CreateButton(Lx.MENU_GENDEF, function() LFG:AskGeneralDefense(q) end) end
    for _, c in ipairs(chans) do
        sub:CreateButton(("%d. %s"):format(c.id, c.name), function() LFG:Ask(q, "CHANNEL", c.id) end)
    end
    sub:CreateButton(Lx.MENU_HELP_SAY, function() LFG:Ask(q, "SAY") end)
    if sub.CreateDivider then sub:CreateDivider() end
    sub:CreateButton(Lx.MENU_FINDER, function() LFG:OpenFinder(q) end)
    sub:CreateButton(Lx.MENU_LIST, function() LFG:List(q) end)

    -- In a group that still has room: look for more players
    if IsInGroup and IsInGroup() then
        local n, max = GroupSize()
        if n < max then
            local lfm = root:CreateButton(Lx.MENU_LFM:format(n, max))
            if gd then lfm:CreateButton(Lx.MENU_GENDEF, function() LFG:AskGeneralDefense(q, true) end) end
            for _, c in ipairs(chans) do
                lfm:CreateButton(("%d. %s"):format(c.id, c.name), function() LFG:Ask(q, "CHANNEL", c.id, true) end)
            end
            lfm:CreateButton(Lx.MENU_HELP_SAY, function() LFG:Ask(q, "SAY", nil, true) end)
        end
    end
end

---------------------------------------------------------------------------
-- /rq debug lfg (Options > Diagnostics): what the game and QuestieDB answer
---------------------------------------------------------------------------
function LFG:Debug()
    local get = rawget(_G, "GetLibQuestieDB")
    print(("locale=%s GetLibQuestieDB=%s LibQuestieDB=%s"):format(tostring(GetLocale and GetLocale()), type(get), type(rawget(_G, "LibQuestieDB"))))
    if type(get) == "function" then
        for _, c in ipairs({ 7, 6, 5 }) do
            local ok, lib, msg = pcall(get, c, "Milkshakson-ReadyQuests")
            print(("  contract %d: ok=%s lib=%s msg=%s Quest=%s"):format(c, tostring(ok), type(lib), tostring(msg),
                type(type(lib) == "table" and lib.Quest)))
        end
    end
    local lib = QuestDB()
    local Q = lib and lib.Quest
    local n = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()) or 0
    for i = 1, n do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID then
            local raw, got, ex = "-", "-", "-"
            if Q then
                local ok1, a = pcall(Q.GetRaw, info.questID, "name"); raw = ok1 and tostring(a) or ("ERR " .. tostring(a))
                if Q.Get then local ok2, b = pcall(Q.Get, info.questID, "name"); got = ok2 and tostring(b) or ("ERR " .. tostring(b)) end
                if Q.Exists then local ok3, c = pcall(Q.Exists, info.questID); ex = tostring(ok3 and c) end
            end
            print(("  #%d %s | exists=%s raw=%s get=%s -> EN=%s"):format(info.questID, tostring(info.title), ex, raw, got,
                tostring(LFG.EnglishName(info.questID, info.title))))
        end
    end
    local api = C_LFGList
    print(("C_LFGList=%s CreateListing=%s UpdateListing=%s GetAvailableActivities=%s HasActiveEntryInfo=%s"):format(
        type(api), tostring(api and api.CreateListing ~= nil), tostring(api and api.UpdateListing ~= nil),
        tostring(api and api.GetAvailableActivities ~= nil), tostring(api and api.HasActiveEntryInfo and api.HasActiveEntryInfo())))
    if api and api.GetAvailableCategories then
        local ok, cats = pcall(api.GetAvailableCategories)
        print("  categories: " .. (ok and type(cats) == "table" and table.concat(cats, ", ") or tostring(cats)))
    end
    if api and api.GetAvailableActivities then
        local ok, acts = pcall(api.GetAvailableActivities, QUESTS_CATEGORY)
        print(("  Quests & Zones (%d) activities: %s"):format(QUESTS_CATEGORY, ok and type(acts) == "table" and #acts or tostring(acts)))
    end
    print(("LFGVanilla_ToggleFrame=%s GroupFinderVanillaStyle_LoadUI=%s"):format(type(rawget(_G, "LFGVanilla_ToggleFrame")),
        type(rawget(_G, "GroupFinderVanillaStyle_LoadUI"))))
    local l = type(ReadyQuestsDB) == "table" and ReadyQuestsDB.lastLFG
    if l then
        local t = {}
        for k, v in pairs(l) do t[#t + 1] = k .. "=" .. tostring(v) end
        table.sort(t)
        print("last listing: " .. table.concat(t, " "))
    else
        print("last listing: none")
    end
end
