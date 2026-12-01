local _, ns = ...

local groupRU = { name = "Тест", language = "ru", dungeon = "Алый монастырь" }
local groupEN = { name = "Test", language = "en", dungeon = "Scarlet Monastery" }
local soloRU = { name = "Тест", language = "ru", dungeon = "Алый монастырь", solo = true }
local soloEN = { name = "Test", language = "en", dungeon = "Scarlet Monastery", solo = true }

local previews = {
    { groupRU, "Group lead (RU listing)", "Лидер группы (RU-объявление)" },
    { groupEN, "Group lead (EN listing)", "Лидер группы (EN-объявление)" },
    { soloRU, "Solo organizer (RU listing)", "Одиночный организатор (RU-объявление)" },
    { soloEN, "Solo organizer (EN listing)", "Одиночный организатор (EN-объявление)" },
}

local examples = {
    { "Какой класс?", groupRU },
    { "What's your class?", groupEN },
    { "Ты хант?", groupRU },
    { "Which hunter spec, BM or MM?", groupEN },
    { "Какой спек?", groupRU },
    { "What spec are you?", groupEN },
    { "Какая роль?", groupRU },
    { "Can you dps?", groupEN },
    { "Can you tank?", groupEN },
    { "Ты хил?", groupRU },
    { "Фулл баффы?", groupRU },
    { "Are you fully buffed?", groupEN },
    { "Какие бафы?", groupRU },
    { "Расходка есть?", groupRU },
    { "Got consumes?", groupEN },
    { "Еда есть?", groupRU },
    { "Got food?", groupEN },
    { "What level are you?", groupEN },
    { "Где ты сейчас?", groupRU },
    { "Тактику знаешь?", groupRU },
    { "Any experience?", groupEN },
    { "ГС?", groupRU },
    { "Найди в интернете билд ханта", groupRU },
    { "Мест нет", groupRU },
    { "Don't whisper, please", groupEN },
    { "Инвайт кинул", groupRU },
    { "Sent you an invite", groupEN },
    { "Да, давай!", soloRU },
    { "Sure", soloEN },
    { "<DBM> What class?", groupEN },
    { "Как дела?", groupRU },
}

local outcomes = {
    declined = { "declined, conversation ends", "отказ, переписка завершается" },
    invite = { "invitation mentioned, waiting for the game invite", "сообщение об инвайте, ожидание приглашения в игре" },
    manual = { "reply manually", "нужен ручной ответ" },
    ignored = { "automated reply ignored", "автоответ пропускается" },
}

local function quote(text)
    return ns.T("“%s”", "«%s»", (text:gsub("|", "||")))
end

local function ShowReaction(message, candidate, chat)
    local reply, intent = ns.Reply(message, candidate)
    local status = outcomes[intent]
    local result
    if reply then
        result = ns.T("reply %s", "ответ %s", quote(reply))
    elseif status then
        result = ns.T(status[1], status[2])
    else
        result = ns.T("unrecognized phrase, reply manually", "фраза вне шаблонов, ответ вручную")
    end
    local context = candidate.solo and ns.T(" (solo organizer)", " (одиночный организатор)") or ""
    chat(quote(message) .. context .. " → " .. result)
end

local function ShowProfile(chat)
    local profile = ns.GetProfile()
    local language = profile.language == "auto" and ns.T("automatic", "автоматический") or profile.language:upper()
    local prepared = profile.prepared and ns.T("food confirmed", "еда подтверждена")
        or ns.T("food unset", "еда не подтверждена")
    local experience = profile.experienced and ns.T("experience confirmed", "опыт подтверждён")
        or ns.T("experience unset", "опыт не подтверждён")
    local spec = ns.SpecName(profile.class, profile.spec, ns.T("en", "ru")) or ns.T("spec unset", "спек не выбран")
    chat(ns.T("Local preview · invitations in English · other replies %s · %s · %s · %s",
        "Локальный просмотр · просьбы об инвайте на английском · остальные ответы %s · %s · %s · %s",
        language, prepared, experience, spec))
end

function ns.TestReactions(input, chat)
    if input ~= "" then
        local soloMessage = input:match("^[Ss][Oo][Ll][Oo]%s+(.+)$")
        local message = soloMessage or input
        local russian = message:find("[\208\209][\128-\191]") ~= nil
        local candidate
        if soloMessage then
            candidate = russian and soloRU or soloEN
        else
            candidate = russian and groupRU or groupEN
        end
        chat(ns.T("Local reply preview.", "Локальный просмотр ответа."))
        ShowReaction(message, candidate, chat)
        return
    end

    ShowProfile(chat)
    for _, example in ipairs(previews) do
        local candidate, label = example[1], ns.T(example[2], example[3])
        for index = 1, ns.PitchCount do
            chat(label .. " · " .. index .. " → " .. quote(ns.Pitch(candidate, index)))
        end
    end
    for _, example in ipairs(examples) do
        ShowReaction(example[1], example[2], chat)
    end
    chat(ns.T("Custom phrase — /rparty test <text>. Solo organizer — /rparty test solo <text>.",
        "Своя фраза — /rparty test <текст>. Одиночный организатор — /rparty test solo <текст>."))
end
