local addon, ns = ...

local classes = {
    DRUID = {"Druid", "Друид", "balance", "feral", "restoration"},
    HUNTER = {"Hunter", "Охотник", "beastmastery", "marksmanship", "survival"},
    MAGE = {"Mage", "Маг", "arcane", "fire", "frost"},
    PALADIN = {"Paladin", "Паладин", "holy", "protection", "retribution"},
    PRIEST = {"Priest", "Жрец", "discipline", "holy", "shadow"},
    ROGUE = {"Rogue", "Разбойник", "assassination", "combat", "subtlety"},
    SHAMAN = {"Shaman", "Шаман", "elemental", "enhancement", "restoration"},
    WARLOCK = {"Warlock", "Чернокнижник", "affliction", "demonology", "destruction"},
    WARRIOR = {"Warrior", "Воин", "arms", "fury", "protection"},
}
local trees = {
    balance = {"Balance", "Баланс"}, feral = {"Feral", "Сила зверя"}, restoration = {"Restoration", "Исцеление"},
    beastmastery = {"Beast Mastery", "Повелитель зверей"}, marksmanship = {"Marksmanship", "Стрельба"}, survival = {"Survival", "Выживание"},
    arcane = {"Arcane", "Тайная магия"}, fire = {"Fire", "Огонь"}, frost = {"Frost", "Лёд"},
    holy = {"Holy", "Свет"}, protection = {"Protection", "Защита"}, retribution = {"Retribution", "Воздаяние"},
    discipline = {"Discipline", "Послушание"}, shadow = {"Shadow", "Тьма"},
    assassination = {"Assassination", "Ликвидация"}, combat = {"Combat", "Бой"}, subtlety = {"Subtlety", "Скрытность"},
    elemental = {"Elemental", "Стихии"}, enhancement = {"Enhancement", "Совершенствование"},
    affliction = {"Affliction", "Колдовство"}, demonology = {"Demonology", "Демонология"}, destruction = {"Destruction", "Разрушение"},
    arms = {"Arms", "Оружие"}, fury = {"Fury", "Неистовство"},
}
local roleNames = {TANK = {"Tank", "Танк"}, HEALER = {"Healer", "Хил"}, DAMAGER = {"DPS", "ДД"}}
local languages = {auto = true, en = true, ru = true}
local flags = {prepared = true, experienced = true, goodDamage = true, noDuplicate = true, preferNoDruid = true}
local loaded, active

local function uiLanguage()
    local chosen = active and active.uiLanguage
    if chosen == "en" or chosen == "ru" then return chosen end
    return GetLocale() == "ruRU" and "ru" or "en"
end

function ns.T(en, ru, ...)
    local value = uiLanguage() == "ru" and ru or en
    if select("#", ...) > 0 then return string.format(value, ...) end
    return value
end

local function nameFrom(labels, language)
    if labels then return labels[(language or uiLanguage()) == "ru" and 2 or 1] end
end

function ns.ClassName(class, language) return nameFrom(classes[class], language) end
function ns.RoleName(role, language) return nameFrom(roleNames[role], language) end

function ns.SpecsForClass(class)
    local data = classes[class]
    return data and {data[3], data[4], data[5]} or {}
end

function ns.SpecName(class, spec, language)
    local data = classes[class]
    if data and (spec == data[3] or spec == data[4] or spec == data[5]) then
        return nameFrom(trees[spec], language)
    end
end

local function playerClass()
    local _, class = UnitClass("player")
    if not (issecretvalue and issecretvalue(class)) and classes[class] then return class end
end

function ns.RolesForClass(class)
    if not classes[class] then return {} end
    local tank, heal, damage
    if class == playerClass() and C_LFGList and C_LFGList.GetAvailableRoles then
        tank, heal, damage = C_LFGList.GetAvailableRoles()
        if issecretvalue and (issecretvalue(tank) or issecretvalue(heal) or issecretvalue(damage)) then
            tank, heal, damage = nil, nil, nil
        end
    end
    if type(tank) ~= "boolean" or type(heal) ~= "boolean" or type(damage) ~= "boolean" or not (tank or heal or damage) then
        tank = class == "WARRIOR" or class == "PALADIN" or class == "DRUID"
        heal = class == "PRIEST" or class == "PALADIN" or class == "DRUID" or class == "SHAMAN"
        damage = true
    end
    local roles = {}
    if tank then roles[#roles + 1] = "TANK" end
    if heal then roles[#roles + 1] = "HEALER" end
    if damage then roles[#roles + 1] = "DAMAGER" end
    return roles
end

local function includes(values, value)
    for _, item in ipairs(values) do if item == value then return true end end
    return false
end

local function initialRole(roles)
    local selected = C_LFGListRoles and C_LFGListRoles.GetRoles and C_LFGListRoles.GetRoles()
    local keys = {TANK = "tank", HEALER = "healer", DAMAGER = "dps"}
    if not (issecretvalue and issecretvalue(selected)) and type(selected) == "table" then
        local only
        for _, role in ipairs(roles) do
            local flagged = selected[keys[role]]
            if not (issecretvalue and issecretvalue(flagged)) and flagged == true then
                if only then return includes(roles, "DAMAGER") and "DAMAGER" or roles[1] end
                only = role
            end
        end
        if only then return only end
    end
    return includes(roles, "DAMAGER") and "DAMAGER" or roles[1]
end

function ns.GetProfile()
    if active then return active end
    local class = playerClass()
    local saved = type(RoguePartyProfile) == "table" and RoguePartyProfile or {}
    -- A saved contact table predates profiles only on a character that used the private addon.
    local legacy = class == "ROGUE" and RoguePartyProfile == nil and type(RoguePartyRecent) == "table"
    if not class or not loaded then
        return {class = class, role = "DAMAGER", spec = "none", language = "auto", uiLanguage = "auto"}
    end
    local roles = ns.RolesForClass(class)
    if not includes(roles, saved.role) then saved.role = initialRole(roles) end
    saved.class = class
    if not ns.SpecName(class, saved.spec) then saved.spec = "none" end
    if not languages[saved.language] then saved.language = "auto" end
    if not languages[saved.uiLanguage] then saved.uiLanguage = legacy and "ru" or "auto" end
    for field in pairs(flags) do
        if type(saved[field]) ~= "boolean" then saved[field] = legacy == true end
    end
    active, RoguePartyProfile = saved, saved
    return active
end

function ns.SetOption(key, value)
    local profile = ns.GetProfile()
    if not active then return false end
    if key == "role" then
        if not includes(ns.RolesForClass(profile.class), value) then return false end
    elseif key == "spec" then
        if value ~= "none" and not ns.SpecName(profile.class, value) then return false end
    elseif key == "language" or key == "uiLanguage" then
        if not languages[value] then return false end
    elseif not flags[key] or type(value) ~= "boolean" then
        return false
    end
    if profile[key] ~= value then
        profile[key] = value
        if ns.running and key ~= "uiLanguage" then
            ns.Stop(ns.T("Profile changed. Start a new search.", "Профиль изменён. Начните новый поиск."))
        end
        if ns.Render then ns.Render() end
    end
    return true
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, name)
    if event == "ADDON_LOADED" and name ~= addon then return end
    loaded = true
    ns.GetProfile()
end)
