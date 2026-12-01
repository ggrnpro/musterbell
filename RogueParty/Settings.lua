local _, ns = ...
local T = ns.T

local languageOptions = {
    { "auto", "Auto", "Авто" },
    { "en", "English", "English" },
    { "ru", "Русский", "Русский" },
}
local preferences = {
    { "noDuplicate", "Require a group without another player of my class",
        "Искать группы без игроков моего класса" },
    { "preferNoDruid", "Prefer groups without druids", "Предпочитать группы без друидов" },
    { "prepared", "I bring my own flask and food", "У меня с собой настой и еда" },
    { "experienced", "I know the dungeon tactics", "Я знаю тактику подземелья" },
    { "goodDamage", "Mention strong damage when playing DPS", "Упоминать хороший урон в роли ДД" },
}

local dialog, classLabel
local labels, groups, checkboxes = {}, {}, {}
local LEFT, CHOICE_ROW = 18, 24
local WIDTH = 446

local function Label(parent, style, english, russian)
    local label = parent:CreateFontString(nil, "ARTWORK", style)
    if english then labels[#labels + 1] = {label, english, russian} end
    return label
end

local function Save(key, value)
    ns.SetOption(key, value)
    ns.RenderSettings()
end

local function AddChoices(key, english, russian, options, top, columns, columnWidth)
    local heading = Label(dialog, "GameFontNormal", english, russian)
    heading:SetPoint("TOPLEFT", LEFT, -top)
    local group = {}
    groups[key] = group
    for index, option in ipairs(options) do
        local value = option[1]
        local button = CreateFrame("CheckButton", nil, dialog, "UIRadioButtonTemplate")
        button:SetSize(17, 17)
        local column, row = (index - 1) % columns, math.floor((index - 1) / columns)
        button:SetPoint("TOPLEFT", LEFT + column * columnWidth, -top - 23 - row * CHOICE_ROW)
        button:SetHitRectInsets(0, 21 - columnWidth, -3, -3)
        button:SetScript("OnClick", function() Save(key, value) end)
        Label(button, "GameFontHighlight", option[2], option[3]):SetPoint("LEFT", button, "RIGHT", 6, 0)
        group[#group + 1] = { value = value, button = button }
    end
end

local function AddPreference(option, top)
    local key = option[1]
    local button = CreateFrame("CheckButton", nil, dialog, "UICheckButtonTemplate")
    button:SetSize(25, 25)
    button:SetPoint("TOPLEFT", LEFT - 3, -top)
    button:SetHitRectInsets(0, -375, 0, 0)
    button:SetScript("OnClick", function(self) Save(key, self:GetChecked() == true) end)
    Label(button, "GameFontHighlight", option[2], option[3]):SetPoint("LEFT", button, "RIGHT", 6, 0)
    checkboxes[key] = button
end

local function CreateSettings()
    local class = ns.GetProfile().class
    local roleOptions, specOptions = {}, {{"none", "Unspecified", "Не указывать"}}
    for _, role in ipairs(ns.RolesForClass(class)) do
        roleOptions[#roleOptions + 1] = {role, ns.RoleName(role, "en"), ns.RoleName(role, "ru")}
    end
    for _, spec in ipairs(ns.SpecsForClass(class)) do
        specOptions[#specOptions + 1] = {spec, ns.SpecName(class, spec, "en"), ns.SpecName(class, spec, "ru")}
    end
    local specOffset = (math.ceil(#specOptions / 2) - 2) * CHOICE_ROW
    local preferenceTop, preferenceRow = 316 + specOffset, 28

    dialog = CreateFrame("Frame", "RoguePartySettings", UIParent, "BackdropTemplate")
    dialog:SetSize(WIDTH, preferenceTop + #preferences * preferenceRow + 50)
    dialog:SetPoint("CENTER")
    dialog:SetFrameStrata("DIALOG")
    dialog:SetClampedToScreen(true)
    dialog:EnableMouse(true)
    dialog:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    dialog:SetBackdropColor(.055, .045, .033, .99)
    dialog:SetBackdropBorderColor(.60, .45, .24, 1)
    if UISpecialFrames then UISpecialFrames[#UISpecialFrames + 1] = dialog:GetName() end

    local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() dialog:Hide() end)
    Label(dialog, "GameFontNormalLarge", "Musterbell Settings", "Настройки Musterbell")
        :SetPoint("TOPLEFT", LEFT, -18)
    classLabel = Label(dialog, "GameFontHighlightSmall")
    classLabel:SetPoint("TOPLEFT", LEFT, -45)

    AddChoices("role", "Role", "Роль", roleOptions, 73, 3, 126)
    AddChoices("spec", "Specialization", "Специализация", specOptions, 126, 2, 199)
    AddChoices("language", "Message language", "Язык сообщений", languageOptions, 209 + specOffset, 3, 126)
    AddChoices("uiLanguage", "Interface language", "Язык интерфейса", languageOptions, 262 + specOffset, 3, 126)

    for i, option in ipairs(preferences) do
        AddPreference(option, preferenceTop + (i - 1) * preferenceRow)
    end

    local note = Label(dialog, "GameFontDisableSmall",
        "Changes save immediately. Changing search options stops an active search.",
        "Изменения сохраняются сразу. Смена параметров поиска останавливает текущий поиск.")
    note:SetPoint("BOTTOMLEFT", LEFT, 18)
    note:SetPoint("BOTTOMRIGHT", -LEFT, 18)
    note:SetJustifyH("LEFT")
end

function ns.RenderSettings()
    if not dialog or not dialog:IsShown() then return end
    local profile = ns.GetProfile()
    for _, line in ipairs(labels) do
        line[1]:SetText(T(line[2], line[3]))
    end
    classLabel:SetText(ns.ClassName(profile.class) or "")
    for key, group in pairs(groups) do
        for _, item in ipairs(group) do
            item.button:SetChecked(profile[key] == item.value)
        end
    end
    for key, button in pairs(checkboxes) do button:SetChecked(profile[key] == true) end
end

function ns.ShowSettings()
    if not dialog then CreateSettings() end
    dialog:SetScale(math.min(1, (UIParent:GetWidth() - 24) / WIDTH,
        (UIParent:GetHeight() - 24) / dialog:GetHeight()))
    dialog:Show()
    ns.RenderSettings()
end
