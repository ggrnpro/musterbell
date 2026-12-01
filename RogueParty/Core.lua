local addon, ns = ...
local T = ns.T
local events = CreateFrame("Frame")
local CONTACT_INTERVAL, CONTACT_MEMORY = 7, 15 * 60
local REFRESH_INTERVAL, ACK_TIMEOUT = 10, 10
local contacts, replies = {}, {}
local ticker, selection, flight, clickMessage, refreshAction, inviteAt
local nextContact, nextScan, waitForPriority, lastHint = 0, 0, 0, nil
local clickOnly = false
local nextPitch = { group = 1, solo = 1 }
local profile, scanQueued
ns.log = {}
ns.running = false

local function plain(value)
    return not (issecretvalue and issecretvalue(value))
end

local function render()
    ns.pending = clickMessage or refreshAction
    if ns.Render then ns.Render() end
end

local function log(text)
    ns.log[#ns.log + 1] = date("%H:%M:%S") .. "  " .. text
    if #ns.log > 45 then table.remove(ns.log, 1) end
    render()
end

local function hint(text)
    if text ~= lastHint then
        lastHint = text
        log(text)
    end
end

-- A character in Forever can have a surname. Only canonicalize the realm suffix.
local function keyFor(name)
    if not plain(name) or type(name) ~= "string" or name == "" then return end
    local player, realm = name:match("^(.-)%-(.+)$")
    if not realm then return name:lower() end
    realm = realm:gsub("%s", ""):lower()
    local homeRealm = GetNormalizedRealmName() or GetRealmName()
    if plain(homeRealm) and type(homeRealm) == "string" and realm == homeRealm:gsub("%s", ""):lower() then
        return player:lower()
    end
    return player:lower() .. "-" .. realm
end

local function restricted()
    return InCombatLockdown() or C_ChatInfo.InChatMessagingLockdown()
end

function ns.Stop(reason)
    if not ns.running then return end
    ns.running = false
    if ticker then ticker:Cancel() end
    ticker, flight, clickMessage, refreshAction, inviteAt = nil, nil, nil, nil, nil
    contacts, replies = {}, {}
    profile = nil
    log(type(reason) == "string" and reason or T("Search stopped.", "Поиск остановлен."))
end

local function ready()
    if not ns.running then return false end
    if IsInGroup() then
        if inviteAt then
            local popup = StaticPopup_FindVisible and StaticPopup_FindVisible("PARTY_INVITE")
            if popup then
                popup.inviteAccepted = 1
                StaticPopup_Hide("PARTY_INVITE")
            end
            if LFGInvitePopup and LFGInvitePopup:IsShown() then StaticPopupSpecial_Hide(LFGInvitePopup) end
        end
        ns.Stop(T("You joined a group. Search complete.", "Вы в группе. Поиск завершён."))
    elseif IsInInstance() then
        ns.Stop(T("You entered an instance. Search complete.", "Вы вошли в инстанс. Поиск завершён."))
    elseif restricted() then
        hint(T("Paused during combat or chat restrictions.", "Пауза до конца боя или ограничения чата."))
        return false
    end
    if not ns.running then return false end
    local current, reason = ns.Finder.SelectionKey()
    if current ~= selection then
        -- Discard unsent messages and invitations tied to the old dungeon selection.
        selection = current
        flight, clickMessage, refreshAction = nil, nil, nil
        contacts, replies = {}, {}
        nextScan, waitForPriority, lastHint = 0, 0, nil
        log(T("Search filters changed. Switching to the new selection.", "Фильтры изменились. Переключаюсь на новую выдачу."))
    end
    if not current then hint(reason); return false end
    return true
end

local function priority(candidate)
    if profile.role ~= "DAMAGER" then
        local partner = (profile.role == "TANK" and candidate.hasHealer) or (profile.role == "HEALER" and candidate.hasTank)
        if partner then return 1 end
        if candidate.numMembers >= 2 then return 2 end
        return 3
    end
    if candidate.hasTank and candidate.hasHealer then return 1 end
    if candidate.solo and candidate.hasTank then return 2 end
    if candidate.hasTank or candidate.hasHealer then return 3 end
    if candidate.dpsCount == 2 and candidate.numMembers == 2 then return 4 end
    return 5
end

local function isPriority(candidate)
    return priority(candidate) <= (profile.role == "DAMAGER" and 3 or 2)
end

local function describe(candidate)
    local lineup = candidate.hasTank and candidate.hasHealer and T("tank and healer", "танк и хил")
        or candidate.hasTank and T("tank", "танк") or candidate.hasHealer and T("healer", "хил")
        or candidate.dpsCount and candidate.dpsCount > 0 and T("%d DPS", "%d ДД", candidate.dpsCount)
        or T("roles pending", "роли уточняются")
    return (candidate.numMembers or (5 - candidate.freeSlots)) .. "/5, " .. lineup
end

local function better(a, b)
    local aPriority, bPriority = priority(a), priority(b)
    if aPriority ~= bPriority then return aPriority < bPriority end
    if a.freeSlots ~= b.freeSlots then return (a.freeSlots or 5) < (b.freeSlots or 5) end
    if profile.preferNoDruid and a.hasDruid ~= b.hasDruid then
        local rank = { [false] = 0, [true] = 2 }
        return (rank[a.hasDruid] or 1) < (rank[b.hasDruid] or 1)
    end
    return a.name < b.name
end

local function sameListing(record, fresh)
    local old = record.candidate
    return keyFor(fresh.name) == record.key and old.activityID == fresh.activityID
        and (not old.partyGUID or old.partyGUID == fresh.partyGUID)
end

local function findCurrent(record)
    local list = ns.Finder.Candidates()
    for _, fresh in ipairs(list or {}) do
        if sameListing(record, fresh) then return fresh end
    end
end

local function refresh(action)
    if not ready() or refreshAction ~= action then return end
    local ok, why = ns.Finder.Refresh(false)
    if ok then
        refreshAction = nil
        nextScan = 0
        hint(T("Waiting for fresh listings.", "Жду свежий список групп."))
    else
        hint(why or T("Refresh the list in ForeverLFG.", "Обновите список в ForeverLFG."))
    end
    render()
end

local function offerRefresh()
    if not refreshAction then
        local action = {label = function() return T("Refresh list", "Обновить список") end}
        action.run = function() refresh(action) end
        refreshAction = action
        render()
    end
end

local function validJob(job)
    return contacts[job.record.key] == job.record and not job.record.closed
        and (job.pitch or not job.record.manual)
end

local sendJob
local function queueClick(job)
    clickOnly = true
    local action = {label = function() return T("Whisper %s", "Написать %s", job.record.candidate.name) end, job = job}
    action.run = function()
        if not ready() or clickMessage ~= action then return end
        clickMessage = nil
        if validJob(job) and (not job.pitch or findCurrent(job.record)) then
            sendJob(job, true)
        else
            log(T("The listing or conversation changed. Message cancelled.", "Группа или разговор изменились. Сообщение снято."))
        end
        render()
    end
    clickMessage = action
    hint(T("Click the leader's name to send the whisper.", "Для отправки нажмите кнопку с именем лидера."))
    render()
end

sendJob = function(job, hardware)
    if clickOnly and not hardware then queueClick(job); return end
    local now = GetTime()
    local record = job.record
    flight = job
    record.awaiting = job
    job.at, job.blocked, job.hardware = now, nil, hardware
    if job.pitch then
        RoguePartyRecent[record.key] = time()
        record.contactedAt = now
        nextContact = now + CONTACT_INTERVAL
        if isPriority(record.candidate) then waitForPriority = now + 14 end
    end
    local ok = pcall(C_ChatInfo.SendChatMessage, job.text, "WHISPER", nil, record.candidate.name)
    if flight ~= job then return end -- The game can acknowledge during the call.
    if not ok or job.blocked then
        flight = nil
        record.awaiting = nil
        if hardware then
            log(T("WoW declined the whisper to %s. Check chat.", "WoW отклонил сообщение для %s. Проверьте игровой чат.", record.candidate.name))
        else
            queueClick(job)
        end
    end
end

local function scan(now)
    if now < nextScan then return end
    nextScan = now + 2
    local candidates, why, meta = ns.Finder.Candidates()
    if why then
        hint(why)
        if not (meta and meta.pending) then
            offerRefresh()
        elseif refreshAction then
            refreshAction = nil
            render()
        end
        return
    end
    local refreshAt = meta.searchedAt + REFRESH_INTERVAL
    if now >= refreshAt then
        offerRefresh()
    else
        nextScan = math.min(nextScan, refreshAt)
        if refreshAction then
            refreshAction = nil
            render()
        end
    end
    if now < nextContact then
        nextScan = math.min(nextScan, nextContact)
        return
    end
    return candidates, meta
end

local function tick()
    if not ready() then return end
    local now = GetTime()
    local candidates, meta = scan(now)
    if inviteAt then
        if now - inviteAt < ACK_TIMEOUT then return end
        inviteAt = nil
        log(T("Still waiting to join. Check the invitation window.", "Вступление пока не подтверждено. Проверьте окно приглашения."))
    end
    if flight then
        local current = flight
        if not current.blocked and now - current.at < ACK_TIMEOUT then return end
        flight = nil
        if current.blocked and not current.hardware then queueClick(current); return end
        log(T("Chat did not confirm the whisper to %s.", "Чат не подтвердил отправку для %s.", current.record.candidate.name))
    end
    if clickMessage then
        if validJob(clickMessage.job) then return end
        clickMessage = nil
        render()
    end
    while #replies > 0 do
        local reply = table.remove(replies, 1)
        if validJob(reply) then sendJob(reply); return end
    end
    if not candidates then return end

    local best, bestKey
    local ownKey = keyFor(GetUnitName("player", true))
    for _, candidate in ipairs(candidates or {}) do
        local key = keyFor(candidate.name)
        if key and key ~= ownKey and not contacts[key] and not RoguePartyRecent[key]
            and (not best or better(candidate, best)) then
            best, bestKey = candidate, key
        end
    end
    if best and not isPriority(best) and now < waitForPriority then
        hint(T("Waiting briefly for a reply before trying the next group.", "Жду ответ, затем напишу запасной группе."))
    elseif best then
        local record = {candidate = best, key = bestKey, answers = {}}
        contacts[bestKey] = record
        lastHint = nil
        local kind = best.solo and "solo" or "group"
        local index = nextPitch[kind]
        nextPitch[kind] = index % ns.PitchCount + 1
        sendJob({record = record, pitch = true, text = ns.Pitch(best, index)})
    elseif (meta.waitingForRoster or 0) > 0 then
        hint(T("Waiting for group composition data.", "Жду данные о составе групп."))
    elseif next(contacts) then
        hint(T("Waiting for replies and new listings.", "Жду ответов лидеров и новых групп."))
    else
        hint(T("No new groups with room for your role.", "Пока нет новых групп с местом для вашей роли."))
    end
end

local function queueScan(delay)
    if scanQueued then return end
    scanQueued = true
    -- Let the finder finish applying this event before reading its updated list.
    C_Timer.After(delay or 0, function()
        scanQueued = nil
        nextScan = 0
        tick()
    end)
end

function ns.OnActivityClicked()
    if not ready() then return end
    -- Blizzard's individual activity checkbox changes the filter without searching.
    -- This callback still runs inside the player's menu click.
    if ns.Finder.Refresh(true) then
        refreshAction = nil
        render()
    else
        offerRefresh()
    end
    queueScan()
end

function ns.Start()
    if ns.running then return end
    if IsInGroup() then log(T("You are already in a group.", "Вы уже в группе.")); return end
    if IsInInstance() or restricted() then log(T("Start outside instances and combat with chat available.", "Начните поиск вне инстанса и вне боя, когда доступен чат.")); return end
    local settings = ns.GetProfile()
    if not settings.class or not settings.role then log(T("Waiting for your character's class and role.", "Жду данные о классе и роли персонажа.")); return end
    local target, selectionError = ns.Finder.SelectionKey()
    if not target then log(selectionError or T("Select a dungeon in ForeverLFG.", "Выберите подземелье в ForeverLFG.")); return end
    local ok, why, retryable = ns.Finder.Refresh(true)
    if not ok and not retryable then log(why or T("Open dungeon search in ForeverLFG.", "Откройте поиск подземелий в ForeverLFG.")); return end
    selection, profile = target, settings
    if type(RoguePartyRecent) ~= "table" then RoguePartyRecent = {} end
    local now = time()
    for key, at in pairs(RoguePartyRecent) do
        if type(at) ~= "number" or at > now or now - at >= CONTACT_MEMORY then RoguePartyRecent[key] = nil end
    end
    ns.running, lastHint, nextContact, nextScan, waitForPriority = true, nil, 0, 0, 0
    log(T("Searching as %s (%s).", "Ищу группу. %s (%s).", ns.ClassName(profile.class), ns.RoleName(profile.role)))
    ticker = C_Timer.NewTicker(1, tick)
    if not ok then
        offerRefresh()
        hint(why or T("Refresh the list in ForeverLFG.", "Обновите список в ForeverLFG."))
    end
    tick()
end

local function acknowledge(message, key)
    local record = contacts[key]
    local job = record and record.awaiting
    if job and job.record.key == key and job.text == message then
        if flight == job then flight = nil end
        record.awaiting = nil
        job.record.confirmed = true
        local details = job.pitch and (" (" .. describe(job.record.candidate) .. ")") or ""
        log((job.pitch and T("Request", "Запрос") or T("Reply", "Ответ")) .. " > " .. job.record.candidate.name .. details .. " · " .. job.text)
    elseif contacts[key] then
        contacts[key].manual = true
    end
end

local function received(message, record)
    if not record.confirmed or record.closed or GetTime() - record.contactedAt > CONTACT_MEMORY then return end
    local answer, intent, id = ns.Reply(message, record.candidate)
    local name = record.candidate.name
    if intent == "declined" then
        record.closed = true
        log(T("%s declined.", "%s · отказ.", name))
    elseif intent == "invite" then
        log(T("%s offered an invite.", "%s · ждём приглашение.", name))
    elseif intent == "answer" and not record.manual and not record.answers[id] then
        record.answers[id] = true
        replies[#replies + 1] = {record = record, text = answer}
    elseif not answer and intent ~= "ignored" then
        log(T("%s to you", "%s вам", name) .. " · " .. message:gsub("|", "||"))
    end
end

local function invited(sender, tank, healer, dps, nativeRealm, _, _, _, questSession)
    if not plain(sender) or type(sender) ~= "string" or not ready() or inviteAt then return end
    if not plain(nativeRealm) or (nativeRealm == false and not sender:find("-", 1, true)) then return end
    local record = contacts[keyFor(sender)]
    if not record or record.closed or not record.confirmed or GetTime() - record.contactedAt > CONTACT_MEMORY then return end
    local role = profile.role
    local readableRoles = plain(tank) and plain(healer) and plain(dps)
    local offered = readableRoles and (not (tank or healer or dps) or (role == "TANK" and tank)
        or (role == "HEALER" and healer) or (role == "DAMAGER" and dps))
    if not offered or not plain(questSession) or questSession or not findCurrent(record) then
        log(T("Review the invite from %s in WoW.", "Проверьте приглашение от %s в окне WoW.", sender))
        return
    end
    inviteAt = GetTime()
    local accepted = pcall(AcceptGroup, role == "TANK", role == "HEALER", role == "DAMAGER")
    if accepted and ns.running then
        log(T("Invite from %s. Waiting to join.", "Приглашение от %s · жду вступления.", sender))
    elseif ns.running then
        inviteAt = nil
        log(T("Confirm the invite from %s in WoW.", "Подтвердите приглашение от %s в окне WoW.", sender))
    end
end

for _, event in ipairs({"CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "PARTY_INVITE_REQUEST",
    "GROUP_ROSTER_UPDATE", "GROUP_JOINED", "PLAYER_ENTERING_WORLD",
    "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LFG_LIST_SEARCH_RESULTS_RECEIVED",
    "LFG_LIST_SEARCH_FAILED", "LFG_LIST_SEARCH_RESULT_UPDATED", "LFG_LIST_UPDATE_SEARCH_RESULTS"}) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, ...)
    if not ns.running then return end
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local owner, api = ...
        if flight and owner == addon and plain(api) and type(api) == "string" and api:find("SendChatMessage", 1, true) then
            flight.blocked = true
        end
    elseif event == "GROUP_ROSTER_UPDATE" or event == "GROUP_JOINED" or event == "PLAYER_ENTERING_WORLD" then
        ready()
    elseif event == "LFG_LIST_SEARCH_RESULT_UPDATED" then
        queueScan(0.15)
    elseif event:find("^LFG_LIST_") then
        queueScan()
    elseif event == "PARTY_INVITE_REQUEST" then
        invited(...)
    else
        local message, sender = ...
        if not plain(message) or type(message) ~= "string" then return end
        local key = keyFor(sender)
        if not key then return end
        if event == "CHAT_MSG_WHISPER_INFORM" then
            acknowledge(message, key)
        elseif ready() and contacts[key] then
            received(message, contacts[key])
        end
    end
end)
