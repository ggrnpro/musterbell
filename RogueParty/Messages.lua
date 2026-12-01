local _, ns = ...

local roles = {
    TANK = { en = "tank", ru = "танк", enAnswer = "I play tank.", ruAnswer = "Я танк." },
    HEALER = { en = "healer", ru = "хил", enAnswer = "I play healer.", ruAnswer = "Я хил." },
    DAMAGER = { en = "DPS", ru = "ДД", enAnswer = "I play DPS.", ruAnswer = "Я ДД." },
}

local classAliases = {}
for _, alias in ipairs({
    "warrior", "warr", "воин", "вар", "paladin", "pala", "pally", "паладин", "пал", "палик",
    "hunter", "охотник", "хант", "хантер", "rogue", "rog", "разбойник", "рога", "рог",
    "priest", "жрец", "прист", "shaman", "sham", "шаман", "шам", "mage", "маг",
    "warlock", "lock", "чернокнижник", "варлок", "лок", "druid", "друид", "дру",
}) do
    classAliases[alias] = true
end

local function readable(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function classAnswer(russian, profile)
    local class = ns.ClassName(profile.class, russian and "ru" or "en")
    if class then
        return russian and ("Класс — " .. class .. ".") or ("I'm a " .. class .. ".")
    end
end

local function roleAnswer(russian, profile)
    local role = roles[profile.role]
    if role then
        return russian and role.ruAnswer or role.enAnswer
    end
end

local function specAnswer(russian, profile)
    local spec = ns.SpecName(profile.class, profile.spec, russian and "ru" or "en")
    if spec then
        return russian and ("Спек — " .. spec .. ".") or ("Spec is " .. spec .. ".")
    end
end

local function currentLevel(russian)
    local level = type(UnitLevel) == "function" and UnitLevel("player")
    if readable(level) and type(level) == "number" and level > 0 then
        return russian and ("Уровень " .. level .. ".") or ("Level " .. level .. ".")
    end
end

local function currentZone(russian)
    local zone = type(GetRealZoneText) == "function" and GetRealZoneText()
    if readable(zone) and type(zone) == "string" and zone ~= "" then
        if russian then
            return "Сейчас я в зоне «" .. zone .. "»."
        end
        return "I'm currently in " .. zone .. "."
    end
end

local prompts = {
    {
        id = "class",
        ru = { "класс", "какой класс", "ты кто по классу", "кто по классу", "какой у тебя класс" },
        en = { "class", "what class", "which class", "what class are you", "what s your class", "what is your class" },
        answer = classAnswer,
    },
    {
        id = "role",
        ru = { "роль", "какая роль", "в какой роли", "какая у тебя роль", "ты дд", "дд", "ты дпс", "ты дамагер", "можешь дд",
            "танк", "ты танк", "танчишь", "ты танчишь", "можешь танчить", "хил", "ты хил", "ты лекарь", "хилишь", "можешь хилить" },
        en = { "role", "what role", "which role", "what s your role", "are you dps", "are u dps", "you dps", "can you dps", "can you do dps", "dps role",
            "tank", "you tank", "are you a tank", "are you tank", "can you tank", "healer", "you heal", "are you a healer", "are you healer", "can you heal" },
        answer = roleAnswer,
    },
    {
        id = "spec",
        ru = { "спек", "спека", "какой спек", "какая спека", "какой у тебя спек", "специализация", "какая специализация", "какая ветка талантов" },
        en = { "spec", "what spec", "which spec", "your spec", "what spec are you", "what spec are you playing", "what s your spec", "what is your spec", "what specialization", "which specialization" },
        answer = specAnswer,
    },
    {
        id = "tactics",
        ru = { "тактика", "тактику", "тактику знаешь", "знаешь тактику", "тактику знаешь здесь" },
        en = { "tactics", "know tactics", "know the tactics", "do you know tactics", "do you know the tactics", "know the fights" },
        ruAnswer = "Да, тактику знаю.",
        enAnswer = "Yes, I know the tactics.",
        flag = "experienced",
    },
    {
        id = "experience",
        ru = { "опыт", "опыт есть", "есть опыт", "опытный", "опытный рога", "ты опытный" },
        en = { "experience", "experienced", "any experience", "have experience", "do you have experience", "are you experienced" },
        shorthand = { "exp", "xp" },
        ruAnswer = "Да, опыт есть.",
        enAnswer = "Yes, I have dungeon experience.",
        flag = "experienced",
    },
    {
        id = "consumes",
        ru = { "расходка", "расходка есть", "есть расходка", "фулл расходка", "с расходкой", "какая расходка", "что по расходке", "фласка есть", "еда есть", "фласка и еда", "фласка и еда есть", "своя химия", "химия есть" },
        en = { "consumes", "got consumes", "have consumes", "do you have consumes", "full consumes", "what consumes", "flask", "got a flask", "flask and food", "got flask and food", "bringing consumes" },
        ruAnswer = "Фласка + еда.",
        enAnswer = "Flask + food.",
        flag = "prepared",
    },
    {
        id = "level",
        ru = { "уровень", "лвл", "какой уровень", "какой у тебя уровень", "какой лвл", "какого ты уровня" },
        en = { "level", "what level", "what level are you", "what s your level", "what is your level", "your level" },
        shorthand = { "lvl" },
        answer = currentLevel,
    },
    {
        id = "zone",
        ru = { "ты где", "где ты", "где сейчас", "ты где сейчас", "где ты сейчас", "в какой ты зоне", "в какой зоне" },
        en = { "where are you", "where are you now", "where you at", "where r u", "what zone", "which zone", "what zone are you in" },
        answer = currentZone,
    },
}

local greetings = { "привет", "здарова", "даров", "хай", "ку", "hi", "hey", "hello", "yo" }
local politeEndings = { "пж", "плиз", "пожалуйста", "pls", "plz", "please" }

local declinePhrases = {
    "нет мест", "нет места", "мест нет", "мест уже нет", "пати фул", "пати фулл",
    "уже фул", "уже фулл", "мы фул", "мы фулл", "уже набрали", "уже собрали", "место занято",
    "не пиши", "не надо писать", "не шепчи", "отстань",
    "no room", "no spot", "no spots", "no space", "no thanks", "already full",
    "group is full", "party is full", "we are full", "we re full", "we re good", "spot filled",
    "stop whispering", "stop messaging", "stop sending", "don t whisper", "don t message", "leave me alone",
}

local roleDeclines = {
    TANK = { "танк не нужен", "не нужен танк", "танки не нужны", "no tank needed", "no tanks needed" },
    HEALER = { "хил не нужен", "не нужен хил", "хилы не нужны", "no healer needed", "no healers needed" },
    DAMAGER = { "дд не нужен", "не нужен дд", "дд не нужны", "no dps needed" },
}

local rogueDeclines = {
    "рога не нужен", "рога не нужна", "роги не нужны", "не нужен рога", "не нужны роги", "рогу нашли",
    "no rogue", "no rogues", "got a rogue",
}

local terseDeclines = {
    "нет", "не", "нет спасибо", "не надо", "пас", "сорри", "сори", "фул", "фулл", "набрал", "набрали", "собрал", "собрали", "закрылись",
    "no", "nope", "nah", "sorry", "sry", "sry full", "sorry full", "full", "filled", "pass", "stop",
}

local invitations = {
    "инв", "инвайт", "инв кинул", "кинул инв", "инвайт кинул", "кинул инвайт", "инвайт отправил", "пригласил", "инвайчу", "го", "гоу", "залетай",
    "inv", "invite", "inv sent", "invite sent", "sent invite", "sent you an invite", "i invited you", "invited", "inv inc", "inviting", "come", "come join", "join us", "let s go",
}

local agreements = {
    "да", "давай", "да давай", "го", "гоу", "ок", "окей", "согласен", "согласна",
    "yes", "yeah", "yep", "sure", "ok", "okay", "let s go", "yes let s go",
}

local manualPhrases = {
    "гс", "гирскор", "шмот", "итемлвл", "илвл", "спек", "спека", "специализация", "билд", "таланты", "ачив", "ачива", "ачивка",
    "линк", "линкани", "линкни", "уровень", "лвл", "откуда", "ты где", "где ты", "суммон", "призвать", "кинь инв", "кинь инвайт",
    "готов", "готова", "хил", "танк", "бафы", "баффы", "бафами", "баффами", "ворлдбафы", "баф", "бафф", "сколько дпс", "сколько урона",
    "какой дпс", "какой урон", "есть опыт тут", "бывал", "проходил",
    "ру", "по русски", "ты русский",
    "gs", "gear", "gearscore", "ilvl", "item level", "spec", "specialization", "build", "talents", "achieve", "achiev", "achievement",
    "link", "armory", "level", "lvl", "where are you", "where you at", "summon", "can you come", "how soon", "inv me", "invite me",
    "ready", "heal", "tank", "dps", "buff", "buffs", "buffed", "worldbuffs", "how much damage", "run it before", "russian", "ru",
}

local autoReplyPrefixes = {
    "afk", "dnd", "автоответ", "автоматический ответ", "не беспокоить",
    "auto reply", "automated reply", "automatic reply", "deadly boss mods", "dbm", "bigwigs", "wim",
}

local function hasCyrillic(text)
    return type(text) == "string" and text:find("[\208\209][\128-\191]") ~= nil
end

local function lower(text)
    -- Bytewise string.lower can corrupt UTF-8 under the Windows locale.
    text = text:gsub("\208[\144-\175]", function(letter)
        local code = letter:byte(2)
        if code <= 159 then
            return string.char(208, code + 32)
        end
        return string.char(209, code - 32)
    end)
    return (text:gsub("Ё", "е"):gsub("ё", "е"):gsub("[A-Z]", function(letter)
        return string.char(letter:byte() + 32)
    end))
end

local function stripChatMarkup(text)
    return (text:gsub("|H.-|h.-|h", " "):gsub("|T.-|t", " "):gsub("|K.-|k", " ")
        :gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function normalize(text)
    return (lower(text):gsub("[^a-z0-9\128-\255]+", " "):gsub("^ ", ""):gsub(" $", ""))
end

local function equalsAny(text, choices)
    for _, choice in ipairs(choices) do
        if text == choice then
            return true
        end
    end
    return false
end

local function containsAny(text, phrases)
    local padded = " " .. text .. " "
    for _, phrase in ipairs(phrases) do
        if padded:find(" " .. phrase .. " ", 1, true) then
            return true
        end
    end
    return false
end

local function stripFillers(text)
    local greeting, rest = text:match("^(%S+) (.+)$")
    if greeting and equalsAny(greeting, greetings) then
        text = rest
    end
    local body, ending = text:match("^(.+) (%S+)$")
    if ending and equalsAny(ending, politeEndings) then
        text = body
    end
    return text
end

local function isClassQuestion(prompt, isQuestion)
    local name = prompt:match("^ты (.+)$") or prompt:match("^are you (.+)$") or prompt:match("^you (.+)$")
    if name then
        name = name:gsub("^an? ", "")
    elseif isQuestion then
        name = prompt
    end
    return classAliases[name]
end

local function isAutoReply(text)
    for _, prefix in ipairs(autoReplyPrefixes) do
        if text == prefix or text:sub(1, #prefix + 1) == prefix .. " " then
            return true
        end
    end
    return containsAny(text, {
        "away from keyboard", "do not disturb", "ответ отправлен автоматически", "ответ сгенерирован автоматически",
    })
end

local function prefersRussian(profile, candidate, replyRussian)
    if profile.language == "en" or profile.language == "ru" then
        return profile.language == "ru"
    end
    if replyRussian ~= nil then
        return replyRussian
    end
    local language = candidate.language or candidate.locale
    if type(language) == "string" and language ~= "" then
        return language:match("^[Rr][Uu]") ~= nil
    end
    return hasCyrillic(candidate.text) or hasCyrillic(candidate.name)
end

local pitches = {
    group = {
        ru = { "%s. Есть место?", "Возьмёте? %s.", "Ещё есть слот? %s." },
        en = { "%s. Got room?", "%s LFG. Still a spot?", "Need one more? %s." },
    },
    solo = {
        ru = { "Собираешь пати? %s.", "%s. Возьмёшь в группу?", "Ещё собираешь? %s." },
        en = { "Starting a group? %s.", "%s. Room in your group?", "Still putting a group together? %s." },
    },
}
ns.PitchCount = #pitches.group.ru

function ns.Pitch(candidate, index)
    local profile = ns.GetProfile()
    local russian = prefersRussian(profile, candidate)
    local language = russian and "ru" or "en"
    local variants = pitches[candidate.solo and "solo" or "group"][language]
    index = variants[index] and index or 1
    local class = ns.ClassName(profile.class, language) or (russian and "Игрок" or "Player")
    if russian and profile.class == "ROGUE" then class = "Рога" end
    local role = roles[profile.role]
    local identity = role and class .. (russian and "-" or " ") .. role[language] or class
    local pitch
    if index == 1 and not candidate.solo and profile.role == "DAMAGER" and profile.goodDamage then
        pitch = class .. (russian and ", хороший ДПС" or ", good DPS")
        if profile.experienced then
            pitch = pitch .. (russian and ", тактику знаю" or ", know the fights")
        end
        pitch = pitch .. "."
    else
        pitch = variants[index]:format(identity)
        if profile.experienced and (not profile.prepared or index ~= 2) then
            pitch = pitch .. (russian and " Тактику знаю." or " Know the fights.")
        end
    end
    if profile.prepared and (not profile.experienced or index ~= 1) then
        pitch = pitch .. (russian and " Фласка + еда." or " Flask + food.")
    end
    if candidate.multipleActivities then
        local dungeon = candidate.dungeon
        if readable(dungeon) and type(dungeon) == "string" and dungeon ~= "" then
            local named = dungeon .. " — " .. pitch
            if #named <= 255 then return named end
        end
    end
    return pitch
end

local function formatAnswer(answer, id)
    if answer and #answer <= 255 then
        return answer, "answer", id
    end
    return nil, "manual"
end

local function answerPrompt(rule, profile, russian)
    if rule.flag and not profile[rule.flag] then
        return nil, "manual"
    end
    local answer
    if rule.answer then
        answer = rule.answer(russian, profile)
    else
        answer = russian and rule.ruAnswer or rule.enAnswer
    end
    return formatAnswer(answer, rule.id)
end

function ns.Reply(message, candidate)
    if not readable(message) or type(message) ~= "string" then
        return nil
    end
    local visible = stripChatMarkup(message)
    local normalized = normalize(visible)
    if normalized == "" or isAutoReply(normalized) then
        return nil, "ignored"
    end

    local prompt = stripFillers(normalized)
    local isQuestion = visible:find("?", 1, true) ~= nil
    local profile = ns.GetProfile()
    if not isQuestion then
        local rolePhrases = roleDeclines[profile.role]
        if containsAny(prompt, declinePhrases) or equalsAny(prompt, terseDeclines)
            or (rolePhrases and containsAny(prompt, rolePhrases))
            or (profile.class == "ROGUE" and containsAny(prompt, rogueDeclines)) then
            return nil, "declined"
        end
        if candidate.solo and equalsAny(prompt, agreements) then
            local russian = prefersRussian(profile, candidate, hasCyrillic(prompt))
            local reply = russian and "Кинь инвайт, пожалуйста!" or "Could you send an invite?"
            return reply, "answer", "invitePlease"
        end
        if equalsAny(prompt, invitations) then
            return nil, "invite"
        end
    end
    for _, rule in ipairs(prompts) do
        if equalsAny(prompt, rule.ru) then
            return answerPrompt(rule, profile, prefersRussian(profile, candidate, true))
        end
        if equalsAny(prompt, rule.en) then
            return answerPrompt(rule, profile, prefersRussian(profile, candidate, false))
        end
        if rule.shorthand and equalsAny(prompt, rule.shorthand) then
            return answerPrompt(rule, profile, prefersRussian(profile, candidate))
        end
    end
    if isClassQuestion(prompt, isQuestion) then
        return formatAnswer(classAnswer(prefersRussian(profile, candidate, hasCyrillic(prompt)), profile), "class")
    end
    if containsAny(prompt, manualPhrases) then
        return nil, "manual"
    end
    return nil
end
