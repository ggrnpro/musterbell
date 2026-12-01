-- Run from the repository root with Lua 5.1.
local class, locale, profileEvent = nil, "enUS", nil
local level, zone = 60, "Stormwind City"

function CreateFrame()
    return {
        RegisterEvent = function() end,
        SetScript = function(_, _, handler) profileEvent = handler end,
    }
end
function UnitClass(unit)
    assert(unit == "player")
    return class, class
end
function GetLocale() return locale end
function UnitLevel(unit)
    assert(unit == "player")
    return level
end
function GetRealZoneText() return zone end
function SendChatMessage() error("The local preview sent a message") end
function AcceptGroup() error("The local preview accepted an invite") end
C_LFGList = { Search = function() error("The local preview searched for listings") end }

local function initialize(token, legacy)
    class, RoguePartyProfile, RoguePartyRecent = token, nil, legacy and {} or nil
    local addon = {}
    for _, file in ipairs({ "Profile", "Messages", "ReactionTest" }) do
        assert(loadfile("RogueParty/" .. file .. ".lua"))("RogueParty", addon)
    end
    profileEvent(nil, "ADDON_LOADED", "RogueParty")
    return addon
end

local function contains(text, fragment)
    assert(text and text:find(fragment, 1, true), tostring(text) .. " missing " .. fragment)
end

local function expectReply(addon, message, candidate, expectedText, expectedIntent, expectedId)
    local text, intent, id = addon.Reply(message, candidate)
    assert(text == expectedText and intent == expectedIntent and id == expectedId,
        message .. " returned " .. tostring(text) .. ", " .. tostring(intent) .. ", " .. tostring(id))
end

local groupEN = { language = "en", dungeon = "Scarlet Monastery" }
local groupRU = { language = "ru", dungeon = "Алый монастырь" }
local soloEN = { language = "en", dungeon = "Scarlet Monastery", solo = true }
local soloRU = { language = "ru", dungeon = "Алый монастырь", solo = true }
local contexts = { groupEN, groupRU, soloEN, soloRU }
local modes = { "auto", "en", "ru" }

local classes = {
    { "WARRIOR", "Warrior", "Воин" }, { "PALADIN", "Paladin", "Паладин" },
    { "HUNTER", "Hunter", "Охотник" }, { "ROGUE", "Rogue", "Разбойник", "Рога" },
    { "PRIEST", "Priest", "Жрец" }, { "SHAMAN", "Shaman", "Шаман" },
    { "MAGE", "Mage", "Маг" }, { "WARLOCK", "Warlock", "Чернокнижник" },
    { "DRUID", "Druid", "Друид" },
}
local roleLabels = {
    TANK = { " tank", "-танк", "I play tank.", "Я танк." },
    HEALER = { " healer", "-хил", "I play healer.", "Я хил." },
    DAMAGER = { " DPS", "-ДД", "I play DPS.", "Я ДД." },
}

for _, entry in ipairs(classes) do
    local addon = initialize(entry[1])
    assert(addon.PitchCount == 3)
    assert(not addon.GetProfile().experienced and not addon.GetProfile().prepared)
    for _, role in ipairs(addon.RolesForClass(entry[1])) do
        assert(addon.SetOption("role", role))
        local roleLabel = roleLabels[role]
        for _, mode in ipairs(modes) do
            assert(addon.SetOption("language", mode))
            for _, candidate in ipairs(contexts) do
                local language = mode == "auto" and candidate.language or mode
                local identity = language == "ru" and ((entry[4] or entry[3]) .. roleLabel[2]) or (entry[2] .. roleLabel[1])
                local seen = {}
                for index = 1, addon.PitchCount do
                    local pitch = addon.Pitch(candidate, index)
                    contains(pitch, identity)
                    assert(not seen[pitch] and #pitch <= 255)
                    assert(not pitch:find("flask", 1, true) and not pitch:find("tactics", 1, true)
                        and not pitch:find("Фласка", 1, true) and not pitch:find("Тактик", 1, true)
                        and not pitch:find("RU", 1, true) and not pitch:find("good DPS", 1, true))
                    seen[pitch] = true
                end
            end

            local enClass, ruClass = "I'm a " .. entry[2] .. ".", "Класс — " .. entry[3] .. "."
            expectReply(addon, "What's your class?", groupRU, mode == "ru" and ruClass or enClass, "answer", "class")
            expectReply(addon, "КАКОЙ КЛАСС?", groupEN, mode == "en" and enClass or ruClass, "answer", "class")
            expectReply(addon, "Can you heal?", groupRU, mode == "ru" and roleLabel[4] or roleLabel[3], "answer", "role")
            expectReply(addon, "Ты танк?", groupEN, mode == "en" and roleLabel[3] or roleLabel[4], "answer", "role")
        end
    end
end

local addon = initialize("HUNTER")
expectReply(addon, "Are you a rogue?", groupRU, "I'm a Hunter.", "answer", "class")
expectReply(addon, "Ты рога?", groupEN, "Класс — Охотник.", "answer", "class")
expectReply(addon, "Какой спек?", groupRU, nil, "manual")
expectReply(addon, "Are you fully buffed?", groupEN, nil, "manual")
expectReply(addon, "Got consumes?", groupEN, nil, "manual")
expectReply(addon, "Тактику знаешь?", groupRU, nil, "manual")
expectReply(addon, "Any experience?", groupEN, nil, "manual")
assert(addon.SetOption("spec", "survival"))
expectReply(addon, "What spec are you?", groupRU, "Spec is Survival.", "answer", "spec")
expectReply(addon, "Какой спек?", groupEN, "Спек — Выживание.", "answer", "spec")
expectReply(addon, "Which hunter spec, BM or MM?", groupEN, nil, "manual")
expectReply(addon, "Найди в интернете билд ханта", groupRU, nil, "manual")
assert(addon.SetOption("language", "en"))
expectReply(addon, "Какой спек?", groupRU, "Spec is Survival.", "answer", "spec")
expectReply(addon, "Да, давай!", soloRU, "Could you send an invite?", "answer", "invitePlease")
assert(addon.SetOption("language", "ru"))
expectReply(addon, "What spec?", groupEN, "Спек — Выживание.", "answer", "spec")
expectReply(addon, "Sure", soloEN, "Кинь инвайт, пожалуйста!", "answer", "invitePlease")
assert(addon.SetOption("language", "auto"))

assert(addon.SetOption("prepared", true))
contains(addon.Pitch(groupEN, 1), "Flask + food.")
expectReply(addon, "Got consumes?", groupEN, "Flask + food.", "answer", "consumes")
expectReply(addon, "Фулл бафы?", groupRU, nil, "manual")
expectReply(addon, "Тактику знаешь?", groupRU, nil, "manual")
assert(addon.SetOption("experienced", true))
expectReply(addon, "Тактику знаешь?", groupRU, "Да, тактику знаю.", "answer", "tactics")
expectReply(addon, "Any experience?", groupEN, "Yes, I have dungeon experience.", "answer", "experience")
expectReply(addon, "What level?", groupRU, "Level 60.", "answer", "level")
expectReply(addon, "Где ты?", groupEN, "Сейчас я в зоне «Stormwind City».", "answer", "zone")
issecretvalue = function(value) return value == level or value == zone end
expectReply(addon, "What level?", groupEN, nil, "manual")
expectReply(addon, "Where are you?", groupEN, nil, "manual")
issecretvalue = nil

for _, phrase in ipairs({ "No spots", "Дд не нужны", "Don't whisper please" }) do
    expectReply(addon, phrase, groupEN, nil, "declined")
end
expectReply(addon, "Got a rogue", groupEN, nil)
expectReply(addon, "No healer needed", groupEN, nil)
expectReply(addon, "Sent you an invite", groupEN, nil, "invite")
expectReply(addon, "<DBM> What class?", groupEN, nil, "ignored")

local activity = { language = "en", multipleActivities = true, dungeon = "Uldaman" }
contains(addon.Pitch(activity), "Uldaman — ")
activity.dungeon = string.rep("Ж", 130)
assert(addon.Pitch(activity) == addon.Pitch(groupEN))

local function preview(phrase)
    local lines = {}
    local original = addon.GetProfile()
    addon.TestReactions(phrase, function(line) lines[#lines + 1] = line end)
    assert(addon.GetProfile() == original)
    return table.concat(lines, "\n")
end
local catalog = preview("")
contains(catalog, "Local preview")
contains(catalog, "Hunter DPS")
contains(catalog, "Survival")
contains(catalog, "flask and food confirmed")
contains(preview("solo Sure"), "Could you send an invite?")
assert(addon.SetOption("uiLanguage", "ru"))
contains(preview("What spec?"), "Локальный просмотр")
contains(preview("What spec?"), "Spec is Survival.")
contains(preview(""), "Выживание")

local legacy = initialize("ROGUE", true)
assert(legacy.Pitch(groupEN, 1) == "Rogue, good DPS, know the fights.")
assert(legacy.Pitch(groupRU, 1) == "Рога, хороший ДПС, тактику знаю.")
contains(legacy.Pitch(groupRU, 2), "Фласка + еда.")
for index = 1, legacy.PitchCount do
    assert(#legacy.Pitch(groupRU, index) <= 100 and #legacy.Pitch(soloRU, index) <= 100)
end

assert(addon.SetOption("goodDamage", true))
assert(addon.Pitch(groupEN, 1) == "Hunter, good DPS, know the fights.")
assert(addon.SetOption("experienced", false))
assert(addon.Pitch(groupEN, 1) == "Hunter, good DPS. Flask + food.")
local tank = initialize("WARRIOR")
assert(tank.SetOption("role", "TANK"))
assert(tank.SetOption("goodDamage", true))
assert(not tank.Pitch(groupEN, 1):find("good DPS", 1, true))
print("Public message/profile matrix passed")
