-- Run from the repository root with Lua 5.1.
local frame = {}
frame.__index = frame
function frame:Show() self.shown = true end
function frame:Hide() self.shown = false end
function frame:SetShown(shown) self.shown = shown end
function frame:IsShown() return self.shown end
function frame:IsForbidden() return false end
function frame:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function frame:GetName() return self.name end
function frame:SetSize(width, height) self.width, self.height = width, height end
function frame:GetWidth() return self.width end
function frame:GetHeight() return self.height end
function frame:SetScale(scale) self.scale = scale end
function frame:GetEffectiveScale() return self.scale or 1 end
function frame:GetRect() return self.left, self.bottom, self.width, self.height end
function frame:SetPoint(...) self.points[#self.points + 1] = {...} end
function frame:GetPoint(index) return unpack(self.points[index] or {}) end
function frame:ClearAllPoints() self.points = {} end
function frame:SetText(text) self.text = text end
function frame:SetChecked(checked) self.checked = checked end
function frame:GetChecked() return self.checked end
function frame:SetScript(event, fn) self[event] = fn end
function frame:HookScript(event, fn) self[event] = fn end
function frame:RegisterEvent(event) self.events[event] = true end
function frame:Clear() self.messages = {} end
function frame:AddMessage(message) self.messages[#self.messages + 1] = message end
function frame:GetScrollOffset() return self.offset or 0 end
function frame:SetScrollOffset(offset) self.offset = offset end
function frame:Click()
    if self.kind == "CheckButton" then self.checked = not self.checked end
    self:OnClick()
end
local function noop() end
for _, method in ipairs({
    "EnableMouse", "EnableMouseWheel", "SetFrameStrata", "SetBackdrop", "SetBackdropColor",
    "SetBackdropBorderColor", "RegisterForClicks", "SetAllPoints", "SetFontObject", "SetMaxLines",
    "SetFading", "SetScrollAllowed", "SetIndentedWordWrap", "SetJustifyH", "SetInsertMode",
    "SetClampedToScreen", "SetHitRectInsets",
}) do frame[method] = noop end

local frames = {}
function CreateFrame(kind, name, parent, template)
    local control = setmetatable({
        kind = kind, name = name, parent = parent, template = template, shown = true,
        points = {}, messages = {}, children = {}, events = {},
    }, frame)
    if name then _G[name] = control end
    if parent then parent.children[#parent.children + 1] = control end
    frames[#frames + 1] = control
    return control
end
function frame:CreateFontString() return CreateFrame("FontString", nil, self) end

local function fire(event, ...)
    for _, item in ipairs(frames) do
        if item.events[event] then item:OnEvent(event, ...) end
    end
end

local function children(parent, text, kind)
    local matches = {}
    for _, child in ipairs(parent.children) do
        local label = child.text or (child.children[1] and child.children[1].text)
        if label == text and (not kind or child.kind == kind) then matches[#matches + 1] = child end
    end
    return matches
end

local function find(parent, text, kind)
    return assert(children(parent, text, kind)[1], "Missing widget " .. text)
end

local function bounds(control, x, y, width, height)
    control.left, control.bottom = x, y
    control:SetSize(width, height)
end

function UnitClass() return "Paladin", "PALADIN" end
function GetLocale() return "enUS" end
UIParent = CreateFrame("Frame")
UIParent:SetSize(1100, 780)
LFGParentFrame = CreateFrame("Frame", nil, UIParent)
bounds(LFGParentFrame, 10, 220, 780, 450)
LFGBrowseFrame = CreateFrame("Frame", nil, LFGParentFrame)
SlashCmdList, UISpecialFrames = {}, {}

local stops, testInput = 0, nil
local ns = { log = {} }
function ns.Start() ns.running = true end
function ns.Stop() stops = stops + 1; ns.running = false end
function ns.TestReactions(input) testInput = input end
for _, file in ipairs({"Profile", "Settings", "UI"}) do
    assert(loadfile("RogueParty/" .. file .. ".lua"))("RogueParty", ns)
end
fire("ADDON_LOADED", "RogueParty")
fire("PLAYER_LOGIN")
assert(SLASH_ROGUEPARTY2 == "/musterbell")
SlashCmdList.ROGUEPARTY("test solo hello")
assert(testInput == "solo hello")

local panel = assert(RoguePartySearchPanel)
local log = panel.children[4].children[1]
assert(panel:IsShown() and log.messages[1] == "No entries yet.")
find(panel, "Settings", "Button"):Click()
local settings = assert(RoguePartySettings)
assert(settings:IsShown() and UISpecialFrames[1] == "RoguePartySettings")
find(settings, "Musterbell Settings", "FontString")
find(settings, "Paladin", "FontString")
local tank = find(settings, "Tank", "CheckButton")
tank:Click()
assert(ns.GetProfile().role == "TANK" and tank:GetChecked())
tank:Click()
assert(tank:GetChecked(), "Clicking the active choice keeps it checked")
find(settings, "Protection", "CheckButton"):Click()
assert(ns.GetProfile().spec == "protection")
find(settings, "Unspecified", "CheckButton"):Click()
assert(ns.GetProfile().spec == "none")

for _, option in ipairs({
    {"Require a group without another player of my class", "noDuplicate"},
    {"Prefer groups without druids", "preferNoDruid"},
    {"I bring my own flask and food", "prepared"},
    {"I know the dungeon tactics", "experienced"},
    {"Mention strong damage when playing DPS", "goodDamage"},
}) do
    local checkbox = find(settings, option[1], "CheckButton")
    assert(not checkbox:GetChecked())
    checkbox:Click()
    assert(ns.GetProfile()[option[2]] == true)
end

ns.running = true
local confirmations = 0
ns.pending = {
    label = function() return ns.T("Refresh list", "Обновить список") end,
    run = function() confirmations = confirmations + 1; ns.pending = nil end,
}
ns.Render()
find(panel, "Refresh list", "Button")
local russian = children(settings, "Русский", "CheckButton")
russian[2]:Click()
assert(ns.GetProfile().uiLanguage == "ru" and ns.GetProfile().language == "auto")
assert(ns.running and stops == 0)
find(settings, "Настройки Musterbell", "FontString")
find(settings, "Паладин", "FontString")
assert(find(settings, "Упоминать хороший урон в роли ДД", "CheckButton"):GetChecked())
find(panel, "Остановить поиск", "Button")
assert(log.messages[1] == "Пока записей нет.")
assert(confirmations == 0)
find(panel, "Обновить список", "Button"):Click()
assert(confirmations == 1)
russian[1]:Click()
assert(ns.GetProfile().language == "ru" and not ns.running and stops == 1)
assert(RoguePartyProfile == ns.GetProfile())
settings:Hide()

-- A low viewport leaves room for the compact bar. Its Settings opens the same dialog.
UIParent:SetSize(940, 500)
bounds(LFGParentFrame, 12, 55, 900, 420)
fire("DISPLAY_SIZE_CHANGED")
assert(panel:GetHeight() == 34)
find(panel, "Искать пати", "Button")
find(panel, "Журнал", "Button")
find(panel, "Настройки", "Button"):Click()
assert(settings:IsShown())
settings:Hide()

-- Almost no vertical clearance and a narrow side use three stacked controls.
UIParent:SetSize(980, 510)
bounds(LFGParentFrame, 20, 20, 810, 475)
fire("DISPLAY_SIZE_CHANGED")
assert(panel:GetHeight() == 88)
assert(find(panel, "Настройки", "Button"):GetPoint(1) == "TOPLEFT")
find(panel, "Настройки", "Button"):Click()
assert(settings:IsShown())
settings:Hide()
SlashCmdList.ROGUEPARTY("  settings ")
assert(settings:IsShown())
print("Musterbell UI settings passed")
