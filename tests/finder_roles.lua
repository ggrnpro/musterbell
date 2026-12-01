-- Run from the repository root with Lua 5.1.
local interface, now, event = "enUS", 50, nil
local rows, profileReads = {}, 0
local profile = {class = "ROGUE", role = "DAMAGER", noDuplicate = true}
local ns = {
    T = function(english, russian) return interface == "ruRU" and russian or english end,
    GetProfile = function()
        profileReads = profileReads + 1
        return profile
    end,
}

function CreateFrame()
    return {
        RegisterEvent = function() end,
        SetScript = function(_, _, callback) event = function(...) callback(nil, ...) end end,
    }
end
function hooksecurefunc(api, key, callback)
    local original = api[key]
    api[key] = function(...) original(...); callback(...) end
end
function GetTime() return now end
function InCombatLockdown() return false end

local activities = {17}
local visible = true
LFGBrowseFrame = {
    IsVisible = function() return visible end,
    CategoryDropdown = {GetValue = function() return 2 end},
    ActivityDropdown = {selectedValues = activities},
}
ForeverLFGProbeDB = {settings = {language = "ruRU"}}
ForeverLFGCharacterDB = {mode = "seek"}
ForeverLFGRefreshButton = {
    IsVisible = LFGBrowseFrame.IsVisible,
    IsEnabled = function() return true end,
    Click = function() C_LFGList.Search(2, 0, 0, {ruRU = true}, false, nil, activities) end,
}
C_LFGList = {
    Search = function() end,
    GetActivityInfoTable = function()
        return {categoryID = 2, useDungeonRoleExpectations = true, maxNumPlayers = 5, fullName = "Deadmines"}
    end,
    GetSearchResultInfo = function(id) return rows[id] end,
    GetSearchResultMemberCounts = function(id) return rows[id].counts end,
    GetSearchResultPlayerInfo = function(id, index) return rows[id].members[index] end,
    GetSearchResultLeaderInfo = function(id) return rows[id].leader or rows[id].members[1] end,
    GetFilteredSearchResults = function()
        local ids = {}
        for id in ipairs(rows) do ids[#ids + 1] = id end
        return #ids, ids
    end,
}

local function member(class, role, flags, level)
    return {classFilename = class, assignedRole = role, lfgRoles = flags, level = level}
end

local function listed(name, members, counts, leader)
    rows[#rows + 1] = {
        leaderName = name, activityIDs = activities, numMembers = #members, partyGUID = "party-" .. name,
        hasSelf = false, isDelisted = false, members = members, counts = counts, leader = leader,
    }
end

local tank = member("WARRIOR", "TANK")
local heal = member("PRIEST", "HEALER")
local mage = member("MAGE", "DAMAGER")
local hunter = member("HUNTER", "DAMAGER")
local rogue = member("ROGUE", "DAMAGER")
local unknownClass = member(nil, "DAMAGER")
local unknownRole = member("SHAMAN", "NONE")

listed("Both supports", {tank, heal, mage})
listed("Healer and damage", {heal, mage})
listed("Tank and damage", {tank, mage})
listed("Two damage", {mage, hunter})
listed("Three damage", {mage, hunter, rogue})
listed("Rogue party", {tank, rogue})
listed("Unknown class", {tank, unknownClass}, {ROGUE = 0, DAMAGER_REMAINING = 1})
listed("Known totals", {unknownClass, unknownClass}, {
    WARRIOR = 0, PALADIN = 0, HUNTER = 0, ROGUE = 0, PRIEST = 0,
    SHAMAN = 0, MAGE = 1, WARLOCK = 0, DRUID = 1, TANK = 0, HEALER = 0, DAMAGER = 2,
})
listed("Potentially full", {unknownRole, hunter, mage})
listed("No healer vacancy", {tank, hunter}, {HEALER_REMAINING = 0})
listed("No tank vacancy", {heal, hunter}, {TANK_REMAINING = 0})
listed("Solo flexible", {member("PALADIN", "NONE", {tank = true, healer = true, dps = true}, 25)})
listed("Solo damage", {member("MAGE", "NONE", {tank = false, healer = false, dps = true}, 22)})
listed("Solo rogue healer", {member("ROGUE", "NONE", {tank = false, healer = true, dps = false})})
listed("Solo unknown class", {member(nil, "NONE", {tank = true, healer = false, dps = true})})
listed("Tank only in leader data", {unknownRole, hunter}, {TANK_REMAINING = 1}, tank)
listed("Damage from leader flags", {member("WARLOCK", "NONE")}, {
    LEADER_ROLE_TANK = false, LEADER_ROLE_HEALER = false, LEADER_ROLE_DAMAGER = true,
})

assert(loadfile("RogueParty/Finder.lua"))("RogueParty", ns)
local finder = ns.Finder
assert(finder.Refresh())
local _, wait, pending = finder.Candidates()
assert(pending.pending and wait:find("Waiting", 1, true))
assert(profileReads == 0)
event("LFG_LIST_SEARCH_RESULTS_RECEIVED")

local function scan()
    local before = profileReads
    local list, reason, meta = finder.Candidates()
    assert(not reason, reason)
    assert(profileReads == before + 1)
    local found = {}
    for _, candidate in ipairs(list) do found[candidate.name] = candidate end
    return found, meta
end

local found, meta = scan()
assert(found["Both supports"].hasTank and found["Both supports"].hasHealer)
assert(found["Both supports"].tankCount == 1 and found["Both supports"].healerCount == 1)
assert(found["Both supports"].language == "ruRU")
assert(found["Two damage"].dpsCount == 2)
assert(not found["Three damage"] and not found["Rogue party"] and not found["Unknown class"])
assert(found["Known totals"].hasDruid and meta.waitingForRoster > 0)
assert(not found["Potentially full"])
assert(found["Solo flexible"].soloRole == "TANK" and found["Solo flexible"].flex)
assert(not found["Solo flexible"].hasHealer and not found["Solo damage"])
assert(not found["Solo rogue healer"] and not found["Solo unknown class"])

profile = {class = "WARRIOR", role = "TANK", noDuplicate = false}
found = scan()
assert(found["Healer and damage"] and found["Three damage"])
assert(not found["Both supports"] and not found["Tank and damage"] and not found["No tank vacancy"])
assert(not found["Potentially full"] and not found["Tank only in leader data"])
assert(found["Solo flexible"].soloRole == "HEALER" and found["Solo flexible"].flex)
assert(found["Solo flexible"].hasHealer and not found["Solo flexible"].hasTank)
assert(found["Solo damage"].soloRole == "DAMAGER" and found["Solo damage"].dpsCount == 1)
assert(found["Damage from leader flags"].dpsCount == 1)
assert(found["Solo unknown class"].hasDruid == nil)

profile = {class = "PALADIN", role = "HEALER", noDuplicate = false}
found = scan()
assert(found["Tank and damage"] and found["Three damage"])
assert(not found["Healer and damage"] and not found["No healer vacancy"])
assert(found["Solo flexible"].soloRole == "TANK" and found["Solo flexible"].flex)
assert(found["Solo damage"].soloRole == "DAMAGER" and not found["Solo rogue healer"])

profile = {class = "MAGE", role = "DAMAGER", noDuplicate = true}
found = scan()
assert(not found["Both supports"] and not found["Known totals"] and not found["Two damage"])
assert(found["Rogue party"] and found["Solo rogue healer"])
profile.noDuplicate = false
found = scan()
assert(found["Both supports"] and found["Unknown class"].hasDruid == nil)

ForeverLFGCharacterDB = {mode = "recruit", classes = {MAGE = true}, levelMin = 20, levelMax = 22}
profile = {class = "PALADIN", role = "HEALER", noDuplicate = false}
found = scan()
assert(found["Solo damage"] and not found["Solo flexible"] and not found["Solo unknown class"])

visible = false
assert(scan()["Tank and damage"])
local ok, problem = finder.Refresh()
assert(not ok and problem:find("Open", 1, true))
interface = "ruRU"
ok, problem = finder.Refresh()
assert(not ok and problem:find("Откройте", 1, true))
visible = true
assert(finder.Refresh())
event("LFG_LIST_SEARCH_FAILED")
local _, failed = finder.Candidates()
assert(failed:find("не получил", 1, true))
interface = "enUS"
_, failed = finder.Candidates()
assert(failed:find("did not receive", 1, true))
assert(finder.Refresh())
event("LFG_LIST_SEARCH_RESULTS_RECEIVED")
now = now + 45
local late = member("WARRIOR", "NONE", {tank = true, healer = false, dps = false}, 25)
ForeverLFGCharacterDB = {mode = "recruit", auto = false, recruit = {TANK = true}}
LFGBrowseFrame.ScrollBox = {GetDataProvider = function()
    return {GetRootNode = function() return {GetNodes = function() return {} end} end}
end}
listed("New tank outside old tree", {late}, {})
local current, metadata = scan()
assert(current["New tank outside old tree"] and not current["Solo damage"] and metadata.searchedAt == 50)

print("Finder roles, class preferences, and locale checks passed")
