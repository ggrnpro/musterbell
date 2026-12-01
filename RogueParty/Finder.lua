local addon, ns = ...

local Finder = {}
ns.Finder = Finder

local messages = {
    open = {"Open the ForeverLFG group search tab.", "Откройте вкладку поиска групп ForeverLFG."},
    dungeon = {"Choose a dungeon category in ForeverLFG.", "Выберите категорию подземелий в ForeverLFG."},
    activities = {"Could not read the dungeon list. Check the selected category.",
        "Не удалось прочитать список подземелий. Проверьте выбранную категорию."},
    languages = {"Choose a search language in ForeverLFG.", "Выберите язык поиска в ForeverLFG."},
    combat = {"Group search resumes after combat.", "Поиск групп доступен после выхода из боя."},
    pending = {"Waiting for ForeverLFG search results.", "Ждём результаты поиска ForeverLFG."},
    refresh = {"Click Refresh in ForeverLFG to search with the current filters.",
        "Нажмите «Обновить» в ForeverLFG, чтобы получить результаты для текущих настроек."},
    failed = {"ForeverLFG did not receive results. Click Refresh to try again.",
        "ForeverLFG не получил результаты. Повторите «Обновить»."},
    busy = {"Wait a few seconds, then click Refresh in ForeverLFG.",
        "Подождите несколько секунд и нажмите «Обновить» в ForeverLFG."},
    overlap = {"Searches overlapped. Wait for the results, then click Refresh.",
        "Запросы поиска пересеклись. Дождитесь ответов и нажмите «Обновить»."},
    data = {"The group list is temporarily unavailable. Click Refresh in ForeverLFG.",
        "Список групп временно недоступен. Нажмите «Обновить» в ForeverLFG."},
    profile = {"Could not read your class or search role. Check the Musterbell settings.",
        "Не удалось определить ваш класс или роль для поиска. Проверьте настройки Musterbell."},
}

local function message(key)
    local options = messages[key]
    return ns.T(options[1], options[2])
end

local search, confirmed, outcome
local sequence = 0
local hookInstalled, clicking, blocked = false, false, false
local activityDropdown
local requestTimeout = 30

local function plain(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

local function field(value, key)
    if type(plain(value)) == "table" then return plain(value[key]) end
end

local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, first, second = pcall(fn, ...)
    if ok then return plain(first), plain(second) end
end

local function number(value)
    if type(value) == "number" and value >= 0 and value < math.huge and value == math.floor(value) then
        return value
    end
end

local function nonempty(value)
    if type(value) == "string" and value:find("%S") then return value end
end

function Finder.BrowseFrame()
    return LFGBrowseFrame
end

function Finder.RefreshButton()
    local button = ForeverLFGRefreshButton
    if button and read(button.IsVisible, button) then return button end
    local browse = Finder.BrowseFrame()
    return browse and browse.RefreshButton
end

local function activityKey(category, ids)
    if not number(plain(category)) or category == 0 or type(plain(ids)) ~= "table" then return nil end
    local ordered = {}
    for i = 1, #ids do
        local id = number(field(ids, i))
        if not id or id == 0 then return nil end
        ordered[i] = id
    end
    if #ordered == 0 then return nil end
    table.sort(ordered)
    return category .. ":" .. table.concat(ordered, ",")
end

local function languageKey(filter)
    if type(filter) == "nil" then return "default" end
    if type(plain(filter)) ~= "table" then return nil end
    local codes = {}
    for code, selected in pairs(filter) do
        if type(plain(code)) ~= "string" or type(plain(selected)) ~= "boolean" then return nil end
        if selected then codes[#codes + 1] = code:lower() end
    end
    table.sort(codes)
    return table.concat(codes, ",")
end

local function selectedLanguage()
    local settings = field(ForeverLFGProbeDB, "settings")
    local mode = field(settings, "language")
    if mode == nil then
        mode = (ForeverLFGProbeDB or ForeverLFGRefreshButton) and "all" or "default"
    end
    if type(mode) ~= "string" or mode == "" then return nil end
    mode = mode:lower()
    if mode == "default" then return mode end
    if mode ~= "all" then
        local filter = {}
        for code in mode:gmatch("[^,]+") do filter[code] = true end
        local key = next(filter) and languageKey(filter) or nil
        local explicit = key and key:match("^%a%a%a%a$") and key:sub(1, 2) .. key:sub(3, 4):upper()
        return key, explicit
    end
    local api = C_LFGList
    local codes = read(api and api.GetAvailableLanguageSearchFilter)
    if type(codes) ~= "table" then return nil end
    local filter = {}
    for i = 1, #codes do
        local code = nonempty(field(codes, i))
        if code then filter[code] = true end
    end
    return next(filter) and languageKey(filter) or nil
end

local function browseVisible()
    local browse = Finder.BrowseFrame()
    local navigation = ForeverLFG and ForeverLFG.Navigation
    return browse and read(browse.IsVisible, browse)
        and not (navigation and read(navigation.IsActive, navigation))
end

local function selection()
    local browse = Finder.BrowseFrame()
    if not browse then return nil, message("open") end
    local dropdown = browse.CategoryDropdown
    local category = read(dropdown and dropdown.GetValue, dropdown)
    if not number(category) or category == 0 then return nil, message("dungeon") end
    local selector = browse.ActivityDropdown
    local ids = selector and plain(selector.selectedValues)
    if type(ids) == "table" and #ids == 0 then
        ids = read(LFGUtil_GetFilteredActivities, category)
    end
    local key = activityKey(category, ids)
    if not key then return nil, message("activities") end
    local language, explicitLanguage = selectedLanguage()
    if not language then return nil, message("languages") end
    return {key = key .. "/" .. language, category = category, ids = ids,
        language = language, explicitLanguage = explicitLanguage}
end

local function selectedDungeons(selected)
    local api = C_LFGList
    local dungeons, complete = {}, true
    for i = 1, #selected.ids do
        local id = field(selected.ids, i)
        local info = read(api and api.GetActivityInfoTable, id)
        local expectsRoles = field(info, "useDungeonRoleExpectations")
        local capacity = field(info, "maxNumPlayers")
        if expectsRoles == nil or capacity == nil then
            complete = false
        elseif expectsRoles == true and capacity == 5 and field(info, "categoryID") == selected.category then
            local name = nonempty(read(LFGUtil_GetActivityInfoName, info))
                or nonempty(field(info, "fullName")) or nonempty(field(info, "shortName"))
            if name then dungeons[id] = name else complete = false end
        end
    end
    return next(dungeons) and dungeons or nil, complete
end

function Finder.SelectionKey()
    local selected, reason = selection()
    return selected and selected.key, reason
end

local function expireRequest()
    if search and GetTime() >= search.deadline then
        search, confirmed, outcome = nil, nil, "failed"
    end
end

local function observeSearch(category, filter, preferred, languages, crossFaction, advanced, activities)
    expireRequest()
    sequence = sequence + 1
    confirmed, outcome = nil, nil
    local deadline = GetTime() + requestTimeout
    if search then
        search.remaining = search.remaining + 1
        search.overlap = true
        search.deadline = deadline
        return
    end
    local key = activityKey(category, activities)
    local language = languageKey(languages)
    filter, preferred, crossFaction = plain(filter), plain(preferred), plain(crossFaction)
    local ordinary = (filter == 0 or filter == nil) and (preferred == 0 or preferred == nil)
        and crossFaction ~= true and type(advanced) == "nil"
    search = {key = ordinary and key and language and (key .. "/" .. language),
        deadline = deadline, remaining = 1}
end

local function installHook()
    local api = C_LFGList
    if not hookInstalled and api and type(api.Search) == "function" and type(hooksecurefunc) == "function" then
        hookInstalled = pcall(hooksecurefunc, api, "Search", observeSearch)
    end
    return hookInstalled
end

local function watchActivityClicks()
    local browse = Finder.BrowseFrame()
    local dropdown = browse and browse.ActivityDropdown
    if not dropdown or dropdown == activityDropdown or type(dropdown.ValueToggleSelected) ~= "function"
        or type(dropdown.IsMenuOpen) ~= "function" then return end
    local ok = pcall(hooksecurefunc, dropdown, "ValueToggleSelected", function(self)
        if ns.running and browseVisible() and read(self.IsMenuOpen, self) then ns.OnActivityClicked() end
    end)
    if ok then activityDropdown = dropdown end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("LFG_LIST_SEARCH_RESULTS_RECEIVED")
events:RegisterEvent("LFG_LIST_SEARCH_FAILED")
events:RegisterEvent("ADDON_ACTION_BLOCKED")
events:RegisterEvent("ADDON_ACTION_FORBIDDEN")
events:SetScript("OnEvent", function(_, event, owner, action)
    if event == "PLAYER_LOGIN" or event == "ADDON_LOADED" then
        installHook()
        watchActivityClicks()
        return
    end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        owner, action = plain(owner), plain(action)
        if clicking and (action == "Search" or action == "C_LFGList.Search" or action == "C_LFGList.Search()"
            or ((owner == addon or owner == "ForeverLFG") and action == "UNKNOWN()")) then
            blocked = true
        end
        return
    end
    expireRequest()
    if not search then
        confirmed = nil
        return
    end
    search.remaining = search.remaining - 1
    if search.remaining > 0 then return end
    if search.overlap then
        outcome = "overlap"
    elseif event == "LFG_LIST_SEARCH_RESULTS_RECEIVED" and search.key then
        confirmed = {key = search.key, at = GetTime()}
    else
        outcome = event == "LFG_LIST_SEARCH_FAILED" and "failed" or "refresh"
    end
    search = nil
end)
installHook()
watchActivityClicks()

-- Call from the Start button's hardware click. Other code only reads results.
function Finder.Refresh(reuseRecent)
    if not browseVisible() then return false, message("open") end
    local selected, reason = selection()
    if not selected then return false, reason end
    if InCombatLockdown() then return false, message("combat") end
    if not installHook() then return false, message("data") end
    local dungeons, complete = selectedDungeons(selected)
    if not dungeons then return false, message(complete and "dungeon" or "activities") end
    expireRequest()
    if search then
        if not search.overlap and search.key == selected.key then return true end
        return false, message(search.overlap and "overlap" or "pending"), true
    end
    local hasCurrentResults = confirmed and confirmed.key == selected.key
    if reuseRecent and hasCurrentResults and GetTime() - confirmed.at < 6 then return true end
    local button = Finder.RefreshButton()
    if not button or not read(button.IsVisible, button) or type(button.Click) ~= "function"
        or (selected.language ~= "default" and button ~= ForeverLFGRefreshButton) then
        if reuseRecent and hasCurrentResults then return true end
        return false, message("refresh")
    end
    if not read(button.IsEnabled, button) then
        if reuseRecent and hasCurrentResults then return true end
        return false, message("busy"), true
    end

    local before = sequence
    clicking, blocked = true, false
    local ok = pcall(button.Click, button, "LeftButton")
    clicking = false
    if not ok or blocked then
        search, confirmed, outcome = nil, nil, "failed"
        return false, message("refresh"), true
    end
    if sequence == before then
        if reuseRecent and hasCurrentResults then return true end
        return false, message("busy"), true
    end
    return true
end

local classicClasses = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}
local classTokens = {}
for _, token in ipairs(CLASS_SORT_ORDER or classicClasses) do classTokens[token] = true end

local roleLimits = {TANK = 1, HEALER = 1, DAMAGER = 3}
local roleFlags = {TANK = "tank", HEALER = "healer", DAMAGER = "dps"}
local complement = {
    TANK = {"HEALER", "DAMAGER"},
    HEALER = {"TANK", "DAMAGER"},
    DAMAGER = {"TANK", "HEALER"},
}

local function completeClassTotals(counts, count)
    local total, present = 0
    for class in pairs(classTokens) do
        local amount = number(field(counts, class))
        if not amount then return false end
        total = total + amount
        if amount > 0 then present = class end
    end
    return total == count, present
end

local function composition(id, count, counts, profile)
    local role = profile.role
    local remaining = number(field(counts, role .. "_REMAINING"))
    local reportedRoleCount = number(field(counts, role))
    local sameClass = number(field(counts, profile.class))
    if remaining == 0 or (reportedRoleCount and reportedRoleCount >= roleLimits[role])
        or (profile.noDuplicate and sameClass and sameClass > 0) then return false end

    local sawDruid = (number(field(counts, "DRUID")) or 0) > 0
    local roles = {TANK = 0, HEALER = 0, DAMAGER = 0}
    local knownMembers, unknownRoles = 0, count
    local api = C_LFGList
    local leader = read(api.GetSearchResultLeaderInfo, id)
    local leaderClass = field(leader, "classFilename")
    if profile.noDuplicate and leaderClass == profile.class then return false end
    if leaderClass == "DRUID" then sawDruid = true end
    for index = 1, count do
        local member = read(api.GetSearchResultPlayerInfo, id, index)
        local class = field(member, "classFilename")
        if profile.noDuplicate and class == profile.class then return false end
        if class == "DRUID" then sawDruid = true end
        if classTokens[class] then knownMembers = knownMembers + 1 end
        local assigned = field(member, "assignedRole")
        if roleLimits[assigned] then
            roles[assigned] = roles[assigned] + 1
            unknownRoles = unknownRoles - 1
        end
    end
    local leaderRole = field(leader, "assignedRole")
    if roleLimits[leaderRole] and roles[leaderRole] == 0 then
        roles[leaderRole] = 1
        unknownRoles = math.max(0, unknownRoles - 1)
    end
    if roles[role] >= roleLimits[role] then return false end

    local tanks = number(field(counts, "TANK"))
    local healers = number(field(counts, "HEALER"))
    local damage = number(field(counts, "DAMAGER"))
    if tanks and healers and damage and tanks + healers + damage == count then
        roles.TANK, roles.HEALER, roles.DAMAGER = tanks, healers, damage
        unknownRoles = 0
    end
    if not remaining and roles[role] + unknownRoles >= roleLimits[role] then return nil end

    -- A reported zero only proves class absence when the counts cover the roster.
    local knowsClasses = knownMembers == count or completeClassTotals(counts, count)
    if profile.noDuplicate and not knowsClasses then return nil end
    local hasDruid
    if sawDruid or knowsClasses then hasDruid = sawDruid end
    return {hasTank = roles.TANK > 0, hasHealer = roles.HEALER > 0, hasDruid = hasDruid,
        tankCount = roles.TANK, healerCount = roles.HEALER, dpsCount = roles.DAMAGER}
end

local function soloRole(role, counts, leader, member)
    local flag = roleFlags[role]
    local fromCounts = field(counts, "LEADER_ROLE_" .. role)
    local fromLeader = field(field(leader, "lfgRoles"), flag)
    local fromMember = field(field(member, "lfgRoles"), flag)
    if fromCounts == true or fromLeader == true or fromMember == true
        or field(leader, "assignedRole") == role or field(member, "assignedRole") == role then
        return true
    end
    if fromCounts == false or fromLeader == false or fromMember == false then return false end
end

local function soloComposition(id, settings, profile)
    local api = C_LFGList
    local counts = read(api.GetSearchResultMemberCounts, id)
    local leader = read(api.GetSearchResultLeaderInfo, id)
    local member = read(api.GetSearchResultPlayerInfo, id, 1)
    local leaderClass = field(leader, "classFilename")
    local memberClass = field(member, "classFilename")
    if profile.noDuplicate and (leaderClass == profile.class or memberClass == profile.class
        or (number(field(counts, profile.class)) or 0) > 0) then
        return false
    end
    local class = classTokens[leaderClass] and leaderClass or memberClass
    if not classTokens[class] then
        local complete, onlyClass = completeClassTotals(counts, 1)
        class = complete and onlyClass or nil
    end
    if profile.noDuplicate and not class then return nil end
    if field(settings, "mode") == "recruit" then
        local classes = field(settings, "classes")
        local level = number(field(leader, "level")) or number(field(member, "level"))
        local minimum, maximum = number(field(settings, "levelMin")), number(field(settings, "levelMax"))
        if type(classes) == "table" then
            if not next(classes) then return false end
            if not class then return nil end
            if field(classes, class) ~= true then return false end
        end
        if level and ((minimum and level < minimum) or (maximum and level > maximum)) then return false end
        if not level and (minimum or maximum) then return nil end
    end

    local roles = complement[profile.role]
    local recruit = field(settings, "mode") == "recruit" and field(settings, "auto") == false and field(settings, "recruit")
    if type(recruit) == "table" and (field(recruit, "TANK") == true or field(recruit, "HEALER") == true
        or field(recruit, "DAMAGER") == true) then
        local matches, unknown = false, false
        for token in pairs(roleFlags) do
            if field(recruit, token) == true then
                local available = soloRole(token, counts, leader, member)
                matches = matches or available == true
                unknown = unknown or available == nil
            end
        end
        if not matches and not unknown then return false end
    end
    local first = soloRole(roles[1], counts, leader, member)
    local second = soloRole(roles[2], counts, leader, member)
    if first == false and second == false then return false end
    local role = first and roles[1] or second and roles[2]
    if not role then return nil end
    local isTank, isHealer = role == "TANK", role == "HEALER"
    return {hasTank = isTank, hasHealer = isHealer, hasDruid = class and class == "DRUID",
        tankCount = isTank and 1 or 0, healerCount = isHealer and 1 or 0, dpsCount = role == "DAMAGER" and 1 or 0,
        solo = true, soloRole = role, flex = first == true and second == true}
end

local function readCandidate(id, dungeons, settings, profile)
    local api = C_LFGList
    local info = read(api.GetSearchResultInfo, id)
    if field(info, "hasSelf") ~= false or field(info, "isDelisted") ~= false then return nil end
    local count = number(field(info, "numMembers"))
    if not count or count < 1 or count >= 5 then return nil end
    local solo = count == 1
    local mode = field(settings, "mode")
    if mode == "seek" or mode == "recruit" then
        local preferredStyle, style = field(settings, "style"), field(info, "generalPlaystyle")
        if preferredStyle ~= nil and style ~= nil and preferredStyle ~= style then return nil end
    end
    local activities = field(info, "activityIDs")
    if type(activities) ~= "table" then return nil end
    local activityID, dungeon
    for i = 1, #activities do
        local selectedID = number(field(activities, i))
        if dungeons[selectedID] then
            activityID, dungeon = selectedID, dungeons[selectedID]
            break
        end
    end
    if not dungeon then return nil end

    local candidate
    if solo then
        candidate = soloComposition(id, settings, profile)
    else
        candidate = composition(id, count, read(api.GetSearchResultMemberCounts, id), profile)
    end
    if candidate == false then return nil end
    local name = nonempty(field(info, "leaderName"))
    local partyGUID = nonempty(field(info, "partyGUID"))
    if not candidate or not name or (not solo and not partyGUID) then return nil, true end

    candidate.name, candidate.dungeon = name, dungeon
    candidate.numMembers, candidate.freeSlots = count, 5 - count
    candidate.multipleActivities = #activities > 1
    candidate.partyGUID, candidate.resultID, candidate.activityID = partyGUID, id, activityID
    return candidate
end

function Finder.Candidates()
    local selected, reason = selection()
    if not selected then return {}, reason end
    if InCombatLockdown() then return {}, message("combat") end
    expireRequest()
    if search then return {}, message(search.overlap and "overlap" or "pending"), {pending = true} end
    if not confirmed or confirmed.key ~= selected.key then return {}, message(outcome or "refresh") end
    local metadata = {searchedAt = confirmed.at, waitingForRoster = 0}
    local api = C_LFGList
    local _, ids = read(api and api.GetFilteredSearchResults)
    if type(ids) ~= "table" then return {}, message("data") end

    local dungeons = confirmed.dungeons
    if not dungeons then
        local complete
        dungeons, complete = selectedDungeons(selected)
        if not dungeons then return {}, message(complete and "dungeon" or "activities") end
        if complete then confirmed.dungeons = dungeons end
    end
    local settings = plain(ForeverLFGCharacterDB)
    local profile = ns.GetProfile()
    if type(profile) ~= "table" or not roleLimits[profile.role]
        or (profile.noDuplicate and not classTokens[profile.class]) then
        return {}, message("profile")
    end
    local candidates = {}
    for i = 1, #ids do
        local id = number(field(ids, i))
        if id then
            local candidate, waiting = readCandidate(id, dungeons, settings, profile)
            if candidate then
                candidate.language = selected.explicitLanguage
                candidates[#candidates + 1] = candidate
            end
            if waiting then metadata.waitingForRoster = metadata.waitingForRoster + 1 end
        end
    end
    return candidates, nil, metadata
end
