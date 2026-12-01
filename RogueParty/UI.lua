local _, ns = ...
local T = ns.T

local WIDTH, HEIGHT, GAP = 390, 150, 6
local DOCK_WIDTH, DOCK_HEIGHT = 310, 34
local STACK_WIDTH, STACK_HEIGHT = 126, 88
local panel, title, logView, logZone, searchButton, action, closeButton, journalButton, settingsButton
local watchedBrowse, watchedAnchor, watchedFilter, watchedNavigation
local standalone, dock, placementAnchor, placementX, placementY
local logSnapshot, emptyLogText, pendingShown, notifiedPending

local function Chat(message)
    print("|cffffd36aMusterbell|r " .. message)
end

local function ToggleSearch()
    if ns.running then
        ns.Stop()
    else
        ns.Start()
    end
end

local function UpdateLog(entries)
    local originalCount = logSnapshot and #logSnapshot or 0
    local placeholder = T("No entries yet.", "Пока записей нет.")
    local append = originalCount > 0 and originalCount <= #entries
    if append then
        for i = 1, originalCount do
            if logSnapshot[i] ~= entries[i] then
                append = false
                break
            end
        end
        if append and originalCount == #entries then return end
    elseif logSnapshot and originalCount == 0 and #entries == 0 and emptyLogText == placeholder then
        return
    end

    local offset = logView:GetScrollOffset()
    if not append then
        logView:Clear()
        logSnapshot = {}
        originalCount = 0
    end
    if #entries == 0 then
        logView:AddMessage(placeholder, .62, .60, .55)
        emptyLogText = placeholder
    else
        for i = originalCount + 1, #entries do
            logView:AddMessage(entries[i], .88, .86, .81)
            logSnapshot[i] = entries[i]
        end
    end
    if not append then logView:SetScrollOffset(offset) end
end

function ns.Render()
    ns.RenderSettings()
    local pending = ns.pending
    if not pending then
        notifiedPending = nil
    elseif pending ~= notifiedPending and (not panel or not panel:IsShown()) then
        notifiedPending = pending
        Chat(T("Open the finder or enter /rparty ui to confirm the action.",
            "Откройте окно поиска или введите /rparty ui, чтобы подтвердить действие."))
    end
    if not panel then return end

    local searchText = T("Find party", "Искать пати")
    if ns.running then
        searchText = dock and T("Stop", "Остановить") or T("Stop search", "Остановить поиск")
    end
    title:SetText(T("Search log", "Журнал поиска"))
    searchButton:SetText(searchText)
    journalButton:SetText(pending and T("Action", "Действие") or T("Log", "Журнал"))
    settingsButton:SetText(T("Settings", "Настройки"))
    action:SetShown(pending ~= nil and not dock)
    if pending then
        local label = pending.label
        action:SetText(type(label) == "function" and label() or label)
    end
    if pendingShown ~= (pending ~= nil) then
        pendingShown = pending ~= nil
        logZone:ClearAllPoints()
        logZone:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -39)
        logZone:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -12, pendingShown and 39 or 10)
    end
    UpdateLog(ns.log or {})
end

local Refresh

local function MakeButton(width, height, handler)
    local button = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", handler)
    return button
end

local function CreatePanel()
    panel = CreateFrame("Frame", "RoguePartySearchPanel", UIParent, "BackdropTemplate")
    panel:Hide()
    panel:EnableMouse(true)
    panel:SetFrameStrata("HIGH")
    panel:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 11,
        insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    panel:SetBackdropColor(.055, .045, .033, .98)
    panel:SetBackdropBorderColor(.60, .45, .24, 1)

    title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    title:SetPoint("TOPLEFT", 12, -13)

    searchButton = MakeButton(147, 25, ToggleSearch)
    closeButton = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
    closeButton:SetSize(26, 26)
    closeButton:SetPoint("TOPRIGHT", -3, -5)
    closeButton:SetScript("OnClick", function()
        standalone = false
        Refresh()
    end)

    logZone = CreateFrame("Frame", nil, panel)
    logZone:EnableMouseWheel(true)
    logZone:SetScript("OnMouseWheel", function(_, delta)
        if delta > 0 then logView:ScrollUp()
        elseif delta < 0 then logView:ScrollDown() end
    end)
    logView = CreateFrame("ScrollingMessageFrame", nil, logZone)
    logView:SetAllPoints()
    logView:SetFontObject(GameFontHighlightSmall)
    logView:SetMaxLines(100)
    logView:SetFading(false)
    logView:SetScrollAllowed(true)
    logView:SetIndentedWordWrap(true)
    logView:SetJustifyH("LEFT")
    logView:SetInsertMode("BOTTOM")

    action = MakeButton(200, 24, function()
        local pending = ns.pending
        if pending then pending.run() end
        ns.Render()
    end)
    action:SetPoint("BOTTOMLEFT", 10, 8)
    action:SetPoint("BOTTOMRIGHT", -10, 8)

    journalButton = MakeButton(78, 24, function()
        standalone = true
        Refresh()
    end)
    settingsButton = MakeButton(94, 24, ns.ShowSettings)
end

local function ScreenBounds(frame)
    local left, bottom, width, height = frame:GetRect()
    if left and bottom and width and height then
        local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return left * scale, bottom * scale, (left + width) * scale, (bottom + height) * scale
    end
end

local function AttachedLayout(anchor, screenWidth, screenHeight)
    local baseLeft, baseBottom, right, top = ScreenBounds(anchor)
    if not baseLeft then return math.min(WIDTH, screenWidth - 2 * GAP), HEIGHT end
    local left, bottom = baseLeft, baseBottom

    -- ClassicUI can put the filter and native navigation outside the parent.
    for _, control in pairs({
        anchor.ListingTab, anchor.BrowsingTab, anchor.WhoListingTab,
        ForeverLFGSettingsPanel, ForeverLFGNavigationTab,
        ForeverLFGNavigationClassicTab, ForeverLFGNavigationBrowseSlot,
    }) do
        if not control:IsForbidden() and control:IsVisible() then
            local l, b, r, t = ScreenBounds(control)
            if l then
                left, bottom = math.min(left, l), math.min(bottom, b)
                right, top = math.max(right, r), math.max(top, t)
            end
        end
    end

    local below, above = bottom - 2 * GAP, screenHeight - top - 2 * GAP
    local toLeft, toRight = left - 2 * GAP, screenWidth - right - 2 * GAP
    local useBelow, useRight = below >= HEIGHT or below >= above, toRight >= toLeft
    local verticalRoom, sideRoom = math.max(below, above), math.max(toLeft, toRight)
    local width, height, mode, useSide
    if verticalRoom >= 100 then
        width, height = math.min(WIDTH, screenWidth - 2 * GAP), math.min(HEIGHT, verticalRoom)
    elseif sideRoom >= 265 then
        width, height, useSide = math.min(WIDTH, sideRoom), HEIGHT, true
    else
        width, height, mode = DOCK_WIDTH, DOCK_HEIGHT, "row"
        if verticalRoom < DOCK_HEIGHT then
            if sideRoom >= DOCK_WIDTH then
                useSide = true
            elseif sideRoom >= STACK_WIDTH then
                width, height, mode, useSide = STACK_WIDTH, STACK_HEIGHT, "stack", true
            end
        end
    end

    local x, y
    if useSide then
        x = useRight and right + GAP or left - width - GAP
        y = math.max(GAP, math.min(top - height, screenHeight - height - GAP))
    else
        x = math.max(GAP, math.min(baseLeft, screenWidth - width - GAP))
        y = useBelow and math.max(GAP, bottom - height - GAP)
            or math.min(top + GAP, screenHeight - height - GAP)
    end
    return width, height, x - baseLeft, y - baseBottom, mode
end

local function Place(anchor)
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    local width, height, x, y, mode
    if anchor then
        width, height, x, y, mode = AttachedLayout(anchor, screenWidth, screenHeight)
    else
        width, height = math.min(WIDTH, screenWidth - 2 * GAP), HEIGHT
    end
    if not panel then CreatePanel() end
    panel:SetSize(width, height)
    if anchor ~= placementAnchor or x ~= placementX or y ~= placementY or not panel:GetPoint(1) then
        placementAnchor, placementX, placementY = anchor, x, y
        panel:ClearAllPoints()
        if x then
            panel:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", x, y)
        elseif anchor then
            panel:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -GAP)
        else
            panel:SetPoint("CENTER")
        end
    end
    dock = mode
    title:SetShown(not dock and width >= (anchor and 366 or 388))
    logZone:SetShown(not dock)
    journalButton:SetShown(dock ~= nil)
    closeButton:SetShown(not anchor)
    searchButton:ClearAllPoints()
    journalButton:ClearAllPoints()
    settingsButton:ClearAllPoints()
    if dock then
        searchButton:SetSize(dock == "stack" and STACK_WIDTH - 14 or 119, 24)
        searchButton:SetPoint("TOPLEFT", 7, -5)
        if dock == "stack" then
            journalButton:SetPoint("TOPLEFT", searchButton, "BOTTOMLEFT", 0, -3)
            settingsButton:SetPoint("TOPLEFT", journalButton, "BOTTOMLEFT", 0, -3)
        else
            journalButton:SetPoint("LEFT", searchButton, "RIGHT", 3, 0)
            settingsButton:SetPoint("LEFT", journalButton, "RIGHT", 3, 0)
        end
    else
        searchButton:SetSize(147, 25)
        searchButton:SetPoint("TOPRIGHT", panel, "TOPRIGHT", anchor and -9 or -31, -6)
        settingsButton:SetPoint("RIGHT", searchButton, "LEFT", -5, 0)
    end
    panel:Show()
    ns.Render()
end

Refresh = function()
    local browse = ns.Finder and ns.Finder.BrowseFrame and ns.Finder.BrowseFrame() or LFGBrowseFrame
    if browse and browse:IsForbidden() then browse = nil end
    local anchor = browse and (LFGParentFrame or browse:GetParent())
    if anchor and anchor:IsForbidden() then anchor = nil end
    local navigation = ForeverLFG and ForeverLFG.Navigation

    if browse and browse ~= watchedBrowse then
        watchedBrowse = browse
        browse:HookScript("OnShow", Refresh)
        browse:HookScript("OnHide", Refresh)
    end
    if anchor and anchor ~= watchedAnchor then
        watchedAnchor = anchor
        anchor:HookScript("OnSizeChanged", Refresh)
    end
    local filter = ForeverLFGSettingsPanel
    if filter and filter ~= watchedFilter and not filter:IsForbidden() then
        watchedFilter = filter
        filter:HookScript("OnShow", Refresh)
        filter:HookScript("OnHide", Refresh)
        filter:HookScript("OnSizeChanged", Refresh)
    end
    if navigation and navigation ~= watchedNavigation and navigation.IsActive then
        watchedNavigation = navigation
        hooksecurefunc(navigation, "OpenQuests", Refresh)
        hooksecurefunc(navigation, "Leave", Refresh)
    end

    if standalone then
        Place()
    elseif browse and anchor and browse:IsVisible()
        and not (navigation and navigation.IsActive and navigation:IsActive()) then
        Place(anchor)
    elseif panel then
        panel:Hide()
        ns.Render()
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", Refresh)

SLASH_ROGUEPARTY1 = "/rparty"
SLASH_ROGUEPARTY2 = "/musterbell"
SlashCmdList.ROGUEPARTY = function(input)
    local command, arguments = input:match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()
    if command == "test" then
        ns.TestReactions(arguments, Chat)
    elseif command == "settings" and arguments == "" then
        ns.ShowSettings()
    elseif command == "ui" and arguments == "" then
        standalone = not standalone
        Refresh()
    elseif command == "log" and arguments == "" then
        local entries = ns.log or {}
        if #entries == 0 then Chat(T("No entries yet.", "Пока записей нет.")) end
        for i = math.max(1, #entries - 11), #entries do Chat(entries[i]) end
    elseif command == "" then
        local entries = ns.log or {}
        local previous = entries[#entries]
        ToggleSearch()
        if not panel or not panel:IsShown() then
            entries = ns.log or {}
            local latest = entries[#entries]
            if latest and latest ~= previous then Chat(latest) end
        end
    else
        Chat(T("/rparty starts or stops the search. Use /rparty settings, /rparty ui, /rparty log, or /rparty test.",
            "/rparty запускает или останавливает поиск. Настройки — /rparty settings, панель — /rparty ui, журнал — /rparty log, проверка ответов — /rparty test."))
    end
end
