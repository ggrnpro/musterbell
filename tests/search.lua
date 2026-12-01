-- Run from the repository root with Lua 5.1. Messages stay in this process.
local now, inGroup, locked, hideBrowse = 100, false, false, false
local frames, sent, listings, deferred = {}, {}, {}, {}
local accepted, searchCalls, ticker, rejectChat = 0, 0, nil, false
local namespace = {}
local playerClass, expectedRole, locale = "ROGUE", "DAMAGER", "enUS"

function CreateFrame()
    local f = {events = {}}
    function f:RegisterEvent(e) self.events[e] = true end
    function f:SetScript(_, fn) self.onEvent = fn end
    frames[#frames + 1] = f
    return f
end
local function fire(event, ...)
    for _, f in ipairs(frames) do
        if f.events[event] then f.onEvent(f, event, ...) end
    end
    while #deferred > 0 do table.remove(deferred, 1)() end
end
function hooksecurefunc(object, key, after)
    local original = object[key]
    object[key] = function(...)
        original(...)
        after(...)
    end
end
function GetTime() return now end
function time() return now + 100000 end
function date() return "18:31:02" end
function IsInGroup() return inGroup end
function IsInInstance() return false end
function InCombatLockdown() return locked end
function GetUnitName() return "Rogue-Home" end
function GetNormalizedRealmName() return "Home" end
function UnitClass() return playerClass, playerClass end
function GetLocale() return locale end
function GetRealZoneText() return "Westfall" end
function UnitLevel() return 21 end
function AcceptGroup(tank, healer, dps)
    assert(tank == (expectedRole == "TANK") and healer == (expectedRole == "HEALER") and dps == (expectedRole == "DAMAGER"))
    accepted = accepted + 1
end
C_Timer = {After = function(_, fn) deferred[#deferred + 1] = fn end, NewTicker = function(_, fn)
    ticker = fn
    return {Cancel = function() ticker = nil end}
end}
C_ChatInfo = {
    InChatMessagingLockdown = function() return locked end,
    SendChatMessage = function(text, channel, _, name)
        if rejectChat then error("test client requires click") end
        assert(channel == "WHISPER" and #text <= 255)
        sent[#sent + 1] = {name = name, text = text}
        fire("CHAT_MSG_WHISPER_INFORM", text, name)
    end,
}
local function advance(seconds)
    for _ = 1, seconds do
        now = now + 1
        if ticker then ticker() end
    end
end
local selected = {17}
local menuOpen = false
ForeverLFGProbeDB = {settings = {language = "all"}}
LFGBrowseFrame = {
    IsVisible = function() return not hideBrowse end,
    CategoryDropdown = {GetValue = function() return 2 end},
    ActivityDropdown = {
        selectedValues = selected,
        IsMenuOpen = function() return menuOpen end,
        ValueToggleSelected = function(_, id) selected[1] = id end,
    },
}
ForeverLFGRefreshButton = {
    IsVisible = function() return not hideBrowse end,
    IsEnabled = function() return true end,
    Click = function() C_LFGList.Search(2, 0, 0, {enUS = true, ruRU = true}, false, nil, selected) end,
}
C_LFGList = {
    Search = function() searchCalls = searchCalls + 1 end,
    GetAvailableLanguageSearchFilter = function() return {"enUS", "ruRU"} end,
    GetActivityInfoTable = function(id)
        local name = locale == "ruRU" and "Мёртвые копи " or "Deadmines "
        return {categoryID = 2, useDungeonRoleExpectations = true, maxNumPlayers = 5, fullName = name .. id}
    end,
    GetSearchResultInfo = function(id) return listings[id] end,
    GetSearchResultMemberCounts = function(id) return listings[id].counts end,
    GetSearchResultPlayerInfo = function(id, index) return listings[id].members[index] end,
    GetSearchResultLeaderInfo = function(id) return listings[id].members[1] end,
    GetFilteredSearchResults = function()
        local ids = {}
        for id, row in ipairs(listings) do ids[#ids + 1] = id end
        return #ids, ids
    end,
}
local function listing(name, ...)
    local members, counts = {}, {TANK = 0, HEALER = 0, DAMAGER = 0}
    for _, spec in ipairs({...}) do
        local class, role = spec:match("^(%u+) (%u+)$")
        members[#members + 1] = {classFilename = class, assignedRole = role,
            lfgRoles = {tank = role == "TANK", healer = role == "HEALER", dps = role == "DAMAGER"}}
        counts[role] = counts[role] + 1
        counts[class] = (counts[class] or 0) + 1
    end
    counts.TANK_REMAINING, counts.HEALER_REMAINING, counts.DAMAGER_REMAINING =
        1 - counts.TANK, 1 - counts.HEALER, 3 - counts.DAMAGER
    local record = {leaderName = name, numMembers = #members, members = members, counts = counts,
        partyGUID = #members > 1 and "party-" .. name or nil, activityIDs = {17}, hasSelf = false, isDelisted = false}
    listings[#listings + 1] = record
    return record
end

local originalSearch = C_LFGList.Search
local activityDropdown = LFGBrowseFrame.ActivityDropdown
local originalToggle = activityDropdown.ValueToggleSelected
local function loadCharacter(class, recent)
    playerClass, RoguePartyRecent, RoguePartyProfile = class, recent, nil
    frames, namespace, C_LFGList.Search = {}, {}, originalSearch
    activityDropdown.ValueToggleSelected = originalToggle
    for _, file in ipairs({"Profile", "Finder", "Messages", "Core"}) do
        assert(loadfile("RogueParty/" .. file .. ".lua"))("RogueParty", namespace)
    end
    fire("ADDON_LOADED", "RogueParty")
end
loadCharacter("ROGUE", {})
assert(namespace.GetProfile().prepared and namespace.GetProfile().noDuplicate and namespace.GetProfile().goodDamage)
local function start()
    local previous = searchCalls
    namespace.Start()
    assert(namespace.running, table.concat(namespace.log, "\n"))
    if searchCalls > previous then fire("LFG_LIST_SEARCH_RESULTS_RECEIVED") end
    advance(1)
end
local function reset()
    namespace.Stop()
    listings, sent, RoguePartyRecent = {}, {}, {}
    hideBrowse, rejectChat, inGroup, locked = false, false, false, false
    advance(60)
end
local tank, heal, dd, hunter = "WARRIOR TANK", "PRIEST HEALER", "MAGE DAMAGER", "HUNTER DAMAGER"
local function checkLast(name)
    assert(sent[#sent] and sent[#sent].name == name, "expected " .. name .. "\n" .. table.concat(namespace.log, "\n"))
end

listing("Dps duo", dd, hunter)
listing("Solo Tank", tank)
listing("Rogue group", tank, heal, "ROGUE DAMAGER", dd)
listing("Full DPS", tank, dd, dd, hunter)
listing("One healer", heal, dd, dd)
listing("Druid group", tank, "DRUID HEALER", dd, hunter)
listing("Ready group", tank, heal, dd, hunter)
local unknown = listing("Unknown class", tank, heal)
unknown.members[2].classFilename = nil
local wrongDungeon = listing("Different dungeon", tank, heal, hunter, dd)
wrongDungeon.activityIDs = {45}
start()
checkLast("Ready group")
advance(7); checkLast("Druid group")
advance(7); checkLast("Solo Tank")
advance(7); checkLast("One healer")
advance(7); assert(#sent == 4)
advance(9); checkLast("Dps duo")
assert(#sent == 5)
local englishGroup = { language = "en" }
assert(sent[1].text == namespace.Pitch(englishGroup, 1))
assert(sent[2].text == namespace.Pitch(englishGroup, 2))
assert(sent[3].text == namespace.Pitch({language = "en", solo = true}, 1))
assert(sent[4].text == namespace.Pitch(englishGroup, 3))
assert(sent[5].text == sent[1].text)
for _, language in ipairs({"ru", "en"}) do
    for _, solo in ipairs({false, true}) do
        local variants = {}
        for i = 1, namespace.PitchCount do
            local pitch = namespace.Pitch({language = language, solo = solo}, i)
            assert(pitch == namespace.Pitch({language = "en", solo = solo}, i))
            assert(not variants[pitch] and #pitch <= 100 and not pitch:find("RU", 1, true))
            variants[pitch] = true
        end
    end
end
assert(namespace.Reply("Got food?", englishGroup) == "I've got food.")
assert(namespace.Reply("Еда есть?", {}) == "Еда с собой.")
assert(searchCalls == 1)
fire("CHAT_MSG_WHISPER", "Got consumes?", "Ready group-Home")
advance(1); assert(#sent == 5)
fire("CHAT_MSG_WHISPER", "Got food?", "Ready group-Home")
advance(1); checkLast("Ready group")
local count = #sent
assert(sent[count].text == "I've got food.")
fire("CHAT_MSG_WHISPER", "Got food?", "Ready group-Home")
fire("CHAT_MSG_WHISPER", "Got food?", "Stranger")
advance(3); assert(#sent == count)
fire("PARTY_INVITE_REQUEST", "Stranger", false, false, true, true)
assert(accepted == 0)
fire("PARTY_INVITE_REQUEST", "Ready group-OtherRealm", false, false, true, false)
assert(accepted == 0)
fire("CHAT_MSG_WHISPER", "no room", "Druid group")
fire("PARTY_INVITE_REQUEST", "Druid group", false, false, true, true)
assert(accepted == 0)
fire("PARTY_INVITE_REQUEST", "Ready group-Home", false, false, true, true)
assert(accepted == 1)
inGroup = true
fire("GROUP_ROSTER_UPDATE")
assert(not namespace.running)
advance(60); assert(#sent == count)

reset()
listing("Moved leader", tank, heal)
start(); checkLast("Moved leader")
listings[1].isDelisted = true
fire("PARTY_INVITE_REQUEST", "Moved leader", false, false, true, true)
assert(accepted == 1)
listings[1].isDelisted = false
hideBrowse = true
advance(2)
fire("PARTY_INVITE_REQUEST", "Moved leader", false, false, true, true)
assert(accepted == 2, "valid invite while walking with browser closed")

reset()
listing("Low queue", dd, hunter)
rejectChat = true
start()
assert(#sent == 0 and namespace.pending)
local action = namespace.pending
rejectChat = false
action.run()
checkLast("Low queue")
namespace.Stop()
action.run()
assert(#sent == 1)
start()
advance(2)
assert(#sent == 1, "no repeat after restart")
selected[1] = 45
advance(2)
assert(namespace.running and namespace.pending, "target change keeps the session and requests matching results")
selected[1] = 17

reset()
listing("Other test", tank, heal)
start()
assert(namespace.pending)
locked = true
namespace.pending.run()
assert(#sent == 0)
locked = false
namespace.pending.run()
checkLast("Other test")
advance(48)
assert(namespace.pending and searchCalls == 4)
namespace.pending.run()
fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
advance(2)
assert(#sent == 1 and not namespace.pending)
print("Passed integrated Lua 5.1 search, role ranking, fallback, chat, stop and invite scenarios.")

reset()
loadCharacter("ROGUE", {})
local old = listing("Old organizer", tank)
start(); checkLast("Old organizer")
advance(9)
assert(namespace.pending, "request a fresh list around ten seconds after query")
local calls = searchCalls
local oldRefresh = namespace.pending
selected[1] = 45
-- Native category searches can use the default locale instead of ForeverLFG's selected locales.
C_LFGList.Search(2, 0, 0, nil, false, nil, selected)
fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
assert(namespace.running and #sent == 1 and namespace.pending, "ignore a result for the wrong language filter")
oldRefresh.run()
assert(searchCalls == calls + 1 and #sent == 1, "an old refresh action cannot send a query backward")
local new = listing("New solo tank", tank)
new.activityIDs = {45}
local split = listing("New old-dungeon tank", tank)
local fallback = listing("New DPS duo", dd, hunter)
fallback.activityIDs = {45}
namespace.pending.run()
assert(searchCalls == calls + 2)
fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
checkLast("New solo tank")
assert(old.activityIDs[1] == 17 and split.activityIDs[1] == 17 and #sent == 2 and not namespace.pending)
local before = accepted
fire("PARTY_INVITE_REQUEST", "Old organizer", false, false, true, true)
assert(accepted == before, "an invite from an old selection is never auto-accepted")
advance(21); checkLast("New DPS duo")
advance(55)
local newest = listing("Late solo tank", tank)
newest.activityIDs = {45}
fire("LFG_LIST_SEARCH_RESULT_UPDATED", #listings)
checkLast("Late solo tank")
advance(7)
local added = listing("Tank from result list event", tank)
added.activityIDs = {45}
fire("LFG_LIST_UPDATE_SEARCH_RESULTS")
checkLast("Tank from result list event")
assert(searchCalls == calls + 2, "server deltas and timers do not issue hardware-gated requests")
selected[1] = 17

reset()
loadCharacter("ROGUE", {})
listing("Old click target", tank)
rejectChat = true
start()
assert(namespace.pending and #sent == 0)
local oldAction = namespace.pending
selected[1] = 45
rejectChat = false
oldAction.run()
assert(#sent == 0, "queued old-dungeon whisper must revalidate after observing selection")
selected[1] = 17

reset()
loadCharacter("ROGUE", {})
local clickTank = listing("Tank from checkbox selection", tank)
clickTank.activityIDs = {45}
start()
assert(#sent == 0)
local queries = searchCalls
activityDropdown:ValueToggleSelected(45)
assert(searchCalls == queries, "programmatic change with a closed menu cannot trigger a server request")
activityDropdown:ValueToggleSelected(17)
menuOpen = true
activityDropdown:ValueToggleSelected(45)
assert(searchCalls == queries + 1 and #sent == 0, "real dropdown path requests the newly selected dungeon")
menuOpen = false
fire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
checkLast("Tank from checkbox selection")
selected[1] = 17

print("Live-list deltas, refresh cadence and selection changes passed.")

for _, case in ipairs({{"PRIEST","HEALER",tank,heal},{"WARRIOR","TANK",heal,tank}}) do
    reset()
    loadCharacter(case[1], nil)
    expectedRole = case[2]
    local profile = namespace.GetProfile()
    assert(not profile.prepared and not profile.experienced and not profile.goodDamage and not profile.noDuplicate)
    assert(namespace.SetOption("role", expectedRole))
    listing("Wrong vacancy", case[4], dd, hunter)
    listing("Complement", case[3], dd, hunter)
    start(); checkLast("Complement")
    local before = accepted
    fire("PARTY_INVITE_REQUEST", "Complement", false, false, true, true)
    assert(accepted == before, "a DPS-only offer cannot accept a support player")
    fire("PARTY_INVITE_REQUEST", "Complement", expectedRole == "TANK", expectedRole == "HEALER", false, true)
    assert(accepted == before + 1)
    assert(namespace.SetOption("language", "en") and not namespace.running)
end
print("Tank and healer search, matching, role-specific invites and profile changes passed.")

reset()
locale, selected[2] = "ruRU", 45
loadCharacter("ROGUE", nil)
assert(namespace.SetOption("language", "ru"))
assert(namespace.SetOption("prepared", true))
listing("Russian group", tank, heal)
listing("Russian solo tank", tank)
start()
checkLast("Russian group")
assert(sent[1].text == "Rogue DPS. Got room? Bringing food.")
advance(7)
checkLast("Russian solo tank")
assert(sent[2].text == "Starting a group? Rogue DPS. Bringing food.")
fire("CHAT_MSG_WHISPER", "Да, давай!", "Russian solo tank")
advance(1)
checkLast("Russian solo tank")
assert(sent[3].text == "Could you send an invite?")
fire("CHAT_MSG_WHISPER", "Got food?", "Russian group")
advance(1)
checkLast("Russian group")
assert(sent[4].text == "Еда с собой.")
print("English introductions and invite requests under Russian settings passed.")
